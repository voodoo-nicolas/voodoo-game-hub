# Mini Racers: menu map

Tier: **bespoke / flagship** (headline 3D game). On the shared `menu_carousel.gd` router; look in `mini_racers_style.gd`
(paper stickers, masking tape, instant photos, wallpaper; Titan One title, Concert One words), drawn parts in
`mini_racers_tiles.gd`, pictures taken in the game (`tools/mini_racers_shots.gd`, `tools/bake_mini_racers.gd`).
Landing = the **doll's house**: the house cut open on its lawn, each room filled with a picture of its own course, the
player's car driving past; the same house is the cup screen (a room = a cup).

New game: no old menus. Every action and where it lives:

| Action | Where |
|---|---|
| Play / resume a saved cup | LANDING: PLAY (reads RESUME + cup and race when a cup is saved; else the last mode) |
| House Cups (nine zones + the whole house) | LANDING > RACES > HOUSE CUPS > tap a room > START |
| Single Race | LANDING > RACES > SINGLE RACE > COURSE (‹ › room, tap a photo) > START |
| Cat Chase (2026-12-31) | its own photo on RACES > COURSE (the three courses the cat runs on) > START |
| Knockout | its own photo on RACES |
| Kind of race against friends | the word button on COURSE (SINGLE RACE / KNOCKOUT / CAT CHASE) |
| Time Trial (ghosts) | LANDING > RACES > SINGLE RACE > COURSE: the word button SINGLE RACE ⇄ TIME TRIAL > START (it gave its photo to Cat Chase) |
| 2 people, one screen | LANDING > MULTIPLAYER > SAME SCREEN > COURSE > START |
| Online: host a table | LANDING > MULTIPLAYER > HOST ONLINE > COURSE > START > the shared table lobby |
| Online: join by code | LANDING > MULTIPLAYER > JOIN ONLINE > the shared table lobby |
| Race speed (Easy / Normal / Hard) | Options (one decision per slide on COURSE). A cup sets its own |
| Accelerate by itself, ghosts, your name | Options |
| Wear what you own (Garage) | LANDING: your car > GARAGE (‹ › on car, driver, paint, trail) |
| Get something new (Shop) | GARAGE > SHOP (one button: BUY n / GET IT / EARN IT / ALREADY YOURS) |
| Skull mode | Options (kit), badge on the Landing |
| Leaderboard, achievements, stats | LANDING: 🏆 (kit Records, three tabs) |
| How to Play | first play; Pause ❓; Records |
| Controls (shared Pad) | Pause > Options > 🎮 Controls |
| Restart race, Home | Pause |

## Screens
- **LANDING**: the house, PLAY / RACES / MULTIPLAYER, 🏆 ⚙ and your own car (= Garage), ← top left.
- **RACES**, **MULTIPLAYER** (modes): instant photos taped to the wallpaper (the cat beside the road = cups, the cat behind a car = Cat Chase, the cat with a car in its teeth = Knockout, toys = race).
- **HOUSE CUPS** (cup): the house again, lit rooms are open, dark ones locked, a thimble (gold / silver / bronze) stands
  where one was won; the medal in the sky is the Whole House Cup. Beside it the picked cup's races and START.
- **COURSE** (setup): one room's three courses as photos with their outline; race type, START.
- **GARAGE / SHOP** (setup): the car turning on a china saucer.
- Thread: the little convertible with its driver: it drives past the house, into the kit's cards, and is the Garage door.

Boxes (§19f): PLAY + 2 words on the Landing, START + 1 word on COURSE, one button on every other screen. Photos, rooms,
rows and plates are pictures of the things themselves (content).
