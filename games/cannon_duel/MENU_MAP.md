# Cannon Duel — menu map

**Tier: stock** (menu-redesign skill §6 step 0, 2026-12-14): one game type, three computer levels and a
same-phone two-player battle, no other setup. Built on the shared `menu_carousel.gd`; screens in
`scripts/games/cannon_duel/cannon_duel_carousel.gd`. The one canvas is the live battlefield
(`cannon_duel_game.gd`): on the Landing two computer cannons trade shots above the buttons (no stats, no
save, no sound); PLAY glides the camera down into the real battle.

## Action map

| Old location | Action | New location |
|---|---|---|
| Landing (S6 slabs) ▶ Resume | carry on a saved battle | Landing PLAY reads RESUME (sub line: vs Computer (Normal) / 2 Players) |
| Landing ⚡ Quick Play | last kind of battle | Landing PLAY (sub line: Easy / Normal / Hard / 2 Players) |
| Landing → vs Computer → 🙂 Easy / 😐 Normal / 😈 Hard | start vs the computer | Landing VS CPU → HOW HARD? three doors |
| Landing → Multiplayer → 👥 2 Players | two players, one phone | Landing 2 PLAYERS (starts at once) |
| Landing 🏆 Leaderboard / 🏅 Achievements / 📊 Statistics | records | Landing 🏆 RECORDS (one screen, three tabs) |
| Landing ❓ How to Play | rules | first play, Pause ❓, Records |
| Landing ⚙ Options | sound, text size, look | Landing ⚙ OPTIONS |
| Landing 💡 Did you know? | fact | Records / How to Play (kit) |
| Landing Skull Mode badge | Classic / Skull look | same badge, top-right of the Landing (tap = on / off); it now flips the game's own two looks (dusk battlefield / neon night) instead of the kit's retro colour filter |
| Landing ← Hub | back to the hub | ← corner, top-left |
| Landing version / rating rows | info | Landing footer: Viral logo · developer · age rating · version · month made |
| Floating ⚙ drawer during play | quick settings | removed (retired); Pause ⚙ Options |
| Pause menu (old stack) | Resume / 🔧 Repair / Restart / How to Play / 🏆 / 📊 / 📸 / ⚙ / 🏠 | carousel pause: RESUME, 🔧 Repair, Restart, Records, Options, Home; ❓ 📸 corners |
| End dialog | Play Again / Home | end card: winner in their colour, stats line, PLAY AGAIN (green), 🏠 Home |

## Screens

| Screen | Budget line | Keyword | Camera | Thread |
|---|---|---|---|---|
| Landing | title · PLAY · 2 secondary (VS CPU, 2 PLAYERS) · 🏆 ⚙ · ← · footer | CANNON DUEL | battlefield lifted above the buttons, attract battle | — |
| HOW HARD? | 3 doors, each its own art (the computer's shells landing round your cannon: wide / close / on it) | HOW HARD? | same field, darker | a cannon kicks and lobs a shell across |
| Records / Options / How to Play | kit cards, game font + orange | — | — | small cannon top-right |
| Pause | RESUME huge + Restart · Records · Options · Home, ❓ 📸 | PAUSED | live battle, dimmed | — |

## Art requests
None: everything is drawn in code. Footer logo `games/cannon_duel/viral_logo.png` (owner's grey V-skull,
the same 128 px file as Sky Archers').
