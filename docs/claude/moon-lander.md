# Moon Lander (id `moon_lander`)

Two games in one. **Classic** (`moon_lander_engine.gd`, drawn in `moon_lander_game.gd`) stays as it is: owner 2026-12-29,
"the classic versions should stay as classic as possible" (STANDARDS §9.16). **RELOADED** is everything below.

| File | What |
|---|---|
| `moon_lander_reloaded.gd` | rules, flat and unseen: maps, missions, hull, abilities, dangers, `events`, `snapshot()` / `restore()` |
| `moon_lander_flight.gd` | the playing part: 3D viewport, modes, result, credits, Continue, saving, pad, sounds, options |
| `moon_lander_world.gd` + `_land.gd` `_models.gd` `_fx.gd` | the 3D view: ground mesh and sky, landers, bases, stones and landmarks built in code, smoke and sparks |
| `moon_lander_paint.gd` | how the worlds are painted (shared by the ground and the far mountains), shaders of ground, stones, far range |
| `moon_lander_hud.gd` / `_result.gd` | readouts / result card |
| `moon_lander_plate.gd` | the look of PLAY / START / NEXT / the hangar's button: the word on a landing pad, no box (owner 2026-12-30: no green PLAY; cfg `play_look` "own") |
| `moon_lander_progress.gd` | stars, credits, hangar, race times; CloudSave; `merge` = the better of two devices |
| `moon_lander_ships.gd` | four landers, six upgrades, seven paints, prices |
| `moon_lander_carousel.gd` | menus (`games/moon_lander/MENU_MAP.md`) |
| `moon_lander_reloaded_view.gd` | the old 2D look of RELOADED (until pack v19), no longer used |

- **Modes**: Campaign (8 worlds x 8 missions: land, collect, rescue, cargo, race, precision, fuel; three stars = landed, no damage,
  under par), Expedition (the old RELOADED: endless, 3 landers, score), Rescue (against the clock), Gate Race (8 tracks, medals),
  Daily Flight (same map for everyone that day). A mission two past the last one done is always open.
- **Abilities** (`UNLOCKS`): the shield from the start, hover and boost with the first missions; one charge each, more with the Battery upgrade.
- **First missions** (owner 2026-12-30, `easy()`): half as much fuel and hull again on 1-3, fading out by mission 9; 3 shields on 1-4, 2 on 5-8.
  Campaign only: Expedition, races and Daily keep their numbers, so records stay fair.
- **Meteors** never aim (`meteor_x`), and a pad or a spot with people gets half as many as open ground. Lightning (Storm Moon) still
  strikes near the lander.
- **Seeing the ground**: the camera moves the lander up to a quarter from the top and draws back while the ground below would leave the
  picture (`_place_camera`); past that the HUD's scope (`_below`) shows the ground under it, the pads, the way down and where it comes down.
  The small map keeps its proportions (`_mini`). Both are child nodes of the HUD drawn every 2nd / 3rd frame.
- **Testing panel**: F9, or 5 quick taps on the clock. Freeze, slow, fuel, hull, abilities, God, mission / world back and on, to the goal,
  win, crash. Any use marks the flights DEV until the menus: no stars, credits, records or badges.
- **Money**: credits only from flying. Free tier: one Continue per 12 h (subscribers 5 a day), once a flight; a helped run sets no record.
  Gear 25% off and paints free for subscribers.
- The hub's leaderboard stays Classic's "Best score" (same lander for everyone); RELOADED scores are personal records.
- **Ground** (2026-12-30): painted ONCE per map into one picture (rock, layers, sun, shadows, hollows: `Paint.BAKE`), then shown
  unlit with two looks at a grain texture. In 15 tiles, one a frame, what the flight starts over first: painting it in one go took
  over two seconds on the UHD 600, Windows reset the chip and the game died. Picture sizes must divide by `TILES` (else seams).
  Looks, colours, sun per world: `Land.LOOK`. Nothing standing on the ground casts a real shadow; pads and bases are painted in (`stand`).
- **Far mountains**: `games/moon_lander/art/far_0..7.webp`, made by `tools/bake_moon_lander_far.gd` with the same paint code
  (minutes per world on the UHD 600; run again when a world's colours change).
- **Landmarks**: `Models.landmark(world, kind)`, two per world; the light setting gets soft round shines (`_halo`) instead of bloom.
- **Metal**: `Models.HULL` (plates, seams, bolts, wear) and `FOIL` mirror the world's sky (`Models.sky`, set per map); suits stay plain.
- **Speed** (owner's Intel UHD 600): the sky is painted once into a picture; `World.best_quality()` 1 = no glow, no shadows, a lighter
  ground shader, 3D at 75%; `flight._adapt` lowers it to 50% when frames take too long. Glow alone was nearly half the frame.
- **Web renderer** (also very old phones): it shows a shader's colours as they come, without the linear step. Own shaders that count
  in linear light end with `if (OUTPUT_IS_SRGB) { ALBEDO = pow(ALBEDO, vec3(1.0 / 2.2)); }` and open their `source_color` values
  (else the sky goes black there). Look at every new shader once with `--rendering-method gl_compatibility`.
- **Tests**: `tools/test_moon_lander.gd` (rules + a pilot that flies all 64 missions, races, dailies; `par` = without dangers, prints
  `PARS`), `tools/test_moon_lander_flow.gd` (the whole scene by calls), `tools/shot_moon_lander.gd` (pictures and frame cost),
  `tools/bake_moon_lander.gd` (menu pictures).
