-- Draws the boss of the glasshouse: the gardener's begonias, which nobody has watered for eleven years. They found something else.
-- The body is one figure; the heads, and the stems they sit on, are separate so that the game can bend them (see begonia.ts).
-- pieces: begonia begonia-head begonia-root glass-begonias
-- NOTE: running this again overwrites hand edits made in those files.
local ROOT, ONLY = app.params.root, app.params.only
local F = dofile(ROOT .. "/art/scripts/figures.lua")(ROOT, ONLY)
local L, R, INK, HOT, CORE, DIM = F.L, F.R, F.INK, F.HOT, F.CORE, F.DIM
local X, Y, rad, pol, limb, with, build = F.X, F.Y, F.rad, F.pol, F.limb, F.with, F.build
local cos, sin, floor, ceil, abs, min, max, pi = math.cos, math.sin, math.floor, math.ceil, math.abs, math.min, math.max, math.pi

local STEM = { R.moss[1], R.moss[2], R.moss[3], R.moss[4], R.moss[5], R.moss[5], R.moss[6] }
local PETAL = { R.red[1], R.red[2], R.red[3], R.red[3], R.red[4], R.red[4], R.red[4] }
local INNER = { R.red[1], R.red[1], R.red[2], R.red[2], R.red[3], R.red[3] }
local BULB = { R.coat[1], R.coat[2], R.coat[3], R.coat[4], R.coat[4], R.coat[5], R.coat[6] }
local ROOTS = { R.coat[1], R.coat[2], R.coat[3], R.coat[4], R.coat[5], R.coat[5] }
local CLAY = { R.rust[1], R.rust[2], R.rust[3], R.rust[4], R.rust[4], R.rust[5] }
local DRY = { R.coat[1], R.coat[2], R.coat[3], R.rust[3], R.coat[4], R.coat[5] }

local function P(x) return L.round(X(x) - 0.5) end
local function Q(y) return L.round(Y(y) - 0.5) end
local function dot(img, x, y, c) L.px(img, P(x), Q(y), c) end
-- Calls fn(u, v) for every pixel around (x, y), u along the angle and v to its left; whatever it returns is drawn.
local function around(img, x, y, ang, r, fn)
  local ca, sa = cos(rad(ang)), sin(rad(ang))
  for j = floor(Y(y) - r), ceil(Y(y) + r) do for i = floor(X(x) - r), ceil(X(x) + r) do
    local dx, dy = i + 0.5 - X(x), Y(y) - j - 0.5
    local c = fn(dx * ca + dy * sa, -dx * sa + dy * ca, ca, sa)
    if c then L.px(img, i, j, c) end
  end end
end
local function blob(img, x, y, rx, ry, ang, ramp, bias, detail)
  around(img, x, y, ang, max(rx, ry) + 1, function(u, v, ca, sa)
    local a, b = u / rx, v / ry
    if a * a + b * b > 1 then return end
    local i = L.shade(ramp, a * ca - b * sa, -(a * sa + b * ca), bias)
    return detail and detail(u, v, i) or ramp[i]
  end)
end

-- LEAVES: lopsided, as begonias have them, dark with silver spots on top and red underneath --------------------------------------------------
-- o.bend: how much it droops. o.turn: 1 seen flat, less from the side. o.under: we see its back. o.dry: 0 fresh, 1 dead.
local function leaf(img, x, y, ang, len, wide, o)
  o = o or {}
  local dry, turn = o.dry or 0, o.turn or 1
  local function half(t, big) local s = big and 0.2 or 0.04; local q = L.clamp((t + s) / (1 + s), 0, 1); return wide * turn * (big and 0.62 or 0.4) * sin(pi * q ^ 0.72) ^ 0.8 end
  local px, py = x, y
  local a0, sky = ang, o.sky or (cos(rad(ang)) > 0 and 1 or -1) -- the half that faces the sky
  for i = -floor(len * 0.4), floor(len * 2) do
    local u = i / 2
    local t = u / len
    local a = a0 + (o.bend or 0) * max(0, t) ^ 1.3
    local bx, by
    if u <= 0 then bx, by = pol(x, y, a0, u) else px, py = pol(px, py, a, 0.5); bx, by = px, py end
    for side = -1, 1, 2 do
      local big = (side > 0) == not o.flip
      local w = half(t, big)
      w = w + (L.noise(u, side * 9, 3.1, 5) - 0.5) * 2.2 * min(1, w / 4)
      if u >= 0 or big then for j = 0, floor(w * 2) do
        local v = j / 2
        local gx, gy = pol(bx, by, a + 90 * side, v)
        local lit = side == sky
        local c
        if dry > 0.55 then
          local n = L.noise(u + x, v * side + y, 4, 31)
          c = DRY[L.clamp((lit and 4 or 3) + (n > 0.66 and 1 or n < 0.3 and -1 or 0), 1, 6)]
          if v < 0.8 then c = R.coat[5] elseif v > w - 1.2 then c = R.coat[2] end
        else
          local vein = (u - v * 0.9) % 10 < 1
          if o.under then
            c = R.red[(lit and 3 or 2)]; if vein or v < 0.8 then c = R.red[lit and 4 or 3] end; if v > w - 1.1 then c = R.moss[4] end
          else
            c = R.moss[lit and 4 or 3]
            if lit and v > w * 0.55 and L.noise(u, v, 5, 7) > 0.45 then c = R.moss[5] end
            if not lit and v > w * 0.6 then c = R.moss[2] end
            if vein then c = R.moss[lit and 3 or 2] end
            local du, dv = (u - v * 0.45 + (side > 0 and 3 or 0)) % 9 - 4.5, v / turn % 7 - 4
            if du * du + dv * dv < (dry > 0.2 and 0.7 or 2.4) and v > 1.4 and v < w - 1.6 and t < 0.93 then c = lit and (du < 0 and dv > 0 and R.steel[6] or R.steel[5]) or R.steel[4] end
            if v < 0.8 then c = R.red[lit and 4 or 3] elseif v > w - 1.1 then c = lit and R.moss[6] or R.red[2] end
            if dry > 0.2 and L.noise(u + x, v, 5, 33) > 0.9 - dry then c = R.coat[4] end
          end
        end
        dot(img, gx, gy, c)
      end end
    end
  end
end
-- A stem from (x, y) to where the leaf begins, then the leaf
local function frond(img, x, y, l, sway, grow, dry, droop)
  local g = grow or 1
  local tx, ty = x + (l[1] - x) * g, y + (l[2] - y) * g - (droop or 0) * 34 * g
  tx = tx + sway * 0.25
  local mx, my = (x + tx) / 2 + (tx - x) * 0.05, (y + ty) / 2 + abs(tx - x) * 0.16
  local ramp = (dry or 0) > 0.55 and DRY or { R.red[1], R.red[2], R.red[2], R.red[3], R.red[4] }
  limb(img, x, y, mx, my, 2, 1.7, ramp, 0.05); limb(img, mx, my, tx, ty, 1.7, 1.5, ramp, 0.05)
  local out = l[1] < x and 1 or -1 -- which way it falls
  leaf(img, tx, ty, l[3] + sway + (droop or 0) * out * 46, l[4] * g, l[5] * g, { bend = (l.bend or 30) * out + sway * 1.5 + (droop or 0) * out * 40, turn = l.turn, under = l.under, flip = l.flip, dry = dry, sky = cos(rad(l[3])) > 0 and 1 or -1 })
end

-- THE POT AND WHAT CAME OUT OF IT --------------------------------------------------------------------------------------------------------------
local SMALL = { A = { "010", "101", "111", "101", "101" }, B = { "110", "101", "110", "101", "110" }, E = { "111", "100", "110", "100", "111" }, G = { "011", "100", "101", "101", "011" }, O = { "010", "101", "101", "101", "010" }, N = { "101", "111", "111", "101", "101" }, I = { "1", "1", "1", "1", "1" }, S = { "011", "100", "010", "001", "110" } }
local function pot(img, y, broken)
  for v = 0, 41 do -- from the rim down
    local rim = v < 8
    local w = rim and 51 or 47 - (v - 8) * 0.16
    for u = -floor(w), floor(w) do
      local s = u / w
      local n = L.noise(u + 60, v, 6, 41) * 0.6 + L.noise(u + 60, v, 2.3, 42) * 0.4
      local k = 4 - (s > 0.55 and 1 or 0) - (s > 0.86 and 1 or 0) + (s < -0.2 and s > -0.8 and 1 or 0)
      if rim then k = k + (v == 0 and 2 or v == 1 and 1 or v >= 6 and -2 or 0) elseif v < 11 then k = k - 2 elseif v == 41 then k = 1 end
      if n > 0.66 then k = k - 1 end
      local c = CLAY[L.clamp(k, 1, 6)]
      if n < 0.27 and not rim then c = v > 26 and R.moss[3] or R.coat[5] end -- moss below, lime above
      if not rim and v % 13 == 6 and abs(s) < 0.97 then c = CLAY[max(1, k - 1)] end
      local gap = false
      if broken then
        local edge = abs(u - 3 - (L.noise(v, 3, 4, 43) - 0.5) * 12) - (4 + v * 0.44 + (L.noise(v, 9, 3, 44) - 0.5) * 6)
        gap = edge < 0
        if not gap and edge < 1.4 then c = R.rust[5] end
        local e2 = abs(u + 34 - (L.noise(v, 5, 4, 45) - 0.5) * 9) - max(0, 5 - v * 0.3)
        if e2 < 0 then gap = true end
        if abs(u - 31 - (L.noise(v, 7, 3, 46) - 0.5) * 8) < 0.8 then c = R.rust[1] end
      end
      if not gap then dot(img, u, y + 42 - v, c) end
    end
  end
  if not broken then -- the label the gardener made
    L.rect(img, P(-17), Q(y + 26), 35, 9, R.glow[1]); L.rect(img, P(-17), Q(y + 26), 35, 1, R.glow[2]); L.rect(img, P(-17), Q(y + 18), 35, 1, R.coat[3])
    local x = P(-15)
    for ch in ("BEGONIAS"):gmatch"." do local g = SMALL[ch]; for r, row in ipairs(g) do for i = 1, #row do if row:sub(i, i) == "1" then L.px(img, x + i - 1, Q(y + 24) + r - 1, R.coat[1]) end end end; x = x + #g[1] + 1 end
  end
end
local LEAVES = { -- where the leaf begins, its angle, length, width
  back = { { -44, 128, 128, 60, 36, bend = 44, turn = 0.9, flip = true }, { 42, 132, 50, 58, 36, bend = 40, turn = 0.9 }, { 4, 126, 96, 46, 30, bend = 10, turn = 0.8, under = true } },
  mid = { { -76, 104, 172, 60, 38, bend = 40, turn = 1, flip = true }, { 74, 108, 10, 62, 38, bend = 42, turn = 1 } },
  front = { { -58, 74, 200, 52, 32, bend = 26, turn = 0.85, under = true, flip = true }, { 56, 76, -16, 54, 34, bend = 30, turn = 0.95 }, { -28, 88, 226, 42, 28, bend = 10, turn = 0.9, flip = true }, { 26, 90, -44, 40, 26, bend = 12, turn = 0.9 } },
}
-- p.grow: how far everything has come out. p.t: phase of the swaying. p.dry, p.droop: 0..1. p.heat: it glows down into the roots. p.squeeze: the bulb presses down.
local function body(im, p)
  local g, t, dry, droop = p.grow or 1, p.t or 0, p.dry or 0, p.droop or 0
  local base = p.y or 0
  pot(im.pot, base, p.broken ~= false)
  if p.broken == false then -- as it was found
    for i, f in ipairs{ { -30, 150, 24 }, { -12, 118, 30 }, { 10, 66, 28 }, { 30, 24, 24 }, { -4, 200, 20 } } do
      local x2, y2 = pol(f[1], base + 42, 90 + (f[2] - 90) * 0.4, 14 + (i * 7) % 9)
      limb(im.front, f[1] * 0.8, base + 40, x2, y2, 1.4, 1.1, DRY, 0.05)
      leaf(im.front, x2, y2, f[2], f[3], 15, { bend = f[2] > 90 and 80 or -80, dry = 1, turn = 0.8, flip = f[2] > 90 })
    end
    for i = -40, 40 do dot(im.pot, i, base + 42 + floor(L.noise(i, 0, 5, 51) * 3), R.coat[i % 5 == 0 and 3 or 2]) end
    return
  end
  local q = p.squeeze or 0
  local h = g < 0.25 and g * 4 or 1
  -- The bulb, swollen far beyond its pot
  local function bark(salt) return function(u, v, i)
    local n = L.noise(u * 0.7 + salt, v * 1.7 + salt, 6, 61)
    if n > 0.7 then return BULB[min(7, i + 1)] elseif n < 0.26 then return BULB[max(1, i - 2)] end
    if L.noise(u + salt, v, 3, 62) > 0.8 then return R.moss[4] end
    if abs((v + sin(u * 0.2 + salt) * 2) % 11) < 1 then return BULB[max(1, i - 1)] end
  end end
  local by = base + 26 + 30 * h - q * 5
  blob(im.bulb, 0, by - 14, 26, 30 * h, 0, BULB, -0.12, bark(5))
  blob(im.bulb, -20, by + 2, (24 + q * 4) * h, (21 - q * 3) * h, 12, BULB, 0, bark(17))
  blob(im.bulb, 21, by, (25 + q * 4) * h, (22 - q * 3) * h, -10, BULB, -0.04, bark(29))
  blob(im.bulb, 0, by + 12, (27 + q * 3) * h, (21 - q * 3) * h, 0, BULB, 0.06, bark(41))
  -- Roots through the cracks and over the floor
  for i, r in ipairs{ { -8, 34, -54, 9, -96, 2, 6 }, { 10, 30, 52, 10, 92, 2, 6 }, { 2, 24, -20, 5, -44, 1, 5 }, { 8, 20, 28, 5, 54, 1, 5 }, { -34, 40, -58, 22, -74, 3, 4 }, { 34, 42, 60, 24, 78, 3, 4 } } do
    local k = min(1, max(0, g * 2.2 - 0.15 * i))
    if k > 0 then
      local mx, my = L.lerp(r[1], r[3], min(1, k * 1.6)), L.lerp(r[2], r[4], min(1, k * 1.6))
      local w = r[7]
      limb(im.roots, r[1], base + r[2], mx, base + my, w, w * 0.75, dry > 0.55 and DRY or ROOTS, 0, function(s, c, n) if floor(s * 22 + c * 2) % 5 == 0 then return ROOTS[max(1, n - 1)] end end)
      if k > 0.6 then local e = (k - 0.6) / 0.4; limb(im.roots, mx, base + my, L.lerp(r[3], r[5], e), base + L.lerp(r[4], r[6], e), w * 0.75, 1, dry > 0.55 and DRY or ROOTS, 0) end
      if p.heat and p.heat > 0 then
        for s = 0, 40 do local a = s / 40; local x, y = a < 0.5 and L.lerp(r[1], r[3], a * 2) or L.lerp(r[3], r[5], a * 2 - 1), a < 0.5 and L.lerp(r[2], r[4], a * 2) or L.lerp(r[4], r[6], a * 2 - 1)
          if a < p.heat * 1.2 then dot(im.glow, x, base + y + 1 + sin(s * 1.1) * 1.2, a > p.heat * 1.2 - 0.2 and CORE or HOT); if s % 3 == 0 then dot(im.glow, x, base + y - 1, DIM) end end end
      end
    end
  end
  if p.heat and p.heat > 0 then for k = -2, 2 do for s = 0, 34 do -- veins of the bulb
    local x, y = k * (5 + s * 0.26) + sin(s * 0.4 + k * 0.7) * 1.8, by + 24 - s * 1.25
    if s / 34 < p.heat * 1.3 and L.solid(im.bulb, P(x), Q(y)) then dot(im.glow, x, y, s % 7 < 3 and CORE or HOT); dot(im.glow, x + (k < 0 and 1 or -1), y, HOT); if s % 6 == 2 then for q = 1, 3 do dot(im.glow, x + q * (k < 0 and -1 or 1), y + q * 0.7, DIM) end end end
  end end end
  -- Collars the stems of the heads grow from
  local top = by + 28 * h
  if g > 0.3 then for i, c in ipairs{ { 0, top + 2, 11, 8 }, { -20, top - 8, 7, 6 }, { 21, top - 9, 7, 6 }, { -36, top - 24, 6, 5 }, { 37, top - 26, 6, 5 } } do blob(im.collars, c[1], c[2], c[3], c[4], 0, dry > 0.55 and DRY or STEM, 0.02, function(u, v, i) if v > c[4] * 0.45 then return R.red[3] end end) end end
  local lg = L.clamp((g - 0.35) / 0.65, 0, 1)
  if lg > 0.02 then
    for name, list in pairs(LEAVES) do for i, l in ipairs(list) do
      local late = L.clamp(lg * 1.5 - (name == "back" and 0 or name == "mid" and 0.2 or 0.45), 0, 1)
      if late > 0.05 then frond(im[name], l[1] * 0.3, top - (name == "front" and 16 or name == "mid" and 8 or 2), with(l, { l[1], l[2] + base + (top - 86) * 0.5 }), sin(t + i * 1.7 + #name) * 4, late, dry, droop) end
    end end
  end
  if p.shoot then -- there is always next spring
    limb(im.front, 8, top - 6, 11, top + 9, 1.2, 1, STEM, 0.1); leaf(im.front, 9, top + 1, 150, 9, 8, { bend = 20, flip = true }); leaf(im.front, 11, top + 6, 20, 8, 7, {})
    for i = 0, 3 do local x, y = pol(11, top + 12, i * 90 + 45, 2.4); blob(im.front, x, y, 2.4, 2.4, 0, PETAL, 0.25) end; dot(im.front, 11, top + 12, R.glow[2])
  end
end
local BODY = { "back", "bulb", "collars", "mid", "roots", "pot", "front", "glow" }
local function many(n, fn) local o = {}; for i = 0, n - 1 do o[i + 1] = fn(i, i / n * 2 * pi) end; return o end
local BODY_ANIMS = {
  { "idle", 170, many(6, function(i, t) return { t = t } end) },
  { "tellRoots", 140, { { t = 0, heat = 0.35, squeeze = 0.3 }, { t = 0.8, heat = 0.7, squeeze = 0.7 }, { t = 1.6, heat = 1, squeeze = 1 } } },
  { "roots", 110, { { t = 2, squeeze = 1.6, heat = 0.5, droop = 0.12 }, { t = 2.6, squeeze = 0.5, droop = 0.05 } } },
  { "limp", 190, many(3, function(i, t) return { t = t * 0.5, droop = 0.62 + 0.04 * sin(t), squeeze = 0.6 } end) },
  { "wake", 120, { { broken = false }, { grow = 0.06 }, { grow = 0.16 }, { grow = 0.3 }, { grow = 0.46 }, { grow = 0.62, t = 2 }, { grow = 0.8, t = 3 }, { grow = 0.94, t = 5 } } },
  { "death", 170, { { droop = 0.35, dry = 0.3, t = 1 }, { droop = 0.6, dry = 0.45, t = 2 }, { droop = 0.8, dry = 0.8, squeeze = 0.5, t = 2.5 }, { droop = 0.95, dry = 1, squeeze = 1, t = 3 } } },
  { "wreck", 1000, { { droop = 1, dry = 1, squeeze = 1.2, t = 3, shoot = true } } },
}
local tags = app.params.tags -- draws only some of it, for a quick look
local function some(list) if not tags or tags == "" then return list end; local o = {}; for _, a in ipairs(list) do if (" " .. tags .. " "):find(" " .. a[1] .. " ", 1, true) then o[#o + 1] = a end end; return o end
build("begonia", 320, 190, 160, 170, BODY, some(BODY_ANIMS), body)

-- HEADS -------------------------------------------------------------------------------------------------------------------------------------------
-- Feet: where the stem ends. p.a: where it looks. p.o: how far the mouth is open, 0..1. p.heat: it is about to do something. p.k: size.
local RIM = { R.red[4], R.glow[2], R.steel[6] }
-- A petal from (x, y). o.curl: 0 flat, 1 a cup seen from the side. o.back: we see the inside.
local function petal(img, x, y, ang, len, wide, o)
  o = o or {}
  local ramp = o.dry and DRY or o.back and INNER or PETAL
  around(img, x, y, ang, len + 2, function(u, v, ca, sa)
    local t = u / len
    if t < 0 or t > 1 then return end
    local w = wide * sin(pi * t ^ (o.fat or 0.62)) ^ 0.72
    w = w + (L.noise(u + ang, v > 0 and 9 or 1, 4, 71) - 0.5) * 1.6
    local s = v / max(w, 0.1)
    if abs(s) > 1 then return end
    local nx, ny = -s * sa * 0.9 + ca * (t - 0.45) * 0.7, -(s * ca * 0.9 + sa * (t - 0.45) * 0.7)
    if o.back then nx, ny = -nx, -ny end
    local i = L.shade(ramp, nx, ny, (o.bias or 0) + (t < 0.25 and -0.12 or 0))
    local edge = min(w - abs(v), (1 - t) * len * 0.8)
    if edge < 1.25 and t > 0.2 and not o.dry then return ny < 0.35 and (o.back and R.red[4] or R.glow[2]) or R.red[4] end
    if (abs(v) + u * 0.12) % 4.2 < 0.7 and t > 0.15 and t < 0.85 then i = max(1, i - 1) end
    return ramp[i]
  end)
end
local function teeth(img, x, y, ang, len, side, n, big)
  for i = 0, n - 1 do
    local h = big * (1 - 0.45 * i / n)
    local bx, by = pol(x, y, ang, len * (0.3 + 0.55 * i / (n - 1)))
    for j = 0, h do for k = -(1 - j / h) * 1.3, (1 - j / h) * 1.3, 0.5 do local a, b = pol(bx, by, ang, k); local c, d = pol(a, b, ang + 90 * side, j); dot(img, c, d, j > h - 1.5 and R.steel[6] or R.steel[5]) end end
  end
end
local function head(im, p)
  local a, o, k = p.a or 0, p.o or 0, p.k or 1
  local dry = p.dry
  -- petals around the mouth, the far ones first
  local flare = 0.5 + 0.5 * o
  local cx, cy = pol(0, 0, a, 5 * k)
  for _, q in ipairs{ { 118, 17 }, { -118, 16 }, { 74, 20 }, { -74, 19 } } do petal(im.ruff, cx, cy, a + q[1] * (1.08 - 0.12 * flare), q[2] * k * (0.8 + 0.3 * flare), 8.5 * k, { bias = -0.08, dry = dry }) end
  blob(im.neck, 0, 0, 7.5 * k, 7 * k, a, dry and DRY or STEM, 0.02, function(u, v, i) if u > 3 * k then return R.red[2] end end)
  -- lower jaw, throat, upper jaw
  local open = 6 + o * 38
  local lx, ly = pol(cx, cy, a - 90, 3 * k)
  local ux, uy = pol(cx, cy, a + 90, 3.4 * k)
  local la, ua = a - open * 0.55, a + open * 0.62
  if o > 0.12 then
    local tx, ty = pol(cx, cy, a, 8 * k)
    blob(im.throat, tx, ty, 9 * k, (3 + 7 * o) * k, a, { R.red[1], R.red[1], R.red[1], R.red[2] }, 0)
    for i = -1, 1 do -- stamens
      local sx, sy = pol(cx, cy, a + i * open * 0.28, 11 * k + abs(i))
      limb(im.throat, cx, cy, sx, sy, 0.9, 0.8, { R.glow[1], R.glow[1], R.coat[6] }, 0); blob(im.throat, sx, sy, 1.9 * k, 1.9 * k, 0, { R.glow[1], R.glow[1], R.glow[2], R.glow[2] }, 0.1)
    end
  end
  petal(im.lower, lx, ly, la, 25 * k, 8.5 * k, { fat = 0.5, bias = -0.05, dry = dry })
  petal(im.upper, ux, uy, ua, 28 * k, 10 * k, { fat = 0.5, bias = 0.06, dry = dry })
  if not dry then
    teeth(im.lower, lx, ly, la + 9, 24 * k, 1, 5, (3 + 2.5 * o) * k); teeth(im.upper, ux, uy, ua - 10, 26 * k, -1, 6, (3 + 3 * o) * k)
    for i, q in ipairs{ { 7, 3 }, { 12, 6 }, { 13, 1.5 }, { 18, 4 }, { 9, -2 }, { 21, 1 } } do local x, y = pol(ux, uy, ua, q[1] * k); local x2, y2 = pol(x, y, ua + 90, q[2] * k); if L.solid(im.upper, P(x2), Q(y2)) then dot(im.upper, x2, y2, R.steel[5]); if i % 2 == 0 then dot(im.upper, x2 + 1, y2, R.steel[5]) end end end
  end
  if p.heat and p.heat > 0 then -- it glows in the throat, and through the petals
    local tx, ty = pol(cx, cy, a, 9 * k)
    local r = (2.5 + 4.5 * p.heat) * k
    around(im.glow, tx, ty, a, r + 1, function(u, v) local d = u * u / (r * r) + v * v / (r * r * (0.35 + 0.65 * o)); if d < 1 then return d < 0.35 and CORE or d < 0.75 and HOT or DIM end end)
    for i = 0, 5 do for _, e in ipairs{ { lx, ly, la, 1 }, { ux, uy, ua, -1 } } do local x, y = pol(e[1], e[2], e[3] + 6 * e[4], (6 + i * 3.4) * k); if i < p.heat * 6 then dot(im.glow, x, y, HOT) end end end
  end
end
local HEAD = { "ruff", "neck", "throat", "lower", "upper", "glow" }
local ANGLES = { 75, 45, 15, -15, -45, -75 }
local function aims(o) local r = {}; for i, a in ipairs(ANGLES) do r[i] = with({ a = a }, o) end; return r end

-- THE GREAT BLOSSOM ----------------------------------------------------------------------------------------------------------------------------------
-- p.o: 0 a bud nothing gets through, 1 wide open.
local function blossom(im, p)
  local a, o, dry = p.a or 90, p.o or 0, p.dry
  local cx, cy = pol(0, 0, a, 8)
  local spread = o ^ 0.8
  -- far petals
  if o > 0.05 then
    for _, q in ipairs{ -62, 62, -24, 24 } do petal(im.ruff, cx, cy, a + q * spread, 40 - 4 * spread, 13 + 3 * spread, { back = true, bias = 0.1, dry = dry }) end
    -- the heart of it
    local hx, hy = pol(cx, cy, a, 6 + 11 * o)
    blob(im.throat, hx, hy, 9 + 5 * o, 10 + 7 * o, a, { R.red[1], R.red[1], R.red[2], R.red[2] }, 0)
    blob(im.throat, hx, hy, 5 + 6 * o, 6 + 7 * o, a, dry and DRY or { R.glow[1], R.glow[1], R.glow[1], R.glow[2], R.glow[2] }, 0.06, function(u, v, i) if not dry and (floor(u + 40) + floor(v + 40) * 2) % 5 == 0 then return R.coat[4] end end)
    if not dry then for i = -5, 5 do local x, y = pol(hx, hy, a + i * 24, 9 + 7 * o); local x2, y2 = pol(hx, hy, a + i * 24, 12.5 + 8 * o); L.line(im.throat, P(x), Q(y), P(x2), Q(y2), R.steel[5]); dot(im.throat, x2, y2, R.steel[6]) end end
  end
  -- near petals, lower at the sides
  for _, q in ipairs{ -96, 96 } do if o > 0.3 then petal(im.lower, cx, cy, a + q * (0.55 + 0.5 * spread), 33, 12, { bias = -0.02, dry = dry }) end end
  if o < 0.75 then
    for _, q in ipairs{ -1, 1 } do petal(im.lower, cx, cy, a + q * (7 + 50 * spread), 46 - 14 * o, 14 - 2 * o, { bias = -0.06, dry = dry }) end
    if o < 0.4 then petal(im.upper, cx, cy, a, 50 - 20 * o, 12 - 6 * o, { bias = 0.1, dry = dry }) end
  end
  blob(im.neck, 0, 0, 11, 10, a, dry and DRY or STEM, 0.02)
  for i = -2, 2 do local x, y = pol(0, 0, a + i * 40, 7); local x2, y2 = pol(x, y, a + i * 26, 11); limb(im.neck, x, y, x2, y2, 3.4, 0.8, dry and DRY or STEM, 0.08) end
  if p.heat and p.heat > 0 then
    for i = -3, 3 do for s = 0, 11 do local x, y = pol(cx, cy, a + i * 7 * (1 + spread * 2), 12 + s * 2.8); if s < p.heat * 12 then dot(im.glow, x, y, (s + i) % 4 == 0 and CORE or HOT); if s % 3 == 0 then dot(im.glow, x + 1, y, DIM) end end end end
    local hx, hy = pol(cx, cy, a, 6 + 11 * o); local r = 3 + 6 * p.heat
    around(im.glow, hx, hy, a, r + 1, function(u, v) local d = (u * u + v * v) / (r * r); if d < 1 then return d < 0.4 and CORE or d < 0.8 and HOT or DIM end end)
  end
end
local WIDE = { 90, 60, 30, 0, -28 }
local function turns(o) local r = {}; for i, a in ipairs(WIDE) do r[i] = with({ great = true, a = a }, o) end; return r end
-- Slices of stem: the game lays them one over the other along a curve, all the dark ones first.
local function slice(im, p)
  if p.dark then around(im.glow, 0, 0, 0, p.r + 2, function(u, v) if u * u + v * v <= (p.r + 1) ^ 2 then return INK end end)
  elseif p.leaf then leaf(im.glow, 0, 0, p.leaf, 17, 13, { bend = p.leaf > 90 and 40 or -40, flip = p.leaf > 90 })
  else around(im.glow, 0, 0, 0, p.r + 1, function(u, v) if u * u + v * v > p.r * p.r then return end; local ramp = p.dry and DRY or p.knot and { R.red[1], R.red[2], R.red[2], R.red[3], R.red[4], R.red[4] } or STEM; return ramp[L.shade(ramp, u / p.r, -v / p.r, 0)] end) end
end
local slices = {}
for _, kind in ipairs{ {}, { knot = true }, { dry = true }, { dark = true } } do for r = 3, 8 do slices[#slices + 1] = with({ slice = true, r = r + 0.4 }, kind) end end
for _, a in ipairs{ 30, 150, -20, 200 } do slices[#slices + 1] = { slice = true, leaf = a } end
build("begonia-head", 144, 144, 72, 72, HEAD, some{
  { "rest", 100, aims{ o = 0.16 } }, { "tell", 100, aims{ o = 0.55, heat = 0.8 } }, { "bite", 100, aims{ o = 1 } }, { "shut", 100, aims{ o = 0 } }, { "dead", 100, aims{ o = 0.3, dry = true } },
  { "sprout", 100, { { a = 60, o = 0, k = 0.3 }, { a = 45, o = 0, k = 0.5 }, { a = 30, o = 0.1, k = 0.75 } } },
  { "bud", 100, turns{ o = 0 } }, { "half", 100, turns{ o = 0.45 } }, { "open", 100, turns{ o = 1 } }, { "gone", 100, turns{ o = 0.35, dry = true } },
  { "swell", 100, { { great = true, a = 90, o = 0.06, heat = 0.4 }, { great = true, a = 90, o = 0.2, heat = 0.75 }, { great = true, a = 90, o = 0.4, heat = 1 } } },
  { "stem", 100, slices },
}, function(im, p) (p.slice and slice or p.great and blossom or head)(im, p) end)

-- ROOTS ----------------------------------------------------------------------------------------------------------------------------------------------
-- p.up: how far they have come out of the floor. p.heat: only a crack so far, and it glows.
local function root(im, p)
  local up = p.up or 0
  if p.heat then
    for i = -15, 15 do
      local y = floor((L.noise(i + 40, 2, 3, 81) - 0.5) * 4)
      if abs(i) < 5 + p.heat * 11 then dot(im.glow, i, 1 + y * 0.3, abs(i) < p.heat * 9 and CORE or HOT); dot(im.glow, i, y * 0.3, HOT); if i % 4 == 0 then for j = 1, 2 + floor(p.heat * 3) do dot(im.glow, i + j * 0.4 * (i < 0 and -1 or 1), 1 + j, DIM) end end end
    end
    for i = 0, floor(p.heat * 5) do local x = -12 + i * 5.3; blob(im.soil, x, 2 + (i * 7) % 5 * p.heat, 2.2, 1.6, 0, ROOTS, 0) end
    return
  end
  for i, r in ipairs{ { 0, 52, 5.4, 3 }, { -9, 36, 4.2, -9 }, { 9, 40, 4.4, 9 }, { -15, 20, 3, -14 }, { 15, 22, 3.2, 14 } } do
    local h = r[2] * up
    if h > 2 then
      local n = 7
      local ox, oy = r[1] * 0.7, -5
      for k = 1, n do
        local t = k / n
        local x, y = r[1] * 0.7 + (r[4] - r[1] * 0.2) * t * t + sin(t * 5 + i * 2) * 2.4 * t, -5 + (h + 5) * t
        limb(im.roots, ox, oy, x, y, r[3] * (1 - (t - 1 / n) * 0.8), r[3] * (1 - t * 0.8), ROOTS, 0.02, function(s, c, m) if k % 2 == 0 and s < 0.3 then return ROOTS[max(1, m - 1)] end end)
        if k > 1 and k < n then local side = (k + i) % 2 == 0 and 1 or -1; limb(im.roots, x, y, x + side * (3.5 + r[3] * 0.7), y + 3, 1.2, 0.5, { R.red[2], R.red[3], R.red[4], R.steel[6] }, 0.1) end -- thorns
        ox, oy = x, y
      end
    end
  end
  for x = -18, 18 do for y = 1, 14 do dot(im.roots, x, -y, 0) end end -- below the floor
  for i = 0, 8 do local x = -17 + i * 4.2; blob(im.soil, x, 1 + ((i * 5) % 4) * 0.6 + (p.fly or 0) * ((i * 7) % 5) * 5, 2.6, 2, 0, ROOTS, -0.1) end
end
build("begonia-root", 64, 80, 32, 70, { "roots", "soil", "glow" }, some{
  { "crack", 110, { { heat = 0.3 }, { heat = 0.65 }, { heat = 1 } } }, { "burst", 45, { { up = 0.55, fly = 1 }, { up = 1.08, fly = 1.6 } } }, { "stay", 120, { { up = 1, fly = 0.4 }, { up = 0.97 } } }, { "sink", 70, { { up = 0.7 }, { up = 0.4 }, { up = 0.14 } } },
}, root)

-- As the gardener left them
if not ONLY or ONLY == "" or ONLY == "glass-begonias" then
  F.feet(56, 80)
  local im, list = {}, {}
  for _, l in ipairs(BODY) do im[l] = Image(112, 80, ColorMode.RGB) end
  body(im, { broken = false })
  for _, l in ipairs(BODY) do if not im[l]:isEmpty() then L.outline(im[l], INK); list[#list + 1] = { l, im[l] } end end
  L.save(ROOT, "glass-begonias", list, 112, 80)
end
