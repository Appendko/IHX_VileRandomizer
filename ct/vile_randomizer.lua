--[[ IHX Vile Weapon Randomizer — Cheat Engine table script
Game: Rockman X: Irregular Hunter X (ULJM05043 v1.02) or Mega Man Maverick Hunter X
(ULUS10068 v1.01) in PPSSPP (64-bit, Windows); the version is detected from the running game.
Port of tools/randomizer.py, tools/tank_refill.py and tools/hp_lock.py. Addresses: docs/memory_map.md.
Source of the table's Lua script: ct/vile_randomizer.lua; build the .CT with tools/build_ct.py.
]]

---------------------------------------------------------------- settings
local INTERVAL_S = 30   -- seconds of actual play between rolls
local ENERGY_MAX = 32   -- keep the weapon-energy max at least this high while playing (0 = don't touch)
local ROLL_ON_STAGE_START = true
local HOMESICK_S = 10   -- L+R during play: Quick Homesick on the shoulder for this many seconds (0 = off)
local ARMOR_VULCAN = true -- the Ride Armor's vulcan fires the rolled arm weapon (false = always Triple 7)

---------------------------------------------------------------- constants
-- Supported versions (PPSSPP game ID). US data addresses = JP + 0x680, except player HP
-- (+0x314 in the US player object instead of +0x30C). tools/versions.py, docs/memory_map.md 5b.
local VERSIONS = {
  ["ULJM05043_1.02"] = { name = "JP", shift = 0,     hp = 0x08A3262C, code = 0 },
  ["ULUS10068_1.01"] = { name = "US", shift = 0x680, hp = 0x08A32CB4, code = 0x714 },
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
  HUD_EN_LEN   = 0x08A31D82, -- u16 HUD energy bar length (drawing only)
  ACTION       = 0x08A32345, -- u8 Vile's action; 0x1A = firing the leg weapon
  PAD_HELD     = 0x08A31870, -- u32 buttons held (PSP bits: SELECT 0x1, L 0x100, R 0x200, ...)
}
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
  version = v
end
use_version(VERSIONS["ULJM05043_1.02"])
local PAD_COMBO = 0x0300     -- L + R: unassigned in the game's default key config
local QUICK_HOMESICK = 11    -- shoulder #11
local ACT_LEG_FIRING = 0x1A  -- a flamethrower stays here while its flame lasts
local ST_READY, ST_PLAY, ST_12 = 2, 3, 12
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
local rec_main  = al.getMemoryRecordByID(1)   -- randomizer (Ctrl+A)
local rec_tanks = al.getMemoryRecordByID(2)   -- sub-tank refill
local rec_hp    = al.getMemoryRecordByID(3)   -- keep HP full
local rec_give  = al.getMemoryRecordByID(4)   -- give the items that need Quick Homesick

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
  if tracker.in_stage then return end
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
-- Given out of a stage only, each at most once. The game applies the life-up at the next stage start.
local SPARK_LIFEUP, KUWANGER_TANK = 0x80, 0x08
local function give_step()
  if tracker.in_stage then return end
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

local function hp_step(st)
  if st ~= ST_PLAY then return end
  local hp, hp_max = readInteger(base + A.HP), rd8(A.HP_MAX)   -- never above the HP max
  if hp and hp_max and hp_max <= 32 and hp > 0 and hp < hp_max then writeInteger(base + A.HP, hp_max) end
end

---------------------------------------------------------------- overlay stream (overlay/vile_stream.js)
local stream_file = nil
local function resolve_stream_file()
  if stream_file then return end
  local path = MainForm.SaveDialog1.Filename
  if path == "" then path = MainForm.OpenDialog1.Filename end
  local dir = path:match("(.*\\)") or (os.getenv("TEMP") .. "\\")
  stream_file = dir .. "overlay\\vile_stream.js"
end

local function write_stream(active)
  resolve_stream_file()
  local s
  if active and R.loadout then
    s = string.format('window.rmState={"active":true,"icon":[%d,%d,%d],"interval":%d,"remaining":%d,'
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
  local f = io.open(stream_file, "w")
  if f then f:write(s); f:close() end
end

local function status_text()
  if not base then return "Vile Randomizer: waiting (" .. conn_msg .. ")" end
  if not R.loadout then return "Vile Randomizer: ON [" .. version.name .. "] (waiting for a stage)" end
  local names = {}
  for i = 1, 3 do names[i] = WEAPONS[i][R.loadout[i] + 1] or "?" end
  local hs = R.homesick > 0
  return string.format("Vile Randomizer: ON [%s] %2ds%s%s  %s / %s / %s", version.name,
    math.ceil(math.max(0, hs and R.homesick or R.remaining) / 1000),
    hs and " Quick Homesick" or "", R.running and "" or " (paused)",
    names[1], names[2], names[3])
end

---------------------------------------------------------------- main loop
local timer = createTimer(nil, false)
timer.Interval = 50
local last_tick, stream_due = nil, 0

local function any_active() return rec_main.Active or rec_tanks.Active or rec_hp.Active or rec_give.Active end

local function tick()
  local now = getTickCount()
  local dt = last_tick and math.min(math.max(now - last_tick, 0), 200) or 0
  last_tick = now

  local ok = connected()
  if ok then
    if not emulating() then dt = 0 end
    local st = rd8(A.STATE)
    if st then
      tracker_update(st, dt)
      if rec_main.Active then
        randomizer_step(st, dt)
        -- every tick, also outside stages: the earlier the patch is in, the better (see ARMOR)
        if ARMOR_VULCAN then armor_sync(R.loadout and ARM_SHOT[R.loadout[1] + 1] or TRIPLE_7) end
      end
      if rec_tanks.Active then tanks_step() end
      if rec_hp.Active then hp_step(st) end
      if rec_give.Active then give_step() end
    end
  end

  if rec_main.Active and now >= stream_due then
    stream_due = now + 200
    write_stream(ok)
    rec_main.Description = status_text()
  end
end
timer.OnTimer = function() local ok, err = pcall(tick); if not ok then print("Vile Randomizer: " .. tostring(err)) end end

local function update_timer()
  if any_active() then
    last_tick = nil
    timer.Enabled = true
  else
    timer.Enabled = false
  end
end

rec_main.OnActivate = function(mr, before)
  if before then return true end
  math.randomseed(os.time())
  R.loadout, R.remaining, R.was_in_stage = nil, interval_ms, false
  R.homesick, R.rolled_shoulder, R.combo_held = 0, nil, true
  tracker.raw, tracker.held, tracker.in_stage = nil, 0, false
  update_timer()
  write_stream(true)
  return true
end

rec_main.OnDeactivate = function(mr, before)
  if before then return true end
  -- the armor gets its Triple 7 back (the patched code stays; with 0x27 it acts like the original)
  if ARMOR_VULCAN then pcall(function() if connected() then armor_sync(TRIPLE_7) end end) end
  update_timer()
  write_stream(false)
  rec_main.Description = OFF_TEXT
  return true
end

for _, r in ipairs({ rec_tanks, rec_hp, rec_give }) do
  r.OnActivate = function(mr, before) if not before then update_timer() end return true end
  r.OnDeactivate = function(mr, before) if not before then update_timer() end return true end
end

-- Keep the "psp" symbol (used by the monitor entries) registered whenever PPSSPP is attached.
local attach_timer = createTimer(nil, true)
attach_timer.Interval = 1000
attach_timer.OnTimer = function() pcall(connected) end

rec_main.Description = OFF_TEXT
getAutoAttachList().add("PPSSPPWindows64.exe")
