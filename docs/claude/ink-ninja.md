# Ink Ninja (id `ink_ninja`)

Side-scrolling ink-wash ninja game: `scripts/games/ink_ninja/` (engine = pure logic, game = drawing + input,
`ink_ninja_scenery.gd` = buildings/statues/bridges/traps drawing, `ink_ninja_dark.gdshader` = dusk/night wash).
Tests: `tools/test_ink_ninja.gd` (`godot --headless --script`), shots: `tools/shot_ink_ninja.gd`.

## Audit 2026-12-22 (pack v24, §19f)
- Kit cfg `records` + `pause: carousel` + `pause_plain` (box-free pause). Missions card = bare rows in the level's colour.
- `_ink_dialog(dialog)`: the app's `UI.build_dialog` card (game over, Hard locked) redone as ink paper: one inked main button, the rest bare ink text; the app's flat "See board" is restyled as it is added (`_on_dialog_child`).
- `review_*` methods + `tools/box_steps.json` steps for `hub.py boxes ink_ninja`; the intro film is not played under `--script`.
- Left: in the upright PC window (405x720) the chapter card's text overlaps its goal line (phones are locked to landscape, so only that window shows it).

## Round 12 (owner, 2026-11-17, pack v11)
- Pagodas bigger (`PAG_H0` 140, `PAG_DH` 136, `PAG_TAPER` 80, width 400); about half the regular ones (seed even) are
  open **gazebos** (posts, rail, hanging lantern; `open_sides` in `scenery.pagoda`). Statues drawn 1.4-1.6x; dragon plinth solid 154x126.
- Arch-bridge decks (`bridge_decks`) allow a 60 px step up (banks dip away from the deck, which used to wall you off at the first bridge). Not reproduced headless, not phone-tested.
- `test_ink_ninja.gd`: the lake test checks the lowest hp (a later heart may heal you); the random-bot "reaches the boss" check already failed before this round (65/72).

## Round 11 (owner playtest, 2026-11-16)
- **Length / space**: stages are 15x the old base (boss stages 3x); nothing stands in the last `END_CLEAR` (1500 px).
- **Pickups**: stars/bombs only drop once the hero can use them (`UNLOCK`: star + bomb stage 3); caps `MAX_STARS` 20,
  `MAX_BOMBS` 4; **hearts only from bamboo (33 %)** and torii (first pass, only if hurt). Scrolls no longer heal.
- **Bomb** has its own button (`s`, a 5th pad button via `Layouts.variant`; key B). Crouch + Star is a plain star again.
- **Air cuts**: swing while rising = up, while falling = plunge (2 dmg, bounces); push sideways for the old air slash.
- **Deep lakes + drawbridge** (stage 3+, `_plan_lakes`): `deadly` pool (breath 0.8 s, fast tick, slow, heavy); the raised
  bridge falls when a star hits the rope knot (a jump + throw: the sword cannot reach it). Replaces the old rope gates.
- **Spike boards** (stage 5+, `_plan_traps`): swing down on a 3.4 s beat (`TRAP_PERIOD`), kill foes and hurt the hero;
  3 blades are placed behind each so they run through it.
- **Foes enter water** (slower); 3.5 s in deep water (1.5 s in a deadly lake) drowns them.
- **Structures** (`_plan_structs`, drawn in `ink_ninja_scenery.gd`): houses (walk-in interior, climbable roof), pagodas
  (3 tiers of roofs, secret at the top), shrines, komainu, Hachiko (akita), dragon plinth; **ruin stages**
  (`RUINS_STAGES`): ruin walls/arches/pagodas, terracotta warriors. Roofs are engine solids listed in `roofs`.
  River bridges (`arch_bridges`) over narrow dry-banked pools. Secrets (`secrets`) = golden scrolls: +500, stat
  "Secrets found"; reaching a pagoda top = stat "Pagodas climbed" (two new achievements).
- **Night stages** (`NIGHT_STAGES`): `dim` 0.9 wash, hero swings a torch, dark `night_lanterns` are lit by a swing.
  By day the same shader dims the stage a little so lit checkpoint lanterns glow (warm hole).
- **Torii** are drawn in two halves (left behind the hero, right in front).
- **Boss hall**: each boss stage has a big pagoda behind the arena. The far palace on the horizon grows with progress.
- **Helps = automatic extra lives** (STANDARDS §17 exception). "Lives" on the HUD is the helps left.
- Less telling: no stage/chapter numbers on screen, How to Play = the controller layout only.
- Not built: the weekly-bridge variants (only one drawbridge type), interiors you enter through doors (houses are open
  at the front), real statues as solids beyond the dragon plinth, a distinct torch-only sword for non-night stages.

## Round 13 (owner, 2026-11-19)
- **Owner artwork** in `games/ink_ninja/art/` (cut from `D:/Dev/Minigame Art/ink ninja/artwork`: white made transparent,
  saturation 45 %, slightly warm, max 420 px). Drawn by `scenery.art(c, name, X, Y, h, k, flip)` (false when missing ->
  the drawn fallback). Komainu, dragon (plinth solid `DRAGON_PLINTH` 200x78, statue `DRAGON_H` 470) and shrine use it;
  new decor kinds `kitsune`, `jizo`, `lantern`, `bell`, `gate` (village pool) and `nio`, `ruin_house`, `ruin_stones` (ruins).
  New kinds change the stage layouts. The pagoda stays drawn (its roofs are climbable solids) with a stone base,
  bracket bands, railed balconies and a nine-ring spire; the drawn komainu/dragon were redrawn too (fallback only now).
- **Pickups**: `engine.scrolls` are drawn as gold koban coins (goal text "Collect %d gold coins"); secrets are jade
  magatama (pagoda one sits on the top roof beside the spire).
- **Less telling**: no "A secret!" / "You reached the top" text (sound + sparks only); the two secret badges say
  "Keep playing to find out." (`desc` in `ink_ninja_help.gd`).

## Round 14 (owner, 2026-11-20)
- **Phone zoom** (`_fit_field`): the field is scaled up to 1.4x as far as the screen still shows the whole
  arena width (`VIEW_W`); the cut height comes mostly off the sky and follows the hero up. `dark` is a child of the field.
- Pagodas a fainter brown; no red-tree hint text or "walk up" toast.
- Owner art sits on the ground (`scenery._bottom_pad` drops the picture's empty bottom rows, sinks 10 px). Komainu pair
  stands 230-320 apart (`STRUCT_W` 860). Decor lantern is 150 tall; checkpoint + night lanterns use the same picture
  (grey when unlit, glow when lit; drawn lantern is the fallback).
- `_prop`: each decor picture gets size 80-125 %, a contact shadow, a seed-picked mist veil, ground mist, and for a third
  a pine trunk in front.
- Pines: feathered dry-brush tiers (`_pine_span`), darker, plus a dark near row (`pines_near`).
- Not built: the intro video `D:/Dev/hub/ink ninja final1.mp4` (95 MB mp4; Godot plays only Ogg Theora).
- Test keys: **F9** jumps to the stage end (gate / boss), **F10** 1500 units ahead (keyboard only).
- Landscape touch screens zoom to 1.9x (like portrait), the boss arena eases out to fit; the field slides so the hero stays at 38 % of the visible width.

## Round 15 (owner, 2026-11-20)
- **No drawn statues left**: Akita uses `art/akita.png` when added, else the komainu picture; terracotta
  warriors use `art/warrior.png` (a row of three) when added, else the nio picture. Drawn versions stay as the last fallback.
  Image-gen prompts for those two, the bosses and the other statues: `docs/ink_ninja/art_prompts.md`.
- **Night stages back to back**: `NIGHT_STAGES` [17, 18, 19] (act 5, was 6/14/23); `engine.night_level()` 1 sunset
  (dim 0.5, red-orange shade, no stars), 2 dusk (0.75, purple), 3 pitch black (0.97). Stage 19 is also a ruins stage.
- Night lanterns keep 450 units from checkpoint lanterns; decor stone lanterns are skipped near checkpoints (`_near_checkpoint`).
- **Silver sword** from stage 21 (after the act-5 boss): `engine.sword()` x1.25 (`SILVER_MULT`), silver blade with a glint, tip "silver".
- **Stars on bosses** do 0.67 (`STAR_BOSS`); on foes still 1 (regular foes have 1 hp). Hp values are floats now.

## Round 16 (owner, 2026-11-20)
- **Art tool** `tools/ink_ninja_art.py` cuts `D:/Dev/Minigame Art/ink ninja/artwork/2` (paper -> alpha by un-blending
  from the paper colour). Statues -> `games/ink_ninja/art/` (akita, bonsai, dragon_rock / _coil / _snake, komainu2_l/_r,
  lion_a/_b, nio2, warrior / _b / _c; saturation 45 %). Boss poses -> `games/ink_ninja/art/boss/<boss>_<pose>.png`
  (8 poses: idle, wind, strike, cast, air, hit, stagger, dead; saturation 60 %; imported lossy WebP 0.82) and
  `<boss>_<pose>_hard.png`. Feet anchors / facing in the generated `ink_ninja_poses.gd`. The pose table (which picture
  is which pose, body boxes) is at the top of the tool; re-run it after new pictures, then `godot --import`.
- **Painted bosses** (`_draw_pose`, `_boss_pose` in the game): wind-up = the telegraph, strike = charge, air = leap,
  cast = fan (held 0.45 s after the shots, engine event `bossfan`), hit = flinch, stagger for 0.7 s each time a third
  of the health goes, dead = the body lies there and fades (`corpse`). Drawn `BOSS_H` 175 tall; `boss_box` grew to
  76 x 130 to match. The drawn bosses stay as the fallback.
- **Statues**: `STRUCT_ART` lists the pictures per kind; `_pick_art` picks a variant and never puts more than
  `MAX_SAME` (4) of one picture in a stage (tested). New kinds `lion`, `bonsai`, `dragon2` (no solid; the old `dragon`
  keeps its climbable plinth). Warriors stand as three different pictures.
- **Hard** opens once the story is beaten on Normal (or Hard): `user://ink_ninja_unlock.json`; the Landing shows
  "Hard 🔒" and a dialog until then. A Hard run already saved still resumes. Hard bosses use the `_hard` pictures
  (effects repainted in rainbow colour by the tool; the owner's 5hard / 6hard are the Calligrapher's and Lord Shu's
  cast poses) plus colour wisps, bursts on hit / fan / landing / defeat (`_hard_fx`) and colour orbs for their shots.
- **Swords**: silver from stage 21 (after boss 5) on Easy/Normal; **gold** in Hard from stage 13 (after boss 3),
  x1.33 (`GOLD_FROM`, `GOLD_MULT`, `engine.blade()`), tip "gold". Both leave a soft trail (`_blade_trail`, kept
  relative to the hero's feet, `TRAIL_T` 0.16 s, plain lines).
- Not built: per-boss move sets are still the four old ones; the rainbow colouring
  also tints weapons that stick out of the body box (spear and naginata tips).
- **Swing buffer** (owner: "A sticky / not responsive"): a Swing pressed while a cut is still playing (`SLASH_T`
  0.22 s) used to be dropped; now it is kept `SLASH_BUFFER` 0.25 s and fires when the cut ends (tested). The shared pad
  already lets go of every button when it hides (cutscenes) or the tree pauses.
- **Intro film** (`games/ink_ninja/intro.ogv`, 12 s, 720p Theora, 2.6 MB; owner's mp4 converted with
  `ffmpeg -vf scale=-2:720 -c:v libtheora -q:v 6 -c:a libvorbis -q:a 4`): plays every time the game opens (app or hub),
  over the Landing, before its music; tap or Skip ends it. Not replayed when the pause menu's 🏠 Home reloads the
  scene (`_exit_tree` stamps the tree meta `ink_ninja_left`; a reopen within 2 s counts as that reload). It runs with
  `PROCESS_MODE_ALWAYS` because the Landing pauses the tree (it froze on a black first frame).

## Solid sprites + PC key labels (owner playtest, 2026-11-20)
- New statues / boss poses were half see-through inside (the paper cut turned pale fur / stone into alpha).
  `tools/ink_ninja_art.py` `solid()` now fills the small gaps inside each silhouette (opaque, painting colour);
  big openings (under the bonsai table, smoke rings) and gaps crossing a boss's body box stay cut (`HOLE_MAX`).
  Anchors (`ink_ninja_poses.gd`) unchanged.
- "A won't swing after jump / crouch / run" on PC = Windows touchpad ignoring taps while typing (not the game).
  On a PC without a touchscreen the Pad buttons now show their key: Swing (J), Thrust (L), Star (K), Block (I), Bomb (B).

## Playtest fixes (owner, 2026-11-21)
- **Gate Warden** (act 1) on Normal: full health (17, was 12), charge 0.9x (was 0.8x), rest +0.15 s (was +0.5 s).
  The gentle first duel is Easy only now (`engine._gentle()`).
- **Tora** (act 2) on Normal: health and damage x0.75 (`BOSS_NERF`, `_nerf()`). Hearts are whole, so a boss
  blow goes through `_boss_hurt()`, which carries the fraction (`boss_owe`): 8 charges of 2 cost 12 hearts.
- Painted boss **hit tint** was a red multiply that read as his skin changing colour: now a short light flash.
- **Spike-board slams** shook the screen from anywhere on the stage (every 3.4 s from stage 5): only a board
  that is down within 300 units of the hero shakes it now, and less (3, was 5).
- **Coins / magatama** jittered while running: their bob/turn phase used the screen x; it uses the world x now.
- Test keys: **F7 / G / Caps Lock / F11** invincible on / off, **F5** full stars + bombs, **F6** full hearts (laptop F-keys may need Fn); invincible (`engine.god`, not saved; a fall puts you back at the lantern).

## Dip backdrop (owner photo, 2026-11-23)
- Where the land dips below the ground line (600) the backdrop ended in a straight line (fog bands and trunks stopped at 600).
  `_fog` now carries its mist on to the bottom of the field and `_trunks` draws each trunk on down past the ground line.
- Swing taps on a laptop touchpad that "sometimes" do nothing: the pad and the game's Swing queue + 0.25 s buffer were
  checked again and drop nothing they receive; Windows' touchpad tap delay (Settings > Touchpad > Taps > sensitivity)
  swallows the tap before the game sees it. A physical touchpad click or the J key always reaches the game.

## Standalone app + boss fixes (2026-12-23)
- Pack v25 LIVE in the hub 2026-12-23 with the boss fixes (pictures on their hit boxes, colour on every Hard boss pose). Hard test: `tools/test_ink_ninja_hard.gd` (bot, no test help, 24/24 won).
- Ink Ninja also ships as its own Play app (`com.viral.inkninja`; `docs/standalone/ink_ninja/PLAN.md`, STANDARDS §21).
- 2026-12-25 (b3): mission card (`_draw_card`) sizes itself to the story text (pictures: `tools/shot_ink_ninja_start.gd`); the badges are mirrored to Google Play in the standalone app (PLAN.md "Google Play achievements"). A new or renamed badge needs its row in `docs/standalone/ink_ninja/play_games/achievements.json` too (`tools/test_play_games.gd` fails without it).
  Game side: `_solo()`, `_solo_locked(stage)`, `_show_unlock()` (a kit card over the Landing), `_solo_options`
  (account section in ⚙ Options). Gates: the step to the next mission (`_after_pause`: back to the Landing with the
  card), Resume (`_load_saved_game`) and the Missions list (`_start_mission`). Free = `Config.SOLO` `free_levels` (4 = Act 1).
  In the hub all of it is off.
- **Boss picture beside the hit box (owner: "was that fixed?" It was not)**: `_draw_pose` mirrored a picture with a
  negative width but placed it as if Godot drew it leftwards; a boss facing away from his painted side stood 93-356
  units beside `boss_box` (all six bosses, all poses, Normal and Hard). Now `feet.x - (width - ax) * s`. Six poses
  that stood 21-34 units behind the box got `ANCHOR_FIX` entries (warden strike / hit / stagger, calligrapher
  wind / stagger / dead).
- **Hard colour**: 37 of the 48 poses have a `_hard` picture; the other 11 (warden idle / wind / hit / stagger,
  tora idle / wind / cast / air / hit / stagger, shu idle: the paintings have no strokes to colour) now get
  `_hard_swirl`, a slow ring of rainbow ink behind the body. Hard pictures are drawn at full colour (the 0.82 shade
  is for the plain ones only).
- Left from the boss audit (`builds/bossaudit/`, not in the repo): weak colour on a few `_hard` pictures, a tinted
  head on calligrapher stagger / dead and tinted wing tips on Tsuru (body boxes in `tools/ink_ninja_art.py`), pale
  paper blotches in `shu_cast.png`, stray paws at the edge of `tora_air.png`; the hit box (76 x 130) is smaller than
  the painted bosses (150-175 tall), so head hits miss: a balance choice for the owner.
- 2026-12-25 (b3, owner): Jump has its own touch button (`j`, both jumps; stick up still works), gamepad RB = Jump, LB = Bomb; the double jump is a somersault (`flip_t`, drawing only, a cut / thrust / wall / water / landing ends it); the crouch-walk steps with the distance crept (`creep_ph`). Pictures + test: `tools/shot_ink_ninja_moves.gd`.
