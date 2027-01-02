# Muddy Throttle (id `throttle`, Action): 3D dirt-bike racing

Called "Throttle" until 2027-01-01 (owner's new name and picture). Id, files and save keys stay `throttle`.

Started 2026-12-26 (owner: "a dirt bike racing game. check the road rage game and build upon it ... dirt tracks, up and down
mountains, jumps, crossing streams ... Practice mode. race mode. single and multiplayer ... graphics the same or better than
ROAD RAGE ... these are NOT roads"). Built on Road Rage's code: packs cannot share files, so its pieces were copied and
rewritten here; a fix in one is made by hand in the other. IP: every course, bike, rider and trick name is our own; no real
maker, race or rider is ever named.

## Files (`scripts/games/throttle/`)
| File | What |
|---|---|
| `throttle_tracks.gd` | 29 courses as DATA: 17 laps, 12 one-way (A to B) (control points with heights, features, surfaces, theme) + `build()`; `SURF` (11 grounds), `CUPS` (10), `GOLD` medal times; ground height everywhere: `ground / at / surface / spread` |
| `throttle_engine.gd` | the race, pure logic, no nodes: jumps, landing, tricks, nitro, surfaces, crashes, computer riders, Knockout, practice, online messages, `snapshot / restore` |
| `throttle_world.gd` | the 3D scene, `BikeView` (springs, lean, rider poses and tricks, dust / clods / spray), cameras, `quality` |
| `throttle_land.gd` | the trail and the land round it: a height field with a shader that knows metre by metre what the ground is; water, lava |
| `throttle_scenery.gd` / `throttle_shapes.gd` | trees, rocks, banners, hay, fans by theme / mesh helpers |
| `throttle_plants.gd` | firs, trees, bushes, palms, ferns, grass and boulders built in code: flat cards with one grey leaf picture (`art/leaves.webp`), three levels of detail, one shared material with wind |
| `throttle_bikes.gd` | 8 bikes, 9 riders, paints; round pieces (helmet, body, limbs, plastics, engine) are sculpted by `tools/throttle_models.py` into `models/parts.bin`, the rest is built in code |
| `throttle_light.gd` | everything that is light: a MOOD per course (dawn, golden, dusk, storm, aurora, fire, show), sun glare, shafts, lanterns, headlight, northern lights, lightning, arena spots, landing rings, sparks |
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
- **In the air gravity is `G_AIR` (12), on the ground `G` (14.5)**: big jumps last about 2 s, time for a double flip.
- **Tricks** (`TRICKS`, 13): slide button in the air, plus a direction (back / forward flips, sideways whip, back + side Barrel Roll, forward + side
  Tailwhip, none = the next of `PLAIN` there is time for). `MORE`: pressed again early, a Backflip becomes a double, a Whip a Full Spin.
  Unfinished at the landing = a crash. Points fill the nitro. All poses in one go: `look_throttle.gd ... tricks`.
  A pose that turns the body (lying flat, handstand, legs up) also sets `legs` in `BikeView.pose()`: it turns knees and toes with the
  body. Without it the feet point at the front wheel whatever the body does (owner 2026-12-27: "his feet are backwards").
  **Ankles** (owner again 2026-12-27, of the Flying Seat on the Landing: "his FEET ARE BACKWARDS"): a boot fixed square to the shin can
  only stick up or hang down when the legs lie flat. The foot is its own piece (`foot`, turning at `Bikes.ANKLE`): on the bike the sole
  lies level on the peg whatever the shin does, in a trick `point` in `pose()` says how far the toes point (1.15 = in line with the leg).
- **Features** (`feat_h`): roll, table, mega, double, kicker, ledge, drop, cliff (one-way only: everything after it lies lower), gorge, lava, stream,
  river, garden (boulder field), whoops, rocks, log. Sizes grow by `GROWN`. `build()` moves each to the straightest free spot near where it is
  written; a jump with no stretch straight enough becomes a shorter one. Each kind of ground in pictures: `look_throttle.gd ... feat:16 river,run`.
- **Per metre** (owner 2026-12-27: "long downhill runs where you have to control the bike ... uphill climbs ... water that pushes you to the side ...
  rocky stretches that shake the rider"): `tr.run` (long steep down: faster than `safe_share` builds `wobble`, at 1 you are thrown; braking and
  leaning back settle it), `tr.climb` (lean forward, or the front wheel lifts and speed goes; back + gas = over backwards), `tr.flow` (m/s
  sideways in water), `tr.rattle` (rocks: shaken steering). `warn()` in `throttle_game.gd` explains each the first 5 times.
- **One-way courses** (pack v2, owner 2026-12-27: "it can be a one way, point a to point b race ... in the wilderness, more rugged
  terrain, tighter tracks"): `Tracks.one_way(ti)`; `tr.way`, `tr.fin` = the finish sample, `tr.end` = where the trail stops. One run instead
  of laps, checkpoints "n / 5", "m to go". The land is still a closed ring; the piece from `end` back to the start is never drawn or ridden.
  Knockout there: four go out at checkpoints, the last two ride to the finish. Written by `tools/throttle_routes.py --write` as lists of set pieces (climb, run, gorge, river ...).
- **The edge** (owner 2026-12-27: "the tracks have an invisible wall. either make it so i keep going off the track, or add in bumpers"):
  the engine stops a bike at `tr.lim` (`_edges`); `throttle_scenery.gd _bumpers()` lays something to see there along both sides of every
  course: logs, rocks (desert, volcano), a snow wall, painted blocks (arena). Riding on over open country is not built: beyond `lim` the
  engine knows no ground, trees or other stretches of the trail.
- **Tight trails**: `tr.tight` courses are 4.6-6.2 m wide (`hw` per metre), with cut banks and marker stakes instead of tape.
- **`GEO`**: raise it when a course changes shape: saved races of another `GEO` are refused, best times reset once, and online track numbers
  carry `NET_GEO` so an old phone says "newer version" instead of racing on other ground.
- **Surfaces**: `SURF` grip / top speed / drag; some cover only part of the width, so there is a dry line to find.
- **Practice** always runs at class 1, or lap times could not be compared. `GOLD` = the computer's best lap plus 2%
  (`test_throttle.gd -- --tracks=0-18 --laps`): **measure again after any change to a course or to the physics**.
- **Training Ground** (the last course, `SCHOOL`): practice only; `lesson()` says what to do just before it is needed.
- **Online**: Road Rage's way (docs/claude/road-rage.md "Online"): every phone runs the whole race, sends its own bikes 5 times a
  second, host rides the computer's; the first guest takes over if the host leaves.
  Knockout: one phone judges (`_judge`, 0.35 s grace, by line-crossing time) and sends the list of who is out (`ko_log`).
  The order on the result card is the judge's word (docs/claude/road-rage.md "The word"; `fin` only for older games).
- **Money**: free tier (`"free": true`); help = "Full Nitro". Coins are won by playing, never sold. Bikes only look different.

## Look (pack v2)
- **Triangles must face the light**: the renderer turns the normal of a face laid the wrong way round, so it is lit from behind. In v1 the
  whole trail lay upside down and never got any sun. `Fx.sunny(mesh)` lays faces right; use it for every mesh made by hand.
- **Weak graphics (quality 1: phones, the owner's Intel UHD 600)**: light bike and rider models in races (the fine ones only in Garage and
  Shop), shadows thrown by a rough copy (`stand_in`), far plants of a few cards. `tools/probe_throttle.gd` says what each part of the picture
  costs; `tools/look_throttle.gd ... ride:15 20 fps weak` = a frame's time. 2026-12-27 on the UHD 600: v1 25-28 ms, v2 about 32 ms on the fullest course.
- **Light** (owner: "more lighting effects"): additive quads and one spotlight, cheap enough for quality 1; cloud shadows are computed per corner of the
  land. No light may cost a full-screen pass there: glow stays off at dusk. Old and new timed side by side on the busy PC: no slower.
- **Land over the trail**: the land's grid is 6-7 m coarse; `_clear()` lowers it until no face stands above the trail (`roof()`). A strip of grass
  across the trail = that failed.
- Skull mode lifts dark earth colours to a floor (`_palette`), or brown country goes black.
- **Nothing may flash** (owner 2026-12-28: "a little flashing of the players when the game started"). Three causes, all gone:
  a race taken up again set the after-crash blink on all six for 4.5 s (the blink now runs on `back_t`, set only by `_back()`, and is a
  soft pulse); `_clear_view()` turned every rival within 4.6 m of the lens into a see-through ghost and back (now only one within arm's
  reach of the line from the lens to your bike, or at the lens, and over a moment: `hide_k`); the camera began the countdown looking
  at the world's middle (`c.at` was never set while it circled) and jerked round (`c.ease` swings it in). Check a start frame by
  frame: `look_throttle.gd ... start:0 4.3 1`, then compare neighbours.
- Roost: many small lumps with a little light of their own (seen from behind they are in their own shade and were grey specks).
  Puddles in mud have a dark wet rim and mirror less sky (they read as snow patches). Water fades out at the ribbon's edge.
- A test build shows the first line of a `VERSION.txt` beside the program in the bottom left corner (`_test_build_name`).

## Pack v4: more races, rising difficulty, sounds (owner 2026-12-28)
- **Ten more courses** (index 18-27; the Training Ground moved to the end, `SCHOOL := 28`, so the old numbers, saved races and
  online track numbers stay valid and `GEO` did not rise). Laps: Sawmill Hollow, Scorpion Flats, Orchid Basin, Polar Lights,
  Caldera Ring, Floodlight Finals (second arena). One-way: Sidewinder Wash, Vine Drop, Icefall Chute, Ashfall Run (in
  `tools/throttle_routes.py COURSES`). New lap rings were drafted as a wobbly circle (several sine lobes on the radius),
  started on the straightest stretch, then checked with `--geo` (stretches at least 48 m apart). A new course needs: the
  entry, a `GOLD` time (`--tracks=a-b --laps`, + 2%), a mood in `throttle_light.gd MOOD_OF` if not "day", its index in
  the carousel's `groups()`, a line in `tools/bake_throttle.gd SHOTS` and its photo, EN + ES name.
- **Ten cups**: Backwoods, Wilderness (open), Canyon, Pioneer, Monsoon, Rapids, Summit, Inferno, Aurora (4 races),
  Masters (6, mirrored). A new cup needs its trophy in `bake_throttle.gd _trophy()` (three pictures).
- **Harder as you go**: a cup's `top` / `skill` are those of its FIRST race; `Tracks.cup_race()` adds `RISE` (0.4 m/s,
  0.01 skill; a cup may carry its own `"rise"`) for every race after it, and each cup starts above the one before
  (22.0 / 0.84 at the first race of all, 30.5 / 1.02 at the last). `top` moves every bike, the player's too: later races
  are faster for everybody and the rivals make fewer mistakes.
- **Sounds** (all computed, `tools/throttle_sounds.py`; the new ones are made AFTER the old so the old files come out
  byte for byte the same): loops `skid` (back wheel sliding or locked), `rattle` (rocks, from `b.rattle`), `crowd`
  (near the start and finish, everywhere in an arena: `crowd_near()`); shots `beep` / `beep_go` (start lights), `chime`
  (checkpoint), `thud` (bumper), `cheer` (the gate drops, a trick worth 500+, the finish). From the library: the gate
  `impact/metal_heavy`, final lap `impact/bell_heavy`, `voice/ready` before a race, `voice/winner` on a win.
- **Look**: trail up close has grit and pebbles (a second, finer read of the stones picture), deeper ruts with a
  brighter lip, a sharper and darker verge where the grass begins.

## Tests (APPDATA on an empty folder)
- `tools/test_throttle.gd`: `--geo` (courses), `--rest` (rules), `--oneway` (A to B races), `--class=0..2`, `--tracks=a-b` (full races), `--laps`.
- `tools/test_throttle_flow.gd`: cups, resume, practice, shop, sync. `tools/test_throttle_online.gd`: three phones.
- Pictures: `tools/shot_throttle.gd`; races at given seconds and close-ups of riders `tools/look_throttle.gd`; menus `hub.py contact-sheet throttle`. Env: `THR_QUALITY=0..2`, `THR_TOUCH=1`,
  `THR_TRACK`, `THR_SECS`.
- Menu pictures `games/throttle/pics/` are photos of the game: `tools/bake_throttle.gd` (run again when a course, bike or
  trophy changes). Sounds: `tools/throttle_sounds.py`. Detail pictures: `tools/throttle_art.py`, leaves `tools/throttle_leaves.py`.

## Not built
- (Done 2026-12-30: the owner's picture is the Landing, `landing_bg.jpg`, name painted in, shown whole in both looks, buttons on the empty
  trail at its lower right, `_place_on_picture`; hub tile and preview are cut from the same picture.)
- World-best ghosts (Road Rage has them; they need a server table), hidden shortcuts, a second gamepad for player 2.
- 18 of the old scenery models in `games/throttle/models/` are no longer used (the plants replaced them); still in the pack.
- Not hand-played, not phone-tested.

## Pack v5: far mountains and river banks (2026-12-28)

- **The ground draws its own haze** (`haze()` in `throttle_land.gd` COMMON, written to `FOG` by the land and trail shaders; uniforms `fog_col`, `fog_far`, `fog_d` from the palette). The plain fog painted every far slope in one flat colour, so nothing drawn on a mountain showed. The ground's haze matches the plain fog close by, never goes past 56 %, and turns towards the sky's colour with distance. Trees and scenery keep the plain fog.
- **Far slopes**: trees on them as colour (`WOODS` per country, uniforms `wood`, `wooded`, `wood_top` = tree line; only where vertex alpha says "far from the trail": alpha = 1 - far), long gullies down the rock that are still readable a kilometre off, a sharper snow line. The backdrop rings (`HILL_SHADER` in `throttle_fx.gd`) have woods up their foot (`wood`, `wood_to`).
- **Banks**: `damp` now means "ground at the water's own height" (was: the whole width of the bed) and goes to the land shader in vertex blue: pale gravel bars, sand between them, dark and wet at the water. `Scenery._shore()` puts stones, pebbles and reeds along both banks of every stream (not on the trail). The water reads the depth picture on quality 1 and 2 (`#define SOFT`): it fades out where it is thin, laps, and foams along the true shoreline, so the straight edges the coarse ground cut into it are gone. Quality 0 keeps the old edge.
- Review pictures: `look_throttle.gd -- <out> land:<courses> [far] [water] [weak]` (four views of the horizon from 16 m above a third of the way round, then each water from its bank).
- Lava (same day): its banks and the ends of a stream cool to a dark crust with a torn edge (`tear`, `tail` in `LAVA_SHADER`), and on quality 1 and 2 it reads the depth picture as the water does. Where a bank in front hides the lava, the straight line left is the bank's own outline.
- Not done: the ground grid beside the water is as coarse as before (6-8 m), only hidden better; frame cost on quality 1 measured about 5 % up on this PC in a hidden window, not on the owner's PC or a phone.

## Pack v6: desert and arena (owner 2026-12-28 "make the desert and arena look better")
- **Desert towers** (`scenery._pillars`, new `_lathe`): four shapes turned on a lathe (wide foot, eaten waist, overhanging cap), fluted by their seed, one colour per bed of stone in the same order in every tower, drawn with the stone material. Replaces the stacks of plain tins. `_lathe(rings, seg, seed)` is free for other countries.
- **Desert ground** (`land.COMMON`, only where `bands` >= 0.9): sand lies further up the foot of every wall, the walls get level beds with a paler and a darker one, dunes get wind lines read from further off. Palette `g1`/`g2` paler so the red rock stands out. Yucca (`Plants.grass`, stiff blades) among the cacti.
- **Arena crowd** (`Fx.CROWD`, `Fx.crowd_material`): one flat face on the step behind each row of the stands, people painted by the shader (two rows deep, some bobbing, camera flashes, one flat colour when far). One mesh and one draw call for all four stands; the modelled people on some rows stay.
- **Arena lights**: glare on the four big lamp banks (`Light._glare("sun")`, billboard), eight searchlights on the roofs that sweep the sky (`Light.SWEEP`, not on quality 0), seven lamp towers and feather flags on the infield. The floor is lighter, raked and watered in patches (`groom` uniform, arena only).
- Checked on courses 3, 4, 5, 19, 20 (desert) and 14, 26 (arena) at quality 2, on 4 / 14 at quality 1 and 3 / 14 at quality 0, and in Skull mode. Frame time at quality 1 "weak" in a hidden window: no difference outside the noise (45-79 ms new, 36-92 ms old).
- Not done: the cacti are still the library models; no fireworks; the stands' roof and walls are as before.

## Pack v7: snow and jungle (owner 2026-12-28 "make the snow and jungle look better")
- **Jungle plants** (`throttle_plants.gd`): `giant` (24 m trunk on board roots, flat crown, lianas hanging out of it: long frond cards that sway) and `broad` (big leaves on the forest floor). `scenery._jungle` grows 170 giants and 420 broad plants on top of the palms and trees, more ferns, the ordinary trees closer to the trail.
- **Jungle ground** (`land.COMMON`, `litter` uniform, jungle only): brown fallen leaves in drifts and darker hollows between the grass; grass colours darker; haze thinner (`fog_d` 0.0042 -> 0.0031) so the forest is seen, not a green fog.
- **Snow ground** (kind 3): lines of wind-combed drifts, blue shade in patches, a glitter of crystals close by.
- **Snow scenery** (`scenery._snow`): snowdrifts beside the trail (flattened balls), clusters of blue ice shards, 20 snowmen; more and bigger flakes in the air (`Fx.air`).
- Checked on courses 9, 10, 11, 23 (snow) and 6, 7, 8, 22 (jungle) at quality 2, 9 / 7 at quality 1, 10 / 6 at quality 0, and in Skull mode. Frame time at quality 1 "weak" in a hidden window: inside the noise (jungle 44-59 ms new, 47-48 old; snow 51-70 new, 52-63 old).
- Not done: the far jungle hills are still plain green; no mist on the jungle floor; the firs are as before.

## Pack v8: forest and volcano (owner 2026-12-28 "make the forest and volcano look better"; LIVE 2026-12-29)
- **Volcano light and ground**: the "fire" mood is darker and smokier (sky, haze, sun), the ground colours are black basalt, so the fire stands out. The seams of fire in the ground (`land.COMMON`, `glow`) are wider with a dull red glow either side, scorch the rock around them and pulse with `TIME`.
- **Volcano scenery** (`scenery._spires`): clusters of six-sided basalt columns in three sizes (stone material; colours given with `srgb_to_linear()` because that material takes vertex colours as they are) instead of the leaning slabs, and 34 vents: a ring of scorched stones round a glowing hole.
- **Forest floor**: `litter` 0.6 (needles and leaves between the grass), young firs under the big ones, drifts of flowers in three colours (`Plants.grass` with a bloom), toadstools at the edge of the trail, twice the ferns.
- **Forest far mountains**: grey-blue rock (`world` base colour, `Fx.ridges` haze towards the sky) instead of the beige of the haze.
- Checked on courses 0, 1, 2, 18 (forest) and 12, 13, 25, 27 (volcano) at quality 2, 0 / 12 at quality 1, 1 / 13 at quality 0, and in Skull mode. Frame time at quality 1 "weak" in a hidden window: inside the noise (forest 47-73 ms new, 49-53 old; volcano 48-66 new, 50-68 old).
- Not done: no smoke or sparks rising from the vents; the volcano's sky is still one red sweep with stars; the Wilderness country was not touched.

## Pack v9: rivers and the Wilderness (owner 2026-12-29 "fix the rivers. they look like puddles that start on either side of the track", "fix the wilderness"; LIVE 2026-12-29)
- **What was wrong**: a stream was a wide pond on the trail (half width 13.6 m, a river 23 m) with two thin arms of 5 m that climbed and fell with the hills, 96 m long at most; where an arm climbed, the next point's bed filled the last one's, so the bed lay dry. The water's pattern was round blobs.
- **The course** (`land._arm`, streams and rivers only; lava and gorges keep the old code): one river from end to end. It comes down one side, crosses, and runs on down the side it pushes the bikes to (`flow` >= 0 = arm 1). Its level only ever falls with the current (3 to 50 cm every 4 m), it steers by the ground ahead (downhill with the current, up the valley against it, away from other stretches of the trail), runs up to 232 m or into the lake, keeps 62% of its ford width, and its bends are smoothed.
- **The valley** (`land._valley`): every spot of ground within 30 m follows the nearest point of the river (bed 1.5 m under the water, banks up to the old land), so water never climbs a slope or hangs over a hollow. Beside the trail only 13 m, as before.
- **The water** (`WATER_SHADER`): `UV.y` is metres down the river, `COLOR.g` half the width / 40, `COLOR.r` how steeply it falls. Everything is drawn out along the current and travels at 3 to 5 m/s; threads of foam ride it, more where it falls; clear over the stones at the bank, dark in the channel. The lake (`flow` 0) looks as before.
- **Wilderness**: needle litter in the grass (`litter` 0.75), young firs and larches, heather in purple and rust drifts, brown caps at the trail's edge, twice the ferns, more stumps, logs and dead trees.
- `tools/look_throttle.gd land:<course> water` also takes a picture from above and one further down each river.
- Checked: rivers on courses 1 (forest), 16 (wilderness), 7 (jungle), 10 (snow) at quality 2, 1 at quality 1, 16 at quality 0 and in Skull mode; lava on 12 unchanged. Frame time at quality 1 "weak": 88-107 ms new, 84-106 old on a busy PC.
- Not done: no rocks standing in mid-stream, no waterfalls; a river that meets another stretch of the trail still just ends there; the bikes' spray and the push are unchanged.

## Pack v10: rocks in the rivers and waterfalls (owner 2026-12-29 "add rocks in the rivers and waterfalls"; LIVE 2026-12-29)
- **Waterfalls** (`land._arm`): where the ground steps by more than 2.6 m, and one on each side of the trail whatever the ground does (40 m up the river, 58 m down it), at least 44 m apart, never where the lake is less than 3.4 m below. The level steps 3 to 4.5 m over 3 m of length, so it is a steep white cascade and not a free fall: the land grid (6 m) could not stand a wall behind one. An arm is now `[points, widths, falls]`; `falls` holds k where points k and k + 1 are the two ends.
- **Their water**: the two rows of the ribbon at a fall carry `COLOR.b` 1; the shader turns that white in ropes that race down, and it fades out over the next rows below.
- **Rocks** (`scenery._in_stream`, called from `_shore`): boulders standing half in the current beyond the trail's own width (never within 4 m of it: they have no collision), the water foaming round them at quality 1 and 2 (the depth rim); at each fall two big ones at the ends and five in the fall. `_spray` hangs mist over the foot of each fall (quality 2 only).
- `tools/look_throttle.gd land:<course> water` also takes each river's first waterfall from below.
- Checked: courses 1, 16, 7 (jungle), 10 (snow) at quality 2, 1 at quality 1, 16 at quality 0, Skull mode on 16; lava on 12 unchanged.
- Frame time at quality 1 "weak" on course 16, hidden window: 44-51 ms new, 42-70 old (noise).
- Not done: no free-falling water or cliffs; the rocks do not stop a bike (there are none on the trail); no sound of falling water.
- **First start** (2026-12-31): `warm_start.gd` (games-notes.md "First start without a freeze"). Every shader through `Fx._shader`; a new kind of StandardMaterial3D = a line in `PLAIN` (`throttle_game.gd`); the race is built in parts under one root, `world.race_root()`.
