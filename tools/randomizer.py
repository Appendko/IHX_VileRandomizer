"""Vile weapon randomizer for Rockman X: Irregular Hunter X (ULJM05043 v1.02) and Mega Man
Maverick Hunter X (ULUS10068 v1.01) in PPSSPP. The version is detected from the running game.

Every N seconds of actual play (game state 3), writes a new random arm/shoulder/leg loadout
into both the runtime copy (takes effect immediately) and the save copy (so a respawn after
death keeps it). Also rolls once when a stage is entered. Writes overlay/vile_stream.js
(window.rmState, MM11-compatible) every 200 ms for the OBS overlay.

The timer only runs while playing; it is frozen in every other game state (READY intro,
pause, dying, respawn, menus, and any state value not yet identified, such as cutscenes or
the boss-defeat sequence). No value is locked: each write is a one-shot write.

Every slot gets a different weapon than it had before. A roll waits while Vile is firing his
leg weapon: changing the leg weapon during a flamethrower's flame leaves him stuck flaming
(docs/findings.md, 2026-12-20).

Quick Homesick on demand: pressing L+R together during play swaps the shoulder weapon to
Quick Homesick (#11, needed for two items) for 10 s of play. The roll timer pauses meanwhile;
then the rolled shoulder weapon comes back and the timer continues. L and R are unassigned in
the game's default key config.

Ride Armor: its vulcan (normally Triple 7, no energy cost) fires the rolled arm weapon. The
game loads the shot type as a constant; a one-time patch of three instructions makes it read
the type from a data word instead (ARMOR_* below), and each roll only rewrites that word. Same
patch as the Cheat Engine table (whose writes the JIT does not see for code, only for data).
When the randomizer stops, the word goes back to Triple 7; the patched code then behaves like
the original.

Weapon traits and boss weaknesses (off by default): --traits gives each of the 45 weapons a
trait, --weaknesses gives the 8 Mavericks new weak weapons. The set is fixed until the tool is
started again; it prints a run code, and --attr-seed CODE replays that run. The original tables
come back when the randomizer stops.

Addresses: tools/versions.py, docs/memory_map.md.

Usage:
  python tools/randomizer.py                 # 30 s interval
  python tools/randomizer.py --interval 45
  python tools/randomizer.py --energy-max 0  # don't touch the weapon-energy max (default keeps it >= 32)
  python tools/randomizer.py --homesick 0    # turn the L+R Quick Homesick off (default 10 s)
  python tools/randomizer.py --keep-armor-vulcan  # the Ride Armor keeps its own Triple 7
  python tools/randomizer.py --traits --weaknesses                    # new random set
  python tools/randomizer.py --traits --weaknesses --attr-seed 48213  # replay run 48213
Stop with Ctrl+C.
"""
from __future__ import annotations

import argparse
import json
import os
import random
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from ppsspp_client import PPSSPP, PPSSPPError  # noqa: E402
from websockets.exceptions import ConnectionClosed  # noqa: E402
import versions  # noqa: E402
from attr_tables import AttrTables  # noqa: E402
from attributes import MAX_CODE, AttributeSet  # noqa: E402
from fire_rate import FireRate  # noqa: E402
from game_state import ST_READY, ST_PLAY, StateTracker, state_name  # noqa: E402


ACT_LEG_FIRING = 0x1A       # firing the leg weapon; a flamethrower stays here while its flame lasts
PAD_COMBO = 0x0100 | 0x0200 # L + R: unassigned in the default key config
QUICK_HOMESICK = 11         # shoulder #11
# Ride Armor vulcan patch (addresses in versions.py; docs/findings.md 2026-12-21).
# The data word is `ori zero,zero,T` (a nop whatever T is); its low byte is the shot type T.
# S1/S3 read it relative to ra, which holds the return address of the preceding call there
# (S1: ra = S1-4, S3: ra = S3-0xC). Written data first, then S1, S2, S3: every partial state
# is valid if the JIT compiles the block in between.
ARMOR_ORIG = {"ARMOR_DATA": 0x00000000, "ARMOR_S1": 0x34040006, "ARMOR_S2": 0x34050027, "ARMOR_S3": 0x34060027}
ARMOR_PATCH = {"ARMOR_S1": 0x93E5FFCC, "ARMOR_S2": 0x34040006, "ARMOR_S3": 0x93E6FFA4}
ARMOR_DATA_OP = 0x34000000
ARMOR_SHOT_ORIG = 0x27
ARM_SHOT = [0x23, 0x24, 0x25, 0x26, 0x27, 0x22, 0x31, 0x32, 0x33, 0x34,
            0x28, 0x29, 0x2A, 0x2B, 0x2C]
# Fire mode per arm weapon (game table 0x089AF109): 0 fires while held, 4 missiles, 3 rocket punches
ARM_MODE = [0] * 5 + [4] * 5 + [3] * 5


POLL_S = 0.05
STREAM_S = 0.2
RETRY_S = 3.0

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_STREAM = ROOT / "overlay" / "vile_stream.js"


def write_stream(path: Path, state: dict) -> None:
    tmp = path.with_suffix(".tmp")
    tmp.write_text("window.rmState=" + json.dumps(state, separators=(",", ":")) + ";",
                   encoding="utf-8")
    for _ in range(5):
        try:
            os.replace(tmp, path)
            return
        except PermissionError:  # another program is reading the file right now
            time.sleep(0.01)
    # still busy: skip it, the next write comes in 0.2 s


class Randomizer:
    def __init__(self, pp: PPSSPP, a, interval_s: float, energy_max: int | None,
                 roll_on_stage: bool, stream: Path, rng: random.Random, log=print,
                 homesick_s: float = 10.0, armor_vulcan: bool = True,
                 attrs: AttributeSet | None = None):
        self.pp = pp
        self.a = a  # address table of the running game version (versions.py)
        self.interval_ms = int(interval_s * 1000)
        self.energy_max = energy_max
        self.roll_on_stage = roll_on_stage
        self.stream = stream
        self.rng = rng
        self.log = log
        self.remaining_ms = self.interval_ms
        self.loadout: list[int] | None = None
        self.state: int | None = None
        self.tracker = StateTracker()
        self.was_in_stage = False
        self.rolls = 0
        self.waiting_leg = False
        self.homesick_max_ms = int(homesick_s * 1000)  # 0 = L+R Quick Homesick off
        self.homesick_ms = 0.0          # > 0 while the Quick Homesick buffer runs
        self.rolled_shoulder: int | None = None  # the shoulder weapon to give back
        self.combo_held = True          # needs a fresh L+R press
        self.armor_vulcan = armor_vulcan  # Ride Armor fires the rolled arm weapon
        self.armor_warned = False
        self.attrs = attrs  # weapon traits + boss weaknesses of this run (None = off)

    def pick(self) -> list[int]:
        """A new weapon in every slot: never the one the slot has now."""
        old = self.loadout or [None] * 3
        return [self.rng.choice([w for w in range(15) if w != old[i]]) for i in range(3)]

    def apply(self, loadout: list[int], reason: str, count: bool = True) -> None:
        data = bytes(loadout)
        self.pp.write(self.a.RT_LOADOUT, data)
        self.pp.write(self.a.SAVE_LOADOUT, data)
        rt, sv = self.pp.read(self.a.RT_LOADOUT, 3), self.pp.read(self.a.SAVE_LOADOUT, 3)
        ok = rt == data and sv == data
        self.loadout = loadout
        self.rolls += count
        self.log(f"[{time.strftime('%H:%M:%S')}] {'roll #%d' % self.rolls if count else 'rewrite'} ({reason}): "
                 f"arm={loadout[0]} shoulder={loadout[1]} leg={loadout[2]}"
                 + (" traits=" + "/".join(i["trait"] for i in self.attr_info()) if self.attrs else "")
                 + ("" if ok else f"  READBACK MISMATCH rt={rt.hex()} save={sv.hex()}"))

    def set_armor_shot(self, shot: int) -> bool:
        """Make sure the Ride Armor patch is in and its data word holds `shot`. Refuses (once,
        with a log line) if any word is neither the original nor the patched instruction."""
        want = {"ARMOR_DATA": ARMOR_DATA_OP | shot, **ARMOR_PATCH}
        cur = {k: self.pp.read_u32(getattr(self.a, k)) for k in want}
        for k, w in cur.items():
            if w != ARMOR_ORIG[k] and w != want[k] and not (k == "ARMOR_DATA" and w & 0xFFFFFF00 == ARMOR_DATA_OP):
                if not self.armor_warned:
                    self.log(f"Ride Armor patch skipped: unexpected code {w:#010x} at {getattr(self.a, k):#010x}")
                    self.armor_warned = True
                return False
        for k in ("ARMOR_DATA", "ARMOR_S1", "ARMOR_S2", "ARMOR_S3"):
            if cur[k] != want[k]:
                self.pp.write_u32(getattr(self.a, k), want[k])
        return True

    def sync_armor(self) -> None:
        if self.armor_vulcan and self.loadout is not None:
            self.set_armor_shot(ARM_SHOT[self.loadout[0]])

    def sync_arm_mode(self) -> None:
        """The game sets the fire mode only at stage start / respawn; without this the arm weapon
        keeps the hold / tap behaviour of the weapon the stage was started with."""
        mode = ARM_MODE[self.loadout[0]]
        if self.attrs and self.attrs.rate(self.loadout[0]) != (1, 1):
            mode = 0  # a faster arm weapon fires while held: nobody can tap that fast
        if self.pp.read_u8(self.a.ARM_MODE) != mode:
            self.pp.write_u8(self.a.ARM_MODE, mode)

    def restore_armor(self) -> None:
        if self.armor_vulcan:
            self.set_armor_shot(ARMOR_SHOT_ORIG)

    def attr_info(self) -> list[dict]:
        return [self.attrs.info(slot * 15 + w) for slot, w in enumerate(self.loadout)]

    def stream_state(self) -> dict:
        icons = self.loadout if self.loadout is not None else None
        attr = {"attr": self.attr_info()} if self.attrs and icons else {}
        return {
            **attr,
            "active": True,
            "icon": icons,
            "interval": self.interval_ms,
            "remaining": max(0, int(self.remaining_ms)),
            "maximum": self.interval_ms,
            "running": self.state == ST_PLAY,
            "homesick": max(0, int(self.homesick_ms)),
            "homesickMax": self.homesick_max_ms,
            "state": state_name(self.state) if self.tracker.in_stage or self.state is None
                     else "out of stage",
        }

    def step(self, dt_ms: float) -> None:
        st = self.pp.read_u8(self.a.STATE)
        prev, self.state = self.state, st
        if st != prev:
            self.log(f"[{time.strftime('%H:%M:%S')}] state {state_name(prev)} -> {state_name(st)}")
        self.tracker.update(st, dt_ms)
        was_in, self.was_in_stage = self.was_in_stage, self.tracker.in_stage
        if was_in and not self.tracker.in_stage:
            self.log(f"[{time.strftime('%H:%M:%S')}] out of stage")
            self.end_homesick_out_of_stage()

        if not self.tracker.in_stage:
            return

        # Stage entry (out of stage -> READY or PLAYING): the game has just copied the save
        # loadout into the runtime copy. Roll a fresh one and restart the countdown.
        entered = not was_in and st in (ST_READY, ST_PLAY)
        if entered and self.roll_on_stage:
            self.apply(self.pick(), "stage start")
            self.remaining_ms = self.interval_ms
            return

        if self.loadout is None:  # started mid-stage: adopt what the game has
            self.loadout = list(self.pp.read(self.a.RT_LOADOUT, 3))

        if st != ST_PLAY:
            self.combo_held = True  # e.g. L+R held in a menu: wait for a fresh press
            return  # timers frozen

        # Something else changed the loadout (e.g. the player loaded a savestate):
        # write ours back so the game and the overlay agree.
        rt = list(self.pp.read(self.a.RT_LOADOUT, 3))
        if rt != self.loadout:
            self.apply(self.loadout, f"game had {rt}, e.g. savestate load", count=False)
        self.sync_arm_mode()
        if self.attrs:
            FireRate(self.pp, self.a).step(self.loadout, self.attrs.rate)
        self.sync_armor()  # the arm weapon changed, or a savestate load put the code back

        if self.energy_max is not None:
            if self.pp.read_u8(self.a.ENERGY_MAX) < self.energy_max:
                self.pp.write_u8(self.a.ENERGY_MAX, self.energy_max)
            # Lengthen the HUD bar to match, or energy above the old max is drawn
            # past the top of the frame.
            if self.pp.read_u16(self.a.HUD_EN_LEN) < self.energy_max:
                self.pp.write_u16(self.a.HUD_EN_LEN, self.energy_max)

        if self.homesick_step(dt_ms):
            return  # the roll timer waits while Quick Homesick is on

        self.remaining_ms = max(0.0, self.remaining_ms - dt_ms)
        if self.remaining_ms <= 0:
            # Changing the leg weapon mid-flame leaves Vile stuck flaming: wait until the
            # leg weapon has stopped (about 0.5-1 s after the button is released).
            if self.pp.read_u8(self.a.ACTION) == ACT_LEG_FIRING:
                if not self.waiting_leg:
                    self.log(f"[{time.strftime('%H:%M:%S')}] roll waits: leg weapon firing")
                    self.waiting_leg = True
                return
            self.waiting_leg = False
            self.apply(self.pick(), "timer")
            self.remaining_ms = self.interval_ms


    def homesick_step(self, dt_ms: float) -> bool:
        """L+R Quick Homesick (playing only). True while its buffer runs."""
        if self.homesick_max_ms <= 0:
            return False
        held = (self.pp.read_u32(self.a.PAD_HELD) & PAD_COMBO) == PAD_COMBO
        pressed, self.combo_held = held and not self.combo_held, held
        if self.homesick_ms <= 0:
            if not pressed:
                return False
            if self.loadout[1] == QUICK_HOMESICK:
                self.log(f"[{time.strftime('%H:%M:%S')}] L+R: shoulder is Quick Homesick already")
                return False
            self.rolled_shoulder = self.loadout[1]
            self.apply([self.loadout[0], QUICK_HOMESICK, self.loadout[2]],
                       f"L+R: Quick Homesick for {self.homesick_max_ms / 1000:g} s", count=False)
            self.homesick_ms = float(self.homesick_max_ms)
            return True
        # The boomerang already thrown flies on and comes back after the swap (tested), so
        # the shoulder can be given back at any moment.
        self.homesick_ms = max(0.0, self.homesick_ms - dt_ms)
        if self.homesick_ms <= 0:
            back, self.rolled_shoulder = self.rolled_shoulder, None
            self.apply([self.loadout[0], back, self.loadout[2]], "Quick Homesick over", count=False)
        return True

    def end_homesick_out_of_stage(self) -> None:
        """Left the stage during the buffer: give the rolled shoulder back (save copy)."""
        if self.homesick_ms > 0 and self.rolled_shoulder is not None and self.loadout:
            self.loadout[1] = self.rolled_shoulder
            self.pp.write(self.a.SAVE_LOADOUT, bytes(self.loadout))
            self.log(f"[{time.strftime('%H:%M:%S')}] Quick Homesick cancelled (left the stage)")
        self.homesick_ms, self.rolled_shoulder = 0.0, None


class WrongGame(Exception):
    pass


def check_game(pp: PPSSPP):
    """Return the address table of the running game (versions.py), or raise WrongGame."""
    g = (pp.game_status().get("game") or {})
    a = versions.lookup(g.get("id"), g.get("version"))
    if a is None:
        raise WrongGame(f"no supported game loaded (got {g.get('id')} {g.get('version')}; "
                        f"supported: {versions.supported()})")
    return a


def main(argv: list[str]) -> int:
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--interval", type=float, default=30.0, help="seconds of play per roll (30)")
    ap.add_argument("--energy-max", type=int, default=32, metavar="N",
                    help="keep the weapon-energy max at >= N while playing (default 32; 0 = off)")
    ap.add_argument("--homesick", type=float, default=10.0, metavar="S",
                    help="L+R gives Quick Homesick for S seconds of play (default 10; 0 = off)")
    ap.add_argument("--keep-armor-vulcan", action="store_true",
                    help="don't change the Ride Armor's vulcan (default: it fires the rolled arm weapon)")
    ap.add_argument("--no-stage-roll", action="store_true",
                    help="don't roll on stage entry (keep the equip-screen loadout until the timer)")
    ap.add_argument("--traits", action="store_true", help="give every weapon a random trait")
    ap.add_argument("--weaknesses", action="store_true", help="give the 8 Mavericks new weak weapons")
    ap.add_argument("--attr-seed", type=int, default=0, metavar="CODE",
                    help=f"run code 1-{MAX_CODE} for --traits/--weaknesses (default 0 = random)")
    ap.add_argument("--seed", type=int, default=None)
    ap.add_argument("--stream", type=Path, default=DEFAULT_STREAM)
    ap.add_argument("--duration", type=float, default=None, help="stop after N seconds (testing)")
    a = ap.parse_args(argv)
    if a.interval < 1:
        ap.error("--interval must be >= 1")
    if not 0 <= a.energy_max <= 255:
        ap.error("--energy-max must be 0..255")
    if a.homesick < 0:
        ap.error("--homesick must be >= 0")
    if not 0 <= a.attr_seed <= MAX_CODE:
        ap.error(f"--attr-seed must be 0..{MAX_CODE}")
    if a.energy_max == 0:
        a.energy_max = None

    a.stream.parent.mkdir(parents=True, exist_ok=True)
    rng = random.Random(a.seed)
    print(f"Randomizer on: every {a.interval:g}s of play"
          + (f", energy max >= {a.energy_max}" if a.energy_max else "")
          + (f", L+R = Quick Homesick for {a.homesick:g}s" if a.homesick else "")
          + ". Ctrl+C to stop.")
    attrs = None
    if a.traits or a.weaknesses:
        code = a.attr_seed or random.randint(1, MAX_CODE)
        attrs = AttributeSet(code, a.traits, a.weaknesses)
        print(f"Weapon attributes: run {code}")
    t0 = time.monotonic()
    timed_out = lambda: a.duration is not None and time.monotonic() - t0 >= a.duration
    r = None
    waiting_msg = None
    try:
        while not timed_out():
            # One connection session. On disconnect / wrong game: overlay off, retry.
            try:
                with PPSSPP() as pp:
                    addr = check_game(pp)
                    tables = AttrTables(pp, addr, attrs) if attrs and addr.WE_BLOCK else None
                    if attrs and tables is None:
                        print(f"Weapon traits are not available for the {addr.name} version yet.")
                    if r is None:
                        r = Randomizer(pp, addr, a.interval, a.energy_max, not a.no_stage_roll,
                                       a.stream, rng, homesick_s=a.homesick,
                                       armor_vulcan=not a.keep_armor_vulcan)
                    else:  # reconnected: keep timer and loadout, re-read the state
                        r.pp, r.a, r.state = pp, addr, None
                    r.attrs = attrs if tables else None
                    print(f"Connected to PPSSPP ({addr.name} version).")
                    waiting_msg = None
                    last_us = None
                    last_stream = 0.0
                    try:
                        while not timed_out():
                            now = time.monotonic()
                            # Count emulated time, so pausing PPSSPP itself (or a debugger
                            # pause) freezes the timer. Clamp jumps from savestate loads.
                            us = pp.cpu_status()["us"]
                            dt = 0.0 if last_us is None else min(max(us - last_us, 0) / 1000, 200.0)
                            last_us = us
                            if tables:
                                tables.step()
                            r.step(dt)
                            if now - last_stream >= STREAM_S:
                                write_stream(a.stream, r.stream_state())
                                last_stream = now
                            time.sleep(max(0.0, POLL_S - (time.monotonic() - now)))
                    finally:
                        try:
                            r.restore_armor()  # the armor gets its Triple 7 back
                        except Exception:
                            pass
                        try:
                            if tables:
                                tables.restore()
                        except Exception as e:
                            print(f"Weapon tables NOT restored ({e}): reset the game (Ctrl+B)")
            except (PPSSPPError, OSError, WrongGame, ConnectionClosed) as e:
                write_stream(a.stream, {"active": False})
                msg = str(e) or type(e).__name__
                if msg != waiting_msg:
                    print(f"Waiting for PPSSPP / the game ({msg}); retrying every {RETRY_S:g}s...")
                    waiting_msg = msg
                time.sleep(RETRY_S)
    except KeyboardInterrupt:
        pass
    write_stream(a.stream, {"active": False})
    print("Randomizer off.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
