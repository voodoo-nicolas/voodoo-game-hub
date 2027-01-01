extends Control

## Landing kit (docs/STANDARDS.md §1-§7; it grew out of the Home screen kit):
## a game's own Landing page, its setup screens, pause menu, game Options
## and the neon look, in one file.
##
## GENERATED: `python tools/hub.py sync` copies tools/templates/home_kit.gd to
## scripts/games/<id>/home_kit.gd for every game that uses it, so each pack
## carries its own copy (packs must run on any app version -- that is why the
## navigation lives here rather than APK-side; STANDARDS §1 N7). Edit the
## template, never a copy -- `hub.py check` fails if a copy differs.
##
## Navigation (STANDARDS §1):
## - The Landing page is the only screen with "← Hub" (N1). Every other screen
##   has 🏠 Home (back to the Landing) -- or ‹ Back when it was opened from the
##   pause menu (N2). Android back is one step up: a card closes, the pause
##   menu resumes, the game pauses, the Landing leaves to the hub (N4).
## - Landing (§3): the game's logo + title + subtitle, ▶ Resume (a save
##   exists), ⚡ Quick Play (the way you played last), then 🎮 Single player
##   and/or 👥 Multiplayer. Each opens a setup screen (§4/§5): the game's own
##   pickers (cfg "extra"), the ways to play (pick one -- tap it again or ▶
##   Start), remembered for Quick Play. A group with one way to play and no
##   pickers starts straight from the Landing (N6). Then ❓ How to Play,
##   🏆 Leaderboard, 🏅 Achievements (All / Earned / Locked), 📊 Statistics,
##   ⚙ Options and the game's own cfg "more" screens.
## - Pause menu (§6): ▶ Resume, ↺ Restart, ❓ How to Play, 🏆, 📊,
##   📸 Screenshot, ⚙ Options, 🏠 Home -- no Hub (N1). It saves first.
## - Menu router [NEW 2026-12-07] (.claude/skills/menu-redesign/SKILL.md): a game
##   whose menus follow the carousel standard registers every menu screen with
##   register_screen(id, type, node, hero) and moves between them with
##   go_screen(id) / back_screen() (Android back = one step back). hub.py
##   contact-sheet renders them, hub.py check lints them (MENU001-MENU006).
##   role(button, "dominant"|"primary"|"icon"|"choice"|"nav") tags buttons
##   for the lint. cfg "records": true -> one 🏆 RECORDS screen
##   (Leaderboard · Achievements · Stats tabs) and registers records / options
##   / pause / howto for the game. cfg "pause": "carousel" -> RESUME dominant,
##   Restart · Records · Options · Home, ❓ 📸 corner icons, the game blurred
##   behind (helps stay, §17). With it, cfg "pause_plain": true -> the same
##   buttons as bare glowing words, no boxes (Neon Blast, owner 2026-12-18),
##   and cfg "pause_top": func() -> Control, a game panel under PAUSED (Neon
##   Blast's star progress bar), redrawn every time the menu opens.
##   make_canvas(parent) adds the APK's MenuCanvas
##   (scripts/common/menu_canvas.gd) when the app has it, else null.
## - Options (§7): the app-wide settings (text size, sound, vibration, keep
##   screen on, game invites -- changing one changes it everywhere) and, per
##   game, 🔄 Rotate, the Look and the game's own section (cfg "options").
##   Per-game choices: user://landing_<ID>.json.
## - Skins (§9): Classic (the game's traditional colours) is the default,
##   💀 Voodoo (neon on near-black, skulls) is opt-in -- the app-wide skull
##   mode flips the default. A game with skins defines `_set_skin(name)`
##   ("classic" / "voodoo"; re-skin in place, no reload) and may define
##   `_current_skin()` if it already kept its own choice. The kit calls
##   `_set_skin` once the game is built and whenever the player picks a look.
##   Older games with only `_set_voodoo(on)` keep working. `CLASSIC` holds
##   the shared traditional colours (felt, wood, paper...).
## - Controls: a game that uses the shared on-screen controller (scripts/common/pad/,
##   docs/claude/pad.md) defines `_pad() -> Control` returning its PadController;
##   Options then shows a "🎮 Controls" section (layout, look, size, opacity...).
##   The player's choices are saved once for every game. Older apps without the
##   controller simply don't show the section.
## - Helps (STANDARDS §17; owner 2026-11-01 / 2026-11-08): every game's 💡 hint,
##   ❤ extra life, ⏭ skip level... draws on ONE counter per game. Money model
##   (owner 2026-12-23), switched on game by game with cfg "daily_helps": true: a free player holds HELP_MAX (1), back HELP_REFILL (12 h)
##   after it was used; a subscriber (`HomeKit.full_access()`: the app's Store
##   says so, also for the owner's comp accounts, and remembers it offline) gets
##   HELP_MAX_SUB (5) a day, new at local midnight. Out of helps never blocks
##   play: the toast shows the wait and, for a free player, one line that
##   subscribers get 5 a day (a tap opens the hub offer). Without the switch, the
##   old rule: 3 per game, one back every 24 h after the last use. cfg "helps":
##   [{"text": "💡 Hint", "how": "Shows one good move.", "action": _hint}] puts
##   each in the pause menu with the
##   count; `action` returns true when it helped (one is spent) or false when
##   it can't help right now (nothing spent, a toast says so). The kit resumes
##   play before calling it. `home.help_button()` is a 💡 button for the game's
##   own bar (first cfg help, or the action given); `home.try_help(action)` runs
##   the same flow from anywhere (a game-over "Continue", say); a game's own
##   older 💡 button: `home.track_help_button(btn)` keeps its count. A help with
##   "pause": false gets no pause-menu button (a Continue on the game-over card);
##   it still shows in How to Play. Counts live in
##   user://helps.json, per game id; `HomeKit.helps_left(id)` / `use_help(id)`.
## - Learning hook (§15): if the help file has `FACTS` (English strings,
##   through es.json like the rest), the Landing ends with a "💡 Did you
##   know?" card showing one at random; a tap shows the next. Facts must be
##   checked -- wrong "educational" content is worse than none.
## - The old floating ⚙ SettingsDrawer is removed from every kit game: its
##   items are in the pause menu and Options now (§6). Games may still add it
##   (older copies of this kit used it); the kit frees it.
##
##     const HomeKit = preload("res://scripts/games/<id>/home_kit.gd")
##     var home  # this kit
##     ...in _build_ui(), after the game's own screen and dialogs:
##     theme = HomeKit.neon_theme()          # neon buttons, bigger default text
##     home = HomeKit.new({
##         "help": preload("res://scripts/games/<id>/<id>_help.gd"),
##         "info": info,                     # GameInfo or null -- create it first, add it after
##         "accent": HomeKit.CYAN,
##         "subtitle": "One line that sells the game.",
##         "logo": _draw_home_logo,          # func(c: Control): draw inside c.size
##         "art": "res://games/<id>/landing_bg.jpg",  # optional Landing background (STANDARDS §3/§10)
##         "art_title": [0.22, 0.36],        # optional: the art has the title painted in (top, bottom
##                                           # as fractions of its height): no second title, subtitle under it
##         "modes": [
##             {"text": "🤖 vs Computer", "sub": "You play X", "action": _new_vs_cpu},
##             {"text": "👥 2 Players", "sub": "One phone", "action": _new_two_player, "multi": true},
##             {"text": "🌐 Online", "sub": "Two phones", "action": online.open_lobby, "multi": true},
##         ],
##         "save_path": SAVE_PATH,           # Resume shows while this file exists
##         "resume_label": "Continue",       # optional: another word for that line (Stonewater; STANDARDS Landing)
##         "resume": _load_saved_game,
##         "board": "Best score",            # the stat the 🏆 Leaderboard ranks ("none": no board)
##         "board_note": "How the score is counted.",
##         "online": online,                 # OnlineMatch node, if any
##         "extra": _add_options,            # func(box): the game's own pickers, on the setup screens
##         "more": [["📜 History", PURPLE, _show_history]],  # the game's own buttons under More
##         "play": [                         # optional: the game's own ways to play, as big Landing
##             {"text": "📚 Lessons", "sub": "Learn step by step", "action": _open_lessons, "card": true},
##             {"text": "📅 Daily Lesson", "sub": "A new one every day", "action": _start_daily},
##         ],                                # buttons under Single player / Multiplayer (STANDARDS §3)
##         "options": _add_game_options,     # optional: func(body) -- the game's own section in ⚙ Options
##         "compact": true,                  # optional: small buttons in a side column, More folded
##                                           # behind one ☰ button -- for full-screen key art
##         "quick_with_save": false,         # optional: no ⚡ Quick Play while ▶ Resume shows (for
##                                           # games where a new game deletes the save)
##         "landing": "orbs",                # optional: another Landing layout (round floating buttons);
##         "landing_style": LandingStyles,   # preload("res://scripts/games/<id>/landing_styles.gd").
##                                           # Same actions and nav rules. docs/claude/landing-styles.md
##     })
##     add_child(home)
##     if info: add_child(info)
##
## cfg "play" entries: "card": true calls the action with the Landing still up
## (it opens one of the game's cards: `card()` + `show_card()`); otherwise the
## Landing hides and the action starts play (`play_now()`), and Quick Play is
## left as it was. A game's own card (shop, lesson list...): `var parts :=
## home.card("🛒 Shop")` returns [card, body, column] -- fill body, then
## `home.show_card(parts[0])`; it has 🏠 Home / ‹ Back and frees itself.
##
## Modes sharing a "row" value sit side by side (difficulty levels); "key"
## (optional, else "text") is what Quick Play remembers. "solo_heading" /
## "multi_heading" rename the two groups.
##
## While the Landing (or the pause menu) is up the scene tree is paused, so
## the game underneath -- even one that started itself in _ready() -- stands
## still; the kit runs with PROCESS_MODE_ALWAYS. Starting a mode hides the
## Landing, un-pauses and calls the mode's action, which starts a fresh game.
## The game's own ⏸ button calls `home.pause()` (or use `home.pause_button()`).
## Going 🏠 Home saves and reloads the scene, so it opens on the Landing with
## Resume -- no game has to unwind its own state.
##
## Strings given in cfg are English; the kit translates them.

const SOUND_OPTIONS_PATH := "res://scripts/common/sound_options.gd"
const PAD_OPTIONS_PATH := "res://scripts/common/pad/pad_options.gd"
const PAD_PREFS_PATH := "res://scripts/common/pad/pad_prefs.gd"
const PAD_LAYOUTS_PATH := "res://scripts/common/pad/pad_layouts.gd"
const PAD_DRAW_PATH := "res://scripts/common/pad/pad_draw.gd"
const PAD_CONTROLLER_PATH := "res://scripts/common/pad/pad_controller.gd"
const VOODOO_PATH := "res://scripts/common/voodoo.gd"
const FOOTER_LOGO := "res://media/hub/brand/viral_skull_gray.png"  # APK side (app 0.50+); load() guarded
const FOOTER_MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
const ORIENTATION_PATH := "res://scripts/common/orientation.gd"
const HUB_SCENE := "res://scenes/hub/hub.tscn"
const MIN_TAP := 96.0  # 48 dp on the 360 dp design width (720 px): smallest tap target, MENU008
## Floor for neon_button heights: MIN_TAP once a game uses the carousel menus; old stack menus keep their sizes.
static var tap_floor := 0.0
const MENU_CANVAS_PATH := "res://scripts/common/menu_canvas.gd"  # APK-side, app 0.49+; load() guarded
const SCREEN_TYPES := ["landing", "modes", "setup", "level_select", "records", "options", "pause", "howto"]
const LEADERBOARD_SIZE := 10
## Helps (see the header): one counter per game. Free: HELP_MAX, back HELP_REFILL after use.
## Subscriber: HELP_MAX_SUB a day. Only in games moved to the money model (cfg "daily_helps": true);
## the others keep the old pool (HELP_MAX_OLD, one back every HELP_REFILL_OLD) until their own turn.
const HELP_MAX := 1
const HELP_MAX_SUB := 5
const HELP_REFILL := 43200
const HELP_MAX_OLD := 3
const HELP_REFILL_OLD := 86400
## Each game has its own copy of this file, so this is that one game's switch (set from cfg in _init).
static var daily_helps := false
const HELPS_PATH := "user://helps.json"

## Traditional colours for Classic skins (reference/art/skins/CLASSIC.md).
const CLASSIC := {
	"felt": Color("1f6b3a"), "felt_dark": Color("17532c"),
	"wood_light": Color("f0d9b5"), "wood_dark": Color("b58863"), "wood_frame": Color("6b4423"),
	"paper": Color("f7f3e8"), "ink": Color("1d2433"), "pencil": Color("5b6478"),
	"red": Color("d62828"), "yellow": Color("f6c90e"), "blue": Color("1e5bd8"),
	"black_piece": Color("232323"), "white_piece": Color("f4efe4"), "red_piece": Color("c1272d"),
	"card_face": Color("fbf8ef"), "card_back": Color("1a3d9e"), "table": Color("12161f"),
}

## ART_STYLE.md palette.
const BG := Color("070a14")
const PANEL := Color("0d1424")
const CYAN := Color("29e6ff")
const BLUE := Color("3a8cff")
const MAGENTA := Color("ff2bd6")
const PINK := Color("ff4f9a")
const LIME := Color("7dff3a")
const GOLD := Color("ffae2b")
const PURPLE := Color("9b4dff")
## The kit's own buttons and cards (owner, 2026-10-06: "less rainbow" --
## one neon blue for every button, green to start or resume).
## The palette above stays for games' own drawing.
const BUTTON := Color("2aa8ff")
const GO := Color("2bff88")
const WHITE := Color(0.95, 0.97, 1.0)
const DIM := Color(0.62, 0.66, 0.78)

var cfg: Dictionary
var help: Script
var consts: Dictionary
var info = null
var accent: Color = CYAN

var home: Control
var resume_btn: Button
var quick_btn: Button
var info_overlay: Control
var stats_overlay: Control
var stats_box: VBoxContainer
var lb_overlay: Control
var lb_box: VBoxContainer
var lb_friends: bool = false  # 👥 Friends tab of the leaderboard (Social, app v0.25+)
var ach_overlay: Control
var ach_box: VBoxContainer
var ach_filter: int = 0  # 0 all, 1 earned, 2 locked
var pause_overlay: Control
var pause_grid: GridContainer
var _toast: Label
var _help_btns: Array = []  # [Button, text, is_bar_button] -- pause-menu helps and help_button()s
var _help_toast: Label  # in-game toast for helps (the pause one hides with the menu)
var _logo: Control
## cfg "landing" + "landing_style" (docs/claude/landing-styles.md): the styled Landing's node, or null for the stack.
var _style: Control = null
var _skull_badge: Control = null     # the Landing's 💀 badge (STANDARDS §19d), null without skins
var _footer: Control = null          # STANDARDS §19b Landing footer (inline or floating)
var _footer_floats := false          # true: laid over a styled Landing, placed clear of its buttons
var _paused_by_me: bool = false
var _more: GridContainer
var _more_toggle: Button = null  # cfg "compact": the ☰ More button that folds the cards out
var _fact_label: Label
var _fact_i: int = 0
var _home_margin: MarginContainer
## cfg "art_title": the Landing's own title and the gap that puts the
## subtitle under the title painted in the art.
var _title_label: Label
var _art_title_gap: Control
## The ways to play, split the way the Landing shows them.
var _solo: Array = []
var _multi: Array = []
## Per-game choices (user://landing_<ID>.json): "last" = Quick Play's mode
## key, "skin" = "classic" / "voodoo".
var _prefs: Dictionary = {}
var _drawer_checked_twice := false
## Drag-anywhere scrolling for the Landing: its buttons swallow presses, so
## without this a sideways phone (where it is taller than the screen) could
## only scroll from the thin scrollbar and the buttons below stayed out of reach.
var _drag: _DragScroll
# Menu router (menu-redesign skill): id -> {"type", "node", "hero", "open"}
var screens: Dictionary = {}
var _screen_ids: Array = []
var _screen_stack: Array = []
var menu_canvas: Control = null
var _records_tab: int = -1
var _pause_corner: BoxContainer = null
var _pause_resume: Button = null   # carousel pause: RESUME and the title, sized down on short screens
var _pause_title: Label = null
var _pause_top: Control = null     # cfg "pause_top": the game's own panel under PAUSED

## A small copy of scripts/common/drag_scroll.gd (the kit can't rely on the
## app having it). `moved` is true once a press travels past THRESHOLD, until
## the next press; the kit's buttons ignore the release that ends a drag.
class _DragScroll extends Node:
	const THRESHOLD := 14.0
	var moved := false
	var _tracking := false
	var _start := Vector2.ZERO
	var _start_scroll := 0

	func _input(event: InputEvent) -> void:
		var scroll := get_parent() as ScrollContainer
		if scroll == null or not scroll.is_visible_in_tree():
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				moved = false
				_tracking = scroll.get_global_rect().has_point(event.position)
				_start = event.position
				_start_scroll = scroll.scroll_vertical
			else:
				_tracking = false
		elif event is InputEventMouseMotion and _tracking and (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
			var dy: float = event.position.y - _start.y
			if not moved and absf(dy) > THRESHOLD:
				moved = true
			if moved:
				scroll.scroll_vertical = _start_scroll - int(dy)

## "Try this on / Skull Mode": a small looping toggle -> skull animation on
## the Landing of games that have a Skull mode (owner's skullmode smaller.svg,
## redrawn in code so packs need no asset). 3 s loop: the switch slides on and
## turns red, a tiny skull pops out of the knob, grows, wobbles, shrinks back.
## Tap = flip this game's look (same as Options -> Look).
class _SkullBadge extends Control:
	const LOOP := 3.0
	const INK := Color("111111")
	const BONE := Color("f4f1e8")
	const GREY := Color("555555")
	const RED := Color("d11a1a")
	var t := 0.0
	var top_text := "Try this on"
	var bot_text := "Skull Mode"
	## STANDARDS §19d: the badge shows the state. Off = the "try this on" loop; on = lit (the skull held,
	## a red glow). flip(on) plays the change once (toggle -> skull, or skull -> toggle).
	var on := false
	var off_text := "Try this on"   # top line while off
	var on_text := "On"   # top line while on, over Skull Mode (the arc fits about 11 letters)
	var _anim := -1.0   # 0..1 through a flip, -1 = none
	var _from := 0.0
	var _to := 0.0

	func flip(to_on: bool) -> void:
		on = to_on
		top_text = on_text if on else off_text
		_from = 12.0 if on else 80.0
		_to = 50.0 if on else 100.0
		_anim = 0.0
		queue_redraw()

	func set_state(to_on: bool) -> void:
		on = to_on
		top_text = on_text if on else off_text
		_anim = -1.0
		queue_redraw()
	var _head := PackedVector2Array()
	var _eye := PackedVector2Array()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		var segs := [
			[Vector2(200, 140), Vector2(155, 140), Vector2(128, 170), Vector2(128, 206)],
			[Vector2(128, 206), Vector2(128, 228), Vector2(138, 242), Vector2(152, 250)],
			[Vector2(248, 250), Vector2(262, 242), Vector2(272, 228), Vector2(272, 206)],
			[Vector2(272, 206), Vector2(272, 170), Vector2(245, 140), Vector2(200, 140)]]
		for i in segs.size():
			var s: Array = segs[i]
			for k in 10:
				var u := k / 10.0
				_head.append(s[0].bezier_interpolate(s[1], s[2], s[3], u))
			if i == 1:
				_head.append(Vector2(152, 272))
				_head.append(Vector2(248, 272))
		for k in 16:
			var a := TAU * k / 16.0
			_eye.append(Vector2(cos(a) * 17, sin(a) * 19))

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		t = fmod(t + delta, LOOP)
		if _anim >= 0.0:
			_anim += delta / 0.7
			if _anim >= 1.0:
				_anim = -1.0
				t = 0.0   # off: the loop starts from its idle frame
		queue_redraw()

	## Keyframes [[percent, value], ...] with ease-in-out between them (CSS-like).
	static func _kf(p: float, keys: Array) -> Variant:
		for i in range(1, keys.size()):
			if p <= keys[i][0]:
				var a: Array = keys[i - 1]
				var b: Array = keys[i]
				var u := smoothstep(0.0, 1.0, (p - a[0]) / maxf(0.001, b[0] - a[0]))
				return lerp(a[1], b[1], u)
		return keys[-1][1]

	func _draw() -> void:
		var side := minf(size.x, size.y)
		var s := side / 400.0
		var off := (size - Vector2(side, side)) / 2.0
		var p := t / LOOP * 100.0
		if _anim >= 0.0:
			p = lerpf(_from, _to, _anim)
		elif on:
			p = 50.0
			# lit: a soft red glow behind the held skull
			draw_circle(off + Vector2(200, 206) * s, 150.0 * s, Color(RED, 0.16 + 0.06 * sin(t * TAU / LOOP)))
		_arc_text(top_text, 95.0, true, off, s)
		# Toggle
		var tc: Color = _kf(p, [[0, GREY], [12, GREY], [24, RED], [91, RED], [98, GREY], [100, GREY]])
		tc.a = _kf(p, [[0, 1.0], [24, 1.0], [32, 0.0], [86, 0.0], [91, 1.0], [100, 1.0]])
		draw_set_transform(off, 0, Vector2(s, s))
		if tc.a > 0.01:
			var sb := StyleBoxFlat.new()
			sb.bg_color = tc
			sb.border_color = Color(INK, tc.a)
			sb.set_border_width_all(5)
			sb.set_corner_radius_all(30)
			draw_style_box(sb, Rect2(120, 176, 160, 60))
		var ka: float = _kf(p, [[0, 1.0], [28, 1.0], [30, 0.0], [87, 0.0], [89, 1.0], [100, 1.0]])
		if ka > 0.01:
			var kx: float = _kf(p, [[0, 0.0], [12, 0.0], [24, 100.0], [91, 100.0], [98, 0.0], [100, 0.0]])
			draw_circle(Vector2(150 + kx, 206), 25, Color(INK, ka))
			draw_circle(Vector2(150 + kx, 206), 21, Color(BONE, ka))
		# Skull (CSS transform-origin 200,210: translate, then scale about it)
		var sa: float = _kf(p, [[0, 0.0], [28, 0.0], [30, 1.0], [87, 1.0], [89, 0.0], [100, 0.0]])
		if sa > 0.01:
			var k: float = _kf(p, [[0, .33], [30, .33], [38, 1.2], [44, .95], [50, 1.0], [80, 1.0], [87, .33], [100, .33]])
			var tr_: Vector2 = _kf(p, [[0, Vector2(50, -4)], [30, Vector2(50, -4)], [38, Vector2.ZERO], [80, Vector2.ZERO], [87, Vector2(50, -4)], [100, Vector2(50, -4)]])
			var o := Vector2(200, 210)
			draw_set_transform(off + s * (o + tr_ - k * o), 0, Vector2(s * k, s * k))
			draw_colored_polygon(_head, Color(BONE, sa))
			var ring := _head.duplicate()
			ring.append(_head[0])
			draw_polyline(ring, Color(INK, sa), 5.0)
			for cx in [174.0, 226.0]:
				var e := PackedVector2Array()
				for v in _eye:
					e.append(v + Vector2(cx, 208))
				draw_colored_polygon(e, Color(INK, sa))
			draw_colored_polygon(PackedVector2Array([Vector2(200, 225), Vector2(191, 242), Vector2(209, 242)]), Color(INK, sa))
			draw_multiline(PackedVector2Array([Vector2(184, 255), Vector2(184, 272), Vector2(200, 255), Vector2(200, 272), Vector2(216, 255), Vector2(216, 272)]), Color(INK, sa), 4.0)
		_arc_text(bot_text, 128.0, false, off, s)
		draw_set_transform(Vector2.ZERO)

	## White letters with a dark outline along a circle round (200,206):
	## over the top (`over`) or under the bottom, reading left to right.
	func _arc_text(text: String, r: float, over: bool, off: Vector2, s: float) -> void:
		var font := get_theme_default_font()
		var fs := 40
		var spacing := 1.0 if over else 5.0
		var widths: Array = []
		var total := 0.0
		for c in text:
			var w: float = font.get_string_size(c, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + spacing
			widths.append(w)
			total += w
		var d := -total / 2.0
		for i in text.length():
			var mid: float = d + widths[i] / 2.0
			var a := (-PI / 2.0 + mid / r) if over else (PI / 2.0 - mid / r)
			var pt := Vector2(200, 206) + Vector2(cos(a), sin(a)) * r
			draw_set_transform(off + pt * s, (a + PI / 2.0) if over else (a - PI / 2.0), Vector2(s, s))
			var at := Vector2(-(widths[i] - spacing) / 2.0, 0)
			draw_char_outline(font, at, text[i], fs, 10, INK)
			draw_char(font, at, text[i], fs, Color.WHITE)
			d += widths[i]

func _init(p_cfg: Dictionary = {}) -> void:
	cfg = p_cfg
	daily_helps = bool(cfg.get("daily_helps", false))
	tap_floor = MIN_TAP if str(cfg.get("pause", "")) == "carousel" or cfg.has("landing_style") else 0.0
	help = cfg.get("help")
	consts = help.get_script_constant_map() if help else {}
	info = cfg.get("info")
	accent = cfg.get("accent", CYAN)
	name = "HomeKit"

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_prefs()
	_build_home()
	_add_skull_badge()
	_build_info_overlay()
	_build_stats_overlay()
	_build_leaderboard_overlay()
	_build_achievements_overlay()
	_build_pause_overlay()
	_register_kit_screens()
	var online: Node = cfg.get("online")
	if online and "lobby" in online and online.lobby and online.lobby.has_signal("cancelled"):
		online.lobby.cancelled.connect(show_home)
	if cfg.get("start_hidden", false):
		home.visible = false
	else:
		show_home()
	# A killed app reopening mid-match goes straight back to the lobby's
	# "Rejoin game" (OnlineMatch opens it deferred): get out of its way.
	call_deferred("_check_rejoin")
	# The game adds the old floating drawer after us, and builds its pieces
	# from the app-wide skull mode: both are sorted out once it's all there.
	call_deferred("_remove_drawer")
	call_deferred("_apply_skin_pref")
	call_deferred("_check_demo_card")
	if info is Node:
		info.child_entered_tree.connect(_on_info_child)
	var songs := Timer.new()
	songs.wait_time = 0.5
	songs.autostart = true
	songs.timeout.connect(_song_watch)
	add_child(songs)
	get_tree().node_added.connect(_on_game_node)
	_dress_results.call_deferred(get_parent())

func _exit_tree() -> void:
	_unpause()

func _notification(what: int) -> void:
	# Android's back gesture: one step up (STANDARDS N4).
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		if _any_overlay_open():
			_close_top_overlay()
		elif home.visible and not _screen_stack.is_empty():
			back_screen()
		elif pause_overlay.visible:
			resume_play()
		elif home.visible:
			go_hub()
		else:
			pause()
	# The app went to the background mid-game (standard #5): pause, which
	# also saves, so the player comes back to the menu instead of a game that
	# ran on (or ended) without them. Not while the online lobby is up.
	elif what == NOTIFICATION_APPLICATION_PAUSED and is_inside_tree() and home:
		var online: Node = cfg.get("online")
		var lobby_up: bool = online != null and "lobby" in online and online.lobby is CanvasItem and online.lobby.visible
		if not lobby_up:
			pause()

# ---------- public ----------

func is_home_visible() -> bool:
	return home != null and home.visible

func show_home() -> void:
	_close_overlays()
	pause_overlay.visible = false
	home.visible = true
	if not screens.is_empty():
		_screen_stack.clear()
		_show_screen_node("landing", true)
	refresh()
	if _style != null:
		_style.set_active(true)
	_queue_place_footer()
	_pause_tree()
	_remove_drawer()

func hide_home() -> void:
	home.visible = false
	if _style != null:
		_style.set_active(false)
	_close_overlays()
	_unpause()

## The pause menu (standard #5). Saves first, so leaving from here loses nothing.
func pause() -> void:
	if home.visible or pause_overlay.visible:
		return
	_save_game()
	_fit_pause_layout()
	_toast.visible = false
	refresh_helps()
	if _pause_top:
		_pause_top.queue_redraw()
	pause_overlay.visible = true
	_pause_tree()

func resume_play() -> void:
	pause_overlay.visible = false
	_close_overlays()
	_unpause()

## Back to this game's Landing: save, then reload the scene (it opens there).
func go_home() -> void:
	_save_game()
	_unpause()
	get_tree().reload_current_scene()

func go_hub() -> void:
	_save_game()
	_unpause()
	if solo() != null:
		get_tree().quit()   # a standalone app: back on the Landing leaves the app (N4)
		return
	get_tree().change_scene_to_file(HUB_SCENE)

## Standalone apps (the game shipped as its own Play app; the APK's solo.gd, absent on
## older apps): the script when this IS one, else null. There the Landing's "← Hub" is the
## one door to the hub's store page ("More games") and Android back on the Landing quits.
const SOLO_PATH := "res://scripts/common/solo.gd"
func solo() -> GDScript:
	if not ResourceLoader.exists(SOLO_PATH):
		return null
	var s = load(SOLO_PATH)
	return s if s != null and s.active() else null

func hub_glyph() -> String:
	return "→" if solo() != null else "←"

func hub_label() -> String:
	return tr("More games") if solo() != null else tr("Hub")

## Starts one of cfg "modes" as if picked on its setup screen (also used by
## tools/crawl.gd).
func start_mode(m: Dictionary) -> void:
	_prefs["last"] = _mode_key(m)
	_save_prefs()
	hide_home()
	var action: Callable = m.get("action", Callable())
	if action.is_valid():
		action.call()
	_refit()

## Starts the game's own play (cfg "play", a lesson picked on a card...):
## the Landing hides, the tree un-pauses, `action` starts it. Quick Play is
## left as it was.
func play_now(action: Callable) -> void:
	hide_home()
	if action.is_valid():
		action.call()
	_refit()

## A full-screen card of the game's own (shop, lesson list...), in the kit's
## style: returns [card, body, column]. Fill `body` (it scrolls; `column`
## takes a fixed button under it), then show_card(card). 🏠 Home / ‹ Back
## and Android back close it; it frees itself.
func card(title_text: String) -> Array:
	return _overlay(title_text, accent, true)

func show_card(c: Control) -> void:
	_show_overlay(c)

func close_card(c: Control) -> void:
	_close_overlay(c)

# ---------- menu router (menu-redesign skill, 2026-12-07) ----------

## Registers one menu screen. `node`: the game's own screen (a Control inside
## `home`; go_screen shows it and hides the others). Kit screens pass `open`
## instead (records, options, pause, howto: cfg "records" registers them).
## `hero`: the screen's hero visual / canvas node (lint MENU004).
func register_screen(id: String, type: String, node: Control = null, hero: Node = null, open: Callable = Callable()) -> void:
	if not SCREEN_TYPES.has(type):
		push_warning("register_screen: unknown type " + type)
	screens[id] = {"id": id, "type": type, "node": node, "hero": hero, "open": open}
	if not _screen_ids.has(id):
		_screen_ids.append(id)
	if node != null and id != "landing":
		node.visible = false

func screen_ids() -> Array:
	return _screen_ids.duplicate()

## The screen on top: a game screen, an open kit card, pause, or "landing".
func current_screen() -> String:
	if pause_overlay and pause_overlay.visible and not _any_overlay_open():
		return "pause"
	if not _screen_stack.is_empty():
		return str(_screen_stack[-1])
	return "landing" if is_home_visible() else ""

## Tags a button for the lint (dominant / primary / icon / choice / nav). Returns it.
static func role(c: Control, r: String) -> Control:
	c.set_meta("menu_role", r)
	return c

## Adds the APK's MenuCanvas under `parent` (motion only), or null on older apps.
func make_canvas(parent: Control) -> Control:
	if not ResourceLoader.exists(MENU_CANVAS_PATH):
		return null
	menu_canvas = load(MENU_CANVAS_PATH).new()
	parent.add_child(menu_canvas)
	parent.move_child(menu_canvas, 0)
	return menu_canvas

## Opens a registered screen; game screens slide in over the canvas.
func go_screen(id: String) -> void:
	var s: Dictionary = screens.get(id, {})
	if s.is_empty():
		return
	if s.node == null:
		if s.open.is_valid():
			s.open.call()
		return
	if id == "landing":
		_screen_stack.clear()
	else:
		_screen_stack.erase(id)
		_screen_stack.append(id)
	_show_screen_node(id, false)

## One step back (Android back, ‹ Back): the screen under this one, or the Landing.
func back_screen() -> void:
	if _screen_stack.is_empty():
		return
	_screen_stack.pop_back()
	_show_screen_node(str(_screen_stack[-1]) if not _screen_stack.is_empty() else "landing", false)

func _show_screen_node(id: String, instant: bool) -> void:
	var target: Control = null
	for k in screens:
		var n: Control = screens[k].node
		if n == null or not is_instance_valid(n):
			continue
		n.visible = k == id
		if k == id:
			target = n
	if target == null:
		return
	if target.has_method("on_shown"):
		target.on_shown()
	if _style != null and _style.has_method("on_screen"):
		_style.on_screen(id)  # a Landing style refreshes its own screens' live numbers
	_queue_place_footer()
	if menu_canvas != null and is_instance_valid(menu_canvas):
		var ui: Array = target.get_meta("stagger") if target.has_meta("stagger") else target.get_children()
		menu_canvas.go_to(id, [] if instant else ui, str(screens[id].type) in ["options", "records"])
		if instant:
			menu_canvas.finish()

## Counts what a screen shows, for hub.py contact-sheet / the MENU lints.
func screen_metrics(id: String) -> Dictionary:
	var s: Dictionary = screens.get(id, {})
	var root := screen_root(id)
	var m := {"id": id, "type": str(s.get("type", "")), "dominant": 0, "primary": 0, "icon": 0, "choice": 0,
		"nav": 0, "other": 0, "vscroll": false, "hero": s.get("hero") != null or menu_canvas != null}
	if root != null:
		_count_into(root, m)
	return m

## The node a screen shows (its registered root, the pause overlay, or the open kit card).
func screen_root(id: String) -> Control:
	var s: Dictionary = screens.get(id, {})
	if not s.is_empty() and s.node != null:
		return s.node
	if id == "pause" or str(s.get("type", "")) == "pause":
		return pause_overlay
	var open := _open_overlays()
	return open[-1] if not open.is_empty() else null

func _count_into(n: Node, m: Dictionary) -> void:
	if n is CanvasItem and not n.visible:
		return
	if n is ScrollContainer and n.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED \
			and str(n.get_meta("menu_role", "")) != "list":
		m.vscroll = true
	if n is BaseButton:
		var r := str(n.get_meta("menu_role", "other"))
		m[r] = int(m.get(r, 0)) + 1
		return
	for c in n.get_children():
		_count_into(c, m)

## 🏆 RECORDS (STANDARDS §3a): opens on `tab` (0 Leaderboard, 1 Achievements,
## 2 Stats), or -1 = the tab with the most to show.
func show_records(tab: int = -1) -> void:
	if tab < 0:
		var stats: Dictionary = info.stats if info and "stats" in info else {}
		var has_stats := false
		for k in stats:
			if not str(k).begins_with("_"):
				has_stats = true
		var earned := 0
		if info and info.has_method("achievement_rows"):
			earned = info.achievement_rows().filter(func(r): return r.unlocked).size()
		tab = 2 if has_stats else (1 if earned > 0 else (0 if _board_key() != "none" else 1))
	_records_tab = tab
	for o in [lb_overlay, ach_overlay, stats_overlay]:
		o.visible = false
	match tab:
		0:
			_show_leaderboard()
		1:
			if info and info.has_method("achievement_rows"):
				_show_achievements()
			else:
				_show_stats()
		_:
			_show_stats()

func _records_tabs(active: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	# var names := ["Leaderboard", "Achievements", "Stats"]  # was: too long for three tabs at text size 1.4
	var names := ["Top", "Badges", "Stats"]
	for i in 3:
		if i == 0 and _board_key() == "none":
			continue
		var b := neon_button(tr(names[i]), BUTTON, 22, 80)
		b.autowrap_mode = TextServer.AUTOWRAP_OFF
		b.clip_text = true
		b.resized.connect(_fit_button_text.bind(b))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		role(b, "nav")
		bare_button(b, BUTTON, i == active)  # §19f: tabs are bare text, the open one underlined
		# Was (a box per tab, 4-5 boxes on Records):
		# if i == active:
		# 	var on := neon_box(BUTTON, "pressed")
		# 	on.bg_color = Color(BUTTON, 0.45)
		# 	on.set_border_width_all(3)
		# 	for st in ["normal", "hover", "focus"]:
		# 		b.add_theme_stylebox_override(st, on)
		b.pressed.connect(show_records.bind(i))
		row.add_child(b)
	var q := neon_button("❓", BUTTON, 26, 80)  # How to Play is reachable from Records (STANDARDS §3)
	q.custom_minimum_size.x = maxf(80, tap_floor)
	q.autowrap_mode = TextServer.AUTOWRAP_OFF
	role(q, "icon")
	bare_button(q, BUTTON)  # §19f
	q.pressed.connect(_show_overlay.bind(null, "info"))
	row.add_child(q)
	return row

## The big number at the top of a Records tab (sports-broadcast style).
func _records_hero(value: String, caption: String) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	var big := label(value, 220, Color("ffe14d"), false, true)  # broadcast-huge (skill §3)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	big.add_theme_constant_override("outline_size", 14)
	big.resized.connect(func():  # never wider than the card (text scale 1.4)
		var fs := int(minf(220.0, big.get_viewport_rect().size.y * 0.15))  # Records fits one page at text size 1.4
		while fs > 60 and big.get_theme_font("font").get_string_size(big.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > big.size.x - 24.0:
			fs -= 10
		if big.get_theme_font_size("font_size") != fs:
			big.add_theme_font_size_override("font_size", fs))
	box.add_child(big)
	var cap := label(caption.to_upper(), 30, Color.WHITE, false, true)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(cap)
	return box

## Shrinks a one-line button's font until its text fits the button (text scale 1.4, long Spanish).
## Shrinks a wrapping label until its longest word fits one line (no mid-word breaks).
static func _fit_words(l: Control, fs: int) -> void:
	# one-line controls have their own fitter (_fit_button_text / _fit_one_line); two fitters on one
	# control resize each other forever (Color Sort stack overflow, 2026-12-07)
	if int(l.get("autowrap_mode")) == TextServer.AUTOWRAP_OFF or l.has_meta("fitting"):
		return
	l.set_meta("fitting", true)
	_fit_words_now(l, fs)
	l.remove_meta("fitting")

static func _fit_words_now(l: Control, fs: int) -> void:
	var font: Font = l.get_theme_font("font")
	var longest := ""
	for w in str(l.get("text")).split(" ", false):
		if font.get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > font.get_string_size(longest, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x:
			longest = w
	var room := l.size.x - 4.0
	if l is Button:
		var sb: StyleBox = l.get_theme_stylebox("normal")
		room -= (sb.content_margin_left + sb.content_margin_right) if sb else 16.0
	while fs > 10 and room > 0.0 and font.get_string_size(longest, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
		fs -= 1
	if l.get_theme_font_size("font_size") != fs:
		l.add_theme_font_size_override("font_size", fs)

static func _fit_button_text(b: Button) -> void:
	var font := b.get_theme_font("font")
	var fs := 22
	var sb := b.get_theme_stylebox("normal")
	var room := b.size.x - 8.0 - minf(sb.content_margin_left + sb.content_margin_right if sb else 12.0, 16.0)
	while fs > 9 and font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
		fs -= 1
	if b.get_theme_font_size("font_size") != fs:
		b.add_theme_font_size_override("font_size", fs)

func _records_on() -> bool:
	return bool(cfg.get("records", false))

## Puts the Records tab row (+ hero number) at the top of a tab's body.
func _records_head(box: VBoxContainer, tab: int, hero_value: String, hero_caption: String) -> void:
	if not _records_on():
		return
	box.add_child(_records_tabs(tab))
	if hero_value != "":
		box.add_child(_records_hero(hero_value, hero_caption))

func _register_kit_screens() -> void:
	if not _records_on():
		return
	register_screen("records", "records", null, null, show_records.bind(-1))
	register_screen("options", "options", null, null, _show_options)
	register_screen("pause", "pause", null, null, pause)
	register_screen("howto", "howto", null, null, _show_overlay.bind(null, "info"))

## A ⏸ button for the game's top bar, already wired to pause().
func pause_button(text: String = "⏸") -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(76, 64)
	b.add_theme_font_size_override("font_size", 30)
	b.pressed.connect(pause)
	return b

# ---------- helps (STANDARDS §17) ----------

static func _helps_all() -> Dictionary:
	var f := FileAccess.open(HELPS_PATH, FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}

## The hub's one "full access?" answer: an active hub subscription or the owner's comp list (the server
## reports both the same way). The app's Store keeps the last answer for offline play. False on apps
## without the store. `access_test` (0 / 1) is for tests, HUB_SUB=0/1 for runs from source; -1 = ask the Store.
static var access_test := -1

static func _store() -> Node:
	var loop := Engine.get_main_loop()
	return (loop as SceneTree).root.get_node_or_null("Store") if loop is SceneTree else null

static func full_access() -> bool:
	if access_test >= 0:
		return access_test == 1
	var env := OS.get_environment("HUB_SUB")
	if env != "" and OS.has_feature("editor"):   # runs from source only, never a shipped app
		return env == "1"
	var store := _store()
	return store != null and store.has_method("is_subscribed") and bool(store.is_subscribed())

## Standalone-tier games (owner 2026-12-23): does this player get only the DEMO of game `id`? The one
## question for both apps: the hub (no subscription, Store.demo) and the game's own Play app (not
## bought, solo.gd). False on hub apps older than 0.53.0 (they lock the whole game at the door).
## Lock with it: `if HomeKit.demo("death") and level > 3: home.open_full("death")`.
## Tests: demo_test = 1 / 0; HUB_DEMO=1 / 0 from source.
static var demo_test := -1

static func demo(id: String) -> bool:
	if demo_test >= 0:
		return demo_test == 1
	var env := OS.get_environment("HUB_DEMO")
	if env != "" and OS.has_feature("editor"):   # runs from source only, never a shipped app
		return env == "1"
	const SOLO := "res://scripts/common/solo.gd"
	if ResourceLoader.exists(SOLO):
		var solo = load(SOLO)
		if solo != null and solo.active():
			var n = solo.instance()
			return n == null or not n.unlocked()
	var store := _store()
	return store != null and store.has_method("demo") and bool(store.demo(id))

## How many helps this player holds when full: 1 (free) or 5 a day (subscriber).
static func help_max() -> int:
	if not daily_helps:
		return HELP_MAX_OLD
	return HELP_MAX_SUB if full_access() else HELP_MAX

static func _today() -> String:
	return Time.get_date_string_from_system()

## Helps this game can use now. Free: 1, unless one was used less than 12 h ago. Subscriber: 5 less the
## ones used today. A game never seen has them all. (Records written before 2026-12-23 carry "left":
## only their "stamp" counts now.)
static func helps_left(id: String) -> int:
	var r = _helps_all().get(id)
	if not r is Dictionary:
		return help_max()
	if not daily_helps:
		return _old_helps_left(r)
	if full_access():
		return clampi(HELP_MAX_SUB - (int(r.get("used", 0)) if str(r.get("day", "")) == _today() else 0), 0, HELP_MAX_SUB)
	var now := int(Time.get_unix_time_from_system())
	var stamp: int = mini(int(r.get("stamp", 0)), now)  # a clock set back counts from now
	return HELP_MAX if stamp <= 0 or now - stamp >= HELP_REFILL else 0

## The old pool: what was left at the last use, plus one per full 24 h since then, up to 3.
static func _old_helps_left(r: Dictionary) -> int:
	var now := int(Time.get_unix_time_from_system())
	var stamp: int = mini(int(r.get("stamp", 0)), now)  # a clock set back counts from now
	if stamp <= 0:
		return HELP_MAX_OLD
	return clampi(int(r.get("left", HELP_MAX_OLD)) + (now - stamp) / HELP_REFILL_OLD, 0, HELP_MAX_OLD)

## Seconds until the next help comes back (0 when one is there; old pool: when all are there).
static func help_wait(id: String) -> int:
	if not daily_helps:
		if helps_left(id) >= HELP_MAX_OLD:
			return 0
		var o: Dictionary = _helps_all().get(id, {})
		var t0 := int(Time.get_unix_time_from_system())
		return maxi(1, HELP_REFILL_OLD - (t0 - mini(int(o.get("stamp", t0)), t0)) % HELP_REFILL_OLD)
	if helps_left(id) > 0:
		return 0
	var now := int(Time.get_unix_time_from_system())
	if full_access():   # new ones at local midnight
		var t := Time.get_time_dict_from_system()
		return maxi(1, 86400 - (int(t.hour) * 3600 + int(t.minute) * 60 + int(t.second)))
	var r: Dictionary = _helps_all().get(id, {})
	return maxi(1, HELP_REFILL - (now - mini(int(r.get("stamp", now)), now)))

## Spends one help: false when none is left. Starts the 12 h clock (free) and counts it for today (subscriber).
static func use_help(id: String) -> bool:
	var n := helps_left(id)
	if n <= 0:
		return false
	var all := _helps_all()
	var r = all.get(id)
	var used: int = int(r.get("used", 0)) if r is Dictionary and str(r.get("day", "")) == _today() else 0
	all[id] = {"stamp": int(Time.get_unix_time_from_system()), "day": _today(), "used": used + 1}
	if not daily_helps:
		all[id] = {"left": n - 1, "stamp": int(Time.get_unix_time_from_system())}
	var f := FileAccess.open(HELPS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(all))
	return true

## Is there a hub subscription to offer this player? (Not to a subscriber, nor on an app without the store.)
static func can_offer() -> bool:
	var store := _store()
	return not full_access() and store != null and store.has_method("open_paywall") and store.has_method("enabled") and bool(store.enabled())

## The one quiet line for a free player who is out of helps ("" for subscribers and on apps with no
## hub offer to open, e.g. a standalone app).
static func help_offer_text() -> String:
	if not daily_helps or not can_offer():
		return ""
	return str(TranslationServer.translate("★ Subscribers get 5 helps a day. Tap to see."))

## "No helps left. Next help in 5 h 12 min." plus the subscriber line when there is one.
static func help_out_text(id: String) -> String:
	var t := str(TranslationServer.translate("No helps left.")) + " " + help_wait_text(id)
	var offer := help_offer_text()
	return t if offer == "" else t + "\n" + offer

## Opens the hub's subscription card (the 15-day trial lives there; prices come from Play) over the
## game, which waits behind it.
func open_help_offer() -> void:
	open_offer()

## The hub's card for a locked part of a standalone-tier game: names the game, offers the 15-day
## trial. `on_unlocked` runs once the subscription is live. In the game's own Play app it does
## nothing and returns false: show solo.gd's unlock card there.
func open_full(id: String, on_unlocked: Callable = Callable()) -> bool:
	var cat := get_node_or_null("/root/Catalog")
	var game = cat.get_game(id) if cat != null and cat.has_method("get_game") else {}
	if not can_offer() or not game is Dictionary or game.is_empty():
		return false
	open_offer(game, on_unlocked)
	return true

## The demo ends HERE, in the middle of play (owner 2026-12-24): saves, goes to the Landing and opens
## the card on it. Subscribed on the card = the saved game carries on. Same id as demo() / open_full().
const DEMO_CARD_META := "hub_demo_card"

func demo_home(id: String) -> void:
	get_tree().set_meta(DEMO_CARD_META, id)
	go_home()

func _check_demo_card() -> void:
	if not is_inside_tree() or not get_tree().has_meta(DEMO_CARD_META):
		return
	var id := str(get_tree().get_meta(DEMO_CARD_META))
	get_tree().remove_meta(DEMO_CARD_META)
	open_full(id, _demo_opened)

func _demo_opened() -> void:
	var p := str(cfg.get("save_path", ""))
	if p != "" and FileAccess.file_exists(p):
		_on_resume()

## The same card for any locked subscriber extra a free player taps (a look, a colour).
func open_offer(game: Dictionary = {}, on_unlocked: Callable = Callable()) -> void:
	var store := _store()
	var scene := get_tree().current_scene
	if not can_offer() or scene == null:
		return
	var before := scene.get_child_count()
	store.open_paywall(game, on_unlocked)
	if scene.get_child_count() <= before:
		return
	var was := get_tree().paused
	var mine := _paused_by_me
	get_tree().paused = true
	scene.get_child(scene.get_child_count() - 1).tree_exited.connect(_help_offer_closed.bind(was, mine))

func _help_offer_closed(was_paused: bool, was_mine: bool = false) -> void:
	if not is_inside_tree():
		return
	# Paused by the Landing, and the Landing has gone since (the player subscribed on the card and
	# the game started): pausing again would freeze it.
	get_tree().paused = was_paused and not (was_mine and not _paused_by_me)
	refresh_helps()

func _help_offer_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and help_offer_text() != "":
		if _help_toast != null:
			_help_toast.hide()
		open_help_offer()

## "Next help in 5 h 12 min" (translated), or "" when all are there.
static func help_wait_text(id: String) -> String:
	var s := help_wait(id)
	if s <= 0:
		return ""
	return str(TranslationServer.translate("Next help in %d h %d min.")) % [s / 3600, (s % 3600) / 60]

func _game_id() -> String:
	return str(consts.get("ID", cfg.get("id", "")))

## Runs a help: none left -> a toast with the wait; `action` returns false ->
## "nothing to help with" toast, nothing spent; true -> one help spent.
func try_help(action: Callable) -> bool:
	var id := _game_id()
	if helps_left(id) <= 0:
		help_toast(help_out_text(id), 3.0 if help_offer_text() == "" else 6.0)
		return false
	if not action.is_valid() or not action.call():
		help_toast(tr("No help needed right now."))
		return false
	use_help(id)
	refresh_helps()
	return true

## A 💡 button for the game's own bar showing the count; runs `action` (or
## cfg "helps"[0]) through try_help().
func help_button(text: String = "💡", action: Callable = Callable()) -> Button:
	if not action.is_valid():
		var hs: Array = cfg.get("helps", [])
		action = hs[0].get("action", Callable()) if not hs.is_empty() else Callable()
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(96, 64)
	b.add_theme_font_size_override("font_size", 28)
	b.pressed.connect(_on_bar_help.bind(action))
	_help_btns.append([b, text, true])
	refresh_helps()
	return b

## A game's own help button, built before the kit: the kit keeps its text as
## `text` + the count. Connect its pressed to `home.try_help(action)` yourself.
func track_help_button(b: Button, text: String = "💡") -> void:
	_help_btns.append([b, text, true])
	refresh_helps()

func _on_bar_help(action: Callable) -> void:
	try_help(action)

## Updates every help button's count (the kit does it on pause and after a help).
func refresh_helps() -> void:
	var id := _game_id()
	var n := helps_left(id)
	var keep: Array = []
	for e in _help_btns:
		if not is_instance_valid(e[0]):
			continue
		keep.append(e)
		var b: Button = e[0]
		if e[2]:  # the game's bar button: icon + count
			b.text = ("%s (%d)" if " " in str(e[1]) else "%s%d") % [tr(e[1]), n]
			b.tooltip_text = help_wait_text(id)
		elif n > 0:
			b.text = "%s  (%d)" % [tr(e[1]), n]
		else:
			b.text = "%s  · %s" % [tr(e[1]), _short_wait(help_wait(id))]
		b.modulate.a = 1.0 if n > 0 else 0.55
	_help_btns = keep

static func _short_wait(s: int) -> String:
	return "%dh %02dm" % [s / 3600, (s % 3600) / 60]

## A short message over the game (the pause menu's toast hides with it).
func help_toast(text: String, secs: float = 3.0) -> void:
	if _help_toast == null:
		_help_toast = label("", 26, WHITE, true, true)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(PANEL, 0.94)
		sb.border_color = Color(GOLD, 0.8)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(14)
		sb.set_content_margin_all(16)
		_help_toast.add_theme_stylebox_override("normal", sb)
		_help_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_help_toast.gui_input.connect(_help_offer_input)
		_help_toast.z_index = 100  # over the game's own dialogs (a game-over "❤ Extra life")
		add_child(_help_toast)
	var view := get_viewport_rect().size
	var w: float = minf(620.0, view.x - 48.0)
	_help_toast.text = text
	# only the out-of-helps toast with the subscriber line takes taps (it opens the hub offer)
	_help_toast.mouse_filter = Control.MOUSE_FILTER_STOP if help_offer_text() != "" and text.ends_with(help_offer_text()) else Control.MOUSE_FILTER_IGNORE
	_help_toast.custom_minimum_size = Vector2(w, 0)
	# a wrapping Label measures its height at its current width: give it the width first, or the
	# first toast (width 0) comes out as a tall, narrow box (audit 2026-12-14)
	_help_toast.size = Vector2(w, 0)
	_help_toast.reset_size()
	_help_toast.size = Vector2(w, _help_toast.get_minimum_size().y)
	_help_toast.position = Vector2((view.x - w) / 2.0, view.y * 0.72)
	_help_toast.visible = true
	_help_toast.modulate.a = 1.0
	move_child(_help_toast, get_child_count() - 1)
	var tw := create_tween()
	tw.tween_interval(secs)
	tw.tween_property(_help_toast, "modulate:a", 0.0, 0.4)
	tw.tween_callback(_help_toast.hide)

## The helps that get a pause-menu button: all of them, except one marked "pause": false (a Continue
## that lives on the game's own game-over card and runs through try_help()).
func _pause_helps() -> Array:
	var out: Array = []
	for h in cfg.get("helps", []):
		if bool(h.get("pause", true)):
			out.append(h)
	return out

func _on_pause_help(action: Callable) -> void:
	if helps_left(_game_id()) <= 0:
		_toast.text = help_out_text(_game_id())
		_toast.visible = true
		_toast.mouse_filter = Control.MOUSE_FILTER_STOP if help_offer_text() != "" else Control.MOUSE_FILTER_IGNORE
		if not _toast.gui_input.is_connected(_help_offer_input):
			_toast.gui_input.connect(_help_offer_input)
		return
	resume_play()
	try_help(action)

## A section heading in the kit's style, for a game's "extra" controls.
func section(text: String) -> Label:
	var l := _section(tr(text))
	if _opt_building:   # in ⚙ Options: in line with the kit's own rows
		var inset := StyleBoxEmpty.new()
		inset.content_margin_left = 14
		inset.content_margin_top = 8
		l.add_theme_stylebox_override("normal", inset)
	return l

## A row of toggle buttons for a game's own option (cfg "extra"): `names`
## are English, `current` the chosen index; `on_pick` gets the new index.
## Every row is the kit's one button colour; `_color` is kept for older callers.
func choice_row(names: Array, current: int, on_pick: Callable, _color: Color = CYAN) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var group := ButtonGroup.new()
	for i in names.size():
		var b := neon_button(tr(str(names[i])), BUTTON, 26 if _records_on() else 24, 80 if _records_on() else 62)
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == current
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# _style_toggle(b, BUTTON)  # was: a box per choice (Options went over the §19f budget)
		bare_button(b, _ink_colour() if _opt_building else BUTTON)  # §19f: bare text, the picked one coloured and underlined
		b.pressed.connect(on_pick.bind(i))
		row.add_child(b)
	return row

## The stock stack's dominant button: Resume, else Quick Play, else the first way to play.
func _dress_stack() -> void:
	if home == null or resume_btn == null or quick_btn == null or resume_btn.get_parent() == null:
		return
	var box := resume_btn.get_parent()
	var main: Button = null
	for n in box.get_children():
		if n.get_index() >= resume_btn.get_index() and n is Button and n.visible and n != _more_toggle:
			main = n
			break
	for n in box.get_children():
		if n is Button and n != main and n.has_node("PlayPlate"):
			n.get_node("PlayPlate").free()
			style_button(n, BUTTON)
	if main != null:
		# The one main button is never the thinnest row; "Play / 7 ways to play" gets room for both lines.
		var fs := main.get_theme_font_size("font_size")
		var tall: float = fs * (3.4 if "\n" in main.text else 2.2) + 24.0
		if main.size.x > 120.0:   # a long second line wraps: room for every line
			tall = maxf(tall, main.get_theme_font("font").get_multiline_string_size(main.text, HORIZONTAL_ALIGNMENT_CENTER, main.size.x - 60.0, fs).y + fs * 0.6 + 24.0)
		main.custom_minimum_size.y = maxf(main.custom_minimum_size.y, tall)
		dress_play(main)

# ---------- the Landing's PLAY button (owner 2026-12-29: STANDARDS §9.8, no more one green button) ----------

## The looks a Landing's PLAY / Resume button can take. A game picks one with cfg "play_look"
## (cfg "play_color" for its colour); without it, the look and colour come from the game's id, so
## games differ on their own. "own" = the game draws its button itself.
## The second list (2026-12-31, UX sweep) are things out of the games' own worlds: pick the one that fits.
const PLAY_LOOKS := ["ticket", "arrow", "ribbon", "slash", "keycap", "plaque", "brush", "chevrons", "medal",
	"chip", "card", "plank", "stone", "pencil", "tiles", "bubble", "neon", "bulbs", "scroll", "hazard", "pixel",
	"candy", "die", "gem", "wave", "flag", "target", "chalk", "patch", "rope", "paper", "bolt", "planet", "leaf",
	"bone", "hud", "domino", "brick", "book", "crown", "bar", "kerb", "film", "carton", "piece", "bullet", "coffin", "buzzer", "cell", "gostone", "rack",
	"fan", "heart", "fish", "hexes", "photo", "marble", "candle", "wheel", "grid", "path", "clue", "pads", "synapse", "cord", "flame", "cup", "lamps", "recall", "mahjong", "seeds", "dots", "signpost", "pair", "mine", "tee", "sonar", "palette", "pool", "pyramid", "discs", "signal", "scope", "lily", "asteroid", "helm", "cloud", "pig", "calc", "flaps", "snake", "jet", "planchette", "warp", "nine", "tank", "arcana", "lodge", "pipe", "wire", "rungs", "bonfire", "portal", "discs3", "xo", "ringed", "web", "slabs", "peaks", "chain"]
## Only these nine are ever picked by themselves; the others are chosen for a game (cfg "play_look").
const PLAY_AUTO := 9
const PLAY_COLOURS := [Color("ff8a2a"), Color("ff4d5e"), Color("ec4fa8"), Color("9b4dff"), Color("2aa8ff"), Color("17c3c9"), Color("ffc533")]

func play_look() -> String:
	var want: String = str(cfg.get("play_look", ""))
	if want == "own" or PLAY_LOOKS.has(want):
		return want
	return PLAY_LOOKS[absi(_game_id().hash()) % PLAY_AUTO]

## The PLAY colour for thin things on the near-black Options page: a dark one is made light enough to read.
func _ink_colour() -> Color:
	var c := play_colour()
	return Color.from_hsv(c.h, minf(c.s, 0.7), maxf(c.v, 0.9)) if c.get_luminance() < 0.32 else c

func play_colour() -> Color:
	if cfg.has("play_color"):
		return cfg.play_color
	var c: Color = cfg.get("menu_color", accent)
	# The game's own colour, unless it has none (the kit's cyan), is greyish, or is the old green.
	if c != CYAN and c.s > 0.35 and c.v > 0.4 and (c.h < 0.2 or c.h > 0.47):
		return c
	return PLAY_COLOURS[absi((_game_id() + "*").hash()) % PLAY_COLOURS.size()]

## Gives the Landing's one dominant button its look. Safe to call again after a restyle.
func dress_play(b: Button) -> void:
	if cfg.has("play_dress"):   # cfg "play_dress": func(button) -- the game dresses its own (Landing, Start, Resume)
		cfg.play_dress.call(b)
		return
	var look := play_look()
	if look != "own":
		dress_button(b, look, play_colour())
		b.get_node("PlayPlate").colors = cfg.get("play_colors", [])
		if look in ["neon", "jet", "slabs"] and bool(cfg.get("retro", false)):   # the retro filter paints a tinted fill and tinted words one flat colour
			b.get_node("PlayPlate").dark = true
			for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
				b.add_theme_color_override(k, Color.WHITE)

## The result card's main action (Play Again, Next Level...) wears it too, in every game with a look of its
## own: the one button of the card that has a box (§19f), found by its words. cfg "result_own": true = leave them.
const RESULT_WORDS := ["Play Again", "Play again", "Next Level", "Next level", "Try Again", "Try again", "New Game", "Retry", "Rematch", "REMATCH", "Next contract", "Continue",
	"Next puzzle", "Next Puzzle", "Next hand", "Next Hand", "New deal", "Next round", "New round", "NEXT RACE", "NEXT CUP", "Next picture",
	"Next maze", "Next hole", "Next battle", "Next mission", "Next night", "New night", "Another word", "Another reading", "Next word"]

func _on_game_node(n: Node) -> void:
	if n is Button:
		_dress_result.call_deferred(n)

func _dress_results(n: Node) -> void:
	for c in n.get_children():
		if c is Button:
			_dress_result(c)
		if c != self:
			_dress_results(c)

func _dress_result(b: Variant) -> void:
	if not is_instance_valid(b) or not b.is_inside_tree() or b.has_node("PlayPlate"):
		return
	if not (cfg.has("play_look") or cfg.has("play_dress")) or bool(cfg.get("result_own", false)) or not get_parent().is_ancestor_of(b):
		return
	if b.flat or b.toggle_mode or b.get_theme_stylebox("normal") is StyleBoxEmpty:
		return
	var t: String = b.text.lstrip("▶↺⟲↻🔁⏭🌙🔮❤️ ")
	# "Start": a setup screen of the game's own. "I'm ready": pass-the-phone games.
	var start := t.strip_edges().to_upper() in [tr("Start").to_upper(), tr("I'm ready").to_upper()]
	if is_ancestor_of(b) and not start:   # the kit dresses its own; a game's overlay (_overlay) may hold a Start
		return
	if not b.has_meta("go") and not start and not RESULT_WORDS.any(func(w): return t.to_upper().begins_with(tr(w).to_upper())):
		return
	var h := 84.0 if get_viewport_rect().size.y >= 620.0 else 56.0   # a low window (large text) keeps the row low
	b.custom_minimum_size = Vector2(maxf(b.custom_minimum_size.x, 230.0), maxf(b.custom_minimum_size.y, h))
	dress_play(b)

static func dress_button(b: Button, look: String, color: Color) -> void:
	var plate: Control = b.get_node_or_null("PlayPlate")
	if plate == null:
		plate = _PlayPlate.new()
		plate.name = "PlayPlate"
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plate.show_behind_parent = true
		b.add_child(plate)
		plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		b.draw.connect(plate.queue_redraw)
	plate.look = look
	plate.color = color
	plate.queue_redraw()
	var h := maxf(b.size.y, b.custom_minimum_size.y)
	var left: float = {"medal": h + 8.0, "slash": 44.0, "ticket": 34.0, "ribbon": 40.0, "chevrons": 52.0,
		"chip": h + 10.0, "piece": h + 10.0, "gostone": h + 10.0, "rack": h * 0.92, "fan": h * 1.25, "fish": h * 0.84, "grid": h * 1.12, "path": h * 1.55, "clue": h * 1.22, "pads": h + 8.0, "synapse": h * 1.05, "cord": h * 0.95, "flame": h * 0.5, "cup": h * 1.3, "lamps": h * 1.25, "recall": h * 1.25, "mahjong": h * 0.95, "seeds": h * 1.15, "dots": h * 0.95, "signpost": h * 0.5, "pair": h * 1.3, "mine": h * 1.1, "tee": h * 0.95, "sonar": h * 1.05, "palette": h * 1.35, "pool": h * 0.9, "pyramid": h * 1.35, "discs": h * 1.35, "signal": h * 1.25, "scope": h * 1.1, "lily": h * 1.3, "asteroid": h * 1.15, "helm": h * 1.1, "cloud": h * 0.6, "pig": h * 1.15, "calc": h * 1.15, "flaps": h * 0.4, "snake": h * 1.1, "jet": h * 1.25, "planchette": h * 1.1, "warp": h * 1.0, "nine": h * 1.15, "tank": h * 1.35, "arcana": h * 1.0, "lodge": h * 1.15, "pipe": h * 0.9, "wire": h * 0.9, "rungs": h * 0.55, "bonfire": h * 1.1, "portal": h * 1.1, "discs3": h * 1.2, "xo": h * 1.15, "ringed": h * 0.85, "web": h * 1.1, "slabs": h * 1.2, "peaks": h * 1.45, "chain": h * 1.35, "hexes": h * 1.25, "photo": h * 1.0, "marble": h + 10.0, "candle": h * 0.62, "wheel": h + 10.0, "heart": h * 1.05, "die": h + 6.0, "planet": h * 1.25 + 8.0, "target": h + 10.0, "pencil": h * 0.55, "scroll": 44.0, "hazard": 54.0,
		"bone": h * 0.5, "leaf": h * 0.5, "bolt": 44.0, "domino": h * 0.72, "book": 46.0, "gem": h * 0.34, "bar": h * 0.32, "card": h * 0.4,
		"paper": 50.0, "hud": 34.0, "carton": 58.0, "bullet": h * 0.32, "coffin": h * 0.42, "buzzer": h * 0.4, "cell": h * 1.0}.get(look, 24.0)
	var right: float = {"arrow": h * 0.4 + 10.0, "ticket": 64.0, "ribbon": 40.0, "chevrons": 52.0, "slash": 30.0, "flame": h * 0.5, "seeds": h * (1.15 if h < 90.0 else 0.4), "dots": h * 0.95, "signpost": h * 0.6, "pool": h * 0.9, "tee": h * 0.8, "jet": h * 0.3, "pipe": h * 0.6, "wire": h * 0.9, "rungs": h * 0.55, "arcana": h * 0.5, "ringed": h * 0.85, "warp": h * 0.3, "cloud": h * 0.6, "snake": h * 0.5, "lily": h * 0.6,
		"pencil": h * 0.85, "scroll": 44.0, "hazard": 54.0, "flag": h * 0.95, "bone": h * 0.5, "leaf": h * 0.5, "bolt": 44.0,
		"domino": h * 0.72, "gem": h * 0.34, "bar": h * 0.32, "card": h * 0.4, "hud": 34.0, "carton": 58.0, "bullet": h * 0.95, "coffin": h * 0.95, "buzzer": h * 0.4, "cell": h * 0.45, "rack": h * 0.92, "fish": h * 0.88, "grid": h * 0.62, "hexes": h * 0.3, "photo": h * 0.3, "heart": h * 0.3}.get(look, 24.0)
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		var sb := StyleBoxEmpty.new()
		sb.content_margin_left = left
		sb.content_margin_right = right
		sb.content_margin_top = {"crown": h * 0.2, "flame": h * 0.24, "cloud": h * 0.22, "flaps": h * 0.24, "snake": h * 0.14, "film": h * 0.14, "kerb": h * 0.1}.get(look, 4.0)
		sb.content_margin_bottom = h * 0.26 if look in ["crown", "coffin", "cell", "photo", "heart", "hexes", "fish", "gostone", "rack", "grid", "path", "clue", "pads", "synapse", "cord", "flame", "cup", "lamps", "recall", "mahjong", "seeds", "dots", "signpost", "pair", "mine", "tee", "sonar", "palette", "pool", "pyramid", "discs", "signal", "scope", "lily", "asteroid", "helm", "cloud", "pig", "calc", "flaps", "snake", "jet", "planchette", "warp", "nine", "tank", "arcana", "lodge", "pipe", "wire", "rungs", "bonfire", "portal", "discs3", "xo", "ringed", "web", "slabs", "peaks", "chain", "fan", "marble", "candle", "wheel"] and b.get_children().any(func(k): return k is Label and k.visible) else {"keycap": 10.0, "film": h * 0.14, "kerb": h * 0.1, "target": h * 0.16, "wave": 0.0, "buzzer": h * 0.24}.get(look, 4.0)
		b.add_theme_stylebox_override(st, sb)
	if look in ["medal", "chip", "hexes", "pads", "dots", "pool", "lily", "web"] and b.text.begins_with("▶"):   # they carry a triangle of their own
		b.text = b.text.trim_prefix("▶").strip_edges()
	var bare := look in ["chevrons", "medal", "chip", "piece", "die", "planet", "target", "neon", "hud", "chalk", "path", "pads", "cord", "dots", "fan", "marble", "candle", "wheel"]  # text on the background itself
	var ink := Color.WHITE if bare or color.get_luminance() < 0.55 else Color("14121c")
	match look:
		"card", "domino", "bone":  # ivory things
			ink = color.darkened(0.45) if color.get_luminance() > 0.35 else color
		"paper":
			ink = Color("1d2a5c")
		"clue", "mahjong", "nine", "ringed":
			ink = Color("23262f")
		"scroll", "carton", "gostone":
			ink = Color("3a2310")
		"neon":
			ink = color.lerp(Color.WHITE, 0.55)
		"plank", "stone", "brick", "book", "coffin", "hazard", "kerb", "film", "bulbs", "buzzer", "cell", "rack", "fish", "hexes", "photo", "heart", "grid", "flame", "cup", "lamps", "recall", "seeds", "signpost", "pair", "mine", "sonar", "pool", "tee", "discs", "signal", "scope", "asteroid", "helm", "calc", "flaps", "snake", "lily", "pyramid", "jet", "planchette", "warp", "tank", "arcana", "lodge", "pipe", "wire", "rungs", "bonfire", "portal", "discs3", "xo", "web", "slabs", "peaks", "chain":  # drawn darker than the colour itself
			ink = Color("fff6e0")
	var hide := look == "tiles"  # the plate writes the word itself, a letter to a tile
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, Color(ink, 0.0) if hide else ink)
	for c in b.get_children():
		if c is Label:   # the small line under PLAY ("Normal", "Level 12")
			c.add_theme_color_override("font_color", Color(ink, 0.9))
			if look in ["photo", "heart", "hexes", "fish", "gostone", "rack", "grid", "path", "clue", "pads", "synapse", "cord", "flame", "cup", "lamps", "recall", "mahjong", "seeds", "dots", "signpost", "pair", "mine", "tee", "sonar", "palette", "pool", "pyramid", "discs", "signal", "scope", "lily", "asteroid", "helm", "cloud", "pig", "calc", "flaps", "snake", "jet", "planchette", "warp", "nine", "tank", "arcana", "lodge", "pipe", "wire", "rungs", "bonfire", "portal", "discs3", "xo", "ringed", "web", "slabs", "peaks", "chain", "fan", "marble", "candle", "wheel"] and not c.has_meta("shifted"):   # under the word, inside the shape
				c.set_meta("shifted", true)
				c.offset_left += left
				c.offset_right -= right
				c.offset_top -= h * 0.10
				c.offset_bottom -= h * 0.10
			if look in ["bullet", "coffin"] and not c.has_meta("shifted"):   # both lines stand on the brass / the lid, not under the tip / cross
				c.set_meta("shifted", true)
				c.offset_right -= h * (0.63 if look == "bullet" else 0.53)
				if look == "coffin":   # the lid ends higher at the foot
					c.offset_top -= h * 0.11
					c.offset_bottom -= h * 0.11
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.0 if hide else 0.85) if ink.get_luminance() > 0.5 else Color(1, 1, 1, 0.25))
	b.add_theme_constant_override("outline_size", 0 if hide else (10 if bare else 4))
	if b.has_meta("go"):
		b.clip_text = true   # a carousel screen gives it its width: long words shrink, they never push it wider
	_fit_dressed(b, left + right)
	var fit := _fit_dressed.bind(b, left + right)
	if not b.has_meta("fitted"):
		b.set_meta("fitted", true)
		b.resized.connect(fit)
		b.theme_changed.connect(fit)   # a menu may set the letter size after the button's size

## The words of a dressed button never run off its shape: smaller letters when they would.
static func _fit_dressed(b: Button, margins: float) -> void:
	if b.size.x < 60.0 or b.autowrap_mode != TextServer.AUTOWRAP_OFF:
		return
	var font := b.get_theme_font("font")
	var fs := b.get_theme_font_size("font_size")
	if b.has_meta("fit_to") and int(b.get_meta("fit_to")) == fs:
		fs = int(b.get_meta("fit_from"))
	var want := fs
	var box := b.get_theme_stylebox("normal")   # the margins as they are now (a menu may have dressed it again, taller)
	var room := b.size.x - (box.content_margin_left + box.content_margin_right if box else margins) - 4.0
	if b.icon != null:
		room -= minf(b.icon.get_width(), float(b.get_theme_constant("icon_max_width")) if b.get_theme_constant("icon_max_width") > 0 else INF) + b.get_theme_constant("h_separation")
	if b.get_children().any(func(k): return k is Label and k.visible and k.has_meta("shifted")):
		fs = mini(fs, int(b.size.y * 0.40))   # two lines share the shape
	while fs > 16:
		var w := 0.0
		for line in b.text.split("\n"):
			w = maxf(w, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
		if w <= room:
			break
		fs -= 1
	b.set_meta("fit_from", want)
	b.set_meta("fit_to", fs)
	if b.get_theme_font_size("font_size") != fs:
		b.add_theme_font_size_override("font_size", fs)

## Draws the shape behind a dressed PLAY button (a handful of polygons, redrawn only on state change).
class _PlayPlate extends Control:
	var dark := false   # neon, jet or slabs in a retro-filter game: a near-black fill
	var look := "ticket"
	var colors: Array = []   # "tiles": a colour per letter (cfg "play_colors"), else all the same
	var color := Color("ff8a2a")

	func _pts(list: Array, off: Vector2 = Vector2.ZERO) -> PackedVector2Array:
		var out := PackedVector2Array()
		for p in list:
			out.append((p as Vector2) + off)
		return out

	func _shape(list: Array, fill: Color, off: Vector2 = Vector2.ZERO) -> void:
		var pts := _pts(list, off)
		draw_colored_polygon(pts, fill)
		pts.append(pts[0])
		draw_polyline(pts, fill.lightened(0.25), 1.5, true)

	func _draw() -> void:
		var b := get_parent() as Button
		if b == null or size.x < 8.0 or size.y < 8.0:
			return
		var down := b.get_draw_mode() in [BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED]
		var w := size.x
		var h := size.y
		var c := color.darkened(0.18) if down else color
		var shade := color.darkened(0.55)
		var drop := Vector2(0, 2 if down else 6)
		var sink := Vector2(0, 4 if down else 0)
		match look:
			"ticket":  # a stub with a bitten notch each side and a perforation
				var r := h * 0.17
				var pts: Array = [Vector2(0, 0), Vector2(w, 0)]
				for i in 9:
					var a := lerpf(-PI / 2.0, -PI * 1.5, i / 8.0)
					pts.append(Vector2(w, h * 0.5) + Vector2(cos(a), sin(a)) * r)
				pts.append_array([Vector2(w, h), Vector2(0, h)])
				for i in 9:
					var a := lerpf(PI / 2.0, -PI / 2.0, i / 8.0)
					pts.append(Vector2(0, h * 0.5) + Vector2(cos(a), sin(a)) * r)
				_shape(pts, shade, drop)
				_shape(pts, c)
				for i in 7:
					var y := h * (0.08 + 0.13 * i)
					draw_line(Vector2(w - 52, y), Vector2(w - 52, y + h * 0.07), Color(shade, 0.8), 3.0)
			"arrow":
				var tip := h * 0.42
				var pts: Array = [Vector2(0, 0), Vector2(w - tip, 0), Vector2(w, h * 0.5), Vector2(w - tip, h), Vector2(0, h)]
				_shape(pts, shade, drop)
				_shape(pts, c, sink * 0.5)
			"ribbon":  # swallowtail banner with folded ends behind
				var t := 26.0
				for side in [0.0, 1.0]:
					var x := 0.0 if side == 0.0 else w
					var d := 1.0 if side == 0.0 else -1.0
					_shape([Vector2(x - d * 16, h * 0.24), Vector2(x + d * 34, h * 0.24), Vector2(x + d * 34, h * 1.1),
						Vector2(x - d * 16, h * 1.1), Vector2(x + d * 2, h * 0.67)], shade)
				_shape([Vector2(t, 0), Vector2(w - t, 0), Vector2(w - t, h * 0.9), Vector2(t, h * 0.9)], c, sink)
				draw_line(Vector2(t + 6, h * 0.1) + sink, Vector2(w - t - 6, h * 0.1) + sink, Color(1, 1, 1, 0.45), 2.0)
				draw_line(Vector2(t + 6, h * 0.8) + sink, Vector2(w - t - 6, h * 0.8) + sink, Color(1, 1, 1, 0.45), 2.0)
			"slash":  # a leaning block with speed lines behind it
				var k := h * 0.36
				var pts: Array = [Vector2(28 + k, 0), Vector2(w, 0), Vector2(w - k, h), Vector2(28, h)]
				_shape(pts, shade, Vector2(8, 6))
				_shape(pts, c, sink * 0.5)
				for i in 3:
					var y := h * (0.26 + 0.25 * i)
					draw_line(Vector2(i * 7.0, y), Vector2(20 + k * (1.0 - y / h), y), color, 5.0)
			"keycap":  # a fat key that sinks under the finger
				var base := StyleBoxFlat.new()
				base.bg_color = shade
				base.set_corner_radius_all(16)
				draw_style_box(base, Rect2(0, 8, w, h - 8))
				var top := StyleBoxFlat.new()
				top.bg_color = c
				top.set_corner_radius_all(16)
				top.border_width_top = 3
				top.border_color = color.lightened(0.45)
				draw_style_box(top, Rect2(3, 6 if down else 0, w - 6, h - 12))
			"plaque":  # cut corners, an inner line, four rivets
				var k := h * 0.26
				var pts: Array = [Vector2(k, 0), Vector2(w - k, 0), Vector2(w, k), Vector2(w, h - k),
					Vector2(w - k, h), Vector2(k, h), Vector2(0, h - k), Vector2(0, k)]
				_shape(pts, shade, drop)
				_shape(pts, c)
				var inner := PackedVector2Array()
				for p in pts:
					inner.append((p as Vector2).move_toward(Vector2(clampf(p.x, k, w - k), h * 0.5), 7.0))
				inner.append(inner[0])
				draw_polyline(inner, Color(shade, 0.85), 2.0, true)
				for p in [Vector2(k, 14), Vector2(w - k, 14), Vector2(k, h - 14), Vector2(w - k, h - 14)]:
					draw_circle(p, 3.5, color.lightened(0.6))
			"brush":  # a rough painted stroke
				var top_y := [0.14, 0.02, 0.1, 0.0, 0.07, 0.01, 0.12, 0.04, 0.16]
				var bot_y := [0.9, 0.99, 0.88, 0.96, 0.9, 1.0, 0.86, 0.95, 0.8]
				var pts: Array = []
				for i in 9:
					pts.append(Vector2(8 + (w - 30) * i / 8.0, h * top_y[i]))
				pts.append_array([Vector2(w, h * 0.3), Vector2(w - 18, h * 0.46), Vector2(w - 2, h * 0.62)])
				for i in range(8, -1, -1):
					pts.append(Vector2(20 + (w - 32) * i / 8.0, h * bot_y[i]))
				pts.append_array([Vector2(0, h * 0.72), Vector2(16, h * 0.55), Vector2(2, h * 0.34)])
				_shape(pts, c, sink * 0.5)
				draw_line(Vector2(w * 0.55, h * 0.93), Vector2(w * 0.97, h * 0.86), Color(color, 0.7), 4.0)
			"chevrons":  # no plate: big words between arrows, a glowing line under them
				for i in 3:
					var a := Color(c, 0.35 + 0.3 * i)
					for side in [-1.0, 1.0]:
						var x: float = w * 0.5 + side * (w * 0.5 - 40 + i * 14)
						draw_polyline(PackedVector2Array([Vector2(x + side * 9, h * 0.3), Vector2(x - side * 3, h * 0.5),
							Vector2(x + side * 9, h * 0.7)]), a, 5.0, true)
				draw_line(Vector2(56, h - 6), Vector2(w - 56, h - 6), Color(c, 0.25), 12.0)
				draw_line(Vector2(56, h - 6), Vector2(w - 56, h - 6), c, 4.0)
			"medal":  # a round play disc, the word beside it
				var r := h * 0.48
				var mid := Vector2(r + 2, h * 0.5) + sink * 0.5
				draw_circle(mid + drop, r, shade)
				draw_circle(mid, r, c)
				draw_arc(mid, r - 7, 0, TAU, 40, Color(1, 1, 1, 0.5), 2.0, true)
				draw_colored_polygon(PackedVector2Array([mid + Vector2(-r * 0.24, -r * 0.4),
					mid + Vector2(r * 0.46, 0), mid + Vector2(-r * 0.24, r * 0.4)]), Color.WHITE)
				draw_line(Vector2(h + 14, h * 0.86), Vector2(w - 8, h * 0.86), c, 4.0)
			"chip":  # a casino chip, the word on a dark strip of table
				var r := h * 0.48
				var mid := Vector2(r + 2, h * 0.5) + sink * 0.5
				_round(Rect2(r, h * 0.14, w - r, h * 0.72), Color(0, 0, 0, 0.55), h * 0.36)
				draw_circle(mid + drop, r, shade)
				draw_circle(mid, r, c)
				for i in 8:
					var a := TAU * i / 8.0
					var pts: Array = []
					for q in [[-0.17, 1.0], [0.17, 1.0], [0.17, 0.78], [-0.17, 0.78]]:
						pts.append(mid + Vector2(cos(a + q[0]), sin(a + q[0])) * r * q[1])
					draw_colored_polygon(_pts(pts), Color("fff8e8"))
				draw_circle(mid, r * 0.66, Color("fff8e8"))
				draw_circle(mid, r * 0.6, c)
				_tri(mid, r * 0.42, Color("fff8e8"))
			"piece":  # a turned draughts piece, crowned, the word on a dark strip of board
				var r := h * 0.48
				var mid := Vector2(r + 2, h * 0.5 - 2.0) + sink * 0.5
				_round(Rect2(r, h * 0.14, w - r, h * 0.72), Color(0, 0, 0, 0.55), h * 0.2)
				draw_circle(mid + Vector2(0, h * 0.09), r * 0.96, shade)
				draw_circle(mid, r * 0.96, c)
				draw_circle(mid, r * 0.80, c.darkened(0.28))
				draw_circle(mid, r * 0.74, c.lightened(0.06))
				draw_arc(mid, r * 0.88, PI * 1.05, PI * 1.75, 20, Color(1, 1, 1, 0.45), 3.0, true)
				draw_colored_polygon(_pts([Vector2(-0.42, 0.30), Vector2(-0.46, -0.22), Vector2(-0.20, 0.02), Vector2(0.0, -0.38),
					Vector2(0.20, 0.02), Vector2(0.46, -0.22), Vector2(0.42, 0.30)].map(func(p): return p * r), mid), Color("ffd66b"))
			"fan":  # a hand of three cards, the word on a dark strip
				var y0 := h * 0.5 + sink.y * 0.5
				_round(Rect2(h * 0.6, h * 0.14, w - h * 0.6, h * 0.72), Color(0, 0, 0, 0.5), h * 0.14)
				draw_rect(Rect2(h * 1.2, h * 0.84, w - h * 1.3, 3), c)
				var cw := h * 0.52
				var ch := h * 0.78
				for i in 3:
					draw_set_transform(Vector2(h * (0.36 + 0.24 * i), y0 + absf(i - 1.0) * h * 0.05), (i - 1) * 0.26)
					_round(Rect2(-cw / 2.0 + 2, -ch / 2.0 + 4, cw, ch), Color(0, 0, 0, 0.35), 7)
					_round(Rect2(-cw / 2.0, -ch / 2.0, cw, ch), Color("fffaf0"), 7)
					_frame(Rect2(-cw / 2.0 + 1, -ch / 2.0 + 1, cw - 2, ch - 2), c if i == 2 else c.lerp(Color("fffaf0"), 0.5), 2.0, 6)
					if i == 2:
						_heart(Vector2(0, -h * 0.02), h * 0.13, Color("d92b3a"))
					elif i == 0:
						_heart(Vector2(-cw * 0.28, -ch * 0.30), h * 0.055, Color("d92b3a"))
					else:   # a spade: a heart upside down on a foot
						var sp := Vector2(-cw * 0.24, -ch * 0.29)
						var s := h * 0.06
						draw_circle(sp + Vector2(-s * 0.5, s * 0.3), s * 0.56, Color("22222c"))
						draw_circle(sp + Vector2(s * 0.5, s * 0.3), s * 0.56, Color("22222c"))
						draw_colored_polygon(_pts([Vector2(-s, s * 0.1), Vector2(0, -s * 1.1), Vector2(s, s * 0.1), Vector2(0, s * 0.5)], sp), Color("22222c"))
						_tri_up(sp + Vector2(0, s * 1.0), s * 0.6, Color("22222c"))
				draw_set_transform(Vector2.ZERO)
			"clue":  # a cross-sums clue square (two sums over a diagonal), then a run of white squares
				_round(Rect2(drop, Vector2(w, h)), shade, 6)
				_round(Rect2(sink, Vector2(w, h)), Color("fffdf4"), 6)
				var sq := Rect2(sink, Vector2(h, h))
				_round(sq, Color("23262f"), 6)
				draw_colored_polygon(PackedVector2Array([sq.position + Vector2(h * 0.1, h * 0.04), sq.position + Vector2(h * 0.96, h * 0.04), sq.position + Vector2(h * 0.96, h * 0.9)]), c)
				draw_line(sq.position + Vector2(h * 0.05, h * 0.05), sq.end - Vector2(h * 0.05, h * 0.05), Color("fffdf4"), 3.0, true)
				draw_string(ThemeDB.fallback_font, sq.position + Vector2(h * 0.46, h * 0.42), "9", HORIZONTAL_ALIGNMENT_CENTER, h * 0.5, int(h * 0.32), Color("14121c") if c.get_luminance() > 0.45 else Color.WHITE)
				draw_string(ThemeDB.fallback_font, sq.position + Vector2(h * 0.02, h * 0.88), "16", HORIZONTAL_ALIGNMENT_CENTER, h * 0.56, int(h * 0.32), Color.WHITE)
				var gx := h * 2.0
				while gx < w - 6.0:
					draw_line(Vector2(gx, 4) + sink, Vector2(gx, h - 4) + sink, Color(0.1, 0.1, 0.14, 0.13), 2.0)
					gx += h
			"pads":  # four coloured pads round a button (Simon says), the word on a dark strip
				var r := h * 0.48
				var mid := Vector2(r + 2, h * 0.5) + sink * 0.5
				_round(Rect2(r, h * 0.14, w - r, h * 0.72), Color(0, 0, 0, 0.5), h * 0.36)
				draw_rect(Rect2(h * 1.1, h * 0.82, w - h * 1.4, 3), c)
				draw_circle(mid + Vector2(0, 4), r, Color(0, 0, 0, 0.45))
				draw_circle(mid, r, Color("15161c"))
				var pad := [Color("e8413c"), Color("2f7de8"), Color("f7c92e"), Color("2fb457")]
				for i in 4:
					draw_arc(mid, r * 0.64, TAU * i / 4.0 - PI / 2.0 + 0.1, TAU * (i + 1) / 4.0 - PI / 2.0 - 0.1, 14, pad[i], r * 0.44, true)
				_tri(mid, r * 0.22, Color("fff6e0"))
			"jet":  # a fighter crossing the night, its trail under the word
				_round(Rect2(Vector2(h * 0.3, h * 0.14) + drop, Vector2(w - h * 0.3, h * 0.72)), shade, 8)
				_round(Rect2(Vector2(h * 0.3, h * 0.14) + sink, Vector2(w - h * 0.3, h * 0.72)), c.darkened(0.88 if dark else 0.68), 8)
				_frame(Rect2(Vector2(h * 0.3, h * 0.14) + sink, Vector2(w - h * 0.3, h * 0.72)), c, 3.0, 8)
				for i in 3:
					draw_line(Vector2(h * 1.2, h * (0.3 + 0.2 * i)) + sink, Vector2(w - h * (0.3 + 0.3 * ((i + 1) % 2)), h * (0.3 + 0.2 * i)) + sink, Color(c, 0.22), 3.0, true)
				var jp := Vector2(h * 0.62, h * 0.5) + sink
				draw_colored_polygon(PackedVector2Array([jp + Vector2(-h * 0.36, -h * 0.07), jp + Vector2(-h * 0.62, 0), jp + Vector2(-h * 0.36, h * 0.07)]), Color("ffb42e"))
				draw_colored_polygon(PackedVector2Array([jp + Vector2(h * 0.12, 0), jp + Vector2(-h * 0.26, -h * 0.46), jp + Vector2(-h * 0.38, -h * 0.46), jp + Vector2(-h * 0.2, 0), jp + Vector2(-h * 0.38, h * 0.46), jp + Vector2(-h * 0.26, h * 0.46)]), c.darkened(0.15))
				draw_colored_polygon(PackedVector2Array([jp + Vector2(h * 0.52, 0), jp + Vector2(h * 0.2, -h * 0.1), jp + Vector2(-h * 0.36, -h * 0.09), jp + Vector2(-h * 0.36, h * 0.09), jp + Vector2(h * 0.2, h * 0.1)]), Color("dfe6f2"))
				draw_colored_polygon(PackedVector2Array([jp + Vector2(h * 0.34, 0), jp + Vector2(h * 0.16, -h * 0.055), jp + Vector2(h * 0.04, 0), jp + Vector2(h * 0.16, h * 0.055)]), Color("2a6ad0"))
			"planchette":  # the pointer of a spirit board on old wood
				_round(Rect2(drop, Vector2(w, h)), shade.darkened(0.4), h * 0.2)
				_round(Rect2(sink, Vector2(w, h)), Color("2b1a10"), h * 0.2)
				_frame(Rect2(sink, Vector2(w, h)).grow(-4), Color(c, 0.75), 2.0, h * 0.16)
				for i in 4:
					draw_line(Vector2(h * 1.15, h * (0.2 + 0.2 * i)) + sink, Vector2(w - h * 0.2, h * (0.22 + 0.19 * i)) + sink, Color(1, 0.8, 0.5, 0.06), 2.0, true)
				var pc := Vector2(h * 0.5, h * 0.44) + sink
				var plan := PackedVector2Array()
				for i in 19:
					var a5 := -PI - 0.35 + (PI + 0.7) * i / 18.0
					plan.append(pc + Vector2(cos(a5), sin(a5)) * h * 0.34)
				plan.append(pc + Vector2(0, h * 0.52))
				draw_circle(pc, h * 0.44, Color(c, 0.16))
				draw_colored_polygon(plan, Color("c99a5c"))
				plan.append(plan[0])
				draw_polyline(plan, Color("6b4220"), 3.0, true)
				draw_circle(pc, h * 0.17, Color("6b4220"))
				draw_circle(pc, h * 0.14, c)
				draw_circle(pc, h * 0.07, c.lightened(0.7))
			"warp":  # stars rushing past, a little ship riding ahead of them
				_round(Rect2(drop, Vector2(w, h)), shade, h * 0.5)
				_round(Rect2(sink, Vector2(w, h)), Color("080a22"), h * 0.5)
				var wc := Vector2(h * 0.55, h * 0.5) + sink
				for i in 16:
					var d5 := Vector2.RIGHT.rotated(TAU * i / 16.0 + 0.1)
					var reach: float = h * (0.44 if absf(d5.y) > 0.35 else 0.46)
					draw_line(wc + d5 * h * 0.17, wc + d5 * reach, [c, Color("ff5fd0"), Color("fff6c8")][i % 3], 2.5, true)
				for i in 7:
					var y6: float = h * [0.24, 0.72, 0.16, 0.82, 0.3, 0.68, 0.22][i]
					var x6: float = h * 1.3 + (w - h * 2.0) * i / 7.0
					draw_line(Vector2(x6, y6) + sink, Vector2(x6 + h * 0.3, y6) + sink, Color(c, 0.4), 2.0, true)
				_frame(Rect2(sink, Vector2(w, h)), c, 3.0, h * 0.5)
				draw_colored_polygon(PackedVector2Array([wc + Vector2(h * 0.24, 0), wc + Vector2(-h * 0.16, -h * 0.17), wc + Vector2(-h * 0.07, 0), wc + Vector2(-h * 0.16, h * 0.17)]), Color("f4f8ff"))
				draw_circle(wc + Vector2(-h * 0.13, 0), h * 0.05, Color("ff8a2e"))
			"nine":  # a box of nine squares, a few filled in, on paper
				_round(Rect2(drop, Vector2(w, h)), shade, 6)
				_round(Rect2(sink, Vector2(w, h)), Color("fbf7ea"), 6)
				_round(Rect2(Vector2(h * 1.02, 0) + sink, Vector2(5, h)), c, 0)
				var cs: float = h * 0.3
				for i in 9:
					var nr := Rect2(Vector2(h * 0.06 + cs * (i % 3), h * 0.05 + cs * (i / 3)) + sink, Vector2(cs, cs))
					if i == 4:
						draw_rect(nr, Color(c, 0.9))
					draw_rect(nr, Color("3a4358"), false, 1.5)
					var dig: String = ["5", "", "9", "", "7", "", "2", "", "4"][i]
					if dig != "":
						draw_string(ThemeDB.fallback_font, nr.position + Vector2(0, cs * 0.8), dig, HORIZONTAL_ALIGNMENT_CENTER, cs, int(cs * 0.8), Color.WHITE if i == 4 else Color("23262f"))
				draw_rect(Rect2(Vector2(h * 0.06, h * 0.05) + sink, Vector2(cs * 3, cs * 3)), Color("23262f"), false, 3.5)
			"tank":  # a tank rolling along on its tracks, armour plate behind the word
				_round(Rect2(drop, Vector2(w, h)), shade.darkened(0.3), 6)
				_round(Rect2(sink, Vector2(w, h)), c.darkened(0.45), 6)
				for x7 in [h * 1.42, w - 14.0]:
					for y7 in [14.0, h - 14.0]:
						draw_circle(Vector2(x7, y7) + sink, 5.0, c.darkened(0.7))
						draw_circle(Vector2(x7 - 1, y7 - 1) + sink, 3.0, c.lightened(0.25))
				var steel := c.lightened(0.12)
				draw_line(Vector2(h * 0.72, h * 0.31) + sink, Vector2(h * 1.32, h * 0.21) + sink, steel.darkened(0.35), h * 0.085, true)
				_round(Rect2(Vector2(h * 0.36, h * 0.17) + sink, Vector2(h * 0.46, h * 0.28)), steel, h * 0.09)
				_shape([Vector2(h * 0.1, h * 0.44), Vector2(h * 1.12, h * 0.44), Vector2(h * 1.22, h * 0.58), Vector2(h * 0.06, h * 0.58)], steel.darkened(0.15), sink)
				_round(Rect2(Vector2(h * 0.05, h * 0.55) + sink, Vector2(h * 1.18, h * 0.33)), Color("15161c"), h * 0.16)
				for i in 5:
					draw_circle(Vector2(h * (0.22 + 0.21 * i), h * 0.715) + sink, h * 0.09, Color("5a5f6a"))
					draw_circle(Vector2(h * (0.22 + 0.21 * i), h * 0.715) + sink, h * 0.035, Color("15161c"))
			"arcana":  # a tarot card's gilt frame, a sun and moon at one end, stars at the other
				_round(Rect2(drop, Vector2(w, h)), Color("150a28"), 14)
				_round(Rect2(sink, Vector2(w, h)), Color("2e1656"), 14)
				_frame(Rect2(sink, Vector2(w, h)), c, 3.0, 14)
				_frame(Rect2(sink, Vector2(w, h)).grow(-8), Color(c, 0.6), 1.5, 9)
				var su := Vector2(h * 0.55, h * 0.5) + sink
				for i in 12:
					var d6 := Vector2.RIGHT.rotated(TAU * i / 12.0)
					draw_colored_polygon(PackedVector2Array([su + d6 * h * (0.36 if i % 2 == 0 else 0.29), su + d6.rotated(0.17) * h * 0.2, su + d6.rotated(-0.17) * h * 0.2]), c)
				draw_circle(su, h * 0.2, c)
				draw_circle(su, h * 0.165, Color("2e1656"))
				draw_circle(su, h * 0.125, Color("fff0c0"))
				draw_circle(su + Vector2(h * 0.06, -h * 0.03), h * 0.105, Color("2e1656"))
				for s4 in [[0.3, 0.32, 0.085], [0.22, 0.68, 0.055], [0.4, 0.74, 0.04]]:
					var p7 := Vector2(w - h * s4[0], h * s4[1]) + sink
					var r7: float = h * s4[2]
					draw_colored_polygon(PackedVector2Array([p7 + Vector2(0, -r7), p7 + Vector2(r7 * 0.25, -r7 * 0.25), p7 + Vector2(r7, 0), p7 + Vector2(r7 * 0.25, r7 * 0.25), p7 + Vector2(0, r7), p7 + Vector2(-r7 * 0.25, r7 * 0.25), p7 + Vector2(-r7, 0), p7 + Vector2(-r7 * 0.25, -r7 * 0.25)]), c)
			"lodge":  # a sawn log with a stag's antlers at one end
				_round(Rect2(Vector2(h * 0.2, h * 0.12) + drop, Vector2(w - h * 0.2, h * 0.8)), shade.darkened(0.3), h * 0.4)
				_round(Rect2(Vector2(h * 0.2, h * 0.12) + sink, Vector2(w - h * 0.2, h * 0.8)), c.darkened(0.5), h * 0.4)
				for i in 4:
					draw_line(Vector2(h * 1.0, h * (0.26 + 0.17 * i)) + sink, Vector2(w - h * (0.3 + 0.2 * (i % 2)), h * (0.25 + 0.175 * i)) + sink, c.darkened(0.66), 3.0, true)
				var lg := Vector2(h * 0.52, h * 0.52) + sink
				draw_circle(lg, h * 0.41, c.darkened(0.62))
				draw_circle(lg, h * 0.36, Color("e2bd86"))
				draw_arc(lg, h * 0.28, 0, TAU, 32, Color("c2935a"), 2.0, true)
				var horn := Color("4a2a14")
				for sx in [-1.0, 1.0]:
					draw_polyline(PackedVector2Array([lg + Vector2(sx * h * 0.04, h * 0.04), lg + Vector2(sx * h * 0.15, -h * 0.04), lg + Vector2(sx * h * 0.23, -h * 0.17), lg + Vector2(sx * h * 0.19, -h * 0.3)]), horn, h * 0.045, true)
					draw_line(lg + Vector2(sx * h * 0.15, -h * 0.04), lg + Vector2(sx * h * 0.11, -h * 0.2), horn, h * 0.035, true)
					draw_line(lg + Vector2(sx * h * 0.21, -h * 0.13), lg + Vector2(sx * h * 0.31, -h * 0.2), horn, h * 0.035, true)
					draw_line(lg + Vector2(sx * h * 0.05, h * 0.06), lg + Vector2(sx * h * 0.16, h * 0.07), horn, h * 0.05, true)
				draw_colored_polygon(PackedVector2Array([lg + Vector2(-h * 0.08, h * 0.02), lg + Vector2(h * 0.08, h * 0.02), lg + Vector2(h * 0.045, h * 0.27), lg + Vector2(-h * 0.045, h * 0.27)]), horn)
			"pipe":  # a glass pipe with water running through it, a joint at each end
				_round(Rect2(Vector2(h * 0.2, h * 0.14) + sink, Vector2(w - h * 0.4, h * 0.72)), Color("0a1c30"), 8)
				var surf := PackedVector2Array([Vector2(w - h * 0.3, h * 0.84) + sink, Vector2(h * 0.3, h * 0.84) + sink])
				for i in 25:
					surf.append(Vector2(h * 0.3 + (w - h * 0.6) * i / 24.0, h * (0.225 + 0.022 * sin(i * 1.1))) + sink)   # nearly full: the surface runs above the words, never through them
				draw_colored_polygon(surf, c.darkened(0.58))
				draw_polyline(surf.slice(2), c.lightened(0.5), 3.0, true)
				for b5 in [[h * 0.62, 0.74, 0.04], [h * 0.74, 0.55, 0.025], [w - h * 0.62, 0.7, 0.03], [w - h * 0.7, 0.42, 0.02]]:   # by the joints, clear of the words
					draw_arc(Vector2(b5[0], h * b5[1]) + sink, h * b5[2], 0, TAU, 14, Color(1, 1, 1, 0.5), 1.5, true)
				for x8 in [0.0, w - h * 0.5]:
					_round(Rect2(Vector2(x8, h * 0.04) + sink + Vector2(0, 5), Vector2(h * 0.5, h * 0.92)), Color(0, 0, 0, 0.4), 8)
					_round(Rect2(Vector2(x8, h * 0.04) + sink, Vector2(h * 0.5, h * 0.92)), Color("8a97aa"), 8)
					_round(Rect2(Vector2(x8 + h * 0.08, h * 0.04) + sink, Vector2(h * 0.09, h * 0.92)), Color("cfd8e6"), 3)
					_round(Rect2(Vector2(x8 + h * 0.36, h * 0.04) + sink, Vector2(h * 0.08, h * 0.92)), Color("5c687c"), 3)
			"wire":  # a battery wired round the word to a lit bulb
				_round(Rect2(sink, Vector2(w, h)), Color("0c1024"), 12)
				for y8 in [h * 0.1, h * 0.9]:
					draw_polyline(PackedVector2Array([Vector2(h * 0.4, h * 0.5) + sink, Vector2(h * 0.4, y8) + sink, Vector2(w - h * 0.45, y8) + sink, Vector2(w - h * 0.45, h * 0.5) + sink]), Color(c, 0.3), 9.0, true)
					draw_polyline(PackedVector2Array([Vector2(h * 0.4, h * 0.5) + sink, Vector2(h * 0.4, y8) + sink, Vector2(w - h * 0.45, y8) + sink, Vector2(w - h * 0.45, h * 0.5) + sink]), c, 4.0, true)
				_round(Rect2(Vector2(h * 0.22, h * 0.24) + sink, Vector2(h * 0.36, h * 0.56)), Color("23262f"), 6)
				_round(Rect2(Vector2(h * 0.22, h * 0.24) + sink, Vector2(h * 0.36, h * 0.2)), Color("e8913c"), 6)
				_round(Rect2(Vector2(h * 0.33, h * 0.17) + sink, Vector2(h * 0.14, h * 0.08)), Color("cfd8e6"), 2)
				draw_colored_polygon(PackedVector2Array([Vector2(h * 0.43, h * 0.47) + sink, Vector2(h * 0.31, h * 0.65) + sink, Vector2(h * 0.4, h * 0.65) + sink, Vector2(h * 0.37, h * 0.77) + sink, Vector2(h * 0.49, h * 0.59) + sink, Vector2(h * 0.4, h * 0.59) + sink]), Color("ffd23c"))
				var bl := Vector2(w - h * 0.45, h * 0.46) + sink
				draw_circle(bl, h * 0.36, Color(1, 0.85, 0.35, 0.2))
				draw_circle(bl, h * 0.23, Color("ffe27a"))
				draw_circle(bl, h * 0.12, Color("fffbe0"))
				_round(Rect2(bl + Vector2(-h * 0.1, h * 0.2), Vector2(h * 0.2, h * 0.15)), Color("8a97aa"), 3)
			"rungs":  # a ladder lying on its side
				_round(Rect2(Vector2(0, h * 0.1) + sink, Vector2(w, h * 0.8)), c.darkened(0.7), 6)
				var steps := maxi(3, int(round((w - h * 0.57) / (h * 0.42))))   # the same gap all along, a bright step at each end
				for i in steps + 1:
					var rx: float = h * 0.24 + (w - h * 0.57) * i / float(steps)
					if i == 0 or i == steps:
						_round(Rect2(Vector2(rx, h * 0.08) + sink, Vector2(h * 0.09, h * 0.84)), c.darkened(0.1), 3)
					else:
						draw_rect(Rect2(Vector2(rx, h * 0.15) + sink, Vector2(h * 0.08, h * 0.7)), Color(c, 0.16))
				for y9 in [0.0, h * 0.83]:
					_round(Rect2(Vector2(0, y9 + 4) + sink, Vector2(w, h * 0.17)), Color(0, 0, 0, 0.4), 6)
					_round(Rect2(Vector2(0, y9) + sink, Vector2(w, h * 0.17)), c, 6)
					draw_line(Vector2(6, y9 + h * 0.05) + sink, Vector2(w - 6, y9 + h * 0.05) + sink, c.lightened(0.45), 2.0)
			"bonfire":  # a camp fire under the evening sky
				_round(Rect2(drop, Vector2(w, h)), shade, h * 0.3)
				_round(Rect2(sink, Vector2(w, h)), Color("3a1650"), h * 0.3)
				_frame(Rect2(sink, Vector2(w, h)), c, 3.0, h * 0.3)
				for i in 6:
					draw_circle(Vector2(h * 1.3 + (w - h * 1.7) * i / 5.0, h * [0.16, 0.24, 0.14, 0.86, 0.2, 0.84][i]) + sink, 2.5, Color(1, 0.8, 0.5, 0.7))
				var cf := Vector2(h * 0.55, h * 0.8) + sink
				draw_circle(cf - Vector2(0, h * 0.24), h * 0.42, Color(1, 0.55, 0.15, 0.16))
				for fl in [[0.3, 0.66, Color("ff6a1e")], [0.2, 0.48, Color("ffa62e")], [0.11, 0.3, Color("fff0a0")]]:
					var fw2: float = h * fl[0]
					var fh: float = h * fl[1]
					draw_colored_polygon(PackedVector2Array([cf + Vector2(-fw2 * 0.8, 0), cf + Vector2(-fw2, -fh * 0.35), cf + Vector2(-fw2 * 0.55, -fh * 0.62), cf + Vector2(-fw2 * 0.4, -fh * 0.45), cf + Vector2(0, -fh), cf + Vector2(fw2 * 0.4, -fh * 0.5), cf + Vector2(fw2 * 0.65, -fh * 0.7), cf + Vector2(fw2, -fh * 0.3), cf + Vector2(fw2 * 0.8, 0)]), fl[2])
				draw_line(cf + Vector2(-h * 0.33, h * 0.06), cf + Vector2(h * 0.3, -h * 0.05), Color("6b3a1c"), h * 0.09, true)
				draw_line(cf + Vector2(h * 0.33, h * 0.06), cf + Vector2(-h * 0.3, -h * 0.05), Color("8a5228"), h * 0.09, true)
			"portal":  # a stone arch with light behind it, a small figure in front
				_round(Rect2(drop, Vector2(w, h)), shade.darkened(0.3), 10)
				_round(Rect2(sink, Vector2(w, h)), c.darkened(0.7), 10)
				_frame(Rect2(sink, Vector2(w, h)), c.darkened(0.2), 3.0, 10)
				var po := Vector2(h * 0.55, h * 0.5) + sink
				for i in 4:
					draw_circle(po, h * (0.46 - 0.035 * i), Color(c, 0.1 + 0.08 * i))
				draw_circle(po, h * 0.3, c.lightened(0.55))
				draw_circle(po, h * 0.2, Color("f6ffff"))
				for i in 14:
					var sa := TAU * i / 14.0
					draw_arc(po, h * 0.38, sa + 0.04, sa + TAU / 14.0 - 0.04, 5, Color("7c8a9c") if i % 2 else Color("5d6a7c"), h * 0.1)
				draw_circle(po + Vector2(0, h * 0.02), h * 0.055, Color("141a26"))
				draw_colored_polygon(PackedVector2Array([po + Vector2(-h * 0.04, h * 0.07), po + Vector2(h * 0.04, h * 0.07), po + Vector2(h * 0.09, h * 0.33), po + Vector2(-h * 0.09, h * 0.33)]), Color("141a26"))
			"discs3":  # the tower of discs on its peg
				_round(Rect2(drop, Vector2(w, h)), shade, 10)
				_round(Rect2(sink, Vector2(w, h)), c.darkened(0.6), 10)
				_frame(Rect2(sink, Vector2(w, h)), c, 3.0, 10)
				draw_line(Vector2(h * 0.58, h * 0.1) + sink, Vector2(h * 0.58, h * 0.9) + sink, Color("d8a05c"), h * 0.07)
				for i in 4:
					var tw: float = h * (0.36 + 0.2 * i)
					var tr2 := Rect2(Vector2(h * 0.58 - tw / 2.0, h * (0.2 + 0.17 * i)) + sink, Vector2(tw, h * 0.15))
					var tc: Color = [Color("3cc8ff"), Color("6fdc5a"), Color("ffb42e"), Color("ff5fa8")][i]
					_round(tr2, tc, h * 0.07)
					draw_line(tr2.position + Vector2(h * 0.07, h * 0.045), tr2.position + Vector2(tw - h * 0.07, h * 0.045), tc.lightened(0.5), 2.0, true)
			"ringed":  # a strip of a letter grid, a marker ring round the word
				_round(Rect2(drop, Vector2(w, h)), Color(0, 0, 0, 0.5), 10)
				_round(Rect2(sink, Vector2(w, h)), Color("f6f0e0"), 10)
				for i in 6:
					var at5 := Vector2(h * 0.3 if i < 3 else w - h * 0.3, h * (0.08 + 0.28 * (i % 3))) + sink
					draw_string(ThemeDB.fallback_font, at5 + Vector2(-h * 0.2, h * 0.22), "WQHTEK"[i], HORIZONTAL_ALIGNMENT_CENTER, h * 0.4, int(h * 0.25), Color("5b5f6e"))
				_round(Rect2(Vector2(h * 0.58, h * 0.12) + sink, Vector2(w - h * 1.16, h * 0.76)), c.lightened(0.35), h * 0.38)
				_frame(Rect2(Vector2(h * 0.58, h * 0.12) + sink, Vector2(w - h * 1.16, h * 0.76)), c.darkened(0.12), 3.0, h * 0.38)
			"xo":  # noughts and crosses scribbled on a board
				_round(Rect2(drop, Vector2(w, h)), shade, 14)
				_round(Rect2(sink, Vector2(w, h)), c.darkened(0.35), 14)
				_frame(Rect2(sink, Vector2(w, h)), Color.WHITE, 3.0, 14)
				var g3 := h * 0.28
				var o5 := Vector2(h * 0.12, h * 0.08) + sink
				for i in [1, 2]:
					draw_line(o5 + Vector2(g3 * i, 0), o5 + Vector2(g3 * i, g3 * 3), Color.WHITE, 3.0, true)
					draw_line(o5 + Vector2(0, g3 * i), o5 + Vector2(g3 * 3, g3 * i), Color.WHITE, 3.0, true)
				for i in 9:
					var cm := o5 + Vector2(g3 * (i % 3 + 0.5), g3 * (i / 3 + 0.5))
					var r9: float = g3 * 0.27
					if i in [0, 4, 8]:
						draw_line(cm - Vector2(r9, r9), cm + Vector2(r9, r9), Color("ffd23c"), 4.0, true)
						draw_line(cm + Vector2(-r9, r9), cm + Vector2(r9, -r9), Color("ffd23c"), 4.0, true)
					elif i in [2, 3]:
						draw_arc(cm, r9, 0, TAU, 18, Color("7fe8ff"), 4.0, true)
			"web":  # a cobweb in the corner, its owner hanging from a thread
				_round(Rect2(drop, Vector2(w, h)), shade, 14)
				_round(Rect2(sink, Vector2(w, h)), c.darkened(0.72), 14)
				_frame(Rect2(sink, Vector2(w, h)), c, 3.0, 14)
				var wc := Vector2(6, 6) + sink
				var silk := Color(1, 1, 1, 0.6)
				for i in 5:
					draw_line(wc, wc + Vector2.RIGHT.rotated(PI * 0.5 * i / 4.0) * h * (0.86 if i in [0, 4] else 0.98), silk, 2.0, true)
				for ring in 4:
					var rr: float = h * (0.24 + 0.2 * ring)
					for i in 4:
						var w1 := wc + Vector2.RIGHT.rotated(PI * 0.5 * i / 4.0) * rr
						var w2 := wc + Vector2.RIGHT.rotated(PI * 0.5 * (i + 1) / 4.0) * rr
						draw_polyline(PackedVector2Array([w1, (w1 + w2) / 2.0 + (wc - (w1 + w2) / 2.0) * 0.1, w2]), silk, 2.0, true)
				var sp := Vector2(h * 0.84, h * 0.62) + sink
				draw_line(Vector2(sp.x, 4.0 + sink.y), sp, silk, 2.0, true)
				for side in [-1.0, 1.0]:
					for i in 4:
						var ly := (i - 1.5) * h * 0.055
						var knee := sp + Vector2(side * h * 0.15, ly * 2.0 - h * 0.05)
						draw_polyline(PackedVector2Array([sp + Vector2(0, ly * 0.5), knee, knee + Vector2(side * h * 0.05, h * 0.1)]), c.lightened(0.25), 3.0, true)
				draw_circle(sp + Vector2(0, h * 0.06), h * 0.11, c)
				draw_circle(sp - Vector2(0, h * 0.06), h * 0.07, c.lightened(0.2))
				for side in [-1.0, 1.0]:
					draw_circle(sp + Vector2(side * h * 0.028, -h * 0.07), h * 0.018, Color.WHITE)
			"slabs":  # slabs piled up, each a little off the one below
				_round(Rect2(drop, Vector2(w, h)), shade, 10)
				_round(Rect2(sink, Vector2(w, h)), c.darkened(0.88 if dark else 0.55), 10)
				_frame(Rect2(sink, Vector2(w, h)), c, 3.0, 10)
				for i in 5:
					var bw: float = h * (0.86 - 0.11 * i)
					var bp := Vector2(h * 0.62 - bw / 2.0 + [0.0, 0.04, -0.02, 0.03, -0.01][i] * h, h * (0.76 - 0.155 * i)) + sink
					var bc := Color.from_hsv(fmod(c.h + 0.07 * i, 1.0), 0.62, 0.98)
					draw_rect(Rect2(bp, Vector2(bw, h * 0.14)), bc.darkened(0.28))
					draw_rect(Rect2(bp, Vector2(bw, h * 0.07)), bc)
					draw_rect(Rect2(bp + Vector2(bw - h * 0.07, 0), Vector2(h * 0.07, h * 0.14)), Color(0, 0, 0, 0.22))
			"peaks":  # three snow-capped peaks under a low moon
				_round(Rect2(drop, Vector2(w, h)), shade, 12)
				_round(Rect2(sink, Vector2(w, h)), c.darkened(0.6), 12)
				draw_circle(Vector2(h * 1.3, h * 0.26) + sink, h * 0.1, Color("fff0c0"))
				for pk in [[0.36, 0.34, 0.34], [1.08, 0.4, 0.34], [0.72, 0.16, 0.44]]:
					var top := Vector2(h * pk[0], h * pk[1]) + sink
					var foot: float = h * 0.93 + sink.y
					var half: float = h * pk[2] * 0.95
					var slope: float = half / (foot - top.y)
					draw_colored_polygon(PackedVector2Array([top, Vector2(top.x + half, foot), Vector2(maxf(8.0, top.x - half), foot)]), c.darkened(0.12))
					draw_colored_polygon(PackedVector2Array([top, Vector2(top.x + half, foot), Vector2(top.x + half * 0.1, foot)]), c.darkened(0.38))
					var cap := h * 0.2
					draw_colored_polygon(PackedVector2Array([top, top + Vector2(slope * cap, cap), top + Vector2(slope * cap * 0.35, cap * 0.72), top + Vector2(0, cap * 1.1), top + Vector2(-slope * cap * 0.4, cap * 0.7), top + Vector2(-slope * cap, cap)]), Color("f8fbff"))
				_frame(Rect2(sink, Vector2(w, h)), c, 3.0, 12)
			"chain":  # links of a chain, each through the next
				_round(Rect2(drop, Vector2(w, h)), shade, h * 0.5)
				_round(Rect2(sink, Vector2(w, h)), c.darkened(0.62), h * 0.5)
				_frame(Rect2(sink, Vector2(w, h)), c, 3.0, h * 0.5)
				for i in 3:
					var lk := Rect2(Vector2(h * (0.2 + 0.31 * i), h * (0.3 if i != 1 else 0.41)) + sink, Vector2(h * 0.46, h * (0.4 if i != 1 else 0.18)))
					_frame(lk.grow(1.0), Color(0, 0, 0, 0.45), h * 0.1 + 2.0, h * 0.2)
					_frame(lk, c.lightened(0.15) if i != 1 else c.lightened(0.55), h * 0.085, h * 0.2)
			"pyramid":  # sandstone blocks, a pyramid against the sun at one end
				_round(Rect2(drop, Vector2(w, h)), shade, 6)
				_round(Rect2(sink, Vector2(w, h)), c.darkened(0.45), 6)
				for row in 3:
					var bx := -h * 0.2 * (row % 2)
					while bx < w:
						draw_rect(Rect2(Vector2(bx, h * row / 3.0) + sink, Vector2(2, h / 3.0)), Color(0, 0, 0, 0.22))
						bx += h * 0.8
					draw_rect(Rect2(Vector2(0, h * row / 3.0) + sink, Vector2(w, 2)), Color(0, 0, 0, 0.22))
				_round(Rect2(sink, Vector2(h * 1.22, h)), Color("2a1a3c"), 6)
				draw_circle(Vector2(h * 0.86, h * 0.32) + sink, h * 0.17, Color("ffd76a"))
				draw_colored_polygon(PackedVector2Array([Vector2(h * 0.08, h * 0.9) + sink, Vector2(h * 0.56, h * 0.16) + sink, Vector2(h * 0.68, h * 0.9) + sink]), c)
				draw_colored_polygon(PackedVector2Array([Vector2(h * 0.68, h * 0.9) + sink, Vector2(h * 0.56, h * 0.16) + sink, Vector2(h * 1.1, h * 0.9) + sink]), c.darkened(0.4))
			"discs":  # a black and a white disc on a strip of board
				_round(Rect2(drop, Vector2(w, h)), shade, 10)
				_round(Rect2(sink, Vector2(w, h)), c.darkened(0.35), 10)
				_frame(Rect2(sink, Vector2(w, h)), c.lightened(0.2), 3.0, 10)
				draw_line(Vector2(h * 1.3, 4) + sink, Vector2(h * 1.3, h - 4) + sink, c.darkened(0.7), 3.0)
				for i in 2:
					var p5 := Vector2(h * (0.42 + 0.46 * i), h * 0.5) + sink
					draw_circle(p5 + Vector2(2, 6), h * 0.31, Color(0, 0, 0, 0.45))
					draw_circle(p5 + Vector2(0, 3), h * 0.31, [Color("f4f4f0"), Color("15161c")][i])
					draw_circle(p5, h * 0.31, [Color("1c1e26"), Color("fbfbf6")][i])
					draw_arc(p5, h * 0.23, 0, TAU, 30, [Color("4a4e5c"), Color("cfcfc6")][i], 3.0, true)
			"signal":  # a start signal: red, amber, and the lamp that says go
				_round(Rect2(drop, Vector2(w, h)), Color("0a0b10"), 12)
				_round(Rect2(sink, Vector2(w, h)), Color("1d2029"), 12)
				_round(Rect2(Vector2(h * 1.25, 5) + sink, Vector2(w - h * 1.25 - 5, h - 10)), c.darkened(0.3), 9)
				for i in 3:
					var p6 := Vector2(h * (0.25 + 0.36 * i), h * 0.5) + sink
					var lamp: Color = [Color("ff3b3b"), Color("ffc02e"), Color("6cf08a")][i]
					draw_circle(p6, h * 0.17, Color("06070a"))
					if i == 2:
						draw_circle(p6, h * 0.24, Color(lamp, 0.25))
					draw_circle(p6, h * 0.135, lamp if i == 2 else lamp.darkened(0.45))
					draw_circle(p6 - Vector2(h * 0.04, h * 0.05), h * 0.035, Color(1, 1, 1, 0.8 if i == 2 else 0.3))
			"scope":  # a rifle scope's cross hairs over a dark plate
				_round(Rect2(Vector2(h * 0.4, h * 0.14) + drop, Vector2(w - h * 0.4, h * 0.72)), shade.darkened(0.3), 6)
				_round(Rect2(Vector2(h * 0.4, h * 0.14) + sink, Vector2(w - h * 0.4, h * 0.72)), Color("17120f"), 6)
				_frame(Rect2(Vector2(h * 0.4, h * 0.14) + sink, Vector2(w - h * 0.4, h * 0.72)), c, 3.0, 6)
				var s3 := Vector2(h * 0.5, h * 0.5) + sink
				draw_circle(s3, h * 0.49, Color("0a0a0c"))
				draw_circle(s3, h * 0.42, c.darkened(0.55))
				draw_arc(s3, h * 0.45, 0, TAU, 40, Color("5a5f6a"), h * 0.05, true)
				for d3 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
					draw_line(s3 + d3 * h * 0.41, s3 + d3 * h * 0.18, Color("0a0a0c"), 6.0)
					draw_line(s3 + d3 * h * 0.18, s3 + d3 * h * 0.05, Color("0a0a0c"), 2.0)
				draw_circle(s3, h * 0.035, Color("ff3b2e"))
			"lily":  # a lily pad with its flower, on water
				_round(Rect2(drop, Vector2(w, h)), shade, h * 0.45)
				_round(Rect2(sink, Vector2(w, h)), c.darkened(0.4), h * 0.45)
				for i in 3:
					draw_arc(Vector2(w - h * [0.34, 0.26, 0.34][i], h * (0.12 + 0.2 * i)) + sink, h * 0.15, PI * 0.2, PI * 0.8, 12, c.lightened(0.25), 3.0, true)
				var pad3 := PackedVector2Array([Vector2(h * 0.6, h * 0.55) + sink])
				for i in 25:
					var a3 := -0.25 + (TAU - 0.6) * i / 24.0 + 0.35
					pad3.append(Vector2(h * 0.6, h * 0.55) + sink + Vector2(cos(a3) * h * 0.5, sin(a3) * h * 0.38))
				draw_colored_polygon(pad3, Color("4fae3e"))
				for i in 6:
					draw_line(pad3[0], pad3[0] + (pad3[3 + i * 4] - pad3[0]) * 0.85, Color("2f7a2a"), 2.0, true)
				for i in 7:
					var a4 := TAU * i / 7.0
					draw_set_transform(Vector2(h * 0.42, h * 0.4) + sink + Vector2.RIGHT.rotated(a4) * h * 0.12, a4, Vector2(1.0, 0.5))
					draw_circle(Vector2.ZERO, h * 0.13, Color("ffd9ea"))
				draw_set_transform(Vector2.ZERO)
				draw_circle(Vector2(h * 0.42, h * 0.4) + sink, h * 0.07, Color("ffc22e"))
			"asteroid":  # a cratered rock flying out of a trail
				_round(Rect2(Vector2(h * 0.5, h * 0.12) + drop, Vector2(w - h * 0.5, h * 0.76)), shade, h * 0.2)
				_round(Rect2(Vector2(h * 0.5, h * 0.12) + sink, Vector2(w - h * 0.5, h * 0.76)), c.darkened(0.6), h * 0.2)
				for i in 4:
					var y5 := h * (0.24 + 0.17 * i)
					draw_line(Vector2(h * 0.9, y5) + sink, Vector2(w - h * (0.3 + 0.35 * (i % 2)), y5) + sink, Color(c, 0.35), 3.0, true)
				_frame(Rect2(Vector2(h * 0.5, h * 0.12) + sink, Vector2(w - h * 0.5, h * 0.76)), c, 3.0, h * 0.2)
				var rock := PackedVector2Array()
				for i in 11:
					rock.append(Vector2(h * 0.52, h * 0.5) + sink + Vector2.RIGHT.rotated(TAU * i / 11.0) * h * [0.5, 0.42, 0.48, 0.44, 0.5, 0.41, 0.49, 0.45, 0.5, 0.43, 0.46][i])
				draw_colored_polygon(rock, Color("7a7288"))
				rock.append(rock[0])
				draw_polyline(rock, Color("b9b0c8"), 3.0, true)
				for cr in [[0.38, 0.36, 0.11], [0.66, 0.5, 0.09], [0.44, 0.68, 0.08], [0.7, 0.26, 0.05]]:
					draw_circle(Vector2(h * cr[0], h * cr[1]) + sink, h * cr[2], Color("4c4658"))
					draw_arc(Vector2(h * cr[0], h * cr[1]) + sink, h * cr[2], 0.2, PI - 0.2, 10, Color("a49bb4"), 2.0, true)
			"helm":  # a ship's wheel in front of a deck plank
				_round(Rect2(Vector2(h * 0.4, h * 0.1) + drop, Vector2(w - h * 0.4, h * 0.8)), shade.darkened(0.2), 8)
				_round(Rect2(Vector2(h * 0.4, h * 0.1) + sink, Vector2(w - h * 0.4, h * 0.8)), c.darkened(0.45), 8)
				for i in 2:
					draw_line(Vector2(h, h * (0.36 + 0.28 * i)) + sink, Vector2(w - 12, h * (0.36 + 0.28 * i)) + sink, Color(0, 0, 0, 0.25), 2.0)
				_frame(Rect2(Vector2(h * 0.4, h * 0.1) + sink, Vector2(w - h * 0.4, h * 0.8)), Color("e2b85a"), 3.0, 8)
				var hm := Vector2(h * 0.5, h * 0.5) + sink
				draw_circle(hm + Vector2(2, 5), h * 0.4, Color(0, 0, 0, 0.35))
				for i in 8:
					var d4 := Vector2.RIGHT.rotated(TAU * i / 8.0)
					draw_line(hm, hm + d4 * h * 0.47, Color("6b3a1c"), h * 0.075, true)
					draw_circle(hm + d4 * h * 0.47, h * 0.05, Color("8a5228"))
				draw_arc(hm, h * 0.31, 0, TAU, 40, Color("8a5228"), h * 0.1, true)
				draw_arc(hm, h * 0.31, 0, TAU, 40, Color("e2b85a"), 2.5, true)
				draw_circle(hm, h * 0.1, Color("e2b85a"))
				draw_circle(hm, h * 0.05, Color("6b3a1c"))
			"cloud":  # a soft cloud to stand on
				for pass_i in 2:
					var o3 := sink + (Vector2(0, 7) if pass_i == 0 else Vector2.ZERO)
					var cc := c.darkened(0.3) if pass_i == 0 else c
					_round(Rect2(Vector2(h * 0.1, h * 0.3) + o3, Vector2(w - h * 0.2, h * 0.62)), cc, h * 0.31)
					for b3 in [[h * 0.42, 0.52, 0.34], [h * 0.95, 0.36, 0.34], [w * 0.5, 0.34, 0.33], [w - h * 1.0, 0.36, 0.33], [w - h * 0.42, 0.54, 0.33]]:
						draw_circle(Vector2(b3[0], h * b3[1]) + o3, h * b3[2], cc)
			"pig":  # a pig's face peeping over the button
				_round(Rect2(Vector2(h * 0.3, h * 0.1) + drop, Vector2(w - h * 0.3, h * 0.8)), shade, h * 0.4)
				_round(Rect2(Vector2(h * 0.3, h * 0.1) + sink, Vector2(w - h * 0.3, h * 0.8)), c.darkened(0.12), h * 0.4)
				var pf := Vector2(h * 0.52, h * 0.52) + sink
				for sx in [-1.0, 1.0]:
					draw_colored_polygon(PackedVector2Array([pf + Vector2(sx * h * 0.14, -h * 0.36), pf + Vector2(sx * h * 0.42, -h * 0.5), pf + Vector2(sx * h * 0.4, -h * 0.14)]), c.darkened(0.25))
				draw_circle(pf + Vector2(1, 4), h * 0.43, Color(0, 0, 0, 0.3))
				draw_circle(pf, h * 0.43, c.lightened(0.25))
				for sx in [-1.0, 1.0]:
					draw_circle(pf + Vector2(sx * h * 0.17, -h * 0.1), h * 0.05, Color("2a1620"))
				draw_set_transform(pf + Vector2(0, h * 0.12), 0.0, Vector2(1.3, 0.9))
				draw_circle(Vector2.ZERO, h * 0.15, c.darkened(0.1))
				draw_set_transform(Vector2.ZERO)
				for sx in [-1.0, 1.0]:
					draw_circle(pf + Vector2(sx * h * 0.07, h * 0.12), h * 0.035, Color("5a2438"))
				draw_arc(pf + Vector2(0, h * 0.18), h * 0.17, 0.5, PI - 0.5, 10, Color("5a2438"), 3.0, true)
			"calc":  # the four keys of a calculator, the word on its display
				_round(Rect2(drop, Vector2(w, h)), Color("0c1420"), 12)
				_round(Rect2(sink, Vector2(w, h)), Color("26344a"), 12)
				_round(Rect2(Vector2(h * 1.08, h * 0.1) + sink, Vector2(w - h * 1.18, h * 0.8)), c.darkened(0.55), 8)
				_frame(Rect2(Vector2(h * 1.08, h * 0.1) + sink, Vector2(w - h * 1.18, h * 0.8)), c, 2.0, 8)
				for i in 4:
					var kr := Rect2(Vector2(h * (0.1 + 0.47 * (i % 2)), h * (0.1 + 0.42 * (i / 2))) + sink, Vector2(h * 0.42, h * 0.37))
					var kc: Color = [Color("ff8a3c"), Color("5fd06a"), Color("ff5f8a"), Color("4ab8ff")][i]
					_round(Rect2(kr.position + Vector2(0, 3), kr.size), kc.darkened(0.5), 6)
					_round(kr, kc, 6)
					draw_string(ThemeDB.fallback_font, kr.position + Vector2(0, h * 0.295), ["+", "−", "×", "="][i], HORIZONTAL_ALIGNMENT_CENTER, kr.size.x, int(h * 0.33), Color("14121c"))
			"flaps":  # a row of wooden number flaps along the top, some shut
				_round(Rect2(drop, Vector2(w, h)), shade.darkened(0.2), 8)
				_round(Rect2(sink, Vector2(w, h)), c.darkened(0.5), 8)
				_frame(Rect2(sink, Vector2(w, h)), c.darkened(0.15), 4.0, 8)
				var fw := (w - 20.0) / 9.0
				for i in 9:
					var up: bool = not (i in [1, 4, 5, 8])
					var fr := Rect2(Vector2(10 + fw * i + 2, -h * 0.06 if up else h * 0.13) + sink, Vector2(fw - 4, h * 0.36 if up else h * 0.1))
					_round(Rect2(fr.position + Vector2(0, 3), fr.size), Color(0, 0, 0, 0.4), 4)
					_round(fr, c.lightened(0.2) if up else c.darkened(0.25), 4)
					if up:
						draw_string(ThemeDB.fallback_font, fr.position + Vector2(0, h * 0.27), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, fr.size.x, int(h * 0.27), Color("3a1d0a"))
			"snake":  # a snake lying round the button, about to eat
				var t2 := h * 0.17
				_round(Rect2(Vector2(t2 * 0.6, t2 * 0.6) + sink, Vector2(w - t2 * 1.2, h - t2 * 1.2)), Color("0c140e"), h * 0.35)
				var body2 := PackedVector2Array([Vector2(h * 0.95, h * 0.42) + sink, Vector2(h * 0.78, t2 * 0.6) + sink])
				body2 = PackedVector2Array()
				for i in 9:
					body2.append(Vector2(h * 0.45, h * 0.5) + sink + Vector2(cos(-PI * 0.5 - PI * i / 8.0) * h * 0.36, sin(-PI * 0.5 - PI * i / 8.0) * h * 0.4))
				body2.insert(0, Vector2(w * 0.42, h * 0.1) + sink)
				body2.append(Vector2(w - h * 0.5, h * 0.9) + sink)
				for i in 5:
					body2.append(Vector2(w - h * 0.45, h * 0.62) + sink + Vector2(cos(PI * 0.5 - PI * 0.5 * i / 4.0) * h * 0.35, sin(PI * 0.5 - PI * 0.5 * i / 4.0) * h * 0.28))
				draw_polyline(body2, c.darkened(0.5), t2 * 1.25, true)
				draw_polyline(body2, c, t2, true)
				for i in 14:
					draw_circle(Vector2(h * 0.6 + (w - h * 1.3) * i / 13.0, h * 0.9) + sink, t2 * 0.22, c.darkened(0.35))
				var hd := body2[0]
				draw_circle(hd, t2 * 0.95, c.darkened(0.5))
				draw_circle(hd, t2 * 0.82, c.lightened(0.1))
				draw_circle(hd + Vector2(t2 * 0.25, -t2 * 0.3), t2 * 0.24, Color.WHITE)
				draw_circle(hd + Vector2(t2 * 0.33, -t2 * 0.3), t2 * 0.12, Color.BLACK)
				draw_line(hd + Vector2(t2 * 0.8, t2 * 0.1), hd + Vector2(t2 * 1.6, t2 * 0.1), Color("ff3b5c"), 3.0, true)
				draw_circle(hd + Vector2(h * 0.55, h * 0.02), h * 0.1, Color("ff3b3b"))
				draw_line(hd + Vector2(h * 0.55, -h * 0.06), hd + Vector2(h * 0.6, -h * 0.13), Color("5fd06a"), 3.0, true)
			"pair":  # two cards from a memory game, one turned over
				_round(Rect2(Vector2(h * 0.35, h * 0.1) + drop, Vector2(w - h * 0.35, h * 0.8)), shade, 14)
				_round(Rect2(Vector2(h * 0.35, h * 0.1) + sink, Vector2(w - h * 0.35, h * 0.8)), c.darkened(0.4), 14)
				_frame(Rect2(Vector2(h * 0.35, h * 0.1) + sink, Vector2(w - h * 0.35, h * 0.8)), c, 3.0, 14)
				for i in 2:
					draw_set_transform(Vector2(h * (0.38 + 0.48 * i), h * 0.5) + sink, [-0.16, 0.12][i])
					var r := Rect2(-h * 0.27, -h * 0.4, h * 0.54, h * 0.8)
					_round(Rect2(r.position + Vector2(2, 4), r.size), Color(0, 0, 0, 0.45), 8)
					_round(r, Color("fffaf0"), 8)
					if i == 0:
						_round(r.grow(-4), c.darkened(0.15), 6)
						draw_string(ThemeDB.fallback_font, Vector2(-h * 0.27, h * 0.17), "?", HORIZONTAL_ALIGNMENT_CENTER, h * 0.54, int(h * 0.48), Color.WHITE)
					else:
						var star := PackedVector2Array()
						for k in 10:
							star.append(Vector2.UP.rotated(TAU * k / 10.0) * h * (0.23 if k % 2 == 0 else 0.1))
						draw_colored_polygon(star, Color("ffb42e"))
					draw_set_transform(Vector2.ZERO)
			"mine":  # a steel square with a sea-mine on it, the fuse lit
				_round(Rect2(drop, Vector2(w, h)), shade, 8)
				_round(Rect2(sink, Vector2(w, h)), c.lightened(0.25), 8)
				_round(Rect2(Vector2(5, 5) + sink, Vector2(w - 5, h - 5)), c.darkened(0.5), 8)
				_round(Rect2(Vector2(5, 5) + sink, Vector2(w - 10, h - 10)), c.darkened(0.25), 6)
				var m3 := Vector2(h * 0.54, h * 0.54) + sink
				for i in 8:
					var a2 := TAU * i / 8.0
					draw_line(m3, m3 + Vector2.RIGHT.rotated(a2) * h * 0.38, Color("14151c"), h * 0.09, true)
				draw_circle(m3, h * 0.28, Color("14151c"))
				draw_circle(m3 - Vector2(h * 0.09, h * 0.1), h * 0.07, Color("9aa4b8"))
				draw_polyline(PackedVector2Array([m3 + Vector2(h * 0.2, -h * 0.2), m3 + Vector2(h * 0.32, -h * 0.34), m3 + Vector2(h * 0.46, -h * 0.32)]), Color("d8c090"), 4.0, true)
				for i in 8:
					draw_line(m3 + Vector2(h * 0.48, -h * 0.32), m3 + Vector2(h * 0.48, -h * 0.32) + Vector2.RIGHT.rotated(TAU * i / 8.0) * h * (0.13 if i % 2 else 0.08), Color("ffd23c"), 3.0, true)
			"tee":  # a golf ball rolling over a strip of turf to the flag
				_round(Rect2(drop, Vector2(w, h)), shade, h * 0.5)
				_round(Rect2(sink, Vector2(w, h)), c, h * 0.5)
				_round(Rect2(Vector2(6, 6) + sink, Vector2(w - 12, h - 12)), Color("23431f"), h * 0.5)
				for i in (5 if w > h * 3.9 else 0):   # a short button keeps its words clear: no bounces, then no flag
					draw_circle(Vector2(h * 0.95 + i * h * 0.13, h * (0.72 + 0.03 * i)) + sink, 2.5, Color(1, 1, 1, 0.55))
				var gb := Vector2(h * 0.52, h * 0.5) + sink
				draw_circle(gb + Vector2(2, 5), h * 0.29, Color(0, 0, 0, 0.4))
				draw_circle(gb, h * 0.29, Color("f4f6fa"))
				for i in 7:
					draw_circle(gb + (Vector2.ZERO if i == 6 else Vector2.RIGHT.rotated(TAU * i / 6.0) * h * 0.15), h * 0.034, Color("c2c9d6"))
				if w > h * 2.9:
					var hole := Vector2(w - h * 0.62, h * 0.8) + sink
					draw_set_transform(hole, 0.0, Vector2(1.0, 0.36))
					draw_circle(Vector2.ZERO, h * 0.15, Color("0c1a0a"))
					draw_set_transform(Vector2.ZERO)
					draw_line(hole, hole - Vector2(0, h * 0.62), Color("f2f2f2"), 4.0, true)
					draw_colored_polygon(PackedVector2Array([hole - Vector2(0, h * 0.62), hole - Vector2(-h * 0.36, h * 0.49), hole - Vector2(0, h * 0.35)]), Color("ff3b4e"))
			"sonar":  # a round sonar screen with a contact on it, let into a riveted plate
				_round(Rect2(drop, Vector2(w, h)), shade, 12)
				_round(Rect2(sink, Vector2(w, h)), c.darkened(0.55), 12)
				_frame(Rect2(sink, Vector2(w, h)), c.darkened(0.1), 3.0, 12)
				for x3 in [h * 1.12, w - 14.0]:
					for y3 in [13.0, h - 13.0]:
						draw_circle(Vector2(x3, y3) + sink, 3.5, c.lightened(0.2))
				var s2 := Vector2(h * 0.52, h * 0.5) + sink
				draw_circle(s2, h * 0.42, Color("03141a"))
				var sweep := PackedVector2Array([s2])
				for i in 9:
					sweep.append(s2 + Vector2.RIGHT.rotated(-1.3 + 0.95 * i / 8.0) * h * 0.4)
				draw_colored_polygon(sweep, Color(c, 0.4))
				for q3 in [0.4, 0.27, 0.13]:
					draw_arc(s2, h * q3, 0, TAU, 36, Color(c, 0.75), 2.0, true)
				draw_line(s2 - Vector2(h * 0.4, 0), s2 + Vector2(h * 0.4, 0), Color(c, 0.45), 1.5)
				draw_line(s2 - Vector2(0, h * 0.4), s2 + Vector2(0, h * 0.4), Color(c, 0.45), 1.5)
				draw_circle(s2 + Vector2(h * 0.16, -h * 0.17), h * 0.055, Color("ff5a4a"))
				draw_circle(s2 + Vector2(-h * 0.2, h * 0.13), h * 0.04, c.lightened(0.6))
			"palette":  # a painter's palette with its colours, a long dab of paint behind the word
				_shape([Vector2(h * 0.6, h * 0.16), Vector2(w - h * 0.2, h * 0.08), Vector2(w, h * 0.3), Vector2(w - h * 0.08, h * 0.62), Vector2(w - h * 0.3, h * 0.9), Vector2(h * 0.6, h * 0.86)], c, sink)
				draw_line(Vector2(h * 1.3, h * 0.24) + sink, Vector2(w - h * 0.4, h * 0.18) + sink, c.lightened(0.3), 4.0, true)
				draw_set_transform(Vector2(h * 0.64, h * 0.5) + sink, -0.12, Vector2(1.28, 0.94))
				draw_circle(Vector2(0, 5), h * 0.5, Color(0, 0, 0, 0.4))
				draw_circle(Vector2.ZERO, h * 0.5, Color("8a5a30"))
				draw_circle(Vector2.ZERO, h * 0.46, Color("c98d54"))
				draw_circle(Vector2(h * 0.2, h * 0.22), h * 0.085, Color("3a2412"))
				for i in 6:
					draw_circle(Vector2.RIGHT.rotated(PI * 0.78 + i * 0.66) * h * 0.31, h * 0.1, [Color("3c8cff"), Color("2fb457"), Color("ffd23c"), Color("ff7a2e"), Color("e8313c"), Color("a24ae0")][i])
				draw_set_transform(Vector2.ZERO)
			"pool":  # the cloth and wooden rail of a pool table, the eight at one end, the one at the other
				_round(Rect2(drop, Vector2(w, h)), shade.darkened(0.3), 16)
				_round(Rect2(sink, Vector2(w, h)), Color("6b3a1c"), 16)
				_round(Rect2(Vector2(8, 8) + sink, Vector2(w - 16, h - 16)), c.darkened(0.25), 8)
				for i in 5:
					for y4 in [4.0, h - 4.0]:
						draw_circle(Vector2(w * (i + 1) / 6.0, y4) + sink, 2.0, Color("f2e2b8"))
				for b2 in [[h * 0.5, Color("15161c"), "8"], [w - h * 0.5, Color("ffc22e"), "1"]]:
					var p2 := Vector2(b2[0], h * 0.5) + sink
					draw_circle(p2 + Vector2(3, 5), h * 0.29, Color(0, 0, 0, 0.4))
					draw_circle(p2, h * 0.29, b2[1])
					draw_circle(p2, h * 0.15, Color("fdfaf2"))
					draw_string(ThemeDB.fallback_font, p2 + Vector2(-h * 0.15, h * 0.09), b2[2], HORIZONTAL_ALIGNMENT_CENTER, h * 0.3, int(h * 0.25), Color("15161c"))
					draw_circle(p2 - Vector2(h * 0.12, h * 0.17), h * 0.045, Color(1, 1, 1, 0.75))
			"flame":  # a charred board burning along its edges
				var fire := func(base: float, up: float, tall: float, col: Color, step: float, seed: float) -> void:
					var pts := PackedVector2Array([Vector2(w - 6.0, base), Vector2(6.0, base)])
					var x := 6.0
					var i := 0
					while x < w - 6.0:
						var y := tall * (0.55 + 0.45 * absf(sin(i * 2.3 + seed)))
						var end := minf(x + step, w - 6.0)
						pts.append_array([Vector2(x + (end - x) * 0.25, base + up * y * 0.45), Vector2(x + (end - x) * 0.62, base + up * y), Vector2(x + (end - x) * 0.7, base + up * y * 0.5), Vector2(end, base + up * y * 0.12)])
						x = end
						i += 1
					draw_colored_polygon(pts, col)
				fire.call(h * 0.3 + sink.y, -1.0, h * 0.42, c.darkened(0.1), h * 0.34, 0.4)
				fire.call(h * 0.3 + sink.y, -1.0, h * 0.27, Color("ffc23c"), h * 0.27, 1.7)
				_round(Rect2(Vector2(0, h * 0.2) + sink, Vector2(w, h * 0.8)), Color("ffb03c"), 10)
				_round(Rect2(Vector2(3, h * 0.2 + 3) + sink, Vector2(w - 6, h * 0.8 - 6)), c.darkened(0.35), 9)
				_round(Rect2(Vector2(8, h * 0.2 + 8) + sink, Vector2(w - 16, h * 0.8 - 16)), Color("1c100c"), 8)
			"cup":  # a leather dice cup tipped over a felt strip, two dice rolling out
				_round(Rect2(Vector2(h * 0.3, h * 0.12) + drop, Vector2(w - h * 0.3, h * 0.8)), shade, h * 0.2)
				_round(Rect2(Vector2(h * 0.3, h * 0.12) + sink, Vector2(w - h * 0.3, h * 0.8)), c.darkened(0.42), h * 0.2)
				_frame(Rect2(Vector2(h * 0.3, h * 0.12) + sink, Vector2(w - h * 0.3, h * 0.8)), c, 3.0, h * 0.2)
				var hide_col := Color("7a4a26")
				var cup := [Vector2(0, h * 0.3), Vector2(h * 0.62, h * 0.02), Vector2(h * 0.76, h * 0.86), Vector2(h * 0.1, h * 0.92)]
				_shape(cup, hide_col.darkened(0.5), sink + Vector2(0, 5))
				_shape(cup, hide_col, sink)
				draw_line(Vector2(h * 0.1, h * 0.27) + sink, Vector2(h * 0.18, h * 0.9) + sink, hide_col.lightened(0.3), 3.0, true)
				draw_line(Vector2(h * 0.5, h * 0.1) + sink, Vector2(h * 0.62, h * 0.87) + sink, Color("e8c070"), 3.0, true)
				draw_set_transform(Vector2(h * 0.69, h * 0.44) + sink, -0.16, Vector2(0.24, 1.0))
				draw_circle(Vector2.ZERO, h * 0.42, hide_col.lightened(0.2))
				draw_circle(Vector2.ZERO, h * 0.35, Color("20120a"))
				draw_set_transform(Vector2.ZERO)
				for d in [[Vector2(h * 0.94, h * 0.36), 0.3, 2], [Vector2(h * 1.12, h * 0.72), -0.2, 3]]:
					draw_set_transform((d[0] as Vector2) + sink, d[1])
					var a := h * 0.14
					_round(Rect2(-a, -a + 3, a * 2, a * 2), Color(0, 0, 0, 0.45), 5)
					_round(Rect2(-a, -a, a * 2, a * 2), Color("fff6e4"), 5)
					for k in d[2]:
						draw_circle(Vector2.ONE * (k - (d[2] - 1) / 2.0) * a * 0.58, a * 0.2, Color("c8242c"))
					draw_set_transform(Vector2.ZERO)
			"lamps", "recall":  # square lamps, a lit cross; "recall": a few tiles to remember
				_round(Rect2(drop, Vector2(w, h)), shade, 14)
				_round(Rect2(sink, Vector2(w, h)), Color("10132a"), 14)
				_frame(Rect2(sink, Vector2(w, h)), c.darkened(0.25), 3.0, 14)
				var s := h * 0.36
				for q in 9:
					var col3 := q % 3
					var lit := q in ([1, 3, 4, 5, 7] if look == "lamps" else [1, 5, 6])
					var at := Vector2(h * 0.09 + col3 * h * 0.29, h * 0.09 + (q / 3) * h * 0.29) + sink
					var r := Rect2(at, Vector2.ONE * h * 0.24)
					if lit:
						_round(r.grow(4), Color(c, 0.28), 8)
					_round(r, c if lit else Color("1f2650"), 5)
					if lit:
						_round(Rect2(r.position + r.size * 0.2, r.size * 0.6), c.lightened(0.6), 4)
					else:
						_frame(r, Color("4a62c8"), 2.0, 5)
			"mahjong":  # a tile lying on its bamboo back, a flower of dots on its face
				_round(Rect2(drop * 1.6, Vector2(w, h)), shade.darkened(0.3), 12)
				_round(Rect2(Vector2(0, h * 0.07) + sink, Vector2(w, h)), c, 12)
				_round(Rect2(sink, Vector2(w, h * 0.96)), Color("d8ccaa"), 12)
				_round(Rect2(sink, Vector2(w, h * 0.92)), Color("fffaea"), 12)
				var m := Vector2(h * 0.5, h * 0.46) + sink
				for i in 8:
					draw_circle(m + Vector2.RIGHT.rotated(TAU * i / 8.0) * h * 0.24, h * 0.085, [Color("c8242c"), Color("1f8a5a")][i % 2])
				draw_circle(m, h * 0.13, Color("1f4fa8"))
				draw_circle(m, h * 0.06, Color("fffaea"))
				draw_arc(m, h * 0.36, 0, TAU, 32, Color("1f8a5a"), 3.0, true)
			"seeds":  # a carved board with a pit of seeds at each end
				_round(Rect2(drop, Vector2(w, h)), shade, h * 0.42)
				_round(Rect2(sink, Vector2(w, h)), c.darkened(0.42), h * 0.42)
				_frame(Rect2(sink, Vector2(w, h)).grow(-3), c.darkened(0.12), 3.0, h * 0.4)
				for i in 4:
					draw_line(Vector2(h * 1.15, h * (0.2 + 0.2 * i)) + sink, Vector2(w - h * (1.15 if w > h * 3.8 else 0.35), h * (0.22 + 0.19 * i)) + sink, Color(0, 0, 0, 0.13), 2.0, true)
				for side in (2 if w > h * 3.8 else 1):   # a short, tall one (RESUME) has one pit, or its word gets tiny
					var m2 := Vector2(h * 0.56 if side == 0 else w - h * 0.56, h * 0.5) + sink
					draw_circle(m2, h * 0.38, c.darkened(0.05))
					draw_circle(m2 + Vector2(0, 2), h * 0.345, c.darkened(0.75))
					var many := 5 if side == 0 else 3
					for i in many:
						var q2 := m2 + (Vector2.RIGHT.rotated(TAU * i / many + 0.5) * h * 0.17)
						var bead: Color = [Color("f2d06b"), Color("e85a3c"), Color("5fc8b0"), Color("f5e6c8"), Color("8a6cf0")][i]
						draw_circle(q2 + Vector2(1, 3), h * 0.09, Color(0, 0, 0, 0.5))
						draw_circle(q2, h * 0.09, bead)
						draw_circle(q2 - Vector2(h * 0.03, h * 0.03), h * 0.028, bead.lightened(0.7))
			"dots":  # a maze lane: double neon walls, a row of dots with a big one at each end
				_round(Rect2(sink, Vector2(w, h)), Color("05061a"), h * 0.3)
				_frame(Rect2(sink, Vector2(w, h)).grow(3), Color(c, 0.25), 5.0, h * 0.34)
				_frame(Rect2(sink, Vector2(w, h)), c, 3.0, h * 0.3)
				_frame(Rect2(sink, Vector2(w, h)).grow(-9), c, 3.0, h * 0.22)
				for side in 2:
					for i in 3:
						var dx := h * (0.3 + 0.27 * i)
						var at := Vector2(dx if side == 0 else w - dx, h * 0.5) + sink
						draw_circle(at, h * (0.12 if i == 0 else 0.05), Color("ffe9b0"))
			"signpost":  # a wooden signpost pointing the way
				draw_rect(Rect2(Vector2(w * 0.5 - h * 0.09, 0) + sink * 0.0, Vector2(h * 0.18, h)), Color("4a2e18"))
				var wood := c.darkened(0.25)
				var board := [Vector2(h * 0.1, h * 0.08), Vector2(w - h * 0.5, h * 0.05), Vector2(w, h * 0.47), Vector2(w - h * 0.5, h * 0.88), Vector2(h * 0.06, h * 0.86), Vector2(h * 0.2, h * 0.47)]
				_shape(board, wood.darkened(0.55), sink + Vector2(0, 6))
				_shape(board, wood, sink)
				for i in 3:
					draw_line(Vector2(h * 0.3, h * (0.24 + 0.2 * i)) + sink, Vector2(w - h * 0.42, h * (0.23 + 0.2 * i)) + sink, wood.darkened(0.22), 2.0, true)
				for x2 in [h * 0.38, w - h * 0.5]:
					draw_circle(Vector2(x2, h * 0.47) + sink, h * 0.05, Color("2a1a0e"))
					draw_circle(Vector2(x2 - 1, h * 0.47 - 1) + sink, h * 0.025, Color("c8b8a0"))
			"cord":  # a glossy cable looped round the word, two more pinned across it (Knot Untie)
				var t := h * 0.13
				var body := Rect2(Vector2(t * 0.5, t * 0.5) + sink, Vector2(w - t, h - t))
				_round(Rect2(body.position + Vector2(0, 5), body.size), Color(0, 0, 0, 0.4), h)
				_round(body, Color("10131f"), h)
				_frame(body, c.darkened(0.45), t, h * 0.5)
				_frame(body.grow(-t * 0.12), c, t * 0.74, h * 0.5)
				_frame(body.grow(-t * 0.3), c.lightened(0.55), t * 0.16, h * 0.5)
				var strands := [[Color("e8413c"), Vector2(h * 0.16, h * 0.78), Vector2(h * 0.55, h * 0.62), Vector2(h * 0.86, h * 0.2)],
					[Color("2f7de8"), Vector2(h * 0.2, h * 0.2), Vector2(h * 0.42, h * 0.55), Vector2(h * 0.9, h * 0.8)]]
				for s in strands:
					var line := PackedVector2Array()
					for i in 15:
						var k := i / 14.0
						line.append((s[1] as Vector2).lerp(s[2], k).lerp((s[2] as Vector2).lerp(s[3], k), k) + sink)
					for e in [line[0], line[14]]:
						draw_circle(e, t * 0.95, (s[0] as Color).darkened(0.45))
						draw_circle(e, t * 0.7, s[0])
					draw_polyline(line, (s[0] as Color).darkened(0.5), t * 1.05, true)
					draw_polyline(line, s[0], t * 0.8, true)
					draw_polyline(line, (s[0] as Color).lightened(0.55), t * 0.18, true)
					for e in [line[0], line[14]]:
						draw_circle(e, t * 0.3, Color.WHITE)
			"synapse":  # a lit nerve cell and its threads (IQ Test), the word on a dark strip
				_round(Rect2(drop, Vector2(w, h)), shade, h * 0.3)
				_round(Rect2(sink, Vector2(w, h)), c.darkened(0.62), h * 0.3)
				_frame(Rect2(sink, Vector2(w, h)), c, 3.0, h * 0.3)
				var cell := Vector2(h * 0.55, h * 0.5) + sink
				var far := [Vector2(h * 0.14, h * 0.2), Vector2(h * 0.2, h * 0.86), Vector2(h * 0.62, h * 0.1), Vector2(h * 0.98, h * 0.2), Vector2(h * 1.02, h * 0.82), Vector2(h * 0.58, h * 0.92)]
				for i in far.size():
					var q: Vector2 = far[i] + sink
					var bend := cell.lerp(q, 0.55) + (q - cell).orthogonal() * (0.16 if i % 2 else -0.16)
					draw_polyline(PackedVector2Array([cell, bend, q]), c.lightened(0.25), maxf(2.0, h * 0.04), true)
					draw_circle(q, h * 0.055, [Color("ffb14a"), Color("4ad6ff")][i % 2])
				draw_circle(cell, h * 0.24, c)
				draw_circle(cell, h * 0.17, c.lightened(0.45))
				draw_circle(cell, h * 0.08, Color.WHITE)
				for i in 3:   # threads running out of the other end
					var y0 := h * (0.3 + 0.2 * i)
					draw_polyline(PackedVector2Array([Vector2(w - h * 0.62, h * 0.5) + sink, Vector2(w - h * 0.4, y0) + sink, Vector2(w - h * 0.18, y0) + sink]), Color(c.lightened(0.25), 0.7), maxf(2.0, h * 0.03), true)
					draw_circle(Vector2(w - h * 0.18, y0) + sink, h * 0.05, [Color("4ad6ff"), Color("ffb14a"), Color("ff5fa8")][i])
			"path":  # numbered steps joined by a line (Hidato), the word on a dark strip
				_round(Rect2(h * 0.4, h * 0.14, w - h * 0.4, h * 0.72), Color(0, 0, 0, 0.5), h * 0.36)
				draw_rect(Rect2(h * 1.5, h * 0.82, w - h * 1.8, 3), c)
				var at := [Vector2(h * 0.30, h * 0.64) + sink, Vector2(h * 0.78, h * 0.34) + sink, Vector2(h * 1.24, h * 0.62) + sink]
				draw_polyline(PackedVector2Array(at), c.lightened(0.3), h * 0.09, true)
				var step := [Color("2fbf86"), Color("8a5cf0"), c]
				for i in 3:
					var r := h * (0.24 + 0.02 * i)
					draw_circle(at[i] + Vector2(1, 4), r, Color(0, 0, 0, 0.45))
					draw_circle(at[i], r, (step[i] as Color).darkened(0.35))
					draw_circle(at[i], r * 0.84, step[i])
					draw_string(ThemeDB.fallback_font, at[i] + Vector2(-r, r * 0.42), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, int(r * 1.2), Color("14121c") if (step[i] as Color).get_luminance() > 0.45 else Color.WHITE)
			"grid":  # a board cut into numbered rectangles (Gridmaster), the word in the big one
				var u := h / 2.0
				_round(Rect2(drop, Vector2(w, h)), shade, 8)
				var cells := [[Rect2(0, 0, u, h), Color("2bb8d6"), "4"], [Rect2(u, 0, u, u), Color("f0b429"), "1"], [Rect2(u, u, u, u), Color("e2527a"), "2"],
					[Rect2(u * 2.0, 0, w - u * 3.0, h), c, ""], [Rect2(w - u, 0, u, h), Color("7ac74f"), "6"]]
				for cell in cells:
					var r: Rect2 = cell[0]
					r = Rect2(r.position + sink, r.size).grow(-2.0)
					_round(r, (cell[1] as Color).darkened(0.25), 6)
					_frame(r.grow(-3.0), (cell[1] as Color).lightened(0.3), 2.0, 4)
					if cell[2] != "":
						draw_string(ThemeDB.fallback_font, Vector2(r.position.x, r.get_center().y + u * 0.21), cell[2], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, int(u * 0.58), Color.WHITE)
			"heart":  # a velvet bar with a big glossy heart at its head
				_round(Rect2(h * 0.4, h * 0.14 + 6, w - h * 0.4, h * 0.74), shade, h * 0.2)
				_round(Rect2(Vector2(h * 0.4, h * 0.12) + sink, Vector2(w - h * 0.4, h * 0.74)), c.darkened(0.35), h * 0.2)
				_frame(Rect2(Vector2(h * 0.4 + 5, h * 0.12 + 5) + sink, Vector2(w - h * 0.4 - 10, h * 0.74 - 10)), Color(1, 0.86, 0.6, 0.5), 2.0, h * 0.15)
				var mid := Vector2(h * 0.5, h * 0.46) + sink
				_heart(mid + Vector2(0, 5), h * 0.44, shade)
				_heart(mid, h * 0.44, c)
				draw_circle(mid + Vector2(-h * 0.24, -h * 0.2), h * 0.08, Color(1, 1, 1, 0.55))
			"fish":  # a fish swimming left, tail at the end, the word along its side
				var pts: Array = []
				var bx := w - h * 0.62
				for i in 25:   # the body: nose on the left, thin at the tail
					var a := PI - TAU * 0.5 * i / 24.0
					pts.append(Vector2(bx * 0.5 + cos(a) * bx * 0.5, h * 0.5 - sin(a) * h * (0.46 if cos(a) < 0.4 else lerpf(0.46, 0.30, (cos(a) - 0.4) / 0.6))))
				pts.append_array([Vector2(bx + h * 0.02, h * 0.40), Vector2(w, h * 0.06), Vector2(w - h * 0.16, h * 0.5), Vector2(w, h * 0.94), Vector2(bx + h * 0.02, h * 0.60)])
				for i in range(1, 24):
					var a := -TAU * 0.5 * i / 24.0
					pts.append(Vector2(bx * 0.5 + cos(a) * bx * 0.5, h * 0.5 - sin(a) * h * (0.46 if cos(a) < 0.4 else lerpf(0.46, 0.30, (cos(a) - 0.4) / 0.6))))
				_shape(pts, shade, drop)
				_shape(pts, c.darkened(0.2), sink)
				for i in 3:
					draw_arc(Vector2(h * (0.52 + 0.0 * i), h * 0.5) + sink, h * 0.30, -PI * 0.38, PI * 0.38, 14, c.lightened(0.3), 3.0, true)
				draw_circle(Vector2(h * 0.38, h * 0.38) + sink, h * 0.095, Color.WHITE)
				draw_circle(Vector2(h * 0.36, h * 0.38) + sink, h * 0.05, Color("10131c"))
				for i in 3:
					draw_line(Vector2(w - h * 0.42, h * (0.42 + 0.08 * i)) + sink, Vector2(w - h * 0.14, h * (0.24 + 0.26 * i)) + sink, Color(shade, 0.6), 2.0)
			"hexes":  # a honeycomb plate: a lit cell at the head, half cells behind the word
				var hexa := func(at: Vector2, r: float) -> Array:
					var out: Array = []
					for i in 6:
						out.append(at + Vector2.UP.rotated(TAU * i / 6.0) * r)
					return out
				var cut := h * 0.28
				var plate: Array = [Vector2(h * 0.5, h * 0.14), Vector2(w - cut, h * 0.14), Vector2(w, h * 0.5), Vector2(w - cut, h * 0.86), Vector2(h * 0.5, h * 0.86)]
				_shape(plate, shade, drop)
				_shape(plate, c.darkened(0.35), sink)
				var mid := Vector2(h * 0.48, h * 0.5) + sink
				_shape(hexa.call(mid, h * 0.52), shade, Vector2(0, 4))
				_shape(hexa.call(mid, h * 0.52), c)
				_shape(hexa.call(mid, h * 0.38), c.lightened(0.25))
				_tri(mid, h * 0.16, shade)
			"photo":  # a snapshot with a face, clipped to a card
				_round(Rect2(h * 0.4, h * 0.16 + 6, w - h * 0.4, h * 0.70), shade, 10)
				_round(Rect2(Vector2(h * 0.4, h * 0.14) + sink, Vector2(w - h * 0.4, h * 0.70)), c.darkened(0.25), 10)
				draw_set_transform(Vector2(h * 0.46, h * 0.5) + sink, -0.08)
				_round(Rect2(-h * 0.36 + 3, -h * 0.46 + 4, h * 0.72, h * 0.92), Color(0, 0, 0, 0.4), 4)
				_round(Rect2(-h * 0.36, -h * 0.46, h * 0.72, h * 0.92), Color("fbf7ec"), 4)
				_round(Rect2(-h * 0.30, -h * 0.40, h * 0.60, h * 0.64), c.lightened(0.35), 2)
				draw_circle(Vector2(0, -h * 0.13), h * 0.14, shade)
				_round(Rect2(-h * 0.22, h * 0.04, h * 0.44, h * 0.20), shade, h * 0.10)
				draw_set_transform(Vector2.ZERO)
			"marble":  # a glass marble with a swirl, its track under the word
				var r := h * 0.46
				var mid := Vector2(r + 3, h * 0.48) + sink
				_round(Rect2(r, h * 0.12, w - r - 4, h * 0.70), Color(0, 0, 0, 0.45), h * 0.14)
				_round(Rect2(r, h * 0.80, w - r - 4, 4), c, 2)
				draw_circle(mid + Vector2(2, 5), r, Color(0, 0, 0, 0.4))
				draw_circle(mid, r, c.darkened(0.35))
				draw_circle(mid + Vector2(r, r) * 0.05, r * 0.86, c)
				draw_arc(mid + Vector2(-r * 0.5, r * 0.25), r * 0.8, -PI * 0.42, PI * 0.22, 18, Color(1, 1, 1, 0.75), r * 0.2, true)
				draw_arc(mid + Vector2(-r * 0.2, r * 0.4), r * 0.7, -PI * 0.42, PI * 0.12, 18, c.darkened(0.5), r * 0.13, true)
				draw_circle(mid - Vector2(r, r) * 0.38, r * 0.2, Color(1, 1, 1, 0.85))
			"candle":  # a candle burning at the head of a line of melted wax
				var x := h * 0.26
				for i in 4:
					draw_circle(Vector2(x, h * 0.24), h * (0.42 - 0.08 * i), Color(c, 0.07 + 0.03 * i))
				_round(Rect2(0, h * 0.86, w, 5), Color(c, 0.75), 3)
				_round(Rect2(x - h * 0.13, h * 0.42, h * 0.26, h * 0.48), Color("efe4cc"), 6)
				_round(Rect2(x - h * 0.13, h * 0.42, h * 0.08, h * 0.26), Color("fffaf0"), 4)
				_round(Rect2(x - h * 0.22, h * 0.82, h * 0.44, h * 0.09), Color("d8c9a8"), 6)
				draw_line(Vector2(x, h * 0.42), Vector2(x, h * 0.33), Color("2a1c14"), 3.0)
				_shape([Vector2(x, h * 0.02), Vector2(x + h * 0.085, h * 0.22), Vector2(x + h * 0.06, h * 0.33), Vector2(x, h * 0.37), Vector2(x - h * 0.06, h * 0.33), Vector2(x - h * 0.085, h * 0.22)], c)
				_shape([Vector2(x, h * 0.14), Vector2(x + h * 0.04, h * 0.26), Vector2(x, h * 0.35), Vector2(x - h * 0.04, h * 0.26)], Color("fff6d0"))
			"wheel":  # a prize wheel with its pointer
				var r := h * 0.47
				var mid := Vector2(r + 3, h * 0.5) + sink * 0.5
				_round(Rect2(r, h * 0.16, w - r, h * 0.68), Color(0, 0, 0, 0.5), h * 0.2)
				draw_rect(Rect2(h * 1.1, h * 0.82, w - h * 1.2, 3), c)
				draw_circle(mid, r, Color("fff2d0"))
				var seg := [c, Color("ffd23c"), Color("35c2e8"), Color("ff7a3c")]
				for i in 8:
					var a0 := TAU * i / 8.0
					var wedge := PackedVector2Array([mid])
					for k in 6:
						wedge.append(mid + Vector2.RIGHT.rotated(a0 + TAU / 8.0 * k / 5.0) * r * 0.9)
					draw_colored_polygon(wedge, seg[i % 4])
				draw_circle(mid, r * 0.26, Color("fff2d0"))
				_tri(mid, r * 0.14, shade)
				_shape([mid + Vector2(-r * 0.16, -r * 1.06), mid + Vector2(r * 0.16, -r * 1.06), mid + Vector2(0, -r * 0.7)], Color("d3202a"))
			"rack":  # the blue rack of Four in a Row: a red disc in the hole on the left, a yellow one on the right
				_round(Rect2(0, h * 0.10, w, h * 0.90), c.darkened(0.55), h * 0.16)
				_round(Rect2(sink, Vector2(w, h * 0.92)), c, h * 0.16)
				_round(Rect2(Vector2(6, 5) + sink, Vector2(w - 12, 5)), c.lightened(0.35), 3)
				var r := h * 0.33
				for d in [[r + h * 0.14, Color("e8322e")], [w - r - h * 0.14, Color("ffcf1f")]]:
					var mid := Vector2(d[0], h * 0.47) + sink
					draw_circle(mid, r * 1.10, c.darkened(0.45))
					draw_circle(mid, r, d[1])
					draw_arc(mid, r * 0.68, 0.0, TAU, 28, (d[1] as Color).darkened(0.22), maxf(2.0, r * 0.12), true)
					draw_arc(mid, r * 0.88, PI * 1.05, PI * 1.6, 14, Color(1, 1, 1, 0.55), maxf(2.0, r * 0.08), true)
			"gostone":  # a polished stone set on a strip of the wooden board (Five in a Row)
				var r := h * 0.46
				var strip := Rect2(Vector2(r, h * 0.10) + sink, Vector2(w - r, h * 0.76))
				_round(Rect2(strip.position + Vector2(0, h * 0.08), strip.size), Color("7a5228"), 8)
				_round(strip, Color("e6bf86"), 8)
				draw_line(strip.position + Vector2(0, strip.size.y * 0.5), strip.position + Vector2(strip.size.x - 4.0, strip.size.y * 0.5), Color(0.35, 0.2, 0.05, 0.22), 2.0)
				var gx := strip.position.x + h * 0.9
				while gx < w - 10.0:
					draw_line(Vector2(gx, strip.position.y), Vector2(gx, strip.end.y), Color(0.35, 0.2, 0.05, 0.22), 2.0)
					gx += h * 0.72
				var mid := Vector2(r + 2, h * 0.48) + sink
				draw_circle(mid + Vector2(2, h * 0.07), r * 0.97, Color(0, 0, 0, 0.4))
				draw_circle(mid, r * 0.97, c.darkened(0.22))
				draw_circle(mid - Vector2(r, r) * 0.06, r * 0.88, c)
				draw_circle(mid - Vector2(r, r) * 0.30, r * 0.34, Color(1, 1, 1, 0.55))
			"card":  # a playing card on its side, a pip in two corners
				_round(Rect2(0, 6, w, h - 6), Color(0, 0, 0, 0.5), 16)
				_round(Rect2(Vector2(0, 0) + sink, Vector2(w, h - 8)), Color("fffaf0"), 16)
				_frame(Rect2(Vector2(7, 7) + sink, Vector2(w - 14, h - 22)), c, 2.0, 10)
				for pip in [Vector2(h * 0.24, h * 0.26) + sink, Vector2(w - h * 0.24, h * 0.66) + sink]:
					if colors.has("oros"):   # cfg "play_colors": ["oros"] -- a Spanish deck has coins, not hearts
						draw_circle(pip, h * 0.12, Color("b8790e"))
						draw_circle(pip, h * 0.1, Color("ffc93c"))
						draw_arc(pip, h * 0.06, 0.0, TAU, 20, Color("b8790e"), maxf(1.5, h * 0.018), true)
						draw_circle(pip, h * 0.025, Color("b8790e"))
					else:
						_heart(pip, h * 0.11, c)
			"plank":  # a sawn board, two nails
				var wood := c.darkened(0.25)
				var pts: Array = [Vector2(4, h * 0.06), Vector2(w * 0.5, 0), Vector2(w - 2, h * 0.04), Vector2(w - 8, h * 0.4),
					Vector2(w, h * 0.72), Vector2(w - 5, h * 0.96), Vector2(w * 0.45, h), Vector2(0, h * 0.95), Vector2(8, h * 0.55)]
				_shape(pts, shade, drop)
				_shape(pts, wood, sink * 0.5)
				for i in 4:
					var y := h * (0.2 + 0.2 * i)
					draw_polyline(PackedVector2Array([Vector2(16, y), Vector2(w * 0.3, y + 4), Vector2(w * 0.62, y - 3), Vector2(w - 18, y + 2)]), Color(shade, 0.55), 2.0)
				for x in [20.0, w - 20.0]:
					draw_circle(Vector2(x, h * 0.5), 6.0, Color(0, 0, 0, 0.5))
					draw_circle(Vector2(x - 1, h * 0.5 - 1), 4.5, Color("b9c0c8"))
			"stone":  # a chiselled slab
				var rock := c.darkened(0.3)
				var pts: Array = [Vector2(w * 0.03, h * 0.1), Vector2(w * 0.2, 0), Vector2(w * 0.72, h * 0.03), Vector2(w * 0.96, h * 0.08), Vector2(w, h * 0.4),
					Vector2(w * 0.97, h * 0.9), Vector2(w * 0.7, h), Vector2(w * 0.24, h * 0.96), Vector2(w * 0.02, h * 0.88), Vector2(0, h * 0.45)]
				_shape(pts, shade, drop)
				_shape(pts, rock, sink * 0.5)
				draw_polyline(_pts(pts.slice(0, 4)), rock.lightened(0.45), 5.0)
				draw_polyline(_pts(pts.slice(5, 9)), Color(0, 0, 0, 0.4), 5.0)
				draw_polyline(PackedVector2Array([Vector2(w * 0.86, h * 0.06), Vector2(w * 0.84, h * 0.24), Vector2(w * 0.88, h * 0.34)]), Color(0, 0, 0, 0.45), 2.5)
				draw_polyline(PackedVector2Array([Vector2(w * 0.1, h * 0.92), Vector2(w * 0.13, h * 0.74), Vector2(w * 0.09, h * 0.64)]), Color(0, 0, 0, 0.45), 2.5)
			"pencil":
				var e := h * 0.3
				var tip := h * 0.8
				_round(Rect2(6, 8, w - tip, h - 8), Color(0, 0, 0, 0.4), 12)
				_round(Rect2(0, 0, e + 14, h - 6), Color("f58aa0"), 14)
				draw_rect(Rect2(e, 0, h * 0.16, h - 6), Color("b9c0c8"))
				draw_line(Vector2(e + h * 0.05, 0), Vector2(e + h * 0.05, h - 6), Color("7b838c"), 3.0)
				var bx := e + h * 0.16
				draw_rect(Rect2(bx, 0, w - tip - bx, h - 6), c)
				draw_rect(Rect2(bx, 0, w - tip - bx, (h - 6) * 0.2), color.lightened(0.3))
				draw_rect(Rect2(bx, (h - 6) * 0.8, w - tip - bx, (h - 6) * 0.2), color.darkened(0.25))
				draw_colored_polygon(PackedVector2Array([Vector2(w - tip, 0), Vector2(w, (h - 6) * 0.5), Vector2(w - tip, h - 6)]), Color("f3d3a2"))
				draw_colored_polygon(PackedVector2Array([Vector2(w - tip * 0.34, (h - 6) * 0.33), Vector2(w, (h - 6) * 0.5), Vector2(w - tip * 0.34, (h - 6) * 0.67)]), shade)
			"tiles":  # the word on letter tiles
				_tiles(b, c, shade, sink, w, h)
			"bubble":  # a glossy pill
				_round(Rect2(0, 8, w, h - 8), shade, h * 0.5)
				_round(Rect2(Vector2.ZERO + sink * 0.5, Vector2(w, h - 6)), c, h * 0.5)
				_round(Rect2(h * 0.32, h * 0.08 + sink.y * 0.5, w - h * 0.64, h * 0.26), Color(1, 1, 1, 0.32), h * 0.13)
				draw_circle(Vector2(w - h * 0.3, h * 0.62), h * 0.05, Color(1, 1, 1, 0.5))
			"neon":  # a glass tube, no fill
				var box := Rect2(8, 8, w - 16, h - 16)
				_round(box, Color(c.darkened(0.88 if dark else 0.68), 0.9), h * 0.3)
				for g in [[18.0, 0.10], [11.0, 0.2], [6.0, 0.55]]:
					_frame(box, Color(c, g[1]), g[0], h * 0.3)
				_frame(box.grow(-2), color.lerp(Color.WHITE, 0.7), 2.0, h * 0.28)
			"bulbs":  # a theatre sign
				_round(Rect2(0, 6, w, h - 6), Color(0, 0, 0, 0.5), 14)
				_round(Rect2(0, 0, w, h - 6), c.darkened(0.35), 14)
				_round(Rect2(16, 16, w - 32, h - 38), c.darkened(0.62), 8)
				var nx := maxi(6, int(w / 30.0))
				for i in nx + 1:
					var x := lerpf(10.0, w - 10.0, float(i) / nx)
					for y in [9.0, h - 15.0]:
						_bulb(Vector2(x, y), i % 2 == 0)
				var ny := maxi(1, int(h / 34.0))
				for i in range(1, ny):
					for x in [10.0, w - 10.0]:
						_bulb(Vector2(x, lerpf(9.0, h - 15.0, float(i) / ny)), i % 2 == 0)
			"scroll":  # parchment on two rollers
				draw_rect(Rect2(14, h * 0.1 + 6, w - 28, h * 0.8), Color(0, 0, 0, 0.45))
				draw_rect(Rect2(14, h * 0.1, w - 28, h * 0.8), Color("ecd6a4"))
				draw_rect(Rect2(14, h * 0.1, w - 28, h * 0.1), Color(0, 0, 0, 0.12))
				draw_line(Vector2(38, h * 0.18), Vector2(w - 38, h * 0.18), Color(color, 0.7), 2.0)
				draw_line(Vector2(38, h * 0.82), Vector2(w - 38, h * 0.82), Color(color, 0.7), 2.0)
				for x in [0.0, w - 28.0]:
					_round(Rect2(x, 0, 28, h), Color("c9a565") if not down else Color("b08d50"), 12)
					_round(Rect2(x + 6, 4, 7, h - 8), Color(1, 1, 1, 0.3), 4)
					_round(Rect2(x + 4, -5, 20, 10), color.darkened(0.3), 5)
					_round(Rect2(x + 4, h - 5, 20, 10), color.darkened(0.3), 5)
			"hazard":  # a steel hatch with warning stripes
				_round(Rect2(0, 6, w, h - 6), Color(0, 0, 0, 0.55), 8)
				_round(Rect2(Vector2.ZERO + sink * 0.5, Vector2(w, h - 6)), Color("343b45"), 8)
				for side in [0.0, w - 38.0]:
					var n := int(h / 22.0) + 1
					for i in n:
						var y0 := (h - 8.0) * i / n
						var y1 := y0 + (h - 8.0) / n * 0.5
						draw_colored_polygon(PackedVector2Array([Vector2(side + 6, y0 + 8), Vector2(side + 32, y0), Vector2(side + 32, y1), Vector2(side + 6, y1 + 8)]), c)
				draw_line(Vector2(48, 7), Vector2(w - 48, 7), Color(1, 1, 1, 0.25), 2.0)
				if not b.get_children().any(func(k): return k is Label and k.text != ""):   # the small line under PLAY stands there
					draw_line(Vector2(48, h - 14), Vector2(w - 48, h - 14), c, 3.0)
			"pixel":  # stepped corners, two flat tones
				var u := maxf(5.0, roundf(h / 13.0))
				for lay in [[Vector2(0, u), shade], [sink * 0.5, c]]:
					var o: Vector2 = lay[0]
					draw_rect(Rect2(o + Vector2(u * 2, 0), Vector2(w - u * 4, h - u)), lay[1])
					draw_rect(Rect2(o + Vector2(u, u), Vector2(w - u * 2, h - u * 3)), lay[1])
					draw_rect(Rect2(o + Vector2(0, u * 2), Vector2(w, h - u * 5)), lay[1])
				draw_rect(Rect2(Vector2(u * 2, u) + sink * 0.5, Vector2(w - u * 4, u)), color.lightened(0.5))
				draw_rect(Rect2(Vector2(u, u * 2) + sink * 0.5, Vector2(u, u * 2)), color.lightened(0.5))
				draw_rect(Rect2(Vector2(u * 2, h - u * 3) + sink * 0.5, Vector2(w - u * 4, u)), color.darkened(0.3))
			"candy":  # a wrapped sweet with stripes
				for side in [0.0, 1.0]:
					var x := 0.0 if side == 0.0 else w
					var d := 1.0 if side == 0.0 else -1.0
					_shape([Vector2(x, h * 0.12), Vector2(x + d * 34, h * 0.42), Vector2(x + d * 34, h * 0.58), Vector2(x, h * 0.88), Vector2(x + d * 9, h * 0.5)], color.lightened(0.35))
				_round(Rect2(22, 7, w - 44, h - 7), shade, h * 0.34)
				_round(Rect2(Vector2(22, 0) + sink * 0.5, Vector2(w - 44, h - 7)), c, h * 0.34)
				for x in [h * 0.55, h * 0.85, w - h * 0.98, w - h * 0.68]:
					draw_colored_polygon(PackedVector2Array([Vector2(x + 12, 2), Vector2(x + 24, 2), Vector2(x + 6, h - 9), Vector2(x - 6, h - 9)]), Color(1, 1, 1, 0.38))
				_round(Rect2(h * 0.5, h * 0.09, w - h, h * 0.1), Color(1, 1, 1, 0.4), h * 0.05)
			"die":  # a die beside the word
				var r := h * 0.86
				var at := Vector2(4, h * 0.05) + sink * 0.5
				_round(Rect2(r * 0.5, h * 0.2, w - r * 0.5, h * 0.62), Color(0, 0, 0, 0.5), 16)
				draw_line(Vector2(r + 14, h * 0.82), Vector2(w - 12, h * 0.82), c, 4.0)
				_round(Rect2(at + Vector2(0, 7), Vector2(r, r)), shade, r * 0.2)
				_round(Rect2(at, Vector2(r, r)), c, r * 0.2)
				for q in [Vector2(0.25, 0.25), Vector2(0.75, 0.25), Vector2(0.5, 0.5), Vector2(0.25, 0.75), Vector2(0.75, 0.75)]:
					draw_circle(at + q * r, r * 0.095, Color.WHITE if color.get_luminance() < 0.7 else Color("22202a"))
			"gem":  # a long cut stone
				var k := h * 0.32
				var pts: Array = [Vector2(k, 0), Vector2(w - k, 0), Vector2(w, h * 0.42), Vector2(w - k, h - 4), Vector2(k, h - 4), Vector2(0, h * 0.42)]
				_shape(pts, shade, drop)
				_shape(pts, c, sink * 0.5)
				draw_colored_polygon(PackedVector2Array([pts[0], pts[1], Vector2(w - k * 1.7, h * 0.2), Vector2(k * 1.7, h * 0.2)]), Color(1, 1, 1, 0.42))
				draw_colored_polygon(PackedVector2Array([pts[0], Vector2(k * 1.7, h * 0.2), Vector2(k * 0.95, h * 0.42), pts[5]]), Color(1, 1, 1, 0.22))
				draw_colored_polygon(PackedVector2Array([pts[1], pts[2], Vector2(w - k * 0.95, h * 0.42), Vector2(w - k * 1.7, h * 0.2)]), Color(1, 1, 1, 0.1))
				draw_colored_polygon(PackedVector2Array([pts[5], Vector2(k * 0.95, h * 0.42), Vector2(k * 1.7, h * 0.78), pts[4]]), Color(0, 0, 0, 0.12))
				draw_colored_polygon(PackedVector2Array([pts[4], Vector2(k * 1.7, h * 0.78), Vector2(w - k * 1.7, h * 0.78), pts[3]]), Color(0, 0, 0, 0.25))
			"wave":  # a tank of water
				var fill := PackedVector2Array()
				var line := PackedVector2Array()
				for i in 41:
					var q := Vector2(w * i / 40.0, h * 0.14 + sin(i * 0.75) * h * 0.07 + sink.y)
					fill.append(q)
					line.append(q)
				fill.append(Vector2(w, h - 14))
				fill.append(Vector2(w - 14, h))
				fill.append(Vector2(14, h))
				fill.append(Vector2(0, h - 14))
				draw_colored_polygon(fill, c)
				draw_rect(Rect2(14, h * 0.76, w - 28, h * 0.24 - 1), Color(shade, 0.35))
				draw_polyline(line, Color(1, 1, 1, 0.9), 4.0, true)
				for q in [Vector2(0.07, 0.5), Vector2(0.1, 0.72), Vector2(0.92, 0.45), Vector2(0.95, 0.68)]:
					draw_arc(Vector2(q.x * w, q.y * h), h * 0.05, 0, TAU, 14, Color(1, 1, 1, 0.7), 2.0, true)
			"flag":  # a race start: the end of the plate is chequered
				var k := h * 0.2
				var pts: Array = [Vector2(k, 0), Vector2(w, 0), Vector2(w - k, h - 6), Vector2(0, h - 6)]
				_shape(pts, shade, drop)
				_shape(pts, c, sink * 0.5)
				var cell := (h - 6.0) / 4.0
				for row in 4:
					for col in 3:
						var x := w - k - cell * 3.0 + col * cell + k * (1.0 - (row + 0.5) / 4.0) - 2.0
						draw_rect(Rect2(x, row * cell, cell, cell), Color.WHITE if (row + col) % 2 == 0 else Color("15151b"))
			"target":  # a bullseye, an arrow shaft under the word
				var r := h * 0.46
				var mid := Vector2(r + 3, h * 0.5)
				draw_circle(mid + drop, r, Color(0, 0, 0, 0.5))
				var tones := [Color.WHITE, c, Color.WHITE, c]
				for i in 4:
					draw_circle(mid, r * (1.0 - i * 0.25), tones[i])
				var y := h * 0.86
				draw_line(mid, Vector2(h * 1.02, y), Color("4b2f17"), 5.0)
				draw_line(Vector2(h * 1.0, y), Vector2(w - 26, y), Color("8a5a2b"), 5.0)
				for i in 3:
					var x := w - 34 + i * 10
					draw_line(Vector2(x, y), Vector2(x + 10, y - 11), c, 4.0)
					draw_line(Vector2(x, y), Vector2(x + 10, y + 11), c, 4.0)
			"chalk":  # drawn on the board by hand
				for lay in [[0.0, 0.9], [4.0, 0.45]]:
					var o: float = lay[0]
					draw_polyline(PackedVector2Array([Vector2(10 + o, 12), Vector2(w * 0.4, 6 + o), Vector2(w - 9 - o, 10), Vector2(w - 5, h * 0.5 + o), Vector2(w - 12, h - 9 - o),
						Vector2(w * 0.55, h - 5 - o), Vector2(7 + o, h - 10), Vector2(11, h * 0.45 - o), Vector2(13 + o, 7)]), Color(color.lerp(Color.WHITE, 0.45), lay[1] * (0.7 if down else 1.0)), 4.0, true)
				for i in 5:
					var x := w * 0.06 + i * 7.0
					draw_line(Vector2(x, h - 20), Vector2(x + 12, h - 34), Color(color.lerp(Color.WHITE, 0.45), 0.35), 3.0)
			"patch":  # felt, stitched on
				_round(Rect2(0, 6, w, h - 6), Color(0, 0, 0, 0.45), 20)
				_round(Rect2(Vector2.ZERO + sink * 0.5, Vector2(w, h - 6)), c, 20)
				_dashes(Rect2(9, 9, w - 18, h - 24), color.lerp(Color.WHITE, 0.75), 14.0, 9.0, 3.0)
			"rope":  # a board with a rope laid round it
				_round(Rect2(4, 8, w - 8, h - 8), Color(0, 0, 0, 0.45), 14)
				_round(Rect2(4, 2, w - 8, h - 10), c.darkened(0.12), 14)
				_frame(Rect2(5, 3, w - 10, h - 12), Color("a97c43"), 10.0, 14)
				_dashes(Rect2(5, 3, w - 10, h - 12), Color("e8c88f"), 9.0, 6.0, 6.0)
			"paper":  # a torn sheet from an exercise book
				var pts: Array = [Vector2(0, 2), Vector2(w - 6, 0)]
				for i in 9:
					pts.append(Vector2(w - (0.0 if i % 2 == 0 else 9.0), h * (0.08 + 0.1 * i)))
				pts.append_array([Vector2(w - 4, h - 6), Vector2(3, h - 4)])
				_shape(pts, Color(0, 0, 0, 0.4), Vector2(4, 6))
				_shape(pts, Color("fdfbf1") if not down else Color("e9e5d3"))
				for i in 4:
					draw_line(Vector2(6, h * (0.22 + 0.2 * i)), Vector2(w - 14, h * (0.22 + 0.2 * i)), Color(0.35, 0.55, 0.9, 0.35), 2.0)
				draw_line(Vector2(38, 4), Vector2(38, h - 7), Color(color, 0.8), 2.5)
				for i in 3:
					draw_circle(Vector2(19, h * (0.2 + 0.3 * i)), 5.5, Color(0, 0, 0, 0.35))
			"bolt":  # both ends jagged like a flash
				var pts: Array = [Vector2(26, 0), Vector2(w - 4, 0), Vector2(w - 24, h * 0.38), Vector2(w - 8, h * 0.44), Vector2(w - 34, h - 5),
					Vector2(4, h - 5), Vector2(24, h * 0.6), Vector2(8, h * 0.54)]
				_shape(pts, shade, drop)
				_shape(pts, c, sink * 0.5)
				draw_line(Vector2(32, 6), Vector2(w - 18, 6), Color(1, 1, 1, 0.5), 3.0)
			"planet":  # a ringed world, the word in the sky beside it
				var r := h * 0.34
				var mid := Vector2(h * 0.62, h * 0.5)
				draw_circle(mid, r + 7, Color(c, 0.18))
				draw_arc(mid, r * 1.0, 0, TAU, 40, Color(c, 0.6), 3.0, true)
				_ring(mid, r * 1.75, r * 0.5, PI, TAU, color.lerp(Color.WHITE, 0.6))
				draw_circle(mid, r, c)
				draw_circle(mid + Vector2(-r * 0.25, -r * 0.28), r * 0.5, Color(1, 1, 1, 0.18))
				draw_circle(mid + Vector2(r * 0.35, r * 0.3), r * 0.18, Color(shade, 0.5))
				_ring(mid, r * 1.75, r * 0.5, 0.0, PI, color.lerp(Color.WHITE, 0.6))
				draw_line(Vector2(h * 1.3, h * 0.86), Vector2(w - 10, h * 0.86), Color(c, 0.9), 3.0)
				for q in [Vector2(0.97, 0.2), Vector2(0.9, 0.12), Vector2(0.5, 0.08)]:
					draw_circle(Vector2(q.x * w, q.y * h), 2.5, Color.WHITE)
			"leaf":  # one long leaf, its vein under the word
				var top_line := PackedVector2Array()
				var under := PackedVector2Array()
				for i in 21:
					var f := i / 20.0
					top_line.append(Vector2(w * f, h * 0.5 - pow(sin(PI * f), 0.42) * h * 0.48))
					under.append(Vector2(w * f, h * 0.5 + pow(sin(PI * f), 0.42) * h * 0.46))
				under.reverse()
				var all := top_line.duplicate()
				all.append_array(under.slice(1, 20))
				var low := PackedVector2Array()
				for q in all:
					low.append(q + Vector2(0, 5))
				draw_colored_polygon(low, shade)
				draw_colored_polygon(all, c)
				for i in range(2, 9):
					var x := w * i / 10.0
					draw_line(Vector2(x, h * 0.84), Vector2(x + h * 0.14, h * 0.7), Color(shade, 0.4), 2.0)
				draw_line(Vector2(w * 0.1, h * 0.84), Vector2(w * 0.9, h * 0.84), Color(shade, 0.55), 3.0)
			"bone":
				var ivory := Color("f1e9d2") if not down else Color("d8cfb6")
				for lay in [[drop, Color(0, 0, 0, 0.5)], [Vector2.ZERO, ivory]]:
					var o: Vector2 = lay[0]
					for x in [h * 0.25, w - h * 0.25]:
						draw_circle(o + Vector2(x, h * 0.26), h * 0.24, lay[1])
						draw_circle(o + Vector2(x, h * 0.70), h * 0.24, lay[1])
					draw_rect(Rect2(o + Vector2(h * 0.25, h * 0.12), Vector2(w - h * 0.5, h * 0.72)), lay[1])
				draw_line(Vector2(h * 0.6, h * 0.77), Vector2(w - h * 0.6, h * 0.77), Color(color, 0.5), 3.0)
			"hud":  # targeting brackets, a scan line
				# Solid enough to read over a busy picture (Ball Drop's phone Landing, 2026-12-31): deep colour, bright edge.
				draw_rect(Rect2(10, 8, w - 20, h - 16), Color(c.darkened(0.62 if not down else 0.45), 0.93))
				draw_rect(Rect2(10, 8, w - 20, (h - 16) * 0.5), Color(c, 0.16))
				draw_rect(Rect2(10, 8, w - 20, h - 16), Color(c, 0.75), false, 2.0)
				var k := h * 0.26
				for q in [[Vector2(4, 4), 1, 1], [Vector2(w - 4, 4), -1, 1], [Vector2(4, h - 4), 1, -1], [Vector2(w - 4, h - 4), -1, -1]]:
					var a: Vector2 = q[0]
					draw_polyline(PackedVector2Array([a + Vector2(k * q[1], 0), a, a + Vector2(0, k * q[2])]), c.lightened(0.2), 5.0)
				for i in int(h / 9.0) - 1:
					draw_line(Vector2(12, 12 + i * 9), Vector2(w - 12, 12 + i * 9), Color(c, 0.09), 2.0)
				_tri(Vector2(20, h * 0.5), 7.0, c.lightened(0.3))
				draw_line(Vector2(w - 24, h * 0.38), Vector2(w - 24, h * 0.62), c.lightened(0.3), 4.0)
			"domino":  # a domino tile, pips on both ends
				_round(Rect2(0, 7, w, h - 7), shade, 16)
				_round(Rect2(Vector2.ZERO + sink * 0.5, Vector2(w, h - 7)), Color("fbf5e4"), 16)
				var e := h * 0.62
				for x in [e, w - e]:
					draw_line(Vector2(x, 9), Vector2(x, h - 16), Color(color, 0.7), 3.0)
				for q in [Vector2(0.28, 0.24), Vector2(0.72, 0.24), Vector2(0.5, 0.47), Vector2(0.28, 0.7), Vector2(0.72, 0.7)]:
					draw_circle(Vector2(q.x * e, q.y * h), h * 0.055, c)
				for q in [Vector2(0.28, 0.24), Vector2(0.5, 0.47), Vector2(0.72, 0.7)]:
					draw_circle(Vector2(w - e + q.x * e, q.y * h), h * 0.055, c)
			"brick":
				_round(Rect2(0, 6, w, h - 6), Color(0, 0, 0, 0.5), 6)
				var bh := (h - 6.0) / 4.0
				draw_rect(Rect2(0, 0, w, h - 6), Color("0c0a12"))   # bricks knocked out in the middle: the word stands in the hole
				var bw := maxf(34.0, w / 10.0)
				var word_w := 0.0
				for part in b.text.split("\n"):
					word_w = maxf(word_w, b.get_theme_font("font").get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x)
				for row in 4:
					var x := -bw * 0.5 if row % 2 == 1 else 0.0
					var i := 0
					while x < w - 2.0:
						var x0 := maxf(x, 0.0) + 2.0
						var x1 := minf(x + bw, w) - 2.0
						var hole := (row == 1 or row == 2) and x1 > w * 0.5 - word_w * 0.5 - 8.0 and x0 < w * 0.5 + word_w * 0.5 + 8.0
						if x1 > x0 and not hole:
							draw_rect(Rect2(x0, row * bh + 2.0, x1 - x0, bh - 4.0), c.darkened(0.22 + 0.07 * ((i + row) % 3)))
						x += bw
						i += 1
			"book":  # a leather cover, gilt lines
				_round(Rect2(6, 8, w - 8, h - 8), Color("f3ead2"), 8)
				_round(Rect2(Vector2.ZERO + sink * 0.5, Vector2(w - 6, h - 8)), c.darkened(0.3), 10)
				draw_rect(Rect2(20, 0, 5, h - 8), Color(0, 0, 0, 0.35))
				_frame(Rect2(34, 9, w - 52, h - 26), Color("e8c56a"), 2.5, 6)
				for q in [Vector2(34, 9), Vector2(w - 18, 9), Vector2(34, h - 17), Vector2(w - 18, h - 17)]:
					draw_circle(q, 5.0, Color("e8c56a"))
			"crown":  # five points and a jewelled band
				var pts: Array = [Vector2(0, h * 0.1), Vector2(w * 0.14, h * 0.28), Vector2(w * 0.26, h * 0.02), Vector2(w * 0.38, h * 0.26), Vector2(w * 0.5, 0),
					Vector2(w * 0.62, h * 0.26), Vector2(w * 0.74, h * 0.02), Vector2(w * 0.86, h * 0.28), Vector2(w, h * 0.1), Vector2(w * 0.97, h - 6), Vector2(w * 0.03, h - 6)]
				_shape(pts, shade, drop)
				_shape(pts, c, sink * 0.5)
				if not b.get_children().any(func(k): return k is Label and k.text != ""):
					draw_line(Vector2(w * 0.035, h * 0.87), Vector2(w * 0.965, h * 0.87), Color(shade, 0.7), 4.0)
				for i in 5:
					draw_circle([Vector2(4, h * 0.1), Vector2(w * 0.26, h * 0.04), Vector2(w * 0.5, h * 0.03), Vector2(w * 0.74, h * 0.04), Vector2(w - 4, h * 0.1)][i], 6.0, color.lightened(0.6))
			"buzzer":  # a quiz-show buzzer from the side: a glowing dome on a dark foot
				_round(Rect2(0, h * 0.6, w, h * 0.4), Color("0b0d1c"), h * 0.2)
				_round(Rect2(h * 0.04, h * 0.57, w - h * 0.08, h * 0.32), Color("2b3050"), h * 0.16)
				draw_line(Vector2(h * 0.3, h * 0.87), Vector2(w - h * 0.3, h * 0.87), Color(0.35, 0.75, 1.0, 0.8), 3.0, true)
				var push := sink * 1.5   # pressed: the dome goes down into its foot
				_round(Rect2(Vector2(h * 0.14, 0) + push, Vector2(w - h * 0.28, h * 0.76 - push.y)), c.darkened(0.45), h * 0.38)
				_round(Rect2(Vector2(h * 0.14, 0) + push, Vector2(w - h * 0.28, h * 0.68 - push.y)), c, h * 0.34)
				_round(Rect2(Vector2(h * 0.4, h * 0.05) + push, Vector2(w - h * 0.8, h * 0.13)), Color(1, 1, 1, 0.38), h * 0.065)
			"cell":  # a living cell: a soft skin, a nucleus, small round things afloat in it
				var skin: Array = []
				for i in 72:
					var a := TAU * i / 72.0
					var wob := 1.0 + 0.035 * sin(a * 7.0) + 0.025 * sin(a * 11.0 + 1.3)
					var sx := pow(absf(cos(a)), 0.34) * signf(cos(a))   # a long pill, not an oval
					var sy := pow(absf(sin(a)), 0.7) * signf(sin(a))
					skin.append(Vector2(w * 0.5 + sx * (w * 0.5 - 5.0) * (0.965 + 0.035 * wob), h * 0.5 + sy * (h * 0.5 - 6.0) * wob * 0.94) + sink * 0.5)
				var edge := _pts(skin)
				edge.append(edge[0])
				draw_polyline(edge, Color(c, 0.25), 12.0, true)
				draw_colored_polygon(_pts(skin), c.darkened(0.68))
				draw_polyline(edge, c, 4.0, true)
				var nuc := Vector2(h * 0.56, h * 0.5) + sink * 0.5
				draw_circle(nuc, h * 0.29, Color(c, 0.35))
				draw_circle(nuc, h * 0.21, c.darkened(0.15))
				draw_circle(nuc + Vector2(-h * 0.05, -h * 0.05), h * 0.08, c.lightened(0.55))
				for q in [Vector2(0.94, 0.26), Vector2(1.0, 0.72), Vector2(-0.4, 0.3), Vector2(-0.28, 0.62), Vector2(-0.62, 0.74)]:
					var at := Vector2(q.x * h + (w if q.x < 0.0 else 0.0), q.y * h) + sink * 0.5
					draw_circle(at, h * 0.055, Color(c, 0.55))
					draw_arc(at, h * 0.055, 0, TAU, 14, c.lightened(0.3), 1.5, true)
			"coffin":  # a coffin on its back, the head to the right: planks, nails, a brass cross on the lid
				var sh := w - h * 0.95   # the shoulders
				var box: Array = [Vector2(0, h * 0.2), Vector2(sh, 0), Vector2(w, h * 0.24), Vector2(w, h * 0.72), Vector2(sh, h - 6), Vector2(0, h * 0.76)]
				var wood := c.darkened(0.42)
				_shape(box, Color("140b07"), drop)
				_shape(box, wood, sink * 0.5)
				var lid: Array = [Vector2(8, h * 0.2 + 8.0), Vector2(sh, 9), Vector2(w - 9, h * 0.24 + 6.0), Vector2(w - 9, h * 0.72 - 6.0), Vector2(sh, h - 15), Vector2(8, h * 0.76 - 8.0)]
				_shape(lid, c.darkened(0.24), sink * 0.5)
				for k in [0.36, 0.6]:
					draw_line(Vector2(9, h * k), Vector2(w - 10, h * k), Color(0, 0, 0, 0.28), 2.5)
				var rim := _pts(lid)
				rim.append(rim[0])
				draw_polyline(rim, c.lightened(0.2), 2.0, true)
				for p in lid:
					draw_circle(p + (Vector2(w * 0.5, h * 0.47) - p).normalized() * 9.0, 3.0, Color("d9b45a"))
				var x := w - h * 0.52
				var gold := Color("d9b45a")
				draw_rect(Rect2(x - h * 0.27, h * 0.45, h * 0.62, h * 0.075), gold)
				draw_rect(Rect2(x + h * 0.06, h * 0.3, h * 0.075, h * 0.375), gold)
			"bullet":  # a rifle cartridge on its side: rim, brass case, copper tip
				var top := h * 0.06
				var low := h - 6.0
				var mid := (top + low) * 0.5
				var neck := w - h * 0.95
				var tip: Array = [Vector2(neck, top + h * 0.12)]
				for i in 9:   # the rounded nose
					var a := -PI * 0.5 + PI * i / 8.0
					tip.append(Vector2(w - h * 0.62 + cos(a) * h * 0.6, mid + sin(a) * (low - top - h * 0.24) * 0.5))
				tip.append(Vector2(neck, low - h * 0.12))
				_shape(tip, shade, drop)
				_shape(tip, Color("b5623a") if not down else Color("9a5230"), sink * 0.5)
				var shell: Array = [Vector2(h * 0.2, top), Vector2(neck - h * 0.16, top), Vector2(neck + h * 0.1, top + h * 0.1), Vector2(neck + h * 0.1, low - h * 0.1),
					Vector2(neck - h * 0.16, low), Vector2(h * 0.2, low)]
				_shape(shell, shade, drop)
				_shape(shell, c, sink * 0.5)
				_round(Rect2(0, top - 3.0, h * 0.13, low - top + 6.0), c.darkened(0.1), 4)
				_round(Rect2(h * 0.11, top + h * 0.09, h * 0.1, low - top - h * 0.18), c.darkened(0.45), 2)
				draw_rect(Rect2(h * 0.22, top + h * 0.12, neck - h * 0.4, h * 0.1), Color(1, 1, 1, 0.38))
				if not b.get_children().any(func(k): return k is Label and k.text != ""):
					draw_rect(Rect2(h * 0.22, low - h * 0.2, neck - h * 0.4, h * 0.14), Color(shade, 0.35))
				draw_rect(Rect2(neck + h * 0.16, top + h * 0.24, h * 0.42, h * 0.07), Color(1, 1, 1, 0.35))
			"bar":  # an ingot
				var k := h * 0.26
				_shape([Vector2(k, 0), Vector2(w - k, 0), Vector2(w, h - 4), Vector2(0, h - 4)], shade, drop * 0.5)
				_shape([Vector2(k, 0), Vector2(w - k, 0), Vector2(w - k * 0.45, h * 0.78), Vector2(k * 0.45, h * 0.78)], c)
				draw_colored_polygon(PackedVector2Array([Vector2(k * 0.45, h * 0.78), Vector2(w - k * 0.45, h * 0.78), Vector2(w, h - 4), Vector2(0, h - 4)]), color.darkened(0.3))
				draw_colored_polygon(PackedVector2Array([Vector2(w * 0.72, 3), Vector2(w * 0.78, 3), Vector2(w * 0.72, h * 0.76), Vector2(w * 0.66, h * 0.76)]), Color(1, 1, 1, 0.3))
			"kerb":  # a strip of track between two kerbs
				draw_rect(Rect2(0, 0, w, h), Color("26282e") if not down else Color("1a1b20"))
				var n := maxi(6, int(w / 44.0))
				for i in n:
					for y in [0.0, h * 0.89]:
						draw_rect(Rect2(w * i / n, y, w / n + 0.5, h * 0.11), c if i % 2 == 0 else Color.WHITE)
				for i in 3:
					draw_rect(Rect2(12 + i * 9, h * 0.5 - 2, 5, 4), Color(1, 1, 1, 0.5))
					draw_rect(Rect2(w - 17 - i * 9, h * 0.5 - 2, 5, 4), Color(1, 1, 1, 0.5))
			"film":  # a strip of film
				draw_rect(Rect2(0, 0, w, h), Color("14141a"))
				draw_rect(Rect2(8, h * 0.17, w - 16, h * 0.66), c.darkened(0.25 if not down else 0.45))
				var n := maxi(8, int(w / 30.0))
				for i in n:
					for y in [h * 0.05, h * 0.87]:
						_round(Rect2(w * (i + 0.22) / n, y, w / n * 0.56, h * 0.08), Color("f3efe4"), 3)
			"carton":  # a taped cardboard box, printed like a parcel
				_round(Rect2(0, 6, w, h - 6), Color(0, 0, 0, 0.5), 4)
				var o := Vector2(0, sink.y * 0.5)
				_round(Rect2(o, Vector2(w, h - 6)), c, 4)
				draw_rect(Rect2(o + Vector2(0, h * 0.80), Vector2(w, h * 0.2 - 7)), color.darkened(0.22))   # the side below the lid
				draw_line(o + Vector2(0, h * 0.80), o + Vector2(w, h * 0.80), color.darkened(0.45), 2.0)
				draw_line(o + Vector2(3, 2), o + Vector2(w - 3, 2), Color(1, 1, 1, 0.45), 2.0)
				for side in [0.0, w - 20.0]:   # packing tape over both ends
					draw_rect(Rect2(o + Vector2(side, 0), Vector2(20, h - 6)), Color(0.96, 0.89, 0.70, 0.75))
					draw_line(o + Vector2(side + 5, 0), o + Vector2(side + 5, h - 6), Color(1, 1, 1, 0.5), 2.0)
				var print_ink := Color(color.darkened(0.72), 0.85)
				for x in [32.0, w - 50.0]:   # this way up
					for i in 2:
						var ax: float = x + i * 11.0
						draw_colored_polygon(_pts([Vector2(ax - 5, h * 0.40), Vector2(ax, h * 0.27), Vector2(ax + 5, h * 0.40)], o), print_ink)
						draw_rect(Rect2(o + Vector2(ax - 1.5, h * 0.39), Vector2(3, h * 0.19)), print_ink)
					draw_rect(Rect2(o + Vector2(x - 6, h * 0.62), Vector2(23, 2.5)), print_ink)

	func _round(r: Rect2, col: Color, rad: float) -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = col
		sb.set_corner_radius_all(int(minf(rad, minf(r.size.x, r.size.y) * 0.5)))
		draw_style_box(sb, r)

	func _frame(r: Rect2, col: Color, width: float, rad: float) -> void:
		var sb := StyleBoxFlat.new()
		sb.draw_center = false
		sb.border_color = col
		sb.set_border_width_all(int(maxf(1.0, width)))
		sb.set_corner_radius_all(int(rad + width * 0.5))
		draw_style_box(sb, r.grow(width * 0.5))

	func _tri(at: Vector2, r: float, col: Color) -> void:
		draw_colored_polygon(PackedVector2Array([at + Vector2(-r * 0.6, -r * 0.9), at + Vector2(r, 0), at + Vector2(-r * 0.6, r * 0.9)]), col)

	func _tri_up(at: Vector2, r: float, col: Color) -> void:
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r * 0.8, r * 0.5), at + Vector2(-r * 0.8, r * 0.5)]), col)

	func _heart(at: Vector2, r: float, col: Color) -> void:
		draw_circle(at + Vector2(-r * 0.5, -r * 0.3), r * 0.56, col)
		draw_circle(at + Vector2(r * 0.5, -r * 0.3), r * 0.56, col)
		draw_colored_polygon(PackedVector2Array([at + Vector2(-r * 1.0, -r * 0.05), at + Vector2(0, -r * 0.35), at + Vector2(r * 1.0, -r * 0.05), at + Vector2(0, r * 1.1)]), col)

	func _bulb(at: Vector2, lit: bool) -> void:
		draw_circle(at, 7.0, Color(1.0, 0.85, 0.4, 0.3 if lit else 0.0))
		draw_circle(at, 4.0, Color("fff3c4") if lit else Color("c98f3a"))

	func _ring(mid: Vector2, rx: float, ry: float, a0: float, a1: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in 21:
			var a := lerpf(a0, a1, i / 20.0)
			pts.append(mid + Vector2(cos(a) * rx, sin(a) * ry).rotated(-0.32))
		draw_polyline(pts, col, 5.0, true)

	## Stitches round a rectangle, all in one draw call.
	func _dashes(r: Rect2, col: Color, dash: float, space: float, width: float) -> void:
		var pts := PackedVector2Array()
		var corners := [r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y), r.position]
		for i in 4:
			var a: Vector2 = corners[i]
			var d: Vector2 = (corners[i + 1] - a)
			var length := d.length()
			d = d.normalized()
			var t := 10.0
			while t + dash < length - 6.0:
				pts.append(a + d * t)
				pts.append(a + d * (t + dash))
				t += dash + space
		if pts.size() > 1:
			draw_multiline(pts, col, width)

	func _tiles(b: Button, c: Color, shade: Color, sink: Vector2, w: float, h: float) -> void:
		var lines := b.text.split("\n", false)
		var word := lines[0].replace("▶", "").replace("⚡", "").strip_edges().to_upper() if lines.size() > 0 else ""
		if word == "":
			return
		var sub: String = lines[1].strip_edges() if lines.size() > 1 else ""
		var heart := word.find("❤")   # "CONTINUE  ❤ 1": the word on tiles, the hearts left under it
		if heart > 0:
			sub = word.substr(heart)
			word = word.left(heart).strip_edges()
		var small := 0.3 if heart > 0 else 0.17
		var th := h * ((0.66 if heart > 0 else 0.70) if sub != "" else 0.92)
		var n := word.length()
		var units := float(n) - 0.55 * word.count(" ")   # a space is not a whole tile
		var t := minf(th, (w - 8.0) / units - 5.0)
		var x := (w - units * (t + 5.0) + 5.0) * 0.5
		var font := b.get_theme_font("font")
		var fs := int(t * 0.68)
		var y0 := (th - t) * 0.5
		var cut := word.find(" ")   # two words stand on two lines when that makes bigger tiles
		var t2 := minf(th * 0.5 - 3.0, (w - 8.0) / maxf(cut, n - cut - 1) - 5.0)
		var two := cut > 0 and word.count(" ") == 1 and t2 > t * 1.05
		if two:
			t = t2
			fs = int(t * 0.68)
			x = (w - cut * (t + 5.0) + 5.0) * 0.5
			y0 = th * 0.5 - t - 4.0
		if t < 26.0:   # too many letters for tiles a phone can show: one long tile with the word on it
			if not colors.is_empty():
				c = colors[0]
				shade = c.darkened(0.5)
			if heart > 0:
				word += "  " + sub
				sub = ""
				th = h * 0.94
			_round(Rect2(0, 6, w, th - 4), shade, 12)
			_round(Rect2(Vector2.ZERO + sink * 0.5, Vector2(w, th - 5)), c, 12)
			fs = int(th * 0.5)
			while fs > 14 and font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w - 28.0:
				fs -= 1
			var at := Vector2(0, th * 0.5 + fs * 0.34)
			draw_string_outline(font, at, word, HORIZONTAL_ALIGNMENT_CENTER, w, fs, 8, Color(0.05, 0.05, 0.09))
			draw_string(font, at, word, HORIZONTAL_ALIGNMENT_CENTER, w, fs, Color.WHITE)
			n = 0
		for i in n:
			if word[i] == " " and two:
				x = (w - (n - cut - 1) * (t + 5.0) + 5.0) * 0.5 - t - 5.0
				y0 = th * 0.5 + 1.0
			elif word[i] == " ":
				x -= (t + 5.0) * 0.55
			else:
				if not colors.is_empty():
					c = colors[i % colors.size()]
					shade = c.darkened(0.5)
				var o := Vector2(x, y0 + (2.0 if i % 2 == 0 else -1.0)) + sink * 0.5
				_round(Rect2(o + Vector2(0, 5), Vector2(t, t)), shade, t * 0.14)
				_round(Rect2(o, Vector2(t, t - 1)), c, t * 0.14)
				_round(Rect2(o + Vector2(3, 2), Vector2(t - 6, t * 0.12)), Color(1, 1, 1, 0.4), 3)
				var cw := font.get_string_size(word[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				draw_string(font, o + Vector2((t - cw) * 0.5, t * 0.75), word[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("22180e") if c.get_luminance() > 0.4 else Color.WHITE)
			x += t + 5.0
		if sub != "":
			draw_string_outline(font, Vector2(0, h - 6), sub, HORIZONTAL_ALIGNMENT_CENTER, w, int(h * small), 8, Color(0, 0, 0, 0.8))
			draw_string(font, Vector2(0, h - 6), sub, HORIZONTAL_ALIGNMENT_CENTER, w, int(h * small), Color.WHITE)

## Re-reads the save and the stats (called every time the Landing shows).
func refresh() -> void:
	var path: String = cfg.get("save_path", "")
	var can_resume: bool = cfg.has("resume") and path != "" and FileAccess.file_exists(path)
	if cfg.has("can_resume"):
		can_resume = cfg.has("resume") and bool(cfg.can_resume.call())
	resume_btn.visible = can_resume
	if can_resume:
		var detail: String = str(cfg.resume_text.call()) if cfg.has("resume_text") else ""
		resume_btn.text = "▶  " + tr(str(cfg.get("resume_label", "Resume"))) + ("   ·   " + detail if detail != "" else "")
	var last := _last_mode()
	# Quick Play only when there's a choice to skip (one way to play is
	# already one tap on the Landing).
	quick_btn.visible = not last.is_empty() and _solo.size() + _multi.size() > 1
	# A game whose new game deletes the save keeps Quick Play off while Resume is there, so one
	# wrong tap next to ▶ Resume can't throw the saved game away (cfg "quick_with_save": false).
	if can_resume and not bool(cfg.get("quick_with_save", true)):
		quick_btn.visible = false
	if quick_btn.visible:
		quick_btn.text = "⚡  " + tr("Quick Play") + "\n" + tr(str(last.get("text", ""))).strip_edges()
	if _style != null:
		_style.refresh()
	else:
		_dress_stack()
	_submit_board()

# ---------- Landing ----------

func _build_home() -> void:
	home = Control.new()
	home.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(home)
	home.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = BG
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	home.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# A game that picks another Landing style (cfg "landing": "orbs" + "landing_style": its landing_styles.gd)
	# lays the same actions out itself; an unknown style (null) falls back to the stack below.
	if cfg.has("landing") and cfg.has("landing_style"):
		_style = cfg.landing_style.build(self, home)
		if _style != null:
			_add_floating_footer()
			return
	var art_path: String = cfg.get("art", "")
	if art_path != "" and ResourceLoader.exists(art_path):
		_add_art(home, load(art_path))
	elif bg_texture(str(consts.get("ID", ""))) != null:
		# No art of its own: the shared felt (card games) or leather (the rest).
		_add_art(home, bg_texture(str(consts.get("ID", ""))))
	else:
		var grid := Control.new()
		grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grid.draw.connect(draw_grid.bind(grid))
		home.add_child(grid)
		grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	home.add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_drag = _DragScroll.new()
	scroll.add_child(_drag)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 40)
	scroll.add_child(margin)
	_home_margin = margin
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16)
	margin.add_child(box)

	# ← Hub: the only way from a game to the hub (N1).
	var top := HBoxContainer.new()
	var hub := neon_button(tr("← Hub") if solo() == null else tr("More games") + " →", BUTTON, 24, 60)
	hub.custom_minimum_size.x = 150
	hub.pressed.connect(_on_hub_pressed)
	top.add_child(hub)
	box.add_child(top)

	if cfg.has("logo"):
		_logo = Control.new()
		_logo.custom_minimum_size = Vector2(0, cfg.get("logo_height", 190))
		_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_logo.draw.connect(_draw_logo)
		box.add_child(_logo)

	var title := Label.new()
	title.text = tr(cfg.get("title", consts.get("TITLE", ""))).to_upper()
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", _title_size(title.text))
	title.add_theme_color_override("font_color", accent.lerp(Color.WHITE, 0.72))
	title.add_theme_color_override("font_outline_color", Color(accent, 0.6))
	title.add_theme_constant_override("outline_size", 12)
	box.add_child(title)
	_title_label = title
	if cfg.has("art") and ResourceLoader.exists(art_path) and cfg.has("art_title"):
		# The art has the title painted in: no second title while it is on
		# screen, and the subtitle sits just under the painted one.
		box.alignment = BoxContainer.ALIGNMENT_BEGIN  # line up with the picture
		_art_title_gap = gap(0)
		box.add_child(_art_title_gap)
		box.sort_children.connect(_fit_art_title.bind(home, load(art_path)))

	var sub_text: String = cfg.get("subtitle", consts.get("GOAL", ""))
	if sub_text != "":
		var sub := label(tr(sub_text), 24, DIM, true, true)
		if cfg.has("art"):  # readable over the picture
			sub.add_theme_color_override("font_color", WHITE)
			sub.add_theme_color_override("font_outline_color", Color(BG, 0.9))
			sub.add_theme_constant_override("outline_size", 8)
		box.add_child(sub)

	var rating := _rating_row()  # [2026-11-23] now added at the bottom of the menu

	box.add_child(gap(6))
	resume_btn = neon_button("", GO, 30, 84)
	resume_btn.pressed.connect(_on_resume)
	box.add_child(resume_btn)
	quick_btn = neon_button("", BUTTON, 26, 92)
	quick_btn.pressed.connect(_on_quick)
	box.add_child(quick_btn)

	_split_modes()
	var both: bool = not _solo.is_empty() and not _multi.is_empty()
	if not _solo.is_empty():
		box.add_child(_group_button(_solo, false, both))
	if not _multi.is_empty():
		box.add_child(_group_button(_multi, true, both))
	# The game's own ways to play (cfg "play"): lessons, a daily puzzle...
	for p in cfg.get("play", []):
		var pb := neon_button(_mode_text(p), BUTTON, 30, 100 if p.has("sub") else 84)
		pb.pressed.connect(_on_play_item.bind(p))
		box.add_child(pb)

	var more := GridContainer.new()
	_more = more
	more.columns = 2
	more.add_theme_constant_override("h_separation", 16)
	more.add_theme_constant_override("v_separation", 16)
	if _compact():
		# Compact: one "☰ More" button; the cards fold out under it, like a tree.
		_more_toggle = neon_button("", BUTTON, 20, 52)
		_more_toggle.pressed.connect(_on_more_toggle)
		box.add_child(_more_toggle)
		var indent := MarginContainer.new()
		indent.add_theme_constant_override("margin_left", 24)
		indent.add_child(more)
		box.add_child(indent)
		more.columns = 1
		more.add_theme_constant_override("v_separation", 8)
		_set_more_open(false)
	else:
		box.add_child(_section(tr("More")))
		box.add_child(more)
	var items := [[tr("❓ How to Play"), BUTTON, _show_overlay.bind(null, "info")]]
	if _board_key() != "none":
		items.append([tr("🏆 Leaderboard"), BUTTON, _show_leaderboard])
	if info and info.has_method("achievement_rows"):
		items.append([tr("🏅 Achievements"), BUTTON, _show_achievements])
	items.append([tr("📊 Statistics"), BUTTON, _show_stats])
	items.append([tr("⚙ Options"), BUTTON, _show_options])
	# A game's own screens (cfg "more": [[English text, colour, callable], ...]).
	for it in cfg.get("more", []):
		items.append([tr(str(it[0])), it[1], it[2]])
	for it in items:
		var b := neon_button(it[0], BUTTON, 20 if _compact() else 26, 48 if _compact() else 74)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_more.bind(it[2]))
		more.add_child(b)
	_add_fact_card(box)
	_footer = make_footer()   # STANDARDS §19b, inline at the end of the stack (it scrolls with it)
	box.add_child(_footer)
	if rating != null:
		box.add_child(rating)
	if _compact():
		_compact_sizes(box)
	get_viewport().size_changed.connect(_fit_home_layout)
	_fit_home_layout()

## The ways to play, split into what the Landing shows under Single player / Multiplayer.
func _split_modes() -> void:
	var modes: Array = cfg.get("modes", []).duplicate()
	if cfg.has("online"):
		var inv := _invite_mode()
		if not inv.is_empty():
			modes.append(inv)
	_solo = modes.filter(func(m): return not m.get("multi", false))
	_multi = modes.filter(func(m): return m.get("multi", false))

## cfg "compact": the Landing as a small column at the side, so the game's key art shows.
func _compact() -> bool:
	return bool(cfg.get("compact", false))

## Compact: smaller title and play buttons (the More cards are already small).
func _compact_sizes(box: Control) -> void:
	for c in box.get_children():
		if c is Label and c.get_theme_font_size("font_size") > 40:
			c.add_theme_font_size_override("font_size", 40)
		elif c is Button and c != _more_toggle:
			var two_lines: bool = "\n" in (c as Button).text or c == quick_btn or c == resume_btn
			c.add_theme_font_size_override("font_size", 20)
			c.custom_minimum_size.y = 64.0 if two_lines else 52.0

func _on_more_toggle() -> void:
	if not _dragged():
		_set_more_open(not _more.visible)

func _set_more_open(open: bool) -> void:
	_more.visible = open
	_more_toggle.text = ("▾  " if open else "☰  ") + tr("More")
## §15: one optional "Did you know?" on the Landing, never in the way of play.
## "Ages 7+ · Cartoon violence" before play: the hub's age rating for this game
## (manifest "content"). Older apps don't have Catalog.rating_text, so nothing shows
## there. 16+ games also get a small Help link (crisis help screen).
func _rating_row() -> Control:
	var catalog := get_node_or_null("/root/Catalog")
	if catalog == null or not catalog.has_method("rating_text"):
		return null
	var gid := str(consts.get("ID", ""))
	if gid == "":
		gid = _scene_game_id()
	var game: Dictionary = catalog.get_game(gid)
	var text: String = str(catalog.rating_text(game))
	if text == "":
		return null
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.add_child(label(text, 20, DIM, true, true))
	if int(game.get("min_age", 0)) >= 16 and ResourceLoader.exists("res://scenes/hub/help.tscn"):
		var help := Button.new()
		help.text = tr("Help")
		help.flat = true
		help.focus_mode = Control.FOCUS_NONE
		help.add_theme_font_size_override("font_size", 20)
		help.add_theme_color_override("font_color", DIM)
		help.pressed.connect(_open_help)
		col.add_child(help)
	return col

## Before STANDARDS §19b (2026-12-14) this was the Landing's "App v0.38.2 · game v9" line. Landing styles
## (landing_styles.gd, a game's own style such as Bridge Master's landing_slabs.gd) still call it and hide
## what it returns when space is short, but the footer must always show: so it returns null now and the
## kit floats the footer over those Landings instead (_add_floating_footer).
func _version_row() -> Control:
	return null

## STANDARDS §19b: the small Landing footer: grey Viral skull logo, then "Ages 7+ · v14 · Oct 2026".
## Built once here for every game (never per game). Each part shows only when known: the rating from the
## manifest "content" block, the version of the pack you have (else the published one), the month-year the
## game was added (manifest "added"). Older apps lack the logo file or Catalog: those parts are left out.
func make_footer() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "KitFooter"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var logo_path := FOOTER_LOGO
	if not ResourceLoader.exists(logo_path):
		logo_path = "res://games/%s/viral_logo.png" % _footer_game_id()   # a pack that carries its own copy
	if ResourceLoader.exists(logo_path):
		var tex := TextureRect.new()
		tex.name = "FooterLogo"
		tex.texture = load(logo_path)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.custom_minimum_size = Vector2(28, 28)
		tex.modulate = Color(1, 1, 1, 0.6)
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(tex)
	var text := footer_text()
	if text != "":
		var l := label(text, 17, Color(1, 1, 1, 0.55), false, false)
		l.name = "FooterText"
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
		l.add_theme_constant_override("outline_size", 5)
		row.add_child(l)
	return row

func _footer_game_id() -> String:
	var gid := str(consts.get("ID", ""))
	return gid if gid != "" else _scene_game_id()

## "Ages 7+ · v14 · Oct 2026" (each part only when known).
func footer_text() -> String:
	var parts: Array = []
	var catalog := get_node_or_null("/root/Catalog")
	var game: Dictionary = {}
	if catalog != null and catalog.has_method("get_game"):
		game = catalog.get_game(_footer_game_id())
	if bool(game.get("has_content", false)):
		parts.append(tr("Ages %d+") % int(game.get("min_age", 3)))
	var v := 0
	if catalog != null and catalog.has_method("local_version"):
		v = int(catalog.local_version(_footer_game_id()))
	if v <= 0:
		v = int(game.get("version", 0))
	if v > 0:
		parts.append("v%d" % v)
	var when := footer_month(str(game.get("added", "")))
	if when != "":
		parts.append(when)
	return " · ".join(parts)

## "2026-10-04" (or "2026-10") -> "Oct 2026" / "Oct 2026" in Spanish ("Ene", "Feb"...); "" when unknown.
func footer_month(date: String) -> String:
	var bits := date.split("-")
	if bits.size() < 2 or not bits[0].is_valid_int() or not bits[1].is_valid_int():
		return ""
	var m := bits[1].to_int()
	if m < 1 or m > 12:
		return ""
	return "%s %s" % [tr(FOOTER_MONTHS[m - 1]), bits[0]]

## A styled Landing (menu styles, carousel) draws its own layout: the footer floats over it, at the
## bottom, in the first spot that covers no button (centre, then left, then right; above a bottom bar of
## buttons that fills the row; logo only if the text doesn't fit anywhere; hidden if nothing fits). A game that still builds its own "Footer" keeps it.
func _add_floating_footer() -> void:
	_footer = make_footer()
	_footer_floats = true
	home.add_child(_footer)
	_footer.visible = false
	get_viewport().size_changed.connect(_queue_place_footer)
	_queue_place_footer()

func _queue_place_footer() -> void:
	if _footer == null or not _footer_floats:
		return
	call_deferred("_place_footer")
	# Landing rows slide / fade in: place again once they have settled.
	get_tree().create_timer(0.7).timeout.connect(_place_footer)   # runs while the Landing pauses the tree

func _place_footer() -> void:
	if _footer == null or not is_instance_valid(_footer) or not _footer_floats:
		return
	if home.find_child("Footer", true, false) != null:   # the game's own (pre-§19b) footer
		_footer.queue_free()
		_footer = null
		return
	var on_landing := home.visible and (screens.is_empty() or current_screen() == "landing")
	if not on_landing or home.size.x < 10.0:
		_footer.visible = false
		return
	var blockers := _footer_blockers()
	var text: Control = _footer.get_node_or_null("FooterText")
	for logo_only in [false, true]:
		if text != null:
			text.visible = not logo_only
		elif logo_only:
			break
		_footer.reset_size()
		var sz := _footer.get_combined_minimum_size()
		var y := home.size.y - sz.y - 10.0
		# The bottom row first; if a bar of buttons fills it, just above that bar (twice at most).
		for step in 3:
			var xs := [(home.size.x - sz.x) * 0.5, 16.0, home.size.x - sz.x - 16.0]
			var top := y
			for x in xs:
				var r := Rect2(Vector2(x, y), sz)
				var clear := true
				for b in blockers:
					if (b as Rect2).intersects(r.grow(4.0)):
						clear = false
						top = minf(top, (b as Rect2).position.y)
				if clear:
					_footer.position = r.position
					_footer.size = sz
					_footer.visible = true
					return
			y = top - sz.y - 6.0
			if y < home.size.y * 0.6:   # only in the bottom part of the Landing
				break
	_footer.visible = false

## Rects (in home's space) of everything tappable on the Landing: buttons and small input-taking Controls.
func _footer_blockers() -> Array:
	var out: Array = []
	var inv := home.get_global_transform().affine_inverse()
	var area := home.size.x * home.size.y
	var stack: Array = home.get_children()
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n == _footer or not (n is CanvasItem) or not (n as CanvasItem).visible:
			continue
		stack.append_array(n.get_children())
		if n.has_method("footer_avoid"):
			# drawn decoration a style asks the footer to keep off (landing_styles Rules: the ornament)
			var gx: Transform2D = inv * (n as CanvasItem).get_global_transform()
			for r in n.footer_avoid():
				var rr: Rect2 = r
				out.append(Rect2(gx * rr.position, Vector2.ZERO).expand(gx * rr.end))
		if not (n is Control):
			continue
		var c := n as Control
		var tappable := c is BaseButton or (c.mouse_filter == Control.MOUSE_FILTER_STOP and c.size.x * c.size.y < area * 0.25)
		if not tappable or c.size.x < 2.0 or c.size.y < 2.0:
			continue
		var g := c.get_global_transform()
		var a: Vector2 = inv * (g * Vector2.ZERO)
		var b: Vector2 = inv * (g * c.size)
		out.append(Rect2(a, Vector2.ZERO).expand(b))
	return out

func _open_help() -> void:
	var path := "res://scripts/common/consent.gd"
	if not ResourceLoader.exists(path):
		return
	load(path).help_back_scene = str(solo().hub_scene()) if solo() != null else "res://scenes/hub/hub.tscn"
	get_tree().change_scene_to_file("res://scenes/hub/help.tscn")

func _add_fact_card(box: Control) -> void:
	var facts: Array = consts.get("FACTS", [])
	if facts.is_empty():
		return
	box.add_child(gap(4))
	var panel := PanelContainer.new()
	var sb := neon_box(BUTTON)
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", sb)
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.gui_input.connect(_on_fact_input)
	box.add_child(panel)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(col)
	var head := label(tr("💡 Did you know?"), 22, BUTTON)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(head)
	_fact_label = label("", 22, WHITE, true)
	_fact_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_fact_label)
	_fact_i = randi() % facts.size()
	_show_fact()

func _show_fact() -> void:
	var facts: Array = consts.get("FACTS", [])
	_fact_label.text = tr(str(facts[_fact_i % facts.size()]))

func _on_fact_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and not _dragged():
		_fact_i += 1
		_show_fact()

## The Landing's button for a group of modes: one way to play with no pickers
## starts straight away (N6); otherwise it opens that group's setup screen.
func _group_button(modes: Array, multi: bool, both: bool) -> Button:
	var color: Color = BUTTON
	if modes.size() == 1 and not cfg.has("extra"):
		return _mode_button(modes[0], color)
	var heading := str(cfg.get("multi_heading" if multi else "solo_heading", ""))
	var text: String
	if heading != "":
		text = tr(heading)
	elif not both:
		text = "▶  " + tr("Play")
	else:
		text = tr("👥 Multiplayer") if multi else tr("🎮 Single player")
	var sub: String = tr("%d ways to play") % modes.size() if modes.size() > 1 else tr(str(modes[0].get("text", ""))).strip_edges()
	var b := neon_button(text + "\n" + sub, color, 30, 100)
	b.pressed.connect(_on_group.bind(multi))
	return b

## Sideways phones: a shorter logo, tighter margins and three buttons per row
## under More, so the play buttons are on screen without scrolling far.
## The game's Landing art (cfg "art", its own media in res://games/<id>/):
## fills the screen, cropped not stretched, under a veil that darkens toward
## the bottom so the buttons stay readable.
func _add_art(parent: Control, tex: Texture2D) -> void:
	if _compact():
		_add_side_art(parent, tex)
		return
	var art := TextureRect.new()
	art.texture = tex
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var grad := Gradient.new()
	grad.set_color(0, Color(BG, 0.15))
	grad.set_color(1, Color(BG, 0.78))
	grad.add_point(0.35, Color(BG, 0.4))
	var fill := GradientTexture2D.new()
	fill.gradient = grad
	fill.fill_from = Vector2(0, 0)
	fill.fill_to = Vector2(0, 1)
	fill.width = 4
	fill.height = 256
	var veil := TextureRect.new()
	veil.texture = fill
	veil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	veil.stretch_mode = TextureRect.STRETCH_SCALE
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

## cfg "art_title" = [top, bottom] of the title painted in the Landing art, as
## fractions of the picture's height. While that band is on screen the kit's
## title hides and the gap under it puts the subtitle just below the painted
## title (and the drawn logo, if any); when the crop cuts it off (sideways,
## compact) the kit's title and logo show.
## Runs after every layout of the Landing column; the gap's top does not
## depend on its own height, so it settles in one pass.
func _fit_art_title(home: Control, tex: Texture2D) -> void:
	if _art_title_gap == null or tex == null:
		return
	var band: Array = cfg.get("art_title", [0.0, 0.0])
	var tsize := Vector2(tex.get_size())
	var scale: float = maxf(home.size.x / tsize.x, home.size.y / tsize.y)
	var top_y: float = (home.size.y - tsize.y * scale) / 2.0 + float(band[0]) * tsize.y * scale
	var bottom_y: float = (home.size.y - tsize.y * scale) / 2.0 + float(band[1]) * tsize.y * scale
	var painted: bool = not _compact() and top_y >= 0.0 and bottom_y <= home.size.y
	if _title_label.visible == painted:
		_title_label.visible = not painted
	if cfg.get("art_only_title", false):      # the art IS the title: never a text title, never a drawn logo
		_title_label.visible = false
	if _logo and _logo.visible == painted:  # a drawn logo would sit on top of the painted title
		_logo.visible = not painted
	var h := 0.0
	if painted and _home_margin != null:
		# Content coordinates (scroll at the top), where the art is drawn.
		var gap_top: float = _art_title_gap.global_position.y - _home_margin.global_position.y
		var sep: float = _art_title_gap.get_parent().get_theme_constant("separation")
		h = maxf(0.0, bottom_y + 6.0 - sep - gap_top)
	if absf(_art_title_gap.custom_minimum_size.y - h) > 0.5:
		_art_title_gap.custom_minimum_size.y = h

## Compact: the art untouched on the right, a veil only behind the button column on the left.
func _add_side_art(parent: Control, tex: Texture2D) -> void:
	var art := TextureRect.new()
	art.texture = tex
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var grad := Gradient.new()
	grad.set_color(0, Color(BG, 0.82))
	grad.set_color(1, Color(BG, 0.0))
	grad.add_point(0.3, Color(BG, 0.55))
	var fill := GradientTexture2D.new()
	fill.gradient = grad
	fill.fill_from = Vector2(0, 0)
	fill.fill_to = Vector2(1, 0)
	fill.width = 256
	fill.height = 4
	var veil := TextureRect.new()
	veil.texture = fill
	veil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	veil.stretch_mode = TextureRect.STRETCH_SCALE
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

## Compact column width (sideways phones): wide enough for "▶ Resume · Normal · 12:40".
const COMPACT_WIDTH := 380.0

func _fit_home_layout() -> void:
	var view := get_viewport_rect().size
	var wide: bool = view.x > view.y
	if _logo:
		var h: float = cfg.get("logo_height", 190)
		_logo.custom_minimum_size.y = minf(h, 110.0) if wide else h
	if _more:
		_more.columns = 3 if wide else 2
	if _home_margin:
		_home_margin.add_theme_constant_override("margin_top", 10 if wide else 24)
		_home_margin.add_theme_constant_override("margin_bottom", 20 if wide else 40)
		if _compact():
			# The column on the left; the rest of the screen is the art.
			var right := maxf(40.0, view.x - 40.0 - COMPACT_WIDTH) if wide else 40.0
			_home_margin.add_theme_constant_override("margin_right", int(right))
	if _more and _compact():
		_more.columns = 1

func _dragged() -> bool:
	return _drag != null and _drag.moved

func _on_more(action: Callable) -> void:
	if not _dragged():
		action.call()

func _on_hub_pressed() -> void:
	if _dragged():
		return
	if solo() != null:
		solo().open_hub_page()
	else:
		go_hub()

## The biggest title size (up to 60) whose longest word fits the screen, so a
## long name ("Rompeladrillos") shrinks instead of breaking mid-word.
func _title_size(text: String) -> int:
	var avail: float = get_viewport_rect().size.x - 100.0
	var font := ThemeDB.fallback_font
	var longest := ""
	for w in text.split(" "):
		if w.length() > longest.length():
			longest = w
	var fs := 60
	while fs > 30 and font.get_string_size(longest, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > avail:
		fs -= 2
	return fs

func _mode_text(m: Dictionary) -> String:
	var text: String = tr(str(m.get("text", "")))
	if m.has("sub") and str(m.sub) != "":
		text += "\n" + tr(str(m.sub))
	return text

func _mode_button(m: Dictionary, _default_color: Color) -> Button:
	var small: bool = m.has("row")
	var b := neon_button(_mode_text(m), BUTTON, 24 if small else 30, 100 if m.has("sub") else 84)
	b.pressed.connect(_on_mode.bind(m))
	return b

func _on_play_item(p: Dictionary) -> void:
	if _dragged():
		return
	var action: Callable = p.get("action", Callable())
	if bool(p.get("card", false)):
		if action.is_valid():
			action.call()
		return
	play_now(action)

func _on_mode(m: Dictionary) -> void:
	if _dragged():
		return
	start_mode(m)

func _on_resume() -> void:
	if _dragged():
		return
	hide_home()
	if cfg.has("resume"):
		cfg.resume.call()
	_refit()

func _on_quick() -> void:
	if _dragged():
		return
	var last := _last_mode()
	if not last.is_empty():
		start_mode(last)

func _on_group(multi: bool) -> void:
	if not _dragged():
		_open_setup(multi)

func _mode_key(m: Dictionary) -> String:
	return str(m.get("key", m.get("text", "")))

## The mode Quick Play would start, or {} if none (or it no longer exists).
func _last_mode() -> Dictionary:
	var key := str(_prefs.get("last", ""))
	if key == "":
		return {}
	for m in _solo + _multi:
		if _mode_key(m) == key:
			return m
	return {}

## The app sizes each screen to fit when it opens -- while the Landing was
## showing. A game screen that only appears now is measured again, so
## nothing wider than the phone is cut off.
func _refit() -> void:
	var s = get_node_or_null("/root/Settings")
	if s and s.has_method("_fit_scene"):
		s.call_deferred("_fit_scene")

func _draw_logo() -> void:
	var f: Callable = cfg.get("logo", Callable())
	if f.is_valid():
		f.call(_logo)

func _check_rejoin() -> void:
	var online: Node = cfg.get("online")
	if online and "lobby" in online and online.lobby:
		# The lobby can also open by itself later: a friend's invite or the
		# hub's Multiplayer screen opens the game straight into online play.
		if not online.lobby.visibility_changed.is_connected(_on_lobby_shown):
			online.lobby.visibility_changed.connect(_on_lobby_shown)
		if online.lobby.visible:
			hide_home()

func _on_lobby_shown() -> void:
	var online: Node = cfg.get("online")
	if online and online.lobby.visible and home.visible:
		hide_home()

## "📨 Invite a friend" for online games, when the app has friends (v0.25+)
## and the player is signed in: hosts a room and lists friends to invite.
func _invite_mode() -> Dictionary:
	var online: Node = cfg.get("online")
	var social := get_node_or_null("/root/Social")
	if online == null or not ("lobby" in online) or online.lobby == null or not online.lobby.has_method("auto_start"):
		return {}
	if social == null or not bool(social.get("available")):
		return {}
	return {"text": "📨 Invite a friend", "sub": "Host a game and invite a friend", "multi": true,
		"color": BUTTON, "action": _invite_friend}

func _invite_friend() -> void:
	var online: Node = cfg.get("online")
	online.lobby.auto_start({"mode": "invite"})

# ---------- setup screens (STANDARDS §4 / §5) ----------

## Single player or Multiplayer setup: the game's own pickers, then its ways
## to play. The last one played starts out picked; tapping the picked one
## again (or ▶ Start) starts it. Built fresh each time, so pickers show the
## current choice.
func _open_setup(multi: bool) -> void:
	var modes: Array = _multi if multi else _solo
	var color: Color = BUTTON
	var heading := str(cfg.get("multi_heading" if multi else "solo_heading", ""))
	var title_text: String = tr(heading) if heading != "" else (tr("👥 Multiplayer") if multi else tr("🎮 Single player"))
	var parts := _overlay(title_text, color, true)
	var body: VBoxContainer = parts[1]
	var col: VBoxContainer = parts[2]
	if cfg.has("extra"):
		cfg.extra.call(body)
	body.add_child(_section(tr("Choose how to play")))
	var last := _last_mode()
	var chosen := {"m": last if modes.has(last) else modes[0]}
	var group := ButtonGroup.new()
	var row: HBoxContainer = null
	var row_id = null
	for m in modes:
		var b := neon_button(_mode_text(m), BUTTON, 24 if m.has("row") else 28, 96 if m.has("sub") else 80)
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = m == chosen.m
		# _style_toggle(b, BUTTON)  # was: a box per way to play (2026-12-23: Yacht's setup had 4 boxes, §19f)
		bare_button(b, BUTTON)  # §19f: bare text, the picked one coloured and underlined; Start is the one box
		b.pressed.connect(_on_setup_pick.bind(m, chosen))
		if m.has("row"):
			if row == null or m.row != row_id:
				row = HBoxContainer.new()
				row.add_theme_constant_override("separation", 14)
				body.add_child(row)
				row_id = m.row
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(b)
		else:
			row = null
			row_id = null
			body.add_child(b)
	var start := neon_button("▶  " + tr("Start"), GO, 32, 90)
	start.pressed.connect(_on_setup_start.bind(chosen))
	col.add_child(start)
	dress_play(start)
	_show_overlay(parts[0])

func _on_setup_pick(m: Dictionary, chosen: Dictionary) -> void:
	if chosen.m == m:
		start_mode(m)
	else:
		chosen.m = m

func _on_setup_start(chosen: Dictionary) -> void:
	start_mode(chosen.m)

# ---------- How to Play ----------

func _build_info_overlay() -> void:
	var parts := _overlay(tr("❓ How to Play"), BUTTON)
	info_overlay = parts[0]
	var body: VBoxContainer = parts[1]
	# cfg "howto_steps": func(body) -- illustrated steps first, the full rules under them
	if cfg.has("howto_steps"):
		cfg.howto_steps.call(body)
		# the full rules fold behind one button (skill §2: no wall of text)
		var more := neon_button(tr("All the rules"), BUTTON, 26, 80)
		role(more, "nav")
		bare_button(more, BUTTON)  # §19f
		body.add_child(more)
		var rules := VBoxContainer.new()
		rules.add_theme_constant_override("separation", 12)
		rules.visible = false
		body.add_child(rules)
		more.pressed.connect(func(): rules.visible = not rules.visible)
		body = rules
	if consts.has("GOAL"):
		_info_section(body, tr("🎯 Goal"), [consts.GOAL], GO)
	if consts.has("HOW"):
		_info_section(body, tr("📋 How to Play"), consts.HOW, BUTTON)
	if consts.has("TIPS"):
		_info_section(body, tr("💡 Tips"), consts.TIPS, BUTTON)
	if not cfg.get("helps", []).is_empty():
		var lines: Array = []
		for h in cfg.helps:
			lines.append(tr(str(h.get("text", ""))) + ": " + tr(str(h.get("how", ""))))
		if daily_helps:
			lines.append("You get one help in this game. It comes back 12 hours after you use it. Subscribers get 5 a day.")
		else:
			lines.append("You hold up to 3 helps in this game (⏸ pause menu). One comes back 24 hours after the last one you used, then one more every 24 hours.")
		_info_section(body, tr("🛟 Helps"), lines, BUTTON)

func _info_section(body: VBoxContainer, heading: String, lines: Array, color: Color) -> void:
	body.add_child(label(heading, 30, color))
	for line in lines:
		body.add_child(label(("•  " if lines.size() > 1 else "") + tr(line), 25, WHITE, true, false))
	body.add_child(gap(8))

# ---------- Statistics ----------

func _build_stats_overlay() -> void:
	var parts := _overlay(tr("🏆 Records") if _records_on() else tr("📊 Statistics"), BUTTON)
	stats_overlay = parts[0]
	stats_box = parts[1]

func _show_stats() -> void:
	_clear(stats_box)
	var stats: Dictionary = info.stats if info and "stats" in info else {}
	var hero_key: String = str(cfg.get("records_hero", _board_key()))  # cfg "records_hero": the stat shown huge
	var bv = stats.get(hero_key) if hero_key != "none" else null
	_records_head(stats_box, 2, str(int(bv)) if bv != null else "", _stat_label(hero_key) if bv != null else "")
	var keys: Array = []
	for k in consts.get("STATS", []):
		keys.append(k)
	for k in stats:
		if not str(k).begins_with("_") and not keys.has(k):
			keys.append(k)
	var rows := 0
	var target: Control = stats_box
	if _records_on():
		# Records: the next three numbers as big tiles, every other stat folded behind one button
		var tiles := HBoxContainer.new()
		tiles.add_theme_constant_override("separation", 12)
		stats_box.add_child(tiles)
		var rest := VBoxContainer.new()
		rest.add_theme_constant_override("separation", 12)
		rest.visible = false
		var shown := 0
		for k in keys:
			if not stats.has(k) or k == str(cfg.get("records_hero", _board_key())):
				continue
			if shown < 3:
				var tile := VBoxContainer.new()
				tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				var v := label(_stat_value(k, stats[k]), 64, WHITE, false, true)
				v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				tile.add_child(v)
				var c := label(_stat_label(k).to_upper(), 20, DIM, true, true)
				c.resized.connect(_fit_words.bind(c, 20))  # wraps at spaces only, never mid-word
				c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				tile.add_child(c)
				tiles.add_child(tile)
				shown += 1
				rows += 1
		var more := neon_button(tr("All stats"), BUTTON, 26, 80)
		role(more, "nav")
		bare_button(more, BUTTON)  # §19f
		more.pressed.connect(func(): rest.visible = not rest.visible)
		stats_box.add_child(more)
		stats_box.add_child(rest)
		# a game's own deeper stats screens (cfg "records_more": [[English text, colour, callable], ...]), under All stats
		for it in cfg.get("records_more", []):
			var gb := neon_button(tr(str(it[0])), BUTTON, 26, 80)
			role(gb, "nav")
			bare_button(gb, BUTTON)  # §19f
			gb.pressed.connect(_on_more.bind(it[2]))
			rest.add_child(gb)
		target = rest
	for k in keys:
		if not stats.has(k):
			continue
		target.add_child(_row(_stat_label(k), _stat_value(k, stats[k]), WHITE, BUTTON))
		rows += 1
	var w := int(stats.get("Wins", 0))
	var played := w + int(stats.get("Losses", 0)) + int(stats.get("Draws", 0))
	if played > 0:
		target.add_child(_row(tr("Win rate"), "%d%%" % roundi(100.0 * w / played), WHITE, BUTTON))
		rows += 1
	if rows == 0:
		stats_box.add_child(label(tr("Play a game and your records will show up here.") if info
			else tr("Update the app to keep statistics."), 24, DIM, true))
	_show_overlay(stats_overlay)

func _stat_label(key: String) -> String:
	return info._label(key) if info and info.has_method("_label") else tr(key)

func _stat_value(key: String, v: Variant) -> String:
	if "time" in key.to_lower():
		var t := int(round(float(v)))
		return "%d:%02d" % [int(t / 60), t % 60]
	return str(int(round(float(v))))

# ---------- Achievements (GameInfo, app v0.25+) ----------

func _build_achievements_overlay() -> void:
	var parts := _overlay(tr("🏆 Records") if _records_on() else tr("🏅 Achievements"), BUTTON)
	ach_overlay = parts[0]
	ach_box = parts[1]

## All / Earned / Locked (STANDARDS §3b), progress bars on locked counters.
func _show_achievements() -> void:
	_clear(ach_box)
	var rows: Array = info.achievement_rows()
	var have := rows.filter(func(r): return r.unlocked).size()
	if _records_on():
		_records_head(ach_box, 1, "%d/%d" % [have, rows.size()], tr("Unlocked"))
	else:
		ach_box.add_child(label(tr("%d of %d unlocked") % [have, rows.size()], 30, BUTTON, true, true))
	ach_box.add_child(choice_row(["All", "Earned", "Locked"], ach_filter, _on_ach_filter, BUTTON))
	ach_box.add_child(gap(4))
	var shown := 0
	for r in rows:
		if (ach_filter == 1 and not r.unlocked) or (ach_filter == 2 and r.unlocked):
			continue
		ach_box.add_child(_badge(r))
		shown += 1
	if shown == 0:
		ach_box.add_child(label(tr("None yet — keep playing!") if ach_filter == 1 else tr("All unlocked!"), 24, DIM, true, true))
	_show_overlay(ach_overlay)

func _on_ach_filter(i: int) -> void:
	ach_filter = i
	_show_achievements()

func _badge(r: Dictionary) -> Control:
	var secret: bool = bool(r.get("hidden", false)) and not r.unlocked
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	# 2026-12-25 §19f: a plain row with a hairline under it (was a frame per badge: 4 boxes on a phone);
	# an earned one is told by its colour, its own picture and the tick.
	sb.draw_center = false
	sb.border_color = Color(BUTTON, 0.8) if r.unlocked else Color(1, 1, 1, 0.12)
	sb.border_width_bottom = 2 if r.unlocked else 1
	for side in ["left", "right", "top", "bottom"]:
		sb.set("content_margin_" + side, 12)
	panel.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)
	var icon := label(str(r.icon) if r.unlocked else "🔒", 40, WHITE)
	icon.custom_minimum_size = Vector2(58, 0)
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon.modulate.a = 1.0 if r.unlocked else 0.55
	row.add_child(icon)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	row.add_child(col)
	col.add_child(label("???" if secret else str(r.title), 27, BUTTON if r.unlocked else WHITE, true))
	col.add_child(label(tr("Keep playing to find out.") if secret else str(r.desc), 22, DIM, true))
	if not r.unlocked and not secret and float(r.progress) > 0.0:
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 10)
		bar.value = 100.0 * float(r.progress)
		var fill := StyleBoxFlat.new()
		fill.bg_color = BUTTON
		fill.set_corner_radius_all(5)
		var back := StyleBoxFlat.new()
		back.bg_color = Color(1, 1, 1, 0.08)
		back.set_corner_radius_all(5)
		bar.add_theme_stylebox_override("fill", fill)
		bar.add_theme_stylebox_override("background", back)
		col.add_child(bar)
	if r.unlocked:
		row.add_child(label("✓", 32, GO))
	return panel

# ---------- Leaderboard ----------

func _build_leaderboard_overlay() -> void:
	var parts := _overlay(tr("🏆 Records") if _records_on() else tr("🏆 Leaderboard"), BUTTON)
	lb_overlay = parts[0]
	lb_box = parts[1]

func _auth() -> Node:
	var a := get_node_or_null("/root/Auth")
	return a if a and a.has_method("fetch_leaderboard") else null

## The stat the board ranks: cfg "board", else "Best score" when the game
## keeps one, else wins.
func _board_key() -> String:
	if cfg.has("board"):
		return str(cfg.board)
	return "Best score" if consts.get("STATS", []).has("Best score") else "Wins"

func _my_board_value() -> Variant:
	if info == null or not ("stats" in info):
		return null
	var v = info.stats.get(_board_key())
	return null if v == null else int(v)

## Posts our number (the server keeps the higher one), so a best set while
## signed out still reaches the board.
func _submit_board() -> void:
	if _board_key() == "none":
		return
	var a := _auth()
	var mine = _my_board_value()
	if a and mine != null and int(mine) > 0 and a.is_logged_in() and a.has_method("submit_score"):
		a.submit_score(str(consts.get("ID", "")), int(mine))

func _show_leaderboard() -> void:
	_show_overlay(lb_overlay)
	_clear(lb_box)
	_records_head(lb_box, 0, "", "")
	var a := _auth()
	if a == null:
		lb_box.add_child(label(tr("Update the app to see the leaderboards."), 24, DIM, true))
		return
	_submit_board()
	lb_box.add_child(label(tr("Loading..."), 24, DIM))
	var social := get_node_or_null("/root/Social")
	if lb_friends and social and a.has_method("fetch_leaderboard_for"):
		a.fetch_leaderboard_for(str(consts.get("ID", "")), social.friend_ids(), _on_leaderboard)
	else:
		a.fetch_leaderboard(str(consts.get("ID", "")), LEADERBOARD_SIZE, _on_leaderboard)

## Everyone / Friends, when the app has friends (v0.25+).
func _board_tabs() -> Control:
	var social := get_node_or_null("/root/Social")
	if social == null or not bool(social.get("available")):
		return null
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	for i in 2:
		var b := neon_button(tr(["🌍 Everyone", "👥 Friends"][i]), BUTTON, 24, 60)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bare_button(b, BUTTON, (i == 1) == lb_friends)  # §19f
		# Was (two more boxes on Records):
		# if (i == 1) == lb_friends:
		# 	var on := neon_box(BUTTON, "pressed")
		# 	on.bg_color = Color(BUTTON, 0.4)
		# 	on.set_border_width_all(3)
		# 	for st in ["normal", "hover", "focus"]:
		# 		b.add_theme_stylebox_override(st, on)
		b.pressed.connect(_set_board_scope.bind(i == 1))
		row.add_child(b)
	return row

func _set_board_scope(friends: bool) -> void:
	lb_friends = friends
	_show_leaderboard()

func _on_leaderboard(rows: Variant) -> void:
	# The reply can land after the game was closed (removed, not yet freed).
	if not is_instance_valid(lb_box) or not is_inside_tree() or _auth() == null:
		return
	_clear(lb_box)
	var a := _auth()
	var mine0 = _my_board_value()
	_records_head(lb_box, 0, str(mine0) if mine0 != null else "", _stat_label(_board_key()) if mine0 != null else "")
	var tabs := _board_tabs()
	if tabs:
		lb_box.add_child(tabs)
	lb_box.add_child(label(_stat_label(_board_key()), 30, BUTTON))
	var mine = _my_board_value()
	if mine != null:
		lb_box.add_child(label(tr("You: %s") % _stat_value(_board_key(), mine), 27, GO))
	lb_box.add_child(gap(6))
	if rows == null:
		lb_box.add_child(label(tr("Couldn't load the leaderboard. Check your connection and try again."), 24, DIM, true))
		return
	if rows.is_empty():
		lb_box.add_child(label(tr("No friends on this board yet.") if lb_friends else tr("No scores yet — be the first!"), 24, DIM, true))
	var me: String = str(a.user_id) if a and a.is_logged_in() else ""
	for i in rows.size():
		var r: Dictionary = rows[i]
		var medal: String = ["🥇", "🥈", "🥉"][i] if i < 3 else "%d." % (i + 1)
		var is_me: bool = me != "" and str(r.get("user_id", "")) == me
		lb_box.add_child(_row("%s  %s" % [medal, str(r.get("display_name", "Player"))],
			_stat_value(_board_key(), r.get("score", 0)), GO if is_me else WHITE, BUTTON, is_me))
	lb_box.add_child(gap(10))
	if a and not a.is_logged_in():
		lb_box.add_child(label(tr("Sign in (hub ⚙ Options) to put your best score on the board.") if solo() == null else tr("Sign in (⚙ Options) to put your best score on the board."), 23, DIM, true))
	if cfg.has("board_note"):
		lb_box.add_child(label(tr(str(cfg.board_note)), 23, DIM, true))

# ---------- Options (STANDARDS §7) ----------

## This game's choices first, then the app-wide settings (the same values as
## the hub's Options: changing one here changes it everywhere).
## A helper line in Options; carousel-standard games (cfg "records") show none (skill §2: no helper text).
func _opt_note(body: Control, text: String) -> void:
	if not _records_on():
		body.add_child(label(text, 22, DIM, true))

## One menu for every game (STANDARDS §7, 2026-12-31): folding sections, all closed when it opens, one open
## at a time, same order everywhere: Display, Text & buttons, Audio, Controls, Profile & social, General, then the
## game's own (cfg "options": func(body); its own touch controls go in Controls, cfg "options_controls": func(body)). A section with nothing in it is not shown. The values are the
## app-wide ones (the hub's Options shows the same); only Look and the last section belong to this game.
var _opt_secs: Array = []          # [{key, head, box, build}]
var _opt_open := ""
var _opt_building := false
var _opt_overlay: Control = null
var _opt_pad: Dictionary = {}      # the controller prefs while the menu is up
var _opt_preview: Control = null

func _show_options(open_at: String = "") -> void:
	if is_instance_valid(_opt_overlay) and not _opt_overlay.is_queued_for_deletion() and _opt_overlay.visible:
		if open_at == "":
			open_at = _opt_open   # a game rebuilding the menu after a pick: same section again
		_opt_overlay.queue_free()
	var parts := _overlay(tr("⚙ Options"), BUTTON, true)
	var body: VBoxContainer = parts[1]
	body.add_theme_constant_override("separation", 0)
	_opt_overlay = parts[0]
	_opt_secs.clear()
	_opt_open = ""
	var st := get_node_or_null("/root/Settings")
	_opt_section(body, "display", tr("Display"), _opt_display)
	if st != null and st.has_method("set_text_size") and "TEXT_SIZE_NAMES" in st:
		_opt_section(body, "text", tr("Text & buttons"), _opt_text)
	if st != null and st.has_method("set_sound"):
		_opt_section(body, "audio", tr("Audio"), _opt_audio)
	if (_game_pad() != null and "prefs" in _game_pad()) or cfg.has("options_controls"):
		_opt_section(body, "controls", tr("Controls"), _opt_controls)
	if st != null and st.has_method("set_invites") and "INVITE_MODES" in st:
		_opt_section(body, "social", tr("Profile & social"), _opt_social)
	if _opt_general_has():
		_opt_section(body, "general", tr("General"), _opt_general)
	if cfg.has("options"):
		var called := str(cfg.get("options_title", cfg.get("title", consts.get("TITLE", "")))).strip_edges()
		if called == "":   # the name is painted in the Landing's picture (cfg "title": " ")
			called = _game_id().capitalize()
		var own := _opt_section(body, "game", tr(called), Callable())
		_opt_building = true
		cfg.options.call(own.box)
		_opt_building = false
		if own.box.get_child_count() == 0:
			own.head.queue_free()
			own.box.queue_free()
			_opt_secs.erase(own)
	_show_overlay(parts[0])
	if open_at != "":
		_opt_toggle(open_at, false)

func _opt_section(body: Control, key: String, title: String, build: Callable) -> Dictionary:
	var head := Button.new()
	head.name = "Opt_" + key
	head.text = title
	head.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	head.alignment = HORIZONTAL_ALIGNMENT_LEFT
	head.focus_mode = Control.FOCUS_NONE
	head.clip_text = true
	head.mouse_filter = Control.MOUSE_FILTER_PASS   # a finger that starts on a header still scrolls the list
	head.custom_minimum_size = Vector2(0, MIN_TAP)
	head.add_theme_font_size_override("font_size", 32)
	_opt_empty(head, 78, 60)
	var art := _OptHead.new()
	art.kind = key
	art.color = _ink_colour()
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.add_child(head)
	var box := VBoxContainer.new()
	box.name = "OptBox_" + key
	box.add_theme_constant_override("separation", 10)
	box.visible = false
	body.add_child(box)
	var sec := {"key": key, "head": head, "box": box, "art": art, "build": build}
	_opt_secs.append(sec)
	head.pressed.connect(_opt_toggle.bind(key))
	return sec

## Opens a section and closes the others; the open one again = closed.
func _opt_toggle(key: String, scroll_to: bool = true) -> void:
	_opt_open = "" if _opt_open == key else key
	for s in _opt_secs:
		var on: bool = s.key == _opt_open
		if on and s.build.is_valid():
			_opt_rebuild(s)
		s.box.visible = on
		s.art.open = on
		s.art.queue_redraw()
		if on:
			_opt_pass(s.box)
			if scroll_to:
				get_tree().process_frame.connect(_opt_scroll_to.bind(s.head), CONNECT_ONE_SHOT)

func _opt_rebuild(s: Dictionary) -> void:
	for c in s.box.get_children():
		s.box.remove_child(c)
		c.queue_free()
	_opt_building = true
	s.build.call(s.box)
	_opt_building = false
	s.box.add_child(gap(18))
	_opt_pass(s.box)

func _opt_refresh(key: String) -> void:
	for s in _opt_secs:
		if s.key == key and s.box.visible and s.build.is_valid():
			_opt_rebuild(s)

func _opt_scroll_to(head: Control) -> void:
	if not is_instance_valid(head):
		return
	var p := head.get_parent()
	while p != null and not (p is ScrollContainer):
		p = p.get_parent()
	if p != null:
		p.scroll_vertical = int(head.position.y)

## Buttons let a drag through to the list (Godot then drops the press by itself).
func _opt_pass(n: Node) -> void:
	for c in n.get_children():
		if c is BaseButton and c.mouse_filter == Control.MOUSE_FILTER_STOP:
			c.mouse_filter = Control.MOUSE_FILTER_PASS
		_opt_pass(c)

static func _opt_empty(b: Button, left: float, right: float) -> void:
	var none := StyleBoxEmpty.new()
	none.content_margin_left = left
	none.content_margin_right = right
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, none)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, WHITE)

# ---- the rows

## "Name ........ (o  )": the whole line is the button. on_change(bool).
func opt_switch(text: String, on: bool, on_change: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.toggle_mode = true
	b.button_pressed = on
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(0, 88)
	b.add_theme_font_size_override("font_size", 26)
	_opt_empty(b, 14, 118)
	var art := _OptSwitch.new()
	art.color = _ink_colour()
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.toggled.connect(on_change)
	b.toggled.connect(art.queue_redraw.unbind(1))
	return b

## A name and its value over a slider. on_change(value, save): save is true once, on release.
func opt_slider(text: String, value: float, lo: float, hi: float, step: float, on_change: Callable) -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	var top := MarginContainer.new()
	for side in ["left", "right"]:
		top.add_theme_constant_override("margin_" + side, 14)
	col.add_child(top)
	var row := HBoxContainer.new()
	top.add_child(row)
	var l := label(text, 26, WHITE, true)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var pct := label("", 24, DIM)
	row.add_child(pct)
	var pad_x := MarginContainer.new()
	for side in ["left", "right"]:
		pad_x.add_theme_constant_override("margin_" + side, 14)
	col.add_child(pad_x)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(0, 64)
	s.focus_mode = Control.FOCUS_NONE
	s.scrollable = false
	var c := _ink_colour()
	for part in [["slider", Color(1, 1, 1, 0.16)], ["grabber_area", c], ["grabber_area_highlight", c]]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = part[1]
		sb.set_corner_radius_all(6)
		sb.content_margin_top = 5
		sb.content_margin_bottom = 5
		s.add_theme_stylebox_override(part[0], sb)
	var knob := _opt_knob()
	for k in ["grabber", "grabber_highlight", "grabber_disabled"]:
		s.add_theme_icon_override(k, knob)
	pad_x.add_child(s)
	var scale_by := 100.0 / hi if hi > 1.5 else 100.0
	var show_it := func(v: float) -> void: pct.text = "%d%%" % int(round(v * scale_by))
	show_it.call(value)
	s.value_changed.connect(show_it)
	s.value_changed.connect(func(v: float) -> void: on_change.call(v, false))
	s.drag_ended.connect(func(_c: bool) -> void: on_change.call(s.value, true))
	return col

static var _knob_tex: ImageTexture = null

static func _opt_knob() -> ImageTexture:
	if _knob_tex == null:
		var img := Image.create(36, 36, false, Image.FORMAT_RGBA8)
		for y in 36:
			for x in 36:
				img.set_pixel(x, y, Color(1, 1, 1, clampf(17.0 - Vector2(x - 17.5, y - 17.5).length(), 0.0, 1.0)))
		_knob_tex = ImageTexture.create_from_image(img)
	return _knob_tex

## "‹  Name  ›": one of many, a step at a time. on_pick(index).
func opt_cycle(names: Array, current: int, on_pick: Callable) -> Control:
	var row := HBoxContainer.new()
	var name_label := label(tr(str(names[current])), 26, WHITE, true, true)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for d in [-1, 1]:
		var b := opt_button("‹" if d < 0 else "›", on_pick.bind(posmod(current + d, names.size())))
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(96, 88)
		b.add_theme_font_size_override("font_size", 44)
		row.add_child(b)
		if d < 0:
			row.add_child(name_label)
	return row

## A bare line of text to tap.
func opt_button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 88)
	b.add_theme_font_size_override("font_size", 26)
	_opt_empty(b, 14, 14)
	b.add_theme_color_override("font_color", _ink_colour().lerp(Color.WHITE, 0.4))
	b.pressed.connect(action)
	return b

func _opt_caption(text: String) -> Control:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 14)
	m.add_theme_constant_override("margin_top", 8)
	m.add_child(_section(text))
	return m

# ---- the sections

func _opt_display(box: Control) -> void:
	var st := get_node_or_null("/root/Settings")
	if _has_skins() and not _occult_blocked():
		box.add_child(_opt_caption(tr("Look")))
		box.add_child(choice_row(["Classic", "💀 Voodoo"], 1 if skin_name() == "voodoo" else 0, _on_skin_pick, BUTTON))
	if _style != null:
		cfg.landing_style.options(self, box)   # ✨ Effects: Full / Reduced
	if st != null and st.has_method("set_reduce_motion"):
		box.add_child(opt_switch(tr("Reduce motion"), bool(st.reduce_motion), _on_reduce_motion))
	if st != null and st.has_method("set_keep_awake"):
		box.add_child(opt_switch(tr("Keep screen on"), bool(st.keep_awake), _on_keep_awake_on))
	if OS.has_feature("pc") and not OS.has_feature("web"):
		var mode := DisplayServer.window_get_mode()
		box.add_child(opt_switch(tr("Fullscreen"), mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN, _on_fullscreen))
	if ResourceLoader.exists(ORIENTATION_PATH) and not bool(cfg.get("no_rotate", false)):  # cfg "no_rotate": portrait-locked games
		box.add_child(opt_button(tr("🔄 Rotate Screen"), _rotate))

func _opt_text(box: Control) -> void:
	var st := get_node("/root/Settings")
	box.add_child(_opt_caption(tr("Text & button size")))
	box.add_child(choice_row(st.TEXT_SIZE_NAMES, int(st.text_size), _on_text_size, BUTTON))

func _opt_audio(box: Control) -> void:
	var st := get_node("/root/Settings")
	box.add_child(opt_switch(tr("Sound"), bool(st.sound), _on_sound_on))
	if st.sound:
		box.add_child(opt_slider(tr("Volume"), float(st.volume), 0, 100, 5, _on_volume))
		# music first, then the kinds of sound
		var groups: Array = st.SOUND_GROUPS.duplicate()
		groups.sort_custom(func(a, _b): return a[0] == "music")
		for g in groups:
			var v: float = float(st.group_volume(g[0])) if st.group_on(g[0]) else 0.0   # off = 0 on its slider
			box.add_child(opt_slider(tr(g[1]), v, 0, 100, 5, _on_group_volume.bind(str(g[0]))))
	if st.has_method("set_vibrate"):
		box.add_child(opt_switch(tr("Vibration"), bool(st.vibrate), _on_vibrate_on))
	if st.sound and _music() != null:
		_opt_song(box)

func _opt_song(box: Control) -> void:
	var title := song_title()
	box.add_child(_opt_caption(tr("Song")))
	if title == "":
		var none := MarginContainer.new()
		none.add_theme_constant_override("margin_left", 14)
		none.add_child(label(tr("No song is playing."), 24, DIM, true))
		box.add_child(none)
	else:
		box.add_child(opt_button("♪  " + title + "   ⏭", _on_next_song))
		box.add_child(choice_row(["More", "Normal", "Less", "Never"], [1, 0, -1, -2].find(song_level(title)), _on_rate_song.bind(title), BUTTON))
	box.add_child(_opt_caption(tr("Song title pop-up")))
	box.add_child(choice_row(["Off", "At the top", "At the bottom"], ["", "top", "bottom"].find(_song_names()), _on_song_names, BUTTON))

func _opt_controls(box: Control) -> void:
	if cfg.has("options_controls"):   # func(body): a game's own touch controls (opacity of its buttons...)
		cfg.options_controls.call(box)
	var pad := _game_pad()
	if pad == null:
		return
	_opt_pad = pad.prefs.duplicate()
	if _opt_pad.is_empty() and ResourceLoader.exists(PAD_PREFS_PATH):
		_opt_pad = load(PAD_PREFS_PATH).load_prefs()
	var fixed: Dictionary = pad.prefs_override if "prefs_override" in pad else {}
	var has := func(key: String) -> bool: return _opt_pad.has(key) and not fixed.has(key)
	if has.call("show_stick"):
		box.add_child(opt_switch(tr("Show joystick"), bool(_opt_pad.show_stick), _on_pad_pref.bind("show_stick")))
	if has.call("show_buttons"):
		box.add_child(opt_switch(tr("Show buttons"), bool(_opt_pad.show_buttons), _on_pad_pref.bind("show_buttons")))
	if has.call("opacity"):
		box.add_child(opt_slider(tr("Opacity (0 = invisible, still works)"), float(_opt_pad.opacity), 0.0, 1.0, 0.05, _on_pad_slider.bind("opacity")))
	if has.call("size"):
		box.add_child(opt_slider(tr("Size"), float(_opt_pad.size), 0.6, 1.4, 0.05, _on_pad_slider.bind("size")))
	_opt_preview = null
	var own_layout: bool = ("custom_layout" in pad and not (pad.custom_layout as Dictionary).is_empty()) or ("layout_override" in pad and str(pad.layout_override) != "")
	if not own_layout and has.call("layout") and ResourceLoader.exists(PAD_LAYOUTS_PATH):
		var ids: Array = []
		var names: Array = []
		var allowed: Array = pad.allowed_layouts if "allowed_layouts" in pad else []
		for l in load(PAD_LAYOUTS_PATH).LAYOUTS:
			if allowed.is_empty() or allowed.has(l["id"]):
				ids.append(str(l["id"]))
				names.append(str(l["name"]))
		if ids.size() > 1:
			var at := maxi(0, ids.find(str(_opt_pad.layout)))
			box.add_child(_opt_caption(tr("Layout")))
			box.add_child(opt_cycle(names, at, _on_pad_layout.bind(ids)))
			box.add_child(_opt_pad_picture(ids[at]))
	if has.call("skin") and ResourceLoader.exists(PAD_DRAW_PATH):
		var draw_lib = load(PAD_DRAW_PATH)
		var skins: Array = draw_lib.skin_ids()
		var skin_names: Array = skins.map(func(s): return draw_lib.skin(s)["name"])
		box.add_child(_opt_caption(tr("Look")))
		box.add_child(choice_row(skin_names, skins.find(str(_opt_pad.skin)), _on_pad_skin.bind(skins), BUTTON))
	for spec in [["right_handed", "Right-handed"], ["floating", "Floating sticks"], ["dpad8", "8-way D-pad"], ["show_map", "Show button map"]]:
		if has.call(spec[0]) and (spec[0] != "dpad8" or _pad_has_dpad(pad)):
			box.add_child(opt_switch(tr(spec[1]), bool(_opt_pad[spec[0]]), _on_pad_pref.bind(spec[0])))
	if has.call("deadzone"):
		box.add_child(opt_slider(tr("Dead zone"), float(_opt_pad.deadzone), 0.05, 0.4, 0.01, _on_pad_slider.bind("deadzone")))
	box.add_child(opt_button(tr("Reset controls"), _on_pad_reset))
	_opt_note(box, tr("These controls are shared: they change every game that uses the shared controller."))

func _pad_has_dpad(pad: Control) -> bool:
	return not pad.has_method("parts") or pad.parts().any(func(el): return str(el.get("kind", "")) == "dpad")

func _opt_pad_picture(id: String) -> Control:
	var frame := Control.new()
	frame.custom_minimum_size = Vector2(0, 200)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.clip_contents = true
	var p: Control = load(PAD_CONTROLLER_PATH).new()
	p.preview = true
	p.layout_override = id
	p.prefs = _opt_pad.duplicate()
	p.prefs["show_map"] = false
	p.prefs["opacity"] = 1.0
	p.prefs["floating"] = false
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.offset_left = -200.0
	p.offset_right = 200.0
	p.offset_top = 4.0
	p.offset_bottom = 194.0
	frame.add_child(p)
	_opt_preview = p
	return frame

func _opt_social(box: Control) -> void:
	var st := get_node("/root/Settings")
	var auth := get_node_or_null("/root/Auth")
	if auth != null and auth.has_method("is_logged_in"):
		var who := MarginContainer.new()
		who.add_theme_constant_override("margin_left", 14)
		who.add_theme_constant_override("margin_top", 8)
		who.add_child(label((tr("Signed in as %s") % str(auth.get("display_name"))) if auth.is_logged_in() else tr("Playing as a guest"), 26, WHITE, true))
		box.add_child(who)
	box.add_child(_opt_caption(tr("Game invites")))
	box.add_child(choice_row(st.INVITE_MODE_NAMES, maxi(0, st.INVITE_MODES.find(st.invites)), _on_invites, BUTTON))

## Language and account leave or rebuild the game, so they are offered from the Landing only: a round is never lost.
const HUB_OPTIONS_SCENE := "res://scenes/hub/options.tscn"
const ACCOUNT_SCENE := "res://scenes/account/account.tscn"
const CONFIG_PATH := "res://scripts/common/config.gd"

func _on_landing() -> bool:
	return is_home_visible() and not (pause_overlay != null and pause_overlay.visible)

func _opt_general_has() -> bool:
	return solo() == null and ResourceLoader.exists(CONFIG_PATH) or _on_landing() and get_node_or_null("/root/Lang") != null

func _opt_general(box: Control) -> void:
	var lang := get_node_or_null("/root/Lang")
	if _on_landing() and lang != null and lang.has_method("set_language") and "SUPPORTED" in lang:
		box.add_child(_opt_caption(tr("Language")))
		box.add_child(choice_row(lang.SUPPORTED.map(func(c): return lang.NAMES.get(c, c)), lang.SUPPORTED.find(lang.current), _on_language, BUTTON))
	if solo() != null:   # a standalone app has its own account and legal rows
		return
	var auth := get_node_or_null("/root/Auth")
	if _on_landing() and auth != null and auth.has_method("is_logged_in"):
		if not auth.is_logged_in() and ResourceLoader.exists(ACCOUNT_SCENE):
			box.add_child(opt_button(tr("Sign In"), _leave_to.bind(ACCOUNT_SCENE)))
		if ResourceLoader.exists(HUB_OPTIONS_SCENE):
			box.add_child(opt_button(tr("Account and credits (hub)"), _leave_to.bind(HUB_OPTIONS_SCENE)))
	if ResourceLoader.exists(CONFIG_PATH):
		var web: Dictionary = load(CONFIG_PATH).get_script_constant_map()
		for d in [["Terms and EULA", "TERMS_URL"], ["Privacy Policy", "PRIVACY_URL"]]:
			if web.has(d[1]):
				box.add_child(opt_button(tr(d[0]) + "  ↗", _open_web.bind(str(web[d[1]]))))

func _on_language(i: int) -> void:
	var lang := get_node("/root/Lang")
	var code: String = lang.SUPPORTED[i]
	if code != lang.current:
		lang.set_language(code)
		get_tree().paused = false   # (the Landing holds the game still)
		get_tree().reload_current_scene.call_deferred()   # every word on the Landing is written again

func _leave_to(scene: String) -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file.call_deferred(scene)

func _open_web(url: String) -> void:
	OS.shell_open(url)

# ---- what the rows do

func _set_app(method: String, args: Array) -> void:
	var st := get_node_or_null("/root/Settings")
	if st != null and st.has_method(method):
		st.callv(method, args)

func _on_reduce_motion(on: bool) -> void:
	_set_app("set_reduce_motion", [on])

func _on_keep_awake_on(on: bool) -> void:
	_set_app("set_keep_awake", [on])

func _on_vibrate_on(on: bool) -> void:
	_set_app("set_vibrate", [on])

func _on_fullscreen(on: bool) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)

func _on_sound_on(on: bool) -> void:
	_set_app("set_sound", [on])
	_opt_refresh.call_deferred("audio")

func _on_volume(v: float, save: bool) -> void:
	_set_app("set_volume", [int(v), save])
	if save:
		_opt_sample("taps")

func _on_group_volume(v: float, save: bool, id: String) -> void:
	var st := get_node_or_null("/root/Settings")
	if st == null:
		return
	if v > 0.0 and not st.group_on(id):
		st.set_group_on(id, true)
	st.set_group_volume(id, int(v), save)
	if save and v > 0.0:
		_opt_sample(id)

## Each kind of sound is heard once at its new level.
func _opt_sample(id: String) -> void:
	var node := _music() if id == "music" else get_node_or_null("/root/Sfx")
	if node == null:
		return
	if id == "music":
		if node.has_method("preview"):
			node.preview()
	elif node.has_method("play"):
		node.play({"taps": "tap", "game": "card_deal", "results": "win", "alerts": "notify"}.get(id, "tap"))

func _on_pad_pref(on: Variant, key: String) -> void:
	_opt_pad[key] = on
	_pad_commit()

func _on_pad_slider(v: float, _save: bool, key: String) -> void:
	_opt_pad[key] = v
	_pad_commit()

func _on_pad_layout(i: int, ids: Array) -> void:
	_opt_pad["layout"] = ids[i]
	_pad_commit()
	_opt_refresh.call_deferred("controls")

func _on_pad_skin(i: int, skins: Array) -> void:
	_opt_pad["skin"] = skins[i]
	_pad_commit()

func _on_pad_reset() -> void:
	if ResourceLoader.exists(PAD_PREFS_PATH):
		_opt_pad = load(PAD_PREFS_PATH).DEFAULTS.duplicate()
		_pad_commit()
		_opt_refresh.call_deferred("controls")

func _pad_commit() -> void:
	var pad := _game_pad()
	if pad != null and pad.has_method("apply_prefs"):
		pad.apply_prefs(_opt_pad.duplicate())
	if is_instance_valid(_opt_preview):
		for k in ["skin", "right_handed", "show_stick", "show_buttons", "size"]:
			if _opt_pad.has(k):
				_opt_preview.prefs[k] = _opt_pad[k]
		_opt_preview.queue_redraw()

# ---- songs (user://music_taste.json, by title: 1 more often, -1 less, -2 never; every game reads the same file)

const SONG_PATH := "user://music_taste.json"
const SONG_NAMES_PATH := "user://song_names.json"
const SONG_ODDS := {-2: 0.0, -1: 0.2, 0: 1.0, 1: 3.0}
var _song_seen := ""
var _song_picked := false
var _song_tag: Label = null

func _music() -> Node:
	var m := get_node_or_null("/root/Music")
	return m if m != null and m.has_method("now_playing") else null

func song_title() -> String:
	var m := _music()
	return str(m.now_playing()) if m != null else ""

func _song_taste() -> Dictionary:
	var text := FileAccess.get_file_as_string(SONG_PATH) if FileAccess.file_exists(SONG_PATH) else ""
	var d = JSON.parse_string(text) if text != "" else null
	return d if d is Dictionary else {}

func song_level(title: String) -> int:
	var v = _song_taste().get(title, 0)
	return clampi(int(v), -2, 1) if v is float or v is int else 0

func _on_rate_song(i: int, title: String) -> void:
	var level: int = [1, 0, -1, -2][i]
	var m := _music()
	if m != null and m.has_method("rate_song"):
		m.rate_song(title, level)
	else:
		var d := _song_taste()
		if level == 0:
			d.erase(title)
		else:
			d[title] = level
		var f := FileAccess.open(SONG_PATH, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(d))
	if level == -2 and song_title() == title:
		_on_next_song()

func _on_next_song() -> void:
	next_song()
	_opt_refresh.call_deferred("audio")

## The next track, chosen by what the player thinks of them. Older apps have no choice of their own
## (Music.rate_song): the kit picks for them, from the tracks that are on the phone.
func next_song() -> void:
	var m := _music()
	if m == null:
		return
	if m.has_method("next_song"):
		m.next_song()
		return
	var lib = m.get("library")
	var style := str(m.get("_style"))
	if lib != null and lib.has_method("ready_tracks") and not style in ["", "hub"] and m.has_method("_play"):
		var who: Node = m._owner_now()
		var genre := str(m.get("_genre"))
		var list: Array = lib.ready_tracks(style, [genre] if genre != "" else lib.setting_for(who if who != null else get_parent()).genres)
		var taste := _song_taste()
		var now := song_title()
		var odds := list.map(func(t): return 0.0 if str(t.get("title", "")) == now else float(SONG_ODDS.get(clampi(int(taste.get(str(t.get("title", "")), 0)), -2, 1), 1.0)))
		var at: float = randf() * float(odds.reduce(func(a, b): return a + b, 0.0))
		for i in list.size():
			at -= odds[i]
			if odds[i] > 0.0 and at <= 0.0:
				_song_picked = true
				m._play(style, who, i, 1.0, genre, bool(m.get("_auto")))
				return
	if m.has_method("_next_track"):
		m._next_track(1.0)

## Where a new song shows its name: "" (off, the default), "top" or "bottom". (An empty file = switched on
## before there was a choice: bottom.)
func _song_names() -> String:
	if not FileAccess.file_exists(SONG_NAMES_PATH):
		return ""
	var d = JSON.parse_string(FileAccess.get_file_as_string(SONG_NAMES_PATH))
	return "top" if d is Dictionary and str(d.get("at", "")) == "top" else "bottom"

func _on_song_names(i: int) -> void:
	if i > 0:
		var f := FileAccess.open(SONG_NAMES_PATH, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify({"at": ["", "top", "bottom"][i]}))
	elif _song_names() != "":
		DirAccess.remove_absolute(SONG_NAMES_PATH)

## Twice a second: has the song changed? Then its name, if the player wants names, and on older apps
## a song he wants less of (or never) gives way.
func _song_watch() -> void:
	if bool(cfg.get("own_songs", false)):
		return
	var title := song_title()
	if title == _song_seen:
		return
	_song_seen = title
	if title == "":
		return
	var picked := _song_picked
	_song_picked = false
	if not picked and not _music().has_method("rate_song"):
		var taste := _song_taste()
		if not taste.is_empty():
			var top := 3.0 if taste.values().has(1.0) else 1.0
			if randf() > float(SONG_ODDS.get(song_level(title), 1.0)) / top:
				next_song()
				if song_title() != title:
					return
	if _song_names() != "":
		_show_song_name(title)

func _show_song_name(title: String) -> void:
	if is_instance_valid(_song_tag):
		_song_tag.queue_free()
	_song_tag = label("♪ " + title, 22, Color(1, 1, 1, 0.85))
	_song_tag.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_song_tag.add_theme_constant_override("outline_size", 8)
	_song_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_song_tag)
	var spot := _song_spot(_song_tag.get_combined_minimum_size(), _song_names() == "top")
	if spot.x < 0.0:   # no free place on this screen: no pop-up (the title always stands in Options > Audio)
		_song_tag.queue_free()
		return
	_song_tag.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_song_tag.global_position = spot
	var st := get_node_or_null("/root/Settings")
	var tw := _song_tag.create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(_song_tag, "modulate:a", 0.0, 0.0 if st != null and "reduce_motion" in st and st.reduce_motion else 0.8)
	tw.tween_callback(_song_tag.queue_free)

## A free place for the song title in the top or bottom part of the screen: never on a button, words or a
## pad, and where the picture behind is the calmest (boards and scores that a game draws itself are seen
## there). (-1, -1) = there is none.
func _song_spot(tag: Vector2, top: bool) -> Vector2:
	var view := get_viewport_rect().size
	var taken: Array[Rect2] = []
	_song_taken(get_tree().root, view, taken)
	var img: Image = get_viewport().get_texture().get_image() if DisplayServer.get_name() != "headless" else null
	var small := Vector2i(int(view.x / 8.0), int(view.y / 8.0))
	if img != null and not img.is_empty() and small.x > 8 and small.y > 8:
		img.convert(Image.FORMAT_L8)
		img.resize(small.x, small.y, Image.INTERPOLATE_TRILINEAR)
	else:
		img = null
	var px := img.get_data() if img != null else PackedByteArray()
	var rim := []   # how light the edge of the screen is: a place much lighter, darker or mixed lies on a thing (a wheel, blocks)
	if img != null:
		for qx in small.x:
			rim.append_array([px[small.x + qx], px[(small.y - 2) * small.x + qx]])
		for py in small.y:
			rim.append_array([px[py * small.x + 1], px[py * small.x + small.x - 2]])
		rim.sort()
	var best := Vector2(-1, -1)
	var least := INF
	var steps := int(view.y * 0.45 / 12.0)
	for i in steps:
		var y := 10.0 + i * 12.0 if top else view.y - tag.y - 10.0 - i * 12.0
		for x in [(view.x - tag.x) * 0.5, 16.0, view.x - tag.x - 16.0]:
			var r := Rect2(Vector2(x, y), tag)
			if x < 0.0 or taken.any(func(t): return t.intersects(r)):
				continue
			var busy := i * 0.12   # near the edge is better, a calm background is much better
			if img != null:
				var a := Vector2i(r.position / 8.0).clamp(Vector2i.ZERO, small - Vector2i(2, 2))
				var b := Vector2i(r.end / 8.0).clamp(a + Vector2i.ONE, small - Vector2i.ONE)
				var sum := 0
				var light := 0
				var lo := 255
				var hi := 0
				for py in range(a.y, b.y):
					for qx in range(a.x, b.x):
						var at := py * small.x + qx
						sum += absi(px[at] - px[at + 1]) + absi(px[at] - px[at + small.x])
						light += px[at]
						lo = mini(lo, px[at])
						hi = maxi(hi, px[at])
				var cells := float((b.x - a.x) * (b.y - a.y))
				if hi - lo > 60 or absf(light / cells - float(rim[rim.size() / 2])) > 45.0:
					continue
				busy += sum / cells
			if busy < least:
				least = busy
				best = r.position
	return best

## Everything a player reads or presses: words, buttons, controls that take a finger, the parts of a pad.
func _song_taken(n: Node, view: Vector2, out: Array[Rect2]) -> void:
	if n == _song_tag or n is CanvasItem and not n.visible or n is CanvasLayer and not n.visible:
		return
	if n is Control:
		var r: Rect2 = n.get_global_rect()
		var words: bool = (n is Label or n is RichTextLabel) and n.text != ""
		if words or n is BaseButton or (n.mouse_filter == Control.MOUSE_FILTER_STOP and r.get_area() < view.x * view.y * 0.6):
			out.append(r.grow(4))
		if n.has_method("gamepad_active") and n.has_method("parts"):   # the shared pad
			for p in n.parts():
				if p.kind == "pill":
					out.append(Rect2(r.position + p.rect.position, p.rect.size))
				elif p.kind != "plate" and p.has("r"):
					out.append(Rect2(r.position + p.pos - Vector2.ONE * float(p.r), Vector2.ONE * float(p.r) * 2.0))
	for c in n.get_children():
		_song_taken(c, view, out)

# ---------- no other game is offered during play (STANDARDS §11, owner 2026-12-31) ----------

var _last_press_ms := -100000

## A press after the round ended = the player has moved on: a card that offers another game
## (GameInfo's promo card, 2 s after the end) must not come, or goes away.
func _input(event: InputEvent) -> void:
	var press: bool = (event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventKey or event is InputEventJoypadButton) and event.is_pressed()
	if not press:
		return
	_last_press_ms = Time.get_ticks_msec()
	var card := _promo_card()
	if card != null and not ("position" in event and card.get_global_rect().has_point(event.position)):
		_drop_promo()

func _promo_card() -> Control:
	var p = info.get("_promo_panel") if info != null else null
	return p if is_instance_valid(p) else null

func _drop_promo() -> void:
	var card := _promo_card()
	if card != null and info.has_method("_end_promo"):
		card.hide()
		info._end_promo(card)

func _on_info_child(_n: Node) -> void:
	_check_promo.call_deferred()

func _check_promo() -> void:
	if _promo_card() != null and (pause_overlay.visible or _last_press_ms > int(info.get("_promo_msec"))):
		_drop_promo()

## A folding section's icon, arrow and hairline.
class _OptHead extends Control:
	var kind := ""
	var color := Color.WHITE
	var open := false

	func _draw() -> void:
		var c := color.lerp(Color.WHITE, 0.25)
		var m := Vector2(36, size.y * 0.5)
		match kind:
			"display":
				draw_arc(m + Vector2(0, 11), 21, PI * 1.17, PI * 1.83, 18, c, 3.5, true)
				draw_arc(m + Vector2(0, -11), 21, PI * 0.17, PI * 0.83, 18, c, 3.5, true)
				draw_circle(m, 6, c)
			"text":
				var f := get_theme_default_font()
				draw_string(f, m + Vector2(-20, 13), "A", HORIZONTAL_ALIGNMENT_LEFT, -1, 38, c)
				draw_string(f, m + Vector2(6, 13), "a", HORIZONTAL_ALIGNMENT_LEFT, -1, 27, c)
			"audio":
				draw_colored_polygon(PackedVector2Array([m + Vector2(-18, -6), m + Vector2(-10, -6), m + Vector2(0, -15), m + Vector2(0, 15), m + Vector2(-10, 6), m + Vector2(-18, 6)]), c)
				draw_arc(m, 9, -0.9, 0.9, 10, c, 3.5, true)
				draw_arc(m, 17, -0.9, 0.9, 14, c, 3.5, true)
			"controls":
				var sb := StyleBoxFlat.new()
				sb.draw_center = false
				sb.border_color = c
				sb.set_border_width_all(4)
				sb.set_corner_radius_all(13)
				draw_style_box(sb, Rect2(m - Vector2(22, 13), Vector2(44, 26)))
				draw_line(m + Vector2(-16, 0), m + Vector2(-6, 0), c, 3.5)
				draw_line(m + Vector2(-11, -5), m + Vector2(-11, 5), c, 3.5)
				draw_circle(m + Vector2(8, 3), 3, c)
				draw_circle(m + Vector2(14, -3), 3, c)
			"social":
				draw_circle(m + Vector2(0, -8), 8, c)
				draw_arc(m + Vector2(0, 18), 15, PI * 1.05, PI * 1.95, 18, c, 5.0, true)
			"general":   # a globe
				draw_arc(m, 17, 0, TAU, 32, c, 3.5, true)
				draw_line(m + Vector2(-17, 0), m + Vector2(17, 0), c, 3.0)
				draw_line(m + Vector2(0, -17), m + Vector2(0, 17), c, 3.0)
				draw_arc(m + Vector2(12, 0), 20, PI * 0.68, PI * 1.32, 14, c, 3.0, true)
				draw_arc(m + Vector2(-12, 0), 20, -PI * 0.32, PI * 0.32, 14, c, 3.0, true)
			_:  # the game's own: a counter with a star's five points
				var pts := PackedVector2Array()
				for i in 11:
					var a := -PI / 2.0 + TAU * i / 10.0
					pts.append(m + Vector2(cos(a), sin(a)) * (18.0 if i % 2 == 0 else 8.5))
				draw_polyline(pts, c, 3.5, true)
		var at := Vector2(size.x - 30, size.y * 0.5)
		var tip := [Vector2(-10, -5), Vector2(0, 6), Vector2(10, -5)] if open else [Vector2(-5, -10), Vector2(6, 0), Vector2(-5, 10)]
		draw_polyline(PackedVector2Array([at + tip[0], at + tip[1], at + tip[2]]), Color.WHITE if open else Color(1, 1, 1, 0.6), 4.0, true)
		draw_line(Vector2(0, size.y - 1), Vector2(size.x, size.y - 1), Color(color, 0.9) if open else Color(1, 1, 1, 0.12), 2.0)

class _OptSwitch extends Control:
	var color := Color.WHITE

	func _draw() -> void:
		var on: bool = (get_parent() as BaseButton).button_pressed
		var y := size.y * 0.5
		var a := Vector2(size.x - 80, y)
		var b := Vector2(size.x - 40, y)
		var track := color if on else Color("3a3d48")
		draw_circle(a, 18, track)
		draw_circle(b, 18, track)
		draw_rect(Rect2(a.x, y - 18, 40, 36), track)
		draw_circle(b if on else a, 14, Color.WHITE)

## The game's shared on-screen controller (scripts/common/pad/pad_controller.gd), or null.
## A game may define `_pad() -> Control`; otherwise any Pad inside the game is found by its group
## (STANDARDS §19a: every Pad game shows 🎮 Controls; apps whose Pad has no group show none).
func _game_pad() -> Control:
	var g := get_parent()
	if g != null and g.has_method("_pad"):
		return g._pad()
	if g == null or not is_inside_tree():
		return null
	for n in get_tree().get_nodes_in_group("viral_pad"):
		if n is Control and g.is_ancestor_of(n) and not bool(n.get("preview")):
			return n
	return null

## "classic" or "voodoo" for this game: the player's pick in Options, else
## the game's own older choice, else the app-wide skull mode (off = Classic).
func skin_name() -> String:
	if _occult_blocked():
		return "classic"   # Options > Safety > occult: Skull mode stays off, whatever this game saved (§19d)
	if _prefs.has("skin"):
		return str(_prefs.skin)
	var g := get_parent()
	if g and g.has_method("_current_skin"):
		return str(g._current_skin())
	return "voodoo" if ResourceLoader.exists(VOODOO_PATH) and load(VOODOO_PATH).is_on() else "classic"

## Options > Safety > occult (hub Options): no Skull mode anywhere (owner 2026-11-13, STANDARDS §19d).
## Older apps have no Safety: false there.
func _occult_blocked() -> bool:
	var st := get_node_or_null("/root/Settings")
	return st != null and st.has_method("safety_on") and bool(st.safety_on("occult"))

func _has_skins() -> bool:
	# cfg "skull": false = this game has no second look, whatever methods it has (an empty
	# _set_skin used to switch the Skull Mode badge and the Look row on; 2026-12-23).
	if cfg.has("skull"):
		return bool(cfg.skull)
	var g := get_parent()
	return g != null and (bool(cfg.get("retro", false)) or g.has_method("_set_skin") or (g.has_method("_set_voodoo") and ResourceLoader.exists(VOODOO_PATH)))

func _skin_on() -> bool:
	return skin_name() == "voodoo"

## 💀 "Try this on / Skull Mode" badge in the Landing's bottom-right corner (above the icon bar), over
## whatever layout the game uses, on games that have a Skull mode.
func _add_skull_badge() -> void:
	if home == null or not _has_skins() or _occult_blocked():
		return
	var badge := _SkullBadge.new()
	badge.off_text = tr("Try this on")
	badge.on_text = tr("On")
	badge.bot_text = tr("Skull Mode")
	badge.set_state(_skin_on())
	badge.gui_input.connect(_on_skull_badge)
	_skull_badge = badge
	home.add_child(badge)
	badge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	badge.offset_left = -134
	badge.offset_right = -4
	badge.offset_top = -224
	badge.offset_bottom = -94

## Tap on the Landing's skull badge: flip this game's look (Classic <-> Voodoo).
func _on_skull_badge(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if _dragged():
			return
		_on_skin_pick(0 if _skin_on() else 1)
		if _skull_badge != null:
			_skull_badge.flip(_skin_on())
		var sfx := get_node_or_null("/root/Sfx")
		if sfx != null and sfx.has_method("play"):
			sfx.play("toggle")
		help_toast(tr("💀 Skull mode") + ": " + (tr("On") if _skin_on() else tr("Off")), 1.6)

func _on_skin_pick(i: int) -> void:
	_prefs["skin"] = "voodoo" if i == 1 else "classic"
	_save_prefs()
	_push_skin()
	if _skull_badge != null and _skull_badge.on != _skin_on():
		_skull_badge.set_state(_skin_on())   # picked in ⚙ Options: the Landing's badge follows

func _push_skin() -> void:
	var g := get_parent()
	if g == null:
		return
	if g.has_method("_set_skin"):
		g._set_skin(skin_name())
	elif cfg.get("retro", false):
		_set_retro(skin_name() != "voodoo")
	elif g.has_method("_set_voodoo"):
		g._set_voodoo(skin_name() == "voodoo")

## Once the game has built itself: games with skins get theirs; older
## skull-mode games only when this game's pick differs from the app-wide one.
func _apply_skin_pref() -> void:
	var g := get_parent()
	if g == null:
		return
	if g.has_method("_set_skin"):
		g._set_skin(skin_name())
	elif cfg.get("retro", false):
		_set_retro(skin_name() != "voodoo")
	elif _prefs.has("skin") and g.has_method("_set_voodoo") and ResourceLoader.exists(VOODOO_PATH):
		var want: bool = str(_prefs.skin) == "voodoo"
		if want != bool(load(VOODOO_PATH).is_on()):
			g._set_voodoo(want)

## Classic for neon-native games (arcade, party, quiz): a screen filter, no
## game code. Faint glow halos and tinted glass fall to the dark background,
## and every saturated colour snaps to a flat retro-arcade primary. Games
## opt in with `"retro": true` in the config; Voodoo = the plain neon look.
const RETRO_SHADER := """shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
vec3 snap(float h) {
	if (h < 0.035 || h >= 0.96) return vec3(0.84, 0.16, 0.16);
	if (h < 0.11) return vec3(0.94, 0.54, 0.11);
	if (h < 0.19) return vec3(0.96, 0.79, 0.05);
	if (h < 0.45) return vec3(0.16, 0.62, 0.29);
	if (h < 0.58) return vec3(0.12, 0.66, 0.74);
	if (h < 0.72) return vec3(0.12, 0.36, 0.85);
	if (h < 0.86) return vec3(0.48, 0.25, 0.69);
	return vec3(0.88, 0.27, 0.48);
}
void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float mx = max(c.r, max(c.g, c.b));
	float mn = min(c.r, min(c.g, c.b));
	float d = mx - mn;
	float a = smoothstep(0.14, 0.34, mx);
	vec3 base = vec3(0.04, 0.05, 0.09);
	if (d < 0.2 * mx || d < 0.06) {
		COLOR = vec4(mix(base, c, a), 1.0);
	} else {
		float h;
		if (mx == c.r) h = mod((c.g - c.b) / d, 6.0) / 6.0;
		else if (mx == c.g) h = ((c.b - c.r) / d + 2.0) / 6.0;
		else h = ((c.r - c.g) / d + 4.0) / 6.0;
		COLOR = vec4(mix(base, snap(fract(h)), a), 1.0);
	}
}
"""

func _set_retro(on: bool) -> void:
	var g := get_parent()
	if g == null:
		return
	var filt := g.get_node_or_null("RetroFilter")
	var bd: Node = g.get_child(0) if g.get_child_count() > 0 else null
	if bd is ColorRect and bd.get_child_count() > 0 and bd.get_child(0) is Control:
		bd.get_child(0).visible = not on  # the faint grid
	if not on:
		if filt:
			filt.queue_free()
		return
	if filt:
		return
	# Drawn over the game but under the kit (moved to the top), so Home, the
	# setup screens, the pause menu and Options keep their own look: over
	# them the filter turned glowing buttons into flat blocks and wiped out
	# a picked button's text (owner, 2026-10-06).
	var rect := ColorRect.new()
	rect.name = "RetroFilter"
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = RETRO_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	rect.material = mat
	g.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	g.move_child(self, -1)

## Saves, then reloads the scene turned the other way (the scene's own
## orientation lock rotates once instead of undoing it).
func _rotate() -> void:
	_save_game()
	_unpause()
	var view := get_viewport_rect().size
	load(ORIENTATION_PATH).override_next(view.x <= view.y)
	get_tree().reload_current_scene()

func _on_text_size(i: int) -> void:
	var s := get_node_or_null("/root/Settings")
	if s:
		s.set_text_size(i)

func _on_vibrate(i: int) -> void:
	var s := get_node_or_null("/root/Settings")
	if s:
		s.set_vibrate(i == 0)

func _on_keep_awake(i: int) -> void:
	var s := get_node_or_null("/root/Settings")
	if s:
		s.set_keep_awake(i == 0)

func _on_invites(i: int) -> void:
	var s := get_node_or_null("/root/Settings")
	if s:
		s.set_invites(str(s.INVITE_MODES[i]))

## The sound card on its own (kept for games that open it themselves).
func _show_sound() -> void:
	var settings = get_node_or_null("/root/Settings")
	if settings == null or not ResourceLoader.exists(SOUND_OPTIONS_PATH):
		return
	var parts := _overlay(tr("🔊 Sound"), BUTTON, true)
	parts[1].add_child(load(SOUND_OPTIONS_PATH).new(settings.DARK if "DARK" in settings else settings.palette(), false))
	_show_overlay(parts[0])

# ---------- per-game choices ----------

func _prefs_path() -> String:
	return "user://landing_%s.json" % str(consts.get("ID", "game"))

func _load_prefs() -> void:
	var text := FileAccess.get_file_as_string(_prefs_path())
	var parsed = JSON.parse_string(text) if text != "" else null
	_prefs = parsed if parsed is Dictionary else {}

func _save_prefs() -> void:
	var f := FileAccess.open(_prefs_path(), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_prefs))

# ---------- Pause ----------

func _build_pause_overlay() -> void:
	pause_overlay = ColorRect.new()
	pause_overlay.color = Color(BG, 0.94)
	pause_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_overlay.visible = false
	pause_overlay.add_to_group("modal_overlay")
	add_child(pause_overlay)
	pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	pause_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)
	var title := label(tr("Paused").to_upper(), 52, accent.lerp(Color.WHITE, 0.72))
	if cfg.has("pause_look"):  # cfg "pause_look": func(title) -- the game's font for PAUSED (+ its motif)
		cfg.pause_look.call(title)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_outline_color", Color(accent, 0.6))
	title.add_theme_constant_override("outline_size", 12)
	box.add_child(title)
	box.add_child(gap(4))
	pause_grid = GridContainer.new()
	pause_grid.add_theme_constant_override("h_separation", 16)
	pause_grid.add_theme_constant_override("v_separation", 14)
	box.add_child(pause_grid)
	if str(cfg.get("pause", "")) == "carousel":
		_build_pause_carousel(box, title)
		return
	var specs := [[tr("▶  Resume"), GO, resume_play]]
	for h in _pause_helps():
		specs.append([str(h.get("text", "💡 Hint")), BUTTON, _on_pause_help.bind(h.get("action", Callable())), true])
	if cfg.has("restart"):
		specs.append([tr("↺  Restart"), BUTTON, _on_restart])
	specs.append([tr("❓ How to Play"), BUTTON, _show_overlay.bind(null, "info")])
	if _board_key() != "none":
		specs.append([tr("🏆 Leaderboard"), BUTTON, _show_leaderboard])
	specs.append([tr("📊 Statistics"), BUTTON, _show_stats])
	specs.append([tr("📸 Screenshot"), BUTTON, _screenshot])
	specs.append([tr("⚙ Options"), BUTTON, _show_options])
	specs.append([tr("🏠 %s Home") % tr(cfg.get("title", consts.get("TITLE", ""))), BUTTON, go_home])
	for s in specs:
		var b := neon_button(s[0], s[1], 28, 74)
		b.pressed.connect(s[2])
		pause_grid.add_child(b)
		if s == specs[0]:
			dress_play(b)
		if s.size() > 3:
			_help_btns.append([b, s[0], false])
	refresh_helps()
	_toast = label("", 24, GO, true, true)
	_toast.visible = false
	box.add_child(_toast)

## cfg "pause": "carousel" (STANDARDS §6, 2026-12-07): the game stays visible
## behind, blurred; RESUME huge; helps; Restart · Records · Options · Home;
## ❓ and 📸 small in the top corner.
func _build_pause_carousel(box: VBoxContainer, title: Label) -> void:
	pause_overlay.color = Color(0, 0, 0, 0)
	var blur := ColorRect.new()
	blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nuniform sampler2D s : hint_screen_texture, filter_linear;\nvoid fragment(){vec2 p=SCREEN_PIXEL_SIZE*6.0;vec4 c=vec4(0.0);for(int x=-2;x<=2;x++)for(int y=-2;y<=2;y++)c+=texture(s,SCREEN_UV+vec2(float(x),float(y))*p);c/=25.0;COLOR=vec4(mix(c.rgb,vec3(0.02,0.03,0.07),0.55),1.0);}"
	mat.shader = sh
	blur.material = mat
	pause_overlay.add_child(blur)
	pause_overlay.move_child(blur, 0)
	blur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not cfg.has("pause_look"):
		title.add_theme_font_size_override("font_size", 40)
		title.modulate.a = 0.75
	if cfg.has("pause_top"):
		_pause_top = cfg.pause_top.call()
		if _pause_top:
			box.add_child(_pause_top)
	var resume := neon_button(tr("▶  RESUME"), GO, 56, 190)
	_pause_resume = resume
	_pause_title = title
	role(resume, "dominant")
	resume.pressed.connect(resume_play)
	box.add_child(resume)
	if not cfg.get("pause_plain", false) or cfg.has("play_look") or cfg.has("play_dress"):
		resume.autowrap_mode = TextServer.AUTOWRAP_OFF   # smaller letters on a narrow shape, never two lines
		resume.clip_text = true
		resume.set_meta("fit", true)
		dress_play(resume)
	pause_grid = GridContainer.new()
	pause_grid.columns = 2
	pause_grid.add_theme_constant_override("h_separation", 14)
	pause_grid.add_theme_constant_override("v_separation", 12)
	box.add_child(pause_grid)
	var specs: Array = []
	if cfg.has("restart"):
		specs.append([tr("↺  Restart"), BUTTON, _on_restart])
	specs.append([tr("🏆 Records") if _records_on() else tr("🏆 Leaderboard"), BUTTON, show_records.bind(-1) if _records_on() else _show_leaderboard])
	specs.append([tr("⚙ Options"), BUTTON, _show_options])
	specs.append([tr("🏠 Home"), BUTTON, go_home])
	for s in specs:
		var b := neon_button(s[0], s[1], 32, 96)
		role(b, "primary")
		b.pressed.connect(s[2])
		pause_grid.add_child(b)
	# ❓ 📸 (and each help, with its count) as corner icons: RESUME + 4 stay the budget
	var corner_specs: Array = []
	for h in _pause_helps():
		corner_specs.append([str(h.get("text", "💡 Hint")).split(" ")[0], _on_pause_help.bind(h.get("action", Callable())), true])
	# corner icons, top-right inside the safe area
	_pause_corner = BoxContainer.new()
	_pause_corner.add_theme_constant_override("separation", 10)
	pause_overlay.add_child(_pause_corner)
	_pause_corner.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_pause_corner.offset_left = -170
	_pause_corner.offset_top = 40
	_pause_corner.offset_right = -20
	corner_specs.append(["❓", _show_overlay.bind(null, "info"), false])
	corner_specs.append(["📸", _screenshot, false])
	_pause_corner.offset_left = -110.0 * corner_specs.size()
	for spec in corner_specs:
		var ib := neon_button(spec[0], BUTTON, 30, 88)
		if spec[2]:
			_help_btns.append([ib, spec[0], true])
		ib.custom_minimum_size.x = 64
		ib.autowrap_mode = TextServer.AUTOWRAP_OFF  # a lone glyph: wrapping would hide it
		role(ib, "icon")
		ib.custom_minimum_size.x = maxf(100 if spec[2] else 88, tap_floor)
		ib.pressed.connect(spec[1])
		_pause_corner.add_child(ib)
	if cfg.get("pause_plain", false):
		for b in [resume] + pause_grid.get_children() + _pause_corner.get_children():
			if not b.has_node("PlayPlate"):
				plain_button(b, play_colour() if b == resume else BUTTON)
	refresh_helps()
	_toast = label("", 24, GO, true, true)
	_toast.visible = false
	box.add_child(_toast)

## A kit button as a bare glowing word: no box in any state, the text in
## `col` with a soft halo (cfg "pause_plain").
func plain_button(b: Button, col: Color) -> void:
	for st in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	var lit := col.lerp(Color.WHITE, 0.35)
	for c in ["font_color", "font_focus_color", "font_pressed_color"]:
		b.add_theme_color_override(c, lit)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_outline_color", Color(col, 0.45))
	b.add_theme_constant_override("outline_size", 12)

## One column on a tall phone, two when it's sideways or short.
func _fit_pause_layout() -> void:
	if str(cfg.get("pause", "")) == "carousel":
		var v := get_viewport_rect().size
		# Short screens (sideways phones, text size 1.4: ~400 high) used to push Options / Home off the
		# bottom and put the corner icons on the title: smaller RESUME / title / buttons, icons in a
		# column down the right edge (2026-12-13, Archery Clash review).
		var short := v.y < 560.0
		var cw: float = minf(320.0, (v.x - (254.0 if short else 70.0)) / 2.0)
		for b in pause_grid.get_children():
			b.custom_minimum_size.x = cw
			b.custom_minimum_size.y = maxf(72.0 if short else 96.0, tap_floor)
		if _pause_resume:
			_pause_resume.custom_minimum_size.y = 104.0 if short else 190.0
		if _pause_title and short:
			_pause_title.add_theme_font_size_override("font_size", 60)
		if _pause_corner:
			_pause_corner.vertical = short
			if short:
				_pause_corner.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
				_pause_corner.offset_left = -120.0
				_pause_corner.offset_right = -16.0
				_pause_corner.offset_top = 16.0
			else:
				_pause_corner.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
				_pause_corner.offset_left = -110.0 * _pause_corner.get_child_count()
				_pause_corner.offset_right = -20.0
				_pause_corner.offset_top = 40.0
		return
	var view := get_viewport_rect().size
	var two: bool = view.x > view.y or view.y < 1000.0
	pause_grid.columns = 2 if two else 1
	var w: float = minf(440.0, (view.x - 90.0) / 2.0) if two else minf(440.0, view.x - 80.0)
	for b in pause_grid.get_children():
		b.custom_minimum_size.x = w

func _on_restart() -> void:
	resume_play()
	cfg.restart.call()

## 📸 (STANDARDS §6): the game as it is under the menu, saved to the app's
## folder and, where Android allows it, the phone's Pictures.
func _screenshot() -> void:
	pause_overlay.visible = false
	await RenderingServer.frame_post_draw
	if not is_inside_tree():
		return
	var img: Image = get_viewport().get_texture().get_image()
	pause_overlay.visible = true
	DirAccess.make_dir_recursive_absolute("user://screenshots")
	var stamp: int = int(Time.get_unix_time_from_system())
	img.save_png("user://screenshots/%s_%d.png" % [str(consts.get("ID", "game")), stamp])
	var pictures: String = OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if pictures != "":
		img.save_png(pictures.path_join("viral_%s_%d.png" % [str(consts.get("ID", "game")), stamp]))
	_toast.text = tr("Screenshot saved!")
	_toast.visible = true
	var tw := create_tween()
	tw.tween_interval(1.8)
	tw.tween_callback(_toast.hide)

# ---------- pausing ----------

func _pause_tree() -> void:
	if not is_inside_tree():
		return
	if not get_tree().paused:
		get_tree().paused = true
		_paused_by_me = true

func _unpause() -> void:
	if _paused_by_me and is_inside_tree():
		get_tree().paused = false
	_paused_by_me = false

func _save_game() -> void:
	var g := get_parent()
	if g and g.has_method("_save_game"):
		g._save_game()

## The floating ⚙ drawer is retired (STANDARDS §6): its items are in the
## pause menu and Options. Games still add it (and older apps need it for
## packs that don't have this kit yet), so the kit frees it here.
func _remove_drawer() -> void:
	var g := get_parent()
	if g == null:
		return
	for c in g.get_children():
		if c != self and c.get_script() and str(c.get_script().resource_path).ends_with("settings_drawer.gd"):
			c.queue_free()
	# GameInfo adds a floating "?" tab when it finds no drawer; How to Play is
	# on the Landing and in the pause menu here, so it goes too. Checked again
	# a frame later, since GameInfo builds it deferred as well.
	if info and "tab_button" in info and is_instance_valid(info.tab_button):
		info.tab_button.queue_free()
	if not _drawer_checked_twice:
		_drawer_checked_twice = true
		call_deferred("_remove_drawer")

# ---------- cards over the Landing / pause menu ----------

func _fixed_overlays() -> Array:
	return [info_overlay, stats_overlay, lb_overlay, ach_overlay]

func _open_overlays() -> Array:
	var out: Array = []
	for c in get_children():
		if c is ColorRect and c != pause_overlay and c.has_meta("nav") and c.visible and not c.is_queued_for_deletion():
			out.append(c)
	return out

func _any_overlay_open() -> bool:
	return not _open_overlays().is_empty()

func _close_top_overlay() -> void:
	var open := _open_overlays()
	if not open.is_empty():
		_close_overlay(open[-1])

func _close_overlays() -> void:
	for o in _open_overlays():
		_close_overlay(o)

func _close_overlay(o: Control) -> void:
	if o.get_meta("temporary", false):
		o.queue_free()
	else:
		o.hide()

## Shows a card on top, its corner button reading 🏠 Home over the Landing
## (N2) or ‹ Back over the pause menu. `which` = "info" for How to Play
## (so it can be bound before the card exists).
func _show_overlay(o: Control, which: String = "") -> void:
	if which == "info":
		o = info_overlay
	if o == null:
		return
	var nav: Button = o.get_meta("nav")
	if not nav.has_meta("glyph"):  # a game's card_look may give it its own glyph (←)
		nav.text = ("‹  " + tr("Back")) if pause_overlay.visible else tr("🏠 Home")
	move_child(o, get_child_count() - 1)
	o.visible = true

# ---------- building blocks ----------

## A full-screen card: a top bar (🏠 Home / ‹ Back + title), a scrolling
## body, and room under it for a fixed button. Returns [overlay, body,
## column]. `temporary` cards free themselves when closed.
func _overlay(title_text: String, color: Color, temporary: bool = false) -> Array:
	var overlay := ColorRect.new()
	overlay.color = Color(0.02, 0.025, 0.05, 1.0)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.visible = false
	overlay.add_to_group("modal_overlay")
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 32)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 28)
	overlay.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	margin.add_child(col)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	col.add_child(bar)
	var nav := neon_button(tr("🏠 Home"), BUTTON, 22, 58)
	nav.custom_minimum_size.x = 150
	bare_button(nav, BUTTON)  # §19f: Home / Back is bare glowing text
	nav.add_theme_color_override("font_color", WHITE)
	nav.pressed.connect(_close_overlay.bind(overlay))
	bar.add_child(nav)
	var title := label(title_text, 38, WHITE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_color_override("font_outline_color", Color(color, 0.5))
	title.add_theme_constant_override("outline_size", 8)
	bar.add_child(title)
	var balance := Control.new()
	balance.custom_minimum_size.x = 150
	bar.add_child(balance)
	if not _records_on() and not cfg.has("card_look"):  # those two fit their own title; two fitters recurse
		var fit := _fit_card_title.bind(bar, nav, title, balance)
		bar.resized.connect(fit)
		overlay.visibility_changed.connect(fit)  # the font may have changed with the skin
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.set_meta("menu_role", "list")  # a card's list (records rows, options), not a navigation screen (MENU002)
	col.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	scroll.add_child(body)
	overlay.set_meta("nav", nav)
	overlay.set_meta("temporary", temporary)
	if _records_on():
		_card_title_row(overlay, bar, col, title)
	# cfg "card_look": func(overlay, title, nav) -- the game restyles its cards (font, art, thread motif)
	if cfg.has("card_look"):
		cfg.card_look.call(overlay, title, nav)
		if cfg.has("card_restyle"):  # cfg "card_restyle": func(node) for every control added to a card later
			overlay.set_meta("restyle", true)
			if not get_tree().node_added.is_connected(_on_card_node):
				get_tree().node_added.connect(_on_card_node)
	return [overlay, body, col]

## Keeps every word of a card's title whole (Spanish at text size 1.4 broke "Opcione / s"): when
## the longest word doesn't fit between Home and the empty space that centres the title, the title
## takes that space too; if it still doesn't fit, its font shrinks. Measured from the bar, not from
## the title, so the title's own resizing can't start it again.
static func _fit_card_title(bar: Control, nav: Control, title: Label, balance: Control) -> void:
	if title.get_parent() != bar or bar.size.x <= 0.0:
		return
	var font := title.get_theme_font("font")
	var width := func(fs: int) -> float:
		var w := 0.0
		for word in title.text.split(" ", false):
			w = maxf(w, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
		return w
	var gap_x := float(bar.get_theme_constant("separation"))
	var room := bar.size.x - maxf(nav.size.x, nav.get_combined_minimum_size().x) - gap_x - 4.0
	var fs := 38
	balance.visible = width.call(fs) <= room - balance.custom_minimum_size.x - gap_x
	while not balance.visible and fs > 16 and width.call(fs) > room:
		fs -= 1
	if title.get_theme_font_size("font_size") != fs:
		title.add_theme_font_size_override("font_size", fs)

## Redesigned games' cards (menu-redesign defaults): the title gets its own full-width row under
## the nav (>= 8% of the height when it fits, shrinks rather than clip) and cfg "thread"
## (func() -> Control, the game's small motif) sits top-right.
func _card_title_row(overlay: Control, bar: HBoxContainer, col: VBoxContainer, title: Label) -> void:
	bar.remove_child(title)
	col.add_child(title)
	col.move_child(title, bar.get_index() + 1)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.clip_text = true
	if not cfg.has("card_look"):  # a game's card_look fits its own title; two fitters recurse
		title.add_theme_font_size_override("font_size", 64)
		title.resized.connect(_fit_one_line.bind(title, 64))
	if cfg.has("thread"):
		var t = cfg.thread.call()
		if t is Control:
			t.name = "Thread"
			t.mouse_filter = Control.MOUSE_FILTER_IGNORE
			overlay.add_child(t)
			t.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
			t.offset_left = -130
			t.offset_right = -14
			t.offset_top = 24
			t.offset_bottom = 110

## Biggest size up to fs whose one-line text fits the control's width.
static func _fit_one_line(l: Control, fs: int) -> void:
	var font: Font = l.get_theme_font("font")
	while fs > 20 and font.get_string_size(str(l.get("text")), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > l.size.x - 4.0:
		fs -= 2
	if l.get_theme_font_size("font_size") != fs:
		l.add_theme_font_size_override("font_size", fs)

func _on_card_node(n: Node) -> void:
	if not (n is Control) or not cfg.has("card_restyle"):
		return
	var p := n.get_parent()
	while p != null and p != self:
		if p.has_meta("restyle"):
			cfg.card_restyle.call(n)
			return
		p = p.get_parent()

## The picked look for a toggle button (setup screens, choice rows).
func _style_toggle(b: Button, color: Color) -> void:
	var on := neon_box(color, "pressed")
	on.bg_color = Color(color, 0.45)
	on.set_border_width_all(3)
	b.add_theme_stylebox_override("pressed", on)
	b.add_theme_stylebox_override("hover_pressed", on)

func _row(left: String, right: String, color: Color, edge: Color, strong: bool = false) -> Control:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(edge, 0.14) if strong else Color(1, 1, 1, 0.0)
	sb.border_color = Color(edge, 0.8) if strong else Color(1, 1, 1, 0.08)
	sb.set_border_width_all(2 if strong else 0)
	if not strong:
		sb.border_width_bottom = 1  # §19f: plain rows are a hairline, only the player's own row keeps its box
	# Was: sb.bg_color = Color(edge, 0.14) if strong else Color(1, 1, 1, 0.04)
	# Was: sb.set_border_width_all(2 if strong else 1)
	sb.set_corner_radius_all(10 if strong else 0)  # was: 10 (a rounded hairline curls at its ends)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	var l := label(left, 26, color)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	row.add_child(l)
	row.add_child(label(right, 26, edge.lerp(Color.WHITE, 0.3)))
	return panel

func _section(text: String) -> Label:
	var l := label(text.to_upper(), 22, DIM)
	l.add_theme_constant_override("outline_size", 0)
	return l

func _clear(node: Node) -> void:
	for c in node.get_children():
		c.queue_free()

# ---------- shared look (static: games use these for their own screens) ----------

static func label(text: String, font_size: int, color: Color, wrap: bool = false, center: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

static func gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

## A glowing outline button (ART_STYLE rule 2).
static func neon_button(text: String, color: Color, font_size: int = 28, height: float = 72) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, maxf(height, tap_floor))  # 48 dp on redesigned menus (MENU008)
	b.add_theme_font_size_override("font_size", font_size)
	# Wraps instead of widening the screen on narrow phones / long Spanish text.
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.resized.connect(_fit_words.bind(b, font_size))  # menu-redesign default: shrink, never break a word
	style_button(b, color)
	return b

## Gives an existing button the neon look in `color`.
static func style_button(b: Button, color: Color) -> void:
	b.add_theme_color_override("font_color", WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_focus_color", WHITE)
	b.add_theme_color_override("font_disabled_color", Color(DIM, 0.6))
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(state, neon_box(color, state))

## Bare text button (STANDARDS §19f box budget: only the main actions keep a box): no frame,
## the text alone. `picked` = this one is the current choice: the colour and an underline.
## Toggle buttons (choice rows) get the underline while pressed, so the ButtonGroup keeps it right.
static func bare_button(b: Button, color: Color, picked: bool = false) -> void:
	var none := StyleBoxEmpty.new()
	none.content_margin_left = 14
	none.content_margin_right = 14
	none.content_margin_top = 6
	none.content_margin_bottom = 6
	var line := underline_box(color)
	var dim := Color(WHITE, 0.62)
	var lit := color.lerp(Color.WHITE, 0.45)
	for st in ["normal", "hover", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, line if picked else none)
	for st in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, line if (picked or b.toggle_mode) else none)
	b.add_theme_color_override("font_color", lit if picked else dim)
	b.add_theme_color_override("font_focus_color", lit if picked else dim)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", lit)
	b.add_theme_color_override("font_hover_pressed_color", lit)
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	b.add_theme_constant_override("outline_size", 4)

## The underline under a picked bare button (a line, not a box: STANDARDS §19f).
static func underline_box(color: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(color, 0.0)
	sb.border_color = Color(color, 0.95)
	sb.border_width_bottom = 3
	sb.shadow_color = Color(color, 0.0)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb

static func neon_box(color: Color, state: String = "normal") -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	var on := state == "pressed"
	sb.bg_color = Color(color, 0.24 if on else (0.03 if state == "disabled" else 0.09))
	sb.border_color = Color(color, 0.3 if state == "disabled" else (1.0 if state != "normal" else 0.85))
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.shadow_color = Color(color, 0.0 if state == "disabled" else (0.38 if on else 0.22))
	sb.shadow_size = 9
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb

## The neon look for a whole game screen: set it as the game root's `theme`.
## Buttons without their own styles get the glowing outline, and text that
## never set a size is drawn at 26 instead of Godot's 16.
static func neon_theme(color: Color = CYAN) -> Theme:
	var t := Theme.new()
	t.default_font_size = 26
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		t.set_stylebox(state, "Button", neon_box(color, state))
	t.set_color("font_color", "Button", WHITE)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_hover_pressed_color", "Button", Color.WHITE)
	t.set_color("font_focus_color", "Button", WHITE)
	t.set_color("font_disabled_color", "Button", Color(DIM, 0.6))
	t.set_color("font_color", "Label", WHITE)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(PANEL, 0.97)
	panel.border_color = Color(BUTTON, 0.7)
	panel.set_border_width_all(2)
	panel.set_corner_radius_all(18)
	panel.shadow_color = Color(BUTTON, 0.25)
	panel.shadow_size = 14
	for side in ["left", "right"]:
		panel.set("content_margin_" + side, 28)
	for side in ["top", "bottom"]:
		panel.set("content_margin_" + side, 24)
	t.set_stylebox("panel", "PanelContainer", panel)
	return t

## Faint 1 px grid behind everything (ART_STYLE rule 1). Connect a full-rect
## Control's draw signal to it: `c.draw.connect(HomeKit.draw_grid.bind(c))`.
static func draw_grid(c: Control) -> void:
	var step := 48.0
	var col := Color(BUTTON, 0.07)
	var x := fmod(c.size.x / 2.0, step)
	while x < c.size.x:
		c.draw_line(Vector2(x, 0), Vector2(x, c.size.y), col, 1.0)
		x += step
	var y := 0.0
	while y < c.size.y:
		c.draw_line(Vector2(0, y), Vector2(c.size.x, y), col, 1.0)
		y += step

## Card games (STANDARDS §9): the shared green felt behind Landing and play.
## Every other game without its own art gets the shared dark leather --
## except the arcade games, which keep backgrounds of their own (owner,
## 2026-10-07: "they all need their OWN backgrounds"). OWN_BG_GAMES is the
## manifest's Arcade category; `hub.py check` keeps the two in step.
const FELT_GAMES := ["solitaire", "blackjack", "war", "crazy_eights", "go_fish", "gin_rummy",
	"spider", "freecell", "pyramid", "speed", "memory", "tri_peaks", "hearts", "video_poker",
	"sevens", "rummy", "spades", "truco", "el_9", "chinchon"]
const OWN_BG_GAMES := ["geometry_wars", "snake", "block_drop", "paddle_ball", "brick_breaker",
	"bird_hop", "alien_attack", "frog_crossing", "gem_match", "simon", "whack_a_mole",
	"reaction_test", "bubble_pop", "rock_blaster", "city_defense", "maze_muncher", "moon_lander",
	"stack_tower", "sky_hop", "air_hockey", "barrel_climb", "cannon_duel", "crypt_crawler", "wilson", "beached2",
	"star_runner", "sky_raider", "mini_golf", "pool", "last_shift", "last_shift2", "turned", "turned2", "the_runner", "runner2", "tilt_maze", "bug_chain", "hover_duel", "ink_ninja", "wolf_pack", "mini_golf_3d", "hesperia", "ancient_assassins", "sniper_hold", "red_mist", "road_rage", "sky_archers", "archery", "ball_run", "tower_drop", "bouncy_ball", "tank_clash", "death", "sniper_shot", "throttle", "wave_kings", "techwars", "mini_racers"]
const BG_DIR := "res://media/hub/backgrounds/"  # in the APK (v0.34+); older apps: no texture

## The scene's game id, from res://scenes/games/<id>/<id>.tscn ("" if unknown).
static func _scene_game_id() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.current_scene == null:
		return ""
	var parts: PackedStringArray = tree.current_scene.scene_file_path.split("/")
	return parts[parts.size() - 2] if parts.size() >= 2 else ""

## The shared texture for this game (`id` "" = the running scene's), or null
## for an arcade game (its own background) or on an app that doesn't have it yet.
static func bg_texture(id: String = "") -> Texture2D:
	if id == "":
		id = _scene_game_id()
	if id in OWN_BG_GAMES:
		return null
	var path: String = BG_DIR + ("felt.jpg" if id in FELT_GAMES else "leather.jpg")
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null

## The play-screen backdrop, as a game's first child. Child 0 is the faint
## grid (games hide it for Classic); the shared texture, when the app has
## it, covers it and stays in both skins.
static func backdrop() -> Control:
	var root := ColorRect.new()
	root.color = BG
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var grid := Control.new()
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.set_anchors_preset(Control.PRESET_FULL_RECT)
	grid.draw.connect(draw_grid.bind(grid))
	root.add_child(grid)
	var tex := bg_texture()
	if tex != null:
		var pic := TextureRect.new()
		pic.texture = tex
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.add_child(pic)
	return root

# ---------- glow drawing helpers, for logos and boards ----------

## The same stroke drawn three times, wider and fainter (ART_STYLE rule 2).
static func glow_line(c: CanvasItem, a: Vector2, b: Vector2, color: Color, w: float = 3.0) -> void:
	for g in [[w * 4.5, 0.08], [w * 2.3, 0.25], [w, 1.0]]:
		c.draw_line(a, b, Color(color, color.a * g[1]), g[0], true)

static func glow_polyline(c: CanvasItem, pts: PackedVector2Array, color: Color, w: float = 3.0, closed: bool = false) -> void:
	if closed and pts.size() > 0:
		pts = pts.duplicate()
		pts.append(pts[0])
	for g in [[w * 4.5, 0.08], [w * 2.3, 0.25], [w, 1.0]]:
		c.draw_polyline(pts, Color(color, color.a * g[1]), g[0], true)

static func glow_rect(c: CanvasItem, r: Rect2, color: Color, w: float = 3.0, fill_alpha: float = 0.0) -> void:
	if fill_alpha > 0.0:
		c.draw_rect(r, Color(color, fill_alpha))
	for g in [[w * 4.5, 0.08], [w * 2.3, 0.25], [w, 1.0]]:
		c.draw_rect(r, Color(color, color.a * g[1]), false, g[0])

static func glow_circle(c: CanvasItem, center: Vector2, radius: float, color: Color, w: float = 3.0, fill_alpha: float = 0.0) -> void:
	if fill_alpha > 0.0:
		c.draw_circle(center, radius, Color(color, fill_alpha))
	for g in [[w * 4.5, 0.08], [w * 2.3, 0.25], [w, 1.0]]:
		c.draw_arc(center, radius, 0.0, TAU, 48, Color(color, color.a * g[1]), g[0], true)

static func glow_text(c: CanvasItem, center: Vector2, text: String, font_size: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pos := Vector2(center.x - w / 2.0, center.y - font.get_height(font_size) / 2.0 + font.get_ascent(font_size))
	c.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, maxi(4, font_size / 6), Color(color, 0.25))
	c.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color.lerp(Color.WHITE, 0.35))
