extends Control

## Block Drop -- drag sideways on the well to move, tap to rotate, flick down
## to drop. The buttons below do the same.
## 2026-12-12 (owner: "classic and skull mode dont have much of a difference", "add a reloaded
## mode, where the blocks turn into colored sand"):
##   - Classic now looks classic: solid bevelled blocks on a plain slate well (plus the kit's
##     retro filter); Skull mode keeps the neon city and every block carries a little skull.
##   - ⏳ Reloaded (block_drop_sand.gd): each piece is one colour and crumbles into sand when it
##     lands; a colour patch that reaches from wall to wall clears.
## 2026-12-13 (owner: Reloaded "too easy... more colors should start"; also try primary colours
## that mix, "try both methods and see which is better"): Reloaded adds a colour every level;
## 🎨 Colour Mix is a second Landing button (a trial, to compare) where primaries mix on contact.
## 2026-12-13 (owner: "i wouldnt have it start by giving you easy normal or hard options... just
## start game... as you play, progression unlocks normal, and difficult"): the Landing has one
## ▶ Start game; every game starts Easy and turns Normal, then Hard, as the level climbs (STAGES).

const BDEngine = preload("res://scripts/games/block_drop/block_drop_engine.gd")
const Sand = preload("res://scripts/games/block_drop/block_drop_sand.gd")
## Menus: carousel standard, stock tier, since 2026-12-24 (was S10 Bento Grid, menu_styles.gd).
const Carousel = preload("res://scripts/games/block_drop/block_drop_carousel.gd")
const HomeKit = preload("res://scripts/games/block_drop/home_kit.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const UI = preload("res://scripts/common/ui.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it,
## and the game must still run there (without the ? button).
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"

const SoundLib = preload("res://scripts/games/block_drop/sound_lib.gd")
const BEST_PATH := "user://block_drop_best.json"
const PREFS_PATH := "user://block_drop_prefs.json"
const SAVE_PATH := "user://block_drop_save.json"
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"
var cloud: Node = null  # CloudSave (STANDARDS §18): the best score follows the account
## [name, first level, step-time multiplier]
const DIFFICULTIES := [["Easy", 1, 1.4], ["Normal", 1, 1.0], ["Hard", 5, 1.0]]
## In-game progression (owner 2026-12-13), replacing the Easy/Normal/Hard picker:
## [name, from level, step-time multiplier]. Classic levels come every 10 lines (Normal at 20 lines,
## Hard at 50); Reloaded every 4 clears (Normal at 8 clears, Hard at 20).
const STAGES := [["Easy", 1, 1.4], ["Normal", 3, 1.0], ["Hard", 6, 0.85]]
## [name, columns, rows]
const BOARDS := [["Classic", 10, 20], ["Big", 12, 24], ["Huge", 14, 28]]
## Piece colours in PIECES order (I, O, T, S, Z, J, L), from the neon palette
## (reference/art/ART_STYLE.md). Deliberately NOT the famous falling-block
## game's colour per piece (cyan I, yellow O, purple T...): its look is
## protected even though the mechanics aren't (docs/ip-audit-2026-10-06.md).
const COLORS := [Color("ff2bd6"), Color("7dff3a"), Color("ffae2b"), Color("ff4f9a"),
	Color("29e6ff"), Color("9b4dff"), Color("3a8cff")]
## Classic look: solid colours, again NOT the famous game's colour per piece (I red, O blue,
## T green, S orange, Z purple, J yellow, L teal here).
const CLASSIC_COLORS := [Color("e53935"), Color("1e88e5"), Color("43a047"), Color("fb8c00"),
	Color("8e24aa"), Color("fdd835"), Color("00897b")]
## Reloaded sand colours (classic, voodoo), in the order they join: Easy and Normal start with 3,
## Hard with 4, and every level adds the next one up to 6 (block_drop_sand.gd colors_for_level()).
## (2026-12-12 was fixed 3 / 4 / 5 colours; owner 2026-12-13: too easy, more colours as you go.)
const SAND_CLASSIC := [Color("e2504a"), Color("f2c14e"), Color("4a90d9"), Color("5cb85c"), Color("a66cc1"), Color("f27ab8")]
const SAND_VOODOO := [Color("ff2bd6"), Color("ffae2b"), Color("29e6ff"), Color("7dff3a"), Color("9b4dff"), Color("f4f4ff")]
const SAND_COLORS_BY_DIFF := [3, 3, 4]
## Colour Mix palette (block_drop_sand.gd MIXES): red, yellow, blue, then green, purple, orange.
const MIX_CLASSIC := [Color("e2504a"), Color("f2c14e"), Color("4a90d9"), Color("5cb85c"), Color("a66cc1"), Color("f0883a")]
const MIX_VOODOO := [Color("ff3b5c"), Color("ffe03a"), Color("2b8cff"), Color("7dff3a"), Color("b04dff"), Color("ff9a2b")]
## Little skull (5 x 5, 1 = bone) drawn on every block in Skull mode: rects only, cheap to draw.
const SKULL := ["01110", "11111", "10101", "11111", "01010"]
var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit: Home screen + pause menu
var engine: BDEngine
var board: Control
var side: Control
var gravity: Timer
var start_dialog: ColorRect
var over_dialog: ColorRect
var pause_dialog: ColorRect
var running := false
var best: int = 0
var drag_origin := Vector2.ZERO
var drag_moved := 0
var dragging := false
var drag_time: int = 0
var difficulty: int = 1
var board_size: int = 0
var stars: Array = []       # [x 0..1, y 0..0.7, size, phase]
var city: Array = []        # [x 0..1, width 0..1, height 0..1, hue]
var skin := "classic"       # "classic" | "voodoo" (Skull mode), set by the kit via _set_skin()
var mode := "classic"       # "classic" | "sand" (Reloaded)
var sand: Sand
var sand_img: Image
var sand_tex: ImageTexture
var sand_drawn := PackedByteArray()  # the grains sand_tex shows now (the picture is rebuilt only when they change)
var sand_drawn_key := []
var sand_speck := PackedByteArray()  # per-grain brightness wobble so sand looks grainy
var best_sand: int = 0
var sand_mix := false       # Reloaded's Colour Mix trial (owner 2026-12-13)
var best_mix: int = 0
var banner_t := 0.0         # seconds left on the banner (a new colour, or the stage: Normal, Hard)
var banner_text := ""
var banner_col := Color.WHITE
var stage: int = 0          # index into STAGES for the game in play
func _ready() -> void:
	preload("res://scripts/games/block_drop/block_drop_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = BDEngine.new()
	sand = Sand.new()
	var data = SaveUtil.read(BEST_PATH)
	if data != null:
		best = int(data.get("best", 0))
		best_sand = int(data.get("best_sand", 0))
		best_mix = int(data.get("best_mix", 0))
	var prefs = SaveUtil.read(PREFS_PATH)
	if prefs != null:
		difficulty = clampi(int(prefs.get("difficulty", 1)), 0, DIFFICULTIES.size() - 1)
		board_size = clampi(int(prefs.get("board", 0)), 0, BOARDS.size() - 1)
	_make_city()
	_build_ui()
	engine.reset()
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("block_drop", BEST_PATH, _progress_score, _on_cloud_progress)
		add_child(cloud)
	_music("lively")

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	var bg := HomeKit.backdrop()
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 10)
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
	title.text = tr("🧱 Block Drop")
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

	var play := HBoxContainer.new()
	play.size_flags_vertical = Control.SIZE_EXPAND_FILL
	play.add_theme_constant_override("separation", 10)
	root.add_child(play)
	board = Control.new()
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.size_flags_stretch_ratio = 3.0
	board.mouse_filter = Control.MOUSE_FILTER_STOP
	board.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # Reloaded's sand picture: crisp grains
	board.draw.connect(_draw_board)
	board.gui_input.connect(_on_board_input)
	board.resized.connect(board.queue_redraw)
	play.add_child(board)
	side = Control.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.draw.connect(_draw_side)
	play.add_child(side)

	var controls := HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation", 10)
	var cm := MarginContainer.new()
	cm.add_theme_constant_override("margin_bottom", 30)
	cm.add_child(controls)
	root.add_child(cm)
	controls.add_child(_ctrl("◀", _on_left))
	controls.add_child(_ctrl("↺", _on_rotate_left))
	controls.add_child(_ctrl("↻", _on_rotate))
	controls.add_child(_ctrl("▼", _on_soft))
	controls.add_child(_ctrl("⇊", _on_hard))
	controls.add_child(_ctrl("▶", _on_right))

	gravity = Timer.new()
	gravity.timeout.connect(_on_gravity)
	add_child(gravity)

	start_dialog = UI.build_dialog(tr("🧱 Block Drop"), [
		{"text": tr("Start"), "action": _start},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	start_dialog.get_meta("message_label").text = tr("Fill whole rows to clear them. Tap to rotate, drag to move, flick down to drop.")
	_add_mode_pickers(start_dialog)
	add_child(start_dialog)
	over_dialog = UI.build_dialog(tr("Game Over"), [
		{"text": tr("Play Again"), "action": _on_over_main},
		{"text": tr("❤ Continue"), "action": _on_over_second},
		{"text": tr("🏠 Home"), "action": _go_home},
	], true)
	add_child(over_dialog)
	_bare_dialog()
	_find_over_buttons()
	pause_dialog = UI.build_dialog(tr("Paused"), [
		{"text": tr("Resume"), "action": _resume},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	])
	add_child(pause_dialog)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(preload("res://scripts/games/block_drop/block_drop_help.gd"))
	_build_home()
	if info:
		add_child(info)
		if best > 0:
			info.high("Best score", best)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.62)  # beside the Next panel, clear of ▶
	add_child(drawer)

## Two rows of choices above Start: how fast (Difficulty) and how big the
## well is (Board) -- a bigger well means smaller pieces with more room.
func _add_mode_pickers(dialog: Control) -> void:
	var msg: Label = dialog.get_meta("message_label")
	var box: VBoxContainer = msg.get_parent()
	var at := msg.get_index() + 1
	# 2026-12-13: no Difficulty row any more (the game goes Easy -> Normal -> Hard by itself).
	var rows := [[tr("Board"), BOARDS, "board"]]
	for spec in rows:
		var label := Label.new()
		label.text = spec[0]
		label.add_theme_font_size_override("font_size", 24)
		label.add_theme_color_override("font_color", Color(0.7, 0.7, 0.8))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(label)
		box.move_child(label, at)
		at += 1
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_child(row)
		box.move_child(row, at)
		at += 1
		var group := ButtonGroup.new()
		for i in spec[1].size():
			var b := Button.new()
			b.text = tr(spec[1][i][0])
			b.toggle_mode = true
			b.button_group = group
			b.custom_minimum_size = Vector2(104, 52)
			b.add_theme_font_size_override("font_size", 24)
			b.button_pressed = i == (difficulty if spec[2] == "difficulty" else board_size)
			b.pressed.connect(_pick_mode.bind(spec[2], i))
			var on := StyleBoxFlat.new()
			on.bg_color = Color(0.25, 0.5, 0.95)
			on.set_corner_radius_all(10)
			b.add_theme_stylebox_override("pressed", on)
			row.add_child(b)

func _pick_mode(kind: String, i: int) -> void:
	if kind == "difficulty":
		difficulty = i
	else:
		board_size = i
	SaveUtil.write(PREFS_PATH, {"difficulty": difficulty, "board": board_size})

func _ctrl(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(106, 96)
	b.add_theme_font_size_override("font_size", 56)   # bare (§19f, 2026-12-24): same place and touch size as the old boxes
	HomeKit.bare_button(b, HomeKit.CYAN)
	b.add_theme_color_override("font_color", Color(0.8, 0.95, 1.0))
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	return b

func _start() -> void:
	# Every game starts at the Easy stage (owner 2026-12-13); _update_stage() moves it on.
	var d: Array = STAGES[0]
	var b: Array = BOARDS[board_size]
	stage = 0
	banner_t = 0.0
	if mode == "sand":
		sand.configure(b[1], b[2], d[1], d[2], SAND_COLORS_BY_DIFF[0], sand_mix)
		sand.reset()
		_make_sand_image()
	else:
		engine.configure(b[1], b[2], d[1], d[2])
		engine.reset()
	over_dialog.visible = false
	helped = false
	running = true
	gravity.wait_time = _step_seconds()
	gravity.start()
	_redraw()

## Easy -> Normal -> Hard as the level climbs: sets the fall speed and, on a step up (not when
## a saved game is loaded: quiet), shows a banner.
func _update_stage(quiet: bool = false) -> void:
	var g = _g()
	var st := 0
	for i in STAGES.size():
		if g.level >= STAGES[i][1]:
			st = i
	g.speed_scale = STAGES[st][2]
	if st > stage and not quiet:
		_show_banner(tr("%s!") % tr(STAGES[st][0]), [HomeKit.LIME, HomeKit.CYAN, HomeKit.PINK][st])
	stage = st

func _show_banner(text: String, col: Color) -> void:
	if banner_t > 2.0:  # two at once (a level that adds a colour AND a stage): show both
		banner_text += "  " + text
	else:
		banner_text = text
		banner_col = col
	banner_t = 2.2
	_sfx("powerup")

func _step_seconds() -> float:
	return sand.step_seconds() if mode == "sand" else engine.step_seconds()

## The well as the view sees it: w, h, the falling piece, next piece, score... for either mode.
func _g():
	return sand if mode == "sand" else engine

func _resume() -> void:
	running = true
	gravity.start()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_node_ready() and running and home:
			home.pause()

func _redraw() -> void:
	board.queue_redraw()
	side.queue_redraw()

func _after_lock(_cleared: int) -> void:
	if mode == "sand":
		_after_sand_land()
		return
	if engine.over:
		SoundLib.play(self, "scifi/low_frequency_explosion", -4.0)
	elif _cleared >= 4:
		SoundLib.play(self, "impact/glass_heavy", -2.0)
		_sfx("merge")
	elif _cleared > 0:
		SoundLib.play(self, "impact/glass_medium", -4.0)
	else:
		SoundLib.play(self, "impact/plate_light", -6.0)
	_update_stage()
	gravity.wait_time = engine.step_seconds()
	if engine.over:
		running = false
		gravity.stop()
		SaveUtil.delete(SAVE_PATH)
		if engine.score > best and not helped:
			best = engine.score
			SaveUtil.write(BEST_PATH, {"best": best, "best_sand": best_sand, "best_mix": best_mix})
			if cloud and is_instance_valid(cloud) and cloud.is_inside_tree():
				cloud.saved()
		if info and not helped:   # counted when the game first ended; what a Continue adds never reaches a record
			info.add("Games played")
			info.best("Best score", best)
			info.high("Most lines", engine.lines)
		over_dialog.get_meta("message_label").text = tr("Score: %d") % engine.score + "\n" + tr("Best: %d") % best + _helped_note()
		_set_over_buttons()
		over_dialog.visible = true
	_redraw()

func _on_gravity() -> void:
	if not running:
		return
	if mode == "sand":
		if not sand.settling and sand.tick():
			_after_sand_land()
		_redraw()
		return
	var r := engine.tick()
	if r >= 0:
		_after_lock(r)
	else:
		_redraw()

func _on_left() -> void:
	if running:
		_g().move(-1)
		_redraw()

func _on_right() -> void:
	if running:
		_g().move(1)
		_redraw()

func _on_rotate() -> void:
	if running:
		_g().rotate(1)
		_redraw()

func _on_rotate_left() -> void:
	if running:
		_g().rotate(-1)
		_redraw()

func _on_soft() -> void:
	if running and mode == "sand":
		if not sand.settling:
			sand.score += 1
			if sand.tick():
				_after_sand_land()
		_redraw()
	elif running:
		var r := engine.tick()
		engine.score += 1
		if r >= 0:
			_after_lock(r)
		else:
			_redraw()

func _on_hard() -> void:
	if running and mode == "sand":
		if not sand.settling:
			sand.hard_drop()
			_after_sand_land()
	elif running:
		_after_lock(engine.hard_drop())

func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed):
		return
	match event.keycode:
		KEY_LEFT: _on_left()
		KEY_RIGHT: _on_right()
		KEY_UP: _on_rotate()
		KEY_Z: _on_rotate_left()
		KEY_DOWN: _on_soft()
		KEY_SPACE: _on_hard()

# ---------- drawing ----------

func _cell() -> float:
	var g = _g()
	return floor(min(board.size.x / g.w, board.size.y / g.h))

func _origin() -> Vector2:
	var c := _cell()
	var g = _g()
	return Vector2((board.size.x - c * g.w) / 2.0, (board.size.y - c * g.h) / 2.0)

## One block in the current look. Classic: solid with a bevel (light top-left, dark bottom-right).
## Skull mode: hollow glowing neon cell with a little skull inside.
func _block(canvas: CanvasItem, rect: Rect2, col: Color) -> void:
	var r := rect.grow(-1)
	if skin != "voodoo":
		var b := maxf(2.0, r.size.x * 0.14)
		canvas.draw_rect(r, col)
		canvas.draw_rect(Rect2(r.position, Vector2(r.size.x, b)), col.lightened(0.35))
		canvas.draw_rect(Rect2(r.position, Vector2(b, r.size.y)), col.lightened(0.2))
		canvas.draw_rect(Rect2(r.position + Vector2(0, r.size.y - b), Vector2(r.size.x, b)), col.darkened(0.35))
		canvas.draw_rect(Rect2(r.position + Vector2(r.size.x - b, 0), Vector2(b, r.size.y)), col.darkened(0.25))
		canvas.draw_rect(r, Color(0, 0, 0, 0.35), false, 1.0)
		return
	# Hollow glowing cell like the Landing picture: faint fill, bright rim, inner highlight.
	r = rect.grow(-2)
	canvas.draw_rect(r, Color(col, 0.2))
	canvas.draw_rect(r, col, false, 2.5)
	canvas.draw_rect(r.grow(2.5), Color(col, 0.2), false, 3.0)
	_skull(canvas, r.grow(-r.size.x * 0.2), Color(col.lightened(0.55), 0.9))

func _skull(canvas: CanvasItem, r: Rect2, col: Color) -> void:
	var px := r.size.x / 5.0
	if px < 1.5:
		return
	for y in 5:
		var line: String = SKULL[y]
		for x in 5:
			if line[x] == "1":
				canvas.draw_rect(Rect2(r.position + Vector2(x, y) * px, Vector2(px, px)), col)

func _make_city() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var x := 0.0
	while x < 1.0:
		var bw := r.randf_range(0.04, 0.09)
		city.append([x, bw, r.randf_range(0.06, 0.22), r.randi() % 3])
		x += bw + r.randf_range(0.0, 0.015)
	for i in 50:
		stars.append([r.randf(), r.randf() * 0.7, r.randf_range(1.0, 2.4), r.randf() * TAU])
	sand_speck.resize(64 * 128)
	for i in sand_speck.size():
		sand_speck[i] = r.randi_range(0, 255)

## Behind the well. Classic: a plain slate wall with faint bricks. Skull mode: the neon night,
## indigo-to-magenta sky, stars, a skull moon and a skyline.
func _draw_backdrop() -> void:
	var w := board.size.x
	var h := board.size.y
	if skin != "voodoo":
		board.draw_rect(Rect2(0, 0, w, h), Color("2c3440"))
		var bh := 22.0
		var row := 0
		var y := 0.0
		while y < h:
			board.draw_line(Vector2(0, y), Vector2(w, y), Color(0, 0, 0, 0.18), 1.0)
			var x := 0.0 if row % 2 == 0 else -bh
			while x < w:
				board.draw_line(Vector2(x, y), Vector2(x, y + bh), Color(0, 0, 0, 0.18), 1.0)
				x += bh * 2.0
			y += bh
			row += 1
		return
	var bands := 12
	for i in bands:
		var t := float(i) / (bands - 1)
		board.draw_rect(Rect2(0, h * i / bands, w, h / bands + 1.0), Color(0.03, 0.02, 0.12).lerp(Color(0.26, 0.05, 0.36), pow(t, 2.4)))
	for st in stars:
		var tw := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.003 + st[3])
		board.draw_rect(Rect2(st[0] * w, st[1] * h, st[2], st[2]), Color(0.8, 0.95, 1.0, 0.25 + 0.5 * tw))
	var moon := Vector2(w * 0.14, h * 0.09)
	var mr := minf(w, h) * 0.04
	HomeKit.glow_circle(board, moon, mr, HomeKit.CYAN, 3.0, 0.25)
	_skull(board, Rect2(moon - Vector2(mr, mr) * 0.7, Vector2(mr, mr) * 1.4), Color(HomeKit.CYAN, 0.55))
	var cols := [HomeKit.CYAN, HomeKit.MAGENTA, HomeKit.PURPLE]
	for bd in city:
		var col: Color = cols[bd[3]]
		var bh: float = bd[2] * h
		var rc := Rect2(bd[0] * w, h - bh, bd[1] * w, bh)
		board.draw_rect(rc, Color(0.04, 0.02, 0.12, 0.9))
		board.draw_rect(rc, Color(col, 0.45), false, 1.5)
		var wy := rc.position.y + 10.0
		while wy < h - 6.0:
			board.draw_line(Vector2(rc.position.x + 4, wy), Vector2(rc.end.x - 4, wy), Color(col, 0.15), 1.0)
			wy += 16.0

func _piece_color(p: int) -> Color:
	return (COLORS if skin == "voodoo" else CLASSIC_COLORS)[p]

func _sand_color(i: int) -> Color:
	if sand.mix:
		return (MIX_VOODOO if skin == "voodoo" else MIX_CLASSIC)[i]
	return (SAND_VOODOO if skin == "voodoo" else SAND_CLASSIC)[i]

func _draw_board() -> void:
	var c := _cell()
	var o := _origin()
	var g = _g()
	var classic := skin != "voodoo"
	var well := Rect2(o, Vector2(c * g.w, c * g.h))
	_draw_backdrop()
	board.draw_rect(well, Color("161b22") if classic else Color(0.03, 0.02, 0.1, 0.78))
	if classic:
		board.draw_rect(well.grow(3), Color("8a96a8"), false, 3.0)
	else:
		HomeKit.glow_rect(board, well, HomeKit.CYAN, 2.0)
	var grid := Color(1, 1, 1, 0.05) if classic else Color(HomeKit.PURPLE, 0.14)
	for x in range(1, g.w):
		board.draw_line(o + Vector2(x * c, 0), o + Vector2(x * c, c * g.h), grid)
	for y in range(1, g.h):
		board.draw_line(o + Vector2(0, y * c), o + Vector2(c * g.w, y * c), grid)
	if mode == "sand":
		_draw_sand(well)
	else:
		for i in engine.w * engine.h:
			var v: int = engine.well[i]
			if v != 0:
				_block(board, Rect2(o + Vector2(i % engine.w, i / engine.w) * c, Vector2(c, c)), _piece_color(v - 1))
	if banner_t > 0.0:
		_draw_banner(well)
	if g.over or (mode == "sand" and sand.settling):
		return
	var gy: int = g.ghost_y()
	var pcol: Color = _sand_color(sand.piece_col) if mode == "sand" else _piece_color(engine.piece)
	for cell in g.cells(g.piece, g.rot, Vector2i(g.pos.x, gy)):
		if cell.y >= 0:
			board.draw_rect(Rect2(o + Vector2(cell) * c, Vector2(c, c)).grow(-2), Color(pcol, 0.35) if mode == "sand" else Color(1, 1, 1, 0.12), false, 2.0)
	for cell in g.cells():
		if cell.y >= 0:
			_block(board, Rect2(o + Vector2(cell) * c, Vector2(c, c)), pcol)

func _draw_side() -> void:
	var font: Font = ThemeDB.fallback_font
	var g = _g()
	# A low window (sideways, PC): everything shrinks together so Next (and Colours) stay on the panel.
	var f := minf(1.0, side.size.y / (640.0 if mode == "sand" else 530.0))
	var sw := side.size.x / f
	side.draw_set_transform(Vector2.ZERO, 0.0, Vector2(f, f))
	var y := 30.0
	var rows := [[tr("Score"), g.score], [tr("Lines"), engine.lines], [tr("Level"), g.level], [tr("Best"), best]]
	if mode == "sand":
		rows = [[tr("Score"), sand.score], [tr("Clears"), sand.clears], [tr("Level"), sand.level], [tr("Best"), best_mix if sand.mix else best_sand]]
	for pair in rows:
		side.draw_string(font, Vector2(0, y), pair[0], HORIZONTAL_ALIGNMENT_CENTER, sw, 24, Color(0.65, 0.65, 0.75))
		side.draw_string(font, Vector2(0, y + 36), str(pair[1]), HORIZONTAL_ALIGNMENT_CENTER, sw, 32, Color(1, 1, 1))
		y += 90
	side.draw_string(font, Vector2(0, y), tr("Next"), HORIZONTAL_ALIGNMENT_CENTER, sw, 24, Color(0.65, 0.65, 0.75))
	var c: float = min(30.0, sw / 5.0)
	var ncol: Color = _sand_color(sand.next_col) if mode == "sand" else _piece_color(engine.next_piece)
	for cell in g.cells(g.next_piece, 0, Vector2i.ZERO):
		_block(side, Rect2(Vector2(sw / 2.0 - 2 * c + cell.x * c, y + 20 + cell.y * c), Vector2(c, c)), ncol)
	if mode == "sand":
		_draw_sand_colors(font, y + 20 + 3 * c + 24, sw)

## Reloaded: the colours in play as little swatches (Colour Mix: the three primaries, then the
## mixes they make), so a new colour is easy to spot.
func _draw_sand_colors(font: Font, y: float, sw: float) -> void:
	side.draw_string(font, Vector2(0, y), tr("Colours"), HORIZONTAL_ALIGNMENT_CENTER, sw, 24, Color(0.65, 0.65, 0.75))
	var n: int = 6 if sand.mix else sand.colors
	var k: float = minf(22.0, (sw - 8.0) / 3.0 - 6.0)
	for i in n:
		var col: int = i % 3
		var row: int = i / 3
		var r := Rect2(Vector2(sw / 2.0 - 1.5 * (k + 6.0) + col * (k + 6.0) + 3.0, y + 14 + row * (k + 6.0)), Vector2(k, k))
		side.draw_rect(r, _sand_color(i))
		if sand.mix and i >= Sand.PRIMARIES:
			side.draw_rect(r, Color(1, 1, 1, 0.6), false, 1.5)

# ---------- Reloaded (sand) ----------

## A banner across the well for a moment: "New colour!" (in that colour) or the new stage.
func _draw_banner(well: Rect2) -> void:
	var font: Font = ThemeDB.fallback_font
	var a: float = clampf(banner_t / 0.4, 0.0, 1.0)
	var col := banner_col
	var band := Rect2(well.position.x, well.position.y + well.size.y * 0.3, well.size.x, 84)
	board.draw_rect(band, Color(0, 0, 0, 0.6 * a))
	board.draw_rect(Rect2(band.position.x, band.position.y, band.size.x, 6), Color(col, a))
	board.draw_rect(Rect2(band.position.x, band.end.y - 6, band.size.x, 6), Color(col, a))
	board.draw_string(font, Vector2(band.position.x, band.position.y + 56), banner_text, HORIZONTAL_ALIGNMENT_CENTER, band.size.x, 40, Color(1, 1, 1, a))

func _make_sand_image() -> void:
	sand_img = Image.create(sand.gw, sand.gh, false, Image.FORMAT_RGBA8)
	sand_tex = ImageTexture.create_from_image(sand_img)
	sand_drawn_key = []

## The sand is one small picture (a pixel per grain), scaled up with no smoothing.
func _draw_sand(well: Rect2) -> void:
	if sand_img == null or sand_img.get_width() != sand.gw or sand_img.get_height() != sand.gh:
		_make_sand_image()
	var n := sand.gw * sand.gh
	var data := PackedByteArray()
	data.resize(n * 4)
	var pal: Array = []
	for i in SAND_CLASSIC.size():  # every palette holds 6
		pal.append(_sand_color(i))
	var flash_on := sand.flash_steps > 0 and (sand.flash_steps / 3) % 2 == 0
	var key := [skin, sand.mix, flash_on]
	if key == sand_drawn_key and sand.grains == sand_drawn:
		board.draw_texture_rect(sand_tex, well, false)
		return
	sand_drawn_key = key
	sand_drawn = sand.grains.duplicate()
	for k in n:
		var v := sand.grains[k]
		if v == 0:
			if flash_on and sand.flash[k] != 0:
				data[k * 4] = 255
				data[k * 4 + 1] = 255
				data[k * 4 + 2] = 255
				data[k * 4 + 3] = 230
			continue
		var col: Color = pal[v - 1]
		var f := 0.78 + 0.36 * (sand_speck[k % sand_speck.size()] / 255.0)
		data[k * 4] = clampi(int(col.r8 * f), 0, 255)
		data[k * 4 + 1] = clampi(int(col.g8 * f), 0, 255)
		data[k * 4 + 2] = clampi(int(col.b8 * f), 0, 255)
		data[k * 4 + 3] = 255
	sand_img.set_data(sand.gw, sand.gh, false, Image.FORMAT_RGBA8, data)
	sand_tex.update(sand_img)
	board.draw_texture_rect(sand_tex, well, false)

func _process(_delta: float) -> void:
	if not running:
		return
	if banner_t > 0.0:
		banner_t -= _delta
		board.queue_redraw()
	if mode != "sand":
		return
	if sand.settling or sand.flash_steps > 0:
		var before := sand.clears
		for _i in 2:
			sand.sand_step()
		if sand.clears > before:
			SoundLib.play(self, "impact/glass_medium", -4.0)
			_sfx("merge")
		if sand.new_color:
			sand.new_color = false
			_show_banner(tr("New colour!"), _sand_color(sand.colors - 1))
		if not sand.settling:
			_update_stage()
			gravity.wait_time = sand.step_seconds()
		if sand.over:
			_sand_over()
		_redraw()

func _after_sand_land() -> void:
	SoundLib.play(self, "impact/soft_medium", -6.0)
	if sand.over:
		_sand_over()
	_redraw()

func _sand_over() -> void:
	if not running:
		return
	SoundLib.play(self, "scifi/low_frequency_explosion", -4.0)
	running = false
	gravity.stop()
	SaveUtil.delete(SAVE_PATH)
	if helped:
		pass   # the record was counted before the Continue
	elif sand.mix and sand.score > best_mix:
		best_mix = sand.score
		SaveUtil.write(BEST_PATH, {"best": best, "best_sand": best_sand, "best_mix": best_mix})
		if cloud and is_instance_valid(cloud) and cloud.is_inside_tree():
			cloud.saved()
	elif not sand.mix and sand.score > best_sand:
		best_sand = sand.score
		SaveUtil.write(BEST_PATH, {"best": best, "best_sand": best_sand, "best_mix": best_mix})
		if cloud and is_instance_valid(cloud) and cloud.is_inside_tree():
			cloud.saved()
	if info and not helped:
		info.add("Games played")
		if sand.mix:
			info.high("Colour Mix best", best_mix)
			info.high("Most mixes", sand.mixes)
		else:
			info.high("Reloaded best", best_sand)
			info.high("Most colours", sand.colors)
		info.high("Most sand clears", sand.clears)
	over_dialog.get_meta("message_label").text = tr("Score: %d") % sand.score + "\n" + tr("Best: %d") % (best_mix if sand.mix else best_sand) + _helped_note()
	_set_over_buttons()
	over_dialog.visible = true
	_redraw()

func _on_board_input(event: InputEvent) -> void:
	if not running:
		return
	var c := _cell()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			dragging = true
			drag_origin = event.position
			drag_moved = 0
			drag_time = Time.get_ticks_msec()
		elif dragging:
			dragging = false
			var d: Vector2 = event.position - drag_origin
			var quick: bool = Time.get_ticks_msec() - drag_time < 300
			if drag_moved == 0 and d.length() < c * 0.6:
				_on_rotate()
			elif d.y > c * 2.5 and d.y > abs(d.x) * 1.5 and quick:
				_on_hard()
	elif event is InputEventMouseMotion and dragging:
		var steps := int((event.position.x - drag_origin.x) / c)
		while steps > drag_moved:
			_g().move(1)
			drag_moved += 1
		while steps < drag_moved:
			_g().move(-1)
			drag_moved -= 1
		_redraw()

# ---------- result card + Continue (the kit's help) ----------

var helped := false          # this game used its Continue
var over_main: Button        # the card's one boxed button: Continue while there is a help, else Play Again
var over_second: Button      # the other of the two, bare
var help_out: Label          # the wait, inside the card, shown on a tap

## Two drawn bars for Pause (no box, §19f).
func _draw_pause(b: Button) -> void:
	var c := b.size * 0.5
	for dx in [-11.0, 5.0]:
		b.draw_rect(Rect2(c.x + dx, c.y - 14.0, 6.0, 28.0), Color(0.8, 0.95, 1.0))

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
			if not first and not c.has_meta("bd_bare"):
				c.set_meta("bd_bare", true)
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
	return not helped and not running and _g().over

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

## The top half of the well empties and the piece that did not fit falls again.
func _help_continue() -> bool:
	if not _may_continue():
		return false
	_g().revive()
	helped = true
	over_dialog.visible = false
	dragging = false
	running = true
	gravity.wait_time = _step_seconds()
	gravity.start()
	_sfx("powerup")
	_redraw()
	_save_game()
	return true

# ---------- box-count / screenshot hooks (tools/box_steps.json) ----------

func review_play() -> void:
	seed(5)
	home.play_now(_start_level.bind(0))
	for i in 9:
		engine.move([-4, 4, 0, -2, 2, -4, 4, 1, -1][i])
		engine.hard_drop()
	_redraw()

func review_sand() -> void:
	home.play_now(_start_reloaded)
	for i in 7:
		for k in 3:
			sand.move([-1, 1, 0, -1, 1, 1, -1][i])
		sand.hard_drop()
		for k in 400:
			if sand.settling:
				sand.sand_step()
	_redraw()

func review_over() -> void:
	if not running:
		_start()
	_g().over = true
	if mode == "sand":
		_sand_over()
	else:
		_after_lock(0)

func review_over_out() -> void:
	while HomeKit.use_help(home._game_id()):
		pass
	_set_over_buttons()
	_on_over_second()

# ---------- Home screen (home_kit.gd) ----------

const TITLE_FOR_HOME := preload("res://scripts/games/block_drop/block_drop_help.gd").TITLE

func _build_home() -> void:
	home = HomeKit.new({
		# Carousel standard since 2026-12-24 (block_drop_carousel.gd). Was "landing": "bento",
		# "landing_style": MenuStyles (S10 Bento Grid; colours triadic red/yellow/blue).
		"landing": "carousel",
		"landing_style": Carousel,
		"card_look": Callable(Carousel, "card_look"),
		"pause_look": Callable(Carousel, "pause_look"),
		"thread": Callable(Carousel, "thread"),
		"records": true,       # one 🏆 Records screen (leaderboard, achievements, stats)
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"title_font": "res://games/block_drop/title.ttf",
		"title_colors": [Color("e83a3a"), Color("ffd23c"), Color("3a7bff")],
		"landing_colors": [Color("0c0f22"), Color("1a1f40")],
		"menu_color": Color("ffd23c"),
		"landing_art": true,
		"retro": true,
		"help": preload("res://scripts/games/block_drop/block_drop_help.gd"),
		"info": info,
		"play_look": "tiles", "play_color": Color("35c8ff"), "play_colors": [Color("35c8ff"), Color("ffcf3a"), Color("ff4fa0"), Color("8f6bff")],  # STANDARDS §9.8a
		"accent": HomeKit.CYAN,
		"art": "res://games/block_drop/landing_bg.jpg",
		"subtitle": "Fill whole rows to clear them. Tap to rotate, drag to move, flick down to drop.",
		"logo": _draw_home_logo,
		# (until 2026-12-24: "extra": _add_board_picker; the board size is now a row on MODES)
		# 2026-12-13 (owner): no Easy / Normal / Hard choice; one Start, and the game itself goes
		# Easy -> Normal -> Hard as you play (STAGES). Was:
		# {"text": "🙂 Easy", "row": "lvl", "color": HomeKit.LIME, "action": _start_level.bind(0)},
		# {"text": "😐 Normal", "row": "lvl", "color": HomeKit.CYAN, "action": _start_level.bind(1)},
		# {"text": "😈 Hard", "row": "lvl", "color": HomeKit.PINK, "action": _start_level.bind(2)},
		"modes": [
			{"text": "🧱 Classic", "color": HomeKit.LIME, "action": _start_level.bind(0)},
		# 2026-12-12 (owner: Reloaded must be an option on the Landing; since 2026-12-24 on MODES, one tap from
		# the Landing): starts Easy with 3 colours like Classic (2026-12-13).
			{"text": "⏳ Reloaded", "sub": "Blocks turn to sand", "action": _start_reloaded},
			# 2026-12-13 trial (owner: "try both methods and see which is better"): keep or drop after testing.
			{"text": "🎨 Colour Mix", "sub": "Blue and yellow make green", "action": _start_mix},
		],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _start,
		# (until 2026-12-24: "helps": [{"text": "🧹 Clear 3 rows", "how": "Takes away the bottom three rows of the well.", "action": _help_clear}])
		# The one help is a Continue on the result card (money model, owner 2026-12-23), not in the pause menu.
		"daily_helps": true,
		"helps": [{"text": "❤ Continue", "how": "After game over, the top half of the well is emptied and you play on. Once a game, in every mode. Your best score stays as it was before the Continue.", "action": _help_continue, "pause": false}],
		"board_note": "Your best score.",
	})
	add_child(home)

func _on_pause_home() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _draw_home_logo(c: Control) -> void:
	var k := minf(c.size.y / 5.0, 34.0)
	var o := Vector2(c.size.x / 2.0 - k * 2.5, c.size.y / 2.0 - k * 2.5)
	var cells := [[0, 4, 0], [1, 4, 0], [2, 4, 3], [3, 4, 3], [4, 4, 3], [0, 3, 0], [1, 3, 5], [3, 3, 3], [4, 3, 6],
		[1, 2, 5], [4, 2, 6], [1, 1, 5], [2, 1, 2], [2, 0, 2], [3, 1, 2]]
	for cl in cells:
		var r := Rect2(o + Vector2(cl[0], cl[1]) * k, Vector2(k, k)).grow(-2)
		c.draw_rect(r, Color(COLORS[cl[2]], 0.3))
		c.draw_rect(r, COLORS[cl[2]], false, 2.0)
		c.draw_rect(r.grow(2), Color(COLORS[cl[2]], 0.2), false, 3.0)

func _add_board_picker(box: VBoxContainer) -> void:
	box.add_child(home.section("Board"))
	var names: Array = []
	for b in BOARDS:
		names.append(b[0])
	box.add_child(home.choice_row(names, board_size, _pick_board, HomeKit.PURPLE))

func _pick_board(i: int) -> void:
	_pick_mode("board", i)

func _start_level(level: int) -> void:
	_pick_mode("difficulty", level)
	SaveUtil.delete(SAVE_PATH)
	mode = "classic"
	_start()

func _start_reloaded() -> void:
	SaveUtil.delete(SAVE_PATH)
	mode = "sand"
	sand_mix = false
	_start()

func _start_mix() -> void:
	SaveUtil.delete(SAVE_PATH)
	mode = "sand"
	sand_mix = true
	_start()

## Kit: Classic or Skull mode (Options, or the Landing's skull badge). The kit's retro screen
## filter stays on the Classic look, as before.
func _set_skin(name: String) -> void:
	skin = "voodoo" if name == "voodoo" else "classic"
	if home and home.has_method("_set_retro"):
		home._set_retro(skin != "voodoo")
	if board:
		_redraw()

func _save_game() -> void:
	if not running:
		return
	if mode == "sand":
		if not sand.over:
			var sd := sand.to_save()
			sd["mode"] = "sand"
			sd["difficulty"] = difficulty
			sd["board"] = board_size
			sd["helped"] = helped
			SaveUtil.write(SAVE_PATH, sd)
		return
	if engine.over or engine.well.is_empty():
		return
	SaveUtil.write(SAVE_PATH, {"w": engine.w, "h": engine.h, "start_level": engine.start_level, "speed": engine.speed_scale,
		"well": engine.well, "piece": engine.piece, "rot": engine.rot, "pos": [engine.pos.x, engine.pos.y],
		"next": engine.next_piece, "bag": engine.bag, "score": engine.score, "lines": engine.lines, "level": engine.level,
		"difficulty": difficulty, "board": board_size, "helped": helped})

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null:
		return ""
	var tag := ""
	if str(d.get("mode", "")) == "sand":
		tag = (tr("🎨 Colour Mix") if bool(d.get("mix", false)) else tr("⏳ Reloaded")) + "  "
	return tag + tr("Score: %d") % int(d.get("score", 0))

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null:
		_start()
		return
	difficulty = clampi(int(d.get("difficulty", difficulty)), 0, DIFFICULTIES.size() - 1)
	board_size = clampi(int(d.get("board", board_size)), 0, BOARDS.size() - 1)
	if str(d.get("mode", "")) == "sand":
		mode = "sand"
		sand_mix = bool(d.get("mix", false))
		if not sand.from_save(d):
			_start()
			return
		_make_sand_image()
		over_dialog.visible = false
		helped = bool(d.get("helped", false))
		running = true
		stage = 0
		_update_stage(true)
		gravity.wait_time = sand.step_seconds()
		gravity.start()
		_redraw()
		return
	mode = "classic"
	engine.configure(int(d.w), int(d.h), int(d.get("start_level", 1)), float(d.get("speed", 1.0)))
	engine.reset()
	var well: Array = []
	for v in d.get("well", []):
		well.append(int(v))
	if well.size() != engine.w * engine.h:
		_start()
		return
	engine.well = well
	engine.piece = int(d.piece)
	engine.rot = int(d.rot)
	engine.pos = Vector2i(int(d.pos[0]), int(d.pos[1]))
	engine.next_piece = int(d.next)
	engine.bag = []
	for v in d.get("bag", []):
		engine.bag.append(int(v))
	engine.score = int(d.score)
	engine.lines = int(d.lines)
	engine.level = int(d.level)
	engine.over = false
	over_dialog.visible = false
	helped = bool(d.get("helped", false))
	running = true
	stage = 0
	_update_stage(true)
	gravity.wait_time = engine.step_seconds()
	gravity.start()
	_redraw()

func _sfx(sound: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

## The hub's shared music library (Music autoload, apps from v0.33; older
## ones play no music).
func _music(style: String) -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play(style, self, 0, 1.5)

# ---------- helps (STANDARDS §17) ----------

## 🧹 help: the bottom three rows go; everything above drops down.
func _help_clear() -> bool:
	if mode == "sand":
		if not running or sand.over:
			return false
		# Reloaded: the bottom three rows' worth of sand goes; the rest falls.
		var keep := (sand.gh - 3 * Sand.G) * sand.gw
		var fresh := PackedByteArray()
		fresh.resize(3 * Sand.G * sand.gw)
		sand.grains = fresh + sand.grains.slice(0, keep)
		sand.settling = true
		_sfx("powerup")
		board.queue_redraw()
		return true
	if not running or engine.over:
		return false
	var w: int = engine.w
	var h: int = engine.h
	var fresh: Array = []
	fresh.resize(3 * w)
	fresh.fill(0)
	engine.well = fresh + engine.well.slice(0, (h - 3) * w)
	_sfx("powerup")
	board.queue_redraw()
	return true

func _progress_score(d: Dictionary) -> int:
	return int(d.get("best", 0)) + int(d.get("best_sand", 0)) + int(d.get("best_mix", 0))   # 2026-12-24: all three modes (was Classic only)

## The cloud copy replaced the file: read the best score again.
func _on_cloud_progress() -> void:
	var data = SaveUtil.read(BEST_PATH)
	if data != null:
		best = maxi(best, int(data.get("best", 0)))
		best_sand = maxi(best_sand, int(data.get("best_sand", 0)))
		best_mix = maxi(best_mix, int(data.get("best_mix", 0)))
