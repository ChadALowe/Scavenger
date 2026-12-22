-- Draws the glasshouse: boiler cellar, lily pond, palm house and steam shaft.
-- pieces: glass-tiles glass-sky glass-city glass-wall glass-bank glass-jungle glass-vault glass-cellar glass-shaft glass-roof glass-fig glass-stair glass-props glass-mist glass-rays
-- NOTE: running this again overwrites hand edits made in those files.
local ROOT, ONLY = app.params.root, app.params.only or ""
local L = dofile(ROOT .. "/art/scripts/lib.lua")
local R, INK = L.ramp, L.INK
local S, M, RU, T, CO, RE, SE, GL, D = R.stone, R.moss, R.rust, R.teal, R.coat, R.red, R.steel, R.glow, R.dusk
local sin, cos, pi, abs, floor, max, min, sqrt = math.sin, math.cos, math.pi, math.abs, math.floor, math.max, math.min, math.sqrt
local function new(w, h) return Image(w, h, ColorMode.RGB) end
local function want(n) return ONLY == "" or ONLY == "glass-" .. n end
local function save(name, layers, w, h, slices) L.save(ROOT, "glass-" .. name, layers, w, h, slices) end
local function rad(a) return a * pi / 180 end
local function st(i) return S[L.clamp(i, 1, 7)] end
local function alpha(c, a) return app.pixelColor.rgba(app.pixelColor.rgbaR(c), app.pixelColor.rgbaG(c), app.pixelColor.rgbaB(c), a) end
local function bevel(im, x, y, w, h, c, hi, lo) L.rect(im, x, y, w, h, c); L.rect(im, x, y, w, 1, hi); L.rect(im, x, y + h - 1, w, 1, lo) end
local function disc(im, cx, cy, r, fn) for y = -math.ceil(r), math.ceil(r) do for x = -math.ceil(r), math.ceil(r) do local d = sqrt(x*x + y*y); if d < r then local c = type(fn) == "function" and fn(x, y, d) or type(fn) ~= "function" and fn; if c then L.px(im, cx + x, cy + y, c) end end end end end
-- Swap colours of everything already drawn, to push it into haze or shadow.
local function remap(img, map) for y = 0, img.height - 1 do for x = 0, img.width - 1 do local c = map[img:getPixel(x, y)]; if c then img:drawPixel(x, y, c) end end end end

-- LEAVES. Every plant takes four colours, dark to light: { shade, low side, high side, rib and rim } -----------------
local NEAR, MID, FAR, BACK = {M[1],M[3],M[4],M[5]}, {M[1],M[2],M[3],M[4]}, {M[2],M[3],M[4],M[5]}, {S[5],S[5],S[6],S[7]}
local LIT = {M[2],M[4],M[5],M[6]}

-- One blade along a drooping rib. ang: 0 right, 90 up. o: droop, split (0..1), salt, shape
local function blade(img, x, y, ang, len, wid, c, o)
  o = o or {}
  local a0, dir = rad(ang), cos(rad(ang)) >= 0 and 1 or -1
  local steps = floor(len * 2)
  for i = 0, steps do
    local t = i / steps
    local a = a0 - dir * (o.droop or 0.6) * t * t
    x, y = x + cos(a) * 0.5, y - sin(a) * 0.5
    local w = wid * sin(pi * L.clamp(t ^ (o.shape or 0.7), 0, 1))
    local nx, ny = sin(a), cos(a)
    for k = -floor(w * 2), floor(w * 2) do
      local v = k / 2
      local up = ny * v < 0
      local vein = (i / 2 - abs(v) * 0.9) % 7
      local cut = o.split and abs(v) > w * 0.3 and L.noise(i / 2 - abs(v) * 0.9, up and 3 or 9, 5, (o.salt or 1)) < o.split and vein < 2.6
      if not cut then
        local col = abs(v) < 0.6 and c[4] or up and c[3] or c[2]
        if abs(v) > 0.6 and w > 4 and vein < 1 then col = up and c[2] or c[1] end
        if up and v ~= 0 and abs(v) > w - 1 and w > 2 then col = c[4] end
        L.px(img, L.round(x + nx * v), L.round(y + ny * v), col)
      end
    end
  end
end
-- A palm frond: a rib with leaflets that hang.
local function frond(img, x, y, ang, len, droop, leaf, c)
  local a0, dir = rad(ang), cos(rad(ang)) >= 0 and 1 or -1
  local pts = {}
  for i = 0, floor(len) do
    local t = i / len
    local a = a0 - dir * droop * t * t
    x, y = x + cos(a), y - sin(a)
    pts[#pts+1] = {x, y, a, t}
  end
  for pass = 1, 2 do for i = 3, #pts, 4 do
    local p = pts[i]
    local l = leaf * sin(pi * (p[4] * 0.8 + 0.16)) * (0.85 + 0.3 * L.noise(i, pass, 3, floor(len)))
    local side = pass == 1 and -1 or 1
    local b = p[3] + side * dir * rad(48)
    for s = 0, floor(l) do
      local q = s / l
      local col = pass == 1 and (q > 0.6 and c[2] or c[1]) or (q > 0.7 and c[4] or q < 0.25 and c[2] or c[3])
      local lx, ly = L.round(p[1] + cos(b) * s), L.round(p[2] - sin(b) * s + s * s * 0.028)
      L.px(img, lx, ly, col); if q < 0.85 then L.px(img, lx + 1, ly, col); L.px(img, lx, ly + 1, pass == 1 and c[1] or c[2]) end
    end
  end end
  for _, p in ipairs(pts) do L.px(img, p[1], p[2], c[4]); L.px(img, p[1], p[2] + 1, c[2]) end
end
-- Fan palm: stiff rays.
local function fan(img, x, y, r, c, from, to)
  for a = from or -10, to or 190, 7 do
    local l = r * (0.86 + 0.18 * L.rnd())
    for s = 2, floor(l) do
      local q = s / l
      local px, py = x + cos(rad(a)) * s, y - sin(rad(a)) * s + (q > 0.6 and (q - 0.6) ^ 2 * r * 0.9 or 0)
      local col = q > 0.86 and c[4] or (a // 7) % 2 == 0 and c[3] or c[2]
      L.px(img, px, py, col); if q < 0.75 then L.px(img, px, py + 1, c[(a // 7) % 2 == 0 and 2 or 1]) end
    end
  end
end
-- Swiss-cheese leaf hanging from its stalk, tip pointing along rot (degrees, 270 = down).
local function monstera(img, x, y, r, rot, c)
  local ca, sa = cos(rad(rot)), sin(rad(rot))
  for j = -r - 2, r + 2 do for i = -r - 2, r + 2 do
    local u, v = i * ca - j * sa, i * sa + j * ca -- u along the leaf
    local th, d = math.atan(v, u + r * 0.25), sqrt((u + r * 0.25)^2 + v * v)
    local lim = r * (0.98 - 0.22 * abs(sin(th)) - (abs(th) > 2.5 and (abs(th) - 2.5) * 0.9 or 0))
    if d < lim then
      local f = (abs(v) * 0.55 - u * 0.5 + 100) % 8
      local cut = f < 2 and abs(v) > r * 0.36 and d > lim * 0.55
      local hole = f > 2 and f < 4 and abs(v) > r * 0.16 and abs(v) < r * 0.28 and (floor((abs(v) * 0.55 - u * 0.5 + 100) / 8) % 2 == 0)
      if not cut and not hole then
        local wy = v * ca -- which half catches the light
        local col = abs(v) < 0.8 and c[4] or (sa * u + wy) < 0 and c[3] or c[2]
        if f > 5 and f < 6 and abs(v) > 1 then col = col == c[3] and c[2] or c[1] end
        if d > lim - 1.3 and j < 0 then col = c[4] end
        L.px(img, x + i, y + j, col)
      end
    end
  end end
end
-- Giant rhubarb: an umbrella leaf on a prickly stalk.
local function gunnera(img, x, y, h, w, c, lean)
  lean = lean or 0
  for s = 0, h do local t = s / h; local xx = x + lean * t * t; L.px(img, xx, y - s, c[3]); L.px(img, xx + 1, y - s, c[2]); L.px(img, xx + 2, y - s, c[1]); if s % 5 == 0 then L.px(img, xx - 1, y - s, c[2]) end end
  local cx, cy = x + lean + 1, y - h + 3
  for i = -w, w do
    local q = i / w
    local top = -sqrt(max(0, 1 - q * q)) * w * 0.42
    local lobe = abs(sin((q * 5.2 + 0.4) * pi / 1.6)) * 5 - q * q * 3
    for j = floor(top), floor(5 - lobe + q * q * w * 0.16) do
      local th = math.atan(9 - j, i) / pi * 9 -- veins meet at the stalk
      local near = abs(th - L.round(th)) * sqrt(i * i + (9 - j)^2) * pi / 9
      local col = j < top + 1.2 and c[4] or j < top * 0.4 and c[3] or c[2]
      if near < 0.7 and j > top + 1 then col = j < top * 0.4 and c[4] or c[3] elseif near < 1.8 and j > top * 0.8 then col = i > 0 and c[1] or col end
      if j > 3 - lobe + q * q * w * 0.16 then col = c[1] end
      L.px(img, cx + i, cy + j, col)
    end
  end
end
-- A leafy clump, built from little leaves: dark below, light on top.
local function clump(img, cx, cy, rx, ry, c, n)
  local list = {}
  for _ = 1, n or floor(rx * ry / 7) do
    local a, d = L.rnd() * 2 * pi, sqrt(L.rnd())
    local x, y = cos(a) * d, sin(a) * d
    list[#list+1] = { x, y, L.clamp(floor(2.7 - y * 1.5 - x * 0.3 + (L.rnd() - 0.5) * 1.3), 1, 4) }
  end
  table.sort(list, function(p, q) return p[3] < q[3] end)
  for _, p in ipairs(list) do
    local x, y, k = floor(cx + p[1] * rx), floor(cy + p[2] * ry), c[p[3]]
    L.rect(img, x - 2, y, 5, 2, k); L.rect(img, x - 1, y - 1, 3, 1, k); L.px(img, x + (p[1] > 0 and 2 or -2), y + 2, k)
  end
end
local function ivy(img, x, y, len, c, big)
  local o = L.rnd() * 6
  for s = 0, len do
    local xx = x + floor(sin((s + o) / 6) * 1.6)
    L.px(img, xx, y + s, c[2])
    if s % (big and 4 or 3) == 1 then
      local side = (s // 3) % 2 == 0 and 1 or -1
      local k = c[L.clamp(2 + floor(L.rnd() * 2.6), 1, 4)]
      L.rect(img, side > 0 and xx + 1 or xx - (big and 3 or 2), y + s, big and 3 or 2, 2, k)
      if big then L.px(img, xx + side * 2, y + s + 2, k); L.px(img, xx + side, y + s - 1, c[4]) end
    end
  end
end
local function fern(img, x, y, size, n, c)
  for i = 1, n do
    local a = rad(L.lerp(18, 162, (i - 0.5) / n) + (L.rnd() - 0.5) * 12)
    local len = size * (0.72 + L.rnd() * 0.4)
    for s = 0, len do
      local t = s / len
      local nx, ny = L.round(x + cos(a) * s * 1.1), L.round(y - sin(a) * s * 1.15 + t * t * len * 0.35)
      local col = c[L.clamp(2 + (t > 0.35 and 1 or 0) + (t > 0.75 and 1 or 0), 1, 4)]
      L.px(img, nx, ny, col)
      if s % 2 == 0 and s > 2 then for k = 1, floor((1 - t) * 3) + 1 do L.px(img, nx + (cos(a) > 0 and -1 or 1), ny + k, c[2]); L.px(img, nx, ny - math.ceil(k / 2), col) end end
    end
  end
end
local function root(img, x, y, len, w, c)
  local sway = L.rnd() * 9
  for s = 0, len do
    local ww = max(1, L.round(w * (1 - s / len)))
    local xx = x + sin((s + sway) / 9) * 2.4 + sin((s + sway) / 4) * 0.8
    L.rect(img, floor(xx), y + s, ww, 1, c[2]); L.px(img, floor(xx), y + s, c[3]); if ww > 2 then L.px(img, floor(xx) + ww - 1, y + s, c[1]) end
    if s > 5 and L.rnd() > 0.93 and len > 12 then local d = L.rnd() > 0.5 and 1 or -1; for k = 1, L.irnd(3, 9) do L.px(img, xx + d * k * 0.7, y + s + k, c[2]) end end
  end
end
local ROOTS = {CO[1], CO[2], CO[3]}

-- MASONRY -----------------------------------------------------------------------------------------------------------
-- Red-brown brick, 8 px courses. lift raises the light. Tiles every 256 px and every 32 rows.
local function brick(x, y, lift, salt)
  local row = y // 8
  local ox = x + (row % 2) * 8
  local bx, by = ox % 16, y % 8
  local id = L.noise((ox // 16) % 16, row % 4, 1, salt or 11)
  if bx == 0 or by == 0 then return lift > 0.8 and RU[1] or INK end
  local v = id * 1.1 + lift + (L.noise(x, y, 6, 12, 43) - 0.5) * 0.5
  if by == 1 or bx == 1 then v = v + 0.35 end
  if by == 7 then v = v - 0.3 end
  return v > 1.75 and RU[4] or v > 1.05 and RU[3] or v > 0.45 and RU[2] or RU[1]
end
-- Pale ashlar of the hothouse.
local function ashlar(x, y, base, salt)
  local row = y // 16
  local ox = x + (row % 2) * 24
  local bx, by = ox % 64, y % 16
  local id = L.noise((ox // 64) % 4, row % 2, 1, salt or 21)
  if x % 256 < 0 then return INK end
  local n = L.noise(x, y, 10, 22, 26) * 0.6 + L.noise(x, y, 4, 23, 64) * 0.4
  if bx == 0 or by == 0 then return st(base - 2) end
  local i = base + (id > 0.6 and 1 or 0) - (n > 0.64 and 1 or 0)
  if by == 1 or bx == 1 then i = i + 1 elseif by == 15 then i = i - 1 end
  return st(i)
end

-- TILES. First material: cellar brick and earth. Second: pale stone of the halls -------------------------------------
if want("tiles") then
  local W, H = 256, 32 * L.ROWS
  local b, g = new(W, H), new(W, H)
  L.seed(6)
  for x = 0, W - 1 do for y = 0, 31 do
    -- 0 fill: earth with old brick footings in it
    local n = L.noise(x, y, 8, 51, 32, 4) * 0.6 + L.noise(x, y, 4, 52, 64, 8) * 0.4
    local earth = n > 0.7 and CO[3] or n > 0.5 and CO[2] or n > 0.28 and CO[1] or INK
    local ink = L.noise(x, y, 16, 53, 16, 2) * 0.75 + L.noise(x, y, 5, 54, 51) * 0.25
    local wall = brick(x, y, 0.1)
    L.px(b, x, y, ink > 0.52 and wall or ink > 0.49 and INK or earth)
    -- 1 floor: worn quarry tiles on a bed of brick
    local c = brick(x, y, 0.12)
    if y == 0 then c = L.noise(x, 0, 7, 55, 37) > 0.28 and S[7] or S[6]
    elseif y < 7 then
      local u = x % 32
      c = u == 0 and INK or y == 1 and S[6] or (u == 1 or y == 2) and S[5] or L.noise(x, y, 6, 56, 43) > 0.62 and S[3] or S[4]
    elseif y == 7 then c = S[2] elseif y == 8 then c = INK
    elseif y > 20 and ink < 0.42 then c = earth end
    L.px(b, x, 32 + y, c)
    -- 2 ceiling: a vault edge of bricks on end
    c = y > 8 and brick(x, y, 0.05) or (ink > 0.45 and brick(x, y, 0.05) or earth)
    if y > 18 then
      local u = x % 8
      local id = L.noise(x // 8, 7, 1, 57, 32)
      c = (u == 0 or y == 19 or y == 31) and INK or (y == 30 and RU[1]) or (u == 1 or y == 20) and RU[id > 0.5 and 4 or 3] or RU[id > 0.72 and 3 or id > 0.2 and 2 or 1]
    end
    L.px(b, x, 64 + y, c)
    -- 7 second fill
    c = ashlar(x, y, 4)
    L.px(b, x, 224 + y, c)
    -- 6 second top: pale kerb, a band of green glazed tiles, ashlar
    if y == 0 then c = L.noise(x, 0, 9, 58, 28) > 0.24 and SE[5] or S[7]
    elseif y < 6 then local u = (x + 16) % 64; c = u == 0 and S[2] or (y == 1 or u == 1) and S[7] or L.noise(x, y, 7, 59, 37) > 0.62 and S[5] or S[6]
    elseif y == 6 then c = S[3] elseif y == 7 then c = INK
    elseif y < 17 then
      local u, v = x % 10, y - 8
      if x > 249 then u = x - 249 end
      local id = L.noise(x // 10, 3, 1, 60)
      c = (u == 0 or v == 8) and INK or (v == 0 or u == 1) and T[4] or id > 0.85 and S[3] or id > 0.4 and T[3] or T[2]
      if L.noise(x, y, 9, 61, 28) > 0.68 then c = ashlar(x, y + 4, 3) end
    elseif y == 17 then c = S[2] end
    L.px(b, x, 192 + y, c)
  end end
  -- cracks and moss on both floors
  for _ = 1, 7 do local x, y = L.irnd(4, W - 5), 33; for _ = 1, L.irnd(5, 14) do L.px(b, x, y, INK); y = y + 1; x = x + L.irnd(-1, 1) end end
  for _ = 1, 6 do local x, y = L.irnd(4, W - 5), 193; for _ = 1, L.irnd(5, 20) do L.px(b, x, y, S[2]); y = y + 1; x = x + L.irnd(-1, 1) end end
  for x = 0, W - 1 do
    for _, r in ipairs{{32, 32, 0.6, 26}, {192, 128, 0.47, 40}} do
      local k = L.noise(x, r[2], 20, 62, 12.8 // 1) * 0.7 + L.noise(x, r[2], 6, 63, 42) * 0.3
      if k > r[3] then
        local d = floor((k - r[3]) * r[4])
        for y = 0, d do L.px(g, x, r[1] + y, M[y == 0 and (L.rnd() > 0.6 and 6 or 5) or y < d * 0.5 and 4 or 3]) end
        if d > 3 and L.rnd() > 0.74 then ivy(g, x, r[1] + d, L.irnd(4, 15), NEAR) end
      end
    end
  end
  for y = 0, 31 do -- edges
    local w = 2 + floor(L.noise(3, y, 6, 64, nil, 5) * 3)
    L.px(b, 0, 96 + y, S[6]); for i = 1, w do L.px(b, i, 96 + y, i == 1 and S[5] or S[4]) end
    L.px(b, 63, 96 + y, INK); L.px(b, 62, 96 + y, S[5]); for i = 2, w do L.px(b, 63 - i, 96 + y, S[3]) end
    if L.noise(9, y, 7, 65, nil, 4.57) > 0.55 then for i = 0, w do L.px(g, i, 96 + y, M[i == 0 and 5 or 4]); L.px(g, 63 - i, 96 + y, M[3]) end end
  end
  -- 3: what stands on floors: fern, broad-leaved seedling, shoots, broken glass, fallen leaves, a broken pot
  L.seed(41)
  local function mid(i) return i * 32 + 16 end
  fern(g, mid(2), 127, 10, 7, NEAR)
  for k, a in ipairs{165, 140, 105, 70, 40, 15} do blade(g, mid(3), 127, a, 12 + k % 3 * 2, 2.6, k % 2 == 0 and LIT or NEAR, {droop = 0.9}) end
  for k = 0, 8 do local gx, gh = mid(4) - 12 + k * 3, L.irnd(4, 11); for s = 0, gh do L.px(g, L.round(gx + s * s * 0.04 * (k % 2 == 0 and 1 or -1)), 127 - s, M[L.clamp(3 + floor(s / gh * 2.6), 1, 6)]) end; if k % 3 == 1 then L.px(g, gx, 126 - gh, SE[5]); L.px(g, gx + 1, 126 - gh, SE[6]) end end
  for _, q in ipairs{{-13,5,6},{-7,9,5},{-2,4,8},{5,7,7},{10,3,4}} do local x = mid(5) + q[1]; L.poly(b, {{x, 128}, {x + q[3] * 0.6, 128 - q[2]}, {x + q[3], 128}}, function(u, v) return u < x + q[3] * 0.4 and T[6] or v > 125 and T[4] or T[5] end) end
  L.rect(b, mid(5) - 14, 127, 27, 1, T[3])
  for k, q in ipairs{{-12,0},{-5,1},{2,0},{8,0},{-1,3}} do local x, y = mid(6) + q[1], 126 - q[2]; L.rect(g, x, y, 5, 1, CO[k % 2 == 0 and 6 or 4]); L.rect(g, x + 1, y + 1, 5, 1, CO[3]); L.px(g, x + 5, y - 1, CO[5]) end
  local x = mid(7) - 9; L.poly(b, {{x,128},{x-2,117},{x+4,119},{x+8,116},{x+10,128}}, function(u, v) return u < x + 2 and RU[5] or u > x + 7 and RU[2] or v < 119 and RU[4] or RU[3] end); L.rect(b, x + 14, 125, 5, 3, RU[3]); L.rect(b, x + 14, 125, 5, 1, RU[5]); L.rect(b, x + 1, 126, 16, 2, CO[2]); fern(g, x + 5, 118, 8, 5, NEAR)
  -- 4: roots, with a little ivy
  L.seed(33)
  for i = 0, 7 do for k = 1, 2 + i % 3 do if (i + k) % 4 == 0 then ivy(g, i * 32 + L.irnd(4, 27), 128, L.irnd(6, 22), NEAR) else root(b, i * 32 + L.irnd(4, 26), 128, L.irnd(7, 29), L.irnd(1, 3), ROOTS) end end end
  -- 5: decals in the earth
  L.seed(35)
  for i = 0, 7 do
    local x0, y0 = i * 32, 160
    if i % 4 == 0 then for k = 0, 24 do for w = 0, 2 do L.px(b, x0 + 3 + k, y0 + 12 + floor(sin(k / 5 + i) * 4) + w, ROOTS[3 - w]) end; if k % 6 == 3 then for s = 1, 5 do L.px(b, x0 + 3 + k + s // 2, y0 + 14 + floor(sin(k / 5 + i) * 4) + s, ROOTS[2]) end end end
    elseif i % 4 == 1 then for k = 0, 4 do local x, y = x0 + L.irnd(3, 23), y0 + L.irnd(4, 25); L.rect(b, x, y, 6, 4, S[2]); L.rect(b, x + 1, y, 4, 1, S[4]); L.rect(b, x + 1, y + 1, 4, 1, S[3]) end
    elseif i % 4 == 2 then L.rect(b, x0 + 2, y0 + 13, 28, 6, RU[2]); L.rect(b, x0 + 2, y0 + 13, 28, 1, RU[4]); L.rect(b, x0 + 2, y0 + 14, 28, 1, RU[3]); L.rect(b, x0 + 2, y0 + 18, 28, 1, INK); bevel(b, x0 + 13, y0 + 11, 5, 10, RU[3], RU[5], RU[1])
    else local x, y = x0 + 16, y0 + 3; for _ = 0, 23 do L.px(b, x, y, INK); L.px(b, x + 1, y, RU[2]); y = y + 1; x = L.clamp(x + L.irnd(-1, 1), x0 + 2, x0 + 28) end end
  end
  -- 8: wrought-iron gallery. 9: a slab about to go
  for x = 0, W - 1 do
    local wear = L.noise(x, 1, 7, 71, 37)
    L.px(b, x, 256, wear > 0.72 and S[7] or SE[5]); L.px(b, x, 257, x % 4 < 2 and S[5] or S[6]); L.px(b, x, 258, S[4]); L.px(b, x, 259, INK)
    local u = x % 16 - 7.5
    for y = 0, 9 do local d = sqrt(u * u + (y - 4.5)^2); if d > 3.6 and d < 5 then L.px(b, x, 260 + y, wear > 0.6 and RU[3] or S[5]) end end
    L.px(b, x, 270, S[5]); L.px(b, x, 271, S[3]); L.px(b, x, 272, INK)
  end
  L.brittle(b, 288, S, RU[3], 82)
  save("tiles", {{"ground", b}, {"growth", g}}, W, H)
end

-- SKY: milky, high light --------------------------------------------------------------------------------------------
if want("sky") then
  local W, H = 640, 512
  local img = new(W, H)
  for y = 0, H - 1 do for x = 0, W - 1 do
    local n = L.noise(x, y * 2.6, 64, 1, 10) * 0.6 + L.noise(x, y * 2.6, 32, 2, 20) * 0.3 + L.noise(x, y * 2.6, 16, 6, 40) * 0.1
    local v = y / 300 + (n - 0.5) * 0.7
    local c = v < 0.1 and S[6] or v < 0.3 and S[7] or v < 0.6 and SE[5] or T[6]
    local dx, dy = x - 230, (y - 150) * 1.1
    local d = sqrt(dx*dx + dy*dy)
    if d < 84 + n * 30 and c ~= T[6] then c = c == S[6] and S[7] or c == S[7] and SE[5] or T[6] end
    if d < 26 and n < 0.62 then c = SE[6] end
    L.px(img, x, y, c)
  end end
  save("sky", {{"sky", img}}, W, H)
end

-- CITY: hazy towers, the yard's cranes, a park gone wild at their feet --------------------------------------------------
if want("city") then
  local W, H = 1120, 592
  local img = new(W, H)
  L.seed(3)
  local function tower(x0, w, top, c1, c2, c3, cut, fl)
    for i = 0, w - 1 do
      local s = cut >= 0 and i / w or 1 - i / w
      local ty = top + floor((max(0, s - 0.45) * abs(cut) + L.noise(x0 + i, 0, 9, 21) * 9) / 4) * 4
      for y = ty, H - 1 do
        local c = i < 2 and c3 or i > w * 0.76 and c2 or c1
        local fx, fy = i % 8, (y - top) % (fl or 12)
        if fx > 2 and fx < 7 and fy > 3 and fy < 9 and L.noise(i // 8, (y - top) // (fl or 12), 1, 22) > 0.3 then c = c2 end
        if fy == 0 then c = c3 end
        local fog = (y - 335) / 130 + (L.noise(x0 + i, y * 2, 24, 23) - 0.5) * 0.5
        if fog > 0.7 then c = SE[5] elseif fog > 0.2 then c = S[7] end
        L.px(img, (x0 + i) % W, y, c)
      end
    end
  end
  for _, t in ipairs{{30,60,150,40},{120,84,226,-30},{250,48,96,0},{318,90,206,60},{470,64,140,-80},{566,96,240,0},{690,54,110,50},{770,100,216,-40},{900,58,160,0},{985,96,232,40}} do tower(t[1], t[2], t[3], S[7], SE[4], S[7], t[4]) end
  for _, t in ipairs{{-20,70,250,60},{190,74,206,-70},{404,58,262,30},{620,84,194,70},{850,64,254,-50}} do tower(t[1], t[2], t[3], SE[4], S[6], S[7], t[4], 14) end
  for i = 0, 70 do L.px(img, 274 + i // 60, 98 - i, SE[4]); if i % 14 == 6 then L.rect(img, 271, 98 - i, 7, 1, SE[4]) end end -- mast
  -- cranes of the scrapyard that lies ahead
  for _, q in ipairs{{520, 170, 1}, {940, 196, -1}} do
    for y = q[2], 420 do L.px(img, q[1], y, S[6]); L.px(img, q[1] + 8, y, S[6]); local k = y % 16; L.px(img, q[1] + (k < 8 and k or 16 - k), y, S[6]) end
    for k = -34, 128 do local x = q[1] + k * q[3]; L.px(img, x, q[2], S[6]); L.px(img, x, q[2] + 7, S[6]); local z = k % 14; L.px(img, x, q[2] + (z < 7 and z or 14 - z), S[6]) end
    L.line(img, q[1] + 4, q[2] - 26, q[1] + 120 * q[3], q[2], S[6]); L.line(img, q[1] + 4, q[2] - 26, q[1] - 34 * q[3], q[2], S[6]); L.rect(img, q[1] + 2, q[2] - 26, 4, 26, S[6])
    L.rect(img, q[1] + 92 * q[3], q[2] + 8, 1, 60, S[6]); L.rect(img, q[1] + 92 * q[3] - 5, q[2] + 66, 11, 6, S[6])
  end
  -- wild park
  for x = 0, W - 1 do
    local t1 = 412 - floor(L.noise(x, 0, 40, 31, 28) * 44 + L.noise(x, 0, 10, 32, 112) * 14)
    for y = t1, H - 1 do L.px(img, x, y, S[7]) end
    local t2 = 452 - floor(L.noise(x, 0, 56, 34, 20) * 40 + L.noise(x, 0, 8, 35, 140) * 12)
    for y = t2, H - 1 do L.px(img, x, y, (y < t2 + 2) and S[7] or L.noise(x, y, 14, 36) > 0.6 and S[7] or SE[4]) end
  end
  save("city", {{"towers", img}}, W, H)
end

-- WALL: the great wall of iron and glass, rows 7 to 30 -------------------------------------------------------------------
if want("wall") then
  local BAY, N = 192, 6
  local W, H = BAY * N, 736
  local wood, iron, glass, g = new(W, H), new(W, H), new(W, H), new(W, H)
  L.seed(17)
  -- What grows outside, pressed against the panes. Hides the feet of whoever walks there.
  for pass = 1, 2 do for x = 0, W - 1 do
    local function rise(x) return (pass == 1 and 446 or 474) - floor(L.noise(x, pass, 64, 41, 18) * 52 + L.noise(x, pass, 16, 42, 72) * 16 + L.noise(x, pass, 5, 43) * 4) end
    local top = rise(x)
    for y = top, 540 do -- rounded shrubs: a lit crown, then flat haze
      local inner = L.noise(x, y - (rise(x) - 440) * 0.6, 22, 44) * 0.7 + L.noise(x, y, 5, 45) * 0.3
      L.px(wood, x, y, pass == 1 and (inner > 0.62 and S[7] or y < top + 3 and S[7] or SE[4]) or (y < top + 3 and SE[4] or inner > 0.58 and SE[4] or inner < 0.24 and M[4] or S[6]))
    end
  end end
  local SPRING, CROWN = 208, 112 -- arch from row 13.5 up to row 10.5
  local function inArch(dx, y, grow) local r = BAY / 2 - 8 + grow; return abs(dx) < r and (y >= SPRING or dx * dx + (y - SPRING) * (y - SPRING) * 1.0 < r * r) end
  for x = 0, W - 1 do
    local bay = x // BAY
    local dx = x - bay * BAY - BAY / 2 + 0.5
    for y = 0, 543 do
      local c
      local r = sqrt(dx * dx + (y - SPRING)^2)
      if y >= 96 then
        if inArch(dx, y, 0) then
          -- panes and glazing bars
          local bar, pid
          if y < SPRING then
            local th = math.atan(SPRING - y, dx) / pi * 6
            local ring = r > 52 and 1 or 0
            bar = abs(th - L.round(th)) * r * pi / 6 < 1 or abs(r - 52) < 1.2 or r < 7
            pid = bay * 31 + floor(th) * 3 + ring
            if r > 86 then bar = true end
          else
            local u, v = (dx + BAY / 2 - 8) % 29.4, (y - SPRING) % 56
            bar = u < 2 or v < 2 or (y > SPRING + 164 and y < SPRING + 170)
            pid = bay * 57 + floor((dx + 88) / 29.4) * 7 + floor((y - SPRING) / 56) * 13
          end
          local id = L.noise(pid, 5, 1, 46)
          if bar then
            c = L.noise(x, y, 9, 47) > 0.8 and CO[4] or S[6]
          else -- glass: mostly clear, some milky, broken or green with algae
            local n = L.noise(x, y, 14, 48) * 0.65 + L.noise(x, y, 5, 49) * 0.35
            local tier = floor((y - SPRING) / 56)
            if id > 0.88 and (tier < 0 or tier > 3) then c = n > 0.62 and SE[5] or T[6]
            elseif id > 0.7 then if n > ((tier < 0 or tier > 3) and 0.55 or 0.66) then c = S[7] end
            elseif id > 0.58 then local k = (x + y) % 85; if k < 4 or (k > 7 and k < 9) then c = T[6] end
            elseif id < 0.07 then local e = (dx + BAY / 2 - 8) % 29.4; if y >= SPRING and L.noise(x, y, 6, 50) + min(e, 29 - e) * -0.05 + min((y - SPRING) % 56, 56 - (y - SPRING) % 56) * -0.02 > 0.4 then c = SE[5] end end
            local v = (y - SPRING) % 56
            if y >= SPRING and v > 40 and id * 7 % 1 > 0.7 and n + (v - 40) * 0.022 > 0.7 then c = v > 50 and M[4] or M[5] end
          end
        elseif inArch(dx, y, 6) then c = inArch(dx, y, 1) and S[4] or inArch(dx, y, 3) and S[7] or S[6]
        elseif y < 104 then c = y == 96 and S[7] or y > 101 and S[4] or S[6]
        elseif y < SPRING then -- spandrel: a cast-iron ring in the corner, open between
          local ex, ey = (dx > 0 and 1 or -1) * (BAY / 2) - dx, y - 128
          local d = sqrt(ex * ex + ey * ey)
          c = (abs(d - 15) < 1.6 or abs(d - 7) < 1) and S[6] or abs(ex) < 3 and S[6] or abs(ex + ey - 30) < 1.2 and S[6] or nil
        end
      else -- sloping roof glass and its trusses
        local u = (x + y // 3) % 32
        if u < 2 then c = S[6] elseif y % 32 < 2 then c = S[6]
        else local id = L.noise((x + y // 3) // 32, y // 32, 1, 52); local n = L.noise(x, y, 12, 53); if id > 0.72 then c = n > 0.5 and SE[5] or T[6] elseif id > 0.5 and (x + y) % 40 < 6 then c = T[6] elseif id < 0.3 and n > 0.6 then c = S[7] end end
        local k = (x % 96); local dz = k < 48 and k or 96 - k
        local ty = 40 + dz
        if abs(y - ty) < 2.4 then c = y < ty and S[7] or S[5] end
        if y > 36 and y < 41 then c = y == 37 and S[7] or S[5] end
      end
      if c then L.px(iron, x, y, c) end
    end
    -- columns between the bays
    local e = abs(dx) - BAY / 2 -- 0 at the seam, negative inside
    if e > -8 then
      local k = (dx < 0) and (8 + e) or -(8 + e) -- not needed for shading, kept flat
      for y = 176, 543 do
        local off = dx < 0 and (dx + BAY / 2) or (dx - BAY / 2)
        local wide = (y < 212 and 7 or y > 520 and 7 or 5)
        if y >= 200 and abs(off) < wide then
          local c = off < -wide + 1.5 and S[7] or off < -1 and S[6] or off > wide - 2 and S[4] or S[5]
          if y == 200 or y == 206 or y == 212 then c = S[7] elseif y == 213 or y == 207 then c = S[4] end
          if L.noise(x, y, 9, 54) * 0.6 + L.noise(x, y, 4, 55) * 0.4 > 0.66 then c = off > 0 and RU[2] or RU[3] end
          L.px(iron, x, y, c)
        end
      end
    end
    -- plinth with a heating grille, then dark
    for y = 512, H - 1 do
      local c = y == 512 and S[6] or y < 516 and S[5] or y == 516 and S[2] or ashlar(x % 256, y, 4)
      local u = x % BAY
      if y > 534 and y < 590 and u > 28 and u < BAY - 28 then
        c = (y == 535 or y == 589 or u == 29 or u == BAY - 29) and S[5] or ((u + y) % 10 < 2 or (u - y) % 10 < 2) and S[4] or S[1]
      end
      if y > 608 then c = S[2] end
      L.px(iron, x, y, c)
    end
  end
  -- ivy and creepers on the iron
  for b = 0, N - 1 do
    local cx = b * BAY
    for _ = 1, 7 do ivy(g, (cx + L.irnd(-34, 34)) % W, 100 + L.irnd(0, 6), L.irnd(16, 90), {S[5],M[4],M[4],M[5]}, L.rnd() > 0.5) end
    if b % 2 == 0 then for y = 190, 520 do local vx = (cx + L.round(sin(y / 15) * 7)) % W; L.px(g, vx, y, M[3]); L.px(g, vx + 1, y, M[4]); if y % 6 == 0 then L.rect(g, vx - 3, y, 4, 2, M[4]); L.px(g, vx - 2, y - 1, M[5]) elseif y % 6 == 3 then L.rect(g, vx + 2, y, 4, 2, M[3]); L.px(g, vx + 3, y, M[5]) end end end
  end
  save("wall", {{"outside", wood}, {"iron and glass", iron}, {"growth", g}}, W, H)
end

-- BANK: far side of the pond, rows 7 to 30 ---------------------------------------------------------------------------------
local function hanging(img, x, len, r, c) -- wire basket
  for y = 0, len do L.px(img, x, y, S[4]) end
  for i = 0, 8 do L.line(img, x, len - 14, x - r + 2, len, S[4]); L.line(img, x, len - 14, x + r - 2, len, S[4]) end
  for y = 0, floor(r * 0.8) do local w = floor(sqrt(1 - (y / r)^2) * r); L.rect(img, x - w, len + y, w * 2 + 1, 1, (y % 4 == 0) and c[2] or c[1]) end
  clump(img, x, len - 2, r + 4, r * 0.55, c, 60)
  for _ = 1, 7 do ivy(img, x + L.irnd(-r - 1, r + 1), len + 2, L.irnd(14, 52), c, true) end
end
if want("bank") then
  local W, H = 896, 736
  local far, near = new(W, H), new(W, H)
  L.seed(61)
  -- banana trees and fan palms behind
  for _, q in ipairs{{96, 300, 1}, {560, 260, 1}} do
    for y = q[2], 620 do local w = 6 + (y - q[2]) // 60; for i = -w, w do L.px(far, q[1] + i + floor(sin(y / 90) * 5), y, i < -w * 0.4 and M[3] or i > w * 0.4 and M[1] or (y % 13 == 0) and M[1] or M[2]) end end
    for k, a in ipairs{172, 20, 150, 42, 126, 66, 96} do blade(far, q[1] + floor(sin(q[2] / 90) * 5), q[2] + 8, a, 92 + (k % 3) * 14, 13, k > 4 and FAR or MID, {droop = 1.5, split = 0.42, salt = k + q[1]}) end
  end
  for _, q in ipairs{{310, 430, 46}, {740, 400, 52}, {420, 480, 40}} do for y = q[2], 620 do L.rect(far, q[1] - 2, y, 4, 1, M[2]); L.px(far, q[1] - 2, y, M[3]) end; fan(far, q[1], q[2], q[3], MID); fan(far, q[1] + 10, q[2] + 16, q[3] * 0.7, FAR, 10, 120) end
  -- low jungle and umbrella leaves at the water
  for x = 0, W - 1, 9 do clump(near, x, 566 + sin(x / 41) * 12, 20, 24, {M[1],M[1],M[2],M[3]}, 34) end
  for x = 4, W - 1, 15 do clump(near, x, 596 + sin(x / 23) * 6, 18, 16, {M[1],M[2],M[2],M[3]}, 26) end
  for _, q in ipairs{{40,96,44,-16},{170,70,36,10},{236,118,52,14},{392,84,42,-12},{480,60,32,8},{640,110,50,-14},{700,66,34,16},{812,92,46,8}} do gunnera(near, q[1], 614, q[2], q[3], {M[1],M[2],M[3],M[4]}, q[4]) end
  for _, q in ipairs{{120,20},{330,26},{560,22},{770,24}} do fern(near, q[1], 606, q[2] + 8, 9, MID) end
  for x = 0, W - 1 do for y = 608, H - 1 do L.px(near, x, y, y < 612 and M[2] or M[1]) end end
  for _, q in ipairs{{216, 150, 17}, {470, 96, 14}, {690, 178, 19}} do hanging(far, q[1], q[2], q[3], MID) end
  save("bank", {{"tall", far}, {"low", near}}, W, H)
end

-- JUNGLE: behind the palm house, rows 7 to 30 -------------------------------------------------------------------------------
if want("jungle") then
  local W, H = 1024, 736
  local far, near = new(W, H), new(W, H)
  L.seed(77)
  local function palm(img, x, top, lean, len, c)
    for y = top, 640 do
      local t = (640 - y) / (640 - top)
      local xx, w = x + lean * t * t, 5 + floor((1 - t) * 3)
      for i = -w, w do L.px(img, xx + i, y, y % 7 == 0 and M[1] or i < -w * 0.4 and M[3] or i > w * 0.3 and M[1] or M[2]) end
    end
    for k, a in ipairs{188, -6, 168, 14, 148, 34, 124, 58, 92} do frond(img, x + lean, top + 2, a, len * (0.85 + (k % 3) * 0.12), 1.7, len * 0.24, k > 5 and FAR or c) end
  end
  palm(far, 120, 190, 26, 112, MID); palm(far, 420, 300, -20, 96, MID); palm(far, 660, 170, -30, 118, MID); palm(far, 900, 270, 24, 104, MID)
  for x = 0, W - 1, 9 do clump(near, x, 540 + sin(x / 53) * 22, 22, 30, {M[1],M[1],M[2],M[3]}, 40) end
  for x = 3, W - 1, 14 do clump(near, x, 590 + sin(x / 19) * 8, 20, 20, {M[1],M[1],M[2],M[2]}, 30) end
  for _, q in ipairs{{60,520,24,250},{92,488,28,290},{250,500,30,262},{286,536,22,300},{520,506,32,280},{556,540,22,240},{760,492,28,262},{800,524,26,296},{980,512,26,270}} do
    L.line(near, q[1], q[2], q[1] + (q[4] > 270 and -14 or 14), 600, M[2]); monstera(near, q[1], q[2], q[3], q[4], MID) end
  for k, q in ipairs{{180, 560}, {460, 566}, {700, 560}, {880, 566}} do for j, a in ipairs{160, 24, 136, 48, 112, 74} do blade(near, q[1], q[2] + 30, a, 74 + j % 3 * 12, 9, j > 4 and FAR or MID, {droop = 1.1, split = 0.3, salt = k * 9 + j}) end end
  for x = 0, W - 1 do for y = 606, H - 1 do L.px(near, x, y, M[1]) end end
  for _, q in ipairs{{330, 120, 16}, {600, 200, 18}, {1000, 100, 15}} do hanging(far, q[1], q[2], q[3], MID) end
  save("jungle", {{"palms", far}, {"low", near}}, W, H)
end

-- VAULT: more cellar behind the arches ---------------------------------------------------------------------------------
if want("vault") then
  local W, H = 512, 448
  local img = new(W, H)
  L.seed(81)
  for y = 0, H - 1 do for x = 0, W - 1 do
    local u = x % 128 - 64
    local arch = abs(u) < 46 and (y > 150 or u * u + (y - 150)^2 < 46 * 46)
    local c
    if arch then -- ribs one behind the other, each a little lighter, towards daylight far down
      local which = x // 128
      local far = which == 1 and 1 or which == 3 and 0.5 or 0
      c = INK
      for k, r in ipairs{40, 33, 26, 20, 14} do
        local ux, top = u + k * (which % 2 == 0 and 1.5 or -1.5), 150 + k * 6
        local d = sqrt(ux * ux + min(0, y - top)^2)
        if d < r and y < 262 - k * 5 then
          local tone = ({S[1], T[1], T[1], T[2], T[3]})[max(1, k - (far == 1 and 0 or far == 0.5 and 1 or 2))]
          c = d > r - 2 and (k > 2 and far > 0 and T[2] or S[2]) or tone
          if k > 2 and far == 1 and y > 256 - k * 6 then c = T[3] end
        end
      end
    else
      c = brick(x, y, -0.45); if c == RU[2] and L.noise(x, y, 9, 83) > 0.5 then c = RU[1] end
      if abs(u) < 50 and (y > 150 or u * u + (y - 150)^2 < 50 * 50) then c = S[2] end
    end
    if y > 238 and y < 268 then local n = L.noise(x, 0, 14, 84, 36.57); if y > 262 - n * 24 then c = y < 264 - n * 24 and S[2] or INK end end
    L.px(img, x, y, c)
  end end
  for x = 0, W - 1 do for i, c in ipairs{S[3], S[2], INK} do L.px(img, x, 108 + i, c); L.px(img, x, 118 + i, c) end; if x % 64 < 4 then L.rect(img, x, 106, 1, 16, S[2]) end end
  save("vault", {{"vault", img}}, W, H)
end

-- CELLAR: one picture for exactly these rooms, tiles 0-32, rows 10-24 -----------------------------------------------------
if want("cellar") then
  local W, H = 1024, 448
  local img, pr, g = new(W, H), new(W, H), new(W, H)
  L.seed(91)
  local arches = {{304, 150, 62, 256}, {774, 190, 40, 256}, {60, 168, 44, 256}}
  local function open(x, y, grow) for _, a in ipairs(arches) do local dx, r = x + 0.5 - a[1], a[3] + grow; if abs(dx) < r and y < a[4] and (y > a[2] or dx * dx + (y - a[2])^2 < r * r) then return a end end end
  -- pools of light: under the lamps, and daylight coming in from the hall
  local lamps = {{128, 60, 90}, {412, 130, 70}, {690, 130, 70}}
  local function lit(x, y)
    local v = -0.42
    for _, l in ipairs(lamps) do local d = sqrt((x - l[1])^2 + ((y - l[2] - 50) * 0.8)^2) / (l[3] * 1.35); v = max(v, 0.42 - d * 0.75) end
    if y > 90 and y < 262 then v = max(v, (x - 860) / 210) end
    return min(v, 0.75)
  end
  for y = 0, H - 1 do for x = 0, W - 1 do
    local c
    if y < 258 then
      if open(x, y, 0) then c = nil
      elseif open(x, y, 9) then
        local a = open(x, y, 9); local th = math.atan(y - a[2], x - a[1]) * a[3] / 9
        c = open(x, y, 1) and INK or (y < a[2] and (th % 1 < 0.12 and INK) or y >= a[2] and y % 9 == 0 and INK) or RU[lit(x, y) > 0.05 and 3 or 2]
      else
        c = brick(x, y, lit(x, y))
        local p = L.noise(x, y, 30, 92) * 0.7 + L.noise(x, y, 7, 93) * 0.3
        local l = lit(x, y)
        if y < 200 and p > 0.62 then c = p < 0.635 and INK or st((L.noise(x, y, 8, 94) > 0.6 and 2 or 3) + (l > 0.1 and 1 or 0)) end -- old limewash
        local damp = 236 - L.noise(x, 0, 24, 95) * 30
        if y > damp and c ~= INK then c = c == RU[3] and RU[2] or c == RU[4] and RU[3] or c == RU[2] and L.noise(x, y, 6, 96) > 0.35 and RU[1] or c end
      end
      if y > 247 and not open(x, y, 0) then c = y == 247 and INK or y == 248 and S[4] or x % 40 == 0 and INK or S[2 + (lit(x, y) > 0.2 and 1 or 0)] end
    else -- below the floor: earth behind the crawl space, brick in the two shafts
      local n = L.noise(x, y, 10, 97) * 0.6 + L.noise(x, y, 4, 98) * 0.4
      c = n > 0.66 and CO[2] or n > 0.4 and CO[1] or INK
      if x < 360 or (x > 560 and x < 656 and y < 324) then c = brick(x, y, x < 360 and -0.3 or -0.1) end
      if x < 360 and y > 300 and L.noise(x, y, 8, 99) > 0.4 then c = M[1] end
    end
    if c then L.px(img, x, y, c) end
  end end
  -- CORRIDOR PIPES: the copper main, a thin return pipe, and the three valves that blow
  local function hpipe(y, x0, x1, ramp, w)
    for x = x0, x1 do for i = 0, w - 1 do
      local k = L.clamp(floor(#ramp - i / w * (#ramp - 0.5)), 1, #ramp)
      local c = ramp[k]; if L.noise(x, y + i * 2, 8, 101) > 0.72 then c = T[k > 2 and 3 or 2] end -- verdigris
      L.px(pr, x, y + i, c)
    end; L.px(pr, x, y + w, INK); L.px(pr, x, y - 1, INK) end
    for x = x0 + 20, x1 - 6, 74 do bevel(pr, x, y - 2, 6, w + 4, ramp[3], ramp[#ramp], ramp[1]); L.rect(pr, x - 1, y - 2, 1, w + 4, INK); L.rect(pr, x + 6, y - 2, 1, w + 4, INK) end
  end
  local function vpipe(x, y0, y1, ramp, w)
    for y = y0, y1 do for i = 0, w - 1 do
      local k = i == 1 and #ramp or L.clamp(#ramp - 1 - floor(i / w * (#ramp - 1)), 1, #ramp)
      local c = ramp[k]; if L.noise(x + i * 2, y, 8, 102) > 0.72 then c = T[k > 2 and 3 or 2] end
      L.px(pr, x + i, y, c)
    end; L.px(pr, x - 1, y, INK); L.px(pr, x + w, y, INK) end
  end
  local COP = {RU[1], RU[2], RU[3], RU[4]}
  vpipe(588, 110, 150, COP, 9); vpipe(934, 110, 146, COP, 9)
  hpipe(116, 352, 1023, S, 4); hpipe(103, 352, 1023, COP, 9)
  hpipe(20, 0, 351, COP, 8); hpipe(33, 0, 351, S, 4); vpipe(340, 20, 111, COP, 9)
  local function wheel(x, y, r) disc(pr, x, y, r + 1, function(_, _, d) if d > r - 2 then return INK end end); disc(pr, x, y, r, function(i, j, d) if d > r - 2 then return j < 0 and RE[4] or RE[2] end; if abs(i) < 1 or abs(j) < 1 or d < 2 then return RE[3] end end) end
  for _, x in ipairs{480, 704, 832} do
    bevel(pr, x - 10, 98, 20, 18, RU[3], RU[5], RU[1]); L.rect(pr, x - 11, 97, 1, 20, INK); L.rect(pr, x + 10, 97, 1, 20, INK)
    L.rect(pr, x - 7, 115, 14, 4, S[3]); L.rect(pr, x - 7, 115, 14, 1, S[5])
    for _, d in ipairs{-7, 6} do L.px(pr, x + d, 101, S[6]); L.px(pr, x + d, 111, S[6]) end
    L.rect(pr, x + 11, 106, 8, 3, S[4]); wheel(x + 24, 107, 7)
    for y = 119, 246 do if L.noise(x, y, 7, 103) > 0.3 then for i = -9, 9 do local q = L.noise(x + i, y, 6, 104) - abs(i) / 26; if q > 0.32 and L.solid(img, x + i, y) then L.px(img, x + i, y, q > 0.6 and S[3] or S[2]) end end end end -- years of steam on the bricks
    L.rect(pr, x - 15, 246, 30, 2, S[1]); for i = 0, 5 do L.rect(pr, x - 13 + i * 5, 246, 2, 2, S[4]) end -- drain
  end
  -- BOILERS
  local function boiler(cx, cy, r, salt)
    for y = cy, 247 do local w = r + 8; for x = cx - w, cx + w do if (x - cx)^2 + (y - cy)^2 > (r + 1)^2 then local c = brick(x, y, 0.1); L.px(pr, x, y, (x == cx - w or x == cx + w) and INK or c) end end end
    L.rect(pr, cx - r - 11, 240, r * 2 + 22, 8, S[3]); L.rect(pr, cx - r - 11, 240, r * 2 + 22, 1, S[5]); L.rect(pr, cx - r - 11, 239, r * 2 + 22, 1, INK)
    disc(pr, cx, cy, r + 1, INK)
    disc(pr, cx, cy, r, function(x, y, d)
      local n = L.noise(x + salt, y + 99, 9, salt) * 0.6 + L.noise(x + salt, y + 99, 4, salt + 1) * 0.4
      local l = 3.4 - y / r * 1.1 - x / r * 0.5
      if d > r - 6 then local a = math.atan(y, x) / pi * 14; if abs(a - L.round(a)) < 0.12 and d > r - 4.4 and d < r - 1.6 then return S[7] end; l = l + (d > r - 1.5 and 1.4 or 0.6); if d < r - 5 then return INK end end
      if n > 0.6 then return RU[L.clamp(floor(l), 1, 4)] end
      return SE[L.clamp(floor(l), 1, 4)]
    end)
    -- two round doors, shut for good
    for k, dx in ipairs{-r * 0.44, r * 0.44} do
      local x0, y0 = floor(cx + dx), floor(cy + r * 0.22)
      local q = floor(r * 0.34)
      disc(pr, x0, y0, q + 1.5, INK)
      disc(pr, x0, y0, q, function(x, y, d) return d > q - 2 and S[y < 0 and 6 or 3] or d > q - 3 and INK or (x + y < -q * 0.5 and S[5] or x + y > q * 0.6 and S[2]) or (abs(y) < 1.5 and S[5]) or S[3] end)
      L.rect(pr, x0 - 2, y0 - 2, 5, 5, S[2]); L.rect(pr, x0 - 1, y0 - 1, 3, 3, S[6]); L.rect(pr, x0 - q - 3, y0 - 5, 4, 3, S[5]); L.rect(pr, x0 - q - 3, y0 + 4, 4, 3, S[5])
    end
    -- dials
    for k, dx in ipairs{-12, 12} do
      local x0, y0 = cx + dx, cy - floor(r * 0.5)
      disc(pr, x0, y0, 9, INK); disc(pr, x0, y0, 8, GL[1]); disc(pr, x0, y0, 6.6, function(x, y, d) return (d > 5 and (x + y) % 3 == 0) and S[3] or SE[5] end)
      L.line(pr, x0, y0, x0 + (k == 1 and -3 or 2), y0 + (k == 1 and 3 or -4), k == 1 and INK or RE[3]); L.px(pr, x0 - 3, y0 - 4, SE[6])
    end
    L.rect(pr, cx - 5, cy - r - 5, 11, 7, S[4]); L.rect(pr, cx - 5, cy - r - 5, 11, 1, S[6]); L.rect(pr, cx - 6, cy - r - 5, 1, 7, INK); L.rect(pr, cx + 6, cy - r - 5, 1, 7, INK)
    for _ = 1, 9 do local x = cx + L.irnd(-r + 8, r - 8); ivy(g, x, cy - floor(sqrt(r * r - (x - cx)^2)), L.irnd(6, 26), MID) end
  end
  boiler(592, 192, 47, 5); boiler(938, 190, 47, 9)
  -- coal bunker in the arch
  for x = 736, 812 do local h = 34 * max(0, 1 - ((x - 778) / 44)^2) + L.noise(x, 0, 5, 111) * 9; for y = floor(248 - h), 247 do local n = L.noise(x, y, 5, 112); L.px(pr, x, y, (y < 250 - h or n > 0.68) and S[3] or n > 0.5 and S[2] or n > 0.3 and S[1] or INK) end end
  for _, q in ipairs{{748,226},{770,214},{788,219},{800,234}} do L.rect(pr, q[1], q[2], 4, 2, S[5]) end
  L.line(pr, 792, 226, 814, 186, CO[4]); L.line(pr, 793, 226, 815, 186, CO[5]); L.rect(pr, 811, 183, 8, 3, CO[5]); L.poly(pr, {{782,220},{794,226},{786,240},{776,234}}, function(x, y) return x + y < 1012 and SE[4] or SE[3] end)
  -- tool rack: spade, fork, rake, hoe; a coat and a hat that waited
  bevel(pr, 366, 156, 84, 5, CO[3], CO[5], CO[1]); L.rect(pr, 366, 161, 84, 1, INK)
  for k, x in ipairs{374, 390, 406, 421} do
    L.rect(pr, x, 150, 2, 78, CO[4]); L.rect(pr, x, 150, 1, 78, CO[5]); L.rect(pr, x - 1, 150, 1, 78, INK); L.rect(pr, x + 2, 150, 1, 78, INK)
    if k == 1 then L.poly(pr, {{x-5,222},{x+7,222},{x+6,238},{x+1,244},{x-4,238}}, function(u) return u < x and SE[4] or SE[3] end); L.rect(pr, x - 4, 147, 10, 3, CO[5])
    elseif k == 2 then L.rect(pr, x - 6, 224, 14, 2, SE[4]); for i = 0, 3 do L.rect(pr, x - 6 + i * 4, 226, 2, 16, SE[i < 2 and 4 or 3]) end; L.rect(pr, x - 4, 147, 10, 3, CO[5])
    elseif k == 3 then L.rect(pr, x - 10, 228, 22, 3, RU[4]); for i = 0, 5 do L.rect(pr, x - 10 + i * 4, 231, 2, 6, RU[3]) end
    else L.poly(pr, {{x-1,226},{x+12,230},{x+12,236},{x-1,232}}, function() return SE[3] end) end
  end
  L.poly(pr, {{436,166},{446,166},{452,176},{455,222},{448,226},{436,225},{428,221},{430,176}}, function(x, y, t) return (x == 441 or t < 0.08) and M[1] or t < 0.35 and M[3] or (x % 7 == 0 and y > 190) and M[1] or t > 0.8 and M[1] or M[2] end)
  L.rect(pr, 433, 198, 7, 6, M[1]); L.rect(pr, 433, 198, 7, 1, M[4]); L.rect(pr, 431, 163, 21, 2, CO[5]); L.rect(pr, 435, 157, 13, 6, CO[4]); L.rect(pr, 435, 161, 13, 2, RE[2])
  -- the stone jamb where the corridor opens into the hall
  for y = 96, 247 do for x = 1006, 1023 do local c = x == 1006 and INK or x > 1021 and SE[5] or x > 1018 and S[7] or ashlar(x + 30, y, y < 112 and 6 or 5); if (y == 112 or y == 96) then c = S[7] elseif y == 113 then c = S[2] end; L.px(pr, x, y, c) end end
  -- shelves with pots and seed jars, over the camp
  local function pot(x, y, w, h) L.poly(pr, {{x, y - h}, {x + w, y - h}, {x + w - 2, y}, {x + 2, y}}, function(_, _, t) return t < 0.25 and RU[5] or t > 0.75 and RU[2] or t > 0.5 and RU[3] or RU[4] end); L.rect(pr, x - 1, y - h, w + 2, 3, RU[4]); L.rect(pr, x - 1, y - h, w + 2, 1, RU[5]); L.rect(pr, x, y - h + 3, w, 1, RU[2]) end
  for _, q in ipairs{{136, 88}, {136, 122}} do
    bevel(pr, q[1], q[2], 98, 4, CO[3], CO[5], CO[1]); L.rect(pr, q[1], q[2] + 4, 98, 1, INK)
    for _, x in ipairs{q[1] + 8, q[1] + 86} do for i = 0, 7 do L.px(pr, x, q[2] + 4 + i, S[4]); L.px(pr, x + 7 - i, q[2] + 4 + i // 1, S[4]) end end
  end
  pot(142, 88, 14, 13); pot(158, 88, 11, 10); pot(210, 88, 15, 15); pot(212, 74, 11, 9); fern(g, 149, 76, 13, 7, MID); fern(g, 163, 79, 9, 6, MID)
  for i, c in ipairs{T[3], CO[5], M[4], CO[4], T[2]} do local x = 134 + i * 14; bevel(pr, x, 110, 9, 12, c, T[5], INK); L.rect(pr, x, 109, 9, 2, S[5]); L.rect(pr, x + 1, 113, 1, 6, T[5]); L.rect(pr, x + 3, 115, 5, 4, SE[5]) end
  pot(210, 122, 13, 11); L.rect(pr, 178, 81, 26, 7, CO[4]); L.rect(pr, 178, 81, 26, 1, CO[6]); for i = 0, 5 do local x = 181 + i * 4; L.px(g, x, 80, M[5]); L.px(g, x, 79, M[5]); L.px(g, x - 1, 78, M[6]); L.px(g, x + 1, 78, M[5]) end
  -- an enamel sign with a leaf, and paper pinned under it
  L.rect(pr, 18, 66, 44, 30, INK); L.rect(pr, 19, 67, 42, 28, SE[5]); L.rect(pr, 21, 69, 38, 24, M[3]); blade(pr, 28, 86, 28, 28, 6, {M[4],SE[5],SE[5],M[3]}, {droop = 0.2}); L.rect(pr, 56, 88, 5, 7, RU[3]); L.rect(pr, 19, 67, 5, 3, RU[4])
  for k, q in ipairs{{250,104,16,20},{270,98,13,17}} do if not open(q[1], q[2], 9) then L.rect(pr, q[1], q[2], q[3], q[4], CO[6]); L.rect(pr, q[1], q[2] + q[4] - 1, q[3], 1, CO[4]); blade(pr, q[1] + 3, q[2] + q[4] - 4, 60, 12, 3, {M[2],M[2],M[3],M[2]}); L.px(pr, q[1] + q[3] // 2, q[2] + 1, RE[3]) end end
  -- a broken pipe drips into the flooded hole
  -- CRAWL SPACE: x 14-26, rows 20-24
  for _, q in ipairs{{470,30,4},{500,54,5},{548,22,3},{668,40,4},{700,62,5},{742,34,4},{790,26,3},{812,50,4}} do root(pr, q[1], 316, q[2], q[3], ROOTS) end
  for x = 448, 832 do if x % 7 < 5 and L.noise(x, 0, 9, 121) > 0.35 then L.px(img, x, 442, S[2]) end end
  bevel(pr, 678, 398, 112, 5, CO[3], CO[4], CO[1]); L.rect(pr, 678, 403, 112, 1, INK); for _, x in ipairs{684, 780} do L.rect(pr, x, 404, 5, 44, CO[2]); L.rect(pr, x, 404, 1, 44, CO[4]) end
  bevel(pr, 684, 428, 98, 4, CO[2], CO[3], CO[1])
  local function bulb(x, y, s, h) -- a glowing bulb with a pale shoot
    disc(pr, x, y - s + 1, s, function(i, j, d) return i + j < -s * 0.4 and T[6] or i + j > s * 0.7 and T[4] or T[5] end); L.rect(pr, x - 1, y, 3, 1, CO[4])
    if h > 0 then local lean = (x % 5) - 2; for k = 0, h do L.px(g, x + floor(lean * (k / h)^2 * 3), y - s * 2 - k + 1, k > h - 3 and SE[6] or T[k % 3 == 0 and 6 or 5]) end
      blade(g, x, y - s * 2 + 1, 118, h * 0.7, 1.4, {T[4],T[4],T[5],T[6]}, {droop = 0.7}); blade(g, x, y - s * 2 + 1, 60, h * 0.6, 1.4, {T[4],T[4],T[5],T[6]}, {droop = 0.7}) end
  end
  bevel(pr, 684, 390, 44, 8, CO[4], CO[5], CO[2]); for i = 0, 3 do bulb(690 + i * 10, 391, 3, 9 + (i * 7) % 11) end
  pot(738, 398, 15, 14); bulb(746, 384, 3, 22); pot(760, 398, 13, 12); pot(692, 428, 15, 13); pot(710, 428, 13, 11); bulb(717, 417, 2, 0); bevel(pr, 736, 416, 40, 12, CO[3], CO[5], CO[1]); for i = 0, 4 do bulb(741 + i * 8, 417, 3, i % 2 == 0 and 7 or 0) end
  for _, q in ipairs{{466,447,4,26},{480,447,3,16},{536,447,3,19},{548,447,4,31},{806,447,4,24},{820,447,3,14}} do bulb(q[1], q[2], q[3], q[4]) end
  -- growth
  for _ = 1, 26 do local x = L.irnd(4, 350); if not open(x, 60, 9) then ivy(g, x, 29, L.irnd(6, 46), MID) end end
  for _ = 1, 12 do root(pr, L.irnd(4, 346), 0, L.irnd(14, 52), L.irnd(2, 4), ROOTS) end
  for _ = 1, 22 do ivy(g, L.irnd(900, 1020), 120, L.irnd(8, 60), MID, L.rnd() > 0.5) end
  for x = 0, W - 1 do local h = floor(L.noise(x, 0, 14, 122) * 15 - 5) + (x > 900 and 4 or 0); if not open(x, 240, 0) then for y = 0, h do if L.noise(x, y, 5, 123) > 0.25 then L.px(g, x, 247 - y, M[y > h - 2 and 3 or 2]) end end end end
  for _, x in ipairs{965, 990, 1010} do fern(g, x, 247, 16, 8, MID) end
  save("cellar", {{"walls", img}, {"things", pr}, {"growth", g}}, W, H)
end

-- SHAFT: tiled flue, tiles 73-76, from its broken rim down to row 26 ---------------------------------------------------------
if want("shaft") then
  local W, H = 96, 448
  local img, g = new(W, H), new(W, H)
  L.seed(131)
  for x = 0, W - 1 do
    local rim = 44 + floor(L.noise(x, 0, 16, 132) * 30 / 8) * 8 - (x < 20 and 16 or 0)
    for y = rim, H - 1 do
      local bx, by = x % 12, y % 12
      local id = L.noise(x // 12, y // 12, 1, 133)
      local gone = L.noise(x, y, 26, 134) * 0.7 + L.noise(x, y, 6, 135) * 0.3
      local sh = (x < 8 or x > 87) and 1 or 0
      if y > 380 then sh = sh + 1 end
      local band = (y // 12) % 9 == 3
      local c
      if gone > 0.63 then c = gone < 0.645 and INK or brick(x, y, -0.1)
      elseif bx == 0 or by == 0 then c = S[2]
      else local i = (id > 0.75 and 5 or 4) - sh; if id < 0.1 then i = i - 1 end; if by == 1 then i = i + 1 end; c = band and T[L.clamp(i - 1, 1, 3)] or st(i) end
      if y < rim + 2 then c = S[6] elseif y < rim + 7 then c = L.noise(x, y, 4, 136) > 0.5 and RU[3] or RU[2] end
      L.px(img, x, y, c)
      local dr = L.noise(x, 0, 5, 137); if dr > 0.68 and y > rim + 9 and y < 160 + dr * 220 and L.noise(x, y, 9, 138) > 0.45 then L.px(img, x, y, dr > 0.82 and RU[2] or S[2]) end
    end
  end
  for y = 70, H - 1 do -- copper pipes up the middle
    for i, c in ipairs{INK, RU[3], RU[4], RU[3], RU[2], RU[2], RU[1], INK} do L.px(img, 33 + i, y, (L.noise(i, y, 7, 139) > 0.66 and i > 1 and i < 8) and T[i < 5 and 3 or 2] or c) end
    if y > 118 then for i, c in ipairs{INK, S[5], S[4], S[3], INK} do L.px(img, 47 + i, y, c) end end
    if y % 58 < 6 then L.rect(img, 32, y, 12, 1, y % 58 == 0 and RU[5] or y % 58 == 5 and RU[1] or RU[3]) end
  end
  L.rect(img, 33, 66, 10, 4, INK); L.rect(img, 34, 67, 8, 3, RU[2]); L.rect(img, 47, 114, 7, 5, S[3]); L.rect(img, 47, 114, 7, 1, S[5])
  -- round pressure dial and a little enamel plate
  disc(img, 70, 330, 10, INK); disc(img, 70, 330, 9, GL[1]); disc(img, 70, 330, 7.4, function(x, y, d) return d > 5.6 and (x + y) % 3 == 0 and S[3] or SE[5] end); L.line(img, 70, 330, 74, 326, RE[3])
  L.line(img, 53, 330, 60, 330, S[4]); L.line(img, 53, 331, 60, 331, S[2])
  for _ = 1, 16 do local x = L.irnd(2, 93); ivy(g, x, 58 + L.irnd(0, 20), L.irnd(16, 120), NEAR, L.rnd() > 0.4) end
  for _, x in ipairs{8, 24, 74, 90} do fern(g, x, 447, 14, 7, MID) end
  save("shaft", {{"flue", img}, {"growth", g}}, W, H)
end

-- ROOF: stands in for the solid at row 6, 41 tiles wide; the ivy hangs below it --------------------------------------------------
if want("roof") then
  local W, H = 1312, 112
  local img, g = new(W, H), new(W, H)
  L.seed(141)
  for x = 0, W - 1 do for y = 0, 31 do
    local u = x % 64
    local pane = (x + (y // 2)) // 21
    local id, n = L.noise(pane, 0, 1, 142), L.noise(x, y, 9, 143)
    local c
    if y == 0 then c = L.noise(x, 0, 8, 144) > 0.3 and SE[6] or SE[5] elseif y < 4 then c = y == 3 and S[4] or SE[5] elseif y == 4 then c = INK
    elseif y > 26 then c = y == 27 and INK or y == 28 and S[7] or y == 31 and S[2] or S[5]
    elseif u < 8 then c = (u == 0 or u == 7) and INK or u < 3 and SE[5] or u < 5 and S[7] or S[5]
    elseif (x + y // 2) % 21 == 0 then c = S[4]
    else c = id > 0.75 and (n > 0.5 and SE[5] or T[6]) or id > 0.45 and (n > 0.6 and S[7] or T[5]) or (n > 0.55 and T[4] or n > 0.4 and S[6] or T[5]); if (x + y) % 21 < 3 then c = T[6] end; if y > 22 and n > 0.4 then c = M[4] end end
    if (y < 4 and y > 0 or y > 27 or u < 8) and c ~= INK and L.noise(x, y, 7, 145) * 0.6 + L.noise(x, y, 3, 146) * 0.4 > 0.64 then c = RU[y < 4 and 4 or 3] end
    L.px(img, x, y, c)
  end end
  for x = 4, W - 1, 64 do for k = 0, 22 do local y = 32 + k; L.rect(img, x - 22 + floor(k * 1), y - 0, 2, 1, 0); end end
  for x0 = 0, W, 64 do for k = 0, 20 do for _, s in ipairs{-1, 1} do local x = x0 + 4 + s * (22 - k); local y = 32 + floor((k / 20)^2 * 20); L.rect(img, x, y, 2, 2, S[5]); L.px(img, x, y, S[7]) end end; L.rect(img, x0 + 1, 32, 6, 24, S[5]); L.rect(img, x0 + 1, 32, 1, 24, S[7]); L.rect(img, x0 + 6, 32, 1, 24, S[3]); L.rect(img, x0, 56, 8, 3, S[4]) end
  for x = 0, W - 1 do
    local k = L.noise(x, 0, 60, 147) * 0.7 + L.noise(x, 0, 14, 148) * 0.3
    if k > 0.5 then
      if L.rnd() > 0.72 then ivy(g, x, 27 + L.irnd(0, 5), L.irnd(10, min(78, floor((k - 0.46) * 260))), L.rnd() > 0.4 and NEAR or MID, true) end
      for y = 25 - floor((k - 0.5) * 30), 33 do if L.noise(x, y, 4, 149) > 0.4 then L.px(g, x, y, M[y < 24 and 5 or y < 29 and 4 or 3]) end end
    end
  end
  save("roof", {{"iron and glass", img}, {"ivy", g}}, W, H)
end

-- FIG: the tree that broke the roof, 608 x 672, foot on row 26, top above row 6 ------------------------------------------------------
if want("fig") then
  local W, H = 704, 672
  local back, img, g = new(W, H), new(W, H), new(W, H)
  L.seed(151)
  local BARK = {INK, M[1], M[2], S[4], S[5], S[6]}
  -- A root or bough as one smooth tube through its points, with bark that runs along it.
  local function limb(p, r1, r2, lift)
    local n, salt = #p, L.irnd(1, 90)
    local function at(i) return p[L.clamp(i, 1, n)] end
    local run = 0
    for i = 1, n - 1 do
      local a, b, c, d = at(i - 1), at(i), at(i + 1), at(i + 2)
      local steps = floor(sqrt((c[1] - b[1])^2 + (c[2] - b[2])^2) * 1.6)
      for k = 0, steps do
        local t = k / steps
        local function cr(q) return 0.5 * (2 * b[q] + (c[q] - a[q]) * t + (2 * a[q] - 5 * b[q] + 4 * c[q] - d[q]) * t * t + (3 * b[q] - a[q] - 3 * c[q] + d[q]) * t^3) end
        local function dr(q) return 0.5 * ((c[q] - a[q]) + 2 * (2 * a[q] - 5 * b[q] + 4 * c[q] - d[q]) * t + 3 * (3 * b[q] - a[q] - 3 * c[q] + d[q]) * t * t) end
        local x, y, dx, dy = cr(1), cr(2), dr(1), dr(2)
        local len = max(0.01, sqrt(dx * dx + dy * dy)); local nx, ny = -dy / len, dx / len
        run = run + 0.62
        local r = L.lerp(r1, r2, (i - 1 + t) / (n - 1)) * (0.94 + 0.12 * L.noise(run, 0, 26, salt))
        for v = -r, r, 0.5 do
          local s = v / r
          local light = (nx * s) * -0.45 + (ny * s) * -0.8 + 0.35 * sqrt(max(0, 1 - s * s))
          local c0 = 3.5 + light * 2.1 + (lift or 0)
          local g = L.noise((s * 3.2 + 9) * 10, run * 0.55, 10, salt + 5)
          if g > 0.66 then c0 = c0 - 1 elseif g < 0.24 then c0 = c0 + 0.7 end
          local col = BARK[L.clamp(floor(c0), 2, 6)]
          if abs(v) > r - 1.1 then col = INK end
          if ny * s < -0.55 and L.noise(run, v, 9, salt + 9) > 0.55 and abs(v) <= r - 1 then col = L.noise(run, v, 3, 7) > 0.5 and M[4] or M[3] end
          L.px(img, x + nx * v, y + ny * v, col)
        end
      end
    end
  end
  -- big boughs, then a trunk plaited from many roots
  limb({{352,330},{300,258},{232,206},{150,176},{70,170}}, 22, 7); limb({{352,330},{404,248},{470,196},{560,170},{640,172}}, 22, 7)
  limb({{352,340},{346,240},{366,150},{352,60},{360,4}}, 26, 13); limb({{232,206},{204,140},{214,80}}, 9, 5); limb({{470,196},{506,130},{492,70}}, 9, 5)
  for _, q in ipairs{{352,340,18,26},{236,322,9,13},{470,384,9,13},{276,334,11,15},{430,372,11,15},{312,362,12,14},{396,338,12,14}} do
    local x0, x1 = q[1], q[2]
    limb({{x0 + (x0 - 352) * 0.75, 676}, {x0 + (x0 - 352) * 0.12, 640}, {L.lerp(x0, x1, 0.45), 570}, {L.lerp(x0, x1, 0.8) + sin(x0) * 9, 470}, {x1, 380}, {L.lerp(x1, 352, 0.4), 310}}, q[3], q[4])
  end
  limb({{310, 420}, {330, 446}, {392, 500}, {420, 580}, {452, 680}}, 5, 7); limb({{372, 330}, {336, 410}, {306, 520}, {300, 600}, {270, 680}}, 6, 8)
  -- roots let down from the boughs
  for _, q in ipairs{{120,178,300},{176,186,190},{236,214,456},{262,236,240},{444,214,250},{486,196,474},{540,178,170},{590,172,330}} do for s = 0, q[3] do local x = q[1] + floor(sin(s / 31 + q[1]) * 4); if q[2] + s < 671 then local w = q[3] > 400 and 4 or 2; L.rect(back, x, q[2] + s, w, 1, S[3]); L.px(back, x, q[2] + s, S[5]); L.px(back, x + w, q[2] + s, INK); L.px(back, x - 1, q[2] + s, INK) end end end
  -- foliage: boughs carry clouds of small leaves
  for _, q in ipairs{{70,150,66,34},{150,150,60,34},{40,186,40,22},{214,70,70,42},{270,110,50,30},{352,40,96,40},{430,100,56,32},{492,64,74,42},{560,146,64,36},{640,154,62,34},{672,192,34,20},{310,180,34,18},{410,190,32,18},{352,10,130,20}} do clump(g, q[1], q[2], q[3], q[4], {M[1],M[2],M[3],M[4]}) end
  for _, q in ipairs{{90,138,40,16},{214,50,46,20},{352,22,60,20},{492,44,46,20},{590,132,40,16}} do clump(g, q[1], q[2], q[3], q[4], LIT, 60) end
  for _ = 1, 44 do local x = L.irnd(14, 690); ivy(g, x, 176 + L.irnd(-14, 14), L.irnd(16, 70), MID, true) end
  for _, q in ipairs{{300,556,16},{330,500,12},{392,540,14},{372,600,15},{420,612,14},{282,612,14}} do fern(g, q[1], q[2], q[3], 7, FAR) end
  for y = 380, 660 do local x = 352 + L.round(sin(y / 23) * 26); L.px(g, x, y, M[3]); L.px(g, x + 1, y, M[4]); if y % 7 == 0 then L.rect(g, x - 3, y, 4, 2, M[4]); L.px(g, x - 2, y - 1, M[5]) end end
  local function cut(im) local o = new(608, H); o:drawImage(im, Point(-48, 0)); return o end -- exactly between partition and east wall
  save("fig", {{"hanging roots", cut(back)}, {"tree", cut(img)}, {"leaves", cut(g)}}, 608, H)
end

-- STAIR: cast-iron spiral, 88 x 480 -----------------------------------------------------------------------------------------------
if want("stair") then
  local W, H = 88, 480
  local img, g = new(W, H), new(W, H)
  L.seed(161)
  local cx = 44
  local function P(k) local a = rad(k * 24); return cos(a), sin(a), H - 8 - k * 8 end
  for pass = 1, 2 do
    if pass == 2 then L.rect(img, cx - 3, 6, 7, H - 6, S[4]); L.rect(img, cx - 3, 6, 2, H - 6, S[6]); L.rect(img, cx + 3, 6, 1, H - 6, S[2]) end
    for k = 0, 57 do
      local c, s, y = P(k)
      local front = s >= 0
      if (pass == 2) == front and not (k > 40 and k < 44) then
        local x1 = cx + L.round(c * 36)
        local a, b = min(cx, x1), max(cx, x1)
        L.rect(img, a, y, b - a + 1, 2, front and S[6] or S[4]); L.rect(img, a, y + 2, b - a + 1, 2, front and S[4] or S[3]); if front then L.rect(img, a, y + 4, b - a + 1, 1, INK) end
        for j = 1, 24 do L.px(img, x1, y - j, front and S[5] or S[4]) end
        local c2, s2, y2 = P(k + 1)
        L.line(img, x1, y - 24, cx + L.round(c2 * 36), y2 - 24, front and S[7] or S[5]); L.line(img, x1, y - 23, cx + L.round(c2 * 36), y2 - 23, front and S[4] or S[3])
      end
    end
  end
  for y = 0, H - 1 do for x = 0, W - 1 do local c = img:getPixel(x, y); if (c == S[5] or c == S[4] or c == S[6]) and L.noise(x, y, 8, 162) * 0.6 + L.noise(x, y, 3, 163) * 0.4 > 0.64 then img:drawPixel(x, y, RU[2]) end end end
  for _ = 1, 16 do ivy(g, L.irnd(8, 80), L.irnd(4, 380), L.irnd(20, 84), MID, true) end
  save("stair", {{"iron", img}, {"growth", g}}, W, H)
end

-- MIST and RAYS: stepped transparency -----------------------------------------------------------------------------------------------
if want("mist") then
  local W, H = 512, 112
  local img = new(W, H)
  for y = 0, H - 1 do for x = 0, W - 1 do
    local n = L.noise(x, y * 2.6, 64, 171, 8) * 0.65 + L.noise(x, y * 2.6, 32, 172, 16) * 0.35
    local v = n * sin(y / H * pi)
    local a = v > 0.56 and 74 or v > 0.44 and 46 or v > 0.32 and 22 or 0
    if a > 0 then img:drawPixel(x, y, alpha(SE[5], a)) end
  end end
  save("mist", {{"mist", img}}, W, H)
end
if want("rays") then
  local W, H = 704, 640
  local img = new(W, H)
  for y = 0, H - 1 do for x = 0, W - 1 do
    local u = (x + y * 0.42) % W
    local a = 0
    for _, q in ipairs{{60,54,40},{150,22,26},{300,84,44},{420,18,24},{520,46,34}} do
      local d = abs(u - q[1]) / (q[2] / 2 * (0.8 + y / H * 0.7))
      if d < 1 then a = max(a, d < 0.62 and q[3] or q[3] // 2) end
    end
    a = floor(a * max(0, 1 - floor(y / 64) / 9.5))
    if a > 3 then img:drawPixel(x, y, alpha(T[6], a)) end
  end end
  save("rays", {{"rays", img}}, W, H)
end

-- PROPS --------------------------------------------------------------------------------------------------------------------------------
if want("props") then
  local W, H = 768, 480
  local all, slices, px, py, row = new(W, H), {}, 1, 1, 0
  local function add(id, w, h, line, draw)
    if px + w + 1 > W then px = 1; py = py + row + 1; row = 0 end
    assert(py + h <= H, "sheet full at " .. id)
    local im, gr = new(w, h), new(w, h)
    L.seed(#id * 13 + w)
    draw(im, gr)
    if line then L.outline(im, INK) end
    im:drawImage(gr, Point(0, 0))
    all:drawImage(im, Point(px, py)); slices["gh-" .. id] = {px, py, w, h}
    px = px + w + 1; row = max(row, h)
  end
  local function rusty(im, salt, level, ramp) for y = 0, im.height - 1 do for x = 0, im.width - 1 do if L.solid(im, x, y) and im:getPixel(x, y) ~= INK then local n = L.noise(x, y, 7, salt) * 0.6 + L.noise(x, y, 3, salt + 1) * 0.4; if n > level then im:drawPixel(x, y, RU[n > level + 0.08 and 4 or 3]) end end end end end
  local function pot(im, x, y, w, h) L.poly(im, {{x, y - h}, {x + w, y - h}, {x + w - 2, y}, {x + 2, y}}, function(_, _, t) return t < 0.25 and RU[5] or t > 0.75 and RU[2] or t > 0.5 and RU[3] or RU[4] end); L.rect(im, x - 1, y - h, w + 2, 3, RU[4]); L.rect(im, x - 1, y - h, w + 2, 1, RU[5]); L.rect(im, x, y - h + 3, w, 1, RU[2]) end

  -- Partition: x 53, rows 7-16. Iron frame, frosted panes, the shutter's box at its foot
  add("partition", 32, 288, false, function(im, gr)
    for y = 0, 287 do for x = 0, 31 do
      local v = y % 44
      local n = L.noise(x, y, 11, 181) * 0.6 + L.noise(x, y, 4, 182) * 0.4
      local c = v < 4 and (v == 0 and SE[5] or v == 3 and INK or S[5]) or (n > 0.6 and S[7] or n > 0.36 and T[5] or SE[5])
      if v >= 4 and (x + y) % 38 < 5 then c = T[6] end
      if v > 34 and n > 0.5 then c = M[4] end
      if x == 15 or x == 16 then c = x == 15 and S[6] or S[4] end
      if x < 6 or x > 25 then local k = x < 6 and x or x - 26; c = k == 0 and SE[5] or k == 5 and S[3] or k < 3 and S[6] or S[5]; if n > 0.62 then c = RU[3] end end
      if y > 258 then c = y == 259 and SE[5] or y == 260 and S[5] or y > 285 and INK or (y % 7 == 0) and S[2] or S[4]; if n > 0.6 then c = RU[2] end end
      if x == 0 or x == 31 then c = INK end
      L.px(im, x, y, c)
    end end
    for _ = 1, 9 do ivy(gr, L.irnd(2, 29), L.irnd(0, 90), L.irnd(24, 110), NEAR, true) end
  end)
  -- Lifts: a planter on two chains
  add("planter", 64, 62, false, function(im, gr)
    local b = new(64, 62)
    L.rect(b, 0, 0, 64, 5, CO[5]); L.rect(b, 0, 0, 64, 1, CO[6]); L.rect(b, 0, 4, 64, 1, CO[2]); for _, x in ipairs{21, 43} do L.rect(b, x, 1, 1, 4, CO[2]) end
    for y = 5, 23 do local i = floor((y - 5) * 0.22); for x = 2 + i, 61 - i do local n = L.noise(x, y, 8, 183); L.px(b, x, y, (x - 2) % 12 == 0 and CO[1] or y == 5 and INK or y > 20 and CO[2] or x > 46 and CO[2] or n > 0.62 and CO[4] or CO[3]) end end
    for _, x in ipairs{6, 55} do L.rect(b, x, 0, 3, 23, S[4]); L.rect(b, x, 0, 1, 23, S[6]) end; L.rect(b, 5, 15, 54, 2, S[4]); L.rect(b, 5, 15, 54, 1, S[6])
    for x = 0, 63 do L.px(b, x, 24, L.solid(b, x, 23) and INK or 0) end
    L.rect(b, 0, 0, 1, 5, INK); L.rect(b, 63, 0, 1, 5, INK)
    im:drawImage(b, Point(0, 0))
    for _, q in ipairs{{4,34},{12,20},{19,46},{27,26},{34,38},{41,18},{49,50},{57,28},{61,20}} do ivy(gr, q[1], 6, min(q[2], 54), NEAR, true) end
    for x = 1, 62 do if L.noise(x, 0, 5, 184) > 0.48 then L.px(gr, x, 5, M[4]); L.px(gr, x, 6, M[4]); L.px(gr, x, 7, M[3]) end end
  end)
  add("chain", 64, 32, false, function(im) for _, x in ipairs{7, 56} do for y = 0, 31 do local v = y % 8; if v < 5 then L.px(im, x - 1, y, S[6]); L.px(im, x + 1, y, S[4]); if v == 0 or v == 4 then L.px(im, x, y, S[5]) end else L.px(im, x, y, S[7]) end; L.px(im, x - 2, y, v < 5 and INK or 0); L.px(im, x + 2, y, v < 5 and INK or 0) end end end)
  -- Trapdoor in the cellar floor and the shelves under it
  add("hatch", 64, 14, false, function(im)
    L.rect(im, 0, 0, 64, 9, CO[4]); for x = 0, 63 do L.px(im, x, 0, CO[6]); if L.noise(x, 0, 7, 185) > 0.5 then L.px(im, x, 3, CO[3]); L.px(im, x, 6, CO[3]) end end
    for x = 0, 63, 13 do L.rect(im, x, 0, 1, 9, CO[1]) end; L.rect(im, 0, 8, 64, 1, CO[2]); L.rect(im, 0, 9, 64, 1, INK)
    for _, x in ipairs{8, 50} do bevel(im, x, 0, 6, 9, S[4], S[6], S[2]) end; L.rect(im, 28, 1, 8, 2, S[6]); L.rect(im, 29, 2, 6, 1, INK)
    L.rect(im, 4, 10, 56, 3, CO[2]); L.rect(im, 4, 13, 56, 1, INK)
  end)
  add("shelf", 64, 34, false, function(im)
    L.rect(im, 0, 0, 64, 5, CO[4]); L.rect(im, 0, 0, 64, 1, CO[6]); L.rect(im, 0, 4, 64, 1, CO[2]); L.rect(im, 0, 5, 64, 1, INK); for _, x in ipairs{17, 40} do L.rect(im, x, 1, 1, 4, CO[2]) end
    for _, x in ipairs{4, 56} do L.rect(im, x, 6, 4, 28, CO[3]); L.rect(im, x, 6, 1, 28, CO[5]); L.rect(im, x + 4, 6, 1, 28, INK); for i = 0, 9 do L.rect(im, x == 4 and 9 + 9 - i or 46 + i, 6 + i, 2, 1, CO[3]) end end
  end)
  -- Plant stand: x 57-60 and 66-69, two tiles high. The vent blows through the grid on its open side
  add("stand", 96, 66, false, function(im, gr)
    local b = new(96, 66)
    L.rect(b, 0, 0, 96, 3, SE[5]); L.rect(b, 0, 0, 96, 1, SE[6]); L.rect(b, 0, 3, 96, 1, S[4]); L.rect(b, 0, 4, 96, 5, S[5]); for x = 2, 93, 5 do L.rect(b, x, 5, 3, 3, S[2]) end; L.rect(b, 0, 9, 96, 1, INK)
    for _, x in ipairs{2, 60, 91} do L.rect(b, x, 10, 3, 54, S[5]); L.rect(b, x, 10, 1, 54, S[7]); L.rect(b, x + 3, 10, 1, 54, INK); L.rect(b, x - 2, 63, 8, 2, S[4]); L.rect(b, x - 1, 28, 5, 2, S[6]) end
    for _, q in ipairs{{12,18,1},{51,18,-1},{82,18,-1},{70,18,1}} do disc(b, q[1], q[2], 7, function(x, y, d) if d > 5.2 then return S[5] end end); disc(b, q[1] + q[3] * 2, q[2] + 2, 3, function(x, y, d) if d > 1.4 then return S[5] end end) end
    L.rect(b, 5, 42, 55, 3, S[5]); L.rect(b, 5, 42, 55, 1, S[7]); L.rect(b, 5, 45, 55, 1, INK)
    im:drawImage(b, Point(0, 0))
    pot(im, 9, 42, 13, 11); pot(im, 26, 42, 15, 13); pot(im, 45, 42, 11, 10); pot(im, 12, 65, 17, 15); L.rect(im, 34, 56, 20, 9, CO[4]); L.rect(im, 34, 56, 20, 1, CO[6]); L.rect(im, 34, 60, 20, 1, CO[2])
    fern(gr, 15, 33, 11, 7, NEAR); for k, a in ipairs{155, 120, 88, 58, 26} do blade(gr, 33, 30, a, 15, 3, NEAR, {droop = 1}) end; fern(gr, 50, 34, 8, 6, NEAR); fern(gr, 20, 52, 13, 8, NEAR); fern(gr, 44, 57, 9, 9, NEAR)
    for _, q in ipairs{{1,22},{7,12},{30,14},{58,30},{92,26},{95,16}} do ivy(gr, q[1], 8, q[2], NEAR, true) end
  end)
  -- Gallery: x 60-66 on row 22
  add("gallery", 192, 40, false, function(im, gr)
    L.rect(im, 0, 0, 192, 4, SE[5]); L.rect(im, 0, 0, 192, 1, SE[6]); L.rect(im, 0, 3, 192, 1, S[5]); L.rect(im, 0, 4, 192, 1, INK)
    for x = 0, 191 do local u = x % 24 - 11.5; for y = 0, 13 do local d = sqrt(u * u + (y - 6.5)^2); if (d > 5 and d < 6.8) or abs(u) > 10.4 or (d < 2.2) then L.px(im, x, 5 + y, L.noise(x, y, 6, 186) > 0.62 and RU[3] or (y < 6 and S[6] or S[5])) end end; L.px(im, x, 19, S[6]); L.px(im, x, 20, S[4]); L.px(im, x, 21, INK) end
    for _, q in ipairs{{12, 1}, {179, -1}} do for k = 0, 17 do local x, y = q[1] + q[3 - 1] * k * 1.6, 22 + 17 - floor((k / 17)^0.6 * 17); L.rect(im, x, y, 2, 2, S[5]); L.px(im, x, y, S[7]) end end
    for _, x in ipairs{10, 178} do L.rect(im, x, 5, 5, 35, S[5]); L.rect(im, x, 5, 1, 35, S[7]); L.rect(im, x + 5, 5, 1, 35, INK); L.rect(im, x - 1, 24, 7, 2, S[6]) end
    for _, q in ipairs{{26,18},{40,30},{66,14},{84,26},{98,18},{121,33},{140,16},{160,28},{188,20},{3,24}} do ivy(gr, q[1], 18, min(q[2], 20), NEAR, true) end
    for x = 1, 190 do if L.noise(x, 0, 9, 187) > 0.6 then L.px(gr, x, 4, M[5]); L.px(gr, x, 5, M[4]); L.px(gr, x, 6, M[3]) end end
  end)
  add("column", 20, 98, false, function(im, gr)
    for y = 0, 97 do local w = (y > 88 or y < 3) and 6 or y > 84 and 4 or 2; for i = -w, w do local c = i == -w and S[7] or i == w and INK or i > 0 and S[4] or S[5]; if L.noise(i, y, 5, 188) > 0.68 then c = RU[3] end; L.px(im, 10 + i, y, c) end end
    for y = 6, 90 do local x = 10 + L.round(sin(y / 8) * 3); L.px(gr, x, y, M[4]); if y % 6 == 0 then L.rect(gr, x - 3, y, 3, 2, M[4]); L.px(gr, x - 2, y - 1, M[5]) elseif y % 6 == 3 then L.rect(gr, x + 1, y, 3, 2, M[3]) end end
  end)
  -- Fountain: a stone girl whose jar now pours ivy
  add("fountain", 116, 236, false, function(im, gr)
    local a = new(116, 236)
    local STONE = {S[3], S[4], S[5], S[6], S[7]}
    local function lathe(y0, y1, f) for y = y0, y1 do local w = f((y - y0) / (y1 - y0)); for x = -floor(w), floor(w) do local n = x / max(1, w); local i = L.clamp(floor(4.6 - (n + 0.35)^2 * 2.4 - (n > 0.55 and 1 or 0)), 1, 5); if L.noise(x + 58, y, 7, 189) > 0.66 then i = max(1, i - 1) end; if y == y0 then i = 5 end; if y == y1 then i = 1 end; L.px(a, 58 + x, y, STONE[i]) end end end
    lathe(214, 235, function() return 34 end); lathe(206, 213, function(t) return 24 + t * 8 end); lathe(146, 205, function(t) return 10 + sin(t * pi) * 5 + (t > 0.85 and (t - 0.85) * 60 or 0) + (t < 0.12 and (0.12 - t) * 70 or 0) end)
    lathe(124, 145, function(t) return 54 * sqrt(max(0.02, 1 - t * t * 0.96)) end); lathe(104, 124, function(t) return 13 + t * 3 end)
    L.outline(a, INK)
    local f = new(116, 236)
    -- robe with folds, body, arms round the jar, bowed head
    L.poly(f, {{50,56},{66,56},{70,74},{77,105},{40,105},{47,74}}, function(x, y, t) -- skirt: four heavy folds that widen downwards
      local u = (x - 58) / (8 + (y - 56) * 0.21); local k = sin(u * 7.5 + 1.2 + sin(y / 17) * 0.4)
      return STONE[L.clamp(floor(4.1 - t * 1.9 + (y > 64 and k * 1.1 or 0)), 1, 5)] end)
    for x = 41, 76 do if L.solid(f, x, 104) then L.px(f, x, 103, STONE[4]); L.px(f, x, 104, STONE[2]) end end
    L.limb(f, 58, 38, 58, 47, 9.5, 7.5, STONE, 0.05); L.limb(f, 58, 47, 58, 57, 7, 9, STONE, 0)
    L.rect(f, 51, 49, 15, 3, STONE[2]); L.rect(f, 51, 49, 12, 1, STONE[5]); L.line(f, 62, 52, 65, 68, STONE[5]); L.line(f, 63, 52, 66, 68, STONE[2]) -- girdle
    L.line(f, 52, 34, 62, 44, STONE[2]); L.line(f, 52, 33, 63, 44, STONE[5])
    L.limb(f, 50, 36, 41, 24, 4, 3.4, STONE, 0.05); L.limb(f, 41, 24, 48, 11, 3.2, 2.8, STONE, 0.1)
    L.limb(f, 67, 37, 74, 50, 4, 3.4, STONE, -0.1); L.limb(f, 74, 50, 65, 57, 3.2, 2.8, STONE, -0.05)
    L.limb(f, 58, 31, 58, 27, 3.4, 3.2, STONE, -0.25)
    -- head: hair in a knot, face turned a little to the left
    disc(f, 68, 20, 4.4, function(x, y) return STONE[(x + y < -1) and 4 or (x + y > 2) and 1 or 2] end)
    disc(f, 60, 19, 8.4, function(x, y, d) return STONE[(y < -4 and x < 3) and 4 or (x + y) % 4 == 0 and 1 or x > 3 and 2 or 3] end)
    for y = 16, 28 do local w = y < 23 and 5 or 5 - (y - 22) * 0.55; for x = -floor(w), floor(w) do L.px(f, 57 + x, y, STONE[x > 3 and 3 or x < -3 and 4 or 5]) end end
    L.rect(f, 53, 19, 3, 1, STONE[2]); L.rect(f, 58, 19, 3, 1, STONE[2]); L.rect(f, 53, 20, 3, 1, STONE[4]); L.rect(f, 58, 20, 3, 1, STONE[4]); L.rect(f, 56, 20, 1, 3, STONE[3]); L.rect(f, 55, 25, 3, 1, STONE[2])
    L.outline(f, INK)
    local j = new(116, 236)
    L.limb(j, 50, 10, 34, 5, 8.5, 6, STONE, 0.04, function(t, s, i) if t > 0.42 and t < 0.52 then return STONE[max(1, i - 1)] end end); L.limb(j, 33, 5, 29, 4, 3.4, 5.4, STONE, 0.1)
    L.outline(j, INK)
    a:drawImage(f, Point(0, 0)); a:drawImage(j, Point(0, 0)); im:drawImage(a, Point(0, 0))
    for _, q in ipairs{{24,4,60},{26,6,96},{29,6,42},{22,6,30},{31,8,74}} do ivy(gr, q[1], q[2], q[3], NEAR, true) end
    for x = 6, 108, 8 do clump(gr, x, 122 + (x // 8) % 3, 8, 5, NEAR, 12) end
    for _, q in ipairs{{6,40},{14,26},{22,52},{37,20},{78,22},{88,48},{97,30},{106,42},{110,18}} do ivy(gr, q[1], 126, q[2], NEAR, true) end
    fern(gr, 18, 118, 15, 7, NEAR); fern(gr, 96, 118, 17, 7, NEAR); clump(gr, 40, 208, 14, 6, NEAR, 20); clump(gr, 80, 211, 12, 5, NEAR, 16)
    for _, q in ipairs{{62,64,8},{52,84,7},{66,40,5}} do for i = 0, q[3] do L.rect(gr, q[1] + i // 2, q[2] + i, 3, 1, M[i < 3 and 4 or 3]) end end
L.rect(gr, 61, 7, 6, 3, T[4]); L.rect(gr, 66, 5, 3, 3, T[4]); L.px(gr, 69, 6, GL[1]); L.px(gr, 68, 5, INK); L.rect(gr, 58, 8, 3, 1, T[3]); L.rect(gr, 62, 7, 3, 1, T[5]); L.px(gr, 64, 10, INK) -- a bird
  end)
  -- Water plants: thin and low, nothing to stand on
  for k, q in ipairs{{46, 1}, {30, 0}, {62, 2}} do add("lily" .. (k - 1), q[1], 14, false, function(im)
    local n = q[1]
    for i = 0, q[2] do local cx = q[2] == 0 and n / 2 or 11 + i * (n - 22) / max(1, q[2]); local r = 9 + (i + k) % 3; local y = 10 + (i % 2)
      for x = -r, r do local h = sqrt(1 - (x / r)^2) * 1.8; for j = -floor(h), floor(h) do if not (x > 2 and x < 5 and j <= 0) then L.px(im, cx + x, y + j, j < 0 and M[5] or x > r * 0.3 and M[3] or M[4]) end end; L.px(im, cx + x, y + floor(h) + 1, T[1]) end
      if i % 2 == 0 and k ~= 2 then for a = 20, 160, 28 do L.line(im, cx - 3, y - 2, cx - 3 + L.round(cos(rad(a)) * 5), y - 2 - L.round(sin(rad(a)) * 5), a % 56 == 20 and SE[6] or SE[5]) end; L.px(im, cx - 3, y - 3, GL[2]); L.px(im, cx - 3, y - 4, GL[1]) end
    end
  end) end
  add("reeds", 60, 74, false, function(_, gr) for i = 0, 17 do local x, h = 4 + i * 3 + L.irnd(-1, 1), L.irnd(30, 66); local b = (L.rnd() - 0.5) * 16; for s = 0, h do local t = s / h; L.px(gr, x + b * t * t, 73 - s, t > 0.7 and M[5] or i % 3 == 0 and M[4] or M[3]); if t < 0.6 then L.px(gr, x + b * t * t + 1, 73 - s, M[2]) end end; if i % 4 == 1 then L.rect(gr, x + b - 1, 73 - h - 7, 3, 9, CO[3]); L.rect(gr, x + b - 1, 73 - h - 7, 1, 9, CO[5]) end end end)
  -- Balustrade of the terrace
  add("balustrade", 122, 38, true, function(im)
    L.rect(im, 1, 2, 120, 5, S[6]); L.rect(im, 1, 2, 120, 1, SE[5]); L.rect(im, 1, 6, 120, 1, S[4]); L.rect(im, 1, 32, 120, 5, S[5]); L.rect(im, 1, 32, 120, 1, S[7])
    for x = 13, 108, 9 do if x ~= 58 and x ~= 85 then for y = 7, 31 do local t = (y - 7) / 24; local w = t < 0.12 and 2.5 or 1.2 + sin(min(1, t * 1.05) * pi) * 2 + (t > 0.5 and 0.7 or 0); for i = -floor(w), floor(w) do L.px(im, x + i, y, i == -floor(w) and S[7] or i > 0 and S[4] or S[6]) end end end end
    for _, x in ipairs{1, 57, 111} do bevel(im, x, 1, 10, 36, S[5], SE[5], S[3]); L.rect(im, x, 1, 1, 36, S[7]); L.rect(im, x + 3, 9, 4, 20, S[4]) end
    for x = 0, 121 do for y = 0, 37 do if L.solid(im, x, y) and L.noise(x, y, 8, 190) > 0.7 then im:drawPixel(x, y, M[y < 8 and 4 or 3]) end end end
  end)
  -- Small things
  add("barrow", 62, 36, true, function(im, gr)
    L.poly(im, {{10,10},{48,10},{42,25},{20,25}}, function(x, y, t) return y < 12 and T[4] or L.noise(x, y, 7, 191) > 0.58 and RU[3] or t > 0.7 and T[2] or T[3] end); L.line(im, 40, 20, 60, 13, CO[5]); L.line(im, 40, 21, 60, 14, CO[4]); L.line(im, 40, 24, 46, 34, S[5]); L.line(im, 41, 24, 47, 34, S[4])
    disc(im, 13, 27, 7.4, function(x, y, d) return d > 5 and S[2] or d < 1.6 and S[6] or (abs(x) < 1 or abs(y) < 1) and S[5] or nil end)
    fern(gr, 24, 11, 12, 7, NEAR); fern(gr, 37, 11, 10, 7, NEAR); clump(gr, 30, 9, 13, 4, NEAR, 26)
  end)
  add("can", 30, 25, true, function(im) L.poly(im, {{8,9},{21,9},{22,24},{7,24}}, function(x, y, t) return y == 9 and T[5] or t < 0.2 and T[4] or t > 0.7 and T[2] or L.noise(x, y, 6, 192) > 0.62 and RU[3] or T[3] end); L.line(im, 7, 20, 2, 9, T[4]); L.line(im, 7, 21, 2, 10, T[2]); L.rect(im, 0, 7, 5, 3, T[4]); disc(im, 20, 13, 7, function(x, _, d) if d > 5.4 and x > 0 then return T[4] end end) end)
  add("pots", 58, 34, true, function(im, gr) pot(im, 4, 33, 17, 15); pot(im, 25, 33, 15, 13); pot(im, 27, 21, 11, 9); L.poly(im, {{42,33},{44,24},{56,22},{57,33}}, function(_, y, t) return y < 25 and RU[5] or t > 0.6 and RU[2] or RU[3] end); disc(im, 49, 27, 3.4, INK); for k, a in ipairs{160, 128, 96, 62, 30} do blade(gr, 12, 19, a, 17, 3, k % 2 == 0 and LIT or NEAR, {droop = 1}) end end)
  add("lamp", 26, 44, false, function(im) L.rect(im, 12, 0, 2, 20, S[3]); L.rect(im, 12, 0, 1, 20, S[5]); L.poly(im, {{8,20},{18,20},{24,30},{2,30}}, function(_, y, t) return y == 20 and T[5] or t < 0.3 and T[4] or t > 0.7 and T[2] or T[3] end); L.rect(im, 1, 30, 24, 1, INK); L.rect(im, 9, 31, 8, 4, GL[2]); L.rect(im, 10, 35, 6, 2, GL[1]); for _, x in ipairs{7, 18} do L.rect(im, x, 31, 1, 7, S[4]) end; L.rect(im, 7, 38, 12, 1, S[4]) end)
  add("bigleaf", 120, 92, false, function(im, gr) for k, a in ipairs{168, 16, 148, 34, 124, 56, 92} do blade(gr, 60, 91, a, 58 + k % 3 * 9, 9, k > 5 and LIT or NEAR, {droop = 1.2, split = 0.34, salt = k * 5}) end end)
  add("canopy", 260, 92, false, function(im, gr) -- where the tree went through the roof
    for _, q in ipairs{{40,56,38,18},{90,42,52,28},{150,38,60,30},{210,52,46,22},{128,64,90,18}} do clump(gr, q[1], q[2], q[3], q[4], NEAR) end; clump(gr, 130, 22, 60, 14, LIT, 90)
    for _ = 1, 14 do ivy(gr, L.irnd(14, 246), 66, L.irnd(8, 24), NEAR, true) end
    for _, q in ipairs{{20,40,-30},{240,38,28}} do L.poly(im, {{q[1],q[2]},{q[1]+q[3],q[2]-14},{q[1]+q[3]*0.6,q[2]+8}}, function(x, y) return (x + y) % 9 < 3 and T[6] or T[5] end) end
    L.outline(im, S[3])
  end)
  -- Crates of this area: a slatted seed box and a big terracotta pot, both with the gear that means "break me"
  local function gear(im, cx, cy, r, c) for y = -r - 2, r + 2 do for x = -r - 2, r + 2 do local d, t = sqrt(x * x + y * y), math.atan(y, x); if (d < r or (d < r + 1.7 and cos(t * 6) > 0)) and d > r * 0.42 then L.px(im, cx + x, cy + y, c) end end end end
  add("seedbox", 34, 38, true, function(im, gr) for i = 0, 3 do bevel(im, 2, 11 + i * 7, 30, 6, CO[4], CO[6], CO[3]); L.rect(im, 2, 17 + i * 7, 30, 1, CO[1]) end; for _, x in ipairs{2, 28} do bevel(im, x, 10, 4, 28, CO[5], CO[6], CO[2]) end; gear(im, 17, 24, 5, T[5]); for k, a in ipairs{155, 122, 90, 60, 28} do blade(gr, 17, 11, a, 12, 2.6, k % 2 == 0 and LIT or NEAR, {droop = 1}) end end)
  add("bigpot", 34, 36, true, function(im, gr) pot(im, 4, 35, 26, 26); L.rect(im, 3, 9, 28, 5, RU[4]); L.rect(im, 3, 9, 28, 1, RU[5]); L.rect(im, 24, 10, 7, 4, RU[3]); L.rect(im, 4, 14, 26, 1, RU[2]); gear(im, 17, 24, 5, SE[5]); fern(gr, 17, 10, 10, 9, NEAR) end)
  save("props", {{"props", all}}, W, H, slices)
end
