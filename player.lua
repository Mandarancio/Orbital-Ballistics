Player = {}
Player.__index = Player

function Player.n(name, bodies, selected)
  local p = {}
  setmetatable(p,Player)
  p.name = name
  p.bodies = bodies
  p.selected = selected
  p.tot_value = 0
  for _,b in pairs(bodies) do
    p.tot_value = p.tot_value+ b.value
    b.player = p
  end
  p.score = 0
  p.shots = 0
  p.cool = {}
  p.hits = 0
  p.weapon = "standard"
  p.unseen = 0
  p.weapons = weapon_order
  selected.selected = true

  p.launching = {
    status = false,
    x = 0,
    y = 0
  }
  return p
end

function Player:points()
  local point=0
  for _,b in pairs(self.bodies) do
    point =point+ b.points*b.value
  end
  return self.tot_value > 0 and point/self.tot_value or 0
end

function Player:selectNext()
  local sel = self.selected
  local id_i = sel.id - 1
  local N = #self.bodies
  local id_n = (id_i + 1)% N
  while self.bodies[id_n+1].points <= 0 and id_i ~= id_n do
    id_n = (id_n + 1) % N
  end
  sel.selected = false
  sel = self.bodies[id_n+1]
  
  sel.selected = true
  self.selected = sel
end

PlayerAI = {}
PlayerAI.__index = PlayerAI

-- config: error (aim error in radians), interval {min, random extra} in
-- seconds, weapons (names), passive (never shoots)
function PlayerAI.n(name, bodies, selected, enemy, config)
  local p = {}
  setmetatable(p,PlayerAI)
  p.name = name
  p.bodies = bodies
  p.selected = selected
  p.tot_value = 0
  for _,b in pairs(bodies) do
    p.tot_value = p.tot_value+ b.value
    b.player = p
  end
  p.score = 0
  p.shots = 0
  p.cool = {}
  p.hits = 0
  if selected then
    selected.selected = true
  end
  p.t = 0
  p.enemy = enemy
  p.config = config
  p.next_shot = 3
  p.launching = {}
  return p
end

function PlayerAI:selectNext()
  --- Nothing to do
end

function PlayerAI:points()
  local point=0
  for _,b in pairs(self.bodies) do
    point =point+ b.points*b.value
  end
  return self.tot_value > 0 and point/self.tot_value or 0
end

function PlayerAI:update(dt)
  self.t = self.t +dt
  if self.volley and #self.volley > 0 then
    return self:update_volley()
  end
  if self.config.passive or self.t < self.next_shot then
    return nil
  end
  self.next_shot = self.t+0.7
  self:switch_selected()
  local o = self.selected
  if o == nil then
    return nil
  end
  local target = self:select_target(o)
  if target == nil then
    return nil
  end
  local r = self:fire(o, target)
  if r then
    local wait = self.config.interval
    self.next_shot = self.t+wait[1]+wait[2]*math.random()
    self:call_volley(o, target)
  end
  return r
end

function PlayerAI:fire(o, target)
  local weapon = self:select_weapon(o, target)
  local v = self:find_shot(o, target, weapons[weapon])
  return v and o:launch(v.x, v.y, weapon)
end

-- other planets join in on the same target, one shortly after the other
function PlayerAI:call_volley(o, target)
  local free = {}
  for _,p in ipairs(self.bodies) do
    if p ~= o and p.points > 0 and p.rockets > 0 then
      table.insert(free, math.random(#free+1), p)
    end
  end
  -- fair play: volleys grow during the battle, and are small against a few planets,
  -- never against a lone one
  local targets = 0
  for _,p in ipairs(self.enemy.bodies) do
    targets = targets+(p.points > 0 and 1 or 0)
  end
  local size = math.min(self.config.volley or 1, 1+math.floor(self.t/15), targets > 1 and targets+1 or 1)
  self.volley = {target=target, t=self.t+0.4}
  for i=1,math.min(#free, size-1) do
    self.volley[i] = free[i]
  end
end

function PlayerAI:update_volley()
  local v = self.volley
  if self.t < v.t then
    return nil
  end
  v.t = self.t+0.4
  local o = table.remove(v)
  if o.points > 0 and o.rockets > 0 and v.target.points > 0 then
    return self:fire(o, v.target)
  end
end

function PlayerAI:select_weapon(o, target)
  local w = self.config.weapons[math.random(#self.config.weapons)]
  if target.swarm and #target.swarm.sats >= 3 and math.random() < 0.5 then
    for _,name in ipairs(self.config.weapons) do
      if name == "cluster" then
        w = name
      end
    end
  end
  if not o:can_launch(w) then
    w = "standard"
  end
  return w
end

-- tries shots in a simulation of the next seconds, returns the launch vector
-- of the best one with the aim error added, or nil if nothing gets close
function PlayerAI:find_shot(o, target, weapon)
  local dx, dy = target.position.x-o.position.x, target.position.y-o.position.y
  local base = math.atan2(dy, dx)
  local top = max_rocket_speed*weapon.speed
  -- guided weapons find their way
  if weapon.turn or weapon.into == "drone" then
    return Vec2D.n(math.cos(base), math.sin(base))*(0.95*max_rocket_speed)
  end
  local time = math.min(15, 2.5*math.sqrt(dx*dx+dy*dy)/top+1.5)
  local f = universe:forecast(time, 0.05, target)
  local ox, oy
  if target.decoys and math.random() < 0.45 then
    ox, oy = Defence.pick_decoy(target)
  end
  local function try(a, p)
    local ca, sa = math.cos(a), math.sin(a)
    return universe:try_shot(f, o.position.x+(o.radius+5)*ca, o.position.y+(o.radius+5)*sa,
      o.speed.x+p*top*ca, o.speed.y+p*top*sa, target, weapon.gravity, ox, oy)
  end
  local best, ba, bp = math.huge, base, 1
  for i=0,16 do
    local a = base + (i%2==0 and 1 or -1)*math.ceil(i/2)*0.16
    for p=1,0.5,-0.25 do
      if best > 0 then
        local d = try(a, p)
        if d < best then
          best, ba, bp = d, a, p
        end
      end
    end
  end
  local step = 0.08
  while best > 0 and step > 0.002 do
    local a0, p0 = ba, bp
    for i=1,4 do
      local a = a0 + (i==1 and step or i==2 and -step or 0)
      local p = math.max(0.35, math.min(1, p0 + (i==3 and step or i==4 and -step or 0)))
      local d = try(a, p)
      if d < best then
        best, ba, bp = d, a, p
      end
    end
    if ba == a0 and bp == p0 then
      step = step/2
    end
  end
  if best > 25 then
    return nil
  end
  -- old information makes for worse aim
  local spread = self.config.error
  if signal.speed then
    spread = spread*(1+0.25*math.min(4, math.sqrt(dx*dx+dy*dy)/signal.speed))
  end
  local function noise()
    return (math.random()+math.random()+math.random()-1.5)*2*spread
  end
  ba = ba+noise()
  bp = math.max(0.3, math.min(0.99, bp*(1+noise()*0.5)))
  return Vec2D.n(math.cos(ba), math.sin(ba))*(bp*max_rocket_speed)
end

function PlayerAI:switch_selected()
  local ready = {}
  for _,p in ipairs(self.bodies) do
    if p.points > 0 and p.rockets > 0 then
      ready[#ready+1] = p
    end
  end
  if self.selected ~= nil then
    self.selected.selected = false
  end
  self.selected = ready[math.random(math.max(1, #ready))]
  if self.selected ~= nil then
    self.selected.selected = true
  end
end

-- usually the nearest planet, half of the time the escorted one if there is any
function PlayerAI:select_target(o)
  local alive, nearest, d, weakest = {}, nil, nil, nil
  for _,p in ipairs(self.enemy.bodies) do
    if p.points > 0 then
      if p.vip and math.random() < 0.5 then
        return p
      end
      alive[#alive+1] = p
      if weakest == nil or p.points*p.armor < weakest.points*weakest.armor then
        weakest = p
      end
      local vd = (o.position-p.position):mod2()
      if nearest == nil or vd < d then
        nearest, d = p, vd
      end
    end
  end
  if weakest and math.random() < (self.config.focus or 0) then
    return weakest
  end
  if #alive > 0 and math.random() < 0.35 then
    return alive[math.random(#alive)]
  end
  return nearest
end
