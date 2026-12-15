# Dec-2026 game audit: lessons log

Every bug or error found during the audit (skill `game-audit-dec-2026`): date, game, symptom, root cause, fix,
and a one-line rule so it doesn't repeat. Read before each game and check the game against every rule.
A rule that hits 3+ games: propose a `hub.py check` lint + STANDARDS line (owner OK), mark it `→ lint proposed`.

| Date | Game | Symptom | Root cause | Fix | Rule |
|---|---|---|---|---|---|
| 2026-12-14 | sudoku (tool: hub.py todo) | `hub.py todo sudoku` said "designed Landing" missing although Sudoku has carousel menus | the todo test looked only for MenuStyles / LandingStyles / `"art":`; carousel games set `"landing_style":` and the base `menu_carousel.gd` is a kit copy the test skips | added `'"landing_style":'` to the test's markers | Always update `todo_items()` when a new menu kit (carousel, orbs...) becomes a valid Landing |
