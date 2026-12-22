# VAVA (Vile) mode — weapon reference

Sources (wikitext pasted by the user on 2026-12-19):
- ainamk's wiki (JA/ZH names, costs, unlocks):
  https://ainamk.fandom.com/wiki/VAVA%E3%83%A2%E3%83%BC%E3%83%89
- Mega Man Knowledge Base (official MHX English names and descriptions):
  https://megaman.fandom.com/wiki/Vile%27s_weaponry
Where the two disagree, see "Discrepancies" below; the game is the referee. This is **game-design data, not memory data**:
nothing here has been checked against RAM yet. Internal IDs are a hypothesis (see end).

## Rules (from the wiki)

- 3 equip slots: **arm 腕部**, **shoulder 肩部**, **leg 腳部**.
  Each slot has 3 sub-categories × 5 weapons = 15 weapons per slot, 45 in total.
- Each slot's first sub-category is unlocked from the start (Vulcan / Cannon / Napalm),
  and its first weapon is the starting equipment. Every other sub-category is unlocked
  by beating one specific boss. Some weapons also need a **second** boss
  (column "2nd boss").
- **Loadout cost limit:** the energy costs of the 3 equipped weapons, added together,
  must be ≤ the current weapon-energy max. That max is 8 at the start, +3 per boss
  (8 bosses), up to 32. Per the EN wiki, **completing Vile Mode removes this limit**,
  so a "Vile Mode cleared" flag may exist that turns the check off.
  **User decision (2026-12-19): the randomizer ignores this limit on purpose.**
- Weapon energy regenerates quickly on its own.
- The loadout is chosen at stage entry and **cannot be changed mid-stage**.
- 2 passive extras, auto-equipped once obtained, no energy cost:
  Frozen Castle フローズンキャッスル 冰凍堅城 (half damage; from Chill Penguin) and
  Speed Devil スピードデビル 高速惡魔 (faster movement; from Storm Eagle).
- Weakness: see docs/vava_damage.md (MMKB damage chart). The bosses that unlock a weapon often
  do **not** match the bosses it is strong against; the overlay's element icons follow the chart.
- Vile mode ends at Sigma Palace stage 3 (boss: Ride Armor + Zero). The intro
  highway boss is X.

## Bosses

| Key | EN | JA | ZH |
|-----|----|----|----|
| OCT | Launch Octopus | ランチャー・オクトパルド | 魚雷章魚 |
| PEN | Chill Penguin | アイシー・ペンギーゴ | 冰凍企鵝 |
| MAM | Flame Mammoth | バーニン・ナウマンダー | 燃燒猛獁 |
| KUW | Boomerang Kuwanger (MHX name; X1: Boomer Kuwanger) | ブーメル・クワンガー | 回力鏢鍬型蟲 |
| CHA | Sting Chameleon | スティング・カメリーオ | 針刺變色龍 |
| MAN | Spark Mandrill | スパーク・マンドリラー | 火花山魈 |
| EAG | Storm Eagle | ストーム・イーグリード | 暴風鐵鷹 |
| ARM | Armored Armadillo | アーマー・アルマージ | 裝甲犰狳 |

(JA boss names are the standard X1 names, not from either wiki page.)

## Weapons

`#` = position within the slot in wiki order (0–14); both wikis use the same order.
EN = official MHX names (Mega Man Knowledge Base). EN sub-categories: Vulcans,
Missiles, Rocket Punches / Cannons, Lasers, Cutters / Napalms, Balls, Flamethrowers.
"1st boss" unlocks the sub-category; "—" = available from the start.

### Arm 腕部

| # | Sub | EN | JA | ZH | Cost | 1st boss | 2nd boss |
|---|-----|----------------|----|----|------|----------|----------|
| 0 | Vulcan 火神槍 | Cherry Blast | チェリーブラスト | 櫻紅爆碎 | 2 | — (start) | |
| 1 | Vulcan | Zip Zapper | ジップザッパー | 拉鋸彈 | 8 | ARM | |
| 2 | Vulcan | Buckshot Dance | バックショットダンス | 重裝彈舞 | 12 | CHA | |
| 3 | Vulcan | Distance Needler | ディスタンスニードラー | 遠距針槍 | 6 | PEN | |
| 4 | Vulcan | Triple 7 | トリプルセブン | 三重幸運 | 16 | MAM | |
| 5 | Missile 飛彈 (Missiles) | Humerus Crush | ヒューメラスクラッシュ | 肱骨碎擊 | 4 | OCT | |
| 6 | Missile | Popcorn Demon | ポップコーンデーモン | 爆米花惡魔 | 6 | OCT | CHA |
| 7 | Missile | Banzai Beetle | バンザイビートル | 萬歲甲蟲 | 6 | OCT | EAG |
| 8 | Missile | Lost Lamb | ロストラム | 迷失羔羊 | 6 | OCT | KUW |
| 9 | Missile | Serotinal Bullet | セロティナルバレット | 慢熟子彈 | 4 | OCT | PEN |
| 10 | Rocket Punch 火箭拳 (Rocket Punches) | Go-Getter Right | ゴーゲッターライト | 野心右拳 | 6 | MAN | |
| 11 | Rocket Punch | Spoiled Brat | スポイルドブラット | 寵壞小鬼 | 6 | MAN | OCT |
| 12 | Rocket Punch | Egoistic Pill | エゴイスティックピル | 利己彈丸 | 12 | MAN | ARM |
| 13 | Rocket Punch | Golden Right | ゴールデンライト | 黃金右拳 | 20 | MAN | MAM |
| 14 | Rocket Punch | Infinity Gig | インフィニティーギグ | 無限迴舞 | 16 | MAN | PEN |

### Shoulder 肩部 (aim with the d-pad)

| # | Sub | EN | JA | ZH | Cost | 1st boss | 2nd boss |
|---|-----|----------------|----|----|------|----------|----------|
| 0 | Cannon 加農炮 | Front Runner | フロントランナー | 前行者 | 2 | — (start) | |
| 1 | Cannon | Trident Line | トライデントライン | 三叉戟射線 | 6 | CHA | |
| 2 | Cannon | Fatboy | ファットボーイ | 肥胖男孩 | 10 | KUW | |
| 3 | Cannon | Fire Murrain | ファイヤーマーレイン | 火焰瘟疫 | 8 | MAM | |
| 4 | Cannon | Longshot Gizmo | ロングショットギズモ | 長射小彈 | 14 | EAG | |
| 5 | Laser 雷射 | Cerberus Phantom | ケルベロスファントム | 三頭犬魅影 | 6 | CHA | |
| 6 | Laser | Nervous Ghost | ナーバスゴースト | 不安鬼魂 | 8 | CHA | MAN |
| 7 | Laser | Rising Specter | ライジングスペクター | 上升亡靈 | 18 | CHA | MAM |
| 8 | Laser | Straight Nightmare | ストレートナイトメア | 直行夢魘 | 14 | CHA | EAG |
| 9 | Laser | Necro Burst | ネクロバースト | 死靈爆裂 | 28 | CHA | OCT |
| 10 | Cutter 飛剪 (Cutters) | Metal Crescent | メタルクレセント | 金屬新月 | 4 | KUW | |
| 11 | Cutter | Quick Homesick | クイックホームシック | 快速思鄉 | 4 | KUW | MAN |
| 12 | Cutter | Parasite Sword | パラサイトソード | 寄生劍 | 6 | KUW | PEN |
| 13 | Cutter | Two Headed Slash | トゥーヘッドスラッシュ | 雙頭切削 | 6 | KUW | OCT |
| 14 | Cutter | Marooned Tomahawk | マルーンドトマホーク | 放逐戰斧 | 12 | KUW | ARM |

### Leg 腳部

| # | Sub | EN | JA | ZH | Cost | 1st boss | 2nd boss |
|---|-----|----------------|----|----|------|----------|----------|
| 0 | Napalm 燒夷彈 | Bumpity Boom | バンピティブーム | 猛爆炸裂 | 2 | — (start) | |
| 1 | Napalm | Rumbling Bang | ランブリングバン | 轟響重擊 | 12 | MAN | |
| 2 | Napalm | Splash Hit | スプラッシュヒット | 飛濺擊打 | 8 | OCT | |
| 3 | Napalm | Territorial Pow | テリトリアルパウ | 領域爆響 | 4 | ARM | |
| 4 | Napalm | Bang Away Bomb | バンナウェイボム | 遠爆炸彈 | 10 | EAG | |
| 5 | Ball 能源彈 (Balls) | Deadstar Hug | デットスターハグ | 死星抱擁 | 4 | ARM | |
| 6 | Ball | Peace Out Roller | ピースアウトローラー | 別離滾輪 | 6 | ARM | MAN |
| 7 | Ball | Sword Bouquet | ソードブーケット | 劍花束 | 16 | ARM | MAM |
| 8 | Ball | Hot Icicle | ホットアイシクル | 熾熱冰柱 | 10 | ARM | CHA |
| 9 | Ball | Stubborn Crawler | スタボーンクロウラー | 頑固爬手 | 12 | ARM | KUW |
| 10 | Flamethrower 火槍 (Flamethrowers) | Wild Horse Kick | ワイルドホースキック | 野馬踢擊 | 6 | MAM | |
| 11 | Flamethrower | Dragon's Wrath | ドラゴンズワース | 龍之怒 | 8 | MAM | EAG |
| 12 | Flamethrower | Green-Eyed Lamp | グリーンアイドランプ | 綠眼焰燈 | 10 | MAM | CHA |
| 13 | Flamethrower | Sea Dragon's Rage | シードラゴンズレイジ | 海龍肆虐 | 12 | MAM | PEN |
| 14 | Flamethrower | Burning Drive | バーニングドライブ | 燃燒驅動 | 16 | MAM | KUW |

Check: ainamk's per-boss "共同入手" (joint unlock) table matches every 2nd-boss
entry above. The EN wiki's "Boss" column is the boss that grants the weapon (the
2nd boss where there is one), which agrees in all 45 rows.

## Measured: weapon energy (WE) per shot (2026-12-20)

Measured in the game (PPSSPP, savestate `mid_stage`, WE max 32): energy `0x08A3264C` read
several times per frame from full energy, one press per weapon (0.15 s) and one 1 s hold,
everything twice with identical results.

- **Regen: 0.2222 WE per frame** at max 32 = `(max/3 + 16) / 120` per frame (13.3 WE/s;
  0.156/frame at max 8). It runs every frame, also while firing. Each frame the refill comes
  first (capped at the max), then the shot is subtracted.
- A weapon **does not fire** when the energy is below its WE per shot (Necro Burst from 20: nothing).
- The WE per shot is **not** the equip-screen cost: it is its own value per weapon.
- (Corrected 2026-12-22: vulcans do fire while held, if the stage was started with a vulcan;
  memory_map.md §5c, `0x089AF109`.) Holding the button does not fire again (every weapon: one shot or burst per press), except
  the flamethrowers, whose flame drains every frame while it burns.

"WE / press" = everything one press uses. Equip-screen cost (ainamk) for comparison.

| Slot | # | Weapon | Cost | WE / press | How |
|---|---|---|---|---|---|
| Arm | 0 | Cherry Blast | 2 | 1.6 | |
| Arm | 1 | Zip Zapper | 8 | 2 | |
| Arm | 2 | Buckshot Dance | 12 | 2 | |
| Arm | 3 | Distance Needler | 6 | 4.8 | |
| Arm | 4 | Triple 7 | 16 | 2 | |
| Arm | 5 | Humerus Crush | 4 | 3.2 | |
| Arm | 6 | Popcorn Demon | 6 | 4.8 | |
| Arm | 7 | Banzai Beetle | 6 | 4.8 | |
| Arm | 8 | Lost Lamb | 6 | 6 | |
| Arm | 9 | Serotinal Bullet | 4 | 4.8 | |
| Arm | 10 | Go-Getter Right | 6 | 8 | |
| Arm | 11 | Spoiled Brat | 6 | 3.2 | |
| Arm | 12 | Egoistic Pill | 12 | 16 | |
| Arm | 13 | Golden Right | 20 | 24 | |
| Arm | 14 | Infinity Gig | 16 | 20 | |
| Shoulder | 0 | Front Runner | 2 | 4 | |
| Shoulder | 1 | Trident Line | 6 | 8 | 3 shots × 2.667, 0.25 s apart |
| Shoulder | 2 | Fatboy | 10 | 14 | |
| Shoulder | 3 | Fire Murrain | 8 | 12 | |
| Shoulder | 4 | Longshot Gizmo | 14 | 18 | 5 shots × 3.6, 0.12 s apart |
| Shoulder | 5 | Cerberus Phantom | 6 | 8 | |
| Shoulder | 6 | Nervous Ghost | 8 | 12 | |
| Shoulder | 7 | Rising Specter | 18 | 20 | |
| Shoulder | 8 | Straight Nightmare | 14 | 18 | |
| Shoulder | 9 | Necro Burst | 28 | 32 | the whole bar: fires only from full energy |
| Shoulder | 10 | Metal Crescent | 4 | 8 | 3 shots × 2.667, 0.25 s apart |
| Shoulder | 11 | Quick Homesick | 4 | 4 | |
| Shoulder | 12 | Parasite Sword | 6 | 8 | |
| Shoulder | 13 | Two Headed Slash | 6 | 8 | |
| Shoulder | 14 | Marooned Tomahawk | 12 | 16 | |
| Leg | 0 | Bumpity Boom | 2 | 8 | |
| Leg | 1 | Rumbling Bang | 12 | 10 | |
| Leg | 2 | Splash Hit | 8 | 12 | |
| Leg | 3 | Territorial Pow | 4 | 4 | |
| Leg | 4 | Bang Away Bomb | 10 | 14 | |
| Leg | 5 | Deadstar Hug | 4 | 8 | |
| Leg | 6 | Peace Out Roller | 6 | 8 | |
| Leg | 7 | Sword Bouquet | 16 | 20 | |
| Leg | 8 | Hot Icicle | 10 | 14 | |
| Leg | 9 | Stubborn Crawler | 12 | 10 | |
| Leg | 10 | Wild Horse Kick | 6 | 16 | flame: 0.4 / frame × 40 frames |
| Leg | 11 | Dragon's Wrath | 8 | 16–18 | flame: 0.36 / frame × 45–50 frames (longer when held) |
| Leg | 12 | Green-Eyed Lamp | 10 | 20 | flame: 0.625 / frame × 32 frames |
| Leg | 13 | Sea Dragon's Rage | 12 | 20 | flame: 0.5 / frame × 40 frames |
| Leg | 14 | Burning Drive | 16 | 20 | all at once (not per frame) |

Flamethrower drain per frame assumes the regen keeps running during the flame (the drains come
out as round numbers: 0.4, 0.5, 0.625, so it does). Every flame net-drains energy (drain > 0.222).

## Discrepancies (verify on the in-game equip screen)

| Weapon | ainamk | EN wiki | In game |
|--------|--------|---------|---------|
| Triple 7 cost | 12 | 16 | **16** (equip screen, checked by the user 2026-12-21) |
| Bang Away Bomb cost | 10 | 4 | **10** (equip screen, checked by the user 2026-12-21) |
| Two Headed Slash JA | トゥーヘッドスラッシュ | ツーヘッドスラッシュ |
| Deadstar Hug JA | デットスターハグ | デッドスターハグ |

Costs only matter for display, since the limit is ignored.

## Extra notes from the EN wiki

- Shoulder weapons aim at 0°/30°/60°; shoulder/leg weapons used in the air make Vile
  hover. Only arm weapons can be used while clinging to a wall or ladder.
- Vile's Ride Armor: a 32-second timer (shrinks on damage, refills from weapon-energy
  pickups); its vulcan is Triple 7 at no energy cost. It's a possible special
  state for the lock loop.

## Phase 0 hypotheses: what became of them (checked 2026-12-22)

Written before the memory search as things to test. Details: memory_map.md, findings.md.

| Hypothesis | Result |
|---|---|
| Each slot stores a weapon index 0–14 in this order (or a global 0–44) | **Confirmed: 0–14 per slot, in the wiki order above.** Save/menu copy `0x08A271B7..B9` (arm, shoulder, leg); live copy player+0x35A..0x35C (`0x08A3267A..7C`), filled from the save copy at stage start and at every respawn. Found by diffing the `*_0` / `*_1` savestates: loadout 0 = 0/0/0, loadout 1 = 6/12/14 (Popcorn Demon / Parasite Sword / Burning Drive), as the equip screen shows |
| Owned weapons: a per-weapon bit field, or derived from boss-defeated flags | **Not searched, not needed**: the randomizer picks from all 15 weapons of a slot, owned or not, and every weapon works when written to the live copy (45-weapon sweep, findings 2026-12-19) |
| The weapon-energy max (8 + 3 × bosses) is stored or derived | **Stored: `0x08A32680`** (u8, player+0x360), read at stage start / respawn as the refill cap (writing 12 → refills stop at 12). The tools keep it at 32. The cost limit is never checked, because the loadout is written directly |
| The icon colours mean the wiki order is the game's own order | **Confirmed** by the same savestate diff (indexes match the wiki order) and by firing all 45 weapons |

## Icons (local only, not in git)

All 59 wiki icons (45 weapons, 9 sub-categories, 3 slots, 2 extras) were downloaded
on 2026-12-19 to `ref/icons/<name>iconpspdot.webp` (lossless WebP, as served by
static.wikia.nocookie.net). URLs are in `ref/wiki_icon_urls.txt`; a contact sheet
is at `ref/icons_sheet.png`. Sizes: weapons 15×11 px, sub-category 32×21, slot and
extras 19×15, so the overlay must scale them up with `image-rendering: pixelated`.
Whether they're used on stream was the user's call (Phase 5): the overlay uses the MMKB (English-wiki) icons, see overlay/CREDITS.md.

English-wiki images (downloaded 2026-12-19, same CDN method, URLs in
`ref/en_wiki_urls.txt`): `ref/en_icons/` holds 56 icons, the same sprites as
ainamk's, named `<slot>_<NN>_<Name>.webp` in wiki order, plus `cat_*` and `misc_*`.
`ref/en_pics/` holds 45 in-game screenshots (~500×400) of each weapon in action.
