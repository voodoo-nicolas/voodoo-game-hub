# DEATH — menu map

**Tier: flagship since 2026-12-15** (owner: "Start menu redesign" after pack v3; DEATH is a headline game:
campaign, computer, same phone and online tables). Flagship additions on the stock base: the MAP slide (the
battlefield drawn as the game shows it, pictures by `tools/death_map_thumbs.gd`) and the owner's picture,
dimmed, behind the kit's Records / Options / How to Play cards. Before that: **tier stock** (menu-redesign skill §6 step 0, 2026-12-14): M0/M1 have one kind of battle, three
computer levels and a same-phone two-player game; M2 adds the campaign (a level-select path) on the same base. The flagship pass (bespoke screens, Skull mode) is M4
(`docs/claude/death.md`). Built on the shared `menu_carousel.gd`; screens in
`scripts/games/death/death_carousel.gd`. The one canvas is the owner's Landing picture
(`games/death/landing_bg.webp`, owner 2026-12-14: "make the menu on the left half of the background image,
under the title, in the empty portion of the image").

## New Landing (owner 2026-12-15)
The owner's list: "resume (if applicable) / campaign / Random quick game / Create game"; CAMPAIGN pops out
"continue or new"; quick game = "a difficulty slider" then a random battle; CREATE GAME holds every match
setting ("in the game options, you shouldnt be allowed to adjust things specific to that game") and
multiplayer ("inside create game, would be the option to make it multiplayer").

| Old location | Action | New location |
|---|---|---|
| Landing PLAY (Resume / last battle / next mission) | carry on | big green button: RESUME when a battle is saved, else CAMPAIGN |
| Landing CAMPAIGN → cemetery | play the campaign | CAMPAIGN → pop-up: CONTINUE (the run's mission) / NEW (Mission 1, stars kept) / MISSIONS (the cemetery); nothing played yet → Mission 1 straight away |
| Landing BATTLE → EASY / NORMAL / HARD → MAP → START | fight the computer | QUICK GAME → HOW HARD? (EASY / NORMAL / HARD / INSANE) → the battle starts (random line-up and map, `death_quick.gd`) |
| BATTLE → 2 PLAYERS / FRIENDS → SAME PHONE | people on one phone | CREATE GAME: set a crew to "Player" (any number take turns) |
| BATTLE → FRIENDS → FREE FOR ALL / TEAM UP / JOIN | online | CREATE GAME → ONLINE → the same three doors |
| ⚙ OPTIONS: Skeletons per crew, Turn time, Crates; MAP slide | match settings | CREATE GAME: each crew's size (1-4), team (A-D), who plays it; Turn / Crates / Map (opens the MAP slide, back to the form) |
| (new, 2026-12-15 after v9) other factors | match rules | CREATE GAME → RULES ▸ (eight buttons, each tap the next choice: turn, crates, health, wind, sea rises, fossil skulls, weapons, ammo) |
| (new, 2026-12-15 after v9) host the custom game online | online with friends | CREATE GAME → ONLINE → HOST GAME (friends take the Player crews) |
| (new, 2026-12-16 after v10) sky and fog | match rules | CREATE GAME → RULES ▸ (now ten buttons: + Sky Random/Night/Dusk/Gloom, Fog Light/Thick/Off) |

**Budget exception (owner's list, 2026-12-15):** with a saved battle the Landing has RESUME + three
secondaries (CAMPAIGN / QUICK GAME / CREATE GAME), one over the skill's budget of two. Without a save the
CAMPAIGN pill hides (the big button is CAMPAIGN) and the budget holds. CREATE GAME is a form (several
decisions on one screen): the owner asked for one place to set up a whole game; it scrolls only when text
1.4 leaves no room. Quick games always play 45 s turns with crates.

## Action map (before 2026-12-15)

| Old location | Action | New location |
|---|---|---|
| Landing (kit stack) ▶ Resume | carry on a saved battle | Landing PLAY reads RESUME (sub line: vs Computer · Normal / 2 Players) |
| Landing ⚡ Quick Play | last kind of battle | Landing PLAY (sub line names it; first time: Mission 1) |
| (new, M2) campaign | play a mission | Landing CAMPAIGN → the graves path → tap an open grave; PLAY = the next mission once the campaign was last played |
| Landing → vs Computer → 🤖 Easy / Normal / Hard | start vs the computer | Landing BATTLE → four doors (EASY / NORMAL / HARD) → MAP → START (flagship 2026-12-15) |
| Landing → Multiplayer → 👥 2 Players | two players, one phone | Landing BATTLE → 2 PLAYERS door → MAP → START (M1: its own Landing button; apps with online tables: FRIENDS → SAME PHONE, straight in) |
| (new, M3) online with friends | host / join a table | Landing BATTLE → FRIENDS door → FREE FOR ALL / TEAM UP (host: the shared table lobby, code + invites) / JOIN (the lobby's code entry); SAME PHONE = the old 2 PLAYERS |
| Setup pickers: Map (7 since M2; 9 with Ghost Ship + Catacombs, 2026-12-15) | match setup | ~~⚙ OPTIONS, rows of 4~~ → MAP slide (flagship, 2026-12-15): a BATTLE door opens it; one map at a time, swipe / ◀ ▶ / tap a neighbour, START; card 0 = any map; remembered (also for the same-phone door on FRIENDS, online tables and PLAY) |
| Setup pickers: Skeletons per crew (2/3/4), Map (Random / Bone Hill / Twin Crypts) | match setup | ⚙ OPTIONS, the game's own section (remembered in `user://death_prefs.json`, used by every start); M4 adds Turn time and Crates there; the map is on the MAP slide |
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
| FRIENDS (M3; apps with online tables only; replaces the 2 PLAYERS door so BATTLE keeps 4 choices) | 4 doors: a red and a blue skull (SAME PHONE), four skulls facing out (FREE FOR ALL), red + blue skulls against an amber-eyed one (TEAM UP), a skull over five code boxes (JOIN) | FRIENDS | a battlefield: Twin Crypts as the game draws it, both crews standing on it, darkened under the doors (own backdrop since 2026-12-15; was BATTLE's) | a little skull bounces across |
| MAP (flagship) | one decision: the map big in a red frame, its neighbours peeking, ◀ ▶, dots on its foot, START | the map's name (ANY MAP for card 0) | the same map blown up behind, dark | the skull hops under the picture |
| CAMPAIGN (level select) | 12 graves on a winding path (number, stars, name; the next one glows with a skull on top, locked ones chained), ★ total | CAMPAIGN | a moonlit sky and graveyard hills drawn in code; horizontal scroll, the next grave centred on open | a little skull bounces across |
| Records / Options / How to Play | kit cards, red accent | — | the owner's picture dimmed, black melting in from the left (flagship); Records: the picture's lower right, a bit brighter since 2026-12-15 | the bouncing skull, top-right |
| Pause | RESUME huge + Restart · Records · Options · Home, ❓ 📸 | PAUSED | live battle, dimmed | — |

Screen shapes checked 2026-12-14: 16:9 (contact sheet, text 1.0 and 1.4), 20:9, 3.2:1, 16:10, 4:3. Narrower
than the picture keeps its right side (the skeleton); wider centres it and fades its edges into black.

## Thread (owner 2026-12-15)
The bouncing skull is removed on every screen; the thread is now a slow smoky haze low across every backdrop (and real fog in the CAMPAIGN cemetery). The CAMPAIGN path is a cemetery: one plot (mound + baked aged headstone) per mission.

## Art requests
None now. Owner art: `landing_bg.webp` (Landing), hub tile / hero from the owner's thumbnail.
