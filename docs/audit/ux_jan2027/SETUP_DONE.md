# UX sweep Jan 2027: what the setup built

- **Options menu**: `tools/templates/home_kit.gd` `_show_options`. Travels in each game's pack.
- **Main button looks**: the same file, `play_look` / `play_color` / `play_colors` / `play_dress` (list in docs/STANDARDS.md 9.8a). Travels in the pack. Look used by each game: column `go style` in `docs/audit/layouts.csv`.
- **Suggestions guard**: the same file, `_check_promo` / `_drop_promo`. Travels in the pack.
- **Songs** (next, more / less / never, title pop-up): the kit does it alone on today's app; `scripts/common/music.gd` takes over with the next app release (docs/NEXT_APP_RELEASE.md).
- **Tools**: `hub.py options-scan`, `tools/ux_shots.py`, `tools/ux_sheet.py`, `tools/shot.gd` steps `options:<section>` and `song:top|bottom`.
- **Which pack has what**: `tools/kit_rollout.json` keys `options_menu`, `play_button`, `options_general`, `song_title_place`.
- Settings moved or removed: `options_merged.md`. Names: `naming.csv`.
- Not done here: the hub's own Options screen (app side) is not on the shared menu yet.
