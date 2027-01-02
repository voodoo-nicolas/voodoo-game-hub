# Karting Chaos: menu map

Tier: **bespoke** since 2026-12-26 (owner: "make them look like a professional race would look", with four reference
pictures: shop, garage, race screen, course selection). On the shared `menu_carousel.gd` router; look in
`road_rage_style.gd`, drawn parts in `road_rage_tiles.gd`, pictures made by the game (`tools/bake_road_rage.gd`).

| Action | Where |
|---|---|
| Play / resume a saved cup | LANDING: PLAY (reads RESUME + "Countryside Cup  Race 2/3" when a cup is saved; else the last mode) |
| Championship (thirteen cups) | LANDING > RACES > CHAMPIONSHIP > tap a trophy > START |
| Single Race | LANDING > RACES > SINGLE RACE > TRACK (◀ ▶ region, tap a card) > START |
| Time Trial | LANDING > RACES > TIME TRIAL > TRACK (your best, the world's, the dev team's) > START |
| Knockout | the "Race type" button on TRACK (Laps / Knockout); some cup races |
| Coin Rush | by itself after a cup |
| Ghosts on / off, your name | Options |
| 2 Players (split screen) | LANDING > MULTIPLAYER > SAME SCREEN > TRACK > START (3 screens: one over N6, the price of one Multiplayer button) |
| Online: host a table | LANDING > MULTIPLAYER > HOST ONLINE > TRACK > START > the shared table lobby (code, QR, seats, Start) |
| Online: join by code | LANDING > MULTIPLAYER > JOIN ONLINE > the shared table lobby |
| Speed class (Easy / Normal / Hard) | TRACK: the "Race speed" button (steps on a tap); also Options. A cup sets its own |
| Accelerate by itself | Options |
| Wear what you own (Garage) | LANDING: the car icon > GARAGE (four rows ‹ › through what you own, nothing else) |
| Get something new (Shop) | LANDING: the store front > SHOP (plates by kind, ◀ ▶ pages; one button: BUY n / GET IT (subscriber) / EARN IT / ALREADY YOURS) |
| Skull mode (Voodoo) | Options (kit), badge on the Landing |
| Leaderboard, achievements, stats | LANDING: 🏆 (kit Records, three tabs) |
| How to Play | first play; Pause ❓; Records |
| Controls (shared Pad) | Pause > Options > 🎮 Controls |
| Restart race, Home | Pause |

## Screens
- **LANDING**: hero = the owner's picture (title painted in), a slow sweep of light. PLAY, RACES, MULTIPLAYER (2 PLAYERS on an app without online tables), 🏆 ⚙ GARAGE SHOP (bare drawings), ←.
- Every sub-screen: a bar across the top (BACK in light blue, the name leaning in white over a red line, coins).
- **RACES** (modes): 3 slanted photo panels: Championship (the big cup), Single Race (flag), Time Trial (stopwatch).
- **MULTIPLAYER** (modes): 3 slanted photo panels: same screen, host online, join online.
- **CHAMPIONSHIP** (cup, setup): the shelf of thirteen trophies (one shape a region; gold / silver / bronze once won, dark with a lock
  while closed), the picked cup's races as photo cards with the track drawn over them, its name and best place, START.
- **TRACK** (setup): one region at a time, its tracks as photo cards (white frame = picked), race speed, race type, START;
  in Time Trial the times to beat stand where the two buttons are.
- **GARAGE** (setup): your kart on the lit turntable over the whole screen, a panel of four rows; they change things at once, no button. No way to the Shop from here (owner: "the store is NOT the garage").
- **SHOP** (setup): what there is to get (nothing everybody has from the start), twelve plates a page (gold corners = picked), the thing on the turntable, its name on a strip, one button.
- Thread: the chequered flag (tail of every big button, result card, kit cards).
- Landing layout: the carousel Landing (PLAY right, the owner's picture full screen).

Boxes (§19f): buttons with an edge are PLAY / RACES / MULTIPLAYER on the Landing, START + the two word buttons on TRACK,
one button on every other screen. The photo cards, trophies and shop plates are pictures of the things themselves
(content), as in the owner's reference pictures; the counting tool does not see drawn shapes, so this is by hand.

Known compromise: race speed and type sit on the TRACK slide instead of a slide of their own, to keep Landing > play
within the fewest screens (STANDARDS N6).
