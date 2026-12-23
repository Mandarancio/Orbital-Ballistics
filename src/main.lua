
require("utils")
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
  cy = 0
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


function love.load()
  math.randomseed( os.time() )
  love.window.setTitle( "Orbital Ballistics" )

  screen.w = love.graphics.getWidth()
  screen.h = love.graphics.getHeight()
  screen.cx = screen.w/2
  screen.cy = screen.h/2
  menu = Menu.new()
  love.filesystem.setIdentity("orbital-ballistics")
  difficulty.load()
  campaign.load()
  audio.init()
  help = Help.new({{"ESC", "Pause game"}, {"TAB","Change planet"}, {"I", "Zoom In"}, {"O", "Zoom Out"}, {"1-4", "Select weapon"}, {"R", "Toggle retro shader"}, {"M/S", "Toggle music / sounds"}})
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

function love.mousepressed(x, y, button, isTouch)
  x, y = crt.unwarp(x, y)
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

function love.mousemoved(x, y, dx, dy)
  x, y = crt.unwarp(x, y)
  if in_game == status.game then
    game:mousemoved(x,y)
  end
end

function love.mousereleased(x, y, button, isTouch)
  x, y = crt.unwarp(x, y)
  if in_game == status.game then
    game:mousereleased(x,y, button)
  end
end

function love.keypressed(key, scancode, isrepeat)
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
