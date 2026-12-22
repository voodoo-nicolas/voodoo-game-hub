# Archery Clash 2D — menu checklist, round 2 (2026-12-22)

Looked at every screen at 405x720, 1280x720, 1540x720 (text 1.0) and 1280x720 (text 1.4), Classic and Skull:
Landing (new player / geared), map (three regions), Armory, play, between waves, pause, win, lose, Survival.
Fixed on the way: islands drawn white (picture let go inside `_draw`), pause boxes, title cut in the upright
window, supplies touching the island. Pictures: `tools/shot_sky_archers.gd` (how: its header); boxes: `hub.py boxes`.

# Archery Clash 2D — menu checklist (2026-12-13, STOCK tier, sideways only)

Sheet: `review/contact_sheet.png` (landscape, text 1.0 and 1.4). Reviewer round 1: 5 of 6 screens passed;
Pause failed at 1.4 (corner icons on the title, Options / Home below the screen). Fixed in the kit
(`_fit_pause_layout`: short screens get a smaller RESUME / title / buttons, icons in a column down the
right edge) and checked on the re-shot 1.4 picture: title clear, all 4 buttons and 3 icons on screen.

| Screen | Hero | Title | Choices | Free of UI | Thread | 48 dp | 1.4 |
|---|---|---|---|---|---|---|---|
| Landing | owner key art, slow drift, embers | painted in the art (*) | PLAY + LEVEL + 🏆 ⚙ + ← | ~70% | — | yes | ok |
| LEVEL | night sky, floating islands | LEVEL ~8% H | 3 doors | ~45% | bow looses an arrow | yes | ok |
| Records / Options / How to Play | kit cards | kit | kit | kit | bow top-right | yes | ok |
| Pause | live battle, blurred | PAUSED | RESUME + 4, ❤ ❓ 📸 corners | — | — | yes | ok (after fix) |

(*) MENU010 reports 0% on the Landing because its title is part of the owner's picture, not a text
label; the painted title is ~11% of the height. Kept on purpose (owner's art).

Open NITs for the owner: Skull badge caption is tiny on the Landing (kit size); "LEVEL: NORMAL" small at
1.4; Records still scrolls a little at 1.4 (kit card); the bow thread is cut at the right edge on kit cards.
