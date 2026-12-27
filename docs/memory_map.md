# Memory Map — Rockman X: Irregular Hunter X, ULJM05043 v1.02 (PPSSPP v2.0.1)

Everything found so far, used or not. All addresses are **PSP addresses** (0x08xxxxxx); tools
read them through the PPSSPP debugger (docs/ppsspp_api.md). Data addresses are static (the
same in every savestate checked). "Confirmed" = tested by writing/observing; "TODO" = seen but
not understood. Experiment details: docs/findings.md.

Savestates used (user-made, in `emu/PPSSPP_201/memstick/PSP/PPSSPP_STATE`) come from **two
different saves**:
- *cleared save* (Vile Mode cleared, cost limit `∞`): `the_equip_screen_0/1`, `begin_stage_loadout_0/1`,
  `mid_stage_only_a_little_energy_in_subtank`.
- *new-playthrough save*: `mid_stage`, `boss_fight_one_hit_left` (intro highway, boss X), `ride armor`.

---

## 1. Save / progress struct (base `0x08A271A8`)

Read by the stage-start code through the getter `0x088211E8(base, slot)` (section 5).

### Confirmed

| Address | Offset | Type | Meaning | How verified |
|---|---|---|---|---|
| `0x08A271AB` | +0x03 | u8 | **Lives** left. At 0, the next death goes straight to stage select (no game-over screen seen) and lives reset to 2 | Death: 2 → 1. Wrote 0 + death → stage select, value 2 |
| `0x08A271AC..AF` | +0x04 | u8 ×4 | **Sub-tanks** 1–4: `0xFF` = not obtained, `0x00..0x20` = fill, **`0x20` = full** (16 bars, 1 bar = 2 units). The real copy outside the pause menu (see §2 sub-tank copy) | Menu bars match `06 00 00 00` (3 bars); write `20` → full bars; using a full tank refilled HP 2 → 32. New-playthrough save: `ff ff ff ff`. Unclear: the `06` tank gave only +3 HP (4 → 7) |
| `0x08A271B4` | +0x0C | u8 | **Life-ups** collected, one bit each (8). HP max = 16 + 2 × bits set; applied at the next stage start / respawn (HP max = player+0x35F) | New-run save (00, HP max 16): write 01 + respawn → HP max 18; write ff + respawn → 32. Cleared save: ff. Which bit = which stage: unknown Bits by stage (picked up in game, 2026-12-20): **bit 1 = Sting Chameleon, bit 3 = Launch Octopus, bit 5 = Boomerang Kuwanger, bit 7 = Spark Mandrill**; bits 0/2/4/6 = the other four (not mapped; the four known bits follow **bit = stage number − 1** (stages 2/4/6/8, §5a), so probably bit 0 Chill Penguin, 2 Storm Eagle, 4 Armored Armadillo, 6 Flame Mammoth — not tested). A pickup sets the bit and raises 0x08A3267F (HP max) and the HUD bar at once |
| `0x08A271B7` | +0x0F | u8 | **Arm** weapon, save/menu copy, 0–14 in wiki order (docs/vava_weapons.md) | Equip-screen screenshots: loadout 0 = 0 (Cherry Blast), loadout 1 = 6 (Popcorn Demon) |
| `0x08A271B8` | +0x10 | u8 | **Shoulder** weapon, save copy | 0 (Front Runner) / 12 (Parasite Sword) |
| `0x08A271B9` | +0x11 | u8 | **Leg** weapon, save copy | 0 (Bumpity Boom) / 14 (Burning Drive) |
| `0x08A271D0` | +0x28 | u8 | **Game state**, see the table below | Snapshots of each state + 30–50 ms polling |

**Game state values (`0x08A271D0`):**

| Value | Meaning | Notes |
|---|---|---|
| 0 | menu | Seen on the user's equip-screen savestates (probably after loading a save from the title). The equip screen reached from stage select shows 12, not 0 |
| 2 | READY intro | Stage start and after each respawn (~2 s) |
| 3 | playing | Also while riding the Ride Armor, and in the short scripted gaps of boss-defeat scenes |
| 5 | paused | In-game pause menu (Start) |
| 7 | in-stage dialogue | Text boxes, e.g. after defeating the intro boss and Zero's scene |
| 8 | dying | From HP 0 until the fade (~4 s) |
| 9 | after a cleared stage | Story scene after a boss (Sigma talk) **and the stage select / equip screen that follows a cleared stage** (2026-12-27) |
| 11 | stage select | Seen once: X mode, US |
| 12 | respawn step **or** after a game over | Respawn: held ~0.05 s, then 2. After a game over: held at the stage select / equip screen, or at the title (game over in Central Highway). Tell them apart by hold time (tools/game_state.py uses ≥ 1 s) |

**Stage select / equip screen:** no state value means it. Use the size of the loaded music instead: u32 `0x089F208C`
(US `0x089F270C`) = **`0x3C270`** there and nowhere else (findings.md, 2026-12-27; `game_state.at_select`).
Second marker, stage select only (not the equip screen): u16 `0x08A31CF6` (US `0x08A32376`) = **2**. It is the length in frames
of the last screen fade (fade object `0x08A31CE0`, countdown at +0x14, length at +0x16). Only the stage select's code uses 2.
The tools and the table act if **either** matches.

PPSSPP's own pause (Esc menu or debugger) does **not** change this byte; detect it with
`cpu.status` emulated time instead (docs/findings.md, 2026-12-20).

### TODO: seen, not understood

Values are *cleared save* / *new-playthrough save* unless stated.

| Address | Offset | Values | Guess |
|---|---|---|---|
| `0x08A27190`, `0x08A27194` | −0x18, −0x14 | `48 6e…` / `a8 6d…`, `98…` | Differs per savestate; pointer-like halves? |
| `0x08A271A4..A6` | −0x04 | differs per savestate | Unknown |
| `0x08A271A8` | +0x00 | `01` / `00` | Save-wide flag (Vile Mode cleared?) |
| `0x08A271AA` | +0x02 | `03` / `00` | Unknown (difficulty? clear count?) |
| `0x08A271B0` | +0x08 | `ff` / `00` | **Bosses defeated** bitmask (8 bosses → 0xFF)? |
| `0x08A271B5`, `0x08A271B6` | +0x0D, +0x0E | `0f 06` / `00 00` | B5: **sub-tank collected bits** (confirmed: Launch Octopus sub-tank = bit 2 `0x04`, Boomerang Kuwanger sub-tank = bit 3 `0x08`; the pickup also turned sub-tank slot 0 from FF to 00, so slots fill in pickup order). B6: extras (Frozen Castle + Speed Devil = bits 1, 2)? |
| `0x08A271BB` | +0x13 | `0b` / `00` | Unknown (count of something? 11) |
| `0x08A271C1..C7` | +0x19 | contains floats `-20.0`, `10.0`; varies | Checkpoint / camera position? (the player object also has −20, 10 at +0x2C/+0x30) |
| `0x08A271D8` | +0x30 | `01` / `11`, `17` | Not the stage number (that is `0x08A271CC`, §5a). Unknown |
| `0x08A271DD..DF`, `0x08A271F8..FC`, `0x08A27200..`, `0x08A2720C..`, `0x08A27224..2B` | | change during play | Floats (timers / positions) |
| (cost limit) | | | What turns the loadout cost limit off (`∞` on the cleared save). **Not needed** (the randomizer bypasses the check); not searched. If ever wanted: diff the two saves at the equip screen |

---

## 2. Player object (base `0x08A32320`, static)

### Confirmed

| Address | Offset | Type | Meaning | How verified |
|---|---|---|---|---|
| `0x08A32262..65` | −0xBE | u8 ×4 | **Sub-tanks, pause-menu working copy.** Opening the pause menu copies save `0x08A271AC` → here; using a tank changes only this copy (used tank removed, the rest shift left); closing the menu copies it back to the save copy. Stage start does **not** touch it | Menu open: `11000000` → `20100800`; use tank 1 → `10080000`; close → save `10080000` |
| `0x08A32345` | +0x25 | u8 | **Vile's action**: 01 idle, 02/03 walk, 05/06/07 jump/fall, 07 arm fire, 19 shoulder fire, **1A leg fire** (a flamethrower stays 1A while its flame lasts). Changing the leg weapon while 1A leaves him stuck flaming | Logged per action and per leg weapon; stuck test (docs/findings.md, 2026-12-20) |
| `0x08A32390` | +0x70 | u8 | Burst counter: index of the shot being fired (Trident Line 0-2, Longshot Gizmo 0-4) | Disassembly `0x0883AEA8` + logged; docs/findings.md, 2026-12-22 |
| `0x08A323FB` | +0xDB | u8 | 1 = current animation finished; writing 1 during a burst fires the next shot at once | docs/findings.md, 2026-12-22 |
| `0x08A323FF` | +0xDF | u8 | Animation speed (1 normal, 2 / 4 in bursts), set again at each new animation; writable, makes shoulder / leg weapons fire faster | docs/findings.md, 2026-12-22 |
| `0x08A3262C` | +0x30C | u32 | Player **HP**, 32 = full. Writing 0 kills Vile | Write 4 → HUD bar 4; write 0 → death + respawn |
| `0x08A3264C` | +0x32C | f32 | Current **weapon energy**, one pool for all 3 slots. Firing subtracts the weapon's WE per shot (its own value, not the equip cost; table in docs/vava_weapons.md; Necro Burst takes all 32). Refill per frame = `(max/3 + 16) / 120` (0.2222 at max 32), every frame, before the shot, capped at max | HUD code reads it; write breakpoint caught the refill code |
| `0x08A3267A` | +0x35A | u8 | **Runtime arm weapon**, read live: a write changes the weapon fired and the HUD icon at once | All 15 values fired |
| `0x08A3267B` | +0x35B | u8 | **Runtime shoulder weapon** | All 15 values fired |
| `0x08A3267C` | +0x35C | u8 | **Runtime leg weapon** | All 15 values fired |
| `0x08A32680` | +0x360 | u8 | **Weapon energy max** (refill cap). Read at stage start (0x0883A28C) | Write 12 → energy refills only to 12 |

**Loadout copy rules:** stage entry (out of stage → 2, also 9 → 2) and every respawn copy
save `0x08A271B7..B9` → runtime `0x08A3267A..7C`. Mid-stage writes to the save copy apply at the
next respawn/stage entry; writing the save copy skips the cost check. The game never rewrites the
runtime copy during play.

### TODO: seen, not understood

| Address | Offset | Observed | Guess |
|---|---|---|---|
| `0x08A3234C`, `0x08A32350` | +0x2C, +0x30 | f32 −20.0, 10.0 (also at +0x38/+0x3C, +0x120/+0x124) | Collision box / offsets |
| `0x08A3237C..84` | +0x5C..+0x64 | f32 3.6, 2, 2 | Movement constants? |
| `0x08A32389` | +0x69 | u8, checked before the energy refill | Refill-enabled flag? |
| `0x08A32474..88` | +0x154..+0x168 | f32 6, 20, 16, 4, 4 | Unknown |
| `0x08A32640`, `0x08A32645` | +0x320, +0x325 | f32 / u8 cleared by code just before the refill block | Unknown |
| `0x08A3267E` | +0x35E | u8 | **Byte copy of the current HP** (follows HP: 13 → 10 → 9 … on damage; a write of HP 9 to 0x08A3262C made it 9). Earlier taken for an HP max copy because it equals HP max at full HP | Log during play, 2026-12-20 |
| `0x08A3267F` | +0x35F | u8 | **HP max** (16 + 2 per life-up; 0x10 new run, 0x20 cleared save). Set from the life-up bits at stage start/respawn, and raised at once by a life-up pickup | Life-up tests 0x10 → 0x12 → 0x20; HP lock test |
| `0x08A32681` | +0x361 | `06` in both loadouts | Unknown |
| `0x08A326B6..C6` | +0x396..+0x3A6 | bytes cleared by code before the refill block | Unknown state flags |
| `0x08A326E8` | +0x3C8 | f32, compared right after the refill | A timer |
| `0x08A326F4` | +0x3D4 | `1` playing / `0` READY | In-control flag? |

---

## 3. HUD struct (base `0x08A31D60`) — display only, don't write

| Address | Offset | Type | Meaning |
|---|---|---|---|
| `0x08A31D63` | +0x03 | u8 | 1 playing / 0 paused (seen in a diff) |
| `0x08A31D7C` | +0x1C | u16 | HP bar target |
| `0x08A31D7E` | +0x1E | u16 | HP bar shown (steps +1 toward +0x1C) |
| `0x08A31D80` | +0x20 | u16 | HP bar length (max) |
| `0x08A31D82` | +0x22 | u16 | Energy bar length (max) — a write changes only the drawing |
| `0x08A31D84`, `0x08A31D86` | +0x24, +0x26 | u16 | Energy shown = `trunc(energy + 0.8)`; both written only when the energy float changes |

---

## 3b. Controller input (read only)

| Address | Type | Meaning | How verified |
|---|---|---|---|
| `0x08A31870` | u32 | **Buttons held**, PSP bit layout: SELECT 0x1, START 0x8, up 0x10, right 0x20, down 0x40, left 0x80, **L 0x100, R 0x200**, △ 0x1000, ○ 0x2000, × 0x4000, □ 0x8000. Physical buttons (before the game's key config) | Held SELECT / L / R / START through the debugger: only these bits set, cleared on release. `0x08A31874` is the same value; `0x08A31AA8`/`AC` hold it about one frame earlier |

In-stage use (default key config, checked 2026-12-20): × jump, □ arm, ○ leg, △ shoulder,
**L and R unassigned** ("何も割当てない"), SELECT opens the options menu (state 3 → 5; a second
SELECT closes it: 6 → 3). The randomizer uses L + R together for Quick Homesick.

---

## 4. Other addresses seen in diffs (meaning unknown)

| Address | Observed |
|---|---|
| `0x089D0798` | 1 playing/dying, 4 paused/READY |
| `0x08A321F0` | 0 playing, 2 paused |
| Pause-menu data at `0x09006000..` and `0x09086000..` | many bytes change only in the pause menu (two copies 0x80000 apart: likely double-buffered display lists) |
| `0x089E6B..`, `0x09000000..` | values change constantly while firing (graphics / particles) |

---

## 4b. System data (JP; US + 0x680)

| Address | Type | Meaning | Verified |
|---|---|---|---|
| `0x08A31D00` | u8 | Unlock bits; **bit 0 = Vile mode selectable** in New Game (US `0x08A32380`). Read live at the title menu. The game autosaves it into the system save (`IHXSYS` / `MMMHXSYS`) | Written on JP and US with a new system save, Vile game started; findings 2026-12-25 |

## 5. Code addresses (MIPS, for breakpoints)

| Address | What |
|---|---|
| `0x088211E8` | Getter `loadout(save_base, slot)`; called 3× from the stage-start copy |
| `0x0883A250..0x0883A298` | Stage start / respawn: copies the save loadout into player+0x35A..0x35C, then reads the energy max (+0x360) |
| `0x0881E690..0x0881E6CC` | HUD: energy display `trunc(player+0x32C + 0.8)` → HUD+0x24/+0x26 |
| `0x0881E6D8..0x0881E6FC` | HUD: HP bar steps HUD+0x1E toward HUD+0x1C (calls `0x08915EC0` with `0x089F1C60` = the sound object (§5a), so a sound effect) |
| `0x088418A8..0x08841920` | Weapon energy refill (`lbu 0x360(s0)` = max; skipped when player+0x69 == 0) |
| `0x0883B90C` / `0x0883B910` | On-foot fire: writes the weapon's **shot type** to player+0x3D2 and a slot code to +0x3D3 |
| `0x0883C550` | On-foot shot spawn `(player, …)`: `0x0880689C(6, player+0x3D2)` → class, constructs the shot, shot+0x68 = 6, +0x69 = shot type, +0x6B = 0; then subtracts WE (tables at `0x089AEFF0` / `0x089AF02C` / `0x089AF078` by slot, §5c) |
| `0x0880689C` | Class lookup `(category, id)`; category 6 = shots |
| **`0x08942D00`** | **Ride Armor vulcan: `ori a1,zero,0x27`** = shot type passed to `0x0880689C` (original word `0x34050027`) |
| **`0x08942D28`** | **Ride Armor vulcan: `ori a2,zero,0x27`** = shot type stored in shot+0x69 (original `0x34060027`). The armor sets shot+0x6B = 1 and charges no WE |
| `0x08942CBC` / `0x08942CC0` | Dead stub `b self` (`1000FFFF`) + its delay-slot nop (`00000000`). The tools put the armor's shot type in `0x08942CC0` as `ori zero,zero,T` (still a nop) |
| `0x08942CF8` | Ride Armor: `ori a0,zero,6` (`0x34040006`), first argument of the `0x0880689C` call; ra = `0x08942CF4` here (left by an earlier call). The patch makes it `lbu a1,-0x34(ra)` (`0x93E5FFCC`) |

**Ride Armor data-byte patch** (tools/randomizer.py and the CT; US: every address + 0x714, same
words): `0x08942CC0` ← `0x340000TT`, then `0x08942CF8` ← `0x93E5FFCC` (`lbu a1,-0x34(ra)`, ra =
`0x08942CF4`), `0x08942D00` ← `0x34040006` (`ori a0,zero,6`, the `a0` load moved into the delay
slot), `0x08942D28` ← `0x93E6FFA4` (`lbu a2,-0x5C(ra)`, ra = `0x08942D1C`). In that order every
partial state is valid. After that only the data byte TT changes. ra values verified by breakpoints.

### Shot types (category 6), per weapon (logged at `0x0880689C`, 2026-12-21)

| Slot | #0 | #1 | #2 | #3 | #4 | #5 | #6 | #7 | #8 | #9 | #10 | #11 | #12 | #13 | #14 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Arm | 23 | 24 | 25 | 26 | **27** | 22 | 31 | 32 | 33 | 34 | 28 | 29 | 2A | 2B | 2C |
| Shoulder | 20 | 35 | 36 | 37 | 38 | 3E | 3F | 40 | 41 | 42 | 3A | 39 | 3B | 3C | 3D |
| Leg | 21 | 2D | 2E | 2F | 30 | 43 | 44 | 45 | 46 | 47 | 48 | 49 | 4A | 4B | 4C |

Arm #4 (Triple 7) = 0x27 = the Ride Armor's vulcan. Some weapons spawn more than one shot per
press (shoulder #1/#10/#13 ×2, #4 ×4; flamethrowers ×3).

---

## 5a. Sound bank / music table (JP, for the music-fix research)

Stage → pack entries (`rockx_pack.dat`, from the stage survey): X mode stage 0–8 = 17, 23, 27, 31, 35, 39, 43, 47, 53 (each preceded by a small entry: 22, 26, 30, …); Vile mode = 18, 25, 29, 33, 37, 41, 45, 50, 55 (+ 24, 28, 32, …). **Stage 13 = Prototype Weapons Plant with frozen lava** (after Chill Penguin is beaten in the session): X 48, Vile 51 (+ 46/49), same theme sizes as 47/50, its own bank-table row (same values as stage 7). No other stage has a second pack.

Sound object `0x089F1C60` (the same object the HUD passes to `0x08915EC0`). One table for every
scene (equip screen, stage), cleared and refilled at each scene load. Verified 2026-12-21 on
`the_equip_screen_0` → entry-18 stage and `begin_stage_loadout_0` (see findings.md).

| Address | Type | Meaning | How verified |
|---|---|---|---|
| `0x089F1C60` +0x000 `[128]` | u32 | Relative offset of each sound in the bank (filled by the pack loader) | `0x08915938` adds it to the base |
| `0x089F1E8C` (+0x22C) `[128]` | u32 | **Absolute pointer** of sound *i* (RIFF/ATRAC3plus). Slot 0 = stage theme (= pack sub-file `0xFFFF0040`), 1–4 other music, 10–31 SFX; empty slots = base with size 0 | Breakpoint in the player; slot 0 = 0x09C70000 = `sceAtracSetDataAndGetID` buf |
| `0x089F208C` (+0x42C) `[128]` | u32 | **Size** of sound *i* | slot 0 = 0xC6590 = the sub-file size |
| `0x089F1E77` (+0x217) | u8 | **Mode: 0 = X, 1 = Vile** (row of the base table) | Stage survey 2026-12-21: 0 on all 9 X stages, 1 on all 9 Vile stages |
| `0x089F1E60` (+0x200) | u32 | Bank cursor while loading (next free offset, 0x100-aligned) | `0x08924018..0x08924040` |
| `0x08A271CD` | u8 | **Checkpoint number** in the stage (0 = start). Write it, then die: respawn at that checkpoint. The position itself (f32 x, y at `0x08A271C0`) is set by the stage script (`03` + i32 x·1000, y·1000; all stages at `0x089BC8A8..0x089C7620`) | Palace 3: 1–5 tried live, 4 = room before the last fight |
| `0x08A271CC` | u8 | **Stage number** (save struct +0x24): 0 Central Highway, 1 Abandoned Missile Base, 2 Recon Base Ruins, 3 New-type Airport, 4 Subterranean Base, 5 Energy Mine Ruins, 6 Fortress Tower, 7 Prototype Weapons Plant, 8 Electromagnetic Power Plant, **13 Prototype Weapons Plant, frozen lava** (entered after beating Chill Penguin in the same session, even on a cleared save; a savestate from before the fight gives 7 again). **9, 10, 11 = Sigma fortress stages 1, 2, 3** (Vile mode loads packs 60, 62, 64; X packs 59, 61, 63 hold the same theme, so nothing to swap). 14, 15 have bank-table rows, not identified (12: see the end of this cell). Mandrill's stage stays 8 after Storm Eagle is beaten (no variant). Boss per stage (entered live 2026-12-22): 1 Chill Penguin, 2 Sting Chameleon, 3 Storm Eagle, 7/13 Flame Mammoth, 8 Spark Mandrill; 4/5/6 by stage name (Launch Octopus / Armored Armadillo / Boomerang Kuwanger). 12 is probably Sigma stage 4 (its bank row sits with 9–11, and pack 65 is the only fortress pack without an X/Vile pair), not entered yet. Same in both modes. Stage select writes it at `0x08827B60`; change a0 there to enter any stage (9–12 entered this way) | Stage survey: picks the pack (table below) and the bank base |
| `0x089B50D8` | {u32 base, u32 ?}[16 per row] | Bank base per (row, stage): `0x09C70000`, `0x09C80000`, `0x09D00000`, `0x09CA8000`, … | Vile entry-18 stage = 0x09C70000, X airport = 0x09C80000 (SetData buf) |

| Code | What |
|---|---|
| `0x08915B68` | Clears the 128-slot table (start of a scene load) |

**US (ULUS10068):** sound object `0x089F22E0` (+0x680: offsets `0x089F22E0`, pointers `0x089F250C`, sizes `0x089F270C`, mode `0x089F24F7`), stage `0x08A2784C` (+0x680), base table `0x089B5748` (**+0x670**; rows 0/1 identical to JP). Same pack entry numbers and theme sizes. Verified 2026-12-21 (findings.md).
| `0x08924030` / `0x08924054` | Pack loader, per sound sub-file: `offset[slot] = cursor` (store), then `0x08916728(obj, slot, size)` stores the size. Slot = byte 1 of the sub-file id `0xFFFFss40` |
| `0x08915938` `(obj, stage)` | `ptr[i] = base + offset[i]` for all 128 slots, base = u32 at `0x089B50D8 + mode*0x80 + stage*8`. Called from `0x088202F4`, **at the end of the stage-start jingle, ~9 s after the pack was read and just before the theme starts** (pointers stay 0 until then) |
| `0x08915D78` `(obj, track)` | Starts music: `0x0891F7E8(obj+0x224 player, ptr[track], size[track])` |
| `0x0891F614` `(player, buf, size)` | Calls `sceAtracSetDataAndGetID(buf, size)` (whole track in RAM, loop forever) |

---

## 5c. Weapon attribute tables (JP, static data; found 2026-12-22)

All plain data, read on every shot / hit, so a write applies at once. "Live" = tested by writing;
"read" = decoded from the code or matched to known values only. **US = JP + 0x670** for the energy
block (`0x089AF660`) and the damage table (`0x089AE230`), same contents; the US damage routine is at `0x08838038` (+0x660).
Both found by content and tested live (2026-12-22).

| Address | Type | Meaning | How verified |
|---|---|---|---|
| `0x089AEFF0` / `0x089AF02C` | f32[15] each | WE per shot, arm / shoulder | Live (arm #0: 1.6 → 16); all values match vava_weapons.md |
| `0x089AF068` | u8[15] | Shoulder shots per press (1,3,1,1,5,…). Also multiplies the WE needed to fire (`0x0883B958`) | Read |
| `0x089AF078` | f32[15] | WE needed to start firing, leg | Read |
| `0x089AF0B4` | f32[5] | WE charged by leg #10–14 (0.4, 0.36, 0.625, 0.5 per frame; 20 at once) | Read |
| `0x089AF0C8` | u32[5] | Leg #10–14 flame duration in frames (40, 50, 32, 40, 20) | Read |
| `0x089AF0DC` / `0x089AF0EB` / `0x089AF0FA` | u8[15] each | **Weapon → shot type**, arm / shoulder / leg | Live: arm #0 → 0x42, 0x21, 0x33 fired Necro Burst, Bumpity Boom, Lost Lamb. The WE charged stays the original weapon's |
| `0x089AF118` | u8[15] | **Arm fire delay** in frames, loaded into player+0x3C8 at each shot (7, 3, 4, 20, 2, 10 ×5, 2, 2, 2, 60, 2) | Live: Cherry Blast 7 → 0 = 8 → 27.5 shots/s, → 30 = 2/s; Golden Right 60 → 5 = 1 → 5/s |
| `0x089AF109` | u8[15] | **Arm fire mode**: 0 vulcans (fires while held), 4 missiles, 3 rocket punches (one shot per press). Copied to player+0x3D7 (`0x08A326F7`) at stage start / respawn **only** | Live: +0x3D7 = 4 stops Cherry Blast's hold fire; 0 gives Humerus Crush hold fire |
| **`0x089ADBC0`** | u16[22][73] | **Damage: [target class][damage id]**, row = 146 bytes. Class = target+0x314, id = shot+0x314 | Live: also on Chill Penguin and Flame Mammoth (damage and reaction 3); id 25 set to 9 → HP 30 → 21. Matches the wiki chart on 578 of 585 values |
| `0x089AE84C` | u8[0x51] | Shot type → damage id (used by `0x0883789C`; normal shots get their id in their constructor) | Read |

Damage ids: Vile's 45 weapons have ids 25–69, one each, in list order (arm, shoulder, leg), except
Metal Crescent 51 and Quick Homesick 50.

Boss classes (from the wiki chart): X highway 1, Kuwanger 4, Penguin 7, Mammoth 8, Armadillo 9,
Chameleon 10, Mandrill **and** Bospider 11, Eagle **and** Rangda 15, Octopus 16, X palace 17, Zero 18.
Mammoth differs from the chart for Serotinal Bullet (3, chart 2) and Longshot Gizmo (6, chart 3);
Octopus for arm #13 (6, chart 3) and the flamethrowers leg #10/11/12/14 (1/1/2/6, chart 0).

Damage word: low byte = damage; `0x0700` = reaction field (3 on weakness hits, copied to target+0x356);
`0x0800` = no flinch; `0x1000` = extra call `0x08837764(target, shot+8)`; `0x2000` = shot not used up on a
kill; `0x4000` = shot survives the hit (live); `0x8000` = deflected. **`0x0000` = no collision at all**: leave
those cells alone (a class 21 object became hittable when its 0 was overwritten).

Hit code: `0x08818140` (targets × shots) → `0x08837784` (can hit?) → `0x088379D8(target, shot)` (damage).
Object fields (JP; US HP is at +0x314): +0x30C u16 HP, +0x30E u16 contact damage, +0x314 u8 class / damage id.
Shot speeds are constants inside each shot's code (`0x08849000–0x08858700`), not a table.

---

## 5b. US version: Mega Man Maverick Hunter X (ULUS10068 v1.01)

Found 2026-12-21 by matching code between RAM dumps (`snapshots/us_begin_stage_0.bin`,
`us_weapon_select.bin` vs `begin_stage_loadout_0.bin`; instruction immediates masked), then
checked live from `mhx_weapon_select` / `mhx_begin_stage_0`. Weapon numbering is the same
(equip screen Distance Needler / Fatboy / Bang Away Bomb = save loadout 3 / 2 / 4).

**Data: US = JP + 0x680** (save struct, HUD, controller, player object), with one exception:

| What | JP | US | How verified (US) |
|---|---|---|---|
| Save struct base | `0x08A271A8` | `0x08A27828` | code `lui 0x08A2 / addiu 0x7828`; lives 2, life-ups 0xFF, tank bits 0x0F |
| Game state | `0x08A271D0` | `0x08A27850` | 0 equip screen, 3 playing, 5 pause and options menu |
| Save loadout | `0x08A271B7` | `0x08A27837` | 3 / 2 / 4 at the equip screen, as shown |
| Sub-tanks (save) / pause copy | `0x08A271AC` / `0x08A32262` | `0x08A2782C` / `0x08A328E2` | wrote 20 10 08 00 → START → copy 20100800 |
| Controller held | `0x08A31870` | `0x08A31EF0` | L+R = 0x300 |
| HUD energy bar length | `0x08A31D82` | `0x08A32402` | 0x20 |
| Player object | `0x08A32320` | `0x08A329A0` | — |
| Action | `0x08A32345` | `0x08A329C5` | 1 idle |
| **HP** | `0x08A3262C` (+0x30C) | **`0x08A32CB4` (+0x314)** | 32; write 6 → HUD bar 6. Player fields from about +0x2BC to +0x320 sit 8 bytes later in US (code: `0x2BC` → `0x2C4`) |
| Energy (f32) | `0x08A3264C` | `0x08A32CCC` | 32.0; firing spent it |
| Runtime loadout | `0x08A3267A` | `0x08A32CFA` | wrote 6 / 7 / 14 → Popcorn Demon, Rising Specter fired, HUD icons changed |
| HP max / energy max | `0x08A3267F` / `0x08A32680` | `0x08A32CFF` / `0x08A32D00` | 0x20 / 0x20 |

(The byte at player +0x35E did not follow an HP write in US; no tool uses it.)

**Code moved piecewise** (insertions): +0 near `0x0880689C`, +0x55C in `0x0881xxxx–0x0882xxxx`,
+0x660 in `0x0883xxxx–0x0884xxxx`, **+0x714 at the Ride Armor vulcan: `0x08943414` / `0x0894343C`**
(`0x34050027` / `0x34060027`, same as JP). Read-only tables (WE costs): +0x670 (`0x089AF02C` → `0x089AF69C`).

---

## 6. PPSSPP host side (not game memory)

For the final Cheat Engine table: the PPSSPP window (class `PPSSPPWnd`) answers message
`0xB118` with the host address of PSP memory (lParam 0/1 = low/high 32 bits); host address =
base + PSP address. Game ID via `0xB11A`. Details: docs/ppsspp_api.md.
