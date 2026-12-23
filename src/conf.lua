function love.conf(t)
  t.identity = "orbital-ballistics"
  t.version = "11.5"
  t.window.title = "Orbital Ballistics"
  t.window.icon = "assets/icon.png"
  t.window.width = 800
  t.window.height = 600
  t.modules.joystick = false
  t.modules.physics = false
  t.modules.touch = false
  t.modules.video = false
end
