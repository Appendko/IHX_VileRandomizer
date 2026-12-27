# IHX Vile Weapon Randomizer

<img src="media/logo.webp" alt="Irregular Hunter V Randomizer logo by MuSyou" width="800">

Randomizes Vile's arm / shoulder / leg weapons every 30 seconds of play in
**Rockman X: Irregular Hunter X** (PSP, Japanese release **ULJM05043 v1.02**) and
**Mega Man Maverick Hunter X** (US release **ULUS10068 v1.01**), running in **PPSSPP** on Windows. An OBS overlay shows the current weapons and the time to the next roll.

It is the Vile-mode follow-up to the
[Mega Man 11 Weapon Randomizer](https://github.com/Appendko/RM11_WeaponRandomizer) and uses the
same overlay protocol.

Tested with PPSSPP v2.0.1 and v1.20 (64-bit) and Cheat Engine 7.7 (recommended) and 7.1. The table needs **PPSSPP 1.20 or newer**
(older versions can't tell it which game is running). The table and the tools detect which
of the two versions is running. Other releases (e.g. European) use different addresses and are
**not supported**: the table checks the game ID and refuses to write to anything else.

## What it does

- Picks a random weapon for each of the 3 slots from all 15 weapons of that slot, owned or
  not. The loadout cost limit is ignored on purpose.
- Rolls once when you enter a stage, then every 30 s **of play**. The countdown stops while
  paused (in the game or in PPSSPP), while dying or respawning, and during the READY intro,
  dialogue, cutscenes and menus.
- The loadout survives death and respawn.
- Every roll gives each slot a different weapon than it had.
- If the timer runs out while Vile is firing his leg weapon, the roll waits until he stops
  (changing the leg weapon mid-flame left him stuck flaming).
- Keeps the weapon-energy max at 32. All 3 weapons share one energy pool, and heavy weapons
  (Necro Burst costs about 30) can't fire on a new save otherwise.
- **L + R: Quick Homesick on demand.** Two items can only be grabbed with the boomerang
  *Quick Homesick* (shoulder #11): the Spark Mandrill life-up and the Boomerang Kuwanger
  sub-tank. Press L and R together during play, and the shoulder weapon becomes Quick Homesick
  for 10 s of play. The roll countdown waits meanwhile; then the rolled shoulder weapon comes
  back and the countdown goes on. L and R have no action in the game's default key config.
- **Ride Armor:** its vulcan fires the rolled arm weapon (at the vulcan's rate, no energy cost)
  instead of its usual Triple 7. Turn the table on before you first ride an armor in this
  PPSSPP session: if the armor has already fired, PPSSPP keeps the vulcan it has already
  translated (its JIT), and the armor keeps firing Triple 7. Fix: with the table on, use PPSSPP's
  *Emulation → Reset* (Ctrl+B) and reload your save or savestate.
- **Weapon traits + boss weaknesses**: every weapon gets a random trait and the 8 Mavericks get
  new weaknesses ([below](#weapon-traits--boss-weaknesses)).
- Option (on by default): refill all owned sub-tanks at every stage select (after a game over or a stage clear).
- Option (on by default): unlock Vile mode in *New Game* without clearing X's story first. **The game saves this.**
- Option (off by default): give those two Quick Homesick items at stage select, once each, if you'd rather
  not fetch them.
- Option (on by default), **experimental: X's stage music in Vile's stages.** In Vile mode every Maverick stage plays the
  same Vile theme. With this option each stage plays its own X-mode theme instead, without
  patching your ISO: the table reads the theme from your own `.iso` file and points the game's
  music slot at that copy while the stage loads. Nothing from the game is included in this
  download. Details: [docs/music_fix_explained.md](docs/music_fix_explained.md).
  - Works for all 8 Maverick stages, including Flame Mammoth's stage with frozen lava (after
    Chill Penguin is beaten). Central Highway keeps Vile's own theme; the Sigma stages already
    play the same music in both modes.
  - Needs an **unpatched** ISO of the same release: an ISO already patched with a Vile music
    fix is recognized and refused.
  - The copy goes into 1 MB of PSP RAM (0x08F00000) that the game leaves unused. The table only
    writes there if the area is empty (or holds its own copy), checks the copy all the time
    while it plays, and gives the game its Vile theme back if anything changes it.

## Quick start (Cheat Engine)

1. Download the latest zip from the **Releases** page and unpack it. Keep
   `IHX_VileRandomizer.CT` and the `overlay/` folder together.
2. Install [Cheat Engine](https://www.cheatengine.org/) (7.7 recommended; versions older than 7.1 are untested)
   and start PPSSPP **64-bit**
   (`PPSSPPWindows64.exe`) with the game.
3. Open `IHX_VileRandomizer.CT` in Cheat Engine and allow the table's Lua script when asked.
   It attaches to PPSSPP by itself.
4. Press **Ctrl+A** (or tick `-- press CTRL-A to start --`). This one row starts the loadout rolls, the weapon traits and
   the boss weaknesses. It shows the countdown and the current weapons. Press Ctrl+A again to stop: the original values come back.
   - The options under it only work while the main row is on. Tick or untick them at any time:
     - *X stage music in Vile stages* (starts ticked), experimental: not yet tested through a whole playthrough; if
       anything goes wrong you hear the Vile theme. Start the table with the game running: it finds your ISO through
       PPSSPP's list of recent games, or asks you to choose it (PPSSPP saves that list only when it closes, so a game opened
       for the first time isn't in it). If you cancel, everything else still works; untick and tick the option to be asked again.
       The entry then shows `ON (<your iso>)`. It must be an `.iso`, not `.cso` or `.chd`. Turned on mid-stage, it takes effect
       at the next respawn or stage; turned off, the Vile theme comes back the same way.
     - *Refill sub-tanks at stage select* (starts ticked).
     - *Unlock Vile mode in New Game* (starts ticked): if *New Game* doesn't offer Vile yet, press Ctrl+A at the title
       screen, then choose *New Game*. The game saves the unlock with its system data, so it stays even without the table.
       It also unlocks the *Movie* menu and changes the title picture. Untick it before you press Ctrl+A if you don't want that.
     - *Give items that need Quick Homesick (at stage select)* (starts unticked): L + R lets you fetch them yourself.
   - *New set / enter a run code*: asks for a run code. Leave it empty for a new random set of traits and weaknesses (see below).
   - The *Monitor* group shows the game values and lets you set a weapon by hand.

Settings are at the top of the table's Lua script (Table → Show Cheat Table Lua Script):
`INTERVAL_S = 30`, `ENERGY_MAX = 32` (0 = don't touch), `ROLL_ON_STAGE_START = true`,
`HOMESICK_S = 10` (seconds of Quick Homesick per L + R; 0 = off), `ARMOR_VULCAN = true`
(false = the Ride Armor keeps Triple 7), `MUSIC_ISO = ""` (path of your game's `.iso` for the
music option; empty = find it in PPSSPP's recent games, or ask).
The table finds PSP memory through PPSSPP's own window message, so no pointer scan is needed.

## Weapon traits + boss weaknesses

While the randomizer runs, each of the 45 weapons has one trait:

| Trait | Chance | Damage | Energy per shot | Fire rate |
|---|---|---|---|---|
| Standard | 24% | ×1 | ×1 | normal |
| Heavy | 18% | ×2 | ×2 | normal |
| Light | 16% | ×½ | ×¼ | ×2 |
| Rapid | 16% | ×1 | ×1 | ×2 |
| Wasted | 14% | ×½ | ×1.5 | normal |
| Giant's | 4% | ×3 | ×3 | normal |
| Fairy's | 4% | ×1 | ×⅛ | ×2 |
| Legendary | 4% | ×2 | ×½ | ×1.5 |

The 8 Mavericks also get new weaknesses: as many weapons as in the original game, but other ones.
The overlay shows the traits, and the element icons show the new weaknesses.

- **Want a new set? Tick *New set / enter a run code* and leave the box empty.** The set stays the same through deaths, stages,
  savestates, loadout rolls, and Ctrl+A off and on. Opening the table again also gives a new set.
- **Sharing a set:** that row shows the run code (e.g. *run 48213*). A friend ticks it and types the code;
  the Japanese and US versions give the same set. Both need the same version of this table.
- Arm weapons that fire faster also fire while you hold the button.
- Fire rates are approximate; the real factor differs a little per weapon.
- The flamethrowers and Triple 7 never fire faster and can't be Rapid. On them, and on weapons that
  do 1 damage, Light only halves the energy cost.
- A weapon doesn't get Heavy, Giant's or Wasted if one press would then cost more than the full 32 energy.
- **Press Ctrl+A to stop before you close Cheat Engine**: that puts the original values back. If you forget, they stay changed
  until you reset the game (Ctrl+B in PPSSPP) or close PPSSPP.

## Overlay (OBS)

Add a **Browser Source** → *Local file*:

| File | Size | Shows |
|---|---|---|
| `overlay/overlay.html` | 1200 × 72 | Countdown bar with the 3 weapons; turns green and counts the 10 s down during L + R Quick Homesick. A label above each name shows the trait and a faster fire rate |
| `overlay/cards.html` | 340 × 330 | Optional: on every roll, the three new weapons are dealt as cards (gameplay picture, icon, name, Power / WE blocks), one per second, each covering most of the last; the stack stays 2 s, then fades. L + R deals one Quick Homesick card, and the rolled shoulder card when it comes back |

<img src="media/cards_deal_en.webp" alt="cards.html dealing a new loadout" width="340">

`cards.html` dealing a roll (also in [Japanese](media/cards_deal_ja.webp) and
[Chinese](media/cards_deal_zh.webp)).

Next to each weapon icon, 0–2 small X1 weapon icons show the weapon's **element**: the X-mode
weakness it hits. A weapon gets an element for each Maverick it hits for at least double its usual
damage or with a weakness reaction; e.g. Missiles show the Homing Torpedo icon because they hit
Boomerang Kuwanger hard, like Homing Torpedo does in X mode. A **gold frame** means a weakness reaction
(source: the MMKB damage chart, [docs/vava_damage.md](docs/vava_damage.md)).

Each card is coloured by its slot, after the PSP button that fires it: □ arm pink,
△ shoulder green, ○ leg red. Two rows of blocks show the weapon's **Power** (its usual damage
per hit on the 8 Mavericks, 1 block each, up to 6) and **WE** (the weapon energy one press
uses, measured in the game: 1 block per 4 WE, rounded up; 8 blocks = the full bar of 32).

URL options (combine with `&`, e.g. `cards.html?lang=zh&hold=3`):

| Option | Effect |
|---|---|
| `?lang=ja`, `?lang=zh` | Japanese / Chinese weapon names (default: browser language, else English) |
| `?elements=0` | Hide the element icons (`?needs=0` also works) |
| `?stats=0` | Cards only: hide the Power / WE blocks |
| `?gap=24` | Cards only: pixels between the left edges of two cards (default 24; from 200 on every card stays readable, 250 = side by side). Browser source width = 300 + 2 × gap |
| `?trait=frame` | Cards only, with weapon traits on: trait name beside the slot name and a frame in the trait's colour (default: a tab on the picture) |
| `?deal=1` | Cards only: seconds between cards (default 1) |
| `?hold=2` | Cards only: seconds the full stack stays after the last card (default 2) |
| `?mode=always` | Cards only: keep the stack visible until the next roll |

If OBS shows an old version after an update, use the Browser Source's
*Refresh cache of current page*.

## Python version (for development)

The Python tools do the same thing through PPSSPP's remote debugger. They are the reference
version: every change is tested there first, then ported to the table.

Both change the Ride Armor's weapon with the same patch: three instructions of the vulcan code
are changed once so that it reads its shot type from a data word, and each roll only rewrites
that word. (PPSSPP's JIT doesn't notice code that Cheat Engine changes after the code has run,
but it always sees data.) Through the debugger the patch works at any time; in the table it
must go in before the armor first fires in that PPSSPP session.

1. Python 3.10+ and `pip install websockets`.
2. PPSSPP: Settings → Tools → Developer tools → *Allow remote debugger*. The port is read from
   `memstick/PSP/SYSTEM/ppsspp.ini` (`RemoteISOPort`).

```
python tools/randomizer.py                  # new loadout every 30 s of play
python tools/randomizer.py --interval 45
python tools/randomizer.py --energy-max 0   # don't touch the weapon-energy max
python tools/randomizer.py --no-stage-roll  # keep the equip-screen loadout until the first timer roll
python tools/randomizer.py --homesick 0     # turn L + R Quick Homesick off (default 10 s)
python tools/randomizer.py --keep-armor-vulcan  # the Ride Armor keeps its own Triple 7
python tools/randomizer.py --traits --weaknesses  # weapon traits + boss weaknesses, new random set
python tools/randomizer.py --traits --weaknesses --attr-seed 48213  # the set of run code 48213
python tools/tank_refill.py                 # refill owned sub-tanks at every stage select
python tools/give_items.py                  # give the Spark Mandrill life-up + Kuwanger sub-tank at stage select
python tools/unlock_vile.py                 # unlock Vile mode in New Game (run it at the title screen)
python tools/music_fix.py                   # X stage music in Vile stages (ISO: the one PPSSPP has open)
python tools/music_fix.py --iso "D:\path\game.iso"
python tools/hp_lock.py                     # testing: keep HP at its max while playing
```

Other tools:
- `tools/build_ct.py` builds `IHX_VileRandomizer.CT` from `ct/vile_randomizer.lua` and
  `ct/attributes.lua` (weapon traits; `python -m unittest discover tests` compares it with the Python version).
- `lua ct/test_logic.lua` runs the table's logic against a simulated game.
- `tools/make_pic_crops.py` regenerates `overlay/crops.js` (where each card picture is cropped,
  so all of Vile stays in view; the 3:2 screenshots are shown whole).
- `tools/make_weapon_data.py` regenerates `overlay/elements.js` and `overlay/stats.js` from
  `docs/vava_damage.md` (elements, base damage) and `docs/vava_weapons.md` (measured WE per press).
- `python tools/music_fix.py --guard` also logs any read, write or allocation of the music
  copy's RAM area by the game to `music_guard.log` (a check that the area really is unused).
- `tools/iso_pack.py` lists the game's sound packs in an ISO (used by the music option).
- `tools/snapshot.py` and `tools/diff.py` take RAM snapshots and diff them (used to find the addresses).

`overlay/vile_stream.js` uses the same `window.rmState` format as the MM11 overlay, except that
`icon` is an array `[arm, shoulder, leg]`.

## Docs

- [docs/memory_map.md](docs/memory_map.md): every address found (loadout, energy, HP, sub-tanks, game state…)
- [docs/findings.md](docs/findings.md): experiment log, i.e. how each address was confirmed
- [docs/vava_weapons.md](docs/vava_weapons.md): the 45 weapons, costs and unlock rules
- [docs/vava_damage.md](docs/vava_damage.md): boss damage chart and each weapon's element
- [docs/music_fix_explained.md](docs/music_fix_explained.md): how the stage-music option works, in plain words
- [docs/ppsspp_api.md](docs/ppsspp_api.md): PPSSPP v2.0.1 debugger API and window messages

## Credits and license

Code and docs: [zlib License](LICENSE). The images keep their own license:

- Weapon icons and boss weapon icons: the
  [Mega Man Knowledge Base](https://megaman.fandom.com/) (CC BY-SA). See
  [overlay/CREDITS.md](overlay/CREDITS.md) for every source file.
- Gameplay pictures on the cards: our own screenshots of the game (footage © CAPCOM).
- Logo ([media/logo.webp](media/logo.webp)): made by **MuSyou**. Thank you!
- Weapon names, costs and unlock rules: ainamk's wiki and the Mega Man Knowledge Base.
- The stage-music option was inspired by FrankyBuster's *Vile Music Fix* ISO patch for the US
  release (romhacking.net) and fsworld009's port of it to the Japanese release. Thanks to both!
- *Rockman X: Irregular Hunter X* / *Mega Man Maverick Hunter X* © CAPCOM. This is an unofficial
  fan project, not affiliated with CAPCOM. No game files are included: you need your own copy.
