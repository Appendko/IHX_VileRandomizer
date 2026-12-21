"""Read stage music straight from the player's own ISO (no hack data shipped).

  ISO9660 -> PSP_GAME/USRDIR/rockx_pack.loc (u32 offset/size pairs, one per pack entry)
          -> rockx_pack.dat entry = LINK archive: "LINK", u32 count, then count records of
             {u32 id, u32 offset (from the entry start), u32 size, u32 0}
  Sub-file id 0xFFFFss40 = sound table slot ss (0xFFFF0040 = slot 0 = the stage theme).
See docs/findings.md (2026-12-21, music fix).

  python tools/iso_pack.py ISO                 # list the pack entries
  python tools/iso_pack.py ISO ENTRY           # list the sound sub-files of one entry
"""
from __future__ import annotations

import struct
import sys
from pathlib import Path

SECTOR = 2048
THEME_ID = 0xFFFF0040


class Iso:
    def __init__(self, path: str | Path):
        self.path = Path(path)
        self.f = open(self.path, "rb")
        pvd = self._read(16 * SECTOR, SECTOR)
        if pvd[1:6] != b"CD001":
            raise ValueError(f"{self.path}: not an ISO9660 image")
        root = pvd[156:156 + 34]
        self.root = struct.unpack_from("<I", root, 2)[0], struct.unpack_from("<I", root, 10)[0]

    def close(self) -> None:
        self.f.close()

    def _read(self, pos: int, n: int) -> bytes:
        self.f.seek(pos)
        return self.f.read(n)

    def find(self, path: str) -> tuple[int, int]:
        """(byte offset in the image, size) of a file."""
        lba, size = self.root
        for part in path.strip("/").split("/"):
            d = self._read(lba * SECTOR, size)
            i, found = 0, None
            while i < len(d):
                n = d[i]
                if n == 0:                       # rest of this sector is padding
                    i = (i // SECTOR + 1) * SECTOR
                    continue
                nl = d[i + 32]
                name = d[i + 33:i + 33 + nl].decode("latin1").split(";")[0]
                if name.upper() == part.upper():
                    found = struct.unpack_from("<I", d, i + 2)[0], struct.unpack_from("<I", d, i + 10)[0]
                    break
                i += n
            if not found:
                raise FileNotFoundError(f"{path} not in {self.path}")
            lba, size = found
        return lba * SECTOR, size

    def read_file(self, path: str) -> bytes:
        pos, size = self.find(path)
        return self._read(pos, size)

    def game_id(self) -> str:
        """'ULJM05043' style id from UMD_DATA.BIN ('ULJM-05043|...')."""
        return self.read_file("UMD_DATA.BIN").split(b"|")[0].decode("ascii").replace("-", "")


class RockxPack:
    """rockx_pack.dat of an ISO (JP and US use the same layout)."""

    def __init__(self, iso: Iso):
        self.iso = iso
        loc = iso.read_file("PSP_GAME/USRDIR/rockx_pack.loc")
        self.entries = [struct.unpack_from("<II", loc, i) for i in range(0, len(loc) - 7, 8)]
        self.dat_pos, _ = iso.find("PSP_GAME/USRDIR/rockx_pack.dat")

    def link(self, entry: int) -> list[tuple[int, int, int]]:
        """[(id, offset, size)] of a LINK entry."""
        off, _ = self.entries[entry]
        head = self.iso._read(self.dat_pos + off, 8)
        if head[:4] != b"LINK":
            raise ValueError(f"entry {entry} is not a LINK archive")
        n = struct.unpack_from("<I", head, 4)[0]
        d = self.iso._read(self.dat_pos + off + 8, 16 * n)
        return [struct.unpack_from("<III", d, 16 * k) for k in range(n)]

    def sub(self, entry: int, sub_id: int) -> bytes:
        off, _ = self.entries[entry]
        for i, o, s in self.link(entry):
            if i == sub_id:
                return self.iso._read(self.dat_pos + off + o, s)
        raise KeyError(f"entry {entry} has no sub-file {sub_id:#x}")

    def theme(self, entry: int) -> bytes:
        data = self.sub(entry, THEME_ID)
        if data[:4] != b"RIFF" or data[8:12] != b"WAVE":
            raise ValueError(f"entry {entry} theme is not a RIFF/WAVE")
        return data


def main(argv: list[str]) -> int:
    if not argv:
        print(__doc__)
        return 1
    pack = RockxPack(Iso(argv[0]))
    if len(argv) == 1:
        for n, (o, s) in enumerate(pack.entries):
            print(f"{n:2} {o:#010x} {s:#09x}")
        return 0
    for i, o, s in pack.link(int(argv[1])):
        if i >> 16 == 0xFFFF:
            print(f"{i:#010x} slot {(i >> 8) & 0xFF:3} offset {o:#08x} size {s:#08x}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
