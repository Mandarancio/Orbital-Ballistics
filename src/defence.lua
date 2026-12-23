-- Planet systems other than the satellites: laser, repair crews and decoys.
-- body.laser = {cool, period, beam}, body.repair = points per second,
-- body.decoys = {max, list, build}. Used by both sides.
Defence = {}
Defence.laser_range = 95      -- from the surface
Defence.decoy_radius = 14

function Defence.add_laser(body, period)
  body.laser = {cool=0, period=period or 6, beam=nil}
end

function Defence.add_decoys(body, count)
  body.decoys = {max=count, list={}, build=0}
  for i=1,count do
    body.decoys.list[i] = {a=i*2*math.pi/count}
  end
end

local function decoy_offset(body, d)
  local r = body.radius+85
  return r*math.cos(d.a), r*math.sin(d.a)
end

-- offset of a random live decoy, for the AI to aim at
function Defence.pick_decoy(body)
  if body.decoys and #body.decoys.list > 0 then
    return decoy_offset(body, body.decoys.list[math.random(#body.decoys.list)])
  end
end

-- hit by an EMP
function Defence.disable(body, time)
  if body.laser then
    body.laser.cool = math.max(body.laser.cool, time)
  end
  if body.swarm then
    body.swarm:destroy()
    body.swarm.build = -time
  end
end

function Defence.update(body, dt)
  if body.points <= 0 then
    return
  end
  if body.repair and body.points < 100 then
    body.points = math.min(100, body.points+body.repair*dt)
  end
  local laser, decoys = body.laser, body.decoys
  if laser then
    laser.cool = math.max(0, laser.cool-dt)
    if laser.beam then
      laser.beam.t = laser.beam.t-dt
      if laser.beam.t <= 0 then
        laser.beam = nil
      end
    end
  end
  if decoys then
    for _,d in ipairs(decoys.list) do
      d.a = d.a-0.25*dt
    end
    if #decoys.list < decoys.max then
      decoys.build = decoys.build+dt
      if decoys.build > 20 then
        decoys.build = 0
        decoys.list[#decoys.list+1] = {a=math.random()*2*math.pi}
      end
    end
  end
  if not (decoys or laser and laser.cool == 0) then
    return
  end
  local near, nd = nil, (body.radius+Defence.laser_range)^2
  for _,r in ipairs(universe.bodies) do
    if getmetatable(r) == Rocket and r.owner ~= body.player and not r.to_remove then
      local x, y = r.position.x-body.position.x, r.position.y-body.position.y
      local d = x*x+y*y
      if d < nd then
        near, nd = r, d
      end
      if decoys then
        for i=#decoys.list,1,-1 do
          local dx, dy = decoy_offset(body, decoys.list[i])
          if (dx-x)^2+(dy-y)^2 < Defence.decoy_radius^2 then
            table.remove(decoys.list, i)
            fx.burst(r.position, body.speed, body.color, 6, 20)
            audio.play_at("pop", r.position)
            r.to_remove = true
            break
          end
        end
      end
    end
  end
  if laser and laser.cool == 0 and near and not near.to_remove then
    laser.cool = laser.period
    laser.beam = {t=0.25, x=near.position.x-body.position.x, y=near.position.y-body.position.y}
    audio.play_at("laser", body.position)
    fx.burst(near.position, body.speed, body.color, 4, 14)
    near:intercepted()
  end
end

-- drawn by Body:draw, already translated to the planet
function Defence.draw(body, scale)
  local c, laser = body.color, body.laser
  fx.pen(scale)
  if laser then
    -- the ring fills up while the laser recharges
    local r = body.radius+6/scale
    local q = 1-math.min(1, laser.cool/laser.period)
    love.graphics.setColor(0.4, 0.9, 1, q == 1 and 0.9 or 0.45)
    if q > 0.02 then
      love.graphics.arc('line', 'open', 0, 0, r, -math.pi/2, -math.pi/2+q*2*math.pi, 24)
    end
    if laser.beam then
      love.graphics.setColor(0.7, 1, 1, laser.beam.t*4)
      fx.pen(scale, 1.6)
      love.graphics.line(0, 0, laser.beam.x, laser.beam.y)
      fx.pen(scale)
    end
  end
  if body.decoys then
    for i,d in ipairs(body.decoys.list) do
      local x, y = decoy_offset(body, d)
      love.graphics.setColor(c.red, c.green, c.blue, 0.35+0.3*math.sin(fx.time*3+i))
      love.graphics.circle('line', x, y, math.max(7, 5/scale), 10)
    end
  end
end
