"""The arm weapon's fire mode (hold / tap) must follow every loadout change."""
import sys
import unittest
from pathlib import Path
from types import SimpleNamespace

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "tools"))
import versions  # noqa: E402
from randomizer import ARM_MODE, Randomizer  # noqa: E402


class FakePP:
    def __init__(self):
        self.mem, self.writes = {}, 0

    def read_u8(self, addr):
        return self.mem.get(addr, 0)

    def write_u8(self, addr, value):
        self.mem[addr] = value
        self.writes += 1


class ArmMode(unittest.TestCase):
    def setUp(self):
        self.pp = FakePP()
        self.a = versions.VERSIONS[("ULJM05043", "1.02")]
        self.r = Randomizer.__new__(Randomizer)
        self.r.pp, self.r.a, self.r.attrs = self.pp, self.a, None

    def test_mode_follows_the_arm_weapon(self):
        for arm, mode in ((0, 0), (7, 4), (12, 3), (4, 0)):
            self.r.loadout = [arm, 0, 0]
            self.r.sync_arm_mode()
            self.assertEqual(self.pp.read_u8(self.a.ARM_MODE), mode)

    def test_faster_weapon_fires_while_held(self):
        self.r.attrs = SimpleNamespace(rate=lambda g: (2, 1))
        self.r.loadout = [7, 0, 0]
        self.r.sync_arm_mode()
        self.assertEqual((self.pp.read_u8(self.a.ARM_MODE), self.pp.writes), (0, 0))

    def test_no_write_when_already_right(self):
        self.r.loadout = [7, 0, 0]
        self.r.sync_arm_mode()
        self.r.sync_arm_mode()
        self.assertEqual(self.pp.writes, 1)

    def test_table(self):
        self.assertEqual(ARM_MODE, [0] * 5 + [4] * 5 + [3] * 5)


if __name__ == "__main__":
    unittest.main()
