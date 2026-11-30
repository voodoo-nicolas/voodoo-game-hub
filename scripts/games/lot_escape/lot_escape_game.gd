extends Control

## Lot Escape -- a sliding-car puzzle. Drag cars along their lane to clear a way
## for the red car, then drive it out of the exit. Levels unlock one by one,
## 1-3 stars per level (par = the fewest moves, found by a solver).
## Landing menu style: S11 Sticker Board (docs/MENU_STYLES.md); the last two games used bento + rail.

const MenuStyles = preload("res://scripts/games/lot_escape/menu_styles.gd")
const LotEngine = preload("res://scripts/games/lot_escape/lot_escape_engine.gd")
const HELP = preload("res://scripts/games/lot_escape/lot_escape_help.gd")
const HomeKit = preload("res://scripts/games/lot_escape/home_kit.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const UI = preload("res://scripts/common/ui.gd")
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"

const SAVE_PATH := "user://lot_escape.json"
const N := 6
## Car colours (index 0 is never used: car 0 is always the red car).
const PALETTE := [Color("e53935"), Color("1e88e5"), Color("43a047"), Color("fdd835"), Color("fb8c00"),
	Color("8e24aa"), Color("00acc1"), Color("ec407a"), Color("6d4c41"), Color("cfd8dc"), Color("7cb342"), Color("3949ab")]

var info = null
var home
var engine: LotEngine
var board: Control
var level_label: Label
var stats_label: Label
var prev_btn: Button
var next_btn: Button
var win_dialog: ColorRect
var hint_btn: Button
var level := 1
var unlocked := 1
var stars_by_level := {}     # "12" -> best stars
var skin := "classic"
var bg: ColorRect

# drag state
var drag_car := -1
var drag_start := Vector2.ZERO
var drag_cells := 0.0        # fractional offset in cells, clamped to the lane
var drag_range := Vector2i.ZERO
# hint + exit animation
var hint_car := -1
var hint_delta := 0
var anim_car := -1
var anim_off := 0.0          # cells the animating car still has to travel (negative = behind its spot)
var exiting := false

func _ready() -> void:
	preload("res://scripts/games/lot_escape/lot_escape_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = LotEngine.new()
	var data = SaveUtil.read(SAVE_PATH)
	if data != null:
		unlocked = clampi(int(data.get("unlocked", 1)), 1, LotEngine.level_count())
		level = clampi(int(data.get("level", unlocked)), 1, unlocked)
		stars_by_level = data.get("stars", {})
		skin = str(data.get("skin", "classic"))
	_build_ui()
	_play_music()
	_load_level(level)

func _save() -> void:
	SaveUtil.write(SAVE_PATH, {"unlocked": unlocked, "level": level, "stars": stars_by_level, "skin": skin})

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	bg = HomeKit.backdrop()
	add_child(bg)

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
	var pause_btn := Button.new()
	pause_btn.text = "⏸"
	pause_btn.custom_minimum_size = Vector2(76, 64)
	pause_btn.add_theme_font_size_override("font_size", 30)
	pause_btn.pressed.connect(_on_pause_home)
	bar.add_child(pause_btn)
	var title := Label.new()
	title.text = tr("🚗 Lot Escape")
	title.add_theme_font_size_override("font_size", 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(title)
	var restart_btn := Button.new()
	restart_btn.text = "↺"
	restart_btn.custom_minimum_size = Vector2(76, 64)
	restart_btn.add_theme_font_size_override("font_size", 30)
	restart_btn.pressed.connect(_on_restart)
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
	level_row.add_child(prev_btn)
	level_label = Label.new()
	level_label.add_theme_font_size_override("font_size", 30)
	level_row.add_child(level_label)
	next_btn = Button.new()
	next_btn.text = "▶"
	next_btn.custom_minimum_size = Vector2(70, 56)
	next_btn.add_theme_font_size_override("font_size", 28)
	next_btn.pressed.connect(_change_level.bind(1))
	level_row.add_child(next_btn)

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

	var cm := MarginContainer.new()
	cm.add_theme_constant_override("margin_bottom", 30)
	cm.add_theme_constant_override("margin_left", 24)
	cm.add_theme_constant_override("margin_right", 24)
	root.add_child(cm)
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 24)
	cm.add_child(controls)
	hint_btn = Button.new()
	hint_btn.text = "💡"
	hint_btn.custom_minimum_size = Vector2(150, 72)
	hint_btn.add_theme_font_size_override("font_size", 26)
	hint_btn.pressed.connect(_on_hint_pressed)
	controls.add_child(hint_btn)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(spacer)
	var undo_btn := Button.new()
	undo_btn.text = tr("↶ Undo")
	undo_btn.custom_minimum_size = Vector2(170, 72)
	undo_btn.add_theme_font_size_override("font_size", 26)
	undo_btn.pressed.connect(_on_undo)
	controls.add_child(undo_btn)

	win_dialog = UI.build_dialog(tr("Out of the lot!"), [
		{"text": tr("Next Level"), "action": _change_level.bind(1)},
		{"text": tr("↺ Play again"), "action": _on_restart},
		{"text": tr("🏠 %s Home") % tr(HELP.TITLE), "action": _go_home},
	], true)
	add_child(win_dialog)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	_build_home()
	home.track_help_button(hint_btn, "💡")
	if info:
		add_child(info)
		info.high("Levels cleared", unlocked - 1)
	_set_skin(skin)

# ---------- levels ----------

func _load_level(n: int) -> void:
	level = n
	engine.load_level(level)
	win_dialog.visible = false
	hint_car = -1
	exiting = false
	anim_car = -1
	_save()
	_refresh()

func _change_level(delta: int) -> void:
	var n := clampi(level + delta, 1, mini(unlocked, LotEngine.level_count()))
	if n != level:
		_load_level(n)
	else:
		win_dialog.visible = false
		_refresh()

func _on_restart() -> void:
	engine.restart()
	win_dialog.visible = false
	hint_car = -1
	exiting = false
	_refresh()

func _on_undo() -> void:
	if exiting or win_dialog.visible:
		return
	if engine.undo():
		hint_car = -1
		_sfx("tap")
	_refresh()

func _refresh() -> void:
	var st := int(stars_by_level.get(str(level), 0))
	level_label.text = tr("Level %d") % level + ("  " + "★".repeat(st) + "☆".repeat(3 - st) if st > 0 else "")
	stats_label.text = tr("Moves: %d   Par: %d") % [engine.moves, engine.par]
	prev_btn.disabled = level <= 1
	next_btn.disabled = level >= unlocked or level >= LotEngine.level_count()
	board.queue_redraw()

# ---------- helps ----------

func _on_hint_pressed() -> void:
	home.try_help(_help_hint)

## 💡: highlights the car to move next, and which way, on a solver's shortest route.
func _help_hint() -> bool:
	if exiting or win_dialog.visible:
		return false
	var h := engine.hint()
	if h.is_empty():
		return false
	hint_car = int(h[0])
	hint_delta = int(h[1])
	board.queue_redraw()
	return true

func _help_skip() -> bool:
	if win_dialog.visible or level >= LotEngine.level_count():
		return false
	if level == unlocked:
		unlocked += 1
	_load_level(level + 1)
	return true

# ---------- input ----------

func _cell_size() -> float:
	return floor(minf((board.size.x - 24.0) / (N + 0.6), (board.size.y - 24.0) / N))

func _origin() -> Vector2:
	var cs := _cell_size()
	return Vector2((board.size.x - cs * N) / 2.0 - cs * 0.15, (board.size.y - cs * N) / 2.0)

func _on_board_input(event: InputEvent) -> void:
	if exiting or win_dialog.visible:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var cs := _cell_size()
			var cell: Vector2 = (event.position - _origin()) / cs
			var p := Vector2i(int(floor(cell.x)), int(floor(cell.y)))
			var i := engine.car_at(p)
			if i >= 0:
				drag_car = i
				drag_start = event.position
				drag_cells = 0.0
				drag_range = engine.slide_range(i)
				hint_car = -1
		elif drag_car >= 0:
			_release_drag()
	elif event is InputEventMouseMotion and drag_car >= 0:
		var cs := _cell_size()
		var d: Vector2 = event.position - drag_start
		var along := (d.x if engine.cars[drag_car].horiz else d.y) / cs
		drag_cells = clampf(along, -float(drag_range.x), float(drag_range.y))
		board.queue_redraw()

func _release_drag() -> void:
	var i := drag_car
	drag_car = -1
	var delta := int(round(drag_cells))
	drag_cells = 0.0
	if delta != 0 and engine.slide(i, delta):
		_sfx("slide")
		_after_move(i)
	_refresh()

## After a slide: if the red car has a clear lane, it drives out by itself.
func _after_move(moved: int) -> void:
	if engine.is_solved():
		_finish_level()
		return
	if engine.lane_clear():
		var steps := engine.drive_out(moved != 0)
		anim_car = 0
		anim_off = -float(steps)
		exiting = true
		var tw := create_tween()
		tw.tween_method(_set_anim_off, -float(steps), 0.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.finished.connect(_on_exit_done)

func _set_anim_off(v: float) -> void:
	anim_off = v
	board.queue_redraw()

func _on_exit_done() -> void:
	anim_car = -1
	exiting = false
	_finish_level()

func _finish_level() -> void:
	var st := engine.stars()
	var key := str(level)
	var first := not stars_by_level.has(key)
	if st > int(stars_by_level.get(key, 0)):
		stars_by_level[key] = st
	if level == unlocked and unlocked < LotEngine.level_count():
		unlocked += 1
	_save()
	_refresh()
	_sfx("win")
	win_dialog.get_meta("message_label").text = tr("%d moves (par %d)") % [engine.moves, engine.par] + "\n" + "★".repeat(st) + "☆".repeat(3 - st)
	if info:
		if first:
			info.add("Levels cleared")
		if st == 3:
			info.add("3-star clears")
		info.high("Levels cleared", stars_by_level.size())
		info.celebrate(tr("Out!"))
	win_dialog.visible = true

# ---------- drawing ----------

func _set_skin(name: String) -> void:
	skin = "voodoo" if name == "voodoo" else "classic"
	if bg:
		bg.color = Color("3b4048") if skin == "classic" else HomeKit.BG
		if bg.get_child_count() > 0:
			bg.get_child(0).visible = skin != "classic"
	if board:
		board.queue_redraw()
	_save()

func _current_skin() -> String:
	return skin

func _car_color(i: int) -> Color:
	return PALETTE[0] if i == 0 else PALETTE[1 + (i - 1) % (PALETTE.size() - 1)]

func _draw_board() -> void:
	var cs := _cell_size()
	var o := _origin()
	var classic := skin == "classic"
	var lot := Rect2(o, Vector2(cs * N, cs * N))
	# Asphalt + painted bays.
	board.draw_rect(lot.grow(cs * 0.12), Color("e9edf1") if classic else Color(HomeKit.BLUE, 0.9))
	board.draw_rect(lot, Color("565c66") if classic else Color("0a0f1f"))
	for k in range(1, N):
		var c := Color(1, 1, 1, 0.07)
		board.draw_line(o + Vector2(k * cs, 0), o + Vector2(k * cs, N * cs), c, 1.0)
		board.draw_line(o + Vector2(0, k * cs), o + Vector2(N * cs, k * cs), c, 1.0)
	# The exit: a gap in the right wall on row 2, with a road + EXIT sign.
	var ex := Rect2(o + Vector2(N * cs, LotEngine.EXIT_ROW * cs), Vector2(cs * 0.7, cs))
	board.draw_rect(Rect2(lot.end.x - 2, ex.position.y, cs * 0.3, cs), Color("565c66") if classic else Color("0a0f1f"))
	board.draw_rect(ex, Color("2f333a") if classic else Color("05070f"))
	board.draw_rect(Rect2(ex.position, Vector2(ex.size.x, 3)), Color("ffd54f"))
	board.draw_rect(Rect2(ex.position + Vector2(0, ex.size.y - 3), Vector2(ex.size.x, 3)), Color("ffd54f"))
	var f := ThemeDB.fallback_font
	board.draw_string(f, ex.position + Vector2(2, cs * 0.62), "EXIT ▶", HORIZONTAL_ALIGNMENT_LEFT, ex.size.x, int(cs * 0.2), Color("ffd54f"))
	# Cars.
	var t := Time.get_ticks_msec() / 1000.0
	for i in engine.cars.size():
		var c: Dictionary = engine.cars[i]
		var off := 0.0
		if i == drag_car:
			off = drag_cells
		elif i == anim_car:
			off = anim_off
		var pos := Vector2(c.x, c.y) + (Vector2(off, 0) if c.horiz else Vector2(0, off))
		_draw_car(o + pos * cs, cs, c, _car_color(i), i == 0, i == hint_car, t)
	# Hint arrow.
	if hint_car >= 0 and hint_car < engine.cars.size():
		var hc: Dictionary = engine.cars[hint_car]
		var mid: Vector2 = o + (Vector2(hc.x, hc.y) + (Vector2(hc.len, 1) if hc.horiz else Vector2(1, hc.len)) * 0.5) * cs
		var dir := Vector2(signf(hint_delta), 0) if hc.horiz else Vector2(0, signf(hint_delta))
		var bob := sin(t * 6.0) * cs * 0.06
		var tip: Vector2 = mid + dir * (cs * (hc.len * 0.5 + 0.35) + bob)
		var perp := Vector2(-dir.y, dir.x)
		board.draw_colored_polygon(PackedVector2Array([tip, tip - dir * cs * 0.3 + perp * cs * 0.2, tip - dir * cs * 0.3 - perp * cs * 0.2]), Color("ffd54f"))

## One car: a rounded body, a windscreen and lights, drawn pointing right then rotated for vertical cars.
func _draw_car(p: Vector2, cs: float, c: Dictionary, col: Color, red: bool, hinted: bool, t: float) -> void:
	var w: float = cs * float(c.len)
	var size: Vector2 = Vector2(w, cs) if c.horiz else Vector2(cs, w)
	var center := p + size / 2.0
	board.draw_set_transform(center, 0.0 if c.horiz else PI / 2.0, Vector2.ONE)
	var body := Rect2(Vector2(-w / 2.0, -cs / 2.0) + Vector2(cs * 0.08, cs * 0.12), Vector2(w - cs * 0.16, cs * 0.76))
	var sb := StyleBoxFlat.new()
	var classic := skin == "classic"
	sb.bg_color = col if classic else Color(col, 0.18)
	sb.set_corner_radius_all(int(cs * 0.22))
	if not classic:
		sb.set_border_width_all(maxi(2, int(cs * 0.05)))
		sb.border_color = col.lightened(0.2)
	else:
		sb.shadow_color = Color(0, 0, 0, 0.35)
		sb.shadow_size = int(cs * 0.06)
		sb.shadow_offset = Vector2(0, cs * 0.04)
	board.draw_style_box(sb, body)
	# Windscreen (front = right), rear glass, roof.
	var glass := Color("b3e5fc") if classic else Color(col.lightened(0.5), 0.55)
	var wl := body.size.x
	board.draw_rect(Rect2(body.position + Vector2(wl * 0.6, body.size.y * 0.16), Vector2(wl * 0.16, body.size.y * 0.68)), glass)
	board.draw_rect(Rect2(body.position + Vector2(wl * 0.16, body.size.y * 0.2), Vector2(wl * 0.1, body.size.y * 0.6)), glass.darkened(0.15))
	board.draw_rect(Rect2(body.position + Vector2(wl * 0.3, body.size.y * 0.16), Vector2(wl * 0.28, body.size.y * 0.68)), col.darkened(0.12) if classic else Color(col, 0.1))
	# Headlights and brake lights.
	board.draw_rect(Rect2(body.position + Vector2(wl - cs * 0.07, body.size.y * 0.1), Vector2(cs * 0.07, body.size.y * 0.2)), Color("fff59d"))
	board.draw_rect(Rect2(body.position + Vector2(wl - cs * 0.07, body.size.y * 0.7), Vector2(cs * 0.07, body.size.y * 0.2)), Color("fff59d"))
	if red:
		board.draw_rect(Rect2(body.position + Vector2(0, body.size.y * 0.1), Vector2(cs * 0.05, body.size.y * 0.8)), Color("ffffff"))
	if hinted:
		var a := 0.5 + 0.5 * sin(t * 6.0)
		board.draw_rect(body.grow(cs * 0.05), Color("ffd54f", a), false, maxf(2.0, cs * 0.06))
	board.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _process(_delta: float) -> void:
	if board and hint_car >= 0:
		board.queue_redraw()

# ---------- Home screen (home_kit.gd) ----------

func _build_home() -> void:
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S11 Sticker Board, asphalt colours.
		"landing": "stickers",
		"landing_style": MenuStyles,
		"title_colors": [Color("ff5252"), Color("ffd54f"), Color("ffffff")],
		"landing_colors": [Color("20242c"), Color("3d4452")],
		"menu_color": Color("ffd54f"),
		"help": HELP,
		"info": info,
		"accent": HomeKit.GOLD,
		"subtitle": "Slide the cars out of the way and drive the red one to the exit.",
		"logo": _draw_home_logo,
		"modes": [{"text": "▶  Play", "sub": "Pick up at your latest level", "action": _play_latest}],
		"can_resume": func(): return level > 1 or unlocked > 1 or engine.moves > 0,
		"resume": func(): _load_level(level),
		"resume_text": func(): return tr("Level %d") % level,
		"restart": _on_restart,
		"helps": [
			{"text": "💡 Hint", "how": "Shows which car to slide next, and which way.", "action": _help_hint},
			{"text": "⏭ Skip level", "how": "Unlocks the next level and takes you there.", "action": _help_skip},
		],
		"board": "Levels cleared",
		"board_note": "Levels cleared, all time.",
	})
	add_child(home)

func _on_pause_home() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _draw_home_logo(c: Control) -> void:
	var k := minf(c.size.y / 3.0, 46.0)
	var o := Vector2(c.size.x / 2.0 - k * 2.0, c.size.y / 2.0 - k * 1.0)
	var cols := [Color("e53935"), Color("1e88e5"), Color("fdd835")]
	var lens := [2, 2, 3]
	for r in 3:
		var sb := StyleBoxFlat.new()
		sb.bg_color = cols[r]
		sb.set_corner_radius_all(int(k * 0.22))
		var x := 0.0 if r != 1 else 1.0
		c.draw_style_box(sb, Rect2(o + Vector2(x * k + k * 0.08, r * k + k * 0.12), Vector2(lens[r] * k - k * 0.16, k * 0.76)))

func _play_latest() -> void:
	_load_level(unlocked)

func _sfx(sound: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

func _play_music() -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play("calm", self, 0, 2.0)
