--[[ IHX Vile Weapon Randomizer — Cheat Engine table script
Game: Rockman X: Irregular Hunter X (ULJM05043 v1.02) or Mega Man Maverick Hunter X
(ULUS10068 v1.01) in PPSSPP (64-bit, Windows); the version is detected from the running game.
Port of tools/randomizer.py (+ attr_tables.py, fire_rate.py), tools/tank_refill.py, give_items.py, unlock_vile.py and music_fix.py. Addresses: docs/memory_map.md.
Source of the table's Lua script: ct/vile_randomizer.lua; build the .CT with tools/build_ct.py.
]]

---------------------------------------------------------------- settings
local INTERVAL_S = 30   -- seconds of actual play between rolls
local ENERGY_MAX = 32   -- keep the weapon-energy max at least this high while playing (0 = don't touch)
local ROLL_ON_STAGE_START = true
local HOMESICK_S = 10   -- L+R during play: Quick Homesick on the shoulder for this many seconds (0 = off)
local ARMOR_VULCAN = true -- the Ride Armor's vulcan fires the rolled arm weapon (false = always Triple 7)
local MUSIC_ISO = ""      -- X stage music: path of the game's .iso ("" = find it, or ask)

---------------------------------------------------------------- constants
-- Supported versions (PPSSPP game ID). US data addresses = JP + 0x680, except player HP
-- (+0x314 in the US player object instead of +0x30C). tools/versions.py, docs/memory_map.md 5b.
local VERSIONS = {
  ["ULJM05043_1.02"] = { name = "JP", id = "ULJM05043", shift = 0,     hp = 0x08A3262C, code = 0,     bank = 0 },
  ["ULUS10068_1.01"] = { name = "US", id = "ULUS10068", shift = 0x680, hp = 0x08A32CB4, code = 0x714, bank = 0x670 },
}
local SUPPORTED = "ULJM05043_1.02 (JP) or ULUS10068_1.01 (US)"

local JP = {                 -- PSP addresses, JP version
  STATE        = 0x08A271D0, -- u8 game state
  LIVES        = 0x08A271AB, -- u8
  TANKS        = 0x08A271AC, -- u8 x4 sub-tanks, save copy (0xFF = not owned, 0x20 = full)
  LIFEUPS      = 0x08A271B4, -- u8, one bit per stage's life-up (Spark Mandrill = 0x80)
  TANK_BITS    = 0x08A271B5, -- u8, one bit per sub-tank (Boomerang Kuwanger = 0x08)
  SAVE_LOADOUT = 0x08A271B7, -- u8 x3 arm/shoulder/leg, save copy (read at stage start/respawn)
  HP           = 0x08A3262C, -- u32
  RT_LOADOUT   = 0x08A3267A, -- u8 x3, runtime copy (read live)
  HP_MAX       = 0x08A3267F, -- u8, 16 + 2 per life-up (0x08A3267E = byte copy of HP)
  ENERGY_MAX   = 0x08A32680, -- u8
  UNLOCKS      = 0x08A31D00, -- u8 system data, bit 0 = Vile mode can be chosen in New Game
  HUD_EN_LEN   = 0x08A31D82, -- u16 HUD energy bar length (drawing only)
  ACTION       = 0x08A32345, -- u8 Vile's action; 0x1A = firing the leg weapon
  ARM_MODE     = 0x08A326F7, -- u8 fire mode of the arm weapon (the game sets it at stage start / respawn only)
  ANIM_SPEED   = 0x08A323FF, -- u8 speed of Vile's current animation
  PAD_HELD     = 0x08A31870, -- u32 buttons held (PSP bits: SELECT 0x1, L 0x100, R 0x200, ...)
  -- X stage music (docs/memory_map.md 5a): sound object 0x089F1C60
  STAGE        = 0x08A271CC, -- u8 stage number (0 Central Highway, 1-8 Mavericks)
  SND_MODE     = 0x089F1E77, -- u8 0 = X mode, 1 = Vile mode
  SND_OFF      = 0x089F1C60, -- u32[128] offset of each sound in the bank (ptr = base + offset)
  SND_PTR      = 0x089F1E8C, -- u32[128] sound pointers, slot 0 = stage theme
  SND_SIZE     = 0x089F208C, -- u32[128] sizes
  FADE_LEN     = 0x08A31CF6, -- u16 length of the last screen fade in frames (2 = stage select only)
}
local BANK_BASE = 0x089B50D8  -- {u32 base, u32}[mode*16 + stage]; US + 0x670 (not 0x680)
-- Ride Armor vulcan (code, JP addresses; US + 0x714). The game loads its shot type as a
-- constant (0x27 = Triple 7). PPSSPP's JIT does not see code that Cheat Engine changes after the
-- block was compiled, but it does see data. So the patch makes the code read the type from a
-- data word once, and each roll only changes that word. Written in this order (each partial
-- state is valid); docs/findings.md 2026-12-21.
local ARMOR = {
  { name = "DATA", addr = 0x08942CC0, orig = 0x00000000 },  -- delay-slot nop of a dead loop;
                                                            -- becomes ori zero,zero,T (still a nop)
  { name = "S1",   addr = 0x08942CF8, orig = 0x34040006, patch = 0x93E5FFCC },  -- lbu a1,-0x34(ra)
  { name = "S2",   addr = 0x08942D00, orig = 0x34050027, patch = 0x34040006 },  -- ori a0,zero,6
  { name = "S3",   addr = 0x08942D28, orig = 0x34060027, patch = 0x93E6FFA4 },  -- lbu a2,-0x5C(ra)
}
local ARMOR_DATA_OP, TRIPLE_7 = 0x34000000, 0x27
local ARM_SHOT = { 0x23, 0x24, 0x25, 0x26, 0x27, 0x22, 0x31, 0x32, 0x33, 0x34, 0x28, 0x29, 0x2A, 0x2B, 0x2C }

local A = {}                 -- the running version's addresses (set on connect)
local version = nil

local function use_version(v)
  for k, addr in pairs(JP) do A[k] = addr + v.shift end
  A.HP = v.hp
  A.ARMOR = v.code
  A.BANK_BASE = BANK_BASE + v.bank
  A.WE, A.DMG, A.DELAY = 0x089AEFF0 + v.bank, 0x089ADBC0 + v.bank, 0x089AF118 + v.bank   -- weapon tables
  version = v
end
use_version(VERSIONS["ULJM05043_1.02"])
local PAD_COMBO = 0x0300     -- L + R: unassigned in the game's default key config
local QUICK_HOMESICK = 11    -- shoulder #11
local ACT_LEG_FIRING = 0x1A  -- a flamethrower stays here while its flame lasts
local ST_READY, ST_PLAY, ST_12 = 2, 3, 12
local MENU_MUSIC_SIZE = 0x3C270   -- size of the music that is loaded at the stage select / equip screen
local SELECT_FADE = 2             -- only the stage select uses a fade this short
local IN_STAGE_RAW = { [2]=true, [3]=true, [5]=true, [7]=true, [8]=true, [12]=true }
local HELD_12_MS = 1000      -- state 12 held this long = stage select / equip screen (short = respawn)
local TANK_FULL, NOT_OWNED = 0x20, 0xFF

local WM_GET_BASE_POINTER    = 0xB118   -- PPSSPP Windows/MainWindow.cpp
local WM_GET_EMULATION_STATE = 0xB119
local WM_GET_CURRENT_GAMEID  = 0xB11A

local SLOT_NAMES = { "Arm", "Shoulder", "Leg" }
local WEAPONS = {
  { "Cherry Blast", "Zip Zapper", "Buckshot Dance", "Distance Needler", "Triple 7",
    "Humerus Crush", "Popcorn Demon", "Banzai Beetle", "Lost Lamb", "Serotinal Bullet",
    "Go-Getter Right", "Spoiled Brat", "Egoistic Pill", "Golden Right", "Infinity Gig" },
  { "Front Runner", "Trident Line", "Fatboy", "Fire Murrain", "Longshot Gizmo",
    "Cerberus Phantom", "Nervous Ghost", "Rising Specter", "Straight Nightmare", "Necro Burst",
    "Metal Crescent", "Quick Homesick", "Parasite Sword", "Two Headed Slash", "Marooned Tomahawk" },
  { "Bumpity Boom", "Rumbling Bang", "Splash Hit", "Territorial Pow", "Bang Away Bomb",
    "Deadstar Hug", "Peace Out Roller", "Sword Bouquet", "Hot Icicle", "Stubborn Crawler",
    "Wild Horse Kick", "Dragon's Wrath", "Green-Eyed Lamp", "Sea Dragon's Rage", "Burning Drive" },
}

local OFF_TEXT = "-- press CTRL-A to start --"

---------------------------------------------------------------- memory records
local al = getAddressList()
local rec_main  = al.getMemoryRecordByID(1)   -- randomizer + weapon traits + boss weaknesses (Ctrl+A)
-- Options under the main row: they only act while the main row is ticked.
local rec_tanks = al.getMemoryRecordByID(2)   -- sub-tank refill
local rec_give  = al.getMemoryRecordByID(4)   -- give the items that need Quick Homesick
local rec_music = al.getMemoryRecordByID(5)   -- X stage music in Vile stages
local rec_unlock = al.getMemoryRecordByID(8)  -- unlock Vile mode
local rec_code  = al.getMemoryRecordByID(7)   -- its own row: new random set, or a run code

---------------------------------------------------------------- PPSSPP connection
local hwnd, base, pid = nil, nil, nil   -- base = host address of PSP address 0
local conn_msg = "not attached"

local function u32(x) return x & 0xFFFFFFFF end

local function game_id(h)
  local s = ""
  for i = 0, 3 do
    local v = u32(sendMessage(h, WM_GET_CURRENT_GAMEID, i, 0) or 0)
    for b = 0, 3 do
      local c = (v >> (8 * b)) & 0xFF
      if c ~= 0 then s = s .. string.char(c) end
    end
  end
  return s
end

-- Find the PPSSPP window of the process CE is attached to, check the game, get the RAM base.
local function connect()
  local opened = getOpenedProcessID()
  if opened == nil or opened == 0 then conn_msg = "attach CE to PPSSPPWindows64.exe"; return false end
  local h = findWindow("PPSSPPWnd")
  if h == nil or h == 0 then conn_msg = "PPSSPP window not found"; return false end
  if getWindowProcessID(h) ~= opened then conn_msg = "CE is attached to another process"; return false end
  local id = game_id(h)
  local v = VERSIONS[id]
  if v == nil then
    conn_msg = (id == "" and "no game running" or ("wrong game: " .. id .. " (need " .. SUPPORTED .. ")"))
    return false
  end
  local lo = u32(sendMessage(h, WM_GET_BASE_POINTER, 0, 0) or 0)
  local hi = u32(sendMessage(h, WM_GET_BASE_POINTER, 0, 1) or 0)
  local b = (hi << 32) | lo
  if b == 0 then conn_msg = "PPSSPP did not report its memory base"; return false end
  if b ~= base or v ~= version then
    use_version(v)
    registerSymbol("psp", b, true)                 -- PSP address 0 (both versions)
    registerSymbol("psp_d", b + v.shift, true)     -- monitor entries: JP data address + this
    registerSymbol("psp_hp", b + v.hp, true)       -- monitor: player HP
  end
  hwnd, base, pid = h, b, opened
  conn_msg = "ok"
  return true
end

local id_checked = 0
local function connected()
  if base and getOpenedProcessID() == pid and getWindowProcessID(hwnd) == pid then
    -- once a second: is it still the same game? (another ISO may have been opened)
    local now = getTickCount()
    if now - id_checked < 1000 then return true end
    id_checked = now
    if VERSIONS[game_id(hwnd)] == version then return true end
  end
  base = nil
  return connect()
end

local function emulating()   -- false in PPSSPP's own pause menu
  return u32(sendMessage(hwnd, WM_GET_EMULATION_STATE, 0, 0) or 0) == 1
end

local function rd(addr, n)  return readBytes(base + addr, n, true) end
local function rd8(addr)    local t = rd(addr, 1); return t and t[1] end
local function wr(addr, t)  writeBytes(base + addr, t) end

---------------------------------------------------------------- state tracker (tools/game_state.py)
local tracker = { raw = nil, held = 0, in_stage = false }
local function tracker_update(raw, dt)
  if raw ~= tracker.raw then tracker.raw, tracker.held = raw, 0 else tracker.held = tracker.held + dt end
  if raw == ST_12 then
    if tracker.held >= HELD_12_MS then tracker.in_stage = false end
  else
    tracker.in_stage = IN_STAGE_RAW[raw] == true
  end
end
-- Really at the stage select / equip screen: its music is the one loaded, or the last screen fade was the stage
-- select's own. Either one is enough, so nothing is missed if one fails. The state byte can't tell: there it is
-- 0 after loading a save, 9 after clearing a stage (like in cutscenes) and 12 after a game over (like on the title).
local function at_select()
  local fade = rd(A.FADE_LEN, 2)
  return u32(readInteger(base + A.SND_SIZE) or 0) == MENU_MUSIC_SIZE or (fade ~= nil and fade[1] == SELECT_FADE and fade[2] == 0)
end

---------------------------------------------------------------- randomizer (tools/randomizer.py)
local interval_ms = INTERVAL_S * 1000
local homesick_max_ms = HOMESICK_S * 1000
local R = { loadout = nil, remaining = interval_ms, was_in_stage = false, running = false,
            homesick = 0, rolled_shoulder = nil, combo_held = true }

local function same(a, b) return a and b and a[1] == b[1] and a[2] == b[2] and a[3] == b[3] end

-- A new weapon in every slot: never the one the slot has now.
local function pick()
  local n = {}
  for i = 1, 3 do
    local old = R.loadout and R.loadout[i]
    local w = math.random(0, old and 13 or 14)
    if old and w >= old then w = w + 1 end   -- skip the current weapon
    n[i] = w
  end
  return n
end

local function apply(l)
  wr(A.RT_LOADOUT, l)
  wr(A.SAVE_LOADOUT, l)
  R.loadout = l
end

-- L+R Quick Homesick (playing only): the shoulder becomes Quick Homesick for HOMESICK_S
-- seconds of play while the roll timer waits, then the rolled shoulder weapon comes back.
-- A boomerang already thrown flies on and returns after the swap (tested), so the swap back
-- needs no wait. Returns true while the buffer runs.
local function homesick_step(dt)
  if homesick_max_ms <= 0 then return false end
  local pad = readInteger(base + A.PAD_HELD)
  local held = pad ~= nil and (pad & PAD_COMBO) == PAD_COMBO
  local pressed = held and not R.combo_held
  R.combo_held = held
  if R.homesick <= 0 then
    if not pressed or R.loadout[2] == QUICK_HOMESICK then return false end
    R.rolled_shoulder = R.loadout[2]
    apply({ R.loadout[1], QUICK_HOMESICK, R.loadout[3] })
    R.homesick = homesick_max_ms
    return true
  end
  R.homesick = math.max(0, R.homesick - dt)
  if R.homesick <= 0 then
    apply({ R.loadout[1], R.rolled_shoulder, R.loadout[3] })
    R.rolled_shoulder = nil
  end
  return true
end

local function randomizer_step(st, dt)
  R.running = false
  local was_in = R.was_in_stage
  R.was_in_stage = tracker.in_stage
  if not tracker.in_stage then
    -- left the stage during Quick Homesick: give the rolled shoulder back (save copy)
    if R.homesick > 0 and R.rolled_shoulder and R.loadout then
      R.loadout = { R.loadout[1], R.rolled_shoulder, R.loadout[3] }
      wr(A.SAVE_LOADOUT, R.loadout)
    end
    R.homesick, R.rolled_shoulder = 0, nil
    return
  end

  if not was_in and (st == ST_READY or st == ST_PLAY) and ROLL_ON_STAGE_START then
    apply(pick()); R.remaining = interval_ms
    return
  end
  if R.loadout == nil then R.loadout = rd(A.RT_LOADOUT, 3) end
  if st ~= ST_PLAY then R.combo_held = true; return end   -- L+R held in a menu: wait for a fresh press
  R.running = dt > 0

  local rt = rd(A.RT_LOADOUT, 3)
  if rt and not same(rt, R.loadout) then apply(R.loadout) end   -- e.g. a savestate was loaded

  if ENERGY_MAX > 0 then
    local m = rd8(A.ENERGY_MAX)
    if m and m < ENERGY_MAX then wr(A.ENERGY_MAX, { ENERGY_MAX }) end
    -- lengthen the HUD bar too, or energy above the old max is drawn past the frame
    local b = rd(A.HUD_EN_LEN, 2)
    if b and b[1] + b[2] * 256 < ENERGY_MAX then wr(A.HUD_EN_LEN, { ENERGY_MAX, 0 }) end
  end

  if homesick_step(dt) then return end   -- the roll timer waits during Quick Homesick

  R.remaining = math.max(0, R.remaining - dt)
  if R.remaining <= 0 then
    -- Changing the leg weapon mid-flame leaves Vile stuck flaming: wait until the leg
    -- weapon has stopped (about 0.5-1 s after the button is released).
    if rd8(A.ACTION) == ACT_LEG_FIRING then return end
    apply(pick()); R.remaining = interval_ms
  end
end

---------------------------------------------------------------- fire mode (tools/randomizer.py)
local X = { set = nil, on = false, next = 0, bad = false }   -- weapon traits, see below; on = main row ticked
local MODE_HOLD = 0          -- 0 = fires while held (vulcans), 4 = missiles, 3 = rocket punches
local ARM_MODE = { 0, 0, 0, 0, 0, 4, 4, 4, 4, 4, 3, 3, 3, 3, 3 }

local function arm_mode_step(st)
  if st ~= ST_PLAY then return end
  local w = rd8(A.RT_LOADOUT)
  if not w or w > 14 then return end
  local want = ARM_MODE[w + 1]
  if X.on and not X.bad and X.set.rate(w)[1] > 1 then want = MODE_HOLD end   -- nobody can tap that fast
  if rd8(A.ARM_MODE) ~= want then wr(A.ARM_MODE, { want }) end
end

---------------------------------------------------------------- weapon traits (tools/attr_tables.py, fire_rate.py)
local ATTR = dofile("ct/attributes.lua")   -- build_ct.py puts the file here
local ROW, FIRST, LEN = 146, 50, 90        -- damage table: bytes per row; ids 25-69 inside a row

local function rds(addr, n) local t = rd(addr, n); return t and string.char(table.unpack(t)) end
local function wrs(addr, s) wr(addr, { s:byte(1, -1) }) end

-- Write what differs from t. false (nothing written) = unknown values, nil = no memory.
local function tables_put(t)
  local we, delay, rows, equal = rds(A.WE, #t.we), rds(A.DELAY, #t.delay), {}, true
  if not we or not delay then return nil end
  for r = 1, 22 do
    rows[r] = rds(A.DMG + (r - 1) * ROW + FIRST, LEN)
    if not rows[r] then return nil end
    equal = equal and rows[r] == t.rows[r]
  end
  if equal and we == t.we and delay == t.delay then return true end
  if not ATTR.recognized(we, rows, delay) then return false end
  if we ~= t.we then wrs(A.WE, t.we) end
  if delay ~= t.delay then wrs(A.DELAY, t.delay) end
  for r = 1, 22 do if rows[r] ~= t.rows[r] then wrs(A.DMG + (r - 1) * ROW + FIRST, t.rows[r]) end end
  return true
end

local function traits_step(now)            -- once a second: a savestate brings old tables back
  if now < X.next then return end
  X.next = now + 1000
  X.bad = tables_put(X.set) == false
end

-- Animation speed per action step (0x19 shoulder, 0x1A leg). Shoulder steps 5 / 7 = bursts, leg
-- steps 2 / 5 = recovery. Measured for a write up to 50 ms after the step began.
local SPEED = {
  [0x19] = { [2] = { [5] = 6, [7] = 12, other = 3 }, [3] = { [5] = 3, [7] = 6, other = 2 } },
  [0x1A] = { [2] = { [2] = 4, [5] = 4, other = 2 },  [3] = { [2] = 4, [5] = 4, other = 1 } },
}   -- first key after the action = numerator of the rate: 2 = x2 (2/1), 3 = x1.5 (3/2)

local function fire_rate_step(st)
  if st ~= ST_PLAY or X.bad then return end
  local a = rd(A.ACTION, 2)
  local by_rate = a and SPEED[a[1]]
  if not by_rate then return end
  local slot = a[1] - 0x18                 -- 1 shoulder, 2 leg
  local w = rd8(A.RT_LOADOUT + slot)
  local steps = w and w < 15 and by_rate[X.set.rate(slot * 15 + w)[1]]
  if not steps then return end             -- normal rate (also flamethrowers)
  local want, speed = steps[a[2]] or steps.other, rd8(A.ANIM_SPEED)
  if speed and speed > 0 and speed < want then wr(A.ANIM_SPEED, { want }) end
end

-- The set lasts until the player asks for another one: switching the main row off and on keeps it.
local function new_set(code)               -- nil = a random one
  if not code then
    math.randomseed(os.time() * 1000 + getTickCount() % 1000)
    code = math.random(1, ATTR.MAX_CODE)
  end
  X.set, X.next, X.bad = ATTR.new(code), 0, false
end

local function code_text(note)
  return string.format("New set / enter a run code (now: run %d%s)", X.set.code, note or "")
end

---------------------------------------------------------------- Ride Armor
-- Ride Armor: make sure the patch is in and the data word holds `shot`. Leaves everything alone
-- (and says so once) if a word is neither the original nor the patched one.
local armor_warned = false
local function armor_sync(shot)
  local cur = {}
  for i, w in ipairs(ARMOR) do
    local v = readInteger(base + A.ARMOR + w.addr)
    if v == nil then return false end
    v = u32(v)
    local ok = v == w.orig or v == w.patch or (w.name == "DATA" and (v & 0xFFFFFF00) == ARMOR_DATA_OP)
    if not ok then
      if not armor_warned then
        print(string.format("Vile Randomizer: Ride Armor patch skipped, unexpected code %08X at %08X",
          v, A.ARMOR + w.addr))
        armor_warned = true
      end
      return false
    end
    cur[i] = v
  end
  for i, w in ipairs(ARMOR) do
    local want = w.patch or (ARMOR_DATA_OP | shot)
    if cur[i] ~= want then writeInteger(base + A.ARMOR + w.addr, want) end
  end
  return true
end

---------------------------------------------------------------- helpers
local function tanks_step()
  if not at_select() then return end
  local t = rd(A.TANKS, 4)
  if not t then return end
  local full, changed = {}, false
  for i = 1, 4 do
    full[i] = (t[i] == NOT_OWNED) and NOT_OWNED or TANK_FULL
    if full[i] ~= t[i] then changed = true end
  end
  if changed then wr(A.TANKS, full) end
end

-- Spark Mandrill life-up and Boomerang Kuwanger sub-tank both need Quick Homesick (shoulder #11).
-- Given at the stage select / equip screen only, each at most once. The game applies the life-up at the next stage start.
local SPARK_LIFEUP, KUWANGER_TANK = 0x80, 0x08
local function give_step()
  if not at_select() then return end
  local life = rd8(A.LIFEUPS)
  if life and life & SPARK_LIFEUP == 0 then wr(A.LIFEUPS, { life | SPARK_LIFEUP }) end
  local bits, t = rd8(A.TANK_BITS), rd(A.TANKS, 4)
  if bits and t and bits & KUWANGER_TANK == 0 then
    for i = 1, 4 do
      if t[i] == NOT_OWNED then
        t[i] = TANK_FULL
        wr(A.TANKS, t); wr(A.TANK_BITS, { bits | KUWANGER_TANK })
        break
      end
    end
  end
end

-- The game reads this bit live at the title menu and saves it with its system data, so the unlock stays.
-- Checked on every tick: loading the system data at the start of the game overwrites it.
local function unlock_step()
  local v = rd8(A.UNLOCKS)
  if v and v & 1 == 0 then wr(A.UNLOCKS, { v | 1 }) end
end

---------------------------------------------------------------- X stage music (tools/music_fix.py)
-- Plays X's stage theme in Vile's stages, like the "Vile Music Fix" ISO patch, but from RAM
-- and with the audio read from the player's own .iso (nothing shipped). The game keeps the
-- whole theme in RAM and plays it from a table (pointer/size, slot 0 = theme). At a stage
-- start the loader writes offset[0] and size[0]; the pointers (ptr = base + offset) are only
-- filled at the end of the start jingle, ~9 s later. So during the jingle we put X's theme in
-- free RAM and change offset[0]/size[0]; the game's own fill then points at our copy, and it
-- loops and replays it on every respawn by itself. docs/findings.md 2026-12-21.
-- Fail-safe: write only if the area holds zeros or our own copy; compare the copy (4 KB a tick,
-- in turn) while it is used, and give the game its Vile theme back if it changes.
local FREE, FREE_SIZE = 0x08F00000, 0x100000   -- top of the free pool (new allocations come from the bottom)
local VILE_THEME_SIZE = 0xC6590
local THEME_ID = 0xFFFF0040                       -- LINK sub-file id of slot 0
local X_PACK = { [1] = 23, [2] = 27, [3] = 31, [4] = 35, [5] = 39, [6] = 43, [7] = 47, [8] = 53,
                 [13] = 48 }   -- 13: Flame Mammoth stage with frozen lava (after Chill Penguin)
-- Unpatched ISO check: the "Vile Music Fix" patch changes the theme of the Vile stage packs
-- (e.g. 33) to an X theme of the same size, and leaves Central Highway's (18) alone. Unpatched,
-- both are the same Vile theme.
local VILE_PACK, HIGHWAY_PACK = 33, 18
local SECTOR, CHUNK = 2048, 4096

local M = { iso = nil, iso_tried = nil, themes = {}, loaded = nil, swap = nil, unsafe = nil,
            spot = 0, msg = "", zero = nil }

local function le32(s, i) return string.unpack("<I4", s, i) end

-- Paths are UTF-8 in Cheat Engine, but io.open wants the system code page: it can't open a file in
-- a folder like "桌面". Cheat Engine's own file stream can.
local function file_open(path)                    -- { read(pos, n), size(), close() } or nil
  local f = io.open(path, "rb")
  if f then
    return { read = function(pos, n) f:seek("set", pos); return f:read(n) or "" end,
             size = function() return f:seek("end") end,
             close = function() f:close() end }
  end
  if not path:find("[\128-\255]") then return nil end
  -- Look before opening: a missing file is an error that pcall can't catch in Cheat Engine 7.1 (no fileExists there)
  local dir, name = path:gsub("/", "\\"):match("^(.*\\)([^\\]+)$")
  local found = dir and getFileList(dir, name, false)
  if not found or #found == 0 then return nil end
  local ok, s = pcall(createFileStream, path, 0x40)      -- read only, others may use the file
  if not ok or not s then return nil end
  return { read = function(pos, n)
             local o = {}
             s.Position = pos
             n = math.min(n, s.Size - pos)
             while n > 0 do
               local b = s.read(math.min(n, CHUNK))
               if not b or #b == 0 then break end
               o[#o + 1], n = string.char(table.unpack(b)), n - #b
             end
             return table.concat(o)
           end,
           size = function() return s.Size end,
           close = function() s.destroy() end }
end

-- ISO9660 + rockx_pack.loc/.dat (LINK archives); same layout as tools/iso_pack.py
local function iso_open(path)
  local f = file_open(path)
  if not f then return nil end
  local iso = { f = f, path = path, read = f.read }
  local pvd = iso.read(16 * SECTOR, SECTOR)
  if pvd:sub(2, 6) ~= "CD001" then f.close(); return nil end
  local root = { le32(pvd, 157 + 2), le32(pvd, 157 + 10) }
  function iso.find(p)
    local lba, size = root[1], root[2]
    for part in p:gmatch("[^/]+") do
      local d, i, found = iso.read(lba * SECTOR, size), 1, nil
      while i <= #d do
        local n = d:byte(i)
        if n == 0 then i = ((i - 1) // SECTOR + 1) * SECTOR + 1
        else
          local nl = d:byte(i + 32)
          local name = d:sub(i + 33, i + 32 + nl):gsub(";.*", "")
          if name:upper() == part:upper() then found = { le32(d, i + 2), le32(d, i + 10) }; break end
          i = i + n
        end
      end
      if not found then return nil end
      lba, size = found[1], found[2]
    end
    return lba * SECTOR, size
  end
  function iso.file(p) local pos, n = iso.find(p); return pos and iso.read(pos, n) end
  local umd = iso.file("UMD_DATA.BIN")
  iso.id = umd and (umd:match("^([^|]+)") or ""):gsub("-", "")
  local loc = iso.file("PSP_GAME/USRDIR/rockx_pack.loc")
  iso.dat = iso.find("PSP_GAME/USRDIR/rockx_pack.dat")
  if not (iso.id and loc and iso.dat) then f.close(); return nil end
  iso.entries = {}
  for i = 1, #loc - 7, 8 do iso.entries[#iso.entries + 1] = le32(loc, i) end
  function iso.theme(entry)            -- sub-file THEME_ID of pack entry `entry` (0-based)
    local off = iso.entries[entry + 1]
    if not off then return nil end
    local head = iso.read(iso.dat + off, 8)
    if head:sub(1, 4) ~= "LINK" then return nil end
    local n = le32(head, 5)
    local recs = iso.read(iso.dat + off + 8, 16 * n)
    for k = 0, n - 1 do
      local id, o, size = string.unpack("<I4I4I4", recs, 16 * k + 1)
      if id == THEME_ID then
        local t = iso.read(iso.dat + off + o, size)
        if t:sub(1, 4) == "RIFF" and #t == size and size <= FREE_SIZE then return t end
        return nil
      end
    end
  end
  return iso
end

-- Candidate .iso paths: the setting, the file the player chose, PPSSPP's recent files (ppsspp.ini next
-- to a portable PPSSPP, else in Documents; PPSSPP writes the list only when it closes, so a game opened
-- for the first time is not in it). The first that is the running game, unpatched, wins.
local function iso_candidates()
  local c = {}
  if MUSIC_ISO ~= "" then c[1] = MUSIC_ISO end
  c[#c + 1] = M.chosen
  local inis = {}
  local ok, mods = pcall(enumModules)
  if ok and mods and mods[1] and mods[1].PathToFile then
    local dir = mods[1].PathToFile:match("(.*[\\/])") or ""
    inis[#inis + 1] = dir .. "memstick\\PSP\\SYSTEM\\ppsspp.ini"
  end
  local function env(name) local v = os.getenv(name); return v and ansiToUtf8(v) end
  local home, cloud = env("USERPROFILE"), env("OneDrive")
  if home then inis[#inis + 1] = home .. "\\Documents\\PPSSPP\\PSP\\SYSTEM\\ppsspp.ini" end
  if cloud then                                    -- Documents kept in OneDrive: the folder name is translated
    for _, d in ipairs({ "Documents", "文件", "文档", "ドキュメント" }) do
      inis[#inis + 1] = cloud .. "\\" .. d .. "\\PPSSPP\\PSP\\SYSTEM\\ppsspp.ini"
    end
  end
  for _, ini in ipairs(inis) do
    local f = file_open(ini)
    if f then
      local recent = false
      for line in f.read(0, f.size()):gmatch("[^\r\n]+") do
        if line:match("^%[") then recent = line:match("^%[Recent%]") ~= nil
        elseif recent then
          local path = line:match("^FileName%d+%s*=%s*(.-)%s*$")
          if path and path:lower():match("%.iso$") then c[#c + 1] = path end
        end
      end
      f.close()
    end
  end
  return c
end

local function find_iso()
  if M.iso and M.iso.id == version.id then return M.iso end
  if M.iso_tried == version.id then return nil end   -- searched already for this game
  if M.iso then M.iso.f.close() end
  M.iso_tried, M.iso, M.themes, M.loaded, M.msg = version.id, nil, {}, nil, ""
  local seen = {}
  for _, path in ipairs(iso_candidates()) do
    local key = path:gsub("/", "\\"):lower()
    local iso = not seen[key] and iso_open(path)
    seen[key] = true
    if iso and iso.id == version.id then
      local vile = iso.theme(VILE_PACK)
      if vile and #vile == VILE_THEME_SIZE and vile == iso.theme(HIGHWAY_PACK) then M.iso = iso; return iso end
    end
    if iso then iso.f.close() end
  end
  M.msg = "no unpatched " .. version.id .. " .iso found (untick and tick this to choose it)"
  return nil
end

-- Ticked with the game running: look for the .iso right away, and ask for it if it isn't found.
local function ask_iso()
  if not connected() or find_iso() or M.asked then return end
  M.asked = true                           -- once; ticking the music row again asks again
  local d = createOpenDialog(MainForm)
  d.Title = "X stage music: choose your unpatched " .. version.id .. " .iso"
  d.Filter = "PSP game (*.iso)|*.iso"
  local path = d.execute() and d.FileName
  d.destroy()
  if not path or not (rec_main.Active and rec_music.Active) or not base then return end
  M.chosen, M.iso_tried = path, nil
  if not find_iso() then
    M.msg = "the chosen file is not an unpatched " .. version.id .. " .iso (untick and tick this to choose again)"
  end
end

local function theme(stage)
  if not M.themes[stage] then M.themes[stage] = M.iso.theme(X_PACK[stage]) end
  return M.themes[stage]
end

-- chunk k (0-based) of the area image for `t`: the theme, then zeros (CHUNK bytes, or nil = zeros)
local function image_chunk(t, k)
  local a = k * CHUNK + 1
  if a > #t then return nil end
  local c = { t:byte(a, math.min(a + CHUNK - 1, #t)) }
  for i = #c + 1, CHUNK do c[i] = 0 end
  return c, CHUNK
end

local function chunk_is(addr, want, n)               -- want = byte table (n bytes) or nil = zeros
  local got = readBytes(base + addr, CHUNK, true)
  if not got then return false end
  for i = 1, CHUNK do
    local w = (want and i <= n) and want[i] or 0
    if got[i] ~= w then return false end
  end
  return true
end

local function area_holds(t)                         -- t = theme string, or nil for all zeros
  for k = 0, FREE_SIZE // CHUNK - 1 do
    local want, n = nil, 0
    if t then want, n = image_chunk(t, k) end
    if not chunk_is(FREE + k * CHUNK, want, n) then return false end
  end
  return true
end

local function mark_unsafe(why)
  if not M.unsafe then
    M.unsafe = why
    print(string.format("Vile Randomizer: X stage music off for this session: %s at %08X. "
      .. "Please report this.", why, FREE))
  end
end

-- Make the area hold `stage`'s image. False (and unsafe) if it holds something not ours.
local function area_ready(stage, t)
  if area_holds(t) then M.loaded = stage; return true end   -- already there (checked in full)
  if not area_holds(nil) then
    -- maybe one of our other copies (stage change): recognise it by its RIFF size
    local head = readBytes(base + FREE, 8, true)
    local other = nil
    if head and head[1] == 0x52 and head[2] == 0x49 and head[3] == 0x46 and head[4] == 0x46 then
      local n = head[5] | head[6] << 8 | head[7] << 16 | head[8] << 24
      for s in pairs(X_PACK) do
        local ts = theme(s)
        if ts and #ts == n + 8 then other = ts end
      end
    end
    if not (other and area_holds(other)) then mark_unsafe("the area holds data that is not ours"); return false end
  end
  if not M.zero then M.zero = {}; for i = 1, CHUNK do M.zero[i] = 0 end end
  for k = 0, FREE_SIZE // CHUNK - 1 do
    local c = image_chunk(t, k)
    writeBytes(base + FREE + k * CHUNK, c or M.zero)
  end
  if not area_holds(t) then mark_unsafe("the copy did not read back"); return false end
  M.loaded = stage
  return true
end

local function spot_ok()          -- compare the next 4 KB of the copy (round robin, full pass ~11 s)
  local t = M.loaded and theme(M.loaded)
  if not t then return false end
  local off = (M.spot < #t) and M.spot or 0
  M.spot = off + CHUNK
  local n = math.min(CHUNK, #t - off)
  local got = readBytes(base + FREE + off, n, true)
  if not got then return true end                    -- read failed: try again next tick
  local want = { t:byte(off + 1, off + n) }
  for i = 1, n do if got[i] ~= want[i] then return false end end
  return true
end

local function music_restore()
  local s = M.swap
  pause()
  local ptr = u32(readInteger(base + A.SND_PTR) or 0)
  if ptr == FREE or ptr == 0 then                    -- 0: before the fill, which then uses s.off
    writeInteger(base + A.SND_OFF, s.off)
    if ptr == FREE then writeInteger(base + A.SND_PTR, s.ptr) end
    writeInteger(base + A.SND_SIZE, VILE_THEME_SIZE)
  end
  unpause()
  M.swap, M.loaded = nil, nil
end

local function music_step()
  local ptr = u32(readInteger(base + A.SND_PTR) or 0)
  if M.swap then
    local size = u32(readInteger(base + A.SND_SIZE) or 0)
    -- ours: pointing at the copy, or still 0 with our size (the fill comes at the jingle's end)
    if not (ptr == FREE or (ptr == 0 and size == #theme(M.swap.stage))) then
      M.swap = nil                                   -- new scene: the game rebuilt the table
    elseif not spot_ok() then music_restore(); mark_unsafe("the copy was changed by the game")
    else return end
  end
  if M.unsafe or rd8(A.SND_MODE) ~= 1 then return end
  local stage = rd8(A.STAGE)
  if not X_PACK[stage] then return end
  if u32(readInteger(base + A.SND_SIZE) or 0) ~= VILE_THEME_SIZE then return end
  local bank = u32(readInteger(base + A.BANK_BASE + 0x80 + stage * 8) or 0)
  if bank < 0x08800000 or bank >= 0x0A000000 then return end
  local off0 = u32(readInteger(base + A.SND_OFF) or 0)
  local game_ptr = u32(bank + off0)
  if ptr ~= 0 and ptr ~= game_ptr then return end    -- 0 = before the fill (stage start)
  if not find_iso() then return end
  local t = theme(stage)
  if not t or not area_ready(stage, t) then return end
  pause()                                            -- the words change together
  if u32(readInteger(base + A.SND_PTR) or 0) == ptr then
    writeInteger(base + A.SND_OFF, u32(FREE - bank))
    if ptr ~= 0 then writeInteger(base + A.SND_PTR, FREE) end   -- mid-stage: from the next respawn
    writeInteger(base + A.SND_SIZE, #t)
    M.swap = { stage = stage, off = off0, ptr = game_ptr }
  end
  unpause()
end

local function music_text()
  local s = "X stage music in Vile stages"
  if not (X.on and rec_music.Active) then return s .. " (reads your .iso)" end
  if M.unsafe then return s .. ": OFF for this session (" .. M.unsafe .. ")" end
  if not base then return s .. ": waiting (" .. conn_msg .. ")" end
  if not M.iso then return s .. ": " .. (M.msg ~= "" and M.msg or "waiting for a Vile stage") end
  return s .. ": ON (" .. (M.iso.path:match("[^\\/]+$") or M.iso.path) .. ")"
end

---------------------------------------------------------------- overlay stream (overlay/vile_stream.js)
local stream_file = nil
local function resolve_stream_file()
  if stream_file then return end
  local path = MainForm.SaveDialog1.Filename
  if path == "" then path = MainForm.OpenDialog1.Filename end
  path = path:gsub("/", "\\")
  local dir = path:match("(.*\\)") or (os.getenv("TEMP") .. "\\")
  stream_file = dir .. "overlay\\vile_stream.js"
end

local function attr_json()
  if X.bad then return "" end
  local o = {}
  for i = 1, 3 do
    local a = X.set.info((i - 1) * 15 + R.loadout[i])
    local el = #a.elements > 0 and '"' .. table.concat(a.elements, '","') .. '"' or ""
    o[i] = string.format('{"trait":"%s","power":%d,"elements":[%s],"we":%.2f,"rate":%.1f}',
      a.trait, a.power, el, a.we, a.rate)
  end
  return '"attr":[' .. table.concat(o, ",") .. "],"
end

local function write_stream(active)
  resolve_stream_file()
  local s
  if active and R.loadout then
    s = 'window.rmState={' .. attr_json() .. string.format('"active":true,"icon":[%d,%d,%d],"interval":%d,"remaining":%d,'
      .. '"maximum":%d,"running":%s,"state":"%s","homesick":%d,"homesickMax":%d};',
      R.loadout[1], R.loadout[2], R.loadout[3], interval_ms, math.max(0, math.floor(R.remaining)),
      interval_ms, R.running and "true" or "false", tracker.in_stage and "in stage" or "out of stage",
      math.max(0, math.floor(R.homesick)), homesick_max_ms)
  elseif active then
    s = string.format('window.rmState={"active":true,"icon":null,"interval":%d,"remaining":%d,'
      .. '"maximum":%d,"running":false,"state":"waiting"};', interval_ms, interval_ms, interval_ms)
  else
    s = 'window.rmState={"active":false};'
  end
  local f = io.open(stream_file, "w") or io.open(utf8ToAnsi(stream_file), "w")   -- 2nd: a folder like "桌面"
  if f then f:write(s); f:close() end
end

local function status_text()
  if not base then return "Vile Randomizer: waiting (" .. conn_msg .. ")" end
  local bad = X.bad and "  (traits OFF: unknown values in the game, reset it: Ctrl+B)" or ""
  if not R.loadout then return "Vile Randomizer: ON [" .. version.name .. "] (waiting for a stage)" .. bad end
  local names = {}
  for i = 1, 3 do names[i] = WEAPONS[i][R.loadout[i] + 1] or "?" end
  local hs = R.homesick > 0
  return string.format("Vile Randomizer: ON [%s] %2ds%s%s  %s / %s / %s%s", version.name,
    math.ceil(math.max(0, hs and R.homesick or R.remaining) / 1000),
    hs and " Quick Homesick" or "", R.running and "" or " (paused)",
    names[1], names[2], names[3], bad)
end

---------------------------------------------------------------- main loop
local timer = createTimer(nil, false)
timer.Interval = 50
local last_tick, stream_due = nil, 0

local music_shown = nil

local function tick()
  if not rec_main.Active then return end    -- cleared by Cheat Engine 7.1, see tick_wanted
  local now = getTickCount()
  local dt = last_tick and math.min(math.max(now - last_tick, 0), 200) or 0
  last_tick = now

  local ok = connected()
  if ok then
    if not emulating() then dt = 0 end
    local st = rd8(A.STATE)
    if st then
      tracker_update(st, dt)
      randomizer_step(st, dt)
      -- every tick, also outside stages: the earlier the patch is in, the better (see ARMOR)
      if ARMOR_VULCAN then armor_sync(R.loadout and ARM_SHOT[R.loadout[1] + 1] or TRIPLE_7) end
      traits_step(now)
      fire_rate_step(st)
      arm_mode_step(st)
      if rec_tanks.Active then tanks_step() end
      if rec_give.Active then give_step() end
    end
    if rec_unlock.Active then unlock_step() end
    if rec_music.Active then music_step() end
  end
  if rec_music.Active then
    local t = music_text()
    if t ~= music_shown then rec_music.Description, music_shown = t, t end
  end

  if now >= stream_due then
    stream_due = now + 200
    write_stream(ok)
    rec_main.Description = status_text()
  end
end
timer.OnTimer = function() local ok, err = pcall(tick); if not ok then print("Vile Randomizer: " .. tostring(err)) end end

local function guarded(f) local ok, err = pcall(f); if not ok then print("Vile Randomizer: " .. tostring(err)) end end

local function later(f)                    -- not inside a record's own handler: f may open a window or untick it
  local t = createTimer(nil, false)
  t.Interval = 10
  t.OnTimer = function(s) s.Enabled = false; guarded(f) end
  t.Enabled = true
end

local function music_start()
  M.iso_tried, M.unsafe, M.swap, M.msg, music_shown = nil, nil, nil, "", nil   -- search the ISO again
  later(function() if rec_main.Active and rec_music.Active then ask_iso() end end)
end

local function music_stop()                -- slot 0 gets the game's own theme back (heard from the next music restart)
  if M.swap then guarded(function() if connected() then music_restore() end end) end
  M.swap = nil
end

local want = {}                             -- record ID -> ticked by the player or by default

rec_main.OnActivate = function(mr, before)
  if before then return true end
  want[1] = true
  math.randomseed(os.time())
  R.loadout, R.remaining, R.was_in_stage = nil, interval_ms, false
  R.homesick, R.rolled_shoulder, R.combo_held = 0, nil, true
  tracker.raw, tracker.held, tracker.in_stage = nil, 0, false
  X.on, X.next, X.bad = true, 0, false
  if rec_music.Active then music_start() end
  last_tick = nil
  timer.Enabled = true
  write_stream(true)
  return true
end

rec_main.OnDeactivate = function(mr, before)
  if before then return true end
  want[1] = nil
  timer.Enabled = false
  X.on = false
  guarded(function()
    if not connected() then return end
    tables_put(ATTR.vanilla)
    arm_mode_step(rd8(A.STATE))
    -- the armor gets its Triple 7 back (the patched code stays; with 0x27 it acts like the original)
    if ARMOR_VULCAN then armor_sync(TRIPLE_7) end
  end)
  music_stop()
  write_stream(false)
  rec_main.Description = OFF_TEXT
  rec_music.Description = music_text()
  return true
end

-- Tick = ask for a run code (left empty = a new random set), then untick itself. Works with the main row on or off.
rec_code.OnActivate = function(mr, before)
  if before then return true end
  local s = inputQuery("Vile Randomizer", "Run code (1-" .. ATTR.MAX_CODE .. "), or leave it empty for a new random set:", "")
  local n, note = tonumber(s or ""), nil
  if s and s:match("^%s*$") then new_set()
  elseif n and n % 1 == 0 and n >= 1 and n <= ATTR.MAX_CODE then new_set(math.floor(n))
  elseif s then note = "; not a run code: " .. s:sub(1, 20) end
  rec_code.Description = code_text(note)
  later(function() rec_code.Active = false end)
  return true
end

rec_music.OnActivate = function(mr, before)
  if before then return true end
  want[5] = true
  M.asked = nil
  if X.on then music_start() end
  return true
end

rec_music.OnDeactivate = function(mr, before)
  if before then return true end
  want[5] = nil
  music_stop()
  rec_music.Description = music_text()
  return true
end

for _, r in ipairs({ rec_tanks, rec_unlock, rec_give }) do
  r.OnActivate = function(mr, before) if not before then want[mr.ID] = true end return true end
  r.OnDeactivate = function(mr, before) if not before then want[mr.ID] = nil end return true end
end

-- Keep the "psp" symbol (used by the monitor entries) registered whenever PPSSPP is attached.
local attach_timer = createTimer(nil, true)
attach_timer.Interval = 1000
-- Attaching to a new process makes Cheat Engine 7.1 clear every tick without calling the handlers above:
-- put back what was ticked (`want`, kept by the handlers), the main row last.
local function tick_wanted()
  for _, r in ipairs({ rec_music, rec_tanks, rec_unlock, rec_give, rec_main }) do
    if want[r.ID] and not r.Active then r.Active = true end
  end
end
local attached = nil
attach_timer.OnTimer = function()
  local opened = getOpenedProcessID() or 0
  if opened ~= 0 and opened ~= attached then attached = opened; tick_wanted() end
  pcall(connected)
end

rec_main.Description = OFF_TEXT
rec_music.Description = music_text()
new_set()
rec_code.Description = code_text()
for _, r in ipairs({ rec_music, rec_tanks, rec_unlock }) do want[r.ID] = true end   -- options that start ticked
tick_wanted()
getAutoAttachList().add("PPSSPPWindows64.exe")

-- Tested with Cheat Engine 7.1 and 7.7. Older: say so, but don't block. (7.05: getCEVersion() is a float.)
local ce = getCEVersion and getCEVersion() or 0
if ce < 7.05 then
  print(string.format("Vile Randomizer: this Cheat Engine (%.1f) is older than the versions tested (7.1 and 7.7). "
    .. "If something doesn't work, please update it: https://www.cheatengine.org/", ce))
end
