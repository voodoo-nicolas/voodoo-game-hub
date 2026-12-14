# DEATH — menu map

**Tier: stock for now** (menu-redesign skill §6 step 0, 2026-12-14): M0/M1 have one kind of battle, three
computer levels and a same-phone two-player game. The flagship pass (bespoke screens, Skull mode) is M4
(`docs/claude/death.md`). Built on the shared `menu_carousel.gd`; screens in
`scripts/games/death/death_carousel.gd`. The one canvas is the owner's Landing picture
(`games/death/landing_bg.webp`, owner 2026-12-14: "make the menu on the left half of the background image,
under the title, in the empty portion of the image").

## Action map

| Old location | Action | New location |
|---|---|---|
| Landing (kit stack) ▶ Resume | carry on a saved battle | Landing PLAY reads RESUME (sub line: vs Computer · Normal / 2 Players) |
| Landing ⚡ Quick Play | last kind of battle | Landing PLAY (sub line names it) |
| Landing → vs Computer → 🤖 Easy / Normal / Hard | start vs the computer | Landing VS CPU → HOW HARD? three doors |
| Landing → Multiplayer → 👥 2 Players | two players, one phone | Landing 2 PLAYERS (starts at once) |
| Setup pickers: Skeletons per crew (2/3/4), Map (Random / Bone Hill / Twin Crypts) | match setup | ⚙ OPTIONS, the game's own section (remembered in `user://death_prefs.json`, used by every start) |
| Landing 🏆 / 🏅 / 📊 | records | Landing 🏆 RECORDS (one screen, three tabs) |
| Landing ❓ How to Play | rules | first play, Pause ❓, Records |
| Landing ⚙ Options | sound, text size, rotate | Landing ⚙ OPTIONS |
| Landing ← Hub | back to the hub | ← corner, top-left |
| Landing logo (drawn 💀 + DEATH) | title | the title painted in the owner's picture (`TitleArt`, cut from the same picture) |
| Pause menu (old stack) | Resume / ❤ Patch up / Restart / How to Play / 🏆 / 📸 / ⚙ / 🏠 | carousel pause: RESUME, ❤ Patch up, Restart, Records, Options, Home; ❓ 📸 corners |

## Screens

| Screen | Budget line | Keyword | Camera | Thread |
|---|---|---|---|---|
| Landing | painted title · PLAY · 2 secondary (VS CPU, 2 PLAYERS) · 🏆 ⚙ · ← · footer | (painted "Death") | the whole picture, fitted to the height; menu in the empty smoke left of the skeleton | — |
| HOW HARD? | 3 doors: one / two / three skulls, eyes glowing green / amber / red | HOW HARD? | moved in on the skeleton's skull and grenade, darkened under the doors | a little skull bounces across |
| Records / Options / How to Play | kit cards, red accent | — | — | the bouncing skull, top-right |
| Pause | RESUME huge + Restart · Records · Options · Home, ❓ 📸 | PAUSED | live battle, dimmed | — |

Screen shapes checked 2026-12-14: 16:9 (contact sheet, text 1.0 and 1.4), 20:9, 3.2:1, 16:10, 4:3. Narrower
than the picture keeps its right side (the skeleton); wider centres it and fades its edges into black.

## Art requests
None now. Owner art: `landing_bg.webp` (Landing), hub tile / hero from the owner's thumbnail.
