-- Draws Hotel Meridian: tiles, the city seen from its roof, one back wall per room, the neon sign and all furniture.
-- pieces: hotel-tiles hotel-city hotel-roofs hotel-lobby hotel-corridor hotel-stairs hotel-linen hotel-ballroom hotel-liftlobby hotel-shaft hotel-attic hotel-cellar hotel-frame hotel-party hotel-stack hotel-props
-- NOTE: running this again overwrites hand edits made in those files.
local ROOT, ONLY = app.params.root, app.params.only or ""
local L = dofile(ROOT .. "/art/scripts/lib.lua")
local R, INK = L.ramp, L.INK
local S, C, W, D, M, B, T, G, U = R.stone, R.coat, R.rust, R.red, R.moss, R.steel, R.teal, R.glow, R.dusk
local function new(w, h) return Image(w, h, ColorMode.RGB) end
local function want(n) return ONLY == "" or ONLY == "hotel-" .. n end
local function save(name, layers, w, h, slices) L.save(ROOT, "hotel-" .. name, layers, w, h, slices) end
local rect, px, line = L.rect, L.px, L.line
local function n2(x, y, a, b, salt) return L.noise(x, y, a, salt) * 0.68 + L.noise(x, y, b, salt + 1) * 0.32 end
local function at(ramp, i) return ramp[L.clamp(i, 1, #ramp)] end

-- Shared pieces -----------------------------------------------------------------------------------------------------
local FONT = {
  A={".1.","1.1","111","1.1","1.1"}, B={"11.","1.1","11.","1.1","11."}, C={"111","1..","1..","1..","111"}, D={"11.","1.1","1.1","1.1","11."},
  E={"111","1..","11.","1..","111"}, F={"111","1..","11.","1..","1.."}, G={"111","1..","1.1","1.1","111"}, H={"1.1","1.1","111","1.1","1.1"},
  I={"1","1","1","1","1"}, K={"1.1","1.1","11.","1.1","1.1"}, L={"1..","1..","1..","1..","111"}, M={"1...1","11.11","1.1.1","1...1","1...1"},
  N={"1..1","11.1","1.11","1..1","1..1"}, O={"111","1.1","1.1","1.1","111"}, P={"111","1.1","111","1..","1.."}, R={"11.","1.1","11.","1.1","1.1"},
  S={"111","1..","111","..1","111"}, T={"111",".1.",".1.",".1.",".1."}, U={"1.1","1.1","1.1","1.1","111"}, V={"1.1","1.1","1.1","1.1",".1."}, Y={"1.1","1.1",".1.",".1.",".1."},
  ["0"]={"111","1.1","1.1","1.1","111"}, ["1"]={".1.","11.",".1.",".1.","111"}, ["2"]={"111","..1","111","1..","111"}, ["3"]={"111","..1","111","..1","111"},
  ["4"]={"1.1","1.1","111","..1","..1"}, ["5"]={"111","1..","111","..1","111"}, ["6"]={"111","1..","111","1.1","111"}, ["7"]={"111","..1",".1.",".1.",".1."},
  ["8"]={"111","1.1","111","1.1","111"}, ["9"]={"111","1.1","111","..1","111"},
}
local function text(img, s, x, y, k, c, gap)
  for ch in s:gmatch(".") do
    local g = FONT[ch]
    if g then
      for j, r in ipairs(g) do for i = 1, #r do if r:sub(i, i) == "1" then
        local cc = type(c) == "function" and c(x + (i - 1) * k, y + (j - 1) * k) or c
        if cc then rect(img, x + (i - 1) * k, y + (j - 1) * k, k, k, cc) end
      end end end
      x = x + #g[1] * k + (gap or k)
    else x = x + 2 * k + (gap or k) end
  end
  return x
end
local function strand(img, x, y, len, b)
  local o = L.rnd() * 6
  for s = 0, len do
    local xx = x + math.floor(math.sin((s + o) / 5) * 1.2)
    px(img, xx, y + s, at(M, b + (s > len * 0.6 and 1 or 0)))
    if s % 3 == 1 then px(img, xx + (s % 2 == 0 and 1 or -1), y + s, at(M, b + 1)) end
  end
end
local function fern(img, x, y, size, n, b)
  for i = 1, n do
    local a = math.rad(L.lerp(18, 162, (i - 0.5) / n) + (L.rnd() - 0.5) * 10)
    local len = size * (0.75 + L.rnd() * 0.4)
    for s = 0, len do
      local t = s / len
      local nx, ny = L.round(x + math.cos(a) * s * 1.1), L.round(y - math.sin(a) * s * 1.15 + t * t * len * 0.45)
      px(img, nx, ny, at(M, b + (t > 0.4 and 1 or 0) + (t > 0.8 and 1 or 0)))
      if s % 2 == 0 and s > 2 then for k = 1, math.floor((1 - t) * 3) + 1 do px(img, nx + (math.cos(a) > 0 and -1 or 1), ny + k, at(M, b)) end end
    end
  end
end
-- Light in a room: lamps = { {x, y, radius, strength}, ... }. Gives 0 (dark) to 3 (right under the lamp).
local function lighting(lamps, base, salt)
  return function(x, y)
    local v = base
    for _, l in ipairs(lamps) do
      local dx, dy = (x - l[1]) / l[3], (y - l[2]) / l[3]
      if dy < 0 then dy = dy * 1.6 end
      v = math.max(v, base + (1 - math.sqrt(dx * dx + dy * dy)) * (l[4] or 1) * (1 - base))
    end
    v = v + (L.noise(x, y, 17, salt) - 0.5) * 0.22 + (L.noise(x, y, 6, salt + 1) - 0.5) * 0.1
    return v < 0.24 and 0 or v < 0.48 and 1 or v < 0.74 and 2 or 3
  end
end
-- Faded damask, 24 x 32, mirrored left to right.
local DAMASK = {
  "............", "...........1", "..........11", ".........111", "........11.1", ".......11..1", "......11..11", ".....111.111",
  "....11.1111.", "....1...11..", "....11.11...", ".....1111..1", "......11..11", "..1......111", ".11.....1111", "111....11.11",
  "11....11..11", ".11...11.111", "..11...1111.", "...11...11..", "....111....1", "......11..11", ".......11111", "........1111",
  ".........111", "..........11", "...........1", "............", "1...........", "11..........", "11..........", "1..........." }
local PBASE, PMARK = { C[1], D[1], W[2], D[2] }, { D[1], W[2], D[2], W[3] }
local function damask(x, y, lv)
  local u, v = x % 24, y % 32
  if (x // 24) % 2 == 1 then v = (v + 16) % 32 end
  u = u < 12 and u or 23 - u
  return (DAMASK[v + 1]:sub(u + 1, u + 1) == "1" and PMARK or PBASE)[lv + 1]
end
local PLASTER = { C[1], C[2], C[3], C[4] }
-- Papered wall with the paper coming off. o: light, salt, worn (0.6 is much, 0.75 little)
local function papered(img, x0, y0, w, h, o)
  local salt, worn = o.salt, o.worn or 0.68
  local function gone(x, y) return n2(x, y * 0.8, 34, 7, salt) + (o.torn and o.torn(x, y) or 0) end
  for y = y0, y0 + h - 1 do for x = x0, x0 + w - 1 do
    local lv, g = o.light(x, y), gone(x, y)
    local c
    if g > worn + 0.09 then -- down to the laths
      c = y % 5 == 0 and INK or y % 5 == 1 and at(W, lv + 1) or at(W, lv)
      if x % 32 < 3 then c = at(C, lv + 1) end
    elseif g > worn then
      c = PLASTER[lv + 1]
      if L.noise(x, y, 5, salt + 5) > 0.66 then c = at(PLASTER, lv) end
      if gone(x, y - 1) <= worn or gone(x - 1, y) <= worn then c = INK end
    else
      c = damask(x, y, lv)
      if gone(x, y + 1) > worn or gone(x + 1, y) > worn then c = at(C, lv + 3) end -- curling edge
      if L.noise(x, y0, 6, salt + 7) > 0.7 and (y - y0) < L.noise(x, y0, 9, salt + 8) * h and L.noise(x, y, 11, salt + 9) > 0.45 then c = PBASE[math.max(1, lv)] end -- water stains
    end
    px(img, x, y, c)
  end end
end
-- Dark wood panelling
local function dado(img, x0, y0, w, h, light, pitch)
  pitch = pitch or 40
  for y = 0, h - 1 do for x = x0, x0 + w - 1 do
    local lv, u = light(x, y0 + y), x % pitch
    local r = { C[1], W[1], W[2], W[3], C[4], C[5] }
    local i = lv + 1
    if y == 0 then i = i + 2 elseif y == 1 then i = i + 1 elseif y == 3 or y == 4 then i = 1
    elseif y > h - 9 then i = y == h - 8 and i + 1 or y == h - 7 and i or i - 1
    elseif u > 4 and u < pitch - 4 and y > 7 and y < h - 13 then
      i = (u == 5 or y == 8) and 1 or (u == pitch - 5 or y == h - 14) and i + 1 or (u > 7 and u < pitch - 7 and y > 10 and y < h - 16) and ((u == 8 or y == 11) and i + 1 or i) or i - 1
    elseif u == 0 then i = 1 end
    if L.noise(x, y * 4, 9, 301) > 0.72 and i > 1 then i = i - 1 end
    px(img, x, y0 + y, at(r, math.max(1, i)))
  end end
end
local function cornice(img, x0, y0, w, light)
  for x = x0, x0 + w - 1 do for y = 0, 13 do
    local lv = light(x, y0 + y + 8)
    local i = lv + 1
    if y < 2 then i = i + 1 elseif y == 2 then i = 1 elseif y < 7 then i = x % 8 < 5 and i + (y == 3 and 1 or 0) or 1 elseif y == 7 then i = i + 1 elseif y < 11 then i = i elseif y == 11 then i = i - 1 else i = 1 end
    if L.noise(x, 0, 13, 311) > 0.76 and y > 2 then i = 1 end
    px(img, x, y0 + y, y == 13 and INK or at(C, i))
  end end
end
local function door(img, x, floor, num, light, o)
  o = o or {}
  local w, h = o.w or 44, o.h or 78
  local top = floor - h
  local r = { C[1], W[1], W[2], W[3], C[4], C[5] }
  for y = top - 6, floor - 1 do for i = -5, w + 4 do
    local lv = light(x + i, y)
    local k = lv + 1
    local c
    if y < top or i < 0 or i >= w then
      c = at(r, k + 1)
      if y == top - 6 or i == -5 then c = at(r, k + 2) elseif i == -1 or i == w or y == top - 1 then c = INK elseif i == w + 4 then c = at(r, k - 1) end
    elseif o.open then c = nil
    else
      local v, u = y - top, i
      c = at(r, k)
      local pu, pv = u % (w // 2), v
      local inpanel = pu > 3 and pu < w // 2 - 3 and ((v > 6 and v < h * 0.42) or (v > h * 0.52 and v < h - 8))
      if inpanel then
        local first = v == 7 or v == math.floor(h * 0.52) + 1
        c = (pu == 4 or first) and INK or (pu == w // 2 - 4 or v == math.floor(h * 0.42) or v == h - 9) and at(r, k + 1) or at(r, k - 1)
      end
      if L.noise(x + u * 2, v, 11, 321) > 0.74 then c = at(r, k - 1) end
    end
    if c then px(img, x + i, y, c) end
  end end
  if not o.open then
    rect(img, x + w - 7, floor - 38, 3, 6, C[5]); px(img, x + w - 6, floor - 37, C[6]); rect(img, x + w - 7, floor - 32, 3, 1, INK)
    if num then local tw = #num * 4 - 1; rect(img, x + w // 2 - tw // 2 - 3, top + 11, tw + 6, 9, INK); rect(img, x + w // 2 - tw // 2 - 2, top + 12, tw + 4, 7, C[5]); text(img, num, x + w // 2 - tw // 2, top + 13, 1, C[1]) end
  end
end
-- Wall lamp with one glass shade. Lit or dead.
local function sconce(img, x, y, on)
  rect(img, x - 3, y + 2, 7, 11, INK); rect(img, x - 2, y + 3, 5, 9, C[4]); rect(img, x - 2, y + 3, 1, 9, C[6])
  rect(img, x - 1, y - 1, 3, 4, C[5])
  for j = 0, 9 do local w = 3 + j // 3; rect(img, x - w - 1, y - 2 - j, w * 2 + 3, 1, INK); rect(img, x - w, y - 2 - j, w * 2 + 1, 1, on and (j < 6 and G[2] or G[1]) or (j == 9 and C[4] or C[3])) end
  if on then rect(img, x - 2, y - 7, 5, 4, B[6]) else line(img, x - 3, y - 10, x + 1, y - 4, INK) end
end
local function frame(img, x, y, w, h, light, fill)
  for j = 0, h - 1 do for i = 0, w - 1 do
    local e = math.min(i, j, w - 1 - i, h - 1 - j)
    local lv = light(x + i, y + j)
    local c = e == 0 and INK or e == 1 and at(C, lv + (j < h / 2 and 3 or 2)) or e == 2 and at(W, lv + 1) or e == 3 and INK or fill(i, j, lv)
    px(img, x + i, y + j, c)
  end end
end
-- Hanging cloth: folds, ragged at the bottom. pull < 0: gathered to the left, > 0 to the right.
local function curtain(img, x, y, w, h, salt, pull, ramp, light)
  ramp = ramp or { INK, D[1], D[2], D[3] }
  for i = 0, w - 1 do
    local len = h * (0.72 + L.noise(x + i, 0, 9, salt) * 0.4) - L.noise(x + i, 0, 3, salt + 1) * 9
    if L.noise(x + i, 3, 8, salt + 2) > 0.78 then len = len * 0.6 end
    for j = 0, math.floor(math.min(len, h)) do
      local t = j / h
      local squeeze = 1 - 0.45 * math.sin(math.min(1, t * 1.5) * math.pi) * math.abs(pull or 0)
      local X = (pull or 0) <= 0 and x + i * squeeze or x + w - 1 - (w - 1 - i) * squeeze
      local f = math.sin(i * 0.95 + math.sin(i * 0.31 + salt) * 2 + t * 1.3)
      local k = f > 0.62 and 4 or f > -0.1 and 3 or f > -0.75 and 2 or 1
      if light then k = k + light(math.floor(X), y + j) - 2 end
      if j > len - 2 then k = k - 1 end
      if L.noise(x + i, y + j, 5, salt + 4) > 0.83 and t > 0.3 then goto skip end
      px(img, X, y + j, at(ramp, math.max(1, k)))
      ::skip::
    end
  end
end
-- Arched opening. inside(x, y, grow) for one with centre cx, half width r, top y and bottom y.
local function arch(cx, r, top, bottom)
  return function(x, y, g)
    local dx = math.abs(x + 0.5 - cx)
    return dx < r + g and y < bottom + g and (y >= top + r or dx * dx + (y + 0.5 - top - r) ^ 2 < (r + g) ^ 2)
  end
end
-- Tall window: glass gone (transparent), bars and a few shards left.
local function window(img, cx, r, top, bottom, light, salt, bays)
  local a = arch(cx, r, top, bottom)
  for y = top - 9, bottom + 9 do for x = cx - r - 9, cx + r + 9 do
    if a(x, y, 0) then
      local u, v = x - (cx - r), y - top
      local cell = 2 * r / (bays or 4)
      local bar = (u % cell) < 2 and u > 2 or v % 27 < 2 and y > top + r - 8 or math.abs(y - (top + r)) < 2
      local gone = L.noise(x, y, 15, salt) > 0.7
      local id = L.noise(u // cell * 3, v // 27 * 5, 1, salt + 3)
      local c = 0
      if id > 0.7 and L.noise(x, y, 9, salt + 4) > 0.5 then c = (x + y) % 23 < 4 and T[3] or T[2] elseif id > 0.5 and L.noise(x, y, 7, salt + 5) > 0.7 then c = T[2] end
      if bar and not gone then c = (u % cell) < 1 and at(C, 3) or at(C, 2) end
      if not a(x, y, -2) then c = INK end
      px(img, x, y, c)
    elseif a(x, y, 7) then
      local lv = light(x, y)
      px(img, x, y, (not a(x, y, 6) or not a(x, y, 1)) and INK or not a(x, y, 5) and at(C, lv + 3) or a(x, y, 2) and at(C, lv + 1) or at(C, lv + 2))
    end
  end end
  for x = cx - r - 11, cx + r + 10 do for j = 0, 6 do px(img, x, bottom + j, j == 0 and at(C, light(x, bottom) + 3) or j == 6 and INK or j == 5 and C[1] or at(C, light(x, bottom) + 2)) end end
end
-- Marble column or flat pilaster
local function column(img, cx, r, y0, y1, light, cap)
  for y = y0, y1 - 1 do for i = -r, r do
    local lv, s = light(cx + i, y), i / r
    local k = lv + (s < -0.72 and 2 or s < -0.2 and 3 or s < 0.35 and 2 or s < 0.75 and 1 or 0)
    local vein = math.abs(L.noise(cx + i + y * 0.4, y * 0.5, 13, 331) - 0.5)
    if vein < 0.03 then k = k - 1 end
    local c = at(C, L.clamp(k, 1, 5))
    if math.abs(i) == r then c = INK end
    px(img, cx + i, y, c)
  end end
  for _, e in ipairs{{y0, 1}, {y1, -1}} do for j = 0, 13 do
    local w = r + (j < 4 and 6 or j < 6 and 3 or j < 12 and 5 or 2)
    local y = e[2] == 1 and e[1] + j or e[1] - 1 - j
    for i = -w, w do
      local lv = light(cx + i, y)
      local k = lv + 2 + ((j == 0 and e[2] == 1 or j == 3 and e[2] == -1) and 1 or 0) - (i > w * 0.5 and 1 or 0)
      local c = at(C, L.clamp(k, 1, 5))
      if cap and j > 5 and j < 12 then c = (i + j) % 6 < 3 and C[5] or W[2] end
      if math.abs(i) == w or j == 4 or j == 13 then c = INK end
      px(img, cx + i, y, c)
    end
  end end
end
-- One flight of stairs seen from the side, dim: from (x, y) up by h over w. dir 1 climbs to the right.
local function flight(img, x, y, w, h, dir, light)
  local n, sw = h // 8, w / (h // 8)
  local lv = L.clamp(light(x + w // 2, y - h // 2), 1, 2)
  local wd = { C[1], W[1], W[2], W[3], C[4], C[5] }
  local function X(i) return dir == 1 and x + i or x + w - 1 - i end
  for i = 0, w - 1 do
    local step, slope = y - (math.floor(i / sw) + 1) * 8, y - L.round(i * h / w)
    local low = math.min(y - 1, slope + 11)
    for yy = step, low do
      local c
      if yy < slope + 2 then c = yy == step and wd[lv + 3] or yy == step + 1 and D[lv + 1] or (i % sw < 1) and INK or D[lv]
      else local v = yy - slope; c = v == 2 and INK or v == 3 and wd[lv + 2] or v > 9 and (v == 10 and wd[lv] or INK) or v == 7 and wd[lv] or wd[lv + 1] end
      px(img, X(i), yy, c)
    end
    for j = 0, 3 do px(img, X(i), slope - 33 + j, j == 0 and wd[lv + 3] or j == 3 and INK or wd[lv + 2]) end
    if i % 8 == 4 then for yy = slope - 29, step - 1 do px(img, X(i), yy, wd[lv + 1]); px(img, X(i) + 1, yy, INK) end end
  end
  for _, i in ipairs{0, w - 5} do local slope = y - L.round(i * h / w); for yy = slope - 40, slope - 1 do for k = 0, 4 do px(img, x + (dir == 1 and i or w - 5 - i) + k, yy, k == 0 and wd[lv + 3] or k == 4 and INK or yy == slope - 36 and INK or wd[lv + 1]) end end end
end

-- TILES ---------------------------------------------------------------------------------------------------------------
if want("tiles") then
  local w, H = 256, 32 * L.ROWS
  local b, m = new(w, H), new(w, H)
  L.seed(6)
  local function brick(x, y, dark)
    local row = y // 6
    local ox = (x + (row % 2) * 8) % 256
    local bx, id = ox % 16, L.noise(ox // 16, row % 5, 1, 56, 16)
    if y % 32 > 29 then row = 5; bx = ox % 16 end
    if bx == 0 or y % 6 == 0 then return INK end
    local c = id > 0.75 and W[2] or id > 0.3 and W[1] or C[1]
    if y % 6 == 1 and id > 0.4 then c = id > 0.7 and W[3] or W[2] end
    return c
  end
  local function inner(x, y)
    local pl = L.noise(x, y, 16, 57, 16, 2) * 0.86 + L.noise(x, y, 4, 58, 64, 8) * 0.14
    local c = brick(x, y)
    if pl > 0.65 then c = pl > 0.73 and C[3] or C[2]; if pl < 0.66 then c = C[4] end end
    return c
  end
  local function ashlar(x, y)
    local row = y // 16
    local ox = (x + row * 16) % 256
    local u, v, id = ox % 32, y % 16, L.noise(ox // 32, row, 1, 66, 8)
    if u == 0 or v == 0 then return C[1] end
    local n = L.noise(x, y, 8, 67, 32, 4) * 0.65 + L.noise(x, y, 4, 68, 64, 8) * 0.35
    local c = (u == 1 or v == 1) and C[4] or (u == 31 or v == 15) and C[2] or C[3]
    if id > 0.66 and c == C[3] and n > 0.5 then c = S[4] end
    if n < 0.24 then c = C[2] elseif n > 0.76 and v > 2 then c = C[4] end
    return c
  end
  for x = 0, w - 1 do for y = 0, 31 do
    px(b, x, y, inner(x, y))
    -- Row 1: polished boards over joists
    local c = inner(x, y)
    local bd, wear = (x + (y // 3) * 9) % 32, L.noise(x, 0, 8, 53, 32)
    if y == 0 then c = wear > 0.72 and C[5] or C[6] elseif y == 1 then c = C[5]
    elseif y < 5 then c = bd == 0 and INK or L.noise(x, y * 3, 8, 54, 32) > 0.6 and C[3] or C[4]
    elseif y == 5 then c = INK
    elseif y < 13 then
      local j = x % 32
      c = (j < 12 and y < 12) and ((y == 6 or j == 0) and W[3] or j == 11 and INK or (j + y) % 5 == 0 and W[1] or W[2]) or (y < 12 and C[1] or INK)
    end
    px(b, x, 32 + y, c)
    -- Row 2: stucco cornice
    c = inner(x, y)
    if y > 16 then
      local gone = L.noise(x, 2, 16, 59, 16) > 0.7
      local k = y == 17 and 0 or y < 20 and 5 or y == 20 and 2 or y < 25 and (x % 8 < 5 and (y == 21 and 5 or 4) or 1) or y == 25 and 5 or y < 29 and 3 or y == 29 and 2 or 0
      if gone and y > 20 then k = y > 29 and 0 or L.noise(x, y, 4, 60, 64) > 0.5 and 2 or 1 end
      c = k == 0 and INK or C[k]
    end
    px(b, x, 64 + y, c)
    -- Rows 6 and 7: dressed stone outside, with a pale coping
    px(b, x, 224 + y, ashlar(x, y))
    c = ashlar(x, y)
    if y < 14 then
      local jt = x % 64 == 0
      c = y == 0 and (wear > 0.7 and S[6] or S[7]) or y < 3 and (jt and S[3] or S[6]) or y < 6 and (jt and INK or L.noise(x, y, 8, 61, 32) > 0.62 and S[4] or S[5]) or y == 6 and INK or y < 9 and C[4] or y == 9 and C[2] or y < 13 and (x % 16 < 10 and C[3] or C[1]) or INK
    end
    px(b, x, 192 + y, c)
  end end
  for x = 0, w - 1 do -- moss on the outside stone
    local k = L.noise(x, 9, 16, 62, 16) * 0.7 + L.noise(x, 9, 4, 63, 64) * 0.3
    if k > 0.6 then local d = math.floor((k - 0.6) * 40); for y = 0, d do px(m, x, 192 + y, M[y == 0 and 5 or y < d * 0.5 and 4 or 3]) end; if d > 3 and L.rnd() > 0.75 then strand(m, x, 192 + d, L.irnd(4, 12), 2) end end
  end
  for y = 0, 31 do -- edges
    local e = 2 + math.floor(L.noise(3, y, 6, 64, nil, 5) * 3)
    px(b, 0, 96 + y, C[5]); for i = 1, e do px(b, i, 96 + y, C[4]) end; px(b, e + 1, 96 + y, C[2])
    px(b, 63, 96 + y, INK); for i = 1, e do px(b, 63 - i, 96 + y, C[2]) end
  end
  -- Litter: plaster, paper, glass, a dropped key, ferns
  local function lump(x, y, lw, lh, r) for j = 0, lh - 1 do for i = 0, lw - 1 do if i + j > 0 and not (j == 0 and i == lw - 1) then px(b, x + i, y + j, j == 0 and r[3] or i > lw * 0.6 and r[1] or r[2]) end end end end
  local pl = { C[3], C[4], C[6] }
  for r = 0, 6 do lump(66 + r * 4, 124 - (r % 3), 5, 4 + r % 3, pl) end; lump(76, 119, 8, 5, pl)
  for _, p in ipairs{{98, 125, 8}, {108, 124, 9}, {118, 126, 8}} do rect(b, p[1], p[2], p[3], 1, C[6]); rect(b, p[1] + 1, p[2] + 1, p[3], 1, B[5]); rect(b, p[1], 127, p[3] + 1, 1, C[4]) end
  for _, p in ipairs{{132, 6}, {138, 3}, {143, 8}, {149, 4}, {154, 5}} do for j = 0, p[2] do px(b, p[1] + j // 2, 127 - j, T[j == p[2] and 6 or 4]); px(b, p[1] + 1 + j // 3, 127 - j, T[3]) end end
  fern(m, 176, 127, 9, 6, 2)
  lump(196, 122, 7, 6, pl); lump(204, 125, 12, 3, { W[1], W[2], W[4] }); rect(b, 214, 121, 7, 7, C[2]); rect(b, 214, 121, 7, 1, C[5]); rect(b, 216, 123, 3, 1, C[4])
  fern(m, 240, 127, 7, 5, 2); lump(230, 125, 5, 3, pl)
  -- Row 4: torn paper, wires, laths, webs
  L.seed(33)
  for i = 0, 7 do
    local x0 = i * 32
    if i % 4 == 0 then for k = 0, 1 do local sx, len, wide = x0 + 5 + k * 15, k == 0 and 11 + i * 2 or 5, k == 0 and 9 or 5; for j = 0, len do local o = math.floor(math.sin(j / len * 2.2) * 2); local ww = wide - math.floor(L.noise(j, i + k, 3, 91) * 3); rect(b, sx + o, 128 + j, ww, 1, j > len - 3 and C[4] or ((j + i) % 6 < 2 and D[2] or D[1])); px(b, sx + o, 128 + j, INK); px(b, sx + o + ww - 1, 128 + j, W[2]) end end
    elseif i % 4 == 1 then for k = 0, 1 do local sx, len = x0 + 8 + k * 12, L.irnd(8, 22); for j = 0, len do px(b, sx + math.floor(math.sin(j / 5 + k) * 2), 128 + j, j > len - 3 and C[6] or C[1]) end end
    elseif i % 4 == 2 then for k = 0, 3 do line(b, x0 + 3 + k * 7, 128, x0 + 5 + k * 7 + L.irnd(-3, 3), 131 + L.irnd(2, 9), W[k % 2 + 2]) end
    else for _ = 1, 5 do strand(m, x0 + L.irnd(4, 27), 128, L.irnd(5, 20), L.irnd(1, 2)) end end
  end
  -- Row 5: decals
  for i = 0, 7 do
    local x0, y0 = i * 32, 160
    if i < 3 then for j = 0, 3 do for k = 0, 2 do if L.rnd() > 0.3 then local bx, by = x0 + 2 + k * 9 + (j % 2) * 3, y0 + 5 + j * 6; rect(b, bx, by, 8, 5, W[1 + (k + j) % 2]); rect(b, bx, by, 8, 1, W[3 - (k + j) % 2]) end end end
    elseif i < 5 then for x = 0, 31 do for j = 0, 5 do px(b, x0 + x, y0 + 12 + j, j == 0 and INK or j == 5 and INK or (j == 1 and W[3]) or (L.noise(x0 + x, j * 3, 8, 71) > 0.6 and W[1] or W[2])) end end
    elseif i == 5 then for x = 0, 31 do rect(b, x0 + x, y0 + 14, 1, 4, C[3]); px(b, x0 + x, y0 + 14, C[5]); px(b, x0 + x, y0 + 18, INK) end; rect(b, x0 + 13, y0 + 12, 5, 8, C[4]); rect(b, x0 + 13, y0 + 12, 1, 8, C[5])
    else local x, y = x0 + 16, y0 + 2; for _ = 0, 25 do px(b, x, y, INK); px(b, x + 1, y, C[4]); y = y + 1; x = L.clamp(x + L.irnd(-1, 1), x0 + 3, x0 + 28) end end
  end
  -- Row 8: landing with a worn stair carpet and a turned front
  for x = 0, w - 1 do
    local u, wear = x % 32, L.noise(x, 1, 8, 72, 32)
    local carpet = wear < 0.66
    px(b, x, 256, C[6]); px(b, x, 257, carpet and D[4] or C[5])
    for y = 2, 3 do px(b, x, 256 + y, carpet and (x % 8 < 2 and G[1] or D[3]) or C[4]) end
    px(b, x, 260, INK)
    for y = 5, 9 do px(b, x, 256 + y, y == 5 and W[4] or y == 9 and W[1] or (u > 3 and u < 28 and y > 6 and y < 9) and W[2] or W[3]) end
    px(b, x, 266, INK)
    local t = x % 16
    if t < 4 then for y = 11, 14 do if t < 4 - (y - 11) then px(b, x, 256 + y, t == 0 and W[3] or W[2]) end end end
  end
  for _, x in ipairs{0, 251} do for y = 0, 13 do for i = 0, 4 do px(b, x + i, 256 + y, (i == 0 or i == 4 or y == 13) and INK or y == 0 and C[6] or y == 1 and C[5] or i == 1 and W[4] or W[2]) end end end
  -- Row 9: rotten boards
  L.brittle(b, 288, { W[1], W[2], W[3], C[4], C[5], C[6] }, W[1], 82)
  save("tiles", {{"walls", b}, {"growth", m}}, w, H)
end

-- CITY from above -------------------------------------------------------------------------------------------------------
if want("city") then
  local w, H = 960, 448
  local img = new(w, H)
  L.seed(3)
  local hy = 196 -- roofs of the far city
  local list = {}
  for i = 0, 46 do list[#list + 1] = { L.irnd(0, w), L.irnd(16, 54), hy + L.irnd(-34, 40), L.irnd(0, 5) } end
  for _, q in ipairs{{96, 44, 92, 1}, {250, 30, 128, 2}, {430, 56, 76, 1}, {612, 34, 112, 2}, {770, 62, 100, 3}, {884, 26, 134, 2}} do list[#list + 1] = q end
  table.sort(list, function(a, b) return a[3] < b[3] end)
  local function p(x, y, c) px(img, x % w, y, c) end
  for y = 40, 330 do for x = 0, w - 1 do
    local v = (y - 40) / 176 + (L.noise(x, y * 3, 60, 25, 16) - 0.5) * 0.62 + (L.noise(x, y * 3, 20, 26, 48) - 0.5) * 0.22
    local c = v > 0.98 and G[1] or v > 0.76 and C[6] or v > 0.62 and C[5] or nil
    if c then px(img, x, y, c) end
  end end
  for n, t in ipairs(list) do
    local x0, bw, top, kind = t[1], t[2], t[3], t[4]
    for i = 0, bw - 1 do
      local e = math.min(i, bw - 1 - i)
      local ty = top + (kind == 1 and (e < bw * 0.14 and 44 or e < bw * 0.28 and 20 or 0) or kind == 2 and math.max(0, 26 - e * 2) or 0)
      for y = ty, H - 1 do
        local c = i < 3 and C[5] or i > bw * 0.72 and U[2] or U[3]
        if i % 6 > 1 and i % 6 < 5 and (y - top) % 10 > 3 and (y - top) % 10 < 8 and L.noise(i // 6, (y - top) // 10, 1, 22 + n) > 0.35 then c = i > bw * 0.72 and U[1] or U[2] end
        if y == ty then c = C[6] elseif y == ty + 1 then c = S[5] end
        local fog = (y - 236) / 120 + (L.noise(x0 + i, y * 2, 24, 23) - 0.5) * 0.5 - (n / #list) * 0.42
        if fog > 0.66 then c = S[6] elseif fog > 0.42 then c = (c == U[3] or c == C[5]) and S[5] or U[3] end
        p(x0 + i, y, c)
      end
    end
    if kind == 2 then for y = 0, 26 do p(x0 + bw // 2, top - y, U[3]) end end
    if kind == 1 then for y = 0, 15 do p(x0 + bw // 2, top - y, U[3]); p(x0 + bw // 2 + 1, top - y, U[2]) end end
  end
  -- a dome and a bridge, landmarks
  for y = -30, 0 do local r = math.sqrt(900 - y * y); for x = -r, r do p(540 + math.floor(x), 206 + y, x < -r * 0.5 and C[5] or x > r * 0.4 and U[2] or (math.floor(x) % 9 == 0) and U[2] or U[3]) end end
  for y = 206, 300 do for x = -34, 34 do if y > 212 or true then p(540 + x, y, y == 206 and C[5] or (x % 11 < 4 and y > 212 and y < 240) and U[2] or x < -26 and S[5] or U[3]) end end end
  rect(img, 538, 164, 4, 14, U[3])
  for x = 0, w - 1 do -- evening haze between the streets
    local top = 330 + math.floor(L.noise(x, 0, 40, 24, 24) * 30)
    for y = top, H - 1 do if y > top + 6 or (x + y) % 2 == 0 then px(img, x, y, y > top + 40 and S[5] or S[6]) end end
  end
  save("city", {{"towers", img}}, w, H)
end

-- ROOFS across the road: nearer, seen a little from above ------------------------------------------------------------------
if want("roofs") then
  local w, H = 1184, 512
  local img, g = new(w, H), new(w, H)
  L.seed(8)
  local function p(x, y, c) px(img, x % w, y, c) end
  local function block(x0, bw, top, deep, n)
    local bay, fl = L.irnd(17, 22), L.irnd(28, 32)
    for i = 0, bw - 1 do
      local bite = L.noise(x0 + i, 0, 11, 40 + n) > 0.72 and math.floor(L.noise(x0 + i, 0, 4, 41 + n) * 22) or 0
      for y = top - deep, H - 1 do
        local v, c = y - top, nil
        if v < 0 then -- the roof itself
          local inset = math.floor(-v * 0.7)
          if i >= inset and i < bw - inset // 2 then c = v == -deep and S[4] or L.noise(x0 + i, y * 2, 13, 42 + n) > 0.6 and U[1] or U[2]; if i == inset then c = S[4] end end
        elseif v < bite and v < 40 then c = v == 0 and S[2] or U[1]
        else
          local f, u = (v - 14) % fl, i % bay
          c = i < 3 and S[4] or i > bw - 12 and U[1] or S[3]
          if L.noise(x0 + i, y, 26, 43 + n) > 0.6 and c == S[3] then c = U[2] end
          if v < 3 then c = C[4] elseif v < 9 then c = S[4] elseif v == 9 then c = INK
          elseif v > 14 then
            if f > 7 and f < 23 and u > 4 and u < bay - 5 and i > 5 and i < bw - 14 then
              local id = L.noise(i // bay, (v - 14) // fl, 1, 44 + n)
              c = (f == 8 or u == 5) and INK or id > 0.94 and v < 170 and G[1] or id > 0.6 and (u + f) % 9 < 4 and T[2] or f == 15 and U[1] or S[1]
            elseif f > 22 and f < 25 and u > 2 and u < bay - 3 and i < bw - 12 then c = f == 23 and S[4] or INK
            elseif f == 1 then c = U[1] end
          end
          if bite > 0 and v < bite + 3 then c = S[2] end
        end
        if c then
          if y > 400 + L.noise(x0 + i, y, 22, 47) * 60 and c ~= INK then c = c == S[1] and U[1] or U[2] end
          p(x0 + i, y, c)
        end
      end
      if L.rnd() > 0.9 then strand(g, (x0 + i) % w, top + 6 + L.irnd(0, 3) * fl, L.irnd(8, 40), 1) end
    end
  end
  local function tank(x, y, r)
    for _, o in ipairs{-r + 2, 0, r - 2} do for j = 0, 16 do p(x + o, y - j, S[2]); p(x + o + 1, y - j, U[1]) end end
    for j = 16, 44 do for i = -r, r do p(x + i, y - j, (j % 9 == 0) and U[1] or i < -r * 0.5 and S[4] or i > r * 0.5 and S[2] or i % 5 == 0 and S[2] or S[3]) end end
    for j = 0, r do for i = -(r - j), r - j do p(x + i, y - 45 - j // 2, i < 0 and S[4] or S[3]) end end
  end
  local function stacks(x, y, n) for k = 0, n - 1 do local h = 18 + k % 2 * 6; for j = 0, h do for i = 0, 6 do p(x + k * 10 + i, y - j, j > h - 3 and S[4] or i < 2 and W[2] or i > 4 and S[1] or W[1]) end end end end
  block(20, 150, 66, 20, 1); block(330, 130, 84, 18, 2); block(610, 176, 46, 24, 3); block(930, 140, 74, 18, 4)
  tank(90, 58, 17); stacks(380, 78, 3); stacks(720, 36, 4); tank(1010, 66, 15)
  block(150, 196, 118, 26, 5); block(440, 190, 132, 26, 6); block(770, 180, 112, 28, 7); block(1050, 170, 140, 24, 8)
  stacks(190, 108, 2); tank(290, 108, 15); stacks(560, 122, 3); tank(500, 122, 14); stacks(880, 100, 2); stacks(1110, 130, 3)
  -- fire stairs, a painted wall, a front that fell off, blinds and boards
  local function stairs(x, y0, y1, w)
    for y = y0, y1, 30 do
      for i = 0, w do p(x + i, y, S[4]); p(x + i, y + 1, S[1]); p(x + i, y - 9, S[3]); if i % 5 == 0 then for j = 1, 8 do p(x + i, y - j, S[2]) end end end
      for i = 0, 29 do local q = (y // 30) % 2 == 0 and x + 4 + i * (w - 8) // 30 or x + w - 4 - i * (w - 8) // 30; p(q, y + i, S[4]); p(q + 1, y + i, S[2]) end
    end
  end
  stairs(214, 176, 420, 44); stairs(812, 168, 420, 40); stairs(1120, 196, 420, 40); stairs(690, 110, 420, 38)
  for y = 176, 268 do for i = 0, 82 do -- advertisement for something nobody can buy any more
    local x = 480 + i
    if L.noise(x, y, 9, 71) > 0.3 then p(x, y, (i < 2 or i > 80 or y < 178 or y > 266) and C[4] or (i - 41) ^ 2 + (y - 212) ^ 2 < 520 and ((i - 41) ^ 2 + (y - 212) ^ 2 < 330 and C[4] or C[2]) or W[1]) end
  end end
  for i = 0, 22 do for j = 0, 14 do if j > 3 or i % 6 < 3 then p(510 + i, 206 + j, D[1]) end end end; text(img, "COFFEE", 494, 246, 2, C[4], 3)
  for y = 214, 330 do for i = 0, 74 do -- floors laid open
    local x = 940 + i - 100
    local d = L.noise(x, y, 14, 72) * 18 + math.abs(i - 37) * 0.55 + math.abs(y - 270) * 0.35
    if d < 34 then local f = (y - 214) % 30; p(x, y, d > 31 and S[4] or f < 3 and (f == 0 and S[4] or S[1]) or (i // 25 + (y - 214) // 30) % 3 == 0 and D[1] or (i % 25 == 0) and S[2] or (i // 25 + (y - 214) // 30) % 3 == 1 and T[1] or U[1]) end
  end end
  for k = 0, 34 do
    local x, y, q = L.irnd(0, w), 170 + L.irnd(0, 230), L.irnd(1, 3)
    if q == 1 then for i = 0, 12 do for j = 0, 3 do p(x + i, y + i // 5 + j, j == 0 and W[2] or W[1]) end end; for i = 0, 12 do for j = 0, 3 do p(x + i, y + 7 - i // 5 + j, j == 0 and W[2] or W[1]) end end
    elseif q == 2 then for i = 0, 9 do for j = 0, 11 do if j < 9 or i % 3 < 2 then p(x + i, y + j, i % 3 == 0 and C[2] or C[3]) end end end
    else for i = -6, 6 do for j = 0, 9 do if L.noise(x + i, y + j, 4, 73) > 0.4 then p(x + i, y + j, j < 2 and M[3] or M[2]) end end end end
  end
  -- skylight and washing somebody still hangs out
  for i = 0, 40 do for j = 0, 12 - (i % 14 == 0 and 0 or 0) do p(800 + i + j // 2, 100 - j, (i % 8 == 0 or j == 12) and S[4] or T[2]) end end
  line(img, 200, 86, 286, 80, U[1])
  for k, c in ipairs{C[4], D[2], S[5], C[3], S[5]} do local x = 204 + k * 13; rect(img, x, 88 - k // 2 + (k % 2), 8, 10 + k % 3 * 3, c); rect(img, x + 6, 88 - k // 2 + (k % 2), 2, 10 + k % 3 * 3, U[2]) end
  for x = 0, w - 1 do -- mist in the street
    local top = 430 + math.floor(L.noise(x, 0, 37, 48, 32) * 36)
    for y = top, H - 1 do if y > top + 8 or (x + y) % 2 == 0 then px(img, x, y, y > top + 26 and U[3] or U[2]) end end
  end
  save("roofs", {{"blocks", img}, {"growth", g}}, w, H)
end

-- LOBBY: x 6 to 33, y 6 to 14 -------------------------------------------------------------------------------------------------
if want("lobby") then
  local w, H = 864, 256
  local img, front = new(w, H), new(w, H)
  L.seed(21)
  local function X(t) return math.floor((t - 6) * 32) end
  local lamps = {{X(9), 96, 90, 0.8}, {X(16.6), 70, 130, 0.9}, {X(21.4), 156, 95}, {X(27.4), 156, 95}, {X(24.4), 60, 80, 0.6}, {X(31.5), 40, 90, 0.7}, {X(31.5), 190, 70, 0.5}}
  local li = lighting(lamps, 0.2, 401)
  -- ceiling space over the boards
  for y = 0, 31 do for x = 0, w - 1 do px(img, x, y, x % 24 < 6 and (x % 24 == 0 and W[3] or W[2]) or y % 9 == 0 and INK or (y // 9 + x // 24) % 2 == 0 and W[1] or C[1]) end end
  papered(img, 0, 32, w, H - 32, { light = li, salt = 402, worn = 0.7 })
  cornice(img, 0, 32, w, li)
  dado(img, 0, 198, w, 58, li, 44)
  -- tall window to the street, half boarded
  window(img, X(11.9), 44, 58, 192, li, 411, 4)
  for k, q in ipairs{{-46, 150, 44, 141}, {-44, 172, 46, 166}, {-46, 186, 45, 189}} do
    local x0 = X(11.9)
    for i = q[1], q[3] do local y = L.round(L.lerp(q[2], q[4], (i - q[1]) / 90)); for j = 0, 9 do px(img, x0 + i, y + j, j == 0 and C[4] or j == 9 and INK or L.noise(i, j * 5 + k * 40, 9, 412) > 0.6 and W[1] or W[2]) end end
    px(img, x0 + q[1] + 3, q[2] + 4, B[4]); px(img, x0 + q[3] - 3, q[4] + 4, B[4])
  end
  curtain(front, X(11.9) - 58, 52, 26, 140, 413, -0.7, nil, li); curtain(front, X(11.9) + 32, 52, 26, 120, 414, 0.7, nil, li)
  for x = X(11.9) - 60, X(11.9) + 60 do rect(front, x, 49, 1, 3, x % 9 < 2 and C[6] or C[4]); px(front, x, 52, INK) end
  -- entrance: brass revolving doors in the thickness of the wall
  for y = 160, 255 do for x = 0, 66 do
    local u = x % 33
    local c = (u < 3 or y < 166 or y > 249 or (y > 206 and y < 211)) and ((u == 0 or y == 160 or y == 207) and C[6] or (u == 2 or y == 165) and INK or C[4]) or ((x + y) % 37 < 5 and T[3] or L.noise(x, y, 12, 415) > 0.62 and INK or T[1])
    if u == 26 and y > 190 and y < 230 then c = C[5] end
    px(img, x, y, c)
  end end
  -- the clock that stopped, over the hall
  local cx, cy = X(16.6), 96
  for y = -34, 34 do for x = -34, 34 do
    local d = math.sqrt(x * x + y * y)
    if d < 34 then
      local c = d > 32.5 and INK or d > 29 and (x + y < 0 and C[6] or C[4]) or d > 27.5 and INK or (y > 6 and L.noise(x + 40, y + 40, 9, 416) > 0.56) and C[4] or C[5]
      local a = math.atan(y, x) / (math.pi / 6)
      if d > 20 and d < 26 and math.abs(a - L.round(a)) * d < 1.6 then c = C[1] end
      px(img, cx + x, cy + y, c)
    end
  end end
  for i = 0, 15 do px(img, cx - i, cy - i // 2, INK); px(img, cx - i, cy - i // 2 + 1, INK) end
  for i = 0, 21 do px(img, cx + i // 5, cy - i, INK) end
  rect(img, cx - 1, cy - 1, 4, 4, INK)
  line(img, cx + 8, cy - 25, cx - 4, cy + 8, C[3]); line(img, cx - 4, cy + 8, cx + 9, cy + 22, C[3])
  for i = -44, 44 do local y = cy + 40 + math.floor((44 - math.abs(i)) * 0.12); rect(img, cx + i, y, 1, 4, i % 11 == 0 and C[5] or C[4]); px(img, cx + i, y + 4, INK) end
  text(img, "MERIDIAN", cx - 35, cy + 52, 2, function(x, y) return L.noise(x, y, 5, 417) > 0.3 and C[5] or nil end)
  -- upper storey along the gallery: doors and frames
  door(img, X(20.2), 128, "403", li, { w = 40, h = 70 }); door(img, X(27.4), 128, "404", li, { w = 40, h = 70 })
  frame(img, X(22.6), 68, 40, 32, li, function(i, j, lv) return j > 20 + math.sin(i / 5) * 3 and at(M, lv) or j > 14 + math.sin(i / 3 + 2) * 3 and U[2] or (i - 26) ^ 2 + (j - 10) ^ 2 < 16 and C[5] or at(C, lv + 1) end)
  frame(img, X(25.2), 62, 28, 38, li, function(i, j, lv) local d = (i - 14) ^ 2 + (j - 14) ^ 2; return d < 26 and C[5] or (j > 20 and math.abs(i - 14) < 4 + (j - 20) * 0.6) and at(C, 1) or at(M, 1) end)
  -- reception: pigeonholes with a few keys left, desk, bell
  local rx, rw = X(20.3), 252
  for y = 146, 206 do for x = 0, rw - 1 do
    local u, v = x % 14, (y - 148) % 14
    local lv = li(rx + x, y)
    local c = (y < 148 or x < 3 or x > rw - 4) and at(W, lv + 2) or (u < 2 or v < 2) and ((u == 0 or v == 0) and at(W, lv + 1) or at(W, lv)) or v == 2 and INK or at({ INK, C[1], C[2] }, lv)
    px(img, rx + x, y, c)
  end end
  for gy = 0, 3 do for gx = 0, 17 do
    local id, x, y = L.rnd(), rx + gx * 14, 148 + gy * 14
    if x > rx and x < rx + rw - 14 then
      if id > 0.72 then rect(img, x + 6, y + 3, 2, 5, C[5]); rect(img, x + 5, y + 8, 5, 3, D[3]) elseif id > 0.5 then rect(img, x + 3, y + 9, 9, 2, C[5]); rect(img, x + 4, y + 8, 7, 1, C[6]) elseif id > 0.42 then line(img, x + 3, y + 11, x + 11, y + 4, C[5]) end
    end
  end end
  for i = 0, 2 do for j = 0, 13 do px(img, rx + 128 + i * 14 - j // 3, 150 + j * 3, INK) end end -- a shelf that slipped
  for x = -12, rw + 11 do for y = 0, 47 do
    local lv, u = li(rx + x, 208 + y), (x + 12) % 46
    local r = { C[1], W[1], W[2], W[3], C[4], C[5] }
    local k = y == 0 and lv + 4 or y < 4 and lv + 3 or y == 4 and 1 or y > 42 and 1 or (u < 4 and lv + 2 or (u == 4 or y == 8) and 1 or (u == 45 or y == 38) and lv + 2 or u > 12 and u < 38 and y > 15 and y < 31 and lv + ((u == 13 or y == 16) and 0 or 1) or lv + 1)
    if y > 3 and (x == -12 or x == rw + 11) then k = 1 end
    px(img, rx + x, 208 + y, at(r, math.max(1, k)))
  end end
  for j = 0, 4 do rect(img, rx + 60 - j, 203 + j, 1 + j * 2, 1, j == 0 and C[6] or C[5]) end; px(img, rx + 60, 202, INK) -- bell
  rect(img, rx + 150, 200, 34, 8, INK); rect(img, rx + 151, 201, 32, 3, C[6]); rect(img, rx + 151, 204, 32, 3, D[2]); rect(img, rx + 166, 201, 1, 6, INK) -- guest book
  rect(img, rx + 92, 133, 70, 13, INK); rect(img, rx + 93, 134, 68, 11, C[2]); text(img, "RECEPTION", rx + 99, 137, 1, C[5], 3)
  for _, x in ipairs{21.4, 27.4} do sconce(img, X(x), 150, x > 22) end
  -- beam under the gallery
  for x = X(19), w - 1 do for y = 128, 143 do local lv = li(x, y + 6); px(img, x, y, (y == 143 or y == 128) and INK or y == 129 and at(W, lv + 2) or y == 141 and at(W, lv + 1) or at(W, lv)) end end
  for _, x in ipairs{19.6, 29.6} do column(img, X(x), 8, 144, 256, li) end
  -- stairs behind the landings
  flight(img, X(28.4), 256, 144, 64, 1, li); flight(img, X(30), 192, 96, 64, -1, li); flight(img, X(30), 128, 96, 64, 1, li); flight(img, X(30), 64, 96, 64, -1, li)
  column(img, X(8.8), 13, 46, 256, li, true); column(img, X(14.7), 13, 46, 256, li, true); column(img, X(18.5), 13, 46, 256, li, true)
  sconce(img, X(9.7) + 6, 120, true)
  -- plaster and broken things along the skirting
  for x = 60, w - 1 do local h = math.floor((n2(x, 0, 30, 13, 418) - 0.52) * 46); for j = 0, h do px(front, x, 255 - j, j == h and C[4] or L.noise(x, j * 2, 5, 419) > 0.55 and C[2] or C[3]) end end
  for _, x in ipairs{8.9, 14.8, 18.7} do for _ = 1, 5 do strand(front, X(x) + L.irnd(-14, 14), 58 + L.irnd(0, 6), L.irnd(16, 90), 1) end end
  save("lobby", {{"wall", img}, {"front", front}}, w, H)
end

-- CORRIDOR: x 8 to 33, y 2 to 6 ----------------------------------------------------------------------------------------------
if want("corridor") then
  local w, H = 800, 128
  local img = new(w, H)
  L.seed(22)
  local function X(t) return math.floor((t - 8) * 32) end
  local li = lighting({{X(12.1), 46, 78}, {X(16.9), 46, 92}, {X(21.7), 46, 70, 0.6}, {X(28.4), 46, 88}, {X(32), 60, 60, 0.6}}, 0.2, 421)
  local hole = { X(25.3), 50 }
  papered(img, 0, 0, w, 88, { light = li, salt = 422, worn = 0.7, torn = function(x, y) local d = math.sqrt(((x - hole[1]) / 1.5) ^ 2 + (y - 40) ^ 2); return d < 62 and (62 - d) / 62 * 0.5 or 0 end })
  cornice(img, 0, 0, w, li)
  dado(img, 0, 84, w, 44, li, 32)
  -- the wall fell out: sky, studs and laths
  for y = 14, 100 do for x = hole[1] - 56, hole[1] + 56 do
    local d = math.sqrt(((x - hole[1]) / 1.4) ^ 2 + (y - 50) ^ 2) + (n2(x, y, 12, 4, 424) - 0.5) * 26
    if d < 32 then
      local s = (x - hole[1] + 64) % 32
      if s < 5 and L.noise(x // 32, y, 9, 425) > 0.3 then px(img, x, y, s == 0 and W[3] or s == 4 and INK or W[2])
      else px(img, x, y, 0) end
    elseif d < 34 then px(img, x, y, INK)
    elseif d < 41 and y > 14 then px(img, x, y, (y + x // 7) % 5 == 0 and INK or (y % 5 == 1 and W[3] or W[2])) end
  end end
  -- one door stands open: a guest room with its window gone
  local ox = X(18.6)
  for y = 50, 127 do for x = ox, ox + 45 do
    local c = y > 118 and W[1] or y > 116 and INK or D[1]
    if x > ox + 8 and x < ox + 34 and y > 58 and y < 96 then c = (x == ox + 9 or x == ox + 33 or y == 59 or y == 95) and C[4] or (x == ox + 21 or y == 74) and C[3] or 0 end
    if y > 100 and y <= 118 and x > ox + 4 then c = y < 103 and C[4] or y < 108 and C[5] or y < 113 and C[3] or W[1]; if x < ox + 9 then c = W[2] end end -- the bed
    px(img, x, y, c)
  end end
  door(img, ox, 128, nil, li, { w = 46, h = 78, open = true })
  for y = 52, 127 do for i = 0, 9 do local yy = y + i // 3; if yy < 128 then px(img, ox + 45 - i, yy, i == 9 and INK or i == 8 and W[3] or (y > 60 and y < 82 or y > 92 and y < 118) and i > 2 and i < 7 and W[1] or W[2]) end end end
  curtain(img, ox + 9, 60, 9, 34, 426, -0.5)
  door(img, X(13.4), 128, "417", li); door(img, X(21.2) + 6, 128, "415", li); door(img, X(28.9) + 8, 128, "413", li)
  -- a note under the number everybody asks about, and a tray that was never collected
  rect(img, X(13.4) + 16, 76, 11, 13, INK); rect(img, X(13.4) + 17, 77, 9, 11, C[6]); for j = 0, 3 do rect(img, X(13.4) + 18, 79 + j * 2, 7 - j % 2 * 2, 1, C[3]) end
  rect(img, X(15.5), 121, 26, 2, B[4]); rect(img, X(15.5), 123, 26, 1, INK); rect(img, X(15.5) + 4, 116, 8, 5, C[5]); rect(img, X(15.5) + 4, 116, 8, 1, C[6]); for j = 0, 5 do rect(img, X(15.5) + 21 - (5 - j), 115 + j, (5 - j) * 2 - 1, 1, B[3]) end
  for _, q in ipairs{{12.1, true}, {16.9, true}, {21.0, false}, {28.4, true}} do sconce(img, X(q[1]), 46, q[2]) end
  frame(img, X(10.6), 40, 26, 32, li, function(i, j, lv) return (i - 13) ^ 2 + (j - 12) ^ 2 < 24 and C[5] or (j > 17 and math.abs(i - 13) < 3 + (j - 17) * 0.6) and at(U, 2) or at(C, lv + 1) end)
  frame(img, X(17.45), 44, 22, 26, li, function(i, j, lv) return j > 16 and at(M, lv) or i > 9 and i < 13 and j > 7 and W[2] or at(C, lv + 1) end)
  for x = 0, w - 1 do local h = math.floor((n2(x, 0, 26, 13, 428) - 0.56) * 40); for j = 0, h do px(img, x, 127 - j, j == h and C[4] or L.noise(x, j * 2, 5, 429) > 0.55 and C[2] or C[3]) end end
  save("corridor", {{"wall", img}}, w, H)
end

-- STAIRWELL: x 8 to 11, y -8 to 6 ---------------------------------------------------------------------------------------------
if want("stairs") then
  local w, H = 128, 448
  local img = new(w, H)
  L.seed(23)
  local li = lighting({{48, 236, 100}, {48, 60, 90, 0.6}, {60, 400, 80, 0.8}}, 0.2, 431)
  papered(img, 0, 0, w, H, { light = li, salt = 432, worn = 0.68 })
  cornice(img, 0, 0, w, li)
  window(img, 48, 25, 34, 178, li, 433, 3)
  curtain(img, 14, 34, 16, 130, 434, -0.6, nil, li)
  dado(img, 0, 212, w, 44, li, 32)
  for x = 0, w - 1 do for y = 256, 262 do px(img, x, y, y == 256 and at(C, 4) or y == 262 and INK or W[2]) end end
  flight(img, 0, 320, 96, 64, 1, li); flight(img, 0, 384, 96, 64, -1, li); flight(img, 0, 448, 96, 64, 1, li)
  for y = 14, 40 do px(img, 48, y, INK) end
  save("stairs", {{"wall", img}}, w, H)
end

-- LINEN CLOSET: x 33 to 38, y 2 to 6 --------------------------------------------------------------------------------------------
if want("linen") then
  local w, H = 160, 128
  local img = new(w, H)
  L.seed(24)
  local li = lighting({{84, 26, 110}}, 0.24, 441)
  for y = 0, H - 1 do for x = 0, w - 1 do -- whitewashed boards
    local lv = li(x, y)
    local c = x % 16 == 0 and C[1] or x % 16 == 1 and at(C, lv + 2) or L.noise(x, y, 9, 442) > 0.64 and at(C, lv) or at(C, lv + 1)
    px(img, x, y, c)
  end end
  cornice(img, 0, 0, w, li)
  for k, sy in ipairs{42, 66, 90} do
    for x = 40, 156 do for j = 0, 4 do px(img, x, sy + j, j == 0 and C[5] or j == 4 and INK or W[3 - j // 2]) end end
    local x = 44
    while x < 144 do
      local bw, n = L.irnd(14, 22), L.irnd(2, 5)
      if L.rnd() > 0.2 then for f = 0, n - 1 do
        local r = L.rnd() > 0.8 and { D[1], D[2], D[3] } or { C[3], C[5], C[6] }
        local o = L.irnd(0, 2)
        rect(img, x + o, sy - 4 - f * 4, bw, 4, r[2]); rect(img, x + o, sy - 4 - f * 4, bw, 1, r[3]); rect(img, x + o, sy - 1 - f * 4, bw, 1, r[1]); px(img, x + o + bw - 1, sy - 3 - f * 4, r[1])
      end end
      x = x + bw + 4
    end
  end
  for _, x in ipairs{40, 98, 155} do rect(img, x, 24, 3, 104, W[2]); rect(img, x, 24, 1, 104, W[3]); rect(img, x + 2, 24, 1, 104, INK) end
  for i = 0, 26 do local len = 34 - math.abs(i - 12); for j = 0, len do px(img, 106 + i, 94 + j // 3 + j - j // 3, (math.sin(i * 0.8) > 0.4) and C[6] or math.sin(i * 0.8) < -0.5 and C[3] or C[5]) end end -- a sheet slipping off
  rect(img, 78, 10, 1, 12, INK); for j = 0, 6 do rect(img, 78 - 3 - j // 3, 20 + j, 7 + j // 3 * 2, 1, j < 5 and G[2] or G[1]) end
  save("linen", {{"wall", img}}, w, H)
end

-- BALLROOM: x 11 to 32, y -8 to 0 -------------------------------------------------------------------------------------------------
if want("ballroom") then
  local w, H = 672, 256
  local img, front = new(w, H), new(w, H)
  L.seed(25)
  local function X(t) return math.floor((t - 11) * 32) end
  local mid = X(21.5)
  local li = lighting({{mid, 120, 190, 0.8}, {X(14.5), 176, 90}, {X(28.5), 170, 100}, {X(14.5), 60, 90, 0.7}, {X(28.5), 60, 90, 0.7}}, 0.2, 451)
  papered(img, 0, 0, w, H, { light = li, salt = 452, worn = 0.73 })
  dado(img, 0, 214, w, 42, li, 48)
  -- coved ceiling with gilt ribs
  for x = 0, w - 1 do for y = 0, 21 do
    local lv = li(x, y + 14)
    local c = at(C, lv + 1)
    local u = (x - mid) % 48
    if u < 3 then c = u == 0 and C[5] or C[3] elseif y > 4 and y < 15 and u > 9 and u < 42 then c = (y == 5 or u == 10) and INK or (y == 14 or u == 41) and at(C, lv + 2) or (math.abs(u - 26) + math.abs(y - 10) * 2 < 6) and C[4] or at(D, lv) end
    if y == 0 or y == 17 or y == 21 then c = INK elseif y == 18 then c = C[5] elseif y > 18 then c = x % 6 < 4 and at(C, lv + 2) or C[1] end
    if L.noise(x, y, 20, 453) > 0.75 then c = y % 4 == 0 and INK or W[1] end
    px(img, x, y, c)
  end end
  -- five tall windows; the middle three are open to the sky
  for k, x in ipairs{18.05, 21.5, 24.95} do
    local cx = X(x)
    window(img, cx, 37, 30, 206, li, 460 + k * 7, 4)
    curtain(front, cx - 47, 34, 22, k == 2 and 150 or 168, 480 + k, -0.8, nil, li); curtain(front, cx + 26, 34, 22, k == 1 and 96 or 165, 485 + k, 0.8, nil, li)
    for i = -48, 48 do local sag = math.floor(math.abs(math.sin((i + 48) / 96 * math.pi * 3)) * 9); for j = 0, 6 + sag do px(front, cx + i, 27 + j, j == 0 and C[5] or j > 4 + sag and C[4] or (i + j) % 7 < 2 and D[2] or (i % 5 == 0) and INK or D[j < 5 and 3 or 2]) end end
  end
  for _, x in ipairs{16.32, 19.78, 23.22, 26.68} do -- gilt pilasters
    local cx = X(x)
    for y = 22, 213 do for i = -9, 9 do
      local lv = li(cx + i, y)
      local c = math.abs(i) == 9 and INK or i == -8 and at(C, lv + 3) or (i % 5 == 0 and y > 44 and y < 200) and at(C, lv) or at(C, lv + 1)
      if y < 42 then c = math.abs(i) == 9 and INK or (y == 22 or y == 41) and INK or ((i * i + (y - 32) * 3) % 7 < 3) and C[5] or C[3] end
      px(img, cx + i, y, c)
    end end
  end
  -- theatre boxes: a faded mural on the left, a cracked mirror on the right, both behind heavy drapes
  local mx = X(12.3)
  frame(img, mx, 34, 128, 82, li, function(i, j, lv)
    local h1, h2 = 50 + math.sin(i / 17) * 8 + math.sin(i / 7) * 2, 62 + math.sin(i / 11 + 1) * 6
    local c = j > h2 and at(M, 1 + lv // 2) or j > h1 and at(T, 1 + lv // 2) or (i - 84) ^ 2 + (j - 38) ^ 2 < 120 and C[5] or (j + math.sin(i / 9) * 3) % 13 < 3 and at(C, lv + 2) or at(C, lv + 1)
    if j > h1 - 16 and j < h1 + 3 and i > 24 and i < 48 and (i % 8 < 3 or j < h1 - 13) then c = C[4] end -- a temple
    if L.noise(mx + i, j, 13, 454) > 0.66 then c = PLASTER[lv + 1] end
    return c
  end)
  local rx = X(26.7)
  frame(img, rx, 34, 128, 82, li, function(i, j, lv)
    local c = (i + j) % 61 < 9 and T[2] or (i + j) % 61 < 12 and T[3] or L.noise(i, j, 15, 455) > 0.6 and U[1] or T[1]
    local a = math.atan(j - 30, i - 74) * 5 / math.pi
    local d = math.sqrt((i - 74) ^ 2 + (j - 30) ^ 2)
    if math.abs(a - L.round(a) + math.sin(d / 7 + L.round(a)) * 0.12) * d < 1.2 and d < 18 + (L.round(a) * 7) % 5 * 11 then c = T[3] end
    if d < 9 + L.noise(i, j, 4, 463) * 7 - 3 then c = W[1] end
    return c
  end)
  for _, q in ipairs{{12.05, 456}, {26.45, 457}} do
    local x = X(q[1])
    curtain(front, x, 26, 26, 104, q[2], -0.7, nil, li); curtain(front, x + 124, 26, 26, 104, q[2] + 4, 0.7, nil, li)
    for i = 0, 150 do local sag = math.floor(math.abs(math.sin(i / 150 * math.pi * 4)) * 11); for j = 0, 8 + sag do px(front, x + i, 22 + j, j == 0 and C[6] or j > 6 + sag and C[5] or (i + j) % 8 < 2 and D[2] or (i % 6 == 0) and INK or D[3]) end end
    sconce(img, x + 75, 160, true)
    -- the box's balustrade, behind whoever stands there
    for i = 0, 156 do local u = i % 9; for j = 0, 27 do local c = j < 3 and (j == 0 and C[5] or C[3]) or j == 3 and INK or j > 24 and C[3] or (u > 2 and u < 7) and ((j - 4) % 20 > 6 and (j - 4) % 20 < 14 and (u == 3 and C[4] or C[3]) or (u > 3 and u < 6) and C[3]); if c then px(front, x + i, 101 + j, c) end end end
  end
  -- back bar: mirror and what is left of the bottles
  local bx = X(27)
  for y = 146, 190 do for i = 0, 95 do px(img, bx + i, y, (y == 146 or i == 0 or i == 95) and C[4] or (y == 167 or y == 189) and C[5] or (y == 168 or y == 190) and INK or (i + y) % 40 < 6 and T[2] or T[1]) end end
  for _, sy in ipairs{166, 188} do local x = bx + 4; while x < bx + 88 do local h, c = L.irnd(9, 15), ({ M[3], W[3], T[3], C[4], D[2] })[L.irnd(1, 5)]; if L.rnd() > 0.35 then rect(img, x, sy - h + 5, 4, h - 4, c); rect(img, x + 1, sy - h, 2, 5, c); px(img, x, sy - h + 6, C[6]); rect(img, x + 4, sy - h + 5, 1, h - 4, INK) end; x = x + 7 end end
  for x = 0, w - 1 do local h = math.floor((n2(x, 0, 30, 13, 458) - 0.55) * 44); for j = 0, h do px(front, x, 255 - j, j == h and C[4] or L.noise(x, j * 2, 5, 459) > 0.55 and C[2] or C[3]) end end
  for _ = 1, 26 do local x = X(({18.05, 21.5, 24.95})[L.irnd(1, 3)]) + L.irnd(-36, 36); strand(front, x, 200 + L.irnd(0, 4), L.irnd(8, 30), 1) end
  save("ballroom", {{"wall", img}, {"drapes", front}}, w, H)
end

-- LIFT LOBBY: x 31 to 35, y -8 to 0 -------------------------------------------------------------------------------------------------
if want("liftlobby") then
  local w, H = 128, 256
  local img = new(w, H)
  L.seed(26)
  local li = lighting({{52, 120, 120}, {64, 60, 90, 0.7}}, 0.26, 501)
  papered(img, 0, 0, w, H, { light = li, salt = 502, worn = 0.72 })
  cornice(img, 0, 0, w, li)
  dado(img, 0, 208, w, 48, li, 32)
  -- the dial: which floor the lift thinks it is on
  local cx, cy = 63, 92
  for y = -30, 0 do for x = -30, 30 do local d = math.sqrt(x * x + y * y); if d < 30 then
    local c = d > 28.5 and INK or d > 25 and (x < 0 and C[6] or C[5]) or d > 24 and INK or C[2]
    local a = math.atan(-y, x) / math.pi * 6
    if d > 17 and d < 23 and math.abs(a - L.round(a)) * d < 1.3 then c = C[6] end
    px(img, cx + x, cy + y, c)
  end end end
  rect(img, cx - 31, cy, 63, 4, C[4]); rect(img, cx - 31, cy, 63, 1, C[6]); rect(img, cx - 31, cy + 4, 63, 1, INK)
  line(img, cx, cy - 1, cx + 15, cy - 14, D[4]); line(img, cx + 1, cy - 1, cx + 16, cy - 14, D[3]); rect(img, cx - 1, cy - 3, 4, 3, C[6])
  rect(img, cx - 20, 102, 41, 15, INK); rect(img, cx - 19, 103, 39, 13, C[2]); text(img, "LIFT", cx - 14, 105, 2, C[5])
  frame(img, 40, 128, 48, 52, li, function(i, j, lv) return i > 6 and i < 41 and (j - 7) % 8 < 2 and j > 6 and j < 44 and (i < 12 and C[6] or i < 41 - (j * 7) % 13 and C[4]) or C[1] end) -- where everything used to be
  save("liftlobby", {{"wall", img}}, w, H)
end

-- LIFT SHAFT: x 35 to 38, y -18 to 0 ---------------------------------------------------------------------------------------------------
if want("shaft") then
  local w, H = 96, 576
  local img = new(w, H)
  L.seed(27)
  local li = lighting({{80, 150, 120, 0.9}, {80, 340, 120, 0.9}, {10, 250, 90, 0.7}, {10, 510, 110, 0.9}}, 0.24, 511)
  for y = 0, H - 1 do for x = 0, w - 1 do
    local row = y // 7
    local ox = x + (row % 2) * 8
    local id, lv = L.noise(ox // 16, row, 1, 512), li(x, y)
    local r = { C[1], W[1], W[2], W[3] }
    local c = (ox % 16 == 0 or y % 7 == 0) and INK or at(r, lv + (id > 0.7 and 1 or 0) + (y % 7 == 1 and id > 0.4 and 1 or 0))
    if n2(x, y, 30, 7, 513) > 0.66 then c = at(C, lv + 1) end
    px(img, x, y, c)
  end end
  for y = 30, H - 1, 64 do for x = 0, w - 1 do for j = 0, 7 do px(img, x, y + j, j == 0 and S[5] or j == 7 and INK or j < 3 and S[3] or S[2]) end; if x % 12 == 6 then px(img, x, y + 4, S[5]) end end end
  for _, x in ipairs{7, 83} do for y = 0, H - 1 do for i = 0, 5 do px(img, x + i, y, i == 0 and S[5] or i == 5 and INK or (i == 2 or i == 3) and S[2] or (L.noise(x + i, y, 9, 514) > 0.6 and W[3] or S[4])) end; if y % 16 == 3 then rect(img, x + 1, y, 2, 1, S[6]) end end end
  for y = 0, H - 1 do px(img, 30, y, INK); px(img, 31, y, S[4]); px(img, 64, y, INK); px(img, 65, y, S[3]) end
  for i, t in ipairs{{"5", 214}, {"4", 420}} do text(img, t[1], 40, t[2], 6, function(x, y) return L.noise(x, y, 7, 515) > 0.34 and C[5] or nil end) end
  for y = 300, 380 do for x = 22, 40 do px(img, x, y, (x == 22 or x == 40 or y == 300 or y == 380) and INK or (y % 20 == 0) and INK or y % 20 == 1 and S[5] or x < 27 and S[4] or S[3]) end end -- counterweight
  for _ = 1, 12 do strand(img, L.irnd(2, w - 3), 38 + L.irnd(0, 7) * 64, L.irnd(8, 40), 1) end
  save("shaft", {{"shaft", img}}, w, H)
end

-- ATTIC: x 25 to 35, y -14 to -10 ----------------------------------------------------------------------------------------------------
if want("attic") then
  local w, H = 320, 128
  local img = new(w, H)
  L.seed(28)
  local li = lighting({{150, 52, 110}, {296, 70, 90, 0.8}}, 0.22, 521)
  local wd = { C[1], W[1], W[2], W[3], C[4], C[5] }
  for y = 0, H - 1 do for x = 0, w - 1 do
    local lv, b = li(x, y), y // 11
    local id = L.noise(b, x // 70, 1, 522)
    local c = y % 11 == 0 and INK or y % 11 == 1 and at(wd, lv + 2) or L.noise(x, y * 5, 12, 523) > 0.6 and at(wd, lv) or at(wd, lv + 1)
    if (x + math.floor(id * 60)) % 70 == 0 then c = INK end
    px(img, x, y, c)
  end end
  -- round window, no glass
  local cx, cy = 150, 50
  for y = -30, 30 do for x = -30, 30 do local d = math.sqrt(x * x + y * y); if d < 30 then
    px(img, cx + x, cy + y, d > 28.5 and INK or d > 24 and (y < 0 and C[5] or C[3]) or d > 23 and INK or (math.abs(x) < 1.5 or math.abs(y) < 1.5) and not (x > 0 and y > 0) and C[3] or (x < -4 and y > 4 and L.noise(x + 40, y + 40, 7, 524) > 0.45) and T[2] or 0) end
  end end
  -- rafters and posts
  local function beam(x0, y0, x1, y1, t) local n = math.max(math.abs(x1 - x0), math.abs(y1 - y0)); for i = 0, n do local x, y = L.round(L.lerp(x0, x1, i / n)), L.round(L.lerp(y0, y1, i / n)); for j = 0, t - 1 do local a, b = math.abs(x1 - x0) > math.abs(y1 - y0), li(x, y); px(img, a and x or x + j, a and y + j or y, j == 0 and at(wd, b + 3) or j == t - 1 and INK or at(wd, b + 1 + (j < 3 and 1 or 0))) end end end
  for _, x in ipairs{14, 92, 208, 286} do beam(x, 0, x, 127, 10); beam(x + 10, 34, x + 36, 9, 7); beam(x - 1, 34, x - 27, 9, 7) end
  beam(0, 6, 319, 6, 10)
  -- old sign and stacked frames
  local sx = 226
  for y = 66, 92 do for x = sx, sx + 52 do px(img, x, y, (x == sx or y == 66 or x == sx + 52 or y == 92) and INK or y == 67 and C[5] or L.noise(x, y, 8, 525) > 0.62 and C[3] or C[4]) end end
  text(img, "NO", sx + 6, 71, 1, D[3]); text(img, "VACANCY", sx + 6, 80, 1, D[2])
  for x = 0, w - 1 do local h = math.floor((n2(x, 0, 24, 13, 526) - 0.55) * 44); for j = 0, h do px(img, x, 127 - j, j == h and C[4] or C[2]) end end
  save("attic", {{"wall", img}}, w, H)
end

-- CELLAR: x 10 to 20, y 14 to 20 --------------------------------------------------------------------------------------------------------
if want("cellar") then
  local w, H = 320, 192
  local img = new(w, H)
  L.seed(29)
  local li = lighting({{150, 106, 110}, {32, 40, 90, 0.7}}, 0.22, 531)
  for y = 0, H - 1 do for x = 0, w - 1 do
    local row = y // 8
    local ox = x + (row % 2) * 9
    local id, lv = L.noise(ox // 18, row, 1, 532), li(x, y)
    local r = { C[1], C[2], C[3], C[4] }
    local c = (ox % 18 == 0 or y % 8 == 0) and INK or at(id > 0.62 and { C[1], W[1], W[2], W[3] } or r, lv + 1 + (y % 8 == 1 and id > 0.4 and 1 or 0) - (id < 0.2 and 1 or 0))
    px(img, x, y, c)
  end end
  -- vault ribs
  for _, x in ipairs{64, 188, 312} do for y = 64, 191 do for i = 0, 9 do px(img, x + i, y, i == 0 and at(C, li(x, y) + 3) or i == 9 and INK or at(C, li(x + i, y) + 1)) end end end
  for k = 0, 1 do local cx = 131 + k * 124; for a = 0, 180 do local r = math.rad(a); for j = 0, 6 do px(img, cx + math.cos(r) * (57 + j), 122 - math.sin(r) * (50 + j), j == 6 and INK or j == 0 and INK or at(C, li(cx, 90) + 1)) end end end
  -- wine rack
  local rx = 84
  for y = 114, 191 do for x = 0, 93 do
    local d1, d2 = (x + y) % 22, (x - y) % 22
    local c = (x < 3 or x > 90 or y < 117) and W[3] or (d1 < 2 or d2 < 2) and W[2] or (d1 == 2 or d2 == 2) and INK or C[1]
    px(img, rx + x, y, c)
  end end
  for j = 0, 6 do for i = 0, 8 do local x, y = rx + 11 + i * 11 - 2, 115 + j * 11 + 2; if (i + j) % 2 == 0 and x < rx + 86 and y < 186 and L.rnd() > 0.35 then for v = -3, 3 do for u = -3, 3 do local d = u * u + v * v; if d < 11 then px(img, x + u, y + v, d > 6 and INK or (u < 0 and v < 0) and M[4] or d < 2 and C[4] or M[2]) end end end end end end
  -- boiler
  local bx = 262
  for y = 92, 191 do for i = -30, 30 do
    local s = i / 30
    local r = y < 104 and math.sqrt(math.max(0, 1 - ((104 - y) / 13) ^ 2)) or 1
    if math.abs(s) <= r then
      local k = s < -0.6 and 4 or s < -0.1 and 5 or s < 0.4 and 4 or s < 0.75 and 3 or 2
      local c = S[k]; if L.noise(bx + i, y, 11, 533) > 0.6 then c = W[math.max(1, k - 2)] end
      if y == 118 or y == 160 then c = S[math.min(6, k + 1)] elseif y == 119 or y == 161 or math.abs(i) == 30 then c = INK end
      if (y == 121 or y == 163) and i % 8 == 0 then c = S[6] end
      px(img, bx + i, y, c)
    end
  end end
  rect(img, bx - 14, 166, 28, 20, INK); rect(img, bx - 13, 167, 26, 18, S[3]); rect(img, bx - 13, 167, 26, 1, S[5]); for i = 0, 4 do rect(img, bx - 9 + i * 4, 172, 2, 8, INK) end
  for y = -7, 7 do for x = -7, 7 do local d = x * x + y * y; if d < 50 then px(img, bx - 6 + x, 138 + y, d > 38 and INK or d > 28 and C[5] or C[6]) end end end; line(img, bx - 6, 138, bx - 10, 134, D[3])
  for y = 64, 92 do for i = 0, 8 do px(img, bx - 4 + i, y, i == 0 and S[5] or i == 8 and INK or S[3]) end end
  rect(img, bx - 60, 78, 60, 7, S[3]); rect(img, bx - 60, 78, 60, 1, S[5]); rect(img, bx - 60, 85, 60, 1, INK)
  -- dripping lamp
  rect(img, 150, 64, 1, 26, INK); for j = 0, 5 do rect(img, 150 - 3 - j, 88 + j, 7 + j * 2, 1, j == 0 and C[5] or C[3]) end; rect(img, 147, 94, 7, 3, G[2])
  save("cellar", {{"wall", img}}, w, H)
end

-- FRAME of the neon sign: x 41 to 49, y -24 to 4 ------------------------------------------------------------------------------------------
if want("frame") then
  local w, H = 352, 896
  local img = new(w, H)
  L.seed(31)
  local function bar(x0, y0, x1, y1, t, k)
    local n = math.max(math.abs(x1 - x0), math.abs(y1 - y0))
    local flat = math.abs(x1 - x0) > math.abs(y1 - y0)
    for i = 0, n do local x, y = L.round(L.lerp(x0, x1, i / n)), L.round(L.lerp(y0, y1, i / n))
      for j = 0, t - 1 do local c = j == 0 and S[k + 2] or j == t - 1 and INK or S[k]; if j > 0 and j < t - 1 and L.noise(x, y, 9, 541) > 0.6 then c = W[2] end; px(img, flat and x or x + j, flat and y + j or y, c) end
    end
  end
  -- px 0 is local x 38.5, so the frame runs from 41.7 to 48.3
  local a, b, c = 104, 208, 306
  for y = 40, H - 1, 64 do bar(a, y, b, y - 60, 4, 2); bar(a, y - 60, b, y, 4, 2); bar(b, y, c, y - 60, 4, 2); bar(b, y - 60, c, y, 4, 2) end
  for y = 40, H - 1, 64 do bar(a, y, c + 6, y, 6, 3) end
  bar(a, 24, a, H - 1, 9, 3); bar(b, 10, b, H - 1, 9, 3); bar(c, 24, c, H - 1, 9, 3)
  for _, y in ipairs{170, 360, 744} do bar(16, y + 34, a, y, 7, 3); bar(16, y, a, y, 7, 3); rect(img, 10, y - 5, 8, 46, S[4]); rect(img, 10, y - 5, 1, 46, S[6]); rect(img, 17, y - 5, 1, 46, INK) end
  for x = a, c, 26 do for y = 30, H - 1, 64 do px(img, x + 2, y + 13, S[6]) end end
  for y = 40, H - 1 do local x = b + 14 + L.round(math.sin(y / 40) * 3); px(img, x, y, INK); px(img, x + 1, y, C[2]) end -- the feed cable
  rect(img, b + 8, 520, 22, 30, INK); rect(img, b + 9, 521, 20, 28, S[4]); rect(img, b + 9, 521, 20, 1, S[6]); line(img, b + 22, 526, b + 16, 536, D[4]); line(img, b + 16, 536, b + 22, 536, D[4]); line(img, b + 22, 536, b + 17, 545, D[4])
  for _ = 1, 40 do strand(img, L.irnd(a, c), 40 + L.irnd(4, 13) * 64, L.irnd(10, 60), 2) end
  save("frame", {{"steel", img}}, w, H)
end

-- PARTY WALL of the house next door, with the painted advertisement --------------------------------------------------------------------------
if want("party") then
  local w, H = 160, 736
  local img, g = new(w, H), new(w, H)
  L.seed(32)
  for y = 0, H - 1 do for x = 0, w - 1 do
    local row = y // 6
    local ox = x + (row % 2) * 6
    local id = L.noise(ox // 12, row, 1, 551)
    local c = (ox % 12 == 0 or y % 6 == 0) and C[1] or id > 0.7 and C[3] or id > 0.3 and C[2] or W[1]
    if y % 6 == 1 and id > 0.5 and ox % 12 > 0 then c = C[3] end
    if x > w - 30 and c ~= C[1] then c = id > 0.6 and C[2] or C[1] end
    if n2(x, y, 34, 8, 552) > 0.66 then c = S[3] end
    if x < 3 then c = C[4] elseif x > w - 3 then c = INK end
    px(img, x, y, c)
  end end
  -- old paint: red ground, cream letters, an arrow to the door
  local function paint(x, y, c) if L.at(img, x, y) ~= C[1] and L.noise(x, y, 6, 553) > 0.26 and L.noise(x, y, 26, 554) > 0.24 then px(img, x, y, c) end end
  for y = 388, 652 do for x = 14, 124 do paint(x, y, (x < 17 or x > 121 or y < 391 or y > 649) and C[5] or (x < 20 or x > 118 or y < 394 or y > 646) and D[2] or D[1]) end end
  for k, ch in ipairs{"H", "O", "T", "E", "L"} do for j, r in ipairs(FONT[ch]) do for i = 1, 3 do if r:sub(i, i) == "1" then for v = 0, 6 do for u = 0, 11 do paint(51 + (i - 1) * 12 + u, 402 + (k - 1) * 41 + (j - 1) * 7 + v, C[6]) end end end end end end
  for i = 0, 60 do for j = 0, 6 do paint(34 + i, 622 + j, C[6]) end end; for j = -12, 12 do for i = 0, 13 - math.abs(j) do paint(94 + i, 625 + j, C[6]) end end
  -- two blind windows and a downpipe
  for _, y0 in ipairs{70, 210} do for y = 0, 54 do for x = 0, 33 do px(img, 30 + x, y0 + y, (x < 2 or y < 2) and INK or x > 31 and C[4] or y > 51 and S[5] or y > 49 and INK or (y // 6 + x // 11) % 2 == 0 and C[2] or S[2]) end end end
  for y = 0, H - 1 do for i = 0, 5 do px(img, 136 + i, y, i == 0 and S[5] or i == 5 and INK or S[3]) end; if y % 80 < 5 then rect(img, 134, y, 10, 1, S[4]) end end
  for _ = 1, 46 do strand(g, L.irnd(2, w - 4), L.irnd(0, 5) * 110 + L.irnd(0, 40), L.irnd(20, 110), 1) end
  for x = 0, w - 1 do local h = math.floor(n2(x, 0, 24, 6, 556) * 34 - 4); for j = 0, h do px(g, x, H - 1 - j, j == h and M[3] or L.noise(x, j, 5, 557) > 0.5 and M[2] or M[1]) end end
  save("party", {{"wall", img}, {"growth", g}}, w, H)
end

-- STACK: a factory chimney between the hotel and the high line ----------------------------------------------------------------------------------
if want("stack") then
  local w, H = 80, 1216
  local img = new(w, H)
  L.seed(34)
  for y = 0, H - 1 do
    local r = 24 + y * 0.011
    if y < 16 then r = r + 5 elseif y < 20 then r = r + 2 end
    for i = -math.floor(r), math.floor(r) do
      local s, row = i / r, y // 6
      local ox = i + 200 + (row % 2) * 5
      local id = L.noise(ox // 10, row, 1, 561)
      local k = s < -0.8 and 3 or s < -0.2 and 4 or s < 0.45 and 3 or 2
      local c = ({ U[1], U[1], U[2], C[3], C[4] })[k + (id > 0.7 and 1 or 0)]
      if ox % 10 == 0 or y % 6 == 0 then c = k > 2 and U[2] or U[1]; if y % 6 == 0 then c = U[1] end end
      if y % 128 > 119 then c = y % 128 == 120 and S[5] or y % 128 == 127 and INK or S[3] end
      if y < 16 and (y == 0 or y == 9) then c = C[5] end
      if n2(i + 60, y, 26, 7, 562) > 0.68 then c = S[2] end
      if math.abs(i) == math.floor(r) then c = INK end
      px(img, 40 + i, y, c)
    end
  end
  for y = 24, H - 1 do px(img, 30, y, S[4]); px(img, 38, y, S[4]); if y % 7 == 0 then rect(img, 30, y, 9, 1, S[5]); rect(img, 30, y + 1, 9, 1, INK) end end
  for _ = 1, 24 do strand(img, 40 + L.irnd(-22, 22), 20 + L.irnd(0, 1000), L.irnd(20, 90), 1) end
  save("stack", {{"chimney", img}}, w, H)
end

-- PROPS --------------------------------------------------------------------------------------------------------------------------------------------
local function props()
  local SW, SH = 1024, 800
  local sheet, slices = new(SW, SH), {}
  local X, Y, ROW = 1, 1, 0
  -- draw(im) paints one picture; it gets an outline (unless line is false) and a name
  local function add(id, w, h, draw, outlined)
    if X + w + 1 > SW then X = 1; Y = Y + ROW + 2; ROW = 0 end
    assert(Y + h <= SH, "prop sheet is full at " .. id)
    local im = new(w, h)
    draw(im)
    if outlined ~= false then L.outline(im, INK) end
    sheet:drawImage(im, Point(X, Y)); slices[id] = { X, Y, w, h }
    X = X + w + 2; ROW = math.max(ROW, h)
  end
  local function wood(im, x, y, w, h, k, salt) -- boards with grain, light on top
    for j = 0, h - 1 do for i = 0, w - 1 do
      local c = j == 0 and k + 1 or L.noise(x + i, (y + j) * 4, 9, salt or 600) > 0.6 and k - 1 or k
      px(im, x + i, y + j, at({ W[1], W[2], W[3], W[4], C[5] }, c))
    end end
  end
  local function box(im, x, y, w, h, r) rect(im, x, y, w, h, INK); rect(im, x + 1, y + 1, w - 2, h - 2, r[2]); rect(im, x + 1, y + 1, w - 2, 1, r[3]); rect(im, x + 1, y + h - 2, w - 2, 1, r[1]); rect(im, x + w - 2, y + 2, 1, h - 3, r[1]) end
  local function trunk(im, x, y, w, h, r, straps)
    box(im, x, y, w, h, r)
    rect(im, x + 1, y + h // 3, w - 2, 1, INK); rect(im, x + 1, y + h // 3 + 1, w - 2, 1, r[3])
    for i = 1, straps or 2 do local sx = x + i * w // ((straps or 2) + 1) - 1; rect(im, sx, y + 1, 3, h - 2, C[2]); rect(im, sx, y + 1, 1, h - 2, C[4]); rect(im, sx, y + h // 3 - 1, 3, 3, C[6]) end
    for _, c in ipairs{{x + 1, y + 1}, {x + w - 4, y + 1}, {x + 1, y + h - 4}, {x + w - 4, y + h - 4}} do rect(im, c[1], c[2], 3, 3, C[5]) end
  end
  local LEATHER, GREEN, BLUE, RED = { W[1], W[3], W[4] }, { M[1], M[2], M[3] }, { T[1], T[2], T[3] }, { D[1], D[2], D[3] }

  -- Platforms with a face of their own (top edge = where you stand) -----------------------------------------------------
  add("h-cart", 96, 64, function(im) -- luggage cart, stacked level
    rect(im, 0, 0, 96, 1, C[6]); rect(im, 0, 1, 96, 1, C[5]); rect(im, 0, 2, 96, 2, C[4]); rect(im, 0, 4, 96, 1, INK)
    trunk(im, 8, 5, 42, 22, LEATHER); trunk(im, 51, 5, 37, 16, GREEN, 1); trunk(im, 53, 21, 34, 27, RED); trunk(im, 8, 27, 45, 21, BLUE, 3)
    rect(im, 14, 31, 7, 5, C[6]); rect(im, 60, 38, 8, 6, C[5]); rect(im, 30, 13, 6, 6, D[3])
    for _, x in ipairs{1, 90} do rect(im, x, 0, 5, 54, C[4]); rect(im, x, 0, 1, 54, C[6]); rect(im, x + 4, 0, 1, 54, INK); rect(im, x - 1, 0, 7, 3, C[6]) end
    rect(im, 0, 48, 96, 5, D[2]); rect(im, 0, 48, 96, 1, D[4]); rect(im, 0, 53, 96, 2, C[4])
    for _, x in ipairs{12, 83} do for j = -5, 5 do for i = -5, 5 do local d = i * i + j * j; if d < 28 then px(im, x + i, 58 + j, d > 18 and INK or d > 8 and S[3] or S[6]) end end end end
  end, false)
  add("h-piano", 96, 64, function(im)
    rect(im, 0, 0, 96, 1, C[6]); rect(im, 0, 1, 96, 1, S[5]); rect(im, 0, 2, 96, 3, S[2]); rect(im, 0, 5, 96, 1, INK)
    for y = 6, 22 do local x1 = 95 - math.floor(((y - 6) / 17) ^ 3 * 10); for x = 2, x1 do px(im, x, y, y == 6 and S[4] or y > 20 and INK or L.noise(x, y, 14, 601) > 0.6 and S[2] or (x + y * 2) % 58 < 5 and S[3] or S[1]) end end
    rect(im, 0, 16, 28, 9, S[2]); rect(im, 0, 16, 28, 1, S[5]); for x = 1, 25 do rect(im, x, 18, 1, 4, x % 3 == 0 and INK or C[6]) end; for x = 2, 24, 6 do rect(im, x, 18, 2, 2, INK) end; rect(im, 9, 18, 2, 4, INK)
    rect(im, 0, 24, 88, 1, INK)
    text(im, "MERIDIAN", 38, 10, 1, C[4], 2)
    for _, x in ipairs{8, 46, 80} do for j = 0, 38 do local r = j < 5 and 5 or j < 9 and 3 or j < 28 and 4 - j // 14 or j < 32 and 4 or 2; rect(im, x - r, 25 + j, r * 2, 1, INK); if r > 1 then rect(im, x - r + 1, 25 + j, r * 2 - 2, 1, S[2]); px(im, x - r + 1, 25 + j, S[4]) end end end
    rect(im, 26, 52, 12, 3, S[2]); rect(im, 28, 25, 2, 28, S[3]); rect(im, 35, 25, 2, 28, S[2]); rect(im, 26, 54, 4, 2, C[5]); rect(im, 34, 54, 4, 2, C[5])
  end, false)
  add("h-bar", 96, 64, function(im)
    rect(im, 0, 0, 96, 1, C[6]); rect(im, 0, 1, 96, 2, C[5]); wood(im, 0, 3, 96, 4, 3); rect(im, 0, 7, 96, 1, INK)
    for x = 2, 93 do for y = 8, 63 do
      local u = (x - 2) % 23
      local c = u == 0 and INK or u == 1 and W[3] or u > 4 and u < 20 and y > 13 and y < 46 and ((u == 5 or y == 14) and INK or (u == 19 or y == 45) and W[3] or (u + y // 2) % 19 < 2 and D[3] or D[2]) or y > 57 and (y == 58 and W[3] or INK) or L.noise(x, y * 3, 9, 602) > 0.6 and W[1] or W[2]
      px(im, x, y, c)
    end end
    rect(im, 0, 51, 96, 2, C[5]); rect(im, 0, 51, 96, 1, C[6]); rect(im, 0, 53, 96, 1, INK); for x = 6, 92, 28 do rect(im, x, 49, 3, 7, C[4]); px(im, x, 49, C[6]) end
    for i = 0, 8 do for j = 0, 10 + (i * 7) % 6 do px(im, 58 + i, 18 + j, INK) end end -- a hole kicked in the front
  end, false)
  add("h-box", 160, 46, function(im) -- theatre box
    rect(im, 0, 0, 160, 1, C[6]); rect(im, 0, 1, 160, 1, C[5]); rect(im, 0, 2, 160, 2, C[4]); rect(im, 0, 4, 160, 1, INK)
    for x = 2, 157 do
      local d = math.floor(24 - ((x - 80) / 78) ^ 2 * 14)
      for y = 5, d do px(im, x, y, y == 5 and C[4] or y == d and INK or y == d - 1 and C[5] or (x - 80) % 26 == 0 and C[2] or (math.abs((x - 80) % 26 - 13) + math.abs(y - 13) * 2 < 8) and C[5] or L.noise(x, y, 9, 603) > 0.64 and C[2] or C[3]) end
      local sag = math.floor(math.abs(math.sin(x / 158 * math.pi * 5)) * 9)
      for y = 5, 9 + sag do px(im, x, y, y > 7 + sag and C[5] or (x + y) % 9 < 2 and D[2] or D[3]) end
    end
    for _, x in ipairs{12, 142} do for j = 0, 24 do local w = 7 - j // 4; rect(im, x, 18 + j, w, 1, C[3]); px(im, x, 18 + j, C[5]); px(im, x + w, 18 + j, INK) end end
  end, false)
  for k = 0, 1 do add("h-rim" .. k, 64, 40, function(im) -- half the lower ring of the chandelier; k = 1 has lost most of its glass
    for x = 0, 63 do
      local wear = L.noise(x + k * 90, 0, 7, 604)
      px(im, x, 0, wear > 0.7 and C[5] or C[6]); px(im, x, 1, G[1]); px(im, x, 2, C[5]); px(im, x, 3, (x % 8 < 4) and C[4] or W[2]); px(im, x, 4, (x % 8 < 4) and C[5] or W[3]); px(im, x, 5, C[3]); px(im, x, 6, INK)
    end
    for i = 0, 7 do
      local x, len = 3 + i * 8, 7 + (i * 5 + k * 3) % 9
      if not (k == 1 and i % 3 == 1) then for j = 0, len do px(im, x, 7 + j, j % 3 == 2 and B[6] or T[5]); if j > len - 4 and j < len then px(im, x - 1, 7 + j, T[4]); px(im, x + 1, 7 + j, T[3]) end end end
    end
    for _, x in ipairs{14, 46} do -- arms with dead candles
      rect(im, x - 1, 7, 4, 13, C[4]); rect(im, x - 1, 7, 1, 13, C[6]); rect(im, x - 4, 19, 10, 3, C[5]); rect(im, x - 4, 22, 10, 1, INK); rect(im, x - 1, 23, 4, 6, G[1]); rect(im, x, 29, 2, 4, k == 0 and x < 20 and G[2] or C[4])
    end
    local cx = k == 0 and 60 or 3
    for j = 0, 6 do px(im, cx + (j // 2) % 2, j, INK) end; rect(im, k == 0 and 33 or 28, 0, 1, 6, INK); rect(im, k == 0 and 34 or 29, 2, 2, 5, W[4])
  end, false) end
  add("h-lift", 96, 34, function(im) -- open luggage lift
    rect(im, 0, 0, 96, 1, B[6]); rect(im, 0, 1, 96, 1, C[6]); for x = 0, 95 do for y = 2, 5 do px(im, x, y, x % 12 == 0 and INK or C[y < 4 and 5 or 4]) end end; rect(im, 0, 6, 96, 1, INK)
    for x = 1, 94 do local dx = (x - 1) % 16; local a = math.abs(dx - 8); for y = 7, 20 do local on = math.abs((y - 7) - a * 1.6) < 1.2 or math.abs((20 - y) - a * 1.6) < 1.2; if on then px(im, x, y, y < 13 and C[6] or C[5]) end end end
    rect(im, 0, 20, 96, 3, C[4]); rect(im, 0, 20, 96, 1, C[6]); rect(im, 0, 23, 96, 1, INK)
    for _, x in ipairs{0, 90} do rect(im, x, 0, 6, 26, S[3]); rect(im, x, 0, 1, 26, S[6]); rect(im, x + 5, 0, 1, 26, INK); rect(im, x + 2, 9, 2, 2, S[6]) end
    rect(im, 38, 24, 20, 7, S[3]); rect(im, 38, 24, 20, 1, S[5]); rect(im, 38, 31, 20, 1, INK)
  end, false)
  add("h-cable", 96, 32, function(im) -- the lift's ropes and posts, repeated up to the top
    for _, x in ipairs{2, 91} do for y = 0, 31 do px(im, x, y, y % 4 < 2 and S[6] or S[4]); px(im, x + 1, y, y % 4 < 2 and S[4] or S[3]); px(im, x + 2, y, INK) end end
  end, false)
  add("h-escape", 128, 62, function(im) -- fire escape landing
    rect(im, 0, 0, 128, 1, S[7]); rect(im, 0, 1, 128, 1, S[6]); for x = 0, 127 do for y = 2, 5 do px(im, x, y, (y == 2 or y == 5) and S[4] or x % 4 < 2 and S[2] or S[5]) end end; rect(im, 0, 6, 128, 1, INK)
    line(im, 0, 44, 62, 7, S[4]); line(im, 0, 45, 63, 8, S[3]); line(im, 0, 46, 64, 9, INK); rect(im, 0, 7, 4, 44, S[3]); rect(im, 0, 7, 1, 44, S[5])
    for _, x in ipairs{98, 116} do rect(im, x, 7, 3, 52, S[3]); rect(im, x, 7, 1, 52, S[6]) end; for y = 12, 54, 7 do rect(im, 98, y, 20, 2, S[5]); rect(im, 98, y + 2, 20, 1, INK) end
    for x = 0, 127 do if L.noise(x, 1, 8, 605) > 0.62 then px(im, x, 3, W[3]); px(im, x, 4, W[4]); px(im, x, 5, W[2]) end end
  end, false)
  add("h-rails", 128, 34, function(im)
    for x = 1, 126, 12 do rect(im, x, 3, 2, 31, S[3]); px(im, x, 3, S[5]) end; rect(im, 0, 1, 128, 3, S[4]); rect(im, 0, 1, 128, 1, S[5]); rect(im, 0, 17, 128, 1, S[3])
    for i = 0, 11 do px(im, 74 + i, 2 + i // 3, 0); px(im, 74 + i, 1, 0) end
  end)
  add("h-awning", 192, 56, function(im) -- gangway with what is left of a striped awning
    rect(im, 0, 0, 192, 1, S[7]); rect(im, 0, 1, 192, 1, S[6]); for x = 0, 191 do for y = 2, 5 do px(im, x, y, y == 5 and S[3] or x % 24 < 2 and S[6] or S[4]) end end; rect(im, 0, 6, 192, 1, INK)
    for x = 2, 189 do
      local len = 20 + (x // 16 % 2) * 3 + math.floor(L.noise(x, 0, 14, 606) * 10)
      if L.noise(x, 4, 17, 607) > 0.68 then len = 10 end
      local stripe = (x // 16) % 2 == 0
      for y = 7, 6 + len do local r = stripe and { D[1], D[2], D[3], D[4] } or { C[2], C[4], C[5], C[6] }; local k = y < 9 and 2 or y < 14 and 4 or y < len - 1 and 3 or 2; if L.noise(x, y, 7, 608) > 0.7 then k = k - 1 end; px(im, x, y, r[k]) end
      local e = 7 + len; local sc = math.floor(math.abs(math.sin(x / 16 * math.pi)) * 5); if len > 12 then for y = e, e + sc do px(im, x, y, stripe and D[2] or C[4]) end end
    end
  end)
  -- Letters of the sign: 96 x 60, hanging by their top edge. loose ones have come off at one corner.
  local LET = { H = { {0,0,9,42}, {25,0,9,42}, {9,17,16,8} }, O = { {3,0,28,8}, {3,34,28,8}, {0,3,9,36}, {25,3,9,36} }, T = { {0,0,34,8}, {12,8,10,34} }, E = { {0,0,9,42}, {9,0,24,8}, {9,17,18,8}, {9,34,24,8} }, L = { {0,0,9,42}, {9,34,24,8} } }
  LET.E0 = LET.E -- the E with its light out, for flickering
  for _, name in ipairs{ "H", "O", "T", "E", "L", "E0" } do local q = LET[name] -- in a fixed order, so the sheet always comes out the same
    local ch = name:sub(1, 1)
    local loose = ch == "T" or ch == "O"
    add("h-" .. name, 96, 62, function(im)
      for x = 0, 95 do
        local drop = loose and (ch == "T" and x or 95 - x) * 0.07 or 0 -- the lower edge hangs askew
        local bot = 58 - math.floor(loose and 7 - drop or 0)
        for y = 0, bot do
          local c = y == 0 and S[7] or y == 1 and S[6] or y < 4 and S[4] or y == 4 and INK or (x < 3 or x > 92 or y > bot - 3) and (x == 0 and S[6] or S[4]) or (x == 3 or y == bot - 3 or x == 92) and INK or y < 8 and D[1] or D[2]
          if y > 4 and x > 3 and x < 92 and y < bot - 3 then local n = n2(x, y, 13, 5, 610 + #ch + ch:byte()); if n > 0.64 then c = n > 0.7 and W[3] or W[2] elseif n < 0.3 then c = D[1] end end
          px(im, x, y, c)
        end
      end
      local lit = name == "H" or name == "E" or name == "L"
      for _, r in ipairs(q) do rect(im, 30 + r[1], 11 + r[2] + 2, r[3] + 2, r[4], INK) end
      for _, r in ipairs(q) do rect(im, 30 + r[1], 10 + r[2], r[3], r[4], C[6]) end
      for _, r in ipairs(q) do -- the tube runs down the middle of each stroke
        local tall = r[4] > r[3]
        if tall then rect(im, 30 + r[1] + r[3] // 2 - 1, 10 + r[2] + 2, 3, r[4] - 4, lit and G[2] or S[5]); if lit then rect(im, 30 + r[1] + r[3] // 2, 10 + r[2] + 3, 1, r[4] - 6, B[6]) end
        else rect(im, 30 + r[1] + 2, 10 + r[2] + r[4] // 2 - 1, r[3] - 4, 3, lit and G[2] or S[5]); if lit then rect(im, 30 + r[1] + 3, 10 + r[2] + r[4] // 2, r[3] - 6, 1, B[6]) end end
      end
      for i = 0, 9 do if L.noise(i, 0, 1, ch:byte()) > (lit and 0.72 or 0.4) then local x, y = 32 + (i * 17) % 34, 13 + (i * 23) % 38; if L.at(im, x, y) == C[6] then rect(im, x, y, 3, 2, W[3]) end end end
      for _, p in ipairs{{6, 7}, {87, 7}, {6, 50}, {87, 50}} do
        local dead = loose and not (p[1] == (ch == "T" and 6 or 87) and p[2] == 7)
        if p[2] < 40 or not loose then rect(im, p[1], p[2], 3, 3, dead and INK or S[7]); if not dead then px(im, p[1] + 2, p[2] + 2, S[3]) end end
      end
      if loose then -- torn corner, crack, bare wires
        local s = ch == "T" and 1 or -1
        local ex = ch == "T" and 95 or 0
        for j = 0, 13 do for i = 0, 13 - j do px(im, ex - s * i, 5 + 0 + j, 0) end end
        for j = 0, 13 do px(im, ex - s * (13 - j) - s, 5 + j, INK) end
        for x = ex - s * 13, ex, s do for y = 5, 7 do px(im, x, y, y == 7 and INK or W[3]) end end
        local x, y = 48 - s * 26, 5; for _ = 1, 44 do if L.solid(im, x, y) then px(im, x, y, INK) end; y = y + 1; if L.rnd() > 0.5 then x = x + s * L.irnd(0, 1) end end
        for k = 0, 2 do for j = 0, 4 + k * 2 do px(im, ex - s * (22 + k * 5 + j // 3), 52 + j, k == 1 and D[4] or C[5]) end end
      end
      for i = 0, 5 do local x = 8 + i * 14; if L.noise(i, 5, 1, ch:byte()) > 0.55 then for j = 0, L.irnd(3, 9) do px(im, x, 5 + j, W[2]) end end end
    end, false)
  end
  add("h-tank", 160, 192, function(im) -- water tank on legs; its lid is the platform
    for y = 0, 127 do for x = 0, 159 do
      local s = (x - 80) / 80
      local k = s < -0.86 and 3 or s < -0.35 and 5 or s < 0.2 and 4 or s < 0.7 and 3 or 2
      local c = at({ W[1], W[1], W[2], W[3], C[4] }, k)
      if x % 13 == 0 then c = C[1] elseif x % 13 == 1 then c = at({ W[1], W[2], W[3], C[4], C[5] }, k) end
      if L.noise(x, y * 0.3, 7, 612) > 0.68 and x % 13 > 1 then c = at({ W[1], W[1], W[2], W[2], W[3] }, k) end
      for _, h in ipairs{22, 58, 94, 118} do if y >= h and y < h + 4 then c = y == h and S[6] or y == h + 3 and INK or at(S, k + 1) end end
      if y < 9 then c = y == 0 and S[7] or y == 1 and S[6] or y < 5 and S[4] or y == 5 and S[3] or y == 6 and INK or W[1] end
      if (x == 0 or x == 159 or y == 127) then c = INK end
      px(im, x, y, c)
    end end
    text(im, "MERIDIAN", 22, 70, 3, function(x, y) return L.noise(x, y, 7, 613) > 0.32 and C[6] or nil end)
    for y = 9, 126 do rect(im, 132, y, 1, 1, S[6]); rect(im, 142, y, 1, 1, S[5]); if y % 7 == 0 then rect(im, 132, y, 11, 1, S[6]); rect(im, 132, y + 1, 11, 1, INK) end end
    for y = 128, 191 do for _, x in ipairs{8, 76, 142} do for i = 0, 8 do px(im, x + i, y, (i == 0 or i == 8) and INK or i == 1 and S[6] or i < 5 and S[4] or S[2]) end end end
    rect(im, 0, 128, 160, 6, S[3]); rect(im, 0, 128, 160, 1, S[5]); rect(im, 0, 133, 160, 1, INK)
    for _, p in ipairs{{17, 75}, {85, 141}} do line(im, p[1], 188, p[2], 136, S[3]); line(im, p[1], 189, p[2], 137, INK); line(im, p[1], 136, p[2], 188, S[3]); line(im, p[1], 137, p[2], 189, INK) end
    rect(im, 104, 134, 6, 57, W[2]); rect(im, 104, 134, 1, 57, W[4]); rect(im, 109, 134, 1, 57, INK)
    for _ = 1, 16 do strand(im, L.irnd(4, 155), L.irnd(6, 9), L.irnd(10, 50), 2) end
    for i = 0, 8 do strand(im, 50 + i * 3, 127, L.irnd(8, 30), 2) end
  end, false)
  -- Big fittings ------------------------------------------------------------------------------------------------------------------
  add("h-chandelier", 176, 130, function(im) -- from the ballroom ceiling down to its rim
    for y = 0, 40 do px(im, 88, y, y % 6 < 4 and C[5] or INK); px(im, 89, y, y % 6 < 4 and C[4] or INK); if y % 6 == 2 then rect(im, 86, y, 6, 2, C[5]) end end
    for i = -12, 12 do for j = 0, 5 - math.abs(i) // 3 do px(im, 88 + i, j, j == 0 and C[5] or C[3]) end end
    for y = 38, 108 do local t = (y - 38) / 70; local r = 2 + math.floor(math.abs(math.sin(t * math.pi * 4.5)) ^ 2 * 6 * (1 - t * 0.35)); for i = -r, r do px(im, 88 + i, y, y % 16 == 5 and INK or i < -r * 0.5 and C[6] or i < r * 0.3 and C[4] or C[2]) end end
    for _, s in ipairs{-1, 1} do
      for k = 0, 2 do -- ropes of glass from crown to rim
        local x1 = s * (62 - k * 20)
        for i = 0, 60 do local t = i / 60; local x, y = 88 + L.round(x1 * t), L.round(42 + 86 * t - math.sin(t * math.pi) * -14); if not (k == 1 and s == 1 and i > 24 and i < 50) then px(im, x, y, i % 4 == 0 and B[5] or T[3]); if i % 4 == 0 then px(im, x + 1, y, T[4]) end end end
      end
      for i = 0, 50 do local t = i / 50; local x, y = 88 + s * L.round(8 + 40 * t), L.round(84 + math.sin(t * math.pi * 1.1) * 12 - t * 14); rect(im, x, y, 2, 3, i % 9 == 0 and C[6] or C[4]) end
      rect(im, 88 + s * 48 - 5, 66, 11, 3, C[5]); rect(im, 88 + s * 48 - 2, 58, 4, 8, G[1]); rect(im, 88 + s * 48 - 1, 53, 2, 5, G[2])
      rect(im, 88 + s * 62 - 1, 40, 2, 90, s == 1 and 0 or C[4]); if s == -1 then for y = 0, 129 do px(im, 26, y, y % 5 < 3 and C[5] or INK); px(im, 27, y, y % 5 < 3 and C[3] or INK) end else for y = 0, 44 do px(im, 150 + math.floor(math.sin(y / 9) * 2), y, y % 5 < 3 and C[5] or INK) end end
    end
  end)
  add("h-banister", 352, 40, function(im) -- railing of the lobby gallery
    for x = 0, 351 do
      if not (x > 208 and x < 243) then for y = 0, 4 do px(im, x, 2 + y, y == 0 and C[4] or y == 4 and INK or W[2]) end end
      if x % 9 == 4 and not (x > 204 and x < 240) then for y = 6, 39 do local r = (y > 14 and y < 24 or y > 33) and 2 or 1; for i = -r, r do px(im, x + i, y, i == -r and C[4] or i == r and W[1] or W[2]) end end end
    end
    for _, x in ipairs{0, 200, 243, 344} do rect(im, x, 0, 8, 40, W[2]); rect(im, x, 0, 1, 40, C[4]); rect(im, x + 7, 0, 1, 40, INK); rect(im, x - 1, 0, 10, 3, C[4]) end
    line(im, 214, 39, 222, 14, W[2]); line(im, 229, 39, 226, 20, W[2]) -- two that were kicked out
  end)
  -- Strips laid on the floor --------------------------------------------------------------------------------------------------------
  local function runner(im, w, salt) for x = 0, w - 1 do
    local hole = L.noise(x, 0, 11, salt) > 0.74
    if not hole then for y = 0, 5 do px(im, x, y, y == 0 and D[4] or y == 1 and D[3] or y == 2 and (x % 6 < 3 and C[6] or D[3]) or y == 5 and INK or (y == 4 and (x % 3 == 0 and C[5] or D[1])) or D[2]) end; if L.noise(x, 0, 11, salt) > 0.7 then px(im, x, 0, C[5]) end end
  end end
  add("h-runner", 480, 6, function(im) runner(im, 480, 621) end, false)
  add("h-runner3", 96, 6, function(im) runner(im, 96, 622) end, false)
  local function marble(im, w, salt) for x = 0, w - 1 do for y = 0, 10 do
    local t = (x // 32) % 2 == 0
    local c = y == 0 and S[7] or y == 1 and C[6] or y == 10 and INK or x % 32 == 0 and INK or y < 6 and (t and C[5] or D[2]) or y == 6 and INK or y == 7 and C[4] or C[3]
    if y > 1 and y < 6 and math.abs(L.noise(x + y * 2, y, 11, salt) - 0.5) < 0.04 then c = t and C[3] or D[3] end
    px(im, x, y, c)
  end end end
  add("h-marble", 672, 11, function(im) marble(im, 672, 623) end, false)
  add("h-marble2", 64, 11, function(im) marble(im, 64, 624) end, false)
  add("h-parquet", 672, 9, function(im) for x = 0, 671 do for y = 0, 8 do
    local u = (x + (y < 6 and y or 0)) % 16
    local c = y == 0 and C[6] or y == 1 and (L.noise(x, 0, 9, 625) > 0.6 and C[6] or C[5]) or y == 8 and INK or y < 6 and (u == 0 and INK or u < 8 and W[3] or u == 8 and INK or C[4]) or y == 6 and INK or C[5]
    if y > 1 and y < 6 and L.noise(x, y, 13, 626) > 0.68 then c = y > 3 and INK or W[2] end
    px(im, x, y, c)
  end end end, false)
  local function course(im, w) for x = 0, w - 1 do for y = 0, 15 do local e = y < 4 and 0 or y < 7 and 1 or 3; if x >= e and x < w - e then px(im, x, y, y == 0 and S[7] or y == 1 and S[6] or y == 3 and INK or y == 2 and S[4] or y == 6 and INK or y < 6 and C[5] or y < 13 and (x % 10 < 6 and (y == 7 and C[5] or C[4]) or C[1]) or y == 13 and INK or C[3]) end end end; for x = 0, w - 1 do if L.noise(x, 1, 7, 627) > 0.6 then px(im, x, 0, M[5]); px(im, x, 1, M[4]); if L.rnd() > 0.7 then strand(im, x, 2, L.irnd(5, 13), 3) end end end end
  add("h-course", 72, 18, function(im) course(im, 72) end, false)
  add("h-course1", 38, 18, function(im) course(im, 38) end, false)
  add("h-ivy", 62, 190, function(im) for k = 0, 15 do
    local x, len = L.irnd(4, 56), L.irnd(60, 186)
    for y = 0, len do local xx = x + math.sin(y / 17 + k) * 4; px(im, xx, y, M[2]); if y % 4 == 0 then local s = (y // 4) % 2 == 0 and -1 or 1; local b = (y < 80 and 1 or 0); rect(im, math.floor(xx) + (s < 0 and -3 or 1), y, 3, 2, M[2 + b]); px(im, math.floor(xx) + s * 2, y, M[3 + b]) end end
  end end)
  -- Furniture and lost things ---------------------------------------------------------------------------------------------------------
  add("h-palm", 58, 74, function(im) -- dead palm in a brass pot, ferns moved in
    for a = 0, 7 do local an = math.rad(18 + a * 21); for s = 0, 30 do local t = s / 30; local x, y = 29 + math.cos(an) * s * 0.95, 36 - math.sin(an) * s * 1.05 + t * t * 26; rect(im, L.round(x), L.round(y), 1, 1, at(a % 3 == 1 and C or M, 3)); if s > 5 then for k = 1, math.floor(math.sin(t * math.pi) * 6) do px(im, L.round(x), L.round(y) + k, (a % 3 == 1 and C or M)[k % 2 == 0 and 2 or 3]) end end end end
    for y = 34, 56 do rect(im, 28, y, 3, 1, y % 4 == 0 and C[2] or C[4]) end
    for y = 54, 72 do local w = y < 57 and 12 or 11 - (y - 57) // 4; for i = -w, w do px(im, 29 + i, y, y == 54 and C[6] or y == 57 and INK or i < -w * 0.4 and C[6] or i < w * 0.3 and C[5] or C[3]) end end
    fern(im, 22, 54, 9, 5, 2); fern(im, 37, 54, 8, 5, 2)
  end)
  add("h-chair", 46, 50, function(im) -- wing chair, stuffing coming out
    local function pad(x0, y0, x1, y1, r) for y = y0, y1 do for x = x0, x1 do
      local dx, dy = math.max(0, x0 + r - x, x - x1 + r), math.max(0, y0 + r - y, y - y1 + r)
      if dx * dx + dy * dy <= r * r + 1 then
        local e = dx * dx + dy * dy > (r - 1) * (r - 1) + 1 or x == x0 or x == x1 or y == y0 or y == y1
        px(im, x, y, (e and (y < y0 + r and D[3] or INK)) or (x > x1 - 3 or y > y1 - 3) and D[1] or L.noise(x, y, 7, 631) > 0.68 and W[2] or D[2])
      end
    end end end
    pad(5, 2, 18, 42, 6); pad(14, 26, 37, 41, 3); pad(12, 21, 35, 28, 3); pad(28, 16, 41, 41, 5)
    for _, p in ipairs{{11, 10}, {11, 17}, {11, 24}, {34, 22}} do px(im, p[1], p[2], C[5]); px(im, p[1], p[2] + 1, INK) end
    rect(im, 8, 43, 3, 5, W[2]); rect(im, 35, 43, 3, 5, W[2])
    for i = 0, 8 do rect(im, 17 + i, 21 - (i * 5) % 3, 1, 3, C[5]) end
  end)
  add("h-cases", 62, 40, function(im) trunk(im, 2, 18, 40, 21, LEATHER); trunk(im, 8, 3, 28, 15, BLUE, 1); trunk(im, 43, 14, 17, 25, RED, 1); rect(im, 18, 0, 8, 3, C[4]); rect(im, 20, 1, 4, 2, 0); rect(im, 12, 26, 7, 5, C[6]) end)
  add("h-stand", 34, 66, function(im) -- hat stand with a coat nobody came back for
    rect(im, 16, 4, 3, 58, W[3]); rect(im, 16, 4, 1, 58, W[4]); rect(im, 8, 62, 19, 3, W[2]); for _, s in ipairs{-1, 1} do line(im, 17, 14, 17 + s * 9, 6, W[4]); line(im, 17, 15, 17 + s * 9, 7, W[2]) end
    for y = 10, 46 do local w = y < 16 and 5 or 7 + (y - 16) // 9; for i = 0, w do px(im, 20 + i, y, i == 0 and C[1] or i < 3 and C[4] or (i + y // 9) % 4 == 0 and C[2] or C[3]) end end
    for i = -7, 7 do px(im, 9 + i, 7, S[2]) end; rect(im, 5, 2, 9, 5, S[3]); rect(im, 5, 5, 9, 1, D[3])
  end)
  add("h-dummy", 30, 68, function(im)
    for y = 4, 40 do local t = (y - 4) / 36; local w = y < 9 and 3 or 6 + math.floor(math.sin(t * 5.2) * 4 + (t > 0.7 and 2 or 0)); for i = -w, w do px(im, 15 + i, y, i == 0 and C[3] or i < -w * 0.4 and C[6] or i < w * 0.4 and C[5] or C[4]) end end
    rect(im, 12, 2, 7, 3, W[3]); rect(im, 14, 41, 3, 22, W[3]); rect(im, 14, 41, 1, 22, W[4]); line(im, 15, 60, 5, 66, W[3]); line(im, 15, 60, 25, 66, W[3]); line(im, 15, 61, 5, 67, W[2]); line(im, 15, 61, 25, 67, W[2])
    for i = 0, 18 do rect(im, 7 + i, 13 + i, 2, 2, D[3]) end
  end)
  add("h-pigeons", 52, 14, function(im) for k, x in ipairs{8, 27, 43} do local f = k == 2 and -1 or 1; for y = 0, 6 do for i = -5, 5 do if (i / 5.4) ^ 2 + ((y - 3) / 3.6) ^ 2 < 1 then px(im, x + i, 5 + y, y < 2 and S[5] or y > 4 and S[3] or S[4]) end end end; rect(im, x + f * 4, 2, 3, 4, S[4]); px(im, x + f * 4 + (f > 0 and 3 or -1), 4, C[5]); rect(im, x - f * 7, 8, 3, 2, S[3]); px(im, x - 1, 12, D[3]); px(im, x + 2, 12, D[3]); rect(im, x + f * 3, 5, 2, 2, T[4]) end end)
  add("h-crib", 60, 44, function(im) -- laundry cart
    rect(im, 3, 12, 54, 24, C[4]); for x = 3, 56 do for y = 12, 35 do if (x + y) % 4 == 0 or (x - y) % 4 == 0 then px(im, x, y, C[3]) end end end; rect(im, 2, 10, 56, 3, W[3]); rect(im, 2, 10, 56, 1, W[4]); rect(im, 3, 35, 54, 2, W[2])
    for x = 6, 53 do local h = math.floor(L.noise(x, 0, 8, 632) * 12); for y = 10 - h, 9 do px(im, x, math.max(1, y), y == 10 - h and B[5] or (x // 7) % 2 == 0 and C[6] or C[5]) end end
    for i = 0, 11 do rect(im, 40 + i, 11, 1, 12 - math.abs(i - 6), C[6]) end
    for _, x in ipairs{10, 50} do rect(im, x - 3, 37, 6, 6, S[3]); rect(im, x - 1, 39, 2, 2, S[6]) end
  end)
  add("h-barrels", 78, 60, function(im)
    local function barrel(cx, y0, r, h) for y = 0, h - 1 do local rr = r - 3 + math.floor(math.sin(y / h * math.pi) * 3.4); for i = -rr, rr do local s = i / rr; local c = at({ W[1], W[1], W[2], W[3], W[4] }, s < -0.75 and 3 or s < -0.2 and 4 or s < 0.4 and 3 or 2); if (i + 40) % 6 == 0 then c = W[1] end; if y == 4 or y == 5 or y == h - 6 or y == h - 5 then c = s < -0.2 and S[5] or S[3] end; if y == 0 then c = C[5] end; if math.abs(i) == rr then c = INK end; px(im, cx + i, y0 + y, c) end end end
    barrel(20, 26, 15, 33); barrel(54, 26, 15, 33)
    for y = -13, 13 do for x = -13, 13 do local d = math.sqrt(x * x + y * y); if d < 13.4 then px(im, 37 + x, 14 + y, d > 12.4 and INK or d > 10.6 and S[5] or (x + 20) % 6 == 0 and W[1] or y < -4 and W[3] or W[2]) end end end; rect(im, 35, 17, 5, 3, C[5]); rect(im, 37, 20, 2, 4, C[4])
  end)
  add("h-post", 48, 34, function(im) -- velvet rope
    for _, x in ipairs{6, 41} do rect(im, x - 1, 4, 3, 26, C[5]); rect(im, x - 1, 4, 1, 26, C[6]); rect(im, x - 2, 1, 5, 4, C[6]); rect(im, x - 5, 30, 11, 3, C[4]); rect(im, x - 5, 30, 11, 1, C[6]) end
    for i = 0, 32 do local y = 8 + math.floor(math.sin(i / 32 * math.pi) * 11); rect(im, 8 + i, y, 1, 3, D[3]); px(im, 8 + i, y, D[4]) end
  end)
  add("h-urn", 46, 82, function(im) -- stone urn on a plinth, overgrown
    rect(im, 8, 54, 30, 27, C[3]); rect(im, 8, 54, 30, 1, C[5]); rect(im, 5, 50, 36, 4, C[4]); rect(im, 5, 50, 36, 1, S[6]); rect(im, 5, 76, 36, 5, C[3]); rect(im, 5, 76, 36, 1, C[5]); rect(im, 12, 59, 22, 13, C[2]); rect(im, 32, 55, 6, 26, C[2])
    for y = 26, 49 do local t = (y - 26) / 23; local w = y < 29 and 16 or math.floor(14 - t * t * 11); if y > 45 then w = 7 end; for i = -w, w do px(im, 23 + i, y, y == 26 and S[6] or y == 29 and INK or i < -w * 0.4 and C[5] or i < w * 0.4 and C[4] or C[2]) end end
    fern(im, 23, 26, 20, 9, 2); fern(im, 14, 27, 13, 6, 3); fern(im, 32, 27, 13, 6, 2); for _ = 1, 7 do strand(im, L.irnd(9, 37), 27, L.irnd(8, 34), 3) end
  end)
  add("h-railing", 176, 62, function(im) -- the forecourt's iron fence with a hedge gone wild behind it
    for x = 0, 175 do local h = 26 + math.floor(n2(x, 0, 22, 6, 633) * 34); for y = 61 - h, 61 do local n = n2(x, y, 8, 3, 634); px(im, x, y, y < 63 - h and M[3] or n > 0.58 and M[3] or n > 0.42 and M[2] or M[1]) end end
    for x = 4, 172, 9 do rect(im, x, 12, 2, 40, S[2]); px(im, x, 12, S[4]); rect(im, x - 1, 10, 4, 2, S[3]); px(im, x, 8, S[4]); px(im, x, 9, S[4]) end
    rect(im, 0, 18, 176, 2, S[3]); rect(im, 0, 18, 176, 1, S[4]); rect(im, 0, 50, 176, 12, C[3]); rect(im, 0, 50, 176, 1, C[5]); rect(im, 0, 53, 176, 1, C[1]); for x = 0, 175, 22 do rect(im, x, 54, 1, 8, C[1]) end
    for _ = 1, 14 do strand(im, L.irnd(4, 170), 20, L.irnd(12, 34), 2) end
  end)
  add("h-porch", 34, 128, function(im) -- column of the porch, with its lantern
    for y = 0, 127 do local w = (y < 8 or y > 119) and 11 or (y < 12 or y > 114) and 9 or 7; for i = -w, w do px(im, 14 + i, y, i < -w * 0.5 and C[5] or i < w * 0.2 and C[4] or i < w * 0.6 and C[3] or C[2]) end; if y == 8 or y == 12 or y == 114 or y == 119 or (y - 12) % 34 == 0 then rect(im, 14 - w, y, w * 2 + 1, 1, INK) end end
    for _ = 1, 5 do strand(im, L.irnd(6, 22), 10, L.irnd(20, 90), 2) end
  end)
  add("h-lantern", 26, 40, function(im) rect(im, 12, 0, 2, 12, C[4]); L.poly(im, {{13,8},{22,17},{4,17}}, function(x) return x < 13 and C[5] or C[3] end); rect(im, 6, 17, 15, 17, C[4]); rect(im, 8, 18, 11, 14, G[1]); rect(im, 10, 20, 7, 11, G[2]); rect(im, 13, 18, 1, 14, C[4]); rect(im, 5, 33, 17, 2, C[5]); rect(im, 10, 35, 7, 3, C[4]) end)
  add("h-pendant", 34, 58, function(im) rect(im, 16, 0, 2, 26, C[4]); for y = 0, 13 do local w = 3 + y; rect(im, 17 - w, 25 + y, w * 2, 1, y == 0 and C[5] or y > 11 and C[5] or D[2]); px(im, 17 - w, 25 + y, D[4]) end; for x = 2, 31 do rect(im, x, 39, 1, 3 + x % 3, C[5]) end; rect(im, 13, 40, 8, 5, G[2]) end)
  add("h-flag", 60, 74, function(im) -- pole over the entrance
    for i = 0, 50 do px(im, 56 - i, 60 - i, C[5]); px(im, 57 - i, 60 - i, C[3]) end
    for i = 0, 30 do local x, y = 12 + i, 16 + i; for j = 0, 24 + math.floor(L.noise(i, 0, 5, 635) * 12) do local c = (j > 6 and j < 9) and C[5] or (i + j // 3) % 9 < 2 and D[1] or D[2]; if L.noise(i, j, 6, 636) < 0.76 then px(im, x, y + j, c) end end end
  end)
  add("h-chimney", 56, 78, function(im)
    for y = 20, 77 do for x = 3, 52 do local row = y // 6; local ox = x + row % 2 * 6; px(im, x, y, (y < 27) and (y == 20 and S[6] or y == 26 and INK or C[4]) or (ox % 12 == 0 or y % 6 == 0) and C[1] or x > 40 and W[1] or L.noise(ox // 12, row, 1, 637) > 0.6 and W[3] or W[2]) end end
    for _, x in ipairs{8, 23, 38} do for y = 2, 19 do for i = 0, 9 do px(im, x + i, y, (y < 5 or y == 19) and W[4] or i < 3 and W[4] or i > 6 and W[2] or W[3]) end end end; for _ = 1, 5 do strand(im, L.irnd(5, 48), 27, L.irnd(10, 40), 2) end
  end)
  add("h-aerial", 40, 96, function(im) rect(im, 19, 4, 2, 91, S[3]); rect(im, 19, 4, 1, 91, S[5]); for k = 0, 3 do rect(im, 6 + k * 2, 10 + k * 9, 28 - k * 4, 2, S[4]); for i = 0, 3 do rect(im, 7 + k * 2 + i * (8 - k), 8 + k * 9, 1, 6, S[4]) end end; line(im, 20, 50, 2, 94, INK); line(im, 20, 50, 38, 94, INK) end)
  add("h-deckchair", 86, 52, function(im) -- somebody watches the sunset from up here
    for k = 0, 2 do line(im, 6 + k, 4, 58 + k, 50, k == 0 and C[5] or W[3]); line(im, 20 + k, 50, 50 + k, 14, k == 0 and C[5] or W[3]) end
    for i = 0, 46 do local y = 6 + i * 0.82 + math.sin(i / 46 * math.pi) * 7; rect(im, 9 + i, math.floor(y), 2, 4, (i // 6) % 2 == 0 and T[4] or C[6]); rect(im, 9 + i, math.floor(y) + 4, 1, 2, (i // 6) % 2 == 0 and T[2] or C[4]) end
    rect(im, 64, 34, 20, 16, W[2]); rect(im, 64, 34, 20, 2, C[5]); rect(im, 73, 36, 1, 14, INK) -- a crate with a wireless on it
    rect(im, 65, 22, 18, 12, W[3]); rect(im, 65, 22, 18, 1, W[4]); rect(im, 67, 25, 8, 7, C[2]); for x = 68, 73, 2 do rect(im, x, 26, 1, 5, C[5]) end; rect(im, 77, 25, 4, 3, G[1]); rect(im, 78, 30, 2, 2, C[6]); line(im, 80, 21, 84, 6, S[5])
  end)
  add("h-hut", 46, 78, function(im) -- the roof door
    rect(im, 1, 1, 44, 77, C[4]); rect(im, 1, 1, 44, 2, C[6]); rect(im, 5, 6, 36, 72, INK); rect(im, 6, 7, 34, 71, T[2]); rect(im, 6, 7, 34, 1, T[4]); for _, q in ipairs{{10, 12, 26, 22}, {10, 42, 26, 28}} do rect(im, q[1], q[2], q[3], q[4], INK); rect(im, q[1] + 1, q[2] + 1, q[3] - 1, q[4] - 1, T[1]); rect(im, q[1] + 1, q[2] + q[4] - 1, q[3], 1, T[3]) end
    for x = 6, 39 do for y = 7, 77 do if L.noise(x, y, 8, 638) > 0.68 then px(im, x, y, W[2]) end end end; rect(im, 34, 40, 3, 6, C[6]); wood(im, 2, 30, 42, 7, 3); wood(im, 3, 52, 40, 7, 3); rect(im, 4, 36, 40, 1, INK); rect(im, 4, 58, 40, 1, INK)
  end)
  add("h-winframe", 26, 98, function(im) -- what is left of a window in the outer wall
    for _, x in ipairs{0, 20} do rect(im, x, 0, 5, 98, C[4]); rect(im, x, 0, 1, 98, C[6]) end; rect(im, 0, 0, 26, 4, C[5]); rect(im, 0, 93, 26, 5, C[5]); rect(im, 0, 93, 26, 1, C[6]); rect(im, 5, 46, 6, 3, C[4])
    for j = 0, 16 do rect(im, 5, 76 + j, j // 2, 1, T[3]); rect(im, 20 - (16 - j) // 3, 4 + j, (16 - j) // 3, 1, T[3]) end; px(im, 6, 78, T[6])
  end)
  add("h-debris", 120, 30, function(im) -- bricks, a beam and a fallen cornice
    for _ = 1, 46 do local x = L.irnd(4, 106); local t = 1 - math.abs(x - 56) / 60; local y = 28 - math.floor(L.rnd() * 20 * t); local r = L.rnd(); if r > 0.5 then rect(im, x, y - 4, 10, 5, W[r > 0.75 and 3 or 2]); rect(im, x, y - 4, 10, 1, W[4]); rect(im, x, y, 10, 1, INK) else rect(im, x, y - 5, 8, 6, C[4]); rect(im, x, y - 5, 7, 1, C[6]); rect(im, x, y, 8, 1, INK) end end
    for i = 0, 70 do rect(im, 24 + i, 26 - i // 4, 1, 6, W[2]); px(im, 24 + i, 26 - i // 4, W[4]) end
  end)
  save("props", {{"props", sheet}}, SW, SH, slices)
end
if want("props") then props() end
