# Road Rage (id `road_rage`, Arcade): 3D kart racing with items

Started 2026-12-23 (owner: "a racing + combat game ... singleplayer and multiplayer ... call it ROAD RAGE ... 3D").
A kart racer in its genre's shape (item boxes, items by race position, drift mini-turbos, slipstream, rocket
start). Everything is original: own item names and looks, own tracks, own drivers, no model or picture files
(all shapes are built in code). IP: never name or copy another kart game's items, characters or tracks.

## Files (`scripts/games/road_rage/`)
| File | What |
|---|---|
| `road_rage_tracks.gd` | the 6 tracks as DATA (control points, width, edge kind, grip, pads, box rows, mud) + `build()` -> evenly spaced centre-line samples (2 m) shared by engine and world; `CUPS` |
| `road_rage_engine.gd` | the race, pure logic: `setup(track, humans, speed_class, solo)`, `step(dt)`, `events`; karts (`Kart`), items, computer drivers, places |
| `road_rage_world.gd` | 3D: road ribbon, kerbs, shoulders, barriers, banks, arch, pads, boxes, scenery per theme (MultiMesh), `KartView`, items on the road, chase cameras |
| `road_rage_game.gd` | modes, input (Pad / keys / split-screen touch), `Hud`, `TouchPad`, `ResultCard`, sounds, saving, stats, kit cfg |
| `road_rage_carousel.gd` | menus on `menu_carousel.gd` (map: `games/road_rage/MENU_MAP.md`) |

## How it works
- **Coordinates**: karts live on the x-z plane; height comes from the centre line. Heading `a`: forward = (cos a, sin a),
  growing `a` turns right. A 3D node's yaw = `-a - PI/2`.
- **Track edges**: `"grass"` (slow shoulder 7 m, then a barrier), `"wall"` (barrier at the road's edge: Neon Overpass),
  `"fall"` (nothing: you drop for 1.3 s and are put back on the centre line: Magma Keep, Stratos Loop).
- **Driving**: velocity is kept as a vector; sideways slide dies at `GRIP` x the track's grip (`DRIFT_GRIP` while
  drifting), so ice and drifts slide by themselves. Drift turn rate = `DRIFT_BASE +- DRIFT_RANGE` by steering;
  charge levels `DRIFT_LEVELS` -> `TURBO_TIME`. Slipstream: 1.4 s within 3-18 m behind a kart, in line.
  Rocket start: throttle first pressed 0.15-0.9 s before GO; held more than 2.2 s = wheelspin.
- **Items** (`ITEM_ODDS`, rows leader / front / middle / back / last): Nitro, Triple Nitro, Seeker, Bouncer, Oil Slick,
  Decoy Crate, Bubble Shield, RAGE (autopilot, invincible, 1.5x speed), Storm (everyone ahead), Skyfall (the leader).
- **Computer drivers**: aim at a point ahead on a wandering lane, brake for the tightest bend in sight, drift long
  bends (Normal and Hard), dodge oil and decoys, go for boxes when empty-handed; a small rubber band (+-7%).
- **Speed class** 0-2 (Easy / Normal / Hard) = top speed for everyone + the rivals' skill.
- **The Figure-8** (Neon Overpass) crosses itself on a bridge: karts only search for their nearest sample close to
  the last one, and things only touch when their heights are within 2.5 m.
- **Saving**: only a Grand Prix, between races (`user://road_rage_save.json`); picks and best times in
  `user://road_rage_prefs.json`.

## Tests
- `tools/test_road_rage.gd` (headless): track geometry (bend radius, no touching stretches), 18 full computer races
  (6 tracks x 3 classes), rocket start, wheelspin, slipstream, item odds, each item. `-- --geo` = geometry only.

## Not built (2026-12-23)
- Online multiplayer (2 Players is split screen on one device). Live position sync has no precedent in the hub and
  would send many Realtime messages per second: an owner decision.
- A second gamepad for player 2; tile / hero pictures; own music; jumps or ramps; drivers with faces; mirror mode.

## Look and review notes (2026-12-23)
- Lighting: linear tonemap, no specular, no sky reflections, `fog_sky_affect` 0.25. Filmic tonemap plus sky sheen turned the flat colours pastel (red karts came out salmon).
- The result card hides the HUD and the on-screen pad (`_layout_views()` reads `over_shown`).
- `GameInfo.result("win")` counts "Wins" itself: never add it by hand as well.
- Screenshots: `tools/shot.gd` with `call:review_play` (starts the last mode from the Landing), `call:review_auto` (the computer drives kart 0), `call:review_next_track`, `call:review_versus`, `call:review_items`, `call:review_rage`, `call:review_finish`. These runs write the real `user://stats_road_rage.json` and prefs.

## Owner picture and first publish (2026-12-23)
- Landing = the owner's picture `games/road_rage/landing_bg.jpg`, shown whole (STANDARDS §9.1); its painted title replaces the drawn one. `RoadArt.pic_rect()` gives where it sits; `layout_extra` places PLAY / RACES / 2 PLAYERS over the empty road in its lower right and Records / Options lower left. The drawn sunset road stays as the fallback.
- Hub tile + preview: `media/hub/game_art/road_rage/` (the same picture scaled whole). APK-side: phones show them after the next app release.
- Pack v1 LIVE 2026-12-23, on master.
