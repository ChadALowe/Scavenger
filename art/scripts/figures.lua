-- Helpers for drawing figures out of limbs and plates, one image per layer and frame:
--   local F = dofile(ROOT .. "/art/scripts/figures.lua")(ROOT, ONLY)
-- Positions are px from the figure's feet: x to the front (right), y up, angles anticlockwise. F.build sets where the feet are on the canvas, F.feet does it for a single picture.
return function(ROOT, ONLY)
  local L = dofile(ROOT .. "/art/scripts/lib.lua")
  local R, INK = L.ramp, L.INK
  local HOT, CORE, DIM = R.alarm[3], R.glow[2], R.alarm[2]
  local OX, OY = 0, 0
  local function feet(x, y) OX, OY = x, y end
  local function X(x) return OX + x end
  local function Y(y) return OY - y end
  local function rad(a) return a * math.pi / 180 end
  local function pol(x, y, a, d) return x + math.cos(rad(a)) * d, y + math.sin(rad(a)) * d end
  local function limb(img, ax, ay, bx, by, ...) L.limb(img, X(ax), Y(ay), X(bx), Y(by), ...) end
  local function ik(ax, ay, bx, by, l1, l2, bend)
    local dx, dy = bx - ax, by - ay
    local d = L.clamp(math.sqrt(dx*dx + dy*dy), math.abs(l1 - l2) + 0.05, l1 + l2 - 0.05)
    local base = math.atan(dy, dx)
    local a = math.acos(L.clamp((l1*l1 + d*d - l2*l2) / (2*l1*d), -1, 1))
    return ax + math.cos(base + a*bend) * l1, ay + math.sin(base + a*bend) * l1, ax + math.cos(base) * d, ay + math.sin(base) * d
  end
  -- Rotated box centred on (cx, cy). fn(u, v) gets coordinates from the top-left corner.
  local function rbox(img, cx, cy, ang, w, h, fn)
    local ca, sa, r = math.cos(rad(ang)), math.sin(rad(ang)), math.ceil(math.sqrt(w*w + h*h) / 2) + 1
    local px, py = X(cx), Y(cy)
    for y = math.floor(py - r), math.ceil(py + r) do for x = math.floor(px - r), math.ceil(px + r) do
      local dx, dy = x + 0.5 - px, y + 0.5 - py
      local u, v = dx * ca - dy * sa + w / 2, dx * sa + dy * ca + h / 2
      if u >= 0 and u < w and v >= 0 and v < h then
        local c = fn(math.floor(u), math.floor(v))
        if c then L.px(img, x, y, c) end
      end
    end end
  end
  local function dot(img, x, y, w, h, c) L.rect(img, L.round(X(x) - w / 2), L.round(Y(y) - h / 2), w, h, c) end
  -- Bevelled metal plate with rust, for rbox.
  local function plate(w, h, ramp, base, salt, rust)
    return function(u, v)
      local c = ramp[L.clamp(base + (v < h * 0.3 and 1 or v > h * 0.75 and -1 or 0), 1, #ramp)]
      if v == 0 or u == 0 then c = ramp[math.min(#ramp, base + 2)] elseif v == h - 1 or u == w - 1 then c = ramp[math.max(1, base - 2)] end
      local n = L.noise(u, v, 7, salt) * 0.65 + L.noise(u, v, 3, salt + 1) * 0.35
      if n > (rust or 0.64) then c = R.rust[n > (rust or 0.64) + 0.09 and 4 or v > h * 0.6 and 2 or 3] end
      return c
    end
  end
  local function with(a, b) local o = {}; for k, v in pairs(a) do o[k] = v end; for k, v in pairs(b) do o[k] = v end; return o end
  local function mix(a, b, t)
    if type(a) == "number" and type(b) == "number" then return L.lerp(a, b, t) end
    if type(a) == "table" and type(b) == "table" then
      local o = {}
      for k, v in pairs(a) do o[k] = b[k] ~= nil and mix(v, b[k], t) or v end
      return o
    end
    return t < 0.5 and a or b
  end
  local function build(name, w, h, ox, oy, layerNames, anims, draw)
    if ONLY and ONLY ~= "" and ONLY ~= name then return end
    feet(ox, oy)
    local spr = Sprite(w, h, ColorMode.RGB)
    spr:setPalette(L.palette)
    local layers, ranges, n = {}, {}, 0
    for i, ln in ipairs(layerNames) do layers[ln] = i == 1 and spr.layers[1] or spr:newLayer(); layers[ln].name = ln end
    for _, a in ipairs(anims) do
      local first = n + 1
      for _, pose in ipairs(a[3]) do
        n = n + 1
        if n > #spr.frames then spr:newEmptyFrame() end
        spr.frames[n].duration = a[2] / 1000
        local im = {}
        for _, ln in ipairs(layerNames) do im[ln] = Image(w, h, ColorMode.RGB) end
        draw(im, pose)
        for ln, img in pairs(im) do
          if not ln:find("glow") then L.outline(img, INK) end
          if not img:isEmpty() then spr:newCel(layers[ln], n, img, Point(0, 0)) end
        end
      end
      ranges[#ranges+1] = { a[1], first, n }
    end
    for _, r in ipairs(ranges) do spr:newTag(r[2], r[3]).name = r[1] end -- last, see hero.lua
    spr:saveAs(ROOT .. "/art/" .. name .. ".aseprite")
    spr:close()
    print(name .. ": " .. n .. " frames")
  end
  return { L = L, R = R, INK = INK, HOT = HOT, CORE = CORE, DIM = DIM, X = X, Y = Y, rad = rad, pol = pol, limb = limb, ik = ik, rbox = rbox, dot = dot, plate = plate, with = with, mix = mix, feet = feet, build = build }
end
