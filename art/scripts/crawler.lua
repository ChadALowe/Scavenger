-- Draws the ceiling crawler: a blind thing that hangs in the tunnels, feels for you, lets go and drops.
-- pieces: crawler
-- NOTE: running this again overwrites hand edits made in that file.
local ROOT, ONLY = app.params.root, app.params.only
local F = dofile(ROOT .. "/art/scripts/figures.lua")(ROOT, ONLY)
local L, R, INK, HOT, CORE, DIM = F.L, F.R, F.INK, F.HOT, F.CORE, F.DIM
local X, Y, rad, pol, limb, ik, with, mix, build = F.X, F.Y, F.rad, F.pol, F.limb, F.ik, F.with, F.mix, F.build

local SHELL = { R.moss[1], R.stone[4], R.stone[5], R.stone[6], R.stone[7], R.steel[5] }
local SOFT = { R.stone[2], R.stone[3], R.stone[4], R.stone[5], R.stone[6], R.stone[7] }
local LEG = { R.stone[3], R.stone[4], R.stone[5], R.stone[6], R.stone[7], R.steel[5] }
local FAR = { R.stone[2], R.stone[3], R.stone[4], R.stone[5], R.stone[5] }
local MOSS = { R.moss[2], R.moss[3], R.moss[4], R.moss[5], R.moss[6] }
local CAP = { R.moss[3], R.moss[4], R.moss[5], R.moss[6], R.steel[5] }

-- Light from above, or for whatever clings to a ceiling: from the lamps below it.
local ABOVE, BELOW = { 0.34, -0.74, 0.58 }, { 0.5, 0.36, 0.79 }
local LIGHT = ABOVE
local function tone(ramp, nx, ny, bias)
  local nz = math.sqrt(math.max(0, 1 - nx * nx - ny * ny))
  return L.clamp(1 + math.floor(((nx * LIGHT[1] + ny * LIGHT[2] + nz * LIGHT[3] + 0.42) / 1.42 + (bias or 0)) * #ramp), 1, #ramp)
end
local function line(img, x0, y0, x1, y1, c, ox, oy) L.line(img, L.round(X(x0) - 0.5) + (ox or 0), L.round(Y(y0) - 0.5) + (oy or 0), L.round(X(x1) - 0.5) + (ox or 0), L.round(Y(y1) - 0.5) + (oy or 0), c) end

-- BODY: a tube along a bent spine, 36 steps from the tail to the mouth, covered by overlapping plates. The last 9 are the neck.
local N, NECK = 36, 27
local WIDE = { 1.2, 3.6, 5.6, 7.2, 8.3, 8.6, 8.2, 7.4, 6.4, 5.3, 4.5, 4, 4.2 } -- half its thickness, every 3 steps
local EDGE = { 0, 4.6, 10, 16, 22, 27, 30, 33, 36.01 } -- where the plates begin
local function spine(p)
  local s, side, step = { side = p.side, fat = p.fat or 1 }, p.side, p.len or 1
  local function ang(i)
    if i > NECK then return L.lerp(p.a - side * p.cf * (NECK / 18 - 1), p.h, (i - NECK) / (N - NECK)) end
    return p.a - side * (i < 18 and p.cr or p.cf) * (i / 18 - 1)
  end
  local x, y = p.x, p.y
  s[18] = { x, y, ang(18) }
  for i = 19, N do x, y = pol(x, y, ang(i - 0.5), step); s[i] = { x, y, ang(i) } end
  x, y = p.x, p.y
  for i = 17, 0, -1 do x, y = pol(x, y, ang(i + 0.5) + 180, step); s[i] = { x, y, ang(i) } end
  function s.r(u) local i = math.min(math.floor(u / 3), 11); return L.lerp(WIDE[i + 1], WIDE[i + 2], u / 3 - i) * s.fat end
  -- A place on the body: u steps from the tail, v from -1 (belly) to 1 (back).
  function s.at(u, v)
    local i = math.min(math.floor(u), N - 1)
    local a, b = s[i], s[i + 1]
    local x, y, an = L.lerp(a[1], b[1], u - i), L.lerp(a[2], b[2], u - i), L.lerp(a[3], b[3], u - i) + 90 * side
    local px, py = pol(x, y, an, v * s.r(u))
    return px, py, an
  end
  return s
end
-- Moss grows in cushions on its back and creeps down the seams between the plates. Where, how long, how deep, in body steps and px.
local CUSHIONS = { { 4, 3.2, 4.4 }, { 13, 2.6, 2.6 }, { 20.5, 3.6, 4.4 } }
local function moss(u, side, r, seam) -- > 0 where it grows
  local best, down = -1, math.max(0, r - side)
  for _, c in ipairs(CUSHIONS) do best = math.max(best, 1 - ((u - c[1]) / c[2]) ^ 2 - (down / c[3]) ^ 2) end
  local n = L.noise(u + 40, side + 40, 3.4, 3) * 0.7 + L.noise(u + 40, side + 40, 1.7, 5) * 0.3
  return math.max(best, seam and u < NECK and 0.42 - down / 16 or -1) + (n - 0.5) * 1.2
end
local function body(img, s)
  local x0, y0, x1, y1 = 1e9, 1e9, -1e9, -1e9
  for i = 0, N do x0, x1, y0, y1 = math.min(x0, X(s[i][1])), math.max(x1, X(s[i][1])), math.min(y0, Y(s[i][2])), math.max(y1, Y(s[i][2])) end
  for y = math.max(0, math.floor(y0 - 12)), math.min(img.height - 1, math.ceil(y1 + 12)) do for x = math.max(0, math.floor(x0 - 12)), math.min(img.width - 1, math.ceil(x1 + 12)) do
    local cx, cy = x + 0.5 - X(0), Y(0) - y - 0.5
    local best, u, sx, sy = 1e9, 0, 0, 0
    for i = 0, N - 1 do
      local a, b = s[i], s[i + 1]
      local dx, dy = b[1] - a[1], b[2] - a[2]
      local t = L.clamp(((cx - a[1]) * dx + (cy - a[2]) * dy) / (dx * dx + dy * dy), 0, 1)
      local qx, qy = a[1] + dx * t, a[2] + dy * t
      local d = (cx - qx) ^ 2 + (cy - qy) ^ 2
      if d < best then best, u, sx, sy = d, i + t, qx, qy end
    end
    local i = math.min(math.floor(u), N - 1)
    local na = rad(L.lerp(s[i][3], s[i + 1][3], u - i) + 90 * s.side)
    local r, d = s.r(u), math.sqrt(best)
    local side = (cx - sx) * math.cos(na) + (cy - sy) * math.sin(na) -- px towards the back
    local v = side / r
    local bulge = L.clamp(u + (u < NECK and 2.2 or 1) * (1 - ((v - 0.3) / 0.9) ^ 2), 0, N) -- plates have round edges
    local k = 1; while bulge >= EDGE[k + 1] do k = k + 1 end
    local w = EDGE[k + 1] - EDGE[k]
    local f = (bulge - EDGE[k]) / w -- 0 at the edge that lies on top of the plate behind
    local q, g = f * w, (1 - f) * w
    local m = moss(u, side, r, g < 1.05 or q < 0.4)
    local reach = side > 0 and r * (1.08 - 0.14 * f) + (m > 0.35 and 1.5 or m > 0 and 0.7 or 0) or r
    if d <= reach then
      local nx, ny = (cx - sx) / reach, -(cy - sy) / reach
      local c
      if u < NECK and v < -0.42 then -- soft underside
        local j = tone(SOFT, nx, ny, -0.05)
        if v > -0.42 - 1.1 / r then j = 1 elseif g < 1.05 then j = j - 1 end
        c = SOFT[math.max(1, j)]
      else
        local j = tone(SHELL, nx, ny, LIGHT == ABOVE and -0.06 or -0.13)
        if g < 1.05 then j = u > NECK and j - 2 or 1 elseif q < 1.05 then j = j + 1 elseif g < 2.1 and w > 4 then j = j - 1 end
        if m <= 0 and g >= 1.05 and moss(u, side + 1.1, r) > 0 then j = j - 2 end -- the cushion's shadow
        c = SHELL[L.clamp(j, 1, 6)]
        if side > reach - 1.15 then c = g < 1.05 and R.steel[3] or R.steel[5] end
        if m > 0 then
          local tuft = L.noise(u + 9, side + 9, 1.9, 6)
          j = tone(MOSS, nx, ny, -0.3) + (tuft > 0.62 and 1 or tuft < 0.3 and -1 or 0)
          c = MOSS[L.clamp(j, 1, 4)]
          if side > reach - 1.15 then c = R.moss[tuft > 0.45 and 6 or 5] end
        end
      end
      img:drawPixel(x, y, c)
    end
  end end
end
-- Moss that hangs down from its back while that is the lowest part: where and how long.
local FRINGE = { { 1.6, 2 }, { 2.6, 4 }, { 6.4, 3 }, { 7.2, 2 }, { 13.6, 2 }, { 17.6, 3 }, { 18.4, 4 }, { 24.6, 3 }, { 25.6, 5 }, { 26.6, 2 } }
local function fringe(img, s, sway)
  for i, h in ipairs(FRINGE) do
    local x, y, a = s.at(h[1], 1)
    if math.sin(rad(a)) < -0.4 then
      for k = 0, h[2] do L.px(img, X(x + sway * k / 4), Y(y) + k, R.moss[k == h[2] and 5 or (i + k) % 3 == 0 and 3 or 4]) end
    end
  end
end

-- MUSHROOMS on its back: where, how tall, half the width of the cap, leaning to
local SHROOMS = { { 4.5, 3, 2, 20 }, { 10, 5, 3.7, 0 }, { 15, 3.4, 2, 22 }, { 21.5, 5, 3, -6 } }
local function mushroom(img, glow, x, y, a, m, heat, sway)
  a = math.floor((a + m[4]) / 22.5 + 0.5) * 22.5
  local tx, ty = pol(x, y, a, m[2])
  tx = tx + L.round(sway or 0)
  local ix, iy = L.round(X(tx) - 0.5), L.round(Y(ty) - 0.5)
  line(img, x, y, tx, ty, R.steel[4])
  local ca, sa, w, h = math.cos(rad(a)), -math.sin(rad(a)), m[3], m[3] * 0.95
  local lx, ly = LIGHT[1] * 1.4, LIGHT[2] * 1.4
  for j = -5, 5 do for i = -5, 5 do
    local up, across = i * ca + j * sa, -i * sa + j * ca
    if up > -0.6 and (across / (w + 0.3)) ^ 2 + (up / (h + 0.3)) ^ 2 <= 1 then
      local lit = (i * lx + (j + h * 0.4 * -sa) * ly) / w
      local c = CAP[lit > 0.5 and 5 or lit > -0.1 and 4 or lit > -0.7 and 3 or 2]
      if up < 0.4 and math.abs(across) < w - 0.5 then c = R.moss[1] end -- gills
      L.px(img, ix + i, iy + j, c)
      if heat > 0 and up > (heat > 0.7 and -0.3 or 0.3) then
        local e = (across / w) ^ 2 + ((up - 0.6) / h) ^ 2
        L.px(glow, ix + i, iy + j, e < heat - 0.55 and CORE or e < heat * 1.5 and HOT or DIM)
      end
    end
  end end
end

-- LEGS bend in the plane through hip and hook, which may also come towards the viewer: z is how far.
local function hook(img, x, y, a, turn, far)
  local c1, c2 = far and R.stone[6] or R.steel[5], far and R.stone[7] or R.steel[6]
  if turn == 0 then return end
  local x1, y1 = pol(x, y, a + 30 * turn, 2.2)
  local x2, y2 = pol(x1, y1, a + 95 * turn, 2.4)
  line(img, x, y, x1, y1, c1)
  line(img, x1, y1, x2, y2, c2)
end
-- The same hook with something to hold on to: flat against a ceiling (up) or the floor.
local function grip(img, x, turn, far, up)
  local c1, c2, ix = far and R.stone[6] or R.steel[5], far and R.stone[7] or R.steel[6], L.round(X(x) - 0.5)
  local y, s = up and 41 or 63, up and 1 or -1
  L.px(img, ix, y + s * 2, c1); L.px(img, ix, y + s, c1); L.px(img, ix + turn, y + s, c1)
  L.px(img, ix + turn, y, c1); L.px(img, ix + turn * 2, y, c2); L.px(img, ix + turn * 3, y, c2)
end
local function leg(img, joints, hx, hy, f, up, far, heat)
  local ramp, bias = far and FAR or LEG, far and -0.02 or 0
  local ta = f.ta or up and 90 + L.clamp((f[1] - hx) * 1.1, -26, 26) or -90 + L.clamp((f[1] - hx) * 0.8, -22, 22)
  local ax, ay = pol(f[1], f[2], ta + 180, 6)
  local dx, z = ax - hx, f.z or 9
  local h = math.max(0.01, math.sqrt(dx * dx + z * z))
  local kh, kv, eh, ev = ik(0, 0, h, ay - hy, 16 * (f.k or 1), 15 * (f.k or 1), f.bend or (up and -1 or 1))
  local kx, ky = hx + dx / h * kh, hy + kv
  ax, ay = hx + dx / h * eh, hy + ev
  if f.knee then kx, ky = f.knee[1], f.knee[2]; ax, ay = pol(f[1], f[2], ta + 180, 6) end
  local fx, fy = pol(ax, ay, ta, 5)
  limb(img, hx, hy, kx, ky, 1.8, 1, ramp, bias, not far and function(t, v, i) if t < 0.55 and L.noise(t * 16 + hx, v * 2 + 30, 2.4, 13) > 0.6 then return MOSS[L.clamp(i - 1, 1, 4)] end end or nil)
  local steep = math.abs(ay - ky) > math.abs(ax - kx)
  line(img, kx, ky, ax, ay, ramp[far and 2 or 3], steep and -1 or 0, steep and 0 or 1)
  line(img, kx, ky, ax, ay, ramp[far and 4 or 6])
  line(img, ax, ay, fx, fy, ramp[far and 4 or 5])
  local px, py = L.round(X(kx) - 0.5), L.round(Y(ky) - 0.5)
  local out = math.atan(ky - hy, kx - hx)
  L.px(img, px + L.round(math.cos(out) * 2), py - L.round(math.sin(out) * 2), ramp[far and 4 or 5]) -- a thorn
  L.rect(img, px - 1, py - 1, 3, 3, ramp[far and 3 or 4])
  L.rect(img, px, py - 1, 2, 2, ramp[far and 4 or 6])
  local qx, qy = L.round(X(ax) - 0.5), L.round(Y(ay) - 0.5)
  L.rect(img, qx - 1, qy - 1, 2, 2, ramp[far and 4 or 5])
  local turn = f.turn or (math.cos(rad(ta)) * (hy - fy) - math.sin(rad(ta)) * (hx - fx) > 0 and 1 or -1)
  if up and not f.ta and f[2] == 24 then grip(img, fx, -turn, far, true)
  elseif not up and not f.ta and f[2] == 0 then grip(img, fx, f.turn or (f[1] < hx and -1 or 1), far)
  else hook(img, fx, fy, ta, turn, far) end
  if heat > 0 then joints[#joints + 1] = { px, py, qx, qy, heat, hidden = img } end
end

-- MOUTH: no eyes, no face, only a round mouth like a drain. This is how it looks from the side, turned up like a cup.
local CUP = { "w..w..w..w..w", "vvrvvrvvrvvrv", "aaaaaaaaaaavv", "cbbaaaaaaaaab", ".ccbbbbbbbbb.", "...cccbbbb..." }
-- And from the front: o opens it, heat lights it up.
local function mouth(img, glow, x, y, a, o, heat)
  local ix, iy, ca, sa = L.round(X(x) - 0.5), L.round(Y(y) - 0.5), math.cos(rad(a)), -math.sin(rad(a))
  local wide, deep = math.floor(5.7 + o * 3.4) + 0.4, math.floor(4.2 + o * 4) + 0.4
  local teeth, hole = o > 0.4 and 11 or 7, 0.35 + o * 0.28
  for j = -10, 10 do for i = -10, 10 do
    local along, across = i * ca + j * sa, -i * sa + j * ca
    local e = math.sqrt((along / deep) ^ 2 + (across / wide) ^ 2)
    if e <= 1 then
      local px = (1 - e) * (deep + wide) / 2 -- px in from the rim, about
      local th = (math.atan(across / wide, along / deep) / (2 * math.pi) * teeth + 0.25) % 1
      local c, lit = SHELL[L.clamp(tone(SHELL, i / wide * 0.95, j / wide * 0.95, 0.02), 3, 6)]
      if px > 1.3 then
        local q = e * wide / (wide - 1.3)
        local tooth = math.abs(th - 0.5) < 0.1 + 0.36 * (q - hole) / (1 - hole) -- pointed inwards
        if q > hole and tooth then c = o > 0.3 and (q < hole + 0.3 and R.steel[6] or R.steel[5]) or q < hole + 0.3 and R.steel[5] or R.stone[7]
        else
          c = q > hole * 0.7 and R.red[1] or INK
          if heat > 0 then lit = q < hole * heat - 0.22 and CORE or q < hole * (0.4 + heat * 0.7) and HOT or DIM end
        end
      end
      L.px(img, ix + i, iy + j, c)
      if lit then L.px(glow, ix + i, iy + j, lit) end
    end
  end end
end

local function feeler(img, x, y, f, far) -- f = { angle, curl, wave, phase, length }
  local n, at, low = f[5] or 10, { { 0, 0 } }, -1
  for i = 1, n do
    local x2, y2 = pol(at[i][1], at[i][2], f[1] + f[2] * i / n + math.sin((f[4] or 0) - i * 0.5) * (f[3] or 0) * i / n, 3)
    at[i + 1] = { x2, y2 }; low = math.min(low, y2)
  end
  local s = math.min(1, (y + 21.5) / -low) -- a little shorter where the picture ends
  for i = 1, n do
    local a, b = at[i], at[i + 1]
    line(img, x + a[1] * s, y + a[2] * s, x + b[1] * s, y + b[2] * s, i > n - 2 and R.steel[far and 5 or 6] or i % 2 == 0 and R.stone[far and 5 or 6] or (far and R.stone[6] or R.steel[5]))
  end
end

-- Falling, seen from below and in front: shells stacked behind the open mouth, legs like the rays of a star.
local function star(im, p, joints)
  local glow, b, w = im["glow"], im["body"], p.star
  for i, d in ipairs{ -1, 1 } do
    leg(im["far"], joints, d * 4, 23, { d * (36 - w * 2), 33 + w * 5, z = 0, ta = -90 + d * 10, bend = 1, k = 1.1 }, false, true, p.heat)
    leg(im["back" .. i], joints, d * 7, 15, { d * (45 + w), 4 + w * 5, z = 0, ta = -90 + d * 2, bend = 1, k = 1.18 }, false, false, p.heat)
    leg(im["near" .. i], joints, d * 6, 8, { d * (27 + w * 3), -15 + w * 3, z = 0, ta = -90 - d * 14, bend = 1, k = 1.04 }, false, false, p.heat)
    feeler(im["feel2"], d * 4, 13, { 90 - d * (24 + w * 6), d * (30 - w * 26), 14, w * 2 + i, 13 }, i == 1)
  end
  for k, e in ipairs{ { 29, 5 }, { 25.5, 7.4 }, { 21, 9.4 }, { 16, 10.6 }, { 10.5, 10.4 } } do
    local cy, r = e[1], e[2]
    for y = -12, 12 do for x = -13, 13 do
      local nx, ny = (x + 0.5) / r, (y + 0.5) / (r * 0.86)
      local d = math.sqrt(nx * nx + ny * ny)
      if d <= 1 then
        local px = (1 - d) * r
        local j = tone(SHELL, nx, ny, -0.2)
        if ny < 0.4 then j = px < 1.2 and 6 or px > 3.4 and j - 1 or j end
        local n = L.noise(x + 50, y + k * 7, 3.1, 8) + (k < 4 and 0.2 or 0) - math.abs(nx) * 0.24
        local c = SHELL[L.clamp(j, 1, 6)]
        if n > 0.66 then c = MOSS[L.clamp(tone(MOSS, nx, ny, -0.24), 2, px < 1.2 and 5 or 4)] end
        L.px(b, X(x), Y(cy) + y, c)
      end
    end end
    if k < 5 then -- the shadow of the next shell
      local e2 = ({ { 25.5, 7.4 }, { 21, 9.4 }, { 16, 10.6 }, { 10.5, 10.4 } })[k]
      for y = -13, 13 do for x = -14, 14 do
        local d = math.sqrt(((x + 0.5) / (e2[2] + 1)) ^ 2 + ((y + 0.5) / (e2[2] * 0.86 + 1)) ^ 2)
        if d <= 1 and L.solid(b, X(x), Y(e2[1]) + y) then L.px(b, X(x), Y(e2[1]) + y, R.moss[1]) end
      end end
    end
    if k == 1 then mushroom(b, glow, -2, 32, 100, { 0, 4, 3.6, 0 }, p.heat); mushroom(b, glow, 5, 29, 60, { 0, 3.4, 2, 0 }, p.heat) end
    if k == 2 then mushroom(b, glow, -6, 27, 135, { 0, 3.6, 3, 0 }, p.heat) end
  end
  mouth(im["head"], glow, 0, 5, -90, p.o, p.heat)
end

-- Puffs of dust and spores, from thick to nearly gone. They have no outline.
local PUFFS = {
  { "...aaa...", ".aaaabb..", "aaabbbbb.", "aabbbbbcc", ".bbbbcccc", "..cccccc." },
  { "..aa.....", ".aabb.aa.", "aabbb.bbb", ".bb..bbcc", "...bbccc.", "...cc...." },
  { "..aa...a.", ".ab...bb.", "......b..", "bb..b....", ".b..cc.cc", "......c.." },
  { ".aa..", ".abb.", "abbcc", ".ccc." },
  { ".a...", "ab.b.", "...bb", ".cc.." },
}
local function puffs(img, list, a, b, c)
  for _, d in ipairs(list) do
    local rows = PUFFS[d[3]]
    L.stamp(img, rows, { a = a, b = b, c = c }, L.round(X(d[1]) - #rows[1] / 2), L.round(Y(d[2]) - #rows / 2))
  end
end

local HIPS = { 26, 19, 12 }
local ORDER = { "feel2", "far", "back3", "back2", "back1", "body", "near3", "near2", "near1", "head", "feel1" }
local function draw(im, p)
  LIGHT = p.up and BELOW or ABOVE
  local glow, heat, joints = im["glow"], p.heat or 0, {}
  if p.star then star(im, p, joints)
  else
    local s = spine(p)
    for i = 1, 3 do local x, y = s.at(HIPS[i], -0.85); leg(im["far"], joints, x + 1.5, y + 1, p.f[i], p.up, true, heat) end
    body(im["body"], s)
    if not p.floor then fringe(im["body"], s, p.sway or 0) end
    for i, m in ipairs(SHROOMS) do
      local x, y, a = s.at(m[1], 1)
      if not p.floor or y + math.sin(rad(a + m[4])) * (m[2] + m[3]) > 0.5 then mushroom(im["body"], glow, x, y, a, m, heat, (p.sway or 0) * m[2] / 6) end
    end
    for i = 3, 1, -1 do local x, y = s.at(HIPS[i], p.hips or -0.75); leg(im[((p.up or p.behind) and "back" or "near") .. i], joints, x, y, p.n[i], p.up, false, heat) end
    local mx, my = pol(s[N][1], s[N][2], p.h, 1)
    local bx, by = pol(mx, my, p.h + 90 * p.side, p.cup and 5.5 or 3.4)
    feeler(im["feel2"], bx, by, p.fe[2], true)
    if p.cup then L.stamp(im["head"], CUP, { w = R.steel[6], v = R.steel[5], r = R.red[1], a = R.stone[7], b = R.stone[6], c = R.stone[5] }, L.round(X(mx) - 6.5), L.round(Y(my) - 3))
    else mouth(im["head"], glow, mx, my, p.h, p.o or 0, heat) end
    feeler(im["feel1"], bx, by, p.fe[1])
  end
  if p.dust then puffs(glow, p.dust, R.stone[6], R.stone[5], R.stone[4]) end
  if p.spores then puffs(glow, p.spores, R.steel[5], R.moss[6], R.moss[5]) end
  -- Joints light up, unless something lies in front of them
  local function free(j, x, y)
    local above = false
    for _, n in ipairs(ORDER) do
      if above and L.solid(im[n], x, y) then return false end
      if im[n] == j.hidden then above = true end
    end
    return true
  end
  for _, j in ipairs(joints) do
    for y = -1, 1 do for x = -1, 1 do if free(j, j[1] + x, j[2] + y) and (j[5] > 0.5 or x * y == 0) then L.px(glow, j[1] + x, j[2] + y, x == 0 and y == 0 and j[5] > 0.4 and CORE or HOT) end end end
    if j[5] > 0.5 and free(j, j[3], j[4]) then L.rect(glow, j[3] - 1, j[4] - 1, 2, 2, HOT) end
  end
  for _, img in pairs(im) do -- nothing sticks through the ceiling or the floor
    for y = 0, img.height - 1 do if p.up and y <= 40 or p.floor and y >= 64 then for x = 0, img.width - 1 do if L.solid(img, x, y) then img:drawPixel(x, y, 0) end end end end
  end
end

-- POSES. x, y is the middle of its spine and a the angle; cr and cf curl the rear and the front half towards the belly, h is where the mouth points and o how far it opens.
-- side is 1 with its back up and -1 with its back down. up holds on to the ceiling, floor stands or lies on the ground. fe are the feelers.
-- n and f are the near and far hooks from front to back: x, y, then z (towards the viewer), ta (where the last joint points), k (length), bend (1 lifts the knee), knee (its exact place), turn (0 hides the hook).
local cling, creep = {}, {}
for i = 0, 5 do -- breathes, and its feelers sweep the air below, the far one a little later
  local q = i / 6 * math.pi * 2
  cling[i + 1] = { up = true, side = -1, x = -1, y = ({ 8.6, 8.6, 7.6, 7.6, 7.6, 8.6 })[i + 1], a = -2, cr = 30, cf = -10, h = -52 + math.sin(q + 0.6) * 7, o = ({ 0.1, 0.1, 0.16, 0.22, 0.16, 0.1 })[i + 1],
    n = { { 32, 24 }, { 8, 24, z = 15 }, { -30, 24 } }, f = { { 24, 24 }, { -4, 24, z = 15 }, { -23, 24 } }, sway = math.sin(q - 0.8) * 1.2,
    fe = { { -16 + math.sin(q) * 14, -62 + math.sin(q + 1) * 24, 10, q }, { -92 + math.sin(q - 0.7) * 12, -20 + math.sin(q + 0.3) * 26, 10, q - 0.7 } } }
end
for i = 0, 7 do -- three hooks hold while the other three reach ahead; 5.5 px a frame
  local q = i / 8
  local w = q * math.pi * 2
  local function foot(c, ph, z)
    local t = (q + ph) % 1
    if t <= 0.5 then return { c + 11 - 44 * t, 24, z = z } end
    local k = (t - 0.5) * 2
    return { c - 11 + 22 * (k * k * (3 - 2 * k)), 24 - math.sin(k * math.pi) * 6, z = z }
  end
  creep[i + 1] = { up = true, side = -1, x = -1, y = 8.1 + L.round(math.sin(w * 2)) * 0.5, a = -2 + math.sin(w) * 1.5, cr = 30 + math.cos(w * 2) * 5, cf = -12 + math.sin(w * 2) * 4, h = -40 + math.sin(w) * 9, o = 0.1,
    sway = math.cos(w * 2) * 1.4, n = { foot(28, 0), foot(5, 0.5, 14), foot(-25, 0) }, f = { foot(28, 0.5), foot(5, 0, 14), foot(-25, 0.5) },
    fe = { { -8 + math.sin(w) * 8, -58, 16, w }, { -44 - math.sin(w) * 8, -46, 16, w + 2.6 } } }
end

-- The warning: the front half swings down, rears back and opens
local T3 = { up = true, side = -1, x = -5, y = 2.4, a = -78, cr = -44, cf = 58, h = -30, o = 0.85, heat = 0.8, len = 0.9, sway = -1,
  n = { { 32, -3, ta = -64, z = 0, bend = 1 }, { 13, 24, z = 3 }, { -30, 24 } }, f = { { -30, -10, ta = -116, z = 0, bend = 1 }, { 1, 24, z = 3 }, { -21, 24 } },
  fe = { { 186, 14, 8, 0, 9 }, { 206, 8, 8, 2, 9 } } }
local T1 = with(cling[1], { a = -18, y = 5.6, cr = 8, cf = -40, h = -76, o = 0.34, heat = 0.36,
  n = { { 31, 8, ta = 50, z = 0, bend = -1 }, { 11, 24, z = 12 }, { -30, 24 } }, f = { { 23, 15, ta = 60, z = 0, bend = -1 }, { -2, 24, z = 12 }, { -22, 24 } }, fe = { { 6, -56, 12, 1 }, { -24, -40, 12, 3 } } })
local T2 = with(T3, { a = -66, x = -4, y = 3, cr = -50, cf = -10, h = -98, o = 0.6, heat = 0.6, sway = 2,
  n = { { 28, -9, ta = -50, z = 0, bend = 1 }, { 12, 24, z = 5 }, { -30, 24 } }, f = { { -24, -14, ta = -124, z = 0, bend = 1 }, { 0, 24, z = 5 }, { -22, 24 } }, fe = { { 170, 50, 10, 1 }, { 190, 30, 10, 3 } } })
local T4 = with(T3, { o = 1.05, heat = 1, x = -6, y = 3, cf = 70, h = -24, n = { { 36, 4, ta = -58, z = 0, bend = 1, k = 1.06 }, { 13, 24, z = 3 }, { -30, 24 } }, f = { { -34, -4, ta = -122, z = 0, bend = 1, k = 1.06 }, { 1, 24, z = 3 }, { -21, 24 } }, fe = { { 190, 6, 10, 1.5, 9 }, { 210, 0, 10, 3.4, 9 } } })

-- On the floor
local STAND = { floor = true, side = 1, x = -1, y = 11, a = 4, cr = 26, cf = 10, h = -30, o = 0.1, hips = -0.4,
  n = { { 31, 0, z = 3, k = 1.1 }, { 11, 0, z = 13 }, { -30, 0, z = 3, k = 1.1 } }, f = { { 24, 0, z = 4, k = 1.1 }, { -5, 0, z = 13 }, { -23, 0, z = 4, k = 1.1 } }, fe = { { 40, -90, 10, 0 }, { 70, -80, 10, 2 } } }
local FLAT = with(STAND, { y = 5.4, a = 0, cr = -8, cf = 2, h = -4, fat = 0.78, len = 1.1, o = 0.25,
  n = { { 45, 1.5, ta = -8, z = 0, turn = -1 }, { 20, 0, z = 22 }, { -45, 1.5, ta = 188, z = 0, turn = 1 } }, f = { { 38, 3, ta = -12, z = 0, turn = -1 }, { -12, 0, z = 22 }, { -38, 3, ta = 192, z = 0, turn = 1 } },
  fe = { { 96, 50, 8, 0 }, { 60, 50, 8, 2 } }, dust = { { -51, 4, 1 }, { -42, 8, 4 }, { 53, 4, 1 }, { 44, 9, 4 } } })
local function back(o) return with({ floor = true, side = -1, x = -1, y = 8.8, a = 0, cr = 44, cf = 40, h = 40, o = 0.3, fe = { { 20, -60, 16, 0 }, { 50, -70, 16, 2 } } }, o) end -- on its back
local KICK1 = back{ a = -8, h = 48, n = { { 34, 27, z = 0, ta = 40 }, { 9, 42, z = 0, ta = 80 }, { -31, 27, z = 0, ta = 120 } }, f = { { 25, 37, z = 0, ta = 70 }, { -6, 41, z = 0, ta = 120 }, { -22, 37, z = 0, ta = 150 } } }
local KICK2 = back{ a = 8, h = 30, o = 0.5, n = { { 22, 41, z = 0, ta = 100, k = 1 }, { -6, 38, z = 0, ta = 140, k = 1 }, { -24, 38, z = 0, ta = 80, k = 1 } }, f = { { 34, 29, z = 0, ta = 20, k = 1 }, { 10, 42, z = 0, ta = 60, k = 1 }, { -34, 26, z = 0, ta = 160, k = 1 } }, fe = { { 0, 60, 16, 2 }, { 80, -60, 16, 3 } } }
local KICK3 = back{ a = -4, h = 56, n = { { 36, 22, z = 0, ta = 10 }, { 14, 40, z = 0, ta = 50 }, { -20, 41, z = 0, ta = 110 } }, f = { { 18, 41, z = 0, ta = 110 }, { -12, 38, z = 0, ta = 150 }, { -34, 30, z = 0, ta = 100 } }, fe = { { 40, -80, 16, 4 }, { 10, -30, 16, 5 } } }
local CROUCH = with(STAND, { y = 7.6, a = 8, cr = 20, cf = -20, h = 40, n = { { 24, 0, z = 3, k = 1.1 }, { 5, 0, z = 12 }, { -25, 0, z = 3, k = 1.1 } }, f = { { 17, 0, z = 4, k = 1.1 }, { -5, 0, z = 12 }, { -18, 0, z = 4, k = 1.1 } }, fe = { { 95, 60, 8, 0 }, { 120, 50, 8, 2 } } })
local CROUCH2 = with(CROUCH, { y = 6.6, a = 15, cf = -26, h = 64, n = { { 21, 0, z = 2, k = 1.12 }, { 4, 0, z = 11 }, { -23, 0, z = 2, k = 1.12 } }, f = { { 15, 0, z = 3, k = 1.12 }, { -5, 0, z = 11 }, { -17, 0, z = 3, k = 1.12 } }, fe = { { 130, 50, 8, 1 }, { 150, 40, 8, 3 } } })
local RISE1 = { side = 1, behind = true, x = 0, y = 21, a = 92, cr = 8, cf = -6, h = 84, cup = true, len = 1.14, fat = 0.86, hips = -0.4,
  n = { { 11, 58, ta = 98, z = 0, k = 0.8, bend = -1 }, { 14, -8, ta = -80, z = 0, k = 0.92 }, { 5, -20, ta = -88, z = 0, k = 1 } }, f = { { -7, 59, ta = 82, z = 0, k = 0.8 }, { -13, -8, ta = -102, z = 0, k = 0.96, bend = -1 }, { -5, -19, ta = -94, z = 0, k = 1, bend = -1 } },
  fe = { { 214, 40, 8, 0, 9 }, { -20, -50, 8, 2, 9 } } }
local RISE2 = with(RISE1, { y = 10, len = 1.2, fat = 0.8, n = { { 8, 45, ta = 98, z = 0, k = 0.72, bend = -1 }, { 8, -18, ta = -86, z = 0, k = 0.9 }, { 3, -22, ta = -90, z = 0, k = 0.8 } }, f = { { -5, 46, ta = 82, z = 0, k = 0.72 }, { -9, -18, ta = -96, z = 0, k = 0.94, bend = -1 }, { -3, -21, ta = -92, z = 0, k = 0.8, bend = -1 } },
  fe = { { 226, 34, 8, 1, 9 }, { -36, -44, 8, 3, 9 } } })
-- Turns a whole pose round a point
local function spin(p, by, cx, cy)
  local ca, sa = math.cos(rad(by)), math.sin(rad(by))
  local function at(x, y) return cx + (x - cx) * ca - (y - cy) * sa, cy + (x - cx) * sa + (y - cy) * ca end
  local o = with(p, { a = p.a + by, h = p.h + by, n = {}, f = {}, fe = {} })
  o.x, o.y = at(p.x, p.y)
  for _, k in ipairs{ "n", "f" } do for i, l in ipairs(p[k]) do local x, y = at(l[1], l[2]); o[k][i] = with(l, { x, y, ta = (l.ta or -90) + by, knee = l.knee and { at(l.knee[1], l.knee[2]) } }) end end
  for i, l in ipairs(p.fe) do o.fe[i] = with(l, { l[1] + by }) end
  return o
end
-- Rolled up, legs folded flat against its side like the spokes of a wheel
local BALL = back{ floor = false, x = 0, y = 4.4, cr = 108, cf = 100, h = 168, o = 0, fat = 0.88, len = 0.82, hips = -0.2, n = {}, f = {}, fe = { { 84, -96, 8, 0, 9 }, { 110, -70, 8, 1, 7 } } }
for i, a in ipairs{ 318, 278, 238 } do
  local kx, ky = pol(0, 12.4, a + 4, 13)
  local tx, ty = pol(0, 12.4, a + 60, 2)
  BALL.n[i] = { tx, ty, z = 0, ta = math.deg(math.atan(ty - ky, tx - kx)), turn = 0, knee = { kx, ky } }
  BALL.f[i] = BALL.n[i]
end
-- Legs folded over its belly like a dead spider's; k opens them up again
local function folded(k)
  local o = { n = {}, f = {} }
  for i, d in ipairs{ { 238, 5, 22, 9, 22 }, { 265, -2, 23, 2, 24 }, { 308, -9, 21, -6, 23 } } do
    o.n[i] = { -i, 12 + k, z = 0, ta = d[1], turn = 0, k = 0.7, knee = { -1.5 + (d[2] + 1.5) * k, 14 + (d[3] - 14) * k } }
    o.f[i] = { 1 - i, 13 + k, z = 0, ta = d[1], turn = 0, k = 0.56, knee = { -1.5 + (d[4] + 1.5) * k, 14 + (d[5] - 14) * k } }
  end
  return o
end
local DEAD = with(back{ y = 8.2, fat = 0.94, len = 0.96, cr = 60, cf = 72, h = 108, o = 0, fe = { { -34, -36, 0, 0, 7 }, { -10, -84, 0, 0, 8 } } }, folded(1))

build("crawler", 128, 88, 64, 64, { "feel2", "far", "back3", "back2", "back1", "body", "near3", "near2", "near1", "head", "feel1", "glow" }, {
  { "cling", 170, cling }, { "creep", 70, creep },
  { "tell", 100, { T1, T2, T3, T4 } },
  { "drop", 70, { { star = 0, o = 0.9, heat = 1 }, { star = 1, o = 1, heat = 1 } } },
  { "rest", 190, { FLAT, KICK1, KICK2, KICK3, STAND } },
  { "crouch", 90, { CROUCH, CROUCH2 } },
  { "rise", 80, { RISE1, RISE2 } },
  { "tumble", 90, { spin(BALL, 160, 0, 12), spin(BALL, -25, 0, 12) } },
  { "death", 110, {
    with(KICK1, { y = 13, a = -12, o = 0.9, fe = { { 60, -40, 16, 0 }, { 90, -50, 16, 2 } } }), with(mix(KICK2, DEAD, 0.12), { o = 0.6, dust = { { 25, 3, 4 }, { -30, 3, 4 } } }),
    with(mix(KICK2, DEAD, 0.4), { spores = { { -22, 8, 4 } } }), with(with(mix(KICK2, DEAD, 0.68), folded(1.6)), { spores = { { -25, 11, 1 }, { -17, 19, 4 }, { 21, 9, 4 } } }),
    with(with(mix(KICK2, DEAD, 0.92), folded(1.25)), { spores = { { -28, 18, 2 }, { -18, 28, 5 }, { 24, 17, 5 } } }), DEAD } },
}, draw)
