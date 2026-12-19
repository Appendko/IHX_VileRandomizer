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
