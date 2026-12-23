-- Draws what people left behind ("marks"): words and pictures painted on walls, notes, and for the screen the paper, the camp radio and its sound wave.
-- pieces: marks
local ROOT, ONLY = app.params.root, app.params.only
local L = dofile(ROOT .. "/art/scripts/lib.lua")
local R, INK = L.ramp, L.INK
local ST, SE, TE, CO, RE, MO = R.stone, R.steel, R.teal, R.coat, R.red, R.moss
local WHITE, RED, TEAL, GREEN = {SE[5], SE[4]}, {RE[4], RE[3]}, {TE[4], TE[3]}, {MO[5], MO[4]} -- paint: thick, thin

-- A sheet that fills itself up from left to right. draw(img) paints one picture, which is then outlined and named.
local function sheet(name, W, H)
  local s = {img = Image(W, H, ColorMode.RGB), slices = {}, x = 1, y = 1, row = 0}
  function s.add(id, w, h, draw, line)
    if s.x + w + 1 > W then s.x = 1; s.y = s.y + s.row + 1; s.row = 0 end
    assert(s.y + h <= H, name .. " sheet is full at " .. id)
    local im = Image(w, h, ColorMode.RGB)
    draw(im)
    if line ~= false then L.outline(im, line or INK) end
    s.img:drawImage(im, Point(s.x, s.y))
    s.slices[id] = {s.x, s.y, w, h}
    s.x = s.x + w + 1; s.row = math.max(s.row, h)
  end
  function s.save() L.save(ROOT, name, {{"pictures", s.img}}, W, H, s.slices) end
  return s
end

-- Paint -------------------------------------------------------------------------------------------------------------------
-- A wall remembers how much paint is on every pixel (0 bare, 1 thick). Brushes add to it, years take some away, show() turns it into colour.
local function wall(im) local P = {w = im.width, h = im.height}; for i = 0, P.w * P.h - 1 do P[i] = 0 end; return P end
local function add(P, x, y, v) if x >= 0 and y >= 0 and x < P.w and y < P.h then local k = y * P.w + x; P[k] = 1 - (1 - P[k]) * (1 - L.clamp(v, 0, 1)) end end

-- "x,y x,y ..." is a line through these points, "~x,y ..." a curve. Returns a point every 0.2 px.
local function path(text, ox, oy, shake, lean)
  local p, out = {}, {}
  for x, y in text:gmatch("(%-?[%d.]+),(%-?[%d.]+)") do
    x, y = tonumber(x), tonumber(y)
    p[#p + 1] = {ox + x - y * lean + (L.rnd() - 0.5) * shake, oy + y + (L.rnd() - 0.5) * shake}
  end
  local curve = text:sub(1, 1) == "~"
  for i = 1, #p - 1 do
    local a, b, c, d = p[math.max(1, i - 1)], p[i], p[i + 1], p[math.min(#p, i + 2)]
    local n = math.max(1, math.ceil(math.sqrt((c[1] - b[1]) ^ 2 + (c[2] - b[2]) ^ 2) / 0.2))
    for k = 0, n - 1 do
      local t, q = k / n, {}
      for j = 1, 2 do
        q[j] = curve and 0.5 * (2 * b[j] + (c[j] - a[j]) * t + (2 * a[j] - 5 * b[j] + 4 * c[j] - d[j]) * t * t + (3 * b[j] - a[j] - 3 * c[j] + d[j]) * t ^ 3) or b[j] + (c[j] - b[j]) * t
      end
      out[#out + 1] = q
    end
  end
  out[#out + 1] = p[#p]
  return out
end

-- One stroke. b: a = half its width, b = half its height (a flat brush, turned by `turn` degrees) or none (a round one),
-- load = paint on it, dry = how much is gone at the end, hair = how streaky, grain = how rough the wall feels under it,
-- taper = how much thinner it ends, mist = width of the spray around it, wipe = takes paint away instead.
local strokes = 0
local function rough(x, y, b) local g = b.grain and L.noise(x, y, 1.5, 29) * b.grain or 0; return g > 0.76 and 0.8 or g > 0.54 and 0.45 or 0 end
local function stroke(P, text, b, ox, oy)
  local f = path(text, ox or 0, oy or 0, b.shake or 0, b.lean or 0)
  local ca, sa = math.cos(math.rad(b.turn or 0)), math.sin(math.rad(b.turn or 0))
  local reach = math.max(b.a, b.b or 0) + 1 + (b.mist or 0)
  local best = {}
  strokes = strokes + 1
  for i, q in ipairs(f) do
    local m, n = f[math.max(1, i - 1)], f[math.min(#f, i + 1)]
    local dx, dy = n[1] - m[1], n[2] - m[2]
    local l = math.max(0.001, math.sqrt(dx * dx + dy * dy)); dx, dy = dx / l, dy / l
    local t = (i - 1) / math.max(1, #f - 1)
    local k = 1 - (b.taper or 0) * t
    for y = math.floor(q[2] - reach), math.ceil(q[2] + reach) do for x = math.floor(q[1] - reach), math.ceil(q[1] + reach) do
      if x >= 0 and y >= 0 and x < P.w and y < P.h then
        local u, v = x + 0.5 - q[1], y + 0.5 - q[2]
        local d = b.b and math.max(math.abs(u * ca + v * sa) - b.a * k, math.abs(v * ca - u * sa) - b.b * k) or math.sqrt(u * u + v * v) - b.a * k
        if d <= (b.mist or 0) then
          local along, id = math.abs(u * dx + v * dy), y * P.w + x
          local e = best[id]
          if not e or (d <= 0 and (e.d > 0 or along < e.along)) or (d > 0 and d < e.d) then best[id] = {d = d, along = along, side = v * dx - u * dy, t = t, at = i * 0.2, x = x, y = y} end
        end
      end
    end end
  end
  for id, e in pairs(best) do
    if b.wipe then if e.d <= 0 then P[id] = 0 end
    elseif e.d <= 0 then
      local hair = L.noise(e.side * 1.1 + 50, e.at * 0.09 + strokes * 9, 1, 17) - 0.5
      add(P, e.x, e.y, (b.load or 0.95) - (b.dry or 0) * e.t * e.t + hair * (b.hair or 0) - rough(e.x, e.y, b))
    elseif L.noise(e.x, e.y, 1.6, 23) > 0.6 then add(P, e.x, e.y, 0.34) end
  end
end

-- A shape filled with paint. A wipe leaves a gap around a shape, so that what crosses it stays readable.
local function area(P, text, b)
  L.poly(nil, path(text, 0, 0, 0, 0), function(x, y)
    if b.wipe then if x >= 0 and y >= 0 and x < P.w and y < P.h then P[y * P.w + x] = 0 end
    else add(P, x, y, (b.load or 0.95) + (L.noise(x * 0.35 + y * 0.12, y, 1.3, 31) - 0.5) * (b.hair or 0) - rough(x, y, b)) end
  end)
end
local function dot(P, x, y, r) stroke(P, x .. "," .. y .. " " .. x .. "," .. y, {a = r}) end

-- A run of paint: starts under whatever is painted in column x at or below y.
local function drip(P, x, y, len, w)
  local function wet(v) return P[v * P.w + x] > 0.5 end
  while y < P.h - 1 and not wet(y) do y = y + 1 end
  while y < P.h - 1 and wet(y) do y = y + 1 end
  for j = 0, len - 1 do for i = 0, (w or 1) - 1 do add(P, x + i, y + j, (j < len * 0.4 or j >= len - 2) and 0.95 or 0.45) end end
  if len > 5 then add(P, x - 1, y, 0.9); add(P, x + (w or 1), y, 0.45) end
end

-- Years: whole areas fade to thin paint, and small flakes come off. Higher numbers keep more.
local function years(P, salt, fade, flake)
  for y = 0, P.h - 1 do for x = 0, P.w - 1 do
    local k = y * P.w + x
    local big = L.noise(x, y * 1.2, 13, salt)
    local small = L.noise(x, y * 1.4, 5, salt + 1) * 0.6 + L.noise(x, y, 2.4, salt + 2) * 0.4
    if big > fade then P[k] = math.min(P[k], math.max(0.4, P[k] - (big - fade) * 4)) end
    if small > flake then P[k] = P[k] - (small - flake) * 9 end
  end end
end

local function show(im, P, paint)
  local c = {}
  for i = 0, P.w * P.h - 1 do c[i] = P[i] > 0.62 and 2 or P[i] > 0.27 and 1 or 0 end
  local function at(x, y) return x >= 0 and y >= 0 and x < P.w and y < P.h and c[y * P.w + x] or 0 end
  local seen = {}
  for y = 0, P.h - 1 do for x = 0, P.w - 1 do -- crumbs of one to three pixels go
    if at(x, y) > 0 and not seen[y * P.w + x] then
      local list, i = {{x, y}}, 1; seen[y * P.w + x] = true
      while list[i] do
        for v = -1, 1 do for u = -1, 1 do
          local a, b = list[i][1] + u, list[i][2] + v
          if at(a, b) > 0 and not seen[b * P.w + a] then seen[b * P.w + a] = true; list[#list + 1] = {a, b} end
        end end
        i = i + 1
      end
      if #list < 4 then for _, q in ipairs(list) do c[q[2] * P.w + q[1]] = 0 end end
    end
  end end
  for y = 0, P.h - 1 do for x = 0, P.w - 1 do -- and no pixel stays alone in the middle of another colour
    local k, near = y * P.w + x, {at(x - 1, y), at(x + 1, y), at(x, y - 1), at(x, y + 1)}
    local lo, hi = math.min(table.unpack(near)), math.max(table.unpack(near))
    if c[k] < lo then c[k] = lo elseif c[k] == 2 and hi < 2 then c[k] = 1 end
    if c[k] > 0 then L.px(im, x, y, paint[3 - c[k]]) end
  end end
end

-- Writes with somebody's hand: letters are "width:stroke/stroke/...". dip = letters painted before the brush goes back into the tin.
local function write(P, hand, text, x, y)
  local n = 0
  for ch in text:gmatch(".") do
    local g = hand[ch]
    if g then
      local w, all = g:match("^([%d.]+):(.*)$")
      local b = {}; for k, v in pairs(hand.brush) do b[k] = v end
      b.load = (b.load or 0.95) - (hand.dip and (n % hand.dip) / hand.dip * 0.18 or 0)
      local oy = y + (L.rnd() - 0.5) * (hand.sway or 0) + (hand.rise or 0) * n
      for one in all:gmatch("[^/]+") do stroke(P, one, b, x, oy) end
      x = x + tonumber(w) + hand.gap; n = n + 1
    else x = x + hand.space end
  end
  return x - hand.gap
end
-- Writes with letters cut out of a plate: rows are separated by "/", "#" is paint.
local function stencil(P, plate, text, x, y)
  for ch in text:gmatch(".") do
    local g = plate[ch]
    if g then
      local j, w = 0, 0
      for row in g:gmatch("[^/]+") do for i = 1, #row do if row:sub(i, i) == "#" then add(P, x + i - 1, y + j, 0.95) end end; j = j + 1; w = math.max(w, #row) end
      x = x + w + plate.gap
    else x = x + plate.space end
  end
  return x - plate.gap
end

-- The hands ---------------------------------------------------------------------------------------------------------------
-- Paints shop signs from memory: a flat brush, bouncing letters, legs kicked out.
local BEDS = {gap = 2, space = 5, sway = 1.6, dip = 4, brush = {a = 1.6, b = 1.05, shake = 0.4, dry = 0.25, hair = 0.5, taper = 0.12},
  L = "8:1.6,0.5 1.4,12/1.4,12 4,12.2 7.8,11.2", I = "3:1.6,1 1.4,12.4", N = "10:1.5,12.4 1.7,1/1.7,1 8,12/8.2,12 8.8,0.2", E = "8:1.6,1 1.4,12/1.6,1.2 7.2,0.6/1.6,6.4 6,6/1.4,12 7.6,11.6",
  ["4"] = "10:3.6,0.6 1.6,8.4 9.4,8/6.8,4 6.4,13.4", D = "10:1.6,0.8 1.4,12.2/~0.6,1.2 5,1 8.4,4 8.4,8.6 5,11.8 0.8,12.2", R = "9:1.6,0.8 1.4,12.4/~0.8,1.2 5,0.8 7.6,2.8 6.6,5.6 2,7/~3.4,6.8 5.6,9.4 9.4,13",
  Y = "9:~0.8,0.8 2,4.6 4.6,6.6/~8.4,0.4 5.6,6 3.4,13", B = "9:1.6,0.8 1.4,12.2/~0.8,1.2 5,0.8 7,2.8 5.6,5.4 2,6.2/~2,6.2 6.2,6.6 8.2,9.2 6,11.8 1,12.2", S = "8:~7.4,2 4.8,0.8 2,2.2 2.4,5 5.8,7.2 6.8,9.8 4.6,12.2 1,11.2"}
-- A lump of chalk and somebody in a hurry who does not want to be seen: straight cuts, no curves.
local KNOCK = {gap = 2.6, space = 5, sway = 1.4, brush = {a = 1.2, shake = 0.5, dry = 0.15, hair = 0.8, grain = 0.9, lean = -0.06},
  K = "9:1.4,0.4 1.6,15/8.8,0 1.8,8.6/3.8,6.8 9.4,15", N = "9:1.4,15 1.4,0.8 8,14.4 8.4,0", O = "10:5,0.8 8.8,4.8 8.4,11 5,14.6 1.4,10.4 1.6,4.4 5.4,0.8", C = "9:8.8,3 5.4,0.8 1.6,5.4 1.8,10.8 5,14.6 8.8,12"}
-- Whoever keeps the lamps out: a wide brush, square letters, plenty of paint.
local DARK = {gap = 2.4, space = 5, sway = 1, dip = 5, brush = {a = 1.8, b = 1.3, shake = 0.5, dry = 0.25, hair = 0.5},
  K = "10:2,1.4 2,12.6/8.4,1.2 3.6,7/4.4,6.4 9,12.8", E = "9:2,1.4 2,12.6/2,1.4 8,1.4/2,7 7,6.8/2,12.6 8,12.6", P = "9:2,1.4 2,13/2,1.4 7.4,1.6 7.4,7 2,7.6", I = "5:2,1.4 2,12.8", T = "10:0,1.4 9.6,1.4/4.8,1.4 4.8,13"}
local BARE = {gap = 3, space = 5, sway = 0.6, brush = {a = 1.75, b = 1.3, shake = 0.3, wipe = true},
  D = "12:2,1.4 2,12.6/2,1.4 6.4,1.4 9.8,4.4 9.8,9.6 6.4,12.6 2,12.6", A = "12:1.8,13 4.8,1.4 6.8,1.4 10.2,13/3.4,9 9,9", R = "11:2,1.4 2,13/2,1.4 8.8,1.6 8.8,6.6 2,7.4/5,7 9.6,13", K = "11:2,1.4 2,13/9.4,1.4 3.6,7.2/4.6,6.6 9.8,13"}
-- An angry spray can: round and fast.
local DOOR = {gap = 1.8, space = 6, sway = 2, brush = {a = 1.5, shake = 0.5, hair = 0.3, mist = 0.8, lean = 0.1},
  I = "4:2.6,0.6 2.6,14", T = "10:~0.6,2 5,1.4 10.6,0.6/5.8,1.2 6,14.4", O = "10:~7.4,1.2 3.4,2 1.8,7.4 3.6,13 7,12.8 9.4,7.6 8,2 4.8,1", K = "10:2.6,0.4 2.4,14/~10,0.4 6.6,4.6 3,8/~4,7.4 6.6,10 10,14.6",
  U = "10:~2,0.8 1.8,8 4,13.2 7.4,12.4 9.2,6 9.4,0.8", R = "10:2.6,0.6 2.4,14/~2.4,1.4 6.6,1 9.2,3.6 7.2,7.2 2.6,8.2/~4.8,8 7.2,10.6 10,14.4", D = "10:2.6,0.6 2.4,14/~2.2,1.2 6.6,1.8 9.4,6.4 8,11.4 2.4,13.8"}
-- A finger on the lips, and as few letters as possible, each one quieter than the last.
local QUIET = {gap = 2, space = 5, brush = {a = 1.5, b = 1.1, shake = 0.3, dry = 0.3, hair = 0.5},
  S = "11:~9.6,2.4 6,0.8 2.4,2.6 3,6 7.6,8.6 9.4,12 6.4,15 1.4,13.6", H = "10:1.6,2.6 1.4,15/8.4,2.2 8.4,15/1.6,9 8.4,8.4", h = "8:1.5,5.6 1.4,15/6.8,5.4 6.8,15/1.5,10.6 6.6,10"}
-- Went up the ladder with the pot in one hand: long light strokes.
local UP = {gap = 2.4, space = 5, sway = 1, dip = 3, brush = {a = 1.35, b = 1, shake = 0.5, dry = 0.25, hair = 0.5},
  W = "12:1.2,0.8 3.8,11.6/3.8,11.6 6.4,2.6/6.2,2.6 8.6,11.6/8.6,11.6 11.6,0", E = "8:1.6,0.8 1.4,11.6/1.6,1 7.4,0.4/1.6,6 6.6,5.6/1.4,11.6 7.4,11.2", N = "9:1.4,12 1.8,0.8/1.8,0.8 7.4,11.8/7.6,11.8 8.2,0", T = "9:0.4,1.4 8.8,0.6/4.8,1 4.4,12.2",
  U = "9:~1.6,0.4 1.4,7.4 3.6,11.6 6.6,10.6 7.8,6 8,0/8,0 7.8,12", P = "9:1.8,0.8 1.4,12.6/~1,1.2 5.4,0.6 7.8,3 6,6.4 1.8,7"}
-- Wide flat brush, too much paint: everything runs down.
local BELOW = {gap = 2, space = 5, rise = 1.1, brush = {a = 1.7, b = 1, shake = 0.4, dry = 0.1, hair = 0.4},
  B = "10:2,0.8 1.8,12/~1,1 6,0.8 8,3 6,5.8 2,6.2/~2,6.2 7,6.6 8.6,9.4 6,12 1,12.2", E = "9:2,0.8 1.8,12/2,1 8,0.6/2,6.4 6.6,6/1.8,12 8.4,11.6", L = "9:2,0.6 1.8,12/1.8,12 8.4,11.6", O = "12:~7.4,0.8 3,1.8 1.8,6.4 3.6,11.6 7.8,11.6 10.4,7 9,2 5,0.8", W = "17:1.6,0.6 4.6,11.8/4.6,11.8 8.4,3.4/8.4,3.4 11.8,11.8/11.8,11.8 15.6,0.2"}
-- The gardener: a small round brush and round letters.
local PODS = {gap = 1.6, space = 5, sway = 1, dip = 6, brush = {a = 1.2, shake = 0.35, dry = 0.15, hair = 0.4},
  H = "8:1.4,0.8 1.4,10.4/6.8,0.8 6.8,10.4/1.4,5.6 6.8,5.4", O = "9:~5,0.8 2,1.8 1.2,5.6 2.6,9.6 5.4,10.2 7.6,7.6 7.6,3.4 4.4,0.8", L = "7:~1.4,0.8 1.4,8.4 3,10.2 6.4,10", D = "9:1.4,0.8 1.4,10.4/~1.2,1 5.4,1.4 7.6,5 6,9.4 1.4,10.4",
  Y = "8:~1,0.8 1.8,4.6 4,5.6/~7,0.6 5.4,5 3.4,10.8", U = "8:~1.4,0.8 1.4,7.4 3.2,10.2 6,9.4 6.8,6.6 6.8,0.8", R = "8:1.4,0.8 1.4,10.6/~1.2,1 5.4,1 6.4,3.4 4.6,5.6 1.6,5.8/3.4,5.8 7,10.6", B = "8:1.4,0.8 1.4,10.4/~1.2,1 5.2,1 6,3.2 4.4,5.2 1.6,5.4/~1.6,5.4 5.8,5.6 7,8 5.2,10.2 1.2,10.4",
  E = "8:~6.6,1.4 3.6,0.8 1.4,3 1.2,7.4 3,10.2 6.8,9.8/1.4,5.4 5.6,5.4", A = "8:1.2,10.6 3.8,0.8/3.8,0.8 7,10.6/2.2,7 6,7", T = "8:0.8,1 7.4,1/4,1 4,10.6"}
-- Fat soft letters that lean on each other.
local WARM = {gap = 1.2, space = 4, sway = 1.2, brush = {a = 1.55, shake = 0.4, hair = 0.4},
  S = "9:~7.6,2.4 5.4,1.4 2.6,2 2,4.4 4,6.2 7,7.4 7.6,10 5.4,12 1.8,11.4", T = "9:~0.8,2.2 4.6,1.6 8.8,1.8/~4.8,1.8 4.4,7 4.8,12.2", I = "4:~2,1.8 2,7 2.2,12.2", L = "7:~2,1.4 1.8,8 2.6,11.6 6.6,12",
  W = "13:~1.6,1.8 2.4,8 4.4,12 6.6,8 6.8,4/~6.8,4 7.6,9 9.4,12 11.4,8 12,1.6", A = "10:~1.6,12.4 3,6 5,1.6 7.4,6 8.8,12.4/~3,8.8 5.4,8.4 8,8.8", R = "9:~2,1.8 1.8,7 2,12.4/~2,1.8 5.8,1.4 7.6,4 5.4,7 2.4,7.4/~4,7 5.8,9.6 8.4,12.2", M = "13:~1.6,12.4 2,6 2.6,1.8/~2.6,1.8 4.6,5.6 6.6,8.4/~6.6,8.4 8.8,5.6 10.6,1.8/~10.6,1.8 11.2,7 11.6,12.4"}
-- Signs for parcels all day long.
local SIGN = {gap = 1.8, space = 5, sway = 0.8, brush = {a = 1.15, shake = 0.4, dry = 0.3, hair = 0.5, taper = 0.15, lean = 0.2},
  S = "8:~8.6,1.6 6,0.4 3.6,2 4,4.8 6.6,6.8 7,9.6 4.6,11.8 1.4,10.8", I = "4:3,0.6 3,12", G = "10:~9.4,2 6.4,0.4 3.2,3 2.4,8 4.6,11.8 8,10.8 9,7.4/9.4,7 5.8,7.2", N = "10:2.8,12 2.8,0.8/2.8,0.8 8.8,11.8/8.8,11.8 9.4,-0.4", H = "10:2.8,0.6 2.8,12/9,0 9,12.2/2.8,6.4 9.2,5.6",
  E = "8:2.8,0.6 2.8,11.8/2.8,0.8 8.2,0.2/2.8,6 7.2,5.6/2.8,11.8 8.4,11.4", R = "9:2.8,0.6 2.8,12/~2,1.2 6.6,0.2 8.6,2.8 6.6,5.8 3,6.6/~4.6,6.4 6.8,9 10.4,12.6"}
-- The city's own plates: heavy ones for warnings, narrow ones for directions.
local HEAVY = {gap = 2, space = 5,
  M = "###......###/###.#..#.###/###.##.##.###/###.#####.###/###.#####.###/###..###..###/###..###..###/###...#...###/###.......###/###.......###/###.......###/###.......###", I = "###/###/###/###/###/###/###/###/###/###/###/###",
  N = "###....###/###.#..###/###.##.###/###.##.###/###.##.###/###.##.###/###.##.###/###.##.###/###.##.###/###..#.###/###....###/###....###", D = "###.###../###.####./###..####/###...###/###...###/###...###/###...###/###...###/###...###/###..####/###.####./###.###..",
  T = "###.###.###/###.###.###/###.###.###/....###..../....###..../....###..../....###..../....###..../....###..../....###..../....###..../....###....", H = "###.....###/###.....###/###.....###/###.....###/###.....###/###.###.###/###.###.###/###.....###/###.....###/###.....###/###.....###/###.....###",
  E = "###.####/###.####/###...../###...../###...../###.###./###.###./###...../###...../###...../###.####/###.####", G = "..###.##../.####.###./####...###/###......./###......./###......./###..#####/###..#####/###....###/####...###/.####.###./..###.##..",
  A = "....##.##..../....##.##..../...###.###.../...###.###.../...##...##.../..###...###../..###.#.###../..##..#..##../.###.###.###./.###.....###./.###.....###./.###.....###.", P = "###.###../###.####./###..####/###...###/###...###/###..####/###.####./###.###../###....../###....../###....../###......"}
local NARROW = {gap = 2, space = 5,
  L = "##..../##..../##..../##..../##..../##..../##..../##..../##..../##..../##.###/##.###", O = ".##.##./###.###/##...##/##...##/##...##/##...##/##...##/##...##/##...##/##...##/###.###/.##.##.", S = ".##.###/###.###/##...../##...../##...../.###.../...###./.....##/.....##/.....##/###.###/###.##.",
  T = "##.##.##/##.##.##/...##.../...##.../...##.../...##.../...##.../...##.../...##.../...##.../...##.../...##...", P = "##.###./##.####/##...##/##...##/##...##/##.####/##.###./##...../##...../##...../##...../##.....", R = "##.###./##.####/##...##/##...##/##...##/##.####/##.###./##.##../##.###./##..##./##...##/##...##",
  E = "##.###/##.###/##..../##..../##..../##.##./##.##./##..../##..../##..../##.###/##.###", Y = "##....##/##....##/##....##/.##..##./.##..##./..#..#../...##.../...##.../...##.../...##.../...##.../...##..."}
-- Two people who take their time: one counts days, one is not sure that anybody is there.
local DAYS = {gap = 1, space = 3,
  M = "##...##/###.###/#######/##.#.##/##.#.##/##...##/##...##/##...##/##...##", O = ".####./##..##/##..##/##..##/##..##/##..##/##..##/##..##/.####.", N = "##...##/###..##/###..##/####.##/##.#.##/##.####/##..###/##..###/##...##", T = "######/######/..##../..##../..##../..##../..##../..##../..##..",
  U = "##..##/##..##/##..##/##..##/##..##/##..##/##..##/######/.####.", E = "#####/##.../##.../##.../####./##.../##.../##.../#####", W = "##...##/##...##/##...##/##...##/##.#.##/##.#.##/#######/###.###/.#...#.", D = "####../##.##./##..##/##..##/##..##/##..##/##..##/##.##./####.."}
local HELLO = {gap = 2, space = 3,
  H = "#...#/#...#/#...#/#...#/#####/#...#/#...#/#...#/#...#", E = "#####/#..../#..../#..../####./#..../#..../#..../#####", L = "#..../#..../#..../#..../#..../#..../#..../#..../####.", l = "#..../#..../#..../#..../#..../#..../#..../#..../#..../#####", O = ".###./##..#/#...#/#...#/#...#/#...#/#..##/.###.", ["?"] = ".###./#...#/....#/....#/...#./..#../..#../...../..#../..#.."}

local function marks()
  local s = sheet("marks", 512, 256)
  local function paint(id, w, h, draw) s.add(id, w, h, function(im) L.seed(#id * 7 + w * 3 + h); strokes = 0; draw(im) end, false) end
  -- On the walls -----------------------------------------------------------------------------------------------------------
  paint("m-beds", 110, 38, function(im)
    local P = wall(im)
    write(P, BEDS, "LINE 4", 1, 1)
    local x = write(P, BEDS, "DRY BEDS", 1, 20)
    local b = {a = 1.7, b = 1.5, shake = 0.3, hair = 0.5, dry = 0.2}
    stroke(P, "~0,0.6 9,0.6 21,0", b, x + 5, 26.5); stroke(P, "13,-6.6 21.4,0 13.4,6.8", b, x + 5, 26.5)
    drip(P, 14, 28, 5); drip(P, 47, 28, 3)
    years(P, 6, 0.74, 0.74); show(im, P, WHITE)
  end)
  paint("m-knock", 90, 44, function(im)
    local P, b = wall(im), KNOCK.brush
    write(P, KNOCK, "KNOCK", 1, 27)
    stroke(P, "~40,22 53,21 64,13", b); stroke(P, "55,10.4 64.6,12.4 63,21.4", b)
    -- the crack: at every corner the old direction goes on a little
    local c, d = {a = 1.05, b = 0.95, hair = 0.3}, {a = 0.6, hair = 0.3}
    stroke(P, "83,0 75,8 83,14 73,22 81,29 75,36 80,40 77,44", c)
    for _, t in ipairs{"75,8 71,12", "83,14 88,17.6", "73,22 68.6,25.6", "81,29 86,33.4", "75,36 71.6,40"} do stroke(P, t, d) end
    years(P, 18, 0.8, 0.79); show(im, P, WHITE)
  end)
  paint("m-days", 30, 74, function(im)
    local P, b = wall(im), {a = 0.9, b = 0.9, shake = 0.3, hair = 0.5}
    stroke(P, "2,1 2,73", b)
    for y = 5, 71, 6 do stroke(P, "2," .. y .. " " .. ((y - 5) % 12 == 0 and 6 or 4) .. "," .. y, {a = 0.6, b = 0.6, shake = 0.2}) end
    stencil(P, DAYS, "MON", 8, 53); stencil(P, DAYS, "TUE", 9, 33); stencil(P, DAYS, "WED", 8, 8)
    years(P, 21, 0.78, 0.78); show(im, P, WHITE)
    P = wall(im)
    stroke(P, "~3,64 9,63.4 17,64.4 23,63.4 28,64", b); stroke(P, "~3,44 9,44.6 16,43.6 28,44", b); stroke(P, "~3,20 12,19.4 29,20", b); stroke(P, "~7,23.4 16,22.8 28,23.4", b)
    years(P, 28, 0.8, 0.8); show(im, P, RED)
  end)
  paint("m-dark", 74, 48, function(im)
    local P = wall(im)
    write(P, DARK, "KEEP IT", 3, 1)
    -- the last word is wall, left bare in a block of paint
    for i, t in ipairs{"3,22 70,21.4", "2,25.6 71,25.2", "3,29.2 73,28.8", "2,32.8 72,32.6", "3,36 69,35.8"} do stroke(P, t, {a = 2.4, b = 2.4, shake = 1, hair = 0.35 + i * 0.1, dry = 0.4}) end
    drip(P, 11, 34, 7); drip(P, 47, 34, 9, 2); drip(P, 63, 34, 5)
    write(P, BARE, "DARK", 11, 21.6)
    years(P, 37, 0.8, 0.77); show(im, P, WHITE)
  end)
  paint("m-lamp", 34, 40, function(im)
    local P, b = wall(im), {a = 1.1, b = 1.1, shake = 0.3, hair = 0.4}
    stroke(P, "17,0 17,4", b); area(P, "13,3 21,3 21,10 13,10", {hair = 0.3}); stroke(P, "12,6.4 22,6.4", {a = 0.5, b = 0.5, wipe = true})
    area(P, "~17,9.4 24,11.4 27.8,17 27.6,23.4 23.6,29 17,31.2 10.4,29 6.4,23.4 6.2,17 10,11.4 17,9.4", {hair = 0.4})
    for _, r in ipairs{"17,34.4 17,38.8", "11.2,33.8 9.4,37.6", "22.8,33.8 24.6,37.6", "3.2,20.4 0,20.4", "3.6,15 0.6,13.6", "3.6,25.8 0.6,27.4", "30.8,20.4 34,20.4", "30.4,15 33.4,13.6", "30.4,25.8 33.4,27.4"} do stroke(P, r, {a = 0.95, hair = 0.3}) end
    years(P, 45, 0.8, 0.79); show(im, P, WHITE)
    P = wall(im); b = {a = 1.8, b = 1.5, hair = 0.5, dry = 0.2}
    stroke(P, "6,9.4 28.4,31.6", b); stroke(P, "28.4,9 5.4,32", b); drip(P, 6, 30, 5)
    years(P, 48, 0.8, 0.8); show(im, P, RED)
  end)
  paint("m-door", 102, 44, function(im)
    local P = wall(im)
    write(P, DOOR, "IT TOOK", 10, 2); write(P, DOOR, "OUR DOOR", 3, 21)
    drip(P, 8, 34, 5); drip(P, 34, 34, 7); drip(P, 61, 32, 8); drip(P, 82, 32, 5)
    years(P, 56, 0.78, 0.78); show(im, P, RED)
  end)
  paint("m-quiet", 78, 46, function(im)
    local P, b = wall(im), {a = 1.35, b = 1.2, shake = 0.3, hair = 0.45}
    stroke(P, "~10,35 4,28 1.8,18 5,8 12,2.6 20,1.6 28,4 34,11 35.4,19 33.6,27 31,31", b)
    for _, x in ipairs{11.4, 25.4} do dot(P, x, 13, 2.2); dot(P, x, 15.4, 2.2); stroke(P, x + 0.8 .. ",13 " .. x + 0.8 .. ",13", {a = 0.8, wipe = true}) end
    stroke(P, "~7,8 10.6,6 14.4,7", b); stroke(P, "~22.4,7 26,6 30,8.4", b)
    stroke(P, "~9.6,26 18,27.4 27.6,25.4", b)
    -- the hand: one finger up, three folded, kept apart by bare wall
    stroke(P, "16.6,24 18.6,40", {a = 3.3, wipe = true}); area(P, "14,34 34,32 36,46 14,46", {wipe = true})
    stroke(P, "16.6,24 18.6,41", {a = 2.2, hair = 0.4})
    for i = 0, 2 do stroke(P, 23.2 + i * 4.3 .. "," .. 36.4 + i * 0.5 .. " " .. 23 + i * 4 .. ",41", {a = 1.8, hair = 0.4}) end
    area(P, "~16.6,41 24,42 33,41 32,46.6 18,46.6 16.6,41", {hair = 0.4})
    write(P, QUIET, "SHh", 43, 12)
    years(P, 65, 0.82, 0.8); show(im, P, TEAL)
  end)
  paint("m-up", 70, 46, function(im)
    local P, b = wall(im), {a = 1.6, b = 1.4, shake = 0.4, hair = 0.5}
    write(P, UP, "WE", 1, 1); write(P, UP, "WENT", 1, 16.6); write(P, UP, "UP", 1, 32)
    stroke(P, "~58,44 57,26 58,3", b); stroke(P, "49.6,12 58,2.4 67,12.6", b)
    years(P, 82, 0.8, 0.79); show(im, P, GREEN)
  end)
  paint("m-gap", 126, 20, function(im)
    local P = wall(im)
    stencil(P, HEAVY, "MIND THE GAP", 1, 4)
    for x = 0, 125 do for _, y in ipairs{0, 1, 18, 19} do if x % 42 ~= 0 then add(P, x, y, 0.9) end end end
    years(P, 85, 0.68, 0.74); show(im, P, WHITE)
  end)
  paint("m-below", 68, 48, function(im)
    local P = wall(im)
    write(P, BELOW, "BELOW", 1, 1)
    local b = {a = 1.9, b = 1.5, shake = 0.3, hair = 0.4}
    stroke(P, "31,22 31,43", {a = 2.4, b = 1.2, hair = 0.4}); stroke(P, "21,34 31,44", b); stroke(P, "41,34 31,44", b)
    drip(P, 3, 10, 8); drip(P, 14, 12, 5); drip(P, 40, 13, 5); drip(P, 54, 14, 10); drip(P, 61, 14, 6)
    years(P, 96, 0.84, 0.8); show(im, P, TEAL)
  end)
  paint("m-pods", 94, 42, function(im)
    local P = wall(im)
    stroke(P, "15.5,25 15.5,41", {a = 1.5, b = 1, hair = 0.4})
    for _, t in ipairs{"~15,41 9,40 3,35 0.6,28.6 7,31 12,35.6 15.6,41", "~16,41 22,40 28,35 30.4,28.6 24,31 19,35.6 15.4,41"} do area(P, t, {hair = 0.4}) end
    write(P, PODS, "HOLD", 35, 1); write(P, PODS, "YOUR", 35, 15); write(P, PODS, "BREATH", 35, 29)
    years(P, 105, 0.82, 0.8); show(im, P, GREEN)
    P = wall(im) -- a fat spotted pod with its mouth open, and what comes out of it
    area(P, "~15.5,8 21,10.6 25,16 24.4,22.4 20,27.4 15.5,29 11,27.4 6.6,22.4 6,16 10,10.6 15.5,8", {hair = 0.4})
    area(P, "~9,5.4 12,4.4 19,4.4 22,5.4 20.4,8.4 18.4,11 12.6,11 10.6,8.4 9,5.4", {}); area(P, "11.6,6 19.4,6 18.4,7.6 12.6,7.6", {wipe = true})
    for _, q in ipairs{{8.6,17.4,1.3},{22.6,17,1.2},{9.4,21.6,0.9},{15.6,12.6,1.1},{21.8,21.4,0.9}} do stroke(P, q[1] .. "," .. q[2] .. " " .. q[1] .. "," .. q[2], {a = q[3], wipe = true}) end
    for _, q in ipairs{{15.5,1.4},{9.6,1.6},{21.4,1.6},{4.6,4.4},{26.4,4.4}} do dot(P, q[1], q[2], 1.1) end
    years(P, 108, 0.84, 0.84); show(im, P, RED)
    P = wall(im); local b = {a = 1.5, b = 1.3, hair = 0.5, dry = 0.2}
    stroke(P, "3.6,8.4 27.6,30.6", b); stroke(P, "27.6,8 3.2,30.8", b)
    years(P, 109, 0.84, 0.8); show(im, P, WHITE)
  end)
  paint("m-warm", 58, 46, function(im)
    local P, b = wall(im), {a = 1.1, shake = 0.2, hair = 0.5, dry = 0.4}
    for i = 0, 2 do stroke(P, "~0,14 -1.8,10.6 1.4,6.6 -1.4,3 0.4,0", b, 17 + i * 11, i == 1 and 1 or 2) end
    years(P, 115, 0.8, 0.8); show(im, P, WHITE)
    P = wall(im)
    write(P, WARM, "STILL", 9, 17); write(P, WARM, "WARM", 5, 31.6)
    years(P, 118, 0.78, 0.77); show(im, P, RED)
  end)
  paint("m-nine", 44, 60, function(im)
    local P, b = wall(im), {a = 4.7, b = 2.2, turn = 24, hair = 1, dry = 0.15}
    stroke(P, "~34,13 27,5 16,6 7,15 9,27 19,31 29,25 35,15", b)
    b.dry = 0.55; stroke(P, "~35,11 36,24 32,38 23,46 8,47", b)
    drip(P, 11, 24, 8); drip(P, 20, 28, 6, 2); drip(P, 13, 44, 9, 2); drip(P, 25, 40, 11); drip(P, 32, 38, 6)
    years(P, 125, 0.74, 0.77); show(im, P, WHITE)
  end)
  paint("m-lost", 74, 28, function(im)
    local P = wall(im)
    local x = stencil(P, NARROW, "LOST", 1, 1); stencil(P, NARROW, "PROPERTY", 1, 15)
    years(P, 135, 0.74, 0.76); show(im, P, WHITE)
    P = wall(im) -- the arrow, in three pieces like everything cut from a plate
    for i = x + 5, 62 do for y = 5, 8 do if i ~= x + 14 and i ~= x + 24 then add(P, i, y, 0.95) end end end
    for i = 0, 7 do for y = i, 13 - i do add(P, 64 + i, y, 0.95) end end
    years(P, 137, 0.76, 0.78); show(im, P, TEAL)
  end)
  paint("m-sign", 86, 32, function(im)
    local P, b = wall(im), SIGN.brush
    write(P, SIGN, "SIGN HERE", 3, 1)
    stroke(P, "3,19 13,29", {a = 1.5, b = 1.2, hair = 0.5, shake = 0.4}); stroke(P, "13,18.4 3,29.6", {a = 1.5, b = 1.2, hair = 0.5, shake = 0.4})
    stroke(P, "~18,29.4 40,28.4 62,29.6 84,28.4", {a = 1, b = 1, hair = 0.6, dry = 0.3})
    years(P, 147, 0.8, 0.8); show(im, P, RED)
  end)
  paint("m-child", 90, 56, function(im)
    local c, big = {a = 0.95, shake = 0.3, grain = 0.85}, {a = 1.25, shake = 0.5, grain = 0.85}
    local function chalk(colour, draw) local P = wall(im); draw(P); show(im, P, colour) end
    chalk(GREEN, function(P) stroke(P, "~0,54 20,54.6 45,53.6 70,54.6 90,54", c); for _, x in ipairs{1, 51} do stroke(P, x + 1 .. ",54 " .. x .. ",50", c); stroke(P, x + 2 .. ",54 " .. x + 3 .. ",51", c) end end)
    chalk(RED, function(P) area(P, "8,3 14,3.4 13.6,13 7.6,13", {grain = 0.85}); stroke(P, "12,8.4 12,8.4", {a = 0.7, wipe = true}) end) -- a door that it carries
    chalk(TEAL, function(P) stroke(P, "~19,5 16.6,8 18,11.4 21,11.6 23,8.6 21.6,5.4 18.6,5", c) end) -- and a wheel
    chalk(WHITE, function(P)
      stroke(P, "3.4,9 5,14 25,14 26.4,8.6", c)
      for i = 0, 6 do local x, k = 6.4 + i * 5.6, (i - 3) * 0.6; stroke(P, x .. ",31 " .. x + k .. ",40 " .. x + k * 0.4 .. ",51.6 " .. x + k * 0.4 + 2.6 .. ",51.8", c) end
      stroke(P, "3.6,15.6 41,15 42,30.6 3.6,31.4 3.6,15", big)
      area(P, "~46,6 40.4,8 38,14 40.4,20 46,22 51.6,20 54,14 51.6,8 46,6", {wipe = true}); area(P, "~46,9.4 42.8,10.8 41.4,14 42.8,17.2 46,18.6 49.2,17.2 50.6,14 49.2,10.8 46,9.4", {})
      stroke(P, "~46,6 40,8 37.8,14 40,20 46,22.2 52,20 54.2,14 52,8 45,6.2", big)
      for i = 0, 11 do local t = (i + 0.5) / 12 * 6.283; local r = i % 2 == 0 and 14.4 or 13; if i ~= 5 and i ~= 6 then stroke(P, 46 + math.cos(t) * 11 .. "," .. 14 + math.sin(t) * 11 .. " " .. 46 + math.cos(t) * r .. "," .. 14 + math.sin(t) * r, c) end end
    end)
    chalk(TEAL, function(P) for i = 0, 2 do area(P, 7 + i * 7 .. ",19 " .. 12 + i * 7 .. ",19 " .. 12 + i * 7 .. ",25 " .. 7 + i * 7 .. ",25", {}) end end)
    chalk(RED, function(P) stroke(P, "~27.8,21 29.2,25 32.4,27 35.6,25 37,21.4", {a = 1.2}) end)
    local key, rows = {t = TEAL, r = RED, w = WHITE, g = GREEN}, {
      "...ttt", "..ttttt", ".tt.t.tt", ".ttttttt....rrr", ".t.ttt.t...rrrrr", "..t...t...rr.r.rr", "t..ttt....rrrrrrr", "tt..tt....r.rrr.r", ".tt.tt.....r...r", "..ttttt.....rrr.....www", "...ttttt.....rr....w.w.w",
      "....tt.tt..rrrrr...wwwww", "....tt..trrr.rr.rr.w...w", "....tt...r..rrrr.rr.www", "....tt......rrrr..rwwww...g.g", "....tt.....rrrrrr....ww.w.ggg...g", "....tt.....rrrrrr....ww..wg.gg..g", "...tttt....rrrrrr....ww...gggggg",
      "...t..t...rrrrrrrr..w.w...ggggggg", "..tt..tt....r..r....w..w...gggggg", "..t....t....r..r....w..w...g.g.g.g", "..t....t....r..r....w..w...g.g.g.g", ".tt....tt..rr..rr..ww..ww..g.g.g.g"}
    for j, row in ipairs(rows) do for i = 1, #row do local p = key[row:sub(i, i)]; if p then L.px(im, 55 + i, 30 + j, p[L.noise(i, j, 1.6, 33) > 0.66 and 2 or 1]) end end end
  end)
  paint("m-hello", 40, 12, function(im)
    local P = wall(im)
    for i, c in ipairs{{"H", 2}, {"E", 2}, {"l", 1}, {"L", 3}, {"O", 3}, {"?", 1}} do stencil(P, HELLO, c[1], i * 7 - 7, c[2]) end
    show(im, P, WHITE)
  end)
  -- Notes -----------------------------------------------------------------------------------------------------------------
  local key = {W = SE[6], w = SE[5], g = SE[4], d = SE[3], k = ST[4], K = ST[5], S = ST[7], s = ST[6], m = ST[5], M = ST[4], c = CO[6], C = CO[5], i = INK}
  s.add("note", 18, 14, function(im) L.stamp(im, { -- a sheet that leans on the wall, a stone on its corner
    "....WWWWWWWWWW..",
    "...WWWWWWWWWWw..",
    "...WkkkWkkkkWw..",
    "...WWWWWWWWWw...",
    "..WWkkkkWkkWw...",
    "..WWWWWWWWWWw...",
    "..WkkWkkkkWw....",
    ".WWWWWWWWWiii...",
    ".WWkkkWWiSSSsi..",
    ".WWWWWWwiSsssmi.",
    "wWwwwwwiSssmmmM.",
    "gggggggimmmMMMM."}, key, 1, 1) end)
  s.add("note-wall", 14, 18, function(im) L.stamp(im, { -- hangs by a nail, a little crooked
    ".....SS.....",
    "..WWWSdWWWW.",
    ".WWWWWdWWWW.",
    ".WkkkWWkkkW.",
    ".WWWWWWWWWW.",
    ".WkkkkkWkkW.",
    ".WWWWWWWWWW.",
    ".WkkWkkkkWW.",
    ".WWWWWWWWWw.",
    "WWkkkkWkkWw.",
    "WWWWWWWWWWw.",
    "WWkkWWWWWww.",
    "WWWWWWWWwgg.",
    "WWWWWWWwgcC.",
    "wwwwwwwgC...",
    "............"}, key, 1, 1) end)
  s.add("note-old", 18, 14, function(im) L.stamp(im, { -- the same one gone dull, a corner folded down: already read
    "....gggggg......",
    "...ggggggdc.....",
    "...gkkkggdcc....",
    "...ggggggdCCC...",
    "..ggkkkkgddddd..",
    "..ggggggggggd...",
    "..gkkgkkkkgd....",
    ".gggggggggiii...",
    ".ggkkkgggimmmi..",
    ".ggggggdimmMMMi.",
    "dgdddddimmMMMMM.",
    "KKKKKKKiMMMMMMM."}, key, 1, 1) end)
  -- For the screen ------------------------------------------------------------------------------------------------------------
  -- A sheet to write on. The game keeps its corners (14 px) and stretches the rest, so everything worth a look is in a corner,
  -- and the edges only change in long steps.
  s.add("paper", 48, 48, function(im)
    local step = {{6, 1, 13, 0, 20, 1}, {5, 0, 12, 1, 20, 0}, {8, 1, 14, 0, 20, 1}, {7, 0, 15, 1, 20, 0}}
    local function worn(t, side) -- how much is gone from a side at this place
      if t < 14 or t > 33 then return math.max(math.floor(L.noise(t, side * 9, 3, 41) * 2.6), (t < 2 or t > 45) and 2 or 0) end
      for i = 1, 6, 2 do if t - 14 < step[side][i] then return step[side][i + 1] end end
    end
    for y = 0, 47 do for x = 0, 47 do
      local d = math.min(y - worn(x, 1), x - worn(y, 2), 47 - y - worn(x, 3), 47 - x - worn(y, 4))
      if d >= 0 then L.px(im, x, y, d == 0 and CO[5] or d == 1 and CO[6] or SE[5]) end
    end end
    local function corner(ox, oy, look) -- look gets the distance from the outer edges and from clean paper
      for y = 0, 13 do for x = 0, 13 do
        local px, py = ox + x, oy + y
        if L.solid(im, px, py) then
          local c = look(ox > 0 and 13 - x or x, oy > 0 and 13 - y or y, L.at(im, px, py) == SE[5])
          if c == 0 then im:drawPixel(px, py, 0) elseif c then L.px(im, px, py, c) end
        end
      end end
    end
    corner(0, 0, function(a, b) -- a dog-ear
      if a + b < 11 then return 0 elseif a + b == 11 then return SE[6] elseif a < 11 and b < 11 then return CO[6] elseif a < 12 and b < 12 then return CO[5] end
    end)
    corner(34, 34, function(a, b) -- a piece torn off, the fibres still light
      local q = a + b * 0.8 + ({0, 1, 0, -1, -2, 0, 1, 2, 1, 0, -1, 0, 0, 0})[b + 1]
      return q < 9 and 0 or q < 11 and SE[6] or q < 12 and CO[6] or nil
    end)
    corner(34, 0, function(a, b, clean) -- damp that has dried
      local r = math.sqrt(a * a + b * b) + (L.noise(a, b, 5, 45) - 0.5) * 3
      return clean and (r < 6.4 or r > 9.2 and r < 10.4) and CO[6] or not clean and r < 5 and CO[5] or nil
    end)
    corner(0, 34, function(a, b, clean) -- a cup has stood here
      local r, t = math.sqrt((a - 7.2) ^ 2 + (b - 7.2) ^ 2), math.atan(b - 7.2, a - 7.2)
      return math.abs(r - 5.1) < 0.75 and not (t > 0.3 and t < 0.9) and (clean and CO[6] or CO[5]) or nil
    end)
  end, false)
  -- The camp's radio: a leather case with a loudspeaker, a glowing scale, a handle wound with cloth and an aerial that has been sat on.
  -- Frame 0 listens, 1 and 2 speak.
  local function disc(im, cx, cy, r, fn)
    for y = math.floor(cy - r), math.ceil(cy + r) do for x = math.floor(cx - r), math.ceil(cx + r) do
      local dx, dy = x + 0.5 - cx, y + 0.5 - cy; local d = math.sqrt(dx * dx + dy * dy)
      if d <= r then local c = fn(d, -(dx * 0.45 + dy * 0.89) / math.max(d, 0.01)); if c then L.px(im, x, y, c) end end
    end end
  end
  for f = 0, 2 do s.add("radio" .. f, 40, 40, function(im)
    -- aerial
    local sway = f == 1 and 1 or 0
    L.line(im, 24, 11, 26, 4, SE[4]); L.line(im, 25, 11, 27, 4, SE[5]); L.line(im, 27, 3, 34, 1 + sway, SE[5]); L.line(im, 27, 4, 33, 2 + sway, SE[3]); L.rect(im, 34, 1 + sway, 2, 2, SE[6])
    -- handle
    L.rect(im, 6, 7, 3, 5, CO[3]); L.rect(im, 19, 7, 3, 5, CO[3]); L.rect(im, 7, 5, 14, 3, CO[4]); L.rect(im, 7, 5, 14, 1, CO[5])
    for i = 0, 3 do L.rect(im, 10 + i * 2, 4, 2, 4, i % 2 == 0 and RE[4] or RE[3]) end; L.rect(im, 10, 7, 8, 1, RE[2])
    -- case
    L.rect(im, 1, 12, 28, 24, CO[4]); L.rect(im, 2, 11, 26, 26, CO[4])
    L.rect(im, 2, 11, 26, 1, CO[6]); L.rect(im, 1, 12, 1, 23, CO[5]); L.rect(im, 28, 12, 1, 24, CO[3]); L.rect(im, 1, 35, 28, 1, CO[3]); L.rect(im, 2, 36, 26, 1, CO[2])
    for _, q in ipairs{{1, 11, 1, 1}, {28, 11, -1, 1}, {1, 36, 1, -1}, {28, 36, -1, -1}} do -- steel corners
      for i = 0, 3 do for j = 0, 3 - i do if i + j > 0 then L.px(im, q[1] + i * q[3], q[2] + j * q[4], q[4] > 0 and SE[i + j < 3 and 5 or 4] or SE[3]) end end end
    end
    -- scale
    L.rect(im, 4, 13, 22, 6, INK)
    for x = 5, 24 do for y = 14, 17 do
      local near = math.abs(x - 14.5) / 10
      L.px(im, x, y, (x % 3 == 2 and y > 15) and TE[2] or TE[(near < (f > 0 and 0.62 or 0.3) and y < 16) and 6 or near < 0.75 and 5 or 4])
    end end
    local at = ({10, 16, 18})[f + 1]; L.rect(im, at, 14, 1, 4, RE[3]); L.px(im, at, 14, RE[4])
    -- knobs
    for i = 0, 1 do disc(im, 6.5, 24 + i * 7.5, 2.7, function(d, l) return d > 1.7 and SE[l > 0.3 and 6 or l > -0.4 and 4 or 2] or SE[i == 0 and 4 or 3] end) end
    -- loudspeaker
    disc(im, 18.5, 27.5, 8.2, function(d, l)
      if d > 7.2 then return SE[l > 0.45 and 6 or l > -0.2 and 5 or l > -0.7 and 4 or 3] elseif d > 6.3 then return INK end
      local ring = f == 0 and 4 or f == 1 and 4.6 or 3.4
      if d < 1.9 then return l > 0.2 and SE[5] or SE[3] end
      return math.abs(d - ring) < 0.6 and ST[5] or l < -0.3 and ST[4] or ST[2]
    end)
    -- mended with tape
    L.line(im, 24, 36, 28, 30, RE[3]); L.line(im, 25, 36, 28, 31, RE[4]); L.line(im, 26, 36, 28, 33, RE[3])
    -- what it says
    for k = 1, f do
      local arc = k == 1 and {31, 32, 33, 33, 33, 32, 31} or {33, 34, 35, 36, 36, 37, 37, 37, 36, 36, 35, 34, 33}
      for i, x in ipairs(arc) do L.px(im, x, 27 - #arc // 2 + i - 1, TE[k == f and 6 or 5]) end
    end
  end) end
  for f = 0, 3 do s.add("waves" .. f, 26, 12, function(im) -- the voice as a line, it runs away from the radio
    local last
    for x = 1, 24 do
      local y = 5.5 + math.sin(x * 0.9 - f * math.pi / 2) * 4 * math.sin(x / 25 * math.pi)
      if last then L.line(im, x - 1, last, x, y, TE[5]) end
      last = y
    end
    for y = 0, 11 do for x = 0, 25 do if (y < 3 or y > 8) and L.solid(im, x, y) then L.px(im, x, y, TE[6]) end end end
  end) end
  s.save()
end
if not ONLY or ONLY == "marks" then marks() end
