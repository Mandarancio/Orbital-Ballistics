Help = {}
Help.__index = Help

function Help.new(help)
  local m = {}
  setmetatable(m,Help)
  m.help = help
  m.active = false
  m.fh = bigFont:getHeight()
  m.fw = bigFont:getWidth("< ESC")
  m.x = 20
  m.y = 20
  m.bg =love.graphics.newImage("assets/bg_tail.png")
  m.bg:setWrap("repeat", "repeat")
  m.quad = love.graphics.newQuad(-8*screen.w, -8*screen.h, 16*screen.w,16*screen.h, m.bg:getWidth(), m.bg:getHeight())

  return m
end

function Help:update(dt)
end

function Help:draw()
  love.graphics.setColor(0, 0, 0, 1)
  love.graphics.rectangle('fill', 0, 0,screen.w, screen.h)
  love.graphics.setColor(0.3, 0.6, 0.3, 1)
  love.graphics.draw(self.bg,self.quad,-screen.w*8,-screen.h*8)
  stars.draw()
end

Help.touch = {{"Drag", "Aim from your planet, let go to fire"}, {"Two fingers", "Zoom, also gives up a shot"}, {"+ and -", "Zoom"},
  {"Buttons left", "Select weapon"}, {"NEXT", "Change planet, or tap on it"}, {"II", "Pause"}}

-- options that have keys on a computer
local options = {
  {name="Music", on=function() return audio.music_on end, toggle=function() audio.toggle_music() end},
  {name="Sounds", on=function() return audio.sound_on end, toggle=function() audio.toggle_sound() end},
  {name="Retro screen", on=function() return crt.enabled end, toggle=function() crt.toggle() end}
}

local function option_rect(i)
  return {x=screen.ox+60+(i-1)*322, y=screen.oy+470, w=302, h=84}
end

local function back_rect()
  return {x=screen.ox+860, y=screen.oy+24, w=170, h=60}
end

function Help:draw_touch()
  local g = love.graphics
  touch.draw_button(back_rect(), "BACK")
  g.setFont(bigFont)
  g.setColor(0, 1, 0, 1)
  g.print("HELP AND OPTIONS", screen.ox+60, screen.oy+42)
  for i,h in ipairs(self.help) do
    local y = screen.oy+120+(i-1)*52
    g.setColor(0.4, 1, 0.4, 1)
    g.print(h[1], screen.ox+60, y)
    g.setColor(0.8, 0.95, 0.8, 1)
    g.print(h[2], screen.ox+290, y)
  end
  for i,o in ipairs(options) do
    touch.draw_button(option_rect(i), o.name..(o.on() and ": on" or ": off"), o.on() and "on" or nil)
  end
end

function Help:draw_text()
  if touch.enabled then
    self:draw_touch()
    return
  end
  love.graphics.setFont(bigFont)
  love.graphics.setColor(0, 1, 0, 1)
  local fh = bigFont:getHeight()
  love.graphics.print("< ESC", 30,30)
  love.graphics.rectangle("line", 20, 20, self.fw+20, fh+20)
  local y = (screen.h/2-(fh*#self.help))
  for i=1,#self.help do
    love.graphics.print(self.help[i][1], 100, y+fh/2)
    love.graphics.print(":", 140, y+fh/2)
    love.graphics.print(self.help[i][2], 160, y+fh/2)

    y = y+3*fh
  end
end

function Help:keypressed(key)
  if key == 'escape' then
    self.active = false
    audio.ui("back")
    in_game = status.menu
  end
end

function Help:mousepressed(x,y, button)
  if button~=1 then
    return
  end
  if touch.enabled then
    for i,o in ipairs(options) do
      if touch.inside(option_rect(i), x, y) then
        o.toggle()
        audio.ui("move")
      end
    end
    if touch.inside(back_rect(), x, y) then
      self:keypressed('escape')
    end
    return
  end
  if x >= self.x and x <= self.x + self.fw + 20 then
    if y >= self.y and y <= self.y + self.fh + 20 then
      self.active = false
      audio.ui("back")
      in_game = status.menu
    end
  end
end