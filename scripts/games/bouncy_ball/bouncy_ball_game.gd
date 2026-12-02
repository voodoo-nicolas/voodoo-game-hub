extends Control

## Ball Climb: steer a bouncing ball up a tower of colour pads; match colours
## for big bounces. Own design (2026-11-30).
## Landing menu style: S10 Bento Grid ("bento", docs/MENU_STYLES.md): bright tiles
## for a bright arcade toy; the two games before used the split and the monument.

## Recorded sounds from the shared library (pad crack, fall; bounces stay synth).
const SoundLib = preload("res://scripts/games/bouncy_ball/sound_lib.gd")
const BbEngine = preload("res://scripts/games/bouncy_ball/bouncy_ball_engine.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const MenuStyles = preload("res://scripts/games/bouncy_ball/menu_styles.gd")
const HomeKit = preload("res://scripts/games/bouncy_ball/home_kit.gd")
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/bouncy_ball/bouncy_ball_help.gd")
const PAD_COLORS := [Color("ff4d6d"), Color("3dc8ff"), Color("ffd23d")]
const DIFF_NAMES := ["Easy", "Normal", "Hard"]

var info = null
var home
var engine
var started := false
var diff := 1
var skin := "classic"
var clock := 0.0
var dragging := false
var drag_from_x := 0.0
var drag_ball_x := 0.0
var splats: Array = []       # [world pos, colour, age]
var popup := ""
var popup_t := 0.0
var saves := 0

var field: Control
var score_label: Label
var end_dialog: Control

func _ready() -> void:
	preload("res://scripts/games/bouncy_ball/bouncy_ball_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = BbEngine.new()
	engine.reset(5, diff)
	_build_ui()
	_music("lively")

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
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
		{"text": tr("Play again"), "action": _new_game},
		{"text": tr("🏠 %s Home") % tr(HELP.TITLE), "action": _go_home},
	], true)
	add_child(end_dialog)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	home = HomeKit.new({
		"landing": "bento",
		"landing_style": MenuStyles,
		"title_colors": PAD_COLORS,
		"landing_colors": [Color("1a1030"), Color("2a1650")],
		"menu_color": Color("3dc8ff"),
		"help": HELP,
		"info": info,
		"accent": Color("3dc8ff"),
		"subtitle": "Bounce up. Match the colours. Don't fall.",
		"logo": _draw_home_logo,
		"modes": [
			{"text": "▶  " + tr("Easy"), "action": _start.bind(0)},
			{"text": "▶  " + tr("Normal"), "action": _start.bind(1)},
			{"text": "▶  " + tr("Hard"), "action": _start.bind(2)},
		],
		"restart": _new_game,
		"helps": [{"text": "🪂 Safety net", "how": "The next time you fall, a bounce pad catches you once.", "action": _help_net}],
		"board": "Best height",
	})
	add_child(home)
	if info:
		add_child(info)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.05)
	add_child(drawer)

func _start(d: int) -> void:
	diff = d
	_new_game()

func _new_game() -> void:
	engine.reset(0, diff)
	started = true
	saves = 0
	splats.clear()
	end_dialog.visible = false
	_update()

func _help_net() -> void:
	saves += 1

func _update() -> void:
	score_label.text = "%d" % engine.score() + ("   ×%d" % engine.combo if engine.combo >= 2 else "")

func _on_field_input(event: InputEvent) -> void:
	if not started:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = event.pressed
		drag_from_x = event.position.x
		drag_ball_x = engine.x
	elif event is InputEventMouseMotion and dragging:
		engine.steer(drag_ball_x + (event.position.x - drag_from_x) / field.size.x * 1.4)

func _physics_process(delta: float) -> void:
	if not started:
		return
	var k := 0.0
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		k -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		k += 1.0
	if k != 0.0:
		engine.steer(engine.x + k * delta * 1.1)

func _process(delta: float) -> void:
	clock += delta
	popup_t = maxf(0.0, popup_t - delta)
	for sp in splats:
		sp[2] += delta
	splats = splats.filter(func(sp): return sp[2] < 2.0)
	if started and not engine.over:
		var ev: Array = engine.step(minf(delta, 0.04))
		for e in ev:
			match e:
				"match":
					_sfx("pickup")
					splats.append([Vector2(engine.x, engine.y - BbEngine.BALL_R), PAD_COLORS[engine.color], 0.0])
					if engine.combo >= 3:
						popup = tr("Combo ×%d") % engine.combo
						popup_t = 0.7
				"crack":
					SoundLib.play(self, "impact/glass_light", -4.0)  # a pad cracks
				"ring":
					_sfx("powerup")
				"fall":
					if saves > 0:
						saves -= 1
						engine.over = false
						engine.y = engine.cam + 0.05
						engine.vy = BbEngine.MATCH_BOUNCE
						_sfx("powerup")
					else:
						_game_over()
		_update()
	field.queue_redraw()

func _game_over() -> void:
	started = false
	SoundLib.play(self, "impact/soft_heavy")  # the ball drops out
	var h := int(engine.best_y * 10.0)
	var msg := tr("Height: %d") % h + "\n" + tr("Score: %d") % engine.score() + " · " + tr("Best combo ×%d") % engine.best_combo
	if info:
		info.add("Games played")
		info.add("Colour matches", engine.matches)
		info.high("Best combo", engine.best_combo)
		info.high("Best score (%s)" % DIFF_NAMES[diff], engine.score())
		if info.high("Best height", h):
			msg += "\n" + tr("New best!")
			info.celebrate(tr("New best!"))
	end_dialog.get_meta("message_label").text = msg
	var t := create_tween()
	t.tween_interval(0.8)
	t.tween_callback(_show_end)

func _show_end() -> void:
	end_dialog.visible = true

# ---------- drawing ----------

func _w2s(p: Vector2) -> Vector2:
	var s := field.size
	var unit := s.y
	var ox := (s.x - minf(s.x, s.y * 0.62)) / 2.0
	var w := minf(s.x, s.y * 0.62)
	return Vector2(ox + p.x * w, s.y - (p.y - engine.cam) * unit)

func _draw_field() -> void:
	var s := field.size
	var voodoo := skin == "voodoo"
	var top := Color("2a1650") if not voodoo else Color("05010c")
	var bottom := Color("ff7a8a") if not voodoo else Color("1a0630")
	var k := clampf(engine.cam / 60.0, 0.0, 1.0)
	field.draw_rect(Rect2(Vector2.ZERO, s), top.lerp(Color("0a0620"), k))
	field.draw_rect(Rect2(0, s.y * 0.6, s.x, s.y * 0.4), Color(bottom.lerp(Color("0a0620"), k), 0.35))
	# Background stars drift slower than the pads.
	for i in 30:
		var px := fposmod(i * 0.377, 1.0) * s.x
		var py := fposmod(i * 0.611 + engine.cam * 0.3, 1.0) * s.y
		field.draw_rect(Rect2(px, py, 2, 2), Color(1, 1, 1, 0.3))
	var w := minf(s.x, s.y * 0.62)
	var ox := (s.x - w) / 2.0
	field.draw_rect(Rect2(ox - 4, 0, 4, s.y), Color(1, 1, 1, 0.08))
	field.draw_rect(Rect2(ox + w, 0, 4, s.y), Color(1, 1, 1, 0.08))
	# Rings.
	for r in engine.rings:
		if r.hit:
			continue
		var c: Color = PAD_COLORS[int(r.col)]
		var a := _w2s(Vector2(0.0, r.y))
		var b := _w2s(Vector2(1.0, r.y))
		field.draw_line(a, b, Color(c, 0.3), 10.0)
		field.draw_line(a, b, c, 3.0)
		_mark(Vector2(s.x / 2.0, a.y), int(r.col), c, 12.0)
	# Pads.
	for p in engine.pads:
		var c2: Color = PAD_COLORS[int(p.col)]
		var tl := _w2s(Vector2(p.x - p.w * 0.5, p.y))
		var rr := Rect2(tl, Vector2(p.w * w, 18.0))
		field.draw_rect(Rect2(rr.position + Vector2(4, 6), rr.size), Color(0, 0, 0, 0.25))
		field.draw_rect(rr, c2.darkened(0.15))
		field.draw_rect(Rect2(rr.position, Vector2(rr.size.x, 5)), c2.lightened(0.3))
		_mark(rr.get_center() + Vector2(0, 2), int(p.col), Color(1, 1, 1, 0.75), 6.0)
		if p.cracked:
			var cx := rr.get_center().x
			field.draw_polyline(PackedVector2Array([Vector2(cx - 14, rr.position.y), Vector2(cx - 4, rr.end.y - 4), Vector2(cx + 3, rr.position.y + 6), Vector2(cx + 12, rr.end.y)]), Color(0, 0, 0, 0.6), 2.0)
	# Paint splats where matches landed.
	for sp in splats:
		var p2 := _w2s(sp[0])
		var col: Color = sp[1]
		field.draw_circle(p2, 10.0 + sp[2] * 6.0, Color(col, 0.5 * (1.0 - sp[2] / 2.0)))
	# The ball.
	var bp := _w2s(Vector2(engine.x, engine.y))
	var br := BbEngine.BALL_R * s.y * 0.8
	var bc: Color = PAD_COLORS[engine.color]
	field.draw_circle(bp, br * 1.5, Color(bc, 0.2))
	field.draw_circle(bp, br, bc)
	field.draw_circle(bp - Vector2(br, br) * 0.3, br * 0.35, Color(1, 1, 1, 0.85))
	_mark(bp, engine.color, Color(1, 1, 1, 0.8), br * 0.35)
	if saves > 0:
		field.draw_line(Vector2(ox, s.y - 6), Vector2(ox + w, s.y - 6), Color(1, 1, 1, 0.5), 3.0)
	if popup_t > 0.0:
		HomeKit.glow_text(field, Vector2(s.x / 2.0, s.y * 0.25), popup, 40, Color(HomeKit.GOLD, popup_t / 0.7))

## Shape per colour (circle, triangle, square): colour is never the only cue.
func _mark(p: Vector2, col: int, c: Color, r: float) -> void:
	match col:
		0:
			field.draw_arc(p, r, 0, TAU, 16, c, 2.0)
		1:
			field.draw_polyline(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, r * 0.8), p + Vector2(-r, r * 0.8), p + Vector2(0, -r)]), c, 2.0)
		_:
			field.draw_rect(Rect2(p - Vector2(r, r) * 0.8, Vector2(r, r) * 1.6), c, false, 2.0)

func _draw_home_logo(c: Control) -> void:
	var s := c.size
	for i in 3:
		var y := s.y * (0.85 - i * 0.25)
		var x := s.x * (0.3 + 0.2 * (i % 2))
		c.draw_rect(Rect2(x, y, s.x * 0.35, 12), PAD_COLORS[i])
	c.draw_circle(Vector2(s.x * 0.5, s.y * 0.2), minf(s.x, s.y) * 0.09, PAD_COLORS[2])

## A run lasts a few minutes, so it isn't saved (How to Play says so); ⏸ freezes it.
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
