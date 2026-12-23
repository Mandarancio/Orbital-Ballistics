
Phys = {}
Phys.__index = Phys

function find(table, value)
  for k,v in pairs(table) do
    if v==value then
      return k
    end
  end
  return nil
end

function Phys.n(G)
  local p = {}
  setmetatable(p,Phys)
  p.G = G
  p.bodies = {}
  return p
end

function Phys:gforce(a,b)
  local r = (a.position-b.position):mod2()
  local m = a.mass*b.mass
  return self.G*m/r
end

function Phys:orbit_speed(mass,r)
  local mu = self.G*mass
  local eps = -mu/(2*r)
  local sp = math.sqrt(2*(mu/r+eps))
  return sp
end

function Phys:update(dt)

  local to_remove={}
  local to_add ={}
  for i = 1,#self.bodies do
    local b1 = self.bodies[i]
    local old_speed= 1*b1.speed
    local accelleration = Vec2D.null()
    if b1.to_remove then
      to_remove[#to_remove+1] = b1
    end
    for j = 1,#self.bodies do
      local b2 = self.bodies[j]
      -- debris ignore each other: there can be a lot of them
      if i~=j and not (getmetatable(b1)==Debris and getmetatable(b2)==Debris) then

        -- compute distance
        local v = b1.position-b2.position
        local d = v:mod()
        self:collision_manager(b1,b2,d,to_remove,to_add)
        if b2.mass > 1 and not b2.to_remove then
          local f = self:gforce(b1,b2)
          -- udpate speed
          -- a = f/m
          local m_a1 = f/b1.mass
          -- local m_a2 = f/b2.mass
          local a1 = -m_a1*v/d
          -- local a2 = m_a2*v/d
          accelleration = accelleration + a1
          -- s = s+a*dt
          --b1.speed = b1.speed + a1*dt
          -- b2.speed = b2.speed + a2*dt
          -- end
        end
      end
    end
    -- update position
    -- p = p+s*dt
    -- b1.lasts:add(b1.position)
    b1:itinerary(b1.position, dt)
    b1.speed= b1.speed + (accelleration)*dt
    b1.position = b1.position + (b1.speed+old_speed)*dt/2
  end
  for i=1,#to_remove do
    local toi = find(self.bodies,to_remove[i])
    if to_remove[i]~=nil and toi ~=nil then

      local rest = to_remove[i]:remove()
      table.remove(self.bodies, toi )
      if rest~= nil then
        for _,p in pairs(rest) do
          to_add[#to_add+1]=p
        end
      end
    end
  end
  for _,o in pairs(to_add) do
    self.bodies[#self.bodies+1] = o
  end
end

function Phys:preview(obj, orig)
  local itinerary = {}
  itinerary[1]=obj.position.x-orig.position.x
  itinerary[2]=obj.position.y- orig.position.y

  local simple_objects = {}
  simple_objects[1] = {mass= orig.mass, position = 1*orig.position, speed = 1*orig.speed}
  for _,o in pairs(self.bodies) do
    if o~= orig and o.mass > 1 then
      simple_objects[#simple_objects+1]={mass = o.mass, position = 1*o.position, speed = 1*o.speed}
    end
  end

  local dt = 0.05
  for t=1,60 do
    local t_speed = 1*obj.speed
    local t_acc = Vec2D.null()

    -- for i=1,#simple_objects do
    --   local a= simple_objects[i]
    --   local old_speed = 1*a.speed
    --   local acc = Vec2D.null()
    --   for j=1,#simple_objects do
    --     if j~=i then
    --       local b = simple_objects[j]
    --       local v = b.position-a.position
    --       local d = v:mod()
    --       local f = self:gforce(a,b)
    --       local m_a1 = f/a.mass
    --       local a1 = m_a1*v/d
    --       acc = acc + a1
    --     end
    --   end
    --   a.speed= a.speed + (acc)*dt
    --   a.position = a.position + (a.speed+old_speed)*dt/2
    -- end

    for i=1,#simple_objects do
      local b = simple_objects[i]
      local v = obj.position-b.position
      local d = v:mod()
      local f = self:gforce(obj,b)
      local m_a1 = f/obj.mass
      local a1 = -m_a1*v/d
      t_acc = t_acc + a1
    end
    if t_acc:mod() > 1e4 then
      return itinerary
    end
    obj.speed = obj.speed+(t_acc)*dt
    obj.position = obj.position + (obj.speed+t_speed)*dt/2

    itinerary[#itinerary+1]=  obj.position.x - orig.position.x
    itinerary[#itinerary+1]=  obj.position.y - orig.position.y --obj.position.y- simple_objects[1].position.y

  end
  return itinerary
end

-- future positions of the heavy bodies, used by the AI to test its shots
function Phys:forecast(time, dt)
  local f = {dt=dt, steps=math.ceil(time/dt), obj={}, x={}, y={}, m={}, r={}}
  local vx, vy = {}, {}
  for _,o in ipairs(self.bodies) do
    if o.mass > 1 and not o.to_remove then
      local n = #f.obj+1
      f.obj[n], f.m[n], f.r[n] = o, o.mass, o.radius
      f.x[n], f.y[n] = {o.position.x}, {o.position.y}
      vx[n], vy[n] = o.speed.x, o.speed.y
    end
  end
  local n = #f.obj
  for s=1,f.steps do
    for i=1,n do
      local ax, ay = 0, 0
      local xi, yi = f.x[i][s], f.y[i][s]
      for j=1,n do
        if j ~= i then
          local dx, dy = f.x[j][s]-xi, f.y[j][s]-yi
          local d2 = dx*dx+dy*dy+1
          local k = self.G*f.m[j]/(d2*math.sqrt(d2))
          ax, ay = ax+k*dx, ay+k*dy
        end
      end
      vx[i], vy[i] = vx[i]+ax*dt, vy[i]+ay*dt
    end
    for i=1,n do
      f.x[i][s+1] = f.x[i][s]+vx[i]*dt
      f.y[i][s+1] = f.y[i][s]+vy[i]*dt
    end
  end
  return f
end

-- closest approach of a shot to the target's surface; 0 is a hit. Shots that
-- run into something else are penalized.
function Phys:try_shot(f, x, y, vx, vy, target)
  local best = math.huge
  local dt, n = f.dt, #f.obj
  for s=1,f.steps do
    local ax, ay = 0, 0
    for i=1,n do
      local dx, dy = f.x[i][s]-x, f.y[i][s]-y
      local d2 = dx*dx+dy*dy
      local d = math.sqrt(d2)
      if f.obj[i] == target then
        if d <= f.r[i] then
          return 0
        end
        best = math.min(best, d-f.r[i])
      elseif d <= f.r[i] then
        return best+200
      end
      local k = self.G*f.m[i]/(d2*d)
      ax, ay = ax+k*dx, ay+k*dy
    end
    vx, vy = vx+ax*dt, vy+ay*dt
    x, y = x+vx*dt, y+vy*dt
  end
  return best
end

function Phys:collision_manager(a,b,d, to_remove, to_add)
  local atype = getmetatable(a)
  local btype = getmetatable(b)
  if a.to_remove or b.to_remove then
    return
  end
  if atype==btype and atype== Rocket then
    -- rockets of the same side fly through each other (cluster bomblets start together)
    if a.owner == b.owner then
      return
    end
    if (a.position-b.position):mod2()<25 then
      a.to_remove = true
      b.to_remove = true
      to_remove[#to_remove+1] = a
      to_remove[#to_remove+1] = b
    end
    return
  end
  if (d<a.radius+b.radius) then
    if btype == Rocket  and atype == Body then
      local l_to_add = a:impact(b)
      b:target(a)
      b.to_remove = true
      to_remove[#to_remove+1] = b
      if a.points <=0 then
        to_remove[#to_remove+1] = a
      end
      for _,o in pairs(l_to_add) do
        to_add[#to_add+1] = o
      end
    elseif atype== Rocket and btype == Body then
      local l_to_add = b:impact(a)
      a:target(b)
      a.to_remove = true
      to_remove[#to_remove+1] = a
      if b.points <=0 then
        to_remove[#to_remove+1] = b
      end
      for _,o in pairs(l_to_add) do
        to_add[#to_add+1] = o
      end
    elseif (atype==Rocket and btype==DeadPlanet and b.solid) or (atype==DeadPlanet and a.solid and btype==Rocket) then
      -- mission scenery: the rocket is lost, the wreck only gets a crater
      local rocket = (atype==Rocket) and a or b
      local wreck = (atype==Rocket) and b or a
      rocket.to_remove = true
      to_remove[#to_remove+1] = rocket
      for _,o in pairs(wreck:impact(rocket)) do
        to_add[#to_add+1] = o
      end
    elseif (atype== Debris) then
      a.to_remove = true
      to_remove[#to_remove+1]=a
      b:impact(a)
    elseif (btype== Debris) then
      b.to_remove = true
      to_remove[#to_remove+1]=b
      a:impact(b)
    elseif atype==DeadPlanet and btype==DeadPlanet then
      local keep = (a.mass >= b.mass) and a or b
      local gone = (keep==a) and b or a
      local total = keep.mass + gone.mass
      keep.speed = (a.speed*a.mass + b.speed*b.mass)/total
      keep.mass = total
      local new_radius = math.sqrt(keep.radius^2 + gone.radius^2)
      local scale = new_radius/keep.radius
      for k=1,#keep.poly do
        keep.poly[k] = keep.poly[k]*scale
      end
      keep.radius = new_radius
      keep.s_radius = new_radius^2
      gone.to_remove = true
      to_remove[#to_remove+1] = gone
      local mid = (a.position+b.position)*0.5
      for i=1,math.random(4,8) do
        to_add[#to_add+1] = Debris.n(mid+Vec2D.rand(6), (a.speed+b.speed)*0.5+Vec2D.rand(20), keep.color, 1)
      end
    elseif atype==Body and btype==Body then
      a.to_remove = true
      b.to_remove = true
      to_remove[#to_remove+1] = a
      to_remove[#to_remove+1] = b
    elseif (atype==Body and btype==DeadPlanet) or (atype==DeadPlanet and btype==Body) then
      local alive = (atype==Body) and a or b
      alive.to_remove = true
      to_remove[#to_remove+1] = alive
    else
      a.to_remove = true
      b.to_remove = true
      to_remove[#to_remove+1] = a
      to_remove[#to_remove+1] = b
    end
  end
end
