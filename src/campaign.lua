-- Campaign: story, mission data, saved progress and the mission select screen.
-- The player commands the outposts of the Earth Empire. After The Long Fall the
-- story splits ("obey" or "refuse"), each path has its own last two missions.
--
-- Mission fields:
--   goal     "destroy" | "survive" (needs time) | "escort" (needs a vip body) |
--            "storm" (needs storm and a vip: asteroids fall on it)
--   bodies   the first one sits at the origin, the others orbit it:
--            orbit = {distance, angle in degrees}
--            side = "player" | "ai" | "dead" (indestructible wreck) | "star"
--            optional: armor, swarm (satellite count), rebuild (seconds per
--            satellite), rockets, vip, unarmed, laser (seconds between shots),
--            repair (points per second), decoys (count)
--   binary   distance between the first two bodies, which circle each other;
--            the others orbit both
--   ai       error (radians), interval {min, random extra}, weapons, or passive
--   issue    weapon handed out from this mission on
--   storm    count, every (seconds), distance, speed of the asteroids
--   music    "battle" (default) or "tense", see audio.lua
--   signal   speed of light: from there on the player sees old news, see
--            signal.lua (about 320, 700 around the sun)
--   par      combat score worth full marks in the rating
--   after    lines shown on the result page
campaign = {}
campaign.selected = 1
campaign.progress = {}     -- by mission id
campaign.seen = {}         -- story pages already shown
campaign.path = nil
campaign.view = "list"     -- or "story", "choice", "tech"

campaign.acts = {"I - ORDER", "II - THE WATER TAX", "III - REBELLION"}

campaign.stories = {
  prologue = {title="THE EARTH EMPIRE, YEAR 2391", lines={
    "Every world in the solar system flies our flag.",
    "",
    "The colonies dig, melt, refine and ship. Earth receives. Nine tenths",
    "of all they produce comes home, as is right: we sent their",
    "grandparents there, and they never paid for the ticket.",
    "",
    "An Earthborn citizen pays no tax and waits in no queue. A colonist",
    "pays for air by the hour.",
    "",
    "You command the outposts of the Colonial Office. Your duty is simple:",
    "the quotas are met, or an example is made."}},
  act2 = {title="ACT II - THE WATER TAX", lines={
    "By decree of the Senate, water is now a luxury good.",
    "",
    "Every litre melted, drunk or recycled outside of Earth is taxed at",
    "three hundred percent. The fountains of Geneva will be restored.",
    "",
    "Ceres asked how it should pay for the water it digs out of its own",
    "ground. The question has been recorded as sedition.",
    "",
    "Intelligence reports that colonies which never spoke to each other",
    "have started to talk. Convoys are going missing."}},
  act3 = {title="ACT III - REBELLION", lines={
    "They call it the Pact of the Thirsty.",
    "",
    "Mars, Ceres, Europa and Titan have torn down our flag. Where they",
    "found the engineers to copy our satellites and lasers is under",
    "investigation. We trained them, so the list is long.",
    "",
    "The Senate has doubled the water tax to pay for the war.",
    "",
    "Hold the outposts, Commander. Earth is watching, from a distance."}},
  obey = {title="THE LONG SILENCE", lines={
    "The last transmitter of the Pact went quiet at 04:12, Geneva time.",
    "",
    "There was a parade. The fountains ran for three days.",
    "",
    "The quotas have not been met since: there is nobody left to meet",
    "them. The Senate is discussing a tax on air, for Earth this time.",
    "",
    "You were given a medal, a villa, and a view of the sky.",
    "You keep the curtains closed.",
    "",
    "THE END"}},
  refuse = {title="THE FIRST RAIN", lines={
    "Earth surrendered at 04:12, Ceres time. There was no parade.",
    "",
    "The first act of the new assembly was one line long:",
    "water belongs to whoever is thirsty.",
    "",
    "Some want you tried for Callisto, for Himalia, for all the examples",
    "you made before you stopped. You told them they are right.",
    "",
    "Until the trial, you fly a water tanker on the Ceres route.",
    "It is never late.",
    "",
    "THE END"}}
}

campaign.choice = {title="DIRECTIVE 13", lines={
    "New Hope is a refugee station. Forty thousand people, no weapons.",
    "The Pact's leaders have family there.",
    "",
    "The Senate orders you to destroy it, as an example.",
    "",
    "It is the same order you have carried out since the first day.",
    "Your crews are waiting. Nobody is looking at you."}}

local rebels = {"standard","cluster"}

campaign.missions = {
  {
    id="quota", act=1, name="Quota", goal="destroy", par=100,
    brief={"Valhalla, a mining moon, is two", "days late with its ore. It has no", "weapons. It has excuses.", "Make an example, Commander.", "", "Drag from your outpost to aim, and", "release to fire."},
    after={"Valhalla no longer owes us anything.", "The other moons paid within the hour."},
    ai={passive=true},
    bodies={
      {side="player", name="Callisto Base", mass=4000, radius=40},
      {side="ai", name="Valhalla", mass=2, radius=22, orbit={280,-30}},
    }
  },
  {
    id="farside", act=1, name="Far Side", goal="destroy", par=100,
    brief={"The colony of Himalia hides behind", "a dead world to avoid inspection.", "It follows our orbit so that no", "straight shot can reach it.", "", "Gravity serves the Empire too:", "curve around."},
    after={"In their last message they asked for", "one more week. It arrived after us."},
    ai={passive=true},
    bodies={
      {side="dead", mass=4000, radius=55},
      {side="player", name="Outpost Nine", mass=2, radius=20, orbit={260,180}},
      {side="ai", name="Himalia", mass=2, radius=22, orbit={260,0}},
    }
  },
  {
    id="example", act=1, name="The Example", goal="destroy", par=200,
    brief={"Two colonies refuse the inspectors.", "They have turned mining charges", "into rockets. Poor ones.", "", "Your satellites stop incoming", "fire, and are rebuilt when lost.", "Medals bring tribute: spend it on", "technology (T)."},
    after={"Official history calls it an accident.", "Production is up by four percent."},
    ai={error=0.24, interval={5,2}, weapons={"standard"}},
    bodies={
      {side="player", name="Ganymede", mass=4000, radius=40, swarm=5},
      {side="player", name="Outpost Two", mass=2, radius=15, orbit={190,90}},
      {side="ai", name="Thebe", mass=2, radius=18, orbit={350,-60}},
      {side="ai", name="Amalthea", mass=2, radius=20, orbit={500,140}},
    }
  },
  {
    id="order", act=1, name="Order Restored", goal="destroy", par=300, issue="cluster",
    brief={"The moons of Saturn stopped their", "shipments, all on the same day.", "Coincidence, says the governor.", "He has been replaced.", "", "New issue: CLUSTER rockets. They", "split in flight and overwhelm", "satellites."},
    after={"Order is restored around Saturn.", "The rings are a little thicker now."},
    ai={error=0.2, interval={4.5,2}, weapons={"standard"}},
    bodies={
      {side="player", name="Titan Station", mass=4000, radius=42, swarm=4},
      {side="player", name="Outpost Six", mass=2, radius=16, orbit={190,200}, swarm=2},
      {side="ai", name="Rhea", mass=2, radius=18, orbit={320,20}},
      {side="ai", name="Dione", mass=2, radius=18, orbit={440,150}, swarm=2},
      {side="ai", name="Tethys", mass=2, radius=18, orbit={570,-90}, swarm=2},
    }
  },
  {
    id="tax", act=2, name="The Water Tax", goal="escort", par=300,
    brief={"The first tax shipment leaves", "Ceres: eleven million litres.", "The locals have gathered to say", "goodbye to it. Armed.", "", "Bring the tanker Bounty through.", "The hull is thin and the cargo", "is worth more than the crew."},
    after={"The water reached Geneva.", "On Ceres they drink what they sweat."},
    ai={error=0.2, interval={4.5,2}, weapons={"standard"}},
    bodies={
      {side="player", name="Ceres Port", mass=4000, radius=42, swarm=3},
      {side="player", name="Bounty", mass=2, radius=16, orbit={190,180}, swarm=6, armor=0.8, vip=true},
      {side="ai", name="Pallas", mass=2, radius=18, orbit={330,0}},
      {side="ai", name="Juno", mass=2, radius=18, orbit={450,120}, swarm=1},
      {side="ai", name="Hygiea", mass=2, radius=20, orbit={580,-120}, swarm=2},
    }
  },
  {
    id="dry", act=2, name="Dry Season", goal="survive", time=120, par=100, music="tense",
    brief={"Three colonies have surrounded", "one of our listening posts. They", "want their water back.", "", "Reinforcements are two minutes", "away. Do not run out of outpost", "before then."},
    after={"The fleet found survivors on their side.", "It is not in the report."},
    ai={error=0.16, interval={3,1.5}, weapons={"standard"}},
    bodies={
      {side="dead", mass=4000, radius=45},
      {side="player", name="Listening Post", mass=2, radius=20, orbit={220,180}, swarm=6, rebuild=12},
      {side="ai", name="Davida", mass=2, radius=16, orbit={350,-40}, swarm=2},
      {side="ai", name="Eunomia", mass=2, radius=16, orbit={470,60}, swarm=2},
      {side="ai", name="Psyche", mass=2, radius=18, orbit={600,200}, swarm=2},
    }
  },
  {
    id="antiope", act=2, name="Antiope", goal="destroy", par=200, binary=230,
    brief={"Smugglers sell untaxed ice around", "Antiope, two dead rocks that", "circle each other.", "", "Two centers of gravity, Commander.", "Watch the grid: a shot between", "them can come out anywhere."},
    after={"The ice was confiscated, then taxed.", "Some of it was still frozen."},
    ai={error=0.16, interval={4.5,2}, weapons=rebels},
    bodies={
      {side="dead", mass=2200, radius=38},
      {side="dead", mass=2200, radius=34},
      {side="player", name="Customs", mass=2, radius=22, orbit={470,180}, swarm=4},
      {side="player", name="Patrol", mass=2, radius=18, orbit={600,90}, swarm=2},
      {side="ai", name="Icebreaker", mass=2, radius=20, orbit={470,0}, swarm=2},
      {side="ai", name="Free Port", mass=2, radius=20, orbit={730,-60}, swarm=2},
    }
  },
  {
    id="embargo", act=2, name="Embargo", goal="destroy", no_reload=true, par=200,
    brief={"The dockers of Vesta refuse to", "load our ammunition. What you", "carry is all you have.", "", "A direct hit salvages one rocket,", "so make them count."},
    after={"The dockers were replaced.", "The new ones do not talk either."},
    ai={error=0.2, interval={5.5,2}, weapons={"standard"}},
    bodies={
      {side="player", name="Vesta", mass=4000, radius=40, rockets=16, swarm=4},
      {side="player", name="Depot", mass=2, radius=16, orbit={200,0}, rockets=12, swarm=2},
      {side="ai", name="Iris", mass=2, radius=20, orbit={340,120}},
      {side="ai", name="Hebe", mass=2, radius=20, orbit={480,-100}, swarm=2},
    }
  },
  {
    id="pact", signal=700, act=2, name="The Pact", goal="destroy", sun=true, par=400, scale=0.25, issue="heavy",
    brief={"Mars, Ceres, Europa and Titan have", "signed a pact. They meet around", "the sun, light-seconds apart: you", "see each of them where it WAS.", "Aim where it is going to be. Every", "outpost sees a different past.", "", "New issue: HEAVY rockets."},
    after={"We won the battle. Every colony", "in the system watched it live."},
    ai={error=0.14, interval={4,2}, weapons=rebels},
    bodies={
      {side="star", mass=200000, radius=75},
      {side="player", name="Mercury Yard", mass=20, radius=32, orbit={620,180}, swarm=4},
      {side="player", name="Venus Gate", mass=20, radius=28, orbit={900,60}, swarm=3},
      {side="ai", name="Mars", mass=20, radius=30, orbit={760,-20}, swarm=1},
      {side="ai", name="Ceres", mass=20, radius=26, orbit={1060,200}, swarm=1},
      {side="ai", name="Europa", mass=20, radius=28, orbit={1230,-80}, swarm=2},
      {side="ai", name="Titan", mass=20, radius=30, orbit={1400,100}},
    }
  },
  {
    id="pluto", signal=320, act=3, name="Pluto and Charon", goal="destroy", par=350, binary=300, music="tense",
    brief={"Pluto has joined the Pact. We hold", "Charon. The two have faced each", "other since before there were", "people, and always will.", "", "Fire straight across, or let two", "gravities carry your shot around."},
    after={"Charon now circles a tomb.", "It still shows it the same face."},
    ai={error=0.14, interval={3.5,2}, weapons=rebels},
    bodies={
      {side="ai", name="Pluto", mass=2600, radius=44, swarm=3, armor=1.2},
      {side="player", name="Charon", mass=2000, radius=38, swarm=5, armor=1.5},
      {side="player", name="Nix", mass=2, radius=18, orbit={600,150}, swarm=3},
      {side="ai", name="Hydra", mass=2, radius=18, orbit={740,-30}, swarm=1},
      {side="ai", name="Kerberos", mass=2, radius=18, orbit={880,80}},
    }
  },
  {
    id="late", signal=300, act=3, name="Old News", goal="destroy", par=250,
    brief={"Enceladus has joined the Pact and", "stopped answering our calls.", "", "It is far from every relay, and", "news travels slowly out here.", "Strike before they are ready.", "", "Do not wait for a reply."},
    after={"A message arrives, sent six hours ago:", "'Enceladus surrenders. Our guns are", "automatic, we are shutting them down.", "Please confirm.'"},
    ai={error=0.16, interval={4,2}, weapons=rebels},
    bodies={
      {side="dead", mass=4000, radius=46},
      {side="player", name="Far Post", mass=2, radius=22, orbit={330,180}, swarm=5},
      {side="player", name="Listener", mass=2, radius=18, orbit={450,80}, swarm=3},
      {side="ai", name="Enceladus", mass=2, radius=22, orbit={570,0}, swarm=2},
      {side="ai", name="Mimas", mass=2, radius=20, orbit={700,-110}, swarm=1},
    }
  },
  {
    id="fire", signal=340, act=3, name="Stolen Fire", goal="destroy", par=350,
    brief={"The rebels copied our lasers and", "satellites. Then they improved", "them, which is worse.", "", "A blue ring is a loaded laser. It", "stops one rocket, then recharges:", "send more than one."},
    after={"The engineers were Earthborn.", "This must not become known."},
    ai={error=0.14, interval={3.5,2}, weapons={"standard","cluster","guided"}},
    bodies={
      {side="player", name="Io Fortress", mass=4000, radius=42, swarm=5},
      {side="player", name="Outpost Four", mass=2, radius=18, orbit={200,220}, swarm=4},
      {side="ai", name="Prometheus", mass=2, radius=22, orbit={340,30}, swarm=1, laser=8},
      {side="ai", name="Pandora", mass=2, radius=20, orbit={470,170}, laser=9},
      {side="ai", name="Atlas", mass=2, radius=20, orbit={610,-80}, swarm=2},
    }
  },
  {
    id="fall", signal=450, act=3, name="The Long Fall", goal="storm", par=200, music="tense",
    storm={count=22, every=5.2, distance=950, speed=58},
    brief={"The miners have turned their tugs", "around. Asteroids are falling on", "Earth, and Earth cannot shoot.", "", "Cover all sides: TAB switches", "outpost, arrows show what comes.", "Rock is cold: guided weapons and", "drones lock on only from close by."},
    after={"Earth looked up, for the first time.", "Panic. Then a vote, for Directive 13."},
    ai={passive=true},
    bodies={
      {side="player", name="Earth", mass=4000, radius=46, armor=2.6, vip=true, unarmed=true, swarm=3},
      {side="player", name="Luna", mass=2, radius=20, orbit={210,0}, swarm=2},
      {side="player", name="L4 Station", mass=2, radius=16, orbit={300,120}, swarm=2},
      {side="player", name="L5 Station", mass=2, radius=16, orbit={390,240}, swarm=2},
    }
  },
}

-- the last two missions of each path
campaign.endings = {
  obey = {
    {
      id="hope", signal=330, act=3, name="New Hope", goal="destroy", par=300,
      brief={"New Hope has no weapons. The two", "ships that guard it do.", "", "They are transmitting names, one", "after the other. You may turn the", "radio off, Commander."},
      after={"The list was still going", "when the signal stopped."},
      ai={error=0.13, interval={3.2,2}, weapons={"standard","cluster","guided"}},
      bodies={
        {side="ai", name="New Hope", mass=4000, radius=44, swarm=6, unarmed=true},
        {side="ai", name="Mercy", mass=2, radius=20, orbit={210,40}, swarm=3, laser=7},
        {side="ai", name="Clemency", mass=2, radius=20, orbit={330,220}, swarm=3, laser=7},
        {side="player", name="Obedience", mass=2, radius=24, orbit={460,180}, swarm=5},
        {side="player", name="Duty", mass=2, radius=20, orbit={590,0}, swarm=4},
      }
    },
    {
      id="mars", signal=330, act=3, name="Red Silence", goal="destroy", par=450, music="tense",
      brief={"Mars is all that is left of the", "Pact: thick armor, a laser, a full", "swarm, and people with nowhere", "else to go.", "", "Finish it."},
      after={"There is nobody left to disobey."},
      ai={error=0.13, interval={3.2,2}, weapons={"standard","cluster","heavy","guided"}},
      bodies={
        {side="ai", name="Mars", mass=5000, radius=58, swarm=6, armor=2, laser=6},
        {side="ai", name="Phobos", mass=2, radius=16, orbit={190,40}},
        {side="ai", name="Deimos", mass=2, radius=16, orbit={300,220}, swarm=2, laser=8},
        {side="player", name="Obedience", mass=2, radius=24, orbit={430,180}, swarm=5},
        {side="player", name="Duty", mass=2, radius=20, orbit={550,60}, swarm=4},
        {side="player", name="Glory", mass=2, radius=20, orbit={680,-60}, swarm=4},
      }
    }
  },
  refuse = {
    {
      id="shield", signal=330, act=3, name="Shield of Hope", goal="escort", par=300, you="Pact", enemy_color={red=0.5,green=0.7,blue=1,alpha=1},
      brief={"You turned your guns around. The", "Senate sent another fleet, with", "the same order.", "", "New Hope cannot defend itself.", "It has you now. They are not sure", "yet what to think about it."},
      after={"Forty thousand people are alive.", "A child asked for your name. You lied."},
      ai={error=0.15, interval={3.8,2}, weapons={"standard","cluster","kinetic"}},
      bodies={
        {side="player", name="New Hope", mass=4000, radius=44, swarm=6, unarmed=true, vip=true, armor=2.1},
        {side="player", name="Mutiny", mass=2, radius=22, orbit={200,180}, swarm=4},
        {side="player", name="Mercy", mass=2, radius=20, orbit={310,0}, swarm=3},
        {side="ai", name="Vigilant", mass=2, radius=20, orbit={440,90}, swarm=2, laser=8},
        {side="ai", name="Righteous", mass=2, radius=20, orbit={560,-130}, swarm=2},
        {side="ai", name="Merciless", mass=2, radius=20, orbit={690,20}, swarm=3},
      }
    },
    {
      id="earth", signal=330, act=3, name="Earth", goal="destroy", par=450, music="tense", you="Pact", enemy_color={red=0.5,green=0.7,blue=1,alpha=1},
      brief={"The blue planet, at last. Few of", "your crew have ever seen it.", "", "It has every weapon you were ever", "issued, and some you were not.", "Break the fleet, and the Senate", "will fall by itself."},
      after={"The guns of Earth are silent.", "It starts to rain over Geneva."},
      ai={error=0.13, interval={3.2,2}, weapons={"standard","cluster","kinetic","emp"}},
      bodies={
        {side="ai", name="Earth", mass=5000, radius=58, swarm=6, armor=2, laser=6},
        {side="ai", name="Luna", mass=2, radius=20, orbit={210,40}, swarm=2, laser=8},
        {side="ai", name="Geneva Dock", mass=2, radius=16, orbit={320,220}, swarm=2},
        {side="player", name="Mutiny", mass=2, radius=24, orbit={450,180}, swarm=5},
        {side="player", name="Ceres", mass=2, radius=22, orbit={570,60}, swarm=4},
        {side="player", name="Titan", mass=2, radius=22, orbit={700,-60}, swarm=4},
      }
    }
  }
}

campaign.silver = 170
campaign.gold = 230

-- the missions of the current path, in order
function campaign.list()
  local list = {}
  for i,m in ipairs(campaign.missions) do
    list[i] = m
  end
  for _,m in ipairs(campaign.endings[campaign.path or "obey"]) do
    list[#list+1] = m
  end
  return list
end

function campaign.goal_text(m)
  if m.goal == "survive" then
    return "Survive for "..m.time.." seconds"
  elseif m.goal == "storm" then
    return "Stop the asteroids, save Earth"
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

-- progress ------------------------------------------------------------------

function campaign.medals()
  local sum = 0
  for _,p in pairs(campaign.progress) do
    sum = sum+p.medals
  end
  return sum
end

function campaign.unlocked(i)
  local list = campaign.list()
  if list[i] == nil then
    return false
  end
  return i == 1 or campaign.progress[list[i].id] ~= nil or campaign.progress[list[i-1].id] ~= nil and (i <= #campaign.missions or campaign.path ~= nil)
end

-- weapons handed out by the story so far
function campaign.issued()
  local list = {"standard"}
  for i,m in ipairs(campaign.missions) do
    if m.issue and campaign.unlocked(i) then
      list[#list+1] = m.issue
    end
  end
  return list
end

-- the save file has one fact per line, a keyword followed by its values
function campaign.load()
  love.filesystem.setIdentity("orbital-ballistics")
  campaign.progress, campaign.seen, campaign.path = {}, {}, nil
  tech.owned, tech.loadout = {}, {"standard"}
  local known, techs = {}, {}
  for _,list in ipairs({campaign.missions, campaign.endings.obey, campaign.endings.refuse}) do
    for _,m in ipairs(list) do
      known[m.id] = true
    end
  end
  for _,branch in ipairs(tech.branches) do
    for _,t in ipairs(branch) do
      techs[t.id] = true
    end
  end
  for line in (love.filesystem.read(difficulty.get().save) or ""):gmatch("[^\n]+") do
    local word, a, b, c = line:match("^(%S+) (%S+) ?(%S*) ?(%S*)")
    local medals, best = tonumber(b), tonumber(c)
    if word == "mission" and known[a] and medals and best and medals >= 1 and medals <= 3 then
      campaign.progress[a] = {medals=medals, best=best}
    elseif word == "tech" and techs[a] then
      tech.owned[a] = true
    elseif word == "weapon" and weapons[a] then
      tech.loadout[#tech.loadout+1] = a
    elseif word == "path" and campaign.endings[a] then
      campaign.path = a
    elseif word == "seen" then
      campaign.seen[a] = true
    end
  end
  tech.settle()
  tech.check_loadout()
  campaign.select_last()
end

-- the first mission still to be won
function campaign.select_last()
  for i=1,#campaign.list() do
    if campaign.unlocked(i) then
      campaign.selected = i
    end
  end
end

function campaign.save()
  local lines = {}
  local function add(...)
    lines[#lines+1] = table.concat({...}, " ")
  end
  for id,p in pairs(campaign.progress) do
    add("mission", id, p.medals, p.best)
  end
  for id in pairs(tech.owned) do
    add("tech", id)
  end
  for _,w in ipairs(tech.loadout) do
    add("weapon", w)
  end
  for id in pairs(campaign.seen) do
    add("seen", id)
  end
  if campaign.path then
    add("path", campaign.path)
  end
  local ok, err = love.filesystem.write(difficulty.get().save, table.concat(lines, "\n").."\n")
  if not ok then
    print("could not save progress: "..tostring(err))
  end
end

function campaign.record(m, rating)
  local p = campaign.progress[m.id] or {medals=0, best=0}
  p.medals = math.max(p.medals, rating.medals)
  p.best = math.max(p.best, rating.total)
  campaign.progress[m.id] = p
  -- a weapon issued with the next mission goes on board if there is room
  local list = campaign.list()
  for i,other in ipairs(list) do
    if other.issue and list[i-1] == m then
      tech.equip(other.issue)
    end
  end
  campaign.save()
end

function campaign.start(i)
  local m = campaign.list()[i]
  if not m or not campaign.unlocked(i) then
    audio.ui("deny")
    return
  end
  campaign.selected = i
  audio.ui("select")
  game = Game.new(nil, 0, 0, true, false, m)
  in_game = status.game
  fx.start_transition()
end

-- shows the campaign screen, with any story page that is due
function campaign.enter()
  in_game = status.campaign
  campaign.view = "list"
  campaign.show_selected()
  local function due(id, condition)
    if condition and not campaign.seen[id] and campaign.view == "list" then
      campaign.view = "story"
      campaign.story = id
      campaign.typed = 0
    end
  end
  local last = campaign.list()[#campaign.list()]
  due("prologue", true)
  due("act2", campaign.unlocked(5))
  due("act3", campaign.unlocked(10))
  if campaign.view == "list" and campaign.path == nil and campaign.progress[campaign.missions[#campaign.missions].id] then
    campaign.open_choice()
  end
  due(campaign.path, campaign.path ~= nil and campaign.progress[last.id] ~= nil)
end

function campaign.open_choice()
  campaign.view = "choice"
  campaign.typed = 0
  campaign.option = campaign.path or "obey"
end

function campaign.choose(option)
  campaign.path = option
  campaign.save()
  campaign.selected = #campaign.missions+1
  fx.start_transition()
  audio.ui("select")
  campaign.enter()
end

-- back to the list, on the next mission after a win
function campaign.leave(won)
  if won and campaign.unlocked(campaign.selected+1) and campaign.list()[campaign.selected+1] then
    campaign.selected = campaign.selected+1
  end
  campaign.enter()
end

-- screens -------------------------------------------------------------------

local row = {x=50, y=92, w=300, h=25, step=29}
local launch = {x=400, y=486, w=165, h=40}
local research = {x=577, y=486, w=165, h=40}
local obey = {x=120, y=420, w=260, h=48}
local refuse = {x=420, y=420, w=260, h=48}
-- where the texts are
local info = {title=52, name=26, goal=54, brief=100, line=22, board=288, best=334, width=345, medal=6}
local page_at = {x=90, title=90, y=135, line=24, more=480}
-- touch only: the list has fewer, taller rows and scrolls
local rows = 100
local back = {x=860, y=24, w=170, h=60}
local decision = {x=530, y=24, w=310, h=60}
campaign.first = 1
campaign.drag = nil

function campaign.touch_layout()
  row = {x=40, y=104, w=450, h=58, step=68}
  rows = 7
  launch = {x=530, y=494, w=245, h=82}
  research = {x=785, y=494, w=245, h=82}
  obey = {x=133, y=490, w=390, h=86}
  refuse = {x=543, y=490, w=390, h=86}
  info = {title=42, name=28, goal=60, brief=96, line=26, board=310, best=360, width=500, medal=9}
  page_at = {x=90, title=50, y=105, line=32, more=520}
end

-- keeps the selected mission in view
function campaign.show_selected()
  local last = math.max(1, #campaign.list()-rows+1)
  campaign.first = math.max(math.min(campaign.first, campaign.selected, last), campaign.selected-rows+1, 1)
end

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
    self.bg = love.graphics.newImage("assets/bg_tail.png")
    self.bg:setWrap("repeat", "repeat")
    self.quad = love.graphics.newQuad(-8*screen.w, -8*screen.h, 16*screen.w,16*screen.h, self.bg:getWidth(), self.bg:getHeight())
  end
  love.graphics.setColor(0.2, 0.4, 0.2, 1)
  love.graphics.draw(self.bg,self.quad,-screen.w*8,-screen.h*8)
  stars.draw()
end

local function draw_button(b, s, active)
  local g = love.graphics
  local pulse = active and 0.5+0.5*math.sin(crt.time*5) or 0
  g.setColor(0, 0.8, 0, 0.1+0.14*pulse)
  g.rectangle('fill', b.x, b.y, b.w, b.h)
  g.setColor(active and 0.2 or 0.35, active and 1 or 0.6, active and 0.2 or 0.35, 1)
  g.rectangle('line', b.x, b.y, b.w, b.h)
  g.setFont(smallFont)
  g.print(s, b.x+(b.w-smallFont:getWidth(s))/2, b.y+(b.h-smallFont:getHeight())/2)
end

-- text appears one character at a time; returns true when it is complete
function campaign.draw_page(page)
  local g = love.graphics
  g.setFont(bigFont)
  g.setColor(1, 0.85, 0.3, 1)
  g.print(page.title, page_at.x, page_at.title)
  g.setFont(smallFont)
  g.setColor(0.75, 0.95, 0.75, 1)
  local left = math.floor(campaign.typed)
  for i,line in ipairs(page.lines) do
    g.print(line:sub(1, math.max(0, left)), page_at.x, page_at.y+(i-1)*page_at.line)
    left = left-#line
  end
  return left >= 0
end

function campaign.page_done()
  local total = 0
  local page = campaign.view == "choice" and campaign.choice or campaign.stories[campaign.story]
  for _,line in ipairs(page.lines) do
    total = total+#line
  end
  return campaign.typed >= total, total
end

function campaign:update(dt)
  if self.view == "story" or self.view == "choice" then
    self.typed = self.typed+dt*70
  end
end

function campaign:draw_text()
  love.graphics.translate(screen.ox, screen.oy)
  self:draw_view()
  love.graphics.translate(-screen.ox, -screen.oy)
end

function campaign:draw_view()
  if self.view == "tech" then
    tech.draw_text()
  elseif self.view == "story" then
    if self.draw_page(self.stories[self.story]) then
      love.graphics.setColor(0.2, 1, 0.2, 0.6+0.4*math.sin(crt.time*5))
      love.graphics.print(touch.enabled and "TAP : continue" or "ENTER : continue", page_at.x, page_at.more)
    end
  elseif self.view == "choice" then
    if self.draw_page(self.choice) then
      draw_button(obey, "OBEY", self.option == "obey")
      draw_button(refuse, "REFUSE", self.option == "refuse")
    end
  else
    self:draw_list()
  end
end

function campaign:draw_list()
  local g = love.graphics
  local list = self.list()
  g.setFont(bigFont)
  g.setColor(0, 1, 0, 1)
  g.print("CAMPAIGN - "..difficulty.get().name:upper(), row.x, info.title)
  g.setFont(smallFont)
  g.setColor(0.5, 0.7, 0.5, 1)
  if touch.enabled then
    touch.draw_button(back, "BACK")
    self:draw_scroll(#list)
  else
    g.print("ESC : back", 640, 54)
  end
  g.setFont(smallFont)
  for i=self.first,math.min(#list, self.first+rows-1) do
    local m = list[i]
    local y = row.y+(i-self.first)*row.step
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
    g.print(string.format("%2d. %s", i, open and m.name or "- locked -"), row.x+8, y+(touch.enabled and (row.h-smallFont:getHeight())/2 or 4))
    if open then
      local p = self.progress[m.id]
      self.draw_medals(p and p.medals or 0, row.x+row.w-8*info.medal, y+row.h/2, info.medal)
    end
  end

  local m = list[self.selected]
  local x, y = launch.x, row.y
  g.setColor(0.5, 0.8, 0.5, 1)
  g.print("ACT "..self.acts[m.act], x, y)
  g.setFont(bigFont)
  g.setColor(0.2, 1, 0.2, 1)
  g.print(m.name, x, y+info.name)
  g.setFont(smallFont)
  g.setColor(1, 0.85, 0.3, 1)
  g.printf(self.goal_text(m), x, y+info.goal, info.width)
  g.setColor(0.8, 0.9, 0.8, 1)
  for i,line in ipairs(m.brief) do
    g.print(touch.text(line), x, y+info.brief+(i-1)*info.line)
  end
  g.setColor(0.5, 0.8, 0.5, 1)
  local names = {}
  for i,w in ipairs(tech.loadout) do
    names[i] = weapons[w].name
  end
  g.printf("On board: "..table.concat(names, ", "), x, y+info.board, info.width)
  local p = self.progress[m.id]
  g.print((p and "Best "..p.best or "Not won yet").."   Silver "..self.silver.."  Gold "..self.gold, x, y+info.best)
  if self.path and self.selected > #self.missions then
    if touch.enabled then
      touch.draw_button(decision, "CHANGE DECISION")
    else
      g.setColor(1, 0.85, 0.3, 1)
      g.print("C : change your decision", x, y+358)
    end
  end
  local tribute = tech.tribute()
  if touch.enabled then
    draw_button(launch, "LAUNCH", true)
    draw_button(research, "TECHNOLOGY"..(tribute > 0 and " ("..tribute..")" or ""), false)
    return
  end
  draw_button(launch, "LAUNCH (ENTER)", true)
  draw_button(research, "TECHNOLOGY (T)", false)
  if tribute > 0 then
    g.setColor(1, 0.85, 0.3, 1)
    g.print("Tribute: "..tribute, research.x+30, research.y+46)
  end
end

-- a bar beside the list shows which part of it is in view
function campaign:draw_scroll(count)
  local g = love.graphics
  local h = rows*row.step-(row.step-row.h)
  g.setColor(0.2, 0.4, 0.2, 1)
  g.rectangle('line', row.x+row.w+10, row.y, 8, h)
  g.setColor(0.4, 1, 0.4, 1)
  g.rectangle('fill', row.x+row.w+10, row.y+h*(self.first-1)/count, 8, h*math.min(1, rows/count))
end

function campaign.dismiss_story()
  local done, total = campaign.page_done()
  if not done then
    campaign.typed = total
    return
  end
  campaign.seen[campaign.story] = true
  campaign.save()
  audio.ui("select")
  campaign.enter()
end

function campaign:open_tech()
  tech.check_loadout()
  self.view = "tech"
  audio.ui("select")
end

function campaign:keypressed(key)
  local enter = key == 'return' or key == 'kpenter'
  if self.view == "story" then
    if enter or key == 'space' or key == 'escape' then
      self.dismiss_story()
    end
  elseif self.view == "choice" then
    local done, total = self.page_done()
    if key == 'escape' then
      audio.ui("back")
      self.view = "list"
    elseif not done then
      self.typed = total
    elseif key == 'left' or key == 'right' then
      self.option = self.option == "obey" and "refuse" or "obey"
      audio.ui("move")
    elseif enter then
      self.choose(self.option)
    end
  elseif key == 'escape' then
    audio.ui("back")
    if self.view == "tech" then
      self.view = "list"
    else
      in_game = status.menu
    end
  elseif self.view == "tech" then
    if key == 't' then
      self.view = "list"
      audio.ui("back")
    else
      tech.keypressed(key)
    end
  elseif key == 'up' and self.selected > 1 then
    self.selected = self.selected-1
    audio.ui("move")
  elseif key == 'down' and self.list()[self.selected+1] and self.unlocked(self.selected+1) then
    self.selected = self.selected+1
    audio.ui("move")
  elseif key == 't' then
    self:open_tech()
  elseif key == 'c' and self.path and self.selected > #self.missions then
    self.open_choice()
  elseif enter then
    self:launch_or_choose()
  end
end

-- leaving the decision open brings it back before the next mission
function campaign:launch_or_choose()
  if self.path == nil and self.progress[self.missions[#self.missions].id] and self.selected == #self.missions then
    self.open_choice()
  else
    self.start(self.selected)
  end
end

local inside = touch.inside

function campaign:select_at(x, y)
  for i=self.first,math.min(#self.list(), self.first+rows-1) do
    if inside({x=row.x, y=row.y+(i-self.first)*row.step, w=row.w, h=row.h}, x, y) and self.unlocked(i) then
      self.selected = i
      audio.ui("move")
    end
  end
end

-- touch: dragging scrolls the list, a tap selects
function campaign:mousemoved(x, y)
  local d = self.drag
  if d then
    local steps = math.floor((d.y-y+screen.oy)/row.step+0.5)
    d.moved = d.moved or math.abs(d.y-y+screen.oy) > 15
    self.first = math.max(1, math.min(#self.list()-rows+1, d.first+steps))
  end
end

function campaign:mousereleased(x, y, b)
  local d = self.drag
  self.drag = nil
  if d and not d.moved and self.view == "list" then
    self:select_at(x-screen.ox, y-screen.oy)
  end
end

function campaign:mousepressed(x, y, b)
  if b ~= 1 then
    return
  end
  x, y = x-screen.ox, y-screen.oy
  if touch.enabled and (self.view == "list" or self.view == "tech") and inside(back, x, y) then
    self:keypressed('escape')
  elseif self.view == "story" then
    self.dismiss_story()
  elseif self.view == "choice" then
    local done, total = self.page_done()
    if not done then
      self.typed = total
    elseif inside(obey, x, y) then
      self.choose("obey")
    elseif inside(refuse, x, y) then
      self.choose("refuse")
    end
  elseif self.view == "tech" then
    if y < 80 and x > 620 and not touch.enabled then
      self.view = "list"
      audio.ui("back")
    else
      tech.mousepressed(x, y)
    end
  elseif inside(launch, x, y) then
    self:launch_or_choose()
  elseif inside(research, x, y) then
    self:open_tech()
  elseif touch.enabled then
    if self.path and self.selected > #self.missions and inside(decision, x, y) then
      self.open_choice()
    elseif x < row.x+row.w+30 then
      self.drag = {y=y, first=self.first}
    end
  else
    self:select_at(x, y)
  end
end
