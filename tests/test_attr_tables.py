"""python -m unittest discover tests"""
import struct
import sys
import unittest
from pathlib import Path
from types import SimpleNamespace

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "tools"))
import attributes as at  # noqa: E402
from attr_tables import DMG_COLS, DMG_SIZE, AttrTables  # noqa: E402

A = SimpleNamespace(WE_BLOCK=0x2000, DMG_TABLE=0x100, ARM_DELAY=0x2800)


class FakePP:
    def __init__(self):
        self.mem = bytearray(b"\xEE" * 0x3000)         # 0xEE = must never be written
        self.writes = 0
        self.mem[A.WE_BLOCK:A.WE_BLOCK + 216] = at.VANILLA_WE
        self.mem[A.ARM_DELAY:A.ARM_DELAY + 15] = at.VANILLA_DELAY
        for r, row in enumerate(at.damage_bytes(at.VANILLA_DMG)):
            o = A.DMG_TABLE + (r * DMG_COLS + 25) * 2
            self.mem[o:o + 90] = row

    def read(self, a, n):
        return bytes(self.mem[a:a + n])

    def write(self, a, b):
        self.writes += 1
        self.mem[a:a + len(b)] = b


class Tables(unittest.TestCase):
    def setUp(self):
        self.pp, self.now, self.logs = FakePP(), 0.0, []
        self.original = bytes(self.pp.mem)
        self.t = AttrTables(self.pp, A, at.AttributeSet(5), self.logs.append, lambda: self.now)

    def test_apply_then_restore_is_byte_exact(self):
        self.t.step()
        self.assertEqual(self.t.read(), (self.t.attrs.we, self.t.attrs.damage, self.t.attrs.delay))
        self.t.restore()
        self.assertEqual(bytes(self.pp.mem), self.original)

    def test_other_columns_untouched(self):
        self.t.step()
        for r in range(at.ROWS):
            row = self.pp.read(A.DMG_TABLE + r * DMG_COLS * 2, DMG_COLS * 2)
            self.assertEqual(row[:50] + row[140:], b"\xEE" * 56)

    def test_no_writes_when_nothing_changed(self):
        self.t.step()
        n = self.pp.writes
        self.now = 5.0
        self.t.step()
        self.assertEqual(self.pp.writes, n)

    def test_savestate_with_original_or_other_run_is_rewritten(self):
        self.t.step()
        for old in (self.original, None):
            if old is None:
                AttrTables(self.pp, A, at.AttributeSet(6), self.logs.append, lambda: 0.0).step()
            else:
                self.pp.mem[:] = old
            self.now += 2
            self.t.step()
            self.assertEqual(self.t.read(), (self.t.attrs.we, self.t.attrs.damage, self.t.attrs.delay))

    def test_unknown_tables_are_left_alone(self):
        struct.pack_into("<f", self.pp.mem, A.WE_BLOCK, 7.7)
        before = bytes(self.pp.mem)
        for self.now in (0.0, 2.0):
            self.t.step()
        self.t.restore()
        self.assertEqual(bytes(self.pp.mem), before)
        self.assertEqual(len(self.logs), 1)


if __name__ == "__main__":
    unittest.main()
