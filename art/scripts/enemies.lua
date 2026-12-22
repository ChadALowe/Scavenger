-- Draws the enemies, the boss and everything that is shot or thrown.
-- pieces: hound scavenger brute boss magpie shots fx
-- NOTE: running this again overwrites hand edits made in those files.
local ROOT, ONLY = app.params.root, app.params.only
local L = dofile(ROOT .. "/art/scripts/lib.lua")
local R, INK = L.ramp, L.INK
local HOT, CORE, DIM = R.alarm[3], R.glow[2], R.alarm[2]
local OX, OY = 0, 0
local function X(x) return OX + x end
local function Y(y) return OY - y end
local function rad(a) return a * math.pi / 180 end
local function pol(x, y, a, d) return x + math.cos(rad(a)) * d, y + math.sin(rad(a)) * d end
local function limb(img, ax, ay, bx, by, ...) L.limb(img, X(ax), Y(ay), X(bx), Y(by), ...) end
local function ik(ax, ay, bx, by, l1, l2, bend)
  local dx, dy = bx - ax, by - ay
  local d = L.clamp(math.sqrt(dx*dx + dy*dy), math.abs(l1 - l2) + 0.05, l1 + l2 - 0.05)
  local base = math.atan(dy, dx)
  local a = math.acos(L.clamp((l1*l1 + d*d - l2*l2) / (2*l1*d), -1, 1))
  return ax + math.cos(base + a*bend) * l1, ay + math.sin(base + a*bend) * l1, ax + math.cos(base) * d, ay + math.sin(base) * d
end
-- Rotated box centred on (cx, cy). fn(u, v) gets coordinates from the top-left corner.
local function rbox(img, cx, cy, ang, w, h, fn)
  local ca, sa, r = math.cos(rad(ang)), math.sin(rad(ang)), math.ceil(math.sqrt(w*w + h*h) / 2) + 1
  local px, py = X(cx), Y(cy)
  for y = math.floor(py - r), math.ceil(py + r) do for x = math.floor(px - r), math.ceil(px + r) do
    local dx, dy = x + 0.5 - px, y + 0.5 - py
    local u, v = dx * ca - dy * sa + w / 2, dx * sa + dy * ca + h / 2
    if u >= 0 and u < w and v >= 0 and v < h then
      local c = fn(math.floor(u), math.floor(v))
      if c then L.px(img, x, y, c) end
    end
  end end
end
local function dot(img, x, y, w, h, c) L.rect(img, L.round(X(x) - w / 2), L.round(Y(y) - h / 2), w, h, c) end
-- Bevelled metal plate with rust, for rbox.
local function plate(w, h, ramp, base, salt, rust)
  return function(u, v)
    local c = ramp[L.clamp(base + (v < h * 0.3 and 1 or v > h * 0.75 and -1 or 0), 1, #ramp)]
    if v == 0 or u == 0 then c = ramp[math.min(#ramp, base + 2)] elseif v == h - 1 or u == w - 1 then c = ramp[math.max(1, base - 2)] end
    local n = L.noise(u, v, 7, salt) * 0.65 + L.noise(u, v, 3, salt + 1) * 0.35
    if n > (rust or 0.64) then c = R.rust[n > (rust or 0.64) + 0.09 and 4 or v > h * 0.6 and 2 or 3] end
    return c
  end
end
local function with(a, b) local o = {}; for k, v in pairs(a) do o[k] = v end; for k, v in pairs(b) do o[k] = v end; return o end
local function mix(a, b, t)
  if type(a) == "number" and type(b) == "number" then return L.lerp(a, b, t) end
  if type(a) == "table" and type(b) == "table" then
    local o = {}
    for k, v in pairs(a) do o[k] = b[k] ~= nil and mix(v, b[k], t) or v end
    return o
  end
  return t < 0.5 and a or b
end
local function build(name, w, h, ox, oy, layerNames, anims, draw)
  if ONLY and ONLY ~= "" and ONLY ~= name then return end
  OX, OY = ox, oy
  local spr = Sprite(w, h, ColorMode.RGB)
  spr:setPalette(L.palette)
  local layers, ranges, n = {}, {}, 0
  for i, ln in ipairs(layerNames) do layers[ln] = i == 1 and spr.layers[1] or spr:newLayer(); layers[ln].name = ln end
  for _, a in ipairs(anims) do
    local first = n + 1
    for _, pose in ipairs(a[3]) do
      n = n + 1
      if n > #spr.frames then spr:newEmptyFrame() end
      spr.frames[n].duration = a[2] / 1000
      local im = {}
      for _, ln in ipairs(layerNames) do im[ln] = Image(w, h, ColorMode.RGB) end
      draw(im, pose)
      for ln, img in pairs(im) do
        if ln ~= "glow" then L.outline(img, INK) end
        if not img:isEmpty() then spr:newCel(layers[ln], n, img, Point(0, 0)) end
      end
    end
    ranges[#ranges+1] = { a[1], first, n }
  end
  for _, r in ipairs(ranges) do spr:newTag(r[2], r[3]).name = r[1] end -- last, see hero.lua
  spr:saveAs(ROOT .. "/art/" .. name .. ".aseprite")
  spr:close()
  print(name .. ": " .. n .. " frames")
end

-- HOUND -------------------------------------------------------------------------------------------
do
  local function leg(img, sx, sy, f, r1, bias)
    local kx, ky, fx, fy = ik(sx, sy, f[1], f[2] + 2, 9.5, 9.5, -1)
    limb(img, sx, sy, kx, ky, r1, 2.6, R.coat, bias)
    limb(img, kx, ky, fx, fy, 2.4, 1.8, R.coat, bias - 0.05)
    limb(img, fx, fy - 0.3, fx + 3, fy - 0.6, 2.1, 1.7, R.coat, bias - 0.2)
    L.px(img, X(fx + 5), Y(0.4 + f[2]), R.steel[5])
  end
  local function draw(im, p)
    local cy, pitch = 19 + p.y, p.pitch or 0
    local cx = p.x or 0
    local bx, by = pol(cx, cy, pitch, 10)
    local hx, hy = pol(cx, cy, pitch + 180, 12)
    leg(im["far"], bx - 1, by - 2, p.f2, 3.6, -0.3)
    leg(im["far"], hx + 1, hy, p.h2, 4.4, -0.3)
    do -- whip tail
      local x, y, a = hx - 4, hy + 2, p.tail
      for i = 1, 5 do local x2, y2 = pol(x, y, a, 4); limb(im["far"], x, y, x2, y2, 2.2 - i * 0.28, 2 - i * 0.28, R.coat, -0.12); x, y = x2, y2; a = a - 9 end
    end
    local b = im["body"]
    limb(b, hx, hy, bx, by, 5.4, 7.6, R.coat, 0.04, function(t, s, i)
      if t > 0.42 and t < 0.92 and s > -0.25 and s < 0.62 then
        local rib = math.floor(t * 22 - s * 1.2) % 3
        if rib == 0 then return R.coat[math.max(1, i - 2)] end
        if t > 0.6 and t < 0.82 and s > 0 then return R.red[L.clamp(i - 1, 1, 4)] end -- raw flank
      end
    end)
    for i = 0, 6 do -- fungus along the spine; it heats up before a leap
      local x, y = L.lerp(hx, bx, i / 6), L.lerp(hy + 5, by + 7, i / 6)
      local h = 2.5 + (i % 3) * 1.6
      local x2, y2 = pol(x, y - 1, 104 + pitch, h)
      limb(b, x, y - 1, x2, y2, 1.9, 1, R.moss, 0.12)
      if p.hot then dot(im["glow"], x2, y2, 2, 2, HOT) end
    end
    leg(im["near"], hx, hy - 0.5, p.h1, 5, 0.02)
    leg(im["near"], bx - 2, by - 2.5, p.f1, 4, 0.02)
    -- Neck, collar and head
    local h = im["head"]
    local kx, ky = p.head[1] + cx, p.head[2] + p.y
    local a = p.head[3]
    limb(h, bx, by + 2, kx, ky, 5.6, 4.2, R.coat, 0.02, function(t, s, i) if t > 0.35 and t < 0.56 then return R.rust[L.clamp(i, 1, 5)] end end)
    local jx, jy = pol(kx, ky - 1.5, a - (p.jaw or 6), 10.5)
    limb(h, kx + 1, ky - 1.8, jx, jy, 2.4, 1.3, R.coat, -0.2)
    local sx, sy = pol(kx, ky + 0.5, a, 11)
    limb(h, kx, ky, kx + 1, ky + 0.6, 5, 4.6, R.coat, 0.1)
    limb(h, kx, ky + 0.5, sx, sy, 3.7, 2.2, R.coat, 0.1)
    for i = 0, 3 do -- teeth
      local tx, ty = pol(kx, ky - 2.4, a, 4.5 + i * 2)
      L.px(h, X(tx), Y(ty), R.steel[6]); if p.jaw and p.jaw > 15 then L.px(h, X(tx), Y(ty) + 1, R.steel[5]) end
    end
    dot(h, sx + 0.6, sy + 1, 2, 2, INK)
    local ex, ey = pol(kx - 2.5, ky + 3.5, p.ear or 128, 6)
    limb(h, kx - 1.5, ky + 3, ex, ey, 2, 0.8, R.coat, 0)
    local gx, gy = pol(kx + 1, ky + 1.6, a, 2)
    dot(p.dead and h or im["glow"], gx, gy, 3, 2, p.dead and INK or p.hot and HOT or CORE)
    if p.hot then dot(im["glow"], gx, gy, 1, 1, R.steel[6]) end
  end
  local function trot(n)
    local f = {}
    for i = 0, n - 1 do
      local a = i / n * math.pi * 2
      local function foot(c, q) local s = math.sin(q); return { c + 7.5 * math.cos(q), s < 0 and -s * 5.5 or 0 } end
      f[#f+1] = { y = math.abs(math.sin(a)) * 1.4 - 0.4, pitch = math.sin(a * 2) * 1.5, f1 = foot(7, a), h2 = foot(-14, a + 0.4), f2 = foot(9, a + math.pi), h1 = foot(-12, a + math.pi + 0.4),
        head = { 19, 23 + math.cos(a * 2) * 0.8, -12 }, tail = 168 + math.sin(a) * 9, jaw = 9 }
    end
    return f
  end
  local C = { x = -3, y = -5, pitch = -7, f1 = {11,0}, f2 = {14,0}, h1 = {-10,0}, h2 = {-7,0}, head = {17, 21, -4}, tail = 150, jaw = 12, hot = true, ear = 160 }
  local J = { y = 1, pitch = 13, f1 = {23,14}, f2 = {20,18}, h1 = {-26,4}, h2 = {-23,1}, head = {20, 28, 4}, tail = 196, jaw = 38, hot = true, ear = 165 }
  local S = { y = -2, pitch = -4, f1 = {9,0}, f2 = {12,0}, h1 = {-13,0}, h2 = {-10,0}, head = {18, 14, -34}, tail = 205, jaw = 20 }
  local D = { y = -11, pitch = 0, f1 = {20,0}, f2 = {17,3}, h1 = {-20,0}, h2 = {-23,2}, head = {21, 17, -8}, tail = 184, jaw = 26, dead = true, ear = 190 }
  local H = { y = 2, pitch = 12, f1 = {12,6}, f2 = {15,9}, h1 = {-13,0}, h2 = {-9,0}, head = {15, 30, 34}, tail = 214, jaw = 34, ear = 175 }
  build("hound", 104, 60, 50, 52, {"far","body","near","head","glow"}, {
    { "run", 70, trot(8) },
    { "tell", 90, { mix(trot(8)[1], C, 0.6), C, with(C, { x = -4, y = -6, jaw = 18 }) } },
    { "leap", 90, { J, with(J, { pitch = -6, f1 = {24,7}, f2 = {21,9}, h1 = {-23,11}, h2 = {-20,14}, head = {21, 22, -10}, jaw = 28 }) } },
    { "rest", 160, { S, with(S, { y = -3, head = {18, 12.5, -36}, jaw = 26 }) } },
    { "hurt", 110, { H } },
    { "death", 90, { with(H, { dead = true }), with(mix(H, D, 0.5), { dead = true }), with(D, { y = -10, head = {21, 20, 6} }), D } },
  }, draw)
end

-- SCAVENGER ----------------------------------------------------------------------------------------
do
  local function leg(img, hx, hy, f, bias)
    local kx, ky, fx, fy = ik(hx, hy, f[1], f[2] + 4, 13, 13, 1)
    limb(img, hx, hy, kx, ky, 4.2, 3.4, R.dusk, bias)
    limb(img, kx, ky, fx, fy, 3.3, 2.8, R.stone, bias - 0.12, function(t, s, i) if t > 0.5 and t < 0.58 or t > 0.75 and t < 0.83 then return R.coat[L.clamp(i - 1, 1, 6)] end end)
    limb(img, fx - 1, fy - 1.6, fx + 4.5, fy - 2 + (f[3] or 0), 2.9, 2.2, R.coat, bias - 0.25)
  end
  local function draw(im, p)
    local hx, hy, up = p.hip[1], p.hip[2], 90 - p.lean
    local nx, ny = pol(hx, hy, up, 20)
    local sx, sy = pol(hx, hy, up, 16)
    local g = p.gun -- {x, y, angle} of the grip
    local function along(d, o) local x, y = pol(g[1], g[2], g[3], d); return pol(x, y, g[3] + 90, o or 0) end
    leg(im["far"], hx - 1, hy, p.bf, -0.22)
    local fx, fy = along(13, -1)
    local ex, ey, ax, ay = ik(sx + 1, sy, fx, fy, 11, 11, -1)
    limb(im["far"], sx + 1, sy, ex, ey, 3.8, 3, R.moss, -0.3)
    limb(im["far"], ex, ey, ax, ay, 2.8, 2.4, R.coat, -0.2)
    leg(im["near"], hx + 1, hy, p.ff, 0.02)
    local b = im["body"]
    limb(b, hx, hy, sx, sy, 5.5, 7, R.dusk, 0)
    -- Ragged moss-green poncho
    local sw = p.sway or 0
    local tl, tr = nx - 5, nx + 5
    local pts = { {X(tl), Y(ny)}, {X(tr), Y(ny)}, {X(sx + 10), Y(sy - 3)}, {X(hx + 9 + sw * 0.4), Y(hy - 3)} }
    for i = 0, 5 do pts[#pts+1] = { X(hx + 7 - i * 3.3 + sw * (0.4 + i * 0.1)), Y(hy - (i % 2 == 0 and 8 or 3) + math.abs(sw) * 0.15) } end
    pts[#pts+1] = {X(sx - 10), Y(sy - 4)}
    L.poly(b, pts, function(x, y, u)
      local fold = math.sin(u * 11 + (y - Y(ny)) * 0.09)
      local i = 3 + (y < Y(sy) and 1 or 0) + (u > 0.6 and 1 or 0) + (fold > 0.5 and 1 or fold < -0.55 and -1 or 0) - (u < 0.12 and 1 or 0)
      if L.noise(x, y, 5, 7) > 0.8 then return R.coat[3] end
      return R.moss[L.clamp(i - 1, 1, 5)]
    end)
    limb(b, sx - 8, sy + 1, sx - 3, sy + 3, 3.6, 3.2, R.steel, -0.05)                        -- shoulder plate
    limb(b, nx - 4, ny - 1, nx + 5, ny - 1.5, 3.4, 3.2, R.coat, 0)                             -- cowl
    -- Bucket helmet with a slit
    local h = im["head"]
    local qx, qy = pol(nx + 1 + (p.head or 0), ny + 7, 90 - p.lean * 0.6, 0)
    local tilt = -(p.tilt or 0)
    rbox(h, qx, qy, tilt, 14, 15, function(u, v)
      if (v == 0 and (u < 2 or u > 11)) or (v == 1 and (u < 1 or u > 12)) then return nil end
      if v >= 5 and v <= 7 and u > 4 then return INK end
      local c = R.steel[L.clamp((u < 3 and 2 or u < 8 and 4 or u < 12 and 3 or 2) + (v < 2 and 1 or v > 12 and -1 or 0), 1, 6)]
      if L.noise(u, v, 5, 9) > 0.62 then c = R.rust[u < 6 and 3 or 2] end
      if v > 9 and u > 8 and v % 2 == 0 then c = INK end
      return c
    end)
    limb(h, qx - 4, qy + 7, qx - 9, qy + 13, 0.9, 0.6, R.steel, 0)                             -- aerial
    local vx, vy = pol(qx, qy + 1.4, tilt, 3.5)
    if not p.dead then dot(im["glow"], vx, vy, 3, 2, p.hot and HOT or CORE) end
    -- Long gun from pipe and scope
    local r = im["gun"]
    local function part(d0, d1, o, th, ramp, bias) local x0, y0 = along(d0, o); local x1, y1 = along(d1, o); limb(r, x0, y0, x1, y1, th, th, ramp, bias) end
    part(-12, -3, -1.5, 2.4, R.rust, 0); part(-4, 9, 0, 2.4, R.steel, -0.12); part(9, 28, 0.6, 1.3, R.steel, 0.02)
    part(0, 6, 3.6, 1.4, R.teal, 0); part(12, 17, -1, 1.7, R.rust, 0); part(26, 29, 0.6, 1.9, R.steel, -0.1)
    if p.charge then
      local mx, my = along(30, 0.6)
      for i = 0, 3 do local ox, oy = along(12 + i * 5, 0.6); dot(im["glow"], ox, oy, 2, 1, p.charge > i / 4 and HOT or DIM) end
      limb(im["glow"], mx, my, mx, my, 1.4 + p.charge * 2.2, 1.4 + p.charge * 2.2, {DIM, HOT, HOT, CORE}, 0.1)
    end
    if p.flash then
      local mx, my = along(33, 0.6)
      for i = 0, 7 do local x2, y2 = pol(mx, my, i * 45, i == 0 and 13 or i % 2 == 0 and 8 or 5); limb(im["glow"], mx, my, x2, y2, 2.4, 0.6, {HOT, CORE, R.steel[6]}, 0.25) end
    end
    local tx, ty = along(0, -2)
    local e2x, e2y, a2x, a2y = ik(sx - 3, sy, tx, ty, 11, 11, -1)
    limb(im["arm"], sx - 3, sy, e2x, e2y, 4, 3.2, R.moss, 0.02)
    limb(im["arm"], e2x, e2y, a2x, a2y, 3, 2.5, R.coat, 0)
  end
  local I = { hip = {0,26}, lean = 5, ff = {6,0}, bf = {-8,0}, gun = {4,28,-24}, sway = -1 }
  local AIM = { hip = {-2,25}, lean = 8, ff = {9,0}, bf = {-10,0}, gun = {5,41,0}, sway = -2, hot = true }
  local idle, walk = {}, {}
  for i = 0, 3 do local s = math.sin(i / 4 * math.pi * 2); idle[#idle+1] = with(I, { hip = {0, 25.8 + s * 0.6}, gun = {4, 27.8 + s, -24 + s}, sway = -1 + s }) end
  for i = 0, 5 do
    local a = -i / 6 * math.pi * 2 -- it only ever backs away, so the cycle runs in reverse
    local function foot(q) local s = math.sin(q); return { 10 * math.cos(q), s < 0 and -s * 5 or 0 } end
    walk[#walk+1] = with(I, { hip = {0, 25 + math.abs(math.sin(a)) * 1.6}, ff = foot(a), bf = foot(a + math.pi), gun = {4, 29, -14}, sway = 3 + math.sin(a * 2) })
  end
  local HU = { hip = {-3,25}, lean = -17, ff = {9,2}, bf = {-7,0}, gun = {3,36,34}, sway = 4, tilt = 14, head = -1 }
  local K = { hip = {-3,15}, lean = 16, ff = {9,0}, bf = {-13,1}, gun = {9,14,-20}, sway = -3, dead = true, tilt = -10 }
  local D = { hip = {-6,6}, lean = 78, ff = {-20,1}, bf = {-24,2}, gun = {20,4,-2}, sway = -4, dead = true, tilt = -58, head = 3 }
  build("scavenger", 128, 88, 52, 78, {"far","near","body","head","gun","arm","glow"}, {
    { "idle", 160, idle }, { "walk", 90, walk },
    { "tell", 120, { with(mix(I, AIM, 0.6), { charge = 0.1, hot = true }), with(AIM, { charge = 0.4 }), with(AIM, { charge = 0.7, hip = {-3,25} }), with(AIM, { charge = 1, hip = {-3,24.6} }) } },
    { "fire", 90, { with(AIM, { hip = {-5,25}, lean = -4, gun = {1,42,9}, flash = true, sway = 3 }), with(AIM, { hip = {-4,25}, lean = 0, gun = {2,40,5}, hot = false, sway = 1 }), with(mix(AIM, I, 0.6), { hot = false }) } },
    { "hurt", 110, { HU, mix(HU, I, 0.4) } },
    { "death", 95, { with(HU, { dead = true }), mix(HU, K, 0.7), K, mix(K, D, 0.5), D } },
  }, draw)
end

-- BRUTE --------------------------------------------------------------------------------------------
do
  local function leg(img, hx, hy, f, bias)
    local kx, ky, fx, fy = ik(hx, hy, f[1], f[2] + 5, 14, 13, 1)
    limb(img, hx, hy, kx, ky, 8.5, 6.4, R.dusk, bias)
    limb(img, kx, ky, fx, fy, 6.2, 5.6, R.stone, bias - 0.08)
    limb(img, kx + 1, ky, kx + 2, ky - 3, 5.2, 4.6, R.rust, bias - 0.1)
    limb(img, fx - 2, fy - 1.6, fx + 6, fy - 2, 4.4, 3.4, R.steel, bias - 0.3)
  end
  local function door(img, d) -- car door: {x, y, angle}
    rbox(img, d[1], d[2], d[3], 24, 52, function(u, v)
      if v < 20 then
        local edge = 6 - v * 0.3
        if u < edge then return nil end
        if v > 3 and v < 18 and u > edge + 3 and u < 20 then -- broken window with bars
          return (u % 5 == 0 and R.steel[3]) or (L.noise(u, v, 4, 15) > 0.55 and R.teal[3]) or nil
        end
      end
      local c = R.teal[(v < 22 or u < 2) and 4 or v > 42 and 2 or 3]
      if u == 23 then c = R.teal[1] elseif u == 22 then c = R.teal[5] end
      if v == 24 or v == 46 then c = R.teal[1] elseif v == 25 then c = R.teal[5] end
      if v > 28 and v < 32 and u > 3 and u < 10 then c = v == 28 and INK or R.steel[5] end
      local n = L.noise(u, v, 8, 16) * 0.6 + L.noise(u, v, 3, 17) * 0.4
      if n > 0.6 then c = R.rust[n > 0.7 and 4 or 3] end
      if (u == 4 or u == 19) and v % 10 == 4 and v > 20 then c = R.steel[5] end
      return c
    end)
  end
  local function draw(im, p)
    local hx, hy, up = p.hip[1], p.hip[2], 90 - p.lean
    local sx, sy = pol(hx, hy, up, 25)
    leg(im["far"], hx - 3, hy, p.bf, -0.26)
    do -- far arm carries the door
      local ex, ey, ax, ay = ik(sx + 6, sy - 3, p.door[1] - 3, p.door[2] + 2, 15, 15, -1)
      limb(im["far"], sx + 6, sy - 3, ex, ey, 7, 5.6, R.coat, -0.26); limb(im["far"], ex, ey, ax, ay, 5.6, 5, R.coat, -0.26)
    end
    leg(im["near"], hx + 3, hy, p.ff, 0)
    local b = im["body"]
    limb(b, hx, hy + 1, sx, sy, 12.5, 17.5, R.coat, 0.04, function(t, s, i) -- bare scarred back
      if s < -0.2 and math.abs((t * 7) % 1 - 0.5) < 0.08 and s > -0.75 then return R.red[L.clamp(i - 1, 1, 4)] end
      if t < 0.12 then return R.dusk[math.min(3, i)] end
      local strap = t - 0.55 - s * 0.35
      if math.abs(strap) < 0.07 then return R.steel[L.clamp(i - 1, 1, 5)] end
    end)
    for i = 0, 5 do -- moss and spikes on the hump
      local x, y = pol(sx, sy, 86 + i * 17, 16.5)
      local x2, y2 = pol(x, y, 86 + i * 17, 3 + i % 2 * 3)
      limb(b, x, y, x2, y2, 2.6, 0.9, i % 2 == 0 and R.moss or R.steel, 0.1)
    end
    if p.open then -- the exposed core tells you it is safe to hit
      local cx, cy = pol(hx, hy, up, 15)
      limb(im["glow"], cx + 8, cy, cx + 8, cy - 1, 4.4, 4.2, R.teal, 0.12)
    end
    local h = im["head"]
    local qx, qy = sx + 15 + (p.head and p.head[1] or 0), sy + 10 + (p.head and p.head[2] or 0)
    limb(h, sx + 6, sy + 4, qx, qy, 8, 7.4, R.coat, -0.06)
    rbox(h, qx + 3, qy, -p.lean * 0.4, 13, 15, function(u, v) -- welding mask
      if (v == 0 or v == 14) and (u == 0 or u == 12) then return nil end
      if v > 3 and v < 8 and u > 4 and u < 12 then return INK end
      if v > 9 and u > 3 and u % 2 == 0 then return INK end
      return plate(13, 15, R.steel, 3, 21, 0.62)(u, v)
    end)
    if not p.dead then dot(im["glow"], qx + 5, qy + 2, 4, 2, p.hot and HOT or CORE) end
    if p.open or p.dead then door(im["far"], p.door) else door(im["door"], p.door) end
    -- Hammer: engine block on an axle
    local g = p.ham -- {x, y, angle}
    local function along(d) return pol(g[1], g[2], g[3], d) end
    local a0x, a0y = along(-12); local a1x, a1y = along(36)
    limb(im["hammer"], a0x, a0y, a1x, a1y, 2.4, 2.4, R.rust, 0)
    local bx, by = along(42)
    rbox(im["hammer"], bx, by, g[3], 20, 32, function(u, v)
      local c = plate(20, 32, R.steel, 3, 24, 0.6)(u, v)
      if u % 5 == 2 and v > 4 and v < 28 then c = INK end
      if v < 4 or v > 27 then c = R.steel[v < 4 and 5 or 2] end
      return c
    end)
    if p.heat then
      rbox(im["glow"], bx, by, g[3], 20, 32, function(u, v)
        if v > 32 - 26 * p.heat then return (u % 5 == 2 and v > 4 and v < 28) and CORE or (u + v) % 7 < 2 + p.heat * 4 and HOT or DIM end
      end)
    end
    if p.slam then
      for i = 0, 8 do local x, y = 40 + i * 6, 1; local x2, y2 = pol(x, y, 60 + i * 9, 7 + (i % 3) * 7 * p.slam); limb(im["glow"], x, y, x2, y2, 2.8, 0.6, {DIM, HOT, CORE}, 0.2) end
    end
    local ex, ey, ax, ay = ik(sx - 4, sy, g[1], g[2], 17, 17, p.elbow or -1)
    limb(im["arm"], sx - 4, sy, ex, ey, 8.4, 6.6, R.coat, 0.06)
    limb(im["arm"], ex, ey, ax, ay, 6.8, 5.6, R.coat, 0.02, function(t, s, i) if t > 0.4 and t < 0.85 then return R.steel[L.clamp(i - 1, 1, 5)] end end)
    limb(im["arm"], ax, ay, ax + 1, ay, 5, 4.8, R.rust, -0.05)
    limb(im["arm"], sx - 9, sy + 4, sx, sy + 7, 6.4, 6, R.steel, -0.08, function(t, s, i) if L.noise(t * 14, s * 6, 4, 27) > 0.6 then return R.rust[L.clamp(i, 1, 4)] end end) -- tyre-iron pauldron
  end
  local I = { hip = {-5,30}, lean = 20, ff = {7,0}, bf = {-14,0}, door = {23,27,0}, ham = {-12,26,196} }
  local idle, walk = {}, {}
  for i = 0, 3 do local s = math.sin(i / 4 * math.pi * 2); idle[#idle+1] = with(I, { hip = {-5, 29.6 + s * 0.8}, door = {23, 27 + s * 0.8, 0}, ham = {-12, 25.6 + s, 196} }) end
  for i = 0, 7 do
    local a = i / 8 * math.pi * 2
    local function foot(c, q) local s = math.sin(q); return { c + 11 * math.cos(q), s < 0 and -s * 5 or 0 } end
    local s = math.abs(math.sin(a))
    walk[#walk+1] = with(I, { hip = {-4, 28.6 + s * 2}, lean = 22, ff = foot(-2, a), bf = foot(-5, a + math.pi), door = {24, 27 + s * 1.5, math.sin(a) * 2}, ham = {-13 - math.cos(a) * 3, 25 + s, 195 + math.cos(a) * 3} })
  end
  local T1 = { hip = {-6,29}, lean = 8, ff = {9,0}, bf = {-15,0}, door = {23,27,-3}, ham = {-24,58,142}, elbow = 1, hot = true, heat = 0.35 }
  local T2 = with(T1, { hip = {-8,31}, lean = 0, ham = {-22,70,126}, heat = 0.7, door = {22,28,-4} })
  local S1 = { hip = {4,25}, lean = 42, ff = {18,0}, bf = {-15,0}, door = {-13,26,14}, ham = {42,27,-20}, hot = true, heat = 1, slam = 1, open = true }
  local O = { hip = {1,24}, lean = 46, ff = {17,0}, bf = {-15,0}, door = {-16,24,18}, ham = {38,26,-18}, open = true, head = {0,-3} }
  local D = { hip = {-8,12}, lean = 76, ff = {-20,0}, bf = {-26,2}, door = {-24,14,74}, ham = {38,14,-4}, dead = true, head = {2,-6} }
  build("brute", 224, 136, 100, 124, {"far","near","body","head","door","hammer","arm","glow"}, {
    { "idle", 180, idle }, { "walk", 100, walk },
    { "tell", 150, { mix(I, T1, 0.55), T1, T2, with(T2, { heat = 1, ham = {-24,71,130}, hip = {-9,31} }) } },
    { "slam", 55, { S1, with(S1, { slam = 0.5, heat = 0.7 }) } },
    { "rest", 200, { with(O, { heat = 0.3 }), O, with(O, { hip = {1,23}, head = {0,-5} }), with(O, { hip = {-1,26}, lean = 34, ham = {30,28,-24} }) } },
    { "death", 120, { with(O, { open = false, dead = true, lean = 24, hip = {-3,28}, ham = {30,24,-10} }), with(O, { open = false, dead = true, hip = {-3,18}, ff = {12,0} }), with(mix(O, D, 0.5), { open = false, dead = true }), D, with(D, { hip = {-8,11} }) } },
  }, draw)
end

-- BOSS: SALVAGE MACHINE ------------------------------------------------------------------------------
do
  local function leg(img, hx, hy, f, bias, hot)
    local kx, ky, fx, fy = ik(hx, hy, f[1], f[2] + 7, 21, 20, f[3] or 1)
    limb(img, hx, hy, kx, ky, 7.6, 6, R.steel, bias - 0.3, function(t, s, i) if t > 0.3 and t < 0.75 and math.abs(s) < 0.28 then return R.rust[L.clamp(i, 1, 5)] end end)
    limb(img, kx, ky, fx, fy, 5.4, 4.6, R.steel, bias - 0.24)
    limb(img, kx + 3, ky - 3, fx + 3, fy + 2, 1.7, 1.7, R.glow, bias - 0.3) -- hydraulic ram
    limb(img, kx, ky, kx, ky + 0.1, 5.4, 5.4, R.rust, bias - 0.05)
    limb(img, kx, ky, kx, ky + 0.1, 2, 2, R.steel, bias + 0.1)
    rbox(img, fx, fy - 3.5, 0, 24, 8, function(u, v) if v < 3 and (u < 4 - v or u > 19 + v) then return nil end; return plate(24, 8, R.steel, bias < -0.1 and 2 or 3, 31, 0.6)(u, v) end)
    if hot then return fx, fy end
  end
  local function draw(im, p)
    local y, tilt = p.y or 0, p.tilt or 0
    local function at(x, yy) local ca, sa = math.cos(rad(tilt)), math.sin(rad(tilt)); return (p.x or 0) + x * ca - (yy - 44) * sa, 44 + y + x * sa + (yy - 44) * ca end
    local f = p.feet
    local ax, ay = at(-30, 38); leg(im["far"], ax + 6, ay, f[2], -0.32)
    ax, ay = at(24, 38); leg(im["far"], ax + 6, ay, f[4], -0.32)
    local h = im["hull"]
    -- Exhausts
    for i = 0, 1 do local x0, y0 = at(-44 + i * 7, 60); local x1, y1 = at(-46 + i * 7, 84 - i * 5); limb(im["far"], x0, y0, x1, y1, 2.6, 2.6, R.rust, -0.05) end
    -- Hopper full of junk; the lid opens for the volley
    local ox, oy = at(-20, 72)
    if (p.open or 0) > 0 then
      for i = 0, 4 do local jx, jy = at(-34 + i * 7, 82 + (i * 5) % 7 * p.open); limb(im["glow"], jx, jy, jx + 2, jy + 1, 3.6, 3, {DIM, HOT, HOT, CORE}, i % 2 * 0.1) end
    end
    rbox(h, ox, oy, tilt, 44, 20, function(u, v)
      if u < v * 0.35 or u > 43 - v * 0.35 then return nil end
      if u % 11 == 5 then return R.steel[2] end
      return plate(44, 20, R.moss, 2, 34, 0.6)(u, v)
    end)
    local lx, ly = at(-20 - (p.open or 0) * 20, 83 + (p.open or 0) * 7)
    rbox(h, lx, ly, tilt + (p.open or 0) * 62, 44, 5, plate(44, 5, R.steel, 3, 35, 0.62))
    -- Hull cut from a Line 4 carriage
    local bx, by = at(-4, 52)
    rbox(h, bx, by, tilt, 88, 32, function(u, v)
      if (v < 2 or v > 29) and (u < 2 or u > 85) then return nil end
      local c = plate(88, 32, R.steel, 3, 37, 0.63)(u, v)
      local win = u > 6 and u < 66 and (u - 6) % 21 < 16 and v > 4 and v < 14
      if win then c = ((u - 6) % 21 == 0 or v == 5) and INK or L.noise(u, v, 6, 39) > 0.55 and INK or ((u + v) % 17 < 4 and R.teal[4] or R.teal[2]) end
      if v >= 16 and v < 19 and L.noise(u, v, 6, 40) < 0.72 then c = R.red[v == 16 and 4 or 3] end
      if v >= 19 and v < 26 and L.noise(u, v, 7, 41) < 0.6 then c = R.red[2] end
      if v == 27 and u % 6 == 2 then c = R.steel[5] end
      if u == 28 or u == 58 then c = v > 14 and INK or c end
      return c
    end)
    local gx, gy = at(-4, 36)
    rbox(h, gx, gy, tilt, 76, 8, plate(76, 8, R.rust, 2, 43, 0.9)) -- chassis
    for i = 0, 3 do local mx, my = at(-34 + i * 17, 35.5); L.line(h, L.round(X(mx)), L.round(Y(my)), L.round(X(mx)), L.round(Y(my)) + 3 + i * 3 % 7, R.moss[3]) end
    -- Cab with one big lamp
    local cx, cy = at(26, 77)
    rbox(h, cx, cy, tilt, 34, 24, function(u, v)
      if u > 26 and v < (u - 26) * 1.1 then return nil end
      if v > 3 and v < 9 and u > 3 and u < 13 then return (u + v) % 6 < 2 and R.teal[4] or R.teal[2] end
      return plate(34, 24, R.coat, 3, 45, 0.58)(u, v)
    end)
    local ex, ey = at(37, 75)
    limb(im["cab"], ex, ey, ex + 2, ey, 8, 7.4, R.steel, -0.05)
    if p.lamp == "off" then limb(im["cab"], ex + 2, ey, ex + 3, ey, 5, 5, R.stone, -0.1)
    else
      limb(im["glow"], ex + 2, ey, ex + 3, ey, 5.2, 5.2, p.lamp == "hot" and {DIM, HOT, HOT, CORE} or {R.glow[1], CORE, CORE, R.steel[6]}, 0.12)
    end
    for i = 0, 2 do limb(im["cab"], ex - 1, ey + 9 - i * 0.1, ex + 7 - i * 3, ey + 9.5 - i * 0.2, 1.2, 1.2, R.steel, 0) end
    -- Near legs
    ax, ay = at(-32, 38); leg(im["near"], ax, ay, f[1], 0)
    ax, ay = at(22, 38); leg(im["near"], ax, ay, f[3], 0)
    if p.legs then for _, k in ipairs{1, 3} do dot(im["glow"], f[k][1], f[k][2] + 3, 22, 3, HOT); dot(im["glow"], f[k][1], f[k][2] + 8, 8, 2, DIM) end end
    -- Plough
    local q = p.plough or 0 -- raises the blade
    local px, py = at(47, 25 + q)
    local hx, hy = at(30, 40)
    limb(im["plough"], hx, hy, px - 3, py + 4, 3.4, 3, R.rust, 0)
    rbox(im["plough"], px, py, tilt - 5, 15, 46, function(u, v)
      local curve = math.floor(((v - 20) / 23) ^ 2 * 7)
      if u < curve or u > curve + 8 then return nil end
      local k = u - curve
      local c = R.steel[k == 8 and 6 or k > 5 and 4 or k > 2 and 3 or 2]
      if v > 41 then c = R.steel[5] end
      if (v // 6) % 2 == 0 and k > 2 and k < 8 then c = R.glow[1] end -- hazard bands
      if L.noise(u, v, 6, 47) > 0.62 then c = R.rust[3] end
      return c
    end)
    if p.heat then rbox(im["glow"], px, py, tilt - 5, 15, 46, function(u, v)
      local curve = math.floor(((v - 20) / 23) ^ 2 * 7)
      local k = u - curve
      if k >= 5 and k <= 8 and v > 46 - 46 * p.heat then return k == 8 and CORE or k > 5 and HOT or DIM end
    end) end
    for _, s in ipairs(p.sparks or {}) do
      for i = 0, 4 do local x2, y2 = pol(s[1], s[2], i * 72 + s[3], 7); limb(im["glow"], s[1], s[2], x2, y2, 1.2, 0.5, {CORE, R.steel[6]}, 0.2) end
    end
  end
  local FEET = { {-36,0}, {-22,0}, {26,0}, {38,0} }
  local I = { y = 0, feet = FEET, lamp = "on", plough = 2 }
  local idle, charge = {}, {}
  for i = 0, 3 do local s = math.sin(i / 4 * math.pi * 2); idle[#idle+1] = with(I, { y = s * 1.2 - 1, plough = 2 + s }) end
  for i = 0, 5 do
    local a = i / 6 * math.pi * 2
    local function foot(c, q) local s = math.sin(q); return { c + 15 * math.cos(q), s < 0 and -s * 9 or 0 } end
    charge[#charge+1] = { y = math.abs(math.sin(a)) * 3 - 4, tilt = -4, feet = { foot(-34, a), foot(-22, a + math.pi), foot(22, a + math.pi * 0.9), foot(34, a - 0.3) }, lamp = "hot", plough = 0, heat = 1 }
  end
  local ST = { y = -7, tilt = -5, feet = { {-38,0}, {-20,0}, {30,0}, {42,0} }, lamp = "off", plough = 10 }
  local CR = { y = -17, tilt = 0, feet = { {-42,0,-1}, {-24,0}, {32,0}, {44,0} }, lamp = "hot", legs = true, plough = 13 }
  local UP = { y = 3, tilt = 9, feet = { {-40,-2}, {-26,0}, {18,5}, {30,8} }, lamp = "hot", legs = true, plough = 6 }
  local DN = { y = 2, tilt = -7, feet = { {-32,9}, {-20,11}, {26,1}, {38,0} }, lamp = "hot", legs = true, plough = 8 }
  local VO = { y = -5, tilt = 3, feet = FEET, lamp = "hot", plough = 4 }
  local DE = { y = -24, tilt = -9, feet = { {-46,0,-1}, {-30,0}, {38,0}, {50,0} }, lamp = "off", plough = 25 }
  build("boss", 240, 176, 118, 160, {"far","hull","cab","near","plough","glow"}, {
    { "wake", 220, { with(DE, { y = -20, tilt = 0 }), with(I, { y = -12, lamp = "off", plough = 9 }), with(I, { y = -5 }), I } },
    { "idle", 170, idle },
    { "tellCharge", 130, { with(I, { y = -3, lamp = "hot", plough = 0, heat = 0.35 }), with(I, { x = -2, y = -5, tilt = -2, lamp = "hot", plough = -1, heat = 0.7 }), with(I, { x = -4, y = -6, tilt = -3, lamp = "hot", plough = -1, heat = 1 }) } },
    { "charge", 60, charge },
    { "stunned", 130, { with(ST, { sparks = {{40,78,0},{-10,70,30}} }), with(ST, { y = -8 }), with(ST, { sparks = {{12,58,20},{46,40,50}} }), with(ST, { y = -8, sparks = {{-30,84,10}} }) } },
    { "tellLeap", 130, { with(mix(I, CR, 0.6), { legs = true, lamp = "hot" }), CR, with(CR, { y = -19 }) } },
    { "leap", 120, { UP, with(mix(UP, DN, 0.5), { legs = true }), DN } },
    { "rest", 150, { with(CR, { y = -15, legs = false, lamp = "on" }), with(I, { y = -8, plough = 6 }), with(I, { y = -3 }) } },
    { "tellVolley", 120, { with(VO, { open = 0.35 }), with(VO, { open = 0.75, y = -7 }), with(VO, { open = 1, y = -8 }) } },
    { "volley", 120, { with(VO, { open = 1, y = -11, lamp = "on" }), with(VO, { open = 0.5, y = -4, lamp = "on" }), I } },
    { "death", 160, { with(ST, { y = -4, tilt = 5, sparks = {{40,78,0},{-10,70,30},{10,40,10}} }), with(ST, { y = -10, tilt = -3, sparks = {{-30,60,0},{30,50,30}} }), with(ST, { y = -17, tilt = -7, sparks = {{0,60,0}} }), DE, with(DE, { sparks = {{36,50,0}} }), DE } },
  }, draw)
end

-- MAGPIE ------------------------------------------------------------------------------------------
-- A salvage drone in the bird's colours: black hood, white belly and shoulder, a long tail with a teal sheen.
local HULL = {INK, R.dusk[1], R.dusk[2], R.dusk[2], R.dusk[3]}
local function canister(shape, glow, x, y, a, light) -- a paint tin with a fuse box on its lid
  rbox(shape, x, y, a, 11, 13, function(u, v)
    if v < 2 then return R.steel[v == 0 and 5 or 3] end
    if v == 5 or v == 11 then return R.steel[4] end
    local i = u < 2 and 2 or u < 4 and 4 or u < 8 and 3 or 2
    return v > 11 and R.steel[2] or R.rust[i]
  end)
  local lx, ly = pol(x, y, a + 90, 7)
  dot(light > 0 and glow or shape, lx, ly, 3, 2, light > 1 and CORE or light > 0 and HOT or DIM)
  if light > 1 then for _, d in ipairs{{-3,0},{3,0},{0,2}} do dot(glow, lx + d[1], ly + d[2], 1, 1, HOT) end end
end
do
  local function draw(im, p)
    local tilt, dy = p.tilt or 0, p.y or 0
    local function at(x, y) local ca, sa = math.cos(rad(tilt)), math.sin(rad(tilt)); return x * ca - (y - 11) * sa, 11 + dy + x * sa + (y - 11) * ca end
    local function part(img, x0, y0, x1, y1, ...) local ax, ay = at(x0, y0); local bx, by = at(x1, y1); limb(img, ax, ay, bx, by, ...) end
    local back, body, glow = im["far"], im["body"], im["glow"]
    -- Tail, claws and what they hold
    part(back, -9, 12, -27, 15, 2.6, 1.2, HULL, 0.1, function(t, s, i) if t > 0.3 and s < 0 then return R.teal[L.clamp(i, 2, 4)] end end)
    part(back, -25, 14, -29, 20, 1.6, 1, HULL, 0.1)
    if p.load then local x, y = at(0, -3 - (p.claw or 0) * 2); canister(back, glow, x, y, tilt * 0.5, p.light or 0) end
    for _, d in ipairs{-1, 1} do
      local o = (p.claw or 0) * 4 + (p.load and 0 or -2)
      part(im["claws"], d * 4, 5, d * (8 + o), 1, 1.5, 1.2, R.steel, 0)
      part(im["claws"], d * (8 + o), 1, d * (5 + o * 1.2), -5 + (p.load and 0 or 3), 1.2, 0.8, R.steel, 0.1)
    end
    -- Hull
    part(body, -8, 11, 8, 12, 7, 6.2, HULL, 0.05, function(t, s, i)
      if s > 0.3 then return R.steel[L.clamp(i + 2, 3, 6)] end
      if t > 0.12 and t < 0.6 and s > -0.35 and s < 0.2 then return R.steel[s < -0.2 and 6 or 5] end
      if t < 0.25 and s < -0.2 then return R.teal[L.clamp(i, 2, 4)] end
    end)
    part(body, 9, 13, 18, 10, 4.4, 1.2, HULL, 0.12)
    local ex, ey = at(11, 14)
    dot(p.eye == "off" and body or glow, ex, ey, 3, 3, p.eye == "off" and INK or p.eye == "hot" and HOT or CORE)
    if p.eye == "hot" then dot(glow, ex, ey, 1, 1, R.steel[6]) end
    -- Rotors
    for i, x in ipairs{-9, 9} do if not (p.lost and i <= p.lost) then
      part(body, x * 0.6, 16, x, 22, 1.4, 1.2, R.steel, 0)
      local hx, hy = at(x, 24)
      dot(body, hx, hy, 3, 3, R.steel[4])
      local w = ({12, 6, 11, 4})[((p.spin or 0) + i) % 4 + 1]
      if p.spin then for k = -w, w do local rx, ry = at(x + k, 25.5); L.px(glow, X(rx), Y(ry), math.abs(k) > w - 3 and R.steel[3] or R.steel[(k + i) % 3 == 0 and 6 or 5]) end end
    end end
    for _, s in ipairs(p.sparks or {}) do dot(glow, s[1], s[2], 2, 2, CORE); dot(glow, s[1] + s[3], s[2] + 3, 1, 1, R.steel[6]) end
    if p.piece then rbox(back, p.piece[1], p.piece[2], p.piece[3], 14, 2, function() return R.steel[5] end) end
  end
  local function fly(o) local f = {}; for i = 0, 3 do f[#f+1] = with({ y = math.sin(i / 4 * math.pi * 2), tilt = -3, spin = i, load = true }, o) end; return f end
  build("magpie", 80, 64, 40, 42, {"far","claws","body","glow"}, {
    { "fly", 80, fly{} }, { "empty", 80, fly{ load = false, tilt = 2 } },
    { "tell", 65, {
      { spin = 0, load = true, light = 1, eye = "hot", claw = 0.1 }, { spin = 1, load = true, light = 2, eye = "hot", claw = 0.3, y = -1 }, { spin = 2, load = true, light = 0, eye = "hot", claw = 0.4, y = -1 },
      { spin = 3, load = true, light = 2, eye = "hot", claw = 0.6, y = -2 }, { spin = 0, load = true, light = 0, eye = "hot", claw = 0.8, y = -2 }, { spin = 1, load = true, light = 2, eye = "hot", claw = 1, y = -3 } } },
    { "hurt", 100, { { tilt = 24, spin = 1, y = 1, claw = 1, sparks = {{6,20,3},{-8,14,-3}} } } },
    { "death", 85, { { tilt = -20, spin = 1, eye = "off", sparks = {{-6,20,3},{8,14,-3}} }, { tilt = -48, spin = 2, lost = 1, eye = "off", piece = {-14, 30, 30}, sparks = {{0,18,4}} },
      { tilt = -78, lost = 1, y = -2, eye = "off", piece = {-20, 34, 80}, sparks = {{4,12,-4}} }, { tilt = -100, lost = 1, y = -4, eye = "off", piece = {-24, 22, 140}, sparks = {{-4,8,3}} },
      { tilt = -164, lost = 2, y = -5, eye = "off", piece = {-26, 5, 172}, sparks = {{2,12,-3}} }, { tilt = -172, lost = 2, y = -6, eye = "off", piece = {-26, 1, 178} } } },
  }, draw)
end

-- PROJECTILES --------------------------------------------------------------------------------------
do
  local function one(kind, i) return { kind = kind, i = i } end
  build("shots", 40, 40, 20, 20, {"shape","glow"}, {
    { "bullet", 80, { one("bullet", 0) } }, { "slug", 80, { one("slug", 0), one("slug", 1) } },
    { "returned", 80, { one("returned", 0) } },
    { "junk", 80, { one("junk", 0), one("junk", 1), one("junk", 2), one("junk", 3) } },
    { "wave", 60, { one("wave", 0), one("wave", 1), one("wave", 2) } },
    { "breach", 60, { one("breach", 0), one("breach", 1) } },
  }, function(im, p)
    -- The hero's own shots get a dark outline, or they would vanish against a bright sky.
    local g = im[(p.kind == "bullet" or p.kind == "breach" or p.kind == "returned") and "shape" or "glow"]
    if p.kind == "bullet" then limb(g, -8, 0, 4, 0, 0.8, 2, {R.glow[1], CORE, R.steel[6]}, 0.2)
    elseif p.kind == "slug" then
      limb(g, -10 - p.i * 2, 0, 2, 0, 0.8, 4, {DIM, HOT, HOT}, 0); limb(g, 1, 0, 2, 0, 2.4, 2.4, {CORE, R.steel[6]}, 0.1)
    elseif p.kind == "breach" then
      limb(g, -18 + p.i * 3, 0, 6, 0, 0.6, 5, {R.teal[3], R.teal[4], R.teal[5]}, 0.1); limb(g, -8, 0, 8, 0, 1.4, 3.4, {R.teal[5], R.teal[6], R.steel[6]}, 0.2)
    elseif p.kind == "returned" then limb(g, -12, 0, 2, 0, 0.8, 4, {R.teal[4], R.teal[5], R.teal[6]}, 0.1); limb(g, 1, 0, 2, 0, 2.2, 2.2, {R.steel[6]}, 0)
    elseif p.kind == "junk" then -- a red-hot gear, tumbling
      for k = 0, 5 do local a = k * 60 + p.i * 15; local x, y = pol(0, 0, a, 7.5); limb(im["shape"], 0, 0, x, y, 2.4, 2, R.steel, 0) end
      limb(im["shape"], 0, 0, 0.1, 0, 6, 6, R.steel, -0.05)
      for k = 0, 5 do local x, y = pol(0, 0, k * 60 + p.i * 15, 7.6); dot(g, x, y, 3, 3, k % 2 == 0 and HOT or DIM) end
      limb(g, 0, 0, 0.1, 0, 2.6, 2.6, {DIM, HOT, CORE}, 0.1)
    else -- shockwave leaning into its travel (right)
      for k = 0, 5 do
        local x = -11 + k * 4
        local h = (6 + k * 3.4) * (0.8 + 0.2 * math.sin(p.i * 2.1 + k * 1.7))
        limb(im["shape"], x, -12, x + 2 + k * 0.7, -12 + h, 3.2, 1.2, k < 3 and R.stone or R.coat, 0.1)
        if k > 1 then limb(g, x + 3, -12, x + 5 + k * 0.6, -12 + h * 0.9, 1.7, 0.6, {DIM, HOT, CORE}, 0.2) end
      end
    end
  end)
end

-- EXPLOSIONS AND CHARGES ---------------------------------------------------------------------------
do
  -- A ball of fire that turns to smoke: heat 1..0, holes 0..1 open it up from the middle.
  local function ball(img, r, heat, holes, salt, cool)
    for y = -r - 6, r + 6 do for x = -r - 6, r + 6 do
      local d, n = math.sqrt(x * x + y * y), L.noise(x + 90, y + 90, 11, salt) * 0.6 + L.noise(x + 90, y + 90, 5, salt + 1) * 0.4
      local edge = r * (0.74 + n * 0.5)
      if d < edge and not (holes > 0 and n < holes * (1.1 - d / edge * 0.5)) then
        local t = heat * (1.25 - d / edge) + (n - 0.5) * 0.7
        local c = t > 0.82 and R.steel[6] or t > 0.62 and CORE or t > 0.42 and (cool and R.glow[1] or HOT) or t > 0.26 and (cool and R.coat[5] or DIM) or t > 0.14 and (cool and R.coat[4] or R.alarm[1]) or R.stone[L.clamp(L.round(2.4 + n * 3 - y / r * 1.4), 2, 6)]
        L.px(img, X(x), Y(-y), c)
      end
    end end
  end
  build("fx", 136, 120, 68, 60, {"shape","glow"}, {
    { "drop", 80, { { can = 0 } } },
    { "canister", 65, { { can = 0 }, { can = 90 }, { can = 180 }, { can = 270 } } },
    { "lit", 65, { { can = 0, light = 1 }, { can = 0, light = 2 } } },
    { "boom", 60, { { r = 18, heat = 1.3 }, { r = 38, heat = 1.05 }, { r = 46, heat = 0.75, holes = 0.12 }, { r = 49, heat = 0.42, holes = 0.36 }, { r = 50, heat = 0.12, holes = 0.52 }, { r = 50, heat = -0.2, holes = 0.62 }, { r = 49, heat = -0.4, holes = 0.7 } } },
    { "powder", 50, { { p = 0 }, { p = 1 }, { p = 2 }, { p = 3 }, { p = 4 } } }, -- thrown forward from the blade
  }, function(im, p)
    if p.can then canister(im["shape"], im["glow"], 0, 0, p.can, p.light or 0)
    elseif p.r then ball(im["glow"], p.r, p.heat, p.holes or 0, 5)
    else
      local g = im["glow"]
      for y = -34, 34 do for x = 0, 66 do
        local n = L.noise(x - p.p * 7, y + 60, 9, 31) * 0.6 + L.noise(x - p.p * 7, y + 60, 4, 32) * 0.4
        local reach, near = 24 + p.p * 8, p.p * 9 - 12
        local wide = 6 + x * 0.46
        local d = math.max(math.abs(y) / (wide * (0.7 + n * 0.5)), x / (reach * (0.75 + n * 0.45)))
        if d < 1 and x > near * n and n > p.p * 0.13 then
          local t = (1.35 - p.p * 0.34) * (1.2 - d) + (n - 0.5) * 0.6
          L.px(g, X(x), Y(-y), t > 0.75 and R.steel[6] or t > 0.5 and CORE or t > 0.3 and R.glow[1] or t > 0.12 and R.coat[4] or R.stone[L.clamp(L.round(2 + n * 4), 2, 6)])
        end
      end end
    end
  end)
end
