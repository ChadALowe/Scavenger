-- Draws the on-screen controls for phones ("touch": thumb stick, round buttons, their icons, the turn-your-phone pictures) and the app icon ("icon").
-- pieces: touch icon
local ROOT, ONLY = app.params.root, app.params.only
local L = dofile(ROOT .. "/art/scripts/lib.lua")
local R, INK = L.ramp, L.INK
local ST, SE, RU, TE, CO, RE, MO, GL, DU = R.stone, R.steel, R.rust, R.teal, R.coat, R.red, R.moss, R.glow, R.dusk
local function a(c, alpha) return app.pixelColor.rgba(app.pixelColor.rgbaR(c), app.pixelColor.rgbaG(c), app.pixelColor.rgbaB(c), alpha) end

-- A sheet that fills itself up from left to right. draw(img) paints one picture, which is then named.
local function sheet(name, W, H)
  local s = {img = Image(W, H, ColorMode.RGB), slices = {}, x = 1, y = 1, row = 0}
  function s.add(id, w, h, draw)
    if s.x + w + 1 > W then s.x = 1; s.y = s.y + s.row + 1; s.row = 0 end
    assert(s.y + h <= H, name .. " sheet is full at " .. id)
    local im = Image(w, h, ColorMode.RGB)
    draw(im)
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
-- Every pixel of an image as (x, y, distance from the middle, direction x, direction y).
local function each(im, fn)
  local cx, cy = im.width / 2, im.height / 2
  for y = 0, im.height - 1 do for x = 0, im.width - 1 do
    local dx, dy = x + 0.5 - cx, y + 0.5 - cy
    local d = math.sqrt(dx * dx + dy * dy)
    fn(x, y, d, dx / math.max(d, 0.01), dy / math.max(d, 0.01), dx, dy)
  end end
end
local function lit(nx, ny) return -nx * 0.45 - ny * 0.89 end -- 1 where the light falls, -1 in the shade

-- Porthole: a worn steel ring with bolts around dark glass. on = under a thumb.
local function port(im, o)
  local rad, w, on = im.width / 2 - 1, o.rim, o.on
  local ra = on and 225 or 165
  each(im, function(x, y, d, nx, ny, dx, dy)
    local l = lit(nx, ny)
    if d <= rad and d > rad - 1 then L.px(im, x, y, a(INK, on and 175 or 125))
    elseif d <= rad - 1 and d > rad - 1 - w then
      local t = (rad - 1 - d) / w -- 0 outside, 1 inside
      local v = t < 0.34 and 4 + l * 1.5 or t > 0.7 and 3 - l * 1.4 or 3.5 + l * 0.5
      local i = L.clamp(L.round(v + (on and 1 or 0)), 2, 6)
      local c = SE[i]
      local n = L.noise(x, y, 6, o.salt) * 0.7 + L.noise(x, y, 2.5, o.salt + 1) * 0.3
      if n > 0.72 and i < 5 then c = RU[n > 0.8 and 4 or 3] elseif n < 0.2 then c = SE[math.max(2, i - 1)] end
      L.px(im, x, y, a(c, ra))
    elseif d <= rad - 1 - w then
      local r = rad - 1 - w
      if d > r - 1 then L.px(im, x, y, on and a(TE[5], 215) or a(INK, 150))
      elseif on then
        local e = d / r
        L.px(im, x, y, a(TE[4], math.floor(78 + 100 * math.floor(e * e * 9) / 8))) -- soft, strongest along the ring
      else
        local far = math.sqrt((dx - r * 0.16) ^ 2 + (dy - r * 0.26) ^ 2)
        local c, al = ST[1], 100
        if far > r * 0.99 and d < r - 2 then c, al = SE[4], 96 -- light caught on the upper edge
        elseif d > r - 2.2 and l < -0.55 then c, al = TE[4], 110 end -- and a thin line of it below
        L.px(im, x, y, a(c, al))
      end
    end
  end)
  for i = 1, o.bolts do
    local t = (i - 0.5) / o.bolts * math.pi * 2 + (o.turn or 0)
    local m = rad - 1 - w / 2 - 0.2
    local bx, by = math.floor(im.width / 2 + math.cos(t) * m), math.floor(im.height / 2 + math.sin(t) * m)
    for y = -2, 2 do for x = -2, 2 do local q = x * x + y * y
      if q < 7 and (q > 2 or false) then L.px(im, bx + x, by + y, a(q > 4.5 and SE[2] or SE[3], ra)) end end end
    for y = -1, 1 do for x = -1, 1 do L.px(im, bx + x, by + y, a(x + y < 0 and SE[on and 6 or 5] or x + y > 0 and SE[2] or SE[4], ra + 20)) end end
  end
end

-- Thumb stick -------------------------------------------------------------------------------------------------------------
local DIRS = {left = {-1, 0}, right = {1, 0}, down = {0, 1}}
local function arrow(im, dir, hi, mid, lo, alpha)
  local vx, vy = table.unpack(DIRS[dir])
  local c = im.width / 2
  local function at(u, v) return {c + vx * u - vy * v, c + vy * u + vx * v} end
  local p = {at(28, -8), at(38, 0), at(28, 8), at(30.5, 0)}
  L.poly(im, p, function(x, y)
    local dx, dy = x + 0.5 - c, y + 0.5 - c
    local v = -dx * vy + dy * vx
    local top = vy == 0 and dy or dx
    return a(top < -1 and hi or top > 1 and lo or mid, alpha) end)
end
local function pad(im, on)
  port(im, {rim = 4, bolts = 4, salt = 11, on = false})
  local g = on and 210 or 150
  each(im, function(x, y, d, nx, ny)
    local l = lit(nx, ny)
    if on and d > 39 and d <= 40 then L.px(im, x, y, a(TE[5], 190)) end
    if on and d > 40 and d <= 44 then local c = L.at(im, x, y); L.px(im, x, y, a(c, 220)) end
    if on and d > 43 and d <= 44 then L.px(im, x, y, a(SE[l > 0 and 6 or 5], 220)) end
    -- the socket the knob sits in
    if d <= 21 then L.px(im, x, y, a(INK, on and 125 or 112)) end
    if d > 20 and d <= 21 then L.px(im, x, y, a(l > 0 and INK or SE[4], g)) end
    if d > 21 and d <= 22 then L.px(im, x, y, a(l > 0 and SE[3] or SE[2], g)) end
  end)
  -- a scratched mark at every 1/16 turn between the arrows
  for i = 0, 15 do if i % 4 ~= 0 or i == 12 then
    local t = i / 16 * math.pi * 2
    for r = 35, i % 2 == 0 and 38 or 37 do L.px(im, 46 + math.cos(t) * r, 46 + math.sin(t) * r, a(SE[4], on and 190 or 130)) end
  end end
  for k in pairs(DIRS) do arrow(im, k, SE[6], SE[5], SE[4], on and 225 or 180) end
end
local function padlit(im, dir)
  local v = DIRS[dir]
  each(im, function(x, y, d, nx, ny)
    local c = nx * v[1] + ny * v[2]
    if c > 0.72 then
      if d > 22 and d <= 39 then local e = (d - 22) / 17; L.px(im, x, y, a(TE[4], e > 0.66 and 150 or e > 0.33 and 105 or 60)) end
      if d > 39 and d <= 40 then L.px(im, x, y, a(TE[6], 230)) end
      if d > 40 and d <= 44 then L.px(im, x, y, a(TE[d > 43 and 6 or 5], 170)) end
    end
  end)
  local big = Image(im.width, im.height, ColorMode.RGB)
  arrow(big, dir, SE[6], SE[6], TE[6], 255)
  L.outline(big, a(TE[2], 230))
  each(big, function(x, y) if L.solid(big, x, y) then L.px(im, x, y, L.at(big, x, y)) end end)
end
-- The knob is the game's own gear.
local function knob(im, on)
  local ra = on and 235 or 180
  each(im, function(x, y, d, nx, ny)
    local t, l = math.atan(ny, nx), lit(nx, ny)
    local tooth = math.cos(t * 10) > -0.15
    local edge = tooth and 18 or 15.6
    if d <= edge then
      local i
      if d > edge - 1.2 then i = 4 + l * 1.6 elseif d > 11.5 then i = 3.6 + l * 0.5 elseif d > 10 then i = 3 - l * 1.5 end
      if i then
        local n = L.noise(x, y, 5, 23)
        i = L.clamp(L.round(i + (on and 1 or 0)), 2, 6)
        L.px(im, x, y, a((n > 0.74 and i < 5) and RU[4] or SE[i], ra))
      elseif d > 9 then L.px(im, x, y, on and a(TE[6], 230) or a(INK, 190))
      else -- hollow for the thumb
        L.px(im, x, y, on and a(TE[5], math.floor(110 + 14 * math.floor(d))) or a(l * d > 3.5 and ST[1] or l * d < -4.5 and ST[4] or ST[2], 165))
      end
    end
  end)
  L.outline(im, a(INK, on and 190 or 140))
end

-- Icons -------------------------------------------------------------------------------------------------------------------
local function icon(draw) return function(im)
  draw(im)
  each(im, function(x, y) if L.solid(im, x, y) then L.px(im, x, y, a(L.at(im, x, y), 232)) end end)
  L.outline(im, a(INK, 155))
end end
-- Local coordinates along a direction (degrees, up is positive): u along, v to the left of it.
local function along(im, x0, y0, deg, fn)
  local ca, sa = math.cos(math.rad(deg)), math.sin(math.rad(deg))
  each(im, function(x, y) local px, py = x + 0.5 - x0, y0 - y - 0.5; local c = fn(px * ca + py * sa, -px * sa + py * ca); if c then L.px(im, x, y, c) end end)
end
local function jump(im) -- a forged arrowhead leaving the ground, two plates of the shaft still behind it
  L.poly(im, {{16,1.5},{28,13.5},{28,18},{16,10.5},{4,18},{4,13.5}}, function(x, y) return x < 16 and SE[6] or SE[5] end)
  L.poly(im, {{16,10.5},{28,18},{28,19.5},{16,12.5},{4,19.5},{4,18}}, function(x) return x < 16 and SE[4] or SE[3] end)
  L.poly(im, {{16,14},{23,18.4},{23,22.4},{16,18},{9,22.4},{9,18.4}}, function(x, y) return x < 16 and TE[6] or TE[5] end)
  L.rect(im, 3, 28, 7, 2, SE[4]); L.rect(im, 3, 28, 7, 1, SE[6]); L.rect(im, 22, 28, 7, 2, SE[4]); L.rect(im, 22, 28, 7, 1, SE[5]); L.rect(im, 12, 26, 8, 2, SE[4]); L.rect(im, 12, 26, 8, 1, SE[6])
end
local function attack(im) -- the hero's blade, and the cut it leaves in the air
  each(im, function(x, y)
    local px, py = x + 0.5 - 3, 29 - y - 0.5
    local d, g = math.sqrt(px * px + py * py), math.deg(math.atan(py, px))
    for _, k in ipairs{{27, 2, 40, 4.6}, {19.5, 6, 36, 3}} do -- radius, tail, head, width
      local t = (g - k[2]) / (k[3] - k[2])
      if t > 0 and t < 1 then local w = k[4] * t ^ 0.6
        if d < k[1] and d > k[1] - w then L.px(im, x, y, k[1] - d < w * 0.45 and TE[6] or TE[5]) end end
    end
  end)
  local b = Image(32, 32, ColorMode.RGB)
  along(b, 4.4, 27.6, 46, function(u, v)
    if u > -1.5 and u < 7 and math.abs(v) < 1.5 then return v > 0 and RU[5] or RU[3] end
    if u >= 7 and u < 9 and math.abs(v) < 4.6 then return v > 0 and SE[5] or SE[4] end
    if u >= 9 and u < 34 then local top, bot = u > 28 and 2.4 - (u - 28) * 0.42 or 2.4, u > 26 and -3.2 + (u - 26) * 0.38 or -3.2
      if math.floor(u) == 16 or math.floor(u) == 23 then bot = bot + 1.2 end
      if v < top and v > bot then return v > top - 1.5 and SE[5] or v < bot + 2.4 and SE[6] or (u > 11 and u < 16) and RU[4] or SE[3] end end
  end)
  local line = b:clone(); L.outline(line, INK) -- a dark gap only where the blade crosses the cut
  each(im, function(x, y) if L.solid(b, x, y) or (L.solid(line, x, y) and L.solid(im, x, y)) then L.px(im, x, y, L.at(line, x, y)) end end)
end
local function shoot(im) -- scrap pistol
  L.poly(im, {{5,14},{12,14},{10,27},{3,27}}, function(x, y) return x < 6 and CO[6] or x > 8 and CO[4] or CO[5] end)
  L.rect(im, 4, 25, 6, 2, SE[3])
  L.line(im, 12, 19, 16, 19, SE[4]); L.line(im, 17, 15, 17, 18, SE[4]); L.line(im, 13, 15, 12, 17, SE[5])
  bevel(im, 4, 8, 17, 7, SE[4], SE[6], SE[3]); L.rect(im, 4, 9, 17, 1, SE[5]); for x = 6, 10, 2 do L.rect(im, x, 10, 1, 3, SE[2]) end
  bevel(im, 21, 9, 8, 4, SE[4], SE[6], SE[3]); L.rect(im, 28, 9, 1, 4, SE[2])
  bevel(im, 11, 5, 8, 3, TE[4], TE[5], TE[3]); L.px(im, 27, 8, SE[5]); L.rect(im, 3, 7, 3, 2, SE[5])
end
local function dodge(im) -- the hero low and gone, scarf and streaks behind him
  for _, s in ipairs{{3,5,11},{2,13,10}} do for i = 0, s[3] do local k = i / s[3]; L.px(im, s[1] + i, s[2], TE[k < 0.35 and 4 or k < 0.7 and 5 or 6]); if k > 0.45 then L.px(im, s[1] + i, s[2] + 1, TE[k < 0.75 and 4 or 5]) end end end
  L.limb(im, 13, 20, 8.5, 23.5, 2.5, 2, SE, -0.18); L.limb(im, 8.5, 23.5, 3.5, 27, 1.9, 1.7, SE, -0.18)       -- the leg he pushed off with
  L.poly(im, {{17,13},{16,21},{10,22},{3,19.5},{6,18.5},{3.5,16.5},{10,16}}, function(x, y) return y > 19 and SE[3] or (x + y * 2) % 7 < 2 and SE[3] or SE[4] end) -- coat tails
  L.limb(im, 14, 19, 21, 20.5, 2.8, 2.4, SE, 0.06); L.limb(im, 21, 20.5, 24, 27, 2.2, 1.7, SE, 0); L.rect(im, 23, 27, 5, 2, SE[5]); L.rect(im, 23, 28, 5, 1, SE[3])
  L.limb(im, 14.5, 18, 19.5, 12.5, 3, 3.6, SE, 0.16)
  L.limb(im, 20, 14, 23, 16.5, 1.7, 1.5, SE, 0.3); L.limb(im, 23, 16.5, 28, 15, 1.5, 1.4, SE, 0.3)
  L.poly(im, {{15.5,4},{19,2.6},{23,2},{27,3.6},{28.6,7},{27.6,10.6},{24,11.6},{19,10.6},{18,7.4}}, function(x, y) return y < 5 and SE[6] or (y < 8 or x > 26) and SE[5] or SE[4] end) -- hood, blown back to a point
  L.rect(im, 24, 5, 4, 5, SE[1]); L.rect(im, 25, 6, 3, 2, TE[5]); L.rect(im, 25, 6, 2, 1, TE[6])
  L.rect(im, 16, 11, 9, 2, RE[4]); L.rect(im, 9, 10, 8, 2, RE[4]); L.rect(im, 5, 9, 6, 1, RE[3]); L.rect(im, 16, 12, 9, 1, RE[3])
end
local function bench(im) -- hammer and spanner, crossed
  along(im, 25, 26, 135, function(u, v) -- hammer
    if u > -2 and u < 22 and math.abs(v) < 1.7 then return v < 0 and CO[6] or CO[4] end
    if u >= 19 and u < 25 and v > -6 and v < 6 then return u > 23.4 and SE[6] or v > 4.4 and SE[5] or u < 20.4 and SE[3] or SE[4] end
  end)
  along(im, 6, 26, 45, function(u, v) -- spanner
    local d = math.sqrt((u - 22.5) ^ 2 + v * v)
    if d < 6 and not (u > 21.5 and math.abs(v) < 2.2) then return v > 2 and SE[6] or v < -2.5 and SE[4] or SE[5] end
    if u > -1.5 and u < 19 and math.abs(v) < 2.1 then return v > 0.6 and SE[6] or v < -0.7 and SE[3] or SE[5] end
  end)
end
local function kit(im) -- the tin with the cross
  bevel(im, 11, 4, 10, 2, SE[4], SE[5], SE[3]); L.rect(im, 11, 6, 2, 2, SE[3]); L.rect(im, 19, 6, 2, 2, SE[3])
  L.rect(im, 4, 8, 24, 18, TE[4]); L.rect(im, 4, 8, 24, 2, TE[5]); L.rect(im, 4, 8, 1, 18, TE[5]); L.rect(im, 4, 23, 24, 3, TE[3]); L.rect(im, 27, 10, 1, 16, TE[3])
  for _, p in ipairs{{4,8},{27,8},{4,25},{27,25}} do im:drawPixel(p[1], p[2], 0) end
  L.rect(im, 13, 10, 6, 14, SE[6]); L.rect(im, 9, 14, 14, 6, SE[6]); L.rect(im, 13, 23, 6, 1, SE[4]); L.rect(im, 9, 19, 4, 1, SE[4]); L.rect(im, 19, 19, 4, 1, SE[4])
end
local function pause(im) for _, x in ipairs{4, 9} do L.rect(im, x, 3, 3, 10, SE[5]); L.rect(im, x, 3, 3, 1, SE[6]); L.rect(im, x, 3, 1, 10, SE[6]); L.rect(im, x, 12, 3, 1, SE[3]) end end

-- A phone, bolted together like everything else here. deg = how far it has been turned to the right.
local function phone(im, deg)
  local c = im.width / 2
  local ca, sa = math.cos(math.rad(deg)), math.sin(math.rad(deg))
  local W, H = 16, 28
  each(im, function(x, y, _, _, _, dx, dy)
    local u, v = dx * ca + dy * sa, -dx * sa + dy * ca
    local au, av = math.abs(u), math.abs(v)
    if au < W and av < H and not (au > W - 3 and av > H - 3 and (au - W + 3) ^ 2 + (av - H + 3) ^ 2 > 9.5) then
      local edge = math.min(W - au, H - av)
      local nx, ny = dx, dy
      local side = (W - au < H - av) and {u > 0 and 1 or -1, 0} or {0, v > 0 and 1 or -1}
      local sx, sy = side[1] * ca - side[2] * sa, side[1] * sa + side[2] * ca
      local l = lit(sx, sy)
      local col
      if edge < 1 then col = SE[L.clamp(L.round(4 + l * 1.7), 2, 6)]
      elseif au < W - 3 and av < H - 5 then
        if deg == 90 then -- the game, at last wide enough
          if dy > 7 then col = dy < 8 and MO[5] or dy < 9 and MO[3] or ST[2]
          else col = (dx - 9) ^ 2 + (dy + 5) ^ 2 < 14 and TE[6] or dy > 0 + math.floor(L.noise(x, 3, 4, 9) * 8) - 3 and TE[2] or TE[dy < -6 and 3 or 4] end
        else col = (u + v * 0.6 > -9 and u + v * 0.6 < -4) and TE[3] or TE[2] end
        if W - 3 - au < 1 or H - 5 - av < 1 then col = INK end
      else col = SE[l > 0.3 and 4 or 3]; if L.noise(x, y, 5, 77) > 0.72 then col = RU[3] end end
      if av > H - 4 and au < 3.2 and av < H - 2 then col = v > 0 and SE[6] or INK end
      L.px(im, x, y, col)
    end
  end)
  if deg == 90 then -- the hero on it, as small as he gets
    L.stamp(im, {
      "...cC......","..cCCT.....","..bCCT...ww","rrrrr..ww..","..bCCbw....","..bCC......","..bbC......","..b.b......","..R.R......"},
      {b = CO[3], c = CO[5], C = CO[6], T = TE[6], w = SE[6], r = RE[4], R = RU[4]}, 24, 34)
  end
  L.outline(im, INK)
end
local function turnarrow(im, from, to, bright) -- a piece of a circle with a point, clockwise
  local c, r = im.width / 2, 31
  local h = Image(im.width, im.height, ColorMode.RGB)
  each(h, function(x, y, d, _, _, dx, dy)
    local t = math.deg(math.atan(dy, dx))
    if d < r + 1.2 and d > r - 1.3 and t > from and t < to then L.px(h, x, y, bright[(t - from) / (to - from) < 0.35 and 1 or 2]) end
  end)
  local e = math.rad(to); local ex, ey = c + math.cos(e) * r, c + math.sin(e) * r
  local tx, ty = -math.sin(e), math.cos(e)
  L.poly(h, {{ex + tx * 6, ey + ty * 6}, {ex + math.cos(e) * 4.6, ey + math.sin(e) * 4.6}, {ex - math.cos(e) * 4.6, ey - math.sin(e) * 4.6}}, function() return bright[3] end)
  L.outline(h, INK)
  each(h, function(x, y) if L.solid(h, x, y) and not L.solid(im, x, y) then L.px(im, x, y, L.at(h, x, y)) end end)
end

-- Icons for the new weapons, and for reading and closing notes. They are the weapons drawn in kit.lua, with fewer tones.
-- Lays picture b over im, with a dark gap only where it covers something.
local function over(im, b)
  local line = b:clone(); L.outline(line, INK)
  each(im, function(x, y) if L.solid(b, x, y) or (L.solid(line, x, y) and L.solid(im, x, y)) then L.px(im, x, y, L.at(line, x, y)) end end)
end
local function hammer(im) -- coming down, with the cut it leaves in the air
  each(im, function(x, y)
    local px, py = x + 0.5 - 2, 30 - y - 0.5
    local d, g = math.sqrt(px * px + py * py), math.deg(math.atan(py, px))
    for _, k in ipairs{{28.6, 93, 58, 5.4}, {20, 90, 52, 3.4}} do -- radius, tail, head, width
      local t = (g - k[2]) / (k[3] - k[2])
      if t > 0 and t < 1 then local w = k[4] * t ^ 0.6
        if d < k[1] and d > k[1] - w then L.px(im, x, y, k[1] - d < w * 0.45 and TE[6] or TE[5]) end end
    end
  end)
  local b = Image(32, 32, ColorMode.RGB)
  along(b, 21.5, 10.5, 225, function(u, v) -- u runs from the head to the hand, v from the striking side to the other
    if u > -5 and u < 5 then
      if math.abs(v) > 5.6 and math.abs(v) < 8.8 then return v > 0 and (v > 7.2 and SE[6] or SE[5]) or v < -7.2 and SE[4] or SE[5] end
      if math.abs(v) < 5.6 and math.abs(u) < 4.4 then return u < -2 and TE[5] or u < 2 and TE[4] or TE[3] end
    end
    if u >= 5 and u < 7 and math.abs(v) < 2.6 then return v < 0 and GL[1] or RU[4] end
    if u >= 7 and u < 26.5 and math.abs(v) < 1.7 then
      if u > 15 and u < 25 then return v < 0 and CO[math.floor(u) % 3 == 0 and 5 or 6] or CO[4] end
      return v < 0 and SE[6] or SE[4]
    end
  end)
  L.stamp(b, {".rrr.", "r.g.R", "rgygR", "r.g.R", ".RRR."}, {r = RE[4], R = RE[3], g = TE[2], y = GL[2]}, 19, 8)
  over(im, b)
end
-- Letters for pictures set pixel by pixel: 1-6 steel, q-u rust, A-F coat, g-l teal, w-z red, M-R moss, + and * brass and flame, K ink
local KEY = {K = INK, ["+"] = GL[1], ["*"] = GL[2]}
for letters, ramp in pairs{["123456"] = SE, qrstu = RU, ABCDEF = CO, ghijkl = TE, wxyz = RE, MNOPQR = MO} do for i = 1, #letters do KEY[letters:sub(i, i)] = ramp[i] end end

local function shotgun(im) -- two fat barrels, a lock, a wooden stock
  L.poly(im, {{8,8},{8,19},{7,22},{8.6,29},{1,29},{1.6,21},{4.4,13}}, function(_, y, t) return y == 28 and CO[6] or y > 19 and y < 24 and CO[t < 0.4 and 6 or t < 0.75 and 5 or 4] or RU[t < 0.4 and 5 or t < 0.75 and 4 or 3] end)
  L.poly(im, {{14,20},{26,20},{23,24},{15.4,24}}, function(_, y) return RU[y < 22 and 5 or y < 23 and 4 or 3] end) -- wood under the barrels
  L.rect(im, 12, 20, 18, 1, INK)
  L.rect(im, 22, 4, 3, 2, TE[5]) -- sight
  for y = 6, 13, 7 do -- barrels
    for i, c in ipairs{6, 6, 5, 5, 4, 3} do L.rect(im, 13, y + i - 1, 17, 1, SE[c]) end
    L.rect(im, 18, y, 2, 6, RU[4]); L.rect(im, 18, y, 2, 2, RU[5]); L.rect(im, 23, y, 1, 6, SE[3])
    L.rect(im, 24, y, 6, 6, SE[6]); L.rect(im, 24, y + 4, 6, 2, SE[4]); L.rect(im, 30, y + 1, 1, 4, SE[5]); L.rect(im, 26, y + 2, 4, 2, INK); L.rect(im, 27, y + 1, 2, 4, INK) -- muzzle
  end
  L.rect(im, 13, 12, 17, 1, INK)
  bevel(im, 8, 6, 5, 14, SE[4], SE[6], SE[3]); L.rect(im, 8, 7, 1, 12, SE[5]); L.rect(im, 9, 11, 3, 3, GL[1]); L.rect(im, 9, 11, 2, 2, GL[2]) -- lock
  L.rect(im, 7, 3, 2, 3, SE[5]); L.rect(im, 5, 2, 3, 2, SE[6]) -- cock
  L.rect(im, 9, 20, 1, 3, SE[5]); L.rect(im, 10, 23, 3, 1, SE[4]); L.rect(im, 13, 20, 1, 3, SE[4]) -- trigger guard
end
local function swap(im) -- hammer out, blade in: two arrows chase each other round them
  for k = 0, 1 do
    local b = Image(32, 32, ColorMode.RGB)
    each(b, function(x, y, d, _, _, dx, dy)
      if k == 1 then dx, dy = -dx, -dy end
      local t = math.deg(math.atan(-dy, dx))
      if d < 15 and d > 12 and t > 62 and t < 142 then L.px(b, x, y, d > 13.6 and TE[6] or TE[5]) end
    end)
    local function P(x, y) return k == 0 and {16 + x, 16 - y} or {16 - x, 16 + y} end
    L.poly(b, {P(5.4, 15.2), P(5.4, 8.6), P(12.4, 8.2)}, function() return k == 0 and TE[6] or TE[5] end)
    over(im, b)
  end
  L.stamp(im, {
    "66.......54",
    "665kkjji554",
    "665kzzyi554",
    "665z*+yi554",
    "665z++yi554",
    "665jyyii554",
    "665jjiii554",
    "66..tut..54",
    "....654....",
    "....654....",
    "....FED....",
    "....FFD....",
    "....FED....",
    "....FFD....",
    "....654...."}, KEY, 4, 9)
  L.stamp(im, {
    "....66.",
    "...666.",
    "..5666.",
    ".55666.",
    ".53666.",
    ".53666.",
    ".5t666.",
    ".5t66..",
    ".53666.",
    ".53666.",
    "5555554",
    "..uts..",
    "..uts..",
    "..uts..",
    "..554.."}, KEY, 19, 9)
end
local function bomb(im) -- a bottle with a burning rag
  along(im, 9.625, 29.35, 63.435, function(u, v)
    local r = u < 0 and 0 or u < 1 and 4 or u < 7.8 and 5 or u < 9.8 and L.lerp(5, 2.2, (u - 7.8) / 2) or u < 15.4 and 2.2 or u < 17 and 2.9 or 0
    if math.abs(v) >= r then return end
    if u > 15.4 then return MO[v > 0 and 6 or 5] end
    if v > 1.6 and v < 3.2 and u > 1.6 and u < 7.8 then return SE[6] end
    return MO[v > r * 0.2 and 5 or v > -r * 0.5 and 4 or 3]
  end)
  local f = Image(32, 32, ColorMode.RGB)
  L.stamp(f, {
    "..............",
    "........*.....",
    "..*....***..*.",
    "..**..****.**.",
    "..***.*******.",
    "...**********.",
    "..***********+",
    ".+****66*****+",
    ".+***6666***+.",
    "..+**6666**++.",
    "..+++6666+++..",
    "..56566666....",
    ".56...5665....",
    ".56...........",
    ".5F...........",
    "..5..........."}, KEY, 12, 0)
  over(im, f)
end
local function note(im) -- a torn page
  L.poly(im, {{6,2},{19,2},{26,9},{26,28},{23,30},{20,28},{17,30},{14,28.4},{11,30},{8,28.6},{6,30}}, function(x, y) return x == 25 and SE[5] or SE[6] end)
  L.poly(im, {{19,2},{26,9},{19,9}}, function(x, y) return SE[4] end); L.rect(im, 19, 9, 7, 1, SE[5])
  L.rect(im, 9, 7, 7, 2, SE[3]); for i, w in ipairs{13, 11, 13, 12, 6} do L.rect(im, 9, 9 + i * 3, w, 1, SE[3]) end
end
local function tick(im) -- cut from thick plate
  local pts = {{3,14.5},{7.5,10},{13,15.5},{25,3.5},{29.5,8},{13,24.5}}
  local low = {}; for i, p in ipairs(pts) do low[i] = {p[1], p[2] + 3} end
  L.poly(im, low, function(x) return x < 13 and SE[4] or SE[3] end)
  L.poly(im, pts, function(x, y) return x < 13 and SE[5] or SE[6] end)
end

local function touch()
  local s = sheet("touch", 384, 384)
  s.add("pad", 92, 92, function(im) pad(im, false) end)
  s.add("pad-on", 92, 92, function(im) pad(im, true) end)
  for _, k in ipairs{"left", "right", "down"} do s.add("pad-" .. k, 92, 92, function(im) padlit(im, k) end) end
  s.add("turn0", 72, 72, function(im) phone(im, 0); turnarrow(im, -47, -14, {TE[4], TE[5], TE[6]}) end)
  s.add("turn1", 72, 72, function(im) phone(im, 45); turnarrow(im, -6, 32, {TE[4], TE[5], TE[6]}) end)
  s.add("turn2", 72, 72, function(im) phone(im, 90) end)
  for _, b in ipairs{{"big", 64, 4, 4, 31}, {"mid", 52, 4, 4, 37}, {"small", 32, 3, 0, 43}} do for _, on in ipairs{false, true} do
    s.add(b[1] .. (on and "-on" or ""), b[2], b[2], function(im) port(im, {rim = b[3], bolts = b[4], salt = b[5], on = on}) end)
  end end
  s.add("knob", 40, 40, function(im) knob(im, false) end)
  s.add("knob-on", 40, 40, function(im) knob(im, true) end)
  for _, i in ipairs{{"i-jump", jump}, {"i-attack", attack}, {"i-shoot", shoot}, {"i-dodge", dodge}, {"i-bench", bench}, {"i-kit", kit}} do s.add(i[1], 32, 32, icon(i[2])) end
  s.add("i-pause", 16, 16, icon(pause))
  -- For the new weapons and for notes
  for _, on in ipairs{false, true} do s.add("little" .. (on and "-on" or ""), 44, 44, function(im) port(im, {rim = 4, bolts = 4, salt = 41, on = on}) end) end
  for _, i in ipairs{{"i-hammer", hammer}, {"i-shotgun", shotgun}, {"i-bomb", bomb}, {"i-swap", swap}, {"i-note", note}, {"i-ok", tick}} do s.add(i[1], 32, 32, icon(i[2])) end
  s.save()
end

-- App icon: the scavenger, blade up, in front of a cold moon ------------------------------------------------------------------
local function appicon()
  local im = Image(64, 64, ColorMode.RGB)
  for y = 0, 63 do for x = 0, 63 do -- sky
    local n = L.noise(x * 0.6, y * 2, 9, 5) * 7
    local v = y + n
    local c = v < 13 and DU[1] or v < 27 and DU[2] or v < 42 and DU[3] or SE[3]
    local d = math.sqrt((x - 37) ^ 2 + (y - 25) ^ 2)
    if d < 22 then c = d > 20.8 and SE[4] or L.noise(x, y, 8, 8) > 0.6 and SE[4] or SE[5] elseif d < 24.5 then c = SE[3] elseif d < 28.5 and v > 13 then c = DU[3] end
    L.px(im, x, y, c)
  end end
  for i, b in ipairs{{0,40,9},{9,33,7},{16,44,8},{40,43,7},{47,36,6},{53,41,6},{59,31,5}} do -- dead towers
    for y = b[2] - (i % 2), 63 do for x = b[1], b[1] + b[3] - 1 do local h = b[2] + math.floor(L.noise(x, i, 2, 14) * 4)
      if y >= h then L.px(im, x, y, (x + i) % 3 == 1 and y % 4 == 1 and y > h + 2 and L.noise(x, y, 1, 3) > 0.45 and DU[3] or x == b[1] and DU[3] or DU[1]) end end end
  end
  local fig = Image(64, 64, ColorMode.RGB)
  local function part(fn) local p = Image(64, 64, ColorMode.RGB); fn(p); L.outline(p, INK); fig:drawImage(p, Point(0, 0)) end
  part(function(p) -- scarf in the wind
    local x, y = 20, 46
    for i = 1, 7 do local nx, ny = x - 3.2, y - 1.6 + math.sin(i * 1.15) * 2.4; L.limb(p, x, y, nx, ny, 3.6 - i * 0.12, 3.5 - i * 0.12, RE, 0.05); x, y = nx, ny end
  end)
  part(function(p) -- pack and coat
    L.limb(p, 5, 58, 6, 66, 7, 7, MO, -0.08, nil)
  end)
  part(function(p)
    L.poly(p, {{8,64},{10,57},{16,52},{40,52},{47,58},{50,64}}, function(x, y)
      local s = x - (y - 52) * 0.7
      if s > 24 and s < 27 then return s < 25 and RU[5] or RU[4] end
      local f = math.sin(x * 0.42 - y * 0.2)
      return CO[L.clamp(L.round((y < 55 and 5.4 or 4.4) + f * 0.9 - (x > 38 and 1 or 0)), 2, 6)] end)
    L.rect(p, 30, 58, 4, 4, SE[3]); L.rect(p, 30, 58, 4, 1, SE[6]); L.rect(p, 30, 58, 1, 4, SE[5]); L.rect(p, 31, 59, 2, 2, INK)
  end)
  part(function(p) L.limb(p, 19, 47, 36, 48, 5, 5, RE, 0.02, function(t, s, i) if math.sin(t * 11 + s * 2) > 0.86 then return RE[math.max(1, i - 1)] end end) end)
  part(function(p) -- hood: heavy cloth, pulled to a point behind
    local pts = {{9,33},{8,25},{10,17},{15,11.5},{22,9},{29,9},{35,11.5},{40,16},{42.5,22},{42.5,27},{40,40},{34,47},{25,48},{16,45},{11,40}}
    L.poly(p, pts, function(x, y)
      local dx, dy = (x + 0.5 - 25.5) / 18.5, (y + 0.5 - 28) / 21
      local i = L.shade(CO, dx, dy, 0.03)
      local f = math.sin(dx * 7 + dy * 4.4 + math.sin(dy * 5) * 0.5)
      return CO[L.clamp(i - (f > 0.9 and 1 or 0), 1, 6)] end)
  end)
  part(function(p) -- its hem, and the dark behind it
    each(p, function(x, y)
      local dx, dy = (x + 0.5 - 35) / 10.5, (y + 0.5 - 30.5) / 14.5
      local d = dx * dx + dy * dy
      if d < 1 and x < 44 then L.px(p, x, y, d > 0.74 and (dy < -0.1 and CO[6] or dy < 0.5 and CO[4] or CO[3]) or d > 0.64 and INK or ST[1]) end
    end)
  end)
  part(function(p) L.limb(p, 36, 38, 41, 40.5, 5, 4.2, SE, -0.08); for i = 0, 2 do L.rect(p, 39 + i * 2, 38, 1, 5, SE[1]) end end)
  part(function(p) -- the eye
    each(p, function(x, y)
      local dx, dy = x + 0.5 - 36, y + 0.5 - 27.5
      local d = math.sqrt(dx * dx + dy * dy)
      if d < 7.6 then
        if d > 5.8 then L.px(p, x, y, SE[L.clamp(L.round(3.6 + lit(dx / d, dy / d) * 2), 2, 6)])
        elseif d > 5 then L.px(p, x, y, INK)
        else local g = math.sqrt((dx + 1.3) ^ 2 + (dy + 1.5) ^ 2); L.px(p, x, y, g < 1.6 and SE[6] or g < 3.4 and TE[6] or g < 5 and TE[5] or TE[4]) end
      end
    end)
  end)
  part(function(p) -- the blade
    along(p, 47.5, 62, 84, function(u, v)
      if u > -4 and u < 8 and math.abs(v) < 2.2 then return v > 0 and RU[5] or RU[3] end
      if u >= 8 and u < 10.5 and math.abs(v) < 5 then return RU[2] end
      if u >= 10.5 and u < 55 then local l, r = u > 47 and 3.6 - (u - 47) * 0.45 or 3.6, u > 42 and -5.2 + (u - 42) * 0.42 or -5.2
        local k = math.floor(u); if k == 20 or k == 21 or k == 32 or k == 33 then r = r + 1.7 end
        if v < l and v > r then
          if v > l - 1.3 then return SE[5] elseif v < r + 1.9 then return SE[6] end
          if u < 34 and v > -1.6 and v < 2 and L.noise(u, v * 1.5, 4, 5) > 0.56 then return RU[4] end
          return v > -0.8 and SE[3] or SE[4]
        end end
    end)
  end)
  part(function(p) L.limb(p, 45, 60, 50, 60, 4.4, 4.2, RU, 0.02); for i = 0, 2 do L.rect(p, 44 + i * 3, 57, 1, 5, RU[1]) end end)
  im:drawImage(fig, Point(0, 0))
  L.save(ROOT, "icon", {{"icon", im}}, 64, 64)
end
if not ONLY or ONLY == "touch" then touch() end
if not ONLY or ONLY == "icon" then appicon() end
