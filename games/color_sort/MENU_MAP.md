# Color Sort — menu map (menu-redesign skill §6)

Before: Landing in S9 Arcade Marquee (kit `menu_styles.gd`): Resume, Quick Play, 🎮 Single player,
🗺 Levels, ❓ 🏆 🏅 📊 ⚙ icons, ← Hub, tagline. Single player = one scrolling setup card mixing
colour settings, colour names, 7 ways to play with subtitles.

## Action map

| Old location | Action | New location |
|---|---|---|
| Landing ▶ Resume | Resume the saved puzzle | Landing PLAY (shows "Level N · Moves") when a save exists |
| Landing ⚡ Quick Play | Last way you played | Landing PLAY (no save: campaign at your level, "Level N") |
| Landing 🎮 Single player → ▶ Play | Campaign at your level | Landing PLAY · MODES ▸ CAMPAIGN ▸ current level (centred) |
| Single player → 📋 Level Select | Replay any reached level | MODES ▸ CAMPAIGN (level path, tap any reached level) |
| Landing 🗺 Levels card | Levels cleared / stars / hints / vials + tiered level grid | MODES ▸ CAMPAIGN (path; stars on each stop, totals in the top chip) and 🏆 RECORDS ▸ Stats |
| Single player → ⏱ Timed | Timed run at your timed level | MODES ▸ TIMED (starts at "⏱ Level N") |
| Single player → 🙂 Easy / 😐 Normal / 😈 Hard / 🤯 Expert | Free puzzle, 4/6/8/10 colours | MODES ▸ RELAX ▸ "HOW HARD?" (4 vials holding 4/6/8/10 colours) |
| Single player → Colors: Standard / Color-blind safe | Palette | ⚙ OPTIONS ▸ Colors |
| Single player → Color-blind shapes On/Off | Patterns on the liquid | ⚙ OPTIONS ▸ Color-blind shapes |
| Single player → Color names (none / names / EN+ES) | Name tags on vials | ⚙ OPTIONS ▸ Color names |
| Landing ❓ How to Play | Rules | Auto on first play (GameInfo); ⏸ Pause ❓ corner icon; 🏆 RECORDS ❓ beside the tabs |
| Landing 🏆 Leaderboard | Total stars board | 🏆 RECORDS ▸ Leaderboard tab |
| Landing 🏅 Achievements | Badges | 🏆 RECORDS ▸ Achievements tab |
| Landing 📊 Statistics | Stats | 🏆 RECORDS ▸ Stats tab (opens here when you have stats; best number huge) |
| Landing ⚙ Options | Look, sound, screen, text size... | Landing ⚙ OPTIONS (same kit card, plus the three colour settings) |
| Landing ← Hub | Back to the hub (N1) | Landing ← corner arrow (top-left) |
| Landing skull badge | Skull Mode on/off | Landing (kit badge, unchanged) |
| Landing tagline | "Pour the colors…" | How to Play goal (already there); dropped from the Landing |
| Pause ▶ Resume | Back to play | Pause RESUME (dominant) |
| Pause 💡 Hint (help) | Daily help | Pause, under RESUME (helps §17 kept) |
| Pause ↺ Restart | Restart level | Pause Restart |
| Pause ❓ How to Play | Rules | Pause ❓ corner icon |
| Pause 🏆 Leaderboard / 📊 Statistics | Board / stats | Pause 🏆 Records |
| Pause 📸 Screenshot | Screenshot | Pause 📸 corner icon |
| Pause ⚙ Options | Options | Pause ⚙ Options |
| Pause 🏠 Home | To the Landing | Pause 🏠 Home |
| Android back | One step up (N4) | Router: Level path / How hard → Modes → Landing → Hub; play → Pause |
| In play ⏸ / ↺ / Undo / Hint / Tube / Reset | Play controls | Unchanged (game screen, not a menu) |

## Screen plan

| Screen | Type | Budget (skill §3) | Keyword | Camera on the canvas | Thread motion |
|---|---|---|---|---|---|
| Landing | landing | title · PLAY · MODES · 🏆 ⚙ · ← corner (6 words) | COLOR SORT | wide shot of the vial shelf | vials bob, one pours into the next |
| Modes | modes | 3 tiles, own drawing each | MODES | pan right + zoom 1.15 | the shelf slides, tiles' vials tilt in |
| Campaign path | level_select | path of levels, horizontal scroll, current centred | CAMPAIGN | pan up the shelf, zoom 1.3 | a tube winds through the stops; liquid fills to your level |
| How hard? | setup | 4 vials (4/6/8/10 colours) | HOW HARD? | pan left, zoom 1.2 | the chosen vial lifts |
| Records | records | 3 tabs, best number huge | RECORDS | (kit card) | fade |
| Options | options | grouped list | OPTIONS | (kit card) | fade |
| Pause | pause | RESUME + help + 4, ❓ 📸 corners | PAUSED | live board blurred | — |
| How to Play | howto | kit card | HOW TO PLAY | (kit card) | fade |

Landing layout: **MENU_STYLES S4 Monument** (big title over the hero, one dominant action, T2 = 🏆 ⚙);
not used by the last two games (Tank Clash ghost, Word Wheel stickers).
Hero/canvas: the shelf drawn in code from the game's own vials (`color_sort_menu.gd`), over the
game's `landing_bg.jpg` reframed (blurred/darkened far layer). No new art needed (ART_REQUESTS: none).
