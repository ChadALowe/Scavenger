-- pieces: hero
-- Builds art/hero.aseprite: a posed rig drawn at native resolution, one layer per body part.
-- NOTE: running this again overwrites hand edits made in hero.aseprite.
local ROOT = app.params.root
local L = dofile(ROOT .. "/art/scripts/lib.lua")
local R, INK = L.ramp, L.INK
local W, H, OX, OY = 176, 112, 80, 100 -- feet stand at (OX, OY)
local LAYERS = {"scarf","pack","arm back","leg back","leg front","coat","head","blade","arm front","fx"}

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
  local bhx, bhy = arm(im["arm back"], shx + 2, shy - 0.5, p.bh, -0.24)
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
  arm(im["arm front"], shx - 1.5, shy, p.fh, 0.04, p.elbow)
  if p.arc then arc(im["fx"], p.arc) end
  if p.flash then
    local fx, fy = p.flash[1], p.flash[2]
    for i = 0, 7 do
      local len = (i % 2 == 0) and 9 or 5
      if i == 0 then len = 16 end
      local ex, ey = pol(fx, fy, i * 45, len)
      limb(im["fx"], fx, fy, ex, ey, 2.6, 0.7, {R.glow[1], R.glow[2], R.steel[6]}, 0.3)
    end
  end
  for _, n in ipairs(LAYERS) do if n ~= "fx" and n ~= "head" then L.outline(im[n], INK) end end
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

-- Build ------------------------------------------------------------------------
local spr = Sprite(W, H, ColorMode.RGB)
spr:setPalette(L.palette)
local layers = {}
for i, n in ipairs(LAYERS) do layers[n] = i == 1 and spr.layers[1] or spr:newLayer(); layers[n].name = n end
local only, n, ranges = app.params.anim, 0, {} -- anim=run,jump draws just those, for previews
for _, anim in ipairs(A) do
  if not only or only == "" or (","..only..","):find(","..anim.name..",", 1, true) then
    local first = n + 1
    for _, pose in ipairs(anim.frames) do
      n = n + 1
      if n > #spr.frames then spr:newEmptyFrame() end
      spr.frames[n].duration = anim.ms / 1000
      for name, img in pairs(draw(pose)) do if not img:isEmpty() then spr:newCel(layers[name], n, img, Point(0, 0)) end end
    end
    ranges[#ranges+1] = { anim.name, first, n }
  end
end
-- Tags last: appending frames would stretch any tag that already touches the end.
for _, r in ipairs(ranges) do spr:newTag(r[2], r[3]).name = r[1] end
spr:saveAs(app.params.out or (app.params.root .. "/art/hero.aseprite"))
print(n .. " frames, " .. L.count .. " colours")
