-- Draws the street and the scrapyard.
-- pieces: street-sky street-skyline street-blocks street-viaduct street-tiles street-props street-yard street-gate street-mist
-- NOTE: running this again overwrites hand edits made in those files.
local ROOT, ONLY = app.params.root, app.params.only or ""
local L = dofile(ROOT .. "/art/scripts/lib.lua")
local R, INK = L.ramp, L.INK
local S, M = R.stone, R.moss
local function new(w, h) return Image(w, h, ColorMode.RGB) end
local function want(n) return ONLY == "" or ONLY == "street-" .. n end
local function save(name, layers, w, h, slices) L.save(ROOT, "street-" .. name, layers, w, h, slices) end
local function st(i) return S[L.clamp(i, 1, 7)] end
local function rad(a) return a * math.pi / 180 end
local function rbox(img, cx, cy, ang, w, h, fn) -- y down, clockwise angle
  local ca, sa, r = math.cos(rad(ang)), math.sin(rad(ang)), math.ceil(math.sqrt(w*w + h*h) / 2) + 1
  for y = math.floor(cy - r), math.ceil(cy + r) do for x = math.floor(cx - r), math.ceil(cx + r) do
    local dx, dy = x + 0.5 - cx, y + 0.5 - cy
    local u, v = dx * ca + dy * sa + w / 2, -dx * sa + dy * ca + h / 2
    if u >= 0 and u < w and v >= 0 and v < h then local c = fn(math.floor(u), math.floor(v)); if c then L.px(img, x, y, c) end end
  end end
end
local function strand(img, x, y, len, b)
  local o = L.rnd() * 6
  for s = 0, len do
    local xx = x + math.floor(math.sin((s + o) / 5) * 1.2)
    L.px(img, xx, y + s, M[L.clamp(b + (s > len * 0.6 and 1 or 0), 1, 6)])
    if s % 3 == 1 then L.px(img, xx + (s % 2 == 0 and 1 or -1), y + s, M[L.clamp(b + 1, 1, 6)]) end
  end
end
local function grass(img, x, y, h, b)
  for g = 0, 7 do
    local gx, gh = x - 9 + g * 2.5, L.irnd(3, h)
    for s = 0, gh do L.px(img, L.round(gx + s * s * 0.03 * (g % 2 == 0 and 1 or -1)), y - s, M[L.clamp(b + math.floor(s / gh * 2.6), 1, 6)]) end
  end
end
-- Side of a Line 4 carriage, for rbox.
local function carriage(w, h, dim)
  return function(u, v)
    local c
    if v < 2 then c = st(5 - dim) elseif v < h * 0.2 then c = st(4 - dim)
    elseif v < h * 0.58 then
      local k = u % 30
      c = (k > 4 and k < 24) and ((k == 5 or v < h * 0.2 + 1) and INK or L.noise(u, v, 8, 3) > 0.52 and INK or R.teal[2]) or st(4 - dim)
    elseif v < h * 0.68 then c = R.red[3 - math.min(1, dim)] elseif v < h * 0.9 then c = R.red[2 - math.min(1, dim)] else c = INK end
    if L.noise(u, v, 9, 4) * 0.6 + L.noise(u, v, 4, 5) * 0.4 > 0.64 and c ~= INK then c = R.rust[2] end
    if u == 0 or u == w - 1 then c = INK end
    return c
  end
end

-- SKY: overcast light, wraps every 640px ------------------------------------------------------------
if want("sky") then
  local W, H = 640, 448
  local img = new(W, H)
  local bands = { R.dusk[2], R.dusk[3], S[5], S[6], S[7] }
  for y = 0, H - 1 do for x = 0, W - 1 do
    local n = L.noise(x, y * 2.6, 64, 1, 10) * 0.6 + L.noise(x, y * 2.6, 32, 2, 20) * 0.3 + L.noise(x, y * 2.6, 16, 6, 40) * 0.1
    local v = y / H + (n - 0.5) * 0.5
    local dx, dy = x - 420, (y - 236)
    local d = math.sqrt(dx*dx + dy*dy)
    local i = v < 0.06 and 1 or v < 0.24 and 2 or v < 0.42 and 3 or v < 0.66 and 4 or 5
    if d < 92 and n > 0.3 then i = math.min(5, i + 1) end
    local c = bands[i]
    if d < 23 and n < 0.66 then c = d < 20 and R.steel[5] or S[7] end -- pale sun behind the haze
    L.px(img, x, y, c)
  end end
  save("sky", {{"sky", img}}, W, H)
end

-- Ruined tower with floors, windows and a broken crown -------------------------------------------------
local function tower(img, growth, x0, w, top, bottom, k, o)
  o = o or {}
  local lean = o.lean or 0
  for i = 0, w - 1 do
    local side = lean >= 0 and i / w or 1 - i / w
    local cut = math.floor((math.max(0, side - 0.35) * math.abs(lean) + L.noise(x0 + i, 0, 9, 11) * (o.rough or 14)) / 5) * 5
    local ty = top + cut
    for y = ty, bottom do
      local f, wx = (y - top) % (o.floor or 28), i % (o.bay or 17)
      local c = st(k)
      if i < 2 then c = st(k + 1) elseif i > w * 0.8 then c = st(k - 1) end
      if L.noise(x0 + i, y, 22, 12) > 0.62 then c = st(k - 1) end
      if f == 0 then c = st(k + 1) elseif f == 1 then c = st(k - 1) end
      local win = wx > 4 and wx < 13 and f > 7 and f < 21 and i > 3 and i < w - 5
      if win then
        local id = L.noise(i // (o.bay or 17), (y - top) // (o.floor or 28), 1, 13 + x0)
        c = st(k - 2)
        if id > 0.72 and (wx + f) % 9 < 4 then c = o.glass or R.teal[2] end
        if f == 8 then c = INK end
      elseif f == 21 and wx > 3 and wx < 14 then c = st(k + 1) end
      if y < ty + 26 and side > 0.35 and lean ~= 0 then -- floors torn open
        c = (f < 3 and st(k + 1)) or (wx < 2 and st(k)) or st(k - 2)
      end
      if y == ty then c = st(k + 1) end
      L.px(img, x0 + i, y, c)
    end
    if lean ~= 0 and side > 0.4 and i % 7 == 0 then for r = 1, L.irnd(3, 9) do L.px(img, x0 + i + r // 4, ty - r, R.rust[2]) end end -- rebar
    if growth and L.rnd() > 0.86 then strand(growth, x0 + i, ty + L.irnd(0, 3) * (o.floor or 28), L.irnd(6, 30), o.moss or 1) end
  end
end

-- SKYLINE: distant towers, 800 wide ----------------------------------------------------------------------
if want("skyline") then
  local W, H = 800, 448
  local img = new(W, H)
  L.seed(3)
  for _, t in ipairs{{20,46,150,60},{74,70,236,0},{160,38,96,-70},{214,84,210,50},{318,52,168,0},{384,62,250,-40},{462,44,120,80},{520,90,228,0},{626,50,176,-60},{690,86,246,40}} do
    for i = 0, t[2] - 1 do
      local s = t[4] >= 0 and i / t[2] or 1 - i / t[2]
      local ty = t[3] + math.floor((math.max(0, s - 0.4) * math.abs(t[4]) + L.noise(t[1] + i, 0, 8, 21) * 10) / 4) * 4
      for y = ty, H - 1 do
        local c = i < 2 and S[6] or i > t[2] * 0.75 and R.dusk[3] or S[5]
        if i % 7 > 2 and i % 7 < 6 and (y - t[3]) % 11 > 3 and (y - t[3]) % 11 < 9 and L.noise(i // 7, (y - t[3]) // 11, 1, 22) > 0.35 then c = R.dusk[3] end
        local fog = (y - 300) / 130 + (L.noise(t[1] + i, y * 2, 24, 23) - 0.5) * 0.5
        if fog > 0.75 then c = S[7] elseif fog > 0.32 then c = S[6] end
        L.px(img, t[1] + i, y, c)
      end
    end
  end
  for x = 0, W - 1 do -- fog bank closes the gaps between towers
    local top = 356 + math.floor(L.noise(x, 0, 40, 24, 20) * 26)
    for y = top, H - 1 do L.px(img, x, y, y < top + 10 and S[6] or S[7]) end
  end
  for i = 0, 60 do L.px(img, 337 + i // 30, 168 - i, R.dusk[3]) end -- mast
  save("skyline", {{"towers", img}}, W, H)
end

-- BLOCKS: ruined buildings across the road, 960 wide --------------------------------------------------------
if want("blocks") then
  local W, H = 960, 448
  local img, g = new(W, H), new(W, H)
  L.seed(8)
  tower(img, g, 0, 118, 176, 447, 4, { lean = 70, moss = 2 })
  tower(img, g, 176, 92, 238, 447, 4, { floor = 24, bay = 15, moss = 2 })
  tower(img, g, 268, 134, 132, 447, 4, { lean = -120, moss = 2 })
  tower(img, g, 470, 108, 210, 447, 4, { floor = 30, bay = 21, lean = 50, moss = 2 })
  tower(img, g, 640, 84, 154, 447, 4, { lean = 0, rough = 8, moss = 2 })
  tower(img, g, 724, 150, 254, 447, 4, { lean = -60, floor = 26, moss = 2 })
  -- Faded vertical HOTEL sign
  local G = { H={"1.1","1.1","111","1.1","1.1"}, O={"111","1.1","1.1","1.1","111"}, T={"111",".1.",".1.",".1.",".1."}, E={"111","1..","11.","1..","111"}, L={"1..","1..","1..","1..","111"} }
  L.rect(img, 718, 176, 16, 92, INK); L.rect(img, 719, 177, 14, 90, R.red[1]); L.rect(img, 719, 177, 14, 1, R.red[2])
  local y = 182
  for ch in ("HOTEL"):gmatch(".") do
    if y ~= 216 + 1 then for j, r in ipairs(G[ch]) do for i = 1, 3 do if r:sub(i, i) == "1" then L.rect(img, 721 + (i-1) * 3 + 1, y + (j-1) * 2, 3, 2, R.red[4]) end end end end
    y = y + 17
  end
  -- Water tank
  for yy = 118, 152 do for x = 664, 700 do L.px(img, x, yy, x < 667 and S[5] or x > 692 and S[3] or (yy % 9 == 0 and S[3]) or L.noise(x, yy, 8, 31) > 0.6 and R.rust[2] or S[4]) end end
  for i = 0, 18 do L.rect(img, 664 + i, 118 - i // 3, 37 - i * 2, 1, S[4]) end
  for x = 0, W - 1 do -- mist at street level
    local top = 398 + math.floor(L.noise(x, 0, 48, 32, 20) * 30)
    for yy = top, H - 1 do if yy > top + 9 or (x + yy) % 2 == 0 then L.px(img, x, yy, yy > top + 24 and S[5] or S[4]) end end
  end
  save("blocks", {{"buildings", img}, {"growth", g}}, W, H)
end

-- VIADUCT: the collapsed elevated line, nearest layer, 1280 wide ------------------------------------------------
if want("viaduct") then
  local W, H = 1280, 448
  local img, g = new(W, H), new(W, H)
  L.seed(12)
  local function pylon(x, top)
    for y = top, H - 1 do
      local hw = y < top + 26 and 34 - math.floor((y - top) * 0.62) or 17 + (y - top) // 70
      for i = -hw, hw do
        local c = i < -hw + 2 and S[4] or i > hw * 0.45 and S[2] or S[3]
        if L.noise(x + i, y, 18, 41) > 0.63 then c = S[2] end
        if (y - top) % 44 == 0 then c = INK elseif (y - top) % 44 == 1 then c = S[4] end
        if i == hw or i == -hw then c = INK end
        L.px(img, x + i, y, c)
      end
    end
    for _ = 1, 9 do strand(g, x + L.irnd(-30, 30), top + L.irnd(2, 20), L.irnd(20, 90), 1) end
  end
  local function deck(ax, ay, bx, by)
    local len, ang = math.sqrt((bx-ax)^2 + (by-ay)^2), math.deg(math.atan(by - ay, bx - ax))
    rbox(img, (ax + bx) / 2, (ay + by) / 2, ang, len, 34, function(u, v)
      local c = v < 2 and S[5] or v < 9 and S[3] or v == 9 and INK or v < 12 and S[4] or v < 27 and S[3] or S[2]
      if v > 12 and v < 27 and u % 40 < 3 then c = u % 40 == 0 and INK or S[4] end
      if v == 33 or v == 27 then c = INK end
      if L.noise(u, v, 13, 42) > 0.66 and v > 1 then c = v > 20 and R.rust[1] or S[2] end
      if v > 26 and v < 33 and u % 9 == 4 then c = R.rust[2] end
      return c
    end)
  end
  for _, x in ipairs{110, 420, 1010} do pylon(x, 240) end
  pylon(716, 300)
  deck(-10, 224, 640, 224); deck(664, 232, 806, 392); deck(930, 224, 1290, 224)
  for i = 0, 5 do -- torn rebar at both breaks
    for s = 0, 16 + i * 3 do L.px(img, 640 + s, 214 + i * 5 + math.floor(s * s * 0.03), R.rust[s % 5 == 0 and 4 or 3]); L.px(img, 930 - s, 212 + i * 5 + math.floor(s * s * 0.04), R.rust[3]) end
  end
  for x = 0, 640, 26 do L.rect(img, x, 196, 2, 12, S[3]) end; L.rect(img, 0, 196, 610, 2, S[4])
  for x = 940, 1279, 26 do L.rect(img, x, 196, 2, 12, S[3]) end; L.rect(img, 950, 196, 330, 2, S[4])
  -- A carriage hanging off the edge
  rbox(img, 862, 290, -63, 190, 46, carriage(190, 46, 1))
  rbox(img, 1090, 184, 0, 210, 44, carriage(210, 44, 1))
  L.line(img, 925, 206, 905, 216, INK); L.line(img, 925, 207, 905, 217, S[4])
  for x = 0, W - 1 do
    if (x < 640 or x > 930) and L.rnd() > 0.88 then strand(g, x, 240, L.irnd(5, 40), 1) end
    -- Rubble and wrecks along the kerb
    local h = math.floor((L.noise(x, 0, 26, 43, 49) * 0.7 + L.noise(x, 0, 7, 44, 183) * 0.3) * 62 - 6)
    for y = H - h, H - 1 do
      local n = L.noise(x, y, 7, 45) * 0.7 + L.noise(x, y, 3, 46) * 0.3
      L.px(img, x, y, y == H - h and S[4] or n > 0.6 and S[3] or n < 0.34 and INK or S[2])
    end
    if h > 8 and L.rnd() > 0.93 then grass(g, x, H - h, 9, 1) end
  end
  save("viaduct", {{"structure", img}, {"growth", g}}, W, H)
end

-- TILES: rows as in lib.lua. The second material is brick ruin -------------------------------------------------
if want("tiles") then
  local W, H = 256, 32 * L.ROWS
  local b, m = new(W, H), new(W, H)
  L.seed(6)
  for x = 0, W - 1 do for y = 0, 31 do
    -- Packed earth with stones
    local n = L.noise(x, y, 8, 51, 32, 4) * 0.6 + L.noise(x, y, 4, 52, 64, 8) * 0.4
    local earth = n > 0.68 and S[3] or n > 0.52 and R.coat[2] or n > 0.3 and R.coat[1] or INK
    L.px(b, x, y, earth); L.px(b, x, 64 + y, earth)
    -- Road: worn asphalt over kerb blocks over gravel
    local c = earth
    if y == 0 then c = L.noise(x, 0, 9, 53, 28) > 0.3 and S[6] or S[5]
    elseif y < 3 then c = S[4]
    elseif y < 9 then c = L.noise(x, y, 5, 54, 51) > 0.6 and S[2] or S[3]
    elseif y == 9 then c = INK
    elseif y < 19 then
      c = (x % 32 == 0 or y == 18) and INK or (y == 10 or x % 32 == 1) and S[5] or L.noise(x, y, 9, 55, 28) > 0.62 and S[3] or S[4]
    elseif y < 23 then c = (x * 7 + y * 3) % 11 < 4 and S[4] or (x * 5 + y) % 7 < 3 and S[3] or INK end
    L.px(b, x, 32 + y, c)
    -- Ruin wall: brick with plaster patches
    local row = y // 6
    local bx = (x + (row % 2) * 6) % 12
    local id = L.noise((x + (row % 2) * 6) // 12, row, 1, 56, 21)
    local w = (bx == 0 or y % 6 == 0) and INK or R.rust[id > 0.7 and 3 or id > 0.25 and 2 or 1]
    if y % 6 == 1 and bx > 0 and id > 0.45 then w = R.rust[3] end
    local pl = L.noise(x, y, 16, 57, 16, 2) * 0.7 + L.noise(x, y, 5, 58, 51) * 0.3
    if pl > 0.54 then w = pl > 0.57 and S[4] or S[2] end
    L.px(b, x, 224 + y, w)
    -- Ruin top: broken floor slab on the same wall
    if y < 9 then w = y == 0 and S[6] or y < 3 and S[5] or y < 7 and S[4] or y == 7 and S[2] or INK end
    if y < 9 and y > 1 and L.noise(x, y, 6, 59, 42) > 0.68 then w = S[3] end
    L.px(b, x, 192 + y, w)
  end end
  for _ = 1, 8 do local x, y = L.irnd(4, W - 5), 33; for _ = 1, L.irnd(5, 14) do L.px(b, x, y, INK); y = y + 1; x = x + L.irnd(-1, 1) end end
  for x = 20, W - 1, 64 do for i = 0, 5 do L.px(b, x + i * 3, 201, R.rust[4]); L.px(b, x + i * 3, 202 + i % 3, R.rust[3]) end end
  for x = 0, W - 1 do -- moss, thinner than underground
    for _, r in ipairs{{32, 32}, {192, 128}} do
      local row = r[1]
      local k = L.noise(x, r[2], 20, 60, 12) * 0.7 + L.noise(x, r[2], 6, 61, 42) * 0.3
      if k > 0.56 then
        local d = math.floor((k - 0.56) * 34)
        for y = 0, d do L.px(m, x, row + y, M[y == 0 and (L.rnd() > 0.7 and 6 or 5) or y < d * 0.5 and 4 or 3]) end
        if d > 4 and L.rnd() > 0.8 then strand(m, x, row + d, L.irnd(4, 12), 2) end
      end
    end
  end
  for y = 0, 31 do -- edges
    local w = 2 + math.floor(L.noise(3, y, 6, 62, nil, 5) * 3)
    L.px(b, 0, 96 + y, S[4]); for i = 1, w do L.px(b, i, 96 + y, S[3]) end
    L.px(b, 63, 96 + y, INK); for i = 1, w do L.px(b, 63 - i, 96 + y, S[2]) end
  end
  for i = 2, 7 do -- plants and litter that sit on the ground
    local cx = i * 32 + 16
    if i < 5 then grass(m, cx, 127, 6 + i * 2, 3); if i == 4 then grass(m, cx - 6, 127, 8, 2) end
    elseif i == 5 then for r = 0, 7 do local x, y = cx - 13 + r * 3 + L.irnd(0, 2), 124 + r % 3; L.rect(b, x, y, L.irnd(3, 5), 128 - y, S[3]); L.rect(b, x, y, 3, 1, S[5]) end
    elseif i == 6 then grass(m, cx - 4, 127, 14, 3); for f = 0, 3 do L.px(m, cx - 10 + f * 4, 112 + f % 2 * 3, R.red[4]); L.px(m, cx - 9 + f * 4, 113 + f % 2 * 3, R.red[3]) end
    else L.rect(b, cx - 8, 120, 9, 8, R.rust[2]); L.rect(b, cx - 8, 120, 9, 1, R.rust[4]); L.rect(b, cx + 3, 124, 8, 4, S[5]); L.px(b, cx + 3, 125, S[7]); grass(m, cx, 127, 6, 2) end
  end
  L.walkway(b, 256, "plank", R.coat, R.steel, 72)
  L.brittle(b, 288, S, R.rust[3], 82)
  save("tiles", {{"ground", b}, {"growth", m}}, W, H)
end

-- PROPS atlas, 320x192 -------------------------------------------------------------------------------------------
if want("props") then
  local W, H = 320, 192
  local img, g = new(W, H), new(W, H)
  L.seed(15)
  -- Wrecked car you can stand on (0,0 72x36): roof is flat at y=4
  for y = 4, 35 do for x = 0, 71 do
    local c
    local roof = x > 15 and x < 54
    local cab = x > 12 - (y - 4) * 0.5 and x < 56 + (y - 4) * 0.7
    if y < 17 then
      if cab and x > 5 and x < 66 then
        c = R.teal[y < 6 and 5 or 3]
        if y > 7 and y < 16 and ((x > 14 and x < 33) or (x > 37 and x < 56)) then c = L.noise(x, y, 6, 71) > 0.5 and INK or (x + y) % 13 < 4 and R.teal[4] or R.teal[1] end
      end
    elseif y < 30 and x > 0 and x < 71 then
      c = R.teal[y < 19 and 5 or y < 24 and 4 or y < 28 and 3 or 2]
      if x == 35 or x == 14 or x == 57 then c = R.teal[1] end
      if y > 20 and y < 24 and (x < 5 or x > 67) then c = R.steel[5] end
    end
    for _, wx in ipairs{15, 56} do
      local d = math.sqrt((x - wx)^2 + (y - 29)^2)
      if d < 8.5 then c = INK end
      if d < 6.6 then c = S[2] end
      if d < 3.6 then c = d < 1.6 and INK or R.steel[3] end
      if y > 34 then c = d < 8 and INK or nil end
    end
    if c and c ~= INK and y < 30 then local n = L.noise(x, y, 9, 72) * 0.6 + L.noise(x, y, 4, 73) * 0.4; if n > 0.55 then c = R.rust[n > 0.66 and 4 or y > 24 and 2 or 3] end end
    if c then L.px(img, x, y, c) end
  end end
  L.outline(img, INK)
  for x = 18, 52 do if L.noise(x, 0, 7, 74) > 0.5 then L.px(g, x, 4, M[5]); L.px(g, x, 5, M[4]); if L.rnd() > 0.75 then strand(g, x, 5, L.irnd(3, 10), 3) end end end
  -- Leaning street lamp (72,0 56x160)
  local p = new(W, H)
  for i = 0, 150 do local x = 84 + math.floor((150 - i) * 0.07 * (150 - i) / 60); L.rect(p, x, i + 9, 4, 1, S[3]); L.px(p, x, i + 9, S[5]); if i % 38 < 3 then L.rect(p, x - 1, i + 9, 6, 1, S[4]) end end
  for i = 0, 20 do L.rect(p, 106 + i, 8 - i // 7, 1, 3, S[4]) end
  L.rect(p, 118, 6, 9, 5, S[3]); L.rect(p, 119, 11, 7, 1, S[1]); L.rect(p, 80, 152, 12, 8, S[3]); L.rect(p, 80, 152, 12, 1, S[5])
  -- Traffic light (128,0 40x128)
  L.rect(p, 146, 40, 4, 88, S[3]); L.rect(p, 146, 40, 1, 88, S[5]); L.rect(p, 140, 2, 16, 40, S[2]); L.rect(p, 140, 2, 16, 1, S[4]); L.rect(p, 140, 2, 1, 40, S[4])
  for i, c in ipairs{R.red[2], R.rust[2], R.teal[3]} do for y = -4, 4 do for x = -4, 4 do if x*x + y*y < 19 then L.px(p, 148 + x, 9 + (i-1) * 12 + y, (x + y < -4) and S[5] or c) end end end end
  for i = 0, 20 do L.px(p, 156 + i // 2, 20 + i, INK) end
  L.rect(p, 141, 124, 14, 4, S[3])
  -- Bus shelter (168,0 104x80)
  L.rect(p, 170, 6, 100, 6, S[4]); L.rect(p, 170, 6, 100, 1, S[6]); L.rect(p, 170, 11, 100, 1, INK)
  for _, x in ipairs{174, 220, 262} do L.rect(p, x, 12, 4, 68, S[3]); L.rect(p, x, 12, 1, 68, S[5]) end
  for y = 16, 62 do for x = 178, 261 do if x < 220 or x > 223 then
    local n = L.noise(x, y, 14, 75)
    if n < 0.56 then L.px(p, x, y, (x + y) % 31 < 5 and R.teal[3] or R.teal[2]) end
  end end end
  L.rect(p, 184, 58, 70, 4, R.coat[3]); L.rect(p, 184, 58, 70, 1, R.coat[5]); L.rect(p, 190, 62, 3, 18, S[3]); L.rect(p, 244, 62, 3, 18, S[3])
  -- Road sign (272,0 40x72) and tyres (272,80 48x32)
  L.rect(p, 290, 26, 3, 46, S[4]); L.rect(p, 290, 26, 1, 46, S[6])
  for y = 0, 24 do for x = -y // 2 - 1, y // 2 + 1 do L.px(p, 291 + x, 4 + y, (math.abs(x) > y / 2 - 2 or y > 22) and R.red[3] or L.noise(x + 20, y, 5, 76) > 0.62 and R.rust[3] or S[6]) end end
  L.rect(p, 290, 13, 3, 8, S[2]); L.rect(p, 290, 23, 3, 2, S[2])
  for _, t in ipairs{{284,104},{304,104},{294,92}} do for y = -7, 7 do for x = -10, 10 do
    local d = math.sqrt((x / 10)^2 + (y / 7)^2)
    if d < 1 then L.px(p, t[1] + x, t[2] + y, d > 0.82 and INK or d > 0.45 and (y < -2 and S[4] or (x + 20) % 4 == 0 and S[1] or S[2]) or INK) end
  end end end
  L.outline(p, INK)
  img:drawImage(p, Point(0, 0))
  for _, x in ipairs{176, 190, 206, 228, 240, 258} do strand(g, x, 9, L.irnd(8, 34), 3) end
  for y = 40, 150 do local x = 88 + L.round(math.sin(y / 9) * 4); L.px(g, x, y, M[4]); if y % 6 == 0 then L.rect(g, x - 1, y, 3, 2, M[4]) end end
  -- Shutter segment (0,64 32x64), tiles vertically
  for y = 0, 63 do for x = 0, 31 do
    local v = y % 8
    local c = v == 0 and INK or v == 1 and S[6] or v < 5 and S[4] or S[3]
    if x < 3 or x > 28 then c = (x == 0 or x == 31) and INK or (x == 1 or x == 29) and S[5] or S[2] end
    if L.noise(x, y, 8, 77, 4, 8) > 0.58 and v > 0 then c = R.rust[v < 3 and 4 or 2] end
    if y > 26 and y < 38 and x > 2 and x < 29 then c = (x + y) % 12 < 6 and R.glow[1] or INK end
    L.px(img, x, 64 + y, c)
  end end
  save("props", {{"props", img}, {"growth", g}}, W, H, {
    car = {0,0,72,37}, shutter = {0,64,32,64}, streetlamp = {72,0,56,161}, traffic = {128,0,40,129},
    shelter = {168,0,104,81}, sign = {272,0,40,73}, tyres = {272,80,48,33},
  })
end

-- SCRAPYARD: one 640x448 scene for the locked arena camera ----------------------------------------------------------
if want("yard") then
  local W, H = 640, 448
  local back, front, crane, g = new(W, H), new(W, H), new(W, H), new(W, H)
  L.seed(27)
  local function piece(img, x, y, dim)
    local kind, a = L.irnd(1, 8), L.irnd(-50, 50)
    local ramp = ({ S, S, R.rust, R.steel, R.teal, R.red, R.coat })[L.irnd(1, 7)]
    local n = #ramp
    local base = L.clamp(math.floor(n * 0.55) - dim + 1, 2, n - 1)
    if kind <= 3 then -- panels and beams
      local w, h = kind == 3 and L.irnd(44, 80) or L.irnd(18, 40), kind == 3 and 6 or L.irnd(12, 24)
      local salt = L.irnd(1, 90)
      rbox(img, x, y, a, w, h, function(u, v)
        if u == 0 or v == h - 1 or u == w - 1 then return INK end
        if v < 2 then return ramp[math.min(n, base + 1)] end
        if L.noise(u, v, 6, salt) > 0.62 then return R.rust[math.max(1, 3 - dim)] end
        return ramp[v > h * 0.65 and base - 1 or base]
      end)
    elseif kind == 4 then -- tyre
      local r = L.irnd(9, 14)
      for j = -r, r do for i = -r, r do local d = math.sqrt(i*i + j*j); if d < r then L.px(img, x + i, y + j, d > r - 1.2 and INK or d < r * 0.35 and INK or d < r * 0.55 and st(4 - dim) or (j < -r * 0.4 and st(4 - dim) or st(2))) end end end
    elseif kind == 5 then -- car shell
      local w, h = 62, 26
      rbox(img, x, y, a * 0.4, w, h, function(u, v)
        if v < 10 and (u < 12 - v * 0.6 or u > 48 + v * 0.6) then return nil end
        if v > 21 and (math.abs(u - 14) > 6 and math.abs(u - 48) > 6) then return nil end
        if v > 21 then return INK end
        if v > 2 and v < 10 and ((u > 14 and u < 29) or (u > 32 and u < 47)) then return INK end
        if L.noise(u, v, 8, x) > 0.6 then return R.rust[math.max(1, 3 - dim)] end
        return (v < 2 or v == 10) and ramp[math.min(n, base + 1)] or ramp[v > 16 and base - 1 or base]
      end)
    elseif kind == 6 then -- gear
      local r = L.irnd(10, 17)
      for j = -r, r do for i = -r, r do
        local d, an = math.sqrt(i*i + j*j), math.atan(j, i)
        if d < (math.sin(an * 9) > 0 and r or r - 3) then L.px(img, x + i, y + j, d < r * 0.3 and INK or (i + j < -r * 0.6) and R.steel[4 - dim] or d > r - 5 and R.steel[2] or R.steel[3 - math.min(1, dim)]) end
      end end
    elseif kind == 7 then L.limb(img, x - 22, y - a * 0.4, x + 22, y + a * 0.4, 5, 5, R.rust, -0.2 - dim * 0.12)
    else -- crushed cube
      local s = L.irnd(22, 34)
      rbox(img, x, y, a * 0.3, s, s, function(u, v) if u == 0 or v == 0 or u == s - 1 or v == s - 1 then return INK end; local q = L.noise(u, v, 5, x); return v < 3 and ramp[math.min(n, base + 1)] or q > 0.62 and R.rust[2] or q < 0.35 and ramp[base - 1] or ramp[base] end)
    end
  end
  local function heap(img, dim, hi, lo, count, salt)
    local function surf(x) local e = math.abs(x - 320) / 320; return H - (lo + (hi - lo) * e ^ 1.7 + (L.noise(x, 0, 60, salt) - 0.5) * 50) end
    for x = 0, W - 1 do for y = math.floor(surf(x)) + 8, H - 1 do L.px(img, x, y, dim > 0 and S[2] or INK) end end
    local list = {}
    for _ = 1, count do local x = L.irnd(-10, W + 10); list[#list+1] = { x, L.lerp(surf(x) + 6, H + 4, L.rnd() ^ 1.1) } end
    table.sort(list, function(a, b) return a[2] < b[2] end)
    for _, q in ipairs(list) do piece(img, q[1], math.floor(q[2]), dim) end
    for _ = 1, 26 do local x = L.irnd(4, W - 5); strand(g, x, math.floor(surf(x)) + L.irnd(4, 40), L.irnd(6, 26), dim > 0 and 1 or 2) end
  end
  -- Crane: lattice mast, boom, magnet
  local function lattice(x0, y0, x1, y1, w)
    local len = math.sqrt((x1-x0)^2 + (y1-y0)^2)
    rbox(crane, (x0 + x1) / 2, (y0 + y1) / 2, math.deg(math.atan(y1 - y0, x1 - x0)), len, w, function(u, v)
      if v < 2 then return S[4] elseif v > w - 3 then return S[2] end
      local k = u % (w * 2)
      local d = k < w and k or w * 2 - k
      if math.abs(d - v) < 1.6 then return S[3] end
    end)
  end
  lattice(478, 448, 478, 84, 26); lattice(120, 74, 590, 74, 20)
  L.line(crane, 478, 28, 150, 66, S[3]); L.line(crane, 478, 28, 586, 66, S[3]); L.rect(crane, 474, 26, 8, 42, S[3]); L.rect(crane, 474, 26, 2, 42, S[4])
  L.rect(crane, 560, 80, 34, 26, S[2]); L.rect(crane, 560, 80, 34, 2, S[4])
  for y = 84, 116 do for x = 440, 468 do L.px(crane, x, y, (x == 440 or y == 84) and S[5] or (y > 89 and y < 104 and x < 462) and R.teal[y < 96 and 3 or 2] or x == 468 and INK or S[3]) end end -- cab
  for y = 84, 178 do L.px(crane, 206, y, INK); L.px(crane, 207, y, S[4]) end
  for y = 0, 15 do local w = 14 + math.min(8, y); L.rect(crane, 206 - w, 178 + y, w * 2, 1, y < 2 and S[6] or y > 12 and S[2] or S[4]); L.px(crane, 206 - w, 178 + y, INK); L.px(crane, 206 + w, 178 + y, INK) end
  for i = 0, 5 do L.rect(crane, 188 + i * 7, 189, 3, 4, R.glow[1]) end
  L.line(crane, 206, 194, 206, 200, INK)
  piece(crane, 202, 210, 1)
  L.outline(crane, INK)
  heap(back, 1, 270, 96, 330, 81)
  heap(front, 0, 150, 26, 120, 82)
  -- Push both heaps into shadow so the fight in front stays readable. Rust loses its orange:
  -- in this game bright orange only ever means danger.
  local function shadow(img, map)
    local swap = {}
    for name, steps in pairs(map) do for i, c in ipairs(R[name]) do local to = steps[math.min(i, #steps)]; swap[c] = R[to[1]][to[2]] end end
    for y = 0, H - 1 do for x = 0, W - 1 do local c = img:getPixel(x, y); if swap[c] then img:drawPixel(x, y, swap[c]) end end end
  end
  local s1, s2, s3, r1, r2 = {"stone",1}, {"stone",2}, {"stone",3}, {"rust",1}, {"rust",2}
  local d1, d2 = {"dusk",1}, {"dusk",2}
  shadow(back, { stone = {s2,s2,s3,s3,s3,s3,s3}, rust = {s2,r1,r2,r2,r2}, steel = {s2,s2,s3,s3,s3,s3}, teal = {s2,s2,s2,{"teal",2},{"teal",2},s3}, red = {s2,{"red",1},{"red",1},{"red",2}}, coat = {s2,s2,{"coat",2},{"coat",2},s3,s3} })
  shadow(front, { stone = {s1,s1,s2,s2,s3,s3,s3}, rust = {s1,s1,r1,r1,r2}, steel = {s1,s1,s2,s2,s3,s3}, teal = {s1,s1,{"teal",1},{"teal",1},{"teal",2},{"teal",2}}, red = {s1,s1,{"red",1},{"red",1}}, coat = {s1,s1,{"coat",1},{"coat",2},{"coat",2},{"coat",2}} })
  save("yard", {{"crane", crane}, {"far heap", back}, {"near heap", front}, {"growth", g}}, W, H)
end

-- GATE: the yard's entrance post, covering the seam between the street and the arena (56x448) -----------------------------
if want("gate") then
  local W, H = 56, 448
  local img, g = new(W, H), new(W, H)
  L.seed(31)
  for y = 0, H - 1 do for x = 0, W - 1 do
    local c = x < 3 and S[5] or x > 42 and S[2] or S[3]
    if (y + 20) % 56 == 0 then c = INK elseif (y + 20) % 56 == 1 then c = S[5] end
    if L.noise(x, y, 16, 101) > 0.6 then c = S[2] end
    if L.noise(x, y, 11, 102) * 0.7 + L.noise(x, y, 4, 103) * 0.3 > 0.68 then c = R.rust[2] end
    if x > 14 and x < 40 and y > 180 and (x - 14) % 5 == 0 then c = S[1] end -- shutter runners
    if x == 0 or x == W - 1 then c = INK end
    if y > 424 then c = (x + y) % 14 < 7 and R.glow[1] or S[1]; if L.noise(x, y, 6, 104) > 0.6 then c = S[3] end end
    L.px(img, x, y, c)
  end end
  for _, p in ipairs{{8, 210}, {8, 300}, {8, 390}} do L.rect(img, p[1], p[2], 3, 3, S[6]); L.rect(img, p[1] + 36, p[2], 3, 3, S[5]) end
  for _ = 1, 16 do strand(g, L.irnd(3, 52), L.irnd(150, 300), L.irnd(16, 70), 2) end
  save("gate", {{"post", img}, {"growth", g}}, W, H)
end

-- MIST: stepped transparency, 512x96 ------------------------------------------------------------------------------------
if want("mist") then
  local W, H = 512, 96
  local img = new(W, H)
  for y = 0, H - 1 do for x = 0, W - 1 do
    local n = L.noise(x, y * 2.4, 64, 91, 8) * 0.65 + L.noise(x, y * 2.4, 32, 92, 16) * 0.35
    local v = n * math.sin(y / H * math.pi)
    local a = v > 0.56 and 62 or v > 0.44 and 40 or v > 0.32 and 20 or 0
    if a > 0 then img:drawPixel(x, y, app.pixelColor.rgba(143, 154, 148, a)) end
  end end
  save("mist", {{"mist", img}}, W, H)
end
