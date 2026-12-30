# Pad: the shared on-screen controller (started 2026-10-23, owner + Heather's idea)

One controller for many games: a layout (stick / D-pad + buttons), a look (skin), size, opacity, handedness, all chosen **once by the player** and applied to every game that uses it. Games stop writing their own joystick code (today Last Shift, Evolution, Geometry Wars and Turned each have one). Design source: the owner's mock-ups in `D:\Dev\controls` (proportions are copied: stick ring 130, knob 60, face buttons 47 on a 79 diamond, pause/info pills 112x64, in units of a 720-high screen).

## Files (`scripts/common/pad/`, APK side)
| File | What |
|---|---|
| `pad_controller.gd` | the `Control` a game adds. Touch -> Godot actions, drawing, hit tests, `get_vector()`, `is_down()`, `set_map()`, `set_hidden()`, `set_button()`, `release_all()`, `apply_prefs()`, `step_layout()`, `step_skin()` |
| `pad_layouts.gd` | layout catalogue as DATA (`LAYOUTS`) + `place()` -> pixel shapes. Add a layout = add a dictionary |
| `pad_draw.gd` | looks (`SKINS`: neon, mono, outline; `ring` is game-only: `"hidden": true` keeps it out of `skin_ids()` / Options, a game sets it with `prefs_override = {"skin": "ring"}`, Turned does) + draw functions. Add a skin = add a dictionary |
| `pad_prefs.gd` | `user://pad.json` (layout, skin, size, opacity, right_handed, floating, deadzone, dpad8, show_map, show_stick, show_buttons) |
| `pad_options.gd` | settings panel (layout cards with live previews, look, sliders, toggles). Same pattern as `sound_options.gd`; `hub.py i18n`/lint cover this folder |

Layouts now: `stick_4`, `dpad_4`, `stick_2`, `dpad_2`, `stick_arc` (Evolution-style), `dual_stick` (move + aim, aim stick holds `pad_fire`), `stick_1`.

## Using it in a game (landscape)
```gdscript
var Pad = load("res://scripts/common/pad/pad_controller.gd")   # load(), never preload(): packs run on older apps
var pad = Pad.new()
pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
add_child(pad)
pad.set_map({"move": ["tn_left", "tn_right", "tn_up", "tn_down"], "a": ["tn_a"], "pause": ["tn_pause"]})  # optional: your own action names
# in _physics_process: pad.get_vector("move") (analog), pad.is_down("a"); or just read the actions
```
- Actions pressed: `pad_move_left/right/up/down` (analog strength), `pad_aim_*`, `pad_a/b/x/y`, `pad_pause`, `pad_info`, `pad_fire`. Keyboard defaults are registered in code (`ensure_actions`): WASD move, arrows aim, K L J I = A B X Y, Space fire, Esc pause, Tab info, so a pad game also plays on PC; a gamepad works too (see Gamepad below).
- `layout_override = "stick_2"` forces a layout; the player's look/size/opacity still apply. `default_layout` = what the game wants until the player picks one in Options (changing size/opacity does not lock it). `allowed_layouts` = the layouts the game can work with (e.g. needs A, B, Pause and Menu): Options offers only those and a saved one outside the list is ignored.
- Progressive reveal: `set_hidden(id, true)` hides a part at once (parts the game never uses: X, Y, the aim stick); `reveal(id)` shows it with a pop-in + pulse ring; `visibility_of(id)`. The face-button plate appears once two of its buttons are shown.
- `set_state(id, {"sub": "USE", "enabled": bool, "ring": bool, "icon": "menu"})`: a word under a button (shrunk to fit), dimmed when not usable (still pressable), an amber ring (sneaking), a pill's icon (pause / info / menu). `set_button(id, label, enabled)` is the older form.
- The pad **pauses with the game** (process mode pausable + lets go on `NOTIFICATION_PAUSED`), so the kit's pause menu is never pressed through; `works_while_paused = true` opts out. Parts light up from their mapped actions too (a keyboard key lights A).
- Sizing: `k = min(height/720, width/1280) * the player's size`: a tablet or portrait screen shrinks the pad instead of blowing it up.
- **Opacity default 25%** (owner 2026-11-02: over a game the controller is almost transparent, always; a touched part lights up to 45%). `Prefs.VERSION` 2 drops an opacity saved before that, so phones that tried the Pad Lab get the new default. Opacity 0 = invisible but fully working (a touched part lights faintly). **Show button map** draws the hit areas and action names over the controller at full strength.
- Guard for old apps: `ResourceLoader.exists("res://scripts/common/pad/pad_controller.gd")`, else keep the game's own controls.

## STANDARDS §19a: player Controls in every Pad game (2026-12-14, owner)
- The kit's ⚙ Options shows 🎮 Controls for **every** game whose scene holds a Pad: the controller joins group `viral_pad` (`PadController.GROUP`) and `home_kit.gd` `_game_pad()` finds it inside the game when the game has no `_pad()`. No per-game code; a game gets it with its next pack (kit copy; `tools/kit_rollout.json` `pad_controls`, done in the Dec-2026 game audit) on an app that carries the new Pad (older Pads have no group: no section). The section only appears while a Pad exists (during play, from the pause menu), not on the Landing.
- Options: **Opacity** 0-100 % (step 5, live on the game behind), **Show joystick** / **Show buttons** (independent; hidden parts still work, a touched one lights faintly). The **pause pill always draws, at 40 % or more** (`PAUSE_MIN_ALPHA`); the info pill hides with the buttons.
- A game's fixed choices get no control: no layout cards with `custom_layout` / `layout_override`; no Look row when `prefs_override` has `skin` (Turned's ring); no Floating toggle when it has `floating`; the 8-way toggle only with a D-pad.
- Fixed 2026-12-14: `apply_prefs` used to save a game's `prefs_override` into the shared `pad.json` (Turned's hidden "ring" look or a shooter's floating sticks would have leaked into every other game); the saved values are now kept for those keys.

## Gamepad (Xbox / XInput, 2026-12-15, owner: "for ALL GAMES"; APK side, needs an app release)
- **Pad games**: `pad_controller.gd` polls the gamepad (`_joy_poll`) and presses exactly what a finger would (pad_* actions, the
  game's `set_map` names, `button_pressed` / `button_released` signals), so every Pad game plays without changes: left stick
  (radial dead zone `JOY_DEADZONE` 0.2, analog) + D-pad = `move`; right stick = `aim` (a `fires` aim stick fires past `FIRE_AT`,
  as on touch); A B X Y = `a b x y` (Godot's JOY_BUTTON_A/B/X/Y are the Xbox labels); RT = `fire`; Start = `pause`; View = `info`.
  A button the layout lacks still presses its `pad_*` action (like the keyboard); a part the game hid ignores the gamepad (like
  fingers). A button held through a pause does not press again on resume (`_joy_block`).
- While the gamepad is the last input (`gamepad_active()`), the controller is not drawn; a touch or click brings it back, and so
  does unplugging. The pad takes every gamepad event while it is shown and running (marked handled: no GUI focus press under it).
- **Everything else**: `scripts/common/gamepad_cursor.gd` (a child of the `Settings` autoload, layer 128) draws a pointer while the
  gamepad is used and no Pad owns it: left stick (squared speed curve) / D-pad move it, A taps (hold A + move = drag / swipe),
  right stick scrolls (wheel at the pointer), B / Start = back (hub: `ui_cancel`; `Settings.ESC_OWN_GAMES`: an Esc key; others the
  Android back notification, so Landing -> hub, play -> pause menu). Taps are a finger (`ScreenTouch`, which Godot also turns into
  a mouse click) on touch devices and a mouse click elsewhere: what the game already gets from a real tap. It eats gamepad events,
  so Godot's `ui_*` focus moves never fire under it (the hub's keyboard focus ring is keyboard-only now with a gamepad).
- **Fixed after 0.51.0 (2026-12-16, owner: Beached 2's A / B / X / Y did nothing, the stick worked)**: the pad pressed button
  actions in its own `_process`, a frame after the game's `_process` (the game is the pad's parent and runs first), so
  `is_action_just_pressed` was never true when the game asked. Now `_input` polls on every gamepad event, so presses land in the
  input phase like a touch. `tools/test_gamepad.gd` `_frame_test` runs real frames with a game-style parent and fails on the old code.
- **Every button (2026-12-16, owner: "map all buttons")**: LB / RB / LT / L3 / R3 press `pad_lb` / `pad_rb` / `pad_lt` / `pad_ls` /
  `pad_rs` (no keyboard keys: games often own Q / E / Shift). A game sends any gamepad button to another part with
  `pad.joy_map = {"lb": "x", "lt": "b"}` (several buttons may lead to one part; it is held while any is). The cursor: LB / RB =
  a page up / down. The GameSir G7 SE's back buttons are set inside the controller (right = D-pad down, left = nothing out of the box).
  Not built: players remapping buttons in Options.
- **Pad Lab controller check**: the yellow panel shows each controller's name, GUID, known mapping, held buttons by raw number,
  axes, the last raw events and "games saw (just pressed)" counts per action (the Lab is the pad's parent, like a game). PC:
  Desktop shortcut "Pad Lab (controller test)" runs the scene from this worktree with Godot; phone: preset PadLabDev (below).
- `GAMEPAD_OWN_GAMES` (cursor): games that read the gamepad in their own code while `playing` (Red Mist); their menus still get the pointer.
- Older packs on the new app: they get both for free (the Pad and the cursor are APK code). New packs on an older app: no gamepad,
  as before; nothing to guard.
- Test: `tools/test_gamepad.gd` (headless; gamepad faked with `Input.parse_input_event`): A / mapped action / signal, analog stick
  + dead zone, D-pad, aim, RT, Start, View, hold-through-pause, hidden part, touch switches back, hidden pad leaves the gamepad
  alone, 2-button layout X, twin-stick aim fires; cursor on, tap hits a button, misses, stick moves, dead zone, Pad takes over,
  real click hides it.
- Not built: a 3D game without the Pad gets the pointer only (no right-stick camera); pinch zoom; multi-touch games that read only
  `ScreenTouch` on PC (they read the mouse there, fine); vibration; button glyphs on screen (A / B pictures instead of the touch
  pad); per-game remapping; a second controller as player 2 (local versus games).

## Pad Lab (dev only, not in the catalog or manifest)
`scenes/games/pad_lab/` + `scripts/games/pad_lab/`: a ship, targets, a live readout (stick vectors, buttons down, fingers, fps), top bar to cycle layout and look, a settings drawer between the thumbs, pause = settings, info = button map. The live APK excludes `scenes/games/*`, so the Lab never ships.
- Phone: preset **PadLabDev** (package `com.viral.voodoo.padlab`, app name "<Brand> Pad Lab", arm64, every other game excluded, feature `pad_lab` main-scene override; installs beside the real app and TraceDev). Build (debug key, like TraceDev): `GODOT_ANDROID_KEYSTORE_RELEASE_PATH=<Keystore>/debug.keystore GODOT_ANDROID_KEYSTORE_RELEASE_USER=androiddebugkey GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=android godot --headless --path . --export-release PadLabDev <abs>/builds/pad_lab.apk`. Its `exclude_filter` names every other game's `scenes/games/<id>/*, scripts/games/<id>/*` (like TraceDev's): when a game is added, add it there, or the dev APK just gets bigger.
- PC: `godot --path . res://scenes/games/pad_lab/pad_lab.tscn --resolution 1280x720` (a mouse is one finger; multi-touch needs the phone).
- Screenshots: `godot --path . --resolution 1280x720 --script res://tools/shot_pad.gd -- <out_dir>` (every layout + looks + settings/map).
- Logic test: `godot --headless --path . --script res://tools/test_pad.gd` (layouts inside the screen and not overlapping at size 0.6/1.0/1.4, analog strength, dead zone, multi-finger, D-pad 4/8, floating stick, mirror, opacity 0, action map, release_all).

## Turned on the Pad (2026-10-23, owner OK with fallback)
`turned_game.gd` `_add_pad()` creates the pad under the HUD (so fades and the close-up draw over it) when `ResourceLoader.exists(PAD_PATH)`; `turned_hud.gd` `use_pad()` maps it to `tn_*`, reveals parts as the story unlocks them (`HUD name -> pad part`: dpad -> move, a, b, menu -> info), pushes the word under A and the sneak ring every frame, hides the pad during the close-up and the Journal, and forwards the pad's button signals to `a_pressed` / `b_pressed` / `pause_pressed` / `open_menu` (Input.action_press makes no input events, so the world's `_unhandled_input` never sees touch). Bars, Missions (its own tap), captions, close-up and fades stay the HUD's. **Without the pad (older apps) the HUD draws and reads its own controls exactly as before.** Allowed layouts: dpad_4 (default), stick_4, dpad_2, stick_2, stick_arc. A stick gives direction only (the player normalizes it: full speed). Tests: `tools/test_turned_pad.gd` (real Turned scene), `tools/test_turned.gd` unchanged (200 checks, fallback path). Pack not bumped or published; the new controls reach players with the next app release + pack.
- Phone test without a release: preset **TurnedDev** (`com.viral.voodoo.turneddev`, "<Brand> Turned Dev", everything but Turned excluded, feature `turned_dev`): same export command as PadLabDev with `--export-release TurnedDev builds/turned_dev.apk`.

## Adopters (2026-10-29, owner: stick + 4 buttons is the default; no D-pad; shooters get twin sticks; Options hidden for now)
Every adopter keeps its own old controls as the fallback for apps without the Pad (`ResourceLoader.exists(PAD_PATH)`), pauses the Pad with the game, shows it only while a round is on, and does NOT define `_pad()` (so the kit's "Controls" section stays hidden; define `_pad()` later to turn it on). Nobody uses the D-pad layouts any more (kept in the code, unused).
| Game | How |
|---|---|
| Turned | stick + A + B (X, Y hidden until unlocked); `turned_hud.use_pad`, reveal order kept |
| Last Shift | stick + A (action word) + B (weapon icon) + X (wheel) + Y (bag) + Info (map) + Pause; `last_shift_touch_controls.gd` keeps the wheel overlay and the world's tap areas |
| Evolution | stick + A B X Y = ability slots with power-fill rings; `evolution_controls.gd` keeps its API (`dir`, `set_slots`, `ability_pressed`) |
| Neon Blast (`geometry_wars`) | two floating sticks (left moves, right aims + fires) + Bomb in the middle (`custom_layout`) |
| Rock Blaster | two floating sticks (left flies, right aims + fires) |
| Sky Raider, Star Runner | one floating stick anywhere in the lower part (`wide_zone`) + Bomb on A; the finger-drag steering is off when the Pad is there |
| Barrel Climb | stick (run / climb) + Jump on A; the old arrow row is hidden, `PAD_ROOM` keeps space under the field |
| Moon Lander | stick left/right tilts, A or stick up = engine; RELOADED also B boost, X shield, Y hover (each shown once it is earned) |
| Crypt Crawler | twin sticks (2026-11-08, owner): left walks/strafes (analog), right turns (curved, `LOOK_TURN`), Fire between them (`custom_layout` from `dual_stick`, the aim stick does not fire), pause pill, info pill = big map; dragging the view still turns. Apps without `custom_layout`: stick + A as before |
| Beached (`wilson`, 2026-11-08) | stick walks the castaway (lanes blended, `pad_limits`), A = nearest thing / castaway menu, B = back / cancel action, X = action menu (sleep, nap, craft...), Y = bag, info = journal; a smaller custom layout (`variant("stick_4", ...)`) so the ring does not cover the island, pause pill; the old 💤 😴 buttons hide; `tools/test_wilson_pad.gd` |
| Hesperia (2026-11-16) | `stick_4`: stick moves, A = gaff / talk (`btn_a`), B = shield (`btn_b`), X / Y = equipped items (hidden until something is equipped), info = Hesperia's own menu (`menu`), pause pill = the kit's pause. Maps onto Hesperia's own action names with `set_map`; `works_while_paused` (dialogue and shop pause the tree and are driven by A and the stick). Older apps: Hesperia's own touch buttons |
Left alone on purpose: Alien Attack (one finger slides the cannon: a stick would be worse), swipe / tap / aim-by-drag games (Snake, Maze Muncher, Frog Crossing, Bird Hop, Sky Hop, City Defense, Cannon Duel).
Template additions: `custom_layout` + `Layouts.variant()`, `prefs_override` (`floating`, `wide_zone`), `set_state` keys `fill` / `tint` / `glyph` (bomb, flame, jump, bolt) / `draw`, portrait scale (`PORTRAIT_K`).
`set_state` keys `alpha` (multiplies the player's opacity for one part) and `look` (draw scale; the touch area keeps its size), 2026-10-31 for Evolution's stick (50%, 0.75). Older apps ignore them.
Phone test without publishing: preset **PadGamesDev** (`com.viral.voodoo.padgames`, the hub plus the ten games above bundled; `--export-release PadGamesDev builds/pad_games_dev.apk`, debug key like the other dev presets).
Not phone-tested. Portrait games: the Pad covers the bottom corners of Sky Raider / Star Runner / Rock Blaster's field and takes `PAD_ROOM` under Barrel Climb / Moon Lander / Crypt Crawler: check that first.

## In-game Options hook (done 2026-10-23, option A, owner OK)
`tools/templates/home_kit.gd`: `_show_options()` adds a "🎮 Controls" section (a `PadOptions` panel, one layout card per row) when the game defines `_pad() -> Control` (returns its PadController; `_game_pad()` in the kit) and `res://scripts/common/pad/pad_options.gd` exists (older apps: no section). Games without `_pad()` look unchanged. `hub.py sync` copied the kit into every game folder (112 files) and `hub.py i18n` regenerated the game translation files; **no pack was republished and no app version was bumped**: a game gets the new kit at its next pack bump, and the section only appears on apps that carry `scripts/common/pad/` (next app release). `tools/test_pad.gd` covers the hook with a fake game.

## Not built yet (say so, don't assume)
- Pad options for players: shown in every Pad game since STANDARDS §19a (2026-12-14, see above); reaches each game with its next pack. Turned is the planned first adopter (its HUD already has D-pad, A B X Y, pause, menu, missions); then Last Shift and Evolution.
- Per-game layout memory, HUD widgets (HP/MP/XP bars, Missions chip from the mock-ups), the fantasy "gem" skin with icon buttons, sliding a thumb between face buttons, dragging parts to custom positions.
- Universal overlay (Heather's idea): an APK-side layer that sits over any game and presses its actions. Needs a per-game `controls` map in the manifest; raw-touch games (Geometry Wars, Pool, card games) would need adapters.
- APK side: `scripts/common/pad/`, `project.godot` (`run/main_scene.pad_lab`) changed, **no `bump-app` yet**. Packs that use the Pad need `min_build` or the `ResourceLoader.exists` fallback. Add a STANDARDS section + a `hub.py check` lint when the first game adopts it.
