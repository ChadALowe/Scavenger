-- pieces: hero hero-hammer
-- Builds art/hero.aseprite and art/hero-hammer.aseprite: a posed rig drawn at native resolution, one layer per body part.
-- It is the same hero twice: once with the blade, once with the pipe hammer.
-- NOTE: running this again overwrites hand edits made in those files.
local ROOT, ONLY = app.params.root, app.params.only
local L = dofile(ROOT .. "/art/scripts/lib.lua")
local R, INK = L.ramp, L.INK
local W, H, OX, OY = 176, 112, 80, 100 -- feet stand at (OX, OY)
local LAYERS = {"scarf","slung","pack","arm back","bottle","leg back","leg front","coat","head","swing","blade","hammer","shotgun","hand back","arm front","fx"}

local HEAD = {
  "......KKKKKK......",
  "....KK566654K.....",
  "...K4566665544K...",
  "..K455666555544K..",
  ".K4556665554443K..",
  ".K455665544332KK..",
  "K34556554432KKKK..",
  "K3455554432KbccbK.",
  "K345555432KbTTtbK.",
  "K334554432KcTWttbK",
  "K334454432KctttdbK",
  ".K33444332KbtddbK.",
  ".K233443321KbbaKKK",
  ".K2233433221KabcdK",
  "..K223333221KabccK",
  "..K1222332211KKKK.",
  "...K11222211K.....",
  "....KKKKKKKK......",
}
local HEADKEY = { K = INK, ["1"]=R.coat[1], ["2"]=R.coat[2], ["3"]=R.coat[3], ["4"]=R.coat[4], ["5"]=R.coat[5], ["6"]=R.coat[6],
  a=R.steel[1], b=R.steel[2], c=R.steel[3], d=R.teal[3], t=R.teal[4], T=R.teal[5], W=R.teal[6] }
local HEADKEY2 = setmetatable({}, { __index = HEADKEY })
HEADKEY2.d = R.steel[4]

local function rad(a) return a * math.pi / 180 end
local function pol(x, y, a, d) return x + math.cos(rad(a)) * d, y + math.sin(rad(a)) * d end -- y up
-- Two-bone IK. bend = 1 or -1 picks which way the joint points.
local function ik(ax, ay, bx, by, l1, l2, bend)
  local dx, dy = bx - ax, by - ay
  local d = L.clamp(math.sqrt(dx*dx + dy*dy), 0.01, l1 + l2 - 0.05)
  local base = math.atan(dy, dx)
  local a = math.acos(L.clamp((l1*l1 + d*d - l2*l2) / (2*l1*d), -1, 1))
  local jx, jy = ax + math.cos(base + a*bend) * l1, ay + math.sin(base + a*bend) * l1
  local ex, ey = ax + math.cos(base) * d, ay + math.sin(base) * d
  return jx, jy, ex, ey
end
local function X(x) return OX + x end
local function Y(y) return OY - y end
local function limb(img, ax, ay, bx, by, ...) L.limb(img, X(ax), Y(ay), X(bx), Y(by), ...) end

local function leg(img, hx, hy, foot, bias)
  local kx, ky, fx, fy = ik(hx, hy, foot[1], foot[2] + 5, 13.5, 13, 1)
  limb(img, hx, hy, kx, ky, 5.2, 4.2, R.dusk, bias, nil)
  limb(img, kx, ky, fx, fy, 4.1, 3.5, R.coat, bias - 0.16, function(t, s, i)
    if math.abs(t - 0.32) < 0.05 or math.abs(t - 0.66) < 0.05 then return R.coat[math.max(1, i - 2)] end -- wraps
  end)
  limb(img, kx, ky + 0.5, kx + 0.8, ky - 1.5, 3.4, 3, R.steel, bias - 0.27) -- knee plate
  local a = foot[3] or 0
  local tx, ty = pol(fx, fy - 2, a, 6)
  limb(img, fx - 0.8, fy - 1.8, tx, ty, 3.4, 2.7, R.rust, bias - 0.27)
  local sx, sy = pol(fx, fy - 2, a - 90, 2.6)
  local ex, ey = pol(sx, sy, a, 8)
  L.line(img, L.round(X(sx - 2.5 * math.cos(rad(a)))), L.round(Y(sy)) - 1, L.round(X(ex)) - 1, L.round(Y(ey)) - 1, INK)
end
local function arm(img, sx, sy, hand, bias, bend)
  local ex, ey, hx, hy = ik(sx, sy, hand[1], hand[2], 10.5, 10.5, bend or -1)
  limb(img, sx, sy, ex, ey, 4.6, 3.6, R.coat, bias)
  limb(img, ex, ey, hx, hy, 3.6, 2.8, R.coat, bias - 0.05, function(t, s, i)
    if t > 0.45 then return R.steel[L.clamp(i - 1, 1, 4)] end -- scrap bracer
  end)
  limb(img, hx, hy, hx + 0.6, hy, 2.8, 2.8, R.rust, bias)
  return hx, hy
end

-- Pipe handle with a ground-down sheet of salvaged steel bolted on.
local function blade(img, hx, hy, ang)
  local ca, sa = math.cos(rad(ang)), math.sin(rad(ang))
  local cx, cy = math.floor(X(hx)), math.floor(Y(hy))
  for y = math.max(0, cy - 46), math.min(H - 1, cy + 46) do for x = math.max(0, cx - 46), math.min(W - 1, cx + 46) do
    local px, py = x + 0.5 - X(hx), Y(hy) - y - 0.5
    local u, v = px * ca + py * sa, -px * sa + py * ca
    if ca < 0 then v = -v end -- keep the cutting edge underneath
    local c
    if u > -8 and u < 12 and math.abs(v) < 1.6 then
      c = v > 0.4 and R.rust[5] or R.rust[3]
      if u < -5 then c = R.steel[3] end
      if u > 1 and u < 5 then c = R.coat[2] end
    end
    if u >= 8 and u < 43 then
      local top = u > 36 and 2.6 - (u - 36) * 0.62 or 2.6
      local bottom = -4.4 + math.max(0, u - 33) * 0.42
      if (math.floor(u) == 19 or math.floor(u) == 27) then bottom = bottom + 1.6 end -- chips in the edge
      if v < top and v > bottom then
        c = v > top - 1.1 and R.steel[5] or v < bottom + 1.4 and R.steel[6] or (v > -1 and R.steel[3] or R.steel[4])
        if u < 10 or (u > 12 and u < 14 and math.abs(v) < 1) then c = R.rust[2] end
        if u > 14 and u < 24 and v > -1 and v < 1.5 and L.noise(u, v, 3, 5) > 0.56 then c = R.rust[4] end
      end
    end
    if c then img:drawPixel(x, y, c) end
  end end
end
local function gun(img, hx, hy, ang, flash)
  local function seg(u0, v0, u1, v1, r, ramp, b)
    local ca, sa = math.cos(rad(ang)), math.sin(rad(ang))
    limb(img, hx + u0*ca - v0*sa, hy + u0*sa + v0*ca, hx + u1*ca - v1*sa, hy + u1*sa + v1*ca, r, r, ramp, b)
  end
  seg(0, 0, -1, -4, 1.8, R.rust, 0)
  seg(-3, 2, 7, 2, 2.6, R.steel, -0.1)
  seg(7, 2.5, 15, 2.5, 1.6, R.steel, 0.05)
  seg(2, 4.5, 6, 4.5, 1.5, R.teal, 0.05)
end

-- Draws a part in its own coordinates: u runs from (x, y) along ang, v to the left of that. fn(u, v) returns a colour or nil.
local function part(img, x, y, ang, u0, u1, v0, v1, fn)
  local ca, sa, cx, cy = math.cos(rad(ang)), math.sin(rad(ang)), X(x), Y(y)
  local r = math.ceil(math.sqrt(math.max(u0 * u0, u1 * u1) + math.max(v0 * v0, v1 * v1))) + 1
  for j = math.max(0, math.floor(cy) - r), math.min(H - 1, math.floor(cy) + r) do for i = math.max(0, math.floor(cx) - r), math.min(W - 1, math.floor(cx) + r) do
    local px, py = i + 0.5 - cx, cy - j - 0.5
    local u, v = px * ca + py * sa, py * ca - px * sa
    local c = u >= u0 and u < u1 and v >= v0 and v < v1 and fn(u, v)
    if c then img:drawPixel(i, j, c) end
  end end
end
-- Colour on something round that lies along ang. n = -1..1 from its right side to its left.
local function round(ramp, ang, n, bias, lo, hi)
  return ramp[L.clamp(L.shade(ramp, -n * math.sin(rad(ang)), -n * math.cos(rad(ang)), bias), lo or 1, hi or #ramp)]
end

-- Pipe hammer: an old gate valve on a length of water pipe, hand wheel and all. (cx, cy) = middle of the head, ang = where the pipe points,
-- face = where the striking plate is: 1 = left of the pipe, -1 = right of it.
local function hammer(img, cx, cy, ang, face)
  part(img, cx, cy, ang, -48, 9, -15, 15, function(u, side)
    local v = side * face -- the plate is at the far end of v
    local a, b = math.abs(u), math.abs(v)
    local function pipe(ramp, r, bias, lo, hi) return round(ramp, ang, side / r, bias, lo, hi) end
    local function head(ramp, r, bias, lo, hi) return round(ramp, ang - 90, u / r, bias, lo, hi) end
    if u > -7.8 then
      if v > 10.4 then -- striking plate, beaten bright
        if v > 13.4 or a > 8.6 or a > 7.6 and v > 12.4 then return end
        local n = L.noise(u + 9, 1, 2.6, 71)
        return v > 11.8 and R.steel[n > 0.8 and 5 or 6] or R.steel[n > 0.66 and 4 or 5]
      end
      if v > 7.4 or v < -7.4 and v > -11 then -- flanges
        if a > 8.4 then return end
        if v > 0 and (math.abs(u + 4.4) < 0.7 or math.abs(u - 2.4) < 0.6 and v > 8.8) then return R.steel[5] end -- scratches
        if v < 0 and L.noise(u + 40, v * 0.6 + 40, 5, 73) > 0.62 then return head(R.rust, 8.4, -0.05, 2, 3) end
        return head(R.steel, 8.4, v > 0 and -0.16 or -0.2, 2, 4)
      end
      if v <= -11 then return a < 5.4 and v > -13.4 and head(R.steel, 5.4, -0.3, 1, 3) or nil end -- plug
      if b > 5 then -- neck, with the nuts of the big bolts
        for q = -5.3, 5.3, 5.3 do if math.abs(u - q) < 1.5 then return R.steel[b > 6.4 and 3 or u < q and 6 or 5] end end
        return a < 7 and R.teal[1] or nil
      end
      if a > 8 then return end
      if L.noise(u + 11, v + 31, 5, 77) > 0.6 then return head(R.rust, 8, 0, 3, 4) end
      return head(R.teal, 8, 0, 2, 5)
    end
    if u > -17.4 and u < -13.6 then -- its hand wheel, seen from the side
      if b > 8.6 or b > 7.4 and (u > -14.6 or u < -16.4) then return end
      return u > -14.8 and R.red[2] or pipe(R.red, 8.6, 0.08, 2, 4)
    end
    if u > -10.4 then return b < 5.6 and (math.abs(b - 3.8) < 1 and R.steel[5] or pipe(R.teal, 5.6, 0, 2, 5)) or nil end -- bonnet
    if u > -13.6 then return b < 3.8 and pipe({ R.rust[3], R.rust[4], R.rust[5], R.glow[1] }, 3.8, 0) or nil end          -- brass nut
    if u < -44 then return b < 3 and u > -47.5 and pipe(R.steel, 3, -0.2, 1, 4) or nil end
    if u > -43 and u < -26 then -- tape round the grip
      local i = L.shade(R.coat, -side / 2.7 * math.sin(rad(ang)), -side / 2.7 * math.cos(rad(ang)), 0.12)
      return b < 2.7 and R.coat[L.clamp(i - math.floor((u + side * 0.55 + 100) / 2.6) % 2, 2, 6)] or nil
    end
    if u > -21.4 and u < -15.4 then return b < 3.2 and pipe(R.steel, 3.2, (u < -20 or u > -16.8) and 0.05 or -0.25, 1, 5) or nil end -- socket
    if b < 2.3 then return L.noise(u, 3, 5, 61) > 0.64 and pipe(R.rust, 2.3, 0.05, 2, 5) or pipe(R.steel, 2.3, -0.1, 1, 5) end
  end)
end

-- Sawn-off shotgun: two barrels of water pipe side by side. (gx, gy) = the grip, ang = where it points, open = how far the barrels hang down.
local function shotgun(img, gx, gy, ang, open)
  part(img, gx, gy, ang, -13, 4, -9, 8, function(u, v)
    if u > -3.6 and v > -2.6 and v < 5.8 then -- action with its brass lock
      if (u - 0.4) ^ 2 + (v - 1.8) ^ 2 < 2.6 then return R.glow[1] end
      return R.steel[v > 4.6 and 5 or v > 0.6 and 4 or v > -1.4 and 3 or 2]
    end
    if u > -5.4 and u < -3 and v > 4 and v < 7.6 then return R.steel[u < -4.2 and 5 or 3] end -- cock
    if u < -3 then -- wooden stock, sawn off, with tape
      local w = (v + 0.4 - (u + 3) * 0.6) / (2.8 - (u + 3) * 0.07)
      if math.abs(w) >= 1 or u < -12 then return end
      if u < -10.8 then return R.coat[6] end
      if u > -8.8 and u < -5 then return R.coat[L.clamp((w > 0.2 and 5 or 4) + (u % 2 < 1 and 1 or 0), 3, 6)] end
      return round(R.rust, ang, w, 0.12, 2, 5)
    end
    if v < -2.6 and v > -6 and (v < -5 and u > -0.8 or u > 2.8) then return R.steel[3] end -- trigger guard
  end)
  local a = ang - (open or 0)
  local hx, hy = pol(gx, gy, ang, 3); hx, hy = pol(hx, hy, ang - 90, 1.6) -- the hinge
  part(img, hx, hy, a, 0, 20, -2, 12, function(u, v)
    if u > 13.6 and u < 16.2 and v > 8.4 and v < 11 then return R.teal[v > 9.8 and 6 or 5] end -- tin sight
    local far, ring = v > 4.5, u > 16
    local w = far and (v - 6) / (ring and 2.9 or 2.4) or (v - 1.8) / (ring and 3.3 or 2.8)
    if math.abs(w) >= 1 then return end
    if v > 4.2 and v < 5.3 and not ring then return INK end -- between the barrels
    if u > 18.8 then return R.steel[1] end
    local i = w > 0.5 and 5 or w > -0.1 and 4 or w > -0.6 and 3 or 2
    if u > 5.4 and u < 10.6 then return R.rust[L.clamp(i - (u % 1.8 < 0.9 and 0 or 2), 2, 5)] end -- wire
    if u > 14.6 and not ring then return R.steel[2] end
    return R.steel[ring and i + (i > 3 and 1 or 0) or far and math.max(2, i - (w > 0.5 and 0 or 1)) or i]
  end)
end

-- Fire is white, pale yellow and brown at the edge, with a dark red rim so that it shows against a bright sky. pts = {along, across, ...}
local function fire(img, x, y, ang, pts, cores)
  local im = Image(W, H, ColorMode.RGB)
  for i, core in ipairs(cores) do
    local out = {}
    for k = 1, #pts, 2 do
      local a, b = pol(x, y, ang, pts[k] * core[1] + core[2]); a, b = pol(a, b, ang + 90, pts[k + 1] * core[1])
      out[#out+1] = { X(a), Y(b) }
    end
    L.poly(im, out, function() return core[3] end)
  end
  L.outline(im, R.rust[2])
  img:drawImage(im, Point(0, 0))
end
local BLAST = { 0,3, 2.5,5, 0,12.6, 6.5,8, 12.5,12.4, 12.5,7, 21,7.6, 17,3.4, 26,0.4, 17,-2.8, 22,-7, 12.8,-6.8, 11.5,-13, 6.5,-8, 0.5,-12, 2.5,-5, 0,-3 }
local FLAME = { 0,2, 3,2.8, 6,1.6, 10,0, 5.4,-1.6, 2.6,-2.6, 0,-1.8 }
-- Smoke: circles {x, y, r} that run together into one cloud, lit from above.
local function smoke(img, circles)
  local function inside(x, y) for _, c in ipairs(circles) do if (x + 0.5 - X(c[1])) ^ 2 + (y + 0.5 - Y(c[2])) ^ 2 < c[3] * c[3] then return true end end end
  for y = 0, H - 1 do for x = 0, W - 1 do if inside(x, y) then
    L.px(img, x, y, not inside(x - 1, y - 2) and R.steel[5] or not inside(x, y + 2) and R.stone[5] or not inside(x + 1, y + 4) and R.stone[6] or R.stone[7])
  end end end
end
local function shell(img, x, y, ang)
  part(img, x, y, ang, -3.4, 3.4, -1.9, 1.9, function(u, v) return u < -1.4 and (v > 0 and R.glow[2] or R.glow[1]) or R.red[v > 0.6 and 4 or 3] end)
end
-- A bottle with a burning rag, the same that flies in the sheet "thrown". (x, y) = the hand that holds it.
local function bottle(img, fx, x, y, ang)
  x, y = pol(x, y, ang, 2)
  part(img, x, y, ang, -5, 14, -4, 4, function(u, v)
    local r = u < 5 and 3.4 or u < 6.6 and 2.4 or 1.4
    if u > 8.6 then return math.abs(v) < (u > 10 and 2.4 or 1.6) and R.steel[v > 0.4 and 6 or 5] or nil end
    if math.abs(v) >= r then return end
    if v < 0.8 and u > -4 and u < -0.4 then return R.rust[v < -2 and 2 or (u > -2.6 and u < -1.8) and 2 or 4] end -- fingers
    if v > 0.4 and v < 1.6 and u > -3.6 and u < 4 then return R.steel[6] end
    return R.moss[v < -r * 0.5 and 3 or v > r * 0.5 and 4 or 5]
  end)
  local tx, ty = pol(x, y, ang, 11.5)
  fire(fx, tx, ty, 98, FLAME, { {1.15, 0, R.glow[1]}, {0.92, 0.3, R.glow[2]}, {0.5, 0.6, R.steel[6]} })
end
local function glint(img, x, y, r)
  x, y = L.round(X(x)), L.round(Y(y))
  for i = -r, r do
    L.px(img, x + i, y, math.abs(i) > r - 2 and R.teal[6] or R.steel[6]); L.px(img, x, y + i, math.abs(i) > r - 2 and R.teal[6] or R.steel[6])
    if math.abs(i) < r - 3 then L.px(img, x + i, y + 1, R.steel[6]); L.px(img, x + 1, y + i, R.steel[6]) end
  end
end

local function arc(img, a) -- slash: {x, y, r, from, to, thick, fade, squashY}
  local x0, y0, r, from, to, thick, fade, sq = table.unpack(a)
  for y = 0, H - 1 do for x = 0, W - 1 do
    local px, py = x + 0.5 - X(x0), (Y(y0) - y - 0.5) / (sq or 1)
    local d, ang = math.sqrt(px*px + py*py), math.deg(math.atan(py, px))
    for _, k in ipairs{ang - 360, ang, ang + 360} do
      local t = (k - from) / (to - from) -- 0 at the tail, 1 at the leading edge
      if t >= 0 and t <= 1 then
        local w = thick * math.sin(math.min(1, t * 1.02) ^ 1.5 * math.pi * 0.94 + 0.06)
        if d < r and d > r - w then
          local e = (r - d) / math.max(1, w)
          local c = e < 0.3 and R.steel[6] or e < 0.62 and R.teal[6] or R.teal[5]
          if fade > 0 then
            c = e < 0.3 and R.teal[6] or e < 0.6 and R.teal[5] or R.teal[4]
            if L.noise(ang * 0.6, d, 5, 3) < fade * (1.2 - t * 0.5) then c = nil end
          end
          if c then img:drawPixel(x, y, c) end
        end
      end
    end
  end end
end

local function draw(p)
  local im = {}
  for _, n in ipairs(LAYERS) do im[n] = Image(W, H, ColorMode.RGB) end
  local hx, hy = p.hip[1], p.hip[2]
  local up = 90 - p.lean
  local nx, ny = pol(hx, hy, up, 20)
  local shx, shy = pol(hx, hy, up, 16.5)
  local ff, bf = p.ff, p.bf
  local h, sg, tw = p.ham, p.sg, p.twist or 0 -- twist turns the chest: the near shoulder goes back and the far one forward
  local function on(d) return { pol(h.x, h.y, h.a + 180, d) } end -- a place on the hammer's pipe
  local fh, bh = h and on(h.f) or p.fh, h and h.b and on(h.b) or p.bh

  -- Scarf tail trails along p.wind (degrees), rippling with p.wave.
  do
    local x, y, img = nx - 4, ny + 0.5, im["scarf"]
    for i = 1, 6 do
      local a = p.wind + math.sin((p.wave or 0) * math.pi * 2 - i * 1.05) * (5 + i * 4)
      local x2, y2 = pol(x, y, a, 4.4)
      limb(img, x, y, x2, y2, 3 - i * 0.2, 2.9 - i * 0.2, R.red, i % 2 == 0 and 0.04 or -0.08)
      x, y = x2, y2
    end
  end
  do -- backpack: canvas bag, bedroll and a pipe sticking out
    local img = im["pack"]
    local ax, ay = pol(hx, hy, up, 5); ax, ay = pol(ax, ay, up + 90, 9.5)
    local bx, by = pol(ax, ay, up, 9)
    local tx, ty = pol(bx, by, up + 8, 9)
    limb(img, bx, by, tx, ty, 1.3, 1.3, R.steel, 0)
    limb(img, ax, ay, bx, by, 6, 5.6, R.moss, -0.12, function(t, s, i)
      if math.abs(t - 0.45) < 0.07 then return R.coat[2] end
    end)
    local rx, ry = pol(bx, by, up, 4.4)
    limb(img, rx - 1.5, ry, rx + 2, ry, 3.4, 3.4, R.dusk, 0.05)
  end
  local bhx, bhy = arm(im[p.cross and "hand back" or "arm back"], shx + 2 + tw, shy - 0.5, bh, -0.24, p.elbow2)
  if p.gun then gun(im["arm back"], bhx, bhy, p.gun) end
  leg(im["leg back"], hx - 1.5, hy, bf, -0.26)
  leg(im["leg front"], hx + 1, hy, ff, 0)

  do -- coat: torso, then skirt panels that follow the legs with some lag
    local img = im["coat"]
    local wx, wy = pol(hx, hy, up, 3)
    local sw, fl = p.skirt or 0, p.flare or 0
    local hem = hy - 13 + fl
    local fx = L.clamp(ff[1] * 0.42, -6, 9) + hx * 0.4
    local bx = L.clamp(bf[1] * 0.42, -9, 6) + hx * 0.4
    local lo, hi = math.min(fx, bx), math.max(fx, bx)
    local pts = {
      {X(wx - 7), Y(wy + 1)}, {X(wx + 7), Y(wy + 1)}, {X(hi + 7 + sw * 0.3), Y(hem + 2)},
      {X((hi + lo) / 2 + 3 + sw * 0.6), Y(hem + 5)}, {X((hi + lo) / 2 - 2 + sw), Y(hem - 1)}, {X(lo - 7 + sw), Y(hem - 2 + math.abs(sw) * 0.35)},
    }
    L.poly(img, pts, function(x, y, u)
      local fold = math.sin(u * 9.5 + (y - Y(wy)) * 0.06)
      local i = 3 + (u > 0.55 and 1 or 0) + (fold > 0.55 and 1 or fold < -0.6 and -1 or 0)
      if y > Y(hem + 1.5) then i = i - 1 end
      if u < 0.09 then i = 2 end
      return R.coat[L.clamp(i, 1, 6)]
    end)
    local cx, cy = pol(hx, hy, up, 14)
    limb(img, wx, wy, cx, cy, 6.8, 8.4, R.coat, 0, function(t, s, i)
      local strap = (t - 0.5) * 1.5 + s * 0.8
      if math.abs(strap) < 0.17 then return R.rust[L.clamp(i - 1, 1, 4)] end
      if t < 0.1 and s ~= 0 then return R.rust[math.max(1, i - 3)] end
    end)
    local qx, qy = pol(wx, wy, up - 90, 5.5)
    L.rect(img, L.round(X(qx)) - 2, L.round(Y(qy)) - 1, 3, 3, R.steel[5])                 -- buckle
    local ox, oy = pol(wx, wy - 3, up + 90, 2)
    limb(img, ox - 1, oy, ox + 2, oy - 2, 3, 2.8, R.rust, -0.04)                            -- pouch
    limb(img, nx - 3.5, ny - 0.8, nx + 5, ny - 1.4, 4, 3.6, R.red, 0, function(t, s, i)     -- scarf wrap
      if math.abs(t - 0.5 + s * 0.2) < 0.08 then return R.red[math.max(1, i - 1)] end
    end)
  end
  local hd = p.head or {0, 0}
  L.stamp(im["head"], HEAD, HEADKEY, L.round(X(nx + hd[1])) - 8, L.round(Y(ny + hd[2])) - 16)

  if p.blade then
    local bx, by = p.fh[1], p.fh[2]
    local _, _, gx, gy = ik(shx - 1.5, shy, bx, by, 10.5, 10.5, p.elbow or -1)
    blade(im["blade"], gx, gy, p.blade)
  end
  if h then
    local to = im[h.far and "slung" or "hammer"]
    hammer(to, h.x, h.y, h.a, h.face or -1)
    if h.sunk then for y = OY, H - 1 do for x = 0, W - 1 do to:drawPixel(x, y, 0) end end end -- the ground hides the rest
  end
  if p.slung then -- the weapon on the back, grip up; the number says how far it is pulled out
    local x, y = pol(shx, shy, up + 90, 10); x, y = pol(x, y, up, p.slung[2])
    if p.slung[1] == "blade" then blade(im["slung"], x, y, up + 168)
    else x, y = pol(x, y, up + 171, 30); hammer(im["slung"], x, y, up + 171, 1) end
  end
  if sg then
    shotgun(im["shotgun"], sg.x, sg.y, sg.a, sg.open)
    for _, s in ipairs(sg.shells or {}) do shell(im["shotgun"], s[1], s[2], s[3]) end
    if sg.blast then fire(im["fx"], sg.blast[1], sg.blast[2], sg.a, BLAST, { {1, 0, R.glow[1]}, {0.88, 0.4, R.glow[2]}, {0.6, 0, R.steel[6]} }) end
    if sg.smoke then smoke(im["fx"], sg.smoke) end
  end
  if (sg or h and h.b) and not p.cross then limb(im["hand back"], bhx, bhy, bhx + 0.6, bhy, 2.8, 2.8, R.rust, -0.2) end
  if p.bottle then bottle(im["bottle"], im["fx"], bhx, bhy, p.bottle) end
  for _, s in ipairs(p.sparks or {}) do fire(im["fx"], s[1], s[2], s[3], FLAME, { {s[4], 0, R.glow[1]}, {s[4] * 0.8, 0.2, R.glow[2]} }) end
  if p.glint then arc(im["fx"], p.glint[4]); glint(im["fx"], p.glint[1], p.glint[2], p.glint[3]) end
  arm(im["arm front"], shx - 1.5 - tw, shy, fh, 0.04, p.elbow)
  if p.arc then arc(im[h and "swing" or "fx"], p.arc) end
  if p.flash then
    local fx, fy = p.flash[1], p.flash[2]
    for i = 0, 7 do
      local len = (i % 2 == 0) and 9 or 5
      if i == 0 then len = 16 end
      local ex, ey = pol(fx, fy, i * 45, len)
      limb(im["fx"], fx, fy, ex, ey, 2.6, 0.7, {R.glow[1], R.glow[2], R.steel[6]}, 0.3)
    end
  end
  for _, n in ipairs(LAYERS) do if n ~= "fx" and n ~= "head" and n ~= "swing" then L.outline(im[n], INK) end end
  return im
end

-- Poses ----------------------------------------------------------------------
-- hip, lean, ff/bf = front/back foot {x, y, toe angle}, fh/bh = hands, blade = angle, wind = scarf angle.
local function mix(a, b, t)
  if type(a) == "number" and type(b) == "number" then return L.lerp(a, b, t) end
  if type(a) == "table" and type(b) == "table" then
    local o = {}
    for k, v in pairs(a) do o[k] = b[k] ~= nil and mix(v, b[k], t) or v end
    return o
  end
  return t < 0.5 and a or b
end
local function with(base, over)
  local o = {}
  for k, v in pairs(base) do o[k] = v end
  for k, v in pairs(over) do o[k] = v end
  return o
end
local STAND = { hip={-1,27}, lean=7, ff={7,0,0}, bf={-9,0,0}, fh={3,25}, bh={11,29}, blade=203, wind=205, wave=0, skirt=-2 }
local A = {}
local function add(name, ms, frames) A[#A+1] = { name=name, ms=ms, frames=frames } end

do local f = {}
  for i = 0, 5 do
    local b = math.sin(i / 6 * math.pi * 2)
    f[#f+1] = with(STAND, { hip={-1, 26.6 + b * 0.7}, fh={3, 24.6 + b * 1.1}, bh={11, 28.8 + b * 1.2}, head={0, b > 0.5 and 0 or -0.6}, blade=203 + b * 1.5, wave=i / 6, wind=207 })
  end
  add("idle", 150, f)
end
do local f = {}
  for i = 0, 7 do
    local a = i / 8 * math.pi * 2
    local function foot(q)
      local x, s = 16 * math.cos(q), math.sin(q)
      if s >= 0 then return { x, x < -9 and 2 or 0, x < -9 and -28 or x > 11 and 14 or 0 } end
      return { x * 0.95 - 1, -s * 11 + (x < 0 and 3 or 0), x < 0 and -48 or 8 }
    end
    local c = math.cos(a)
    f[#f+1] = { hip={1, 25.5 + math.abs(math.sin(a)) * 2.4}, lean=20, ff=foot(a), bf=foot(a + math.pi),
      fh={0 - c * 8, 27 + math.abs(c) * 1.5}, bh={11 + c * 8, 31 + c * 2}, blade=193 + c * 5, wind=184 + c * 4, wave=i / 8 * 2, skirt=-6 - math.abs(c) * 2, flare=2.5 }
  end
  add("run", 70, f)
end
local RISE = { hip={0,30}, lean=9, ff={8,10,-22}, bf={-8,3,-60}, fh={-5,30}, bh={11,40}, blade=214, wind=244, wave=0.1, skirt=-3, flare=-3 }
local FALL = { hip={0,31}, lean=4, ff={8,5,-14}, bf={-7,10,-34}, fh={-9,43}, bh={13,42}, blade=168, wind=128, wave=0.2, skirt=-3, flare=6 }
add("jump", 80, { RISE, with(RISE, { ff={8,12,-18}, wave=0.5, wind=236 }) })
add("apex", 80, { mix(RISE, FALL, 0.5) })
add("fall", 80, { FALL, with(FALL, { wave=0.7, wind=120, fh={-9,44}, flare=7 }) })
add("land", 70, { { hip={-1,20}, lean=22, ff={10,0,0}, bf={-11,0,0}, fh={2,17}, bh={14,18}, blade=190, wind=160, wave=0.3, skirt=-3, flare=3 },
  with(mix({ hip={-1,20}, lean=22, ff={10,0,0}, bf={-11,0,0}, fh={2,17}, bh={14,18}, blade=190, wind=160, wave=0.3, skirt=-3 }, STAND, 0.55), {}) })
-- Wall is on the facing side.
add("wall", 120, { { hip={1,27}, lean=-7, ff={9,14,70}, bf={6,3,60}, fh={-5,22}, bh={11,46}, blade=230, wind=112, wave=0, skirt=-3, flare=4, head={-1,0} },
  { hip={1,27}, lean=-7, ff={9,13,70}, bf={6,3,60}, fh={-5,22}, bh={11,46}, blade=231, wind=106, wave=0.5, skirt=-3, flare=5, head={-1,0} } })
add("dodge", 54, {
  { hip={3,20}, lean=44, ff={13,0,0}, bf={-13,2,-30}, fh={2,12}, bh={18,16}, blade=184, wind=178, wave=0, skirt=-7, flare=5 },
  { hip={0,13}, lean=66, ff={15,1,5}, bf={-21,3,-50}, fh={2,8}, bh={22,10}, blade=180, wind=176, wave=0.3, skirt=-9, flare=6 },
  { hip={-2,12}, lean=68, ff={16,2,12}, bf={-21,5,-60}, fh={0,8}, bh={22,9}, blade=179, wind=174, wave=0.6, skirt=-10, flare=7 },
  { hip={0,14}, lean=56, ff={14,0,4}, bf={-19,2,-40}, fh={2,10}, bh={18,12}, blade=182, wind=176, wave=0.9, skirt=-8, flare=5 },
  { hip={1,21}, lean=32, ff={12,0,0}, bf={-12,0,-10}, fh={3,18}, bh={15,20}, blade=190, wind=182, wave=0.2, skirt=-5, flare=3 },
})
-- Each attack: 2 windup, 2 active, 2+ recovery frames. Arcs match the hit areas in tuning.ts.
add("attack1", 60, { -- rising-shoulder down cut
  { hip={-3,26}, lean=-3, ff={8,0,0}, bf={-11,0,0}, fh={-15,46}, elbow=1, bh={12,33}, blade=128, wind=200, wave=0, skirt=0 },
  { hip={-3,25}, lean=-8, ff={9,2,12}, bf={-11,0,0}, fh={-17,48}, elbow=1, bh={13,34}, blade=112, wind=204, wave=0.2, skirt=1 },
  { hip={5,24}, lean=20, ff={16,0,0}, bf={-13,0,-16}, fh={22,34}, bh={-1,28}, blade=8, wind=176, wave=0.4, skirt=-7, flare=2, arc={10,30,53,112,-22,16,0,0.72} },
  { hip={6,23}, lean=24, ff={17,0,0}, bf={-13,0,-20}, fh={21,24}, bh={-2,28}, blade=-22, wind=172, wave=0.6, skirt=-8, flare=3, arc={10,30,54,84,-34,11,0.45,0.72} },
  { hip={5,24}, lean=18, ff={15,0,0}, bf={-12,0,-10}, fh={18,19}, bh={2,28}, blade=-26, wind=186, wave=0.8, skirt=-5 },
  { hip={2,25}, lean=12, ff={11,0,0}, bf={-10,0,0}, fh={14,19}, bh={6,28}, blade=-25, wind=198, wave=0, skirt=-3 },
})
add("attack2", 60, { -- backhand rising cut
  { hip={3,24}, lean=20, ff={13,0,0}, bf={-11,0,0}, fh={9,20}, bh={8,28}, blade=-30, wind=196, wave=0, skirt=-3 },
  { hip={2,23}, lean=24, ff={13,0,0}, bf={-11,0,0}, fh={-11,20}, bh={10,29}, blade=203, wind=192, wave=0.2, skirt=-2 },
  { hip={7,25}, lean=10, ff={18,0,0}, bf={-12,0,-20}, fh={24,37}, bh={-3,32}, blade=16, wind=184, wave=0.4, skirt=-8, flare=2, arc={12,31,55,-78,38,16,0,0.74} },
  { hip={7,26}, lean=2, ff={18,0,0}, bf={-12,0,-20}, fh={18,50}, bh={-4,31}, blade=58, wind=188, wave=0.6, skirt=-8, flare=2, arc={12,31,56,-42,62,11,0.45,0.74} },
  { hip={6,26}, lean=1, ff={16,0,0}, bf={-11,0,-10}, fh={11,53}, bh={-1,30}, blade=82, wind=196, wave=0.8, skirt=-5 },
  { hip={3,26}, lean=4, ff={12,0,0}, bf={-10,0,0}, fh={4,49}, bh={5,29}, blade=106, wind=200, wave=0, skirt=-3 },
})
add("attack3", 65, { -- two-handed overhead finisher
  { hip={-2,27}, lean=-8, ff={9,3,14}, bf={-11,0,0}, fh={-13,54}, elbow=1, bh={-4,58}, blade=112, wind=206, wave=0, skirt=1 },
  { hip={-3,29}, lean=-16, ff={12,8,18}, bf={-10,0,-14}, fh={-19,55}, elbow=1, bh={-10,60}, blade=148, wind=214, wave=0.2, skirt=2 },
  { hip={9,22}, lean=30, ff={22,0,0}, bf={-13,0,-28}, fh={27,31}, bh={23,33}, blade=4, wind=162, wave=0.4, skirt=-10, flare=4, arc={11,32,66,138,-30,24,0,0.78} },
  { hip={10,19}, lean=38, ff={23,0,0}, bf={-13,0,-30}, fh={26,17}, bh={22,19}, blade=-16, wind=158, wave=0.6, skirt=-11, flare=5, arc={11,31,67,100,-38,17,0.42,0.78} },
  { hip={10,19}, lean=38, ff={23,0,0}, bf={-13,0,-26}, fh={25,15}, bh={21,17}, blade=-18, wind=174, wave=0.8, skirt=-8, flare=2 },
  { hip={8,21}, lean=28, ff={20,0,0}, bf={-12,0,-12}, fh={21,17}, bh={18,21}, blade=-24, wind=190, wave=0, skirt=-5 },
  { hip={3,24}, lean=14, ff={13,0,0}, bf={-10,0,0}, fh={13,20}, bh={14,25}, blade=-25, wind=200, wave=0.2, skirt=-3 },
})
add("shoot", 60, {
  with(STAND, { hip={-3,26}, lean=-4, bh={21,36}, gun=5, wind=196, flash={43,39} }),
  with(STAND, { hip={-3,26}, lean=-7, bh={19,40}, gun=18, wind=190, wave=0.3 }),
  with(STAND, { hip={-2,26}, lean=2, bh={20,35}, gun=2, wind=200, wave=0.6 }),
})
add("plunge", 60, { -- straight down, blade first
  { hip={0,34}, lean=16, ff={7,17,-30}, bf={-3,20,-50}, fh={7,24}, bh={9,28}, blade=-82, wind=96, wave=0.2, skirt=-1, flare=8 },
  { hip={0,34}, lean=16, ff={7,18,-30}, bf={-3,21,-50}, fh={7,23}, bh={9,27}, blade=-84, wind=84, wave=0.7, skirt=-1, flare=9 },
})
add("hurt", 120, {
  { hip={-3,25}, lean=-20, ff={10,2,16}, bf={-8,0,0}, fh={-12,33}, bh={8,42}, blade=218, wind=30, wave=0, skirt=3, flare=3, head={1,-1} },
  { hip={-3,25}, lean=-12, ff={9,0,0}, bf={-9,0,0}, fh={-9,29}, bh={9,35}, blade=214, wind=60, wave=0.4, skirt=2, head={1,-1} },
})
do
  local K = { hip={-3,17}, lean=14, ff={9,0,0}, bf={-14,2,-60}, fh={4,8}, bh={11,17}, blade=-14, wind=232, wave=0, skirt=-2, flare=5, head={1,-2} }
  local D = { hip={-6,6}, lean=84, ff={-19,1,-30}, bf={-24,2,-50}, fh={20,3}, bh={24,3}, blade=-2, wind=170, wave=0.3, skirt=-6, flare=10, head={2,-1} }
  add("death", 110, {
    { hip={-3,26}, lean=-18, ff={10,2,14}, bf={-8,0,0}, fh={-10,34}, bh={9,40}, blade=216, wind=40, wave=0, skirt=2, head={1,-1} },
    { hip={-3,23}, lean=-4, ff={10,0,0}, bf={-10,0,0}, fh={-2,20}, bh={10,28}, blade=203, wind=90, wave=0.3, skirt=0, head={1,-1} },
    K, with(K, { lean=20, wave=0.4, head={1,-3} }), with(K, { lean=26, hip={-3,16}, bh={13,10}, wave=0.7, head={1,-3} }),
    mix(K, D, 0.55), D, with(D, { wave=0.6, wind=176, hip={-6,5.4} }),
  })
end


-- Moves of both sheets: the shotgun from the hip, a throw with the free arm, and changing weapons. hold(i, pose) puts the melee weapon into frame i of the throw.
local function extras(name, hold)
  local base = with(STAND, { blade=false, ff={9,0,0}, bf={-12,0,0}, slung={name,9} })
  add("shoot2", 64, {
    with(base, { hip={-4,25}, lean=-6, wind=172, wave=0, skirt=0, fh={2,27}, bh={12,28}, sg={ x=4, y=29, a=4, blast={26,32} } }),
    with(base, { hip={-8,23}, lean=-18, ff={10,3,20}, wind=36, wave=0.2, skirt=6, flare=3, head={-1,0}, fh={-5,31}, bh={4,37}, sg={ x=-3, y=33, a=38, smoke={{18,51,4.6},{23,55,3.8},{19,57,3},{27,59,2.4},{14,55,2.2}} } }),
    with(base, { hip={-4,24}, lean=-3, wind=118, wave=0.4, skirt=3, flare=1, fh={1,29}, bh={12,23}, sg={ x=3, y=31, a=24, open=56, shells={{9,45,70},{16,49,20}}, smoke={{26,60,3},{30,62,2.2},{22,58,1.8}} } }),
    with(base, { hip={-3,24}, lean=4, wind=158, wave=0.6, skirt=0, fh={1,30}, bh={12,31}, sg={ x=3, y=32, a=14, shells={{17,55,170},{27,46,300}} } }),
    with(base, { hip={-2,26}, lean=6, wind=196, wave=0.8, skirt=-2, fh={2,27}, bh={12,25}, sg={ x=4, y=29, a=-13 } }), -- the game also uses this one to take aim
  })
  add("throw", 60, {
    with(STAND, hold(1, { hip={-4,26}, lean=-17, ff={9,4,22}, bf={-9,0,0}, bh={-25,46}, elbow2=1, twist=-3, bottle=118, wind=214, wave=0, skirt=2 })),
    with(STAND, hold(2, { hip={3,26}, lean=17, ff={14,0,0}, bf={-11,3,-20}, bh={28,54}, elbow2=1, twist=4, wind=190, wave=0.3, skirt=-6, sparks={{-13,61,160,0.6},{0,69,180,0.8},{16,69,200,1}} })),
    with(STAND, hold(3, { hip={5,24}, lean=28, ff={16,0,0}, bf={-12,4,-38}, bh={28,20}, twist=3, wind=164, wave=0.5, skirt=-8, flare=2 })),
    with(STAND, hold(4, { hip={2,26}, lean=13, ff={12,0,0}, bf={-10,1,-6}, bh={18,24}, wind=182, wave=0.8, skirt=-4 })),
  })
  add("swap", 60, {
    with(STAND, { blade=false, hip={-1,25}, lean=6, fh={-9,56}, elbow=1, bh={13,31}, slung={name,14}, wind=216, wave=0 }),
    with(STAND, { blade=false, hip={-2,25}, lean=-5, fh={-14,48}, elbow=1, bh={15,35}, slung={name,7}, wind=196, wave=0.3 }),
    with(STAND, { blade=false, hip={1,26}, lean=11, fh={18,46}, bh={7,27}, wind=176, wave=0.6, skirt=-4, glint={21,51,6,{4,44,21,150,28,5,0,0.9}} }),
  })
end
extras("blade", function(i, o) return with({ fh=({{0,25},{-3,25},{0,21},{2,24}})[i], blade=({205,196,188,198})[i] }, o) end)
local BLADE = A

-- With the hammer --------------------------------------------------------------
-- ham = { x, y = middle of the head, a = where the pipe points, f and b = how far from there the front and the back hand hold it,
-- face = side of the striking plate, far = behind the body, sunk = stuck in the ground }. cross = the back arm reaches across the chest.
A = {}
-- The head standing on the ground at x.
local function ground(x, a, f, b, face)
  local low, s, c = 99, math.sin(rad(a)), math.cos(rad(a)) * (face or -1)
  for _, q in ipairs{ {8.6,12.4}, {7.6,13.4}, {8.4,-11}, {5.4,-13.4} } do low = math.min(low, q[2] * c - q[1] * math.abs(s)) end
  return { x=x, y=-low, a=a, f=f, b=b, face=face }
end
-- The head hanging from a hand at (x, y), f px away.
local function hang(x, y, a, f, b) local hx, hy = pol(x, y, a, f); return { x=hx, y=hy, a=a, f=f, b=b } end
local HSTAND = with(STAND, { blade=false, hip={-1,26}, lean=9, ham=ground(-36, 196, 37, 45) })
do local f = {}
  for i = 0, 5 do -- the hammer stands still, he breathes
    local b = math.sin(i / 6 * math.pi * 2)
    f[#f+1] = with(HSTAND, { hip={-1, 25.8 + b * 0.8}, lean=9 - b, head={0, b > 0.5 and 0 or -0.6}, wave=i / 6, wind=207 })
  end
  add("idle", 150, f)
end
do local f = {}
  for i = 0, 7 do
    local a = i / 8 * math.pi * 2
    local function foot(q)
      local x, s = 15 * math.cos(q), math.sin(q)
      if s >= 0 then return { x, x < -9 and 3 or 0, x < -9 and -28 or x > 11 and 14 or 0 } end
      return { x * 0.95 - 1, -s * 9 + (x < 0 and 3 or 0), x < 0 and -48 or 8 }
    end
    local c, rise = math.cos(a), math.abs(math.sin(a)) * 2.4
    f[#f+1] = { hip={1, 24.6 + rise}, lean=17, ff=foot(a), bf=foot(a + math.pi), bh={11 + c * 8, 31 + c * 2},
      ham=hang(15, 41 + rise, 153 + 5 * math.sin(2 * a), 38), wind=192 + c * 4, wave=i / 8 * 2, skirt=-6 - math.abs(c) * 2, flare=2.5 }
  end
  add("run", 70, f)
end
local HRISE = with(RISE, { blade=false, ham=hang(-9, 28, 220, 35), bh={13,44} })
local HFALL = with(FALL, { blade=false, ham=hang(-18, 37, 173, 36), bh={15,41} })
add("jump", 80, { HRISE, with(HRISE, { ff={8,12,-18}, wave=0.5, wind=236, ham=hang(-10, 28, 216, 35) }) })
add("apex", 80, { mix(HRISE, HFALL, 0.5) })
add("fall", 80, { HFALL, with(HFALL, { wave=0.7, wind=120, flare=7, ham=hang(-18, 38, 169, 36) }) })
local HLAND = { hip={-1,18}, lean=26, ff={11,0,0}, bf={-12,0,0}, bh={15,15}, ham=ground(-36, 187, 36), wind=160, wave=0.3, skirt=-3, flare=3 }
add("land", 70, { HLAND, mix(HLAND, HSTAND, 0.5) })
local HWALL = { hip={1,27}, lean=-7, ff={9,14,70}, bf={6,3,60}, bh={11,46}, ham=hang(-9, 25, 232, 26), wind=112, wave=0, skirt=-3, flare=4, head={-1,0} }
add("wall", 120, { HWALL, with(HWALL, { ff={9,13,70}, ham=hang(-9, 25, 235, 26), wind=106, wave=0.5, flare=5 }) })
add("dodge", 54, {
  { hip={3,20}, lean=44, ff={13,0,0}, bf={-15,3,-30}, bh={18,16}, ham=ground(-38, 189, 36), wind=178, wave=0, skirt=-7, flare=5 },
  { hip={0,13}, lean=66, ff={15,1,5}, bf={-25,5,-50}, bh={22,10}, ham=ground(-42, 182, 38), wind=176, wave=0.3, skirt=-9, flare=6 },
  { hip={-2,12}, lean=68, ff={16,2,12}, bf={-27,5,-60}, bh={22,9}, ham=ground(-46, 181, 38), wind=174, wave=0.6, skirt=-10, flare=7 },
  { hip={0,14}, lean=56, ff={14,0,4}, bf={-23,4,-40}, bh={18,12}, ham=ground(-44, 183, 38), wind=176, wave=0.9, skirt=-8, flare=5 },
  { hip={1,21}, lean=32, ff={12,0,0}, bf={-13,1,-10}, bh={15,20}, ham=ground(-39, 189, 37), wind=182, wave=0.2, skirt=-5, flare=3 },
})
-- Each attack: 3 windup, 2 active, 3 recovery frames.
add("attack1", 60, { -- a wide flat swing that carries him right round
  { hip={-3,25}, lean=-4, ff={9,0,0}, bf={-11,0,0}, ham=ground(-42, 191, 35, 43), cross=true, twist=3, wind=204, wave=0, skirt=1 },
  { hip={-6,23}, lean=-13, ff={10,2,14}, bf={-13,0,0}, ham=ground(-52, 187, 33, 42), cross=true, twist=5, wind=210, wave=0.2, skirt=3 },
  { hip={-9,21}, lean=-22, ff={11,4,24}, bf={-15,0,0}, ham=ground(-60, 184, 32, 45), cross=true, twist=6, wind=216, wave=0.4, skirt=5 },
  { hip={3,24}, lean=12, ff={17,0,0}, bf={-14,3,-22}, ham={ x=53, y=35, a=1, f=29, b=37, face=1 }, twist=-4, wind=168, wave=0.4, skirt=-9, flare=3, arc={3,39,59,192,352,50,0,0.36} },
  { hip={5,25}, lean=4, ff={18,0,0}, bf={-12,4,-36}, ham={ x=47, y=45, a=22, f=28, b=36, face=1 }, twist=-6, wind=156, wave=0.6, skirt=-10, flare=4, arc={3,40,61,240,392,36,0.4,0.36} },
  { hip={4,26}, lean=-6, ff={17,0,0}, bf={-5,5,-44}, ham={ x=28, y=56, a=50, f=23, b=31, face=1, far=true }, twist=-6, wind=140, wave=0.8, skirt=-6, flare=3 },
  { hip={-2,25}, lean=-12, ff={12,5,26}, bf={-11,0,0}, ham={ x=-33, y=46, a=176, f=41, b=46, far=true }, twist=-5, wind=40, wave=0, skirt=5, flare=3 },
  { hip={-3,22}, lean=6, ff={9,0,0}, bf={-13,0,0}, ham=ground(-39, 192, 35, 43), wind=150, wave=0.3, skirt=3 },
})
add("attack2", 65, { -- over the head and down
  { hip={-3,23}, lean=2, ff={9,0,0}, bf={-12,0,0}, ham={ x=-36, y=30, a=172, f=30, b=42 }, wind=204, wave=0, skirt=1 },
  { hip={-3,27}, lean=-9, ff={9,0,0}, bf={-10,0,0}, ham={ x=-35, y=64, a=152, f=30, b=41 }, elbow=1, elbow2=1, wind=210, wave=0.2, skirt=2 },
  { hip={-2,31}, lean=-17, ff={8,3,-24}, bf={-8,3,-30}, ham={ x=-33, y=77, a=160, f=23, b=32 }, elbow=1, elbow2=1, wind=222, wave=0.4, skirt=3 },
  { hip={8,19}, lean=46, ff={21,0,0}, bf={-14,4,-30}, ham={ x=51, y=11.4, a=0, f=32, b=41, sunk=true }, wind=150, wave=0.4, skirt=-10, flare=5, arc={10,28,52,140,-8,25,0,1.14} },
  { hip={8,17}, lean=54, ff={21,0,0}, bf={-14,4,-32}, ham={ x=51, y=10.4, a=0, f=32, b=41, sunk=true }, wind=124, wave=0.6, skirt=-11, flare=6, arc={10,27,53,97,-10,19,0.36,1.14} },
  { hip={7,18}, lean=48, ff={21,0,0}, bf={-13,3,-20}, ham={ x=51, y=10.4, a=0, f=33, b=42, sunk=true }, wind=172, wave=0.8, skirt=-7, flare=3 },
  { hip={5,16}, lean=-15, ff={21,0,8}, bf={-16,0,0}, ham={ x=51, y=10.4, a=-3, f=41, b=47, sunk=true }, wind=212, wave=0, skirt=3, head={-1,0} },
  { hip={-3,24}, lean=-16, ff={12,4,22}, bf={-12,0,0}, ham={ x=34, y=38, a=20, f=31, b=40 }, wind=160, wave=0.3, skirt=4 },
})
add("shoot", 60, {
  with(HSTAND, { hip={-3,26}, lean=-4, ham=ground(-36, 196, 35), bh={21,36}, gun=5, wind=196, flash={43,39} }),
  with(HSTAND, { hip={-3,26}, lean=-7, ham=ground(-36, 196, 34), bh={19,40}, gun=18, wind=190, wave=0.3 }),
  with(HSTAND, { hip={-2,26}, lean=2, ham=ground(-36, 196, 36), bh={20,35}, gun=2, wind=200, wave=0.6 }),
})
add("plunge", 60, { -- straight down, head of the hammer first
  { hip={0,35}, lean=14, ff={6,19,-30}, bf={-4,22,-50}, ham={ x=5, y=1, a=271, f=26, b=35 }, wind=96, wave=0.2, skirt=-1, flare=8 },
  { hip={0,35}, lean=14, ff={6,20,-30}, bf={-4,23,-50}, ham={ x=5, y=1, a=270, f=26, b=35 }, wind=84, wave=0.7, skirt=-1, flare=9 },
})
add("hurt", 120, {
  { hip={-3,25}, lean=-20, ff={10,2,16}, bf={-8,0,0}, bh={8,42}, ham=ground(-41, 200, 35), wind=30, wave=0, skirt=3, flare=3, head={1,-1} },
  { hip={-3,25}, lean=-12, ff={9,0,0}, bf={-9,0,0}, bh={9,35}, ham=ground(-40, 198, 36), wind=60, wave=0.4, skirt=2, head={1,-1} },
})
do -- he holds on to the hammer, and goes down with it
  local K = { hip={-3,17}, lean=14, ff={9,0,0}, bf={-14,4,-60}, ham=ground(38, -18, 34, 27), wind=232, wave=0, skirt=-2, flare=5, head={1,-2} }
  local D = { hip={-6,7.4}, lean=84, ff={-31.5,2,-24}, bf={-33.5,4,-40}, ham=ground(45, 7, 27, 21), wind=170, wave=0.3, skirt=-6, flare=10, head={2,-1} }
  add("death", 110, {
    { hip={-3,26}, lean=-18, ff={10,2,14}, bf={-8,0,0}, ham=ground(40, -26, 38, 31), wind=40, wave=0, skirt=2, head={1,-1} },
    { hip={-3,23}, lean=-4, ff={10,0,0}, bf={-10,0,0}, ham=ground(39, -24, 36, 29), wind=90, wave=0.3, skirt=0, head={1,-1} },
    K, with(K, { lean=20, wave=0.4, head={1,-3} }), with(K, { lean=26, hip={-3,16}, ham=ground(38, -14, 34, 27), wave=0.7, head={1,-3} }),
    with(K, { hip={-2,17.4}, lean=54, ff={-9,3,-60}, bf={-15,4,-60}, ham=ground(41, -5, 29, 23), wind=214, wave=0.9, skirt=-4, flare=7, head={1,-3} }), D, with(D, { wave=0.6, wind=176, hip={-6,7} }),
  })
end
extras("hammer", function(i, o) return with({ blade=false, ham=ground(-36, 196, ({33,38,42,38})[i]) }, o) end)

-- Build ------------------------------------------------------------------------
local function build(name, anims)
  if ONLY and ONLY ~= "" and ONLY ~= name then return end
  local spr = Sprite(W, H, ColorMode.RGB)
  spr:setPalette(L.palette)
  local layers = {}
  for i, n in ipairs(LAYERS) do layers[n] = i == 1 and spr.layers[1] or spr:newLayer(); layers[n].name = n end
  local only, n, ranges = app.params.anim, 0, {} -- anim=run,jump draws just those, for previews
  for _, anim in ipairs(anims) do
    if not only or only == "" or (","..only..","):find(","..anim.name..",", 1, true) then
      local first = n + 1
      for _, pose in ipairs(anim.frames) do
        n = n + 1
        if n > #spr.frames then spr:newEmptyFrame() end
        spr.frames[n].duration = anim.ms / 1000
        for ln, img in pairs(draw(pose)) do if not img:isEmpty() then spr:newCel(layers[ln], n, img, Point(0, 0)) end end
      end
      ranges[#ranges+1] = { anim.name, first, n }
    end
  end
  for _, l in pairs(layers) do if #l.cels == 0 then spr:deleteLayer(l) end end -- such as the other sheet's weapon
  -- Tags last: appending frames would stretch any tag that already touches the end.
  for _, r in ipairs(ranges) do spr:newTag(r[2], r[3]).name = r[1] end
  spr:saveAs(app.params.out or (ROOT .. "/art/" .. name .. ".aseprite"))
  spr:close()
  print(name .. ": " .. n .. " frames, " .. L.count .. " colours")
end
build("hero", BLADE)
build("hero-hammer", A)
