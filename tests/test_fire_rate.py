import sys
import unittest
from pathlib import Path
from types import SimpleNamespace

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "tools"))
from fire_rate import FireRate  # noqa: E402

A = SimpleNamespace(ACTION=0x10, ANIM_SPEED=0x20)


class FakePP:
    def __init__(self, act, step, speed):
        self.mem = {0x10: act, 0x11: step, 0x20: speed}

    def read(self, a, n):
        return bytes(self.mem[a + i] for i in range(n))

    def read_u8(self, a):
        return self.mem[a]

    def write_u8(self, a, v):
        self.mem[a] = v


def run(act, step, speed, loadout, rate):
    pp = FakePP(act, step, speed)
    FireRate(pp, A).step(loadout, lambda g: rate)
    return pp.mem[0x20]


class Speeds(unittest.TestCase):
    def test_shoulder(self):
        self.assertEqual(run(0x19, 3, 1, [0, 0, 0], (2, 1)), 3)
        self.assertEqual(run(0x19, 5, 2, [0, 1, 0], (2, 1)), 6)
        self.assertEqual(run(0x19, 7, 4, [0, 4, 0], (3, 2)), 6)

    def test_leg(self):
        self.assertEqual(run(0x1A, 1, 1, [0, 0, 0], (2, 1)), 2)
        self.assertEqual(run(0x1A, 1, 1, [0, 0, 0], (3, 2)), 1)
        self.assertEqual(run(0x1A, 2, 1, [0, 0, 0], (3, 2)), 4)

    def test_left_alone(self):
        self.assertEqual(run(0x19, 3, 1, [0, 0, 0], (1, 1)), 1)       # normal rate
        self.assertEqual(run(0x07, 3, 1, [0, 0, 0], (2, 1)), 1)       # another action
        self.assertEqual(run(0x19, 3, 0, [0, 0, 0], (2, 1)), 0)       # stopped animation
        self.assertEqual(run(0x1A, 3, 1, [0, 0, 12], (2, 1)), 1)      # flamethrower


if __name__ == "__main__":
    unittest.main()
