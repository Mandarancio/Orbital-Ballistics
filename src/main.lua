
require("utils")
require("touch")
require("game")
require("menu")
require("enum")
require("help")
require("crt")
require("stars")
require("fx")
require("campaign")
require("audio")

screen ={
  w=0,
  h=0,
  cx = 0,
  cy = 0,
  scale = 1,  -- pixels per unit, not 1 only in touch mode
  ox = 0,     -- top left corner of the menus, which have a fixed size
  oy = 0,
  left = 0,   -- free borders, for the camera hole of a phone
  right = 0
}

status = enum({"menu", "game", "help", "campaign"})
bigFont = love.graphics.newFont("assets/whitrabt.ttf",18)
smallFont = love.graphics.newFont("assets/whitrabt.ttf",16)
smallFont:setLineHeight(1.3)
game = nil
help = nil
menu = nil
in_game = status.menu
local last_screen = nil

function shallowcopy(orig)
    local orig_type = type(orig)
    local copy
    if orig_type == 'table' then
        copy = {}
        for orig_key, orig_value in pairs(orig) do
            copy[orig_key] = orig_value
        end
    else -- number, string, boolean, etc
        copy = orig
    end
    return copy
end


function screen.setup()
  local w, h = love.graphics.getDimensions()
  if touch.enabled then
    local x, y, sw, sh = love.window.getSafeArea()
    screen.scale = math.min(sw/1066, sh/600)
    screen.left = x/screen.scale
    screen.right = (w-x-sw)/screen.scale
    screen.ox = (x+sw/2)/screen.scale-533
    screen.oy = (y+sh/2)/screen.scale-300
    bigFont = love.graphics.newFont("assets/whitrabt.ttf", 24, "normal", screen.scale)
    smallFont = love.graphics.newFont("assets/whitrabt.ttf", 20, "normal", screen.scale)
    smallFont:setLineHeight(1.3)
    campaign.touch_layout()
    tech.touch_layout()
  end
  screen.w = w/screen.scale
  screen.h = h/screen.scale
  screen.cx = screen.w/2
  screen.cy = screen.h/2
end

function love.load(args)
  math.randomseed( os.time() )
  love.window.setTitle( "Orbital Ballistics" )

  touch.init(args)
  screen.setup()
  menu = Menu.new()
  love.filesystem.setIdentity("orbital-ballistics")
  difficulty.load()
  campaign.load()
  audio.init()
  help = Help.new(touch.enabled and Help.touch or {{"ESC", "Pause game"}, {"TAB","Change planet"}, {"I", "Zoom In"}, {"O", "Zoom Out"}, {"1-4", "Select weapon"}, {"R", "Toggle retro shader"}, {"M/S", "Toggle music / sounds"}})
--  game = Game.new("Player",2,3,true)
end



function love.draw()
  crt.begin()
  if in_game == status.game then
    game:draw()
  elseif in_game == status.menu then
    menu:draw()
  elseif in_game == status.help then
    help:draw()
  elseif in_game == status.campaign then
    campaign:draw()
  end
  fx.reset_pen()
  crt.begin_text()
  if in_game == status.game then
    game:draw_text()
  elseif in_game == status.menu then
    menu:draw_text()
  elseif in_game == status.help then
    help:draw_text()
  elseif in_game == status.campaign then
    campaign:draw_text()
  end
  fx.draw_transition()
  crt.finish()
end

function love.update(dt)
  crt.update(dt)
  audio.update(dt)
  if in_game ~= last_screen then
    last_screen = in_game
    fx.start_transition()
  end
  fx.update_transition(dt)
  if in_game == status.game then
    game:update(dt)
  elseif in_game == status.menu then
    menu:update(dt)
  elseif in_game == status.campaign then
    campaign:update(dt)
  end
end

-- another screen or window: phones that fold or turn around
function love.resize()
  screen.setup()
end

-- an app in the background neither plays nor sounds
function love.focus(focused)
  if touch.enabled then
    audio.suspend(not focused)
    touch.reset()
    if not focused and in_game == status.game and not game.gameover then
      game.in_pause = true
      game.player.launching.status = false
    end
  end
end

-- from window pixels to the flat picture
local function to_picture(x, y)
  return crt.unwarp(x/screen.scale, y/screen.scale)
end

function screen_pressed(x, y, button)
  if in_game == status.game then
    game:mousepressed(x, y, button)
  elseif in_game == status.menu then
    menu:mousepressed(x, y, button)
  elseif in_game == status.help then
    help:mousepressed(x, y, button)
  elseif in_game == status.campaign then
    campaign:mousepressed(x, y, button)
  end
end

function screen_moved(x, y)
  if in_game == status.game then
    game:mousemoved(x,y)
  elseif in_game == status.campaign then
    campaign:mousemoved(x, y)
  end
end

function screen_released(x, y, button)
  if in_game == status.game then
    game:mousereleased(x,y, button)
  elseif in_game == status.campaign then
    campaign:mousereleased(x, y, button)
  end
end

-- LÖVE also reports the first finger as a mouse: in touch mode fingers come from
-- the touch callbacks, and a real mouse counts as a finger
function love.mousepressed(x, y, button, isTouch)
  x, y = to_picture(x, y)
  if not touch.enabled then
    screen_pressed(x, y, button)
  elseif not isTouch and button == 1 then
    touch.pressed("mouse", x, y)
  end
end

function love.mousemoved(x, y, dx, dy, isTouch)
  x, y = to_picture(x, y)
  if not touch.enabled then
    screen_moved(x, y)
  elseif not isTouch then
    touch.moved("mouse", x, y)
  end
end

function love.mousereleased(x, y, button, isTouch)
  x, y = to_picture(x, y)
  if not touch.enabled then
    screen_released(x, y, button)
  elseif not isTouch and button == 1 then
    touch.released("mouse", x, y)
  end
end

function love.touchpressed(id, x, y)
  if touch.enabled then
    touch.pressed(id, to_picture(x, y))
  end
end

function love.touchmoved(id, x, y)
  if touch.enabled then
    touch.moved(id, to_picture(x, y))
  end
end

function love.touchreleased(id, x, y)
  if touch.enabled then
    touch.released(id, to_picture(x, y))
  end
end

function love.keypressed(key, scancode, isrepeat)
  -- the back button of Android
  if key == 'appback' then
    if in_game == status.menu then
      love.event.quit()
      return
    end
    key = 'escape'
  end
  if key == 'r' then
    crt.toggle()
    return
  elseif key == 'm' then
    audio.toggle_music()
    return
  elseif key == 's' then
    audio.toggle_sound()
    return
  end
  if in_game == status.game then
    game:keypressed(key)
  elseif in_game == status.menu then
    menu:keypressed(key)
  elseif in_game == status.help then
    help:keypressed(key)
  elseif in_game == status.campaign then
    campaign:keypressed(key)
  end
end

function love.keyreleased(key)
end
