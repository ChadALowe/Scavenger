-- Draws the High Line: a railway on steel towers, high above the drowned city.
-- pieces: line-tiles line-sky line-clouds line-far line-city line-viaduct line-mist
-- pieces: line-pier line-wreck line-tower line-legs line-canopy line-train line-hang line-walls line-junction line-under line-props
local ROOT, ONLY = app.params.root, app.params.only or ""
local L = dofile(ROOT .. "/art/scripts/lib.lua")
local R, INK = L.ramp, L.INK
local S, M, RU, TE, CO, RE, SE, DU, GL = R.stone, R.moss, R.rust, R.teal, R.coat, R.red, R.steel, R.dusk, R.glow
local px, rect, line, noise, irnd, rnd = L.px, L.rect, L.line, L.noise, L.irnd, L.rnd
local floor, abs, max, min, sin = math.floor, math.abs, math.max, math.min, math.sin
local function new(w, h) return Image(w, h, ColorMode.RGB) end
local function want(n) return ONLY == "" or ONLY == "line-" .. n end
local function save(name, layers, w, h, slices) L.save(ROOT, "line-" .. name, layers, w, h, slices) end

-- Helpers -----------------------------------------------------------------------------------------------------------
local function n2(x, y, c, salt) return noise(x, y, c, salt) * 0.65 + noise(x, y, c * 0.4, salt + 1) * 0.35 end
local function bevel(im, x, y, w, h, c, hi, lo) rect(im, x, y, w, h, c); rect(im, x, y, w, 1, hi); rect(im, x, y + h - 1, w, 1, lo) end
-- Rust in clusters over whatever is there. dark = how many steps to hold it back.
local function rust(im, x, y, w, h, salt, level, dark)
  local d = dark or 0
  for v = max(0, y), min(im.height, y + h) - 1 do for u = max(0, x), min(im.width, x + w) - 1 do
    local c = im:getPixel(u, v)
    if app.pixelColor.rgbaA(c) == 255 and c ~= INK then
      local n = n2(u, v, 9, salt)
      if n > level + 0.13 then im:drawPixel(u, v, RU[max(1, 3 - d)]) elseif n > level then im:drawPixel(u, v, RU[max(1, 2 - d)]) end
    end
  end end
end
local function strand(im, x, y, len, b)
  local o = rnd() * 6
  for s = 0, len do
    local xx = x + floor(sin((s + o) / 5) * 1.2)
    px(im, xx, y + s, M[L.clamp(b + (s > len * 0.6 and 1 or 0), 1, 6)])
    if s % 3 == 1 then px(im, xx + (s % 2 == 0 and 1 or -1), y + s, M[L.clamp(b + 1, 1, 6)]) end
  end
end
local function grass(im, x, y, h, b, n)
  n = n or 7
  for g = 0, n do
    local gx, gh = x - n * 1.25 + g * 2.5, irnd(3, h)
    for s = 0, gh do px(im, L.round(gx + s * s * 0.03 * (g % 2 == 0 and 1 or -1)), y - s, M[L.clamp(b + floor(s / gh * 2.6), 1, 6)]) end
  end
end
-- Ivy: a clump of leaves, light on top. b = base brightness.
local function ivy(im, x, y, w, h, b, count)
  local n = max(2, floor((count or floor(w * h / 22)) / 16))
  for k = 1, n do
    local a, d = rnd() * 6.28, math.sqrt(rnd()) * 0.8
    local cx, cy, r = x + math.cos(a) * d * w / 2, y + sin(a) * d * h / 2, 4 + rnd() * min(9, min(w, h) * 0.3)
    for _ = 1, floor(r * r * 0.55) do
      local e, f = rnd() * 6.28, math.sqrt(rnd()); local lx, ly = floor(cx + math.cos(e) * f * r), floor(cy + sin(e) * f * r * 0.8)
      local i = L.clamp(b + (ly < cy - r * 0.35 and 1 or 0) - (ly > cy + r * 0.4 and 1 or 0) + (rnd() > 0.8 and 1 or 0), 1, 6)
      rect(im, lx, ly, 3, 2, M[i]); px(im, lx + 1, ly - 1, M[min(6, i + 1)]); px(im, lx + 1, ly + 2, M[max(1, i - 1)])
    end
    if rnd() > 0.5 then strand(im, floor(cx), floor(cy + r * 0.6), irnd(5, 18), b) end
  end
end
local function moss(im, x0, w, y, salt, level, b, drop) -- creeps over an edge
  for x = x0, x0 + w - 1 do
    local k = noise(x, salt, 20, salt) * 0.65 + noise(x, salt, 6, salt + 1) * 0.35
    if k > level then
      local d = floor((k - level) * 30)
      for j = 0, d do px(im, x, y + j, M[L.clamp((j == 0 and 2 or j < d * 0.5 and 1 or 0) + b, 1, 6)]) end
      if d > 3 and rnd() > 0.8 then strand(im, x, y + d, irnd(3, drop or 12), b) end
    end
  end
end
local FONT = { A={".1.","1.1","111","1.1","1.1"}, C={"111","1..","1..","1..","111"}, E={"111","1..","11.","1..","111"}, G={"1111","1...","1.11","1..1","1111"}, H={"1.1","1.1","111","1.1","1.1"},
  I={"1","1","1","1","1"}, K={"1..1","1.1.","11..","1.1.","1..1"}, L={"1..","1..","1..","1..","111"}, N={"1..1","11.1","1.11","1..1","1..1"}, O={"111","1.1","1.1","1.1","111"}, R={"11.","1.1","11.","1.1","1.1"},
  S={"111","1..","111","..1","111"}, T={"111",".1.",".1.",".1.",".1."}, Y={"1.1","1.1",".1.",".1.",".1."}, ["1"]={".1","11",".1",".1",".1"}, ["4"]={"1.1","1.1","111","..1","..1"}, ["7"]={"111","..1",".1.",".1.",".1."} }
local function text(im, str, x, y, k, c, worn)
  for ch in str:gmatch(".") do
    local g = FONT[ch]
    if g then
      for j, r in ipairs(g) do for i = 1, #r do if r:sub(i, i) == "1" and noise(x + i * 3, j * 3, 3, 81) > (worn or 0) then rect(im, x + (i - 1) * k, y + (j - 1) * k, k, k, c) end end end
      x = x + #g[1] * k + k
    else x = x + 2 * k end
  end
  return x
end
-- Riveted I-beam seen from the side.
local function beam(im, x, y, w, h, r, hi)
  local n = hi or 5
  rect(im, x, y, w, h, r[n - 2])
  rect(im, x, y, w, 1, r[n]); rect(im, x, y + 1, w, 2, r[n - 1]); rect(im, x, y + 3, w, 1, INK)
  rect(im, x, y + h - 4, w, 1, r[n - 1]); rect(im, x, y + h - 3, w, 2, r[n - 2]); rect(im, x, y + h - 1, w, 1, INK)
  for u = x + 3, x + w - 3, 8 do px(im, u, y + h // 2 - 1, r[n]); px(im, u, y + h // 2, r[max(1, n - 3)]) end
end
local function strut(im, x0, y0, x1, y1, t, hi, c, lo) -- a bar with a lit side
  local steep = abs(y1 - y0) > abs(x1 - x0)
  for i = 0, t - 1 do
    local col = i == 0 and hi or i == t - 1 and lo or c
    if steep then line(im, x0 + i, y0, x1 + i, y1, col) else line(im, x0, y0 + i, x1, y1 + i, col) end
  end
end
-- Lattice post: two legs and crossed bars, see-through.
local function lattice(im, x, y, w, h, hi, c, lo, step)
  step = step or w
  for v = 0, h - step // 2, step do local e = min(step, h - v); line(im, x + 2, y + v, x + w - 3, y + v + e, c); line(im, x + w - 3, y + v, x + 2, y + v + e, lo); rect(im, x, y + v, w, 2, c) end
  for i = 0, 2 do rect(im, x + i, y, 1, h, i == 0 and hi or i == 1 and c or lo); rect(im, x + w - 3 + i, y, 1, h, i == 0 and c or lo) end
end
local function hlattice(im, x, y, w, h, hi, c, lo, step)
  step = step or h
  for u = 0, w - step // 2, step do local e = min(step, w - u); line(im, x + u, y + 2, x + u + e, y + h - 3, c); line(im, x + u, y + h - 3, x + u + e, y + 2, lo); rect(im, x + u, y, 2, h, c) end
  for i = 0, 2 do rect(im, x, y + i, w, 1, i == 0 and hi or i == 1 and c or lo); rect(im, x, y + h - 3 + i, w, 1, i == 0 and c or lo) end
end
local function disc(im, cx, cy, r, fn)
  for y = floor(cy - r), math.ceil(cy + r) do for x = floor(cx - r), math.ceil(cx + r) do
    local dx, dy = x + 0.5 - cx, y + 0.5 - cy; local d = math.sqrt(dx * dx + dy * dy)
    if d < r then local c = fn(d, dx, dy); if c then px(im, x, y, c) end end
  end end
end
local function wheel(im, cx, cy, r)
  disc(im, cx, cy, r, function(d, dx, dy)
    if d > r - 1.2 then return INK end
    if d > r - 3.2 then return dy < -r * 0.3 and SE[5] or dy < r * 0.3 and SE[3] or SE[2] end
    if d < 2.4 then return SE[4] end
    if d > r * 0.55 then return RU[dy < 0 and 2 or 1] end
    return S[dy < 0 and 3 or 2]
  end)
end
local function suitcase(im, x, y, w, h, r, k)
  k = k or 3
  rect(im, x, y, w, h, INK); rect(im, x + 1, y + 1, w - 2, h - 2, r[k]); rect(im, x + 1, y + 1, w - 2, 1, r[min(#r, k + 2)]); rect(im, x + 1, y + h - 3, w - 2, 1, r[max(1, k - 1)])
  for _, u in ipairs{x + floor(w * 0.22), x + floor(w * 0.7)} do rect(im, u, y + 1, 3, h - 2, r[max(1, k - 1)]); px(im, u + 1, y + h // 2, SE[5]) end
  rect(im, x + w // 2 - 3, y + h // 2 - 1, 6, 2, r[max(1, k - 2)])
end
local function outline(im) L.outline(im, INK); return im end

-- TILES: first material riveted steel with a track on top, second material station brick ------------------------------------
if want("tiles") then
  local W, H = 256, 32 * L.ROWS
  local b, g = new(W, H), new(W, H)
  L.seed(6)
  local function plate(x, y, salt)
    local n = noise(x, y, 16, salt, 16, 2) * 0.6 + noise(x, y, 8, salt + 1, 32, 4) * 0.4
    return n > 0.66 and RU[2] or n > 0.6 and RU[1] or n < 0.3 and S[2] or S[3]
  end
  for x = 0, W - 1 do for y = 0, 31 do
    local u = x % 32
    -- 0: plates
    local c = plate(x, y, 1)
    if u == 0 or y == 0 then c = INK elseif u == 1 or y == 1 then c = S[4] end
    if (u == 5 or u == 28) and y % 8 == 5 then c = S[5] elseif (u == 5 or u == 28) and y % 8 == 6 then c = S[1] end
    px(b, x, y, c)
    -- 2: girder web with stiffeners and a bottom flange
    c = plate(x, y, 3)
    if y < 25 then
      if u < 5 then c = u == 0 and S[5] or u == 4 and INK or u == 3 and S[2] or S[3] end
      if u > 6 and y == 4 then c = S[4] end
    elseif y == 25 then c = INK elseif y == 26 then c = S[5] elseif y < 30 then c = (x % 8 == 4 and y == 28) and S[6] or noise(x, 3, 8, 7, 32) > 0.55 and RU[2] or S[3] elseif y == 30 then c = S[2] else c = INK end
    px(b, x, 64 + y, c)
    -- 1: rail on sleepers on a girder
    c = plate(x, y, 5)
    local tie = x % 16
    if y == 0 then c = noise(x, 0, 12, 8, 21) > 0.7 and SE[5] or SE[6]
    elseif y == 1 then c = SE[4] elseif y == 2 then c = SE[2] elseif y == 3 then c = tie > 3 and tie < 12 and RU[3] or INK
    elseif y < 10 then
      if tie > 1 and tie < 14 then c = y == 4 and CO[5] or (y == 9 or tie == 13) and CO[1] or noise(x, y * 3, 5, 9, 51) > 0.6 and CO[2] or CO[3]
        if y == 4 and (tie == 5 or tie == 10) then c = SE[4] end
      else c = INK end
    elseif y == 10 then c = INK elseif y == 11 then c = S[5] elseif y < 15 then c = (x % 8 == 4 and y == 13) and S[6] or noise(x, 6, 8, 11, 32) > 0.6 and RU[2] or S[4] elseif y == 15 then c = S[2] elseif y == 16 then c = INK
    elseif u < 5 then c = u == 0 and S[5] or u == 4 and INK or u == 3 and S[2] or S[3] end
    px(b, x, 32 + y, c)
    -- 7: brick; 6: platform slab over brick
    local row = y // 8; local bx = (x + (row % 2) * 8) % 16
    local id = noise((x + (row % 2) * 8) // 16, row, 1, 12, 16, 4)
    c = (bx == 0 or y % 8 == 0) and S[1] or id > 0.88 and CO[3] or id > 0.42 and RU[2] or id > 0.22 and RU[1] or CO[2]
    if y % 8 == 1 and bx > 0 then c = id > 0.88 and CO[4] or id > 0.6 and RU[3] or RU[2] end
    local soot = noise(x, y, 16, 13, 16, 2) * 0.7 + noise(x, y, 8, 14, 32, 4) * 0.3
    if soot > 0.68 and c ~= S[1] then c = S[3] elseif soot < 0.28 and c ~= S[1] then c = S[2] end
    px(b, x, 224 + y, c)
    if y == 0 then c = noise(x, 1, 9, 15, 28) > 0.72 and S[6] or S[7]
    elseif y < 3 then c = S[6]
    elseif y < 11 then c = noise(x, y, 7, 16, 36) > 0.62 and S[4] or S[5]
      if y > 4 and y < 8 and x % 16 < 13 and noise(x, y * 2, 9, 17, 28) > 0.4 then c = y == 5 and CO[6] or CO[5] end
      if x % 64 == 0 then c = S[2] elseif x % 64 == 1 then c = S[6] end
    elseif y == 11 then c = S[3] elseif y == 12 then c = INK elseif y == 13 and c ~= S[1] then c = S[1] end
    px(b, x, 192 + y, c)
  end end
  -- 5: decals over steel: patches, chalk, holes
  for i = 0, 7 do
    local x, y = i * 32, 160
    if i % 4 == 0 then bevel(b, x + 6, y + 8, 20, 16, S[4], S[5], S[2]); for _, p in ipairs{{8,10},{23,10},{8,21},{23,21}} do px(b, x + p[1], y + p[2], S[6]) end; rust(b, x + 6, y + 8, 20, 16, 20 + i, 0.6)
    elseif i % 4 == 1 then disc(b, x + 16, y + 15, 7, function(d) return d > 5.6 and RU[3] or INK end); for s = 0, 9 do px(b, x + 14 + s % 3, y + 22 + s, RU[2]) end
    elseif i % 4 == 2 then for s = 0, 26 do px(b, x + 10, y + 3 + s, RU[s % 6 == 0 and 3 or 2]); if s < 18 then px(b, x + 11, y + 3 + s, RU[1]) end; if s > 8 then px(b, x + 20, y + s, RU[2]) end end
    else for s = 0, 3 do line(b, x + 7 + s * 4, y + 10, x + 7 + s * 4, y + 19, S[6]) end; line(b, x + 5, y + 17, x + 21, y + 12, S[6]) end -- somebody counts days
  end
  -- moss over both tops
  for _, r in ipairs{{32, 32, 0.6, 3}, {192, 128, 0.57, 4}} do for x = 0, W - 1 do
    local k = noise(x, r[2], 16, 60, 16) * 0.7 + noise(x, r[2], 8, 61, 32) * 0.3
    if k > r[3] then
      local d = floor((k - r[3]) * 40)
      for y = 0, d do px(g, x, r[1] + y, M[y == 0 and (rnd() > 0.7 and 6 or 5) or y < d * 0.5 and 4 or 3]) end
      if d > 4 and rnd() > 0.75 then strand(g, x, r[1] + d, irnd(4, 14), 2) end
    end
  end end
  for y = 0, 31 do -- edges: angle iron
    for i, c in ipairs{S[6], S[4], S[4], S[2]} do px(b, i - 1, 96 + y, c) end; if y % 8 == 4 then px(b, 1, 96 + y, S[6]) end
    for i, c in ipairs{INK, S[3], S[3], S[2]} do px(b, 64 - i, 96 + y, c) end; if y % 8 == 4 then px(b, 61, 96 + y, S[5]) end
  end
  for i = 2, 7 do -- things on the ground
    local cx = i * 32 + 16
    if i < 5 then grass(g, cx, 127, 7 + i * 2, 3); if i == 3 then for f = 0, 2 do rect(g, cx - 7 + f * 6, 113 + f % 2 * 3, 2, 2, SE[6]); px(g, cx - 6 + f * 6, 114 + f % 2 * 3, CO[6]) end end
    elseif i == 5 then for r = 0, 6 do local x, y = cx - 12 + r * 3 + irnd(0, 2), 125 + r % 2; rect(b, x, y, irnd(3, 4), 128 - y, S[3]); rect(b, x, y, 2, 1, S[5]) end; bevel(b, cx + 7, 123, 5, 5, RU[2], RU[4], RU[1])
    elseif i == 6 then L.poly(b, {{cx - 11, 128}, {cx - 8, 123}, {cx + 5, 124}, {cx + 9, 128}}, function(x, y) return y == 124 and SE[5] or (x + y * 2) % 6 < 2 and S[4] or S[6] end); grass(g, cx + 6, 127, 7, 2, 4)
    else for k = 0, 2 do local x = cx - 10 + k * 7; rect(b, x, 124, 4, 4, SE[3]); rect(b, x, 124, 4, 1, SE[5]); px(b, x + 1, 123, SE[4]) end; grass(g, cx + 2, 127, 5, 2, 3) end
  end
  for i = 0, 7 do -- 4: vines and torn cables
    for _ = 1, 4 + i % 3 * 2 do strand(g, i * 32 + irnd(3, 28), 128, irnd(6, 14 + (i % 4) * 4), irnd(1, 2)) end
    if i % 3 == 1 then local x = i * 32 + 14; for s = 0, 21 do px(b, x + floor(s * s * 0.012), 128 + s, INK); px(b, x + 1 + floor(s * s * 0.012), 128 + s, S[4]) end; px(b, x + 5, 150, SE[5]) end
  end
  L.walkway(b, 256, "steel", SE, DU, 72)
  L.brittle(b, 288, S, RU[3], 82)
  save("tiles", {{"steel and brick", b}, {"growth", g}}, W, H)
end

-- SKY: a wide bright evening, wraps every 640 ----------------------------------------------------------------------------------
if want("sky") then
  local W, H = 640, 480
  local im = new(W, H)
  local cols = { DU[3], SE[3], SE[4], SE[5], SE[6] }
  local edges = { 62, 118, 172, 212 }
  for y = 0, H - 1 do for x = 0, W - 1 do
    local n = noise(x, y * 3.4, 80, 1, 8) * 0.5 + noise(x, y * 3.4, 40, 2, 16) * 0.3 + noise(x, y * 3.4, 16, 3, 40) * 0.2
    local v, i = y + (n - 0.5) * 74, 1
    while i < 5 and v > edges[i] do i = i + 1 end
    local e = i < 5 and edges[i] - v or 99 -- a dithered seam between bands
    if e < 3 and (x + y) % 2 == 0 then i = i + 1 end
    local dx, dy = x - 430, y - 196; local d = math.sqrt(dx * dx + dy * dy * 1.3)
    if d < 100 + n * 40 then i = min(5, i + 1) end
    local c = cols[i]
    if d < 24 then c = SE[6] elseif d < 27 then c = (x + y) % 2 == 0 and SE[6] or SE[5] elseif d < 52 and i == 5 then c = SE[5]; if d > 49 and (x + y) % 2 == 0 then c = SE[6] end end
    -- long thin evening streaks
    local s = noise(x, y * 7, 64, 4, 10) * 0.7 + noise(x, y * 7, 16, 5, 40) * 0.3
    if y > 150 and y < 214 and s > 0.62 and d > 30 then c = s > 0.66 and CO[6] or SE[5] end
    local gold = 1 - abs(y - 218) / 26 + (n - 0.5) * 1.1 -- the last of the sun in the dust over the horizon
    if d > 34 and gold > 0.62 then c = CO[6] elseif d > 34 and gold > 0.5 and (x + y) % 2 == 0 then c = CO[6] end
    px(im, x, y, c)
  end end
  save("sky", {{"sky", im}}, W, H)
end

-- CLOUDS: heaped evening clouds, 1100 wide ------------------------------------------------------------------------------------------
if want("clouds") then
  local W, H = 1100, 300
  local im = new(W, H)
  L.seed(12)
  local function cloud(cx, base, w, h, far)
    local z, nx, ny = {}, {}, {}
    local function puff(x, y, r)
      for j = floor(y - r), floor(y + r) do if j >= 0 and j <= base then for i = floor(x - r), floor(x + r) do
        local dx, dy = (i - x) / r, (j - y) / r; local q = 1 - dx * dx - dy * dy
        if q > 0 then local k, zz = j * 4096 + i + 1024, math.sqrt(q) * r + (y - base) * -0.15; if zz > (z[k] or -1) then z[k], nx[k], ny[k] = zz, dx, dy end end
      end end end
    end
    for i = 0, floor(w / 14) do puff(cx - w / 2 + i * 14 + irnd(-5, 5), base - irnd(0, 5), w * (0.05 + rnd() * 0.05)) end
    for i = 1, floor(w * h / 900) + 5 do
      local t = rnd() ^ 1.15; local hw = w * 0.44 * (1 - t ^ 1.2 * 0.74)
      puff(cx + (rnd() - 0.5) * 2 * hw + sin(t * 5 + cx) * w * 0.07, base - t * h, max(7, w * L.lerp(0.15, 0.1, t) * (0.6 + rnd() * 0.7)))
    end
    for k in pairs(z) do
      local i, j = k % 4096 - 1024, k // 4096
      local n = noise(i, j * 1.6, 13, 31)
      local l = nx[k] * 0.4 - ny[k] * 0.55 + (n - 0.5) * 0.3 + (base - j) / h * 0.5 - 0.12
      local c = l > 0.8 and SE[6] or l > 0.42 and SE[5] or l > 0.33 and CO[6] or l > -0.08 and SE[4] or SE[3]
      if far then c = l > 0.62 and SE[6] or l > 0.12 and SE[5] or l > 0.02 and CO[6] or SE[4] end
      if j < base - noise(i, 1, 24, 33) * 12 then px(im, i % W, j, c) end
    end
  end
  cloud(80, 258, 220, 40, true); cloud(420, 256, 150, 46, true); cloud(640, 260, 200, 34, true); cloud(980, 256, 190, 56, true)
  cloud(215, 246, 230, 172); cloud(850, 248, 280, 214); cloud(1060, 244, 100, 40)
  for _, s in ipairs{{40, 70, 90}, {470, 110, 130}, {1010, 84, 120}, {640, 40, 90}} do -- shreds
    for x = -s[3], s[3] do local t = 1 - (x / s[3]) ^ 2; local h = floor(t * 6 * noise(x, 1, 14, 41) + t * 2); for j = 0, h do px(im, (s[1] + x) % W, s[2] - j + floor(noise(x, 2, 30, 42) * 6), j > h - 2 and SE[5] or SE[4]) end end
  end
  save("clouds", {{"clouds", im}}, W, H)
end

-- FAR: the horizon, the first drowned blocks and the water between them, 900 wide ------------------------------------------------------
if want("far") then
  local W, H, HZ = 900, 480, 60
  local im = new(W, H)
  L.seed(5)
  for y = HZ, H - 1 do for x = 0, W - 1 do
    local d = y - HZ; local q = d * 1.6 + 60 * math.log(1 + d / 14) -- waves get longer and wider the closer they are
    local n = noise(x, q, 50, 1, 18) * 0.35 + noise(x, q * 2, 25, 2, 36) * 0.35 + noise(x, q * 3, 12.5, 3, 72) * 0.3
    local v = d + (n - 0.5) * (12 + d * 0.5)
    local i = v < 7 and 1 or v < 36 and 2 or v < 120 and 3 or v < 260 and 4 or 5
    if n > 0.66 then i = i - 1 elseif n < 0.34 then i = i + 1 end
    px(im, x, y, ({SE[6], SE[5], SE[4], S[6], SE[3]})[L.clamp(i, 1, 5)])
  end end
  local function block(x, y, w, h, k) -- k 0 = furthest
    local front, side, lit, win = SE[4], S[6], SE[5], S[6]
    if k == 1 then front, side, lit, win = S[6], SE[3], SE[4], SE[3] elseif k == 2 then front, side, lit, win = SE[3], DU[3], S[6], DU[3] end
    for i = 0, w - 1 do
      local ruin = floor(noise(x + i, k * 9, 5, 21) * (h > 14 and 8 or 3))
      for j = ruin, h - 1 do
        local c = i > w * 0.7 and side or front
        if j == ruin or (i == 0) then c = lit elseif i % 4 > 1 and j % 5 > 1 and j % 5 < 4 and noise((x + i) // 4, j // 5, 1, 22) > 0.4 then c = win end
        if h - j < h * 0.3 * noise(x + i, 7, 9, 23) + 2 then c = k == 2 and S[6] or SE[5] end -- haze at the foot
        px(im, (x + i) % W, y - h + j, c)
      end
      for j = 0, floor(h * 0.4) do if (j + floor(noise(x + i, j, 4, 24) * 4)) % 3 ~= 0 then px(im, (x + i) % W, y + j, k == 0 and SE[4] or k == 1 and S[6] or SE[3]) end end -- reflection
    end
  end
  local x = 0
  while x < W do local w = irnd(7, 26); if rnd() > 0.22 then local c = abs(((x + 450) % 900) - 450); block(x, HZ + 2, w, irnd(5, 18) + floor(max(0, 40 - c * 0.16) * rnd()) + (rnd() > 0.88 and 20 or 0), 0) end; x = x + w + irnd(0, 8) end
  for _ = 1, 17 do block(irnd(0, W), HZ + irnd(12, 34), irnd(14, 40), irnd(8, 30), 1) end
  for i = 1, 13 do block(irnd(0, W), HZ + 44 + i * 13 + irnd(-6, 6), irnd(34, 80), irnd(14, 46), 2) end
  save("far", {{"water", im}}, W, H)
end

-- A house block seen from slightly above. (x, y) = front left corner of the roof, going down to foot.
local function house(im, g, x, y, w, foot, c, o)
  local d, W = o.d or 14, im.width
  local function p(i, j, col) px(im, i % W, j, col) end
  for j = 0, d - 1 do for i = 0, w - 1 do -- roof
    local u = i + (d - j) // 2; local n = n2(x + u, (y - d + j) * 2, 12, o.salt)
    local col = j == 0 and c[5] or n > 0.62 and c[3] or c[4]
    if n > 0.7 and o.green then col = o.green end
    if i < 2 or i > w - 3 or j > d - 3 then col = c[5] end
    p(x + u, y - d + j, col)
  end end
  local fl, bay = o.floor or 22, o.bay or 14
  for i = 0, w - 1 do for j = 0, foot - y do
    local f, b = j % fl, (i + 3) % bay
    local col = i > w * 0.76 and c[2] or c[3]
    if j == 0 then col = c[5] elseif j < 3 then col = c[4] elseif i < 2 then col = c[4] elseif f == 0 then col = c[2] elseif f == 1 then col = c[4] end
    if f > 6 and f < 17 and b > 4 and b < 11 and i > 4 and i < w - 5 and j > 4 then
      local id = noise((x + i + 3) // bay, j // fl, 1, o.salt + 3)
      col = f == 7 and c[1] or id > 0.8 and (b + f) % 7 < 3 and c[5] or id < 0.16 and c[3] or c[1]
    end
    if o.torn and i > o.torn[1] + noise(j, 3, 9, 46) * 12 and i < o.torn[2] - noise(j, 5, 9, 47) * 16 and j > o.torn[3] and j < o.torn[4] then -- front fallen off, floors showing
      col = f < 3 and c[5] or f == 3 and c[1] or i % 26 < 2 and c[3] or (noise((x + i) // 26, j // fl, 1, 48) > 0.5 and f < 14 and c[2]) or c[1]
      if f > 13 and noise(x + i, j // fl, 6, 49) > 0.62 then col = c[4] end
    end
    if o.mural and i > o.mural[1] and i < o.mural[1] + 44 and j > o.mural[2] and j < o.mural[2] + 74 then local a, b2 = i - o.mural[1] - 22, j - o.mural[2] - 34; local q = n2(i, j, 8, 50); col = q > 0.62 and c[3] or (a * a + b2 * b2 < 230) and c[5] or (abs(a) + abs(b2) < 34) and RE[2] or c[4] end
    if o.sheet and i < o.sheet + (noise(j, 2, 18, 52) - 0.5) * 34 then local q = noise(x + i, y + j, 4, 53) * 0.6 + noise(x + i, y + j, 2, 54) * 0.4; if q > 0.42 then col = q > 0.66 and M[3] or q > 0.5 and M[2] or DU[2] end end
    local fog = (j - (o.fog or 170)) / 160 + (noise(x + i, y + j * 2, 30, 44) - 0.5) * 0.7
    if fog > 0.85 then col = c[5] elseif fog > 0.35 then col = (col == c[1]) and c[3] or c[4] end
    p(x + i, y + j, col)
  end end
  if g then
    for i = 0, w - 1 do local k = n2(x + i, y, 16, o.salt + 7); if k > 0.52 then for j = 0, floor((k - 0.52) * 120) do if noise(x + i, j, 4, 45) > 0.4 then px(g, (x + i) % W, y + 1 + j, o.leaf or M[2]) end end end end
  end
end

-- CITY: roofs below us, streets full of water at the very bottom, 1200 wide ------------------------------------------------------------------
if want("city") then
  local W, H = 1200, 650
  local im, g = new(W, H), new(W, H)
  L.seed(9)
  local far = { DU[3], DU[3], SE[3], S[6], SE[4] }
  local near = { DU[2], SE[2], DU[3], SE[3], S[6] }
  local WATER = 520
  for y = WATER - 14, H - 1 do for x = 0, W - 1 do
    local n = noise(x, y * 5, 48, 1, 25) * 0.6 + noise(x, y * 5, 16, 2, 75) * 0.4
    if y > WATER - 14 + n * 24 then
      px(im, x, y, n > 0.7 and SE[4] or n > 0.56 and S[6] or n < 0.3 and TE[3] or SE[3]) end
  end end
  for _, t in ipairs{{40, 160, 90, 0}, {214, 214, 120, 1}, {388, 60, 62, 2}, {500, 196, 104, 0}, {700, 176, 74, 1}, {806, 226, 150, 0}, {1010, 26, 72, 2}, {1112, 200, 100, 1}} do
    house(im, nil, t[1], t[2], t[3], WATER, far, { salt = 50 + t[4], floor = t[4] == 2 and 16 or 20, bay = t[4] == 1 and 16 or 12, d = 9, fog = t[4] == 2 and 220 or 130 })
  end
  -- the two tall ones are torn open at the top
  for _, t in ipairs{{388, 50, 62}, {1010, 16, 80}} do for i = 0, t[3] + 6 do local cut = floor((i / t[3]) ^ 2 * 60 + noise(i, 1, 7, 51) * 16); for j = -4, cut do im:drawPixel((t[1] + i) % W, max(0, t[2] + j), 0) end
    if i % 9 == 0 and i > 14 then for r = 1, irnd(4, 10) do px(im, t[1] + i + r // 4, t[2] + cut - r, DU[3]) end end end end
  for _, t in ipairs{{-40, 262, 150, 0}, {150, 300, 110, 1}, {300, 248, 128, 2}, {470, 318, 170, 3}, {668, 270, 96, 4}, {800, 330, 140, 5}, {960, 282, 150, 6}} do
    local k = t[4] % 3
    house(im, g, t[1], t[2], t[3], WATER + 8 + k * 6, near, { salt = 60 + t[4] * 5, floor = 20 + k * 3, bay = 13 + k * 2, d = 18, green = M[3], leaf = M[2], fog = 170,
      torn = ({[0] = {60, 128, 70, 190}, [3] = {20, 92, 40, 150}, [5] = {54, 120, 60, 170}})[t[4]], mural = ({[2] = {30, 90}, [6] = {40, 70}})[t[4]], sheet = ({[1] = 34, [4] = 44, [6] = 22})[t[4]] })
  end
  local function tank(x, y) lattice(im, x + 3, y, 26, 20, SE[3], SE[2], DU[2], 14); for j = 0, 24 do for i = 0, 31 do px(im, x + i, y - 25 + j, j % 8 == 7 and DU[2] or i < 3 and S[6] or i > 23 and SE[2] or SE[3]) end end; for j = 0, 9 do rect(im, x + 15 - j * 1.6, y - 35 + j, 2 + j * 3.2, 1, j == 0 and S[6] or DU[3]) end end
  tank(340, 238); tank(1040, 272); tank(20, 252)
  for _, t in ipairs{{530, 308, 34, 30}, {700, 260, 26, 22}, {60, 252, 40, 34}, {850, 320, 44, 32}, {210, 290, 30, 20}} do -- trees have taken the roofs
    rect(g, t[1], t[2] - 12, 2, 14, DU[2])
    for _ = 1, t[3] * 3 do local a, d = rnd() * 6.28, math.sqrt(rnd()); local lx, ly = t[1] + math.cos(a) * d * t[3] / 2, t[2] - t[4] * 0.62 + sin(a) * d * t[4] / 2; rect(g, floor(lx), floor(ly), 4, 3, ly < t[2] - t[4] * 0.75 and M[3] or M[2]) end
  end
  bevel(im, 484, 272, 92, 34, SE[2], SE[3], DU[2]); for i = 0, 5 do rect(im, 488 + i * 16, 306, 2, 12, SE[2]) end -- billboard with its picture gone
  for y = 276, 301 do for x = 488, 571 do local n = n2(x, y, 14, 71); if n > 0.56 then px(im, x, y, S[6]) elseif n > 0.5 then px(im, x, y, SE[4]) end end end
  for i = 0, 40 do px(im, 1000 + i // 14, 268 - i, DU[2]); px(im, 1001 + i // 14, 268 - i, SE[3]) end; for i = 0, 3 do rect(im, 996 - i, 232 + i * 7, 12 + i * 2, 1, DU[2]) end
  for _, t in ipairs{{262, 566, 40}, {640, 590, 56}, {930, 572, 34}, {1120, 600, 48}, {430, 612, 30}} do -- car roofs and a bus just above the water
    rect(im, t[1], t[2], t[3], 6, DU[2]); rect(im, t[1] + 2, t[2], t[3] - 4, 1, SE[4]); rect(im, t[1] - 5, t[2] + 6, t[3] + 10, 1, SE[4])
  end
  for i = 0, 118 do local y = 392 + floor(sin(i / 118 * math.pi) * 12); px(im, 136 + i * 0.4, y - 60 + i * 0.2, DU[2]) end
  for _, t in ipairs{{118, 420, 34}, {426, 400, 46}, {768, 410, 34}, {940, 440, 22}} do -- planks and washing between the houses
    rect(im, t[1], t[2], t[3], 3, S[6]); rect(im, t[1], t[2] + 3, t[3], 1, DU[2]); for i = 0, t[3], 8 do rect(im, t[1] + i, t[2] - 9, 1, 9, DU[2]) end; rect(im, t[1], t[2] - 9, t[3], 1, SE[3])
    for i = 0, t[3] // 11 do rect(im, t[1] + 3 + i * 10, t[2] - 30 + i % 2, 6, 9 + i % 3 * 3, ({S[6], RE[2], TE[3]})[i % 3 + 1]) end; rect(im, t[1], t[2] - 31, t[3], 1, DU[2])
  end
  for y = 540, H - 1 do for x = 0, W - 1 do -- broken reflections of the houses
    local up = im:getPixel(x, 1040 - y); local n = noise(x, y * 5, 20, 4, 60)
    if n > 0.5 and (up == near[1] or up == near[2] or up == near[3]) then px(im, x, y, n > 0.62 and TE[2] or DU[3]) end
  end end
  for x = 0, W - 1 do for y = WATER + 6, H - 1 do local n = noise(x, y * 6, 24, 3, 50); if n > 0.76 then px(im, x, y, SE[4]) end end end
  for _, t in ipairs{{352, 586}, {860, 604}} do L.poly(im, {{t[1] - 16, t[2] - 4}, {t[1] + 18, t[2] - 5}, {t[1] + 12, t[2] + 3}, {t[1] - 11, t[2] + 3}}, function(x, y) return y < t[2] - 2 and S[6] or DU[2] end); rect(im, t[1], t[2] - 13, 4, 9, DU[2]); rect(im, t[1], t[2] - 16, 4, 3, S[6]); line(im, t[1] + 5, t[2] - 16, t[1] + 9, t[2] + 5, S[6]) end -- somebody poling a boat -- glints also over the feet of houses
  save("city", {{"blocks", im}, {"growth", g}}, W, H)
end

-- VIADUCT: the other track, below ours and broken, 1400 wide -------------------------------------------------------------------------------------
if want("viaduct") then
  local W, H, D = 1400, 840, 130
  local im, g = new(W, H), new(W, H)
  L.seed(17)
  local hi, c, lo = SE[3], SE[2], DU[2]
  for y = 772, H - 1 do for x = 0, W - 1 do
    local n = noise(x, y * 5, 40, 1, 35) * 0.6 + noise(x, y * 5, 20, 2, 70) * 0.4
    if y > 772 + n * 26 then px(im, x, y, n > 0.68 and TE[4] or n > 0.6 and SE[3] or n < 0.34 and TE[2] or TE[3]) end
  end end
  local function pier(x, top)
    for v = top, 800, 74 do -- wider towards the foot
      local a, b = 20 + (v - top) * 0.045, 20 + (v + 74 - top) * 0.045
      strut(im, x - a, v, x + b - 4, v + 74, 3, c, c, lo); strut(im, x + a - 4, v, x - b, v + 74, 3, c, lo, lo)
      rect(im, x - b - 3, v + 70, b * 2 + 6, 6, c); rect(im, x - b - 3, v + 70, b * 2 + 6, 1, hi)
      strut(im, x - a - 4, v, x - b - 4, v + 74, 7, hi, c, lo); strut(im, x + a - 3, v, x + b - 3, v + 74, 7, c, c, lo)
    end
    bevel(im, x - 34, top - 6, 68, 9, c, hi, lo)
  end
  for _, x in ipairs{110, 400, 700, 1240} do pier(x, D + 40) end
  local function deck(x0, x1)
    for x = x0, x1 do
      local u = x % 40
      for y = D, D + 35 do
        local v = y - D
        local col = v == 0 and S[6] or v < 4 and (x % 10 < 6 and c or lo) or v == 4 and lo or v < 7 and hi or v < 28 and c or v == 28 and hi or v < 33 and c or lo
        if v > 7 and v < 28 then local k = u < 20 and u or 40 - u; col = (abs(k - (v - 7)) < 2) and hi or (u == 0 or u == 1 or u == 20) and hi or (noise(x, y, 14, 3) > 0.6 and lo or DU[2]) end
        if n2(x, y, 11, 4) > 0.68 and v > 4 then col = RU[1] end
        px(im, x % W, y, col)
      end
    end
  end
  deck(-130, 812); deck(1150, 1270)
  for i = 0, 6 do for s = 0, 14 + i * 3 do px(im, 812 + s, D + 2 + i * 4 + floor(s * s * 0.035), hi); px(im, 1150 - s, D + 3 + i * 4 + floor(s * s * 0.05), c) end end
  -- the part that fell: one end still up, the other in the water
  for s = 0, 560 do local x, y = 836 + s * 0.42, D + 60 + s; for i = 0, 30 do local col = i < 2 and hi or i > 27 and lo or (s % 34 < 3 or abs(s % 34 - i) < 2) and hi or c; px(im, x + i, y, col) end end
  local function mast(x, h, arm)
    rect(im, x, D - h, 4, h, c); rect(im, x, D - h, 1, h, hi); strut(im, x, D - h + 8, x + arm, D - h + 8, 2, hi, c, lo); line(im, x + 2, D - h + 24, x + arm * 0.8, D - h + 9, c)
    rect(im, x + arm - 2, D - h + 9, 3, 6, S[6]); return x + arm, D - h + 16
  end
  local last
  for _, m in ipairs{{40, 104, 26}, {250, 108, 26}, {470, 100, 26}, {690, 106, 26}} do
    local x, y = mast(m[1], m[2], m[3])
    if last then for i = 0, x - last[1] do local t = i / (x - last[1]); px(im, last[1] + i, last[2] + (y - last[2]) * t + sin(t * math.pi) * 9, c) end end
    last = {x, y}
  end
  for s = 0, 150 do px(im, 716 + s * 0.5, D - 90 + s * 1.2 + sin(s / 14) * 3, c) end
  -- somebody lives over there: a tarpaulin, a stove pipe, washing on a line, one small light
  L.poly(im, {{540, D}, {556, D - 34}, {604, D - 38}, {624, D}}, function(x, y) return (x + y * 2) % 23 == 0 and lo or y < D - 30 and S[6] or n2(x, y, 9, 8) > 0.55 and RE[2] or RE[1] end)
  rect(im, 572, D - 20, 13, 20, lo); rect(im, 575, D - 14, 5, 6, GL[1]); rect(im, 576, D - 13, 2, 3, GL[2])
  rect(im, 612, D - 52, 3, 40, c); rect(im, 610, D - 54, 7, 2, hi)
  for i = 0, 74 do px(im, 616 + i, D - 44 + floor(sin(i / 74 * math.pi) * 6), lo) end
  for i, q in ipairs{{626, 12, S[6]}, {642, 16, TE[3]}, {660, 9, RE[2]}, {672, 14, S[6]}} do rect(im, q[1], D - 40, 10, q[2], q[3]); rect(im, q[1] + 7, D - 39, 3, q[2] - 1, lo) end
  for x = 0, 812 do if rnd() > 0.9 then strand(g, x, D + 35, irnd(8, 60), 1) end end
  for x = 0, W - 1 do local k = noise(x, 2, 26, 61, 53); if k > 0.62 and (x < 806 or x > 1156) then for j = 0, floor((k - 0.62) * 16 + rnd() * 3) do px(g, x, D + 2 - j, j == 0 and M[2] or M[3]) end end end
  for _, x in ipairs{96, 414, 690, 1230} do ivy(g, x, D + 70, 16, 100, 1, 190); ivy(g, x + 14, D + 170, 12, 160, 1, 150); for _ = 1, 16 do strand(g, x + irnd(-20, 24), D + irnd(40, 200), irnd(30, 90), 1) end end
  save("viaduct", {{"steel", im}, {"growth", g}}, W, H)
end

-- MIST: stepped see-through bands, 768x130 ------------------------------------------------------------------------------------------------------------
if want("mist") then
  local W, H = 768, 130
  local im = new(W, H)
  for y = 0, H - 1 do for x = 0, W - 1 do
    local n = noise(x, y * 3, 96, 91, 8) * 0.6 + noise(x, y * 3, 32, 92, 24) * 0.4
    local v = n * sin(y / H * math.pi)
    local a = v > 0.58 and 120 or v > 0.46 and 84 or v > 0.34 and 44 or 0
    if a > 0 then im:drawPixel(x, y, app.pixelColor.rgba(195, 205, 201, a)) end
  end end
  save("mist", {{"mist", im}}, W, H)
end

-- PIER: a riveted tower, two tiles wide, all the way down ------------------------------------------------------------------------------------------------
if want("pier") then
  local W, H = 64, 1152
  local im, g = new(W, H), new(W, H)
  L.seed(23)
  rect(im, 0, 0, W, H, S[1])
  for y = 0, H - 1 do for x = 12, 51 do if n2(x, y, 14, 3) > 0.52 then px(im, x, y, INK) end end end
  for y = 0, H - 1, 64 do
    strut(im, 10, y + 6, 48, y + 60, 5, S[5], S[3], INK); strut(im, 49, y + 6, 11, y + 60, 5, S[4], S[3], INK)
    disc(im, 32, y + 34, 7, function(d, dx, dy) return d > 6 and INK or dy < -3 and S[5] or S[4] end)
    for _, p in ipairs{{29,31},{35,31},{29,37},{35,37}} do px(im, p[1], y + p[2], S[6]) end
  end
  for _, e in ipairs{0, 52} do for y = 0, H - 1 do
    for i, col in ipairs(e == 0 and {S[6], S[5], S[4], S[4], S[4], S[4], S[3], S[3], S[3], S[2], INK, INK} or {INK, S[5], S[4], S[3], S[3], S[3], S[3], S[3], S[2], S[2], S[2], INK}) do px(im, e + i - 1, y, col) end
    if y % 8 == 3 then px(im, e + 4, y, S[6]); px(im, e + 4, y + 1, S[1]) end
  end end
  for y = 0, H - 1, 64 do
    bevel(im, 0, y, W, 6, S[4], S[6], INK); for x = 4, 60, 8 do px(im, x, y + 3, S[6]) end
    if y % 256 == 0 then bevel(im, 0, y + 6, W, 12, S[3], S[5], INK); for x = 4, 60, 8 do px(im, x, y + 11, S[5]); px(im, x, y + 12, S[1]) end end
  end
  rust(im, 0, 0, W, 420, 31, 0.57, 0); rust(im, 0, 420, W, H - 420, 31, 0.5, 0)
  bevel(im, 18, 84, 26, 18, CO[5], CO[6], CO[3]); text(im, "4", 21, 88, 2, INK); text(im, "1", 30, 88, 2, INK); rust(im, 18, 84, 26, 18, 35, 0.62)
  ivy(g, 12, 260, 30, 150, 2, 110); ivy(g, 52, 420, 26, 200, 2, 120); ivy(g, 20, 640, 46, 220, 2, 240); ivy(g, 40, 900, 60, 260, 1, 380); ivy(g, 30, 1090, 70, 160, 1, 330)
  for y = 180, 1100 do local x = 14 + floor(sin(y / 31) * 9 + sin(y / 11) * 2); px(g, x, y, M[2]); if y % 3 ~= 0 then px(g, x + 1, y, M[3]) end; if y % 9 == 0 then rect(g, x - 2, y, 3, 2, M[4]) end end
  save("pier", {{"steel", im}, {"growth", g}}, W, H)
end

-- WRECK: fallen girders under the gaps, three widths on one sheet. Each fills its solid (two tiles high) from 24px down ---------------------------------------
if want("wreck") then
  local W, H = 640, 330
  local im, g = new(W, H), new(W, H)
  L.seed(29)
  local slices, y0 = {}, 0
  for k, w in ipairs{256, 448, 608} do
    local y = y0 + 24
    for x = 0, w - 1 do
      local bend = floor(sin(x / w * 9 + k) * 5 + sin(x / 37) * 2)
      for v = 0, 63 do
        local t, col = v - 10 - bend, S[1]
        if v < 2 then col = S[4] elseif v < 10 + bend then col = n2(x, v, 6, 5) > 0.55 and S[3] or S[2] end -- rubble packed on the flange
        if t >= 0 then
          local u = (x + bend * 2) % 44
          col = t == 0 and S[6] or t < 4 and S[4] or t == 4 and INK or t < 38 and (u < 4 and (u == 0 and S[5] or S[3]) or u == 4 and INK or S[3]) or t == 38 and S[5] or t < 43 and S[4] or t == 43 and INK or S[1]
          if t > 4 and t < 38 and abs(u - 24) + abs(t - 21) < 10 then col = abs(u - 24) + abs(t - 21) > 8 and S[4] or INK end -- lightening holes
          if (t == 2 or t == 40) and x % 8 == 3 then col = S[6] end
          if n2(x, v + k * 90, 12, 6) > 0.5 and col ~= INK then col = RU[t < 1 and 4 or n2(x, v + k * 90, 12, 6) > 0.62 and 3 or 2] end
        end
        if v == 63 then col = INK end
        px(im, x, y + v, col)
      end
      if noise(x, k, 18, 7) > 0.6 then for j = 1, floor((noise(x, k, 18, 7) - 0.6) * 20) do px(g, x, y - j + 2, M[j == 1 and 3 or 4]) end end
      if rnd() > 0.93 then strand(g, x, y + 63, irnd(6, 22), 1) end
    end
    for _ = 1, w // 60 do -- rails and rods sticking out of it, below the spikes
      local x, s = irnd(20, w - 40), rnd() > 0.5 and 1 or -1
      for i = 0, 26 do local yy = y + 58 + i * 0.5 + i * i * 0.012; px(im, x + i * s, yy, RU[3]); px(im, x + i * s, yy + 1, RU[1]) end
    end
    slices["l-wreck" .. w] = {0, y0, w, 108}
    y0 = y0 + 110
  end
  save("wreck", {{"steel", im}, {"growth", g}}, W, H, slices)
end

-- TOWER: the clock tower's head, 9 x 10 tiles, solid, with a crown that juts out a tile on both sides ----------------------------------------------------------------------------------------------------------
local function masonry(im, x0, y0, w, h, k, salt) -- k: 0 bright, 1 for things behind
  for y = y0, y0 + h - 1 do for x = x0, x0 + w - 1 do
    local row = y // 8; local bx = (x + (row % 2) * 8) % 16; local id = noise((x + (row % 2) * 8) // 16, row, 1, salt)
    local c = (bx == 0 or y % 8 == 0) and (k == 0 and S[1] or INK) or id > 0.8 and CO[3 - k] or id > 0.4 and RU[2 - (k > 0 and id < 0.6 and 1 or 0)] or RU[1]
    if y % 8 == 1 and bx > 0 and k == 0 then c = id > 0.6 and CO[4] or RU[3] end
    local n = n2(x, y, 22, salt + 1); if n > 0.64 then c = (bx == 0 or y % 8 == 0) and S[1] or S[3 - k] elseif n < 0.27 and k == 0 then c = c == S[1] and c or S[2] end
    px(im, x, y, c)
  end end
end
local function quoins(im, x, y0, h, w, k)
  for y = 0, h - 1 do
    local row = y // 16; local ww = row % 2 == 0 and w or w - 7
    for i = 0, ww - 1 do local v = y % 16; px(im, w < 0 and x or x + i, y0 + y, v == 15 and INK or v == 0 and S[6 - k] or i == ww - 1 and S[2] or n2(x + i, y0 + y, 9, 71) > 0.6 and S[4 - k] or S[5 - k]) end
  end
end
if want("tower") then
  local W, H = 288, 320
  local im, g = new(W, H), new(W, H)
  L.seed(33)
  masonry(im, 0, 0, W, H, 0, 5)
  quoins(im, 0, 0, H, 26, 0); local q = new(26, H); quoins(q, 0, 0, H, 26, 1)
  for y = 0, H - 1 do for x = 0, 25 do local c = q:getPixel(25 - x, y); if app.pixelColor.rgbaA(c) > 0 then px(im, W - 26 + x, y, c) end end end
  for _, b in ipairs{{0, 26}, {276, 44}} do local y, h = b[1], b[2] -- cornices
    rect(im, 0, y, W, h, S[4]); rect(im, 0, y, W, 2, S[7]); rect(im, 0, y + 2, W, 3, S[5]); rect(im, 0, y + 5, W, 1, INK)
    for x = 0, W - 1 do for v = 6, h - 1 do local u = x % 18; if v < 16 then px(im, x, y + v, u < 11 and (u == 0 and S[6] or v == 6 and S[6] or S[4]) or INK) elseif v == 16 then px(im, x, y + v, INK) else px(im, x, y + v, v == 17 and S[5] or n2(x, y + v, 12, 8) > 0.6 and S[3] or S[4]) end end end
    rect(im, 0, y + h - 1, W, 1, INK); rect(im, 0, y + h - 2, W, 1, S[2])
  end
  local cx, cy, r = 144, 150, 104
  disc(im, cx, cy, r, function(d, dx, dy)
    local a = math.atan(dy, dx)
    if d > r - 2 then return INK elseif d > r - 12 then local l = (-dy * 0.8 + dx * -0.3) / r; return (floor((a + 3.1416) / 0.2618) % 2 == 0 and (d > r - 3.6)) and S[3] or l > 0.3 and S[7] or l > -0.3 and S[5] or S[3]
    elseif d > r - 14 then return INK elseif d > r - 18 then return dy < 0 and RU[3] or RU[2] end
    local n = n2(cx + dx, cy + dy, 20, 11)
    local c = n > 0.64 and CO[5] or n < 0.3 and SE[4] or CO[6]
    if d < 66 and d > 64 then c = CO[4] end
    if n > 0.72 then c = CO[4] end
    return c
  end)
  for i = 0, 59 do local a = i / 60 * 6.2832; local r0 = i % 5 == 0 and 66 or 80
    for d = r0, 83 do local x, y = cx + math.cos(a) * d, cy + sin(a) * d
      if i % 5 == 0 then local tx, ty = -sin(a), math.cos(a); for w = -2, 2 do if i % 15 == 0 or abs(w) > 0 then px(im, x + tx * w * 1.4, y + ty * w * 1.4, S[2]) end end else px(im, x, y, S[3]) end end end
  -- broken segment, lower right: the works behind it, and a nest
  local hole = {{150, 172}, {168, 146}, {196, 140}, {214, 150}, {231, 143}, {236, 168}, {226, 200}, {204, 226}, {172, 240}, {152, 226}, {158, 204}, {146, 190}}
  L.poly(im, hole, function(x, y) return n2(x, y, 14, 14) > 0.55 and S[1] or INK end)
  local function gear(x, y, rr, c) disc(im, x, y, rr, function(d, dx, dy) local a = math.atan(dy, dx); if d > rr - 4 and sin(a * rr * 0.55) < 0 then return end; if d > rr * 0.6 or abs(sin(a * 2)) < 0.2 or d < 4 then return dy < -rr * 0.3 and RU[3] or c end end) end
  gear(204, 164, 24, RU[2]); gear(176, 186, 15, S[3])
  for i = 1, 150 do -- twigs and wire
    local a = rnd() * 3.1416; local x, y = 190 + math.cos(a) * irnd(8, 34), 214 + sin(a) * irnd(2, 15); local l = irnd(8, 18); local t = (rnd() - 0.5) * 0.9
    line(im, x - l / 2, y - t * l / 2, x + l / 2, y + t * l / 2, ({CO[2], CO[3], CO[4], CO[5], S[3], RU[2]})[irnd(1, 6)])
  end
  for i, e in ipairs{{180, 205}, {191, 203}, {201, 206}} do disc(im, e[1], e[2], 6, function(d, dx, dy) return d > 5 and INK or dy < -1 and dx < 1 and TE[6] or TE[5] end) end
  for i, e in ipairs{{166, 212, SE[5]}, {214, 214, TE[4]}, {208, 219, SE[6]}, {176, 221, RE[4]}} do rect(im, e[1], e[2], 3, 2, e[3]) end -- shiny things it collected
  for i = 1, #hole do local a, b = hole[i], hole[i % #hole + 1]; line(im, a[1], a[2], b[1], b[2], a[2] > 190 and S[6] or INK); line(im, a[1] + 1, a[2] + 1, b[1] + 1, b[2] + 1, INK) end
  for _, c in ipairs{{150, 172, 118, 158, 96, 170}, {168, 146, 172, 118, 188, 96}} do line(im, c[1], c[2], c[3], c[4], INK); line(im, c[3], c[4], c[5], c[6], INK) end
  local function hand(a, l, w) local dx, dy = math.cos(a), sin(a); for d = -16, l do local ww = d < 0 and w + 1 or w * (1 - d / l * 0.55); for s = -ww, ww, 0.5 do px(im, cx + dx * d - dy * s, cy + dy * d + dx * s, abs(s) > ww - 1 and INK or (s < 0 and S[3] or S[2])) end end end
  hand(-2.55, 46, 5); hand(-1.0, 74, 4) -- it stopped at five past ten
  disc(im, cx, cy, 8, function(d, dx, dy) return d > 7 and INK or dy < -2 and RU[5] or RU[3] end)
  for _, x in ipairs{64, 120, 230} do for s = 0, irnd(30, 60) do px(im, x, 254 + s, S[2]) end end
  ivy(g, 40, 40, 90, 60, 2, 200); ivy(g, 22, 110, 44, 120, 2, 190); ivy(g, 250, 250, 80, 70, 2, 220); ivy(g, 276, 180, 30, 130, 2, 130)
  for _ = 1, 30 do strand(g, irnd(2, 60), irnd(30, 120), irnd(12, 60), irnd(2, 3)); strand(g, irnd(210, 285), irnd(180, 276), irnd(12, 40), irnd(2, 3)) end
  local W2 = W + 64
  local im2, g2 = new(W2, H), new(W2, H)
  im2:drawImage(im, Point(32, 0)); g2:drawImage(g, Point(32, 0))
  for _, side in ipairs{0, 1} do
    local x0 = side * (W + 32)
    rect(im2, x0, 0, 32, 32, S[4]); rect(im2, x0, 0, 32, 2, S[7]); rect(im2, x0, 2, 32, 3, S[5]); rect(im2, x0, 5, 32, 1, INK)
    for x = x0, x0 + 31 do local u = (x - 32) % 18
      for v = 6, 15 do px(im2, x, v, u < 11 and ((u == 0 or v == 6) and S[6] or S[4]) or INK) end
      px(im2, x, 16, INK); px(im2, x, 17, S[5])
      for v = 18, 28 do px(im2, x, v, n2(x, v, 12, 8) > 0.6 and S[3] or S[4]) end
      px(im2, x, 29, S[2]); px(im2, x, 30, S[1]); px(im2, x, 31, INK)
    end
    if side == 0 then rect(im2, 0, 2, 1, 28, S[6]); rect(im2, 0, 5, 1, 1, INK) else rect(im2, W2 - 2, 2, 1, 28, S[2]); rect(im2, W2 - 1, 0, 1, 32, INK) end
    for s = 0, 21 do -- a carved bracket under it
      local w = floor(20 * math.sqrt(1 - (s / 22) ^ 2)); local x1 = side == 0 and 32 - w or W + 32
      rect(im2, x1, 32 + s, w, 1, S[3]); rect(im2, side == 0 and 32 - w or W + 32 + w - 1, 32 + s, 1, 1, INK)
      if w > 6 then rect(im2, side == 0 and 32 - w + 1 or W + 32 + w - 3, 32 + s, 2, 1, side == 0 and S[5] or S[2]) end
      if w > 10 and s % 6 == 4 then rect(im2, side == 0 and 32 - w + 4 or W + 33, 32 + s, w - 5, 1, S[2]) end
    end
    for _ = 1, 5 do strand(g2, x0 + irnd(2, 29), irnd(26, 31), irnd(8, 26), 2) end
  end
  save("tower", {{"masonry", im2}, {"growth", g2}}, W2, H)
end

-- LEGS: the arch the tower stands on, behind the platform. 320 x 257 ------------------------------------------------------------------------------------------
if want("legs") then
  local W, H = 320, 257
  local im, g = new(W, H), new(W, H)
  L.seed(37)
  local cx, r = 160, 92
  local function open(x, y, e) local dx = abs(x + 0.5 - cx); return dx < r + e and (y > 112 or dx * dx + (y - 112) ^ 2 < (r + e) ^ 2) end
  masonry(im, 16, 0, 288, H, 1, 15)
  for y = 0, H - 1 do for x = 16, 303 do
    if open(x, y, 0) then im:drawPixel(x, y, 0)
    elseif open(x, y, 13) then
      local a = y > 112 and y / 16 or math.atan(y - 112, x - cx) * 6.4
      px(im, x, y, (open(x, y, 1) or not open(x, y, 12) or a % 1 < 0.09) and INK or open(x, y, 3) and S[5] or n2(x, y, 9, 17) > 0.6 and S[2] or S[3])
    end
  end end
  for _, x in ipairs{16, 290} do for y = 0, H - 1 do local v = y % 16; for i = 0, 13 do px(im, x + i, y, v == 15 and INK or (i == 0 or v == 0) and S[4] or i == 13 and INK or S[3]) end end end
  L.poly(im, {{148, 4}, {172, 4}, {167, 34}, {153, 34}}, function(x, y, t) return t < 0.12 and S[6] or t > 0.88 and INK or S[4] end) -- keystone
  for _, x in ipairs{10, 246} do bevel(im, x, 224, 64, 33, S[3], S[5], INK); bevel(im, x + 3, 214, 58, 10, S[3], S[5], INK); for i = 0, 2 do rect(im, x + 14 + i * 16, 226, 1, 31, INK) end end
  bevel(im, 10, 104, 62, 8, S[4], S[6], INK); bevel(im, 248, 104, 62, 8, S[4], S[6], INK) -- where the arch springs
  -- hanging clock under the arch, its glass gone
  rect(im, 158, 34, 4, 26, S[2]); rect(im, 158, 34, 1, 26, S[5])
  disc(im, 160, 76, 19, function(d, dx, dy) return d > 17.8 and INK or d > 14 and (dy < -4 and S[6] or S[4]) or d > 13 and INK or n2(160 + dx, dy, 8, 18) > 0.6 and CO[5] or CO[6] end)
  for i = 0, 11 do local a = i * 0.5236; px(im, 160 + math.cos(a) * 11, 76 + sin(a) * 11, S[2]) end; line(im, 160, 76, 152, 71, INK); line(im, 160, 76, 165, 66, INK); line(im, 161, 76, 166, 66, INK)
  -- iron gate, one wing torn off and leaning
  local function gate(x, w, lean) for i = 0, w, 6 do local s = floor(i * lean); rect(im, x + i, 150 + s, 2, 107 - s, S[2]); px(im, x + i, 149 + s, S[5]); px(im, x + i, 150 + s, S[4]) end; for _, y in ipairs{162, 206, 248} do for i = 0, w do rect(im, x + i, y + floor(i * lean), 1, 3, S[2]); px(im, x + i, y + floor(i * lean), S[4]) end end end
  gate(70, 36, 0); gate(222, 28, -0.25)
  ivy(g, 40, 60, 60, 120, 1, 210); ivy(g, 56, 180, 34, 130, 1, 130); ivy(g, 280, 30, 60, 60, 1, 120); ivy(g, 160, 12, 160, 24, 1, 110)
  for _ = 1, 34 do local x = irnd(74, 246); strand(g, x, 112 - floor(math.sqrt(max(0, r * r - (x - cx) ^ 2))), irnd(8, 44), irnd(1, 2)) end
  save("legs", {{"masonry", im}, {"growth", g}}, W, H)
end

-- CANOPY: the platform roof with the station's name, behind the hero. 330 x 230 --------------------------------------------------------------------------------
if want("canopy") then
  local W, H = 330, 231
  local im, g = new(W, H), new(W, H)
  L.seed(41)
  for _, x in ipairs{60, 250} do -- columns with cast brackets
    for y = 40, H - 1 do for i = -5, 5 do px(im, x + i, y, abs(i) == 5 and INK or i < -2 and S[5] or i < 2 and S[3] or S[2]) end end
    bevel(im, x - 10, 214, 21, 17, S[3], S[5], INK); bevel(im, x - 8, 204, 17, 5, S[4], S[6], INK); bevel(im, x - 8, 92, 17, 5, S[4], S[6], INK)
    for s = 0, 56 do local y = 92 - floor(math.sqrt(max(0, 56 * 56 - (56 - s) ^ 2)) * 0.82); for _, q in ipairs{1, -1} do rect(im, x + q * s, y, 1, 4, s % 7 == 0 and S[5] or S[3]); px(im, x + q * s, y + 4, INK) end end
    for _, q in ipairs{1, -1} do disc(im, x + q * 17, 66, 8, function(d) return d > 5.5 and d < 7.5 and S[4] or nil end) end
  end
  -- glass butterfly roof: two slopes, half its panes missing
  for x = 6, 323 do
    local t = abs(((x - 60) % 190) - 95) / 95; local y = 44 - floor((1 - t) * 26)
    local pane = floor((x - 6) / 20)
    for j = 0, 13 do local gone = noise(pane, 3, 1, 19) > 0.52; if (x - 6) % 20 < 2 then px(im, x, y + j, S[4]) elseif j > 2 and j < 11 and (not gone or n2(x, y + j, 9, 20) > 0.66) then px(im, x, y + j, (x + j * 2) % 17 < 4 and TE[4] or TE[3]) end end
    px(im, x, y, S[6]); px(im, x, y + 1, S[4]); px(im, x, y + 2, INK); px(im, x, y + 11, S[4]); px(im, x, y + 12, S[3]); px(im, x, y + 13, INK)
  end
  -- name board on chains; one chain has let go
  local sgn = new(150, 40)
  rect(sgn, 0, 0, 150, 34, INK); rect(sgn, 1, 1, 148, 32, S[5]); rect(sgn, 3, 3, 144, 28, TE[2]); rect(sgn, 3, 3, 144, 1, TE[3]); rect(sgn, 3, 26, 144, 3, RE[3])
  rust(sgn, 0, 0, 150, 34, 43, 0.66); text(sgn, "SKYGATE", 12, 8, 3, SE[6]); text(sgn, "4", 128, 8, 3, GL[1])
  for x = 0, 149 do local dy = floor(x * 0.085); for y = 0, 33 do px(im, 84 + x, 78 + y + dy, sgn:getPixel(x, y)) end end
  for y = 38, 78, 3 do px(im, 92, y, S[5]); px(im, 92, y + 1, S[3]) end; for y = 38, 52, 3 do px(im, 226, y, S[5]); px(im, 226, y + 1, S[3]) end; for y = 78, 88, 3 do px(im, 226 + (88 - y) // 3, y, S[5]) end
  outline(im)
  ivy(g, 40, 38, 90, 26, 2, 110); ivy(g, 262, 34, 80, 24, 2, 90); ivy(g, 60, 90, 24, 100, 2, 80)
  for _ = 1, 34 do local x = irnd(8, 320); if x < 100 or x > 200 then strand(g, x, 48, irnd(10, 46), 2) end end
  save("canopy", {{"iron", im}, {"growth", g}}, W, H)
end

-- Inside of a carriage, drawn lying the right way up. v 0 = ceiling, v 127 = floor. The windows are holes ------------------------------------------------------
local function interior(len, o)
  local im, g = new(len, 128), new(len, 128)
  local c0, w0, w1 = o.ceil, o.w0, o.w1
  L.seed(o.seed)
  for u = 0, len - 1 do for v = 0, 127 do
    local seg, s = o.segs[u // 64 % #o.segs + 1], u % 64
    local c
    if v < c0 + 3 then c = S[2]
    elseif v < w0 - 5 then -- adverts above the windows
      c = v == c0 + 3 and INK or S[4]
      local a = (u % 48); local id = noise(u // 48, 5, 1, o.seed)
      if a > 3 and a < 44 and v > c0 + 4 and v < w0 - 7 and id > 0.25 then c = ({RE[2], CO[4], TE[3], CO[5]})[1 + floor(id * 3.99)]; if (a + v * 3) % 13 < 4 and v % 3 == 0 then c = S[6] end end
    elseif v < w1 + 6 then
      c = v == w0 - 5 and INK or v == w0 - 4 and S[4] or TE[2]
      if seg == "door" then -- folding doors, standing open
        if s > 12 and s < 51 and v >= w0 - 1 then c = nil end
      else
        local a = s % 64
        if a > 7 and a < 56 and v >= w0 and v < w1 then c = nil elseif a > 5 and a < 58 and v >= w0 - 2 and v < w1 + 2 then c = (v == w1 or a == 56) and S[5] or (v == w0 - 2 or a == 6) and S[4] or INK end
      end
    else c = v < w1 + 8 and S[4] or n2(u, v, 13, o.seed + 1) > 0.6 and TE[1] or TE[2] end
    if seg == "door" and v >= w0 - 1 then
      if s > 12 and s < 51 then c = nil end
      if s == 12 or s == 51 then c = INK elseif s > 6 and s < 12 then c = s == 7 and S[6] or s < 10 and S[4] or S[2] elseif s > 51 and s < 57 then c = s == 52 and S[5] or S[3] end
      if (s > 12 and s < 19 or s > 44 and s < 51) then c = (s == 13 or s == 45) and S[5] or (v > w0 + 6 and v < w1 and s % 3 ~= 0) and TE[3] or v % 30 == 0 and INK or S[3] end
    end
    if c then px(im, u, v, c) end
  end end
  -- broken glass still in the frames
  for k = 0, len // 64 - 1 do if o.segs[k % #o.segs + 1] ~= "door" then
    local x = k * 64 + 8
    for i = 0, 47 do for j = 0, w1 - w0 - 1 do
      local e = min(i, 47 - i, j, w1 - w0 - 1 - j)
      local n = noise(x + i, j, 11, o.seed + 5) * 0.7 + noise(x + i, j, 4, o.seed + 6) * 0.3
      if n > 0.5 + e * 0.022 then px(im, x + i, w0 + j, (i + j) % 19 < 4 and TE[5] or (i + j) % 19 < 7 and TE[4] or TE[3]) end
    end end
    if k % 3 == 1 then rect(im, x + 23, w0, 2, w1 - w0, S[4]); rect(im, x + 25, w0, 1, w1 - w0, INK) end
  end end
  -- long bench under the windows
  local b = w1 + 11
  for k = 0, len // 64 - 1 do if o.segs[k % #o.segs + 1] ~= "door" then
    local x = k * 64
    for i = 2, 61 do for j = 0, 127 - b do
      local pad, c = (i - 2) % 20
      if j < 14 then c = j == 0 and RE[3] or (pad == 0 or j == 13) and INK or RE[2] elseif j < 21 then c = j == 14 and RE[3] or j == 20 and INK or pad == 0 and RE[1] or RE[2] elseif j < 24 then c = S[4] else c = i % 30 < 4 and S[4] or (j % 5 == 0 or i % 30 == 4) and INK or S[2] end
      if n2(x + i, j, 9, o.seed + 8) > 0.72 and j < 20 then c = j % 2 == 0 and CO[4] or CO[3] end -- stuffing
      px(im, x + i, b + j, c)
    end end
  end end
  -- hand rail, straps and poles
  rect(im, 0, w0 - 9 + 4, len, 1, S[5])
  for k = 0, len // 64 - 1 do
    local x = k * 64
    if o.segs[k % #o.segs + 1] == "door" then for _, p in ipairs{3, 60} do rect(im, x + p, c0 + 3, 2, 125 - c0, S[6]); rect(im, x + p + 2, c0 + 3, 1, 125 - c0, INK) end
    elseif not o.nostraps then for i = 0, 3 do if rnd() > 0.3 then local u, l = x + 10 + i * 14, irnd(7, 10); rect(im, u, w0 - 4, 1, l, CO[4]); rect(im, u - 2, w0 - 4 + l, 5, 5, INK); rect(im, u - 1, w0 - 3 + l, 3, 3, S[6]); im:drawPixel(u, w0 - 2 + l, INK) end end end
  end
  return im, g
end

-- TRAIN: carriage 417, 512 wide. back = far wall, roof = drawn over the three roof solids, skirt = its side below the floor ---------------------------------------
if want("train") then
  local W, H = 512, 400
  local im, g = new(W, H), new(W, H)
  local segs = {"win", "win", "door", "win", "win", "door", "win", "win"}
  local a = interior(512, { seed = 3, ceil = 32, w0 = 50, w1 = 82, segs = segs })
  for v = 32, 127 do for i = 0, 7 do px(a, i, v, i == 0 and INK or i < 3 and S[5] or i == 7 and INK or S[3]); px(a, 511 - i, v, i == 0 and INK or i == 7 and INK or S[3]) end end
  for v = 0, 31 do for i = 0, 31 do if (32 - i) ^ 2 + (32 - v) ^ 2 > 32 * 32 then a:drawPixel(i, v, 0); a:drawPixel(511 - i, v, 0) end end end
  im:drawImage(a, Point(0, 0))
  rust(im, 0, 0, W, 128, 47, 0.68)
  L.seed(51)
  for k = 0, 7 do if segs[k + 1] == "win" then ivy(g, k * 64 + irnd(10, 50), 94, irnd(24, 60), 14, 2, irnd(12, 40)) end end
  moss(g, 0, W, 116, 7, 0.44, 2, 8); ivy(g, 20, 70, 26, 80, 2, 70); ivy(g, 486, 80, 40, 80, 2, 100)
  for _ = 1, 26 do strand(g, irnd(4, 508), 34, irnd(8, 34), 2) end
  suitcase(im, 212, 80, 26, 17, CO, 4); suitcase(im, 84, 84, 20, 13, TE, 3)
  -- roof (0,130): 48 high, walking edge at its y 8
  local y = 138
  local function roofed(x) return (x >= 32 and x < 128) or (x >= 192 and x < 320) or (x >= 384 and x < 480) end
  for x = 0, W - 1 do
    local solid, e = roofed(x), min(x, 511 - x)
    if solid or e < 32 then
      local drop = e < 32 and floor(32 - math.sqrt(max(0, 32 * 32 - (32 - e) ^ 2))) + 1 or 0
      for v = drop, 31 do
        local c = v == drop and SE[6] or v < drop + 3 and SE[4] or v < 12 and ((x % 32 == 0) and INK or x % 32 == 1 and S[6] or S[5]) or v == 12 and INK or v == 13 and S[6] or v < 28 and RE[v < 15 and 4 or v < 24 and 3 or 2] or v == 28 and INK or S[3]
        if v > 14 and v < 27 and v % 12 == 9 then c = CO[6] end
        if v == 31 then c = INK end
        local r = n2(x, v, 11, 53)
        if r > 0.6 and c ~= INK and v > 2 then c = RU[r > 0.7 and 3 or 2] end
        px(im, x, y + v, c)
      end
    end
  end
  for _, x in ipairs{32, 127, 192, 319, 384, 479} do rect(im, x, y + 1, 1, 31, INK) end
  for _, hx in ipairs{128, 320} do -- hatches: a grating to climb through, with the lid thrown back on the roof beside it
    for x = 0, 63 do for v = 0, 7 do local c = v == 0 and SE[6] or v == 1 and SE[4] or v == 7 and INK or (x % 6 < 2) and SE[3] or INK; if x < 2 or x > 61 then c = v == 0 and SE[6] or GL[1] end; px(im, hx + x, y + v, c) end end
    for _, lx in ipairs{22, 40} do rect(im, hx + lx, y + 8, 2, 24, S[5]); rect(im, hx + lx + 2, y + 8, 1, 24, INK) end; for v = 12, 30, 6 do rect(im, hx + 22, y + v, 20, 1, S[6]); rect(im, hx + 22, y + v + 1, 20, 1, INK) end
  end
  rect(im, 218, y + 14, 50, 14, INK); rect(im, 219, y + 15, 48, 12, RE[2]); text(im, "417", 228, y + 16, 2, SE[6]); text(im, "LINE 4", 402, y + 17, 1, SE[5]); rect(im, 432, y + 15, 34, 9, INK); text(im, "EAST", 440, y + 17, 1, GL[1])
  moss(g, 34, 92, y, 11, 0.42, 3, 22); moss(g, 194, 124, y, 13, 0.46, 3, 22); moss(g, 386, 92, y, 15, 0.4, 3, 22); moss(g, 4, 26, y + 18, 17, 0.4, 2, 12)
  for _, x in ipairs{50, 106, 214, 296, 400, 462} do grass(g, x, y, 7, 3, 6) end
  -- skirt (0,190): laid over the girder; sill on top, bogies below
  y = 190
  for x = 0, W - 1 do
    for v = 0, 12 do local c = v == 0 and SE[6] or v == 1 and SE[4] or v == 2 and INK or v == 3 and RE[4] or v < 8 and RE[3] or v < 11 and RE[2] or INK; if x < 1 or x == W - 1 then c = INK end; local r = n2(x, v * 1.4, 10, 57); if r > 0.56 and c ~= INK and v > 2 then c = RU[r > 0.68 and 3 or 2] end; px(im, x, y + v, c) end
  end
  for _, x in ipairs{70, 256, 442} do
    if x ~= 256 then
      bevel(im, x - 44, y + 13, 88, 8, S[3], S[5], INK); for _, w in ipairs{-28, 28} do wheel(im, x + w, y + 25, 13); bevel(im, x + w - 7, y + 17, 14, 9, S[3], S[6], INK) end
      for i = 0, 3 do rect(im, x - 8, y + 21 + i * 3, 17, 2, i % 2 == 0 and S[5] or S[3]) end
    else bevel(im, x - 60, y + 13, 52, 17, S[2], S[4], INK); bevel(im, x + 6, y + 13, 34, 14, S[3], S[4], INK); for i = 0, 4 do rect(im, x - 54 + i * 9, y + 17, 5, 9, INK) end end
  end
  rust(im, 0, y + 13, W, 26, 59, 0.58)
  moss(g, 0, W, y, 19, 0.55, 3, 20)
  save("train", {{"steel", im}, {"growth", g}}, W, 236, { ["l-train"] = {0, 0, 512, 128}, ["l-roof"] = {0, 131, 512, 58}, ["l-skirt"] = {0, 190, 512, 46} })
end

-- HANG: the same kind of carriage standing on its nose. Drawn lying, then turned: ceiling left, floor right. 128 x 1056 --------------------------------------------
if want("hang") then
  local LEN = 1056
  local a = interior(LEN, { seed = 7, ceil = 0, w0 = 26, w1 = 66, nostraps = true, segs = {"win", "win", "win", "door", "win", "win", "win", "win", "door"} })
  local im, g = new(128, LEN), new(128, LEN)
  for u = 0, LEN - 1 do for v = 0, 127 do
    local c = a:getPixel(u, v)
    if u < 46 + noise(v, 1, 9, 3) * 26 or u > LEN - 20 - noise(v, 2, 7, 4) * 34 then c = 0 end -- torn ends
    if app.pixelColor.rgbaA(c) > 0 then im:drawPixel(v, u, c) end
  end end
  rust(im, 0, 0, 128, LEN, 61, 0.63)
  L.seed(71)
  for y = 70, LEN - 60, 31 do -- straps now hang along the wall from the old hand rail
    if rnd() > 0.25 then local l = irnd(10, 16); rect(im, 21, y, 1, l, CO[5]); rect(im, 22, y, 1, l, INK); rect(im, 19, y + l, 6, 6, INK); rect(im, 20, y + l + 1, 4, 4, S[6]); rect(im, 21, y + l + 2, 2, 2, INK) end
  end
  for y = 40, LEN - 50 do local k = n2(3, y, 18, 73); if k > 0.5 then for i = 0, floor((k - 0.5) * 40) do px(g, i, y, M[i < 2 and 3 or 2]); end end; k = n2(9, y, 18, 75); if k > 0.52 then for i = 0, floor((k - 0.52) * 44) do px(g, 127 - i, y, M[i < 2 and 2 or 3]) end end end
  for _, p in ipairs{{20, 120, 40, 60}, {108, 330, 50, 70}, {24, 560, 44, 90}, {100, 700, 60, 60}, {30, 880, 60, 120}, {96, 980, 70, 90}} do ivy(g, p[1], p[2], p[3], p[4], 2); for _ = 1, 8 do strand(g, p[1] + irnd(-20, 20), p[2], irnd(20, 70), 2) end end
  save("hang", {{"carriage", im}, {"growth", g}}, 128, LEN)
end

-- WALLS: the roof and the floor of the hanging carriage, seen on edge. They fill their solids. ---------------------------------------------------------------------
if want("walls") then
  local W, H = 200, 962
  local im, g = new(W, H), new(W, H)
  L.seed(77)
  for y = 0, 959 do for x = 0, 31 do -- roof: ribbed, outside left
    local c = x == 0 and S[6] or x < 9 and (y % 32 == 0 and INK or y % 32 == 1 and S[6] or S[5]) or x == 9 and INK or x == 10 and RE[4] or x < 22 and RE[x < 17 and 3 or 2] or x == 22 and INK or x == 23 and S[6] or x < 30 and S[4] or x == 30 and S[2] or INK
    if x == 14 then c = CO[6] end
    px(im, x, y, c)
    -- floor: planks inside, frame and pipes outside
    c = x == 0 and SE[5] or x < 4 and ((y % 24 == 0) and INK or SE[3]) or x == 4 and INK or x < 9 and (y % 24 == 0 and INK or CO[3]) or x == 9 and INK or x < 20 and (x == 10 and S[5] or S[3]) or x == 20 and INK or x < 24 and (x == 21 and RU[4] or RU[2]) or x == 24 and INK or x < 31 and (x == 25 and S[5] or S[3]) or INK
    if x > 9 and x < 20 and y % 64 < 6 then c = y % 64 == 0 and S[6] or S[4] end
    if (x == 14 or x == 28) and y % 16 == 8 then c = S[6] end
    px(im, 40 + x, y, c)
  end end
  rust(im, 0, 0, 72, 960, 79, 0.56)
  for y = 0, 959 do for _, q in ipairs{{0, 1, 81, 30}, {31, -1, 83, 30}, {40, 1, 85, 28}, {71, -1, 87, 40}} do local k = n2(q[3], y, 16, q[3]); if k > 0.55 then local l = floor((k - 0.55) * q[4] * 0.45 + noise(q[3], y, 3, 90) * 4); for i = 0, l do px(g, q[1] + i * q[2], y, M[i == 0 and 4 or i < l and 3 or 2]) end end end end
  for x = 0, 31 do local r = floor(noise(x, 1, 6, 88) * 5); for v = 0, r do px(im, 40 + x, v, v == r and SE[5] or RU[3]) end; px(im, 40 + x, 0, SE[6]); px(im, x, 0, SE[6]); px(im, x, 1, SE[4]) end
  -- wheels sticking out to the right (80,0): 60 x 200
  bevel(im, 80, 20, 12, 150, S[3], S[5], INK); rect(im, 80, 20, 1, 150, S[5])
  for _, y in ipairs{48, 142} do bevel(im, 90, y - 8, 14, 16, S[4], S[6], INK); wheel(im, 108, y, 20) end
  for i = 0, 5 do rect(im, 90, 84 + i * 4, 18, 2, i % 2 == 0 and S[5] or S[3]) end
  rust(im, 80, 0, 60, 200, 89, 0.58)
  ivy(g, 96, 90, 26, 60, 2, 50); for _ = 1, 8 do strand(g, irnd(84, 120), irnd(60, 160), irnd(14, 36), 2) end
  save("walls", {{"steel", im}, {"growth", g}}, W, H, { ["l-wall-roof"] = {0, 0, 32, 960}, ["l-wall-floor1"] = {40, 0, 32, 384}, ["l-wall-floor2"] = {40, 440, 32, 512}, ["l-wheels"] = {80, 0, 56, 200} })
end

-- JUNCTION: the signal bridge (576 x 290) and the signal box (190 x 232) ------------------------------------------------------------------------------------------------
if want("junction") then
  local W, H = 576, 540
  local im, g = new(W, H), new(W, H)
  L.seed(91)
  -- Bridge. Its left edge is x 75, its top row -23, its feet row -14.
  local a = new(576, 290)
  for _, x in ipairs{68, 452} do lattice(a, x, 0, 26, 288, S[5], S[3], S[2], 26); bevel(a, x - 6, 270, 38, 18, S[3], S[5], INK) end
  hlattice(a, 40, 26, 480, 28, S[5], S[3], S[2], 28)
  for _, x in ipairs{197, 346} do lattice(a, x, 54, 10, 108, S[4], S[3], S[2], 18) end
  for i = 0, 40 do px(a, 94 + i, 95 - i, S[4]); px(a, 94 + i, 96 - i, S[2]); px(a, 451 - i, 95 - i, S[3]); px(a, 451 - i, 96 - i, S[2]) end
  local function head(x, lens) -- colour light with a hood
    rect(a, x + 8, 10, 4, 18, S[3]); bevel(a, x, 54, 20, 44, S[2], S[4], INK); rect(a, x, 54, 1, 44, S[4])
    for i = 0, 2 do disc(a, x + 10, 63 + i * 13, 5, function(d, dx, dy) return d > 4 and INK or (dx + dy < -2) and S[6] or lens[i + 1] end); rect(a, x + 4, 57 + i * 13, 12, 1, S[5]) end
  end
  head(128, {RE[2], S[3], TE[2]}); head(262, {RE[3], S[3], TE[4]}); head(396, {RE[2], S[3], INK})
  local function arm(x, up, c) rect(a, x, 0, 4, 28, S[3]); rect(a, x, 0, 1, 28, S[5]); for i = 0, 34 do rect(a, x + 4 + i, 4 + floor(i * up), 1, 7, i > 24 and i < 29 and SE[5] or i == 34 and INK or c); px(a, x + 4 + i, 4 + floor(i * up), RE[4]) end end
  arm(226, 0, RE[3]); arm(318, 0.55, RE[2])
  outline(a); rust(a, 0, 0, 576, 290, 93, 0.6, 0)
  im:drawImage(a, Point(0, 0))
  ivy(g, 80, 200, 34, 160, 1, 150); ivy(g, 462, 90, 40, 120, 1, 120); ivy(g, 300, 40, 180, 18, 1, 70)
  for _ = 1, 40 do local x = irnd(44, 516); strand(g, x, 52, irnd(8, 44), irnd(1, 2)) end
  -- Signal box (0,300)
  local s = new(200, 236)
  masonry(s, 20, 126, 160, 110, 1, 97)
  for y = 126, 235 do for i = 0, 9 do local v = y % 16; px(s, 20 + i, y, v == 15 and INK or i == 0 and S[5] or S[3]); px(s, 170 + i, y, v == 15 and INK or S[2]) end end
  rect(s, 128, 166, 34, 70, INK); bevel(s, 130, 168, 30, 68, TE[2], TE[4], TE[1]); for i = 0, 3 do rect(s, 130, 180 + i * 15, 30, 1, TE[1]) end; rect(s, 154, 204, 3, 4, SE[5]); rust(s, 130, 168, 30, 68, 99, 0.6)
  for _, x in ipairs{40, 84} do rect(s, x, 156, 30, 34, INK); rect(s, x + 2, 158, 26, 30, S[1]); for i = 0, 2 do rect(s, x + 1, 160 + i * 10, 28, 5, CO[3 - i % 2]); rect(s, x + 1, 160 + i * 10, 28, 1, CO[4]) end end -- boarded up
  bevel(s, 8, 118, 184, 9, S[4], S[6], INK)
  for y = 56, 117 do for x = 14, 185 do -- glazed upper floor, the sky shows through
    local u = (x - 14) % 34
    local c = (y < 60 or y > 98) and ((x % 9 == 0 or y == 99) and CO[1] or y == 100 and CO[4] or CO[3]) or (u < 4 and (u == 0 and CO[5] or CO[3])) or (y == 78 and CO[4]) or nil
    if y > 59 and y < 99 and u == 4 then c = INK end
    if not c and n2(x, y, 11, 101) > 0.55 then c = (x + y) % 21 < 5 and TE[5] or TE[3] end
    if x < 16 or x > 183 then c = INK end
    if c then px(s, x, y, c) end
  end end
  for i = 0, 6 do local x = 30 + i * 9; rect(s, x + floor(i % 3), 82, 2, 17, S[2]); rect(s, x + floor(i % 3), 80, 2, 3, ({RE[3], TE[4], SE[5]})[i % 3 + 1]) end -- levers seen through the glass
  for y = 0, 27 do local w = 74 + y * 0.95; for x = floor(100 - w), floor(100 + w) - 1 do local t = (x + (y // 5) * 5) % 11; px(s, x, 28 + y, y == 27 and INK or y % 5 == 0 and S[2] or t == 0 and S[2] or n2(x, y, 10, 103) > 0.62 and S[3] or S[4]) end; px(s, floor(100 - w), 28 + y, S[6]) end
  rect(s, 26, 28, 148, 2, S[6]); bevel(s, 134, 4, 16, 28, RU[2], RU[4], RU[1]); bevel(s, 131, 2, 22, 5, S[4], S[6], INK); rect(s, 99, 14, 3, 14, S[4]); disc(s, 100.5, 12, 4, function(d, dx, dy) return dy < 0 and S[6] or S[4] end)
  L.outline(s, INK)
  im:drawImage(s, Point(0, 300))
  ivy(g, 30, 420, 50, 150, 1, 210); ivy(g, 60, 336, 90, 26, 2, 110); ivy(g, 170, 500, 40, 70, 1, 80); for _ = 1, 22 do strand(g, irnd(10, 190), 356, irnd(8, 40), 2) end
  save("junction", {{"steel and brick", im}, {"growth", g}}, W, H, { ["l-bridge"] = {0, 0, 576, 289}, ["l-box"] = {0, 300, 200, 236} })
end

-- UNDER: trusses below the decks, the beams the trolleys run on, sagging rails, the workers' store and the brick passage --------------------------------------------------
if want("under") then
  local W, H = 712, 640
  local im, g = new(W, H), new(W, H)
  L.seed(105)
  local sl, y = {}, 0
  for _, w in ipairs{512, 704} do -- arched trusses
    for x = 0, w - 1 do
      local t = (x / (w - 1) - 0.5) * 2; local d = 16 + floor(t * t * 74)
      for v = 0, 3 do px(im, x, y + d + v, v == 0 and S[5] or v < 3 and S[3] or INK) end
      rect(im, x, y, 1, 3, S[2])
      if x % 32 < 3 then for v = 3, d do px(im, x, y + v, x % 32 == 0 and S[4] or x % 32 == 1 and S[3] or INK) end end
      if rnd() > 0.92 then strand(g, x, y + d + 4, irnd(8, 34), irnd(1, 2)) end
    end
    for x = 0, w - 33, 32 do local function d(q) local t = (q / (w - 1) - 0.5) * 2; return 16 + floor(t * t * 74) end
      local l = x < w / 2; line(im, x + 2, l and y + d(x) or y + 3, x + 32, l and y + 3 or y + d(x + 32), S[3]); line(im, x + 2, (l and y + d(x) or y + 3) + 1, x + 32, (l and y + 3 or y + d(x + 32)) + 1, S[1]) end
    rust(im, 0, y, w, 100, 107, 0.58, 0)
    sl["l-truss" .. w] = {0, y, w, 130}; y = y + 132
  end
  for _, w in ipairs{256, 608} do -- trolley beams
    beam(im, 0, y, w, 15, S, 3)
    for x = 24, w - 20, 64 do rect(im, x, y + 15, 3, 7, S[3]); px(im, x, y + 15, S[4]); rect(im, x - 4, y + 22, 11, 3, S[2]) end
    rust(im, 0, y, w, 16, 109, 0.56, 1)
    for x = 0, w - 1 do if noise(x, y, 16, 111) > 0.62 and rnd() > 0.7 then strand(g, x, y + 14, irnd(5, 30), 2) end end
    sl["l-beam" .. w] = {0, y, w, 48}; y = y + 50
  end
  for x = 0, 447 do local t = x / 447; local d = floor(sin(t * math.pi) * 34 + sin(t * 21) * 2) + 4 -- rails sagging between the decks
    for v, c in ipairs{S[5], S[3], INK} do px(im, x, y + d + v, c); px(im, x, y + d + v + 9 + floor(sin(t * 9) * 3), v == 1 and RU[3] or v == 2 and RU[1] or INK) end
    if x % 26 < 5 and noise(x // 26, 1, 1, 113) > 0.3 then rect(im, x, y + d + 3, 1, 9, x % 26 == 0 and CO[4] or CO[2]) end
    if rnd() > 0.95 then strand(g, x, y + d + 12, irnd(6, 26), 2) end
  end
  for _, q in ipairs{66, 124, 194, 252, 322, 380} do local d = floor(sin(q / 447 * math.pi) * 34) + 4; for v = 8, d do px(im, q + (v * 3 // d), y + v, v % 3 == 0 and S[6] or S[4]); px(im, q + 1 + (v * 3 // d), y + v, INK) end end
  sl["l-rails"] = {0, y, 448, 84}; y = y + 86
  -- store (0,y) 224 x 64
  masonry(im, 0, y, 224, 64, 1, 115)
  for x = 0, 223 do local d = floor(noise(x, 1, 12, 116) * 6); for v = 0, d + 4 do px(im, x, y + v, INK) end end
  for i, sx in ipairs{60, 132} do bevel(im, sx, y + 20, 58, 3, CO[3], CO[5], INK); bevel(im, sx, y + 40, 58, 3, CO[3], CO[5], INK); for _, p in ipairs{2, 53} do rect(im, sx + p, y + 12, 3, 52, CO[2]); rect(im, sx + p, y + 12, 1, 52, CO[4]) end end
  for i, t in ipairs{{66, 9, 11, TE}, {77, 7, 8, RE}, {86, 10, 9, CO}, {100, 8, 12, SE}, {140, 12, 8, RE}, {156, 7, 11, SE}, {166, 14, 7, TE}} do bevel(im, t[1], y + 20 - t[3], t[2], t[3], t[4][3], t[4][4], INK); rect(im, t[1] + 1, y + 20 - t[3] // 2, t[2] - 2, 2, S[6]) end
  for i, t in ipairs{{65, 14, 9, CO}, {82, 9, 12, TE}, {95, 16, 8, SE}, {138, 10, 12, CO}, {152, 10, 10, CO}, {168, 14, 9, SE}} do bevel(im, t[1], y + 40 - t[3], t[2], t[3], t[4][3], t[4][4], INK) end
  for i, t in ipairs{{12, 26, SE[5]}, {20, 30, CO[5]}, {28, 24, SE[4]}, {36, 32, RU[4]}} do rect(im, t[1], y + 14, 2, t[2], t[3]); rect(im, t[1] - 2, y + 14 + t[2], 6, 5, SE[3]); px(im, t[1], y + 12, S[6]) end; rect(im, 8, y + 12, 38, 1, S[5])
  rect(im, 196, y + 12, 1, 30, S[5]); bevel(im, 200, y + 14, 14, 20, GL[1], CO[6], CO[3]); rect(im, 203, y + 18, 8, 1, S[2]); rect(im, 203, y + 21, 6, 1, S[2]); rect(im, 203, y + 24, 8, 1, S[2]) -- the roster
  sl["l-store"] = {0, y, 224, 64}; local py = y
  -- passage (232,y) 384 x 128: brick back wall with an arch to the next place, roots coming in
  masonry(im, 232, y, 384, 128, 1, 119)
  for x = 0, 191 do local d = floor((noise(x, 1, 24, 121) * 0.6 + noise(x, 1, 6, 122) * 0.4) * 34) + (x > 176 and 10 or 26); for v = 0, d do im:drawPixel(232 + x, y + v, 0) end; for v = 1, 3 do px(im, 232 + x, y + d + v, v == 1 and S[5] or v == 2 and S[3] or INK) end end -- the wall ends in the open under the carriage
  for x = 0, 383 do for v = 0, 127 do local dx = x - 322; local rr = dx * dx + (v - 58) ^ 2; if abs(dx) < 40 and (v > 58 or rr < 1600) then
    local e = abs(dx) > 33 or (v < 58 and rr > 33 * 33)
    local n = n2(x, v, 16, 123) -- beyond the arch: green light, leaves behind glass
    px(im, 232 + x, y + v, e and ((v > 58 and v // 10 % 2 or floor(math.atan(v - 58, dx) * 5) % 2) == 0 and S[4] or S[3]) or (abs(dx) == 32 or v < 58 and rr > 31 * 31) and INK or (x % 16 == 2 or v % 24 == 0) and TE[2] or n > 0.6 and M[3] or n > 0.45 and M[2] or n < 0.3 and TE[3] or TE[2]) end end end
  for i = 0, 9 do local xx, w0 = 232 + 194 + i * 9 + irnd(-3, 3), 2 + i % 3; local len, dir = irnd(44, 116), (rnd() - 0.5) * 0.25 -- roots, thick at the ceiling
    for v = 0, len do if v % 13 == 0 then dir = (rnd() - 0.5) * 0.5 end; xx = xx + dir; local w = max(1, floor(w0 * (1 - v / len) + 0.9)); rect(im, xx - 1, y + v, 1, 1, INK); rect(im, xx, y + v, w, 1, CO[3]); px(im, xx, y + v, CO[5]); px(im, xx + w, y + v, INK)
      if v > 14 and v % 23 == 9 then local q = i % 2 == 0 and 1 or -1; for k = 0, 11 do px(im, xx + q * k * 0.6, y + v + k, CO[4]) end end end end
  ivy(g, 400, y + 60, 40, 30, 2, 60); ivy(g, 604, y + 108, 30, 40, 2, 80); ivy(g, 500, y + 116, 60, 20, 2, 60); ivy(g, 270, y + 112, 50, 26, 2, 60)
  for _ = 1, 26 do strand(g, irnd(400, 612), y, irnd(16, 70), 2) end
  sl["l-passage"] = {232, y, 384, 128}
  save("under", {{"steel and brick", im}, {"growth", g}}, W, y + 130, sl)
end

-- PROPS ------------------------------------------------------------------------------------------------------------------------------------------------------------
if want("props") then
  local W, H = 640, 900
  local s = { img = new(W, H), g = new(W, H), slices = {}, x = 1, y = 1, row = 0 }
  local function add(id, w, h, draw, grow)
    if s.x + w + 1 > W then s.x = 1; s.y = s.y + s.row + 1; s.row = 0 end
    assert(s.y + h <= H, "sheet is full at " .. id)
    local a, b = new(w, h), new(w, h)
    draw(a); L.outline(a, INK); if grow then grow(b) end
    s.img:drawImage(a, Point(s.x, s.y)); s.g:drawImage(b, Point(s.x, s.y))
    s.slices[id] = {s.x, s.y, w, h}; s.x = s.x + w + 1; s.row = max(s.row, h)
  end
  L.seed(131)
  -- tall ones first
  add("l-mast", 104, 336, function(im) -- overhead line mast, arm to the right
    rect(im, 12, 6, 10, 329, S[3]); rect(im, 12, 6, 2, 329, S[5]); rect(im, 20, 6, 2, 329, S[2]); for y = 12, 320, 14 do line(im, 14, y, 19, y + 7, S[2]); line(im, 19, y + 7, 14, y + 14, S[4]) end
    bevel(im, 5, 312, 24, 23, S[3], S[5], S[2]); for _, p in ipairs{{8,316},{24,316},{8,328},{24,328}} do px(im, p[1], p[2], S[6]) end
    strut(im, 22, 26, 98, 26, 4, S[5], S[3], S[2]); strut(im, 22, 70, 84, 30, 3, S[4], S[3], S[2]); rect(im, 14, 1, 6, 5, S[5])
    for i = 0, 3 do bevel(im, 90 - i % 2, 31 + i * 5, 8 + (i % 2) * 2, 4, CO[5], CO[6], CO[3]) end; rect(im, 93, 51, 3, 4, S[4])
    bevel(im, 4, 200, 22, 26, GL[1], CO[6], CO[3]); L.poly(im, {{16, 203}, {10, 214}, {15, 214}, {12, 223}, {21, 210}, {15, 210}, {19, 203}}, function() return INK end) -- high voltage
    rust(im, 0, 0, 104, 336, 133, 0.58)
  end, function(g) ivy(g, 18, 270, 26, 100, 2, 90); for _ = 1, 6 do strand(g, irnd(28, 90), 30, irnd(8, 30), 2) end end)
  add("l-perch", 100, 353, function(im) -- signal platform on a post, walking edge at its top
    bevel(im, 2, 0, 96, 3, SE[5], SE[6], SE[3]); bevel(im, 2, 3, 96, 7, S[4], S[5], S[2]); for x = 6, 94, 8 do px(im, x, 6, S[6]) end
    lattice(im, 37, 10, 26, 342, S[5], S[4], S[2], 26); strut(im, 6, 11, 38, 44, 3, S[5], S[3], S[2]); strut(im, 92, 11, 60, 44, 3, S[4], S[3], S[2])
    for y = 14, 350, 9 do rect(im, 66, y, 9, 1, S[5]) end; rect(im, 66, 10, 1, 342, S[4]); rect(im, 75, 10, 1, 342, S[3])
    rust(im, 0, 1, 100, 350, 135, 0.56)
  end, function(g) ivy(g, 48, 290, 40, 120, 2, 150); moss(g, 3, 94, 1, 21, 0.5, 3, 20) end)
  add("l-stump", 68, 226, function(im) -- a post that lost its deck, walking edge at its top
    bevel(im, 2, 0, 64, 3, SE[5], SE[6], SE[3]); bevel(im, 2, 3, 64, 9, S[4], S[5], S[2]); for x = 6, 62, 8 do px(im, x, 7, S[6]) end
    for y = 12, 225 do for i = 0, 23 do local u = i; px(im, 22 + i, y, (y % 40 == 12 and INK) or (y % 40 == 13 and S[6]) or u < 3 and S[5] or u < 8 and S[4] or u == 8 and INK or u < 16 and S[3] or u == 16 and INK or S[2]) end end
    for i = 0, 15 do rect(im, 6 + i, 12 + i, 16 - i, 1, i == 0 and INK or S[3]); rect(im, 46, 12 + i, 16 - i, 1, S[2]) end
    rust(im, 0, 1, 68, 226, 137, 0.54)
    for i = 0, 4 do for q = 0, 14 do px(im, 60 + q // 3, 10 - q + i, 0) end end
  end, function(g) moss(g, 3, 62, 1, 23, 0.46, 3, 26); ivy(g, 34, 150, 36, 110, 2, 130) end)
  add("l-semaphore", 66, 236, function(im)
    rect(im, 26, 6, 6, 229, S[4]); rect(im, 26, 6, 2, 229, S[6]); rect(im, 31, 6, 1, 229, S[2]); rect(im, 27, 1, 4, 5, RE[3])
    for i = 0, 32 do rect(im, 32 + i, 16 + i // 3, 1, 10, i > 22 and i < 27 and SE[6] or RE[i % 9 == 0 and 2 or 3]); px(im, 32 + i, 16 + i // 3, RE[4]) end
    bevel(im, 20, 14, 11, 20, S[2], S[4], INK); disc(im, 25, 20, 4, function() return RE[2] end); disc(im, 25, 29, 4, function(d, dx, dy) return dx + dy < 0 and TE[5] or TE[3] end)
    for y = 50, 230, 9 do rect(im, 12, y, 9, 1, S[4]) end; rect(im, 12, 46, 1, 189, S[4]); rect(im, 21, 46, 1, 189, S[3]); bevel(im, 18, 222, 22, 13, S[3], S[5], S[2]); rust(im, 0, 34, 66, 202, 139, 0.6)
  end, function(g) ivy(g, 28, 200, 24, 80, 2, 60) end)
  -- platform furniture
  add("l-bench", 92, 40, function(im)
    for i = 0, 2 do bevel(im, 3, 3 + i * 6, 86, 5, CO[3], CO[5], CO[2]) end; bevel(im, 1, 22, 90, 4, CO[4], CO[6], CO[2])
    for _, x in ipairs{8, 44, 80} do rect(im, x, 1, 3, 25, S[3]); px(im, x, 2, S[5]); rect(im, x - 2, 26, 3, 13, S[3]); rect(im, x + 4, 26, 3, 13, S[3]); rect(im, x - 2, 26, 1, 13, S[5]) end
    for x = 54, 74 do for y = 3, 7 do im:drawPixel(x, y, 0) end end
  end, function(g) grass(g, 16, 39, 10, 3); grass(g, 70, 39, 14, 3) end)
  add("l-board", 78, 100, function(im) -- departures: the flaps stopped in the middle of a change
    for _, x in ipairs{10, 64} do rect(im, x, 60, 4, 39, S[3]); rect(im, x, 60, 1, 39, S[5]) end
    bevel(im, 1, 1, 76, 62, S[3], S[6], S[2]); rect(im, 5, 5, 68, 9, TE[2]); text(im, "TRAINS", 25, 7, 1, SE[5])
    for r = 0, 5 do for c = 0, 10 do local id = noise(c, r, 1, 141); if id > 0.16 then rect(im, 6 + c * 6, 17 + r * 7, 5, 5, id > 0.86 and S[5] or INK); if id < 0.86 then local ch = ({"N","O","T","R","A","I","N","4"})[1 + floor(id * 7.9)]; if id > 0.3 then text(im, ch, 7 + c * 6, 17 + r * 7, 1, c > 7 and GL[1] or SE[4]) end end end end end
    rust(im, 0, 0, 78, 64, 143, 0.68)
  end, function(g) ivy(g, 66, 8, 28, 20, 3, 30); for _ = 1, 6 do strand(g, irnd(50, 76), 10, irnd(14, 40), 3) end end)
  add("l-ticket", 42, 70, function(im)
    bevel(im, 3, 2, 36, 67, TE[3], TE[5], TE[1]); rect(im, 3, 2, 2, 67, TE[4]); bevel(im, 7, 7, 28, 7, RE[3], RE[4], RE[2]); rect(im, 8, 18, 18, 14, INK); rect(im, 9, 19, 16, 12, TE[1]); line(im, 11, 29, 21, 20, TE[4]); line(im, 14, 21, 18, 29, SE[4]); line(im, 18, 24, 23, 27, SE[4])
    for i = 0, 5 do rect(im, 28 + i % 2 * 4, 19 + i // 2 * 4, 3, 3, S[6]) end; rect(im, 8, 36, 12, 3, INK); bevel(im, 7, 48, 28, 14, TE[2], TE[4], INK); rect(im, 10, 52, 22, 7, INK); for i = 0, 4 do rect(im, 11 + i * 4, 57 - i % 2, 3, 3, CO[6]) end
    line(im, 28, 36, 34, 44, SE[5]); rust(im, 3, 2, 36, 67, 145, 0.6)
  end)
  add("l-lockers", 116, 78, function(im)
    rect(im, 1, 1, 114, 76, S[2])
    for c = 0, 4 do for r = 0, 1 do local x, y = 3 + c * 22, 4 + r * 36
      if c == 2 and r == 0 then rect(im, x, y, 21, 34, INK); suitcase(im, x + 2, y + 20, 17, 13, CO, 4); rect(im, x + 4, y + 3, 9, 12, RE[2]); rect(im, x + 4, y + 3, 9, 1, RE[4]) -- one was forced open
      elseif c == 4 and r == 1 then rect(im, x, y, 21, 34, INK); L.poly(im, {{x + 1, y + 6}, {x + 14, y + 2}, {x + 17, y + 33}, {x + 3, y + 33}}, function(u, v) return v < y + 8 and TE[4] or TE[3] end)
      else bevel(im, x, y, 21, 34, TE[c == 1 and 2 or 3], TE[4], INK); rect(im, x, y, 1, 34, TE[4]); rect(im, x + 20, y, 1, 34, INK); for i = 0, 2 do rect(im, x + 5, y + 5 + i * 3, 11, 1, TE[1]) end; rect(im, x + 16, y + 17, 2, 4, SE[5]) end end end
    rust(im, 1, 1, 114, 76, 147, 0.62); rect(im, 1, 1, 114, 2, S[6])
  end, function(g) ivy(g, 20, 6, 40, 14, 3, 36); for _ = 1, 7 do strand(g, irnd(3, 44), 6, irnd(10, 44), 3) end end)
  add("l-planter", 60, 46, function(im) bevel(im, 2, 24, 56, 21, S[4], S[6], S[2]); rect(im, 2, 24, 56, 4, S[5]); for x = 14, 50, 14 do rect(im, x, 29, 1, 15, S[2]) end end,
    function(g) ivy(g, 30, 18, 50, 22, 3, 80); grass(g, 14, 24, 16, 3); grass(g, 42, 24, 20, 3); for i = 0, 5 do rect(g, 8 + i * 9, 8 + i % 3 * 5, 3, 3, i % 2 == 0 and SE[6] or RE[4]) end end)
  -- in the train
  add("l-cases", 70, 66, function(im) -- luggage piled against the end of the carriage, walking edge at its top
    suitcase(im, 4, 40, 38, 25, CO, 3); suitcase(im, 42, 44, 25, 21, TE, 3); suitcase(im, 8, 20, 26, 20, RE, 2); suitcase(im, 34, 18, 30, 26, CO, 4)
    bevel(im, 2, 0, 65, 3, CO[6], SE[6], CO[4]); rect(im, 3, 3, 63, 16, CO[3]); for x = 3, 65, 13 do rect(im, x, 3, 3, 16, CO[2]); px(im, x + 1, 6, SE[5]); px(im, x + 1, 15, SE[5]) end; rect(im, 3, 18, 63, 1, INK); bevel(im, 29, 8, 10, 6, SE[3], SE[5], INK)
  end, function(g) moss(g, 3, 40, 1, 25, 0.5, 3, 10) end)
  add("l-shelf", 68, 66, function(im) -- luggage shelf by the doors, walking edge at its top
    for _, x in ipairs{4, 60} do rect(im, x, 3, 4, 62, SE[3]); rect(im, x, 3, 1, 62, SE[5]) end
    suitcase(im, 9, 46, 30, 19, RE, 2); suitcase(im, 40, 50, 19, 15, CO, 4); bevel(im, 4, 34, 60, 3, SE[3], SE[5], SE[1]); suitcase(im, 14, 17, 36, 17, TE, 3)
    bevel(im, 2, 0, 64, 3, SE[5], SE[6], SE[3]); rect(im, 2, 3, 64, 4, SE[2]); for x = 5, 62, 6 do rect(im, x, 3, 2, 4, SE[4]) end
  end)
  add("l-wires", 450, 60, function(im) -- the live line above the carriage, torn where it spits
    for x = 1, 448 do local t = x / 449; local y = 5 + floor(sin(t * math.pi) * 5); px(im, x, y, S[4]); local y2 = 26 + floor(sin(t * math.pi) * 3); px(im, x, y2, SE[4]); px(im, x, y2 + 1, S[2]); if x % 44 == 20 then rect(im, x, y, 1, y2 - y, S[3]) end end
    for _, x in ipairs{49, 241} do for i = 0, 4 do bevel(im, x - 5 + i % 2, 26 + i * 4, 11 - i % 2 * 2, 3, CO[5], CO[6], CO[3]) end; rect(im, x - 1, 44, 3, 15, S[4]); rect(im, x - 1, 44, 1, 15, S[6]); for q = 0, 20 do px(im, x + 7 + q // 3, 30 + q + sin(q / 3), S[3]) end end
  end)
  -- things that move or fall
  local function trolley(n) return function(im)
    local w = n * 32
    bevel(im, 1, 0, w - 2, 3, SE[5], SE[6], SE[3]); for i = 0, n * 4 - 1 do rect(im, 2 + i * 8, 3, 7, 6, i % 3 == 0 and CO[4] or CO[3]); rect(im, 2 + i * 8, 3, 7, 1, CO[5]); rect(im, 9 + i * 8, 3, 1, 6, INK) end
    bevel(im, 3, 9, w - 6, 6, RE[2], RE[4], RE[1]); rect(im, 3, 15, w - 6, 1, INK); for x = 8, w - 8, 12 do px(im, x, 12, SE[5]) end
    for _, x in ipairs{18, w - 18} do bevel(im, x - 8, 13, 16, 6, S[4], S[6], INK); wheel(im, x, 21, 7) end
    rust(im, 3, 9, w - 6, 8, 149 + n, 0.6)
    rect(im, w // 2 - 6, 15, 12, 8, S[3]); disc(im, w // 2, 19, 4, function(d) return d > 2.4 and SE[4] or INK end)
  end end
  add("l-trolley3", 96, 30, trolley(3)); add("l-trolley4", 128, 30, trolley(4))
  add("l-ties", 68, 40, function(im) -- a piece of track that will not hold, walking edge at its top
    for x = 2, 65 do local gone = x > 27 and x < 32; if not gone then px(im, x, 0, SE[5]); px(im, x, 1, SE[3]); px(im, x, 2, RU[3]) end end
    for i, t in ipairs{{4, 0, 12}, {20, 2, 13}, {36, 1, 12}, {51, 4, 13}} do for u = 0, t[3] - 1 do local l = 6 + floor(noise(u + i * 20, 1, 4, 151) * 6); for v = 0, l do px(im, t[1] + u, 3 + t[2] + v, v == 0 and CO[6] or v == l and INK or (u + v * 2) % 7 == 0 and INK or v > 5 and CO[2] or CO[4]) end end end
    for _, q in ipairs{{10, 16}, {30, 22}, {44, 14}, {58, 20}} do for v = 0, q[2] do px(im, q[1] + floor(v * v * 0.02), 12 + v, RU[v % 3 == 0 and 4 or 3]) end end
    line(im, 26, 1, 30, 9, INK); line(im, 27, 1, 31, 9, RU[4])
  end)
  -- sideways furniture in the hanging carriage; every top edge is a floor
  local function seat(flat) return function(im)
    bevel(im, 1, 0, 64, 3, RE[4], SE[6], RE[3]); for x = 1, 64 do for y = 2, 13 do local pad = (x - 1) % 21; px(im, x, y, pad == 0 and INK or y == 2 and RE[4] or y > 11 and RE[1] or n2(x, y, 7, 153) > 0.64 and CO[4] or pad < 3 and RE[3] or RE[2]) end end
    rect(im, 1, 13, 64, 1, INK)
    for y = 14, 32 do for x = 40, 64 do local c = x < 43 and S[5] or y > 29 and INK or (y < 28 and (x - 43) % 8 ~= 0) and RE[y < 17 and 3 or 2] or INK; if flat and y > 24 then c = nil end; if c then px(im, x, y, c) end end end
  end end
  add("l-seat", 66, 34, seat(false), function(g) moss(g, 3, 40, 1, 27, 0.5, 3, 16) end)
  add("l-rack", 66, 40, function(im) -- a luggage rack that used to be overhead
    bevel(im, 1, 0, 64, 3, SE[5], SE[6], SE[3]); for x = 1, 64 do px(im, x, 3, INK); if x % 7 < 2 then rect(im, x, 4, 1, 7, x % 7 == 0 and SE[4] or SE[2]) end end; bevel(im, 1, 10, 64, 3, SE[3], SE[4], SE[1])
    strut(im, 2, 36, 40, 12, 3, SE[4], SE[3], SE[2]); suitcase(im, 10, 13, 22, 14, CO, 3); rect(im, 14, 27, 1, 9, CO[5]); rect(im, 26, 27, 1, 7, CO[5])
  end, function(g) for _ = 1, 9 do strand(g, irnd(4, 62), 11, irnd(6, 26), 2) end end)
  add("l-partition", 130, 26, function(im) -- a bulkhead lying flat, its door hanging open
    bevel(im, 1, 0, 128, 3, SE[5], SE[6], SE[3]); for x = 1, 128 do for y = 3, 10 do px(im, x, y, y == 10 and INK or (x > 44 and x < 86) and (x == 45 or x == 85) and INK or (x > 45 and x < 85) and ((x + y) % 15 < 4 and TE[4] or TE[2]) or TE[y == 3 and 4 or 3]) end end
    rust(im, 1, 3, 128, 7, 155, 0.58); for _, x in ipairs{8, 118} do rect(im, x, 11, 4, 14, S[4]); rect(im, x, 11, 1, 14, S[6]) end; bevel(im, 60, 11, 10, 3, SE[4], SE[6], SE[2])
  end, function(g) moss(g, 4, 122, 1, 29, 0.5, 3, 22) end)
  -- junction
  add("l-levers", 96, 58, function(im)
    bevel(im, 2, 42, 92, 15, S[3], S[5], S[2]); for x = 6, 90, 8 do rect(im, x, 47, 3, 6, INK) end
    for i = 0, 7 do local x, lean = 8 + i * 11, (i == 2 or i == 5) and 9 or -2; strut(im, x + lean, 6, x, 42, 3, SE[5], SE[4], SE[2]); rect(im, x + lean, 3, 3, 9, ({RE[3], SE[5], TE[4], SE[5]})[i % 4 + 1]); rect(im, x + lean - 1, 13, 5, 2, S[5]) end
    rust(im, 2, 42, 92, 15, 157, 0.58)
  end)
  add("l-buffer", 78, 60, function(im)
    strut(im, 10, 58, 42, 10, 5, S[6], S[4], S[2]); strut(im, 66, 58, 46, 10, 5, S[4], S[3], S[2]); bevel(im, 4, 52, 72, 6, S[3], S[5], S[2]); bevel(im, 24, 12, 34, 14, RE[3], RE[4], RE[2]); for i = 0, 2 do for y = 0, 12 do rect(im, 26 + i * 11 + y // 3, 13 + y, 4, 1, SE[5]) end end
    rect(im, 10, 16, 14, 5, SE[3]); rect(im, 10, 16, 14, 1, SE[5]); bevel(im, 5, 9, 6, 19, SE[4], SE[6], SE[2]); rust(im, 0, 0, 78, 60, 159, 0.6)
  end, function(g) grass(g, 24, 59, 16, 3); grass(g, 54, 59, 10, 3) end)
  add("l-cabinet", 44, 56, function(im)
    bevel(im, 2, 2, 40, 53, S[4], S[6], S[2]); rect(im, 4, 6, 17, 45, INK); for i = 0, 4 do rect(im, 6, 9 + i * 8, 13, 4, i % 2 == 0 and CO[3] or S[3]); rect(im, 7 + i * 2, 12 + i * 8, 1, 7, ({RE[3], TE[4], GL[1], RE[3], TE[4]})[i + 1]) end
    bevel(im, 23, 6, 17, 45, S[3], S[5], S[2]); rect(im, 25, 26, 2, 5, SE[5]); rust(im, 2, 2, 40, 53, 161, 0.62)
  end, function(g) grass(g, 34, 55, 12, 3) end)
  add("l-point", 46, 26, function(im) bevel(im, 2, 18, 42, 7, S[3], S[5], S[2]); strut(im, 34, 3, 20, 18, 3, SE[5], SE[4], SE[2]); disc(im, 35, 5, 4, function(d, dx, dy) return dy < 0 and RE[4] or RE[2] end); bevel(im, 8, 12, 12, 7, S[4], S[6], S[2]) end)
  add("l-bent", 84, 120, function(im) -- rails that follow the carriage over the edge
    for q = 0, 1 do for i = 0, 170 do local x, y; if i < 24 then x, y = i, 0 elseif i < 100 then local a = (i - 24) / 76 * 1.45; x, y = 24 + sin(a) * 44, 44 - math.cos(a) * 44 else x, y = 68 + (i - 100) * 0.12, 39 + (i - 100) end
      px(im, x + 2 - q * 9, y + 2 + q * 8, SE[5 - q]); px(im, x + 1 - q * 9, y + 3 + q * 8, S[3]); px(im, x - q * 9, y + 4 + q * 8, RU[3]); if i % 15 < 4 and q == 1 then for k = 0, 9 do px(im, x - 8 + k * 0.9, y + 11 - k * 0.8, CO[4 - k % 2]) end end end end
  end)
  add("l-hammock", 100, 60, function(im)
    rect(im, 4, 2, 3, 57, CO[3]); rect(im, 4, 2, 1, 57, CO[5]); rect(im, 92, 2, 3, 57, CO[3])
    for x = 7, 91 do local t = (x - 7) / 84; local y = 8 + sin(t * math.pi) * 24; if t < 0.16 or t > 0.84 then px(im, x, y, CO[5]) else local h = sin((t - 0.16) / 0.68 * math.pi) * 11 + 2; for v = 0, h do px(im, x, y - 4 + v, v < 1 and CO[6] or v < h * 0.5 and TE[3] or x % 9 < 2 and TE[4] or TE[2]) end end end
    bevel(im, 40, 48, 16, 11, S[4], S[6], S[2]); rect(im, 44, 40, 8, 8, S[2]); rect(im, 46, 42, 4, 5, GL[1])
  end)
  save("props", {{"props", s.img}, {"growth", s.g}}, W, H, s.slices)
  print("props reach", s.y + s.row)
end
