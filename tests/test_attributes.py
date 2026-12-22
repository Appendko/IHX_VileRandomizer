"""python -m unittest discover tests"""
import json
import re
import sys
import unittest
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
import attributes as at  # noqa: E402

CODES = range(1, 301)


def js_data(name):
    text = (ROOT / "overlay" / name).read_text(encoding="utf-8")
    d = json.loads(re.search(r"= (\{.*\});", text, re.S).group(1))
    return d["arm"] + d["shoulder"] + d["leg"]


class Vanilla(unittest.TestCase):
    def test_nothing_on_is_the_original_game(self):
        s = at.AttributeSet(123, traits=False, weaknesses=False)
        self.assertEqual(s.we, at.VANILLA_WE)
        self.assertEqual(s.damage, at.VANILLA_DMG)

    def test_power_and_energy_match_the_overlay_data(self):
        for g, st in enumerate(js_data("stats.js")):
            self.assertAlmostEqual(at.press_we(g), st["we"], places=1, msg=g)
            self.assertEqual(at.POWER[g], st["power"], g)


class Rolls(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.sets = [at.AttributeSet(c) for c in CODES]

    def test_same_code_same_set(self):
        a, b = at.AttributeSet(48213), at.AttributeSet(48213)
        self.assertEqual((a.we, a.damage, a.delay), (b.we, b.damage, b.delay))
        self.assertNotEqual(a.damage, at.AttributeSet(48214).damage)

    def test_parts_do_not_change_each_other(self):
        full = at.AttributeSet(7)
        self.assertEqual(full.traits, at.AttributeSet(7, weaknesses=False).traits)
        self.assertEqual(full.weak, at.AttributeSet(7, traits=False).weak)

    def test_protected_cells(self):
        for s in self.sets:
            for new, old in zip(s.damage, at.VANILLA_DMG):
                for a, b in zip(new, old):
                    if at.editable(b):
                        self.assertTrue(at.editable(a))
                    else:
                        self.assertEqual(a, b)

    def test_no_press_above_the_cap(self):
        for s in self.sets:
            for g in range(at.WEAPONS):
                self.assertLessEqual(s.info(g)["we"], 32)

    def test_weakness_counts_kept(self):
        for s in self.sets:
            for r in at.MAVERICKS:
                for slot in range(3):
                    gs = range(slot * 15, slot * 15 + 15)
                    old = sum(at.is_weak(at.VANILLA_DMG[r][at.column(g)], at.POWER[g]) for g in gs
                              if at.editable(at.VANILLA_DMG[r][at.column(g)]))
                    new = [g for g in gs if s.damage[r][at.column(g)] & at.REACTION == at.WEAK]
                    self.assertEqual(len(new), old)
                    self.assertEqual(set(new), {g for g in s.weak[r] if g in gs})

    def test_at_most_two_elements(self):
        for s in self.sets:
            for g in range(at.WEAPONS):
                self.assertLessEqual(len(s.info(g)["elements"]), 2, (s.code, g))

    def test_trait_chances(self):
        c = Counter(k for s in self.sets for k in s.traits)
        total = sum(c.values())
        self.assertEqual(sum(t[0] for t in at.TRAITS.values()), 100)
        for k in ("standard", "light", "fairys", "legendary"):   # allowed for every weapon
            self.assertGreater(c[k] / total, at.TRAITS[k][0] / 100 * 0.9)
        self.assertEqual(set(c), set(at.TRAITS))

    def test_effects(self):
        half, one, two = (1, 2), (1, 1), (2, 1)
        self.assertEqual(at.effect(20, "rapid"), (one, one, two))
        self.assertEqual(at.effect(20, "legendary"), (two, half, (3, 2)))
        strong = next(g for g in range(15, 40) if at.POWER[g] > 1)
        self.assertEqual(at.effect(strong, "light"), (half, (1, 4), two))
        weak = next(g for g in range(15, 40) if at.POWER[g] == 1)
        for g in (weak, *at.FIXED_RATE):                      # can't be weaker or faster: only cheaper
            self.assertEqual(at.effect(g, "light"), (one, half, one))
        self.assertEqual(at.effect(weak, "fairys"), (one, (1, 8), two))

    def test_flames_and_triple_7_never_faster(self):
        self.assertEqual(at.FIXED_RATE, {4, 40, 41, 42, 43, 44})
        for s in self.sets:
            for g in at.FIXED_RATE:
                self.assertNotEqual(s.traits[g], "rapid")
                self.assertEqual(s.rate(g), (1, 1))

    def test_no_shot_survival_flags_added(self):
        for s in self.sets[:50]:
            for new, old in zip(s.damage, at.VANILLA_DMG):
                for a, b in zip(new, old):
                    self.assertEqual(a & at.PIERCE, b & at.PIERCE)

    def test_arm_delay(self):
        self.assertEqual(at.VANILLA_DELAY, bytes([7, 3, 4, 20, 2, 10, 10, 10, 10, 10, 2, 2, 2, 60, 2]))
        self.assertEqual(at.AttributeSet(1, traits=False).delay, at.VANILLA_DELAY)
        for s in self.sets:
            for g in range(15):
                n, d = s.rate(g)
                self.assertEqual(s.delay[g], at.scaled_delay(at.VANILLA_DELAY[g], n, d))
        self.assertEqual([at.scaled_delay(v, 3, 2) for v in (10, 7, 60)], [7, 5, 40])

    def test_recognized(self):
        self.assertTrue(at.recognized(at.VANILLA_WE, at.VANILLA_DMG))
        s = self.sets[0]
        self.assertTrue(at.recognized(s.we, s.damage))
        self.assertFalse(at.recognized(b"\x01" + s.we[1:], s.damage))
        bad = [list(r) for r in s.damage]
        bad[21][0] = 9                                        # a no-collision cell
        self.assertFalse(at.recognized(s.we, bad))
        self.assertTrue(all(at.known_delay(x.delay) for x in self.sets))
        self.assertTrue(at.known_delay(at.VANILLA_DELAY))
        self.assertFalse(at.known_delay(bytes([9]) + at.VANILLA_DELAY[1:]))


if __name__ == "__main__":
    unittest.main()
