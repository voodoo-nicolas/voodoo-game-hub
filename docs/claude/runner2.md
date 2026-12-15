# The Runner 2 (id `runner2`, dev category)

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
Prologue + Act I are in (2026-12-15); Acts II-IV still run The Runner's quests and cards unchanged.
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
- `tools/shot_runner2.gd -- <dir> story` plays that chain and prints the quest states.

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
A gun in the hand, story Acts II-IV, faces for named characters, alien
people models, own tile / browser pictures, Skull look, cloud save. `modularspacekit` is unpacked in
the library but unused.
