# Dec-2026 game audit: lessons log

Every bug or error found during the audit (skill `game-audit-dec-2026`): date, game, symptom, root cause, fix,
and a one-line rule so it doesn't repeat. Read before each game and check the game against every rule.
A rule that hits 3+ games: propose a `hub.py check` lint + STANDARDS line (owner OK), mark it `→ lint proposed`.

| Date | Game | Symptom | Root cause | Fix | Rule |
|---|---|---|---|---|---|
| 2026-12-14 | sudoku (tool: hub.py todo) | `hub.py todo sudoku` said "designed Landing" missing although Sudoku has carousel menus | the todo test looked only for MenuStyles / LandingStyles / `"art":`; carousel games set `"landing_style":` and the base `menu_carousel.gd` is a kit copy the test skips | added `'"landing_style":'` to the test's markers | Always update `todo_items()` when a new menu kit (carousel, orbs...) becomes a valid Landing |
| 2026-12-14 | sudoku | owner: "too big to play on the PC"; the board ran off the bottom of the window | board cell size came from the viewport WIDTH only; a landscape PC window is ~1540 x 720, so a 1520-wide board | wide windows: board sized by height, stats/actions/number pad in a side column (pack v23) | Never size a game board from the width alone: cap it by the height left after the HUD, and check a 1600x900 window |
| 2026-12-15 | dots_boxes | on a PC window the dot grid ran off the screen (only 3 of 8 rows showed) | board cell size from the viewport WIDTH only (same as Sudoku) | cap the cell by the height left after the title/score/turn (260) | 2nd game with this rule (Sudoku, Dots and Boxes): Never size a game board from the width alone |
| 2026-12-15 | reversi | on PC the board was tiny (~270 of 720 px) | the edge margin was 5% of the WIDTH, ~77 px each side on a 1540-wide window | margin from the short side | Always take margins and sizes from the window's SHORT side, not the width |
| 2026-12-15 | lights_out | on a PC window (~1540 x 720) the 5x5 grid ran off the bottom of the screen | cell size from the viewport WIDTH only (third game: Sudoku, Dots and Boxes, Light Flip) | cap the cell by the height left after the title, moves and helps (300) | Never size a game board from the width alone → lint proposed: flag `get_viewport_rect().size.x` used in a cell/board size with no `.size.y` nearby (owner OK needed) |
| 2026-12-15 | backgammon, peg_solitaire | Landing looked the same as another board game (Backgammon = Checkers S3 Rail; Peg Solitaire = Mines S10 Bento) | styles were picked per game, without a look at the category | Backgammon → S15 Tavern, Peg Solitaire → S17 Staircase | Always read docs/audit/layouts.csv before keeping a game's style; same style as an audited game in its category = restyle |
