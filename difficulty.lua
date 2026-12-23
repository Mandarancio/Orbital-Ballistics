-- Difficulty: how much better than its mission data the enemy is. Chosen in the
-- main menu, used by campaign and skirmish. Each level has its own campaign
-- save, so that technologies have to be earned again.
-- Fields:
--   save      file of the campaign progress
--   error, interval   multiply those of the enemy commander
--   reload    speed at which enemy planets rebuild rockets
--   volley    planets that fire together at the same target
--   focus     chance that a shot goes for the weakest planet of the player
--   sats      satellites added to every enemy planet
--   armor     multiplies the armor of enemy planets
--   laser     seconds between shots of the laser given to the first enemy planet
--             (to all of them with lasers = true), if it has none
--   weapons   added to those of the enemy, from the second act on
--   rocks, pace, fall   number, frequency and speed of falling asteroids
difficulty = {}
difficulty.level = 1
difficulty.file = "difficulty.txt"
difficulty.levels = {
  {name="Easy", save="empire.txt", error=1, interval=1, reload=1, volley=1, focus=0, sats=0, armor=1, weapons={}, rocks=1, pace=1, fall=1},
  {name="Medium", save="empire-medium.txt", error=0.65, interval=0.95, reload=1.15, volley=2, focus=0.3, sats=1, armor=1.15, weapons={}, rocks=1.25, pace=1.15, fall=1.05},
  {name="Hard", save="empire-hard.txt", error=0.55, interval=1, reload=1.25, volley=3, focus=0.5, sats=2, armor=1.2, laser=9, weapons={"guided"}, rocks=1.5, pace=1.35, fall=1.1},
  {name="Very hard", save="empire-veryhard.txt", error=0.45, interval=1, reload=1.5, volley=4, focus=0.6, sats=3, armor=1.35, laser=8, lasers=true, weapons={"guided", "drones"}, rocks=1.8, pace=1.6, fall=1.2}
}

function difficulty.get()
  return difficulty.levels[difficulty.level]
end

function difficulty.load()
  local n = tonumber(love.filesystem.read(difficulty.file) or "")
  difficulty.level = n and difficulty.levels[n] and n or 1
end

function difficulty.change(step)
  difficulty.level = (difficulty.level-1+step)%#difficulty.levels+1
  love.filesystem.write(difficulty.file, tostring(difficulty.level))
  campaign.load()
end

-- configuration of the enemy commander
function difficulty.commander(ai, act)
  local d, c = difficulty.get(), shallowcopy(ai)
  if ai.passive then
    return c
  end
  c.error = ai.error*d.error
  c.interval = {ai.interval[1]*d.interval, ai.interval[2]*d.interval}
  c.focus = d.focus
  c.volley = d.volley
  c.weapons = {}
  for _,w in ipairs(ai.weapons) do
    c.weapons[#c.weapons+1] = w
  end
  if act == nil or act > 1 then
    for _,w in ipairs(d.weapons) do
      c.weapons[#c.weapons+1] = w
    end
  end
  return c
end

function difficulty.storm(s)
  local d, c = difficulty.get(), shallowcopy(s)
  c.count = math.floor(s.count*d.rocks+0.5)
  c.every = s.every/d.pace
  c.speed = s.speed*d.fall
  return c
end

-- enemy planets, once they have the defences of the mission
function difficulty.fortify(bodies)
  local d = difficulty.get()
  for i,b in ipairs(bodies) do
    b.armor = b.armor*d.armor
    b.reload_rate = d.reload
    if d.sats > 0 then
      Swarm.n(b, (b.swarm and b.swarm.max or 0)+d.sats, b.swarm and b.swarm.rebuild)
    end
    if d.laser and not b.laser and (i == 1 or d.lasers) then
      Defence.add_laser(b, d.laser)
    end
  end
end
