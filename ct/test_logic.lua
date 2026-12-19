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

activate(records[1]); activate(records[2])
run(0.2)
check(symbols.psp == BASE, "psp symbol registered at the PPSSPP base")
local first = get(0x08A3267A, 3)
check(hex(first) ~= "00 00 00", "roll on start (mid-stage counts as stage entry): " .. hex(first))
check(hex(get(0x08A271B7, 3)) == hex(first), "save copy written too")
check(get(0x08A32680, 1)[1] == 32, "energy max raised to 32")
check(hex(get(0x08A31D82, 2)) == "20 00", "HUD energy bar lengthened to 32")
check(records[1].Description:find("Vile Randomizer: ON") ~= nil, "status: " .. records[1].Description)

run(29)
check(hex(get(0x08A3267A, 3)) == hex(first), "no roll before 30 s")
run(1.5)
local second = get(0x08A3267A, 3)
check(hex(second) ~= hex(first), "roll after 30 s of play: " .. hex(second))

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

-- wrong game: no writes
id = "ULJM05000_1.00"; local before = hex(get(0x08A3267A, 3))
records[1].OnDeactivate(records[1], false); records[1].Active = false
run(0.1)
f = io.open(tmpdir .. "\\fake\\overlay\\vile_stream.js"); s = f:read("a"); f:close()
check(s == 'window.rmState={"active":false};', "stream inactive after stop")

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
