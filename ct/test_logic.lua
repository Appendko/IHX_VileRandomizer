-- Offline test of ct/vile_randomizer.lua with a fake Cheat Engine API and simulated PSP memory.
-- Run from the repo root:  lua ct/test_logic.lua
local BASE = 0x7F0000000000          -- fake host address of PSP address 0
local mem = {}                       -- host address -> byte
local now = 1000                     -- fake getTickCount()
local emu_running = 1                -- WM_GET_EMULATION_STATE answer
local tmpdir = os.getenv("TEMP") or "."

local function rec(id) return { ID = id, Active = false, Description = "" } end
local records = { [1] = rec(1), [2] = rec(2), [3] = rec(3), [4] = rec(4) }
local timers = {}

function getAddressList() return { getMemoryRecordByID = function(id) return records[id] end } end
function createTimer(owner, enabled) local t = { Enabled = enabled, Interval = 1000 }; timers[#timers + 1] = t; return t end
function getOpenedProcessID() return 1234 end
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
MainForm = { SaveDialog1 = { Filename = "" }, OpenDialog1 = { Filename = tmpdir .. "\\fake\\IHX.CT" } }
function getAutoAttachList() return { add = function() end } end

-- PSP-side helpers
local function p(a) return BASE + a end
local function set8(a, v) mem[p(a)] = v end
local function get(a, n) return readBytes(p(a), n) end
local function hex(t) local s = {} for i, v in ipairs(t) do s[i] = string.format("%02x", v) end return table.concat(s, " ") end

os.execute('mkdir "' .. tmpdir .. '\\fake\\overlay" 2>nul')
dofile("ct/vile_randomizer.lua")
local main_timer = timers[1]

local function run(seconds)       -- advance time, firing the 50 ms timer
  for _ = 1, math.floor(seconds * 20) do
    now = now + 50
    if main_timer.Enabled then main_timer.OnTimer() end
  end
end
local function activate(r) r.Active = true; r.OnActivate(r, true); r.OnActivate(r, false) end

local fails = 0
local function check(cond, msg) print((cond and "PASS " or "FAIL ") .. msg); if not cond then fails = fails + 1 end end

-- initial game: playing, loadout 0 0 0, energy max 8, tanks 06 00 00 ff, HP 32
set8(0x08A271D0, 3); writeBytes(p(0x08A3267A), { 0, 0, 0 }); writeBytes(p(0x08A271B7), { 0, 0, 0 })
set8(0x08A32680, 8); writeBytes(p(0x08A271AC), { 6, 0, 0, 0xFF }); writeInteger(p(0x08A3262C), 32); set8(0x08A3267F, 32)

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

activate(records[1]); activate(records[2])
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

-- death + respawn (8 -> 12 for 0.05 s -> 2 -> 3): no roll, no tank refill
set8(0x08A271D0, 8); run(4); set8(0x08A271D0, 12); run(0.05); set8(0x08A271D0, 2); run(2); set8(0x08A271D0, 3); run(0.2)
check(hex(get(0x08A3267A, 3)) == hex(second), "respawn: no extra roll")
check(hex(get(0x08A271AC, 4)) == "06 00 00 ff", "respawn: tanks untouched")

-- game over -> stage select (12 held 3 s): tanks refilled, owned only
set8(0x08A271D0, 8); run(4); set8(0x08A271D0, 12); run(3)
check(hex(get(0x08A271AC, 4)) == "20 20 20 ff", "stage select: owned tanks filled, not-owned kept")
-- next stage: 12 -> 2 -> 3: fresh roll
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
  prev = cur
end
check(repeats == 0, "50 rolls: no slot kept its weapon (" .. repeats .. " repeats)")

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

-- HP lock
activate(records[3]); set8(0x08A271D0, 3); writeInteger(p(0x08A3262C), 10); run(0.1)
check(readInteger(p(0x08A3262C)) == 32, "HP lock refills HP")
set8(0x08A3267F, 16); writeInteger(p(0x08A3262C), 5); run(0.1)
check(readInteger(p(0x08A3262C)) == 16, "HP lock stops at HP max 16 (new run)")
writeInteger(p(0x08A3262C), 0); run(0.1)
check(readInteger(p(0x08A3262C)) == 0, "HP lock leaves a death alone")

-- give items: nothing in a stage; at stage select: Spark life-up bit + Kuwanger sub-tank, once
activate(records[4])
set8(0x08A271D0, 3); writeBytes(p(0x08A271B4), { 0x02, 0x04 }); writeBytes(p(0x08A271AC), { 0x20, 0xFF, 0xFF, 0xFF }); run(1)
check(hex(get(0x08A271B4, 2)) == "02 04" and hex(get(0x08A271AC, 4)) == "20 ff ff ff", "give items: nothing given in a stage")
set8(0x08A271D0, 12); run(3)
check(hex(get(0x08A271B4, 2)) == "82 0c", "give items: Spark life-up + Kuwanger sub-tank bits " .. hex(get(0x08A271B4, 2)))
check(hex(get(0x08A271AC, 4)) == "20 20 ff ff", "give items: next free sub-tank slot filled " .. hex(get(0x08A271AC, 4)))
run(3)
check(hex(get(0x08A271AC, 4)) == "20 20 ff ff", "give items: only once")

-- stream file
local f = io.open(tmpdir .. "\\fake\\overlay\\vile_stream.js"); local s = f and f:read("a"); if f then f:close() end
check(s and s:find('"active":true') ~= nil, "stream file written: " .. tostring(s))


-- US version (ULUS10068 v1.01): same PPSSPP process, another ISO; data = JP + 0x680, HP at 0x08A32CB4
local U = 0x680
id = "ULUS10068_1.01"
mem = {}
set8(0x08A271D0 + U, 3); writeBytes(p(0x08A3267A + U), { 0, 0, 0 }); writeBytes(p(0x08A271B7 + U), { 0, 0, 0 })
set8(0x08A32680 + U, 8); writeInteger(p(0x08A32CB4), 10); set8(0x08A3267F + U, 32)
armor_init(0x714)
records[1].Active = false; records[2].Active = false; records[4].Active = false
activate(records[1]); activate(records[3])
run(1.5)
check(symbols.psp_d == BASE + U and symbols.psp_hp == BASE + 0x08A32CB4, "US: monitor symbols psp_d / psp_hp")
check(get(0x08A32680 + U, 1)[1] == 32, "US: energy max raised at JP+0x680")
check(readInteger(p(0x08A32CB4)) == 32, "US: HP lock writes HP at 0x08A32CB4")
check(records[1].Description:find("%[US%]") ~= nil, "US: status shows [US]: " .. records[1].Description)
local u0 = hex(get(0x08A3267A + U, 3))
run(30.1)
check(hex(get(0x08A3267A + U, 3)) ~= u0 and hex(get(0x08A3267A + U, 3)) == hex(get(0x08A271B7 + U, 3)), "US: timer roll writes runtime + save copy " .. hex(get(0x08A3267A + U, 3)))
check(hex(get(0x08A3267A, 3)) == "00 00 00", "US: JP addresses untouched")
check(armor_ok(0x714, get(0x08A3267A + U, 1)[1]), "US: armor patched at JP + 0x714")
check(readInteger(p(0x08942D00)) == 0, "US: nothing written at the JP armor address")
records[1].OnDeactivate(records[1], false); records[1].Active = false
check(readInteger(p(0x08942CC0 + 0x714)) == 0x34000027, "US: stop gives the armor Triple 7 back")
activate(records[1]); run(0.1)

-- wrong game: no writes
id = "ULJM05000_1.00"; local before = hex(get(0x08A3267A, 3))
records[1].OnDeactivate(records[1], false); records[1].Active = false
run(0.1)
f = io.open(tmpdir .. "\\fake\\overlay\\vile_stream.js"); s = f:read("a"); f:close()
check(s == 'window.rmState={"active":false};', "stream inactive after stop")

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
