# Beached 2 (id `beached2`, Beached remade in 3D; dev category, landscape)

Owner, 2026-12-13: "make it as a new game, hidden in dev mode in the hub, Beached 2; copy everything and replace everything you can with 3D models"; characters = the Quaternius ones that fit the animations and outfits; the island must be bigger than Beached's; look to aim for: Pixar-like (soft, warm, rounded). Started as a full copy of Beached (`wilson`, docs/claude/wilson.md) on 2026-12-13: **rules, quests, crafting, weather, HUD, panels, Pad controls, saves are Beached's code under new names** (`wilson_*` -> `beached2_*`, save `user://beached2_save.json`, its own cloud save and stats). Not published; manifest category `dev` (testers only), `board: none`.

## What changed against Beached
| File (`scripts/games/beached2/`) | What |
|---|---|
| `beached2_world.gd` | NEW 3D island (replaces the painted plate): terrain mesh built in code, sea shader, sky shader (gradient, sun, moon phase, stars, clouds), sun + moon lights with shadows, fog, rain particles, scenery scatter (fixed seed), camera that follows the castaway, tap picking by ray, rim glow + bobbing arrows for objectives, puffs |
| `beached2_models.gd` | NEW: which model(s) make each structure, debris, gather spot, palm; parts are `[model, x, y, z, turn, size, tilt, tint]` (size > 0 = height in m, < 0 = width); `#name` = a shape made in code (`World._shape`) |
| `beached2_castaway.gd` | NEW 3D castaway: Quaternius base body + outfit + hair on one skeleton (outfit / hair keep their own skeleton and copy the body's bones each frame), animations from `games/beached2/anims/ual.res`; `POSE_ANIM` / `JOB_ANIM` map the game's poses and jobs to clips; `LOOK_DEF` = the 7 picks (+ male2, nicolas) |
| `beached2_fire.gd` | NEW 3D campfire: pit model, flame / spark / smoke particles, a real flickering light |
| `beached2_crabs.gd` | NEW: crabs built from round shapes in code (no free crab model with a licence) |
| `beached2_data.gd` | layout constants rescaled (see units); the rest is Beached's |
| `beached2_game.gd` | `_start_play` (3D world instead of canvas layers), `_update_sky` -> `world.set_sky(...)`, free walking (`World.walkable`), taps -> `world.hit_screen`, bubbles / menus -> `world.to_screen`, look picker shows 3D previews (`_look_preview`) |
| removed | `beached2_skyview.gd`, `beached2_curse.gd` (2D sky and 2D spider); `beached2_props.gd` / `beached2_grade.gd` are still in the folder but unused |

## Cartoon castaways (owner 2026-12-13: "wire in the new cartoon characters")
- Every look in `LOOK_DEF` has a `"toon"` file from the Quaternius Ultimate Animated Character Pack (`games/beached2/models/toon/`, self-contained .gltf with 17 clips: Idle, Walk, Run, PickUp, SitDown, Punch, SwordSlash, Victory, Defeat, Death...). `_set_toon` recolours by material name (Skin, Hair, Shirt; Face = eyes) and scales to the look's height (about 1.5-1.65 m).
- The game still asks for the Universal Animation Library clip names; `TOON_OF` translates them (fishing and sitting = SitDown held, lying = the end of Death, chopping = SwordSlash, most work = PickUp).
- The old realistic bodies + outfits (`models/chars/`, `anims/ual.res`) are still in the pack as the fallback for a look without `"toon"`; nothing uses them now (about 12 MB that could go).
- Also added that day: Quaternius Survival Pack props (`qsurv`: raft, radio, pots, knife, backpack), the lifeboat (`qships`), a buoy (`kwater`), a dolphin that leaps every 14 s (`qfish`, moved in `World.tick`).

## Speed (owner 2026-12-13: "doesn't get past the name entry screen, on PC")
- It did start, at 3 frames a second (Intel UHD 600): a Godot `Sky` whose shader uses TIME rebuilds its lighting cubemap every frame (about 100 ms there). The sky is now a dome mesh round the camera with an unshaded shader (`_dome`, follows the camera in `tick`); background = plain colour; **never put a Sky resource back**.
- `World.quality` 0 / 1 / 2 (`_set_quality`): edge smoothing, shadow splits and blur, glow, 3D sharpness (100 / 85 / 70 %). Starts at 2 (lightest); `_watch_speed` climbs one level when 20 frames average over 40 fps, steps back and stops climbing for the session when they average under 22 fps (`_kept_quality`, `_kept_climb`). Owner 2026-12-14 "still won't load": the first version started at 0 and ignored frames over 0.5 s, so a crawling PC never got lighter. Tools set `auto_quality = false`.
- Measured on that PC after the fix: quality 0 about 160 ms a frame, quality 2 about 36-50 ms; the Landing alone is 45 ms there. `tools/_repro_beached2.gd` (real button presses, frame times) is the measuring tool.

## Camera and walking (owner 2026-12-14: "camera can rotate freely, walk all over the island")
- `World.cam_yaw / cam_pitch / cam_dist` + `turn_camera()`; `_follow` orbits the castaway and keeps the camera above sand and sea. Nothing stops it sitting inside a palm crown.
- Input in `Game._unhandled_input`: a drag on the scene turns (`_cam_drag`), a press that does not move is a tap (taps now act on release), wheel or two-finger pinch = nearer / further. After the first real touch the emulated mouse is ignored (`_touch_seen`).
- The stick follows the camera: `World.stick_to_island(v)`. Arrow keys too.
- `walkable()` = everything inside the wading line except the cave rock; `NORTH_LIMIT` is retired (const kept). Trees and props have no collision.
- A "Loading..." cover (`_after_cover`) is drawn before the island is built (new island and Resume).

## The blonde castaway: Woman Model + Mixamo (owner 2026-12-14)
- Look `female5` has `"mix": "woman"`: `_set_mix` in `beached2_castaway.gd` loads `models/mix/woman.glb` + `models/mix/mixamo.res`; if either is missing she is the cartoon blonde (`toon`).
- **`mixamo.res` is in .gitignore** (Adobe: clips ship in a game, not as files). It exists only in the checkout that baked it: **export Beached 2 only from a checkout that has it**, or the pack ships the cartoon blonde. Rebuild: copy `D:/Dev/3d/mixamo/*.fbx` to `games/beached2/_mixsrc/` (spaces to `_`), import, `godot --headless --script res://tools/beached2_mixamo.gd -- bake`, then DELETE `_mixsrc` (46 MB, would go into the pack).
- Clips fit directly (same `mixamorig` bones; the model's names carry a number suffix, `plain()` strips it). Rotations + hip height only; travelling clips are held in place (`IN_PLACE`).
- `MIX_OF`: each game clip name -> several Mixamo clips, one picked at random each time and again whenever a clip ends (owner: "several that can be used interchangeably"). Idle fidgets for her: dance, exercise, wave, sit, shrug (owner: "if idle, random actions, like dance"); low mood: sulk, shrug, facepalm, sit. Unused so far: the Drunk clips, Injured Run, Crawling, Floating, Laying Moaning, Tonic Seizure, Swimming To Edge, Sit To Stand / Stand To Sit, the Farming Pack zip.
- Ripped clothes = `tools/beached2_woman.py`. The model has NO body under its clothes (only head, hands, feet), so torn cloth is repainted as skin, never cut out; the shirt hem is only nibbled for the same reason. Rerun it to change the tears (`cut_top`, `cut_bottoms`, centimetres in T-pose).
- Preview: `tools/shot_beached2_woman.gd` (poses on a plain floor). Medieval Woman (Trident.AI) was rejected: no skeleton, and its licence keeps the file out of the repo.

## Owner round 2026-12-15 ("she won't walk", spark kit, sea, plants, messages)
- **Walking**: every move used to be faster than the run threshold (taps 150, stick 190, run clip from 115), so she only ever ran. Now `Castaway.WALK_SPEED` 100 (walk clip), `RUN_SPEED` 210 only for taps further than `RUN_FROM` (9 m; she walks the last bit) or the stick held at full tilt for `Game.PAD_RUN_AFTER` (1.2 s). The run clip plays above `RUN_ABOVE` 150. `PAD_SPEED` is kept but unused.
- **Crafting** (`job` "craft") has its own clip set `Craft_Hands` (Mixamo: Opening_A_Lid, Pick_Fruit, Thinking; cartoon: PickUp; realistic bodies: Fixing_Kneeling via `UAL_OF`). It used the kneel-and-pull clips before ("she just kneels").
- **Chair clips are out**: Sitting_Rubbing_Arm, Sitting_Clap, Sitting_Angry are sitting on a chair; on the beach she sat on thin air. Only Sitting_Idle (on the ground) stays.
- **Endless sea**: the sea mesh (1000 m) follows the camera; far out it settles to one open-sea colour (`far_col`, set in `set_sky`), then the weather's haze (`fog_d`, the sea draws its own haze: `fog_disabled`); the sky dome paints the same colour under its horizon (`sea_col`), so sea and sky meet in one line all the way round.
- **Plants**: palms and jungle trees are `TREE_SLIM` (0.78) as wide as the model, same height; bushes 0.3-0.8 m and `BUSH_COUNT` 170 (were 70 at 0.6-1.5 m) from their own random stream (the old draws are replayed so flowers and rocks stay put).
- **Messages** (toast, tutorial card) end `Game.MSG_BOTTOM` (112 px) above the bottom: the Pad's pause / menu pills sit below. The toast goes over the tutorial card when both are up.
- **No boats** (owner 2026-12-15: "THERE IS NO ESCAPE ... people will want to get in it"): the lifeboat, the shipwreck offshore and the broken dock are gone from the island (their models stay in the pack). The flag buoy is not there at the start: the first storm to pass brings it (`Engine.WASHED_IN`, `washed_in()`, flag `washed_buoy`).
- **Her clips were frozen until 2026-12-15 (second fix)** (owner: "NO. SHE STILL NOT WALKING"): `tools/beached2_mixamo.gd` called `optimize(0.02, 0.02, 0.002)`; the third argument is decimals (int), so 0 rounded every key flat and nearly every clip held one pose (Walking: 1 key per bone). Now `optimize(0.01, 0.01, 3)`; the rebaked `mixamo.res` is ~5 MB (was 134 KB). Check a rebake by counting bones that move per clip, not by the clip name playing.
- **Solid scenery** (owner 2026-12-15: "the palm trees arent real obstacles. the big rock isnt an obstacle"): `beached2_solids.gd` holds circles (island units, grown by her half-width) that `World` fills as it places palms (0.3 m trunk), jungle trees (0.45 m), the bamboo clump (0.75 m, gather spot `bamboo`), the cave-rock cliffs and reachable rocks (`_footprint`). Tap-walks steer round them (`Solids.steer` in `Castaway._process`, a target inside one moves to its edge, gives up the detour after 6 s without progress); the stick is pushed out of them (`push_out`); `World.walkable` counts them. Bushes, flowers and built camp things are not solid.
- **Controls (owner 2026-12-15: "make sure she walks using the joystick, clicking the sand, or using WASD"; "A jump, B crouch. Y craft, x use item (nearby)")**: she always walks (`Castaway.run` decides the run clip and speed, no longer her measured speed or a long stick hold, which made her run and read as "not walking"); Shift or a double tap on the sand (`DOUBLE_TAP` 0.35 s) runs. Buttons: A jump (`Castaway.jump`, Mixamo Jumping at 1.3x), B closes a menu / cancels the job / crouches (`toggle_crouch`; held low in Pull_Plant, CROUCH_FROM..CROUCH_AT: a kneel, the library has no real crouch; moving stands her up), X uses the nearest thing (old A), Y opens crafting once the tutorial showed the 🔨 button. The bag keeps its 🎒 button; the jobs list opens by tapping her. Keyboard: WASD (Pad actions), Space jump, C crouch, E use, Q craft, Shift run; K L J I = A B X Y. Not built: crouch-walking (needs a Mixamo "Crouched Walking" clip).
- **The raft section stays, as a joke** (owner 2026-12-15 "keep as a joke", like the glider): building it logs a test launch that fails (first: a wave pushes it back; later: a shark laughs at it) and bumps `escape_fails` (`_finish_craft`).
- **Storms bring things in** (owner: "much higher frequency"): while a storm blows, 2 storm-table finds on the shore pile every `Engine.STORM_DROP_H` (1.5 h), a bottle with a note half the time; when it passes, a full storm delivery (6 finds + a bottle). The daily sunrise delivery is unchanged.
- **Swimming** ("Go for a swim"): she wades out 5.5 m (`stand` + 330 units), swims slow laps round that spot for 14 s, rests 7 s (Treading_Water or Floating), body at the surface, bobbing with the swell (`Castaway._swimming`, `_swim_tread`).
- **Dancing**: odd job "Dance" (18 s) and pastime "Dance like nobody is watching" (5 min), pose `dance` = Belly Dance / Twist / Macarena / Twerk / Excited / Clap at random.
- **Only the blonde is playable** (owner: "later we can add in the other player options"): `Castaway.PICK` = female5 (the full list is kept in a comment); with one pick there is no picker; older saves with another look load as her.
- Future (owner 2026-12-15): an update that lets her explore the broken boat and find pirate stuff; maybe a dock she can build.

## Units and the island
- The game still thinks in flat **island units** (Vector2: x east, y towards the camera, **60 units = 1 m**, origin near the camp). All of Beached's layout numbers were mapped `x' = (x - 1043) * 1.7`, `y' = (y - 470) * 5.5` (so the 3 depth lanes became a real beach about 6 m to 10 m deep), stand spots were pulled to ~85 units from their object, things in the water sit at y 650.
- Island outline `|x/30|^3 + |(z+7)/17|^3 = 1` (metres): about **60 x 34 m** against Beached's walkable strip of about 20 x 2 m. Walkable (`World.walkable`): inside the outline (wading to 1.035), south of z = -13 m (the jungle band behind is scenery), outside the cave rock (`ROCK`, `ROCK_R`).
- `World.n_of(p)` = 0 centre .. 1 waterline; `ground_h(p)` = height in metres; `to3(p, lift)`; `to_screen(p, lift)`; `from_screen(sp)`; `hit_screen(sp)` (ray against each thing's box, then the ground spot); `hit(p)` (by nearness, for the A button).
- Camera: fixed angle from the sea side (fov 38, 7.2 m up, 11.2 m back), follows the castaway. Sun arc leans to the camera's side in the north (front-lit island), away in the south (sun visible).

## Assets (all CC0; credits in `media/CREDITS.json`, proofs `media/licenses/models/`)
- `python tools/beached2_models.py` copies the listed models from `D:/dev/3d` into `games/beached2/models/{ksurv,kpir,knat,qpir,chars}/` (Kenney Survival / Pirate / Nature kits, Quaternius Pirate Kit, Quaternius Universal Base Characters + Modular Character Outfits Fantasy + hairstyles). Character base-colour maps are shrunk to 1024 px, normal / roughness maps dropped.
- `godot --headless --path . --script res://tools/beached2_anims.gd` builds `games/beached2/anims/ual.res` from Universal Animation Library 1 + 2 (34 clips; tracks re-pathed to `Skeleton3D:<bone>`, only the pelvis keeps its position track so one clip fits both bodies).
- `tools/beached2_inspect.gd`: prints character scene trees and every model's size.
- `godot --path . --resolution 1280x720 --audio-driver Dummy --script res://tools/shot_beached2.gd -- <dir>`: screenshots (backs up the save).
- Still copied from Beached and still used: item icons, UI art, data JSON, music, intro film (`games/beached2/art`, `data`, `music`).

## Not built / open
- The castaways are the pack's simple cartoon people (no face beyond eyes, 17 clips); a true Pixar-quality character would still be custom work.
- Animations the library lacks (fishing cast and reel, drumming, yoga, sandcastle, a real sleeping loop) borrow the nearest clip (`JOB_ANIM`).
- Easter-egg sheets (Heather / Emilia / Nicolas pictures), the 2D action pictures and the 2D skull-mode spider did not carry over.
- Hub tile / hero art reuse Beached's (`media/hub/game_art/wilson/`).
- Owner's files without a licence record, not used: `D:/dev/3d/crab.zip` (minecrab), `FBX-20261213T084242Z-1-001.zip` (Animated Woman).
- Never phone-tested; frame rate on a phone unknown (shadows, MSAA 2x, sky shader, ~200 model instances).
