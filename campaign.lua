-- Campaign: mission data, saved progress and the mission select screen.
--
-- Mission fields:
--   goal     "destroy" | "survive" (needs time) | "escort" (needs a vip body)
--   bodies   the first one sits at the origin, the others orbit it:
--            orbit = {distance, angle in degrees}
--            side = "player" | "ai" | "dead" (indestructible wreck) | "star"
--            optional: armor, swarm (satellite count), rebuild (seconds per
--            satellite), rockets, vip
--   ai       error (radians), interval {min, random extra}, weapons, or passive
--   music    "battle" (default) or "tense", see audio.lua
--   par      combat score worth full marks in the rating
campaign = {}
campaign.selected = 1
campaign.progress = {}
campaign.save_file = "progress.txt"

campaign.missions = {
  {
    name="First Light", goal="destroy", par=100,
    brief={"One enemy moon, silent.", "Drag from your planet to aim,", "release to fire. The dots show", "how gravity bends the shot."},
    weapons={"standard"},
    ai={passive=true},
    bodies={
      {side="player", name="Haven", mass=4000, radius=40},
      {side="ai", name="Relic", mass=2, radius=22, orbit={280,-30}},
    }
  },
  {
    name="Slingshot", goal="destroy", par=100,
    brief={"The enemy hides behind a dead", "world and follows your orbit.", "No straight shot will ever", "reach it: curve around."},
    weapons={"standard"},
    ai={passive=true},
    bodies={
      {side="dead", mass=4000, radius=55},
      {side="player", name="Haven", mass=2, radius=20, orbit={260,180}},
      {side="ai", name="Shade", mass=2, radius=22, orbit={260,0}},
    }
  },
  {
    name="Return Fire", goal="destroy", par=200,
    brief={"These ones shoot back.", "A swarm of satellites guards", "your planet: each one can stop", "a rocket, then is rebuilt."},
    weapons={"standard"},
    ai={error=0.2, interval={5,2}, weapons={"standard"}},
    bodies={
      {side="player", name="Haven", mass=4000, radius=40, swarm=5},
      {side="player", name="Lark", mass=2, radius=15, orbit={190,90}},
      {side="ai", name="Fang", mass=2, radius=18, orbit={350,-60}},
      {side="ai", name="Claw", mass=2, radius=20, orbit={500,140}},
    }
  },
  {
    name="Last Moon", music="tense", goal="survive", time=120, par=100,
    brief={"Hold out for two minutes.", "New weapon: CLUSTER (key 2).", "It splits in flight and", "overwhelms satellites."},
    weapons={"standard","cluster"},
    ai={error=0.17, interval={3,1.5}, weapons={"standard"}},
    bodies={
      {side="dead", mass=4000, radius=45},
      {side="player", name="Lark", mass=2, radius=20, orbit={220,180}, swarm=6, rebuild=12},
      {side="ai", name="Fang", mass=2, radius=16, orbit={350,-40}, swarm=2},
      {side="ai", name="Claw", mass=2, radius=16, orbit={470,60}, swarm=2},
      {side="ai", name="Maw", mass=2, radius=18, orbit={600,200}, swarm=2},
    }
  },
  {
    name="Scarcity", goal="destroy", no_reload=true, par=200,
    brief={"The factories are gone: what", "you carry is all you have.", "A direct hit salvages one", "rocket, so make them count."},
    weapons={"standard","cluster"},
    ai={error=0.22, interval={5.5,2}, weapons={"standard"}},
    bodies={
      {side="player", name="Haven", mass=4000, radius=40, rockets=16, swarm=4},
      {side="player", name="Lark", mass=2, radius=16, orbit={200,0}, rockets=12, swarm=2},
      {side="ai", name="Fang", mass=2, radius=20, orbit={340,120}},
      {side="ai", name="Claw", mass=2, radius=20, orbit={480,-100}, swarm=2},
    }
  },
  {
    name="Sunside", goal="destroy", sun=true, par=300, scale=0.25,
    brief={"The sun swallows careless", "shots, and bends good ones.", "New weapon: HEAVY (key 3).", "Slow, but hits very hard."},
    weapons={"standard","cluster","heavy"},
    ai={error=0.14, interval={4.5,2}, weapons={"standard","cluster"}},
    bodies={
      {side="star", mass=200000, radius=75},
      {side="player", name="Haven", mass=20, radius=32, orbit={620,180}, swarm=4},
      {side="player", name="Lark", mass=2, radius=28, orbit={900,60}, swarm=3},
      {side="ai", name="Fang", mass=20, radius=30, orbit={760,-20}, swarm=1},
      {side="ai", name="Claw", mass=20, radius=30, orbit={1080,200}, swarm=1},
      {side="ai", name="Maw", mass=20, radius=32, orbit={1300,-70}, swarm=2},
    }
  },
  {
    name="Escort", goal="escort", par=300,
    brief={"The moon Ark carries the last", "colonists and has a thin hull.", "The enemy knows it.", "If Ark falls, we lose."},
    weapons={"standard","cluster","heavy"},
    ai={error=0.18, interval={4.5,2}, weapons={"standard"}},
    bodies={
      {side="player", name="Haven", mass=4000, radius=42, swarm=3},
      {side="player", name="Ark", mass=2, radius=16, orbit={190,180}, swarm=6, armor=0.7, vip=true},
      {side="ai", name="Fang", mass=2, radius=18, orbit={330,0}},
      {side="ai", name="Claw", mass=2, radius=18, orbit={450,120}, swarm=1},
      {side="ai", name="Maw", mass=2, radius=20, orbit={580,-120}, swarm=2},
    }
  },
  {
    name="Homeworld", music="tense", goal="destroy", par=400,
    brief={"Their capital: thick armor, a", "full swarm, and armed moons.", "Everything you have learned", "ends here."},
    weapons={"standard","cluster","heavy"},
    ai={error=0.14, interval={3.5,2}, weapons={"standard","cluster","heavy"}},
    bodies={
      {side="ai", name="Homeworld", mass=5000, radius=58, swarm=6, armor=2},
      {side="ai", name="Fang", mass=2, radius=16, orbit={190,40}},
      {side="ai", name="Claw", mass=2, radius=16, orbit={300,220}, swarm=2},
      {side="player", name="Haven", mass=2, radius=24, orbit={430,180}, swarm=5},
      {side="player", name="Lark", mass=2, radius=20, orbit={550,60}, swarm=4},
      {side="player", name="Ark", mass=2, radius=20, orbit={680,-60}, swarm=4},
    }
  },
}

function campaign.goal_text(m)
  if m.goal == "survive" then
    return "Survive for "..m.time.." seconds"
  elseif m.goal == "escort" then
    for _,b in ipairs(m.bodies) do
      if b.vip then
        return "Protect "..b.name..", destroy all enemies"
      end
    end
  end
  return "Destroy all enemies"
end

-- each part is worth up to 100
function campaign.rate(m, player)
  local r = {}
  r.combat = math.floor(100*math.max(0, math.min(1, player.score/m.par)))
  r.accuracy = player.shots > 0 and math.floor(100*player.hits/player.shots) or 0
  r.health = math.floor(player:points())
  r.total = r.combat + r.accuracy + r.health
  r.medals = 1
  if r.total >= campaign.gold then
    r.medals = 3
  elseif r.total >= campaign.silver then
    r.medals = 2
  end
  return r
end
campaign.silver = 170
campaign.gold = 230

-- progress ------------------------------------------------------------------

function campaign.load()
  love.filesystem.setIdentity("planetary-ballistics")
  campaign.progress = {}
  local data = love.filesystem.read(campaign.save_file)
  for i,medals,best in (data or ""):gmatch("(%d+) (%d+) (%d+)") do
    i, medals, best = tonumber(i), tonumber(medals), tonumber(best)
    if campaign.missions[i] and medals >= 1 and medals <= 3 then
      campaign.progress[i] = {medals=medals, best=best}
    end
  end
  -- start on the first mission still to be won
  for i=1,#campaign.missions do
    if campaign.unlocked(i) then
      campaign.selected = i
    end
  end
end

function campaign.save()
  local lines = {}
  for i=1,#campaign.missions do
    local p = campaign.progress[i]
    if p then
      lines[#lines+1] = i.." "..p.medals.." "..p.best
    end
  end
  local ok, err = love.filesystem.write(campaign.save_file, table.concat(lines, "\n").."\n")
  if not ok then
    print("could not save progress: "..tostring(err))
  end
end

function campaign.unlocked(i)
  return i == 1 or campaign.progress[i-1] ~= nil
end

function campaign.record(i, rating)
  local p = campaign.progress[i] or {medals=0, best=0}
  p.medals = math.max(p.medals, rating.medals)
  p.best = math.max(p.best, rating.total)
  campaign.progress[i] = p
  campaign.save()
end

function campaign.start(i)
  if not campaign.unlocked(i) then
    return
  end
  campaign.selected = i
  audio.ui("select")
  game = Game.new("Player", 0, 0, true, false, campaign.missions[i])
  in_game = status.game
  fx.start_transition()
end

-- back to the list, on the next mission after a win
function campaign.leave(won)
  if won and campaign.missions[campaign.selected+1] then
    campaign.selected = campaign.selected+1
  end
  in_game = status.campaign
end

-- mission select screen -----------------------------------------------------

local row = {x=50, y=110, w=300, h=40, step=50}
local button = {x=400, y=462, w=340, h=48}

function campaign.draw_medals(n, x, y, size)
  for i=1,3 do
    local cx = x+(i-1)*size*2.6
    local p = {cx, y-size, cx+size, y, cx, y+size, cx-size, y}
    if i <= n then
      love.graphics.setColor(1, 0.85, 0.3, 1)
      love.graphics.polygon('fill', p)
    else
      love.graphics.setColor(0.35, 0.45, 0.35, 1)
    end
    love.graphics.polygon('line', p)
  end
end

function campaign:draw()
  if self.bg == nil then
    self.bg = love.graphics.newImage("bg_tail.png")
    self.bg:setWrap("repeat", "repeat")
    self.quad = love.graphics.newQuad(-8*screen.w, -8*screen.h, 16*screen.w,16*screen.h, self.bg:getWidth(), self.bg:getHeight())
  end
  love.graphics.setColor(0.3, 0.6, 0.3, 1)
  love.graphics.draw(self.bg,self.quad,-screen.w*8,-screen.h*8)
  stars.draw()
end

function campaign:draw_text()
  local g = love.graphics
  local fh = bigFont:getHeight()
  g.setFont(bigFont)
  g.setColor(0, 1, 0, 1)
  g.print("CAMPAIGN", row.x, 60)
  g.setFont(smallFont)
  g.setColor(0.5, 0.7, 0.5, 1)
  g.print("ESC : back", 640, 60)
  g.setFont(bigFont)
  for i,m in ipairs(self.missions) do
    local y = row.y+(i-1)*row.step
    local open = self.unlocked(i)
    if i == self.selected then
      g.setColor(0, 0.8, 0, 0.18)
      g.rectangle('fill', row.x, y, row.w, row.h)
      g.setColor(0.2, 1, 0.2, 1)
    elseif open then
      g.setColor(0.8, 0.9, 0.8, 1)
    else
      g.setColor(0.3, 0.35, 0.3, 1)
    end
    g.rectangle('line', row.x, y, row.w, row.h)
    g.print(i..". "..(open and m.name or "- locked -"), row.x+12, y+(row.h-fh)/2)
    if open then
      self.draw_medals(self.progress[i] and self.progress[i].medals or 0, row.x+row.w-60, y+row.h/2, 8)
    end
  end

  local m = self.missions[self.selected]
  local x, y = button.x, row.y
  g.setColor(0.2, 1, 0.2, 1)
  g.print(m.name, x, y)
  g.setFont(smallFont)
  g.setColor(1, 0.85, 0.3, 1)
  g.printf(self.goal_text(m), x, y+36, button.w)
  g.setColor(0.8, 0.9, 0.8, 1)
  for i,line in ipairs(m.brief) do
    g.print(line, x, y+76+(i-1)*24)
  end
  g.setColor(0.5, 0.8, 0.5, 1)
  g.print("Weapons:", x, y+196)
  for i,w in ipairs(m.weapons) do
    g.print(weapons[w].name.."  "..weapons[w].info, x+12, y+196+i*22)
  end
  local p = self.progress[self.selected]
  g.print(p and ("Best rating: "..p.best.." / 300") or "Not completed yet", x, y+300)
  g.print("Silver "..self.silver.."   Gold "..self.gold, x, y+322)

  local pulse = 0.5+0.5*math.sin(crt.time*5)
  g.setFont(bigFont)
  g.setColor(0, 0.8, 0, 0.12+0.12*pulse)
  g.rectangle('fill', button.x, button.y, button.w, button.h)
  g.setColor(0.2, 1, 0.2, 1)
  g.rectangle('line', button.x, button.y, button.w, button.h)
  local s = "LAUNCH (ENTER)"
  g.print(s, button.x+(button.w-bigFont:getWidth(s))/2, button.y+(button.h-fh)/2)
end

function campaign:keypressed(key)
  if key == 'escape' then
    audio.ui("back")
    in_game = status.menu
  elseif key == 'up' and self.selected > 1 then
    self.selected = self.selected-1
    audio.ui("move")
  elseif key == 'down' and self.missions[self.selected+1] and self.unlocked(self.selected+1) then
    self.selected = self.selected+1
    audio.ui("move")
  elseif key == 'return' or key == 'kpenter' then
    self.start(self.selected)
  end
end

local function inside(r, x, y)
  return x >= r.x and x <= r.x+r.w and y >= r.y and y <= r.y+r.h
end

function campaign:mousepressed(x, y, b)
  if b ~= 1 then
    return
  end
  if inside(button, x, y) then
    self.start(self.selected)
    return
  end
  for i=1,#self.missions do
    if inside({x=row.x, y=row.y+(i-1)*row.step, w=row.w, h=row.h}, x, y) and self.unlocked(i) then
      self.selected = i
      audio.ui("move")
    end
  end
end
