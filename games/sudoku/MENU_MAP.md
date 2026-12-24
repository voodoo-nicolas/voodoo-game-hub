# Sudoku — menu map (menu-redesign skill §6, §10)

**Tier: stock** (skill §6 step 0). One way to play at four difficulties: the shared base
`menu_carousel.gd` as it is, a small Sudoku grid as the thread, no bespoke screens. Code: `sudoku_carousel.gd`.

Before: its own Home screen (`sudoku_home.gd`, scrolling): ← Hub, ▶ Resume, New puzzle (Easy / Medium /
Hard / Expert with best times), More: How to Play / Leaderboard / Achievements / Statistics / Options,
a "Did you know?" fact. Its own pause dialog (Resume, New Puzzle, 🏠 Home, How to Play, Statistics,
Screenshot, Options). `sudoku_home.gd` and the old pause dialog stay in the code, unused.

## Action map

| Old location | Action | New location |
|---|---|---|
| Home ▶ Resume | Saved puzzle | Landing PLAY (reads RESUME, sub "Medium · 4:12") |
| — (new 2026-12-24) | Today's puzzle, free for everybody | Landing TODAY'S PUZZLE; also DAILY ▸ TODAY |
| — (new 2026-12-24) | Past days (28, subscribers) | after today's is solved, or for a subscriber: TODAY'S PUZZLE ▸ DAILY ▸ a day |
| — (new 2026-12-24) | Master level (subscribers) | NEW PUZZLE ▸ HOW HARD? ▸ ★ MASTER |
| Home New puzzle ▸ Easy/Medium/Hard/Expert | New puzzle | Landing NEW PUZZLE ▸ HOW HARD? ▸ tap a door |
| — (new) | Quick new puzzle | Landing PLAY with no save: last difficulty (Medium at first) |
| Home ❓ How to Play | Rules | Auto on first play; ⏸ Pause ❓; 🏆 RECORDS ❓ |
| Home 🏆 Leaderboard | Best score board | 🏆 RECORDS ▸ Top |
| Home 🏅 Achievements | Badges | 🏆 RECORDS ▸ Badges |
| Home 📊 Statistics | Per-difficulty table | 🏆 RECORDS ▸ Stats ▸ 📊 By difficulty |
| Home ⚙ Options ▸ Look | Classic / Voodoo | ⚙ OPTIONS ▸ Look (kit) |
| Home ⚙ Options ▸ Numbers | Normal / Bold | ⚙ OPTIONS ▸ Numbers |
| Home ⚙ Options ▸ app settings, 🔄 Rotate | Text size, sound... | ⚙ OPTIONS (kit); portrait-locked, no Rotate |
| Home "Did you know?" | Learning hook | Win screen ("Did you know?" under the score) |
| Home ← Hub | Back to hub (N1) | Landing ← corner |
| Game ‹ / ⏸ | Pause | Kit pause: RESUME / 💡 / Restart / Records / Options / Home, ❓ 📸 corner |
| Pause New Puzzle (Same Difficulty) | New puzzle | Pause Restart |
| Pause 🏠 Sudoku Home | Save, Landing | Pause Home |
| Pause ❓ / 📸 / 📊 / ⚙ | — | Pause ❓ 📸 corner icons; Records; Options |
| Win 🏠 Sudoku Home | Landing | Win 🏠 Sudoku Home (kit go_home) |
| Android back | One step up | Every slide → previous; Landing → hub; play → pause |

## Screen plan

| Screen | Type | Content | Title | Thread | Back |
|---|---|---|---|---|---|
| landing | landing | owner's picture (whole, never cropped), PLAY, TODAY'S PUZZLE, NEW PUZZLE, 🏆 ⚙ | SUDOKU | grid (hero) | ← Hub |
| level | setup | 4 doors (2 × 2), each a grid with fewer givens (best times in Records) | HOW HARD? | grid | ← |
| daily | setup | TODAY (level of the day), 28 past days, green = solved | DAILY | grid | ← |
| records, options, howto, pause | kit | kit cards, blue card_look | — | — | ← / 🏠 |

A wide window (PC, sideways phone): picture or TODAY at the left, the rest beside it; the four doors in one row; no thread.
Boxes (§19f, 2026-12-24): landing 1, level 0, daily 1, records 0, options 0, play 0, hint 1, pause 0, result 2.
