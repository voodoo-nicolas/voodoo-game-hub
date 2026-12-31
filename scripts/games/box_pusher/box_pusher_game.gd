extends Control

## Box Pusher -- swipe on the board (or use the arrows) to walk; push every
## box onto a goal. Levels unlock one after another; progress is saved.

## Landing menu style: S6 Stone Slabs (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/box_pusher/menu_styles.gd")
const BoxEngine = preload("res://scripts/games/box_pusher/box_pusher_engine.gd")
const HomeKit = preload("res://scripts/games/box_pusher/home_kit.gd")
const Extras = preload("res://scripts/games/box_pusher/game_extras.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const UI = preload("res://scripts/common/ui.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it,
## and the game must still run there (without the ? button).
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"

const SAVE_PATH := "user://box_pusher.json"
const SoundLib = preload("res://scripts/games/box_pusher/sound_lib.gd")
## Recorded sounds from the shared library (docs/claude/sfx-library.md); others fall back to Sfx.
const LIB_SOUNDS := {"slide": "impact/wood_medium", "solved": "reward/accomplished"}
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"
var cloud: Node = null  # CloudSave (STANDARDS §18): the unlocked level follows the account
const COLOR_WALL := Color(0.45, 0.25, 0.85)
const COLOR_FLOOR := Color(0.05, 0.07, 0.14)
const COLOR_GOAL := Color("ff2bd6")
const COLOR_BOX := Color("ffae2b")
const COLOR_BOX_DONE := Color("7dff3a")
const COLOR_PLAYER := Color("29e6ff")
## Which way the player last moved (the eyes look that way).
var facing := Vector2.ZERO

var info = null  # GameInfo; null on apps without it, so guard every use
var help_btn: Button
var home  # HomeKit: Home screen + pause menu
var extras  # Extras: subscriber backgrounds, focus pause, wide layout (game_extras.gd)
var engine: BoxEngine
var board: Control
var level_label: Label
var level_box: HBoxContainer
var control_box: MarginContainer
var stats_label: Label
var prev_btn: Button
var dpad: GridContainer
var next_btn: Button
var win_dialog: ColorRect
var level: int = 1
var unlocked: int = 1
var run_moves := ""   # the steps of the saved level (0-3 = up, right, down, left)
var swipe_start := Vector2.ZERO
var swiping := false

func _ready() -> void:
	preload("res://scripts/games/box_pusher/box_pusher_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = BoxEngine.new()
	var data = SaveUtil.read(SAVE_PATH)
	if data != null:
		unlocked = max(1, int(data.get("unlocked", 1)))
		level = clampi(int(data.get("level", unlocked)), 1, unlocked)
	_build_ui()
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("box_pusher", SAVE_PATH, _progress_score, _on_cloud_progress)
		add_child(cloud)
	_play_music()
	var moves := str(data.get("moves", "")) if data != null else ""   # a level left half done (2026-12-25; it used to start again)
	_load_level(level)
	for c in moves:
		engine.move(BoxEngine.DIRS[clampi(int(c), 0, 3)])
	run_moves = moves
	_write()
	_refresh()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	bg = HomeKit.backdrop()
	add_child(bg)
	extras = Extras.new(HomeKit)
	add_child(extras)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 12)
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
	hub_btn.text = "⏸"
	hub_btn.custom_minimum_size = Vector2(76, 64)
	hub_btn.add_theme_font_size_override("font_size", 30)
	hub_btn.pressed.connect(_on_pause_home)
	extras.bare([hub_btn])   # §19f: no boxes
	bar.add_child(hub_btn)
	var title := Label.new()
	title.text = tr("📦 Box Pusher")
	title.add_theme_font_size_override("font_size", 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(title)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	help_btn = Button.new()   # 💡 in the bar (it was only in the pause menu)
	help_btn.custom_minimum_size = Vector2(64, 64)
	help_btn.add_theme_font_size_override("font_size", 26)
	help_btn.pressed.connect(func(): home.try_help(_help_skip))
	bar.add_child(help_btn)
	extras.bare([help_btn], HomeKit.GOLD)
	var restart_btn := Button.new()
	restart_btn.text = "↺"
	restart_btn.custom_minimum_size = Vector2(76, 64)
	restart_btn.add_theme_font_size_override("font_size", 30)
	restart_btn.add_theme_font_size_override("font_size", 26)
	restart_btn.pressed.connect(_on_restart)
	extras.bare([restart_btn])
	bar.add_child(restart_btn)

	var level_row := HBoxContainer.new()
	level_row.alignment = BoxContainer.ALIGNMENT_CENTER
	level_row.add_theme_constant_override("separation", 20)
	root.add_child(level_row)
	prev_btn = Button.new()
	prev_btn.text = "◀"
	prev_btn.custom_minimum_size = Vector2(70, 56)
	prev_btn.add_theme_font_size_override("font_size", 28)
	prev_btn.pressed.connect(_change_level.bind(-1))
	extras.bare([prev_btn])
	level_row.add_child(prev_btn)
	level_label = Label.new()
	level_label.add_theme_font_size_override("font_size", 30)
	level_row.add_child(level_label)
	next_btn = Button.new()
	next_btn.text = "▶"
	next_btn.custom_minimum_size = Vector2(70, 56)
	next_btn.add_theme_font_size_override("font_size", 28)
	next_btn.pressed.connect(_change_level.bind(1))
	extras.bare([next_btn])
	level_row.add_child(next_btn)
	level_box = level_row

	stats_label = Label.new()
	stats_label.add_theme_font_size_override("font_size", 24)
	stats_label.add_theme_color_override("font_color", Color(0.7, 0.7, 0.78))
	stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(stats_label)

	board = Control.new()
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.mouse_filter = Control.MOUSE_FILTER_STOP
	board.draw.connect(_draw_board)
	board.gui_input.connect(_on_board_input)
	board.resized.connect(board.queue_redraw)
	root.add_child(board)

	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 24)
	var cm := MarginContainer.new()
	cm.add_theme_constant_override("margin_bottom", 30)
	cm.add_theme_constant_override("margin_left", 24)   # [2026-11-23] controller layout: d-pad left, undo right
	cm.add_theme_constant_override("margin_right", 24)
	cm.add_child(controls)
	root.add_child(cm)
	var undo_btn := Button.new()
	undo_btn.text = tr("↶ Undo")
	undo_btn.custom_minimum_size = Vector2(150, 64) if get_viewport_rect().size.x > get_viewport_rect().size.y * 1.1 else Vector2(170, 80)
	undo_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	undo_btn.add_theme_font_size_override("font_size", 26)
	undo_btn.pressed.connect(_on_undo)
	controls.add_child(_build_dpad())
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(spacer)
	extras.bare([undo_btn])
	controls.add_child(undo_btn)
	control_box = cm

	win_dialog = UI.build_dialog(tr("Level Complete!"), [
		{"text": tr("Next Level"), "action": _change_level.bind(1)},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	add_child(win_dialog)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(preload("res://scripts/games/box_pusher/box_pusher_help.gd"))
	_build_home()
	if info:
		add_child(info)
		info.high("Highest level unlocked", unlocked)
	add_child(SettingsDrawer.new())

func _build_dpad() -> Control:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.set_meta("game_pieces", true)
	dpad = grid
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	var wide := get_viewport_rect().size.x > get_viewport_rect().size.y * 1.1
	var bs := Vector2(60, 52) if wide else Vector2(76, 70)
	var arrows := {1: ["▲", 0], 3: ["◀", 3], 5: ["▶", 1], 7: ["▼", 2]}
	for i in 9:
		if arrows.has(i):
			var b := Button.new()
			b.text = arrows[i][0]
			b.custom_minimum_size = bs
			b.add_theme_font_size_override("font_size", 30)
			b.focus_mode = Control.FOCUS_NONE
			b.pressed.connect(_on_move.bind(arrows[i][1]))
			grid.add_child(b)
		else:
			var gap := Control.new()
			gap.custom_minimum_size = bs
			grid.add_child(gap)
	return grid

func _write() -> void:
	SaveUtil.write(SAVE_PATH, {"unlocked": unlocked, "level": level, "moves": run_moves})

## Called by the kit on the way home, and when the app is closed: the steps taken so far.
func _save_game() -> void:
	run_moves = ""
	if not engine.is_solved():
		for i in engine.history.size():
			var to: Vector2i = engine.history[i + 1][0] if i + 1 < engine.history.size() else engine.player
			run_moves += str(BoxEngine.DIRS.find(to - engine.history[i][0]))
	_write()

func _notification(what: int) -> void:
	if (what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED) and is_node_ready():
		_save_game()

func _unhandled_key_input(event: InputEvent) -> void:   # arrows on a computer
	if event is InputEventKey and event.pressed and not home.visible:
		var k: int = [KEY_UP, KEY_RIGHT, KEY_DOWN, KEY_LEFT].find(event.keycode)
		if k >= 0:
			_on_move(k)

func _load_level(n: int) -> void:
	level = n
	engine.load_level(level)
	win_dialog.visible = false
	run_moves = ""
	_write()
	_refresh()

func _change_level(delta: int) -> void:
	var n := clampi(level + delta, 1, unlocked)
	if n != level:
		_load_level(n)

func _on_solved() -> void:
	if level == unlocked:
		unlocked += 1
	run_moves = ""
	_write()
	if cloud and is_instance_valid(cloud) and cloud.is_inside_tree():
		cloud.saved()
	_sfx("solved")
	_refresh()
	win_dialog.get_meta("message_label").text = tr("%d moves, %d pushes") % [engine.moves, engine.pushes]
	if info:
		info.add("Levels solved")
		info.celebrate("Solved!")
		info.high("Highest level unlocked", unlocked)
	win_dialog.visible = true

func _on_restart() -> void:
	engine.restart()
	win_dialog.visible = false
	_refresh()

func _on_undo() -> void:
	engine.undo()
	_refresh()

func _on_move(dir_index: int) -> void:
	if win_dialog.visible:
		return
	facing = Vector2(BoxEngine.DIRS[dir_index])
	var pushes_before: int = engine.pushes
	if engine.move(BoxEngine.DIRS[dir_index]):
		if engine.pushes > pushes_before: _sfx("slide")
		_refresh()
		if engine.is_solved():
			_on_solved()

func _refresh() -> void:
	level_label.text = tr("Level %d") % level
	stats_label.text = tr("Moves: %d   Pushes: %d") % [engine.moves, engine.pushes]
	prev_btn.disabled = level <= 1
	next_btn.disabled = level >= unlocked
	board.queue_redraw()

# ---------- drawing & input ----------

func _cell_size() -> float:
	return floor(min((board.size.x - 24.0) / engine.w, (board.size.y - 8.0) / engine.h))

func _origin() -> Vector2:
	var cs := _cell_size()
	return Vector2((board.size.x - cs * engine.w) / 2.0, (board.size.y - cs * engine.h) / 2.0)

## Keeps the goal rings pulsing.
func _process(_delta: float) -> void:
	if board and not _is_classic() and not engine.goals.is_empty():   # only the neon look moves
		board.queue_redraw()

## Look (STANDARDS §9): "classic" = a warehouse floor with wooden crates (default); "voodoo" = the neon
## board. Set by the kit (Options → Look).
var skin: String = "classic"
var bg: ColorRect

func _set_skin(name: String) -> void:
	extras.set_dark(name == "voodoo")
	skin = "voodoo" if name == "voodoo" else "classic"
	if bg:
		bg.color = HomeKit.CLASSIC.table if skin == "classic" else HomeKit.BG
		if bg.get_child_count() > 0:
			bg.get_child(0).visible = skin != "classic"
	if board:
		board.queue_redraw()

func _is_classic() -> bool:
	return skin == "classic"

func _draw_board() -> void:
	if _is_classic():
		_draw_board_classic()
		return
	var cs := _cell_size()
	var o := _origin()
	var t := Time.get_ticks_msec() / 1000.0
	# Floor: dark tiles with a faint grid.
	for y in engine.h:
		for x in engine.w:
			var p := Vector2i(x, y)
			if engine.is_floor(p):
				var rect := Rect2(o + Vector2(x, y) * cs, Vector2(cs, cs))
				board.draw_rect(rect, COLOR_FLOOR)
				board.draw_rect(rect, Color(HomeKit.BLUE, 0.08), false, 1.0)
	# Walls: one continuous neon tube along every wall edge that faces the
	# floor (ART_STYLE rule 2), with a dim fill inside the wall cells.
	var wall_w := maxf(2.0, cs * 0.06)
	for y in engine.h:
		for x in engine.w:
			var p := Vector2i(x, y)
			if not engine.walls.has(p):
				continue
			var rect := Rect2(o + Vector2(x, y) * cs, Vector2(cs, cs))
			var touches := false
			for d in BoxEngine.DIRS:
				if engine.is_floor(p + d):
					touches = true
			if not touches:
				continue
			for d in BoxEngine.DIRS:
				if not engine.is_floor(p + d):
					continue
				var a: Vector2
				var b: Vector2
				if d == Vector2i(0, -1):
					a = rect.position
					b = rect.position + Vector2(cs, 0)
				elif d == Vector2i(0, 1):
					a = rect.position + Vector2(0, cs)
					b = rect.end
				elif d == Vector2i(-1, 0):
					a = rect.position
					b = rect.position + Vector2(0, cs)
				else:
					a = rect.position + Vector2(cs, 0)
					b = rect.end
				HomeKit.glow_line(board, a, b, COLOR_WALL.lightened(0.15), wall_w)
	# Goals: pulsing rings.
	for g in engine.goals:
		if engine.boxes.has(g):
			continue
		var gc := o + (Vector2(g) + Vector2(0.5, 0.5)) * cs
		var pulse := 0.8 + 0.2 * sin(t * 4.0 + g.x + g.y)
		HomeKit.glow_circle(board, gc, cs * 0.2 * pulse, COLOR_GOAL, maxf(1.5, cs * 0.04), 0.25)
		board.draw_circle(gc, cs * 0.05, Color(1, 1, 1, 0.8))
	# Crates: a neon outline with cross bracing; lime with a tick on a goal.
	for bx in engine.boxes:
		var done: bool = engine.goals.has(bx)
		var col := COLOR_BOX_DONE if done else COLOR_BOX
		var r := Rect2(o + Vector2(bx) * cs, Vector2(cs, cs)).grow(-cs * 0.1)
		board.draw_rect(r, Color(col, 0.14))
		var w := maxf(2.0, cs * 0.05)
		HomeKit.glow_rect(board, r, col, w)
		var inner := r.grow(-cs * 0.1)
		if done:
			var ck := PackedVector2Array([inner.position + Vector2(inner.size.x * 0.18, inner.size.y * 0.55),
				inner.position + Vector2(inner.size.x * 0.42, inner.size.y * 0.78), inner.position + Vector2(inner.size.x * 0.85, inner.size.y * 0.25)])
			HomeKit.glow_polyline(board, ck, Color.WHITE.lerp(col, 0.3), w)
		else:
			board.draw_line(inner.position, inner.end, Color(col, 0.55), w * 0.6, true)
			board.draw_line(inner.position + Vector2(inner.size.x, 0), inner.position + Vector2(0, inner.size.y), Color(col, 0.55), w * 0.6, true)
	# The player: a glowing orb whose eyes look the way it last moved.
	var pc := o + (Vector2(engine.player) + Vector2(0.5, 0.5)) * cs
	board.draw_circle(pc, cs * 0.34, Color(COLOR_PLAYER, 0.18))
	HomeKit.glow_circle(board, pc, cs * 0.34, COLOR_PLAYER, maxf(2.0, cs * 0.05))
	var look := facing * cs * 0.07
	for sx in [-0.11, 0.11]:
		var e := pc + Vector2(cs * sx, -cs * 0.05)
		board.draw_circle(e, cs * 0.075, Color(1, 1, 1, 0.95))
		board.draw_circle(e + look, cs * 0.04, Color(0.03, 0.05, 0.12))

func _draw_board_classic() -> void:
	var cs := _cell_size()
	var o := _origin()
	for y in engine.h:
		for x in engine.w:
			var p := Vector2i(x, y)
			var rect := Rect2(o + Vector2(x, y) * cs, Vector2(cs, cs))
			if engine.is_floor(p):
				board.draw_rect(rect, HomeKit.CLASSIC.wood_light)
				board.draw_rect(rect, Color(0, 0, 0, 0.12), false, 1.0)
			elif engine.walls.has(p):
				var touches := false
				for d in BoxEngine.DIRS:
					if engine.is_floor(p + d):
						touches = true
				if touches:
					board.draw_rect(rect, Color("8a4b2a"))
					board.draw_rect(rect.grow(-cs * 0.05), Color("a85d37"), false, maxf(1.0, cs * 0.04))
					board.draw_line(rect.position + Vector2(0, cs * 0.5), rect.position + Vector2(cs, cs * 0.5), Color("6b3820"), 1.5)
	for g in engine.goals:
		if engine.boxes.has(g):
			continue
		var gc := o + (Vector2(g) + Vector2(0.5, 0.5)) * cs
		board.draw_circle(gc, cs * 0.16, HomeKit.CLASSIC.red)
		board.draw_circle(gc, cs * 0.07, Color(1, 1, 1, 0.85))
	for bx in engine.boxes:
		var done: bool = engine.goals.has(bx)
		var col: Color = Color("7fb86a") if done else HomeKit.CLASSIC.wood_dark
		var r := Rect2(o + Vector2(bx) * cs, Vector2(cs, cs)).grow(-cs * 0.08)
		board.draw_rect(Rect2(r.position + Vector2(1, 2), r.size), Color(0, 0, 0, 0.3))
		board.draw_rect(r, col)
		board.draw_rect(r, col.darkened(0.45), false, maxf(2.0, cs * 0.05))
		var inner := r.grow(-cs * 0.1)
		board.draw_line(inner.position, inner.end, col.darkened(0.35), maxf(2.0, cs * 0.05))
		board.draw_line(inner.position + Vector2(inner.size.x, 0), inner.position + Vector2(0, inner.size.y), col.darkened(0.35), maxf(2.0, cs * 0.05))
	var pc := o + (Vector2(engine.player) + Vector2(0.5, 0.5)) * cs
	board.draw_circle(pc + Vector2(1, 2), cs * 0.32, Color(0, 0, 0, 0.3))
	board.draw_circle(pc, cs * 0.32, HomeKit.CLASSIC.blue)
	board.draw_arc(pc, cs * 0.32, 0, TAU, 24, HomeKit.CLASSIC.blue.darkened(0.4), 2.0, true)
	var look := facing * cs * 0.07
	for sx in [-0.11, 0.11]:
		var e := pc + Vector2(cs * sx, -cs * 0.05)
		board.draw_circle(e, cs * 0.075, Color.WHITE)
		board.draw_circle(e + look, cs * 0.04, Color(0.05, 0.05, 0.1))

func _on_board_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			swipe_start = event.position
			swiping = true
		elif swiping:
			swiping = false
			var d: Vector2 = event.position - swipe_start
			if d.length() < 30.0:
				_step_towards_tap(event.position)
				return
			if abs(d.x) > abs(d.y):
				_on_move(1 if d.x > 0 else 3)
			else:
				_on_move(2 if d.y > 0 else 0)

## A tap next to the player steps that way (handy for one-square moves).
func _step_towards_tap(pos: Vector2) -> void:
	var cs := _cell_size()
	var cell: Vector2 = (pos - _origin()) / cs
	var d := Vector2(cell.x - (engine.player.x + 0.5), cell.y - (engine.player.y + 0.5))
	if d.length() < 0.5:
		return
	if abs(d.x) > abs(d.y):
		_on_move(1 if d.x > 0 else 3)
	else:
		_on_move(2 if d.y > 0 else 0)

# ---------- Home screen (home_kit.gd) ----------

const TITLE_FOR_HOME := preload("res://scripts/games/box_pusher/box_pusher_help.gd").TITLE

func _build_home() -> void:
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S6 Stone Slabs, own title font + colours.
		"landing": "slabs",
		"landing_style": MenuStyles,
		"title_font": "res://games/box_pusher/title.ttf",
		"title_colors": [Color("ffb02e"), Color("c0874f"), Color("6ae36a")],
		"landing_colors": [Color("1a1006"), Color("4a3218")],
		"menu_font": true,
		"help": preload("res://scripts/games/box_pusher/box_pusher_help.gd"),
		"records": true,
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"daily_helps": true,   # one help every 12 h, subscribers 5 a day
		"options": func(body): extras.options(body),
		"info": info,
		"play_look": "carton", "play_color": Color("d9a05b"),  # STANDARDS §9.8a
		"accent": HomeKit.GOLD,
		"subtitle": "Push every box onto a goal. You can't pull!",
		"logo": _draw_home_logo,
		"modes": [{"text": "▶  Play", "sub": "Pick up at your latest level", "action": _play_latest}],
		"can_resume": func(): return level > 1 or unlocked > 1 or run_moves != "",
		"resume": _refresh,
		"resume_text": func(): return tr("Level %d") % level,
		"restart": _on_restart,
		"helps": [{"text": "⏭ Skip level", "how": "Unlocks the next level and takes you there. The skipped level does not count as solved.", "action": _help_skip}],
		"board": "Levels solved",
		"board_note": "Levels solved, all time. Skipped levels do not count.",
	})
	add_child(home)
	extras.split(board, [level_box, stats_label, control_box], 0.6)
	extras.setup(self, home, {"id": "box_pusher", "in_run": func(): return not win_dialog.visible, "hide": [board]})
	extras.tidy(win_dialog)
	home.track_help_button(help_btn, "⏭")
	extras.fitted.connect(_on_fit)

func _on_pause_home() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _draw_home_logo(c: Control) -> void:
	var k := minf(c.size.y / 4.0, 44.0)
	var o := Vector2(c.size.x / 2.0 - k * 2.5, c.size.y / 2.0 - k * 1.5)
	for x in 5:
		for y in 3:
			var r := Rect2(o + Vector2(x, y) * k, Vector2(k, k))
			if y == 0 or y == 2 or x == 0 or x == 4:
				c.draw_rect(r.grow(-2), Color(COLOR_WALL, 0.5))
				c.draw_rect(r.grow(-2), COLOR_WALL.lightened(0.3), false, 1.5)
	HomeKit.glow_circle(c, o + Vector2(1.5, 1.5) * k, k * 0.32, COLOR_PLAYER, 2.5, 0.35)
	HomeKit.glow_rect(c, Rect2(o + Vector2(2, 1) * k, Vector2(k, k)).grow(-k * 0.12), COLOR_BOX, 2.5, 0.3)
	HomeKit.glow_circle(c, o + Vector2(3.5, 1.5) * k, k * 0.16, COLOR_GOAL, 2.0, 0.6)

func _play_latest() -> void:
	_load_level(unlocked)

func _sfx(sound: String) -> void:
	if LIB_SOUNDS.has(sound):
		SoundLib.play(self, LIB_SOUNDS[sound], -4.0)
		return
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

# ---------- music ----------

## Music from the hub's shared library (apps before v0.33 play none).
func _play_music() -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play("calm", self, 0, 2.0)

# ---------- helps (STANDARDS §17) ----------

## ⏭ help: unlocks the next level and opens it.
func _help_skip() -> bool:
	if win_dialog.visible:
		return false
	if level == unlocked:
		unlocked += 1
	_load_level(level + 1)
	return true

func _progress_score(d: Dictionary) -> int:
	return int(d.get("unlocked", 1))

## The cloud copy replaced the file: read the unlocked level again.
func _on_cloud_progress() -> void:
	var data = SaveUtil.read(SAVE_PATH)
	if data != null:
		unlocked = maxi(unlocked, int(data.get("unlocked", 1)))
		if is_inside_tree() and level_label:
			_refresh()

## Sizes for this window (game_extras.gd).
func _on_fit(wide: bool, low: bool) -> void:
	var bs := (Vector2(54, 46) if low else Vector2(60, 56)) if wide else Vector2(76, 70)
	for c in dpad.get_children():
		c.custom_minimum_size = bs
	control_box.add_theme_constant_override("margin_bottom", 6 if low else 30)
	control_box.add_theme_constant_override("margin_left", 4 if wide else 24)
	control_box.add_theme_constant_override("margin_right", 4 if wide else 24)
	control_box.get_child(0).get_child(2).custom_minimum_size = Vector2(110, 60) if wide else Vector2(170, 80)
	board.queue_redraw()

# ---------- box-count hooks (tools/box_steps.json) ----------

func review_records() -> void:
	home.show_records()

func review_options() -> void:
	home._show_options()

func review_play() -> void:
	home.play_now(_load_level.bind(6))

func review_pause() -> void:
	home.pause()

func review_result() -> void:
	_load_level(level)
	_solve_all()

## Tests: the whole solution at once.
func _solve_all() -> void:
	engine.boxes = engine.goals.duplicate()
	_refresh()
	_on_solved()
