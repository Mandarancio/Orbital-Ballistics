function love.conf(t)
  t.identity = "orbital-ballistics"
  t.version = "11.5"
  t.window.title = "Orbital Ballistics"
  t.window.icon = "assets/icon.png"
  t.window.width = 800
  t.window.height = 600
  t.modules.joystick = false
  t.modules.physics = false
  t.modules.video = false
  t.accelerometerjoystick = false
  if love._os == "Android" or love._os == "iOS" then
    t.window.fullscreen = true
    -- sizes in pixels, screen.setup does the scaling
    t.window.usedpiscale = false
  end
end
