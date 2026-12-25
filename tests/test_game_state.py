"""tools/game_state.py: when is Vile really at the stage select / equip screen?"""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "tools"))
from game_state import StateTracker  # noqa: E402


class AtSelect(unittest.TestCase):
    def feed(self, *steps):
        t = StateTracker()
        for raw, ms in steps:
            for _ in range(ms // 50):
                t.update(raw, 50.0)
        return t.at_select

    def test_stage_select(self):
        self.assertTrue(self.feed((3, 500), (8, 500), (12, 1500)))
        self.assertTrue(self.feed((3, 500), (9, 19000), (12, 1500)))
        self.assertTrue(self.feed((0, 1500)))          # after loading a save

    def test_not_in_stage_respawn_or_cutscene(self):
        self.assertFalse(self.feed((3, 5000)))
        self.assertFalse(self.feed((3, 500), (8, 500), (12, 50)))
        self.assertFalse(self.feed((3, 500), (9, 19000)))
        self.assertFalse(self.feed((3, 500), (0, 500)))
        self.assertFalse(self.feed((12, 1500), (2, 50)))


if __name__ == "__main__":
    unittest.main()
