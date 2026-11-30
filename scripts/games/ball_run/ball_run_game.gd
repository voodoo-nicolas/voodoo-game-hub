extends Control

## Ball Run: steer a glowing ball down an endless neon corridor; tap to jump the
## gaps; match the colour gates. Own design (2026-11-30).
## Landing menu style: S8 Diagonal Split ("split", docs/MENU_STYLES.md): speed and
## motion; the two games before used the ring and the marquee.

const BrEngine = preload("res://scripts/games/ball_run/ball_run_engine.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const MenuStyles = preload("res://scripts/games/ball_run/menu_styles.gd")
const HomeKit = preload("res://scripts/games/ball_run/home_kit.gd")
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/ball_run/ball_run_help.gd")
const GATE_COLORS := [Color("ff2bd6"), Color("2bf0ff"), Color("ffd62b")]
const FOCAL := 1.6      # projection: screen half-width units per metre at z = 1
const CAM_H := 0.55     # camera height (m)
const DIFF_NAMES := ["Easy", "Normal", "Hard"]

var info = null
var home
var engine
var started := false
var paused_run := false
var diff := 1
var skin := "classic"
var clock := 0.0
var dragging := false
var drag_from_x := 0.0
var drag_ball_x := 0.0
var press_pos := Vector2.ZERO
var press_t := 0.0
var flash := 0.0
var trail: Array = []

var field: Control
var score_label: Label
var end_dialog: Control

func _ready() -> void:
	preload("res://scripts/games/ball_run/ball_run_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = BrEngine.new()
	engine.reset(1, diff)
	_build_ui()
	_music("lively")

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	var bg := ColorRect.new()
	bg.color = Color("05010c")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	field = Control.new()
	field.set_anchors_preset(Control.PRESET_FULL_RECT)
	field.mouse_filter = Control.MOUSE_FILTER_STOP
	field.draw.connect(_draw_field)
	field.gui_input.connect(_on_field_input)
	add_child(field)
	var top := MarginContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.add_theme_constant_override("margin_top", 24)
	top.add_theme_constant_override("margin_left", 16)
	top.add_theme_constant_override("margin_right", 16)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	var bar := HBoxContainer.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(bar)
	var pause_btn := Button.new()
	pause_btn.text = "⏸"
	pause_btn.custom_minimum_size = Vector2(76, 64)
	pause_btn.pressed.connect(_on_pause)
	bar.add_child(pause_btn)
	score_label = Label.new()
	score_label.add_theme_font_size_override("font_size", 40)
	score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(score_label)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(76, 0)
	bar.add_child(spacer)

	end_dialog = UI.build_dialog("", [
		{"text": tr("Run again"), "action": _new_run},
		{"text": tr("🏠 %s Home") % tr(HELP.TITLE), "action": _go_home},
	], true)
	add_child(end_dialog)

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	home = HomeKit.new({
		"landing": "split",
		"landing_style": MenuStyles,
		"title_colors": [Color("ff2bd6"), Color("9b4dff"), Color("2bf0ff")],
		"landing_colors": [Color("05010c"), Color("1a0636")],
		"menu_color": Color("ff2bd6"),
		"help": HELP,
		"info": info,
		"accent": Color("ff2bd6"),
		"subtitle": "Steer, jump, match the gates. How far can you roll?",
		"logo": _draw_home_logo,
		"modes": [
			{"text": "▶  " + tr("Easy"), "sub": "Slower start", "action": _start.bind(0)},
			{"text": "▶  " + tr("Normal"), "action": _start.bind(1)},
			{"text": "▶  " + tr("Hard"), "sub": "Faster and busier", "action": _start.bind(2)},
		],
		"restart": _new_run,
		"helps": [{"text": "🛡 Shield", "how": "Your next crash or fall is forgiven once: the ball hops back onto the track.", "action": _help_shield}],
		"board": "Best distance",
	})
	add_child(home)
	if info:
		add_child(info)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.05)
	add_child(drawer)

# ---------- flow ----------

var shield := false

func _start(d: int) -> void:
	diff = d
	_new_run()

func _new_run() -> void:
	engine.reset(0, diff)
	started = true
	shield = false
	trail.clear()
	end_dialog.visible = false
	_update()

func _help_shield() -> void:
	shield = true

func _update() -> void:
	score_label.text = "%d m · 💎 %d" % [int(engine.dist), engine.gems]

func _process(delta: float) -> void:
	clock += delta
	flash = maxf(0.0, flash - delta)
	if started and not engine.over:
		var ev: Array = engine.step(minf(delta, 0.05))
		for e in ev:
			match e:
				"gem":
					_sfx("pickup")
				"orb":
					_sfx("powerup")
				"gate":
					_sfx("whoosh")
					flash = 0.25
				"land":
					_sfx("place")
		if engine.over:
			if shield:
				shield = false
				_forgive()
			else:
				_game_over()
		trail.push_front(Vector2(engine.x, engine.y))
		if trail.size() > 10:
			trail.pop_back()
		_update()
	field.queue_redraw()

## The shield: undo the crash, clear what is right in front, lift the ball.
func _forgive() -> void:
	engine.over = false
	engine.why = ""
	engine.objects = engine.objects.filter(func(o): return float(o.z) > 8.0 or o.k == "gem")
	engine.y = 0.0
	engine.vy = BrEngine.JUMP_V * 0.6
	_sfx("powerup")
	flash = 0.4

func _game_over() -> void:
	started = false
	_sfx("explode")
	var d := int(engine.dist)
	var msg := tr("You rolled %d m") % d + "\n" + tr("Gems: %d") % engine.gems + " · " + tr("Gates: %d") % engine.gates_passed
	if info:
		info.add("Games played")
		info.add("Gems collected", engine.gems)
		info.add("Gates passed", engine.gates_passed)
		info.high("Best score (%s)" % DIFF_NAMES[diff], engine.score())
		if info.high("Best distance", d):
			msg += "\n" + tr("New best!")
			info.celebrate(tr("New best!"))
	end_dialog.get_meta("message_label").text = msg
	var t := create_tween()
	t.tween_interval(0.8)
	t.tween_callback(_show_end)

func _show_end() -> void:
	end_dialog.visible = true

# ---------- input ----------

func _on_field_input(event: InputEvent) -> void:
	if not started:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			dragging = true
			drag_from_x = event.position.x
			drag_ball_x = engine.x
			press_pos = event.position
			press_t = clock
		else:
			dragging = false
			# A short tap (little sideways movement) jumps.
			if event.position.distance_to(press_pos) < 24.0 and clock - press_t < 0.3:
				if engine.jump():
					_sfx("jump")
	elif event is InputEventMouseMotion and dragging:
		var dx: float = (event.position.x - drag_from_x) / (field.size.x * 0.4)
		engine.steer(drag_ball_x + dx * 2.0)

func _unhandled_input(event: InputEvent) -> void:
	if not started:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_SPACE, KEY_UP, KEY_W]:
			if engine.jump():
				_sfx("jump")

func _physics_process(delta: float) -> void:
	if not started:
		return
	var k := 0.0
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		k -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		k += 1.0
	if k != 0.0:
		engine.steer(engine.x + k * delta * 2.6)

# ---------- drawing ----------

func _proj(x: float, y: float, z: float) -> Vector2:
	var s := field.size
	var zz := maxf(z + 2.2, 0.3)   # camera sits 2.2 m behind the ball
	var half := s.x * 0.5
	var horizon := s.y * 0.34
	return Vector2(half + x * half * FOCAL / zz * 1.1, horizon + (CAM_H + 0.5 - y) * s.y * 0.9 / zz)

func _draw_field() -> void:
	var s := field.size
	var voodoo := skin == "voodoo"
	var grid_col := Color("7a2bff") if not voodoo else Color("39ff88")
	var wall_col := Color("2bf0ff") if not voodoo else Color("b04dff")
	# Sky glow.
	field.draw_rect(Rect2(0, 0, s.x, s.y * 0.36), Color("0b0420"))
	for i in 6:
		var y := s.y * 0.34 - i * 8.0
		field.draw_rect(Rect2(0, y, s.x, 8), Color(1, 0.17, 0.84, 0.05 * (6 - i)))
	# Floor and walls as trapezoids with grid lines (one multiline each).
	var far := BrEngine.SPAWN_AHEAD
	var near := -2.0
	var fl := PackedVector2Array([_proj(-1, 0, near), _proj(1, 0, near), _proj(1, 0, far), _proj(-1, 0, far)])
	field.draw_colored_polygon(fl, Color("0d0620"))
	var lines := PackedVector2Array()
	var off := fmod(engine.dist, 2.0)
	var z := -off
	while z < far:
		if not _gap_at(z):
			lines.append_array([_proj(-1, 0, z), _proj(1, 0, z)])
		lines.append_array([_proj(-1, 0, z), _proj(-1, 1.2, z)])
		lines.append_array([_proj(1, 0, z), _proj(1, 1.2, z)])
		z += 2.0
	for i in 9:
		var gx := -1.0 + i * 0.25
		lines.append_array([_proj(gx, 0, near), _proj(gx, 0, far)])
	lines.append_array([_proj(-1, 1.2, near), _proj(-1, 1.2, far), _proj(1, 1.2, near), _proj(1, 1.2, far)])
	field.draw_multiline(lines, Color(grid_col, 0.55), 1.5)
	# Gaps: black holes in the floor.
	for o in engine.objects:
		if o.k == "gap":
			var z0: float = maxf(o.z, near)
			var z1: float = o.z + o.len
			if z1 < near:
				continue
			var hole := PackedVector2Array([_proj(-1, 0, z0), _proj(1, 0, z0), _proj(1, 0, z1), _proj(-1, 0, z1)])
			field.draw_colored_polygon(hole, Color("000000"))
			field.draw_polyline(hole, Color(wall_col, 0.8), 2.0, true)
	# Objects far to near.
	var objs: Array = engine.objects.duplicate()
	objs.sort_custom(func(a, b): return a.z > b.z)
	for o in objs:
		if o.z < near or o.get("hit", false):
			continue
		match str(o.k):
			"block":
				_draw_block(o.x, o.w, o.z, wall_col)
			"gem":
				var p := _proj(o.x, 0.3 + 0.06 * sin(clock * 5.0 + o.z), o.z)
				var r: float = 60.0 / (o.z + 2.2)
				var dia := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r * 0.7, 0), p + Vector2(0, r), p + Vector2(-r * 0.7, 0)])
				field.draw_colored_polygon(dia, Color("6cf6ff"))
				field.draw_polyline(dia + PackedVector2Array([dia[0]]), Color.WHITE, 1.5)
			"orb":
				var p2 := _proj(o.x, 0.3, o.z)
				var r2: float = 70.0 / (o.z + 2.2)
				var c: Color = GATE_COLORS[int(o.col)]
				field.draw_circle(p2, r2 * 1.6, Color(c, 0.2))
				field.draw_circle(p2, r2, c)
			"gate":
				var c2: Color = GATE_COLORS[int(o.col)]
				var a := _proj(-1, 0, o.z)
				var b := _proj(1, 1.2, o.z)
				var rect := Rect2(a.x, b.y, b.x - a.x, a.y - b.y)
				field.draw_rect(rect, Color(c2, 0.18))
				field.draw_rect(rect, c2, false, 3.0)
				_gate_mark(rect, int(o.col), c2)
	# Ball with trail and shadow.
	var bc: Color = GATE_COLORS[engine.color]
	for i in trail.size():
		var tp: Vector2 = trail[i]
		field.draw_circle(_proj(tp.x, tp.y + BrEngine.BALL_R, -i * 0.25), 30.0 * (1.0 - i / 12.0), Color(bc, 0.08))
	var shadow := _proj(engine.x, 0, 0)
	if not _gap_at(0.0):
		field.draw_circle(shadow, 24.0 * maxf(0.3, 1.0 - engine.y), Color(0, 0, 0, 0.5))
	var bp := _proj(engine.x, engine.y + BrEngine.BALL_R, 0)
	var br := field.size.y * 0.9 / 2.2 * BrEngine.BALL_R * 1.1
	field.draw_circle(bp, br * 1.5, Color(bc, 0.25))
	field.draw_circle(bp, br, bc.darkened(0.2))
	field.draw_circle(bp - Vector2(br, br) * 0.3, br * 0.35, Color(1, 1, 1, 0.8))
	if shield:
		field.draw_arc(bp, br * 1.4, 0, TAU, 32, Color(1, 1, 1, 0.6), 2.0)
	if flash > 0.0:
		field.draw_rect(Rect2(Vector2.ZERO, s), Color(1, 1, 1, flash * 0.4))

func _gap_at(z: float) -> bool:
	for o in engine.objects:
		if o.k == "gap" and z >= o.z and z <= o.z + o.len:
			return true
	return false

## A gate also shows a shape per colour (circle, triangle, square), so colour is never the only cue.
func _gate_mark(rect: Rect2, col: int, c: Color) -> void:
	var p := rect.get_center()
	var r := rect.size.y * 0.15
	match col:
		0:
			field.draw_arc(p, r, 0, TAU, 24, c, 3.0)
		1:
			field.draw_polyline(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, r), p + Vector2(-r, r), p + Vector2(0, -r)]), c, 3.0)
		_:
			field.draw_rect(Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), c, false, 3.0)

func _draw_block(x: float, w: float, z: float, col: Color) -> void:
	var h := 0.55
	var d := 0.6
	var f0 := _proj(x - w * 0.5, 0, z)
	var f1 := _proj(x + w * 0.5, h, z)
	var b1 := _proj(x + w * 0.5, h, z + d)
	var b0 := _proj(x - w * 0.5, h, z + d)
	var top := PackedVector2Array([Vector2(f0.x, f1.y), f1, b1, b0])
	field.draw_colored_polygon(top, Color(col, 0.35))
	var front := Rect2(f0.x, f1.y, f1.x - f0.x, f0.y - f1.y)
	field.draw_rect(front, Color("140830"))
	field.draw_rect(front, col, false, 2.0)
	field.draw_polyline(top + PackedVector2Array([top[0]]), col, 1.5)

func _draw_home_logo(c: Control) -> void:
	var s := c.size
	var o := Vector2(s.x / 2.0, s.y * 0.62)
	var r := minf(s.x, s.y) * 0.22
	for i in 6:
		c.draw_line(Vector2(o.x - r * 3 + i * r * 1.2, s.y), Vector2(o.x, s.y * 0.1), Color(0.48, 0.17, 1.0, 0.4), 1.5)
	c.draw_circle(o, r * 1.4, Color(1, 0.17, 0.84, 0.2))
	c.draw_circle(o, r, Color("ff2bd6"))
	c.draw_circle(o - Vector2(r, r) * 0.3, r * 0.3, Color(1, 1, 1, 0.8))

# ---------- pause / skins ----------

## A run is a few minutes at most and nothing in it is worth keeping, so leaving
## play ends it (said in How to Play); ⏸ freezes it.
func _on_pause() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _set_skin(name_: String) -> void:
	skin = name_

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
