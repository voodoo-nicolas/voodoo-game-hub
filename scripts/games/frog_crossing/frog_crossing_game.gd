extends Control

## Frog Crossing -- swipe (or use the arrows) to hop.

const FCEngine = preload("res://scripts/games/frog_crossing/frog_crossing_engine.gd")
## Menus: carousel standard, stock tier, since 2026-12-24 (was S11 Sticker Board, menu_styles.gd).
const Carousel = preload("res://scripts/games/frog_crossing/frog_crossing_carousel.gd")
const HomeKit = preload("res://scripts/games/frog_crossing/home_kit.gd")
const SoundLib = preload("res://scripts/games/frog_crossing/sound_lib.gd")
# Recorded sounds from the shared library (Dec-2026 audit); the rest stay on the Sfx autoload.
const LIB_SOUNDS := {"jump": "creature/cute", "hit": "impact/punch_medium", "powerup": "reward/accomplished"}
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const UI = preload("res://scripts/common/ui.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it,
## and the game must still run there (without the ? button).
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"

const BEST_PATH := "user://frog_crossing_best.json"
const SAVE_PATH := "user://frog_crossing_save.json"   # a game in play (Resume)
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"  # [Dec-2026 audit] STANDARDS §18; APK-side, load() guarded
var cloud: Node = null  # CloudSave: the best score follows the account
const CAR_COLORS := [Color(0.95, 0.3, 0.3), Color(0.3, 0.6, 1), Color(1, 0.8, 0.2), Color(0.8, 0.4, 1), Color(1, 0.55, 0.2)]

var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit: Home screen + pause menu
var engine: FCEngine
var board: Control
var info_label: Label
var start_dialog: ColorRect
var over_dialog: ColorRect
var pause_dialog: ColorRect
var running := false
var best: int = 0
var swipe_start := Vector2.ZERO

## Look (STANDARDS §9): "classic" = a daytime road and river (grey road, blue water, brown logs, green
## grass, normal cars); "voodoo" = the neon skull view with lava in place of road and water.
var skin: String = "classic"
var bg: ColorRect

func _set_skin(name: String) -> void:
	skin = "voodoo" if name == "voodoo" else "classic"
	if bg:
		bg.color = Color("5fb4e8") if skin == "classic" else HomeKit.BG
		if bg.get_child_count() > 0:
			bg.get_child(0).visible = skin != "classic"
	if board:
		board.queue_redraw()

func _current_skin() -> String:
	return skin

func _is_classic() -> bool:
	return skin == "classic"

func _ready() -> void:
	preload("res://scripts/games/frog_crossing/frog_crossing_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = FCEngine.new()
	var data = SaveUtil.read(BEST_PATH)
	if data != null:
		best = int(data.get("best", 0))
	_build_ui()
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("frog_crossing", BEST_PATH, _cloud_score, _on_cloud_best)
		add_child(cloud)
	_play_music()
	engine.reset()
	_update_info()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	bg = HomeKit.backdrop()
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
	title.text = tr("🐸 Road Hopper")
	title.add_theme_font_size_override("font_size", 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(title)
	var restart_btn := Button.new()
	restart_btn.text = "↺"
	restart_btn.custom_minimum_size = Vector2(76, 64)
	restart_btn.add_theme_font_size_override("font_size", 30)
	restart_btn.add_theme_font_size_override("font_size", 26)
	_bare_white(restart_btn)
	restart_btn.pressed.connect(_start)
	bar.add_child(restart_btn)

	info_label = Label.new()
	info_label.add_theme_font_size_override("font_size", 25)
	info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(info_label)

	board = Control.new()
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.mouse_filter = Control.MOUSE_FILTER_STOP
	board.clip_contents = true
	board.draw.connect(_draw_board)
	board.gui_input.connect(_on_board_input)
	mid = HBoxContainer.new()   # the board, and in a wide window the arrows beside it
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(mid)
	mid.add_child(board)

	var pad := GridContainer.new()
	pad.columns = 3
	pad.add_theme_constant_override("h_separation", 8)
	pad.add_theme_constant_override("v_separation", 4)
	var pc := CenterContainer.new()
	pc.add_child(pad)
	var pm := MarginContainer.new()
	pm.add_theme_constant_override("margin_bottom", 24)
	pm.add_child(pc)
	root.add_child(pm)
	pad_box = pm
	pad_home = root
	resized.connect(_place_pad)
	var arrows := {1: ["▲", Vector2i(0, -1)], 3: ["◀", Vector2i(-1, 0)], 5: ["▶", Vector2i(1, 0)], 7: ["▼", Vector2i(0, 1)]}
	for i in 9:
		if arrows.has(i):
			var b := Button.new()
			b.text = arrows[i][0]
			b.custom_minimum_size = Vector2(120, 64)
			b.add_theme_font_size_override("font_size", 30)
			b.focus_mode = Control.FOCUS_NONE
			b.set_meta("sfx", "")  # a hop plays "jump"
			b.add_theme_font_size_override("font_size", 46)
			_bare_white(b)   # bare arrows since 2026-12-24 (four boxed tiles before, §19f)
			b.pressed.connect(_hop.bind(arrows[i][1]))
			pad.add_child(b)
		else:
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(120, 64 if i < 3 or i > 5 else 64)
			pad.add_child(gap)

	start_dialog = UI.build_dialog(tr("🐸 Road Hopper"), [
		{"text": tr("Start"), "action": _start},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	start_dialog.get_meta("message_label").text = tr("Swipe to hop. Dodge the cars, ride the logs, and land on all five glowing lily pads at the top!")
	add_child(start_dialog)
	over_dialog = UI.build_dialog(tr("Game Over"), [
		# (until 2026-12-24: {"text": tr("Play Again"), "action": _start})
		{"text": tr("Play Again"), "action": _on_over_main},
		{"text": tr("❤ Continue"), "action": _on_over_second},
		{"text": tr("🏠 Home"), "action": _go_home},
	], true)
	add_child(over_dialog)
	_find_over_buttons()
	_bare_dialog()
	pause_dialog = UI.build_dialog(tr("Paused"), [
		{"text": tr("Resume"), "action": _resume},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	])
	add_child(pause_dialog)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(preload("res://scripts/games/frog_crossing/frog_crossing_help.gd"))
	_build_home()
	if info:
		add_child(info)
		if best > 0:
			info.high("Best score", best)
	add_child(SettingsDrawer.new())
	_place_pad()

func _start() -> void:
	SaveUtil.delete(SAVE_PATH)
	helped = false
	hold = 0.0
	_clear_fx()
	engine.reset()
	over_dialog.visible = false
	running = true

func _resume() -> void:
	running = true

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_node_ready() and running and home:
			home.pause()

func _hop(d: Vector2i) -> void:
	if running:
		_sfx("jump")
		hold = 0.0
		var from := engine.frog
		engine.hop(d)
		if engine.frog != from:
			facing = Vector2(d).angle() + PI / 2.0
			hop_off = from - engine.frog if engine.events.is_empty() and not calm else Vector2.ZERO

func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed):
		return
	match event.keycode:
		KEY_UP: _hop(Vector2i(0, -1))
		KEY_DOWN: _hop(Vector2i(0, 1))
		KEY_LEFT: _hop(Vector2i(-1, 0))
		KEY_RIGHT: _hop(Vector2i(1, 0))

func _update_info() -> void:
	info_label.text = tr("Level %d   Score: %d   Lives: %s   Best: %d") % [engine.level, engine.score, "♥".repeat(max(0, engine.lives)), best]
	# big scores, Spanish and extra-large text stay on one line
	var font := info_label.get_theme_font("font")
	var fs := 25
	while fs > 12 and font.get_string_size(info_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > size.x - 24.0:
		fs -= 1
	if info_label.get_theme_font_size("font_size") != fs:
		info_label.add_theme_font_size_override("font_size", fs)

func _process(delta: float) -> void:
	_fx_step(minf(delta, 0.05))
	if running and hold > 0.0:   # after Resume or Continue: a moment to look (a hop ends it)
		hold -= delta
	elif running:
		engine.step(min(delta, 0.05))
	if running:
		_watch_events()
		if engine.over:
			_game_over()
	_update_info()
	board.queue_redraw()

## Sounds and effects of what happened. (Until 2026-12-24 lives and level were compared around step() alone, but
## homes, levels and the hedge happen in hop(): no level-up sound, no sound for a jump into the hedge.)
func _watch_events() -> void:
	for e in engine.events:
		var at: Vector2 = e[1] + Vector2(0.5, 0.5)
		match e[0]:
			"home":
				_autoload_sfx("pickup")
				_burst(at, 18, 3.5, Color(1, 0.88, 0.3))
			"level":
				_sfx("powerup")
				for k in FCEngine.HOMES:
					_burst(Vector2(k + 0.5, 0.5), 16, 5.0, [Color(1, 0.88, 0.3), Color(0.5, 1, 0.4), Color(1, 0.6, 0.8)][k % 3])
			_:
				_sfx("hit")
				facing = 0.0
				_burst(at, 22, 4.0, Color(0.75, 0.92, 1.0) if e[0] == "river" and _is_classic() else Color(1.0, 0.6, 0.15) if e[0] == "river" else Color(0.4, 0.9, 0.35))
				if e[0] == "river" and not calm:
					rings.append([at, 1.0])
	if not engine.events.is_empty():
		hop_off = Vector2.ZERO
	engine.events.clear()

func _game_over() -> void:
	running = false
	SaveUtil.delete(SAVE_PATH)
	if not helped:   # a helped game never reaches a record: counted at its first game over
		if engine.score > best:
			best = engine.score
			SaveUtil.write(BEST_PATH, {"best": best})
			if cloud:
				cloud.saved()
		if info:
			info.add("Games played")
			info.best("Best score", best)
			info.high("Highest level", engine.level)
	over_dialog.get_meta("message_label").text = tr("Score: %d") % engine.score + "\n" + tr("Best: %d") % best + _helped_note()
	_set_over_buttons()
	over_dialog.visible = true

# ---------- drawing ----------

func _cell() -> float:
	return floor(min(board.size.x / FCEngine.COLS, board.size.y / (FCEngine.ROWS + 0.6)))

func _origin() -> Vector2:
	var c := _cell()
	return Vector2((board.size.x - c * FCEngine.COLS) / 2.0, (board.size.y - c * (FCEngine.ROWS + 0.6)) / 2.0 + c * 0.6)

func _draw_board() -> void:
	if engine.lanes.is_empty():
		return
	var c := _cell()
	var o := _origin()
	var width := c * FCEngine.COLS
	var span := float(FCEngine.COLS + 4)
	# time bar
	board.draw_rect(Rect2(o + Vector2(0, -c * 0.45), Vector2(width * engine.time_left / FCEngine.LIFE_TIME, c * 0.25)),
		Color(0.4, 0.9, 0.4) if engine.time_left > 8.0 else Color(1, 0.4, 0.3))
	var t := Time.get_ticks_msec() / 1000.0
	var field := Rect2(o.x, o.y, width, c * FCEngine.ROWS)
	for r in FCEngine.ROWS:
		var y := o.y + r * c
		var lane: Dictionary = engine.lanes[r]
		var row_rect := Rect2(o.x, y, width, c)
		if r == 0:
			_draw_hedge(row_rect, c)
		elif lane.kind == "river":
			_draw_water(row_rect, c, t, lane.speed)
		elif lane.kind == "road":
			if _is_classic():
				board.draw_rect(row_rect, Color(0.29, 0.30, 0.33))
			else:
				_draw_lava(row_rect, c, t, lane.speed)
			if r < 11:  # dashed line between this road lane and the next
				var x := 0.0
				var dash := Color(1, 1, 1, 0.8) if _is_classic() else Color(HomeKit.MAGENTA, 0.6)
				while x < width:
					board.draw_rect(Rect2(o.x + x + c * 0.3, y + c - 2, c * 0.45, 4), dash)
					x += c
		else:
			_draw_grass(row_rect, c, r)
		for i in lane.objects.size():
			var obj: Dictionary = lane.objects[i]
			var ox := FCEngine.object_x(obj)
			for shift in [-span, 0.0, span]:
				var full := Rect2(o.x + (ox + shift) * c, y + c * 0.12, obj.len * c, c * 0.76)
				if full.intersection(row_rect).size.x <= 1.0:
					continue
				if lane.kind == "river":
					_draw_log(full, c)
				else:
					_draw_car(full, c, CAR_COLORS[(r + i) % CAR_COLORS.size()], lane.speed > 0)
	# Cars and logs wrap around; cover what's drawn past the sides.
	var cover: Color = Color("5fb4e8") if _is_classic() else HomeKit.BG
	board.draw_rect(Rect2(0, field.position.y, field.position.x, field.size.y), cover)
	board.draw_rect(Rect2(field.end.x, field.position.y, board.size.x - field.end.x, field.size.y), cover)
	# homes: lily pads in gaps of the hedge, pulsing gold while still empty
	for k in FCEngine.HOMES.size():
		var hc := Vector2(o.x + (FCEngine.HOMES[k] + 0.5) * c, o.y + c * 0.5)
		if engine.homes[k]:
			_draw_lily_pad(hc, c, 0.0)
			_draw_frog(hc, c * 0.8)
		else:
			_draw_lily_pad(hc, c, 0.5 + 0.5 * sin(t * 4.0 + k))
	if not engine.over:
		var alpha := 1.0 if engine.death_flash <= 0.0 else 0.4
		var up := sin(hop_off.length() * PI) if hop_off.length() < 1.0 else 0.0   # the hop: a short glide, bigger halfway
		_draw_frog(o + (engine.frog + hop_off + Vector2(0.5, 0.5)) * c, c * (0.8 + 0.2 * up), alpha, facing)
	for g in rings:   # [place, life 1..0]
		board.draw_arc(o + g[0] * c, c * (1.3 - g[1]), 0, TAU, 24, Color(1, 1, 1, 0.8 * g[1]) if _is_classic() else Color(1, 0.7, 0.2, 0.8 * g[1]), c * 0.06)
	for b in bits:   # [place, speed, seconds left, colour] in cells
		board.draw_rect(Rect2(o + (b[0] - Vector2(0.06, 0.06)) * c, Vector2(0.12, 0.12) * c), Color(b[3], clampf(b[2] * 2.5, 0.0, 1.0)))

## The goal row: a dark band edged in purple, with a nook at each home.
func _draw_hedge(row: Rect2, c: float) -> void:
	if _is_classic():
		board.draw_rect(row, Color(0.13, 0.42, 0.18))
		for hx in FCEngine.HOMES:
			board.draw_rect(Rect2(row.position.x + hx * c + c * 0.06, row.position.y + c * 0.1, c * 0.88, c * 0.9), Color(0.16, 0.45, 0.78))
		return
	board.draw_rect(row, Color(0.06, 0.03, 0.12))
	HomeKit.glow_line(board, Vector2(row.position.x, row.end.y - 1), Vector2(row.end.x, row.end.y - 1), HomeKit.PURPLE, 2.0)
	for hx in FCEngine.HOMES:
		var nook := Rect2(row.position.x + hx * c + c * 0.06, row.position.y + c * 0.1, c * 0.88, c * 0.9)
		board.draw_rect(nook, Color(0.03, 0.08, 0.2))
		HomeKit.glow_rect(board, nook, HomeKit.BLUE, 1.5)

## A neon lily pad; `glow` (0..1) rings it in gold to say "jump in here".
func _draw_lily_pad(center: Vector2, c: float, glow: float) -> void:
	var r := c * 0.36
	if _is_classic():
		if glow > 0.0:
			board.draw_arc(center, r + c * 0.07, 0, TAU, 32, Color(1, 0.9, 0.3, 0.3 + 0.6 * glow), c * 0.06, true)
		board.draw_circle(center, r, Color(0.2, 0.6, 0.25))
		board.draw_circle(center + Vector2(-r * 0.35, -r * 0.35), c * 0.07, Color(1, 0.6, 0.75))
		return
	if glow > 0.0:
		board.draw_arc(center, r + c * 0.07, 0, TAU, 32, Color(HomeKit.GOLD, 0.3 + 0.6 * glow), c * 0.06, true)
	var pad := PackedVector2Array()
	for i in 29:  # a circle missing a wedge
		var a := deg_to_rad(20.0 + i * 11.4)
		pad.append(center + Vector2(cos(a), sin(a)) * r)
	pad.append(center)
	board.draw_colored_polygon(pad, Color(HomeKit.LIME, 0.2))
	HomeKit.glow_polyline(board, pad, HomeKit.LIME, maxf(1.5, c * 0.03), true)
	board.draw_circle(center + Vector2(-r * 0.35, -r * 0.35), c * 0.07, HomeKit.PINK)

## Deep water with cyan ripples drifting the way the current flows.
func _draw_water(row: Rect2, c: float, t: float, speed: float) -> void:
	if not _is_classic():
		_draw_lava(row, c, t, speed)
		return
	board.draw_rect(row, Color(0.16, 0.45, 0.78))
	var wave := fmod(t * speed * 0.6, 1.0)
	for j in 2:
		var wy := row.position.y + c * (0.3 + 0.4 * j)
		var wx := row.position.x + (wave + 0.5 * j) * c - c
		while wx < row.end.x:
			board.draw_line(Vector2(wx, wy), Vector2(wx + c * 0.35, wy), Color(1, 1, 1, 0.35), maxf(1.0, c * 0.04))
			wx += c * 1.3

## Lava for the skull look: dark crust, a bright glowing seam drifting the way the lane moves, ember dots.
func _draw_lava(row: Rect2, c: float, t: float, speed: float) -> void:
	board.draw_rect(row, Color(0.28, 0.04, 0.02))
	var drift := fmod(t * speed * 0.5, 1.0)
	for j in 2:
		var y := row.position.y + c * (0.3 + 0.4 * j)
		var x := row.position.x + (drift + 0.5 * j) * c - c
		while x < row.end.x:
			board.draw_line(Vector2(x, y), Vector2(x + c * 0.5, y), Color(1.0, 0.45, 0.05, 0.85), maxf(1.5, c * 0.07))
			board.draw_line(Vector2(x + c * 0.1, y), Vector2(x + c * 0.35, y), Color(1.0, 0.85, 0.3, 0.9), maxf(1.0, c * 0.03))
			x += c * 1.3


## The safe banks: dark ground with faint lime tufts.
func _draw_grass(row: Rect2, c: float, r: int) -> void:
	var day := _is_classic()
	board.draw_rect(row, Color(0.27, 0.62, 0.25) if day else Color(0.03, 0.09, 0.06))
	for i in int(row.size.x / c):
		var k := (i * 7 + r * 13) % 5
		var p := Vector2(row.position.x + (i + 0.2 + k * 0.12) * c, row.position.y + c * (0.3 + 0.1 * (k % 3)))
		for dx in [-1.0, 0.0, 1.0]:
			board.draw_line(p + Vector2(dx * c * 0.05, c * 0.12), p + Vector2(dx * c * 0.09, -c * 0.02), Color(0.15, 0.45, 0.15) if day else Color(HomeKit.LIME, 0.3), maxf(1.0, c * 0.035))

func _draw_log(rect: Rect2, c: float) -> void:
	if _is_classic():
		var lb := StyleBoxFlat.new()
		lb.bg_color = Color(0.55, 0.36, 0.18)
		lb.set_corner_radius_all(int(c * 0.3))
		lb.border_color = Color(0.33, 0.2, 0.09)
		lb.set_border_width_all(maxi(2, int(c * 0.05)))
		board.draw_style_box(lb, rect)
		var ly := rect.position.y + rect.size.y * 0.5
		var lx := rect.position.x + c * 0.4
		while lx < rect.end.x - c * 0.5:
			board.draw_line(Vector2(lx, ly), Vector2(lx + c * 0.4, ly), Color(0.33, 0.2, 0.09, 0.8), maxf(1.0, c * 0.03))
			lx += c * 0.9
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(HomeKit.GOLD, 0.18)
	sb.set_corner_radius_all(int(c * 0.3))
	sb.border_color = HomeKit.GOLD
	sb.set_border_width_all(maxi(2, int(c * 0.05)))
	sb.shadow_color = Color(HomeKit.GOLD, 0.3)
	sb.shadow_size = int(c * 0.12)
	board.draw_style_box(sb, rect)
	var y1 := rect.position.y + rect.size.y * 0.5
	var x := rect.position.x + c * 0.4
	while x < rect.end.x - c * 0.5:  # grain
		board.draw_line(Vector2(x, y1), Vector2(x + c * 0.4, y1), Color(HomeKit.GOLD, 0.45), maxf(1.0, c * 0.03))
		x += c * 0.9

## Car (1 cell) or truck (longer): a glowing outline in the car's colour,
## a windshield and headlights at the front (the way it drives).
func _draw_car(full: Rect2, c: float, color: Color, right: bool) -> void:
	var body := full.grow(-c * 0.06)
	var sb := StyleBoxFlat.new()
	if _is_classic():
		sb.bg_color = color
		sb.set_corner_radius_all(int(c * 0.18))
		sb.border_color = color.darkened(0.45)
		sb.set_border_width_all(maxi(2, int(c * 0.04)))
		board.draw_style_box(sb, body)
		var cdir := 1.0 if right else -1.0
		var cfront: float = body.end.x if right else body.position.x
		var cglass: float = cfront - cdir * c * 0.42 - (c * 0.18 if right else 0.0)
		board.draw_rect(Rect2(cglass, body.position.y + body.size.y * 0.2, c * 0.16, body.size.y * 0.6), Color(0.75, 0.9, 1.0))
		var chl: float = cfront - (c * 0.08 if right else 0.0)
		for chy in [body.position.y + body.size.y * 0.15, body.end.y - body.size.y * 0.15 - c * 0.08]:
			board.draw_rect(Rect2(chl, chy, c * 0.08, c * 0.08), Color(1, 1, 0.7))
		return
	sb.bg_color = Color(color, 0.22)
	sb.set_corner_radius_all(int(c * 0.18))
	sb.border_color = color
	sb.set_border_width_all(maxi(2, int(c * 0.05)))
	sb.shadow_color = Color(color, 0.35)
	sb.shadow_size = int(c * 0.12)
	board.draw_style_box(sb, body)
	var dir := 1.0 if right else -1.0
	var front_x: float = body.end.x if right else body.position.x
	var glass_x: float = front_x - dir * c * 0.42 - (c * 0.18 if right else 0.0)
	board.draw_rect(Rect2(glass_x, body.position.y + body.size.y * 0.2, c * 0.16, body.size.y * 0.6), Color(color.lightened(0.5), 0.8))
	var hl_x: float = front_x - (c * 0.08 if right else 0.0)
	for hy in [body.position.y + body.size.y * 0.15, body.end.y - body.size.y * 0.15 - c * 0.08]:
		board.draw_rect(Rect2(hl_x, hy, c * 0.08, c * 0.08), Color.WHITE)

func _draw_frog(at: Vector2, size: float, alpha: float = 1.0, turn: float = 0.0) -> void:
	board.draw_set_transform(at, turn)   # it looks the way it hopped
	_draw_frog_up(Vector2.ZERO, size, alpha)
	board.draw_set_transform(Vector2.ZERO)

func _draw_frog_up(center: Vector2, size: float, alpha: float) -> void:
	if _is_classic():
		var fg := Color(0.2, 0.75, 0.2, alpha)
		for fx in [-1, 1]:
			board.draw_circle(center + Vector2(fx * size * 0.36, size * 0.3), size * 0.12, fg.darkened(0.2))
			board.draw_circle(center + Vector2(fx * size * 0.36, -size * 0.2), size * 0.11, fg.darkened(0.2))
		board.draw_circle(center, size * 0.36, fg)
		for fx in [-1, 1]:
			board.draw_circle(center + Vector2(fx * size * 0.16, -size * 0.32), size * 0.12, Color(1, 1, 1, alpha))
			board.draw_circle(center + Vector2(fx * size * 0.16, -size * 0.34), size * 0.06, Color(0, 0, 0, alpha))
		return
	var green := Color(HomeKit.LIME, alpha)
	for sx in [-1, 1]:
		board.draw_circle(center + Vector2(sx * size * 0.36, size * 0.3), size * 0.12, Color(green, alpha * 0.6))
		board.draw_circle(center + Vector2(sx * size * 0.36, -size * 0.2), size * 0.11, Color(green, alpha * 0.6))
	HomeKit.glow_circle(board, center, size * 0.36, green, maxf(2.0, size * 0.05), 0.35 * alpha)
	for sx in [-1, 1]:
		board.draw_circle(center + Vector2(sx * size * 0.16, -size * 0.32), size * 0.12, Color(1, 1, 1, alpha))
		board.draw_circle(center + Vector2(sx * size * 0.16, -size * 0.34), size * 0.06, Color(0, 0, 0, alpha))

func _on_board_input(event: InputEvent) -> void:
	if not running:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			swipe_start = event.position
		else:
			var d: Vector2 = event.position - swipe_start
			if d.length() < 20.0:
				_hop(Vector2i(0, -1))   # a plain tap hops forward
			elif abs(d.x) > abs(d.y):
				_hop(Vector2i(1 if d.x > 0 else -1, 0))
			else:
				_hop(Vector2i(0, 1 if d.y > 0 else -1))

# ---------- result card + Continue (the kit's help) ----------

var helped := false          # this game used its Continue
var over_main: Button        # the card's one boxed button: Continue while there is a help, else Play Again
var over_second: Button      # the other of the two, bare
var help_out: Label          # the wait, inside the card, shown on a tap

## Two drawn bars for Pause (no box, §19f).
func _draw_pause(b: Button) -> void:
	var c := b.size * 0.5
	for dx in [-11.0, 5.0]:
		b.draw_rect(Rect2(c.x + dx, c.y - 14.0, 6.0, 28.0).grow(2.0), Color(0, 0, 0, 0.45))
		b.draw_rect(Rect2(c.x + dx, c.y - 14.0, 6.0, 28.0), Color.WHITE)

func _over_box() -> Node:
	return over_dialog.get_meta("message_label").get_parent()

## Result card (§19f): only the first button keeps its box; the rest, and anything the app adds later, is bare text.
func _bare_dialog() -> void:
	_bare_dialog_buttons()
	_over_box().child_entered_tree.connect(_on_dialog_child)

func _on_dialog_child(_c: Node) -> void:
	_bare_dialog_buttons.call_deferred()

func _bare_dialog_buttons() -> void:
	var first := true
	for c in _over_box().get_children():
		if c is Button:
			if not first and not c.has_meta("fr_bare"):
				c.set_meta("fr_bare", true)
				HomeKit.bare_button(c, Color(0.8, 0.95, 1.0))
			first = false

func _find_over_buttons() -> void:
	var box := _over_box()
	var bs: Array = box.get_children().filter(func(c): return c is Button)
	over_main = bs[0]
	over_second = bs[1]
	help_out = HomeKit.label("", 22, Color(0.8, 0.95, 1.0), true)
	help_out.name = "HelpOut"
	help_out.custom_minimum_size = Vector2(300, 0)
	help_out.mouse_filter = Control.MOUSE_FILTER_STOP
	help_out.visible = false
	help_out.gui_input.connect(_on_help_out_input)
	box.add_child(help_out)
	box.move_child(help_out, over_main.get_index())

func _on_help_out_input(ev: InputEvent) -> void:
	home._help_offer_input(ev)

func _helped_note() -> String:
	return "\n" + tr("Record counted before the Continue.") if helped else ""

## A finished game, first time.
func _may_continue() -> bool:
	return not helped and engine.over

func _can_continue() -> bool:
	return _may_continue() and HomeKit.helps_left(home._game_id()) > 0

func _set_over_buttons() -> void:
	help_out.visible = false
	var n: int = HomeKit.helps_left(home._game_id())
	over_main.text = tr("Continue").to_upper() + "  ❤ %d" % n if _can_continue() else tr("Play Again")
	over_second.text = tr("Play Again") if _can_continue() else tr("❤ Continue")
	over_second.visible = _may_continue()
	over_second.modulate.a = 1.0 if _can_continue() else 0.65

func _on_over_main() -> void:
	if _can_continue():
		home.try_help(_help_continue)
	else:
		_start()

func _on_over_second() -> void:
	if _can_continue():
		_start()
		return
	help_out.text = HomeKit.help_out_text(home._game_id())
	help_out.visible = true

## Three lives again in the same level.
func _help_continue() -> bool:
	if not _may_continue():
		return false
	engine.revive()
	helped = true
	running = true
	hold = 1.2
	over_dialog.visible = false
	_clear_fx()
	_sfx("powerup")
	_save_game()
	return true

# ---------- save / resume (§6) ----------

var hold := 0.0   # seconds everything stands still after Resume or Continue

## The kit calls this when a game is left (Home, the app put away).
func _save_game() -> void:
	if not running or engine.over:
		return
	var d := engine.to_dict()
	d["helped"] = helped
	SaveUtil.write(SAVE_PATH, d)

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	return tr("Level %d") % int(d.get("level", 1)) if d is Dictionary else ""

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary or not engine.from_dict(d):
		_start()
		return
	helped = bool(d.get("helped", false))
	_clear_fx()
	over_dialog.visible = false
	running = true
	hold = 1.2

# ---------- layout ----------

var mid: HBoxContainer
var pad_box: Control
var pad_home: Control

## Upright: the arrows under the board. Wide window: beside it, so the board gets the whole height.
func _place_pad() -> void:
	if mid == null or pad_box == null:
		return
	var to: Control = mid if size.x > size.y * 1.2 else pad_home
	if pad_box.get_parent() != to:
		pad_box.reparent(to, false)

## White sign, dark edge, no box: reads on the daylight sky and on the night look.
func _bare_white(b: Button) -> void:
	HomeKit.bare_button(b, Color.WHITE)
	for k in ["font_color", "font_hover_color", "font_focus_color"]:
		b.add_theme_color_override(k, Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color(1, 0.9, 0.3))
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.45))
	b.add_theme_constant_override("outline_size", 8)

# ---------- looks only: the hop, splashes, bits ----------

var hop_off := Vector2.ZERO   # from the frog's new square back to where it is still drawn
var facing := 0.0
var bits: Array = []
var rings: Array = []
var calm := false   # ✨ Effects: Reduced -> none of it

func _clear_fx() -> void:
	bits.clear()
	rings.clear()
	hop_off = Vector2.ZERO
	facing = 0.0
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://fx.json")) if FileAccess.file_exists("user://fx.json") else null
	calm = d is Dictionary and bool(d.get("reduce", false))

func _fx_step(delta: float) -> void:
	hop_off = hop_off.move_toward(Vector2.ZERO, delta * 11.0)
	for b in bits:
		b[0] += b[1] * delta
		b[1] = b[1] * (1.0 - 3.0 * delta) + Vector2(0, 5.0 * delta)
		b[2] -= delta
	bits = bits.filter(func(b): return b[2] > 0.0)
	for g in rings:
		g[1] -= delta * 2.0
	rings = rings.filter(func(g): return g[1] > 0.0)

func _burst(at: Vector2, n: int, speed: float, col: Color) -> void:
	if calm:
		return
	for i in n:
		bits.append([at, Vector2.from_angle(randf() * TAU) * speed * randf_range(0.3, 1.0), randf_range(0.3, 0.8), col])

# ---------- box-count / screenshot hooks (tools/box_steps.json) ----------

## The frog on a log, two homes filled.
func review_play() -> void:
	seed(4)
	home.play_now(_start)
	engine.homes = [true, false, false, true, false]
	engine.score = 420
	for i in 60 * 20:
		engine.step(1.0 / 60.0)
		if review_safe() and engine.frog.y > 3.0:
			engine.hop(Vector2i(0, -1))
		engine.lives = 3
		if engine.frog.y <= 3.0:
			break
	engine.events.clear()
	engine.death_flash = 0.0
	hold = 1.0

## Is the square ahead safe now and for a moment? (the pictures' and the test's simple pilot)
func review_safe() -> bool:
	var lane: Dictionary = engine.lanes[int(engine.frog.y) - 1]
	var x: float = engine.frog.x + 0.5
	if lane.kind == "road":
		for k in 5:
			for o in lane.objects:
				if FCEngine._covers(o, x - lane.speed * k * 0.15, 0.45):
					return false
		return true
	if lane.kind == "river":
		return lane.objects.any(func(o): return FCEngine._covers(o, x, -0.4))
	return true

func review_over() -> void:
	hold = 0.0
	engine.lives = 0
	engine.over = true

func review_over_out() -> void:
	while HomeKit.use_help(home._game_id()):
		pass
	_set_over_buttons()
	_on_over_second()

# ---------- Home screen (home_kit.gd) ----------

const TITLE_FOR_HOME := preload("res://scripts/games/frog_crossing/frog_crossing_help.gd").TITLE

func _build_home() -> void:
	home = HomeKit.new({
		# Carousel standard since 2026-12-24 (frog_crossing_carousel.gd). Was "landing": "stickers" (S11), "landing_style": MenuStyles.
		"landing": "carousel",
		"landing_style": Carousel,
		"card_look": Callable(Carousel, "card_look"),
		"pause_look": Callable(Carousel, "pause_look"),
		"thread": Callable(Carousel, "thread"),
		"records": true,       # one 🏆 Records screen (leaderboard, achievements, stats)
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"title_font": "res://games/frog_crossing/title.ttf",
		"title_colors": [Color("4cd964"), Color("a6e22e"), Color("ffe14a")],
		"landing_colors": [Color("0c2214"), Color("1a3a20")],
		"menu_color": Color("a6e22e"),
		"landing_art": true,
		"retro": false,
		"help": preload("res://scripts/games/frog_crossing/frog_crossing_help.gd"),
		"info": info,
		"play_look": "lily", "play_color": Color("2f9ac8"),  # STANDARDS §9.8a
		"accent": HomeKit.LIME,
		"art": "res://games/frog_crossing/landing_bg.jpg",
		"subtitle": "Hop across the road and the river into all five homes.",
		"logo": _draw_home_logo,
		"modes": [{"text": "🐸  Play", "sub": "Three lives", "action": _start}],
		"restart": _start,
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		# (until 2026-12-24: "helps": [{"text": "❤ Extra life", "how": "Gives you one more life, right now.", "action": _help_life}])
		# The one help is a Continue on the result card, once a game (money model, owner 2026-12-23).
		"daily_helps": true,
		"helps": [{"text": "❤ Continue", "how": "After game over, you get three lives back and play on in the same level, with your homes still filled. Once a game. Your best score stays as it was before the Continue.", "action": _help_continue, "pause": false}],
		"board_note": "Your best score.",
	})
	add_child(home)

func _on_pause_home() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _draw_home_logo(c: Control) -> void:
	var h := minf(c.size.y, 170.0)
	var w := h * 1.5
	var o := Vector2((c.size.x - w) / 2.0, (c.size.y - h) / 2.0)
	# road lanes, a river, and the frog
	for i in 3:
		c.draw_line(o + Vector2(0, h * (0.25 + i * 0.25)), o + Vector2(w, h * (0.25 + i * 0.25)), Color(HomeKit.BLUE, 0.4), 1.5)
	HomeKit.glow_rect(c, Rect2(o + Vector2(w * 0.1, h * 0.04), Vector2(w * 0.45, h * 0.16)), HomeKit.GOLD, 2.0, 0.2)
	HomeKit.glow_rect(c, Rect2(o + Vector2(w * 0.55, h * 0.54), Vector2(w * 0.3, h * 0.17)), HomeKit.PINK, 2.0, 0.2)
	HomeKit.glow_rect(c, Rect2(o + Vector2(w * 0.05, h * 0.3), Vector2(w * 0.25, h * 0.16)), HomeKit.CYAN, 2.0, 0.2)
	var f := o + Vector2(w * 0.5, h * 0.88)
	HomeKit.glow_circle(c, f, h * 0.09, HomeKit.LIME, 2.5, 0.4)
	c.draw_circle(f + Vector2(-h * 0.04, -h * 0.07), h * 0.03, Color.WHITE)
	c.draw_circle(f + Vector2(h * 0.04, -h * 0.07), h * 0.03, Color.WHITE)

func _sfx(sound: String) -> void:
	if LIB_SOUNDS.has(sound):
		SoundLib.play(self, LIB_SOUNDS[sound], -4.0)
		return
	_autoload_sfx(sound)

func _autoload_sfx(sound: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

# ---------- music ----------

## Music from the hub's shared library (apps before v0.33 play none).
func _play_music() -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play("lively", self, 0, 2.0)

# ---------- helps (STANDARDS §17) ----------

## ❤ help: one more life. Not used since 2026-12-24 (see _build_home and _help_continue).
func _help_life() -> bool:
	if not running or engine.over:
		return false
	engine.lives += 1
	_sfx("powerup")
	return true

## [Dec-2026 audit] CloudSave: the copy with the higher best wins.
func _cloud_score(d: Dictionary) -> int:
	return int(d.get("best", 0))

func _on_cloud_best() -> void:
	var data = SaveUtil.read(BEST_PATH)
	if data != null:
		best = maxi(best, int(data.get("best", 0)))
