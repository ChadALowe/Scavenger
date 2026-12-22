-- Contact sheet on a mid-dark backdrop, cropped around the hero and enlarged, for reviewing poses.
local s = app.open(app.params.src)
local cols, k = tonumber(app.params.cols), tonumber(app.params.scale)
local cw, ch, cx, cy = tonumber(app.params.cw or "120"), tonumber(app.params.ch or "90"), tonumber(app.params.cx or "36"), tonumber(app.params.cy or "18")
local rows = math.ceil(#s.frames / cols)
local out = Image(cw * cols, ch * rows, ColorMode.RGB)
out:clear(app.pixelColor.rgba(38, 46, 50, 255))
for i = 1, #s.frames do
  local f = Image(s.width, s.height, ColorMode.RGB)
  f:drawSprite(s, i)
  local c = Image(f, Rectangle(cx, cy, cw, ch))
  out:drawImage(c, Point(((i-1) % cols) * cw, math.floor((i-1) / cols) * ch))
end
out:resize(out.width * k, out.height * k)
out:saveAs(app.params.out)
