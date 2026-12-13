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

## Models
`games/wolf_pack/models/` (60 `.glb`, ~10 MB): Quaternius Ultimate Nature + Ultimate Animated Animals (CC0),
copied from the owner's library `D:/dev/3d` (`CATALOG.json` lists every pack). To add one: copy the `.glb`,
run Godot once to import, name it in `BIOMES` / the scenery lists. `tools/probe_wolf_models.gd` prints each
model's size, materials and animations. The three Sketchfab wolves in the library are not used: two are
static, one has a single animation (the pack needs walk / gallop / idle / attack / death), and they are CC BY.

## Pictures and speed
`tools/shot_wolf_action.gd -- <out> c12@0@2@herd ...` (mission @ view @ zoom @ herd|water|fall|fox) saves
frames and prints fps. On the dev PC (Intel UHD 600) old world 5-8 fps, new 6-14 fps. Not phone-tested.

## Not built
New huntable species (the library also has Horse, Cow, Donkey, Alpaca, Husky, Shiba), birds, swimming /
wading animation, a 3D Landing picture.
