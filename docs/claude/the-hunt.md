# The Hunt (id `sniper_hold`, Adventure, free): seven regions, 62 animals, and what is inside them

Owner, 2026-12-29: "make this game a real game": hunt animals, harder ones need bigger rifles, buy them in a shop with
points from hunting, an animal that is hit turns semi-transparent (skeleton, organs) and teaches where heart and lungs
are, regions with their natural species (North America, South America, Africa, Europe, Russia, Asia, Australia).
Before that it was one flat valley with Open Season, 24 Contracts and Practice; `sniper_hold_scenery.gd` still draws that
valley and is no longer used (kept: ask before deleting). Old saves (`sniper_hold_progress.json`) are left alone.

## Files (`scripts/games/sniper_hold/`)
| File | What |
|---|---|
| `_data.gd` | lists: `ANIMALS` (size 1-5 = rifle it takes, points, senses, herd, danger, `legal` false = protected, fact), `REGIONS` (animals, protected ones, price), `RIFLES`, `GEAR`, `ORGANS` (multipliers), `GOALS` (5 a region) |
| `_engine.gd` | the rules, pure logic: walking, wind, senses, tracks, voices, spotting, ballistics, organ hit, points, charges, save. `step(dt)` returns events |
| `_land.gd` | the ground of a region from a seed: heights, water, trees, line of sight |
| `_rig.gd` | the body of an animal as bones and organs, no picture: poses, `strike()` = which organ a line meets |
| `_beast.gd` | draws a rig; `set_xray(0..1)` = glass, `glow(organ)` |
| `_world.gd` (+ `_look`, `_plants`, `_rifle`) | 3D over the engine: `build()` + `build_step()`, `sync()`, the shot film (`film_start / film_step`) |
| `_fx.gd` | what flies and flashes in the world: the bullet with its shock cone and trail, the strike, the path through the body, dust of a miss |
| `_lens.gd` | what happens on the glass: sun glare, muzzle flash, smoke, and the scope (soft rim, eye shadow, coating) as one shader |
| `_shade.gd` | the shadows of the whole region, drawn once while it loads into one picture (red = sun on the ground, green = hills only); every quality level has them |
| `_hands.gd` | the rifle with gloved hands, drawn once at full sharpness into a picture the game lays over the view (`_show_gun`) |
| `_hud.gd` | compass, wind, scope, film labels, loading; `labels()` also names the organs in the Guide |
| `_game.gd` | flow (load, hunt, film, end), controls, saving, options, `review_*` for pictures |
| `_progress.gd` | points, what is bought, the hunter's book, goals (`user://sniper_hold_hunter.json`, CloudSave, merges two devices) |
| `_carousel.gd`, `_map.gd`, `_result.gd` | menus (map: `games/sniper_hold/MENU_MAP.md`), the world map, the end card |
| `_sound.gd` | shots, heartbeat, breath, birds, wind and most voices made by code; wolves and roars from the sound library |

## Rules that are easy to break
- Points: base x organ x distance x "unaware" x "first of its kind"; one size too small = only heart and brain count, two
  = never; two sizes too big = half. Purse = earned - paid - fines, worked out, so two devices never pay twice.
- Every animal's organs come from the same measurements as its picture (`tools/hunt_species.py`): move an organ there,
  bake again, and picture, hit and film stay in step.
- No blood, no gore; a hit animal falls once and is glass while the film runs. Protected animals: -300 and the hunt ends.
- **Nothing may be drawn or heard for the first time during a hunt.** A shader is built the first time it is drawn: the film's
  shaders froze the game 2.4 s at the first hit (v7), and voices worked out on first use cost 0.35-0.55 s after it.
  `World.warm_step()` draws each of them once behind the loading screen, one a frame; `Sound.hold` / `make_one` ready the sounds.
  A new effect, material or sound goes in there too, then run `tools/lag_sniper_hold.gd`.
- Bones and organs share one shader (`ivory`), hidden until the hide is see-through (xray > 0.10).
- The dark room of the film is drawn up to 1.6x sharper, only as far as the device has time left (`_ms` in `_game.gd`).
- Text at 1.4 = a canvas of 914x514: menus and HUD must fit there.
- Words such as Spine, Call, Run, Stand, Lion mean something else (or nothing) in `es.json` because of other games: the
  game says Backbone, Lure, Sprint, Get up, African Lion.

## Tools
- Animals: `tools/hunt_species.py` (measurements) > `tools/hunt_beasts.py` (sculpts) > `tools/hunt_beasts.gd` (packs) >
  `games/sniper_hold/beasts/`. `tools/hunt_beast_shots.gd` = the line-up.
- Pictures of plants, ground, rock and clouds: `python tools/hunt_art.py [leaves] [ground] [turf] [clouds] [--sheet out.jpg]`. Boughs need air
  between the twigs and big patches of light and dark, or they turn into flat shapes a few metres away.
- Rules: `python tools/hunt_run.py res://tools/test_sniper_hold.gd --timeout 100 [money|body|land|hunt|bot]`.
- The real scene, no window (start, walk, save, resume, shoot, film, end, in every region): `python tools/hunt_run.py
  res://tools/test_sniper_hold_play.gd --timeout 170 [0,1,2...]`.
- `Data.VERSION` is shown on the loading screen: raise it with every build that is handed out.
- Pictures: `tools/shot_sniper_hold.gd` (the game, steps in its header; a .pck as first step = an older build to compare), `tools/shot_sniper_hold_world.gd` (land only).
- Speed: `tools/cost_sniper_hold.gd` = what the sky, ground, each kind of plant ... costs the graphics chip, and which loading step
  is slow; a .pck as second word measures an older build. Compare back to back: other sessions share the chip.
- Hitches: `python tools/solo_run.py "" res://tools/lag_sniper_hold.gd <folder> <regions> [older .pck] --size 1280x720 --timeout 75
  --renderer forward_plus` = the worst frames round a shot and what loading spends its time on. Run it with `--renderer mobile` too
  before publishing (cold start of the phone renderer).
- `python tools/hub.py i18n` rewrites the Spanish files of all games: commit only this game's.
- The import cache is shared by all checkouts and keyed by path: a picture that changes under the SAME name can be swapped back by
  another session's import (2026-12-30: old leaves in the new game). Give a changed picture a new name until it is on master.
- Test windows need `--renderer forward_plus` on the owner's PC.

## State (2026-12-30): pack v7 live; v8 built to try (`Data.VERSION` v8t1), not published
- v8 (owner: "a bit of lag when the bullet hits the prey", graphics pass, Adventure category): first hit 2.4 s freeze -> worst
  frame 76 ms; the hunt itself costs the same as v7; the first region loads about 4 s longer (the shaders are built there now).
  New: cloud shadows that move, gusts over the grass, snow glitter, finer fur, film camera beside the bullet, dark blue room for
  the see-through animal, muzzle flash and smoke, sun glare, scope glass.
- Speed on the owner's PC (Intel UHD 600, 1280x720, 3D drawn at 0.60): 31 ms a frame in the Rockies, 39 ms in the jungle.
- Graphics pass (2026-12-30, pack v7): own painted art, baked shade, thrown animal shadows, rifle with hands, snow /
  motes / birds. Below High the light of plants and ground is worked out per corner (`vertex_lighting`): looks the same, much cheaper.
  Sky and far mountains draw last. All files of a region are read before the first shader (`Look.hold`).
- Leaves nearer than 10 m are not drawn while the scope is up (`near` in `_plants.gd`); trunks stay, they stop bullets.
- Not done: nobody has played it by hand or on a phone, sounds unheard, no real gamepad tried.
