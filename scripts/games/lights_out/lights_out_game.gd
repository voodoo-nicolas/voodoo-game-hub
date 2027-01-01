extends Control

## Landing menu style: S7 Diegetic Cinema (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/lights_out/menu_styles.gd")
const LightsOutEngine = preload("res://scripts/games/lights_out/lights_out_engine.gd")
const HomeKit = preload("res://scripts/games/lights_out/home_kit.gd")
const Extras = preload("res://scripts/games/lights_out/game_extras.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it,
## and the game must still run there (without the ? button).
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const SaveUtil = preload("res://scripts/common/save_util.gd")
const SAVE_PATH := "user://lights_out_save.json"
const SoundLib = preload("res://scripts/games/lights_out/sound_lib.gd")
## Recorded sounds from the shared library (docs/claude/sfx-library.md): a light switch clicked; others fall back to Sfx.
const LIB_SOUNDS := {"toggle": "ui/click"}

const COLOR_ON := HomeKit.GOLD
const COLOR_OFF := HomeKit.BLUE

var info = null  # GameInfo; null on apps without it, so guard every use
var help_btn: Button
var helped := false   # a 💡 was used in this puzzle: it sets no records, for anybody
var home  # HomeKit: Home screen + pause menu
var extras  # Extras: subscriber backgrounds, focus pause, wide layout (game_extras.gd)
var engine
var cells: Array = []
var moves_label: Label
var grid_box: GridContainer
var started := false   # a puzzle is on (not just the one behind the Landing)
var win_dialog: Control
var win_label: Label

func _ready() -> void:
	preload("res://scripts/games/lights_out/lights_out_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = LightsOutEngine.new()
	_build_ui()
	_start_new_game()
	started = false   # leaving the Landing used to save a puzzle nobody had started

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	theme = HomeKit.neon_theme()
	bg = HomeKit.backdrop()
	add_child(bg)
	extras = Extras.new(HomeKit)
	add_child(extras)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 16)
	add_child(root)

	var top_margin := MarginContainer.new()
	top_margin.add_theme_constant_override("margin_top", 20)
	top_margin.add_theme_constant_override("margin_left", 16)
	top_margin.add_theme_constant_override("margin_right", 16)
	root.add_child(top_margin)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 10)
	top_margin.add_child(top_bar)

	var hub_btn := Button.new()
	hub_btn.text = "⏸"
	hub_btn.custom_minimum_size = Vector2(76, 64)
	hub_btn.add_theme_font_size_override("font_size", 30)
	hub_btn.pressed.connect(_on_pause_home)
	extras.bare([hub_btn])   # §19f: no boxes
	top_bar.add_child(hub_btn)

	var title := Label.new()
	title.text = tr("💡 Light Flip")
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", HomeKit.GOLD.lerp(Color.WHITE, 0.7))
	title.add_theme_color_override("font_outline_color", Color(HomeKit.GOLD, 0.5))
	title.add_theme_constant_override("outline_size", 8)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_bar.add_child(title)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	help_btn = Button.new()   # 💡 in the bar (it was only in the pause menu)
	help_btn.custom_minimum_size = Vector2(64, 64)
	help_btn.add_theme_font_size_override("font_size", 26)
	help_btn.pressed.connect(func(): home.try_help(_help_press))
	top_bar.add_child(help_btn)
	extras.bare([help_btn], HomeKit.GOLD)

	var restart_btn := Button.new()
	restart_btn.text = "↺"
	restart_btn.custom_minimum_size = Vector2(76, 64)
	restart_btn.add_theme_font_size_override("font_size", 30)
	restart_btn.pressed.connect(_start_new_game)
	extras.bare([restart_btn])
	top_bar.add_child(restart_btn)

	moves_label = Label.new()
	moves_label.add_theme_font_size_override("font_size", 24)
	moves_label.add_theme_color_override("font_color", Color(0.9, 0.9, 0.9))
	moves_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(moves_label)

	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(center)

	var viewport_width: float = get_viewport_rect().size.x
	var outer_margin := 24.0
	var separation := 6
	var size := LightsOutEngine.SIZE
	var cell_size: float = floor((viewport_width - outer_margin * 2.0 - separation * (size - 1)) / size)
	# [2026-12-15 audit] fit the height too: on a PC window (~1540 x 720) the width-sized
	# grid ran off the bottom of the screen (docs/audit/LESSONS.md). Leave ~300 for the
	# title bar, move count and the helps row.
	var height_cell: float = floor((get_viewport_rect().size.y - 300.0 - separation * (size - 1)) / size)
	cell_size = maxf(32.0, minf(cell_size, height_cell))

	var grid := GridContainer.new()
	grid.columns = size
	grid.add_theme_constant_override("h_separation", separation)
	grid.add_theme_constant_override("v_separation", separation)
	center.add_child(grid)
	grid.set_meta("game_pieces", true)
	grid_box = grid

	for r in range(size):
		var row: Array = []
		for c in range(size):
			var cell := Button.new()
			cell.custom_minimum_size = Vector2(cell_size, cell_size)
			cell.flat = false
			cell.focus_mode = Control.FOCUS_NONE
			cell.set_meta("sfx", "")  # the game plays its own recorded click (_on_cell_pressed)
			cell.pressed.connect(_on_cell_pressed.bind(r, c))
			grid.add_child(cell)
			row.append(cell)
		cells.append(row)

	_build_win_dialog()
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(preload("res://scripts/games/lights_out/lights_out_help.gd"))
	_build_home()
	if info:
		add_child(info)
	add_child(SettingsDrawer.new())

func _build_win_dialog() -> void:
	win_dialog = ColorRect.new()
	win_dialog.color = Color(0, 0, 0, 0.75)
	win_dialog.set_anchors_preset(Control.PRESET_FULL_RECT)
	win_dialog.visible = false
	add_child(win_dialog)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	win_dialog.add_child(center)

	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.14, 0.18)
	sb.corner_radius_top_left = 16
	sb.corner_radius_top_right = 16
	sb.corner_radius_bottom_left = 16
	sb.corner_radius_bottom_right = 16
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 24
	sb.content_margin_bottom = 24
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)

	win_label = Label.new()
	win_label.add_theme_font_size_override("font_size", 31)
	win_label.add_theme_color_override("font_color", Color(1, 0.84, 0.04))
	win_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(win_label)

	var again_btn := Button.new()
	again_btn.text = tr("Play Again")
	again_btn.custom_minimum_size = Vector2(200, 48)
	again_btn.pressed.connect(func():
		win_dialog.visible = false
		_start_new_game()
	)
	box.add_child(again_btn)

	var menu_btn := Button.new()
	menu_btn.text = tr("🏠 %s Home") % tr(TITLE_FOR_HOME)
	menu_btn.custom_minimum_size = Vector2(320, 64)
	menu_btn.pressed.connect(_go_home)
	box.add_child(menu_btn)

# ---------- game flow ----------

func _start_new_game() -> void:
	helped = false
	started = true
	engine.reset()
	win_dialog.visible = false
	_render()

func _on_cell_pressed(r: int, c: int) -> void:
	if win_dialog.visible:
		return
	engine.press(r, c)
	_render()
	_sfx("toggle")
	if engine.is_solved():
		SaveUtil.delete(SAVE_PATH)
		win_label.text = tr("Solved in %d moves!") % engine.moves
		if info:
			if not helped:   # one rule for everybody: a puzzle solved with a hint sets no records
				info.add("Puzzles solved")
			info.celebrate("Solved!")
			if not helped and info.low("Fewest moves", engine.moves):
				win_label.text += "\n" + tr("New best!")
		if helped:
			win_label.text += "\n" + tr("Solved with a hint: no records.")
		win_dialog.visible = true

## Look (STANDARDS §9): "classic" = warm yellow bulbs on grey (default); "voodoo" = the neon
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
	if not cells.is_empty():
		_render()

func _is_classic() -> bool:
	return skin == "classic"

func _render() -> void:
	for r in range(LightsOutEngine.SIZE):
		for c in range(LightsOutEngine.SIZE):
			var on: bool = engine.grid[r][c]
			var sb := HomeKit.neon_box(COLOR_ON if on else COLOR_OFF, "pressed" if on else "normal")
			sb.bg_color = Color(COLOR_ON, 0.55) if on else Color(COLOR_OFF, 0.06)
			sb.shadow_size = 14 if on else 4
			if _is_classic():
				sb = StyleBoxFlat.new()
				sb.bg_color = Color("f6c90e") if on else Color("4a4f5a")
				sb.border_color = Color("fff3a8") if on else Color("2b2f38")
				sb.set_border_width_all(3)
				sb.set_corner_radius_all(14)
				sb.shadow_color = Color(0, 0, 0, 0.35)
				sb.shadow_size = 3
				sb.shadow_offset = Vector2(1, 2)
			for state in ["normal", "hover", "pressed", "focus", "disabled"]:
				cells[r][c].add_theme_stylebox_override(state, sb)
	moves_label.text = tr("Moves: %d") % engine.moves

# ---------- Home screen (home_kit.gd) ----------

const TITLE_FOR_HOME := preload("res://scripts/games/lights_out/lights_out_help.gd").TITLE

func _build_home() -> void:
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S7 Diegetic Cinema, own title font + colours.
		"landing": "cinema",
		"landing_style": MenuStyles,
		"title_font": "res://games/lights_out/title.ttf",
		"title_colors": [Color("ffe34f"), Color("4fe9ff"), Color("ff4fd8")],
		"landing_colors": [Color("020208"), Color("0c0c24")],
		"help": preload("res://scripts/games/lights_out/lights_out_help.gd"),
		"records": true,
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"daily_helps": true,   # one help every 12 h, subscribers 5 a day
		"options": func(body): extras.options(body),
		"info": info,
		"play_look": "lamps", "play_color": Color("ffb42e"),  # STANDARDS §9.8a
		"accent": HomeKit.GOLD,
		"subtitle": "Tap to flip a light and its neighbours. Turn them all off.",
		"logo": _draw_home_logo,
		"modes": [{"text": "▶  New puzzle", "sub": "5 × 5 lights", "action": _new_puzzle}],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": func(): return tr("Moves: %d") % int(SaveUtil.read(SAVE_PATH).get("moves", 0)) if SaveUtil.read(SAVE_PATH) else "",
		"restart": _start_new_game,
		"helps": [{"text": "💡 Hint", "how": "Presses one light that is part of the shortest way out. That puzzle then sets no records.", "action": _help_press}],
		"board": "Puzzles solved",
		"board_note": "Puzzles solved without a hint, all time.",
	})
	add_child(home)
	extras.setup(self, home, {"id": "lights_out", "in_run": func(): return started and not win_dialog.visible, "hide": [grid_box]})
	extras.tidy(win_dialog)
	home.track_help_button(help_btn, "💡")
	extras.fitted.connect(_on_fit)

func _on_pause_home() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _draw_home_logo(c: Control) -> void:
	var n := 3
	var k := minf(c.size.y / (n + 0.4), 52.0)
	var o := Vector2((c.size.x - k * n) / 2.0, (c.size.y - k * n) / 2.0)
	var lit := [1, 3, 4, 5, 7]  # a plus sign: what one tap flips
	for i in 9:
		var r := Rect2(o + Vector2(i % 3, int(i / 3)) * k + Vector2(5, 5), Vector2(k - 10, k - 10))
		if lit.has(i):
			HomeKit.glow_rect(c, r, COLOR_ON, 2.5, 0.45)
		else:
			HomeKit.glow_rect(c, r, HomeKit.BLUE, 1.5, 0.05)

## From Home: a fresh puzzle replaces any saved one.
func _new_puzzle() -> void:
	SaveUtil.delete(SAVE_PATH)
	_start_new_game()

func _save_game() -> void:
	if not started or engine.is_solved() or win_dialog.visible:
		return
	SaveUtil.write(SAVE_PATH, {"grid": engine.grid, "moves": engine.moves, "helped": helped})

func _load_saved_game() -> void:
	var data = SaveUtil.read(SAVE_PATH)
	if data == null:
		_start_new_game()
		return
	var grid: Array = []
	for row in data.get("grid", []):
		var r: Array = []
		for v in row:
			r.append(bool(v))
		grid.append(r)
	if grid.size() != LightsOutEngine.SIZE:
		_start_new_game()
		return
	engine.grid = grid
	engine.moves = int(data.get("moves", 0))
	helped = bool(data.get("helped", false))
	win_dialog.visible = false
	started = true
	_render()

func _sfx(sound: String) -> void:
	if LIB_SOUNDS.has(sound):
		SoundLib.play(self, LIB_SOUNDS[sound], -4.0)
		return
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

# ---------- helps (STANDARDS §17) ----------

## 💡 help: presses one light from the shortest solution (first row tried every
## way, then each light chased down by the row under it).
func _help_press() -> bool:
	if win_dialog.visible or engine.is_solved():
		return false
	var n: int = engine.SIZE
	var best: Array = []
	for mask in 1 << n:
		var g: Array = []
		for row in engine.grid:
			g.append(row.duplicate())
		var presses: Array = []
		for r in n:
			for c in n:
				var press: bool = ((mask >> c) & 1) == 1 if r == 0 else g[r - 1][c]
				if press:
					presses.append(Vector2i(r, c))
					for d in [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
						var rr: int = r + d.x
						var cc: int = c + d.y
						if rr >= 0 and rr < n and cc >= 0 and cc < n:
							g[rr][cc] = not g[rr][cc]
		var clear := true
		for v in g[n - 1]:
			clear = clear and not v
		if clear and (best.is_empty() or presses.size() < best.size()):
			best = presses
	if best.is_empty():
		return false
	helped = true
	var p: Vector2i = best.pick_random()
	_on_cell_pressed(p.x, p.y)
	return true

## Sizes for this window (game_extras.gd).
func _on_fit(wide: bool, low: bool) -> void:
	var side := minf(size.x - 48.0, size.y - (170.0 if low else 240.0))
	var t := maxf(32.0, floorf((side - 6.0 * 4.0) / 5.0))
	for b in grid_box.get_children():
		b.custom_minimum_size = Vector2(t, t)

# ---------- box-count hooks (tools/box_steps.json) ----------

func review_records() -> void:
	home.show_records()

func review_options() -> void:
	home._show_options()

func review_play() -> void:
	home.play_now(_new_puzzle)

func review_pause() -> void:
	home.pause()

func review_result() -> void:
	_new_puzzle()
	_solve_all()

## Tests: the whole solution at once.
func _solve_all() -> void:
	for r in engine.SIZE:
		for c in engine.SIZE:
			engine.grid[r][c] = false
	engine.press(0, 0)
	_on_cell_pressed(0, 0)
