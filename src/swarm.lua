-- Defensive satellites orbiting a planet. They dive at enemy rockets that come
-- close and both are lost. They live in their planet's frame (body.swarm), not
-- in universe.bodies, so gravity and Phys:collision_manager never see them.
Swarm = {}
Swarm.__index = Swarm

Swarm.reach = 34      -- how far outside the ring rockets are noticed
Swarm.dive_speed = 110
Swarm.hit_radius = 7

function Swarm.n(body, count, rebuild)
  local s = {}
  setmetatable(s, Swarm)
  s.body = body
  s.max = count
  s.rebuild = rebuild or 22
  s.ring = body.radius + 20
  s.phase = 0
  s.build = 0
  s.sats = {}
  for i=1,count do
    s:add(i)
  end
  body.swarm = s
  return s
end

function Swarm:home(slot)
  local a = self.phase + slot*2*math.pi/self.max
  return self.ring*math.cos(a), self.ring*math.sin(a)
end

function Swarm:add(slot)
  local sat = {slot=slot}
  sat.x, sat.y = self:home(slot)
  self.sats[#self.sats+1] = sat
end

function Swarm:free_slot()
  for i=1,self.max do
    local used = false
    for _,s in ipairs(self.sats) do
      used = used or s.slot == i
    end
    if not used then
      return i
    end
  end
end

local function move(sat, x, y, step)
  local dx, dy = x-sat.x, y-sat.y
  local d = math.sqrt(dx*dx+dy*dy)
  if d <= step then
    sat.x, sat.y = x, y
  else
    sat.x, sat.y = sat.x+dx/d*step, sat.y+dy/d*step
  end
end

function Swarm:update(dt)
  local body = self.body
  if body.points <= 0 then
    return
  end
  self.phase = self.phase + 0.7*dt
  if #self.sats < self.max then
    self.build = self.build + dt
    if self.build >= self.rebuild then
      self.build = 0
      self:add(self:free_slot())
      if getmetatable(body.player) == Player then
        audio.play_at("build", body.position)
      end
    end
  end

  local busy = {}
  for _,r in ipairs(universe.bodies) do
    if getmetatable(r) == Rocket and r.owner ~= body.player and not r.to_remove then
      local x, y = r.position.x-body.position.x, r.position.y-body.position.y
      if x*x+y*y < (self.ring+self.reach)^2 then
        local best, bd = nil, nil
        for i,s in ipairs(self.sats) do
          local d = (s.x-x)^2+(s.y-y)^2
          if not busy[s] and (best == nil or d < bd) then
            best, bd = i, d
          end
        end
        if best then
          local s = self.sats[best]
          busy[s] = true
          move(s, x, y, self.dive_speed*dt)
          if (s.x-x)^2+(s.y-y)^2 < (self.hit_radius+r.hit_radius*0.6)^2 then
            table.remove(self.sats, best)
            fx.burst(r.position, body.speed, body.color, 5, 18)
            audio.play_at("zap", r.position)
            r:intercepted()
          end
        end
      end
    end
  end
  for _,s in ipairs(self.sats) do
    if not busy[s] then
      local x, y = self:home(s.slot)
      move(s, x, y, self.dive_speed*dt)
    end
  end
end

function Swarm:destroy()
  for _,s in ipairs(self.sats) do
    fx.burst(self.body.position+Vec2D.n(s.x,s.y), self.body.speed, self.body.color, 2, 10)
  end
  self.sats = {}
end

-- drawn by Body:draw, already translated to the planet
function Swarm:draw(scale)
  local c = self.body.color
  local k = math.max(1, 0.8/scale)
  fx.pen(scale)
  for _,s in ipairs(self.sats) do
    local a = math.atan2(s.y, s.x)
    local tx, ty = -math.sin(a)*5*k, math.cos(a)*5*k
    love.graphics.setColor(c.red, c.green, c.blue, 0.9)
    love.graphics.line(s.x-tx, s.y-ty, s.x+tx, s.y+ty)
    love.graphics.setColor(1, 1, 1, 0.9)
    love.graphics.circle('line', s.x, s.y, 1.6*k, 4)
  end
end
