# Air Hockey — menu checklist (menu-redesign skill §7), 2026-12-13

Measured by `hub.py contact-sheet air_hockey` (menu_report.json), portrait, text scale 1.0 / 1.4.
No MENU007-010 blockers at either scale.

| Screen | Hero | Title % H (1.0 / 1.4) | Buttons (dominant / primary / icon / choice) | Thread | Result |
|---|---|---|---|---|---|
| Landing | live 3D arcade, wide shot + demo rally | 7.8 / 8.0 | 1 / 2 / 2 / 0 | — (Landing) | pass |
| HOW HARD? | live 3D table, first person | 7.8 / 8.0 | 0 / 0 / 0 / 3 doors, each own art | mallet taps the puck | pass |
| Records | kit card | 5.0 / 7.0 | tabs + 🏆 | top-right motif | pass |
| Options | kit card (list allowed) | 5.0 / 7.0 | — | top-right motif | pass |
| How to Play | kit card | 5.0 / 6.8 | — | top-right motif | pass |
| Pause | live table blurred | — / 10.5 | 1 / 4 / 3 corners | — | pass |

- Tap targets ≥ 48 dp everywhere (no MENU008); no overlaps (MENU009); no clipped text (MENU007).
- No vertical scroll on Landing / HOW HARD? (Options and How to Play scroll, allowed).
- Landing words besides the title: PLAY, the mode line (1 word), VS CPU, 2 PLAYERS; footer = owner's
  developer / rating / version / date line.
- Every MENU_MAP.md row reachable: PLAY (resume / quick), VS CPU → 3 doors, 2 PLAYERS, 🏆, ⚙ (View, Look),
  Skull badge, ← Hub, pause (RESUME, ⏪ help, Restart, Records, Options, Home, ❓, 📸), end card.
- EN + ES: new strings in tools/i18n/es.json.
