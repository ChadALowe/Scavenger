-- Draws the spore plant of the hothouse, and the spores it spits.
-- pieces: spitter spores
-- NOTE: running this again overwrites hand edits made in those files.
local ROOT, ONLY = app.params.root, app.params.only
local F = dofile(ROOT .. "/art/scripts/figures.lua")(ROOT, ONLY)
local L, R, INK, HOT, CORE, DIM = F.L, F.R, F.INK, F.HOT, F.CORE, F.DIM
local X, Y, rad, pol, with, mix, build = F.X, F.Y, F.rad, F.pol, F.with, F.mix, F.build
local M, RE, RU, CO, SE, S, T = R.moss, R.red, R.rust, R.coat, R.steel, R.stone, R.teal
local sin, cos, pi, abs, floor, ceil, max, min, sqrt = math.sin, math.cos, math.pi, math.abs, math.floor, math.ceil, math.max, math.min, math.sqrt
local clamp, noise = L.clamp, L.noise

-- TOOLS -------------------------------------------------------------------------------------------
local W, H = 128, 108
local function blank() return Image(W, H, ColorMode.RGB) end
local function at(i, j) return i + 0.5 - X(0), Y(0) - j - 0.5 end -- the middle of a pixel, seen from the roots
-- A line that bends by b degrees on its way: a list of { x, y, angle, 0..1 }, half a pixel apart.
-- With a floor it comes to lie flat on the ground there.
local function curve(x, y, a, b, len, ease, ground)
  local n, pts = max(3, ceil(len * 2)), {}
  for i = 0, n do
    local g = a + b * (i / n) ^ (ease or 1)
    if ground and y <= ground and sin(rad(g)) < 0 then g = cos(rad(g)) < 0 and 180 or 0 end
    pts[#pts+1] = { x, y, g, i / n }
    x, y = pol(x, y, g, len / n)
  end
  return pts
end
local function bounds(pts)
  local x0, x1, y0, y1 = 1e9, -1e9, 1e9, -1e9
  for _, p in ipairs(pts) do x0 = min(x0, p[1]); x1 = max(x1, p[1]); y0 = min(y0, p[2]); y1 = max(y1, p[2]) end
  return x0, x1, y0, y1
end
local function nearest(pts, px, py)
  local best, k = 1e9, 1
  for i = 1, #pts, 4 do local d = (px - pts[i][1])^2 + (py - pts[i][2])^2; if d < best then best, k = d, i end end
  for i = max(1, k - 3), min(#pts, k + 3) do local d = (px - pts[i][1])^2 + (py - pts[i][2])^2; if d < best then best, k = d, i end end
  return pts[k]
end
-- Lays a finished part on its layer. Over things drawn before it gets its dark line right here, and light behind it goes out.
local function put(im, name, part, lit)
  if part:isEmpty() then return end
  local dst, glow, b = im[name], im["glow"], part:shrinkBounds()
  for y = max(0, b.y - 1), min(H - 1, b.y + b.height) do for x = max(0, b.x - 1), min(W - 1, b.x + b.width) do
    if L.solid(part, x, y) then dst:drawPixel(x, y, part:getPixel(x, y)); glow:drawPixel(x, y, 0)
    elseif L.solid(part, x - 1, y) or L.solid(part, x + 1, y) or L.solid(part, x, y - 1) or L.solid(part, x, y + 1) then
      if L.solid(dst, x, y) then dst:drawPixel(x, y, INK) end
      glow:drawPixel(x, y, 0)
    end
  end end
  for _, l in ipairs(lit or {}) do L.px(glow, l[1], l[2], l[3]) end
end
local FIRE = { R.alarm[1], DIM, HOT, CORE }
local function fire(l, less) return FIRE[(l > 1.12 and 4 or l > 0.64 and 3 or l > 0.36 and 2 or l > 0.2 and 1 or 0) - (less or 0)] end
local function light(nx, ny, nz) return clamp((nx * 0.34 + ny * 0.74 + nz * 0.58 + 0.42) / 1.42, 0, 0.999) end -- see lib.lua
local function thread(part, x, y, a, b, len, c, ground) for _, p in ipairs(curve(x, y, a, b, len, 1, ground)) do L.px(part, X(p[1]), Y(p[2]), type(c) == "table" and c[1 + floor(p[4] * (#c - 0.01))] or c) end end

-- LEAVES ------------------------------------------------------------------------------------------
local GREEN = { M[1], M[1], M[2], M[3], M[4], M[5], M[6] }
local BROWN = { RU[1], CO[1], CO[2], CO[3], CO[4], CO[5], CO[6] }
-- One leaf along a bent rib. o: x, y, a, b (see curve), len, wid (half), tone (lighter or darker), c (colours), dry 0..1,
-- tears { { where, side, half width, depth }, ... }, light(x, y) gives how much fire shines through it.
local function leaf(im, layer, o)
  local part, pts = blank(), curve(o.x, o.y, o.a, o.b, o.len, o.ease or 1.3, o.ground)
  local x0, x1, y0, y1 = bounds(pts)
  local pad, salt, c, lit = o.wid + 2, o.salt or 1, o.c or GREEN, {}
  for j = floor(Y(y1) - pad), ceil(Y(y0) + pad) do for i = floor(X(x0) - pad), ceil(X(x1) + pad) do
    local px, py = at(i, j)
    local q = nearest(pts, px, py)
    local g = rad(q[3])
    local ca, sa, dx, dy = cos(g), sin(g), px - q[1], py - q[2]
    local v, u = dy * ca - dx * sa, dx * ca + dy * sa
    local s = q[4] * o.len
    local k = clamp((q[4] - (o.stalk or 0.08)) / (1 - (o.stalk or 0.08)), 0, 1)
    local w = max(q[4] < 0.93 and 1 or 0, o.wid * sin(pi * k ^ (o.shape or 0.72)) ^ 0.85 * (1 + 0.09 * sin(s * 0.85 + salt)))
    if abs(u) <= 0.8 and abs(v) <= w and not (o.ground and py < 0) then
      local e, side, vein = abs(v) / w, v > 0 and 1 or -1, s - abs(v) * 0.8
      local gone, torn = false, false
      for _, r in ipairs(o.tears or {}) do if r[2] == side then
        local open, d = r[3] * (e - 1 + r[4]) / r[4], abs(vein - r[1] * o.len)
        if open > 0 and d < open then gone = true elseif e > 1 - r[4] and d < open + 1.3 then torn = true end
      end end
      if not gone then
        local fx, fy = -sa, ca
        if fy < 0 then fx, fy = -fx, -fy end
        local face, half = fx * 0.42 + fy * 0.9, side * (ca * 0.9 - sa * 0.42)
        local n = 3.4 + face * 1 + half * 0.75 + (o.tone or 0)
        if e > 0.12 and vein % 6 < 1.1 and w > 3 then n = n - 0.9 end
        if w - abs(v) < 1.1 and half > 0 then n = n + (noise(s, 3, 4, salt) > 0.3 and 1.1 or 0) end
        if o.stripes and e > 0.2 and floor(v + 20.5) % 3 == 0 and q[4] < 0.75 then n = n - 1 end
        if abs(v) < 0.75 and q[4] < 0.9 then n = 5.1 + (o.tone or 0) + (half > 0 and 0.4 or 0) end
        local d = noise(s + 40, v + 40, 5, salt + 3) * 0.6 + e * 0.3 + q[4] * 0.35
        local ramp = (torn or d > 1.16 - (o.dry or 0) * 1.1) and BROWN or c
        L.px(part, i, j, ramp[clamp(floor(n), 1, 7)])
        if o.light then
          local f = fire(o.light(px, py) - (vein % 6 < 1.1 and e > 0.12 and 0.3 or 0) - (abs(v) < 0.75 and 0.45 or 0) - (e > 0.8 and 0.12 or 0))
          if f then lit[#lit+1] = { i, j, f } end
        end
      end
    end
  end end
  put(im, layer, part, lit)
  return pts[#pts]
end

-- STEM AND POD ------------------------------------------------------------------------------------
-- A round thing along a line. r(t) is its radius, fn(t, nx, ny, angle, x, y) its colour.
local function tube(part, pts, r, fn)
  local x0, x1, y0, y1 = bounds(pts)
  local big = 0
  for _, p in ipairs(pts) do p.r = max(0.6, r(p[4])); big = max(big, p.r) end
  for j = floor(Y(y1) - big) - 1, ceil(Y(y0) + big) + 1 do for i = floor(X(x0) - big) - 1, ceil(X(x1) + big) + 1 do
    local px, py = at(i, j)
    local best, q = 1, nil
    for k = 1, #pts do local p = pts[k]; local d = ((px - p[1])^2 + (py - p[2])^2) / (p.r * p.r); if d < best then best, q = d, p end end
    if q and py > 0 then
      local c = fn(q[4], (px - q[1]) / q.r, (py - q[2]) / q.r, rad(q[3]), i, j)
      if c then L.px(part, i, j, c) end
    end
  end end
end
local function oval(part, x, y, g, rx, ry, fn) -- rx along the angle g, ry across it
  local big, ca, sa = max(rx, ry) + 1, cos(rad(g)), sin(rad(g))
  for j = floor(Y(y) - big), ceil(Y(y) + big) do for i = floor(X(x) - big), ceil(X(x) + big) do
    local px, py = at(i, j)
    local dx, dy = px - x, py - y
    local e, f = (dx * ca + dy * sa) / rx, (dy * ca - dx * sa) / ry
    local d = sqrt(e * e + f * f)
    if d <= 1 then local c = fn(e, f, d); if c then L.px(part, i, j, c) end end
  end end
end

local LOBE = 0.64 -- the pod is ribbed like a lantern; this is one rib in radians
local SPOTS = { {0.36,0.98,2}, {0.18,0.66,3}, {0.46,0.42,3}, {0.62,0.86,1}, {0.27,0.2,1}, {0.66,0.3,1}, {0.02,0.9,1} } -- along the pod, round it, size
local SPOT = { {"aa","ab"}, {".aa.","aaab",".bb."}, {".aaa.","aaaab","aaabb",".bbb."} }
local PORES = {} -- two rows on the belly
for k = 0, 2 do PORES[#PORES+1] = { 0.12 + k * 0.2, -0.3 }; PORES[#PORES+1] = { 0.22 + k * 0.2, -0.86 } end
local SKIN = { RE[1], RE[1], RE[2], RE[2], RE[3], RE[3], RE[4], RE[4] }
local ROT = { RU[1], RU[2], RU[2], RU[3], RU[3], RU[4], RU[4], RU[5] }
local PETAL = { RE[1], RE[1], RE[2], RE[3], RE[3], RE[4], CO[6] }

-- The pod grows from (x, y). q: a, b, len, r, neck, open 0..1, up and down (how far the two petals stand off its line), tail, limp 0..1.
-- hot 0..1 lights it from inside, and shine(x, y) from below.
local function pod(im, layer, q, x, y, hot, shine, dry)
  local neck, open, limp = q.neck or 4, q.open or 0, q.limp or 0
  local rm = L.lerp(neck + 1.6, 8.6, open)
  local function r(t)
    local k = t < 0.34 and 1 - ((0.34 - t) / 0.46) ^ 2 or 0.5 + 0.5 * cos(pi * min(1, (t - 0.34) / 0.44))
    return neck + (q.r - neck) * k + max(0, (t - 0.8) / 0.2) ^ 2 * (rm * 0.8 - neck)
  end
  local x1, y1 = pol(x, y, q.a, r(0) * 0.8)
  local pts = curve(x1, y1, q.a, q.b or 0, q.len - r(0) * 0.8)
  local top = pts[#pts]
  local mx, my, ma = top[1], top[2], top[3]
  local size = clamp((q.len - 8) / 22, 0.3, 1)
  -- two petals behind the mouth, each ends in a long tail; on a bud they are still closed over it
  local function petal(side, off, bend, len, wid, salt, tone)
    local px, py = pol(mx, my, ma + 90 * side, rm * (q.bud and 0.3 or 0.6))
    px, py = pol(px, py, ma, q.bud and -5 or -1.5)
    local e = leaf(im, layer, { x = px, y = py, a = ma + off * side, b = bend * side, len = len * size, wid = wid * size, c = PETAL, tone = tone, stalk = 0, shape = 0.6, salt = salt, dry = dry, stripes = true, ground = 1.2 })
    local tail = blank()
    thread(tail, e[1], e[2], e[3], (q.tail or -120) * side, len * 0.8 * size, { RE[3], RE[4], RE[4] }, 1.2)
    put(im, layer, tail)
  end
  local function petals()
    petal(-1, q.down or 100, q.downBend or 60, 10, 3.2, 9, 0)
    petal(1, q.up or 78, q.upBend or -40, 13, 4.4, 3, 0.4)
  end
  if not q.bud then petals() end
  local part, lit, warm = blank(), {}, {}
  local heart = pts[1 + floor(0.36 * (#pts - 1))]
  tube(part, pts, r, function(t, nx, ny, g, i, j)
    local ca, sa = cos(g), sin(g)
    local along, side = nx * ca + ny * sa, ny * ca - nx * sa
    local flat = sqrt(max(0.001, 1 - along * along))
    local phi = math.asin(clamp(side / flat, -1, 1))
    local rib = (phi / LOBE + 0.5) % 1 - 0.5 -- 0 in the middle of a rib, +-0.5 in the crease
    local f = phi + rib * 0.9
    local ax, ay = along * ca - flat * sin(f) * sa, along * sa + flat * sin(f) * ca
    local n = light(ax, ay, flat * cos(f)) * 7.4 + 0.6 - limp * 0.7
    local rr = pts[1 + floor(t * (#pts - 1))].r
    local crease = abs(rib) > 0.5 - (0.9 + limp * 0.5) / max(3, LOBE * rr)
    if crease then n = n - 1.7 end
    if hot > 0 or shine then
      local px, py = at(i, j)
      local d = sqrt((px - heart[1])^2 + (py - heart[2])^2) / q.r
      local l = hot * 1.62 - 0.22 - d * 0.72
      if shine then l = max(l, shine(px, py) + 0.1) end
      local fl = fire(l > 1.12 and l or min(1.12, l + (noise(i, j, 4, 5) - 0.5) * 0.2), crease and 1) -- its hot heart has a clean edge
      if fl then lit[#lit+1] = { i, j, fl } end
      warm[j * W + i] = l
    end
    if t < 0.42 and noise(phi * 6 + 20, t * 6 + 3, 1.5, 5) > 0.36 + t * 0.9 then return ROT[clamp(floor(n), 1, 8)] end
    return SKIN[clamp(floor(n), 1, 8)]
  end)
  local function on(t, phi) local p = pts[1 + floor(t * (#pts - 1))]; return pol(p[1], p[2], p[3] + 90, sin(phi) * p.r) end
  if not q.bud then for _, o in ipairs(SPOTS) do
    local sx, sy = on(o[1], o[2])
    local m = SPOT[max(1, o[3] - ((q.r < 8.5 or q.len < q.r * 2.1) and 1 or 0))] -- smaller on a thin or a squeezed pod
    local i0, j0 = floor(X(sx) - #m[1] / 2 + 0.5), floor(Y(sy) - #m / 2 + 0.5)
    L.stamp(part, m, { a = CO[6], b = CO[5] }, i0, j0)
    for v = 0, #m - 1 do for u = 0, #m[1] - 1 do -- lit from inside they show as shadows
      if m[v + 1]:sub(u + 1, u + 1) ~= "." and (warm[(j0 + v) * W + i0 + u] or 0) > 0.5 then lit[#lit+1] = { i0 + u, j0 + v, DIM } end
    end end
  end end
  for _, o in ipairs(PORES) do
    local sx, sy = on(o[1], o[2])
    local i, j = floor(X(sx)), floor(Y(sy))
    if q.r > 5.4 and L.solid(part, i, j) and L.solid(part, i + 1, j + 2) then
      L.rect(part, i, j, 2, 2, INK); L.px(part, i, j + 2, RE[4]); L.px(part, i + 1, j + 2, RE[4]); L.px(part, i + 2, j + 1, RE[4])
      local h = max(hot, shine and shine(sx, sy) > 0.5 and 0.3 or 0)
      if h > 0.15 then -- 2, 4, then 6 wide, with a dark edge once the skin around it glows too
        local k = h > 0.72 and 3 or h > 0.36 and 2 or 1
        for v = -k + 1, k do for u = -k + 1, k do
          local d = abs(u - 0.5) + abs(v - 0.5)
          if d < k + 0.4 then lit[#lit+1] = { i + u, j + v, d > k - 0.9 and (k == 3 and R.alarm[1] or HOT) or CORE } end
        end end
      end
    end
  end
  put(im, layer, part, lit)
  -- green sepals hold it from below
  for k, d in ipairs{ {74,-78,10}, {-74,78,10}, {4,-8,8} } do
    leaf(im, layer, { x = x, y = y, a = q.a + d[1], b = d[2], len = d[3] * clamp(q.r / 11, 0.6, 1.25), wid = 2.3, tone = k == 2 and -0.4 or 0.6, stalk = 0, shape = 0.6, salt = k + 40, dry = dry })
  end
  if q.bud then petals(); return end
  -- puckered lips
  local lips = blank()
  oval(lips, mx, my, ma, max(3, rm * 0.55), rm, function(e, f, d)
    local fold = floor((math.atan(f, e) / pi + 1) * 5 + 0.5) % 2 == 0
    local hole = L.lerp(0.45, 0.76, open)
    if d < hole then return d < hole * 0.8 and INK or RE[1] end
    if fold and d < 0.84 then return RE[3] end
    return f > -0.3 and CO[6] or CO[5]
  end)
  local mouth = {}
  local k = q.throat and rm * 0.5 or hot > 0 and (0.3 + 0.5 * hot) * rm or 0
  if k > 0 then
    local shape = blank()
    oval(shape, mx, my, ma, max(1.2, k * 0.6), k, function(e, f, d) return d < 0.55 and CORE or HOT end)
    for j = 0, H - 1 do for i = 0, W - 1 do if L.solid(shape, i, j) and L.solid(lips, i, j) then mouth[#mouth+1] = { i, j, shape:getPixel(i, j) } end end end
  end
  put(im, layer, lips, mouth)
end

-- THE PLANT ---------------------------------------------------------------------------------------
-- Leaves from back to front: layer, foot, length, half width, tone, tears.
local LEAVES = {
  { "far",  0, 14, 24, 4.6, -1, { {0.5,1,1.8,0.6} } },
  { "far", -3, 14, 31.5, 5.4, -1, { {0.6,-1,2.4,0.75}, {0.5,1,1.8,0.6} } },
  { "far",  3, 14, 31.5, 5.4, -1, { {0.46,1,2.4,0.7}, {0.7,1,1.6,0.6}, {0.55,-1,2,0.6} } },
  { "near", -5, 13, 30.5, 6, 0, { {0.38,-1,2.2,0.6}, {0.6,-1,2.6,0.8}, {0.52,1,2,0.6} } },
  { "near", 5, 13, 30.5, 6, 0, { {0.4,1,2.2,0.7}, {0.62,1,2.4,0.7}, {0.5,-1,2.2,0.7} } },
  { "near", -7, 14, 18, 4.2, 0, { {0.5,1,1.8,0.6} } },
  { "near", 8, 14, 19, 4.4, 0.3, { {0.55,-1,1.8,0.6} } },
}
-- An old paint bucket, 20 wide at the rim. (x, y) is the middle of its bottom, a its tilt.
local BW, BH = 10, 15
local PAINT = {5,5,6,9,9,6,4,4,4,5,5,8,12,12,8,5,4,7,7,5} -- how far the paint has run down, column by column
local RUST = {4,4,3,2,1,1,2,3,3,2,1,0,0,1,3,4,5,5,4,3}  -- and how high the rust has climbed
local HOLES = { {-5,4}, {-4,4}, {0,2}, {5,3}, {6,3} }
local function bucketBack(im, x, y, a)
  local part = blank()
  local cx, cy = pol(x, y + 1, a + 90, BH)
  oval(part, cx, cy, a, BW, 2.8, function(e, f) return f > 0.45 and SE[3] or INK end)
  put(im, "far", part)
end
local function bucket(im, x, y, a, low)
  local part, lit, ca, sa = blank(), {}, cos(rad(a)), sin(rad(a))
  y = y + 1 -- the front of its round bottom touches the ground
  for j = floor(Y(y)) - 24, floor(Y(y)) + 14 do for i = floor(X(x)) - 24, floor(X(x)) + 24 do
    local px, py = at(i, j)
    local u, v = (px - x) * ca + (py - y) * sa, (py - y) * ca - (px - x) * sa
    local w = L.lerp(7.8, BW, v / BH)
    local e = u / w
    if abs(e) <= 1 and v >= -1.4 * sqrt(1 - e * e) and v <= BH - 2.6 * sqrt(1 - e * e) and py > 0 then
      local d = BH - 2.6 * sqrt(1 - e * e) - v -- down from the rim
      local k = clamp(floor((e + 1) * 10) + 1, 1, 20)
      local n = e > 0.8 and 2 or e > 0.6 and 3 or e > 0.34 and 4 or e > -0.4 and 3 or 2
      if d < 1 then n = n + 1 elseif d >= 2 and d < 3 then n = n - 1 end
      if d >= 9 and d < 10 then n = n - 1 end
      local c = SE[clamp(n, 1, 6)]
      if v < RUST[k] then c = RU[clamp(v > RUST[k] - 1 and n - 1 or n, 1, 5)] end
      if d < PAINT[k] and d >= 1 then c = T[clamp(d > PAINT[k] - 1 and n + 1 or n, 2, 5)] end
      for _, h in ipairs(HOLES) do if floor(u) == h[1] and floor(v) == h[2] then c = INK; if low > 0.5 then lit[#lit+1] = { i, j, low > 0.9 and CORE or HOT } end end end
      if low > 0.5 and d < 1 then lit[#lit+1] = { i, j, abs(e) < 0.55 and HOT or DIM } end
      L.px(part, i, j, c)
    end
  end end
  put(im, "bucket", part, lit)
end
-- Floating bits, without a dark line: { "seed", x, y, turn }, { "fluff", x, y, size, how much of it has gone, how low it reaches }, { "spray", x, y, angle, how far }
local SEED = { {"a.b.a",".aba.","..c..","..c..","..d.."}, {"..aa.",".b.a.","..cb.",".c...","d...."}, {".aa..",".a.b.",".bc..","...c.","....d"} }
local function bits(im, list)
  local g = im["glow"]
  for n, o in ipairs(list) do
    if o[1] == "seed" then L.stamp(g, SEED[o[4]], { a = SE[6], b = SE[5], c = CO[6], d = CO[3] }, L.round(X(o[2])) - 2, L.round(Y(o[3])) - 2)
    elseif o[1] == "fluff" then -- a ball of fine hairs, like a dandelion
      L.seed(n + 60)
      local small = o[4] < 6
      local count = small and 9 or floor(10 + o[4] * 1.3)
      for k = 1, count do
        local a, far = k / count * 360 + L.rnd() * 9, o[4] * (0.82 + L.rnd() * 0.3)
        if L.rnd() > (o[5] or 0) and (not o[6] or sin(rad(a)) > o[6]) then
          for d = far * 0.16, far, 0.5 do local x, y = pol(o[2], o[3], a, d); L.px(g, X(x), Y(y), small and SE[5] or d < far * 0.45 and CO[5] or d < far * 0.75 and CO[6] or SE[5]) end
          local x, y = pol(o[2], o[3], a, far)
          L.px(g, X(x), Y(y), SE[6]); L.px(g, X(x) + 1, Y(y), SE[6]); if not small then L.px(g, X(x), Y(y) - 1, SE[6]) end
        end
      end
      oval(g, o[2], o[3], 0, o[4] * 0.24, o[4] * 0.24, function(e, f) return small and CO[6] or f > 0 and CO[5] or CO[4] end)
    else -- drops flung from the mouth
      L.seed(n + 80)
      for k = 1, 11 do
        local a, d = o[4] + (k - 6) * 7 + L.rnd() * 6, o[5] * (0.35 + L.rnd() * 0.9)
        local x, y = pol(o[2], o[3], a, d)
        local w = k % 3 == 0 and 2 or 1
        if Y(y) > 1 then L.rect(g, floor(X(x)), floor(Y(y)), 2 + k % 2 * (w - 1), w, k % 4 == 0 and SE[6] or k % 2 == 0 and M[6] or M[5]) end
      end
    end
  end
end
-- The ground breaks open: a crack, and clods that are pushed aside. n is the frame of "sprout".
local CLODS = { {-8,3,0}, {8,3.4,1}, {-14,2.2,1}, {14,1.8,0}, {-19,1.4,0}, {20,1.5,1} } -- where, size, stone or earth
local CRACK = { "aaaaaaaaaaaaa", ".aaa.aa.aaa.", "..a...a...aa", ".....aa....a", "......a.....", ".....a......" }
local function clods(im, n)
  if n < 5 then L.stamp(im["glow"], CRACK, { a = INK }, X(-7), Y(-1)) end
  local part = blank()
  for k, c in ipairs(CLODS) do
    local r = c[2] - (n > 3 and (n - 3) * 0.8 or 0)
    if r > 0.8 and k <= n * 2 then
      local x = c[1] + (n > 1 and (c[1] > 0 and 2 or -2) or 0)
      oval(part, x, r * 0.7 + (n == 1 and k < 3 and 1 or 0), n == 1 and (c[1] > 0 and -24 or 24) or 0, r * 1.35, r, function(e, f)
        local i = f > 0.2 and 3 or f > -0.4 and 2 or 1
        return c[3] == 1 and CO[i + 1] or S[i + 3]
      end)
    end
  end
  put(im, "near", part)
end

local function draw(im, p)
  local bx, by, ba = p.bucket[1], p.bucket[2], p.bucket[3]
  local low, ground = p.low or 0, 1.2
  if by > -10 then bucketBack(im, bx, by, ba) end -- not while it is still in the ground
  local shine = low > 0 and function(px, py) return low * 1.42 - sqrt((px * 0.8)^2 + (py - 14)^2) / 23 end
  local function leaves(from, to)
    for i = from, to do
      local d, q = LEAVES[i], p.leaves[i]
      if (q[3] or 1) > 0.05 then
        local x, y, len = d[2] + bx + 1, d[3] + by, d[4] * (q[3] or 1)
        local function tip() local c = curve(x, y, q[1], q[2], len, 1.3, ground); return abs(c[#c][1]) end
        while tip() > 32 do len = len - 0.5 end -- with its dark line it stays within 34 px of the roots
        leaf(im, d[1], { x = x, y = y, a = q[1], b = q[2], len = len, wid = d[5] * (q[4] or 1), tone = d[6], tears = d[7], salt = i * 7, dry = p.dry or 0.1, ground = ground, light = shine })
      end
    end
  end
  leaves(1, 3)
  local st, top = p.stem
  local function stem(layer)
    local pts, part, dry = curve(st.x or -1, 11 + by, st.a, st.b, st.len, st.ease, 2.4), blank(), p.dry or 0
    local green, brown = { RU[1], RU[2], CO[3], M[4], M[5] }, { RU[1], CO[2], CO[3], CO[4], CO[5] }
    tube(part, pts, function(t) return L.lerp(st.r or 4.8, st.r2 or 3.2, t) - (dry > 0.5 and noise(t * st.len, 2, 2.6, 4) * 1.6 or 0) end, function(t, nx, ny, g)
      local n = floor(light(nx, ny, sqrt(max(0, 1 - nx * nx - ny * ny))) * 5) + 1
      local side = ny * cos(g) - nx * sin(g)
      if (t * st.len + side * 1.5) % (dry > 0.5 and 3 or 5) < 1 and n > 1 then n = n - 1 end
      local old = noise(side * 3 + 9, t * 8, 2, 14) < dry * 1.5 - 0.3
      if not old and t > 0.5 and noise(side * 4 + 9, t * 9, 2, 8) > 1.25 - t * 0.8 then return RE[clamp(n - 1, 1, 4)] end
      return (old and brown or green)[clamp(n, 1, 5)]
    end)
    put(im, layer, part)
    if not p.bald then for k = 0, 8 do -- pale hairs
      local q = pts[1 + floor((0.16 + k * 0.095) * (#pts - 1))]
      local side = k % 2 == 0 and 1 or -1
      local hx, hy = pol(q[1], q[2], q[3] + 90 * side, q.r + 0.4)
      thread(im["glow"], hx, hy, q[3] + 56 * side, 0, k % 3 == 0 and 2.4 or 1.4, side < 0 and M[5] or M[4])
    end end
    top = pts[#pts]
  end
  local function rags(layer) -- what is left of the pod
    local r = p.rags
    for k, d in ipairs{ -78, 70, -40, 36, -4 } do
      leaf(im, layer, { x = top[1], y = top[2], a = r.a + d * r.wide, b = (d > 0 and 1 or -1) * r.curl, len = r.len * (k % 2 == 0 and 1 or 0.85), wid = 4, c = PETAL, tone = k > 2 and 0.2 or -0.8, stalk = 0, shape = 0.5, salt = k * 5, dry = p.dry * 0.8, ground = ground, tears = { {0.8, k % 2 * 2 - 1, 2, 0.8} } })
    end
  end
  if not p.fallen then
    stem("stem")
    if p.rags then rags("pod") elseif p.pod and not p.front then pod(im, "pod", p.pod, top[1], top[2], p.hot or 0, shine, 0) end
  end
  bucket(im, bx, by, ba, low)
  leaves(4, #LEAVES)
  if p.front then pod(im, "near", p.pod, top[1], top[2], 0, nil, 0) end -- it hangs over the leaves
  if p.fallen then stem("near"); rags("near") end
  if p.clods then clods(im, p.clods) end
  if p.bits then bits(im, p.bits) end
end

-- POSES -------------------------------------------------------------------------------------------
local I = {
  bucket = { -1, 0, -4 },
  stem = { a = 128, b = -84, len = 18 },
  pod = { a = 40, b = 4, len = 34, r = 11, open = 0, limp = 0, up = 78, upBend = -40, down = 100, downBend = 60, tail = -120 },
  leaves = { {128,40,1}, {134,84,1}, {44,-82,1}, {160,72,1}, {24,-72,1}, {206,50,1}, {-22,-52,1} },
}
local function pose(o) -- fills the gaps of a pose from the idle one
  local p = with(I, o)
  if o.pod then p.pod = with(I.pod, o.pod) end
  if o.stem then p.stem = with(I.stem, o.stem) end
  return p
end
local idle = {}
for i = 0, 5 do
  local function s(late) return sin((i - late) / 6 * pi * 2) end
  local l = {}
  for k, q in ipairs(I.leaves) do l[k] = { q[1] + s(0.6 + k * 0.4) * 2.5, q[2] + s(1.2 + k * 0.4) * 4, 1 } end
  idle[#idle+1] = pose{ stem = { a = 128 + s(0) * 4, b = -84 - s(0) * 3 }, pod = { a = 40 + s(0.5) * 4, r = 11 + s(1.5) * 0.8, len = 34 + s(1.5) * 0.7, up = 78 + s(1.4) * 6, tail = -120 + s(2) * 22 }, leaves = l }
end
local BACK = pose{
  stem = { a = 152, b = -66, len = 20 },
  pod = { a = 70, b = 2, len = 46, r = 17, neck = 5, up = 62, upBend = -30, down = 84, downBend = 40, tail = -60 },
  leaves = { {138,50,1}, {150,66,1}, {62,-70,1}, {176,44,1}, {46,-62,1}, {206,44,1}, {-14,-50,1} },
}
local function tell(t, r, hot) local p = mix(I, BACK, t); p.pod.r = 11 * r; p.pod.len = 34 * (1 + (r - 1) * 0.7); p.hot = hot; return p end
local SPIT = pose{
  stem = { a = 84, b = -34, len = 25 },
  pod = { a = 50, b = 4, len = 37, r = 5.8, neck = 3.4, open = 1, up = 128, upBend = 20, down = 130, downBend = 10, tail = 30, limp = 0.6 },
  leaves = { {158,-14,1.1}, {154,-24,1.05}, {74,58,1}, {176,-16,1.04}, {46,58,0.96}, {196,-10,1.05}, {12,40,1} },
}
local DROOP = pose{
  stem = { a = 108, b = -146, len = 24 },
  pod = { a = -46, b = 34, len = 27, r = 6, neck = 3.2, open = 0.15, up = 84, upBend = -80, down = 50, downBend = 30, tail = -40, limp = 1 },
  leaves = { {146,60,1}, {148,96,1}, {34,-94,1}, {172,76,1}, {14,-84,1}, {222,44,1}, {-44,-40,1} },
}
local SHUT = pose{
  stem = { a = 100, b = -14, len = 4 },
  pod = { a = 84, b = 4, len = 26, r = 12.5, neck = 4.5, up = 34, upBend = -30, down = 34, downBend = -30, tail = -60 },
  leaves = { {112,-26,1}, {146,-84,1}, {34,84,1}, {176,-128,1}, {4,128,1}, {140,-84,1.4}, {40,84,1.4} },
}
local BULGE = with(SHUT, { pod = with(SHUT.pod, { r = 13.6, len = 27 }), leaves = { {114,-22,1.02}, {150,-80,1.03}, {30,80,1.03}, {181,-126,1.06}, {-1,126,1.06}, {146,-86,1.44}, {34,86,1.44} } })
local FLAT = pose{
  stem = { a = 98, b = -20, len = 7 },
  pod = { a = 74, b = 0, len = 23, r = 12, neck = 4.6, open = 0.7, up = 118, upBend = 10, down = 118, downBend = 10, tail = 40, limp = 0.8 },
  leaves = { {166,8,1.1}, {164,22,1.04}, {16,-22,1.04}, {182,0,1.05}, {-2,0,1.05}, {204,16,1.15}, {-24,-16,1.15} },
}
local HURT = pose{
  stem = { a = 150, b = -36, len = 18 },
  pod = { a = 96, b = 26, len = 31, r = 11.6, open = 0.55, up = 112, upBend = -10, down = 112, downBend = 20, tail = 60 },
  leaves = { {118,20,1}, {124,60,1}, {62,-50,1}, {146,60,1}, {48,-52,1}, {190,50,1}, {-6,-50,1} },
}
-- Growing: the shoot lifts the bucket out of the ground.
local G1 = pose{ bucket = { -1, -13, 14 }, stem = { a = 84, b = -250, len = 25, ease = 2.6, r = 3.4, r2 = 1.6 }, clods = 1, leaves = { {0,0,0}, {0,0,0}, {0,0,0}, {0,0,0}, {0,0,0}, {0,0,0}, {0,0,0} } }
local G2 = pose{ bucket = { -1, -6, 9 }, stem = { a = 100, b = -660, len = 58, ease = 2.4, r = 4.6, r2 = 1.6 }, clods = 2, leaves = { {0,0,0}, {122,-20,0.5,0.6}, {58,20,0.5,0.6}, {134,-40,0.42,0.5}, {46,40,0.42,0.5}, {0,0,0}, {0,0,0} } }
G1.pod, G2.pod = nil, nil
local G3 = pose{ bucket = { -1, -1, -9 }, stem = { a = 116, b = -96, len = 25, r2 = 2.6 }, clods = 3, pod = { a = 16, b = 20, len = 17, r = 5, neck = 2.6, up = 16, down = 16, upBend = -26, downBend = -26, tail = -150, bud = true },
  leaves = { {112,10,0.8,0.8}, {124,20,0.74,0.8}, {58,-20,0.74,0.8}, {142,20,0.72,0.8}, {40,-20,0.72,0.8}, {200,20,0.6,0.8}, {-10,-20,0.6,0.8} } }
local G4 = pose{ bucket = { -1, 0, -2 }, stem = { a = 124, b = -84, len = 21 }, clods = 4, pod = { a = 38, b = 10, len = 26, r = 8, neck = 3.2, up = 50, down = 60 },
  leaves = { {120,40,1}, {126,60,0.94}, {52,-60,0.94}, {152,50,0.92}, {30,-50,0.92}, {208,40,0.9}, {-24,-40,0.9} } }
local G5 = pose{ stem = { a = 122, b = -70, len = 21 }, clods = 5, pod = { a = 50, b = 4, len = 36, r = 12.4, up = 90, down = 112, tail = -150 },
  leaves = { {124,36,1.02}, {130,72,1.03}, {50,-70,1.03}, {156,60,1.03}, {30,-60,1.03}, {210,44,1.05}, {-26,-42,1.05} } }
-- Dying: the pod is gone, rags of it hang on the stem.
local function dying(o) local p = pose(o); p.pod = nil; return p end
local D1 = dying{ stem = { a = 122, b = -70, len = 20 }, rags = { a = 58, wide = 1.45, curl = 60, len = 16 }, dry = 0.14,
  leaves = { {124,40,1}, {146,40,1.03}, {36,-44,1.03}, {172,30,1.04}, {10,-34,1.04}, {202,34,1.05}, {-18,-36,1.05} },
  bits = { {"fluff",1,41,12.5,0,-0.45}, {"fluff",18,52,4.6}, {"fluff",-15,51,4}, {"seed",25,42,3}, {"seed",6,60,1}, {"seed",-19,40,2} } }
local D2 = dying{ stem = { a = 108, b = -116, len = 22 }, rags = { a = -6, wide = 0.85, curl = -40, len = 15 }, dry = 0.34, bald = true,
  leaves = { {146,50,1}, {150,76,1}, {30,-76,1}, {172,56,1}, {8,-56,1}, {210,40,1}, {-26,-46,1} },
  bits = { {"fluff",3,54,10,0.55}, {"fluff",24,61,4}, {"seed",-18,60,2}, {"seed",19,48,1}, {"seed",-9,68,1}, {"seed",13,71,3}, {"seed",32,50,3}, {"seed",-25,49,2} } }
local D3 = dying{ stem = { a = 92, b = -150, len = 25, r = 4.6, r2 = 3 }, rags = { a = -62, wide = 0.5, curl = -20, len = 14 }, dry = 0.52, bald = true, fallen = true, bucket = { -1, 0, -6 },
  leaves = { {158,60,1}, {164,70,1}, {14,-74,1}, {184,46,1}, {-6,-44,1}, {220,34,1}, {-36,-40,1} },
  bits = { {"fluff",28,70,3.4}, {"seed",4,68,1}, {"seed",-23,69,2}, {"seed",39,58,3}, {"seed",-11,79,1}, {"seed",-32,57,2}, {"seed",17,80,3} } }
local D4 = dying{ stem = { a = 74, b = -124, len = 27, r = 4.4, r2 = 2.8 }, rags = { a = -14, wide = 0.4, curl = -10, len = 13 }, dry = 0.76, bald = true, fallen = true, bucket = { -1, 0, -7 },
  leaves = { {172,50,1}, {178,54,1}, {0,-56,1}, {196,24,1}, {-18,-24,1}, {230,24,1}, {-46,-30,1} },
  bits = { {"seed",32,78,2}, {"seed",3,78,1}, {"seed",-29,77,2}, {"seed",44,64,3}, {"seed",-38,64,1} } }
local D5 = dying{ stem = { a = 54, b = -96, len = 27, r = 4.2, r2 = 2.6 }, rags = { a = -4, wide = 0.3, curl = -6, len = 12 }, dry = 0.94, bald = true, fallen = true, bucket = { -1, 0, -8 },
  leaves = { {182,40,1}, {190,34,0.96}, {-12,-30,0.96}, {206,10,0.94}, {-28,-10,0.94}, {236,18,1}, {-54,-20,1} },
  bits = { {"seed",-36,84,1}, {"seed",49,72,2} } }
local D6 = with(D5, { bits = false, dry = 1.05, stem = with(D5.stem, { a = 44, b = -84, r = 4 }), leaves = { {190,30,0.98}, {198,24,0.94}, {-20,-20,0.94}, {212,6,0.92}, {-34,-6,0.92}, {240,16,1}, {-58,-16,1} } })

build("spitter", W, H, 64, 96, {"far","stem","pod","bucket","near","glow"}, {
  { "idle", 220, idle },
  { "tell", 110, { tell(0.45, 1.12, 0.22), tell(0.8, 1.24, 0.42), tell(0.98, 1.34, 0.6), tell(1, 1.44, 0.8), tell(1.05, 1.52, 1) } },
  { "spit", 75, { with(SPIT, { pod = with(SPIT.pod, { throat = true }), bits = { {"spray",25,62,50,17} } }), with(mix(SPIT, I, 0.22), { bits = { {"spray",31,66,42,22} } }), mix(mix(SPIT, I, 0.5), DROOP, 0.4) } },
  { "rest", 170, { with(DROOP, { front = true }), with(mix(DROOP, I, 0.34), { front = true }), mix(DROOP, I, 0.7) } },
  { "tellPuff", 120, { with(mix(I, SHUT, 0.55), { low = 0.52 }), with(mix(I, SHUT, 0.88), { low = 0.7 }), with(SHUT, { low = 0.88 }), with(BULGE, { low = 1.08 }) } },
  { "puff", 80, { with(FLAT, { bits = { {"spray",13,34,24,17}, {"spray",-15,34,156,17} } }), mix(FLAT, I, 0.15), mix(FLAT, I, 0.5) } },
  { "hurt", 90, { HURT, mix(HURT, I, 0.5) } },
  { "sprout", 110, { G1, G2, G3, G4, G5 } },
  { "death", 120, { D1, D2, D3, D4, D5, D6 } },
}, draw)

-- SPORES ------------------------------------------------------------------------------------------
do
  local CW, CH = 104, 88
  -- The cloud rolls slowly: every bit of dust circles on the spot, a little later than its neighbour, and is back after one loop.
  local function stream(x, y, at, fine)
    local a = at * 2 * pi - math.atan(y, x) + sqrt(x * x + y * y) / 14
    local u, v = cos(a), sin(a)
    -- these two seeds spread the holes well: one always sees what is behind
    return noise(x + u * 2.1 + 90, y + v * 2.1 + 90, 8.5, 73) * (0.4 - fine) + noise(x - v * 1.4 + 90, y + u * 1.4 + 90, 4.6, 273) * 0.42 + noise(x + u * 0.8 + 90, y + v * 0.8 + 90, 2.6, 33) * (0.18 + fine) - 0.5
  end
  -- Dust is drawn by how thick it is, like the steam: thin parts dark, thick parts light, and holes where there is none.
  local LUMPS = { {0,2,21}, {-22,-3,15}, {-12,11,15}, {8,13,15}, {22,4,15.5}, {14,-10,14.5}, {-10,-11,14.5}, {2,-17,11.5} } -- the big shape: x, y, radius
  local SIDES = { {1,0}, {-1,0}, {0,1}, {0,-1} }
  local function cloud(im, o) -- o: at (0..1 through the loop), size, thin (0..1), sink (px), core (px)
    local g, thin, sink, turn, D = im["glow"], o.thin or 0, o.sink or 0, o.at * 2 * pi, {}
    local function dust(i, j) return i >= 0 and i < CW and D[j * CW + i] or -1 end
    for j = 0, CH - 1 do for i = 0, CW - 1 do
      local x, y = at(i, j)
      x, y = x / o.size, (y + sink) / o.size
      local e = -1
      for k, l in ipairs(LUMPS) do
        local a = turn + k * 2.3
        e = max(e, 1 - ((x - l[1] - cos(a) * 1.6)^2 + (y - l[2] - sin(a) * 1.6)^2) / (l[3] * l[3]))
      end
      if e > -0.4 then D[j * CW + i] = min(e * 2, 1) * 0.46 + stream(x, y, o.at, min(0.3, thin)) * 2.2 - 0.31 - thin + y * 0.004 end
    end end
    -- glowing motes wander in it: this hurts
    local motes = {}
    L.seed(1572) -- with this seed they never touch each other
    for k = 1, 13 do
      local x, y = pol(0, 0, k * 137.5, sqrt((k - 0.4) / 13))
      local a, rx, ry = turn * (k % 2 == 0 and 1 or -1) + L.rnd() * 2 * pi, 3 + L.rnd() * 4, 2.5 + L.rnd() * 3
      x, y = (x * 26 + cos(a) * rx) * o.size, (y * 18 + sin(a) * ry) * o.size - sink
      if thin < 0.3 and sqrt(x * x + y * y) > (o.core or -4) + 3 then
        motes[#motes+1] = { floor(X(x)), floor(Y(y)), (k + floor(o.at * 6 + 0.5)) % 3 == 0 and thin == 0 }
      end
    end
    local on = {}
    for j = 0, CH - 1 do for i = 0, CW - 1 do
      local near = 0
      for _, e in ipairs(SIDES) do if dust(i + e[1], j + e[2]) > 0 then near = near + 1 end end
      on[j * CW + i] = dust(i, j) > 0 and near > 1 or near == 4
    end end
    for j = 0, CH - 1 do for i = 0, CW - 1 do if on[j * CW + i] then
      local clump = { { i, j } } -- pixels that touch; a clump of one or two is only noise and stays away
      on[j * CW + i] = false
      for _, c in ipairs(clump) do for _, e in ipairs(SIDES) do
        local u, v = c[1] + e[1], c[2] + e[2]
        if u >= 0 and u < CW and on[v * CW + u] then on[v * CW + u] = false; clump[#clump+1] = { u, v } end
      end end
      if #clump > 3 then for _, c in ipairs(clump) do
        local u, v = c[1], c[2]
        local d = dust(u, v) + (dust(u, v + 2) - dust(u, v - 2)) * 0.16 -- a little light from above
        for _, m in ipairs(motes) do if (u - m[1] - 0.5)^2 + (v - m[2] - 0.5)^2 < 11 then d = d + 0.2; break end end -- and from the motes
        L.px(g, u, v, M[d > 0.4 and 6 or d > 0.13 and 5 or 4])
      end end
    end end end
    L.seed(9)
    for k = 1, 8 do -- loose specks
      local a, far = k * 45 + L.rnd() * 30, 0.98 + L.rnd() * 0.14
      a = rad(a + sin(turn + L.rnd() * 6) * 5)
      local v = floor(Y(sin(a) * 28 * far * o.size - sink))
      if L.rnd() > thin and v < CH - 3 then L.rect(g, floor(X(cos(a) * 37 * far * o.size)), v, 2, 1 + k % 2, M[k % 3 == 0 and 5 or 4]) end
    end
    for _, m in ipairs(motes) do -- they go out as soon as the cloud fades
      if thin == 0 then for _, e in ipairs{ {-1,0}, {-1,1}, {2,0}, {2,1}, {0,-1}, {1,-1}, {0,2}, {1,2} } do L.px(g, m[1] + e[1], m[2] + e[2], m[3] and DIM or R.alarm[1]) end end
      L.rect(g, m[1], m[2], 2, 2, thin == 0 and HOT or thin < 0.2 and DIM or R.alarm[1])
      if m[3] then L.px(g, m[1], m[2], CORE); L.px(g, m[1] + 1, m[2], CORE) end
    end
  end
  -- The seed: a burr of stiff hairs, 13 across. It turns by one hair a frame, and every fourth hair is long.
  local HAIR = { 6.4, 4.2, 5.4, 4.2 }
  local function burr(im, turn, out)
    for k = 0, 15 do
      local a, r = k * 22.5, HAIR[(k - turn) % 4 + 1] + (out or 0)
      for d = 2 + (out or 0) * 0.9, r, 0.5 do
        local x, y = pol(0, 0, a, d)
        L.px(im["shape"], X(x), Y(y), d > r - 0.9 and sin(rad(a)) > -0.2 and CORE or d > 3 and M[6] or M[5])
      end
    end
  end
  local function core(im, r) oval(im["glow"], 0, 0, 0, r, r, function(e, f, d) return d < 0.42 and CORE or HOT end) end
  local spore, hang = {}, {}
  for i = 0, 3 do spore[#spore+1] = { turn = i, core = 2.6 } end
  for i = 0, 5 do hang[#hang+1] = { at = i / 6, size = 1 } end
  build("spores", CW, CH, 52, 46, {"shape","glow"}, {
    { "spore", 60, spore },
    { "open", 55, { { turn = 0, out = 6, core = 6 }, { at = 3/6, size = 0.5, core = 5 }, { at = 4/6, size = 0.78 }, { at = 5/6, size = 0.94 } } },
    { "hang", 140, hang },
    { "fade", 110, { { at = 0, size = 1.02, thin = 0.1, sink = 2 }, { at = 1/6, size = 1.03, thin = 0.21, sink = 5 }, { at = 2/6, size = 1.04, thin = 0.32, sink = 9 }, { at = 3/6, size = 1.05, thin = 0.43, sink = 13 } } },
  }, function(im, p)
    if p.size then cloud(im, p) end
    if p.turn then burr(im, p.turn, p.out) end
    if p.core then core(im, p.core) end
  end)
end
