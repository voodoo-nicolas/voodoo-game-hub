# Retired: the hub's Game Browser (2026-12-14, owner: "ok remove it")

The sliding-tiles / grid Game Browser (STANDARDS §2a, v0.37-v0.42) was the hub's main menu until
Layout D (`scripts/hub/layout_d.gd`, v0.43.0) replaced it. Since then it was only built with
`HUB_OLD_MENU=1`. It was taken out of the app in the Dec-2026 shared-systems audit; the code is kept
here (owner rule: move, never delete), renamed `.gd.txt` and behind `.gdignore` so Godot never
loads or exports it.

- `netflix_browser.gd.txt`: the browser itself (rows, detail panel, Filtros).
- `category_bar.gd.txt`, `game_strip.gd.txt`: its category tabs and tile rows (nothing else used them).
- `test_netflix_hub.gd.txt`, `shot_netflix.gd.txt`: its test and screenshot tool.

hub.gd still holds the old home view, filter chips and the retired accordion list
(`_build_classic_browser_view`); they are no longer built.
