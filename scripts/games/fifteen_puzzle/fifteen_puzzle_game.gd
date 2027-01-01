extends Control

## Sliding 15-puzzle: put 1-15 back in order. Tap a tile in line with the gap
## to slide it (and everything between) into the gap.

## Landing menu style: S8 Diagonal Split (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/fifteen_puzzle/menu_styles.gd")
const FifteenPuzzleEngine = preload("res://scripts/games/fifteen_puzzle/fifteen_puzzle_engine.gd")
const HomeKit = preload("res://scripts/games/fifteen_puzzle/home_kit.gd")
const Extras = preload("res://scripts/games/fifteen_puzzle/game_extras.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const SoundLib = preload("res://scripts/games/fifteen_puzzle/sound_lib.gd")
# Recorded sounds from the shared library (2026-12-15 audit); the rest stay on the Sfx autoload.
const LIB_SOUNDS := {"slide": "impact/wood_light"}
const UI = preload("res://scripts/common/ui.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it,
## and the game must still run there (without the ? button).
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"

const SAVE_PATH := "user://fifteen_puzzle_save.json"
const BEST_PATH := "user://fifteen_puzzle_best.json"
const COLOR_BG := Color("070a14")
const COLOR_TILE := Color("3a8cff")
const COLOR_TILE_HOME := Color("7dff3a")  # already in its solved spot
const COLOR_GAP := Color(0.04, 0.05, 0.1)

var info = null  # GameInfo; null on apps without it, so guard every use
var help_btn: Button
var helped := false   # a 💡 was used in this puzzle: it sets no records, for anybody
var home  # HomeKit: Home screen + pause menu
var extras  # Extras: subscriber backgrounds, focus pause, wide layout (game_extras.gd)
var engine
var elapsed: float = 0.0
var timer_running: bool = false
var game_active: bool = false
var best: Dictionary = {}

var buttons: Array = []
var moves_label: Label
var grid_box: GridContainer
var time_label: Label
var best_label: Label
var win_dialog: Control
var win_label: Label

func _ready() -> void:
	preload("res://scripts/games/fifteen_puzzle/fifteen_puzzle_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = FifteenPuzzleEngine.new()
	var data = SaveUtil.read(BEST_PATH)
	best = data if data != null else {}
	_build_ui()
	engine.reset()  # a board behind the Home screen; Home offers Resume / New
	_render()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

func _process(delta: float) -> void:
	if timer_running:
		elapsed += delta
		time_label.text = "⏱ %s" % _format_time(elapsed)

func _format_time(s: float) -> String:
	var total := int(s)
	return "%02d:%02d" % [int(total / 60), total % 60]

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	bg = HomeKit.backdrop()
	add_child(bg)
	extras = Extras.new(HomeKit)
	add_child(extras)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 20)
	add_child(root)

	var top_margin := MarginContainer.new()
	top_margin.add_theme_constant_override("margin_top", 20)
	top_margin.add_theme_constant_override("margin_left", 16)
	top_margin.add_theme_constant_override("margin_right", 16)
	root.add_child(top_margin)
	var bar := HBoxContainer.new()
	top_margin.add_child(bar)
	var hub_btn := Button.new()
	hub_btn.text = "⏸"
	hub_btn.custom_minimum_size = Vector2(76, 64)
	hub_btn.add_theme_font_size_override("font_size", 30)
	hub_btn.pressed.connect(_on_pause_home)
	extras.bare([hub_btn])   # §19f: no boxes
	bar.add_child(hub_btn)
	var title := Label.new()
	title.text = tr("🔲 15-Puzzle")
	title.add_theme_font_size_override("font_size", 34)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(title)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	help_btn = Button.new()   # 💡 in the bar (it was only in the pause menu)
	help_btn.custom_minimum_size = Vector2(64, 64)
	help_btn.add_theme_font_size_override("font_size", 26)
	help_btn.pressed.connect(func(): home.try_help(_help_slide))
	bar.add_child(help_btn)
	extras.bare([help_btn], HomeKit.GOLD)
	var new_btn := Button.new()
	new_btn.text = tr("Shuffle")
	new_btn.add_theme_font_size_override("font_size", 26)
	new_btn.pressed.connect(_new_game)
	extras.bare([new_btn])
	bar.add_child(new_btn)

	var stats := HBoxContainer.new()
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	stats.add_theme_constant_override("separation", 50)
	root.add_child(stats)
	moves_label = Label.new()
	moves_label.add_theme_font_size_override("font_size", 30)
	stats.add_child(moves_label)
	time_label = Label.new()
	time_label.add_theme_font_size_override("font_size", 30)
	stats.add_child(time_label)

	best_label = Label.new()
	best_label.add_theme_font_size_override("font_size", 24)
	best_label.add_theme_color_override("font_color", Color(0.7, 0.72, 0.78))
	best_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(best_label)

	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(center)
	var grid := GridContainer.new()
	grid.columns = FifteenPuzzleEngine.SIZE
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	center.add_child(grid)
	grid.set_meta("game_pieces", true)
	grid_box = grid
	var width: float = get_viewport_rect().size.x - 60.0
	var tile_size: float = floor((width - 30) / FifteenPuzzleEngine.SIZE)
	# [2026-12-15 audit] fit the height too: on a PC window (~1540 x 720) the width-sized
	# board ran off the bottom (docs/audit/LESSONS.md, STANDARDS §8). Leave ~320 for the
	# top bar, the moves line, the helps and the bottom spacer.
	var height_tile: float = floor((get_viewport_rect().size.y - 320.0 - 30) / FifteenPuzzleEngine.SIZE)
	tile_size = maxf(48.0, minf(tile_size, height_tile))
	for i in range(FifteenPuzzleEngine.SIZE * FifteenPuzzleEngine.SIZE):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(tile_size, tile_size)
		btn.add_theme_font_size_override("font_size", int(tile_size * 0.45))
		btn.focus_mode = Control.FOCUS_NONE
		btn.set_meta("sfx", "")  # a move plays "slide"
		btn.pressed.connect(_on_tile_pressed.bind(i))
		grid.add_child(btn)
		buttons.append(btn)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 60)
	root.add_child(spacer)

	win_dialog = UI.build_dialog(tr("Solved!"), [
		{"text": tr("Play Again"), "action": _new_game},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	win_label = win_dialog.get_meta("message_label")
	add_child(win_dialog)

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(preload("res://scripts/games/fifteen_puzzle/fifteen_puzzle_help.gd"))
	_build_home()
	if info:
		add_child(info)
		if best.has("moves"):
			info.low("Fewest moves", int(best.moves))
			info.low("Best time", float(best.time))
	add_child(SettingsDrawer.new())

func _new_game() -> void:
	helped = false
	engine.reset()
	elapsed = 0.0
	timer_running = false
	game_active = true
	time_label.text = "⏱ 00:00"
	win_dialog.visible = false
	SaveUtil.delete(SAVE_PATH)
	_render()

func _on_tile_pressed(i: int) -> void:
	if not game_active or not engine.tap(i):
		return
	timer_running = true
	_sfx("slide")
	_render()
	if engine.is_solved():
		_win()

func _win() -> void:
	game_active = false
	timer_running = false
	SaveUtil.delete(SAVE_PATH)
	var record := ""
	if not helped and (not best.has("moves") or engine.moves < int(best.moves)):
		best["moves"] = engine.moves
		record += tr("\nFewest moves yet!")
	if not helped and (not best.has("time") or elapsed < float(best.time)):
		best["time"] = elapsed
		record += tr("\nFastest time yet!")
	SaveUtil.write(BEST_PATH, best)
	if info:
		info.celebrate("Solved!")
		if not helped:   # one rule for everybody: a puzzle solved with a hint sets no records
			info.add("Puzzles solved")
			info.low("Fewest moves", engine.moves)
			info.low("Best time", elapsed)
	if helped:
		record = "\n" + tr("Solved with a hint: no records.")
	win_label.text = tr("%d moves in %s%s") % [engine.moves, _format_time(elapsed), record]
	_render()
	create_tween().tween_callback(func(): win_dialog.visible = not game_active).set_delay(0.5)

## Look (STANDARDS §9): "classic" = wooden tiles (default); "voodoo" = the neon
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
	if not buttons.is_empty():
		_render()

func _is_classic() -> bool:
	return skin == "classic"

func _render() -> void:
	for i in range(buttons.size()):
		var btn: Button = buttons[i]
		var n: int = engine.tiles[i]
		btn.text = str(n) if n != 0 else ""
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(12)
		var text_col := Color(1, 1, 1)
		if _is_classic():
			text_col = HomeKit.CLASSIC.ink
			if n == 0:
				sb.bg_color = HomeKit.CLASSIC.wood_frame.darkened(0.35)
			else:
				sb.bg_color = HomeKit.CLASSIC.wood_light if n != i + 1 else Color("cfe3b4")
				sb.border_color = HomeKit.CLASSIC.wood_dark
				sb.set_border_width_all(3)
				sb.shadow_color = Color(0, 0, 0, 0.35)
				sb.shadow_size = 3
				sb.shadow_offset = Vector2(1, 2)
		elif n == 0:
			sb.bg_color = COLOR_GAP
		else:
			# neon tile: dark glass, glowing rim (green once it's home)
			var col: Color = COLOR_TILE_HOME if n == i + 1 else COLOR_TILE
			sb = HomeKit.neon_box(col, "normal")
			sb.bg_color = Color(col, 0.2)
			sb.set_border_width_all(3)
			sb.set_corner_radius_all(12)
		for state in ["normal", "hover", "pressed", "focus", "disabled"]:
			btn.add_theme_stylebox_override(state, sb)
		for cn in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
			btn.add_theme_color_override(cn, text_col)
	moves_label.text = tr("Moves: %d") % engine.moves
	if best.has("moves"):
		best_label.text = tr("Best: %d moves · %s") % [int(best.moves), _format_time(float(best.time))]
	else:
		best_label.text = tr("Tiles turn green when they're in the right spot")

func _save_game() -> void:
	if not game_active:
		return
	SaveUtil.write(SAVE_PATH, {"tiles": engine.tiles, "moves": engine.moves, "elapsed": elapsed, "helped": helped})

func _load_saved_game() -> bool:
	var data = SaveUtil.read(SAVE_PATH)
	if data == null or typeof(data.get("tiles")) != TYPE_ARRAY or data.tiles.size() != 16:
		return false
	engine.tiles = []
	for v in data.tiles:
		engine.tiles.append(int(v))
	engine.moves = int(data.get("moves", 0))
	elapsed = float(data.get("elapsed", 0.0))
	helped = bool(data.get("helped", false))
	game_active = true
	time_label.text = "⏱ %s" % _format_time(elapsed)
	_render()
	return true

# ---------- Home screen (home_kit.gd) ----------

const TITLE_FOR_HOME := preload("res://scripts/games/fifteen_puzzle/fifteen_puzzle_help.gd").TITLE

func _build_home() -> void:
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S8 Diagonal Split, own title font + colours.
		"landing": "crest",  # S12 Filigree Crest (2026-12-15 audit): was "split", the same as Reversi in the board category; S16 Brass tried, its plate stood empty round one row in portrait
		"landing_style": MenuStyles,
		"title_font": "res://games/fifteen_puzzle/title.ttf",
		"title_colors": [Color("3cb4ff"), Color("ffffff"), Color("ffcf3c")],
		"landing_colors": [Color("040a14"), Color("10284a")],
		"help": preload("res://scripts/games/fifteen_puzzle/fifteen_puzzle_help.gd"),
		"records": true,
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"daily_helps": true,   # one help every 12 h, subscribers 5 a day
		"options": func(body): extras.options(body),
		"info": info,
		"play_look": "tiles", "play_color": Color("ffb347"),  # STANDARDS §9.8a
		"accent": HomeKit.BLUE,
		"subtitle": "Slide the tiles back into order, 1 to 15.",
		"logo": _draw_home_logo,
		"modes": [{"text": "▶  New puzzle", "sub": "4 × 4", "action": _new_game}],
		"save_path": SAVE_PATH,
		"resume": _resume_saved,
		"resume_text": func(): return tr("Moves: %d") % int((SaveUtil.read(SAVE_PATH) if SaveUtil.read(SAVE_PATH) else {}).get("moves", 0)),
		"restart": _new_game,
		"helps": [{"text": "💡 Hint", "how": "Slides the tile that best moves the puzzle toward solved (it looks six slides ahead). That puzzle then sets no records.", "action": _help_slide}],
		"board": "Puzzles solved",
		"board_note": "Puzzles solved without a hint, all time.",
	})
	add_child(home)
	extras.setup(self, home, {"id": "fifteen_puzzle", "in_run": func(): return game_active, "hide": [grid_box]})
	extras.tidy(win_dialog)
	home.track_help_button(help_btn, "💡")
	extras.fitted.connect(_on_fit)

func _on_pause_home() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _draw_home_logo(c: Control) -> void:
	var k := minf(c.size.y / 3.2, 52.0)
	var o := Vector2(c.size.x / 2.0 - k * 1.5, c.size.y / 2.0 - k * 1.5)
	var nums := ["1", "2", "3", "5", "", "6", "4", "7", "8"]
	for i in 9:
		if nums[i] == "":
			continue
		var r := Rect2(o + Vector2(i % 3, int(i / 3)) * k, Vector2(k, k)).grow(-3)
		var home_spot: bool = nums[i] in ["1", "2", "3"]
		HomeKit.glow_rect(c, r, COLOR_TILE_HOME if home_spot else COLOR_TILE, 2.0, 0.2)
		HomeKit.glow_text(c, r.get_center(), nums[i], int(k * 0.5), Color.WHITE)

func _resume_saved() -> void:
	if not _load_saved_game():
		_new_game()

func _sfx(sound: String) -> void:
	if LIB_SOUNDS.has(sound):
		SoundLib.play(self, LIB_SOUNDS[sound], -4.0)
		return
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

# ---------- helps (STANDARDS §17) ----------

## 💡 help: slides the tile whose six-slide look-ahead brings the tiles
## closest to home (sum of each tile's distance from its square).
func _help_slide() -> bool:
	if not game_active or engine.is_solved():
		return false
	var t: Array = engine.tiles.duplicate()
	var gap: int = t.find(0)
	var best_i := -1
	var best_d := 1 << 30
	for n in engine._neighbors(gap):
		_swap(t, gap, n)
		var d: int = _look(t, n, gap, 5)
		_swap(t, gap, n)
		if d < best_d or (d == best_d and randf() < 0.5):
			best_d = d
			best_i = n
	if best_i < 0:
		return false
	helped = true
	_on_tile_pressed(best_i)
	return true

func _swap(t: Array, a: int, b: int) -> void:
	var v = t[a]
	t[a] = t[b]
	t[b] = v

## Lowest distance reachable in `depth` more slides (the gap is at `gap`,
## it just came from `back`).
func _look(t: Array, gap: int, back: int, depth: int) -> int:
	var here := _distance(t)
	if depth == 0 or here == 0:
		return here * 10 + (5 - depth)
	var best := here * 10 + (5 - depth)
	for n in engine._neighbors(gap):
		if n == back:
			continue
		_swap(t, gap, n)
		best = mini(best, _look(t, n, gap, depth - 1))
		_swap(t, gap, n)
	return best

func _distance(t: Array) -> int:
	var s: int = engine.SIZE
	var d := 0
	for i in t.size():
		var v: int = t[i]
		if v != 0:
			d += absi(i / s - (v - 1) / s) + absi(i % s - (v - 1) % s)
	return d

## Sizes for this window (game_extras.gd).
func _on_fit(wide: bool, low: bool) -> void:
	var side := minf(size.x - 60.0, size.y - (250.0 if low else 320.0))
	var t := maxf(32.0, floorf((side - 30.0) / 4.0))
	for b in buttons:
		b.add_theme_font_size_override("font_size", int(t * 0.45))
		b.custom_minimum_size = Vector2(t, t)
	grid_box.get_parent().get_parent().add_theme_constant_override("separation", 6 if low else 20)

# ---------- box-count hooks (tools/box_steps.json) ----------

func review_records() -> void:
	home.show_records()

func review_options() -> void:
	home._show_options()

func review_play() -> void:
	home.play_now(_new_game)

func review_pause() -> void:
	home.pause()

func review_result() -> void:
	_new_game()
	_solve_all()

## Tests: the whole solution at once.
func _solve_all() -> void:
	engine.tiles = range(1, 16) + [0]
	_win()
