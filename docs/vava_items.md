# VAVA (Vile) mode — life-ups and sub-tanks: locations and requirements

Design data for "give the player items the randomizer may make unreachable".
Sources (read 2026-12-20; not checked in game yet):
- **mmhp.net "Game Hints: Mega Man Maverick Hunter X"** (updated 2010-10-13), sections
  "Heart Tanks (Vile Mode)" and "Sub-Tanks (Vile Mode)": https://mmhp.net/GameHints/MHX.html
- **Critical Hits, "Mega Man Maverick Hunter X – Todos os Sub-Tanks do Vile"** (2025-05-15, Portuguese):
  https://criticalhits.com.br/dicas/mega-man-maverick-hunter-x-todos-os-sub-tanks-do-vile/
  — agrees with mmhp on all four sub-tanks.
- The Fandom pages (List of Heart Tank locations, Sub Tank) could not be fetched (HTTP 402).

Memory (confirmed by picking items up, 2026-12-20):
- Life-ups = bits of `0x08A271B4`: Chameleon = bit 1 (`0x02`), Octopus = bit 3 (`0x08`),
  Kuwanger = bit 5 (`0x20`), **Spark Mandrill = bit 7 (`0x80`)**. Others not mapped.
- Sub-tanks = bits of `0x08A271B5` + the 4 tank slots `0x08A271AC..AF` (filled in pickup order):
  Octopus = bit 2 (`0x04`), **Kuwanger = bit 3 (`0x08`)**.
- Kuwanger's elevator-top spike platform (the savestate) holds the Kuwanger *life-up*.

## Needs a randomized weapon (the problem)

| Item | Stage | Requirement (source wording) | Weapon |
|---|---|---|---|
| Life-up | Spark Mandrill | "Grab it with the Quick Homesick. You can also make the jump with the Ride Armor, but it's easier to use the cutter." | Shoulder #11 Quick Homesick (Ride Armor alternative — is one available there?) |
| Sub-tank | Boomerang Kuwanger | "Use the Quick Homesick to grab it." (both sources) | Shoulder #11 Quick Homesick |

## Helped by a weapon (hover-jump), not strictly required per the source

"Hover-jump": jump, then keep firing. The guide's general tips: "With some weapons Vile can hover in
midair essentially indefinitely as long as he doesn't run out of weapon energy" — "This works best for
his shoulder weapons, but you can also accomplish this with certain leg weapons and other armaments."
Front Runner is recommended only because it rarely runs out of energy. So with random loadouts
these items are usually still reachable (which weapons hover is not listed).

| Item | Stage | Source wording |
|---|---|---|
| Life-up | Flame Mammoth | "It's where the Sub-Tank is in X Mode." "If you have troubles making the jump normally, try a hover-jump." |
| Life-up | Armored Armadillo | "It's where the fireball capsule can be found in X Mode." "Use the hover-jump liberally." |
| Life-up | Boomerang Kuwanger | On a spike platform at the top of the elevator: "jumping from another spike platform down below, before the elevator destroys it. Or use the hover-jump technique off the wall." |

## Needs the Ride Armor (not randomized — fine)

| Item | Stage | Source wording |
|---|---|---|
| Life-up | Chill Penguin | In the first building on the ground: "smash the building open with the armor's fist attack." |
| Sub-tank | Sting Chameleon | Gap in the ceiling of the cavern with enemy Ride Armors: take the Ride Armor "to the opening in the ceiling, and use it to jump up into the passage." |
| Sub-tank | Storm Eagle | "use the Ride Armor to punch at the blocks." ("This one's a pain in the neck"; dying means restarting the stage.) |

## No requirement stated

| Item | Stage | Source wording |
|---|---|---|
| Life-up | Storm Eagle | "on top of the building with the Ride Armor in it." |
| Life-up | Launch Octopus | "Same as X Mode." |
| Life-up | Sting Chameleon | High platform with a logger robot near the start: "wait for the logger to whack the piece you're standing on." |
| Sub-tank | Launch Octopus | Ride the water whirl up to the missile ship (don't destroy it), cross it, take the floating platform right. |

## Other notes from the same page

- "Vile's Ride Armors have time limits." The timer shares the weapon energy meter, and "any weapon
  energy you pick up increases the time". So the randomizer's energy-max-32 setting may also affect
  Ride Armor time (not checked).
- Weapons from a Maverick depend on the order you defeat them ("a bare minimum of weapons that they
  will definitely give you upon their defeat"). Not relevant here: the randomizer ignores ownership.
