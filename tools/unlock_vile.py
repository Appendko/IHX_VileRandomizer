"""Helper: unlock Vile mode in New Game without clearing X's story.

Run it at the title screen. Sets bit 0 of the game's unlock byte (JP 0x08A31D00, US 0x08A32380).
The game saves the byte with its system data, so Vile mode stays unlocked.

Usage:
  python tools/unlock_vile.py
"""
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from ppsspp_client import PPSSPP  # noqa: E402
from randomizer import check_game  # noqa: E402


def main() -> int:
    with PPSSPP() as pp:
        A = check_game(pp)
        v = pp.read_u8(A.UNLOCKS)
        if v & 1:
            print("Vile mode is already unlocked.")
        else:
            pp.write_u8(A.UNLOCKS, v | 1)
            print("Vile mode unlocked: choose New Game.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
