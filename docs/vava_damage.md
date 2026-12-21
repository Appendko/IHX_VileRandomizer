# VAVA (Vile) mode — boss damage chart and weapon elements

Source: Mega Man Knowledge Base, "Mega Man Maverick Hunter X Damage Data Chart (Vile)"
(values credited there to the Mega Man Homepage, http://www.mmhp.net/GameHints/MHX-Data.html#Damage,
and Twilight Man). Pasted by the user on 2026-12-20; the user accepts the values as they are.

Damage per hit to each boss. `*` = the hit causes a **weakness reaction** (for X in Sigma Palace:
it breaks his Rolling Shield). `-` = no damage. Boss columns use the key of the Maverick
(docs/vava_weapons.md): PEN Chill Penguin, MAN Spark Mandrill, ARM Armored Armadillo,
OCT Launch Octopus, KUW Boomerang Kuwanger, CHA Sting Chameleon, EAG Storm Eagle,
MAM Flame Mammoth. "X" = the intro highway fight, "X (palace)" = the Sigma Palace fight.

## Weapon elements (used by the overlay)

A weapon's **element** is the X-mode weapon of a Maverick it hits for **at least double its usual
damage** (its Power: the most common value on the 8 Mavericks) **or with a weakness reaction**
(`*`), so the audience can read it the way they know X mode. A reaction hit is drawn with a **gold
frame** (the icon's white frame recoloured, `elements/<KEY>_gold.webp`).

| Hit on | Element (X1 weapon icon, overlay/elements/) |
|---|---|
| Chill Penguin | Fire — `MAM` |
| Spark Mandrill | Ice — `PEN` |
| Armored Armadillo | Spark — `MAN` |
| Launch Octopus | Shield — `ARM` |
| Boomerang Kuwanger | Torpedo — `OCT` |
| Sting Chameleon | Boomerang — `KUW` |
| Storm Eagle | Sting — `CHA` |
| Flame Mammoth | Tornado — `EAG` |

**Decided (user, 2026-12-21; replaces the reaction-only rule of 2026-12-20):** element = damage at
least 2 × Power, or a weakness reaction, on one of the 8 Mavericks; gold frame = weakness reaction. The X,
Zero and fortress boss columns are not used. Elements often differ from the bosses that unlock the
weapon (docs/vava_weapons.md): the unlock decides when you get it, not what it is strong against.

Result (generated into overlay/elements.js by tools/make_weapon_data.py; **gold** = reaction):
- Arm: Zip Zapper Shield; Distance Needler Ice; Humerus Crush, Popcorn Demon, Lost Lamb **Torpedo**;
  Banzai Beetle **Torpedo** + Tornado; Serotinal Bullet Ice + **Torpedo**; Go-Getter Right, Spoiled
  Brat, Egoistic Pill, Golden Right Spark; Infinity Gig Ice + Spark.
- Shoulder: Fire Murrain Shield; Cerberus Phantom Shield + **Sting**; Nervous Ghost, Rising
  Specter, Necro Burst Sting; Straight Nightmare Sting + Tornado; Metal Crescent, Two Headed Slash,
  Marooned Tomahawk, Parasite Sword **Boomerang** (Parasite Sword's hit is 6 against a usual 4:
  only the reaction counts); Quick Homesick Ice + **Boomerang**.
- Leg: Splash Hit, Bang Away Bomb Tornado; Deadstar Hug **Shield**; Peace Out Roller **Spark**;
  Stubborn Crawler **Spark** + **Shield**; Wild Horse Kick, Dragon's Wrath, Green-Eyed Lamp,
  Burning Drive **Fire**; Sea Dragon's Rage **Ice**.
- No element: Cherry Blast, Buckshot Dance, Triple 7, Front Runner, Trident Line, Fatboy,
  Longshot Gizmo, Bumpity Boom, Rumbling Bang, Territorial Pow, Sword Bouquet,
  Hot Icicle.

Other notes from the chart: Launch Octopus takes no damage from any flamethrower except
Sea Dragon's Rage.

## Arm

| # | Weapon | X | PEN | MAN | ARM | OCT | KUW | CHA | EAG | MAM | Bospider | Rangda | X (palace) | Zero |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 0 | Cherry Blast | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 |
| 1 | Zip Zapper | 1 | 1 | 1 | 1 | 4 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 |
| 2 | Buckshot Dance | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 |
| 3 | Distance Needler | 4 | 3 | 6 | 3 | 3 | 3 | 3 | 3 | 3 | 6 | 3 | 2* | 2 |
| 4 | Triple 7 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 |
| 5 | Humerus Crush | 2 | 2 | 2 | 2 | 2 | 6* | 2 | 2 | 2 | 2 | 2 | 1 | 1 |
| 6 | Popcorn Demon | 2 | 2 | 2 | 2 | 2 | 6* | 2 | 2 | 2 | 2 | 2 | 1 | 1 |
| 7 | Banzai Beetle | 2 | 2 | 2 | 2 | 2 | 6* | 2 | 2 | 6 | 2 | 2 | 1 | 1 |
| 8 | Lost Lamb | 2 | 2 | 2 | 2 | 2 | 8* | 2 | 2 | 2 | 2 | 2 | 1 | 3 |
| 9 | Serotinal Bullet | 3 | 3 | 6 | 3 | 2 | 6* | 3 | 2 | 2 | 6 | 2 | 1 | 1 |
| 10 | Go-Getter Right | 8 | 3 | 3 | 8 | 3 | 3 | 3 | 3 | 3 | 3 | 3 | 2* | 2 |
| 11 | Spoiled Brat | 2 | 1 | 1 | 3 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 |
| 12 | Egoistic Pill | 8 | 3 | 3 | 8 | 3 | 3 | 3 | 3 | 3 | 3 | 3 | 2* | 2 |
| 13 | Golden Right | 24 | 6 | 6 | 12 | 3 | 6 | 6 | 6 | 6 | 6 | 6 | 3* | 3 |
| 14 | Infinity Gig | 2 | 2 | 6 | 6 | 2 | 2 | 2 | 2 | 2 | 6 | 2 | 1 | 1 |

## Shoulder

| # | Weapon | X | PEN | MAN | ARM | OCT | KUW | CHA | EAG | MAM | Bospider | Rangda | X (palace) | Zero |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 0 | Front Runner | 4 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 1* | 1 |
| 1 | Trident Line | 4 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 1* | 1 |
| 2 | Fatboy | 8 | 3 | 3 | 3 | 3 | 3 | 3 | 3 | 3 | 3 | 3 | 1* | 1 |
| 3 | Fire Murrain | 4 | 2 | 2 | 2 | 6 | 2 | 2 | 2 | 2 | 2 | 2 | 1* | 1 |
| 4 | Longshot Gizmo | 3 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 3 | 2 | 2 | 1 | 1 |
| 5 | Cerberus Phantom | 3 | 1 | 1 | 1 | 3 | 1 | 1 | 6* | 1 | 1 | 6 | 1 | 1 |
| 6 | Nervous Ghost | 8 | 3 | 3 | 3 | 3 | 3 | 3 | 8 | 3 | 3 | 8 | 2* | 1 |
| 7 | Rising Specter | 12 | 3 | 3 | 3 | 3 | 3 | 3 | 8 | 3 | 3 | 8 | 2* | 1 |
| 8 | Straight Nightmare | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 4 | 4 | 1 | 4 | 2 | 1 |
| 9 | Necro Burst | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 4 | 1 | 1 | 4 | 2 | 1 |
| 10 | Metal Crescent | 2 | 2 | 2 | 2 | 2 | 2 | 6* | 2 | 2 | 2 | 2 | 1 | 2 |
| 11 | Quick Homesick | 4 | 2 | 6 | 2 | 2 | 2 | 6* | 2 | 2 | 6 | 2 | 1* | 2 |
| 12 | Parasite Sword | 6 | 4 | 4 | 4 | 4 | 4 | 6* | 4 | 4 | 4 | 4 | 1* | 3 |
| 13 | Two Headed Slash | 3 | 3 | 3 | 3 | 3 | 3 | 6* | 3 | 3 | 3 | 3 | 1 | 3 |
| 14 | Marooned Tomahawk | 1 | 1 | 1 | 1 | 1 | 1 | 6* | 1 | 1 | 1 | 1 | 1 | 2 |

## Leg

| # | Weapon | X | PEN | MAN | ARM | OCT | KUW | CHA | EAG | MAM | Bospider | Rangda | X (palace) | Zero |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 0 | Bumpity Boom | 8 | 4 | 4 | 4 | 4 | 4 | 4 | 4 | 4 | 4 | 4 | 1* | 1 |
| 1 | Rumbling Bang | 1 | 1 | 4 | 4 | 4 | 4 | 4 | 4 | 4 | 4 | 4 | 1 | 1 |
| 2 | Splash Hit | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 6 | 1 | 1 | 1 | 1 |
| 3 | Territorial Pow | 3 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 3 | 2 | 2 | 2 | 1 |
| 4 | Bang Away Bomb | 4 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 6 | 2 | 2 | 1* | 1 |
| 5 | Deadstar Hug | 4 | 2 | 2 | 2 | 6* | 2 | 2 | 2 | 2 | 2 | 2 | 1* | 1 |
| 6 | Peace Out Roller | 4 | 2 | 2 | 6* | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 1* | 1 |
| 7 | Sword Bouquet | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 |
| 8 | Hot Icicle | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 |
| 9 | Stubborn Crawler | 1 | 1 | 1 | 6* | 6* | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 |
| 10 | Wild Horse Kick | 2 | 6* | 1 | 1 | - | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 |
| 11 | Dragon's Wrath | 2 | 6* | 1 | 1 | - | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 |
| 12 | Green-Eyed Lamp | 4 | 8* | 2 | 2 | - | 2 | 2 | 2 | 2 | 2 | 2 | 2* | 2 |
| 13 | Sea Dragon's Rage | 1 | 1 | 6* | 1 | 1 | 1 | 1 | 1 | 1 | 6 | 1 | 1 | 1 |
| 14 | Burning Drive | 12 | 12* | 6 | 6 | - | 6 | 6 | 6 | 3 | 6 | 6 | 2* | 2 |
