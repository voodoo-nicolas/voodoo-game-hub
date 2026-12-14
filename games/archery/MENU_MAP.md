# Archery Master (archery) — menu map (menu-redesign skill)

**Tier: STOCK** (2026-12-14). A quick match game: three ways to play against the computer (duel at three
levels, Bingo, Rush) and pass-and-play, one setup decision at most (the duel level). The shared
`menu_carousel.gd` base as it is, the owner's range art as the canvas, one review round.
Portrait-locked. Code: `scripts/games/archery/archery_carousel.gd`.

## Action map

| Old location (own Landing `archery_menu.gd`: dusk range, gold rail) | Action | New location |
|---|---|---|
| Landing: ▶ Resume (none: matches were not saved) | carry on a match | Landing: PLAY shows "RESUME · Normal · Arrow 3 / 6" when a match is saved |
| Landing: ⚡ Quick Play | replay the last way | Landing: PLAY ("PLAY · NORMAL"; last way played, else Normal) |
| Landing rows: 🙂 Easy / 😐 Normal / 😈 Hard | duel the computer | MODES -> VS BOT -> LEVEL slide, 3 doors (a door starts) |
| Landing rows: 🎲 Bingo, ⏱ Rush | other ways vs the computer | MODES -> BINGO / RUSH doors (start at once) |
| Landing rows: 👥 2 Players | pass and play | MODES -> 2 PLAYERS door (starts at once) |
| Landing diamond: ❓ How to Play | rules | Pause ❓ corner icon, Records (kit), first play |
| Landing diamonds: 🏆 Leaderboard / 🏅 Achievements / 📊 Statistics | records | Landing: 🏆 RECORDS (one card, 3 tabs; cfg "records") |
| Landing diamond: ⚙ Options (bow picker inside) | settings, bows, look, language | Landing: ⚙ OPTIONS (bow picker kept, cfg "options") |
| Landing tagline "Read the wind. Hit the gold." | — | dropped (budget: no tagline); still the kit subtitle |
| Landing: Skull Mode badge | Classic <-> Skull look | Landing: Skull badge top-right (tap = on / off, the kit's) |
| Landing: ← HUB | back to hub | Landing: ← corner |
| (none) | age rating, version, date | Landing footer: Viral logo · rating · version · month made |
| Play: ⏸ | pause | Play: ⏸ (round, 96 px) -> kit carousel pause: RESUME, Restart, Records, Options, Home, ❓ 📸 corners |
| End card: ▶ Play Again / 🏠 Home | | unchanged (restyled) |
| Pass cover: I'm ready | 2 players hand over | unchanged (restyled, the next player's colour) |

## Screen plan

| Screen | Budget | Keyword | Hero / camera | Thread motion |
|---|---|---|---|---|
| Landing | PLAY + 1 secondary (MODES) + 🏆 ⚙ + ← + footer | the owner's title art | the range, wide, golden light, clouds and birds drifting | an arrow streaks into the painted target every 4.5 s |
| MODES | 4 doors (2 x 2) | MODES | the camera walks up the lane (range at 1.9x) | a small target; an arrow flies in and it rocks |
| LEVEL (setup) | 3 doors, one decision | LEVEL | the target close-up (target.jpg) | same |
| Records / Options / How to Play | kit cards | (card title) | kit | the target thread, top-right |
| Pause | kit carousel pause | PAUSED | the live range, dimmed | — |

Doors: VS BOT = a target with a red and a blue arrow; 2 PLAYERS = a red and a blue bow; BINGO = a 3 x 3
card filling a diagonal; RUSH = a stopwatch; LEVEL = your crosshair over the target (big and calm on
Easy, smaller and swaying on Normal, a shaking dot on Hard: the game's CROSS_SIZE / SWAY_K), 1-3 pips.
The way played last is ringed green.

## Art requests
None: all heroes reuse the owner's art (`blank.jpg` range, `target.jpg` close-up, `title.png`), the rest
is drawn in code. Footer logo `games/archery/viral_logo.png` (owner's grey V-skull, 128 px, as Archery Clash 2D).
