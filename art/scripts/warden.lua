-- Draws the warden: a guard of nothing. He once took a door off a metro carriage and never put it down again.
-- pieces: warden
-- NOTE: running this again overwrites hand edits made in that file.
local ROOT, ONLY = app.params.root, app.params.only
local F = dofile(ROOT .. "/art/scripts/figures.lua")(ROOT, ONLY)
local L, R, INK, HOT, CORE, DIM = F.L, F.R, F.INK, F.HOT, F.CORE, F.DIM
local X, Y, rad, pol, limb, ik, rbox, dot, with, mix, build = F.X, F.Y, F.rad, F.pol, F.limb, F.ik, F.rbox, F.dot, F.with, F.mix, F.build
local S = R.steel
local CLOTH = { R.dusk[1], R.dusk[2], R.dusk[3], S[3], R.stone[6] } -- an old uniform coat, faded to slate

-- PICTURES -----------------------------------------------------------------------------------------
-- Door and helmet are painted once and then put on the canvas, so every rivet stays where it is from frame to frame.
local KEY = { K = INK, G = R.glow[1], x = R.stone[1], y = R.stone[2], z = R.stone[3] }
for i = 1, 6 do
  KEY[tostring(i)] = S[i]
  KEY[("abcde"):sub(i, i)] = R.rust[i]; KEY[("rstu"):sub(i, i)] = R.red[i]; KEY[("ghijkl"):sub(i, i)] = R.teal[i]
  KEY[("mnopqM"):sub(i, i)] = R.moss[i]; KEY[("ABCDEF"):sub(i, i)] = R.coat[i]
end
local function paint(rows) -- spaces only keep the rows readable
  local w = #rows[1]:gsub(" ", "")
  local pic = Image(w, #rows, ColorMode.RGB)
  for v, row in ipairs(rows) do
    row = row:gsub(" ", "")
    if #row ~= w then error("row " .. v .. " is " .. #row .. " wide, not " .. w .. ": " .. row) end
    for u = 1, w do local c = KEY[row:sub(u, u)]; if c then pic:drawPixel(u - 1, v - 1, c) end end
  end
  return pic
end
-- Puts a picture on the canvas with its point (ax, ay) at (x, y), turned by three shears: no pixel is lost or doubled.
local function place(img, pic, ax, ay, x, y, ang)
  ang = ang or 0
  local q = math.floor((ang + 45) / 90)
  local a = rad(ang - q * 90)
  local s, t = math.sin(a), math.tan(a / 2)
  for v = 0, pic.height - 1 do for u = 0, pic.width - 1 do
    local c = pic:getPixel(u, v)
    if app.pixelColor.rgbaA(c) > 0 then
      local i, j = u + 0.5 - ax, ay - v - 0.5
      for _ = 1, q % 4 do i, j = -j, i end
      i = i - math.floor(t * j + 0.75); j = j + L.round(s * i); i = i - math.floor(t * j + 0.25)
      L.px(img, X(L.round(x)) + i, Y(L.round(y)) - j, c)
    end
  end end
end

-- The door from outside, a little turned towards us: its edge on the left, its front on the right.
local OUT = paint{
  ".... ..............",
  ".... ....qqMq......",
  ".... ..oqMqqpqqo...",
  ".... .opqpqqpopqpo.",
  "23x3 6noponpopono66",
  "23x3 54no44on4no446",
  "23x3 54444444444446",
  "23x3 5444KKKKKK4446",
  "23x3 544KiiihhhK446",
  "23x3 544KijjihlK446",
  "23x3 544KijihlhK446",
  "23x3 544KiihhlhK446",
  "23x3 544KihhlhhK446",
  "23x3 544KhhlKhhK446",
  "DEED 544KllKKlhK446",
  "CDDC 544KhhlKhlK446",
  "BCCB 544KhlhhhhK446",
  "23x3 544KlhhihKK446",
  "23x3 544KhhijKKK446",
  "23x3 5d4KhijhKKK446",
  "23x3 5dc4KKKKKK4446",
  "23x3 5dc46666664446",
  "23x3 5cb44444444446",
  "12x2 43333333333335",
  "ssxs uuuuuuuuuuuuuu",
  "rsxs tttttttttttttt",
  "rsxs tt44tttttttttt",
  "rsxs tt4dttttttcttt",
  "rrxr ssccssssssscss",
  "12x2 42222222222224",
  "23x3 54444444444446",
  "23x3 54444666644446",
  "23x3 54466uuuu66446",
  "23x3 546uuuuuuuu646",
  "23x3 546uuuuuutt646",
  "23x3 56uuuuuutttt66",
  "23x3 56uuuutttttt66",
  "23x3 56t66666666t66",
  "23x3 56t66666666t66",
  "23x3 56t55555555t66",
  "23x3 56tttttttttt66",
  "23x3 56ttttttttss66",
  "23x3 525ttttttss5K6",
  "23x3 525tttsssss5K6",
  "23x3 54255ssss55KK6",
  "23x3 5d4225555KKK46",
  "DEED 5dc44KKKKK3446",
  "CDDC 5cc44435553446",
  "BCCB 5ccb4444444446",
  "12x2 4cbb3333333335",
  "23x3 6dccd666666666",
  "23x3 4cbcc333333334",
  "23x3 4cdcc533333534",
  "23x3 3bccb233333234",
  "12x2 3cbcdc3333334c",
  "12x2 3bbccb33333cc4",
  "12x2 2abbcc22222bb3",
  "11x1 1aabb111111111",
}
local DAX, DAY = 9, 31 -- the middle of the door in that picture

local function newPic(w, h) return Image(w, h, ColorMode.RGB) end
-- Rust eats in from a point, brighter along its upper rim, and runs down from there.
local function rust(pic, cx, cy, rx, ry, salt)
  L.seed(salt)
  for u = math.floor(cx - rx * 1.6), math.ceil(cx + rx * 1.6) do
    local run = 0
    for v = math.floor(cy - ry * 1.6), pic.height - 1 do
      local n = L.noise(u, v, 2.4, salt) * 0.55 + L.noise(u, v, 5, salt + 1) * 0.45
      local d = ((u - cx) / rx) ^ 2 + ((v - cy) / ry) ^ 2 + (n - 0.5) * 2.4
      if d < 1 then
        if L.solid(pic, u, v) then L.px(pic, u, v, R.rust[run < 1 and 4 or n > 0.56 and 2 or 3]) end
        run = run + 1
      elseif run > 0 then
        if L.noise(u, 7, 1, salt) > 0.62 and run > 2 then for i = 0, L.irnd(1, 4) do if L.solid(pic, u, v + i) then L.px(pic, u, v + i, R.rust[i < 2 and 3 or 2]) end end end
        run = 0
      end
    end
  end
end
-- The door from inside: a teal panel, and a seat cushion strapped on for the arm that carries it. Edge on the right.
local IN = newPic(24, 58)
do
  local function p(k, v, c) L.px(IN, k, v + 4, c) end
  for v = 0, 53 do for k = 0, 23 do
    local c
    if k > 19 then c = v >= 20 and v < 25 and R.red[({2, 1, 2, 1})[k - 19]] or ({S[2], R.stone[1], S[3], S[2]})[k - 19]
    elseif v == 0 then c = S[5] elseif v > 51 then c = S[1]
    elseif k < 2 or k > 17 or v == 1 or v > 47 then c = S[(k == 0 or k == 18) and 4 or v > 49 and 2 or 3]
    else
      c = R.teal[v < 19 and 3 or 2]
      if k == 2 or v == 2 then c = R.teal[1] elseif k == 3 then c = R.teal[4] end
      if v == 18 or v == 47 then c = R.teal[1] elseif v == 19 then c = R.teal[4] end
    end
    p(k, v, c)
  end end
  for v = 3, 16 do for k = 5, 14 do -- window
    local rim = v == 3 or v == 16 or k == 5 or k == 14
    if not (rim and (v == 3 or v == 16) and (k == 5 or k == 14)) then p(k, v, rim and INK or (k + v) % 9 < 2 and R.teal[4] or R.teal[2]) end
  end end
  for i, q in ipairs{{8,5},{8,6},{9,7},{9,8},{12,8},{13,7},{9,10},{8,11},{7,12},{6,13},{12,11},{13,12}} do p(q[1], q[2], R.teal[i % 3 == 0 and 5 or 6]) end
  for _, q in ipairs{{10,9},{11,9},{10,10},{11,10},{10,11},{6,15},{7,15},{6,14}} do p(q[1], q[2], INK) end
  for v = 22, 44 do for k = 4, 15 do -- cushion
    local corner = (v < 24 or v > 42) and (k < 5 or k > 14)
    if not corner then p(k, v, R.dusk[(v > 42 or k == 15) and 1 or (v < 24 or k < 6) and 3 or 2]) end
  end end
  for _, v in ipairs{26, 37} do for k = 2, 17 do -- straps with buckles
    p(k, v, R.coat[6]); p(k, v + 1, R.coat[5]); p(k, v + 2, R.coat[4]); p(k, v + 3, R.coat[1])
    if k == 12 then p(k, v, S[5]); p(k, v + 1, S[4]); p(k, v + 2, S[3]) end
  end end
  for k = 6, 13 do p(k, 32, S[k < 12 and 5 or 4]); p(k, 33, S[3]); p(k, 34, INK) end -- handle
  rust(IN, 1, 55, 3, 3.4, 8); rust(IN, 17, 28, 1.3, 2.6, 9)
end
local IAX, IAY = 12, 31

-- The door face on, for the moment it swings past.
local WIDE = newPic(28, 58)
do
  local function p(k, v, c) L.px(WIDE, k, v + 4, c) end
  for v = 0, 53 do for k = 0, 27 do
    local c = S[v > 46 and 3 or 4]
    if v >= 20 and v < 25 then c = R.red[k < 2 and 2 or ({4, 3, 3, 3, 2})[v - 19]]
    elseif k < 2 then c = S[k + 2]
    elseif v == 0 or k == 27 or v == 46 then c = S[6] elseif v == 53 then c = S[1] elseif v == 25 or v == 52 then c = S[2]
    elseif k == 2 then c = S[5] elseif v == 19 or v == 45 then c = S[3] end
    p(k, v, c)
  end end
  for v = 3, 16 do for k = 7, 22 do
    local rim = v == 3 or v == 16 or k == 7 or k == 22
    if not (rim and (v == 3 or v == 16) and (k == 7 or k == 22)) then p(k, v, rim and INK or (k + v) % 13 < 3 and R.teal[3] or R.teal[2]) end
  end end
  for k = 8, 21 do p(k, 17, S[6]) end
  for i, q in ipairs{{20,4},{19,5},{18,6},{18,7},{17,8},{14,10},{13,10},{12,11},{11,12},{10,12},{19,11},{20,11},{16,12},{16,13},{15,14},{13,8},{12,8},{11,7},{10,6}} do p(q[1], q[2], R.teal[i % 4 == 0 and 5 or 6]) end
  for _, q in ipairs{{16,10},{17,10},{15,10},{16,11},{15,11},{17,9},{16,9},{20,15},{21,15},{21,14},{19,15},{21,13},{20,14}} do p(q[1], q[2], INK) end
  for _, q in ipairs{{4,2},{25,2},{4,28},{25,28},{4,49},{14,49},{25,49}} do p(q[1], q[2], S[6]); p(q[1], q[2] + 1, S[2]) end -- rivets
  for _, q in ipairs{{6,21,3},{7,22,2},{19,23,4},{21,22,2}} do for i = 0, q[3] - 1 do p(q[1] + i, q[2], i == 0 and R.rust[3] or S[4]) end end -- chips
  rust(WIDE, 4, 21, 1.8, 2.4, 21); rust(WIDE, 3, 51, 2.6, 5.5, 22); rust(WIDE, 26, 55, 2.6, 3, 23)
  for v = 30, 44 do for k = 8, 25 do -- hole, then the sign over it
    local d = ((k - 16.8) / 7.4) ^ 2 + ((v - 37) / 7.4) ^ 2
    if d < 1 then p(k, v, INK) elseif d < 1.25 and v > 38 then p(k, v, S[6]) end
  end end
  for v = 27, 42 do for k = 5, 23 do
    local dx, dy = k + 0.5 - 14.5, v + 0.5 - 34.5
    local d = math.sqrt(dx * dx + dy * dy)
    if d < 8 then
      local c = d > 6.9 and S[dy > 4 and 5 or 6] or R.red[dx * 0.5 + dy < -2.5 and 4 or dx * 0.4 + dy > 4.5 and 2 or 3]
      if math.abs(dy) < 1.6 and math.abs(dx) < 5.1 then c = S[dy > 1 and 5 or 6] end
      p(k, v, c)
    end
  end end
  L.stamp(WIDE, { ".....qq...qqq.....", "...oqMqq.qqMqqo...", ".opqqpqqpqpqqpqpo.", "opopqpopqoppoqpono", ".no.on..no.n..on.." }, KEY, 5, 1)
end
local WAX, WAY = 14, 31

-- The door flat on the ground, face down: its near edge, and a sliver of the inside on top.
local FLAT = newPic(62, 16)
do
  local function p(u, v, c) L.px(FLAT, u, v + 5, c) end
  for u = 0, 53 do
    local red, win = u >= 29 and u < 34, u > 36 and u < 51
    p(u, 0, S[4]); p(u, 1, win and INK or R.teal[2]); p(u, 2, win and R.teal[u % 6 < 2 and 5 or 3] or R.teal[3]); p(u, 3, S[6])
    p(u, 4, red and R.red[4] or S[5]); p(u, 5, red and R.red[3] or S[4]); p(u, 6, R.stone[1]); p(u, 7, red and R.red[2] or S[3]); p(u, 8, red and R.red[1] or S[2]); p(u, 9, S[1])
  end
  for _, u in ipairs{9, 25} do for i = 0, 3 do for v = -1, 4 do p(u + i, v, R.coat[v < 0 and 6 or v < 3 and 5 or 3]) end end end
  for u = 0, 14 do for v = 4, 9 do if v ~= 6 and L.noise(u, v, 3, 18) > 0.36 + u * 0.03 + (v - 4) * 0.02 then p(u, v, R.rust[v < 6 and 4 or L.noise(u, v, 2, 19) > 0.55 and 2 or 3]) end end end
  L.stamp(FLAT, { "..qq....", "qqMq.qq.", ".pq.qMq.", "..pqpq..", "oqpp....", "qMqp....", "pqpo....", "opo.....", ".o......" }, KEY, 54, 0)
end

-- Bucket helmet, upside down, with half a broom for a crest.
local BUCKET = {
  "...4556666655..",
  "...2334455543..",
  "..22334455543..",
  "..12223333332..",
  "..23344556543..",
  "..2334KKKKKKK..",
  "..2334KKKKKKK..",
  "..23344556543..",
  "..2dc445565432.",
  ".1cbc333333321.",
  ".2dcb455665543.",
  ".2cc4455665543.",
  "345566666666654",
  "122333333333321",
}
local BROOM = {
  ".uut.uuttuut...",
  ".uttsuttsuttuu.",
  "..uttsttsttstt.",
  "..sttrttrttrts.",
  "...srssrssrss..",
  "...CEEEDDDDDC..",
}
local function stack(a, b) local o = {}; for _, r in ipairs(a) do o[#o+1] = r end; for _, r in ipairs(b) do o[#o+1] = r end; return paint(o) end
local HEAD = stack(BROOM, BUCKET)
local HAX, HAY = 7, 13
-- The same, empty: one looks into it from below.
local EMPTY = stack(BROOM, { BUCKET[1], BUCKET[2], BUCKET[3], BUCKET[4], BUCKET[5], BUCKET[6], BUCKET[7], BUCKET[8], BUCKET[9], BUCKET[10], BUCKET[11], BUCKET[12],
  "345556666666654", "4KKKKKKKKKKKKK3", "3KKKyyyyyyyKKK2", ".2KKyzzzzyyKK2.", "...333444333..." })
local HEADF = paint{
  "...............",
  "....uutuu......",
  "....utsuut.....",
  ".....tsttt.....",
  ".....srsrs.....",
  "....CEEDDDC....",
  "...5566666554..",
  "...3445555443..",
  "..34455555443..",
  "..22333333332..",
  "..34455665443..",
  "..KKKKKKKKKKK..",
  "..KKKKKKKKKKK..",
  "..34455665443..",
  "..dc445565443..",
  ".2cb333333332..",
  ".3dc4556654443.",
  ".3c44556654443.",
  "456666666666554",
  "123333333333221",
}
local KEYS = paint{ ".GG.", "G..G", ".GG.", ".5..", ".55.", ".5..", ".55." } -- a guard has keys
-- Something has taken root on top of the door: upright, and bent by the wind to either side.
local SPROUT = {
  [0] = paint{ ".qq...qq.", "qMMq.qMMq", ".pqq.qqp.", "...qpq...", "....p....", "....o...." },
  [-1] = paint{ "qq.......", "qMq..qq..", ".pqqqMMq.", "...pqqq..", "....p....", "....o...." },
  [1] = paint{ ".......qq", "..qq..qMq", ".qMMqqqp.", "..qqqp...", "....p....", "....o...." },
}
local STAR = paint{ "....6....", "....6....", "....6....", "...666...", "666666666", "...666...", "....6....", "....6....", "....6...." }
local SPARK = paint{ "6...6", ".666.", ".666.", ".666.", "6...6" }

-- PARTS --------------------------------------------------------------------------------------------
local function wraps(n) return function(t, s, i) if (t * n + s * 0.14) % 1 < 0.27 then return R.coat[math.max(1, i - 2)] end end end
local function leg(img, hx, hy, f, bias)
  local a = f[3] or 0
  local lift = math.max(f[2], 5.5 * math.sin(rad(math.max(0, -a))) - 0.2) -- toes stay above the ground
  local kx, ky, fx, fy = ik(hx, hy, f[1], lift + 4, 14.5, 14, 1)
  limb(img, hx, hy, kx, ky, 3.8, 3, R.dusk, bias)
  limb(img, kx, ky, fx, fy, 3, 2.3, R.coat, bias + 0.05, wraps(4)) -- rags wound round the shin
  local tx, ty = pol(fx - 0.5, fy - 1.8, a, 5.5)
  limb(img, fx - 0.5, fy - 1.8, tx, ty, 2.7, 2.1, R.coat, bias - 0.3)
end
local function arm(img, sx, sy, h, bend, bias)
  local ex, ey, ax, ay = ik(sx, sy, h[1], h[2], 11, 11, bend or -1)
  limb(img, sx, sy, ex, ey, 3.3, 2.7, CLOTH, bias - 0.08, function(t, s, i) if t > 0.42 and t < 0.6 then return S[L.clamp(i + 1, 3, 5)] end end) -- a strip that once shone
  limb(img, ex, ey, ax, ay, 2.6, 2.1, R.coat, bias + 0.03, wraps(3.4))
  limb(img, ax, ay, ax + 0.5, ay, 2.5, 2.5, R.coat, bias - 0.24)
  return ax, ay
end
local function club(img, x, y, a) -- a water pipe with its elbow still on
  local function part(k0, k1, r0, r1, ramp, bias, detail) local x0, y0 = pol(x, y, a, k0); local x1, y1 = pol(x, y, a, k1); limb(img, x0, y0, x1, y1, r0, r1, ramp, bias, detail) end
  part(-5, 14, 1.6, 1.6, S, -0.14)
  part(13, 16.5, 2.7, 2.9, S, -0.2, function(t, s, i) if s > 0.1 and t > 0.3 then return R.rust[L.clamp(i, 1, 3)] end end)
  part(11.5, 11.6, 2.5, 2.5, S, -0.05)
end
-- One half of the long coat, from the belt down to a torn hem. a and b are the back and the front corner of the hem, arch lifts the back edge.
local function half(img, wx, wy, a, b, dark, patch, arch)
  local pts = { { X(wx - 5.5), Y(wy) }, { X(wx + 5.5), Y(wy) }, { X(b[1]), Y(b[2]) } }
  for i = 1, 6 do pts[#pts+1] = { X(L.lerp(b[1], a[1], i / 7)), Y(L.lerp(b[2], a[2], i / 7) + (i % 2 == 1 and 2.2 or -0.9)) } end
  pts[#pts+1] = { X(a[1]), Y(a[2]) }
  if arch then pts[#pts+1] = { X(L.lerp(wx - 5.5, a[1], 0.72)), Y(L.lerp(wy, a[2], 0.72) + arch * 0.5) }; pts[#pts+1] = { X(L.lerp(wx - 5.5, a[1], 0.4)), Y(L.lerp(wy, a[2], 0.4) + arch) } end
  local top, tall = Y(wy), math.max(4, wy - math.min(a[2], b[2]))
  L.poly(img, pts, function(x, y, u)
    local v, i = (y - top) / tall, 3
    for _, c in ipairs{0.2, 0.47, 0.76} do
      local e = u - c - 0.025 * math.sin(v * 5 + c * 9)
      if v > 0.12 and math.abs(e) < 0.02 + 0.045 * v then i = 2 elseif e > 0 and e < 0.08 + 0.07 * v then i = 4 end
    end
    if u < 0.07 or v > 0.94 then i = i - 1 end
    if patch and u > 0.09 and u < 0.42 and v > 0.34 and v < 0.68 then -- a brown patch, sewn on
      if tall > 15 and not arch and (u < 0.15 or u > 0.36 or v < 0.4 or v > 0.62) then return (x + y) % 2 == 0 and R.coat[6] or R.coat[2] end
      return R.coat[i > 3 and 4 or 3]
    end
    if v > 0.78 and v < 0.87 then return S[L.clamp(i, 2, 4)] end
    return CLOTH[L.clamp(i - dark, 1, 5)]
  end)
end
local function puff(img, x, y, r, ramp) limb(img, x, y, x + 1, y + 0.4, r, r * 0.8, ramp, 0.05) end
local DUST = { R.stone[4], R.stone[5], R.stone[6], R.stone[7] }

local function draw(im, p)
  local hx, hy, up = p.hip[1], p.hip[2], 90 - p.lean
  local sx, sy = pol(hx, hy, up, 12.5)
  local nx, ny = pol(hx, hy, up, 15.5)
  local d, hd, sw = p.door, p.head or { 0, 0, 0 }, p.sway or 0
  -- The door, and the arm that carries it
  local reach
  if p.flat then place(im["back"], FLAT, 27, 15, p.flat, 0)
  elseif p.inside then place(im["back"], IN, IAX, IAY, d[1], d[2], d[3]); reach = { d[1], d[2] }
  else
    place(im["shield"], OUT, DAX, DAY, d[1], d[2], d[3])
    local x, y = pol(d[1], d[2], d[3] + 155, 7); reach = { x, y }
    x, y = pol(d[1], d[2], d[3] + 90, 28); x, y = pol(x, y, d[3], 5); place(im["shield"], SPROUT[p.wind or 0], 4.5, 6, x, y, d[3])
  end
  arm(im["far"], sx + 1.5, sy - 0.5, p.free or reach, p.bend2, -0.22)
  leg(im["far"], hx - 1, hy, p.bf, -0.28)
  leg(im["near"], hx + 1, hy, p.ff, 0)
  -- Coat: chest, two halves of the skirt, belt with keys
  local b = im["body"]
  local wx, wy = pol(hx, hy, up, 2.4)
  if p.open then -- the far lapel, thrown open
    local function at(k, o) local x, y = pol(hx, hy, up, k); x, y = pol(x, y, up - 90, o); return { X(x), Y(y) } end
    L.poly(im["far"], { at(15, 2), at(14, 9), at(9, 12), at(5, 9.5), at(2, 5) }, function(x, y, u) return R.coat[u > 0.7 and 4 or 3] end)
  end
  limb(b, hx, hy + 2, sx, sy - 0.8, 5, 6, CLOTH, -0.14, function(t, s, i)
    if p.open and s > -0.3 and t < 0.97 then return R.coat[s < -0.15 and 2 or (s > 0.1 and s < 0.3 or s > 0.6 and s < 0.75) and 5 or 6] end -- a knitted vest
    if math.abs(s - 0.28) < 0.09 then return CLOTH[1] end
  end)
  local lo, hi, hem = math.min(p.ff[1], p.bf[1]), math.max(p.ff[1], p.bf[1]), p.hem or 11
  local back = { L.clamp(lo * 0.62, -15, 0) + hx * 0.3 - 4.5 + sw, hem + (p.fly or math.abs(sw) * 0.4) }
  local fore = { L.clamp(hi * 0.5, 0, 12) + hx * 0.4 + 4.2 + sw * 0.2, hem + 0.5 }
  half(im["far"], wx, wy, { back[1] - 1.5, back[2] + 1.5 }, { fore[1] + 2.2, fore[2] - 0.8 }, 1, false, p.fly and p.fly * 0.5)
  half(b, wx, wy, back, fore, 0, true, p.fly and p.fly * 0.4)
  if not p.open then for i = 0, 2 do local x, y = pol(hx, hy, up, 5 + i * 3.4); x, y = pol(x, y, up - 90, 3.6); dot(b, x, y, 1, 1, R.glow[1]) end end
  rbox(b, wx, wy, -p.lean, 13, 3, function(u, v) return u > 7 and u < 10 and S[v == 0 and 6 or 5] or R.coat[3 - v] end)
  local kx, ky = pol(wx, wy, up - 90, 2.6); place(b, KEYS, 2, 0, kx, ky - 1.6, p.keys or 0)
  limb(b, sx - 4.2, sy + 0.4, sx + 0.5, sy + 1, 3.4, 3.2, CLOTH, 0)
  limb(b, nx - 3.5, ny - 0.8, nx + 4, ny - 1, 3, 2.8, R.coat, 0, function(t, s, i) if math.abs(t - 0.45 + s * 0.2) < 0.08 then return R.coat[math.max(1, i - 2)] end end)
  -- Helmet
  local qx, qy, tilt = nx + 1 + hd[1], ny + 6 + hd[2], hd[3]
  place(im["head"], HEAD, HAX, HAY, qx, qy, tilt)
  if p.visor ~= "off" then
    local v, pic = p.visor or 0, newPic(15, 20)
    local function g(u, w, y, c) for i = 0, w - 1 do L.px(pic, u + i, y, c) end end
    if v == 0 then g(9, 3, 11, CORE); g(9, 3, 12, R.glow[1])
    elseif v == 1 then g(9, 4, 11, HOT); g(9, 4, 12, DIM)
    else
      g(v > 2 and 6 or 8, v > 2 and 7 or 5, 11, HOT); g(v > 2 and 6 or 8, v > 2 and 7 or 5, 12, HOT); g(9, 3, 11, CORE)
      if v > 2 then g(7, 6, 10, v > 3 and HOT or DIM); g(7, 6, 13, DIM); g(8, 5, 11, CORE); g(8, 5, 12, CORE) end
      if v > 3 then g(9, 4, 9, DIM); g(9, 4, 14, DIM) end
    end
    place(im["glow"], pic, HAX, HAY, qx, qy, tilt)
  end
  -- The rim of the door heats up from its front edge, then light comes through the cracked glass
  if p.heat then
    local pic, far = newPic(18, 58), p.heat * 78
    for v = 0, 53 do for k = 0, 13 do
      local rim = math.min(k, 13 - k, v, 53 - v)
      local way = k > 11 and math.abs(v - 26) or 27 + (13 - k) + (k < 2 and 26 - math.abs(v - 26) or 0)
      if rim < 2 and way < far then L.px(pic, 4 + k, 4 + v, way > far - 5 and DIM or rim == 0 and k > 6 and p.heat > 0.7 and CORE or HOT) end
      if p.heat > 0.7 and k > 3 and k < 10 and v > 3 and v < 16 then
        local c = OUT:getPixel(4 + k, 4 + v)
        if c ~= INK then L.px(pic, 4 + k, 4 + v, (c == R.teal[5] or c == R.teal[6]) and CORE or (p.heat > 0.9 or v > 9) and HOT or DIM) end
      end
    end end
    place(im["glow"], pic, DAX, DAY, d[1], d[2], d[3])
  end
  if p.streak then -- a bow wave on the front edge, streaks behind it
    local g = im["glow"]
    for j = -26, 26 do
      local w = (1 - (j / 27) ^ 2) * 5 * p.streak
      local x, y = pol(d[1], d[2], d[3] + 90, j)
      for i = L.round(x) + 8, L.round(x + 9 + w) do L.px(g, X(i), Y(L.round(y)), i <= x + 9 + w * 0.35 and CORE or i <= x + 9 + w * 0.75 and HOT or DIM) end
    end
    for _, t in ipairs{ {29,24,1.8}, {-28,20,1.8} } do
      local x0, y0 = pol(d[1], d[2], d[3] + 90, t[1])
      local len = t[2] * p.streak
      limb(g, x0 + 8, y0, x0 + 8 - len, y0, t[3], 0.5, { DIM, HOT, HOT, CORE }, 0.1)
      if len > 12 then limb(g, x0 + 4 - len, y0, x0 - len * 1.3, y0, 0.8, 0.5, { DIM }, 0) end
    end
  end
  -- The free arm and its club. He has stood still for a long time: moss grows on his shoulder
  local ax, ay = arm(im["arm"], sx - 3, sy - 0.8, p.hand, p.bend, 0.05)
  for i = 0, 2 do limb(im["arm"], sx - 6 + i * 2.2, sy + 1.6 + (i == 1 and 0.8 or 0), sx - 6.2 + i * 2.2, sy + 2.4 + (i == 1 and 0.8 or 0), 1.7, 1.3, R.moss, i == 1 and 0.12 or 0) end
  if p.drop then club(im["club"], -30, 1.9, 176.5) else club(im["club"], ax, ay, p.club) end
  for _, s in ipairs(p.puffs or {}) do puff(im["glow"], s[1], s[2], s[3], s[4] and DUST or { S[4], S[5], S[5] }) end
  for _, s in ipairs(p.sparks or {}) do local pic = s[3] == 1 and STAR or SPARK; place(im["glow"], pic, pic.width / 2, pic.height / 2, s[1], s[2]) end
end

-- Seen from the front, half way through a turn. side = 1: the door is still on the right.
local function front(im, p)
  local s, hy, sw = p.side, 30 + (p.y or 0), p.sway or 0
  leg(im["far"], -s * 4, hy, { -s * 8, 0, 90 + s * 90 }, -0.14)
  leg(im["near"], s * 3, hy, { s * 7, 0, 90 - s * 90 }, 0)
  local b = im["body"]
  local pts = { { X(-6), Y(hy + 2) }, { X(6), Y(hy + 2) }, { X(11 + sw), Y(12) } }
  for i = 1, 6 do pts[#pts+1] = { X(11 + sw - i * 3.2), Y(11 + (i % 2 == 1 and 2.2 or -0.9)) } end
  pts[#pts+1] = { X(-11 + sw), Y(12) }
  limb(b, 0, hy + 2, 0, hy + 11.5, 6, 7.6, CLOTH, -0.12, function(t, q, i)
    if math.abs(q) < 0.42 then return R.coat[math.abs(q) > 0.32 and 2 or math.abs(q) < 0.09 and 5 or 6] end
  end)
  L.poly(b, pts, function(x, y, u)
    local v, i = (y - Y(hy + 2)) / (hy - 9), 3
    for _, c in ipairs{0.16, 0.34, 0.66, 0.84} do
      if v > 0.1 and math.abs(u - c) < 0.02 + 0.03 * v then i = 2 elseif u > c and u < c + 0.05 + 0.04 * v then i = 4 end
    end
    if math.abs(u - 0.5) < 0.02 + v * 0.05 then return INK end
    if u < 0.06 or v > 0.94 then i = i - 1 end
    if u > 0.62 and u < 0.84 and v > 0.34 and v < 0.66 then return (u < 0.67 or u > 0.79 or v < 0.4 or v > 0.6) and ((x + y) % 2 == 0 and R.coat[6] or R.coat[2]) or R.coat[3] end
    if v > 0.78 and v < 0.87 then return S[L.clamp(i, 2, 4)] end
    return CLOTH[i]
  end)
  rbox(b, 0, hy + 2.4, 0, 14, 3, function(u, v) return u > 5 and u < 9 and S[v == 0 and 6 or 5] or R.coat[3 - v] end)
  place(b, KEYS, 2, 0, -3, hy + 1, s * 14)
  limb(b, -6.5, hy + 12, 6.5, hy + 12, 3.2, 3.2, CLOTH, 0.02)
  limb(b, -3.5, hy + 14.6, 3.5, hy + 14.6, 3, 3, R.coat, 0)
  place(im["head"], HEADF, 7, 13, s, hy + 21.5, 0)
  for _, e in ipairs{-3, 3} do dot(im["glow"], s * 1.5 + e, hy + 23.2, 3, 1, CORE) end
  local dx, dy, da = s * 21, 32 + (p.y or 0), -s * 8
  place(im["shield"], WIDE, WAX, WAY, dx, dy, da)
  local x, y = pol(dx, dy, da + 90, 28); place(im["shield"], SPROUT[-s], 4.5, 6, x, y, da)
  arm(im["far"], s * 7, hy + 12, { s * 15, hy + 4 }, s, -0.12)
  local ax, ay = arm(im["arm"], -s * 7, hy + 11.5, { -s * 18, hy - 1 }, s, 0.05)
  club(im["club"], ax, ay, 270 - s * 42)
end

-- What is left: the door, the coat over it, the helmet on top. h: how far it still has to sink.
local TOP = { {-24,9}, {-20,12}, {-14,14}, {-9,12.5}, {-4,14}, {2,16.5}, {8,16}, {13,13}, {17,12}, {21,9} }
local LOW = { {20,6}, {17,3}, {13,4.5}, {9,3.5}, {5,1}, {0,2.5}, {-4,4}, {-9,3}, {-14,1}, {-19,3.5}, {-23,6} }
local function heap(im, p)
  local h = p.heap
  place(im["back"], FLAT, 27, 15, 8, 0)
  local function top(x)
    for i = 1, #TOP - 1 do local a, b = TOP[i], TOP[i + 1]; if x <= b[1] then local y = L.lerp(a[2], b[2], (x - a[1]) / (b[1] - a[1])); return y + math.max(0, y - 9) * 0.6 * h end end
    return 9
  end
  local pts = {}
  for x = -24, 21, 1 do pts[#pts+1] = { X(x), Y(top(x)) } end
  for _, q in ipairs(LOW) do pts[#pts+1] = { X(q[1]), Y(q[2]) } end
  L.poly(im["body"], pts, function(x, y)
    local a, b = x - X(0), Y(0) - y
    local edge, i = 7.6 + math.sin(a * 0.6) * 0.9 + h
    if b > edge then -- lies on the door in soft humps, lit from above
      local n = L.noise(a + b * 0.9 + 1.4, b * 2 + 2, 6, 41) - L.noise(a + b * 0.9, b * 2, 6, 41)
      i = 3 + (n > 0.09 and -1 or n < -0.07 and 1 or 0) + (top(a) - b < 1.3 and 1 or 0)
    else -- hangs over its edge in straight folds
      local n = L.noise(a + (edge - b) * a * 0.012, 3, 2.7, 43)
      i = (n > 0.6 and 4 or n < 0.4 and 2 or 3) + (edge - b < 1.1 and 1 or 0) - (b < 3 and 1 or 0)
    end
    if a > -20 and a < -12 and b > 2 and b < 9 then return (a < -18 or a > -14 or b < 4 or b > 7) and ((x + y) % 2 == 0 and R.coat[6] or R.coat[2]) or R.coat[3] end
    return CLOTH[L.clamp(i, 1, 5)]
  end)
  for i = 0, 2 do limb(im["body"], -7 + i * 2.4, top(-7 + i * 2.4) - 0.5, -7.2 + i * 2.4, top(-7 + i * 2.4) + 0.6, 1.8, 1.3, R.moss, i == 1 and 0.12 or 0) end
  if h > 0 then place(im["head"], HEAD, HAX, HAY, 15, 23, -66) else place(im["head"], EMPTY, HAX, HAY, 10, 21, -104) end
  club(im["club"], -30, 1.9, 176.5)
  for _, s in ipairs(p.puffs or {}) do puff(im["glow"], s[1], s[2], s[3], DUST) end
end

-- POSES --------------------------------------------------------------------------------------------
local I = { hip = {-1,30}, lean = 3, ff = {5,0}, bf = {-7,0}, door = {19,30,0}, hand = {-11,24}, club = 214, sway = 0 }
local idle, walk = {}, {}
for i, b in ipairs{0, 0.6, 1, 0.5} do idle[i] = with(I, { hip = {-1, 29.5 + b}, hand = {-11, 23.4 + b * 1.4}, club = 212 + b * 4, sway = -0.5 + b, keys = b * 5, wind = i > 2 and -1 or 0 }) end
for i = 0, 7 do
  -- A foot on the ground moves back exactly as fast as he moves forward: 44 px in 8 frames.
  local function foot(q)
    q = q % 1
    if q < 0.6 then return { 13 - 44 * q, 0, q > 0.5 and -12 or 0 } end
    local t = (q - 0.6) / 0.4
    return { L.lerp(-13.4, 13, t * t * (3 - 2 * t)), math.sin(t * math.pi) * 5, L.lerp(-35, 12, t) }
  end
  local a = i / 8 * math.pi * 2
  walk[i + 1] = with(I, { hip = {0, 28.8 - math.cos(a * 2 - 0.5)}, lean = 5, ff = foot(i / 8), bf = foot(i / 8 + 0.5), hand = {-11 + math.cos(a) * 2.5, 24}, club = 212 + math.cos(a) * 6, sway = -2 + math.sin(a * 2) * 1.5, keys = math.sin(a * 2 + 1) * 16, wind = i % 4 < 2 and -1 or 0 })
end
local T1 = { hip = {-4,30}, lean = -6, ff = {6,0}, bf = {-10,0}, door = {18,32,4}, hand = {-17,28}, club = 196, sway = 1, visor = 1, heat = 0.22, wind = 1 }
local T2 = with(T1, { hip = {-10,24}, lean = 14, ff = {5,0}, bf = {-20,0}, door = {16,31,7}, hand = {-24,30}, club = 172, visor = 2, heat = 0.48 })
local T3 = with(T1, { hip = {-15,20}, lean = 24, ff = {4,0}, bf = {-27,0}, door = {15,30,9}, hand = {-29,33}, club = 152, visor = 3, heat = 0.74, wind = 0 })
local T4 = with(T3, { hip = {-16,18}, lean = 30, bf = {-28,0}, door = {14,30,10}, hand = {-29,36}, club = 142, visor = 4, heat = 1 })
local B1 = { hip = {1,24}, lean = 40, ff = {21,4,8}, bf = {-22,0,-30}, door = {31,35,-4}, hand = {-10,42}, club = 166, sway = -8, fly = 5, visor = 3, heat = 1, streak = 0.7, wind = -1 }
local B2 = with(B1, { hip = {3,20}, lean = 48, ff = {26,0}, bf = {-24,1,-42}, door = {31,34,-6}, hand = {-8,38}, visor = 3, streak = 1.1, sway = -10, fly = 9 })
local B3 = with(B2, { hip = {3,20}, lean = 44, door = {31,33,-4}, streak = 0.4, visor = 2, heat = 0.6, sway = -5, fly = 3 })
local Q = { hip = {1,24.5}, lean = 34, ff = {13,0}, bf = {-10,0}, door = {-14,16,-97}, inside = true, hand = {-2,14}, club = 214, sway = -1, head = {2,-3,-26}, open = true }
local W = { hip = {-2,29}, lean = -26, ff = {14,7,28}, bf = {-8,0}, door = {-18,58,52}, inside = true, free = {21,44}, hand = {-26,38}, club = 176, bend2 = 1, sway = 4, head = {-2,-1,26}, open = true, visor = "off" }
local H = { hip = {5,29}, lean = -18, ff = {10,0}, bf = {-8,0,-28}, door = {24,28,-7}, hand = {-19,38}, club = 150, sway = -4, head = {-2,0,24}, wind = 1 } -- struck in the back
local D = with(H, { hip = {0,29}, lean = -20, visor = "off", door = {22,29,-12}, free = {15,52} })
build("warden", 136, 100, 56, 88, {"back","far","near","body","head","shield","club","arm","glow"}, {
  { "idle", 200, idle }, { "walk", 90, walk },
  { "turn", 90, { { side = 1, y = 1, sway = 3 }, { side = -1, sway = -3 } } },
  { "tell", 110, { T1, T2, T3, T4 } },
  { "bash", 80, { B1, B2, B3 } },
  { "rest", 210, { with(Q, { hip = {2,27}, lean = 18, door = {-5,22,-66}, hand = {-7,20}, club = 240, head = {1,-1,-8}, puffs = { {23,47,1.6} } }), with(Q, { puffs = { {28,34,2.2}, {31,37,1.4} } }), with(Q, { hip = {1,26}, lean = 24, door = {-13,18,-92}, hand = {-5,17}, club = 226, head = {1,-1,-12}, puffs = { {33,42,1.3} } }) } },
  { "broken", 260, {
    with(W, { sparks = { {2,62,1}, {10,54}, {-5,71} } }),
    with(W, { hip = {-5,28}, lean = -20, door = {-23,54,72}, ff = {8,0}, bf = {-17,2,-20}, head = {-1,0,16}, free = {18,38}, hand = {-26,31}, club = 200, sway = 1 }),
    with(W, { hip = {-4,26}, lean = -30, ff = {11,4,20}, bf = {-15,0}, door = {-25,47,94}, head = {-2,-1,34}, free = {20,46}, hand = {-27,28}, club = 196, sway = -2, keys = -14 }),
    with(W, { hip = {-5,27}, lean = -22, ff = {9,0}, bf = {-15,1,-12}, door = {-24,50,84}, head = {-2,0,22}, free = {18,36}, hand = {-26,26}, club = 212, sway = 2, keys = 10 }) } },
  { "hurt", 100, { H, mix(H, with(I, { head = {0,0,0} }), 0.5) } },
  { "death", 110, { D, with(D, { hip = {-3,25}, lean = -6, door = {24,26,-48}, head = {1,-1,-12}, hand = {-16,22}, club = 236, free = {12,28}, ff = {7,0}, bf = {-9,0} }),
    with(D, { flat = 8, hip = {-5,22}, lean = 14, ff = {-11,8,-60}, bf = {-15,8,-60}, hem = 9, head = {1,-1,-14}, hand = {-14,16}, club = 215, free = {12,22}, puffs = { {-22,3,2.4,1}, {40,3,3,1}, {45,7,1.8,1} } }),
    with(D, { flat = 8, hip = {-5,20}, lean = 64, ff = {-12,8,-60}, bf = {-16,8,-60}, hem = 9, head = {2,-3,-50}, hand = {8,11}, drop = true, free = {16,12}, puffs = { {46,8,1.6,1}, {-27,5,1.6,1} } }),
    { heap = 1, puffs = { {-27,3,1.6} } }, { heap = 0 } } },
}, function(im, p) if p.side then front(im, p) elseif p.heap then heap(im, p) else draw(im, p) end end)
