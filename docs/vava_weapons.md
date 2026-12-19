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
- Weakness: extra damage depends on where the weapon came from; stunning a boss
  depends on the weapon's behaviour (not needed for the randomizer).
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
| 4 | Vulcan | Triple 7 | トリプルセブン | 三重幸運 | 12 | MAM | |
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

## Discrepancies (verify on the in-game equip screen)

| Weapon | ainamk | EN wiki |
|--------|--------|---------|
| Triple 7 cost | 12 | 16 |
| Bang Away Bomb cost | 10 | 4 |
| Two Headed Slash JA | トゥーヘッドスラッシュ | ツーヘッドスラッシュ |
| Deadstar Hug JA | デットスターハグ | デッドスターハグ |

Costs only matter for display, since the limit is ignored.

## Extra notes from the EN wiki

- Shoulder weapons aim at 0°/30°/60°; shoulder/leg weapons used in the air make Vile
  hover. Only arm weapons can be used while clinging to a wall or ladder.
- Vile's Ride Armor: a 32-second timer (shrinks on damage, refills from weapon-energy
  pickups); its vulcan is Triple 7 at no energy cost. It's a possible special
  state for the lock loop.

## Hypotheses to test in Phase 2 (UNVERIFIED)

- Each slot stores a weapon index 0–14 in this order (or a global 0–44). The 4
  savestates (`*_0` vs `*_1` loadouts) give the first diff to test this.
- Owned weapons: likely a per-weapon flag/bitfield (45 bits), or derived from
  boss-defeated flags plus the rules above (sub-category = 1st boss, extras = 2nd).
- Weapon-energy max (8 + 3×bosses) is stored or derived: find it, since the
  randomizer may need to respect the cost limit.
- Icon colours follow the wiki order: inside every sub-category, position 0–4 is
  always orange / green / purple / blue / light-blue. That suggests the order is
  the game's own, not one the wiki invented (weak evidence; confirm in RAM).

## Icons (local only, not in git)

All 59 wiki icons (45 weapons, 9 sub-categories, 3 slots, 2 extras) were downloaded
on 2026-12-19 to `ref/icons/<name>iconpspdot.webp` (lossless WebP, as served by
static.wikia.nocookie.net). URLs are in `ref/wiki_icon_urls.txt`; a contact sheet
is at `ref/icons_sheet.png`. Sizes: weapons 15×11 px, sub-category 32×21, slot and
extras 19×15, so the overlay must scale them up with `image-rendering: pixelated`.
Whether they're used on stream is the user's call (Phase 5).

English-wiki images (downloaded 2026-12-19, same CDN method, URLs in
`ref/en_wiki_urls.txt`): `ref/en_icons/` holds 56 icons, the same sprites as
ainamk's, named `<slot>_<NN>_<Name>.webp` in wiki order, plus `cat_*` and `misc_*`.
`ref/en_pics/` holds 45 in-game screenshots (~500×400) of each weapon in action.
