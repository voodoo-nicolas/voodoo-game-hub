extends Control

## Maze Paint: swipe to roll the paint ball; it rolls until a wall and paints
## every tile on the way. Paint the whole maze. Own design (2026-11-30).
## Landing menu style: S2 Center Ring ("ring", docs/MENU_STYLES.md): a round ball
## game suits the ring; the last two new games used other styles.

const MpEngine = preload("res://scripts/games/maze_paint/maze_paint_engine.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const MenuStyles = preload("res://scripts/games/maze_paint/menu_styles.gd")
const HomeKit = preload("res://scripts/games/maze_paint/home_kit.gd")
const Extras = preload("res://scripts/games/maze_paint/game_extras.gd")
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/maze_paint/maze_paint_help.gd")
const SAVE_PATH := "user://maze_paint_save.json"
const PROGRESS_PATH := "user://maze_paint_progress.json"
## Dec-2026 audit: cloud progress (STANDARDS §18; APK-side, load() guarded) and recorded sounds.
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"
var cloud: Node = null
const SoundLib = preload("res://scripts/games/maze_paint/sound_lib.gd")
const LIB_SOUNDS := {"invalid": "impact/soft_medium"}  # the ball bumps a wall; the roll keeps its made sound
const ROLL_SPEED := 22.0   # tiles per second

var info = null
var helped := false   # a 💡 was used in this one: it sets no records, for anybody
var home
var extras  # Extras: subscriber backgrounds, focus pause, wide layout (game_extras.gd)
var engine
var started := false
var mode := "campaign"      # campaign / daily
var progress := {"level": 1, "stars": {}, "best": {}, "daily": "", "streak": 0}
var skin := "classic"

var anim_from := Vector2.ZERO   # ball tile position being animated
var anim_to := Vector2.ZERO
var anim_t := 1.0
var anim_len := 1.0
var shown_paint := PackedByteArray()   # what is painted on screen (the roll paints as it goes)
var anim_path: Array = []
var swipe_from := Vector2.ZERO
var swiping := false
var queued := Vector2i.ZERO
var clock := 0.0
var won_t := -1.0
var ball_rot := Basis()          # the ball's spin: dots on its skin turn as it rolls
var last_bp := Vector2.ZERO      # ball tile position last frame (to roll by the distance moved)
const BALL_R := 0.34             # ball radius in tiles
const BALL_DOTS := [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, -1, 0)]

var field: Control
var help_btn: Button
var hint_box: MarginContainer
var title_label: Label
var moves_label: Label
var end_dialog: Control

func _ready() -> void:
	preload("res://scripts/games/maze_paint/maze_paint_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = MpEngine.new()
	_load_progress()
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("maze_paint", PROGRESS_PATH, _progress_score, _on_cloud_progress)
		add_child(cloud)
	_build_ui()
	engine.load_level(int(progress.level))
	shown_paint = engine.paint.duplicate()
	_music("calm")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	add_child(HomeKit.backdrop())
	extras = Extras.new(HomeKit)
	add_child(extras)
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 6)
	add_child(root)
	var top := MarginContainer.new()
	top.add_theme_constant_override("margin_top", 24)
	top.add_theme_constant_override("margin_left", 16)
	top.add_theme_constant_override("margin_right", 16)
	root.add_child(top)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	top.add_child(bar)
	var pause_btn := Button.new()
	pause_btn.text = "⏸"
	HomeKit.bare_button(pause_btn, HomeKit.BUTTON)  # STANDARDS §19f: a bare icon, no box
	for _fc in ["font_color", "font_focus_color"]:
		pause_btn.add_theme_color_override(_fc, Color(1, 1, 1, 0.92))
	pause_btn.custom_minimum_size = Vector2(76, 64)
	pause_btn.pressed.connect(_on_pause)
	bar.add_child(pause_btn)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(mid)
	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 34)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(title_label)
	moves_label = Label.new()
	moves_label.add_theme_font_size_override("font_size", 22)
	moves_label.add_theme_color_override("font_color", HomeKit.DIM)
	moves_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(moves_label)
	var undo_btn := Button.new()
	undo_btn.text = "↶"
	HomeKit.bare_button(undo_btn, HomeKit.BUTTON)  # STANDARDS §19f: a bare icon, no box
	for _fc in ["font_color", "font_focus_color"]:
		undo_btn.add_theme_color_override(_fc, Color(1, 1, 1, 0.92))
	undo_btn.tooltip_text = tr("Undo")
	undo_btn.custom_minimum_size = Vector2(76, 64)
	undo_btn.pressed.connect(_undo)
	help_btn = Button.new()   # 💡 in the bar (it was only in the pause menu)
	help_btn.custom_minimum_size = Vector2(64, 64)
	help_btn.add_theme_font_size_override("font_size", 26)
	help_btn.pressed.connect(func(): home.try_help(_help_show))
	bar.add_child(help_btn)
	extras.bare([help_btn], HomeKit.GOLD)
	bar.add_child(undo_btn)

	field = Control.new()
	field.size_flags_vertical = Control.SIZE_EXPAND_FILL
	field.mouse_filter = Control.MOUSE_FILTER_STOP
	field.draw.connect(_draw_field)
	field.gui_input.connect(_on_field_input)
	field.resized.connect(field.queue_redraw)
	root.add_child(field)
	var hint := Label.new()
	hint.text = tr("Swipe to roll. Paint every tile.")
	hint.add_theme_font_size_override("font_size", 22)
	hint.add_theme_color_override("font_color", HomeKit.DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var hm := MarginContainer.new()
	hm.add_theme_constant_override("margin_bottom", 26)
	hm.add_child(hint)
	root.add_child(hm)
	hint_box = hm

	end_dialog = UI.build_dialog("", [
		{"text": tr("Next level"), "action": _next_level},
		{"text": tr("Play again"), "action": _replay},
		{"text": tr("🏠 %s Home") % tr(HELP.TITLE), "action": _go_home},
	], true)
	add_child(end_dialog)

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	home = HomeKit.new({
		"pause": "carousel", "pause_plain": true,  # STANDARDS §19f: pause menu as bare words, no boxes
		"landing": "ring",
		"landing_style": MenuStyles,
		"title_colors": [Color("ff3d7f"), Color("ff8a3d"), Color("ffd23d")],
		"landing_colors": [Color("1a0d1f"), Color("2c1233")],
		"menu_color": Color("ff5c8a"),
		"help": HELP,
		"records": true,
		"daily_helps": true,   # one help every 12 h, subscribers 5 a day
		"options": func(body): extras.options(body),
		"info": info,
		"play_look": "brush", "play_color": Color("ff5c8a"),  # STANDARDS §9.8a
		"accent": Color("ff5c8a"),
		"subtitle": "Swipe, roll, paint every tile.",
		"logo": _draw_home_logo,
		"modes": [
			{"text": "▶  " + tr("Levels"), "action": _start_campaign},
			{"text": tr("📋 Level Select"), "sub": "Replay any level you have reached", "action": _open_level_select, "card": true},
			{"text": "📅  " + tr("Daily maze"), "sub": "A new one every day", "action": _start_daily},
		],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _replay,
		"helps": [{"text": "💡 Show the way", "how": "Starts the maze again and rolls the first three moves of a route that paints it all.", "action": _help_show}],
		"board": "Mazes painted",
		"board_note": "Mazes painted without a hint.",
	})
	add_child(home)
	extras.setup(self, home, {"id": "maze_paint", "in_run": func(): return started and won_t < 0.0, "hide": [field]})
	extras.tidy(end_dialog)
	home.track_help_button(help_btn, "💡")
	extras.fitted.connect(_on_fit)
	if info:
		add_child(info)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.05)
	add_child(drawer)

# ---------- progress ----------

func _load_progress() -> void:
	var d = SaveUtil.read(PROGRESS_PATH)
	if d is Dictionary:
		for k in progress:
			if d.has(k):
				progress[k] = d[k]

func _save_progress() -> void:
	SaveUtil.write(PROGRESS_PATH, progress)
	if cloud:
		cloud.saved()
		cloud.report_completion(clampi(int(progress.level) - 1, 0, MpEngine.MAX_LEVEL), MpEngine.MAX_LEVEL)

## Which copy has more progress: the level reached counts most, then the stars.
func _progress_score(d: Dictionary) -> int:
	var n := int(d.get("level", 1)) * 10
	var st = d.get("stars", {})
	if st is Dictionary:
		for k in st:
			n += int(st[k])
	return n

## The account's copy replaced the file on this device: read it again. A maze being played stays as it is.
func _on_cloud_progress() -> void:
	_load_progress()
	if not started and won_t < 0.0 and not FileAccess.file_exists(SAVE_PATH):
		engine.load_level(int(progress.level))
		shown_paint = engine.paint.duplicate()
		if field:
			field.queue_redraw()

static func _today() -> String:
	return Time.get_date_string_from_system()

# ---------- game flow ----------

func _start_campaign() -> void:
	mode = "campaign"
	_start_level(int(progress.level))

# ---------- level select ----------

func _open_level_select() -> void:
	var parts: Array = home.card(tr("📋 Level Select"))
	var body: VBoxContainer = parts[1]
	var reached := clampi(int(progress.level), 1, MpEngine.MAX_LEVEL)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	body.add_child(grid)
	for n in range(1, reached + 1):
		var b := Button.new()
		var st := int(progress.stars.get(str(n), 0))
		var best := int(progress.best.get(str(n), 0))
		var txt := str(n)
		if st > 0:
			txt += "\n" + "★".repeat(st) + "☆".repeat(3 - st)
		if best > 0:
			txt += "\n" + tr("Moves %d") % best
		b.text = txt
		b.add_theme_font_size_override("font_size", 20)
		b.custom_minimum_size = Vector2(0, 96)
		HomeKit.bare_button(b, HomeKit.BUTTON)  # STANDARDS §19f: bare level numbers with their stars, no grid of boxes
		b.add_theme_color_override("font_color", Color.WHITE if st > 0 else Color(1, 1, 1, 0.75))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_pick_level.bind(n, parts[0]))
		grid.add_child(b)
	home.show_card(parts[0])

func _pick_level(n: int, card: Control) -> void:
	home.close_card(card)
	SaveUtil.delete(SAVE_PATH)
	mode = "campaign"
	home.play_now(_start_level.bind(n))

func _start_daily() -> void:
	mode = "daily"
	SaveUtil.delete(SAVE_PATH)
	var day := _today()
	var seed := hash(day)
	engine.load_seed(Vector2i(9, 13), 26, seed)
	_begin()

func _start_level(lv: int) -> void:
	SaveUtil.delete(SAVE_PATH)
	engine.load_level(lv)
	if info and info.has_method("level_start"):  # Dec-2026 audit, STANDARDS §6b (a maze can't be lost: the count stays 0)
		info.level_start(lv)
	_begin()

func _begin() -> void:
	started = true
	helped = false
	won_t = -1.0
	anim_t = 1.0
	anim_path.clear()
	shown_paint = engine.paint.duplicate()
	end_dialog.visible = false
	_update()
	field.queue_redraw()

func _replay() -> void:
	if mode == "daily":
		_start_daily()
	else:
		_start_level(engine.level)

func _next_level() -> void:
	if mode == "daily":
		mode = "campaign"
	_start_level(int(progress.level))

func _update() -> void:
	if mode == "daily":
		title_label.text = tr("Daily maze")
	else:
		title_label.text = tr("Level %d") % engine.level
	moves_label.text = tr("Moves %d · Par %d") % [engine.moves, engine.par] + "   " + "%d%%" % int(100.0 * engine.painted_count() / maxf(1.0, engine.floor_count()))

func _on_field_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			swipe_from = event.position
			swiping = true
		elif swiping:
			swiping = false
			_swipe(event.position - swipe_from)
	elif event is InputEventMouseMotion and swiping:
		var dv: Vector2 = event.position - swipe_from
		if dv.length() > 40.0:
			swiping = false
			_swipe(dv)

func _swipe(dv: Vector2) -> void:
	if dv.length() < 24.0:
		return
	if absf(dv.x) > absf(dv.y):
		_roll(Vector2i(int(signf(dv.x)), 0))
	else:
		_roll(Vector2i(0, int(signf(dv.y))))

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_LEFT, KEY_A:
			_roll(Vector2i(-1, 0))
		KEY_RIGHT, KEY_D:
			_roll(Vector2i(1, 0))
		KEY_UP, KEY_W:
			_roll(Vector2i(0, -1))
		KEY_DOWN, KEY_S:
			_roll(Vector2i(0, 1))
		KEY_Z, KEY_BACKSPACE:
			_undo()

func _roll(d: Vector2i) -> void:
	if not started or won_t >= 0.0:
		return
	if anim_t < 1.0:
		queued = d   # one roll can wait while the ball is moving
		return
	var from: Vector2i = engine.ball
	var path: Array = engine.roll(d)
	if path.is_empty():
		_sfx("invalid")
		return
	_sfx("slide")
	anim_from = Vector2(from)
	anim_to = Vector2(engine.ball)
	anim_path = path
	anim_len = float(path.size())
	anim_t = 0.0
	last_bp = anim_from
	_update()

func _undo() -> void:
	if not started or won_t >= 0.0 or anim_t < 1.0:
		return
	if engine.undo():
		last_bp = Vector2(engine.ball)
		shown_paint = engine.paint.duplicate()
		_update()
		field.queue_redraw()

func _help_show() -> bool:
	if not started or won_t >= 0.0 or anim_t < 1.0:
		return false
	helped = true
	engine.reset_paint()
	shown_paint = engine.paint.duplicate()
	anim_t = 1.0
	for i in mini(3, engine.solution.size()):
		engine.roll(engine.solution[i])
	shown_paint = engine.paint.duplicate()
	_update()
	last_bp = Vector2(engine.ball)
	field.queue_redraw()
	_check_win()
	return true

func _process(delta: float) -> void:
	clock += delta
	var was_moving := anim_t < 1.0
	if anim_t < 1.0:
		anim_t = minf(1.0, anim_t + delta * ROLL_SPEED / maxf(1.0, anim_len))
		var passed := int(floor(anim_t * anim_len))
		for i in mini(passed, anim_path.size()):
			var c: Vector2i = anim_path[i]
			shown_paint[engine.idx(c)] = 1
		if anim_t >= 1.0:
			shown_paint = engine.paint.duplicate()
			_check_win()
			if queued != Vector2i.ZERO and won_t < 0.0:
				var q := queued
				queued = Vector2i.ZERO
				_roll(q)
	_spin_ball(was_moving)
	if won_t >= 0.0:
		won_t += delta
	field.queue_redraw()

## Turns the ball by the distance it rolled this frame (no slip: angle = distance / radius).
func _spin_ball(was_moving: bool) -> void:
	var bp := anim_from.lerp(anim_to, anim_t) if anim_t < 1.0 else Vector2(engine.ball)
	var dv := bp - last_bp
	last_bp = bp
	if not was_moving or dv.length() < 0.0001 or dv.length() > 3.0:
		return
	# Screen x right, y down, z toward the viewer: the top of the ball moves with it.
	var axis := Vector3(-dv.y, dv.x, 0.0).normalized()
	ball_rot = (Basis(axis, dv.length() / BALL_R) * ball_rot).orthonormalized()

func _check_win() -> void:
	if not engine.all_painted() or won_t >= 0.0:
		return
	won_t = 0.0
	started = false
	SaveUtil.delete(SAVE_PATH)
	if info == null:
		_sfx("win")   # GameInfo plays it with the result
	var st: int = engine.stars()
	var msg := "★".repeat(st) + "☆".repeat(3 - st) + "\n" + tr("Moves %d · Par %d") % [engine.moves, engine.par]
	if helped:   # one rule for everybody: it opens the next maze, no stars and no records
		msg = tr("Moves %d · Par %d") % [engine.moves, engine.par] + "\n" + tr("Solved with a hint: no records.")
		_sfx("win")
		if mode == "campaign" and engine.level >= int(progress.level):
			progress.level = mini(engine.level + 1, MpEngine.MAX_LEVEL)
			_save_progress()
		_end_soon(msg)
		return
	if info:
		info.result("win")
		info.add("Mazes painted")
		info.add("Games played")
		if engine.moves <= engine.par:
			info.add("Par or better")
	if mode == "campaign":
		var key := str(engine.level)
		var best := maxi(int(progress.stars.get(key, 0)), st)
		progress.stars[key] = best
		var bm := int(progress.best.get(key, 0))
		progress.best[key] = engine.moves if bm <= 0 else mini(bm, engine.moves)
		if engine.level >= int(progress.level):
			progress.level = mini(engine.level + 1, MpEngine.MAX_LEVEL)
		if info:
			info.high("Highest level", engine.level)
			var total := 0
			for k in progress.stars:
				total += int(progress.stars[k])
			info.high("Stars", total)
	else:
		var day := _today()
		if str(progress.daily) != day:
			var yday := Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_system()) - 86400)
			progress.streak = int(progress.streak) + 1 if str(progress.daily) == yday else 1
			progress.daily = day
			if info:
				info.add("Daily mazes")
				info.high("Daily streak", int(progress.streak))
		msg += "\n" + tr("Daily streak: %d") % int(progress.streak)
	_save_progress()
	_end_soon(msg)

func _end_soon(msg: String) -> void:
	end_dialog.get_meta("message_label").text = msg
	var t := create_tween()
	t.tween_interval(1.0)
	t.tween_callback(_show_end)

func _show_end() -> void:
	end_dialog.visible = true

# ---------- drawing ----------

func _palette() -> Dictionary:
	if skin == "voodoo":
		return {"bg": Color("0b0712"), "wall": Color("1d1030"), "edge": Color("b04dff"), "floor": Color("23183a"), "paint_a": Color("39ff88"), "paint_b": Color("b04dff"), "ball": Color("f4f0ff")}
	return {"bg": Color("1c1b24"), "wall": Color("2a2833"), "edge": Color("4a4757"), "floor": Color("6f7891"), "paint_a": Color("ff3d7f"), "paint_b": Color("ff9a3d"), "ball": Color("ffffff")}

func _geom() -> Dictionary:
	var s := field.size
	var t := minf((s.x - 32.0) / engine.w, (s.y - 32.0) / engine.h)
	var o := (s - Vector2(engine.w, engine.h) * t) / 2.0
	return {"t": t, "o": o}

func _draw_field() -> void:
	if engine.floor_.is_empty():
		return
	var pal := _palette()
	var g := _geom()
	var t: float = g.t
	var o: Vector2 = g.o
	var board := Rect2(o - Vector2(10, 10), Vector2(engine.w, engine.h) * t + Vector2(20, 20))
	field.draw_rect(board, pal.wall)
	# Floor tiles, painted ones in a diagonal gradient.
	for y in engine.h:
		for x in engine.w:
			var c := Vector2i(x, y)
			if not engine.is_floor(c):
				continue
			var r := Rect2(o + Vector2(x, y) * t, Vector2(t, t)).grow(-1.5)
			if shown_paint.size() > engine.idx(c) and shown_paint[engine.idx(c)] == 1:
				var k := float(x + y) / float(engine.w + engine.h)
				var col: Color = (pal.paint_a as Color).lerp(pal.paint_b, k)
				field.draw_rect(r, col)
				field.draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y * 0.18)), Color(1, 1, 1, 0.14))
			else:
				field.draw_rect(r, pal.floor)
				field.draw_rect(Rect2(r.position + Vector2(0, r.size.y * 0.82), Vector2(r.size.x, r.size.y * 0.18)), Color(0, 0, 0, 0.12))
	# Wall bevels where floor meets wall (one multiline).
	var lines := PackedVector2Array()
	for y in engine.h:
		for x in engine.w:
			if not engine.is_floor(Vector2i(x, y)):
				continue
			var p := o + Vector2(x, y) * t
			if not engine.is_floor(Vector2i(x, y - 1)):
				lines.append_array([p, p + Vector2(t, 0)])
			if not engine.is_floor(Vector2i(x, y + 1)):
				lines.append_array([p + Vector2(0, t), p + Vector2(t, t)])
			if not engine.is_floor(Vector2i(x - 1, y)):
				lines.append_array([p, p + Vector2(0, t)])
			if not engine.is_floor(Vector2i(x + 1, y)):
				lines.append_array([p + Vector2(t, 0), p + Vector2(t, t)])
	if lines.size() > 1:
		field.draw_multiline(lines, pal.edge, 3.0)
	# The ball, with a short smear behind it while rolling.
	var bp := anim_from.lerp(anim_to, anim_t) if anim_t < 1.0 else Vector2(engine.ball)
	var centre := o + (bp + Vector2(0.5, 0.5)) * t
	_draw_ball(centre, t * BALL_R, pal)
	if won_t >= 0.0:
		var a := clampf(won_t * 2.0, 0.0, 1.0)
		HomeKit.glow_text(field, field.size / 2.0, tr("Painted!"), 56, Color(pal.paint_b, a))

## A shaded sphere sitting on the floor: contact shadow, dark rim to lit side,
## coloured dots on its skin that turn with ball_rot, and a fixed shine.
func _draw_ball(c: Vector2, r: float, pal: Dictionary) -> void:
	field.draw_circle(c + Vector2(r * 0.18, r * 0.28), r * 1.0, Color(0, 0, 0, 0.30))
	field.draw_circle(c + Vector2(r * 0.10, r * 0.16), r * 0.85, Color(0, 0, 0, 0.30))
	var base: Color = pal.ball
	var light := Vector2(-0.35, -0.4) * r   # light from the top left
	for i in 5:
		var k := float(i) / 4.0
		field.draw_circle(c + light * k * 0.5, r * (1.0 - k * 0.55), base.darkened(0.45 * (1.0 - k)))
	for i in BALL_DOTS.size():
		var p: Vector3 = ball_rot * (BALL_DOTS[i] as Vector3)
		if p.z <= 0.05:
			continue   # on the far side
		var col: Color = (pal.paint_a as Color) if i % 2 == 0 else (pal.paint_b as Color)
		col = col.darkened(0.35 * (1.0 - p.z))
		field.draw_circle(c + Vector2(p.x, p.y) * r * 0.78, r * 0.26 * (0.45 + 0.55 * p.z), col)
	field.draw_circle(c + light * 0.55, r * 0.2, Color(1, 1, 1, 0.75))
	field.draw_circle(c + light * 0.75, r * 0.08, Color(1, 1, 1, 0.95))

func _draw_home_logo(c: Control) -> void:
	var s := minf(c.size.x, c.size.y) / 6.0
	var o := c.size / 2.0 - Vector2(2.5, 2.0) * s
	var shape := [[0, 0], [1, 0], [2, 0], [2, 1], [2, 2], [3, 2], [4, 2], [4, 3], [0, 1], [0, 2], [0, 3], [1, 3]]
	for i in shape.size():
		var r := Rect2(o + Vector2(shape[i][0], shape[i][1]) * s, Vector2(s, s)).grow(-2)
		var col := Color("ff3d7f").lerp(Color("ffd23d"), float(i) / shape.size()) if i < 9 else Color("6f7891")
		c.draw_rect(r, col)
	c.draw_circle(o + Vector2(4.5, 3.5) * s, s * 0.35, Color.WHITE)

# ---------- pause / save / skins ----------

func _on_pause() -> void:
	_save_game()
	home.pause()

func _go_home() -> void:
	home.go_home()

func _save_game() -> void:
	if not started or won_t >= 0.0:
		return
	SaveUtil.write(SAVE_PATH, {"mode": mode, "engine": engine.to_dict(), "helped": helped})

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary:
		return ""
	return tr("Daily maze") if str(d.get("mode", "")) == "daily" else tr("Level %d") % int(d.get("engine", {}).get("level", 1))

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary or not d.has("engine"):
		_start_campaign()
		return
	mode = str(d.get("mode", "campaign"))
	engine.from_dict(d.engine)
	_begin()
	helped = bool(d.get("helped", false))

func _set_skin(name_: String) -> void:
	extras.set_dark(name_ == "voodoo")
	skin = name_
	if field:
		field.queue_redraw()

func _current_skin() -> String:
	return skin

func _sfx(n: String) -> void:
	if LIB_SOUNDS.has(n):
		SoundLib.play(self, LIB_SOUNDS[n], -6.0)
		return
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(n)

func _music(mood: String) -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play(mood, self, 0, 1.5)

## Sizes for this window (game_extras.gd).
func _on_fit(_wide: bool, low: bool) -> void:
	hint_box.visible = not low
	field.queue_redraw()

# ---------- box-count hooks (tools/box_steps.json) ----------

func review_records() -> void:
	home.show_records()

func review_options() -> void:
	home._show_options()

func review_play() -> void:
	home.play_now(_start_campaign)

func review_pause() -> void:
	home.pause()

func review_result() -> void:
	_start_level(1)
	_solve_all()

## Tests: the whole solution at once.
func _solve_all() -> void:
	engine.reset_paint()
	for d in engine.solution:
		engine.roll(d)
	shown_paint = engine.paint.duplicate()
	_check_win()
