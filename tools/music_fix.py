"""Vile Music Fix from RAM: play X's stage theme in Vile mode, using the player's own ISO.

Does at runtime what the "Vile Music Fix" ISO patch does on disc, without shipping any audio:
the X-mode stage theme is read from the unpatched ISO, written to free RAM, and the stage's
sound table slot 0 is pointed at it. The game then plays, loops and restarts it (respawn) by
itself. Central Highway (stage 0) and the Sigma stages are left alone, like the patch does.

How the game plays music (docs/findings.md, 2026-12-21; docs/memory_map.md section 5a):
each scene load fills a 128-slot table of pointer/size pairs; slot 0 is the stage theme.
The theme starts ~9 s after the pack is read (a jingle plays first), and every respawn
replays slot 0.

Fail-safe: the 1 MB at 0x08F00000 was free in every test (findings.md, step 2) but that is
evidence, not proof. So the tool
  - writes there only if the area holds zeros or one of its own copies (else: game data,
    leave it alone and keep the Vile theme for the rest of the session);
  - compares the copy, a block per poll, while it is in use; if it changes, it points slot 0 back at the
    Vile theme (heard from the next music restart) and stops using the area.
--guard also arms a read/write watch over the area and checks PPSSPP's write tags and its
record of memory requests (allocations); every hit goes to the console and to music_guard.log
(code address included).

  python tools/music_fix.py                 # run beside the game (Ctrl+C to stop)
  python tools/music_fix.py --guard         # same, and report anything touching the area
  python tools/music_fix.py --iso PATH      # ISO other than the one PPSSPP reports

JP (ULJM05043 v1.02) and US (ULUS10068 v1.01).
"""
from __future__ import annotations

import argparse
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from ppsspp_client import PPSSPP, PPSSPPError  # noqa: E402
from iso_pack import Iso, RockxPack  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent

MUSIC_ADDR = {
    ("ULJM05043", "1.02"): dict(   # docs/memory_map.md 5a
        STAGE=0x08A271CC,   # u8 stage number (0 Central Highway, 1-8 Mavericks)
        MODE=0x089F1E77,    # u8 sound object +0x217: 0 X mode, 1 Vile mode
        SND_OFF=0x089F1C60, # u32[128] offsets in the bank (loader), ptr = base + offset
        SND_PTR=0x089F1E8C, # u32[128] sound pointers, slot 0 = stage theme
        SND_SIZE=0x089F208C,  # u32[128] sizes
        BANK_BASE=0x089B50D8,  # {u32 base, u32}[mode*16 + stage]
    ),
}
# US: the same objects + 0x680 (the usual data shift), the base table + 0x670 (rows 0 and 1
# identical to JP). Same pack entry numbers and theme sizes. Verified 2026-12-21.
MUSIC_ADDR[("ULUS10068", "1.01")] = {
    k: v + (0x670 if k == "BANK_BASE" else 0x680)
    for k, v in MUSIC_ADDR[("ULJM05043", "1.02")].items()}
# Free 1 MB (findings.md, step 2): the top of the zero area 0x08A45000-0x09000000. That area
# starts right after the last loaded module, so it is most likely the system's free pool, which
# hands out memory from the bottom up: the top end is the last part any new request would get.
FREE = 0x08F00000
FREE_SIZE = 0x100000
VILE_THEME_SIZE = 0xC6590   # the Vile stage theme, the same file in every Vile stage pack
CHECK_BLOCK = 0x4000       # bytes of the copy compared per poll while in use (in turn: full pass ~6 s)

# stage number -> X-mode pack entry holding that stage's theme (survey 2026-12-21)
X_PACK = {1: 23, 2: 27, 3: 31, 4: 35, 5: 39, 6: 43, 7: 47, 8: 53, 13: 48}  # 13: frozen Mammoth
VILE_PACK = {1: 25, 2: 29, 3: 33, 4: 37, 5: 41, 6: 45, 7: 50, 8: 55, 13: 51}
HIGHWAY_PACK = 18           # Vile Central Highway: the patch leaves its (Vile) theme alone


def stamp() -> str:
    return time.strftime("%H:%M:%S")


def load_themes(iso_path: Path, game_id: str) -> dict[int, bytes]:
    iso = Iso(iso_path)
    if iso.game_id() != game_id:
        raise SystemExit(f"{iso_path} is {iso.game_id()}, but the running game is {game_id}")
    pack = RockxPack(iso)
    # The ISO patch swaps the Vile stage packs' theme for an X theme re-encoded to the same
    # size, so compare contents: unpatched, pack 33's theme is Central Highway's (pack 18).
    vile = pack.theme(VILE_PACK[3])
    if len(vile) != VILE_THEME_SIZE or vile != pack.theme(HIGHWAY_PACK):
        raise SystemExit(f"{iso_path}: the Vile stage theme is not the original one: "
                         f"already patched (Vile Music Fix)? Then there is nothing to fix.")
    themes = {stage: pack.theme(entry) for stage, entry in X_PACK.items()}
    for stage, t in themes.items():
        if len(t) > FREE_SIZE:
            raise SystemExit(f"stage {stage}: theme too big ({len(t):#x})")
    return themes


class MusicFix:
    def __init__(self, p: PPSSPP, a: dict, themes: dict[int, bytes], log=print):
        self.p, self.a, self.log = p, a, log
        # the whole area as written: theme + zero padding, so leftovers are recognisable
        self.images = {s: t + bytes(FREE_SIZE - len(t)) for s, t in themes.items()}
        self.sizes = {s: len(t) for s, t in themes.items()}
        self.loaded: int | None = None     # stage whose image sits at FREE
        self.swap: dict | None = None      # slot 0 as the game had it, while ours is in use
        self.unsafe: str | None = None     # set once the area turned out not to be free
        self.check_at = 0                  # next block of the copy to compare

    # -- the area ----------------------------------------------------------------------
    def _area_ok_for(self, stage: int) -> bool:
        """Make the area hold `stage`'s image. False (and unsafe) if it holds anything else."""
        img = self.images[stage]
        cur = self.p.read(FREE, FREE_SIZE)          # always checked in full at a stage start
        if cur == img:
            self.loaded = stage
            return True
        if cur.count(0) != FREE_SIZE and cur not in self.images.values():
            self._mark_unsafe("the area holds data that is not ours")
            return False
        for off in range(0, FREE_SIZE, 0x10000):
            self.p.write(FREE + off, img[off:off + 0x10000])
        if self.p.read(FREE, FREE_SIZE) != img:
            raise PPSSPPError("theme copy did not read back equal")
        self.loaded = stage
        return True

    def _spots_ok(self) -> bool:
        """Compare the next block of the copy (round robin over the whole theme)."""
        if self.loaded is None:
            return False
        img, n = self.images[self.loaded], self.sizes[self.loaded]
        off = self.check_at if self.check_at < n else 0
        self.check_at = off + CHECK_BLOCK
        k = min(CHECK_BLOCK, n - off)
        return self.p.read(FREE + off, k) == img[off:off + k]

    def _mark_unsafe(self, why: str) -> None:
        if not self.unsafe:
            self.unsafe = why
            self.log(f"{stamp()} WARNING: {why} at {FREE:#010x}. The music fix stays off "
                     f"for this session (Vile theme as normal). Please report this.")

    # -- one poll ----------------------------------------------------------------------
    def tick(self) -> str | None:
        """One poll. Returns a message when it swapped (or restored) the theme."""
        a, p = self.a, self.p
        ptr = p.read_u32(a["SND_PTR"])
        if self.swap:
            size = p.read_u32(a["SND_SIZE"])
            # ours: pointing at the copy, or still 0 with our size (fill at the jingle's end)
            if not (ptr == FREE or (ptr == 0 and size == self.sizes[self.swap["stage"]])):
                self.swap = None           # new scene: the game rebuilt the table
            elif not self._spots_ok():
                return self._restore()
            else:
                return None
        if self.unsafe or p.read_u8(a["MODE"]) != 1:
            return None
        stage = p.read_u8(a["STAGE"])
        if stage not in self.images:
            return None
        if p.read_u32(a["SND_SIZE"]) != VILE_THEME_SIZE:
            return None                    # not loaded yet, or already swapped
        # Stage load: 0x08915B68 clears the table, the loader writes offset[i] then size[i]
        # (0x08924030 / 0x08924054) while streaming the pack, and 0x08915938 computes
        # ptr[i] = base + offset[i] only at the end of the stage-start jingle, just before
        # the theme starts. So before the fill (ptr 0) we change offset[0] and the fill
        # builds our pointer; after it (tool started mid-stage) we change the pointer,
        # which the game uses from the next respawn on.
        base = p.read_u32(a["BANK_BASE"] + p.read_u8(a["MODE"]) * 0x80 + stage * 8)
        if not 0x08800000 <= base < 0x0A000000:
            return None
        off0 = p.read_u32(a["SND_OFF"])
        if ptr == 0:
            how = "before the fill"
        elif ptr == (base + off0) & 0xFFFFFFFF and p.read(ptr, 4) == b"RIFF":
            how = "after the fill: from the next respawn"
        else:
            return None
        if not self._area_ok_for(stage):
            return None
        p.pause()                          # the words change together
        try:
            if p.read_u32(a["SND_PTR"]) != ptr:   # the fill ran meanwhile: next poll
                return None
            p.write_u32(a["SND_OFF"], (FREE - base) & 0xFFFFFFFF)
            if ptr:
                p.write_u32(a["SND_PTR"], FREE)
            p.write_u32(a["SND_SIZE"], self.sizes[stage])
        finally:
            p.resume()
        self.swap = dict(stage=stage, off=off0, ptr=(base + off0) & 0xFFFFFFFF)
        return (f"stage {stage}: X theme (pack {X_PACK[stage]}, {self.sizes[stage]:#x} bytes)"
                f" -> slot 0 ({how})")

    def _restore(self) -> str:
        """The copy changed while in use: give slot 0 the game's own theme back."""
        a, p, s = self.a, self.p, self.swap
        p.pause()
        try:
            ptr = p.read_u32(a["SND_PTR"])
            if ptr in (FREE, 0):           # 0: before the fill, which then uses the offset
                p.write_u32(a["SND_OFF"], s["off"])
                if ptr == FREE:
                    p.write_u32(a["SND_PTR"], s["ptr"])
                p.write_u32(a["SND_SIZE"], VILE_THEME_SIZE)
        finally:
            p.resume()
        self.swap, self.loaded = None, None
        self._mark_unsafe("the theme copy was changed by the game")
        return f"stage {s['stage']}: slot 0 back to the Vile theme ({s['ptr']:#010x})"


class Guard:
    """Report anything that reads, writes or allocates the area.

    - CPU reads/writes: a log-only memory breakpoint over the area.
    - Writes by file reads / bulk copies (which breakpoints miss): PPSSPP's write tags.
    - Memory requests (sceKernelAllocPartitionMemory, module loads): PPSSPP's alloc tags.
    """
    TAGS_EVERY = 2.0

    def __init__(self, p: PPSSPP, logfile: Path):
        self.p, self.logfile = p, logfile
        self.seen_pcs: dict[str, int] = {}
        self.seen_tags: set[tuple] = set()
        self.next_tags = 0.0
        p.request("memory.breakpoint.add", address=FREE, size=FREE_SIZE, read=True,
                  write=True, enabled=False, log=True, logFormat="GUARD pc={pc} ra={ra}")
        self.log(f"{stamp()} guard on: read/write/allocation watch "
                 f"{FREE:#010x}-{FREE + FREE_SIZE:#010x}")
        for e in self._tags():
            self.seen_tags.add(e)
            self.log(f"{stamp()} GUARD already there: {self._fmt(e)}")

    def log(self, msg: str) -> None:
        print(msg, flush=True)
        with open(self.logfile, "a", encoding="utf-8") as f:
            f.write(msg + "\n")

    def _tags(self) -> list[tuple]:
        out = []
        for typ in ("write", "alloc", "suballoc"):
            r = self.p.request("memory.info.list", address=FREE, size=FREE_SIZE, type=typ,
                               timeout=30)
            for e in r["extents"]:
                if typ == "write" and e["tag"] == "MemInitU":
                    continue                           # the kernel's zero-fill at boot
                if typ != "write" and not e.get("allocated", True):
                    continue                           # a freed block: nothing there now
                out.append((typ, e["address"], e["size"], e["pc"], e["tag"]))
        return out

    @staticmethod
    def _fmt(e: tuple) -> str:
        typ, addr, size, pc, tag = e
        what = "write tag" if typ == "write" else "memory request (" + typ + ")"
        return f"{what} {addr:#010x}+{size:#x} pc={pc:#010x} {tag}"

    def poll(self) -> None:
        for m in self.p.drain_events():
            msg = m.get("message", "") if m.get("event") == "log" else ""
            if "GUARD" not in msg:
                continue
            pc = msg.split("pc=")[1].split()[0] if "pc=" in msg else "?"
            n = self.seen_pcs.get(pc, 0) + 1
            self.seen_pcs[pc] = n
            if n in (1, 10, 100, 1000):
                self.log(f"{stamp()} GUARD HIT #{n} from pc {pc}: {msg.strip()}")
        if time.monotonic() >= self.next_tags:
            self.next_tags = time.monotonic() + self.TAGS_EVERY
            for e in self._tags():
                if e in self.seen_tags:
                    continue
                self.seen_tags.add(e)                  # (debugger writes leave no tag)
                self.log(f"{stamp()} GUARD {self._fmt(e)}")

    def close(self) -> None:
        try:
            self.p.request("memory.breakpoint.remove", address=FREE, size=FREE_SIZE)
        except PPSSPPError:
            pass
        self.log(f"{stamp()} guard off; hits by pc: {self.seen_pcs or 'none'}")


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--iso", help="game ISO (default: the one PPSSPP has open)")
    ap.add_argument("--guard", action="store_true",
                    help="watch the area for reads/writes by the game; log to music_guard.log")
    ap.add_argument("--guard-log", default="music_guard.log", help="guard log file")
    ap.add_argument("--interval", type=float, default=0.1, help="poll interval, s")
    ap.add_argument("--once", action="store_true", help="poll once and exit (tests)")
    args = ap.parse_args(argv)
    with PPSSPP() as p:
        g = p.game_status().get("game") or {}
        a = MUSIC_ADDR.get((g.get("id"), g.get("version")))
        if not a:
            print(f"unsupported game {g.get('id')} v{g.get('version')} "
                  f"(music fix: JP ULJM05043 v1.02, US ULUS10068 v1.01)")
            return 2
        iso = Path(args.iso or p.info.get("path", ""))
        if not iso.is_absolute():
            iso = ROOT / iso
        themes = load_themes(iso, g["id"])
        print(f"ISO {iso.name}: {len(themes)} X stage themes read; watching (Ctrl+C stops)")
        guard = Guard(p, Path(args.guard_log)) if args.guard else None
        fix = MusicFix(p, a, themes, log=guard.log if guard else print)
        try:
            while True:
                msg = fix.tick()
                if msg:
                    (guard.log if guard else print)(f"{stamp()} {msg}")
                if guard:
                    guard.poll()
                else:
                    p.drain_events()
                if args.once:
                    return 0
                time.sleep(args.interval)
        except KeyboardInterrupt:
            return 0
        finally:
            if guard:
                guard.close()


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
