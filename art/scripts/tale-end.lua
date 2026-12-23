-- Draws the five story pictures that close the game: the machine stops, the way home, the lamps of Line 4, the city answers, the boat.
-- Each is a back layer and a front layer (f), 940 x 360. tale-8l has the lights of the city, one slice each, in the order they come on.
-- Everybody sees the middle 640 (x 150 to 789); the text covers y 284 to 359.
-- pieces: tale-5 tale-5f tale-6 tale-6f tale-7 tale-7f tale-8 tale-8f tale-8l tale-9 tale-9f
-- NOTE: running this again overwrites hand edits made in those files.
local ROOT, ONLY = app.params.root, app.params.only or ""
local L = dofile(ROOT .. "/art/scripts/lib.lua")
local R, INK = L.ramp, L.INK
local S, M, RU, TE, CO, RE, SE, GL, DU = R.stone, R.moss, R.rust, R.teal, R.coat, R.red, R.steel, R.glow, R.dusk
local px, rect, line, at, noise, irnd, rnd, lerp, clamp, round = L.px, L.rect, L.line, L.at, L.noise, L.irnd, L.rnd, L.lerp, L.clamp, L.round
local floor, ceil, abs, max, min, sin, cos, sqrt, pi = math.floor, math.ceil, math.abs, math.max, math.min, math.sin, math.cos, math.sqrt, math.pi
local W, H = 940, 360
local function new(w, h) return Image(w or W, h or H, ColorMode.RGB) end
local function want(n) return ONLY == "" or ONLY == "tale-" .. n end
local function save(name, layers, slices) L.save(ROOT, "tale-" .. name, layers, W, H, slices) end

-- Helpers -----------------------------------------------------------------------------------------------------------
local function n2(x, y, c, salt) return noise(x, y, c, salt) * 0.65 + noise(x, y, c * 0.4, salt + 1) * 0.35 end
local B4 = { { 0, 8, 2, 10 }, { 12, 4, 14, 6 }, { 3, 11, 1, 9 }, { 15, 7, 13, 5 } }
local function bayer(x, y) return (B4[y % 4 + 1][x % 4 + 1] + 0.5) / 16 end
-- Whole steps with a dithered seam. w = 0: hard edge, 1: dithered all the way.
local function step(v, x, y, w) return floor(v + (bayer(x, y) - 0.5) * (w or 0.3)) end
local function pick(list, i) return list[clamp(i, 1, #list)] end
local function rad(a) return a * pi / 180 end
local function poly(im, pts, c) L.poly(im, pts, type(c) == "function" and c or function() return c end) end
-- Smooth closed (or open) line through points. {x, y, true} is a corner.
local function curve(pts, open, n)
  local out, N = {}, #pts
  n = n or 6
  local function P(i) if open then return pts[clamp(i, 1, N)] end return pts[(i - 1) % N + 1] end
  for i = 1, open and N - 1 or N do
    local a, b, c, d = P(i - 1), P(i), P(i + 1), P(i + 2)
    local tx1, ty1, tx2, ty2 = (c[1] - a[1]) * 0.5, (c[2] - a[2]) * 0.5, (d[1] - b[1]) * 0.5, (d[2] - b[2]) * 0.5
    if b[3] then tx1, ty1 = c[1] - b[1], c[2] - b[2] end
    if c[3] then tx2, ty2 = c[1] - b[1], c[2] - b[2] end
    for s = 0, n - 1 do
      local t = s / n; local t2, t3 = t * t, t * t * t
      local h1, h2, h3, h4 = 2 * t3 - 3 * t2 + 1, t3 - 2 * t2 + t, -2 * t3 + 3 * t2, t3 - t2
      out[#out+1] = { h1 * b[1] + h2 * tx1 + h3 * c[1] + h4 * tx2, h1 * b[2] + h2 * ty1 + h3 * c[2] + h4 * ty2 }
    end
  end
  if open then out[#out+1] = { pts[N][1], pts[N][2] } end
  return out
end
-- Calls fn(x, y) for every pixel inside.
local function scan(pts, fn)
  local y0, y1 = 1e9, -1e9
  for _, p in ipairs(pts) do y0 = min(y0, p[2]); y1 = max(y1, p[2]) end
  for y = floor(y0), ceil(y1) do
    local xs, cy = {}, y + 0.5
    for i = 1, #pts do
      local a, b = pts[i], pts[i % #pts + 1]
      if (a[2] <= cy) ~= (b[2] <= cy) then xs[#xs+1] = a[1] + (cy - a[2]) / (b[2] - a[2]) * (b[1] - a[1]) end
    end
    table.sort(xs)
    for i = 1, #xs - 1, 2 do for x = ceil(xs[i] - 0.5), floor(xs[i+1] - 0.5) do fn(x, y) end end
  end
end
local function segdist(x, y, ax, ay, bx, by) -- distance, and how far along
  local dx, dy = bx - ax, by - ay
  local t = clamp(((x - ax) * dx + (y - ay) * dy) / max(1e-6, dx * dx + dy * dy), 0, 1)
  local ex, ey = x - ax - dx * t, y - ay - dy * t
  return sqrt(ex * ex + ey * ey), t
end

-- Sculpting -----------------------------------------------------------------------------------------------------------
-- Large things are height maps with a material per pixel. light() gives them the light of the picture and brings them back to palette colours.
-- Material: c = colours in cold light, dark to light; w = the same in lamp light; g = gloss.
local MAT = {
  steel  = { c = { S[1], SE[1], SE[2], SE[3], SE[4], SE[5] }, w = { S[1], CO[2], CO[3], CO[4], CO[5], CO[6], GL[2] } },
  dark   = { c = { INK, S[1], SE[1], S[3], SE[2], S[5] }, w = { INK, CO[1], CO[2], CO[3], CO[4], CO[5] } },
  rust   = { c = { RU[1], RU[1], RU[2], RU[2], RU[3], RU[4] }, w = { RU[1], RU[2], RU[3], RU[4], RU[5], CO[6] } },
  coat   = { c = { CO[1], CO[2], CO[3], CO[4], CO[5], CO[6] }, w = { CO[1], CO[2], CO[3], CO[4], CO[5], CO[6], GL[2] } },
  red    = { c = { RE[1], RE[1], RE[2], RE[2], RE[3], RE[4] }, w = { RE[1], RE[2], RE[3], RE[3], RE[4], RE[4] } },
  moss   = { c = { M[1], M[2], M[2], M[3], M[4], M[5] }, w = { M[1], M[2], M[3], M[4], M[5], M[6] } },
  teal   = { c = { TE[1], TE[1], TE[2], TE[3], TE[4], TE[5] }, w = { TE[1], TE[2], TE[3], TE[4], TE[5], TE[6] } },
  leather= { c = { RU[1], RU[2], RU[3], RU[4], RU[5] }, w = { RU[1], RU[2], RU[3], RU[4], RU[5], CO[6] } },
  cloth  = { c = { DU[1], DU[2], DU[3], SE[3], SE[4] }, w = { DU[1], DU[2], DU[3], S[6], CO[6] } },
  brass  = { c = { CO[2], CO[3], CO[4], GL[1], CO[6], GL[2] }, w = { RU[2], CO[4], GL[1], CO[6], GL[2], SE[6] }, g = 0.5 },
  iron   = { c = { SE[1], SE[2], SE[3], SE[4], SE[5], SE[6] }, w = { SE[1], SE[2], SE[3], SE[4], SE[5], SE[6] }, g = 0.6 },
  wood   = { c = { RU[1], RU[1], CO[2], RU[2], CO[3], RU[3], CO[4] }, w = { RU[1], RU[2], CO[3], RU[3], CO[4], RU[4], CO[5] } },
  stone  = { c = { INK, S[1], S[2], S[3], S[4], S[5], S[6] }, w = { INK, CO[1], CO[2], CO[3], CO[4], CO[5], CO[6] } },
  skin   = { c = { CO[2], CO[4], CO[5], CO[6] }, w = { CO[3], RU[4], RU[5], CO[6], GL[2] } },
  hair   = { c = { S[4], S[5], S[6], S[7], SE[5] }, w = { CO[4], CO[5], CO[6], SE[5], SE[6] } },
}
local function part() return { z = {}, m = {}, k = {}, x0 = 9999, y0 = 9999, x1 = -9999, y1 = -9999 } end
local function key(x, y) return (y + 400) * 4096 + x + 1000 end
local function put(p, x, y, z, m, k)
  local i = key(x, y)
  p.z[i], p.m[i], p.k[i] = z, m, k or 0
  if x < p.x0 then p.x0 = x end; if x > p.x1 then p.x1 = x end
  if y < p.y0 then p.y0 = y end; if y > p.y1 then p.y1 = y end
end
-- Any shape, rounded towards its edge. o: r how far the rounding goes in, h how high, z base height, fn(x, y, d) gives material, brightness, extra height.
local function blob(p, pts, m, o)
  o = o or {}
  local r, h = o.r or 8, o.h or o.r or 8
  scan(pts, function(x, y)
    local d = 1e9
    for i = 1, #pts do local a, b = pts[i], pts[i % #pts + 1]; d = min(d, (segdist(x + 0.5, y + 0.5, a[1], a[2], b[1], b[2]))) end
    local q = 1 - min(1, d / r)
    local mm, k, dz = nil, 0, 0
    if o.fn then mm, k, dz = o.fn(x, y, d); if mm == false then return end end
    put(p, x, y, (o.z or 0) + sqrt(1 - q * q) * h + (dz or 0), mm or m, (o.k or 0) + (k or 0))
  end)
end
-- Tapered round bar. fn(t, s, x, y): t along, s across -1 to 1.
local function tube(p, ax, ay, bx, by, r1, r2, m, o)
  o = o or {}
  local dx, dy = bx - ax, by - ay
  local len2 = max(dx * dx + dy * dy, 0.001)
  local len, q = sqrt(len2), max(r1, r2) + 1
  for y = floor(min(ay, by) - q), ceil(max(ay, by) + q) do for x = floor(min(ax, bx) - q), ceil(max(ax, bx) + q) do
    local ux, uy = x + 0.5 - ax, y + 0.5 - ay
    local t = clamp((ux * dx + uy * dy) / len2, 0, 1)
    local r = lerp(r1, r2, t)
    local ex, ey = ux - dx * t, uy - dy * t
    local d2 = ex * ex + ey * ey
    if d2 <= r * r then
      local mm, k, dz = nil, 0, 0
      if o.fn then mm, k, dz = o.fn(t, (ux * -dy + uy * dx) / len / r, x, y) end
      if mm ~= false then put(p, x, y, (o.z or 0) + sqrt(r * r - d2) * (o.h or 1) + (dz or 0), mm or m, (o.k or 0) + (k or 0)) end
    end
  end end
end
-- Turned box around (cx, cy), b = bevel. fn(u, v) from its top left corner.
local function slab(p, cx, cy, ang, w, h, m, o)
  o = o or {}
  local ca, sa, q, b = cos(rad(ang)), sin(rad(ang)), ceil(sqrt(w * w + h * h) / 2) + 1, o.b or 1
  for y = floor(cy - q), ceil(cy + q) do for x = floor(cx - q), ceil(cx + q) do
    local dx, dy = x + 0.5 - cx, y + 0.5 - cy
    local u, v = dx * ca - dy * sa + w / 2, dx * sa + dy * ca + h / 2
    if u >= 0 and u < w and v >= 0 and v < h then
      local mm, k, dz = nil, 0, 0
      if o.fn then mm, k, dz = o.fn(floor(u), floor(v), x, y) end
      if mm ~= false then put(p, x, y, (o.z or 0) + min(b, u + 0.5, v + 0.5, w - u + 0.5, h - v + 0.5) + (dz or 0), mm or m, (o.k or 0) + (k or 0)) end
    end
  end end
end
local function box(p, x, y, w, h, m, o)
  o = o or {}
  local b = o.b or 1
  for v = 0, h - 1 do for u = 0, w - 1 do
    local mm, k, dz = nil, 0, 0
    if o.fn then mm, k, dz = o.fn(u, v, x + u, y + v) end
    if mm ~= false then put(p, x + u, y + v, (o.z or 0) + min(b, u, v, w - 1 - u, h - 1 - v) + (dz or 0), mm or m, (o.k or 0) + (k or 0)) end
  end end
end
local function ball(p, cx, cy, r, m, o) tube(p, cx, cy, cx, cy + 0.01, r, r, m, o) end
-- Lights a part and paints it. o: amb base light, sun {x, y, z, strength} direction to the light, lamps { {x, y, z, reach, strength} }, warm sun = lamp colours,
-- rim { {dx, dy, add, warm} } edges that face a light, line outline colour or false, shade(x, y) brightness to add, soft dithering, cap most lamp light.
local function light(im, p, o)
  local z, m, out = p.z, p.m, {}
  local sx, sy, sz, ss = 0, 0, 1, 0
  if o.sun then local l = sqrt(o.sun[1] ^ 2 + o.sun[2] ^ 2 + o.sun[3] ^ 2); sx, sy, sz, ss = o.sun[1] / l, o.sun[2] / l, o.sun[3] / l, o.sun[4] end
  for y = p.y0, p.y1 do for x = p.x0, p.x1 do
    local i = key(x, y)
    local mm = m[i]
    if mm then
      local c = z[i]
      local a, b, u, d = z[i - 1] or c - 0.6, z[i + 1] or c - 0.6, z[i - 4096] or c - 0.6, z[i + 4096] or c - 0.6
      local nx, ny = clamp((a - b) * 0.5, -3, 3), clamp((u - d) * 0.5, -3, 3)
      local il = 1 / sqrt(nx * nx + ny * ny + 1)
      local cold = (o.amb or 0.3) + ss * max(0, (nx * sx + ny * sy + sz) * il)
      local g = mm.g and max(0, (nx * sx + ny * sy + sz) * il) ^ 14 * mm.g * ss or 0
      local warm = 0
      for _, l in ipairs(o.lamps or {}) do
        local lx, ly, lz = l[1] - x, l[2] - y, l[3] - c
        local dist = sqrt(lx * lx + ly * ly + lz * lz)
        if dist < l[4] then
          local f = max(0, (nx * lx + ny * ly + lz) * il / dist)
          local fall = (1 - dist / l[4]) ^ 1.2 * l[5]
          warm = warm + f * fall
          if mm.g then g = g + f ^ 14 * mm.g * min(1, fall * 1.6) end
        end
      end
      for _, r in ipairs(o.rim or {}) do
        if not m[key(x + r[1], y + r[2])] then if r[4] then warm = warm + r[3] else cold = cold + r[3] end end
      end
      warm = min(warm, o.cap or 9)
      if o.shade then local q = o.shade(x, y); cold, warm = cold + q, warm > 0 and warm + min(0, q) or warm end
      local w = o.warm or warm > (cold - 0.12) * 0.85 + (bayer(x, y) - 0.5) * 0.12
      local ramp = w and mm.w or mm.c
      local v = max(cold * (w and 0.8 or 1), 0) + max(warm, 0) + g + p.k[i]
      out[i] = { ramp, clamp(1 + step(v * #ramp, x, y, o.soft or 0), 1, #ramp) }
    end
  end end
  for y = p.y0, p.y1 do for x = p.x0, p.x1 do -- no lonely pixels: one that differs from all its neighbours joins them
    local i = key(x, y)
    local q = out[i]
    if q then
      local c, n, same = q[1][q[2]], nil, false
      for _, j in ipairs{ i - 1, i + 1, i - 4096, i + 4096 } do local e = out[j]; if e then if e[1][e[2]] == c then same = true else n = n or e end elseif e == nil then same = same end end
      if not same and n and not o.keep then c = n[1][n[2]] end
      px(im, x, y, c)
    end
  end end
  if o.line ~= false then
    local lc = o.line or INK
    for y = p.y0 - 1, p.y1 + 1 do for x = p.x0 - 1, p.x1 + 1 do
      local i = key(x, y)
      if not m[i] and (m[i - 1] or m[i + 1] or m[i - 4096] or m[i + 4096]) then px(im, x, y, type(lc) == "function" and lc(x, y) or lc) end
    end end
  end
end

-- Figures ---------------------------------------------------------------------------------------------------------------
-- Two bones from a to b, y up. bend picks the side of the joint.
local function ik(ax, ay, bx, by, l1, l2, bend)
  local dx, dy = bx - ax, by - ay
  local d = clamp(sqrt(dx * dx + dy * dy), abs(l1 - l2) + 0.05, l1 + l2 - 0.05)
  local base = math.atan(dy, dx)
  local a = math.acos(clamp((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d), -1, 1))
  return ax + cos(base + a * bend) * l1, ay + sin(base + a * bend) * l1, ax + cos(base) * d, ay + sin(base) * d
end
local function pol(x, y, a, d) return x + cos(rad(a)) * d, y + sin(rad(a)) * d end

-- The hero at any size: k = 1 is the 60 px of the game, f = 1 looks right, -1 left. (ox, oy) = between the feet. Pose as in hero.lua.
-- lt = light for light(). p.mat: other materials, p.bare: no pack, p.load(): something else to carry, p.tail: length of the scarf, p.sash: cloth that ties the load on, p.hold(): something in the hands, p.hand "flat": laid on something.
local function hero(im, ox, oy, k, f, p, lt)
  local function X(x) return ox + f * x * k end
  local function Y(y) return oy - y * k end
  local function T(q, ax, ay, bx, by, r1, r2, m, o) tube(q, X(ax), Y(ay), X(bx), Y(by), r1 * k, r2 * k, m, o) end
  local function P(list) local o = {}; for i, v in ipairs(list) do o[i] = { X(v[1]), Y(v[2]), v[3] } end; return o end
  local MAT = p.mat or MAT
  local hx, hy = p.hip[1], p.hip[2]
  local up = 90 - p.lean
  local function B(a, b) local x, y = pol(hx, hy, up, b); return pol(x, y, up - 90, a) end -- a to the front, b up along the back
  local nx, ny = B(0, 20)
  local shx, shy = B(0, 16.5)

  if p.scarf ~= false then -- tail of the scarf, two ends
    for e = 0, 1 do
      local q = part()
      local x, y = nx - 4, ny + 0.5 - e
      local top, low = {}, {}
      for i = 0, (p.tail or 7) - e do
        local a = p.wind + (e == 0 and 0 or 13) + sin((p.wave or 0) * pi * 2 - i * (p.tail and p.tail > 9 and 0.62 or 0.95) - e) * (4 + min(i, 6) * 3.4)
        local w = p.tail and p.tail > 9 and 2.2 + sin(i * 0.9 + e) * 0.35 or 2.7 - abs(i - 4) * 0.12
        local px1, py1 = pol(x, y, a + 90, w); local px2, py2 = pol(x, y, a - 90, w)
        top[#top+1] = { px1, py1 }; table.insert(low, 1, { px2, py2 })
        x, y = pol(x, y, a, 4)
      end
      for _, v in ipairs(low) do top[#top+1] = v end
      blob(q, curve(P(top), false, 4), MAT.red, { r = 2.4 * k, h = 1.6 * k, k = e == 0 and 0 or -0.12, fn = function(px0, py0) return nil, 0, sin((px0 * f + py0 * 0.7) / k * 0.9) * 0.5 * k end })
      light(im, q, lt)
    end
  end
  if p.load then p.load(X, Y, k, f, B, T, P) end
  if not p.bare then -- backpack: canvas bag, bedroll, a pipe
    local q = part()
    local tx, ty = B(-10, 23); local ux, uy = B(-8.5, 13)
    T(q, ux, uy, tx, ty, 1.2, 1.2, MAT.steel)
    light(im, q, lt); q = part()
    local pts = {}
    for i, v in ipairs{ { -4, 17.5 }, { -9, 18.5 }, { -14.5, 15 }, { -16, 8 }, { -14.6, 2 }, { -9, 0.4 }, { -4, 1 } } do local a, b = B(v[1], v[2]); pts[i] = { a, b } end
    local sx, sy = B(-10, 9.4); local s2x, s2y = B(-10, 4.5)
    blob(q, curve(P(pts)), MAT.moss, { r = 6 * k, h = 5 * k, k = -0.06, fn = function(x, y, d)
      local u, v = (x - X(hx)) * f / k, (Y(hy) - y) / k
      local e = (v - (sy - hy)) + (u - (sx - hx)) * math.tan(rad(p.lean)) -- height over the strap
      if abs(e) < 0.8 then return MAT.leather, -0.12, 0.6 * k end
      if abs(e - 0.4) < 1.8 then return nil, -0.1, -0.5 * k end
      return nil, 0, sin(v * 1.1 + u * 0.8) * 0.28 * k
    end })
    light(im, q, lt); q = part()
    local ax, ay = B(-13.5, 18.6); local bx, by = B(-5.5, 20.2)
    T(q, ax, ay, bx, by, 3.6, 3.5, MAT.cloth, { fn = function(t, s) if abs(t - 0.32) < 0.07 or abs(t - 0.75) < 0.07 then return MAT.leather, 0, 0.4 * k end end })
    light(im, q, lt)
  end
  local function hand(q, x, y, a, kind) -- (x, y) wrist
    if kind == "flat" then -- laid on something, back of the hand to us
      local cx, cy = pol(x, y, a, 2.2)
      T(q, x, y, cx, cy, 2.4, 2.7, MAT.leather)
      for i = 0, 3 do local sx, sy = pol(cx, cy, a + 62 - i * 38, 1.9); local ex, ey = pol(sx, sy, a + 24 - i * 17, 3.9 - abs(i - 1.2) * 0.5); T(q, sx, sy, ex, ey, 0.95, 0.8, MAT.leather, { k = i % 2 == 0 and 0.05 or -0.08 }) end
      local tx, ty = pol(x, y, a + 88, 2); local ux, uy = pol(tx, ty, a + 60, 2.4); T(q, tx, ty, ux, uy, 1, 0.85, MAT.leather)
    else
      T(q, x, y, x + cos(rad(a)) * 1.4, y + sin(rad(a)) * 1.4, 2.8, 2.7, MAT.leather, { fn = function(t, s) if s > 0.1 and abs((s * 9) % 3 - 1.5) < 0.6 and t > 0.4 then return nil, -0.14 end end })
    end
  end
  local function arm(sx, sy, h, bend, dim, kind)
    local ex, ey, wx, wy = ik(sx, sy, h[1], h[2], 10.5, 10.5, bend or -1)
    local q = part()
    T(q, sx, sy, ex, ey, 4.7, 3.8, MAT.coat, { k = dim, fn = function(t, s) return nil, 0, (sin(t * 11 + s * 1.6) * 0.35 + sin(t * 5 - s * 2) * 0.3) * k end })
    T(q, ex, ey, wx, wy, 3.8, 2.7, MAT.coat, { k = dim, fn = function(t, s)
      if t > 0.42 and t < 0.94 then if abs(t - 0.6) < 0.045 or abs(t - 0.82) < 0.045 then return MAT.leather, dim - 0.1, 0.3 * k end; return MAT.steel, dim, 0.3 * k end -- scrap bracer
      return nil, 0, sin(t * 16 + s * 2) * 0.3 * k
    end })
    local a = math.deg(math.atan(wy - ey, wx - ex))
    hand(q, wx, wy, h[3] or a, kind)
    light(im, q, lt)
    return wx, wy, a
  end
  local function leg(lx, ly, foot, dim)
    local kx, ky, fx, fy = ik(lx, ly, foot[1], foot[2] + 5, 13.5, 13, 1)
    local q = part()
    T(q, lx, ly, kx, ky, 5.2, 4.2, MAT.cloth, { k = dim, fn = function(t, s) return nil, 0, sin(t * 9 + s * 2.4) * 0.3 * k end })
    T(q, kx, ky, fx, fy, 4.1, 3.5, MAT.coat, { k = dim - 0.1, fn = function(t, s) local b = (t * 5.2 + s * 0.35) % 1; return nil, b < 0.16 and -0.2 or 0, b * 0.5 * k end }) -- wraps
    T(q, kx + 0.4, ky + 0.8, kx + 1.1, ky - 1.8, 3.5, 3.1, MAT.steel, { k = dim })
    light(im, q, lt); q = part()
    local a = foot[3] or 0
    local tx, ty = pol(fx, fy - 2, a, 6.2)
    T(q, fx - 0.8, fy + 1.6, fx - 0.6, fy - 1.4, 3.6, 3.7, MAT.leather, { k = dim - 0.12, fn = function(t) if t < 0.16 then return nil, 0.16, 0.5 * k end end })
    T(q, fx - 0.8, fy - 1.8, tx, ty, 3.4, 2.7, MAT.leather, { k = dim - 0.12, fn = function(t, s) if s * f > 0.62 then return MAT.dark, -0.2 end if abs(t - 0.62) < 0.06 then return nil, -0.12, -0.3 * k end end })
    light(im, q, lt)
  end
  local dimb = p.back or -0.16
  if p.bh then arm(shx + 2, shy - 0.5, p.bh, p.bbend, dimb, p.bhand) end
  if not p.legless then leg(hx - 1.5, hy, p.bf, dimb); leg(hx + 1, hy, p.ff, 0) end

  do -- coat: skirt, then torso, strap, belt, scarf
    local q = part()
    local wx, wy = B(0, 3)
    if p.skirtpts then -- given by the pose, for sitting
      blob(q, curve(P(p.skirtpts)), MAT.coat, { r = 5 * k, h = 3.4 * k, fn = p.skirtfn and function(x, y, d) return p.skirtfn((x - ox) * f / k, (oy - y) / k, d) end })
    else
      local sw, fl = p.skirt or 0, p.flare or 0
      local hem = hy - 14.5 + fl
      local fx, bx = clamp(p.ff[1] * 0.42, -6, 9) + hx * 0.4, clamp(p.bf[1] * 0.42, -9, 6) + hx * 0.4
      local lo, hi = min(fx, bx), max(fx, bx)
      local pts = { { wx - 7, wy + 1.5, true }, { wx + 7, wy + 1.5, true }, { wx + 7.6, wy - 5 }, { hi + 7.4 + sw * 0.3, hem + 2, true }, { hi + 4 + sw * 0.4, hem + 2.6 }, { (hi + lo) / 2 + 3 + sw * 0.6, hem + 6, true },
        { (hi + lo) / 2 - 2 + sw, hem - 0.6, true }, { (hi + lo) / 2 - 6 + sw, hem - 1.6 }, { lo - 7.6 + sw, hem - 2 + abs(sw) * 0.35, true }, { wx - 8, wy - 6 } }
      blob(q, curve(P(pts), false, 5), MAT.coat, { r = 5 * k, h = 3 * k, fn = function(x, y, d)
        local u, v = (x - X(wx)) * f / k, (Y(wy) - y) / k -- v goes down from the belt as a negative number
        local t = clamp(-v / 14, 0, 1)
        local fold = sin(u * lerp(1.25, 0.72, t) + sin(v * 0.3 + 1) * 0.7) * lerp(0.7, 1.15, t)
        local kk = (y > Y(hem + 1.2) and -0.12 or 0)
        if u > 1.4 and u < 6.2 and v < -5.5 and v > -10.4 then local e = min(u - 1.4, 6.2 - u, -5.5 - v, v + 10.4); return nil, e < 0.55 and -0.2 or 0.09, fold * 0.4 * k end -- a patch
        return nil, kk, fold * k
      end })
    end
    light(im, q, lt); q = part()
    local pts = {}
    for i, v in ipairs{ { -7, 2.6, true }, { -8.8, 9 }, { -8.6, 15 }, { -5, 20.4 }, { 3.4, 20.6 }, { 7.6, 16 }, { 8.2, 9.5 }, { 7, 2.6, true } } do local a, b = B(v[1], v[2]); pts[i] = { a, b, v[3] } end
    local ca, sa = cos(rad(p.lean)), sin(rad(p.lean))
    blob(q, curve(P(pts)), MAT.coat, { r = 7 * k, h = 6 * k, fn = function(x, y, d)
      local gx, gy = (x + 0.5 - X(hx)) * f / k, (Y(hy) - y - 0.5) / k
      local a, b = gx * ca - gy * sa, gx * sa + gy * ca -- to the front, up along the back
      if b < 5.2 then -- belt
        if a > 3 and a < 6.4 then return MAT.brass, (a > 3.9 and a < 5.5 and b > 3.3 and b < 4.6) and -0.35 or 0.05, 0.7 * k end
        return MAT.leather, -0.18, 0.5 * k
      end
      local strap = (b - 6) * 0.72 + (a - 7) * 0.86 -- over the shoulder
      if abs(strap) < 1.35 then return MAT.leather, abs(strap) > 0.8 and -0.2 or -0.04, 0.6 * k end
      local fold = sin(a * 1.1 + b * 0.5) * clamp((9 - b) * 0.16, 0, 0.7) + sin((a + 9) * 0.5 - b * 0.9) * 0.35
      return nil, 0, fold * k
    end })
    local ox1, oy1 = B(-2.4, 0.6); local ox2, oy2 = B(1.6, -1.2) -- pouch
    T(q, ox1, oy1, ox2, oy2, 3, 2.8, MAT.leather, { k = -0.08, fn = function(t, s) if s * f < -0.05 and s * f > -0.3 then return nil, -0.16 end end })
    light(im, q, lt); q = part()
    if p.sash then -- a cloth tied over the shoulder and round the waist, knotted in front
      local a1, b1 = B(-5.5, 19.5); local a2, b2 = B(6.6, 9); local a3, b3 = B(-8.4, 7.4); local a4, b4 = B(6, 7)
      T(q, a3, b3, a4, b4, 1.7, 1.6, p.sash, { k = -0.14, fn = function(t, s) return nil, 0, sin(t * 20 + s * 2) * 0.3 * k end }); light(im, q, lt); q = part()
      T(q, a1, b1, a2, b2, 2, 1.8, p.sash, { k = -0.02, fn = function(t, s) return nil, 0, sin(t * 16 + s * 3) * 0.4 * k end }); light(im, q, lt); q = part()
      local e1, f1 = B(8.6, 3.6); local e2, f2 = B(5.2, 3); T(q, a2, b2, e2, f2, 1.4, 1, p.sash, { k = -0.1 }); T(q, a2, b2, e1, f1, 1.4, 1.1, p.sash); T(q, a2 - 0.4, b2, a2 + 0.6, b2 - 0.8, 2.5, 2.4, p.sash, { k = 0.06 }); light(im, q, lt); q = part()
    end
    local s1x, s1y = B(-3.8, 19); local s2x, s2y = B(5.2, 18.2) -- scarf round the neck
    T(q, s1x, s1y, s2x, s2y, 4, 3.7, MAT.red, { fn = function(t, s) return nil, 0, sin(s * 4.2 + t * 2.2) * 0.8 * k end })
    light(im, q, lt)
  end
  do -- head: a deep hood, one round goggle, a filter. Nobody knows the face.
    local a0 = -(p.nod or 0)
    local cx, cy = nx + (p.head and p.head[1] or 0), ny + (p.head and p.head[2] or 0) + 7.5
    local ca, sa = cos(rad(a0)), sin(rad(a0))
    local function Q(a, b) b = b - 7.5; return cx + a * ca - b * sa, cy + a * sa + b * ca end -- from the neck: to the front, up
    local function PQ(list) local o = {}; for i, v in ipairs(list) do local a, b = Q(v[1], v[2]); o[i] = { X(a), Y(b), v[3] } end; return o end
    local q = part()
    blob(q, curve(PQ{ { 3, 12 }, { 7.6, 10.6 }, { 8.4, 5.5 }, { 7.6, 1 }, { 3.5, -0.4 }, { 0, 1.5 }, { 0, 9 } }), MAT.dark, { r = 5 * k, h = 2 * k, k = -0.5 })
    light(im, q, lt); q = part()
    do -- filter and goggle stand out of the dark
      local fx, fy = Q(6.2, 2.6); local gx, gy = Q(8, 2.2)
      T(q, fx, fy, gx, gy, 2, 1.8, MAT.steel, { k = -0.05, fn = function(t, s) if t > 0.85 and abs(s) < 0.5 then return MAT.dark, -0.1 end end })
      light(im, q, lt); q = part()
      local ax, ay = Q(5.4, 7.6)
      local gr, gl = 3.35 * k, 2.35 * k
      local cxx, cyy = X(ax), Y(ay)
      for y = floor(cyy - gr - 1), ceil(cyy + gr + 1) do for x = floor(cxx - gr - 1), ceil(cxx + gr + 1) do
        local dx, dy = x + 0.5 - cxx, y + 0.5 - cyy; local d = sqrt(dx * dx + dy * dy)
        if d < gr then
          if d > gl then put(q, x, y, 3 - abs(d - (gr + gl) / 2) * 1.2, MAT.steel, 0.05)
          else put(q, x, y, 2, { c = { p.eye and p.eye[1] or TE[4] }, w = { p.eye and p.eye[1] or TE[4] } }, 0) end
        end
      end end
      light(im, q, lt)
      for y = floor(cyy - gl), ceil(cyy + gl) do for x = floor(cxx - gl), ceil(cxx + gl) do -- the glass: dark below, a bright spot above
        local dx, dy = (x + 0.5 - cxx) / gl, (y + 0.5 - cyy) / gl; local d = sqrt(dx * dx + dy * dy)
        if d < 1 then
          local gx1 = dx * f
          local v = -dy * 0.7 + gx1 * 0.35
          local c = v > 0.35 and TE[5] or v > -0.25 and TE[4] or TE[3]
          if (gx1 - 0.22) ^ 2 + (dy + 0.34) ^ 2 < 0.13 + 0.05 / k then c = TE[6] end
          if p.glint and (gx1 + 0.3) ^ 2 + (dy - 0.4) ^ 2 < 0.09 then c = p.glint end
          px(im, x, y, c)
        end
      end end
    end
    q = part()
    blob(q, curve(PQ{ { 0.8, 15.7 }, { 5, 14.9 }, { 7.6, 12.4 }, { 8, 10.6, true }, { 4.6, 11.4 }, { 2.3, 9.8 }, { 1.6, 6.8 }, { 2.4, 3.6 }, { 4.2, 1.2 }, { 4, -0.6, true }, { -2, -1 }, { -5.4, 1 }, { -7.6, 4.8 }, { -7.9, 8.8 }, { -6.4, 12.6 }, { -3.2, 15.2 } }, false, 5), MAT.coat, { r = 6.5 * k, h = 6 * k, fn = function(x, y, d)
      local gx, gy = (x + 0.5 - X(cx)) * f / k, (Y(cy) - y - 0.5) / k
      local a, b = gx * ca + gy * sa, -gx * sa + gy * ca + 7.5
      local brim = segdist(a, b, 8, 11, 2, 9.4); brim = min(brim, (segdist(a, b, 2, 9.4, 1.8, 5)), (segdist(a, b, 1.8, 5, 4.2, 1)))
      if brim < 1.5 then return nil, brim < 0.6 and 0.1 or 0, (1.5 - brim) * 0.9 * k end -- rolled edge
      if brim < 2.3 then return nil, -0.12, 0 end
      local fold = sin(sqrt((a + 1) ^ 2 + (b - 1) ^ 2) * 0.95 - a * 0.25) * clamp((11 - b) * 0.11, 0, 0.8) -- folds run round the neck
      return nil, 0, fold * 0.8 * k
    end })
    light(im, q, lt)
  end
  if p.hold then p.hold(X, Y, k, f) end
  if p.fh then return arm(shx - 1.5, shy, p.fh, p.fbend, 0.02, p.hand) end
end

-- Other people, in the units of the hero (60 = grown up), y up, x to the front. body() gives the tools for one of them.
local function sil(a, b, c, d, e) return { c = { INK, INK, a, a, b }, w = { a, b, c, d, e } } end -- against the light
local function body(im, ox, oy, k, f, lt)
  local o = {}
  local function X(x) return ox + f * x * k end
  local function Y(y) return oy - y * k end
  o.X, o.Y = X, Y
  function o.shape(list, m, q)
    q = q or {}
    local pts, p = {}, part()
    for i, v in ipairs(list) do pts[i] = { X(v[1]), Y(v[2]), v[3] } end
    blob(p, curve(pts, false, 5), m, { r = (q.r or 5) * k, h = (q.h or 3.6) * k, k = q.k, fn = q.fn and function(x, y, d) return q.fn((x + 0.5 - ox) * f / k, (oy - y - 0.5) / k, d / k) end })
    light(im, p, q.lt or lt)
  end
  function o.limb(pts, m, q) -- {x, y, r}, ...
    q = q or {}
    local p = part()
    for i = 1, #pts - 1 do local a, b = pts[i], pts[i + 1]; tube(p, X(a[1]), Y(a[2]), X(b[1]), Y(b[2]), a[3] * k, b[3] * k, m, { k = q.k, fn = q.fn or function(t, s) return nil, 0, sin(t * 9 + s * 2 + i) * 0.3 * k end }) end
    light(im, p, q.lt or lt)
  end
  function o.arm(sx, sy, hx, hy, bend, m, skin, q)
    q = q or {}
    local l, r = q.l or 10.5, q.r or 3.6
    local ex, ey, wx, wy = ik(sx, sy, hx, hy, l, l, bend)
    o.limb({ { sx, sy, r }, { ex, ey, r * 0.86 }, { wx, wy, r * 0.72 } }, m, q)
    local a = math.atan(wy - ey, wx - ex) + rad(q.turn or 0)
    o.limb({ { wx, wy, r * 0.62 }, { wx + cos(a) * (q.hand or 2.4), wy + sin(a) * (q.hand or 2.4), r * 0.6 } }, skin, { k = 0.08 })
    return wx, wy
  end
  -- Head seen from the side, (x, y) = neck, a = tilt, up is plus. style of the hair or hat.
  function o.head(x, y, a, skin, hair, style, q)
    q = q or {}
    local ca, sa, m = cos(rad(a)), sin(rad(a)), q.size or 1
    local function Q(list) local r = {}; for i, v in ipairs(list) do r[i] = { x + (v[1] * ca - v[2] * sa) * m, y + (v[1] * sa + v[2] * ca) * m, v[3] } end; return r end
    local function dot(u, v, r, mt) local c = Q{ { u, v } }[1]; o.limb({ { c[1], c[2], r * m }, { c[1], c[2] + 0.01, r * m } }, mt, { fn = q.none }) end
    if style == "bun" then dot(-6, 10.2, 2.9, hair) end
    if style == "bunches" then dot(-5.6, 9.6, 2.6, hair) end
    o.shape(Q{ { -3.4, 0.6, true }, { -4.8, 4.8 }, { -4.2, 8.8 }, { -1.2, 11 }, { 2.4, 10.8 }, { 4.6, 8.6 }, { 4.7, 6.7, true }, { 6.3, 4.9, true }, { 4.9, 4.2, true }, { 5.3, 3.1 }, { 4.7, 2.2 }, { 4.4, 0.8 }, { 2.2, -0.2 }, { 1, 0.2 }, { 1.4, -2.4, true }, { -3, -2.4, true } }, skin, { r = 3.4, h = 2.6 })
    local e = Q{ { 3, 6 } }[1]
    if q.eye ~= false then px(im, round(X(e[1])), round(Y(e[2])), INK); px(im, round(X(e[1])) + f, round(Y(e[2])), INK) end
    local H1 = {
      bun = { { 3.6, 11.2 }, { 5, 9.4, true }, { 2.2, 9 }, { 0.8, 6.6 }, { 0, 3.8 }, { -2.4, 1.6 }, { -5.2, 3 }, { -6.1, 7 }, { -4.6, 11 }, { -0.5, 12.8 } },
      long = { { 3.6, 11.2 }, { 5, 9.2, true }, { 2, 8.6 }, { 0.8, 5.6 }, { 1, 1.6 }, { 0.4, -4 }, { -1.6, -10, true }, { -6.6, -9, true }, { -7.4, 0 }, { -6.4, 7 }, { -4.4, 11.2 }, { -0.5, 12.8 } },
      cap = { { 5.3, 8, true }, { 4.6, 12 }, { 0.8, 14.6 }, { -3.8, 13.4 }, { -6.2, 9.4 }, { -5.8, 5.6, true } },
      short = { { 3.8, 11.4 }, { 5, 9.6, true }, { 1.6, 9 }, { 0.4, 6.4 }, { -1.6, 5 }, { -3, 1.4 }, { -5, 2.6 }, { -5.9, 7 }, { -4.4, 11 }, { -0.4, 12.9 } },
      bunches = { { 3.8, 11.2 }, { 5, 9, true }, { 1.8, 8.6 }, { 0.4, 6 }, { -2, 3.2 }, { -5, 3.4 }, { -5.9, 7 }, { -4.4, 11 }, { -0.4, 12.7 } },
    }
    if H1[style] then o.shape(Q(H1[style]), hair, { r = 3.6, h = 3, fn = function(u, v) return nil, 0, sin(u * 1.5 - v * 0.8) * 0.35 * k end }) end
    if style == "cap" then local c = Q{ { 5.4, 8.6 }, { -5.8, 6.6 }, { -0.8, 15.2 } }; o.limb({ { c[1][1], c[1][2], 1.5 }, { c[2][1], c[2][2], 1.6 } }, hair, { k = 0.08 }); o.limb({ { c[3][1], c[3][2], 1.7 }, { c[3][1], c[3][2] + 0.01, 1.7 } }, hair, { k = 0.12 }) end
    if style == "bunches" then dot(-1.4, 5.4, 2.4, hair); local c = Q{ { -1.4, 7 } }[1]; px(im, round(X(c[1])), round(Y(c[2])), RE[4]); px(im, round(X(c[1])) + 1, round(Y(c[2])), RE[4]) end
  end
  return o
end

-- The toy rabbit from the first picture, held by one ear. (x, y) = the hand, f = where it looks.
local RABBIT = {
  "...11.......", "...121......", "..1221......", "..1221......", "..1221..11..", "..122211221.", ".1222222221.", ".12222221.1.", ".12e22221...", ".122222 1...", "..1222211...", "...12221....",
  "..1333331...", ".121333121..", ".121333121..", ".1.13331.1..", "..1333331...", "..133.331...", "..122.221...", "..122.221...", "..122.221...", "..11...11..." }
local function rabbit(im, x, y, f, c1, c2, c3)
  for j, r in ipairs(RABBIT) do for i = 1, #r do
    local c = r:sub(i, i)
    if c ~= "." and c ~= " " then px(im, x + f * (5 - i) * -1, y + j - 1, c == "1" and c1 or c == "2" and c2 or c == "3" and c3 or INK) end
  end end
end

-- THE PUMP: a stout cast-iron body, a brass dome with a gauge, a flywheel as big as itself. (ox, oy) = middle of its foot, k = 1 is 50 x 44 px. turn = angle of the wheel.
local function pump(im, ox, oy, k, lt, turn, o)
  o = o or {}
  local function X(x) return ox + x * k end
  local function Y(y) return oy - y * k end
  local function P(list) local q = {}; for i, v in ipairs(list) do q[i] = { X(v[1]), Y(v[2]), v[3] } end; return q end
  local iron = o.iron or MAT.iron
  local q = part() -- outlet to the left, inlet low on the right
  tube(q, X(-9), Y(15), X(-22), Y(15), 4.4 * k, 4.2 * k, iron, { k = -0.08 })
  light(im, q, lt); q = part()
  slab(q, X(-22.6), Y(15), 0, 4 * k, 14 * k, iron, { b = 1.4 * k, z = 3 })
  light(im, q, lt); q = part()
  -- foot with lugs and bolts
  blob(q, P{ { -21, 0, true }, { -21, 3 }, { -17.4, 5 }, { 16, 5 }, { 20, 3 }, { 20, 0, true } }, iron, { r = 2.4 * k, h = 2 * k, k = -0.12 })
  light(im, q, lt); q = part()
  for _, x in ipairs{ -18, 16.4 } do box(q, round(X(x)) - 1, round(Y(6.4)), max(3, round(3 * k)), max(2, round(2.6 * k)), MAT.brass, { k = 0.05 }) end
  light(im, q, lt); q = part()
  -- body: a stout pear with ribs
  blob(q, curve(P{ { -16.4, 4.6, true }, { -17.6, 11 }, { -16, 18 }, { -12, 23.6 }, { -6.6, 25.6 }, { -1, 23.8 }, { 3.6, 18 }, { 5, 11 }, { 4.4, 4.6, true } }), iron, { r = 10 * k, h = 9.5 * k, fn = function(x, y, d)
    local b = (oy - y - 0.5) / k
    if abs(b - 9.2) < 0.9 then return nil, 0.04, 0.9 * k end -- a cast rib
    if abs(b - 7.6) < 0.7 then return nil, -0.16, 0 end
  end })
  light(im, q, lt); q = part()
  slab(q, X(-6.5), Y(25.8), 0, 15 * k, 3 * k, iron, { b = 1.2 * k, z = 4 * k }) -- collar
  light(im, q, lt); q = part()
  -- brass dome
  blob(q, curve(P{ { -12, 27, true }, { -12.4, 32 }, { -10.4, 36.4 }, { -6.5, 38.2 }, { -2.6, 36.4 }, { -0.6, 32 }, { -1, 27, true } }), MAT.brass, { r = 6 * k, h = 6 * k })
  light(im, q, lt); q = part()
  tube(q, X(-6.5), Y(38), X(-6.5), Y(40.4), 1.3 * k, 1.3 * k, MAT.brass)
  light(im, q, lt); q = part()
  do -- gauge
    local cx, cy, r = X(-6.5), Y(43), 3.7 * k
    for y = floor(cy - r - 1), ceil(cy + r + 1) do for x = floor(cx - r - 1), ceil(cx + r + 1) do
      local dx, dy = x + 0.5 - cx, y + 0.5 - cy; local d = sqrt(dx * dx + dy * dy)
      if d < r then put(q, x, y, d > r - 1.2 * max(1, k * 0.8) and 2 or 1, d > r - 1.2 * max(1, k * 0.8) and MAT.brass or { c = { SE[5] }, w = { SE[6] } }, 0.1) end
    end end
    light(im, q, lt)
    local a = o.needle or 220
    line(im, round(cx - 0.5), round(cy - 0.5), round(cx - 0.5 + cos(rad(a)) * r * 0.5), round(cy - 0.5 - sin(rad(a)) * r * 0.5), RE[3])
  end
  q = part() -- bearing for the wheel
  tube(q, X(5), Y(5), X(8), Y(17), 3.4 * k, 2.8 * k, iron, { k = -0.2 })
  light(im, q, lt); q = part()
  do -- flywheel: bright rim, curved spokes
    local cx, cy, r = X(8.4), Y(17), 14.4 * k
    local rim, hub = 3.1 * k, 3.4 * k
    for y = floor(cy - r - 1), ceil(cy + r + 1) do for x = floor(cx - r - 1), ceil(cx + r + 1) do
      local dx, dy = x + 0.5 - cx, y + 0.5 - cy; local d = sqrt(dx * dx + dy * dy)
      if d < r then
        local a = math.atan(dy, dx) - rad(turn or 0)
        if d > r - rim then put(q, x, y, 5 * k + sqrt(max(0, 1 - ((d - (r - rim / 2)) / (rim / 2)) ^ 2)) * rim * 0.6, iron, 0.1)
        elseif d < hub then put(q, x, y, 5 * k + sqrt(max(0, 1 - (d / hub) ^ 2)) * hub * 0.7, MAT.brass, 0.05)
        else
          local s = (a / (2 * pi) * 5 + d / r * 0.32) % 1; s = min(s, 1 - s) * 2 * pi / 5 * d
          local w = lerp(1.7, 1.15, d / r) * k
          if s < w then put(q, x, y, 4 * k + sqrt(1 - (s / w) ^ 2) * w * 0.8, o.spoke or MAT.red, 0.04) end
        end
      end
    end end
    light(im, q, lt); q = part()
    local hx, hy = cx + cos(rad(turn or 0) + 0.6) * (r - rim / 2), cy + sin(rad(turn or 0) + 0.6) * (r - rim / 2) -- handle
    ball(q, hx, hy, 2 * k, MAT.wood, { k = 0.1 })
    light(im, q, lt)
  end
end


-- THE BLADE of the hero, put away: (x, y) = its tip in the ground, ang = where the handle points, y up.
local function bigblade(im, x, y, ang, k, lt, mt)
  local mt = mt or MAT
  local ca, sa = cos(rad(ang)), sin(rad(ang))
  local q = part()
  for yy = floor(y - 58 * k), ceil(y + 4) do for xx = floor(x - 40 * k), ceil(x + 40 * k) do
    local dx, dy = xx + 0.5 - x, y - yy - 0.5
    local u, v = (dx * ca + dy * sa) / k, (-dx * sa + dy * ca) / k -- u from the tip to the handle
    if u > 0 and u < 34 then
      local top, low = u < 7 and u * 0.42 + 0.2 or 3, -4.2 + max(0, 9 - u) * 0.42
      if (floor(u) == 13 or floor(u) == 22) then low = low + 1.4 end
      if v < top and v > low then
        local edge = v < low + 1.5
        local rust1 = u > 14 and u < 26 and v > -1 and v < 2 and noise(xx, yy, 3 * k, 5) > 0.55
        put(q, xx, yy, edge and 1.5 + (v - low) or v > top - 1 and 2 or 3, rust1 and mt.rust or mt.iron, edge and 0.2 or v > 1 and 0.08 or 0)
      end
    end
  end end
  light(im, q, lt); q = part()
  local hx, hy = x + ca * 33 * k, y - sa * 33 * k
  tube(q, hx, hy, x + ca * 52 * k, y - sa * 52 * k, 1.7 * k, 1.7 * k, mt.leather, { fn = function(t) if (t * 9) % 1 < 0.2 and t > 0.3 then return mt.dark, 0, 0.3 end end })
  light(im, q, lt); q = part()
  slab(q, hx, hy, ang, 3 * k, 8.4 * k, mt.dark, { b = 1, k = 0.1 })
  light(im, q, lt)
end
-- Shared scenery --------------------------------------------------------------------------------------------------------
-- Another drawing of the game, one layer or all of it, as an image.
local function borrow(name, layerName)
  local s = app.open(ROOT .. "/art/" .. name .. ".aseprite")
  local im = new(s.width, s.height)
  for _, l in ipairs(s.layers) do
    if not layerName or l.name == layerName then local c = l:cel(1); if c then im:drawImage(c.image, c.position) end end
  end
  s:close()
  return im
end
local function remap(im, map) for y = 0, im.height - 1 do for x = 0, im.width - 1 do local c = map[im:getPixel(x, y)]; if c then im:drawPixel(x, y, c) end end end end
local function mirrored(im) local o = im:clone(); o:flip(FlipType.HORIZONTAL); return o end
-- Evening or morning sky around a light at (vx, hz): colours from the light outwards, with dithered seams.
local function glowsky(im, vx, hz, cuts, cols, o)
  o = o or {}
  for y = 0, (o.bottom or H) - 1 do for x = 0, W - 1 do
    local dx, dy = (x - vx) / (o.wide or 2.2), (hz - y)
    if dy < 0 then dy = dy * 0.6 end
    local n = noise(x, y * 3.4, 90, o.salt or 1) * 0.55 + noise(x, y * 3.4, 34, (o.salt or 1) + 1) * 0.3 + noise(x, y * 3.4, 13, (o.salt or 1) + 2) * 0.15
    local d = sqrt(dx * dx + dy * dy) + (n - 0.5) * (o.rough or 44)
    local i = 1
    while i < #cols and d > cuts[i] do i = i + 1 end
    if i < #cols and cuts[i] - d < (o.seam or 5) * bayer(x, y) then i = i + 1 end
    px(im, x, y, cols[i])
  end end
end
-- A long flat cloud. top and low: colours for the lit upper rim and the belly, inside: body. near(x) 0 to 1 says how much light reaches it.
local function cloud(im, cx, cy, hw, th, salt, o)
  for x = floor(cx - hw), ceil(cx + hw) do
    local q = (x - cx) / hw
    local env = max(0, 1 - q * q) ^ 0.75
    local up = th * env * (0.3 + noise(x, salt, hw * 0.2, salt) * 0.6 + noise(x, salt, 8, salt + 1) * 0.34)
    local dn = th * 0.36 * env * (noise(x, salt, hw * 0.28, salt + 2) * 0.9 + noise(x, salt, 6, salt + 3) * 0.5)
    if up > 0.7 then
      local y0, y1 = round(cy - up), round(cy + dn)
      for y = y0, y1 do
        local near = clamp(1 - sqrt(((x - o.vx) / (o.wide or 2)) ^ 2 + (o.hz - y) ^ 2) / (o.reach or 190), 0, 1)
        local deep = near * (1.6 + th * 0.4) + noise(x, y * 3, 12, salt + 4) * 1.8 - 0.9
        local c = o.body
        if y - y0 < up * 0.34 and noise(x, y * 2.4, 16, salt + 5) > 0.42 then c = o.back end
        if y1 - y < deep * 0.35 then c = pick(o.lit, 1 + floor((1 - near) * #o.lit)) elseif y1 - y < deep * 0.75 then c = pick(o.lit, 2 + floor((1 - near) * #o.lit)) elseif y1 - y < deep * 1.1 and o.warm then c = o.warm end
        px(im, x, y, c)
      end
    end
  end
end
local function strand(im, x, y, len, ramp, b)
  local o = rnd() * 6
  for s = 0, len do
    local xx = x + floor(sin((s + o) / 5) * 1.2)
    px(im, xx, y + s, pick(ramp, b + (s > len * 0.6 and 1 or 0)))
    if s % 3 == 1 then px(im, xx + (s % 2 == 0 and 1 or -1), y + s, pick(ramp, b + 1)) end
  end
end
local function grass(im, x, y, h, ramp, b, n)
  n = n or 7
  for g = 0, n do
    local gx, gh = x - n * 1.2 + g * 2.4 + rnd() * 1.5, h * (0.45 + rnd() * 0.55)
    local lean = (rnd() - 0.5) * 0.09
    for s = 0, gh do px(im, round(gx + s * s * lean * 0.6), y - s, pick(ramp, b + floor(s / gh * 2.4))) end
  end
end
local function mossy(im, x0, x1, y, salt, level, ramp, b, slope) -- cushions along an edge
  for x = x0, x1 do
    local k = n2(x, salt * 7, 15, salt)
    if k > level then
      local d = floor((k - level) * 26)
      local yy = y + floor((x - x0) * (slope or 0))
      for j = -min(2, d // 2), d do px(im, x, yy + j, pick(ramp, b + (j < 0 and 2 or j < d * 0.5 and 1 or 0))) end
    end
  end
end

-- One bent stalk, two pixels thick at the foot. head: "seed" or "ear".
local function reed(im, x, y, h, lean, c, tip, head)
  local xx
  for s = 0, h do
    local t = s / h
    xx = x + lean * t * t * h * 0.5
    px(im, round(xx), y - s, t > 0.72 and tip or c); if t < 0.55 then px(im, round(xx) + 1, y - s, c) end
  end
  if head == "seed" then for s = 0, 5 do px(im, round(xx + lean * s * 0.6), y - h - s, tip); if s > 0 and s < 5 then px(im, round(xx + lean * s * 0.6) + (s % 2 == 0 and 1 or -1), y - h - s, c) end end
  elseif head == "ear" then for s = 0, 7 do rect(im, round(xx + lean * s * 0.4), y - h - s, 2, 1, s == 7 and tip or c) end end
end
-- Dark ground close to us, high at the sides and gone in the middle.
local function nearground(im, y0, c, top, salt, gap)
  for x = 0, W - 1 do
    local e = max(0, abs(x - 470) - (gap or 150)) / (320 - (gap or 150))
    local y1 = H - floor((H - y0) * min(1, e * 1.25) + (n2(x, 3, 30, salt) - 0.5) * 16 * min(1, e * 4))
    if e > 0 then for y = max(0, y1), H - 1 do px(im, x, y, y == y1 and top or c) end end
  end
end
-- A house block seen from above: roof, front and one side. (x, y) = lower left corner of the front.
-- o: w, h, d (depth of the roof), s (width of the side, minus = on the left), c {window, shade, front, roof, lit}, cw ch (window grid), ww wh (window), ruin, salt.
-- log collects every window: {x, y, w, h}.
local function house(im, x, y, o, log)
  local w, h, d, s, c = o.w, o.h, o.d, o.s, o.c
  local as, dir = abs(s), s >= 0 and 1 or -1
  local cw, ch, ww, wh, salt = o.cw or 5, o.ch or 7, o.ww or 2, o.wh or 3, o.salt or 1
  local function cut(i) return o.ruin and floor((noise(i, salt, 5, salt) * 0.6 + max(0, (o.ruin > 0 and i / w or 1 - i / w) - 0.35) * 1.2) * abs(o.ruin) / 2) * 2 or 0 end
  if not o.ruin then
    for j = 0, d - 1 do -- roof
      local q = floor(j * as / d)
      for i = 0, w - 1 do
        local n = n2(x + i, (y - j) * 2, 9, salt)
        px(im, x + i + q * dir, y - h - j - 1, (j == 0 or j == d - 1 or i == 0 or i == w - 1) and c[5] or n > 0.62 and c[3] or o.green and n < 0.34 and o.green or c[4])
      end
    end
    for i = 0, as - 1 do -- side
      local up = floor(i * d / max(1, as))
      local xx = dir > 0 and x + w + i or x - 1 - i
      for j = 0, h do
        local cc = o.sidec or c[2]
        if j > 2 and as > 4 and i % 4 > 1 and j % ch > 1 and j % ch < 2 + wh and j < h - 2 then cc = o.sidew or c[1] end
        if j == 0 then cc = c[5] end
        px(im, xx, y - h - up + j - 1, cc)
      end
    end
  end
  for i = 0, w - 1 do -- front
    local k = cut(i)
    for j = k, h do
      local cc = c[3]
      local u, v = (i - 2) % cw, (j - 3) % ch
      local inside = i > 1 and i < w - 2 and j > 2 and j < h - 1 and (i - 2) // cw < (w - 3) // cw
      if inside and u < ww and v < wh then
        cc = noise((i - 2) // cw + salt, (j - 3) // ch, 1, salt + 2) > 0.12 and c[1] or c[2]
        if log and u == 0 and v == 0 and k < j then log[#log+1] = { x + i, y - h + j, ww, wh } end
      elseif j == 0 or j == k then cc = c[5]
      elseif v == ch - 1 and ch > 8 then cc = c[2] end
      if o.edge and i < 2 and j < h * 0.8 then cc = o.edge end
      if n2(x + i, y + j, 14, salt + 5) > 0.68 and cc == c[3] then cc = c[2] end
      px(im, x + i, y - h + j, cc)
    end
  end
end
-- Small things that live on roofs. (x, y) = foot.
local function rooftank(im, x, y, k, c) rect(im, x, y - 3 * k, 1, 3 * k, c[2]); rect(im, x + 4 * k, y - 3 * k, 1, 3 * k, c[2]); rect(im, x, y - 8 * k, 4 * k + 1, 5 * k, c[3]); rect(im, x + 3 * k, y - 8 * k, k + 1, 5 * k, c[2]); rect(im, x, y - 8 * k, 1, 5 * k, c[5]); for j = 0, 2 * k - 1 do rect(im, x + j, y - 8 * k - 1 - j, max(1, 4 * k + 1 - 2 * j), 1, j == 0 and c[4] or c[5]) end end
local function rooftree(im, x, y, r, c) rect(im, x, y - r // 2, 1, r // 2, c[1]); for j = -r, r do for i = -r, r do local n = noise(x + i, y + j, 3, 9); if i * i + j * j * 1.5 < r * r * (0.6 + n * 0.6) then px(im, x + i, y - r + j, j + i < -r * 0.5 and c[3] or j > r * 0.3 and c[1] or c[2]) end end end end
local function aerial(im, x, y, h, c) rect(im, x, y - h, 1, h, c); for i = 0, 2 do rect(im, x - 2 + i, y - h + 1 + i * 3, 5 - i * 2 + (i == 2 and 2 or 0), 1, c) end end

local PIXFONT = { H = { "1.1", "1.1", "111", "1.1", "1.1" }, O = { "111", "1.1", "1.1", "1.1", "111" }, T = { "111", ".1.", ".1.", ".1.", ".1." }, E = { "111", "1..", "11.", "1..", "111" }, L = { "1..", "1..", "1..", "1..", "111" }, M = { "1...1", "11.11", "1.1.1", "1...1", "1...1" },
  R = { "11.", "1.1", "11.", "1.1", "1.1" }, I = { "1", "1", "1", "1", "1" }, D = { "11.", "1.1", "1.1", "1.1", "11." }, A = { ".1.", "1.1", "111", "1.1", "1.1" }, N = { "1..1", "11.1", "1.11", "1..1", "1..1" }, ["4"] = { "1.1", "1.1", "111", "..1", "..1" } }
local function letters(im, str, x, y, k, c, gap)
  for ch in str:gmatch(".") do
    local g = PIXFONT[ch]
    if g then for j, r in ipairs(g) do for i = 1, #r do if r:sub(i, i) == "1" then rect(im, x + (i - 1) * k, y + (j - 1) * k, k, k, c) end end end; x = x + #g[1] * k + (gap or k) else x = x + 2 * k + (gap or k) end
  end
  return x
end
-- Landmarks of the city, for the pictures that look down on it. (x, y) = foot on the left, c as in house().
local function smokestack(im, x, y, h, c) for j = 0, h do local w = 3 + floor(j / h * 2.4); rect(im, x - w // 2, y - h + j, w, 1, j % 9 < 2 and c[2] or c[3]); px(im, x - w // 2, y - h + j, c[5]); px(im, x - w // 2 + w - 1, y - h + j, c[2]) end; rect(im, x - 2, y - h, 5, 2, c[4]) end
local function spire(im, x, y, w, h, c)
  rect(im, x, y - h * 0.5, w, h * 0.5 + 1, c[3]); rect(im, x, y - h * 0.5, 1, h * 0.5, c[5]); rect(im, x + w - 1, y - h * 0.5, 1, h * 0.5, c[2])
  for j = 0, floor(h * 0.5) do local q = w * (1 - j / (h * 0.5)) / 2; for i = -floor(q), floor(q) do px(im, x + w // 2 + i, y - floor(h * 0.5) - j, i < 0 and c[5] or c[2]) end end
  rect(im, x + w // 2 - 1, y - floor(h * 0.42), 2, 4, c[1])
end
local function dome(im, x, y, r, c) -- a hall with a dome
  rect(im, x - r - 3, y - r * 0.7, r * 2 + 7, r * 0.7 + 1, c[3]); rect(im, x - r - 3, y - floor(r * 0.7), r * 2 + 7, 1, c[5]); for i = -r - 1, r + 2, 3 do rect(im, x + i, y - floor(r * 0.7) + 2, 1, floor(r * 0.7) - 2, c[2]) end
  for j = 0, r do local q = sqrt(r * r - j * j); for i = -floor(q), floor(q) do px(im, x + i, y - floor(r * 0.7) - j, i < -q * 0.5 and c[5] or i > q * 0.35 and c[2] or c[4]) end end
  rect(im, x, y - floor(r * 1.7) - 4, 1, 5, c[3])
end
local function glasshouse(im, x, y, k, c, glass) -- ribs and panes; glass {dark, mid, light}
  local function vault(cx, r, base, tall)
    for j = 0, floor(r * tall) do
      local q = sqrt(max(0, 1 - (j / (r * tall)) ^ 2)) * r
      for i = -floor(q), floor(q) do
        local rib = (i + 60 * k) % (3 * k) == 0 or j % (4 * k) == 0
        px(im, cx + i, base - j, abs(i) >= q - 1 and c[5] or rib and c[3] or i < -q * 0.35 and glass[3] or i < q * 0.3 and glass[2] or glass[1])
      end
    end
  end
  vault(x - 17 * k, 8 * k, y - 2 * k, 1); vault(x + 17 * k, 8 * k, y - 2 * k, 1)
  vault(x, 13 * k, y - 4 * k, 1.05)
  rect(im, x - 26 * k, y - 2 * k, 52 * k + 1, 2 * k + 1, c[3]); rect(im, x - 26 * k, y - 2 * k, 52 * k + 1, 1, c[5]); rect(im, x, y - 21 * k, 1, 4 * k, c[3])
end

-- 5. THE MACHINE STOPS ---------------------------------------------------------------------------------------------------
if want("5") then
  local im = new()
  local VX, HZ, FLOOR = 318, 226, 262 -- where the sun went down; the yard
  local LX, LY = 568, 172             -- the little lamp over the pump: the one light of this picture
  L.seed(5)
  glowsky(im, VX, HZ, { 12, 34, 52, 76, 112, 156 }, { CO[6], CO[5], S[6], SE[3], DU[3], DU[2], DU[1] }, { salt = 3, wide = 3.2, rough = 38 })
  local C5 = { vx = VX, hz = HZ, reach = 210, wide = 2.4, body = DU[2], back = DU[3], lit = { CO[6], RE[4], RE[3], RE[2] }, warm = RE[2] }
  for _, b in ipairs{ { 250, 24, 230, 17, 3 }, { 660, 40, 260, 19, 5 }, { 420, 64, 170, 11, 7 }, { 850, 80, 170, 13, 9 }, { 120, 84, 190, 13, 11 }, { 610, 94, 150, 9, 13 }, { 330, 106, 130, 8, 15 }, { 760, 120, 130, 8, 17 }, { 480, 126, 90, 5, 19 }, { 230, 138, 110, 6, 21 }, { 390, 152, 80, 4, 23 } } do cloud(im, b[1], b[2], b[3], b[4], b[5], C5) end

  -- the city behind the yard: two rows of towers, their edges towards the light still warm
  local function towers(list, face, side, rimc, win, haze)
    for _, t in ipairs(list) do
      local x0, w, top, tilt = t[1], t[2], t[3], t[4] or 0
      for i = 0, w - 1 do
        local s = tilt >= 0 and i / w or 1 - i / w
        local ty = top + floor((max(0, s - 0.4) * abs(tilt) + noise(x0 + i, 0, 7, 21) * 7) / 3) * 3
        local lit = x0 + w / 2 < VX and i > w - 3 or x0 + w / 2 >= VX and i < 2
        for y = ty, 270 do
          local c = (x0 + w / 2 < VX) == (i < w * 0.3) and side or face
          if i % 6 > 1 and i % 6 < 5 and (y - top) % 9 > 2 and (y - top) % 9 < 7 and i > 2 and i < w - 3 then c = noise((x0 + i) // 6, (y - top) // 9, 1, 22) > 0.3 and win or c end
          if lit and y < 246 then c = rimc end
          if (y - 176) / 46 + (noise(x0 + i, y * 2, 20, 23) - 0.5) * 0.6 > 0.8 and haze then c = haze end
          px(im, x0 + i, y, c)
        end
      end
    end
  end
  towers({ { -10, 40, 150, 30 }, { 44, 34, 120, -30 }, { 92, 48, 168 }, { 150, 30, 140, 40 }, { 196, 40, 166 }, { 246, 26, 128, -40 }, { 352, 34, 172, 20 }, { 408, 26, 138, 46 }, { 446, 44, 164 }, { 500, 30, 118, -34 }, { 540, 60, 158 }, { 612, 34, 130, 40 }, { 660, 50, 160 }, { 722, 30, 112, -30 }, { 760, 60, 150 }, { 834, 36, 126, 40 }, { 884, 60, 158 } }, DU[3], DU[3], CO[4], DU[2], S[6])
  for i = 0, 40 do px(im, 259 + i // 24, 134 - i, DU[3]) end
  towers({ { -20, 70, 190, -40 }, { 66, 60, 206 }, { 130, 56, 184, 40 }, { 206, 54, 202, -20 }, { 274, 34, 218 }, { 398, 40, 208, 30 }, { 446, 60, 192 }, { 600, 60, 186, 40 }, { 668, 70, 196 }, { 748, 60, 180, -40 }, { 816, 70, 194 }, { 890, 60, 184, 30 } }, DU[2], DU[1], CO[3], DU[1])

  -- heaps and crane, as the hero knows them from the fight, sunk into the evening
  do
    local heap, crane = borrow("street-yard", "far heap"), borrow("street-yard", "crane")
    remap(heap, { [S[1]] = DU[1], [S[2]] = DU[1], [S[3]] = DU[2], [S[4]] = DU[2], [S[5]] = DU[3], [S[6]] = DU[3], [INK] = S[1], [RU[1]] = DU[1], [RU[2]] = RE[1], [TE[2]] = TE[1], [RE[2]] = RE[1], [CO[2]] = DU[2] })
    remap(crane, { [S[2]] = DU[1], [S[3]] = DU[1], [S[4]] = DU[2], [S[5]] = DU[2], [S[6]] = DU[3], [GL[1]] = CO[3], [INK] = S[1], [RU[1]] = S[1], [RU[2]] = DU[1], [RU[3]] = RE[1], [RU[4]] = RU[2], [RU[5]] = RU[2], [TE[2]] = DU[2], [TE[3]] = DU[2] })
    im:drawImage(crane, Point(512, -46))
    im:drawImage(mirrored(heap), Point(150 - 640, -78)); im:drawImage(mirrored(heap), Point(790, -78)); im:drawImage(heap, Point(150, -78))
  end

  -- the yard: swept earth, wet in the hollows. Warm where the light falls out of the machine.
  for y = 246, H - 1 do for x = 0, W - 1 do
    local n = noise(x, y * 3.2, 26, 31) * 0.6 + noise(x, y * 3.2, 9, 32) * 0.4
    local dx, dy = (x - LX) / 175, (y - 270) / 25
    local v = 1.26 - sqrt(dx * dx + dy * dy) + (n - 0.5) * 0.5
    local c
    if v > 0.1 and y > 250 then c = pick({ CO[1], CO[2], CO[3], CO[4], CO[5] }, 1 + step(v * 5 - 0.6, x, y, 0.4))
    else c = n > 0.62 and (y < 254 and DU[2] or S[2]) or n < 0.36 and S[1] or DU[1] end
    local w = n2(x, y * 5, 60, 41) -- puddles hold the last of the sky
    if y > 266 and w > 0.64 and v < 0.6 then
      local near = 1 - abs(x - VX) / 260
      c = w < 0.655 and S[1] or v > 0.12 and (noise(x, y * 6, 14, 43) > 0.5 and CO[4] or CO[2]) or (noise(x, y * 6, 18, 42) > 0.54 and (near > 0.5 and CO[5] or near > 0.2 and SE[3] or DU[3]) or DU[2])
    end
    px(im, x, y, c)
  end end
  local function ground(cx, y, w, c) -- where something heavy stands
    for j = -2, 2 do local hw = floor(w * sqrt(1 - (j / 3) ^ 2)); for x = cx - hw, cx + hw do if abs(x - cx) < hw - 5 or (x + j) % 2 == 0 then px(im, x, y + j, c or INK) end end end
  end

  -- everything it saved, in rows, sorted by height. Each piece has its paper tag.
  local tag = CO[6]
  for i = 0, 8 do -- street lamps
    local x, h = 6 + i * 33, 154 - i * 9
    local y0 = 246 - h
    rect(im, x, y0 + 4, 2, h - 4, SE[2]); rect(im, x, y0 + 4, 1, h - 4, DU[3]); rect(im, x + 2, y0 + 4, 1, h - 4, S[1]); rect(im, x - 1, 236, 5, 10, DU[2])
    for s = 0, 9 do px(im, x + 1 + s, y0 + 4 - round(sqrt(s) * 1.5), DU[3]) end
    rect(im, x + 8, y0 - 1, 8, 2, SE[3]); rect(im, x + 9, y0 + 1, 6, 2, DU[2]); px(im, x + 15, y0 - 1, CO[5])
  end
  local function doorway(x, base, w, h, r, kind)
    rect(im, x - 1, base - h - 1, w + 2, h + 1, INK)
    rect(im, x, base - h, w, h, r[2]); rect(im, x, base - h, w, 1, r[4]); rect(im, x + w - 1, base - h, 1, h, r[3]); rect(im, x, base - h, 1, h, r[1])
    local function panel(a, b, pw, ph, c) rect(im, x + a, base - h + b, pw, ph, r[1]); rect(im, x + a + 1, base - h + b + 1, pw - 1, ph - 1, c or r[2]); rect(im, x + a + pw - 1, base - h + b + 1, 1, ph - 1, r[3]); rect(im, x + a + 1, base - h + b + ph - 1, pw - 1, 1, r[3]) end
    if kind == 1 then panel(3, 4, 6, floor(h * 0.36)); panel(w - 9, 4, 6, floor(h * 0.36)); panel(3, floor(h * 0.52), 6, floor(h * 0.4)); panel(w - 9, floor(h * 0.52), 6, floor(h * 0.4))
    elseif kind == 2 then panel(4, 4, w - 8, floor(h * 0.46), DU[2]); line(im, x + 6, base - h + 14, x + 12, base - h + 6, DU[3]); line(im, x + 9, base - h + 16, x + w - 7, base - h + 8, DU[3]); panel(4, floor(h * 0.6), w - 8, floor(h * 0.32))
    elseif kind == 3 then for i = 3, w - 4, 4 do rect(im, x + i, base - h + 2, 1, h - 4, r[1]) end; rect(im, x + 1, base - h + 8, w - 2, 3, r[3]); rect(im, x + 1, base - 12, w - 2, 3, r[3])
    else panel(5, 5, w - 10, floor(h * 0.3), DU[2]); rect(im, x + 1, base - floor(h * 0.44), w - 2, 3, r[4]); rect(im, x + 1, base - floor(h * 0.44) + 3, w - 2, 1, r[1]) end
    rect(im, x + w - 5, base - floor(h * 0.46), 2, 3, CO[5]); px(im, x + w - 4, base - floor(h * 0.46) + 3, CO[3]); rect(im, x + w - 5, base - floor(h * 0.46) + 5, 2, 3, tag)
  end
  do
    local kinds = { { RU, 1 }, { TE, 2 }, { RE, 4 }, { CO, 1 }, { M, 3 }, { RU, 2 }, { DU, 4 }, { RE, 1 }, { TE, 3 }, { CO, 2 }, { RU, 1 } }
    for i, k in ipairs(kinds) do
      local r = k[1]
      local ramp = r == DU and { S[1], DU[2], DU[3], SE[3] } or r == CO and { CO[1], CO[2], CO[3], CO[5] } or r == TE and { TE[1], TE[1], TE[2], TE[3] } or r == M and { M[1], M[1], M[2], M[3] } or r == RE and { RE[1], RE[1], RE[2], RE[3] } or { RU[1], RU[1], RU[2], RU[3] }
      doorway(-4 + (i - 1) * 24, 254, 22, 87 - i * 3, ramp, k[2])
    end
    for x = 0, 262 do if x % 7 < 5 then px(im, x, 256, SE[2]); px(im, x, 257, S[1]) end end -- the line it drew to keep the row straight
  end
  local function tallclock(x, base, h)
    rect(im, x - 1, base - h, 17, h, INK); rect(im, x, base - h + 1, 15, h - 1, RU[1]); rect(im, x, base - h + 1, 1, h - 1, RU[3]); rect(im, x + 1, base - h + 1, 13, 1, RU[3]); rect(im, x + 5, base - h - 2, 5, 3, RU[2])
    for j = 0, 9 do for i = 0, 9 do local d = (i - 4.5) ^ 2 + (j - 4.5) ^ 2; if d < 24 then px(im, x + 3 + i, base - h + 4 + j, d > 17 and CO[4] or SE[4]) end end end
    line(im, x + 7, base - h + 8, x + 5, base - h + 6, INK); line(im, x + 7, base - h + 8, x + 10, base - h + 7, INK) -- all of them stopped at ten past ten
    rect(im, x + 4, base - h + 17, 7, h - 28, S[1]); rect(im, x + 7, base - h + 17, 1, h - 36, CO[4]); rect(im, x + 6, base - 20, 3, 3, GL[1]); rect(im, x + 1, base - 8, 13, 1, RU[2])
    rect(im, x + 12, base - h + 18, 2, 3, tag)
  end
  for i = 0, 11 do tallclock(704 + i * 21, 250, 66 + i * 2) end
  local function piano(x, base)
    rect(im, x, base - 46, 62, 46, INK); rect(im, x + 1, base - 45, 60, 4, RU[2]); rect(im, x + 1, base - 45, 60, 1, CO[4])
    rect(im, x + 2, base - 40, 58, 17, RU[1]); for _, u in ipairs{ 5, 33 } do rect(im, x + u, base - 38, 24, 12, S[1]); rect(im, x + u + 1, base - 37, 23, 11, RU[1]); rect(im, x + u + 1, base - 27, 23, 1, RU[2]); rect(im, x + u + 23, base - 37, 1, 11, RU[2]) end
    rect(im, x - 2, base - 24, 66, 7, INK); rect(im, x - 1, base - 23, 64, 1, RU[3])
    for u = 0, 61 do px(im, x + u, base - 21, u % 3 == 2 and S[4] or SE[5]); px(im, x + u, base - 20, u % 3 == 2 and S[4] or SE[4]); if (u // 3) % 7 ~= 2 and (u // 3) % 7 ~= 6 and u % 3 == 2 then rect(im, x + u, base - 22, 2, 2, INK) end end
    rect(im, x - 1, base - 19, 64, 1, RU[2])
    rect(im, x + 1, base - 16, 60, 13, RU[1]); rect(im, x + 1, base - 4, 60, 1, RU[2]); for _, u in ipairs{ 1, 57 } do rect(im, x + u, base - 17, 4, 15, RU[2]); rect(im, x + u, base - 17, 1, 15, RU[3]) end
    rect(im, x + 28, base - 5, 2, 2, GL[1]); rect(im, x + 33, base - 5, 2, 2, GL[1]); rect(im, x + 50, base - 34, 3, 4, tag)
  end
  for i = 3, 0, -1 do ground(747 + i * 58, 257 + i, 32); piano(716 + i * 58, 256 + i) end

  -- THE MACHINE, asleep on its folded legs, looking left
  local HULL = { c = { S[1], DU[1], SE[1], DU[2], SE[2], DU[3], SE[3], SE[4] }, w = { S[1], CO[1], CO[2], CO[3], CO[4], CO[5], CO[6], GL[2] } }
  local CAB = { c = { CO[1], CO[1], CO[2], CO[2], CO[3], CO[4], CO[5] }, w = { CO[1], CO[2], CO[3], CO[4], CO[5], CO[6], GL[2] } }
  local PAINT = { c = { RE[1], RE[1], RE[1], RE[2], RE[2], RE[3], RE[4] }, w = { RE[1], RE[2], RE[3], RE[3], RE[4], RE[4] } }
  local BOX = { c = { M[1], M[1], M[1], M[2], M[2], M[3], M[4] }, w = { M[1], M[2], M[3], M[4], M[5] } }
  local RUST = { c = { RU[1], RU[1], RU[1], RU[2], RU[2], RU[3], RU[4] }, w = MAT.rust.w }
  local WOOD = { c = { CO[1], CO[2], CO[3], CO[4], CO[5] }, w = MAT.wood.w }
  local SKY = { -0.45, -0.85, 0.42, 0.5 }
  local LT = { amb = 0.14, sun = SKY, lamps = { { LX, 200, 44, 210, 0.95 } }, cap = 0.5 }
  local COLD = { amb = 0.12, sun = SKY }
  local function worn(u, v, salt, level) local n = n2(u, v, 15, salt); return n > level and (n > level + 0.05 and 2 or 1) or 0 end
  local q
  ground(490, 265, 60); ground(712, 266, 44); ground(390, 264, 46)
  q = part() -- far legs
  tube(q, 640, 236, 676, 206, 12, 10, HULL, { k = -0.2 }); tube(q, 676, 206, 692, 244, 9, 8, HULL, { k = -0.22 })
  slab(q, 694, 254, 0, 58, 16, HULL, { b = 3, k = -0.22 })
  light(im, q, LT)
  for i = 1, 0, -1 do -- exhausts with rain caps
    q = part()
    tube(q, 654 - i * 15, 170, 657 - i * 15, 94 + i * 9, 6, 6, RUST, { k = 0.04, fn = function(t, s) if t > 0.9 then return nil, 0.1, 1 end; if abs(t - 0.45) < 0.03 then return nil, -0.15, -0.5 end end })
    light(im, q, COLD); q = part()
    slab(q, 658 - i * 15, 84 + i * 9, 14, 17, 4, HULL, { b = 1, k = 0.08 })
    light(im, q, COLD)
  end
  for y = 30, 80 do -- one last breath of steam
    local t = (80 - y) / 50
    local cx, w = 661 + sin(t * 5.2 + 0.6) * 5 * t + t * 9, 1.5 + t * 5
    for x = floor(cx - w), ceil(cx + w) do if abs(x - cx) < w and noise(x, y * 1.4, 6, 91) > 0.25 + t * 0.4 and (t < 0.5 or (x + y) % 2 == 0) then px(im, x, y, abs(x - cx) < w * 0.4 and t < 0.6 and SE[3] or DU[3]) end end
  end
  -- hopper with the lid down; the last finds are strapped on top
  q = part()
  slab(q, 588, 126, 0, 112, 50, BOX, { b = 2, fn = function(u, v)
    if u < v * 0.3 or u > 111 - v * 0.3 then return false end
    local w = worn(u, v, 34, 0.6)
    if u % 22 < 4 then return HULL, u % 22 == 3 and -0.12 or 0.02, 1.4 end
    if w > 0 then return RUST, 0.04, -0.6 end
    return nil, v > 36 and -0.12 or 0, 0
  end })
  light(im, q, COLD); q = part()
  slab(q, 588, 99, 0, 118, 8, HULL, { b = 2, z = 3, k = 0.05, fn = function(u, v) if worn(u, v, 35, 0.64) > 0 then return RUST, 0.05 end end })
  light(im, q, COLD)
  do -- Unit 9: NINE, stencilled
    local G = { ".111.", "1...1", "1...1", ".1111", "....1", "....1", ".111." }
    for j, r in ipairs(G) do for i = 1, 5 do if r:sub(i, i) == "1" then for b = 0, 2 do for a = 0, 2 do
      local x, y = 578 + i * 3 + a, 109 + j * 3 + b
      if noise(x, y, 4, 77) > 0.16 then px(im, x, y, noise(x, y, 7, 78) > 0.6 and CO[4] or CO[5]) end
    end end end end end
    local function bar(x0, y0, x1, y1, r, m) q = part(); tube(q, x0, y0, x1, y1, r, r, m); light(im, q, COLD) end
    q = part(); tube(q, 598, 90, 636, 90, 5, 5, PAINT, { fn = function(t, s) return nil, 0, sin(s * 6) * 0.4 end }); light(im, q, COLD) -- a rolled carpet
    q = part(); ball(q, 637, 90, 4.6, PAINT); light(im, q, COLD); for i = 0, 2 do px(im, 636 + i % 2, 89 + i, RE[1]) end
    for _, x in ipairs{ 610, 626 } do rect(im, x, 85, 2, 11, CO[4]) end
    bar(561, 95, 560, 60, 1.7, WOOD); bar(578, 95, 578, 78, 1.7, WOOD); bar(561, 89, 578, 89, 1.2, WOOD) -- a kitchen chair
    q = part(); box(q, 559, 76, 22, 4, WOOD, { k = 0.1 }); light(im, q, COLD)
    local CAGE = { "......1......", ".....1.1.....", "......1......", "....11111....", "..11..1..11..", ".1.1..1..1.1.", ".1.1..1..1.1.", "1..1..1..1..1", "1..1..1..1..1", "1111111111111", "1..1..1..1..1", "1..1..1....11", "1..1.111...1.", "1..1..1...1..", "1..1..1..11..", "1111111111111", "2222222222222", ".22222222222." }
    L.stamp(im, CAGE, { ["1"] = SE[3], ["2"] = SE[2] }, 535, 77) -- a birdcage, empty, its door open
  end
  -- hull: a Line 4 carriage. Its side stands open from x 500 to 636.
  local HX, HY, OX0, OX1, OY0 = 438, 150, 500, 636, 158
  q = part() -- chassis and chest, in the dark under it
  box(q, 446, 226, 214, 24, RUST, { b = 2, k = -0.1 }); box(q, 404, 206, 70, 40, HULL, { b = 3, k = -0.16, fn = function(u, v) if u < (v - 14) * 0.6 then return false end if u % 18 == 6 then return nil, -0.12, -1 end end })
  light(im, q, LT)
  do -- inside: a small stage for one thing. Curtain from the hotel, shelves left and right.
    for y = OY0, 243 do for x = OX0, OX1 do
      local d = sqrt((x - LX) ^ 2 + ((y - LY) * 0.85) ^ 2)
      local f = sin((x - LX) * 0.62 + sin((x - LX) * 0.17) * 1.4 + (y - LY) * 0.012 * (x - LX) * 0.2)
      local v = 1.06 - d / 86 + f * 0.19
      px(im, x, y, pick({ RE[1], RE[1], RE[2], RE[3], RE[4], RE[4] }, 1 + step(v * 4.6, x, y, 0.25)))
    end end
    local CLOCK = { ".g...g.", "gg.k.gg", ".kwwwk.", "kwwKwwk", "kwwKKwk", "kwwwwwk", ".kwwwk.", ".k...k." }
    local LAMP = { "..sss..", "..sSs..", ".ssSSs.", ".ssSSs.", "sssSSSs", "...b...", "...b...", "...b...", "..bbb..", ".bbbbb." }
    local BELL = { "..kkk..", ".kwwwk.", "kwwKwwk", "kwwKKwk", "kwwwwwk", "kkkkkkk", "kbbbbbk", "kbbgbbk", "kkkkkkk" }
    local POT = { "...k...", "..kkk..", ".kSSkkk", "kSssk.k", "kssskk.", ".kkkk.." }
    local function shelf(x0, side)
      rect(im, x0, OY0, 29, 86, RU[1])
      for r = 0, 4 do
        local y = OY0 + 14 + r * 17
        for x = x0, x0 + 28 do
          local l = 1.2 - abs(x - LX) / 80 - abs(y - LY) / 150
          rect(im, x, y - 13, 1, 13, l > 0.62 and RU[2] or RU[1])
          rect(im, x, y, 1, 2, pick({ RU[2], RU[3], RU[4], RU[5] }, 1 + floor(l * 3.6))); px(im, x, y + 2, INK)
        end
        for i = 0, 2 do
          local x = x0 + 2 + i * 9
          local l = 1.25 - abs(x + 3 - LX) / 80 - abs(y - LY) / 150
          local hot = l > 0.6
          local keyc = { g = hot and CO[6] or CO[4], k = hot and CO[4] or CO[3], w = hot and GL[2] or CO[6], K = INK, b = hot and CO[6] or CO[4] }
          local cols = ({ { RE[3], RE[4] }, { TE[3], TE[4] }, { CO[5], GL[2] } })[(i + r) % 3 + 1]
          keyc.s, keyc.S = cols[1], cols[2]
          local st = ({ CLOCK, LAMP, BELL, POT, CLOCK })[r + 1]
          L.stamp(im, st, keyc, x, y - #st)
        end
      end
      rect(im, side > 0 and x0 or x0 + 28, OY0, 1, 86, RU[4])
    end
    shelf(OX0, -1); shelf(OX1 - 28, 1)
    local SL = { amb = 0.1, lamps = { { LX, LY - 4, 26, 120, 1.25 } } }
    for _, sd in ipairs{ -1, 1 } do -- side curtains, tied back
      q = part()
      local cx = LX + sd * 34
      blob(q, curve{ { cx - sd * 14, OY0 - 2, true }, { cx + sd * 6, OY0 - 2, true }, { cx + sd * 7, 184 }, { cx + sd * 6, 203 }, { cx + sd * 6, 222 }, { cx + sd * 6, 244, true }, { cx - sd * 6, 244, true }, { cx - sd * 3, 222 }, { cx + sd * 0.5, 204 }, { cx - sd * 6, 186 } }, MAT.red, { r = 5, h = 3, fn = function(x, y)
        local t = abs(y - 203) / 42
        return nil, -0.04, sin((x - cx) * lerp(2.4, 1.15, min(1, t)) + (y - 203) * 0.06 * sd) * 1.2
      end })
      slab(q, cx + sd * 3.4, 203, 0, 9, 4, MAT.brass, { b = 1.6, z = 4 })
      light(im, q, SL)
    end
    for x = LX - 40, LX + 40 do -- valance with a gold fringe
      local e = abs(sin((x - LX) / 26.6 * pi)); local h = 5 + floor(e * 5)
      for j = 0, h do px(im, x, OY0 + j, j > h - 2 and (x % 2 == 0 and GL[2] or GL[1]) or j == 0 and RE[2] or (x + j * 2) % 7 < 2 and RE[2] or abs(x - LX) < 26 and RE[4] or RE[3]) end
    end
    rect(im, LX, OY0, 1, 8, INK); rect(im, LX - 2, OY0 + 8, 5, 1, TE[2]); rect(im, LX - 4, OY0 + 9, 9, 2, TE[3]); rect(im, LX - 6, OY0 + 11, 13, 2, TE[4]); rect(im, LX - 6, OY0 + 12, 13, 1, TE[2]); rect(im, LX - 4, OY0 + 13, 9, 2, SE[6]); rect(im, LX - 2, OY0 + 15, 5, 1, GL[2])
    q = part() -- a crate under velvet
    blob(q, curve{ { LX - 34, 230, true }, { LX - 30, 227 }, { LX + 30, 227 }, { LX + 34, 230, true }, { LX + 38, 246, true }, { LX - 38, 246, true } }, MAT.red, { r = 4, h = 4, fn = function(x, y) return nil, 0.02, y > 230 and sin((x - LX) * 0.62 + sin(x * 0.3)) * 1.3 or 0 end })
    light(im, q, SL)
    for x = LX - 28, LX + 29 do for j = 0, 1 do if abs(x - LX) < 26 or (x + j) % 2 == 0 then px(im, x, 229 + j, RE[1]) end end end
    pump(im, LX + 1, 229, 1.16, { amb = 0.12, sun = { 0.05, -0.8, 0.6, 0.9 }, warm = true }, 14)
    for _, s in ipairs{ { 593, 203, 4 }, { 546, 219, 2 } } do for i = -s[3], s[3] do px(im, s[1] + i, s[2], abs(i) < s[3] and SE[6] or GL[2]); px(im, s[1], s[2] + i, abs(i) < s[3] and SE[6] or GL[2]) end end -- it was polished every night
    rect(im, 542, 220, 1, 6, CO[5]); rect(im, 540, 226, 5, 7, CO[6]); rect(im, 540, 226, 5, 1, GL[2]); rect(im, 541, 228, 3, 1, CO[3]); rect(im, 541, 230, 2, 1, CO[3])
  end
  q = part()
  box(q, HX, HY, 226, 90, HULL, { b = 2, fn = function(u, v, x, y)
    if x >= OX0 and x <= OX1 and y >= OY0 then return false end
    if (v < 3 or v > 86) and (u < 3 or u > 222) then return false end
    local w = worn(u, v, 37, 0.62)
    local frame = x >= OX0 - 4 and x <= OX1 + 4 and y >= OY0 - 4
    if frame then return HULL, 0.14, 1.6 end
    if v < 3 then return HULL, 0.1, 1 end
    if v < 11 then return w > 0 and RUST or HULL, (v - 11) * -0.012, (11 - v) * -0.35 end
    if v == 11 then return HULL, -0.16, -1 end
    if u > 200 and u < 222 and v > 15 and v < 39 then -- the one window left
      if u < 203 or u > 219 or v < 18 or v > 36 then return HULL, 0.05, 1 end
      return MAT.dark, ((u + v) % 15 < 3) and 0.34 or 0.02, -2
    end
    if v >= 43 and v < 47 then return w > 1 and RUST or PAINT, w > 1 and 0 or 0.14, w > 0 and -0.5 or 0 end
    if v >= 49 and v < 66 then return w > 0 and (w > 1 and HULL or RUST) or PAINT, 0, w > 0 and -0.8 or 0 end
    if v == 48 or v == 70 then return HULL, -0.14, -1 end
    if (v == 75 or v == 76) and u % 9 < 2 then return HULL, 0.12, 1.3 end
    if v > 80 then return HULL, -0.12, 0 end
    if u == 24 or u == 212 and v > 42 then return HULL, -0.14, -1 end
    return w > 1 and RUST or HULL, 0, w > 1 and -0.6 or 0
  end })
  light(im, q, LT)

  -- the open side has come down as a ramp; the curtain runs over it like a carpet
  q = part()
  blob(q, { { OX0 - 2, 241, true }, { OX1 + 2, 241, true }, { OX1 + 16, 270, true }, { OX0 - 16, 270, true } }, HULL, { r = 2, h = 2, k = 0.02, fn = function(x, y)
    if y > 267 then return nil, -0.12, 0 end
    if (x - OX0 + floor((y - 241) * (x - LX) / -90)) % 17 == 0 then return nil, -0.14, -0.6 end
    if (y - 241) % 8 == 7 then return nil, 0.1, 0.5 end
  end })
  light(im, q, { amb = 0.16, sun = SKY, lamps = { { LX, 214, 40, 150, 1.05 } }, cap = 0.7 }); q = part()
  local carpet = curve{ { LX - 34, 236, true }, { LX + 34, 236, true }, { LX + 40, 250 }, { LX + 43, 262 }, { LX + 54, 272 }, { LX + 38, 276 }, { LX + 12, 274 }, { LX - 16, 277 }, { LX - 42, 274 }, { LX - 55, 271 }, { LX - 42, 262 }, { LX - 39, 250 } }
  blob(q, carpet, MAT.red, { r = 5, h = 3.5, fn = function(x, y)
    local t = (y - 236) / 40
    local u = (x - LX) / lerp(1, 1.42, t)
    return nil, 0, sin(u * 0.62 + sin(u * 0.19 + t * 2.4) * 1.5) * 2.1 + (t > 0.66 and sin(u * 0.34 + y * 0.9) * 1.1 or 0)
  end })
  light(im, q, { amb = 0.12, lamps = { { LX, 200, 40, 130, 1.3 } } })
  for i, p in ipairs(carpet) do if p[2] > 263 then -- gold fringe on the hem
    local n = carpet[i % #carpet + 1]
    for s = 0, 5 do local x, y = round(lerp(p[1], n[1], s / 6)), round(lerp(p[2], n[2], s / 6)); if n[2] > 263 then px(im, x, y - 1, GL[1]); px(im, x, y, x % 2 == 0 and CO[6] or CO[4]) end end
  end end

  -- the head: cab with its brow, the big lamp half closed like an eye
  q = part()
  slab(q, 424, 182, 5, 88, 66, CAB, { b = 3, fn = function(u, v)
    if u < (26 - v) * 0.8 then return false end
    local w = worn(u, v, 45, 0.6)
    if u > 56 and u < 80 and v > 9 and v < 26 then
      if u < 59 or u > 77 or v < 12 or v > 23 then return HULL, 0.08, 1 end
      return MAT.dark, (u + v) % 13 < 3 and 0.36 or 0.04, -2
    end
    if v == 31 or u == 48 and v < 31 then return nil, -0.16, -1.2 end
    if (u % 10 < 2 and (v == 5 or v == 6 or v == 60 or v == 61)) then return nil, 0.14, 1.4 end
    if w > 0 and not (u > 50 and v > 32 and v < 58 and u < 74) then return RUST, 0.04, w > 1 and -0.7 or 0 end
  end })
  light(im, q, LT)
  q = part()
  tube(q, 398, 190, 384, 192, 23, 22, HULL, { k = 0.02, fn = function(t, s) if t > 0.4 and t < 0.55 then return nil, -0.14, -0.8 end end })
  light(im, q, LT)
  do
    local cx, cy, rx, ry = 382, 192, 18.4, 21.4
    local g = part()
    for y = floor(cy - ry), ceil(cy + ry) do for x = floor(cx - rx), ceil(cx + rx) do
      local dx, dy = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry; local d = sqrt(dx * dx + dy * dy)
      if d < 1 then put(g, x, y, d > 0.8 and 4 + (0.9 - abs(d - 0.9)) * 8 or 2, HULL, d > 0.8 and 0.12 or -0.1) end
    end end
    light(im, g, LT)
    for y = floor(cy - ry), ceil(cy + ry) do for x = floor(cx - rx), ceil(cx + rx) do -- the glass and what is left of the light
      local dx, dy = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry; local d = sqrt(dx * dx + dy * dy)
      if d < 0.79 then
        local lid = -0.02 - dx * 0.16 - (1 - dx * dx) * 0.06 -- edge of the shutter
        if dy < lid then
          local k = dy > lid - 0.09 and 6 or ((y - floor(cy)) % 5 == 0 and 2 or dy < -0.55 and 5 or 4)
          px(im, x, y, HULL.c[k])
        else
          local e = sqrt((dx + 0.05) ^ 2 * 1.2 + (dy - 0.3) ^ 2 * 1.5)
          local v = 1.0 - e * 1.45 - (floor(x) % 4 == 0 and 0.12 or 0)
          px(im, x, y, dy < lid + 0.1 and INK or pick({ S[1], RU[1], RU[2], CO[4], GL[1], CO[6], GL[2] }, 1 + step(v * 6.6, x, y, 0.8)))
        end
      end
    end end
  end
  q = part() -- the brow over it
  blob(q, curve{ { 361, 170, true }, { 364, 164 }, { 378, 160 }, { 396, 157 }, { 410, 157, true }, { 410, 166, true }, { 396, 168 }, { 380, 171 }, { 366, 176, true } }, HULL, { r = 4, h = 4, k = 0.06, fn = function(x, y, d) if (x == 392 or x == 404) and d > 2 then return nil, 0.2, 1 end if n2(x, y, 9, 48) > 0.64 then return RUST, 0.06, 0 end end })
  light(im, q, LT)

  -- near legs, folded
  local function leg(hx, hy, kx, ky, ax, ay, foot)
    q = part()
    tube(q, ax + (kx - ax) * 0.1 + 7, ay - 4, kx + 6, ky + 8, 4, 4, MAT.brass, { k = -0.18 }); light(im, q, LT); q = part()
    tube(q, kx, ky, ax, ay, 11, 9.5, HULL, { k = -0.02, fn = function(t, s) if t > 0.5 and t < 0.56 then return nil, -0.14, -0.8 end end }); light(im, q, LT); q = part()
    slab(q, foot, 257, 0, 62, 17, HULL, { b = 3, k = 0.02, fn = function(u, v)
      if v < 7 and (u < 8 - v or u > 53 + v) then return false end
      if u % 20 == 10 and v > 7 then return nil, -0.16, -1 end
      if worn(u, v, foot, 0.62) > 0 then return RUST, 0, 0 end
    end }); light(im, q, LT); q = part()
    tube(q, hx, hy, kx, ky, 15.5, 12.5, HULL, { k = 0.02, fn = function(t, s)
      if t > 0.25 and t < 0.75 and abs(s) < 0.3 then return RUST, 0.06, 0.6 end
      if abs(t - 0.2) < 0.03 or abs(t - 0.8) < 0.03 then return nil, -0.14, -0.8 end
    end }); light(im, q, LT); q = part()
    ball(q, kx, ky, 11, RUST, { k = 0.06 }); light(im, q, LT); q = part()
    ball(q, kx, ky, 4.4, HULL, { k = 0.2 }); light(im, q, LT)
  end
  leg(652, 232, 686, 196, 706, 246, 712)
  leg(482, 234, 450, 210, 462, 248, 468)

  -- the plough has sunk to the ground in front, like a chin
  for i = 0, 1 do q = part(); tube(q, 444, 236 - i * 9, 372, 240 - i * 8, 4.2, 4, RUST, { k = i == 0 and 0 or -0.08, fn = function(t) if t > 0.5 and t < 0.58 then return HULL, 0.1, 1 end end }); light(im, q, LT) end
  q = part()
  blob(q, curve{ { 351, 215, true }, { 358, 222 }, { 363, 233 }, { 363, 246 }, { 357, 256 }, { 347, 264, true }, { 360, 265, true }, { 370, 256 }, { 376, 244 }, { 376, 231 }, { 371, 220 }, { 362, 212, true } }, HULL, { r = 5, h = 5, fn = function(x, y, d)
    local band = (y + (x - 360) * 0.5) % 18 < 9
    if x < 365 - abs(y - 239) * 0.42 - 0 and d < 2.4 then return nil, 0.3, 0 end -- worn bright by eleven years of scraping
    if n2(x, y, 9, 47) > 0.66 then return RUST, 0.06, -0.4 end
    if band and y < 258 then return MAT.brass, -0.06, 0 end
    if y < 258 then return MAT.dark, 0.06, 0 end
    if y > 257 then return nil, 0.24, 0 end
  end })
  light(im, q, LT)

  -- eleven years of growing on it
  L.seed(51)
  local MG = { M[1], M[1], M[2], M[3], M[4] }
  mossy(im, 530, 646, 95, 61, 0.5, MG, 2, 0); mossy(im, 440, 540, 150, 62, 0.52, MG, 2, 0); mossy(im, 392, 464, 149, 63, 0.46, MG, 2, -0.07)
  for _, t in ipairs{ { 536, 104, 30 }, { 544, 104, 18 }, { 470, 156, 26 }, { 478, 156, 40 }, { 486, 156, 20 }, { 638, 104, 34 }, { 644, 104, 22 }, { 640, 156, 30 }, { 660, 156, 36 }, { 424, 152, 12 }, { 458, 150, 24 } } do strand(im, t[1], t[2], t[3], MG, 3) end
  for _, t in ipairs{ { 424, 262, 8 }, { 512, 268, 5 }, { 676, 264, 9 }, { 744, 260, 7 }, { 270, 258, 6 }, { 170, 262, 7 }, { 212, 266, 6 } } do grass(im, t[1], t[2], t[3], { M[1], M[2], M[3], M[4] }, 1, 5) end

  -- the hero has put the blade into the ground. One hand lies on the machine.
  local DUSK = setmetatable({
    coat = { c = { CO[1], CO[1], CO[2], CO[3], CO[3], CO[4], CO[5] }, w = MAT.coat.w }, leather = { c = { RU[1], RU[1], RU[2], RU[3], RU[4] }, w = MAT.leather.w }, moss = { c = { M[1], M[1], M[2], M[2], M[3] }, w = MAT.moss.w },
    steel = { c = { S[1], SE[1], DU[2], SE[2], DU[3], SE[3], SE[4] }, w = MAT.steel.w }, iron = { c = { S[1], SE[1], SE[2], SE[3], SE[4], SE[5] }, w = MAT.steel.w }, rust = RUST }, { __index = MAT })
  ground(318, 266, 34)
  for x = 226, 300 do for j = 0, 3 do local t = (300 - x) / 74; if (j < 3 - t * 2) and ((x + j) % 2 == 0 or t < 0.4) then px(im, x, 265 + j, INK) end end end -- his shadow falls away from the light
  bigblade(im, 252, 264, 82, 1.7, { amb = 0.2, sun = SKY, lamps = { { LX - 60, 190, 60, 420, 0.7 } } }, DUSK)
  for i = -7, 7 do px(im, 252 + i, 264 + (abs(i) < 4 and -1 or 0), S[2]) end
  local HL = { amb = 0.2, sun = { -0.35, -0.8, 0.3, 0.42 }, lamps = { { LX - 40, 196, 70, 360, 0.95 }, { 380, 204, 26, 86, 0.75 } }, cap = 0.8, rim = { { 1, 0, 0.2, true }, { -1, 0, 0.12 }, { 0, -1, 0.08 } } }
  hero(im, 316, FLOOR + 3, 1.86, 1, { hip = { 0, 27 }, lean = 6, ff = { 8.5, 0, 0 }, bf = { -8, 0, 0 }, fh = { 23, 48, 26 }, fbend = -1, hand = "flat", bh = { 7, 24 }, wind = 208, wave = 0.12, skirt = -1, nod = 7, mat = DUSK, back = -0.1 }, HL)
  save("5", {{"picture", im}})
end

if want("5f") then
  -- near things it kept, almost black, with a thin warm edge towards the stage
  local im = new()
  local LX = 568
  local function dim(c1, c2, c3, c4) return { c = { INK, INK, S[1], S[1], c1 }, w = { INK, c1, c2, c3, c4 or c3 } } end
  local WOODD, IRON, CLOTH, LEATH, BRASS = dim(CO[1], RU[1], RU[2]), dim(S[1], CO[2], CO[3]), dim(RE[1], RE[1], RE[2]), dim(CO[1], RU[1], RU[2], RU[3]), dim(CO[1], CO[2], CO[4], CO[5])
  local LF = { amb = 0.1, sun = { 0, -1, 0.4, 0.3 }, lamps = { { LX, 214, 40, 640, 1.0 } }, rim = {} }
  local LL = { amb = 0.1, sun = LF.sun, lamps = LF.lamps, rim = { { 1, 0, 0.24, true } } }
  local LR = { amb = 0.1, sun = LF.sun, lamps = LF.lamps, rim = { { -1, 0, 0.24, true } } }
  local q
  nearground(im, 282, INK, S[1], 71, 120)
  local function crate(x, y, w, h, l)
    q = part(); box(q, x, y, w, h, WOODD, { b = 2, fn = function(u, v) if v % 11 == 10 then return nil, -0.3, -1 end if u < 5 or u > w - 6 then return nil, 0.06, 1 end if abs(u / w - (v % 60) / h) < 0.05 then return nil, 0.05, 1 end end }); light(im, q, l)
  end
  local function case(x, y, w, h, m, l)
    q = part(); box(q, x, y, w, h, m, { b = 3, fn = function(u, v) if abs(u - w * 0.24) < 2 or abs(u - w * 0.76) < 2 then return LEATH, 0.05, 1 end if v == h // 3 then return nil, -0.2, -1 end end }); light(im, q, l)
    q = part(); tube(q, x + w / 2 - 6, y - 2, x + w / 2 + 6, y - 2, 1.6, 1.6, LEATH); light(im, q, l)
  end
  -- left: crates, a gramophone
  crate(60, 262, 64, 44, LL); case(68, 240, 50, 22, LEATH, LL); crate(-10, 250, 62, 50, LL); crate(134, 276, 66, 40, LL)
  q = part(); box(q, 148, 262, 42, 14, WOODD, { b = 3 }); light(im, q, LL)
  q = part(); tube(q, 162, 262, 156, 252, 2.4, 2.8, BRASS); tube(q, 156, 252, 164, 242, 2.8, 4.4, BRASS); light(im, q, LL)
  q = part() -- its horn, open towards the light
  blob(q, curve{ { 160, 247, true }, { 168, 234 }, { 182, 224 }, { 197, 216, true }, { 204, 228 }, { 205, 240 }, { 200, 254, true }, { 184, 251 }, { 170, 250, true } }, BRASS, { r = 9, h = 7, fn = function(x, y) return nil, 0, sin(math.atan(y - 249, x - 160) * 14) * 1.6 end }); light(im, q, LL)
  for y = 217, 253 do local w = 5 * sqrt(max(0, 1 - ((y - 235) / 19) ^ 2)); for x = ceil(201 - w), floor(201 + w) do px(im, x, y, x > 201 + w - 1.6 and CO[5] or x < 201 - w + 1.2 and CO[3] or x > 201 and RU[1] or INK) end end
  -- right: suitcases, a globe
  crate(812, 262, 66, 50, LR); case(820, 240, 50, 22, LEATH, LR); crate(880, 252, 70, 60, LR)
  case(738, 276, 76, 32, LEATH, LR); case(750, 256, 54, 20, CLOTH, LR)
  q = part(); tube(q, 776, 255, 776, 250, 7, 2.4, BRASS); light(im, q, LR)
  q = part(); ball(q, 776, 236, 13.6, dim(TE[1], TE[1], TE[2], TE[3]), { fn = function(t, s, x, y) if n2(x + (y - 236) * 0.4, y, 9, 63) > 0.52 then return dim(CO[1], CO[2], CO[3], CO[5]), 0.05 end end }); light(im, q, LR)
  for a = 95, 275 do local t = rad(a); px(im, round(776 + cos(t) * 16.4), round(236 + sin(t) * 16.4), a > 150 and a < 230 and CO[5] or CO[2]) end
  -- weeds have come up between them
  L.seed(52)
  for _, t in ipairs{ { 212, 300, 34, 0.5, "seed" }, { 217, 300, 26, 0.9 }, { 206, 300, 22, -0.4 }, { 226, 304, 26, 0.3, "seed" }, { 232, 304, 18, 0.8 }, { 122, 280, 40, -0.3, "seed" }, { 116, 280, 30, 0.4 }, { 56, 280, 38, 0.5, "seed" }, { 48, 280, 26, -0.5 },
    { 736, 300, 36, -0.5, "seed" }, { 731, 300, 26, -0.9 }, { 742, 300, 24, 0.4 }, { 722, 300, 30, -0.3, "seed" }, { 714, 300, 18, -0.8 }, { 808, 280, 40, 0.3, "seed" }, { 880, 280, 34, -0.5, "seed" } } do reed(im, t[1], t[2], t[3], t[4], S[1], t[1] < 470 and CO[2] or CO[3], t[5]) end
  save("5f", {{"near things", im}})
end

-- 6. THE WAY HOME ----------------------------------------------------------------------------------------------------------
-- First light. The city lies below in the last of the night; only the railway and the one who walks on it are up in the morning.
if want("6") then
  local im = new()
  local VX, HZ = 292, 216
  L.seed(6)
  -- a huge pale sky in calm layers, brightest where the sun will come
  local SKYC = { GL[2], SE[6], SE[6], SE[5], SE[5], SE[4], SE[4], SE[3] }
  for y = 0, HZ + 4 do for x = 0, W - 1 do
    local n = noise(x, y * 7, 150, 1) * 0.5 + noise(x, y * 7, 62, 2) * 0.32 + noise(x, y * 7, 22, 3) * 0.18
    local dx = (x - VX) / (x < VX and 330 or 430)
    local v = (HZ - y) / 40 + dx * dx * 1.5 + (n - 0.5) * 1.9 + 0.1
    local i = 1 + clamp(step(v, x, y, 0.5), 0, 7)
    px(im, x, y, SKYC[i])
  end end
  local function flakes(y0, y1, salt, need) -- fields of small clouds, their bellies already lit
    local y = y0
    while y < y1 do
      local t = clamp(y / 150, 0, 1)
      local a0 = lerp(11, 5, t)
      local x = -20 - rnd() * 20
      while x < W + 20 do
        local a = a0 * (0.5 + rnd() * 0.9)
        local mask = noise(x, y * 2.6, 130, salt) * 0.7 + noise(x, y * 2.6, 44, salt + 1) * 0.3
        if mask > need then
          local b = max(1, a * 0.2 * (0.7 + rnd() * 0.8)) * min(1, (mask - need) * 9 + 0.4)
          local cx, cy = x + a, y + rnd() * 3 + x * 0.006
          local near = 1 - sqrt(((cx - VX) / 430) ^ 2 + ((HZ - cy) / 260) ^ 2)
          for j = -ceil(b), ceil(b) do for i = -ceil(a), ceil(a) do
            local q = (i / a) ^ 2 + (j / b) ^ 2
            if q < 1 then px(im, round(cx + i), round(cy + j), j > b * 0.1 and (near > 0.36 and GL[2] or SE[6]) or j > -b * 0.5 and (near > 0.5 and CO[6] or SE[5]) or near > 0.3 and SE[4] or SE[4]) end
          end end
        end
        x = x + a * 2 + rnd() * a * 0.8
      end
      y = y + lerp(9, 4, t)
    end
  end
  flakes(8, 112, 21, 0.56)
  -- long low bars over the horizon
  for _, b in ipairs{ { 210, 178, 170, 3, 51 }, { 520, 188, 150, 3, 53 }, { 760, 170, 130, 3, 55 }, { 330, 198, 120, 2, 57 }, { 60, 192, 110, 2, 59 } } do for x = b[1] - b[3], b[1] + b[3] do
    local q = 1 - ((x - b[1]) / b[3]) ^ 2
    local h = b[4] * q ^ 0.7 * (0.3 + n2(x, b[5], 30, b[5]))
    for j = 0, floor(h) do px(im, x, b[2] - j + floor(noise(x, b[5], 40, b[5] + 2) * 4), j == 0 and (abs(x - VX) < 240 and GL[2] or SE[6]) or abs(x - VX) < 150 and CO[6] or SE[4]) end
  end end

  -- the drowned city: rows of blocks, each darker and nearer than the last, water and mist between them
  local far = { { SE[4], SE[4], SE[4], SE[5], SE[6] }, { SE[3], SE[4], S[6], SE[4], SE[6] }, { DU[3], SE[3], SE[3], SE[4], GL[2] }, { DU[2], DU[3], DU[3], SE[3], CO[6] }, { DU[1], DU[2], DU[2], DU[3], CO[5] }, { S[1], DU[1], DU[1], DU[2], DU[3] } }
  for y = HZ, H - 1 do for x = 0, W - 1 do -- water: the sky in it, dark towards us
    local d = y - HZ
    local n = noise(x, d * 4 + 80, 46, 71) * 0.6 + noise(x, d * 7, 16, 72) * 0.4
    local v = d / 17 + abs(x - VX) / 520 + (n - 0.5) * 2.1
    px(im, x, y, pick({ SE[6], SE[6], SE[5], SE[4], SE[3], DU[3], DU[2], DU[1] }, 1 + step(v, x, y, 0.35)))
  end end
  local rows = { -- y of the foot, widths, heights, gap, colours, chance of a hole
    { 219, 6, 16, 6, 30, 3, 1, 0.12 }, { 225, 9, 22, 8, 36, 5, 2, 0.16 }, { 233, 14, 30, 9, 30, 7, 3, 0.2 }, { 243, 18, 38, 12, 34, 12, 3, 0.24 }, { 257, 24, 50, 14, 38, 18, 4, 0.26 }, { 276, 34, 66, 16, 36, 26, 5, 0.24 }, { 306, 50, 96, 16, 36, 34, 6, 0.1 } }
  local function mist(r, y0)
    for x = 0, W - 1 do
      local top = y0 - 3 - floor(n2(x, r * 9, 60, 80 + r) * (4 + r * 2)); local low = y0 + 1 + floor(n2(x, r * 11, 50, 90 + r) * (2 + r * 1.3))
      for y = top, low do
        local e = min(y - top, low - y) / 3
        if e > 1 or bayer(x, y) < e * 0.9 then px(im, x, y, ({ SE[6], SE[6], SE[5], SE[5], SE[4], SE[3] })[r]) end
      end
    end
  end
  for r, q in ipairs(rows) do
    local cc = far[q[7]]
    if r == 4 then -- what stands above everything else
      for _, t in ipairs{ { 184, 26, 92, 60 }, { 664, 34, 124, -80 }, { 738, 28, 84, 50 }, { 16, 34, 120, 40 }, { 866, 40, 134, -60 } } do house(im, t[1], 236, { w = t[2], h = t[3], d = 5, s = -5, c = { SE[3], S[6], SE[4], SE[4], SE[6] }, cw = 4, ch = 8, ww = 2, wh = 4, salt = t[1], ruin = t[4], edge = GL[2] }) end
      smokestack(im, 436, 238, 50, far[3]); smokestack(im, 446, 238, 42, far[3]); smokestack(im, 806, 238, 60, far[3]); spire(im, 356, 238, 7, 42, far[3]); spire(im, 86, 238, 8, 46, far[3]); dome(im, 560, 240, 11, far[3])
      mist(3, 236)
    end
    local x = -30 - irnd(0, 20)
    while x < W + 20 do
      local w = irnd(q[2], q[3])
      local mark = r == 5 and (x + w > 218 and x < 300) or r > 4 and x + w > 602 and x < (r == 7 and 640 or 676) -- kept free for the hotel and the glasshouse
      if rnd() > q[8] and not mark then
        local h, d = irnd(q[4], q[5]), max(2, floor(r * r * 0.4))
        local foot = q[1] + irnd(-r, r) // 2
        local ruin = r > 1 and r < 6 and rnd() > 0.76 and (rnd() > 0.5 and h * 0.8 or -h * 0.8) or nil
        house(im, x, foot, { w = w, h = h, d = d, s = -max(1, floor(w * 0.16)), c = cc, cw = ({ 3, 3, 4, 4, 5, 6, 8 })[r], ch = ({ 4, 4, 6, 6, 8, 10, 13 })[r], ww = ({ 1, 1, 2, 2, 2, 3, 4 })[r], wh = ({ 1, 2, 2, 3, 4, 5, 7 })[r], salt = floor(x) + 60 + r * 7, ruin = ruin, sidec = r > 1 and cc[5] or SE[6], sidew = cc[3], green = r > 3 and r < 7 and rnd() > 0.6 and M[r > 5 and 2 or 3] or nil })
        for i = 0, w - 1 do for j = 1, floor(h * 0.5) do if (j + floor(noise(x + i, j, 4, 24) * 3)) % 3 ~= 0 then px(im, x + i, foot + j, cc[3]) end end end -- its reflection
        if not ruin then
          local ry, kind = foot - h - d // 3, irnd(1, 9)
          if r == 3 and kind < 2 then rooftank(im, x + irnd(2, w - 8), ry, 1, cc)
          elseif r > 3 and kind < 3 then rooftank(im, x + irnd(3, max(4, w - 14)), ry, r > 5 and 2 or 1, cc)
          elseif r > 3 and kind == 3 then rooftree(im, x + irnd(4, w - 4), ry, r, { M[1], M[2], M[r > 5 and 2 or 3] })
          elseif r > 2 and kind == 4 then aerial(im, x + irnd(4, w - 4), ry, r * 2 + 3, cc[2])
          elseif r > 4 and kind < 7 then for k = 0, kind - 4 do rect(im, x + 6 + k * 4, ry - 5, 2, 6, cc[2]); px(im, x + 6 + k * 4, ry - 5, cc[5]) end
          elseif r > 4 then rect(im, x + w // 3, ry - 5, 9, 6, cc[3]); rect(im, x + w // 3 - 2, ry - 5, 2, 6, cc[5]); rect(im, x + w // 3, ry - 6, 9, 1, cc[5]) end
        end
      end
      x = x + w + irnd(0, q[6])
    end
    if r == 5 then -- the hotel with its sign, the glasshouse
      house(im, 226, 258, { w = 58, h = 52, d = 8, s = -7, c = cc, cw = 5, ch = 8, ww = 2, wh = 4, salt = 9, sidec = GL[2], sidew = CO[6] })
      for i = 0, 5 do rect(im, 230 + i * 7, 194, 1, 7, DU[2]) end; rect(im, 228, 197, 40, 1, DU[2]); letters(im, "HOTEL", 230, 187, 2, RE[2], 2)
    end
    if r < 7 then mist(min(6, r), q[1]) end
    if r == 6 then
      glasshouse(im, 640, 262, 1, { DU[2], DU[3], SE[2], SE[3], GL[2] }, { TE[3], TE[4], TE[5] })
      for i = -26, 26 do for j = 1, 11 do if (j + floor(noise(640 + i, j, 5, 31) * 3)) % 3 ~= 0 then px(im, 640 + i, 262 + j, abs(i) < 14 and j < 8 and TE[4] or j < 5 and SE[3] or DU[3]) end end end
    end
  end

  -- camp fires, one for every camp he lit on the way, each with its straight thread of smoke
  local function fire(x, y, top, salt)
    for j = 0, y - top do
      local t = j / (y - top)
      local w = 0.8 + t * 2.6 + (t > 0.72 and (t - 0.72) * 9 or 0)
      local cx = x + 1 + sin(j / 17 + salt) * t * 1.6 + (t > 0.6 and (t - 0.6) ^ 2 * 70 or 0)
      local fade = t > 0.62 and (t - 0.62) / 0.38 or 0
      for i = floor(cx - w), ceil(cx + w) do if abs(i + 0.5 - cx) <= w and bayer(i, y - j) > fade then
        px(im, i, y - j, j < 5 and CO[6] or i + 0.5 < cx - w * 0.2 and (t > 0.25 and SE[5] or CO[6]) or t < 0.5 and S[6] or SE[4]) end end
    end
    for i = -8, 9 do for j = -6, 5 do -- its light on the roof
      local d = ((i - 0.5) / 8.4) ^ 2 + (j / 5.4) ^ 2
      if d < 1 and bayer(x + i, y + j) > d * 0.95 + 0.05 then px(im, x + i, y + 1 + j, d < 0.3 and GL[2] or GL[1]) end
    end end
    rect(im, x - 2, y + 1, 6, 2, RU[2]); rect(im, x - 1, y + 2, 4, 1, RU[1])
    for j, r in ipairs{ "..1...", "..11..", ".121..", ".1221.", "112211", ".1221." } do for i = 1, 6 do local c = r:sub(i, i); if c ~= "." then px(im, x - 3 + i, y - 6 + j, c == "2" and SE[6] or GL[2]) end end end
  end
  local function sitter(x, y, d) rect(im, x, y - 4, 2, 2, DU[1]); rect(im, x - 1, y - 2, 4, 3, DU[1]); px(im, x + (d > 0 and 2 or -1), y - 2, GL[1]); px(im, x + (d > 0 and 1 or 0), y - 4, GL[1]); px(im, x + d * 3, y, DU[1]) end
  for _, b in ipairs{ { 352, 74, 3 }, { 364, 68, 3 }, { 377, 64, 3 }, { 391, 66, 3 }, { 404, 73, 3 }, { 418, 78, 2 }, { 341, 81, 2 }, { 610, 96, 2 }, { 622, 91, 2 }, { 200, 118, 2 }, { 212, 113, 2 }, { 80, 60, 3 }, { 96, 54, 3 }, { 850, 70, 3 } } do -- birds, early
    local x, y, q, up = b[1], b[2], b[3], b[1] % 3
    for i = 1, q do px(im, x - i, y - (up == 0 and i or up == 1 and min(i, 1) or -floor(i / 2)), DU[3]); px(im, x + i, y - (up == 0 and i or up == 1 and min(i, 1) or -floor(i / 2)), DU[3]) end
    px(im, x, y, DU[2]); px(im, x + 1, y, DU[2])
  end
  fire(276, 204, 40, 0.4); fire(437, 234, 58, 1.9); fire(588, 250, 34, 3.1); fire(716, 236, 66, 4.4)
  sitter(581, 251, 1); sitter(595, 251, -1); sitter(724, 237, -1); sitter(445, 235, -1)
  save("6", {{"morning", im}})
end

if want("6f") then
  local im = new()
  local DY = 160 -- top of the rail
  local PIERS = { -180, 110, 400, 690, 980 }
  local function low(x) -- lower edge of the girder: deep at the piers, slim between them
    local best = 1e9
    for _, p in ipairs(PIERS) do best = min(best, abs(x - p)) end
    return DY + 24 + floor((1 - best / 145) ^ 2 * 24)
  end
  local function sunny(x) return clamp(1.1 - abs(x - 292) / 520, 0, 1) end
  local function bar(x0, y0, x1, y1, t, c, hi)
    for i = 0, t - 1 do if abs(y1 - y0) > abs(x1 - x0) then line(im, x0 + i, y0, x1 + i, y1, i == 0 and hi or c) else line(im, x0, y0 + i, x1, y1 + i, i == 0 and hi or c) end end
  end
  L.seed(61)
  -- towers
  for _, p in ipairs(PIERS) do
    local y0 = low(p)
    local y = y0
    while y < H do
      local a, b = 17 + (y - y0) * 0.075, 17 + (y + 27 - y0) * 0.075
      bar(round(p - a + 2), y, round(p + b - 2), y + 27, 2, DU[1], DU[2]); bar(round(p + a - 2), y, round(p - b + 2), y + 27, 2, DU[1], DU[2])
      rect(im, round(p - b), y + 25, round(b * 2), 3, DU[1]); rect(im, round(p - b), y + 25, round(b * 2), 1, y < 270 and SE[3] or DU[2])
      y = y + 27
    end
    for y = y0, H - 1 do
      local a = 17 + (y - y0) * 0.075
      for s = -1, 1, 2 do
        local x = round(p + s * a) - 2
        rect(im, x, y, 5, 1, DU[1]); px(im, x + 1, y, DU[2]); px(im, x, y, y > 292 and DU[2] or sunny(p) > 0.5 and CO[6] or SE[4]); if y % 9 == 4 then px(im, x + 3, y, DU[3]) end
        if noise(x, y, 11, 91) > 0.66 then rect(im, x + 1, y, 3, 1, RU[1]) end
      end
    end
    rect(im, p - 24, y0 - 1, 48, 4, DU[1]); rect(im, p - 24, y0 - 1, 48, 1, SE[3])
  end
  -- deck: rail, sleepers, girder with an open web
  for x = 0, W - 1 do
    local lo, sun = low(x), sunny(x)
    local rail = sun > 0.62 and GL[2] or sun > 0.3 and SE[6] or SE[5]
    px(im, x, DY, noise(x, 1, 13, 92) > 0.7 and CO[6] or rail); px(im, x, DY + 1, SE[2]); px(im, x, DY + 2, DU[1])
    local t = x % 9
    for v = 3, 5 do px(im, x, DY + v, t < 6 and (v == 3 and CO[4] or v == 5 and CO[1] or CO[2]) or INK) end
    px(im, x, DY + 6, sun > 0.55 and CO[5] or SE[3]); for v = 7, 9 do px(im, x, DY + v, v == 9 and DU[1] or noise(x, v * 2, 9, 93) > 0.62 and RU[2] or DU[2]) end
    if x % 12 == 5 then px(im, x, DY + 8, SE[3]) end
    px(im, x, lo - 3, SE[3]); px(im, x, lo - 2, DU[2]); px(im, x, lo - 1, noise(x, 5, 9, 94) > 0.62 and RU[1] or DU[1]); px(im, x, lo, DU[1])
  end
  for x = -10, W, 20 do
    local a, b = low(x), low(x + 20)
    bar(x, DY + 10, x, a - 3, 2, DU[1], SE[2])
    if (x // 20) % 2 == 0 then bar(x + 1, DY + 10, x + 20, b - 3, 2, DU[1], DU[2]) else bar(x + 1, a - 4, x + 20, DY + 9, 2, DU[1], DU[2]) end
  end
  -- masts and the dead wire
  local MASTS = { -30, 170, 384, 604, 822 }
  local last
  for _, m in ipairs(MASTS) do
    rect(im, m, DY - 92, 4, 92, DU[2]); rect(im, m + 3, DY - 92, 1, 92, DU[1]); rect(im, m, DY - 92, 1, 92, sunny(m) > 0.5 and CO[6] or SE[4]); rect(im, m - 1, DY - 94, 6, 2, DU[2]); rect(im, m - 2, DY - 5, 8, 5, DU[1]); rect(im, m - 2, DY - 5, 8, 1, SE[3])
    for y = DY - 92, DY do if noise(m, y, 10, 95) > 0.6 then rect(im, m + 1, y, 2, 1, RU[2]) end end
    bar(m - 30, DY - 82, m, DY - 82, 2, DU[1], SE[3]); bar(m - 22, DY - 81, m, DY - 66, 2, DU[1], DU[2])
    for j = 0, 2 do rect(im, m - 30, DY - 80 + j * 3, 4, 2, CO[4]); rect(im, m - 29, DY - 78 + j * 3, 2, 1, DU[1]) end
    local x, y = m - 28, DY - 70
    if last then for i = last, x do local t = (i - last) / (x - last); px(im, i, round(y + sin(t * pi) * 7), DU[2]); px(im, i, round(DY - 83 + sin(t * pi) * 4), SE[2]); if (i - last) % 27 == 13 then rect(im, i, round(DY - 83 + sin(t * pi) * 4), 1, round(13 + sin(t * pi) * 3), DU[3]) end end end
    last = x
  end
  local function bird(x, y, dir) rect(im, x - 1, y - 4, 4, 3, DU[1]); rect(im, x + (dir > 0 and 2 or -1), y - 6, 2, 2, DU[1]); px(im, x + (dir > 0 and 4 or -2), y - 5, CO[4]); px(im, x + (dir > 0 and -2 or 3), y - 2, DU[1]); px(im, x + (dir > 0 and -3 or 4), y - 1, DU[1]); px(im, x + 1, y - 1, DU[1]); px(im, x, y - 4, SE[3]) end
  for i, x in ipairs{ 426, 435, 444, 466 } do local t = (x - 356) / (576 - 356); bird(x, round(DY - 83 + sin(t * pi) * 4), i == 3 and -1 or 1) end
  -- what grows up here
  for _, t in ipairs{ { 40, 9 }, { 128, 12 }, { 206, 7 }, { 262, 10 }, { 330, 6 }, { 420, 9 }, { 446, 6 }, { 590, 10 }, { 640, 13 }, { 662, 8 }, { 716, 11 }, { 772, 7 }, { 860, 12 } } do grass(im, t[1], DY + 2, t[2], { M[1], M[2], M[3], M[5], M[6] }, 2, 6) end
  for _ = 1, 30 do local x = irnd(0, W - 1); if x > 224 and x < 284 then x = x + 90 end; strand(im, x, low(x), irnd(5, 22), { M[1], M[1], M[2], M[3] }, 1) end
  do -- a birch has found some earth between the sleepers
    local bx = 664
    local function trunk(s) return bx + sin(s / 21) * 2.4 + s * 0.09 end
    for s = 0, 74 do
      local w = s < 26 and 4 or s < 54 and 3 or 2
      local x = round(trunk(s))
      for i = 0, w - 1 do px(im, x + i, DY - s, i == 0 and SE[6] or i == w - 1 and SE[4] or SE[5]) end
      px(im, x + w, DY - s, S[4])
      local m = noise(1, s, 5, 33)
      if m > 0.62 then rect(im, x + (s % 2), DY - s, w - 1, 1, DU[1]) end
    end
    for _, b in ipairs{ { 30, -17, 14 }, { 38, 15, 17 }, { 47, -13, 13 }, { 54, 12, 12 } } do local x = round(trunk(b[1])); line(im, x + 1, DY - b[1], x + b[2], DY - b[1] - b[3], DU[1]) end
    local list = {}
    for n, c in ipairs{ { -19, 47, 11 }, { 17, 57, 12 }, { -13, 64, 11 }, { 13, 70, 10 }, { 1, 80, 12 }, { -4, 54, 8 }, { 24, 46, 7 }, { -24, 36, 6 } } do
      for _ = 1, c[3] * c[3] * 0.62 do local a, d = rnd() * 2 * pi, sqrt(rnd()) * c[3]; list[#list+1] = { bx + 5 + c[1] + cos(a) * d, DY - c[2] + sin(a) * d * 0.8, cos(a) * d / c[3] * 0.8 + sin(a) * d / c[3] * 0.6 + n * 0.001 + (c[1] + 0) / 50 } end
    end
    table.sort(list, function(a, b) return a[3] > b[3] end)
    for _, l in ipairs(list) do rect(im, floor(l[1]), floor(l[2]), 3, 2, l[3] < -0.62 and M[6] or l[3] < -0.2 and M[5] or l[3] < 0.36 and M[4] or M[3]) end
    for i = 1, #list, 9 do local l = list[i]; if l[3] < 0.2 then px(im, floor(l[1]), floor(l[2]), l[3] < -0.5 and GL[2] or M[6]) end end
  end

  -- the one who walks home, the pump tied to his back in the red curtain
  local DAWN = { amb = 0.2, sun = { -0.85, -0.42, 0.42, 0.72 }, warm = true, rim = { { -1, 0, 0.16, true } } }
  hero(im, 520, DY, 1, -1, { hip = { 0, 25.6 }, lean = 19, ff = { 12, 0, 8 }, bf = { -13, 2, -34 }, fh = { 9, 36 }, bh = { 13, 27 }, wind = 161, wave = 0.34, tail = 17, skirt = -4, flare = 1.5, nod = 6, bare = true, sash = MAT.red,
    load = function(X, Y, k, f, B)
      local cx, cy = B(-17.5, 7.5)
      pump(im, round(X(cx + 0.5)), round(Y(cy - 6)), 0.74 * k, { amb = 0.24, sun = DAWN.sun, warm = true }, 24)
      local q = part()
      local function C(a, b) return { X(cx + a), Y(cy + b) } end
      -- wrapped round the lower half: the wheel and the dome look out
      blob(q, curve{ C(15, 7), C(12, 3), C(6, 0), C(0, -2.4), C(-7, -1), C(-14, 3), C(-18.4, 2), C(-18, -5), C(-13, -11), C(-4, -13), C(6, -12), C(13, -8), C(16, 0) }, MAT.red, { r = 7 * k, h = 6 * k, k = -0.04, fn = function(x, y) local u, v = (x - X(cx)) * f / k, (Y(cy) - y) / k; return nil, 0, sin(math.atan(v - 8, u - 15) * 13 + sqrt(u * u + v * v) * 0.1) * 1.2 * k end })
      light(im, q, DAWN)
      for i = 0, 26 do local t = i / 26; local x, y = round(X(cx - 17 + t * 28)), round(Y(cy - 6.6 - sin(t * pi) ^ 0.7 * 6.8 - t * 1.6)); px(im, x, y, GL[1]); px(im, x, y + 1, i % 2 == 0 and GL[2] or GL[1]); if i % 2 == 0 then px(im, x, y + 2, GL[1]) end end -- gold fringe
    end }, DAWN)
  save("6f", {{"the high line", im}})
end

-- 7. LINE 4 LEAVES ITS LAMPS ON --------------------------------------------------------------------------------------------
-- We look from the tracks at the platform. Behind it stands the carriage they live in, every window lit.
local LX7, LY7 = 470, 108 -- the big lamp over the pump
local function strings7() -- the lamps on the wires between the columns: x, y, kind
  local list, wires, n = {}, {}, 0
  for _, s in ipairs{ { -126, 172, 40, 8, 22, 42 }, { 172, 470, 40, 8, 42, 20 }, { 470, 768, 40, 8, 20, 42 }, { 768, 1066, 40, 8, 42, 22 } } do
    local function sag(t) return lerp(s[5], s[6], t) + s[3] * 4 * t * (1 - t) end
    wires[#wires+1] = { s[1], s[2], sag }
    for i = 1, s[4] - 1 do
      local t = i / s[4]
      n = n + 1
      list[#list+1] = { round(lerp(s[1], s[2], t)), round(sag(t)), ({ 1, 2, 1, 3, 1, 4, 1, 5 })[(n * 3) % 8 + 1] }
    end
  end
  return list, wires
end
local function glowmap(lamps) -- how much warm light a spot of the wall gets
  return function(x, y)
    local v = 0
    for _, l in ipairs(lamps) do
      local dx, dy = x - l[1], (y - l[2]) * (l[5] or 1)
      local d = dx * dx + dy * dy
      if d < l[3] * l[3] then v = v + l[4] * (1 - sqrt(d) / l[3]) ^ 1.5 end
    end
    return v
  end
end

local function back7()
  local im = new()
  L.seed(7)
  local lamps = { { LX7, LY7 - 16, 300, 0.5 }, { 236, 120, 150, 0.2 }, { 706, 130, 150, 0.26 } }
  for _, b in ipairs(strings7()) do lamps[#lamps+1] = { b[1], b[2] + 6, 78, 0.34 } end
  local warm = glowmap(lamps)
  local BRICK = { INK, S[1], CO[1], CO[2], CO[3], RU[3], CO[4], CO[5], CO[6] }
  local SOFF = { INK, INK, S[1], CO[1], CO[2], CO[3], CO[4], CO[5] }
  local STEEL = { INK, S[1], CO[1], CO[2], CO[3], CO[4], CO[5], CO[6] }
  local REDS = { INK, RE[1], RE[1], RE[2], RE[2], RE[3], RE[3], RE[4] }
  local CREAM = { S[1], CO[2], CO[3], CO[4], CO[5], CO[6], GL[2] }
  local function wash(x, y, ramp, add, soft) px(im, x, y, ramp[clamp(1 + step((warm(x, y) + (add or 0)) * #ramp, x, y, soft or 0.4), 1, #ramp)]) end
  local function arc(x) local c = x < 172 and -126 or x < 768 and 470 or 1066; return 3 + 62 * min(1, abs(x - c) / 298) ^ 2.8 end
  -- vault and wall
  for y = 0, 230 do for x = 0, W - 1 do
    local a = arc(x)
    if y < a - 5 then -- the ceiling comes towards us
      wash(x, y, SOFF, -0.12 + (n2(x, y, 40, 3) - 0.5) * 0.2 + ((x * 0.4 + y) % 14 < 1 and -0.1 or 0))
    elseif y < a then wash(x, y, STEEL, y > a - 1.2 and 0.2 or y > a - 4 and 0.05 or -0.14)
    elseif y < a + 3 then wash(x, y, SOFF, -0.22)
    else
      local row = y // 7
      local bx = (x + (row % 2) * 9) % 18
      local id = noise((x + (row % 2) * 9) // 18, row, 1, 7)
      local add = -0.05 + (id - 0.5) * 0.14 + (n2(x, y, 46, 9) - 0.5) * 0.26
      if y % 7 == 6 or bx == 0 then add = add - 0.13 elseif y % 7 == 0 and id > 0.5 then add = add + 0.07 end
      wash(x, y, BRICK, add)
    end
  end end
  -- pipes along the wall
  for _, p in ipairs{ { 76, 5 }, { 84, 3 } } do for x = 0, W - 1 do
    local joint = (x + p[1]) % 86
    for j = 0, p[2] - 1 + (joint < 5 and 2 or 0) do wash(x, p[1] + j - (joint < 5 and 1 or 0), STEEL, (j == 0 and 0.22 or j == p[2] - 1 and -0.22 or 0.02) + (joint == 5 and -0.2 or 0), 0.2) end
    wash(x, p[1] + p[2] + (joint < 5 and 1 or 0), SOFF, -0.3)
  end end

  -- the carriage: roof, cream round the windows, red below
  local RY, BY = 100, 230
  for x = 0, W - 1 do
    for y = RY, BY do
      local v = y - RY
      if v < 9 then wash(x, y, STEEL, (v == 0 and 0.16 or v < 3 and 0.06 or -0.1 - v * 0.01) + (x % 58 == 0 and -0.14 or 0))
      elseif v < 12 then wash(x, y, SOFF, -0.16)
      elseif v < 78 then wash(x, y, CREAM, v == 12 and 0.2 or 0.03 + (n2(x, y, 26, 21) - 0.5) * 0.12)
      elseif v < 81 then wash(x, y, SOFF, -0.1)
      else wash(x, y, REDS, (v == 81 and 0.3 or 0.13 - (v - 80) * 0.0012) + (n2(x, y, 34, 23) - 0.5) * 0.14 + ((v == 96 or v == 99) and 0.12 or 0)) end
    end
  end
  for x = 0, W - 1 do for v = 97, 98 do wash(x, RY + v, CREAM, 0.06) end end
  for x = 4, W, 11 do wash(x, RY + 84, SOFF, 0.1); wash(x, RY + 14, SOFF, 0) end -- rivets
  -- rooms behind the windows. Quiet gold, darker to the edges; something of everybody's in each
  local function room(x, y, w, h, kind, narrow)
    local cx = x + w * ({ 0.5, 0.3, 0.7, 0.5, 0.62, 0.36, 0.5 })[kind]
    for v = -2, h + 1 do for u = -2, w + 1 do
      local xx, yy = x + u, y + v
      if (u < 0 and v < 0) or (u < 0 and v >= h) or (u >= w and v < 0) or (u >= w and v >= h) then
      elseif u < 0 or v < 0 or u >= w or v >= h then px(im, xx, yy, (u == -2 or v == -2) and CO[2] or (v == h + 1 or u == w + 1) and CO[5] or CO[1])
      else
        local d = sqrt(((xx - cx) / (w * 0.75)) ^ 2 + ((yy - y - h * 0.24) / (h * 0.95)) ^ 2)
        px(im, xx, yy, pick({ GL[2], CO[6], CO[6], GL[1], CO[4], RU[3] }, 1 + step(d * 5 - 0.3, xx, yy, 0.7)))
      end
    end end
    local function sh(u, v, a, b, c) rect(im, x + u, y + v, a, b, c or CO[3]) end
    if narrow then return end
    if kind == 1 then -- a plant on the sill, checked curtain
      for u = 0, 9 do for v = 0, h - 1 do local e = 9 - v * 0.12 + sin(v * 0.5) * 0.6; if u < e then px(im, x + u, y + v, (u + v // 3) % 4 < 1 and RE[1] or v % 8 < 1 and RE[1] or u > e - 2 and RE[4] or RE[3]) end end end
      sh(w - 15, h - 7, 8, 7, RU[2]); sh(w - 16, h - 8, 10, 2, RU[3]); for i = -5, 5 do line(im, x + w - 11, y + h - 9, x + w - 11 + i * 2, y + h - 22 + abs(i) * 2, i % 2 == 0 and M[4] or M[2]) end
    elseif kind == 2 then -- books and jars
      sh(18, 12, w - 20, 2, CO[3]); sh(18, 27, w - 20, 2, CO[3]); for i = 0, 6 do local hh = irnd(6, 9); sh(20 + i * 3, 12 - hh, 2, hh, pick({ RE[2], TE[2], CO[3], M[3], DU[3] }, irnd(1, 5))) end
      for i = 0, 3 do sh(20 + i * 6, 20, 4, 7, pick({ TE[3], CO[4], M[4] }, irnd(1, 3))); sh(20 + i * 6, 19, 4, 1, CO[2]) end
      for v = 0, h - 1 do for u = 0, 7 do if u < 7 - v * 0.06 then px(im, x + u, y + v, u % 3 == 0 and TE[2] or u > 5 and TE[4] or TE[3]) end end end
    elseif kind == 3 then -- a bunk, someone sleeps in the upper one
      sh(0, 17, w, 3, CO[3]); sh(0, 11, w - 12, 6, TE[3]); sh(0, 11, w - 12, 1, TE[5]); for i = 0, 5 do sh(4 + i * 6, 12, 2, 5, TE[2]) end; sh(w - 12, 11, 11, 6, CO[6]); sh(w - 11, 9, 8, 6, CO[3]); sh(0, 33, w, 3, CO[3]); sh(0, 28, w, 5, RE[2]); sh(0, 28, w, 1, RE[3]); sh(3, 0, 2, h, CO[3])
    elseif kind == 4 then -- somebody looks out, hand on the glass
      local c = CO[1]
      for v = 0, 12 do local q = sqrt(max(0, 1 - ((v - 6) / 6.4) ^ 2)) * 5.4; sh(round(w / 2 - q), 12 + v, round(q * 2), 1, c) end
      for v = 0, h - 26 do local q = min(12, 5 + v * 1.6); sh(round(w / 2 - q), 25 + v, round(q * 2), 1, c) end; sh(w // 2 + 4, 10, 4, 5, c)
      for v = 0, 9 do sh(w // 2 + 11 + v // 3, 32 - v, 3, 1, c) end; for i = 0, 3 do sh(w // 2 + 13 + i * 2, 18 + abs(i - 1), 1, 6, c) end; sh(w // 2 + 13, 22, 7, 3, c)
    elseif kind == 5 then -- washing on a line, a pan
      line(im, x, y + 7, x + w - 1, y + 9, CO[3]); sh(6, 8, 8, 11, TE[3]); sh(4, 8, 12, 4, TE[3]); sh(20, 9, 5, 12, RE[2]); sh(28, 9, 9, 8, CO[4]); sh(27, 9, 11, 3, CO[4]); sh(10, h - 5, 18, 5, CO[2]); sh(26, h - 5, 8, 2, CO[2])
    elseif kind == 7 then -- only a curtain
      for u = 0, 7 do for v = 0, h - 1 do local e = 7 - v * 0.05 + sin(v * 0.4) * 0.6; if u < e then px(im, x + w - 1 - u, y + v, u % 3 == 0 and CO[3] or u > e - 2 and GL[1] or CO[4]) end end end
    else -- a lampshade, a cat on the sill
      sh(floor(w * 0.3), 0, 1, 7, CO[3]); for v = 0, 6 do sh(floor(w * 0.3) - 3 - v, 7 + v, 7 + v * 2, 1, v == 6 and RU[3] or RE[3]) end
      local a, b = w - 15, h
      for v = 0, 10 do local q = 2.4 + v * 0.36; sh(round(a - q), b - 11 + v, round(q * 2), 1, CO[1]) end; for v = 0, 5 do local q = sqrt(max(0, 1 - ((v - 3) / 3.3) ^ 2)) * 3.6; sh(round(a - 1 - q), b - 16 + v, round(q * 2), 1, CO[1]) end; px(im, x + a - 4, y + b - 18, CO[1]); sh(a - 4, b - 17, 2, 2, CO[1]); px(im, x + a + 2, y + b - 18, CO[1]); sh(a + 1, b - 17, 2, 2, CO[1]); for i = 0, 7 do sh(a + 3 + i, b - 2 - (i > 4 and i - 4 or 0), 2, 2, CO[1]) end
    end
  end
  local function doors(x)
    for v = 13, BY - RY do for u = -26, 25 do
      local e = abs(u + 0.5)
      wash(x + u, RY + v, e > 24 and SOFF or v < 16 and STEEL or REDS, e > 24 and -0.1 or v < 16 and -0.05 or (e < 1.2 and -0.3 or e < 2.4 and 0.24 or e > 22 and -0.06 or 0.03) + (n2(x + u, v, 20, 27) - 0.5) * 0.1)
    end end
    room(x - 19, RY + 26, 13, 42, 1, true); room(x + 6, RY + 26, 13, 42, 1, true)
    for v = 84, 92 do wash(x - 4, RY + v, CREAM, 0.1, 0); wash(x + 3, RY + v, CREAM, 0.1, 0) end
  end
  local kinds = { 5, 3, 2, 1, 7, 4, 2, 5, 6, 3, 1, 5 }
  local n = 0
  for _, b in ipairs{ -14, 44, 102, 278, 336, 394, 502, 560, 618, 794, 852, 910 } do n = n + 1; room(b, RY + 25, 44, 42, kinds[(n - 1) % #kinds + 1]) end
  doors(LX7); doors(206); doors(734)

  do -- LINE 4
    local x, y = 512, 25
    for v = 0, 27 do for u = 0, 109 do
      local e = min(u, v, 109 - u, 27 - v)
      px(im, x + u, y + v, e == 0 and INK or e == 1 and (v < 3 and TE[5] or TE[1]) or e == 3 and TE[5] or n2(x + u, y + v, 11, 31) > 0.7 and TE[2] or v < 14 and TE[3] or TE[2])
    end end
    letters(im, "LINE 4", x + 16, y + 7, 3, SE[6], 3)
    for _, u in ipairs{ 22, 86 } do rect(im, x + u, 0, 1, 25, CO[4]); rect(im, x + u - 1, 22, 3, 3, CO[3]) end
  end
  do -- the station clock goes again
    local cx, cy = 384, 40
    rect(im, cx - 1, 0, 3, 26, CO[3]); rect(im, cx - 1, 0, 1, 26, CO[5])
    for v = -17, 17 do for u = -17, 17 do
      local d = sqrt(u * u + v * v)
      if d < 17.4 then px(im, cx + u, cy + v, d > 16.2 and INK or d > 14 and (v < -4 and CO[6] or v < 6 and CO[4] or CO[3]) or d > 13 and CO[2] or (u * 0.6 + v > 9 and CO[6]) or GL[2]) end
    end end
    for a = 0, 11 do local t = rad(a * 30); px(im, round(cx + sin(t) * 11), round(cy - cos(t) * 11), CO[2]); if a % 3 == 0 then px(im, round(cx + sin(t) * 10), round(cy - cos(t) * 10), CO[2]) end end
    line(im, cx, cy, cx - 5, cy - 4, INK); line(im, cx, cy + 1, cx - 5, cy - 3, INK); line(im, cx, cy, cx + 4, cy - 9, INK); px(im, cx, cy, RE[3]); line(im, cx, cy, cx + 1, cy + 7, RE[3])
  end
  for y = BY + 1, H - 1 do for x = 0, W - 1 do px(im, x, y, n2(x, y * 2, 24, 41) > 0.62 and S[1] or INK) end end -- under the carriage, hidden by the platform
  -- green has come in long ago and may stay
  for _ = 1, 60 do local x = irnd(0, W - 1); if abs(x - 384) > 22 and (x < 508 or x > 626) then strand(im, x, floor(arc(x)), irnd(5, 24), { M[1], M[2], M[3], M[4] }, 2) end end
  return im, warm
end
if want("7") then save("7", {{"carriage", (back7())}}) end

if want("7f") then
  local im = new()
  local _, warm = back7()
  L.seed(77)
  local FY0, FY = 226, 244 -- the platform, seen a little from above
  local STONE = { INK, S[1], CO[1], CO[2], CO[3], CO[4], CO[5], CO[6], GL[2] }
  local STEEL = { INK, INK, S[1], CO[1], CO[2], CO[3], CO[4], CO[5] }
  local function pool(x, y) return 0.5 * max(0, 1 - sqrt(((x - 478) / 250) ^ 2 + ((y - 236) / 60) ^ 2)) end
  local function wash(x, y, ramp, v, soft) px(im, x, y, ramp[clamp(1 + step(v * #ramp, x, y, soft or 0.4), 1, #ramp)]) end
  local function winlight(x) -- the lit windows shine on the floor
    local v = 0
    for _, b in ipairs{ -14, 44, 102, 187, 212, 278, 336, 394, 451, 476, 502, 560, 618, 715, 740, 794, 852, 910 } do local w = (b == 187 or b == 212 or b == 451 or b == 476 or b == 715 or b == 740) and 13 or 44; local d = max(0, abs(x - b - w / 2) - w / 2 + 3); v = max(v, 1 - d / 7) end
    return max(0, v)
  end
  for x = 0, W - 1 do
    local wl = winlight(x)
    for y = FY0, FY - 1 do -- wet slabs
      local j = (y - FY0) / (FY - FY0)
      local slab = abs((x - 470) / (0.8 + j * 0.28)) % 46
      local v = 0.2 + pool(x, y) + wl * (0.24 - j * 0.1) + (n2(x, y * 5, 30, 71) - 0.5) * 0.26
      if slab < 1.2 or y == FY0 + 7 then v = v - 0.14 end
      if y == FY0 then v = 0.1 end
      if n2(x, y * 6, 40, 73) > 0.6 then v = v + (noise(x, y * 9, 7, 74) > 0.5 and 0.16 or 0.05) end -- water stands on it
      wash(x, y, STONE, v)
    end
    -- the edge: a pale line, worn
    for y = FY, FY + 4 do wash(x, y, STONE, (y == FY and 0.42 or y == FY + 4 and 0.02 or 0.2) + pool(x, FY) * 0.8 + (n2(x, 1, 9, 75) > 0.62 and -0.12 or 0) + (x % 23 == 0 and -0.2 or 0)) end
    -- its face: wet blocks, a green line where the water stood for years
    for y = FY + 5, H - 1 do
      local d = y - FY - 5
      local row = d // 13
      local bx = (x + (row % 2) * 17) % 34
      local v = 0.17 + pool(x, FY) * max(0, 0.75 - d / 60) + (noise((x + (row % 2) * 17) // 34, row, 1, 76) - 0.5) * 0.08 + (n2(x, y, 24, 78) - 0.5) * 0.16
      if d % 13 == 12 or bx == 0 then v = v - 0.12 elseif d % 13 == 0 then v = v + 0.05 end
      if d < 2 then v = v - 0.16 end
      local green = y > 252 + n2(x, 2, 26, 79) * 14
      wash(x, y, green and { INK, INK, M[1], M[1], M[2], M[3] } or STONE, green and v + 0.12 or v)
      if n2(x * 3, y * 0.4, 9, 80) > 0.72 and d > 3 then wash(x, y, STONE, v + 0.14) end -- it still drips
    end
  end
  for y = 292, H - 1 do for x = 0, W - 1 do -- the water has gone down
    local d = y - 292
    local n = noise(x, d * 6, 40, 81) * 0.6 + noise(x, d * 9, 13, 82) * 0.4
    px(im, x, y, d == 0 and TE[3] or n > 0.68 and TE[2] or n > 0.5 and TE[1] or n < 0.3 and pool(x, 236) > 0.12 and d < 34 and CO[3] or d < 3 and TE[2] or INK)
  end end
  -- a child has drawn with chalk
  for _, t in ipairs{ { 372, 262, { ".......1.......", "......111......", "......1.11.....", "......1.1.1....", "......1.1..1...", "......1.11111..", "......1........", "1.....1......1.", ".1111111111111.", "..1.........1..", "...111111111...", "...............", "11..11..11..11.", "..11..11..11..1" } }, { 400, 256, { "..1..1..1..", "...1.1.1...", "....111....", "11.1...1.11", "...1...1...", "....111....", "...1.1.1...", "..1..1..1.." } } } do
    for j, r in ipairs(t[3]) do for i = 1, #r do if r:sub(i, i) == "1" and noise(t[1] + i, t[2] + j, 1, 5) > 0.12 then px(im, t[1] + i, t[2] + j, CO[5]) end end end
  end
  -- ferns in the joints
  for _, t in ipairs{ { 196, 258, 9 }, { 250, 271, 7 }, { 338, 258, 8 }, { 448, 271, 7 }, { 604, 258, 10 }, { 668, 271, 8 }, { 730, 258, 9 }, { 60, 258, 9 }, { 850, 258, 10 } } do for a = -2, 2 do for i = 0, t[3] do local q = i / t[3]; px(im, round(t[1] + a * i * 0.55), round(t[2] - i * 0.6 + q * q * (abs(a) + 1) * 3), q > 0.75 and M[4] or a > 0 and M[2] or M[3]) end end end

  -- columns
  for _, cx in ipairs{ 172, 768 } do
    local side = cx < 470 and 1 or -1
    for y = 0, FY0 + 12 do
      local half = y < 60 and 11 + floor(((60 - y) / 60) ^ 2 * 22) or 11
      for u = -half, half do
        local lit = u * side > half - 3
        local v = (lit and 0.6 or u * side > half - 5 and 0.3 or 0.16) * (0.5 + warm(cx, y) * 1.1) + (n2(cx + u, y, 12, 91) - 0.5) * 0.14 + (abs(u) < 5 and -0.05 or 0.04) + ((abs(u) == 5) and -0.1 or 0)
        if abs(u) == half then px(im, cx + u, y, INK) elseif n2(cx + u, y, 16, 93) > 0.66 then wash(cx + u, y, { INK, RU[1], RU[1], RU[2], RU[2], RU[3], RU[4] }, v + 0.08) else wash(cx + u, y, STEEL, v) end
      end
      if y % 9 == 3 then for _, u in ipairs{ -8, 8 } do px(im, cx + u, y, u * side > 0 and CO[5] or CO[2]); px(im, cx + u, y + 1, INK) end end
    end
    local q = part(); box(q, cx - 16, FY0 + 5, 33, 9, MAT.dark, { b = 2 }); light(im, q, { amb = 0.2, lamps = { { 470, 140, 30, 420, 0.7 } } })
    for y = 150, 176 do for u = -9, 9 do local e = min(u + 9, 9 - u, y - 150, 176 - y); px(im, cx + u, y, e == 0 and INK or e == 1 and TE[4] or TE[2]) end end
    letters(im, "4", cx - 4, 156, 3, SE[6], 0)
  end
  -- lamps of all kinds on two wires. Everything it had collected is lit again
  local function halo(x, y, r, c1, c2)
    for v = -r, r do for u = -r, r do
      local d = sqrt(u * u + v * v) / r
      if d < 1 and bayer(x + u, y + v) > d * 0.8 + 0.28 and at(im, x + u, y + v) == 0 then px(im, x + u, y + v, d < 0.5 and c1 or c2) end
    end end
  end
  local bulbs, wires = strings7()
  for _, w in ipairs(wires) do
    local last
    for x = w[1], w[2] do local y = round(w[3]((x - w[1]) / (w[2] - w[1]))); for yy = min(last or y, y), max(last or y, y) do px(im, x, yy, INK) end; last = y end
  end
  local function shade(x, y, a, b, h, ramp) -- lampshade: a wide above, b wide below
    for v = 0, h - 1 do local q = lerp(a, b, v / (h - 1)); for u = -ceil(q), ceil(q) do if abs(u) <= q then px(im, x + u, y + v, abs(u) > q - 1 and ramp[1] or v == h - 1 and ramp[4] or u < -q * 0.2 and ramp[3] or ramp[2]) end end end
  end
  for i, b in ipairs(bulbs) do
    local x, y, t = b[1], b[2], b[3]
    if abs(x - 172) > 14 and abs(x - 768) > 14 and abs(x - LX7) > 14 then
      if t == 1 or t == 2 then -- bare bulb
        halo(x, y + 7, 13, CO[6], CO[5])
        rect(im, x - 1, y, 3, 3, CO[2]); px(im, x, y + 1, CO[4])
        for v = 0, 6 do local q = ({ 1, 2, 3, 3, 3, 2, 1 })[v + 1]; rect(im, x - q, y + 3 + v, q * 2 + 1, 1, v < 5 and q > 1 and GL[2] or CO[6]) end; rect(im, x - 1, y + 5, 2, 3, SE[6])
      elseif t == 3 or t == 4 then -- little shade
        halo(x, y + 12, 13, CO[6], CO[5])
        rect(im, x, y, 1, 3, CO[3]); shade(x, y + 3, 2, 7, 6, t == 3 and { RE[1], RE[3], RE[4], RE[4] } or { TE[1], TE[3], TE[4], TE[5] })
        rect(im, x - 5, y + 9, 11, 1, GL[2]); rect(im, x - 2, y + 10, 5, 2, GL[2]); rect(im, x - 1, y + 9, 3, 2, SE[6])
      elseif i % 2 == 0 then -- lantern
        halo(x, y + 9, 13, CO[6], CO[5])
        rect(im, x, y, 1, 3, CO[3]); rect(im, x - 2, y + 3, 5, 1, CO[2]); rect(im, x - 4, y + 4, 9, 1, CO[1]); rect(im, x - 3, y + 5, 7, 9, GL[2]); rect(im, x - 1, y + 7, 3, 5, SE[6]); rect(im, x - 4, y + 5, 1, 9, CO[1]); rect(im, x + 4, y + 5, 1, 9, CO[1]); rect(im, x - 4, y + 14, 9, 2, CO[1]); rect(im, x, y + 5, 1, 2, CO[4])
      else -- paper globe
        halo(x, y + 10, 15, CO[6], CO[5])
        rect(im, x, y, 1, 4, CO[3])
        for v = -7, 7 do for u = -7, 7 do local d = u * u + v * v; if d < 52 then px(im, x + u, y + 10 + v, v % 4 == 0 and CO[6] or (u * 0.6 + v) > 5 and CO[6] or d < 22 and SE[6] or GL[2]) end end end; rect(im, x - 2, y + 3, 5, 1, CO[2]); rect(im, x - 2, y + 17, 5, 1, CO[3])
      end
    end
  end
  do -- the big lamp over the pump
    local x, y = LX7, LY7 - 18
    rect(im, x - 1, 0, 2, y - 2, INK); rect(im, x, 0, 1, y - 2, CO[3]); rect(im, x - 3, y - 6, 7, 6, INK); rect(im, x - 2, y - 5, 5, 5, CO[3]); rect(im, x - 2, y - 5, 2, 5, CO[5])
    for v = 0, 10 do local q = 5 + (v / 10) ^ 1.5 * 17; for u = -ceil(q), ceil(q) do if abs(u) <= q then px(im, x + u, y + v, abs(u) > q - 1.2 and INK or v == 10 and TE[5] or u < -q * 0.5 and TE[5] or u < q * 0.2 and TE[4] or TE[3]) end end end
    for v = 0, 5 do local q = 13 * sqrt(1 - (v / 6) ^ 2); rect(im, round(x - q), y + 11 + v, round(q * 2) + 1, 1, v < 4 and GL[2] or CO[6]) end; rect(im, x - 7, y + 11, 14, 3, SE[6]); rect(im, x - 20, y + 11, 6, 1, GL[2]); rect(im, x + 14, y + 11, 6, 1, GL[2])
    for v = -22, 40 do for u = -44, 44 do -- its glow
      local d = sqrt((u / 44) ^ 2 + (v / (v > 0 and 40 or 22)) ^ 2)
      if d < 1 and at(im, x + u, y + 14 + v) == 0 and bayer(x + u, y + v) > 0.44 + d * 0.6 then px(im, x + u, y + 14 + v, d < 0.42 and GL[2] or d < 0.72 and CO[6] or CO[5]) end
    end end
  end

  local BELOW = { amb = 0.16, sun = { 0, -1, 0.6, 0.82 }, warm = true }
  do -- the pump on its old base, bolted down
    local bx, by = 479, 238
    local q = part(); box(q, bx - 36, by - 15, 72, 16, MAT.stone, { b = 2, fn = function(u, v, x, y) if v < 3 then return nil, 0.16, 0 end if noise(x, y, 5, 61) > 0.74 then return nil, -0.12, -0.6 end return nil, (noise(x, y, 9, 62) - 0.5) * 0.16 end }); light(im, q, { amb = 0.2, sun = BELOW.sun, warm = true })
    q = part(); tube(q, bx - 30, by - 28, bx - 32, by - 14, 4.4, 4.4, MAT.iron, { k = -0.12 }); light(im, q, BELOW) -- suction pipe
    -- hose: grey canvas, mended with a strip of red
    local hp = curve({ { bx + 16, by - 40 }, { bx + 34, by - 52 }, { bx + 54, by - 54 }, { bx + 70, by - 42 }, { bx + 79, by - 20 }, { bx + 85, by + 2 }, { bx + 92, by + 13 } }, true, 8)
    q = part()
    for i = 1, #hp - 1 do tube(q, hp[i][1], hp[i][2], hp[i+1][1], hp[i+1][2], 6.6, 6.6, { c = { S[1], CO[1], CO[2], CO[3], CO[4] }, w = { CO[2], CO[3], CO[4], CO[5], CO[6], GL[2] } }, { fn = function(t, s) if i > 21 and i < 25 then return MAT.red, 0, 0.5 end return nil, i % 4 == 0 and t < 0.4 and -0.14 or 0 end }) end
    light(im, q, BELOW)
    q = part(); slab(q, bx + 19, by - 42, 34, 6, 16, MAT.iron, { b = 1.5, k = 0 }); light(im, q, BELOW)
    pump(im, bx, by - 15, 1.2, BELOW, 20, { needle = 60 })
    for _, u in ipairs{ -33, 32 } do local x = bx + u; rect(im, x - 1, by - 21, 3, 7, INK); rect(im, x, by - 20, 1, 6, SE[4]); rect(im, x - 2, by - 18, 5, 3, INK); rect(im, x - 1, by - 18, 3, 2, SE[4]); px(im, x - 1, by - 18, SE[6]); for v = 0, 8 do if noise(x, v, 3, 65) > 0.3 then px(im, x + (v > 4 and 1 or 0), by - 13 + v, v < 5 and RU[4] or RU[2]) end end end -- the old bolts, new nuts
    -- brass end of the hose, over the edge
    q = part(); tube(q, hp[#hp-1][1], hp[#hp-1][2], bx + 98, by + 18, 7, 8, MAT.brass, { k = -0.05 }); light(im, q, BELOW)
    -- and a fat stream out of it
    local sx, sy = bx + 99, by + 22
    for v = 0, 38 do
      local cx = sx + 20 * (v / 38) ^ 0.62
      local w = 7.6 + v * 0.06
      for u = -ceil(w) - 1, ceil(w) + 1 do
        local e = u / w
        local x, y = round(cx + u), sy + v
        if abs(e) <= 1.12 then
          local n = noise(x * 3 - v * 0.4, v * 0.5, 4, 63)
          px(im, x, y, abs(e) > 1 and TE[1] or e < -0.62 and SE[6] or n > 0.66 and TE[6] or e < -0.1 and TE[5] or n < 0.3 and TE[3] or e > 0.6 and TE[3] or TE[4])
        end
      end
    end
    L.seed(78)
    for _ = 1, 70 do local a, d = rnd() * pi, rnd(); local x, y = round(sx + 20 + cos(a) * d * 26), round(292 - sin(a) * d * 13); rect(im, x, y, rnd() > 0.6 and 2 or 1, 1, d < 0.5 and SE[6] or TE[6]) end
    for u = -32, 32 do for v = 0, 5 do if noise(u, v * 3, 5, 64) + abs(u) / 70 < 0.62 then px(im, sx + 20 + u, 291 + v, v < 2 and TE[6] or TE[5]) end end end
  end

  -- the people: dark against the lit windows, warm where the lamps touch them
  local LT = { amb = 0.13, sun = { 0, -1, 0.3, 0.2 }, lamps = { { LX7, 128, 12, 420, 1.0 } }, rim = { { 0, -1, 0.2, true }, { 1, 0, 0.13, true }, { -1, 0, 0.13, true } } }
  local SKIN = { c = { CO[1], CO[2], CO[3], CO[3] }, w = { CO[2], CO[3], RU[4], CO[5], CO[6], GL[2] } }
  local BLUE, GREEN, BROWN = sil(DU[1], DU[2], DU[3], CO[5], CO[6]), sil(M[1], M[1], M[2], M[4], CO[6]), sil(CO[1], CO[2], CO[3], CO[5], CO[6])
  local WINE, TEAL, GREY = sil(RE[1], RE[1], RE[2], RE[3], RE[4]), sil(TE[1], TE[1], TE[2], TE[3], TE[5]), sil(S[1], S[2], S[4], S[6], SE[5])
  local GOLD, WOODS, BOOT = sil(CO[2], CO[3], CO[4], GL[1], GL[2]), sil(CO[1], RU[1], RU[2], RU[3], RU[5]), sil(CO[1], CO[1], CO[2], CO[4], CO[5])
  local HAIRD, HAIRR, HAIRG = sil(CO[1], CO[1], CO[2], CO[4], CO[6]), sil(RU[1], RU[1], RU[2], RU[4], RU[5]), sil(S[2], S[3], S[5], S[7], SE[6])
  local q

  do -- the old piano. Keys are missing, nobody minds
    local x, y = 186, 239
    local PW = { c = { CO[1], RU[1], RU[2], RU[3] }, w = { CO[1], RU[1], RU[2], RU[3], RU[4], RU[5] } }
    local LC = { amb = 0.16, sun = { 0.2, -1, 0.5, 0.12 }, lamps = { { x + 7, y - 68, 16, 74, 0.8 }, { x + 88, y - 68, 16, 74, 0.8 }, { LX7, 128, 40, 420, 0.5 } }, soft = 0.5 }
    q = part(); box(q, x + 2, y - 70, 92, 66, PW, { b = 2, fn = function(u, v) return nil, v > 32 and -0.1 or 0.06, 0 end }); light(im, q, LC)
    q = part(); box(q, x - 1, y - 74, 98, 6, PW, { b = 2, k = 0.3 }); light(im, q, LC)
    for _, u in ipairs{ 6, 35, 64 } do for v = 0, 21 do for w = 0, 25 do local e = min(w, v, 25 - w, 21 - v); if e == 0 then px(im, x + u + w, y - 65 + v, (v == 21 or w == 25) and RU[4] or RU[1]) end end end end
    q = part(); box(q, x, y - 40, 96, 7, PW, { b = 2, k = 0.16 }); light(im, q, LC)
    for i = 0, 22 do -- keys
      if not (i == 14 or i == 17 or i == 18 or i == 3) then rect(im, x + 2 + i * 4, y - 43, 3, 4, CO[6]); rect(im, x + 2 + i * 4, y - 43, 3, 1, GL[2]); if i % 7 ~= 2 and i % 7 ~= 6 and i ~= 13 and i ~= 16 then rect(im, x + 4 + i * 4, y - 43, 2, 2, INK) end else rect(im, x + 2 + i * 4, y - 43, 3, 4, INK) end
    end
    rect(im, x + 1, y - 44, 94, 1, INK)
    q = part(); box(q, x + 1, y - 33, 7, 33, PW, { b = 2, k = 0.1 }); box(q, x + 88, y - 33, 7, 33, PW, { b = 2, k = 0.14 }); light(im, q, LC)
    rect(im, x + 60, y - 6, 5, 2, GL[1]); rect(im, x + 68, y - 6, 5, 2, GL[1])
    rect(im, x + 54, y - 63, 22, 18, INK); rect(im, x + 55, y - 62, 10, 16, CO[6]); rect(im, x + 66, y - 62, 9, 16, GL[2]); for v = 0, 3 do rect(im, x + 56, y - 60 + v * 4, 8, 1, CO[4]); rect(im, x + 67, y - 60 + v * 4, 7, 1, CO[5]); px(im, x + 58 + v * 2 % 5, y - 59 + v * 4, INK); px(im, x + 69 + v * 3 % 5, y - 59 + v * 4, INK) end
    for _, u in ipairs{ 5, 86 } do rect(im, x + u, y - 60, 4, 1, GL[1]); rect(im, x + u + 1, y - 66, 2, 6, GL[2]); rect(im, x + u + 1, y - 69, 2, 3, SE[6]); px(im, x + u + 1, y - 70, GL[2]); halo(x + u + 2, y - 69, 8, CO[6], CO[5]) end
    -- who plays it
    local p = body(im, 222, 241, 1.62, 1, LT)
    p.limb({ { -4, 16, 1.4 }, { -7, 0.6, 1.2 } }, WOODS); p.limb({ { 4, 16, 1.4 }, { 7, 0.6, 1.2 } }, WOODS)
    p.limb({ { -8, 16.6, 1.6 }, { 8, 16.6, 1.6 } }, WOODS)
    p.limb({ { -8.6, 35.5, 3.4 }, { -14.2, 28.4, 3 }, { -13, 26.4, 2.4 } }, BLUE); p.limb({ { 8.6, 35.5, 3.4 }, { 15, 29.4, 3 }, { 15.6, 27, 2.4 } }, BLUE); p.limb({ { 16.4, 27.6, 1.7 }, { 19.6, 27.6, 1.3 } }, SKIN); p.limb({ { -13.6, 27, 1.7 }, { -16.4, 27, 1.3 } }, SKIN)
    p.shape({ { -7.6, 22 }, { -10.4, 17 }, { -11, 9, true }, { -5, 7.6 }, { 0, 9 }, { 5, 7.4 }, { 11, 9, true }, { 10.2, 17 }, { 7.6, 22 } }, BLUE, { fn = function(u, v) return nil, 0, sin(u * 1.3) * 0.6 end })
    p.shape({ { -7, 17, true }, { -7.4, 25 }, { -10, 33 }, { -7.6, 38.6 }, { -2.6, 41 }, { 2.6, 41 }, { 7.6, 38.6 }, { 10, 33 }, { 7.4, 25 }, { 7, 17, true } }, BLUE, { r = 7, h = 5 })
    p.shape({ { -10.4, 36 }, { -6, 40.2 }, { 0, 42 }, { 6, 40.2 }, { 10.4, 36 }, { 9.4, 31, true }, { 4, 26 }, { 0.4, 20.6, true }, { -4, 26 }, { -9.4, 31, true } }, WINE, { r = 5, fn = function(u, v) local e = (abs(u) * 0.95 + v) % 5; return nil, e < 1 and 0.16 or 0, 0 end }) -- shawl
    p.shape({ { -4.6, 42.6 }, { -5.8, 47.4 }, { -4.2, 52 }, { -0.4, 54.2 }, { 3.6, 53.4 }, { 6.2, 49.4 }, { 5.6, 44.2 }, { 3, 41.4 }, { -2, 41 } }, HAIRG, { r = 5, h = 4.4, k = 0.2, fn = function(u, v) local e = sin(math.atan(u - 0.6, 55 - v) * 9); return nil, e > 0.45 and 0.22 or e < -0.5 and -0.12 or 0, 0 end }); p.limb({ { 0.8, 55, 3.4 }, { 1, 55.6, 3.4 } }, HAIRG, { k = 0.24 })
    line(im, round(p.X(-5)), round(p.Y(58.4)), round(p.X(6.4)), round(p.Y(53)), GL[1]); px(im, round(p.X(-5)), round(p.Y(58.4)), RE[4]); px(im, round(p.X(-5)) - 1, round(p.Y(58.4)), RE[4])
    -- the cat listens
    local c = body(im, 262, 165, 1.5, -1, LT)
    c.limb({ { -5, 1.4, 1.3 }, { -8, 1, 1.2 }, { -9.6, -3, 1.1 }, { -8.6, -7, 1 } }, HAIRR)
    c.shape({ { -4.6, 0, true }, { -5.4, 4 }, { -3, 8.6 }, { 1, 10.4 }, { 3.6, 7 }, { 4, 0, true } }, HAIRR, { r = 3.4, h = 3 }); c.shape({ { -1.6, 9.4 }, { -2, 13 }, { -1.4, 16.6, true }, { 0.6, 14.4, true }, { 2.6, 14.4, true }, { 4.6, 16.4, true }, { 5, 12.6 }, { 3.6, 9.6 }, { 1, 9 } }, HAIRR, { r = 3, h = 2.4 })
    px(im, round(c.X(3.4)), round(c.Y(12.4)), GL[2])
  end

  do -- somebody came down the stairs tonight, with a suitcase
    q = part(); box(q, 306, 219, 24, 17, WOODS, { b = 2, fn = function(u) if u == 5 or u == 18 then return GOLD, 0.1, 0.6 end end }); light(im, q, LT); q = part(); tube(q, 314, 217, 322, 217, 1.5, 1.5, WOODS); light(im, q, LT)
    local a, b = body(im, 340, 241, 1.62, 1, LT), body(im, 357, 241, 1.62, -1, LT)
    b.limb({ { -2.6, 12, 2.6 }, { -4.6, 6.4, 2.3 } }, BOOT); b.limb({ { -4.8, 5.4, 2.6 }, { -2, 1.4, 2 } }, BOOT); b.limb({ { 2, 12, 2.6 }, { 1, 6, 2.3 } }, BOOT); b.limb({ { 0.8, 5, 2.6 }, { 3.6, 1.4, 2 } }, BOOT)
    a.limb({ { -2, 27, 4.8 }, { -3.4, 14, 4 }, { -4.6, 4, 3.2 } }, BLUE); a.limb({ { -5, 2.8, 2.9 }, { -0.4, 2, 2.4 } }, BOOT); a.limb({ { 2, 27, 4.8 }, { 3.4, 14, 4 }, { 2.6, 4, 3.2 } }, BLUE); a.limb({ { 2.4, 2.8, 2.9 }, { 7.4, 2, 2.4 } }, BOOT)
    a.shape({ { -5, 45.6 }, { -11, 47 }, { -16.4, 43 }, { -17.4, 35 }, { -15.4, 28.6 }, { -9, 27.4 }, { -5, 29 } }, GREEN, { r = 6, h = 5 }); a.limb({ { -14.6, 47.6, 3 }, { -7, 49, 3 } }, GREY)
    b.shape({ { -4.6, 41.6 }, { -7.4, 34 }, { -5.4, 27 }, { -9.6, 10, true }, { -2, 8.6 }, { 6, 10, true }, { 6.4, 26 }, { 7.4, 34 }, { 5, 42 }, { 0, 43.6 } }, WINE, { r = 6, h = 4.4, fn = function(u, v) return nil, 0, v < 25 and sin(u * 1.2 + v * 0.05) * 0.7 or 0 end })
    a.shape({ { -6.6, 46 }, { -8.6, 38 }, { -7.4, 28 }, { -9.4, 16, true }, { 0, 14.6 }, { 6.6, 15.6, true }, { 7, 28 }, { 7.2, 38 }, { 5.8, 45.6 }, { 1.6, 48.8 }, { -3, 48.8 } }, BROWN, { r = 7, h = 5, fn = function(u, v) if v > 27 and v < 29 then return WOODS, 0, 0.6 end return nil, 0, v < 27 and sin(u * 1.1 + v * 0.1) * 0.6 or sin(u * 0.7 - v * 0.6) * 0.3 end })
    b.head(3.2, 41, 6, SKIN, HAIRR, "long", { eye = true })
    a.head(2.6, 47, -17, SKIN, TEAL, "cap", { eye = true })
    b.arm(1.6, 39.4, 17, 45.6, -1, WINE, SKIN, { l = 9.6, r = 3.2 }) -- her arm round his neck
    a.arm(-0.6, 43.6, 17.4, 34.4, 1, BROWN, SKIN, { l = 10.6, r = 3.8 }) -- his round her back
  end

  do -- he fished here when the water was higher, and sees no reason to stop
    local p = body(im, 297, 243, 1.62, -1, LT)
    local HAT = sil(S[1], S[2], S[4], S[6], CO[6])
    p.limb({ { 4.6, 2, 3 }, { 5.6, -4.6, 2.7 }, { 5, -10.6, 2.4 } }, BLUE); p.limb({ { 4.6, -11.6, 2.5 }, { 8, -12.8, 2.1 } }, BOOT)
    p.shape({ { -7, 0.6, true }, { -8, 9 }, { -7, 17.4 }, { -2.8, 22 }, { 2.2, 22 }, { 5.4, 17 }, { 6.4, 9.4 }, { 11, 6 }, { 11.6, 0.4, true }, { 2, -1.6 } }, GREY, { r = 6, h = 5, fn = function(u, v) return nil, 0, sin(u * 0.8 - v * 0.5) * 0.5 end })
    p.limb({ { 9.4, 2.4, 3 }, { 10.6, -4, 2.7 }, { 10.2, -9.8, 2.4 } }, BLUE); p.limb({ { 9.8, -10.8, 2.5 }, { 13.4, -12, 2.1 } }, BOOT)
    p.head(1, 21.4, -8, SKIN, HAIRG, "short", { size = 0.98 })
    p.shape({ { 1.4, 24.6 }, { 5.4, 24.2 }, { 6.4, 21.6 }, { 4, 18.6 }, { 1.4, 20.4 } }, HAIRG, { r = 2, h = 2, k = 0.12 })
    p.shape({ { -4.8, 31, true }, { -4.4, 35.4 }, { -1, 36.8 }, { 2.6, 35.8 }, { 5, 30.6, true } }, HAT, { r = 4, h = 3.4, fn = function(u, v) if v < 32.4 then return WINE, 0, 0.3 end end }); p.limb({ { -7.4, 31.2, 1.1 }, { 8, 29.8, 1.1 } }, HAT)
    q = part(); tube(q, p.X(7.6), p.Y(9.4), p.X(20), p.Y(18.4), 1.2, 0.9, MAT.wood, { k = 0.24 }); tube(q, p.X(20), p.Y(18.4), p.X(33), p.Y(25), 0.9, 0.6, MAT.wood, { k = 0.3 }); light(im, q, LT)
    local tx, ty = round(p.X(33.4)), round(p.Y(25.2))
    for y = ty, 288 do if y % 9 ~= 4 then px(im, tx, y, y < 240 and CO[5] or CO[4]) end end; rect(im, tx - 1, 288, 3, 2, RE[3]); rect(im, tx - 1, 290, 3, 1, SE[6]); for u = -6, 6 do if abs(u) > 2 and u % 3 ~= 0 then px(im, tx + u, 292, TE[4]) end end
    p.arm(0.6, 18.4, 10.4, 11.4, -1, GREY, SKIN, { l = 7.4, r = 3.3 })
  end

  do -- the child, with a rabbit somebody left on a chair eleven years ago
    local LT = { amb = 0.2, sun = { 0.3, -1, 0.5, 0.36 }, lamps = { { LX7 + 6, 128, 40, 300, 1.0 } }, rim = LT.rim }
    local c = body(im, 436, 241, 1.62, 1, LT)
    c.arm(-1.6, 20.6, -9.6, 15.6, 1, GOLD, SKIN, { l = 5, r = 2.5, hand = 1.2 })
    c.limb({ { -1.8, 11, 2 }, { -2.4, 6, 1.9 } }, BLUE); c.limb({ { -2.6, 6.6, 2.3 }, { -2.8, 2, 2.4 }, { 0.8, 1.6, 2 } }, WINE); c.limb({ { 1.8, 11, 2 }, { 2.4, 6, 1.9 } }, BLUE); c.limb({ { 2.4, 6.6, 2.3 }, { 2.4, 2, 2.4 }, { 6, 1.6, 2 } }, WINE)
    c.shape({ { -3.4, 23.4 }, { -5.2, 17 }, { -7.4, 9.4, true }, { 0, 8.4 }, { 7, 9.6, true }, { 5, 17 }, { 3.6, 23.4 }, { 0, 24.8 } }, GOLD, { r = 5, h = 4, fn = function(u, v) if abs(u - 1.4) < 0.4 then return nil, -0.16, 0 end return nil, 0, v < 17 and sin(u * 1.2) * 0.4 or 0 end })
    c.limb({ { -3.4, 27, 1.7 }, { -5.4, 22.6, 1.6 }, { -5.6, 18.6, 1.2 } }, HAIRD)
    c.head(0.6, 23.4, 14, SKIN, { c = { RE[1], RE[1], RE[2], RE[3] }, w = { RE[1], RE[2], RE[3], RE[4], RE[4] } }, "cap", { size = 0.9 })
    rabbit(im, 418, 217, -1, CO[2], CO[6], TE[4])
    c.arm(1, 21, 13.6, 28.6, -1, GOLD, SKIN, { l = 6.6, r = 2.5, hand = 2 })
  end

  do -- a fire barrel, the kettle on it
    local x, y = 640, 240
    q = part(); box(q, x - 13, y - 33, 27, 33, MAT.dark, { b = 5, fn = function(u, v) if v % 11 == 10 then return MAT.dark, 0.14, 1.4 end if n2(x + u, v, 9, 96) > 0.6 then return MAT.rust, 0, 0 end end }); light(im, q, LT)
    for _, h in ipairs{ { -7, 14 }, { 0, 14 }, { 7, 14 }, { -4, 24 }, { 4, 24 } } do rect(im, x + h[1] - 1, y - h[2], 3, 4, CO[6]); rect(im, x + h[1], y - h[2] + 1, 1, 3, GL[2]); px(im, x + h[1] - 1, y - h[2], RU[4]) end
    halo(x, y - 36, 17, CO[6], CO[5])
    for i, h in ipairs{ 5, 8, 4, 7, 9, 5, 7, 4 } do rect(im, x - 12 + i * 3 - 2, y - 33 - h, 3, h, i % 3 == 0 and CO[6] or GL[2]); if h > 5 then px(im, x - 11 + i * 3 - 2, y - 34 - h, GL[2]) end end
    rect(im, x - 15, y - 37, 31, 2, INK); for u = -14, 15, 4 do px(im, x + u, y - 37, CO[4]) end
    q = part(); blob(q, curve{ { x - 10, y - 38, true }, { x - 10.6, y - 44 }, { x - 6, y - 51 }, { x, y - 53 }, { x + 6, y - 51 }, { x + 10.6, y - 44 }, { x + 10, y - 38, true } }, MAT.teal, { r = 7, h = 6 }); light(im, q, { amb = 0.26, sun = { -0.6, -0.8, 0.5, 0.6 }, lamps = { { x, y - 34, 14, 26, 0.5 } } })
    q = part(); tube(q, x - 9, y - 43, x - 16, y - 50, 2.4, 1.5, MAT.teal); light(im, q, { amb = 0.3, sun = { -0.6, -0.8, 0.5, 0.6 } }); q = part(); tube(q, x, y - 53, x, y - 55, 1.7, 1.7, MAT.brass); light(im, q, LT)
    for a = 20, 160, 4 do local t = rad(a); px(im, round(x + cos(t) * 8.6), round(y - 52 - sin(t) * 8), a > 100 and CO[5] or CO[3]) end
    for v = 0, 74 do -- steam
      local t = v / 74
      local cx = x - 17 - t * 5 + sin(v * 0.12) * (1 + t * 5)
      local w = 1 + t * 6
      for u = -ceil(w), ceil(w) do
        local xx, yy = round(cx + u), y - 52 - v
        local thick = 1 - t * 0.75 - abs(u) / w * 0.35 + (noise(xx, yy, 5, 97) - 0.5) * 0.7
        if abs(u) <= w and bayer(xx, yy) < thick then px(im, xx, yy, t < 0.12 and SE[6] or u < -w * 0.1 and GL[2] or CO[6]) end
      end
    end
  end

  do -- the one who brought it back. A crate, a cup, nothing to do
    local x, y = 706, 240
    q = part(); box(q, x - 14, y - 28, 40, 28, WOODS, { b = 2, k = 0.12, fn = function(u, v) if v % 9 == 8 then return nil, -0.3, -1 end if u < 4 or u > 35 then return nil, 0.06, 1 end end }); light(im, q, LT)
    -- pack and blade put away, the radio beside him
    bigblade(im, 748, y + 1, 97, 1.5, LT)
    q = part(); box(q, 726, y - 17, 28, 17, WOODS, { b = 2, k = 0.1, fn = function(u, v) if v == 8 then return nil, -0.3, -1 end if u < 4 or u > 23 then return nil, 0.06, 1 end end }); light(im, q, LT)
    q = part(); box(q, 728, y - 34, 24, 16, sil(CO[1], RU[1], CO[3], CO[5], CO[6]), { b = 2, k = 0.14 }); light(im, q, LT)
    for v = 0, 7 do for u = 0, 8 do local d = (u - 4) ^ 2 + (v - 3.5) ^ 2; if d < 17 then px(im, 731 + u, y - 30 + v, (u + v) % 2 == 0 and CO[4] or CO[1]) end end end
    rect(im, 742, y - 30, 8, 4, GL[2]); rect(im, 742, y - 30, 8, 1, CO[6]); rect(im, 745, y - 30, 1, 4, RE[3]); px(im, 743, y - 23, CO[5]); px(im, 747, y - 23, CO[5]); line(im, 749, y - 35, 757, y - 56, CO[5]); px(im, 757, y - 57, GL[2])
    local M2 = {}; for k, v in pairs(MAT) do M2[k] = v end
    M2.coat = { c = { INK, CO[1], CO[1], CO[2], CO[3] }, w = { CO[1], CO[2], CO[3], CO[4], CO[5], CO[6], GL[2] } }
    M2.cloth = { c = { INK, DU[1], DU[2] }, w = { DU[1], DU[2], DU[3], CO[5], CO[6] } }
    M2.leather = { c = { CO[1], RU[1], RU[2], RU[3] }, w = { RU[1], RU[2], RU[3], RU[4], RU[5], CO[6] } }
    M2.steel = { c = { INK, S[1], SE[1], SE[2] }, w = { S[1], CO[2], CO[3], CO[4], CO[5], GL[2] } }
    M2.dark = { c = { INK, INK, S[1], SE[1] }, w = { INK, CO[1], CO[2], CO[3], CO[4] } }
    local LH = { amb = 0.17, sun = { -0.3, -1, 0.5, 0.2 }, lamps = { { 560, 140, 40, 330, 1.05 } }, rim = { { 0, -1, 0.16, true }, { -1, 0, 0.16, true } } }
    hero(im, x, y + 1, 1.62, -1, { mat = M2, hip = { -2, 21.4 }, lean = 13, ff = { 14.5, 0, 0 }, bf = { 9.5, 0, 0 }, fh = { 11.6, 30.6, 30 }, bh = { 13.4, 30, 40 }, wind = 262, wave = 0.1, tail = 6, nod = 7, bare = true, glint = nil,
      skirtpts = { { 5, 26.5, true }, { 9.8, 25.4 }, { 14, 22 }, { 14.6, 17.4, true }, { 9.4, 15.6 }, { 6.4, 11, true }, { 4.6, 5.6, true }, { -2, 4.4 }, { -9.6, 6, true }, { -10, 15 }, { -9, 26.5, true } },
      skirtfn = function(u, v) return nil, v < 7 and -0.1 or 0, v < 18 and sin(u * 1.1 + v * 0.08) * 0.8 or sin(u * 0.5 + v * 0.9) * 0.4 end,
      hold = function(X, Y, k, f)
        local cx, cy = round(X(16.6)), round(Y(34.6))
        for v = 0, 10 do for u = -5, 4 do px(im, cx + u, cy + v, (u == -5 or u == 4 or v == 10) and INK or v == 0 and TE[6] or u < -2 and SE[6] or u < 1 and SE[5] or SE[4]) end end; rect(im, cx - 4, cy + 1, 8, 1, TE[3])
        for w = 0, 1 do for v = 3, 28 do local t = v / 28; if noise(v, w * 9, 3, 98) > 0.2 + t * 0.42 then px(im, round(cx - 3 + w * 4 + sin(v * 0.33 + w * 2) * (0.8 + t * 1.8)), cy - v, t < 0.35 and GL[2] or CO[6]) end end end -- it is hot
      end }, LH)
    px(im, 692, 161, SE[6]); for i = 1, 2 do for _, d in ipairs{ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do px(im, 692 + d[1] * i, 161 + d[2] * i, i == 1 and SE[6] or TE[6]) end end -- the goggle glints
  end
  save("7f", {{"platform", im}})
end

-- 8. THE CITY ANSWERS ----------------------------------------------------------------------------------------------------------
-- The drowned city from the harbour light, at night. city8() draws it without a single light and remembers every window; tale-8l lights some of them.
local HX8, HY8, GX8, GY8, MX8, MY8 = 560, 197, 318, 194, 471, 206 -- hotel, glasshouse, metro entrance
local function rail8(x) return round(127 + (x - 660) ^ 2 * 0.00007) end -- the High Line
local function city8()
  local im, log = new(), {}
  L.seed(8)
  local HZ, SHORE = 92, 206
  -- sky: deep, a breath lighter over the horizon
  for y = 0, HZ + 4 do for x = 0, W - 1 do
    local n = noise(x, y * 4, 90, 1) * 0.6 + noise(x, y * 4, 30, 2) * 0.4
    local v = (HZ - y) / 24 + ((x - 470) / 620) ^ 2 + (n - 0.5) * 1.5
    px(im, x, y, pick({ DU[3], DU[2], DU[2], DU[1], DU[1], S[1] }, 1 + step(v, x, y, 0.6)))
  end end
  for x = 0, W - 1 do for y = 0, 84 do -- the milky way
    local d = abs((y - 34) + (x - 560) * 0.16 + sin(x / 70) * 5) / 17
    local n = n2(x, y, 22, 11)
    if d < 1 and n > 0.34 + d * 0.4 and bayer(x, y) < (n - 0.3 - d * 0.36) * 1.3 then px(im, x, y, y > 50 and DU[3] or DU[2]) end
  end end
  for _ = 1, 210 do
    local x, y, b = irnd(0, W - 1), floor(rnd() ^ 1.3 * 82), rnd()
    px(im, x, y, b > 0.93 and SE[6] or b > 0.7 and SE[5] or b > 0.4 and S[6] or S[5])
    if b > 0.975 then px(im, x - 1, y, SE[3]); px(im, x + 1, y, SE[3]); px(im, x, y - 1, SE[3]); px(im, x, y + 1, SE[3]) end
  end
  for x = 0, W - 1 do -- hills beyond
    local h = 5 + floor(noise(x, 1, 90, 21) * 9 + noise(x, 1, 26, 22) * 4)
    for y = HZ - h, HZ + 6 do px(im, x, y, y == HZ - h and DU[2] or DU[1]) end
  end
  -- water in every street
  for y = HZ, H - 1 do for x = 0, W - 1 do
    local d = y - HZ
    local n = noise(x, d * 5, 44, 31) * 0.6 + noise(x, d * 8, 15, 32) * 0.4
    if y < SHORE then px(im, x, y, n > 0.62 and DU[2] or n > 0.46 and DU[1] or S[1])
    else
      local v = n - (y - SHORE) / 150 + 0.14 - abs(x - MX8) / 1500
      px(im, x, y, v > 0.66 and SE[2] or v > 0.53 and DU[2] or v > 0.36 and DU[1] or v > 0.08 and S[1] or INK)
    end
  end end
  local C = { -- window, shade, front, roof, edge
    { DU[1], DU[1], DU[2], DU[2], DU[3] }, { S[1], DU[1], DU[2], DU[2], DU[3] }, { S[1], DU[1], DU[1], DU[2], DU[3] }, { INK, S[1], DU[1], DU[2], DU[3] }, { INK, S[1], DU[1], DU[2], DU[3] }, { INK, INK, S[1], DU[1], DU[3] }, { INK, INK, S[1], DU[1], SE[3] } }
  local function block(x, foot, w, h, r, o)
    o = o or {}
    local d = o.d or ({ 1, 2, 4, 6, 8, 11, 14 })[r]
    local n0 = #log
    house(im, x, foot, { w = w, h = h, d = d, s = -(o.s or max(1, floor(w * 0.18))), c = o.c or C[r], cw = o.cw or ({ 3, 3, 4, 5, 6, 7, 8 })[r], ch = o.ch or ({ 3, 4, 5, 6, 8, 9, 11 })[r], ww = o.ww or ({ 1, 1, 1, 2, 2, 3, 3 })[r], wh = o.wh or ({ 1, 1, 2, 3, 3, 4, 5 })[r],
      salt = x + r * 31 + 200, ruin = o.ruin, sidec = o.sidec or (o.c or C[r])[4], sidew = (o.c or C[r])[2], green = r > 4 and rnd() > 0.7 and M[1] or nil }, log)
    for i = n0 + 1, #log do log[i][5], log[i][6] = r, foot end
    for i = 0, w - 1 do for j = 1, floor(h * 0.7) do if (j + floor(noise(x + i, j, 5, 24) * 3)) % 3 ~= 0 then px(im, x + i, foot + j, r > 5 and INK or S[1]) end end end
    return foot - h - d
  end
  local function clutter(x, y, w, r, c)
    local k = irnd(1, 10)
    if r > 5 and k < 3 then rooftank(im, x + irnd(4, max(5, w - 16)), y, 2, c) elseif r > 3 and k < 4 then rooftank(im, x + irnd(3, max(4, w - 9)), y, 1, c)
    elseif r > 3 and k == 4 then rooftree(im, x + irnd(4, w - 4), y, r, { INK, M[1], M[2] })
    elseif r > 2 and k < 7 then aerial(im, x + irnd(3, w - 3), y, r * 2 + 2, c[5])
    elseif r > 3 and k < 9 then for i = 0, 2 do rect(im, x + 5 + i * 4, y - 4, 2, 5, c[3]); px(im, x + 5 + i * 4, y - 4, c[5]) end end
  end
  local rows = { { 97, 3, 8, 3, 12, 1 }, { 104, 6, 12, 5, 14, 2 }, { 114, 9, 19, 8, 18, 3 }, { 127, 14, 26, 9, 22, 5 }, { 145, 20, 36, 11, 27, 8 }, { 160, 24, 42, 12, 26, 9, 5 }, { 180, 32, 52, 15, 32, 12, 6 } }
  for i, q in ipairs(rows) do
    local r = q[7] or i
    local x = -20 - irnd(0, 12)
    while x < W + 10 do
      local w = irnd(q[2], q[3])
      local free = i > 3 and x + w > 463 - i and x < 478 + i * 2 or i == 7 and (x + w > 284 and x < 352)
      if not free and rnd() > 0.1 then
        local h, foot = irnd(q[4], q[5]), q[1] + irnd(-r, r) // 2
        local top = block(x, foot, w, h, r)
        clutter(x, top + ({ 1, 2, 4, 6, 8, 11 })[r] // 2, w, r, C[r])
      end
      x = x + w + irnd(0, q[6])
    end
    if i == 4 then
      for _, t in ipairs{ { 208, 26, 86, 70 }, { 668, 32, 104, -76 }, { 730, 26, 78, 60 }, { 62, 34, 100, 50 }, { 868, 34, 92, -60 } } do block(t[1], 140, t[2], t[3], 4, { ruin = t[4], c = { S[1], DU[1], DU[2], DU[2], DU[3] }, cw = 5, ch = 7, ww = 2, wh = 3, s = 6, sidec = DU[3] }) end
      smokestack(im, 396, 139, 52, C[3]); smokestack(im, 407, 140, 44, C[3]); spire(im, 532, 138, 8, 44, C[3]); dome(im, 286, 141, 12, C[3]); smokestack(im, 806, 140, 56, C[3]); spire(im, 140, 139, 7, 36, C[3])
    end
    if i == 5 then -- the High Line on its thin legs
      for x = 0, W - 1 do
        local y = rail8(x)
        if x % 46 < 3 then for v = 3, 26 do px(im, x, y + v, x % 46 == 0 and DU[3] or S[1]) end end
        px(im, x, y, SE[3]); px(im, x, y + 1, DU[1]); px(im, x, y + 2, S[1]); px(im, x, y + 3, (x % 6 < 2) and S[1] or DU[1]); px(im, x, y + 4, S[1])
        if x % 46 == 23 then for v = 1, 9 do px(im, x, y - v, S[1]) end; rect(im, x - 4, y - 9, 5, 1, S[1]) end
      end
      for v = 0, 9 do rect(im, 640, 117 + v, 34, 1, v == 0 and DU[3] or v == 9 and INK or v > 5 and S[1] or DU[1]) end; for u = 0, 5 do rect(im, 642 + u * 5 + (u > 2 and 2 or 0), 119, 3, 4, INK) end -- a carriage nobody moved
    end
  end
  -- the shore: houses by hand, so that everything has its place
  local A = { { -14, 46, 34 }, { 40, 48, 26 }, { 96, 48, 40 }, { 152, 44, 34 }, { 204, 46, 24 }, { 386, 44, 32 }, { 514, 38, 42 }, { 642, 44, 28 }, { 694, 42, 40 }, { 746, 50, 26 }, { 804, 44, 36 }, { 856, 48, 28 }, { 912, 44, 40 } }
  for i, a in ipairs(A) do local top = block(a[1], SHORE - 2 + i % 3, a[2], a[3], 7); clutter(a[1], top + 7, a[2], 7, C[7]) end
  do -- Hotel Meridian
    local top = block(HX8, HY8, 66, 74, 7, { cw = 8, ch = 10, ww = 3, wh = 5, d = 12, s = 9 })
    for _, v in ipairs{ 22, 52 } do rect(im, HX8, HY8 - v, 66, 1, DU[2]) end
    for i = 0, 6 do rect(im, HX8 + 2 + i * 10, top - 9, 1, 14, S[1]); line(im, HX8 + 2 + i * 10, top - 2, HX8 + 6 + i * 10, top + 5, S[1]) end
    rect(im, HX8 - 2, top - 13, 68, 15, S[1]); rect(im, HX8 - 2, top - 13, 68, 1, DU[2])
    letters(im, "MERIDIAN", HX8 + 1, top - 10, 2, DU[3], 2)
    rect(im, HX8 + 25, HY8 - 9, 16, 9, INK); rect(im, HX8 + 21, HY8 - 11, 24, 2, DU[2]) -- its door
  end
  glasshouse(im, GX8, GY8, 2, { INK, S[1], DU[2], DU[3], SE[3] }, { TE[1], TE[1], TE[2] })
  for i = -52, 52 do for j = 1, 26 do if (j + floor(noise(GX8 + i, j, 5, 31) * 3)) % 3 ~= 0 then px(im, GX8 + i, GY8 + j, abs(i) < 26 - j * 0.5 and TE[1] or S[1]) end end end
  do -- the way down to Line 4, on its quay
    local x, y = MX8, MY8
    for v = 0, 5 do rect(im, x - 34 - v, y - 8 + v, 68 + v * 2, 1, v == 0 and SE[3] or DU[2]) end; rect(im, x - 40, y - 2, 80, 5, S[1]); rect(im, x - 40, y - 2, 80, 1, DU[3])
    for v = 0, 3 do rect(im, x + 14 + v * 3, y - 2 + v * 2, 18 - v * 3, 1, DU[3]) end -- steps into the water
    rect(im, x - 15, y - 19, 24, 13, INK); rect(im, x - 16, y - 21, 26, 2, DU[3]); rect(im, x - 16, y - 19, 1, 13, DU[3]); rect(im, x + 9, y - 19, 1, 13, DU[2]); for v = 0, 3 do rect(im, x - 13 + v, y - 7 - v * 2, 20 - v * 2, 1, DU[1]) end
    rect(im, x + 15, y - 34, 1, 30, DU[3]); for v = -5, 5 do for u = -5, 5 do local d = u * u + v * v; if d < 29 then px(im, x + 15 + u, y - 37 + v, d > 18 and DU[3] or S[1]) end end end
    letters(im, "4", x + 14, y - 39, 1, DU[3], 0)
  end
  -- the first streets never came up again: only roofs
  for _, a in ipairs{ { 174, 238, 40, 8 }, { 264, 252, 34, 6 }, { 640, 246, 46, 9 }, { 728, 232, 36, 6 }, { 60, 246, 50, 10 }, { 850, 250, 44, 8 } } do
    local x, y, w, h = a[1], a[2], a[3], a[4]
    for j = 0, h do local q = j * 0.9; for i = floor(q), floor(w - q * 0.3) do px(im, x + i, y - j, j == h and SE[3] or i < q + 1 and DU[3] or (j % 3 == 0) and S[1] or DU[1]) end end
    rect(im, x + w - 12, y - h - 5, 4, 7, S[1]); rect(im, x + w - 13, y - h - 6, 6, 1, DU[3])
    for j = 1, h do if j % 3 ~= 0 then rect(im, x + floor(j * 0.8), y + j, w - j, 1, INK) end end
    rect(im, x - 3, y + 1, w + 6, 1, SE[2])
  end
  return im, log
end

if want("8") then save("8", {{"dark city", (city8())}}) end

if want("8l") then
  local base, log = city8()
  local lay = new()
  local slices, boxes, count = {}, {}, 0
  local LUM = { [INK] = 0, [S[1]] = 1, [DU[1]] = 1.2, [DU[2]] = 2, [DU[3]] = 3, [SE[1]] = 1.6, [SE[2]] = 2.2, [SE[3]] = 3.6, [TE[1]] = 1, [TE[2]] = 1.8, [M[1]] = 1, [M[2]] = 1.6 }
  local WARM = { CO[1], CO[2], CO[3], CO[4], CO[5], CO[6], GL[2] }
  local GREEN = { M[1], M[2], M[3], M[4], M[5], M[6], GL[2] }
  local set -- pixels of the light in work
  local function dot(x, y, c) if x >= 0 and x < W and y >= 0 and y < H then set[y * 1000 + x] = c end end
  local function fill(x, y, w, h, c) for j = 0, h - 1 do for i = 0, w - 1 do dot(x + i, y + j, c) end end end
  -- What stands near a lamp turns warm: the dark colour of each pixel, some steps up in the warm ramp, thinner and thinner in a dither.
  local function shine(cx, cy, rx, ry, power, ramp, down)
    for y = floor(cy - ry), ceil(cy + ry) do for x = floor(cx - rx), ceil(cx + rx) do
      local d = sqrt(((x - cx) / rx) ^ 2 + ((y - cy) / ry) ^ 2)
      if d < 1 and x >= 0 and x < W and y >= 0 and y < (down or H) and bayer(x, y) < (1 - d) * 1.5 then
        dot(x, y, (ramp or WARM)[clamp(floor(1 + (LUM[at(base, x, y)] or 3) * 0.7 + (1 - d) ^ 1.4 * power), 1, 7)])
      end
    end end
  end
  local function mirror(cx, y0, y1, w, ramp, salt) -- its reflection, broken by the water
    for y = y0, y1 do
      local t = (y - y0) / max(1, y1 - y0)
      local q = w * (0.55 + 0.45 * sin(t * pi)) * (0.6 + noise(cx, y * 3, 2, salt or 5) * 0.8)
      if noise(cx, y * 2, 2.4, (salt or 5) + 3) < 0.8 - t * 0.42 then
        local o = round((noise(cx, y * 5, 3, (salt or 5) + 7) - 0.5) * (1 + t * 3))
        for u = -floor(q), floor(q) do dot(cx + u + o, y, ramp[abs(u) < q * 0.4 and (t < 0.6 and 1 or 2) or abs(u) < q * 0.75 and 2 or 3]) end
      end
    end
  end
  local GOLD3, GREEN3 = { GL[2], GL[1], CO[4] }, { M[6], M[5], M[3] }
  local used = {}
  local function window(tx, ty) -- the free window nearest to a wish
    local best, bd
    for i, w in ipairs(log) do
      local d = (w[1] - tx) ^ 2 + (w[2] - ty) ^ 2
      if not used[i] and (not bd or d < bd) then
        local c = at(base, w[1], w[2])
        if c == at(base, w[1] + w[3] - 1, w[2] + w[4] - 1) and (c == INK or c == S[1] or c == DU[1]) and at(base, w[1] - 1, w[2]) ~= c then best, bd = i, d end
      end
    end
    used[best] = true
    return log[best]
  end
  local kinds = {}
  function kinds.win(a, r)
    local w = window(a[1], a[2])
    local cx, cy = w[1] + w[3] / 2 - 0.5, w[2] + w[4] / 2 - 0.5
    shine(cx, cy, r, r, 3.6)
    fill(w[1], w[2], w[3], w[4], GL[2])
    if w[3] > 1 then dot(w[1] + w[3] - 1, w[2] + w[4] - 1, GL[1]); if w[4] > 3 then fill(w[1], w[2], w[3], 1, SE[6]); if a.who then dot(w[1] + 1, w[2] + w[4] - 1, CO[1]); dot(w[1] + 1, w[2] + w[4] - 2, CO[1]) end end end
    if a.two then local w2 = window(w[1] + 5, w[2]); if abs(w2[2] - w[2]) < 2 and abs(w2[1] - w[1]) < 12 then fill(w2[1], w2[2], w2[3], w2[4], GL[1]) end end
    if a.wet then local f = w[6]; mirror(floor(cx), f + 1, f + (f - w[2]) + 6, w[3] * 0.5 + 1.2, GOLD3, floor(cx)) end
  end
  function kinds.lamp(a, r)
    local x, y = a[1], a[2]
    shine(x + 0.5, y + 0.5, r, r, 4.2); fill(x, y, 2, 2, GL[2]); dot(x, y, SE[6])
    if a.wet then mirror(x, a.wet, a.wet + (a.len or 16), 2.6, GOLD3, x) end
  end
  function kinds.fire(a, r)
    local x, y = a[1], a[2]
    shine(x + 1, y - 1, r * 1.25, r, 4.6)
    fill(x - 1, y + 1, 4, 1, CO[2]); fill(x - 1, y - 1, 4, 2, GL[2]); fill(x, y - 3, 2, 2, GL[2]); dot(x + 1, y - 4, GL[2]); dot(x - 1, y - 2, GL[1]); fill(x, y - 1, 2, 1, SE[6])
  end
  function kinds.far(a, r) local x, y = a[1], a[2]; shine(x, y, r, r * 0.8, 3); dot(x, y, GL[2]) end
  function kinds.metro()
    local x, y = MX8, MY8
    shine(x - 2, y - 12, 44, 30, 4.4)
    for v = 0, 11 do for u = 0, 23 do local d = sqrt(((u - 12) / 15) ^ 2 + ((v - 2) / 13) ^ 2); dot(x - 15 + u, y - 19 + v, d < 0.35 and SE[6] or d < 0.75 and GL[2] or d < 0.95 and CO[6] or GL[1]) end end
    for v = 0, 3 do fill(x - 13 + v, y - 7 - v * 2, 20 - v * 2, 1, CO[4]) end
    for v = -5, 5 do for u = -5, 5 do local d = u * u + v * v; if d < 29 then dot(x + 15 + u, y - 37 + v, d > 18 and SE[6] or TE[3]) end end end
    for j, r in ipairs(PIXFONT["4"]) do for i = 1, 3 do if r:sub(i, i) == "1" then dot(x + 13 + i, y - 40 + j, SE[6]) end end end
    for yy = y + 4, y + 44 do local t = (yy - y - 4) / 40; local q = (15 - t * 7) * (0.5 + noise(9, yy * 3, 2, 41) * 0.7); if noise(3, yy * 2, 2.2, 42) < 0.86 - t * 0.4 then local o = round((noise(7, yy * 5, 3, 43) - 0.5) * (2 + t * 7)); for u = -floor(q), floor(q) do dot(x - 3 + u + o, yy, abs(u) < q * 0.42 and (t < 0.5 and GL[2] or CO[6]) or abs(u) < q * 0.75 and GL[1] or CO[4]) end end end
  end
  function kinds.glass()
    shine(GX8, GY8 - 18, 74, 44, 3.2, GREEN, GY8 + 1)
    for y = GY8 - 46, GY8 do for x = GX8 - 52, GX8 + 52 do
      local c = at(base, x, y)
      local d = sqrt(((x - GX8) / 50) ^ 2 + ((y - GY8 + 14) / 34) ^ 2)
      if c == TE[1] or c == TE[2] then dot(x, y, pick({ GL[2], GL[2], M[6], M[6], M[5], M[4] }, 1 + step(d * 5.4 + (n2(x, y, 9, 51) - 0.5) * 2, x, y, 0.5)))
      elseif c == SE[3] or c == DU[3] then dot(x, y, d < 0.8 and GL[1] or M[5]) elseif c == DU[2] and y > GY8 - 44 then dot(x, y, M[2]) end
    end end
    for _, p in ipairs{ { -20, 8 }, { -9, 13 }, { 3, 10 }, { 14, 14 }, { 26, 7 }, { -32, 6 }, { 36, 6 } } do for a = -3, 3 do for i = 0, 5 do dot(round(GX8 + p[1] + a * i * 0.5), round(GY8 - 4 - p[2] - i * (1 - abs(a) * 0.2) + i * i * abs(a) * 0.05), M[2]) end end; for v = 0, p[2] do dot(GX8 + p[1], GY8 - 4 - v, M[1]) end end -- palms against the light
    for y = GY8 + 2, GY8 + 40 do local t = (y - GY8) / 40; for x = GX8 - 46, GX8 + 46 do local e = abs(x - GX8) / (50 - t * 26); local n = noise(x, y * 6, 9, 52) * 0.7 + noise(x, y * 9, 4, 53) * 0.3; if e < 1 and n > 0.4 + t * 0.26 + e * 0.16 then dot(x, y, n > 0.66 and e < 0.6 and M[6] or n > 0.54 and M[5] or M[4]) end end end
  end
  function kinds.sign()
    local top = HY8 - 86
    shine(HX8 + 32, top - 5, 41, 17, 3)
    for y = top - 10, top - 1 do for x = HX8 + 1, HX8 + 62 do if at(base, x, y) == DU[3] then dot(x, y, (y - top + 10) < 2 and SE[6] or GL[2]) elseif at(base, x, y) == S[1] then dot(x, y, bayer(x, y) < 0.4 and CO[3] or CO[2]) end end end
  end
  function kinds.train()
    shine(657, 121, 22, 11, 3.8)
    for u = 0, 5 do local x = 642 + u * 5 + (u > 2 and 2 or 0); fill(x, 119, 3, 4, u % 3 == 1 and GL[1] or GL[2]); if u == 4 then fill(x + 1, 121, 1, 2, CO[1]) end end
  end
  function kinds.string(a)
    for i = 0, 7 do local t = i / 7; local x, y = round(lerp(a[1], a[3], t)), round(lerp(a[2], a[4], t) + a[5] * 4 * t * (1 - t)); shine(x, y, 5, 5, 3.4) end
    for i = 0, 7 do local t = i / 7; local x, y = round(lerp(a[1], a[3], t)), round(lerp(a[2], a[4], t) + a[5] * 4 * t * (1 - t)); dot(x, y, i % 3 == 1 and RE[4] or GL[2]); dot(x, y + 1, i % 3 == 1 and RE[4] or i % 3 == 2 and TE[5] or GL[2]) end
  end
  function kinds.door() -- the hotel has guests
    local x, y = HX8 + 25, HY8 - 9
    shine(x + 8, y + 4, 19, 15, 4); fill(x, y, 16, 9, GL[2]); fill(x + 7, y, 2, 9, CO[4]); fill(x, y, 16, 2, SE[6]); fill(x - 4, y - 2, 24, 1, GL[1])
    mirror(x + 8, HY8 + 1, HY8 + 22, 8, GOLD3, 77)
  end

  local LIGHTS = { -- in the order they come on
    { "metro" },
    { "win", 404, 186, 9, wet = true, who = true }, { "win", 534, 180, 9, wet = true }, { "lamp", 747, 224, 10, wet = 233, len = 14 }, { "win", 222, 190, 9, wet = true, two = true }, { "fire", 664, 172, 11 },
    { "glass" }, { "win", 712, 180, 9, wet = true, who = true }, { "win", 170, 184, 9, wet = true }, { "door" }, { "string", 392, 124, 436, 121, 5 }, { "win", 768, 192, 9, wet = true },
    { "win", 418, 172, 7 }, { "sign" }, { "win", 508, 158, 7, two = true }, { "win", 246, 154, 7 }, { "train" }, { "win", 602, 150, 8, who = true }, { "lamp", 196, 229, 9, wet = 240, len = 12 },
    { "win", 700, 142, 7 }, { "win", 398, 146, 6 }, { "fire", 738, 126, 8 }, { "win", 180, 146, 6 }, { "win", 776, 150, 7, two = true }, { "win", 576, 166, 8 }, { "win", 530, 134, 6 }, { "win", 332, 134, 6 }, { "win", 120, 180, 8, wet = true }, { "win", 822, 184, 8, wet = true },
    { "win", 266, 128, 5 }, { "win", 447, 116, 5 }, { "win", 682, 70, 5 }, { "win", 218, 84, 5 }, { "win", 364, 114, 4 }, { "win", 496, 112, 4 }, { "win", 842, 118, 5 }, { "win", 746, 98, 5 }, { "win", 62, 150, 7 }, { "win", 880, 150, 7 },
    { "far", 306, 104, 4 }, { "far", 410, 99, 4 }, { "far", 540, 100, 4 }, { "far", 700, 99, 4 }, { "far", 170, 101, 4 }, { "far", 476, 90, 4 } }
  for n, q in ipairs(LIGHTS) do
    local r, box = q[1] ~= "string" and q[4] or 9
    local start = {}; for k, v in pairs(used) do start[k] = v end
    while r >= 2 do -- smaller until it keeps clear of the others
      used = {}; for k, v in pairs(start) do used[k] = v end
      set = {}
      kinds[q[1]]({ q[2], q[3], q[4], q[5], q[6], wet = q.wet, len = q.len, who = q.who, two = q.two }, r)
      local x0, y0, x1, y1 = 9999, 9999, -1, -1
      for i in pairs(set) do local x, y = i % 1000, i // 1000; x0, x1, y0, y1 = min(x0, x), max(x1, x), min(y0, y), max(y1, y) end
      box = { x0, y0, x1 - x0 + 1, y1 - y0 + 1 }
      local hit
      for i, b in ipairs(boxes) do if x0 < b[1] + b[3] and b[1] < x0 + box[3] and y0 < b[2] + b[4] and b[2] < y0 + box[4] then hit = i end end
      if not hit then break end
      if r < 3 or not q[4] then print("light " .. (n - 1) .. " " .. q[1] .. " meets light " .. (hit - 1)); break end
      r = r - 1
    end
    for i, c in pairs(set) do px(lay, i % 1000, i // 1000, c) end
    boxes[n] = box; slices[string.format("light%02d", n - 1)] = box; count = count + 1
  end
  save("8l", {{"lights", lay}}, slices)
end

if want("8f") then
  -- the gallery of the harbour light. Her place is empty, the chair is folded
  local im = new()
  local NIGHT = { amb = 0.12, sun = { -0.25, -1, 0.34, 0.62 } }
  local IRON = { c = { INK, INK, S[1], DU[1], DU[2], DU[3], SE[3] }, w = { INK, S[1] } }
  local BRASSD = { c = { INK, CO[1], CO[2], CO[3], CO[4], CO[5] }, w = { INK, CO[1] } }
  local WOODD = { c = { INK, CO[1], RU[1], CO[2], CO[3], CO[4] }, w = { INK, CO[1] } }
  local WOOL = { c = { INK, RE[1], RE[1], RE[2], RE[2], RE[3] }, w = { INK, RE[1] } }
  local function top(x) return 266 - 24 * ((x - 470) / 320) ^ 2 end
  local q
  L.seed(88)
  -- bars, then the rail over them
  for i = -36, 36 do
    local x = 470 + i * 13.4 + i * abs(i) * 0.02
    if i % 6 ~= 3 and i % 6 ~= -3 then
      local x0 = round(x)
      rect(im, x0, round(top(x)), 2, H, INK); rect(im, x0, round(top(x)) + 5, 1, 40, DU[1])
    end
  end
  for i = -7, 6 do local n = i * 6 + 3; local x = round(470 + n * 13.4 + n * abs(n) * 0.02); local y = round(top(x)); q = part(); tube(q, x, y - 3, x, H + 6, 3, 3.6, IRON); light(im, q, NIGHT); q = part(); ball(q, x, y - 6, 4.4, IRON); light(im, q, NIGHT) end
  for x = 0, W - 1 do
    local y = round(top(x))
    local wear = noise(x, 1, 11, 81)
    px(im, x, y - 3, INK); px(im, x, y - 2, wear > 0.7 and SE[3] or wear < 0.2 and DU[2] or DU[3]); px(im, x, y - 1, DU[2]); px(im, x, y, DU[1]); px(im, x, y + 1, S[1]); px(im, x, y + 2, INK); px(im, x, y + 3, INK)
    px(im, x, y + 13, DU[1]); px(im, x, y + 14, INK); px(im, x, y + 15, INK)
  end

  do -- the telescope, turned to the city
    q = part(); tube(q, 238, 240, 236, H, 4, 5, IRON); light(im, q, NIGHT) -- its column
    for _, a in ipairs{ { 1, 0 }, { -1, 0 } } do q = part(); tube(q, 237 + a[1] * 3, 300, 237 + a[1] * 26, H + 4, 3, 3, IRON); light(im, q, NIGHT) end
    q = part(); tube(q, 238, 238, 238, 231, 6.4, 5, BRASSD); light(im, q, NIGHT); q = part(); ball(q, 238, 226, 7, BRASSD); light(im, q, NIGHT)
    local function T(t, s) return 192 + 98 * t + s * 0.29, 240 - 28.4 * t + s * 0.96 end
    local function seg(t0, t1, r0, r1, m, o) local ax, ay = T(t0, 0); local bx, by = T(t1, 0); q = part(); tube(q, ax, ay, bx, by, r0, r1, m, o); light(im, q, NIGHT) end
    seg(0.02, 0.12, 3, 3, IRON); seg(0.1, 0.34, 4.2, 4.2, BRASSD); seg(0.3, 0.64, 5.6, 5.8, { c = { INK, S[1], TE[1], TE[1], TE[2], TE[3] }, w = { INK } }); seg(0.62, 0.95, 7.2, 7.4, BRASSD); seg(0.93, 0.99, 8.6, 8.6, BRASSD); seg(0.3, 0.32, 6.2, 6.2, BRASSD); seg(0.6, 0.62, 7.6, 7.6, BRASSD)
    local cx, cy = T(1.01, 0) -- the glass has the sky in it
    for y = -9, 9 do for x = -4, 4 do local u, v = x * 0.96 + y * 0.28, -x * 0.28 + y * 0.96; local d = (u / 2.6) ^ 2 + (v / 8) ^ 2; if d < 1 then px(im, round(cx + x), round(cy + y), v < -2 and SE[4] or v < 2 and DU[3] or DU[2]) end end end
    q = part(); local ax, ay = T(0.44, -10); local bx, by = T(0.66, -11); tube(q, ax, ay, bx, by, 1.8, 2, BRASSD); light(im, q, NIGHT) -- finder
    q = part(); tube(q, 244, 234, 254, 244, 1.5, 1.5, BRASSD); ball(q, 255, 245, 2.8, BRASSD); light(im, q, NIGHT)
  end

  do -- a blanket over the rail, where she used to lean
    local pts = curve{ { 606, 254, true }, { 640, 250 }, { 664, 247, true }, { 667, 270 }, { 664, 306, true }, { 650, 311 }, { 634, 308 }, { 620, 313 }, { 604, 309, true }, { 603, 282 } }
    q = part(); blob(q, pts, WOOL, { r = 5, h = 4, fn = function(x, y) local band = (y - 246 - (x - 606) * -0.1) % 20; return band > 13 and band < 16 and { c = { INK, CO[1], CO[2], CO[3], CO[4], CO[5] }, w = { INK } } or band > 10 and band < 12 and { c = { INK, TE[1], TE[1], TE[2], TE[2], TE[3] }, w = { INK } } or nil, sin(x * 0.36 + sin(y * 0.05) * 1.2) * 0.13 + 0.03, 0 end }); light(im, q, NIGHT)
    for x = 604, 664, 3 do rect(im, x, 308 + (x % 2), 1, 5, RE[1]) end
    -- her cup stands on the rail
    q = part(); box(q, 586, 244, 9, 10, { c = { S[1], DU[2], SE[3], SE[4], SE[5] }, w = { INK } }, { b = 2 }); light(im, q, NIGHT); rect(im, 582, 246, 3, 1, SE[3]); rect(im, 582, 246, 1, 6, DU[3]); rect(im, 582, 251, 3, 1, DU[2])
  end

  do -- her chair, turned to the city
    local function bar(x0, y0, x1, y1, r, k) q = part(); tube(q, x0, y0, x1, y1, r, r, WOODD, { k = k }); light(im, q, NIGHT) end
    bar(716, 262, 718, 332, 2.2, -0.16); bar(757, 258, 757, 326, 2.2, -0.16) -- far legs
    q = part(); blob(q, { { 705, 274, true }, { 746, 269, true }, { 760, 256, true }, { 716, 260, true } }, { c = { CO[1], RU[1], CO[2], CO[3], CO[4], CO[5] }, w = { INK } }, { r = 2, h = 1.4, k = -0.22 }); light(im, q, NIGHT) -- seat
    for i = 0, 3 do local t = (i + 1) / 5; bar(lerp(700, 740, t) + 1, lerp(219, 214, t), lerp(705, 745, t), lerp(272, 267, t), 1.2, 0.04) end
    q = part(); blob(q, { { 704, 272, true }, { 747, 267, true }, { 747, 272, true }, { 704, 278, true } }, WOODD, { r = 2, h = 1.6 }); light(im, q, NIGHT)
    bar(698, 216, 707, 354, 2.6, 0.04); bar(740, 211, 748, 348, 2.6, 0.04)
    q = part(); blob(q, curve{ { 692, 219, true }, { 694, 211 }, { 706, 206 }, { 720, 203 }, { 734, 202.6 }, { 744, 205 }, { 747, 212, true }, { 735, 212 }, { 720, 213.6 }, { 706, 216.6 } }, WOODD, { r = 4, h = 3.4, k = 0.08 }); light(im, q, NIGHT)
    bar(706, 306, 747, 301, 1.5, -0.1)
  end
  -- grass and a small birch have found the gutter
  for _, t in ipairs{ { 384, 268, 11 }, { 392, 268, 8 }, { 540, 266, 9 } } do grass(im, t[1], t[2] - 3, t[3], { INK, INK, S[1], DU[2], DU[3] }, 2, 5) end
  save("8f", {{"gallery", im}})
end

-- 9. THE BOAT --------------------------------------------------------------------------------------------------------------------
-- Early, white mist, no horizon. A lamp on a bow, a lamp in a doorway, and the sun between them.
local SX9, SY9 = 532, 104 -- the sun
local WL9 = 212 -- water at the boat
local LUMA = {}
for _, r in pairs(R) do for _, c in ipairs(r) do LUMA[c] = (app.pixelColor.rgbaR(c) * 3 + app.pixelColor.rgbaG(c) * 6 + app.pixelColor.rgbaB(c)) / 2550 end end
LUMA[INK] = 0.05
local function misty(c, up) -- a colour as the still water gives it back
  local l = (LUMA[c] or 0.5) + (up or 0)
  return l < 0.17 and SE[2] or l < 0.3 and SE[3] or l < 0.48 and S[6] or l < 0.62 and SE[4] or l < 0.8 and SE[5] or SE[6]
end
if want("9") then
  local im = new()
  L.seed(9)
  local AIR = { GL[2], SE[6], SE[6], SE[5], SE[5], S[7], SE[4], S[6], SE[3], SE[2], S[4] }
  local HZ = 158
  for y = 0, H - 1 do for x = 0, W - 1 do
    local n = noise(x, y * 5, 170, 1) * 0.5 + noise(x, y * 6, 66, 2) * 0.32 + noise(x, y * 7, 24, 3) * 0.18
    local v
    if y <= HZ then
      local d = sqrt(((x - SX9) / 1.9) ^ 2 + (y - SY9) ^ 2)
      v = 0.75 + d / 58 + (n - 0.5) * 1.7 - max(0, 1 - (HZ - y) / 34) * 0.9
    else
      local w = y - HZ
      local path = max(0, 1 - abs(x - SX9) / (26 + w * 0.5)) -- the sun on the water
      v = 1.7 + w / 26 + abs(x - SX9) / 420 + (n - 0.5) * 1.5 - path * 1.5 * (noise(x, y * 9, 20, 5) > 0.42 and 1 or 0.3) + max(0, y - 262) / 22
    end
    px(im, x, y, pick(AIR, 1 + step(v, x, y, 0.75)))
  end end
  for v = -15, 15 do for u = -15, 15 do if u * u + v * v < 212 then px(im, SX9 + u, SY9 + v, GL[2]) end end end
  -- the far city, one tone, its feet in the mist
  local function ghost(x, w, h, c, foot, o)
    o = o or {}
    local c2 = c == SE[5] and SE[6] or c == S[7] and SE[5] or S[7]
    local style = o.style or irnd(1, 5)
    for i = 0, w - 1 do
      local k = o.ruin and floor(noise(i, x, 4, 12) * h * 0.3 + (o.ruin > 0 and i / w or 1 - i / w) * h * 0.4) or 0
      if not o.ruin then
        if style == 1 then k = -floor(min(i, w - 1 - i) * 0.7) -- gable
        elseif style == 2 then k = (i > w * 0.25 and i < w * 0.7) and -5 or 0
        elseif style == 3 then k = (i == 3 or i == 4 or i == w - 5) and -4 or 0
        elseif style == 4 then k = (i > 1 and i < w - 2) and -3 or 0 end
      end
      for j = k, h do
        local fade = clamp((j - h * 0.45) / (h * 0.55), 0, 1) -- gone below
        local win = j > 2 and i > 1 and i < w - 2 and (i - 2) % 4 < 2 and (j - 3) % 6 < 3
        if bayer(x + i, foot - h + j) > fade * 1.1 - 0.06 then px(im, x + i, foot - h + j, win and noise(i // 4, j // 6, 1, floor(x) + 9) > 0.3 and c2 or c) end
      end
    end
  end
  local x = -10
  while x < W do local w = irnd(9, 24); local h = irnd(9, 26) + floor(noise(x, 3, 90, 13) * 16); if rnd() > 0.14 and abs(x + w / 2 - SX9) > 40 then ghost(x, w, h, abs(x - SX9) < 190 and SE[5] or S[7], HZ + irnd(-4, 2)) end; x = x + w + irnd(0, 7) end
  for _, t in ipairs{ { 404, 7, 40 }, { 646, 8, 46 } } do for j = 0, t[3] do local w = j < 18 and j / 18 * t[2] / 2 or t[2] / 2; for i = -floor(w), floor(w) do if bayer(t[1] + i, HZ - t[3] + j) > clamp((j - 22) / 22, 0, 1) then px(im, t[1] + i, HZ - t[3] + j, SE[5]) end end end end -- spires
  ghost(286, 20, 84, S[7], HZ, { ruin = 1 }); ghost(690, 26, 92, S[7], HZ, { ruin = -1 }); ghost(60, 28, 104, S[7], HZ, { ruin = 1 }); ghost(860, 30, 96, S[7], HZ, { ruin = -1 })
  x = -20
  while x < W do local w = irnd(16, 34); local h = irnd(12, 24); if rnd() > 0.36 and abs(x + w / 2 - SX9) > 120 then ghost(x, w, h, SE[4], HZ + 5 + irnd(-1, 2)); if rnd() > 0.45 then local a, b = x + 2 + irnd(0, (w - 5) // 4) * 4, HZ + 5 - h + 3 + irnd(0, 1) * 6; rect(im, a, b, 2, 3, GL[2]) end end; x = x + w + irnd(4, 36) end
  do -- the harbour light, where she comes from. She has left it burning
    local lx, ly = 206, HZ + 4
    for j = 0, 92 do local w = 4 + j * 0.055; local fade = clamp((j - 52) / 40, 0, 1); for i = -floor(w), floor(w) do local xx, yy = lx + i, ly - 92 + j; if bayer(xx, yy) > fade * 1.05 - 0.05 then px(im, xx, yy, (j // 15) % 2 == 0 and (i > w * 0.3 and SE[4] or S[7]) or (i > w * 0.3 and S[6] or SE[4])) end end end
    rect(im, lx - 7, ly - 94, 15, 2, S[6]); for i = -7, 7, 2 do rect(im, lx + i, ly - 98, 1, 4, SE[4]) end; rect(im, lx - 7, ly - 99, 15, 1, SE[4])
    rect(im, lx - 4, ly - 105, 9, 11, SE[4]); rect(im, lx - 3, ly - 104, 7, 9, GL[2]); rect(im, lx - 1, ly - 102, 3, 5, SE[6]); for j = 0, 4 do rect(im, lx - 5 + j, ly - 106 - j, 11 - j * 2, 1, S[6]) end; rect(im, lx, ly - 114, 1, 4, S[6])
    for v = -14, 14 do for u = -20, 20 do local d = sqrt((u / 20) ^ 2 + (v / 14) ^ 2); if d < 1 and d > 0.3 and bayer(lx + u, ly - 100 + v) > 0.42 + d * 0.6 then px(im, lx + u, ly - 100 + v, GL[2]) end end end
  end
  -- veils in front of it
  for _, b in ipairs{ { 150, HZ - 12, 5, 61 }, { 420, HZ - 4, 6, 63 }, { 700, HZ - 16, 5, 65 }, { 520, HZ + 8, 5, 67 }, { 260, HZ + 12, 4, 69 }, { 830, HZ + 6, 6, 71 } } do for xx = b[1] - 190, b[1] + 190 do
    local q = 1 - ((xx - b[1]) / 190) ^ 2
    local h = b[3] * q * (0.4 + n2(xx, b[4], 60, b[4]) * 1.2)
    for j = -floor(h), floor(h) do local e = abs(j) / max(0.5, h); if bayer(xx, b[2] + j) > e * 1.1 - 0.1 then px(im, xx, b[2] + j + floor(noise(xx, b[4], 70, b[4] + 1) * 6), abs(xx - SX9) < 210 and SE[6] or SE[5]) end end
  end end

  -- the boat. All of it goes on its own sheet first, so that the water can give it back
  local b = new()
  local EL = { amb = 0.2, sun = { 0.5, -0.8, 0.42, 0.5 }, lamps = { { 470, 164, 16, 96, 0.85 } }, rim = { { 1, 0, 0.12, true }, { 0, -1, 0.1, true } } }
  local WOOL = { c = { DU[1], DU[2], DU[3], SE[2], SE[3], SE[4] }, w = { DU[1], DU[2], DU[3], S[6], CO[6], GL[2] } }
  local FACE = { c = { CO[3], RU[4], CO[5], CO[6] }, w = { CO[3], RU[4], RU[5], CO[6], GL[2] } }
  local q
  do -- a chair tied to the stern
    local function bar(x0, y0, x1, y1, r, k) q = part(); tube(q, x0, y0, x1, y1, r, r, MAT.wood, { k = (k or 0) + 0.1 }); light(b, q, EL) end
    bar(343, 180, 345, 202, 1.5, -0.1); bar(328, 182, 328, 203, 1.5, -0.1)
    q = part(); blob(q, { { 323, 183, true }, { 345, 180, true }, { 347, 183, true }, { 325, 187, true } }, MAT.wood, { r = 2, h = 1.6, k = 0.2 }); light(b, q, EL)
    for i = 0, 2 do bar(320 + i * 5, 158 - i * 0.6, 325 + i * 5, 182 - i * 0.6, 0.8, 0.05) end
    bar(316, 156, 324, 203, 1.7, 0.05); bar(332, 154, 339, 182, 1.6, 0)
    q = part(); blob(q, curve{ { 312, 158, true }, { 314, 152 }, { 324, 149 }, { 334, 150 }, { 336, 155, true }, { 324, 156 } }, MAT.wood, { r = 3, h = 3, k = 0.2 }); light(b, q, EL)
  end
  do -- what she takes along: a suitcase, the telescope in a bag
    q = part()
    local function seg(t0, t1, r, m, k) tube(q, lerp(363, 341, t0), lerp(192, 142, t0), lerp(363, 341, t1), lerp(192, 142, t1), r, r, m, { k = k or 0.06 }) end
    seg(0, 0.4, 2, MAT.brass); seg(0.34, 0.68, 2.8, MAT.teal, 0.1); seg(0.66, 0.95, 3.7, MAT.brass); seg(0.33, 0.35, 2.9, MAT.brass, 0.2); seg(0.66, 0.68, 3.9, MAT.brass, 0.24); seg(0.94, 0.96, 4.3, MAT.brass, 0.3)
    light(b, q, EL)
    for v = -7, 7 do for u = -7, 7 do -- its big lens
      local p1, p2 = u * 0.915 - v * 0.4, -u * 0.4 - v * 0.915
      local d = (p1 / 5.4) ^ 2 + (p2 / 2.6) ^ 2
      if d < 1 then px(b, 340 + u, 139 + v, d > 0.56 and INK or p1 < 0 and SE[6] or SE[4]) end
    end end
    q = part(); blob(q, curve{ { 351, 200, true }, { 350, 184 }, { 355, 176 }, { 363, 176 }, { 368, 184 }, { 367, 200, true } }, MAT.moss, { r = 5, h = 4, k = 0.1 }); light(b, q, EL)
    q = part(); box(q, 362, 183, 27, 19, MAT.leather, { b = 2, k = 0.08, fn = function(u, v) if u == 6 or u == 7 or u == 19 or u == 20 then return MAT.brass, -0.1, 0.8 end if v == 5 then return nil, -0.2, -0.6 end end }); light(b, q, EL)
    q = part(); tube(q, 371, 181, 379, 181, 1.5, 1.5, MAT.leather); light(b, q, EL)
  end
  do -- Ada
    local p = body(b, 407, 214, 1.3, 1, EL)
    p.shape({ { -9.6, 6, true }, { -11.6, 14 }, { -10.8, 24 }, { -7, 31.6 }, { -1.4, 34.6 }, { 4, 33.6 }, { 8.4, 28 }, { 10.4, 18 }, { 15, 14.6 }, { 19, 8, true } }, WOOL, { r = 9, h = 7, fn = function(u, v) if abs(u - 3.6 + v * 0.06) < 0.5 and v < 31 then return nil, -0.2, 0 end return nil, 0, sin(u * 0.7 - v * 0.34) * 0.5 end })
    p.shape({ { 2, 17.6 }, { 9, 19 }, { 17, 16.6 }, { 21.6, 11 }, { 22, 4, true }, { 4, 4, true } }, MAT.red, { r = 6, h = 5, fn = function(u, v) local e = (u * 0.5 - v + 40) % 7; return e > 4.4 and e < 5.8 and MAT.teal or e > 6 and MAT.coat or nil, 0, sin(u * 0.9 + v * 0.5) * 0.4 end }) -- the blanket
    do -- white hair pinned up, spectacles
      local WHITE = { c = { S[6], SE[4], SE[5], SE[5], SE[6], SE[6] }, w = { S[7], CO[6], SE[5], SE[6], SE[6] } }
      p.shape({ { -7.6, 41 }, { -8.6, 44.4 }, { -6.6, 48 }, { -3, 47.6 }, { -2.4, 43 }, { -4.6, 40.4 } }, WHITE, { r = 3, h = 3, fn = function(u, v) return nil, 0, sin(sqrt((u + 5.4) ^ 2 + (v - 44) ^ 2) * 2.2) * 0.7 end })
      p.head(1.8, 34, -4, FACE, WHITE, "none", { size = 1.1, eye = false })
      p.shape({ { 6.2, 46.2 }, { 5.4, 44.4, true }, { 2.6, 44 }, { 1.4, 41.6 }, { 1.2, 38.6, true }, { -0.6, 36.4 }, { -3.4, 36.2 }, { -5, 39.6 }, { -4.8, 44 }, { -1.8, 47.4 }, { 2.8, 48.2 } }, WHITE, { r = 4, h = 3, fn = function(u, v) return nil, 0, sin(u * 0.9 + v * 1.7) * 0.5 end })
      line(b, round(p.X(-9)), round(p.Y(47.6)), round(p.X(-3)), round(p.Y(42.6)), INK); px(b, round(p.X(-9)), round(p.Y(47.6)), RE[3])
      local gx, gy = round(p.X(5.2)), round(p.Y(41))
      line(b, round(p.X(1.2)), gy, gx - 1, gy, INK); for v = -2, 2 do for u = -2, 2 do local d = u * u + v * v; if d < 6 and d > 2 then px(b, gx + u, gy + v, INK) elseif d <= 2 then px(b, gx + u, gy + v, u + v < 0 and SE[6] or SE[5]) end end end
      px(b, gx + 1, gy, INK)
    end
    p.limb({ { -4.6, 35, 3 }, { 1.6, 33.4, 3.2 }, { 5.4, 32.6, 2.8 } }, { c = { CO[3], CO[4], GL[1], CO[6] }, w = { CO[4], GL[1], CO[6], GL[2] } }, { k = 0.1 }) -- shawl
    p.limb({ { 1, 29.6, 3.8 }, { 9.6, 25, 3.3 }, { 15.4, 32, 2.7 } }, WOOL)
    q = part() -- she waves
    local hx, hy = round(p.X(16)), round(p.Y(34))
    for j, r in ipairs{ "..1.1...", ".11.1.1.", ".11.111.", ".111111.", "1111111.", "1.11111.", "..1111..", "..111..." } do for i = 1, #r do if r:sub(i, i) == "1" then put(q, hx - 4 + i, hy - 8 + j, 2 + (4 - abs(i - 4)) * 0.3, FACE, 0.12) end end end
    light(b, q, EL)
  end
  do -- hull
    local up = curve({ { 308, 193 }, { 330, 199 }, { 370, 203.4 }, { 410, 203 }, { 446, 198 }, { 476, 188 } }, true, 8)
    local pts = {}
    for _, v in ipairs(up) do pts[#pts+1] = v end
    for _, v in ipairs(curve({ { 476, 188 }, { 471, 200 }, { 458, WL9 + 2 }, { 420, WL9 + 5 }, { 360, WL9 + 5 }, { 326, WL9 + 3 }, { 314, 204 }, { 308, 193 } }, true, 6)) do pts[#pts+1] = v end
    q = part(); blob(q, pts, MAT.teal, { r = 9, h = 6, k = 0.12, fn = function(x, y)
      local top = 1e9; for i = 1, #up - 1 do if x >= up[i][1] and x <= up[i+1][1] then top = lerp(up[i][2], up[i+1][2], (x - up[i][1]) / max(0.1, up[i+1][1] - up[i][1])) end end
      local d = y - top
      if d < 2.6 then return MAT.wood, 0.34, 1 elseif d < 3.6 then return nil, -0.3, 0 end
      if d > 7 and d < 8 or d > 11.4 and d < 12.4 then return nil, -0.16, -0.4 end
      if y > WL9 + 1 then return MAT.moss, -0.1, 0 end
      if n2(x, y * 3, 12, 91) > 0.68 then return MAT.coat, 0.1, 0 end
    end }); light(b, q, EL)
    letters(b, "ADA", 442, 203, 1, SE[6], 1)
    for i = 0, 5 do px(b, 318 + i, 190 + i // 2, CO[5]) end; line(b, 325, 186, 330, 201, CO[5]); line(b, 326, 186, 331, 201, CO[4]); line(b, 340, 184, 334, 202, CO[5]) -- ropes
  end
  do -- one oar in the water, the other shipped
    q = part(); tube(q, 420, 194, 392, 222, 1.3, 1.3, MAT.wood, { k = 0.2 }); tube(q, 392, 222, 386, 228, 2.6, 2.4, MAT.wood, { k = 0.24 }); light(b, q, EL)
    rect(b, 416, 197, 4, 4, INK); rect(b, 417, 198, 2, 2, SE[4])
  end
  do -- the lamp on the bow
    q = part(); tube(q, 466, 192, 470, 158, 1.3, 1.2, MAT.wood, { k = 0.1 }); tube(q, 470, 158, 478, 153, 1.2, 1.2, MAT.wood, { k = 0.1 }); light(b, q, EL)
    rect(b, 477, 154, 1, 3, INK); rect(b, 475, 157, 5, 1, INK); rect(b, 473, 158, 9, 2, S[3]); rect(b, 473, 158, 9, 1, INK); rect(b, 473, 160, 9, 9, INK); rect(b, 474, 160, 7, 9, GL[2]); rect(b, 476, 162, 3, 5, SE[6]); rect(b, 472, 169, 11, 2, INK); rect(b, 474, 169, 7, 1, S[4])
  end
  -- mirrored
  for y = 0, WL9 do for x = 290, 500 do
    local c = at(b, x, WL9 + 3 - y)
    local yy = WL9 + 4 + y
    if c ~= 0 and y > 0 then
      local wob = round((noise(7, yy * 2.6, 5, 95) - 0.5) * (1 + y * 0.12))
      local gap = noise(x * 0.12, yy * 2.2, 4, 96) < 0.14 + y * 0.0058
      if not gap then px(im, x + wob, yy, c == GL[2] and GL[2] or misty(c, 0.08 + y * 0.002)) end
    end
  end end
  -- her wake, and rings round the oar
  for i = 0, 2 do for x = 190 + i * 26, 318 - i * 6 do local t = (318 - x) / 130; local y = WL9 + 3 + round(i * 5 * (0.4 + t) + t * 4 + sin(x / 9 + i) * 0.7); if noise(x, i, 9, 97) > 0.36 + t * 0.2 then px(im, x, y, SE[6]); px(im, x, y + 1, SE[4]) end end end
  for r = 6, 18, 6 do for a = 0, 360, 4 do local t = rad(a); if noise(a, r, 30, 98) > 0.4 then px(im, round(387 + cos(t) * r * 1.5), round(229 + sin(t) * r * 0.3), r == 12 and SE[4] or SE[6]) end end end
  for v = -20, 20 do for u = -22, 22 do -- glow of the lamp in the mist
    local d = sqrt((u / 22) ^ 2 + (v / 20) ^ 2)
    if d < 1 and bayer(477 + u, 164 + v) > 0.3 + d * 0.66 then px(im, 477 + u, 164 + v, GL[2]) end
  end end
  for x = 471, 484 do for y = WL9 + 5, WL9 + 58 do if noise(x * 0.3, y * 2.2, 3, 99) > 0.42 + (y - WL9) / 160 and abs(x - 477.5) < 5 - (y - WL9) / 22 + 2 then px(im, x, y, (y - WL9) < 34 and GL[2] or CO[6]) end end end
  im:drawImage(b, Point(0, 0))
  save("9", {{"mist", im}})
end

if want("9f") then
  local im = new()
  L.seed(99)
  local WL = 250 -- water at the front wall
  local STONE = { INK, S[2], S[3], S[4], S[5], S[6], S[7], SE[5] }
  local MOSSY = { INK, M[1], M[2], M[3], M[4], M[5] }
  local function wash(x, y, ramp, v, soft) px(im, x, y, ramp[clamp(1 + step(v * #ramp, x, y, soft or 0.3), 1, #ramp)]) end
  local function top9(x) -- the steps come down to the left
    if x >= 704 then return 194 elseif x < 594 then return nil end
    return 194 + ceil((704 - x) / 22) * 10
  end
  for x = 594, W - 1 do
    local t = top9(x)
    local prev = top9(x - 1)
    for y = t, WL + 1 do
      local d = y - t
      local v
      if d < 5 then v = 0.86 - d * 0.03 + (n2(x, y * 3, 14, 11) - 0.5) * 0.3 -- worn treads, wet
      else
        local row = (y - 194) // 10
        local bx = (x + row * 13) % 32
        v = 0.54 - (y - 194) / 220 + (noise((x + row * 13) // 32, row, 1, 12) - 0.5) * 0.12 + (n2(x, y, 18, 13) - 0.5) * 0.2
        if (y - 194) % 10 == 0 or bx == 0 then v = v - 0.16 end
        if d < 7 then v = v - 0.14 end
      end
      if x > 704 and d >= 5 and d < 7 then v = 0.1 end
      local green = y > 238 - n2(x, 1, 20, 14) * 14 and d >= 5
      if y > 246 then v = v - 0.12 end
      wash(x, y, green and MOSSY or STONE, v)
    end
    if prev ~= t then for y = t, min(WL, t + 10) do px(im, x, y, y < t + 1 and SE[5] or S[2]) end end
    px(im, x, t, noise(x, 3, 9, 15) > 0.3 and SE[6] or SE[5])
    px(im, x, WL + 2, SE[6])
  end
  for x = 573, 593 do for y = 244, 249 do if bayer(x, y) < 0.34 then px(im, x, y, S[6]) end end end -- one more step under the water
  -- what the water shows of it
  for x = 588, W - 1 do local t = top9(max(594, x)); for y = WL + 3, H - 1 do
    local yy = 2 * WL + 4 - y
    if yy >= t and noise(x * 0.3, y * 2.2, 4, 16) > 0.2 + (y - WL) * 0.004 then px(im, x + round((noise(x * 0.1, y * 3, 5, 17) - 0.5) * 3), y, yy < t + 5 and S[6] or (y - WL) % 7 < 2 and S[4] or S[3]) end
  end end

  local HOME = { amb = 0.24, sun = { -0.7, -0.7, 0.5, 0.5 }, lamps = { { 772, 168, 24, 120, 0.8 } } }
  local q
  do -- the way down to the platform: its lamps are on
    local x, y = 742, 194
    for v = -6, 70 do for u = 0, 90 do
      local d = sqrt(((u - 40) / 50) ^ 2 + ((v - 52) / 46) ^ 2)
      px(im, x + u, y - 70 + v, pick({ SE[6], GL[2], GL[2], CO[6], GL[1], CO[4], CO[3] }, 1 + step(d * 5.4, x + u, y + v, 0.7)))
    end end
    for v = 0, 68, 7 do for u = 0, 90 do if (u + (v // 7 % 2) * 6) % 12 == 0 then rect(im, x + u, y - 70 + v, 1, 7, CO[5]) end; if v > 21 then px(im, x + u, y - 70 + v, CO[5]) end end end -- tiles
    rect(im, x + 40, y - 76, 1, 14, CO[3]); for v = 0, 5 do rect(im, x + 40 - v - 2, y - 62 + v, v * 2 + 5, 1, v == 5 and TE[5] or TE[3]) end; rect(im, x + 35, y - 56, 11, 3, SE[6]) -- lamp
    rect(im, x + 4, y - 2, 87, 2, CO[3])
    do -- somebody could not wait inside
      local DARK = { amb = 0.34, sun = { -0.8, -0.5, 0.5, 0.5 }, lamps = { { x + 42, y - 50, 14, 110, 0.7 } }, rim = { { 1, 0, 0.2, true }, { 0, -1, 0.16, true } } }
      local SKIN = { c = { CO[2], CO[3], RU[4], CO[5] }, w = { CO[3], RU[4], CO[5], CO[6], GL[2] } }
      local COATY, BOOTS, LEGS, HAIR = { c = { CO[2], CO[3], CO[4], GL[1] }, w = { CO[4], GL[1], CO[6], GL[2] } }, MAT.red, MAT.cloth, { c = { CO[1], CO[2], CO[3] }, w = { CO[1], CO[2], RU[3], CO[5] } }
      local c = body(im, x + 22, y, 1.28, -1, DARK)
      c.limb({ { -1.8, 11, 2 }, { -2, 6, 1.9 } }, LEGS); c.limb({ { -2.2, 6.6, 2.3 }, { -2.4, 2, 2.4 }, { 1, 1.8, 2 } }, BOOTS); c.limb({ { 1.8, 11, 2 }, { 2.2, 6, 1.9 } }, LEGS); c.limb({ { 2.2, 6.6, 2.3 }, { 2.2, 2, 2.4 }, { 5.8, 1.8, 2 } }, BOOTS)
      c.shape({ { -3.4, 23.4 }, { -5.2, 17 }, { -7, 9.4, true }, { 0, 8.4 }, { 7, 9.6, true }, { 5, 17 }, { 3.6, 23.4 }, { 0, 24.8 } }, COATY, { r = 5, h = 4 })
      c.limb({ { -3.4, 27, 1.7 }, { -5.2, 22.6, 1.6 }, { -5, 18.8, 1.2 } }, HAIR); c.head(0.4, 23.4, 4, SKIN, MAT.red, "cap", { size = 0.9 })
      c.arm(1.4, 20.6, 10.8, 20.6, -1, COATY, SKIN, { l = 6, r = 2.5, hand = 1.6 }) -- a hand on the frame
      c.arm(-1.4, 20.6, -7, 15, 1, COATY, SKIN, { l = 5, r = 2.4, hand = 1 })
      rabbit(im, x + 32, y - 22, 1, CO[3], SE[5], TE[4])
    end
    q = part(); box(q, x - 6, y - 78, 9, 78, MAT.dark, { b = 3, k = 0.1 }); box(q, x + 88, y - 78, 9, 78, MAT.dark, { b = 3, k = 0.1 }); light(im, q, HOME)
    q = part(); box(q, x - 12, y - 90, 116, 15, MAT.dark, { b = 3, k = 0.12 }); light(im, q, HOME)
    q = part(); box(q, x - 15, y - 94, 122, 5, MAT.dark, { b = 2, k = 0.3 }); light(im, q, HOME)
    rect(im, x - 4, y - 87, 100, 9, TE[2]); rect(im, x - 4, y - 87, 100, 1, TE[4]); letters(im, "LINE 4", x + 8, y - 85, 1, SE[6], 1)
    for u = 0, 100, 1 do strand(im, x - 12 + u, y - 75, noise(u, 1, 5, 18) > 0.62 and irnd(3, 14) or 0, { M[1], M[2], M[3], M[4] }, 2) end
  end
  do -- the round sign
    local x, y = 706, 88
    q = part(); tube(q, x, y + 20, x, 196, 2.6, 2.8, MAT.dark, { k = 0.16 }); light(im, q, HOME); q = part(); box(q, x - 6, 190, 13, 6, MAT.dark, { b = 2, k = 0.1 }); light(im, q, HOME)
    for v = -26, 26 do for u = -26, 26 do
      local d = sqrt(u * u + v * v)
      if d < 26 then px(im, x + u, y + v, d > 24.8 and INK or d > 20.4 and ((u + v < -8) and SE[6] or (u + v > 16) and SE[4] or SE[5]) or d > 19.4 and TE[1] or (u + v < -13 and TE[4] or n2(x + u, y + v, 12, 19) > 0.68 and TE[2] or TE[3])) end
    end end
    letters(im, "4", x - 8, y - 14, 6, SE[6], 0)
    for _, r in ipairs{ { 14, 12, 5 }, { -19, 8, 4 }, { 4, 22, 3 } } do for v = -r[3], r[3] do for u = -r[3], r[3] do if u * u + v * v < r[3] ^ 2 * (0.4 + noise(x + u + r[1], y + v, 3, 20) * 0.7) then px(im, x + r[1] + u, y + r[2] + v, noise(u, v, 2, 21) > 0.5 and RU[4] or RU[3]) end end end end
  end

  -- the hero, one foot lower, a hand held out
  hero(im, 663, 215, 1.28, -1, { hip = { 1.6, 24.4 }, lean = 15, ff = { 8, -7.4, 0 }, bf = { -7.8, 0.4, 0 }, fh = { 22.6, 33.4, 8 }, bh = { -4, 27 }, bbend = -1, hand = "flat", wind = 246, wave = 0.2, tail = 7, skirt = -2, flare = 0.6, nod = 8, bare = true }, HOME)

  -- in front of everything: a mooring post, a gull, reeds
  local NEAR = { amb = 0.1, sun = { 0.6, -0.8, 0.4, 0.55 } }
  local WOODN = { c = { INK, S[1], S[2], S[3], S[4], S[5] }, w = { INK, S[1] } }
  q = part(); tube(q, 188, 218, 186, H + 8, 8.4, 9.4, WOODN, { fn = function(t, s) return nil, 0, noise(s * 9 + 40, t * 14, 2.4, 22) * 1.6 end }); light(im, q, NEAR)
  q = part(); tube(q, 181, 212, 195, 212, 3, 3, WOODN, { k = 0.1 }); light(im, q, NEAR)
  for i = 0, 2 do q = part(); tube(q, 178, 236 + i * 4, 197, 238 + i * 4, 2.2, 2.2, { c = { CO[1], CO[2], CO[3], CO[4], CO[5] }, w = { CO[1] } }); light(im, q, NEAR) end
  do local rp = curve({ { 178, 246 }, { 160, 268 }, { 120, 276 }, { 60, 266 }, { -10, 240 } }, true, 10); q = part(); for i = 1, #rp - 1 do tube(q, rp[i][1], rp[i][2], rp[i+1][1], rp[i+1][2], 1.8, 1.8, { c = { CO[1], CO[2], CO[3], CO[4] }, w = { CO[1] } }) end; light(im, q, NEAR) end
  do local g = body(im, 188, 209, 1.1, 1, { amb = 0.34, sun = { 0.6, -0.8, 0.4, 0.6 } }) -- the gull has seen it all
    local WH = { c = { S[5], S[6], SE[4], SE[5], SE[6], SE[6] }, w = { SE[6] } }
    g.limb({ { -1, 4, 0.8 }, { -1, 0, 0.8 } }, MAT.coat); g.limb({ { 2, 4, 0.8 }, { 2, 0, 0.8 } }, MAT.coat)
    g.shape({ { -13, 7, true }, { -6, 11.6 }, { 1, 13 }, { 6, 11 }, { 6, 6 }, { 1, 3 }, { -5, 4 } }, WH, { r = 4, h = 3.4 }); g.shape({ { -14, 6.4, true }, { -8, 11 }, { -1, 11.4 }, { 1, 8 }, { -5, 6 } }, { c = { S[4], S[5], S[6], SE[4] }, w = { S[5] } }, { r = 3, h = 2 })
    g.limb({ { 4.6, 10, 3 }, { 6, 15.6, 2.9 }, { 7, 16.4, 2.8 } }, WH); g.limb({ { 9.4, 15.6, 1 }, { 13, 14.8, 0.7 } }, MAT.brass); px(im, round(g.X(8)), round(g.Y(17)), INK)
  end
  for _, t in ipairs{ { 206, 304, 60, 0.3, "ear" }, { 212, 306, 44, 0.6 }, { 200, 304, 38, -0.4 }, { 219, 308, 50, 0.5, "ear" }, { 160, 300, 58, -0.2, "ear" }, { 152, 300, 44, 0.4 }, { 166, 302, 36, 0.2 }, { 142, 300, 66, 0.3, "ear" }, { 128, 300, 52, -0.4, "ear" }, { 136, 300, 40, 0.5 }, { 90, 300, 58, 0.4, "ear" }, { 78, 300, 46, -0.4 }, { 40, 300, 62, 0.3, "ear" }, { 24, 300, 50, 0.6 } } do reed(im, t[1], t[2], t[3], t[4], S[1], S[4], t[5]) end
  save("9f", {{"steps", im}})
end

