# The Runner 2 (id `runner2`, dev category)

## Free camera, no labels, all the walls (owner 2026-12-26; replaces what is said below about signs, chips and the fixed camera)
- Back in the In development category (owner 2026-12-26). LIVE as pack v6 2026-12-26.
- **Camera** (`runner2_walk.gd` "the camera"): turns round the captain by drag (any finger or the mouse outside the Pad, through the walk's `_gui_input`), right stick or arrow keys (`pad_aim_*`). Walking and rolling are relative to it (`_heading`). `_cam_reach()` brings it in before a wall (`_wall_top`), the floor or a big prop (`_solid` boxes); under 0.75 m the captain is hidden. Levels with `"indoors": true` (the ship, your quarters) use `CAM_NEAR` 3.4 m and stay under the top of the walls; ports and fights `CAM_FAR` 11 m, where a wall behind the captain makes it rise and look over (`_lift_wanted`) instead of squeezing in. Touches also arrive as emulated mouse events: `_look_input` skips those, or the Pad's stick would turn the camera.
- **Walls** on all four sides of every room (they used to be missing on the south side, and hidden when near the camera). No ceilings.
- **No words over things, rooms or crew**: `Levels.USES`, `sign` and `label` are gone. The thing in reach has a gold ring at its foot (`_ring`); A, Enter or a tap on it uses it. The job's thing has a drawn gold star (`goal_mark()`), at the screen's edge when out of view. Bark lines and the objective line stay.
- Test: `tools/shot_runner2.gd -- <dir> camera` (port: drags, tap, walking) and `-- <dir> camera aboard` (ships, quarters, a fight); both sweep every cell and angle and print how many views end in a wall (must be 0).

The Runner copied (2026-12-15) and taken into 3D on foot: you walk your ship and the ports, and fight
on foot. Rules, data, quests, 3D flight and dogfights are The Runner's files copied with the prefix
`runner2_` (see `the-runner.md` for those). Save: `user://runner2_save.json`. Story proposal and the
stand-alone plan: `docs/runner2/STORY_AND_PLAN.md` (story approved 2026-12-15). Menus: `games/runner2/MENU_MAP.md`.

## New files
- `runner2_levels.gd`: places as text maps (one letter = one 4 m cell, row 0 = north) + a legend per
  place: `SHIP`, `PORT`, `WRECK`, `DECK`; `USES` = sign icon + name per usable id. Add a place = add a
  const here and a branch in `runner2_game.gd` `show_walk()`.
- Ports (2026-12-15): every world has its own port = a floor plan (`PORT_PLANS`: hall, ring, street, yard,
  citadel, spire, camp) + a look (`LOOKS`, mostly one per faction: floor, walls, lamp and sun colour,
  scenery for the plan's c / b / p letters, the crowd) + its planet in the sky; `WORLD_PORT` says which,
  `Levels.port(world, view)` builds the level. In a plan keep `@` at least 3 rows north of `R` or in
  another column (the ship door hides the captain otherwise). Robot (Synthesis ports) and Alien_Helmet
  (Brimstone Reach) in a crowd are stand-ins until those races have models.
  `tools/shot_runner2.gd -- <dir> ports` photographs all 22.
- Ship decks (2026-12-15; owner: keep them small, five rooms): `MOTH_DECK` and `DECKS[tier - 1]` =
  cockpit / sleeping bay + galley / cargo area / engine room on one corridor. `Levels.ship(info)` fills
  the plan from the save: crates by how full the hold is, drive / shield / weapons / scanner / hidden-hold
  props by the fitted part's level, special parts on their stations, crew at their posts with a name sign
  (Terran models stand in for the other races, Robot for Synthari). Bunks are built in code
  (`_bunk()`, the kits have no bed). Walls nearer the camera than the captain are hidden each frame.
  `tools/shot_runner2.gd -- <dir> ships` photographs every hull.
- `runner2_walk.gd` (WalkView): builds a place in a SubViewport, grid collision (no physics), fixed
  camera looking north (south walls are left out), signs ("chips") over usable things, port walkers,
  fights (`ENEMIES`: robot, drone, alien; hold A = shoot nearest in sight, B = roll). Signals
  `used(id)`, `fight_over(won, info)`.
- `runner2_shop.gd`: `market(dock)` and `shipyard(dock)` build the two shop screens into the dock
  overlay; they call the dock's own buy / sell / module functions (rules unchanged).
- `runner2_carousel.gd`: carousel Landing with a live 3D hero scene, card / pause looks.
- In `runner2_game.gd`: `show_walk(where)`, `_on_used(id)`, `open_service()` / `close_service()` (a
  dock page over the walk), `start_fight()`, `deck_job_open()`, `_on_fight_over()`.
- Only Terrans can be picked: `runner2_create.gd` `OPEN_RACES`.

## Story ("The Keeper's Debt", approved 2026-12-15)
The whole story is in, Prologue to endings (2026-12-15); the quests it did not touch still run The Runner's quests and cards unchanged.
- Quest step type `flag` {flag} (engine): done when the game sets `engine.flags[flag]`, for things done on
  foot. `runner2_game.gd` `_story_flag()` sets one and runs the usual auto-complete.
- K01 What Marrow Left: use the cargo hold aboard the Moth (sign reads "Marrow's crate") -> `r2_crate`.
  A new run takes K01 and N01 together (never chain a quest with `give` behind another: a full hold
  would drop it).
- K02 The Clean Licence (Okonkwo, Paragon) and K03 Mother's Errand (Kessel, Outlaw): optional, on the
  Job board after N02.
- N03 Dead Man's Ship: no longer "reach". At Scrapyard Gamma a red key card two steps from the captain
  (`Levels.port(..., story)`, `_story_spot()`) starts the fight `Levels.GAMMA`; winning sets
  `r2_gamma_clear`, N03 completes, the ship becomes the Runner. Marrow is NOT dead in this story (a
  recording; he returns in Act IV): later cards that say otherwise must be rewritten with their act.
- Act II (2026-12-15): M05 now opens K04, K05 and M06 together. K04 Office Nine = the fight `Levels.OFFICE`
  at Sunken Orbital (level key `flood` = standing water, one see-through sheet); K05 A Voice from the Veil =
  a crew member who is not Terran (crew step key `not_race`); M07's four envoys are now the Synthesis, High
  Aerie, Deepcourt and Sunscale. M06, M08 and M09 are still The Runner's.
- Act III (2026-12-15): M09 opens M10, K06 Mother at Home (reach Meridian Station: what Marrow's debt
  was) and K08 Hunters' Mark (win 2 space fights; the Sskarn contract). M10 opens M11 and K07 The Raider's
  Brig = the fight `Levels.BRIG` at the Cinder Fort. Enemy kind `raider` = a person with a gun dressed as a
  race (`ENEMIES` key `race`). NOT built: the Outlaw-path variant (a Concord patrol instead of the raider);
  the prisoner is a nameless dock hand, no crew member really leaves or joins.
- Act IV (2026-12-15): M12 = Marrow's last recording at Scrapyard Gamma (alive, part of the Ledger). M15 is
  now only the space battle and opens K09 The Keeper's Chair: the fight `Levels.CORE` at the Ledger Core
  (14 machines), then the `core_talk` cards (`STORY_FIGHTS` key `cards`), then the endings, handed in at any
  port's dock list. Endings: `unify` (open it to everyone), `off` (switch it off, Paragon 50), `rule` (take
  the chair), `quiet` (give the Core back, +`S.QUIET_PAY`, always open so the story can always end) and The
  Runner's `ghost`. M13 (the musters) and M14 are still The Runner's.
- A story fight on foot = one line in `STORY_FIGHTS` (runner2_game.gd: port, quest, flag, name, win line)
  + a level in runner2_levels.gd + a `flag` quest. The port shows its red key card while the quest is active.
- `tools/shot_runner2.gd -- <dir> story` plays the chain through Act II and prints the quest states. If the
  window loses focus the game pauses and the fights never end: run it again.

## Extras (owner 2026-12-16: collectibles, hard achievements, animals, a fish tank)
- Ledger shards: one in every port (22). `Levels.port(..., shard)` puts a glowing sphere (use `shard`) on
  one open cell, the same one every visit; `_take_shard()` sets flag `r2_shard_<world>`, pays `SHARD_PAY`
  and shows one of 8 Ledger entries (`SHARD_LINES`, they repeat after the 8th). Stat "Ledger shards found".
- Debt, the cat (Marrow's): letter `p` on every deck by the bunks, use `cat` (4 lines, nothing to gain).
  Fish tank with a three-eyed alien fish: **in ports, not on the ship** (owner 2026-12-16: "i meant in the
  port... the space ship is supposed to be small in the beginning. perhaps a big ship at the end of the
  game could have a fishtank"). `Levels.TANK_WORLDS` (8 ports) get one against the far wall; aboard only
  the Cruiser's galley (`DECKS[3]`, letter `f`) has one. Prop `@tank` (built in `_tank()`, the fish swims on
  a looping tween), use `tank`. Models `Cat`, `Fish` = Quaternius Ultimate Monsters; bake only
  those with `runner2_bake.gd -- D:/dev/3d Cat Fish` (their materials are pack "pet": the pack's `Atlas`
  material must not overwrite the Space Kit's).
- Achievements: 37 own = 960 points, 1000 with the two record badges: the cap is full, a new one needs an old one's points. `NO_TIER_BADGES` must list EVERY counter the game records (not only `STATS`): the app gives tier badges to any counter it has seen, and `hub.py check` adds up `STATS` alone. Hard ones: all 22 shards, clear the Ledger Core with 70+ health,
  25 fights on foot, the Switch It Off and Ghost endings.
- NOT built: animals in the ports, a wandering cat (it sits), shard list in the ship computer.

## Fights on foot, plan step 4 (2026-12-16)
- Guns: `runner2_arms.gd` (constants only): Sidearm (free), Scatter gun (hits 3), Pulse rifle (fast), Long
  lance (goes through a line). Owned guns in `engine.flags.r2_guns`, the one in hand `r2_gun`, grenades
  `r2_nades` (3 at most). Damage scales with the hull tier as before (`walk.gun / 12`).
- The Armourer: port letter `g` (use `arms`, page `_arms()` in `runner2_dock.gd`), in every plan but
  `camp`; `game.arms_here()`.
- The gun is in the hand: `WalkView.hold_gun(holder, model, length)` fixes the kit's gun to bone `Fist.R`
  (the kit's guns point along -X; the fist bone's +Y runs along the hand). Raiders and the crew hold one too.
- In a fight: X / Q = next gun, Y / G = grenade (arcs to the nearest enemy in sight, `GRENADE_DMG` to all
  within `GRENADE_REACH`). Cover: a blocking prop's cell between an enemy and the captain, with the captain
  within `COVER_NEAR` of it, drops that enemy's hit chance from 0.62 to `COVER_HIT` and stops a boss's
  heavy shot; the HUD says "In cover".
- Crew: the first two of the crew fight beside the captain (`allies_info`); enemies aim at the captain
  only, so the crew are never hurt.
- Bosses: letter `B` in the four story levels, kinds in `ENEMIES` with `"boss"` (name) and `"heavy"`:
  warden (Gamma 7), engine (office nine), chief (brig), prime (Ledger Core). A boss has its own bar and a
  heavy shot: a thin red line for 0.9 s, then the shot (roll, or be in cover). Flag `r2_boss_<level>`,
  stat "Bosses beaten".
- `tools/shot_runner2.gd -- <dir> combat` plays this through with a captain who cannot die.
- NOT built: enemy grenades, crew who can be hurt, a boss with more than one attack, gun upgrades, ammo.
  Difficulty is untested by hand.

## Crew you can talk to, plan step 5 (2026-12-16)
Crew stand at their posts aboard (letters 1-4, use `talk1`..`talk4`). `game._talk(i)` shows their next
line from `runner2_crew_talk.gd` (three each for the 16 crew, in turn; the roles and races are the
owner's, the lines only voice them). The first talk of a day with each gives `TALK_LOYALTY` (2); under
30 loyalty they say one line only (`LOW`). The card's second button opens the Crew page. Each crew
member's own ♥ quest is The Runner's (engine, unchanged). Stat "Crew talked to in a day".
`tools/shot_runner2.gd -- <dir> talk` checks it. NOT built: talk that changes with the story, crew
talking to each other, crew walking about the ship.

## Space, plan step 6 (2026-12-16)
All in the 3D flight (`runner2_flight.gd`); the flat map (Options) has none of it.
- **Stations**: `_station(plan, size, col)` builds one from boxes, tubes and rings, shaped after the port's floor plan (`Levels.WORLD_PORT`): hall = one ring, ring = two rings, street = a spine of modules, yard = scaffolding round a hull, citadel = a keep with fins, spire = a needle, camp = a pod with panels. Size `STATION` 13 m (was 4.2), beside the top of its world; child "Turn" spins, light "Bay" is the green docking frame. `Space.station()` is no longer used by the flight.
- **Docking approach**: `_arrive()` is overridden: the ship glides to the world over `DOCK_SECS` (3 s) with a side camera and a bar, then the parent's `_arrive` fires `arrived`. A again (`dock_here`) finishes at once. No `engine.fly()` during it (no events on final approach). The flat chart and off-screen arrivals skip it.
- **Fields and wrecks** (`runner2_sites.gd`): two asteroid fields and two wrecks per sector, placed from the sector's name (same every run, clear of worlds, star, gate). In reach: `site_changed` → the game's side card; A / the card button → `start_work()` (3.5 s / 5 s beam, the stick breaks it off) → `site_done` → `runner2_game.gd _on_site_done`: a field gives 1-3 ore (15% one alloy too), `Sites.FIELD_PULLS` 3 loads a day (flag `r2_field_<id>` = [day, loads]); a wreck runs the engine's own `_salvage(false)` and is empty for `Sites.WRECK_DAYS` 6 days (flag `r2_wreck_<id>` = day). Counters "Ore mined", "Wrecks stripped in space" (in `NO_TIER_BADGES`; no achievements, the game is at the 1000-point cap).
- **Traffic**: two convoys of three and two single ships fly world to world above the lanes (scenery only; grey blips on the scope).
- Test: `shot_runner2.gd ... space` (stations, ore, wreck, docking; prints FIELD / ORE / WRECK / DOCKED).
- **Convoys and blockades** (rules in `runner2_engine.gd` under "convoys and blockades"; shown by `runner2_flight.gd`; encounter kinds `convoy`, `blockade`; enemies `convoy_guard`, `blockade_wing` in the data file):
  - Convoy: the two traffic groups of three belong to the faction of the world they set out from. Fly to the freighter by hand (`CONVOY_REACH` 24 px; never on autopilot) → card: **Fly escort** (65% raiders attack: win = 500-900 clean x tier, rep +30, that bloc's bar +1; else a quiet run, 200-400 clean, rep +10; fleeing the fight = rep -20), **Raid it** (fight two escorts: win = loot, 2-4 crates, rep -80, Outlaw bar +2, Heat +15 if a Paragon faction), Fly on. One meeting a day per convoy (flag `r2_convoy_<cid>` = day).
  - Blockade: `engine.blockade()` works out from seed + sector + day (4-day periods, 60%, never before day 6) one world of a bloc faction and a blockading faction of the other bloc; nothing saved but `r2_blk_pass` / `r2_blk_broken` (the period key). Five warships circle the world; crossing `BLOCKADE_LINE` (44 px outside the rim, docking is 26) inward opens the card, on autopilot too: toll (150 + 100 x tier + 8% of cargo, max +1500), Show your colours (their rep 25%+), Slip through (`flee_chance()`; fail = fight), Fight (win = blockade over, holder rep +40, blockader -60, holder's bloc bar +2), Turn back (flag `r2_blk_turn`: the view puts the ship outside the line). Prices at the blockaded world x1.3 (`base_price`, so buying and selling both). News line when one starts or is broken.
  - Counters (all in `NO_TIER_BADGES`): Blockades slipped / broken, Convoys escorted / raided. Test: `shot_runner2.gd ... events`.
- Not built: convoys you can follow to their port or that fight back on the map (the fight is the normal dogfight screen), blockades in the flat map option, faction wars that change who holds a world, flying under or over things by hand (the ship still rides one plane), collisions, ore prices or a refinery, mining gear to buy.

## Berths, home, ranks: plan step 7 (2026-12-16)
Rules in `runner2_estate.gd` (static, state in the engine's flags: `r2_berths`, `r2_home`, `r2_store`, `r2_furn`, `r2_rest_day`, `r2_uniform`, `r2_paint`; nothing new in the save).
- **Berth**: port list / Port desk → "Buy a berth here" (dock page `berth`). Price 3000 + 500 x law, +2000 outside Cradle Reach. Gives a warehouse (20 crates, any goods, `Estate.put` / `take`) and fuel and repairs x0.8 there (two lines in the engine: `fuel_price`, `repair_unit`). Not sold at a port closed to you.
- **Home**: the first berth; moving it costs 1000 (furniture moves too). The home port gets a door `H` (use `home`) → level `Levels.home(letters)`, one room (`HOME_MAP`): door back `R`, house terminal `T` (opens the berth page) and a spot per piece of furniture.
- **Furniture** (`Estate.FURNITURE`, 8 pieces, 800 to 4000): bed (use `bed`: once a day, a day passes, every crew member +1 loyalty), gun locker (the night's sleep refills grenades), chart desk (`engine.best_trade()` for free), strongbox (+20 warehouse crates at home), trophy shelves (counts shards and bosses), fish tank, rover, lamp (looks). After a purchase the room is rebuilt when the page closes (`game.estate_changed()`).
- **Ranks**: from rep with a faction: Associate 25%, Agent 50%, Officer 75%, Champion 100% (shown in the Faction office). There: "Wear their uniform" (25%+; `WalkView.dress()` colours the captain's clothes with the faction's race colour) and "Fly their colours" (50%+; a tint in the ship shader, `look[3]`, so it shows on every hull, the grey Moth too). Looks only; the VEND-O-MATIC gold paint still wins when on.
- Counters "Berths owned", "Furniture owned" (in `NO_TIER_BADGES`; no achievements: the 1000-point cap is full).
- Test: `shot_runner2.gd ... estate`.
- Not built: rank perks or rank missions, uniforms as different clothes (it is a colour), a way to change looks away from that faction's office, selling a berth, crew or the cat visiting your quarters, placing furniture yourself, rent or upkeep, warehouse goods at risk (raids, seizures).

## Races on foot (owner 2026-12-15: "what can we do about the other races?")
The kits have a body for two races only: `Robot` = Synthari, `Alien_Helmet` = Sskarn. The other seven are
shown on the Terran-shaped people: `WalkView.person(model, tall, race)` recolours skin and hair
(`RACE_LOOKS`) and `_race_head()` fixes a mark built from simple shapes to the head bone: Kestrai beak +
feather crest, Mycelari mushroom cap, Verdanti leaf crown, Thalassi ear fins + head fin, Ssaryn horns +
snout (Sunscale gold, Ashscale grey / red), Noctari glowing eyes. A port's look names its `race`: two of
three in its crowd are that race, the third Terran; crew aboard show their own race.
`tools/shot_runner2.gd -- <dir> races` = a line-up. Library models that could replace a stand-in later
(none are humanoid, so none can use the people's walk): Quaternius Ultimate Monsters `Birb`, `Mushnub`,
`Cactoro`, `Fish`, `Squidle`, `Dragon`, `Tribal`.

## Models
`games/runner2/models/` (100 files, 6.5 MB, all Quaternius CC0) is **baked**, not imported:
`godot --headless --path . --script res://tools/runner2_bake.gd` reads `D:/dev/3d` and writes `.scn`
+ shared `tex/` (512 px) and `mat/`. Add a model = add its name to the lists in the bake tool and run
it. Kit facts: MegaKit floors are 4x4 m; walls are 4 m long along Z and sit on the west edge of their
cell (`wall()` turns them); people are fitted to 1.75 m by height; all people share
`folk_anims.res` (idle, walk, run, shoot, hit, death, punch, pickup, sit, cheer, roll, carry).

## Testing
`tools/shot_runner2.gd` (windowed, `--audio-driver Dummy -- <out dir>`): 18 screenshots of Landing,
port, market, shipyard, ship, fight, pause; it backs up and restores the save.

## Not built
Faces for named characters, real alien
people models, own tile / browser pictures, Skull look, cloud save. `modularspacekit` is unpacked in
the library but unused.

## Plan step 8: stand-alone packaging, first pass (2026-12-16)
- **Opening film** `runner2_film.gd`: 60 s (6 shots x 9 s + a 6 s title), played by the engine with the game's models, no video file. Shots: the Spiral (black hole), the Gates waking (ships pour through), the two blocs, Cradle Station, the Moth's hold (the crate hums), Kessel's collector in the hangar, the Moth leaving under the title "The Keeper's Debt". The words under shots 1-6 are prologue cards 1-6 (`D.STORY.prologue`, so they are already in Spanish and the fourth carries the captain's name); after the film only the last card shows (`_cut_prologue`). Each shot is built when it starts, under the fade's black (`_build_<shot>` / `_run_<shot>(t, f)`). Skip: the button, Esc, the Pad's B. Flow: `_on_created` saves the new captain first, then `_show_film` (screen "film"); Home during the film keeps the run, and Resume then shows all seven cards. ⚙ Options > Story > "Watch the opening" plays it again over the paused game (`replay`, PROCESS_MODE_ALWAYS). No sound of its own: the calm music plays.
- **Cloud save**: `CloudSave` on `runner2_save.json`, "new save wins" like The Runner (owner 2026-12-15): the score is the save's `saved_at` time stamp. `tools/shot_runner2.gd` frees `game.cloud` first thing, so a screenshot run never uploads a test run over the owner's real one. `hub.py test` only opens the Landing (nothing is saved).
- **Own hub pictures**: `media/hub/game_art/runner2/tile.webp` + `hero.webp`, cut from the film's title shot (`shot_runner2.gd film` writes `film_title_clean.png`: camera closer, bigger title). APK-side, so the manifest still names The Runner's pictures until an app release carries these (docs/NEXT_APP_RELEASE.md).
- **Controller on PC**: nothing new in the game: the shared Pad takes the gamepad in flight, on foot and in fights, the app's gamepad pointer works the dock, shop and menu screens (app 0.51.0+). Not tried with a real controller.
- **Not done**: a title music theme (music comes only from the shared Music library: it needs a track from the owner through Music Drop and a `game:runner2` line in music.json); the `standalone-game-release` checklist and the separate Play app (HUB_BOARD: stand-alone work is on hold until the game audit is finished); a designed app icon (the pictures above are engine frames).
- Screenshots: `shot_runner2.gd -- <dir> film` (one picture per shot, the card after it, Options).

## Dec-2026 audit (2026-12-23): box-free screens, the "what now" line, fight feedback
- **UI kit rule (`runner2_ui.gd`)**: `UI.button()` is now a BARE coloured word (accent = go somewhere, go = do / buy, warn = mind this, bad = lose something); the one main action of a screen is `UI.solid()` (framed); a row of choices is `UI.tab(text, cb, on)` (picked = white with a line under it); a list item is `UI.row()` (a hairline under it, no frame). `UI.panel()` is still a framed card: one a screen. A new screen built from these stays inside §19f without thinking about it; never give list rows or tags their own stylebox with a fill or side borders (the counter in `tools/shot.gd` counts them).
- **Status bar**: no frame, a dark fade behind bare numbers; the pause icon is drawn (`_draw_pause`), the place name takes the room left and ends in "…"; ☀ ☾ show only once either bar has moved.
- **Objective line** (`runner2_game.gd` "what to do now"): `_tracked_quest()` = the first active quest of `S.MAIN_ORDER`, else the oldest active one; `objective_text()` turns its step into plain words ("★ What Marrow Left: go aboard your ship and open the cargo hold"), `_goal_world()` is the world it points at (the world card says "★ Your job is here"). Label `_goal` sits just above `_layer`, so pages, cards and the computer cover it; hidden in fights. Also the first line of the computer's Missions tab, which now lists Ledger shards (found / still hidden in this sector). A new step type in `runner2_spiral.gd` needs a line in `objective_text()`.
- **World card** (flight): compact (name, two lines of description, faction + law, notes, fuel + days, raiders + scan, one framed button), 330 wide, so it ends above the Pad's buttons.
- **Fights on foot, feedback only** (no number of the fight changed): the captain's bars moved top-left (they covered the enemies), numbers float up from every hit (`_pop`), the camera jolts on a hit / blast / kill (`_jolt`; off with Reduce motion), enemy shots, the captain being hit and a boss going down have their own sounds, footsteps while walking, a low crowd murmur in ports.
- **Floor lines fixed**: the floor tiles are one strip of a shared trim sheet; with mipmaps the strips next to it bled in as thin red / teal lines along every row. `fit(..., flat)` gives floor tiles a copy of the material with `TEXTURE_FILTER_LINEAR` (`_floor_mats`).
- **Port signs** (gone since 2026-12-26): bare pale words with a heavy dark edge (readable over light walls), gold when in reach.
- **Review hooks** (`review_play`, `review_desk`, `review_market`, ... in `runner2_game.gd`): open one screen each of a fresh test run for `python tools/hub.py boxes runner2` (steps in `tools/box_steps.json`). Run that command through the hidden-desktop runner.
- **Round 2 (2026-12-23, same day)**:
  - **The job's sign** (a star without words since 2026-12-26; `goal_use()` in `runner2_game.gd`): the use id the tracked step needs here ("ship", "hold", "desk", "market", "story", "kessel", "airlock", "helm", "jobs"; "" = already where the job is). The walk asks twice a second (`_goal_id`), puts "★ " before that sign's words, keeps it gold from afar and leaves it at the screen's edge when it is out of the picture, so it shows the way.
  - **Market note**: under each good, "▲ price · world" = where it stood highest among the ports the captain has docked at (`engine.seen_prices`), only when higher than here.
  - **Upright window** (`game.narrow()`: under 700 wide; a PC window dragged tall, phones play sideways): the status bar takes two rows (`_hud_row2`, `hud_height()` grows by 36), the shops' header wraps (HFlowContainer), the market is one column, the shipyard stacks picture over list. `_on_resized` rebuilds the bar and the open page when the window crosses that width.
  - **Engine hum** (`runner2_flight.gd` `_hum`): `scifi/space_engine_low` looped, `HUM_IDLE` to `HUM_FULL` dB and pitch 0.8 to 1.2 with speed; paused when the flight view is hidden or held.
  - **Port talk** (`runner2_walk.gd` `BARKS`, `_bark_tick`): every 11 to 19 s a local within 4.5 m says a line over their head (drawn by `_Hud`, 3.6 s). Three in ten are useful: the patrols line above "Watched" heat, else the best trade in reach (`engine.best_trade(true)`), else the job board.
  - **Ship fight** (`runner2_battle_view.gd`, both the flat and the 3D screen): the bars at the top have no frame; only the ability column keeps its panel. Review step `review_battle`.
  - **Removed**: the unreachable `_market()` / `_shipyard()` list pages of `runner2_dock.gd` (owner 2026-12-23: "do the things not done yet"); their buy / sell / refit handlers stay, the shop screens call them.

2026-12-30: the Landing, How to Play and the opening film say "The Runner" (they still said "The Runner 2").
