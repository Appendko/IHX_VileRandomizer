"""Keeps the game's weapon tables equal to an AttributeSet (attributes.py), and restores them.

Every table value is valid on its own, so the game may run while they are written.
"""
from __future__ import annotations

import struct
import time

import attributes as at

DMG_COLS = 73
DMG_SIZE = at.ROWS * DMG_COLS * 2
CHECK_S = 1.0


class AttrTables:
    def __init__(self, pp, a, attrs: at.AttributeSet, log=print, clock=time.monotonic):
        self.pp, self.a, self.attrs, self.log, self.clock = pp, a, attrs, log, clock
        self.next_check = 0.0
        self.refused = False

    def read(self) -> tuple[bytes, list[list[int]], bytes]:
        we = self.pp.read(self.a.WE_BLOCK, len(at.VANILLA_WE))
        raw = self.pp.read(self.a.DMG_TABLE, DMG_SIZE)
        rows = [list(struct.unpack_from(f"<{at.WEAPONS}H", raw, (r * DMG_COLS + 25) * 2))
                for r in range(at.ROWS)]
        return we, rows, self.pp.read(self.a.ARM_DELAY, len(at.VANILLA_DELAY))

    def _put(self, we: bytes, damage: list[list[int]], delay: bytes) -> bool:
        """Write what differs. False (and nothing written) if the tables hold unknown values."""
        cur_we, cur, cur_delay = self.read()
        if cur_we == we and cur == damage and cur_delay == delay:
            return True
        if not (at.recognized(cur_we, cur) and at.known_delay(cur_delay)):
            return False
        if cur_we != we:
            self.pp.write(self.a.WE_BLOCK, we)
        if cur_delay != delay:
            self.pp.write(self.a.ARM_DELAY, delay)
        for r, row in enumerate(at.damage_bytes(damage)):
            if cur[r] != damage[r]:
                self.pp.write(self.a.DMG_TABLE + (r * DMG_COLS + 25) * 2, row)
        self.log("weapon tables written")
        return True

    def step(self) -> None:
        """Call often: checks once a second (a savestate load brings old tables back)."""
        if self.clock() < self.next_check:
            return
        self.next_check = self.clock() + CHECK_S
        ok = self._put(self.attrs.we, self.attrs.damage, self.attrs.delay)
        if not ok and not self.refused:
            self.log("weapon traits OFF: the game's weapon tables hold unknown values (another mod?)")
        self.refused = not ok

    def restore(self) -> None:
        self._put(at.VANILLA_WE, at.VANILLA_DMG, at.VANILLA_DELAY)
