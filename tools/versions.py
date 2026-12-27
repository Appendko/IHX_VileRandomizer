"""Supported game versions and their addresses (PSP addresses; docs/memory_map.md).

  JP  Rockman X: Irregular Hunter X     ULJM05043 v1.02
  US  Mega Man Maverick Hunter X        ULUS10068 v1.01

The US data addresses are the JP ones + 0x680, except player HP (+0x314 in the US player
object instead of +0x30C). Code moved piecewise; the only code the tools touch is the Ride
Armor vulcan (+0x714 in US). Verified 2026-12-21 (memory_map.md section 5b).
"""
from __future__ import annotations

from types import SimpleNamespace

JP_ADDR = dict(
    STATE=0x08A271D0,        # u8 game state (game_state.py)
    LIVES=0x08A271AB,        # u8
    TANKS=0x08A271AC,        # u8 x4 sub-tanks, save copy (0xFF = not owned, 0x20 = full)
    LIFEUPS=0x08A271B4,      # u8, one bit per stage's life-up
    TANK_BITS=0x08A271B5,    # u8, one bit per sub-tank
    SAVE_LOADOUT=0x08A271B7, # u8 x3 arm/shoulder/leg, save copy (read at stage start/respawn)
    PAD_HELD=0x08A31870,     # u32 buttons held (PSP bits)
    UNLOCKS=0x08A31D00,      # u8 system data: bit 0 = Vile mode can be chosen in New Game
    SND_SIZE=0x089F208C,     # u32 size of the music that is loaded (stage theme; game_state.at_select)
    FADE_LEN=0x08A31CF6,     # u16 length of the last screen fade in frames (2 = stage select only)
    HUD_EN_LEN=0x08A31D82,   # u16 HUD energy bar length (drawing only)
    TANKS_PAUSE=0x08A32262,  # u8 x4 pause-menu working copy of the sub-tanks
    ACTION=0x08A32345,       # u8 Vile's action
    ANIM_SPEED=0x08A323FF,   # u8 speed of Vile's current animation (fire_rate.py)
    HP=0x08A3262C,           # u32 player HP
    ENERGY=0x08A3264C,       # f32 weapon energy
    RT_LOADOUT=0x08A3267A,   # u8 x3 runtime copy (read live)
    HP_MAX=0x08A3267F,       # u8 16 + 2 per life-up
    ENERGY_MAX=0x08A32680,   # u8 weapon-energy max
    ARM_MODE=0x08A326F7,     # u8 fire mode of the arm weapon; the game sets it only at stage start/respawn
    WE_BLOCK=0x089AEFF0,     # weapon energy tables, 216 bytes (attributes.py; memory_map.md 5c)
    ARM_DELAY=0x089AF118,    # u8 x15 frames between arm shots
    DMG_TABLE=0x089ADBC0,    # u16 damage[22 target classes][73 ids]
    # Ride Armor vulcan (code; see randomizer.py ARMOR_*): data word + three patched instructions
    ARMOR_DATA=0x08942CC0,   # delay-slot nop of a dead `b self` stub; holds the shot type
    ARMOR_S1=0x08942CF8,     # li a0,6           -> lbu a1,-0x34(ra)
    ARMOR_S2=0x08942D00,     # ori a1,zero,0x27  -> ori a0,zero,6
    ARMOR_S3=0x08942D28,     # ori a2,zero,0x27  -> lbu a2,-0x5C(ra)
)

US_DATA_SHIFT = 0x680
US_CODE_SHIFT_ARMOR = 0x714
US_ADDR = {k: v + (US_CODE_SHIFT_ARMOR if k.startswith("ARMOR_") else US_DATA_SHIFT)
           for k, v in JP_ADDR.items()}
US_ADDR["HP"] = 0x08A32CB4   # player +0x314 (JP: +0x30C)
US_ADDR["WE_BLOCK"], US_ADDR["DMG_TABLE"], US_ADDR["ARM_DELAY"] = 0x089AF660, 0x089AE230, 0x089AF788   # JP + 0x670, found by content

VERSIONS = {
    ("ULJM05043", "1.02"): SimpleNamespace(name="JP", **JP_ADDR),
    ("ULUS10068", "1.01"): SimpleNamespace(name="US", **US_ADDR),
}


def supported() -> str:
    return ", ".join(f"{i} v{v} ({a.name})" for (i, v), a in VERSIONS.items())


def lookup(game_id: str | None, version: str | None) -> SimpleNamespace | None:
    return VERSIONS.get((game_id, version))
