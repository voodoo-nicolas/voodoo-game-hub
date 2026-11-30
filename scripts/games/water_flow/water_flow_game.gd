extends Control

## Water Flow: draw lines to lead the water from the tap into the glass.
## Own levels and rules (2026-11-30).
## Landing menu style: S7 Diegetic Cinema ("cinema", docs/MENU_STYLES.md): a calm
## scene behind the menu; the two games before used the rail list and the slabs.

const WfEngine = preload("res://scripts/games/water_flow/water_flow_engine.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const MenuStyles = preload("res://scripts/games/water_flow/menu_styles.gd")
const HomeKit = preload("res://scripts/games/water_flow/home_kit.gd")
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/water_flow/water_flow_help.gd")
const PROGRESS_PATH := "user://water_flow_progress.json"
const SAVE_PATH := "user://water_flow_save.json"
const MIN_STEP := 16.0      # world units between stored points of a drawn line

var info = null
var home
var engine
var started := false
var progress := {"level": 0, "stars": {}}
var drawing := false
var cur_line := PackedVector2Array()
var skin := "classic"
var ended := false

var field: Control
var title_label: Label
var ink_bar: ProgressBar
var pour_btn: Button
var end_dialog: Control

func _ready() -> void:
	preload("res://scripts/games/water_flow/water_flow_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = WfEngine.new()
	var d = SaveUtil.read(PROGRESS_PATH)
	if d is Dictionary:
		progress.level = int(d.get("level", 0))
		if d.get("stars") is Dictionary:
			progress.stars = d.stars
	engine.load_level(int(progress.level))
	_build_ui()
	_music("calm")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	add_child(HomeKit.backdrop())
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
	pause_btn.custom_minimum_size = Vector2(76, 64)
	pause_btn.pressed.connect(_on_pause)
	bar.add_child(pause_btn)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(mid)
	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 30)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(title_label)
	ink_bar = ProgressBar.new()
	ink_bar.custom_minimum_size = Vector2(0, 16)
	ink_bar.show_percentage = false
	ink_bar.max_value = 1.0
	mid.add_child(ink_bar)
	var undo_btn := Button.new()
	undo_btn.text = "↶"
	undo_btn.custom_minimum_size = Vector2(76, 64)
	undo_btn.pressed.connect(_undo)
	bar.add_child(undo_btn)
	field = Control.new()
	field.size_flags_vertical = Control.SIZE_EXPAND_FILL
	field.mouse_filter = Control.MOUSE_FILTER_STOP
	field.draw.connect(_draw_field)
	field.gui_input.connect(_on_field_input)
	root.add_child(field)
	var bm := MarginContainer.new()
	bm.add_theme_constant_override("margin_left", 16)
	bm.add_theme_constant_override("margin_right", 16)
	bm.add_theme_constant_override("margin_bottom", 28)
	root.add_child(bm)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	bm.add_child(row)
	var clear_btn := Button.new()
	clear_btn.text = "🧽 " + tr("Clear")
	clear_btn.custom_minimum_size = Vector2(0, 76)
	clear_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear_btn.pressed.connect(_clear)
	row.add_child(clear_btn)
	pour_btn = Button.new()
	pour_btn.text = "💧 " + tr("Pour")
	pour_btn.custom_minimum_size = Vector2(0, 76)
	pour_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pour_btn.pressed.connect(_pour)
	row.add_child(pour_btn)

	end_dialog = UI.build_dialog("", [
		{"text": tr("Next level"), "action": _next},
		{"text": tr("Try again"), "action": _retry},
		{"text": tr("🏠 %s Home") % tr(HELP.TITLE), "action": _go_home},
	], true)
	add_child(end_dialog)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	home = HomeKit.new({
		"landing": "cinema",
		"landing_style": MenuStyles,
		"title_colors": [Color("3dc8ff"), Color("6cf6ff"), Color("ffffff")],
		"landing_colors": [Color("06141e"), Color("0c2a3a")],
		"menu_color": Color("3dc8ff"),
		"help": HELP,
		"info": info,
		"accent": Color("3dc8ff"),
		"subtitle": "Draw the way. Pour. Fill the glass.",
		"logo": _draw_home_logo,
		"modes": [{"text": "▶  " + tr("Play"), "action": _play}],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _retry,
		"helps": [{"text": "💡 Show a line", "how": "Draws a faint guide from the tap toward the glass that you can trace.", "action": _help_guide}],
		"board": "Levels solved",
	})
	add_child(home)
	if info:
		add_child(info)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.05)
	add_child(drawer)

# ---------- flow ----------

var guide := PackedVector2Array()

func _play() -> void:
	_start(int(progress.level))

func _start(i: int) -> void:
	SaveUtil.delete(SAVE_PATH)
	engine.load_level(i)
	started = true
	ended = false
	guide = PackedVector2Array()
	end_dialog.visible = false
	_update()

func _retry() -> void:
	_start(engine.level)

func _next() -> void:
	_start(mini(engine.level + 1, WfEngine.LEVELS.size() - 1))

func _clear() -> void:
	if engine.pouring:
		return
	engine.lines.clear()
	engine.ink_used = 0.0
	_update()

func _undo() -> void:
	engine.undo_line()
	_update()

func _pour() -> void:
	if not started or engine.pouring:
		return
	engine.pour()
	_sfx("whoosh")
	_update()

func _help_guide() -> void:
	var s: Dictionary = engine.spec()
	var a := Vector2(s.tap[0], s.tap[1] + 40)
	var g: Array = s.glass
	var b := Vector2(g[0], float(g[1]) - float(g[3]) - 20.0)
	guide = PackedVector2Array([a, a.lerp(b, 0.5) + Vector2(0, 60), b])
	field.queue_redraw()

func _update() -> void:
	title_label.text = tr("Level %d") % (engine.level + 1) + "   " + "%d%%" % int(minf(1.0, engine.fill()) * 100.0)
	ink_bar.value = engine.ink_left() / float(engine.spec().ink)
	pour_btn.disabled = engine.pouring
	field.queue_redraw()

func _process(delta: float) -> void:
	if not started or not engine.pouring:
		return
	engine.step(minf(delta, 1.0 / 30.0))
	_update()
	if engine.finished and not ended:
		_finish()

func _finish() -> void:
	ended = true
	started = false
	SaveUtil.delete(SAVE_PATH)
	var msg: String
	if engine.won:
		var st: int = engine.stars()
		var key := str(engine.level)
		progress.stars[key] = maxi(st, int(progress.stars.get(key, 0)))
		progress.level = maxi(int(progress.level), mini(engine.level + 1, WfEngine.LEVELS.size() - 1))
		SaveUtil.write(PROGRESS_PATH, progress)
		msg = tr("Glass filled!") + "\n" + "★".repeat(st) + "☆".repeat(3 - st)
		if info:
			info.result("win")
			info.high("Levels solved", progress.stars.size())
			var total := 0
			for k in progress.stars:
				total += int(progress.stars[k])
			info.high("Stars", total)
	else:
		msg = tr("Not enough water in the glass.")
		if info:
			info.result("loss")
	if info:
		info.add("Games played")
	end_dialog.get_meta("message_label").text = msg
	var t := create_tween()
	t.tween_interval(0.8)
	t.tween_callback(_show_end)

func _show_end() -> void:
	end_dialog.visible = true

# ---------- input ----------

func _geom() -> Dictionary:
	var s := field.size
	var k := minf(s.x / WfEngine.W, s.y / WfEngine.H)
	return {"k": k, "o": (s - Vector2(WfEngine.W, WfEngine.H) * k) / 2.0}

func _to_world(p: Vector2) -> Vector2:
	var g := _geom()
	return (p - g.o) / g.k

func _on_field_input(event: InputEvent) -> void:
	if not started or engine.pouring:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			drawing = true
			cur_line = PackedVector2Array([_to_world(event.position)])
		elif drawing:
			drawing = false
			engine.add_line(cur_line)
			cur_line = PackedVector2Array()
			_sfx("slide")
			_update()
	elif event is InputEventMouseMotion and drawing:
		var p := _to_world(event.position)
		if p.distance_to(cur_line[-1]) >= MIN_STEP:
			var used := 0.0
			for i in range(1, cur_line.size()):
				used += cur_line[i].distance_to(cur_line[i - 1])
			if used + p.distance_to(cur_line[-1]) <= engine.ink_left():
				cur_line.append(p)
				field.queue_redraw()

# ---------- drawing ----------

func _draw_field() -> void:
	var g := _geom()
	var k: float = g.k
	field.draw_set_transform(g.o, 0.0, Vector2(k, k))
	var voodoo := skin == "voodoo"
	field.draw_rect(Rect2(0, 0, WfEngine.W, WfEngine.H), Color("f4f6f8") if not voodoo else Color("0c0814"))
	var grid := PackedVector2Array()
	for x in range(0, int(WfEngine.W) + 1, 50):
		grid.append_array([Vector2(x, 0), Vector2(x, WfEngine.H)])
	for y in range(0, int(WfEngine.H) + 1, 50):
		grid.append_array([Vector2(0, y), Vector2(WfEngine.W, y)])
	field.draw_multiline(grid, Color(0.5, 0.6, 0.7, 0.18), 1.0)
	var s: Dictionary = engine.spec()
	# Walls.
	for w in s.walls:
		field.draw_line(Vector2(w[0], w[1]), Vector2(w[2], w[3]), Color("3a7a8a") if not voodoo else Color("6b2bd6"), 18.0)
	# Tap.
	var tp := Vector2(s.tap[0], s.tap[1])
	field.draw_rect(Rect2(tp + Vector2(-34, -50), Vector2(68, 40)), Color("8a96a8"))
	field.draw_rect(Rect2(tp + Vector2(-14, -12), Vector2(28, 24)), Color("6a7688"))
	# Glass with its fill line.
	var gl: Array = s.glass
	for gs in engine.glass_segs():
		field.draw_line(gs[0], gs[1], Color("8a96a8"), 10.0)
	# The fill line: about how high the needed drops stand (each takes a 14 x 14 square, packed ~75%).
	var need_h: float = float(s.need) * WfEngine.DROPS * 196.0 / 0.75 / float(gl[2])
	var need_y: float = float(gl[1]) - minf(float(gl[3]), need_h)
	field.draw_dashed_line(Vector2(float(gl[0]) - float(gl[2]) / 2.0, need_y), Vector2(float(gl[0]) + float(gl[2]) / 2.0, need_y), Color(0.2, 0.2, 0.25), 2.0, 8.0)
	# Guide (help).
	if guide.size() > 1:
		field.draw_polyline(guide, Color(0.3, 0.7, 0.3, 0.35), 10.0, true)
	# Drawn lines.
	var ink := Color("222630") if not voodoo else Color("39ff88")
	for l in engine.lines:
		field.draw_polyline(l, ink, WfEngine.LINE_T * 2.0, true)
	if cur_line.size() > 1:
		field.draw_polyline(cur_line, Color(ink, 0.6), WfEngine.LINE_T * 2.0, true)
	# Water: one multiline of short fat strokes per drop is cheap (no per-drop circles).
	if not engine.drops.is_empty():
		var wl := PackedVector2Array()
		for d in engine.drops:
			var p: Vector2 = d[0]
			var v: Vector2 = d[1]
			var tail := v.normalized() * minf(6.0, v.length() * 0.01) if v.length() > 1.0 else Vector2(0, 0.5)
			wl.append_array([p - tail, p + tail + Vector2(0, 0.1)])
		field.draw_multiline(wl, Color("2bb5ff") if not voodoo else Color("6cf6ff"), WfEngine.DROP_R * 2.2)
	field.draw_set_transform(Vector2.ZERO)

func _draw_home_logo(c: Control) -> void:
	var s := c.size
	var o := s / 2.0
	var r := minf(s.x, s.y) * 0.3
	c.draw_line(o + Vector2(-r, -r), o + Vector2(r * 0.4, 0), Color("222630"), 8.0)
	for i in 6:
		c.draw_circle(o + Vector2(-r * 0.8 + i * r * 0.25, -r * 0.7 + i * r * 0.16), 7, Color("2bb5ff"))
	c.draw_rect(Rect2(o + Vector2(r * 0.3, r * 0.1), Vector2(r * 0.7, r * 0.8)), Color("2bb5ff"))
	c.draw_rect(Rect2(o + Vector2(r * 0.3, r * 0.1), Vector2(r * 0.7, r * 0.8)), Color("8a96a8"), false, 4.0)

# ---------- pause / save ----------

func _on_pause() -> void:
	_save_game()
	home.pause()

func _go_home() -> void:
	home.go_home()

## Only the drawn lines are kept (a pour in progress starts again on Resume).
func _save_game() -> void:
	if not started:
		return
	var ls: Array = []
	for l in engine.lines:
		var pts: Array = []
		for p in l:
			pts.append([p.x, p.y])
		ls.append(pts)
	SaveUtil.write(SAVE_PATH, {"level": engine.level, "lines": ls})

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	return "" if not d is Dictionary else tr("Level %d") % (int(d.get("level", 0)) + 1)

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary:
		_play()
		return
	_start(int(d.get("level", 0)))
	for l in d.get("lines", []):
		var pts := PackedVector2Array()
		for p in l:
			pts.append(Vector2(float(p[0]), float(p[1])))
		engine.add_line(pts)
	_update()

func _set_skin(name_: String) -> void:
	skin = name_
	if field:
		field.queue_redraw()

func _current_skin() -> String:
	return skin

func _sfx(n: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(n)

func _music(style: String) -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play(style, self, 0, 1.5)
