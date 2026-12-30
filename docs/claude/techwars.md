# TechWars (id `techwars`, dev since 2026-12-30)

Owner's request: "make a game where youre inside a mechanical robotic armor. you fight against other robots in a post apocyliptic
world." First person inside a 4.6 m suit, landscape, everything built in code (no models, no texture files). 20 missions in five
places (4 each, the last a boss), Survival, Garage. Not published yet.

**Name**: two Steam games about robot wars already use it ("TechWars: Global Conflict", app 523740; "Techwars Online",
app 444180; found 2026-12-30). The public title should change before a release; id, files and save keys can stay.

## Files (`scripts/games/techwars/`)
| File | What |
|---|---|
| `techwars_data.gd` | every list and number: weapons, upgrades, paints, robots, places, missions, difficulty. `VERSION` = the build label on the loading screen: raise it with each build |
| `techwars_engine.gd` | the rules, no nodes. `step(dt)` returns events; world, sound and HUD only follow those |
| `techwars_map.gd` | the battlefield as boxes and tanks from a seed: rays, walls, way finding (flow field) |
| `techwars_progress.gd` | stars, scrap, what is bought. Scrap = earned minus the price of what is owned, so two phones merge without loss |
| `techwars_world.gd` | the 3D picture: builds in small steps (`build_step`), then `show_events` + `sync` |
| `techwars_look.gd` | all shaders (own light, no engine shadows on Low) and `Maker` (mesh builder) |
| `techwars_build.gd` | dresses the map's boxes as houses, containers, tanks, ice; `Plan` paints the ground |
| `techwars_robot.gd` | robots from parts that come off; kind "hero" = the player's suit; `arm_mesh` = cockpit arms |
| `techwars_fx.gd` | smoke, fire, tracers, rings, sparks in few draw calls |
| `techwars_hud.gd` | the visor; `Frame` is drawn once per size and only moved |
| `techwars_sound.gd` | guns, steps, jets, warnings worked out at load; the rest from the sound library |
| `techwars_carousel.gd`, `techwars_result.gd` | menus (`games/techwars/MENU_MAP.md`), end card |

## Good to know
- Parts change a robot: head off = shoots badly, right arm off = no gun, legs off = limps. Reactor on the back of big ones stuns.
- Touch: the right arm fires by itself while the cross is on a robot (Options). `Drags` lets the thumb on a gun button aim too.
- Without a touch screen the Pad stays active but unseen (it reads the gamepad).
- Load a font or picture inside `_draw()` only into a variable that stays: one let go right after drawing shows blocks / grey.
- Quality: `World.best_quality()` 0 / 1 / 2, `World.fine()` = how many pixels are drawn. On the owner's PC (Intel UHD 600, Low)
  35 pictures a second in a fight while other programs filled the processor.

## Tools
- `tools/techwars_quick.py map parts save money bot:0:4` logic tests; `bot:from:to[:level]` = a bot plays those missions.
- `tools/techwars_lab.py <out> q2,zone0,fight,...` pictures of the 3D world alone; `poster`, `cards` made the menu pictures.
- `tools/techwars_play.py <out> steps...` the real scene (steps of `tools/shot.gd` + `review_...`); `call:review_demo` plays itself.
All three run in small projects of their own under `D:/code/worktrees/`, silent, with an empty player folder, without the shared lock.

## Not built
Online, a second player, story scenes between missions, recorded voices, extra missions after the twentieth.
