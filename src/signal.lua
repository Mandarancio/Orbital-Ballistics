-- Light delay: in missions with a signal speed everything is seen as it was
-- when its light left, so each outpost sees a different reality and the delay
-- grows with the distance of each object. The simulation itself is untouched:
-- this module records the recent past of every object and draws from it.
-- The clock is fx.time, which stops while paused.
signal = {}
signal.speed = nil          -- world units per second, nil: everything is live
signal.memory = 7           -- seconds of past that are kept
signal.tracks = {}          -- one per object, also for a while after its end
signal.by = {}
signal.queue = {}
signal.eyes = {}            -- observers, flat list x, y, ...

function signal.start(speed)
  signal.speed = speed
  signal.tracks, signal.by, signal.queue, signal.eyes = {}, {}, {}, {}
  if speed == nil then
    return
  end
  -- the past before the battle: the orbits, run backwards
  local dt = 1/30
  for _,b in ipairs(universe.bodies) do
    b.speed = b.speed*-1
  end
  local f = universe:forecast(signal.memory, dt)
  for _,b in ipairs(universe.bodies) do
    b.speed = b.speed*-1
  end
  for i,b in ipairs(f.obj) do
    local track = signal.track(b)
    for s=f.steps,1,-1 do
      track[#track+1] = signal.snapshot(b, fx.time-s*dt, f.x[i][s+1], f.y[i][s+1])
    end
  end
  signal.record()
end

function signal.track(b)
  local track = {obj=b, first=1}
  signal.by[b] = track
  signal.tracks[#signal.tracks+1] = track
  return track
end

-- what can be seen of an object at a given time
function signal.snapshot(b, t, x, y)
  local s = {t=t, x=x, y=y, speed=b.speed, points=b.points, marks=b.marks, life=b.life}
  if b.swarm then
    s.sats = {}
    for i,sat in ipairs(b.swarm.sats) do
      s.sats[i] = {x=sat.x, y=sat.y}
    end
  end
  if b.laser then
    s.cool = b.laser.cool
    s.beam = b.laser.beam and {t=b.laser.beam.t, x=b.laser.beam.x, y=b.laser.beam.y}
  end
  if b.decoys then
    s.decoys = {}
    for i,d in ipairs(b.decoys.list) do
      s.decoys[i] = {a=d.a}
    end
  end
  return s
end

-- called after each step of the simulation
function signal.record()
  if signal.speed == nil then
    return
  end
  local now, alive = fx.time, {}
  for _,b in ipairs(universe.bodies) do
    if getmetatable(b) ~= Debris then
      alive[b] = true
      local track = signal.by[b] or signal.track(b)
      local last = track[#track]
      if last == nil or now-last.t > 1/70 then
        track[#track+1] = signal.snapshot(b, now, b.position.x, b.position.y)
      end
    end
  end
  for i=#signal.tracks,1,-1 do
    local track = signal.tracks[i]
    if not alive[track.obj] and track.died == nil then
      track.died = now
    end
    while track.first < #track and track[track.first].t < now-signal.memory do
      track[track.first] = false
      track.first = track.first+1
    end
    if track.died and track.died < now-signal.memory then
      signal.by[track.obj] = nil
      table.remove(signal.tracks, i)
    end
  end
end

-- the view belongs to the selected outpost (the camera, so that it changes
-- smoothly while moving to another one); relays add all the other outposts
function signal.look(x, y, player)
  signal.eyes = {x, y}
  if player.relay then
    for _,b in ipairs(player.bodies) do
      if b.points > 0 then
        signal.eyes[#signal.eyes+1] = b.position.x
        signal.eyes[#signal.eyes+1] = b.position.y
      end
    end
  end
end

-- age of what is seen at a point, in seconds
function signal.delay(x, y)
  if signal.speed == nil or #signal.eyes == 0 then
    return 0
  end
  local best = math.huge
  for i=1,#signal.eyes,2 do
    local dx, dy = signal.eyes[i]-x, signal.eyes[i+1]-y
    best = math.min(best, dx*dx+dy*dy)
  end
  return math.min(signal.memory-0.5, math.sqrt(best)/signal.speed)
end

-- the latest snapshot whose light has arrived; nil if there is none yet, or if
-- the end of the object has already been seen
function signal.seen(track)
  local now, last = fx.time, track[#track]
  if track.died and now-track.died >= signal.delay(last.x, last.y) then
    return nil
  end
  for i=#track,track.first,-1 do
    local s = track[i]
    if now-s.t >= signal.delay(s.x, s.y)-1/60 then
      return s
    end
  end
end

-- has the end of this object been seen?
function signal.confirmed(b)
  local track = signal.speed and signal.by[b]
  return not track or track.died ~= nil and signal.seen(track) == nil
end

-- where an object appears to be
function signal.position(b)
  local track = signal.speed and signal.by[b]
  local s = track and signal.seen(track)
  return s and Vec2D.n(s.x, s.y) or b.position
end

-- calls f(object, x, y, delay) for each visible object
function signal.each(f)
  for _,track in ipairs(signal.tracks) do
    local s = signal.seen(track)
    if s then
      f(track.obj, s.x, s.y, fx.time-s.t, s)
    end
  end
end

-- runs an action when the light of an event reaches the observer
function signal.after(pos, action)
  if signal.speed == nil then
    action()
  else
    signal.queue[#signal.queue+1] = {t=fx.time, x=pos.x, y=pos.y, action=action}
  end
end

function signal.update()
  local waiting = {}
  local queue = signal.queue
  signal.queue = waiting
  for _,e in ipairs(queue) do
    if fx.time-e.t >= signal.delay(e.x, e.y) then
      e.action()
    else
      waiting[#waiting+1] = e
    end
  end
end

-- draws all objects as they were: puts the past back for the time of a draw
function signal.draw(scale)
  local now = fx.time
  signal.each(function(b, x, y, delay, s)
    if delay < 1/30 then
      b:draw(scale)
      return
    end
    local position, speed, points, color, life = b.position, b.speed, b.points, b.color, b.life
    local sats, list, cool, beam
    b.position, b.speed, b.points, b.life = Vec2D.n(x, y), s.speed, s.points, s.life
    -- older pictures are dimmer
    local k = math.max(0.5, 1-0.15*delay)
    b.color = {red=color.red*k, green=color.green*k, blue=color.blue*k, alpha=color.alpha}
    if s.sats then
      sats, b.swarm.sats = b.swarm.sats, s.sats
    end
    if b.laser then
      cool, beam = b.laser.cool, b.laser.beam
      b.laser.cool, b.laser.beam = s.cool or 0, s.beam
    end
    if b.decoys then
      list, b.decoys.list = b.decoys.list, s.decoys or {}
    end
    if b.marks then
      b.trail = #b.__itinerary-(b.marks-s.marks)
    end
    fx.time = s.t
    b:draw(scale)
    fx.time = now
    b.trail = nil
    b.position, b.speed, b.points, b.color, b.life = position, speed, points, color, life
    if s.sats then
      b.swarm.sats = sats
    end
    if b.laser then
      b.laser.cool, b.laser.beam = cool, beam
    end
    if b.decoys then
      b.decoys.list = list
    end
  end)
  -- debris fly straight enough to be drawn without a memory
  for _,d in ipairs(universe.bodies) do
    if getmetatable(d) == Debris then
      local delay = signal.delay(d.position.x, d.position.y)
      if d.life/ticks_per_second >= delay then
        local position = d.position
        d.position = position-d.speed*delay
        d:draw(scale)
        d.position = position
      end
    end
  end
end
