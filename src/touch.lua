-- Touch screens (Android): on by itself there, or with "--touch" on a computer
-- to try it with the mouse. The picture is laid out on at least 1066x600 units,
-- scaled to the screen (see screen.setup in main.lua), so that a finger always
-- has something large enough to hit.
--
-- One finger is the mouse of the other screens. In a battle two fingers zoom,
-- and give up the shot that the first one was aiming.
touch = {}
touch.enabled = false
touch.full = 220        -- distance of the finger from the planet for full power
touch.first = nil       -- id of the finger that acts as the mouse
touch.second = nil
touch.points = {}       -- where each finger is
touch.pinch = nil

function touch.init(args)
  local os = love.system.getOS()
  touch.enabled = os == "Android" or os == "iOS"
  for _,a in ipairs(args or {}) do
    touch.enabled = touch.enabled or a == "--touch"
  end
end

-- the system took the fingers away, and doesn't say when they are lifted
function touch.reset()
  touch.points = {}
  touch.first, touch.second, touch.pinch = nil, nil, nil
  if game then
    game.held = nil
  end
end

-- texts that name a key
function touch.text(s)
  if not touch.enabled then
    return s
  end
  return (s:gsub(" %(T%)", ""):gsub("TAB switches", "NEXT switches"))
end

function touch.inside(r, x, y)
  return x >= r.x and x <= r.x+r.w and y >= r.y and y <= r.y+r.h
end

-- style: "on", "off" (not available), or nil
function touch.draw_button(b, s, style)
  local g = love.graphics
  local font = b.big and bigFont or smallFont
  local r, gr, bl = 0.45, 0.8, 0.45
  if style == "on" then
    r, gr, bl = 0.6, 1, 0.6
  elseif style == "off" then
    r, gr, bl = 0.6, 0.25, 0.25
  end
  g.setColor(0, style == "on" and 0.35 or 0.1, 0, 0.45)
  g.rectangle('fill', b.x, b.y, b.w, b.h)
  g.setColor(r, gr, bl, 1)
  g.setLineWidth(style == "on" and 3 or 1.5)
  g.rectangle('line', b.x, b.y, b.w, b.h)
  g.setLineWidth(1)
  g.setFont(font)
  g.print(s, b.x+(b.w-font:getWidth(s))/2, b.y+(b.h-font:getHeight())/2)
end

local function distance()
  local a, b = touch.points[touch.first], touch.points[touch.second]
  return math.max(20, math.sqrt((a.x-b.x)^2+(a.y-b.y)^2))
end

local function battle()
  return in_game == status.game and not game.in_pause and not game.gameover
end

function touch.pressed(id, x, y)
  touch.points[id] = {x=x, y=y}
  if touch.first == nil then
    touch.first = id
    touch.start = {x=x, y=y, t=love.timer.getTime()}
    screen_pressed(x, y, 1)
  elseif battle() and game:press_button(x, y) then
    return
  elseif touch.second == nil and touch.points[touch.first] and battle() then
    touch.second = id
    game.player.launching.status = false
    game.held = nil
    touch.pinch = {d=distance(), scale=game.target_scale}
  end
end

function touch.moved(id, x, y)
  local p = touch.points[id]
  if p == nil then
    return
  end
  p.x, p.y = x, y
  if touch.second then
    if touch.pinch and battle() and (id == touch.first or id == touch.second) then
      game:zoom(touch.pinch.scale*distance()/touch.pinch.d)
    end
  elseif id == touch.first then
    screen_moved(x, y)
  end
end

function touch.released(id, x, y)
  touch.points[id] = nil
  if game then
    game.held = nil
  end
  if id == touch.first then
    -- a short tap is no shot
    local s = touch.start
    if in_game == status.game and love.timer.getTime()-s.t < 0.15 and math.abs(x-s.x)+math.abs(y-s.y) < 15 then
      game.player.launching.status = false
    end
    screen_released(x, y, 1)
  end
  if id == touch.first or id == touch.second then
    -- the finger left after a zoom does nothing until it is lifted too
    touch.pinch = nil
    if next(touch.points) == nil then
      touch.first, touch.second = nil, nil
    elseif touch.second == nil then
      touch.first = nil
    end
  end
end
