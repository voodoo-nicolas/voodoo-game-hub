extends Control

## Chess 3D (owner 2026-12-31: "a 3d chess, that's animated, where the pieces actually attack each other. For now
## just a simple player vs computer game"). In development.
## Rules + computer player: chess_3d_engine.gd (Chess 3D's own copy). The game itself, as data and events:
## chess_3d_match.gd; this file is the screen round it and listens to its events. Board, figures, fights, camera:
## chess_3d_world.gd (one SubViewport, also the Landing's picture) and chess_3d_figure.gd.
## Figures: games/chess_3d/models/, baked by tools/chess_3d_bake.gd (KayKit + Quaternius, CC0).
## Menus: carousel standard, stock tier (chess_3d_carousel.gd, games/chess_3d/MENU_MAP.md). One look (no Skull mode yet).
## Helps: 💡 Hint (kit counter). ↶ Undo is free. A game with a hint or a take-back counts for no win.

const SoundLib = preload("res://scripts/games/chess_3d/sound_lib.gd")
const Carousel = preload("res://scripts/games/chess_3d/chess_3d_carousel.gd")
const E = preload("res://scripts/games/chess_3d/chess_3d_engine.gd")
const Match = preload("res://scripts/games/chess_3d/chess_3d_match.gd")
const World = preload("res://scripts/games/chess_3d/chess_3d_world.gd")
const Signs = preload("res://scripts/games/chess_3d/chess_3d_signs.gd")
const HELP = preload("res://scripts/games/chess_3d/chess_3d_help.gd")
const HomeKit = preload("res://scripts/games/chess_3d/home_kit.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const UI = preload("res://scripts/common/ui.gd")
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const I18N_PATH := "res://scripts/games/chess_3d/chess_3d_i18n.gd"
const SAVE_PATH := "user://chess_3d_save.json"
const PREFS_PATH := "user://chess_3d_prefs.json"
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
var world: World
var view: SubViewport
var backdrop: Control
var lost_strip: Control
var title_label: Label
var state_label: Label
var undo_btn: Button
var hint_btn: Button
var view_btn: Button
var bottom_margin: MarginContainer
var actions: BoxContainer
var end_dialog: ColorRect
var promo_dialog: ColorRect
var my_buttons: Array = []

var level := 1                     # the level and army a NEW game starts with (kept in the prefs)
var side := E.WHITE
var color := 0                     # its colour (chess_3d_figure.gd COLORS)
var full_fights := true
var fight_camera := true
var signs := false

var playing := false
var _quiet := false                # the match is being set up: its "rewound" is not for the screen yet
var picked := NONE
var pending := []                  # [from, to] waiting for the promotion card
var hint := []                     # [from, to] glowing
var eye := 0                       # which of the three cameras
var _thread: Thread = null
var _token := 0                    # a computer move thought up for an older position is thrown away
var _thinking := false
var _reply := {}
var _counted := false
var _show := false                 # the Landing's battle is on
var _show_at := 0
var _show_wait := 0.0
var _show_game: Match             # the Landing's battle is a match too: the same events, nobody playing

func _ready() -> void:
	if ResourceLoader.exists(I18N_PATH):
		load(I18N_PATH).install(self)
	Orientation.lock_portrait()
	game = Match.new()
	game.turn.connect(_on_turn)
	game.rewound.connect(_on_rewound)
	_load_prefs()
	_build_ui()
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
	world = World.new()
	world.vp = view
	world.full_fights = full_fights
	world.fight_camera = fight_camera
	world.signs_on = signs
	world.paint(color, side)
	view.add_child(world)
	world.tapped.connect(_on_square)
	world.settled.connect(_on_settled)

	var touch := Control.new()
	touch.mouse_filter = Control.MOUSE_FILTER_STOP
	touch.gui_input.connect(world.handle_input)
	add_child(touch)
	touch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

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
	lost_strip = Control.new()
	lost_strip.custom_minimum_size = Vector2(0, 40)
	lost_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lost_strip.draw.connect(_draw_lost)
	root.add_child(lost_strip)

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
	for b in [undo_btn, hint_btn, view_btn]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(b)

	end_dialog = UI.build_dialog(" ", [
		{"text": tr("Play again"), "action": _restart},
		{"text": tr("🏠 Home"), "action": _go_home},
	], true)
	promo_dialog = UI.build_dialog(tr("Your pawn becomes"), [
		{"text": tr("A queen"), "action": _promote.bind(E.QUEEN)},
		{"text": tr("A rook"), "action": _promote.bind(E.ROOK)},
		{"text": tr("A bishop"), "action": _promote.bind(E.BISHOP)},
		{"text": tr("A knight"), "action": _promote.bind(E.KNIGHT)},
	])
	for d in [end_dialog, promo_dialog]:
		d.color = Color(0, 0, 0, 0.45)
		add_child(d)
		_bare_dialog(d)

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
		"skull": false,       # one look for now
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
	})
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
	actions.vertical = wide
	if wide:                       # the words and buttons stand beside the board, which gets the whole height
		bottom_margin.add_theme_constant_override("margin_left", int(size.x - SIDE))
		bottom_margin.add_theme_constant_override("margin_right", 10)
	if not _show:
		if wide:
			world.area = Rect2(SIDE / size.x, 0.02, 1.0 - 2.0 * SIDE / size.x, 0.96)
		else:
			var t := 160.0 / size.y
			world.area = Rect2(0.0, t, 1.0, 1.0 - t - 118.0 / size.y)
	lost_strip.queue_redraw()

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
	var box: Node = dialog.get_child(0).get_child(0).get_child(0)  # overlay > centre > panel > box
	var first := true
	for c in box.get_children():
		if c is Button:
			if not first:
				HomeKit.bare_button(c, INK)
			first = false

func _dialog_title(dialog: Control) -> Label:
	return dialog.get_child(0).get_child(0).get_child(0).get_child(0) as Label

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

func _draw_pause(b: Button) -> void:
	var c := b.size * 0.5
	for dx in [-11.0, 5.0]:
		b.draw_rect(Rect2(c.x + dx - 2.0, c.y - 17.0, 10.0, 34.0), Color(0, 0, 0, 0.6))
		b.draw_rect(Rect2(c.x + dx, c.y - 15.0, 6.0, 30.0), Color.WHITE)

## Who has fallen: the enemy's from the left, the player's own from the right.
func _draw_lost() -> void:
	if not playing and moves.is_empty():
		return
	var wide := _wide()
	var w := lost_strip.size.x if wide else minf(lost_strip.size.x, 900.0)
	var x0 := (lost_strip.size.x - w) * 0.5
	for own in [false, true]:
		var army: int = side if own else -side
		var fallen: Array = engine.lost_pieces(army)
		var row := 6 if wide else 16           # beside the board: short rows, one under the other
		var step := minf(30.0, (w * 0.5 - 40.0) / maxf(1.0, fallen.size())) if not wide else 30.0
		for i in fallen.size():
			var dx := (i % row) * step
			var x := x0 + 18.0 + dx if not own else x0 + w - 18.0 - 32.0 - dx
			Signs.draw(lost_strip, fallen[i], army > 0, Rect2(x, 3 + (i / row) * 36, 32, 32), World.sign_look(army))

# ---------- options ----------

func _add_options(body: VBoxContainer) -> void:
	body.add_child(home.section("Your color"))
	body.add_child(Carousel.Swatches.new(self))
	body.add_child(home.section("Fights"))
	body.add_child(home.choice_row(["Full", "Short"], 0 if full_fights else 1, _pick_fights))
	body.add_child(home.section("Fight camera"))
	body.add_child(home.choice_row(["Off", "On"], 1 if fight_camera else 0, _pick_camera))
	body.add_child(home.section("Piece signs"))
	body.add_child(home.choice_row(["Off", "On"], 1 if signs else 0, _pick_signs))

func pick_color(i: int) -> void:
	color = i
	_paint()
	_save_prefs()
	_sfx("tap")

func _paint() -> void:
	world.paint(color, side)
	lost_strip.queue_redraw()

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

func _save_prefs() -> void:
	SaveUtil.write(PREFS_PATH, {"level": level, "side": side, "color": color, "fights": full_fights, "camera": fight_camera, "signs": signs})

# ---------- the Landing's battle ----------

func show_start() -> void:
	if _show:
		return
	_stop_thinking()
	playing = false
	_show = true
	world.process_mode = Node.PROCESS_MODE_ALWAYS   # the kit pauses the tree while the Landing is up
	process_mode = Node.PROCESS_MODE_ALWAYS
	world.interactive = false
	world.flipped = false
	world.full_fights = true
	world.fight_camera = false
	world.lazy = 3
	world.legal = []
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
	world.show_board(_show_game.engine.board)
	world.set_marks({})

func show_stop() -> void:
	if not _show:
		return
	_show = false
	world.process_mode = Node.PROCESS_MODE_INHERIT
	process_mode = Node.PROCESS_MODE_INHERIT
	world.interactive = true
	world.spin = 0.0
	world.full_fights = full_fights
	world.fight_camera = fight_camera
	_fit()

func _process(dt: float) -> void:
	if not _show or world.busy():
		return
	_show_wait -= dt
	if _show_wait > 0.0:
		return
	if _show_at >= SHOW.size():
		_show_deal()
		return
	world.play(_show_game.play_uci(SHOW[_show_at]))
	_show_at += 1
	_show_wait = 0.7 if _show_at < SHOW.size() else 3.0

# ---------- a game ----------

func start_with(lv: int, army: int) -> void:
	level = lv
	side = army
	_save_prefs()
	_new_game()

func _new_game() -> void:
	_stop_thinking()
	_counted = false
	_quiet = true
	game.start({"mode": "cpu", "level": level, "side": side})
	_quiet = false
	_begin_play()

func _restart() -> void:
	_new_game()

func _begin_play() -> void:
	show_stop()
	end_dialog.visible = false
	promo_dialog.visible = false
	pending = []
	hint = []
	picked = NONE
	playing = not engine.game_over
	world.interactive = true
	world.flipped = side == E.BLACK
	_paint()
	world.set_signs(signs)
	world.show_board(engine.board)
	eye = 0
	world.home_view()
	_fit()
	_refresh()
	_save_game()
	_maybe_computer()

func _my_turn() -> bool:
	return playing and game.human_to_move() and not world.busy() and pending.is_empty()

func _refresh() -> void:
	title_label.text = tr(LEVELS[game.level])
	var text := ""
	if engine.game_over:
		text = tr("Game over")
	elif game.computer_to_move():
		text = tr("The enemy is thinking...")
	elif engine.is_in_check(game.to_move()):
		text = tr("Check! Save your king")
	else:
		text = tr("Your move")
	state_label.text = text
	Carousel.Base.fit(state_label, 27, 215.0 if _wide() else maxf(120.0, size.x - 232.0))
	undo_btn.disabled = game.takeback_size() == 0
	lost_strip.queue_redraw()
	var marks := {}
	if not moves.is_empty():
		var m := E.parse_uci(moves[-1])
		marks[m.from] = World.Mark.LAST
		marks[m.to] = World.Mark.LAST
	if not hint.is_empty():
		marks[hint[0]] = World.Mark.HINT
		marks[hint[1]] = World.Mark.HINT
	world.legal = []
	if picked != NONE:
		marks[picked] = World.Mark.PICKED
		for m in engine.legal_moves_for(picked.x, picked.y):
			marks[m.to] = World.Mark.RING if m.is_capture else World.Mark.DOT
			world.legal.append(m.to)
	if not world.busy() and engine.is_in_check(engine.current_player):
		var k := engine.find_king(engine.current_player)
		if k != picked:
			marks[k] = World.Mark.CHECK
	world.set_marks(marks)

func _on_square(sq: Vector2i) -> void:
	if not _my_turn():
		return
	if picked != NONE and sq in world.legal:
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
	game.play(from, to, into)

## The match's word that a move was made: the view stages it, the screen follows.
func _on_turn(t: Dictionary) -> void:
	picked = NONE
	hint = []
	if info and game.vs_computer() and int(t.side) == game.side and not Match.event_of(t, "capture").is_empty():
		info.add("Captures")
	world.play(t)
	if engine.game_over:
		playing = false
		SaveUtil.delete(SAVE_PATH)
	else:
		_save_game()
	_refresh()
	_maybe_computer()          # thinks while the figures still walk and fight

func _on_settled() -> void:
	if _show:
		return
	_refresh()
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
	world.show_board(engine.board)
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
	if not world.busy():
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
	if not _my_turn():
		return false
	var r := RandomNumberGenerator.new()
	r.seed = 7
	var mv: Dictionary = engine.clone().cpu_move(2, r)
	if mv.is_empty():
		return false
	helped = true
	hint = [mv.from, mv.to]
	picked = NONE
	_sfx("powerup")
	_refresh()
	_save_game()
	return true

func _on_view() -> void:
	eye = (eye + 1) % 3
	var yaw := PI if side == E.BLACK else 0.0
	match eye:
		0: world.home_view()
		1: world.set_view(yaw, 1.45)
		2: world.set_view(yaw + 0.6, 0.55, 1.15)

# ---------- the end ----------

func _finish_game() -> void:
	if end_dialog.visible or not engine.game_over:
		return
	var won := engine.winner == game.side
	var title := tr("Victory!") if won else (tr("It's a draw") if engine.winner == 0 else tr("Defeat"))
	var why := ""
	match engine.result_reason:
		"checkmate": why = tr("Checkmate: the enemy king has fallen.") if won else tr("Checkmate: your king has fallen.")
		"stalemate": why = tr("Stalemate: no legal move is left.")
		"draw_repetition": why = tr("The same position came up three times.")
		"draw_50move": why = tr("50 moves without a capture or a pawn move.")
		_: why = tr("Nobody has enough pieces left to win.")
	if won and helped:
		why += "\n" + tr("With a hint or a take-back it does not count as a win.")
	_dialog_title(end_dialog).text = title
	end_dialog.get_meta("message_label").text = why
	end_dialog.visible = true
	if info and not _counted:
		_counted = true
		if won and helped:
			info.celebrate(tr("Victory!"))
		else:
			info.result("win" if won else ("draw" if engine.winner == 0 else "loss"))
			if won and game.level == 2:
				info.add("Wins on Hard")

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
		_save_game()

func _save_game() -> void:
	if not playing or engine == null or engine.game_over or moves.is_empty():
		return
	SaveUtil.write(SAVE_PATH, game.to_save())

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	return tr(LEVELS[clampi(int(d.get("level", 1)), 0, 2)]) if d is Dictionary else ""

func _load_saved_game() -> void:
	_stop_thinking()
	_quiet = true
	var ok := game.from_save(SaveUtil.read(SAVE_PATH))
	_quiet = false
	if not ok:
		SaveUtil.delete(SAVE_PATH)
		_new_game()
		return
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
		_counted = false
		_quiet = true
		game.from_save({"moves": list, "level": lv, "side": army})
		_quiet = false
		_begin_play())

func review_play() -> void:
	review_from(SHOW.slice(0, 18))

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
	world.finish()
