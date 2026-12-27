"""Game-state byte and an in-stage / out-of-stage tracker (same values in JP and US).

JP 0x08A271D0 / US 0x08A27850 (u8; versions.py STATE), see docs/memory_map.md:
  0  menu (seen after loading a save from the title)   2  READY intro    3  playing
  5  paused (pause menu)   7  in-stage dialogue   8  dying   9  between-stage cutscene
  12 respawn step (about 0.05 s) OR stage select / equip screen / title after a game over (held)
  The stage select has no value of its own: 0 after loading a save, 9 after a cleared stage, 12 after
  a game over. Use at_select() for it.
The two meanings of 12 are told apart by how long the value is held.
"""
from __future__ import annotations

STATE = 0x08A271D0   # JP; the tools use versions.py (STATE) instead

ST_READY, ST_PLAY, ST_PAUSE, ST_DIALOGUE, ST_DYING, ST_CUTSCENE, ST_12 = 2, 3, 5, 7, 8, 9, 12
STATE_NAMES = {0: "menu", 2: "ready", 3: "playing", 5: "paused", 7: "dialogue", 8: "dying",
               9: "cutscene", 12: "respawn/stage select"}
IN_STAGE_RAW = {ST_READY, ST_PLAY, ST_PAUSE, ST_DIALOGUE, ST_DYING, ST_12}
HELD_12_MS = 1000.0   # state 12 held this long = stage select / equip screen, not a respawn


def state_name(st: int | None) -> str:
    return STATE_NAMES.get(st, f"unknown({st})")


MENU_MUSIC_SIZE = 0x3C270   # size of the music that is loaded at the stage select / equip screen
SELECT_FADE = 2             # only the stage select uses a screen fade this short (frames)


def at_select(pp, A) -> bool:
    """Really at the stage select / equip screen: its music is the one loaded, or the last screen fade was
    the stage select's own (JP and US). Either one is enough. `not in_stage` is also true in story cutscenes,
    so don't give anything on that."""
    return pp.read_u32(A.SND_SIZE) == MENU_MUSIC_SIZE or pp.read_u16(A.FADE_LEN) == SELECT_FADE


class StateTracker:
    """Feed it the raw state byte and the elapsed time; it tells whether Vile is in a stage."""

    def __init__(self) -> None:
        self.raw: int | None = None
        self.held_ms = 0.0
        self.in_stage = False

    def update(self, raw: int, dt_ms: float) -> None:
        if raw != self.raw:
            self.raw, self.held_ms = raw, 0.0
        else:
            self.held_ms += dt_ms
        if raw == ST_12:
            # A short 12 keeps the previous answer (respawn inside the stage);
            # a long one means stage select / equip screen.
            if self.held_ms >= HELD_12_MS:
                self.in_stage = False
        else:
            self.in_stage = raw in IN_STAGE_RAW
