# Wave Kings: menu map

Tier: **bespoke** (headline 3D game, beside Road Rage and Throttle). On the shared `menu_carousel.gd` router; look in
`wave_kings_style.gd` (cut water, breaking-wave edges, Shrikhand title), drawn parts in `wave_kings_tiles.gd`, pictures
taken in the game itself (`tools/bake_wave_kings.gd`). Landing = a **poster**: the name on top in the middle, the picture
whole behind it, three buttons along the foot (Road Rage and Throttle have a column on one side).

New game: no old menus. Every action and where it lives:

| Action | Where |
|---|---|
| Play / resume a saved cup | LANDING: PLAY (reads RESUME + "Harbor Cup  Race 2/3" when a cup is saved; else the last mode) |
| Championship (six cups) | LANDING > RACE > CHAMPIONSHIP > tap a trophy > START |
| Single Race | LANDING > RACE > SINGLE RACE > COURSE (◀ ▶ water, tap a card) > START |
| River runs (A to B) | COURSE: their cards say "A to B" and draw an open line with an end flag (Wild Water) |
| Knockout | the flag button on COURSE (LAPS / KNOCKOUT) |
| Practice (ghost, medals, Training Bay) | LANDING > RACE > PRACTICE > COURSE (your best and the next medal's time) > START |
| 2 people, one screen | LANDING > MULTIPLAYER > SAME SCREEN > COURSE > START |
| Online: host a table | LANDING > MULTIPLAYER > HOST ONLINE > COURSE > START > the shared table lobby |
| Online: join by code | LANDING > MULTIPLAYER > JOIN ONLINE > the shared table lobby |
| Race speed (Easy / Normal / Hard) | COURSE: the speedometer button (steps on a tap); also Options. A cup sets its own |
| Choose the hull (speedboat, hydroplane, jet boat) | LANDING: the boat > GARAGE > BOAT (all three free from the start) |
| Accelerate by itself, balance help, ghost, your name | Options |
| Wear what you own (Garage) | LANDING: the boat > GARAGE (tap a thing: it is on) |
| Get something new (Shop) | LANDING: the stall > SHOP (one button: BUY n / GET IT / EARN IT / ALREADY YOURS) |
| Skull mode | Options (kit), badge on the Landing |
| Leaderboard, achievements, stats | LANDING: 🏆 (kit Records, three tabs) |
| How to Play | first play; Pause ❓; Records |
| Controls (shared Pad) | Pause > Options > 🎮 Controls |
| Restart race, Home | Pause |

## Screens
- **LANDING**: hero = a speedboat off a ramp over a lagoon. WAVE KINGS on top, RACE / PLAY / MULTIPLAYER along the foot,
  🏆 ⚙ GARAGE SHOP (bare drawings) top right, ←.
- **RACE** (modes): three photos standing in water: Championship, Single Race, Practice.
- **MULTIPLAYER** (modes): the same three: same screen, host online, join online.
- **CHAMPIONSHIP** (cup): six trophies on pontoons on a swell that grows from left to right (dark with a lock while
  closed); the picked cup's courses as photos, START.
- **COURSE** (setup): one kind of water at a time (Calm, Narrow, Wild, Deep), its courses as photo cards, each with its own
  swell drawn at the foot; race speed, race type, START; in Practice the times to beat stand where the two buttons are.
- **GARAGE / SHOP** (setup): your boat in a boathouse over the whole screen, one strip of things below.
- Thread: a little race boat: it runs across the head of every screen on the wave line it draws.

Boxes (§19f): RACE / PLAY / MULTIPLAYER on the Landing, START + the two word buttons on COURSE, one button on every other
screen. Photos, course cards, trophies and plates are pictures of the things themselves (content).

Known compromise: race speed and type sit on COURSE instead of a slide of their own (STANDARDS N6, as Road Rage).
