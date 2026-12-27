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
  *(Answered later: all 45 work (sweep below); respawn copies save → live (Phase 2: HP, energy,
  state); swaps all through full playthroughs with the randomizer; leg weapon must not change
  while firing (2026-12-20); Ride Armor fires the rolled arm weapon (2026-12-21).)*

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


## 2026-12-21 — How the Vile Music Fix patches work (US xdelta and JP version)

Patches: US "Vile Music Fix" by FrankyBuster (romhacking.net #6350, xdelta for ULUS10068, SHA-1
ef19fda8… = our US ISO) and the JP port by fsworld009 (hackmd). Applied the US xdelta with an own
VCDIFF decoder (scratchpad, not run: the bundled xdelta.exe); compared the user's patched JP ISO
read-only.
- The xdelta rebuilds the ISO (smaller, files moved) but the **only file whose content changes is
  `USRDIR/rockx_pack.dat`**; `rockx_pack.loc` (69 offset/size pairs) is unchanged.
- rockx_pack.dat entries are mostly `LINK` sub-archives (header: `LINK`, count byte at +4, then
  16-byte records id/offset/size/0). Stages come as pairs: X-mode pack and Vile-mode pack
  (23/25, 27/29, 31/33, 35/37, 39/41, 43/45, 47+48/50+51, 53/55).
- Changed: entries 25 29 33 37 41 45 50 51 55, in each only sub-file id `0xFFFF0040` (RIFF WAVE,
  fmt 0x270 = ATRAC3plus), size 0xC6590 in all of them = the same Vile theme (same MD5;
  entry 18, presumably Vile's intro stage, has it too and is left alone).
  *(Confirmed 2026-12-22: Vile Central Highway (stage 0) loads entry 18.)*
- The X packs' `0xFFFF0040` are the X stage themes, sizes 0x73390–0xEDF90; most are bigger than
  0xC6590, so the hack re-encoded them to exactly 0xC6590 bytes. JP patch: same entries, same
  number of changed bytes in each, so the same re-encoded audio.
- Runtime (US, `mhx_begin_stage_0`): the Vile theme RIFF is in RAM at **0x09C70000**, followed by
  the stage's other RIFF sub-files (other tracks, then SFX) back to back (next at 0x09D36600). So
  the stage's audio block is loaded into RAM; the track is not streamed from the disc.
Conclusion: a RAM-only fix is possible in principle but needs X's original track, which is not in
RAM in Vile mode (it would have to be read from the user's ISO) and is bigger than the slot.

## 2026-12-21 — Music fix step 1 (JP): how a stage's music is loaded and played

Method: log-only CPU breakpoints (`logFormat`) on the import stubs `sceIoOpen/Lseek/Read(Async)`
(`0x089A4A38..0x089A4A88`) and `sceAtrac*` (`0x089A4C70..0x089A4CD8`); the log arrives as
WebSocket `log` events. Then exec/write breakpoints + `hle.backtrace` up from the decoder call.
Memory write breakpoints do **not** catch the pack data copy (it goes through PPSSPP's memcpy
replacement); they do catch normal `sw` stores.

| Action | Result |
|---|---|
| `x_stage_select` (X mode, Storm Eagle selected, screenshot OK), press ○ (JP confirm; × does nothing) | Reads `rockx_pack.dat` entry **30** (0x4C5B000, 2×128 KB) then entry **31** (0x4C9A000) in 128 KB chunks into one buffer `0x09220040`. Then `SetDataAndGetID(0x0955DE50, 0x265D0)` (short jingle), ~9 s later `SetDataAndGetID(0x09C80000, 0xDD5B0)` = entry 31's `0xFFFF0040` (X airport theme), loop forever |
| `the_equip_screen_0` → 決定 → ○ | Reads only entry **18** (30 chunks). `SetDataAndGetID(0x09C70000, 0xC6590)` = Vile theme. Stage looks like the airport, but entry 18 ≠ entry 33 (the Vile airport pack): these savestates load the stage the patch does **not** change (patched JP ISO: entry 18 identical) |
| Exec BP on `0x0891F614` with `a1 == 0x09C70000` + backtrace | Chain `0x08915D78` → `0x0891F7E8` → `0x0891F854` → `0x0891F614` → SetData. `0x08915D78(obj=0x089F1C60, track)` takes ptr/size from `obj+0x22C+4i` / `obj+0x42C+4i` |
| Read the table at the call | Slot 0 = 0x09C70000/0xC6590 (theme), 1–4 = other music (0x09D64A00/0x5B1A0, 0x09DBFC00, 0x09D36600, 0x09DDCC00), 10–31 SFX up to 0x09E7CD60; empty slots = 0x09C70000 size 0 |
| `begin_stage_loadout_0`, write HP (0x08A3262C) = 0 → death → respawn | **No file IO.** Release + `SetDataAndGetID(0x09C70000, 0xC6590)` again: the respawn replays slot 0 from the table. Table unchanged |
| Same, but first write slot 0 = 0x09D64A00 / 0x5B1A0 (slot 1's track) | After respawn `SetDataAndGetID(0x09D64A00, 0x5B1A0)`: **the redirect is used and survives the death** (audio not listened to) |
| Write BP on slot 0 from the equip screen | Before the load slot 0 = 0x09D00000/0x3C270 (equip-screen music; entry 56's theme has that size). `0x08915B68` clears all 128 slots; then `0x08915938` (from `0x088202F4`) fills `ptr[i] = base + offset[i]`, base from the table at `0x089B50D8` by (obj+0x217, stage) |

Conclusion: the game keeps the whole stage theme in RAM and plays it from a pointer/size table
that it fills once per scene load and re-reads on every (re)start of the music. Pointing slot 0
(`0x089F1E8C`/`0x089F208C`) at X's track somewhere in RAM is enough; the write must come after
`0x08915938` runs (or the music must restart, e.g. a death). The LINK copy seen at 0x09FBEA40
is only on the loader thread's stack. Open for step 2: free RAM for a ~1 MB track (the bank ends
at 0x09E7CD60 in the entry-18 stage), and the Vile-airport stage (entry 33) itself.

### Savestates made by Claude for this (2026-12-21)
- `cc_vile_eagle_equip`: from `the_equip_screen_0`, × back to stage select (cursor was on
  **Central Highway**, so entry 18 = Vile's intro stage), ↓ ← to Storm Eagle, ○. Equip screen,
  cursor already on 決定: start the stage with ○, (1 s), ○.
- `cc_vile_eagle_stage`: the same, just after the stage start (Vile standing, theme playing).

Vile airport (from `cc_vile_eagle_equip`): reads entry 32 (2 chunks) + **entry 33**; same jingle
`0x0955DE50/0x265D0`, then theme `SetDataAndGetID(0x09C80000, 0xC6590)`. Table: slot 0
0x09C80000/0xC6590, 1 0x09D5C200/0x6E910, 2 0x09DCAC00/0x1CFD0, 3 0x09D46600/0x15BD0, SFX
10–15 up to 0x09DFB9E0. Base 0x09C80000 = the same as X's airport, so X's 0xDD5B0 track does
not fit in place (it would overrun slot 3 at 0x09D46600): it needs free RAM elsewhere.

## 2026-12-21 — Music fix step 2 (JP): free RAM for X's track

The game takes its heap area at fixed addresses (bank bases like 0x09C80000 are constants), not
through the kernel: `memory.info.list` type alloc shows only the ELF (0x08804000–0x08A35300,
.bss ends 0x08A35290), sceMpeg (0x08A39000–0x08A42700) and thread stacks (0x09F8AC00–0x09FFFC00).
So "free" had to be measured.

| Check | Result |
|---|---|
| 4 KB blocks that are all zero in **18 snapshots**: `cc_vile_eagle_stage` (+1 s, +60 s and +120 s scripted play, after death/respawn, pause menu) and 13 savestates: both equip screens, X stage select, X mid-stage, Central Highway stage, boss fight, mid_stage, Ride Armor, Octopus / Kuwanger / Spark stages, slot-0 state, load_undo, weapon_in_dark_background | Zero everywhere: **0x08A45000–0x09000000 (5.8 MB)**, 0x09019000–0x09080000, 0x09099000–0x09200000, 0x09260000–0x09320000, 0x094DD000–0x09520000, 0x09958000–0x09AC0000, 0x09E8F000–0x09F89000 |
| PPSSPP write tags (`memory.info.list` type write; they persist across savestate loads, and catch IoRead/memcpy, which memory breakpoints miss) on 0x08A45000–0x09000000 | Only `MemInitU` (kernel zero-fill at boot) over the whole session. Control: the sound bank shows `ReplaceMemcpy/IoRead/…rockx_pack.dat` tags |
| Log-only **read+write** memory breakpoint on 0x08B00000–0x08C00000 from `cc_vile_eagle_equip`: stage load, 60 s play, death + respawn, pause menu in/out. Control: write watch on lives 0x08A271AB | Candidate: **0 hits**. Control: 4 hits |

Conclusion: **0x08B00000–0x08C00000 (1 MB) is free** during a Vile stage and in every scene
seen; the biggest X track (0xEDF90) fits. Not covered: FMV cutscenes, the ending, the US version
(check there separately). If anything did use it between stages, it would only overwrite our
copy, which is rewritten at each stage load anyway.

## 2026-12-21 — Music fix step 3 (JP): proof of concept, X's airport theme in Vile's airport

Source: the user's unpatched JP ISO, `rockx_pack.dat` entry 31, LINK sub-file `0xFFFF0040`
(offset 0xEF850 in the entry, 0xDD5B0 bytes, MD5 f5ee72e2…): RIFF/WAVE ATRAC3plus, 2 ch, 44100 Hz,
13092 bytes/s = 69.2 s, `smpl` loop 313209 → 3052474 (end). LINK sub-file IDs: `0xFFFFss40`
= sound table slot `ss` (0x0040 → 0, 0x0140 → 1, …). X entry 31 and Vile entry 33 share slots 1
(0x6E910) and 3 (0x15BD0); slot 0 differs, slot 2 differs in size.

| Action | Result |
|---|---|
| `cc_vile_eagle_equip`, exec BP at `0x088202FC` (just after the table fill `0x08915938`), ○ … ○ | Stopped during the stage load; slot 0 = 0x09C80000 / 0xC6590 (Vile theme) |
| Write the 0xDD5B0-byte track to **0x08B00000** (64 KB `memory.write` chunks, read back = equal), slot 0 ← 0x08B00000 / 0xDD5B0, resume | Jingle first (as usual), then the player object (`[0x089F1C60+0x224]` = 0x089D3DC4: +0xA0 buf, +0x90 size, +0x54 state) has buf **0x08B00000**, size 0xDD5B0, state 3. Decoder output buffers 0x0920012C / 0x0920232C: real PCM (peaks 9k–27k). No ME-channel warnings. Saved **`cc_musicfix_poc_eagle`** |
| From `cc_musicfix_poc_eagle`: HP = 0 → respawn | buf still 0x08B00000, state 3, lives 2 → 1 |
| Then 90 s more (track is 69 s): poll every 10 s + log SetData/Release | Always buf 0x08B00000, state 3, PCM peaks 9.8k–23k; **no** SetData/Release: the ATRAC loop handles it |

Conclusion: the redirect works end to end on JP. Not yet checked by ear (user; *done 2026-12-22,
JP and US*), and not yet checked: boss-room music change (slots 1–3 are the same files in X and Vile packs), pause menu,
stage clear. For a CT without breakpoints: the theme starts ~9 s after the table fill (jingle
first), so polling slot 0 for the Vile theme size 0xC6590 and swapping before then is enough.

## 2026-12-21 — Music fix step 4 (JP): all stages mapped; tools/music_fix.py

**Stage survey** (scratch script: from `the_equip_screen_0` × → stage select, or
`x_stage_select`, pick each of the 9 icons, start, log `sceIoLseekAsync` offsets → pack entries,
read bytes): `0x08A271CC` = stage number 0–8 (same in both modes), `0x089F1E77` = 0 in X mode,
1 in Vile mode. Pack pairs X/Vile: 0 Central Highway 17/18, 1 Abandoned Missile Base 23/25,
2 Recon Base Ruins 27/29, 3 New-type Airport 31/33, 4 Subterranean Base 35/37, 5 Energy Mine
Ruins 39/41, 6 Fortress Tower 43/45, 7 Prototype Weapons Plant 47/50, 8 Electromagnetic Power
Plant 53/55. This is exactly the set the ISO patch changes (stage 0 left alone).

**Timing surprise:** a first version of the tool polled for slot 0 = Vile theme and rewrote
ptr/size. It lost every time at stage start: write-logging slot 0 showed CLEAR (`0x08915B68`) at
the load, the size written by the loader (`0x08916738`) 0.6 s later while the pointer stays 0,
and the **fill (`0x08915938`) only at the end of the jingle, 0.02 s before the theme's
SetData**. Fix: during the jingle (ptr 0, size = 0xC6590) write `offset[0]` (`0x089F1C60`) =
FREE − base (u32 wrap) and the size; the game's fill then computes ptr = 0x08B00000 itself.
`offset[slot]` is stored before the size (`0x08924030`, then the setter call at `0x08924054`),
so once the size reads 0xC6590 the offset is final.

**tools/music_fix.py** (+ tools/iso_pack.py, ISO9660/LINK reader) run beside the game, second
WebSocket client, 10 Hz poll. Tests (decoder calls logged by a separate client):

| Case | Theme `SetDataAndGetID` |
|---|---|
| Vile stages 1–8 started from the equip screen | `0x08B00000` with the X sizes 0xCA590, 0x73390, 0xDD5B0, 0xE4810, 0xDE060, 0xD6F90, 0xEDF90, 0xD3A10: all 8 correct, tool says "before the fill" |
| Airport then Recon Base Ruins (copy replaced) | 0xDD5B0 then 0x73390 |
| Vile Central Highway; X-mode airport | untouched (0x09C70000/0xC6590; 0x09C80000/0xDD5B0) |
| Tool started mid-stage (`cc_vile_eagle_stage`) | "after the fill" path: pointer rewritten, used from the next respawn (player buf 0x08B00000 after a death) |

### US (ULUS10068 v1.01)
- Music table found by searching a US airport-stage dump for the size 0xC6590 with the SetData
  pointer 0x200 bytes before it: sizes `0x089F270C`, pointers `0x089F250C` = JP + 0x680.
  Stage `0x08A2784C` = 3, mode `0x089F24F7` = 1 (+0x680). Base table found by content at
  `0x089B5748` (+0x670); rows 0 and 1 identical to JP. US ISO: same 69 pack entries, same entry
  numbers and theme sizes for all 18 stage packs. US stubs: `sceAtracSetDataAndGetID`
  0x089A5550, `sceIoLseekAsync` 0x089A5330. US: × confirms, ○ cancels.
- Free RAM: 0x08A46000–0x09000000 all zero in 7 US snapshots (mhx_weapon_select,
  mhx_begin_stage_0, mhx_ride_armor_at_right, mhx_x_stage_select, mhx_x_mid_stage, slot-0
  state, airport stage); read+write watch on 0x08B00000–0x08C00000 over the Central Highway and
  X-airport stage loads: 0 hits.
- tools/music_fix.py on US: Vile airport → `SetData(0x08B00000, 0xDD5B0)`, Recon Base Ruins →
  0x73390, airport again → 0xDD5B0 (copy reloaded); Central Highway and X airport untouched;
  death → player buf still 0x08B00000. Saved `cc_mhx_musicfix_eagle` (US Vile airport with the X
  theme, after a respawn) for listening.

## 2026-12-21 — Music fix: fail-safe, guard, CT port

**Fail-safe** (tools/music_fix.py and the CT): the 1 MB at 0x08B00000 is free on evidence
(step 2), not proof. So: (1) the area is written only if it holds zeros or one of our own
copies (theme + zero padding over the whole 1 MB, so a shorter theme leaves no leftovers);
anything else → leave the game alone, Vile theme, off for the session. (2) While a copy is in
use it is compared block by block in turn (Python 16 KB per 0.1 s poll, CT 4 KB per 50 ms tick:
a full pass in ~6 s / ~11 s); if it changed → slot 0 back to the game's Vile theme
(offset/pointer/size), off for the session. (3) The swap stays "ours" while slot 0 points at
the copy **or is still 0 with our size** (before the fill at the jingle's end). A first
version treated pointer 0 as "new scene" and lost track during the jingle (found by the CT test).
(4) Unpatched-ISO check by content, not size: the ISO patch re-encodes X's themes to exactly
0xC6590 bytes, so a size check accepted the patched ISO. Now: pack 33's theme must equal pack
18's (Central Highway, never patched).

Live tests (US, separate client logging SetData): normal + `--guard` → 0x08B00000/0xDD5B0;
1 KB of 0x55 written into the copy mid-stage → warning + slot 0 back to 0x09C80000/0xC6590 within
the 8 s, respawn plays the Vile theme; next stage in the same session → stays Vile; fresh start
with `GAMEDATA` bytes planted at 0x08B80000 → refused, Vile theme. Debugger `memory.write` leaves
no PPSSPP write tag (only the boot `MemInitU` remains).

**--guard**: log-only read+write memory breakpoint over the area (`logFormat` "GUARD pc ra")
plus a 2 s poll of `memory.info.list` write tags (catches IoRead/memcpy, which breakpoints
miss). Logs hit 1/10/100/1000 per pc to the console and music_guard.log. Synthetic check
(guard pointed at US player HP): reports pcs 08817FAC, 0881EAF8, 088211F4 with counts.

**CT** (record 5 "X stage music in Vile stages (reads your .iso)", ct/vile_randomizer.lua):
same logic in Lua; ISO path = setting MUSIC_ISO, else every `.iso` in `[Recent]` of ppsspp.ini
(portable: `<exe dir>\memstick\PSP\SYSTEM`, else Documents\PPSSPP), first whose UMD_DATA.BIN id
matches the running game and that is unpatched. `[Recent]` order is not "currently open"
(FileName0 was JP while US ran). Table writes inside CE `pause()`/`unpause()`. Offline test
(ct/test_logic.lua, fake CE + the real ISOs + a fake ppsspp.ini listing the patched ISO first):
all music cases pass (before/after fill, stage change clears the old copy, stage 0 / X mode
alone, corruption → restore, foreign data refused, off/on, switch-off before and after the fill,
US +0x680/+0x670, patched ISO skipped). Not yet run inside Cheat Engine itself
(enumModules, pause/unpause, readBytes tables: user's CE test). *(Done 2026-12-22 on JP and US,
see the entries at the end.)*

## 2026-12-22 — Music fix: copy moved to 0x08F00000; guard watches allocations

Why: PPSSPP's allocation record shows the kernel's user blocks bottom-up (ELF 0x08804000,
sceMpeg 0x08A39000, scePsmf 0x08A42700–0x08A44C00) and thread stacks top-down (0x09F8AC00+).
The zero area 0x08A45000–0x09000000 starts exactly at the end of the last module: almost
certainly the kernel's free pool, which hands out memory from the bottom. 0x08B00000 was only
0.7 MB above its start; the copy now sits at the top end, **0x08F00000–0x09000000** (zero in all
JP and US snapshots of step 2). `memory.mapping` for this game: user memory 0x08800000 + 24 MB
only; 0x0A000000 = "Invalid address" (the game does not ask for the larger memory of later PSP
models). Also mapped: volatile memory 0x08400000 (4 MB), not used.

- `--guard` now also lists PPSSPP's `alloc`/`suballoc` records overlapping the area (and logs
  what is already there at start). Synthetic check on a thread stack: "memory request (alloc)
  0x09f8ac00+0x10000 … stack/CsePspAtrac3DecodeThrd".
- Live JP test with `--guard`: airport 0x08F00000/0xDD5B0, Recon Base Ruins 0x08F00000/0x73390,
  Central Highway and X airport untouched, mid-stage start → used after the respawn. Guard log:
  no hits, no tags, no allocations. CT offline test: all pass. (US: same constant, not re-run.)

## 2026-12-22 Music fix: Vile theme in Flame Mammoth's stage after Chill Penguin

- User report: after beating Chill Penguin, Flame Mammoth's stage played the Vile theme (every
  entry, until a savestate from before the fight was loaded). From that savestate: X theme, fine.
- Live trace (read-only log breakpoints on slot 0 offset/ptr/size writes, LSEEK, fill, SetData;
  user replayed Penguin with tools/hp_lock.py): entering Mammoth's stage after the fight gives
  **stage byte 13** (not 7), LSEEK 0x06de6000 (entry 49) + 0x070f1800 (entry 51), slot 0 offset 0,
  bank base 0x09c80000, fill → SetData 0x09c80000 / 0xC6590 (Vile theme). music_fix only knew
  stages 1–8, so it did nothing (the log line "stage 1" at 01:02:38 was the Penguin stage itself).
- ISO: entry 48 (X) / 51 (Vile) are the frozen stage's packs; themes 0xEDF90 / 0xC6590 like 47/50.
  Bank table row 13 = row 7 values in both modes. No other stage has a second pack.
- Fix: stage 13 → X pack 48 in tools/music_fix.py and ct/vile_randomizer.lua; CT offline test
  for stage 13 added (ALL PASS).
- Live check after the fix (user, music_fix --guard restarted): frozen Mammoth (13) → X theme.
  Spark Mandrill's stage before and after beating Storm Eagle: stage 8 both times (pack 55), X theme.
  Sting Chameleon = stage 2 (pack 29). Sigma 1/2/3 = stages 9/10/11 (packs 60/62/64); their
  themes equal X packs 59/61/63 byte for byte, so the tool correctly leaves them alone. Central
  Highway (0, pack 18) left alone as designed. Guard: no hits.
- CT record 5 in real Cheat Engine (user, JP, 2026-12-22): status "waiting for a Vile stage" at
  stage select, "ON (Irregular Hunter X.iso)" on entering the airport (ISO found through PPSSPP's
  recent files), X theme; respawn keeps it; untick in stage → Vile theme back; tick again → X theme;
  frozen Mammoth (13) → X theme. No Lua output (no errors).
- CT record 5 in real Cheat Engine, US (user, 2026-12-22, from mhx_weapon_select): airport →
  "ON (Mega Man Maverick Hunter X.iso)", X theme; Flame Mammoth's stage (normal, stage 7) →
  X theme. Then (after beating Chill Penguin) the frozen-lava stage (13) → X theme; untick in
  stage + respawn → Vile theme, tick + another respawn → X theme. US verified like JP.

## 2026-12-22 — Weapon attributes: are they data? (research for attribute randomization)

All from savestates `begin_stage_loadout_0` and `boss_fight_one_hit_left`, JP; reload = undo.
Tables and decoding: memory_map.md §5c.

| Write | Value | Result |
|---|---|---|
| `0x089AEFF0` (WE, Cherry Blast) | 16.0 (was 1.6) | One shot: energy 32 → 16.2 |
| `0x089AF0DC` (shot type, arm #0) | 0x42 / 0x21 / 0x33 (was 0x23) | Arm button fires Necro Burst / Bumpity Boom / Lost Lamb; action back to idle; WE charged = Cherry Blast's |
| same | 0x24 | Fired, but the screenshot was too late to show the shot |
| `0x089AF0EB` (shoulder #0), `0x089AF0FA` (leg #0) | 0x2B, 0x3E | Vile fires and returns to idle; projectile **not** seen in the screenshots |
| `0x089ADBC0` column 25, all 22 classes | 0x0009 | Hit on object 0x08A15460 (class 21): HP 30 → 21, shot used up (HP set to 30 first) |
| same | 0x4005 | HP 30 → 25, shot survives (state 2) |
| `0x08A3262C`, `0x08A3264C`, `0x08A3267A..7C` | HP 16, energy 32, weapon choice | Test set-up |

Without the table write, Cherry Blast, Humerus Crush and Front Runner hit nothing in 9 s each (class 21 has 0
there = no collision; boss X was never hit). So **no damage test on a real boss yet**.

## 2026-12-22 — Weapon traits + weaknesses in randomizer.py: live tests, JP and US

Run 48213 (`--traits --weaknesses --attr-seed 48213`), from `begin_stage_loadout_0` (JP) and
`mhx_begin_stage_0` (US). Writes: energy block 216 bytes (JP `0x089AEFF0`, US `0x089AF660`), damage columns 25-69
(JP `0x089ADBC0`, US `0x089AE230`), HP = 0 for the death test.

| Check | JP | US |
|---|---|---|
| Tables equal the computed set after the start | yes | yes |
| Savestate load brings the original back → rewritten | yes, after 0.5 s | yes |
| Death + respawn keeps the set, no extra write | yes | yes (3 writes in total: start, savestate, restore) |
| Both tables byte-exact original after the tool stops | yes | yes |

- Flamethrower energy (JP, one press, lowest energy from 32): Wild Horse Kick 24.67, Light 31.80;
  Dragon's Wrath 24.89, Wasted 15.89. Threshold and drain both follow the trait.
- US damage on a highway enemy (Cherry Blast, HP set to 100): original 99; damage word set to 7: 93.
- US tables found by content at exactly one place each, whole damage table identical to JP.
- Not tested yet: a Maverick (damage, reaction stun-lock, piercing hit rate); needs `maverick_fight_start`.

## 2026-12-22 — Weapon attributes on real Mavericks (JP)

Savestates `maverick_fight_start` (Chill Penguin, class 7, object 0x08A117A0) and
`maverick_fight_start_flame_mammoth` (class 8, object 0x08A15100), both made by the user. `tools/attr_probe.py` writes
the damage word, sets the boss's HP to 120 and keeps Vile's HP and energy up.

| Test | Result |
|---|---|
| Cherry Blast, word 1 → 5 | Drops of 1 → 5 on both bosses |
| One shot, with and without 0x4000: Cherry Blast, Fatboy, Deadstar Hug on Mammoth | One hit each time, same total. No extra boss damage from piercing |
| One Cherry Blast on a highway enemy (class 1), 0x0001 / 0x4001 | 1 damage both times within 1 s |
| Constant Cherry Blast, 600 frames, 0x0002 vs 0x0302, Mammoth | 5 hits, 10 damage both times (hits 118-174 frames apart); reaction action 7 for about 106 frames once |
| Same, Penguin | 3 hits, 6 damage both times. With 0x0302: action 9 for about 150 frames after each hit, free for about 30-40 frames in between |
| Run code 1, Triple 7 (piercing) on Mammoth: 0x0001 → 0x4302 | Drops of 2, reaction 3 |
| Run code 3, Bumpity Boom (heavy) on Penguin: 0x5004 → 0x5310 | Drop of 16, reaction 3 |

- Bosses are invulnerable for a while after a hit, so fast weapons don't add up.
- Penguin spends most of the time in his reaction under constant fire. The original game has the same reaction on him
  for four flamethrowers (0x4306...); not measured with those.
- A first try of the run-code test hit with the savestate's own weapons (the randomizer restores the loadout it
  started with); discarded.

**User playtest (2026-12-22, JP, Chill Penguin's stage):** `--attr-seed 99 --seed 355 --interval 15`. Ran smoothly.
The user could not feel the differences between traits, probably because the energy costs aren't familiar and nothing
on screen shows the trait. Trait numbers unchanged for now; judge them again with the overlay cards.

## 2026-12-22 — Fire rate (JP, `begin_stage_loadout_0`)

Shots counted with a log-only breakpoint on the spawner `0x0883C550` over 2 s; energy kept at 32. "Mash" = 15 presses/s.
Writes: `0x089AF118`+weapon (delay), player+0x3D7 `0x08A326F7` (fire mode), `0x08A3267A..7C` (weapon).

| Weapon | Original | Changed |
|---|---|---|
| Cherry Blast, mash | 8.0/s (delay 7) | delay 0: 27.5/s, delay 30: 2.0/s |
| Cherry Blast, hold | 8.5/s (mode 0) | mode 4: one shot only |
| Humerus Crush, hold | one shot only (mode 4) | mode 0: 6.0/s |
| Golden Right, mash | 1.0/s (delay 60) | delay 5: 5.0/s |
| Golden Right, hold | one shot only (mode 3) | mode 0: 1.0/s |
| Distance Needler, mash | 3.0/s (delay 20) | delay 5: 9.9/s |
| Front Runner / Bumpity Boom, mash | 1.5/s / 1.0/s | no delay table found (probably the firing animation) |

- **Bug in the randomizer (Python and CT, all versions):** the fire mode is set only at stage start / respawn, so after a
  roll the arm weapon keeps the mode of the weapon the stage was started with. A vulcan may not fire while held, a missile may.
  Fix: write player+0x3D7 from `0x089AF109` with each arm change. Fixed in the Python version (see "Fire mode fix" below) and in the CT.
- With normal energy, sustained fire is limited by the refill (13.3 WE/s): Cherry Blast's 8 shots/s already use 12.8.

### Shoulder / leg: skipping the recovery animation (same day)

Player bytes +0x25 (action) and +0x26 (step), one press, frames after the press:
- Shoulder (action 0x19): 0 → 2 → 3 (frame 9, recovery) → 1 (frame 39) → idle (01/00) at frame 44. Trident Line (burst) uses
  steps 4, 5 instead and ends at frame 58.
- Leg (0x1A): 0 → 1 (wind-up) → 2 (frame 31, recovery) → 5 (frame 51) → idle at frame 64. Wild Horse Kick (flame): 3, 4, 5, ends at 83.

Writes while mashing, energy kept at 32, only when the step is the recovery step (shoulder 3, leg 2):

| Weapon | Original | Step → finish step (1 / 5) | Action, step → 01, 00 (idle) | same, 50 ms polling |
|---|---|---|---|---|
| Front Runner | 1.6/s | 2.0/s | 6.5/s | 6.0/s |
| Fatboy | – | 1.6/s | 6.0/s | – |
| Necro Burst | – | – | 5.5/s | – |
| Bumpity Boom | 1.2/s | 1.6/s | 2.5/s | 2.0/s |
| Sword Bouquet | – | – | 2.0/s | – |
| Front Runner / Bumpity Boom while jumping | – | 2.0 / 2.4/s | 2.5 / 2.5/s | – |

- No crash, HP and game state normal in all runs. The leg stays slower because the wind-up (about 27 frames) comes before the shot.
- User's observation: the Ride Armor fires almost every weapon rapidly. It spawns shots without Vile's action, so the
  limit is the animation, not the shot.
- Not checked: writing "idle" in the air (does it end the hover?), on walls and ladders, burst weapons (Trident Line, Longshot Gizmo,
  Metal Crescent, Two Headed Slash), flamethrowers (must not be cut: stuck-flame bug), and how it looks.

### Animation speed and burst weapons (same day)

Same method (2 s of mashing, energy kept at 32, writes polled every 50 ms unless noted).

- Code: `0x0883AEA8` (burst step of a 5-shot weapon) reads player+0xDB; when it is not 0 it fires the next shot and adds 1 to +0x70, and after the
  last shot it goes to step 1. So the gap between burst shots is one play of the firing animation.
- +0xDB (u8) = 1 on the frame the animation ends. +0xDF (u8) = animation speed: 1 normal, 2 in Trident / Crescent bursts, 4 in Gizmo
  bursts; the animation time at +0xE8 grows by this much each frame. The game sets it again for every new animation.
- Writing +0x32C has no effect on the burst (it is the weapon energy, not an animation value).

Burst, test 1: write +0xDB = 1 while the burst runs, idle (01 00 at +0x25) after the last shot.
Shots per second, all bursts complete (total = presses x shots per press):

| Weapon | Original | every poll | 50 ms polling |
|---|---|---|---|
| Trident Line | 3.0 | 15.0 | 10.5 |
| Longshot Gizmo | 7.5 | 17.5 | 12.5 |
| Metal Crescent | 3.0-4.5 | 15.0 | 10.5 |

Test 2: only write +0xDF while the action is 0x19 / 0x1A (total shots in the run):

| Weapon | Original | speed 4 | speed 8 | speed 4 + idle | speed 8 + idle |
|---|---|---|---|---|---|
| Trident Line | 6 | 12 | 15 | | |
| Longshot Gizmo | 15 | 15 (is its own speed) | 20 | | |
| Metal Crescent | 9 | 12 | 18 | | |
| Two Headed Slash | 6 | 14 | 14 | | |
| Front Runner | 3 | 7 | 9 | | |
| Bumpity Boom (leg) | 2 | 5 | | 9 | 10 |
| Leg #4 | 2 | 5 | | 8 | 11 |

- Two Headed Slash with idle after its shots (no counter check): 6 → 20 shots.
- The speed byte also shortens the leg wind-up, which skipping the recovery cannot. Without the idle write no step is skipped, the
  animation just plays faster: the safer choice for a trait.
- After every run Vile was back to idle (01 01). Not checked: in the air, walls, ladders, flamethrowers, how it looks, US version.

### Fire mode fix (same day, JP and US)

`Randomizer.sync_arm_mode()` writes player+0x3D7 (`0x08A326F7`, US `0x08A32D77`) from the arm weapon on every poll in play, only when it differs.
The US mode table is at `0x089AF779`, same contents.

Fire button held for 1.5 s, energy drops counted; identical on JP and US:

| Stage started with -> now | Not fixed | Fixed |
|---|---|---|
| vulcan #0 -> missile #7 | 9 | 1 |
| missile #7 -> vulcan #0 | 1 | 13 |
| vulcan #0 -> rocket punch #12 | 2 | 1 |
| rocket punch #12 -> vulcan #1 | 1 | 25 |

Real randomizer, `--interval 1`, 18 rolls while firing: the mode was never wrong for longer than one poll (51 ms), Vile idle afterwards,
JP and US. Respawn was not tested separately (the check runs on every poll, so it should be covered).

### Fire rate of the traits, all weapons (same day)

Real code (`fire_rate.py`, `attr_tables.py`, `Randomizer.sync_arm_mode`), 50 ms polls, from `begin_stage_loadout_0`; energy refilled after each shot.

- Arm, button held: frames between shots = the delay value (Cherry Blast 7 / 5 / 4 / 3 / 2 → 9.0 / 12.4 / 15.4 / 20.4 / 30.6 shots/s). So "x2" is
  x1.7 on Cherry Blast, x1.5 on Zip Zapper, x2 on the others; "x1.5" is x1.3-1.5, Zip Zapper x1.5, and x2 on punches #10, 11, 12, 14
  (their delay is 2, only 1 is faster). Punches with delay 1 gain only when the button is held, not when tapped.
- Shoulder and leg, frames per press (JP):

| Slot | # | Original | x2 | x1.5 |
|---|---|---|---|---|
| shoulder | 0 | 42.2 | 22.2 | 29.8 |
| shoulder | 1 | 60.1 | 32.0 | 42.7 |
| shoulder | 2 | 42.1 | 21.2 | 24.9 |
| shoulder | 3 | 42.0 | 19.9 | 28.0 |
| shoulder | 4 | 48.1 | 27.4 | 37.4 |
| shoulder | 5 | 42.3 | 22.7 | 26.2 |
| shoulder | 6 | 42.3 | 22.2 | 27.2 |
| shoulder | 7 | 42.2 | 21.9 | 28.6 |
| shoulder | 8 | 42.4 | 23.2 | 26.2 |
| shoulder | 9 | 42.1 | 20.9 | 26.4 |
| shoulder | 10 | 60.4 | 31.5 | 40.0 |
| shoulder | 11 | 41.8 | 21.4 | 27.0 |
| shoulder | 12 | 42.4 | 23.9 | 25.8 |
| shoulder | 13 | 42.0 | 22.0 | 26.8 |
| shoulder | 14 | 42.0 | 20.2 | 26.9 |
| leg | 0 | 64.0 | 30.3 | 41.6 |
| leg | 1 | 63.6 | 33.0 | 44.6 |
| leg | 2 | 67.0 | 29.5 | 43.1 |
| leg | 3 | 66.6 | 29.5 | 43.0 |
| leg | 4 | 63.1 | 30.8 | 43.0 |
| leg | 5 | 63.1 | 29.5 | 42.7 |
| leg | 6 | 63.7 | 30.3 | 41.7 |
| leg | 7 | 66.1 | 31.5 | 45.1 |
| leg | 8 | 62.1 | 29.7 | 42.4 |
| leg | 9 | 64 | 30 | 42 |

- US (`mhx_begin_stage_0`): arm #7, #3, shoulder #0, #1, #4, leg #0 the same within 2-3 frames.
- Bursts: spawner counts are whole bursts for Trident Line, Longshot Gizmo and Metal Crescent, on the ground and in the air.
- In the air (shoulder #0, 1, 4, 10, 13, leg #0, 5): same speed-up, Vile lands and goes idle.
- Real randomizer, `--traits --weaknesses --attr-seed 99 --interval 2`, 20 s of moving, jumping and firing all slots, JP and US: tables
  applied, restored byte-exact, Vile idle, no lost connection on US.
- JP run: the overlay file was locked by the test script's read → the write failed and the randomizer reconnected (3 s). Fixed:
  `write_stream` retries, then skips that write.
- Not tested: walls, ladders, dash, respawn with a fast weapon, OBS.

**User playtest of the fire rates (2026-12-22, JP, from the stage select):** run 50186, 15 s rolls, 22 rolls, two deaths (one respawn),
pause, dialogue, one Quick Homesick; 17 Rapid and 13 Light weapons rolled. No errors in the log. User: "seems good".

## 2026-12-22 — Weapon traits in the Cheat Engine table: real CE 7.7 (Lua 5.3), JP and US

A scratch copy of the table with a small command timer was driven from Python; buttons and memory through the debugger.

| Check | JP (`begin_stage_loadout_0`) | US (`mhx_begin_stage_0`) |
|---|---|---|
| Run 48213 written = Python's set | pass | pass |
| Rewritten after a savestate load | 0.64 s | 0.60 s |
| Three untick + tick: random sets, each = Python's | pass | pass |
| Untick: damage table, energy, delays back byte for byte | pass | pass |
| Hold fire: vulcans 13-25 shots in 1.5 s, missile / punch 1 | pass | pass |
| 8 timer rolls: fire mode right | pass | pass |
| Run code row (typed text faked) unticks itself, traits on | pass | pass |
| Overlay stream `attr` = Python's info | not checked | pass |

Frames per press, original / x2 / x1.5 (50 ms CE timer):

| Weapon | JP | US | Python, JP |
|---|---|---|---|
| Front Runner | 42.3 / 23.0 / 26.4 | 42.3 / 23.3 / 26.5 | 42.2 / 22.2 / 29.8 |
| Trident Line | 60.6 / 30.2 / 42.3 | | 60.1 / 32.0 / 42.7 |
| Longshot Gizmo | 47.7 / 30.0 / 37.8 | | 48.1 / 27.4 / 37.4 |
| Bumpity Boom | 63.1 / 30.0 / 42.1 | 66.1 / 30.0 / 42.0 | 64.0 / 30.3 / 41.6 |

- The stream went to %TEMP% when the table was opened with a path with forward slashes: fixed (tested offline).
- Checked by the user the same evening (real CE, hand-check list and overlays): "everything works". Opened with a backslash path, the table wrote the stream to `overlay/` in real CE.

### Cheat Engine 7.1 (2026-12-23, JP, `begin_stage_loadout_0`)

7.1 unpacked from its signed installer (not installed), started without admin rights, the same self-driving table copy as for 7.7.

| Check | Result |
|---|---|
| Table loads and attaches by itself | pass, after 7.1's own notices (newer version available, online sharing setup) |
| Run 48213 written; rewritten after a savestate load | pass, 0.62 s |
| Three random runs = Python's; untick restores the original bytes | pass |
| Fire mode after each arm change, 8 timer rolls | pass |
| Run code row (typed text faked), overlay stream | pass |
| Fire rate x2 / x1.5: Front Runner, Bumpity Boom | x1.99 / x1.63, x2.17 / x1.58 |

- Not tested on 7.1: US version, stage music, Ride Armor, sub-tank refill, L + R. 7.2-7.6 not tested.
- 7.1 asks for admin rights at start; 7.7 doesn't.
- The table now prints a warning below 7.1 and still runs.

## 2026-12-24 — "X stage music never plays" (player report): two causes found, hidden test rig

Report: Hard mode, many deaths, X's theme never heard. Tested without a visible window: PPSSPP copies (own
memory stick and port, volume 0) + real Cheat Engine 7.7 + the real table on a hidden Windows desktop
(own helper script, not in this repo). It never took the front window. Writes: music row, HP = 0 and lives,
all in the copies, from savestates. "Plays" = the music player's buffer is 0x08F00000 and its state is 3.

| Check (JP) | Result |
|---|---|
| Game not in PPSSPP's recent list on disk (first start, moved or renamed ISO) | **FAIL**: "no unpatched ULJM05043 .iso found", Vile theme |
| When PPSSPP writes `[Recent]` to ppsspp.ini | Not within 25 s of play; only when PPSSPP closes |
| ISO in the list, Chinese or Japanese file name | **FAIL**, same message. Lua `io.open` can't open the UTF-8 path; CE's `createFileStream` can. `utf8ToAnsi` works only for names in the system code page |
| Hard save (slot 0003), all 8 Maverick stages: start + 2 deaths each | pass, 24 of 24 |
| Airport stage, 400 s of random deaths, music row only | pass: 25 deaths, 9 game overs, 10 stage entries, no miss |
| The same with the randomizer and traits rows on | pass: 18 deaths, 11 game overs, 12 stage entries, no miss |

After a failed search the table doesn't search again until the row is unticked and ticked (`M.iso_tried`).

**Fix (ct/vile_randomizer.lua, same day):** files that `io.open` can't open are read with `createFileStream` (the .iso and
ppsspp.ini); ticking the row with the game running searches at once and, if nothing is found, opens a "choose your
.iso" window; Documents kept in OneDrive (translated folder name) is searched for ppsspp.ini; the overlay file falls
back to `utf8ToAnsi`. No search next to the table (user's decision).

| Real CE 7.7, hidden, JP | Result |
|---|---|
| PPSSPP, table and game (`洛克人.iso`) in a folder really named `桌面`, game in the recent list | pass: X theme, no window opened, overlay file written |
| Empty recent list: window opens; cancel | Vile theme, row says untick and tick to choose |
| Tick again, choose `桌面/game/洛克人.iso`; tick a third time | pass: X theme; not asked again |
| Choose the US .iso with the JP game | refused, row says so |
| Choose `イレギュラーハンターX.iso` | pass: X theme. Reading one theme this way: 78 ms |

Not tested live: Documents in OneDrive, CE 7.1 with the new code. US: tested 2026-12-25, below.

## 2026-12-25 — Music fix on US with the new code; Vile mode unlock flag found (hidden test copies)

**Music, US, real CE 7.7, committed table (63031f1):** all 8 Maverick stages, start + 2 deaths each: 24 of 24 pass
(5 stages with the ISO from the recent list, 3 with `洛克人US.iso` picked in the "choose your .iso" window). Central Highway keeps
Vile's own theme, as designed. `cc_mhx_musicfix_eagle` can't be used for this check: it has the X theme of an early
experiment inside (0x08B00000).

**Vile mode unlock.** Compared the title menu of the user's system save with a new one. JP `0x08A31D00`, US `0x08A32380`:

| Check | Result |
|---|---|
| Write 1 (or 3) at the title menu | New Game opens PLAYER SELECT (X / VAVA); title art changes and MOVIE appears |
| Write 2 | no PLAYER SELECT, so bit 0 is the unlock |
| Other differing bytes (`0x08A31CFC`, `0x08A31D08`, `0x08A2AD56`, `0x08A31D2C`) | no effect |
| Write 1, New Game, VAVA, Normal (JP and US) | Central Highway starts with Vile; no save file changed up to there |
| Write 1, open and leave OPTION (JP) | the game autosaves the system data (`IHXSYS`) |
| Restart, no write (JP) | byte is 1: **the unlock is now in the system save, permanently** |

Not tested: whether clearing the byte after the Vile game has started keeps it out of the system save, and which
moments besides OPTION autosave. The user decided that a
permanent unlock is fine: table row 8 + tools/unlock_vile.py (below).

## 2026-12-25 — Sub-tanks full in the final fight (tester report); fix + unlock row

Report: used sub-tanks in the X/Zero fight, defeated Zero, and the tanks were full again. Likely cause: the refill row
(and the give-items row) acted whenever the tracker said "not in a stage", which includes cutscenes (state 9). The offline test
reproduces it: state 9 filled the tanks. **Not confirmed in the real fight** (no savestate there; the state between Zero and X is
unknown, and so is whether the tester had the row on).

Fix: both rows act only when state 12 or 0 has been held for 1 s (`at_select`). State 0 is needed: the stage select
right after loading a save has it. The loadout timer still treats cutscenes as out of a stage.

| Check (real CE 7.7, hidden) | Result |
|---|---|
| Playing 1.5 s; state byte held at 9 for 3 s (JP, US) | tanks stay `06 00 00 ff` |
| Real stage select after loading a save (state 0, JP) | `20 20 20 ff` |
| Real game over (JP): 8, then 12 | filled 1.1 s after 12 appears, not before |
| Unlock row ticked before the title, new-player system save (JP, US) | byte 0 → 1; New Game offers Vile; Vile's game starts |

## 2026-12-27 — v0.7-beta1: no sub-tank refill between stages (tester report); fixed

Report (v0.7-beta1, row always ticked): the tanks often weren't refilled, mostly between stages, also in the Sigma stages.

**Cause:** the fix of 2026-12-25 allowed only state 0 and 12. After a **cleared stage** the stage select has state **9**, like a
cutscene, so nothing was refilled there. That fix had only been checked after a game over and after loading a save.
The same bug stopped the give-items row there. v0.6 refilled there (it acted on anything outside a stage).

**Marker for the stage select / equip screen.** RAM 0x08950000-0x08A46000 compared: 15 dumps of stage select / equip screens (after a load, a
cleared stage, a game over in Sigma Palace 1; X and Vile) and 37 others (play, pause, dying, dialogue, title, story cutscene).
Size of music slot 0, `0x089F208C`, = `0x3C270` in all 15 and in none of the 37. US `0x089F270C`: same value at 4 stage
selects / equip screens, other values in 3 stages. Now `at_select` is only this check, in the table and the Python tools.

| Check (hidden, real CE 7.7 unless noted; tanks set to `06 00 00 ff`, row on) | Result |
|---|---|
| JP: Chill Penguin really beaten, stage select (state 9) | `20 20 20 ff` as soon as the menu music is loaded |
| JP: game over in Sigma Palace 1, its stage select (state 12) | `20 20 20 ff` |
| JP: highway boss beaten, Sigma cutscene (state 9, 23 s) | stays `06 00 00 ff` |
| US: stage select after loading a save | `20 20 20 ff` |
| JP, Python tools: in Palace 3 / at the stage select with state 9 | nothing / tanks filled, both items given |
| Offline: ct/test_logic.lua, Python tests | all pass |

Game over in Palace 1, 2 and 3: state 12 at the stage select, which shows the palaces.
**More live checks the same day (hidden, real CE 7.7, bosses really beaten, row on):**

| Check | Result |
|---|---|
| Sigma Palace 1 cleared (Bospider), JP and US | state 9, stage select with the palaces, `20 20 20 ff` once the menu music is loaded |
| Last fight, US (Palace 3 from checkpoint 5; 4 skips the event and no boss comes) | state 3 → 7 (talk) → 3 for the whole fight, also after Zero fell → 9 with the ending film. Tanks not touched by the table |

- So there is **no** state 9 between Zero and X: the cause assumed on 2026-12-25 for "tanks full after Zero" is wrong, and v0.6 should
  not have refilled there either. Still unexplained. Seen: energy picked up at full HP fills the tanks by itself (`06` → `0a` → `0b`).
- Other markers: 181 more bytes separate the stages from the stage select / equip screens, but the small ones also change in
  cutscenes or on the title. `0x08A31CF6` = 2 at the stage select only (30 at the equip screen and in stages). None is better than the music size.
  (Later the same day it was added as a second check, see below.)
- Not tested: clearing Palace 2, the other Mavericks.

**All main tracks (slot 0) in both ISOs, 2026-12-27:** 61 of the 69 packs are LINK archives; 17 different tracks, every one with its own
size, identical in JP and US. `0x3C270` is in **one pack only (56)** and in no other sound slot, so the marker can't be confused with another track.
The 8 packs that are not LINK archives weren't decoded.

### 2026-12-27: second marker for the stage select (user's idea: refill if either one matches)
The equip screen can only be reached through the stage select, so a marker for the stage select alone is enough.

`0x08A31CF6` is not a flag: it is the **length of the last screen fade** in frames (u16). Written by the two fade functions
`0x089213E4` (35 callers) and `0x0892150C` (33 callers), stores at `0x0892146C` and `0x08921568`. All 68 lengths read from the code:
6, 10, 16, 20, 30, 32, 40, 45, 60, 120, and **2 in two calls only** (`0x088275C0`, `0x08827650`), both in the stage select's function
`0x08827328`. The one variable length (`0x088201C0`) is 30 in all three calls. Leaving the stage select sets 30 before the stage loads.

| Check (hidden) | Result |
|---|---|
| Loaded: 30 JP and 6 US savestates outside the stage select | never 2 (30, once 6) |
| Stage select after a load, a cleared stage, a game over (JP, US) | 2 |
| Highway boss + 18 s of its cutscene, Chill Penguin, whole last fight + start of the ending (JP, polled) | 30 (60 once in the Penguin fight), 2 only at the stage select |
| Real CE 7.7, JP and US: stage select with the music size overwritten (`0xC6590`) | tanks filled (fade alone is enough) |
| Same, equip screen: music right / overwritten | filled / not touched |
| Same, in a stage | not touched |
| Real CE 7.7, JP: Chill Penguin really beaten | filled at the stage select |
| ct/test_logic.lua, 31 Python tests | all pass |

Not checked: the callers in the US code (only the values, live). A Palace 1 run without CE (50 s) did not beat the boss, so it shows nothing about the clear.

### 2026-12-27: Cheat Engine 7.1 with the beta2 table; oldest PPSSPP version
**Bug found (since beta1):** on 7.1, X stage music never started; the row stayed on "waiting for a Vile stage". The table looks for
ppsspp.ini in OneDrive's Documents under translated names (`文件`, `文档`, `ドキュメント`), and opens such paths with `createFileStream`.
If the file is missing, 7.7's error is caught by `pcall`; **7.1's is not** ("Unable to open file"), so the search stopped. It needs OneDrive
on the PC, or a missing game with a non-English path in the recent list. **Fix:** look with `getFileList` first (7.1 has no `fileExists`).

| Real CE 7.1, hidden, final code unless noted | Result |
|---|---|
| Refill, five cases of the table above, JP and US (code before this fix) | pass |
| Chill Penguin really beaten, JP (before this fix) | tanks filled at the stage select |
| Unlock row on a new-player system save, JP (before this fix) | pass: New Game offers Vile |
| X stage music JP: PPSSPP, table and game in `桌面`; overlay file | pass |
| "Choose your .iso": cancel, choose `洛克人.iso`, tick again | pass |
| JP: randomizer + traits + music, 1 death, 1 game over, 2 entries | pass |
| US: music in Fortress Tower (stage 6), randomizer, unlock bit | pass |
| 7.7 again: music + overlay in `桌面`, refill JP | pass |

7.1 shows one notice with OK at start, before it loads the table. Not tested on 7.1: Ride Armor, L + R, item gift, HP lock.

**PPSSPP:** the table needs three window messages. From the source of each release: base pointer `0xB118` since v1.14, emulation state
`0xB119` since v1.16, game ID `0xB11A` since **v1.20** (added 2025-10-25; not in v1.19.3), all still in v2.0.2. On older versions the row says
"no game running". v2.0.1 and v1.20 were run.

**PPSSPP v1.20 (official x64 zip), real CE 7.7, hidden, JP and US, from boot with the game's own save:** the table connects; refill at the
stage select after loading and after a game over; randomizer, traits; timer roll after ~30 s; X stage music in Fortress Tower; overlay file;
tanks not touched in the stage: all pass. Not run on 1.20: CE 7.1, the Python tools, Ride Armor, PPSSPP's pause menu.
v1.20's debugger has no savestate or speed commands and its screenshot failed, so the test reads the game's memory to find its way.

### 2026-12-27: one main row with options (after beta2)
User's design: the main row (Ctrl+A) now includes weapon traits + weaknesses; X stage music, refill and unlock (start ticked) and the item
gift (starts unticked) are options under it and act only while it is on; the run code is the second row; "Keep HP full" removed from the table
(`tools/hp_lock.py` stays). Ctrl+A off and on keeps the trait set; an empty run code box gives a new random one.

**CE 7.1 clears every tick when it attaches to a new process and does not call OnDeactivate** (7.7 keeps them). So the script remembers what
is ticked (`want`) and puts it back once per attached process, the main row last.

| Real CE, hidden, writes from savestates | 7.7 JP | 7.7 US | 7.1 JP | 7.1 US |
|---|---|---|---|---|
| Ticks after opening the table and attaching | pass | pass | pass | pass |
| Main row off: tanks, unlock bit, tables untouched | pass | pass | pass | pass |
| Main row on through its hotkey object: refill, unlock, traits, X music in the stage, overlay file | pass | pass | pass | pass |
| Off: original tables + Vile theme back; on again: same set | pass | pass | pass | pass |
| Run code window: code (row off / on), empty, Cancel, nonsense | pass | pass | pass | pass |

Test note: `cc_clear_select` (JP) holds the boosted boss damage of an earlier test; the table rightly reports unknown values there, so the test
wrote the original damage first. Not tested in real CE: restarting PPSSPP with the table open (offline only), the item gift as an option row.
