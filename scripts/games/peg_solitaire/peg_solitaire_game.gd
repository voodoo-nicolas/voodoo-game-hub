extends Control

## Peg Solitaire -- tap a peg, then tap the hole to jump into. Builds its whole
## UI in code; the board is one Control drawn in _draw_board().

## Landing menu style: S10 Bento Grid (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/peg_solitaire/menu_styles.gd")
const PegEngine = preload("res://scripts/games/peg_solitaire/peg_solitaire_engine.gd")
const HomeKit = preload("res://scripts/games/peg_solitaire/home_kit.gd")
const Extras = preload("res://scripts/games/peg_solitaire/game_extras.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it,
## and the game must still run there (without the ? button).
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"

const COLOR_BOARD := Color(0.06, 0.05, 0.14)
const COLOR_HOLE := Color(0.12, 0.16, 0.32)
const COLOR_PEG := Color("ffae2b")
const COLOR_SELECTED := Color("29e6ff")
const COLOR_TARGET := Color(0.16, 0.9, 1.0, 0.45)
const SaveUtil = preload("res://scripts/common/save_util.gd")
const SAVE_PATH := "user://peg_solitaire_save.json"
const SoundLib = preload("res://scripts/games/peg_solitaire/sound_lib.gd")
## Recorded sounds from the shared library (docs/claude/sfx-library.md): a peg jumped off the board; others fall back to Sfx.
const LIB_SOUNDS := {"capture": "impact/wood_light"}

var info = null  # GameInfo; null on apps without it, so guard every use
var help_btn: Button
var helped := false   # a 💡 was used in this puzzle: it sets no records, for anybody
var home  # HomeKit: Home screen + pause menu
var extras  # Extras: subscriber backgrounds, focus pause, wide layout (game_extras.gd)
var engine: PegEngine
var board: Control
var status_label: Label
var rule_label: Label
var undo_box: Control
var solved_counted := false
var counted := false   # this board is in the statistics already: undo + the last jump again counted it twice
var end_dialog: ColorRect
var started := false  # a game is on (not just the one behind Home)
var selected := Vector2i(-1, -1)

func _ready() -> void:
	preload("res://scripts/games/peg_solitaire/peg_solitaire_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = PegEngine.new()
	_build_ui()
	_start_new_game()
	started = false

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	bg = HomeKit.backdrop()
	add_child(bg)
	extras = Extras.new(HomeKit)
	add_child(extras)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 14)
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
	hub_btn.text = "⏸"
	hub_btn.custom_minimum_size = Vector2(76, 64)
	hub_btn.add_theme_font_size_override("font_size", 30)
	hub_btn.pressed.connect(_on_pause_home)
	extras.bare([hub_btn])   # §19f: no boxes
	bar.add_child(hub_btn)
	var title := Label.new()
	title.text = tr("📌 Peg Solitaire")
	title.add_theme_font_size_override("font_size", 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(title)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	help_btn = Button.new()   # 💡 in the bar (it was only in the pause menu)
	help_btn.custom_minimum_size = Vector2(64, 64)
	help_btn.add_theme_font_size_override("font_size", 26)
	help_btn.pressed.connect(func(): home.try_help(_help_jump))
	bar.add_child(help_btn)
	extras.bare([help_btn], HomeKit.GOLD)
	var restart_btn := Button.new()
	restart_btn.text = "↺"
	restart_btn.custom_minimum_size = Vector2(76, 64)
	restart_btn.add_theme_font_size_override("font_size", 30)
	restart_btn.add_theme_font_size_override("font_size", 26)
	restart_btn.pressed.connect(_start_new_game)
	extras.bare([restart_btn])
	bar.add_child(restart_btn)

	status_label = Label.new()
	status_label.add_theme_font_size_override("font_size", 28)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(status_label)

	var hint := Label.new()
	hint.text = tr("Jump a peg over another into an empty hole. Leave just one!")
	hint.add_theme_font_size_override("font_size", 24)
	hint.add_theme_color_override("font_color", Color(0.7, 0.7, 0.78))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	root.add_child(hint)

	board = Control.new()
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.mouse_filter = Control.MOUSE_FILTER_STOP
	board.draw.connect(_draw_board)
	board.gui_input.connect(_on_board_input)
	board.resized.connect(board.queue_redraw)
	root.add_child(board)

	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	var bm := MarginContainer.new()
	bm.add_theme_constant_override("margin_bottom", 40)
	bm.add_child(bottom)
	root.add_child(bm)
	var undo_btn := Button.new()
	undo_btn.text = tr("↶ Undo")
	undo_btn.custom_minimum_size = Vector2(240, 70)
	undo_btn.add_theme_font_size_override("font_size", 28)
	undo_btn.pressed.connect(_on_undo)
	extras.bare([undo_btn])
	bottom.add_child(undo_btn)
	rule_label = hint
	undo_box = bm

	end_dialog = UI.build_dialog(tr("Game Over"), [
		{"text": tr("Play Again"), "action": _start_new_game},
		{"text": tr("↶ Undo"), "action": _on_undo},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	add_child(end_dialog)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(preload("res://scripts/games/peg_solitaire/peg_solitaire_help.gd"))
	_build_home()
	if info:
		add_child(info)
	add_child(SettingsDrawer.new())

func _start_new_game() -> void:
	helped = false
	counted = false
	solved_counted = false
	started = true
	engine.reset()
	selected = Vector2i(-1, -1)
	end_dialog.visible = false
	_refresh()

func _on_undo() -> void:
	engine.undo()
	selected = Vector2i(-1, -1)
	_refresh()

func _refresh() -> void:
	status_label.text = tr("Pegs left: %d") % engine.peg_count()
	board.queue_redraw()

# ---------- board geometry ----------

func _cell_size() -> float:
	return floor(min(board.size.x - 32.0, board.size.y - 16.0) / PegEngine.SIZE)

func _origin() -> Vector2:
	var s := _cell_size() * PegEngine.SIZE
	return Vector2((board.size.x - s) / 2.0, (board.size.y - s) / 2.0)

## Look (STANDARDS §9): "classic" = a wooden board with red pegs (default); "voodoo" = the neon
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
	if board:
		board.queue_redraw()

func _is_classic() -> bool:
	return skin == "classic"

func _draw_board() -> void:
	var cs := _cell_size()
	var o := _origin()
	var full := cs * PegEngine.SIZE
	# the cross-shaped wooden board
	var board_col: Color = HomeKit.CLASSIC.wood_dark if _is_classic() else COLOR_BOARD
	board.draw_rect(Rect2(o + Vector2(cs * 2, 0), Vector2(cs * 3, full)), board_col)
	board.draw_rect(Rect2(o + Vector2(0, cs * 2), Vector2(full, cs * 3)), board_col)
	if not _is_classic():
		HomeKit.glow_polyline(board, PackedVector2Array([o + Vector2(cs * 2, 0), o + Vector2(cs * 5, 0), o + Vector2(cs * 5, cs * 2),
		o + Vector2(full, cs * 2), o + Vector2(full, cs * 5), o + Vector2(cs * 5, cs * 5), o + Vector2(cs * 5, full),
		o + Vector2(cs * 2, full), o + Vector2(cs * 2, cs * 5), o + Vector2(0, cs * 5), o + Vector2(0, cs * 2),
		o + Vector2(cs * 2, cs * 2)]), HomeKit.PURPLE, 2.0, true)
	var targets: Array = engine.targets_from(selected.y, selected.x) if selected.x >= 0 else []
	for r in PegEngine.SIZE:
		for c in PegEngine.SIZE:
			if not PegEngine.is_hole(r, c):
				continue
			var center := o + Vector2(c + 0.5, r + 0.5) * cs
			board.draw_circle(center, cs * 0.22, HomeKit.CLASSIC.wood_frame.darkened(0.4) if _is_classic() else COLOR_HOLE)
			if engine.at(r, c) == PegEngine.PEG:
				var sel: bool = Vector2i(c, r) == selected
				if _is_classic():
					var pc: Color = HomeKit.CLASSIC.yellow if sel else HomeKit.CLASSIC.red_piece
					board.draw_circle(center + Vector2(1, 2), cs * 0.3, Color(0, 0, 0, 0.35))
					board.draw_circle(center, cs * 0.3, pc)
					board.draw_arc(center, cs * 0.3, 0, TAU, 24, pc.darkened(0.4), 2.0, true)
				else:
					var col := COLOR_SELECTED if sel else COLOR_PEG
					HomeKit.glow_circle(board, center, cs * 0.34, col, 2.5, 0.45)
			elif Vector2i(c, r) in targets:
				board.draw_circle(center, cs * 0.3, COLOR_TARGET)

func _on_board_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if end_dialog.visible:
		return
	var cs := _cell_size()
	var p: Vector2 = (event.position - _origin()) / cs
	var cell := Vector2i(floori(p.x), floori(p.y))
	if not PegEngine.is_hole(cell.y, cell.x):
		selected = Vector2i(-1, -1)
		board.queue_redraw()
		return
	if engine.at(cell.y, cell.x) == PegEngine.PEG:
		selected = Vector2i(-1, -1) if cell == selected else cell
	elif selected.x >= 0 and engine.try_move(selected.y, selected.x, cell.y, cell.x):
		_sfx("capture")
		# keep chaining from the landing hole when another jump is possible
		selected = cell if not engine.targets_from(cell.y, cell.x).is_empty() else Vector2i(-1, -1)
		_refresh()
		_check_end()
		return
	board.queue_redraw()

func _check_end() -> void:
	if engine.has_moves():
		return
	SaveUtil.delete(SAVE_PATH)
	var left: int = engine.peg_count()
	var msg: String
	if left == 1 and engine.at(3, 3) == PegEngine.PEG:
		msg = tr("Perfect! One peg, dead centre.")
	elif left == 1:
		msg = tr("Solved! Just one peg left.")
	else:
		msg = tr("No more jumps. %d pegs left.") % left
	if info:
		if not counted:
			info.add("Games played")
		if left == 1:
			if not helped and not solved_counted:   # one rule for everybody: a board with a hint sets no records
				info.add("Games solved")
			info.celebrate("Solved!")
		if left == 1 and engine.at(3, 3) == PegEngine.PEG and not helped and not solved_counted:
			info.add("Perfect games")
		counted = true
		solved_counted = solved_counted or left == 1
		if not helped and info.low("Fewest pegs left", left) and left > 1:
			msg += "\n" + tr("New best!")
	if helped:
		msg += "\n" + tr("Solved with a hint: no records.")
	end_dialog.get_meta("message_label").text = msg
	end_dialog.visible = true

# ---------- Home screen (home_kit.gd) ----------

const TITLE_FOR_HOME := preload("res://scripts/games/peg_solitaire/peg_solitaire_help.gd").TITLE

func _build_home() -> void:
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S10 Bento Grid, own title font + colours.
		"landing": "monument",  # S4 Monument (2026-12-15 audit): was "bento", the same as Mines in the board category; S17 Staircase tried, its plate column looked broken with one row
		"menu_color": Color("ff8a3c"),
		"landing_style": MenuStyles,
		"title_font": "res://games/peg_solitaire/title.ttf",
		"title_colors": [Color("ff8a3c"), Color("3cd9b0"), Color("ffd23f"), Color("9b7bff")],
		"landing_colors": [Color("0c0a18"), Color("2a1e44")],
		"menu_font": true,
		"help": preload("res://scripts/games/peg_solitaire/peg_solitaire_help.gd"),
		"records": true,
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"daily_helps": true,   # one help every 12 h, subscribers 5 a day
		"options": func(body): extras.options(body),
		"info": info,
		"play_look": "marble", "play_color": Color("3cd9b0"),  # STANDARDS §9.8a
		"accent": HomeKit.GOLD,
		"subtitle": "Jump pegs to remove them. End with one in the centre.",
		"logo": _draw_home_logo,
		"modes": [{"text": "▶  New game", "sub": "English board, 32 pegs", "action": _fresh_game}],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": func(): var d = SaveUtil.read(SAVE_PATH); return "" if d == null else tr("Pegs left: %d") % int(d.get("left", 0)),
		"restart": _start_new_game,
		"helps": [{"text": "💡 Hint", "how": "Makes a good jump for you: the one that leaves you the most jumps after it. That board then sets no records.", "action": _help_jump}],
		"board": "Games solved",
		"board_note": "Boards solved down to one peg, without a hint.",
	})
	add_child(home)
	extras.split(board, [status_label, rule_label, undo_box], 0.62)
	extras.setup(self, home, {"id": "peg_solitaire", "in_run": func(): return started and not end_dialog.visible, "hide": [board]})
	extras.tidy(end_dialog)
	home.track_help_button(help_btn, "💡")
	extras.fitted.connect(_on_fit)

func _on_pause_home() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _draw_home_logo(c: Control) -> void:
	var k := minf(c.size.y / 7.4, 26.0)
	var o := Vector2(c.size.x / 2.0 - k * 3.5, c.size.y / 2.0 - k * 3.5)
	for r in 7:
		for col in 7:
			if not PegEngine.is_hole(r, col):
				continue
			var p := o + Vector2(col + 0.5, r + 0.5) * k
			if (r * 7 + col) % 3 == 0 and not (r == 3 and col == 3):
				HomeKit.glow_circle(c, p, k * 0.32, COLOR_PEG, 1.5, 0.5)
			else:
				c.draw_arc(p, k * 0.18, 0, TAU, 16, Color(HomeKit.BLUE, 0.6), 1.5)

func _fresh_game() -> void:
	SaveUtil.delete(SAVE_PATH)
	_start_new_game()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

func _save_game() -> void:
	if not started or end_dialog.visible or not engine.has_moves():
		return
	SaveUtil.write(SAVE_PATH, {"grid": engine.grid, "left": engine.peg_count(), "helped": helped, "counted": counted, "solved": solved_counted})

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null:
		_start_new_game()
		return
	_start_new_game()
	var g: Array = []
	for v in d.grid:
		g.append(int(v))
	if g.size() == PegEngine.SIZE * PegEngine.SIZE:
		engine.grid = g
		engine.history = []
		helped = bool(d.get("helped", false))
		counted = bool(d.get("counted", false))
		solved_counted = bool(d.get("solved", false))
	_refresh()

func _sfx(sound: String) -> void:
	if LIB_SOUNDS.has(sound):
		SoundLib.play(self, LIB_SOUNDS[sound], -4.0)
		return
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

# ---------- helps (STANDARDS §17) ----------

## 💡 help: makes the jump that leaves the most jumps open afterwards.
func _help_jump() -> bool:
	if end_dialog.visible or not engine.has_moves():
		return false
	var best: Array = []
	var best_n := -1
	for r in PegEngine.SIZE:
		for c in PegEngine.SIZE:
			if not PegEngine.is_hole(r, c) or engine.at(r, c) != PegEngine.PEG:
				continue
			for t in engine.targets_from(r, c):
				if not engine.try_move(r, c, t.y, t.x):
					continue
				var n := _jumps_open()
				engine.undo()
				if n > best_n or (n == best_n and randf() < 0.5):
					best_n = n
					best = [r, c, t.y, t.x]
	if best.is_empty():
		return false
	engine.try_move(best[0], best[1], best[2], best[3])
	helped = true
	_sfx("capture")
	selected = Vector2i(-1, -1)
	_refresh()
	_check_end()
	return true

func _jumps_open() -> int:
	var n := 0
	for r in PegEngine.SIZE:
		for c in PegEngine.SIZE:
			if PegEngine.is_hole(r, c) and engine.at(r, c) == PegEngine.PEG:
				n += engine.targets_from(r, c).size()
	return n

## Sizes for this window (game_extras.gd).
func _on_fit(wide: bool, low: bool) -> void:
	rule_label.visible = not low
	board.queue_redraw()

# ---------- box-count hooks (tools/box_steps.json) ----------

func review_records() -> void:
	home.show_records()

func review_options() -> void:
	home._show_options()

func review_play() -> void:
	home.play_now(_fresh_game)

func review_pause() -> void:
	home.pause()

func review_result() -> void:
	_fresh_game()
	_solve_all()

## Tests: the whole solution at once.
func _solve_all() -> void:
	for i in engine.grid.size():
		if engine.grid[i] == PegEngine.PEG:
			engine.grid[i] = PegEngine.EMPTY
	engine.grid[3 * PegEngine.SIZE + 1] = PegEngine.PEG
	engine.grid[3 * PegEngine.SIZE + 2] = PegEngine.PEG
	engine.try_move(3, 1, 3, 3)
	_refresh()
	_check_end()
