-- Animated preview of chosen moves on a plain backdrop.
local s = app.open(app.params.src)
local k = tonumber(app.params.scale or "3")
local order = {}
for name in (app.params.order or "idle,run,run,attack1,attack2,attack3,dodge,shoot"):gmatch("[^,]+") do order[#order+1] = name end
local out = Sprite(s.width * k, s.height * k, ColorMode.RGB)
local n = 0
for _, name in ipairs(order) do for _, t in ipairs(s.tags) do if t.name == name then
  for i = t.fromFrame.frameNumber, t.toFrame.frameNumber do
    n = n + 1
    if n > 1 then out:newEmptyFrame() end
    local img = Image(s.width, s.height, ColorMode.RGB)
    img:clear(app.pixelColor.rgba(29, 35, 40, 255))
    img:drawSprite(s, i)
    img:resize(s.width * k, s.height * k)
    out:newCel(out.layers[1], n, img, Point(0, 0))
    out.frames[n].duration = s.frames[i].duration
  end
end end end
out:saveCopyAs(app.params.out)
