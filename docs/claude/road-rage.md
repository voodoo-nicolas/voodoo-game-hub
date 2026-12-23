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

## Online (pack v2, 2026-12-23)
2 to 4 people, one phone each, over the shared `OnlineTable` (5-letter code, lobby, seats). No server
logic and nothing stored: every phone runs the whole race engine.
- **Who drives what**: seat n drives kart n - 1 (`my_id`); the host's phone also drives the computer
  karts (ids people..5). All other karts are `remote`: `_ghost()` moves them from the last message
  (position + velocity turned by the yaw rate, `NET_LAG` 0.08 s assumed, eased; snap past 14 m).
- **Messages** (`tbl.send_event`, every payload carries the race id "r"; other ids are dropped):
  "k" every `NET_SEND_SEC` 0.2 s = `engine.net_pack()` (23 numbers per owned kart); "use" when an
  owned kart uses an item (the thing it made appears on every phone with the same id; ids are
  `(lowest owned kart + 1) * 100000 + n`); "hit" decided on the victim's own phone; "gone" when an owned
  kart ran into a thing. `engine.net_out` collects them, `_net_frame()` sends them.
- **Race start**: the table's state `{"r", "track", "speed", "n"}`; a new "r" starts that race on every
  phone (`_on_remote_state`). The host's NEXT RACE moves to the next track. Guests wait on the result card.
- **Clock**: each phone's own. The countdown starts when the state arrives, so phones are apart by the
  network delay (not corrected). Finish times are each kart's own phone's; all phones show the same.
- **End**: when every person present has finished, or 25 s after this phone's own finish. A phone silent
  for 6 s: its kart is `gone` (hidden, "X left").
- **Pause**: the game node runs `PROCESS_MODE_ALWAYS` online; the pause menu opens but the race goes on
  (inputs zeroed). Home leaves the table (the scene reloads). No Restart for guests; the help is off.
- **Message volume**: 5 a second per phone plus items: 3 phones measured 14.7 a second in
  `tools/test_road_rage_online.gd`; 4 phones about 20. Each is delivered to every other phone, so a
  4-phone race is about 60 deliveries a second on Supabase Realtime. That is why the cap is 4, not 6.
- **Tests**: `tools/test_road_rage.gd` (three engines, messages as JSON, 0.15 s late: all finish, copies
  within 9 m, every thrown thing appears elsewhere, a silent phone is dropped);
  `tools/test_road_rage_online.gd` (three whole game scenes through the fake Realtime server of
  `tools/test_online_table.gd`: host, join by code, Start, race, results, NEXT RACE). The second writes
  saves: run it with `APPDATA` pointed at a scratch folder.
- **Not built**: rejoining a race in progress (a rejoiner waits for the next race), a shared clock,
  an online leaderboard of its own, voice / emotes, more than 4 people, matchmaking with strangers.
- Landing buttons: a button is never narrower than its word + 48; `layout_extra` shrinks the word first.

## Round 3 (2026-12-23): Garage, 14 tracks, the Viral Lap
Owner's request: pick your colour, a shop of vehicles, a track per region (Japan, Rome, tropical
islands, mountains, France, New York, Egypt), the desert track made Arabic, and a bonus "viral" lap.
- **Files**: `road_rage_cars.gd` (12 paints, 16 vehicles built in code, prices), `road_rage_themes.gd`
  (palettes + scenery of the new themes, the Viral Lap's 8 stretches). The world's own six themes stay
  in `road_rage_world.gd`; `Themes.build()` is asked first, so "desert" now comes from the themes file.
- **Vehicles are looks only.** The engine never knows which one a kart wears; all fit a kart's
  footprint (test). `KartView.build()` rebuilds body, wheels and flames; `world.looks` (kart id ->
  {car, col}) is filled by the game's `_dress_karts()` before `load_race()`. The computer's drivers get
  `Cars.rival_car(id, track)` (not random: online every phone must agree) in the paints nobody took.
  Online each phone's vehicle id and paint ride in its "k" message ("v", "c"); `world.set_look()`.
- **Coins**: play money, in `road_rage_prefs.json` ("coins", "owned", "car", "color" = paint index).
  A finish pays `COIN_PLACE` [60, 45, 35, 25, 20, 15] x `COIN_CLASS` [1, 1.25, 1.5]; a time trial 20
  (+30 for a new best); a split-screen race 30; a cup trophy 150 / 80 / 40. 16 vehicles cost 17,000
  in all: about 280 wins on Normal. Never sold for money; not in the cloud save (the game has none).
- **Garage** (`road_rage_carousel.gd`): a second `World` in its own SubViewport (`own_world_3d`)
  shows the vehicle on a turntable (`world.preview()` / `turn()`), made when the screen first opens.
  The old "Kart colour" row in Options is gone (old saves: colours 0-5 are the first six paints).
- **Tracks 6-13**: drawn by formula (circle + waves, or a rounded rectangle) and pasted as points.
  Cups: Rookie (3), Rage (3), Voyager (Coconut Cays, Sakura Circuit, Eagle Ridge, Skyline Dash),
  Heritage (Circus Maximus, Pharaoh's Run, Lavender Lanes, Viral Lap). Cups may have 3 or 4 races.
  Coconut Cays = "fall" edge over an animated sea (boardwalk on posts); Skyline Dash = "wall" edge,
  raised 6-14 m; Circus Maximus = a plain oval, 4 laps. Track id "canyon" is now Oasis Bazaar.
- **New world helpers**: `_scatter(..., i0, i1)` (a stretch of the lap only), `_gates(lit, glow,
  samples, sink)` (a mesh across the road: torii, arches, pylons, bunting), `_sign(i, text)` (gantry
  with a Label3D), `_place()`.
- **Viral Lap** (theme "viral"): `Themes.SECTORS` = Last Shift (factory at night), Ink Ninja (ink
  forest), Ball Run (neon city), Beached (island camp), Chess (giant pieces), Evolution (pond life),
  Stonewater (autumn valley, standing stones, a wolf), Star Runner (planets). The road's shoulder and
  banks take each stretch's colours (`_pal_at`, blended over the last tenth); sky, light, fog and the
  far ground ease to the stretch the first camera's kart is in (`update()`; split screen: both halves
  follow player 1). Game names on the gantries are hard-coded titles: update them if a game is renamed.
- **Review**: `RR_TRACK=<n> RR_SECS=<s>` + `call:review_env` in tools/shot.gd puts the camera `s`
  seconds into track `n` with the computer driving.
- **Not built**: vehicles with different handling; a second player's own vehicle on the split screen
  (player 2 drives a kart in the next paint); coins in the cloud; per-track music; Skull-mode look
  of the new tracks was not reviewed in screenshots.
- **At the round-3 publish (pack v3)** put these in the manifest's `games` entry (kept out until the
  pack is up, since master's manifest is what live apps read):
  - desc: "3D kart racing with items. Drift for mini-turbos, slipstream your rivals and nail the rocket start on tracks that each drive differently. Boxes hand out rockets, oil slicks, shields and more: the further back you are, the stronger the item. Fourteen tracks from Japan to Egypt, plus a bonus lap through the hub's other games. Grand Prix cups, single races, time trials, two players on a split screen, or up to four online. Win coins and fill your garage: a bus, a bathtub, a rubber duck..."
  - desc_es: "Carreras de karts en 3D con objetos. Derrapa para conseguir miniturbos, aprovecha el rebufo de tus rivales y clava la salida turbo en pistas que se conducen cada una a su manera. Las cajas reparten cohetes, manchas de aceite, escudos y más: cuanto más atrás vas, más fuerte es el objeto. Catorce pistas, de Japón a Egipto, y una vuelta extra por los otros juegos del hub. Copas de Gran Premio, carreras sueltas, contrarreloj, dos jugadores a pantalla dividida o hasta cuatro en línea. Gana monedas y llena tu garaje: un autobús, una bañera, un patito de goma..."

