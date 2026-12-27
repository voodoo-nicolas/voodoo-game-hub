# Last Shift 3D (id `last_shift2`, landscape, in development)

Owner 2026-12-26: "LAST SHIFT....3d. Take a look at the game, copy it, and create a 3d version. put it in the IN DEV category. check mixamo or
sketchfab for new models to use.... use the animations we already have." The flat game keeps id `last_shift` and is untouched.
Same story, rooms, puzzles, enemies, loot, achievements and words. `"category": "dev"`; pack v1 published 2026-12-27 (owner), nothing of it in the app itself.

## How it works: the flat game runs, the 3D view draws it
`last_shift2_world.gd` is the 2D game's world (rooms from ASCII, 2D physics, A*, enemies, quests, saves), with its drawing taken out and `actors`
hidden. `last_shift2_view.gd` (a Node3D child of it) shows it: **32 map pixels = 1 metre, map x = x, map y = z**. So a rule is changed in the flat scripts
and tested there; a look is changed in the view. Tests of rules set `World.no_view = true`.
- The world tells the view: `load_room`, `add_prop` / `remove_prop`, `on_hit`, `on_dead` (call it BEFORE freeing the node: the figure stays on the
  floor), `on_got_up`, `trace`, `toss`, `cloud`, `splat`, `shooter_fired`; `LsFx.burst / spray` end in `view.burst / spray`. `world.look` = the room's light.
- The view tells the world: `nash.input_dir()` is turned by the camera; `_target_ahead()` (what A uses), `_aimed_at()` (who a shot is meant for) and
  `_face_fight()` (where a blow goes) use `camera.ahead2()`. `nash.aim` is a free direction; `facing` is the old four-way name for it.
- Figures: `_who` (instance id -> record) follows `enemies`, `_people`, guards and shooters; positions are smoothed between physics ticks by hand.

## Files (`scripts/games/last_shift2/`)
- `_view` (light, figures, effects, look controls, quality), `_camera` (over the shoulder, locker view, the first attack's shot), `_bits` (drops, sparks,
  smoke: 2 MultiMeshes; blood: 1), `_build` (walls, floor, ceiling, lamps, signs), `_furniture` (`k_<kind>` = one builder per prop kind, own frame: +z towards
  the user; what changes is a small node + a function in `dyn`, asked 12 times a second), `_mesh` (batched builder), `_mats` (shaders), `_themes`
  (six room looks), `_person` (dressed skeleton, clips, look-at, held things), `_birds`.
- Everything else is the 2D game's script of the same name.
- A new prop kind needs `k_<kind>` in `_furniture` (the view test checks every room).

## Picture quality
`View.auto_level()` by graphics chip: 0 weak phones and Intel UHD (0.55-0.70 render scale, 4 lamps, no glow, no torch shadow), 1, 2 (PC: SSAO, SSR, volumetric fog),
3. `LS3_LEVEL=0..3` forces one. `_watch_speed` makes the 3D picture coarser when it stays slow.

## Assets, all remade by tools
`tools/last_shift2_textures.py` (22 surfaces), `last_shift2_people.py` (Quaternius bodies in work clothes, 14 people + vest, riot gear, 2 hats),
`last_shift2_skins.py`, `last_shift2_anims.gd` (`anims.res` CC0, committed; **`mixamo.res` is private**: .gitignore, `PRIVATE_FILES`, store beside the import
cache; without it the clips of `STAND_IN` play). The infected who have a name or clothes we know (Dwayne, Gary, the cook, party hats, whoever turns in front of Nash) are the same people: the skin / cloth / eye
shaders make them sick (cyan eyes: only them).
**Strangers are Mixamo zombies** (owner signed in, 2026-12-27): `people/z_{yaku,romero,cop,girl,parasite}.scn`, about 1 MB each, private like the clips. `tools/last_shift2_zombies.gd`
turns the FBX in `D:/dev/3d/mixamo` into one file on OUR bones (same names and turns, their joint places), so every clip fits; eyes are two added balls (`EYES` shader).
`View.zombie_of()` picks: walker = yaku / romero / cop, screamer = girl, crawler = parasite; without the files the game's own people stand in. `Person.vary()` changes size and tint.
Tried and left out: Warzombie (World War uniform with an eagle).

## Tests
`tools/test_last_shift2_{engine,rooms,inventory,flow,pad,touch}.gd` (the 2D game's), `test_last_shift2_view.gd` (every room built in 3D, camera, targets, bodies).
Run them on a throwaway APPDATA. The view test has four parts that can run side by side: `-- calm`, `-- alarm`, `-- play`, `-- use` (from somewhere
A picks every usable thing, and its front can be walked up to).

## Good to know
- **Start of a night**: the Landing calls `View.warm()` (surfaces unpacked on a thread, Nash and the clips requested), so the world is up in 3 s instead of 9.5
  on the owner's UHD 600. `warm_end()` before anybody reads them.
- **blood.webp and puff.webp are white with the shape in ALPHA**: a shader that reads `.r` draws a square.
- Light in the alarm rooms: `world.look` was tuned for a picture from above; `update_look` lifts it (ambient). Torch energy 3 with attenuation 0.5: more
  makes whoever is close white and blood bright red.
- Speed on the UHD 600, 1280x720, level 0, 2026-12-26: 37-60 ms a frame on a busy PC, 15-105 draw calls.
- The 2D `_draw` code is still in the prop / walker / guard scripts (hidden, never runs); it can go once nothing is compared with the 2D game any more.

## Open
- Not played through by hand, not tried on a phone. Tile and hero are the 2D game's (owner art).
