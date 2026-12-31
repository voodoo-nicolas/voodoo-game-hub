extends Control

## Block Collapse: tap a group of matching blocks to clear it. The first
## tap shows the group and what it's worth; tap again to clear.

## Landing menu style: S6 Stone Slabs (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/same_game/menu_styles.gd")
const SgEngine = preload("res://scripts/games/same_game/same_game_engine.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
## Home screen + pause menu + neon look (CLAUDE.md "Home screen kit").
const HomeKit = preload("res://scripts/games/same_game/home_kit.gd")
const Extras = preload("res://scripts/games/same_game/game_extras.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it.
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/same_game/same_game_help.gd")
const TITLE_FOR_HOME := HELP.TITLE
const SAVE_PATH := "user://same_game_save.json"
const SoundLib = preload("res://scripts/games/same_game/sound_lib.gd")
## Recorded sounds from the shared library (docs/claude/sfx-library.md); others fall back to Sfx.
const LIB_SOUNDS := {"toggle": "ui/select", "invalid": "ui/wrong", "merge": "impact/glass_light",
	"explode": "impact/glass_heavy", "back": "ui/click", "clear": "reward/accomplished"}

const LEVELS := ["Easy", "Normal", "Hard"]
const DIMS := [[8, 10, 3], [10, 12, 4], [12, 15, 5]]
const PALETTE := [Color("29e6ff"), Color("ff2bd6"), Color("7dff3a"), Color("ffae2b"), Color("9b4dff")]

var info = null  # GameInfo; null on apps without it, so guard every use
var help_btn: Button
var helped := false   # a 💡 was used in this puzzle: it sets no records, for anybody
var home  # HomeKit
var extras  # Extras: subscriber backgrounds, focus pause, wide layout (game_extras.gd)
var engine
var rng := RandomNumberGenerator.new()
var level: int = 1
var started := false
var finished := false
var picked: Array = []   # the highlighted group (first tap)

var board: Control
var score_label: Label
var info_label: Label
var undo_box: Control
var end_dialog: Control

func _ready() -> void:
	preload("res://scripts/games/same_game/same_game_i18n.gd").install(self)
	Orientation.lock_portrait()
	rng.randomize()
	engine = SgEngine.new()
	_build_ui()
	_deal(1)
	started = false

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
	var pause_btn := Button.new()
	pause_btn.text = "⏸"
	pause_btn.custom_minimum_size = Vector2(76, 64)
	pause_btn.pressed.connect(_on_pause)
	extras.bare([pause_btn])   # §19f: no boxes
	bar.add_child(pause_btn)
	score_label = Label.new()
	score_label.add_theme_font_size_override("font_size", 40)
	score_label.add_theme_color_override("font_color", HomeKit.PURPLE.lerp(Color.WHITE, 0.6))
	score_label.add_theme_color_override("font_outline_color", Color(HomeKit.PURPLE, 0.6))
	score_label.add_theme_constant_override("outline_size", 8)
	score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(score_label)
	score_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	help_btn = Button.new()   # 💡 in the bar (it was only in the pause menu)
	help_btn.custom_minimum_size = Vector2(64, 64)
	help_btn.add_theme_font_size_override("font_size", 26)
	help_btn.pressed.connect(func(): home.try_help(_help_group))
	bar.add_child(help_btn)
	extras.bare([help_btn], HomeKit.GOLD)
	var restart_btn := Button.new()
	restart_btn.text = "↺"
	restart_btn.custom_minimum_size = Vector2(76, 64)
	restart_btn.pressed.connect(_restart)
	extras.bare([restart_btn])
	bar.add_child(restart_btn)

	info_label = Label.new()
	info_label.add_theme_font_size_override("font_size", 24)
	info_label.add_theme_color_override("font_color", HomeKit.DIM)
	info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(info_label)

	board = Control.new()
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.mouse_filter = Control.MOUSE_FILTER_STOP
	board.draw.connect(_draw_board)
	board.gui_input.connect(_on_board_input)
	board.resized.connect(board.queue_redraw)
	root.add_child(board)

	var bm := MarginContainer.new()
	bm.add_theme_constant_override("margin_bottom", 30)
	root.add_child(bm)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	bm.add_child(row)
	var undo := Button.new()
	undo.text = "↶ " + tr("Undo")
	undo.custom_minimum_size = Vector2(200, 64)
	undo.pressed.connect(_undo)
	extras.bare([undo])
	row.add_child(undo)
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	undo_box = bm

	end_dialog = UI.build_dialog("", [
		{"text": tr("New game"), "action": _restart},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	add_child(end_dialog)

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	var modes: Array = []
	for i in LEVELS.size():
		modes.append({"text": LEVELS[i], "sub": tr("%d colours") % DIMS[i][2], "row": "levels",
			"color": [HomeKit.LIME, HomeKit.CYAN, HomeKit.PINK][i], "action": _new_game.bind(i)})
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S6 Stone Slabs, own title font + colours.
		"landing": "slabs",
		"landing_style": MenuStyles,
		"title_font": "res://games/same_game/title.ttf",
		"title_colors": [Color("ff4fa3"), Color("3ee0ff"), Color("ffd23f"), Color("8cff5a")],
		"landing_colors": [Color("0c1430"), Color("1e3a7a")],
		"menu_font": true,
		"help": HELP,
		"records": true,
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"daily_helps": true,   # one help every 12 h, subscribers 5 a day
		"options": func(body): extras.options(body),
		"info": info,
		"play_look": "pixel", "play_color": Color("d8326e"),  # STANDARDS §9.8a
		"accent": HomeKit.PURPLE,
		"subtitle": "Clear groups of matching blocks. Big groups score big.",
		"logo": _draw_home_logo,
		"modes": modes,
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _restart,
		"helps": [{"text": "💡 Hint", "how": "Picks the biggest group on the board: tap it to clear it. That board then sets no records.", "action": _help_group}],
		"board": "Best score",
	})
	add_child(home)
	extras.split(board, [info_label, undo_box])
	extras.setup(self, home, {"id": "same_game", "in_run": func(): return started and not finished, "hide": [board]})
	extras.tidy(end_dialog)
	home.track_help_button(help_btn, "💡")
	if info:
		add_child(info)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.975)  # under the Undo button
	add_child(drawer)

# ---------- game flow ----------

func _new_game(lvl: int) -> void:
	SaveUtil.delete(SAVE_PATH)
	_deal(lvl)

func _restart() -> void:
	_deal(level)

func _deal(lvl: int) -> void:
	helped = false
	level = lvl
	var d: Array = DIMS[lvl]
	engine.new_board(d[0], d[1], d[2], rng)
	started = true
	finished = false
	picked = []
	end_dialog.visible = false
	_render()

func _render() -> void:
	score_label.text = str(engine.score)
	if picked.size() >= 2:
		info_label.text = tr("%d blocks: +%d — tap again to clear") % [picked.size(), SgEngine.points_for(picked.size())]
	else:
		info_label.text = tr("%s   ·   Blocks left: %d") % [tr(LEVELS[level]), engine.remaining()]
	board.queue_redraw()

func _on_board_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or finished:
		return
	var g := _geom()
	var p: Vector2 = (event.position - g.o) / g.cs
	if p.x < 0 or p.x >= engine.cols or p.y < 0 or p.y >= engine.rows:
		picked = []
		_render()
		return
	var x := int(p.x)
	var y: int = engine.rows - 1 - int(p.y)
	var cell := Vector2i(x, y)
	if cell in picked:
		var n: int = engine.remove(x, y)
		picked = []
		_sfx("explode" if n >= 10 else "merge")
		_render()
		_check_end()
		return
	picked = engine.group(x, y)
	if picked.size() < 2:
		picked = []
		_sfx("invalid")
	else:
		_sfx("toggle")
	_render()

func _check_end() -> void:
	if engine.has_moves():
		return
	finished = true
	SaveUtil.delete(SAVE_PATH)
	var left: int = engine.remaining()
	if left == 0:
		_sfx("clear")
	var msg := (tr("Board cleared! +%d") % SgEngine.CLEAR_BONUS if left == 0 else tr("No more groups — %d blocks left.") % left) + "\n" + tr("Score: %d") % engine.score
	if info:
		info.add("Games played")
		if left == 0 and not helped:   # one rule for everybody: a board with a hint sets no records
			info.add("Boards cleared")
		if not helped:
			info.low("Fewest blocks left", left)
		if not helped and info.high("Best score", engine.score):
			msg += "\n" + tr("New best!")
			info.celebrate(tr("New best!"))
	if helped:
		msg += "\n" + tr("Solved with a hint: no records.")
	end_dialog.get_meta("message_label").text = msg
	var t := create_tween()
	t.tween_interval(0.7)
	t.tween_callback(_show_end)

func _show_end() -> void:
	end_dialog.visible = finished

func _undo() -> void:
	if finished:
		return
	if engine.undo():
		picked = []
		_sfx("back")
		_render()

# ---------- drawing ----------

func _geom() -> Dictionary:
	var cs: float = floor(minf((board.size.x - 24.0) / engine.cols, (board.size.y - 10.0) / engine.rows))
	var o := Vector2((board.size.x - cs * engine.cols) / 2.0, board.size.y - cs * engine.rows - 5.0)
	return {"cs": cs, "o": o}

## Look (STANDARDS §9): "classic" = solid coloured blocks (default); "voodoo" = the neon
## board. Set by the kit (Options → Look).
const CLASSIC_PAL := [Color("d62828"), Color("2a9d4a"), Color("1e5bd8"), Color("f6c90e"), Color("7b3fb0")]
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
	if engine.grid.is_empty():
		return
	var g := _geom()
	var cs: float = g.cs
	if _is_classic():
		board.draw_rect(Rect2(g.o, Vector2(cs * engine.cols, cs * engine.rows)).grow(4), HomeKit.CLASSIC.wood_frame)
	else:
		HomeKit.glow_rect(board, Rect2(g.o, Vector2(cs * engine.cols, cs * engine.rows)).grow(4), Color(HomeKit.PURPLE, 0.6), 1.5)
	for x in engine.cols:
		for y in engine.rows:
			var v: int = engine.grid[x][y]
			if v == SgEngine.EMPTY:
				continue
			var r := Rect2(g.o + Vector2(x, engine.rows - 1 - y) * cs, Vector2(cs, cs)).grow(-2)
			var col: Color = PALETTE[v]
			var hot: bool = Vector2i(x, y) in picked
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(col, 0.75 if hot else 0.35)
			sb.border_color = Color.WHITE if hot else col
			sb.set_border_width_all(3 if hot else 2)
			sb.set_corner_radius_all(int(cs * 0.2))
			sb.shadow_color = Color(col, 0.5 if hot else 0.15)
			sb.shadow_size = 8 if hot else 2
			if _is_classic():
				col = CLASSIC_PAL[v % CLASSIC_PAL.size()]
				sb.bg_color = col.lightened(0.25) if hot else col
				sb.border_color = Color.WHITE if hot else col.darkened(0.35)
				sb.set_border_width_all(3)
				sb.shadow_color = Color(0, 0, 0, 0.3)
				sb.shadow_size = 2
				sb.shadow_offset = Vector2(1, 2)
			board.draw_style_box(sb, r)

func _draw_home_logo(c: Control) -> void:
	var cs := minf(c.size.y / 4.5, 34.0)
	var cols := [[0, 0, 1], [2, 0, 1, 3], [2, 2], [3, 1, 1, 0], [0, 3]]
	var o := Vector2(c.size.x / 2.0 - cs * 2.5, c.size.y / 2.0 + cs * 2.0)
	for x in cols.size():
		for y in cols[x].size():
			var r := Rect2(o + Vector2(x * cs, -(y + 1) * cs), Vector2(cs, cs)).grow(-2)
			HomeKit.glow_rect(c, r, PALETTE[cols[x][y]], 2.0, 0.3)

# ---------- pause / save ----------

func _on_pause() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _save_game() -> void:
	if not started or finished:
		return
	SaveUtil.write(SAVE_PATH, {"level": level, "grid": engine.grid, "score": engine.score, "helped": helped})

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	return "" if d == null else tr(LEVELS[clampi(int(d.get("level", 0)), 0, 2)]) + "   ·   " + tr("Score: %d") % int(d.get("score", 0))

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null:
		_deal(1)
		return
	var lvl := clampi(int(d.get("level", 1)), 0, 2)
	_deal(lvl)
	var gr: Array = d.get("grid", [])
	if gr.size() != engine.cols:
		return
	engine.grid = []
	for col in gr:
		var cc: Array = []
		for v in col:
			cc.append(int(v))
		engine.grid.append(cc)
	engine.score = int(d.get("score", 0))
	helped = bool(d.get("helped", false))
	_render()

func _sfx(sound: String) -> void:
	if LIB_SOUNDS.has(sound):
		SoundLib.play(self, LIB_SOUNDS[sound], -4.0)
		return
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

# ---------- helps (STANDARDS §17) ----------

## 💡 help: picks out the biggest group (tap it to clear it).
func _help_group() -> bool:
	if finished or not engine.has_moves():
		return false
	var best: Array = []
	for x in engine.cols:
		for y in engine.rows:
			if engine.at(x, y) == SgEngine.EMPTY:
				continue
			var g: Array = engine.group(x, y)
			if g.size() >= 2 and g.size() > best.size():
				best = g
	if best.is_empty():
		return false
	helped = true
	picked = best
	_sfx("toggle")
	_render()
	return true

# ---------- box-count hooks (tools/box_steps.json) ----------

func review_records() -> void:
	home.show_records()

func review_options() -> void:
	home._show_options()

func review_play() -> void:
	home.play_now(_new_game.bind(2))

func review_pause() -> void:
	home.pause()

func review_result() -> void:
	_new_game(0)
	_solve_all()

## Tests: the whole solution at once.
func _solve_all() -> void:
	for col in engine.grid:
		col.fill(SgEngine.EMPTY)
	engine.grid[0][0] = 0
	engine.grid[0][1] = 0
	engine.remove(0, 0)
	_render()
	_check_end()
