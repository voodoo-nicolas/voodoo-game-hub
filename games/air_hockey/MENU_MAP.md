# Air Hockey — menu map

**Tier: stock** (menu-redesign skill §6 step 0): one game type, three difficulty levels and a same-phone
two-player match, little setup. Built on the shared `menu_carousel.gd`; screens in
`scripts/games/air_hockey/air_hockey_carousel.gd`. The one canvas is the live 3D arcade
(`air_hockey_world.gd`): Landing = slow wide shot of the table, VS CPU = the camera glides to your end.

## Action map

| Old location | Action | New location |
|---|---|---|
| Landing (S8 split) ▶ Resume | — (there was no save) | Landing PLAY reads RESUME when a match is kept |
| Landing ⚡ Quick Play | last kind of match | Landing PLAY (sub line: Easy / Normal / Hard / 2 Players) |
| Landing → vs Computer → 🙂 Easy / 😐 Normal / 😈 Hard | start vs the computer | Landing VS CPU → HOW HARD? three doors |
| Landing → Multiplayer → 👥 2 Players | two players, one phone | Landing 2 PLAYERS (starts at once) |
| Landing 🏆 Leaderboard / 🏅 Achievements / 📊 Statistics | records | Landing 🏆 RECORDS (one screen, three tabs) |
| Landing ❓ How to Play | rules | first play, Pause ❓, Records |
| Landing ⚙ Options | sound, text size, look, view | Landing ⚙ OPTIONS (View: First person / Top-down; Look) |
| Landing Skull Mode badge | Classic / Skull look | same badge, top-right of the Landing (tap = on / off) |
| Landing ← Hub | back to the hub | ← corner, top-left |
| Floating ⚙ drawer during play | quick settings | removed (retired); Pause ⚙ Options |
| Pause menu (old stack) | Resume / Take back a goal / Restart / How to Play / 🏆 / 📊 / 📸 / ⚙ / 🏠 | carousel pause: RESUME, ⏪ help, Restart, Records, Options, Home; ❓ 📸 corners |
| End dialog | Play Again / Home | end card: PLAY AGAIN (green), 🏠 Home |

## Screens

| Screen | Budget line | Keyword | Camera | Thread |
|---|---|---|---|---|
| Landing | title · PLAY · 2 secondary (VS CPU, 2 PLAYERS) · 🏆 ⚙ · ← | AIR HOCKEY | wide shot, slow orbit, demo rally | — |
| HOW HARD? | 3 doors, each its own art (CPU mallet with 1-3 speed streaks) | HOW HARD? | first person at your end | mallet taps the puck across |
| Records / Options / How to Play | kit cards, game font + cyan | — | — | small mallet + puck top-right |
| Pause | RESUME huge + Restart · Records · Options · Home, ❓ 📸 | PAUSED | live table, blurred | — |

Footer on the Landing (owner 2026-12-13): developer skull logo, `Brand.DEVELOPER`, age rating
(`Catalog.rating_text`), pack version, month and year the game was first added.
