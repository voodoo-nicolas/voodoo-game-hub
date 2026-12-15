# Mini Golf — menu map (menu-redesign skill §6)

**Tier: stock** (skill §6 step 0, 2026-12-14). One way to play (a round of crazy golf) with two simple
choices (which course, how many players on one phone): the shared base `menu_carousel.gd` as it is,
the game's own course art as the thread and hero. Code: `scripts/games/mini_golf/mini_golf_carousel.gd`.

Before: S10 "Bento Grid" Landing (`menu_styles.gd`, now unused): tagline, ▶ Resume, ⚡ Quick Play,
🎮 Single player, 👥 Multiplayer, a Course row of 5 buttons, ❓ 🏆 🏅 icons, Skull badge. Old kit pause.

## Action map

| Old location | Action | New location |
|---|---|---|
| Landing ▶ Resume | Saved round | Landing PLAY reads RESUME (sub "Front 9 · Hole 4") |
| Landing ⚡ Quick Play / 🎮 Single player ⛳ Play | New round | Landing PLAY (sub "Front 9 · 1 player": last course + players) |
| Landing 👥 Multiplayer 2 / 3 / 4 Players | Pass-the-phone round | Landing PLAYERS → PLAYERS slide (1 · 2 · 3 · 4), then PLAY |
| Landing Course row (Front 9 · Back 9 · 18 · Garden 9 · 27) | Pick the course | Landing COURSE → COURSE slide: FRONT 9 · BACK 9 · GARDEN 9 · FULL ROUND (→ ROUND: 18 HOLES · 27 HOLES); a door starts the round |
| Landing 🏆 / 🏅 / 📊 | Board, badges, stats | 🏆 RECORDS (kit tabs) |
| Landing ❓ How to Play | Rules | Auto on first play; Pause ❓; Records |
| Landing ⚙ (drawer) | Skin, app settings | ⚙ OPTIONS (kit) |
| Landing tagline | "Windmills, bumpers…" | Removed (skill §3: no tagline) |
| Landing "Did you know?" | Learning hook | How to Play facts (kit) |
| Landing version / rating rows | Info | Landing footer: Viral logo · age rating · version · month made |
| Landing Skull badge | Classic ⇄ Skull (night course) | Skull badge top-right (tap = on / off) |
| Landing ← Hub | Back to hub (N1) | Landing ← corner |
| Play ⏸ | Pause | Kit carousel pause: RESUME / ↩ Mulligan / Restart / Records / Options / Home, ❓ 📸 corners |
| Play 📋 | Scorecard | Unchanged (top bar) |
| Android back | One step up | sub-slide → Landing; Landing → hub; play → pause |

## Screen plan

| Screen | Budget | Keyword | Hero / camera | Thread |
|---|---|---|---|---|
| Landing | PLAY + COURSE + PLAYERS + 🏆 ⚙ + ← + footer | MINI GOLF | one hole of the course, wide: windmill turning, a putt rolling into the cup every 4 s | — |
| COURSE | 4 doors (2 × 2), one decision | COURSE | the park's path, framed left | ball rolls up to the flag |
| ROUND | 2 doors | ROUND | the path, framed centre | same |
| PLAYERS | 4 doors (2 × 2) | PLAYERS | the path, framed right | same |
| Records / Options / How to Play | kit cards | (card title) | kit | ball + flag top-right |
| Pause | kit carousel pause | PAUSED | the live hole, dimmed | — |

Doors: each nine as its own little green (windmill sails turning / lanterns glowing / a rose hedge);
FULL ROUND three flags; 18 / 27 two or three flags; PLAYERS 1-4 golf balls in the players' colours.
The current choice is ringed green.

## Art requests
None: everything is drawn in code from the course's own textures (`mini_golf_art.gd`). Footer logo:
`games/mini_golf/viral_logo.png` (owner's grey V-skull, the same 128 px file as Archery Clash 2D).
