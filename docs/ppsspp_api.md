# PPSSPP WebSocket debugger — verified facts (v2.0.1)

Source: PPSSPP tag `v2.0.1` (commit 267700ba), `Core/Debugger/WebSocket.cpp`,
`Core/Debugger/WebSocket/*.cpp`, `Core/WebServer.cpp`. A sparse checkout is in
`ref/ppsspp_src/` (gitignored). These come from reading the code; "Tested" says
what has also been checked live.

## Connection

| Item | Value | Tested |
|------|-------|--------|
| URL | `ws://127.0.0.1:<port>/debugger` | yes, 2026-12-19 |
| Subprotocol | `debugger.ppsspp.org` | yes |
| Port | `RemoteISOPort` in `memstick/PSP/SYSTEM/ppsspp.ini` (49278 now). PPSSPP writes back the port it actually bound | yes (49278) |
| Bind | **NOT loopback-only.** Observed listening on `::` (all interfaces) and reachable via 192.168.232.1 despite `RemoteDebuggerLocal = True`. That setting isn't what picks the bind; `WebServerSetLoopbackOnly()` does (set elsewhere). Windows Firewall is the only barrier from the network | yes |
| Start | `RemoteDebuggerOnStartup = True` (set) | yes |
| Origin | browser pages must come from localhost or the official debugger; non-browser clients send no Origin → allowed | no |
| Handshake | send `version` first (name, version) → reply has name, version, pid, path | yes |

Messages are JSON text frames `{"event": NAME, ...}`. An optional `ticket` is echoed in
the reply and in `error` events, so it's used to match replies. Some requests have no
reply, only a later broadcast: `cpu.stepping` → `cpu.stepping` event; `cpu.resume` →
`cpu.resume` event; `cpu.step*` / `cpu.runUntil` → `cpu.stepping`.

## Capabilities (Phase 1 checklist)

| Need | Event(s) | Notes |
|------|----------|-------|
| Read memory | `memory.read` (base64), `memory.read_u8/u16/u32`, `memory.readString` | |
| Write memory | `memory.write` (base64), `memory.write_u8/u16/u32` | |
| Search | `memory.search` (u8/u16/u32/float/bytes, mask, align) | handy for Phase 2 |
| Pause / resume | `cpu.stepping` / `cpu.resume`; `cpu.status` | |
| Run N seconds | `cpu.runUntilTime` (`relativeUs`) → then `cpu.stepping` | repeatable timing |
| Step | `cpu.stepInto/Over/Out`, `cpu.runUntil` | |
| Breakpoints | `cpu.breakpoint.add`, `memory.breakpoint.add` (read/write/change, condition, log, logFormat) | log-only BPs avoid stopping |
| Registers | `cpu.getReg`, `cpu.getAllRegs`, `cpu.setReg` | |
| Disassembly | `memory.disasm` (`compact: true` → text lines) | |
| Buttons | `input.buttons.press` (button, duration in frames), `input.buttons.send` (hold/release map), `input.analog.send` | press needs the game running |
| Screenshot | `gpu.buffer.screenshot` (`type: uri` → PNG data URI) | **only while CPU or GPU is stepping** (error "Neither CPU or GPU is stepping"); the client pauses/resumes around it. Black while display is off. PPSSPP's own UI ("開發選單" button, utility dialogs) shows in the image |
| Savestate | `game.state.load` / `game.state.save` (`path` or `slot`, `wait`) | **supported**: no hotkey fallback needed. Queued until the next frame runs |
| Speed | `game.speed.set` (percent, fastForward) | |
| Game info | `game.status` (id, version, title, paused) | |
| Broadcasts | `game.start/quit/pause/resume`, `cpu.stepping/resume`, `log` | |

Button names: cross, circle, triangle, square, up, down, left, right, start, select,
ltrigger, rtrigger (+ device keys).

## Live test log (2026-12-19, PPSSPP pid 28760, game ULJM05043 1.02)

All passed: version handshake; game.status; memory.mapping (User Memory 0x08800000,
size 25165824 — confirms the user-RAM range); screenshot; press ○ (dismissed the boot
auto-save dialog); game.state.load of `the_equip_screen_0` (screenshot showed the
equip screen); pause (game time frozen); run_for 0.5 s (stopped exactly on target);
disasm; read_u32/read; range guard; exec breakpoint hit + removed; resume;
full 24 MiB snapshot in about 9 s.

Launching: `PPSSPPWindows64.exe "D:\Games\IHX_Rnd\emu\rom\Irregular Hunter X.iso"`
boots the game with the debugger up within ~8 s.

## Window messages for external tools (for the Phase 6 CT)

Verified in v2.0.1 `Windows/MainWindow.cpp` (lines ~91 and ~700). Window class `PPSSPPWnd`.

| Message | wParam | lParam | Returns |
|---|---|---|---|
| `0xB118` GET_BASE_POINTER | – | 0 / 1 | low / high 32 bits of `Memory::base` (host address of PSP address 0) |
| | – | 2 / 3 | low / high 32 bits of `&Memory::base` |
| `0xB119` GET_EMULATION_STATE | – | – | 1 if running in-game |
| `0xB11A` GET_CURRENT_GAMEID | 0–3 | – | 4 chars of the game ID per call, packed little-endian |
| `0xB11B` GET_MODULE_INFO | name ptr | 0/1/2 | module address / size / active |

Host address = base + PSP address (e.g. base + 0x08A271D0). Use it only at runtime;
docs keep PSP addresses. `0xB118` live-tested 2026-12-21: the selector is **lParam** (0 = low,
1 = high); wParam 1 just returned the low half again.

**JIT and direct writes:** writing game *code* with WriteProcessMemory (as Cheat Engine does) is
not seen by the JIT once that code has been compiled; a debugger `memory.write` is (it invalidates
the block). Data writes are fine either way.

## Tools

- `tools/ppsspp_client.py` — `PPSSPP` class + small CLI (status, read, u8/u16/u32,
  screenshot, load, save, press, disasm, pause, resume, mapping). Every memory access
  is checked to be inside 0x08800000–0x0A000000. Writes are API-only, not on the CLI.
- `tools/snapshot.py` — 24 MiB user-RAM dump (paused), optional `--state` first.
- `tools/diff.py` — pairwise diff, or `--group` (constant inside groups, different
  between them) with `--values` / `--range` / `--width` filters. Needs numpy.
