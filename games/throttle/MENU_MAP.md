# Muddy Throttle: menu map

Tier: **bespoke** (headline 3D game, built beside Road Rage's bespoke menus). On the shared `menu_carousel.gd` router;
look in `throttle_style.gd` (torn paper, tape, stencil letters, mud), drawn parts in `throttle_tiles.gd`, pictures taken
in the game itself (`tools/bake_throttle.gd`).

New game: no old menus. Every action and where it lives:

| Action | Where |
|---|---|
| Play / resume a saved cup | LANDING: PLAY (reads RESUME + "Canyon Cup  Race 2/3" when a cup is saved; else the last mode) |
| Championship (seven cups) | LANDING > RIDE > CHAMPIONSHIP > tap a trophy on the mountain > START |
| Single Race | LANDING > RIDE > SINGLE RACE > COURSE (◀ ▶ region, tap a card) > START |
| One-way races (A to B) | COURSE: their cards say "A to B" and draw an open line with an end flag; region WILDERNESS and the tight tours of the other regions |
| Knockout | the flag button on COURSE (LAPS / KNOCKOUT) |
| Practice (ghost, medals, Training Ground) | LANDING > RIDE > PRACTICE > COURSE (your best and the next medal's time) > START |
| 2 people, one screen | LANDING > MULTIPLAYER > SAME SCREEN > COURSE > START |
| Online: host a table | LANDING > MULTIPLAYER > HOST ONLINE > COURSE > START > the shared table lobby |
| Online: join by code | LANDING > MULTIPLAYER > JOIN ONLINE > the shared table lobby |
| Race speed (Easy / Normal / Hard) | COURSE: the speedometer button (steps on a tap); also Options. A cup sets its own |
| Accelerate by itself, balance help, ghost, your name | Options |
| Wear what you own (Garage) | LANDING: the bike > GARAGE (tap a thing: it is on) |
| Get something new (Shop) | LANDING: the stall > SHOP (one button: BUY n / GET IT / EARN IT / ALREADY YOURS) |
| Skull mode | Options (kit), badge on the Landing |
| Leaderboard, achievements, stats | LANDING: 🏆 (kit Records, three tabs) |
| How to Play | first play; Pause ❓; Records |
| Controls (shared Pad) | Pause > Options > 🎮 Controls |
| Restart race, Home | Pause |

## Screens
- **LANDING**: hero = the owner's picture, whole, its name painted in; the buttons on the empty trail at the lower right. PLAY, RIDE,
  MULTIPLAYER, 🏆 ⚙ GARAGE SHOP (bare drawings), ←.
- **RIDE** (modes): three torn photo bands across the whole screen: Championship, Single Race, Practice.
- **MULTIPLAYER** (modes): three torn photo bands: same screen, host online, join online.
- **CHAMPIONSHIP** (cup): one mountain, a trail climbs it past seven trophies (dark with a lock while closed); the picked
  cup's courses as photos, START.
- **COURSE** (setup): a region's courses as photo cards, each with its own hills drawn at the foot (the climb of the
  lap, start to finish), race speed, race type, START; in Practice the times to beat stand where the two buttons are.
- **GARAGE / SHOP** (setup): your bike on a mound of dirt over the whole screen, one strip of things below.
- Thread: the knobbly wheel: it rolls across the head of every screen, printing its track.

Boxes (§19f): PLAY / RIDE / MULTIPLAYER on the Landing, START + the two word buttons on COURSE, one button on every
other screen. Photo bands, course cards, trophies and plates are pictures of the things themselves (content).

Known compromise: race speed and type sit on COURSE instead of a slide of their own (STANDARDS N6, as Road Rage).
