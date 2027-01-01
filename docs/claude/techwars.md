# Rust Pilot (id `techwars`, Adventure (owner 2026-12-30; before: Action), free; "In development" until pack 3, LIVE 2026-12-30)

Owner's request: "make a game where youre inside a mechanical robotic armor. you fight against other robots in a post apocyliptic
world." First person inside a 4.6 m suit, landscape, everything built in code (no models, no texture files). 75 missions in five
places (15 each, every fifth a boss; 50 until pack 3), each a chain of 5 to 8 objectives, Survival, online battles (2 to 4), a Shop paid in XP, feats that bring what is not sold
(owner, the same day). Pack v1 published 2026-12-30, pack v2 (the owner's picture as Landing) the same day, "In development" (testers only).

**Name**: "TechWars" until 2026-12-30; two Steam games about robot wars already use that, so the owner chose "Rust Pilot".
No game of that name turned up in one web search; Google Play and the trademark registers (INPI, EUIPO) are still to be checked
before a release. Id, files and save keys stay `techwars`.

## Files (`scripts/games/techwars/`)
| File | What |
|---|---|
| `techwars_data.gd` | every list and number: weapons, upgrades, paints, robots, places, missions, difficulty. `VERSION` = the build label on the loading screen: raise it with each build |
| `techwars_engine.gd` | the rules, no nodes. `step(dt)` returns events; world, sound and HUD only follow those |
| `techwars_map.gd` | the battlefield as boxes and tanks from a seed: rays, walls, way finding (flow field) |
| `techwars_battle.gd` | online: the engine plus other pilots. Every phone moves its own suit and reports 5 times a second; whoever is hit counts their own armor and says who did it |
| `techwars_progress.gd` | stars, XP, what is bought, feats. XP = earned minus the price of what is owned, feats = counters that only grow, so two phones merge without loss |
| `techwars_world.gd` | the 3D picture: builds in small steps (`build_step`), then `show_events` + `sync` |
| `techwars_look.gd` | all shaders (own light, no engine shadows on Low) and `Maker` (mesh builder) |
| `techwars_build.gd` | dresses the map's boxes as houses, containers, tanks, ice; `Plan` paints the ground |
| `techwars_robot.gd` | robots from parts that come off; kind "hero" = the player's suit; `arm_mesh` = cockpit arms |
| `techwars_parts.gd` | the parts of your own mech (`FRAMES`: head, torso, back, legs), drones, crate |
| `techwars_songs.gd` | which song plays: name on the screen, taste per song (never / less / fine / more) in `user://music_taste.json` |
| `techwars_bloom.gd` | the Rustbloom: flower, patch, where patches stand (`places`), the old tree |
| `techwars_story.gd`, `techwars_story_card.gd` | the 16 chapters, and the screen that tells one |
| `techwars_fx.gd` | smoke, fire, tracers, rings, sparks in few draw calls |
| `techwars_hud.gd` | the visor; `Frame` is drawn once per size and only moved |
| `techwars_sound.gd` | guns, steps, jets, warnings worked out at load; the rest from the sound library |
| `techwars_carousel.gd`, `techwars_result.gd` | menus (`games/techwars/MENU_MAP.md`), end card |

## Campaign, Shop, online: how they hang together
- Owner 2026-12-30: "make the missions much longer, atleast 3x or 4x longer", more missions, measured by objectives or metres, not
  by time. So a mission is a chain: `"way"` in the data lists its objectives, `main` = the one it is named after; `Data.goals(i)`
  builds them (waves from `squad()`, always the same for a mission). Kinds: clear, hold (Beacon), cores (Reactors), run (lights
  against the clock), go (lights on foot, long ways, no clock), hunt, boss (always last). `PER_PLACE` 15, `BOSS_EVERY` 5.
- Engine: `goals`, `stage`, `spec` = the objective now; `_goal_done()` mends 35% of the armor, sends `goal`, opens the next. The game
  keeps the fight at that moment (`_check`, also in the save file): a lost mission goes on from there with whole armor, but without
  the armor star; `paid` = what the earlier try was paid for already, so nothing pays twice.
- Stars are kept under `Data.key(i)`: the first ten missions of a place have the number from when a place had ten, new ones are
  `<place>_<n>`. Never change it. `open_missions()` = up to the last one won plus one; `next_mission()` = the first one not won.
- XP a robot leaves: `SCRAP` of its points in the campaign, `SCRAP_SURVIVAL` in Survival (long missions would empty the Shop too soon).
- **Story** (owner: "perhaps battling for some resource thats been left over? some plant? you decide"): the Rustbloom, the last plant,
  eats rust and leaves clean soil; the machines burn it. Told by Mara over the radio. Twist: the Foreman was built by people to keep
  people away from the last greenhouse "until it is safe", and nobody was left to say so. Chapter 0 comes before the first fight, chapter
  n after the n-th boss, when the end card is left (`_untold`, `_tell`); all are read again with "Story" on the Campaign screen. What is
  open is worked out from the stars, nothing extra is saved. Keep it all-ages (nobody is shown hurt).
- "go" objectives are Rustblooms to gather (`engine.blooms`, counter `blooms`, feat Green Thumb, 60 of them, brings a paint). `world.green` =
  the share of a place's missions won: that many patches grow there.
- `FEATS` in the data file: `stat` is a counter of `progress.data`, `gives` = `w:` weapon, `u:` sixth step of a part, `m:` module,
  `p:` paint. An item with a `feat` cannot be bought. The whole Shop costs about 31,500 XP, the campaign with all stars pays
  about 33,000; badges pay their XP too.
- Online: the host's table state is `{r, z, eq, n}`; a new `r` starts a battle on every phone. Events `k` (where I am, what
  I hit) and `pad` (a repair station is used). `judge` = the first seat still there: it keeps the clock and says when it is over.
  Damage between pilots is `PVP` 0.40. The pause menu stops nobody; nothing is saved; a waiting campaign fight stays.
- Way finding starts from `_doorstep()`: right against a thin wall the flow would leak to its other side.

## Pack 4 (owner's list of 2026-12-30: song name, more enemies, HUD, found upgrades, drones, maps, objectives, night, own mech, falling houses)
- **Hangar** (was Shop): `progress.data.build` = {head, torso, back, legs}, any weapon on either arm, `drone`, `paint`, `trim`. Frames weigh
  something: `Data.weight / pace` (overloaded = slow). Four frames come only from bosses (`won`). Upgrades screen: steps, modules, chips, feats.
- **Chips**: one yellow crate per mission (`Data.chip_of(i)`); `progress.crates` remembers which were found, the same chip again = a higher
  mark. Three fit (`CHIP_SLOTS`).
- **Drones** (`DRONES`): eagle = the field from above, wasp = flown by the player (`e.wasp`, own camera), escort, welder, decoy.
- **Ammo**: every arm has rounds; empty = slow new ones; robots drop packs. JETS and RUN are two separate stores of energy.
- **What falls**: `map` boxes have `hp`; shot at the foot they fall away from you (`_knock`, events crack / fall / fell / squash), lie as rubble
  boxes and the way finding is made again (`map.again`). Bridges over the canal (robots go round), overpass, posts (lamp, mast, tree).
  A bot or anything else that keeps a map of its own must take `map.fell` over.
- **Night** (`Data.NIGHT`): robots see `DARK` metres, unless you shoot (`loud`) or stand under a burning lamp (`lit`); a lamp shot down
  is dark. Night vision `nv`, exposure times 13, blinded by explosions (`_blind`).
- **HUD** `TASKS`: DESTROY red, PROTECT blue, REACH yellow, GATHER pink, SURVIVE amber; the same sign on compass, minimap and in the world.
- **Haulers**: objective `escort`; `why == "hauler"` when it is lost.
- `Build.landmark`: one giant per place behind the rim (colossus, freighter, wheel, dish, ringed tower), with thinner haze than the rest.
- Song taste is this game's own; for every game it would have to go into the `Music` autoload (app release).

## Pack 5 (owner sent seven cockpit pictures for ideas, 2026-12-31)
- `techwars_cockpit.gd`: frame, dashboard, cross ring and armor plates as ready-made 2D meshes with a soft hem: one draw call each. Keep the
  mesh in a variable (a mesh let go after `_draw()` is not drawn). Places on the dashboard: `SUIT`, `HEAT`, `GUNS` (units from the middle of the lower edge).
- HUD: `_console` (metal) + `_screens` (suit, heat dial, weapon table), `_ladders` (speed / height scales with jets, run, heat), `_target` (the last robot
  aimed at, piece by piece, from its real `parts`), compass in degrees, map with a rim. The suit has one armor value: only its arms differ (ammo).
- `review_hurt()` = worn suit, broken target, empty arm; dashboard shrinks on touch screens narrower than 20:9 so the buttons stay clear.

## Pack 6 (owner's list of 2026-12-31: bigger maps, better graphics, clear upgrades, ways into the city, Gun drone, more enemies)
- **Field** 364 m across (`Map.HALF`), the city stands in the middle (`Map.TOWN`), open land round it. `techwars_town.gd` = the newer houses, wall, gates, street corners.
- **Ways in** (`Data.sneak(i)`, `WAYS_IN`, `techwars_entry.gd`): 23 missions begin outside the wall. Phase "choose": the camera hangs over the city, three
  marks, GO IN. Guards (`post`) stand still until they see or hear you (event `alarm`). Engine: `sneaky`, `entry` (-1 = not chosen), `enter(k)`.
  `map.limit` keeps every objective of such a mission inside the wall (`open_spot`); the canal also runs through the open land, out of it only with a jump.
- **Upgrades** only add: frames take nothing away any more, `Data.suit(kit)` = the numbers, `UPGRADES[].gives / kg`. The Shop shows "120 → 140".
- **Wingman** (`gunner`) picks the nearest robot it can see by itself, not what you aim at.
- **Enemies**: mite, hopper (Leaper), wreck (Junker, sleeps as a car), jet, coil (drains jets), hurler (throws cars), digger (under the street), hive (lets mites out).
  `FROM` = first mission of each kind, `LEADERS` = who can be a captain (crest, others shoot slower once it is down). `Data.title(r)` for names.
- **Online**: `FIELD` goes with the host's state; another field = an older pack, the guest is told to update.
- **`techwars_life.gd`**: stones and grass only round the camera (one draw call each, placed by the vertex shader), fires, smoke on the horizon, birds.
  `Look.SKY` has sheet lightning (Harbor, Foundry, Core) and an aurora (Ice).
- **Weak chips** (quality 0): `Look.plainly` drops shader lines that end in `//+`; `Maker.coarse` = fewer corners on what is round. Corners decide the speed there:
  lab step `count` lists them by builder, `where` = time without one part, `speed`. Picture on Auto: `_breathe()` lowers the dots to 0.76 when a fight gets slow.
  Measured on the owner's PC, looking over the whole city: about 30 ms a frame (pack 5: 25 ms, field less than half as big).

## Good to know
- Parts change a robot: head off = shoots badly, right arm off = no gun, legs off = limps. Reactor on the back of big ones stuns.
- Touch: the right arm fires by itself while the cross is on a robot (Options). `Drags` lets the thumb on a gun button aim too.
- Without a touch screen the Pad stays active but unseen (it reads the gamepad).
- Load a font or picture inside `_draw()` only into a variable that stays: one let go right after drawing shows blocks / grey.
- Things in the streets (`Build.street`) have no weight: the rules do not know them, a suit walks through. Keep them low or thin.
- `_fit_view()`: the 3D view has its own size (screen dots; on Low the canvas) and is laid over the canvas by `box.scale`; `world.spot()` gives
  canvas points. Until pack 3 the size was worked out from the window but used on the canvas, so full screens got a third of the dots.
- Quality: `World.best_quality()` 0 / 1 / 2, `World.fine()` = how many pixels are drawn. On the owner's PC (Intel UHD 600, Low)
  35 pictures a second in a fight while other programs filled the processor.

## Tools
- `tools/techwars_quick.py net:4:1` four bots online with delay and loss; `techwars_play.py <out> --test res://tools/test_techwars_online.gd`
  = three whole scenes at one table through a fake server.
- `tools/techwars_quick.py map parts save money bot:0:4` logic tests; `bot:from:to[:level]` = a bot plays those missions.
- `tools/techwars_lab.py <out> q2,zone0,fight,...` pictures of the 3D world alone; `poster`, `cards` made the menu pictures.
  `story` (or `story0` .. `story3`, four at a time) = the chapter pictures: 16 PNGs, saved as `games/techwars/story/NN.webp`; `g0/g3/g9` = how green.
- `tools/techwars_play.py <out> steps...` the real scene (steps of `tools/shot.gd` + `review_...`); `call:review_demo` plays itself.
All three run in small projects of their own under `D:/code/worktrees/`, silent, with an empty player folder, without the shared lock.

## Not built
Song taste for the whole hub, buses and other vehicles to drive, digging or holes in the ground, houses you walk into, drones in online battles against people's screens.
Teams or missions together online, battles against strangers (a code or a friend's invite is needed), moving story scenes, recorded voices, people on foot.
