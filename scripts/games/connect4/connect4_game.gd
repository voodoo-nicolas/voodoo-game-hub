extends Control

## Landing menu style: S9 Arcade Marquee (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/connect4/menu_styles.gd")
const Connect4Engine = preload("res://scripts/games/connect4/connect4_engine.gd")
const HomeKit = preload("res://scripts/games/connect4/home_kit.gd")
## Recorded sounds from the shared library (docs/claude/sfx-library.md).
const SoundLib = preload("res://scripts/games/connect4/sound_lib.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const Ui = preload("res://scripts/common/ui.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it,
## and the game must still run there (without the ? button).
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
## Voodoo Mode (skulls vs voodoo dolls); not preloaded either (apps before v0.21).
const VOODOO_PATH := "res://scripts/common/voodoo.gd"

const SAVE_PATH := "user://connect4_save.json"
## Not preloaded: apps older than v0.14 don't have it, and the game must still
## run there (without the Online button).
const ONLINE_MATCH_PATH := "res://scripts/common/online_match.gd"
const BOARD_SEPARATION := 4
const BOARD_PADDING := 8
const BOARD_OUTER_MARGIN := 8.0
const COLOR_EMPTY := Color(0.05, 0.08, 0.16)
const COLOR_RED := Color("ff3b6b")
const COLOR_YELLOW := Color("ffd23b")
## The voodoo doll's light-brown cloth (owner 2026-11-01: not yellow).
const COLOR_DOLL := Color("c89a62")
const LEVELS := ["Easy", "Medium", "Hard"]
const CPU_DELAY := 0.5
## Disc colours a subscriber can pick in ⚙ Options (looks only): [name, first player, second player, their names].
## The first one is everybody's.
const DISC_SETS := [
	["Classic", null, null, "Red", "Yellow"],
	["Candy", Color("ff5fa8"), Color("4fd8b0"), "Pink", "Mint"],
	["Sunset", Color("ff8a2b"), Color("b57bff"), "Orange", "Violet"],
]
const LOOK_PATH := "user://connect4_look.json"
const FALL_TIME := 0.07   # seconds per row a disc falls

var info = null  # GameInfo; null on apps without it, so guard every use
var voodoo = null  # the Voodoo script, null on apps without it
var voodoo_on: bool = false
var marks: Array = []  # ROWS x COLS Voodoo pieces (empty without Voodoo)
var bg: ColorRect
## Look (STANDARDS §9): "classic" = the blue board with red and yellow discs
## (default), "voodoo" = neon, red skulls vs yellow dolls. Set by the kit.
var skin: String = "classic"
var board_sb: StyleBoxFlat
var board_box: Control
var board_box_x := 0.0   # where the layout puts it
var engine
var game_active: bool = false
var disc_set: int = 0
var helped := false      # 💡 used in this game: against the computer it then counts for nothing
var shown: Array = []    # the board drawn last: the disc that is new since then falls into place
var faller: Panel = null
var faller_tw: Tween
var cell_size: float = 46.0

var status_label: Label
var cell_views: Array = []  # ROWS x COLS of Panel/ColorRect-like nodes (we'll use PanelContainer with StyleBoxFlat)
var win_dialog: Control
var win_label: Label
var home  # HomeKit
var cpu_timer: Timer
## -1 = two players on one phone; 0..2 = against the computer (you are Red).
var cpu_level: int = -1
var rng := RandomNumberGenerator.new()
## Online play (null on apps without it). my_color: host plays Red, guest
## Yellow; 0 means ordinary same-phone play.
var online: Control = null
var my_color: int = 0

func _ready() -> void:
	preload("res://scripts/games/connect4/connect4_i18n.gd").install(self)
	Orientation.lock_portrait()
	if ResourceLoader.exists(VOODOO_PATH):
		voodoo = load(VOODOO_PATH)
		voodoo_on = voodoo.is_on()
	var look = SaveUtil.read(LOOK_PATH)
	if look is Dictionary:
		disc_set = clampi(int(look.get("discs", 0)), 0, DISC_SETS.size() - 1)
	rng.randomize()
	engine = Connect4Engine.new()
	_build_ui()
	_play_music()
	_reset_board()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()

	bg = HomeKit.backdrop()
	add_child(bg)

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

	var pause_btn := Button.new()
	pause_btn.text = "⏸"
	pause_btn.custom_minimum_size = Vector2(76, 64)
	HomeKit.bare_button(pause_btn, Color.WHITE)   # §19f: no box
	pause_btn.pressed.connect(_on_pause_pressed)
	top_bar.add_child(pause_btn)

	var title := Label.new()
	title.text = tr("Four in a Row")
	title.add_theme_font_size_override("font_size", 38)
	title.add_theme_color_override("font_color", Color(1, 0.9, 0.93))
	title.add_theme_color_override("font_outline_color", Color(COLOR_RED, 0.5))
	title.add_theme_constant_override("outline_size", 8)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_bar.add_child(title)

	var restart_btn := Button.new()
	restart_btn.text = "↺"
	restart_btn.custom_minimum_size = Vector2(76, 64)
	HomeKit.bare_button(restart_btn, Color.WHITE)
	restart_btn.pressed.connect(_start_new_game)
	top_bar.add_child(restart_btn)

	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(center)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(box)
	board_box = box
	center.sort_children.connect(_note_board_x)

	status_label = Label.new()
	status_label.add_theme_font_size_override("font_size", 34)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(status_label)

	var viewport_width: float = get_viewport_rect().size.x
	var available: float = viewport_width - BOARD_OUTER_MARGIN * 2.0 - BOARD_PADDING * 2.0
	cell_size = floor((available - BOARD_SEPARATION * (Connect4Engine.COLS - 1)) / Connect4Engine.COLS)
	# A wide window (PC, sideways phone): the height decides.
	cell_size = minf(cell_size, floor((get_viewport_rect().size.y - 220.0) / Connect4Engine.ROWS) - BOARD_SEPARATION)

	var board_panel := PanelContainer.new()
	board_sb = StyleBoxFlat.new()
	board_sb.bg_color = Color(HomeKit.BLUE, 0.1)
	board_sb.border_color = HomeKit.BLUE
	board_sb.set_border_width_all(3)
	board_sb.shadow_color = Color(HomeKit.BLUE, 0.35)
	board_sb.shadow_size = 14
	board_sb.corner_radius_top_left = 10
	board_sb.corner_radius_top_right = 10
	board_sb.corner_radius_bottom_left = 10
	board_sb.corner_radius_bottom_right = 10
	board_sb.content_margin_left = BOARD_PADDING
	board_sb.content_margin_right = BOARD_PADDING
	board_sb.content_margin_top = BOARD_PADDING
	board_sb.content_margin_bottom = BOARD_PADDING
	board_panel.add_theme_stylebox_override("panel", board_sb)
	board_panel.set_meta("game_pieces", true)   # the board and its discs are the game, not boxes (§19f)
	board_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(board_panel)

	var grid := GridContainer.new()
	grid.columns = Connect4Engine.COLS
	grid.set_meta("game_pieces", true)
	grid.add_theme_constant_override("h_separation", BOARD_SEPARATION)
	grid.add_theme_constant_override("v_separation", BOARD_SEPARATION)
	board_panel.add_child(grid)

	for r in range(Connect4Engine.ROWS):
		var row: Array = []
		var mark_row: Array = []
		for c in range(Connect4Engine.COLS):
			var slot := Button.new()
			slot.set_meta("sfx", "")  # the drop plays "place"
			slot.custom_minimum_size = Vector2(cell_size, cell_size)
			slot.flat = false
			slot.focus_mode = Control.FOCUS_NONE
			_style_slot(slot, _empty_color())
			slot.pressed.connect(_on_column_pressed.bind(c))
			grid.add_child(slot)
			row.append(slot)
			if voodoo:
				var mark: Control = voodoo.new()
				mark.span = 0.92
				slot.add_child(mark)
				mark_row.append(mark)
		cell_views.append(row)
		marks.append(mark_row)

	cpu_timer = Timer.new()
	cpu_timer.one_shot = true
	cpu_timer.timeout.connect(_cpu_turn)
	add_child(cpu_timer)

	_build_win_dialog()
	if ResourceLoader.exists(ONLINE_MATCH_PATH):
		online = load(ONLINE_MATCH_PATH).new("connect4", tr("Four in a Row"), _online_state)
		online.started.connect(_on_online_started)
		online.remote_move.connect(_on_remote_move)
		online.remote_state.connect(_on_remote_state)
		online.remote_new_game.connect(_reset_board)
		online.status_changed.connect(_render)
		add_child(online)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(preload("res://scripts/games/connect4/connect4_help.gd"))
	_build_home()
	if info:
		add_child(info)
	add_child(SettingsDrawer.new())

func _build_home() -> void:
	var modes: Array = []
	for i in LEVELS.size():
		modes.append({"text": ["🙂 Easy", "😐 Medium", "😈 Hard"][i], "row": "cpu",
			"color": [HomeKit.LIME, HomeKit.CYAN, HomeKit.PINK][i], "action": _new_vs_cpu.bind(i)})
	modes.append({"text": "👥 2 Players", "sub": "Take turns on one phone", "multi": true, "action": _new_two_player})
	if online:
		modes.append({"text": "🌐 Online", "sub": "Play a friend on another phone", "multi": true,
			"color": HomeKit.PURPLE, "action": online.open_lobby})
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S9 Arcade Marquee, own title font + colours.
		"daily_helps": true,   # one 💡 every 12 h, subscribers 5 a day
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"records": true,   # one 🏆 screen: leaderboard, badges, stats
		"options": _add_disc_options,
		"landing": "marquee",
		"landing_style": MenuStyles,
		"title_font": "res://games/connect4/title.ttf",
		"title_colors": [Color("ff3b3b"), Color("ffd23f"), Color("3cb4ff")],
		"landing_colors": [Color("050a1e"), Color("102a5e")],
		"menu_font": true,
		"help": preload("res://scripts/games/connect4/connect4_help.gd"),
		"info": info,
		"play_look": "rack", "play_color": Color("1f5fe0"),  # STANDARDS §9.8a
		"accent": COLOR_RED,
		"solo_heading": "vs Computer",
		"subtitle": "Drop discs, line up four. Beat the computer or a friend.",
		"logo": _draw_home_logo,
		"modes": modes,
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _start_new_game,
		"helps": [{"text": "💡 Hint", "how": "The computer plays your best move for you. That game then counts for no records.", "action": _help_move}],
		"board": "Wins",
		"board_note": "Games won against the computer, at any level.",
		"online": online,
	})
	add_child(home)

func _draw_home_logo(c: Control) -> void:
	var cols := 5
	var rows := 4
	var k := minf(c.size.y / (rows + 0.5), 44.0)
	var o := Vector2((c.size.x - k * cols) / 2.0, (c.size.y - k * rows) / 2.0)
	HomeKit.glow_rect(c, Rect2(o - Vector2(8, 8), Vector2(k * cols + 16, k * rows + 16)), HomeKit.BLUE, 3.0, 0.08)
	var pieces := {Vector2i(0, 3): COLOR_RED, Vector2i(1, 3): COLOR_YELLOW, Vector2i(1, 2): COLOR_RED,
		Vector2i(2, 3): COLOR_YELLOW, Vector2i(2, 2): COLOR_YELLOW, Vector2i(2, 1): COLOR_RED,
		Vector2i(3, 3): COLOR_YELLOW, Vector2i(3, 2): COLOR_RED, Vector2i(3, 1): COLOR_YELLOW, Vector2i(3, 0): COLOR_RED,
		Vector2i(4, 3): COLOR_YELLOW}
	for x in cols:
		for y in rows:
			var centre := o + Vector2((x + 0.5) * k, (y + 0.5) * k)
			if pieces.has(Vector2i(x, y)):
				HomeKit.glow_circle(c, centre, k * 0.36, pieces[Vector2i(x, y)], 2.5, 0.35)
			else:
				c.draw_arc(centre, k * 0.36, 0, TAU, 32, Color(HomeKit.BLUE, 0.35), 1.5, true)
	HomeKit.glow_line(c, o + Vector2(0.5 * k, 3.5 * k), o + Vector2(3.5 * k, 0.5 * k), HomeKit.LIME, 2.0)

func _new_vs_cpu(level: int) -> void:
	cpu_level = level
	SaveUtil.delete(SAVE_PATH)
	_reset_board()

func _new_two_player() -> void:
	cpu_level = -1
	SaveUtil.delete(SAVE_PATH)
	_reset_board()

func _vs_cpu() -> bool:
	return cpu_level >= 0 and not _is_online()

func _cpu_turn() -> void:
	if not game_active or not _vs_cpu() or engine.turn != Connect4Engine.YELLOW:
		return
	var col: int = engine.cpu_move(cpu_level, rng)
	if col >= 0 and engine.drop(col) != -1:
		_after_move()

func _resume_text() -> String:
	var data = SaveUtil.read(SAVE_PATH)
	if data == null:
		return ""
	var lvl := int(data.get("cpu", -1))
	return tr("2 Players") if lvl < 0 else tr(LEVELS[clampi(lvl, 0, 2)])

func _style_slot(slot: Button, color: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	var radius: int = int(cell_size / 2.0)
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	if _classic():
		# Like the Landing picture: a bright ring and a soft glow round every disc.
		var filled: bool = color != _empty_color()
		sb.border_color = color.darkened(0.35) if filled else HomeKit.CLASSIC.blue.darkened(0.45)
		sb.set_border_width_all(maxi(3, int(cell_size * 0.06)))
		if filled:
			sb.shadow_color = Color(color, 0.55)
			sb.shadow_size = maxi(6, int(cell_size * 0.16))
		else:
			sb.bg_color = color.darkened(0.04)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		slot.add_theme_stylebox_override(state, sb)

func _build_win_dialog() -> void:
	win_dialog = Ui.build_dialog("", [
		{"text": tr("Play Again"), "action": _start_new_game},
		{"text": tr("🏠 Four in a Row Home"), "action": _go_home},
	], true)
	# Don't hide the board: no dimming, taps pass through, and the panel sits at the bottom so the winning four stay visible.
	win_dialog.color = Color(0, 0, 0, 0)
	win_dialog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var center: Control = win_dialog.get_child(0)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel: Control = center.get_child(0)
	center.remove_child(panel)
	win_dialog.remove_child(center)
	center.queue_free()
	win_dialog.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 24)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	if get_viewport_rect().size.x > get_viewport_rect().size.y * 1.15:   # wide window: beside the board, not over it
		panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 24)
		panel.grow_vertical = Control.GROW_DIRECTION_BOTH
		panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		win_dialog.visibility_changed.connect(_make_room)
	HomeKit.bare_button(win_dialog.get_meta("message_label").get_parent().get_child(-1), Color.WHITE)   # §19f: only Play Again keeps its box
	add_child(win_dialog)
	win_label = win_dialog.get_meta("message_label")

## After every layout pass the box is back in the middle.
func _note_board_x() -> void:
	board_box_x = board_box.position.x
	if win_dialog and win_dialog.visible and get_viewport_rect().size.x > get_viewport_rect().size.y * 1.15:
		_make_room.call_deferred()

## Wide window: the board steps aside while the result card is up, so the winning four stay in sight.
func _make_room() -> void:
	board_box.position.x = board_box_x - (cell_size * 4.1 if win_dialog.visible else 0.0)

func _go_home() -> void:
	home.go_home()

func _is_online() -> bool:
	return online != null and online.is_online()

func _start_new_game() -> void:
	if online:
		online.new_game()
	_reset_board()

func _reset_board() -> void:
	engine.reset()
	helped = false
	shown = []
	cpu_timer.stop()
	game_active = true
	win_dialog.visible = false
	_render()

func _on_column_pressed(col: int) -> void:
	if not game_active:
		return
	if _is_online() and not online.can_act(engine.turn == my_color):
		return  # not your turn (or nobody to play against right now)
	if _vs_cpu() and engine.turn != Connect4Engine.RED:
		return  # the computer is thinking
	if engine.drop(col) == -1:
		return
	if _is_online():
		online.send_move({"col": col})
	_after_move()

func _after_move() -> void:
	SoundLib.play(self, "casino/chips_stack", -2.0)  # a disc landing; was: _sfx("place")
	_render()
	_drop_disc()
	if engine.is_over():
		_show_result()
	elif _vs_cpu() and engine.turn == Connect4Engine.YELLOW:
		cpu_timer.start(CPU_DELAY)

# ---------- online ----------

func _online_state() -> Dictionary:
	return {"board": engine.board, "turn": engine.turn}

func _on_online_started(my_player: int) -> void:
	my_color = Connect4Engine.RED if my_player == 1 else Connect4Engine.YELLOW
	cpu_level = -1
	home.hide_home()
	_reset_board()

func _on_remote_move(p: Dictionary) -> void:
	var col: int = int(p.get("col", -1))
	if engine.turn != my_color and col >= 0 and col < Connect4Engine.COLS and not engine.is_over() and engine.drop(col) != -1:
		_after_move()

func _on_remote_state(st: Dictionary) -> void:
	var board: Array = []
	for row in st.get("board", []):
		var r: Array = []
		for v in row:
			r.append(int(v))
		board.append(r)
	if board.size() != Connect4Engine.ROWS:
		return
	shown = []
	engine.board = board
	engine.turn = int(st.get("turn", Connect4Engine.RED))
	game_active = not engine.is_over()
	win_dialog.visible = false
	_render()
	if engine.is_over():
		_show_result()

func _on_pause_pressed() -> void:
	home.pause()

func _show_result() -> void:
	var just_ended := game_active  # a resync of a finished game isn't a new result
	game_active = false
	if not _is_online():  # an online game ending mustn't wipe a paused local one
		SaveUtil.delete(SAVE_PATH)
	var w: int = engine.winner()
	if w == Connect4Engine.EMPTY:
		win_label.text = tr("It's a draw!")
	elif _is_online():
		win_label.text = online.result_text(w == my_color)
	elif _vs_cpu():
		win_label.text = tr("You win!") if w == Connect4Engine.RED else tr("The computer wins!")
	else:
		win_label.text = tr("%s wins!") % _color_name(w)
	if info and just_ended:
		if _is_online():
			info.result("draw" if w == Connect4Engine.EMPTY else ("win" if w == my_color else "loss"), true)
			win_label.text += "\n" + info.summary(["Online wins", "Online losses", "Online draws"])
		elif _vs_cpu() and helped:
			win_label.text += "\n" + tr("With a hint: no records.")
		elif _vs_cpu():
			info.result("draw" if w == Connect4Engine.EMPTY else ("win" if w == Connect4Engine.RED else "loss"))
			if w == Connect4Engine.RED:
				info.add("Wins (%s)" % LEVELS[cpu_level])
			win_label.text += "\n" + info.summary(["Wins", "Losses", "Draws"])
		else:
			info.add("Draws" if w == Connect4Engine.EMPTY else ("Red wins" if w == Connect4Engine.RED else "Yellow wins"))
			if not (w == Connect4Engine.EMPTY):
				info.celebrate(win_label.text.split("\n")[0])
			win_label.text += "\n" + info.summary(["Red wins", "Yellow wins"])
	win_dialog.visible = true

## The kit's Look (Options): re-skins in place, so an online match goes on.
func _set_skin(name: String) -> void:
	skin = "voodoo" if name == "voodoo" else "classic"
	voodoo_on = skin == "voodoo" and voodoo != null
	_apply_board_look()
	_render()

## Older apps' drawer toggle.
func _set_voodoo(on: bool) -> void:
	_set_skin("voodoo" if on else "classic")

func _classic() -> bool:
	return skin == "classic"

func _empty_color() -> Color:
	return Color("dfe6f0") if _classic() else COLOR_EMPTY

func _red() -> Color:
	if _discs() > 0:
		return DISC_SETS[_discs()][1]
	return HomeKit.CLASSIC.red if _classic() else COLOR_RED

func _yellow() -> Color:
	if _discs() > 0:
		return DISC_SETS[_discs()][2]
	return HomeKit.CLASSIC.yellow if _classic() else COLOR_YELLOW

## Classic: a solid blue board, no glow. Voodoo: the neon outline.
func _apply_board_look() -> void:
	if board_sb == null:
		return
	if _classic():
		board_sb.bg_color = HomeKit.CLASSIC.blue
		board_sb.border_color = HomeKit.CLASSIC.blue.darkened(0.35)
		board_sb.shadow_color = Color(0, 0, 0, 0.45)
		board_sb.shadow_size = 8
	else:
		board_sb.bg_color = Color(HomeKit.BLUE, 0.1)
		board_sb.border_color = HomeKit.BLUE
		board_sb.shadow_color = Color(HomeKit.BLUE, 0.35)
		board_sb.shadow_size = 14
	if bg and bg.get_child_count() > 0:
		bg.get_child(0).visible = not _classic()  # the faint neon grid

func _color_name(player: int) -> String:
	if voodoo_on:
		return tr("Skull") if player == Connect4Engine.RED else tr("Doll")
	# was: tr("Red") if player == Connect4Engine.RED else tr("Yellow")
	return tr(DISC_SETS[_discs()][3 if player == Connect4Engine.RED else 4])

## The disc colours in use: the usual ones online (both phones name the same colours) and in Skull mode.
func _discs() -> int:
	return disc_set if disc_set > 0 and not voodoo_on and not _is_online() and HomeKit.full_access() else 0

func _add_disc_options(body: Control) -> void:
	var sub: bool = HomeKit.full_access()
	if not sub and not home.can_offer():
		return   # an app with nothing to subscribe to: no locked row
	body.add_child(home.section("Disc colours"))
	var names: Array = []
	for i in DISC_SETS.size():
		names.append(DISC_SETS[i][0] if sub or i == 0 else "★ " + tr(DISC_SETS[i][0]))
	body.add_child(home.choice_row(names, disc_set if sub else 0, _on_disc_set))

func _on_disc_set(i: int) -> void:
	if i > 0 and not HomeKit.full_access():
		home.open_offer({}, _on_disc_set.bind(i))
		return
	disc_set = i
	SaveUtil.write(LOOK_PATH, {"discs": i})
	_render()

## The disc just played falls down its column. Only a picture: the board has it already.
func _drop_disc() -> void:
	var was := shown
	shown = engine.board.duplicate(true)
	if faller_tw:
		faller_tw.kill()
	if faller:
		faller.visible = false
	var st = get_node_or_null("/root/Settings")
	if voodoo_on or (st != null and bool(st.get("reduce_motion"))):
		return
	var at := Vector2i(-1, -1)
	for r in Connect4Engine.ROWS:
		for c in Connect4Engine.COLS:
			if engine.board[r][c] != Connect4Engine.EMPTY and (was.is_empty() or int(was[r][c]) == Connect4Engine.EMPTY):
				if at.x >= 0:
					return   # more than one new disc (a resumed or resent board)
				at = Vector2i(c, r)
	if at.x < 0:
		return
	var slot: Button = cell_views[at.y][at.x]
	var top: Button = cell_views[0][at.x]
	if faller == null:
		faller = Panel.new()
		faller.mouse_filter = Control.MOUSE_FILTER_IGNORE
		faller.top_level = true
		faller.set_meta("game_pieces", true)
		slot.get_parent().add_sibling(faller)
	faller.add_theme_stylebox_override("panel", slot.get_theme_stylebox("normal"))
	_style_slot(slot, _empty_color())
	faller.size = slot.size
	faller.global_position = top.global_position - Vector2(0, slot.size.y * 0.6)
	faller.visible = true
	faller_tw = create_tween()
	faller_tw.tween_property(faller, "global_position", slot.global_position, FALL_TIME * (at.y + 1.6)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	faller_tw.tween_callback(_disc_landed)

func _disc_landed() -> void:
	faller.visible = false
	_render()

func _render() -> void:
	bg.color = voodoo.BG if voodoo_on else (HomeKit.CLASSIC.table if _classic() else HomeKit.BG)
	for r in range(Connect4Engine.ROWS):
		for c in range(Connect4Engine.COLS):
			var v: int = engine.board[r][c]
			var color: Color = _empty_color()
			if v == Connect4Engine.RED:
				color = _red()
			elif v == Connect4Engine.YELLOW:
				color = _yellow()
			if voodoo_on:
				# the slot stays empty-dark; the piece itself carries the color
				_style_slot(cell_views[r][c], COLOR_EMPTY)
				marks[r][c].kind = voodoo.SKULL if v == Connect4Engine.RED else (voodoo.DOLL if v == Connect4Engine.YELLOW else voodoo.NONE)
				marks[r][c].fill = COLOR_DOLL if v == Connect4Engine.YELLOW else color
			else:
				_style_slot(cell_views[r][c], color)
				if voodoo:
					marks[r][c].kind = voodoo.NONE

	# The winning four glow white so you can see how the game was won / lost.
	if engine.is_over():
		for rc in engine.win_cells():
			var slot: Button = cell_views[rc[0]][rc[1]]
			var sb = slot.get_theme_stylebox("normal")
			if sb is StyleBoxFlat:
				sb.border_color = Color.WHITE
				sb.set_border_width_all(maxi(4, int(cell_size * 0.1)))
				sb.shadow_color = Color(1, 1, 1, 0.8)
				sb.shadow_size = maxi(8, int(cell_size * 0.22))

	var color_name := _color_name(engine.turn)
	if engine.is_over():
		status_label.text = " "   # the card says it; was "Computer is thinking..." after the last disc
	elif _is_online():
		status_label.text = online.status_text(engine.turn == my_color, color_name)
	elif _vs_cpu():
		status_label.text = tr("Your turn (%s)") % color_name if engine.turn == Connect4Engine.RED \
			else tr("Computer is thinking...")
	else:
		status_label.text = tr("Turn: %s") % color_name
	status_label.add_theme_color_override("font_color", (_red() if engine.turn == Connect4Engine.RED else _yellow()).lerp(Color.WHITE, 0.3))

# ---------- save / load ----------

func _save_game() -> void:
	if not game_active or _is_online():
		return  # online games aren't resumable alone
	SaveUtil.write(SAVE_PATH, {"board": engine.board, "turn": engine.turn, "cpu": cpu_level, "helped": helped})

func _load_saved_game() -> bool:
	var data = SaveUtil.read(SAVE_PATH)
	if data == null:
		_reset_board()
		return false
	var board: Array = []
	for row in data.board:
		var r: Array = []
		for v in row:
			r.append(int(v))
		board.append(r)
	engine.board = board
	engine.turn = int(data.turn)
	cpu_level = clampi(int(data.get("cpu", -1)), -1, 2)
	helped = bool(data.get("helped", false))
	shown = engine.board.duplicate(true)
	game_active = not engine.is_over()
	win_dialog.visible = false
	_render()
	if game_active and _vs_cpu() and engine.turn == Connect4Engine.YELLOW:
		cpu_timer.start(CPU_DELAY)
	return game_active

func _sfx(sound: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

# ---------- music ----------

## Music from the hub's shared library (apps before v0.33 play none).
func _play_music() -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play("calm", self, 1, 2.0)

## hub.py boxes / contact sheet: a game half played, and the result card.
func review_play() -> void:
	home.play_now(_new_two_player)
	for c in [3, 3, 2, 4, 4, 2, 3]:
		engine.drop(c)
	_render()

func review_over() -> void:
	for c in [0, 5, 0, 5, 0, 5, 0, 5]:
		if game_active and engine.drop(c) != -1:
			_after_move()

# ---------- helps (STANDARDS §17) ----------

## 💡 help: the computer drops your best column for you.
func _help_move() -> bool:
	if not game_active or _is_online() or engine.is_over():
		return false
	if _vs_cpu() and engine.turn != Connect4Engine.RED:
		return false
	var col: int = engine.cpu_move(LEVELS.size() - 1, rng)
	if col < 0:
		return false
	helped = true
	_on_column_pressed(col)
	return true
