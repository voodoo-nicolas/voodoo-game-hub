# DEATH — menu map

**Tier: stock for now** (menu-redesign skill §6 step 0, 2026-12-14): M0/M1 have one kind of battle, three
computer levels and a same-phone two-player game; M2 adds the campaign (a level-select path) on the same base. The flagship pass (bespoke screens, Skull mode) is M4
(`docs/claude/death.md`). Built on the shared `menu_carousel.gd`; screens in
`scripts/games/death/death_carousel.gd`. The one canvas is the owner's Landing picture
(`games/death/landing_bg.webp`, owner 2026-12-14: "make the menu on the left half of the background image,
under the title, in the empty portion of the image").

## Action map

| Old location | Action | New location |
|---|---|---|
| Landing (kit stack) ▶ Resume | carry on a saved battle | Landing PLAY reads RESUME (sub line: vs Computer · Normal / 2 Players) |
| Landing ⚡ Quick Play | last kind of battle | Landing PLAY (sub line names it; first time: Mission 1) |
| (new, M2) campaign | play a mission | Landing CAMPAIGN → the graves path → tap an open grave; PLAY = the next mission once the campaign was last played |
| Landing → vs Computer → 🤖 Easy / Normal / Hard | start vs the computer | Landing BATTLE → four doors (EASY / NORMAL / HARD) |
| Landing → Multiplayer → 👥 2 Players | two players, one phone | Landing BATTLE → 2 PLAYERS door (M1: its own Landing button) |
| (new, M3) online with friends | host / join a table | Landing BATTLE → FRIENDS door → FREE FOR ALL / TEAM UP (host: the shared table lobby, code + invites) / JOIN (the lobby's code entry); SAME PHONE = the old 2 PLAYERS |
| Setup pickers: Map (7 since M2) | match setup | ⚙ OPTIONS, rows of 4 |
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
| Landing | painted title · PLAY · 2 secondary (CAMPAIGN, BATTLE) · 🏆 ⚙ · ← · footer | (painted "Death") | the whole picture, fitted to the height; menu in the empty smoke left of the skeleton | — |
| BATTLE | 4 doors (the 4th is FRIENDS, four skulls in the crew colours, on apps with online tables): one / two / three skulls (green / amber / red eyes), a red and a blue skull for 2 PLAYERS | BATTLE | moved in on the skeleton's skull and grenade, darkened under the doors | a little skull bounces across |
| FRIENDS (M3; apps with online tables only; replaces the 2 PLAYERS door so BATTLE keeps 4 choices) | 4 doors: a red and a blue skull (SAME PHONE), four skulls facing out (FREE FOR ALL), red + blue skulls against an amber-eyed one (TEAM UP), a skull over five code boxes (JOIN) | FRIENDS | as BATTLE | a little skull bounces across |
| CAMPAIGN (level select) | 12 graves on a winding path (number, stars, name; the next one glows with a skull on top, locked ones chained), ★ total | CAMPAIGN | a moonlit sky and graveyard hills drawn in code; horizontal scroll, the next grave centred on open | a little skull bounces across |
| Records / Options / How to Play | kit cards, red accent | — | — | the bouncing skull, top-right |
| Pause | RESUME huge + Restart · Records · Options · Home, ❓ 📸 | PAUSED | live battle, dimmed | — |

Screen shapes checked 2026-12-14: 16:9 (contact sheet, text 1.0 and 1.4), 20:9, 3.2:1, 16:10, 4:3. Narrower
than the picture keeps its right side (the skeleton); wider centres it and fades its edges into black.

## Art requests
None now. Owner art: `landing_bg.webp` (Landing), hub tile / hero from the owner's thumbnail.
