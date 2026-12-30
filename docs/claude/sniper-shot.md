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
| `sniper_shot_data.gd` | lists: 8 women, 6 rifles, 6 pieces of gear (5 levels), 6 outfits, the crate's chances (`CRATE`), 4 places, 12 rivals of the Ladder, quick duel numbers |
| `sniper_shot_engine.gd` | the rules, pure logic: cover (bricks, crates, barrels), `fire()`, turns, the computer's `best_hide` / `best_aim`, `state()` / `restore()` |
| `sniper_shot_world.gd` | 3D: both shores, cover, rubble, laser, coins, cameras (`cam_hide`, `cam_scope`, `cam_bullet`, `cam_hit`, `cam_face`) |
| `sniper_shot_land.gd` | the land and its shaders: sky with sun and clouds, water, shaped shores, far islands / peaks / buttes / city, stone, flat shadows, the black tube round the scope; `join()` puts still meshes that share a material into one |
| `sniper_shot_woman.gd` | one sniper: body, painted outfit, hair, worn items, rifle, poses, `ArmIK` (both hands on the rifle); shop outfits, gear that shows, the stumble (`hit(head, push)`, `reeling()`) |
| `sniper_shot_scenery.gd` | what makes a place alive, no rules: grass in the wind, bushes, pebbles, dust / pollen / snow in the air, birds (bats in Skull mode), butterflies, fireflies, a crab, a hare, tumbleweed, fish, rooftop clutter and neon; `scare` sends the animals off on a shot |
| `sniper_shot_game.gd` | turn flow (`phase`: banner, shoot, hide, fly, after, over), controls, computer's nerves, `Hud`, `ResultCard`, saving, online |
| `sniper_shot_carousel.gd` | menus and Shop on `menu_carousel.gd` (map: `games/sniper_shot/MENU_MAP.md`); `Show` = the live 3D picture |
| `sniper_shot_progress.gd` | coins, what is owned, Ladder, daily crate (`user://sniper_shot_progress.json`, CloudSave) |

Art tools: `tools/sniper_shot_art.py` (outfits painted from the rest pose + a thickness picture the shader pushes
out), `tools/sniper_shot_anims.gd` (12 clips), `tools/sniper_shot_textures.py`.

## Looks (2026-12-25)
- A look is the woman's dictionary plus `"outfit"` (id or "") and `"kit"` (gear levels): `Progress.look()` /
  `Progress.dressed(woman, outfit, kit)`. `Woman.key_of(look, rifle)` says when she must be rebuilt.
- Shop outfits (`Data.OUTFITS`): the body shader lays `o_<outfit>.webp` (colour + alpha) over `<woman>_skin.webp`
  with `o_<outfit>_t.png` as thickness; skirts, caps, halo, wings, horns, tail are small meshes on bones.
  All of it comes out of `python tools/sniper_shot_art.py --vanity`.
- Gear shows: vest plates and leg bands (hidden under an outfit unless `"kit_show"`, which the Shop sets), a longer
  scope, grip tape, bipod legs, a muzzle brake.
- Online a look travels with `"o"`; gear does not (`progress.look(false)`).

## Rules worth knowing
- `WALL_K` (engine, 0.58): of the bricks in a bullet's or barrel's reach only the nearest 58% break, about 30% fewer
  bricks a shot once the loose ones have fallen (owner 2026-12-25). Both phones of an online duel must run the same pack, or their walls differ.
- Recoil: `game.recoil()` = the rifle's damage / 25 (0.8 to 1.4), less 12% per Grips level. Scope gear: +8% zoom a level.
- A hit woman stumbles (`STAGGER_T` 1 s): pushed back along the bullet, slowed to 30% while `reeling()`.
- Mouse aim on a computer: the pointer is captured after the first plain mouse move on your turn (`_hold_mouse`);
  click fires, right-click / wheel zooms, Esc pauses. Options > Mouse aim switches it off.
- The crate (`Progress.open_crate(today, roll, pick)`): 75 coins 50%, 200 30%, 500 5%, 1000 1%, an outfit not yet
  owned 14% (all owned: `CRATE_SPARE` 500 coins). Outfits are free to wear for subscribers, won ones stay for good.
- A shot is a point on the cover plane, 1 m in front of the hider's line. `behind()` / `in_front()` go between the two.
- 100 health, head x2, limb x0.6, through a brick or crate x0.45; barrels up to 42 within 2.6 m. 18 s a turn, 12 rounds at most.
- The same cover, aim and body always give the same result: online both phones work a shot out themselves.
- Coins: won by playing, never sold. Subscribers: every woman and outfit, 25% off rifles and gear (in coins).

## Online
Shared `OnlineTable`, 2 players. Host names the duel `{r, arena, first}`; events `b` (hider), `a` (aim), `f` (shot, with
the body the shooter saw), `t` (time up), `hi` (looks). Everybody has the same health and rifle numbers.
A phone gone for 25 s loses. Coins on the ground and gear are off.

## Tests and pictures
- `tools/test_sniper_shot.gd` (rules + computer against computer), `tools/test_sniper_shot_play.gd` (whole duels through
  the real scene, win rate per rival), `tools/test_sniper_shot_online.gd` (two scenes, one duel).
- `tools/shot_sniper_shot.gd` opens any screen or moment (`review_*` in the game script); `tools/shot_sniper_shot_women.gd` the line-up.
- A plugged-in gamepad steers test windows too: the `SDL_*` variables in the test helper switch it off.
- Two quality levels (2026-12-29). Weak Intel graphics (`World.weak`): sun worked out per corner (`CHEAP_HEAD` in the land
  file), flat shadows laid on the ground by `FLAT_SHADOW`, 3D drawn at about `WEAK_PIXELS` pixels and sharpened with FSR.
  Everything else: lit normally with real shadows and glow. `HUB_FULL_3D=1` shows the second level on a weak PC: look at
  both after a change.
- Anything that moves or is freed later needs the meta `keep`, or `Land.join` melts it into the scenery.
- Textures need `mipmaps/generate=true` in their `.import`; the import cache only notices a changed picture, not a changed
  setting, so save the picture again too. `tools/sniper_shot_art.py` takes about five minutes (it paints at double size).

## Status
Pack v1 LIVE 2026-12-24, free for everyone (owner). Loads on apps from 0.49.2 (checked by mounting the pack on that
version's code). Not hand-played, not phone-tested when published. The hub tile and preview need the next app release.
Pack v3 LIVE 2026-12-29, graphics pass (owner: "fix the graphics"): new sky, water, shores, mountains, canyon and city,
stone walls, shadows on every device, slimmer women with real shoes and sharper clothes, texture mipmaps. Same speed on the
owner's Intel UHD 600 as before (31-47 fps at 1280x720). Not hand-played, not phone-tested.
