"""Vile weapon randomizer for Rockman X: Irregular Hunter X (ULJM05043 v1.02) in PPSSPP.

Every N seconds of actual play (game state 3), writes a new random arm/shoulder/leg loadout
into both the runtime copy (takes effect immediately) and the save copy (so a respawn after
death keeps it). Also rolls once when a stage is entered. Writes overlay/vile_stream.js
(window.rmState, MM11-compatible) every 200 ms for the OBS overlay.

The timer only runs while playing; it is frozen in every other game state (READY intro,
pause, dying, respawn, menus, and any state value not yet identified, such as cutscenes or
the boss-defeat sequence). No value is locked: each write is a one-shot write.

Addresses: docs/memory_map.md.

Usage:
  python tools/randomizer.py                 # 30 s interval
  python tools/randomizer.py --interval 45
  python tools/randomizer.py --energy-max 0  # don't touch the weapon-energy max (default keeps it >= 32)
Stop with Ctrl+C.
"""
from __future__ import annotations

import argparse
import json
import os
import random
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from ppsspp_client import PPSSPP, PPSSPPError  # noqa: E402
from websockets.exceptions import ConnectionClosed  # noqa: E402
from game_state import STATE, ST_READY, ST_PLAY, StateTracker, state_name  # noqa: E402

GAME_ID, GAME_VER = "ULJM05043", "1.02"

SAVE_LOADOUT = 0x08A271B7   # u8 x3 arm/shoulder/leg (save/menu copy; read at stage start/respawn)
RT_LOADOUT = 0x08A3267A     # u8 x3 runtime copy (read live)
ENERGY_MAX = 0x08A32680     # u8 weapon-energy max (refill cap)
HUD_EN_LEN = 0x08A31D82     # u16 HUD energy bar length (drawing only; set from the real max at stage start)


POLL_S = 0.05
STREAM_S = 0.2
RETRY_S = 3.0

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_STREAM = ROOT / "overlay" / "vile_stream.js"


def write_stream(path: Path, state: dict) -> None:
    tmp = path.with_suffix(".tmp")
    tmp.write_text("window.rmState=" + json.dumps(state, separators=(",", ":")) + ";",
                   encoding="utf-8")
    os.replace(tmp, path)


class Randomizer:
    def __init__(self, pp: PPSSPP, interval_s: float, energy_max: int | None,
                 roll_on_stage: bool, stream: Path, rng: random.Random, log=print):
        self.pp = pp
        self.interval_ms = int(interval_s * 1000)
        self.energy_max = energy_max
        self.roll_on_stage = roll_on_stage
        self.stream = stream
        self.rng = rng
        self.log = log
        self.remaining_ms = self.interval_ms
        self.loadout: list[int] | None = None
        self.state: int | None = None
        self.tracker = StateTracker()
        self.was_in_stage = False
        self.rolls = 0

    def pick(self) -> list[int]:
        while True:
            new = [self.rng.randrange(15) for _ in range(3)]
            if new != self.loadout:  # never "reroll" into the same loadout
                return new

    def apply(self, loadout: list[int], reason: str, count: bool = True) -> None:
        data = bytes(loadout)
        self.pp.write(RT_LOADOUT, data)
        self.pp.write(SAVE_LOADOUT, data)
        rt, sv = self.pp.read(RT_LOADOUT, 3), self.pp.read(SAVE_LOADOUT, 3)
        ok = rt == data and sv == data
        self.loadout = loadout
        self.rolls += count
        self.log(f"[{time.strftime('%H:%M:%S')}] {'roll #%d' % self.rolls if count else 'rewrite'} ({reason}): "
                 f"arm={loadout[0]} shoulder={loadout[1]} leg={loadout[2]}"
                 + ("" if ok else f"  READBACK MISMATCH rt={rt.hex()} save={sv.hex()}"))

    def stream_state(self) -> dict:
        icons = self.loadout if self.loadout is not None else None
        return {
            "active": True,
            "icon": icons,
            "interval": self.interval_ms,
            "remaining": max(0, int(self.remaining_ms)),
            "maximum": self.interval_ms,
            "running": self.state == ST_PLAY,
            "state": state_name(self.state) if self.tracker.in_stage or self.state is None
                     else "out of stage",
        }

    def step(self, dt_ms: float) -> None:
        st = self.pp.read_u8(STATE)
        prev, self.state = self.state, st
        if st != prev:
            self.log(f"[{time.strftime('%H:%M:%S')}] state {state_name(prev)} -> {state_name(st)}")
        self.tracker.update(st, dt_ms)
        was_in, self.was_in_stage = self.was_in_stage, self.tracker.in_stage
        if was_in and not self.tracker.in_stage:
            self.log(f"[{time.strftime('%H:%M:%S')}] out of stage")

        if not self.tracker.in_stage:
            return

        # Stage entry (out of stage -> READY or PLAYING): the game has just copied the save
        # loadout into the runtime copy. Roll a fresh one and restart the countdown.
        entered = not was_in and st in (ST_READY, ST_PLAY)
        if entered and self.roll_on_stage:
            self.apply(self.pick(), "stage start")
            self.remaining_ms = self.interval_ms
            return

        if self.loadout is None:  # started mid-stage: adopt what the game has
            self.loadout = list(self.pp.read(RT_LOADOUT, 3))

        if st != ST_PLAY:
            return  # timer frozen

        # Something else changed the loadout (e.g. the player loaded a savestate):
        # write ours back so the game and the overlay agree.
        rt = list(self.pp.read(RT_LOADOUT, 3))
        if rt != self.loadout:
            self.apply(self.loadout, f"game had {rt}, e.g. savestate load", count=False)

        if self.energy_max is not None:
            if self.pp.read_u8(ENERGY_MAX) < self.energy_max:
                self.pp.write_u8(ENERGY_MAX, self.energy_max)
            # Lengthen the HUD bar to match, or energy above the old max is drawn
            # past the top of the frame.
            if self.pp.read_u16(HUD_EN_LEN) < self.energy_max:
                self.pp.write_u16(HUD_EN_LEN, self.energy_max)

        self.remaining_ms -= dt_ms
        if self.remaining_ms <= 0:
            self.apply(self.pick(), "timer")
            self.remaining_ms = self.interval_ms


class WrongGame(Exception):
    pass


def check_game(pp: PPSSPP) -> None:
    g = (pp.game_status().get("game") or {})
    if g.get("id") != GAME_ID or g.get("version") != GAME_VER:
        raise WrongGame(f"no {GAME_ID} v{GAME_VER} loaded (got {g.get('id')} {g.get('version')})")


def main(argv: list[str]) -> int:
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--interval", type=float, default=30.0, help="seconds of play per roll (30)")
    ap.add_argument("--energy-max", type=int, default=32, metavar="N",
                    help="keep the weapon-energy max at >= N while playing (default 32; 0 = off)")
    ap.add_argument("--no-stage-roll", action="store_true",
                    help="don't roll on stage entry (keep the equip-screen loadout until the timer)")
    ap.add_argument("--seed", type=int, default=None)
    ap.add_argument("--stream", type=Path, default=DEFAULT_STREAM)
    ap.add_argument("--duration", type=float, default=None, help="stop after N seconds (testing)")
    a = ap.parse_args(argv)
    if a.interval < 1:
        ap.error("--interval must be >= 1")
    if not 0 <= a.energy_max <= 255:
        ap.error("--energy-max must be 0..255")
    if a.energy_max == 0:
        a.energy_max = None

    a.stream.parent.mkdir(parents=True, exist_ok=True)
    rng = random.Random(a.seed)
    print(f"Randomizer on: every {a.interval:g}s of play"
          + (f", energy max >= {a.energy_max}" if a.energy_max else "")
          + ". Ctrl+C to stop.")
    t0 = time.monotonic()
    timed_out = lambda: a.duration is not None and time.monotonic() - t0 >= a.duration
    r = None
    waiting_msg = None
    try:
        while not timed_out():
            # One connection session. On disconnect / wrong game: overlay off, retry.
            try:
                with PPSSPP() as pp:
                    check_game(pp)
                    if r is None:
                        r = Randomizer(pp, a.interval, a.energy_max, not a.no_stage_roll,
                                       a.stream, rng)
                    else:  # reconnected: keep timer and loadout, re-read the state
                        r.pp, r.state = pp, None
                    print("Connected to PPSSPP.")
                    waiting_msg = None
                    last_us = None
                    last_stream = 0.0
                    while not timed_out():
                        now = time.monotonic()
                        # Count emulated time, so pausing PPSSPP itself (or a debugger
                        # pause) freezes the timer. Clamp jumps from savestate loads.
                        us = pp.cpu_status()["us"]
                        dt = 0.0 if last_us is None else min(max(us - last_us, 0) / 1000, 200.0)
                        last_us = us
                        r.step(dt)
                        if now - last_stream >= STREAM_S:
                            write_stream(a.stream, r.stream_state())
                            last_stream = now
                        time.sleep(max(0.0, POLL_S - (time.monotonic() - now)))
            except (PPSSPPError, OSError, WrongGame, ConnectionClosed) as e:
                write_stream(a.stream, {"active": False})
                msg = str(e) or type(e).__name__
                if msg != waiting_msg:
                    print(f"Waiting for PPSSPP / the game ({msg}); retrying every {RETRY_S:g}s...")
                    waiting_msg = msg
                time.sleep(RETRY_S)
    except KeyboardInterrupt:
        pass
    write_stream(a.stream, {"active": False})
    print("Randomizer off.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
