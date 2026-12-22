-- Shared palette and drawing helpers. Ramps run dark to light.
local L = {}
L.hex = {
  ink   = {"0b0d10"},
  stone = {"14181c","1d2328","2a3137","3a444a","4f5b60","6b7778","8f9a94"},
  moss  = {"18231e","25372a","375031","526b38","788842","a7ad5a"},
  rust  = {"28161a","45241f","6e3826","98502e","bd7741"},
  teal  = {"0d2529","153d43","206066","388a87","72c2b0","c8f0dc"},
  coat  = {"1d191c","322a2a","4c3f37","6c5a47","90795a","b89f76"},
  red   = {"351219","621d2a","943039","c8564c"},
  steel = {"1f252c","39434c","5b6872","8b989d","c3cdc9","f2f5e8"},
  alarm = {"7a2f16","e0601f","ff8a3c"},
  glow  = {"b88a4a","ffe3a0"},
  dusk  = {"191a28","292c40","454d63"},
}
L.order = {"ink","stone","moss","rust","teal","coat","red","steel","alarm","glow","dusk"}
L.ramp = {}
L.palette = Palette(1)
do
  local all = {}
  for _, name in ipairs(L.order) do
    L.ramp[name] = {}
    for i, h in ipairs(L.hex[name]) do
      local r, g, b = tonumber(h:sub(1,2),16), tonumber(h:sub(3,4),16), tonumber(h:sub(5,6),16)
      L.ramp[name][i] = app.pixelColor.rgba(r, g, b, 255)
      all[#all+1] = Color{ r=r, g=g, b=b }
    end
  end
  L.palette:resize(#all + 1)
  L.palette:setColor(0, Color{ r=0, g=0, b=0, a=0 })
  for i, c in ipairs(all) do L.palette:setColor(i, c) end
  L.count = #all
end
L.INK = L.ramp.ink[1]

local seed = 1
function L.seed(n) seed = n * 7919 + 17 end
function L.rnd() seed = (seed * 48271) % 2147483647; return seed / 2147483647 end
function L.irnd(a, b) return a + math.floor(L.rnd() * (b - a + 1)) end
function L.clamp(v, a, b) return math.max(a, math.min(b, v)) end
function L.lerp(a, b, t) return a + (b - a) * t end
function L.round(v) return math.floor(v + 0.5) end

function L.px(img, x, y, c)
  x, y = math.floor(x), math.floor(y)
  if x >= 0 and y >= 0 and x < img.width and y < img.height then img:drawPixel(x, y, c) end
end
function L.at(img, x, y)
  if x < 0 or y < 0 or x >= img.width or y >= img.height then return 0 end
  return img:getPixel(x, y)
end
function L.solid(img, x, y) return app.pixelColor.rgbaA(L.at(img, x, y)) > 0 end
function L.rect(img, x, y, w, h, c)
  for j = y, y + h - 1 do for i = x, x + w - 1 do L.px(img, i, j, c) end end
end
function L.line(img, x0, y0, x1, y1, c)
  local n = math.max(math.abs(x1 - x0), math.abs(y1 - y0), 1)
  for i = 0, n do L.px(img, L.round(L.lerp(x0, x1, i / n)), L.round(L.lerp(y0, y1, i / n)), c) end
end

-- Smooth value noise that wraps every `wrap` cells, for tileable clusters.
function L.noise(x, y, cell, salt, wrapx, wrapy)
  local function h(i, j)
    if wrapx then i = i % wrapx end
    if wrapy then j = j % wrapy end
    local n = math.sin(i * 127.1 + j * 311.7 + salt * 74.7) * 43758.5453
    return n - math.floor(n)
  end
  local fx, fy = x / cell, y / cell
  local ix, iy = math.floor(fx), math.floor(fy)
  local tx, ty = fx - ix, fy - iy
  tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
  return L.lerp(L.lerp(h(ix, iy), h(ix + 1, iy), tx), L.lerp(h(ix, iy + 1), h(ix + 1, iy + 1), tx), ty)
end

-- Light comes from above and slightly in front, so flipping the sprite still looks right.
local LX, LY, LZ = 0.34, -0.74, 0.58
function L.shade(ramp, nx, ny, bias)
  local nz = math.sqrt(math.max(0, 1 - nx * nx - ny * ny))
  local l = L.clamp((nx * LX + ny * LY + nz * LZ + 0.42) / 1.42 + (bias or 0), 0, 0.999)
  return 1 + math.floor(l * #ramp)
end

-- Tapered rounded limb. detail(t, s, index) may return a colour (t along, s across -1..1).
function L.limb(img, ax, ay, bx, by, r1, r2, ramp, bias, detail)
  local dx, dy = bx - ax, by - ay
  local len2 = math.max(dx * dx + dy * dy, 0.001)
  local len, R = math.sqrt(len2), math.max(r1, r2) + 1
  for y = math.floor(math.min(ay, by) - R), math.ceil(math.max(ay, by) + R) do
    for x = math.floor(math.min(ax, bx) - R), math.ceil(math.max(ax, bx) + R) do
      local px, py = x + 0.5 - ax, y + 0.5 - ay
      local t = L.clamp((px * dx + py * dy) / len2, 0, 1)
      local r = L.lerp(r1, r2, t)
      local nx, ny = (px - dx * t) / r, (py - dy * t) / r
      if nx * nx + ny * ny <= 1 then
        local i = L.shade(ramp, nx, ny, bias)
        local s = (px * -dy + py * dx) / len / r
        L.px(img, x, y, (detail and detail(t, s, i)) or ramp[i])
      end
    end
  end
end

-- Filled polygon. fill(x, y) returns a colour.
function L.poly(img, pts, fill)
  local y0, y1 = 1e9, -1e9
  for _, p in ipairs(pts) do y0 = math.min(y0, p[2]); y1 = math.max(y1, p[2]) end
  for y = math.floor(y0), math.ceil(y1) do
    local xs, cy = {}, y + 0.5
    for i = 1, #pts do
      local a, b = pts[i], pts[i % #pts + 1]
      if (a[2] <= cy) ~= (b[2] <= cy) then xs[#xs+1] = a[1] + (cy - a[2]) / (b[2] - a[2]) * (b[1] - a[1]) end
    end
    table.sort(xs)
    for i = 1, #xs - 1, 2 do
      for x = math.ceil(xs[i] - 0.5), math.floor(xs[i+1] - 0.5) do
        local c = fill(x, y, (x + 0.5 - xs[i]) / math.max(1, xs[i+1] - xs[i]))
        if c then L.px(img, x, y, c) end
      end
    end
  end
end

-- Draw a character-map stamp.
function L.stamp(img, rows, key, x, y)
  for j, row in ipairs(rows) do
    for i = 1, #row do
      local c = key[row:sub(i, i)]
      if c then L.px(img, x + i - 1, y + j - 1, c) end
    end
  end
end
-- Dark contour just outside a part, so overlapping parts separate cleanly.
function L.outline(img, color)
  if img:isEmpty() then return end
  local src, b = img:clone(), img:shrinkBounds()
  for y = math.max(0, b.y - 1), math.min(img.height - 1, b.y + b.height) do for x = math.max(0, b.x - 1), math.min(img.width - 1, b.x + b.width) do
    if not L.solid(src, x, y) and (L.solid(src, x-1, y) or L.solid(src, x+1, y) or L.solid(src, x, y-1) or L.solid(src, x, y+1)) then
      img:drawPixel(x, y, color)
    end
  end end
end

-- Save a one-frame file as art/<name>.aseprite. layers: { {"name", image}, ... }, bottom first.
-- slices: { name = {x, y, w, h}, ... } names the pictures on a props sheet; the game looks them up by name.
function L.save(root, name, layers, w, h, slices)
  local spr = Sprite(w, h, ColorMode.RGB)
  spr:setPalette(L.palette)
  for i, l in ipairs(layers) do
    local layer = i == 1 and spr.layers[1] or spr:newLayer()
    layer.name = l[1]
    spr:newCel(layer, 1, l[2], Point(0, 0))
  end
  local names = {}
  for n in pairs(slices or {}) do names[#names+1] = n end
  table.sort(names)
  for _, n in ipairs(names) do local r = slices[n]; spr:newSlice(Rectangle(r[1], r[2], r[3], r[4])).name = n end
  spr:saveAs(root .. "/art/" .. name .. ".aseprite")
  spr:close()
  print(name)
end

-- Tile sheets are 8 tiles wide and repeat every 8 columns. Every area's sheet uses these rows (32px each):
-- 0 fill, 1 walkable top, 2 underside, 3 left edge / right edge / six plants or bits of litter,
-- 4 growth hanging from ceilings, 5 decals over the fill, 6 and 7 top and fill of a second material,
-- 8 thin platform (left end, six middles, right end), 9 the same but crumbling.
L.ROWS = 10

-- Row 8: a thin platform you can jump up through. kind "steel" is a riveted walkway, "plank" is scaffolding.
-- c = ramp for the deck, d = ramp for what holds it up. Drawn with its walking edge at y.
function L.walkway(img, y, kind, c, d, salt)
  local W, n, k = 256, #c, #d
  for x = 0, W - 1 do
    local col, u = x // 32, x % 32
    local wear = L.noise(x, 1, 9, salt, 28)
    local endcap = (col == 0 and u < 3) or (col == 7 and u > 28)
    if kind == "steel" then
      L.px(img, x, y, c[wear > 0.7 and n - 1 or n]); L.px(img, x, y + 1, c[n - 2 + (x % 4 == 0 and 1 or 0)])
      for j = 2, 5 do L.px(img, x, y + j, c[(wear > 0.62 and j < 5) and n - 3 or n - 2]) end
      L.px(img, x, y + 6, c[1]); L.px(img, x, y + 7, L.INK)
      if x % 8 == 4 then L.px(img, x, y + 3, c[n]); L.px(img, x, y + 4, c[1]) end
      if wear > 0.66 then for j = 3, 5 do L.px(img, x, y + j, L.ramp.rust[2 + (j + x) % 2]) end end
      -- lattice under the deck
      local t = x % 16; local a, b = y + 8 + (t < 8 and t or 15 - t) , y + 15
      L.px(img, x, a, d[k - 2]); if t ~= 7 and t ~= 8 then L.px(img, x, a + 1, d[1]) end
      L.px(img, x, b, d[k - 3 > 0 and k - 3 or 1]); L.px(img, x, b + 1, L.INK)
    else
      local plank = (x + math.floor(L.noise(x // 32, 3, 1, salt, 8) * 11)) % 27
      local g = L.noise(x, 2, 11, salt + 1, 23)
      L.px(img, x, y, c[plank == 0 and 1 or g > 0.6 and n or n - 1])
      for j = 1, 4 do L.px(img, x, y + j, plank == 0 and L.INK or c[(L.noise(x, j * 5, 7, salt + 2, 37) > 0.6 and n - 3 or n - 2)]) end
      L.px(img, x, y + 5, c[1]); L.px(img, x, y + 6, L.INK)
      if plank == 3 or plank == 24 then L.px(img, x, y + 2, L.ramp.steel[4]) end
      if u == 8 or u == 9 or u == 22 or u == 23 then for j = 7, 10 do L.px(img, x, y + j, d[(u % 2 == 0) and k - 2 or 1]) end end
      L.px(img, x, y + 11, d[k - 2]); L.px(img, x, y + 12, d[1]); L.px(img, x, y + 13, L.INK)
    end
    if endcap then for j = 0, 9 do L.px(img, x, y + j, (u == 0 or u == 31) and L.INK or c[j == 0 and n or 2]) end end
  end
  for j = 0, 17 do for _, x in ipairs{0, W - 1} do if j > 8 then img:drawPixel(x, y + j, 0) end end end
end
-- Row 9: a slab that will not hold for long: split, sagging, bits already gone. c = ramp of the slab, f = colour of the filling.
function L.brittle(img, y, c, f, salt)
  local W, n = 256, #c
  for x = 0, W - 1 do
    local crack = L.noise(x, 7, 5, salt, 51) > 0.78 or x % 32 == 0
    local thick = 7 + math.floor(L.noise(x, 9, 5, salt + 1, 51) * 7)
    for j = 0, thick do
      local v = L.noise(x, j * 1.6, 6, salt + 2, 43)
      local i = j == 0 and n or j == 1 and n - 1 or v > 0.62 and n - 3 or n - 2
      local e = crack and j > (x % 3) or j == thick
      L.px(img, x, y + j, e and L.INK or (j > 4 and v > 0.55) and f or c[math.max(1, i)])
    end
    if L.noise(x, 3, 4, salt + 3, 64) > 0.8 then img:drawPixel(x, y, 0); L.px(img, x, y + 1, c[n - 1]) end
    if x % 11 == 5 then for j = 1, 5 + x % 4 do L.px(img, x + math.floor(j / 3), y + thick + j, L.ramp.rust[j % 2 == 0 and 4 or 3]) end end
  end
end
return L
