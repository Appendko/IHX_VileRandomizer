"""Measure what a weapon does to a boss: loads a savestate, fires, logs every HP drop.

  python tools/attr_probe.py STATE SLOT WEAPON [--word 0x4001] [--one-shot] [--any-target]

SLOT 0 arm, 1 shoulder, 2 leg. --word replaces the weapon's damage word against the target.
--one-shot stops firing after the first hit (how often does one shot hit?). JP version.
Only touches memory; load a savestate to undo.
"""
import argparse
import struct
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from ppsspp_client import PPSSPP  # noqa: E402
from snapshot import resolve_state  # noqa: E402

DMG_TABLE, HIT = 0x089ADBC0, 0x088379D8          # damage routine (a0 = target, a1 = shot)
HP, ENERGY, LOADOUT, HP_MAX = 0x08A3262C, 0x08A3264C, 0x08A3267A, 0x08A3267F
BUTTON = ("square", "triangle", "circle")
MAVERICKS = (4, 7, 8, 9, 10, 11, 15, 16)
FRAME = 1 / 60


def main(argv):
    ap = argparse.ArgumentParser()
    ap.add_argument("state")
    ap.add_argument("slot", type=int)
    ap.add_argument("weapon", type=int)
    ap.add_argument("--word", type=lambda s: int(s, 0))
    ap.add_argument("--one-shot", action="store_true")
    ap.add_argument("--any-target", action="store_true", help="also non-boss targets (smoke test)")
    ap.add_argument("--frames", type=int, default=180)
    o = ap.parse_args(argv)
    g = o.slot * 15 + o.weapon
    col = 25 + {25: 26, 26: 25}.get(g, g)
    btn = BUTTON[o.slot]
    with PPSSPP() as pp:
        pp.state_load(resolve_state(o.state))
        pp.pause()
        pp.write_u8(LOADOUT + o.slot, o.weapon)
        hp_max = pp.read_u8(HP_MAX)               # Vile's HP is refilled all the time
        if o.word is not None:
            for r in range(22) if o.any_target else MAVERICKS:
                pp.write_u16(DMG_TABLE + r * 146 + col * 2, o.word)

        def tick(n, fire, frames):
            pp.write_u32(HP, hp_max)
            pp.write(ENERGY, struct.pack("<f", 32.0))
            pp.buttons(**{btn: fire and n % 8 < 4})
            pp.request("cpu.runUntilTime", relativeUs=int(frames * FRAME * 1e6))
            end = time.monotonic() + 1.0          # poll: the "stepping" broadcast can be missed
            while not pp.cpu_status()["stepping"]:
                if time.monotonic() > end:
                    pp.pause()

        target = None
        pp.cpu_breakpoint(HIT)
        try:
            for n in range(0, 600, 4):
                tick(n, True, 4)
                if pp.get_reg("pc") == HIT:
                    t = pp.get_reg("a0")
                    if o.any_target or pp.read_u8(t + 0x314) in MAVERICKS:
                        target = t
                        break
        finally:
            pp.cpu_breakpoint_remove(HIT)
        if target is None:
            print("no hit in 10 s: move closer to the boss or use another savestate")
            pp.buttons(**{btn: False})
            return 1
        cls = pp.read_u8(target + 0x314)
        print(f"target {target:#x} class {cls}, word {pp.read_u16(DMG_TABLE + cls * 146 + col * 2):#06x}")
        pp.write_u16(target + 0x30C, 120)
        last, drops, actions = 120, [], []
        if o.one_shot:
            pp.buttons(**{btn: False})
        pp.resume()
        t0, n, frame = pp.cpu_status()["us"], 0, 0
        while frame < o.frames:                   # the game runs; time = emulated time
            frame = round((pp.cpu_status()["us"] - t0) * 60 / 1e6)
            pp.write_u32(HP, hp_max)
            pp.write(ENERGY, struct.pack("<f", 32.0))
            if not o.one_shot:
                pp.buttons(**{btn: frame % 8 < 4})
            hp, act = pp.read_u16(target + 0x30C), pp.read_u8(target + 0x25)
            if hp < last:
                drops.append((frame, last - hp))
            last, n = hp, n + 1
            if not actions or actions[-1][1] != act:
                actions.append((frame, act))
        pp.buttons(**{btn: False})
        print(f"{n} samples")
        print("HP drops (frame, amount):", drops)
        print("total", sum(d for _, d in drops), "in", o.frames, "frames")
        print("target action changes (frame, value):", actions)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
