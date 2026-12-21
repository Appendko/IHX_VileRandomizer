# Findings — experiment log

Format: action / expectation / result / conclusion.

## 2026-12-19 — Phase 1 live checks

- **Action:** connect, status, screenshot, ○ press, load `the_equip_screen_0`, pause,
  timed run, disasm, breakpoint, snapshot.
  **Expectation:** all work per the v2.0.1 source.
  **Result:** all work; screenshots need the CPU paused (handled in the client).
  **Conclusion:** the toolkit is usable for Phases 2–4 without user help for
  savestate/menu work.
- **Observation:** the equip screen in `the_equip_screen_0` shows cost `06/∞`.
  This save has Vile Mode cleared, so the loadout cost limit is already off (matches
  the EN wiki). Loadout: Cherry Blast / Front Runner / Bumpity Boom, plus Frozen
  Castle and Speed Devil (both owned). The on-screen text says 射程8m and 装備コスト:02.
- **Observation:** the debugger port is reachable from 192.168.232.1, not just
  localhost (see ppsspp_api.md, Bind).

## 2026-12-19 — Phase 2: loadout addresses

- **Action:** RAM snapshots of the 4 user savestates; group diff (equip+stage, loadout 0 vs 1),
  then a search for pattern (0,0,0)→(6,12,14).
  **Result:** `0x08A271B7..B9` in all 4 (save/menu copy); `0x08A3267A..7C` only in the stage.
  The wiki order is confirmed for 6/12/14 (the equip screen shows Popcorn Demon / Parasite
  Sword / Burning Drive, cost 28).
- **Controls (button probe):** □ = arm, △ = shoulder, ○ = leg, ✕ = jump. L/R: nothing visible.

## 2026-12-19 — Phase 4 preview: mid-stage swap (tests i + ii)

- **Action:** load `begin_stage_loadout_0`, pause, **write `06 0C 0E` to 0x08A3267A** (runtime
  copy), resume, fire □/△/○, screenshot. Reference: the same on `begin_stage_loadout_1`.
  Control: write to the save copy 0x08A271B7 instead.
  **Expectation:** unknown; this is the open design question.
  **Result:** a runtime write gives exactly the reference projectiles for all 3 slots (green
  missile, purple crescent, blue fireball) and the HUD icons update. A save-copy write changes
  nothing. Neither copy is rewritten by the game afterwards (checked after firing).
  **Conclusion:** mid-stage swaps work, including to weapons not brought, at least at stage
  start. Assets appear to be loaded on demand or always resident. Still to check: all 45
  weapons, swaps later in a stage, death/respawn (does the runtime copy reset from the save
  copy?), stage transitions, Ride Armor.

## 2026-12-19 — 45-weapon sweep (runtime writes)

- **Action:** on `begin_stage_loadout_0`, write each index 0–14 to each runtime slot, fire, screenshot.
  **Result:** no crashes. All 15 arm and 15 leg weapons show distinct effects. Shoulder: all fire.
  Necro Burst (#9) is a large blue sphere around Vile (needed a mid-fire screenshot). Front Runner/Fatboy
  projectiles fly high, above the earlier crop.
  **Conclusion:** every weapon works when swapped in mid-stage, so assets are not loaded per loadout.

## 2026-12-19 — Phase 2: HP, energy, state

Memory writes (all from savestate `begin_stage_loadout_0`; reload = undo):

| Address | Value | Why | Result |
|---|---|---|---|
| HUD `0x08A31D7C..86` (each) | 4 | which u16 is what | +0x1E = HP bar, +0x20 = HP bar length, +0x22 = energy bar length, +0x26 snaps back (display of energy) |
| `0x08A3264C` region | (read only) | write breakpoint on 0x08A31D86 → HUD code 0x0881E690 reads f32 player+0x32C | energy = float |
| `0x08A32680` | 12 | energy max? (refill code 0x088418B0 loads player+0x360) | energy refilled to 12 only, so confirmed |
| `0x08A3262C` | 4, then 0 | HP? | HUD shows 4; 0 → dying (state 8) → respawn about 4 s later with HP 32 |
| runtime loadout | 01 01 01 then HP 0 | does respawn reset the loadout? | yes, runtime ← save copy at state 8→12 |
| save loadout `0x08A271B7` | 07 0C 03 then HP 0 | does respawn use the save copy? | yes, the respawn fires Parasite Sword etc. |
| save loadout on equip screen | 03 04 05, then 決定 | stage start copy / cost check | runtime = 03 04 05 at state 0→2 |

- Game state byte `0x08A271D0` found by diffing snapshots of play/pause/dying/READY (see memory_map.md).
- Phase 3: the stage-start/respawn copy is at 0x0883A250..0x0883A288 (getter 0x088211E8 on save struct 0x08A271A8).
  No per-weapon asset loading is needed (the sweep above swaps freely).

## 2026-12-20 — User savestates: boss, Ride Armor, mid-stage (user's randomizer + hp_lock running)

- **boss_fight_one_hit_left** (intro highway, boss X): fired all weapons → X defeated. States:
  3 → 7 (dialogue) → 3 (short scripted gaps) → 7 … → 9 (Sigma cutscene, ~19 s) → 2 → 3 in the
  next stage. The randomizer timer froze in 7/9 and rolled on the 9 → 2 entry. No crash.
- **ride armor**: state stays 3 while riding; the HUD shows "Limit" instead of the weapon icons.
  A roll during the ride was harmless; when the limit expired Vile was on foot with the rolled
  loadout, and arm/shoulder fired (leg not visible, energy probably spent).
- **mid_stage**: HP 0 → 8 → 12 → 2 → 3; respawn at the checkpoint kept the rolled loadout (save copy).
- **Bug found:** the randomizer counted wall time while PPSSPP was paused (state byte stays 3),
  so it rolled during a debugger pause. Fixed: the timer now uses emulated time (`cpu.status us`,
  verified: 1.02 s per 1 s running, 0 s over a 2 s pause).
- **User feedback:** 30 s interval is good; energy max 32 is needed almost always (some weapons
  could not fire otherwise), so it is now the default.
- **Timer pause check (new code, mid_stage, 5 s interval):** debugger pause 8 s → no roll; the
  timer resumed where it stopped. PPSSPP Esc menu (sent Esc to the window) → emulated time 0.0 s
  over 2 s (`game.status paused: true`), no roll. Note for tools: while the Esc menu is open,
  `cpu.stepping` / `gpu.buffer.screenshot` do not answer (requests time out), so test scripts
  must not screenshot in that menu. The randomizer only uses cpu.status + memory reads, which answered.

## 2026-12-20 — Sub-tanks, lives, stage select (savestate `mid_stage_only_a_little_energy_in_subtank`)

| Action | Result | Conclusion |
|---|---|---|
| Diff save region vs other savestates | `0x08A271AC..AF` = `06 00 00 00` here, `00 00 00 00` (begin_stage), `ff ff ff ff` (new-playthrough save) | Sub-tank fill per tank, 0xFF = not owned |
| Write `20 20 20 20`, open pause menu → sub-tank tab (d-pad right) | All four tanks full (16 bars) | 0x20 = full |
| HP 2, use tank 1 (`20 10 08 00`) | HP 32; `0x08A32262` → `10 08 00 00`; save copy unchanged until the menu closed, then `10 08 00 00` | Pause menu works on its own copy and writes back on close |
| HP 4, use the `06` tank | HP 7 | Tank units vs HP unclear (not needed) |
| Death | `0x08A271AB` 2 → 1 | Lives |
| Lives 0 + death | State 8 → 12 and stays 12 at stage select; lives back to 2; no tank copy-back | State 12 held = stage select / equip screen |
| Stage start after writing save tanks | `0x08A32262` unchanged | Stage start doesn't sync tanks; the save copy is the one that matters |
| End-to-end: randomizer + tank_refill, respawn then game over then stage start | Respawn: no refill, no "out of stage". Game over: tanks `06000000` → `20202020`. Stage start: fresh roll | tools/game_state.py tracker works; randomizer bug (no roll after stage select) fixed |

## 2026-12-20 — Phase 6: Cheat Engine table (IHX_VileRandomizer.CT)

- Built from `ct/vile_randomizer.lua` by `tools/build_ct.py`. CE API names checked against
  `C:\Program Files\Cheat Engine\celua.txt`.
- Offline: `lua ct/test_logic.lua` (fake CE API + simulated memory): 19/19 pass (rolls, both
  pauses, savestate rewrite, respawn vs stage select, tank refill, HP lock, stream file).
- Live, real CE + PPSSPP (`mid_stage_only_a_little_energy_in_subtank`):
  - Table opened by command line; Lua ran without a prompt (this CE's setting); auto-attached to
    PPSSPPWindows64.exe; monitor entries resolved `psp+…` (base from message 0xB118) and showed
    correct values.
  - Toggle clicked → stage-start roll; timer roll at the shown time; both loadout copies written;
    stream file correct.
  - PPSSPP Esc menu: `remaining` frozen for 9 s, `running:false` (message 0xB119 = 0).
  - Game over → out of stage → next stage rolled; sub-tanks `06000000` → `20202020` 1.1 s after
    reaching stage select, not while in the stage.
  - HP lock: HP 10 → 32. Unticking everything → stream `{"active":false}`.
  - **Not tested:** the Ctrl+A hotkey (synthetic key presses from SendKeys don't trigger CE hotkeys).

## 2026-12-20 — Life-ups (savestate `mid_stage`, new-run save)

| Write | Result |
|---|---|
| `0x08A271B4` = 01, then die → respawn | HP 16 → 18; `0x08A3267E/7F` 10 → 12; HUD HP bar length 18 |
| `0x08A271B4` = ff (fresh load), die → respawn | HP 32; `0x08A3267E/7F` = 20 |

Conclusion: `0x08A271B4` = life-up bitmask, +2 HP max per bit, applied at stage start/respawn.

## 2026-12-20 — Which bit is which item (pickups on the user's new-run savestates)

| Action | Result |
|---|---|
| `before_lifeup_octopus`: hold right | `0x08A271B4` 00 → 08 (bit 3); HP max 16 → 18 |
| `before_subtank_octopus_need_hold_right`: hold right | `0x08A271B5` 00 → 04 (bit 2); tank slot 0 FF → 00 (owned, empty) |
| `before_subtank_kuwanger`: shoulder = Quick Homesick (11), stand still | It was the Kuwanger **life-up** (elevator-top spike platform): `0x08A271B4` 00 → 20 (bit 5); HP max 18 |
| `before_lifeup_chameleon…`: user played (shoulder kept on Quick Homesick) | `0x08A271B4` 00 → 02 (bit 1) |
| `before_lifeup_spark_need_hold_right`: user grabbed it with Quick Homesick | `0x08A271B4` 00 → 80 (bit 7); `0x08A3267F` = 18 and HUD HP bar 18 at once, `0x08A3267E` still 16 |

Conclusion: life-up bits are per stage (CHA 1, OCT 3, KUW 5, MAN 7); sub-tank bits in B5 (OCT 2),
tank slots fill in pickup order.

| `before_subtank_kuwanger` (remade by the user): user grabbed it with Quick Homesick | `0x08A271B5` 04 → 0C (bit 3); tank slot 1 FF → 00 |
| Watcher log of `0x08A3267E` during play | Dropped 13 → 10 → 9 → 6 → 3 with damage: it is a byte copy of HP, **not** HP max. HP max = `0x08A3267F`. The HP lock (fixed 01fb7c4) had read the wrong byte; fixed, retested live: HP 7 → 16 with max 16 |

## 2026-12-20 — Give items (tools/give_items.py, CT entry 4)

| Action | Result |
|---|---|
| `before_lifeup_spark…`, give_items running, in stage | Nothing written |
| Lives 0 + HP 0 → game over → stage select (12) | Gave at once: B4 00 → 80, B5 04 → 0C, tanks 20 ff ff ff → 20 20 ff ff |
| Enter Spark Mandrill from there | HP 18 / max (0x08A3267F) 18, HUD bar 18: the life-up applies at stage start |
| Set the bit mid-stage with the item on screen | Item stays visible (already spawned). Whether a set bit stops it spawning at stage start: not checked yet |

## 2026-12-20 — Flamethrower stuck after a roll (user report from a full run)

User: with a flamethrower on the leg, a roll that changes the leg weapon while it fires often
leaves Vile stuck flaming until he is hit or gets another flamethrower. Savestate
`begin_stage_loadout_1` (leg = Burning Drive).

| Action | Result |
|---|---|
| Hold ○ (Burning Drive), write leg = 0 (Bumpity Boom) mid-flame, release ○ | Reproduced: still flaming 1.8 s later, energy empty, holding right doesn't move him |
| Diff player object idle vs flaming vs stuck | `0x08A32345` (player+0x25) 01 → **1A** while flaming and stays 1A when stuck (also +0x26/+0x27, +0xDC, +0x3D2..+0x3E2) |
| Log `0x08A32345` per action | Idle 01; walk 02, 03; jump 05, 06, 07; arm 07; shoulder **19**; leg **1A** (all 15 leg weapons). Non-flame leg weapons: back to 01 within the hold; flamethrowers 10–13: 1A until ~0.5–1 s after release or ~1.5 s of flame. Jump + leg: 05 1A 06 07 |
| Switch mid-flame in the air | Stuck too (1A stays) |
| Switch 0.5 s after release, flame not over yet (still 1A) | Stuck |
| Wait until `0x08A32345` ≠ 1A, then switch (all 5 flamethrowers) | Not stuck: walks right (02 03), the new leg weapon fires and ends normally (1A → 01) |
| tools/randomizer.py with the fix, interval 2 s, timer runs out mid-flame | Log "roll waits: leg weapon firing" at 2.09 s, flame ends 2.61 s, roll at 2.72 s; walking works after |

Conclusion: the game leaves the leg-firing action only through the current leg weapon's code,
so changing the leg weapon while the action is 1A strands it. The randomizer (Python + CT) now
holds a due roll while `0x08A32345 == 0x1A` and rolls as soon as it isn't.

## 2026-12-20 — Quick Homesick on L + R (design B2, user's choice)

Design: L + R during play → shoulder = Quick Homesick (#11) for 10 s of play, roll timer
paused, then the rolled shoulder comes back. Savestate `mid_stage` (loadout 04 04 0B).

| Action | Result |
|---|---|
| Diff RAM with SELECT / L / R / START held vs none | `0x08A31870` (and copies) = PSP button bits: 0x1, 0x100, 0x200, 0x8 |
| Hold L, R, SELECT, ○, △, □ in turn; log action + state | L, R: nothing (action stays 01). SELECT: state 3 → 4 → 5, options menu. ○ 1A, △ 19, □ 07 |
| Key config screen (options menu → キーコンフィグ) | L and R: "何も割当てない" (nothing assigned) |
| Write shoulder 11 mid-stage, press △ | Quick Homesick thrown, HUD icon changes at once |
| Swap shoulder 11 → 4 while the boomerang flies (0.1 s and 0.3 s after the throw) | The boomerang flies on and comes back exactly as without a swap (screenshots side by side); △ then fires shoulder 4 normally; walking normal |
| Swap 4 → 11 while shoulder 4 fires | No problem; next △ throws Quick Homesick |
| tools/randomizer.py --interval 6 --homesick 3, L + R at 2 s | Shoulder 9 → 11 at once (runtime + save), roll timer stays at 4 s, back to 9 after ~3.2 s, timer goes on from 4 s; a second L + R during the buffer ignored; L alone nothing |
| ct/test_logic.lua (simulated) | L + R, pause freezes the buffer, second press ignored, timer waits, L + R held through a menu needs a fresh press, leaving the stage restores the save copy: all pass |

Conclusion: the projectile doesn't depend on the shoulder slot, so the buffer can end at any
moment (no wait like the leg-firing fix). Done in tools/randomizer.py (`--homesick`, default
10 s), the CT (`HOMESICK_S = 10`), overlay.html (green 10 s countdown) and cards.html (only
changed cards are dealt).

## 2026-12-20 — Weapon energy per shot, all 45 weapons

Read `0x08A3264C` (f32) several times per frame while the game runs, from full energy
(max 32), for a 0.15 s press and a 1 s hold of every weapon, two full passes: identical.
(Frame stepping with `cpu.runUntilTime` was unreliable in a loop: sometimes the CPU kept
running. Not needed: the regen makes every frame visible.)

| Check | Result |
|---|---|
| Energy 5 → full, no firing | +0.2222 every frame = `(32/3 + 16) / 120` |
| Cherry Blast from 32 / from 20 | −1.6 / −1.378: the frame's refill comes first (capped), then the shot |
| Necro Burst from 20 | does not fire |
| All 45 | table in docs/vava_weapons.md; values ≠ equip-screen costs |

Correction: the old note "Necro Burst: 32 → 2.67" was a read about 12 frames after the shot
(12 × 0.222 = 2.67); Necro Burst takes the whole 32.


## 2026-12-21 — Ride Armor vulcan: where its weapon comes from

Savestate `ride armor` (Sting Chameleon stage, Vile in his armor). In the armor: □ punch,
△ vulcan, ○ dash; no WE spent.

- Log breakpoints: on foot, firing reads the arm slot at `0x0883C60C` (the WE step of the
  spawn function `0x0883C550`), which spawns via `0x0880689C(6, shot type)`. In the armor,
  nothing writes player+0x3D2/0x3D3; `0x0880689C` is called 23× in 0.4 s with `(6, 0x27)` from
  `0x08942D04`.
- Mapped the shot type of all 45 weapons (table in memory_map.md §5): 0x27 = arm #4 Triple 7.
- The armor code loads the type as a constant: `0x08942D00 ori a1,zero,0x27` and
  `0x08942D28 ori a2,zero,0x27`.
- **Code patch test** (from the savestate; a savestate load restores the original words, verified):
  wrote both instructions with another type, held left + △ for ~0.6 s.
  - All 15 arm types (0x22–0x2C, 0x31–0x34): fire left correctly at the vulcan rate, no WE;
    missiles explode, Popcorn Demon splits, punches fly / return. No crash, state stays 3.
  - Shoulder 0x20/0x35/0x3A, leg 0x21/0x2F: fire or spawn to the **right** (backwards; they seem to
    use Vile's own facing, not the armor's). 0x42 Necro Burst fills the screen; 0x39 goes both
    ways; leg 0x44 pillar / 0x48 flamethrower go left; 0x4C engulfs the armor. No crash either.
- Conclusion: the armor's weapon can be changed by a 2-word code write; arm types behave
  properly, shoulder/leg types are glitchy (direction) but stable in this short test.

## 2026-12-21 — Ride Armor fires the rolled arm weapon (Python)

- tools/randomizer.py writes the two code words (`ori aN,zero,T`, T = arm shot type) through the
  debugger API whenever they differ from the rolled arm weapon (checked every poll, so a savestate
  load that restores the original code is patched again), and writes 0x27 back when it stops.
  It refuses to patch if the words aren't `0x340500xx` / `0x340600xx`.
- Live test (`ride armor`, --interval 5): rolls arm 5 → 11 → 14 → 5; code followed each roll
  (0x22 → 0x29 → 0x2C → 0x22) and the armor fired missiles / Spoiled Brat / Infinity Gig /
  missiles. After stop: 0x34050027 / 0x34060027.
- **JIT problem for the CT:** a debugger `memory.write` makes PPSSPP recompile the changed code
  (the patch works even after the armor has already fired). A direct process-memory write (what
  Cheat Engine does: WriteProcessMemory at Memory::base + addr, base from window message 0xB118
  with **lParam** 0/1) does **not**: after the armor had fired once, a direct write of 0x22 left it
  firing Triple 7. Raw RAM holds no block markers (no 0x68xxxxxx emuhack words around the armor
  code), so rewriting a block start doesn't force a recompile either. CPU core: JIT (CPUCore = 1).
- `gp` = 0 at the armor code (the game doesn't use it), so a one-instruction `lbu a1,off(gp)` data
  load isn't possible. Registers there: s0 = 0x08A08440 (armor object?), sp = 0x09FBC860.

## 2026-12-21 — US version support in the Python tools

tools/versions.py holds the JP address table and the US one (JP + 0x680; HP 0x08A32CB4; Ride
Armor code + 0x714); `check_game` returns the table of the running game. Live tests on US
(ULUS10068 v1.01):
- randomizer (`mhx_begin_stage_0`, --interval 4): "US version", rolls read back OK; L+R → shoulder
  11 in both copies, back to 5 after 3 s, timer waited. Armor code followed arm #10 (0x28 at
  0x08943414 / 0x0894343C), 0x27 restored on stop.
- hp_lock: HP written 7 → back to 32.
- give_items + tank_refill (`mhx_weapon_select`, life-up bit and Kuwanger bit cleared, one tank
  unowned): life-ups 7F → FF, tank bits 07 → 0F, tanks 00 10 00 FF → 00 10 00 20 → 20 20 20 20.
JP regression (`ride armor`): "JP version", rolls OK, armor code followed arm #12 (0x2A).

## 2026-12-21 — Ride Armor: data-byte patch (CT and Python)

The CT can't change code once PPSSPP's JIT has compiled it (see above), but data writes always
work. So: three instructions are patched once to read the shot type from a data word, and the
rolls only rewrite that word (addresses + words: memory_map.md §5).
- Data word: the delay-slot nop `0x08942CC0` of a `b self` stub at `0x08942CBC` (never runs).
  `ori zero,zero,T` keeps it a nop; its low byte is T.
- `gp` is 0 there, so the loads are relative to `ra`: breakpoints showed ra = `0x08942CF4` at
  `0x08942CF8` and ra = `0x08942D1C` at `0x08942D28` (in the delay slot at `0x08942D00`, ra is
  already `0x08942D04`, so the first load moved one instruction up, to `0x08942CF8`, and the
  `li a0,6` that was there moved into the delay slot).
- CE-style test (WriteProcessMemory only, in a fresh PPSSPP process, `ride armor`): data 0x22 →
  missiles, 0x29 → Spoiled Brat, 0x2C → Infinity Gig, 0x27 → Triple 7; state stayed 3.
  The same test fails (always Triple 7) in a process where the armor had already fired: a
  savestate load does not clear the JIT. So the table patches as soon as it is turned on, and
  the README says to turn it on before the first ride.
- US: the words at +0x714 are identical (`1000FFFF 00000000 … 34040006 … 34050027 …
  00402025 … 34060027`, from the `mhx_*` dumps). Live (`mhx_ride_armor_at_right`, walk right
  into the armor, fire left), fresh US PPSSPP: CE-style writes 0x22 / 0x29 / 0x2C / 0x27 →
  missiles / Spoiled Brat / Infinity Gig / Triple 7, state 3; then tools/randomizer.py arm 5 / 11 / 14
  and restore → the same four. Same as JP.
- tools/randomizer.py switched to the same patch (debugger writes). Live JP test (`ride armor`):
  arm 5 / 11 / 14 → 0x22 / 0x29 / 0x2C, restore → 0x27; same pictures as the CE-style test.
- CT: `armor_sync` runs every tick while the randomizer is on (also outside stages), patches
  again if a savestate load put the original code back, and leaves everything alone if a word
  is unexpected. Stopping writes 0x27. Offline Lua tests pass (JP + US).

## 2026-12-21 — Ride Armor: does PPSSPP's Reset clear the translated vulcan?

Fresh JP PPSSPP, `ride armor`: fired (JIT translates the original vulcan), then the data-byte patch
by direct process writes (as Cheat Engine does): still Triple 7 (as before). Then *Emulation →
Reset* (Ctrl+B, sent to the window): the game rebooted (auto-save notice). Loaded `ride armor`
again, patched the same way, fired: **0x22 fired** (same shot as the earlier 0x22 tests).
Conclusion: Reset clears PPSSPP's JIT cache; restarting PPSSPP is not needed. README updated.
Not tested: closing and reopening the game in the same window (Reset is enough).

