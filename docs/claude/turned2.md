# Turned (id `turned2`, title "Turned", 3D gothic vampire story, landscape)

Owner 2026-12-25: "Create a 2nd game, in 3D. copy the story line, and quests. create a 3d immersive world. PUSH IT TO GODOT'S LIMITS."
The old flat game keeps id `turned` and is now called **"TURNED 2D"** (ids, saves, packs never renamed). Same story, word for word:
`docs/turned/story_bible.md` + `docs/turned/DECISIONS.md` rule both up to the house in the vines. The player is a young woman, "you", never named.
From there on this game goes its own way into a full open world (owner 2026-12-26): `docs/turned/HANDOFF_STORY_GROWTH.md` (build only what is tagged SIR or
BUILT; ask before SUGGESTION or OPEN), `docs/turned2/PHASE1_SCRIPT.md` (the approved words, scenes 7 to 12), `docs/turned2/PHASE2_SCRIPT.md` (scenes 13 to 16, both roads),
`docs/turned2/PHASE3_SCRIPT.md` (17 to 19, both roads) and `docs/turned2/CITY_SCRIPT.md` (errands and finds; both 2026-12-28, not yet approved by the owner), `docs/turned2/DECISIONS.md` (P1-n, P2-n, P3-n).
**Everything has to look like an old Victorian city** (owner). The story now stops after the question under the clock (fight) or after "we accept" (embrace); after that she walks the city freely (`act2.roams()`, chapters `roam` / `roam_fed`). `Vellmoor` is still a placeholder town name.
In development (`"category": "dev"`, testers only), and so is the 2D game (owner 2026-12-26). Nothing of it is in the app: pack only (`min_build` none).

## Files (`scripts/games/turned2/`)
- `turned2_game.gd`: the shell. Landing kit config, options, reads the surface pictures on a thread, makes the stage (SubViewport + HUD +
  card view + Pad), starts / resumes / drops the world. `review_*()` = the menu pictures (`tools/box_steps.json`).
- `turned2_world.gd`: the story. Modes `prologue` / `play` / `closeup` (mirror) / `transition` / `dialogue` / `dying`; missions, golden markers,
  the follower, the witness, the shopkeeper on the road, triggers, saves. Ported beat by beat from `turned_world.gd` (same flags, same
  dialogue file). `jump_to(chapter)` (`bedroom street home harbor storeroom road priest list garlic park greenhouse`, then `midnight church name` on the one road and `walk_home noon visit lesson` on the other; F6 in debug builds, Shift+F6 = backwards) starts as if all before had been played.
- `turned2_act2.gd` (`world.act2`): the story from the vine house on: who stands where (`people`), what a thing does (`interact`, `hidden`), where the
  light hangs (`ways`), scenes on arrival (`ready`), pictures of their own (`SHOTS` / `_picture`), and the `stage:<name>` effects of the dialogue file
  (`stage`). Every stage works at once and twice: Resume in the middle of a scene finds the way from its first line to the saved one and plays the stages
  again (`replay`). New scenes: words in the script file, `tools/turned2_script.py`, nodes in `turned2_dialogues.json`, stages here.
- `turned2_gaze.gd` (mode `gaze`): the wounded man through her eyes. The view slides to the blood (`gaze.*` in the tuning file), the player pulls it back;
  a line counts only while she looks at his face (`heard_1`..`heard_9`), `desire` 1 = `hunter_feed`, all heard + A = `hunter_fight`. `engine.path` is set once.
- `turned2_act3.gd` (extends act2, is what `world.act2` really holds): phase 2, both roads after the greenhouse. `_due()` = the scene whose moment has come (it waits while a thought
  is being said), `watched()` / `_square()` = the lamplighter who hears and sees, `_noon()` = the Blood that goes down in the sun, `known_letters()` = the name L I L I T H put together in any order.
- `turned2_act4.gd` (extends act3, is what `world.act2` really holds now): phase 3. Fight: `monday dawn tuesday roam`; embrace: `fourth trail accept roam_fed` (chapters). The dose (`engine.take_dose`, `dose_due()`:
  a fresh one stops the sun, an old one lets it burn again), the fourth vampire (`_put_hurt`, silver on his spine bone `_silver_in`, `_empty` = his clothes sink down with nobody in them), pictures `SHOTS4`, who is not drawn in them `HIDES4`.
- `turned2_city.gd` (`world.act2.city`): the living city. Who is on the market and when (`FOLK`, `FOLK_MORE` from Medium up), the five errands (`engine.quest(id)`: "" / go / then / done), 12 pressed flowers, 8 cuttings,
  7 cats (`engine.found`), the cab to the harbor, the bed (sleep till evening or morning), Duke the dog, pigeons, the organ. `points()` = the silver marks on the compass; with nothing begun it shows the nearest person who has an errand.
- `turned2_market.gd`: the Market Quarter behind the passage (square, hall, clock tower, theatre, shops, quay and canal), built from the same kit as her street; `in_view(group, camera)` hides what cannot be seen from the
  other side of the bend: **check it after moving anything there** (once the whole market vanished near the grain shop). The people come one by one while she walks through the passage.
- `turned2_feed.gd` (mode `feed`): the look-away struggle turned round. The view is pulled to his neck (`feed.*` in the tuning file); kept away for `hold_s` = `fed_lives`, `too_late_s` over = `fed_dies`.
- **The folk** (owner 2026-12-28: homes, hours, walks for everybody; runs only when she roams, `act4.roams()`). `turned2_folk_data.gd` = the register: `PEOPLE` (140: figure, dye, home, stops by hour on workdays `w`, Sundays `s`,
  every other day `o`, sleep `z`, `shop`, `road`, `bite`), `HOMES` (75 front doors -> floor plan), `PLACES` (chairs), `ROOMS` (rooms with opening hours), `POSTS`. `turned2_folk.gd` = the engine: `state(pid)` says from the clock alone what
  somebody does (at / way / home), so nothing has to be simulated; the nearest `CROWD` get a figure and walk the way (`games/turned2/ways.json`, made by `tools/turned2_ways.gd`, headless, about 40 s:
  **run it again after changing a stop, a door or anything solid**). Day 1 = Friday, 3 = Sunday; an hour lasts a minute. Whoever a scene needs is `_pinned`. `_closing()` shows her out when the house goes to bed or the wrong people come home.
- `turned2_bite.gd` (embrace, roaming): feeding on whoever has `"bite"` in the register (63 adults, never a child, nobody the story knows). From behind, unheard, or asleep at home; `verb()` = "feed" / "feed_seen". Witness -> `engine.wanted` for a day,
  constables look for her and run; caught = the bed she slept in last (`engine.shelter`), less Blood, hours gone. Dead = `dead:<pid>` holds the hour it happened; after `bite.back_h` (72 h) `turned2_folk.gd _returns()` lets them live again and they say one thing about it (`back:<pid>`). The Blood falls about half a bar a day (`bite.blood_per_hour`). Numbers: `bite.*` in the tuning file.
- `turned2_beasts.gd`: strays and dogs with their people, cats on their way (shaped in code, `_loft`), rats after dark (`RATS` = strips along walls, tested free). Fight road: dogs can be stroked. Embrace: dogs growl, cats run, a rat gives a little Blood.
- **Who may be fed on is written over their heads** (`turned2_marks.gd`, embrace, roaming): red drop = `"bite"`, hollow drop = bitten in the last three days, gold star = everybody else. Small flat meshes in the world, so walls hide them.
- `turned2_shelters.gd` (+ `turned2_shelter_rooms.gd`): five beds for the day on that road, each good for something (table at the top of the file; numbers `shelter.*`). `engine.shelter` = where she comes to after the sun or a constable, `engine.rest` = what the last bed does for her and until when.
- `turned2_hatches.gd`: twelve iron lids and their ladders (`ALL`: place, lid, ladder). `turned2_sewer.gd`: the sewer under all quarters, **in the same metres as the city**; `area.under` = it has a roof and is a street all the same (people walk, feeding as out of doors; `bite._room()`).
- `turned2_plans.gd`: which script builds which place, and the lists `CITY`, `TOWN`, `OUTDOOR`. The game, the ways, the light and the reach tool all ask here: **a new place is entered here first.**
- `turned2_hill.gd` (Cathedral Hill), `turned2_rail.gd` (station, gasworks, Cinder Row): the two quarters of pack 6.
- `turned2_tunnels.gd`: the six covered ways between the four quarters (`street`, `works`, `hill`, `rail`: no loading; all share the same metres, `side(x, z)` says which one, `toward()` the shortest way; `turned2_map.py both()` has the same lines). `turned2_works.gd` builds it, `turned2_act4_rooms.gd` its eleven rooms.
- `turned2_map.gd` + `tools/turned2_map.py`: the map (drawn from the city's own plan: **redraw, then import, after moving houses**).
- `turned2_inset.gd`: pictures laid over a scene (the two drops under the microscope, the name card with its missing letters).
- **Hunger** (embrace only, `hunger.*`, `engine.draining`): no bar of its own, the Blood bar goes down at noon and stops at `low_frac`; the emptier, the more the sun hurts (`sun_dps`: nothing above half, 3 a second when empty).
- `turned2_act3_rooms.gd` (apothecary, church), the churchyard and the square by night: `turned2_town.gd`.
- `turned2_act2_rooms.gd` (priest_house, greenhouse), `turned2_glasshouse.gd` (its iron and glass, inside and in the park), the park: `_park()` in `turned2_town.gd`.
- `turned2_engine.gd`, `turned2_sun_clock.gd`, `turned2_dialogue.gd`, `turned2_save.gd` (`user://turned2_save.json`), `turned2_text.gd`,
  `turned2_scene_text.gd`, `turned2_cards.gd/json`, `turned2_dialogues.json`, `turned2_npcs.json`: rules and words, from the 2D game.
  Every number is in `turned2_tuning.json` (metres and seconds).
- **World building, all in code**: `turned2_mesh.gd` (batched builder: `use(surface, tint)`, `quad/box/wall/lathe/tube/sweep/prop`, `solid`;
  `sheet` = a smooth cloth or patch from a function; one mesh per material and 13 m cell, so a whole town is few draw calls), `turned2_kit.gd` (architecture and furniture: house fronts, shop
  fronts, windows, awnings, lamps, trees, pictures ...), `turned2_rooms.gd` (house, bar, cigar_shop, bakery), `turned2_town.gd` (street + square,
  harbor, night_road), `turned2_area.gd` (what a place is: spawns, things to use, triggers, spots, lamps, sun shade).
  A place is planned on a thread (`plan`), then `finish()` makes it on the main thread.
- `turned2_mats.gd`: shaders (surface array material, interior-mapped window glass, leaves, flame, water, cloth, skin, hair) and the picture file
  `surfaces.pak` (34 layers of 1024 px, two webp each; unpacked to `Texture2DArray` at 256 (phones on Low) / 512 (Medium, and PCs on Low) / 1024).
- `turned2_look.gd`: sky, sun, moon, fog, lamps (nearest N lit), rain, leaves, lightning, the screen lens (`LENS`: vignette, grain, hunger, throb, burn, eyelids).
- `turned2_person.gd` (a dressed skeleton: clips, look-at, reach, sway of skirts), `turned2_walker.gd` (a body that walks), `turned2_camera.gd` (over the
  shoulder / through her eyes, dialogue shots, the mirror), `turned2_extras.gd` (ambience, golden markers, the real mirror, held things).
- `turned2_hud.gd`, `turned2_journal.gd`, `turned2_card_view.gd` (cards in the game's own letters: title, book, slanted hand), `turned2_input.gd` (tn_* actions), `turned2_prefs.gd` (`user://turned2_prefs.json`).
- The end of what is written: the effect `to_be_continued` -> `_begin_ending()` (mode `ending`; picture: `act2.ending()`), "To be continued...", then play goes on at home. A story that ended after the greenhouse in
  pack v2 or v3 (missions `rest_of_list` / `home_fed`) goes on wherever it was saved.
- `turned2_carousel.gd` over `menu_carousel.gd`: the Landing (**the owner's painting `games/turned2/landing_bg.jpg`, the same as in TURNED 2D: never replace it, never draw over the neck or the
  moon**; I once put a 3D street there and he had it taken back, 2026-12-27) and "New story" (live 3D church tower). Map: `games/turned2/MENU_MAP.md`.
- **The two long ways** (pack 7): `turned2_tunnels.gd LINKS` (`QUAY` church square - harbor, `WOODS` harbor - old road). Harbor and old road have metres of their own, so both places build the whole way and
  `turned2_world.gd _tick_links()` swaps them in the middle (`_change_quarter(id, by)` moves her, the camera and whoever walks with her by `link_shift`). Who may pass: `act2.link_open()`; the compass: `act2.gate()`. After moving either end: retrace the
  light of both places (`turned2_light.py`, boxes include the way), `turned2_ways.gd`, and the bot's `through()`.
- `turned2_music.gd`: which music plays where (moods of the shared Music library only; a track that is not on the phone = silence, never beeps).
- **Inventory** (`I`, the button, or a tab of the notebook): `world.use_item(id)`. **Outfits**: `turned2_clothes.gd ALL`, `engine.outfit` / `engine.coat_off` in the save, put on by `act2._wear()`.
- **The real mirror** (`extras.gd _mirror`): never let it draw a surface that shows the mirror's own picture (that was the coloured garbage). Pictures of it: `tools/turned2_glass.gd`.
- **Lying down**: `bed` / `bed_way` in the cloth and hair shaders (`BED` in `turned2_mats.gd`) press the skirt and the hair down; what is under the blanket is not drawn.

## Moving about (owner 2026-12-27)
- **She walks; she runs only while Run is held** (`tn_run`: Shift, pad X / LB / left stick pressed, the Run button on a phone). `_run_want()`; speeds `player.walk_speed`, `player.run_speed`.
- **The camera is the player's** (`turned2_camera.gd`): it never swings back by itself. Mouse, drag or right stick turn it in every mode, also in bed, in a dialogue and at the mirror
  (there `_peek` looks about from the shot's own place and is forgotten at the next cut). Wheel / two fingers / right stick pressed = nearer and further (`zoom`, kept while the app runs).
  After a scene it goes back to the view the player had, unless she was moved.
- **Her house is one place, `house`, with stairs she walks.** The ground floor lies at `Rooms.LOW` (-3.44 m); `area.low / lift / below(p) / same_floor(p, q)` know the floors, `Rooms.floor_height()` the
  The stairs are one metre wide and the bedroom door is one person wide: whoever stands there in free play locks her in. `act3._send(who, spot, through)` walks somebody away after a scene (`walker.goes`: he does not stop for her), `_off_the_stairs()` keeps the man from the bar in the hall.
  `after_scene(id)` gets the id from `world._dlg_id`: `dlg.scene_id` is already empty by then.
  steps, `area.seen_from()` hides the rooms of the other floor. A y in the house's code is counted from the floor of that storey (`a.lift`). Old saves with `house_down` are read as `house`.
  Fades are only left at front doors and where the story jumps. Through the bent rail of the park she steps in sight (mode `squeeze`, `turned2_act2.gd tick_squeeze`), the man after her.
- **Sunlight indoors**: a wall is one thin sheet, and right behind a thin sheet the sun leaves a bright line. `turned2_kit.gd shade()` hangs a second, unseen skin 9 cm behind every outer wall that only throws shadow
  (not in the traced light, so no retrace); `room()` notes the walls by itself. In a people shader make `NORMAL` one long before using it: on hair thinner than a pixel it comes out longer and the reflection turns into white dots.
  `//SOUND` in `turned2_mats.gd` does it for every people shader and also catches a normal that is zero (one such pixel becomes a white orb through the glow). **`cull_disabled` shaders: Godot has already
  turned `NORMAL` round on the back of a face**; turning it again lit every skirt from the wrong side up to pack v3.
- **On a PC the mouse is caught while she can move** (`turned2_hud.gd _tick_mouse`): moving it turns the view, left click = the sign, the wheel = nearer / further. Up to v4 it did nothing: the game's own
  Control (`turned2_game.gd`, filling the screen) stopped every mouse event before the HUD's `_unhandled_input`; it is `MOUSE_FILTER_PASS` now. **Nothing that stops the mouse may lie over the picture in play**
  (`tools/test_turned2_pad.gd` looks for it; without a window nothing lies under a mouse, so only that search shows the fault headless).
- **Shader texts are joined by looking for `"//AIR\n"`**: in a checkout where git wrote Windows line ends none was found and every lit shader and the sky dome failed to build. `Mats.shader()` and `_make_dome` take the `\r` out first.
- **Until flag `mirror` nothing but the mirror can be used** (`_nearest_interact`).
- **The compass** (`turned2_hud.gd _draw_compass`, as in Stonewater): a gold mark for every `world.goal_points()`: what the golden lights mark, else `_further()` (whom to ask, which door leads on).
  A goal on the other floor lies at the stairs, with a small arrow up or down. **A new mission or place needs its goal in `_way_ids()` or `_further()`**: the bot prints "NO GOAL on the compass" and
  the test fails when there is none.
- `player.who.touch_self("eyes" | "cheek" | "neck" | ...)`: her palm on her own face (`FACE_AND_NECK`: bone, place, where the palm and the fingers point). A plain `reach()` moves only the wrist.

## Light worked out in advance (2026-12-27)
The light of every place is traced on the PC and shipped (`games/turned2/light/<place>.bin`, about 5 MB in all): for a grid of points (0.16 to 0.6 m) how much
light comes from lamps and lit windows and how much from the sky, from which side, with shadows and what walls and floors throw back. So every lamp of a street
lights the street on every level, rooms have dark corners and warm pools, and no real lamp shines on walls on levels 0-1 (that is faster too).
- **After ANY change to a place's walls, furniture or lamps: `python tools/turned2_light.py <place>`** (`--quick` = few rays, a look in between; all twelve places in full
  about 30 minutes on one core). `tools/test_turned2.gd` fails when a place has other triangles or lamps than its light file ("was changed after its light was worked out").
- Parts: `turned2_light_dump.gd` (the shape of a place), `turned2_light.cs` (the ray tracer, built with Windows' own C# compiler), `turned2_light.py` (runs both and packs).
- In the game: `turned2_air.gd` reads the file on the planning thread, `turned2_look.gd set_light()` hands it to the materials (after `set_area`, before `set_lamps`),
  `_air_now()` says how strong lamps and sky are now, `set_time` sets `_sky_c` (outside: the sky's colour; inside: daylight through the windows) and `_base_c` (no corner is ink).
  Shaders: the `//AIR` line in `turned2_mats.gd` (`air()`, `facing()`, `glint()` = a narrow gleam, `shine()` = lamps mirrored in wet stone).
- Levels 0-1 ("whole"): all lamplight from the grid; `light()` in SURFACE is a cheap formula for sun, moon and flashes. Levels 2-3 (`#define REAL`): real lamps with sharp
  shadows, the grid adds bounce, sky and window light. What is lit by the grid is on layer `Air.LAYER`; real lamps leave that layer out on levels 0-1.
- **Lamplight is made less orange on purpose** (`lamp_k` and the `mix` in `air()`): light thrown back twice by a warm wall comes out pure orange, and faces with it.
- **High and Ultra outside**: real street lamps burn `REAL_OUT` times stronger and the grid's sky 0.62 times weaker by night, or the harbor is blue milk.
- **By day the sunny side of a street lights the shaded side** (`set_time`: `low`, `back`): the grid knows the sky and the lamps, not the sun (it moves), so without this the
  shade is brown soup, worst at 07:00, the first thing a player sees outdoors.
- **Cloth gives almost no mirror light back** (`CLOTH`, RADIANCE x 0.30): with it dark wool under a lamp is pale grey. What hangs (COLOR.r) gets its folds in the shader: the
  mesh has too few points for them.
- A new material that should stand in this light: put a `//AIR` line in it and write IRRADIANCE and RADIANCE as SKIN does. **A varying cannot be an `out` argument** in `vertex()`:
  Godot then drops the whole shader (people went white-flat); use locals and copy.

## The number on the Landing
A build for the owner says "v4 test 1" on the Landing's bottom line, a published pack "v4": `PACK` and `TRY` in `turned2_carousel.gd`. **First thing for the next build after a publish: `PACK` + 1, `TRY` = 1** (pack v7, one continuous city and the owner's list, is live since 2027-01-02: the next build is PACK 8 / TRY 1); every further build before publishing: `TRY` + 1. Forget it and a test build shows the live game's number.

## The lens on Low
The 3D picture is drawn at 0.42 to 0.70 of the screen and blown up; `LENS` `#define LOW` brings the edges back (`step_` = how large one drawn pixel is, set by
`turned2_game.gd _lens_step()`). All levels: light a little warm, shade a little cool.

## Simple versions for distance
Every piece `turned2_mesh.gd` makes writes itself three times: in full, `l1` (at most 1.6 cm wrong) and `l2` (6 cm); Godot picks by size on the screen. Two thirds of a street's
triangles were rounded edges under 3 cm. Props get theirs from `tools/turned2_prop_lods.gd` (run it after `turned2_props.py`). A new kind of piece must fill `p.l1` and `p.l2` too,
or it is gone from a few metres away.

**No Skull mode**: the game has one gothic look of its own (like Stonewater and Last Shift); a neon skin would mean painting every surface of the
town again. Owner to say if he wants one.

## Gamepad (owner 2026-12-28: "make sure turned is going to work with the gamepad")
The shared Pad (`docs/claude/pad.md`) reads the controller; `turned2_hud.gd use_pad` says what its buttons are. Left stick / D-pad walk and choose an answer, right stick
looks (pressed in: nearer / further), A = the sign, B sneak (closes a card), X / LB / left stick pressed in = run, Y map, View notebook, Start pause. In the notebook LB / RB
change the pages, left / right turn a leaf, up / down pick one of her things (gold frame) and A opens it, over the map the sticks move and zoom it, B closes (`turned2_journal.gd button`, `_sticks`).
- **A part of the Pad that is hidden on the screen takes nothing from the gamepad either**: Y goes to the id `map` by `joy_map`, not to the hidden `y`.
- While a gamepad plays, the Pad stays "visible" (it draws nothing) in the notebook and before the mirror, else the app's pointer takes over there and B opens the pause menu.
- `swallow_held()`: the button that closed the pause menu does not also sneak. `_back_down` in `_on_pad_button`: app 0.53.0 closed the pause menu again while Start was held (fixed in the app, `docs/NEXT_APP_RELEASE.md`).
- `_input`: a key, a click or 40 px of the mouse and the game is back on keyboard and mouse; the arrow is hidden while a gamepad plays. The corner shows Start / View / Y instead of Esc / Tab / M.
- Test: `tools/test_turned2_pad.gd` (faked Xbox controller from PLAY to every scene with its own way of playing, 87 checks). Not tried with a real controller by me; no vibration.

## Picture quality (Options > Picture)
Auto picks by the graphics chip (`turned2_look.gd auto_level`). 0 Low (weak chips and phones: 0.58-0.70 render scale, no real lamps on walls, no Godot glow: `LENS` `#define LOW` has a small one, flames get a painted halo), 1 Medium, 2 High (PC renderer: SSAO, SSIL, volumetric fog,
SSR, TAA), 3 Ultra (SSIL, FSR2, contact shadows, skin light). MSAA is never used on Adreno.
- **No SDFGI**: tried on Ultra (2026-12-25, UHD 600): all ambient light went black and only the sky's shine stayed, with every option. Look at a picture
  before switching it on again.
- **Volumetric fog at night** (levels 2-3) is lit by the lamps only: ambient inject 0.02, `mist` x 0.42, and the light that goes with her
  (`fill`) lights no fog. With more, the harbor and the road turn to blue milk.
- **Cloth charts**: a triangle over the back seam wraps the way that reaches less far past the chart's edge (`turned2_people.py shell`); the other way it
  picks up the blouse beside it on the sheet (a light slit in the coat).
- **Auto also holds the speed** (`turned2_game.gd _watch_speed`): median of 24 frames over 38 ms = the 3D picture is drawn smaller (down to 0.42 / 0.55 / 0.60),
  under 21 ms = larger again. A level the player picked by hand is left alone.
- **The sky** (levels 0-1): what you see is a dome mesh with moving clouds; the `Sky` that lights the place only follows the hour (`_sky_key`). A `Sky` whose
  values change every frame makes Godot redo its light on everything (the Beached lesson). The dome must stay opaque (no `depth_draw_never`: it would be
  drawn after the lamp halos and hide them).
- **Speed**: `tools/turned2_perf.gd -- 0` prints frames a second, script and graphics-chip time, triangles and video memory per place; `-- 0 why home` switches one
  thing off at a time. Scripts cost 3-5 ms; the rest is light per pixel. Owner's PC (UHD 600, 1280x720, busy) on level 0, 2026-12-25: bedroom 12,
  street 16, home 16, harbor 18, night road 14 frames a second at 0.42 scale (before the dome, the lamp choice and the cheap glow: 7-11); Stonewater runs 9-13 there.
  2026-12-27, same PC: street 13, park 14, greenhouse 17, old man's room 18.
  2026-12-27 after the graphics pass (traced light, repainted stone), same PC with nothing else running (Landing 240 frames a second): street 26 (at 0.53 scale),
  home 25, harbor 29, night road 22, greenhouse 22. With another game running beside it (Landing 127, as in the older numbers): 12, 17, 17, 13, 14. **Read the
  Landing's number first**: it says how busy the PC was, and only runs with the same Landing number can be compared.
  v4 (2026-12-27 evening): measured in turns with v3 inside the same PC build (the live pack laid over it), street and harbor are equal within the noise; the compass costs about 1.5 ms a frame
  (its frame of rails and knobs is redrawn with the moving part: draw it once on a Control of its own if script time ever matters). The Landing is a painting now, so its number no longer compares with v3's.
  v4 test 2 (2026-12-28, two other sessions busy beside it): at the fixed size 0.42 (`-- 0 "why:as it is" street`) 75-90 ms a frame, v3 93-115; church and apothecary cost what the street costs.
  **Without `why` the number depends on how far the automatic size has come in the 4 seconds** (0.58 or 0.46): compare only equal sizes. `_watch_speed` now steps down after 0.9 s instead of 24 frames.
- **Marks on a body go on the skin picture (UV), never on a point in space**: Godot bends the body before the shader runs, so `VERTEX` is already posed and a
  mark placed at a resting point slides off as soon as she breathes (the bite marks were invisible for that reason). To follow a point of the body from code:
  `person.on_body(bone, resting_point)`; the mirror close-up aims at her marks with it on every frame (`_shot["aim"]`).

## Assets (`games/turned2/`), all remade by tools
`tools/turned2_textures.py` (surfaces, painted in numpy; layer "paintings" = cuts of the owner's Turned 2D paintings, for the frames on the walls),
`turned2_decals.py`, `turned2_list_card.py` (zoom card CD-08), `turned2_people.py` (Quaternius bodies dressed in clothes of 1900: `shell()` lifts the cloth off the body, `throat()` + `clip()` cut a clean
neckline, `ribbon()` sews collar or frill to the cut edge), `turned2_skins.py`, `turned2_props.py` (Fantasy Props MegaKit),
`turned2_anims.gd` (29 clips), `turned2_audio.py` (own loops), `turned2_still.gd` (the still behind "New story"). Needs the 3D library `D:/dev/3d`.

## Water mist
`extras.gd` `WATERS` / `MIST`: one to three flat sheets of moving noise over the canal and the harbor (1 on Low), thickest at first light, thin by day. Costs about a millisecond on the UHD 600.

## Tests
**Never on the player's real user folder**: it is signed in, and stats a bot earns go to the live server as awards (it happened once, 2026-12-25:
`turned2 | Clues found_1` on the owner's account). Set `APPDATA` to an empty folder holding `Godot/app_userdata/Voodoo`, as `hub.py boxes` does.
All the scripts below stop with REFUSED when they find `user://auth_session.json`.
- `tools/test_turned2.gd` (headless): tuning keys, the rules (same checks as `test_turned.gd`), every chapter starts / saves / resumes, Spanish for every line, the look-away scene with a slow, a good and an idle player. `old` = saves of v3 going on, `name` = the letters in any order, `noon` = the day after, `saved` = Resume in every phase 2 scene;
  `feed` = seen, too late, slow, arrows, the button. `-- base | first | second | gaze | resume | old | name | noon | saved | feed` = only these parts: run two side by side.
- `tools/test_turned2_city.gd` (headless): the city and phase 3. `-- errands | errands2 | finds | finds2 | map | roam | fight | embrace | resume3 | resume4`, two side by side, one to four minutes each.
  Whoever is looked for at their post may cost days: `_find` lets her take her dose then, or the sun burns her at the next long walk (looked like a bug in Duke's errand, 2026-12-28).
- **A pack inside the released app**: a script that preloads game files cannot mount the pack first. Make one flat script whose first line is `var _m := ProjectSettings.load_resource_pack(...)` and turn its `preload` into `load`; run it with `--main-pack <released .pck>`. Done for the bot (both roads) and the gamepad test before v4 went out.
- `tools/test_turned2_folk.gd` (headless): `-- register | town [place ...] | doors [door ...] | special | bite | beasts | lids | shelters`; the register part takes seconds and finds a changed hour that no longer fits.
- `tools/turned2_perf.gd -- 0 "why:as it is" "roam@street:market:23.0"` = speed at that place, door and hour. Market on Low, 0.42, PC busy (2026-12-28): 37-60 ms a frame, her street 31-54 in the same run.
- `tools/turned2_script.py --check`: the game shows exactly the approved words. Without `--check` it writes them from the script into `turned2_text.gd`.
- Spanish that has to differ from TURNED 2D (she is a woman here): `tools/i18n/es_games.json`, `{game id: {English: Spanish}}`.
- `tools/playthrough_turned2.gd`: a player bot, from waking to the end of either road through the real input paths. STUCK = a soft lock. `-- <out dir or -> <level> [chapter or -] [fight|feed|feed2]` (feed2 = she does not stop) in a window = pictures too; a fifth word (`feed,ending`) = only pictures with one of these in the name. Headless with `-` it is the quickest check of the whole story. Its clock runs faster than the
  bodies' animations, so a picture taken while somebody sits down or stands up can be framed wrong: check such a moment at normal speed before touching the camera.
- Words in play follow Options > Text size through `hud._fs()` (`_read_text_size`); after changing a line, answer or notebook entry look at it upright, in Spanish, at 1.4.
- `tools/reach_turned2.gd`: can everything (finds, lamps, the blood trail too) be reached on foot, from every spawn. `-- house harbor street` = only these; the street takes two minutes. The park is closed on purpose: `THROUGH` names the things that set her
  down on the other side (the bent rail). A new place goes into its list.
- `tools/turned2_play_shots.gd`: pictures of real play, HUD and all: `-- <out dir> <level> <scale, 0 = the game's own> [chapter[:turns] ...]`. Look at these, not only at the
  bench: the bench has no lens, no dusk and draws at full size. **After a look change compare with the live pack, same moments, several hours of the day, four directions**
  (run the script with the live `.pck` laid over the PC build by `ProjectSettings.load_resource_pack`): only side by side did the dull morning and the pale skirt show.
- **`python tools/look_turned2.py <name> [--level 0-3] area:<place>[:<shot numbers>][:day|:night]`**: the quick way to look at a place (starts `turned2_bench.gd` unseen and lays the pictures on one sheet).
- `tools/turned2_bench.gd`: pictures of places (`area:<id>:<shot numbers>`), people, props at a quality level.
- A test window needs `--rendering-method forward_plus --audio-driver Dummy` on this PC. `Prefs.test_level` >= 0 keeps tests off the player's choices.

## Spanish
New lines go into `tools/i18n/es.json`. `es_games.json` only overrides a line that is already there: a line that stands only in it never reaches the game (335 did, 2026-12-28; `hub.py check turned2` says so).

## Not built
Whether the bait is used, whether the man from the bar is turned, the Society's house; fights, hunters after her; whether a vampire needs to be asked in (open: she only enters a sleeping house that has let her in before). No helps, no cloud save (owner to decide, as for `turned`).

**Esc on a PC**: `turned2_world.gd key_event()` marks the key as used on the ROOT viewport (the world sits in a SubViewport), else the app's `Settings` turns the same press into "back" and closes the pause menu at once. Do not add `turned2` to `ESC_OWN_GAMES`: with the pause menu or the Landing up, `Settings` does the "back".
