"""tools/game_state.py: when is Vile really at the stage select / equip screen?"""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "tools"))
from game_state import at_select  # noqa: E402
from versions import VERSIONS  # noqa: E402


class FakeGame:
    def __init__(self, size_addr, size, fade_addr, fade):
        self.size, self.fade = (size_addr, size), (fade_addr, fade)

    def read_u32(self, addr):
        assert addr == self.size[0]
        return self.size[1]

    def read_u16(self, addr):
        assert addr == self.fade[0]
        return self.fade[1]


class AtSelect(unittest.TestCase):
    def test_either_is_enough(self):
        for game, size, fade in (("ULJM05043", 0x089F208C, 0x08A31CF6), ("ULUS10068", 0x089F270C, 0x08A32376)):
            A = next(a for k, a in VERSIONS.items() if k[0] == game)
            self.assertTrue(at_select(FakeGame(size, 0x3C270, fade, 30), A))      # equip screen
            self.assertTrue(at_select(FakeGame(size, 0x3C270, fade, 2), A))       # stage select
            self.assertTrue(at_select(FakeGame(size, 0xC6590, fade, 2), A))       # music check missed it
            for other in (0, 0xC6590, 0xDD5B0):            # loading, a stage of Vile's, a stage of X's
                for frames in (0, 1, 6, 30, 60, 0x0102):   # fades used elsewhere; 0x0102: the whole u16 counts
                    self.assertFalse(at_select(FakeGame(size, other, fade, frames), A))


if __name__ == "__main__":
    unittest.main()
