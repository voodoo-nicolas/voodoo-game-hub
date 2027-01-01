# Red Mist (id `red_mist`, Action; 3D world since pack v12, light and effects v13, both 2026-12-29)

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
(`LIGHT` variant); only 2 has real-time shadows. `fine(px)` caps the 3D pixels (330 k / 950 k / 2.6 M).
Measured on the owner's UHD 600 PC, 1280x720, mostly 34-46 ms a frame against 44-56 for the flat version; single runs drift
by 10 ms or more. High runs at about 5 fps there. The first start after an install compiles shaders (10-25 s behind the cover).

## Light and effects (since v13; all of it shows at Low too)
- `red_mist_shade.gd` bakes the shadow of everything that stands still (and of the hills) once, while loading, into one picture:
  `lit(x, d)`; `view.ready_step()` holds the "Loading…" cover until it is done. `shade_k` = the light left in shade.
- People, trucks and props throw their own shape: `throw_shadow()` + `lay_shadow()` (shader `SHADOW`, a stencil keeps it even).
- `red_mist_fx.gd` = lamps that light the ground for a moment (`lamp`: muzzle, explosion, lightning), `boom`, `incoming` tracers,
  mist banks, light cones, birds that fly up at a shot, the searchlight's beam. `glare` turns the night scope down.
- Sky: sun rays, aurora, Milky Way, `bolt()` lightning. Grade shader (`_grade_shader`): hot-air shimmer, colour fringe at the rim
  of the scope, the searchlight's glare. `_draw_flare` lens ghosts, `_kick_up` dirt thrown up before you, `_draw_precip` weather.
- Through the scope `view.tube()` puts a black ring right before the camera, drawn first: the world behind it costs nothing (the
  scope view got about 20% faster than v12). LAND is compiled per kind of ground (`KIND`). `fx._warm_up()` draws a speck of every
  effect while loading, or the first explosion stops the picture.
- Night scope: bodies glow (`view.warm`, `_heat()`), except on snow.
- `Rifle.Lip` = the edge of the hide at the foot of the picture, rendered once and blurred.
- A `BITS` puff must fade before the corners of its square, or smoke shows straight edges.

## The searchlight (since v13; every contract at night)
`SEARCH_AT` = where its mast stands, `search_at(pr)` = where it points (17 s a round, about 4 s of it on your hide). `lit_up()`: a
shot counts double for the alarm and they hit more often (x1.25). Shot out: 120 points, and they hit less (x0.7). Added after
everything else in `reset()`, so the layouts of the contracts did not change.

## The fight (since v12)
The first shot starts it (not in Survival). `_nook(tg)` finds the nearest corner within 45 m; the man runs there (`dash`), leans
out (`idle`, the only time he shoots), steps back (`cover`). No corner near, or up on a platform: he ducks and stands up.
**Marksman**: one per contract from the second place on (`_pick_marksman`, 240 m or more). 13 / 10.5 / 8.5 s to aim
(Easy / Normal / Hard), the last 3.2 with a glint (`tg.glint`, event "glint"), then 85% to hit for 16 / 22 / 28. A near miss or
cover spoils his aim. 100 points more. The test prints the harm per minute for each contract.

## Cover noise, tags, camera (owner's list, 2026-12-30; on the branch, check `manifest.json` for what is live)
- A shot under a loud noise starts no firefight and raises no alarm (`engine.cover_now()`): `NOISE` per place (`NOISES`: plane, train,
  siren, church bell, ship horn, thunder in storms) plus the broken generator (5 s of every 19). Sounds are made in code
  (`red_mist_noise.gd`); plane and train are drawn (`view._sync_noise`). Explosions always start the fight. A quiet kill is noticed
  only by someone within about 6 m.
- Garrison: `MORE_GUARDS` 7 / 9 / 11 on top of a contract's "n"; more than `CROWD` (5) shooters share their hit chance, so harm
  per minute did not rise. The range band widens a little to fit them.
- Everything can be tagged: props `site` (every building, no points), `car` (parked truck or jeep: red fuel can, blows up),
  `siren`, the dish. Kills and bonuses are cards at the side with the distance (`feed`), not text over the target.
- Camera: `LOOK_SIDE` / `LOOK_UP` / `LOOK_DOWN`; the view is no longer held inside the old flat picture.
- Options has a Controls section (Touch / Mouse and keys / Controller, `CONTROLS`): change it with the controls.

## Skins
Classic = natural light. Skull = black with neon wires; height lines on slopes, a grid on level ground.

## Tools
`tools/red_mist_play.gd` (plays the real scene and takes pictures: steps in its header; `bench` times frames), `red_mist_shots.gd` (the world alone),
`red_mist_art.py` (walls.pak), `red_mist_people.py`, `red_mist_anims.gd`. Tests: `test_red_mist.gd`, `test_red_mist_land.gd`.
Windows only through `tools/solo_run.py` (hidden, silent, empty APPDATA). The officer is known by a **red beret** (an armband until v11).

## Not built
New contracts or places, moving trains, online duels, cloud save of a contract in progress.

## Landing (owner 2026-12-30, "Fix the Landings")
`red_mist_landing.gd` = Brass Plaque with its column placed beside the owner's picture: wide = the dark part left of the bullet, upright = under the bullet. `pic(size)` says where the picture goes; `red_mist_game.gd` `_draw_landing_scene` draws it there.
- **First start** (2026-12-31): `warm_start.gd` (games-notes.md "First start without a freeze"): shaders through `M.shader`, plain kinds in `PLAIN` (`red_mist_game.gd`), a mission is prepared behind the menu; `warm.take(view, ...)` takes the view itself, the people hang beside `stage`.
