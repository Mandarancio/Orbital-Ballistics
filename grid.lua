-- Background grid of the battlefield, in world space, pulled in by the bodies
-- like a sheet under a weight. Purely cosmetic: moons are far too light to
-- leave a visible dent at true scale, so depth grows with the log of the mass.
grid = {}
grid.ripples = {}

local log, exp, sqrt, floor, min, max = math.log, math.exp, math.sqrt, math.floor, math.min, math.max

function grid.clear()
  grid.ripples = {}
end

-- a wave running through the grid
function grid.ripple(pos, size)
  if #grid.ripples > 12 then
    table.remove(grid.ripples, 1)
  end
  grid.ripples[#grid.ripples+1] = {x=pos.x, y=pos.y, size=size, t0=fx.time, life=1.6}
end

function grid.update(dt)
  for i=#grid.ripples,1,-1 do
    local r = grid.ripples[i]
    if fx.time-r.t0 >= r.life+(signal.speed and signal.memory or 0) then
      table.remove(grid.ripples, i)
    end
  end
end

-- flat list x, y, reach, reach, ... of everything that bends the grid
local function weights()
  local w = {}
  local function add(b, x, y)
    if b.mass > 1 then
      w[#w+1] = x
      w[#w+1] = y
      w[#w+1] = b.radius*(2.4+0.32*log(1+b.mass))
    end
  end
  if signal.speed then
    signal.each(add)
  else
    for _,b in ipairs(universe.bodies) do
      add(b, b.position.x, b.position.y)
    end
  end
  for _,b in ipairs(universe.wells or {}) do
    w[#w+1] = b.position.x
    w[#w+1] = b.position.y
    w[#w+1] = b.reach*(1+0.06*math.sin(fx.time*7))
  end
  return w
end

local waves = {}

local function bend(w, x, y)
  local ox, oy = 0, 0
  for i=1,#w,3 do
    local dx, dy, r = w[i]-x, w[i+1]-y, w[i+2]
    local q = (dx*dx+dy*dy)/(r*r)
    if q < 60 then
      local k = 0.95/((1+q)*sqrt(1+q))
      ox, oy = ox+dx*k, oy+dy*k
    end
  end
  for _,r in ipairs(waves) do
    local dx, dy = x-r.x, y-r.y
    local d = sqrt(dx*dx+dy*dy)+0.01
    local q = r.t/r.life
    local off = (d-q*r.size*3)/(r.size*0.35)
    if off > -3 and off < 3 then
      local k = r.size*0.28*(1-q)*exp(-off*off)/d
      ox, oy = ox+dx*k, oy+dy*k
    end
  end
  return x+ox, y+oy
end

-- drawn inside the world transform
function grid.draw(cam, scale)
  local w = weights()
  waves = {}
  for _,r in ipairs(grid.ripples) do
    r.t = fx.time-r.t0-signal.delay(r.x, r.y)
    if r.t >= 0 and r.t < r.life then
      waves[#waves+1] = r
    end
  end
  -- spacing doubles as the view zooms out; lines fade in and out so that the
  -- change is never visible: brightness only depends on level+f
  local z = log(72/scale)/log(2)
  local step = 2^floor(z)
  local f = 1-(z-floor(z))
  local hw, hh = screen.cx/scale+step, screen.cy/scale+step
  local sub = step/2
  fx.pen(scale)
  local function line(i, vertical)
    local level = 0
    while level < 3 and i%(2^(level+1)) == 0 do
      level = level+1
    end
    local a = min(1, (level+f)/3)^0.65
    if a < 0.05 then
      return
    end
    love.graphics.setColor(0.08, 0.5, 0.14, 0.72*a)
    local points = {}
    local from = vertical and cam.y-hh or cam.x-hw
    local to = vertical and cam.y+hh or cam.x+hw
    for s=floor(from/sub),floor(to/sub)+1 do
      local x, y
      if vertical then
        x, y = bend(w, i*step, s*sub)
      else
        x, y = bend(w, s*sub, i*step)
      end
      points[#points+1] = x
      points[#points+1] = y
    end
    love.graphics.line(points)
  end
  for i=floor((cam.x-hw)/step),floor((cam.x+hw)/step)+1 do
    line(i, true)
  end
  for i=floor((cam.y-hh)/step),floor((cam.y+hh)/step)+1 do
    line(i, false)
  end
end
