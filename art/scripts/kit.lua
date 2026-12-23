-- Draws what every area shares ("kit": scrap, crates, cracks, steam, arcs, spikes, lifts, workbench, weapons to be found) and the screen furniture ("ui").
-- pieces: kit ui
local ROOT, ONLY = app.params.root, app.params.only
local L = dofile(ROOT .. "/art/scripts/lib.lua")
local R, INK = L.ramp, L.INK
local ST, SE, RU, TE, CO, RE, MO, GL, AL = R.stone, R.steel, R.rust, R.teal, R.coat, R.red, R.moss, R.glow, R.alarm
local function a(c, alpha) return app.pixelColor.rgba(app.pixelColor.rgbaR(c), app.pixelColor.rgbaG(c), app.pixelColor.rgbaB(c), alpha) end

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
local function bevel(im, x, y, w, h, c, hi, lo)
  L.rect(im, x, y, w, h, c)
  L.rect(im, x, y, w, 1, hi); L.rect(im, x, y + h - 1, w, 1, lo)
end
local function rust(im, x, y, w, h, salt, level)
  for v = y, y + h - 1 do for u = x, x + w - 1 do
    if L.solid(im, u, v) then
      local n = L.noise(u, v, 7, salt) * 0.65 + L.noise(u, v, 3, salt + 1) * 0.35
      if n > level + 0.12 then L.px(im, u, v, RU[3]) elseif n > level then L.px(im, u, v, RU[2]) end
    end
  end end
end

-- THE NEW WEAPONS ----------------------------------------------------------------------------------------------------
-- A pipe hammer, a shotgun and firebombs, each in three sizes: lying in the world, small for the corner of the screen, big for the card.
-- They keep their marks in every size: teal valve with a red wheel; two water pipes on a wooden stock; brown and green bottles with a rag.
local BR = {RU[2], RU[3], RU[4], GL[1], GL[2], SE[6]}        -- brass
local WOOD = {RU[1], RU[2], RU[3], RU[4], RU[5], CO[6]}
local LINEN = {CO[4], CO[5], CO[6], SE[5], SE[6]}
-- Letters for pictures set pixel by pixel: 1-6 steel, q-u rust, A-F coat, g-l teal, w-z red, M-R moss, + and * brass, K ink
local KEY = {K = INK, ["+"] = GL[1], ["*"] = GL[2]}
for letters, ramp in pairs{["123456"] = SE, qrstu = RU, ABCDEF = CO, ghijkl = TE, wxyz = RE, MNOPQR = MO} do for i = 1, #letters do KEY[letters:sub(i, i)] = ramp[i] end end
local EMPTY = {}
for i = 1, 6 do EMPTY[tostring(i)] = ST[i] end

-- Draws a part and gives it an outline of its own, so that it stands off from what lies behind it.
local function part(im, draw)
  local p = Image(im.width, im.height, ColorMode.RGB)
  draw(p); L.outline(p, INK); im:drawImage(p, Point(0, 0))
end
-- Asks fn for the colour of every pixel, seen from something that lies at an angle: u = px along it from (x0, y0), v = px to its left.
local function along(im, x0, y0, deg, fn)
  local ca, sa = math.cos(math.rad(deg)), math.sin(math.rad(deg))
  for y = 0, im.height - 1 do for x = 0, im.width - 1 do
    local px, py = x + 0.5 - x0, y0 - y - 0.5
    local c = fn(px * ca + py * sa, py * ca - px * sa)
    if c then L.px(im, x, y, c) end
  end end
end
-- s runs from -1 to 1 across something round. t = {above this, shade, above this, shade, ..., shade for the rest}
local function tone(s, t) for i = 1, #t - 1, 2 do if s > t[i] then return t[i + 1] end end return t[#t] end
local function tube(s) return tone(s, {0.84, 4, 0.6, 5, 0.2, 6, 0, 5, -0.34, 4, -0.7, 3, -0.9, 2, 3}) end
-- Tape in slanting turns. d = px along the grip, s = -1..1 across it, turn = px from one turn to the next
local function tape(d, s, turn)
  local w, i = (d + s * turn * 0.44) % turn, tone(s, {0.45, 6, -0.1, 5, -0.6, 4, 3})
  if w < 1 then i = i - 2 elseif w > turn - 1.4 and i < 6 then i = i + 1 end
  return CO[math.max(2, i)]
end
-- A bent line from p0 to p2. Gives a function that tells how far along it (0..1) and how far to its left a point is, and the line's length.
local function bend(p0, p1, p2)
  local pts, len = {}, 0
  for i = 0, 60 do
    local t = i / 60; local k0, k1, k2 = (1 - t) ^ 2, 2 * t * (1 - t), t * t
    pts[i] = {k0 * p0[1] + k1 * p1[1] + k2 * p2[1], k0 * p0[2] + k1 * p1[2] + k2 * p2[2]}
    if i > 0 then len = len + math.sqrt((pts[i][1] - pts[i-1][1]) ^ 2 + (pts[i][2] - pts[i-1][2]) ^ 2) end
  end
  return function(u, v)
    local best, bt, bs = 1e9, 0, 0
    for i = 0, 59 do
      local p, q = pts[i], pts[i + 1]
      local dx, dy = q[1] - p[1], q[2] - p[2]; local l2 = dx * dx + dy * dy
      local t = ((u - p[1]) * dx + (v - p[2]) * dy) / l2
      if i > 0 then t = math.max(0, t) end; if i < 59 then t = math.min(1, t) end
      local d = (u - p[1] - dx * t) ^ 2 + (v - p[2] - dy * t) ^ 2
      if d < best then best = d; bt = (i + t) / 60; bs = (dx * (v - p[2]) - dy * (u - p[1])) / math.sqrt(l2) end
    end
    return bt, bs
  end, len
end

-- In the world: leaning on a toolbox, head down
local function gear_hammer(im)
  part(im, function(p)
    L.rect(p, 31, 20, 9, 2, SE[3]); L.rect(p, 31, 20, 9, 1, SE[4]); L.rect(p, 31, 22, 2, 2, SE[3]); L.rect(p, 38, 22, 2, 2, SE[2])
    L.rect(p, 24, 24, 21, 19, MO[3]); L.rect(p, 24, 24, 21, 5, MO[4]); L.rect(p, 24, 24, 21, 1, MO[5]); L.rect(p, 24, 29, 21, 1, MO[1]); L.rect(p, 24, 30, 21, 1, MO[4])
    L.rect(p, 44, 25, 1, 18, MO[2]); L.rect(p, 24, 40, 21, 3, MO[2])
    for _, x in ipairs{34, 41} do L.rect(p, x, 27, 2, 5, SE[4]); L.rect(p, x, 27, 2, 1, SE[5]); L.rect(p, x, 31, 2, 1, SE[2]) end
    for y = 24, 42 do for x = 24, 44 do if L.noise(x, y, 5, 12) * 0.65 + L.noise(x, y, 2.4, 13) * 0.35 > 0.66 then L.px(p, x, y, RU[y < 30 and 4 or 3]) end end end
  end)
  local X0, Y0 = 15.5, 28.5 -- middle of the head
  local function bit(fn) part(im, function(p) along(p, X0, Y0, 45, fn) end) end
  bit(function(u, v) -- pipe, tape, cap
    local r = u > 33.4 and 3 or u > 20.6 and u < 32.6 and 2.8 or 2.4
    if u < 6 or u > 36.4 or math.abs(v) >= r then return end
    if u > 20.6 and u < 32.6 then return CO[tone(v / r, {0.3, 6, -0.4, 5, 4}) - math.floor((u + v * 0.6) / 2.6) % 2] end
    return SE[tone(v / r, {0.5, 5, -0.1, 6, -0.55, 4, 3})]
  end)
  bit(function(u, v) if u > 15 and u < 18.6 and math.abs(v) < 3.4 then return SE[tone(v, {1.6, 6, -0.6, 5, -2, 4, 3})] end end)
  bit(function(u, v) if u > 9 and u < 12.8 and math.abs(v) < 4.2 then return BR[tone(v, {2, 5, -1.4, 4, 3})] end end)
  bit(function(u, v) if u > 6.4 and u < 9.6 and math.abs(v) < 6 then return math.abs(math.abs(v) - 4) < 1 and SE[5] or TE[tone(v, {2, 5, -2, 4, 3})] end end)
  bit(function(u, v) -- body
    if math.abs(u) > (math.abs(v) < 6 and 7.6 or 6.2) or math.abs(v) > 9 then return end
    if L.noise(u + 20, v + 20, 4, 21) * 0.65 + L.noise(u + 20, v + 20, 2, 22) * 0.35 > 0.68 then return RU[u > -1 and 4 or 3] end
    return TE[tone(u / 7.6, {0.5, 5, -0.2, 4, -0.7, 3, 2})]
  end)
  bit(function(u, v) if v < -11 and v > -13.6 and math.abs(u) < 5 then return SE[tone(u, {2, 4, -2, 3, 2})] end end) -- plug
  bit(function(u, v) if v > -12 and v < -8 and math.abs(u) < 8 then return u + v * 0.4 > -1.6 and u + v * 0.4 < 0.6 and RU[4] or SE[tone(u, {3, 5, -4, 4, 3})] end end)
  bit(function(u, v) if v > 8 and v < 12.8 and math.abs(u) < 8 then return SE[v > 10 and (u > -4 and 6 or 5) or u > 0 and 5 or 4] end end) -- the side that strikes, beaten bright
  L.stamp(im, { -- hand wheel
    "...zzzzz...",
    "..zzyyyyy..",
    ".zzgggggyy.",
    ".zggyygggyy",
    "zzgyy*+ggyy",
    "zygg**+ygyx",
    "zyggg++ygyx",
    ".yygggyygyx",
    ".yygggggyx.",
    "..yyyyyxx..",
    "...yxxxx..."}, KEY, 10, 23)
end

-- In the world: lying on a porter's folded coat, blue cloth with brass buttons
local function gear_shotgun(im)
  local DU = R.dusk
  part(im, function(p)
    L.poly(p, {{10,26},{46,26},{48.6,28},{48.6,31},{46.6,33},{9.4,33},{7.4,31},{7.4,28}}, function(x, y) return y == 31 and BR[3] or DU[y > 31 and 1 or y < 27 and 3 or math.sin((x + y * 1.5) * 0.24 + 1) > 0.7 and 3 or 2] end)
  end)
  part(im, function(p)
    L.poly(p, {{12,21},{43,20},{46.4,22},{47,24.6},{44,27.4},{12,27.4},{9.4,25},{9.6,22.6}}, function(x, y) return y == 25 and BR[3] or DU[y > 25 and 1 or y < 22 and 3 or math.sin((x + y * 1.5) * 0.3 + 3) > 0.75 and 3 or 2] end)
    for _, x in ipairs{31, 36, 41} do L.rect(p, x, 22, 2, 2, BR[4]); L.px(p, x, 22, BR[5]); L.px(p, x + 1, 23, BR[3]) end
  end)
  -- u = px from the end of the stock, v = px above the underside of the lower barrel; it all climbs one px in eight
  local function bit(fn) part(im, function(p) for y = 0, im.height - 1 do for x = 0, im.width - 1 do local c = fn(x - 1, 18 - (x - 1) // 8 - y); if c then L.px(p, x, y, c) end end end end) end
  bit(function(u, v) if v > 10 and v < 14 and u < 39 and u > 23 + v then return u == 38 and SE[6] or TE[v == 13 and 6 or 5] end end) -- tin sight
  for k = 0, 1 do -- barrels, the lower one first
    local a = k * 6
    bit(function(u, v) local w = v - a; if u > 17 and u < 43 and w >= 0 and w < 5 then return SE[({3, 4, 5, 6, k == 1 and 6 or 5})[w + 1] - (u == 37 and 2 or 0)] end end)
    bit(function(u, v) local w = v - a -- muzzle
      if u < 41 or u > 45 or w < 0 or w > 4 or (u == 41 or u == 45) and (w == 0 or w == 4) then return end
      if u > 41 and u < 45 and w > 0 and w < 4 then return INK end
      return SE[w > 2 and 6 or w > 0 and 5 or 4]
    end)
  end
  bit(function(u, v) if v < -1 and v > -6 and u > 17 - v and u < 39 + v * 1.5 then return WOOD[v > -4 and 5 or v == -4 and 4 or 3] end end) -- wood under the barrels
  bit(function(u, v) if u > 25 and u < 29 and v > -7 and v < 12 then local w = v > 5 and v - 6 or v > -1 and v or v + 5; return BR[tone(w, {3, 5, 1, 4, 3}) - (u == 27 and 1 or 0)] end end) -- brass wire
  local near, len = bend({15, 4.4}, {8.4, 5.4}, {2.8, -5.6})
  bit(function(u, v) -- stock with two turns of tape
    local t, s = near(u + 0.5, v + 0.5); local r = 3.9 - 0.8 * math.sin(math.min(1, t * 1.5) * math.pi)
    if t < 0 or t > 1 or u < 0 or math.abs(s) > r then return end
    local d, l = t * len, -s / r
    if d > len - 1.4 then return CO[6] end
    if d > 6.4 and d < 8.6 or d > 9.6 and d < 11.8 then return CO[tone(l, {0.2, 6, -0.4, 5, 4})] end
    return WOOD[tone(l, {0.3, 5, -0.35, 4, 3})]
  end)
  bit(function(u, v) local d = math.sqrt((u - 16.5) ^ 2 + (v + 2) ^ 2); if v < 0 and d < 4.4 and d > 3.4 then return SE[u < 17 and 6 or 5] end end) -- trigger guard
  bit(function(u, v) -- lock with a brass keyhole
    if u < 12 or u > 18 or v < -1 or v > 10 or v - 7 > (u - 12) * 1.5 then return end
    local d = (u - 15) ^ 2 + (v - 4) ^ 2
    if d < 4 then return d == 0 and INK or BR[v > 4 and 5 or 4] end
    return SE[tone(v, {9, 5, 5, 4, 0, 3, 2})]
  end)
  bit(function(u, v) if v > 7 and v < 14 then local x = 12 - math.max(0, v - 10); if u >= x and u < x + 2 then return SE[u == x and 6 or 5] end end end) -- cock
end

-- In the world: bottles in a wooden crate
local function gear_bombs(im)
  local function bottle(x, top, green, rag)
    local key = setmetatable(green and {r = MO[2], s = MO[3], t = MO[4], u = MO[5]} or {}, {__index = KEY})
    part(im, function(p) L.stamp(p, {"...uutss...", "....uts....", "....uts....", "....uts....", "...uttss...", "..utttssr..", ".ut6ttsssr.", ".t6ttsssrt.", ".t6ttsssrt.", ".t6ttssrrt.", ".t6ttssrrt.", ".t6ttssrrt."}, key, x, top + 4) end)
    part(im, function(p) L.stamp(p, rag, KEY, x, top) end)
  end
  bottle(2, 3, false, {"....66.....", "...6665....", "..66655....", ".665FF.....", ".65........", ".6F........", ".5........."})
  bottle(13, 1, true, {".....66.6..", "....66656..", "....66565..", "....F5665..", ".......65..", "........6..", "........F.."})
  bottle(24, 3, false, {"...6.......", "...66......", "...6665....", "..66655....", ".66FF......", ".6.........", ".F........."})
  part(im, function(p)
    for _, y in ipairs{18, 24} do
      bevel(p, 1, y, 36, 5, CO[4], CO[6], CO[3])
      for x = 1, 36 do if L.noise(x, y, 6, 31) > 0.6 then L.px(p, x, y + 2, CO[3]) end; if L.noise(x, y + 9, 5, 32) > 0.66 then L.px(p, x, y + 3, CO[5]) end end
    end
    L.rect(p, 1, 23, 36, 1, INK)
    for _, x in ipairs{1, 33} do L.rect(p, x, 17, 4, 12, CO[5]); L.rect(p, x, 17, 4, 1, CO[6]); L.rect(p, x + 3, 18, 1, 11, CO[3]); L.px(p, x + 1, 20, SE[5]); L.px(p, x + 1, 26, SE[5]) end
    L.rect(p, 15, 19, 8, 3, INK); L.rect(p, 16, 22, 6, 1, CO[5]) -- a hole for the hand
  end)
end

-- For the card: the hammer
local function big_hammer(im)
  local T, X0, Y0, C = math.deg(math.atan(1, 4)), 3, 56.2, 108 -- C = middle of the head, px from the end of the pipe
  local ca, sa = math.cos(math.rad(T)), math.sin(math.rad(T))
  local function bit(fn) part(im, function(p) along(p, X0, Y0, T, fn) end) end
  bit(function(u, v) -- pipe; rust creeps out from under the sleeve
    if u < 3 or u > C or math.abs(v) >= 4.7 then return end
    local s, n = v / 4.7, L.noise(u, v * 1.8, 4, 31) * 0.7 + L.noise(u, v, 2, 32) * 0.3
    local near = u < 60.5 and (u - 60.5) / 12 or u < 74 and (69 - u) / 7 or 0
    if u > 44 and u < 76 and n + near * 0.75 > 0.45 then return RU[tone(s, {0.55, 5, 0.05, 4, -0.65, 3, 2})] end
    return SE[u > 45.4 and u < 46.6 and math.max(2, tube(s) - 2) or tube(s)]
  end)
  bit(function(u, v) -- sleeve
    if u < 60 or u > 69.4 or math.abs(v) >= 6.4 then return end
    local k = math.floor(u - 60)
    return SE[(k == 2 or k == 6) and (v > 1.3 and 3 or 2) or tube(v / 6.4)]
  end)
  bit(function(u, v) if v < -4 and v > -10.4 and u > 37 - v * 0.2 and u < 41 - v * 0.2 then return CO[v < -9 and 3 or u + v * 0.2 < 38.4 and 6 or 5] end end) -- loose end of the tape
  bit(function(u, v) if u > 8 and u < 43 and math.abs(v) < 5.8 then return tape(u - 7.6, v / 5.8, 5.8) end end)
  bit(function(u, v) if u > 0 and u < 9 and math.abs(v) < (u < 1.4 and 5 or 6.4) then return SE[math.floor(u) == 6 and 2 or tube(v / 6.4)] end end) -- cap
  bit(function(u, v) -- brass nut
    if u < C - 31 or u > C - 24 or math.abs(v) >= 8 then return end
    local i = tone(v, {3.2, 5, 2.2, 3, -3, 4, -4, 2, 3})
    return BR[u > C - 25.4 and i > 2 and i - 1 or i]
  end)
  bit(function(u, v) for _, q in ipairs{-10.4, 10.4} do if u > C - 26 and u < C - 21 and math.abs(v - q) < 2.1 then return SE[tone(v - q, {0.8, 6, -0.7, 5, 3})] end end end) -- bolts
  bit(function(u, v) if u > C - 22.4 and u < C - 17 and math.abs(v) < 13.6 then return TE[math.min(5, tone(v / 13.6, {0.86, 6, 0.3, 5, -0.25, 4, -0.7, 3, 2}) + (u < C - 21.2 and 1 or 0))] end end)
  bit(function(u, v) -- body: a tube from flange to flange with a belly
    local p = u - C
    if p > -17.4 and p < 0 and math.abs(v) < 9 then return TE[tone(v / 9, {0.7, 5, 0.1, 4, -0.5, 3, 2})] end
    local s = p / (9 + 5.6 * math.exp(-(v / 8) ^ 4))
    if math.abs(v) >= 20 or math.abs(s) >= 1 then return end
    local i = tone(-s, {0.9, 3, 0.7, 4, 0.3, 5, -0.2, 4, -0.66, 3, 2}) - ((v > 16 or v < -17) and 1 or 0)
    if L.noise(p, v, 4, 41) * 0.6 + L.noise(p, v, 2, 42) * 0.4 > 0.66 then return RU[i > 3 and 4 or 3] end
    return TE[math.max(1, i)]
  end)
  bit(function(u, v) if u > C + 13 and u < C + 18.4 and math.abs(v) < 6.4 then return BR[tone(v, {2.6, 5, 1.8, 3, -2.6, 4, 2})] end end)
  for _, k in ipairs{-1, 1} do -- flanges: the upper one strikes and is beaten bright, the lower one rusts
    bit(function(u, v) for _, b in ipairs{-10.5, 0, 10.5} do if v * k > 14.6 and v * k < 19 and math.abs(u - C - b) < 2.7 then return SE[tone(b - u + C, {1.2, 6, -1, 4, 3})] end end end)
    bit(function(u, v)
      local p, q = u - C, v * k
      local s, i = -p / 15
      if q > 18.4 and q < 24.4 and math.abs(p) < 15 then
        i = tone(s, {0.92, 4, 0.7, 5, 0.25, 6, -0.1, 5, -0.5, 4, -0.85, 3, 2})
        if q > 23.2 then i = 2 elseif q > 22 then i = L.clamp(i + k, 2, 6) end
      elseif q >= 24.4 and q < 27.6 and math.abs(p) < 11.6 then
        if k > 0 and q > 26 and (math.abs(p + 4.6) < 1.2 or math.abs(p - 5.4) < 0.8) then return end -- dents
        i = tone(s, {0.5, 5, 0.1, 6, -0.3, 5, -0.6, 4, 3}) + (k < 0 and -1 or 0)
      else return end
      if k < 0 and L.noise(p, q * 1.4, 5, 45) * 0.65 + L.noise(p, q, 2.4, 46) * 0.35 > 0.6 then return RU[i > 4 and 4 or i > 2 and 3 or 2] end
      return SE[i]
    end)
  end
  -- hand wheel; it throws a shadow on the body
  local w = Image(im.width, im.height, ColorMode.RGB)
  local wx, wy = math.floor(X0 + C * ca), math.floor(Y0 - C * sa)
  for q = -11, 11 do for p = -11, 11 do
    local d, c = math.sqrt(p * p + q * q)
    if d < 10.8 and d > 7.9 then local l = (-p * 0.5 + q * 0.86) / d; c = RE[tone(l, {0.3, 4, -0.55, 3, 2})]
    elseif d <= 7.9 and (p == q or p == -q) then c = RE[4]
    elseif d <= 7.9 and (p == q + 1 or p + 1 == -q) then c = RE[2] end
    if d < 3.2 then c = BR[q > 0 and p < 2 and 5 or q < -1 and 3 or 4] end
    if c then L.px(w, wx + p, wy - q, c) end
  end end
  for y = 1, im.height - 1 do for x = 1, im.width - 1 do if not L.solid(w, x, y) and (L.solid(w, x - 1, y - 1) or L.solid(w, x, y - 1)) then L.px(im, x, y, TE[1]) end end end
  im:drawImage(w, Point(0, 0))
  part(im, function(p) -- brass tag on a chain: valve number 4
    for i = 0, 2 do L.rect(p, 73, 41 + i * 2, 1, 1, SE[5]); L.rect(p, 73, 42 + i * 2, 1, 1, SE[3]) end
    for j = -5, 5 do for i = -5, 5 do local d = math.sqrt(i * i + j * j); if d < 5.4 then L.px(p, 73 + i, 53 + j, BR[d > 4.3 and tone(-i - j, {1, 5, -4, 3, 2}) or i + j < -3 and 5 or 4]) end end end
    L.stamp(p, {"..q..", ".....", "q..q.", "q..q.", "qqqqq", "...q.", "...q."}, KEY, 71, 49)
  end)
end

-- For the card: the shotgun, and two of its shells
local function big_shotgun(im)
  local T, X0, Y0 = math.deg(math.atan(1, 6)), 4, 40
  local ca, sa = math.cos(math.rad(T)), math.sin(math.rad(T))
  local function bit(fn) part(im, function(p) along(p, X0, Y0, T, fn) end) end
  for _, k in ipairs{{82, 57.4, 0}, {107, 57.6, 26.6}} do part(im, function(p) along(p, k[1], k[2], k[3], function(u, v)
    if u < 0 or u > 18.4 or math.abs(v) >= (u < 1.6 and 4.6 or 4) then return end
    if u < 1.6 then return BR[tone(v, {1, 5, -2, 4, 3})] elseif u < 6 then return BR[tone(v, {2.6, 5, 1.2, 6, -1, 4, -2.6, 3, 2})] end
    if u > 17 then return RE[tone(v, {2, 4, 0.6, 2, -1, 3, -2.4, 1, 2})] end -- folded paper end
    return RE[math.floor(u) == 7 and (v > 0 and 3 or 2) or tone(v, {1.2, 4, -1.2, 3, 2})]
  end) end) end
  bit(function(u, v) if v > 10 and v < 17.4 then local x = 36.6 - math.max(0, v - 13) * 0.8; if u > x and u < x + 3 then return SE[3] end end end) -- cock of the far barrel
  bit(function(u, v) -- sight, cut from a tin
    local e = u - (v - 11) * 0.62
    if v > 10 and v < 18.6 and u < 116 and e > 107 then return u > 114.6 and SE[6] or TE[v > 16.8 and 6 or e < 108.6 and 5 or 4] end
  end)
  for k, a in ipairs{-6.2, 5.4} do -- barrels, the lower one first
    local function shade(s) return k == 1 and math.max(2, tube(s) - 1) or tube(s) end
    bit(function(u, v)
      local s = (v - a) / 5.7
      if u < 52 or u > 121 or math.abs(s) >= 1 then return end
      local near = u > 100 and (u - 112) / 14 or u < 72 and (62 - u) / 14 or -0.3 -- rust starts at the lock and at the thread
      if L.noise(u, v * 1.8, 5, 50 + k) * 0.7 + L.noise(u, v, 2, 52) * 0.3 + near > 0.62 then return RU[tone(s, {0.5, 5, 0, 4, -0.6, 3, 2})] end
      return SE[shade(s)]
    end)
    bit(function(u, v) -- threaded muzzle and its bore
      local x, y = u - 121.4, v - a
      if (x / 1.9) ^ 2 + (y / 4.6) ^ 2 < 1 then return INK elseif (x / 3.2) ^ 2 + (y / 6.4) ^ 2 < 1 then return SE[tone(y, {2, 6, -3, 5, 4})] end
      if u < 111 or u > 121 or math.abs(y) >= 6.4 then return end
      local w = math.floor(u - 111)
      return SE[math.max(1, shade(y / 6.4) - ((w == 2 or w == 5 or (x / 3.2) ^ 2 + (y / 6.4) ^ 2 < 1.5) and 2 or 0))]
    end)
  end
  bit(function(u, v) -- wood under the barrels
    if u < 64 or u > 95 then return end
    local bot = -13 - 5.2 * math.sqrt(math.min(1, (u - 64) / 3, (95 - u) / 6))
    if v > -10.6 or v < bot then return end
    local g = math.floor(u)
    local i = tone((v - bot) / (-10.6 - bot), {0.74, 5, 0.36, 4, 0.14, 3, 2}) - (L.noise(u * 0.35, v * 1.5, 2.4, 71) > 0.68 and 1 or 0)
    return WOOD[L.clamp(i + ((g == 70 or g == 89) and -2 or (g == 71 or g == 90) and 1 or 0), 1, 6)]
  end)
  bit(function(u, v) -- brass wire holds it on
    if u < 75 or u > 84.4 or v < -18.8 or v > 11.8 then return end
    local a = v > -0.4 and 5.4 or v > -11.8 and -6.2 or -15
    local w, i = (u - 75) % 3.2, tone((v - a) / (v > -11.8 and 6 or 3.8), {0.8, 4, 0.2, 5, -0.5, 4, 3})
    return w < 1 and RU[1] or BR[w > 2.2 and i - 1 or i]
  end)
  bit(function(u, v) -- hose clamp and its screw
    if u < 96 or u > 101.6 or v < -12.8 or v > 11.9 then return end
    local i = tone((v - (v > -0.4 and 5.4 or -6.2)) / 6.4, {0.8, 4, 0.5, 5, 0.1, 4, -0.4, 3, 2})
    return SE[(u < 97 or u > 100.6) and i - 1 or i]
  end)
  bit(function(u, v) if u > 94.4 and u < 102.6 and v > -2.8 and v < 2 then return SE[u < 96.4 and (v > 0 and 6 or 4) or math.floor(u) % 2 == 0 and 2 or v > 0.6 and 5 or 3] end end)
  local near, len = bend({42, -1}, {25, 0}, {7, -17}) -- stock
  local function thick(t) return t < 0.3 and L.lerp(10.6, 6.6, math.sin(t / 0.3 * math.pi / 2)) or 6.6 + 2.6 * math.sin((t - 0.3) / 0.7 * math.pi / 2) ^ 1.4 end
  bit(function(u, v)
    local t, s = near(u, v); s = -s / thick(t)
    if t < 0 or t > 1 or math.abs(s) >= 1 then return end
    if t * len > len - 1.6 then return CO[s > -0.3 and 6 or 5] end
    return WOOD[tone(s, {0.6, 5, 0.05, 4, -0.55, 3, 2}) - (s < 0.7 and math.sin(s * 9 + math.sin(t * 9) * 1.2) > 0.8 and 1 or 0)]
  end)
  bit(function(u, v) local t, s = near(u, v); s = -s / (thick(t) + 0.8); if t * len > 13 and t * len < 30 and math.abs(s) < 1 then return tape(t * len + 2, s, 5.6) end end)
  bit(function(u, v) local d = math.sqrt(((u - 49) / 10.4) ^ 2 + ((v + 12) / 10.6) ^ 2); if v < -10 and d < 1 and d > 0.8 then return SE[(v < -19 or u > 49) and 4 or 5] end end) -- trigger guard
  bit(function(u, v) if v < -10 and v > -18.4 then local x = 47 + (v + 13) ^ 2 * 0.16; if u > x and u < x + 2.4 then return SE[5] end end end)
  bit(function(u, v) -- an old door lock holds it all together
    if u < 36 or u > 60 or v < -12.8 or v > 12.6 or u - 36 + 12.6 - v < 2 then return end
    if L.noise(u, v, 5, 81) * 0.6 + L.noise(u, v, 2.4, 82) * 0.4 + math.max(0, u - 54) * 0.03 > 0.68 then return RU[v > 2 and 4 or 3] end
    return SE[tone(v, {11, 5, 5, 4, -7, 3, 2}) + (u < 37.4 and 1 or u > 58.6 and -1 or 0)]
  end)
  bit(function(u, v) -- its keyhole
    if ((u - 49) / 4.5) ^ 2 + ((v + 1) / 6.2) ^ 2 >= 1 then return end
    if (u - 49) ^ 2 + (v - 0.8) ^ 2 < 2.6 or math.abs(u - 49) < 0.9 and v < 0.8 and v > -4.6 then return INK end
    return BR[v + 50 - u > 2.6 and 5 or v < -4 and 3 or 4]
  end)
  for _, k in ipairs{{40, -9}, {56, 8.6}, {56, -9}} do L.stamp(im, {".66.", "6542", "6244", ".22."}, KEY, math.floor(X0 + k[1] * ca - k[2] * sa) - 1, math.floor(Y0 - k[1] * sa - k[2] * ca) - 1) end
  bit(function(u, v) -- cock of the near barrel
    local d = math.sqrt((u - 41.6) ^ 2 + (v - 8) ^ 2)
    if d < 3.6 then return SE[d < 1.1 and 2 or tone(v, {9, 6, 6.6, 5, 4})] end
    if v > 9 and v < 19 then local x = 39.6 - math.max(0, v - 13.4) * 0.85; if u > x and u < x + 3.2 then return SE[u < x + 1.4 and 6 or 5] end end
  end)
end

-- For the card: three bottles in a wire carrier, a fourth beside it
local function big_bombs(im)
  local function beer(h) return h < 1 and 7.6 or h < 24 and 8.6 or h < 35 and L.lerp(8.6, 3.6, ((h - 24) / 11) ^ 2 * (3 - (h - 24) / 5.5)) or h < 43.4 and 3.6 or h < 47 and 4.6 or 0 end -- half its width, h px above its foot
  local function wine(h) return h < 1 and 7.6 or h < 27 and 8.6 or h < 34 and L.lerp(8.6, 3.6, ((h - 27) / 7) ^ 1.5) or h < 45.4 and 3.6 or h < 49 and 4.6 or 0 end
  -- Colour of a bottle filled up to level. d = px across it, negative on the lit side
  local function glass(C, shape, level, h, d)
    local r = h > 0 and shape(h) or 0
    if math.abs(d) >= r then return end
    local s, k = -d / r, math.floor(d)
    if h > 40 and r > 4.2 then return C[tone(s, {0.6, 6, 0.1, 5, -0.4, 4, 3})] end -- lip
    if h > 5 and h < 25 and k == -6 then return h > 20 and h < 21.4 and C[4] or SE[6] end -- shine
    if h > 8 and h < 19 and k == -5 then return C[5] end
    if h > 26 and h < 30 and k == math.floor(h / 2) - 18 or h > 36 and h < 42 and k == -2 then return SE[6] end
    if h > level - 1 and h <= level then return C[s < -0.5 and 4 or 6] end
    if h > level then return C[tone(s, {0.75, 3, 0.2, 5, -0.4, 4, -0.7, 3, 4})] end
    return C[math.max(1, tone(s, {0.84, 2, 0.66, 3, 0.36, 4, -0.1, 3, -0.62, 2, -0.84, 4, 2}) - (h < 2 and 1 or 0))]
  end
  local function wire(p, x0, y0, x1, y1) -- two px thick
    local flat = math.abs(x1 - x0) > math.abs(y1 - y0)
    L.line(p, flat and x0 or x0 + 1, flat and y0 + 1 or y0, flat and x1 or x1 + 1, flat and y1 + 1 or y1, SE[3]); L.line(p, x0, y0, x1, y1, SE[5])
  end
  local function cloth(p, pts, fold) L.poly(p, pts, function(x, y) return LINEN[tone(fold(x, y), {0.1, 5, -0.4, 4, -0.8, 3, 2})] end) end
  part(im, function(p) -- back of the carrier, and its handle
    local pts = {{57,60}, {57,24}, {61,15}, {69,9}, {80,7}, {99,7}, {110,9}, {118,15}, {122,24}, {122,60}}
    for i = 1, #pts - 1 do wire(p, pts[i][1], pts[i][2], pts[i+1][1], pts[i+1][2]) end
    wire(p, 57, 33, 122, 33)
  end)
  for _, b in ipairs{{69.5, WOOD, beer, 31}, {90.5, MO, wine, 33}, {111.5, WOOD, beer, 30}} do
    part(im, function(p) along(p, b[1], 61, 90, function(u, v) return glass(b[2], b[3], b[4], u, -v) end) end)
  end
  part(im, function(p) -- front of the carrier
    wire(p, 57, 37, 123, 37); wire(p, 57, 58, 123, 58)
    for _, x in ipairs{57, 79, 100, 122} do wire(p, x, 34, x, 60); bevel(p, x - 1, 36, 4, 4, SE[4], SE[6], SE[3]) end
  end)
  L.stamp(im, { -- a torn label; somebody has painted a flame on it
    ".FFFFFFFFFF..",
    "FF*FFFFFFFFF.",
    "FFFFFyyFFFFFE",
    "FFFFyyFFFFFFE",
    "FFFFyyyFyFFFE",
    "FFFyyyyyyFFFE",
    "FFFyyyyyyFFFE",
    "FFFyy**yyFFFE",
    "FFEFy*yyFFFFE",
    "FFEFFFFFFFEEE",
    ".EEFFFFFEE...",
    "...EEEE......"}, KEY, 84, 43)
  part(im, function(p) -- rags
    cloth(p, {{66,16},{65.4,12},{68,9.6},{73,10},{74.6,13},{74,16},{70,15.5},{65.4,18},{63.4,23},{64.4,27},{63,31},{61.6,29},{60,33},{58,27},{59,20},{61.6,15}}, function(x, y) x = x + 6; return y > 16 and math.sin((x - y * 0.12) * 0.95 - 1.2) or math.sin((x + y * 0.3) * 0.8) end)
    cloth(p, {{68.4,11},{70,5},{73,1.5},{75,3},{77.4,2.6},{76.4,6},{74,8},{74,12}}, function(x, y) return math.sin((x + 6 + y * 0.45) * 0.8 + 0.6) end)
  end)
  part(im, function(p)
    cloth(p, {{86,13},{85.6,9.6},{88,7},{94,7},{96,9},{96,14},{98.6,18},{98.4,24},{101,28},{98,28},{96.4,31},{95,23},{94,16},{90,13.5}}, function(x, y) x = x + 6; return y > 14 and math.sin((x - y * 0.1) * 0.9 + 1.4) or math.sin((x - y * 0.2) * 0.75 + 0.6) end)
    cloth(p, {{88,9},{86,4},{88,1.4},{90,3},{93,1.5},{93.4,9}}, function(x, y) return math.sin((x + 6 - y * 0.3) * 0.85 + 0.2) end)
  end)
  part(im, function(p)
    cloth(p, {{107,15.6},{106.6,11},{110,8.6},{115,9},{117,12},{116.4,16},{112,15}}, function(x, y) return math.sin((x + 6 + y * 0.2) * 0.8 + 2) end)
    cloth(p, {{110,11},{111,5},{115,1.5},{117,3},{120,2},{118.6,6},{115,8},{115,12}}, function(x, y) return math.sin((x + 6 + y * 0.7) * 0.8 + 1) end)
  end)
  local T = math.deg(math.atan(1, 2))
  part(im, function(p) along(p, 9, 54.6, T, function(u, v) return glass(WOOD, beer, 31, u, -v) end) end)
  part(im, function(p) along(p, 9, 54.6, T, function(u, v) -- a wire holder round its belly
    for _, h in ipairs{9, 19} do if u > h and u < h + 2.2 and math.abs(v) < 9 then return SE[tone(v, {3, 6, -3, 5, 3})] end end
    if v > -1.2 and v < 1 and u > 9 and u < 21 then return SE[4] end
  end) end)
  part(im, function(p) cloth(p, {{48,38},{48,33},{51,29.6},{55,29.6},{58.6,32},{60,38},{59,44},{61,49},{57.6,48.6},{56,52},{54,47},{54.6,41},{52,38.6}}, function(x, y) return math.sin((x + 6 - y * 0.16) * 0.85 + 0.6) end) end)
end

local function kit()
  local s = sheet("kit", 512, 384)
  -- Scrap ------------------------------------------------------------------------------------------------------------
  s.add("bit0", 11, 11, function(im) -- gear
    for y = 0, 10 do for x = 0, 10 do
      local dx, dy = x - 5, y - 5; local d, t = math.sqrt(dx * dx + dy * dy), math.atan(dy, dx)
      if d < 3.4 or (d < 4.7 and math.cos(t * 6) > 0.2) then if d > 1.3 then L.px(im, x, y, SE[L.clamp(4 + (dy < -1 and 1 or 0) - (dy > 1 and 1 or 0) + (dx + dy < -4 and 1 or 0), 2, 6)]) end end
    end end
  end)
  s.add("bit1", 11, 11, function(im) -- bolt
    L.line(im, 4, 4, 8, 8, SE[5]); L.line(im, 5, 4, 9, 8, SE[4]); L.line(im, 4, 5, 8, 9, SE[3])
    L.rect(im, 1, 2, 4, 3, SE[5]); L.rect(im, 2, 1, 3, 5, SE[5]); L.rect(im, 2, 1, 2, 1, SE[6]); L.px(im, 1, 2, SE[6]); L.px(im, 4, 5, SE[3]); L.px(im, 3, 3, SE[2])
    L.px(im, 6, 7, SE[2]); L.px(im, 8, 7, SE[6])
  end)
  s.add("bit2", 11, 11, function(im) -- shard of plate
    L.poly(im, {{2,3},{6,1},{9.5,3},{8,7},{5,9.5},{1.5,7}}, function(x, y) return TE[(x + y < 7) and 5 or (x + y > 13) and 3 or 4] end)
    L.px(im, 5, 4, TE[2]); L.px(im, 6, 5, RU[4]); L.px(im, 6, 6, RU[3]); L.px(im, 7, 5, RU[4])
  end)
  s.add("bundle", 22, 17, function(im) -- scrap wrapped in a cloth
    L.line(im, 6, 5, 3, 1, SE[4]); L.line(im, 7, 5, 4, 1, SE[5]); L.rect(im, 12, 1, 3, 5, TE[4]); L.rect(im, 12, 1, 3, 1, TE[5])
    L.line(im, 16, 6, 19, 3, RU[4]); L.line(im, 17, 6, 20, 3, RU[5])
    L.limb(im, 7, 10, 14, 10, 5.4, 5.6, CO, 0.06, function(t, v, i) if (math.floor(t * 9) + math.floor(v * 3)) % 5 == 0 then return CO[math.max(1, i - 1)] end end)
    L.rect(im, 1, 10, 20, 2, RE[3]); L.rect(im, 1, 10, 20, 1, RE[4]); L.rect(im, 10, 9, 2, 6, RE[3]); L.px(im, 10, 9, RE[4]); L.rect(im, 9, 9, 4, 3, RE[4]); L.px(im, 10, 10, RE[2])
    for x = 0, 21 do for y = 15, 16 do im:drawPixel(x, y, 0) end end
  end)
  s.add("strongbox", 34, 25, function(im) -- a locker worth finding
    bevel(im, 2, 8, 30, 15, TE[3], TE[4], TE[2]); L.rect(im, 2, 2, 30, 6, TE[4]); L.rect(im, 3, 1, 28, 1, TE[5]); L.rect(im, 2, 2, 30, 1, TE[5]); L.rect(im, 2, 7, 30, 1, TE[2])
    rust(im, 2, 2, 30, 21, 41, 0.66)
    for _, x in ipairs{4, 27} do bevel(im, x, 1, 3, 22, SE[3], SE[5], SE[2]); for _, y in ipairs{4, 11, 19} do L.px(im, x + 1, y, SE[5]) end end
    bevel(im, 13, 6, 8, 8, GL[1], GL[2], RU[3]); L.rect(im, 16, 9, 2, 3, INK); L.px(im, 14, 7, SE[6])
    L.rect(im, 4, 23, 4, 1, SE[2]); L.rect(im, 26, 23, 4, 1, SE[2])
  end)
  -- Breakable crates -------------------------------------------------------------------------------------------------
  s.add("cache0", 34, 32, function(im)
    L.rect(im, 1, 1, 32, 30, CO[3])
    for i = 0, 4 do local y = 3 + i * 5.4
      for x = 3, 30 do local g = L.noise(x, i * 9, 9, 51 + i) * 0.6 + L.noise(x, i * 9, 3, 57) * 0.4
        for j = 0, 4 do L.px(im, x, y + j, CO[(j == 0) and 5 or (g > 0.62 and j % 2 == 1) and 3 or 4]) end end
      L.rect(im, 3, math.floor(y + 4.9), 28, 1, CO[1]) end
    for _, x in ipairs{1, 28} do bevel(im, x, 1, 5, 30, CO[4], CO[6], CO[2]); L.rect(im, x, 1, 1, 30, CO[5]); L.rect(im, x + 4, 1, 1, 30, CO[2]) end
    for _, y in ipairs{1, 27} do bevel(im, 1, y, 32, 4, CO[5], CO[6], CO[2]) end
    for _, p in ipairs{{3,2},{30,2},{3,28},{30,28}} do L.px(im, p[1], p[2], SE[5]); L.px(im, p[1], p[2] + 1, SE[1]) end
    -- stencilled gear, the mark of something worth breaking
    for y = 9, 22 do for x = 10, 23 do local dx, dy = x - 16.5, y - 15.5; local d, t = math.sqrt(dx * dx + dy * dy), math.atan(dy, dx)
      if (d < 4.8 or (d < 6.4 and math.cos(t * 6) > 0)) and d > 2 then L.px(im, x, y, L.noise(x, y, 3, 66) > 0.3 and TE[5] or TE[4]) end end end
  end)
  s.add("cache1", 30, 33, function(im) -- dented tin
    for y = 1, 31 do for x = 2, 27 do local n = (x - 14.5) / 13; L.px(im, x, y, TE[L.clamp(L.round(3.6 - n * 1.2 - (n * n) * 1.3 + (n < -0.45 and n > -0.7 and 1.2 or 0)), 1, 5)]) end end
    rust(im, 2, 1, 26, 31, 71, 0.6)
    for _, y in ipairs{1, 10, 21, 30} do L.rect(im, 1, y, 28, 2, SE[3]); L.rect(im, 1, y, 28, 1, SE[4]); L.rect(im, 5, y, 4, 1, SE[6]); L.rect(im, 22, y, 7, 2, SE[2]) end
    for y = 12, 20 do for x = 9, 20 do local dx, dy = x - 14.5, y - 16; local d, t = math.sqrt(dx * dx + dy * dy), math.atan(dy, dx)
      if (d < 3 or (d < 4.4 and math.cos(t * 6) > 0.1)) and d > 1.2 and L.noise(x, y, 3, 77) > 0.18 then L.px(im, x, y, CO[6]) end end end
  end)
  -- Cracks over a breakable wall, three stages; each stage has three shapes ----------------------------------------------
  for v = 0, 2 do for stage = 0, 2 do
    s.add("crack" .. stage .. ("abc"):sub(v + 1, v + 1), 32, 32, function(im)
      L.seed(90 + v * 7)
      local function crack(x, y, dir, len, wide)
        for _ = 1, len do
          dir = dir + (L.rnd() - 0.5) * 1.1
          x, y = x + math.cos(dir), y + math.sin(dir)
          L.px(im, x + 1, y + 1, a(ST[6], 170)); L.rect(im, math.floor(x), math.floor(y), wide, wide, INK)
        end
        return x, y, dir
      end
      local cx, cy = 10 + L.rnd() * 12, 10 + L.rnd() * 12
      for i = 1, 4 + stage * 2 do
        local d = i * 2.4 + v
        local x, y, e = crack(cx, cy, d, 9 + stage * 4, i <= stage and 2 or 1)
        if i <= 2 + stage * 2 then crack(x, y, e + 0.9, 5 + stage * 2, 1); crack(x, y, e - 0.8, 4 + stage * 2, 1) end
      end
      -- a loose chip or two with light caught on the edge
      for i = 0, 1 + stage * 2 do local x, y = L.irnd(3, 25), L.irnd(3, 25); L.poly(im, {{x,y},{x+4,y+1},{x+5,y+4},{x+1,y+5}}, function(u, w) return w == y and ST[6] or ST[2] end) end
    end, false)
  end end
  -- Steam: the jet stands on its nozzle and points up -------------------------------------------------------------------
  for f = 0, 3 do s.add("steam" .. f, 40, 96, function(im)
    for y = 0, 95 do for x = 0, 39 do
      local up = 95 - y
      local half = 3.5 + up * 0.13 + 3 * L.noise(up * 0.5 - f * 12, 3, 9, 7, nil)
      local d = math.abs(x - 19.5 + math.sin((up + f * 24) / 11) * up * 0.02) / half
      local n = L.noise(x * 1.2, y + f * 24, 9, 21, nil, nil) * 0.6 + L.noise(x, y + f * 24, 4, 22) * 0.4
      local v = (1 - d) * 1.15 + (n - 0.5) * 0.9 - math.max(0, up - 62) / 40
      if d < 1.15 and v > 0.18 then
        local c = v > 0.85 and SE[6] or v > 0.55 and SE[5] or v > 0.34 and SE[4] or SE[3]
        L.px(im, x, y, a(c, v > 0.55 and 235 or v > 0.34 and 190 or 120))
      end
    end end
  end, false) end
  for f = 0, 1 do s.add("steam-warn" .. f, 40, 96, function(im) -- a thick puff over the vent, lit bright orange from below
    for y = 56, 95 do for x = 0, 39 do
      local up, off = 95 - y, math.abs(x - 19.5)
      local glow = 1 - math.sqrt((off / 19) ^ 2 + (up / (24 + f * 4)) ^ 2)
      if glow > 0.06 then L.px(im, x, y, a(AL[3], glow > 0.5 and 165 or glow > 0.28 and 105 or 52)) end
      local half = 6 + up * 0.24 + 3 * L.noise(up * 0.6 - f * 11, 3, 7, 31)
      local d = math.abs(x - 19.5 + math.sin((up + f * 9) / 6) * up * 0.05) / half
      local n = L.noise(x * 1.2, y + f * 13, 8, 33) * 0.6 + L.noise(x, y + f * 13, 4, 34) * 0.4
      local v = (1 - d) * 1.2 + (n - 0.5) - math.max(0, up - 20) / 18
      if d < 1.1 and v > 0.22 then
        local heat = 4 + n * 7 + f * 2 - up -- how far this pixel is below the edge of the lit part
        L.px(im, x, y, heat > 0 and (v > 0.62 and GL[2] or AL[3]) or heat > -3 and v < 0.75 and GL[2] or a(v > 0.7 and SE[6] or v > 0.42 and SE[5] or SE[4], v > 0.42 and 240 or 190))
      end
    end end
    L.rect(im, 13, 93, 14, 2, AL[3]); L.rect(im, 15, 92, 10, 1, GL[2])
  end, false) end
  -- Electric arc --------------------------------------------------------------------------------------------------------
  local function bolt(im, x0, spread, y0, y1, c, w) local x = x0
    for y = y1, y0, -1 do local pull = (19.5 - x) * 0.05 + (L.rnd() - 0.5) * spread; x = L.clamp(x + pull, 5, 34); L.rect(im, math.floor(x), y, w, 1, c) end return x end
  for f = 0, 3 do s.add("arc" .. f, 40, 96, function(im)
    L.seed(300 + f)
    for k = 1, 2 do bolt(im, 19.5 + (k - 1.5) * 6, 7, 0, 95, a(TE[4], 170), 2) end
    local keep = f * 31 + 9; L.seed(keep); bolt(im, 19, 5, 0, 95, TE[5], 4); L.seed(keep); bolt(im, 20, 5, 0, 95, TE[6], 2)
    for i = 1, 10 do local y = L.irnd(4, 90); L.line(im, 19 + L.irnd(-6, 6), y, 19 + L.irnd(-15, 15), y - L.irnd(2, 9), i % 2 == 0 and TE[5] or SE[6]) end
  end, false) end
  for f = 0, 1 do s.add("arc-warn" .. f, 40, 96, function(im)
    L.seed(400 + f)
    for i = 1, 5 do local x = 19.5 + (L.rnd() - 0.5) * 12; L.line(im, 19, 94, L.round(x), 95 - L.irnd(5, 16), i % 2 == 0 and TE[6] or TE[5]) end
    L.rect(im, 15, 93, 10, 2, AL[f == 0 and 3 or 2]); L.rect(im, 17, 92, 6, 1, f == 0 and GL[2] or AL[3])
  end, false) end
  s.add("nozzle", 26, 14, function(im) -- pipe stub with a valve; the wall is at the bottom
    for x = 6, 19 do local n = (x - 12.5) / 7; local i = L.clamp(L.round(4 - n * 1.6), 2, 5); L.rect(im, x, 3, 1, 10, SE[i]) end
    bevel(im, 4, 1, 18, 3, SE[4], SE[5], SE[2]); bevel(im, 3, 9, 20, 4, RU[3], RU[5], RU[2]); for _, x in ipairs{5, 12, 19} do L.px(im, x, 11, SE[5]) end
    L.rect(im, 9, 1, 8, 1, INK)
  end)
  s.add("coil", 26, 16, function(im) -- broken junction with bare ends
    bevel(im, 3, 9, 20, 6, ST[4], ST[6], ST[2]); for _, x in ipairs{5, 20} do L.px(im, x, 12, SE[5]) end
    for i = 0, 2 do bevel(im, 8 + i, 7 - i * 3, 10 - i * 2, 2, CO[5], CO[6], CO[3]) end
    L.rect(im, 12, 0, 2, 3, TE[5]); L.line(im, 7, 9, 4, 4, RE[3]); L.line(im, 18, 9, 22, 5, RE[3])
  end)
  -- Rebar spikes: three pieces that sit side by side ----------------------------------------------------------------------
  for v = 0, 2 do s.add("spikes" .. v, 32, 32, function(im)
    L.seed(500 + v * 3)
    for x = 0, 31 do local h = 3 + math.floor(L.noise(x + v * 32, 0, 6, 81) * 5); for j = 0, h do L.px(im, x, 31 - j, ST[j == h and 5 or j == h - 1 and 4 or 3 - math.min(1, math.floor(j / 3))]) end end
    for i = 0, 4 do
      local x, tip, lean = 3 + i * 6 + L.irnd(-1, 1), L.irnd(5, 12), (L.rnd() - 0.5) * 7
      for y = 28, tip, -1 do local t = (28 - y) / (28 - tip); local u = x + lean * t * t
        local w = t > 0.86 and 1 or 3
        if w == 3 then L.px(im, u, y, RU[(y + i) % 3 == 0 and 5 or 4]); L.px(im, u + 1, y, RU[3]); L.px(im, u + 2, y, (y + i) % 3 == 1 and RU[3] or RU[2]) else L.px(im, u + 1, y, SE[5]) end end
      L.px(im, x + lean + 1, tip - 1, SE[6])
    end
  end) end
  -- Lifts: steel decks 2, 3 and 4 tiles wide, walking surface at the top ---------------------------------------------------
  for n = 2, 4 do s.add("lift" .. n, n * 32, 26, function(im)
    local W = n * 32
    bevel(im, 1, 0, W - 2, 4, SE[4], SE[5], SE[3])
    for x = 3, W - 5, 4 do L.px(im, x, 1, SE[6]); L.px(im, x + 1, 2, SE[3]) end
    bevel(im, 1, 4, W - 2, 6, GL[1], GL[2], RU[3])
    for x = -6, W, 10 do for j = 0, 4 do for i = 0, 4 do local u = x + i + j; if u > 0 and u < W - 1 then L.px(im, u, 9 - j, ST[2]) end end end end
    L.rect(im, 1, 10, W - 2, 2, SE[2])
    rust(im, 1, 4, W - 2, 8, 120 + n, 0.68)
    -- truss and the wheel block that runs on the rail
    for k = 0, n * 2 - 1 do local x = 4 + k * 16; if x < W - 14 then L.line(im, x, 12, x + 8, 18, SE[3]); L.line(im, x + 8, 18, x + 15, 12, SE[2]) end end
    L.rect(im, 6, 18, W - 12, 2, SE[2]); L.rect(im, 6, 18, W - 12, 1, SE[3])
    bevel(im, W / 2 - 10, 12, 20, 11, ST[4], ST[6], ST[2]); for _, x in ipairs{W / 2 - 6, W / 2 + 3} do L.rect(im, x, 15, 4, 4, SE[2]); L.rect(im, x, 15, 3, 3, SE[4]); L.px(im, x + 1, 16, SE[6]) end
  end) end
  s.add("rail", 8, 32, function(im) L.rect(im, 2, 0, 4, 32, ST[3]); L.rect(im, 2, 0, 1, 32, ST[5]); L.rect(im, 5, 0, 1, 32, ST[2]); for y = 3, 31, 8 do L.rect(im, 1, y, 6, 2, ST[4]); L.px(im, 3, y, ST[6]) end end, false)
  -- Workbench next to every camp fire ----------------------------------------------------------------------------------
  s.add("workbench", 74, 58, function(im)
    -- board with tools, on two posts
    for _, x in ipairs{12, 58} do L.rect(im, x, 26, 4, 13, CO[3]); L.rect(im, x, 26, 1, 13, CO[5]) end
    bevel(im, 8, 3, 58, 24, CO[3], CO[5], CO[2]); for x = 12, 62, 6 do for y = 7, 23, 6 do L.px(im, x, y, CO[1]) end end
    L.rect(im, 8, 3, 58, 1, CO[5])
    L.line(im, 14, 8, 14, 20, CO[5]); L.line(im, 15, 8, 15, 20, CO[4]); bevel(im, 11, 6, 8, 4, SE[4], SE[6], SE[2])            -- hammer
    L.line(im, 24, 10, 24, 22, SE[4]); L.line(im, 25, 10, 25, 22, SE[3]); L.rect(im, 22, 6, 2, 4, SE[5]); L.rect(im, 26, 6, 2, 4, SE[4]); L.rect(im, 23, 9, 4, 2, SE[5]) -- spanner
    L.poly(im, {{33,7},{47,11},{47,15},{33,13}}, function(x, y) return SE[y < 11 and 5 or 4] end); for x = 33, 46, 2 do L.px(im, x, 13 + math.floor((x - 33) / 5), INK) end; bevel(im, 29, 6, 5, 8, RU[4], RU[5], RU[2]) -- saw
    for i = 0, 3 do L.line(im, 52 + i * 3, 8, 52 + i * 3, 15 + i % 2 * 3, SE[5 - i % 2]); L.rect(im, 51 + i * 3, 7, 2, 3, ({RE[3], TE[4], GL[1], MO[4]})[i + 1]) end
    -- top, vice, legs, drawer
    L.rect(im, 5, 45, 5, 12, CO[3]); L.rect(im, 5, 45, 1, 12, CO[5]); L.rect(im, 64, 45, 5, 12, CO[3]); L.rect(im, 64, 45, 1, 12, CO[5]); L.rect(im, 9, 51, 56, 2, CO[2])
    bevel(im, 2, 38, 70, 6, CO[4], CO[6], CO[2]); for x = 2, 71 do if L.noise(x, 0, 5, 131) > 0.6 then L.px(im, x, 40 + x % 3, CO[3]) end end
    bevel(im, 26, 44, 22, 7, CO[3], CO[4], CO[1]); L.rect(im, 34, 47, 6, 1, SE[5])
    bevel(im, 52, 31, 5, 7, SE[3], SE[5], SE[2]); bevel(im, 60, 31, 5, 7, SE[3], SE[5], SE[2]); L.rect(im, 49, 34, 20, 2, SE[4]); L.rect(im, 49, 32, 1, 6, SE[5]) -- vice
    bevel(im, 12, 32, 10, 6, TE[3], TE[5], TE[2]); L.rect(im, 14, 31, 6, 1, TE[4]) -- tin
    L.line(im, 26, 37, 38, 36, SE[5]); L.line(im, 26, 38, 38, 37, SE[3]); L.rect(im, 38, 35, 4, 3, RE[3]) -- blade being worked on
  end)
  -- The new weapons as they are found, and the sparkle over them ------------------------------------------------------
  s.add("gear-hammer", 46, 44, gear_hammer, false)
  s.add("gear-shotgun", 50, 34, gear_shotgun, false)
  s.add("gear-bombs", 38, 30, gear_bombs, false)
  for i, rows in ipairs{
    {".*.", "*6*", ".*."},
    {"...*...", "...6...", "..*6*..", "*66666*", "..*6*..", "...6...", "...*..."},
    {"......*......", "......*......", "......6......", "......6......", "....*.6.*....", ".....666.....", "**666666666**", ".....666.....", "....*.6.*....", "......6......", "......6......", "......*......", "......*......"},
    {"*.....*", ".*...*.", "..6.6..", "...6...", "..6.6..", ".*...*.", "*.....*"},
  } do s.add("glint" .. i - 1, 13, 13, function(im) L.stamp(im, rows, KEY, (13 - #rows) // 2, (13 - #rows) // 2) end, false) end
  s.save()
end

local function ui()
  local s = sheet("ui", 256, 320)
  local function slant(im, fill, hi, lo) for y = 1, 8 do local off = math.floor((9 - y) / 2); for x = 1, 8 do L.px(im, x + off, y, y == 1 and hi or y == 8 and lo or (x == 1 and hi) or fill) end end end
  s.add("hp-on", 15, 10, function(im) slant(im, RE[3], RE[4], RE[2]); for _, p in ipairs{{6,2},{7,2},{5,3}} do L.px(im, p[1], p[2], app.pixelColor.rgba(240, 150, 130, 255)) end end)
  s.add("hp-off", 15, 10, function(im) slant(im, ST[2], ST[3], ST[1]) end)
  s.add("hp-more", 15, 10, function(im) slant(im, TE[3], TE[5], TE[2]) end) -- the last few, from upgrades
  local function shell(im, c1, c2, c3, t1, t2) L.rect(im, 1, 4, 3, 5, c2); L.rect(im, 1, 4, 1, 5, c1); L.rect(im, 3, 4, 1, 5, c3); L.rect(im, 1, 8, 3, 1, c3); L.rect(im, 1, 2, 3, 2, t2); L.px(im, 2, 1, t1); L.px(im, 1, 2, t1) end
  s.add("ammo-on", 5, 10, function(im) shell(im, GL[2], GL[1], RU[4], SE[6], SE[5]) end)
  s.add("ammo-off", 5, 10, function(im) shell(im, ST[3], ST[2], ST[1], ST[3], ST[3]) end)
  s.add("scrap", 14, 14, function(im)
    for y = 0, 13 do for x = 0, 13 do local dx, dy = x - 6.5, y - 6.5; local d, t = math.sqrt(dx * dx + dy * dy), math.atan(dy, dx)
      if (d < 4.4 or (d < 6 and math.cos(t * 8) > 0.1)) and d > 1.7 then L.px(im, x, y, SE[L.clamp(L.round(4.2 - dy * 0.32 - dx * 0.12), 2, 6)]) end end end
  end)
  s.add("key", 15, 15, function(im) L.rect(im, 2, 1, 11, 13, SE[2]); L.rect(im, 1, 2, 13, 11, SE[2]); L.rect(im, 2, 1, 11, 10, SE[3]); L.rect(im, 1, 2, 13, 8, SE[3]); L.rect(im, 2, 1, 11, 1, SE[4]); L.px(im, 1, 2, SE[4]) end)
  s.add("pip-on", 7, 7, function(im) L.rect(im, 1, 1, 5, 5, TE[5]); L.rect(im, 1, 1, 5, 1, TE[6]); L.rect(im, 1, 5, 5, 1, TE[4]) end)
  s.add("pip-off", 7, 7, function(im) L.rect(im, 1, 1, 5, 5, ST[3]); L.rect(im, 1, 1, 5, 1, ST[1]); L.rect(im, 1, 5, 5, 1, ST[4]) end)
  s.add("hp-pale", 15, 10, function(im) slant(im, CO[5], CO[6], CO[3]) end) -- lost, but can still be won back
  local function tin(im, a, b, c, d) L.rect(im, 1, 2, 9, 7, b); L.rect(im, 1, 2, 9, 1, a); L.rect(im, 1, 8, 9, 1, c); L.rect(im, 4, 1, 3, 1, c); L.rect(im, 5, 3, 1, 5, d); L.rect(im, 3, 5, 5, 1, d) end
  s.add("kit-on", 11, 10, function(im) tin(im, TE[5], TE[4], TE[3], SE[6]) end)
  s.add("kit-off", 11, 10, function(im) tin(im, ST[3], ST[2], ST[1], ST[4]) end)
  -- What can be built at the workbench
  local function icon(id, fn) s.add("up-" .. id, 24, 24, fn) end
  local function star(im, x, y, r) for d = 1, r do for _, k in ipairs{{1,0},{-1,0},{0,1},{0,-1}} do L.px(im, x + k[1] * d, y + k[2] * d, d < r and GL[2] or GL[1]) end end; for _, k in ipairs{{1,1},{-1,1},{1,-1},{-1,-1}} do L.px(im, x + k[1], y + k[2], GL[1]) end; L.px(im, x, y, SE[6]) end
  local function band(...) local t = {...}; return function(v) for i = 1, #t - 1, 2 do if v < t[i] then return t[i + 1] end end return t[#t] end end
  icon("sender", function(im) -- a shot bounces off the blade
    local c = band(4, SE[6], 6, SE[5], 8, SE[4], SE[3])
    L.poly(im, {{3,4},{6,1},{9,4},{9,16},{3,16}}, function(x) return c(x) end)
    L.rect(im, 1, 16, 11, 2, GL[1]); L.rect(im, 1, 16, 11, 1, GL[2]); L.rect(im, 1, 18, 1, 1, SE[3]); L.rect(im, 11, 18, 1, 1, SE[3])
    L.rect(im, 5, 18, 3, 5, CO[4]); L.rect(im, 5, 18, 1, 5, CO[5]); L.rect(im, 5, 20, 3, 1, CO[2])
    for i = 0, 2 do L.rect(im, 19 - i * 3, 3 + i * 2, 2, 1, ST[7]) end
    for i = 0, 5 do L.rect(im, 12 + i, 10 + i, 3, 2, i < 1 and TE[4] or TE[5]) end
    L.poly(im, {{21.5,11},{22,20},{13,19.5}}, function(x, y) return x + y > 38 and TE[6] or TE[5] end)
    star(im, 10, 8, 3)
  end)
  icon("charge", function(im) -- a shell clamped to the back of the blade, going off
    local c = band(15, SE[6], 18, SE[4], 20, SE[5], SE[3])
    L.poly(im, {{1,14},{17,14},{22.5,18},{17,22},{1,22}}, function(_, y) return c(y) end)
    L.rect(im, 4, 7, 10, 6, RE[3]); L.rect(im, 4, 7, 10, 2, RE[4]); L.rect(im, 4, 11, 10, 2, RE[2]); L.rect(im, 1, 7, 3, 6, GL[1]); L.rect(im, 1, 7, 3, 2, GL[2])
    for _, x in ipairs{5, 10} do L.rect(im, x, 6, 2, 9, SE[3]); L.rect(im, x, 6, 2, 1, SE[5]); L.px(im, x, 14, SE[6]) end
    L.poly(im, {{14,8},{16,6},{15,2},{18,4.5},{21,2},{20.5,6},{22.5,8.5},{20,9.5},{21,13},{17.5,11.5},{14,12}}, function(x, y) return (x - 16) ^ 2 + (y - 8) ^ 2 < 7 and SE[6] or GL[2] end)
  end)
  icon("plunge", function(im) -- blade first
    L.rect(im, 10, 1, 4, 5, CO[4]); L.rect(im, 10, 1, 1, 5, CO[5]); L.rect(im, 10, 3, 4, 1, CO[2]); L.rect(im, 6, 6, 12, 2, GL[1]); L.rect(im, 6, 6, 12, 1, GL[2])
    local c = band(10, SE[6], 12, SE[5], 14, SE[4], SE[3])
    L.poly(im, {{9,8},{15,8},{15,15},{12,20},{9,15}}, function(x) return c(x) end)
    for _, x in ipairs{3, 20} do for _, y in ipairs{2, 8, 14} do for i = -2, 2 do L.rect(im, x + i, y + 2 - math.abs(i), 1, 2, y == 2 and TE[3] or y == 8 and TE[4] or TE[5]) end end end
    L.rect(im, 2, 21, 7, 2, ST[5]); L.rect(im, 15, 21, 7, 2, ST[5]); L.rect(im, 2, 21, 7, 1, ST[7]); L.rect(im, 15, 21, 7, 1, ST[7])
    for _, k in ipairs{{12,21},{12,22},{10,20},{14,20},{8,18},{16,18},{6,16},{18,16}} do L.px(im, k[1], k[2], GL[2]) end
  end)
  icon("slip", function(im) -- the hem of the coat, edged with razor wire
    local hem = function(x) return 14 + 3 * math.sin(x * 0.55 + 0.6) + x * 0.12 end
    for x = 6, 22 do for y = 1, L.round(hem(x)) do local f = math.sin(x * 0.9 - y * 0.12); if y > (8 - x) * 1.6 then L.px(im, x, y, f > 0.45 and CO[5] or f > -0.4 and CO[4] or CO[3]) end end end
    for x = 6, 22 do local y = L.round(hem(x)); L.px(im, x, y, SE[4]); L.px(im, x, y + 1, SE[6]) end
    for _, x in ipairs{8, 13, 18, 22} do local y = L.round(hem(x)); for d = 1, 3 do L.px(im, x - 1, y + d + 1, SE[5]); L.px(im, x, y + d, d == 3 and SE[6] or SE[5]) end; L.px(im, x + 1, y - 1, SE[6]) end
    for i, y in ipairs{5, 10, 15, 20} do L.rect(im, 1, y, 3 + i % 2 * 2, 1, TE[5]) end
  end)
  icon("kick", function(im) -- boot with a tyre tread
    L.poly(im, {{8,2},{16,2},{16,10},{20,12},{22.5,15},{22.5,18},{6,18},{7,10}}, function(x, y) return y < 4 and CO[6] or x < 9 and CO[5] or (x > 14 and y > 12 and y < 14) and CO[6] or x > 14 and y < 11 and CO[3] or CO[4] end)
    for y = 6, 12, 2 do L.rect(im, 12, y, 4, 1, SE[5]) end
    L.poly(im, {{18,14},{22.5,15},{22.5,18},{18,18}}, function(x, y) return y < 16 and SE[5] or SE[4] end)
    L.rect(im, 5, 18, 18, 3, ST[4]); L.rect(im, 5, 18, 18, 1, ST[6]); for x = 5, 21, 3 do L.rect(im, x, 21, 2, 2, ST[5]) end
    for k = 0, 1 do for i = 0, 2 do L.px(im, 1 + i, 9 - i + k * 5, TE[5]); L.px(im, 1 + i, 10 - i + k * 5, TE[5]); L.px(im, 5 - i, 9 - i + k * 5, TE[5]); L.px(im, 5 - i, 10 - i + k * 5, TE[5]) end end
  end)
  icon("drum", function(im) -- a film tin full of shells
    for i, x in ipairs{8, 11, 14} do L.rect(im, x, i == 2 and 1 or 2, 2, 5, GL[1]); L.px(im, x, i == 2 and 1 or 2, GL[2]); L.px(im, x, (i == 2 and 1 or 2) + 1, GL[2]) end
    L.rect(im, 6, 5, 12, 3, SE[3]); L.rect(im, 6, 5, 12, 1, SE[5])
    for y = 4, 22 do for x = 2, 21 do local dx, dy = x - 11.5, y - 14; local d = math.sqrt(dx * dx + dy * dy)
      if d < 9.2 then local lit = -dx - dy; L.px(im, x, y, d > 7.8 and (lit > 4 and SE[6] or lit > -5 and SE[4] or SE[3]) or d > 7 and SE[2] or lit > 5 and SE[5] or lit > -4 and SE[4] or SE[3]) end end end
    for i = 0, 5 do local a = i / 6 * 6.283 + 0.52; local cx, cy = 11.5 + math.cos(a) * 4.7, 14 + math.sin(a) * 4.7; for y = -1, 1 do for x = -1, 1 do L.px(im, L.round(cx) + x, L.round(cy) + y, SE[1]) end end; L.px(im, L.round(cx), L.round(cy), i % 2 == 0 and GL[1] or SE[2]) end
    L.rect(im, 10, 13, 3, 3, SE[6]); L.px(im, 12, 15, SE[3])
  end)
  icon("breach", function(im) -- one heavy round, straight through plate
    local c = function(y, r) return y < 9 and r[1] or y < 12 and r[2] or y < 14 and r[3] or r[4] end
    L.rect(im, 17, 1, 4, 6, SE[4]); L.rect(im, 17, 1, 1, 6, SE[5]); L.rect(im, 17, 17, 4, 6, SE[4]); L.rect(im, 17, 17, 1, 6, SE[5])
    for _, k in ipairs{{17,7,2},{20,7,3},{18,7,1},{17,15,2},{19,16,1},{20,14,3}} do L.rect(im, k[1], k[2], 1, k[3], SE[3]) end
    for y = 7, 15 do L.rect(im, 3, y, 7, 1, c(y, {GL[2], GL[1], RU[5], RU[4]})) end; L.rect(im, 1, 6, 2, 11, GL[1]); L.rect(im, 1, 6, 2, 2, GL[2]); L.rect(im, 9, 7, 1, 9, RU[3])
    L.poly(im, {{10,7},{16,8},{20,11.5},{16,15},{10,16}}, function(_, y) return c(y, {SE[6], SE[5], SE[4], SE[3]}) end)
    for _, k in ipairs{{22,5},{23,9},{22,18},{23,14},{21,8},{21,15}} do L.px(im, k[1], k[2], k[2] % 2 == 0 and SE[6] or SE[5]) end
  end)
  icon("wind", function(im) -- half lost, coming back
    for y = 2, 20 do for x = 1, 22 do local u, v = (x - 11.5) / 8.6, (12 - y) / 8.2 ; local h = (u * u + v * v - 1) ^ 3 - u * u * v ^ 3
      if h < 0 then local lit = -u * 0.8 + v; local back = x + math.sin(y * 0.9) * 1.6 > 12.5
        L.px(im, x, y, back and (lit > 0.5 and CO[6] or lit > -0.5 and CO[5] or CO[4]) or (lit > 0.9 and RE[4] or lit > 0 and RE[3] or RE[2])) end end end
    L.rect(im, 5, 6, 2, 2, SE[6]); L.px(im, 7, 5, SE[6])
    for a = 0.45, 1.6, 0.05 do local x, y = 11 + math.cos(a) * 10.4, 11.5 + math.sin(a) * 10; L.rect(im, x, y, 2, 2, a > 1.1 and TE[4] or TE[5]) end
    L.poly(im, {{17.5,16},{21,11.5},{23.8,16}}, function() return TE[6] end)
  end)
  icon("coat", function(im) -- road signs for armour
    L.poly(im, {{8,2},{16,2},{20,4},{22.5,14},{18.5,15},{18,10},{18.5,22},{5.5,22},{6,10},{5.5,15},{1.5,14},{4,4}}, function(x, y) return (x < 6 or (x < 9 and y < 5)) and CO[5] or x > 17 and CO[3] or CO[4] end)
    L.poly(im, {{9,2},{15,2},{12,8}}, function() return CO[2] end); L.rect(im, 11, 8, 1, 14, CO[2]); L.rect(im, 6, 15, 12, 1, CO[2])
    for y = -4, 4 do for x = -4, 4 do local d = x * x + y * y; if d < 14 then L.px(im, 15 + x, 11 + y, d > 7 and RE[4] or SE[6]) end end end; L.rect(im, 13, 11, 5, 1, SE[2])
    for y = -4, 4 do for x = -4, 4 do local d = math.abs(x) + math.abs(y); if d < 5 then L.px(im, 8 + x, 12 + y, d == 4 and SE[2] or GL[2]) end end end; L.rect(im, 8, 10, 1, 3, SE[2]); L.px(im, 8, 14, SE[2])
    L.rect(im, 12, 17, 6, 4, TE[4]); L.rect(im, 12, 17, 6, 1, TE[5]); L.rect(im, 13, 19, 3, 1, TE[6])
  end)
  icon("kit", function(im) -- a tin with a cross on it
    L.rect(im, 8, 2, 8, 2, CO[4]); L.rect(im, 8, 2, 8, 1, CO[5]); L.rect(im, 8, 4, 2, 2, CO[3]); L.rect(im, 14, 4, 2, 2, CO[3])
    L.rect(im, 2, 6, 20, 15, TE[4]); L.rect(im, 2, 6, 20, 2, TE[5]); L.rect(im, 2, 6, 1, 15, TE[5]); L.rect(im, 2, 18, 20, 3, TE[3]); L.rect(im, 21, 8, 1, 13, TE[3]); L.rect(im, 2, 10, 20, 1, TE[2])
    L.rect(im, 4, 7, 2, 4, SE[5]); L.rect(im, 18, 7, 2, 4, SE[5]); L.px(im, 4, 7, SE[6]); L.px(im, 18, 7, SE[6])
    L.rect(im, 10, 10, 4, 10, SE[6]); L.rect(im, 7, 13, 10, 4, SE[6]); L.rect(im, 10, 19, 4, 1, SE[4]); L.rect(im, 7, 16, 3, 1, SE[4]); L.rect(im, 14, 16, 3, 1, SE[4])
    for _, k in ipairs{{4,16},{5,16},{4,17},{18,19},{19,19}} do L.px(im, k[1], k[2], RU[4]) end
  end)
  s.add("arrow", 8, 11, function(im) L.poly(im, {{1,1},{7,5.5},{1,10}}, function(x, y) return y < 5 and GL[2] or GL[1] end) end)
  s.add("flame", 11, 14, function(im) L.poly(im, {{5,1},{8,5},{9.5,9},{8,12.5},{3,12.5},{1.5,9},{3,6.5},{4,7}}, function(x, y) return y > 8 and x > 3 and x < 8 and GL[2] or GL[1] end) end)
  -- Stretchable plates: corners keep their size, the middle stretches (nine-slice, 12px corners)
  local function plate(im, body, edge, hi, lo, bolts)
    local W, H = im.width, im.height
    L.rect(im, 0, 0, W, H, INK); L.rect(im, 1, 1, W - 2, H - 2, edge); L.rect(im, 1, 1, W - 2, 1, hi); L.rect(im, 1, 1, 1, H - 2, hi); L.rect(im, 1, H - 2, W - 2, 1, lo); L.rect(im, W - 2, 1, 1, H - 2, lo)
    L.rect(im, 4, 4, W - 8, H - 8, INK); L.rect(im, 5, 5, W - 10, H - 10, body)
    if bolts then for _, p in ipairs{{4,4},{W-9,4},{4,H-9},{W-9,H-9}} do L.rect(im, p[1], p[2], 5, 5, edge); L.rect(im, p[1] + 1, p[2] + 1, 3, 3, SE[2]); L.px(im, p[1] + 1, p[2] + 1, SE[5]); L.px(im, p[1] + 2, p[2] + 2, SE[4]) end end
  end
  s.add("panel", 40, 40, function(im) plate(im, ST[1], ST[4], ST[6], ST[2], true) end, false)
  s.add("slot", 32, 32, function(im) L.rect(im, 0, 0, 32, 32, INK); L.rect(im, 1, 1, 30, 30, ST[3]); L.rect(im, 2, 2, 28, 28, ST[2]); L.rect(im, 1, 30, 30, 1, ST[4]) end, false)
  s.add("slot-on", 32, 32, function(im) L.rect(im, 0, 0, 32, 32, GL[2]); L.rect(im, 1, 1, 30, 30, GL[1]); L.rect(im, 2, 2, 28, 28, ST[3]); for _, p in ipairs{{0,0},{31,0},{0,31},{31,31}} do im:drawPixel(p[1], p[2], 0) end end, false)
  s.add("bar", 24, 14, function(im) L.rect(im, 0, 0, 24, 14, INK); L.rect(im, 1, 1, 22, 12, ST[4]); L.rect(im, 1, 1, 22, 1, ST[6]); L.rect(im, 1, 12, 22, 1, ST[3]); L.rect(im, 4, 4, 16, 6, INK); for _, x in ipairs{1, 21} do L.rect(im, x + 1, 6, 1, 2, SE[5]) end end, false)
  s.add("rule", 32, 5, function(im) for x = 0, 31 do L.px(im, x, 2, SE[4]) end; L.rect(im, 0, 1, 3, 3, SE[5]) end, false)
  -- The weapons in the corner of the screen, and a full and an empty bottle ---------------------------------------------
  local function small(id, w, rows, key) s.add(id, w, #rows + 2, function(im) L.stamp(im, rows, key or KEY, 1, 1) end) end
  small("w-blade", 30, {
    "............................",
    "........63..................",
    "........535555555555555.....",
    "........5333333333333445....",
    "5utuutut533tt3tt33333334455.",
    "4trttrtr4244444444444444456.",
    "3srssrsr4244444444445555666.",
    "........326666666666666666..",
    "........3266.6666..666666...",
    "........32..................",
    "............................"})
  small("w-hammer", 30, {
    "....................66666665",
    "....................55544443",
    "...................5.kzzzyi.",
    "..................55kzgggyyi",
    "5FFEFFEFFE6636666+5kzg*+gyih",
    "4EEDEEDEED5525555+4kyg++gxih",
    "3DDCDDCDDC3323333t3jyygggxhh",
    "..................33jyyxxhhg",
    "...................3.iiihhg.",
    "....................65554443",
    "....................55.44.33"})
  small("w-pistol", 30, {
    "........kkkkkkk.............",
    "...55...jjjjjjj.........5...",
    "...666666666666666666666653.",
    "...555555555555555555555542.",
    "...525252444444444444444432.",
    "...4242424444444433333333...",
    "...333333333333332..........",
    "...FEED.5.4...4.............",
    "..FEED..5..5..4.............",
    "..FEED...55554..............",
    ".33332......................"})
  small("w-shotgun", 30, {
    "........................kk..",
    "........665.666666uu66663666",
    ".........554555555tt5555255K",
    "......uuu443333333ss33332444",
    "....uuFEt433KKKKKKttKKKKKKK.",
    "..uutFEEs4+4666666uu66663666",
    ".uutsEDDs3+3555555tt5555255K",
    "utttsss.s333333333ss33332444",
    "Ftss.....33..uuuuuuut.......",
    ".Fs......4.4.tssssss........",
    "..........44................"})
  small("bomb-on", 9, {
    "...66..",
    "..6655.",
    ".665F..",
    ".6.QP..",
    ".F.QP..",
    "..QPPO.",
    ".P6PPOO",
    ".P6QPON",
    ".P6QPON",
    ".PQQPON",
    ".OPPOON"})
  small("bomb-off", 9, {
    ".......",
    ".......",
    "...43..",
    "...32..",
    "...32..",
    "..3221.",
    ".332221",
    ".332211",
    ".332211",
    ".332211",
    ".222111"}, EMPTY)
  -- "You found this": the same weapons on the card -----------------------------------------------------------------------
  s.add("big-hammer", 132, 64, big_hammer, false)
  s.add("big-shotgun", 132, 64, big_shotgun, false)
  s.add("big-bombs", 132, 64, big_bombs, false)
  s.save()
end
if not ONLY or ONLY == "kit" then kit() end
if not ONLY or ONLY == "ui" then ui() end
