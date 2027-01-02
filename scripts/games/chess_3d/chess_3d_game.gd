extends Control

## Chess 3D (owner 2026-12-31: "a 3d chess, that's animated, where the pieces actually attack each other. For now
## just a simple player vs computer game"). In development.
## Rules + computer player: chess_3d_engine.gd (Chess 3D's own copy). The game itself, as data and events:
## chess_3d_match.gd; this file is the screen round it and listens to its events. Board, figures, fights, camera:
## chess_3d_world.gd (one SubViewport, also the Landing's picture) and chess_3d_figure.gd.
## Figures: the set in use (games/chess_3d/sets/<id>/, chess_3d_sets.gd); the basic set is baked by
## tools/chess_3d_bake.gd (KayKit + Quaternius, CC0).
## Round the board: chess_3d_hud.gd (clocks, fallen pieces, move line, evaluation bar). What the player has built up
## (points, rating, unlocked sets; cloud name "chess_3d"): chess_3d_progress.gd.
## Menus: carousel standard (chess_3d_carousel.gd, games/chess_3d/MENU_MAP.md). Two looks: Classic and Skull (a neon board in both views).
## Helps: 💡 Hint (kit counter). ↶ Undo is free. A game with a hint or a take-back counts for no win.
## Two ways to play: against the computer, or two players on one phone. Clocks: CLOCK_PRESETS.
## Two views of the same game, picked in Options: the 3D world and the flat 2D board (chess_3d_flat.gd). Both are fed
## the match's events and answer to the same calls; `stage` is the one in use. Animation speed: full, fast or off.
## Lessons, the Daily Lesson and the points shop: chess_3d_school.gd (a lesson board is a match too; `school.on`).
## Looks: a board from the shop shows in both views; Skull mode (the kit's badge) is the neon board.
## Kept games (chess_3d_shelf.gd): up to six going at once, the last 50 finished ones, and "the film": a finished
## game played again on this same board, fights and all.

const SoundLib = preload("res://scripts/games/chess_3d/sound_lib.gd")
const Carousel = preload("res://scripts/games/chess_3d/chess_3d_carousel.gd")
const E = preload("res://scripts/games/chess_3d/chess_3d_engine.gd")
const Match = preload("res://scripts/games/chess_3d/chess_3d_match.gd")
const World = preload("res://scripts/games/chess_3d/chess_3d_world.gd")
const Hud = preload("res://scripts/games/chess_3d/chess_3d_hud.gd")
const Progress = preload("res://scripts/games/chess_3d/chess_3d_progress.gd")
const Shelf = preload("res://scripts/games/chess_3d/chess_3d_shelf.gd")
const Flat = preload("res://scripts/games/chess_3d/chess_3d_flat.gd")
const School = preload("res://scripts/games/chess_3d/chess_3d_school.gd")
const Sets = preload("res://scripts/games/chess_3d/chess_3d_sets.gd")
const Wardrobe = preload("res://scripts/games/chess_3d/chess_3d_wardrobe.gd")
const Styles = preload("res://scripts/games/chess_3d/chess_3d_styles.gd")
const ANIMS := ["Full", "Fast", "Off"]
const FAST := 2.5
const Signs = preload("res://scripts/games/chess_3d/chess_3d_signs.gd")
const HELP = preload("res://scripts/games/chess_3d/chess_3d_help.gd")
const HomeKit = preload("res://scripts/games/chess_3d/home_kit.gd")
const Warm = preload("res://scripts/games/chess_3d/warm_start.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const UI = preload("res://scripts/common/ui.gd")
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const I18N_PATH := "res://scripts/games/chess_3d/chess_3d_i18n.gd"
const SAVE_PATH := "user://chess_3d_save.json"
const PREFS_PATH := "user://chess_3d_prefs.json"
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"   # APK-side: load() guarded (STANDARDS §18)
## The clock choices: [seconds each, seconds added after every move]. [0, 0] = no limit.
const CLOCK_PRESETS := [[0, 0], [60, 0], [120, 1], [180, 0], [180, 2], [300, 0], [300, 3],
	[600, 0], [600, 5], [900, 10], [1800, 0], [3600, 0]]
## Below this many seconds left a clock turns red and ticks.
const LOW_TIME := 10.0
## Ends that come with a move: the view stages them first (the king falls), then the result shows.
const MOVE_ENDS := ["checkmate", "stalemate", "draw_repetition", "draw_50move", "draw_insufficient_material"]
const LEVELS := ["Easy", "Normal", "Hard"]
const NONE := Vector2i(-1, -1)
const INK := Color("fff3dc")
const DIM := Color("e6c583")

## The Landing's battle: a sharp old opening, move by move, from where the fighting starts.
const SHOW := ["e2e4", "e7e5", "g1f3", "b8c6", "f1c4", "g8f6", "f3g5", "d7d5", "e4d5", "f6d5", "g5f7", "e8f7",
	"d1f3", "f7e6", "b1c3", "c6b4", "e1g1", "c7c6", "d2d4", "e5d4", "c3d5", "b4d5", "c4d5", "c6d5", "f1e1"]
const SHOW_FROM := 8

var info = null
var home
## The game being played: rules, moves, clocks, take-back, save (chess_3d_match.gd). What follows reads from it.
var game: Match
var engine: E:
	get:
		return game.engine
## The game's moves as text ("e2e4"), from the start.
var moves: Array:
	get:
		return game.ucis
## A hint or a take-back in this game: no win counted.
var helped: bool:
	get:
		return game.helped
	set(v):
		game.helped = v
var progress: Progress
var cloud: Node = null
var shelf: Shelf
var school: School
var wardrobe: Wardrobe
var trial_set := ""                # a set the player does not have, on the board for this one game
var _trial_next := ""
var lesson_dialog: ColorRect
var skull := false                 # Skull mode: the neon board in both views
static var reopen_lessons := false # back on the Landing after a lesson: its list opens again (the scene is loaded anew)
var slot_id := ""                  # the slot of the game on the board among the ongoing games ("" until its first move)
## The finished game being watched: {entry (as in My Games), ucis, auto}. Empty = no film.
var film := {}
var film_buttons: Array = []
var film_dialog: ColorRect
var _film_timer: Timer
var world: World
var view: SubViewport
var view_box: SubViewportContainer
var touch: Control
var flat: Flat
var view_2d := false               # Options > Board view
var anim := -1                     # Options > Animation: 0 full, 1 fast, 2 off; -1 = not chosen (off when the hub's Reduce motion is on)
## The view in use: the flat board, or the 3D world (always the world under the Landing, which shows its battle).
var stage:
	get:
		return flat if view_2d and not _show and flat != null else world
var backdrop: Control
var rows: Array = []               # [the far army's row, the near army's] (chess_3d_hud.gd SideRow)
var move_line: Hud.MoveLine
var eval_bar: Hud.EvalBar
var title_label: Label
var state_label: Label
var undo_btn: Button
var hint_btn: Button
var view_btn: Button
var more_btn: Button
var bottom_margin: MarginContainer
var actions: BoxContainer
var end_dialog: ColorRect
var promo_dialog: ColorRect
var more_dialog: ColorRect
var ask_dialog: ColorRect
var _ask_btn: Button
var _ask_yes := Callable()
var my_buttons: Array = []

var level := 1                     # the level and army a NEW game starts with (kept in the prefs)
var side := E.WHITE
var color := 0                     # its colour (chess_3d_figure.gd COLORS)
var full_fights := true
var fight_camera := true
var signs := false
var last_mode := "cpu"             # what PLAY starts: "cpu" or "local"
var clock := 0                     # the clock a new game gets (CLOCK_PRESETS)

var playing := false
var _quiet := false                # the match is being set up: its "rewound" is not for the screen yet
var picked := NONE
var pending := []                  # [from, to] waiting for the promotion card
var hint := []                     # [from, to] glowing
var hint_into := 0                 # the piece a hinted pawn should become, when that is not a queen
var eye := 0                       # which of the three cameras
var _thread: Thread = null
var _token := 0                    # a computer move thought up for an older position is thrown away
var _thinking := false
var _reply := {}
var _counted := false
var _eval_key := ""
var _evaluation := {}
var _clock_key := ""
var _show := false                 # the Landing's battle is on
var _show_at := 0
var _show_wait := 0.0
var _show_game: Match             # the Landing's battle is a match too: the same events, nobody playing
## A first start (warm_start.gd): the graphics chip has to make every shader of the board once, 25 s and more on a
## small one. The Landing is there at once; where the board will stand a line and a bar wait (Veil), and nothing
## happens on the board until it is shown. From the second start on this takes a moment and nobody sees it.
var warm
var _warming := false              # the board is being prepared
var _veiled := false               # ... and its picture is not shown: a view that was never drawn holds whatever was in
                                   # the graphics memory before (the hub's start picture in stripes, seen 2027-01-01)
var _unveiling := false
var veil: Veil

func _ready() -> void:
	if ResourceLoader.exists(I18N_PATH):
		load(I18N_PATH).install(self)
	Orientation.lock_portrait()
	progress = Progress.new()
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup(Progress.CLOUD_NAME, Progress.PATH, Callable(Progress, "score"), progress.load_file)
		if "merge_fn" in cloud:     # apps before the merge keep the fuller copy instead
			cloud.merge_fn = Callable(Progress, "merge")
		add_child(cloud)
	shelf = Shelf.new(self)
	shelf.migrate()
	school = School.new(self)
	wardrobe = Wardrobe.new(self)
	game = Match.new()
	game.turn.connect(_on_turn)
	game.rewound.connect(_on_rewound)
	game.ended.connect(_on_ended)
	_load_prefs()
	_build_ui()
	apply_set()
	_warm_take()
	wardrobe.sync.call_deferred()
	if reopen_lessons:
		reopen_lessons = false
		school.open_list.call_deferred()
	var m = get_node_or_null("/root/Music")
	if m:
		m.play("calm", self, 1, 2.0)

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()

	backdrop = Control.new()
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.draw.connect(paint_sky.bind(backdrop))
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var vc := SubViewportContainer.new()
	view_box = vc
	vc.stretch = true
	vc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vc)
	vc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view = SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS   # the Landing shows the same picture
	# no MSAA: with it 3D games stood still on a first start (Amazonia 2026-12-30); FXAA smooths the edges
	view.msaa_3d = Viewport.MSAA_DISABLED
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	view.positional_shadow_atlas_size = 0
	vc.add_child(view)
	warm = Warm.new()
	add_child(warm)
	_warming = warm.begin()            # from here to _warm_take() the world's shaders are on hold
	_veiled = _warming
	world = World.new()
	world.vp = view
	world.full_fights = full_fights
	world.fight_camera = fight_camera
	world.signs_on = signs
	world.paint(color, side)
	view.add_child(world)
	world.tapped.connect(_on_square)
	world.settled.connect(_on_settled)

	touch = Control.new()
	touch.mouse_filter = Control.MOUSE_FILTER_STOP
	touch.gui_input.connect(world.handle_input)
	add_child(touch)
	touch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flat = Flat.new()
	flat.visible = false
	flat.tapped.connect(_on_square)
	flat.settled.connect(_on_settled)
	add_child(flat)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var top := MarginContainer.new()
	top.add_theme_constant_override("margin_top", 20)
	top.add_theme_constant_override("margin_left", 16)
	top.add_theme_constant_override("margin_right", 16)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	var bar := HBoxContainer.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(bar)
	var pause_btn := _button("", _on_pause)
	pause_btn.draw.connect(_draw_pause.bind(pause_btn))
	pause_btn.custom_minimum_size = Vector2(96, 80)
	bar.add_child(pause_btn)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 0)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(mid)
	title_label = _label(38, INK)
	title_label.clip_text = true
	mid.add_child(title_label)
	state_label = _label(27, DIM)
	state_label.clip_text = true
	mid.add_child(state_label)
	var gap := Control.new()           # as wide as the pause button, so the title sits in the middle
	gap.custom_minimum_size = Vector2(96, 0)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(gap)
	for i in 2:                        # placed by _fit, like the move line and the bar: no part of the column
		var row := Hud.SideRow.new()
		add_child(row)
		rows.append(row)
	move_line = Hud.MoveLine.new()
	add_child(move_line)
	eval_bar = Hud.EvalBar.new()
	add_child(eval_bar)

	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(space)
	bottom_margin = MarginContainer.new()
	bottom_margin.add_theme_constant_override("margin_bottom", 26)
	bottom_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bottom_margin)
	actions = BoxContainer.new()
	actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_margin.add_child(actions)
	undo_btn = _button(tr("↶ Undo"), _on_undo)
	hint_btn = _button(tr("💡 Hint"), _on_hint)
	view_btn = _button(tr("View"), _on_view)
	more_btn = _button(tr("More"), _on_more)
	# first / back / play-stop / on / last: drawn, so all five look alike on every phone
	for spec in [["first", _film_step.bind(-100000)], ["back", _film_step.bind(-1)], ["play", _film_toggle], ["on", _film_step.bind(1)], ["last", _film_step.bind(100000)]]:
		var fb := _button("", spec[1])
		fb.name = "film_" + str(spec[0])
		fb.visible = false
		fb.draw.connect(_draw_film.bind(fb, spec[0]))
		for sig in [fb.mouse_entered, fb.mouse_exited]:
			sig.connect(fb.queue_redraw)
		film_buttons.append(fb)
	for b in [undo_btn, hint_btn, view_btn] + film_buttons + [more_btn]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(b)
	school.build(actions)
	_film_timer = Timer.new()
	_film_timer.one_shot = true
	_film_timer.wait_time = 0.6
	_film_timer.timeout.connect(_film_next)
	add_child(_film_timer)

	end_dialog = UI.build_dialog(" ", [
		{"text": tr("Play again"), "action": _restart},
		{"text": tr("▶ Replay"), "action": _replay_last},
		{"text": tr("🏠 Home"), "action": _go_home},
	], true)
	film_dialog = UI.build_dialog(tr("Replay"), [
		{"text": tr("Back to the replay"), "action": Callable()},
		{"text": tr("📋 Copy PGN"), "action": _copy_pgn},
		{"text": tr("📋 Copy FEN"), "action": _copy_fen},
		{"text": tr("🏠 Home"), "action": _go_home},
	])
	lesson_dialog = UI.build_dialog(" ", [
		{"text": tr("Next lesson"), "action": _next_lesson},
		{"text": tr("Lessons"), "action": _back_to_lessons},
		{"text": tr("🏠 Home"), "action": _go_home},
	], true)
	promo_dialog = UI.build_dialog(tr("Your pawn becomes"), [
		{"text": tr("A queen"), "action": _promote.bind(E.QUEEN)},
		{"text": tr("A rook"), "action": _promote.bind(E.ROOK)},
		{"text": tr("A bishop"), "action": _promote.bind(E.BISHOP)},
		{"text": tr("A knight"), "action": _promote.bind(E.KNIGHT)},
	])
	more_dialog = UI.build_dialog(tr("This game"), [
		{"text": tr("Back to the game"), "action": Callable()},
		{"text": tr("½ Offer a draw"), "action": _on_draw},
		{"text": tr("🏳 Resign"), "action": _on_resign},
		{"text": tr("📋 Copy PGN"), "action": _copy_pgn},
		{"text": tr("📋 Copy FEN"), "action": _copy_fen},
	])
	ask_dialog = UI.build_dialog(" ", [
		{"text": tr("Yes"), "action": _ask_done},
		{"text": tr("Cancel"), "action": Callable()},
	], true)
	for d in [end_dialog, promo_dialog, more_dialog, ask_dialog, film_dialog, lesson_dialog]:
		d.color = Color(0, 0, 0, 0.45)
		add_child(d)
		# Kept now, never looked up by position later: after a counted game the kit moves the result card's panel
		# to a corner (game_info.gd _dock_card), and the next game's end then found no title and showed no card.
		d.set_meta("box", d.get_child(0).get_child(0).get_child(0))   # overlay > centre > panel > box
		_bare_dialog(d)
	for c in _dialog_box(ask_dialog).get_children():
		if c is Button and _ask_btn == null:
			_ask_btn = c

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	home = HomeKit.new({
		"landing": "carousel",
		"landing_style": Carousel,
		"card_look": Callable(Carousel, "card_look"),
		"pause_look": Callable(Carousel, "pause_look"),
		"thread": Callable(Carousel, "thread"),
		"records": true,
		"pause": "carousel",
		"pause_plain": true,  # STANDARDS §19f: bare words
		"title_colors": [Color("fff3d6"), Color("e6b04a"), Color("b3202c")],
		"landing_colors": [Color("0d0b1c"), Color("3a2340")],
		"menu_color": Carousel.ACCENT,
		"help": HELP,
		"info": info,
		"play_look": "flag", "play_color": Color("c23a34"),  # STANDARDS §9.8a: a war banner
		"accent": Carousel.ACCENT,
		"no_rotate": true,
		"modes": [
			{"text": "▶ Play", "color": HomeKit.CYAN, "action": _new_game},
		],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _restart,
		"daily_helps": true,
		"helps": [
			{"text": "💡 Hint", "how": "Makes a good move glow on the board. A game with a hint does not count as a win.", "action": _hint_now},
		],
		"board": "Wins",
		"board_note": "Games won against the computer, at any level, without hints or take-backs.",
		"options": _add_options,
		"records_more": [["My Games", HomeKit.PURPLE, shelf.open_archive]],
	})
	if _warming:
		veil = Veil.new(self)
		add_child(veil)
		veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(home)
	home.track_help_button(hint_btn, "💡 Hint")
	if info:
		add_child(info)
	resized.connect(_fit)
	_fit()

## The HUD rows stay free of the board, whichever way the window is shaped.
func _fit() -> void:
	if view == null or size.x < 8.0:
		return
	var margin := maxf(8.0, (size.x - 620.0) * 0.5)
	bottom_margin.add_theme_constant_override("margin_left", int(margin))
	bottom_margin.add_theme_constant_override("margin_right", int(margin))
	var wide := _wide()
	var at := HORIZONTAL_ALIGNMENT_LEFT if wide else HORIZONTAL_ALIGNMENT_CENTER
	title_label.horizontal_alignment = at
	state_label.horizontal_alignment = at
	_fit_lines()
	actions.vertical = wide
	if wide:                       # the words and buttons stand beside the board, which gets the whole height
		bottom_margin.add_theme_constant_override("margin_left", int(size.x - SIDE))
		bottom_margin.add_theme_constant_override("margin_right", 10)
	var filming := not film.is_empty()
	var learning: bool = school.on
	undo_btn.visible = progress.panel_on("takebacks") and not filming and not learning
	hint_btn.visible = not filming and not learning and game.vs_computer()   # two players: no help for either (LESSONS 2026-12-24)
	view_btn.visible = not filming and not view_2d
	more_btn.visible = not learning
	for b in film_buttons:
		b.visible = filming
	for row in rows:
		row.visible = not learning
	move_line.visible = (progress.panel_on("moves") or filming) and not learning
	eval_bar.visible = progress.panel_on("eval") and not learning
	school.show_parts()
	var area: Rect2
	if wide:                       # rows, moves and the bar in the left column, under the title
		var w := SIDE - 12.0
		rows[0].position = Vector2(6, 116)
		rows[0].size = Vector2(w, 156)
		var low := size.y - 12.0
		rows[1].size = Vector2(w, 156)
		rows[1].position = Vector2(6, low - 156.0)
		low -= 162.0
		if eval_bar.visible:
			eval_bar.size = Vector2(w - 8.0, 22)
			eval_bar.position = Vector2(10, low - 24.0)
			low -= 30.0
		move_line.position = Vector2(6, 278)
		move_line.size = Vector2(w, maxf(30.0, low - 282.0))
		area = Rect2(SIDE / size.x, 0.02, 1.0 - 2.0 * SIDE / size.x, 0.96)
		if learning:               # the lesson's words take the column
			school.place_words(Rect2(10, 122, w - 6.0, size.y - 134.0))
	else:                          # from the board down: my row, the bar, the moves, the buttons
		var w := minf(size.x, 900.0)
		var x0 := (size.x - w) * 0.5
		rows[0].position = Vector2(x0, 122)
		rows[0].size = Vector2(w, 42)
		var low := size.y - 118.0
		if move_line.visible:
			low -= 34.0
			move_line.position = Vector2(x0, low)
			move_line.size = Vector2(w, 34)
		if eval_bar.visible:
			low -= 28.0
			eval_bar.position = Vector2(x0 + 14.0, low + 2.0)
			eval_bar.size = Vector2(w - 28.0, 22)
		low -= 44.0
		rows[1].position = Vector2(x0, low)
		rows[1].size = Vector2(w, 42)
		area = Rect2(0.0, 166.0 / size.y, 1.0, (low - 168.0) / size.y)
		if learning:               # the board, then the lesson's words, then the buttons
			var wh: float = school.words_height(w - 28.0)
			var base := size.y - 122.0
			school.place_words(Rect2(x0 + 14.0, base - wh, w - 28.0, wh))
			area = Rect2(0.0, 118.0 / size.y, 1.0, maxf(120.0, base - wh - 126.0) / size.y)
	if not _show:
		world.area = area
	# the flat board is a square with upright edges: beside the title it must start further right, or under it
	var fr := Rect2(area.position * size, area.size * size)
	if wide:
		var under := Rect2(SIDE, 122.0, size.x - 2.0 * SIDE, size.y - 130.0)
		var beside := Rect2(SIDE + 150.0, size.y * 0.02, size.x - 2.0 * SIDE - 150.0, size.y * 0.96)
		fr = under if minf(under.size.x, under.size.y) > minf(beside.size.x, beside.size.y) else beside
	flat.position = fr.position.floor()
	flat.size = fr.size.floor()
	_fill_rows()

const SIDE := 215.0

func _wide() -> bool:
	return size.x > size.y * 1.2

func _label(fs: int, ink: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", fs)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_color_override("font_color", ink)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("outline_size", 8)
	return l

## A bare button (STANDARDS §19f): its text, no box.
func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(96, 88)
	b.add_theme_font_size_override("font_size", 32)
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	b.add_theme_constant_override("outline_size", 8)
	b.add_theme_color_override("font_color", INK)
	b.add_theme_color_override("font_hover_color", Carousel.ACCENT)
	b.add_theme_color_override("font_pressed_color", Carousel.ACCENT)
	b.add_theme_color_override("font_disabled_color", Color(INK, 0.35))
	b.pressed.connect(action)
	my_buttons.append(b)
	return b

## On a card only the main action (the first button) keeps its box (§19f).
func _bare_dialog(dialog: Control) -> void:
	var box := _dialog_box(dialog)
	var first := true
	for c in box.get_children():
		if c is Button:
			if not first:
				HomeKit.bare_button(c, INK)
			first = false

func _dialog_box(dialog: Control) -> Node:
	return dialog.get_meta("box") as Node

func _dialog_title(dialog: Control) -> Label:
	return _dialog_box(dialog).get_child(0) as Label

func _on_pause() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

# ---------- the picture round the board ----------

## Dusk behind the board: a red horizon, a low moon, a line of far hills with two castles.
func paint_sky(c: Control) -> void:
	var s := c.size
	var top := Color("0a0918")
	var mid := Color("33203f")
	var red := Color("7d3436")
	var low := Color("0b0a14")
	if skull:                      # Skull mode: a cold night with a neon edge
		top = Color("04050d")
		mid = Color("1b1246")
		red = Color("6a1a86")
		low = Color("05060f")
	var y0 := s.y * 0.16
	var y1 := s.y * 0.30
	for band in [[0.0, y0, top, mid], [y0, y1, mid, red], [y1, s.y * 0.62, Color("1a1524"), low], [s.y * 0.62, s.y, low, low]]:
		c.draw_polygon(PackedVector2Array([Vector2(0, band[0]), Vector2(s.x, band[0]), Vector2(s.x, band[1]), Vector2(0, band[1])]),
			PackedColorArray([band[2], band[2], band[3], band[3]]))
	var u := minf(s.x, s.y * 1.3)
	var base := y1 + u * 0.02          # below the lowest hill, or the outline crosses itself
	var hills := PackedVector2Array([Vector2(0, base)])
	for i in 41:
		var x := i / 40.0
		hills.append(Vector2(x * s.x, y1 - u * (0.020 + 0.018 * sin(x * 9.0) + 0.010 * sin(x * 23.0 + 1.0))))
	hills.append(Vector2(s.x, base))
	c.draw_colored_polygon(hills, Color("1a1524"))
	for k in [[0.16, 1.0], [0.84, 0.75]]:
		var o := Vector2(k[0] * s.x, y1 - u * 0.03)
		var w: float = u * 0.022 * k[1]
		for t in [[-2.2, 3.6], [-1.0, 2.4], [0.2, 4.6], [1.4, 2.8]]:
			c.draw_rect(Rect2(o.x + t[0] * w, o.y - t[1] * w, w * 0.95, t[1] * w + u * 0.03), Color("1a1524"))
			for m in 2:
				c.draw_rect(Rect2(o.x + t[0] * w + m * w * 0.6, o.y - t[1] * w - w * 0.3, w * 0.35, w * 0.4), Color("1a1524"))
		c.draw_rect(Rect2(o.x + 0.55 * w, o.y - 3.6 * w, w * 0.22, w * 0.4), Color("ffb84d"))

## The film's buttons: triangles and bars.
func _draw_film(b: Button, kind: String) -> void:
	var c := b.size * 0.5
	var ink := Carousel.ACCENT if b.is_hovered() or kind == "play" else INK     # the one that plays is gold and bigger
	var h := 21.0 if kind == "play" else 14.0
	var marks: Array = []          # [x offset, way: -1 / 1 a triangle pointing there, 0 a bar]
	match kind:
		"first": marks = [[-13.0, 0], [6.0, -1]]
		"back": marks = [[0.0, -1]]
		"play": marks = [[-8.0, 0], [8.0, 0]] if not film.is_empty() and film.get("auto", false) else [[2.0, 1]]
		"on": marks = [[0.0, 1]]
		"last": marks = [[-6.0, 1], [13.0, 0]]
	for pass_no in 2:                  # a dark edge first, then the mark
		var grow := 3.0 if pass_no == 0 else 0.0
		var col := Color(0, 0, 0, 0.7) if pass_no == 0 else ink
		for m in marks:
			var x: float = c.x + m[0]
			if int(m[1]) == 0:
				b.draw_rect(Rect2(x - 3.0 - grow, c.y - h - grow, 6.0 + grow * 2.0, (h + grow) * 2.0), col)
			else:
				var w: float = h * 0.8 * m[1]
				b.draw_colored_polygon(PackedVector2Array([Vector2(x - w - grow * m[1], c.y - h - grow * 1.6),
					Vector2(x + w + grow * 1.6 * m[1], c.y), Vector2(x - w - grow * m[1], c.y + h + grow * 1.6)]), col)

func _draw_pause(b: Button) -> void:
	var c := b.size * 0.5
	for dx in [-11.0, 5.0]:
		b.draw_rect(Rect2(c.x + dx - 2.0, c.y - 17.0, 10.0, 34.0), Color(0, 0, 0, 0.6))
		b.draw_rect(Rect2(c.x + dx, c.y - 15.0, 6.0, 30.0), Color.WHITE)

## Each army's row: its clock, the pieces it has lost, how far it is ahead. Then the moves and the bar.
func _fill_rows() -> void:
	if rows.size() < 2 or game == null:
		return
	var lead: int = engine.material(E.WHITE) - engine.material(E.BLACK)
	var shown: bool = playing or not moves.is_empty() or not film.is_empty()
	for i in 2:
		var army: int = -game.side if i == 0 else game.side
		var row: Hud.SideRow = rows[i]
		row.show_fallen = shown and progress.panel_on("captured")
		row.fallen = engine.lost_pieces(army)
		row.light = army > 0
		row.look = World.sign_look(army)
		row.lead = maxi(0, lead * army)
		row.queue_redraw()
	_clock_key = ""
	_fill_clocks()
	move_line.sans = game.sans if shown else []
	move_line.first_ply = 0 if game.first_to_move() == E.WHITE else 1
	move_line.queue_redraw()
	_fill_eval()

## The clocks show when the game has a time limit. Redrawn only when a second passes or the turn changes.
func _fill_clocks() -> void:
	var on: bool = progress.panel_on("clocks") and game.clock_limit > 0 and (playing or not moves.is_empty())
	var key := ""
	for i in 2:
		var army: int = -game.side if i == 0 else game.side
		var row: Hud.SideRow = rows[i]
		var secs: float = game.clocks[army]
		row.clock = Hud.T.clock_text(secs, true) if on else ""
		row.running = playing and engine.current_player == army and not moves.is_empty()
		row.low = secs <= LOW_TIME
		key += "%s%s|" % [row.clock, row.running]
	if key != _clock_key:
		_clock_key = key
		for row in rows:
			row.queue_redraw()

## Worked out once per position (a tap that only picks a piece changes nothing).
func _fill_eval() -> void:
	if not eval_bar.visible:
		return
	var key: String = engine.position_key() + str(engine.game_over)
	if key != _eval_key:
		_eval_key = key
		_evaluation = engine.evaluation(120)
	eval_bar.score = float(_evaluation.get("score", 0.0))
	eval_bar.mate = int(_evaluation.get("mate", 0))
	eval_bar.over = int(_evaluation.get("over", 99)) if engine.game_over else 99
	eval_bar.flipped = game.side == E.BLACK
	eval_bar.queue_redraw()

# ---------- options ----------

func _add_options(body: VBoxContainer) -> void:
	body.add_child(home.section("Board view"))
	body.add_child(home.choice_row(["3D", "2D"], 1 if view_2d else 0, _pick_view))
	body.add_child(home.section("Animation"))
	body.add_child(home.choice_row(ANIMS, anim_mode(), _pick_anim))
	body.add_child(home.section("Your color"))
	body.add_child(Carousel.Swatches.new(self))
	body.add_child(home.section("Fights"))
	body.add_child(home.choice_row(["Full-length", "Short"], 0 if full_fights else 1, _pick_fights))
	body.add_child(home.section("Fight camera"))
	body.add_child(home.choice_row(["Off", "On"], 1 if fight_camera else 0, _pick_camera))
	body.add_child(home.section("Piece signs"))
	body.add_child(home.choice_row(["Off", "On"], 1 if signs else 0, _pick_signs))
	body.add_child(home.section("Clock"))      # all twelve; the CLOCK slide has the four usual ones
	var group := ButtonGroup.new()
	for r in 3:
		var names: Array = []
		for i in 4:
			names.append(clock_name(r * 4 + i))
		var row: HBoxContainer = home.choice_row(names, -1, _pick_clock_row.bind(r))
		for i in 4:
			var b: Button = row.get_child(i)
			b.button_group = group
			b.button_pressed = r * 4 + i == clock
		body.add_child(row)
	body.add_child(home.section("Show"))
	for key in Progress.PANELS:
		body.add_child(HomeKit.label(tr(Progress.PANEL_NAMES[key]), 24, HomeKit.WHITE, true))
		body.add_child(home.choice_row(["On", "Off"], 0 if progress.panel_on(key) else 1, _pick_panel.bind(key)))

## "3+2": minutes each + seconds added after every move.
func clock_name(i: int) -> String:
	var p: Array = CLOCK_PRESETS[clampi(i, 0, CLOCK_PRESETS.size() - 1)]
	return tr("No limit") if p[0] == 0 else "%d+%d" % [p[0] / 60, p[1]]

func pick_clock(i: int) -> void:
	clock = clampi(i, 0, CLOCK_PRESETS.size() - 1)
	_save_prefs()

func _pick_clock_row(i: int, r: int) -> void:
	pick_clock(r * 4 + i)

## The set on the 3D board (chess_3d_sets.gd): the one the player uses, or one being tried for a game.
var set_on := ""

func set_wanted() -> String:
	var id: String = progress.set_id()
	return id if Sets.has(id) else Sets.BASIC

## Puts a set on the board: its figures, its army colours (the player's own colour only where the set takes one),
## its board.
func apply_set(id: String = "") -> void:
	if id == "" or not Sets.has(id):
		id = set_wanted()
	if world == null:
		return
	if id != set_on:
		set_on = id
		world.use_set(Sets.kit(id))
	_paint()
	apply_look()

## One game against the computer with a set the player has not got (the SETS card): the next game or the Landing
## puts their own back.
func try_set(id: String) -> void:
	_trial_next = id
	home.play_now(_try_start)

func _try_start() -> void:
	last_mode = "cpu"
	_start({"mode": "cpu", "level": level, "side": side, "clock_limit": 0, "increment": 0})
	if trial_set != "":
		home.help_toast(tr("Trying the %s set for this game") % Sets.text(Sets.manifest(trial_set)), 3.0)

## Skull mode, from the kit (the Landing's badge, Options > Look).
func _set_skin(skin: String) -> void:
	skull = skin == "voodoo"
	apply_look()

## The board's look in both views: the one picked in the shop, or the neon board in Skull mode.
func apply_look() -> void:
	if flat == null or world == null:
		return
	flat.voodoo = skull
	flat.board_style = Styles.VOODOO_BOARD if skull else Styles.board(progress.board_id())
	flat.piece_style = Styles.VOODOO_PIECES if skull else Styles.pieces(progress.pieces_id())
	flat.queue_redraw()
	var own: Dictionary = World.Figure.kit.get("board", {})
	if skull:
		world.set_board_look(Styles.VOODOO_BOARD, true)
	elif own.has("light") and own.has("dark"):      # a set that brings its own board
		world.set_board_look(own)
	else:      # Classic Wood is the board as it was built
		world.set_board_look({} if progress.board_id() == "wood" else Styles.board(progress.board_id()))
	backdrop.queue_redraw()

## 3D or 2D. The position goes over to the other view as it stands; a move still on its way arrives first.
func _pick_view(i: int) -> void:
	if view_2d == (i == 1):
		return
	if stage.busy():
		stage.finish()
	view_2d = i == 1
	_save_prefs()
	_apply_view()
	if not _show:
		stage.interactive = true
		stage.flipped = game.side == E.BLACK
		stage.show_board(engine.board)
		_fit()
		_refresh()

## Which view is drawn and gets the taps. The 3D picture is not made at all while the flat board is up.
func _apply_view() -> void:
	var two: bool = view_2d and not _show
	flat.visible = two
	view_box.visible = not two and not _veiled
	if not _warming and not (_veiled and _unveiling):      # until then warm_start.gd says when the board is drawn
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED if two else SubViewport.UPDATE_ALWAYS
	world.process_mode = Node.PROCESS_MODE_DISABLED if two else (Node.PROCESS_MODE_ALWAYS if _show else Node.PROCESS_MODE_INHERIT)
	touch.mouse_filter = Control.MOUSE_FILTER_IGNORE if two else Control.MOUSE_FILTER_STOP
	flat.set_coords(progress.panel_on("coords"))

## 0 full, 1 fast, 2 off. Until the player picks one it follows the hub's Reduce motion.
func anim_mode() -> int:
	if anim >= 0:
		return anim
	var st = get_node_or_null("/root/Settings")
	return 2 if st != null and "reduce_motion" in st and st.reduce_motion else 0

func _pick_anim(i: int) -> void:
	anim = clampi(i, 0, 2)
	_save_prefs()
	_apply_anim()

## The Landing's battle always runs at full speed.
func _apply_anim() -> void:
	var a := 0 if _show else anim_mode()
	for s in [world, flat]:
		s.pace = FAST if a == 1 else 1.0
		s.plain = a == 2

func _pick_panel(i: int, key: String) -> void:
	progress.set_panel(key, i == 0)
	world.set_coords(progress.panel_on("coords"))
	flat.set_coords(progress.panel_on("coords"))
	_fit()
	_refresh()

func pick_color(i: int) -> void:
	color = i
	_paint()
	_save_prefs()
	_sfx("tap")

func _paint() -> void:
	if bool(World.Figure.kit.get("recolour", true)):      # else the set's own two armies stay as they are
		world.paint(color, game.side if playing else side)
	_fill_rows()

func _pick_fights(i: int) -> void:
	full_fights = i == 0
	world.full_fights = full_fights
	_save_prefs()

func _pick_camera(i: int) -> void:
	fight_camera = i == 1
	world.fight_camera = fight_camera
	_save_prefs()

func _pick_signs(i: int) -> void:
	signs = i == 1
	world.set_signs(signs)
	_save_prefs()

func _load_prefs() -> void:
	var d = SaveUtil.read(PREFS_PATH)
	if d is Dictionary:
		level = clampi(int(d.get("level", 1)), 0, 2)
		side = E.BLACK if int(d.get("side", 1)) < 0 else E.WHITE
		color = clampi(int(d.get("color", 0)), 0, World.Figure.COLORS.size() - 1)
		full_fights = bool(d.get("fights", true))
		fight_camera = bool(d.get("camera", true))
		signs = bool(d.get("signs", false))
		last_mode = "local" if str(d.get("mode", "cpu")) == "local" else "cpu"
		clock = clampi(int(d.get("clock", 0)), 0, CLOCK_PRESETS.size() - 1)
		view_2d = int(d.get("view", 0)) == 1
		skull = bool(d.get("skull", false))
		anim = clampi(int(d.get("anim", -1)), -1, 2)

func _save_prefs() -> void:
	SaveUtil.write(PREFS_PATH, {"level": level, "side": side, "color": color, "fights": full_fights, "camera": fight_camera,
		"signs": signs, "mode": last_mode, "clock": clock, "view": 1 if view_2d else 0, "anim": anim, "skull": skull})

# ---------- the Landing's battle ----------

func show_start() -> void:
	if _show:
		return
	_stop_thinking()
	playing = false
	if stage.busy():
		stage.finish()
	school.stop()
	_show = true
	trial_set = ""
	_trial_next = ""
	apply_set()
	_apply_view()
	_apply_anim()
	world.process_mode = Node.PROCESS_MODE_ALWAYS   # the kit pauses the tree while the Landing is up
	process_mode = Node.PROCESS_MODE_ALWAYS
	stage.interactive = false
	stage.flipped = false
	world.full_fights = true
	world.fight_camera = false
	world.lazy = 1
	stage.legal = []
	world.set_view(0.55, 0.62)
	world.spin = 0.05
	_show_deal()

func _show_deal() -> void:
	_show_game = Match.new()
	_show_game.start({"mode": "local"})
	for i in SHOW_FROM:
		_show_game.play_uci(SHOW[i])
	_show_at = SHOW_FROM
	_show_wait = 1.4
	stage.show_board(_show_game.engine.board)
	stage.set_marks({})

func show_stop() -> void:
	if not _show:
		return
	_show = false
	world.process_mode = Node.PROCESS_MODE_INHERIT
	_apply_view()
	_apply_anim()
	process_mode = Node.PROCESS_MODE_INHERIT
	stage.interactive = true
	world.spin = 0.0
	world.full_fights = full_fights
	world.fight_camera = fight_camera
	_fit()

# ---------- a first start ----------

## The board is built: its shaders are made on the side, then it is shown (see `warm`).
func _warm_take() -> void:
	if not _warming:
		return
	world.stand_ins()
	world.held = true
	view_box.visible = false
	warm.finished.connect(_warm_done)
	warm.take(world, [view])
	if not warm.busy:                  # it could not after all
		_warm_done()

func _warm_done() -> void:
	if not _warming:
		return
	_warming = false
	world.held = false
	world.drop_stand_ins()
	if veil != null:
		veil.queue_free()
		veil = null
	_apply_view()
	if _veiled:
		_unveil_soon()
	get_tree().call_group(WAIT_GROUP, "queue_redraw")

## The view is drawn for a moment before its picture is shown (see `_veiled`).
func _unveil_soon() -> void:
	if _unveiling:
		return
	_unveiling = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_tree().create_timer(0.15, true).timeout.connect(_unveil)      # counts while the Landing pauses the game too

func _unveil() -> void:
	_veiled = false
	_apply_view()
	get_tree().call_group(WAIT_GROUP, "queue_redraw")

## For the picture tools: the board is there.
func review_ready() -> bool:
	return not _warming

## While the board is being prepared: a line and a bar where it will stand (`c` = whoever draws the place: the Veil
## during a game, the Landing's own picture, which lies over it).
const WAIT_GROUP := "chess_3d_wait"
const WAIT_NOTE_S := 3.0
var _wait_t := 0.0
var _wait_most := 0.0
func draw_wait(c: Control) -> void:
	if not _warming or _wait_t < 0.5:              # a later start is through before anybody could read it
		return
	var font := c.get_theme_default_font()
	var a: Rect2 = world.area
	var mid := (a.position + a.size * 0.5) * c.size
	var w := clampf(a.size.x * c.size.x * 0.8, 200.0, 520.0)
	var fade := clampf((_wait_t - 0.5) * 3.0, 0.0, 1.0)
	var ink := Color(DIM, fade)
	var text := tr("Setting up the board…")
	var fs := 32
	while fs > 18 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		fs -= 2
	c.draw_string(font, Vector2(mid.x - w * 0.5, mid.y - 22.0), text, HORIZONTAL_ALIGNMENT_CENTER, w, fs, ink)
	_wait_most = maxf(_wait_most, warm.progress())
	c.draw_rect(Rect2(mid.x - w * 0.5, mid.y, w, 12.0), Color(0, 0, 0, 0.55 * fade))
	c.draw_rect(Rect2(mid.x - w * 0.5, mid.y, w * _wait_most, 12.0), ink)
	if _wait_t > WAIT_NOTE_S:
		c.draw_multiline_string(font, Vector2(mid.x - w * 0.5, mid.y + 46.0), tr("The first time takes longest. After that it is quick."),
			HORIZONTAL_ALIGNMENT_CENTER, w, 21, 3, Color(INK, 0.85 * clampf((_wait_t - WAIT_NOTE_S) * 3.0, 0.0, 1.0)))

## Covers everything under the menus while the board is being prepared, so no tap reaches a board nobody sees.
class Veil extends Control:
	var g

	func _init(game) -> void:
		g = game
		process_mode = Node.PROCESS_MODE_ALWAYS      # the Landing pauses the game
		mouse_filter = Control.MOUSE_FILTER_STOP
		add_to_group(g.WAIT_GROUP)

	func _process(dt: float) -> void:
		g._wait_t += dt
		get_tree().call_group(g.WAIT_GROUP, "queue_redraw")

	func _draw() -> void:
		g.draw_wait(self)

func _process(dt: float) -> void:
	if _warming:
		if _veiled and not warm.hidden():      # the board is being drawn now, a few kinds of thing a frame
			_unveil_soon()
		return
	if not _show:
		_run_clock(dt)
		return
	if stage.busy():
		return
	_show_wait -= dt
	if _show_wait > 0.0:
		return
	if _show_at >= SHOW.size():
		_show_deal()
		return
	stage.play(_show_game.play_uci(SHOW[_show_at]))
	_show_at += 1
	_show_wait = 0.7 if _show_at < SHOW.size() else 3.0

# ---------- a game ----------

## The time of the side to move runs while nothing moves on the board: a fight costs nobody time.
func _run_clock(dt: float) -> void:
	if not playing or stage.busy():
		return
	var p := engine.current_player
	var before: float = game.clocks[p]
	game.tick(dt)
	if game.clock_limit > 0 and game.clocks[p] <= LOW_TIME and int(ceil(before)) != int(ceil(game.clocks[p])) and game.human_to_move():
		_sfx("tick")
	_fill_clocks()

## Against the computer, at this level (the army and the clock are the last ones picked).
func start_cpu(lv: int) -> void:
	level = clampi(lv, 0, 2)
	last_mode = "cpu"
	_save_prefs()
	_new_game()

func pick_army(army: int) -> void:
	side = E.BLACK if army < 0 else E.WHITE
	_save_prefs()

## Two players on one phone: White sits at the bottom.
func start_two() -> void:
	last_mode = "local"
	_save_prefs()
	_new_game()

## What PLAY on the Landing starts when no game is saved.
func quick_text() -> String:
	var text := tr("2 Players") if last_mode == "local" else tr(LEVELS[level])
	return text + (" · " + clock_name(clock) if clock > 0 else "")

func _new_game() -> void:
	var p: Array = CLOCK_PRESETS[clampi(clock, 0, CLOCK_PRESETS.size() - 1)]
	_start({"mode": last_mode, "level": level, "side": side if last_mode == "cpu" else E.WHITE,
		"clock_limit": p[0], "increment": p[1] if p[0] > 0 else 0})

## The same kind of game again: its mode, level, army and clock. The game it replaces is gone.
func _restart() -> void:
	if not film.is_empty():
		_film_step(-100000)
		return
	if school.on:
		school.retry()
		return
	if slot_id != "":
		shelf.drop(slot_id)
	_start({"mode": game.mode, "level": game.level, "side": game.side, "clock_limit": game.clock_limit, "increment": game.increment})

## A pasted position (My Games): against the computer at a level, or -1 = two players.
func start_position(fen: String, lv: int) -> void:
	var p: Array = CLOCK_PRESETS[clampi(clock, 0, CLOCK_PRESETS.size() - 1)]
	_start({"mode": "cpu" if lv >= 0 else "local", "level": lv if lv >= 0 else level, "side": side if lv >= 0 else E.WHITE,
		"fen": fen, "clock_limit": p[0], "increment": p[1] if p[0] > 0 else 0})

## A new game. The one on the board before it, if still going, stays among the ongoing games.
func _start(cfg: Dictionary) -> void:
	if shelf.full(_start.bind(cfg)):
		return
	_stop_thinking()
	slot_id = ""
	film = {}
	_counted = false
	trial_set = _trial_next
	_trial_next = ""
	_quiet = true
	game.start(cfg)
	_quiet = false
	_begin_play()

## A lesson board: the match starts from its position, nobody's clock runs, nothing is saved or counted.
func begin_lesson_board(fen: String) -> void:
	_stop_thinking()
	film = {}
	slot_id = ""
	_counted = true
	trial_set = ""
	_quiet = true
	game.start({"mode": "local", "fen": fen, "free": true, "side": E.WHITE})
	_quiet = false
	show_stop()
	apply_set()
	_apply_view()
	_apply_anim()
	for d in [end_dialog, promo_dialog, more_dialog, ask_dialog, film_dialog, lesson_dialog]:
		d.visible = false
	_film_timer.stop()
	pending = []
	hint = []
	picked = NONE
	playing = true
	stage.interactive = true
	stage.flipped = false
	_paint()
	world.set_signs(signs)
	stage.show_board(engine.board)
	eye = 0
	world.home_view()
	_fit()
	_refresh()

## A wrong lesson move was taken back: the pieces stand as before it.
func lesson_board_back() -> void:
	picked = NONE
	hint = []
	stage.show_board(engine.board)
	_refresh()

## The lesson is done: what it earned, and where to next.
func show_lesson_end(text: String, nxt: Dictionary) -> void:
	_dialog_title(lesson_dialog).text = tr(school.lesson.title)
	lesson_dialog.get_meta("message_label").text = text
	var first: Button = null
	for c in _dialog_box(lesson_dialog).get_children():
		if c is Button and first == null:
			first = c
	if first != null:
		first.visible = not nxt.is_empty()
		first.text = (tr("Next: %s") % tr(nxt.title)) if not nxt.is_empty() else ""
	lesson_dialog.set_meta("next", str(nxt.get("id", "")))
	lesson_dialog.visible = true

func _next_lesson() -> void:
	var id := str(lesson_dialog.get_meta("next", ""))
	if id != "":
		school.start(id)

func _back_to_lessons() -> void:
	reopen_lessons = true
	home.go_home()

func _begin_play() -> void:
	show_stop()
	school.stop()
	apply_set(trial_set)
	_apply_view()
	_apply_anim()
	for d in [end_dialog, promo_dialog, more_dialog, ask_dialog, film_dialog, lesson_dialog]:
		d.visible = false
	_film_timer.stop()
	pending = []
	hint = []
	picked = NONE
	playing = not engine.game_over
	stage.interactive = true
	stage.flipped = game.side == E.BLACK
	_paint()
	world.set_signs(signs)
	world.set_coords(progress.panel_on("coords"))
	flat.set_coords(progress.panel_on("coords"))
	stage.show_board(engine.board)
	eye = 0
	world.home_view()
	_fit()
	_refresh()
	_save_game()
	_maybe_computer()

func _my_turn() -> bool:
	if school.on and (school.busy or school.solved):
		return false
	return playing and game.human_to_move() and not stage.busy() and pending.is_empty()

func _refresh() -> void:
	title_label.text = tr(LEVELS[game.level]) if game.vs_computer() else tr("2 Players")
	var text := ""
	if not film.is_empty():
		var e: Dictionary = film.entry
		title_label.text = "%s – %s" % [str(e.get("white", "")), str(e.get("black", ""))]
		text = tr("Move %d of %d") % [moves.size(), film.ucis.size()] + " · " + str(e.get("result", "*"))
	elif school.on:
		title_label.text = tr(school.lesson.title)
		text = school.head()
	elif engine.game_over:
		text = tr("Game over")
	elif game.computer_to_move():
		text = tr("The enemy is thinking...")
	elif engine.is_in_check(game.to_move()):
		text = tr("Check! Save your king")
	elif game.vs_computer():
		text = tr("Your move")
	else:
		text = tr("White to move") if game.to_move() == E.WHITE else tr("Black to move")
	if not hint.is_empty() and not school.on and film.is_empty():
		match hint_into:               # the glowing squares cannot say this
			E.KNIGHT: text = tr("Hint: make the pawn a knight")
			E.ROOK: text = tr("Hint: make the pawn a rook")
			E.BISHOP: text = tr("Hint: make the pawn a bishop")
	state_label.text = text
	_fit_lines()
	undo_btn.disabled = game.takeback_size() == 0
	more_btn.disabled = not playing and film.is_empty()
	for b in film_buttons:
		b.queue_redraw()
	if not stage.busy():           # the fallen pieces and the lead follow the board: not before the blow has landed
		_fill_rows()
	var marks := {}
	if not moves.is_empty():
		var m := E.parse_uci(moves[-1])
		marks[m.from] = World.Mark.LAST
		marks[m.to] = World.Mark.LAST
	if not hint.is_empty():
		marks[hint[0]] = World.Mark.HINT
		marks[hint[1]] = World.Mark.HINT
	if school.on:
		marks.erase(E.parse_uci(moves[-1]).from if not moves.is_empty() else NONE)   # a lesson shows no trail, only where the piece now stands
		for name in school.stars:
			marks[E.square_from_name(name)] = World.Mark.STAR
		if not hint.is_empty():
			marks[hint[0]] = World.Mark.HINT
			marks[hint[1]] = World.Mark.HINT
	stage.legal = []
	if picked != NONE:
		marks[picked] = World.Mark.PICKED
		for m in engine.legal_moves_for(picked.x, picked.y):
			if marks.get(m.to, 0) != World.Mark.STAR:      # a star stays a star
				marks[m.to] = World.Mark.RING if m.is_capture else World.Mark.DOT
			stage.legal.append(m.to)
	if not stage.busy() and engine.is_in_check(engine.current_player):
		var k := engine.find_king(engine.current_player)
		if k != picked:
			marks[k] = World.Mark.CHECK
	stage.set_marks(marks)

## Also on every resize: the hub's text size shrinks the screen a few frames after the scene starts, and a line
## fitted before that stayed too big (a lesson's line was cut at both ends at text size 1.4).
func _fit_lines() -> void:
	if state_label == null or title_label == null:
		return
	Carousel.Base.fit(state_label, 27, _line_room(state_label))
	Carousel.Base.fit(title_label, 38, _line_room(title_label))

## How wide a line at the top may be: the label's own width once it is laid out (with bigger text, or the clocks
## beside it, that is less than the screen's width minus the pause button; a lesson's line was cut at both ends).
func _line_room(l: Control) -> float:
	var w := 215.0 if _wide() else maxf(120.0, size.x - 232.0)
	return minf(w, l.size.x - 8.0) if l.size.x > 60.0 else w

func _on_square(sq: Vector2i) -> void:
	if _warming or not _my_turn():
		return
	if picked != NONE and sq in stage.legal:
		if engine.is_promotion_move(picked, sq):
			pending = [picked, sq]
			promo_dialog.visible = true
			return
		_apply(picked, sq, E.QUEEN)
		return
	if sq != NONE and sq != picked and engine.owner_of(engine.board[sq.x][sq.y]) == game.to_move():
		picked = sq
		SoundLib.play(self, "sword/draw_rpg", -14.0, "game", 1.2)
		_buzz(10)
	else:
		picked = NONE
	_refresh()

func _promote(into: int) -> void:
	promo_dialog.visible = false
	if pending.size() == 2:
		var p := pending
		pending = []
		_apply(p[0], p[1], into)

## Every move of a game goes through here, the player's and the computer's: the match plays it and tells.
func _apply(from: Vector2i, to: Vector2i, into: int) -> void:
	if school.on:
		school.move(from, to, into)
		return
	game.play(from, to, into)

## The match's word that a move was made: the view stages it, the screen follows.
func _on_turn(t: Dictionary) -> void:
	picked = NONE
	hint = []
	if not film.is_empty() or school.on:   # a game being watched, a lesson board: nothing is counted or saved
		stage.play(t)
		_refresh()
		return
	if info and game.vs_computer() and int(t.side) == game.side and not Match.event_of(t, "capture").is_empty():
		info.add("Captures")
	stage.play(t)
	if engine.game_over:
		playing = false
	else:
		_save_game()
	_refresh()
	_maybe_computer()          # thinks while the figures still walk and fight

## Every end of a game. One that came with a move is staged by the view first (see _on_settled); time running
## out, giving up and an agreed draw show at once (the beaten king still falls).
func _on_ended(winner: int, reason: String) -> void:
	if not film.is_empty() or school.on:
		return
	playing = false
	_stop_thinking()
	shelf.drop(slot_id)            # its slot is free; RESUME opens the most recent game still going
	slot_id = ""
	for d in [promo_dialog, more_dialog, ask_dialog]:
		d.visible = false
	pending = []
	if reason in MOVE_ENDS:
		return
	picked = NONE
	hint = []
	if winner != 0:
		stage.give_up(winner)
	_refresh()
	if not stage.busy():
		_finish_game()

func _on_settled() -> void:
	if _show:
		return
	_refresh()
	if not film.is_empty():
		if film.auto:
			_film_timer.start()
		return
	if school.on:
		school.settled()
		return
	if engine.game_over:
		_finish_game()
	elif not _reply.is_empty():
		_play_reply()

# ---------- the computer ----------

## The position jumped (a take-back): the figures stand anew.
func _on_rewound() -> void:
	if _quiet:
		return
	picked = NONE
	hint = []
	stage.show_board(engine.board)
	_refresh()

func _maybe_computer() -> void:
	if not playing or not game.computer_to_move() or _thinking:
		return
	_thinking = true
	_reply = {}
	_token += 1
	var copy = engine.clone()
	if OS.has_feature("web"):   # no threads in the browser build
		_think(copy, game.level, randi(), _token)
		return
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()
	_thread = Thread.new()
	_thread.start(_think.bind(copy, game.level, randi(), _token))

func _think(copy, lv: int, seed_value: int, token: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	_thought.call_deferred(copy.cpu_move(lv, r), token)

func _thought(mv: Dictionary, token: int) -> void:
	if token != _token:
		return
	_thinking = false
	if not playing or mv.is_empty() or not game.computer_to_move():
		return
	_reply = mv
	if not stage.busy():
		_play_reply()

func _play_reply() -> void:
	var mv := _reply
	_reply = {}
	_apply(mv.from, mv.to, int(mv.get("promo", E.QUEEN)))

func _stop_thinking() -> void:
	_token += 1
	_thinking = false
	_reply = {}

func _exit_tree() -> void:
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()

# ---------- undo, hint, camera ----------

## Back to the player's last turn: the match plays the game again from the start up to there.
func _on_undo() -> void:
	if pending.size() > 0 or game.takeback_size() == 0:
		return
	_stop_thinking()
	game.take_back()
	playing = true
	end_dialog.visible = false
	_sfx("back")
	_refresh()
	_save_game()
	_maybe_computer()

func _on_hint() -> void:
	if _my_turn() and hint.is_empty():
		home.try_help(_hint_now)

## The kit's help action (hint button, pause menu). False = not used up.
func _hint_now() -> bool:
	if school.on:              # a lesson's hint is its own, and free
		school.hint()
		return false
	if not _my_turn() or not game.vs_computer():
		return false
	var r := RandomNumberGenerator.new()
	r.seed = 7
	var mv: Dictionary = engine.clone().cpu_move(2, r)
	if mv.is_empty():
		return false
	helped = true
	hint = [mv.from, mv.to]
	hint_into = int(mv.get("promo", 0))
	picked = NONE
	_sfx("powerup")
	_refresh()
	_save_game()
	return true

## Three cameras; on one phone a fourth from the other player's seat.
func _on_view() -> void:
	eye = (eye + 1) % (3 if game.vs_computer() else 4)
	var yaw := PI if game.side == E.BLACK else 0.0
	match eye:
		0: world.home_view()
		1: world.set_view(yaw, 1.45)
		2: world.set_view(yaw + 0.6, 0.55, 1.15)
		3: world.set_view(yaw + PI, World.HOME_PITCH)

# ---------- more: a draw, giving up ----------

func _on_more() -> void:
	if not film.is_empty():
		film.auto = false
		film_dialog.visible = true
	elif playing and pending.is_empty():
		more_dialog.visible = true

# ---------- copying a game out, My Games ----------

## This game as an entry of My Games (also what its PGN is made from).
func _entry() -> Dictionary:
	var two := not game.vs_computer()
	var me := tr("You")
	var it := tr("Computer (%s)") % tr(LEVELS[game.level])
	return {"date": Time.get_date_string_from_system(),
		"white": tr("White") if two else (me if game.side == E.WHITE else it),
		"black": tr("Black") if two else (it if game.side == E.WHITE else me),
		"result": engine.result_token(), "reason": engine.result_reason, "fen": game.start_fen,
		"ucis": game.ucis.duplicate(), "sans": game.sans.duplicate(), "mode": game.mode,
		"cpu": -1 if two else game.level, "side": game.side}

func _copy_pgn() -> void:
	DisplayServer.clipboard_set(Shelf.pgn_for(film.entry if not film.is_empty() else _entry()))
	home.help_toast(tr("PGN copied: paste it into any chess app."))

func _copy_fen() -> void:
	DisplayServer.clipboard_set(engine.to_fen(moves.size() / 2 + 1))
	home.help_toast(tr("FEN copied: the position as one line of text."))

# ---------- the film: a finished game played again on the board ----------

func open_film(e: Dictionary) -> void:
	home.play_now(_begin_film.bind(e))

func _replay_last() -> void:
	_begin_film(_entry())

func _begin_film(e: Dictionary) -> void:
	_stop_thinking()
	trial_set = ""
	var fen := str(e.get("fen", ""))
	# the moves as "e2e4": kept with the game, or read from its notation (a pasted PGN)
	var probe := Match.new()
	probe.start({"mode": "local", "fen": fen})
	var u: Array = e.get("ucis", [])
	var sans: Array = e.get("sans", [])
	var by_uci: bool = not u.is_empty() and (sans.is_empty() or u.size() == sans.size())
	for i in (u if by_uci else sans).size():
		var m: Dictionary = E.parse_uci(str(u[i])) if by_uci else probe.engine.move_from_san(str(sans[i]))
		if m.is_empty() or probe.play(m.from, m.to, m.promo if int(m.promo) > 0 else E.QUEEN).is_empty():
			break
	film = {"entry": e, "ucis": probe.ucis.duplicate(), "auto": false}
	slot_id = ""
	_counted = true
	_quiet = true
	game.start({"mode": "local", "fen": fen, "side": E.BLACK if int(e.get("side", 1)) < 0 else E.WHITE})
	_quiet = false
	_begin_play()
	playing = false
	_refresh()

## To move `step` half-moves on. One step forward is played on the board, fights and all; anything else jumps.
func _film_go(step: int) -> void:
	if film.is_empty():
		return
	var at: int = moves.size()
	var to := clampi(at + step, 0, film.ucis.size())
	if to == at:
		film.auto = false
		_refresh()
		return
	if stage.busy():
		stage.finish()
	if to == at + 1:
		game.play_uci(str(film.ucis[at]))
	else:
		game.from_save({"mode": "local", "fen": game.start_fen, "side": game.side, "moves": film.ucis.slice(0, to)})

func _film_step(step: int) -> void:
	if not film.is_empty():
		film.auto = false
		_film_timer.stop()
		_film_go(step)

## ⏯: the game plays itself, a move after each fight; again to stop. From the end it starts over.
func _film_toggle() -> void:
	if film.is_empty():
		return
	film.auto = not film.auto
	if not film.auto:
		_film_timer.stop()
		return
	if moves.size() >= film.ucis.size():
		_film_go(-100000)
	_film_go(1)

func _film_next() -> void:
	if not film.is_empty() and film.auto:
		_film_go(1)

## A question with one answer that acts: `title` in big, `text` under it.
func _ask(title: String, text: String, yes: String, action: Callable) -> void:
	_dialog_title(ask_dialog).text = title
	ask_dialog.get_meta("message_label").text = text
	_ask_btn.text = yes
	_ask_yes = action
	ask_dialog.visible = true

func _ask_done() -> void:
	var action := _ask_yes
	_ask_yes = Callable()
	if action.is_valid():
		action.call()

## Who gives up from this phone: the player against the computer, else the side to move.
func _on_resign() -> void:
	if not playing:
		return
	var who: int = game.side if game.vs_computer() else game.to_move()
	var text := tr("The enemy wins this game.")
	if not game.vs_computer():
		text = tr("White gives up: Black wins.") if who == E.WHITE else tr("Black gives up: White wins.")
	_ask(tr("Resign?"), text, tr("🏳 Resign"), game.resign.bind(who))

## The computer takes a draw when it stands worse, or late in a level game. Two players agree between themselves.
func _on_draw() -> void:
	if not playing:
		return
	if not game.vs_computer():
		_ask(tr("A draw?"), tr("Do both players agree to a draw?"), tr("½ Draw"), game.agree_draw)
		return
	var mine: float = float(engine.evaluation(150).get("score", 0.0)) * game.side
	if mine >= 1.0 or (game.sans.size() >= 60 and absf(mine) <= 0.3):
		game.agree_draw()
	else:
		home.help_toast(tr("The enemy declines the draw: it wants to fight on."))

# ---------- the end ----------

func _finish_game() -> void:
	if end_dialog.visible or not engine.game_over:
		return
	var w: int = engine.winner
	var two := not game.vs_computer()
	var won := w == game.side and not two
	var title := tr("It's a draw")
	if w != 0:
		title = (tr("White wins!") if w == E.WHITE else tr("Black wins!")) if two else (tr("Victory!") if won else tr("Defeat"))
	var why := ""
	match engine.result_reason:
		"checkmate": why = tr("Checkmate.") if two else (tr("Checkmate: the enemy king has fallen.") if won else tr("Checkmate: your king has fallen."))
		"stalemate": why = tr("Stalemate: no legal move is left.")
		"draw_repetition": why = tr("The same position came up three times.")
		"draw_50move": why = tr("50 moves without a capture or a pawn move.")
		"draw_insufficient_material": why = tr("Nobody has enough pieces left to win.")
		"timeout": why = (tr("Black ran out of time.") if w == E.WHITE else tr("White ran out of time.")) if two else (tr("The enemy ran out of time.") if won else tr("You ran out of time."))
		"draw_timeout": why = tr("Out of time, but the other side has nothing left to give mate with.")
		"resign": why = (tr("Black gave up.") if w == E.WHITE else tr("White gave up.")) if two else tr("You gave up the battle.")
		"draw_agreed": why = tr("Both sides agreed to a draw.")
		_: why = tr("Game over")
	if not _counted:
		_counted = true
		shelf.add(_entry())
		why += _count_game(w, two, won)
		end_dialog.set_meta("why", why)
	_dialog_title(end_dialog).text = title
	end_dialog.get_meta("message_label").text = str(end_dialog.get_meta("why", why))
	end_dialog.visible = true

## A finished game goes into the records once. Returns the lines it adds to the result card.
## Two players: only who won is counted. Against the computer with a hint or a take-back: nothing is.
func _count_game(w: int, two: bool, won: bool) -> String:
	if two:
		if info and w != 0:
			info.add("White wins" if w == E.WHITE else "Black wins")
		return ""
	if helped:
		if won and info:
			info.celebrate(tr("Victory!"))
		return "\n" + tr("With a hint or a take-back it does not count as a win.") if won else ""
	var result := "win" if won else ("draw" if w == 0 else "loss")
	var score := 1.0 if won else (0.5 if w == 0 else 0.0)
	var change: int = progress.rate(game.level, score)
	progress.count_game(game.side == E.WHITE, result)
	var pts: int = Progress.POINTS_WIN[game.level] if won else (Progress.POINTS_WIN[game.level] / 2 if w == 0 else 0)
	var text := "\n" + tr("Rating %d (%s)") % [progress.rating(), ("+%d" % change) if change >= 0 else str(change)]
	if pts > 0:
		progress.earn(pts)
		text += "\n" + tr("+%d ⭐ points") % pts
	if info:
		info.result(result)
		if won and game.level == 2:
			info.add("Wins on Hard")
	return text

func _sfx(sound: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

func _buzz(ms: int) -> void:
	var st = get_node_or_null("/root/Settings")
	if st and st.has_method("buzz"):
		st.buzz(ms)

# ---------- save ----------

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_count_if_over()
		_save_game()

## The app closes while the last move is still being shown: the finished game is counted and kept now, not at a
## card that may never come (its save is already gone). Going Home does the same through show_start().
func _count_if_over() -> void:
	if game == null or stage == null or engine == null or not engine.game_over or _counted:
		return
	if _show or not film.is_empty() or school.on:
		return
	if stage.busy():
		stage.finish()
	_finish_game()

func _save_game() -> void:
	if not playing or engine == null or engine.game_over or moves.is_empty() or not film.is_empty() or school.on:
		return
	if slot_id == "":
		slot_id = Shelf.Slots.new_id()
	var d: Dictionary = game.to_save()
	d["slot"] = slot_id
	SaveUtil.write(SAVE_PATH, d)
	shelf.keep(slot_id, d)

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary:
		return ""
	var text := tr("2 Players") if str(d.get("mode", "cpu")) == "local" else tr(LEVELS[clampi(int(d.get("level", 1)), 0, 2)])
	var limit := int(d.get("clock_limit", 0))
	return text + (" · %d+%d" % [limit / 60, int(d.get("increment", 0))] if limit > 0 else "")

func _load_saved_game() -> void:
	_stop_thinking()
	film = {}
	trial_set = ""
	var d = SaveUtil.read(SAVE_PATH)
	_quiet = true
	var ok := game.from_save(d)
	_quiet = false
	if not ok:
		SaveUtil.delete(SAVE_PATH)
		_new_game()
		return
	slot_id = str(d.get("slot", ""))
	if game.vs_computer():
		level = game.level
		side = game.side
	_counted = false
	_begin_play()

# ---------- review (tools/box_steps.json, tools/test_chess_3d.gd) ----------

func review_from(list: Array, lv: int = 1, army: int = 1) -> void:
	home.play_now(func():
		_stop_thinking()
		level = lv
		side = army
		slot_id = ""
		film = {}
		_counted = false
		_quiet = true
		game.from_save({"moves": list, "level": lv, "side": army})
		_quiet = false
		_begin_play())

func review_play() -> void:
	review_from(SHOW.slice(0, 18))

## Two players with a clock, a few moves in.
func review_two() -> void:
	home.play_now(func():
		_start({"mode": "local", "clock_limit": 180, "increment": 2})
		for u in SHOW.slice(0, 12):
			game.play_uci(u)
		stage.finish())

func review_more() -> void:
	_on_more()

func review_flat() -> void:
	_pick_view(1)

## The Rook lesson's first board, and its second with a hint on.
func review_lesson() -> void:
	home.play_now(school.start.bind("rook"))

func review_lesson2() -> void:
	school.load_board(1)
	school.hint()

## A lesson's last board solved, then the card that follows.
func review_lesson_end() -> void:
	school.load_board(2)
	school.move(E.square_from_name("b1"), E.square_from_name("e1"), E.QUEEN)
	stage.finish()
	school.next()

func review_sets() -> void:
	wardrobe.open()

func review_skull() -> void:
	_set_skin("voodoo")

func review_classic() -> void:
	_set_skin("classic")

func review_3d() -> void:
	_pick_view(0)

## The Landing's battle as a film, a few moves in.
func review_film() -> void:
	open_film({"date": "2026-12-31", "white": tr("You"), "black": tr("Computer (%s)") % tr(LEVELS[2]), "result": "1-0",
		"fen": "", "ucis": SHOW.duplicate(), "sans": [], "side": 1})
	_film_go(12)

func review_pick() -> void:
	_on_square(Vector2i(7, 5) if engine.board[7][5] != 0 else Vector2i(6, 3))

func review_fight() -> void:
	review_from(SHOW.slice(0, 8))
	_apply(E.square_from_name("e4"), E.square_from_name("d5"), E.QUEEN)

func review_promo() -> void:
	promo_dialog.visible = true

## One move before Scholar's mate; the player gives it.
func review_win() -> void:
	promo_dialog.visible = false
	review_from(["e2e4", "e7e5", "f1c4", "b8c6", "d1h5", "g8f6"])
	_apply(E.square_from_name("h5"), E.square_from_name("f7"), E.QUEEN)
	stage.finish()
