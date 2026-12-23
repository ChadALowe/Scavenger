-- Draws the hero's fire and the blow of his hammer: what flies ("thrown"), and what it does when it lands ("fire").
-- pieces: thrown fire
-- NOTE: running this again overwrites hand edits made in those files.
-- His fire does not hurt him, so it has none of the orange that warns of an attack: it is pale yellow, with brown tips and grey smoke.
local ROOT, ONLY = app.params.root, app.params.only
local F = dofile(ROOT .. "/art/scripts/figures.lua")(ROOT, ONLY)
local L, R, INK = F.L, F.R, F.INK
local pol, build = F.pol, F.build
local ST, SE, RU, CO, GL, MO, RE = R.stone, R.steel, R.rust, R.coat, R.glow, R.moss, R.red
local TAU = math.pi * 2

-- HEAT ---------------------------------------------------------------------------------------------
-- A flame is first a map of how hot every pixel is, 0..1. It gets its colours at the end, so flames that touch melt into one.
-- Positions are px from the middle of the drawing (OX, OY), y up. Nothing is drawn below LOW.
local W, H, OX, OY, LOW
local HOT  = { {0.70, SE[6]}, {0.38, GL[2]}, {0.23, GL[1]}, {0.16, CO[5]}, {0.08, RU[3]}, {0.04, RU[2]} }
local COOL = { {2, SE[6]}, {0.56, GL[2]}, {0.34, CO[6]}, {0.18, CO[5]}, {0.08, RU[3]}, {0.04, RU[2]} } -- flames at the back

-- Adds a flame along a line of points {x, y, half width, heat}. dig takes heat away instead.
local function stroke(map, pts, dig)
  local x0, y0, x1, y1 = 1e9, 1e9, -1e9, -1e9
  for _, p in ipairs(pts) do x0 = math.min(x0, p[1] - p[3]); x1 = math.max(x1, p[1] + p[3]); y0 = math.min(y0, p[2] - p[3]); y1 = math.max(y1, p[2] + p[3]) end
  for y = math.max(LOW, math.floor(y0)), math.min(OY - 1, math.ceil(y1)) do for x = math.max(-OX, math.floor(x0)), math.min(W - OX - 1, math.ceil(x1)) do
    local best = 0
    for i = 1, #pts - 1 do
      local a, b = pts[i], pts[i + 1]
      local dx, dy, px, py = b[1] - a[1], b[2] - a[2], x + 0.5 - a[1], y + 0.5 - a[2]
      local t = L.clamp((px * dx + py * dy) / math.max(dx * dx + dy * dy, 0.001), 0, 1)
      local r = a[3] + (b[3] - a[3]) * t
      local d2 = ((px - dx * t) ^ 2 + (py - dy * t) ^ 2) / (r * r)
      if d2 < 1 then best = math.max(best, (a[4] + (b[4] - a[4]) * t) * (1 - d2 ^ 0.66)) end
    end
    if best > 0 then
      local k = (OY - 1 - y) * W + x + OX
      if dig then map[k] = map[k] and map[k] * math.max(0, 1 - best * 1.5) else map[k] = map[k] and (map[k] ^ 5 + best ^ 5) ^ 0.2 or best end
    end
  end end
end
-- Turns heat into colour. seen remembers what is there already: a cold rim never covers something hotter.
local function paint(img, map, bands, seen)
  local m = {}
  for k, v in pairs(map) do for i, b in ipairs(bands) do if v > b[1] then m[k] = i; break end end end
  for _ = 1, 2 do -- no stray pixels: one that stands alone takes the colour around it, or goes
    local new = {}
    for k, v in pairs(m) do
      local same, all, sum = 0, 0, 0
      for _, d in ipairs{-W - 1, -W, -W + 1, -1, 1, W - 1, W, W + 1} do local q = m[k + d]; if q then all = all + 1; sum = sum + q; if q == v then same = same + 1 end end end
      if all < 2 then new[k] = false elseif same == 0 then new[k] = L.round(sum / all) end
    end
    for k, v in pairs(new) do m[k] = v or nil end
  end
  local new = {}
  for k, v in pairs(m) do if v == 2 or v == 3 then -- a seam one pixel wide between two flames closes
    local a, b, c, d = m[k - 1] or 9, m[k + 1] or 9, m[k - W] or 9, m[k + W] or 9
    if a < v and b < v then new[k] = math.max(a, b) elseif c < v and d < v then new[k] = math.max(c, d) end
  end end
  for k, v in pairs(new) do m[k] = v end
  for k, v in pairs(m) do if not (v > 3 and seen[k] and seen[k] < v) then L.px(img, k % W, k // W, bands[v][2]); seen[k] = v end end
end
-- Flames get a dark red rim, or they would vanish against a bright sky.
local function finish(to, flames)
  local old = flames:clone()
  for y = 1, H - 2 do for x = 1, W - 2 do -- a pixel unlike all others around it takes the colour most of them have
    local c, n, most, alone = old:getPixel(x, y), {}, nil, true
    if c ~= 0 then
      for j = -1, 1 do for i = -1, 1 do if i ~= 0 or j ~= 0 then
        local q = old:getPixel(x + i, y + j)
        if q == c then alone = false elseif q ~= 0 then n[q] = (n[q] or 0) + 1; if not most or n[q] > n[most] then most = q end end
      end end end
      if alone then flames:drawPixel(x, y, most or 0) end
    end
  end end
  L.outline(flames, RU[2])
  if LOW == 0 then for x = 0, W - 1 do flames:drawPixel(x, OY, 0) end end
  to:drawImage(flames, Point(0, 0))
end

-- BURNING GROUND ----------------------------------------------------------------------------------
-- The air above the fire: two waves that climb as fast as the flames do, so neighbours bend the same way. t counts frames of the loop, which has 8.
local function sway(x, y, t)
  local h = math.max(0, y) / 38
  return 5 * h ^ 0.9 * math.sin(TAU * (y / 42 - t / 8) + x * 0.045 + 1) + 1.8 * h ^ 0.6 * math.sin(TAU * (y / 21 - t / 4) - x * 0.09 + 2)
end
-- One tongue of fire: it grows out of the ground, lets go of it, and goes out as it rises. grow makes it smaller.
local function lick(map, l, t, grow)
  local tall = l.H * grow
  for shift = -8, 16, 8 do
    local a = (t - l.b + shift) / l.L
    if a > 0 and a < 1 then
      local top = tall * 1.2 * a ^ 0.85 + 2.5
      local u = math.max(0, (a - l.hold) / (1 - l.hold))
      local bottom, free = u > 0 and (top - 4) * u ^ 0.85 or 0, L.clamp(u / 0.2, 0, 1)
      local w = l.W * (0.4 + 0.6 * grow) * (a < 0.22 and 0.55 + 2.05 * a or 1 - ((a - 0.22) / 0.78) ^ 1.7 * 0.84)
      local heat = 1.06 - math.max(0, a - 0.35) * 0.95 + l.hot
      local core = 0.08 + 0.5 * a * (1 - free) -- how far up it is hottest
      local pts = {}
      for i = 0, 10 do
        local s = i / 10
        local y = bottom + (top - bottom) * s
        local wide = w * (1 - s) ^ 0.72 * (0.62 + 0.58 * math.sin(math.pi * math.min(1, s * 2.1 + 0.02))) * (1 - free * (1 - math.min(1, (s + 0.3) / 0.5)))
        local cool = s > core and (s - core) / (1 - core) * 0.6 or (core - s) / core * 0.22
        pts[#pts + 1] = { l.x + sway(l.x, y, t) + l.c * s * s * (1 + 2 * a) - l.x * 0.13 * y / 38, y, math.max(0.45, wide), heat * (1 - cool) }
      end
      stroke(map, pts, l.dig)
    end
  end
end
local BACK, FRONT, HOLES = {}, {}, {}
do
  L.seed(41)
  -- sites: {x, height, half width}. At each, n tongues follow each other; the golden ratio keeps neighbours from ever being at the same height.
  local function fill(to, sites, hot, n, first, dig)
    for i, s in ipairs(sites) do
      local b = ((first + i * 0.618) % 1) * 8 / n
      for k = 0, n - 1 do
        to[#to + 1] = { x = s[1] + (k % 2 == 0 and -1 or 1) * (0.5 + L.rnd()), H = s[2] * (1 - (k % 2) * 0.2), W = s[3], b = b + k * 8 / n + (L.rnd() - 0.5) * 0.7,
          L = 2.6 + s[2] * 0.16, hold = 0.52 + L.rnd() * 0.1, c = (L.rnd() - 0.5) * 2, hot = hot, dig = dig }
      end
    end
  end
  fill(BACK, { {-37,25,6}, {-24,30,7}, {-9,36,7}, {8,38,8}, {16,28,6}, {27,31,7}, {40,21,5.4} }, -0.16, 2, 0.1)
  fill(FRONT, { {-50,11,4.4}, {-42,20,6}, {-33,14,5}, {-24,28,7.6}, {-15,17,6}, {-6,33,8.4}, {3,38,8.8}, {13,20,6.6}, {22,32,8}, {32,16,5.4}, {40,22,6.2}, {50,12,4.4} }, 0.04, 2, 0)
  fill(FRONT, { {-46,6,2.6}, {-28,7,3}, {-10,8,3.2}, {9,8,3}, {27,7,3}, {45,6,2.6} }, 0.04, 3, 0.5)
  fill(HOLES, { {-37,10,3}, {-19,14,3.6}, {-1,15,3.6}, {18,14,3.6}, {35,10,3} }, -0.1, 1, 0.2, true)
end
-- grow(x) says how far the fire is up at every place, 0..1. only = 1 draws the row at the back, 2 the one in front.
local function carpet(flames, t, grow, seen, only)
  for i, group in ipairs{BACK, FRONT} do if not only or only == i then
    local map = {}
    for _, l in ipairs(group) do local g = grow(l.x); if g > 0.05 then lick(map, l, t, g) end end
    if i == 2 then for _, l in ipairs(HOLES) do local g = grow(l.x); if g > 0.5 then lick(map, l, t, g) end end end
    paint(flames, map, i == 1 and COOL or HOT, seen)
  end end
end

-- SMOKE, SPARKS, PIECES ----------------------------------------------------------------------------
-- A ball of dust: light on top, dark below. shade 1 or 2: it lies in the shadow of others.
local DUST = { SE[5], ST[7], ST[6], ST[5], ST[4] }
local function puff(img, x, y, r, shade)
  for py = math.max(LOW, math.floor(y - r - 1)), math.ceil(y + r + 1) do for px = math.floor(x - r - 1), math.ceil(x + r + 1) do
    local u, v = (px + 0.5 - x) / r, (py + 0.5 - y) / r
    if u * u + v * v < 1 then
      local l = v * 0.9 + u * 0.3
      L.px(img, OX + px, OY - 1 - py, DUST[(l > 0.42 and 1 or l > -0.3 and 2 or 3) + shade])
    end
  end end
end
-- A curl of smoke: a ribbon that the air bends into an S, thick at the head and thin at the tail. As it gets old (0..1) the tail goes first, then the rest.
local function curl(img, x, y, long, thick, old, t)
  local map, pts = {}, {}
  long = long * (1 - 0.72 * old ^ 1.5)
  local function at(h) return x + (2.6 + old * 1.4) * math.sin(TAU * (h / 24 - t / 8) + x * 0.4) + 1.2 * math.sin(TAU * (h / 13 - t / 8) + x) end
  for i = 0, 14 do
    local s = i / 14 -- from the tail up to the head
    local h = y - long * (1 - s)
    pts[#pts + 1] = { at(h), h, math.max(0.55, thick * (1 - 0.6 * old) * (0.12 + 0.88 * s ^ 0.9) * (s > 0.9 and 0.85 or 1)), 1 }
  end
  stroke(map, pts)
  for k, v in pairs(map) do if v > 0.08 then
    local function on(d) return (map[k + d] or 0) > 0.08 end
    if on(-1) or on(1) or on(-W) or on(W) then L.px(img, k % W, k // W, ST[(not on(-W) or not on(1)) and 6 or not on(W) and 4 or 5]) end
  end end
end
local function spark(img, x, y, age) -- age 0..1
  x, y = L.round(OX + x), L.round(OY - 1 - y)
  if age < 0.45 then L.rect(img, x, y, 2, 2, GL[2]); L.px(img, x, y, SE[6]); L.px(img, x, y + 2, GL[1])
  elseif age < 0.75 then L.rect(img, x, y, 1, 2, GL[2]); L.px(img, x, y + 2, CO[5])
  else L.px(img, x, y, GL[1]); L.px(img, x, y + 1, RU[3]) end
end
local function poly(img, pts, fill)
  local q = {}
  for i, p in ipairs(pts) do q[i] = { OX + p[1], OY - p[2] } end
  L.poly(img, q, fill)
end
-- A white star with a coloured edge: rays {angle, length} in turn, and how deep the outline falls back between them.
local function star(img, x, y, deep, rays, edge)
  for pass = 1, 2 do
    local pts, far, near = {}, pass == 1 and 1 or 0.78, pass == 1 and 1.3 or 0.95
    for i, r in ipairs(rays) do
      local x1, y1 = pol(x, y, r[1], r[2] * far); local x2, y2 = pol(x, y, r[1] + ((rays[i % #rays + 1][1] - r[1]) % 360) / 2, deep * near)
      pts[#pts + 1] = { x1, y1 }; pts[#pts + 1] = { x2, y2 }
      local x3, y3 = pol(x, y, r[1], r[2] * far * 0.92)
      L.line(img, math.floor(OX + x), math.floor(OY - y), math.floor(OX + x3), math.floor(OY - y3), pass == 1 and edge or SE[6])
    end
    poly(img, pts, function() return pass == 1 and edge or SE[6] end)
  end
end
-- A flat broken piece: corners around (x, y) turned by a. The side that looks up catches the light.
local SHAPES = {
  splinter = { {-1, -0.28}, {1.1, 0}, {-0.6, 0.42} },
  shard = { {-0.9, -0.5}, {0.5, -0.45}, {1, 0.15}, {-0.35, 0.7} },
  chip = { {-1, -0.35}, {-0.15, -0.6}, {1, -0.1}, {0.25, 0.6}, {-0.7, 0.45} },
}
local function piece(img, shape, x, y, a, size, dark, mid, light)
  local pts, ca, sa = {}, math.cos(a), math.sin(a)
  for i, c in ipairs(SHAPES[shape]) do pts[i] = { x + (c[1] * ca - c[2] * sa) * size, y + (c[1] * sa + c[2] * ca) * size } end
  poly(img, pts, function(px, py)
    local up = (OY - py - 0.5 - y) + (px + 0.5 - OX - x) * 0.3
    return up > size * 0.12 and light or up < -size * 0.3 and dark or mid
  end)
end

-- THE BOTTLE BREAKS --------------------------------------------------------------------------------
-- Petals of the flower: {angle, reach, half width, bend}. The second row stands behind the first.
local PETALS = { {96,60,10,5}, {120,45,8,-6}, {71,52,9,6}, {143,51,8.5,-5}, {47,47,8,5}, {162,54,7,4}, {20,55,7.5,-4}, {174,42,5,3}, {5,46,5,-3} }
local BEHIND = { {84,50,7,-5}, {108,55,7,6}, {58,54,7,-5}, {131,53,7,5}, {33,52,6.5,-4}, {153,50,6.5,4} }
-- Glass: {speed to the side, speed up, size, turn, spin}
local GLASS = { {-13,9,4,0.4,1.4}, {-8,16,3.4,2,-1.1}, {-4.5,10,3,4,1.7}, {-1.5,18,3.8,1,-1.5}, {3.5,12.5,3,3,1.2}, {7.5,17,3.4,5,-1.6}, {11.5,8.5,4.2,2.6,1.3}, {15.5,12,3,0.9,-1.2} }
local function splash(im, flames, q, t)
  local seen = {}
  local function up(x) return L.clamp((q.ground - math.abs(x)) / 14, 0, 1) * q.up end
  if q.ground then carpet(flames, t, up, seen, 1) end
  local function petals(map, list, reach, wide, heat)
    for _, f in ipairs(list) do if q.n < 3 or (f[1] > 15 and f[1] < 165) then
      local ca, sa, pts = math.cos(math.rad(f[1])), math.sin(math.rad(f[1])), {}
      for k = 0, 10 do
        local s = k / 10
        local d = f[2] * L.lerp(q.root, reach, s)
        local bend = f[4] * math.sin(d / f[2] * 4.4 - q.n * 0.9) * (0.25 + 0.9 * d / f[2])
        local w = f[3] * wide * (1 - s) ^ 0.62 * (0.62 + 0.6 * math.sin(math.pi * math.min(1, s * 1.7))) * (q.root > 0 and math.min(1, (s + 0.2) / 0.4) or 1)
        pts[#pts + 1] = { ca * d - sa * bend, 1.5 + sa * d + ca * bend - (d / 55) ^ 2 * 9 * (1 - sa), math.max(0.45, w), heat * (1 - 0.55 * s) }
      end
      stroke(map, pts)
    end end
    return map
  end
  if q.n < 4 then paint(flames, petals({}, BEHIND, q.reach * 0.96, q.wide, q.heat * 0.72), COOL, seen) end
  local map = petals({}, PETALS, q.reach, q.wide, q.heat)
  if q.core then stroke(map, { {-q.core, 2, q.core * 0.8, 1.3}, {q.core * 0.2, 4, q.core, 1.3}, {q.core * 1.2, 2, q.core * 0.7, 1.3} }) end
  if q.hole then stroke(map, { {-q.hole * 0.5, q.hole * 0.7, q.hole, 1}, {q.hole * 0.5, q.hole * 0.9, q.hole * 0.8, 1} }, true) end
  paint(flames, map, HOT, seen)
  if q.ground then carpet(flames, t, up, seen, 2) end
  for i, g in ipairs(GLASS) do
    local n = q.n + 0.55
    local x, y = g[1] * n, 5 + g[2] * n - 1.9 * n * n
    if y > 1.5 and math.abs(x) < 72 then piece(im[q.n == 0 and "shape" or "front"], i % 3 == 0 and "shard" or "splinter", x, y, g[4] + n * g[5], g[3], MO[3], MO[5], i % 2 == 0 and SE[6] or MO[6]) end
  end
end

-- THE FIRE GOES OUT --------------------------------------------------------------------------------
-- What still glows on the ground: {x, width, how long it lasts}
local EMBERS = { {-49,3,1}, {-42,5,2}, {-34,3,1.4}, {-28,6,2.6}, {-19,4,1.8}, {-12,7,3}, {-3,4,2.2}, {4,8,3.2}, {14,4,1.6}, {20,6,2.8}, {29,3,1.6}, {35,5,2.3}, {43,3,1.2}, {49,4,1.6} }
local function embers(img, age)
  for _, e in ipairs(EMBERS) do
    local heat = L.clamp(L.round(e[3] + 2.9 - age), 0, 4) -- how many steps from dark to bright
    if heat > 0 then
      local tone = { RU[2], RU[3], GL[1], GL[2] }
      local x, w = OX + e[1], e[2] - (heat < 2 and 1 or 0)
      L.rect(img, x, OY - 1, w, 1, tone[math.max(1, heat - 1)])
      L.rect(img, x + 1, OY - 2, w - 2, 1, tone[heat])
      if w > 4 then L.rect(img, x + 2, OY - 3, w - 4, 1, tone[math.max(1, heat - 1)]) end
    end
  end
end

-- THE HAMMER HITS THE GROUND -----------------------------------------------------------------------
-- One wave of dust as balls, the far ones first: {ahead of the crest, height, radius, shade}, all in heights of the wave. The crest leans forward.
local WAVE = { {-0.2,0.84,0.19,0}, {0.14,0.9,0.15,0}, {-0.62,0.64,0.2,0}, {0.38,0.7,0.14,0}, {-1.02,0.44,0.18,0}, {0.02,0.6,0.26,0}, {-0.42,0.4,0.26,1}, {-1.45,0.28,0.16,0}, {0.3,0.36,0.2,1}, {-0.88,0.2,0.24,1},
  {-1.9,0.16,0.14,0}, {-1.3,0.1,0.18,1}, {-0.1,0.16,0.26,1}, {0.52,0.12,0.16,1}, {-2.4,0.06,0.1,0}, {0.9,0.07,0.09,0} }
-- Chips: {where they come to rest, height of the first hop, size, turn}
local CHIPS = { {-58,13,3.4,1}, {-46,22,2.6,3}, {-37,16,4,5}, {-27,28,3,2}, {-17,12,2.6,4}, {15,20,3,1.6}, {25,13,2.6,0.4}, {33,27,3.8,2.4}, {44,17,2.8,4.4}, {53,22,3.4,3.4}, {60,10,2.6,5.5} }
local CRACKS = { { {0,0}, {7,-2}, {12,-1}, {19,-4}, {25,-2}, {33,-3}, {39,-1} }, { {4,-1}, {8,-5}, {15,-7}, {18,-10} }, { {19,-4}, {24,-7}, {30,-8} }, { {-2,-1}, {-8,-3}, {-14,-1}, {-20,-3}, {-28,-2}, {-36,-4}, {-41,-2} },
  { {-3,-1}, {-6,-6}, {-12,-8}, {-14,-11} }, { {-20,-3}, {-26,-6}, {-31,-7} }, { {0,0}, {1,-5}, {-1,-9}, {2,-12} } }
local function quake(im, q)
  local g = im["glow"]
  for pass = q.last and 2 or 1, 2 do for i, c in ipairs(CRACKS) do if not q.last or i == 1 or i == 4 then -- a lit edge first, then the dark line above it
    local left = q.crack - math.abs(c[1][1])
    for k = 1, #c - 1 do
      local a, b = c[k], c[k + 1]
      local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
      local part = math.min(1, left / len)
      if part > 0 then
        local x0, y0, x1, y1 = L.round(OX + a[1]), L.round(OY - a[2]), L.round(OX + L.lerp(a[1], b[1], part)), L.round(OY - L.lerp(a[2], b[2], part))
        if pass == 1 then L.line(g, x0, y0 + 1, x1, y1 + 1, ST[6]) else
          L.line(g, x0, y0, x1, y1, INK)
          if k == 1 then L.line(g, x0, y0 - 1, x1, y1 - 1, INK) end
        end
      end
      left = left - len
    end
  end end end
  if q.wave then for _, dir in ipairs{-1, 1} do for i, b in ipairs(WAVE) do -- two waves of dust; thin says how far the balls have shrunk
    local x, r = q.wave + (b[1] + (dir > 0 and (i % 3 - 1) * 0.07 or 0)) * q.high, q.high * b[3] * (1 - (q.thin or 0) * (0.8 + i % 3 * 0.25))
    if x > 4 and r > 0.8 then puff(g, dir * x, math.max(r * 0.8, q.high * b[2] * (dir > 0 and 0.94 or 1)), r, b[4]) end
  end end end
  if q.star then star(g, 0, 2, 7 * q.star, q.star == 1 and { {0,34}, {24,13}, {46,21}, {68,12}, {90,30}, {113,13}, {135,19}, {157,14}, {180,34}, {214,9}, {270,5}, {326,9} } or { {0,17}, {45,8}, {90,13}, {135,8}, {180,17}, {270,3} }, GL[2]) end
  for _, s in ipairs(q.slabs or {}) do -- paving that jumps up at the edge of the hole
    local ca, sa, pts = math.cos(math.rad(s[3])), math.sin(math.rad(s[3])), {}
    for i, c in ipairs{ {-7,2.5}, {7,2.5}, {6,-3}, {-6,-3} } do pts[i] = { s[1] + c[1] * ca - c[2] * sa, s[2] + c[1] * sa + c[2] * ca } end
    poly(im[q.n < 1 and "shape" or "front"], pts, function(x, y) local v = (OY - y - 0.5 - s[2]) * ca - (x + 0.5 - OX - s[1]) * sa; return y < OY and (v > 1.2 and ST[7] or v > -1 and ST[5] or ST[4]) or nil end)
  end
  if not q.first then for i, c in ipairs(CHIPS) do
    local n, lands, x, y = q.n, 2.4 + c[2] * 0.03 -- lands: frames until it touches the ground
    if n < lands then local a = n / lands; x, y = c[1] * 0.74 * a, c[2] * 4 * a * (1 - a)
    else local a = math.min(1, (n - lands) / 1.4); x, y = c[1] * (0.74 + 0.26 * a), c[2] * 0.9 * a * (1 - a) end
    piece(im["front"], "chip", x, y + c[3] * 0.5, c[4] + (n < 4 and n * 1.3 or 5.2), c[3], i % 3 == 0 and CO[3] or ST[4], i % 3 == 0 and CO[4] or ST[6], i % 3 == 0 and CO[6] or SE[5])
  end end
end

-- A SHIELD BREAKS ----------------------------------------------------------------------------------
-- Pieces: {angle, how far of the full burst, size, shape}
local BITS = { {6,1.02,6.2,"splinter"}, {24,0.56,4.4,"splinter"}, {41,0.93,5.8,"shard"}, {60,0.7,5,"splinter"}, {82,1.04,6.6,"splinter"}, {101,0.5,4.6,"shard"}, {121,0.9,5.8,"splinter"}, {147,0.72,6.8,"shard"},
  {166,1.05,5.6,"splinter"}, {190,0.48,4.4,"splinter"}, {209,0.96,6.2,"splinter"}, {231,0.66,5,"shard"}, {256,0.88,5.2,"splinter"}, {285,0.6,7,"shard"}, {309,0.98,5.6,"splinter"}, {335,0.76,5,"splinter"} }
local function crash(im, q)
  local g, cy = im["glow"], 36
  if q.lines then for i = 0, 11 do -- sparks draw thin bright lines
    local a = i * 30 + 14 + (i * 7) % 5 * 3
    local far = math.min(q.lines[2] + (i * 3) % 5, a > 180 and (cy - 2) / -math.sin(math.rad(a)) or 99) -- not into the ground
    local x0, y0 = pol(0, cy, a, math.min(far - 2, q.lines[1] + (i * 5) % 7)); local x1, y1 = pol(0, cy, a, far)
    L.line(g, L.round(OX + x0), L.round(OY - y0), L.round(OX + x1), L.round(OY - y1), i % 3 == 0 and GL[2] or SE[5])
    L.rect(g, L.round(OX + x1), L.round(OY - y1), 2, 2, SE[6])
  end end
  if q.star then
    local rays = {}
    for i, len in ipairs{ 1, 0.58, 0.9, 0.62, 1, 0.55, 0.86, 0.6, 0.96, 0.6, 0.88, 0.55 } do rays[i] = { i * 30 - 18 + (i * 7) % 5 * 2, q.star * len } end
    star(g, 0, cy, q.star * 0.42, rays, SE[4])
  end
  if q.r then for i, b in ipairs(BITS) do if (i * 5) % 7 >= (q.gone or 0) then
    local x, y = pol(0, cy, b[1], q.r * b[2])
    local spin = q.spin * (i % 2 == 0 and 1 or -1) * (0.7 + i % 3 * 0.3)
    piece(im["front"], b[4], x, math.max(2.5, y - q.fall * (0.6 + (i * 3) % 5 * 0.2)), math.rad(b[1]) + spin, b[3] * q.size, SE[3], i % 3 == 0 and SE[4] or SE[5], SE[6])
  end end end
end

-- FIRE ---------------------------------------------------------------------------------------------
do
  W, H, OX, OY, LOW = 152, 104, 76, 92, 0
  -- What hangs in the air above the burning ground at frame t of the loop. Smoke: {x, first frame}. Sparks: {x, first frame, height}.
  local function air(t)
    local smoke, sparks = {}, {}
    for _, s in ipairs{ {-26, 0}, {22, 2.9}, {-3, 5.6} } do for shift = -8, 8, 8 do
      local a = (t - s[2] + shift) / 9.5
      if a > 0 and a < 1 then smoke[#smoke + 1] = { s[1], 34 + 48 * a, 18, 3, a, t } end
    end end
    for j, s in ipairs{ {-34,1,14}, {-14,4.4,22}, {4,0.4,28}, {12,5.5,24}, {26,2.8,18}, {40,6.6,12} } do
      local a = ((t - s[2]) % 8) / 7
      if a < 1 then local y = s[3] + 40 * a; sparks[#sparks + 1] = { s[1] + sway(s[1], y, t) * 1.3 + math.sin(a * 9 + j) * 2, y, a } end
    end
    return smoke, sparks
  end
  local function all() return 1 end
  local splashes, burn, out = {}, {}, {}
  -- root and reach: from where to where the petals go. The ground catches fire from the middle, in step with the loop.
  for i, b in ipairs{ { root = 0, reach = 0.5, wide = 0.95, heat = 1.2, core = 8 }, { root = 0, reach = 0.84, wide = 1.05, heat = 1.2, core = 8 }, { root = 0, reach = 1, wide = 1, heat = 1.05, core = 6 },
    { root = 0.48, reach = 1.1, wide = 0.74, heat = 0.78, ground = 52, up = 0.85, hole = 13 }, { root = 0.84, reach = 1.17, wide = 0.5, heat = 0.74, ground = 70, up = 1 } } do
    b.n = i - 1
    splashes[i] = { splash = b, t = (i - 1) * 0.625 }
  end
  for i = 0, 7 do local smoke, sparks = air(i); burn[#burn + 1] = { t = i, grow = all, smoke = smoke, sparks = sparks } end
  for i, up in ipairs{ 0.62, 0.36, 0.16, 0 } do
    local t = 4.875 + (i - 1) * 1.25
    local smoke, sparks = air(t)
    for _, s in ipairs{ {-37,3.8}, {-13,5}, {9,3}, {33,4.6} } do -- more smoke, from the ground itself
      local a = (t - s[2]) / 6
      if a > 0 and a < 1 then smoke[#smoke + 1] = { s[1], 16 + 44 * a, math.min(22, 13 + 44 * a), 3.2, a, t } end
    end
    out[i] = { t = t, grow = function(x) return math.max(0, up * (1.15 - math.abs(x) / 90) - (math.sin(x * 1.3) > 0.2 and (i - 1) * 0.1 or 0)) end, smoke = smoke, sparks = i < 3 and sparks or {}, embers = i - 1 }
  end
  build("fire", W, H, OX, OY, {"shape", "glow", "front"}, {
    { "splash", 50, splashes }, { "burn", 80, burn }, { "out", 100, out },
    { "quake", 55, {
      { quake = { n = 0.7, first = true, crack = 14, star = 1, slabs = { {-12,1,-10}, {12,1,10} } } },
      { quake = { n = 1.4, crack = 28, star = 0.5, wave = 24, high = 17, slabs = { {-12,4,-27}, {13,3.5,24} } } },
      { quake = { n = 2.3, crack = 44, wave = 39, high = 16, slabs = { {-12,1.5,-16}, {13,2,17} } } },
      { quake = { n = 3.2, crack = 44, wave = 50, high = 15, thin = 0.3, slabs = { {-12,-0.5,-7}, {13,0,8} } } },
      { quake = { n = 5, last = true, crack = 26, wave = 57, high = 15, thin = 0.56, slabs = { {-12,-1,-3}, {13,-0.5,4} } } } } },
    { "crash", 50, {
      { crash = { star = 28, lines = {24, 30} } },
      { crash = { star = 12, r = 27, fall = 0, spin = 0.15, size = 1.15, lines = {24, 33} } },
      { crash = { r = 34, fall = 3, spin = 0.9, size = 1, lines = {32, 36} } },
      { crash = { r = 38, fall = 10, spin = 1.8, size = 0.74, gone = 2 } } } },
  }, function(im, p)
    local g, flames = im["glow"], Image(W, H, ColorMode.RGB)
    for _, s in ipairs(p.smoke or {}) do curl(g, table.unpack(s)) end
    if p.embers then embers(g, p.embers) end
    if p.splash then splash(im, flames, p.splash, p.t) elseif p.grow then carpet(flames, p.t, p.grow, {}) end
    finish(g, flames)
    if p.quake then quake(im, p.quake) end
    if p.crash then crash(im, p.crash) end
    for _, s in ipairs(p.sparks or {}) do spark(g, table.unpack(s)) end
  end)
end

-- THROWN -------------------------------------------------------------------------------------------
do
  W, H, OX, OY, LOW = 40, 40, 20, 20, -20
  -- The bottle, from its base (0) to its lip (12): how wide it is there, and what it is made of.
  local WIDE = { [0] = 4, 6, 6, 6, 6, 6, 6, 6, 6, 4, 2, 2, 2 }
  -- One frame per quarter turn: where the neck points, and the tongues of the burning rag. All blow to the left. Points are {x, y, half width, heat}.
  local TURNS = {
    { nx = 0, ny = 1, { {0,10,2.3,1.2}, {-4,12.3,2.7,1}, {-10,11.4,2.2,0.75}, {-18,7.5,0.5,0.3} }, { {-0.5,11,2.2,1.1}, {-3,14.8,1.9,0.8}, {-8.5,17.8,0.5,0.3} }, { {-2.5,10,1.8,0.9}, {-6.5,8,1.5,0.7}, {-11,4.5,0.5,0.3} }, { {-12,14.4,1.5,0.7}, {-15.5,14.8,0.5,0.4} } },
    { nx = 1, ny = 0, { {10,0.6,2.3,1.2}, {7.5,5.2,2.7,1.1}, {0.5,8.4,2.6,0.9}, {-7.5,7.8,1.8,0.65}, {-16,4.5,0.5,0.3} }, { {7.5,5.5,2.2,1}, {4.5,10.4,1.8,0.8}, {-1.5,14.6,0.5,0.35} }, { {-1,8.8,1.9,0.8}, {-6,10.8,1.4,0.6}, {-11.5,13.4,0.5,0.3} }, { {-15,8.8,1.5,0.7}, {-18.5,9.6,0.5,0.4} } },
    { nx = 0, ny = -1, { {0,-10,2.3,1.2}, {-5,-10.4,2.7,1}, {-11,-7.2,2,0.78}, {-17.6,-5.6,0.5,0.42} }, { {-3,-9,2.1,1}, {-7,-4.6,1.8,0.75}, {-9.5,1.5,0.5,0.3} }, { {-3,-11.5,1.8,0.9}, {-8,-13,1.5,0.65}, {-14,-11.3,0.5,0.3} }, { {-14,-1.6,1.5,0.7}, {-17.4,0.6,0.5,0.4} } },
    { nx = -1, ny = 0, { {-9.8,0,2.4,1.2}, {-12.5,1.5,2.5,1}, {-15,0.6,1.6,0.72}, {-17.8,1.4,0.5,0.45} }, { {-10,1.5,2.2,1}, {-11.5,5.8,1.9,0.75}, {-16,10,0.5,0.3} }, { {-10.5,-1,1.9,0.9}, {-13,-3.6,1.5,0.65}, {-17,-4.8,0.5,0.3} }, { {-10.5,11.4,1.4,0.7}, {-12.5,14,0.5,0.4} } },
  }
  local function bottle(img, nx, ny)
    for u = 0, 12 do for s = 0, 5 do
      local inset = (6 - WIDE[u]) / 2
      if s >= inset and s < 6 - inset then
        local x, y = nx == 0 and OX - 3 + s or nx > 0 and OX - 7 + u or OX + 6 - u, ny == 0 and OY - 3 + s or ny > 0 and OY + 6 - u or OY - 7 + u
        local lit = nx == 0 and s or 5 - s -- 0 on the dark side, 5 on the side of the light
        local edge = lit - inset
        local c = MO[edge < 1 and 3 or edge >= WIDE[u] - 1 and 5 or 4]
        if u >= 3 and u <= 6 then c = edge < 1 and CO[4] or lit > 3 and SE[5] or CO[6] -- the label, with a red band
          if u == 5 then c = edge < 1 and RE[2] or RE[3] end
        elseif (u == 7 or u == 8 or u == 1 or u == 2) and lit == 4 then c = SE[6]
        elseif u == 12 then c = MO[6] end
        L.px(img, x, y, c)
      end
    end end
  end
  local PELLETS = { { ".....WW.", "oogCCWWW", ".....CC." }, { "....CWW.", ".oogCCWW", "....gCC." } }
  build("thrown", W, H, OX, OY, {"shape", "glow"}, {
    { "bottle", 60, { { turn = 1 }, { turn = 2 }, { turn = 3 }, { turn = 4 } } },
    { "pellet", 40, { { pellet = 1 }, { pellet = 2 } } },
  }, function(im, p)
    if p.turn then
      local q, map, flames = TURNS[p.turn], {}, Image(W, H, ColorMode.RGB)
      for _, tongue in ipairs(q) do stroke(map, tongue) end
      paint(flames, map, HOT, {})
      finish(im["glow"], flames)
      bottle(im["shape"], q.nx, q.ny)
      local x, y = q.nx > 0 and 6 or q.nx < 0 and -8 or -1, q.ny > 0 and -8 or q.ny < 0 and 6 or -1
      L.rect(im["shape"], OX + x, OY + y, 2, 2, CO[6]); L.px(im["shape"], OX + x + 1, OY + y, SE[5]) -- the rag
    else
      local tone = { W = SE[6], C = GL[2], g = GL[1], o = CO[5] }
      for r, row in ipairs(PELLETS[p.pellet]) do for c = 1, #row do local k = tone[row:sub(c, c)]; if k then L.px(im["shape"], OX - 6 + c, OY - 3 + r, k) end end end
    end
  end)
end
