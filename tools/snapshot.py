#!/usr/bin/env python3
"""Dump PSP user RAM (0x08800000-0x0A000000, 24 MiB) to snapshots/<name>.bin.

The CPU is paused (stepping) during the dump so the copy is consistent, then resumed
unless --keep-paused. A <name>.json beside the dump records game id, time and source.

  python tools/snapshot.py NAME                       # dump the running game
  python tools/snapshot.py NAME --state FILE.ppst     # load a savestate first
  python tools/snapshot.py NAME --state FILE --settle 1.0   # run 1 s after loading
"""
from __future__ import annotations

import argparse
import json
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from ppsspp_client import PPSSPP, USER_RAM_END, USER_RAM_START, REPO  # noqa: E402

SNAP_DIR = REPO / "snapshots"
STATE_DIR = REPO / "emu" / "PPSSPP_201" / "memstick" / "PSP" / "PPSSPP_STATE"
CHUNK = 0x100000  # 1 MiB per request


def resolve_state(s: str) -> Path:
    p = Path(s)
    if not p.exists():
        p = STATE_DIR / s
        if not p.suffix:
            p = p.with_suffix(".ppst")
    if not p.exists():
        raise SystemExit(f"savestate not found: {s}")
    return p


def dump(pp: PPSSPP, start: int = USER_RAM_START, end: int = USER_RAM_END) -> bytes:
    out = bytearray()
    for a in range(start, end, CHUNK):
        out += pp.read(a, min(CHUNK, end - a))
    return bytes(out)


def take(pp: PPSSPP, name: str, state: str | None = None, settle: float = 0.0,
         keep_paused: bool = False) -> Path:
    meta = {"name": name, "time": time.strftime("%Y-%m-%d %H:%M:%S"),
            "base": f"0x{USER_RAM_START:08X}"}
    if state:
        sp = resolve_state(state)
        pp.state_load(sp)
        meta["state"] = sp.name
    if settle > 0:
        pp.run_for(settle)  # ends in stepping
        meta["settle_s"] = settle
    else:
        pp.pause()
    meta["game"] = pp.game_status().get("game")
    meta["cpu"] = pp.cpu_status()
    data = dump(pp)
    if not keep_paused:
        pp.resume()
    SNAP_DIR.mkdir(exist_ok=True)
    out = SNAP_DIR / f"{name}.bin"
    out.write_bytes(data)
    (SNAP_DIR / f"{name}.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False),
                                           encoding="utf-8")
    return out


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    ap.add_argument("name")
    ap.add_argument("--state", help="savestate file (path, or name in PPSSPP_STATE)")
    ap.add_argument("--settle", type=float, default=0.0, help="emulated seconds to run first")
    ap.add_argument("--keep-paused", action="store_true")
    a = ap.parse_args()
    with PPSSPP() as pp:
        out = take(pp, a.name, a.state, a.settle, a.keep_paused)
    print(f"wrote {out} ({out.stat().st_size:,} bytes)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
