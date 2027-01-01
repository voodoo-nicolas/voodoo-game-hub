extends Control

## Lot Escape -- a sliding-car puzzle. Drag cars along their lane to clear a way
## for the red car, then drive it out of the exit. Levels unlock one by one,
## 1-3 stars per level (par = the fewest moves, found by a solver).
## Landing menu style: S11 Sticker Board (docs/MENU_STYLES.md); the last two games used bento + rail.
## 2026-12-01 (owner): drawn scenery around the lot, nicer cars and trucks, gentler stars
## (par + 1 still earns 3 ★), Level Select, cloud progress, coins from stars buy cooler
## cars in the Shop, 200 levels up to 30+ moves.
## 2026-12-12 (owner): the lot changes size (5x5 to 8x8) and shape, the exit can be on any side,
## and the lot has obstacles (grass medians, trash cans, cones, pillars). 240 levels.

const MenuStyles = preload("res://scripts/games/lot_escape/menu_styles.gd")
const LotEngine = preload("res://scripts/games/lot_escape/lot_escape_engine.gd")
const HELP = preload("res://scripts/games/lot_escape/lot_escape_help.gd")
const HomeKit = preload("res://scripts/games/lot_escape/home_kit.gd")
const Extras = preload("res://scripts/games/lot_escape/game_extras.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const SoundLib = preload("res://scripts/games/lot_escape/sound_lib.gd")
# Recorded sounds from the shared library (2026-12-16 audit); the rest stay on the Sfx autoload.
const LIB_SOUNDS := {"slide": "impact/generic_light", "tap": "ui/click"}
const UI = preload("res://scripts/common/ui.gd")
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"  # STANDARDS §18; APK-side, load() guarded

const SAVE_PATH := "user://lot_escape.json"
## Car colours (index 0 is never used: car 0 is always the red car).
const PALETTE := [Color("e53935"), Color("1e88e5"), Color("43a047"), Color("fdd835"), Color("fb8c00"),
	Color("8e24aa"), Color("00acc1"), Color("ec407a"), Color("6d4c41"), Color("cfd8dc"), Color("7cb342"), Color("3949ab")]
## Shop: the player's car. kind picks the extras drawn on top of the body.
const CARS := [
	{"id": "hatch", "name": "Hatchback", "price": 0, "color": "e53935", "kind": "plain"},
	{"id": "coupe", "name": "Sports Coupe", "price": 150, "color": "ff6d00", "kind": "stripe"},
	{"id": "cab", "name": "City Cab", "price": 300, "color": "ffca28", "kind": "cab"},
	{"id": "muscle", "name": "Muscle Car", "price": 600, "color": "1a237e", "kind": "twin"},
	{"id": "rover", "name": "Off-Roader", "price": 900, "color": "689f38", "kind": "rover"},
	{"id": "super", "name": "Supercar", "price": 1500, "color": "c6ff00", "kind": "spoiler"},
	{"id": "neon", "name": "Neon Racer", "price": 2500, "color": "212121", "kind": "neon"},
	{"id": "gold", "name": "Golden Cruiser", "price": 4000, "color": "ffc107", "kind": "gold"},
]
const COINS_PER_STAR := 5

var info = null
var cloud: Node = null
var home
var extras  # Extras: subscriber backgrounds, focus pause, wide layout (game_extras.gd)
var engine: LotEngine
var holder: Control
var scenery: Control
var board: Control
var level_btn: Button
var stats_label: Label
var prev_btn: Button
var next_btn: Button
var win_dialog: ColorRect
var hint_btn: Button
var level_box: HBoxContainer
var tool_box: MarginContainer
var helped := false   # a 💡 was used on this level: no stars, coins or records with it, for anybody
var saved_board := {}   # the level left half-way: cars and moves
var level := 1
var unlocked := 1
var stars_by_level := {}     # "12" -> best stars
var skin := "classic"
var coins := 0
var owned := ["hatch"]
var car_id := "hatch"
var bg: ColorRect
var select_panel: Control
var select_grid: GridContainer
var shop_panel: Control
var shop_list: VBoxContainer
var shop_coins: Label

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
	_read_save()
	_build_ui()
	_play_music()
	_load_level(level, true)
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("lot_escape", SAVE_PATH, _progress_score, _on_cloud_loaded)
		add_child(cloud)

func _read_save() -> void:
	var data = SaveUtil.read(SAVE_PATH)
	if not data is Dictionary:
		return
	unlocked = clampi(int(data.get("unlocked", 1)), 1, LotEngine.level_count())
	level = clampi(int(data.get("level", unlocked)), 1, unlocked)
	var st = data.get("stars", {})
	stars_by_level = st if st is Dictionary else {}
	skin = str(data.get("skin", "classic"))
	coins = int(data.get("coins", 0))
	if not data.has("coins"):
		# Old saves (pack v1): pay out the stars already earned.
		for k in stars_by_level:
			coins += int(stars_by_level[k]) * COINS_PER_STAR
	var o = data.get("owned", ["hatch"])
	owned = o if o is Array and not o.is_empty() else ["hatch"]
	car_id = str(data.get("car", "hatch"))
	if not _owns(car_id):
		car_id = "hatch"
	saved_board = data.board if data.get("board") is Dictionary else {}

func _save() -> void:
	SaveUtil.write(SAVE_PATH, {"unlocked": unlocked, "level": level, "stars": stars_by_level, "skin": skin,
		"coins": coins, "owned": owned, "car": car_id, "board": _board_dict()})
	if cloud:
		cloud.saved()
		cloud.report_completion(stars_by_level.size(), LotEngine.level_count())

## Cloud vs device (STANDARDS §18): the copy with more levels cleared (then stars) wins.
func _progress_score(d: Dictionary) -> int:
	var st = d.get("stars", {})
	if not st is Dictionary:
		return 0
	var total := 0
	for k in st:
		total += int(st[k])
	return st.size() * 4 + total

func _on_cloud_loaded() -> void:
	var land = home.get("home") if home else null
	var cur := level
	if land is Control and not land.visible:   # a game is on: it used to be dealt again from the start
		var b := _board_dict()
		_read_save()
		level = cur
		saved_board = b
		_refresh()
		return
	_read_save()
	_set_skin(skin)
	_load_level(level, true)

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	bg = HomeKit.backdrop()
	add_child(bg)
	extras = Extras.new(HomeKit)
	add_child(extras)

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
	var pause_btn := Button.new()
	pause_btn.text = "⏸"
	pause_btn.custom_minimum_size = Vector2(76, 64)
	pause_btn.add_theme_font_size_override("font_size", 30)
	pause_btn.pressed.connect(_on_pause_home)
	extras.bare([pause_btn])   # §19f: no boxes
	bar.add_child(pause_btn)
	var title := Label.new()
	title.text = tr("🚗 Lot Escape")
	title.add_theme_font_size_override("font_size", 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.clip_text = true
	bar.add_child(title)
	var restart_btn := Button.new()
	restart_btn.text = "↺"
	restart_btn.custom_minimum_size = Vector2(76, 64)
	restart_btn.add_theme_font_size_override("font_size", 30)
	restart_btn.pressed.connect(_on_restart)
	extras.bare([restart_btn])
	bar.add_child(restart_btn)

	var level_row := HBoxContainer.new()
	level_row.alignment = BoxContainer.ALIGNMENT_CENTER
	level_row.add_theme_constant_override("separation", 14)
	root.add_child(level_row)
	prev_btn = Button.new()
	prev_btn.text = "◀"
	prev_btn.custom_minimum_size = Vector2(70, 56)
	prev_btn.add_theme_font_size_override("font_size", 28)
	prev_btn.pressed.connect(_change_level.bind(-1))
	level_row.add_child(prev_btn)
	level_btn = Button.new()
	level_btn.custom_minimum_size = Vector2(250, 56)
	level_btn.add_theme_font_size_override("font_size", 26)
	level_btn.pressed.connect(_open_select)
	level_row.add_child(level_btn)
	next_btn = Button.new()
	next_btn.text = "▶"
	next_btn.custom_minimum_size = Vector2(70, 56)
	next_btn.add_theme_font_size_override("font_size", 28)
	next_btn.pressed.connect(_change_level.bind(1))
	level_row.add_child(next_btn)
	extras.bare([prev_btn, level_btn, next_btn])
	level_box = level_row

	stats_label = Label.new()
	stats_label.add_theme_font_size_override("font_size", 24)
	stats_label.add_theme_color_override("font_color", Color(0.85, 0.87, 0.92))
	stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(stats_label)

	# The lot: scenery (redrawn only on resize / skin) under the board (cars, every frame while busy).
	holder = Control.new()
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.clip_contents = true
	root.add_child(holder)
	scenery = Control.new()
	scenery.set_anchors_preset(Control.PRESET_FULL_RECT)
	scenery.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scenery.draw.connect(_draw_scenery)
	scenery.resized.connect(scenery.queue_redraw)
	holder.add_child(scenery)
	board = Control.new()
	board.set_anchors_preset(Control.PRESET_FULL_RECT)
	board.mouse_filter = Control.MOUSE_FILTER_STOP
	board.draw.connect(_draw_board)
	board.gui_input.connect(_on_board_input)
	board.resized.connect(board.queue_redraw)
	holder.add_child(board)

	var cm := MarginContainer.new()
	cm.add_theme_constant_override("margin_bottom", 30)
	cm.add_theme_constant_override("margin_left", 24)
	cm.add_theme_constant_override("margin_right", 24)
	root.add_child(cm)
	var controls := HFlowContainer.new()
	controls.alignment = FlowContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("h_separation", 16)
	cm.add_child(controls)
	hint_btn = Button.new()
	hint_btn.text = "💡"
	hint_btn.custom_minimum_size = Vector2(130, 72)
	hint_btn.add_theme_font_size_override("font_size", 26)
	hint_btn.pressed.connect(_on_hint_pressed)
	controls.add_child(hint_btn)
	var shop_btn := Button.new()
	shop_btn.text = tr("🛒 Shop")
	shop_btn.custom_minimum_size = Vector2(150, 72)
	shop_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_btn.add_theme_font_size_override("font_size", 26)
	shop_btn.pressed.connect(_open_shop)
	controls.add_child(shop_btn)
	var undo_btn := Button.new()
	undo_btn.text = tr("↶ Undo")
	undo_btn.custom_minimum_size = Vector2(150, 72)
	undo_btn.add_theme_font_size_override("font_size", 26)
	undo_btn.pressed.connect(_on_undo)
	controls.add_child(undo_btn)
	extras.bare([shop_btn, undo_btn])
	extras.bare([hint_btn], HomeKit.GOLD)
	tool_box = cm

	win_dialog = UI.build_dialog(tr("Out of the lot!"), [
		{"text": tr("Next Level"), "action": _change_level.bind(1)},
		{"text": tr("↺ Play again"), "action": _on_restart},
		{"text": tr("🔢 Levels"), "action": _open_select},
		{"text": tr("🏠 %s Home") % tr(HELP.TITLE), "action": _go_home},
	], true)
	add_child(win_dialog)
	_build_select()
	_build_shop()
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	_build_home()
	home.track_help_button(hint_btn, "💡")
	if info:
		add_child(info)
		info.high("Levels cleared", stars_by_level.size())
	_set_skin(skin)

# ---------- levels ----------

## The level on the board, if it was begun: Resume carries on from there (it began the level again before 2026-12-25).
func _board_dict() -> Dictionary:
	if engine == null or engine.cars.is_empty() or (engine.moves == 0 and not helped) or engine.is_solved() or exiting:
		return {}
	return {"level": level, "cars": engine.cars, "moves": engine.moves, "helped": helped}

func _restore_board() -> void:
	var cars: Array = saved_board.get("cars", []) if int(saved_board.get("level", 0)) == level else []
	if cars.size() != engine.cars.size() or cars.is_empty():
		return
	for i in cars.size():   # only the places: the cars themselves come from the level
		if int(cars[i].get("len", 0)) != int(engine.cars[i].len) or bool(cars[i].get("horiz", false)) != bool(engine.cars[i].horiz):
			return
	for i in cars.size():
		engine.cars[i].x = int(cars[i].x)
		engine.cars[i].y = int(cars[i].y)
	engine.moves = int(saved_board.get("moves", 0))
	helped = bool(saved_board.get("helped", false))

func _load_saved_game() -> void:
	_read_save()
	_load_level(level, true)

func _save_game() -> void:
	_save()

func _notification(what: int) -> void:
	if (what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED) and home:
		_save_game()
	# The phone's Back on Levels or the Shop closes that screen (the kit would open the pause menu over it).
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and home and not home.is_home_visible():
		for panel in [select_panel, shop_panel]:
			if panel and panel.visible:
				panel.hide()
				home.resume_play.call_deferred()

func _load_level(n: int, keep := false) -> void:
	level = clampi(n, 1, LotEngine.level_count())
	engine.load_level(level)
	helped = false
	if keep:
		_restore_board()
	win_dialog.visible = false
	hint_car = -1
	exiting = false
	anim_car = -1
	_save()
	_refresh()
	if scenery:
		scenery.queue_redraw()  # each level has its own lot shape and exit

func _change_level(delta: int) -> void:
	var n := clampi(level + delta, 1, mini(unlocked, LotEngine.level_count()))
	if n != level:
		_load_level(n)
	else:
		win_dialog.visible = false
		_refresh()

func _on_restart() -> void:
	engine.restart()
	helped = false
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
	level_btn.text = tr("Level %d") % level + ("  " + "★".repeat(st) + "☆".repeat(3 - st) if st > 0 else "") + " ▾"
	stats_label.text = tr("Moves: %d   Par: %d") % [engine.moves, engine.par] + "   🪙 %d" % coins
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
	helped = true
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

## Cell size leaves room around the lot for the scenery (kerb, grass, road to the exit).
func _cell_size() -> float:
	var ew := 2.0 if engine.exit_horiz() else 1.0  # the road out needs room on the exit's side
	return floor(minf((board.size.x - 16.0) / (engine.w + ew), (board.size.y - 16.0) / (engine.h + 3.0 - ew)))

## Top-left of the lot: centred, nudged away from the exit so the road out fits.
func _origin() -> Vector2:
	var cs := _cell_size()
	return Vector2((board.size.x - cs * engine.w) / 2.0, (board.size.y - cs * engine.h) / 2.0) - _exit_dir() * cs * 0.45

## Unit vector pointing out of the lot through the exit.
func _exit_dir() -> Vector2:
	return [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP][engine.exit_side]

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
		var steps := engine.drive_out(moved != 0)  # signed: exits on the left / top drive backwards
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
	if helped:   # one rule for everybody: it opens the next level, no stars, coins or records
		if level == unlocked and unlocked < LotEngine.level_count():
			unlocked += 1
		_save()
		_refresh()
		_sfx("win")
		win_dialog.get_meta("message_label").text = tr("%d moves (par %d)") % [engine.moves, engine.par] + "\n" + tr("Solved with a hint: no stars or coins.")
		win_dialog.visible = true
		return
	var st := engine.stars()
	var key := str(level)
	var first := not stars_by_level.has(key)
	var old := int(stars_by_level.get(key, 0))
	# Coins: 5 per new star, plus a first-clear bonus that grows with the puzzle's par.
	var earned := maxi(0, st - old) * COINS_PER_STAR + (engine.par if first else 0)
	coins += earned
	if st > old:
		stars_by_level[key] = st
	if level == unlocked and unlocked < LotEngine.level_count():
		unlocked += 1
	_save()
	_refresh()
	_sfx("win")
	var msg := tr("%d moves (par %d)") % [engine.moves, engine.par] + "\n" + "★".repeat(st) + "☆".repeat(3 - st)
	if earned > 0:
		msg += "\n" + tr("+%d coins") % earned
	win_dialog.get_meta("message_label").text = msg
	if info:
		if first:
			info.add("Levels cleared")
		if st == 3 and old < 3:
			info.add("3-star clears")
		info.high("Levels cleared", stars_by_level.size())
		info.high("Most coins", coins)
		info.celebrate(tr("Out!"))
	win_dialog.visible = true

# ---------- Level Select ----------

## Full-screen overlay with its own 🏠 Home and ‹ Back (N2).
func _overlay(title_text: String) -> Array:
	var panel := ColorRect.new()
	panel.color = Color("20242c")
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.visible = false
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 16)
	m.add_theme_constant_override("margin_top", 24)
	m.add_theme_constant_override("margin_bottom", 24)
	panel.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	m.add_child(v)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	v.add_child(bar)
	var back := Button.new()
	back.text = tr("‹ Back")
	back.custom_minimum_size = Vector2(120, 64)
	back.add_theme_font_size_override("font_size", 24)
	back.pressed.connect(panel.hide)
	extras.bare([back])
	bar.add_child(back)
	var t := Label.new()
	t.text = title_text
	t.add_theme_font_size_override("font_size", 30)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(t)
	var home_btn := Button.new()
	home_btn.text = "🏠"
	home_btn.custom_minimum_size = Vector2(76, 64)
	home_btn.add_theme_font_size_override("font_size", 28)
	home_btn.pressed.connect(_overlay_home.bind(panel))
	extras.bare([home_btn])
	bar.add_child(home_btn)
	add_child(panel)
	return [panel, v]

func _overlay_home(panel: Control) -> void:
	panel.hide()
	_go_home()

func _build_select() -> void:
	var r := _overlay(tr("Levels"))
	select_panel = r[0]
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	r[1].add_child(scroll)
	select_grid = GridContainer.new()
	select_grid.columns = 5
	select_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	select_grid.add_theme_constant_override("h_separation", 8)
	select_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(select_grid)
	for n in range(1, LotEngine.level_count() + 1):
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 92)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(_pick_level.bind(n))
		extras.bare([b])   # §19f: bare numbers with their stars, no grid of boxes
		select_grid.add_child(b)

func _open_select() -> void:
	win_dialog.visible = false
	var done := 0
	for n in range(1, LotEngine.level_count() + 1):
		var b: Button = select_grid.get_child(n - 1)
		var st := int(stars_by_level.get(str(n), 0))
		done += 1 if st > 0 else 0
		if n > unlocked:
			b.text = "🔒\n%d" % n
			b.disabled = true
		else:
			b.disabled = false
			b.text = "%d\n%s" % [n, "★".repeat(st) + "☆".repeat(3 - st)]
		b.modulate = Color(1, 0.85, 0.4) if n == level else Color.WHITE
	select_panel.show()
	# Scroll so the current level is in view.
	var scroll: ScrollContainer = select_grid.get_parent()
	scroll.set_deferred("scroll_vertical", maxi(0, int((level - 1) / select_grid.columns) * 100 - 200))

func _pick_level(n: int) -> void:
	select_panel.hide()
	_load_level(n)

# ---------- Shop ----------

func _build_shop() -> void:
	var r := _overlay(tr("🛒 Car Shop"))
	shop_panel = r[0]
	shop_coins = Label.new()
	shop_coins.add_theme_font_size_override("font_size", 26)
	shop_coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shop_coins.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r[1].add_child(shop_coins)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	r[1].add_child(scroll)
	shop_list = VBoxContainer.new()
	shop_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_list.add_theme_constant_override("separation", 10)
	scroll.add_child(shop_list)

func _open_shop() -> void:
	win_dialog.visible = false
	for c in shop_list.get_children():
		c.queue_free()
	shop_coins.text = tr("🪙 %d coins. Earn them with stars; harder levels pay more.") % coins
	if HomeKit.full_access():
		shop_coins.text += "\n★ " + tr("Everything here is yours while you subscribe.")
	for d in CARS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		shop_list.add_child(row)
		var pic := Control.new()
		pic.custom_minimum_size = Vector2(170, 90)
		pic.draw.connect(_draw_shop_car.bind(pic, d))
		row.add_child(pic)
		var name_l := Label.new()
		name_l.text = tr(d.name)
		name_l.add_theme_font_size_override("font_size", 24)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(name_l)
		var b := Button.new()
		b.custom_minimum_size = Vector2(170, 72)
		b.add_theme_font_size_override("font_size", 22)
		if d.id == car_id:
			b.text = tr("✓ Driving")
			b.disabled = true
		elif _owns(d.id):
			b.text = tr("Drive")
			b.pressed.connect(_shop_pick.bind(d.id))
		else:
			b.text = "🪙 %d" % d.price
			b.disabled = coins < int(d.price)
			b.pressed.connect(_shop_buy.bind(d.id))
		extras.bare([b], HomeKit.LIME if d.id == car_id else (HomeKit.CYAN if _owns(d.id) else HomeKit.GOLD))
		row.add_child(b)
	shop_panel.show()

func _shop_buy(id: String) -> void:
	var d := _car_def(id)
	if coins < int(d.price) or owned.has(id):
		return
	coins -= int(d.price)
	owned.append(id)
	car_id = id
	_sfx("win")
	if info:
		info.add("Cars bought")
	_save()
	_refresh()
	_open_shop()

func _shop_pick(id: String) -> void:
	car_id = id
	_save()
	_refresh()
	_open_shop()

## The cars are looks only: free for subscribers while they subscribe; what was bought with coins stays
## (money model, owner 2026-12-23).
func _owns(id: String) -> bool:
	return owned.has(id) or HomeKit.full_access()

func _car_def(id: String) -> Dictionary:
	for d in CARS:
		if d.id == id:
			return d
	return CARS[0]

func _draw_shop_car(c: Control, d: Dictionary) -> void:
	var cs := minf(c.size.x / 2.2, c.size.y * 0.8)
	_draw_vehicle(c, c.size / 2.0, cs, 2, Color(d.color), str(d.kind), true, false, 0.0, false)

# ---------- drawing ----------

func _set_skin(name: String) -> void:
	extras.set_dark(name == "voodoo")
	skin = "voodoo" if name == "voodoo" else "classic"
	if bg:
		bg.color = Color("3b4048") if skin == "classic" else HomeKit.BG
		if bg.get_child_count() > 0:
			bg.get_child(0).visible = skin != "classic"
	if board:
		board.queue_redraw()
		scenery.queue_redraw()
	_save()

func _current_skin() -> String:
	return skin

func _car_color(i: int) -> Color:
	return PALETTE[0] if i == 0 else PALETTE[1 + (i - 1) % (PALETTE.size() - 1)]

## Static scenery around the lot: grass, kerb, trees, the road out of the exit, the lot's own
## obstacles (medians, bins, cones, pillars). Drawn once per resize / skin / level change
## (draw_circle is costly; see CLAUDE.md gotchas).
func _draw_scenery() -> void:
	var s := scenery
	var cs := _cell_size()
	if cs <= 4.0:
		return
	var o := _origin()
	var classic := skin == "classic"
	var lot := Rect2(o, Vector2(cs * engine.w, cs * engine.h))
	var grass := Color("5a9a3c") if classic else Color("0e0a1c")
	s.draw_rect(Rect2(Vector2.ZERO, s.size), grass)
	# Mowing stripes.
	var stripe := Color(1, 1, 1, 0.05) if classic else Color(HomeKit.PINK, 0.05)
	var k := 0.0
	while k < s.size.y:
		s.draw_rect(Rect2(0, k, s.size.x, cs * 0.5), stripe)
		k += cs
	# Road: from the exit straight to the edge of the screen, then a street along that edge.
	var road := Color("3a3e45") if classic else Color("05070f")
	var dash := Color("fff59d") if classic else Color(HomeKit.BLUE, 0.8)
	var ed := _exit_dir()
	var ec := engine.exit_cell()
	var gate := Rect2(o + Vector2(ec) * cs, Vector2(cs, cs))  # the cell just outside the exit
	var street: Rect2
	var lane: Rect2
	match engine.exit_side:
		0:
			street = Rect2(lot.end.x + cs * 0.55, 0, cs * 1.1, s.size.y)
			lane = Rect2(lot.end.x, gate.position.y, s.size.x - lot.end.x, cs)
		1:
			street = Rect2(lot.position.x - cs * 1.65, 0, cs * 1.1, s.size.y)
			lane = Rect2(0, gate.position.y, lot.position.x, cs)
		2:
			street = Rect2(0, lot.end.y + cs * 0.55, s.size.x, cs * 1.1)
			lane = Rect2(gate.position.x, lot.end.y, cs, s.size.y - lot.end.y)
		_:
			street = Rect2(0, lot.position.y - cs * 1.65, s.size.x, cs * 1.1)
			lane = Rect2(gate.position.x, 0, cs, lot.position.y)
	s.draw_rect(lane, road)
	s.draw_rect(street, road)
	var along_x := street.size.x > street.size.y
	var t := 0.0
	while t < (s.size.x if along_x else s.size.y):
		if along_x:
			s.draw_rect(Rect2(t, street.position.y + cs * 0.52, cs * 0.3, cs * 0.06), dash)
		else:
			s.draw_rect(Rect2(street.position.x + cs * 0.52, t, cs * 0.06, cs * 0.3), dash)
		t += cs * 0.55
	# Kerb / pavement: every lot cell grown a little, so cut-off corners get their own kerb.
	var kerb := Color("c9ced6") if classic else Color(HomeKit.BLUE, 0.35)
	var asphalt := Color("4f555e") if classic else Color("0a0f1f")
	for y in engine.h:
		for x in engine.w:
			if engine.is_lot(Vector2i(x, y)):
				s.draw_rect(Rect2(o + Vector2(x, y) * cs, Vector2(cs, cs)).grow(cs * 0.22), kerb)
	for y in engine.h:
		for x in engine.w:
			if engine.is_lot(Vector2i(x, y)):
				s.draw_rect(Rect2(o + Vector2(x, y) * cs, Vector2(cs, cs)).grow(0.5), asphalt)
	# Painted bays (a short line at the start of each lot cell, along the rows).
	var paint := Color(1, 1, 1, 0.55) if classic else Color(HomeKit.PINK, 0.5)
	var lines := PackedVector2Array()
	for y in engine.h:
		for x in engine.w:
			if not engine.open_cell(Vector2i(x, y)):
				continue
			var p := o + Vector2(x, y) * cs
			lines.append_array([p + Vector2(cs * 0.06, 0), p + Vector2(cs * 0.06, cs * 0.22)])
			lines.append_array([p + Vector2(cs * 0.06, cs * 0.78), p + Vector2(cs * 0.06, cs)])
	s.draw_multiline(lines, paint, maxf(1.0, cs * 0.025))
	# Obstacles inside the lot.
	for cell in engine.walls:
		var kind := int(engine.walls[cell])
		if kind != LotEngine.OFF:
			_obstacle(s, Rect2(o + Vector2(cell) * cs, Vector2(cs, cs)), kind, cell, classic)
	# Gap in the kerb at the exit (yellow edge lines) + EXIT sign + traffic light beside it.
	var side := Vector2(-ed.y, ed.x).abs()  # across the lane
	var mouth: Rect2
	if ed.x != 0.0:
		mouth = Rect2(Vector2(lot.end.x - 1 if ed.x > 0 else lot.position.x - cs * 0.8 + 1, gate.position.y), Vector2(cs * 0.8, cs))
	else:
		mouth = Rect2(Vector2(gate.position.x, lot.end.y - 1 if ed.y > 0 else lot.position.y - cs * 0.8 + 1), Vector2(cs, cs * 0.8))
	s.draw_rect(mouth, road)
	var yl := Color("ffd54f")
	if side.y > 0.0:
		s.draw_rect(Rect2(mouth.position, Vector2(mouth.size.x, cs * 0.04)), yl)
		s.draw_rect(Rect2(mouth.position + Vector2(0, cs * 0.96), Vector2(mouth.size.x, cs * 0.04)), yl)
	else:
		s.draw_rect(Rect2(mouth.position, Vector2(cs * 0.04, mouth.size.y)), yl)
		s.draw_rect(Rect2(mouth.position + Vector2(cs * 0.96, 0), Vector2(cs * 0.04, mouth.size.y)), yl)
	var sc := gate.get_center() - side * cs * 0.95  # sign on one side of the exit
	var sign := Rect2(sc - Vector2(cs * 0.25, cs * 0.17), Vector2(cs * 0.5, cs * 0.34))
	s.draw_rect(sign, Color("2e7d32") if classic else Color("00e676", 0.25))
	s.draw_rect(sign, Color.WHITE, false, maxf(1.0, cs * 0.02))
	s.draw_string(ThemeDB.fallback_font, sign.position + Vector2(0, sign.size.y * 0.75), "EXIT", HORIZONTAL_ALIGNMENT_CENTER, sign.size.x, int(cs * 0.17), Color.WHITE)
	var lc0 := gate.get_center() + side * cs * 0.85  # traffic light on the other side
	var tl := Rect2(lc0 - Vector2(cs * 0.09, cs * 0.25), Vector2(cs * 0.18, cs * 0.5))
	s.draw_rect(tl, Color("212121"))
	for j in 3:
		var lc: Color = [Color("e53935"), Color("ffb300"), Color("43a047")][j]
		s.draw_rect(Rect2(tl.position + Vector2(cs * 0.04, cs * (0.04 + j * 0.155)), Vector2(cs * 0.1, cs * 0.12)), lc if j == 2 else lc.darkened(0.6))
	# Trees and bushes on the grass (fixed spots, skipped if they'd cover the lot or the roads).
	var rng := RandomNumberGenerator.new()
	rng.seed = 1201 + engine.level
	var keep_out := [lot.grow(cs * 0.3), lane.grow(cs * 0.7), street.grow(cs * 0.1)]
	var placed := 0
	for _t in 60:
		var p := Vector2(rng.randf() * s.size.x, rng.randf() * s.size.y)
		var rad := cs * rng.randf_range(0.22, 0.4)
		var bad := false
		for ko in keep_out:
			if ko.grow(rad).has_point(p):
				bad = true
		if bad:
			continue
		_tree(s, p, rad, classic, rng.randf() < 0.3)
		placed += 1
		if placed >= 12:
			break
	# Off-lot cells inside the lot's box: a planted bed with a bush, so the lot's shape reads.
	for cell in engine.walls:
		if int(engine.walls[cell]) == LotEngine.OFF:
			var r := Rect2(o + Vector2(cell) * cs, Vector2(cs, cs))
			if (cell.x + cell.y) % 2 == 0:
				_tree(s, r.get_center(), cs * 0.3, classic, true)

## One obstacle in a lot cell: 0 grass median, 1 trash can, 2 cone, 3 pillar.
func _obstacle(s: Control, r: Rect2, kind: int, cell: Vector2i, classic: bool) -> void:
	var cs := r.size.x
	var c := r.get_center()
	match kind:
		0:  # grass median: kerbed planter joined to its neighbours, a bush in it
			var bed := r.grow(-cs * 0.08)
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if int(engine.walls.get(cell + d, -1)) == 0:  # stretch into the next median cell
					bed = bed.merge(Rect2(bed.position + Vector2(d) * cs * 0.1, bed.size))
			s.draw_rect(bed, Color("c9ced6") if classic else Color(HomeKit.BLUE, 0.4))
			s.draw_rect(bed.grow(-cs * 0.07), Color("66a843") if classic else Color("12301e"))
			_tree(s, c, cs * 0.24, classic, true)
		1:  # trash can seen from above: round-ish bin with a lid
			s.draw_rect(Rect2(c - Vector2(cs, cs) * 0.24 + Vector2(cs * 0.05, cs * 0.06), Vector2(cs, cs) * 0.48), Color(0, 0, 0, 0.3))
			var bin := StyleBoxFlat.new()
			bin.bg_color = Color("2e7d32") if classic else Color("0f2a1a")
			bin.set_corner_radius_all(int(cs * 0.2))
			bin.set_border_width_all(maxi(1, int(cs * 0.04)))
			bin.border_color = Color("1b5e20") if classic else Color("5affc8")
			s.draw_style_box(bin, Rect2(c - Vector2(cs, cs) * 0.24, Vector2(cs, cs) * 0.48))
			s.draw_rect(Rect2(c - Vector2(cs * 0.14, cs * 0.03), Vector2(cs * 0.28, cs * 0.06)), Color("a5d6a7") if classic else Color("5affc8", 0.6))
		2:  # traffic cone: orange square base, striped tip
			s.draw_rect(Rect2(c - Vector2(cs, cs) * 0.2, Vector2(cs, cs) * 0.4), Color("e65100") if classic else Color("ff6d00", 0.4))
			s.draw_rect(Rect2(c - Vector2(cs, cs) * 0.13, Vector2(cs, cs) * 0.26), Color("ff9100"))
			s.draw_rect(Rect2(c - Vector2(cs, cs) * 0.08, Vector2(cs, cs) * 0.16), Color.WHITE)
			s.draw_rect(Rect2(c - Vector2(cs, cs) * 0.04, Vector2(cs, cs) * 0.08), Color("ff6d00"))
		_:  # concrete pillar with yellow-black hazard band
			s.draw_rect(Rect2(c - Vector2(cs, cs) * 0.3 + Vector2(cs * 0.05, cs * 0.06), Vector2(cs, cs) * 0.6), Color(0, 0, 0, 0.3))
			s.draw_rect(Rect2(c - Vector2(cs, cs) * 0.3, Vector2(cs, cs) * 0.6), Color("ffca28") if classic else Color("ffd23f", 0.6))
			for j in 3:
				s.draw_rect(Rect2(c - Vector2(cs * 0.3, cs * 0.3) + Vector2(cs * 0.2 * j, 0), Vector2(cs * 0.1, cs * 0.6)), Color("212121"))
			s.draw_rect(Rect2(c - Vector2(cs, cs) * 0.2, Vector2(cs, cs) * 0.4), Color("9e9e9e") if classic else Color("2a2f4a"))
			s.draw_rect(Rect2(c - Vector2(cs, cs) * 0.2, Vector2(cs, cs) * 0.4), Color("616161") if classic else Color(HomeKit.BLUE, 0.8), false, maxf(1.0, cs * 0.03))

func _tree(s: Control, p: Vector2, r: float, classic: bool, bush: bool) -> void:
	_dot(s, p + Vector2(r * 0.25, r * 0.3), r, Color(0, 0, 0, 0.25))
	if classic:
		_dot(s, p, r, Color("2e7d32") if not bush else Color("558b2f"))
		_dot(s, p - Vector2(r * 0.25, r * 0.25), r * 0.55, Color("43a047") if not bush else Color("7cb342"))
	else:
		_dot(s, p, r, Color("1b0f2e"))
		s.draw_arc(p, r, 0, TAU, 20, Color(HomeKit.PINK if bush else HomeKit.BLUE, 0.7), maxf(1.5, r * 0.08))

func _draw_board() -> void:
	var cs := _cell_size()
	var o := _origin()
	# Cars.
	var t := Time.get_ticks_msec() / 1000.0
	var mine := _car_def(car_id if _owns(car_id) else "hatch")
	for i in engine.cars.size():
		var c: Dictionary = engine.cars[i]
		var off := 0.0
		if i == drag_car:
			off = drag_cells
		elif i == anim_car:
			off = anim_off
		var pos := Vector2(c.x, c.y) + (Vector2(off, 0) if c.horiz else Vector2(0, off))
		var size: Vector2 = Vector2(c.len, 1) if c.horiz else Vector2(1, c.len)
		var center: Vector2 = o + (pos + size / 2.0) * cs
		var kind := "plain"
		var col := _car_color(i)
		if i == 0:
			kind = str(mine.kind)
			col = Color(mine.color)
		elif c.len >= 3:
			kind = "truck" if i % 2 == 0 else "bus"
		elif i % 3 == 0:
			kind = "van"
		# Vertical cars face down or up (by index) so the lot looks parked, not all one way.
		var rot := 0.0 if c.horiz else (PI / 2.0 if i % 2 == 0 else -PI / 2.0)
		if c.horiz and i != 0 and i % 2 == 1:
			rot = PI
		if i == 0:  # the player's car always faces the exit
			rot = [0.0, PI, PI / 2.0, -PI / 2.0][engine.exit_side]
		board.draw_set_transform(center, rot, Vector2.ONE)
		_draw_vehicle(board, Vector2.ZERO, cs, int(c.len), col, kind, i == 0, i == hint_car, t, true)
		board.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Hint arrow.
	if hint_car >= 0 and hint_car < engine.cars.size():
		var hc: Dictionary = engine.cars[hint_car]
		var mid: Vector2 = o + (Vector2(hc.x, hc.y) + (Vector2(hc.len, 1) if hc.horiz else Vector2(1, hc.len)) * 0.5) * cs
		var dir := Vector2(signf(hint_delta), 0) if hc.horiz else Vector2(0, signf(hint_delta))
		var bob := sin(t * 6.0) * cs * 0.06
		var tip: Vector2 = mid + dir * (cs * (hc.len * 0.5 + 0.35) + bob)
		var perp := Vector2(-dir.y, dir.x)
		board.draw_colored_polygon(PackedVector2Array([tip, tip - dir * cs * 0.3 + perp * cs * 0.2, tip - dir * cs * 0.3 - perp * cs * 0.2]), Color("ffd54f"))

## One vehicle seen from above, centred on c, pointing right (+x), len cells long.
## kind: plain / van / truck / bus, or a shop style (stripe, cab, twin, rover, spoiler, neon, gold).
func _draw_vehicle(cv: CanvasItem, c: Vector2, cs: float, cells: int, col: Color, kind: String, player: bool, hinted: bool, t: float, use_skin: bool) -> void:
	var classic := skin == "classic" or not use_skin
	var w := cs * cells - cs * 0.14
	var h := cs * 0.74
	var body := Rect2(c - Vector2(w, h) / 2.0, Vector2(w, h))
	# Shadow and wheels.
	cv.draw_rect(Rect2(body.position + Vector2(cs * 0.05, cs * 0.07), body.size), Color(0, 0, 0, 0.3))
	var tyre := Color("1c1c1c")
	var wl := cs * 0.24
	var wh := cs * 0.1
	for fx in [0.17, 0.83] if cells == 2 else [0.12, 0.62, 0.88]:
		for sy in [-1.0, 1.0]:
			cv.draw_rect(Rect2(Vector2(body.position.x + w * fx - wl / 2.0, c.y + sy * (h / 2.0 + cs * 0.01) - wh / 2.0), Vector2(wl, wh)), tyre)
	var sb := StyleBoxFlat.new()
	var body_col := col if classic else Color(col, 0.22)
	if kind == "neon":
		body_col = Color("111318")
	sb.bg_color = body_col
	sb.set_corner_radius_all(int(cs * (0.12 if kind in ["truck", "bus", "van"] else 0.24)))
	sb.set_border_width_all(maxi(1, int(cs * 0.035)))
	sb.border_color = col.darkened(0.35) if classic else col.lightened(0.2)
	if kind == "neon":
		sb.border_color = Color("18ffff")
		sb.set_border_width_all(maxi(2, int(cs * 0.05)))
	if kind == "gold":
		sb.border_color = Color("fff8e1")
	cv.draw_style_box(sb, body)
	var glass := Color("90caf9") if classic else Color(col.lightened(0.5), 0.55)
	var dark := Color("263238")
	var x0 := body.position.x
	var y0 := body.position.y
	# Side highlight for a bit of shine.
	cv.draw_rect(Rect2(x0 + w * 0.08, y0 + h * 0.08, w * 0.84, h * 0.08), Color(1, 1, 1, 0.22 if classic else 0.1))
	if kind == "truck":
		# Cab at the front, a long cargo box behind.
		var cab_w := cs * 0.8
		cv.draw_rect(Rect2(x0 + w - cab_w, y0, cs * 0.04, h), dark)
		cv.draw_rect(Rect2(x0 + w - cab_w * 0.42, y0 + h * 0.12, cab_w * 0.22, h * 0.76), glass)
		cv.draw_rect(Rect2(x0 + cs * 0.06, y0 + h * 0.22, w - cab_w - cs * 0.12, h * 0.56), Color(1, 1, 1, 0.12))
		for j in 4:
			cv.draw_rect(Rect2(x0 + cs * 0.12 + j * (w - cab_w) / 4.0, y0 + h * 0.1, cs * 0.03, h * 0.8), Color(0, 0, 0, 0.18))
	elif kind == "bus":
		cv.draw_rect(Rect2(x0 + w - cs * 0.32, y0 + h * 0.12, cs * 0.18, h * 0.76), glass)
		for j in 5:
			var wx := x0 + cs * 0.14 + j * (w - cs * 0.6) / 5.0
			cv.draw_rect(Rect2(wx, y0 + h * 0.05, (w - cs * 0.6) / 5.0 - cs * 0.05, h * 0.12), glass.darkened(0.1))
			cv.draw_rect(Rect2(wx, y0 + h * 0.83, (w - cs * 0.6) / 5.0 - cs * 0.05, h * 0.12), glass.darkened(0.1))
		cv.draw_rect(Rect2(x0 + w * 0.3, y0 + h * 0.35, w * 0.35, h * 0.3), Color(1, 1, 1, 0.15))
	else:
		# Car / van: windscreen (front = right), roof, rear window.
		var roof0 := 0.32 if kind != "van" else 0.12
		var front := 0.66 if kind != "van" else 0.72
		var wsx := x0 + w * front
		cv.draw_colored_polygon(PackedVector2Array([
			Vector2(wsx, y0 + h * 0.1), Vector2(wsx + w * 0.13, y0 + h * 0.2),
			Vector2(wsx + w * 0.13, y0 + h * 0.8), Vector2(wsx, y0 + h * 0.9)]), glass)
		cv.draw_rect(Rect2(x0 + w * roof0, y0 + h * 0.12, w * (front - roof0), h * 0.76), body_col.darkened(0.1) if kind != "neon" else Color("1d2330"))
		cv.draw_colored_polygon(PackedVector2Array([
			Vector2(x0 + w * roof0, y0 + h * 0.12), Vector2(x0 + w * roof0, y0 + h * 0.88),
			Vector2(x0 + w * (roof0 - 0.1), y0 + h * 0.8), Vector2(x0 + w * (roof0 - 0.1), y0 + h * 0.2)]), glass.darkened(0.2))
		# Mirrors.
		cv.draw_rect(Rect2(wsx - cs * 0.02, y0 - cs * 0.05, cs * 0.07, cs * 0.06), body_col.darkened(0.25))
		cv.draw_rect(Rect2(wsx - cs * 0.02, y0 + h - cs * 0.01, cs * 0.07, cs * 0.06), body_col.darkened(0.25))
	# Extras for the shop styles.
	match kind:
		"stripe":
			cv.draw_rect(Rect2(x0, c.y - h * 0.08, w, h * 0.16), Color(1, 1, 1, 0.85))
		"twin":
			cv.draw_rect(Rect2(x0, c.y - h * 0.2, w, h * 0.1), Color.WHITE)
			cv.draw_rect(Rect2(x0, c.y + h * 0.1, w, h * 0.1), Color.WHITE)
		"cab":
			cv.draw_rect(Rect2(x0 + w * 0.42, c.y - h * 0.22, w * 0.12, h * 0.44), Color("212121"))
			cv.draw_rect(Rect2(x0 + w * 0.44, c.y - h * 0.16, w * 0.08, h * 0.32), Color("fff59d"))
			for j in 6:
				cv.draw_rect(Rect2(x0 + w * (0.05 + j * 0.15), y0 + h * 0.86, w * 0.075, h * 0.1), Color("212121"))
		"rover":
			cv.draw_rect(Rect2(x0 - cs * 0.04, c.y - h * 0.2, cs * 0.1, h * 0.4), Color("212121"))
			for j in 3:
				cv.draw_rect(Rect2(x0 + w * (0.36 + j * 0.09), y0 + h * 0.18, w * 0.03, h * 0.64), Color(0, 0, 0, 0.35))
		"spoiler":
			cv.draw_rect(Rect2(x0 + cs * 0.02, y0 - cs * 0.02, cs * 0.1, h + cs * 0.04), Color("212121"))
			cv.draw_rect(Rect2(x0 + w * 0.76, c.y - h * 0.04, w * 0.18, h * 0.08), Color(0, 0, 0, 0.4))
		"neon":
			var gl := 0.6 + 0.4 * sin(t * 4.0)
			cv.draw_rect(body.grow(cs * 0.03), Color("18ffff", 0.35 * gl), false, maxf(2.0, cs * 0.05))
			cv.draw_rect(Rect2(x0, c.y - h * 0.04, w, h * 0.08), Color("ff4081"))
		"gold":
			cv.draw_rect(Rect2(x0 + w * 0.1, y0 + h * 0.08, w * 0.8, h * 0.12), Color(1, 1, 1, 0.5))
			cv.draw_rect(Rect2(x0 + w * 0.1, y0 + h * 0.8, w * 0.8, h * 0.06), Color("ff8f00", 0.6))
	# Headlights and tail lights.
	cv.draw_rect(Rect2(x0 + w - cs * 0.06, y0 + h * 0.08, cs * 0.06, h * 0.18), Color("fffde7"))
	cv.draw_rect(Rect2(x0 + w - cs * 0.06, y0 + h * 0.74, cs * 0.06, h * 0.18), Color("fffde7"))
	cv.draw_rect(Rect2(x0, y0 + h * 0.08, cs * 0.05, h * 0.16), Color("d50000"))
	cv.draw_rect(Rect2(x0, y0 + h * 0.76, cs * 0.05, h * 0.16), Color("d50000"))
	if player:
		# ★ on the roof marks the car that has to get out, whatever its colour.
		var sp := Vector2(x0 + w * 0.48, c.y)
		var pts := PackedVector2Array()
		for j in 10:
			var a := -PI / 2.0 + j * PI / 5.0
			pts.append(sp + Vector2(cos(a), sin(a)) * cs * (0.16 if j % 2 == 0 else 0.07))
		cv.draw_colored_polygon(pts, Color.WHITE)
	if hinted:
		var a := 0.5 + 0.5 * sin(t * 6.0)
		cv.draw_rect(body.grow(cs * 0.05), Color("ffd54f", a), false, maxf(2.0, cs * 0.06))

func _process(_delta: float) -> void:
	if board and (hint_car >= 0 or car_id == "neon"):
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
		"records": true,
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"daily_helps": true,   # one help every 12 h, subscribers 5 a day
		"options": func(body): extras.options(body),
		"info": info,
		"play_look": "kerb", "play_color": Color("ffd54f"),  # STANDARDS §9.8a
		"accent": HomeKit.GOLD,
		"subtitle": "Slide the cars out of the way and drive your car to the exit.",
		"logo": _draw_home_logo,
		"modes": [
			{"text": "▶  Play", "sub": "Pick up at your latest level", "action": _play_latest},
			{"text": "🔢 Levels", "sub": "Pick any level you have reached", "action": _open_select},
			{"text": "🛒 Car Shop", "sub": "Spend your coins on cooler cars", "action": _open_shop},
		],
		"can_resume": func(): return level > 1 or unlocked > 1 or engine.moves > 0,
		"resume": _load_saved_game,
		"resume_text": func(): return tr("Level %d") % level,
		"restart": _on_restart,
		"helps": [
			{"text": "💡 Hint", "how": "Shows which car to slide next, and which way. That level then earns no stars or coins and sets no records.", "action": _help_hint},
			# One help per game (money model, 2026-12-25): the 💡 stays; a level solved with it opens the next one.
			# {"text": "⏭ Skip level", "how": "Unlocks the next level and takes you there.", "action": _help_skip},
		],
		"board": "Levels cleared",
		"board_note": "Levels cleared without a hint.",
	})
	add_child(home)
	extras.setup(self, home, {"id": "lot_escape", "in_run": func(): return not win_dialog.visible and not exiting, "hide": [holder]})
	extras.tidy(win_dialog)
	extras.split(holder, [level_box, stats_label, tool_box], 0.62)
	extras.fitted.connect(_on_fit)

func _on_pause_home() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _draw_home_logo(c: Control) -> void:
	var k := minf(c.size.y / 3.0, 46.0)
	var o := Vector2(c.size.x / 2.0, c.size.y / 2.0)
	var cols := [Color("e53935"), Color("1e88e5"), Color("fdd835")]
	var lens := [2, 2, 3]
	var kinds := ["plain", "van", "truck"]
	for r in 3:
		var x := -k * 0.5 if r != 1 else k * 0.5
		_draw_vehicle(c, o + Vector2(x, (r - 1) * k), k, lens[r], cols[r], kinds[r], r == 0, false, 0.0, false)

func _play_latest() -> void:
	_load_level(unlocked)

func _sfx(sound: String) -> void:
	if LIB_SOUNDS.has(sound):
		SoundLib.play(self, LIB_SOUNDS[sound], -4.0)
		return
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

func _play_music() -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play("calm", self, 0, 2.0)

# A round dot drawn as a picture: each draw_circle is its own draw call and costs about 0.1 ms (CLAUDE.md, Gotchas).
var _dot_tex: ImageTexture

func _dot(cv: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	if _dot_tex == null:
		var im := Image.create(64, 64, true, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				im.set_pixel(x, y, Color(1, 1, 1, clampf(31.5 - Vector2(x - 31.5, y - 31.5).length(), 0.0, 1.0)))
		im.generate_mipmaps()
		_dot_tex = ImageTexture.create_from_image(im)
	cv.draw_texture_rect(_dot_tex, Rect2(c - Vector2(r, r) * 1.03, Vector2(r, r) * 2.06), false, col)

## Sizes for this window (game_extras.gd).
func _on_fit(wide: bool, low: bool) -> void:
	level_btn.custom_minimum_size = Vector2(minf(250.0, extras.side_width() - 170.0) if wide else 250.0, 56)
	level_btn.add_theme_font_size_override("font_size", 21 if wide else 26)
	level_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tool_box.add_theme_constant_override("margin_bottom", 6 if low else 30)
	select_grid.columns = 10 if wide else 5
	board.queue_redraw()
	scenery.queue_redraw()

# ---------- box-count hooks (tools/box_steps.json) ----------

func review_records() -> void:
	home.show_records()

func review_options() -> void:
	home._show_options()

func review_play() -> void:
	home.play_now(_load_level.bind(1))

func review_pause() -> void:
	home.pause()

func review_result() -> void:
	_load_level(1)
	_solve_all()

## Tests: the whole solution at once.
func _solve_all() -> void:
	for i in 200:
		var h: Array = engine.hint()
		if h.is_empty() or engine.is_solved() or engine.lane_clear():
			break
		engine.slide(int(h[0]), int(h[1]))
	_after_move(1)
