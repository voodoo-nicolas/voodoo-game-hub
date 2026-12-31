# Wave King (id `wave_kings`, Action): 3D powerboat racing

Started 2026-12-30 (owner: "create a game thats hydro boats, speed boats, racing on water courses. make it 3d. Use what youve
learned from Throttle and Road Rage. Put it in the Action category"). Built on Throttle's code: packs cannot share files, so its
pieces were copied and rewritten here; a fix in one is made by hand in the others. IP: every course, boat, driver and trick name
is our own; no real maker, race or driver is ever named.

## Files (`scripts/games/wave_kings/`)
| File | What |
|---|---|
| `wave_kings_tracks.gd` | 17 courses as DATA: 14 laps, 3 river runs A to B, by theme (lake, lagoon, harbour, canyon, bayou, fjord, sea, neon) + `build()` (one sample a metre); the four `WAVES`; `CUPS` (6), `GOLD` medal times |
| `wave_kings_engine.gd` | the race, pure logic, no nodes: floating, trim, blow-over, ramps, falls, tricks, nitro, wakes, currents, whirlpools, rocks, computer drivers, Knockout, practice, online messages, `snapshot / restore` |
| `wave_kings_sea.gd` | the water: sheet, wakes, booms, floating things, waterfalls. **The wave formula stands once, in `Tracks.WAVES`; `wave_code()` writes it into the shaders**, so what is seen is what the engine floats on |
| `wave_kings_world.gd` | the 3D scene, `BoatView` (hull, driver poses, spray), cameras, `quality`, the boathouse of Garage and Shop |
| `wave_kings_land.gd` / `_scenery.gd` / `_plants.gd` / `_shapes.gd` | shores and beds / booms, ramps, gates, houses, bridges, rocks, floes, lighthouse by theme / plants (Throttle's) / mesh helpers |
| `wave_kings_boats.gd` | 10 boats on 3 hulls, 9 drivers, paints; drivers from `models/parts.bin` (Throttle's sculpted parts) |
| `wave_kings_light.gd` / `_fx.gd` / `_audio.gd` | a MOOD per course / sky, confetti / engines, hull, spray, rapids, wind |
| `wave_kings_game.gd` | modes, input (Pad, keys, split-screen touch), saving, stats, online, reviews |
| `wave_kings_hud.gd` / `_result.gd` | race screen / card after it |
| `wave_kings_style.gd` / `_tiles.gd` / `_carousel.gd` | the look / drawn menu parts / menus (map: `games/wave_kings/MENU_MAP.md`) |
| `wave_kings_unlocks.gd` / `_ghosts.gd` | Garage and Shop, what is earned / best laps that run again |

## How it drives
- **Coordinates** as in Throttle: x-z plane, heading `a` with forward (cos a, sin a), growing `a` turns right; `y` = the waterline.
- **Floating**: height = `Tracks` level + waves (`water()`); bow and stern are sprung on it. Off a steep crest at speed the boat flies.
- **Trim**: stick back = nose up = faster on calm water, but in swell, with nitro or in a hydroplane `wobble` fills; at 1 it blows over
  backwards. Stick forward = slower, cuts waves, turns tighter.
- **Power turn** (DRIFT held on the water): the stern swings out, fills the nitro. In the air the same button does a trick.
- **Hulls** (`TYPES`): speedboat steady; hydroplane +3.5% top speed, 2% quicker round a calm lap, level in rapids, 4-8% slower at sea, lifts easily; jet boat -2%, quickest start and turns,
  hardly minds shallows. All three free from the start. The other seven boats are looks only. `test_wave_kings.gd -- --types` compares them.
- **Wakes**: calm quick water straight behind a boat, a ridge on each side.
- **Rivers** (`tr.way`): current, white water, falls, whirlpools. One run instead of laps, checkpoints "n / 5", "m to go".
- **Bumps**: a boat is three circles in a row (`R` by hull, `APART`): keep them the size of the drawn hulls, or bows sink into sterns.
- **Tricks** (`TRICKS`, 7; new ones at the end, the number goes online); `MORE`: pressed again early, Barrel Roll > Double Roll, Flat Spin > Corkscrew.
- **Practice** always runs at class 1. `GOLD` = the computer's best lap plus 2% (`-- --laps --tracks=a-b`): **measure again after any change
  to a course or to the physics**. The Training Bay (`SCHOOL`, last course) is practice only; `lesson()` talks there, `warn()` elsewhere.
- **Online**: Throttle's way (docs/claude/road-rage.md "Online"). The boat type travels in the look; everybody must have the same hulls.
  **The final order is the judge's word** (docs/claude/road-rage.md "The word"): never show or count an online result from `engine.place` alone.
- **Money**: free tier (`"free": true`); help = "Full Nitro". Coins are won by playing, never sold.

## Look
- Foam comes from the same map as the engine's white water; the bed colour is kept out of white water or canyon rapids turn yellow.
- Shader rule from Throttle: faces must face the light (`Fx.sunny`). `quality` 0/1/2, env `WK_QUALITY`.
- Shown name "Wave King" since 2026-12-30 (the owner's picture and words); id, files and saves stay `wave_kings`.
- Landing = the owner's picture (`landing_bg.jpg`, name painted in), whole, in both looks; every button in one row on the water at its
  foot (`_place_on_picture`). The Skull Mode badge sits in the top right corner. The drawn name and the game photo only show without the picture.

## Tools
`test_wave_kings.gd` (`--geo --race --rest --net --river --laps --types --tracks=a-b --class=n`; parts are independent, a race takes
20-40 s on the owner's PC), `test_wave_kings_flow.gd`, `test_wave_kings_online.gd` (both with APPDATA on an empty folder),
`test_race_finish_online.gd -- --game=wave_kings` (close finishes with late and lost messages, no luck involved),
`look_wave_kings.gd` (rides, features, tricks, boats close up), `bake_wave_kings.gd` (menu pictures), `shot_wave_kings.gd` (screens in Spanish),
`wave_kings_sounds.py` (all sounds, `--check` measures them), `wave_kings_art.py` (water and ground pictures).
- **First start** (2026-12-31): `warm_start.gd` (games-notes.md "First start without a freeze"). Every shader through `Fx._shader`; a new kind of StandardMaterial3D = a line in `PLAIN` (`wave_kings_game.gd`); the race is built in parts under one root, `world.race_root()`.
