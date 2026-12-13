# Star Runner — menu map (menu-redesign skill)

**Tier: STOCK** (2026-12-13). An arcade runner with one way to play and one setup choice (how hard): the
shared `menu_carousel.gd` base as it is, every picture drawn in code, the thread a small spaceship.
One review round.

## 1. Action map (old -> new)

| Old location (S4 Monument Landing + kit screens) | Action | New location |
|---|---|---|
| Landing: Resume / Quick Play | carry on / replay last way to play | Landing: PLAY (RESUME when a run is saved, else the last way played, else Normal) |
| Landing: Launch list 🙂 Easy / 😐 Normal / 😈 Hard | start a run | Landing: LAUNCH -> LAUNCH slide: 3 doors (planet art, 1-3 chevrons) |
| Landing: cfg "more" 🕹 Retro look | 3D alien worlds or the flat vector look | ⚙ OPTIONS -> "3D worlds" On / Off (a display setting, skill §3) |
| Landing: ❓ How to Play | rules | Pause ❓ corner icon, Records (kit) |
| Landing: 🏆 / 🏅 / 📊 | leaderboard, achievements, stats | Landing: 🏆 RECORDS (one screen, 3 tabs; cfg "records") |
| Landing: ⚙ Options | look, sound, controls, language | Landing: ⚙ OPTIONS |
| Landing: ← Hub | back to hub | Landing: ← corner |
| Pause: Resume / 🛡 Full shield / Restart / Records / Options / Home | | kit carousel pause (RESUME dominant, help kept) |

## 2. Screen plan

| Screen | Budget | Keyword | Hero / camera | Thread motion |
|---|---|---|---|---|
| Landing | PLAY + 1 secondary (LAUNCH) + 🏆 ⚙ + ← | STAR RUNNER | a ringed giant rising over red dunes, two moons (wide shot) | the ship streaks in low over the dunes |
| LAUNCH (setup) | 3 doors, one decision | LAUNCH | in orbit: the planet's limb below, the sun rising | the ship climbs in |
| Records / Options / How to Play | kit cards | (card title) | kit | thread ship top-right |
| Pause | kit carousel pause | PAUSED | the live run, dimmed | — |

## 3. Art requests
None blocking. The hub's hero / tile pictures (`media/hub/game_art/star_runner/`) show a space battle; the
game now flies over planet surfaces: a new picture of the ship over an alien world would fit better (owner's call).
