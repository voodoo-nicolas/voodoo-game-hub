# Throttle (id `throttle`, Action): 3D dirt-bike racing

Started 2026-12-26 (owner: "a dirt bike racing game. check the road rage game and build upon it ... dirt tracks, up and down
mountains, jumps, crossing streams ... Practice mode. race mode. single and multiplayer ... graphics the same or better than
ROAD RAGE ... these are NOT roads"). Built on Road Rage's code: packs cannot share files, so its pieces were copied and
rewritten here; a fix in one is made by hand in the other. IP: every course, bike, rider and trick name is our own; no real
maker, race or rider is ever named.

## Files (`scripts/games/throttle/`)
| File | What |
|---|---|
| `throttle_tracks.gd` | 16 courses as DATA (control points with heights, features, surfaces, theme) + `build()`; `SURF` (11 grounds), `CUPS` (6), `GOLD` medal times; ground height everywhere: `ground / at / surface / spread` |
| `throttle_engine.gd` | the race, pure logic, no nodes: jumps, landing, tricks, nitro, surfaces, crashes, computer riders, Knockout, practice, online messages, `snapshot / restore` |
| `throttle_world.gd` | the 3D scene, `BikeView` (springs, lean, rider poses and tricks, dust / clods / spray), cameras, `quality` |
| `throttle_land.gd` | the trail and the land round it: a height field with a shader that knows metre by metre what the ground is; water, lava |
| `throttle_scenery.gd` / `throttle_shapes.gd` | trees, rocks, banners, hay, fans by theme / mesh helpers |
| `throttle_bikes.gd` | 8 bikes, 9 riders, paints, all built in code |
| `throttle_fx.gd` / `throttle_audio.gd` | sky, air, confetti / engines, dirt, mud, water, wind |
| `throttle_game.gd` | modes, input (Pad, keys, split-screen touch), saving, stats, online, reviews |
| `throttle_hud.gd` / `throttle_result.gd` | race screen / card after it |
| `throttle_style.gd` / `throttle_tiles.gd` / `throttle_carousel.gd` | the look / drawn menu parts / menus (map: `games/throttle/MENU_MAP.md`) |
| `throttle_unlocks.gd` / `throttle_ghosts.gd` | Garage and Shop, what is earned / best laps that ride again |

## How it rides
- **Coordinates** as in Road Rage: x-z plane, heading `a` with forward (cos a, sin a); a bike's `y` is its own: it leaves the
  ground when the ground falls away faster than it does.
- **Jumps**: stick back at the lip = higher, forward = lower. In the air the stick tips the bike; `_land()` compares its angle with
  the ground's: flat = push and nitro, off = lost speed, far off = a crash (the rider tumbles, back on in under 2 s).
- **Tricks** (`TRICKS`): slide button in the air, plus a direction. Unfinished at the landing = a crash. Points fill the nitro.
- **Features** (`feat_h`): roll, table, mega, double, whoops, drop, step, gap, rocks, log, stream, lava. `build()` moves each to the
  straightest free spot near where it is written. Streams are `FORD` deep: over the axles, under the engine.
- **Surfaces**: `SURF` grip / top speed / drag; some cover only part of the width, so there is a dry line to find.
- **Practice** always runs at class 1, or lap times could not be compared. `GOLD` = the computer's best lap plus 2%
  (`test_throttle.gd -- --tracks=0-15 --laps`): **measure again after any change to a course or to the physics**.
- **Training Ground** (course 15, `SCHOOL`): practice only; `lesson()` says what to do just before it is needed.
- **Online**: Road Rage's way (docs/claude/road-rage.md "Online"): every phone runs the whole race, sends its own bikes 5 times a
  second, host rides the computer's; the first guest takes over if the host leaves.
  Knockout: one phone judges (`_judge`, 0.35 s grace, by line-crossing time) and sends the list of who is out (`ko_log`).
  The order on the result card is fixed at the end of the race; guests take the host's (`fin`).
- **Money**: free tier (`"free": true`); help = "Full Nitro". Coins are won by playing, never sold. Bikes only look different.

## Tests (APPDATA on an empty folder)
- `tools/test_throttle.gd`: `--geo` (courses), `--rest` (rules), `--tracks=a-b` (full races), `--laps`.
- `tools/test_throttle_flow.gd`: cups, resume, practice, shop, sync. `tools/test_throttle_online.gd`: three phones.
- Pictures: `tools/shot_throttle.gd`; menus `hub.py contact-sheet throttle`. Env: `THR_QUALITY=0..2`, `THR_TOUCH=1`,
  `THR_TRACK`, `THR_SECS`.
- Menu pictures `games/throttle/pics/` are photos of the game: `tools/bake_throttle.gd` (run again when a course, bike or
  trophy changes). Sounds: `tools/throttle_sounds.py`. Detail pictures: `tools/throttle_art.py`.

## Not built
- Hub tile and preview pictures and a painted Landing (prompts ready in `games/throttle/ART_REQUESTS.md`); until then the
  Landing is a photo of the game.
- World-best ghosts (Road Rage has them; they need a server table), hidden shortcuts, a second gamepad for player 2.
- Not hand-played, not phone-tested.
