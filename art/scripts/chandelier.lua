-- Draws the boss of the hotel: a hermit crab from the bay that has moved into the ballroom's chandelier.
-- It can come out at either end: at the top to hang from the ceiling, at the bottom to walk.
-- pieces: chandelier chandelier-drop hotel-lamp
-- NOTE: running this again overwrites hand edits made in that file.
local ROOT, ONLY = app.params.root, app.params.only
local F = dofile(ROOT .. "/art/scripts/figures.lua")(ROOT, ONLY)
local L, R, INK, HOT, CORE, DIM = F.L, F.R, F.INK, F.HOT, F.CORE, F.DIM
local X, Y, rad, pol, limb, ik, with, build = F.X, F.Y, F.rad, F.pol, F.limb, F.ik, F.with, F.build
local cos, sin, floor, abs, min, max = math.cos, math.sin, math.floor, math.abs, math.min, math.max

local BRASS = { R.coat[1], R.coat[3], R.coat[4], R.coat[5], R.coat[6], R.glow[2] }
local OLD = { R.coat[1], R.coat[2], R.coat[2], R.coat[3], R.coat[4] } -- brass on the far side
local WAX = { R.glow[1], R.coat[6], R.steel[5], R.steel[6] }
local SKIN = { R.teal[1], R.teal[2], R.teal[3], R.teal[4], R.teal[4], R.teal[5], R.teal[6] }
local DARK = { R.teal[1], R.teal[1], R.teal[2], R.teal[2], R.teal[3] }
local FAR = { R.teal[1], R.teal[2], R.teal[2], R.teal[3], R.teal[3] }
local TIP = { R.coat[4], R.coat[5], R.steel[5], R.steel[6], R.steel[6] }

local function P(x) return L.round(X(x) - 0.5) end
local function Q(y) return L.round(Y(y) - 0.5) end
local function dot(img, x, y, c) L.px(img, P(x), Q(y), c) end
local function wire(img, x0, y0, x1, y1, c) L.line(img, P(x0), Q(y0), P(x1), Q(y1), c) end
-- A shaded ellipse. detail(u, v, shade) may return a colour; u and v are px from its middle, along it and across.
local function blob(img, cx, cy, rx, ry, ang, ramp, bias, detail)
  local ca, sa, r = cos(rad(ang)), sin(rad(ang)), max(rx, ry) + 1
  for y = floor(Y(cy) - r), math.ceil(Y(cy) + r) do for x = floor(X(cx) - r), math.ceil(X(cx) + r) do
    local dx, dy = x + 0.5 - X(cx), Y(cy) - y - 0.5
    local u, v = dx * ca + dy * sa, -dx * sa + dy * ca
    local nu, nv = u / rx, v / ry
    if nu * nu + nv * nv <= 1 then
      local nx, ny = nu * ca - nv * sa, -(nu * sa + nv * ca)
      local i = L.shade(ramp, nx, ny, bias)
      L.px(img, x, y, detail and detail(u, v, i) or ramp[i])
    end
  end end
end
local function bez(a, b, c, d, t) local s = 1 - t; return s*s*s*a + 3*s*s*t*b + 3*s*t*t*c + t*t*t*d end

-- THE CHANDELIER --------------------------------------------------------------------------------------------------------------------
-- Everything on it has a distance from the column, a direction around it, and a height, so it can turn and topple like a real one.
local TALL, RING, HOOP, ARM = 74, 50, 12, 43 -- height of the column, radius and height of the hoop, reach of the arms
local COLUMN = { {0,1.5},{2,4.5},{5,6},{8,5},{10,2.4},{12,2.8},{17,6.6},{22,7.4},{27,6},{30,3},{32,3.4},{37,6.2},{42,6.2},{47,4},{50,2.4},{53,4},{57,8},{61,8.6},{65,7},{68,3.4},{71,3},{74,2.4} }
local function width(h)
  for i = 1, #COLUMN - 1 do
    local a, b = COLUMN[i], COLUMN[i + 1]
    if h <= b[1] then local t = (h - a[1]) / (b[1] - a[1]); return L.lerp(a[2], b[2], t * t * (3 - 2 * t)) end
  end
  return 2
end
-- p.x, p.y: the lower end of the column. p.a: which way it points, 90 is up. p.turn: how far it has turned. p.view: seen from above (> 0) or below.
-- p.sway: glass swings to the front. p.fling: it is thrown outwards. p.loose: 0 hangs down, 1 trails upwards. p.hot: it glows.
-- p.lit: size of the flames, 0..3; from 2 on they burn orange. p.wind bends them. p.bent, p.lost: arms bent and glass gone, 0..1.
local function chandelier(im, p)
  local ca, sa, view, turn = cos(rad(p.a)), sin(rad(p.a)), p.view or 0.2, p.turn or 0
  local ring, hoop = RING * (p.open or 1), HOOP + (p.hoop or 0)
  local function at(r, th, h)
    local side, depth = r * cos(rad(th)), r * sin(rad(th))
    local along = h - depth * view
    return p.x + along * ca + side * sa, p.y + along * sa - side * ca, depth
  end
  -- Column
  for i = 0, TALL * 3 do
    local h = i / 3
    local r = width(h)
    for j = -floor(r * 3), floor(r * 3) do
      local s = j / 3 / r
      local x, y = p.x + h * ca + s * r * sa, p.y + h * sa - s * r * ca
      local k = L.shade(BRASS, sa * s * 0.95, ca * s * 0.95, 0.02)
      local slope = width(h + 1) - r
      if slope > 0.5 then k = k - 1 elseif slope < -0.5 then k = k + 1 end
      if s > 0.12 and s < 0.4 and r > 4 then k = k + 1 end
      if r < 3 then k = min(k, 3) end
      dot(im.column, x, y, BRASS[L.clamp(k, 1, 6)])
    end
  end
  -- Hoop, with a red inlay
  for i = 0, 899 do
    local th = i * 0.4
    local x, y, d = at(ring, th, hoop)
    local near = d >= 0
    local tile = floor((th - turn) % 360 / 360 * 40) % 2 == 0
    for k = 0, near and 11 or 7 do
      local q = k / 2
      local c
      if near then c = q < 1 and (abs(cos(rad(th - 70))) > 0.96 and R.glow[2] or R.coat[6]) or q < 2 and R.glow[1] or q < 4 and (tile and R.red[2] or R.coat[4]) or q < 5 and R.coat[5] or R.coat[3]
      else c = q < 1 and R.coat[4] or q < 3 and (tile and R.red[1] or R.coat[2]) or R.coat[2] end
      dot(near and im.hoop or im.far, x - q * ca, y - q * sa, c)
    end
  end
  -- Glass: ropes from the crown to the hoop, and drops below it
  local function drop(img, x, y, th, len, far)
    local dx, dy = cos(rad(th)) * (p.fling or 0) * sa + (p.sway or 0), 2 * (p.loose or 0) - 1 + 0.4 * (p.fling or 0)
    local n = math.sqrt(dx * dx + dy * dy); dx, dy = dx / n, dy / n
    for j = 0, len do dot(img, x + dx * j, y + dy * j, far and (j % 3 == 2 and R.teal[4] or R.teal[3]) or j % 3 == 2 and R.steel[6] or R.teal[5]) end
    local ex, ey = P(x + dx * len), Q(y + dy * len)
    if far then L.px(img, ex, ey, R.teal[4]); L.px(img, ex, ey + 1, R.teal[3])
    elseif p.hot then L.rect(im.flameglow, ex - 1, ey, 3, 3, HOT); L.px(im.flameglow, ex, ey + 1, CORE); L.px(im.flameglow, ex, ey + 3, DIM); L.px(im.flameglow, ex, ey - 1, DIM)
    else L.px(img, ex, ey, R.teal[6]); L.rect(img, ex - 1, ey + 1, 3, 2, R.teal[4]); L.px(img, ex, ey + 1, R.steel[6]); L.px(img, ex, ey + 3, R.teal[4]) end
  end
  for i = 0, 15 do
    local th = turn + i * 22.5 + 7
    local x, y, d = at(ring, th, hoop - 5)
    if i % 7 ~= 3 and (i * 5 % 16) / 16 >= (p.lost or 0) then drop(d >= 0 and im.glass or im.far, x, y, th, 3 + (i * 5) % 7, d < 0) end
  end
  for i = 0, 7 do
    local th = turn + i * 45 + 20
    local _, _, d = at(ring, th, hoop)
    if i ~= 5 and (i * 3 % 8) / 8 >= (p.lost or 0) * 0.7 then for j = 0, 40 do
      local t = j / 40
      local x, y = at(bez(6, 9, 20, ring, t), th, bez(60, 40, 26, hoop + 1, t))
      if d < 0 then dot(im.far, x, y, j % 4 == 0 and R.teal[4] or R.teal[2]) else dot(im.ropes, x, y, j % 4 == 0 and R.steel[5] or R.teal[3]) end
    end end
  end
  -- Arms with candles
  local lit, bent = p.lit or 1, p.bent or 0
  for i = 0, 5 do
    local th = turn + i * 60
    local _, _, d = at(ARM, th, 0)
    local far = d < -4
    local img, ramp = far and im.far or im.arms, far and OLD or BRASS
    local ox, oy
    for j = 0, 14 do
      local t = j / 14
      local x, y = at(bez(5, 17, 40, ARM, t), th, bez(27, 10, 6, 32 - bent * (4 + i * 3), t))
      if j > 0 then limb(img, ox, oy, x, y, 1.7, 1.6, ramp, far and 0 or 0.06) end
      ox, oy = x, y
    end
    local lean = rad(p.a - bent * (i % 2 == 0 and 34 or -28))
    local ux, uy = cos(lean), sin(lean)
    limb(img, ox - 5 * uy, oy + 5 * ux, ox + 5 * uy, oy - 5 * ux, 1.5, 1.5, ramp, 0.12)
    dot(img, ox - 1.5 * ux, oy - 1.5 * uy, ramp[2])
    local tall = 9 - (i * 4) % 5
    limb(img, ox + 2 * ux, oy + 2 * uy, ox + tall * ux, oy + tall * uy, 1.8, 1.7, far and OLD or WAX, far and 0.2 or 0)
    if not far then for j = 0, 2 + i % 3 do dot(img, ox + (tall - j) * ux - 1.4 * uy, oy + (tall - j) * uy + 1.4 * ux, R.steel[6]) end end
    local fx, fy = ox + (tall + 1.6) * ux, oy + (tall + 1.6) * uy
    if lit > 0 and (not far or abs(ox - p.x) > 6) and not (p.out and (i * 3 + 1) % 6 < p.out) then
      local size = lit * (0.85 + ((i * 7 + (p.flick or 0) * 3) % 4) * 0.13)
      local high, half = floor(2.5 + size * 2.6), 0.5 + size * 0.55
      for j = 0, high do
        local w = half * (j < high * 0.35 and 0.7 + j / high or 1.35 * (1 - j / (high + 1)))
        local bend = (p.wind or 0) * j / 4
        for k = -floor(w + 0.4), floor(w + 0.4) do
          local inner = abs(k) < w * 0.55 and j < high * 0.62
          L.px(im.flameglow, P(fx + bend) + k, Q(fy) - j, lit >= 2 and (inner and CORE or j > high * 0.7 and DIM or HOT) or inner and R.steel[6] or CORE)
        end
      end
    end
  end
  return at
end
-- A bell where the crab comes out, and the end it does not use.
local function bell(im, p, top)
  local ca, sa = cos(rad(p.a)), sin(rad(p.a))
  for i = 0, 27 do
    local q = i / 3 -- 0 at the lip
    local r = 17 - 8 * (q / 9) ^ 0.55
    local h = top and TALL + 1 - q - 1 or q - 3
    if top then h = TALL - 1 + 3 - q end
    for j = -floor(r * 3), floor(r * 3) do
      local s = j / 3 / r
      local k = L.shade(BRASS, sa * s * 0.95, ca * s * 0.95, 0)
      if s > 0.2 and s < 0.42 then k = k + 1 end
      local c = BRASS[L.clamp(k, 1, 6)]
      if q < 1.2 then c = BRASS[L.clamp(k + 1, 3, 6)] elseif q < 2.2 then c = R.coat[2] elseif q > 4 and q < 5.4 then c = floor(j / 7) % 2 == 0 and R.red[2] or c end
      dot(im.bell, p.x + h * ca + s * r * sa, p.y + h * sa - s * r * ca, c)
    end
  end
end
local function chain(im, p, n, sway) -- what is left of it, on top
  local x, y = pol(p.x, p.y, p.a, TALL)
  local a = p.a
  for i = 1, n do
    a = a - (sway or 14) * (i > 1 and 1 or 0.4)
    local x2, y2 = pol(x, y, a, 5)
    if i % 2 == 1 then limb(im.column, x, y, x2, y2, 0.8, 0.8, BRASS, 0.1) else local mx, my = (x + x2) / 2, (y + y2) / 2; blob(im.column, mx, my, 3.4, 2.4, a, BRASS, 0.05, function(u, v) if abs(u) < 1.6 and abs(v) < 0.9 then return INK end end) end
    x, y = x2, y2
  end
end

-- THE CRAB ------------------------------------------------------------------------------------------------------------------------------
local function bands(len, n) return function(t, s, i) -- rings around a leg
  local u = t * len
  if u % n < 2.2 then return DARK[L.clamp(i - 1, 1, 5)] end
  if (floor(u) * 7 + floor(s * 3) * 5) % 23 == 0 and abs(s) < 0.7 then return R.steel[5] end
end end
local function leg(img, hx, hy, fx, fy, f, far)
  local bend = f.bend or (fx < hx and -1 or 1)
  local l1, l2 = f.l1 or 30, f.l2 or 38
  local kx, ky, ex, ey = ik(hx, hy, fx, fy, l1, l2, bend)
  local ramp = far and FAR or SKIN
  local th = far and 0.8 or 1
  limb(img, kx, ky, ex, ey, 3.2 * th, 1 * th, ramp, 0, function(t, s, i)
    if t > 0.72 then return far and R.coat[4] or TIP[L.clamp(i - 2, 1, 5)] end
    if t < 0.12 then return ramp[1] end
    if (t * l2) % 9 < 2 then return (far and R.teal[1]) or DARK[L.clamp(i - 1, 1, 5)] end
  end)
  limb(img, hx, hy, kx, ky, 4.4 * th, 3.4 * th, ramp, 0.02, not far and bands(l1, 9) or nil)
  if not far then
    local a = math.atan(ky - hy, kx - hx) * 180 / math.pi
    for i = 1, 3 do -- thorns along its upper side
      local x, y = pol(hx, hy, a, 7 + i * 6)
      local x2, y2 = pol(x, y, a + 90 * (bend < 0 and -1 or 1) * (f.flip or 1), 5)
      dot(img, x2, y2, R.steel[5]); local x3, y3 = pol(x, y, a + 90 * (bend < 0 and -1 or 1) * (f.flip or 1), 4); dot(img, x3, y3, R.teal[4])
    end
    blob(img, kx, ky, 3, 3, 0, SKIN, 0.12)
  end
end
-- A claw: x, y is the wrist, a where it points, o how far it is open, k its size, m = -1 turns it over.
local function claw(img, glow, x, y, a, o, k, m, heat, far)
  local ramp = far and FAR or SKIN
  local cx, cy = pol(x, y, a, 11 * k)
  -- The lower finger is part of the palm; the upper one moves.
  local ax, ay = pol(cx, cy, a - 24 * m, 9 * k)
  local bx, by = pol(ax, ay, a - 4 * m, 10 * k)
  local tx, ty = pol(bx, by, a + 26 * m, 9 * k)
  limb(img, ax, ay, bx, by, 5.4 * k, 3.6 * k, ramp, 0)
  limb(img, bx, by, tx, ty, 3.5 * k, 0.9 * k, ramp, 0.02, function(t, s, i) if t > 0.45 then return far and R.coat[5] or TIP[L.clamp(i - 1, 1, 5)] end end)
  local ux, uy = pol(cx, cy, a + 34 * m, 9 * k)
  local vx, vy = pol(ux, uy, a + (14 + o) * m, 11 * k)
  local wx, wy = pol(vx, vy, a + (o - 26) * m, 9 * k)
  limb(img, ux, uy, vx, vy, 4.6 * k, 3.4 * k, ramp, 0.05)
  limb(img, vx, vy, wx, wy, 3.3 * k, 0.8 * k, ramp, 0.05, function(t, s, i) if t > 0.45 then return far and R.coat[5] or TIP[L.clamp(i - 1, 1, 5)] end end)
  blob(img, cx, cy, 13.5 * k, 10.5 * k, a, ramp, 0.02, function(u, v, i)
    local n = L.noise(u + 60, v + 60, 5.2 * k, 11)
    if not far and n > 0.7 then return n > 0.8 and R.steel[6] or R.steel[5] end
    if n < 0.2 then return ramp[max(1, i - 1)] end
  end)
  -- Teeth along the gap
  for i = 0, 3 do
    local q = 4 + i * 4.2
    local x1, y1 = pol(ax, ay, a - 2 * m, q * k); local x2, y2 = pol(x1, y1, a + 90 * m, 4.2 * k * (1 - i * 0.09))
    dot(img, x2, y2, far and R.coat[4] or R.steel[6]); if not far then dot(img, x2 + 1, y2, R.steel[5]) end
    local x3, y3 = pol(ux, uy, a + (14 + o) * m, q * k); local x4, y4 = pol(x3, y3, a + (14 + o - 90) * m, 3.6 * k * (1 - i * 0.09))
    dot(img, x4, y4, far and R.coat[4] or R.steel[6])
  end
  if heat and heat > 0 then -- it glows from the inside of the gap
    for _, e in ipairs{ { ax, ay, a - 2 * m, 1 }, { ux, uy, a + (14 + o) * m, -1 } } do for i = 0, 17 do
      local x1, y1 = pol(e[1], e[2], e[3], i * k)
      for j = 0, 3 + floor(heat * 2) do
        local x2, y2 = pol(x1, y1, e[3] + 90 * m * e[4], (4.6 - j * 0.9 - i * 0.1) * k)
        if L.solid(img, P(x2), Q(y2)) then dot(glow, x2, y2, j == 0 and heat > 0.6 and CORE or j < 2 + heat and HOT or DIM) end
      end
    end end
  end
end
local function feeler(img, x, y, a, curl, wave, phase, n, c)
  for i = 1, n do
    local x2, y2 = pol(x, y, a + curl * i / n + sin((phase or 0) - i * 0.45) * (wave or 0) * i / n, 3.2)
    wire(img, x, y, x2, y2, i > n - 4 and R.red[4] or i % 3 == 0 and R.red[2] or c or R.red[3])
    x, y = x2, y2
  end
end
-- p.ox, p.oy: where it comes out. p.v: which way that is. p.m = -1 mirrors it, for hanging.
local SOFT = { R.red[2], R.red[3], R.red[4], R.red[4], R.coat[6], R.steel[5] }
local function crab(im, p)
  local va = p.v or -90
  local ua = va + 90 * (p.m or 1)
  local function C(u, v) local x, y = pol(p.ox, p.oy, ua, u); return pol(x, y, va, v) end
  if not p.peek then
  for i, f in ipairs(p.fars or {}) do local hx, hy = C(({ -9, 2, 12 })[i], 10); leg(im.farlegs, hx, hy, f[1], f[2], f, true) end
  if p.claw2 then
    local c = p.claw2
    local hx, hy = C(16, 9)
    local ex, ey, wx, wy = ik(hx, hy, c[1], c[2], 16, 16, c.bend or -1)
    limb(im.farlegs, hx, hy, ex, ey, 3.4, 3, FAR, 0); limb(im.farlegs, ex, ey, wx, wy, 3, 3.4, FAR, 0)
    claw(im.farlegs, im.glow, wx, wy, c[3], c[4] or 20, 0.62, c.m or 1, 0, true)
  end
  local x, y
  if p.bare then -- without a shell: what nobody was supposed to see
    local a = ua + 180
    x, y = C(-12, 8)
    for i = 0, 8 do blob(im.tail, x, y, 10.5 - i * 0.85, 9.5 - i * 0.8, a, SOFT, 0.02, i % 2 == 0 and function(u, v, k) if u > 4 - i * 0.3 and u < 6 - i * 0.3 then return SOFT[max(1, k - 2)] end end or nil); x, y = pol(x, y, a, 5.4 - i * 0.2); a = a + (p.curl or -24) * (p.m or 1) end
  end
  -- Hind part, then the head
  x, y = C(-5, 5); blob(im.body, x, y, 17, 9, ua, DARK, 0.05)
  x, y = C(9, 11)
  blob(im.head, x, y, 17.5, 11.5, ua, SKIN, 0.05, function(u, v, i)
    local n = L.noise(u + 80, v + 80, 5, 21)
    if n > 0.68 then return n > 0.76 and R.steel[6] or R.steel[5] end
    if u < -9 then return DARK[L.clamp(i - 1, 1, 5)] end
    if abs(u - 3 + v * v * 0.05) < 0.8 then return R.teal[2] end
    if abs(u - 13 + v * v * 0.04) < 0.7 then return R.teal[3] end
  end)
  -- Mouth: small fingers that never rest
  for i = 0, 3 do
    local a, b = C(22 - i, 9 + i * 2.8); local wag = sin((p.chew or 0) * 1.6 + i * 1.7) * 2
    local c, d = C(28 - i * 1.5 + wag * 0.4, 13 + i * 2.8 + wag); limb(im.head, a, b, c, d, 1.9, 1, SKIN, 0.08); dot(im.head, c, d, R.steel[6])
  end
  end
  if p.feel then for i, f in ipairs(p.feel) do local a, b = C(24, i == 1 and 4 or 7); feeler(i == 1 and im.farlegs or im.eyes, a, b, f[1], f[2], f[3] or 10, f[4] or 0, f[5] or 17, i == 1 and R.red[2] or nil) end end
  -- Eyes on stalks
  for i, e in ipairs(p.eyes or {}) do
    local a, b = C(p.peek and e[1] or i == 1 and 14 or 20, p.peek and -3 or 3); local c, d = C(e[1], e[2])
    limb(im.eyes, a, b, c, d, 1.7, 1.5, SKIN, 0.05)
    blob(im.eyes, c, d, 3.6, 3.6, 0, TIP, 0.1)
    if p.giddy then for q = 0, 9 do local g, h = pol(c, d, q * 56 + p.giddy * 90 + i * 40, q * 0.3); dot(im.eyes, g, h, INK) end
    else
      local lx, ly = pol(c, d, p.look or 0, p.wide and 0.4 or 1.4)
      L.rect(im.eyes, P(lx) - (p.wide and 0 or 1), Q(ly) - 1, p.wide and 1 or 3, p.wide and 2 or 3, INK)
      if not p.wide then dot(im.eyes, c - 1.4, d + 1.6, R.steel[6]) end
    end
  end
  for i, f in ipairs(p.legs or {}) do local hx, hy = C(({ -11, -1, 9 })[i], 14); leg(im["leg" .. i], hx, hy, f[1], f[2], f, false) end
  if p.claw then
    local c = p.claw
    local hx, hy = C(17, 14)
    local ex, ey, wx, wy = ik(hx, hy, c[1], c[2], c.l1 or 17, c.l2 or 17, c.bend or -1)
    limb(im.claw, hx, hy, ex, ey, 4.4, 4.2, SKIN, 0, bands(17, 8)); limb(im.claw, ex, ey, wx, wy, 4.2, 5, SKIN, 0.03, bands(17, 9)); blob(im.claw, ex, ey, 3.6, 3.6, 0, SKIN, 0.12)
    claw(im.claw, im.glow, wx, wy, c[3], c[4] or 16, c.k or 1.12, c.m or 1, p.heat or 0, false)
  end
end
local function star(im, x, y, s) -- what you see after a blow to the head
  for d = 1, s do for _, v in ipairs{ {1,0},{-1,0},{0,1},{0,-1} } do dot(im.glow, x + v[1] * d, y + v[2] * d, d == s and R.steel[5] or R.steel[6]) end end
  for _, v in ipairs{ {1,1},{-1,1},{1,-1},{-1,-1} } do dot(im.glow, x + v[1], y + v[2], R.steel[6]) end; dot(im.glow, x, y, R.steel[6])
end

local LAYERS = { "farlegs", "far", "column", "ropes", "arms", "hoop", "glass", "flameglow", "tail", "body", "bell", "leg3", "head", "eyes", "leg1", "leg2", "claw", "glow" }
local CEIL = 104 -- px from its feet to the ceiling it hangs from

local function draw(im, p)
  local s = p.shell
  if s then
    chandelier(im, s)
    bell(im, s, p.up)
    if p.hung then -- the chain it has hung on for years
      local x, y = pol(s.x, s.y, s.a, TALL)
      for i = 0, 40 do
        local y1 = y + i * 5
        if y1 > CEIL + 2 then break end
        local sag = sin(i / 13 * math.pi) * (p.slack or 0)
        if i % 2 == 0 then limb(im.column, x + sag, y1, x + sag, y1 + 4, 0.9, 0.9, BRASS, 0.1) else blob(im.column, x + sag, y1 + 2, 3.4, 2.4, 90, BRASS, 0.05, function(u, v) if abs(u) < 1.6 and abs(v) < 0.9 then return INK end end) end
      end
      for i = -13, 13 do for j = 0, 5 - abs(i) // 3 do dot(im.column, s.x + i, CEIL - j, j == 0 and R.coat[5] or R.coat[3]) end end
    elseif not p.up and p.chain ~= 0 then chain(im, s, p.chain or 4, p.dangle) end
  end
  if not p.hidden then
    if p.up then local x, y = pol(s.x, s.y, s.a, TALL); crab(im, with(p, { ox = x, oy = y, v = p.v or s.a, m = -1 }))
    elseif s then crab(im, with(p, { ox = s.x, oy = s.y, v = p.v or s.a + 180 })) else crab(im, p) end
  end
  if p.clip then for _, img in pairs(im) do L.rect(img, 0, Q(0) + 1, img.width, img.height, 0) end end -- nothing below the floor
  for _, q in ipairs(p.stars or {}) do star(im, q[1], q[2], q[3] or 3) end
end

-- POSES ----------------------------------------------------------------------------------------------------------------------------------
-- legs and fars: where the feet are, back to front. claw, claw2: wrist x, y, where it points, how far it is open. eyes: how far forward, how far out.
local STAND = {
  shell = { x = -4, y = 42, a = 90, view = 0.2, turn = 12, lit = 1 },
  legs = { { -62, 0 }, { -31, 0 }, { 40, 0 } }, fars = { { -47, 2 }, { -15, 2 }, { 55, 2 } },
  claw = { 43, 24, -14, 14 }, claw2 = { 40, 45, 12, 18 },
  eyes = { { 23, -9 }, { 31, -8 } }, look = -15, feel = { { 62, -56, 10, 0 }, { 38, -40, 12, 1 } },
}
local HANG = {
  up = true, shell = { x = 0, y = -4, a = 90, view = -0.2, turn = 12, lit = 1 },
  legs = { { -64, CEIL, bend = 1 }, { -33, CEIL, bend = 1 }, { 42, CEIL, bend = -1 } }, fars = { { -49, CEIL, bend = 1 }, { -17, CEIL, bend = 1 }, { 58, CEIL, bend = -1 } },
  claw = { 46, 60, -52, 12, bend = -1 }, claw2 = { 34, 60, -74, 14 },
  eyes = { { 27, -8 }, { 35, -6 } }, look = -80, feel = { { -30, -40, 10, 0 }, { -48, -20, 12, 1 } },
}
local function stand(sh, o) return with(with(STAND, o or {}), { shell = with(STAND.shell, sh) }) end
local function hang(sh, o) return with(with(HANG, o or {}), { shell = with(HANG.shell, sh) }) end
local function lone(sh, o) return with({ hidden = true, shell = with({ x = 0, y = 3, a = 90, view = 0.2, turn = 0, lit = 1.4, hoop = 9 }, sh) }, o or {}) end -- nobody to be seen
-- Tumbling: turned about the middle of the chandelier, which is at (x, y)
local function about(x, y, a, sh) return with({ x = x - 30 * cos(rad(a)), y = y - 30 * sin(rad(a)), a = a }, sh or {}) end
local function feet(list, t, stride, lift, up) -- of somebody walking, at moment t of a step (0..1)
  local o = {}
  for i, f in ipairs(list) do
    local q, dx, dy = (t + i * 0.36 + (list[1][1] > -60 and 0.5 or 0)) % 1, 0, 0
    if q < 0.6 then dx = stride * (0.5 - q / 0.6) else local s = (q - 0.6) / 0.4; dx = stride * (s - 0.5); dy = lift * sin(s * math.pi) end
    o[i] = with(f, { f[1] + dx, f[2] + (up and -dy or dy) })
  end
  return o
end
local function near(list, k) local o = {}; for i, f in ipairs(list) do o[i] = with(f, { f[1] * k, f[2] }) end; return o end -- feet drawn in
local function many(n, fn) local o = {}; for i = 0, n - 1 do o[i + 1] = fn(i, i / n * 2 * math.pi, i / n) end; return o end
local function feel(a, b, t) return { { a, -56, 12, t }, { b, -40, 14, t + 1 } } end

local BACK = { -- on its back: legs in the air, and nothing to hold on to
  legs = { { -98, 64, bend = -1 }, { -84, 104, bend = -1 }, { -34, 122, bend = 1 } }, fars = { { -96, 84, bend = -1 }, { -62, 116, bend = -1 }, { -12, 112, bend = 1 } },
  claw = { -14, 92, 62, 26, bend = -1 }, claw2 = { -46, 104, 110, 30 }, eyes = { { 23, -7 }, { 31, -5 } }, feel = { { 60, 60, 12, 0 }, { 30, 40, 12, 1 } },
}
local function back(t, o)
  local wave = {}
  for k, list in pairs{ legs = BACK.legs, fars = BACK.fars } do wave[k] = {}; for i, f in ipairs(list) do wave[k][i] = with(f, { f[1] + 8 * sin(t + i * 2.1 + (k == "fars" and 1.5 or 0)), f[2] + 6 * cos(t * 1 + i * 2.6) }) end end
  return with(with(with(BACK, wave), { shell = about(-4, 40, -38 + 2 * sin(t), { view = 0.2, turn = 25, lit = 0, sway = 0.1 * sin(t) }), chain = 3, dangle = -10, giddy = t / 1.6, claw = { -14 + 3 * sin(t), 92, 62 + 8 * sin(t), 26 + 12 * sin(t * 2), bend = -1 } }), o or {})
end
local EMERGE = {
  stand({ x = 0, y = 16, lit = 1.2 }, { clip = true, legs = near(STAND.legs, 0.62), fars = near(STAND.fars, 0.6), claw = { 32, 15, -10, 4, bend = 1 }, claw2 = { 24, 12, 0, 6 }, eyes = { { 21, 2 }, { 27, 3 } }, feel = feel(50, 30, 0) }),
  stand({ x = -2, y = 31, lit = 1 }, { legs = near(STAND.legs, 0.84), fars = near(STAND.fars, 0.82), claw = { 39, 19, -14, 10, bend = 1 }, claw2 = { 34, 28, 6, 12 }, eyes = { { 23, -4 }, { 30, -3 } }, feel = feel(56, 34, 1) }),
}
local WAKE = { hung = true, legs = {}, fars = {}, shell = { y = -36 } }
local function wake(y, a, o) return with(hang({ y = y, a = a, lit = 1 }), with({ hung = true }, o)) end
local none = { legs = false, fars = false, claw = false, claw2 = false, feel = false }
local function some(o) local r = {}; for k, v in pairs(none) do r[k] = v end; for k, v in pairs(o) do r[k] = v end; return r end

local ANIMS = {
  { "idle", 170, many(4, function(i, t) return stand({ y = 42 + 1.3 * sin(t), a = 90 + 1.2 * sin(t), sway = 0.12 * sin(t), flick = i }, { claw = { 43, 24 + 1.5 * sin(t + 1), -14 + 3 * sin(t), i == 2 and 24 or 14 }, claw2 = { 40, 45 + 1.5 * cos(t), 12, 18 }, chew = i, feel = feel(62 + 3 * sin(t), 38, t) }) end) },
  { "walk", 75, many(6, function(i, t, q) return stand({ y = 42 + 2 * abs(sin(t)), a = 90 + 2.4 * sin(t), sway = -0.22 * cos(t), flick = i }, { legs = feet(STAND.legs, q, 30, 11), fars = feet(STAND.fars, q, 30, 9), claw = { 43, 24 + 2 * sin(t), -14 + 4 * cos(t), 14 }, claw2 = { 40, 45 + 2 * cos(t), 12, 18 }, chew = i, feel = feel(62, 38, t) }) end) },
  { "tellSnap", 130, {
    stand({ y = 41, a = 95, sway = 0.1 }, { claw = { 32, 41, 14, 32 }, heat = 0.3, look = -5, feel = feel(80, 60, 0) }),
    stand({ x = -8, y = 39, a = 99, sway = 0.2 }, { claw = { 20, 52, 26, 44 }, heat = 0.7, look = -5, feel = feel(95, 75, 1) }),
    stand({ x = -9, y = 38, a = 101, sway = 0.1 }, { claw = { 16, 55, 31, 52 }, heat = 1, look = -5, feel = feel(100, 80, 2) }) } },
  { "snap", 60, {
    stand({ x = 4, y = 39, a = 79, sway = -0.5 }, { claw = { 64, 26, -4, 34, l1 = 25, l2 = 25 }, heat = 1, feel = feel(140, 120, 0) }),
    stand({ x = 9, y = 37, a = 75, sway = -0.3 }, { claw = { 74, 21, -7, -4, l1 = 27, l2 = 27 }, heat = 0.2, stars = { { 112, 16, 4 } }, feel = feel(150, 130, 1) }),
    stand({ x = 5, y = 39, a = 82, sway = 0.2 }, { claw = { 62, 19, -14, 0, l1 = 23, l2 = 23 }, feel = feel(110, 90, 2) }) } },
  { "tellSpin", 110, {
    with(EMERGE[2], { shell = with(EMERGE[2].shell, { lit = 1.8 }) }), with(EMERGE[1], { shell = with(EMERGE[1].shell, { lit = 2.1, flick = 1 }) }),
    lone{ lit = 2.4, flick = 2, sway = 0.3, turn = 3 }, lone{ lit = 2.9, flick = 3, sway = -0.3, turn = 8, hot = true } } },
  { "spin", 45, many(6, function(i, t) return lone{ turn = i * 10, lit = 2.7, flick = i, fling = 1.15, wind = -5, a = 90 + 3 * sin(t), x = 1.5 * cos(t) } end) },
  { "giddy", 140, many(4, function(i, t) return stand({ x = -2, y = 33 + 2 * cos(t * 2), a = 90 + 9 * sin(t), sway = 0.3 * cos(t), lit = 0.8, flick = i }, { legs = { { -68, 0 }, { -34, 0 }, { 46, 0 } }, fars = { { -52, 2 }, { -18, 2 }, { 60, 2 } }, claw = { 44, 19 + 2 * sin(t), -12, 26, bend = 1 }, claw2 = { 40, 26, -20, 24 }, giddy = i, eyes = { { 23, -9 + 2 * sin(t) }, { 32, -7 - 2 * sin(t) } }, feel = feel(30, 0, t), stars = { { 34 + 17 * cos(t), 60 + 5 * sin(t), 3 }, { 34 - 17 * cos(t), 60 - 5 * sin(t), 2 } } }) end) },
  { "tellFling", 110, many(3, function(i) return stand({ y = 31 - i, a = 90 + (i % 2 == 0 and 5 or -5), lit = 2 + i * 0.3, flick = i, hot = true, sway = i % 2 == 0 and -0.4 or 0.4 }, { legs = near(STAND.legs, 1.06), claw = { 40, 20, -12, 6, bend = 1 }, claw2 = { 34, 28, 0, 8 }, look = 60, feel = feel(70, 50, i) }) end) },
  { "fling", 80, {
    stand({ y = 54, fling = 2.6, lost = 0.3, lit = 1.8, wind = 2 }, { claw = { 40, 40, 20, 30 }, claw2 = { 38, 58, 40, 30 }, look = 60, feel = feel(90, 70, 0) }),
    stand({ y = 50, fling = 1.4, lost = 0.6, lit = 1.4 }, { claw = { 42, 36, 10, 24 }, claw2 = { 38, 54, 30, 26 }, look = 40, feel = feel(80, 60, 1) }),
    stand({ y = 44, fling = 0.3, lost = 0.6 }, { feel = feel(70, 50, 2) }) } },
  { "climb", 80, {
    stand({ y = 25, a = 90, sway = 0 }, { legs = near(STAND.legs, 0.95), claw = { 38, 14, -10, 6 }, claw2 = { 34, 26, 10, 8 }, look = 80 }),
    stand({ y = 52, loose = 0 }, { legs = { { -34, -4 }, { -17, -12 }, { 24, -8 } }, fars = { { -26, -8 }, { -8, -12 }, { 34, -4 } }, claw = { 32, 14, -60, 6 }, claw2 = { 30, 24, -60, 6 }, look = 80, feel = feel(-70, -80, 0) }),
    lone{ y = 10, flick = 1, sway = 0.1 } } },
  { "grip", 70, {
    hang({ y = -20 }, { legs = near(HANG.legs, 0.5), fars = near(HANG.fars, 0.5), claw = { 26, 52, -70, 4 }, claw2 = { 22, 50, -80, 4 }, eyes = { { 21, 1 }, { 27, 3 } } }),
    hang({ y = -9, sway = 0.3 }, { legs = near(HANG.legs, 0.85), fars = near(HANG.fars, 0.85) }) } },
  { "hang", 170, many(4, function(i, t) return hang({ y = -4 + sin(t), a = 90 + 1.6 * sin(t), sway = 0.15 * cos(t), flick = i }, { claw = { 46, 60 + 2 * sin(t), -52 + 3 * sin(t), i == 1 and 24 or 12, bend = -1 }, chew = i, feel = { { -30 + 4 * sin(t), -40, 10, t }, { -48, -20, 12, t + 1 } } }) end) },
  { "creep", 75, many(6, function(i, t, q) return hang({ y = -4 + 1.5 * abs(sin(t)), a = 90 - 3 * sin(t), sway = -0.3 * cos(t), flick = i }, { legs = feet(HANG.legs, q, 30, 12, true), fars = feet(HANG.fars, q, 30, 10, true), claw = { 46, 60 + 2 * sin(t), -52 + 4 * cos(t), 12, bend = -1 }, chew = i, feel = { { -30, -40, 10, t }, { -48, -20, 12, t + 1 } } }) end) },
  { "tellDrop", 110, many(3, function(i) return hang({ y = -2 - i * 2, a = 90 + (i % 2 == 0 and 3 or -3), lit = 2 + i * 0.35, flick = i, sway = i % 2 == 0 and 0.3 or -0.3 }, { legs = near(HANG.legs, 0.9 - i * 0.14), fars = near(HANG.fars, 0.9 - i * 0.14), claw = { 38 - i * 5, 60, -66, 4, bend = -1 }, claw2 = { 30, 60, -80, 6 }, look = -90, eyes = { { 27, -9 }, { 35, -8 } } }) end) },
  { "drop", 60, many(2, function(i) return lone{ y = 3, lit = 2.8, flick = i, loose = 0.9, sway = i == 0 and 0.2 or -0.2, turn = 12 } end) },
  { "land", 70, { lone{ y = 2, hoop = 1, fling = 1.6, lit = 1.8, wind = 3, turn = 12, bent = 0.16 }, lone{ y = 3, hoop = 12, fling = 0.4, sway = 0.3, lit = 1.3, turn = 12 }, EMERGE[1], EMERGE[2] } },
  { "tellRain", 120, many(3, function(i) return hang({ y = -4, a = 90 + (i % 2 == 0 and 7 or -7), lit = 2 + i * 0.3, flick = i, hot = true, sway = i % 2 == 0 and -0.5 or 0.5 }, { claw = { 44, 64, -40, 8, bend = -1 } }) end) },
  { "rain", 90, { hang({ a = 80, fling = 1.8, lost = 0.4, lit = 1.6, sway = -0.4 }, { claw = { 46, 66, -30, 30, bend = -1 } }), hang({ a = 96, fling = 0.6, lost = 0.6, sway = 0.3 }) } },
  { "fall", 80, { lone(about(4, 56, 58, { lit = 0.6, loose = 0.4, turn = 12 })), lone(about(2, 58, 12, { lit = 0, loose = 0.7, turn = 18 })), lone(about(-2, 48, -22, { lit = 0, loose = 0.5, turn = 25 })) } },
  { "back", 120, many(4, function(i, t) return back(t) end) },
  { "rise", 80, { lone(about(-4, 40, -38, { lit = 0, turn = 25 })), lone(about(0, 58, 14, { lit = 0, turn = 18, loose = 0.3 })), lone(about(0, 50, 62, { lit = 0, turn = 12, fling = 0.5 })), lone{ hoop = 3, lit = 0.6, turn = 12, fling = 0.8 }, EMERGE[1], EMERGE[2] } },
  { "death", 130, {
    back(0, { giddy = false, wide = true, stars = { { -40, 78, 5 }, { 8, 40, 4 } } }),
    back(1.6, { giddy = false, wide = true, stars = { { -52, 60, 3 }, { 30, 26, 5 } } }),
    with(back(3, { giddy = false, wide = true }), { shell = about(0, 38, -36, { view = 0.2, turn = 25, lit = 0, bent = 0.35, lost = 0.4, hoop = -3, fling = 0.8 }), stars = { { 20, 50, 4 } } }) } },
  { "wreck", 1000, { lone(about(6, 31, -30, { lit = 0, turn = 25, bent = 1, lost = 0.75, hoop = -8, view = 0.34 }), { chain = 5, dangle = -6 }) } },
  { "bare", 200, many(2, function(i) return { bare = true, ox = -4, oy = 33, m = 1, legs = near(STAND.legs, 0.86), fars = near(STAND.fars, 0.86), claw = { 36, 18, -8, 8 + i * 14, bend = 1 }, claw2 = { 32, 30, 0, 12 }, eyes = { { 21, -11 }, { 30, -11 } }, wide = i == 1, look = i == 0 and 180 or 0, curl = -26 - i * 5, feel = feel(70, 40, i), chew = i } end) },
  { "flee", 45, many(6, function(i, t, q) return { bare = true, ox = -4, oy = 31 + 3 * abs(sin(t)), m = 1, v = -90 + 4 * sin(t), legs = feet(near(STAND.legs, 0.98), q, 44, 15), fars = feet(near(STAND.fars, 0.9), q, 44, 13), claw = { 36, 24 + 3 * sin(t), 10, 26 }, claw2 = { 34, 40, 30, 26 }, eyes = { { 20, -12 }, { 29, -12 } }, look = 180, curl = -22 + 6 * sin(t), feel = feel(140, 120, t), chew = i } end) },
  { "wake", 110, {
    wake(-36, 90, with(none, { hidden = true })), wake(-36, 92, some{ eyes = { { -5, 2 }, { 4, 3 } }, wide = true, peek = true }), wake(-36, 88, some{ eyes = { { 14, -3 }, { 24, -2 } }, look = -120, feel = { { 40, -50, 10, 0 }, { 20, -30, 12, 1 } } }),
    wake(-35, 93, some{ legs = { { -34, 78, bend = 1 }, { -20, 92, bend = 1 }, { 26, 86, bend = -1 } }, feel = { { 40, -50, 10, 1 }, { 20, -30, 12, 2 } } }),
    wake(-32, 87, some{ legs = near(HANG.legs, 0.6), fars = near(HANG.fars, 0.6), claw2 = { 30, 40, -60, 10 } }),
    wake(-20, 93, { legs = near(HANG.legs, 0.8), fars = near(HANG.fars, 0.8), claw = { 34, 46, -70, 6, bend = -1 }, claw2 = { 30, 48, -70, 10 }, slack = 3 }),
    wake(-8, 88, { slack = 7, claw = { 42, 60, -40, 30, bend = -1 } }), wake(-3, 91, { slack = 9, claw = { 46, 66, -20, 50, bend = -1 }, look = -45 }), wake(-4, 90, { slack = 8, claw = { 46, 64, -30, -4, bend = -1 }, look = -45, stars = { { 74, 46, 3 } } }) } },
}
local pick = app.params.tags -- draws only some of it, for a quick look
if pick and pick ~= "" then local o = {}; for _, a in ipairs(ANIMS) do if (" " .. pick .. " "):find(" " .. a[1] .. " ", 1, true) then o[#o + 1] = a end end; ANIMS = o end
if not ONLY or ONLY == "" or ONLY == "chandelier" then build("chandelier", 256, 224, 124, 168, LAYERS, ANIMS, draw) end

-- The same chandelier in the ballroom before anybody moves, and again with somebody looking out of it
for k = 0, 1 do
  local name = "hotel-lamp" .. (k == 0 and "" or k)
  if not ONLY or ONLY == "" or ONLY == "hotel-lamp" then
    F.feet(64, CEIL)
    local im, list = {}, {}
    for _, l in ipairs(LAYERS) do im[l] = Image(128, 152, ColorMode.RGB) end
    draw(im, k == 0 and ANIMS[#ANIMS][3][1] or wake(-36, 90, some{ eyes = { { -5, 2 }, { 4, 3 } }, look = -90, peek = true }))
    for _, l in ipairs(LAYERS) do if not l:find("glow") then L.outline(im[l], INK) end; if not im[l]:isEmpty() then list[#list + 1] = { l, im[l] } end end
    L.save(ROOT, name, list, 128, 152)
  end
end

-- One of its crystals, on the way down and in pieces
local function crystal(im, p)
  if p.a then
    local ux, uy = cos(rad(p.a)), sin(rad(p.a))
    for i = -14, 14 do for j = -7, 7 do
      local u, v = i / 2, j / 2
      local w = u > 0 and 3.2 * (1 - (u / 7) ^ 2) or 3.2 * (1 + u / 7.2) ^ 1.5
      if abs(v) <= w then dot(im.glass, u * ux - v * uy, u * uy + v * ux, abs(v) > w - 0.9 and (v > 0 and R.teal[6] or R.teal[3]) or u > 1.5 and v > 0 and R.steel[6] or v > 0.3 and R.teal[5] or R.teal[4]) end
    end end
    if p.glint then star(im, 2 * ux - uy, 2 * uy + ux, 3) end
  else
    for i = 0, 8 do
      local a, d = 14 + i * 19, (4 + (i * 5) % 7) * (0.5 + p.t * 1.7)
      local x, y = pol(0, 1, a, d); y = max(0, y - p.t * p.t * 9)
      if (i * 7) % 9 / 9 >= p.t - 0.45 then limb(im.glass, x, y, x + cos(rad(a + p.t * 200)) * 2.4 * (1.2 - p.t), y + sin(rad(a + p.t * 200)) * 2.4 * (1.2 - p.t), 1.3 * (1.1 - p.t * 0.6), 0.5, { R.teal[3], R.teal[4], R.teal[5], R.teal[6], R.steel[6] }, 0.1) end
    end
    if p.t < 0.2 then star(im, 0, 3, 5) end
  end
end
build("chandelier-drop", 48, 40, 24, 24, { "glass", "glow" }, { { "fly", 60, { { a = -90 }, { a = -45, glint = true }, { a = 0 }, { a = 45 } } }, { "burst", 55, { { t = 0 }, { t = 0.35 }, { t = 0.7 }, { t = 1 } } } }, crystal)
