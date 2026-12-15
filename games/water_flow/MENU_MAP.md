# Water Flow — menu map (menu-redesign skill §6, §10)

**Tier: stock** (skill §6 step 0). One mode, 62 levels, no setup: the shared base `menu_carousel.gd` as it is,
the game's own animated tap → ramp → glass as the Landing hero, a water drop as the thread. Code: `water_flow_carousel.gd`.

Before: the "cinema" Landing of the kit (tagline, ▶ Play, Resume, 🗺 Levels, icons) and a 5-column grid of identical
level boxes. The old styles stay in the code (commented / unused).

## Action map

| Old location | Action | New location |
|---|---|---|
| Landing ▶ Play | Next unsolved level | Landing PLAY (sub "Level N") |
| Landing Resume | Saved lines of a level | Landing PLAY reads RESUME (sub "Level N") |
| Landing 🗺 Levels (grid) | Replay a reached level | Landing LEVELS ▸ winding pipe map, droplet per level, stars under it |
| Landing ❓ How to Play | Rules | Auto on first play; ⏸ Pause ❓; 🏆 RECORDS ❓ |
| Landing 🏆 / 🏅 / 📊 | Board, badges, stats | 🏆 RECORDS (Top · Badges · Stats) |
| Landing ⚙ Options (skin, text size...) | Settings | ⚙ OPTIONS (kit) |
| Floating settings drawer | Settings | retired; ⚙ OPTIONS |
| Landing tagline | "Draw the way. Pour. Fill the glass." | removed (budget); How to Play carries it |
| Landing ← Hub | Back to hub (N1) | Landing ← corner |
| Game ⏸ | Pause | Kit pause: RESUME / 💡 / Restart / Records / Options / Home, ❓ 📸 corners |
| Game ↶ / 🧽 / 💧 | Undo, clear, pour | unchanged (in play, not menus) |
| Win / lose dialog | Next, Try again, Home | unchanged (graphics pass later) |
| Android back | One step up | Levels → Landing → hub; play → pause |

## Screen plan

| Screen | Type | Content | Title | Thread | Back |
|---|---|---|---|---|---|
| landing | landing | animated tap/ramp/glass, PLAY, LEVELS, 🏆 ⚙ | WATER FLOW | hero | ← Hub |
| levels | setup | winding pipe, one droplet per level, horizontal scroll, opens on the current level | LEVELS | drop | ← |
| records, options, howto, pause | kit | kit cards, blue card_look | — | drop | ← / 🏠 |
