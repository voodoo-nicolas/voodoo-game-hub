# DEATH (id `death`, turn-based skeleton artillery; dev category, landscape)

Owner, 2026-12-14: a game in the turn-based artillery genre (destructible ground, wind, teams, the sea kills), "great, or nothing". It must stay **its own game, not a copy** of any existing one: no worms, no other game's signature weapon names, maps, look or voice lines. Characters: **only the Quaternius pirate-kit skeleton** for now (zombies made from the recoloured pirate crew were shown and declined "for now"). Shoulder armour is recoloured per team.

## Milestones (owner OK'd the plan 2026-12-14)
- **M0 (built 2026-12-14, not published)**: pixel terrain, 2 pre-made maps, crews of 2-4 skeletons, wind, Bone Launcher / Skull Grenade / Powder Keg / Shove / Skip, vs Computer (Easy / Normal / Hard), 2 players on one phone, save at each turn start, sudden death (the sea rises 28 px a turn from turn 30), stock kit Landing (carousel Landing on the owner's picture since 2026-12-14).
- **M1 (built 2026-12-14, not published)**: 11 more weapons and tools (table below), ammo per crew per match, the weapon grid with icons drawn in code, an unlock level per weapon (for M2), the computer uses Bone Scatter, Rib Rifle, Soul Seeker, Raven Swarm, Tombstone Drop, Bone Trap, Shovel, and Soul Swap to escape the rising sea.
- **M2 (built 2026-12-14, not published)**: the campaign: 12 missions (`death_campaign.gd`) on six maps (4 new: Lantern Cliffs, Ossuary Steps, Drowned Chapel, Bell Tower), weapons handed out mission by mission with a NEW card before each fight, 1-3 stars, cloud progress, CAMPAIGN path + BATTLE doors on the Landing, sides take turns (two foe crews share one side's turns), per-crew size and health, per-mission sudden death.
- M3: online (OnlineTable seats; humans + computer allies or foes on any side; host runs the computer players; each shot sent as aim + power + wind, the shooter's end state corrects drift). M4: designed carousel menus (flagship tier, menu-redesign skill), Skull mode (voodoo dolls: no model yet, owner's AI art), polish, phone pass.

## Files
| File | What |
|---|---|
| `scripts/games/death/death_engine.gd` | rules + physics, headless. Units (feet `pos`, body circle `UNIT_R` round `pos - (0, UNIT_C)`), walking with 6 px step-up, jump, fall damage over `SAFE_FALL`, drowning, projectiles (rocket / grenade / keg), `explode()`, turns (`intro` → `aim` → `retreat` → `settle` → next), wind per turn, `predict()` for the computer, `to_dict()` / `from_dict()` (terrain as base64 PNG). `step(dt)` returns events for the view |
| `death_terrain.gd` | the ground: RGBA8 `solid` (alpha = ground, red = material x 64: earth, stone, wood, bone) + `scorch`. `carve()` / `fill_circle()` use Image's native blit / blend with cached brushes (no per-pixel GDScript loop, except where stone survives a blast's outer ring). `spawn_spots()` |
| `death_ai.gd` | computer: tries a grid of angle x power x facing (+ grenades, + Shove when touching a foe) through `engine.predict`, scores the burst (foe damage, kills, near-water bonus, own side x1.6, itself x2.2), walks once toward the nearest foe when nothing scores; `think(budget_ms)` spreads the work over frames; aim error per level |
| `death_view.gd` | world drawing: terrain shader (moss crust on top of earth, stone blocks, wood grain, buried bones, scorch, dark rims), skeleton sprites + team tint shader, animation picking (no gliding: walk frames advance with distance; turn-around before walking back; tumbling when thrown), weapon in hand from the baked hand points, shots, effects, names / health, the sea |
| `death_sky.gd` | screen-space dusk sky, moon, stars, two parallax graveyard hill lines, mist |
| `death_carousel.gd` | the menus (carousel standard, `games/death/MENU_MAP.md`): the owner's Landing picture `games/death/landing_bg.webp` fitted to the height (narrow screens keep the skeleton side, wide ones fade the edges), the painted title re-laid as `TitleArt` (an AtlasTexture of the same picture, so `hub.py` measures it), the menu column in the empty smoke left of the skeleton under the title; HOW HARD? doors (1-3 skulls); footer |
| `death_campaign.gd` | the 12 missions (map, your crew, foe crews with computer level and health, unlock level, NEW weapons, seed, sudden-death turn) + progress helpers (`user://death_campaign.json` {"stars": {"1": 3}}, next mission, stars for a win); pure data, headless-tested |
| `death_icons.gd` | the 16 weapon icons, drawn in code (`Icons.draw(ci, weapon, centre, size)`): weapon button, grid, hint pictures |
| `death_game.gd` | the screen: HUD, weapon grid (4 columns, "×n" left, greyed at 0, locked ones hidden), ⟳ plank tilt (key R), tap-a-spot targeting, hint line, touch + keyboard controls, camera (follows shot / thrown skeleton / active one; drag pans, pinch / wheel zooms), computer turn driver (think → face → aim → charge → fire), saves, results, kit Landing |
| `tools/death_bake.gd` + `tools/death_bake.py` | the sprite bake (below) |
| `tools/death_maps.py` | the map maker (below) |
| `tools/test_death.gd` | headless test: terrain carve, walking + turning, save round trip, every M1 weapon and tool in a carved test room (`_arena()`), ammo, computer-vs-computer matches; prints the computer's think time and which weapons it used |
| `tools/shot_death_m2.gd` | 5 screenshots: mission card, battle, result stars, CAMPAIGN path, BATTLE doors (window run like the M1 one; deletes the campaign progress it makes) |
| `tools/shot_death_m1.gd` | 13 screenshots of the M1 weapons in play (grid, target, ravens, hook, wings, plank, seeker, trap, rifle, shovel, tomb); run Godot with a window: `--resolution 1280x720 -s res://tools/shot_death_m1.gd -- <out dir>` |

## Skeleton sprites (baked, owner's option A)
`python tools/death_bake.py` loads `D:/dev/3d/quaternius/piratekit/glb/Characters_Skeleton.glb` in a throwaway Godot project (a window opens briefly), hides the dagger (`Weapon_Dagger` mesh), paints the armour texels (atlas (7,10) and (9,7), grey 129,122,127) key green, and photographs every frame with an orthographic camera, 10° down, three-quarter view (`FACE_RIGHT` = 58° yaw). Clips: idle, walk, jump, air, land, hit, death, cheer (Yes), shrug (No), wave, punch, duck, **turn** (58° → -58° through the front, so a skeleton turns to face the other way instead of moonwalking) and **aim_0..aim_7** (idle pose, weapon arm pointed at -60..80°). Python adds a 2 px dark outline and packs `games/death/sprites/skeleton.png` (16 columns of 128x128 cells, feet at (64,118)) + `skeleton.json` (clips, fps, hand and shoulder point per frame). Left-facing = the sprite flipped. The game's tint shader turns key-green pixels into the team colour.

## Maps (pre-made, no generator on the phone)
`python tools/death_maps.py [--preview --out <dir>]` draws each map in code (seeded noise + shapes: hills, caves, overhangs, tombstones, crosses, fences, dead trees, crypts, bridges, a rock spire, buried bones) into a 2048x1024 RGBA PNG (~20 KB). Water line 930 (`MAPS[].water` in the engine). Maps: Bone Hill, Twin Crypts; M2: Lantern Cliffs (stone-skinned cliff with caves, one open to the slope; beach with a wrecked boat), Ossuary Steps (stone-faced steps up to an ossuary, bone-packed earth), Drowned Chapel (five low islands, rotten bridges, chapel in the middle), Bell Tower (hollow tower with wooden floors, a bell, tunnels under).

## Owner art (2026-12-14)
Landing picture `games/death/landing_bg.webp` (source `reference/art/games/death_landing_src.jpg`, frame line cropped off) and hub tile / hero `media/hub/game_art/death/` (source `death_thumbnail_src.webp`); proofs `OWNER_GAME_ART.md` / `HUB_GAME_ART.md`. Owner: menu "on the left half of the background image, under the title". Screenshots of the Landing at any window size: `tools/shot_death_landing.gd` (run Godot with a window, not through `hub.run_godot`, which is headless).

## Weapons (M1; `WEAPONS` in the engine)
Ammo = uses per crew per match (∞ = unlimited). Unlock = the campaign mission that hands it out (M2; `new_match(..., unlock_upto)`, 99 = all; until M2 every match has all).
| Weapon | Kind | Ammo | Unlock | What |
|---|---|---|---|---|
| Bone Launcher | rocket | ∞ | 0 | bursts on contact, wind pushes it |
| Skull Grenade | grenade | ∞ | 0 | bounces, fuse 1-5 s |
| Bone Scatter | grenade | 3 | 2 | fuse, then 5 bone shards |
| Soul Seeker | seeker | 2 | 5 | tap a target; turns toward it after 0.45 s |
| Rib Rifle | rifle | ∞ | 1 | two straight shots a turn, no wind, no charge |
| Raven Swarm | strike | 1 | 6 | 3 bombs dropped over the tapped spot |
| Tombstone Drop | strike | 1 | 7 | one heavy stone; leaves a stone headstone |
| Powder Keg | keg | 2 | 1 | at the feet, 4 s, 5 s to run |
| Bone Trap | trap | 2 | 3 | tossed ahead, arms after 3 s, any skeleton near sets it off; blasts set off traps in reach |
| Shovel | dig | 2 | 4 | 2.6 s tunnel along the aim (±50°) |
| Shove | melee | ∞ | 0 | knocks a touching skeleton away |
| Chain Hook | tool | ∞ | 1 | rope to the ground hit (380 px); swing / climb / let go; turn goes on |
| Bat Wings | tool | 2 | 3 | 4 s of flapping flight; turn goes on |
| Soul Swap | swap | 2 | 2 | appear at the tapped spot (must be free) |
| Coffin Plank | plank | 3 | 4 | wooden beam at the tapped spot within 260 px, ⟳ turns it 30° |
| Skip turn | skip | ∞ | 0 | |
Refusals come back as a `refused` event and show as a banner (None left / Tap a spot first / Can't go there / Too far away).

## Campaign (M2)
| # | Mission | Map | You | Foes (computer level) | Unlock | NEW |
|---|---|---|---|---|---|---|
| 1 | First Night | Bone Hill | 2 | 2 (Easy) | 0 | Bone Launcher, Skull Grenade |
| 2 | Powder and Ribs | Twin Crypts | 3 | 3 (Easy) | 1 | Powder Keg, Rib Rifle, Chain Hook |
| 3 | Lantern Cliffs | Lantern Cliffs | 3 | 3 (Normal) | 2 | Bone Scatter, Soul Swap |
| 4 | Ossuary Steps | Ossuary Steps | 3 | 3 (Normal) | 3 | Bone Trap, Bat Wings |
| 5 | Drowned Chapel | Drowned Chapel | 3 | 4 (Normal), sea rises from turn 20 | 4 | Shovel, Coffin Plank |
| 6 | The Bell Tower | Bell Tower | 3 | 3 (Normal, 120 health) | 5 | Soul Seeker |
| 7 | Raven Moon | Bone Hill | 4 | 4 (Normal) | 6 | Raven Swarm |
| 8 | Stone Rain | Twin Crypts | 3 | 4 (Normal) | 7 | Tombstone Drop |
| 9 | Two Crews | Lantern Cliffs | 3 | 2 + 2 (Normal) | 7 | |
| 10 | The Deep Steps | Ossuary Steps | 3 | 4 (Hard) | 7 | |
| 11 | High Water | Drowned Chapel | 3 | 3 (Hard), sea rises from turn 10 | 7 | |
| 12 | The Last Bell | Bell Tower | 4 | 3 (Hard, 120 health) + 3 (Hard) | 7 | |
Each mission has a fixed seed (same spawn spots and winds on every try). Stars: 3 = no skeleton of yours fell, 2 = at least half home, 1 = a win. A win opens the next mission; PLAY on the Landing plays the next mission when the campaign was the last thing played (and on a first launch). Stats: Missions won, Mission stars, Flawless missions (achievements on 1 / 6 / 12 missions, 5 flawless, all 36 stars). CloudSave keeps whichever copy has more stars.

## Rules worth knowing
- Sides take turns; a side with two crews moves the crew that has played least (`teams[].played`, saved).
- Turn 45 s; after firing, 3 s to retreat (Powder Keg 5 s); hurt on your own turn = turn over; the sea kills at once; dead skeletons stay as a bone heap (death clip's last frame).
- Stone keeps the outer 28% of a blast (rocks resist).
- Crew size and map: ⚙ Options (the carousel has no setup pickers), remembered in `user://death_prefs.json`.
- Saves: the engine state at the start of each turn (`snapshot`), written on pause / leave / app suspend; Resume replays that turn from its start.
- Helps: ❤ Patch up (+30 health, vs Computer only; refuses in 2-player games).

## Not built yet (after M2)
Crates, mission goals other than "win" (time limits, protect a skeleton...), online, Skull mode, the flagship menu pass (M4; Landing, BATTLE and CAMPAIGN are on the stock carousel now), music track, phone testing.
