-- Draws the four story pictures that open the game: the sea comes, the machine sets to work, it never stops, it takes the pump.
-- Each is a back layer and a front layer (f), 940 x 360. Everybody sees the middle 640 (x 150 to 789); the text covers y 284 to 359.
-- pieces: tale-1 tale-1f tale-2 tale-2f tale-3 tale-3f tale-4 tale-4f
-- NOTE: running this again overwrites hand edits made in those files.
local ROOT, ONLY = app.params.root, app.params.only or ""
local L = dofile(ROOT .. "/art/scripts/lib.lua")
local R, INK = L.ramp, L.INK
local S, M, RU, TE, CO, RE, SE, DU, GL = R.stone, R.moss, R.rust, R.teal, R.coat, R.red, R.steel, R.dusk, R.glow
local px, rect, line, noise, irnd, rnd, lerp, clamp, round = L.px, L.rect, L.line, L.noise, L.irnd, L.rnd, L.lerp, L.clamp, L.round
local floor, ceil, abs, max, min, sin, cos, sqrt, pi = math.floor, math.ceil, math.abs, math.max, math.min, math.sin, math.cos, math.sqrt, math.pi
local W, H = 940, 360
local function new(w, h) return Image(w or W, h or H, ColorMode.RGB) end
local function want(n) return ONLY == "" or ONLY == "tale-" .. n end
local function save(name, layers) L.save(ROOT, "tale-" .. name, layers, W, H) end

-- Helpers -----------------------------------------------------------------------------------------------------------
local function n2(x, y, c, salt) return noise(x, y, c, salt) * 0.65 + noise(x, y, c * 0.4, salt + 1) * 0.35 end
local function check(x, y) return (x + y) % 2 == 0 end
local function poly(im, pts, c) L.poly(im, pts, type(c) == "function" and c or function() return c end) end
local function solid(im, x, y) return L.solid(im, x, y) end
-- Rotated box centred on (cx, cy), angle clockwise. fn(u, v) gets px from its top left corner.
local function rbox(im, cx, cy, ang, w, h, fn)
  local ca, sa, r = cos(math.rad(ang)), sin(math.rad(ang)), ceil(sqrt(w * w + h * h) / 2) + 1
  for y = floor(cy - r), ceil(cy + r) do for x = floor(cx - r), ceil(cx + r) do
    local dx, dy = x + 0.5 - cx, y + 0.5 - cy
    local u, v = dx * ca + dy * sa + w / 2, -dx * sa + dy * ca + h / 2
    if u >= 0 and u < w and v >= 0 and v < h then local c = fn(floor(u), floor(v)); if c then px(im, x, y, c) end end
  end end
end
local function disc(im, cx, cy, r, fn)
  for y = floor(cy - r), ceil(cy + r) do for x = floor(cx - r), ceil(cx + r) do
    local dx, dy = x + 0.5 - cx, y + 0.5 - cy; local d = sqrt(dx * dx + dy * dy)
    if d < r then local c = type(fn) == "function" and fn(d, dx, dy) or fn; if c then px(im, x, y, c) end end
  end end
end
-- One part of something: drawn on its own, with a dark outline, then laid on the picture.
local function part(im, fn, edge)
  local q = new(im.width, im.height)
  fn(q)
  if edge ~= false then L.outline(q, edge or INK) end
  im:drawImage(q, Point(0, 0))
end
local FONT = { -- 5 px high
  A={".1.","1.1","111","1.1","1.1"}, B={"11.","1.1","11.","1.1","11."}, C={"111","1..","1..","1..","111"}, D={"11.","1.1","1.1","1.1","11."}, E={"111","1..","11.","1..","111"}, F={"111","1..","11.","1..","1.."},
  G={"111","1..","1.1","1.1","111"}, H={"1.1","1.1","111","1.1","1.1"}, I={"1","1","1","1","1"}, K={"1.1","1.1","11.","1.1","1.1"}, L={"1..","1..","1..","1..","111"}, M={"1...1","11.11","1.1.1","1...1","1...1"},
  N={"1..1","11.1","1.11","1..1","1..1"}, O={"111","1.1","1.1","1.1","111"}, P={"111","1.1","111","1..","1.."}, R={"11.","1.1","11.","1.1","1.1"}, S={"111","1..","111","..1","111"}, T={"111",".1.",".1.",".1.",".1."},
  U={"1.1","1.1","1.1","1.1","111"}, V={"1.1","1.1","1.1","1.1",".1."}, W={"1...1","1...1","1.1.1","11.11","1...1"}, X={"1.1","1.1",".1.","1.1","1.1"}, Y={"1.1","1.1",".1.",".1.",".1."},
  ["0"]={"111","1.1","1.1","1.1","111"}, ["1"]={".1","11",".1",".1",".1"}, ["2"]={"111","..1","111","1..","111"}, ["3"]={"111","..1","111","..1","111"}, ["4"]={"1.1","1.1","111","..1","..1"}, ["5"]={"111","1..","111","..1","111"},
  ["6"]={"111","1..","111","1.1","111"}, ["7"]={"111","..1",".1.",".1.",".1."}, ["8"]={"111","1.1","111","1.1","111"}, ["9"]={"111","1.1","111","..1","111"}, ["-"]={"...","...","111","...","..."}, ["/"]={"..1","..1",".1.","1..","1.."},
}
local function text(im, str, x, y, k, c)
  for ch in str:gmatch(".") do
    local g = FONT[ch]
    if g then for j, r in ipairs(g) do for i = 1, #r do if r:sub(i, i) == "1" then rect(im, x + (i - 1) * k, y + (j - 1) * k, k, k, c) end end end; x = x + #g[1] * k + k else x = x + 2 * k end
  end
  return x
end
-- Water without loose specks: every stroke is at least three px long.
local function calm(im, y0)
  for _ = 1, 2 do for y = y0, H - 1 do for x = 1, W - 4 do
    local a, b = L.at(im, x - 1, y), L.at(im, x, y)
    if a ~= b and app.pixelColor.rgbaA(b) > 0 and app.pixelColor.rgbaA(a) > 0 then
      if L.at(im, x + 1, y) ~= b then im:drawPixel(x, y, a) elseif L.at(im, x + 2, y) ~= b then im:drawPixel(x, y, a); im:drawPixel(x + 1, y, a) end
    end
  end end end
end

-- 1. THE SEA CAME ------------------------------------------------------------------------------------------------------
-- A drowned street at dusk, looking west. All depth runs to one point, where the light is.
local VX, HZ = 548, 170
if want("1") then
  local FO, EYE, WALL = 400, 3.6, 16 -- lens, eye over the water, half the width of the street (metres)
  local FLIP = 1                     -- -1 draws the mirror image under the water line
  local function sx(s, a, z) return VX + s * a * FO / z end
  local function sy(Y, z) return HZ + (EYE - Y * FLIP) * FO / z end
  -- s: -1 left side, 1 right side. a: metres from the middle of the street. z: metres away. Y: metres above the water.
  local function wq(im, s, a, z0, z1, Y0, Y1, c) -- piece of a wall that runs along the street
    local x0, x1 = sx(s, a, z0), sx(s, a, z1)
    if x0 > x1 then x0, x1 = x1, x0 end
    x0 = round(x0); x1 = max(round(x1), x0 + 1)
    for x = max(0, x0), min(W - 1, x1 - 1) do
      local k = abs(x + 0.5 - VX) / a
      local ya, yb = HZ + (EYE - Y1 * FLIP) * k, HZ + (EYE - Y0 * FLIP) * k
      if ya > yb then ya, yb = yb, ya end
      ya = round(ya); yb = max(round(yb), ya + 1)
      for y = max(0, ya), min(H - 1, yb - 1) do
        local col = c
        if type(c) == "function" then col = c(x, y, FO / k, (EYE - (y + 0.5 - HZ) / k) * FLIP) end
        if col then im:drawPixel(x, y, col) end
      end
    end
  end
  local function fq(im, s, a0, a1, Y0, Y1, z, c) -- piece of a wall that faces us
    local xa, xb, ya, yb = sx(s, a0, z), sx(s, a1, z), sy(Y1, z), sy(Y0, z)
    if xa > xb then xa, xb = xb, xa end
    if ya > yb then ya, yb = yb, ya end
    xa, ya = round(xa), round(ya); xb, yb = max(round(xb), xa + 1), max(round(yb), ya + 1)
    local k = FO / z
    for y = max(0, ya), min(H - 1, yb - 1) do for x = max(0, xa), min(W - 1, xb - 1) do
      local col = c
      if type(c) == "function" then col = c(x, y, (x + 0.5 - VX) * s / k, (EYE - (y + 0.5 - HZ) / k) * FLIP) end
      if col then im:drawPixel(x, y, col) end
    end end
  end
  local function hq(im, s, a0, a1, Y, z0, z1, c) -- something level: a ledge from above or below
    local e = EYE - Y * FLIP
    if abs(e) < 0.02 then return end
    local ya, yb = HZ + e * FO / z0, HZ + e * FO / z1
    if ya > yb then ya, yb = yb, ya end
    for y = max(0, round(ya)), min(H - 1, round(yb) - 1) do
      local k = (y + 0.5 - HZ) / e
      local xa, xb = VX + s * a0 * k, VX + s * a1 * k
      if xa > xb then xa, xb = xb, xa end
      for x = max(0, round(xa)), min(W - 1, round(xb) - 1) do
        local col = c
        if type(c) == "function" then col = c(x, y, FO / k, (x + 0.5 - VX) * s / k) end
        if col then im:drawPixel(x, y, col) end
      end
    end
  end
  local function box(im, s, a0, a1, Y0, Y1, z0, z1, cf, cs, ch) -- a0 < a1. Colours: towards us, towards the street, level
    if Y1 * FLIP < EYE then hq(im, s, a0, a1, Y1, z0, z1, ch) end
    if Y0 * FLIP > EYE then hq(im, s, a0, a1, Y0, z0, z1, ch) end
    if a0 > 0.01 then wq(im, s, a0, z0, z1, Y0, Y1, cs) end
    fq(im, s, a0, a1, Y0, Y1, z0, cf)
  end
  local function pt(s, a, Y, z) return { sx(s, a, z), sy(Y, z) } end
  local function bar(im, p, q, c) line(im, round(p[1]), round(p[2]), round(q[1]), round(q[2]), c) end
  local function z(o) return FO * WALL / o end -- how far away a wall is that stands o px from the middle

  local function rail(im, s, z0, z1, Y, t, gap) -- iron balcony
    local d = WALL - 1.15
    box(im, s, d, WALL, Y - 0.24, Y, z0, z1, t[1], t[5], t[1])
    local function bars(x, y, u, v) local h = v - Y; if h > 0.9 or h < 0.1 then return t[4] end; if floor(u / gap) % 2 == 0 or (h > 0.62 and h < 0.72) then return t[1] end end
    fq(im, s, d, WALL, Y, Y + 1, z0, bars)
    wq(im, s, d, z0, z1, Y, Y + 1, bars)
    wq(im, s, d, z0, z1, Y + 0.94, Y + 1.04, t[5])
  end
  -- One house front. t: tones { gap, shade, wall, light, rim }
  local function house(im, h)
    local s, z0, z1, t = h.s, z(h.o0), z(h.o1), h.t
    local top, big = h.top, h.o0 > 130
    for i = #(h.chim or {}), 1, -1 do -- chimneys and their pots
      local c, w = h.chim[i], WALL + (h.roof and 2.2 or 1.6)
      box(im, s, w, w + 1.2, top - 1, top + c[2], z0 + c[1], z0 + c[1] + 1.4, t[2], t[3], t[1])
      wq(im, s, w - 0.1, z0 + c[1] - 0.1, z0 + c[1] + 1.5, top + c[2] - 0.35, top + c[2], t[4]); fq(im, s, w - 0.1, w + 1.3, top + c[2] - 0.35, top + c[2], z0 + c[1], t[3])
      for q = 0, 1 do box(im, s, w + 0.15 + q * 0.6, w + 0.45 + q * 0.6, top + c[2], top + c[2] + 0.8, z0 + c[1] + 0.3, z0 + c[1] + 0.6, t[1], t[2], t[1]) end
    end
    if h.back then
      fq(im, s, WALL, WALL + h.back, -1.4, top, z0, function(x, y, a, Y)
        if h.roof and Y > top - 0.3 then return t[1] end
        return Y < 0.7 + noise(x, 3, 9, 5) * 0.5 and t[1] or t[2]
      end)
      if h.roof then poly(im, { pt(s, WALL, top, z0), pt(s, WALL + h.roof * 0.5, top + h.roof, z0), pt(s, WALL + h.back, top + h.roof, z0), pt(s, WALL + h.back, top, z0) }, t[1]) end
    end
    wq(im, s, WALL, z0, z1, -1.4, top, function(x, y, zz, Y)
      if Y < 0.55 + noise(zz * 3, 1, 5, 5) * 0.6 then return t[2] end -- how high the tide goes
      if big and n2(zz * 9, Y * 9, 26, h.salt) > 0.68 then return t[2] end
      return t[3]
    end)
    local fl, bay = h.fl or 3.7, (z1 - z0) / h.bays
    local ww, wh = h.ww or 0.42, h.wh or 0.62
    for f = 0, floor((top + 1) / fl) do
      local Y0 = f * fl - 1.2
      if Y0 + fl < top + 0.6 then wq(im, s, WALL - 0.12, z0, z1, Y0 + fl - 0.42, Y0 + fl - 0.2, t[4]) end
      for b = h.bays - 1, 0, -1 do
        local a0, a1 = z0 + (b + 0.5 - ww / 2) * bay, z0 + (b + 0.5 + ww / 2) * bay
        local wy0, wy1 = Y0 + fl * 0.16, Y0 + fl * (0.16 + wh)
        if wy1 < top - 0.5 then
          local id = noise(b * 3 + h.salt, f * 5, 1, h.salt)
          if big then
            local am = (a0 + a1) / 2
            wq(im, s, WALL - 0.02, a0 - 0.16, a1 + 0.16, wy0 - 0.1, wy1 + 0.18, t[4])
            wq(im, s, WALL, a0, a1, wy0, wy1, t[1])
            if id > 0.35 and id < 0.8 then -- frame, glass, a piece of sky in it
              if id > 0.6 then wq(im, s, WALL, am, a1, wy0 + 1, wy1 - 0.1, function(x, y) return (x * 2 + y) % 17 < 7 and t[4] or t[2] end) end
              wq(im, s, WALL, am - 0.04, am + 0.06, wy0, wy1, t[3]); wq(im, s, WALL, a0, a1, wy1 - 0.78, wy1 - 0.68, t[3])
            end
            fq(im, s, WALL, WALL + 0.32, wy0, wy1, a1, t[2])
            if h.shut and id > 0.16 then
              local function slat(x, y, zz, Y) return floor(Y * 7) % 2 == 0 and h.shut[1] or h.shut[2] end
              local w = (a1 - a0) * 0.5
              if id < 0.36 then wq(im, s, WALL - 0.05, a0, a1, wy0, wy1, slat); wq(im, s, WALL - 0.05, am - 0.03, am + 0.05, wy0, wy1, t[1])
              else wq(im, s, WALL - 0.08, a0 - w, a0 - 0.05, wy0, wy1, slat); if id < 0.86 then wq(im, s, WALL - 0.08, a1 + 0.05, a1 + w, wy0, wy1, slat) end end
            end
            box(im, s, WALL - 0.3, WALL, wy0 - 0.3, wy0 - 0.08, a0 - 0.3, a1 + 0.3, t[2], t[4], t[4])
            if h.hood then box(im, s, WALL - 0.34, WALL, wy1 + 0.24, wy1 + 0.5, a0 - 0.3, a1 + 0.3, t[2], t[4], t[1]) end
          else wq(im, s, WALL, a0, a1, wy0, wy1, id > 0.8 and t[5] or t[1]) end
        end
      end
      if h.balcony then for _, q in ipairs(h.balcony) do if q[1] == f then rail(im, s, z0 + (q[2] + 0.1) * bay, z0 + (q[3] + 0.9) * bay, Y0 + fl * 0.14, t, h.gap or 0.2) end end end
    end
    -- cornice and roof
    box(im, s, WALL - 0.6, WALL, top - 0.5, top + 0.25, z0, z1, t[2], t[4], t[1])
    wq(im, s, WALL - 0.6, z0, z1, top + 0.16, top + 0.3, t[5])
    if h.roof then
      local r = h.roof
      poly(im, { pt(s, WALL, top, z0), pt(s, WALL, top, z1), pt(s, WALL + r * 0.5, top + r, z1), pt(s, WALL + r * 0.5, top + r, z0) }, t[2])
      bar(im, pt(s, WALL + r * 0.5, top + r, z0), pt(s, WALL + r * 0.5, top + r, z1), t[4])
      for b = h.bays - 1, 0, -1 do
        local a0 = z0 + (b + 0.3) * bay
        box(im, s, WALL + 0.1, WALL + r * 0.34, top + 0.3, top + r * 0.8, a0, a0 + bay * 0.4, t[1], t[3], t[1])
        wq(im, s, WALL + 0.1, a0 + bay * 0.08, a0 + bay * 0.3, top + 0.6, top + r * 0.62, t[1])
        wq(im, s, WALL + 0.05, a0 - 0.1, a0 + bay * 0.44, top + r * 0.76, top + r * 0.86, t[4])
      end
    end
    for _, p in ipairs(h.pipes or {}) do wq(im, s, WALL - 0.14, z0 + p, z0 + p + 0.14, -1, top - 0.5, t[4]); wq(im, s, WALL - 0.14, z0 + p + 0.14, z0 + p + 0.3, -1, top - 0.5, t[1]) end
  end
  local T1 = { DU[3], S[5], S[5], CO[4], CO[6] }
  local T2 = { DU[2], DU[2], DU[3], SE[3], CO[5] }
  local T3 = { DU[1], DU[2], SE[2], DU[3], CO[5] }
  local T4 = { INK, DU[1], DU[2], DU[3], CO[4] }
  local T5 = { INK, INK, DU[1], DU[2], DU[3] }
  local GREEN, BLUE = { M[1], M[2] }, { TE[1], S[2] }
  local houses = {
    { s = -1, o0 = 84, o1 = 62, top = 9, bays = 6, t = T1, salt = 3, back = 6 },
    { s = 1, o0 = 86, o1 = 60, top = 7, bays = 6, t = T1, salt = 4, back = 6 },
    { s = -1, o0 = 114, o1 = 84, top = 12, bays = 6, t = T2, salt = 5, roof = 2.6, back = 6, chim = { {3, 5} } },
    { s = 1, o0 = 112, o1 = 86, top = 14, bays = 5, t = T2, salt = 6, back = 6, chim = { {2, 3} } },
    { s = -1, o0 = 164, o1 = 124, top = 16, bays = 5, t = T3, salt = 7, back = 8, chim = { {2, 4}, {8, 3} } },
    { s = 1, o0 = 150, o1 = 120, top = 17, bays = 4, t = T3, salt = 8, roof = 3, back = 8 },
    { s = -1, o0 = 236, o1 = 164, top = 12.5, bays = 5, t = T4, salt = 9, roof = 3.4, back = 12, chim = { {1.5, 6}, {9, 5} }, balcony = { {2, 0, 4} }, gap = 0.3 },
    { s = 1, o0 = 206, o1 = 150, top = 14, bays = 5, t = T4, salt = 10, roof = 3.2, back = 10, chim = { {3, 6} }, balcony = { {1, 1, 3} }, gap = 0.3 },
    { s = -1, o0 = 640, o1 = 262, top = 22, bays = 5, t = T5, salt = 12, shut = GREEN, hood = true, balcony = { {1, 2, 4} }, pipes = { 11 } },
    { s = 1, o0 = 480, o1 = 206, top = 22, bays = 6, t = T5, salt = 12, shut = BLUE, hood = true, balcony = { {2, 2, 4} } },
  }
  local function lamp(im, s, a, zz, h) -- dead street lamp
    local k = FO / zz
    local w = max(1, round(0.2 * k))
    local x, y0, y1 = round(sx(s, a, zz)), round(sy(h, zz)), round(sy(-1, zz))
    if y0 > y1 then y0, y1 = y1, y0 end
    rect(im, x, y0, w, y1 - y0, DU[1]); rect(im, s < 0 and x + w - 1 or x, y0, 1, y1 - y0, k > 9 and CO[4] or CO[5])
    if k > 9 then rect(im, x - 1, round(sy(h * 0.45, zz)), w + 2, 2, DU[1]) end
    local n = round(1.5 * k)
    for i = 0, n do local t = i / n; px(im, x - s * i, round(sy(h + sin(t * pi * 0.72) * 0.62, zz)), DU[1]); if k > 9 then px(im, x - s * i, round(sy(h + sin(t * pi * 0.72) * 0.62, zz)) + FLIP, DU[1]) end end
    local lx, ly = x - s * n, sy(h + 0.45, zz)
    for j = 0, max(2, round(0.62 * k)) do local ww = round((0.12 + j / k * 0.42) * k); rect(im, lx - ww, round(ly) + j * FLIP, ww * 2 + 1, 1, j == max(2, round(0.62 * k)) and CO[5] or DU[1]) end
  end
  local function tram(im) -- half under water, one wheel off the rail
    local a0, a1, z0, z1, top = 4.2, 6.7, 15, 27, 1.95
    local t = new()
    -- roof
    hq(t, 1, a0, a1, top, z0, z1, function(x, y, zz, a) return (a > 5.05 and a < 5.12 or a > 5.8 and a < 5.87) and DU[2] or a < 4.5 and SE[3] or DU[3] end)
    box(t, 1, 4.9, 6.1, top, top + 0.3, 21.5, 24, DU[1], SE[3], S[5]); box(t, 1, 4.9, 6.1, top, top + 0.34, 16.6, 19, DU[1], SE[3], S[5])
    -- side
    wq(t, 1, a0, z0, z1, -1, top, function(x, y, zz, Y)
      local u = (zz - z0) % 1.5
      local door = floor((zz - z0) / 1.5) % 4 == 1
      if Y > 1.78 then return SE[3] elseif Y > 1.5 then return RE[2] end
      if door then return (u < 0.12 or abs(u - 0.75) < 0.07) and INK or Y > 0.3 and Y < 1.4 and DU[1] or RE[2] end
      if Y > 0.66 and Y < 1.42 then if u < 0.16 then return CO[4] end; return (x + y * 2) % 19 < 8 and CO[6] or CO[4] end
      if Y > 0.5 and Y < 0.64 then return CO[6] end
      return Y < 0.12 and RE[1] or RE[3]
    end)
    -- front
    local X0, Y0 = round(sx(1, a0, z0)), round(HZ + (EYE - top) * FO / z0)
    for v = 0, 80 do for u = 0, 66 do
      local cut = ({8, 5, 3, 2, 1, 1})[v + 1] or 0
      if u >= cut and u <= 66 - cut then
        local c = RE[2]
        if v < 2 then c = SE[3] elseif v < 4 then c = RE[1] elseif v < 13 then c = RE[2]
        elseif v < 35 then
          c = CO[2]
          local pane = (u > 3 and u < 16) or (u > 18 and u < 48) or (u > 50 and u < 63)
          if pane and v > 14 and v < 34 then
            c = (u + v) % 44 < 9 and DU[3] or (u + v) % 44 < 12 and TE[1] or DU[1]
            if v == 15 or u == 4 or u == 19 or u == 51 then c = INK end
            if u > 18 and u < 48 and v > 26 and v == 33 - floor(abs(u - 40) * 0.5) then c = INK end
          end
        elseif v < 38 then c = v == 35 and CO[5] or CO[4]
        elseif v > 62 then c = INK end
        if u > 17 and u < 49 and v > 3 and v < 12 then c = INK end
        if u == cut then c = v < 34 and SE[3] or RE[3] elseif u == 66 - cut then c = INK end
        local dd = sqrt((u - 33) ^ 2 + (v - 45) ^ 2)
        if dd < 6.4 then c = dd > 5.2 and INK or dd > 3.8 and SE[4] or (u - 33 + v - 45 < -2) and SE[3] or SE[2] end
        if n2(u, v, 11, 61) > 0.69 and v > 34 and dd > 7 then c = c == RE[2] and RE[1] or CO[3] end
        L.px(t, X0 + u, FLIP > 0 and Y0 + v or round(HZ + (EYE + top) * FO / z0) - v, c)
      end
    end end
    local x = X0 + 19
    for ch in ("HARBOUR"):gmatch(".") do for j, r in ipairs(FONT[ch]) do for i = 1, 3 do if r:sub(i, i) == "1" then L.px(t, x + i - 1, FLIP > 0 and Y0 + 5 + j or round(HZ + (EYE + top) * FO / z0) - 5 - j, CO[5]) end end end; x = x + 4 end
    for X = 600, 730 do -- it leans; the water cuts it off
      local dy = round((X - 690) * 0.07) * FLIP
      local cutY = X < X0 and HZ + EYE * (X + 0.5 - VX) / a0 or HZ + EYE * FO / z0
      for y = HZ, H - 1 do
        local c = L.at(t, X, y - dy)
        if FLIP > 0 and y >= cutY - 1 and app.pixelColor.rgbaA(c) > 0 then c = noise(X, 3, 5, 77) > 0.42 and (X < X0 and CO[6] or SE[3]) or INK end
        if app.pixelColor.rgbaA(c) > 0 and (FLIP < 0 or y < cutY) then px(im, X, y, c) end
      end
    end
  end
  local BOAT = {
    "......................................hhh.....", "................................hhhhhhiiihh...", ".........................hhhhhhhiiiiiiiiihhr..", ".................hhhhhhhhiiiiibbiiiiiihhhrrd..",
    ".........hhhhhhhhiiiiiiiiiiiibbiiihhhhrrrrd...", "....hhhhhiiiiiibbiiiiiiiiiihhhhhhhrrrrrrdd....", "..hhiiiiiiiiiibbiiihhhhhhhhrrrrrrrrrrrddd.....", ".hriiiiiihhhhhhhhhhrrrrrrrrrrrrrrrrdddd.......",
    ".hrrhhhhhrrrrrrrrrrrrrrrrrrrrrdddddd..........", "..drrrrrrrrrrrrrrrrrrrrrdddddd................", "...ddrrrrrrrrrrrrrdddddd......................", ".....ddddddddddddd............................",
  }
  local function boat(im, x, y) -- somebody's, tied to nothing
    local key = { h = CO[6], i = INK, b = CO[4], r = CO[3], d = DU[1] }
    if FLIP > 0 then
      L.stamp(im, BOAT, key, x, y - 11); line(im, x + 15, y - 7, x - 7, y + 3, CO[5]); line(im, x + 15, y - 8, x + 24, y - 12, CO[5]); rect(im, x - 9, y + 3, 3, 2, CO[4])
    else for j, r in ipairs(BOAT) do for i = 1, #r do if j > 2 and r:sub(i, i) ~= "." then for q = 0, 1 do px(im, x + i - 1, y + (12 - j) * 1.5 + q, DU[1]) end end end end end
  end
  local function awning(im, s, z0, z1)
    local n = floor((z1 - z0) / 0.42)
    for i = 0, n - 1 do
      local a, b = z0 + i * 0.42, z0 + (i + 1) * 0.42
      poly(im, { pt(s, WALL, 1.75, a), pt(s, WALL, 1.75, b), pt(s, WALL - 1.5, 0.7, b), pt(s, WALL - 1.5, 0.7, a) }, i % 2 == 0 and RE[2] or CO[4])
      wq(im, s, WALL - 1.5, a, b, 0.4, 0.7, i % 2 == 0 and RE[1] or CO[3])
    end
  end
  local function clock(im) -- it stopped when the water came
    local x, y, r = 322, 128, 10
    if FLIP < 0 then return end
    line(im, 300, y - 12, x, y - 12, INK); line(im, 300, y - 11, x, y - 11, DU[1]); line(im, x, y - 12, x, y - 9, INK)
    for j = -r, r do for i = -r, r do local d = sqrt(i * i + j * j); if d < r + 0.4 then px(im, x + i, y + j, d > r - 1 and INK or d > r - 2.2 and (i > 2 and CO[6] or DU[3]) or d > r - 3.4 and CO[4] or CO[5]) end end end
    for i = 0, 11 do local a = i * pi / 6; px(im, x + round(cos(a) * 6), y + round(sin(a) * 6), CO[2]) end
    line(im, x, y, x - 3, y - 3, INK); line(im, x, y, x + 1, y - 5, INK); px(im, x, y, INK)
  end
  local function street(im)
    awning(im, -1, z(236) + 0.6, z(236) + 4.4); awning(im, -1, z(236) + 5.4, z(236) + 9)
    awning(im, 1, z(206) + 1, z(206) + 5)
    clock(im)
    for _, q in ipairs{ {-1, 11, 82, 4.8}, {1, 11, 84, 4.8}, {-1, 11, 56, 4.8}, {1, 11, 58, 4.8}, {-1, 11, 38, 4.8}, {1, 11, 40, 4.6}, {-1, 11, 25, 4.8} } do lamp(im, q[1], q[2], q[3], q[4]) end
    tram(im)
    boat(im, 484, 236)
  end
  local sky, plain, city, mir = new(), new(), new(), new()
  for y = 0, HZ + 4 do for x = 0, W - 1 do
    local dx, dy = (x - VX) / 2.1, HZ + 6 - y
    local n = noise(x, y * 3.2, 90, 1) * 0.55 + noise(x, y * 3.2, 34, 2) * 0.3 + noise(x, y * 3.2, 14, 3) * 0.15
    local d = sqrt(dx * dx + dy * dy) + (n - 0.5) * 46
    local cuts, cols = { 14, 32, 56, 88, 130, 220 }, { GL[2], CO[6], CO[5], S[6], SE[3], DU[3], DU[2] }
    local i = 1
    while i < 7 and d > cuts[i] do i = i + 1 end
    px(plain, x, y, cols[i])
    if i < 7 and cuts[i] - d < 2.4 and check(x, y) then i = i + 1 end
    px(sky, x, y, cols[i])
  end end
  -- long quiet clouds, lit from below where they face the light
  local function bank(cx, cy, hw, th, salt)
    for x = floor(cx - hw), ceil(cx + hw) do
      local q = (x - cx) / hw
      local env = max(0, 1 - q * q) ^ 0.8
      local lump = noise(x, salt, max(8, hw * 0.16), salt) * 0.7 + noise(x, salt, 7, salt + 1) * 0.25
      local top = th * env * (0.2 + lump)
      local bot = th * 0.3 * env * (noise(x, salt, hw * 0.24, salt + 2) * 0.9 + noise(x, salt, 6, salt + 3) * 0.4)
      if top > 0.8 then
        local ux = (x - VX) / 1.7
        local near = 1 - sqrt(ux * ux + (HZ - cy) ^ 2) / 200 -- 1 at the light
        local reach = near * (1.6 + th * 0.4) * (0.35 + noise(x, salt, 21, salt + 4) * 1.3) -- how deep the light gets in
        if noise(x, salt, 15, salt + 6) < 0.3 then reach = reach * 0.3 end
        for y = round(cy - top), round(cy + bot) do
          local up, dn = y - round(cy - top), round(cy + bot) - y
          local c = DU[2]
          if up < 1 and th > 4 then c = near > 0.45 and CO[4] or DU[3] elseif up < th * 0.34 and noise(x, y * 2.4, 16, salt + 5) > 0.45 then c = DU[3] end
          if dn < reach * 0.36 then c = near > 0.6 and GL[2] or near > 0.4 and CO[6] or RE[4]
          elseif dn < reach * 0.62 then c = near > 0.6 and CO[6] or RE[4]
          elseif dn < reach then c = near > 0.72 and RE[4] or RE[3] end
          if near < 0.12 and c ~= DU[2] then c = DU[3] end
          px(sky, x, y, c); px(plain, x, y, c)
        end
      end
    end
  end
  for _, b in ipairs{ {260, 20, 230, 18, 3}, {735, 44, 250, 24, 5}, {500, 66, 140, 13, 7}, {900, 84, 170, 13, 9}, {110, 84, 190, 14, 11}, {640, 92, 120, 14, 13}, {430, 104, 120, 9, 15}, {790, 120, 120, 7, 17}, {548, 121, 74, 7, 19}, {640, 135, 66, 4, 21}, {470, 140, 60, 4, 23}, {260, 128, 120, 7, 25} } do bank(b[1], b[2], b[3], b[4], b[5]) end
  local CALM = { [T1] = { S[5], S[5], S[5], CO[4], CO[5] }, [T2] = { DU[2], DU[2], DU[3], DU[3], CO[5] }, [T3] = { DU[2], DU[2], DU[2], DU[3], CO[4] }, [T4] = { DU[1], DU[1], DU[2], DU[2], CO[4] }, [T5] = { INK, INK, DU[1], DU[1], DU[2] } }
  for _, h in ipairs(houses) do FLIP = 1; house(city, h); FLIP = -1; h.t = CALM[h.t]; h.shut = nil; house(mir, h) end
  street(mir); FLIP = 1
  local near = new(); street(near)
  -- the last ships, and a light on the far side of the bay
  local far = new()
  local SHIPS = {
    { 488, {
      "..............m........................m......", "..............m........................m......", ".............mmm...ff.......ff.........m......", "..............m....ff.......ff.........m......",
      "..............m....rr.......rr........mmm.....", "..............m....ff.......ff.....hh..m......", "............hhhhhhhffhhhhhhhffhhhhhhwwhm......", "............hwhwhwhwhwhwhwhwhwhwhwhhhhhh......",
      "........hhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhh....", "........hwhwhwhwhwhwhwhwhwhwhwhwhwhwhhhhhh....", "dddddddddddddddddddddddddddddddddddddddddddddd", ".dddddddddddddddddddddddddddddddddddddddddddd.",
      ".ddwdwdwdwdwdwdwdwdwdwdwdwdwdwdwdwdddddddddd..", "..ddddddddddddddddddddddddddddddddddddddddd..." } },
    { 545, { ".........m..........m....", ".........m..ff......m....", ".........m..rr......m....", ".........m..ff..hh..m....", "......hhhhhhffhhhwwhh....", "......hwhwhwhwhwhhhhh....", "ddddddddddddddddddddddddd", ".ddwdwdwdwdwdwdwdwddddd..", "..ddddddddddddddddddddd.." } },
    { 578, { ".....m....m...", ".....m.f..m...", "...hhhhfhhh...", "...hwhwhwhh...", "dddddddddddddd", ".dddddddddddd." } },
    { 598, { "...m...", "...mf..", "..hwh..", "dddddd.", } },
  }
  local key = { m = DU[3], h = DU[2], d = DU[1], w = GL[2], f = DU[2], r = RE[3] }
  for _, q in ipairs(SHIPS) do L.stamp(far, q[2], key, q[1], HZ - #q[2] + 1) end
  for i, q in ipairs{ {508, 156, 44}, {517, 156, 40}, {557, 161, 30}, {585, 165, 14} } do -- smoke, drifting back over the city
    for n = 0, q[3] do
      local t = n / q[3]; local yy = q[2] - 1 - t * 11 - sin(t * 6 + i) * 1.6; local r = 0.4 + t * 3.4
      for j = -ceil(r), ceil(r) do if abs(j) <= r and noise(n + i * 40, j * 3 + i * 9, 7, 71) > 0.2 + t * 0.4 then px(far, q[1] - n * 1.2, yy + j, j < -r * 0.3 and CO[4] or DU[3]); px(far, q[1] - n * 1.2 - 1, yy + j, j < -r * 0.3 and CO[4] or DU[3]) end end
    end
  end
  for x = 480, 620 do px(far, x, HZ + 1, abs(x - VX) < 24 and noise(x, 1, 5, 75) > 0.4 and CO[6] or CO[4]) end
  -- water: the mirror image, broken into long level strokes
  local DIM = { [DU[3]] = DU[2], [DU[2]] = DU[1], [SE[2]] = DU[2], [SE[3]] = DU[3], [S[5]] = DU[3], [CO[6]] = CO[4], [CO[5]] = CO[3], [CO[4]] = CO[3], [RE[3]] = RE[2], [RE[2]] = RE[1], [M[2]] = DU[1], [M[1]] = INK }
  local water = new()
  for y = HZ + 1, H - 1 do
    local d = y - HZ
    local v = 45 * math.log(1 + d * 0.022)
    for x = 0, W - 1 do local wall = HZ + EYE * abs(x + 0.5 - VX) / WALL; if not solid(city, x, y) or y > wall then
      local u = (x - VX) / (7 + d * 0.5) + 400
      local n = noise(u, v, 1, 51) * 0.6 + noise(u * 2.3, v * 1.6, 1, 52) * 0.4
      local yy = y + round((n - 0.5) * (9 + d * 0.8))
      local c = yy > HZ and L.at(mir, x, min(H - 1, yy)) or 0
      if app.pixelColor.rgbaA(c) == 0 then
        c = L.at(plain, x, clamp(2 * HZ - yy, 0, HZ))
        if d < 26 then local f = L.at(far, x, 2 * HZ + 1 - yy); if f == DU[1] or f == DU[2] then c = d < 9 and DU[2] or CO[4] end end
      elseif d > 34 then c = DIM[c] or c end
      if y < wall + 1.6 and abs(x - VX) > 62 then c = noise(x, 2, 7, 53) > 0.36 and (abs(x - VX) < 130 and CO[5] or abs(x - VX) < 250 and SE[3] or DU[3]) or DU[1] end
      px(water, x, y, c)
    end end
  end
  calm(water, HZ + 1)
  save("1", {{"sky", sky}, {"ships", far}, {"city", city}, {"water", water}, {"street", near}})
end

-- in front: the balcony somebody left, with the washing still out
if want("1f") then
  L.seed(5)
  local im = new()
  local function near(x, y) return 1 - sqrt(((x - VX) / 1.5) ^ 2 + (y - HZ) ^ 2) / 230 end
  local function cable(x0, y0, x1, y1, sag, c)
    local last
    for x = x0, x1 do local t = (x - x0) / (x1 - x0); local y = round(lerp(y0, y1, t) + sin(t * pi) * sag); for yy = min(last or y, y), max(last or y, y) do px(im, x, yy, c) end; last = y end
  end
  local function at(x0, y0, x1, y1, sag, x) local t = (x - x0) / (x1 - x0); return round(lerp(y0, y1, t) + sin(t * pi) * sag) end
  cable(0, -44, 766, 62, 15, INK); cable(0, -26, 766, 66, 20, INK); cable(766, 62, 939, 36, 10, INK); cable(766, 66, 939, 50, 10, INK)
  -- gulls wait on the wire
  local GULL = { "....kkc..", "....kkkbb", "...kkkc..", "..kkkkc..", ".gkkkkc..", "ggkkkk...", "gg..k...." }
  for _, q in ipairs{ {437, 1}, {449, 1}, {459, -1}, {512, 1} } do
    local y = at(0, -44, 766, 62, 15, q[1])
    for j, r in ipairs(GULL) do for i = 1, #r do local c = ({ k = DU[1], c = CO[6], b = CO[5], g = INK })[r:sub(i, i)]; if c then px(im, q[1] + (q[2] > 0 and i - 5 or 5 - i), y - 7 + j, c) end end end
  end
  -- lamp post with its lantern
  for y = 60, H - 1 do
    local w = y > 330 and 9 or y > 250 and 6 or y > 110 and 4 or 3
    if y % 92 < 5 then w = w + 2 end
    for i = -w, w do px(im, 766 + i, y, i == -w and (y < 250 and CO[5] or CO[3]) or i == 1 - w and y < 250 and CO[3] or i > w - 2 and DU[2] or INK) end
  end
  for y = 18, 60 do
    local t = (y - 18) / 42; local w = round(lerp(17, 9, t))
    for i = -w, w do
      local c = DU[2]
      if i < -w * 0.45 then c = (y + i) % 23 < 9 and CO[5] or DU[3] elseif i > w * 0.45 then c = DU[1] elseif (y + i * 2) % 31 < 5 then c = DU[3] end
      if abs(i) > w - 2 or abs(abs(i) - floor(w * 0.45)) < 1 or y > 57 then c = INK end
      if i == -w then c = CO[6] end
      px(im, 766 + i, y, c)
    end
  end
  for y = 4, 18 do local w = y < 9 and 2 or 3 + (y - 9) * 2; for i = -w, w do px(im, 766 + i, y, (i == -w) and CO[6] or (i < -w * 0.3 and y > 9) and DU[2] or INK) end end
  rect(im, 750, 74, 33, 3, INK); rect(im, 750, 74, 33, 1, CO[4]); rect(im, 748, 73, 3, 5, INK); rect(im, 782, 73, 3, 5, INK)

  -- washing: a shirt, a child's dress, one sock
  local x0, y0, x1, y1, sag = -40, 92, 431, 152, 26
  local function cloth(x, w, h, fn) -- hangs from the line, blown a little towards us
    local top = at(x0, y0, x1, y1, sag, x + w // 2)
    for v = -6, h + 8 do for u = -26, w + 14 do
      local j = v - round((u - w / 2) * 0.13)
      local i = u + floor(j * j * 0.004 + sin(j / 9 + x) * 1.2)
      local c = j >= 0 and j <= h and fn(i, j)
      if c then px(im, x + u, top + v, c) end
    end end
  end
  local function fold(i, j, s) return sin(i * 0.55 + sin(j * 0.13 + s) * 1.4 + s) end
  cloth(168, 44, 50, function(i, j) -- shirt
    local d = i - 22
    if j < 7 and abs(d) < 5 - j * 0.75 then return nil end
    local hang = (j - 4) * 0.2
    local ls, rs = abs(i - 8 + hang) <= 3.6 and j > 0 and j < 40, abs(i - 36 - hang) <= 3.6 and j > 0 and j < 37 -- sleeves
    local body = abs(d) <= 13 and j <= 47 - abs(d) * 0.2
    if not (body or ls or rs) then return nil end
    local f = fold(i, j, 1)
    local c = f > 0.5 and S[6] or f < -0.5 and DU[3] or SE[3]
    if body and not (ls or rs) or body and j > 12 then
      if abs(d) >= 12.5 then c = d > 0 and CO[6] or DU[3] elseif d == 0 and j > 6 then c = DU[2] elseif d == 1 and j % 9 == 2 and j > 8 then c = CO[6] elseif j > 44 then c = DU[3] end
    else
      if ls and i - 8 + hang > 2.4 and j > 6 then c = DU[2] elseif rs and i - 36 - hang > 2.4 then c = CO[6] elseif rs and i - 36 - hang < -2.4 then c = DU[2] end
      if j > 34 then c = c == CO[6] and c or S[6] end
      if ls and j == 35 or rs and j == 32 then c = DU[2] end
    end
    if j < 10 and abs(d) < 8.5 - j * 0.75 then c = d > 0 and CO[6] or S[6] end
    return c
  end)
  cloth(238, 26, 40, function(i, j) -- dress
    local w = j < 13 and 8 or 8 + (j - 13) * 0.42
    if j < 4 and abs(i - 13) < 4 then return nil end
    local sl = j > 1 and j < 11 and abs(i - 13) < 12 - max(0, 4 - j)
    if abs(i - 13) > w and not sl then return nil end
    local f = fold(i, j, 3)
    local c = j < 13 and RE[2] or f > 0.4 and RE[3] or f < -0.5 and RE[1] or RE[2]
    if j == 13 or j == 14 then c = CO[4] end
    if j > 36 then c = CO[5] end
    if j < 6 and abs(i - 13) < 7 then c = CO[5] end
    if i - 13 > w - 1.2 and j > 4 then c = RE[4] end
    if j > 16 and j < 35 and (i * 3 + j * 5) % 17 == 0 then c = CO[5] end
    return c
  end)
  cloth(392, 8, 24, function(i, j) -- sock
    if j < 16 and i >= 0 and i <= 7 or j >= 16 and i >= -6 and i <= 7 - max(0, j - 21) and i > -7 + max(0, j - 21) then
      return j < 4 and CO[5] or j % 8 < 3 and CO[4] or i == 7 and TE[4] or i > 4 and TE[3] or TE[2]
    end
  end)
  cable(x0, y0, x1, y1, sag, CO[3])
  for _, x in ipairs{ 156, 178, 202, 240, 262, 284, 306, 330, 394, 399, 418 } do local y = at(x0, y0, x1, y1, sag, x); rect(im, x, y - 3, 2, 7, CO[4]); px(im, x + 1, y - 3, CO[6]) end

  -- rail, bars, rings
  for x = 0, 432 do
    local l = near(x, 216)
    px(im, x, 213, l > 0.35 and CO[6] or l > 0.1 and CO[5] or CO[4]); px(im, x, 214, CO[2]); px(im, x, 215, INK); px(im, x, 216, INK)
    px(im, x, 232, DU[2]); px(im, x, 233, INK); px(im, x, 292, DU[2]); px(im, x, 293, INK); px(im, x, 294, INK)
    for y = 304, H - 1 do px(im, x, y, y == 304 and CO[4] or y < 312 and DU[1] or INK) end
    local u = x % 18
    if u < 2 then for y = 217, 303 do px(im, x, y, u == 1 and DU[2] or INK) end end
  end
  for x = 10, 424, 18 do for a = 0, 40 do local t = a / 40 * 2 * pi; px(im, x + round(cos(t) * 6.4), 224.5 + round(sin(t) * 6.4), cos(t) > 0.3 and DU[2] or INK) end end
  rect(im, 428, 146, 4, 214, INK); rect(im, 431, 146, 1, 148, CO[5]); rect(im, 426, 200, 9, 4, INK); rect(im, 427, 199, 7, 1, CO[6]); rect(im, 427, 144, 6, 3, INK); rect(im, 427, 143, 6, 1, CO[6])
  -- flower box
  rect(im, 370, 204, 44, 10, INK); rect(im, 371, 205, 42, 8, CO[2]); rect(im, 371, 205, 42, 1, CO[4]); rect(im, 412, 205, 1, 8, CO[5]); for x = 380, 404, 8 do rect(im, x, 206, 1, 7, CO[1]) end
  for i = 0, 15 do local x, h = 374 + i * 2.5, irnd(6, 15); local b = (rnd() - 0.5) * 0.5; for j = 0, h do px(im, x + j * b, 204 - j, j > h * 0.6 and CO[4] or CO[3]) end; if i % 3 == 0 then px(im, x + h * b, 204 - h, CO[5]); px(im, x + h * b + 1, 204 - h, CO[5]) end end
  for j = 0, 17 do px(im, 399 + sin(j / 6) * 2, 204 - j, M[3]) end
  for _, q in ipairs{ {396, 196, M[3]}, {402, 193, M[3]}, {397, 191, M[4]}, {403, 198, M[4]} } do rect(im, q[1], q[2], 3, 2, q[3]) end
  L.stamp(im, { ".rrR.", "rrRRR", "rRrRR", ".rrR." }, { r = RE[3], R = RE[4] }, 398, 183)

  -- the chair, and who was left on it
  local WOOD, FUR = { INK, CO[1], CO[2], CO[3], CO[5] }, { CO[2], CO[3], CO[4], CO[5], CO[6] }
  local c = new()
  part(im, function(q) L.limb(q, 327, 264, 322, 312, 1.7, 1.5, WOOD, -0.25); L.limb(q, 357, 264, 363, 312, 1.7, 1.5, WOOD, -0.25) end)
  part(im, function(q) L.limb(q, 326, 262, 321, 214, 1.6, 1.6, WOOD, -0.2); L.limb(q, 321, 214, 316, 206, 1.6, 1.6, WOOD, -0.1) end)
  part(im, function(q) for i = -23, 23 do local t = i / 23; local d = sqrt(1 - t * t); for j = -round(5 * d), round(5 * d) do px(q, 341 + i, 264 + j, i > 14 and CO[4] or CO[3]) end; rect(q, 341 + i, 264 + round(5 * d), 1, 3, i > 12 and CO[5] or i > 0 and CO[3] or CO[2]) end end)
  part(im, function(q) L.limb(q, 319, 266, 312, 322, 1.9, 1.7, WOOD, 0); L.limb(q, 361, 267, 369, 322, 1.9, 1.7, WOOD, 0.1) end)
  part(im, function(q) L.limb(q, 319, 264, 313, 216, 1.9, 1.9, WOOD, 0); L.limb(q, 313, 216, 309, 207, 1.9, 2.2, WOOD, 0.1); L.limb(q, 309, 206, 317, 204, 1.8, 1.8, WOOD, 0.2) end)
  part(im, function(q) L.limb(q, 330, 226, 325, 205, 2.6, 2.2, FUR, -0.1) end)
  part(im, function(q) L.limb(q, 331, 254, 333, 241, 8.6, 6.4, FUR, -0.06, function(t, s, i) if t > 0.2 and t < 0.62 and s > 0.1 and s < 0.7 then return (floor(t * 30) % 3 == 0) and TE[2] or TE[3] end end) end)
  part(im, function(q) L.limb(q, 335, 258, 351, 260, 3.4, 3.2, FUR, 0.02); L.limb(q, 353, 260, 354, 254, 3.2, 2.6, FUR, 0.1) end)
  part(im, function(q) L.limb(q, 336, 244, 344, 253, 2.6, 2.4, FUR, 0.05) end)
  part(im, function(q) L.limb(q, 335, 231, 337, 232, 7.2, 6.6, FUR, 0.02) end)
  part(im, function(q) L.limb(q, 335, 225, 334, 212, 2.7, 2.5, FUR, 0.04); L.limb(q, 334, 211, 342, 207, 2.4, 2, FUR, 0.1) end)
  px(im, 341, 230, INK); px(im, 341, 231, INK); px(im, 344, 233, INK)
  for y = 204, 262 do for x = 322, 360 do local q = L.at(im, x, y); if (q == CO[5] or q == CO[6]) and L.at(im, x + 1, y) == INK and x > 330 then px(im, x, y, GL[2]) end end end
  save("1f", {{"balcony", im}})
end

-- 2. THE MACHINE SETS TO WORK --------------------------------------------------------------------------------------------
local function ik(ax, ay, bx, by, l1, l2, bend) -- y down; where the knee goes
  local dx, dy = bx - ax, by - ay
  local d = clamp(sqrt(dx * dx + dy * dy), abs(l1 - l2) + 0.05, l1 + l2 - 0.05)
  local base, a = math.atan(dy, dx), math.acos(clamp((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d), -1, 1))
  return ax + cos(base + a * bend) * l1, ay + sin(base + a * bend) * l1
end

-- Unit 9 on its first day. (ox, oy) is the ground under its middle.
local function machine(ox, oy)
  local im = new()
  local function P(x, y) return ox + x, oy - y end
  local function limb(q, ax, ay, bx, by, r1, r2, ramp, bias, detail) local x0, y0 = P(ax, ay); local x1, y1 = P(bx, by); L.limb(q, x0, y0, x1, y1, r1, r2, ramp, bias, detail) end
  local RED = { RE[1], RE[2], RE[3], RE[3], RE[4] }
  local function leg(hx, hy, fx, far)
    local b = far and -0.3 or -0.02
    local ramp = far and { SE[1], SE[2], SE[2], SE[3], SE[4] } or SE
    local ax, ay = P(hx, hy); local bx, by = P(fx, 17)
    local kx, ky = ik(ax, ay, bx, by, 44, 42, -1)
    local KX, KY = kx - ox, oy - ky
    part(im, function(q) -- foot
      rbox(q, bx, by + 9, 0, 54, 16, function(u, v)
        if v < 6 and (u < 9 - v * 1.5 or u > 42 + v * 1.8) then return nil end
        local c = ramp[far and 3 or v < 6 and 5 or 4]
        if v == 6 then c = ramp[far and 4 or 6] elseif v > 12 then c = ramp[2] elseif u > 47 then c = ramp[far and 4 or 5] end
        if v == 0 then c = ramp[far and 4 or 6] end
        if (u == 18 or u == 36) and v > 6 then c = ramp[2] end
        if v == 9 and (u == 8 or u == 27 or u == 46) then c = ramp[far and 2 or 6] end
        return c
      end)
    end)
    part(im, function(q) limb(q, KX, KY, fx, 18, 10.4, 8.6, ramp, b - 0.06, function(t, s, i) if t > 0.86 then return ramp[2] end end) end)
    part(im, function(q) limb(q, KX + 7, KY - 9, fx + 7, 20, 3.4, 3.4, { CO[4], GL[1], GL[1], GL[2] }, b - 0.1) end) -- the ram
    part(im, function(q)
      limb(q, hx, hy, KX, KY, 15, 11.5, ramp, b, function(t, s, i)
        if t > 0.3 and t < 0.74 and abs(s) < 0.36 then return far and RE[2] or (s < -0.26 and RE[4] or s > 0.26 and RE[2] or RE[3]) end -- painted panel
        if abs(t - 0.24) < 0.02 or abs(t - 0.8) < 0.02 then return ramp[2] end
      end)
    end)
    part(im, function(q)
      disc(q, kx, ky, 11.5, function(d, dx, dy)
        local l = (dx * 0.4 - dy * 0.8) / 11.5
        if d < 4 then return d > 3 and INK or l > 0.05 and SE[6] or SE[4] end
        if d > 9.5 then return far and RE[1] or l > 0.3 and RE[4] or RE[2] end
        return far and RE[2] or l > 0.42 and RE[4] or l > -0.35 and RE[3] or RE[2]
      end)
      for i = 0, 5 do px(q, kx + cos(i * pi / 3 + 0.4) * 7, ky + sin(i * pi / 3 + 0.4) * 7, far and RE[1] or SE[5]) end
    end)
  end
  local function at(x, y) return ox + x, oy - y end

  -- far side
  leg(-50, 86, -46, true); leg(66, 86, 80, true)
  part(im, function(q) for i = 0, 1 do limb(q, -98 + i * 13, 128, -100 + i * 13, 178 - i * 9, 5.6, 5.6, RU, 0.08); limb(q, -100 + i * 13, 179 - i * 9, -100 + i * 13, 181 - i * 9, 6.6, 6.6, RU, 0.2) end end)
  -- lid, open: a steel plate on a hinge, held by a brass strut
  part(im, function(q) limb(q, -98, 176, -112, 208, 2.4, 2.4, { CO[4], GL[1], GL[1], GL[2] }, 0.05) end)
  part(im, function(q)
    local x, y = at(-110, 212)
    rbox(q, x, y, -112, 88, 11, function(u, v)
      if u < 3 or u > 84 then return v > 9 and SE[2] or SE[4] end
      return v == 0 and SE[2] or v < 4 and SE[3] or v > 8 and SE[6] or (u % 12 == 6 and v == 6) and SE[3] or v == 4 and SE[2] or SE[4]
    end)
  end)
  part(im, function(q) local x, y = at(-93, 173); disc(q, x, y, 5.4, function(d, dx, dy) return d < 2 and INK or dy < 0 and SE[5] or SE[3] end) end)
  -- what it has already packed
  part(im, function(q) -- a tall clock
    local x, y = at(-86, 222)
    rect(q, x, y, 21, 60, RU[3]); rect(q, x, y, 2, 60, RU[2]); rect(q, x + 18, y, 3, 60, RU[4]); rect(q, x - 2, y - 1, 25, 3, RU[4]); for i = 0, 5 do rect(q, x + 4 + i, y - 4 - (i < 3 and i or 5 - i), 1, 4 + (i < 3 and i or 5 - i), RU[3]) end; for i = 0, 5 do rect(q, x + 11 + i, y - 4 - (i < 3 and i or 5 - i), 1, 4 + (i < 3 and i or 5 - i), RU[4]) end
    disc(q, x + 10.5, y + 12.5, 8.4, function(d) return d > 7.2 and GL[1] or SE[6] end)
    for i = 0, 11 do px(q, x + 10 + round(cos(i * pi / 6) * 5.4), y + 12 + round(sin(i * pi / 6) * 5.4), S[4]) end
    line(q, x + 10, y + 12, x + 13, y + 10, INK); line(q, x + 10, y + 12, x + 10, y + 7, INK)
    rect(q, x + 5, y + 24, 11, 30, RU[2]); rect(q, x + 10, y + 24, 1, 18, GL[1]); disc(q, x + 10.5, y + 43, 3.4, GL[1])
  end)
  part(im, function(q) -- a mattress, ready for the piano
    local x, y = at(-62, 184)
    for j = 0, 13 do local e = j == 0 and 2 or j == 1 and 1 or 0; for i = e, 57 - e do px(q, x + i, y + j + round(sin(i * 0.32) * 0.8), i % 9 < 2 and DU[3] or i % 9 < 4 and SE[5] or j < 2 and SE[6] or i > 48 and SE[6] or SE[5]) end end
  end)
  part(im, function(q) -- a rolled carpet
    limb(q, -8, 160, 2, 194, 6, 6, { TE[1], TE[2], TE[3], TE[4] }, 0.1, function(t, s, i) if floor(t * 12) % 3 == 0 then return CO[6] end end)
    local x, y = at(2, 195); disc(q, x, y, 5, function(d) return floor(d) % 2 == 0 and CO[5] or TE[2] end)
  end)

  -- arm: upper part, then the jib that holds the piano
  part(im, function(q) limb(q, 16, 142, 30, 246, 8.6, 6.8, SE, 0.02, function(t, s, i) if t > 0.2 and t < 0.86 and abs(s) < 0.3 then return s < 0 and RE[3] or RE[4] end end) end)
  part(im, function(q) limb(q, 28, 160, 40, 224, 3, 3, { CO[4], GL[1], GL[1], GL[2] }, 0.05); limb(q, 35, 200, 40, 226, 4.4, 4.4, SE, 0) end)

  -- hopper
  part(im, function(q)
    local x, y = at(-43, 154)
    rbox(q, x, y, 0, 98, 46, function(u, v)
      local e = v * 0.3
      if u < e or u > 97 - e then return nil end
      if v < 7 then return v == 0 and SE[6] or v < 3 and SE[5] or v < 6 and SE[4] or SE[2] end
      local r = (u - 4) % 23
      local c = v < 12 and M[5] or v > 36 and M[3] or M[4]
      if u > 90 - e then c = M[5] end
      if r == 0 then c = M[3] elseif r == 1 then c = M[6] end
      if v == 7 or v == 45 then c = M[2] end
      return c
    end)
    text(q, "UNIT 9", x - 24, y - 5, 2, SE[6])
  end)

  -- hull: a Line 4 carriage in fresh paint
  part(im, function(q)
    local x, y = at(-9, 112)
    rbox(q, x, y, 0, 190, 70, function(u, v)
      if (v < 3 or v > 66) and (u < 3 - v or u > 186 + v or (v > 66 and (u < v - 66 or u > 189 - (v - 66)))) then return nil end
      local c = SE[6]
      if v < 5 then return v < 2 and SE[6] or v < 3 and SE[5] or v < 4 and SE[4] or SE[3] end
      if v > 60 then
        if v == 61 then return SE[6] elseif v == 64 and u % 9 == 4 then return SE[6] elseif v == 65 and u % 9 == 4 then return SE[2] end
        return v > 67 and SE[2] or SE[4]
      end
      if v < 12 then c = (u % 48 > 14 and u % 48 < 34 and v > 6 and v % 2 == 1) and SE[4] or SE[5] else c = u < 8 and SE[5] or SE[6] end
      if v > 33 and v < 38 then c = SE[5] end
      if v >= 38 and v < 42 then c = v == 38 and RE[4] or v == 41 and RE[2] or RE[3] end
      if v >= 44 and v < 61 then c = v == 44 and RE[4] or v > 58 and RE[2] or RE[3]; if u > 180 then c = RE[4] elseif u < 5 then c = RE[2] end end
      -- windows
      for k = 0, 2 do
        local a, b = u - (13 + k * 46), v - 12
        if a >= 0 and a < 38 and b >= 0 and b < 22 then
          local edge = a == 0 or b == 0 or a == 37 or b == 21
          if (a < 2 or a > 35) and (b < 2 or b > 19) then c = SE[5]
          elseif edge then c = b == 21 and SE[4] or SE[2]
          elseif a == 1 or b == 1 then c = INK
          else
            c = b < 9 and TE[3] or TE[2]
            local g = (a + b) % 40
            if g > 8 and g < 17 then c = TE[4] elseif g == 18 or g == 19 then c = TE[5] end
          end
        end
      end
      -- door
      if u >= 151 and u < 182 and v > 6 and v < 61 then
        if u == 151 or u == 181 or v == 7 then c = SE[2] elseif u == 152 then c = v > 43 and RE[4] or SE[6] end
        if u > 156 and u < 176 and v > 12 and v < 34 then
          c = (u == 157 or v == 13 or u == 175 or v == 33) and INK or ((u + v) % 26 < 6 and TE[5] or v < 22 and TE[3] or TE[2])
        end
        if u > 154 and u < 158 and v > 40 and v < 50 then c = u == 154 and INK or SE[4] end
      end
      if u > 117 and v > 5 and v < 11 then c = v < 9 and SE[3] or SE[4] end -- the cab's shade
      if (u == 6 or u == 145) and v > 5 and v < 61 then c = v > 43 and RE[2] or SE[4] end
      return c
    end)
    -- its name and its number
    text(q, "LINE 4", x - 40, y + 12, 2, SE[6])
    disc(q, x - 74.5, y + 13, 12.6, function(d) return d > 11.4 and RE[2] or d > 10 and RE[4] or SE[6] end); text(q, "9", x - 77, y + 8, 2, RE[3])
    -- cargo behind the glass
    rect(q, x - 72, y - 15, 9, 10, DU[2]); disc(q, x - 67.5, y - 15, 5, function(d) return d > 3.8 and DU[2] or CO[6] end)
    for i = 0, 1 do rect(q, x - 26 + i * 12, y - 14, 1, 11, CO[5]); rect(q, x - 19 + i * 12, y - 14, 1, 11, CO[5]); rect(q, x - 26 + i * 12, y - 14, 8, 2, CO[5]); rect(q, x - 26 + i * 12, y - 9, 8, 1, CO[5]) end
    rect(q, x + 26, y - 7, 8, 5, RU[4]); for i = 0, 6 do line(q, x + 30, y - 7, x + 23 + i * 2.3, y - 13 - (i % 3) * 2, i % 2 == 0 and M[4] or M[5]) end
  end)
  part(im, function(q) -- chassis
    local x, y = at(-9, 72)
    rbox(q, x, y, 0, 166, 15, function(u, v) return v == 0 and SE[3] or v > 11 and SE[1] or (u % 14 == 7 and (v == 5 and SE[4] or v == 6 and SE[1])) or SE[2] end)
    for i = 0, 2 do rect(q, x - 40 + i * 30, y + 6, 18, 9, SE[2]); rect(q, x - 40 + i * 30, y + 6, 18, 1, SE[4]); rect(q, x - 40 + i * 30, y + 13, 18, 2, SE[1]) end
  end)

  -- cab
  part(im, function(q) -- aerial
    local x, y = at(64, 190); rect(q, x, y - 52, 1, 54, SE[3]); rect(q, x - 1, y - 16, 3, 16, SE[4]); for i = 1, 19 do local w = round(sin(i * 0.42) * 1.6); rect(q, x - i, y - 51 + w + i // 5, 1, 9 - i // 4, i % 19 > 6 and i % 19 < 12 and SE[6] or TE[4]); px(q, x - i, y - 51 + w + i // 5 + 8 - i // 4, i > 6 and i < 12 and SE[5] or TE[3]) end
  end)
  part(im, function(q)
    local x, y = at(56, 166)
    rbox(q, x, y, 0, 76, 54, function(u, v)
      if u > 58 and v < (u - 58) * 1.05 then return nil end
      if u < 2 and v < 2 then return nil end
      local c = CO[6]
      if v < 2 or (u > 56 and v < (u - 58) * 1.05 + 2.4) then c = SE[6] elseif v < 5 then c = GL[2] elseif u < 3 then c = CO[5] elseif v > 47 then c = v > 50 and CO[4] or CO[5] end
      if v == 40 then c = CO[5] elseif v == 41 then c = GL[2] end
      if u == 40 and v > 5 and v < 48 then c = CO[4] elseif u == 41 and v > 5 and v < 48 then c = GL[2] end
      if u > 6 and u < 37 and v > 8 and v < 30 then
        if (u < 9 or u > 34) and (v < 11 or v > 27) then c = CO[5]
        elseif u == 7 or u == 36 or v == 9 or v == 29 then c = S[3] elseif u == 8 or v == 10 then c = INK
        else local g = (u + v) % 34; c = g > 3 and g < 11 and TE[4] or g > 11 and g < 14 and TE[6] or v < 18 and TE[3] or TE[2] end
      end
      if v > 32 and v < 38 and u > 8 and u < 35 and v % 2 == 1 then c = CO[4] end
      if v == 44 and u % 10 == 5 then c = CO[4] end
      return c
    end)
    rect(q, x - 30, y - 32, 34, 2, SE[4]); rect(q, x - 30, y - 32, 34, 1, SE[6]); for i = 0, 3 do rect(q, x - 29 + i * 10, y - 30, 2, 4, SE[3]) end
  end)
  -- plough and its arms
  part(im, function(q) limb(q, 64, 84, 99, 66, 7, 6.4, RED, 0.05, function(t, s) if abs(t - 0.5) < 0.05 then return RE[1] end end) end)
  leg(-68, 86, -76, false); leg(48, 86, 54, false)
  part(im, function(q)
    local x, y = at(108, 58)
    rbox(q, x, y, 5, 34, 98, function(u, v)
      local cu = floor(((v - 42) / 50) ^ 2 * 15)
      if u < cu or u > cu + 18 then return nil end
      local k = u - cu
      if v > 91 then return v > 94 and SE[4] or SE[6] end
      if k > 15 then return SE[6] elseif k < 3 then return SE[3] end
      return (v + k) % 26 < 13 and (k > 11 and GL[2] or GL[1]) or (k > 11 and S[4] or S[2])
    end)
  end)
  -- the lamp
  part(im, function(q) limb(q, 74, 160, 84, 160, 19, 18, SE, 0.02, function(t, s, i) end) end)
  part(im, function(q)
    local x, y = at(88, 160)
    disc(q, x, y, 15.4, function(d, dx, dy)
      if d > 13.4 then return dy < 0 and SE[6] or SE[3] end
      if d > 12.4 then return INK end
      if d > 9.5 then return GL[1] end
      if d > 5.5 + (dx + dy) * 0.1 then return GL[2] end
      return SE[6]
    end)
  end)
  part(im, function(q) limb(q, 74, 182, 104, 177, 3, 2.4, SE, 0.16) end) -- the brow
  for i = 0, 2 do part(im, function(q) limb(q, 80, 138 - i * 5.4, 98 - i * 5, 138.5 - i * 5.4, 2, 2, SE, 0.1) end) end

  -- the jib, the piano and the two hands that hold it
  local px0, py0 = at(-29, 210) -- middle of the piano
  part(im, function(q)
    local x, y = px0, py0
    rect(q, x - 28, y - 23, 56, 46, RU[2]); rect(q, x - 28, y - 23, 56, 3, RU[4]); rect(q, x - 28, y - 20, 56, 1, INK)
    rect(q, x + 25, y - 19, 3, 42, RU[3]); rect(q, x - 28, y - 19, 3, 42, RU[1])
    for i = 0, 1 do rect(q, x - 23 + i * 24, y - 17, 21, 13, RU[1]); rect(q, x - 22 + i * 24, y - 16, 19, 11, RU[3]); rect(q, x - 21 + i * 24, y - 15, 17, 9, RU[2]) end
    rect(q, x - 30, y - 3, 60, 3, RU[4]); rect(q, x - 30, y - 3, 60, 1, RU[5]); rect(q, x - 28, y, 56, 6, SE[6]); for i = 0, 55 do if i % 4 == 3 then rect(q, x - 28 + i, y, 1, 6, SE[4]) end; local n = i % 28; if n == 2 or n == 6 or n == 14 or n == 18 or n == 22 then rect(q, x - 28 + i, y, 2, 4, INK) end end
    rect(q, x - 30, y + 6, 60, 3, RU[3]); rect(q, x - 30, y + 8, 60, 1, RU[1]); rect(q, x - 30, y + 9, 5, 14, RU[3]); rect(q, x + 25, y + 9, 5, 14, RU[4])
    rect(q, x - 24, y + 10, 48, 12, RU[1]); rect(q, x - 23, y + 11, 46, 9, RU[2]); for i = 0, 1 do rect(q, x - 4 + i * 5, y + 20, 3, 2, GL[1]) end
    for i = 0, 1 do rect(q, x - 14 + i * 24, y - 11, 5, 2, GL[1]); rect(q, x - 13 + i * 24, y - 16, 3, 5, SE[6]) end
  end)
  part(im, function(q) for _, d in ipairs{-19, 16} do rect(q, px0 + d, py0 - 26, 4, 51, CO[6]); rect(q, px0 + d, py0 - 26, 1, 51, CO[5]) end end) -- straps
  part(im, function(q) limb(q, 30, 246, -28, 250, 6.6, 5.4, SE, 0.05, function(t, s) if t > 0.2 and t < 0.8 and abs(s) < 0.28 then return s < 0 and RE[4] or RE[3] end end) end)
  part(im, function(q) local x, y = at(30, 246); disc(q, x, y, 9.4, function(d, dx, dy) return d < 3.4 and (d > 2.4 and INK or SE[6]) or dy - dx < -3 and RE[4] or RE[3] end) end)
  part(im, function(q) rect(q, px0 - 4, py0 - 40, 9, 12, SE[4]); rect(q, px0 + 2, py0 - 40, 3, 12, SE[5]); rect(q, px0 - 23, py0 - 31, 46, 6, SE[4]); rect(q, px0 - 23, py0 - 31, 46, 2, SE[6]); disc(q, px0 + 0.5, py0 - 40, 6.5, function(d, dx, dy) return dy < -1 and SE[6] or SE[4] end) end)
  for _, s in ipairs{-1, 1} do part(im, function(q)
    limb(q, -29 + s * 22, 239, -29 + s * 34, 230, 3.4, 3.2, SE, 0.08); limb(q, -29 + s * 34, 230, -29 + s * 33, 206, 3.2, 2.8, SE, 0.05)
    limb(q, -29 + s * 31.5, 214, -29 + s * 31.5, 200, 3.4, 3.4, RE, 0.12)
  end) end
  return im
end

if want("2") then
  local HY, BASE = 190, 262 -- horizon, and where the machine stands
  L.seed(21)
  local sky, far, sorted, water, mach = new(), new(), new(), new(), machine(338, BASE)
  local SX, SY = 668, 54 -- the sun, low and cold
  -- the sky: grey above, white where the light is and along the horizon
  for y = 0, HY + 20 do for x = 0, W - 1 do
    local dx, dy = (x - SX) / 2.4, y - SY
    local n = noise(x, y * 5, 130, 101) * 0.6 + noise(x, y * 5, 44, 102) * 0.4
    local glow = max(0, 1 - sqrt(dx * dx + dy * dy) / 104)
    local b = 0.1 + 0.5 * (y / HY) ^ 1.2 + glow * 0.98 + (n - 0.5) * 0.2
    if b < 0.7 and b > 0.67 and check(x, y) or b < 0.27 and b > 0.24 and check(x, y) then b = b + 0.04 end
    local c = b < 0.27 and SE[4] or b < 0.7 and SE[5] or SE[6]
    local r = sqrt((x - SX) ^ 2 + (y - SY) ^ 2)
    if r < 14.5 then c = GL[2] end
    px(sky, x, y, c)
  end end
  local function bank(cx, cy, hw, th, salt, t, low) -- a long quiet cloud: t = shade, body, light; low: lit from below
    for x = floor(cx - hw), ceil(cx + hw) do
      local q = (x - cx) / hw
      local env = max(0, 1 - q * q) ^ 0.8
      local top = th * env * (0.2 + noise(x, salt, max(8, hw * 0.15), salt) * 0.75 + noise(x, salt, 7, salt + 1) * 0.2)
      local bot = th * 0.4 * env * (0.2 + noise(x, salt, hw * 0.24, salt + 2) * 0.8)
      if top > 0.7 then for y = round(cy - top), round(cy + bot) do
        local up, dn = y - round(cy - top), round(cy + bot) - y
        if low then up, dn = dn, up end
        local c = t[2]
        if up < 1 + th * 0.12 * (noise(x, salt, 18, salt + 4) + 0.3) then c = t[3] elseif dn < th * 0.4 * noise(x, salt, 30, salt + 5) then c = t[1] end
        px(sky, x, y, c)
      end end
    end
  end
  bank(250, 34, 240, 17, 201, { SE[4], SE[5], SE[6] }); bank(520, 16, 150, 12, 203, { SE[4], SE[5], SE[6] }, true); bank(850, 24, 150, 15, 205, { SE[4], SE[5], SE[6] })
  bank(470, 74, 120, 11, 207, { SE[4], SE[4], SE[6] }); bank(690, 67, 92, 7, 209, { SE[4], SE[5], SE[6] }); bank(800, 92, 130, 11, 211, { SE[4], SE[4], SE[6] })
  bank(560, 112, 130, 8, 213, { SE[5], SE[5], SE[6] }); bank(150, 96, 170, 12, 215, { SE[4], SE[4], SE[5] }); bank(716, 128, 84, 5, 217, { SE[4], SE[5], SE[5] }); bank(640, 146, 60, 3, 219, { SE[5], SE[5], SE[5] })

  -- the far side of the square, in the haze
  local HZE = { SE[4], S[6], SE[5], SE[3], SE[6] } -- wall, shade, light, window, rim
  local function town(x, w, top, base, t, o)
    o = o or {}
    for i = 0, w - 1 do for y = top, base do
      local v = y - top
      local c = i > w - 3 and t[3] or i < w * 0.18 and t[2] or t[1]
      local fl, b = v % (o.fl or 13), i % (o.bay or 9)
      if v < 2 then c = t[5] elseif v < 4 then c = t[2]
      elseif fl > 4 and fl < 11 and b > 2 and b < 7 and i > 1 and i < w - 4 and v < base - top - 9 then c = t[4]
      elseif fl == 12 then c = t[3] end
      if y > base - 9 and b > 1 and b < 8 then c = (y > base - 8 or (b > 2 and b < 7)) and t[4] or c end
      px(far, x + i, y, c)
    end end
    if o.roof then for j = 0, o.roof do local a = floor(j * 0.8); rect(far, x + a, top - j, w - a * 2, 1, j == o.roof and t[5] or t[2]) end; for i = 6, w - 12, 14 do rect(far, x + i, top - o.roof + 3, 5, 6, t[4]); rect(far, x + i - 1, top - o.roof + 2, 7, 1, t[5]) end end
    for i = 1, o.chim or 0 do local cx = x + floor(w * i / (o.chim + 1)); rect(far, cx, top - (o.roof or 0) - 7, 4, 9, t[2]); rect(far, cx + 3, top - (o.roof or 0) - 7, 1, 9, t[5]) end
  end
  for _, q in ipairs{ {190, 40, 128}, {236, 26, 96}, {268, 50, 142}, {330, 22, 116}, {372, 44, 132}, {436, 30, 104}, {476, 44, 138}, {598, 30, 126}, {800, 52, 128}, {870, 28, 104}, {900, 40, 140} } do -- towers behind, paler still
    for i = 0, q[2] - 1 do for y = q[3], HY + 14 do local c = i > q[2] - 3 and SE[6] or SE[4]; if (y - q[3]) % 8 > 3 and i % 6 > 2 and i < q[2] - 4 and noise(i // 6 + q[1], (y - q[3]) // 8, 1, 104) > 0.4 then c = S[7] end; if y > 174 or y > 168 and check(i, y) then c = SE[5] end; px(far, q[1] + i, y, c) end end
  end
  town(216, 62, 158, 203, HZE, { roof = 9, chim = 1 }); town(278, 46, 148, 203, HZE, { bay = 11 }); town(324, 70, 160, 203, HZE, { roof = 10, chim = 2 }); town(394, 52, 152, 203, HZE, { bay = 8 }); town(446, 58, 162, 203, HZE, { roof = 9, chim = 1 })
  town(772, 60, 158, 203, HZE, { roof = 9, chim = 2 }); town(832, 48, 146, 203, HZE, { bay = 11 }); town(880, 60, 160, 203, HZE, { roof = 10 })
  -- town hall with its clock
  town(504, 96, 164, 204, { S[6], SE[3], SE[4], S[5], SE[5] }, { bay = 12, fl = 15 })
  for y = 76, 170 do for i = 0, 27 do local c = i > 24 and SE[5] or i > 20 and SE[4] or i < 5 and SE[3] or S[6]; if y % 24 == 4 then c = SE[5] elseif y % 24 == 5 then c = SE[3] end; if (y > 128 and y < 142 or y > 104 and y < 118) and (i > 6 and i < 11 or i > 16 and i < 21) then c = S[5] end; px(far, 538 + i, y, c) end end
  for j = 0, 34 do local w = round((1 - (j / 34)) ^ 1.3 * 15); rect(far, 552 - w, 76 - j, w * 2, 1, SE[3]); rect(far, 552 + floor(w * 0.4), 76 - j, max(1, ceil(w * 0.6)), 1, SE[4]); px(far, 552 + w - 1, 76 - j, SE[6]) end
  rect(far, 551, 34, 2, 10, SE[3]); rect(far, 536, 75, 32, 2, SE[5]); rect(far, 536, 77, 32, 1, SE[3])
  disc(far, 552, 90, 10, function(d) return d > 8.8 and SE[3] or d > 7.6 and SE[4] or SE[6] end); for i = 0, 11 do px(far, 552 + round(cos(i * pi / 6) * 6 - 0.5), 90 + round(sin(i * pi / 6) * 6 - 0.5), S[5]) end; line(far, 551, 89, 548, 87, S[3]); line(far, 551, 89, 552, 84, S[3])
  -- the sea, the last of the ships, and the harbour light they pass
  for y = HY, HY + 13 do for x = 600, 771 do local n = noise(x, y * 7, 18, 106); px(far, x, y, y == HY and SE[4] or n > 0.56 and SE[6] or n < 0.3 and SE[4] or SE[5]) end end
  local function smoke(x, y, len, r1, salt)
    local N = floor(len / 3)
    for n = N, 0, -1 do
      local t = n / N
      local r = (1 + r1 * t ^ 0.7) * (0.75 + noise(n, salt, 1, salt) * 0.5)
      if noise(n, salt, 1, salt + 1) > t ^ 3 * 0.7 then disc(far, x + 0.5 - t * len, y - sin(t * 1.7) * len * 0.3 + (noise(n, salt, 1, salt + 2) - 0.5) * r, r, function(d, dx, dy) return dy + dx * 0.4 > r * 0.1 and S[6] or SE[4] end) end
    end
  end
  local function ship(x, y, w, d, h, red) -- x: stern, y: water line; d hull, h windows
    local hh, dk = max(2, round(w * 0.12)), max(2, round(w * 0.055))
    local function at(t) return x + round(w * t) end
    for _, t in ipairs{ 0.2, 0.84 } do rect(far, at(t), y - round(w * 0.36), 1, round(w * 0.36), d); if w > 30 then rect(far, at(t) - 1, y - round(w * 0.31), 3, 1, d) end end
    for _, t in ipairs{ 0.36, 0.53 } do local fw, fh = max(1, round(w * 0.06)), round(w * 0.33); rect(far, at(t), y - fh, fw, fh, d); if w > 16 then rect(far, at(t), y - fh + max(1, round(w * 0.04)), fw, max(1, round(w * 0.05)), red) end end
    rect(far, at(0.12), y - hh - dk, at(0.8) - at(0.12), dk, SE[6]); rect(far, at(0.24), y - hh - dk * 2, at(0.72) - at(0.24), dk, SE[6]); rect(far, at(0.63), y - hh - dk * 3, max(2, at(0.7) - at(0.63)), dk, SE[6])
    for i = 1, floor(w * 0.66) - 1, 2 do px(far, at(0.12) + i, y - hh - 1, h); if i < w * 0.46 then px(far, at(0.24) + i, y - hh - dk - 1, h) end end
    for j = 0, hh - 1 do rect(far, x + j // 2, y - hh + j, w - j // 2 - j, 1, d) end
    if w > 30 then for i = 4, w - 12, 3 do px(far, x + i, y - hh + 2, SE[5]) end end
    for i = -round(w * 0.4), w + 2 do if noise(x + i, y, 5, 131) > 0.36 then px(far, x + i, y, SE[6]) end end -- wake
  end
  for x = 742, 771 do local t = (x - 742) / 29; local top = HY - round(2 + sin(t * 2.4) * 5 + noise(x, 1, 7, 132) * 2); for y = top, HY do px(far, x, y, y == top and SE[5] or SE[4]) end end
  rect(far, 757, 164, 4, 20, SE[6]); rect(far, 757, 164, 1, 20, SE[4]); rect(far, 757, 170, 4, 3, SE[4]); rect(far, 757, 177, 4, 3, SE[4]); rect(far, 756, 163, 6, 1, SE[3]); rect(far, 757, 159, 4, 4, SE[3]); rect(far, 758, 160, 2, 3, GL[2]); rect(far, 757, 158, 4, 1, SE[3])
  smoke(674, 173, 96, 5.4, 135); smoke(664, 173, 92, 6.4, 133); smoke(722, 182, 46, 3.4, 137); smoke(742, 186, 20, 1.8, 139)
  ship(642, HY + 3, 58, SE[3], SE[4], RE[4]); ship(706, HY + 2, 30, S[6], SE[4], CO[4]); ship(736, HY + 1, 14, S[6], SE[4], S[6])

  -- left: the old arcade, still in the shade
  local AX = 226 -- its far corner
  local VPX = 640
  for x = 0, AX do
    local k = (VPX - x) / (VPX - AX)               -- 1 at the far corner, more towards us
    local zz = 1 / k * 60                          -- how far along
    local function yy(h) return HY - (h - 1.6) * 7.6 * k end -- h metres above the water
    local bay = (60 - zz) / 3.5
    local b = bay - floor(bay)
    for y = 0, ceil(yy(0)) do
      local h = 1.6 + (HY - y) / (7.6 * k)
      local c = SE[3]
      if h > 17.2 then c = h > 17.7 and nil or SE[4]
      elseif h > 16.4 then c = b * 9 % 1 < 0.5 and SE[3] or DU[2]
      elseif h > 6.2 then
        local f = (h - 6.2) % 3.4
        if f > 3.1 then c = SE[4] elseif f > 2.95 then c = DU[3]
        elseif abs(b - 0.5) < 0.2 and f > 0.7 and f < 2.5 then c = abs(b - 0.5) > 0.17 and SE[4] or f > 2.35 and INK or abs(b - 0.5) < 0.02 and S[4] or (noise(floor(bay), floor((h - 6.2) / 3.4), 1, 108) > 0.62 and (x + y) % 14 < 6 and SE[3] or DU[2])
        elseif abs(b - 0.5) < 0.26 and f > 0.5 and f < 0.7 then c = SE[4]
        elseif n2(x, y, 26, 109) > 0.62 then c = DU[3] end
      elseif h > 5.6 then c = h > 5.95 and SE[4] or DU[3]
      else
        local a = abs(b - 0.5)
        local arch = a < 0.36 and h < 3.6 + sqrt(max(0, 0.36 ^ 2 - a * a)) * 3.6
        if arch then c = h > 3.2 and h < 3.45 and DU[2] or DU[1]; if b > 0.5 + 0.36 - 0.1 then c = DU[3] end
        elseif a < 0.4 and h < 3.7 + sqrt(max(0, 0.4 ^ 2 - a * a)) * 3.6 then c = SE[4]
        elseif h < 0.6 then c = DU[3] end
      end
      if c then px(far, x, y, c) end
    end
  end
  for y = 62, HY + 14 do px(far, AX, y, SE[5]); px(far, AX + 1, y, S[4]) end

  -- what it has sorted so far: lamps by size, doors by colour, chairs as they come
  local ROW1, ROW2 = 236, 271
  local items = new()
  local function door(x, y, r, k, kind)
    part(items, function(q)
      rect(q, x, y - 41, 19, 41, r[k]); rect(q, x, y - 41, 19, 1, r[min(#r, k + 1)]); rect(q, x + 18, y - 41, 1, 41, r[min(#r, k + 1)]); rect(q, x, y - 41, 1, 41, r[k - 1])
      local function panel(a, b, w, h) rect(q, x + a, y - b, w, h, r[k - 1]); rect(q, x + a + 1, y - b + h - 1, w - 1, 1, r[min(#r, k + 1)]); rect(q, x + a + w - 1, y - b, 1, h, r[min(#r, k + 1)]) end
      if kind == 1 then for i = 0, 1 do panel(3 + i * 7, 37, 6, 16); panel(3 + i * 7, 17, 6, 13) end
      elseif kind == 2 then rect(q, x + 3, y - 37, 13, 15, INK); rect(q, x + 4, y - 36, 11, 13, TE[3]); for i = 0, 7 do px(q, x + 5 + i, y - 27 - i, TE[5]); px(q, x + 6 + i, y - 27 - i, TE[5]) end; panel(3, 18, 13, 13)
      elseif kind == 3 then disc(q, x + 9.5, y - 29, 5.6, function(d) return d > 4.4 and SE[5] or TE[3] end); for i = 0, 3 do rect(q, x + 3 + i * 4, y - 19, 1, 17, r[k - 1]) end
      else for i = 0, 2 do panel(3, 38 - i * 12, 13, 10) end; rect(q, x + 6, y - 7, 7, 6, INK); rect(q, x + 7, y - 6, 5, 4, r[k - 1]) end -- one has a cat flap
      rect(q, x + 14, y - 20, 2, 3, GL[2]); rect(q, x + 7, y - 40, 5, 2, SE[6])
    end)
  end
  local DOORS = { {RE, 3, 1}, {RE, 2, 2}, {RU, 4, 1}, {CO, 5, 4}, {M, 4, 2}, {TE, 3, 1}, {TE, 4, 3}, {SE, 4, 1}, {DU, 3, 2}, {CO, 4, 1}, {RE, 3, 3}, {TE, 3, 2}, {M, 4, 1}, {CO, 5, 2} }
  for i, d in ipairs(DOORS) do door(628 + (i - 1) * 24, ROW1, d[1], d[2], d[3]) end
  local function shade(q, x, y, w0, w1, h, r) for j = 0, h - 1 do local w = round(lerp(w0, w1, j / (h - 1))); rect(q, x - w, y + j, w * 2 + 1, 1, (j == h - 1 or j == 0) and r[#r] or r[#r - 1]); rect(q, x - w, y + j, max(1, w // 2), 1, r[max(1, #r - 2)]); if w > 3 then rect(q, x + w - 1, y + j, 1, 1, r[#r]) end end end
  part(items, function(q) local x, y = 493, ROW1; rect(q, x - 1, y - 48, 3, 48, S[3]); rect(q, x + 1, y - 48, 1, 48, S[5]); rect(q, x - 4, y - 4, 9, 4, S[3]); rect(q, x - 3, y - 50, 7, 3, S[4]); for j = 0, 11 do local w = 3 + j // 3; rect(q, x - w, y - 50 - j, w * 2 + 1, 1, (j == 0 or j == 11) and S[3] or GL[2]); px(q, x - w, y - 50 - j, S[3]); px(q, x + w, y - 50 - j, S[3]); px(q, x, y - 50 - j, S[3]) end; rect(q, x - 5, y - 63, 11, 2, S[3]); rect(q, x - 1, y - 66, 3, 3, S[3]) end)
  part(items, function(q) local x, y = 517, ROW1; rect(q, x, y - 34, 2, 34, GL[1]); rect(q, x - 5, y - 2, 12, 2, GL[1]); shade(q, x, y - 47, 5, 10, 14, { RE[2], RE[3], RE[4] }) end)
  part(items, function(q) local x, y = 541, ROW1; line(q, x, y - 26, x - 6, y - 1, RU[4]); line(q, x + 1, y - 26, x + 7, y - 1, RU[4]); line(q, x, y - 26, x, y - 1, RU[3]); shade(q, x, y - 38, 4, 9, 12, { CO[5], CO[6], GL[2] }) end)
  part(items, function(q) local x, y = 562, ROW1; disc(q, x + 0.5, y - 6, 5.6, function(d, dx, dy) return dx + dy < -2 and TE[5] or dx > 2 and TE[4] or TE[3] end); rect(q, x - 1, y - 14, 3, 4, GL[1]); shade(q, x, y - 25, 4, 8, 11, { M[4], M[5], M[6] }) end)
  part(items, function(q) local x, y = 581, ROW1; rect(q, x, y - 9, 2, 8, SE[4]); rect(q, x - 4, y - 2, 9, 2, SE[4]); shade(q, x, y - 17, 3, 6, 8, { SE[4], SE[5], SE[6] }) end)
  part(items, function(q) local x, y = 597, ROW1; rect(q, x - 2, y - 4, 5, 4, CO[5]); rect(q, x, y - 8, 1, 4, SE[6]); px(q, x, y - 9, S[3]) end)

  local function chair(x, y, r, k, kind)
    local d, m, l = r[max(1, k - 1)], r[k], r[min(#r, k + 1)]
    part(items, function(q)
      if kind == 1 then -- kitchen chair
        rect(q, x + 2, y - 31, 2, 31, m); rect(q, x + 15, y - 14, 2, 14, l); rect(q, x + 6, y - 13, 2, 11, d); rect(q, x + 2, y - 16, 16, 3, l); rect(q, x + 2, y - 14, 16, 1, d); for i = 0, 2 do rect(q, x + 2, y - 31 + i * 5, 3, 3, i == 0 and l or m) end; rect(q, x + 4, y - 6, 12, 1, d)
      elseif kind == 2 then -- wing chair
        rect(q, x, y - 30, 8, 28, m); rect(q, x, y - 30, 8, 2, l); rect(q, x + 1, y - 26, 2, 14, d); rect(q, x + 6, y - 16, 15, 12, m); rect(q, x + 6, y - 16, 15, 2, l); rect(q, x + 17, y - 21, 5, 18, l); rect(q, x + 17, y - 18, 1, 14, d); rect(q, x + 1, y - 3, 3, 3, RU[2]); rect(q, x + 18, y - 3, 3, 3, RU[3])
      elseif kind == 3 then -- bar stool
        rect(q, x + 3, y - 29, 13, 4, l); rect(q, x + 3, y - 26, 13, 1, d); line(q, x + 5, y - 25, x + 2, y - 1, m); line(q, x + 13, y - 25, x + 16, y - 1, l); rect(q, x + 4, y - 11, 12, 1, m); rect(q, x + 9, y - 25, 1, 24, d)
      elseif kind == 4 then -- rocking chair
        line(q, x + 3, y - 30, x + 5, y - 5, m); line(q, x + 4, y - 30, x + 6, y - 5, l); for i = 0, 3 do rect(q, x + 2 + i // 2, y - 29 + i * 4, 4, 2, l) end; rect(q, x + 5, y - 15, 14, 3, m); rect(q, x + 5, y - 15, 14, 1, l); rect(q, x + 17, y - 13, 2, 9, l); rect(q, x + 8, y - 21, 11, 2, m); rect(q, x + 17, y - 20, 1, 6, m); for i = -2, 22 do px(q, x + i, y - 1 - round((i - 10) ^ 2 * 0.03), d); px(q, x + i, y - 2 - round((i - 10) ^ 2 * 0.03), m) end
      else -- high chair
        rect(q, x + 3, y - 36, 2, 20, m); rect(q, x + 3, y - 36, 3, 6, l); rect(q, x + 3, y - 21, 12, 3, l); rect(q, x + 7, y - 27, 12, 2, l); rect(q, x + 14, y - 26, 1, 6, m); line(q, x + 4, y - 18, x + 1, y - 1, m); line(q, x + 14, y - 18, x + 17, y - 1, l); rect(q, x + 3, y - 8, 13, 1, d)
      end
    end)
  end
  for i, c in ipairs{ {RU, 4, 1}, {RE, 3, 2}, {CO, 5, 1}, {SE, 4, 3}, {TE, 4, 1}, {RU, 3, 4}, {CO, 5, 5}, {M, 4, 2}, {SE, 4, 1}, {RU, 4, 3}, {TE, 3, 2}, {RE, 3, 1}, {CO, 5, 4}, {SE, 4, 1} } do chair(500 + (i - 1) * 32, ROW2, c[1], c[2], c[3]) end
  local function sign(x, y, str)
    local w = -1; for ch in str:gmatch(".") do w = w + #FONT[ch][1] + 1 end
    part(items, function(q) rect(q, x, y - 14, 2, 14, CO[4]); rect(q, x - w // 2 - 2, y - 23, w + 5, 10, SE[6]); rect(q, x - w // 2 - 2, y - 14, w + 5, 1, SE[4]); text(q, str, x - w // 2 + 1, y - 21, 1, S[2]) end)
  end
  sign(474, ROW1, "LAMPS"); sign(612, ROW1, "DOORS"); sign(482, ROW2, "CHAIRS")

  -- shallow water over the paving: it mirrors everything
  local WASH = {} -- how the mirror image pales
  local function wash(ramp, to) for i, c in ipairs(ramp) do WASH[c] = to[i] end end
  wash({ INK }, { SE[3] }); wash(S, { SE[3], SE[3], SE[3], S[6], S[6], SE[4], SE[4] }); wash(SE, { SE[3], SE[3], S[6], SE[4], SE[5], SE[6] }); wash(DU, { SE[3], SE[3], S[6] })
  wash(RE, { RE[2], RE[3], RE[4], RE[4] }); wash(RU, { CO[4], CO[4], CO[5], CO[5], CO[6] }); wash(CO, { S[6], S[6], CO[4], CO[5], CO[6], CO[6] }); wash(M, { S[6], S[6], M[4], M[5], M[5], M[6] }); wash(TE, { S[6], TE[3], TE[4], TE[4], TE[5], TE[6] }); wash(GL, { CO[6], GL[2] })
  for y = HY + 13, H - 1 do
    local d = y - HY
    local v = 45 * math.log(1 + d * 0.022)
    for x = 0, W - 1 do
      local shore = x <= AX and HY + 1.6 * 7.6 * (VPX - x) / (VPX - AX) or HY + 13
      if y >= shore then
        local u = (x - VPX) / (9 + d * 0.42) + 300
        local n = noise(u, v, 1, 111) * 0.6 + noise(u * 2.3, v * 1.6, 1, 112) * 0.4
        local dy = round((n - 0.5) * (3 + d * 0.34))
        local xx = clamp(x + round((noise(u * 1.4, v * 2.2, 1, 113) - 0.5) * (1 + d * 0.09)), 0, W - 1)
        local function look(im, base) local yy = 2 * base - y + dy; if y < base then return 0 end; return L.at(im, xx, clamp(yy, 0, base - 1)) end
        local c = 0
        if x > 440 and y >= ROW2 then c = look(items, ROW2) end
        if app.pixelColor.rgbaA(c) == 0 and y >= BASE - 1 then c = look(mach, BASE) end
        if app.pixelColor.rgbaA(c) == 0 and x > 440 and y >= ROW1 and y < ROW2 then c = look(items, ROW1) end
        if app.pixelColor.rgbaA(c) > 0 then c = n > 0.62 and SE[5] or WASH[c] or c
        else
          c = look(far, round(shore)); c = app.pixelColor.rgbaA(c) > 0 and (WASH[c] or c) or L.at(sky, xx, clamp(2 * HY - y + dy * 3, 0, HY))
          if c == GL[2] then c = SE[6] end
          if abs(x - SX) < 6 + d * 0.16 and n > 0.5 + abs(x - SX) * 0.004 and x > 600 then c = GL[2] end -- the sun's own path
        end
        px(water, x, y, c)
      end
    end
  end
  calm(water, HY)
  for _, q in ipairs{ {262, 27}, {292, 27}, {392, 27}, {418, 27} } do -- rings round its feet
    for k = 0, 2 do local a, b = q[2] + 5 + k * 9, 3 + k * 3
      for i = -a, a do local t = i / a; local y = BASE + round(sqrt(1 - t * t) * b); if noise(i + 60, k + q[1], 9, 121) > 0.28 + k * 0.16 then px(water, q[1] + i, y, k == 0 and SE[6] or SE[5]); if k == 0 then px(water, q[1] + i, y + 1, SE[3]) end end end
    end
  end
  sorted:drawImage(items, Point(0, 0))
  save("2", {{"sky", sky}, {"town", far}, {"water", water}, {"sorted", sorted}, {"machine", mach}})
end

-- in front: more of the same, boxed and labelled, and what is left of yesterday's farewell
if want("2f") then
  L.seed(27)
  local im = new()
  local VPX, VPY = 640, 190
  local function crate(x, y, w, h, f, word, small, lx) -- front side; the lid and one side run to the far point
    part(im, function(q)
      local bx0, by0 = x + (VPX - x) * f, y + (VPY - y) * f
      local bx1 = x + w + (VPX - x - w) * f
      poly(q, { {x, y}, {bx0, by0}, {bx1, by0}, {x + w, y} }, function(a, b) return (b - floor(by0)) % 5 == 4 and CO[4] or CO[6] end)
      if x + w < VPX then poly(q, { {x + w, y}, {bx1, by0}, {bx1, by0 + h}, {x + w, y + h} }, function(a, b)
        local v = (b - y) - (a - x - w) * (VPY - y) / (VPX - x - w)
        return v % 15 < 1 and CO[3] or (a > bx1 - 5 or a < x + w + 4) and CO[6] or v % 15 < 2 and GL[2] or CO[5]
      end) end
      for v = 0, h - 1 do for u = 0, w - 1 do
        local pv = v % 15
        local c = CO[4]
        if pv == 0 then c = CO[2] elseif pv == 1 then c = CO[5] elseif noise(u * 0.25, v * 2 + x, 4, 141) > 0.7 then c = CO[3] end
        local bar = u < 11 or u >= w - 11 or v < 9
        if bar then c = CO[4]; if u == 10 or (v == 8 and u > 10 and u < w - 11) then c = CO[2] elseif u == 0 or u == w - 11 or v == 0 then c = CO[5] elseif u == 11 then c = CO[2] end end
        if u == w - 1 or v == 0 then c = GL[1] end
        if (u == 5 or u == w - 6) and (v == 4 or v % 15 == 7) then c = CO[1] end
        px(q, x + u, y + v, c)
      end end
    end)
    local tw = -2; for ch in word:gmatch(".") do tw = tw + #FONT[ch][1] * 2 + 2 end
    local px0, py0 = lx, y + 12
    rect(im, px0 - 5, py0, tw + 10, 24, CO[2]); rect(im, px0 - 6, py0 - 1, tw + 10, 24, SE[5]); rect(im, px0 - 6, py0 - 1, tw + 10, 1, SE[6]); rect(im, px0 - 4, py0 + 1, tw + 6, 1, RE[3]); rect(im, px0 - 4, py0 + 20, tw + 6, 1, RE[3])
    text(im, word, px0, py0 + 3, 2, S[1]); text(im, small, px0, py0 + 14, 1, S[4])
  end
  crate(-40, 236, 146, 124, 0.05, "MAPS", "BOX 7", 40)
  crate(112, 246, 114, 114, 0.05, "CLOCKS", "BOX 2 OF 90", 164)
  crate(724, 252, 118, 110, 0.05, "SPOONS", "BOX 1 OF 900", 738)
  crate(846, 230, 120, 130, 0.05, "BELLS", "BOX 3", 880)
  -- a gramophone, and a gull that would like to be sorted too
  part(im, function(q)
    rect(q, 163, 230, 42, 13, RU[3]); rect(q, 163, 230, 42, 2, RU[4]); rect(q, 202, 230, 3, 13, RU[4]); rect(q, 166, 234, 34, 6, RU[2]); rect(q, 161, 242, 46, 3, RU[3]); rect(q, 161, 242, 46, 1, RU[5]); rect(q, 167, 227, 32, 3, S[2]); rect(q, 167, 227, 32, 1, S[4])
  end)
  part(im, function(q)
    for t = 0, 40 do local a = t / 40; local bx, by = 169 + a * 6 - sin(a * pi) * 7, 226 - a * 24; disc(q, bx, by, 1.7 + a * 1.2, function(d, dx) return dx > 0.6 and GL[2] or GL[1] end) end
    for t = 0, 60 do local a = t / 60; local w = 3 + 15 * a ^ 1.9; local cx, cy = 175 + a * 23, 202 - a * 9
      for j = -w, w do local x0, y0 = cx + j * 0.36, cy + j * 0.94; local e = j / w; px(q, x0, y0, e < -0.72 and GL[2] or e < -0.2 and GL[1] or e < 0.1 and GL[2] or e < 0.55 and GL[1] or CO[4]) end end
    rbox(q, 198, 193, -21, 15, 38, function(u, v)
      local a, b = (u - 7) / 7.4, (v - 18.5) / 19
      local e = sqrt(a * a + b * b)
      if e > 1 then return nil end
      if e > 0.84 then return b < 0.55 and GL[2] or GL[1] end
      if sqrt((a + 0.3) ^ 2 + (b * 0.9) ^ 2) < 0.34 then return CO[1] end
      return floor((math.atan(b, a + 0.3) / pi + 1) * 9) % 2 == 0 and (b > 0 and GL[1] or CO[4]) or (b > 0 and CO[4] or CO[3])
    end)
  end)
  L.stamp(im, {
    ".......kkkkk.............",
    ".....kkwwwwwk............",
    "....kwwwwwwwwk...........",
    "..kkywwkwwwwwk...........",
    ".kyyywwwwwwwwk...........",
    "..kkkkwwwwwwwwk..........",
    "......kwwwwwwwwkkkk......",
    "......kwwwwwwwwwwsskkk...",
    "......kwwwwwwwsssssssskk.",
    "......kwwwwwwssssssssssdk",
    ".......kwwwwwwsssssssddkk",
    ".......kwwwwwwwsssssddkkk",
    "........kwwwwwwwwwsskkk..",
    ".........kkwwwwwwwkk.....",
    "...........kkykkyk.......",
    "............kyk.kyk......",
    "............kyk.kyk......",
    "...........kyyk.kyyk.....",
    "..........kkkkkkkkkk.....", },
    { k = INK, w = SE[6], s = SE[4], d = S[3], y = GL[1] }, 746, 233)
  -- paper flags
  local function sag(x) local t = (x - 470) / 420; return round(-8 + sin(t * pi) * 26 + t * 4) end
  for x = 470, 890 do rect(im, x, sag(x), 1, 1, S[3]) end
  local cols = { {RE[3], RE[4], RE[2]}, {SE[5], SE[6], SE[4]}, {TE[3], TE[4], TE[2]}, {GL[1], GL[2], CO[4]} }
  for n = 0, 25 do
    local x = 478 + n * 16
    if n ~= 8 and n ~= 17 then local t = cols[n % 4 + 1]; local y = sag(x + 5) + 1; local lean = round((noise(n, 1, 1, 143) - 0.3) * -4)
      part(im, function(q) for j = 0, 10 do local w = 5 - j / 2; for i = -ceil(w), ceil(w) do if abs(i) <= w then px(q, x + 5 + i + round(lean * j / 10), y + j, i < -w * 0.3 and t[3] or i > w * 0.4 and t[2] or t[1]) end end end end)
    end
  end
  save("2f", {{"crates", im}})
end

-- 3. IT NEVER STOPS -----------------------------------------------------------------------------------------------------
-- A narrow street at night, seen from a window. At its end the machine turns its lamp and looks into the houses.
if want("3") then
  L.seed(31)
  local VX, HY, FO, EYE, WALL = 520, 102, 400, 5.5, 6 -- far point, lens, eye over the water, half the street (metres)
  local END, MZ, LH = 32, 30, 9.1                     -- the street ends, the machine stands, the lamp hangs (metres)
  -- the beam goes from the lamp to a place on the left wall
  local TX, TH, TZ = -WALL, 5.3, 12.6
  local bx, by, bz = TX, TH - LH, TZ - MZ
  local bl = sqrt(bx * bx + by * by + bz * bz); bx, by, bz = bx / bl, by / bl, bz / bl
  local function beam(X, h, z) -- 0 in the middle, 1 at the edge; and the way from the lamp
    local dx, dy, dz = X, h - LH, z - MZ
    local t = dx * bx + dy * by + dz * bz
    if t < 0 then return 9, 0 end
    local a, b, c = dx - bx * t, dy - by * t, dz - bz * t
    return sqrt(a * a + b * b + c * c) / (0.75 + t * 0.082), t
  end

  -- the houses: from, to (metres away), height, windows in a row, first floor
  local ROWS = {
    [-1] = { {3, 8.4, 19, 2, 3.5, 1}, {8.4, 16.6, 16.6, 3, 3.3, 2}, {16.6, 23.6, 14.6, 3, 3.6, 3}, {23.6, 32, 12.4, 4, 3.3, 4} },
    [1] = { {3, 9.6, 19, 2, 3.5, 5}, {9.6, 17.4, 16, 3, 3.6, 6}, {17.4, 24.6, 14.2, 3, 3.3, 7}, {24.6, 32, 11.4, 3, 3.5, 8} } }
  -- what is where on a wall: 0 sky, 1 hole, 2 shade, 3 wall, 4 ledge, 5 its edge, 6 shutter, 7 between its boards, 8 curtain
  local function facade(s, z, h)
    local r; for _, q in ipairs(ROWS[s]) do if z >= q[1] and z < q[2] then r = q end end
    if not r then return 0 end
    local top, f0, bw = r[3], r[5], (r[2] - r[1]) / r[4]
    local w = (z - r[1]) / bw
    local b = floor(w); local m = (w - b - 0.5) * bw -- metres from the middle of the window
    if h > top then
      local c = (z - r[1]) / (r[2] - r[1])
      return (abs(c - 0.24) < 0.06 or abs(c - 0.8) < 0.05) and h < top + 1.5 and (h > top + 1.3 and 4 or 3) or 0
    end
    if h > top - 0.12 then return 5 elseif h > top - 0.4 then return 4 elseif h > top - 0.75 then return 2 end
    if z - r[1] < 0.14 then return 4 elseif z - r[1] < 0.24 then return 2 end
    if h < f0 then -- a doorway in every other field; there are no doors any more
      if h > f0 - 0.2 then return 4 elseif h > f0 - 0.34 then return 2 end
      if (b + r[6]) % 2 == 0 then
        if abs(m) < 0.62 and h < 2.5 then return 1 elseif abs(m) < 0.8 and h < 2.7 then return 4 end
      elseif abs(m) < 0.9 and h < 2.4 and h > 0.9 then return abs(m) > 0.8 and 4 or abs(h % 0.5) < 0.1 and 2 or 1 end
      return (h % 0.6 < 0.08) and 2 or 3
    end
    local f, fl = (h - f0) % 3.1, floor((h - f0) / 3.1)
    if f > 2.94 then return 2 elseif f < 0.13 then return 4 end
    local k = noise(b, fl, 1, r[6] + 140)
    local am = abs(m)
    if am < 0.52 and f > 0.7 and f < 2.5 then
      if f > 2.36 or m < -0.42 then return 1 end
      if k < 0.24 then return f % 0.42 < 0.1 and 2 or 6 end                                -- boarded up
      if k < 0.52 and f > 1.1 and am > 0.12 + (2.4 - f) * 0.2 then return am > 0.4 and 2 or 8 end -- curtains
      if k < 0.8 and (abs(m) < 0.05 or abs(f - 1.9) < 0.05) then return 4 end
      return 1
    end
    if am < 0.66 and f > 0.7 and f < 2.64 then return 4 end
    if am < 0.76 and f > 0.5 and f <= 0.7 then return f > 0.62 and 5 or 4 end
    if k > 0.3 and am < 1.16 and f > 0.66 and f < 2.56 and bw > 2 and not (k > 0.86 and m > 0) then return (am < 0.71 or am > 1.11 or f % 0.26 < 0.09) and 7 or 6 end
    if m < -1.16 and m > -1.5 and k > 0.3 and f > 0.5 and f < 2.4 and bw > 2 then return 2 end -- its shadow, towards us
    return noise(z * 14, h * 9, 9, r[6]) * 0.7 + noise(z * 40, h * 26, 9, r[6] + 9) * 0.3 > 0.63 and 2 or 3
  end
  local NIGHT = { { INK, INK, DU[1], DU[2], DU[2], INK, INK, DU[1] }, { INK, DU[1], DU[2], DU[3], DU[3], DU[1], INK, DU[2] } } -- near us, far away
  local DARK = { INK, INK, INK, DU[1], DU[2], INK, INK, INK } -- the right side
  local HALF = { INK, CO[2], CO[3], CO[4], CO[5], M[2], CO[2], CO[4] }
  local LIT = { CO[1], CO[5], CO[6], GL[2], SE[6], M[5], M[3], SE[6] }
  local function wall(s, z, h)
    local t = facade(s, z, h)
    if t == 0 then return nil end
    local e = beam(s * WALL, h, z)
    if e < 1 then return LIT[t] elseif e < 1.16 then return HALF[t] end
    if s > 0 then return z < 17 and DARK[t] or z < 25 and NIGHT[1][t] or NIGHT[2][t] end
    return z < 23 and NIGHT[1][t] or NIGHT[2][t]
  end

  local cat = new()
  L.stamp(cat, {
    "........w..w..", "........wwww..", ".......wwwwww.", ".......wwewew.", ".......wwwwww.", "........wwww..", "......swwww...", ".....sswwwww..", "....ssswwwww..", "...sssswwwww..", "...sssswwwww..",
    "..sssssswwww..", "..sssssswwww..", "..sssssswwww..", ".ssssssswwww..", ".ssssssswwwww.", ".s............", ".s............", ".ss...........", "..s..........." }, { w = SE[6], s = CO[6], e = INK }, 268, 144)
  -- the machine, only an outline
  local mach = new()
  local GY = round(HY + EYE * FO / MZ) -- its feet
  local MP = FO / MZ                   -- px in a metre there
  local LY = round(GY - LH * MP)       -- its lamp
  do
    local function limb(x0, y0, x1, y1, r1, r2, ramp) L.limb(mach, VX + x0, GY - y0, VX + x1, GY - y1, r1, r2, ramp, 0) end
    local BACK, FRONT = { INK, INK, DU[1], DU[1] }, { INK, INK, INK, INK, DU[2] }
    local function leg(s, hx, kx, fx, k, w, ramp)
      limb(s * hx, 74, s * kx, k, w, w * 0.8, ramp); limb(s * kx, k, s * fx, 9, w * 0.72, w * 0.56, ramp)
      rect(mach, VX + s * fx - round(w * 1.5), GY - 8, round(w * 3), 8, ramp[1]); rect(mach, VX + s * fx - round(w * 1.3), GY - 9, round(w * 2.6), 1, ramp[#ramp])
    end
    for s = -1, 1, 2 do leg(s, 22, 38, 31, 40, 6, BACK) end
    -- what it carries: a door, a standing lamp, a stove with its pipe, a chair
    rbox(mach, VX - 41, GY - 144, -14, 18, 42, function(u, v) return (u > 3 and u < 14 and v > 4 and v < 16) and DU[3] or (u == 17 or v == 0) and DU[2] or INK end)
    rect(mach, VX - 21, GY - 158, 2, 30, INK); for j = 0, 11 do local w = 4 + j // 2; rect(mach, VX - 20 - w, GY - 169 + j, w * 2, 1, INK) end; rect(mach, VX - 16, GY - 169, 1, 11, DU[2])
    rbox(mach, VX + 14, GY - 142, 7, 26, 28, function(u, v) return v == 0 and DU[2] or (v > 9 and v < 18 and u > 6 and u < 19) and DU[1] or INK end); rbox(mach, VX + 20, GY - 163, 7, 7, 20, function(u, v) return u > 5 and DU[2] or INK end); rbox(mach, VX + 25, GY - 172, 7, 15, 6, function(u, v) return v < 1 and DU[2] or INK end)
    for i = 0, 1 do local a = VX + 33 + i * 10; for k = 0, 1 do line(mach, a + k, GY - 124, a + 7 + k, GY - 156, INK) end end; for k = 0, 1 do line(mach, VX + 36, GY - 138 - k, VX + 48, GY - 135 - k, INK); line(mach, VX + 38, GY - 149 - k, VX + 50, GY - 146 - k, INK) end
    -- hopper, hull, cab
    poly(mach, { {VX - 54, GY - 134}, {VX + 54, GY - 134}, {VX + 43, GY - 100}, {VX - 43, GY - 100} }, function(x, y) return y < GY - 132 and SE[3] or y < GY - 129 and DU[1] or INK end)
    for y = GY - 112, GY - 56 do local v = y - GY + 112; local e = v < 6 and round(6 - sqrt(36 - (6 - v) ^ 2)) or 0
      for x = VX - 42 + e, VX + 41 - e do local u = abs(x + 0.5 - VX)
        local c = INK
        if v < 1 or u > 41 - e then c = DU[2] elseif v > 9 and v < 27 and u > 3 and u < 36 then c = (v == 10 or u > 35) and INK or (x + y) % 37 < 5 and DU[2] or DU[1]
        elseif v > 32 and v < 35 then c = RE[2] elseif v > 36 and v < 46 then c = RE[1] elseif v == 50 and x % 6 == 0 then c = DU[2] end
        px(mach, x, y, c) end end
    rect(mach, VX - 24, GY - 141, 48, 38, INK); rect(mach, VX - 24, GY - 142, 48, 1, DU[2]); rect(mach, VX + 23, GY - 141, 1, 38, DU[2]); rect(mach, VX - 14, GY - 137, 28, 1, DU[1])
    -- the plough, and the front legs wide apart
    poly(mach, { {VX - 28, GY - 56}, {VX + 28, GY - 56}, {VX + 37, GY - 7}, {VX, GY - 1}, {VX - 37, GY - 7} }, function(x, y)
      local u = abs(x + 0.5 - VX); if y < GY - 54 or u < 1 then return DU[2] end
      return (u + (y - GY) * 0.9) % 16 < 8 and S[3] or INK end)
    for s = -1, 1, 2 do
      leg(s, 38, 64, 57, 44, 9.4, FRONT)
      disc(mach, VX + s * 64, GY - 44, 8.6, function(d, dx, dy) return d < 2.6 and DU[3] or d > 7.4 and dy < 0 and DU[3] or INK end)
    end
    -- the arm holds a door it has just found
    limb(36, 112, 57, 152, 5, 4, FRONT); limb(57, 152, 67, 132, 3.6, 3, FRONT); disc(mach, VX + 57, GY - 152, 5.4, INK)
    rbox(mach, VX + 67, GY - 112, 5, 17, 38, function(u, v) return (u > 3 and u < 13 and v > 4 and v < 15) and DU[2] or (u == 16 or v == 0) and DU[2] or INK end)
    -- the lamp
    disc(mach, VX, LY, 18, INK); disc(mach, VX, LY, 16, function(d) return d > 14.6 and CO[4] or d > 13 and INK or d > 9.6 and GL[2] or SE[6] end)
    limb(-19, GY - LY + 18, 19, GY - LY + 18, 2.8, 2.8, FRONT)
  end

  -- everything as the night has it, and its mirror image
  local function open(x, y) -- the end of the street: haze over the harbour, a few roofs
    local n = noise(x, y * 4, 60, 151) * 0.6 + noise(x, y * 4, 20, 152) * 0.4
    local v = y + (n - 0.5) * 30
    local roof = 128 + floor(noise(x // 9, 3, 1, 153) * 24)
    if y >= roof then return y < roof + 1 and SE[3] or DU[2] end
    if v < 22 then return DU[2] elseif v < 27 then return check(x, y) and DU[2] or DU[3] elseif v < 84 then return DU[3] elseif v < 89 then return check(x, y) and DU[3] or SE[3] end
    return SE[3]
  end
  local function look(x, y) -- colour without beam in the air
    local s = x < VX and -1 or 1
    local k = max(0.01, abs(x + 0.5 - VX) / WALL)
    local z = FO / k
    local gz = y > HY and EYE * FO / (y + 0.5 - HY) or 1e9 -- the water
    if gz < min(z, END) then return nil end
    if z < END then local c = wall(s, z, EYE - (y + 0.5 - HY) / k); if c then return c end end
    return open(x, y)
  end
  local city, water = new(), new()
  for y = 0, H - 1 do for x = 0, W - 1 do local c = look(x, y); if c then px(city, x, y, c) end end end
  for y = HY + 60, H - 1 do
    local d = y - HY; local v = 45 * math.log(1 + d * 0.03)
    for x = 0, W - 1 do if not solid(city, x, y) then
      local u = (x - VX) / (5 + d * 0.3) + 300
      local n = noise(u, v, 1, 155) * 0.6 + noise(u * 2.3, v * 1.6, 1, 156) * 0.4
      local dy = round((n - 0.5) * (4 + d * 0.3))
      local k = max(0.01, abs(x + 0.5 - VX) / WALL)
      local c = INK
      local my = 2 * GY - y + dy
      if my > 0 and my < GY and solid(mach, x, my) then c = L.at(mach, x, my); if c ~= GL[2] and c ~= SE[6] then c = INK end
      elseif k * END > FO * 1 then local h = (y + dy - HY) / k - EYE; c = wall(x < VX and -1 or 1, FO / k, max(0.05, h)) or DU[1]; if c == DU[1] then c = INK elseif c == DU[2] then c = DU[1] end
      else c = open(x, clamp(2 * (HY + 69) - y + dy, 0, HY + 72)) end
      local g = abs(x + 0.5 - VX) -- the lamp's long mirror image
      if y > GY and g < 5 + (y - GY) * 0.12 and n > 0.4 then c = GL[2] elseif y > GY and g < 13 + (y - GY) * 0.2 and n > 0.56 then c = CO[5] end
      px(water, x, y, c)
    end end
  end
  calm(water, HY)

  -- the beam in the wet air: the longer we look through it, the lighter it is
  local WARM = {
    { [INK] = CO[1], [DU[1]] = CO[2], [DU[2]] = CO[3], [DU[3]] = CO[4], [SE[3]] = CO[5], [CO[2]] = CO[3], [CO[3]] = CO[4], [CO[4]] = CO[5], [M[2]] = M[3], [S[3]] = CO[3], [RE[1]] = RE[2] },
    { [INK] = CO[2], [DU[1]] = CO[3], [DU[2]] = CO[4], [DU[3]] = CO[5], [SE[3]] = CO[6], [CO[2]] = CO[4], [CO[3]] = CO[5], [CO[4]] = CO[5], [M[2]] = M[4], [S[3]] = CO[4], [RE[1]] = RE[2] },
    { [INK] = CO[4], [DU[1]] = CO[4], [DU[2]] = CO[5], [DU[3]] = CO[6], [SE[3]] = CO[6], [CO[2]] = CO[5], [CO[3]] = CO[5], [CO[4]] = CO[6], [M[2]] = M[4], [S[3]] = CO[5], [RE[1]] = RE[3] } }
  local air = new()
  for y = 0, HY + 110 do for x = 0, VX + 60 do
    local c = L.at(mach, x, y); local on = app.pixelColor.rgbaA(c) > 0
    if not on then c = L.at(city, x, y); if app.pixelColor.rgbaA(c) == 0 then c = L.at(water, x, y) end end
    local rx, ry = (x + 0.5 - VX) / FO, (y + 0.5 - HY) / FO
    local far = min(on and MZ or 34, WALL / max(0.001, abs(rx)), ry > 0 and EYE / ry or 99)
    local sum = 0
    for i = 0, 47 do
      local z = 6 + (far - 6) * (i + 0.5) / 48
      local e, t = beam(rx * z, EYE - ry * z, z)
      if e < 1 then sum = sum + (1 - e * e * 0.6) * (far - 6) / 48 / (1 + t * 0.055) end
    end
    local lv = sum > 5.4 and 3 or sum > 2.4 and 2 or sum > 0.25 and 1 or 0
    local r = sqrt((x + 0.5 - VX) ^ 2 + (y + 0.5 - LY) ^ 2)
    if r < 24 or not on and (r < 42 or r < 44 and check(x, y)) then lv = max(lv, r < 32 and not on and 2 or 1) end
    if lv > 0 and WARM[lv][c] then px(air, x, y, WARM[lv][c]) end
  end end
  save("3", {{"city", city}, {"water", water}, {"machine", mach}, {"beam", air}, {"cat", cat}})
end

-- in front: the dark room, and the people who keep below the sill
if want("3f") then
  L.seed(37)
  local im = new()
  local X0, X1, Y0, SILL = 214, 718, 5, 204 -- the window
  local FX, FY = 511, 247                    -- the candle flame
  for y = 0, H - 1 do for x = 0, W - 1 do
    if x < X0 or x >= X1 or y < Y0 or y >= SILL then
      local c = INK
      if y < SILL and (x < X0 - 12 or x > X1 + 12) and x % 18 == 4 and n2(x, y, 40, 161) > 0.38 then c = DU[1] end -- wallpaper
      if y == SILL + 14 or y == SILL + 17 then c = DU[1] end
      if y > SILL + 20 and (x % 34 == 6 or x % 34 == 9) then c = DU[1] end -- boards under the window
      local r = sqrt((x + 0.5 - FX) ^ 2 + (y + 0.5 - FY) ^ 2)
      if y > SILL + 8 then if r < 12 then c = c == INK and CO[3] or CO[4] elseif r < 24 or r < 26 and check(x, y) then c = c == INK and CO[2] or CO[3] elseif r < 40 or r < 42 and check(x, y) then c = c == INK and CO[1] or CO[2] end end
      px(im, x, y, c)
    end
  end end
  -- frame, post, sill: the beam passes close by on the left, so the wood catches it there
  rect(im, X0, Y0, 6, SILL - Y0, DU[1]); rect(im, X0 + 6, Y0, 1, SILL - Y0, DU[2])
  for y = 34, SILL - 1 do rect(im, X0 + 5, y, 2, 1, y > 52 and GL[1] or CO[4]) end
  rect(im, X1 - 6, Y0, 6, SILL - Y0, DU[1]); rect(im, X1 - 6, Y0, 1, SILL - Y0, DU[3])
  rect(im, X0, Y0, X1 - X0, 2, DU[1]); rect(im, X0, Y0 + 2, X1 - X0, 1, DU[2])
  rect(im, 414, Y0, 7, SILL - Y0, INK); rect(im, 420, Y0 + 4, 1, SILL - Y0 - 4, CO[5]); rect(im, 414, Y0 + 4, 1, SILL - Y0 - 4, DU[2]); rect(im, 413, 108, 9, 7, INK); rect(im, 421, 108, 1, 7, GL[1])
  for x = X0 - 10, X1 + 9 do
    local near = 1 - abs(x - 330) / 170
    px(im, x, SILL, near > 0.3 and GL[2] or near > 0 and GL[1] or x > 480 and x < 560 and CO[5] or DU[3]); px(im, x, SILL + 1, near > 0.3 and GL[1] or near > 0 and CO[4] or DU[2])
    for j = 2, 6 do px(im, x, SILL + j, j == 6 and INK or DU[1]) end
  end
  -- curtains
  local function curtain(x0, x1, dir, warm) -- dir 1: it hangs from x0 and is drawn back to there
    local TIE = 168
    for y = 0, H - 1 do
      local open = y < TIE and 1 - 0.56 * (y / TIE) ^ 2.6 or 0.44 + 0.34 * min(1, (y - TIE) / 70) ^ 0.7
      local w = (x1 - x0) * open
      for i = 0, ceil(w) do
        local t = i / w                                  -- 0 at the wall, 1 at the open edge
        local f = sin(t * 21 + sin(y * 0.022) * 0.6 + (y > TIE and 0.5 or 0))
        local c = f > 0.7 and DU[2] or f > -0.15 and DU[1] or INK
        local edge = y - 38 + i * 0.14
        if warm and edge > 0 and y < 198 then
          local g = t + (y > 180 and (180 - y) * 0.03 or 0)
          if edge < 8 then g = g - 0.3 end
          if f > 0.55 then c = g > 0.88 and CO[6] or g > 0.66 and CO[5] or g > 0.44 and CO[4] or g > 0.24 and CO[3] or c
          elseif f > -0.15 then c = g > 0.88 and CO[4] or g > 0.6 and CO[3] or g > 0.36 and CO[2] or c
          elseif g > 0.6 then c = CO[1] end
        end
        if abs(y - TIE) < 3 then c = f > 0.4 and RE[3] or f > -0.5 and RE[2] or RE[1] end
        px(im, dir > 0 and x0 + i or x1 - i, y, c)
      end
      px(im, dir > 0 and x0 + ceil(w) + 1 or x1 - ceil(w) - 1, y, INK)
    end
  end
  curtain(140, 252, 1, true); curtain(684, 796, -1, false)
  rect(im, 118, 0, 700, 2, DU[2]); rect(im, 118, 2, 700, 1, INK)

  -- people: dark shapes, one line of light along the top
  local function fig(fn, rim)
    local q = new(); fn(q)
    local src = q:clone(); local b = q:shrinkBounds()
    for y = b.y, b.y + b.height - 1 do for x = b.x, b.x + b.width - 1 do if solid(src, x, y) then
      local c = nil
      if not solid(src, x, y - 1) or not solid(src, x + 1, y) or not solid(src, x + 1, y - 1) and not solid(src, x, y - 2) then c = rim(x, y) end
      if c then px(q, x, y, c) end
    end end end
    L.outline(q, INK); im:drawImage(q, Point(0, 0))
  end
  local function lamp(x, y) return y < 262 and (x < 430 and CO[6] or DU[3]) or DU[2] end
  -- a child with a woollen hat
  fig(function(q)
    poly(q, { {308, 362}, {308, 286}, {313, 266}, {324, 256}, {344, 255}, {356, 262}, {364, 280}, {366, 362} }, function(x, y) local s = floor((x - 338) / (1 + (y - 252) * 0.01)); return s % 15 < 2 and INK or s % 15 < 5 and DU[2] or DU[1] end)
  end, lamp)
  fig(function(q)
    for y = 229, 254 do for x = 320, 348 do local dx, dy = (x + 0.5 - 334) / 12, (y + 0.5 - 243) / 12.5
      if dx * dx + dy * dy < 1 then px(q, x, y, y < 246 and ((y % 5 < 2) and RE[2] or RE[1]) or y < 250 and (x % 3 == 0 and RE[1] or RE[2]) or CO[2]) end end end
    disc(q, 336, 228, 4.4, function(d, dx, dy) return dx - dy > 1 and RE[3] or RE[2] end)
  end, function(x, y) return y < 235 and CO[6] or GL[1] end)
  -- its mother, with a blanket round both
  fig(function(q)
    poly(q, { {352, 362}, {350, 288}, {356, 262}, {368, 248}, {386, 243}, {404, 246}, {420, 260}, {430, 284}, {434, 362} }, function(x, y)
      local s = (x - 392) / (1 + (y - 240) * 0.012)
      local c = DU[1]
      if abs(floor(s) % 17) < 2 then c = INK elseif abs(floor(s) % 17) < 4 then c = DU[2] end
      if x > 398 and x < 413 and y > 262 and y < 277 then c = (x == 399 or x == 412 or y == 263 or y == 276) and ((x + y) % 3 == 0 and CO[5] or TE[1]) or TE[2] end -- a patch
      return c
    end)
  end, lamp)
  fig(function(q)
    for y = 218, 252 do for x = 372, 402 do local dx, dy = (x + 0.5 - 387) / 12.6, (y + 0.5 - 235) / 14
      if dx * dx + dy * dy < 1 then local s = sin((x - 387) * 0.5 + (y - 235) * 0.16); px(q, x, y, y > 246 and CO[3] or s > 0.6 and CO[3] or s > -0.3 and CO[2] or CO[1]) end end end
  end, function(x, y) return x > 384 and CO[6] or CO[5] end)
  fig(function(q)
    for y = 246, 290 do local n = (y - 246) % 7; local w = 3.4 + sin(n / 7 * pi) * 1.6 - (y > 280 and (y - 280) * 0.3 or 0)
      for x = -5, 5 do if abs(x + 0.5) < w then px(q, 389 + x + round(sin(y * 0.09) * 1.4), y, (n + abs(x)) % 7 < 2 and CO[1] or x > 0 and CO[4] or CO[3]) end end end
    rect(q, 387, 281, 6, 2, RE[3])
  end, function() end)
  fig(function(q) -- her arm round the child
    L.limb(q, 368, 262, 338, 272, 7, 5.4, { INK, DU[1], DU[1], DU[2] }, 0); L.limb(q, 338, 272, 322, 268, 5.2, 4, { INK, DU[1], DU[1], DU[2] }, 0)
    disc(q, 318, 266, 4.4, function(d, dx, dy) return dy < 0 and CO[5] or CO[4] end)
  end, function(x, y) return x < 323 and CO[6] or DU[3] end)

  -- the old man and the candle
  part(im, function(q) rect(q, 486, 274, 56, 90, CO[2]); rect(q, 486, 274, 56, 2, CO[4]); rect(q, 498, 274, 26, 2, CO[5]); for i = 0, 2 do rect(q, 486, 290 + i * 18, 56, 1, INK) end end)
  part(im, function(q)
    rect(q, 503, 271, 16, 2, CO[4]); rect(q, 505, 273, 12, 1, CO[3]); rect(q, 517, 269, 4, 2, CO[4])
    rect(q, 508, 253, 6, 18, CO[5]); rect(q, 508, 253, 6, 4, CO[6]); rect(q, 508, 253, 2, 18, CO[6]); rect(q, 507, 256, 1, 5, CO[6]); rect(q, 513, 258, 1, 13, CO[4])
  end)
  fig(function(q)
    poly(q, { {546, 362}, {542, 290}, {545, 268}, {552, 254}, {566, 247}, {584, 250}, {600, 262}, {612, 284}, {618, 362} }, function(x, y)
      local d = sqrt((x - FX) ^ 2 + ((y - FY) * 0.8) ^ 2)
      if d < 42 then return CO[3] elseif d < 50 then return CO[2] end
      return (x - y * 0.3) % 23 < 2 and INK or (x - y * 0.3) % 23 < 4 and DU[2] or DU[1] end)
  end, function(x, y) return x > 570 and (y < 268 and DU[3] or DU[2]) or y < 262 and CO[4] or nil end)
  fig(function(q) -- head, bent over the light
    poly(q, { {544, 226}, {560, 220}, {570, 226}, {573, 238}, {569, 250}, {558, 258}, {548, 258}, {542, 254}, {540, 247}, {541, 243}, {536, 241}, {540, 234}, {541, 229} }, function(x, y)
      if y > 243 and x < 556 then return x < 547 and CO[6] or CO[4] end -- beard
      if x < 545 then return GL[1] elseif x < 549 then return CO[5] elseif x < 554 then return CO[4] elseif x < 560 then return CO[3] end
      return CO[2] end)
    rect(q, 545, 236, 2, 2, INK); rect(q, 543, 234, 5, 1, CO[2]); rect(q, 556, 237, 3, 5, CO[4]); rect(q, 557, 238, 1, 3, CO[2])
    poly(q, { {541, 231}, {545, 222}, {558, 216}, {571, 220}, {575, 230}, {560, 231} }, function(x, y) return y > 228 and INK or x < 552 and CO[3] or (x + y) % 9 < 2 and DU[2] or DU[1] end) -- cap
    rect(q, 533, 229, 13, 3, CO[3]); rect(q, 533, 231, 13, 1, CO[5])
  end, function(x, y) return y < 236 and x > 545 and DU[3] or nil end)
  fig(function(q) -- finger and thumb
    L.limb(q, 568, 262, 547, 275, 7.6, 6.2, { M[1], M[1], M[2], M[3] }, 0); L.limb(q, 547, 275, 528, 257, 6, 4.4, { M[1], M[2], M[3], M[4] }, 0.08); L.limb(q, 529, 258, 527, 256, 4.6, 4.6, { M[2], M[3], M[5] }, 0.1)
    L.limb(q, 526, 253, 521, 247, 4, 3.4, { CO[4], CO[5], CO[6], GL[1] }, 0.05); L.limb(q, 521, 245, 514, 243, 1.8, 1.4, { CO[5], CO[6], GL[2] }, 0.1); L.limb(q, 521, 250, 515, 251, 1.7, 1.3, { CO[5], CO[6], GL[2] }, 0.1)
  end, function(x, y) return nil end)
  for j, w in ipairs{ 1, 1, 3, 3, 3, 3 } do rect(im, FX - w // 2, 244 + j, w, 1, GL[2]); if j > 3 then px(im, FX, 244 + j, SE[6]) end end
  rect(im, FX, 251, 1, 2, INK)
  save("3f", {{"room", im}})
end

-- 4. THE PUMP IS GONE ---------------------------------------------------------------------------------------------------
-- The platform of Line 4 on the morning after. Daylight comes down the shaft on the place where the pump stood.
-- The hero seen half from behind, twice as large as in the game. Drawn looking right, with the light from the upper right; the picture turns him round.
local function traveller()
  local w, h = 150, 150
  local im = new(w, h)
  local G = 142 -- the ground
  local function piece(fn) local q = new(w, h); fn(q); L.outline(q, INK); im:drawImage(q, Point(0, 0)) end
  local function rim(q, c, x0) -- one bright line where the daylight touches
    local src = q:clone()
    for y = 0, h - 1 do for x = x0 or 0, w - 1 do if solid(src, x, y) and not solid(src, x + 1, y) and not solid(src, x + 1, y - 1) then px(q, x, y, c) end end end
  end
  local function limb(q, a, b, r1, r2, ramp, bias, detail) L.limb(q, a[1], a[2], b[1], b[2], r1, r2, ramp, bias, detail) end
  -- legs: first the far one
  local function leg(hip, knee, ankle, bias)
    piece(function(q) limb(q, hip, knee, 9.6, 7.8, R.dusk, bias) end)
    piece(function(q) limb(q, knee, ankle, 7.4, 6.2, CO, bias - 0.2, function(t, s, i) local b = (t * 5.2 + s * 0.35) % 1; if b < 0.16 then return CO[max(1, i - 2)] end end); rim(q, CO[6]) end)
    piece(function(q)
      local x, y = ankle[1], ankle[2]
      poly(q, { {x - 7, y - 3}, {x + 7, y - 3}, {x + 8, y + 6}, {x + 14, y + 9}, {x + 16, y + 13}, {x + 15, y + 16}, {x - 8, y + 16}, {x - 8, y + 6} }, function(a, b)
        if b > y + 13 then return RU[1] end
        local l = (a - x) * 0.05 - (b - y - 5) * 0.09 + bias
        return l > 0.4 and RU[4] or l > -0.3 and RU[3] or RU[2] end)
      rect(q, x - 8, y + 2, 16, 2, RU[1]); rect(q, x - 8, y + 2, 16, 1, RU[2]); rim(q, CO[6])
    end)
  end
  leg({86, 98}, {92, 114}, {91, 126}, -0.08)
  leg({70, 98}, {69, 115}, {66, 126}, -0.18)
  -- the far side of the coat
  piece(function(q) poly(q, { {84, 52}, {100, 60}, {104, 84}, {109, 106}, {100, 110}, {84, 104} }, function(x, y) return x > 101 and CO[5] or CO[3] end); rim(q, SE[6]) end)
  -- the coat from behind
  piece(function(q)
    poly(q, { {62, 54}, {74, 48}, {92, 49}, {100, 57}, {101, 78}, {98, 86}, {104, 108}, {99, 113}, {95, 109}, {90, 115}, {84, 110}, {79, 117}, {73, 111}, {66, 116}, {61, 110}, {54, 113}, {58, 90}, {59, 78}, {57, 62} }, function(x, y)
      local t = (x - 57) / 46
      local f = y > 86 and sin((x - 80) * (0.52 - (y - 86) * 0.006) + 0.6) or sin(x * 0.4 + y * 0.12) * 0.4
      local l = t * 3.2 + f * 0.9 + 1.1 - (y > 84 and y < 90 and 0.8 or 0)
      if y > 86 and abs(x - 80 - (y - 86) * 0.05) < 1 then return CO[1] end
      return CO[clamp(floor(l), 1, 5)]
    end)
    for x = 57, 101 do local y = 84 + round(sin((x - 57) / 44 * pi) * 2); if solid(q, x, y) then px(q, x, y - 1, RU[3]); px(q, x, y, RU[2]); px(q, x, y + 1, RU[1]) end end -- belt
    rect(q, 88, 83, 6, 6, GL[1]); rect(q, 89, 84, 4, 4, RU[1])
    for _, a in ipairs{ {63, 98}, {93, 96} } do for i = 0, 4 do px(q, a[1] + i, a[2] + i % 2, CO[6]) end end -- mended
    rim(q, SE[6], 92)
  end)
  -- the pack: blanket roll on top, bottle at the side, a tin mug that swings
  piece(function(q)
    poly(q, { {53, 62}, {60, 57}, {78, 57}, {84, 63}, {85, 84}, {81, 92}, {58, 92}, {52, 86} }, function(x, y)
      local t = (x - 52) / 33 - (y - 57) / 90
      return t > 0.72 and M[5] or t > 0.4 and M[4] or t > 0.05 and M[3] or M[2] end)
    poly(q, { {54, 60}, {82, 60}, {84, 72}, {78, 76}, {60, 76}, {53, 72} }, function(x, y) return y > 73 and M[2] or (x - 54) / 30 > 0.75 and M[6] or (x - 54) / 30 > 0.35 and M[5] or M[4] end) -- flap
    for _, x in ipairs{ 60, 76 } do rect(q, x, 58, 3, 24, RU[2]); rect(q, x + 2, 58, 1, 24, RU[4]); rect(q, x - 1, 78, 5, 4, GL[1]); rect(q, x, 79, 3, 2, RU[1]) end
    rect(q, 58, 84, 22, 1, M[2]); rect(q, 58, 85, 22, 1, M[5])
    rim(q, M[6], 80)
  end)
  piece(function(q) limb(q, {53, 55}, {82, 53}, 6.4, 6.4, { DU[1], DU[2], DU[3], SE[3], SE[4] }, 0.02, function(t, s) if abs(t - 0.26) < 0.045 or abs(t - 0.8) < 0.045 then return s < 0 and RU[4] or RU[2] end end); disc(q, 53, 55, 4, function(d) return floor(d) % 2 == 0 and DU[3] or DU[1] end) end)
  piece(function(q) limb(q, {50, 68}, {49, 84}, 4.6, 5, { TE[1], TE[2], TE[3], TE[5] }, 0); rect(q, 48, 60, 5, 5, SE[4]); rect(q, 51, 60, 2, 5, SE[6]) end)
  piece(function(q) rect(q, 61, 93, 9, 8, SE[3]); rect(q, 66, 93, 3, 8, SE[5]); rect(q, 61, 93, 9, 1, SE[6]); rect(q, 58, 95, 3, 1, SE[4]); rect(q, 58, 96, 1, 3, SE[4]); rect(q, 58, 99, 3, 1, SE[4]) end)
  -- the arm on our left hangs down
  piece(function(q) limb(q, {60, 58}, {48, 76}, 7.4, 6, CO, -0.16) end)
  piece(function(q) limb(q, {48, 76}, {46, 94}, 6, 4.8, { SE[1], SE[2], SE[3], SE[4], SE[5] }, -0.02, function(t, s, i) if abs(t - 0.24) < 0.05 or abs(t - 0.82) < 0.05 then return RU[2] end end); disc(q, 46, 98, 5, function(d, dx, dy) return dx > 1.5 and RU[4] or dx > -2 and RU[3] or RU[2] end) end)
  -- goggle and mask look out at the far side of the hood: he looks up
  piece(function(q) poly(q, { {84, 16}, {91, 16}, {96, 26}, {98, 40}, {90, 44} }, CO[1]); limb(q, {90, 35}, {97, 34}, 4.6, 3.8, { SE[1], SE[1], SE[2], SE[3], SE[4] }, -0.04); disc(q, 98, 34, 2.2, TE[3]) end)
  piece(function(q) disc(q, 92.5, 23, 7, function(d, dx, dy) return d > 5.2 and (dx - dy > 4 and SE[4] or SE[2]) or (dx > 0.4 and dx < 3 and dy > -3.6 and dy < -1) and SE[6] or dx - dy > 0 and TE[5] or TE[4] end) end)
  piece(function(q)
    poly(q, { {66, 46}, {61, 37}, {61, 26}, {65, 18}, {73, 12}, {82, 10}, {88, 12}, {91, 19}, {91, 28}, {94, 37}, {97, 45}, {92, 51}, {82, 53}, {73, 52} }, function(x, y)
      local l = (x - 62) / 32 * 3 - (y - 11) / 40 * 2.4 + 2.9 + sin(x * 0.45 - y * 0.4) * 0.5
      if abs(x - 70 - (y - 12) * 0.2 - sin(y * 0.1) * 2) < 0.9 and y > 15 then return CO[2] end -- seam
      return CO[clamp(floor(l), 2, 6)]
    end)
    poly(q, { {86, 11}, {91, 14}, {92, 22}, {92, 29}, {95, 37}, {98, 45}, {93, 47}, {89, 38}, {86, 27}, {84, 17} }, function(x, y) return x > 90 + (y - 20) * 0.12 and CO[3] or CO[6] end)
    rim(q, SE[6], 84)
    for x = 68, 92 do local y = 0; while y < 40 and not solid(q, x, y) do y = y + 1 end; if y < 24 then px(q, x, y, x > 74 and SE[6] or CO[6]) end end
  end)
  -- scarf: wound twice, knotted behind, the ends in the draught
  local WOOL = { RE[1], RE[2], RE[3], RE[3], RE[4] }
  piece(function(q) limb(q, {70, 52}, {54, 60}, 4.6, 4.4, WOOL, 0.04); limb(q, {54, 60}, {42, 58}, 4.4, 4, WOOL, 0.04); limb(q, {42, 58}, {33, 64}, 4, 3.4, WOOL, 0.04); for i = 0, 3 do rect(q, 28 - i % 2, 62 + i * 2, 4, 1, RE[3]) end end)
  piece(function(q) limb(q, {69, 53}, {60, 68}, 4.6, 4.2, WOOL, 0); limb(q, {60, 68}, {60, 82}, 4.2, 3.6, WOOL, 0); for i = 0, 3 do rect(q, 57 + i * 2, 85, 1, 4 - i % 2, RE[3]) end end)
  piece(function(q)
    for y = 43, 56 do for x = 62, 101 do local dx, dy = (x + 0.5 - 81.5) / 18.6, (y + 0.5 - 49 - (x - 81) * -0.05) / 6.2
      if dx * dx + dy * dy < 1 then local f = (y - (x - 81) * -0.05 + sin(x * 0.3) * 1.2) % 5; px(q, x, y, f < 1 and RE[1] or dx > 0.62 and RE[4] or f < 2.4 and dx > -0.3 and RE[4] or dx < -0.6 and RE[2] or RE[3]) end end end
    disc(q, 69, 51, 4.8, function(d, dx, dy) return dx - dy > 1.4 and RE[4] or dx - dy > -3 and RE[3] or RE[2] end)
    rim(q, SE[5], 94)
  end)
  -- the blade over the shoulder, and the arm that holds it
  piece(function(q)
    rbox(q, 60.5, 27.5, 44, 112, 22, function(u, v) -- u from the point to the end of the handle; v: back of the blade to its edge
      if u > 78 then
        if abs(v - 9.5) > 2.8 then return nil end
        return u > 108 and SE[4] or (floor(u / 3) % 2 == 0 and CO[2] or (v < 9 and RU[4] or RU[3]))
      end
      local a, b = 5.5, 16
      if u < 13 then a = a + (13 - u) * 0.8 end
      if u < 22 then b = b - (22 - u) * 0.1 end
      if u > 40 and u < 44 or u > 23 and u < 26 or u > 58 and u < 60 then b = b - 3 end -- chips
      if v < a or v > b then return nil end
      if u > 72 then return (v > 7 and v < 14 and floor(u) % 3 == 0) and SE[5] or RU[2] end
      if v < a + 1.6 then return SE[5] elseif v > b - 3 then return SE[6] end
      if (abs(u - 66) < 1.4 or abs(u - 50) < 1.4) and abs(v - 9.6) < 1.4 then return RU[1] end
      if n2(u, v * 1.6, 9, 211) > 0.62 and u > 26 and u < 66 then return RU[4] end
      return v < 10 and SE[3] or SE[4]
    end)
  end)
  piece(function(q) limb(q, {93, 59}, {106, 76}, 7.6, 6.2, CO, -0.02); rim(q, SE[6]) end)
  piece(function(q) limb(q, {106, 76}, {102, 65}, 6, 5, { SE[1], SE[2], SE[3], SE[4], SE[5] }, 0.05, function(t, s, i) if abs(t - 0.3) < 0.08 then return RU[2] end end); rim(q, SE[6]) end)
  piece(function(q) disc(q, 99, 62, 5.6, function(d, dx, dy) return dx - dy > 2.6 and RU[5] or dx - dy > -2 and RU[4] or RU[3] end); for i = 0, 2 do line(q, 96 + i * 3, 59 - i, 97 + i * 3, 63 - i, RU[2]) end end)
  return im
end

if want("4") then
  L.seed(41)
  local VX, HY, FO, EYE = 330, 132, 400, 2.0       -- far point, lens, eye over the platform (metres)
  local XL, XR, SP, CR, ZE = -4.6, 7, 2.5, 3.9, 31 -- left and right wall, where the vault begins, how far it rises, the end wall
  local XM, HW = (XL + XR) / 2, (XR - XL) / 2
  local LAMP, SPOT, HOLE = { -2.3, 2.6, 11 }, { 2.4, 0.2, 7.5 }, { 5.3, 4.8, 11.4 } -- a cold lamp, where the daylight lands, where it comes in
  local function light(X, h, z)
    local function from(p, k, soft) return k / (1 + ((X - p[1]) ^ 2 + (h - p[2]) ^ 2 + (z - p[3]) ^ 2) * soft) end
    return 1.1 + from(LAMP, 2.1, 0.13) + from(SPOT, 2.4, 0.14) + from(HOLE, 3.2, 0.2) - max(0, z - 14) * 0.02
  end
  -- What does a look in this direction meet? The height of the look is e0 + e1 * z.
  local function cast(rx, e0, e1)
    local best, kind = ZE, "end"
    if e1 < 0 and e0 > 0 and -e0 / e1 < best then best, kind = -e0 / e1, "floor" end
    local z = rx < 0 and XL / rx or rx > 0 and XR / rx or 1e9
    if z < best and e0 + e1 * z <= SP then best, kind = z, rx < 0 and "left" or "right" end
    local a = (rx / HW) ^ 2 + (e1 / CR) ^ 2
    local b = -2 * XM * rx / HW ^ 2 + 2 * (e0 - SP) * e1 / CR ^ 2
    local c = (XM / HW) ^ 2 + ((e0 - SP) / CR) ^ 2 - 1
    local q = b * b - 4 * a * c
    if q > 0 then z = (-b + sqrt(q)) / (2 * a); if z > 0 and z < best and e0 + e1 * z > SP then best, kind = z, "vault" end end
    return kind, best, rx * best, e0 + e1 * best
  end
  -- Colour of a place in the station, and which stone it belongs to.
  local function stone(kind, z, X, h, e1)
    local lv, id, ramp = 1, 0, S
    if kind == "floor" then
      local i, j = floor(X / 1.1), floor(z / 1.1)
      id = i * 131 + j * 7
      lv = light((i + 0.5) * 1.1, 0, (j + 0.5) * 1.1) + 0.5 + noise(i, j, 1, 171) * 0.8
      if X > -2.72 and X < -2.42 then ramp = CO; id = 90000 + floor(z / 0.5); lv = lv + 0.6 elseif X < -2.95 then return DU[1], 0 end
      local e = sqrt(((X - SPOT[1]) / 2.35) ^ 2 + ((z - SPOT[3]) / 1.7) ^ 2) + (n2(X * 20, z * 20, 9, 173) - 0.5) * 0.12
      if e < 1 then lv = max(lv + 2.6, 5.6 + noise(i, j, 1, 171)) elseif e < 1.1 then lv = lv + 1.2 end
    elseif kind == "end" then
      local d = sqrt((X - 1.6) ^ 2 + max(0, h - 1.6) ^ 2)
      if d < 1.9 and h < 3.5 then id = 70000 + floor(h / 0.34); return (h < 2.2 - abs(X - 1.6) * 0.05 and h % 0.34 < 0.12) and SE[3] or DU[3], id end -- stairs, with some morning on them
      lv = 1.4; id = floor(h / 0.8) * 50 + floor(X / 1.4 + (floor(h / 0.8) % 2) * 0.5)
      if d < 2.3 then lv = 2.6; id = 71000 end
      ramp = DU; lv = lv
    else
      local zz = z % 4.2
      local rib = zz < 0.75
      local u, v
      if kind == "vault" then
        local t = math.atan((h - SP) / CR, (X - XM) / HW) / pi * 15
        u, v = t, z / 0.95
        local j = floor(u); local i = floor(v + (j % 2) * 0.5)
        id = 20000 + j * 211 + i
        local tm, zm = (j + 0.5) / 15 * pi, (i + 0.5 - (j % 2) * 0.5) * 0.95
        lv = light(XM + HW * cos(tm), SP + CR * sin(tm), zm) + noise(i, j, 1, 175) * 0.8 - 0.2
        local gone = ((j + 0.5 - 3.4) / 2) ^ 2 + ((zm - 11) / 2.5) ^ 2 < 0.8 + noise(i, j, 1, 179) * 0.5 -- the shaft: here it came down, and went up again
        if gone then
          local k = 13.6 / z                              -- its far wall
          local X2, h2 = X * k, h + (e1 or 0) * (13.6 - z)
          local r = floor(h2 / 0.27)
          local q = X2 / 0.62 + (r % 2) * 0.5
          local up = h2 - X2 * 0.32 + noise(floor(q), r, 1, 180) * 1.1 -- the light comes from the upper left
          if h2 / 0.27 % 1 < 0.13 or q % 1 < 0.06 then return up > 4.6 and SE[5] or up > 3.6 and S[7] or S[6], 30000 end
          return up > 4.9 and SE[6] or up > 4.3 and TE[6] or up > 3.7 and SE[5] or S[7], 30000
        end
        if rib and not (zz > 0.2 and ((t - 3.4) / 2) ^ 2 + ((z - 11) / 2.5) ^ 2 < 0.9) then id = 40000 + floor(t) * 31 + floor(z / 4.2); lv = lv + 0.9 + noise(floor(t), floor(z / 4.2), 1, 176) * 0.4; if zz < 0.14 then lv = lv + 0.8; id = id + 7000 end end
      else
        local side = kind == "left" and 0 or 500
        local j = floor(h / 0.42); local i = floor(z / 0.95 + (j % 2) * 0.5)
        id = 50000 + side + j * 97 + i * 3
        lv = light(X, (j + 0.5) * 0.42, (i + 0.5 - (j % 2) * 0.5) * 0.95) + noise(i + side, j, 1, 177) * 0.8 - 0.2
        local dz = zz - 2.5
        local arch = abs(dz) < 1.2 and h < 0.95 + sqrt(1.44 - dz * dz) * 0.95
        local ring = abs(dz) < 1.45 and h < 0.95 + sqrt(1.45 ^ 2 - dz * dz) * 0.98
        if rib then id = 60000 + side + j * 5 + floor(z / 4.2); lv = lv + 0.8; if zz < 0.14 then lv = lv + 0.8; id = id + 3000 end
        elseif arch then
          if kind == "left" then return h < 0.5 + noise(z * 3, 1, 1, 178) * 0.7 and INK or DU[1], 1 end
          lv = lv - 0.9; if abs(dz) > 1.02 then lv = lv - 0.6 end
        elseif ring then id = 65000 + side + floor(math.atan(h - 0.95, dz) * 4); lv = lv + 0.5
        elseif h > 1.62 and h < 2.2 then ramp = TE; j = floor(h / 0.29); i = floor(z / 0.5 + (j % 2) * 0.5); id = 80000 + side + j * 97 + i * 3; lv = lv * 0.62 + 0.6 end
      end
    end
    local f = floor(lv)
    return ramp[clamp(f, 1, #ramp)], id, ramp, f
  end

  local hall, water, camp, beam, base, me = new(), new(), new(), new(), new(), new()
  local function shore(z) return -1.35 + (noise(z * 10, 1, 13, 181) - 0.5) * 1.3 + (noise(z * 10, 1, 4, 182) - 0.5) * 0.4 + max(0, 8 - z) * 0.3 end
  local prev, gap = {}, {}
  for y = 0, H - 1 do
    local left
    gap[y] = {}
    for x = 0, W - 1 do
      local rx, ry = (x + 0.5 - VX) / FO, (y + 0.5 - HY) / FO
      local kind, z, X, h = cast(rx, EYE, -ry)
      local wet = kind == "floor" and X < shore(z)
      if not wet then
        local c, id, ramp, f = stone(kind, z, X, h, -ry)
        if ramp and z < 19 then
          if left and left ~= id or prev[x] and prev[x] ~= id then c = ramp[max(1, min(f, #ramp) - 1)]; if f <= 1 then c = INK end -- the gap between two stones
          end
        end
        if kind == "floor" and X < shore(z) + 0.25 then c = ramp[max(1, min(f, #ramp) - 1)] end
        px(hall, x, y, c)
        gap[y][x] = id == 30000
        left = id; prev[x] = id
      else left = nil; prev[x] = nil end
    end
  end
  for y = 0, HY do for x = VX + 60, W - 1 do -- the vault is thick: its broken edge shows towards the far side
    if gap[y][x] then
      local dx, dy = VX - x, HY - y; local l = sqrt(dx * dx + dy * dy); dx, dy = dx / l, dy / l
      for k = 1, 10 do local a, b = round(x + dx * k), round(y + dy * k)
        if gap[b] and not gap[b][a] then px(hall, x, y, k > 9 and S[7] or (floor(x / 7) + floor(y / 5)) % 3 == 0 and S[4] or S[5]); break end end
    elseif y > 0 and x < W - 1 and (gap[y][x + 1] or gap[y - 1][x] or gap[y][x - 1]) then px(hall, x, y, S[7]) end
  end end

  -- black water: it mirrors the vault, the camp and the lamp
  local DIM = {}
  local function dim(ramp, to) for i, c in ipairs(ramp) do DIM[c] = to[i] end end
  dim({ INK }, { INK }); dim(S, { INK, INK, S[1], S[2], S[3], S[4], S[5] }); dim(DU, { INK, DU[1], DU[2] }); dim(TE, { INK, TE[1], TE[1], TE[2], TE[4], SE[5] }); dim(SE, { INK, S[1], S[3], S[4], S[6], SE[5] })
  dim(CO, { INK, CO[1], CO[2], CO[3], CO[4], CO[5] }); dim(RE, { INK, RE[1], RE[2], RE[3] }); dim(M, { INK, INK, M[1], M[2], M[3], M[4] }); dim(RU, { INK, RU[1], RU[2], RU[3], RU[4] })
  local mir = new() -- things that stand on the platform, upside down
  local function stand(im, foot) -- put something there, and its mirror image
    camp:drawImage(im, Point(0, 0))
    local b = im:shrinkBounds()
    for y = b.y, b.y + b.height - 1 do for x = b.x, b.x + b.width - 1 do local c = L.at(im, x, y); if app.pixelColor.rgbaA(c) > 0 then px(mir, x, 2 * foot - y, c) end end end
  end
  local LXP, LYP = round(VX + LAMP[1] * FO / LAMP[3]), round(HY + (EYE - LAMP[2]) * FO / LAMP[3])

  local function at(X, h, z) return round(VX + X * FO / z), round(HY + (EYE - h) * FO / z) end
  -- far away two people carry a bed up to the stairs
  do
    local q = new()
    for i, x in ipairs{ 333, 366 } do rect(q, x, 142, 7, 13, INK); disc(q, x + 3.5, 139, 3, INK); rect(q, x + (i == 1 and 0 or 1), 154, 2, 10, INK); rect(q, x + (i == 1 and 5 or 4), 154, 2, 10, INK) end
    rect(q, 334, 147, 38, 2, INK); rect(q, 340, 149, 1, 5, INK); rect(q, 364, 149, 1, 5, INK); rect(q, 343, 145, 20, 2, DU[2])
    stand(q, 164)
  end
  -- the name of the station
  do
    local q = new()
    for _, x in ipairs{ 332, 383 } do rect(q, x, 34, 1, 44, S[4]) end
    part(q, function(o) rect(o, 325, 76, 66, 17, TE[2]); rect(o, 325, 76, 66, 1, TE[3]); rect(o, 326, 78, 64, 1, S[5]); rect(o, 326, 90, 64, 1, S[5]); text(o, "LINE 4", 336, 80, 2, S[7]); rect(o, 386, 84, 5, 9, RU[2]); rect(o, 325, 88, 4, 5, RU[2]) end)
    camp:drawImage(q, Point(0, 0))
  end
  -- camp beds: head at the left. sleep: somebody is in it
  local function bed(x, foot, w, r, sleep)
    local q = new()
    local h = round(w * 0.2)
    part(q, function(o)
      for _, a in ipairs{ 0.16, 0.84 } do local c = x + round(w * a); line(o, c - h // 2, foot - 1, c + h // 2, foot - h, S[5]); line(o, c + h // 2, foot - 1, c - h // 2, foot - h, S[4]) end
      rect(o, x, foot - h - 2, w, 2, S[6])
      for i = 0, w - 1 do
        local t = i / w
        local up = t < 0.2 and 3 + sin(t * 5 * pi) * 2 or sleep and 4 + sin((t - 0.2) / 0.8 * pi) ^ 0.7 * w * 0.1 + (t > 0.86 and 2 or 0) or 3 + sin(t * 9) * 0.8
        local hang = t > 0.24 and round(3 + noise(i, foot, 9, 191) * h * 0.7) or 0
        for y = foot - h - 2 - round(up), foot - h - 1 + hang do
          local v = y - (foot - h - 2 - round(up))
          local c = t < 0.2 and (v < 2 and SE[5] or SE[4]) or r[v < 1 and 4 or v < 3 and 3 or (floor(i / 5 + y * 0.12) % 3 == 0) and 1 or 2]
          px(o, x + i, y, c)
        end
      end
      if sleep then disc(o, x + w * 0.13, foot - h - 7, w * 0.055, function(d, dx, dy) return dy < 0 and CO[4] or CO[3] end) end
    end)
    stand(q, foot)
  end
  bed(296, 184, 50, { DU[1], DU[2], DU[3], SE[3] }, true)
  bed(398, 183, 46, { RE[1], RE[1], RE[2], RE[3] })
  bed(352, 199, 62, { M[1], M[2], M[3], M[4] }, true)
  bed(294, 217, 80, { CO[2], CO[3], CO[4], CO[5] })
  -- a woman in a blanket, and the child with the red hat
  do
    local q = new()
    part(q, function(o) L.limb(o, 312, 203, 303, 205, 4.4, 4, { INK, DU[1], DU[2] }, 0); L.limb(o, 303, 205, 303, 215, 3.4, 2.6, { INK, DU[1], DU[2] }, 0); rect(o, 298, 214, 8, 3, RU[2]) end)
    part(q, function(o) poly(o, { {309, 178}, {318, 173}, {327, 177}, {333, 192}, {335, 207}, {306, 207}, {305, 192} }, function(x, y) local f = (x - 319) / (1 + (y - 174) * 0.03); return x < 309 + (y - 176) * -0.1 + 2 and SE[4] or floor(f) % 6 == 0 and DU[1] or floor(f) % 6 < 3 and DU[3] or DU[2] end) end)
    part(q, function(o) disc(o, 317, 169, 6, function(d, dx, dy) return dx < -2.6 and (dy > -1 and CO[5] or CO[4]) or dx < 0 and CO[3] or CO[2] end); disc(o, 322, 165, 3, CO[2]) end)
    rect(q, 304, 190, 5, 4, SE[5]); rect(q, 305, 187, 1, 2, S[6]) -- something hot in a mug
    part(q, function(o) poly(o, { {334, 189}, {341, 187}, {348, 190}, {350, 207}, {332, 207} }, function(x, y) return x < 336 and SE[3] or (x + y) % 7 < 2 and TE[1] or TE[2] end); rect(o, 335, 206, 4, 8, DU[2]); rect(o, 341, 206, 4, 8, DU[1]) end)
    part(q, function(o) disc(o, 340, 183, 5, function(d, dx, dy) return dy > 1.4 and (dx < 0 and CO[5] or CO[3]) or dx < -1 and RE[4] or RE[3] end); disc(o, 341, 177, 2.2, RE[4]) end)
    stand(q, 217)
  end
  -- somebody has found out what the water is good for
  do
    local q = new()
    line(q, 268, 193, 212, 158, CO[4]); line(q, 268, 194, 240, 176, CO[4])
    for y = 159, 238 do if y % 5 ~= 0 then px(q, 212 - round(sin((y - 158) / 80 * pi) * 2), y, S[5]) end end
    part(q, function(o) rect(o, 277, 207, 17, 14, S[3]); rect(o, 277, 207, 3, 14, S[5]); rect(o, 276, 206, 19, 2, S[6]) end) -- on a bucket
    part(q, function(o) L.limb(o, 284, 204, 270, 203, 4.6, 4.4, { INK, CO[1], CO[2], CO[3] }, 0); L.limb(o, 270, 203, 270, 217, 3.8, 3, { INK, CO[1], CO[2], CO[3] }, 0); rect(o, 263, 217, 10, 4, INK); rect(o, 263, 217, 10, 1, S[4]) end)
    part(q, function(o) poly(o, { {276, 182}, {284, 176}, {292, 180}, {297, 194}, {295, 208}, {278, 208}, {274, 194} }, function(x, y) return x < 278 and S[6] or x < 281 and S[4] or (x - y // 3) % 7 < 1 and S[1] or S[3] end) end)
    part(q, function(o) L.limb(o, 284, 184, 276, 195, 3.8, 3.2, { S[1], S[2], S[3], S[4] }, 0); L.limb(o, 276, 195, 268, 193, 3, 2.4, { S[1], S[2], S[3], S[4] }, 0); disc(o, 267, 193, 2.4, CO[5]) end)
    part(q, function(o) disc(o, 281, 171, 5.6, function(d, dx, dy) return dx < -3 and CO[5] or dx < -1 and CO[4] or CO[2] end); rect(o, 273, 166, 15, 2, S[3]); rect(o, 276, 162, 9, 4, S[4]); rect(o, 276, 162, 3, 4, S[5]); rect(o, 276, 174, 5, 3, S[6]) end) -- hat and grey beard
    stand(q, 221)
  end
  -- the lamp
  do
    local q = new()
    rect(q, LXP, 0, 1, LYP - 8, S[2]); rect(q, LXP + 1, 0, 1, LYP - 8, INK)
    part(q, function(o) rect(o, LXP - 2, LYP - 10, 5, 4, S[4]); for j = 0, 6 do rect(o, LXP - 4 - j, LYP - 6 + j, 9 + j * 2, 1, j == 6 and S[6] or S[4]); rect(o, LXP + 1 + j // 2, LYP - 6 + j, 3 + j // 2, 1, S[5]) end end)
    rect(q, LXP - 8, LYP + 1, 17, 1, SE[5]); rect(q, LXP - 6, LYP + 2, 13, 2, SE[6]); rect(q, LXP - 4, LYP + 4, 9, 1, TE[6])
    camp:drawImage(q, Point(0, 0))
  end

  for y = HY, H - 1 do
    local d = y - HY; local v = 45 * math.log(1 + d * 0.022)
    for x = 0, W - 1 do if not solid(hall, x, y) then
      local u = (x - VX) / (8 + d * 0.42) + 300
      local n = noise(u, v, 1, 185) * 0.6 + noise(u * 2.3, v * 1.6, 1, 186) * 0.4
      local dy = (n - 0.5) * (3 + d * 0.16)
      local mx, my = clamp(x + round((noise(u * 1.4, v * 2.2, 1, 187) - 0.5) * (1 + d * 0.06)), 0, W - 1), clamp(round(y + dy), 0, H - 1)
      local c
      if solid(mir, mx, my) then c = L.at(mir, mx, my) else c = stone(cast((mx + 0.5 - VX) / FO, -EYE, (y + dy + 0.5 - HY) / FO)) end
      c = DIM[c] or c
      local zf = EYE * FO / (y + 0.5 - HY); local Xf = (x + 0.5 - VX) * zf / FO
      if Xf > -2.74 and Xf < -2.42 and zf < 15 and n < 0.55 then c = n < 0.42 and CO[4] or CO[3] end -- the yellow line at the edge is already under it
      local g = abs(x + 0.5 - LXP) -- the lamp, drawn out long
      if y > HY + 60 and g < 5 + d * 0.03 and n > 0.47 then c = n > 0.56 and SE[6] or SE[5] elseif y > HY + 56 and g < 10 + d * 0.09 and n > 0.58 then c = SE[4] elseif y > HY + 50 and g < 20 + d * 0.12 and n > 0.64 then c = S[5] end
      px(water, x, y, c)
    end end
  end
  calm(water, HY)
  for y = HY + 30, H - 1 do for x = 1, W - 2 do if solid(water, x, y) and solid(hall, x + 1, y) then px(water, x, y, S[5]); px(water, x - 1, y, S[4]) end end end -- its edge

  -- daylight in the dusty air
  local COLD = {
    { [INK] = S[1], [S[1]] = S[2], [S[2]] = S[3], [S[3]] = S[4], [S[4]] = S[5], [S[5]] = S[6], [S[6]] = S[7], [S[7]] = SE[5], [DU[1]] = DU[2], [DU[2]] = DU[3], [DU[3]] = SE[3], [TE[1]] = TE[2], [TE[2]] = TE[3], [TE[3]] = TE[4], [SE[3]] = SE[4] },
    { [INK] = S[3], [S[1]] = S[3], [S[2]] = S[4], [S[3]] = S[5], [S[4]] = SE[3], [S[5]] = S[6], [S[6]] = S[7], [S[7]] = SE[5], [DU[1]] = DU[3], [DU[2]] = SE[3], [DU[3]] = SE[4], [TE[1]] = TE[3], [TE[2]] = TE[4], [TE[3]] = TE[4], [SE[3]] = SE[4] },
    { [INK] = S[4], [S[1]] = S[5], [S[2]] = SE[3], [S[3]] = S[6], [S[4]] = S[6], [S[5]] = SE[4], [S[6]] = SE[4], [S[7]] = SE[5], [DU[1]] = SE[3], [DU[2]] = SE[4], [DU[3]] = SE[4], [TE[1]] = TE[4], [TE[2]] = TE[4], [TE[3]] = TE[5], [SE[3]] = SE[4] } }
  local thick = {}
  for y = 0, H - 1 do thick[y] = {}; for x = 380, W - 1 do
    local rx, ry = (x + 0.5 - VX) / FO, (y + 0.5 - HY) / FO
    local _, far = cast(rx, EYE, -ry)
    local sum, z1 = 0, min(far, 14)
    for i = 0, 79 do
      local z = 4.5 + (z1 - 4.5) * (i + 0.5) / 80
      local X, h = rx * z, EYE - ry * z
      local t = h / HOLE[2]
      if h > 0 and t < 1.06 then
        local a, b = (X - lerp(SPOT[1], HOLE[1], t)) / lerp(2.2, 1.5, t), (z - lerp(SPOT[3], HOLE[3] - 0.3, t)) / lerp(1.55, 1.8, t)
        if a * a + b * b < 1 then sum = sum + (z1 - 4.5) / 80 * (0.75 + t * 0.6) end
      end
    end
    thick[y][x] = sum > 2.7 and 3 or sum > 1.5 and 2 or sum > 0.3 and 1 or 0
  end end
  for y = 0, H - 1 do for x = 384, W - 5 do -- even its edges out
    local n = { [0] = 0, 0, 0, 0 }
    for j = -3, 3 do local r = thick[clamp(y + j, 0, H - 1)]; for i = -3, 3 do local v = r[x + i]; n[v] = n[v] + 1 end end
    local lv = 0; for v = 1, 3 do if n[v] > n[lv] then lv = v end end
    if lv > 0 then local c = COLD[lv][L.at(hall, x, y)]; if c then px(beam, x, y, c) end end
  end end
  for y = LYP + 2, HY + 88 do for x = 150, 350 do -- and the lamp's own small light
    local t = (y - LYP) / 100
    local w = 9 + t * 62
    local g, r = abs(x + 0.5 - LXP), sqrt((x + 0.5 - LXP) ^ 2 + (y - LYP) ^ 2)
    if (g < w or r < 20) and not solid(water, x, y) then local c = COLD[(g < w * 0.55 and t < 0.6 or r < 12) and 2 or 1][L.at(hall, x, y)]; if c then px(beam, x, y, c) end end
  end end

  -- what fell down when it climbed out
  do
    L.seed(43)
    for _, q in ipairs{ {548, 189, 22, 12, -8}, {578, 193, 26, 15, 14}, {526, 193, 13, 8, 24}, {604, 199, 18, 11, -20}, {560, 202, 18, 11, 6}, {588, 207, 13, 8, -12}, {540, 205, 9, 6, 30}, {612, 210, 8, 5, 10}, {572, 212, 7, 4, -16} } do
      local x, y, w, h = q[1], q[2], q[3], q[4]
      part(base, function(o)
        local top = round(h * 0.42)
        rbox(o, x, y, q[5], w, h, function(u, v)
          if (u < 2 and v < 2) or (u > w - 3 and v > h - 3) or noise(u, v, 3, x) > 0.86 and (u < 2 or v > h - 2) then return nil end
          return v < 1 and SE[5] or v < top and S[7] or v == top and S[3] or u > w - 4 and S[6] or n2(u, v, 5, x) > 0.6 and S[3] or S[4] end)
      end)
    end
  end
  -- the base of the pump: concrete, four bent bolts, nothing on it
  local function top(u, v) -- a place on it: u from left to right, v from front to back, both 0 to 1
    local z = 6.6 + v * 1.7
    return at(1.5 + u * 1.95, 0.5, z)
  end
  local x0, y0 = top(0, 0); local x1 = top(1, 0); local x2, y2 = top(0, 1); local x3 = top(1, 1)
  local yb = select(2, at(0, 0, 6.6)); local yc = select(2, at(0, 0, 8.3))
  poly(base, { {x0, yb - 2}, {x1, yb - 2}, {x1 - 14, yb + 9}, {x0 - 24, yb + 9}, {x2 - 14, yc + 2}, {x2, yc} }, S[3]) -- its shadow
  part(base, function(o)
    poly(o, { {x0, y0}, {x2, y2}, {x2, yc}, {x0, yb} }, function(x, y) return (x + y * 2) % 23 < 2 and S[3] or S[5] end)
    rect(o, x0, y0, x1 - x0, yb - y0, S[4])
    for y = y0, yb - 1 do for x = x0, x1 - 1 do
      local n = n2(x, y, 14, 193)
      local c = n > 0.66 and S[3] or S[4]
      if y == y0 then c = SE[5] elseif y == y0 + 1 then c = S[6] elseif y > yb - 4 then c = S[2] elseif y > yb - 10 and noise(x, 1, 7, 194) * 8 > yb - 4 - y then c = S[3] end
      if x == x0 then c = S[6] end
      if noise(x, 5, 5, 195) > 0.72 and y - y0 < noise(x, 6, 3, 196) * 26 then c = y - y0 < 4 and RU[3] or RU[2] end -- rust has run down
      px(o, x, y, c)
    end end
    for i = 0, 6 do local a, b = x0 + 74 + i * 2 - (i % 3) * 3, y0 + 3 + i * 4; line(o, a, b, a + 2 - (i % 2) * 4, b + 4, S[1]) end -- a crack
    poly(o, { {x0, y0}, {x1, y0}, {x3, y2}, {x2, y2} }, function(x, y) return n2(x, y * 2.4, 16, 197) > 0.62 and S[7] or SE[5] end)
  end)
  do -- the clean place where it stood, and the rust round it
    local function quad(m) local a, b = top(m, m); local c = top(1 - m, m); local d, e = top(m, 1 - m); local f = top(1 - m, 1 - m); return { {a, b}, {c, b}, {f, e}, {d, e} } end
    poly(base, quad(0.13), function(x, y) return (x + y) % 5 == 0 and RU[4] or RU[3] end)
    poly(base, quad(0.19), function(x, y) return n2(x, y * 2.4, 10, 199) > 0.66 and SE[5] or SE[6] end)
  end
  local function bolt(u, v, lean, h)
    local x, y = top(u, v)
    part(base, function(o)
      for j = 0, h do local t = j / h; local bx = x + round(lean * t ^ 2.2); rect(o, bx - 1, y - j, 3, 1, S[5]); px(o, bx, y - j, j % 2 == 0 and SE[5] or S[6]); px(o, bx + 1, y - j, S[3]) end
      rect(o, x - 3, y - 2, 7, 3, S[5]); rect(o, x - 3, y - 2, 7, 1, SE[5]); rect(o, x + 2, y - 1, 2, 2, S[3])
    end)
  end
  bolt(0.1, 0.88, -5, 11); bolt(0.9, 0.88, 7, 12); bolt(0.08, 0.16, -8, 14); bolt(0.92, 0.16, 9, 15)
  -- torn pipes: one from the water, one from above
  part(base, function(o)
    L.limb(o, 272, 233, 384, 231, 6.2, 6.4, { S[1], S[3], S[4], S[5], S[6] }, 0.02, function(t, s) if t > 0.22 and t < 0.38 and s > -0.5 and s < 0.7 then return s > 0.3 and RU[2] or RU[3] end end)
    rect(o, 336, 224, 5, 18, S[4]); rect(o, 336, 224, 5, 2, S[6]); rect(o, 340, 225, 1, 17, S[2])
    rect(o, 265, 222, 6, 22, S[4]); rect(o, 265, 222, 2, 22, S[6]); rect(o, 265, 222, 6, 1, S[7]); rect(o, 270, 223, 1, 21, S[2]) -- the flange it hung on
    for _, y in ipairs{ 225, 232, 239 } do rect(o, 263, y, 2, 2, S[5]) end
    for j = -6, 6 do local e = round(abs(j) * 0.4 + noise(j + 9, 1, 2, 201) * 7); for i = 0, e do px(o, 384 + i, 231 + j, i == e and SE[5] or RU[3]) end end
    disc(o, 385, 231, 4, INK)
  end)
  part(base, function(o)
    L.limb(o, 486, -8, 486, 128, 6.4, 6.4, { S[1], S[2], S[3], S[5], S[6] }, 0.02, function(t, s) if (t > 0.55 and t < 0.7 or t > 0.2 and t < 0.27) and s > -0.7 and s < 0.5 then return RU[2] end end)
    for _, y in ipairs{ 26, 88 } do rect(o, 477, y, 18, 5, S[4]); rect(o, 477, y, 18, 1, S[7]); rect(o, 477, y + 4, 18, 1, S[2]) end
    for i = -6, 6 do local e = round(3 + noise(i + 9, 3, 2, 203) * 10 + (i > 2 and i * 0.8 or 0)); for j = 0, e do px(o, 486 + i + (i > 2 and j // 4 or 0), 128 + j, j == e and SE[6] or i < -2 and RU[2] or i < 3 and S[1] or S[5]) end end
  end)
  for _, q in ipairs{ {484, 150, 4}, {485, 171, 5}, {484, 196, 6} } do rect(base, q[1], q[2], 1, q[3], SE[6]); px(base, q[1], q[2] + q[3], TE[6]); px(base, q[1] + 1, q[2] + q[3] - 1, SE[5]) end -- it still drips
  do local x, y = 484, 214; for i = -7, 7 do if abs(i) > 4 then px(base, x + i, y, SE[3]) end; if abs(i) < 5 then px(base, x + i, y + 2, SE[3]); px(base, x + i, y - 2, SE[3]) end end; px(base, x - 4, y - 5, SE[6]); px(base, x + 5, y - 6, SE[6]); px(base, x + 2, y - 4, TE[6]) end
  -- the ladder it bent, and what grows down from the street
  do
    local function lx(y) return 566 - round((y / 110) ^ 3 * 16) end
    for y = 0, 112 do local x = lx(y); if y < 106 then rect(base, x, y, 2, 1, S[2]); px(base, x - 1, y, S[6]) end; rect(base, x + 12, y, 2, 1, S[2]); px(base, x + 11, y, S[6]); if y % 10 == 6 and y ~= 66 and y < 104 then rect(base, x + 2, y, 9, 2, S[2]); rect(base, x + 2, y, 9, 1, S[6]) end end
    for i, q in ipairs{ {470, 22}, {476, 34}, {531, 30}, {537, 48}, {543, 24}, {590, 40}, {597, 58}, {604, 30}, {612, 20} } do
      for y = 0, q[2] do local x = q[1] + round(sin(y * 0.13 + i) * 1.6); px(base, x, y, y > q[2] * 0.6 and M[4] or M[3]); if y % 4 == i % 4 then px(base, x + 1, y, M[5]); px(base, x + 1, y + 1, M[4]) elseif y % 4 == (i + 2) % 4 then px(base, x - 1, y, M[4]); px(base, x - 1, y + 1, M[3]) end end
    end
  end
  -- cables, cut
  for i, q in ipairs{ {500, 74, 5}, {508, 101, -4} } do local ex; for y = 0, q[2] do ex = q[1] + round(sin(y / q[2] * 2.4) * q[3]); rect(base, ex, y, 2, 1, INK); if y % 9 == 3 then px(base, ex + 1, y, S[4]) end end; rect(base, ex, q[2] + 1, 1, 4, GL[1]); rect(base, ex + 1, q[2] + 1, 1, 2, GL[2]) end

  -- the hero, at the edge of the light
  do
    local HX, HF = 652, 270
    for y = HF - 5, H - 1 do local w = y < HF + 6 and 34 * sqrt(max(0, 1 - ((y - HF) / 6) ^ 2)) or 0; local v = y > HF and 21 + (y - HF) * 0.16 or 0; for x = -40, 40 do if abs(x) < w or abs(x + (y - HF) * 0.2) < v then px(me, HX + 2 + x, y, S[1]) end end end
    local t = traveller()
    for y = 0, t.height - 1 do for x = 0, t.width - 1 do local c = t:getPixel(x, y); if app.pixelColor.rgbaA(c) > 0 then px(me, HX + 78 - x, HF - 142 + y, c) end end end
  end
  save("4", {{"hall", hall}, {"water", water}, {"beam", beam}, {"camp", camp}, {"base", base}, {"hero", me}})
end

-- in front: a pillar, pipes under the roof, and what the camp has already packed
if want("4f") then
  L.seed(47)
  local im = new()
  -- pillar on the left, its right edge towards the lamp
  local function pillar(x0, x1, lit)
    for y = 0, H - 1 do for x = x0, x1 do
      local row = floor((y + 9) / 27)
      local cut = (x - x0 + (row % 2) * 31) % 62
      local c = n2(x, y, 26, 221) > 0.62 and S[2] or S[1]
      if (y + 9) % 27 == 0 or cut == 0 then c = INK elseif (y + 9) % 27 == 1 or cut == 1 then c = S[2] end
      local e = lit > 0 and x1 - x or x - x0
      if e < 9 then c = e == 0 and S[4] or e < 3 and S[3] or e == 8 and INK or (y + 9) % 27 == 0 and INK or S[2] end
      px(im, x, y, c)
    end end
  end
  pillar(-20, 166, 1)
  -- an old notice on it
  part(im, function(q)
    rect(q, 84, 112, 40, 54, CO[3]); rect(q, 84, 112, 40, 1, CO[4]); rect(q, 123, 112, 1, 54, CO[5]); poly(q, { {84, 166}, {94, 166}, {84, 154} }, S[1])
    disc(q, 104, 130, 11, function(d) return d > 8.6 and RE[2] or CO[4] end); rect(q, 93, 128, 23, 4, TE[2])
    for i = 0, 3 do rect(q, 90, 146 + i * 4, 28 - (i * 7) % 11, 1, CO[1]) end
  end)
  -- pipes and cables along the roof
  part(im, function(q) L.limb(q, -10, 5, 452, 1, 7, 7, { INK, S[1], S[2], S[3], S[4] }, -0.06, function(t, s) if t > 0.5 and t < 0.56 and abs(s) < 0.7 then return RU[1] end end); for _, x in ipairs{ 60, 196, 330 } do rect(q, x, -4, 7, 19, S[2]); rect(q, x + 5, -4, 2, 19, S[4]); rect(q, x, 14, 7, 1, S[1]) end end)
  local function rope(a, b, y0, y1, sag) for x = a, b do local t = (x - a) / (b - a); local y = round(lerp(y0, y1, t) + sin(t * pi) * sag); rect(im, x, y, 1, 2, INK); if x % 5 == 0 then px(im, x, y, S[3]) end end end
  rope(150, 336, 9, 9, 15); rope(200, 462, 9, -4, 25)
  for i, q in ipairs{ {178, 22}, {184, 32}, {190, 17}, {286, 20}, {293, 30}, {299, 14}, {408, 26}, {414, 40}, {420, 20} } do
    for y = 10, 10 + q[2] do local x = q[1] + round(sin(y * 0.16 + i) * 1.5); px(im, x, y, M[2]); if y % 4 == i % 4 then px(im, x + 1, y, M[3]); px(im, x + 1, y + 1, M[2]) elseif y % 4 == (i + 2) % 4 then px(im, x - 1, y, M[2]) end end
  end
  -- packed and ready: suitcases, a rolled mattress, a cage with its bird
  local function case(x, y, w, h, r)
    part(im, function(q)
      for v = 0, h - 1 do for u = 0, w - 1 do
        if not ((u < 2 or u > w - 3) and (v < 1 or v > h - 2)) then
          local c = r[2]
          if v < 2 or u < 2 then c = r[4] elseif v > h - 4 then c = r[1] elseif u > w - 4 then c = r[1] elseif (u + v) % 19 < 2 then c = r[3] end
          if v == floor(h * 0.36) then c = INK end
          if (u > w * 0.2 and u < w * 0.2 + 5 or u > w * 0.8 - 5 and u < w * 0.8) then c = v % 9 == 4 and r[1] or r[3]; if abs(v - h * 0.36) < 3 then c = GL[1] end end
          px(q, x + u, y + v, c)
        end
      end end
      rect(q, x + w // 2 - 7, y - 4, 14, 2, r[2]); rect(q, x + w // 2 - 7, y - 4, 2, 4, r[3]); rect(q, x + w // 2 + 5, y - 4, 2, 4, r[2])
    end)
  end
  pillar(858, 960, -1)
  case(752, 262, 96, 60, { CO[1], CO[2], CO[3], CO[4] })
  case(764, 230, 72, 30, { RE[1], RE[1], RE[2], RE[3] })
  case(846, 246, 84, 70, { TE[1], TE[1], TE[2], TE[3] })
  part(im, function(q) for y = 208, 226 do for x = 774, 830 do local dx, dy = (x - 790) / 1, (y - 217); if x > 783 or dx * dx + dy * dy < 92 then local v = (y - 208) / 19; px(q, x, y, v < 0.14 and S[5] or x % 8 < 2 and DU[2] or v < 0.4 and S[4] or v < 0.8 and S[3] or S[2]) end end end
    disc(q, 783, 217, 9.4, function(d) return floor(d) % 3 == 0 and DU[2] or S[5] end); for _, x in ipairs{ 798, 820 } do rect(q, x, 208, 3, 19, RU[2]); rect(q, x, 208, 3, 2, RU[4]) end end)
  do -- the cage
    local cx, y0, y1 = 872, 196, 245
    for i = -4, 4 do local x = cx + i * 4; local top = y0 + round((i / 4.4) ^ 2 * 12); rect(im, x, top, 1, y1 - top, i < -1 and S[6] or S[4]) end
    for x = cx - 17, cx + 17 do px(im, x, y0 + round(((x - cx) / 17.6) ^ 2 * 12), S[5]) end
    rect(im, cx - 17, 222, 35, 1, S[4]); rect(im, cx - 18, y1 - 3, 37, 4, S[3]); rect(im, cx - 18, y1 - 3, 37, 1, S[6]); rect(im, cx - 2, y0 - 5, 5, 1, S[5]); rect(im, cx - 2, y0 - 4, 1, 4, S[5]); rect(im, cx + 2, y0 - 4, 1, 4, S[5])
    L.stamp(im, { "..ggg..", ".gkggg.", "ygggggg", "..gggGG", "...gGGG", "....l..", }, { g = GL[2], G = GL[1], k = INK, y = CO[4], l = CO[4] }, cx - 5, 216)
  end
  save("4f", {{"front", im}})
end
