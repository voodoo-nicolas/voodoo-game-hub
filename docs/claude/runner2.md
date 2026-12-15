# The Runner 2 (id `runner2`, dev category)

The Runner copied (2026-12-15) and taken into 3D on foot: you walk your ship and the ports, and fight
on foot. Rules, data, quests, 3D flight and dogfights are The Runner's files copied with the prefix
`runner2_` (see `the-runner.md` for those). Save: `user://runner2_save.json`. Story proposal and the
stand-alone plan: `docs/runner2/STORY_AND_PLAN.md` (not approved yet). Menus: `games/runner2/MENU_MAP.md`.

## New files
- `runner2_levels.gd`: places as text maps (one letter = one 4 m cell, row 0 = north) + a legend per
  place: `SHIP`, `PORT`, `WRECK`, `DECK`; `USES` = sign icon + name per usable id. Add a place = add a
  const here and a branch in `runner2_game.gd` `show_walk()`.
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
A gun in the hand, different port layouts per world, bigger ship interiors, the new story, alien
people models, own tile / browser pictures, Skull look, cloud save. `modularspacekit` is unpacked in
the library but unused.
