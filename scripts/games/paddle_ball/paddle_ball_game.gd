extends Control

## Paddle Ball -- slide your finger anywhere to move your paddle (bottom).

const PBEngine = preload("res://scripts/games/paddle_ball/paddle_ball_engine.gd")
## Menus: carousel standard, stock tier, since 2026-12-24 (was Rail, before that S7 Cinema, menu_styles.gd).
const Carousel = preload("res://scripts/games/paddle_ball/paddle_ball_carousel.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const SAVE_PATH := "user://paddle_ball_save.json"    # a match in play (Resume)
const PREFS_PATH := "user://paddle_ball_prefs.json"  # the last level played (PLAY starts it)
const HomeKit = preload("res://scripts/games/paddle_ball/home_kit.gd")
const SoundLib = preload("res://scripts/games/paddle_ball/sound_lib.gd")
# Recorded sounds from the shared library (Dec-2026 audit); the rest stay on the Sfx autoload.
const LIB_SOUNDS := {"hit": "impact/plate_light", "pickup": "reward/coin_short", "buzzer": "ui/wrong", "powerup": "reward/powerup"}
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it,
## and the game must still run there (without the ? button).
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"

var result_recorded := false  # this game's result is already in the stats
var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit: Home screen + pause menu
var engine: PBEngine
var board: Control
var start_dialog: ColorRect
var end_dialog: ColorRect
var pause_dialog: ColorRect
var level_btn: Button
var difficulty: int = 1
var running := false

func _ready() -> void:
	preload("res://scripts/games/paddle_ball/paddle_ball_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = PBEngine.new()
	var prefs = SaveUtil.read(PREFS_PATH)
	if prefs is Dictionary:
		difficulty = clampi(int(prefs.get("level", 1)), 0, 2)
	_build_ui()
	engine.reset(difficulty)
	_music("lively")

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	var bg := HomeKit.backdrop()
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	var top := MarginContainer.new()
	top.add_theme_constant_override("margin_top", 20)
	top.add_theme_constant_override("margin_left", 16)
	top.add_theme_constant_override("margin_right", 16)
	root.add_child(top)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	top.add_child(bar)
	var hub_btn := Button.new()
	# (until 2026-12-24: hub_btn.text = "⏸", a boxed tile; now two drawn bars, §19f)
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		hub_btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	hub_btn.draw.connect(_draw_pause.bind(hub_btn))
	hub_btn.custom_minimum_size = Vector2(76, 64)
	hub_btn.add_theme_font_size_override("font_size", 30)
	hub_btn.pressed.connect(_on_pause_home)
	bar.add_child(hub_btn)
	var title := Label.new()
	title.text = tr("🏓 Paddle Ball")
	title.add_theme_font_size_override("font_size", 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(title)
	var restart_btn := Button.new()
	restart_btn.text = "↺"
	restart_btn.custom_minimum_size = Vector2(76, 64)
	restart_btn.add_theme_font_size_override("font_size", 30)
	HomeKit.bare_button(restart_btn, HomeKit.CYAN)
	restart_btn.pressed.connect(_start)
	bar.add_child(restart_btn)

	var bm := MarginContainer.new()
	bm.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bm.add_theme_constant_override("margin_left", 12)
	bm.add_theme_constant_override("margin_right", 12)
	bm.add_theme_constant_override("margin_bottom", 24)
	root.add_child(bm)
	board = Control.new()
	board.mouse_filter = Control.MOUSE_FILTER_STOP
	board.draw.connect(_draw_board)
	board.gui_input.connect(_on_board_input)
	bm.add_child(board)

	start_dialog = UI.build_dialog(tr("🏓 Paddle Ball"), [
		{"text": tr("Start"), "action": _start},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	var box: Node = start_dialog.get_meta("message_label").get_parent()
	level_btn = Button.new()
	level_btn.custom_minimum_size = Vector2(320, 64)
	level_btn.add_theme_font_size_override("font_size", 26)
	level_btn.pressed.connect(_cycle_level)
	box.add_child(level_btn)
	box.move_child(level_btn, 2)
	add_child(start_dialog)
	end_dialog = UI.build_dialog("", [
		{"text": tr("Play Again"), "action": _start},
		{"text": tr("🏠 Home"), "action": _go_home},
	], true)
	add_child(end_dialog)
	_bare_dialog()
	pause_dialog = UI.build_dialog(tr("Paused"), [
		{"text": tr("Resume"), "action": _resume},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	])
	add_child(pause_dialog)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(preload("res://scripts/games/paddle_ball/paddle_ball_help.gd"))
	_build_home()
	if info:
		add_child(info)
	add_child(SettingsDrawer.new())

func _cycle_level() -> void:
	difficulty = (difficulty + 1) % 3
	_update_level()

func _update_level() -> void:
	level_btn.text = tr("Computer: %s") % [tr("Easy"), tr("Medium"), tr("Hard")][difficulty]

func _show_start() -> void:
	running = false
	end_dialog.visible = false
	_update_level()
	start_dialog.get_meta("message_label").text = tr("Slide your finger to move. First to 7 points wins!")
	start_dialog.visible = true

func _start() -> void:
	result_recorded = false
	end_dialog.visible = false
	engine.reset(difficulty)
	SaveUtil.delete(SAVE_PATH)
	_clear_fx()
	running = true

func _resume() -> void:
	running = true

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_node_ready() and running and home:
			home.pause()

func _process(delta: float) -> void:
	if not running:
		return
	_fx_step(minf(delta, 0.05))
	var pre := [engine.vel, engine.scores[0], engine.scores[1]]
	engine.step(min(delta, 0.05))
	if engine.scores[0] > pre[1]:
		_sfx("pickup")
		_fx_point(0)
	elif engine.scores[1] > pre[2]:
		_sfx("buzzer")
		_fx_point(1)
	elif signf(engine.vel.y) != signf(pre[0].y):
		_sfx("hit")
		_fx_hit(1 if engine.vel.y > 0.0 else 0)
	elif signf(engine.vel.x) != signf(pre[0].x):
		_sfx("tick")
	if engine.winner() != -1:
		running = false
		SaveUtil.delete(SAVE_PATH)
		end_dialog.get_meta("message_label").text = (tr("You win!") if engine.winner() == 0 else tr("You lose!")) + \
			"\n%d – %d" % [engine.scores[0], engine.scores[1]] + _record_result("win" if engine.winner() == 0 else "loss")
		end_dialog.visible = true
	board.queue_redraw()

func _scale() -> float:
	return min(board.size.x / PBEngine.FIELD.x, board.size.y / PBEngine.FIELD.y)

func _origin() -> Vector2:
	return (board.size - PBEngine.FIELD * _scale()) / 2.0

func _draw_board() -> void:
	var s := _scale()
	var o := _origin()
	var f := PBEngine.FIELD * s
	board.draw_rect(Rect2(o, f), Color(0.03, 0.04, 0.1))
	HomeKit.glow_rect(board, Rect2(o, f), HomeKit.BLUE, 2.0)
	# centre line
	var x := 0.0
	while x < f.x:
		board.draw_line(o + Vector2(x, f.y / 2.0), o + Vector2(minf(x + 16, f.x), f.y / 2.0), Color(HomeKit.PURPLE, 0.6), 3)
		x += 32
	var font: Font = ThemeDB.fallback_font
	board.draw_string(font, o + Vector2(0, f.y / 2.0 - 30), str(engine.scores[1]), HORIZONTAL_ALIGNMENT_CENTER, f.x, 64, Color(1, 1, 1, 0.3).lerp(HomeKit.PINK, point_t[1]))
	board.draw_string(font, o + Vector2(0, f.y / 2.0 + 80), str(engine.scores[0]), HORIZONTAL_ALIGNMENT_CENTER, f.x, 64, Color(1, 1, 1, 0.3).lerp(HomeKit.CYAN, point_t[0]))
	var pw := PBEngine.PADDLE * s
	var cpu := Rect2(o + Vector2(engine.cpu_x * s - pw.x / 2.0, 60.0 * s), pw)
	var me := Rect2(o + Vector2(engine.player_x * s - pw.x / 2.0, (PBEngine.FIELD.y - 60.0) * s), pw)
	for i in trail.size():   # the ball's tail (looks only)
		var a := float(i + 1) / (trail.size() + 1)
		board.draw_circle(o + trail[i] * s, PBEngine.BALL_R * s * (0.25 + 0.6 * a), Color(HomeKit.CYAN if engine.vel.y < 0.0 else HomeKit.PINK, 0.3 * a))
	for pair in [[cpu, HomeKit.PINK, hit_t[1]], [me, HomeKit.CYAN, hit_t[0]]]:
		HomeKit.glow_rect(board, pair[0], pair[1].lerp(Color.WHITE, pair[2] * 0.7), 2.5, 0.45 + 0.5 * pair[2])
	for sp in sparks:
		board.draw_line(o + sp[0] * s, o + (sp[0] - sp[1] * 0.03) * s, Color(sp[3], clampf(sp[2] * 3.0, 0.0, 1.0)), 2.5)
	HomeKit.glow_circle(board, o + engine.ball * s, PBEngine.BALL_R * s, Color.WHITE, 2.0, 0.9)

func _on_board_input(event: InputEvent) -> void:
	if event is InputEventMouseButton or event is InputEventMouseMotion:
		if event is InputEventMouseMotion or event.pressed:
			engine.set_player_x((event.position.x - _origin().x) / _scale())


## Records this game's result in the stats once (end checks can run again
## after a game is over) and returns the recap line for the end screen.
func _record_result(outcome: String) -> String:
	if not info:
		return ""
	if not result_recorded:
		result_recorded = true
		info.result(outcome)
	return "\n" + info.summary()

## Two drawn bars for Pause (no box, §19f).
func _draw_pause(b: Button) -> void:
	var c := b.size * 0.5
	for dx in [-11.0, 5.0]:
		b.draw_rect(Rect2(c.x + dx, c.y - 14.0, 6.0, 28.0), Color(0.8, 0.95, 1.0))

## Result card (§19f): only the first button keeps its box; the rest, and anything the app adds later, is bare text.
func _bare_dialog() -> void:
	_bare_dialog_buttons()
	end_dialog.get_meta("message_label").get_parent().child_entered_tree.connect(_on_dialog_child)

func _on_dialog_child(_c: Node) -> void:
	_bare_dialog_buttons.call_deferred()

func _bare_dialog_buttons() -> void:
	var first := true
	for c in end_dialog.get_meta("message_label").get_parent().get_children():
		if c is Button:
			if not first and not c.has_meta("pb_bare"):
				c.set_meta("pb_bare", true)
				HomeKit.bare_button(c, Color(0.8, 0.95, 1.0))
			first = false

# ---------- looks only: the ball's tail, paddle flash, sparks ----------

var trail: Array = []            # the last ball positions (field units), oldest first
var hit_t: Array = [0.0, 0.0]    # [you, computer] paddle flash, 1 -> 0
var point_t: Array = [0.0, 0.0]  # [you, computer] score flash, 1 -> 0
var sparks: Array = []           # [position, velocity, seconds left, colour]
var calm := false                # ✨ Effects: Reduced -> no tail, no sparks

func _clear_fx() -> void:
	trail.clear()
	sparks.clear()
	hit_t = [0.0, 0.0]
	point_t = [0.0, 0.0]
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://fx.json")) if FileAccess.file_exists("user://fx.json") else null
	calm = d is Dictionary and bool(d.get("reduce", false))

func _fx_step(delta: float) -> void:
	for i in 2:
		hit_t[i] = maxf(0.0, hit_t[i] - delta * 5.0)
		point_t[i] = maxf(0.0, point_t[i] - delta * 1.2)
	for sp in sparks:
		sp[0] += sp[1] * delta
		sp[2] -= delta
	sparks = sparks.filter(func(sp): return sp[2] > 0.0)
	if calm:
		return
	if engine.serve_wait > 0.0:
		trail.clear()
	else:
		trail.append(engine.ball)
		if trail.size() > 9:
			trail.pop_front()

func _fx_hit(who: int) -> void:
	hit_t[who] = 1.0
	_burst(engine.ball, HomeKit.CYAN if who == 0 else HomeKit.PINK, 8, 260.0)

func _fx_point(who: int) -> void:
	point_t[who] = 1.0
	if not trail.is_empty():
		_burst(trail[-1].clamp(Vector2.ZERO, PBEngine.FIELD), HomeKit.CYAN if who == 0 else HomeKit.PINK, 18, 420.0)
	trail.clear()

func _burst(at: Vector2, col: Color, n: int, speed: float) -> void:
	if calm:
		return
	for i in n:
		sparks.append([at, Vector2.from_angle(randf() * TAU) * speed * randf_range(0.4, 1.0), randf_range(0.2, 0.45), col])

# ---------- save / resume (§6) ----------

## The kit calls this when a match is left (Home, the app put away).
func _save_game() -> void:
	if not running or engine.winner() != -1:
		return
	SaveUtil.write(SAVE_PATH, {"level": difficulty, "scores": engine.scores, "ball": [engine.ball.x, engine.ball.y],
		"vel": [engine.vel.x, engine.vel.y], "me": engine.player_x, "cpu": engine.cpu_x, "serve_to": engine.serve_to})

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	var sc: Array = d.get("scores", []) if d is Dictionary else []
	return "%d – %d" % [int(sc[0]), int(sc[1])] if sc.size() == 2 else ""

## The match as it was left; the ball waits a moment, as on a serve, so the finger can find the paddle.
func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	var sc: Array = d.get("scores", []) if d is Dictionary else []
	var b: Array = d.get("ball", []) if d is Dictionary else []
	var v: Array = d.get("vel", []) if d is Dictionary else []
	if sc.size() != 2 or b.size() != 2 or v.size() != 2 or Vector2(v[0], v[1]).length() < 1.0:
		_start()
		return
	difficulty = clampi(int(d.get("level", difficulty)), 0, 2)
	_start()
	engine.scores = [int(sc[0]), int(sc[1])]
	engine.ball = Vector2(b[0], b[1])
	engine.vel = Vector2(v[0], v[1])
	engine.set_player_x(float(d.get("me", 300.0)))
	engine.cpu_x = float(d.get("cpu", 300.0))
	engine.serve_to = int(d.get("serve_to", 0))
	engine.serve_wait = 0.9
	_save_game()   # _start() removed the file: a kill right now must not lose the match
	board.queue_redraw()

# ---------- box-count / screenshot hooks (tools/box_steps.json) ----------

func review_play() -> void:
	home.play_now(_start_level.bind(1))
	engine.scores = [3, 2]
	engine.serve_wait = 0.0
	engine.vel = Vector2(160, -500)

func review_over() -> void:
	if not running:
		_start()
	engine.scores = [6, 4]
	engine.ball = Vector2(300, -PBEngine.BALL_R + 1.0)
	engine.vel = Vector2(0, -900)
	engine.serve_wait = 0.0

# ---------- Home screen (home_kit.gd) ----------

const TITLE_FOR_HOME := preload("res://scripts/games/paddle_ball/paddle_ball_help.gd").TITLE

func _build_home() -> void:
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S7 Diegetic Cinema; colours complementary cyan/coral.
		# [Dec-2026 audit] now Rail: Snake (same category) also used Cinema, Brick Breaker uses Marquee, and on a PC window the
		# Cinema title ran into the drawn court.
		# "landing": "cinema",
		# Carousel standard since 2026-12-24 (paddle_ball_carousel.gd). Was "landing": "rail", "landing_style": MenuStyles.
		"landing": "carousel",
		"landing_style": Carousel,
		"card_look": Callable(Carousel, "card_look"),
		"pause_look": Callable(Carousel, "pause_look"),
		"thread": Callable(Carousel, "thread"),
		"records": true,       # one 🏆 Records screen (leaderboard, achievements, stats)
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"title_font": "res://games/paddle_ball/title.ttf",
		"title_colors": [Color("3ee0ff"), Color("ff6a4d")],
		"landing_colors": [Color("03060c"), Color("0a1a2a")],
		"menu_color": Color("3ee0ff"),
		"retro": true,
		"help": preload("res://scripts/games/paddle_ball/paddle_ball_help.gd"),
		"info": info,
		"play_look": "neon", "play_color": Color("3cd2ff"),  # STANDARDS §9.8a
		"accent": HomeKit.PINK,
		"subtitle": "First to 7 points. Slide to move your paddle.",
		"logo": _draw_home_logo,
		"solo_heading": "vs Computer",
		"modes": [
			{"text": "🙂 Easy", "row": "cpu", "color": HomeKit.LIME, "action": _start_level.bind(0)},
			{"text": "😐 Medium", "row": "cpu", "color": HomeKit.CYAN, "action": _start_level.bind(1)},
			{"text": "😈 Hard", "row": "cpu", "color": HomeKit.PINK, "action": _start_level.bind(2)},
		],
		"restart": _start,
		# (until 2026-12-24: "helps": [{"text": "⏪ Take back a point", "how": "Takes one point away from the computer.", "action": _help_point}])
		# No help in a match against an opponent (money model, owner 2026-12-23; hub.py NO_HELPS).
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"board": "Wins",
		"board_note": "Matches won against the computer, at any level.",
	})
	add_child(home)

func _on_pause_home() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _draw_home_logo(c: Control) -> void:
	var h := minf(c.size.y, 180.0)
	var w := h * 1.2
	var o := Vector2((c.size.x - w) / 2.0, (c.size.y - h) / 2.0)
	HomeKit.glow_rect(c, Rect2(o, Vector2(w, h)), HomeKit.BLUE, 2.0, 0.04)
	for i in 7:
		c.draw_line(o + Vector2(w * (i + 0.25) / 7.0, h / 2.0), o + Vector2(w * (i + 0.65) / 7.0, h / 2.0), Color(HomeKit.BLUE, 0.6), 2.0)
	HomeKit.glow_rect(c, Rect2(o + Vector2(w * 0.38, h * 0.06), Vector2(w * 0.24, h * 0.05)), HomeKit.PINK, 2.0, 0.5)
	HomeKit.glow_rect(c, Rect2(o + Vector2(w * 0.28, h * 0.89), Vector2(w * 0.24, h * 0.05)), HomeKit.CYAN, 2.0, 0.5)
	HomeKit.glow_circle(c, o + Vector2(w * 0.6, h * 0.36), h * 0.04, Color.WHITE, 2.0, 0.9)

func _start_level(level: int) -> void:
	difficulty = level
	SaveUtil.write(PREFS_PATH, {"level": level})
	_start()

func _sfx(sound: String) -> void:
	if LIB_SOUNDS.has(sound):
		SoundLib.play(self, LIB_SOUNDS[sound], -4.0)
		return
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

## The hub's shared music library (Music autoload, apps from v0.33; older ones play no music).
func _music(style: String) -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play(style, self, 0, 1.5)

# ---------- helps (STANDARDS §17) ----------

# Not used since 2026-12-24 (see _build_home).

## ⏪ help: the computer loses a point.
func _help_point() -> bool:
	if not running or engine.scores[1] <= 0:
		return false
	engine.scores[1] -= 1
	_sfx("powerup")
	return true
