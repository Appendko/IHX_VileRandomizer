"""Makes the current shoulder / leg weapon fire faster by raising Vile's animation speed.

The gap between shots is the firing animation (docs/findings.md, 2026-12-22). The game sets the
speed again at every new animation, so it is written once per animation step, only while a shoulder
or leg weapon is being fired. Arm weapons use a delay table instead (attr_tables.py).

The speeds are higher than the wanted factor because a write comes up to one poll (50 ms) after
the animation started; they were measured with that poll.
"""
from __future__ import annotations

from attributes import FIXED_RATE

ACT_SHOULDER, ACT_LEG = 0x19, 0x1A
# Action step -> speed. Shoulder steps 5 / 7 are the bursts (original speed 2 / 4), others 1.
# Leg steps 2 and 5 are the recovery, 0 and 1 the wind-up.
SHOULDER = {(2, 1): ({5: 6, 7: 12}, 3), (3, 2): ({5: 3, 7: 6}, 2)}
LEG = {(2, 1): ({2: 4, 5: 4}, 2), (3, 2): ({2: 4, 5: 4}, 1)}


def wanted_speed(slot: int, step: int, rate: tuple[int, int]) -> int:
    steps, other = (SHOULDER if slot == 1 else LEG)[rate]
    return steps.get(step, other)


class FireRate:
    def __init__(self, pp, a):
        self.pp, self.a = pp, a

    def step(self, loadout: list[int], rate) -> None:
        """Call on every poll in play. rate(g) -> (num, den) for weapon g (0-44)."""
        act, step = self.pp.read(self.a.ACTION, 2)
        if act not in (ACT_SHOULDER, ACT_LEG):
            return
        slot = act - ACT_SHOULDER + 1
        g = slot * 15 + loadout[slot]
        r = rate(g)
        if r == (1, 1) or g in FIXED_RATE:
            return
        speed = self.pp.read_u8(self.a.ANIM_SPEED)
        want = wanted_speed(slot, step, r)
        if speed and speed < want:                  # 0 = animation stopped: leave it
            self.pp.write_u8(self.a.ANIM_SPEED, want)
