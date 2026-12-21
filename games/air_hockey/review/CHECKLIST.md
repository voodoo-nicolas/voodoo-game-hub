# Air Hockey — menu checklist (menu-redesign skill §7), 2026-12-13, redone 2026-12-21

Measured by `hub.py contact-sheet air_hockey` (menu_report.json), portrait, text scale 1.0 / 1.4.
No MENU007-010 blockers at either scale.

| Screen | Hero | Title % H (1.0 / 1.4) | Buttons (dominant / primary / icon / choice) | Thread | Result |
|---|---|---|---|---|---|
| Landing | live 3D arcade, wide shot + demo rally | 7.8 / 8.0 | 1 (the only box) / 2 bare / 2 bare / 0 | — (Landing) | pass |
| HOW HARD? | live 3D table, first person | 7.8 / 8.0 | 0 / 0 / 0 / 3 doors, each own art | mallet taps the puck | pass |
| Records | kit card | 5.0 / 7.0 | tabs + 🏆 | top-right motif | pass |
| Options | kit card (list allowed) | 5.0 / 7.0 | — | top-right motif | pass |
| How to Play | kit card | 5.0 / 6.8 | — | top-right motif | pass |
| Pause | live table blurred | — / 10.5 | 1 / 4 / 3 corners | — | pass |

- Tap targets ≥ 48 dp everywhere (no MENU008); no overlaps (MENU009); no clipped text (MENU007).
- No vertical scroll on Landing / HOW HARD? (Options and How to Play scroll, allowed).
- Landing words besides the title: PLAY, the mode line (1 word), VS CPU, 2 PLAYERS; footer = the kit's (rating, version, date).
- Every MENU_MAP.md row reachable: PLAY (resume / quick), VS CPU → 3 doors, 2 PLAYERS, 🏆, ⚙ (View, Look),
  Skull badge, ← Hub, pause (RESUME, ⏪ help, Restart, Records, Options, Home, ❓, 📸), end card.
- EN + ES: new strings in tools/i18n/es.json.
- 2026-12-21 (§19f): boxes landing 1, how hard 0, records 0, options 0, play 1 (score pill, drawn), pause 0, result 2 (PLAY AGAIN + the app's passing badge pop-up),
  the same at 405x720, 1280x720 and 1540x720 (`box_report.json`).
