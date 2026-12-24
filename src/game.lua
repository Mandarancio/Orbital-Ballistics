require("player")
require("phys")
require("bodies")
require("vec2d")
require("fx")
require("swarm")
require("grid")
require("tech")
require("difficulty")

Game  = {}
Game.__index = Game

universe = nil

function Game:generate_system(N,M, sun)
  local system = {
    player ={},
    ai = {},
    bodies = {},
    central = nil
  }
  local player_color = {red=0.5,green = 1, blue = 0.5, alpha = 1}
  local ai_color = {red=1, green = 0.5, blue=0.5, alpha =1}
  local min_radius = 20
  local max_radius = 80
  local min_dist = 200
  local max_dist = 3000
  -- light enough not to pull each other out of orbit
  local min_mass = 3
  local max_mass = 6
  local central_body_mass = 0
  local si = 1
  if sun then
    central_body_mass = math.random(100000,400000)
    max_rocket_speed = 300
    system.bodies[1] = Star.n(Vec2D.null(),central_body_mass,math.random(1.2*(max_radius-min_radius), 1.2*max_radius))
    system.central = system.bodies[1]
  else
    central_body_mass = math.random(3000,5000)
    min_radius = 20
    max_radius = 60
    system.player[1] = Body.create("P1N1",Vec2D.null(), Vec2D.null(), math.random(max_radius/2, max_radius), player_color, central_body_mass, 1)
    system.bodies[1] = system.player[1]
    system.central = system.bodies[1]
    max_rocket_speed = 150
    min_dist = 120
    max_dist = 700
    min_mass = 1.5
    max_mass = 3
    si = 2
  end
  max_radius = 10
  -- orbits are kept apart, or planets would crash into each other on their own
  local orbits = {}
  local gap = sun and 130 or 65
  local function pick_orbit()
    local d
    for try=1,100 do
      d = math.random(min_dist,max_dist)
      local free = true
      for _,o in ipairs(orbits) do
        free = free and math.abs(o-d) >= gap
      end
      if free then
        break
      end
    end
    orbits[#orbits+1] = d
    return d
  end
  for i=si,N do
    local d = pick_orbit()
    local x = math.random()
    local r = min_radius+x*(max_radius-min_radius)
    local mass = min_mass + x*(max_mass-min_mass)
    local speed = universe:orbit_speed(central_body_mass,d)
    local a = math.random()*2*math.pi
    local pos = Vec2D.n(d*math.cos(a),d*math.sin(a))
    local spe = Vec2D.n(-speed*math.sin(a), speed*math.cos(a))
    system.player[i]= Body.create("P1"..i.."N",pos,spe,r,player_color,mass, i)
    system.bodies[#system.bodies+1] = system.player[i]
  end
  for i=1,M do
    local d = pick_orbit()
    local x = math.random()
    local r = min_radius+x*(max_radius-min_radius)
    local mass = min_mass + x*(max_mass-min_mass)
    local speed = universe:orbit_speed(central_body_mass,d)
    local a = math.random()*2*math.pi
    local pos = Vec2D.n(d*math.cos(a),d*math.sin(a))
    local spe = Vec2D.n(-speed*math.sin(a), speed*math.cos(a))
    system.ai[i]= Body.create("P2"..i.."N",pos,spe,r,ai_color,mass, i)
    system.bodies[#system.bodies+1] = system.ai[i]
  end
  return system
end

-- same result as generate_system, from the mission data in campaign.lua
function Game:mission_system(m)
  local system = {player={}, ai={}, bodies={}, central=nil}
  local colors = {
    player = {red=0.5,green = 1, blue = 0.5, alpha = 1},
    ai = m.enemy_color or {red=1, green = 0.5, blue=0.5, alpha =1}
  }
  max_rocket_speed = m.sun and 300 or 150
  local mass = m.bodies[1].mass
  for i,d in ipairs(m.bodies) do
    local pos, spe = Vec2D.null(), Vec2D.null()
    if i <= 2 and m.binary then
      -- the two centers circle their center of mass, which is the origin
      local one, two = m.bodies[1], m.bodies[2]
      local total = one.mass+two.mass
      local share = (i == 1 and -two.mass or one.mass)/total
      pos = Vec2D.n(share*m.binary, 0)
      spe = Vec2D.n(0, share*universe:orbit_speed(total, m.binary))
      mass = total
    elseif d.orbit then
      local r, a = d.orbit[1], math.rad(d.orbit[2])
      local speed = universe:orbit_speed(mass, r)
      pos = Vec2D.n(r*math.cos(a), r*math.sin(a))
      spe = Vec2D.n(-speed*math.sin(a), speed*math.cos(a))
    end
    local b = nil
    if d.side == "star" then
      b = Star.n(pos, d.mass, d.radius)
    elseif d.side == "dead" then
      local poly = Body.create("", pos, spe, d.radius, colors.ai, d.mass, 0).poly
      b = DeadPlanet.n(pos, spe, d.mass, d.radius, poly)
      b.solid = true
    else
      local side = system[d.side]
      b = Body.create(d.name, pos, spe, d.radius, colors[d.side], d.mass, #side+1)
      b.armor = d.armor or 1
      b.vip = d.vip
      if d.rockets then
        b.rockets = d.rockets
        b.max_rockets = d.rockets
      end
      b.reload = not (m.no_reload and d.side == "player" or d.unarmed)
      if d.unarmed then
        b.rockets = 0
      end
      b.repair = d.repair
      if d.laser then
        Defence.add_laser(b, d.laser)
      end
      if d.decoys then
        Defence.add_decoys(b, d.decoys)
      end
      if d.swarm then
        Swarm.n(b, d.swarm, d.rebuild)
      end
      side[#side+1] = b
    end
    system.bodies[#system.bodies+1] = b
    system.central = system.central or b
  end
  return system
end

function Game.new(player_name,N_player, N_ai, Player_center, sun, mission)
  local g = {}
  setmetatable(g,Game)
  g.mission = mission
  g.time = 0
  g.over_time = 0
  g.n_player = N_player
  g.player_name = player_name
  g.n_ai = N_ai
  g.player_center = Player_center
  g.in_pause = false
  g.gameover = false
  g.player = nil
  g.ai = nil
  g.scale = 0.5
  universe =  Phys.n(1e2)
  g.winner = ""

  g.sun  = sun
  g.central_body = nil
  g:init()
  -- camera: follows the selected planet, cam_offset eases to 0 when it changes
  g.target_scale = g.scale
  g.cam_target = g.player.selected
  g.cam_offset = Vec2D.null()
  fx.clear()
  grid.clear()
  signal.start(mission and mission.signal)
  signal.look(g.player.selected.position.x, g.player.selected.position.y, g.player)
  return g
end

function Game:draw_rocket(x, y, w, h)
  local th=h/4
  love.graphics.line(x,y,x+w,y,x+w,y-h+th,x+w/2,y-h,x,y-h+th,x,y)
end

function Game:draw_rockets(num, x, y, w, h)
  local ts = 4
  for i=1,num do
    self:draw_rocket(x,y,w,h)
    x = x+w+ts
  end
  if self.player.selected.create>0 then
    local hh = h*self.player.selected.create/reload_ticks
    love.graphics.rectangle('fill', x, y-hh, w, hh)
    love.graphics.rectangle('line', x, y-hh, w, hh)
  end
end

function Game:init()
  local system = nil
  -- skirmish settings
  local ai = difficulty.commander({error=0.13, interval={3.5,2}, weapons=weapon_order})
  if self.mission then
    local m = self.mission
    system = self:mission_system(m)
    local first = system.player[1]
    for _,b in ipairs(system.player) do
      if first.rockets == 0 then
        first = b
      end
    end
    self.storm = m.storm and {t=0, sent=0, plan=difficulty.storm(m.storm)}
    self.player = Player.n(m.you or "Empire", system.player, first)
    tech.apply(self.player)
    self.ai = PlayerAI.n("AI", system.ai, system.ai[1], self.player, difficulty.commander(m.ai, m.act))
    difficulty.fortify(system.ai)
    self.scale = self.mission.scale or self.scale
  elseif self.player_center then
    system = self:generate_system(self.n_player, self.n_ai, self.sun)
    self.player = Player.n(self.player_name, system.player, system.player[math.random(1, self.n_player)])
    self.ai = PlayerAI.n("AI", system.ai, system.ai[math.random(1, self.n_ai)], self.player, ai)
  else
    system = self:generate_system(self.n_ai, self.n_player, self.sun)
    self.player = Player.n(self.player_name, system.ai, system.ai[math.random(1, self.n_player)])
    self.ai = PlayerAI.n("AI", system.player, system.player[math.random(1, self.n_ai)], self.player, ai)
  end
  if not self.mission then
    for _,p in ipairs(system.bodies) do
      if getmetatable(p) == Body then
        Swarm.n(p, 3, 20)
      end
    end
    difficulty.fortify(self.ai.bodies)
  end
  for _,p in pairs(system.bodies) do
    universe.bodies[#universe.bodies+1]=p
  end

  if self.sun then
    self.scale = 0.25
  end
  self.central_body = system.central
  -- for _,p in pairs(system.ai) do
  --   self.universe.bodies[#self.universe.bodies+1]=p
  -- end
end

function Game:camera()
  return self.player.selected.position + self.cam_offset
end

-- offset of a screen point from the selected planet, in screen pixels
function Game:aim(x, y)
  x, y = x-screen.cx+self.cam_offset.x*self.scale, y-screen.cy+self.cam_offset.y*self.scale
  if touch.enabled then
    -- full power is always at the same distance, large enough for a finger, which
    -- this way doesn't cover the mark either
    local k = max_rocket_speed*self.scale/touch.full
    return x*k, y*k
  end
  return x, y
end

function Game:zoom(scale)
  self.target_scale = math.max(1/32, math.min(4, scale))
end

-- call right after the selected planet may have changed, so the view doesn't jump
function Game:retarget()
  local sel = self.player.selected
  if sel ~= self.cam_target then
    self.cam_offset = self.cam_target.position + self.cam_offset - sel.position
    self.cam_target = sel
  end
end

function Game:update_camera(dt)
  self:retarget()
  if self.held then
    self:zoom(self.target_scale*math.exp((self.held == "zoom_in" and 1.4 or -1.4)*dt))
  end
  local k = math.exp(-9*dt)
  self.cam_offset = self.cam_offset*k
  if self.cam_offset:mod()*self.scale < 0.5 then
    self.cam_offset = Vec2D.null()
  end
  self.scale = self.target_scale + (self.scale-self.target_scale)*k
  if math.abs(self.scale/self.target_scale-1) < 1e-3 then
    self.scale = self.target_scale
  end
  local l = self.player.launching
  if l.status then
    l.x, l.y = self:aim(l.mx, l.my)
  end
end

function Game:draw()
  local cam = self:camera()
  local sx, sy = fx.shake_offset()
  stars.draw()
  love.graphics.push()
  love.graphics.translate(screen.cx+sx, screen.cy+sy)
  love.graphics.scale(self.scale, self.scale)
  love.graphics.translate(-cam.x, -cam.y)
  grid.draw(cam, self.scale)
  if signal.speed then
    signal.draw(self.scale)
  else
    for _,body in pairs(universe.bodies) do
      body:draw(self.scale)
    end
  end
  self:draw_wells()
  if self.player.radar then
    self:draw_radar()
  end
  fx.draw(self.scale)
  love.graphics.pop()
end

function Game:draw_wells()
  fx.pen(self.scale)
  for _,w in ipairs(universe.wells) do
    local fade = math.min(1, w.t*3, (w.life-w.t))
    for i=0,3 do
      local q = 1-(fx.time*0.7+i/4)%1
      love.graphics.setColor(0.75, 0.5, 1, 0.7*fade*(1-q)+0.1*fade)
      love.graphics.circle('line', w.position.x, w.position.y, 6+q*w.reach*0.7, 24)
    end
  end
end

-- where the enemy rockets in flight are going
function Game:draw_radar()
  local f = nil
  for _,r in ipairs(universe.bodies) do
    if getmetatable(r) == Rocket and r.owner ~= self.player and not r.weapon.turn then
      f = f or universe:forecast(3.5, 0.07)
      local it, hit = universe:trace(f, r.position.x, r.position.y, r.speed.x, r.speed.y, r.gravity or 1)
      local danger = hit and hit.player == self.player
      -- with delayed signals the harmless ones would only be confusing
      if danger or not signal.speed then
        love.graphics.setColor(1, 0.4, 0.3, danger and 0.9 or 0.35)
        for i=1,#it,4 do
          love.graphics.circle('fill', it[i], it[i+1], 1.2/self.scale, 6)
        end
      end
      if danger then
        fx.pen(self.scale)
        love.graphics.circle('line', it[#it-1], it[#it], (6+2*math.sin(fx.time*10))/self.scale, 10)
      end
    end
  end
end

-- touch controls ---------------------------------------------------------------

-- the buttons to show now: {id, label, x, y, w, h, style}
function Game:buttons()
  local list = {}
  local function add(id, label, x, y, w, h, style)
    list[#list+1] = {id=id, label=label, x=x, y=y, w=w, h=h, style=style, big=w < 100}
  end
  local cx, y0 = screen.cx, screen.oy
  if self.gameover then
    if self:show_result() then
      if self.mission and not self.won then
        add("continue", "RETRY", cx-310, y0+490, 300, 82, "on")
        add("exit", "MISSIONS", cx+10, y0+490, 300, 82)
      elseif self.mission then
        add("continue", "CONTINUE", cx-310, y0+490, 300, 82, "on")
        add("retry", "RETRY", cx+10, y0+490, 300, 82)
      else
        add("continue", "CONTINUE", cx-150, y0+400, 300, 82, "on")
      end
    end
    return list
  elseif self.in_pause then
    add("pause", "RESUME", cx-310, screen.cy+30, 300, 82, "on")
    add("exit", "EXIT", cx+10, screen.cy+30, 300, 82)
    return list
  end
  local sel = self.player.selected
  local x = screen.left+24
  for i,name in ipairs(self.player.weapons) do
    local wait = self.player.cool[name] or 0
    local label = weapons[name].name..(wait > 0 and " "..math.ceil(wait) or "")
    local style = not sel:can_launch(name) and "off" or nil
    if name == self.player.weapon then
      style = style or "on"
    end
    add(i, label, x, screen.h/2-150+(i-1)*80, 160, 68, style)
  end
  x = screen.w-screen.right-24-80
  add("pause", "II", x, 24, 80, 68)
  add("zoom_in", "+", x, screen.h/2-110, 80, 80)
  add("zoom_out", "-", x, screen.h/2-20, 80, 80)
  local alive = 0
  for _,b in ipairs(self.player.bodies) do
    alive = alive+(b.points > 0 and 1 or 0)
  end
  if alive > 1 then
    add("next", "NEXT", x, screen.h/2+110, 80, 80)
  end
  return list
end

function Game:draw_buttons()
  for _,b in ipairs(self:buttons()) do
    touch.draw_button(b, b.label, b.style)
  end
end

-- returns true if there is a button at this point
function Game:press_button(x, y)
  for _,b in ipairs(self:buttons()) do
    if touch.inside(b, x, y) then
      if b.id == "zoom_in" or b.id == "zoom_out" then
        self.held = b.id
        self:zoom(self.target_scale*(b.id == "zoom_in" and 1.15 or 1/1.15))
      elseif b.id == "next" then
        self:keypressed('tab')
      elseif b.id == "pause" then
        self:keypressed('escape')
      elseif b.id == "continue" then
        self:continue()
      elseif b.id == "retry" then
        campaign.start(campaign.selected)
      elseif b.id == "exit" then
        self:exit()
      else
        self:keypressed(tostring(b.id))
      end
      return true
    end
  end
  return false
end

function Game:draw_satellites(x, y)
  local sel = self.player.selected
  if sel.swarm then
    love.graphics.setFont(smallFont)
    love.graphics.setColor(0.5, 1, 0.5, 1)
    love.graphics.print("Satellites "..#sel.swarm.sats.."/"..sel.swarm.max, x, y)
  end
end

function Game:draw_weapons()
  local g = love.graphics
  local x, y = 40, screen.h-50
  local sel = self.player.selected
  g.setFont(smallFont)
  for i,name in ipairs(self.player.weapons) do
    local w = weapons[name]
    local s = i.." "..w.name
    local wait = self.player.cool[name] or 0
    if wait > 0 then
      s = s.." "..math.ceil(wait)
    end
    local sw = smallFont:getWidth(s)+16
    if not sel:can_launch(name) then
      g.setColor(0.6, 0.25, 0.25, 1)
    elseif name == self.player.weapon then
      g.setColor(0.6, 1, 0.6, 1)
    else
      g.setColor(0.3, 0.55, 0.3, 1)
    end
    g.print(s, x+8, y+4)
    if name == self.player.weapon then
      g.rectangle('line', x, y, sw, smallFont:getHeight()+8)
    end
    x = x+sw+12
  end
  self:draw_satellites(x+12, y+4)
end

-- how old the picture of each planet is
function Game:draw_delays()
  local cam = self:camera()
  love.graphics.setFont(smallFont)
  signal.each(function(b, x, y, delay)
    if getmetatable(b) == Body and delay > 0.25 then
      local sx = screen.cx+(x-cam.x)*self.scale
      local sy = screen.cy+(y-cam.y)*self.scale+math.max(b.radius*self.scale, 12)+8
      if sx > 0 and sx < screen.w and sy > 90 and sy < screen.h-70 then
        local s = string.format("%.1f s", delay)
        love.graphics.setColor(b.color.red, b.color.green, b.color.blue, 0.75)
        love.graphics.print(s, sx-smallFont:getWidth(s)/2, sy)
      end
    end
  end)
end

function Game:draw_objective()
  local m = self.mission
  if m == nil then
    return
  end
  local s = campaign.goal_text(m)
  if m.goal == "survive" then
    local left = math.max(0, math.ceil(m.time-self.time))
    s = string.format("Survive %d:%02d", math.floor(left/60), left%60)
  elseif self.storm then
    s = string.format("Earth %d%%   Asteroids %d", self:vip().points, self.storm.plan.count-self.storm.sent+#self:asteroids())
    self:draw_storm()
  end
  love.graphics.setFont(smallFont)
  love.graphics.setColor(1, 0.85, 0.3, 1)
  -- in touch mode the pause button has the corner
  love.graphics.print(s, screen.w-(touch.enabled and screen.right+130 or 40)-smallFont:getWidth(s), touch.enabled and 34 or 24)
end

function Game:draw_result()
  local g = love.graphics
  local function center(font, s, y)
    g.setFont(font)
    g.print(s, screen.cx-font:getWidth(s)/2, y+screen.oy)
  end
  local fingers = touch.enabled
  g.setColor(0,0,0,0.75)
  g.rectangle('fill', 0, 0, screen.w, screen.h)
  if self.won then
    local r = self.rating
    g.setColor(0.3,1,0.3,1)
    center(bigFont, self.mission.name.." - VICTORY", 120)
    campaign.draw_medals(r.medals, screen.cx-52, 180+screen.oy, 20)
    g.setColor(0.8,0.9,0.8,1)
    center(smallFont, string.format("Combat   %3d", r.combat), 230)
    center(smallFont, string.format("Accuracy %3d", r.accuracy), 253)
    center(smallFont, string.format("Planets  %3d", r.health), 276)
    g.setColor(1,0.85,0.3,1)
    center(bigFont, "Rating "..r.total.." / 300", 310)
    g.setColor(0.8,0.9,0.8,1)
    if r.medals < 3 then
      center(smallFont, "Next medal at "..(r.medals == 1 and campaign.silver or campaign.gold), 345)
    end
    g.setColor(0.6,0.75,0.6,1)
    for i,line in ipairs(self.mission.after or {}) do
      center(smallFont, line, fingers and 378+(i-1)*26 or 415+(i-1)*21)
    end
    g.setColor(0.8,0.9,0.8,1)
    if not fingers then
      center(smallFont, "ENTER : continue    T : retry", 505)
    end
  else
    g.setColor(1,0.4,0.4,1)
    center(bigFont, self.mission.name.." - DEFEAT", 220)
    g.setColor(0.8,0.9,0.8,1)
    center(smallFont, campaign.goal_text(self.mission), 265)
    if not fingers then
      center(smallFont, "ENTER : retry    ESC : missions", 330)
    end
  end
end

function Game:draw_text()
  self:draw_hud()
  if touch.enabled then
    self:draw_buttons()
  end
end

function Game:draw_hud()
  local bfh = bigFont:getHeight()
  local sfh = smallFont:getHeight()
  local left, y2, y3 = 2, bfh+4+sfh, bfh+8+2*sfh
  if touch.enabled then
    left, y2 = screen.left+24, 2*bfh+8
    y3 = y2+sfh+6
  end
  love.graphics.setColor(0.5, 1, 0.5, 1)
  love.graphics.setFont(bigFont)
  love.graphics.print(self.player.name..' : '..string.format("%.2f",self.player:points())..'%',left,bfh)
  local string = 'Planet : '
  if self.player.selected ~= nil then
    string = string .. self.player.selected.name..' ('..string.format("%.2f",self.player.selected.points)..'%)'
  else
    string = string .. " - "
  end
  love.graphics.setFont(smallFont)
  love.graphics.print(string, left,y2)
  love.graphics.print('Score : '..(self.player.score-self.player.unseen),left, y3)
  if self.player.selected~=nil then
    self:draw_rockets(self.player.selected.rockets, left+smallFont:getWidth(string)+8,y2+sfh-2,4,sfh)
  end
  if signal.speed then
    self:draw_delays()
  end
  if touch.enabled then
    self:draw_satellites(left+8, screen.h-50)
  else
    self:draw_weapons()
  end
  self:draw_objective()
  if self.gameover and not self:show_result() then
    return
  elseif self.gameover and self.mission then
    self:draw_result()
  elseif self.gameover then
    love.graphics.setColor(0,0,0, 0.6)
    love.graphics.rectangle('fill', 0, 0, screen.w, screen.h)
    love.graphics.setColor(1,1,1)
    love.graphics.setFont(bigFont)
    local string="Game Over"
    local w = bigFont:getWidth(string)
    love.graphics.print(string,screen.cx-w/2,screen.cy-bfh/2)
    string = "The Winner is: "..self.winner.."!"
    w = smallFont:getWidth(string)
    love.graphics.setFont(smallFont)
    love.graphics.print(string,screen.cx-w/2,screen.cy+bfh/2+sfh/2)

  elseif self.in_pause then
    love.graphics.setColor(0,0,0,0.6)
    love.graphics.rectangle('fill', 0, 0, screen.w, screen.h)
    love.graphics.setColor(1,1,1)
    love.graphics.setFont(bigFont)
    local string="Pause"
    local w = bigFont:getWidth(string)
    love.graphics.print(string,screen.cx-w/2,screen.cy-bfh/2)
    if touch.enabled then
      return
    end
    string = "Press ESC to resume"
    w = smallFont:getWidth(string)
    love.graphics.setFont(smallFont)
    love.graphics.print(string,screen.cx-w/2,screen.cy+bfh/2+sfh)
    string = "Press Q to exit"
    w = smallFont:getWidth(string)
    love.graphics.print(string,screen.cx-w/2,screen.cy+bfh+sfh*2)
  end
end

function Game:update(dt)
  if not self.in_pause then
    fx.update(dt)
    grid.update(dt)
  end
  if not self.in_pause and not self.gameover then
    universe:update(dt)
    local r = self.ai:update(dt)
    if r~=nil then
        universe.bodies[#universe.bodies+1]=r
    end
    for _,b in ipairs(universe.bodies) do
      if b.swarm then
        b.swarm:update(dt)
      end
      if getmetatable(b) == Body then
        Defence.update(b, dt)
      end
    end
    for _,p in ipairs({self.player, self.ai}) do
      for name,t in pairs(p.cool) do
        p.cool[name] = math.max(0, t-dt)
      end
    end
    local m = self.mission
    if m and m.goal == "survive" and self.time > m.time-10 and math.floor(self.time) ~= math.floor(self.time+dt) then
      audio.ui("tick")
    end
    if self.storm then
      self:update_storm(dt)
    end
    signal.record()
    self.time = self.time+dt
    self:check_end()
  elseif self.gameover then
    self.over_time = self.over_time+dt
  end
  self:update_camera(dt)
  local cam = self:camera()
  signal.look(cam.x, cam.y, self.player)
  if not self.in_pause then
    signal.update()
  end
end

-- asteroids falling on the vip planet, one after the other
function Game:update_storm(dt)
  local s, m = self.storm, self.storm.plan
  s.t = s.t+dt
  local progress = s.sent/m.count
  -- the pace grows during the attack
  if s.sent < m.count and s.t >= m.every*(1.3-0.6*progress) then
    s.t = 0
    s.sent = s.sent+1
    local goal = self:vip()
    local a = math.random()*2*math.pi
    local dir = Vec2D.n(math.cos(a), math.sin(a))
    local pos = goal.position + dir*m.distance
    local off = a+(math.random()-0.5)*0.12
    local v = Vec2D.n(-math.cos(off), -math.sin(off))*(m.speed*(0.8+0.5*math.random()))
    local origin = {speed=Vec2D.null(), player=self.ai, rockets=0, max_rockets=0}
    universe.bodies[#universe.bodies+1] = Rocket.n(pos, v, origin, {red=1,green=0.6,blue=0.4,alpha=1}, weapons.storm)
  end
end

function Game:vip()
  for _,b in ipairs(self.player.bodies) do
    if b.vip then
      return b
    end
  end
end

function Game:asteroids()
  local list = {}
  for _,b in ipairs(universe.bodies) do
    if getmetatable(b) == Rocket and b.weapon == weapons.storm and not b.to_remove then
      list[#list+1] = b
    end
  end
  return list
end

-- arrows at the border of the screen for the asteroids out of view
function Game:draw_storm()
  local cam = self:camera()
  love.graphics.setLineWidth(2)
  for _,b in ipairs(self:asteroids()) do
    local p = signal.position(b)
    local x, y = (p.x-cam.x)*self.scale, (p.y-cam.y)*self.scale
    local mx, my = screen.cx-50, screen.cy-60
    local k = math.max(math.abs(x)/mx, math.abs(y)/my)
    if k > 1 then
      love.graphics.push()
      love.graphics.translate(screen.cx+x/k, screen.cy+y/k)
      love.graphics.rotate(math.atan2(y, x))
      love.graphics.setColor(1, 0.6, 0.4, 0.6+0.4*math.sin(fx.time*8))
      love.graphics.line(-6, -7, 6, 0, -6, 7)
      love.graphics.pop()
    end
  end
  love.graphics.setLineWidth(1)
end

function Game:finish(won)
  self.gameover = true
  self.won = won
  self.winner = won and self.player.name or self.ai.name
  audio.ui(won and "win" or "lose")
  self.player.launching.status = false
  if self.mission and won then
    self.rating = campaign.rate(self.mission, self.player)
    campaign.record(self.mission, self.rating)
  end
end

-- with delayed signals the victory is known when its light arrives
function Game:enemy_seen_dead()
  for _,b in ipairs(self.ai.bodies) do
    if not signal.confirmed(b) then
      return false
    end
  end
  return true
end

function Game:check_end()
  local m = self.mission
  if self.player:points()==0 then
    self:finish(false)
  elseif not self.storm and self.ai:points()==0 and self:enemy_seen_dead() then
    self:finish(true)
  elseif m then
    if m.goal == "survive" and self.time >= m.time then
      self:finish(true)
    elseif self:vip() and self:vip().points <= 0 then
      self:finish(false)
      return
    elseif self.storm and self.storm.sent >= self.storm.plan.count and #self:asteroids() == 0 then
      self:finish(true)
    end
    if m.no_reload and not self.gameover and self:out_of_rockets() then
      self:finish(false)
    end
  end
end

function Game:out_of_rockets()
  for _,b in ipairs(self.player.bodies) do
    for _,name in ipairs(self.player.weapons) do
      if b.points > 0 and b.rockets >= weapons[name].cost then
        return false
      end
    end
  end
  for _,b in ipairs(universe.bodies) do
    if getmetatable(b) == Rocket and b.owner == self.player then
      return false
    end
  end
  return true
end

-- the result screen waits a moment, to let the last explosion play
function Game:show_result()
  return self.gameover and self.over_time > 1.2
end

-- leaves the result screen: on to the next mission, or retry after a defeat
function Game:continue()
  audio.ui("select")
  if not self.mission then
    in_game = status.menu
  elseif self.won then
    campaign.leave(true)
  else
    campaign.start(campaign.selected)
  end
end

-- planets are clicked where they are seen
function Game:clicked(p, x, y)
  local d = signal.position(p)-p.position
  if touch.enabled and (p.position+d-Vec2D.n(x, y)):mod()*self.scale < 32 then
    return true
  end
  return p:clicked(x-d.x, y-d.y, self.scale)
end

function Game:mousepressed(x, y, button)
  if touch.enabled and self:press_button(x, y) then
    return
  end
  if self:show_result() and button == 1 and not touch.enabled then
    self:continue()
    return
  end
  if self.in_pause or self.gameover then
    return
  end
  if button == 1 then
    local cx = (x - screen.cx)/self.scale
    local cy = (y - screen.cy)/self.scale
    local cam = self:camera()
    cx = cx + cam.x
    cy = cy + cam.y
    for _,p in pairs(self.player.bodies) do
      if p~=nil and p ~= self.player.selected and p.points>0 and self:clicked(p, cx, cy) then
        if self.player.selected ~= nil then
          self.player.selected.selected = false
        end
        p.selected = true
        self.player.selected = p
        self:retarget()
        audio.ui("move")
        return
      end
    end
    if self.player.selected~=nil and self.player.selected:can_launch(self.player.weapon) then
      self.player.launching.status = true
      self.player.launching.mx = x
      self.player.launching.my = y
      self.player.launching.x, self.player.launching.y = self:aim(x, y)
    else
      audio.ui("deny")
    end
  elseif button == 2 and   self.player.launching.status then
    self.player.launching.status = false
  end
end

function Game:mousemoved(x, y)
  if self.in_pause or self.gameover then
    return
  end
  if self.player.launching.status then
    self.player.launching.mx = x
    self.player.launching.my = y
    self.player.launching.x, self.player.launching.y = self:aim(x, y)
  end
end

function Game:mousereleased(x, y, button)
  self.held = nil
  if self.in_pause or self.gameover then
    return
  end
  if button == 1 and self.player.launching.status and self.player.selected~=nil then
    self.player.launching.status = false
    local ax, ay = self:aim(x, y)
    local r = self.player.selected:launch(ax/self.scale,ay/self.scale,self.player.weapon)
    if r~=nil then
      universe.bodies[#universe.bodies+1]=r
    end
  end
end

function Game:keypressed(key)
  if key == 'i' then
    if self.target_scale < 4 then
      self.target_scale = self.target_scale/0.9
    end
  elseif key == 'o' then
    if self.target_scale > 1/32 then
      self.target_scale = self.target_scale*0.9
    end
  elseif key == 'tab' then
    self.player:selectNext()
    self:retarget()
    audio.ui("move")
  elseif self:show_result() and (key == 'return' or key == 'kpenter') then
    self:continue()
  elseif self:show_result() and key == 't' and self.mission then
    campaign.start(campaign.selected)
  elseif self.player.weapons[tonumber(key)] then
    self.player.weapon = self.player.weapons[tonumber(key)]
    audio.ui("move")
  elseif key == 'escape' then
    if self.gameover then
      self:exit()
      return
    end
    self.in_pause = not self.in_pause
    audio.ui(self.in_pause and "back" or "select")
    if self.in_pause then
      self.player.launching.status =false
    end
  elseif key == 'q' or key == 'Q' then
    if self.in_pause or self.gameover then
      self:exit()
    end
  end
end

function Game:exit()
  audio.ui("back")
  if self.mission then
    campaign.leave(self.won)
  else
    in_game = status.menu
  end
end
