# Guess the Person — menu map (menu-redesign skill §6)

**Tier: STOCK** (owner 2026-12-09: "do a stock carousel"). A simple game: one mode (vs CPU), one setup
decision (CPU level). Built on the shared `menu_carousel.gd` screens; the game's own art (the Landing
covers and the face cards) is the thread. No bespoke screens or art classes beyond the cover and the fanned cards.

Before: S6 Stone Slabs Landing (kit `menu_styles.gd`): cover art, Resume / Quick Play, ▶ Easy / Normal / Hard
slabs ("Vs CPU" under each), ❓ 🏆 🏅 📊 ⚙ icons, ← Hub, Skull badge.

## Action map

| Old location | Action | New location |
|---|---|---|
| Landing ▶ Resume | Resume the saved duel | Landing PLAY (small line "Resume") when a save exists |
| Landing ⚡ Quick Play | Last CPU level | Landing PLAY (small line = last level; Normal the first time) |
| Landing ▶ Easy / Normal / Hard | New duel at that CPU level | Landing HOW HARD? ▸ EASY · NORMAL · HARD doors (1/2/3 fanned cards; last one ringed) |
| Slab sub line "Vs CPU" | Hint text | Dropped (§2: no helper text); the game is vs CPU only |
| Landing ❓ How to Play | Rules | Auto on first play (GameInfo); Pause ❓ corner icon; Records ❓ |
| Landing 🏆 Leaderboard | Wins board | 🏆 RECORDS ▸ Leaderboard tab |
| Landing 🏅 Achievements | Badges | 🏆 RECORDS ▸ Achievements tab |
| Landing 📊 Statistics | Stats | 🏆 RECORDS ▸ Stats tab (best number huge: Wins) |
| Landing ⚙ Options | Look, sound, screen, text size... | Landing ⚙ OPTIONS (kit card) |
| Landing ← Hub | Back to the hub (N1) | Landing ← corner arrow |
| Landing skull badge | Skull Mode (Guess the Killer) on/off | Landing, top-right (kit badge, base parks it) |
| Landing cover | Guess the Person / Guess the Killer art by skin | Landing hero (the cover holds the title) |
| Pause ▶ Resume / 💡 Best question / Restart / 🏆 / ⚙ / 🏠 | | Kit carousel pause: RESUME dominant, helps, Restart, Records, Options, Home, ❓ 📸 corners |

## Screens

| Screen | Budget (§3) | Keyword | Hero | Thread |
|---|---|---|---|---|
| landing | title (cover) · PLAY · 1 secondary (HOW HARD?) · 🏆 ⚙ · ← | cover art | cover by skin | — |
| level | one decision, 3 options, each starts the duel | HOW HARD? | doors: 1 / 2 / 3 fanned face cards | fanned cards bob at the top |
| records / options / howto / pause | kit cards | kit | kit | fanned cards top-right (cfg "thread") |
