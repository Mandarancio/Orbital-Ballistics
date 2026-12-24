-- Chiptune audio, synthesized at startup: no sound files. Effects are short
-- waveforms with a pitch sweep, music is rendered from the note patterns below
-- into seamless loops. Every function is a no-op until audio.init() has run.
audio = {}
audio.ready = false
audio.music_on = true
audio.sound_on = true
audio.music_volume = 0.4
audio.sound_volume = 0.6
audio.settings_file = "audio.txt"

local rate = 22050
local floor, sin, exp, min, max, pi = math.floor, math.sin, math.exp, math.min, math.max, math.pi

-- synthesis -----------------------------------------------------------------

local function new_buffer(seconds)
  local b = {n=floor(seconds*rate+0.5)}
  for i=1,b.n do
    b[i] = 0
  end
  return b
end

-- adds one tone. o: wave ("square", "triangle", "noise"), at, len, f0, f1 (the
-- pitch slides from f0 to f1; for noise it is the sample-and-hold rate), vol,
-- decay (1/s), duty, vibrato. Wraps around the end, so music loops seamlessly.
local function tone(b, o)
  local n = floor(o.len*rate)
  local start = floor((o.at or 0)*rate)
  local f0, f1 = o.f0, o.f1 or o.f0
  local decay, duty, vol = o.decay or 0, o.duty or 0.5, o.vol or 0.5
  local phase, held = 0, 0
  local fade = min(n/2, 0.004*rate)
  for i=0,n-1 do
    local t = i/rate
    local f = f0*(f1/f0)^(i/n)
    if o.vibrato then
      f = f*(1+o.vibrato*sin(2*pi*6*t))
    end
    phase = phase+f/rate
    local v
    if o.wave == "noise" then
      if phase >= 1 then
        held = love.math.random()*2-1
      end
      phase = phase%1
      v = held
    else
      phase = phase%1
      if o.wave == "triangle" then
        -- 16 steps, like the old sound chips
        v = floor((4*math.abs(phase-0.5)-1)*8)/8
      else
        v = (phase < duty and 1 or -1)-(2*duty-1)
      end
    end
    local env = exp(-decay*t)*min(1, i/fade, (n-i)/fade)
    local k = (start+i)%b.n+1
    b[k] = b[k]+v*vol*env
  end
end

local function to_sound_data(b, peak)
  local top = 1e-6
  for i=1,b.n do
    top = max(top, math.abs(b[i]))
  end
  local data = love.sound.newSoundData(b.n, rate, 16, 1)
  for i=1,b.n do
    data:setSample(i-1, b[i]/top*peak)
  end
  return data
end

-- effects -------------------------------------------------------------------

local function notes(list, step, o)
  local out = {}
  for i,f in ipairs(list) do
    out[i] = {wave=o.wave, at=(i-1)*step, len=i == #list and (o.last or step) or step, f0=f, vol=0.5, decay=o.decay, duty=o.duty, vibrato=i == #list and o.vibrato or nil}
  end
  return out
end

-- peak: loudness of the effect relative to the others
local effects = {
  launch = {peak=0.5, {wave="noise", len=0.35, f0=9000, f1=1200, vol=0.5, decay=9}, {wave="square", len=0.22, f0=700, f1=120, vol=0.35, decay=8, duty=0.25}},
  launch_heavy = {peak=0.7, {wave="noise", len=0.6, f0=5000, f1=500, vol=0.6, decay=5}, {wave="square", len=0.45, f0=260, f1=50, vol=0.45, decay=5}},
  split = {peak=0.45, {wave="square", len=0.05, f0=900, vol=0.4, duty=0.25}, {wave="square", at=0.05, len=0.05, f0=1200, vol=0.4, duty=0.25}, {wave="square", at=0.1, len=0.12, f0=1600, f1=1000, vol=0.4, decay=12, duty=0.25}},
  hit = {peak=0.8, {wave="noise", len=0.45, f0=5000, f1=400, vol=0.7, decay=8}, {wave="triangle", len=0.3, f0=220, f1=45, vol=0.8, decay=8}},
  slug = {peak=0.45, {wave="square", len=0.12, f0=2400, f1=200, vol=0.5, decay=14, duty=0.25}, {wave="noise", len=0.2, f0=16000, f1=3000, vol=0.4, decay=14}},
  laser = {peak=0.4, {wave="square", len=0.22, f0=1500, f1=1100, vol=0.4, decay=8, duty=0.25}, {wave="square", len=0.22, f0=1515, f1=1090, vol=0.4, decay=8, duty=0.25}},
  emp = {peak=0.6, {wave="square", len=0.7, f0=80, f1=1400, vol=0.35, decay=3, duty=0.25, vibrato=0.08}, {wave="noise", at=0.1, len=0.5, f0=3000, f1=12000, vol=0.3, decay=5}},
  nuke = {peak=1, {wave="noise", len=2.6, f0=3000, f1=80, vol=1, decay=1.4}, {wave="triangle", len=1.8, f0=110, f1=22, vol=1, decay=1.8}, {wave="noise", len=0.12, f0=20000, vol=0.7, decay=12}},
  well = {peak=0.6, {wave="triangle", len=1.1, f0=220, f1=40, vol=0.7, decay=1.5, vibrato=0.06}, {wave="triangle", len=1.1, f0=226, f1=38, vol=0.6, decay=1.5}},
  pop = {peak=0.3, {wave="noise", len=0.15, f0=7000, f1=1500, vol=0.5, decay=20}},
  explode = {peak=1, {wave="noise", len=1.8, f0=4500, f1=150, vol=0.9, decay=2.4}, {wave="triangle", len=1.1, f0=160, f1=28, vol=0.9, decay=3}, {wave="square", len=0.3, f0=500, f1=60, vol=0.3, decay=9}},
  zap = {peak=0.5, {wave="square", len=0.16, f0=1900, f1=300, vol=0.5, decay=10, duty=0.125}, {wave="noise", at=0.03, len=0.14, f0=9000, f1=3000, vol=0.3, decay=16}},
  build = {peak=0.25, {wave="triangle", len=0.07, f0=523}, {wave="triangle", at=0.07, len=0.12, f0=784, decay=10}},
  alarm = {peak=0.22, {wave="square", len=0.13, f0=740, vol=0.4}, {wave="square", at=0.15, len=0.13, f0=554, vol=0.4}, {wave="square", at=0.3, len=0.13, f0=740, vol=0.4}, {wave="square", at=0.45, len=0.16, f0=554, vol=0.4}},
  tick = {peak=0.35, {wave="square", len=0.05, f0=1047, decay=30, duty=0.25}},
  deny = {peak=0.18, {wave="square", len=0.08, f0=150}, {wave="square", at=0.1, len=0.12, f0=110}},
  move = {peak=0.25, {wave="square", len=0.04, f0=660, decay=20, duty=0.25}},
  select = {peak=0.4, {wave="square", len=0.06, f0=523, duty=0.25}, {wave="square", at=0.06, len=0.14, f0=1047, decay=14, duty=0.25}},
  back = {peak=0.35, {wave="square", len=0.06, f0=523, duty=0.25}, {wave="square", at=0.06, len=0.1, f0=349, decay=14, duty=0.25}},
  win = notes({440, 554, 659, 880, 740, 880, 1109}, 0.13, {wave="square", duty=0.25, decay=2, last=0.9, vibrato=0.01}),
  lose = notes({440, 415, 392, 349, 220}, 0.2, {wave="square", duty=0.5, decay=2, last=1, vibrato=0.015}),
}
effects.win.peak = 0.42
effects.lose.peak = 0.3

-- music ---------------------------------------------------------------------

-- One chord per bar. Patterns have 16 steps per bar; the lead has 8 tokens per
-- bar: a note, "-" to hold it, "." for a rest. The lead starts at lead_bar.
-- drums: k kick, s snare, h hat. bass: 1 root, 5 fifth, 8 octave.
local songs = {
  menu = {
    bpm=84, chords={"Am","F","C","G","Am","F","Dm","E"},
    bass="1.......5.......", drums="k.....h...h.....", arp="0.1.2.3.2.1.2.1.", arp_vol=0.16, lead_bar=1,
    lead=[[A4 - - - E5 - - -   C5 - - - A4 - - -   G4 - - - C5 - D5 -   B4 - - - - - . .
           A4 - - - E5 - - -   F5 - E5 - C5 - A4 -   D5 - - - F5 - D5 -   E5 - - - G#4 - B4 -]]
  },
  battle = {
    bpm=132, chords={"Am","Am","F","G","Am","C","Dm","E","Am","Am","F","G","Am","C","Dm","E"},
    bass="1.1.8.1.1.1.8.5.", drums="k.h.s.h.k.k.s.hh", arp="0123012301230123", arp_vol=0.11, lead_bar=9,
    lead=[[A4 . A4 C5 E5 - D5 C5   A4 - . . E4 G4 A4 -   F4 . F4 A4 C5 - A4 F4   G4 - B4 - D5 - B4 G4
           A4 . A4 C5 E5 - G5 E5   E5 - D5 C5 G4 - C5 -   D5 . D5 F5 A5 - F5 D5   E5 - - - G#4 - B4 -]]
  },
  tense = {
    bpm=150, chords={"Dm","Dm","A#","A","Dm","F","Gm","A","Dm","Dm","A#","A","Dm","F","Gm","A"},
    bass="1.11.11.1.11.185", drums="k.hks.h.k.hks.ss", arp="0321032103210321", arp_vol=0.11, lead_bar=9,
    lead=[[D5 . D5 . F5 - E5 D5   A4 - . . D5 E5 F5 -   D5 . D5 F5 A#5 - A5 F5   E5 - C#5 - A4 - C#5 E5
           D5 . F5 . A5 - G5 F5   C5 - F5 - A5 - F5 C5   A#4 . D5 . G5 - F5 D5   E5 - - - C#5 - A4 -]]
  }
}

local semitone = {C=0, ["C#"]=1, D=2, ["D#"]=3, E=4, F=5, ["F#"]=6, G=7, ["G#"]=8, A=9, ["A#"]=10, B=11}

local function freq(midi)
  return 440*2^((midi-69)/12)
end

local function render_song(s)
  local step = 60/s.bpm/4
  local bar = 16*step
  local b = new_buffer(#s.chords*bar)
  for i,chord in ipairs(s.chords) do
    local name, minor = chord:match("^(%u#?)(m?)$")
    local root = semitone[name]
    local third = minor == "m" and 3 or 4
    local triad = {[0]=60+root, 60+root+third, 67+root, 72+root}
    -- bass between E1 and D#2
    local low = root < 4 and 36+root or 24+root
    for k=0,15 do
      local at = (i-1)*bar+k*step
      local c = s.bass:sub(k+1,k+1)
      if c ~= "." then
        local f = freq(low+(c == "5" and 7 or c == "8" and 12 or 0))
        tone(b, {wave="triangle", at=at, len=step*(s.bpm < 100 and 6 or 1.8), f0=f*2, vol=0.42, decay=2})
        tone(b, {wave="square", at=at, len=step*1.5, f0=f, vol=0.1, decay=6, duty=0.25})
      end
      c = s.arp:sub(k+1,k+1)
      if c ~= "." then
        local f = freq(triad[tonumber(c)])
        tone(b, {wave="square", at=at, len=step*1.2, f0=f, vol=s.arp_vol, decay=9, duty=0.125})
        -- a quieter echo, three steps later
        tone(b, {wave="square", at=at+3*step, len=step, f0=f, vol=s.arp_vol*0.35, decay=9, duty=0.125})
      end
      c = s.drums:sub(k+1,k+1)
      if c == "k" then
        tone(b, {wave="triangle", at=at, len=0.14, f0=170, f1=40, vol=0.6, decay=14})
      elseif c == "s" then
        tone(b, {wave="noise", at=at, len=0.14, f0=8000, f1=4000, vol=0.26, decay=20})
      elseif c == "h" then
        tone(b, {wave="noise", at=at, len=0.04, f0=20000, vol=0.1, decay=60})
      end
    end
  end
  local tokens = {}
  for token in s.lead:gmatch("%S+") do
    tokens[#tokens+1] = token
  end
  for i,token in ipairs(tokens) do
    local name, octave = token:match("^(%u#?)(%d)$")
    if name then
      local len = 1
      while tokens[i+len] == "-" do
        len = len+1
      end
      local at = (s.lead_bar-1)*bar+(i-1)*2*step
      local f = freq(12*(octave+1)+semitone[name])
      tone(b, {wave="square", at=at, len=len*2*step*0.95, f0=f, vol=0.17, decay=1.2, duty=0.25, vibrato=0.006})
      tone(b, {wave="square", at=at+3*step, len=len*2*step*0.95, f0=f, vol=0.05, decay=1.2, duty=0.25})
    end
  end
  return to_sound_data(b, 0.85)
end

-- playback ------------------------------------------------------------------

-- calls add(name, sound data, is it a song) for every sound
function audio.synthesize(add)
  for name,e in pairs(effects) do
    local len = 0
    for _,o in ipairs(e) do
      len = max(len, (o.at or 0)+o.len)
    end
    local b = new_buffer(len+0.01)
    for _,o in ipairs(e) do
      tone(b, o)
    end
    add(name, to_sound_data(b, e.peak))
  end
  -- the first one to be heard comes first
  for _,name in ipairs({"menu", "battle", "tense"}) do
    add(name, render_song(songs[name]), true)
  end
end

local function add(name, data, song)
  if song then
    audio.data["music_"..name] = data
    local source = love.audio.newSource(data)
    source:setLooping(true)
    audio.music[name] = {source=source, level=0}
  else
    audio.data[name] = data
    audio.pool[name] = {love.audio.newSource(data)}
  end
end

-- on phones it takes seconds (LÖVE has no Lua compiler there): it is done in the
-- background, and sounds are heard as soon as they are ready
local worker = [[
require("love.sound")
require("love.math")
require("audio")
audio.synthesize(function(...) love.thread.getChannel("audio"):push({...}) end)
]]

function audio.init()
  audio.data, audio.pool, audio.last, audio.music = {}, {}, {}, {}
  if touch.enabled then
    audio.thread = love.thread.newThread(worker)
    audio.thread:start()
  else
    audio.synthesize(add)
  end
  local saved = love.filesystem.read(audio.settings_file) or ""
  audio.music_on = not saved:find("music off")
  audio.sound_on = not saved:find("sound off")
  audio.ready = true
end

-- pan goes from -1 (left) to 1 (right)
function audio.play(name, volume, pan, steady)
  if not audio.ready or not audio.sound_on or not audio.pool[name] then
    return
  end
  local now = love.timer.getTime()
  if audio.last[name] and now-audio.last[name] < 0.035 then
    return
  end
  audio.last[name] = now
  local pool = audio.pool[name]
  local source = nil
  for _,s in ipairs(pool) do
    if not s:isPlaying() then
      source = s
      break
    end
  end
  if source == nil then
    if #pool >= 6 then
      return
    end
    source = pool[1]:clone()
    pool[#pool+1] = source
  end
  pan = pan or 0
  source:setRelative(true)
  source:setPosition(pan, 0, -math.sqrt(1-pan*pan))
  source:setVolume(audio.sound_volume*(volume or 1))
  source:setPitch(steady and 1 or 0.94+0.12*love.math.random())
  source:play()
end

-- an effect in the world: panned, and quieter far from the view center
function audio.play_at(name, pos, volume)
  if not audio.ready or game == nil then
    return
  end
  signal.after(pos, function() audio.play_near(name, pos, volume) end)
end

function audio.play_near(name, pos, volume)
  local d = (pos-game:camera())*game.scale
  local far = d:mod()/screen.w
  audio.play(name, (volume or 1)/(1+2*far*far), max(-0.8, min(0.8, d.x/screen.w)))
end

-- interface sounds always have the same pitch
function audio.ui(name)
  audio.play(name, 1, 0, true)
end

function audio.wanted_song()
  if in_game ~= status.game then
    return "menu", 1
  elseif game.gameover then
    return nil, 0
  end
  return game.mission and game.mission.music or "battle", game.in_pause and 0.35 or 1
end

function audio.suspend(on)
  audio.suspended = on
  if on then
    love.audio.pause()
  end
end

function audio.update(dt)
  if not audio.ready or audio.suspended then
    return
  end
  local made = audio.thread and love.thread.getChannel("audio"):pop()
  if made then
    add(made[1], made[2], made[3])
  end
  local song, level = audio.wanted_song()
  for name,m in pairs(audio.music) do
    local goal = (audio.music_on and name == song) and level or 0
    local step = min(dt, 0.05)*1.6
    m.level = m.level < goal and min(goal, m.level+step) or max(goal, m.level-step)
    m.source:setVolume(m.level*audio.music_volume)
    if m.level > 0 and not m.source:isPlaying() then
      m.source:play()
    elseif m.level == 0 and m.source:isPlaying() then
      m.source:stop()
    end
  end
end

function audio.save()
  love.filesystem.write(audio.settings_file, "music "..(audio.music_on and "on" or "off").."\nsound "..(audio.sound_on and "on" or "off").."\n")
end

function audio.toggle_music()
  audio.music_on = not audio.music_on
  audio.save()
end

function audio.toggle_sound()
  audio.sound_on = not audio.sound_on
  audio.save()
  audio.ui("select")
end
