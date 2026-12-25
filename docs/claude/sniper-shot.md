# Deadly Divas (id `sniper_shot`, Action): two women, two shores, three shots each

Named "Deadly Divas" by the owner 2026-12-24 (working title "Sniper Shot": files and id keep it). His picture
(`reference/art/games/sniper_shot_landing_src.webp`) is the Landing, tile and preview; `tools/sniper_shot_title.py`
letters the name (he asked for that) and never crops or repaints it. Hub tile + preview are APK-side.

Owner, 2026-12-24: "a 1 versus 1 multiplayer game. You have 3 shots, then they have 3 shots at you... the wall and
the stuff around you starts being destroyed... until somebody dies", store laid out like the reference pictures,
"instead of men, let's do sexy women". Built as grown, fully dressed action heroines; keep them so.
"The Hunt" (`sniper_hold`, sniper against animals) is another game.

## Files (`scripts/games/sniper_shot/`)
| File | What |
|---|---|
| `sniper_shot_data.gd` | lists: 8 women, 6 rifles, 4 pieces of gear (5 levels), 4 places, 12 rivals of the Ladder, quick duel numbers |
| `sniper_shot_engine.gd` | the rules, pure logic: cover (bricks, crates, barrels), `fire()`, turns, the computer's `best_hide` / `best_aim`, `state()` / `restore()` |
| `sniper_shot_world.gd` | 3D: both shores, cover, rubble, laser, coins, cameras (`cam_hide`, `cam_scope`, `cam_bullet`, `cam_hit`, `cam_face`) |
| `sniper_shot_woman.gd` | one sniper: body, painted outfit, hair, worn items, rifle, poses, `ArmIK` (both hands on the rifle) |
| `sniper_shot_game.gd` | turn flow (`phase`: banner, shoot, hide, fly, after, over), controls, computer's nerves, `Hud`, `ResultCard`, saving, online |
| `sniper_shot_carousel.gd` | menus and Shop on `menu_carousel.gd` (map: `games/sniper_shot/MENU_MAP.md`); `Show` = the live 3D picture |
| `sniper_shot_progress.gd` | coins, what is owned, Ladder, daily crate (`user://sniper_shot_progress.json`, CloudSave) |

Art tools: `tools/sniper_shot_art.py` (outfits painted from the rest pose + a thickness picture the shader pushes
out), `tools/sniper_shot_anims.gd` (12 clips), `tools/sniper_shot_textures.py`.

## Rules worth knowing
- A shot is a point on the cover plane, 1 m in front of the hider's line. `behind()` / `in_front()` go between the two.
- 100 health, head x2, limb x0.6, through a brick or crate x0.45; barrels up to 42 within 2.6 m. 18 s a turn, 12 rounds at most.
- The same cover, aim and body always give the same result: online both phones work a shot out themselves.
- Coins: won by playing, never sold. Subscribers: every woman, 25% off rifles and gear (in coins).

## Online
Shared `OnlineTable`, 2 players. Host names the duel `{r, arena, first}`; events `b` (hider), `a` (aim), `f` (shot, with
the body the shooter saw), `t` (time up), `hi` (looks). Everybody has the same health and rifle numbers.
A phone gone for 25 s loses. Coins on the ground and gear are off.

## Tests and pictures
- `tools/test_sniper_shot.gd` (rules + computer against computer), `tools/test_sniper_shot_play.gd` (whole duels through
  the real scene, win rate per rival), `tools/test_sniper_shot_online.gd` (two scenes, one duel).
- `tools/shot_sniper_shot.gd` opens any screen or moment (`review_*` in the game script); `tools/shot_sniper_shot_women.gd` the line-up.
- A plugged-in gamepad steers test windows too: the `SDL_*` variables in the test helper switch it off.
- Weak Intel graphics (`World.weak`): no real shadows, a soft disc under each woman, 3D drawn at 0.6.

## Status
Pack v1 LIVE 2026-12-24, free for everyone (owner). Loads on apps from 0.49.2 (checked by mounting the pack on that
version's code). Not hand-played, not phone-tested when published. The hub tile and preview need the next app release.
