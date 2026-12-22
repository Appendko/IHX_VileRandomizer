"""Write tools/attr_vanilla.json: the original weapon tables, cut from a RAM dump.

  python tools/snapshot.py begin_stage_loadout_0 --state begin_stage_loadout_0
  python tools/make_attr_vanilla.py snapshots/begin_stage_loadout_0.bin

Take the dump from a savestate made without the attribute randomizer (JP version).
Table formats: docs/memory_map.md 5c.
"""
import json
import struct
import sys
from pathlib import Path

RAM = 0x08800000
WE_BLOCK, WE_SIZE = 0x089AEFF0, 216
DMG_TABLE, DMG_ROWS, DMG_COLS = 0x089ADBC0, 22, 73
FIRST_ID, WEAPONS = 25, 45


def main(argv):
    ram = Path(argv[0]).read_bytes()
    we = ram[WE_BLOCK - RAM:][:WE_SIZE]
    rows = []
    for r in range(DMG_ROWS):
        at = DMG_TABLE - RAM + r * DMG_COLS * 2 + FIRST_ID * 2
        rows.append(list(struct.unpack_from(f"<{WEAPONS}H", ram, at)))
    out = Path(__file__).resolve().parent / "attr_vanilla.json"
    out.write_text(json.dumps({"we_block": we.hex(), "damage": rows}) + "\n", encoding="utf-8")
    print("wrote", out)


if __name__ == "__main__":
    main(sys.argv[1:])
