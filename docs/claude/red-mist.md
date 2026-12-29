# Red Mist (id `red_mist`, Action; 3D world since pack v12, 2026-12-29)

A sniper in a hide above six valleys: 30 contracts (5 per place, `PER_PLACE`; progress is keyed by contract index, so
never reorder), Survival, Daily, Armory. The rules run flat and unseen; a 3D world is drawn from them.

## How it fits together
- `red_mist_engine.gd` = every rule, in picture units (x 0..2400, range d in metres). `LAYOUT` = what stands where in each
  place, `SOLID` = what stops a bullet, `CONTRACTS` = the jobs. No drawing.
- `red_mist_land.gd` = the shape of the ground (height, bare paths, water). The engine asks it too: `foot_y(x, d)`,
  `y_of(thing, x)`, so men stand on hills and a rise really hides them. `tools/test_red_mist_land.gd` checks that every
  post, path, drum and truck road can be seen from the hide: run it after any change to `LAYOUT` or the land.
- `red_mist_world.gd` (a SubViewport's 3D scene) with `_mesh` (mesh builder, wall shader), `_build` (houses, cranes, temple,
  vehicles, dressing), `_plants`, `_look` (hours, weather, colours per place, ground / sky / water shaders), `_soldier`
  (people), `_rifle` (the rifle in your hands, rendered once into its own picture).
  `aim(c, scale, size)` places the camera so that picture point `c` is where the flat engine says; `chase()` = bullet cam.
- `red_mist_game.gd` = scene, HUD, scope, menus. `_build_world()` starts a 4-frame load behind the "Loading…" cover.
- `red_mist_scenery.gd` = the old flat painter; only `palette()` is still called. The rest is unused, kept until the owner
  says it may go.

## Quality (Options > Graphics: Auto / Low / Medium / High; `prefs.gfx`)
0 low, 1 middle, 2 high (`View.best_quality()` for Auto). Below 2 the ground carries its light in the mesh corners
(`LIGHT` variant) and shadows are soft blobs; only 2 has real shadows. `fine(px)` caps the 3D pixels (330 k / 950 k / 2.6 M).
Measured on the owner's UHD 600 PC, 1280x720, mostly 34-46 ms a frame against 44-56 for the flat version; single runs drift
by 10 ms or more. High runs at about 5 fps there. The first start after an install compiles shaders (10-25 s behind the cover).

## The fight (since v12)
The first shot starts it (not in Survival). `_nook(tg)` finds the nearest corner within 45 m; the man runs there (`dash`), leans
out (`idle`, the only time he shoots), steps back (`cover`). No corner near, or up on a platform: he ducks and stands up.
**Marksman**: one per contract from the second place on (`_pick_marksman`, 240 m or more). 13 / 10.5 / 8.5 s to aim
(Easy / Normal / Hard), the last 3.2 with a glint (`tg.glint`, event "glint"), then 85% to hit for 16 / 22 / 28. A near miss or
cover spoils his aim. 100 points more. The test prints the harm per minute for each contract.

## Skins
Classic = natural light. Skull = black with neon wires; height lines on slopes, a grid on level ground.

## Tools
`tools/red_mist_play.gd` (plays the real scene and takes pictures: steps in its header), `red_mist_shots.gd` (the world alone),
`red_mist_art.py` (walls.pak), `red_mist_people.py`, `red_mist_anims.gd`. Tests: `test_red_mist.gd`, `test_red_mist_land.gd`.
Windows only through `tools/solo_run.py` (hidden, silent, empty APPDATA). The officer is known by a **red beret** (an armband until v11).

## Not built
New contracts or places, moving trains, online duels, cloud save of a contract in progress.
