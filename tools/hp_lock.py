"""Test helper: keep Vile's HP from dropping (for making savestates, e.g. a boss at one hit left).

(Addresses quoted here are JP; the tool takes the running version's from tools/versions.py.)

Writes player HP (0x08A3262C) back to the target whenever it is lower, only while the game
state (0x08A271D0) is 3 = playing. Never writes while dying, respawning, paused, in READY or
in menus, so pit/instant deaths still happen normally. Can run next to tools/randomizer.py.

The target never exceeds the current HP max (0x08A3267F: 16 + 2 per life-up), so a new
run without life-ups is kept at 16, not pushed above its bar.

Usage:
  python tools/hp_lock.py           # keep HP full (= HP max)
  python tools/hp_lock.py --hp 8    # keep HP at 8 (or HP max if lower)
Stop with Ctrl+C.
"""
from __future__ import annotations

import argparse
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from ppsspp_client import PPSSPP  # noqa: E402
from game_state import ST_PLAY  # noqa: E402
from randomizer import check_game  # noqa: E402



def main(argv: list[str]) -> int:
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    ap = argparse.ArgumentParser(description="Keep Vile's HP from dropping (test helper).")
    ap.add_argument("--hp", type=int, default=32, help="HP to keep (1..32, default 32 = full); capped at HP max")
    ap.add_argument("--duration", type=float, default=None, help="stop after N seconds")
    a = ap.parse_args(argv)
    if not 1 <= a.hp <= 32:
        ap.error("--hp must be 1..32")
    with PPSSPP() as pp:
        A = check_game(pp)   # address table (versions.py): HP u32, HP_MAX u8
        print(f"HP lock on: HP kept at min({a.hp}, HP max) while playing. Ctrl+C to stop.")
        t0 = time.monotonic()
        try:
            while a.duration is None or time.monotonic() - t0 < a.duration:
                if pp.read_u8(A.STATE) == ST_PLAY:
                    hp = pp.read_u32(A.HP)
                    hp_max = pp.read_u8(A.HP_MAX)
                    target = min(a.hp, hp_max) if 1 <= hp_max <= 32 else 0
                    if 0 < hp < target:
                        pp.write_u32(A.HP, target)
                time.sleep(0.05)
        except KeyboardInterrupt:
            pass
    print("HP lock off.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
