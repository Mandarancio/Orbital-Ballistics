require("geotest")
require("fx")
require("swarm")
require("audio")
require("defence")

max_rocket_speed = 300
-- lifetimes and reloads are in ticks of 1/60 s, advanced by dt
ticks_per_second = 60
-- time to rebuild one rocket
reload_ticks = 360

-- speed multiplies the launch speed, cost is in rockets, armor is how many
-- satellites it takes to stop it. Optional: gravity (how much it feels, default
-- 1), turn (homing, radians/s), split (delay in ticks before it is replaced by
-- count times into, or deploys a gravity well), blast ("nuke" or "emp", with
-- radius and force), cooldown (seconds), life (ticks), hit_radius, shape,
-- cold (homing weapons see it only from this distance)
weapons = {
  standard = {name="Rocket", info="1 rocket", damage=20, speed=1, cost=1, armor=1, size=1},
  cluster = {name="Cluster", info="2 rockets, splits in 5", damage=20, speed=0.9, cost=2, armor=1, size=1.2, split=50, into="bomblet", count=5, spread=0.09},
  heavy = {name="Heavy", info="3 rockets, slow, big hit", damage=60, speed=0.7, cost=3, armor=2, size=1.7},
  kinetic = {name="Slug", info="1 rocket, very fast, flies straight", damage=16, speed=2, cost=1, armor=1, size=0.8, gravity=0.12, shape="slug"},
  guided = {name="Guided", info="2 rockets, steers to its target", damage=26, speed=0.8, cost=2, armor=1, size=1.1, gravity=0.35, turn=1.5},
  emp = {name="EMP", info="2 rockets, disables defences", damage=5, speed=0.9, cost=2, armor=2, size=1.2, blast="emp", radius=120, force=12},
  nuke = {name="Nuke", info="6 rockets, huge blast, hurts you too", damage=70, speed=0.8, cost=6, armor=2, size=2, blast="nuke", radius=170, force=80},
  drones = {name="Drones", info="3 rockets, 4 hunting drones", damage=20, speed=0.8, cost=3, armor=1, size=1.4, split=12, into="drone", count=4, spread=0.35},
  asteroid = {name="Asteroid", info="free every 20 s, hard to stop", damage=35, speed=0.55, cost=0, armor=5, size=1, cooldown=20, hit_radius=9, shape="rock"},
  well = {name="Well", info="3 rockets, bends every shot nearby", damage=5, speed=0.6, cost=3, armor=2, size=1.2, split=70, deploy=true},
  -- not launched by players
  bomblet = {name="Bomblet", damage=10, speed=1, cost=0, armor=1, size=0.6},
  drone = {name="Drone", damage=9, speed=1, cost=0, armor=0.5, size=0.6, gravity=0.1, turn=2.6, hunts=true},
  storm = {name="Asteroid", damage=40, speed=1, cost=0, armor=2, size=1.3, life=6000, hit_radius=13, shape="rock", cold=110}
}
weapon_order = {"standard", "cluster", "heavy"}

Body = {}
Body.__index = Body


function Body.create(name,position, speed, radius, color, mass, id)
  local cb = {}
  setmetatable(cb, Body)
  cb.name = name
  cb.id = id
  cb.speed = speed
  cb.color = color
  cb.accelleration = Vec2D.null()
  cb.position = position
  cb.radius = radius
  cb.s_radius = radius*radius
  cb.mass = mass
  cb.tot_mass =mass
  cb.points = 100
  cb.rockets = 10
  cb.max_rockets = 10
  cb.reload = true
  cb.armor = 1
  cb.selected = false
  cb.value = 100
  cb.player = nil
  cb.to_remove = false
  cb.poly = {}
  cb.create = 0
  local delta = 2*math.pi/20
  for i=1,20 do
    cb.poly[#cb.poly+1]=math.cos(i*delta)*radius
    cb.poly[#cb.poly+1]=math.sin(i*delta)*radius
  end

  return cb
end


-- cosmetic per-planet data, created on first draw
local function get_look(b)
  if b.look == nil then
    local r = love.math.random
    b.look = {phase=r()*math.pi, spin=(0.2+0.3*r())*(r()<0.5 and -1 or 1), tilt=r(-2,2), cracks={}}
    local first = r(20)
    for j=1,5 do
      b.look.cracks[j] = {i=(first+j*4)%20+1}
      for k=1,3 do
        b.look.cracks[j][k] = {f=1-k*0.22, a=(r()-0.5)*0.7}
      end
    end
  end
  return b.look
end

-- vector globe: the outline is the (cratered) polygon, meridians and parallels
-- are interpolated between its vertices. Only the meridians spin: the polygon
-- must not rotate because craters are placed in world orientation.
local function draw_globe(b, scale, fill, alpha, cracks, spinning)
  local p, c, look = b.poly, b.color, get_look(b)
  local n = #p/2
  local size = b.radius*scale
  love.graphics.setColor(c.red*fill, c.green*fill, c.blue*fill, 1)
  for i=1,n do
    local j = i%n + 1
    love.graphics.polygon('fill', 0, 0, p[i*2-1], p[i*2], p[j*2-1], p[j*2])
  end
  fx.pen(scale)
  if n == 20 and size >= 18 then
    local function at(i)
      i = (i-1)%20 + 1
      return p[i*2-1], p[i*2]
    end
    local lon = size >= 70 and 6 or (size >= 35 and 4 or 2)
    local lat = size >= 35 and {-3,0,3} or {0}
    local turn = look.phase + (spinning and look.spin*fx.time or 0)
    love.graphics.setColor(c.red, c.green, c.blue, 0.35*alpha)
    for m=1,lon do
      local u = (math.sin((turn + m*math.pi/lon)%math.pi - math.pi/2)+1)/2
      local line = {}
      for k=-5,5 do
        local rx, ry = at(k+look.tilt)
        local lx, ly = at(10-k+look.tilt)
        line[#line+1] = lx+(rx-lx)*u
        line[#line+1] = ly+(ry-ly)*u
      end
      love.graphics.line(line)
    end
    for _,k in ipairs(lat) do
      local rx, ry = at(k+look.tilt)
      local lx, ly = at(10-k+look.tilt)
      love.graphics.line(lx, ly, rx, ry)
    end
  end
  if n == 20 and size >= 8 then
    love.graphics.setColor(c.red*0.5+0.5, c.green*0.5+0.5, c.blue*0.5+0.5, 0.8*alpha)
    for j=1,math.min(cracks, #look.cracks) do
      local crack = look.cracks[j]
      local x, y = p[crack.i*2-1], p[crack.i*2]
      local line = {x, y}
      for _,s in ipairs(crack) do
        local ca, sa = math.cos(s.a), math.sin(s.a)
        line[#line+1] = (x*ca-y*sa)*s.f
        line[#line+1] = (x*sa+y*ca)*s.f
      end
      love.graphics.line(line)
    end
  end
  love.graphics.setColor(c.red, c.green, c.blue, alpha)
  love.graphics.polygon('line', p)
end

function Body:draw_launch(x,y, scale)

  local d = x*x+y*y
  if d > self.s_radius then
    love.graphics.push()
    love.graphics.scale(1/scale, 1/scale)
    fx.pen(1)
    local a = math.atan2(y, x)
    local x0 = (self.radius+5)*math.cos(a)*scale
    local y0 = (self.radius+5)*math.sin(a)*scale

    if d>max_rocket_speed^2 then
      local x1 = max_rocket_speed * math.cos(a)
      local y1 = max_rocket_speed * math.sin(a)

      love.graphics.setColor(1, 1, 1, 0.3)
      love.graphics.rectangle('line', x-5, y-5, 10,10)
      fx.dashed(x0, y0, x1, y1, 9, crt.time*50)

      love.graphics.setColor(0.5, 1, 0.5, 1)

      love.graphics.circle('line', x1, y1, 7+math.sin(crt.time*8), 10)
    else
      love.graphics.setColor(1, 1, 1, 0.3)
      fx.dashed(x0, y0, x, y, 9, crt.time*50)

      love.graphics.setColor(0.5, 1, 0.5, 0.8)
      love.graphics.push()
      love.graphics.translate(x, y)
      love.graphics.rotate(crt.time*1.5)
      love.graphics.rectangle('line', -7, -7, 14, 14)
      love.graphics.pop()
    end

    love.graphics.pop()
    local s = Vec2D.n(x/scale,y/scale)
    local m = s:mod()
    if m>max_rocket_speed then
      s = s*max_rocket_speed*1.5/m
    end
    self:draw_preview(s, Vec2D.n(x0/scale, y0/scale)+self.position, scale)
    -- love.graphics.points(it)
    -- love.graphics.line(it)
  end
end

-- radar: where the enemy planet closest to the path will be when the shot gets
-- there. With an old picture it is only an area, somewhere in which the planet
-- will be; fire control, or a live picture, gives a ring that lights up when the
-- shot hits
function Body:draw_lead(f, it, hit, scale)
  local best, goal, x, y = (200/scale)^2, nil, 0, 0
  for i,o in ipairs(f.obj) do
    if getmetatable(o) == Body and o.player and o.player ~= self.player and (o == hit or not (hit and hit.player and hit.player ~= self.player)) then
      for s=1,#it/2 do
        local dx, dy = f.x[i][s]-it[2*s-1], f.y[i][s]-it[2*s]
        local d = dx*dx+dy*dy
        if d < best then
          best, goal, x, y = d, o, f.x[i][s], f.y[i][s]
        end
      end
    end
  end
  if goal == nil then
    return
  end
  local px, py = self.position.x, self.position.y
  local lock = goal == hit
  local r = math.max(goal.radius, 6/scale)
  local from, c = signal.position(goal), goal.color
  local doubt, blur = 0, 0
  if signal.speed and not self.player.precise then
    -- the planet is always inside, anywhere
    -- and never more doubt than the way it can have gone since then
    local delay = signal.delay(from.x, from.y)
    doubt = math.min(goal.radius*math.min(8, 0.6+2*delay), 1.3*goal.speed:mod()*delay)
    blur = math.min(1, delay/2)
    goal.drift = goal.drift or love.math.random()*2*math.pi
    local a = goal.drift+fx.time*0.12
    local off = doubt*(0.55+0.45*math.sin(fx.time*0.2+3*goal.drift))
    x, y = x+off*math.cos(a), y+off*math.sin(a)
    r = r+doubt
  end
  local dx, dy = x-from.x, y-from.y
  local d = math.sqrt(dx*dx+dy*dy)
  if d > r+goal.radius then
    -- from the planet as it is seen to the ring
    love.graphics.setColor(c.red, c.green, c.blue, 0.5)
    dx, dy = dx/d, dy/d
    fx.dashed(from.x+dx*goal.radius-px, from.y+dy*goal.radius-py, x-dx*r-px, y-dy*r-py, 5/scale, 0)
  end
  if doubt > 0 then
    -- a clear disc when close, a cloud without an edge when far
    local layers = 14
    local inner, outer = r*(1-0.9*blur), r*(1+0.25*blur)
    love.graphics.setColor(c.red, c.green, c.blue, (0.2+0.16*blur)/layers)
    for i=0,layers-1 do
      love.graphics.circle('fill', x-px, y-py, outer+(inner-outer)*i/(layers-1), 32)
    end
    if blur < 0.8 then
      love.graphics.setColor(c.red, c.green, c.blue, 0.7*(1-blur/0.8))
      for i=0,7 do
        local a = crt.time*0.4+i*math.pi/4
        love.graphics.arc('line', 'open', x-px, y-py, r, a, a+0.4, 4)
      end
    end
  elseif lock then
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.circle('line', x-px, y-py, r+(4+2*math.sin(crt.time*12))/scale, 20)
    love.graphics.setColor(c.red, c.green, c.blue, 0.45)
    love.graphics.circle('fill', x-px, y-py, r, 20)
  else
    -- broken, not to look like one more planet
    love.graphics.setColor(c.red, c.green, c.blue, 0.9)
    for i=0,2 do
      local a = crt.time*1.5+i*math.pi*2/3
      love.graphics.arc('line', 'open', x-px, y-py, r+3/scale, a, a+1.2, 6)
    end
  end
end

-- predicted path: fades with distance, with a pulse running along it. Radar
-- looks further and marks the impact.
function Body:draw_preview(s, pos, scale)
  local weapon, radar = weapons[self.player.weapon], self.player.radar
  local time = radar and 8 or 3
  if weapon.turn and game.storm then
    -- flies straight until it is close to an asteroid
    time = math.min(time, 5)
  elseif weapon.turn or weapon.split then
    time = 1.2
  end
  local v = self:muzzle_speed(s, weapon)+self.speed
  -- with delayed signals only fire control knows where the enemy is right now
  local blind = signal.speed and not (radar and self.player.precise) and self.player or nil
  local f = universe:forecast(time, 0.05)
  local it, hit, hx, hy = universe:trace(f, pos.x, pos.y, v.x, v.y, weapon.gravity or 1, blind)
  local px, py = self.position.x, self.position.y
  local head = (crt.time*60)%(#it+30)
  for i=1,#it,4 do
    local pulse = math.max(0, 1-math.abs(head-i)/14)
    love.graphics.setColor(0.5+0.5*pulse, 1, 0.5+0.5*pulse, math.max(pulse, 0.7*(1-i/(#it+20))))
    love.graphics.circle('fill', it[i]-px, it[i+1]-py, (1.6+1.6*pulse)/scale, 8)
  end
  if not radar then
    return
  end
  fx.pen(scale)
  if not weapon.turn then
    self:draw_lead(f, it, hit, scale)
  end
  if hit and not (hit.player and hit.player ~= self.player) then
    -- something is in the way
    local x, y, d = it[#it-1]-px, it[#it]-py, 6/scale
    love.graphics.setColor(1, 1, 0.5, 0.9)
    love.graphics.line(x-d, y-d, x+d, y+d)
    love.graphics.line(x-d, y+d, x+d, y-d)
  end
end

-- nothing outruns its own light
function Body:muzzle_speed(s, weapon)
  s = s*weapon.speed
  local m = s:mod()
  if signal.speed and m > signal.speed*0.85 then
    s = s*(signal.speed*0.85/m)
  end
  return s
end

function Body:can_launch(weapon)
  local w = weapons[weapon]
  return self.points > 0 and self.rockets >= w.cost and (self.player.cool[weapon] or 0) <= 0
end

function Body:launch(x,y,weapon)
  local name = weapon or "standard"
  weapon = weapons[name]
  if not self:can_launch(name) then
    return nil
  end
  local d = x*x+y*y
  if d > self.s_radius then
    self.rockets= self.rockets-weapon.cost
    self.player.shots = self.player.shots+1
    self.player.cool[name] = weapon.cooldown
    local a = math.atan2(y, x)
    local x0 = (self.radius+5)*math.cos(a)
    local y0 = (self.radius+5)*math.sin(a)
    local s = Vec2D.n(x,y)
    local m = s:mod()
    if m>max_rocket_speed then
      s = s*max_rocket_speed*1.5/m
    end
    local pos = Vec2D.n(x0,y0)+self.position
    fx.launch_flash(pos, self.speed, a, self.color)
    audio.play_at(weapon.size > 1.5 and "launch_heavy" or weapon.shape == "slug" and "slug" or "launch", pos)
    return Rocket.n(pos, self:muzzle_speed(s, weapon)+self.speed, self, self.color, weapon)
  end
  return nil
end

function Body:draw(scale)
  love.graphics.push()
  love.graphics.translate(self.position.x, self.position.y)

  local alpha = 1
  if self.points <= 40 and love.math.noise(fx.time*9, get_look(self).phase*10) > 0.62 then
    alpha = 0.45
  end
  draw_globe(self, scale, self.selected and 0.3 or 0.08, alpha, math.floor((100-self.points)/20), true)

  if self.hit_time and fx.time >= self.hit_time and fx.time-self.hit_time < 0.18 then
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.polygon('line', self.poly)
  end
  if self.swarm then
    self.swarm:draw(scale)
  end
  Defence.draw(self, scale)
  if self.vip then
    local d = math.max(self.radius, 10/scale)*1.9 + 2*math.sin(fx.time*5)/scale
    fx.pen(scale)
    love.graphics.setColor(1, 0.85, 0.3, 0.9)
    love.graphics.polygon('line', 0,-d, d,0, 0,d, -d,0)
  end
  -- far away planets get a ring, to tell them from the background stars
  if self.radius*scale < 7 then
    love.graphics.setColor(self.color.red, self.color.green, self.color.blue, 0.6)
    love.graphics.circle('line', 0, 0, 10/scale, 16)
  end

  if self.selected and getmetatable(self.player) == Player then
    self:draw_bracket(scale)
    if self.player.launching.status then
      self:draw_launch(self.player.launching.x, self.player.launching.y,scale)
    end
  end

  love.graphics.pop()
end

function Body:draw_bracket(scale)
  -- outside of the satellites' ring
  local r = math.max(self.swarm and self.swarm.ring+6 or self.radius, 10/scale) + (9+1.5*math.sin(fx.time*4))/scale
  fx.pen(scale)
  love.graphics.setColor(0.8, 1, 0.8, 0.9)
  for i=0,3 do
    local a = fx.time*0.8 + i*math.pi/2
    love.graphics.arc('line', 'open', 0, 0, r, a, a+0.6, 8)
    love.graphics.line(r*math.cos(a+0.3), r*math.sin(a+0.3), (r+5/scale)*math.cos(a+0.3), (r+5/scale)*math.sin(a+0.3))
  end
end

function Body:clicked(x,y,scale)
  if self.points>0 then
    return (Vec2D.n(x,y)-self.position):mod2()<self.s_radius+9/(scale^2)
  end
  return false
end

function Body:contains(pos)
  local rp = pos-self.position
  if rp:mod2() < self.s_radius then
    return PointWithinShape(self.poly, rp.x,rp.y)
  end
  return false
end

function Body:hurt(damage)
  local before = self.points
  self.points = math.max(0, self.points-damage/self.armor)
  -- one of the player's planets is about to fall
  if before > 40 and self.points <= 40 and self.points > 0 and getmetatable(self.player) == Player then
    audio.ui("alarm")
  end
  if self.points <= 0 then
    self.to_remove = true
  end
end

function Body:impact(obj)
  local pos = obj.position
  local speed = obj.speed
  local force = 1
  local scale = 1
  local type = getmetatable(obj)
  if type == Debris then
    force = obj.radius/10
    scale = obj.radius
  end

  local max = 20
  for i=1,20 do
    local x = self.poly[i*2-1]
    local y = self.poly[i*2]

    local v = Vec2D.n(x+self.position.x,y+self.position.y)
    local d = (v-pos):mod2()
    if d<max then
      local int = 0.01*(1-math.abs(d/max))*scale
      local lr = (1 - int +(math.random()-0.5)*0.08)*math.sqrt(x*x+y*y)
      self.poly[i*2-1]= lr*math.cos(i*math.pi/10)
      self.poly[i*2]= lr*math.sin(i*math.pi/10)
    end
  end
  local to_generate = {}

  if scale == 1 then
    local mass =1
    local d = math.random(2,9)
    local base = -(math.random()*0.2+0.1)*speed:mod()
    local ip = self.position-pos
    local vbase = base/5*ip
    for i=1,d do
      to_generate[i] = Debris.n(pos+vbase*0.07+Vec2D.rand(10),self.speed*0.8+vbase*0.2+Vec2D.rand(5), self.color, mass)
    end
  end
  if type == Rocket then
    self:hurt(obj.weapon.damage)
    audio.play_at("hit", pos)
    self.hit_time = fx.time
    fx.burst(pos, self.speed, self.color, 8, 30)
  elseif type == Body or type==DeadPlanet then
    self.points = 0
  else
    self.points = self.points - 0.1
  end
  if self.points <= 0 then
    self.to_remove = true
    self.points = 0
  end
  return to_generate
end

function Body:itinerary(old, dt)
  if self.reload and self.rockets<self.max_rockets then
    self.create = self.create+dt*ticks_per_second*(self.reload_rate or 1)
    if self.create >= reload_ticks then
      self.create = 0
      self.rockets = self.rockets+1
    end
  end
end

function Body:remove()
  -- print("Destroy : "..self.name.." : "..self.points)
  if self.selected then
    self.selected = false
    if self.player then
      self.player:selectNext()
    end
  end
  self.points = 0

  fx.shatter(self)
  fx.quake(self.position)
  audio.play_at("explode", self.position)
  if self.swarm then
    self.swarm:destroy()
  end
  local dead = DeadPlanet.n(self.position,self.speed,self.mass,self.radius,self.poly)
  dead.look = self.look
  -- the wreck of a central planet can't be shot away: its gravity holds the
  -- others in orbit
  dead.solid = self.mass > 1000
  return {dead}
end


Rocket = {}
Rocket.__index = Rocket


function Rocket.n(position, speed, origin, color, weapon, shot)
  local r = {}
  setmetatable(r,Rocket)
  r.weapon = weapon or weapons.standard
  r.armor = r.weapon.armor
  -- shared by the bomblets of a cluster, so a launch counts as one hit at most
  r.shot = shot or {hit=false}
  r.color = color

  r.accelleration = Vec2D.null()
  r.position = position
  r.max_histo = 80
  r.radius=0
  r.speed = speed
  r.mass = 1e-2
  r.owner = origin.player
  r.origin = origin
  r.__itinerary={position}
  r.marks = 1
  r.to_remove = false
  r.poly = {-4,2, 2,2,4,0,2,-2,-4,-2}
  r.gravity = r.weapon.gravity
  r.hit_radius = r.weapon.hit_radius or 0
  if r.weapon.shape == "rock" then
    r.poly = {}
    for i=1,9 do
      local d = r.hit_radius*(0.8+0.4*love.math.random())
      r.poly[i*2-1] = d*math.cos(i*2*math.pi/9)
      r.poly[i*2] = d*math.sin(i*2*math.pi/9)
    end
  elseif r.weapon.shape == "slug" then
    r.poly = {-9,0.7, 5,0.7, 5,-0.7, -9,-0.7}
  end
  r.life = 0
  r.max_life = r.weapon.life or 1000
  return r
end

function Rocket:draw(scale)
  local c = self.color
  local it = self.__itinerary
  -- trail: number of points already seen, when drawn with a delay
  local n = math.min(#it, self.trail or #it)
  fx.pen(scale)
  for i=1,n do
    local to = i < n and it[i+1] or self.position
    love.graphics.setColor(c.red, c.green, c.blue, 0.8*(i/n)^1.5)
    love.graphics.line(it[i].x, it[i].y, to.x, to.y)
  end

  if self.weapon.shape == "rock" then
    self:draw_rock(scale)
    return
  end
  love.graphics.push()
  love.graphics.translate(self.position.x, self.position.y)
  love.graphics.rotate(math.atan2(self.speed.y-self.origin.speed.y, self.speed.x-self.origin.speed.x))
  -- never smaller than a few pixels on screen
  local k = math.max(1, 1.4/scale)*self.weapon.size
  love.graphics.scale(k, k)
  fx.pen(scale*k)
  local flick = 4 + love.math.random()*6
  love.graphics.setColor(1, 0.55+love.math.random()*0.3, 0.15, 1)
  love.graphics.line(-4, -1.5, -4-flick, 0, -4, 1.5)
  love.graphics.setColor(1, 1, 0.7, 1)
  love.graphics.line(-4, 0, -4-flick*0.4, 0)
  love.graphics.setColor(c.red*0.5+0.5, c.green*0.5+0.5, c.blue*0.5+0.5, 1)
  love.graphics.polygon('line',self.poly)
  love.graphics.pop()
end

function Rocket:draw_rock(scale)
  local c, k = self.color, math.max(1, 0.45/scale)
  love.graphics.push()
  love.graphics.translate(self.position.x, self.position.y)
  love.graphics.rotate(self.life*0.02)
  love.graphics.scale(k, k)
  fx.pen(scale*k)
  love.graphics.setColor(c.red*0.15, c.green*0.15, c.blue*0.15, 1)
  love.graphics.circle('fill', 0, 0, self.hit_radius*0.8, 9)
  love.graphics.setColor(c.red*0.6+0.3, c.green*0.6+0.3, c.blue*0.6+0.2, 1)
  love.graphics.polygon('line', self.poly)
  love.graphics.pop()
end

-- nearest thing worth chasing, preferring what is straight ahead
function Rocket:find_goal()
  local best, score = nil, nil
  local vx, vy = self.speed.x-self.origin.speed.x, self.speed.y-self.origin.speed.y
  local vm = math.sqrt(vx*vx+vy*vy)+0.01
  for _,b in ipairs(universe.bodies) do
    local kind = getmetatable(b)
    local enemy = kind == Body and b.player ~= self.owner and b.points > 0 or
      kind == Rocket and b.owner ~= self.owner and b.hit_radius > 0
    if enemy and not b.to_remove then
      local dx, dy = b.position.x-self.position.x, b.position.y-self.position.y
      local d = math.sqrt(dx*dx+dy*dy)
      -- cold rocks are only seen from close by
      local cold = kind == Rocket and b.weapon.cold
      local s = d*(1.6-(dx*vx+dy*vy)/(d*vm))
      if (best == nil or s < score) and not (cold and d > cold) then
        best, score = b, s
      end
    end
  end
  return best
end

function Rocket:steer(dt)
  if self.goal == nil or self.goal.to_remove or self.goal.points and self.goal.points <= 0 then
    self.goal = self:find_goal()
    if self.goal == nil then
      return
    end
  end
  local g = self.goal
  local tx, ty = g.position.x, g.position.y
  -- drones clear the satellites first
  if self.weapon.hunts and g.swarm and #g.swarm.sats > 0 then
    local best, bd = nil, nil
    for _,sat in ipairs(g.swarm.sats) do
      local d = (tx+sat.x-self.position.x)^2+(ty+sat.y-self.position.y)^2
      if best == nil or d < bd then
        best, bd = sat, d
      end
    end
    tx, ty = tx+best.x, ty+best.y
  end
  -- turn the speed relative to the target, keeping its magnitude
  local vx, vy = self.speed.x-g.speed.x, self.speed.y-g.speed.y
  local da = math.atan2(ty-self.position.y, tx-self.position.x)-math.atan2(vy, vx)
  da = (da+math.pi)%(2*math.pi)-math.pi
  local step = self.weapon.turn*dt
  da = math.max(-step, math.min(step, da))
  local ca, sa = math.cos(da), math.sin(da)
  self.speed = Vec2D.n(vx*ca-vy*sa+g.speed.x, vx*sa+vy*ca+g.speed.y)
end

function Rocket:contains(pos)
  return false
end

function Rocket:impact(pos)
  self.to_remove =true
  return {}
end

function Rocket:itinerary(old, dt)
  self.life = self.life + dt*ticks_per_second
  if self.life >= self.max_life then
    self.to_remove = true
  end
  if self.weapon.split and self.life >= self.weapon.split and not self.to_remove then
    self.to_remove = true
    self.splitting = true
  end
  if self.weapon.turn then
    self:steer(dt)
  end
  if (old-self.__itinerary[#self.__itinerary]):mod2() >=100 then
    if #self.__itinerary>self.max_histo then
      table.remove(self.__itinerary,1)
    end
    self.__itinerary[#self.__itinerary+1] = old
    self.marks = self.marks+1
  end
end

function Rocket:score_hit(points)
  local owner = self.owner
  owner.score = owner.score+points
  -- the score on screen waits for the light of the hit
  if getmetatable(owner) == Player then
    owner.unseen = owner.unseen+points
    signal.after(self.position, function() owner.unseen = owner.unseen-points end)
  end
  if not self.shot.hit then
    self.shot.hit = true
    self.owner.hits = self.owner.hits+1
  end
end

function Rocket:target(b)
  if b.player ~= self.owner then
    self:score_hit(self.weapon.damage)
    if self.weapon.cost > 0 then
      self.origin.rockets = math.min(self.origin.rockets+1, self.origin.max_rockets)
    end
  else
    self.owner.score  = self.owner.score-30
  end
end

-- a satellite got in the way
function Rocket:intercepted()
  self:score_hit(5)
  self.armor = self.armor-1
  if self.armor <= 0 then
    self.to_remove = true
  end
end

-- ran into an enemy rocket or asteroid
function Rocket:struck(armor, other)
  self.armor = self.armor-armor
  if self.armor <= 0 then
    self.to_remove = true
    other:score_hit(self.hit_radius > 0 and 15 or 5)
  end
end

-- clusters and drone carriers are replaced by their load, through the usual
-- remove() mechanism; a well projectile opens its well
function Rocket:split()
  local out, w = {}, self.weapon
  audio.play_at(w.deploy and "well" or "split", self.position)
  fx.burst(self.position, self.speed, self.color, 4, 14)
  if w.deploy then
    universe:add_well(self.position)
    return out
  end
  local v = self.speed-self.origin.speed
  for i=1,w.count do
    local a = (i-(w.count+1)/2)*w.spread
    local ca, sa = math.cos(a), math.sin(a)
    local s = Vec2D.n(v.x*ca-v.y*sa, v.x*sa+v.y*ca)+self.origin.speed
    out[#out+1] = Rocket.n(1*self.position, s, self.origin, self.color, weapons[w.into], self.shot)
  end
  return out
end

function Rocket:explode()
  local w = self.weapon
  local color = w.blast == "emp" and {red=0.4,green=0.8,blue=1} or {red=1,green=0.8,blue=0.4}
  fx.ring(self.position, self.origin.speed, color, 5, w.radius, 0.7)
  fx.ring(self.position, self.origin.speed, color, 2, w.radius*0.7, 1)
  fx.burst(self.position, self.origin.speed, color, 14, w.radius*0.5)
  grid.ripple(self.position, w.radius*0.7)
  audio.play_at(w.blast, self.position)
  if w.blast == "nuke" then
    fx.quake(self.position)
  end
  for _,b in ipairs(universe.bodies) do
    local kind = getmetatable(b)
    local d = (b.position-self.position):mod()-b.radius
    if d < w.radius then
      if kind == Body and b.points > 0 then
        if w.blast == "emp" then
          if b.player ~= self.owner then
            Defence.disable(b, w.force)
            self:score_hit(5)
          end
        else
          local damage = w.force*(1-math.max(0, d)/w.radius)
          if b.swarm then
            b.swarm:destroy()
          end
          b:hurt(damage)
          if b.player ~= self.owner then
            self:score_hit(math.floor(damage))
          else
            self.owner.score = self.owner.score-30
          end
        end
      elseif kind == Rocket and b ~= self and w.blast == "nuke" and not b.to_remove then
        b.armor = b.armor-4
        if b.armor <= 0 then
          b.to_remove = true
          if b.owner ~= self.owner then
            self:score_hit(5)
          end
        end
      end
    end
  end
end

function Rocket:remove()
  if self.splitting then
    return self:split()
  end
  if self.weapon.blast then
    self:explode()
  end
  -- print('destroy rocket')
  -- print(self.life)
 -- if self.life >= self.max_life then
    local d={}
    fx.burst(self.position, self.origin.speed, self.color, 5, 22)
    audio.play_at("pop", self.position)
    local N = math.random(4,10)
    for i =1,N do
       d[#d+1] = Debris.n(self.position+Vec2D.rand(5),self.speed+Vec2D.rand(30), self.color, 1)
    end
    return d
  --end
  --return nil
end

DeadPlanet = {}
DeadPlanet.__index = DeadPlanet

function DeadPlanet.n(position, speed, mass, radius , poly)
  local r = {}
  setmetatable(r,DeadPlanet)

  r.position = position
  r.accelleration = Vec2D.null()
  r.speed = speed
  r.mass = mass

  r.to_remove = false

  r.color = {red=0.5,green=0.5,blue=0.5,alpha=1}
  r.radius = radius
  r.s_radius = r.radius^2
  r.poly = poly

  return r
end

function DeadPlanet:itinerary(old, dt)
end

function DeadPlanet:draw(scale)
  love.graphics.push()
  love.graphics.translate(self.position.x, self.position.y)
  draw_globe(self, scale, 0.06, 1, 5, false)
  love.graphics.pop()
end

function DeadPlanet:target(b)
end

function DeadPlanet:remove()
  fx.shatter(self)
  audio.play_at("explode", self.position, 0.6)
  return {}
end

function DeadPlanet:contains(pos)
  local rp = pos-self.position
  if rp:mod2() < self.s_radius then
    return PointWithinShape(self.poly, rp.x,rp.y)
  end
  return false
end

function DeadPlanet:impact(obj)
  local pos = obj.position
  local speed = obj.speed
  local force = 1
  local scale = 1
  if getmetatable(obj) == Debris then
    force = obj.radius/10
    scale = obj.radius
  end

  local max = #self.poly/2
  for i=1,max do
    local x = self.poly[i*2-1]
    local y = self.poly[i*2]

    local v = Vec2D.n(x+self.position.x,y+self.position.y)
    local d = (v-pos):mod2()
    if d<max then
      local int = 0.02*(1-math.abs(d/max))*scale
      local lr = (1 - int +(math.random()-0.5)*0.08)*math.sqrt(x*x+y*y)
      self.poly[i*2-1]= lr*math.cos(i*math.pi/10)
      self.poly[i*2]= lr*math.sin(i*math.pi/10)
    end
  end
  local to_generate = {}

  local mass =1
  local d = math.random(2,9)
  local base = -(math.random()*0.2+0.1)*speed:mod()
  local ip = self.position-pos
  local vbase = base/5*ip
  for i=1,d do
    to_generate[i] = Debris.n(pos+vbase*0.07+Vec2D.rand(10),self.speed*0.8+vbase*0.2+Vec2D.rand(5), self.color, mass)
  end
  return to_generate
end

Debris = {}
Debris.__index = Debris


function Debris.n(position, speed , color, mass)
  local r = {}
  setmetatable(r,Debris)

  r.position = position
  r.max_life = 1500
  r.life =0
  r.speed = speed
  r.mass = mass
  r.color = color
  r.to_remove = false
  r.radius = 0.5
  r.accelleration= Vec2D.null()
  r.s_radius = 0.25
  local delta = 2*math.pi/5

  return r
end

function Debris:itinerary(old, dt)
  self.life = self.life+dt*ticks_per_second
  if self.life>=self.max_life then
    self.to_remove = true
  end
end

function Debris:draw()
  love.graphics.setColor(self.color.red, self.color.green, self.color.blue, math.max(0, 1-self.life/self.max_life))
  love.graphics.points(self.position.x, self.position.y)
end

function Debris:target(b)
end

function Debris:impact(pos)
  self.to_remove= true
  return {}
end

function Debris:remove()
  --- print('destroy debris')
  return nil
end

function Debris:contains(pos)
  local rp = pos-self.position
  return rp:mod2() < self.s_radius
end


Star = {}
Star.__index = Star


function Star.n(position , mass, radius)
  local r = {}
  setmetatable(r,Star)

  r.position = position
  r.accelleration = Vec2D.null()
  r.speed = Vec2D.null()
  r.mass = mass
  r.color = {red=1,green=1,blue=0.4}
  r.to_remove = false
  r.radius = radius
  r.s_radius = r.radius^2
  return r
end

function Star:itinerary(old, dt)
end

function Star:draw(scale)
  local c, r, t = self.color, self.radius, fx.time
  love.graphics.push()
  love.graphics.translate(self.position.x, self.position.y)
  love.graphics.setColor(c.red*0.45, c.green*0.3, c.blue*0.2, 1)
  love.graphics.circle('fill', 0, 0, r, 40)
  fx.pen(scale)
  -- jagged corona: two noisy outlines moving out of phase, plus flares
  for ring=1,2 do
    local line = {}
    for i=0,35 do
      local a = i*math.pi/18
      local noise = love.math.noise(2*math.cos(a)+ring*9, 2*math.sin(a)+ring*9, t*(0.5+0.3*ring))
      local tooth = (i%2==0) and 0.12 or 0
      local d = r*(1.02 + 0.16*ring*noise + tooth*noise*ring)
      line[#line+1] = d*math.cos(a)
      line[#line+1] = d*math.sin(a)
    end
    love.graphics.setColor(1, ring==1 and 0.75 or 0.45, 0.2, ring==1 and 0.8 or 0.5)
    love.graphics.polygon('line', line)
  end
  for i=0,11 do
    local a = i*math.pi/6 + t*0.05
    local len = love.math.noise(i*7.3, t*0.7)
    if len > 0.45 then
      love.graphics.setColor(1, 0.6, 0.2, len-0.2)
      love.graphics.line(r*1.4*math.cos(a), r*1.4*math.sin(a), r*(1.4+0.6*len)*math.cos(a), r*(1.4+0.6*len)*math.sin(a))
    end
  end
  love.graphics.setColor(c.red, c.green, c.blue, 1)
  love.graphics.circle('line', 0, 0, r, 40)
  love.graphics.pop()
end

function Star:target(b)
end

function Star:remove()
  self.to_remove = false
  return {self}
end

function Star:contains(pos)
  local rp = pos-self.position
  return rp:mod2() < self.s_radius
end

function Star:impact()
end
