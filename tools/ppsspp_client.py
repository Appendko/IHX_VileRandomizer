#!/usr/bin/env python3
"""Minimal client for PPSSPP's WebSocket debugger (verified against PPSSPP v2.0.1 source,
Core/Debugger/WebSocket/*.cpp).

Protocol facts (from the source, not guessed):
- URL: ws://127.0.0.1:<RemoteISOPort>/debugger, subprotocol "debugger.ppsspp.org".
  The port is RemoteISOPort in memstick/PSP/SYSTEM/ppsspp.ini (PPSSPP writes back the
  port it actually got).
- Messages are JSON text frames: {"event": NAME, ...params}. A "ticket" field is echoed
  back in the response (and in error events), which is how replies are matched here.
- Spontaneous events (cpu.stepping, cpu.resume, game.pause, log, ...) carry no ticket;
  they are queued and can be awaited with wait_event().
- Some requests (cpu.stepping, cpu.resume, cpu.step*) have NO direct response, only a
  later broadcast; use the helpers below, which wait for that broadcast.

All addresses are PSP addresses. User RAM is 0x08800000-0x0A000000.

CLI examples:
  python tools/ppsspp_client.py status
  python tools/ppsspp_client.py read 0x08800000 64
  python tools/ppsspp_client.py u32 0x08800000
  python tools/ppsspp_client.py screenshot out.png
  python tools/ppsspp_client.py load path/to/state.ppst
  python tools/ppsspp_client.py press cross [frames]
  python tools/ppsspp_client.py disasm 0x08804000 20
  python tools/ppsspp_client.py pause | resume
Writes are deliberately not exposed on the CLI; use the Python API.
"""
from __future__ import annotations

import base64
import configparser
import itertools
import json
import os
import queue
import sys
import threading
import time
from pathlib import Path

from websockets.sync.client import connect

REPO = Path(__file__).resolve().parent.parent
DEFAULT_INI = REPO / "emu" / "PPSSPP_201" / "memstick" / "PSP" / "SYSTEM" / "ppsspp.ini"
USER_RAM_START = 0x08800000
USER_RAM_END = 0x0A000000  # exclusive


class PPSSPPError(RuntimeError):
    pass


def port_from_ini(ini: Path = DEFAULT_INI) -> int:
    cp = configparser.ConfigParser(strict=False, interpolation=None)
    cp.read(ini, encoding="utf-8-sig")
    for section in cp.sections():
        if cp.has_option(section, "RemoteISOPort"):
            return cp.getint(section, "RemoteISOPort")
    raise PPSSPPError(f"RemoteISOPort not found in {ini}")


def check_ram(addr: int, size: int = 1) -> None:
    """Refuse addresses outside PSP user RAM (catches host addresses / bad pointers)."""
    if not (USER_RAM_START <= addr and addr + size <= USER_RAM_END):
        raise PPSSPPError(f"address range 0x{addr:08X}+{size} is outside PSP user RAM")


class PPSSPP:
    def __init__(self, port: int | None = None, host: str = "127.0.0.1", timeout: float = 10.0):
        self.port = port or port_from_ini()
        self.timeout = timeout
        self.ws = connect(f"ws://{host}:{self.port}/debugger",
                          subprotocols=["debugger.ppsspp.org"],
                          max_size=None, open_timeout=timeout)
        self._tickets = itertools.count(1)
        self._pending: dict[int, queue.Queue] = {}
        self._lock = threading.Lock()
        self.events: queue.Queue = queue.Queue()  # spontaneous events
        self._reader = threading.Thread(target=self._read_loop, daemon=True)
        self._reader.start()
        self.info = self.request("version", name="IHX_Rnd", version="0.1")

    # ---- transport -------------------------------------------------------------
    def _read_loop(self) -> None:
        try:
            for raw in self.ws:
                msg = json.loads(raw)
                t = msg.get("ticket")
                with self._lock:
                    q = self._pending.pop(t, None) if t is not None else None
                if q is not None:
                    q.put(msg)
                else:
                    self.events.put(msg)
        except Exception as e:  # connection closed
            self.events.put({"event": "_closed", "message": str(e)})

    def request(self, event: str, timeout: float | None = None, **params):
        t = next(self._tickets)
        q: queue.Queue = queue.Queue()
        with self._lock:
            self._pending[t] = q
        self.ws.send(json.dumps({"event": event, "ticket": t, **params}))
        try:
            msg = q.get(timeout=timeout or self.timeout)
        except queue.Empty:
            with self._lock:
                self._pending.pop(t, None)
            raise PPSSPPError(f"timeout waiting for {event}")
        if msg.get("event") == "error":
            raise PPSSPPError(f"{event}: {msg.get('message')}")
        return msg

    def send_no_reply(self, event: str, **params) -> None:
        self.ws.send(json.dumps({"event": event, **params}))

    def wait_event(self, name: str, timeout: float | None = None):
        """Wait for a spontaneous event by name; other events are dropped."""
        deadline = time.monotonic() + (timeout or self.timeout)
        while True:
            left = deadline - time.monotonic()
            if left <= 0:
                raise PPSSPPError(f"timeout waiting for event {name}")
            try:
                msg = self.events.get(timeout=left)
            except queue.Empty:
                continue
            if msg.get("event") == name:
                return msg

    def drain_events(self) -> list:
        out = []
        while True:
            try:
                out.append(self.events.get_nowait())
            except queue.Empty:
                return out

    def close(self) -> None:
        self.ws.close()

    def __enter__(self):
        return self

    def __exit__(self, *a):
        self.close()

    # ---- game / emulator -------------------------------------------------------
    def game_status(self):
        return self.request("game.status")

    def cpu_status(self):
        return self.request("cpu.status")

    def _set_stepping(self, want: bool, tries: int = 4):
        """cpu.stepping / cpu.resume have no direct reply, only a broadcast. Right after a
        savestate load the request can be dropped (seen live), so retry and fall back to
        polling cpu.status instead of trusting the broadcast alone."""
        event = "cpu.stepping" if want else "cpu.resume"
        for _ in range(tries):
            if bool(self.cpu_status().get("stepping")) == want:
                return None
            self.drain_events()
            self.send_no_reply(event)
            try:
                return self.wait_event(event, timeout=2.0)
            except PPSSPPError:
                continue
        if bool(self.cpu_status().get("stepping")) == want:
            return None
        raise PPSSPPError(f"{event}: CPU did not change state after {tries} tries")

    def pause(self):
        """Enter CPU stepping (freeze emulation)."""
        return self._set_stepping(True)

    def resume(self):
        return self._set_stepping(False)

    def state_load(self, path: str | os.PathLike, timeout: float = 30.0):
        """Load a .ppst. Queued until the next frame runs, so resume if stepping."""
        p = str(Path(path).resolve())
        was_stepping = self.cpu_status().get("stepping")
        if was_stepping:
            self.resume()
        return self.request("game.state.load", path=p, wait=True, timeout=timeout)

    def state_save(self, path: str | os.PathLike, timeout: float = 30.0):
        p = str(Path(path).resolve())
        if self.cpu_status().get("stepping"):
            self.resume()
        return self.request("game.state.save", path=p, wait=True, timeout=timeout)

    def run_for(self, seconds: float):
        """Run emulated time forward by `seconds`, then stop (stepping)."""
        self.drain_events()
        r = self.request("cpu.runUntilTime", relativeUs=int(seconds * 1e6))
        self.wait_event("cpu.stepping", timeout=max(self.timeout, seconds * 20))
        return r

    def speed(self, percent: int | None = None, fast_forward: bool | None = None):
        """percent=None with fast_forward=None resets to normal speed."""
        params: dict = {"percent": percent}
        if fast_forward is not None:
            params["fastForward"] = fast_forward
        return self.request("game.speed.set", **params)

    # ---- input -----------------------------------------------------------------
    def press(self, button: str, frames: int = 1):
        """Press and release a button; returns once released (game must be running)."""
        return self.request("input.buttons.press", button=button, duration=frames,
                            timeout=self.timeout + frames / 30)

    def buttons(self, **state: bool):
        """Hold/release buttons, e.g. buttons(right=True, cross=False)."""
        return self.request("input.buttons.send", buttons=state)

    # ---- screenshot ------------------------------------------------------------
    def screenshot(self, out: str | os.PathLike | None = None) -> bytes:
        """PNG of the current frame. PPSSPP refuses unless the CPU or GPU is stepping
        ("Neither CPU or GPU is stepping"), so pause briefly if running."""
        was_running = not self.cpu_status().get("stepping")
        if was_running:
            self.pause()
        try:
            r = self.request("gpu.buffer.screenshot", type="uri")
        finally:
            if was_running:
                self.resume()
        uri = r["uri"]
        png = base64.b64decode(uri.split(",", 1)[1])
        if out:
            Path(out).write_bytes(png)
        return png

    # ---- memory ----------------------------------------------------------------
    def read(self, addr: int, size: int) -> bytes:
        check_ram(addr, size)
        r = self.request("memory.read", address=addr, size=size)
        return base64.b64decode(r["base64"])

    def read_u8(self, addr: int) -> int:
        check_ram(addr, 1)
        return self.request("memory.read_u8", address=addr)["value"]

    def read_u16(self, addr: int) -> int:
        check_ram(addr, 2)
        return self.request("memory.read_u16", address=addr)["value"]

    def read_u32(self, addr: int) -> int:
        check_ram(addr, 4)
        return self.request("memory.read_u32", address=addr)["value"]

    def read_ptr(self, addr: int) -> int | None:
        """Read a 32-bit PSP pointer; None if it doesn't point into user RAM."""
        v = self.read_u32(addr)
        return v if USER_RAM_START <= v < USER_RAM_END else None

    def write_u8(self, addr: int, value: int):
        check_ram(addr, 1)
        return self.request("memory.write_u8", address=addr, value=value & 0xFF)

    def write_u16(self, addr: int, value: int):
        check_ram(addr, 2)
        return self.request("memory.write_u16", address=addr, value=value & 0xFFFF)

    def write_u32(self, addr: int, value: int):
        check_ram(addr, 4)
        return self.request("memory.write_u32", address=addr, value=value & 0xFFFFFFFF)

    def write(self, addr: int, data: bytes):
        check_ram(addr, len(data))
        return self.request("memory.write", address=addr,
                            base64=base64.b64encode(data).decode())

    def search(self, addr: int, size: int, type: str, value=None, pattern: bytes | None = None,
               align: int | None = None, max_results: int = 1000) -> list[int]:
        params = dict(address=addr, size=size, type=type, maxResults=max_results)
        if type == "bytes":
            params["base64"] = base64.b64encode(pattern).decode()
        elif type == "float":
            params["value"] = str(value)
        else:
            params["value"] = value
        if align:
            params["align"] = align
        return self.request("memory.search", timeout=60, **params)["matches"]

    def mapping(self):
        return self.request("memory.mapping")["ranges"]

    # ---- code ------------------------------------------------------------------
    def disasm(self, addr: int, count: int = 20) -> list[str]:
        r = self.request("memory.disasm", address=addr, count=count, compact=True,
                         displaySymbols=True)
        return r["lines"]

    def get_reg(self, name: str, thread: int | None = None) -> int:
        params = {"name": name}
        if thread is not None:
            params["thread"] = thread
        return self.request("cpu.getReg", **params)["uintValue"]

    def get_all_regs(self):
        return self.request("cpu.getAllRegs")

    def mem_breakpoint(self, addr: int, size: int, read=False, write=False, change=False,
                       enabled=True, log=False, condition: str | None = None,
                       log_format: str | None = None):
        params = dict(address=addr, size=size, read=read, write=write, change=change,
                      enabled=enabled, log=log)
        if condition:
            params["condition"] = condition
        if log_format:
            params["logFormat"] = log_format
        return self.request("memory.breakpoint.add", **params)

    def mem_breakpoint_remove(self, addr: int, size: int):
        return self.request("memory.breakpoint.remove", address=addr, size=size)

    def cpu_breakpoint(self, addr: int, enabled=True, log=False, condition: str | None = None,
                       log_format: str | None = None):
        params = dict(address=addr, enabled=enabled, log=log)
        if condition:
            params["condition"] = condition
        if log_format:
            params["logFormat"] = log_format
        return self.request("cpu.breakpoint.add", **params)

    def cpu_breakpoint_remove(self, addr: int):
        return self.request("cpu.breakpoint.remove", address=addr)


# ---- CLI -------------------------------------------------------------------------
def _int(s: str) -> int:
    return int(s, 0)


def main(argv: list[str]) -> int:
    # Windows consoles (e.g. cp950) can't print the Japanese game title otherwise.
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    if not argv:
        print(__doc__)
        return 1
    cmd, *args = argv
    with PPSSPP() as pp:
        if cmd == "status":
            print("emulator:", pp.info)
            print("game:    ", pp.game_status())
            print("cpu:     ", pp.cpu_status())
        elif cmd == "read":
            data = pp.read(_int(args[0]), _int(args[1]))
            base = _int(args[0])
            for i in range(0, len(data), 16):
                chunk = data[i:i + 16]
                print(f"{base + i:08X}  {chunk.hex(' ')}")
        elif cmd in ("u8", "u16", "u32"):
            v = getattr(pp, f"read_{cmd}")(_int(args[0]))
            print(f"0x{v:X} ({v})")
        elif cmd == "screenshot":
            pp.screenshot(args[0])
            print("saved", args[0])
        elif cmd == "load":
            print(pp.state_load(args[0]))
        elif cmd == "save":
            print(pp.state_save(args[0]))
        elif cmd == "press":
            pp.press(args[0], int(args[1]) if len(args) > 1 else 1)
            print("pressed", args[0])
        elif cmd == "disasm":
            print("\n".join(pp.disasm(_int(args[0]), int(args[1]) if len(args) > 1 else 20)))
        elif cmd == "pause":
            print(pp.pause())
        elif cmd == "resume":
            print(pp.resume())
        elif cmd == "mapping":
            for r in pp.mapping():
                print(r)
        else:
            print("unknown command", cmd)
            return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
