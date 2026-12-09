# Tank Clash — menu map (menu-redesign skill)

**Tier: STOCK** (2026-12-09). A duel game with a handful of ways to play and little setup: the shared
`menu_carousel.gd` base as it is, the game's own drawn tanks / valley as the thread, no bespoke screens
beyond one RIVAL and one FRIENDS slide. One review round.

## 1. Action map (old -> new)

| Old location (S1 Corner Ghost Landing + kit screens) | Action | New location |
|---|---|---|
| Landing: Resume / Quick Play | carry on / replay last way to play | Landing: PLAY (shows RESUME when a fight is saved) |
| Landing: Solo setup list, 📜 Contracts | 8 rivals in a row | BATTLE -> CONTRACTS door |
| Landing: Solo setup list, ▶ Easy / Normal / Hard / Expert | fight the CPU | BATTLE -> VS CPU -> RIVAL: 4 doors (1-4 chevrons) |
| Landing: Multiplayer setup, 2 Players | pass one phone | BATTLE -> FRIENDS -> 2 PLAYERS |
| Landing: Multiplayer setup, 🌐 Online | lobby | BATTLE -> FRIENDS -> ONLINE (hidden on apps without OnlineMatch) |
| Landing: cfg "more" 🛒 Shop | paints, upgrades, graffiti, flags | Landing: SHOP (secondary); end-of-fight dialog keeps 🛒 Shop |
| Landing: ❓ How to Play | rules | Pause ❓ corner icon, Records (kit) |
| Landing: 🏆 / 🏅 / 📊 | leaderboard, achievements, stats | Landing: 🏆 RECORDS (one screen, 3 tabs; cfg "records") |
| Landing: ⚙ Options | settings, look, language | Landing: ⚙ OPTIONS |
| Landing: ← Hub | back to hub | Landing: ← corner |
| Pause: Resume / Spotter / Repair / Restart / Records / Options / Home | | kit carousel pause (RESUME dominant, helps kept) |

## 2. Screen plan

| Screen | Budget | Keyword | Hero / camera | Thread motion |
|---|---|---|---|---|
| Landing | PLAY + 2 secondary (BATTLE, SHOP) + 🏆 ⚙ + ← | TANK CLASH | the hub hero picture over rolling hills (wide shot) | a shell's dotted arc draws across |
| BATTLE (modes) | 3 doors | BATTLE | your tank close up, rolling in | barrel rises |
| RIVAL (setup) | 4 doors, one decision | RIVAL | target rings at dusk | chevrons stack up |
| FRIENDS (setup) | 2 doors | FRIENDS | two tanks drive in from the sides | — |
| Records / Options / Shop / How to Play | kit cards | (card title) | kit | thread tank top-right |
| Pause | kit carousel pause | PAUSED | the live fight, dimmed | — |

## 3. Art requests
None: every picture is drawn in code; the Landing reuses `media/hub/game_art/tank_clash/hero.webp`
when the app has it (guarded with `ResourceLoader.exists`).

## Hub-wide version (owner asked: "this applies to many games")
The base already exists (`tools/templates/menu_carousel.gd`, synced per game). Per game it takes one
`<id>_carousel.gd` (~150-250 lines: screens + drawn door art) and a MENU_MAP, then a contact sheet +
review: roughly half a day per stock game, one or two days per flagship. A hub-wide switch with no
per-game work would need the kit itself to build carousel screens from cfg "modes" (auto doors with
generic art) — possible, but the art would be generic, which the skill forbids as hero art.
