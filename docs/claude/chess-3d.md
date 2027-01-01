# Chess 3D (id `chess_3d`, in development)

Owner 2026-12-31: "Start making a 3d chess, that's animated, where the pieces actually attack each other. For now, just a simple player vs computer
game. Send to IN DEV category." The 2D game keeps id `chess` and is untouched. One look (no Skull mode), portrait on phones, any window on PC.

## Files (`scripts/games/chess_3d/`)
- `_engine`: Chess's `chess_engine.gd` word for word (rules, computer player). Fix a rule in both; the `rules` test compares them. `_signs` = Chess's
  drawn pieces (doors, fallen pieces, Piece signs option).
- `_world`: board, camera, fights, touch. It knows squares, not rules: `show_board(board)`, `play_move(record)`, `set_marks({square: Mark})`,
  signals `tapped(square)` / `settled`. **A move is a plan**: a list of [second, Callable] plus walks, one clock. `rush()` = a tap during a fight (4x),
  `finish()` = all of it now, `clear_plan()` = drop it. No tweens or awaits: add a step with `_at(t, func)`, `_walk`, `_blow`, `_sound`.
- `_figure`: one piece; `play(clip)`, the knight's horse and rider translate clips into their own. Standing figures step every `lazy`-th frame.
- `_game`: the game, the computer in a thread (it thinks while the figures still fight; `_token` throws away late answers), the Landing's battle
  (`SHOW`, the same world and SubViewport as the game), undo = the move list played again.

## Fights
`FIGHT` (attacker -> blows; the last one kills), `ANSWER` (strong defenders hit back once), `_spell` (wizard: from a distance), `_kill` (rook: falls to
pieces; the others fall and dissolve). The second a blow lands is measured by the bake tool (fastest hand) and kept in `people.res` meta "hit".
Options: Fights Full / Short, Fight camera, Piece signs.

## Figures (`games/chess_3d/models/`, 1.4 MB, no pictures, need no import)
`tools/chess_3d_bake.gd` (runs from an empty project): KayKit Knight = pawn and rider, Mage = bishop, Rogue + gown + crown = queen, Ranger + crown +
white hair = king, the rook built block by block on the same skeleton, Quaternius horse. Each is one mesh, one material: the palette is in the corner
colours, their alpha says what an army recolours (KEEP / CLOTH / METAL; `LOOK` in `_figure`).

## Tests and pictures
- `tools/test_chess_3d.gd -- world <seed>` (random games: figures = pieces after every move, about 35 s), `-- rules`, `-- game` (real scene, throwaway APPDATA).
- `python tools/look_chess_3d.py <name> "<shots>"`: board and any fight from a FEN + move at given seconds, hidden desktop. `--project <folder>` with a
  copy of the game's files runs without import and without the shared lock.

## Not built
Skull mode, playing a friend or online, clocks, puzzles, cloud save, own hub pictures (tile and hero are Chess's), more fight variants. Not hand-played,
not tried on a phone, sounds unheard.

## First start (measured 2026-12-31, blanca, exported PC build, Forward+)
True first start: the Landing stands still 14.9 s + 5.5 s once (shaders), then the first fight's longest stop is 1.0 s. Second start: 1.8 s. About 20 pictures a second at 1280x720 on the UHD 600. The shared kit `warm_start.gd` (not on master yet on that day) is the way to hide it.

## v2 (owner 2026-12-31: slimmer bishop hats, bigger board, taller king / queen / knights, pick your colour)
- Hat: `_slim_hat` in `tools/chess_3d_bake.gd` draws the brim in (re-bake, then only bishop.scn changes).
- Sizes: `SIZE`, `HORSE_SIZE`, `SEAT` in `chess_3d_figure.gd`; `half()` = room in a fight.
- Bigger board: thinner frame, a longer lens (30 degrees) and, on a wide window, words and buttons beside the board (`_fit` / `SIDE` in `chess_3d_game.gd`) so it gets the whole height.
- Colours: `COLORS` in `chess_3d_figure.gd` (name, cloth, the enemy's colour); `paint(color, army)` dyes both armies, `sign_look` the flat signs. White keeps light armour, Black dark. Pref `color`.
