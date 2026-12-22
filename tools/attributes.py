"""Weapon traits and boss weaknesses: turns a run code into table contents. No game access.

Weapons are numbered 0-44: slot * 15 + index (arm, shoulder, leg; docs/vava_weapons.md order).
Integer-only random numbers, so the Cheat Engine port gives the same set for the same code.
The rules are explained in README.md, "Weapon traits + boss weaknesses".
Tables: docs/memory_map.md 5c.
"""
from __future__ import annotations

import json
import struct
from collections import Counter
from pathlib import Path

_V = json.loads((Path(__file__).resolve().parent / "attr_vanilla.json").read_text(encoding="utf-8"))
VANILLA_WE = bytes.fromhex(_V["we_block"])      # energy block, 216 bytes
VANILLA_DMG = _V["damage"]                      # [22 target classes][45 columns, ids 25-69]
ROWS, WEAPONS = 22, 45
MAX_CODE = 99999
WE_CAP = 32.0

# Offsets in the energy block
ARM_WE, SHOULDER_WE, SHOTS, LEG_WE, LEG_CHARGE, LEG_FRAMES_N = 0, 0x3C, 0x78, 0x88, 0xC4, 5
FLAME_FRAMES = (40, 50, 32, 40, 1)              # leg #10-14; #14 is charged once

# key: (chance %, damage num/den, energy num/den, fire rate num/den). Use effect(): some weapons
# can't have all of it.
TRAITS = {
    "standard":  (24, (1, 1), (1, 1), (1, 1)),
    "heavy":     (18, (2, 1), (2, 1), (1, 1)),
    "light":     (16, (1, 2), (1, 4), (2, 1)),
    "rapid":     (16, (1, 1), (1, 1), (2, 1)),
    "wasted":    (14, (1, 2), (3, 2), (1, 1)),
    "giants":    (4,  (3, 1), (3, 1), (1, 1)),
    "fairys":    (4,  (1, 1), (1, 8), (2, 1)),
    "legendary": (4,  (2, 1), (1, 2), (3, 2)),
}
# Never faster: Triple 7 (already at the limit) and the flamethrowers (cutting a flame leaves Vile stuck)
FIXED_RATE = {4, 40, 41, 42, 43, 44}
VANILLA_DELAY = bytes([7, 3, 4, 20, 2, 10, 10, 10, 10, 10, 2, 2, 2, 60, 2])   # arm: frames between shots
# Target class of each Maverick -> the X1 weapon icon that stands for its weakness
MAVERICKS = {4: "OCT", 7: "MAM", 8: "EAG", 9: "MAN", 10: "KUW", 11: "PEN", 15: "CHA", 16: "ARM"}
MAX_WEAK_PER_WEAPON = 2                         # the overlay has room for two element icons

DEFLECT, PIERCE, REACTION, WEAK = 0x8000, 0x4000, 0x0700, 0x0300


class Rng:
    """xorshift32"""
    def __init__(self, code: int, stream: int):
        self.s = (code * 0x9E3779B1 + stream * 0x85EBCA77) & 0xFFFFFFFF or 1
        for _ in range(8):
            self.next()

    def next(self) -> int:
        s = self.s
        s ^= (s << 13) & 0xFFFFFFFF
        s ^= s >> 17
        s ^= (s << 5) & 0xFFFFFFFF
        self.s = s
        return s

    def below(self, n: int) -> int:
        return (self.next() >> 8) % n


def column(g: int) -> int:
    """Damage column of weapon g (Metal Crescent and Quick Homesick are swapped in the game)."""
    return {25: 26, 26: 25}.get(g, g)


def editable(word: int) -> bool:
    """False for no collision (0), deflected hits and special damage values."""
    return not word & DEFLECT and 0 < word & 0xFF < 0x7F


def _f32(off: int) -> float:
    return struct.unpack_from("<f", VANILLA_WE, off)[0]


def we_offsets(g: int) -> list[int]:
    """Where weapon g's energy values are in the block (flamethrowers have two)."""
    slot, i = divmod(g, 15)
    offs = [(ARM_WE, SHOULDER_WE, LEG_WE)[slot] + 4 * i]
    if slot == 2 and i >= 10:
        offs.append(LEG_CHARGE + 4 * (i - 10))
    return offs


def press_we(g: int) -> float:
    """Original energy of one press (whole burst / flame)."""
    slot, i = divmod(g, 15)
    v = _f32(we_offsets(g)[-1])
    if slot == 1:
        v *= VANILLA_WE[SHOTS + i]
    elif slot == 2 and i >= 10:
        v *= FLAME_FRAMES[i - 10]
    return round(v, 3)


def _power(g: int) -> int:
    """Usual damage: the most common value on the 8 Mavericks (ties: the higher one)."""
    c = Counter(VANILLA_DMG[r][column(g)] & 0xFF for r in MAVERICKS
                if editable(VANILLA_DMG[r][column(g)]))
    return max(c, key=lambda v: (c[v], v))


POWER = [_power(g) for g in range(WEAPONS)]


def allowed_traits(g: int) -> list[str]:
    return [k for k, (_, _, (n, d), _) in TRAITS.items()
            if (n <= d or press_we(g) * n / d <= WE_CAP) and not (k == "rapid" and g in FIXED_RATE)]


def effect(g: int, k: str) -> tuple:
    """(damage, energy, fire rate) factors, each (num, den), of trait k on weapon g."""
    _, dmg, we, rate = TRAITS[k]
    if k == "light" and (POWER[g] == 1 or g in FIXED_RATE):
        return (1, 1), (1, 2), (1, 1)               # can't be weaker / faster: only cheaper
    return dmg, we, (1, 1) if g in FIXED_RATE else rate


def scaled_delay(v: int, n: int, d: int) -> int:
    return max(1, (v * d + n // 2) // n)


class AttributeSet:
    """Everything one run changes. .we = the 216-byte energy block, .damage = 22 rows of 45 words,
    .delay = the 15 arm fire delays. Shoulder / leg fire rates: rate(), applied by fire_rate.py."""

    def __init__(self, code: int, traits: bool = True, weaknesses: bool = True):
        self.code = code
        self.traits = self._roll_traits(Rng(code, 1)) if traits else ["standard"] * WEAPONS
        self.weak = self._roll_weaknesses(Rng(code, 2)) if weaknesses else None
        self.we = self._build_we()
        self.damage = self._build_damage()
        self.delay = bytes(scaled_delay(v, *self.rate(g)) for g, v in enumerate(VANILLA_DELAY))

    def rate(self, g: int) -> tuple[int, int]:
        return effect(g, self.traits[g])[2]

    @staticmethod
    def _roll_traits(rng: Rng) -> list[str]:
        out = []
        for g in range(WEAPONS):
            keys = allowed_traits(g)
            x = rng.below(sum(TRAITS[k][0] for k in keys))
            for k in keys:
                x -= TRAITS[k][0]
                if x < 0:
                    out.append(k)
                    break
        return out

    @staticmethod
    def _roll_weaknesses(rng: Rng) -> dict[int, set[int]]:
        """{Maverick row: weak weapons}, as many per slot as in the original game."""
        used, out = [0] * WEAPONS, {}
        for r in sorted(MAVERICKS):
            out[r] = set()
            for slot in range(3):
                pool = [g for g in range(slot * 15, slot * 15 + 15) if editable(VANILLA_DMG[r][column(g)])]
                n = sum(is_weak(VANILLA_DMG[r][column(g)], POWER[g]) for g in pool)
                free = [g for g in pool if used[g] < MAX_WEAK_PER_WEAPON]
                if len(free) >= n:
                    pool = free
                for _ in range(n):
                    g = pool.pop(rng.below(len(pool)))
                    used[g] += 1
                    out[r].add(g)
        return out

    def _build_we(self) -> bytes:
        b = bytearray(VANILLA_WE)
        for g, k in enumerate(self.traits):
            n, d = effect(g, k)[1]
            for off in we_offsets(g):
                struct.pack_into("<f", b, off, _f32(off) * n / d)
        return bytes(b)

    def _build_damage(self) -> list[list[int]]:
        rows = [list(row) for row in VANILLA_DMG]
        for g, k in enumerate(self.traits):
            c, (n, d) = column(g), effect(g, k)[0]
            for r in range(ROWS):
                w = VANILLA_DMG[r][c]
                if not editable(w):
                    continue
                flags, dmg = w & 0xFF00, w & 0xFF
                rerolled = self.weak is not None and r in MAVERICKS
                if rerolled and is_weak(w, POWER[g]):
                    flags, dmg = flags & ~REACTION, POWER[g]
                dmg = max(1, dmg * n // d)
                if rerolled and g in self.weak[r]:
                    flags, dmg = flags & ~REACTION | WEAK, max(1, POWER[g] * n // d) * 2
                rows[r][c] = flags | min(dmg, 0x7E)
        return rows

    def info(self, g: int) -> dict:
        """What the overlay and the log show for weapon g."""
        k = self.traits[g]
        (n, d), (we_n, we_d), (rate_n, rate_d) = effect(g, k)
        power = max(1, POWER[g] * n // d)
        if self.weak is not None:
            elements = [key + "*" for r, key in MAVERICKS.items() if g in self.weak[r]]
        else:
            cells = [(key, VANILLA_DMG[r][column(g)]) for r, key in MAVERICKS.items()]
            elements = [key + ("*" if w & REACTION == WEAK else "")
                        for key, w in cells if editable(w) and is_weak(w, POWER[g])]
        return {"trait": k, "power": power, "elements": elements,
                "we": round(press_we(g) * we_n / we_d, 2), "rate": rate_n / rate_d}


def is_weak(word: int, power: int) -> bool:
    return word & REACTION == WEAK or word & 0xFF >= 2 * power


def damage_bytes(rows: list[list[int]]) -> list[bytes]:
    return [struct.pack(f"<{WEAPONS}H", *row) for row in rows]


def known_delay(delay: bytes) -> bool:
    return all(v in {scaled_delay(old, *effect(g, k)[2]) for k in TRAITS}
               for g, (v, old) in enumerate(zip(delay, VANILLA_DELAY)))


def recognized(we: bytes, rows: list[list[int]]) -> bool:
    """True if the tables hold the original values or some run's set (e.g. an old savestate)."""
    known = bytearray(VANILLA_WE)
    for g in range(WEAPONS):
        for off in we_offsets(g):
            got = we[off:off + 4]
            if got not in [struct.pack("<f", _f32(off) * n / d) for n, d in {effect(g, k)[1] for k in TRAITS}]:
                return False
            known[off:off + 4] = got
    if bytes(known) != we:
        return False
    return all((a == b) if not editable(b) else editable(a)
               for ra, rb in zip(rows, VANILLA_DMG) for a, b in zip(ra, rb))
