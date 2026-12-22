-- Draws the metro station.
-- pieces: metro-tiles metro-far metro-wall metro-columns metro-props metro-water
local ROOT = app.params.root
local L = dofile(ROOT .. "/art/scripts/lib.lua")
local R, INK = L.ramp, L.INK
local S, M = R.stone, R.moss
local function want(n) return not app.params.only or app.params.only == "metro-" .. n end
local function new(w, h) return Image(w, h, ColorMode.RGB) end
local function save(name, layers, w, h, slices) L.save(ROOT, "metro-" .. name, layers, w, h, slices) end
local function pick(v, cuts) for i, c in ipairs(cuts) do if v < c then return i end end return #cuts + 1 end

-- Fronds and hanging strands --------------------------------------------------
local function fern(img, x, y, size, n, bias)
  for i = 1, n do
    local a = math.rad(L.lerp(22, 158, (i - 0.5) / n) + (L.rnd() - 0.5) * 12)
    local len = size * (0.72 + L.rnd() * 0.4)
    local px, py = x, y
    for s = 0, len do
      local t = s / len
      local nx, ny = x + math.cos(a) * s * 1.1, y - math.sin(a) * s * 1.15 + t * t * len * 0.35
      local c = M[L.clamp(2 + bias + (t > 0.35 and 1 or 0) + (t > 0.75 and 1 or 0), 1, 6)]
      L.px(img, L.round(nx), L.round(ny), c)
      if s % 2 == 0 and s > 2 then
        local leaf = math.floor((1 - t) * 3) + 1
        for k = 1, leaf do
          L.px(img, L.round(nx) + (math.cos(a) > 0 and -1 or 1), L.round(ny) + k, M[L.clamp(2 + bias, 1, 6)])
          L.px(img, L.round(nx), L.round(ny) - math.ceil(k / 2), c)
        end
      end
      px, py = nx, ny
    end
  end
end
local function strand(img, x, y, len, bias)
  local sway = L.rnd() * 6
  for s = 0, len do
    local xx = x + math.floor(math.sin((s + sway) / 5) * 1.2)
    L.px(img, xx, y + s, M[L.clamp(2 + bias + (s > len * 0.6 and 1 or 0), 1, 6)])
    if s % 3 == 1 then L.px(img, xx + (s % 2 == 0 and 1 or -1), y + s, M[L.clamp(3 + bias, 1, 6)]) end
  end
end

-- Tiles: 8 columns that continue into each other, so placing column = x % 8 is seamless --------
if want("tiles") then
  local W, H = 256, 32 * L.ROWS
  local base, moss = new(W, H), new(W, H)
  local function rock(x, y, y0, lift)
    local v = L.noise(x, y, 16, 1, 16, 10) * 0.6 + L.noise(x, y, 8, 2, 32, 20) * 0.4
    return S[L.clamp(pick(v, {0.4, 0.66}) + lift, 1, 7)]
  end
  for x = 0, W - 1 do
    for y = 0, 31 do
      L.px(base, x, y, rock(x, y, 0, 0))                       -- row 0: deep fill
      L.px(base, x, 32 + y, rock(x, y, 0, y < 14 and 1 or 0))  -- row 1: walkable top
      L.px(base, x, 64 + y, rock(x, y, 0, y > 21 and 1 or 0))  -- row 2: ceiling underside
    end
  end
  -- Fill: courses of big blocks, a few exposed bricks and rebar.
  L.seed(4)
  for y = 0, 1 do
    local yy = y * 16
    for x = 0, W - 1 do
      for _, row in ipairs{0, 32, 64} do if not (row == 32 and y == 0) then L.px(base, x, row + yy, INK) end end
    end
    for x = (y * 24), W - 1, 48 do for j = 0, 15 do
      L.px(base, x, yy + j, INK); L.px(base, x + 1, yy + j, S[3])
      if y == 1 then L.px(base, x, 32 + yy + j, INK); L.px(base, x + 1, 32 + yy + j, S[3]) else L.px(base, x, 64 + yy + j, INK) end
    end end
  end
  -- Row 5: decals scattered over the fill. Exposed brick, rebar and cracks.
  for i = 0, 3 do
    for j = 0, 2 do for k = 0, 2 do
      if L.rnd() > 0.25 then
        local x, y = i * 32 + 2 + k * 9 + (j % 2) * 4, 168 + j * 5
        L.rect(base, x, y, math.min(8, i * 32 + 32 - x), 4, R.rust[1 + (k + j + i) % 2]); L.rect(base, x, y, math.min(8, i * 32 + 32 - x), 1, R.rust[2])
      end
    end end
  end
  for i = 4, 7 do
    local x, y = i * 32 + 16, 162
    for s = 0, 24 do
      if i < 6 then L.px(base, i * 32 + 3 + s, 176 + math.floor(math.sin(s / 6 + i) * 2), R.rust[s % 4 == 0 and 4 or 3])
      else L.px(base, x, y + s, INK); L.px(base, x + 1, y + s, S[3]); x = L.clamp(x + L.irnd(-1, 1), i * 32 + 2, i * 32 + 29) end
    end
  end
  -- Platform lip: pale slab, worn safety stripe, shadow line.
  for x = 0, W - 1 do
    local wear = L.noise(x, 3, 7, 9, 37)
    L.px(base, x, 32, S[wear > 0.75 and 5 or 6])
    L.px(base, x, 33, S[wear > 0.5 and 5 or 6])
    for y = 2, 6 do L.px(base, x, 32 + y, S[(y > 4 or L.noise(x, y, 6, 11, 43) > 0.6) and 4 or 5]) end
    for y = 3, 5 do if L.noise(x, y * 2, 9, 12, 29) > 0.46 and x % 16 < 14 then L.px(base, x, 32 + y, y == 3 and R.coat[6] or R.coat[5]) end end
    L.px(base, x, 39, S[2]); L.px(base, x, 40, INK)
    if x % 32 == 0 then for y = 0, 7 do L.px(base, x, 32 + y, S[3]) end end
  end
  L.seed(9)
  for _ = 1, 9 do -- cracks running down from the lip
    local x, y = L.irnd(4, W - 5), 33
    for _ = 1, L.irnd(6, 20) do L.px(base, x, y, INK); L.px(base, x + 1, y, S[4]); y = y + 1; x = x + L.irnd(-1, 1) end
  end
  for x = 0, W - 1 do -- ceiling beam
    L.px(base, x, 95, INK); L.px(base, x, 94, S[2]); L.px(base, x, 87, INK); L.px(base, x, 88, S[4])
    if x % 16 == 8 then L.rect(base, x, 90, 2, 2, S[5]); L.px(base, x + 1, 92, INK) end
    if L.noise(x, 0, 10, 21, 25) > 0.62 then for y = 88, 93 do L.px(base, x, y, R.rust[y > 91 and 1 or 2]) end end
  end
  -- Moss creeps over the lip in clumps.
  for x = 0, W - 1 do
    local m = L.noise(x, 0, 20, 31, 12.8 // 1) * 0.65 + L.noise(x, 0, 6, 32, 42) * 0.35
    if m > 0.42 then
      local d = math.floor((m - 0.42) * 34) + L.irnd(0, 1)
      for y = 0, d do
        local i = y == 0 and 5 or y < 2 and 4 or y < d * 0.6 and 3 or 2
        if y == 0 and L.rnd() > 0.7 then i = 6 end
        L.px(moss, x, 32 + y, M[i])
      end
      if d > 5 and L.rnd() > 0.72 then strand(moss, x, 32 + d, L.irnd(3, 11), 0) end
    end
    local c = L.noise(x, 5, 18, 41, 14)
    if c > 0.6 then for y = 0, math.floor((c - 0.6) * 14) do L.px(moss, x, 95 - y, M[y < 1 and 2 or 3]) end end
  end
  -- Row 3: overlays. 0 left edge, 1 right edge, 2-7 plants that stand on the floor.
  for y = 0, 31 do
    local w = 2 + math.floor(L.noise(3, y, 6, 51, nil, 5) * 3)
    L.px(base, 0, 96 + y, S[5]); for i = 1, w do L.px(base, i, 96 + y, S[4]) end
    L.px(base, 63, 96 + y, INK); for i = 1, w do L.px(base, 63 - i, 96 + y, S[2]) end
  end
  L.seed(21)
  for i = 2, 7 do
    local cx = i * 32 + 16
    if i < 5 then fern(moss, cx, 128, 6 + i, 6, i == 3 and 1 or 0)
    else for g = 0, 9 do
      local gx, gh = cx - 12 + g * 2.6, L.irnd(4, 7 + (i - 5) * 5)
      for s = 0, gh do L.px(moss, L.round(gx + s * s * 0.03 * (g % 2 == 0 and 1 or -1)), 127 - s, M[L.clamp(2 + math.floor(s / gh * 3), 2, 5)]) end
    end end
  end
  -- Row 4: hanging growth for the ceiling.
  L.seed(33)
  for i = 0, 7 do for _ = 1, 3 + i % 3 * 2 do strand(moss, i * 32 + L.irnd(4, 27), 128, L.irnd(5, 12 + (i % 4) * 5), -(L.irnd(0, 1))) end end
  L.walkway(base, 256, "steel", R.steel, S, 71)
  L.brittle(base, 288, S, R.rust[2], 81)
  save("tiles", {{"stone", base}, {"growth", moss}}, W, H)
end

-- Far: the running tunnel seen through the arches, with cold daylight leaking in ----------------
local BW, BH = 512, 224
if want("far") then
  local img, fog = new(BW, BH), new(BW, BH)
  for y = 0, BH - 1 do for x = 0, BW - 1 do
    local v = L.noise(x, y, 32, 61, 16) * 0.6 + L.noise(x, y, 12, 62, 43) * 0.4
    local dx = math.abs(((x + 128) % 512) - 256) / 256          -- daylight centred on x = 128
    local glow = L.clamp(1.15 - dx * 2.3, 0, 1) * L.clamp(1.2 - math.abs(y - 90) / 130, 0, 1)
    local k = v * 0.5 + glow
    local c = k > 1.02 and R.teal[3] or k > 0.72 and R.dusk[3] or k > 0.45 and R.teal[2] or k > 0.24 and R.dusk[2] or R.dusk[1]
    if y > 176 then c = k > 0.8 and R.teal[2] or k > 0.4 and R.teal[1] or S[1] end
    L.px(img, x, y, c)
  end end
  for x = 0, BW - 1, 64 do -- tunnel ribs and rubble
    L.rect(img, x, 0, 7, 178, R.dusk[1]); L.rect(img, x + 6, 0, 1, 178, R.dusk[2])
  end
  for x = 0, BW - 1 do
    local h = math.floor(L.noise(x, 0, 18, 65, 28) * 26)
    L.rect(img, x, 180 - h, 1, h + 4, S[1])
    L.px(img, x, 180 - h, R.dusk[2])
    if x % 12 < 7 then L.rect(img, x, 190, 1, 3, R.rust[1]) end
    L.px(img, x, 188, S[3]); L.px(img, x, 189, INK)
  end
  save("far", {{"tunnel", img}}, BW, BH)
end

-- Wall: grimy station tiling with two arches cut through it ---------------------------------------
if want("wall") then
  local img, grime, moss = new(BW, BH), new(BW, BH), new(BW, BH)
  local arches = {{128, 62}, {384, 62}}
  local function open(x, y, grow)
    for _, a in ipairs(arches) do
      local dx, r = math.abs(x + 0.5 - a[1]), a[2] + grow
      if dx < r and (y > 92 or dx * dx + (y - 92) * (y - 92) * 1.25 < r * r) then return true end
    end
  end
  for y = 0, BH - 1 do for x = 0, BW - 1 do
    if open(x, y, 0) then -- see-through
    elseif open(x, y, 9) then
      local lit = not open(x, y, 7) or false
      L.px(img, x, y, open(x, y, 1) and INK or lit and S[4] or ((y // 9 + x // 40) % 3 == 0 and S[2] or S[3]))
    else
      local row = y // 8
      local ox = x + (row % 2) * 8
      local bx, by = ox % 16, y % 8
      local id = L.noise((ox // 16) % 32, row, 1, 71)
      local gone = L.noise(x, y, 26, 72, 20) * 0.7 + L.noise(x, y, 7, 73, 73) * 0.3
      local c
      if gone > 0.7 then c = S[pick(L.noise(x, y, 6, 74, 85), {0.35, 0.75})]       -- bare plaster
      elseif bx == 0 or by == 0 then c = INK
      else
        local band = y >= 72 and y < 96
        local r = band and R.teal or S
        local i = band and (id > 0.6 and 3 or 2) or (id > 0.72 and 4 or 3)
        if y > 170 or id < 0.12 then i = i - 1 end
        if by == 1 and id > 0.5 then i = i + 1 end
        if bx > 9 and id > 0.86 then i = i - 1 end                                -- chipped tile
        c = r[L.clamp(i, 1, 5)]
      end
      L.px(img, x, y, c)
      local drip = L.noise(x, 0, 5, 75, 102)
      if drip > 0.66 and y < 40 + drip * 130 and L.noise(x, y, 9, 76, 57) > 0.42 then L.px(grime, x, y, by == 0 and INK or (drip > 0.8 and R.rust[1] or S[2])) end
    end
  end end
  -- Pipes along the top.
  for x = 0, BW - 1 do
    for i, c in ipairs{S[4], S[5], S[3], S[2], INK} do L.px(grime, x, 13 + i, c) end
    for i, c in ipairs{R.rust[4], R.rust[3], R.rust[2], INK} do L.px(grime, x, 21 + i, c) end
    if x % 96 < 5 then L.rect(grime, x, 12, 1, 14, x % 96 == 0 and S[4] or S[2]) end
  end
  -- Line sign.
  local G = { L={"1..","1..","1..","1..","111"}, I={"111",".1.",".1.",".1.","111"}, N={"1..1","11.1","1.11","1..1","1..1"}, E={"111","1..","11.","1..","111"}, ["4"]={"1.1","1.1","111","..1","..1"} }
  local function sign(x, y)
    L.rect(grime, x, y, 72, 22, INK); L.rect(grime, x + 1, y + 1, 70, 20, S[3]); L.rect(grime, x + 3, y + 3, 66, 16, R.teal[2])
    L.rect(grime, x + 3, y + 3, 66, 1, R.teal[3])
    local cx = x + 9
    for ch in ("LINE 4"):gmatch(".") do
      local g = G[ch]
      if g then
        for j, r in ipairs(g) do for i = 1, #r do if r:sub(i, i) == "1" then
          if L.noise(cx + i, j, 2, 81) > 0.03 then L.rect(grime, cx + (i-1) * 2, y + 5 + (j-1) * 2, 2, 2, R.steel[4]) end end end end
        cx = cx + #g[1] * 2 + 2
      else cx = cx + 4 end
    end
    for i = 0, 5 do L.rect(grime, x + 58 + i, y + 3 + i * 2, 5, 2, R.rust[2]) end
  end
  sign(220, 40)
  -- Torn posters.
  for _, p in ipairs{{12, 104, R.red}, {492 - 260, 108, R.coat}, {468, 104, R.dusk}} do
    for y = 0, 41 do for x = 0, 29 do
      if L.noise(p[1] + x, y, 9, 82) < 0.72 - (y > 30 and 0.2 or 0) then
        local c = (x == 0 or y == 0) and S[4] or p[3][math.min(#p[3], (y > 25 and 2 or 1) + (math.abs(x - 15) + math.abs(y - 14) < 10 and 1 or 0))]
        L.px(grime, p[1] + x, p[2] + y, c)
      end
    end end
  end
  L.seed(5)
  for x = 0, BW - 1 do
    if not open(x, 220, 9) then
      local h = math.floor(L.noise(x, 0, 14, 83, 37) * 17 - 4)
      for y = 0, h do if L.noise(x, y, 5, 84, 103) > 0.25 then L.px(moss, x, BH - 1 - y, M[y > h - 3 and 3 or y > h * 0.5 and 2 or 1]) end end
    end
  end
  for _ = 1, 26 do local x = L.irnd(2, BW - 3); strand(moss, x, 26, L.irnd(8, 44), -1) end
  save("wall", {{"tiles", img}, {"grime", grime}, {"growth", moss}}, BW, BH)
end

-- Columns and a derailed carriage, nearest the play area ------------------------------------------
if want("columns") then
  local W = 960
  local img, moss = new(W, BH), new(W, BH)
  -- Carriage, tilted by stepping one pixel every 40.
  local x0, len = 330, 268
  for x = 0, len - 1 do
    local d = x // 40
    local top = 98 + d
    for y = top, 205 do
      local v = y - top
      local c
      if v < 3 then c = S[4] elseif v < 12 then c = S[v == 3 and 2 or 3]
      elseif v < 58 then
        local door = x % 88
        local win = door > 8 and door < 34 or door > 40 and door < 66
        if win and v > 18 and v < 44 then
          local broke = L.noise(x, v, 10, 91) > 0.58
          c = (v == 19 or door == 9 or door == 41) and INK or broke and INK or ((x + v) % 26 < 4 and R.teal[3] or R.teal[2])
        elseif door >= 70 and door < 86 then c = (door == 70 or door == 78 or door == 85) and INK or (v > 20 and v < 40) and R.teal[1] or S[3]
        elseif v >= 46 and v < 50 then c = R.red[2]
        else c = S[3] end
      elseif v < 78 then c = v == 58 and INK or R.red[(L.noise(x, v, 9, 92) > 0.6) and 2 or 1]
      elseif v < 84 then c = INK
      else c = (x % 88 > 14 and x % 88 < 34) and (v < 100 and S[2] or INK) or nil end
      if c and v < 80 then
        local r = L.noise(x, v, 13, 93) * 0.6 + L.noise(x, v, 4, 94) * 0.4
        if r > 0.68 and c ~= INK then c = R.rust[r > 0.76 and 2 or 1] end
      end
      if c then L.px(img, x0 + x, y, c) end
    end
    if L.noise(x, 0, 12, 95) > 0.5 then
      local h = math.floor(L.noise(x, 0, 5, 96) * 7)
      L.rect(moss, x0 + x, top - h, 1, h + 2, M[2]); L.px(moss, x0 + x, top - h, M[3])
    end
  end
  L.seed(14)
  for _ = 1, 16 do strand(moss, x0 + L.irnd(4, len - 8), 100, L.irnd(10, 46), -1) end
  -- Riveted columns.
  for _, cx in ipairs{60, 700} do
    for y = 0, BH - 1 do for x = -11, 11 do
      local c = S[({[true]=5,[false]=0})[x == -10] ~= 0 and 5 or x < -6 and 4 or x < -4 and INK and 2 or x > 6 and 2 or x > 4 and 1 or 3]
      if math.abs(x) == 11 then c = INK end
      if L.noise(cx + x, y, 12, 97) > 0.63 then c = R.rust[x < -3 and 3 or x > 5 and 1 or 2] end
      if y % 14 == 6 and (x == -8 or x == 8) then c = x < 0 and S[6] or S[4] end
      L.px(img, cx + x, y, c)
    end end
    for i = 0, 15 do L.rect(img, cx - 11 - (15 - i), i, 23 + (15 - i) * 2, 1, i == 0 and S[4] or S[3]); L.px(img, cx - 12 - (15 - i), i, INK); L.px(img, cx + 12 + (15 - i), i, INK) end
    L.rect(img, cx - 16, 208, 33, 16, S[3]); L.rect(img, cx - 16, 208, 33, 1, S[5]); L.rect(img, cx - 16, 209, 1, 15, S[4])
    for y = 60, 208 do -- vine winding up
      local vx = cx + L.round(math.sin(y / 13) * 10)
      L.px(moss, vx, y, M[2]); L.px(moss, vx + 1, y, M[3])
      if y % 5 == 0 then L.rect(moss, vx - 2, y, 3, 2, M[3]); L.px(moss, vx - 1, y, M[4]) end
      if y % 7 == 3 then L.rect(moss, vx + 1, y, 3, 2, M[2]); L.px(moss, vx + 2, y, M[3]) end
    end
    fern(moss, cx - 14, 223, 15, 7, -1); fern(moss, cx + 17, 223, 12, 7, 0)
  end
  save("columns", {{"structure", img}, {"growth", moss}}, W, BH)
end

-- Props atlas -------------------------------------------------------------------------------------
if want("props") then
  local W, H = 256, 224
  local img, light = new(W, H), new(W, H)
  -- Work lamp on a cable (0,0 32x56)
  for y = 0, 33 do L.px(img, 16, y, INK); L.px(img, 15, y, S[3]) end
  for y = 0, 9 do local w = 4 + y; for x = -w, w do L.px(img, 16 + x, 34 + y, x == -w and S[6] or x < -w * 0.3 and S[5] or x < w * 0.5 and S[4] or S[2]) end end
  L.rect(img, 3, 44, 27, 1, INK); L.rect(img, 10, 45, 13, 3, R.glow[2]); L.rect(img, 12, 48, 9, 1, R.glow[1])
  -- Bench (32,0 64x32)
  for i = 0, 2 do L.rect(img, 34, 4 + i * 5, 58, 4, S[3]); L.rect(img, 34, 4 + i * 5, 58, 1, S[5]); L.rect(img, 34, 7 + i * 5, 58, 1, INK) end
  L.rect(img, 32, 19, 62, 4, S[4]); L.rect(img, 32, 19, 62, 1, S[6]); L.rect(img, 32, 22, 62, 1, INK)
  for _, x in ipairs{38, 84} do L.rect(img, x, 2, 3, 30, S[2]); L.rect(img, x, 2, 1, 30, S[4]); L.rect(img, x - 2, 31, 7, 1, INK) end
  for i = 0, 9 do L.rect(img, 60 + i, 4 + i // 2, 1, 4, R.rust[2]) end
  -- Supply crate (96,0 32x32)
  L.rect(img, 97, 4, 30, 28, INK); L.rect(img, 98, 5, 28, 26, R.coat[3])
  for i = 0, 3 do L.rect(img, 98, 5 + i * 7, 28, 1, R.coat[5]); L.rect(img, 98, 11 + i * 7, 28, 1, R.coat[1]) end
  for i = 0, 24 do L.rect(img, 100 + i, 6 + i, 3, 1, R.coat[4]) end
  L.rect(img, 98, 5, 3, 26, R.coat[4]); L.rect(img, 123, 5, 3, 26, R.coat[2])
  for _, p in ipairs{{99,7},{124,7},{99,28},{124,28}} do L.px(img, p[1], p[2], R.steel[5]) end
  -- Barrel for camp fires (128,0 32x40), then three flame frames (160.. 32x40 each)
  for y = 12, 39 do for x = -10, 10 do
    local c = x < -7 and R.rust[4] or x < -2 and R.rust[3] or x < 5 and R.rust[2] or R.rust[1]
    if y == 20 or y == 30 then c = x < 0 and R.rust[4] or R.rust[2] elseif y == 21 or y == 31 then c = INK end
    if math.abs(x) == 10 or y == 39 then c = INK end
    if (y == 25 or y == 26 or y == 35) and x % 5 == 0 and math.abs(x) < 9 then c = R.glow[1] end
    L.px(img, 144 + x, y, c)
  end end
  L.rect(img, 134, 12, 21, 2, S[4]); L.rect(img, 134, 14, 21, 1, INK)
  for f = 0, 2 do
    local ox = 176 + f * 32
    for y = 0, 26 do for x = -9, 9 do
      local h = y / 26
      local sway = math.sin(h * 5 + f * 2.1) * (1 - h) * 3
      local w = 8 * math.sin(math.min(1, h * 1.15) * math.pi * 0.56) * (0.75 + 0.25 * math.sin(f * 2.1 + y * 0.7))
      local d = math.abs(x - sway) / math.max(0.5, w)
      if d < 1 and h > 0.08 then
        local k = d + (1 - h) * 0.6
        L.px(img, ox + x, y, k < 0.5 and R.steel[6] or k < 0.75 and R.glow[2] or k < 1.05 and R.glow[1] or R.rust[4])
      end
    end end
  end
  -- Light cones: warm (0,64 128x160) and cold (128,64 128x160), stepped transparency.
  for i, ch in ipairs{{255, 214, 140}, {130, 210, 205}} do
    for y = 0, 159 do for x = 0, 127 do
      local cx = 63.5 + (i == 2 and (y - 80) * 0.22 or 0)
      local w = (i == 1 and 11 or 24) + y * (i == 1 and 0.31 or 0.12)
      local d = math.abs(x - cx) / w
      if d < 1 then
        local s = (1 - d) * (1 - y / 175)
        local a = s > 0.62 and 58 or s > 0.38 and 40 or s > 0.18 and 24 or 11
        if y > 150 then a = a // 2 end
        light:drawPixel((i - 1) * 128 + x, 64 + y, app.pixelColor.rgba(ch[1], ch[2], ch[3], a))
      end
    end end
  end
  save("props", {{"light", light}, {"props", img}}, W, H, {
    lamp = {0,0,32,56}, bench = {32,0,64,32}, crate = {96,0,32,32}, barrel = {128,0,32,40},
    flame0 = {160,0,32,40}, flame1 = {192,0,32,40}, flame2 = {224,0,32,40}, warm = {0,64,128,160}, cold = {128,64,128,160},
  })
end

-- Water: four 32x64 frames ------------------------------------------------------------------------
if want("water") then
  local img = new(128, 64)
  for f = 0, 3 do for y = 0, 63 do for x = 0, 31 do
    local wave = math.sin((x + f * 8) / 32 * math.pi * 2) * 1.1 + 2
    if y >= wave then
      local d = y - wave
      local n = L.noise(x + f * 8, y * 2.2, 8, 101, 4)
      local c = d < 1 and R.teal[6] or d < 2 and R.teal[5] or d < 9 and (n > 0.62 and R.teal[4] or R.teal[3]) or d < 26 and (n > 0.72 and R.teal[3] or R.teal[2]) or (n > 0.75 and R.teal[2] or R.teal[1])
      L.px(img, f * 32 + x, y, c)
    end
  end end end
  save("water", {{"water", img}}, 128, 64)
end
print("metro done")
