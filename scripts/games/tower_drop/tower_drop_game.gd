extends Control

## Tower Drop: tap to slam the ball through the sliding trapdoors before the
## crusher comes down. Own design (2026-11-30).
## Landing menu style: S4 Monument ("monument", docs/MENU_STYLES.md): a tall tower
## under a big title; the two games before used the marquee and the split.

const TdEngine = preload("res://scripts/games/tower_drop/tower_drop_engine.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const MenuStyles = preload("res://scripts/games/tower_drop/menu_styles.gd")
const HomeKit = preload("res://scripts/games/tower_drop/home_kit.gd")
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/tower_drop/tower_drop_help.gd")
const DIFF_NAMES := ["Easy", "Normal", "Hard"]
const FLOOR_GAP := 0.2      # floor spacing, in screen heights

var info = null
var home
var engine
var started := false
var diff := 1
var skin := "classic"
var clock := 0.0
var fall := 0.0             # 1 -> 0 while the ball drops to the next floor
var squash := 0.0
var shake := 0.0
var popup := ""
var popup_t := 0.0
var shield := false

var field: Control
var score_label: Label
var end_dialog: Control

func _ready() -> void:
	preload("res://scripts/games/tower_drop/tower_drop_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = TdEngine.new()
	engine.reset(3, diff)
	_build_ui()
	_music("lively")

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	add_child(HomeKit.backdrop())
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
		"landing": "monument",
		"landing_style": MenuStyles,
		"title_colors": [Color("ff9a3d"), Color("ffd23d"), Color("ff5c3d")],
		"landing_colors": [Color("140a06"), Color("2a160c")],
		"menu_color": Color("ffb43c"),
		"help": HELP,
		"info": info,
		"accent": HomeKit.GOLD,
		"subtitle": "Slam through the trapdoors. Stay ahead of the crusher.",
		"logo": _draw_home_logo,
		"modes": [
			{"text": "▶  " + tr("Easy"), "action": _start.bind(0)},
			{"text": "▶  " + tr("Normal"), "action": _start.bind(1)},
			{"text": "▶  " + tr("Hard"), "action": _start.bind(2)},
		],
		"restart": _new_game,
		"helps": [{"text": "❤ Extra heart", "how": "Adds one heart to this run.", "action": _help_heart},
			{"text": "⏫ Push back", "how": "Shoves the crusher two floors back up.", "action": _help_push}],
		"board": "Best floors",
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
	fall = 0.0
	end_dialog.visible = false
	_update()

func _help_heart() -> void:
	if started:
		engine.hearts += 1
		_update()

func _help_push() -> void:
	if started:
		engine.room += 2.0

func _update() -> void:
	score_label.text = "%d   %s" % [engine.score, "❤".repeat(maxi(0, engine.hearts))]

func _on_field_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_slam()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_DOWN, KEY_S]:
		_slam()

func _slam() -> void:
	if not started or engine.over or fall > 0.3:
		return
	match engine.slam():
		"drop":
			fall = 1.0
			_sfx("whoosh")
			if engine.combo >= 2:
				popup = tr("Combo ×%d") % engine.combo
				popup_t = 0.8
		"spike":
			shake = 0.4
			_sfx("hit")
			_vibrate(40)
			if engine.over:
				_game_over()
		"thud":
			squash = 0.25
			_sfx("place")
	_update()

func _process(delta: float) -> void:
	clock += delta
	fall = maxf(0.0, fall - delta * 5.0)
	squash = maxf(0.0, squash - delta)
	shake = maxf(0.0, shake - delta)
	popup_t = maxf(0.0, popup_t - delta)
	if started and not engine.over:
		engine.step(minf(delta, 0.05))
		if engine.over:
			_sfx("explode")
			_game_over()
	field.queue_redraw()

func _game_over() -> void:
	started = false
	var msg := tr("Floors: %d") % engine.depth + "\n" + tr("Score: %d") % engine.score + " · " + tr("Best combo ×%d") % engine.best_combo
	if info:
		info.add("Games played")
		info.add("Floors dropped", engine.depth)
		info.high("Best combo", engine.best_combo)
		info.high("Best score (%s)" % DIFF_NAMES[diff], engine.score)
		if info.high("Best floors", engine.depth):
			msg += "\n" + tr("New best!")
			info.celebrate(tr("New best!"))
	end_dialog.get_meta("message_label").text = msg
	var t := create_tween()
	t.tween_interval(0.8)
	t.tween_callback(_show_end)

func _show_end() -> void:
	end_dialog.visible = true

# ---------- drawing ----------

func _palette() -> Dictionary:
	if skin == "voodoo":
		return {"wall": Color("1a0c26"), "floor": Color("6b2bd6"), "edge": Color("c48aff"), "spike": Color("39ff88"), "ball": Color("f0e8ff"), "crush": Color("2a1040")}
	return {"wall": Color("2b1a10"), "floor": Color("d98a3d"), "edge": Color("ffd08a"), "spike": Color("e8333f"), "ball": Color("ffffff"), "crush": Color("4a4a52")}

func _draw_field() -> void:
	var s := field.size
	var pal := _palette()
	var off := Vector2(randf_range(-6, 6), randf_range(-6, 6)) * (shake / 0.4)
	var tw := minf(s.x * 0.86, 560.0)
	var tx := (s.x - tw) / 2.0 + off.x
	var fh := s.y * FLOOR_GAP
	var ball_floor_y := s.y * 0.55 + off.y
	# The tower shaft.
	field.draw_rect(Rect2(tx - 14, 0, tw + 28, s.y), pal.wall)
	field.draw_rect(Rect2(tx, 0, tw, s.y), pal.wall.darkened(0.3))
	for i in 10:
		var by := fposmod(i * 90.0 - engine.depth * fh * 0.3, s.y)
		field.draw_rect(Rect2(tx - 14, by, 14, 4), pal.wall.lightened(0.1))
		field.draw_rect(Rect2(tx + tw, by + 40, 14, 4), pal.wall.lightened(0.1))
	# Floors: floor 0 under the ball, the rest below. While falling, everything is lifted.
	var lift := -fall * fh   # the camera follows the ball down: floors rise past it
	for i in engine.floors.size():
		var y: float = ball_floor_y + i * fh - lift
		if y > s.y + 20:
			break
		_draw_floor(engine.floors[i], tx, tw, y, pal)
	# The ball sits on floor 0 (or falls onto it).
	var br := minf(tw * 0.06, 28.0)
	var bx := tx + tw * TdEngine.BALL_X
	var by2 := ball_floor_y - br
	var sq := squash * 1.2
	field.draw_set_transform(Vector2(bx, by2 + br * sq * 0.5), 0.0, Vector2(1.0 + sq, 1.0 - sq))
	field.draw_circle(Vector2(3, 5), br, Color(0, 0, 0, 0.3))
	field.draw_circle(Vector2.ZERO, br, pal.ball)
	field.draw_circle(Vector2(-br * 0.35, -br * 0.35), br * 0.3, Color(1, 1, 1, 0.9))
	field.draw_set_transform(Vector2.ZERO)
	# What is under the ball: a small marker so the slam is readable.
	var surf: String = engine.surface()
	var mc: Color = Color("3ddc84") if surf == "gap" else (pal.spike if surf == "spike" else Color(1, 1, 1, 0.3))
	field.draw_line(Vector2(bx, ball_floor_y + 14), Vector2(bx, ball_floor_y + 30), mc, 4.0)
	# The crusher.
	var cy: float = ball_floor_y - br * 2.0 - engine.room * fh
	field.draw_rect(Rect2(tx, -10, tw, cy + 10), pal.crush)
	var teeth := PackedVector2Array()
	var n := 12
	for i in n:
		var x0 := tx + tw * i / n
		var x1 := tx + tw * (i + 1) / n
		teeth.append_array([Vector2(x0, cy), Vector2((x0 + x1) / 2.0, cy + 22), Vector2((x0 + x1) / 2.0, cy + 22), Vector2(x1, cy)])
	field.draw_multiline(teeth, pal.crush.lightened(0.3), 5.0)
	var danger := clampf(1.0 - engine.room / 1.5, 0.0, 1.0)
	if danger > 0.0:
		field.draw_rect(Rect2(Vector2.ZERO, s), Color(1, 0, 0, 0.18 * danger * (0.6 + 0.4 * sin(clock * 12.0))))
	if popup_t > 0.0:
		HomeKit.glow_text(field, Vector2(s.x / 2.0, ball_floor_y - fh * 1.2), popup, 40, Color(HomeKit.GOLD, popup_t / 0.8))

## One floor: solid strip with the trapdoor gap cut out and spike strips on top.
## The pattern wraps, so each segment may be drawn in two pieces.
func _draw_floor(f: Dictionary, tx: float, tw: float, y: float, pal: Dictionary) -> void:
	var th := 16.0
	field.draw_rect(Rect2(tx, y, tw, th), pal.floor)
	field.draw_rect(Rect2(tx, y, tw, 3), pal.edge)
	for piece in _pieces(float(f.gap[0]) + float(f.off), float(f.gap[1])):
		field.draw_rect(Rect2(tx + tw * piece[0], y - 1, tw * piece[1], th + 2), Color(0, 0, 0, 0.92))
	for sp in f.spikes:
		for piece in _pieces(float(sp[0]) + float(f.off), float(sp[1])):
			var x0: float = tx + tw * piece[0]
			var w: float = tw * piece[1]
			# Zigzag teeth as one cheap multiline (draw_colored_polygon per tooth costs ~0.1 ms each).
			var k := maxi(1, int(w / 12.0))
			var zz := PackedVector2Array()
			for i in k:
				var a := x0 + w * i / k
				var b := x0 + w * (i + 1) / k
				zz.append_array([Vector2(a, y), Vector2((a + b) / 2.0, y - 12), Vector2((a + b) / 2.0, y - 12), Vector2(b, y)])
			field.draw_rect(Rect2(x0, y - 4, w, 4), pal.spike)
			field.draw_multiline(zz, pal.spike, 3.0)

static func _pieces(a: float, w: float) -> Array:
	a = fposmod(a, 1.0)
	if a + w <= 1.0:
		return [[a, w]]
	return [[a, 1.0 - a], [0.0, a + w - 1.0]]

func _draw_home_logo(c: Control) -> void:
	var s := c.size
	var w := minf(s.x * 0.5, 220.0)
	var x := (s.x - w) / 2.0
	for i in 4:
		var y := s.y * 0.35 + i * s.y * 0.15
		c.draw_rect(Rect2(x, y, w, 10), Color("d98a3d"))
		c.draw_rect(Rect2(x + w * (0.2 + i * 0.15), y - 1, w * 0.2, 12), Color.BLACK)
	c.draw_circle(Vector2(s.x / 2.0, s.y * 0.35 - 16), 14, Color.WHITE)
	c.draw_rect(Rect2(x, 0, w, s.y * 0.15), Color("4a4a52"))

func _on_pause() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _set_skin(name_: String) -> void:
	skin = name_

func _current_skin() -> String:
	return skin

func _vibrate(ms: int) -> void:
	var st = get_node_or_null("/root/Settings")
	if st and st.has_method("vibrate"):
		st.vibrate(ms)

func _sfx(n: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(n)

func _music(style: String) -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play(style, self, 0, 1.5)
