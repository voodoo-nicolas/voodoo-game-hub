# Moon Lander — menu map (menu-redesign skill §6)

**Tier: flagship** (skill §6 step 0): two games in one, five RELOADED modes, a hangar. Shared base `menu_carousel.gd`;
code `moon_lander_carousel.gd` (screens), `moon_lander_flight.gd` (what they talk to), `moon_lander_result.gd` (card).
Pictures: `art/` (one per world, race track and mode), made with the game by `tools/bake_moon_lander.gd`.

Before (until 2026-12-29): S4 "Monument" Landing (`menu_styles.gd`): Play / RELOADED / Resume rows, 🏆 📊 ❓ ⚙.

## Action map

| Old location | Action | New location |
|---|---|---|
| Landing ▶ Play (Classic) | Classic game | MODES, slide Classic, START |
| Landing 🚀 RELOADED | Endless run of worlds | MODES, slide Expedition, START |
| Landing ▶ Resume | Saved game | Landing PLAY reads RESUME (sub "Mission 12") |
| Landing 🏆 🏅 📊 | Board, badges, stats | 🏆 RECORDS (kit tabs) |
| Landing ⚙ Options | Skin, app settings | ⚙ OPTIONS; new rows Steady flight, Flight path, Graphics |
| Options "Lander" paint | Paint | HANGAR, tab Paint |
| Landing ❓ | Rules | first play; Pause ❓; Records ❓ |
| Landing ← Hub | Hub (N1) | Landing ← corner |
| Game over card | Play Again / Continue / Home | Classic: same card. RELOADED: its own card |
| Pause | kit carousel pause | unchanged |
| new | Next mission | Landing PLAY (1 tap) |
| new | Pick a mission | MODES > Campaign > trail > START |
| new | Pick a race | MODES > Gate Race > track > START |
| new | Buy / pick lander, upgrade, paint | HANGAR |

## Screen plan

| Screen | Type | Content | Title | Thread | Back |
|---|---|---|---|---|---|
| landing | landing | the next mission's world live in 3D, the lander hovering over its base; PLAY, MODES, HANGAR, 🏆 ⚙ | MOON LANDER | the lander (hero) | ← Hub |
| modes | modes | one mode a slide (swipe, ‹ ›, dots), best result, START | mode name | small lander | ← |
| campaign | level select | one world a slide, eight missions on a trail with stars; START | world name | small lander | ← |
| race | setup | one track a slide, medal, best time, next medal's time; START | world name | small lander | ← |
| hangar | setup | the lander turning in 3D; Landers / Upgrades / Paint; ‹ ›; one button | HANGAR | the lander (hero) | ← |
| records, options, howto, pause | kit | kit cards in amber | — | small lander | ← / 🏠 |
| result | card | stars or medal, 2-4 short lines, the main word on its landing pad, bare words | what happened | stars | 🏠 |

Boxes (STANDARDS §19f): none. PLAY, START, NEXT and the hangar's button are the word on a landing pad (`moon_lander_plate.gd`, owner
2026-12-30: no green PLAY button); everything else is bare text.
