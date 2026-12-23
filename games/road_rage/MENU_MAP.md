# Road Rage: menu map

Tier: **stock** (new game; the shared `menu_carousel.gd` screens, art drawn in code, one review round).
New game, so there is no old menu: the table lists every action and where it lives.

| Action | Where |
|---|---|
| Play / resume a saved cup | LANDING: PLAY (reads RESUME + "Rookie Cup  Race 2/3" when a cup is saved; else the last mode) |
| Grand Prix | LANDING > RACE > GRAND PRIX > CUP (2 doors) > START |
| Single Race | LANDING > RACE > SINGLE RACE > TRACK (◀ ▶) > START |
| Time Trial | LANDING > RACE > TIME TRIAL > TRACK (shows the best time) > START |
| 2 Players (split screen) | LANDING > MULTIPLAYER > SAME SCREEN > TRACK > START (3 screens: one over N6, the price of one Multiplayer button) |
| Online: host a table | LANDING > MULTIPLAYER > HOST ONLINE > TRACK > START > the shared table lobby (code, QR, seats, Start) |
| Online: join by code | LANDING > MULTIPLAYER > JOIN ONLINE > the shared table lobby |
| Speed class (Easy / Normal / Hard) | CUP and TRACK: the bare word above START (steps on a tap); also Options |
| Accelerate by itself | Options |
| Paint, vehicles, coins (Garage) | LANDING: the car icon > GARAGE (turntable, ◀ ▶, 12 paints, one button: BUY n / SELECT / CHOSEN) |
| Skull mode (Voodoo) | Options (kit), badge on the Landing |
| Leaderboard, achievements, stats | LANDING: 🏆 (kit Records, three tabs) |
| How to Play | first play; Pause ❓; Records |
| Controls (shared Pad) | Pause > Options > 🎮 Controls |
| Restart race, Home | Pause |

## Screens
- **LANDING**: hero = a road to the horizon at sunset with karts (drawn, moving). Title, PLAY, RACES, MULTIPLAYER (2 PLAYERS on an app without online tables), 🏆 ⚙, ←.
- **MULTIPLAYER** (modes): 3 doors: two karts (same screen), a globe with a flag (host), a globe with an arrow (join).
- **RACE** (modes): 3 doors with their own pictures: trophy, chequered flag, stopwatch.
- **GARAGE** (setup): the vehicle turning on a 3D turntable, ◀ ▶ through all 16, its name and number, a row of 12 bare paint discs, one green button. Coins top right. Third Landing icon (🏆 ⚙ + a drawn car): one over the two-icon habit, accepted for a shop.
- **CUP** (setup): 4 doors, each showing its track maps (3 or 4). One decision (the cup); START always visible.
- **TRACK** (setup): one track map at a time on its theme colour, a dot lapping it; ◀ ▶; START always visible.
- Thread: the chequered flag (top of each sub-slide, on the kit cards).
- Landing layout: the carousel Landing (PLAY right, picture full screen).

Known compromise: the speed class sits on the CUP / TRACK slide as a bare word instead of a slide of its
own, to keep Landing > play within two screens (STANDARDS N6).
