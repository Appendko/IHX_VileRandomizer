"""Helper: refill every owned sub-tank whenever Vile is at the stage select / equip screen,
i.e. after a game over or a finished stage.

(Addresses quoted here are JP; the tool takes the running version's from tools/versions.py.)

Sub-tanks: save copy 0x08A271AC..AF, u8 each; 0xFF = not obtained, 0x00..0x20 = fill (0x20 = full).
The pause menu works on its own copy (0x08A32262..65) and writes it back to the save copy when it
closes, so this tool only writes the save copy and only at the stage select (never in a stage or a cutscene).
Can run next to tools/randomizer.py.

Usage:
  python tools/tank_refill.py
Stop with Ctrl+C.
"""
from __future__ import annotations

import argparse
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from ppsspp_client import PPSSPP  # noqa: E402
from game_state import StateTracker  # noqa: E402
from randomizer import check_game  # noqa: E402

TANK_FULL = 0x20
NOT_OWNED = 0xFF


def main(argv: list[str]) -> int:
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    ap = argparse.ArgumentParser(description="Refill owned sub-tanks at stage select.")
    ap.add_argument("--duration", type=float, default=None, help="stop after N seconds")
    a = ap.parse_args(argv)
    tracker = StateTracker()
    with PPSSPP() as pp:
        A = check_game(pp)   # address table (versions.py)
        print("Sub-tank refill on: owned tanks are filled at stage select. Ctrl+C to stop.")
        t0 = time.monotonic()
        last_us = None
        try:
            while a.duration is None or time.monotonic() - t0 < a.duration:
                us = pp.cpu_status()["us"]   # emulated time: a paused emulator doesn't count
                dt = 0.0 if last_us is None else min(max(us - last_us, 0) / 1000, 200.0)
                last_us = us
                tracker.update(pp.read_u8(A.STATE), dt)
                if tracker.at_select:
                    tanks = pp.read(A.TANKS, 4)
                    full = bytes(t if t == NOT_OWNED else TANK_FULL for t in tanks)
                    if full != tanks:
                        pp.write(A.TANKS, full)
                        print(f"[{time.strftime('%H:%M:%S')}] sub-tanks {tanks.hex(' ')} -> {full.hex(' ')}")
                time.sleep(0.1)
        except KeyboardInterrupt:
            pass
    print("Sub-tank refill off.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
