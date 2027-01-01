# Stonewater (id `wolf_pack`) — 3D world notes

The engine (`wolf_pack_engine.gd`) runs the hunt on a flat map in world px; `wolf_pack_terrain.gd` is the
height / water / trail / forest data (65 x 49 cells of 3.5 m on the small maps). `wolf_pack_world.gd` only
SHOWS it in 3D (`S` = 1/64 m per px, `HS` = 16 m of height). The 2D HUD and marks are projected through
`world.screen_xy()` (returns `OFF_SCREEN` for points behind or beside the camera).

## Look pass 2026-12-13 (owner: "do the terrain, the scenery... several wolves, several animals")
- **Ground**: chunked mesh (`TCHUNK` quads) + `GROUND_SHADER`: grass / forest floor / trail / shore from the
  terrain's `info_image()` (r water, g trail, b forest), rock where it is steep, noise from one generated
  texture. Palette per map type in `LOOKS` (hills, valleys, highlands, marsh, badlands, tundra, ice).
  `ground_y()` = map height + small bumps; everything that stands on the ground must use it.
- **Rim**: `_build_rim` = hills `RIM_M` past the map edge with the same shader, so the land has a horizon.
- **Water**: one continuous sheet (`_build_water`, level per mesh corner in `_wl`, `water_y()`), ripples and
  shore foam in `WATER_SHADER`, mist particles at `terrain.falls`. Frozen maps have no sheet (ice is the
  shore colour, shiny). Mud is draped on the ground (`_build_mud`; `draws_mud` tells the game to skip its 2D one).
- **Scenery**: `_build_scenery` has its own recipe (the 2D `_make_chunk` list is no longer used in 3D): per
  32 m cell (`CELL_M`) a grove of two tree kinds from `BIOMES[type]`, trees on a ~4.5 m grid by forest
  density, willows by water, then a ~2 m grid of rocks under cliffs, logs, stumps, bushes, ferns, grass,
  flowers, reeds in the shallows (`Wheat`), lily pads. One MultiMesh per model per cell; trees / big rocks
  show to `VIS_FAR`, ground cover to `VIS_NEAR` without shadows.
- **Materials**: `_recolor` swaps every scenery material by its name (`PALETTE`, `MODEL_GREEN`); leaves use
  `LEAF_SHADER` (sway, per-plant tint from the MultiMesh colour, screen-door fade next to the camera so a
  tree never hides the wolf); wood / rock use a StandardMaterial3D with dither distance fade.
  Badlands tints everything warm (`_warm`).
- **Animals**: `COATS` (hero = 0, pack in turn), `COAT_RIVAL`, `COAT_BOSS` (+ glowing eyes for the boss and
  for rivals at night) via surface overrides in `_coat`; `_animate(act)` plays Attack (bite), Eating (herd
  grazing), Attack_Kick, Death; a carcass stays `CARCASS_S` seconds. Foxes (`foxes`, `_tick_foxes`) are
  scenery only: the engine does not know them, they bolt from the pack; white on snow maps.
- **Camera**: Behind = 5.8 m back, closer for a pup (stage scale); High = 58°.

## Air, scent, tracks, calm screen (2026-12-13, owner: "too busy... add mist, fog... smelling prey like a
## colored plume of air... following your leader like following footprints... add in more levels")
- **`wolf_pack_air.gd`** (a child of the world, `world.air`): everything in the air is IN the 3D world, one
  MultiMesh each. Mist cards in low / wet ground round the camera (re-laid when the camera changes a 12 m
  cell), motes (`CPUParticles3D` riding with the camera: pollen, leaves, fireflies, embers), the scent
  plume, paw prints, real tracks in snow (`add_track`).
- **Scent plume**: `engine.scent.pts` (the path to prey / rival / den) is drawn as a ribbon of coloured air
  (`RIBBON_SHADER`, a flat and an upright strip rebuilt every frame, streaks slide toward the goal) plus
  wisps and a slow cloud over the animal. Colours = the game's `SCENT_COL`. `engine.scent_lit()` /
  `scent_reach()` say how strongly and how far.
- **Paw prints**: when the path's kind is `"goal"` (the alpha called you somewhere: an order with a marker)
  the path is laid as her prints instead, anchored at the goal so they stay put, with a circle of prints at
  the marker (gold for a "hold"). They need no Sense: `engine._scent` stays on while `order_marker()` exists.
- **Sense**: `world._sat` drains the picture (`env.adjustment_saturation` 1.05 -> 0.3); the plume shaders
  get `sat` and push their colour back, so scent is the one coloured thing. `game._focus()` (0..1) fades in
  what only shows under Sense.
- **Skies**: a mission's `"sky"` (`dawn`, `day`, `dusk`, `overcast`, `night`) picks light, sun angle, haze
  distance, mist amount and motes from `world.SKIES`; `_mood(snowy, sky)` mixes it with the map type
  (marsh keeps its mist, badlands gets embers, snow keeps the cold). Night has a full moon in `SKY_SHADER`.
  No `"sky"` = day, or night for night maps and raids (`sky_id()`).
- **Calm screen**: always on = the moon emblem only (howling head; red ring health, thin gold ring stamina
  while not full) and ⏸. Hunger = five paws, shown when it changes or is under 45. The goal line shows 6 s
  when it changes (during orders it is the alpha's call). Under Sense: the map, place names, role marks,
  post paws from far, all prey marks. The map stays up in missions with a scout / mark goal. Rivals keep a
  small cross when near; a fleeing animal's stamina bar shows only for the one nearest the hero.
  View and zoom buttons moved to ⚙ Options (`_add_options`), keys V / Z still work. The Sense button
  carries its cooldown ring. Gone: the three labelled bars, rank line, order line, command / Sense /
  Pounce line, in-play quote, 2D scent dashes, the order ring, the 2D leaf motes.
- **Missions**: 25 in 6 acts (c17-c25 new: one each in acts I, II, two in III, two in V, three in the new
  act VI "The Elder", rank 5). New maps Mistwood (valleys), Emberfall (badlands), Starcrag (highlands),
  Reedmere (marsh: its south-east is cut off by water, keep things north of y 2600 or test with
  `terrain.path`). `_rank()` never drops when a mission is added to an earlier act.
- Scent posts stand as stumps in 3D (`_build_places`); the 2D flag is a paw over them.

## Models
`games/wolf_pack/models/` (60 `.glb`, ~10 MB): Quaternius Ultimate Nature + Ultimate Animated Animals (CC0),
copied from the owner's library `D:/dev/3d` (`CATALOG.json` lists every pack). To add one: copy the `.glb`,
run Godot once to import, name it in `BIOMES` / the scenery lists. `tools/probe_wolf_models.gd` prints each
model's size, materials and animations. The three Sketchfab wolves in the library are not used: two are
static, one has a single animation (the pack needs walk / gallop / idle / attack / death), and they are CC BY.

## Pictures and speed
`tools/shot_wolf_action.gd -- <out> c12@0@2@herd ...` (mission @ view @ zoom @ herd|water|fall|fox|scent|nose;
`scent` runs along the plume, `nose` the same with Sense held on) saves frames and prints fps. On the dev PC
(Intel UHD 600) old world 5-8 fps, look pass 6-14 fps, with the air 9-13 fps. Not phone-tested.

## Not built
Cloud save, the browser description (`hub.py todo wolf_pack`; no Skull mode: owner). A wolf-themed command wheel
and result screen (still the plain kit look). Sable's real tracks (the prints are laid along the route, not
where she actually stepped).
New huntable species (the library also has Horse, Cow, Donkey, Alpaca, Husky, Shiba), birds, swimming /
wading animation, a 3D Landing picture.

## Owner round 2026-12-13 (second)
- Every trail (scent plume, the alpha's paw prints, the pup's guide) shows only after a Sense and for `SCENT_SHOW` 5 s after it ends; a mission no longer opens with a free Sense. `guide_scent` is still read from the data but lights nothing.
- Result card = the game's own `_show_result` (moon art, paw-print stars, promotion, quote). No PanelContainer inside, so GameInfo adds no "See board". Its text for tests: `end_dialog.get_meta("text")`. The time, the mission outro and "Renown +n" are not shown any more (owner).
- Command wheel: moon + `_wolf_head` in the centre, paw print on open calls, three claw marks on locked ones. The emblem top-left is the same wolf face; its red ring = health.
- Computer (`_desktop()`: `pc` feature, no touch screen): no Pad, four small buttons bottom-right (`pc_keys`: Bite Space, Sprint Shift, Sense E, Howl Q), click or key. `WOLF_TOUCH=1` shows the phone Pad on a PC.
- Map 250 px wide, the hero is an arrowhead that turns. Howl tap plays `wolf/howl_lone` (`howl_short` is a yip).
- Sizes (m, nose to tail): wolves 2.0, hero 2.2 x (0.38 + 0.62 x stage scale), boss 2.7; deer 1.7, weak elk 2.1, stag 2.5, horse 2.5, bison 3.1.
- Gait follows the seen movement (`_animate` keeps the last position), so animals nudged without a velocity walk too.
- More prey: `E.HERD_K` 1.4 on every herd, quick maps 4 herds, new species `horse` (model Horse.glb; maps valley, ridge, emberfall and quick maps).
- Shot tool modes added: `@horse`, `@wheel`, `@win`, `@lose`.

## Owner round 2026-12-13 (third)
- Owner art lives in `D:/dev/Minigame Art/wolf` (not `d/dev/minigame/wolf`): Landing picture -> `games/wolf_pack/art/landing_bg.jpg` (kit cfg `art` + `landing_art`, `hide_title`; the picture is moved down 130 px so the corner buttons clear the painted name; quote and drawn logo commented out), howling wolf -> `art/howl.webp` (result card) and `art/howl_head.webp` (emblem, wheel centre; `_wolf_head` is the fallback). The hub tile / hero pictures are APK-side and were not changed.
- Following the alpha: `E.alpha_trail` records her real run (a point per `ALPHA_STEP` 56 px, not saved); for a `goal` scent `scent.tracks` is true and `scent.pts` = her trail from the point nearest the hero to where she is. `Air._lay_tracks` puts one print per point; the ring of prints shows only once she stands at the marker.
- Howl Point is solid: `E._round_rock` (radius `LANDMARK_R` 105 px) inside `_move`, for every animal.
- Bite: `E.bite_target()` = nearest in `BITE_REACH` 95 px, facing / weak / tired count as closer. `_draw_bite_hint` rings it (amber fresh, green tired) with the words; the white arc is the hold. Hold breaks past `HOLD_REACH` 140.
- Sneak: input `sneak` (C switch, Ctrl held, the Sneak button; a sprint ends it). Speed x0.45, prey notices at `SNEAK_ALERT` 0.22 of its alert distance (the pack creeps too), a Bite on an animal that has not noticed = ambush (-60% stamina). Wolves go belly-low.
- Attack look and sound: the hero plays Attack again and again while it holds (it only did against rivals before), turns on the animal and tugs; the animal plays its hit-react. Sounds `wolf/attack` on the bite, `wolf/snarl_growl` / `snarl_grumble` every 0.62 s while holding.
- Howl: `_howl()` = `wolf/howl_lone` +2 dB, head back 2.4 s (`howl_pose`), rings, and the pack answers 1.1 s later (`howl_pack_medium`, faded out after 3.2 s).
- Screen: the wolf icon is a button (`emblem_btn`) that brings out Pause and Options (`menu_pop`, 5 s); the corner pause button is hidden; GameInfo's floating ? tab is freed in `_process`. Words "Health n%" and "Hunger" show beside the ring and paws for the first 9 s, on change and under Sense.
- Shot tool: a `landing.png` every run, modes `@sneak`, `@howl`, `@bite`, `@menu`, `@options`.
- Opening words: one short line per mission from `START_LINES` in `wolf_pack_game.gd` (centre, 4.5 s, new missions only). The goal list stands top right under "Mission:" (always faintly there, bright on change and under Sense); goals read "Catch prey: 0/2". "Prey found! Howl at the den" shows only in missions with a `report` goal.
- Command wheel = a paw print (`_wheel_items`, `_wheel_label_rect`, `_draw_wheel`, `_paw_big`): with more than 4 open calls all seven hang on spokes off an arc round the paw (the owner's sketch); with 4 or fewer they sit on the toes (not seen in play: an alpha has all seven). Opens by holding Howl (Q); the PC Howl button says so for an alpha.

## Owner round 2026-12-13 (fourth; not published)
- Speed: hills cost at most 10% (`SLOPE_MIN` 0.9, `SLOPE_K` 1.2), shallow water nothing (`WADE` 1.0, a `splash` event on entering), deep water `SWIM` 0.8. Out of energy = `spent`: half speed, no sprint, until energy is back to 50% (`SPENT_UNTIL`).
- Bite is also Jump (`_bite` on a fresh press, `_leap`, `jump_h`): nothing within `JUMP_REACH` 330 px = a hop; an animal or rival inside it = a leap onto it (15% of its stamina; 40% for a sprinting Tracker, the old pounce; 60% out of a sneak); held = the hold as before.
- Sense has no cooldown.
- Every howl calls `engine.howl_tap()`, the pack answers, and `_draw_pack_marks` shows each packmate for 7 s (ring + name + metres, or an arrow on the screen edge).
- Missions are chains of stages: the order kinds grew by `feed` (stay by `last_kill_p`), `mark` (n posts in total), `rivals` (drive off n; `_order_rivals` brings strangers in if the land has too few), `den`, `howlpoint` (howl there), and `bite` takes `sp`. The alpha's missions (c12-c25 except the den sieges) and the scout's are chains too; with the player as alpha the pack never commands itself. Pars doubled. `tools/test_wolf_pack.gd` `run_orders` plays every chain to a win.
- Not built, asked by the owner the same day: one growing open world (den in the middle; snow mountains N, tundra E, forest W, river + cabin + farmland S; passes that open land), a map screen with marks, small game (rabbits, fish), thirst, day/night clock, skills, the tutorial first mission, an achievement for one of each animal.

## Open world, first slice (2026-12-13; not published)

The owner's brief, decisions and idea bank: `docs/wolf_pack/OPEN_WORLD_BRIEF.md` (read it before the next slice).

- **Landing**: "Roam Stonewater" (plays at once, `_start_world`) / Campaign / Quick Mission. The ⚡ Quick Mission
  line left the Landing (one PLAY + two more); the old Campaign stays as it was.
- **One land**: `Data.MAPS.home` (8192 x 4608 before the x3.5 stretch, type hills), den in the middle, hand-placed
  pond (`lakes`), a ridge (`ridge: {x, gap}`, drawn by the terrain) with one pass. `regions` = closed lands:
  `{id, name, rect, pass}`; the engine's `_gate()` stops every wolf at a closed rect (the ridge itself is only a
  look), and walking up to the pass opens it (`open_region`, event `pass`). First region: Westwood (west).
- **Free play**: `Data.WORLD_MISSION` has `free: true`: `_check` never ends the game. Saved on its own in
  `user://wolf_pack_world.json` (`{n: tasks done, engine}`) as well as the usual resume file; Restart reloads it.
- **Sable's tasks**: `Data.WORLD_TASKS` (w1 lesson, w2 fishing, w3 scouting, w4 the pass, w5 Westwood hunt), each an
  order chain like a campaign mission. Sable (the leader packmate) waits by Howl Point; a howl beside her
  (`engine.sable_near()`) gives task `world_n`. The last order emits `task_done`; `Data.world_rank(n)` raises the
  rank (0, 1, 1, 2, 2, 3) and `engine.set_rank` adds the wolves and abilities without a restart. New order kinds:
  `drink`, `sense`, `fish` (n), `pass` (region).
- **Needs**: three bars by the emblem (hunger, thirst in the open world only, energy); the paw row is switched off,
  not removed. Thirst falls 0.2/s (0.32 sprinting), fills by standing still in water, and low thirst halves energy
  regain.
- **Small game**: species `rabbit` (`small: true`, `food`): one bite, or a leap; a fresh, fleeing rabbit dodges the
  leap (sneak up, or tire it). It does not count as a pack kill, is never "spotted", and only the hero hunts it.
  Drawn from five spheres in `world._rabbit()` (no rabbit in the model library). Fish: `MAPS.home.fish` pools
  (moved into water by `terrain.wet_spot`); Bite in the ripples, 65%, a pool rests 40 s.
- Tests: `tools/test_wolf_pack.gd` "the open world" block (gate, every task chain, rank growth, save, drinking,
  rabbit). Screenshots: `world` / `world2` ids with `@rabbit @pass @fish @sable`.
- **Not built** (all in the brief): north / east / south lands, cabin,
  farm and farmer, other small prey, carcass scavenging, den interiors and den types, one-of-each achievement,
  collectibles, wind, seasons, migration. Campaign progress does not carry into the open world.

## Open world, second slice (2026-12-14; not published)

- **A quarter bigger**: `MAPS.home` has `"grow": 1.25`; the engine's stretch is `map_k` = `WORLD_K` x grow (10240 x
  5760 before `WORLD_K`), so every spot in the map and in Sable's tasks moves out with it and the numbers in the
  data stay as they were. A save carries `k`; an older save's positions are multiplied on load (the wolf is put on
  dry ground), its fog is dropped (size differs).
- **Day and night** (open world only): `engine.clock` 0..1 (0 = sunrise), `DAY_LEN` 720 s, night from `NIGHT_FROM`
  0.66 to `NIGHT_TO` 0.95, `day_n` counts dawns; events `night`, `dawn`. At night prey notices a wolf from
  `NIGHT_ALERT` 0.75 of the distance. The sky: `world.set_clock` mixes the four hour looks of `SKIES` along
  `CLOCK_KEYS` (`_mood(.., apply = false)` works a look out, `_apply_sky` sets it); motes do not change with the hour.
- **Skills by use** (open world only; owner's five): `engine.skill_xp`, `skill_level(id)` 1..10 (level L at
  `SKILL_STEP` 40 x (L-1) x L / 2 points), `_train(id, pts, ev)`, event `["skill", id, level]`. Agility: +4 a jump,
  +5% jump reach and +3% hop speed a level. Strength: bites, kills, fish; +6% bite. Speed (shown as "Swiftness":
  the word Speed is a card game's name in es.json): 1 a second of sprint; +1.5% speed. Sneak: creeping inside 55%
  of a prey's alert distance, +8 an ambush; prey notices 5% later a level. Pack: howl (every 20 s), each order done,
  pack kills; rally +0.5 s and packmates +1.5% a level. Shown on the map screen (row under the land, with the day).
- **One of Each** badge: stat "Kinds of prey caught" = `engine.kills_by.size()` in the open world (deer, elk, bison,
  wild horse, rabbit, fish = 6).

## The clean screen: compass, bars, map (2026-12-13; not published)

Owner: "more like skyrim ... not much on the HUD, its clean" (two reference pictures: a play screen with only a
compass strip and thin bars, and a full-screen map with small white signs). Same layout idea, own look. On in every
mode (`CLEAN_HUD` in `wolf_pack_game.gd`; the old emblem rings, needs bars, paw row and corner map are switched off
by it, not removed).

- **Places** (`engine.places`, built by `_build_places`): den (known from the start), Howl Point, each lake
  ("Watering Hole"), waterfall, fishing pool, pass, and in the open world the rivals' den. Reaching one
  (`PLACE_REACH` 420 px + its radius) sets `found`, emits `["found", id, name, kind]` (the game shows
  "DISCOVERED / name", plays a sound, saves). Saved as `found` ids.
- **Compass** (`_draw_compass`): strip top centre, shows the half turn ahead of the camera (`_heading()` from
  `world.forward2()`). N E S W; places within `COMPASS_RANGE` 6500 px, dark until found, then `PLACE_COL`, bigger
  when near; a gold mark for `_quest_spot()` (the order marker, or Sable when a task waits) that sticks to the
  strip's end when the way is behind. Under it: name + health of the animal held or chased, or a rival within 520.
- **Bars** (`_draw_bottom_bars` / `_hud_bar`): health middle, energy right, hunger left, thirst above hunger (open
  world only). Each fades in only while it matters (not full / low / just changed / Sense on / first seconds).
- **Map** (`_toggle_map`: M, Tab, the Map key label, or a tap on the compass; `_draw_map`): the whole land from the
  first day (its own 360 px picture from `terrain.map_color`; the old `map_cols` samples every 32 px and covers only
  a corner of a land this size), closed regions shaded, signs and names only for found places, the gold mark, the
  wolf's arrow. The engine does not step while it is open. `hub pause` closes it.
- A new place kind = one line in `_build_places`, a colour in `PLACE_COL`, a shape in `_place_icon`.
- Still on screen besides these: the wolf-head menu button (top left), the "Mission:" lines (top right), the key
  labels on a computer.

- **Landing (owner, later the same day)**: only "Start new world" (asks before erasing a saved world) and the kit's Resume line (`save_path` = `WORLD_PATH`), plus Options. Campaign and Quick Mission keep their code but have no Landing line; the key labels left the play screen (Options -> Controls lists them); health mends 1 per `HEAL_EVERY` 5 s while hunger and thirst are over half.

## Turning (pack v19 LIVE 2026-12-15, owner: "the animal turns a lot, then the camera turns to catch up")
- Cause: in the Behind view the stick is read from the camera, so a sideways push snapped the wolf 90°, the camera
  swung after it, and the same push then pointed further round: a spiral.
- Now `game._turn_limit` turns the wolf toward the push at most `TURNS[turn_i]` °/s (Gentle 75, Medium 115 = default,
  Brisk 170, Instant = the old snap), x `TURN_STILL` 1.8 when standing; pushed straight back it keeps the side it
  started on. ⚙ Options -> "Turning", saved with view / zoom in `user://wolf_pack_view.json` (`turn`). The High view
  (north up) is not limited. Camera follow 3.0 (was 2.2) so it lags less.
- No Skull mode for this game (owner 2026-12-15): `hub.py` `NO_SKULL_MODE`.

## The North, extras, gamepad, browser text (2026-12-16; not published; owner: "add the browser description,
## make sure its ready for the joystick, start building that missing land and adding in extras to find, hunt and eat")
- Browser text: `manifest.json` wolf_pack `desc` / `desc_es`.
- **The Snowpeaks (north).** The home map grew 2560 units on top (`"north": 2560`, h 7168); everything old moved
  down by that much (den, landmark, tasks, herds). `terrain.build` keeps the old land bit-for-bit: the core noise
  image is made exactly as before (`get_image` normalises over the whole image, so it must not grow) and the north
  rows use `get_noise_2d` scaled by the core's min/max; core fractions (rivers, lakes, `trail_more`) map through
  `core`. `_north_height`: a wall of peaks with a gap at `north_land.pass_x`, an upland behind, peaks at the top.
  `terrain.snow` (info picture alpha) whitens the ground in `GROUND_SHADER`; snowy cells take tundra trees, snow
  rocks / bushes (`_build_scenery`), frosted-green leaves. Deep snow (`snow_at > 0.5`) off the trail slows.
  Region `north` closed until its pass (5080, 2520) is marked. Frost Cave (3600, 1100): rest = heal + energy.
- Old saves: `to_dict` stores `north`; `from_dict` moves positions down by `mapd.north - d.north * kf`.
- **Extras** (`engine._extras`, `_eat_berries`, `_restock` at dawn): 12 finds (antler / skull / feather / bone, walk
  up to keep, glow under Sense, stat "Things found", badge Keeper of Bones), 3 old kills (stand still to eat, meat
  45), 5 berry bushes (Bite with nothing in reach, 3 berries, BushBerries_1 / Bush_1 model swap), snow hares
  (white `_rabbit(true)`), grouse (`_grouse()`, self-made, bursts up and flies low while fleeing). Dawn refills
  meat and berries and brings dead animals back away from the wolf. Tasks w6 "The Snowpeaks", w7 "What the Land
  Gives". New order kinds `berries`, `scavenge`, `find`. Clear ground round the cave mouth, kills, bushes, finds.
- **Gamepad**: on PC the first pad press shows the shared Pad (it reads the controller; `joy_map` B = Sprint) and
  `_joy_extras` adds Start pause, View map, LB sneak, RB zoom, R3 view, right stick orbits the camera
  (`world.orbit`, auto-follow waits 1.4 s), Y wheel picks with the left stick + A. A mouse click hands back.
  Not tried with a real controller yet.
- Tests: "the North and the extras" block in `tools/test_wolf_pack.gd`; screenshots `world2@..@northpass|north|cave|
  hare|grouse|kill|berry|find`.
- **Still not built** (then): east tundra, south farmland, river cabin, den
  interiors, wind, seasons, migration, cloud save.

## The steppe, Millbrook, bears, people, weather, the den's things (2026-12-16, second round; owner: "build the
## areas, making each section harder and harder... dangers for the wolf, like bears and humans... collectables to
## furnish the den... humans more active during the day... all types of wildlife... weather of all types")
- **Map**: home `w` 11776 / `h` 9728, `"east": 3584` (the Greymane Steppe), `"south": 2560` (Millbrook). The old
  land keeps every cell (`terrain.core_gw` / `core_gh`; outer cells from `get_noise_2d` scaled by the core's
  min/max; only the trail and road crossing the seam differ, 10 cells). East/south need no save offset (they grow
  right and down); the fog of an older save is copied into the bigger grid (`fog_w` / `fog_h` saved now).
  `_east_height`: a hill wall at the old edge with a gap at `east_land.pass_y`, open rolling grass, snowy peaks
  north. `_south_height`: low hills with a road gap at `south_land.pass_x`, flat farmland, level spots for the
  buildings and fields. `south_land.road` (4 polylines) is stamped into the trail mask: farm, cabin, mill, camp,
  tower, bridge. `south_land.river` is a fixed river (little wiggle). New lakes in `lakes_more` go AFTER the auto
  lakes (place ids are saved by order).
- **Difficulty by land**: valley (easy) -> Westwood -> Snowpeaks (cold: hunger burns twice as fast at night or in a
  blizzard on snow) -> Greymane Steppe (no cover, caribou alert 600, wind strongest, grizzly, Greymane pack + boss)
  -> Millbrook (hunters with rifles by day, dogs, the farm's alarm). Tasks w8 (rank 3), w9 and w10 (rank 4).
- **`wolf_pack_wild.gd`** (engine side, open world only; `engine.wild`): bears (sleep at night in their den, roam
  and eat den-side berries by day, warn -> charge -> swipe; bitten to 35 % they go home until dawn; "bear_off" +60
  XP), hunters (road patrol by day, sight cut by sneak / forest / fog / rain / dusk / night, aim 1.5 s then a shot
  of 30, hit chance lower on the run; dusk at the camp fire, night asleep, storms send everyone home), farmers and
  the woodsman (work their round, shout at a wolf near -> alarm), farm dogs (bark, chase, nip; bitten run home),
  `alarm_t` (a farm-animal kill or a shout calls the hunters for 100 s), weather (clear / cloudy / fog / rain /
  storm; on snow rain falls as snow and a storm as a blizzard; lightning), wind (`alert_k`: downwind prey smells
  the wolf sooner; fog / rain hide it), the den's eight things (walk over to carry, deliver at the den, Ash asks
  for them one by one as lands open; each thing home mends a resting wolf faster).
- **Sleep cycles**: `Data.ACTIVE` + `Data.activity(sp, clock)`: a resting animal hardly moves and notices 35 %
  less. Far animals (2600+ px from every wolf) step every 4th frame (the land doubled; step cost 6.5 ms, was 9.7).
  Boar and musk oxen stand and charge while fresh (`fights`). Rival packs refill at dawn away from the wolf.
- **`wolf_pack_wild3d.gd`** (3D): buildings from boxes + PrismMesh roofs (farmhouse, red barn, silo, log cabin,
  stone mill with turning wheel, watchtower, bridge), Kenney Nature Kit props (tents, campfire, log stack, stump,
  pumpkins, corn and wheat fields as MultiMesh, sign, fence), windows glow from dusk, chimney smoke, camp fire +
  OmniLight from dusk; people (Quaternius UAC baked by `tools/wolf_pack_people.gd`, hunters with a rifle on
  `Fist.R`); bears, sheep, boar, hens made in code (`make()`, legs swing by speed; a warning bear rears on its
  `inner` node); Husky dogs, Cow, musk ox = Bull recoloured, caribou = Stag recoloured; scenery-only wildlife round
  the hero (eagles circling, crows / songbirds that burst up, squirrels that dash up trees, butterflies, ducks
  on lakes, bats at night); weather look over `world.sky_v` (cloud, darker light, fog closing to 42 m, rain
  particles round the camera, lightning). Clear ground round sites, bear dens and den things.
- Game: banners for every new event, Ash's line under the mission, red aim line + "!" over an aiming hunter, ring +
  health bar over an angry bear, ring over the thing Ash asks for, wind arrow by the compass, lightning flash,
  rain loop sound (`weather/thunder_rain`), roars / barks from the shared library (no gunshot in it: metal_heavy).
- Achievements: still exactly 1000. "Quick missions won" moved to NO_TIER_BADGES (no Landing line; 220 points out
  of reach) and paid for Every Kind, Collector, Bear Chaser, Bear Wise, First Furnishing, Home Sweet Den, Far
  Wanderer, Weathered, and +5 back on Border Keepers, One of Each, Keeper of Bones.
- Tests: "the second round" block in `tools/test_wolf_pack.gd`; screenshots `world2@0@2@site_farm|site_cabin|
  site_mill|site_camp|site_tower|site_bridge|site_pasture|bear|hunter|dog|steppe|thing|denfull|sheep|cow|boar|
  muskox|caribou|chicken[@rain|storm|fog|cloudy|night|dusk]`.
- **Still not built**: cloud save, den interiors (the things lie round the den mouth), seasons and migration,
  swimming animation, people's voices / a real gunshot sound, eagles that hunt. Not hand-played, not phone-tested.

## Fireflies and skittish bugs (2026-12-16; not published; owner: "add fireflies... any flying bug, when you
## get close, it starts to fly... fly around in a small area for a few seconds then take off hurriedly... chasing a
## butterfly could be an achievement")
- `wolf_pack_wild3d.gd`: 28 fireflies (`FIREFLIES`) from dusk to the end of the night (clock 0.6-0.97), not in
  rain / storm or on snow: an additive glow card that faces the camera and blinks by scale (cheap: no lights).
  Some rest in the grass (dim), most drift round a home spot; bigger in fog. The owner will say why fireflies later.
- `_bug_scare()` (butterflies + fireflies): a resting or drifting bug that the wolf comes within 6 m (5 m for
  fireflies) of flits round its spot for 2.5-4.5 s, then shoots off away from the wolf and up (state 1 rest,
  4 drift, 2 flit, 3 flee, 0 put down again). Two in three butterflies now rest on a flower.
- Chase: a wolf on the move (speed > 110) that stays within 4.5 m of a flitting / fleeing butterfly for 1.6 s
  calls `game.butterfly_chased()` (banner, stat "Butterflies chased"; once per butterfly). Badge Butterfly
  Chaser (1 chase, 10 points); Collector 35 -> 25 to stay at 1000.
- Screenshot mode `@bugs` (+ `@dusk` / `@night`) puts the bugs just ahead of the wolf.
- Not built (then): dragonflies, bees, moths; a firefly light that lights the ground; no sound for bugs.
- Pack v21 LIVE 2026-12-16 (the above).

## Dragonflies, bees, moths; the intro film (2026-12-16; not published; owner: "add dragonflies, bees and moths
## too" + "D:/Dev/hub/Wolf Cub and the Fireflies.mp4 video for intro!")
- Dragonflies (4): by day over water within ~2200 px (`_water_near`), hover then dart to a new spot round home.
  Bees (8): by day in meadows (not forest > 0.5, not water), buzzing tight loops round a flower. Moths (8): at
  night round the lit farm / cabin / mill / camp (`_lamps`, filled in `_build_site`) when one is within 2400 px,
  else fluttering over the grass. All three go through `_bug_scare` (flit, then off). Only butterflies count as
  a chase. Models are made in code (`_dragonfly`, `_bee`, `_moth`).
- Fireflies a little smaller (glow card 0.55 m).
- Intro film `games/wolf_pack/intro.ogv` ("Wolf Cub and the Fireflies", 15 s, ends on the Viral logo; 1280x720
  Theora q5 + Vorbis q3, 4.4 MB; CREDITS entry). Played by `scripts/games/wolf_pack/intro_film.gd` (copy of
  Beached's) when the game is opened from the hub; tap or Skip ends it. Stonewater's copy skips a reload within
  8 s (Beached: 2 s) because this scene is slow to reload. `tools/shot_wolf_action.gd` sets the meta so shots
  have no film.
- Not built: bug sounds (buzz, wings); bees have no hive; a firefly light that lights the ground.

## The big land, Skyfang, places, Display (2026-12-16, third round; not published; owner: "the map needs to be DOUBLE
## the size. MUCH MUCH BIGGER... a way to adjust the graphics... Undiscovered locations shouldn't be displayed as map
## markers... a HUGE mountain... perhaps breaking it up into 5 parts, that load individually")
- **Twice as wide and long**: `MAPS.home.grow` 1.25 -> 2.5 (~1.6 x 1.3 km). Old saves scale with `k` as before.
- **Loading in pieces** (instead of 5 hard parts with a load between them): `wolf_pack_world.gd` builds the whole land
  once as a coarse ground (`COARSE` = a corner every 4 grid steps, 6 m) and coarse water; the full-detail ground (with
  a `SKIRT` round its edge), water and every plant cell are built only round the wolf (`_stream`: nearest first, ~5 ms a
  frame, everything at once on a new world or a jump of 60 m+) and dropped behind it. Water levels are worked out per
  corner when first asked (`_wlevel`, kept in `_wlc`). Place props ride in the plant cell they stand in (`_cell_props`).
- **Display** (⚙ Options, game part): Quality Low / Medium / High (ground cover range and amount, shadows, 3D render
  scale 0.75 on Low, MSAA off on Low) and View distance Near / Medium / Far / Very far (trees, camera far, haze), in
  `world.QUALITY` / `VIEW_DIST`, saved in `wolf_pack_view.json` (`gfx`, `dist`). From ~40 m up the haze opens and the
  camera sees up to 6x further (`ALT_FAR`, `_altitude`, `world.high()`): from the summit the whole land lies below. The
  weather (`wild3d`) now starts its fog from the world's `fog_b` / `fog_e` (it used the sky's raw numbers every frame,
  which undid the view distance and the height) and stands below the summit.
- **Map fog picture**: repainted only for the cells just uncovered (`engine.revealed_new`; whole only when
  `revealed_gen` changes: a new land, a load). A whole repaint every 0.5 s cost ~0.5 s on the doubled land (2 stutters a
  second). An older save's fog is stretched with the land (each seen old cell paints its block), not copied 1:1.
- **Trap**: `engine._stretch` multiplies every map key named `"h"` (and w / north / east / south) by the map's scale:
  Skyfang's height is `"top"` (as `"h"` its 8.5 became 74, a flat mesa at the 11.0 clamp).
- **Speed** (dev PC, Intel UHD 600, 1280x720, standing / running in the open world, scratch bench): master v22 97 ms
  median, p95 184 ms; this round Medium 98 / 103 ms (running 107 / 117), Low ~79 ms median.
- **Skyfang** (`north_land.peak`): a ~135 m mountain in the north-west of the Snowpeaks. `terrain.sheer` marks its flanks:
  wolves cannot scramble up there (`engine._move_free`), the path grid treats it as solid; only the spiral trail
  (`terrain.peak_trail`, 3.25 turns) climbs, joined to the Frost Cave by `trail_peak`. The summit is a place with a view
  of 45% of the land's width. Its top tenth is a low dome so the last walk up is a slope (trail never steeper than 0.25
  of a height unit a cell; tested).
- **Places** (`wolf_pack_places.gd`, `generate(terrain, map_d)`; on maps with `"poi": true`): landmarks, lookouts, old
  dens (rest like a cave), hidden caves, rival packs (+2 wolves each), hunters' camps (scraps to eat), springs (drink
  without wading, mend a little), rare plants (Bite: +35 health, once a day), border marks (also scent posts), old
  kills, hunting grounds on the map's herds, migration routes (with a big herd), fish pools, berry bushes, 110 more
  collectibles (`finds`), 30 encounters and 30 secrets (encounter i shows secret i). Same seed = same places; new herds,
  fish, finds, kills, bushes, posts and rivals go after the map's own. Tiers: major / minor / ground (KIND_TIER).
- **Discovery**: a place has `found` (walked to; majors from 2.8x the reach, `REACH_K`) and `seen` (on the map). Only seen places are on the map and the
  compass. A landmark / lookout / the summit shows every not-hidden place within its `view`; opening a land shows its
  landmarks; an encounter shows its secret. Under Sense a faint ring marks a hidden encounter or secret near by.
- **Map**: zoom 1-6 (wheel, pinch, + / −), drag to move, ◎ back to the wolf, ✕ closes (a tap no longer closes it);
  a tap sets your mark (pale blue pin, also on the compass), tapping it clears it; saved (`marker`). Labels for major
  places, for all when zoomed in; kept collectibles as small dots; Skyfang's trail once its foot or summit is known.
  Redrawn only when something changes (`_map_dirty`). Gamepad: left stick moves, RB / LB zoom, A sets the mark.
- Stats Places found, Encounters, Secrets found (no new badges: the 1000-point cap).
- Tests: "the big land" block in `tools/test_wolf_pack.gd`; screenshots `world2@0@2@poi_<kind>|mountain|peak|map|mapzoom`.
- (Then) not built: herds that walk their migration route, encounter animals in 3D, den interiors, place badges. Done
  in the fourth round below.

## Migration, encounters in 3D, den hollows, place badges (2026-12-16, fourth round; owner: "fix what's missing, adjust the achievement points")
- **Migration** (`wolf_pack_places.gd` `_route`, engine `routes` / `_migrate`): each of the 4 migration places has a
  route of 5 stops in its land (place key `route`); its herd's home walks it by day at `MIGRATE_SPD` 34 px/s, there and
  back, resting at night; the animals follow (within 260 px they wander, beyond it they walk on together). Saved
  (`routes`: stop, direction, home / map_k). Map: the route is a dashed line once the place is seen, the herd a gold
  square once found. A crowded land gets a smaller clear ring rather than no route.
- **Encounters in 3D** (`wolf_pack_meet3d.gd`, `CAST`: one scene per `Places.ENCOUNTERS` entry, same order; a test
  keeps the sizes equal): library beasts (Wolf, Deer, Stag, Fox, Husky, Bull), wild3d's made-here ones (bears, new
  `badger` / `otter`, birds, moths, bees) and simple things made in code (snare, trap, bones, cart, standing stones,
  bell, tusk, paw stones, aurora). Built within view distance + 40 m, freed beyond 1.4x. Before meeting, the animals
  idle (stags shove, cubs tumble, grouse dance, salmon leap); once met they walk or fly off for 7 s and are gone; the
  things stay. Scenery is cleared 380 px round each encounter (`CLEAR_R`).
- **Den hollows** (engine `hollows`, `hollow_at`, `_hollow_walls`; 3D in `wolf_pack_meet3d.gd`): the home den, the 7
  old dens and the 5 hidden caves of the big land are chambers (r 190 in, 300 out) inside a rock mound with one mouth.
  The wall stops only the wolf (not the pack or prey); in through the mouth the roof (turf-topped dome) lifts off.
  Inside: earth floor, a warm glow (blue in caves; brighter at night), bones and fur in old dens, drips / icicles in
  caves, a grass bed in the home den. The old boulder ring and cave heap are skipped where a hollow stands; the den's
  log and stump moved outside. Maps without places (old missions) have no hollows.
- **Badges, 1000 points re-split** (`wolf_pack_help.gd`): the generic tiers of "Missions won" (220 points, mostly
  replays) are off (`NO_TIER_BADGES`, also "Missions done", "Skyfang climbed"); in their place First Mission 10,
  Seasoned (10 won) 20, The Whole Tale (25 missions done) 40, Pathfinder (25 places) 15, Cartographer (150) 35,
  First Encounter 10, Tale Gatherer (30) 30, Secret Finder 10, Keeper of Secrets (30) 30, Top of Skyfang 20 = 220.
  `hub.game_xp('wolf_pack')` = 1000. New stats: Missions done (highest count of story missions done), Skyfang climbed.
- Tests: migration (walks > 15,000 px in 10 min, herd keeps up, rests at night, saved), hollows (count, back wall
  stops, mouth lets in), CAST size. Screenshots `world2@0@2@enc<N>`, `@inden`, `@inold`, `@incave`.
- **Not built**: a den hollow is only a room (no sleeping inside, no pups' corner); encounter animals have no sound;
  migrating herds do not cross rivers on purpose. Not hand-played, not phone-tested.

## Round 5 (2026-12-17): sleep and bedding, den shelf, sounds and music, wolf life, trees, frame rate
- **Bedding and beds** (`wolf_pack_bed.gd`): grass / moss / boughs / down lie about the land (patches), a kill leaves
  a fur tuft (240 s). Bite by one to carry it (one at a time), walk into the home den and it goes into the bed.
  Grass bed (3 grass), Moss bed (+3 moss, 2 boughs), Fur bed (+4 fur, 2 down). The home den feeds and waters.
- **Sleep** (💤 button, R, D-pad down): only at night or worn out, not near danger. Tiers: open (+35% hp, no bonus),
  den, Grass, Moss, Fur bed; each wakes "Rested" for longer and stronger (`SLEEP` table): hunger / thirst / sprint
  cost x (1 - 0.5r), stamina regen x (1 + r). Night passes to dawn. Stats Nights slept / Best sleep / Best bed;
  badge The Softest Den 15 (Cartographer 35 -> 20; still 1000).
- **Den in 3D** (`wolf_pack_meet3d.gd`): bed grows by tier, meat pile and pool, a trophy shelf of up to 18 kept
  finds along the back wall; bundles lie in 3D near the wolf and show in its mouth.
- **Sound**: each encounter scene has a 3D sound from the library (60 m). Crouching dips the Master bus -6 dB
  (`wolf_pack_sneak_dip`, removed on exit). Music: fights (chase, hold, duel, bear, dog, aiming hunter, hp loss)
  play lively for 8 s past the danger; exploring cycles calm classical, lively jazz, calm lo-fi, calm blues, calm
  ambient, skipping genres the library has no track for (**no blues tracks yet**).
- **Wolf life** (the audit): ravens (`wolf_pack_ravens.gd`) circle over carcasses with meat within 260 m and land
  round it when the wolf walks close (a sign to follow); food caches (engine `caches`, Bite on a full belly at a
  kill buries 30 meat, dug up when hunger < 85, max 3, gone after 3 dawns, saved, a soil mound in 3D); at night a
  rival pack answers your howl from its side ("Rival howls heard", sound wolf/howl_pack_many).
- **Trees**: the "leaves at the bottom" trees were Godot's automatic LOD cutting the crown tiers off at mid range;
  trees / willows / bushes get `lod_bias` 16 (`_keeps_detail`).
- **Frame rate**: per-frame 3D sync went 22 -> 6 ms on the owner's UHD 600 (herd animals and the 100 foxes out of
  sight are hidden, not moved, their AnimationPlayers off); `game._process` 27 -> 13 ms. Rendering still dominates
  (~100 ms a frame on that GPU at Medium): after 20 s under ~22 fps the game says once where Low quality is.
- Ideas from the audit not built: pups in the den to feed, greeting ceremony, scent rolling, seasons, injuries
  that limp, dispersal. Not hand-played, not phone-tested.

## The life layer (2026-12-22; owner: "an actual wolf-life simulation wrapped in an open-world adventure")
Full description, audit and roadmap: `docs/wolf_pack/OVERHAUL.md`. Season (owner): the turn from autumn to winter,
colour in the warm lands, snow in the cold ones; one fixed season.
- `wolf_pack_life.gd` (`engine.life`, open world only, saved under `"life"`; the engine save has `"v": 2`):
  herds are populations (walk to water at dawn and dusk, into cover in storms, breed by their own numbers, a
  hunted-out ground stays empty 3 dawns; `_restock` no longer revives herds or refills rival packs when life is on),
  rival packs and bears take prey and leave kills (`DYN_KILLS` slots at the END of `engine.carcasses`, flag `dyn`),
  the den's meat store (`larder`; the hero carries `belly` home after a big kill; from Hunter up the den's food
  comes out of it: `bed.gd` asks `life.den_meal`), wolves as individuals (`wolves`; pack entries carry `wid`,
  `story`), litters and pups (need `life.story_n` = tasks done, which the game sets every frame), lone wolves
  (rival records with `lone` = name, stepped by `life.lone_step`; never saved with the rivals), border marks that
  fade (`fresh`), lands held, rival packs that leave / come back / raid at night (`raid`), the pack's year
  (`goals()`; all four = `["elder"]`, the game sets rank 5).
- Engine hooks: `start` (free worlds keep every wolf that joined at an earlier rank: Sable was lost on a reload
  at Challenger), `step`, `_day`, `_restock`, `_herd` (`life.moving(g)`), `_rivals`, `_nearest_rival`, `_kill`,
  `set_rank` (only `story` wolves fill a role), `to_dict` / `from_dict` (pack saved with role, name, wid, story).
- Game: banners in `_handle` ("herd_back" ... "elder"), the compass line names a lone wolf (gold bar = trust), the
  map's second page `_draw_pack_page` (`map_page`), bare map buttons `_draw_map_btns`, `review_*` for `hub.py boxes`.
- Tests: `tools/test_wolf_life.gd` (engine only). Stats Pups raised, Wolves joined, Lands held, Raids beaten
  (NO_TIER_BADGES: the 1000 points are all given).
- Not in 3D yet: pups, the come-and-go kills' bodies, a lone wolf's own coat.

## Drawing speed, season, compass frame (2026-12-22)
- Numbers, what changed and what is still open: `docs/wolf_pack/OVERHAUL.md` section 4. Measure with
  `tools/bench_wolf_pack.gd` (args `<out_dir> [settings] [tag]`, settings like `1:1,0:0,auto`).
- Trees: full model near, a stand-in built from the model's outline further off (`_trees`, `_stand_in`,
  `QUALITY` 6th column = the distance). `world.auto_gfx()` picks Low / Near on Intel HD / UHD chips; the game uses
  it only while `wolf_pack_view.json` has no "gfx" yet.
- Season is fixed: autumn turning to winter (owner). `world.cold_at / dry_at / warm_at(p)`; leaf colours per plant;
  `terrain.autumn` colours the 2D map. Do not bring back summer green.
- Compass: the owner's painted frame, `games/wolf_pack/art/compass_frame.webp` (ends fixed, middle stretched) and
  `compass_glow.webp` (left half blue = howl, right half gold = scent). `_draw_compass` in the game; the glow
  strengths are `_glow_howl` (back over the 20 s until a howl trains the pack again) and `_glow_scent` (runs down
  with the lit trail). Without the pictures (older pack) the old drawn bar shows. The round button shows a paw.
- Landing: Corner Ghost does not read `art_title`. The game itself keeps the menu lines off the painted name and, on
  a narrow screen, draws the whole picture smaller across the top (`_fit_landing_art`, `_landing_rows_from`).
- No `_set_skin` in this game: an empty one switches the Skull badge on.
- Tools: `tools/shot_wolf_hud.gd` (play screen, pop, map, pack page, wheel), `tools/test_wolf_life.gd`. Windowed
  runs go on a hidden desktop (lesson in `docs/audit/LESSONS.md`); `--import` first after adding a picture.

## Round 2: feel, tactics, the herd's leader, look tiers (2026-12-22)
Full notes: `docs/wolf_pack/OVERHAUL.md` section 6. Test: `tools/test_wolf_feel.gd`.
- Engine events the game answers: "hit" [at, dir, weight, who], "land", "tele", "dodge", "crit", "prime",
  "charge_warn", "charge", "blocked". Hit-stop is the game's `_hit_stop` (own clock), never Engine.time_scale.
- Rival states `r.st` close / windup / lunge / recover, `r.tele` 0..1; herd `e.prime`, `e.chg` wind / run, `e.tele`.
  The world shows them in `_sync_animals`; the game draws the red arc in `_draw_tells`.
- World API for the game: `shake(trauma)`, `burst(kind, p, dir)` ("hit", "heavy", "land", "dodge").
- Quality has a 4th entry, "Ultra quality" (SDFGI, SSAO, volumetric fog; Forward+ only, `WpWorld.ultra_ok()`).
- Measuring speed on the owner's PC: one run means nothing (+-8 ms). Run old and new back to back, twice, and
  compare the "gpu" number.

## Round 3 (2026-12-23)
Full notes: `docs/wolf_pack/OVERHAUL.md` section 7.
- `see_keep(vpos, view, proj, na, nb)` in `TIER_GLSL` replaces the distance dissolve in LEAF2 and SURF: a round
  opening around the line camera -> `hero_at` (uniform, set in `_tier_tick` on every `_surf_mats` material). A new
  material that should open for the wolf must be in `_surf_mats`.
- Engine: `CHARGE_REST` (herd-wide pause after a charge, `_def_t`); `e.gain` = hold progress won since the last
  kick; a leader's kick takes back `min(0.2, gain / 2)`, other animals the flat 0.2.
- Game: `review_bite` (picture tools hold Bite), gold diamond over leaders in `_draw_tells`.
- `tools/diag_wolf_charge.gd` plays a real chase against six leaders at ranks 1 and 4 and prints holds, charges and
  kills. Run it after any change to holds, kicks or charges: placing the wolf on the animal proves nothing.

## The Saltwind Shore, six tasks, more to find, three look passes (pack v29 LIVE 2026-12-28, PR #20;
## owner: "make the map bigger, more items, more collectibles, more quests, graphics better x3, polish")
Full notes: `docs/wolf_pack/OVERHAUL.md` section 8. Test: `tools/test_wolf_shore.gd` (`-- --map` prints the land).
- Map: `MAPS[...].h` 9728 -> 12800, `"shore": 3072` = the new band under Millbrook (grid 461 x 501 cells, 120 shore
  rows). Region `shore` ("Saltwind Shore"), recipe `shore_land`. Places 287 -> 340, finds 133 -> 214 (40 new on the
  older lands, 41 on the shore), animals 219 -> 268, border posts 42 -> 48.
- THE RULE when the map grows: recipe fractions are of the land WITHOUT the new band (`recipe.base`, terrain
  `base`). With the true size, `q / size * size` no longer round-trips: 3,874 height cells moved by 1e-7 and 53
  places moved. `test_wolf_shore.gd` builds the world with and without the shore and compares every older cell,
  place, find, post, herd and food spot; an old save loads into the bigger map. Keep it green.
- Terrain: `shore_rows`, `shore_y0`, `shore_s` (signed distance to the waterline, + = sea), `sand`, `salt`,
  `coast_at(p)`, `sand_at`, `salt_at`, `is_sea(p)`, `fresh_spot(p)`, `coast_image()` (RGB8: r sand, g salt, b wet).
  Sea = `water` cells with `coast_at > -0.012`. Two islands, a sand bar to the lighthouse island, a gap in the hills
  from Millbrook (`look_shorepass`).
- Engine: the sea does not quench (event "salt", one banner); the "drink" order points at `fresh_spot`. New order
  kinds: `summit`, `howlat`, `plant`, `spring`, `mark` + `more`, `markin` (region), `spotsp` (sp), `places` (more),
  `sleep`. Their baselines (`order_plant0`, `order_spring0`, `order_mark0`, `order_place0`, `order_sleep0`) are saved.
  `order_progress()` -> [have, need] for counted stages; the game adds " (2/3)" to the goal line.
  A stage completes one step AFTER its post is marked (posts are marked after `_orders`).
- Tasks w11-w16 (rank 4): The Top of the World, Old Roads, The Saltwind Shore, The Marsh King, The Saltfangs, Keeper
  of Stonewater. `STORY_TASKS := 10` keeps the story's end where it was. "Hold every land" now needs six lands.
- Data: sites `light`, `hut`, `wreck`; den things Grey Driftwood, Sailcloth, Fishing Net, Shells (12 in all); cave
  `sea`; species moose, seal, crab; the Saltfang Pack; finds f21-f32 (kinds shell, glass, relic, tooth, amber,
  crystal); 4 encounters + 4 secrets on the shore (34 + 34 in all).
- Places: `_shore_pass` draws from per-ground cell lists (`shore_on`: marsh / dune / beach) with the same two
  random numbers per place; random throws rarely hit the thin beach.
- World: `SKY_SHADER` is new (the old one stays as `SKY_SHADER_0`): same uniforms, still no TIME (a sky that moves
  recomputes the radiance every frame); the clouds' motion is their shadow in the ground shader
  (`_tick_cloud_shadow`). Ground shader: `coast_tex`, `coast_z0` (north of it the shore code is skipped), sand with
  wind ripples (fade 14-48 m), wet tide band, salt marsh. Water shader: `sea` block (swell, surf, foam, deep blue).
  `_build_sea` = the open sea past the map edge. No trees on sand, no reeds or lily pads in the sea.
- wild3d: lighthouse (lamp turns always; beams and light from dusk), hut, wreck, den-thing models, seal, crab,
  seven gulls over the nearest waterline by day (`_tick_gulls`). Finds twinkle (`TWINKLE_SHADER`).
- Shot tool look spots: beach, sea, dunes, marsh, bar, shorepass, light, hut, wreck, seal, crab, moose, shell,
  glass, amber, crystal, relic, tooth.
- NOT built (in this round; badges and sea sounds came on 2026-12-28, see the next section): no new badges; no new
  music or sounds; seals and crabs are land animals only (nothing swims); no tide (both came on 2026-12-29, see
  "The tide and swimming"); the gulls
  are scenery (they do not land or scare). Published as pack v29 the same day (built on the second PC, see below).
- Speed on the older lands (weak Intel UHD 600, Low/Near, 2 old + 3 new runs, back to back): median frame 51 ms
  old, 54 ms new, "gpu" 32.5 vs 34.2 ms; the same code differs by +-15 ms from run to run, so no slowdown is proven
  and one of about 5% is not ruled out (the sky does more work per pixel). It went out as v29 without that measurement: measure on the owner's PC.
- A script that does not compile makes headless Godot hang, not quit: run every tool under `timeout`.
- Pack v29 was built and uploaded from the second PC (user `Estudiante`, not the main PC `nick_`). Checked before
  the upload: every tracked file of the game is in the pack, the scene boots from the mounted pack, the five test
  suites pass on the merged master. Not checked: a phone, the PC build's overlay download, the web build (not
  re-published: it needs the private Beached / Last Shift files that are not on that PC).

## Shore badges and sea sounds (pack v30 LIVE 2026-12-28, PR #21;
## owner: "add shore badges and sea sounds")
- **Badges** (`wolf_pack_help.gd`, 50 points, the total stays exactly 1000): Salt on the Wind (Lands opened 5) 10,
  Lighthouse Keeper (Lighthouse reached 1) 10, Beachcomber (Shore things found 12) 15, The Marsh King (Moose
  caught 1) 15. Paid for by Far Wanderer 35 -> 25, The Whole Tale 40 -> 30, Home Sweet Den 40 -> 30, Every Kind
  25 -> 15, Tale Gatherer 30 -> 25, Keeper of Secrets 30 -> 25 (each line in the file says what it gave).
  A badge's points are stored when it is earned (`achievements.gd` keeps the value with the unlock), so a player
  who already has one of those six keeps its old points; with the new badges such a player can pass 1000.
- New stats "Shore things found", "Moose caught", "Lighthouse reached" (in `STATS` and `NO_TIER_BADGES`). The game's
  `_shore_stats()` counts them from the land itself (finds inside the shore region, `kills_by.moose`, the
  lighthouse place found), on every find, kill and discovery and when the land loads, so a wolf that was there
  under pack v29 gets them without doing it again.
- **Sounds** are computed, not recorded: `tools/wolf_pack_sounds.py` (numpy + ffmpeg, the helpers of
  `road_rage_sounds.py`; `--check` measures loudness and each loop's seam) writes `games/wolf_pack/sfx/`:
  `surf` (24 s loop, five waves), `marsh` (12 s loop: reeds, lapping, drips), `gull_1..3`, `seal_bark`. 314 KB.
  The shared library has no sea sounds; if another game needs them, move these there.
- The game plays them in `_update_sea_sound`: surf by `sea_near(p)` (1 at the waterline, 0 at `coast_at` -0.6,
  about 250 m inland, and anywhere north of the shore), -34 to -9 dB; marsh by `salt_at` above 0.25; a gull cry
  every 6-15 s while wild3d's flock is up (`_gull_on`); a seal's bark every 4-9 s with a live seal within 1400 px.
  All on the SFX bus at the "game" volume (silent when the player turned game sounds off). An older pack without
  the files plays nothing (`ResourceLoader.exists`).
- Test: `tools/test_wolf_pack_game.gd` now starts the open world too: the six sounds load, the surf plays on the
  beach and stops back at the den, the three stats count, the four badges are listed. Its backup list now covers
  the world save and the stats file.
- NOT done: nobody has listened to the sounds (made on a PC session with no ears: loudness, seams and pitch were
  measured, the timbre was not judged). They went out in v30 unheard (owner: "Publish v30"): listen, and fix what
  sounds wrong in the next pack; the mix levels are the constants in
  `_update_sea_sound`. No sound for the lighthouse, crabs or moose; the sea does not get louder in a storm.
- `tools/i18n/es.json` on master holds two keys twice ("Table_Large", "Vase_2", both null, not Stonewater's): a
  load-and-dump rewrite would drop one of each, so new keys were appended as text.

## The tide and swimming (pack v31 LIVE 2026-12-29, PR #22;
## owner: "add swimming animals and a tide")
Tests: `tools/test_wolf_shore.gd` (`_tide_checks`), `tools/test_wolf_pack_game.gd` (the 3D part).
- **The tide is the day clock's**: `E.tide_at(clock) = -cos(TAU * 2 * (clock - TIDE_LOW_AT))`, `TIDE_LOW_AT` 0.3.
  Low water at 0.30 and 0.80 of the day (mid-morning, deep night), high water at 0.05 and 0.55. Nothing is saved.
  `_tide()` runs in `_day`, tells the terrain (`tide`, `tide_on`) and sends `["tide", "low" | "high"]` when it turns;
  the game shows a banner only to a wolf on the shore (`sea_near > 0.05`).
- **Terrain**: the sea's bed is no longer one flat shelf: under a sea cell the ground is
  `sea0 - (water - 0.1) * SEA_SLOPE` (`sea0` = STEP + 0.0025 = the foot of the beach), so beach and bed are one slope
  through the line. The sea's level is `sea0 + tide * TIDE_H` (TIDE_H 0.01125 = 0.18 m); the water's edge moves about
  9 m each way (measured: 18.6 m between high and low water on a plain stretch). `water[]`, `sand[]`, `salt[]`,
  `shore_s[]` and every height on land are untouched: all 340 places, 214 finds, 268 animals and 48 posts are where
  pack v30 has them (compared item by item before and after). Only the heights under the sea changed.
- `water_at(p)`: with `tide_on`, inside the sea's reach (`coast_at > -TIDE_REACH`, 0.05) it is
  `max(sea_depth(p), _fresh_at(p))`: the sea by the bed's height under the level, plus what was never the sea's
  (marsh pools). Everywhere else, and before the game sets a tide, it is the array as before.
  `water0_at(p)` = the land as made (mean tide). **The 3D world builds against `water0_at`** (ground bumps, the
  water sheet's squares, plants), so a square built at high tide is the square built at low tide. New: `tidal(p)`,
  `sea_level()`, `sea_depth(p)`, `seaward(p)`, `coast_soft(p)`. `is_sea` and `fresh_spot` know the tide's reach.
- A river's mouth or other low ground just inland of the line now takes the sea by its height (about 24 cells at the
  mean tide): an estuary, salt at the mouth. That is the one place the mean tide differs from pack v30's water.
- **The sand bar** (36 shallow cells out in the sea): dry below tide -0.2 (about 2 min 37 s around each low water), a
  wade at the mean tide, a swim at high water.
- **3D**: the sea's corners (`_sea_corner`) lie at one level; `WATER_SHADER` has `sea_y` (set by `_tick_tide` when it
  moves 3 mm) and each sea corner carries its bed's height in UV.x, so depth, the foam at the edge and the surf lines
  follow the level. The sheet also covers the strip a high tide reaches (it is under the sand until then).
  `ground_y` has no bumps on the tide's strip (they are taller than the tide). `water_y(p)` = the tide's level over
  the sea, -INF where the bed is bare. `_build_sea`'s far sheets are sea corners too.
- **Swimming, rules**: species key `"swims"` = speed in water against speed on land (`prey_ground`): moose 1.0, seal
  2.0; everything else, and wolves, keep WADE / SWIM. `"sea"` (seal): flees towards `seaward()` while near the
  coast; its herd keeps the tide's hours in the life layer (state "swim" above tide 0.1, goal `_sea_spot`, day and
  night). A seal swimming in deep water gets its wind back even while it flees: with its wind it does 1080 px/s,
  a grown wolf sprinting in deep water 871 (measured in the test: 1042 against 871); on sand it tires in five
  seconds and a trotting wolf has it. `_tide_push`: an animal that does not swim walks up the beach out of water deeper than 0.14 (crabs).
- **Swimming, picture** (`_swim` in `_animate`, for wolves and prey): in water deeper than 0.4-0.55 an animal with a
  "float" line rides with the surface at that line (wolf 0.36 of its length, deer and cattle 0.46, seal / sheep /
  boar 0.5 m, rabbit 0.15), level, bobbing, paddling at a walk, with ripples (`_ripple`, 16 hoops). Seals roll
  under now and then. Lakes and rivers are 0.34 m deep in the picture: the legs go under the bed, unseen.
- Help: two How to Play lines. Banners: "Low tide: ..." / "High tide: ...". EN + ES.
- Shot tool: `look_swim`, `look_sealsea`, and a tide part: `world@0@1@look_beach@low|mid|high`.
- At high water 8 of the shore's finds lie under the sea (3 of them at swimming depth) and one encounter spot:
  beachcombing is for low water (said in How to Play). No animal's home ground is under high water.
- `water_at` on the shore costs 4.7 us with the tide against 2.1 us (200,000 calls, this PC).
- NOT done: no frame-rate measurement of the wider sea sheet; nobody has seen it on a phone or the web build;
  the sand's wet look does not follow the tide (the wet band is fixed, it happens to cover the tide's strip); the
  2D map shows the mean tide; the tide has no clock or mark on the screen; wolves cannot be drowned or tired by
  swimming; no new badge (the 1000 points are spent); the surf's sound does not move with the tide.

## The Far Isles, more to find, three look passes (pack v32 LIVE 2026-12-29, PR #23;
## owner: "make it better / make the map bigger / make more items / graphics better, three times / then polish it")
Tests: `tools/test_wolf_isles.gd` (new, 254 checks; `-- --map` prints the band as text), and the older suites
(`test_wolf_shore`, `test_wolf_pack`, `test_wolf_pack_game` know the new counts).
- **Map**: `MAPS.home` is 11776 x 15872 units (was 11776 x 12800): a second band, `"far": 3072`, south of the
  shore. Grid 460 x 620 cells = 1610 x 2170 m (was 460 x 500 = 1610 x 1750 m). The band is open sea with islands:
  24.8% of it is land. The same rule as the shore's band: recipe fractions are of the land WITHOUT the bands, the
  isles are laid out last from their own run of numbers (`_far_pass`, seed `seed * 7919 + 6101`). Compared item by
  item with pack v31: all 340 places, 214 finds, 268 animals, 48 posts, 14 fishing pools, 16 berry spots, 18
  carcasses and 13 rivals are where they were, and the 11 terrain arrays over the old land are unchanged.
- **Region** `isles` "The Far Isles", `Rect2(0, 12800, 11776, 3072)`. Its pass is the **Sea Mark**, a post on the
  tip of the lighthouse's headland at (9200, 12360): on the shore, so the land opens from dry ground. A region may
  carry its own `gate` text (engine event `["gate", name, text]`; the game shows that text). The isles are NOT in
  `Life.LANDS`: no posts, no rival pack, the lands to hold stay six.
- **`far_land`** in the map data: 12 `isles` (`c`, `r`, `top`, `kind`): Stormwatch `storm` (wood, the big one,
  about 480 x 240 m), Hermit's Isle `hermit` (heath), the bird island `gull` (cliff), `seal`, `otter`, `mid`,
  `east` (rock skerries: rests on the swim), Whalebone Cay `cay` (sand), and four sea stacks `tooth1`-`tooth4`
  (stack). Two `bars` = the Drowned Road (Hermit's Isle - cay - Stormwatch's west end): dry at low water, like the
  shore's sand bar. `flat` = level ground for the sites. A tarn on Stormwatch at (7050, 14380) (place `lake7`): the
  isles' fresh water.
- **Terrain**: `far_rows`, `far_y0`, arrays `rock` (bare sea rock) and `heath`; `rock_at`, `heath_at`, `isle_at(p)`
  (the island's record or {}). `_row_isles`: per row only the islands near it are tested (same result, less time).
  `coast_image()` is RGBA8 now: r sand, g salt marsh (from row `far_y0` on: heath), b wet, a rock.
  `map_color` paints rock grey and heath purple-brown.
- **What is on them** (`_far_things`; 34 new places, 374 in all): the Sea Mark, 3 sites, the Tide Cave, the tarn,
  3 landmarks (The Sleeping Giant, Storm Cairn, The Bone Arch), 2 lookouts (Gannet Head, Wind Seat), the Storm Den
  (9 old dens now), 2 springs (Keeper's Well, Rain Pool), 4 healing plants (Sea Pink x2, Scurvy Grass, Roseroot),
  10 hunting grounds with 63 animals (goat 13, puffin 13, seal 13, crab 13, rabbit 6, walrus 5), 3 fishing pools,
  1 berry bush, 2 old kills. Ground kinds for `_on`: `isle`, `ibeach`, `iwood`, `iskerry`, `icliff`, `iheath`.
  `_far_spread`: a thing asked for on heath or cliff falls back to turf or skerry (each exists on one small island
  only, full after its site: before that, a spring, a plant and two herds were silently never made).
  One of the two berry spots asked for still finds no room.
- **Species** (data + `ACTIVE`): `goat` "Wild Goat" (speed 480, herd), `walrus` (speed 230, hp 240, `fights`,
  `swims` 2.2, `sea`: a pack's work on the rocks, faster than a wolf in the water), `puffin` (small, `flies`,
  food 8, eaten on the spot). All three are built in code (`wild3d.make`): goat = the hoofed body with horns,
  beard and tail; walrus = `_seal(true)` (brown, 2.0-2.3 times the size, whisker pad, tusks); `_puffin()`.
- **Sites** (code-built in `_build_site`, tier major): `beacon` "Stormwatch Beacon" (5200, 14300; a tower stump
  with an iron fire basket: `_beacon` burns from dusk to dawn once the place is found), `hermitage` "The Hermitage"
  (1900, 14800; a roofless chapel, a cross, a beehive cell, a garden wall), `whale` "The Great Whale" (3950, 15380;
  spine, 10 pairs of ribs, skull, jaws). Cave `tide` "Tide Cave" (6650, 14900).
- **More items**: den things 13-16 `whalebone`, `lantern`, `down`, `float` (16 in all; the den's third ring,
  radius 205); 10 named finds `f33`-`f42`; 30 scattered finds `i0`-`i29`; three new find kinds with their own
  models and names: `pearl`, `coin`, `bottle`. 254 finds in all (was 214).
- **Tasks**: `w17` "The Far Isles" (reward 220: mark the Sea Mark, swim over, the beacon, drink at the tarn, a
  goat, howl from the beacon hill) and `w18` "The Drowned Road" (reward 240: the whale's bones, the Hermitage, a den
  thing, home). 18 world tasks, rewards 2430 in all; the 10 story tasks are unchanged. No new badge.
- **Look pass 1, the islands' ground**: `GROUND_SHADER` has `isle_sea_y`, `isle_z0`; heather (purple) and turf
  from the heath layer; sea rock from the rock layer: jointed dark stone, upright column joints on the faces,
  lichen, thin white streaks high up only, a barnacle belt and black weed at the foot, wet low down. Scenery on the
  isles: no willows, no trees on rock or near the surf, half the trees are low pines; heather clumps, short grass,
  thrift, boulders on bare rock.
- **Look pass 2, the far horizon** (`HORIZON_SHADER`, `_horizon_card`, `_build_horizon`, `_tick_horizon`): the fog
  ends the picture at 125-140 m, so far land is drawn as one flat outline each, placed at 0.9 of the camera's far
  distance in the thing's direction and sized as it would look from there (`fog_disabled`, no depth write). Cards:
  every island with `top` >= 0.4, one for the four stacks, the lighthouse, Skyfang's peak. An outline fades in only
  beyond the haze (`smoothstep(fog_e * 0.9, fog_e * 1.45, edge)`), fades out at its own far limit, and is gone in
  thick weather (`clear = (fog_e - 75) / 50`). Colour = the fog's, darker and bluer; snow on the peak follows the
  light. `_horizon_light`: the lighthouse's lamp and the beacon's fire (once found) show at night as a small glow,
  never smaller than 3% of the far distance. Nothing is written to the sky shader (a change there recomputes the
  sky's light every frame).
- **Look pass 3, the sea's edge**: a wrack line (small dark olive weed) along the top of the wet sand on every
  beach; weed on wet rock at the water's edge; rock pools on low flat rock (dark, shining); the gull flock is 11
  birds on this map (was 7) and within about 165 m of a sea stack or the bird island it wheels round that rock
  (`_gull_wide`) instead of over the waterline. The sea rock's colours were lowered a second time (see LESSONS:
  plain `vec3` colours in a shader are light values, 0.47 shows as 0.71).
- **Polish**: `_tide_watch`: a wolf standing on a sand bar is told once per tide when the water turns ("The tide
  has turned. This sand will be under water soon."). `_pass_label`: "Pass to the Far Isles" / "the Snowpeaks" (it
  read "Pass to the The ..." since the Snowpeaks). Two How to Play lines. 66 new strings in EN + ES.
- **Shot tool**: looks `storm, stormtop, tarn, teeth, cay, road, hermit, gullisle, skerry, seamark, stacks,
  isleshore, mainland, beaconfire`; sites `beacon, hermitage, whale`; animals `goat, walrus, puffin`; finds `pearl,
  coin, bottle, bell`.
- **Cost**: the world's start in the tests is 9.8-10.2 s against 6.7 s for pack v31 (terrain about 6.2 s, places
  1.9 s, the rest of the engine 2.0 s). Picture runs on this PC: 9-23 fps on the isles, 15-22 fps on the shore in
  pack v31's runs (the tool's number is rough; no real measurement).
- NOT done: nobody has seen it on a phone or the web build (the web build bundles games when it is built, so it
  has no Far Isles until it is re-published); no frame-rate
  measurement; no models from the library (`D:/dev/3d` is not on this PC): the sites and the three animals are made
  of boxes and cylinders in code; no new badge (the 1000 points are spent) and no new sounds (a walrus is silent,
  puffins too); the far outlines are simple drawn shapes, not the islands' true outlines; the 2D map shows the mean
  tide; a lone wolf may turn up by the islands' herds (left as is); the Tide Cave is a cave like the Sea Cave,
  nothing in it follows the tide.

## A start without a standstill (pack v33, 2026-12-31; owner: "Fix Stonewater")
Until v32, PLAY stood still for about 93 s on the owner's PC on every start (104-165 s on a first one). Same land, same look:
the built world was compared item by item (8,242 lines: heights, places, meshes, trees, props), with and without the stored land.
- **Never shown, yet painted at every start**: the flat ground and corner map (`CORNER_MAP`), the flat den and spire. About 45 s. Off.
- **`wolf_pack_prep.gd`**: land, places, ground shapes, hills, season and map pictures on a thread of its own, started behind the
  menu. Kept in `user://wolf_pack_land.bin` (6 MB); the name inside holds a hash of the map and of the five scripts that make the land
  (`MAKERS`): change one and it is made afresh. **A new script that shapes the land goes into `MAKERS`.**
- **`world.rebuild()` is a coroutine**: `await breath()` between things gives a frame back every 12 ms while `world.sliced`. In tests and
  tools (headless or `--script`) it never waits, so the world is there when the call returns, as before. `await` it all the same.
- **Ground functions read `world.lt`** (the land being built), not `game.engine.terrain`: the thread uses them before the engine has it.
- Nothing runs or saves while `loading or warm.busy`.
- **Foxes** (about 100) get a body only in sight, from a small pool.
- **First start**: `warm_start.gd` with `PLAIN` and `ones_steps()` (one hidden example of each shader on each kind of shape), after the film.
  A new shader or material kind in the world = one line in each. `_recolor` keeps the models' own materials (`_raw_mats`).
