# Archery Clash 2D (sky_archers) — menu map (menu-redesign skill)

**Tier: STOCK** (2026-12-13). One way to play (Survival: 10 waves, then endless) at three levels, no
setup beyond the level: the shared `menu_carousel.gd` base as it is, the owner's key art on the Landing,
one LEVEL slide, the kit's cards. One review round. First sideways (landscape) game on the base, so
`sky_archers_carousel.gd` lays the Landing and LEVEL out itself (`layout_extra`).

## Action map

| Old location (kit "compact" Landing over the key art) | Action | New location |
|---|---|---|
| Landing: ▶ Resume (none: runs were not saved) | carry on a run | Landing: PLAY shows "RESUME · WAVE n" when a run is saved |
| Landing: ⚡ Quick Play | replay last level | Landing: PLAY (last level, else Normal) |
| Landing: Survival list, 🙂 Easy / 😐 Normal / 😈 Hard | pick a level and play | Landing: LEVEL -> LEVEL slide, 3 doors (a door starts the run) |
| Landing: ☰ More -> ❓ How to Play | rules | Pause ❓ corner icon, Records (kit), first play |
| Landing: ☰ More -> 🏆 Leaderboard / 🏅 Achievements / 📊 Statistics | records | Landing: 🏆 RECORDS (one card, 3 tabs; cfg "records") |
| Landing: ☰ More -> ⚙ Options | settings, look, language | Landing: ⚙ OPTIONS |
| Landing: 💡 Did you know? card | fact | Records / How to Play (kit) |
| Landing: version + age rating rows | info | Landing footer: Viral logo · rating · version · month made |
| Landing: Skull Mode badge | Classic <-> Skull look | Landing: Skull badge top-right (tap = on / off) |
| Landing: ← Hub | back to hub | Landing: ← corner |
| Pause (old kit pause): Resume / ❤ Heal / Restart / How to Play / 🏆 / 📊 / 📸 / ⚙ / 🏠 | | kit carousel pause: RESUME dominant, ❤ Heal, Restart, Records, Options, Home, ❓ 📸 corners |
| End dialog: Play Again / 🏠 Home | | unchanged (titled YOU FELL) |
| Win dialog: Keep going / Play Again / 🏠 Home | | unchanged (titled SKY HELD!) |

## Screen plan

| Screen | Budget | Keyword | Hero / camera | Thread motion |
|---|---|---|---|---|
| Landing | PLAY + 1 secondary (LEVEL) + 🏆 ⚙ + ← + footer | title painted in the owner's art | the key art, wide, drifting slowly, embers rising | — |
| LEVEL (setup) | 3 doors, one decision | LEVEL | night sky over floating islands | the bow draws and looses an arrow |
| Records / Options / How to Play | kit cards | (card title) | kit | the bow, top-right |
| Pause | kit carousel pause | PAUSED | the live battle, dimmed | — |

Doors: a target with arrows in it — Easy all over the target, Hard in the gold (how well the enemy aims),
plus 1-3 coloured pips. The last level played is ringed green.

## Art requests
None: the Landing uses the owner's key art (`games/sky_archers/landing_bg.jpg`, title painted in, so the
Landing has no second title); everything else is drawn in code. Footer logo: `games/sky_archers/viral_logo.png`
(owner's grey V-skull, scaled to 128 px).
