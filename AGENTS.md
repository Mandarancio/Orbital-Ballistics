# AGENTS.md

LÖVE2D game ("Planetary Ballistic" / window title "Orbital Ballistics"): a planetary shooter where two sides launch rockets at each other's moons/planets in an N-body gravitational system. Pure Lua, single flat directory, no framework, no dependencies, no build step, no test suite, no linter config, no CI.

## Running

```sh
love .          # run from repo root (LÖVE 11.5 is installed at /usr/bin/love)
```

There is no build/test/lint tooling. To release, zip the directory and rename it `<name>.love` (per README).

There is no automated test path, but headless visual verification works: `SDL_AUDIODRIVER=dummy timeout N xvfb-run -a love .` for smoke runs (`XIO: fatal IO error` noise is benign), and for screenshots start a fixed-display `Xvfb :77`, run the game with `DISPLAY=:77`, then capture with ImageMagick `import -window root -display :77 out.png`. Do NOT use `love.graphics.captureScreenshot` — it segfaults under this mesa/xvfb stack. A harness dir with symlinked assets (`bg_tail.png`, `logo_nobg.png`, `whitrabt.ttf`) plus a `main.lua` that sets `package.path` and `dofile`s the repo's `main.lua` can drive screens (e.g. `menu:exec(2)` for a skirmish, `campaign.start(i)` for a mission) and quit on a timer. Set `XDG_DATA_HOME` to a temporary directory in such runs: winning a mission writes the player's save file.

## Architecture

Entry point is `main.lua`, which defines LÖVE's global callbacks (`love.load`, `love.draw`, `love.update`, `love.keypressed`, `love.mousepressed/mousemoved/mousereleased`) and dispatches them to one of four screen objects, chosen by the global `in_game` via the `status` enum (`menu`, `game`, `help`, `campaign`):

- `menu.lua` — `Menu` screen; `Game.new(...)` is called from `Menu:exec` with hardcoded configs (2v3 planetary, 4v4 solar).
- `game.lua` — `Game`; owns the `Phys` universe and the human `Player` + `PlayerAI`, handles input, camera (scale/translate), HUD, pause/game-over.
- `campaign.lua` — `campaign` global: story pages, mission data (`campaign.missions` plus `campaign.endings.obey/refuse` for the last two, format documented at the top of the file), saved progress (`empire.txt` in the LÖVE save directory; `progress.txt` belongs to an older campaign), rating, and the campaign screens (`campaign.view`: list, story, choice, tech). Always go through `campaign.list()` for the missions of the current path. `campaign.enter()` opens the screen and shows any story page that is due. `campaign.start(i)` passes the mission to `Game.new`; `Game:mission_system` builds its bodies and `Game:check_end` applies its goal.
- `tech.lua` — `tech` global: technology tree, weapon loadout and their screen. `tech.apply(player)` runs at mission start: weapon technologies extend the loadout, the others set up each planet (`apply`). Skirmish doesn't use it.
- `audio.lua` — `audio` global: all sounds are synthesized in `audio.init()` (no asset files): effects from the `effects` table, music loops from the note patterns in `songs`. `audio.play_at(name, pos)` for world effects (panned, fades with distance), `audio.ui(name)` for interface sounds. `audio.update` crossfades to the song returned by `audio.wanted_song()`. Everything is a no-op until `init`, so headless simulations can ignore it. `m`/`s` toggle music/effects (saved in `audio.txt`).
- `help.lua` — `Help`; static key list passed from `main.lua`'s `love.load`.

Core modules:

- `phys.lua` — `Phys`: gravity integration (`Phys:update`, semi-implicit Euler: position uses the new speed, or orbits slowly grow), collision dispatch (`Phys:collision_manager`), temporary gravity wells (`universe.wells`, they pull only rockets and debris), and shot prediction: `Phys:forecast` computes the future of the heavy bodies, `Phys:try_shot` (AI) and `Phys:trace` (aiming preview, radar) fly a shot through it.
- `bodies.lua` — all entity types in one file, each a metatable class: `Body` (planet/moon), `Rocket`, `DeadPlanet`, `Debris`, `Star`. Includes launch mechanics and the polygon-crater deformation on impact.
- `player.lua` — `Player` (human) and `PlayerAI` (searches a launch vector by simulating shots under gravity, then adds aim error; error, firing interval and weapons come from its `config`).
- `swarm.lua` — `Swarm`: satellites guarding a planet (`body.swarm`), updated by `Game:update`. They are not in `universe.bodies`: they see rockets, but gravity and collisions never see them.
- `defence.lua` — `Defence`: laser interceptor, repair crews and decoys, as optional fields of a `Body` (`laser`, `repair`, `decoys`), for both sides.
- `signal.lua` — `signal` global: light delay, active in missions with a `signal` speed (`signal.speed` nil otherwise). The simulation is untouched: `signal.record()` keeps the last seconds of every object and `signal.draw` swaps the past state in while drawing. The observer is the camera. Anything new that shows the player something about a distant object must go through it, or it leaks the present: `signal.position(b)` for where it appears, `signal.after(pos, f)` for events (sounds, score, shake), `signal.confirmed(b)` for a death that has been seen; new visible state of a `Body` belongs in `signal.snapshot`.
- `grid.lua` — `grid` global: battlefield grid in world space, bent by bodies and wells, with ripples from explosions. Cosmetic; depth follows the log of the mass because moons are too light to show.
- `vec2d.lua` — `Vec2D` vector class with `+ - * /` metamethods.
- `geotest.lua` — point-in-polygon helper used by `Body:contains`.
- `enum.lua` — tiny enum factory (`objects[name]`, `objects[id]`, dual-keyed).
- `utils.lua` — currently only a `keyhelper` table and a commented-out old system generator. All of it is dead-ish code.
- `crt.lua` — `crt` global: optional retro look. `crt.begin()`/`crt.finish()` wrap the world render in `main.lua`: the scene renders to a low-res canvas (nearest-neighbor upscale = pixelation), then a GLSL shader adds barrel distortion (`distortion` uniform, black bezel outside the curved screen), scanlines, a strong vignette (`vignette`), flicker and color quantization on the final blit. Toggle with `r` (`crt.toggle`, default on). Because the canvas rasterizes text at ⅓ size (illegible), every screen splits rendering in two: `draw()` (world/background, inside the pixelation canvas) and `draw_text()` (HUD, menus, overlays). `main.lua` calls `crt.begin()` → `draw()` → `crt.begin_text()` → `draw_text()` → `crt.finish()`: `begin_text()` switches to a full-resolution transparent text canvas, and `finish()` composites both canvases in one shader blit (text over world via the `text_tex` uniform), so text gets the same barrel distortion, scanlines, vignette and quantization as the world. Keep all text in `draw_text`. `finish()` first builds a glow texture (`render_glow`: bright-pass, then a two-pass blur at canvas resolution) that the final shader adds as a phosphor halo; the threshold keeps the dim grid and starfield from blooming.
- `stars.lua` — `stars` global: procedural starfield shader (`stars.draw()`, additive blend, called right after the bg quad in each screen's `draw()`). Hash-based cell grid; `screen_coords` inside the pixelation canvas are canvas pixels (LÖVE passes `gl_FragCoord`), so cell/size constants are in canvas pixels. Time comes from `os.clock()`; lazy `stars.init()` on first draw.
- `fx.lua` — `fx` global: cosmetic effects (shock rings, line shards, camera shake, screen-change wipe) and drawing helpers. Entities spawn effects from `launch`/`impact`/`remove`; physics never reads them. Use `love.math.random` for anything visual so the gameplay `math.random` stream is untouched. Call `fx.pen(scale)` before drawing lines in the world: it keeps them one canvas pixel wide at any zoom. Effects are functions of their age (`fx.draw_item`), so that each observer can see them at its own time. `fx.time` stops while paused; `crt.time` never stops.
- `main.lua` also defines `screen` (window size/center), `bigFont`/`smallFont` (from `whitrabt.ttf`), `shallowcopy`, and the globals `game`, `menu`, `help`, `in_game`, `status`.

## Conventions

- **OOP style**: plain tables + `setmetatable`. Every class is `X = {}; X.__index = X` at file scope. Constructors are named inconsistently on purpose of history: `X.new(...)`, `X.n(...)`, and `Body.create(...)` — follow the local convention when adding a class or method.
- **Everything is global.** Modules communicate through globals, not returns: `universe`, `in_game`, `status`, `screen`, `game`, `max_rocket_speed`. New state that crosses files should follow this pattern rather than introducing a module-return idiom.
- **Load order is manual.** There is no `conf.lua`; each file `require`s what it needs and `main.lua`'s require chain (`utils, game, menu, enum, help, crt, stars, fx, campaign, audio`) pulls in the rest (`game.lua` requires `player, phys, bodies, vec2d, fx, swarm, grid, tech`; `bodies.lua` requires `geotest, fx, swarm, audio, defence`; `fx.lua` requires `signal`). If you add a file, you must require it somewhere in that chain — top-level code in later-loaded files sees globals defined earlier (e.g. `screen` is used inside `Game.new`/`Menu.new` but only set in `love.load`).
- **Entity duck-typing by metatable.** `phys.lua` and `bodies.lua` branch on `getmetatable(obj)` (`Body`, `DeadPlanet`, `Rocket`, `Debris`, `Star`). Any new entity type needs matching branches in `Phys:collision_manager` and implementations of at least: `itinerary(old, dt)`, `draw`, `impact`, `remove`, `contains` (`target` is only ever called on `Rocket`s).
- **Lifecycle**: `Phys:update` collects `to_remove`/`to_add` lists; `to_remove[i]:remove()` is called and may *return* replacement objects (a destroyed `Body` returns a `DeadPlanet`; a `Rocket` returns a burst of `Debris`; a `DeadPlanet` returns `{}` — it must never resurrect itself). Never delete a body directly — set `to_remove`/`self.to_remove = true`.
- **Collision model** (`Phys:collision_manager`): pairs are visited twice ((i,j) and (j,i)), so it starts with an `a.to_remove or b.to_remove` guard. Body+Body annihilate into two `DeadPlanet`s; overlapping `DeadPlanet`s *merge* (heavier survives, mass/momentum conserved, radius `sqrt(r1²+r2²)`, poly scaled, debris burst added); Body+DeadPlanet kills only the Body; rockets of the same owner ignore each other, as do debris; a rocket hitting a DeadPlanet with `solid` (mission scenery) only leaves a crater; any other overlap (Star involved, Rocket+DeadPlanet, …) marks both for removal, but stars are indestructible: `Star:remove` returns `{self}` with `to_remove` reset, so the star is re-added in the same update and only the other object is lost. (`DeadPlanet:remove` used to do the same, which caused overlap chaos — don't reintroduce that.)
- **Gravity source gate**: `Phys:update` only lets a body feel gravity from partners with `mass > 1` (`if b2.mass > 1`). So Rockets (`mass = 1e-2`) and Debris (`mass = 1`) never pull on anything — they're pulled by planets but don't perturb them. Don't "fix" this to full N-body; the asymmetry is deliberate.

## Gotchas (verified, easy to trip on)

- **Planet outlines don't rotate.** Craters are carved into `poly` in world orientation, so only the meridians drawn by `draw_globe` (bodies.lua) spin; they are interpolated between the 20 `poly` vertices.
- **The camera eases** (`Game:update_camera`): `cam_offset` decays to 0 after a planet change and `scale` chases `target_scale`. Use `Game:camera()` for the view center and `Game:aim(x,y)` for launch vectors, since the selected planet isn't always at the screen center. Call `Game:retarget()` after changing the selection.
- **`Vec2D.__mul` is overloaded**: vec*scalar → vector, scalar*vec → vector, vec*vec → dot product (number). Check which one you're doing.
- **Lifetimes and reloads are in ticks of 1/60 s** (`ticks_per_second` in bodies.lua): `Rocket.max_life`, `Debris.max_life` and the `reload_ticks` reload advance by `dt*ticks_per_second`, so they don't depend on frame rate.
- **`max_rocket_speed` is reassigned by `Game:generate_system` and `Game:mission_system`** (300 solar, 150 planetary); the initial value in bodies.lua doesn't apply in a running game.
- **`r`, `m` and `s` are handled in `main.lua`'s `love.keypressed`** before screen dispatch, so no screen ever receives them.
- **Coordinate spaces are mixed and a common bug source**:
  - screen → world for camera: `(x - screen.cx)/self.scale` (+ `Game:camera()`);
  - launch aim vector passed to `Body:launch` is the `Game:aim` screen offset divided by `self.scale`, i.e. *world* space (`launching.x/y` stay in screen pixels), and capped: `if m > max_rocket_speed then s = s*max_rocket_speed*1.5/m` (note the odd 1.5x overshoot, intentional-ish);
  - `draw_launch` divides by scale internally.
- **`Phys:forecast` runs every frame** while aiming and with radar: it is O(steps·bodies²) on plain numbers; don't use `Vec2D` in there. It ignores rockets and debris (`mass > 1` filter) except an optional target.
- **Mouse coordinates are unwarped** (`crt.unwarp` in `main.lua`) to match the barrel distortion, so screens receive picture coordinates. Keep it in sync with `curve()` in the shader.
- **Wrecks of central planets are `solid`** (mass > 1000): if a rocket could remove them, the gravity holding the system together would vanish and every planet would drift away.
- **Rocket references its origin** (`r.origin`) and `Rocket:draw` orients the sprite by its speed relative to `origin.speed` — if the origin planet is removed mid-flight, drawing still works but uses the planet's last speed. The trail itself uses stored world positions (`__itinerary`).
- **Win condition**: `Game:update` (via `Game:check_end`) ends the game when either `Player:points()` (average of body `points` weighted by `value`, currently 100 for every body) hits 0.
- **Scoring**: a hit on an enemy scores the weapon's damage and refunds one rocket (not for bomblets), a destroyed satellite +5, friendly fire -30 (`Rocket:target`, `Rocket:intercepted`, `Rocket:struck`, `Rocket:explode` in bodies.lua). All bomblets of a cluster share one `shot`, so a launch counts as at most one hit for accuracy.
- **Moons must stay light** (about 1/1000 of the central body or less): heavier ones pull each other out of orbit and crash within a minute or two. When adding a mission, simulate a few minutes without shots to check that no planet is lost.
- **Weapons** are the `weapons` table in bodies.lua (fields documented there). Clusters, drone carriers and wells act by setting `to_remove`+`splitting`, handled in `Rocket:remove`; warheads (`blast`) explode there too, however the rocket ends. Rocket-rocket contact and satellites reduce `armor` instead of killing outright. Homing weapons (`turn`) fly past their own side's planets.
- Assets are loaded with plain relative paths (`bg_tail.png`, `logo_nobg.png`, `whitrabt.ttf`) — the game must run with the repo root as working directory.

## Style notes

No formatter or enforced style: 2-space indent, no space around many operators, mixed tabs/spaces, `--` comments everywhere, commented-out dead code left in place. Match the surrounding file's style; don't reformat wholesale.