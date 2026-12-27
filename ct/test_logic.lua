-- Offline test of ct/vile_randomizer.lua with a fake Cheat Engine API and simulated PSP memory.
-- Run from the repo root:  lua ct/test_logic.lua
local BASE = 0x7F0000000000          -- fake host address of PSP address 0
local mem = {}                       -- host address -> byte
local now = 1000                     -- fake getTickCount()
local emu_running = 1                -- WM_GET_EMULATION_STATE answer
local tmpdir = os.getenv("TEMP") or "."

local opened_pid = 1234
local function rec(id)
  local v = { Active = false }
  return setmetatable({ ID = id, silent_off = function() v.Active = false end, Description = "" }, {
    __index = function(_, k) if k == "Active" then return v.Active end end,
    __newindex = function(t, k, x)
      if k ~= "Active" then rawset(t, k, x); return end
      if v.Active == x then return end
      local h = x and rawget(t, "OnActivate") or (not x and rawget(t, "OnDeactivate"))
      if h then h(t, true) end
      v.Active = x
      if h then h(t, false) end
    end })
end
local answer                                    -- what the player types in the run code box
function inputQuery() return answer end
local IDS = { 1, 2, 4, 5, 7, 8 }
local records = {}
for _, i in ipairs(IDS) do records[i] = rec(i) end
local timers = {}

function getAddressList() return { getMemoryRecordByID = function(id) return records[id] end } end
function createTimer(owner, enabled) local t = { Enabled = enabled, Interval = 1000 }; timers[#timers + 1] = t; return t end
function getOpenedProcessID() return opened_pid end
function findWindow(cls) return cls == "PPSSPPWnd" and 42 or 0 end
function getWindowProcessID(h) return h == 42 and 1234 or 0 end
local id = "ULJM05043_1.02"
function sendMessage(h, msg, w, l)
  if msg == 0xB118 then return l == 0 and (BASE & 0xFFFFFFFF) or (BASE >> 32) end
  if msg == 0xB119 then return emu_running end
  if msg == 0xB11A then
    local v = 0
    for b = 0, 3 do local c = id:byte(w * 4 + b + 1) or 0; v = v | (c << (8 * b)) end
    return v
  end
  return 0
end
local symbols = {}
function registerSymbol(n, a) symbols[n] = a end
function readBytes(a, n, astable)
  local t = {}
  for i = 0, n - 1 do t[i + 1] = mem[a + i] or 0 end
  return t
end
function writeBytes(a, t) for i, v in ipairs(t) do mem[a + i - 1] = v end end
function readInteger(a) local t = readBytes(a, 4); return t[1] | t[2] << 8 | t[3] << 16 | t[4] << 24 end
function writeInteger(a, v) writeBytes(a, { v & 255, v >> 8 & 255, v >> 16 & 255, v >> 24 & 255 }) end
function getTickCount() return now end
MainForm = { SaveDialog1 = { Filename = "" }, OpenDialog1 = { Filename = tmpdir:gsub("\\", "/") .. "/fake/IHX.CT" } }
function getAutoAttachList() return { add = function() end } end
function ansiToUtf8(s) return s end
function utf8ToAnsi(s) return s end
local stream_files = {}                         -- UTF-8 path -> real path
local stream_missing = {}                       -- missing files that were opened: fatal in Cheat Engine 7.1
function getFileList(dir, name, sub)
  assert(sub == false)
  for path in pairs(stream_files) do if path:gsub("/", "\\") == dir .. name then return { path } end end
  return {}
end
function createFileStream(path)                 -- like Cheat Engine's: opens what io.open can't
  if not stream_files[path] then stream_missing[#stream_missing + 1] = path end
  local f = assert(io.open(assert(stream_files[path], "no such file"), "rb"))
  local size = f:seek("end")
  return setmetatable({ destroy = function() f:close() end,
      read = function(n) return { (f:read(n) or ""):byte(1, -1) } end },
    { __index = function(_, k) if k == "Size" then return size end end,
      __newindex = function(_, k, v) assert(k == "Position"); f:seek("set", v) end })
end
local dialog_answer, dialogs = nil, 0
function createOpenDialog()
  return { execute = function(s) dialogs = dialogs + 1; return dialog_answer ~= nil end, destroy = function() end,
           FileName = dialog_answer }
end
local paused = 0
function pause() paused = paused + 1 end
function unpause() end
-- fake portable PPSSPP: exe + memstick/PSP/SYSTEM/ppsspp.ini listing the real ISOs
local fake_exe_dir = tmpdir .. "\\fakeppsspp\\"
function enumModules() return { { Name = "PPSSPPWindows64.exe", PathToFile = fake_exe_dir .. "PPSSPPWindows64.exe" } } end

-- PSP-side helpers
local function p(a) return BASE + a end
local function set8(a, v) mem[p(a)] = v end
local function get(a, n) return readBytes(p(a), n) end
local function hex(t) local s = {} for i, v in ipairs(t) do s[i] = string.format("%02x", v) end return table.concat(s, " ") end

os.execute('mkdir "' .. tmpdir .. '\\fake\\overlay" 2>nul')
-- Cheat Engine version warning: loads everywhere, warns only below 7.1
local version_msgs, real_print = {}, print
for _, v in ipairs({ 6.8, 7.0, 7.0999999, 7.7 }) do
  local said = ""
  print = function(s) said = said .. tostring(s) end
  function getCEVersion() return v end
  dofile("ct/vile_randomizer.lua")
  version_msgs[#version_msgs + 1] = said
end
print = real_print
timers, symbols = {}, {}
for _, i in ipairs(IDS) do records[i] = rec(i) end
dofile("ct/vile_randomizer.lua")
local main_timer = timers[1]

local function run(seconds)       -- advance time, firing the 50 ms timer
  for _ = 1, math.floor(seconds * 20) do
    now = now + 50
    if main_timer.Enabled then main_timer.OnTimer() end
    for _, t in ipairs(timers) do if t ~= main_timer and t.Enabled and t.Interval < 1000 then t.OnTimer(t) end end
  end
end
local function activate(r) r.Active = true end

local fails = 0
local function check(cond, msg) print((cond and "PASS " or "FAIL ") .. msg); if not cond then fails = fails + 1 end end

-- initial game: playing, loadout 0 0 0, energy max 8, tanks 06 00 00 ff, HP 32
set8(0x08A271D0, 3); writeBytes(p(0x08A3267A), { 0, 0, 0 }); writeBytes(p(0x08A271B7), { 0, 0, 0 })
set8(0x08A32680, 8); writeBytes(p(0x08A271AC), { 6, 0, 0, 0xFF }); writeInteger(p(0x08A3262C), 32); set8(0x08A3267F, 32)

-- music loaded (size of slot 0): the stage select / equip screen has its own
local function music(menu) writeInteger(p(0x089F208C), menu and 0x3C270 or 0xC6590) end
music(false)

-- Ride Armor code (original words)
local function armor_init(sh)
  writeInteger(p(0x08942CC0 + sh), 0); writeInteger(p(0x08942CF8 + sh), 0x34040006)
  writeInteger(p(0x08942D00 + sh), 0x34050027); writeInteger(p(0x08942D28 + sh), 0x34060027)
end
local ARM_SHOT = { 0x23, 0x24, 0x25, 0x26, 0x27, 0x22, 0x31, 0x32, 0x33, 0x34, 0x28, 0x29, 0x2A, 0x2B, 0x2C }
local function armor_ok(sh, arm)
  return readInteger(p(0x08942CC0 + sh)) == (0x34000000 | ARM_SHOT[arm + 1])
     and readInteger(p(0x08942CF8 + sh)) == 0x93E5FFCC and readInteger(p(0x08942D00 + sh)) == 0x34040006
     and readInteger(p(0x08942D28 + sh)) == 0x93E6FFA4
end
armor_init(0)

check(records[2].Active and records[5].Active and records[8].Active, "table opened: music, refill and unlock are ticked")
check(not records[1].Active and not records[4].Active and not records[7].Active, "table opened: main row, item gift and run code are not")
do                                     -- Cheat Engine 7.1 clears all ticks, silently, when it attaches
  local keep_r, keep_t, attach = records, timers, nil
  records, timers, opened_pid = {}, {}, 0
  for _, i in ipairs(IDS) do records[i] = rec(i) end
  dofile("ct/vile_randomizer.lua")
  for _, t in ipairs(timers) do if t.Enabled and t.Interval == 1000 then attach = t end end
  local function drop() for _, i in ipairs(IDS) do records[i].silent_off() end end
  local function on() local t = {} for _, i in ipairs(IDS) do if records[i].Active then t[#t + 1] = i end end return table.concat(t, " ") end
  attach.OnTimer(attach); drop(); opened_pid = 1234; attach.OnTimer(attach)
  check(on() == "2 5 8", "CE 7.1: default ticks back after attaching: " .. on())
  records[2].Active = false; records[4].Active = true; records[1].Active = true; attach.OnTimer(attach)
  check(on() == "1 4 5 8", "CE 7.1: the player's own choice is left alone: " .. on())
  drop(); opened_pid = 1235; attach.OnTimer(attach)
  check(on() == "1 4 5 8", "CE 7.1: the same ticks after attaching to a new PPSSPP: " .. on())
  records[1].Active = false
  records, timers, opened_pid = keep_r, keep_t, 1234
  writeBytes(p(0x08A271AC), { 6, 0, 0, 0xFF })
end
music(true); set8(0x08A271D0, 9); run(2)
check(get(0x08A31D00, 1)[1] == 0 and hex(get(0x08A271AC, 4)) == "06 00 00 ff" and get(0x089AEFF0, 1)[1] == 0,
  "options ticked, main row off: nothing written")
music(false); set8(0x08A271D0, 3)
records[5].Active = false; records[8].Active = false       -- their own tests are further down
activate(records[1])
run(0.2)
check(symbols.psp == BASE, "psp symbol registered at the PPSSPP base")
local first = get(0x08A3267A, 3)
check(hex(first) ~= "00 00 00", "roll on start (mid-stage counts as stage entry): " .. hex(first))
check(hex(get(0x08A271B7, 3)) == hex(first), "save copy written too")
check(get(0x08A32680, 1)[1] == 32, "energy max raised to 32")
check(hex(get(0x08A31D82, 2)) == "20 00", "HUD energy bar lengthened to 32")
check(records[1].Description:find("Vile Randomizer: ON") ~= nil, "status: " .. records[1].Description)

check(armor_ok(0, first[1]), "armor: patched, data = shot type of arm " .. first[1])
run(29)
check(hex(get(0x08A3267A, 3)) == hex(first), "no roll before 30 s")
run(1.5)
local second = get(0x08A3267A, 3)
check(armor_ok(0, second[1]), "armor: data follows the roll to arm " .. second[1])
armor_init(0); run(0.1)   -- a savestate load put the original code back
check(armor_ok(0, second[1]), "armor: patched again after the code reverted")
writeInteger(p(0x08942D28), 0x12345678); writeInteger(p(0x08942CC0), 0); run(0.1)
check(readInteger(p(0x08942CC0)) == 0 and readInteger(p(0x08942D28)) == 0x12345678, "armor: unexpected code left alone")
armor_init(0); run(0.1)
local second = get(0x08A3267A, 3)
check(hex(second) ~= hex(first), "roll after 30 s of play: " .. hex(second))
check(second[1] ~= first[1] and second[2] ~= first[2] and second[3] ~= first[3],
  "every slot gets a new weapon: " .. hex(first) .. " -> " .. hex(second))

-- in-game pause (state 5) for 40 s: no roll
set8(0x08A271D0, 5); run(40); set8(0x08A271D0, 3); run(0.2)
check(hex(get(0x08A3267A, 3)) == hex(second), "in-game pause freezes the timer")
-- PPSSPP pause (emulation state 0) for 40 s while state stays 3
emu_running = 0; run(40); emu_running = 1; run(0.2)
check(hex(get(0x08A3267A, 3)) == hex(second), "PPSSPP pause freezes the timer")
check(records[1].Description:find("paused") == nil, "status not paused after resume")

-- savestate load puts another loadout in: rewritten
writeBytes(p(0x08A3267A), { 6, 12, 14 }); run(0.2)
check(hex(get(0x08A3267A, 3)) == hex(second), "foreign loadout rewritten")
-- fire mode of the arm weapon (hold / tap) follows the live weapon
local ARM_MODE = { 0, 0, 0, 0, 0, 4, 4, 4, 4, 4, 3, 3, 3, 3, 3 }
local function mode_ok() return get(0x08A326F7, 1)[1] == ARM_MODE[get(0x08A3267A, 1)[1] + 1] end
set8(0x08A326F7, 9); run(0.1)
check(mode_ok(), "arm fire mode written")

-- death + respawn (8 -> 12 for 0.05 s -> 2 -> 3): no roll, no tank refill
set8(0x08A271D0, 8); run(4); set8(0x08A271D0, 12); run(0.05); set8(0x08A271D0, 2); run(2); set8(0x08A271D0, 3); run(0.2)
check(hex(get(0x08A3267A, 3)) == hex(second), "respawn: no extra roll")
check(hex(get(0x08A271AC, 4)) == "06 00 00 ff", "respawn: tanks untouched")

-- game over -> stage select (12 held 3 s): tanks refilled, owned only
set8(0x08A271D0, 8); run(4); set8(0x08A271D0, 12); run(3)
check(hex(get(0x08A271AC, 4)) == "06 00 00 ff", "title after a game over (also 12): tanks untouched")
music(true); run(0.1)
check(hex(get(0x08A271AC, 4)) == "20 20 20 ff", "stage select: owned tanks filled, not-owned kept")
-- next stage: 12 -> 2 -> 3: fresh roll
music(false)
set8(0x08A271D0, 2); run(0.1)
local third = get(0x08A3267A, 3)
check(hex(third) ~= hex(second), "new stage: fresh roll " .. hex(third))

-- no slot ever repeats its weapon (50 rolls)
set8(0x08A271D0, 3)
local repeats, prev = 0, third
for _ = 1, 50 do
  run(30.1)
  local cur = get(0x08A3267A, 3)
  for i = 1, 3 do if cur[i] == prev[i] then repeats = repeats + 1 end end
  if not mode_ok() then repeats = repeats + 100 end
  prev = cur
end
check(repeats == 0, "50 rolls: no slot kept its weapon, fire mode right (" .. repeats .. " repeats)")

-- leg weapon firing (action 0x1A): the roll waits until it stops
local before_fire = get(0x08A3267A, 3)
set8(0x08A32345, 0x1A); run(29.5)
check(hex(get(0x08A3267A, 3)) == hex(before_fire), "no roll before 30 s (firing)")
run(5)
check(hex(get(0x08A3267A, 3)) == hex(before_fire), "roll waits while the leg weapon fires")
set8(0x08A32345, 0x01); run(0.1)
check(hex(get(0x08A3267A, 3)) ~= hex(before_fire), "roll right after the leg weapon stops")

-- L+R Quick Homesick: shoulder #11 for 10 s of play, the roll timer waits, then the shoulder comes back
local function pad(v) writeInteger(p(0x08A31870), v) end
local lo = get(0x08A3267A, 3)
while lo[2] == 11 do run(30.1); lo = get(0x08A3267A, 3) end   -- need a rolled shoulder other than #11
run(5)                                                         -- about 25 s left on the roll timer
pad(0x0100); run(0.2); pad(0); run(0.1)
check(hex(get(0x08A3267A, 3)) == hex(lo), "L alone: nothing")
pad(0x0300); run(0.1)
local hs = get(0x08A3267A, 3)
check(hs[1] == lo[1] and hs[2] == 11 and hs[3] == lo[3], "L+R: shoulder -> Quick Homesick " .. hex(hs))
check(hex(get(0x08A271B7, 3)) == hex(hs), "L+R: save copy too (a death keeps it)")
run(2); pad(0); run(0.1)
check(records[1].Description:find("Quick Homesick") ~= nil, "status: " .. records[1].Description)
local f = io.open(tmpdir .. "\\fake\\overlay\\vile_stream.js"); local sj = f and f:read("a"); if f then f:close() end
check(sj and sj:find('"homesick":[1-9]') ~= nil and sj:find('"homesickMax":10000') ~= nil, "stream: homesick countdown")
set8(0x08A271D0, 5); run(20); set8(0x08A271D0, 3); run(0.1)
check(get(0x08A3267A, 3)[2] == 11, "in-game pause freezes the Quick Homesick buffer")
pad(0x0300); run(0.2); pad(0)
run(7.3)
check(get(0x08A3267A, 3)[2] == 11, "still Quick Homesick at 9.9 s (second L+R ignored)")
run(0.3)
check(hex(get(0x08A3267A, 3)) == hex(lo), "after 10 s: rolled shoulder back " .. hex(get(0x08A3267A, 3)))
run(24)
check(hex(get(0x08A3267A, 3)) == hex(lo), "roll timer waited: no roll yet")
run(1.5)
local after = get(0x08A3267A, 3)
check(after[1] ~= lo[1] and after[2] ~= lo[2] and after[3] ~= lo[3], "roll after the remaining 25 s " .. hex(after))
-- L+R held in a menu, then back to play: needs a fresh press
lo = after
while lo[2] == 11 do run(30.1); lo = get(0x08A3267A, 3) end
set8(0x08A271D0, 5); pad(0x0300); run(0.5); set8(0x08A271D0, 3); run(0.5)
check(get(0x08A3267A, 3)[2] == lo[2], "L+R held through a menu: no trigger")
pad(0); run(0.1); pad(0x0300); run(0.1); pad(0)
check(get(0x08A3267A, 3)[2] == 11, "fresh L+R after the menu: Quick Homesick")
-- leaving the stage during the buffer gives the rolled shoulder back to the save copy
set8(0x08A271D0, 12); run(3)
check(get(0x08A271B7, 3)[2] == lo[2], "left the stage: save copy has the rolled shoulder again")

-- story cutscene (9): no refill
set8(0x08A271D0, 3); writeBytes(p(0x08A271AC), { 6, 0, 0, 0xFF }); run(1)
set8(0x08A271D0, 9); run(20); check(hex(get(0x08A271AC, 4)) == "06 00 00 ff", "cutscene: tanks untouched")
-- the real stage select has state 9 after clearing a stage, 0 after loading a save, 12 after a game over (11 seen in X mode)
for _, st in ipairs({ 9, 0, 12, 11 }) do
  music(false); writeBytes(p(0x08A271AC), { 6, 0, 0, 0xFF }); set8(0x08A271D0, st); run(3)
  check(hex(get(0x08A271AC, 4)) == "06 00 00 ff", "state " .. st .. " without the menu music: tanks untouched")
  music(true); run(0.1)
  check(hex(get(0x08A271AC, 4)) == "20 20 20 ff", "stage select with state " .. st .. ": tanks filled")
end
music(false)
-- the stage select's own screen fade (2 frames) is enough too; no other fade length is
local function fade(n) writeBytes(p(0x08A31CF6), { n & 0xFF, n >> 8 }) end
for _, n in ipairs({ 1, 6, 30, 60, 0x102 }) do
  writeBytes(p(0x08A271AC), { 6, 0, 0, 0xFF }); fade(n); run(1)
  check(hex(get(0x08A271AC, 4)) == "06 00 00 ff", "fade " .. n .. ", no menu music: tanks untouched")
end
fade(2); run(0.1)
check(hex(get(0x08A271AC, 4)) == "20 20 20 ff", "stage select's fade, no menu music: tanks filled")
fade(30)

-- give items: nothing in a stage; at stage select: Spark life-up bit + Kuwanger sub-tank, once
activate(records[4])
set8(0x08A271D0, 3); writeBytes(p(0x08A271B4), { 0x02, 0x04 }); writeBytes(p(0x08A271AC), { 0x20, 0xFF, 0xFF, 0xFF }); run(1)
check(hex(get(0x08A271B4, 2)) == "02 04" and hex(get(0x08A271AC, 4)) == "20 ff ff ff", "give items: nothing given in a stage")
set8(0x08A271D0, 9); run(5)
check(hex(get(0x08A271B4, 2)) == "02 04" and hex(get(0x08A271AC, 4)) == "20 ff ff ff", "give items: nothing given in a cutscene")
music(true); run(0.1)
check(hex(get(0x08A271B4, 2)) == "82 0c", "give items: Spark life-up + Kuwanger sub-tank bits " .. hex(get(0x08A271B4, 2)))
check(hex(get(0x08A271AC, 4)) == "20 20 ff ff", "give items: next free sub-tank slot filled " .. hex(get(0x08A271AC, 4)))
run(3)
check(hex(get(0x08A271AC, 4)) == "20 20 ff ff", "give items: only once")
music(false)

-- stream file
local f = io.open(tmpdir .. "\\fake\\overlay\\vile_stream.js"); local s = f and f:read("a"); if f then f:close() end
check(s and s:find('"active":true') ~= nil, "stream file written: " .. tostring(s))


local V = dofile("ct/attr_vanilla.lua")
local ATTR = dofile("ct/attributes.lua")
local function str(a, n) return string.char(table.unpack(get(a, n))) end
local function traits_test(name, data, bank)
  local WE, DMG, DELAY = 0x089AEFF0 + bank, 0x089ADBC0 + bank, 0x089AF118 + bank
  local function put(a, s) writeBytes(p(a), { s:byte(1, -1) }) end
  local function load(s)
    put(WE, s.we); put(DELAY, s.delay)
    for r = 1, 22 do put(DMG + (r - 1) * 146 + 50, s.rows[r]) end
  end
  local function holds(s)
    if str(WE, 216) ~= s.we or str(DELAY, 15) ~= s.delay then return false end
    for r = 1, 22 do if str(DMG + (r - 1) * 146 + 50, 90) ~= s.rows[r] then return false end end
    return true
  end
  for a = DMG, DMG + 22 * 146 - 1 do set8(a, 0xEE) end        -- other columns must stay 0xEE
  load(ATTR.vanilla)
  answer = "48213"; activate(records[7]); run(0.2)
  check(holds(ATTR.vanilla) and not records[1].Active, name .. ": run code chosen while the main row is off: not written yet")
  for _, t in ipairs(timers) do if t.Enabled and t.Interval == 10 then t.OnTimer(t) end end
  check(not records[7].Active, name .. ": the run code row unticks itself")
  check(records[7].Description:find("run 48213", 1, true) ~= nil, name .. ": row shows the code")
  activate(records[1]); run(0.2)
  check(holds(ATTR.new(48213)), name .. ": main row on: run code 48213 written")
  local clean = true
  for r = 0, 21 do
    for c = 0, 72 do if (c < 25 or c > 69) and get(DMG + r * 146 + c * 2, 1)[1] ~= 0xEE then clean = false end end
  end
  check(clean, name .. ": other columns untouched")
  load(ATTR.vanilla); run(1.2)
  check(holds(ATTR.new(48213)), name .. ": rewritten after a savestate load")
  records[1].Active = false
  check(holds(ATTR.vanilla), name .. ": main row off restores the original tables")
  activate(records[1]); run(0.2)
  check(holds(ATTR.new(48213)), name .. ": off and on again keeps the same set")
  answer = ""; activate(records[7]); run(0.2)
  local code = tonumber(records[7].Description:match("run (%d+)"))
  check(code and code ~= 48213 and holds(ATTR.new(code)), name .. ": empty box = new random set while running, " .. tostring(code))
  for _, bad in ipairs({ "0", "abc", "1.5", false }) do
    answer = bad or nil; activate(records[7]); run(0.2)
    check(holds(ATTR.new(code)) and not records[7].Active, name .. ": set kept after " .. (bad or "Cancel"))
  end
  records[1].Active = false
  set8(WE, 0x77); activate(records[1]); run(0.4)
  check(records[1].Description:find("traits OFF") ~= nil and get(WE, 1)[1] == 0x77, name .. ": unknown tables left alone")
  records[1].Active = false; load(ATTR.vanilla)

  -- fire rate: a faster shoulder weapon gets speed 3, a flamethrower never changes
  answer = "48213"; activate(records[7]); activate(records[1]); run(0.2)
  local s, fast = ATTR.new(48213), nil
  for w = 0, 14 do if s.rate(15 + w)[1] == 2 then fast = w; break end end
  set8(0x08A271D0 + data, 3); run(0.2)                       -- the roll at the stage start comes before our loadout
  -- keep the loadout we set: give the script's own copy the same values
  local function keep(lo)
    for k = 1, 60 do
      local n, R = debug.getupvalue(records[1].OnActivate, k)
      if n == "R" then R.loadout, R.remaining = { lo[1], lo[2], lo[3] }, 30000; return end
    end
    error("R not found")
  end
  local function fire(act, step, speed, lo)
    writeBytes(p(0x08A3267A + data), lo); writeBytes(p(0x08A271B7 + data), lo); keep(lo)
    writeBytes(p(0x08A32345 + data), { act, step }); set8(0x08A323FF + data, speed); run(0.05)
    return get(0x08A323FF + data, 1)[1]
  end
  check(fire(0x19, 3, 1, { 0, fast, 0 }) == 3, name .. ": faster shoulder animation")
  check(fire(0x1A, 3, 1, { 0, 0, 12 }) == 1, name .. ": flamethrower left alone")
  check(fire(0x07, 3, 1, { 0, fast, 0 }) == 1, name .. ": other actions left alone")
  writeBytes(p(0x08A32345 + data), { 1, 1 })

  -- a faster arm weapon fires while held, untick gives its mode back
  local quick
  for w = 5, 14 do if s.rate(w)[1] > 1 then quick = w; break end end
  if quick then
    writeBytes(p(0x08A3267A + data), { quick, 0, 0 }); keep({ quick, 0, 0 }); set8(0x08A326F7 + data, 4); run(0.1)
    check(get(0x08A326F7 + data, 1)[1] == 0, name .. ": faster arm weapon #" .. quick .. " fires while held")
  end
  -- overlay stream
  local function stream() local f = io.open(tmpdir .. "\\fake\\overlay\\vile_stream.js"); local t = f:read("a"); f:close(); return t end
  run(0.5)
  check(stream():find('"attr":%[{"trait":"%a+","power":%d+,"elements":%[') ~= nil, name .. ": stream has the traits")
  local arm = get(0x08A3267A + data, 1)[1]
  records[1].Active = false
  check(stream():find("attr") == nil, name .. ": no traits in the stream after unticking")
  check(get(0x08A326F7 + data, 1)[1] == ARM_MODE[arm + 1], name .. ": original fire mode back")
end
records[1].Active, records[4].Active = false, false
traits_test("JP", 0, 0)

-- US version (ULUS10068 v1.01): same PPSSPP process, another ISO; data = JP + 0x680, HP at 0x08A32CB4
local U = 0x680
id = "ULUS10068_1.01"
mem = {}
set8(0x08A271D0 + U, 3); writeBytes(p(0x08A3267A + U), { 0, 0, 0 }); writeBytes(p(0x08A271B7 + U), { 0, 0, 0 })
set8(0x08A32680 + U, 8); writeInteger(p(0x08A32CB4), 10); set8(0x08A3267F + U, 32)
armor_init(0x714)
activate(records[1])
run(1.5)
check(symbols.psp_d == BASE + U and symbols.psp_hp == BASE + 0x08A32CB4, "US: monitor symbols psp_d / psp_hp")
check(get(0x08A32680 + U, 1)[1] == 32, "US: energy max raised at JP+0x680")
check(records[1].Description:find("%[US%]") ~= nil, "US: status shows [US]: " .. records[1].Description)
local u0 = hex(get(0x08A3267A + U, 3))
run(30.1)
check(hex(get(0x08A3267A + U, 3)) ~= u0 and hex(get(0x08A3267A + U, 3)) == hex(get(0x08A271B7 + U, 3)), "US: timer roll writes runtime + save copy " .. hex(get(0x08A3267A + U, 3)))
check(hex(get(0x08A3267A, 3)) == "00 00 00", "US: JP addresses untouched")
check(armor_ok(0x714, get(0x08A3267A + U, 1)[1]), "US: armor patched at JP + 0x714")
check(readInteger(p(0x08942D00)) == 0, "US: nothing written at the JP armor address")
records[1].Active = false
check(readInteger(p(0x08942CC0 + 0x714)) == 0x34000027, "US: stop gives the armor Triple 7 back")
traits_test("US", 0x680, 0x670)
activate(records[1]); run(0.1)

-- X stage music (record 5) ---------------------------------------------------------------
local ROOT = (io.popen("cd"):read("l")):gsub("\\", "/")
os.execute('mkdir "' .. fake_exe_dir .. 'memstick\\PSP\\SYSTEM" 2>nul')
-- an ISO patched with a Vile music fix, if you have one (set IHX_PATCHED_ISO): listed first, must be skipped
local PATCHED_ISO = os.getenv("IHX_PATCHED_ISO") or "C:/missing/patched.iso"
local ini = io.open(fake_exe_dir .. "memstick\\PSP\\SYSTEM\\ppsspp.ini", "w")
ini:write("[General]\nFoo = 1\n[Recent]\nMaxRecent = 60\n"
  .. "FileName0 = " .. PATCHED_ISO .. "\n"   -- patched: must be skipped
  .. "FileName1 = " .. ROOT .. "/emu/rom/Maverick Hunter X.iso\n"
  .. "FileName2 = " .. ROOT .. "/emu/rom/Irregular Hunter X.iso\n[Log]\nX = 1\n")
ini:close()
local function iso_theme(path, entry)          -- reference reader for the expected bytes
  local f = assert(io.open(path, "rb"))
  local function rd(pos, n) f:seek("set", pos); return f:read(n) end
  local function find(pth)
    local pvd = rd(16 * 2048, 2048)
    local lba, size = string.unpack("<I4", pvd, 159), string.unpack("<I4", pvd, 167)
    for part in pth:gmatch("[^/]+") do
      local d, i = rd(lba * 2048, size), 1
      local hit
      while i <= #d do
        local n = d:byte(i)
        if n == 0 then i = ((i - 1) // 2048 + 1) * 2048 + 1 else
          if d:sub(i + 33, i + 32 + d:byte(i + 32)):gsub(";.*", ""):upper() == part:upper() then
            hit = { string.unpack("<I4", d, i + 2), string.unpack("<I4", d, i + 10) }; break end
          i = i + n end
      end
      lba, size = hit[1], hit[2]
    end
    return lba * 2048, size
  end
  local lp, ls = find("PSP_GAME/USRDIR/rockx_pack.loc"); local loc = rd(lp, ls)
  local dp = find("PSP_GAME/USRDIR/rockx_pack.dat")
  local off = string.unpack("<I4", loc, entry * 8 + 1)
  local n = string.unpack("<I4", rd(dp + off + 4, 4))
  local recs = rd(dp + off + 8, 16 * n)
  for k = 0, n - 1 do
    local id, o, sz = string.unpack("<I4I4I4", recs, 16 * k + 1)
    if id == 0xFFFF0040 then local t = rd(dp + off + o, sz); f:close(); return t end
  end
end
local FREE = 0x08F00000
local function area_is(t)                     -- theme t then zeros, over the whole 1 MB
  local got = readBytes(p(FREE), 0x100000)
  for i = 1, 0x100000 do if got[i] ~= (t:byte(i) or 0) then return false, i end end
  return true
end
local function music_scene(sh, bsh, mode, stage, bank)   -- a fresh stage load, before the fill
  set8(0x089F1E77 + sh, mode); set8(0x08A271CC + sh, stage)
  writeInteger(p(0x089B50D8 + bsh + mode * 0x80 + stage * 8), bank)
  writeInteger(p(0x089F1C60 + sh), 0); writeInteger(p(0x089F1E8C + sh), 0)
  writeInteger(p(0x089F208C + sh), 0xC6590)
end
local function slot0(sh) return readInteger(p(0x089F1C60 + sh)), readInteger(p(0x089F1E8C + sh)), readInteger(p(0x089F208C + sh)) end
local function fill(sh, bank) writeInteger(p(0x089F1E8C + sh), (bank + readInteger(p(0x089F1C60 + sh))) & 0xFFFFFFFF) end

id = "ULJM05043_1.02"; mem = {}
local JPISO = ROOT .. "/emu/rom/Irregular Hunter X.iso"
local t31, t27 = iso_theme(JPISO, 31), iso_theme(JPISO, 27)
check(#t31 == 0xDD5B0 and #t27 == 0x73390, "music: reference themes read")
run(1.2)                                       -- the script notices the game change (1 s)
music_scene(0, 0, 1, 3, 0x09C80000)
activate(records[5]); run(0.2)
local o, pt, sz = slot0(0)
check(o == (FREE - 0x09C80000) & 0xFFFFFFFF and pt == 0 and sz == 0xDD5B0,
  string.format("music: before the fill, offset/size changed (%08X %08X %X)", o, pt, sz))
check(area_is(t31), "music: area = X airport theme + zeros")
check(records[5].Description:find("ON %(Irregular Hunter X%.iso%)") ~= nil, "music: status " .. records[5].Description)
fill(0, 0x09C80000); run(1)
check(readInteger(p(0x089F1E8C)) == FREE, "music: the game's fill points slot 0 at the copy")
-- stage change: the stage 2 theme replaces the old copy, zeros after it
music_scene(0, 0, 1, 2, 0x09C80000); run(0.2)
check(readInteger(p(0x089F208C)) == 0x73390 and area_is(t27), "music: stage 2: new theme, old copy cleared")
fill(0, 0x09C80000); run(0.5)
-- stage 13: Flame Mammoth with frozen lava (after Chill Penguin), X theme from pack 48
local t48 = iso_theme(JPISO, 48)
music_scene(0, 0, 1, 13, 0x09C80000); run(0.2)
check(readInteger(p(0x089F208C)) == 0xEDF90 and area_is(t48), "music: stage 13 (frozen Mammoth): pack 48 theme")
fill(0, 0x09C80000); run(0.5)
check(readInteger(p(0x089F1E8C)) == FREE, "music: stage 13: fill points at the copy")
-- left alone: Central Highway, X mode
music_scene(0, 0, 1, 0, 0x09C70000); run(0.3)
check(readInteger(p(0x089F208C)) == 0xC6590 and readInteger(p(0x089F1C60)) == 0, "music: stage 0 left alone")
music_scene(0, 0, 0, 3, 0x09C80000); run(0.3)
check(readInteger(p(0x089F208C)) == 0xC6590, "music: X mode left alone")
-- tool switched on mid-stage (after the fill): pointer changed, used from the next respawn
music_scene(0, 0, 1, 3, 0x09C80000); writeInteger(p(0x089F1C60), 0x100); fill(0, 0x09C80000); run(0.3)
o, pt, sz = slot0(0)
check(pt == FREE and sz == 0xDD5B0, "music: mid-stage: pointer + size changed")
-- the game changes the copy: Vile theme back, off for the session
mem[p(FREE + 0x60010)] = 0x55; run(12)
o, pt, sz = slot0(0)
check(o == 0x100 and pt == 0x09C80100 and sz == 0xC6590, string.format("music: copy changed -> Vile theme back (%X %08X %X)", o, pt, sz))
check(records[5].Description:find("OFF for this session") ~= nil, "music: status " .. records[5].Description)
music_scene(0, 0, 1, 3, 0x09C80000); run(0.3)
check(readInteger(p(0x089F208C)) == 0xC6590, "music: stays off for the session")
-- switched off and on again: the area holds foreign data -> refused, nothing written
records[5].Active = false; activate(records[5]); run(0.3)
check(readInteger(p(0x089F208C)) == 0xC6590 and mem[p(FREE + 0x60010)] == 0x55, "music: foreign data in the area: refused, left alone")
-- a savestate load zeroes it again; off/on: works again
for i = 0, 0x100000 - 1 do mem[p(FREE + i)] = nil end
music_scene(0, 0, 1, 3, 0x09C80000)
records[5].Active = false; activate(records[5]); run(0.3)
check(readInteger(p(0x089F208C)) == 0xDD5B0, "music: works again after off/on with a clean area")
fill(0, 0x09C80000); run(0.2)
records[5].Active = false
o, pt, sz = slot0(0)
check(pt == 0x09C80000 and sz == 0xC6590, string.format("music: switching off gives the Vile theme back (%X %08X %X)", o, pt, sz))
-- switched off during the jingle (before the fill): offset/size back, the fill then builds the Vile pointer
music_scene(0, 0, 1, 3, 0x09C80000); writeInteger(p(0x089F1C60), 0x200); activate(records[5]); run(0.3)
check(readInteger(p(0x089F208C)) == 0xDD5B0, "music: swapped again (before the fill)")
records[5].Active = false
o, pt, sz = slot0(0)
check(o == 0x200 and pt == 0 and sz == 0xC6590, string.format("music: off before the fill: offset/size back (%X %08X %X)", o, pt, sz))
-- finding the ISO when PPSSPP's recent list doesn't have it (PPSSPP writes it only on exit)
local INI = fake_exe_dir .. "memstick\\PSP\\SYSTEM\\ppsspp.ini"
local function recent(path)
  local f = io.open(INI, "w"); f:write("[Recent]\n" .. (path and "FileName0 = " .. path .. "\n" or "")); f:close()
end
local function retick()                         -- untick, new stage, tick: true if X's theme goes in
  records[5].Active = false; dialogs = 0
  music_scene(0, 0, 1, 3, 0x09C80000); activate(records[5]); run(0.3)
  return readInteger(p(0x089F208C)) == 0xDD5B0
end
local function new_session()                    -- the table opened again: nothing found or chosen yet
  records[5].Active = false; timers, symbols = {}, {}
  for _, i in ipairs(IDS) do records[i] = rec(i) end
  dofile("ct/vile_randomizer.lua"); main_timer = timers[1]; records[5].Active = false; activate(records[1])
end
recent(nil); new_session()
check(not retick() and dialogs == 1 and records[5].Description:find("no unpatched ULJM05043") ~= nil,
  "music: not found, choice cancelled: " .. records[5].Description)
run(5); check(dialogs == 1, "music: asked only once")
records[1].Active = false; activate(records[1]); run(1); check(dialogs == 1, "music: main row off and on: not asked again")
dialog_answer = ROOT .. "/emu/rom/Maverick Hunter X.iso"
check(not retick() and records[5].Description:find("the chosen file is not") ~= nil, "music: wrong file chosen: " .. records[5].Description)
dialog_answer = JPISO
check(retick() and dialogs == 1 and area_is(t31), "music: the right file chosen")
dialog_answer = nil
check(retick() and dialogs == 0, "music: the chosen file is remembered at the next tick")
run(0.2)
new_session()
recent("D:/桌面/沒有.iso")
check(not retick() and #stream_missing == 0, "music: no missing file is opened (an error in Cheat Engine 7.1): " .. table.concat(stream_missing, " "))
new_session()
recent("D:/桌面/洛克人.iso"); stream_files["D:/桌面/洛克人.iso"] = JPISO
check(retick() and dialogs == 0 and area_is(t31) and records[5].Description:find("洛克人") ~= nil,
  "music: Chinese path from the recent list: " .. records[5].Description)
records[1].Active = false
check(readInteger(p(0x089F208C)) == 0xC6590 and records[5].Active, "music: main row off gives the Vile theme back, the option stays ticked")
run(1); music_scene(0, 0, 1, 3, 0x09C80000); run(1)
check(readInteger(p(0x089F208C)) == 0xC6590, "music: nothing while the main row is off")
activate(records[1]); run(0.3)
check(readInteger(p(0x089F208C)) == 0xDD5B0, "music: main row on again: X theme goes in")
records[5].Active = false
recent(ROOT .. "/emu/rom/Maverick Hunter X.iso")
-- US: objects + 0x680, base table + 0x670, the US ISO from the recent list
id = "ULUS10068_1.01"; mem = {}
local t31u = iso_theme(ROOT .. "/emu/rom/Maverick Hunter X.iso", 31)
run(1.2)
music_scene(0x680, 0x670, 1, 3, 0x09C80000); activate(records[5]); run(0.3)
check(readInteger(p(0x089F208C + 0x680)) == 0xDD5B0 and readInteger(p(0x089F1C60 + 0x680)) == (FREE - 0x09C80000) & 0xFFFFFFFF,
  "music US: offset/size changed at JP + 0x680")
check(readInteger(p(0x089F208C)) == 0, "music US: nothing at the JP addresses")
check(area_is(t31u) and records[5].Description:find("Maverick Hunter X%.iso") ~= nil, "music US: US theme, " .. records[5].Description)
records[5].Active = false
check(paused > 0, "music: pause/unpause around the table writes")

-- unlock Vile mode: bit 0 of the game's unlock byte, other bits kept; again after a system-save load
for _, v in ipairs({ { "ULJM05043_1.02", 0x08A31D00 }, { "ULUS10068_1.01", 0x08A32380 } }) do
  id = v[1]; mem = {}; run(1.2)
  records[8].Active = false; set8(v[2], 2); run(0.3); check(get(v[2], 1)[1] == 2, v[1] .. ": unlock row off: byte untouched")
  activate(records[8]); run(1.2); check(get(v[2], 1)[1] == 3, v[1] .. ": Vile mode unlocked, other bit kept")
  set8(v[2], 0); run(0.3); check(get(v[2], 1)[1] == 1, v[1] .. ": unlocked again after the game loads its system data")
  records[8].Active = false; set8(v[2], 0); run(0.3); check(get(v[2], 1)[1] == 0, v[1] .. ": unticked: no more writes")
end
id = "ULJM05000_1.00"; mem = {}; run(1.2); mem = {}; activate(records[8]); run(1.2)
check(next(mem) == nil, "unlock: nothing written to an unknown game"); records[8].Active = false

-- wrong game: no writes
id = "ULJM05000_1.00"; local before = hex(get(0x08A3267A, 3))
records[1].Active = false
run(0.1)
f = io.open(tmpdir .. "\\fake\\overlay\\vile_stream.js"); s = f:read("a"); f:close()
check(s == 'window.rmState={"active":false};', "stream inactive after stop")

check(version_msgs[1]:find("6.8", 1, true) and version_msgs[2]:find("7.0", 1, true), "Cheat Engine 6.8 and 7.0: warning")
check(version_msgs[3] == "" and version_msgs[4] == "", "Cheat Engine 7.1 and 7.7: no warning")

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
