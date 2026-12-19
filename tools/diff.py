#!/usr/bin/env python3
"""Compare RAM snapshots from tools/snapshot.py (needs numpy).

Pairwise: list changed bytes, grouped into runs.
  python tools/diff.py A B [--max 200]

Groups: find bytes that are constant inside each group but differ between groups.
This is the main search tool: e.g. loadout 0 vs loadout 1, each seen in two scenes.
  python tools/diff.py --group equip_0,begin_0 --group equip_1,begin_1

Filters (both modes):
  --range 0x08A00000:0x08B00000   only this address range
  --values 0-14                   only where every snapshot's byte is in this set
  --width 1|2|4                   report values as u8/u16/u32 (little endian)
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from ppsspp_client import USER_RAM_START, REPO  # noqa: E402

SNAP_DIR = REPO / "snapshots"


def load(name: str) -> np.ndarray:
    p = Path(name)
    if not p.exists():
        p = SNAP_DIR / (name if name.endswith(".bin") else name + ".bin")
    return np.frombuffer(p.read_bytes(), dtype=np.uint8)


def parse_values(s: str) -> np.ndarray:
    vals = set()
    for part in s.split(","):
        if "-" in part:
            a, b = part.split("-")
            vals.update(range(int(a, 0), int(b, 0) + 1))
        else:
            vals.add(int(part, 0))
    return np.array(sorted(vals), dtype=np.uint8)


def runs(idx: np.ndarray, gap: int = 1):
    """Group sorted indices into (start, end_exclusive) runs."""
    if idx.size == 0:
        return []
    breaks = np.where(np.diff(idx) > gap)[0]
    starts = np.concatenate(([idx[0]], idx[breaks + 1]))
    ends = np.concatenate((idx[breaks], [idx[-1]])) + 1
    return list(zip(starts.tolist(), ends.tolist()))


def fmt(arr: np.ndarray, off: int, n: int, width: int) -> str:
    seg = arr[off:off + max(n, width)]
    if width == 1:
        return seg[:n].tobytes().hex(" ")
    vals = []
    for o in range(0, max(n, width), width):
        b = arr[off + o:off + o + width].tobytes()
        if len(b) == width:
            vals.append(str(int.from_bytes(b, "little")))
    return " ".join(vals)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    ap.add_argument("snaps", nargs="*")
    ap.add_argument("--group", action="append", default=[])
    ap.add_argument("--range")
    ap.add_argument("--values")
    ap.add_argument("--width", type=int, default=1, choices=(1, 2, 4))
    ap.add_argument("--max", type=int, default=200, help="max runs to print")
    a = ap.parse_args()

    if a.group:
        groups = [[load(n) for n in g.split(",")] for g in a.group]
        names = [g.split(",") for g in a.group]
    elif len(a.snaps) >= 2:
        groups = [[load(n)] for n in a.snaps]
        names = [[n] for n in a.snaps]
    else:
        ap.error("give two snapshots, or --group twice or more")

    size = min(s.size for g in groups for s in g)
    mask = np.ones(size, dtype=bool)
    reps = []
    for g in groups:
        ref = g[0][:size]
        for s in g[1:]:
            mask &= s[:size] == ref           # constant within the group
        reps.append(ref)
    differ = np.zeros(size, dtype=bool)
    for r in reps[1:]:
        differ |= r != reps[0]                # differs between groups
    mask &= differ

    if a.range:
        lo, hi = (int(x, 0) - USER_RAM_START for x in a.range.split(":"))
        rmask = np.zeros(size, dtype=bool)
        rmask[max(lo, 0):min(hi, size)] = True
        mask &= rmask
    if a.values:
        allowed = parse_values(a.values)
        for g in groups:
            for s in g:
                mask &= np.isin(s[:size], allowed)

    idx = np.nonzero(mask)[0]
    rs = runs(idx)
    print(f"{idx.size} bytes in {len(rs)} runs  ({' | '.join(','.join(n) for n in names)})")
    for start, end in rs[:a.max]:
        addr = USER_RAM_START + start
        n = end - start
        cols = "  |  ".join(fmt(r, start, n, a.width) for r in reps)
        print(f"0x{addr:08X} +{n:<4} {cols}")
    if len(rs) > a.max:
        print(f"... {len(rs) - a.max} more runs")
    return 0


if __name__ == "__main__":
    sys.exit(main())
