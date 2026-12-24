# ![Orbital Ballistics](art/logo.png)


Your moons are shooting at you... Nukes! Defend yourself and your allied satellites in this planetary shooter!

Select the planet or the satellite you want to use as launching base, aim and shoot in this very intuitive game.

![A battle](dist/screenshots/battle.png)

## Install

With [LÖVE](https://love2d.org) 11.5 installed, run ```./run.sh``` (or ```love src```), or ```make install``` to add the game to the applications menu. ```make love``` packs it in a single ```.love``` file, and ```dist/itch.sh``` builds the Windows and Linux downloads.

## Campaign

You command the outposts of the Earth Empire, which rules the colonies of the solar system and takes nine tenths of all they produce. Colonies that miss their quota are made an example of. Then Earth puts a tax on water, and the colonies start to talk to each other...

Fifteen missions in three acts, with a decision before the end that leads to two different endings. Every victory is rated on combat, accuracy and the health of your planets, for one to three medals. Progress is saved automatically. The two skirmish modes are quick random battles.

## Old light

From The Pact on, distances are so large that news takes time to arrive. Everything is seen as it was when its light left: the farther it is from the selected outpost, the older the picture, and the number under a planet tells how old. Aim at where the target will be, not at where it appears. Each outpost sees a different reality, so changing planet (```tab```) changes what you know. Hits, sounds and victories are known only when their light arrives. Radar marks the area where the target will be when your shot gets there, wider and more blurred the farther it is. Fire control narrows it down to a ring: release when it lights up. Also, signal relays let the outposts share what they see.

## Difficulty

Easy, Medium, Hard and Very hard, chosen in the main menu, for campaign and skirmish. On higher levels the enemy aims better, reloads faster, goes for your weakest planet and has more satellites, armor, lasers and weapons; several of its planets fire at you together, more of them as the battle goes on. Each level has its own campaign progress and technologies.

## Technology

Each medal brings one tribute, to spend on fourteen technologies in three branches: ordnance (kinetic slug, guided missile, EMP, nuke, fire control), defence (radar, satellite network, laser interceptor, repair crews, signal relays) and exotic (attack drones, asteroid tug, decoys, gravity well). A whole campaign pays for about half of them, but they can be sold back at full price between missions. Up to four weapons can be taken into a battle.

## Controls

Use the mouse to select planets and launch rockets (right click to abort a launch) and the key ```i``` to zoom in and ```o``` to   zoom out. Use ```tab``` to change planet and ```1```-```4``` to select the weapon. Press ```m``` to turn the music on or off, ```s``` for the sound effects. Press ```r``` to toggle the retro CRT shader (pixelation, scanlines, vignette).

### Touch screens

On Android everything is done by touch: drag to aim and let go to fire, pinch or press ```+``` and ```-``` to zoom, tap a weapon on the left to select it, tap a planet or ```NEXT``` to change planet. A second finger gives up the shot. Music, sounds and the retro screen are under "Help and options". To try it on a computer, run ```./run.sh --touch```.

```dist/android.sh``` builds the APK.

When two dead planets touch they merge into a single bigger one, conserving mass and momentum.

## Repository

- ```src```: the game, with its images and font in ```src/assets```
- ```art```: drawings from which the images are made
- ```dist```: desktop file, store description, icon and scripts for the packages
- ```run.sh```: starts the game from the sources

## License

GPL-3.0, see [LICENSE](LICENSE). The White Rabbit font is by Matthew Welch, see [its license](dist/LICENSE.whitrabt.txt).
