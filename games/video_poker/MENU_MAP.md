# Poker — menu map (menu-redesign skill §6, §10)

Before: kit stack Landing (Resume, Quick Play, chips line, "Choose your game" picker of 8 variants +
Video Poker + Training, ☰ More: How to Play / Leaderboard / Achievements / Statistics / Options /
📈 My stats, ← Hub, floating SettingsDrawer). Each variant opened its own Menu screen (quick game,
Cash, Tournaments, Career, Stats, Pass and play, Friends table, Online, betting limit) and each
mode opened a scrolling setup sheet.

After: S7 Diegetic Cinema, thread = the fanned hand (HandArt). Code: `video_poker_carousel.gd`.
Untouched: table, AI, rules, eval, saves, online.

## Action map

| Old location | Action | New location |
|---|---|---|
| Landing ▶ Resume | Resume the saved hand | Landing PLAY (reads RESUME) when a save exists |
| Landing ⚡ Quick Play | Cash table at last stakes | Landing PLAY (no save; subline "Hold'em · Low") |
| Landing picker: 8 variants | Open a game's menu | Landing hand carousel (swipe / ‹ ›) ▸ tap the hand → VARIANT |
| Landing picker: 🎰 Video Poker | Jacks or Better | Landing carousel slide 9 ▸ tap |
| Landing picker: 🎓 Training | Coach, rankings, drills | Landing carousel slide 10 ▸ tap |
| Landing chips line | Chips + level | Landing top-right 🪙 pill; ⚙ OPTIONS top line (with level) |
| Variant menu ▶ Quick game | Cash table, this variant | VARIANT PLAY |
| Variant menu 🎯 Career | The variant's ladder | VARIANT ▸ CAREER |
| Variant menu 💰 Cash → sheet | Stakes + opponents + level | VARIANT ▸ TABLES ▸ CASH ▸ STAKES (LOW/MID/HIGH) ▸ START; opponents + level in ⚙ OPTIONS ▸ Table |
| Variant menu 🏆 Tournaments → sheet | Format + chips + speed + level | VARIANT ▸ TABLES ▸ TOURNAMENT ▸ FORMAT (CLASSIC/SIT & GO/HEADS-UP) ▸ START; chips + speed in ⚙ OPTIONS ▸ Table |
| Variant menu 👥 Pass and play → sheet | 2–6 players, one phone | VARIANT ▸ FRIENDS ▸ SAME PHONE ▸ PLAYERS stepper ▸ START |
| Variant menu 🃏 Friends table | Host / join by code | VARIANT ▸ FRIENDS ▸ FRIENDS TABLE (game's own sheet, unchanged) |
| Variant menu 🌐 Online | Heads-up lobby | VARIANT ▸ FRIENDS ▸ ONLINE (kit lobby, unchanged) |
| Variant menu 📊 Stats | This variant's stats | 🏆 RECORDS ▸ Stats ▸ 📈 My stats (all variants, filter inside) |
| Variant menu betting limit | NL / PL / Limit | ⚙ OPTIONS ▸ Betting |
| Landing ☰ More ▸ ❓ How to Play | Rules | Auto on first play; ⏸ Pause ❓; 🏆 RECORDS ❓ |
| Landing ☰ More ▸ 🏆 Leaderboard | Most chips board | 🏆 RECORDS ▸ Leaderboard tab |
| Landing ☰ More ▸ 🏅 Achievements | Badges | 🏆 RECORDS ▸ Achievements tab |
| Landing ☰ More ▸ 📊 Statistics | Stats | 🏆 RECORDS ▸ Stats tab |
| Landing ☰ More ▸ 📈 My stats | Hand history screen | 🏆 RECORDS ▸ Stats ▸ 📈 My stats |
| Landing ☰ More ▸ ⚙ Options | Look, sound, game options | Landing ⚙ icon → OPTIONS |
| Landing extras: Game (variant) | Default variant | Landing carousel (last slide shown = default); ⚙ OPTIONS ▸ Game |
| Landing ← Hub | Back to hub (N1) | Landing ← corner (top-left) |
| Pause ▶ Resume | Back to the hand | Pause RESUME (dominant) |
| Pause Restart / Options / Home | — | Pause, under RESUME |
| Pause ❓ / 📸 | Rules / screenshot | Pause corner icons |
| Android back | One step up | Every sub screen → previous; Landing → hub |

## Screen plan

| Screen | Type | Content | Title | Thread | Back |
|---|---|---|---|---|---|
| landing | landing | hand carousel, PLAY, 🏆 ⚙ icons | POKER + variant word | hand centre | ← Hub |
| variant | modes | hand up top, PLAY, CAREER/TABLES/FRIENDS | variant name | hand top | ‹ |
| tables | setup | CASH / TOURNAMENT | TABLES | hand top | ‹ |
| stakes | setup | LOW / MID / HIGH + START | STAKES | chips | ‹ |
| format | setup | CLASSIC / SIT & GO / HEADS-UP + START | FORMAT | hand top | ‹ |
| friends | modes | SAME PHONE / FRIENDS TABLE / ONLINE | FRIENDS | seats | ‹ |
| players | setup | stepper 2–6 + START | PLAYERS | seats | ‹ |
| records, options, howto, pause | kit | kit cards, Poker card_look | — | — | ‹ / 🏠 |
