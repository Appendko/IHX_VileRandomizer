"""Helper: give the items that need Quick Homesick (shoulder #11), which a random loadout
usually doesn't have when you reach them:
  - Spark Mandrill life-up      = 0x08A271B4 bit 7 (0x80)
  - Boomerang Kuwanger sub-tank = 0x08A271B5 bit 3 (0x08) + the next free sub-tank slot,
                                  filled (0x08A271AC..AF: 0xFF = not owned, 0x20 = full)
Only while Vile is out of a stage (stage select / equip screen); each item at most once
(an item whose bit is already set is left alone). The game applies the life-up (HP max + 2)
at the next stage start. Can run next to tools/randomizer.py and tools/tank_refill.py.

Usage:
  python tools/give_items.py
Stop with Ctrl+C.
"""
from __future__ import annotations

import argparse
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from ppsspp_client import PPSSPP  # noqa: E402
from game_state import STATE, StateTracker  # noqa: E402
from randomizer import check_game  # noqa: E402

LIFEUPS = 0x08A271B4     # u8, one bit per stage
TANK_BITS = 0x08A271B5   # u8, one bit per sub-tank
TANKS = 0x08A271AC       # u8 x4, save copy
TANK_FULL = 0x20
NOT_OWNED = 0xFF
SPARK_LIFEUP = 0x80
KUWANGER_TANK = 0x08


def give(pp: PPSSPP) -> list[str]:
    """Give the missing items; returns what was given."""
    done = []
    life = pp.read_u8(LIFEUPS)
    if not life & SPARK_LIFEUP:
        pp.write_u8(LIFEUPS, life | SPARK_LIFEUP)
        done.append(f"Spark Mandrill life-up (life-ups {life:02x} -> {life | SPARK_LIFEUP:02x})")
    bits = pp.read_u8(TANK_BITS)
    if not bits & KUWANGER_TANK:
        tanks = bytearray(pp.read(TANKS, 4))
        if NOT_OWNED in tanks:   # always true unless the save is inconsistent
            tanks[tanks.index(NOT_OWNED)] = TANK_FULL
            pp.write(TANKS, bytes(tanks))
            pp.write_u8(TANK_BITS, bits | KUWANGER_TANK)
            done.append(f"Boomerang Kuwanger sub-tank (sub-tanks -> {tanks.hex(' ')})")
    return done


def main(argv: list[str]) -> int:
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    ap = argparse.ArgumentParser(description="Give the items that need Quick Homesick, at stage select.")
    ap.add_argument("--duration", type=float, default=None, help="stop after N seconds")
    a = ap.parse_args(argv)
    tracker = StateTracker()
    with PPSSPP() as pp:
        check_game(pp)
        print("Give items on: Spark Mandrill life-up + Boomerang Kuwanger sub-tank at stage select. Ctrl+C to stop.")
        t0 = time.monotonic()
        last_us = None
        try:
            while a.duration is None or time.monotonic() - t0 < a.duration:
                us = pp.cpu_status()["us"]   # emulated time: a paused emulator doesn't count
                dt = 0.0 if last_us is None else min(max(us - last_us, 0) / 1000, 200.0)
                last_us = us
                tracker.update(pp.read_u8(STATE), dt)
                if not tracker.in_stage:
                    for item in give(pp):
                        print(f"[{time.strftime('%H:%M:%S')}] gave {item}")
                time.sleep(0.1)
        except KeyboardInterrupt:
            pass
    print("Give items off.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
