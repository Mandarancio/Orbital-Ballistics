-- Technology tree of the campaign: three branches of four technologies, paid
-- with tribute (one per medal). A technology needs the previous one of its
-- branch, or the one given by needs (an id, of any branch). Everything can be
-- sold back at full price between missions.
-- Technologies with a weapon add it to the arsenal; the others have an apply
-- function, called on each planet of the player when a mission starts.
tech = {}
tech.owned = {}
tech.loadout = {"standard"}   -- up to 4 weapons; the rocket always comes along
tech.slots = 4
-- a campaign yields up to 45 tribute, about half of what the whole tree costs
tech.costs = {3, 5, 7, 10}
tech.col, tech.row = 1, 1
tech.rows = 5

tech.branches = {
  {name="ORDNANCE", {id="kinetic", name="Kinetic slug", weapon="kinetic", text="Tungsten at absurd speed. Hardly bends, and satellites rarely catch it."},
    {id="guided", name="Guided missile", weapon="guided", text="Steers to the nearest target ahead. It may still crash into what is in between."},
    {id="emp", name="EMP warhead", weapon="emp", text="Burns every enemy satellite nearby and blinds lasers for 12 seconds."},
    {id="nuke", name="Nuclear warhead", cost=13, weapon="nuke", text="Devastates everything in a wide radius. Everything includes you."},
    {id="firecontrol", name="Fire control", cost=9, needs="radar", text="Radar narrows old pictures down to an exact ring, which lights up when the shot will hit.",
      apply=function(b) b.player.precise = true end}},
  {name="DEFENCE", {id="radar", name="Radar", text="While aiming, radar marks where the target will be when your shot gets there. The older the picture, the wider the area. Warns of incoming shots.",
      apply=function(b) b.player.radar = true end},
    {id="network", name="Satellite network", text="Three more satellites around every planet, rebuilt twice as fast.",
      apply=function(b) local s = b.swarm; Swarm.n(b, (s and s.max or 0)+3, (s and s.rebuild or 22)/2) end},
    {id="laser", name="Laser interceptor", text="Every planet shoots down a rocket that comes close, then recharges for 6 seconds.",
      apply=function(b) Defence.add_laser(b, 6) end},
    {id="repair", name="Repair crews", text="Planets slowly heal during the battle.",
      apply=function(b) b.repair = 0.5 end},
    {id="relay", name="Signal relays", cost=5, needs="radar", text="Your outposts share what they see: each thing appears as recent as the closest one sees it, and radar areas shrink.",
      apply=function(b) b.player.relay = true end}},
  {name="EXOTIC", {id="drones", name="Attack drones", weapon="drones", text="Four hunters that clear the satellites, then dive on the planet."},
    {id="asteroid", name="Asteroid tug", weapon="asteroid", text="Hurls a rock that five satellites could not stop. Costs no rockets, but needs 20 seconds."},
    {id="decoys", name="Decoys", text="Two false planets around each of yours. Nearly half of the enemy shots go for them.",
      apply=function(b) Defence.add_decoys(b, 2) end},
    {id="well", name="Gravity well", weapon="well", text="Opens a pit in space for 12 seconds. Every rocket nearby falls towards it, yours too."}}
}

function tech.cost(col, tier)
  return tech.branches[col][tier].cost or tech.costs[tier]
end

-- the technology it depends on, nil for none
local function needs(branch, tier)
  local id = branch[tier].needs
  if id == nil then
    return branch[tier-1]
  end
  for _,other in ipairs(tech.branches) do
    for _,t in ipairs(other) do
      if t.id == id then
        return t
      end
    end
  end
end

function tech.spent()
  local sum = 0
  for col,branch in ipairs(tech.branches) do
    for tier,t in ipairs(branch) do
      if tech.owned[t.id] then
        sum = sum+tech.cost(col, tier)
      end
    end
  end
  return sum
end

function tech.tribute()
  return campaign.medals()-tech.spent()
end

-- "owned", "open" (can be bought), "poor" (needs more tribute) or "locked"
function tech.state(col, tier)
  local branch = tech.branches[col]
  local before = needs(branch, tier)
  if tech.owned[branch[tier].id] then
    return "owned"
  elseif before and not tech.owned[before.id] then
    return "locked"
  end
  return tech.tribute() >= tech.cost(col, tier) and "open" or "poor"
end

-- weapons that can be taken along
function tech.arsenal()
  local list = campaign.issued()
  for _,branch in ipairs(tech.branches) do
    for _,t in ipairs(branch) do
      if t.weapon and tech.owned[t.id] then
        list[#list+1] = t.weapon
      end
    end
  end
  return list
end

local function index(list, value)
  for i,v in ipairs(list) do
    if v == value then
      return i
    end
  end
end

-- drops from the loadout what is no longer in the arsenal
function tech.check_loadout()
  local arsenal, list = tech.arsenal(), {"standard"}
  for _,w in ipairs(tech.loadout) do
    if w ~= "standard" and index(arsenal, w) and not index(list, w) and #list < tech.slots then
      list[#list+1] = w
    end
  end
  tech.loadout = list
end

function tech.equip(weapon)
  if weapon ~= "standard" and not index(tech.loadout, weapon) and #tech.loadout < tech.slots then
    tech.loadout[#tech.loadout+1] = weapon
    return true
  end
end

function tech.toggle_weapon(weapon)
  local i = index(tech.loadout, weapon)
  if i and weapon ~= "standard" then
    table.remove(tech.loadout, i)
    audio.ui("back")
  elseif tech.equip(weapon) then
    audio.ui("select")
  else
    audio.ui("deny")
  end
  campaign.save()
end

-- takes away a technology and those that depend on it
function tech.remove(id)
  tech.owned[id] = nil
  -- in order: only the last tiers depend on another branch
  for _,other in ipairs(tech.branches) do
    for i,t in ipairs(other) do
      local before = needs(other, i)
      if before and not tech.owned[before.id] then
        tech.owned[t.id] = nil
      end
    end
  end
end

-- saves made with lower prices: gives back the most expensive technologies
-- until the rest is paid for
function tech.settle()
  while tech.tribute() < 0 do
    local id, cost = nil, 0
    for col,branch in ipairs(tech.branches) do
      for tier,t in ipairs(branch) do
        if tech.owned[t.id] and tech.cost(col, tier) > cost then
          id, cost = t.id, tech.cost(col, tier)
        end
      end
    end
    tech.remove(id)
  end
end

-- buys a technology, or sells it together with those that depend on it
function tech.toggle(col, tier)
  local branch, state = tech.branches[col], tech.state(col, tier)
  if state == "owned" then
    tech.remove(branch[tier].id)
    tech.check_loadout()
    audio.ui("back")
  elseif state == "open" then
    tech.owned[branch[tier].id] = true
    if branch[tier].weapon then
      tech.equip(branch[tier].weapon)
    end
    audio.ui("build")
  else
    audio.ui("deny")
    return
  end
  campaign.save()
end

-- at the start of a mission
function tech.apply(player)
  tech.check_loadout()
  player.weapons = tech.loadout
  for _,b in ipairs(player.bodies) do
    for _,branch in ipairs(tech.branches) do
      for _,t in ipairs(branch) do
        if t.apply and tech.owned[t.id] then
          t.apply(b)
        end
      end
    end
  end
end

-- screen, shown by campaign.lua ----------------------------------------------

local box = {x=50, y=110, w=226, h=40, dx=237, dy=47}
local slot = {x=50, y=458, w=132, h=26, dx=142, dy=32}
local texts = {title=52, tribute=330, branch=86, x=54, y=360, w=690, cost=20, name=3, slot=-23}
local action = {x=740, y=392, w=290, h=60}

function tech.touch_layout()
  box = {x=40, y=112, w=218, h=60, dx=228, dy=70}
  slot = {x=40, y=488, w=190, h=46, dx=200, dy=54}
  texts = {title=42, tribute=400, branch=84, x=740, y=112, w=290, cost=32, name=6, slot=-26}
end

-- touch: what the button does to the selected thing, nil if nothing
local function action_name()
  if tech.row <= tech.rows then
    local state = tech.state(tech.col, tech.row)
    return state == "owned" and "SELL" or state == "open" and "DEVELOP" or nil
  end
  local w = tech.arsenal()[(tech.row-tech.rows-1)*5+tech.col]
  if w == nil or w == "standard" then
    return nil
  elseif index(tech.loadout, w) then
    return "UNLOAD"
  end
  return #tech.loadout < tech.slots and "LOAD" or nil
end

local function weapon_row(row, col)
  return (row-tech.rows-1)*5+col
end

function tech.draw_text()
  local g = love.graphics
  g.setFont(bigFont)
  g.setColor(0, 1, 0, 1)
  g.print("TECHNOLOGY", box.x, texts.title)
  g.setColor(1, 0.85, 0.3, 1)
  g.print("Tribute "..tech.tribute(), texts.tribute, texts.title)
  g.setFont(smallFont)
  g.setColor(0.5, 0.7, 0.5, 1)
  if touch.enabled then
    touch.draw_button({x=860, y=24, w=170, h=60}, "BACK")
    local name = action_name()
    if name then
      touch.draw_button(action, name, "on")
    end
  else
    g.print("ESC : back", 640, 54)
  end
  local function key(name)
    return touch.enabled and "" or "ENTER : "..name
  end
  g.setFont(smallFont)
  local text = ""
  for col,branch in ipairs(tech.branches) do
    local x = box.x+(col-1)*box.dx
    g.setColor(0.5, 0.8, 0.5, 1)
    g.print(branch.name, x+4, texts.branch)
    for tier,t in ipairs(branch) do
      local y = box.y+(tier-1)*box.dy
      local state = tech.state(col, tier)
      local selected = tech.col == col and tech.row == tier
      local r, gr, b = 0.35, 0.4, 0.35
      if state == "owned" then
        r, gr, b = 0.3, 1, 0.3
        g.setColor(0, 0.7, 0, 0.22)
        g.rectangle('fill', x, y, box.w, box.h)
      elseif state == "open" then
        r, gr, b = 1, 0.85, 0.3
      elseif state == "poor" then
        r, gr, b = 0.65, 0.6, 0.4
      end
      g.setColor(r, gr, b, 1)
      g.rectangle('line', x, y, box.w, box.h)
      if tier > 1 and needs(branch, tier) == branch[tier-1] then
        g.line(x+box.w/2, y, x+box.w/2, y-(box.dy-box.h))
      end
      if selected then
        g.setColor(1, 1, 1, 0.5+0.5*math.sin(crt.time*6))
        g.rectangle('line', x-3, y-3, box.w+6, box.h+6)
        text = t.text.."  "..(state == "owned" and key("sell") or state == "locked" and "Needs "..needs(branch, tier).name or state == "open" and key("develop") or "Not enough tribute")
        g.setColor(r, gr, b, 1)
      end
      g.print(t.name, x+10, y+texts.name)
      g.print(state == "owned" and "active" or "cost "..tech.cost(col, tier), x+10, y+texts.cost)
    end
  end
  g.setColor(0.5, 0.8, 0.5, 1)
  g.print("WEAPONS ON BOARD  "..#tech.loadout.."/"..tech.slots, slot.x+4, slot.y+texts.slot)
  for i,w in ipairs(tech.arsenal()) do
    local col, line = (i-1)%5, math.floor((i-1)/5)
    local x, y = slot.x+col*slot.dx, slot.y+line*slot.dy
    local at = index(tech.loadout, w)
    if at then
      g.setColor(0, 0.7, 0, 0.22)
      g.rectangle('fill', x, y, slot.w, slot.h)
      g.setColor(0.3, 1, 0.3, 1)
    else
      g.setColor(0.45, 0.5, 0.45, 1)
    end
    g.rectangle('line', x, y, slot.w, slot.h)
    g.print((at and at.." " or "- ")..weapons[w].name, x+8, y+(touch.enabled and (slot.h-smallFont:getHeight())/2 or 4))
    if tech.row > tech.rows and weapon_row(tech.row, tech.col) == i then
      g.setColor(1, 1, 1, 0.5+0.5*math.sin(crt.time*6))
      g.rectangle('line', x-3, y-3, slot.w+6, slot.h+6)
      text = weapons[w].name..": "..weapons[w].info..".  "..(w == "standard" and "Always on board" or at and key("unload") or key("load"))
    end
  end
  g.setColor(0.85, 0.95, 0.85, 1)
  g.printf(text, texts.x, texts.y, texts.w)
end

local function move(dcol, drow)
  local count = #tech.arsenal()
  local col, row = tech.col+dcol, tech.row+drow
  local last = tech.rows+math.ceil(count/5)
  row = math.max(1, math.min(last, row))
  local width = row <= tech.rows and #tech.branches or math.min(5, count-(row-tech.rows-1)*5)
  col = math.max(1, math.min(width, col))
  -- not every branch has the last tier
  if row <= tech.rows and tech.branches[col][row] == nil then
    if drow == 0 then
      return
    end
    row = row+drow
    col = math.max(1, math.min(col, count))
  end
  tech.col, tech.row = col, row
  audio.ui("move")
end

function tech.activate()
  if tech.row <= tech.rows then
    tech.toggle(tech.col, tech.row)
  else
    local w = tech.arsenal()[weapon_row(tech.row, tech.col)]
    if w then
      tech.toggle_weapon(w)
    end
  end
end

function tech.keypressed(key)
  if key == 'left' then
    move(-1, 0)
  elseif key == 'right' then
    move(1, 0)
  elseif key == 'up' then
    move(0, -1)
  elseif key == 'down' then
    move(0, 1)
  elseif key == 'return' or key == 'kpenter' then
    tech.activate()
  end
end

-- the first click selects, the second one activates (in touch mode a button does)
function tech.mousepressed(x, y)
  if touch.enabled and action_name() and touch.inside(action, x, y) then
    tech.activate()
    return
  end
  local function hit(col, row)
    if tech.col == col and tech.row == row and not touch.enabled then
      tech.activate()
    else
      tech.col, tech.row = col, row
      audio.ui("move")
    end
  end
  for col=1,#tech.branches do
    for tier=1,#tech.branches[col] do
      local bx, by = box.x+(col-1)*box.dx, box.y+(tier-1)*box.dy
      if x >= bx and x <= bx+box.w and y >= by and y <= by+box.h then
        hit(col, tier)
        return
      end
    end
  end
  for i=1,#tech.arsenal() do
    local col, line = (i-1)%5, math.floor((i-1)/5)
    local bx, by = slot.x+col*slot.dx, slot.y+line*slot.dy
    if x >= bx and x <= bx+slot.w and y >= by and y <= by+slot.h then
      hit(col+1, tech.rows+1+line)
      return
    end
  end
end
