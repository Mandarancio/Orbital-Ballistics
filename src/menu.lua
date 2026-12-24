require("vec2d")
require("bodies")
require("phys")

Menu = {}
Menu.__index = Menu

function Menu.new()
  local N = 100
  local m = {}
  setmetatable(m,Menu)
  m.logo = love.graphics.newImage("assets/logo_nobg.png")
  m.selected = 1
  m.items = {'Campaign', 'Skirmish: Planets', 'Skirmish: Solar', 'Difficulty', 'Commands', 'Quit'}
  m.y = 235
  m.step = 54
  m.rh = 40
  m.bodies = {}
  m.G = 1e-11
  m.r = Vec2D.null()
  for i=1, N do
    local p = Vec2D.rand(200)
    m.bodies[i] = {p, -0.1*math.random()*p/p:mod(), math.random()*1e9}
    m.r = m.r + p
  end
  m.r = m.r / #m.bodies
  m.bg =love.graphics.newImage("assets/bg_tail.png")
  m.bg:setWrap("repeat", "repeat")
  m.quad = love.graphics.newQuad(-8*screen.w, -8*screen.h, 16*screen.w,16*screen.h, m.bg:getWidth(), m.bg:getHeight())

  return m
end

function Menu:update(dt)
--  r = Vec2D.null()
--  G = self.G
--  for i, b1 in pairs(self.bodies) do
--    x1 = b1[1]
--    v1 = b1[2]
--    m1 = b1[3]
--    for j=i+1, #self.bodies do
--      b2 = self.bodies[j]
--      x2 = b2[1]
--      v2 = b2[2]
--      m2 = b2[3]
--      d = x1 - x2
--      F = G*m1*m2*d/(d:mod()^3)
--      a12 = F/m1
--      a21 = F/(-m2)
--      v1 = v1 + a12 * dt
--      v2 = v2 + a21 * dt
--      x1 = x1 + v1 * dt
--      x2 = x2 + v2 * dt 
--      b2[1] = x2
--      b2[2] = v2
--    end
--    b1[1] = x1
--    b1[2] = v1
--    r = r + x1
--  end
--  self.r = r / #self.bodies
end

function Menu:draw()
  love.graphics.setColor(0, 0, 0, 1)
  love.graphics.rectangle('fill', 0, 0,screen.w, screen.h)
  love.graphics.setColor(0.3, 0.6, 0.3, 1)

  love.graphics.draw(self.bg,self.quad,-screen.w*8,-screen.h*8)
  stars.draw()

  local cx = screen.w / 2 - self.r.x
  local cy = screen.h / 2 + 50 - self.r.y
  love.graphics.push()
  love.graphics.translate(cx, cy)
  love.graphics.setColor(1,1,1,0.9)
  -- for _, b in pairs(self.bodies) do
  --   love.graphics.points(b[1].x, b[1].y)
  -- end
  love.graphics.pop()
end

-- touch: two columns of large buttons
function Menu:rect(i)
  if touch.enabled then
    return screen.cx+((i-1)%2 == 0 and -430 or 10), screen.oy+240+math.floor((i-1)/2)*104, 420, 84
  end
  return screen.cx-150, self.y+(i-1)*self.step, 300, self.rh
end

function Menu:draw_text()
  -- here and not in draw: the pixelation would make it hard to read
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.draw(self.logo, screen.cx-400, screen.oy)
  love.graphics.setColor(0, 1, 0, 1)
  love.graphics.setFont(bigFont)
  local fh = bigFont:getHeight()
  for i=1,#self.items do
    local x, y, rw, rh = self:rect(i)
    if i == self.selected then
      -- pulsing brackets around the selected item
      local pulse = 0.5+0.5*math.sin(crt.time*5)
      local d = 6+4*pulse
      local x0, y0, x1, y1 = x-d, y-d, x+rw+d, y+rh+d
      love.graphics.setColor(0, 0.6+0.4*pulse, 0, 0.15)
      love.graphics.rectangle('fill', x, y, rw, rh)
      love.graphics.setColor(0, 1, 0, 0.5+0.5*pulse)
      love.graphics.setLineWidth(2)
      love.graphics.line(x0, y0+12, x0, y0, x0+12, y0)
      love.graphics.line(x1-12, y0, x1, y0, x1, y0+12)
      love.graphics.line(x0, y1-12, x0, y1, x0+12, y1)
      love.graphics.line(x1-12, y1, x1, y1, x1, y1-12)
      love.graphics.setLineWidth(1)
      love.graphics.setColor(0.3*pulse, 1, 0.3*pulse, 1)
    else
      love.graphics.setColor(1, 1, 1, 1)
    end

    local string = self.items[i]
    if string == 'Difficulty' then
      string = '< Difficulty: '..difficulty.get().name..' >'
    elseif string == 'Commands' and touch.enabled then
      string = 'Help and options'
    end
    local fw = bigFont:getWidth(string)
    love.graphics.rectangle('line', x, y, rw, rh)
    love.graphics.print(string, x+rw/2-fw/2, y+rh/2-fh/2)
  end
end

function Menu:exec(value)
  audio.ui("select")
  if value == 4 then
    difficulty.change(1)
  elseif value == 1 then
    campaign.enter()
  elseif value == 2 then
    game =  Game.new("Player",2,3,true, false)
    in_game= status.game
  elseif value == 3 then
    game = Game.new("Player",4,4,true, true)
    in_game = status.game
  elseif value == 5 then
    in_game = status.help
  elseif value == 6 then
    love.event.quit()
  end
end

function Menu:mousepressed(x,y, button)
  if button~=1 then
    return
  end
  for i=1,#self.items do
    local rx, ry, rw, rh = self:rect(i)
    if x>=rx and x<=rx+rw and y>=ry and y<=ry+rh then
      self.selected = i
      self:exec(i)
      return
    end
  end
end

function Menu:keypressed(key)
  local N = #self.items
  if key == 'down' then
    self.selected = (self.selected % N)+ 1
    audio.ui("move")
  elseif key == 'up' then
    self.selected = ((self.selected - 2)% N) + 1 
    audio.ui("move")
  elseif (key == 'left' or key == 'right') and self.items[self.selected] == 'Difficulty' then
    difficulty.change(key == 'left' and -1 or 1)
    audio.ui("move")
  elseif key == 'return' then
    self:exec(self.selected)
  end
end
