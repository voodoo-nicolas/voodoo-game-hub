# Chess: menu map (menu-redesign skill §6)

**Tier: flagship** (headline game, many modes). Bespoke door art + one photo canvas with a camera per slide,
on the shared base `menu_carousel.gd`. Code: `chess_carousel.gd`. The old stack Landing stays in `home_kit.gd`, unused.

## Action map
| Old location | Action | New location |
|---|---|---|
| Landing Resume / Quick Play | Saved game / last mode | Landing PLAY (RESUME + level, clock) |
| vs Computer ▸ Easy/Medium/Hard | New game | MODES ▸ COMPUTER ▸ LEVEL door |
| Setup ⏱ Clock (12 presets) | Clock | LEVEL ▸ ⏱ chip ▸ CLOCK (4 doors: No limit / Blitz 3+2 / Rapid 10+0 / Classic 30+0); all 12 presets in ⚙ OPTIONS |
| 👥 2 Players | One phone | MODES ▸ FRIENDS ▸ SAME PHONE |
| 🌐 Online | Lobby | MODES ▸ FRIENDS ▸ ONLINE |
| 📮 Daily Games | Daily games | MODES ▸ FRIENDS ▸ DAILY |
| ♟ Ongoing Games | Slots | MODES ▸ ONGOING |
| 📚 Lessons / 🧩 Puzzles | Learn | LEARN ▸ LESSONS / PUZZLES |
| 📅 Daily Lesson | Daily lesson | LEARN ▸ DAILY LESSON |
| 🛒 Shop | Points shop | LEARN ▸ SHOP |
| 📜 My Games | Archive / paste PGN | 🏆 RECORDS ▸ All stats ▸ My Games |
| Leaderboard / Achievements / Stats / How to Play | Records | 🏆 RECORDS tabs, ❓ |
| Panels, Look, clock | Options | ⚙ OPTIONS (helper text removed) |
| Pause | Kit pause | Kit carousel pause |
| ← Hub / Android back | N1 / N4 | ← corner; one step up |

## Screens
landing (CHESS, PLAY, MODES, LEARN, 🏆 ⚙) · modes (3 doors) · level (3 doors + chip) · clock (4 doors) ·
friends (3 doors) · learn (4 doors, 2x2). Thread: a gold knight that hops in. Camera: crops of the board photo.

Boxes (§19f, 2026-12-24): landing 3, modes / learn / level 0-1, shop, puzzles, lessons, ongoing, records, options, play, pause 0, resign question 2, result 2. Lists are rows with a hairline.
Tier perks (2026-12-24): 💡 Hint (1 per 12 h, subscribers 5 a day): that game counts for no rating, points or win. Boards and piece sets: all of them while subscribed, bought ones stay.
