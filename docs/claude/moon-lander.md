# Moon Lander (id `moon_lander`)

Two games in one. **Classic** (`moon_lander_engine.gd`, drawn in `moon_lander_game.gd`) stays as it is: owner 2026-12-29,
"the classic versions should stay as classic as possible" (STANDARDS §9.16). **RELOADED** is everything below.

| File | What |
|---|---|
| `moon_lander_reloaded.gd` | rules, flat and unseen: maps, missions, hull, abilities, dangers, `events`, `snapshot()` / `restore()` |
| `moon_lander_flight.gd` | the playing part: 3D viewport, modes, result, credits, Continue, saving, pad, sounds, options |
| `moon_lander_world.gd` + `_land.gd` `_models.gd` `_fx.gd` | the 3D view: ground and sky shaders, landers and bases built in code, smoke and sparks |
| `moon_lander_hud.gd` / `_result.gd` | readouts / result card |
| `moon_lander_progress.gd` | stars, credits, hangar, race times; CloudSave; `merge` = the better of two devices |
| `moon_lander_ships.gd` | four landers, six upgrades, seven paints, prices |
| `moon_lander_carousel.gd` | menus (`games/moon_lander/MENU_MAP.md`) |
| `moon_lander_reloaded_view.gd` | the old 2D look of RELOADED (until pack v19), no longer used |

- **Modes**: Campaign (8 worlds x 8 missions: land, collect, rescue, cargo, race, precision, fuel; three stars = landed, no damage,
  under par), Expedition (the old RELOADED: endless, 3 landers, score), Rescue (against the clock), Gate Race (8 tracks, medals),
  Daily Flight (same map for everyone that day). A mission two past the last one done is always open.
- **Abilities** come with the first missions (`UNLOCKS`): hover, boost, shield; one charge each, more with the Battery upgrade.
- **Money**: credits only from flying. Free tier: one Continue per 12 h (subscribers 5 a day), once a flight; a helped run sets no record.
  Gear 25% off and paints free for subscribers.
- The hub's leaderboard stays Classic's "Best score" (same lander for everyone); RELOADED scores are personal records.
- **Speed** (owner's Intel UHD 600): the sky is painted once into a picture; `World.best_quality()` 1 = no glow, no shadows, a lighter
  ground shader, 3D at 75%; `flight._adapt` lowers it to 50% when frames take too long. Glow alone was nearly half the frame.
- **Tests**: `tools/test_moon_lander.gd` (rules + a pilot that flies all 64 missions, races, dailies; `par` = without dangers, prints
  `PARS`), `tools/test_moon_lander_flow.gd` (the whole scene by calls), `tools/shot_moon_lander.gd` (pictures and frame cost),
  `tools/bake_moon_lander.gd` (menu pictures).
