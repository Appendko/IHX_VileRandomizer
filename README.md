# IHX Vile Weapon Randomizer

Randomizes Vile's arm / shoulder / leg weapons every 30 seconds of play in
**Rockman X: Irregular Hunter X** (PSP, Japanese release **ULJM05043 v1.02**), running in
**PPSSPP** on Windows. An OBS overlay shows the current weapons and the time to the next roll.

It is the Vile-mode follow-up to the
[Mega Man 11 Weapon Randomizer](https://github.com/Appendko/RM11_WeaponRandomizer) and uses the
same overlay protocol.

Tested with PPSSPP v2.0.1 (64-bit) and Cheat Engine 7.7. Other game regions use different
addresses and are **not supported yet**: the table checks the game ID and refuses to write to
anything else. Support for the US version (*Mega Man Maverick Hunter X*) is planned.

## What it does

- Picks a random weapon for each of the 3 slots from all 15 weapons of that slot, owned or
  not. The loadout cost limit is ignored on purpose.
- Rolls once when you enter a stage, then every 30 s **of play**. The countdown stops while
  paused (in the game or in PPSSPP), while dying or respawning, and during the READY intro,
  dialogue, cutscenes and menus.
- The loadout survives death and respawn.
- Keeps the weapon-energy max at 32. All 3 weapons share one energy pool, and heavy weapons
  (Necro Burst costs about 30) can't fire on a new save otherwise.
- Optional: refill all owned sub-tanks at every stage select (after a game over or a stage clear).
- Optional: give the two items that need **Quick Homesick**, which a random loadout rarely has
  when you get there: the Spark Mandrill life-up and the Boomerang Kuwanger sub-tank. They are
  given at stage select, once each.

## Quick start (Cheat Engine)

1. Download the latest zip from the **Releases** page and unpack it. Keep
   `IHX_VileRandomizer.CT` and the `overlay/` folder together.
2. Install [Cheat Engine](https://www.cheatengine.org/) and start PPSSPP **64-bit**
   (`PPSSPPWindows64.exe`) with the game.
3. Open `IHX_VileRandomizer.CT` in Cheat Engine and allow the table's Lua script when asked.
   It attaches to PPSSPP by itself.
4. Press **Ctrl+A** (or tick `-- press CTRL-A to start --`). The entry shows the countdown and
   the current weapons.
   - *Give items that need Quick Homesick (at stage select)*: recommended, see above.
   - *Refill sub-tanks at stage select*: recommended.
   - *Keep HP full (testing)*: for testing only, not for a real playthrough. Keeps HP at its max
     while playing.
   - The *Monitor* group shows the game values and lets you set a weapon by hand.

Settings are at the top of the table's Lua script (Table → Show Cheat Table Lua Script):
`INTERVAL_S = 30`, `ENERGY_MAX = 32` (0 = don't touch), `ROLL_ON_STAGE_START = true`.
The table finds PSP memory through PPSSPP's own window message, so no pointer scan is needed.

## Overlay (OBS)

Add a **Browser Source** → *Local file*:

| File | Size | Shows |
|---|---|---|
| `overlay/overlay.html` | 1200 × 72 | Countdown bar with the 3 weapons |
| `overlay/cards.html` | 1000 × 260 | Optional: a card with a gameplay picture pops up for each slot that changed, for 5 s |

Next to each weapon icon, small icons show the bosses whose weapons it needs (0–2). That is
how the weapon is unlocked in the normal game: a base weapon plus boss "elements".

URL options (combine with `&`, e.g. `cards.html?lang=zh&hold=6`):

| Option | Effect |
|---|---|
| `?lang=ja`, `?lang=zh` | Japanese / Chinese weapon names (default: browser language, else English) |
| `?lang=type` | Descriptive labels such as "Laser + Wind" (sub-category + boss element) |
| `?needs=0` | Hide the boss element icons |
| `?hold=8` | Cards only: seconds a card stays up (default 5) |
| `?mode=always` | Cards only: keep all three cards visible |

If OBS shows an old version after an update, use the Browser Source's
*Refresh cache of current page*.

## Python version (for development)

The Python tools do the same thing through PPSSPP's remote debugger. They are the reference
version: every change is tested there first, then ported to the table.

1. Python 3.10+ and `pip install websockets`.
2. PPSSPP: Settings → Tools → Developer tools → *Allow remote debugger*. The port is read from
   `memstick/PSP/SYSTEM/ppsspp.ini` (`RemoteISOPort`).

```
python tools/randomizer.py                  # new loadout every 30 s of play
python tools/randomizer.py --interval 45
python tools/randomizer.py --energy-max 0   # don't touch the weapon-energy max
python tools/randomizer.py --no-stage-roll  # keep the equip-screen loadout until the first timer roll
python tools/tank_refill.py                 # refill owned sub-tanks at every stage select
python tools/give_items.py                  # give the Spark Mandrill life-up + Kuwanger sub-tank at stage select
python tools/hp_lock.py                     # testing: keep HP at its max while playing
```

Other tools:
- `tools/build_ct.py` builds `IHX_VileRandomizer.CT` from `ct/vile_randomizer.lua`.
- `lua ct/test_logic.lua` runs the table's logic against a simulated game.
- `tools/make_type_names.py` regenerates `overlay/weapons.type.js` and `overlay/needs.js`
  from `docs/vava_weapons.md`.
- `tools/snapshot.py` and `tools/diff.py` take RAM snapshots and diff them (used to find the addresses).

`overlay/vile_stream.js` uses the same `window.rmState` format as the MM11 overlay, except that
`icon` is an array `[arm, shoulder, leg]`.

## Docs

- [docs/memory_map.md](docs/memory_map.md): every address found (loadout, energy, HP, sub-tanks, game state…)
- [docs/findings.md](docs/findings.md): experiment log, i.e. how each address was confirmed
- [docs/vava_weapons.md](docs/vava_weapons.md): the 45 weapons, costs and unlock rules
- [docs/ppsspp_api.md](docs/ppsspp_api.md): PPSSPP v2.0.1 debugger API and window messages

## Credits and license

Code and docs: [zlib License](LICENSE). The images keep their own license:

- Weapon icons, gameplay pictures and boss weapon icons: the
  [Mega Man Knowledge Base](https://megaman.fandom.com/) (CC BY-SA). See
  [overlay/CREDITS.md](overlay/CREDITS.md) for every source file.
- Weapon names, costs and unlock rules: ainamk's wiki and the Mega Man Knowledge Base.
- *Rockman X: Irregular Hunter X* / *Mega Man Maverick Hunter X* © CAPCOM. This is an unofficial
  fan project, not affiliated with CAPCOM. No game files are included: you need your own copy.
