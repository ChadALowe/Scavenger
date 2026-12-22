-- Draws what every area shares ("kit": scrap, crates, cracks, steam, arcs, spikes, lifts, workbench) and the screen furniture ("ui").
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
  s.save()
end

local function ui()
  local s = sheet("ui", 256, 256)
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
  s.save()
end
if not ONLY or ONLY == "kit" then kit() end
if not ONLY or ONLY == "ui" then ui() end
