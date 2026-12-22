-- Weapon traits + boss weaknesses: port of tools/attributes.py (same run code = same set).
-- No game access. Weapons are numbered 0-44 (slot * 15 + index). build_ct.py puts this file and
-- attr_vanilla.lua into the table; tests/test_lua_port.py compares it with Python.
local V = dofile("ct/attr_vanilla.lua")
local T = { V = V }

-- key, chance %, damage, energy, fire rate (each num, den)
local TRAITS = {
  { "standard",  24, {1, 1}, {1, 1}, {1, 1} },
  { "heavy",     18, {2, 1}, {2, 1}, {1, 1} },
  { "light",     16, {1, 2}, {1, 4}, {2, 1} },
  { "rapid",     16, {1, 1}, {1, 1}, {2, 1} },
  { "wasted",    14, {1, 2}, {3, 2}, {1, 1} },
  { "giants",     4, {3, 1}, {3, 1}, {1, 1} },
  { "fairys",     4, {1, 1}, {1, 8}, {2, 1} },
  { "legendary",  4, {2, 1}, {1, 2}, {3, 2} },
}
local FIXED_RATE = { [4] = true, [40] = true, [41] = true, [42] = true, [43] = true, [44] = true }
local MAVERICKS = { {4, "OCT"}, {7, "MAM"}, {8, "EAG"}, {9, "MAN"}, {10, "KUW"}, {11, "PEN"}, {15, "CHA"}, {16, "ARM"} }
local IS_MAVERICK = {}
for _, m in ipairs(MAVERICKS) do IS_MAVERICK[m[1]] = true end
local WE_CAP, MAX_WEAK = 32, 2
local DEFLECT, REACTION, WEAK = 0x8000, 0x0700, 0x0300
T.MAX_CODE = 99999

local function rng(code, stream)
  local s = (code * 0x9E3779B1 + stream * 0x85EBCA77) & 0xFFFFFFFF
  if s == 0 then s = 1 end
  local function nxt()
    s = s ~ ((s << 13) & 0xFFFFFFFF); s = s ~ (s >> 17); s = s ~ ((s << 5) & 0xFFFFFFFF)
    return s
  end
  for _ = 1, 8 do nxt() end
  return function(n) return (nxt() >> 8) % n end
end

local function column(g) return g == 25 and 26 or g == 26 and 25 or g end
local function editable(w) return w & DEFLECT == 0 and w & 0xFF > 0 and w & 0xFF < 0x7F end
local function is_weak(w, power) return w & REACTION == WEAK or w & 0xFF >= 2 * power end
local function cell(r, g) return V.damage[r + 1][column(g) + 1] end

local function we_offsets(g)          -- into the 216-byte energy block
  local slot, i = g // 15, g % 15
  local o = { ({ 0, 0x3C, 0x88 })[slot + 1] + 4 * i }
  if slot == 2 and i >= 10 then o[2] = 0xC4 + 4 * (i - 10) end
  return o
end
local function f32(off) return (string.unpack("<f", V.we, off + 1)) end

local function effect(g, t)           -- damage, energy, fire rate of trait t on weapon g
  if t[1] == "light" and (V.power[g + 1] == 1 or FIXED_RATE[g]) then return {1, 1}, {1, 2}, {1, 1} end
  return t[3], t[4], FIXED_RATE[g] and {1, 1} or t[5]
end
local function scaled_delay(v, n, d) return math.max(1, (v * d + n // 2) // n) end

local function roll_traits(below)
  local out = {}
  for g = 0, 44 do
    local ok, sum = {}, 0
    for _, t in ipairs(TRAITS) do
      local n, d = t[4][1], t[4][2]
      if (n <= d or V.press[g + 1] * n / d <= WE_CAP) and not (t[1] == "rapid" and FIXED_RATE[g]) then
        ok[#ok + 1] = t; sum = sum + t[2]
      end
    end
    local x = below(sum)
    for _, t in ipairs(ok) do
      x = x - t[2]
      if x < 0 then out[g] = t; break end
    end
  end
  return out
end

local function roll_weak(below)       -- [class][weapon] = true
  local used, out = {}, {}
  for _, m in ipairs(MAVERICKS) do
    local r = m[1]
    out[r] = {}
    for slot = 0, 2 do
      local pool, free, n = {}, {}, 0
      for g = slot * 15, slot * 15 + 14 do
        if editable(cell(r, g)) then
          pool[#pool + 1] = g
          if is_weak(cell(r, g), V.power[g + 1]) then n = n + 1 end
          if (used[g] or 0) < MAX_WEAK then free[#free + 1] = g end
        end
      end
      if #free >= n then pool = free end
      for _ = 1, n do
        local g = table.remove(pool, below(#pool) + 1)
        used[g] = (used[g] or 0) + 1
        out[r][g] = true
      end
    end
  end
  return out
end

local function pack_rows(rows)        -- 22 strings of 90 bytes (damage ids 25-69)
  local o = {}
  for r = 1, 22 do o[r] = string.pack("<" .. ("I2"):rep(45), table.unpack(rows[r])) end
  return o
end

T.vanilla = { we = V.we, rows = pack_rows(V.damage), delay = V.delay }

-- .we (216 bytes), .rows (22 strings), .delay (15 bytes), .info(g), .rate(g)
function T.new(code)
  local traits, weak = roll_traits(rng(code, 1)), roll_weak(rng(code, 2))
  local S = { code = code }

  local we, pos = {}, {}
  for g = 0, 44 do
    local _, e = effect(g, traits[g])
    for _, off in ipairs(we_offsets(g)) do pos[off] = string.pack("<f", f32(off) * e[1] / e[2]) end
  end
  for off = 0, 212, 4 do we[#we + 1] = pos[off] or V.we:sub(off + 1, off + 4) end
  S.we = table.concat(we)

  local rows = {}
  for r = 0, 21 do rows[r + 1] = { table.unpack(V.damage[r + 1]) } end
  for g = 0, 44 do
    local d, p = effect(g, traits[g]), V.power[g + 1]
    for r = 0, 21 do
      local w = cell(r, g)
      if editable(w) then
        local flags, dmg = w & 0xFF00, w & 0xFF
        if IS_MAVERICK[r] and is_weak(w, p) then flags, dmg = flags & ~REACTION, p end
        dmg = math.max(1, dmg * d[1] // d[2])
        if IS_MAVERICK[r] and weak[r][g] then
          flags, dmg = flags & ~REACTION | WEAK, math.max(1, p * d[1] // d[2]) * 2
        end
        rows[r + 1][column(g) + 1] = flags | math.min(dmg, 0x7E)
      end
    end
  end
  S.rows = pack_rows(rows)

  function S.rate(g) local _, _, r = effect(g, traits[g]); return r end
  local dl = {}
  for i = 1, 15 do local r = S.rate(i - 1); dl[i] = string.char(scaled_delay(V.delay:byte(i), r[1], r[2])) end
  S.delay = table.concat(dl)

  function S.info(g)                  -- what the overlay shows
    local d, e, r = effect(g, traits[g])
    local el = {}
    for _, m in ipairs(MAVERICKS) do if weak[m[1]][g] then el[#el + 1] = m[2] .. "*" end end
    return { trait = traits[g][1], power = math.max(1, V.power[g + 1] * d[1] // d[2]), elements = el,
             we = V.press[g + 1] * e[1] / e[2], rate = r[1] / r[2] }
  end
  return S
end

-- True if the tables hold the original values or some run's set (e.g. an old savestate).
function T.recognized(we, rows, delay)
  local known = {}
  for g = 0, 44 do
    for _, off in ipairs(we_offsets(g)) do
      for _, t in ipairs(TRAITS) do
        local _, e = effect(g, t)
        if string.pack("<f", f32(off) * e[1] / e[2]) == we:sub(off + 1, off + 4) then known[off] = true end
      end
      if not known[off] then return false end
    end
  end
  for off = 0, 212, 4 do
    if not known[off] and we:sub(off + 1, off + 4) ~= V.we:sub(off + 1, off + 4) then return false end
  end
  for r = 1, 22 do
    local now = { string.unpack("<" .. ("I2"):rep(45), rows[r]) }
    for c = 1, 45 do
      local old = V.damage[r][c]
      if editable(old) then
        if not editable(now[c]) then return false end
      elseif now[c] ~= old then return false end
    end
  end
  for g = 0, 14 do
    local ok = false
    for _, t in ipairs(TRAITS) do
      local _, _, r = effect(g, t)
      if scaled_delay(V.delay:byte(g + 1), r[1], r[2]) == delay:byte(g + 1) then ok = true end
    end
    if not ok then return false end
  end
  return true
end

return T
