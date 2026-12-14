# DEATH (id `death`, turn-based skeleton artillery; dev category, landscape)

Owner, 2026-12-14: a game in the turn-based artillery genre (destructible ground, wind, teams, the sea kills), "great, or nothing". It must stay **its own game, not a copy** of any existing one: no worms, no other game's signature weapon names, maps, look or voice lines. Characters: **only the Quaternius pirate-kit skeleton** for now (zombies made from the recoloured pirate crew were shown and declined "for now"). Shoulder armour is recoloured per team.

## Milestones (owner OK'd the plan 2026-12-14)
- **M0 (built 2026-12-14, not published)**: pixel terrain, 2 pre-made maps, crews of 2-4 skeletons, wind, Bone Launcher / Skull Grenade / Powder Keg / Shove / Skip, vs Computer (Easy / Normal / Hard), 2 players on one phone, save at each turn start, sudden death (the sea rises 28 px a turn from turn 30), stock kit Landing (carousel Landing on the owner's picture since 2026-12-14).
- M1: full arsenal + rope, jetpack, teleport, girders. M2: campaign of pre-made maps, weapons unlocked mission by mission. M3: online (OnlineTable seats; humans + computer allies or foes on any side; host runs the computer players; each shot sent as aim + power + wind, the shooter's end state corrects drift). M4: designed carousel menus (flagship tier, menu-redesign skill), Skull mode (voodoo dolls: no model yet, owner's AI art), polish, phone pass.

## Files
| File | What |
|---|---|
| `scripts/games/death/death_engine.gd` | rules + physics, headless. Units (feet `pos`, body circle `UNIT_R` round `pos - (0, UNIT_C)`), walking with 6 px step-up, jump, fall damage over `SAFE_FALL`, drowning, projectiles (rocket / grenade / keg), `explode()`, turns (`intro` → `aim` → `retreat` → `settle` → next), wind per turn, `predict()` for the computer, `to_dict()` / `from_dict()` (terrain as base64 PNG). `step(dt)` returns events for the view |
| `death_terrain.gd` | the ground: RGBA8 `solid` (alpha = ground, red = material x 64: earth, stone, wood, bone) + `scorch`. `carve()` / `fill_circle()` use Image's native blit / blend with cached brushes (no per-pixel GDScript loop, except where stone survives a blast's outer ring). `spawn_spots()` |
| `death_ai.gd` | computer: tries a grid of angle x power x facing (+ grenades, + Shove when touching a foe) through `engine.predict`, scores the burst (foe damage, kills, near-water bonus, own side x1.6, itself x2.2), walks once toward the nearest foe when nothing scores; `think(budget_ms)` spreads the work over frames; aim error per level |
| `death_view.gd` | world drawing: terrain shader (moss crust on top of earth, stone blocks, wood grain, buried bones, scorch, dark rims), skeleton sprites + team tint shader, animation picking (no gliding: walk frames advance with distance; turn-around before walking back; tumbling when thrown), weapon in hand from the baked hand points, shots, effects, names / health, the sea |
| `death_sky.gd` | screen-space dusk sky, moon, stars, two parallax graveyard hill lines, mist |
| `death_carousel.gd` | the menus (carousel standard, `games/death/MENU_MAP.md`): the owner's Landing picture `games/death/landing_bg.webp` fitted to the height (narrow screens keep the skeleton side, wide ones fade the edges), the painted title re-laid as `TitleArt` (an AtlasTexture of the same picture, so `hub.py` measures it), the menu column in the empty smoke left of the skeleton under the title; HOW HARD? doors (1-3 skulls); footer |
| `death_game.gd` | the screen: HUD, touch + keyboard controls, camera (follows shot / thrown skeleton / active one; drag pans, pinch / wheel zooms), computer turn driver (think → face → aim → charge → fire), saves, results, kit Landing |
| `tools/death_bake.gd` + `tools/death_bake.py` | the sprite bake (below) |
| `tools/death_maps.py` | the map maker (below) |
| `tools/test_death.gd` | headless test: terrain carve, walking + turning, save round trip, 6 computer-vs-computer matches; prints the computer's think time |

## Skeleton sprites (baked, owner's option A)
`python tools/death_bake.py` loads `D:/dev/3d/quaternius/piratekit/glb/Characters_Skeleton.glb` in a throwaway Godot project (a window opens briefly), hides the dagger (`Weapon_Dagger` mesh), paints the armour texels (atlas (7,10) and (9,7), grey 129,122,127) key green, and photographs every frame with an orthographic camera, 10° down, three-quarter view (`FACE_RIGHT` = 58° yaw). Clips: idle, walk, jump, air, land, hit, death, cheer (Yes), shrug (No), wave, punch, duck, **turn** (58° → -58° through the front, so a skeleton turns to face the other way instead of moonwalking) and **aim_0..aim_7** (idle pose, weapon arm pointed at -60..80°). Python adds a 2 px dark outline and packs `games/death/sprites/skeleton.png` (16 columns of 128x128 cells, feet at (64,118)) + `skeleton.json` (clips, fps, hand and shoulder point per frame). Left-facing = the sprite flipped. The game's tint shader turns key-green pixels into the team colour.

## Maps (pre-made, no generator on the phone)
`python tools/death_maps.py [--preview --out <dir>]` draws each map in code (seeded noise + shapes: hills, caves, overhangs, tombstones, crosses, fences, dead trees, crypts, bridges, a rock spire, buried bones) into a 2048x1024 RGBA PNG (~20 KB). Water line 930 (`MAPS[].water` in the engine). Maps: Bone Hill, Twin Crypts.

## Owner art (2026-12-14)
Landing picture `games/death/landing_bg.webp` (source `reference/art/games/death_landing_src.jpg`, frame line cropped off) and hub tile / hero `media/hub/game_art/death/` (source `death_thumbnail_src.webp`); proofs `OWNER_GAME_ART.md` / `HUB_GAME_ART.md`. Owner: menu "on the left half of the background image, under the title". Screenshots of the Landing at any window size: `tools/shot_death_landing.gd` (run Godot with a window, not through `hub.run_godot`, which is headless).

## Rules worth knowing
- Turn 45 s; after firing, 3 s to retreat (Powder Keg 5 s); hurt on your own turn = turn over; the sea kills at once; dead skeletons stay as a bone heap (death clip's last frame).
- Stone keeps the outer 28% of a blast (rocks resist).
- Crew size and map: ⚙ Options (the carousel has no setup pickers), remembered in `user://death_prefs.json`.
- Saves: the engine state at the start of each turn (`snapshot`), written on pause / leave / app suspend; Resume replays that turn from its start.
- Helps: ❤ Patch up (+30 health, vs Computer only; refuses in 2-player games).

## Not built yet (M0)
Crates, mines, more weapons and tools, campaign, online, Skull mode, the flagship menu pass (M4; the Landing + HOW HARD? are on the carousel now), music track, phone testing.
