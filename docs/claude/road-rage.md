# Karting Chaos (id `road_rage`, Arcade): 3D kart racing with items

Called "Road Rage" until 2027-01-01 (another publisher's 2017 game has that name; owner's new name and picture).
Id, files and save keys stay `road_rage`.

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
| `road_rage_game.gd` | modes, input (Pad / keys / split-screen touch), `TouchPad`, sounds, saving, stats, kit cfg |
| `road_rage_hud.gd` / `road_rage_result.gd` | what a player sees over the race / the card after it (2026-12-26) |
| `road_rage_style.gd` / `road_rage_tiles.gd` | the look (letters, slanted strips, buttons, stage) / the drawn menu parts (2026-12-26) |
| `road_rage_audio.gd` | engines, tyres, wind, gravel, boosts (2026-12-26, below) |
| `road_rage_fx.gd` | shaders, horizon, trackside things, air, `fading()`, far-away meshes (2026-12-26, below) |
| `road_rage_carousel.gd` | menus on `menu_carousel.gd` (map: `games/road_rage/MENU_MAP.md`) |

## How it works
- **Coordinates**: karts live on the x-z plane; height comes from the centre line. Heading `a`: forward = (cos a, sin a),
  growing `a` turns right. A 3D node's yaw = `-a - PI/2`.
- **Track edges**: `"grass"` (slow shoulder 7 m, then a barrier), `"wall"` (barrier at the road's edge: Neon Overpass),
  `"fall"` (nothing: you drop for 1.3 s and are put back on the centre line: Magma Keep, Stratos Loop).
- **Driving**: velocity is kept as a vector; sideways slide dies at `GRIP` x the track's grip (`DRIFT_GRIP` while
  drifting), so ice and drifts slide by themselves. Drift turn rate = `DRIFT_BASE +- DRIFT_RANGE` by steering;
  charge levels `DRIFT_LEVELS` -> `TURBO_TIME`. Slipstream: 1.4 s within 3-18 m behind a kart, in line.
  The start: see "Round D" at the end (rev counter; before 2026-12-26: throttle 0.15-0.9 s before GO).
- **Items** (`ITEM_ODDS`, rows leader / front / middle / back / last): Nitro, Triple Nitro, Seeker, Bouncer, Oil Slick,
  Decoy Crate, Bubble Shield, RAGE (autopilot, invincible, 1.5x speed), Storm (everyone ahead), Skyfall (the leader).
- **Computer drivers**: aim at a point ahead on a wandering lane, brake for the tightest bend in sight, drift long
  bends (Normal and Hard), dodge oil and decoys, go for boxes when empty-handed; a small rubber band (+-7%).
- **Speed class** 0-2 (Easy / Normal / Hard) = top speed for everyone + the rivals' skill.
- **The Figure-8** (Neon Overpass) crosses itself on a bridge: karts only search for their nearest sample close to
  the last one, and things only touch when their heights are within 2.5 m.
- **Saving**: only a Grand Prix (since 2026-12-26 also in the middle of a race, see "Campaign") (`user://road_rage_save.json`); picks and best times in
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
  {car, col}) is filled by the game's `_dress_karts()` before `load_race()`. The computer always drives a
  plain kart (owner, 2026-12-23) in the paints nobody took.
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

## Effects (pack v3)
All in `KartView` (`road_rage_world.gd`), driven by the kart's state each frame, nothing in the engine:
- **dust** (soft puffs in the colour of the ground, `world.ground_dust()`) when a kart is off the road
  on a "grass" edge; **tyre smoke** in a drift, a spin, hard braking and on the start line;
  **clods** (small boxes) in mud and off the road. Three `CPUParticles3D` per kart (web build safe).
- **skid marks**: `world.lay_skid()` writes strips into one MultiMesh of `SKIDS` (520) instances, the
  oldest laid again first. Two strips per kart per ~1 m of sliding.


## Look pass (2026-12-25, owner: "make all the graphics better ... everything")
- **Why it was pastel**: the game's colours are vertex colours, and the materials read them as linear. `_lit`,
  `_car`, `_ground`, `_glow` now set `vertex_color_is_srgb`: a colour looks as it is written. Light levels were
  retuned for that in `_apply_sky()` (the old numbers are in a comment there). Never turn the flag off again.
- **`world.quality`**: 2 = a PC with a real graphics card, 1 = phones and weak built-in Intel chips (the owner's
  PC), 0 = the web build. Sun shadows: two steps to 110 m and scenery casts them (2); one step to 48 m, only karts
  and the road's own things cast (1); none, a soft dark spot under each kart (0). Bloom (shining parts are 1.7 x
  white) on 1 and 2. `RR_QUALITY=<n>` in the environment forces one for a review shot.
- **Shape helpers** (all static, `road_rage_world.gd`): `rbox` (rounded box, what vehicles are made of; `Cars._b`
  calls it), `ring`, `rod` (a tube between two points), `model` / `plant` (a library model baked into the same
  SurfaceTool as vertex colours: lit, dimmed and instanced like every other shape; `plant` stands it on the ground
  at a height in metres). `box`, `cyl` and `ball` now shade themselves a little (darker foot, lighter crown).
- **Models**: `games/road_rage/models/` (19 from Quaternius Ultimate Nature, CC0, 1.3 MB). Leaves always take the
  colour the caller gives (the pack's own greens are dull); material names decide what is a leaf (`_read_model`).
  A tree is 1,200-1,700 triangles, so they stand only near the road (3-26 m); beyond that the old code-built
  tree. A model that is missing returns false and the old shape is built.
- **Scenery is cut into groups** of 40 neighbours (`_place`, `CHUNK`): a group out of sight is not drawn. Before,
  each kind was one MultiMesh, always drawn whole.
- **Also new in the world**: grain on shoulders, banks and the land (`_grain`, world-space so the pieces meet
  unseen), a 128 x 256 road picture with worn lanes, barriers with a cap and a foot, clouds or stars
  (`_sky_cover`), hills / peaks / a skyline on the horizon (`_build_backdrop`), item boxes with a "?"
  (`_item_box`), a wheel with rim and spokes, two-colour flames, rebuilt rocket / spiked ball / slick / bomb.
- **Kart and driver** (`road_rage_cars.gd`): the free kart was rebuilt (nose cone, front wing, pods, seat, engine,
  pipes, steering wheel); `_driver` is a suit with arms, a helmet with visor and stripe (Skull mode: a skull).
  The other fifteen vehicles keep their plans and gain rounded edges, the new wheels, driver and paint shine.
- **2D**: the ten power-up pictures (`draw_item`: drawn in a -1..1 square with outline and highlight), the item
  slot, the Landing's Garage button (`CarIcon`: your kart in your paint, with the word), the arrows of the Garage
  and the track picker (`Chevron`), the Garage's showroom (`preview()`).
- **Review**: `call:review_garage` opens the Garage (again = the next vehicle; `RR_CAR`, `RR_PAINT`).
- **Not done**: no new music or sounds; the fifteen other vehicles were not redesigned one by one (done 2026-12-26, see the end); themes
  without plants (city, lava, New York, most of the Viral Lap) changed only through light, shadows and shading.

**Item slot (2026-12-25, owner):** `Hud._draw` in `road_rage_game.gd`: a chunky metal frame in the
player's paint (`world.looks[player].col`) with corner bolts, a faint "?" while empty, the item pops
in (`slot_pop`, set in `Hud._process` the moment the roulette ends) and the frame glows (strong at
the pick-up, soft while held). Only the look: position and size are as before.
Sharpness: the Garage view and, on quality 2, the race views set `scaling_3d_scale` to the menu zoom
(the menus are drawn larger than their own units on big windows). Review runs of locked tracks need
`HUB_DEMO=0`.

## Car sounds (2026-12-26, owner: "whats missing is car noises ... revving of an engine, squealing tires")
- **Made, not recorded**: `tools/road_rage_sounds.py` computes 15 files into `games/road_rage/sfx/` (the shared
  library has no car sounds). `--check` measures loudness and every loop's seam. A loop's firing frequency there
  = `REF` in `road_rage_audio.gd`: change both.
- **`road_rage_audio.gd`** reads the karts every frame; the engine knows nothing about sound. `Revs` = revs from speed
  through `GEARS`; on the grid the throttle revs freely, and with "Accelerate by itself" on the engine blips alone.
  `Voice` (each person on this device) = four engine loops crossfaded by revs + one for a closed throttle + squeal +
  gravel (off the road, mud, kerbs) + wind. `Rival` = 3D players on the kart, the 3 nearest within 55 m, own doppler.
- Per vehicle `CAR_PITCH` (a tank growls, a saucer whines). Hovering vehicles and snow do not squeal.
- Everything is on the SFX bus at the "game" volume. `tools/rec_road_rage.gd` records a race headless to a WAV.

## Second look pass (2026-12-26, owner: "make the graphics better"; "when something wears off, it starts to fade")
- **Speed first**: on the owner's PC (UHD 600) the scenery's triangles, not the pixels, took the time. `_place()` now
  gives every mesh over `THIN_FROM` triangles up to two simpler versions for further off (`Fx.thin`, visibility ranges,
  heavy ones in groups of `CHUNK_HEAVY`) and ends small things where they are a few dots tall. New scenery through
  `_scatter` / `_place` gets this for free.
- **Automatic sharpness**: on weak Intel chips `road_rage_game.gd` (`_tune`, `_tune_sharpness()`) starts the 3D picture
  at 0.7 and moves it between 0.55 and 0.86 by the measured frame time. Other devices are not touched.
- **Wearing off**: `Fx.fading(seconds left, span)` = full, then sinking and beating quicker. The shield uses its last
  3 s (and plays `bubble_out`), RAGE its last 1.8 s (the kart shrinks back too), flames and speed lines the last 0.5 s,
  oil and decoys the last 3 of their 90 s, a seeker or bouncer its last 0.7 s. The blink after a hit gets steadier.
  Any new timed effect should use it.
- **Shaders** (in `road_rage_fx.gd`, no files): road (lines worked out per pixel, glow of the rails on the tar at
  night), ground (grass or sand detail by theme), bubble. Baked detail: `tools/road_rage_art.py` -> `games/road_rage/art/`
  (their `.import` files have mipmaps on). A missing picture falls back to the old materials.
- **New in the world**: hills in three hazy layers (`ridges`), painted clouds, a lower sun on five tracks, tyre stacks
  and arrow boards on the outside of bends, grandstands with people, start lamps that follow the countdown, bits in the
  air per theme, headlamp pools at night, a red glow when braking, sparks along a barrier, confetti around the kart at the flag.
- **Pictures and speed**: `tools/shot_road_rage.gd` (many tracks in one start; `bench:<track>` = frame times). On this PC
  always `--rendering-method forward_plus`, a hidden desktop, the dummy sound driver and an empty APPDATA.

## Campaign, ghosts, earned things (2026-12-26, owner's list)
- **Tracks**: 20 (`Tracks.TRACKS`); 14-19 are the tours, one 3.7-4.2 km lap driven twice (some change country on the
  way: `stages`). `Tracks.CUTS` = hidden dirt roads (17), found by driving through the bushes / crates / snow at the
  roadside; `prefs.found` draws a found one on the map. `tools/find_road_rage_cuts.gd` looks for new places for one.
- **Cups**: `Tracks.CUPS` (10), each with its speed class, the rivals' skill, how often they take shortcuts, mirrored
  tracks and Knockout races. Top 3 opens the next one; after every cup a **Coin Rush** (alone, 45 s, coins kept).
- **Knockout** (`rule "ko"`): the last kart at each red gate is out. Online ONE phone judges (`ko_judge`) and its list
  (`ko_log`) travels with every message: each phone deciding for itself gave a different order.
- **Mid-race save**: `engine.snapshot()` / `restore()`; taken up again with a 3-2-1.
- **The word** (2026-12-31, also in Wave King, Throttle and Mini Racers): the judge's phone writes the final order and times down when its race has
  ended (`engine.net_word`) and every phone that has it sends it on in each "k" message ("f"); the first word stands, `net_hear`. Before,
  each phone kept its own order: two finishes in the same thousandth, a finish still on its way or computer drivers still out gave
  different cards, and two phones could both count the win. The card waits up to 3 s for it (`WORD_WAIT`). Finish times are kept in
  thousandths, as they are sent. Wave King and Throttle still send "fin" for older games; Road Rage and Mini Racers never had one, so a table with an
  older host keeps each phone's own order. In a Knockout the judge waits 0.35 s at the finish line (`KO_WAIT`).
  Test: `tools/test_race_finish_online.gd -- --game=<id>`: three phones moved on by hand, with late and lost messages.
- **Host leaves online**: the first person still there drives the computer's karts on (`adopt` / `release`).
- **Ghosts** (`road_rage_ghosts.gd`): 5 points a second, packed; own best on the device, world best + dev team's best
  from the server (`supabase/migrations/20261226000000_race_ghosts.sql`; until that has been run only the own ghost
  shows). Time Trial has one speed for everybody (`TRIAL_CLASS`). A change to a track or to the driving needs a new
  `VERSION` there, or old ghosts drive through walls.
- **Earned things** (`road_rage_unlocks.gd`): vehicles, racers, colors, trails; `need` = a cup, a Coin Rush score or a
  feat. Shown in the Garage with what they ask, never sold, not even open to subscribers. All looks only.
- **Coins on the road** (owner): 5 for a weapon hit on a rival (`HIT_COINS`), 1 for each second in a slipstream;
  `race_coins`, shown small under the lap, paid with the result.
- **Name in the results**: `my_name()` = what is typed in Options > Your name, else the account's name, never an email.
- **Skyfall** hits within `SKY_R` 4 m (was 7).

## Scenery round (2026-12-26, owner: mountains "like a paper folded back and forth", more detail)
- `Fx.ridges`: four rings, each with a clean outline; slopes, snow and its ragged edge come from `HILL_SHADER` and one
  relief picture made at start. Before them `_treeline`. Never shade the rings strip by strip again: that was the paper.
- `Fx.person` (legs, shirt, face, hair / cap / hat, arms, flags), in the stands and in groups round the lap (`_fans`);
  `CHEER_SHADER` lets each hop at their own moment. `Fx.shop` / `shops`: shops by the road in each country's colours.
- Both have their own simple far version (`plain` in `world._place`): `Fx.thin` turned people and shops into lumps.
- New York has real towers and brick blocks (`_pane` = a window of two triangles). Buildings made of panes set `w.whole`
  so they are never simplified: the panes would vanish.
- Speed of the tours: on phone quality every light thing has an end distance, and a group ends where it gets longer
  than 55 m (heavy) / 150 m (light): ten sparse trees over 130 m used to be drawn whole at their nearest detail.
- Ground close by: blades and flowers, ripples and stones, glints in snow (`kind` in `GROUND_SHADER`; not on the web).
- Close looks: `tools/shot_road_rage.gd` with `<track>:<secs>:shop`, `:fans`, `:stand`.

**Tests**: `test_road_rage.gd` (`--rules`, `--rest`, `--tracks=a-b`), `test_road_rage_flow.gd` (the game around the
races), `test_road_rage_online.gd` (three phones). One after another on a busy PC: together they run into their time limit.

## Vehicles, second look pass (2026-12-26, owner: "check the vehicles graphics")
- `road_rage_bodies.gd` (new): the shapes. `loft` = a smooth body through cross-sections `[z, half width, bottom, top]`,
  `stripe` on top of one, `slab` = a flat outline with a thickness (fins, wings, coffin), `lamp`, `tail`, `arch`
  (mudguard), `cab` (open: roof on pillars), `cockpit`, `spring`, `licks` (flames), `grille`, `plate`, `track` (tank).
- `road_rage_cars.gd`: all vehicles but the kart redrawn or finished (dragon, chariot, throne got details only). Every
  one shows its racer: six used to hide it (pickup, hot rod, bus, monster truck, tank, saucer). A new vehicle must too.
- Cost: 7,000-21,000 triangles with wheels and driver (the kart: 17,000). Computer drivers stay in plain karts.
- Pictures: `shot_road_rage.gd` `<track>:<s>:car-<id>` = your kart is that vehicle, seen from behind in a race.

## Round D (2026-12-26, owner: checkpoints, revs, lights, "make them look like a professional race would look")
Reference pictures: `D:/Dev/minigame art/road rage/` 1 shop, 2 garage, 3 race screen, 4 course selection. Used as
direction only (no names, logos or art of the games they come from).
- **Cups = regions** (`CUPS`, `"region"`): three races each, 2-4 laps, gentlest first (Countryside, Beach, Desert, Sakura,
  Rome, Snow, City, Lava, Sky); the last, Grand Prix, has a track of every region (nine races, 2 laps). Nowhere to fall
  off before the eighth cup (test). Cup ids are save keys and were kept. The long tours (`TOURS`) belong to no cup.
  Eleven new tracks (ids 20-30). A cup race's laps come from `race_of()`.
- **The road never lies under the ground** (`build()` clamps small dips, lifts the track for deep ones): that was the
  short black stretch in the neon city.
- **Crates**: `rbox()` winds its faces both ways, so any material on it needs `CULL_DISABLED`, or sides are missing.
- **The start**: `Kart.rev` (0.12 idle .. 1) climbs with the throttle on the grid (`REV_UP` / `REV_DOWN`). In the yellow
  (`REV_YELLOW` .. `REV_RED`) at GO = rocket start (event value 2 near the middle); touched the red at any moment =
  `cooked`: the engine floods, 1.3 s without power. The computer still rolls dice. The needle follows the gears later
  (`_needle`, `gear_of`), only for people's karts.
- **Checkpoints**: `track.checks` (2-7 a lap), event `["check", id, [number, seconds behind the first one through]]`; blue
  arches in the world, bars on the map, a floating marker, the gap on screen. Not in a Knockout (its red gates count).
- **Coin Rush**: one lap against `coin_secs()` (30-90 s by length); it ends at the line.
- **Race screen** (`road_rage_hud.gd`): strips in the upper corners, round map and rev counter in the lower ones; with
  thumbs on the glass (`game.thumbs()`, or `RR_TOUCH=1` for pictures) the two dials move up to the sides. The rev counter
  is on the right (map on the left), larger until GO. Three red lights one by one, then all green.
- **Menus**: `games/road_rage/MENU_MAP.md`. `RaceButton.say()` sets a button's word (its `text` stays empty: tests that
  look for a button's text will not find it). Garage and Shop share one turntable that fills the screen (`_aim()`
  moves the camera so the kart stands beside the panels).
- **Pictures** `games/road_rage/pics/`: made by `tools/bake_road_rage.gd` (tracks / cars / racers / cups). Run it again when
  a track, vehicle or cup changes its look, or is added: a missing picture leaves a plain dark card.
- **Shop shows no speed figures** although the reference has them: every vehicle drives the same.
- Pack v6 LIVE 2026-12-26 (rounds A-D: sounds, look, cups, ghosts, earned items, this round). Not hand-played, not phone-tested.

## Garage and Shop apart (2026-12-26, owner: "the store is NOT the garage")
- **Garage** = `g.owns()` only. **Shop** has its own button on the Landing (`ShopIcon`) and lists `Unlocks.wares(kind)`:
  what has a price or a need. Before, a subscriber "owned" everything with a price, so their Garage was full.
- **Subscribers** take a priced thing for nothing, one by one, in the Shop: `buy()` notes it in `prefs.got` ("kind:id").
  When the subscription ends those lock again; what was bought with coins stays. What they wore before this change
  counts as taken (`_check_prefs`). Taken things do not count for the Collector badge (vehicles bought).
- **F9** in the Garage or the Shop: a subscriber sees them as a free player and pays with coins (F9 again: back).
- **Prices** (measured 2026-12-26 from the computer's race times, estimates for hits and slipstreams): a cup takes about
  8 minutes and pays about 470 (Countryside) to 790 (Sky) when won, about 60% of that for third places: 60-100
  coins a minute. Everything for sale costs 53,900 since 2026-12-28 (round 5): vehicles 30,200, racers 13,100, trails 10,600
  (until then 23,000: vehicles 17,000, racers 3,500, trails 2,500).
- **Pirate** rebuilt (`Cars._pirate`, `_captain`, `Bodies.tricorn`); heads got rounder balls (their edges showed as teeth).
  Pictures: `tools/bake_road_rage.gd ... racers`.
- Pack v7 LIVE 2026-12-26 (this section and the rev counter on the right). Not phone-tested.
- **Before an export after new pictures**: other worktrees share the import cache and can put their older pictures back.
  `touch` the changed webp files, export, then check that the pack holds the current ones.

## Scenery, shortcuts and ceremony round (2026-12-27, owner's list)
- **New files**: `road_rage_peaks.gd` (mountains: one ridge mesh, looks alp / polar / ice / ash / ink, and basalt), `road_rage_rome.gd`
  (Rome and the aqueduct), `road_rage_sights.gd` (one great sight per country), `road_rage_tunnels.gd` (tunnels, city
  blocks over the road, sewers), `road_rage_ads.gd` (billboards), `road_rage_crowd.gd` (spectators), `road_rage_podium.gd`
  (the end of a cup), `road_rage_trophies.gd` (the trophies, thirteen since 2026-12-28, also used by `tools/bake_road_rage.gd`).
- **Mountains are never cones** (owner: "rounded spikes"): use `Peaks.strew()` / `Peaks.mesh()`.
- **One great building per track**: `Rome.open_spot()` finds where most of the lap looks at it; `Sights.ALL` names it (wheel,
  palace, ice castle, volcano, lighthouse, castle, fort, lady with a torch, sphinx, iron tower and chateau ...); Rome has the
  arena. Never strew a famous building along the lap. The countryside's farms are `road_rage_farm.gd`.
- **Aqueduct Run**: the road climbs onto the aqueduct (`Tracks.LIFTS`), and a second one crosses over the start stretch.
- **Laps are 25% longer** (`SCALE` 1.5 -> 1.875), **73 shortcuts** (`CUTS`; kinds sewer, drain, cave, ice, tomb, lava) that
  leave the road for good, and **tunnels** (`TUNNELS`). Because of that: `Tracks.VERSION` 2, a new ghost `VERSION`, best
  times start again (`_best_key`), and online play asks for the same version (`NET_SHAPE`).
  After a change to `CUTS` run `test_road_rage.gd -- --cuts=0-99`: it drives every one both ways.
- **Billboards**: `games/road_rage/art/ads.webp`, made by `tools/road_rage_ads.py` (six logos, 18 live games; it stops when one of
  them is in development or hidden). Every third board is a logo; two stand beside FINISH. Never a game rated older
  than this one. `w.reserved` keeps scenery out of the line of sight. New live game worth showing: add it there, run it,
  import, done.
- **Coin Rush**: the coin worth five is big, gold, with a silver star and a halo (red looked like something to avoid).
- **Podium** (`game._ceremony()`): after the last race of a cup, on the finish straight itself. Coins and saves are
  written before it starts; a tap, key or Back ends it; the card then comes over it. Pictures:
  `menu:podium:<cup>:<my place>:<tenths of a second>`.
- **The FINISH arch and its lamps hang at 7.8 / 5.95 m**: lower, the chase camera went through the lamps where the road
  climbs, and the screen was black for a moment (New York).
- **Bends are gentler since the tracks grew**: the computer's limits for drifting were lowered with them (`_steer_ai`: 0.019 / 0.0095).
- **`BUILD` in `road_rage_game.gd`** (8.1): the number of the build being tested, in the Landing's corner while it is newer than
  the published pack. Raise it with every build handed to the owner.
- **Box count**: `HUB_DEMO=0 python tools/hub.py boxes road_rage`, then look at the knockout / cup_over / bonus_over pictures:
  without `HUB_DEMO=0` they are the subscribe card, with only `HUB_SUB=1` the Landing (and the count still says "ok").
- **Tests and pictures need an empty APPDATA each**: a folder that picture runs have used holds won cups, coins and a name,
  and the flow and online tests then fail on them.
- **More pictures**: `shot_road_rage.gd` `<track>:<secs>:` + `at<permille>`, `side<permille>`, `tun<n>`, `intun<n>`, `lift<n>`,
  `landmark`, `arena` (the great sight), `ad`.

## Shortcut mouths and walls (2026-12-27, owner: "the texture is missing", "you can kinda get stuck there"; test v9.1)
- **Ground at a mouth** (`extras._cut_road`, `_row`, `_past`, `_on_row`): a shortcut's surface is laid in half-metre rows, each cut off
  at the line where the road's own ground ends (deck edge, or the shoulder's end on "grass"), at the road's height there and at its own
  height 3 m further. Before, it began full width where its middle had left the road: the corner beside the road was a hole. A gap in the
  barrier is made only on the side the shortcut leaves on (`md` at `a` / `b`; `s0` / `s1` = where it heads for, not always the same side).
- **Heights**: `Tracks.cut` keeps a mouth level with road and shoulder; on steep roads the bank rule used to lift it up to 1.5 m.
- On tracks without a shoulder the corner belongs to the shortcut (`_enter_cut`, `more`), so a kart is held there.
- **Walls** (`engine._wall`, `_along`): the nose stops at a wall, not the kart's middle; a knock costs speed by how square it is; along the
  wall it scrapes at half speed; a kart facing a wall is turned along it (with the race when it stands square). Before, a head-on kart had
  no speed, so no steering, and stood in the barrier until it reversed. Same rule at every barrier and inside shortcuts.
- **Tests**: `test_road_rage.gd -- --exits=a-b` (out of every shortcut across the road: moving again within 2.6 s, worst 1.5; nose at most
  0.35 m in) and `test_road_rage_mouths.gd -- --tracks=a-b` (is there ground, and no step, on a grid over every mouth; a minute for all).
  Pictures: `shot_road_rage.gd` specs `N:5:mouth0`, `N:5:mouthout0`. Run the first two after any change to `CUTS`.

## Wall at a mouth, the podium's crowd (2026-12-28, owner: neon city "there's a gap there that needs to be filled in"; "strange audio of people talking?"; test v9.2)
- **Wall beside a ramp** ("wall" edge: Neon Overpass, Skyline Dash, Midnight Express): the road's wall was left out by whole 2 m pieces
  (`extras.gaps`), so it ended up to 3 m before the ramp's own fence began and one saw through the corner into the dark under the street.
  In a gap piece `_build_road` now lays the wall in 25 cm bits and leaves out only those inside the ramp's width (`extras.in_mouth()`).
  `gaps` itself is unchanged (billboards, spectators and lamps still keep clear by whole pieces). "grass" tracks: not changed, the land
  lies behind their barrier.
- **Podium sound**: `ambient/crowd_chatter` in the shared library is a recording of people talking in a bar: never use it for a cheering
  crowd. The podium plays Road Rage's own `crowd_cheer` (`tools/road_rage_sounds.py crowd_cheer`: ninety drifting voices, claps,
  whistles; computed, its own random numbers). Nobody has listened to it yet (measured only: loudness, loop seam, 250-4000 Hz).
- `road_rage_sounds.py <name> ...` makes only the files named: a full run changes every file's bytes when the encoder was updated.
- Pictures: `shot_road_rage.gd` specs `N:5:mouthnear0`, `N:5:mouthnearout0` = a mouth from close by and low (the file is named `mouth0`).

## The neon city rebuilt (2026-12-28, owner: "go over the graphics. make it better"; test v9.3)
A round of pictures across the tracks showed the neon city (Neon Overpass, Midnight Express) far behind the rest: black boxes
with four glowing bars over empty dark ground. Only that theme was changed.
- **`road_rage_neon.gd`** (new): the land beside the road is a city on a grid, blocks of `CELL` 46 m with 9 m streets. A block
  within `REACH` 135 m that is clear of road, shortcuts and reserved places gets one great tower (taller further from the road)
  or up to four buildings; four kinds (`_building`). Turned only by quarter turns, so they stand square to the streets.
- **Windows cost no triangles**: `TOWER_SHADER` works them out per pixel from the wall's own position (2.05 x 2.9 m in the
  world, whatever the building's scale): lit and dark ones, whole lit floors, shop fronts with a sign band on the street floor,
  far off the average glow instead of dots. A wall colour with alpha 0 carries no windows (ledges, roofs, masts): `_p()`.
  Neon edges, roof signs and beacons are a second small mesh in the world's glow material. Skull mode: green and violet.
- **Streets on the ground**: `GROUND_SHADER` kind 4 (same 46 m grid: change both together): kerb lamps, a dashed middle line,
  car lights that drive (white one way, red the other), paving on the blocks. Not on the web build (quality 0), as kinds 1-3.
- City ramps have a dashed line of light down the middle (`extras._cut_road`, outside the sewer).
- Cost: Neon Overpass 45 ms a frame against 47 ms on Skyline Dash in the same run on this PC (`bench:3`, `bench:9`); about
  137,000 triangles, as before.
- Not changed: the Viral Lap's Ball Run stretch (theme "viral", its own bars), the far skyline ring, every other track.
- Menu pictures of the two tracks rebaked (`tools/bake_road_rage.gd ... tracks:3-3 tracks:16-16`).

## Round 5: longer and harder races, Throttle's mountains, a bigger shop (2026-12-28, owner: "Add more races. Longer and harder races ... The game throttle did really well with the graphics for mountains ... make this one better. Add more to the shop"; test v9.4)
- **Six tracks** (37 now; indices 31-36, appended, so no old track, best time or ghost changes; `Tracks.VERSION` untouched):
  Switchback Ridge 2.4 km and Thunder Gorge 3.0 km (mountain, 13-14 m wide, hairpins), and four marathons of about
  5 km a lap, two laps: Summit (mountain), Blizzard (snow, grip 0.6), Scorpion Trail (egypt), Typhoon Coast (tropical).
  Shapes come from a scratch generator (polygon corners rounded to chosen radii, hairpin zones, a point every 18 m: the
  game's Catmull-Rom swings out when points are unevenly spaced).
- **Three cups after the Grand Prix** (13 now): Mountain Cup (class 2, top 36), Marathon Cup (the three marathons 34-36,
  top 37), Legends Cup (five races on long tracks at three laps, two mirrored, one Knockout, top 38, skill 1.045). The
  computer's winning times at class 2: 3.6 to 5.3 minutes a race on the new tracks. Trophies in `road_rage_trophies.gd`.
  "crown" keeps its place and its rule (a race of every earlier cup); the test now wants "legend" last.
- **Extreme** speed (Single Race and 2 Players only): `Game.EXTREME` = top 37, skill 1.035, cuts 0.7 passed as options over
  class 2. Never sent online (older packs clamp the class to 0-2): the online table shows and sends Hard.
- **Mountains**: `Peaks.strew` on quality 1-2 builds a finer mesh with smooth normals and wears `Peaks.material()`
  (`Peaks.SHADER`: rock in layers, gullies and a ragged snow line from the relief picture, scree and grass at the foot).
  It goes through `world.scatter_mat`, which `_scatter` hands to `_place`. Quality 0 (web) keeps the facets.
- **Firs**: `road_rage_plants.gd` is a copy of Throttle's fir (cards with `art/leaves.webp`, a copy of Throttle's
  picture, CC0 Quaternius, credited); mountain and snow tracks on quality 1-2. A fix in one file is made by hand in the other.
- **Shop**: 7 racers (Chef, Sorcerer, Rodeo Rider, Deep-Sea Diver for coins; Yeti, Champion, Legend earned by the new cups),
  5 vehicles (Bumper Car, Steam Engine, Longship for coins; Snow Plow and Golden Comet earned), 7 trails, 3 earned colours.
- **Shortcuts and tunnels on the six tracks** (same day, owner: "add shortcuts and tunnels to the new tracks"; test v9.5):
  13 winding shortcuts (Switchback 1, Gorge 2, Summit 1, the other three marathons 3 each; the first of each goes
  through a cave, ice or a tomb) and 8 tunnels, found by `tools/find_road_rage_extras.gd` (kept this time: a random
  search for the shortcuts, then tunnel places clear of them; on a track that has its shortcuts it only looks for
  tunnels; Switchback Ridge is all hairpins and got a short tunnel, 46 samples, on a bend of 42 m). Each shortcut saves
  1 to 4.5 s in the drive test. On the three mountain tracks the first finds failed `test_road_rage_mouths.gd` (a step
  of 0.3-0.65 m where the side road meets the bank, one hole): the finder now wants level road at both mouths. Summit
  Marathon kept a single shortcut: its other candidates all failed that test, level road or not (cause not found).
- **The hour of the day** (owner: "keep improving the graphics"): a track's `"mood"` picks one of `World.MOODS`
  (gold, dusk, sunset, storm, dawn): sky, sun colour, haze and how high the sun stands. Thunder Gorge storm, Summit gold,
  Blizzard dusk, Scorpion sunset, Typhoon dawn. `sun_e` stays over 1 (below it a track counts as a night track). Skull
  mode keeps its own hour. Stonewater's stretch of the Viral Lap got the card firs too.

## Gamepad and sound rules (owner, 2026-12-28, test 9.7)
- Gamepad: right trigger = gas, left trigger = brake / reverse, A = handbrake (drift), X / B / Y = item (`JOY_MAP` in `road_rage_game.gd`, handed to the Pad as `joy_map`; an app without `joy_map` keeps A B X Y = gas, brake, drift, item). With a gamepad the stick only steers. Since test 9.8 (owner 2026-12-29: on his app the triggers did nothing and B still braked, i.e. the old layout) the game also reads the gamepad itself (`_joy_read()`), so the buttons are the same on an app whose Pad has no `joy_map`; there a Pad part counts only while the gamepad button behind it is up. Test: `tools/test_road_rage_gamepad.gd` (a real race in a window, a faked controller, both kinds of app).
- Nothing but the countdown is heard before GO (no engines, no rev pops), and nothing from the race once every driver on this device is over the line (`RaceAudio.racing()`, `_mute` in `_events`): the computer drives a finished kart on and used to ring its boxes and boosts. A finished kart's own events are silent in split screen too. A race taken up again (3, 2, 1) is silent while it waits.
- No pop on every throttle lift or boosted gear change; a gear change waits a second after the last one (speeds on a gear's edge used to flutter); the overrun loop (`engine_off`) only sounds when the throttle is really shut (`Revs.closed`), not in a gear change.
- **First start** (2026-12-31): `warm_start.gd` (games-notes.md "First start without a freeze"). Every shader through `Fx._shader`; a new kind of StandardMaterial3D = a line in `PLAIN` (`road_rage_game.gd`); the race is built in parts under one root, `world.race_root()`.
