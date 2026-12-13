# Sky Strike — menu map (menu-redesign skill)

**Tier: STOCK** (2026-12-13). An arcade shooter with two ways to play (Classic, RELOADED) and one setup
choice (how hard): the shared `menu_carousel.gd` base as it is, every picture drawn in code, the thread a
small neon jet. One review round.

## 1. Action map (old -> new)

| Old location (S6 Stone Slabs Landing + kit screens) | Action | New location |
|---|---|---|
| Landing: Resume / Quick Play | carry on / replay last way to play | Landing: PLAY (RESUME when a run is saved, else the last way played, else RELOADED Normal) |
| Landing: diff row 🙂 Easy / 😐 Normal / 😈 Hard | the flat vector game | Landing: CLASSIC -> CLASSIC slide: 3 doors (1-3 chevrons) |
| Landing: reloaded row 🔥 RELOADED Easy / Normal / Hard | the 3D neon-city run | Landing: RELOADED -> RELOADED slide: 3 doors |
| Landing: ❓ How to Play | rules | Pause ❓ corner icon, Records (kit) |
| Landing: 🏆 / 🏅 / 📊 | leaderboard, achievements, stats | Landing: 🏆 RECORDS (one screen, 3 tabs; cfg "records") |
| Landing: ⚙ Options | look, sound, controls, language | Landing: ⚙ OPTIONS |
| Landing: ← Hub | back to hub | Landing: ← corner |
| Pause: Resume / ❤ Extra life / Restart / Records / Options / Home | | kit carousel pause (RESUME dominant, help kept) |

## 2. Screen plan

| Screen | Budget | Keyword | Hero / camera | Thread motion |
|---|---|---|---|---|
| Landing | PLAY + 2 secondary (RELOADED, CLASSIC) + 🏆 ⚙ + ← | SKY STRIKE | the neon city at night over the bay (wide shot), searchlights | a jet streaks across, afterburner trail |
| RELOADED (setup) | 3 doors, one decision | RELOADED | flying low between the towers (close, street lights) | the jet climbs in |
| CLASSIC (setup) | 3 doors, one decision | CLASSIC | the vector sea and an island in green wireframe (retro) | the jet climbs in |
| Records / Options / How to Play | kit cards | (card title) | kit | thread jet top-right |
| Pause | kit carousel pause | PAUSED | the live run, dimmed | — |

## 3. Art requests
None blocking. The hub's hero / tile pictures (`media/hub/game_art/sky_raider/`) still show a space battle from
before the city swap: a new picture of a jet over a neon city would fit better (owner's call; Gemini / ChatGPT).
