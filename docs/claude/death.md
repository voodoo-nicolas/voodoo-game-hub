# DEATH (id `death`, turn-based skeleton artillery; dev category, landscape)

Owner, 2026-12-14: a game in the turn-based artillery genre (destructible ground, wind, teams, the sea kills), "great, or nothing". It must stay **its own game, not a copy** of any existing one: no worms, no other game's signature weapon names, maps, look or voice lines. Characters: **only the Quaternius pirate-kit skeleton** for now (zombies made from the recoloured pirate crew were shown and declined "for now"). Shoulder armour is recoloured per team.

## Milestones (owner OK'd the plan 2026-12-14)
- **M0 (built 2026-12-14, not published)**: pixel terrain, 2 pre-made maps, crews of 2-4 skeletons, wind, Bone Launcher / Skull Grenade / Powder Keg / Shove / Skip, vs Computer (Easy / Normal / Hard), 2 players on one phone, save at each turn start, sudden death (the sea rises 28 px a turn from turn 30), stock kit Landing (carousel Landing on the owner's picture since 2026-12-14).
- **M1 (built 2026-12-14, not published)**: 11 more weapons and tools (table below), ammo per crew per match, the weapon grid with icons drawn in code, an unlock level per weapon (for M2), the computer uses Bone Scatter, Rib Rifle, Soul Seeker, Raven Swarm, Tombstone Drop, Bone Trap, Shovel, and Soul Swap to escape the rising sea.
- **M2 (built 2026-12-14, not published)**: the campaign: 12 missions (`death_campaign.gd`) on six maps (4 new: Lantern Cliffs, Ossuary Steps, Drowned Chapel, Bell Tower), weapons handed out mission by mission with a NEW card before each fight, 1-3 stars, cloud progress, CAMPAIGN path + BATTLE doors on the Landing, sides take turns (two foe crews share one side's turns), per-crew size and health, per-mission sudden death.
- **M3 (built 2026-12-14, LIVE as pack v2 2026-12-15)**: online tables of 2-4 friends (OnlineTable). BATTLE ▸ FRIENDS ▸ FREE FOR ALL (a crew each, every crew its own side) / TEAM UP (2-3 friends on one side against the host's computer crews: 4 - friends crews, Normal; with 3 friends one crew of crew+1 skeletons at 150 health) / JOIN (code); SAME PHONE there is the old 2 PLAYERS (BATTLE keeps 4 doors). Map and crew size come from the host's ⚙ Options. M4: designed carousel menus (flagship tier, menu-redesign skill), polish, phone pass.
- **Owner decision 2026-12-15: no Skull mode** ("skull mode is not necessary. its all skull mode!"): DEATH is skull-themed all the way through and ships one look (`hub.py` `NO_SKULL_MODE`, STANDARDS §9).

## Files
| File | What |
|---|---|
| `scripts/games/death/death_engine.gd` | rules + physics, headless. Units (feet `pos`, body circle `UNIT_R` round `pos - (0, UNIT_C)`), walking with 6 px step-up, jump, fall damage over `SAFE_FALL`, drowning, projectiles (rocket / grenade / keg), `explode()`, turns (`intro` → `aim` → `retreat` → `settle` → next), wind per turn, `predict()` for the computer, `to_dict()` / `from_dict()` (terrain as base64 PNG). `step(dt)` returns events for the view |
| `death_terrain.gd` | the ground: RGBA8 `solid` (alpha = ground, red = material x 64: earth, stone, wood, bone) + `scorch`. `carve()` / `fill_circle()` use Image's native blit / blend with cached brushes (no per-pixel GDScript loop, except where stone survives a blast's outer ring). `spawn_spots()` |
| `death_ai.gd` | computer: tries a grid of angle x power x facing (+ grenades, + Shove when touching a foe) through `engine.predict`, scores the burst (foe damage, kills, near-water bonus, own side x1.6, itself x2.2), walks once toward the nearest foe when nothing scores; `think(budget_ms)` spreads the work over frames; aim error per level |
| `death_view.gd` | world drawing: terrain shader (moss crust on top of earth, stone blocks, wood grain, buried bones, scorch, dark rims), skeleton sprites + team tint shader, animation picking (no gliding: walk frames advance with distance; turn-around before walking back; tumbling when thrown), weapon in hand from the baked hand points, shots, effects, names / health, the sea |
| `death_sky.gd` | screen-space sky in three moods (night: moon + stars + bats; dusk: red sun; gloom: overcast + lightning), two parallax graveyard hill lines, mist |
| `death_carousel.gd` | the menus (carousel standard, `games/death/MENU_MAP.md`): the owner's Landing picture `games/death/landing_bg.webp` fitted to the height (narrow screens keep the skeleton side, wide ones fade the edges), the painted title re-laid as `TitleArt` (an AtlasTexture of the same picture, so `hub.py` measures it), the menu column in the empty smoke left of the skeleton under the title; HOW HARD? doors (1-3 skulls); footer |
| `death_campaign.gd` | the 12 missions (map, your crew, foe crews with computer level and health, unlock level, NEW weapons, seed, sudden-death turn) + progress helpers (`user://death_campaign.json` {"stars": {"1": 3}}, next mission, stars for a win); pure data, headless-tested |
| `death_icons.gd` | the 16 weapon icons, drawn in code (`Icons.draw(ci, weapon, centre, size)`): weapon button, grid, hint pictures |
| `death_game.gd` | the screen: HUD, weapon grid (4 columns, "×n" left, greyed at 0, locked ones hidden), ⟳ plank tilt (key R), tap-a-spot targeting, hint line, touch + keyboard controls, camera (follows shot / thrown skeleton / active one; drag pans, pinch / wheel zooms), computer turn driver (think → face → aim → charge → fire), saves, results, kit Landing |
| `tools/death_bake.gd` + `tools/death_bake.py` | the sprite bake (below) |
| `tools/death_maps.py` | the map maker (below) |
| `tools/test_death.gd` | headless test: terrain carve, walking + turning, save round trip, every M1 weapon and tool in a carved test room (`_arena()`), ammo, computer-vs-computer matches; prints the computer's think time and which weapons it used |
| `tools/test_death_online.gd` | the online test (headless, fake server) |
| `tools/shot_death_m2.gd` | 5 screenshots: mission card, battle, result stars, CAMPAIGN path, BATTLE doors (window run like the M1 one; deletes the campaign progress it makes) |
| `tools/shot_death_m1.gd` | 13 screenshots of the M1 weapons in play (grid, target, ravens, hook, wings, plank, seeker, trap, rifle, shovel, tomb); run Godot with a window: `--resolution 1280x720 -s res://tools/shot_death_m1.gd -- <out dir>` |

## Skeleton sprites (baked, owner's option A)
`python tools/death_bake.py` loads `D:/dev/3d/quaternius/piratekit/glb/Characters_Skeleton.glb` in a throwaway Godot project (a window opens briefly), hides the dagger (`Weapon_Dagger` mesh), paints the armour texels (atlas (7,10) and (9,7), grey 129,122,127) key green, and photographs every frame with an orthographic camera, 10° down, three-quarter view (`FACE_RIGHT` = 58° yaw). Clips: idle, walk, jump, air, land, hit, death, cheer (Yes), shrug (No), wave, punch, duck, **turn** (58° → -58° through the front, so a skeleton turns to face the other way instead of moonwalking) and **aim_0..aim_7** (idle pose, weapon arm pointed at -60..80°). Python adds a 2 px dark outline and packs `games/death/sprites/skeleton.png` (16 columns of 128x128 cells, feet at (64,118)) + `skeleton.json` (clips, fps, hand and shoulder point per frame). Left-facing = the sprite flipped. The game's tint shader turns key-green pixels into the team colour.

## Maps (pre-made, no generator on the phone)
`python tools/death_maps.py [--preview --out <dir>]` draws each map in code (seeded noise + shapes: hills, caves, overhangs, tombstones, crosses, fences, dead trees, crypts, bridges, a rock spire, buried bones) into a 2048x1024 RGBA PNG (~20 KB). Water line 930 (`MAPS[].water` in the engine). Maps: Bone Hill, Twin Crypts; M2: Lantern Cliffs (stone-skinned cliff with caves, one open to the slope; beach with a wrecked boat), Ossuary Steps (stone-faced steps up to an ossuary, bone-packed earth), Drowned Chapel (five low islands, rotten bridges, chapel in the middle), Bell Tower (hollow tower with wooden floors, a bell, tunnels under). After pack v4: Ghost Ship (a wrecked wooden hull in the bay: upper and lower deck, hatches, a stern castle, two masts with lookouts, holes to the sea, stepping rocks to two small shores) and Catacombs (a broad hill hollowed by three galleries joined by shafts, burial chambers, bone walls 14 px round every underground carving, two mausoleums with stairs down, a caved-in pit in the middle). Those two were first in BATTLE, online and Any map only; after pack v6 the campaign uses them too (missions 16-17). Re-running the script rewrites the old maps byte for byte (fixed seeds).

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
| 4 | Ossuary Steps | Ossuary Steps | 3 | 3 (Normal, 75 health) | 3 | Bone Trap, Bat Wings |
| 5 | Drowned Chapel | Drowned Chapel | 3 | 4 (Normal), sea rises from turn 20 | 4 | Shovel, Coffin Plank |
| 6 | The Bell Tower | Bell Tower | 3 | 3 (Normal, 120 health) | 5 | Soul Seeker |
| 7 | Raven Moon | Bone Hill | 4 | 4 (Normal) | 6 | Raven Swarm |
| 8 | Stone Rain | Twin Crypts | 3 | 4 (Normal) | 7 | Tombstone Drop |
| 9 | Two Crews | Lantern Cliffs | 3 | 2 + 2 (Normal) | 7 | |
| 10 | The Deep Steps | Ossuary Steps | 3 | 4 (Hard) | 7 | |
| 11 | High Water | Drowned Chapel | 3 | 3 (Hard), sea rises from turn 10 | 7 | |
| 12 | The Last Bell | Bell Tower | 4 | 3 (Hard, 120 health) + 3 (Hard) | 7 | |
Each mission has a fixed seed (same spawn spots and winds on every try). Stars: 3 = no skeleton of yours fell, 2 = at least half home, 1 = a win. A win opens the next mission; PLAY on the Landing plays the next mission when the campaign was the last thing played (and on a first launch). Stats: Missions won, Mission stars, Flawless missions (achievements on 1 / 6 / 12 / 15 missions, 5 flawless, 36 and all 45 stars). CloudSave keeps whichever copy has more stars.

## Owner feedback 2026-12-14 (after M2)
- "A static/wind sound plays on and off": the Bone Launcher fired with `scifi/thruster_fire`, a 5 s thruster hiss on most shots. Now `sword/swing_katana` (short whoosh).
- "Complete or half complete fossils, not just loose bones": `death_maps.py` `fossil()` buries whole or broken skeletons (a person lying on its back, a four-legged beast with a tail, a fish, an ammonite shell; a cut drops part of the broken ones) in bone material, plus a few stray bones. Blasts break them like any ground. Regenerate the maps, then re-import (`hub.run_godot("--import")`): the game loads the imported texture, so new PNGs show only after that.
- PC controls: A / D walk, W or Space jump; Tab switches to aiming (W / S aim, A / D turn round, Q / E or the slider over 🔥 set the power, Space fires at the slider's power, no charging). C next weapon (was Tab), Enter still jumps, arrows still work. The slider only shows without a touchscreen.
- "Full power on the rockets should make a rocket go off screen": `launch_speed()` (rockets only): unchanged up to 60 % power, then climbs to twice the speed at 100 % (range ~4 map widths at 45°). The computer aims with the same curve.

## Online (M3)
- Every phone runs the whole match. `teams[].owner` = the player number who plays that crew (0 = computer). The phone whose crew is up **drives** (`_driving()`): the owner's phone; the host for computer crews and for a friend away more than 6 s (their turn then simply runs out). The others watch with `engine.hold` on: no timeout, no resolving.
- Driver → others: `send_event("live", engine.live_state())` ~10 a second while something changes (skeleton position, speed, aim, weapon, target, rope, wings, dig, timer, held controls; one "still here" every other second otherwise); `"shot"` / `"jump"` (live state + power) so watchers fire the same shot on their own engine; at the turn's end `send_move({"k": "end", "ev": [death / sudden / rise / over / turn events]})` carrying the whole match (`_online_state()` = engine.to_dict() incl. the ground PNGs, ~50 KB as JSON; ~60 messages a turn in the test), which everyone takes (`from_dict`), so differences last at most one turn. The host's "new" move starts a match / Play again; a returning player gets OnlineTable's sync.
- Online matches are never saved (`_save_game`, `_match_ready`, `_on_over`, `_go_home` leave `death_save.json` alone); no ❤ Patch up online; results go to GameInfo as online (Online wins / losses). The game runs under the pause menu online (process_mode ALWAYS; controls ignored while paused).
- Test: `tools/test_death_online.gd` (fake Realtime server copied from `test_online_table.gd`; 3 phones Free for all with a drop-out and return, 2 phones Team up; every turn all phones equal; Play again; local save untouched).

## Rules worth knowing
- Sides take turns; a side with two crews moves the crew that has played least (`teams[].played`, saved).
- Turn 45 s; after firing, 3 s to retreat (Powder Keg 5 s); hurt on your own turn = turn over; the sea kills at once; dead skeletons stay as a bone heap (death clip's last frame).
- Stone keeps the outer 28% of a blast (rocks resist).
- Crew size and map: ~~⚙ Options~~ CREATE GAME since 2026-12-15 (map via the MAP slide), remembered in `user://death_prefs.json`.
- Saves: the engine state at the start of each turn (`snapshot`), written on pause / leave / app suspend; Resume replays that turn from its start.
- Helps: ❤ Patch up (+30 health, vs Computer only; refuses in 2-player games).

## Owner bug reports 2026-12-15 (on pack v2)
- **"He's just spinning, clockwise... the turn doesn't end"**: a thrown skeleton touched down where `_on_ground` / `_wedged` found no floor; `_land` sent it on at (x/2, 30), it touched down again, ... The 6 s safety put it down without a land event (the view kept the tumble), next frame it had no floor and went up again: settle never got 0.45 s of calm. Fixed: four missed landings in a row (`land_miss`) or 10 s in the air put it down with `_rest()` (a land event; `pin` = `terrain.changes`, so it stays down until a blast changes the ground); settle hard cap 15 s (everything still moving is put to rest, traps go off); the view never tumbles a skeleton that is on the ground. `tools/test_death_stuck.gd`: a too-narrow shaft + a fuzz of 190+ blasts on all six maps (the v2 engine hangs on Bell Tower, the fix settles all within 2.4 s).
- **"ALWAYS have the basic weapon selected, the bone launcher"**: every turn starts on the Bone Launcher (it used to keep the last crew's weapon).
- **"Just after the computer fires, I can control their skeleton"**: `_human_turn()` asked `is_cpu_turn()`, which is only true while the computer aims, not in its retreat; now it checks the crew's `cpu`.

## M4 (2026-12-15, building)
- **Music** (owner rule: shared `Music` autoload only): `_music("calm")` on the menus, `_music("lively")` when a battle starts; genre `gothic` first, the library falls back to any track of that pace. Fixed index 0 (online resyncs call `_match_ready` again: same index = no-op).
- **Crates** (`death_engine.gd` M4 block): after each turn, 4 in 10 chance (fewer than 3 lying about) a crate drifts down at 90 px/s under a bat-wing parachute over a column with dry ground. Green cross = +25 health (no cap), gold skull = +1 of a limited weapon the match has unlocked. Any skeleton touching it takes it (also the other crew's, also mid-flight). A blast breaks crates; a weapon crate goes off (r 34, 26 damage). Settle waits for falling crates. Saved in `to_dict` (`crates`, `crates_on`); `opts.crates = false` turns them off. The computer walks to a landed crate within ~70 px first (Easy only when under 60 health). Test: `tools/test_death_crates.gd`.

- **Mission goals** (engine `goal`, opts `goal`, always for side 0): `protect` (the first skeleton of your crew is renamed, e.g. Bellkeeper, wears a gold bell; it falls = you lose), `limit` N (not won by the end of your Nth turn = you lose), `survive` N (standing at the end of your Nth turn = you win). `goal.used` counts your turns begun; checked in `_resolve` after deaths (`_goal_over`). HUD line under the crew name (`_goal_line`, counts the turn in progress). Saved. Missions 13 The Bellkeeper (protect), 14 Before the Tide (limit 8), 15 Hold the Hill (survive 6 against two 150-health Hard crews): 15 missions, 45 stars. Tests: `tools/test_death_goals.gd`; `test_death.gd -- missions=13-15` plays only those.

- **⚙ Options** gained Turn time (30 / 45 / 60 s, engine `turn_time`, saved with the match) and Crates (On / Off). Every battle takes them through `_match_opts()` (a mission's own opts on top); online, the host's go to everyone inside the match state. Prefs file keys `turn`, `crates`.
- **Online quick messages** (💬 top right, online only): Nice shot! / Oops! / Ha ha! / Good game, sent as a key with `send_event("emote")`, shown with the sender's name over their skeleton (banner when they have none left); one per 3 s. No typing, no chat (manifest content note: names only).

## Flagship menu pass (2026-12-15, after pack v3; not published yet)
Tier flagship (games/death/MENU_MAP.md). A BATTLE door (Easy / Normal / Hard, or 2 Players on apps without
online tables) opens **MAP**: the six maps one at a time, as the game draws them (pictures
`games/death/maps/thumbs/<id>.webp`, rendered by `tools/death_map_thumbs.gd` with a window, re-run after
changing a map, then any Godot import), swipe / ◀ ▶ / tap a neighbour, card 0 = any map, START. The choice is
remembered (`death_prefs.json` "map") and used by PLAY, SAME PHONE (straight in, N6) and online tables; the map
row left ⚙ Options. The kit's cards sit on the owner's picture: Options / How to Play dimmed with the skeleton
on the right, Records zoomed into the picture's lower right (legs in the smoke). Review: 2 rounds, all 9
screens pass; nits left: the FRIENDS slide shares BATTLE's backdrop, "HOW TO PLAY" is 3 words (kit title),
Records' picture is dark.

## After pack v4 (2026-12-15, not published)
- Two new maps, Ghost Ship and Catacombs (map maker section above); engine `MAPS` has 8. Pictures by `tools/death_map_thumbs.gd` (run Godot itself with a window: `hub.run_godot` adds `--headless` and the pictures come out empty). Re-rendering changes the old six pictures' bytes (crews stand elsewhere): keep the old ones unless a map changed.
- Review nits fixed: FRIENDS has its own backdrop (`Art._field`: the Twin Crypts picture filling the screen); Records' picture brighter (0.52 instead of 0.38).

## Fossil skulls (owner 2026-12-15, after pack v5; LIVE pack v6)
- "limit the underground fossils to 2 per map": `death_maps.py` `bones()` now lays exactly two fossils (person / beast / fish, no ammonites: they have no skull), one in each half, the skull always kept (a broken-off fossil is cut at the other end), in earth, 60-260 px under the ground and above the sea. Stray bones stay. The ground masks are unchanged (only bone colour moved), so spawn spots and missions are the same.
- "destroying the skull to the fossil can give a power up": the maker writes `games/death/maps/<id>.json` (`{"skulls": [[x, y, r], ...]}`); the engine loads them as `relics` (saved with the match; saves from before take them from the map minus blown-away ones). A blast (`explode`), a Rib Rifle hit or a Shovel bite reaching a skull (`r + 0.6 * skull r`) breaks it: the crew whose turn it is gets +2 (`RELIC_AMMO`) of an unlocked limited weapon, picked as `pool[(turn_no + skull index) % size]` (no rng: every phone online agrees), or +30 health for the skeleton playing when none is unlocked. Event `relic`: bone chips, a soul rising, the reward over the skeleton, a banner "X broke a fossil skull!". Intact skulls glow faintly purple. Test: `tools/test_death_relics.gd`.
- After v6: the computer goes for skulls. `death_ai.gd` `_relic_bonus()` adds 14 (Easy 7) to any imagined burst within a skull's reach: more than a near miss (≤ 5), less than a real blow, so with no foe in reach it breaks a skull it can reach instead of walking. It never digs for one. Test: part 5 of `test_death_relics.gd` (pit dug to a skull, foes far off, scarce weapons emptied).
- Missions 16-17 (after v6): **16 Grave Robbers** (Ghost Ship, 3 v 3 Normal, seed 1616) with the goal `{"k": "relics", "n": 2}`: break both fossil skulls (you win, banner "Both skulls are yours!"); once the foes have broken enough that you can't reach N (`relics_got() + relics_left() < n`) you lose ("They broke a fossil skull first!"); wiping them out still wins. Only skulls broken on your side's turn count (`goal.got`, saved). HUD: "Fossil skulls broken: x of 2". The foes go for the skulls too (the computer's skull bonus), so it is a race. **17 The Catacombs** (Catacombs, 4 v 3 Hard + 3 Hard, sea from turn 18), no goal. 17 missions / 51 stars; the badges for 15 missions / 45 stars keep their ids and thresholds, texts lose "all" (no new badge: 975 of the 1000-point cap). Tests: `test_death_goals.gd` (relics win / lose / save), `test_death.gd -- missions=16-17`.
- **Screenshot runs on a signed-in PC upload campaign progress** (CloudSave keeps the higher copy): never seed `death_campaign.json` before the game opens in a windowed run; `shot_death_m2.gd` stops the waiting push before it quits. 2026-12-15 a mission-16 shot run did upload 15 missions x 3 stars to the owner's account (SQL to clear it given to the owner).

## Campaign cemetery + menu haze (owner 2026-12-15, after pack v6)
- "the other 2 teams only attacked me ... NEVER attacked each other": campaign foe crews were all side 1 (allies). Now each foe crew is its own side (`death_campaign.gd` `team_cfg`, side 1 + k) and missions with two foe crews set opts `solo` (engine): when your side is out the match ends at once, won by the rival side with the most health left. Mission 9's brief rewritten (rivals). Test: `tools/test_death_rivals.gd`.
- CAMPAIGN screen = a cemetery at night (`death_carousel.gd` `GravePath`): far row (wrought iron fence, lamp posts glowing, pines, crypts, tall stones; 55% parallax), low fog in two layers drifting slowly right, old stones / urns / crosses between plots, gravel path, each mission a plot (dirt mound + aged headstone with the number carved in its face and the stars under it; chains on locked ones; candles and a green glow at the next), the skull sits still on the next stone (owner: no bouncing). `STEP` 240. Falls back to the old drawn stones without the atlas.
- Art: `python tools/death_graves_bake.py` renders the Kenney Graveyard Kit (CC0, `D:/dev/3d/kenney/graveyard-kit`) in a throwaway project through an "aged" shader (weathered stone, near-black rusty iron, dark pine, old wood; grain, rain streaks, lichen, moss on tops and feet, dirt), then adds cracks, chipped edges, ivy and grass in Python and packs `games/death/cemetery/cemetery.png` (atlas, imported lossy 0.85) + `cemetery.json` (rect, foot, top, face box per sprite; the face = the patch whose view normal matches the stone's middle). `--keep <dir>` reuses a raw render.
- Menus: the thread's bouncing skull is gone (owner: "remove that ... add in that smokey haze fog that moves around"): every `bg_*` backdrop draws `_haze()` (8 soft blobs drifting along the lower half; weaker behind Records / Options cards).

## New Landing menu (owner 2026-12-15, after pack v7; not published)
- Landing: RESUME (saved battle) else CAMPAIGN as the big button; pills CAMPAIGN (only with a save) / QUICK GAME / CREATE GAME; 🏆 ⚙. Action map + budget exception in `games/death/MENU_MAP.md`.
- CAMPAIGN pop-up: CONTINUE / NEW / MISSIONS. Progress file gains `"run"` (the mission the run is on; NEW sets 0, a win moves it on, never back). Stars are kept on NEW (the cloud copy keeps the higher score anyway). `Campaign.continue_mission / new_run / advance_run`.
- QUICK GAME → HOW HARD? EASY / NORMAL / HARD / INSANE → `death_quick.gd` `make(level, rng, maps, names)`: the owner's crew counts (Easy 1v1 or you+ally vs 1-3; Normal vs 2-3 or ally vs 3-4; Hard vs 4-6 or ally vs 6; Insane vs 7-8), line-up random: each crew for itself / all on one side (your crew 4, theirs at 70-85 hp) / two packs (90 hp). Crew sizes shrink to keep ~18 skeletons. Fixed 45 s turns + crates. Modes `quick0..3`; stat "Wins (Insane)" (no tier badges). Test `tools/test_death_quick.gd`.
- CREATE GAME: crews (2-6) each with team A-D, Player / Computer Easy-Normal-Hard, size 1-4; Turn / Crates / Map (MAP slide, back to the form); START; ONLINE → FREE FOR ALL / TEAM UP / JOIN. Mode `custom`; the first Player's team is remapped to side 0; with 2+ Players it counts as a same-phone game. Prefs keys `quick`, `custom`.
- ⚙ Options has no DEATH rows any more (cfg `options` commented out). Engine: 9 crew names / skeleton name sets, 9 colours (view), slimmer HUD bars past 4 crews.
- Not built: Insane/9-crew battles not hand-played or phone-tested.
- After v8: online tables take the crew size from your Player crew in CREATE GAME (`_online_crew()`; turn time, crates, map were already CREATE GAME's). Off line, once no person's skeleton stands (your ally or rival computers still fighting) the battle runs at 3x with a banner (`_humans_alive()`, var `fast`). The computer does not plan to dig down to a fossil skull buried deeper than one blast reaches (blasts break skulls through the ground, and it aims at any within reach).

## CREATE GAME rules + online crews (owner 2026-12-15 after v9: "build the other factors and online crews, finish the game")
- RULES screen (CREATE GAME ▸ RULES ▸, `RulesGrid` in death_carousel.gd): eight tap-to-cycle buttons: Turn 30/45/60, Crates, Health 50/100/150/200, Wind Off/Normal/Strong, Sea rises turn 10/20/30/never, Fossil skulls On/Off, Weapons All/Basic (unlock 1: launcher, grenade, rifle, keg, hook, shove), Ammo Normal/Double. The form keeps Map + RULES ▸.
- Game: `rules` dict (prefs key `rules`), `_custom_opts()` / `_custom_unlock()`; each crew's `hp` = Health. Engine opts `wind` (0/1/2 → `wind_k` 0/1/1.8), `relics` false, `ammo` 2; team `hp0` (health bar full); all saved with the match (online guests get them in the state).
- ONLINE screen: HOST GAME (online_kind `custom`) / FREE FOR ALL / TEAM UP / JOIN. HOST GAME = the form's crews at a table of as many seats as Player crews (2-6): people take the Player crews in seat order (host first), an empty Player crew plays as a Normal computer; the host's rules go to everyone. Tests: `tools/test_death_rules.gd`, `test_death_online.gd` custom table.

## Doom and gloom: new maps, skies, fog, lights (2026-12-16, after pack v10; Heather's ideas via the owner)
- Six new maps (`tools/death_maps.py`, engine `MAPS` 8-13, always appended so saves / missions / tables keep their index): **Old Cemetery** (walled graveyard, angel, obelisks, ring crosses, open graves, mausoleum with stairs to a vault of coffins), **Witch's Hut** (bog a step above the sea with pools of sea, hut on stilts with a bent roof and steps up, green cauldron, twisted trees, root cellar), **Witch Doctor's Hut** (plateau, round stilt hut under a thatched cone, skull totems, bone fences, carved mask, fire pit, shrine cave), **Cathedral Ruins** (west front with rose window and pointed door, broken nave columns, two arches, fallen column, tower stump, crypt), **Castle Ruins** (keep with its corner blown away, curtain wall, gate tower, ditch of stakes, broken drawbridge, dungeon cells), **Sunken Temple** (stepped platform of columns, roof scrap, altar with a skull, fire bowls, column tops in the sea). Map-maker helpers: `lantern`, `torch`, `wall`, `crenels`, `pillar`, `gothic`/`arch`, `rose_window`, `obelisk`, `ring_cross`, `angel`, `open_grave`, `crooked_tree`, `cauldron`, `skull_totem`, `bone_fence`, `stairs` (rise 6 = the step-up). Old maps come out byte for byte the same; Lantern Cliffs' json gained its lantern lights. Thumbs: `death_map_thumbs.gd -- from=8` (night sky, no fog).
- **Lights**: `<map>.json` `"lights": [x, y, r, kind, anchor x, anchor y]` (lantern, window, fire, torch, candle, cauldron, rose). `death_view.gd` draws them additively (`glow`, z 3) while the ground at the anchor is solid: blow up the lantern and it goes out. The maker moves an anchor onto ground within 16 px or drops the light.
- **Sky** (engine `sky`, `SKIES` night / dusk / gloom; saved; old saves = night): asked (opts `sky`) or picked from `hash(rng.state, map)` without drawing from rng, so the battle is the same as before. `death_sky.gd` moods: night = moon crossing the sky over ~36 turns (`progress`), stars, 14 bats in three flocks (bat frames drawn into an Image at start); dusk = red sun sinking with cloud bars, a few stars and bats; gloom = grey overcast, pale sun, cloud banks drifting with the wind, lightning far off every 9-26 s (bolt + flash). A wolf howls far off on night battles every 70-140 s (`wolf/howl_lone`, -16 dB).
- **Fog** (engine `fog` 0 off / 1 light / 2 thick; saved): 10 / 18 soft banks hugging the ground and the sea, drifting with the wind (`fog_layer`, z 4, over the skeletons, under names); thick adds a veil over the field. Colour by sky.
- RULES screen now 10 buttons: + Sky (Random / Night / Dusk / Gloom), Fog (Light / Thick / Off). Quick Game: random sky, light fog.
- Campaign missions 18-23 on the new maps, each with its sky: 18 The Old Cemetery (night), 19 Witch's Brew (gloom, thick fog, sea from 16), 20 The Witch Doctor (dusk, two rival crews, break both fossil skulls), 21 Cathedral Ruins (dusk, protect the Abbot), 22 Castle Ruins (gloom, win within 10 turns), 23 The Sunken Temple (night, thick fog, sea from 14, two crews). 23 missions / 69 stars; no new badge (975 of 1000 points).
- Tests: `test_death_rules.gd` (sky / fog kept, saved, old saves, same seed same sky, sky doesn't move spawns, all skies turn up, every new map: 16 skeletons placed, none in the sea, two skulls, lights on ground), `test_death.gd -- missions=18-23`.

## Dec-2026 audit (2026-12-16, skill game-audit-dec-2026)
- Pass. Gap fixed: ⚙ Options → Controls → Button opacity (STANDARDS §19a; DEATH's buttons are its own, not the Pad): `ctl_opacity` (prefs), `_add_controls_options` / `_apply_opacity` (◀ ▶ ⤴ ▲ ▼ 🔥, weapon, fuse, tilt, 💬, power bar; ⏸ min 40 %). The older `_add_options` (match settings) stays unused, as the owner moved those to CREATE GAME.
- Checked: navigation and Landing (flagship carousel on the owner's picture), pause / save / resume, cloud progress, helps (❤ Patch up), music (Music autoload) + library sounds, footer (min_age 7, added 2026-12-14), PC window 1540x720, text 1.4 (contact sheet), EN/ES. No Skull mode by owner decision. Open: the age rating 7 waits for the owner's OK (manifest note); real-phone online play untested.

## Owner playtest 2026-12-16 (after pack v11)
- CAMPAIGN pop-up on the Landing drew over the Landing menu: now the Landing's buttons hide while it is open and the pop-up sits in their column (`_menu_shown`, `menu_col`); the dim is lighter (0.35).
- Skeletons started in sealed caves (mission 1 right, mission 2 bottom left; nothing but rockets to get out): `spawn_spots()` takes spots under the open sky first (`_open_sky`: nothing solid straight up to the top of the map, x and x ± 6); covered spots (caves, galleries, under overhangs) only after 2000 tries without enough sky spots. Every spawn on every map moves (seeds give new line-ups). Mission 17's brief no longer says the crews hide in the galleries.
- Mission card: no box any more (mission 2's ran off the bottom): black words straight over the map on a soft white radial fog (`intro_fog`), new weapons side by side, "▶ Fight! / Tap to start"; tap anywhere, Space or Enter; shrinks to fit a short screen (`_layout_intro`).
- Walking "shake": the engine moves whole pixels (44 px/s ≈ 0.7 px a frame), so on frames without a pixel the idle pose flashed between walk frames; the view holds the stride 0.15 s (`walk_hold`), keeps it through small step-downs (< 0.2 s in the air) and skips the land clip for a soft landing mid-walk.
- Easy aim arc: dotted flight path (`engine.aim_path`, view `_draw_arc_dots`, disc texture) for launcher / grenades / seeker, while aiming, when every enemy computer crew is Easy (campaign 1-2, QUICK GAME Easy, CREATE GAME with Easy foes); never online. It shows the charging power, the PC slider's, or the last shot's (0.6 at first).
- Rib Rifle point blank: hits count against the whole body (`_body_dist`: a stroke 4-20 px over the feet, radius 8.5) and the line starts at the shooter's middle, so a skeleton touching the muzzle is hit.
- Mission 4 (Ossuary Steps) easier: foes 75 health (was 100).

## Not built yet (after M4 so far)
Phone testing (online between real phones above all).

## Upright Landing (owner 2026-12-30, "Fix the Landings")
A narrow PC window (phones are locked sideways): the painted title across the top (`_red_only`: only its red letters), the skeleton under it (`Art.landing_rect`), the menu across the bottom. Sideways nothing changed.
