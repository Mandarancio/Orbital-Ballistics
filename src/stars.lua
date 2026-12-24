stars = {}
stars.enabled = true
stars.shader = nil
stars.tex = nil

local stars_source = [[
extern LOVE_HIGHP_OR_MEDIUMP number time;
extern number density;

// with fewer digits, as phones do by default, the stars would vanish
LOVE_HIGHP_OR_MEDIUMP float hash(LOVE_HIGHP_OR_MEDIUMP vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

vec4 effect(vec4 color, Image tex, vec2 texture_coords, vec2 screen_coords) {
  LOVE_HIGHP_OR_MEDIUMP vec2 g = screen_coords / 9.0;
  LOVE_HIGHP_OR_MEDIUMP vec2 cell = floor(g);
  LOVE_HIGHP_OR_MEDIUMP vec2 f = fract(g) - 0.5;
  LOVE_HIGHP_OR_MEDIUMP float h = hash(cell);
  vec3 col = vec3(0.0);
  if (h > 1.0 - density) {
    float hx = hash(cell + 7.13);
    float hy = hash(cell + 19.71);
    vec2 sp = (vec2(hx, hy) - 0.5) * 0.6;
    float d = length(f - sp);
    float tw = 0.55 + 0.45 * sin(time * (1.5 + hx * 5.0) + hy * 6.2831);
    float core = smoothstep(0.20, 0.04, d);
    float glow = smoothstep(0.45, 0.10, d) * 0.25;
    vec3 tint = mix(vec3(0.72, 0.82, 1.0), vec3(1.0, 0.88, 0.65), hash(cell + 3.71));
    col = tint * (core + glow) * tw;
  }
  return vec4(col, 1.0) * color;
}
]]

function stars.init()
  stars.shader = love.graphics.newShader(stars_source)
  stars.shader:send("density", 0.11)
  stars.shader:send("time", 0)
  local data = love.image.newImageData(1, 1)
  data:setPixel(0, 0, 1, 1, 1, 1)
  stars.tex = love.graphics.newImage(data)
end

function stars.draw()
  if not stars.enabled then
    return
  end
  if stars.shader == nil then
    stars.init()
  end
  stars.shader:send("time", os.clock())
  love.graphics.setShader(stars.shader)
  love.graphics.setBlendMode("add")
  love.graphics.setColor(0.5, 0.5, 0.5, 1)
  love.graphics.draw(stars.tex, 0, 0, 0, screen.w, screen.h)
  love.graphics.setBlendMode("alpha")
  love.graphics.setShader()
end