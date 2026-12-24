crt = {}
crt.enabled = true
crt.pixelSize = 3
crt.canvas = nil
crt.cw = 0
crt.ch = 0
crt.text = nil
crt.tw = 0
crt.th = 0
crt.time = 0
crt.distortion = 0.07
crt.shader = nil
crt.glow = nil
crt.glow_tmp = nil
crt.bright_shader = nil
crt.blur_shader = nil

-- Phones compute with few digits unless told otherwise: whatever needs precision
-- is LOVE_HIGHP_OR_MEDIUMP, and coordinates come from VaryingTexCoord (the
-- parameters of effect() are rounded).

-- keeps only the bright lines, so the grid and the stars don't bloom
local bright_source = [[
vec4 effect(vec4 color, Image tex, vec2 texture_coords, vec2 screen_coords) {
  vec4 t = Texel(tex, texture_coords);
  vec3 c = t.rgb;
  float m = max(c.r, max(c.g, c.b));
  return vec4(c*smoothstep(0.35, 0.75, m)*color.rgb, t.a);
}
]]

local blur_source = [[
extern LOVE_HIGHP_OR_MEDIUMP vec2 dir;
vec4 effect(vec4 color, Image tex, vec2 texture_coords, vec2 screen_coords) {
  LOVE_HIGHP_OR_MEDIUMP vec2 tc = VaryingTexCoord.st;
  vec3 c = Texel(tex, tc).rgb*0.227;
  c += (Texel(tex, tc + dir*1.385).rgb + Texel(tex, tc - dir*1.385).rgb)*0.316;
  c += (Texel(tex, tc + dir*3.231).rgb + Texel(tex, tc - dir*3.231).rgb)*0.070;
  return vec4(c, 1.0);
}
]]

local crt_source = [[
extern number scanline;
extern number vignette;
extern number distortion;
extern LOVE_HIGHP_OR_MEDIUMP number time;
extern LOVE_HIGHP_OR_MEDIUMP number lines;
extern Image text_tex;
extern Image glow_tex;
extern number glow;

LOVE_HIGHP_OR_MEDIUMP vec2 curve(LOVE_HIGHP_OR_MEDIUMP vec2 uv) {
  uv = (uv - 0.5) * 2.0;
  uv *= 1.04;
  LOVE_HIGHP_OR_MEDIUMP float x = abs(uv.x);
  LOVE_HIGHP_OR_MEDIUMP float y = abs(uv.y);
  uv.x += uv.x * y * y * distortion;
  uv.y += uv.y * x * x * distortion;
  return uv * 0.5 + 0.5;
}

vec4 effect(vec4 color, Image tex, vec2 texture_coords, vec2 screen_coords) {
  // the picture is drawn over the whole screen
  LOVE_HIGHP_OR_MEDIUMP vec2 uv = VaryingTexCoord.st;
  LOVE_HIGHP_OR_MEDIUMP vec2 cu = curve(uv);
  if (cu.x < 0.0 || cu.x > 1.0 || cu.y < 0.0 || cu.y > 1.0) {
    return vec4(0.0, 0.0, 0.0, 1.0);
  }
  vec4 w = Texel(tex, cu);
  vec4 t = Texel(text_tex, cu);
  vec4 c = vec4(t.rgb + w.rgb*(1.0 - t.a), 1.0);
  c.rgb += Texel(glow_tex, cu).rgb*glow;
  LOVE_HIGHP_OR_MEDIUMP float band = mod(uv.y*lines, 3.0);
  c.rgb *= (band < 1.0) ? (1.0 - scanline) : 1.0;
  c.rgb *= 1.0 + 0.02*sin(time*43.0) + 0.01*sin(time*7.1);
  vec2 vc = uv - 0.5;
  c.rgb *= 1.0 - vignette*dot(vc,vc)*1.5;
  c.rgb = floor(c.rgb*28.0 + 0.5)/28.0;
  return c*color;
}
]]

function crt.init()
  crt.shader = love.graphics.newShader(crt_source)
  crt.shader:send("scanline", 0.3)
  crt.shader:send("vignette", 0.8)
  crt.shader:send("distortion", crt.distortion)
  crt.shader:send("time", 0)
  crt.shader:send("glow", 1.1)
  crt.bright_shader = love.graphics.newShader(bright_source)
  crt.blur_shader = love.graphics.newShader(blur_source)
end

function crt.update(dt)
  crt.time = crt.time + dt
end

-- same distortion as the shader: where on the flat picture a window pixel is
function crt.unwarp(x, y)
  if not crt.enabled then
    return x, y
  end
  local u, v = (x/screen.w-0.5)*2.08, (y/screen.h-0.5)*2.08
  local k = crt.distortion
  return ((u+u*v*v*k)*0.5+0.5)*screen.w, ((v+v*u*u*k)*0.5+0.5)*screen.h
end

function crt.toggle()
  crt.enabled = not crt.enabled
end

function crt.begin()
  if not crt.enabled then
    love.graphics.scale(screen.scale)
    return
  end
  local w = math.ceil(screen.w/crt.pixelSize)
  local h = math.ceil(screen.h/crt.pixelSize)
  if crt.canvas == nil or crt.cw ~= w or crt.ch ~= h then
    crt.canvas = love.graphics.newCanvas(w, h, {dpiscale=1})
    crt.canvas:setFilter("nearest","nearest")
    crt.glow = love.graphics.newCanvas(w, h, {dpiscale=1})
    crt.glow_tmp = love.graphics.newCanvas(w, h, {dpiscale=1})
    crt.cw = w
    crt.ch = h
  end
  love.graphics.setCanvas(crt.canvas)
  love.graphics.clear(0,0,0,1)
  love.graphics.scale(1/crt.pixelSize, 1/crt.pixelSize)
end

function crt.begin_text()
  if not crt.enabled then
    return
  end
  local w, h = screen.w, screen.h
  if crt.text == nil or crt.tw ~= w or crt.th ~= h or crt.ts ~= screen.scale then
    -- full resolution, drawn on in units
    crt.text = love.graphics.newCanvas(w, h, {dpiscale=screen.scale})
    crt.tw = w
    crt.th = h
    crt.ts = screen.scale
  end
  love.graphics.origin()
  love.graphics.setCanvas(crt.text)
  love.graphics.clear(0, 0, 0, 0)
end

-- phosphor halo: bright parts of world and text, blurred at canvas resolution
local function render_glow()
  local g = love.graphics
  local s = 1/crt.pixelSize
  -- text goes over the world, so opaque overlays also hide its halo
  g.setBlendMode("alpha", "premultiplied")
  g.setCanvas(crt.glow)
  g.clear(0,0,0,1)
  g.setShader(crt.bright_shader)
  g.draw(crt.canvas)
  g.setColor(0.6,0.6,0.6,1)
  g.draw(crt.text, 0, 0, 0, s, s)
  g.setColor(1,1,1,1)
  g.setBlendMode("replace", "premultiplied")
  g.setShader(crt.blur_shader)
  crt.blur_shader:send("dir", {1/crt.cw, 0})
  g.setCanvas(crt.glow_tmp)
  g.draw(crt.glow)
  crt.blur_shader:send("dir", {0, 1/crt.ch})
  g.setCanvas(crt.glow)
  g.draw(crt.glow_tmp)
  g.setCanvas()
  g.setShader()
  g.setBlendMode("alpha")
end

function crt.finish()
  if not crt.enabled then
    return
  end
  love.graphics.setCanvas()
  love.graphics.origin()
  love.graphics.setColor(1,1,1,1)
  if crt.shader == nil then
    crt.init()
  end
  render_glow()
  -- a whole number of periods, so that it never jumps
  crt.shader:send("time", crt.time%(20*math.pi))
  -- scanlines are a whole number of pixels
  local height = love.graphics.getHeight()
  crt.shader:send("lines", height/math.max(1, math.floor(screen.scale+0.5)))
  crt.shader:send("glow_tex", crt.glow)
  crt.shader:send("text_tex", crt.text)
  love.graphics.setShader(crt.shader)
  love.graphics.draw(crt.canvas, 0, 0, 0, love.graphics.getWidth()/crt.cw, height/crt.ch)
  love.graphics.setShader()
end