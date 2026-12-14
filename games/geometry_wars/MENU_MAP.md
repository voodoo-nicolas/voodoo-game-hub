# Neon Blast (geometry_wars) — menu map (menu-redesign skill)

**Tier: STOCK + own drawn art** (2026-12-14). A big game (40-level Campaign, 7 modes) but its menus are
simple: one way in (PLAY), the Campaign's own star map, and a mode list. So the shared `menu_carousel.gd`
base as it is, with the game's own things drawn in code (the demon skull, spirits, the neon floor) over
the owner's nebula. Landscape, so `geometry_wars_carousel.gd` lays every screen out itself (`layout_extra`).
One review round.

## Action map

| Old location (S8 "split" Landing) | Action | New location |
|---|---|---|
| Landing: ▶ Resume | carry on the saved run | Landing: PLAY reads RESUME + "Level 7 · Score: 1,200" |
| Landing: ⚡ Quick Play | replay the last mode | Landing: PLAY (last mode; if it was the Campaign, its next level with your familiar) |
| Landing: 💀 Endless + subtitle | start Endless | MODES: ENDLESS door (also PLAY's default) |
| Landing: 🗺 Campaign + subtitle | the star map | Landing: CAMPAIGN pill (shows your ★ total) -> star map |
| Landing: ⏱ Time Attack, 🐃 Stampede (only once opened) | start | MODES: TIME ATTACK, STAMPEDE doors (locked doors say which level opens them) |
| Landing: ✋ Unarmed, 🕯 Sanctuary, ⚰ Coffin, ☠ Boss Rush (only once opened) | start | MODES -> CHALLENGES: four doors (locked = 🔒 Level n) |
| Landing: ☰ More -> ❓ How to Play | rules | Pause ❓ corner, Records, first play (kit) |
| Landing: ☰ More -> 🏆 / 🏅 / 📊 | records | Landing: 🏆 RECORDS (one card, 3 tabs; cfg "records") |
| Landing: ☰ More -> ⚙ Options (skin, controls...) | settings | Landing: ⚙ OPTIONS |
| Landing: version + rating rows | info | Landing footer: grey Viral logo · age rating · version · month made |
| Landing: Skull Mode badge | Classic <-> Voodoo look | Landing: Skull badge top-right (tap = on / off; kit) |
| Landing: ← Hub | back to the hub | Landing: ← corner |
| Star map: ◀ Home | back | Star map: 🏠 Home (STANDARDS N2) |
| Star map: Campaign / Cursed tabs, familiars, ⬆ Upgrade, level cards | | unchanged |
| Pause (kit carousel since 2026-12-12) | | unchanged: RESUME, ❤ Extra life, Restart, Records, Options, Home, ❓ 📸 |
| Result card: Next / Retry / Levels / Play Again / Home | | unchanged |

## Screen plan

| Screen | Budget | Keyword | Hero / camera | Thread motion |
|---|---|---|---|---|
| Landing | PLAY + 2 secondary (CAMPAIGN, MODES) + 🏆 ⚙ + ← + footer | NEON BLAST (title font) | the nebula wide; neon floor; the skull loops on the right, firing pins at spirits that burst | — |
| MODES | 4 doors (3 modes + CHALLENGES) | MODES | nebula zoomed, pan left; spirits drifting far off | the skull flies in with a long flame |
| CHALLENGES | 4 doors | CHALLENGES | nebula zoomed in more, pan right, red floor | same |
| Campaign | the game's star maps (level select = map) | Campaign / Cursed | owner's two star maps | — |
| Records / Options / How to Play | kit cards | (card title) | kit | the skull, top-right |
| Pause | kit carousel pause | PAUSED | the live arena, dimmed | — |

Doors: ENDLESS = the swarm circling the skull; TIME ATTACK = a clock sweeping; STAMPEDE = a wall of darts
marching at the skull; CHALLENGES = four glyphs; UNARMED = a crossed-out pin and a seal; SANCTUARY = three
candle circles, the skull in the lit one; COFFIN = the skull boxed in with spirits; BOSS RUSH = a horned boss.
The mode PLAY would start is ringed green.

## Art requests
None: the heroes reuse the owner's nebula (`games/geometry_wars/landing_bg.jpg`) at three camera positions;
everything else is drawn in code. Footer logo: `games/geometry_wars/viral_logo.png` (owner's grey V-skull,
128 px, same file as Mini Golf / Archery Clash).
