-- Short-lived visual effects and vector drawing helpers. Purely cosmetic:
-- nothing in here is read by the physics, and randomness comes from
-- love.math.random so the gameplay math.random stream is untouched.
require("signal")

fx = {}
fx.time = 0
fx.items = {}
fx.max_items = 700
fx.shake = 0
fx.shake_max = 9
fx.transition = 0

local function rnd(a, b)
  return a + (b-a)*love.math.random()
end

function fx.clear()
  fx.items = {}
  fx.shake = 0
end

local function add(item)
  if #fx.items >= fx.max_items then
    table.remove(fx.items, 1)
  end
  item.t0 = fx.time
  fx.items[#fx.items+1] = item
end

-- expanding shock ring
function fx.ring(pos, speed, color, r0, r1, life)
  add({kind="ring", x=pos.x, y=pos.y, vx=speed.x, vy=speed.y, color=color, r0=r0, r1=r1, life=life})
end

-- spinning line fragment
function fx.shard(x, y, vx, vy, angle, len, color, life)
  add({kind="shard", x=x, y=y, vx=vx, vy=vy, a=angle, spin=rnd(-6,6), len=len, color=color, life=life})
end

function fx.burst(pos, speed, color, n, size)
  fx.ring(pos, speed, color, 2, size, 0.5)
  for i=1,n do
    local a = rnd(0, 2*math.pi)
    local v = rnd(0.6, 2)*size
    fx.shard(pos.x, pos.y, speed.x+v*math.cos(a), speed.y+v*math.sin(a), a, rnd(3,7), color, rnd(0.4,0.9))
  end
end

-- the outline of a planet breaks into its edges
function fx.shatter(body)
  local p, n = body.poly, #body.poly/2
  for i=1,n do
    local j = i%n + 1
    local x0, y0, x1, y1 = p[i*2-1], p[i*2], p[j*2-1], p[j*2]
    local mx, my = (x0+x1)/2, (y0+y1)/2
    local k = rnd(0.5, 2)
    fx.shard(body.position.x+mx, body.position.y+my, body.speed.x+mx*k, body.speed.y+my*k,
      math.atan2(y1-y0, x1-x0), math.sqrt((x1-x0)^2+(y1-y0)^2), body.color, rnd(0.8,1.8))
  end
  fx.ring(body.position, body.speed, body.color, body.radius, body.radius*4+30, 0.9)
  grid.ripple(body.position, body.radius*2+20)
  fx.ring(body.position, body.speed, body.color, body.radius*0.5, body.radius*2.5+20, 1.3)
end

function fx.launch_flash(pos, speed, angle, color)
  fx.ring(pos, speed, color, 1, 12, 0.25)
  for i=1,5 do
    local a = angle + rnd(-0.7, 0.7)
    local v = rnd(30, 70)
    fx.shard(pos.x, pos.y, speed.x+v*math.cos(a), speed.y+v*math.sin(a), a, rnd(3,6), color, rnd(0.2,0.4))
  end
end

function fx.quake(pos)
  signal.after(pos, function() fx.shake = 1 end)
end

function fx.update(dt)
  fx.time = fx.time + dt
  fx.shake = math.max(0, fx.shake - dt*2)
  local alive = {}
  local keep = signal.speed and signal.memory or 0
  for _,e in ipairs(fx.items) do
    if fx.time-e.t0 < e.life+keep then
      alive[#alive+1] = e
    end
  end
  fx.items = alive
end

-- camera shake, in screen pixels
function fx.shake_offset()
  local m = fx.shake_max*fx.shake*fx.shake
  return m*math.sin(fx.time*71), m*math.sin(fx.time*57+1)
end

-- line width in "phosphor" pixels, whatever the current zoom
function fx.pen(scale, px)
  local size = crt.enabled and crt.pixelSize or 1.5
  love.graphics.setLineStyle(crt.enabled and "rough" or "smooth")
  love.graphics.setLineWidth((px or 1)*size/scale)
end

function fx.reset_pen()
  love.graphics.setLineStyle("smooth")
  love.graphics.setLineWidth(1)
end

function fx.dashed(x0, y0, x1, y1, dash, offset)
  local dx, dy = x1-x0, y1-y0
  local len = math.sqrt(dx*dx+dy*dy)
  if len == 0 then
    return
  end
  dx, dy = dx/len, dy/len
  local s = offset % (2*dash) - 2*dash
  while s < len do
    local a, b = math.max(s, 0), math.min(s+dash, len)
    if b > a then
      love.graphics.line(x0+dx*a, y0+dy*a, x0+dx*b, y0+dy*b)
    end
    s = s + 2*dash
  end
end

function fx.draw(scale)
  -- keep effects readable when zoomed out
  local k = math.max(1, 0.5/scale)
  fx.pen(scale)
  for _,e in ipairs(fx.items) do
    local t = fx.time-e.t0-signal.delay(e.x, e.y)
    if t >= 0 and t < e.life then
      fx.draw_item(e, t, k)
    end
  end
end

function fx.draw_item(e, t, k)
  local q, c = t/e.life, e.color
  local x, y = e.x+e.vx*t, e.y+e.vy*t
  if e.kind == "ring" then
    love.graphics.setColor(c.red, c.green, c.blue, (1-q)^1.5)
    love.graphics.circle('line', x, y, k*(e.r0+(e.r1-e.r0)*(1-(1-q)^3)), 28)
  else
    -- white hot, cooling down to the team color
    local h = math.max(0, 1-3*q)
    love.graphics.setColor(c.red+(1-c.red)*h, c.green+(1-c.green)*h, c.blue+(1-c.blue)*h, 1-q*q)
    local a = e.a+e.spin*t
    local dx, dy = math.cos(a)*e.len*k/2, math.sin(a)*e.len*k/2
    love.graphics.line(x-dx, y-dy, x+dx, y+dy)
  end
end

-- tube power-on wipe, played whenever the screen changes
function fx.start_transition()
  fx.transition = 1
end

function fx.update_transition(dt)
  fx.transition = math.max(0, fx.transition - math.min(dt, 0.05)*3)
end

function fx.draw_transition()
  if fx.transition <= 0 then
    return
  end
  local open = (1-fx.transition)^2*screen.cy
  love.graphics.setColor(0, 0, 0, 1)
  love.graphics.rectangle('fill', 0, 0, screen.w, screen.cy-open)
  love.graphics.rectangle('fill', 0, screen.cy+open, screen.w, screen.cy-open)
  love.graphics.setColor(0.6, 1, 0.6, fx.transition)
  love.graphics.setLineWidth(3)
  love.graphics.line(0, screen.cy-open, screen.w, screen.cy-open)
  love.graphics.line(0, screen.cy+open, screen.w, screen.cy+open)
  love.graphics.setLineWidth(1)
end
