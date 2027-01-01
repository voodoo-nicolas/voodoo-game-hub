extends Control

## Snake -- swipe anywhere to steer. Solo, 2 players on one phone (each
## swipes on their own half), vs the computer, or online.

## Landing menu style: S7 Diegetic Cinema (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/snake/menu_styles.gd")
const Carousel = preload("res://scripts/games/snake/snake_carousel.gd")
const SnakeEngine = preload("res://scripts/games/snake/snake_engine.gd")
const HomeKit = preload("res://scripts/games/snake/home_kit.gd")
const SoundLib = preload("res://scripts/games/snake/sound_lib.gd")
# Recorded sounds from the shared library (Dec-2026 audit); the rest stay on the Sfx autoload.
const LIB_SOUNDS := {"hit": "scifi/impact_metal_2", "pickup": "reward/coin_short", "powerup": "reward/powerup"}
## The Landing background (the owner's picture, see media/CREDITS.json).
const ART := "res://games/snake/landing_bg.jpg"
const SaveUtil = preload("res://scripts/common/save_util.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const Ui = preload("res://scripts/common/ui.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it,
## and the game must still run there (without the ? button).
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
## Online play. Not preloaded either (apps before v0.14 don't have it).
const ONLINE_MATCH_PATH := "res://scripts/common/online_match.gd"

const BEST_PATH := "user://snake_best.json"
## The round in progress (not online), kept on pause, exit and app suspend.
const SAVE_PATH := "user://snake_save.json"
## Columns across the screen; rows follow from the space available.
const COLS := 22
const STEP_SECONDS := 0.14
const VERSUS_STEP_SECONDS := 0.16
## How far a finger travels before it counts as a turn.
const SWIPE_PX := 18.0
## Solo: a turn that comes in this late in a step (fraction of the step
## left) makes the step happen now instead of waiting it out.
const EARLY_STEP := 0.4
const COLOR_BG := Color(0.03, 0.04, 0.1)
const COLOR_BG_ALT := Color(0.04, 0.055, 0.12)
const COLOR_FOOD := Color(0.95, 0.3, 0.3)
## Per snake: body, head.
const SNAKE_COLORS := [[Color(0.3, 0.85, 0.4), Color(0.55, 1.0, 0.6)], [Color(0.3, 0.6, 1.0), Color(0.55, 0.8, 1.0)]]

enum Mode { SOLO, TWO_PLAYER, VS_CPU, ONLINE }

var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit: Home screen + pause menu
var engine
var mode: int = Mode.SOLO
var best_score: int = 0
var wins := [0, 0]
var board: Control
var board_bg: Control  # the field and checkerboard, redrawn only on resize
var score_label: Label
var best_label: Label
var hint_label: Label
var step_timer: Timer
var start_overlay: Control
var start_title: Label
var start_status: Label
var start_buttons: Array = []
var game_over_dialog: Control
var game_over_label: Label
var online = null
var online_btn: Button
var my_player: int = 0
var running := false
## A resumed round waits for the first swipe before the snake moves again.
var waiting_start := false
## Active swipes: touch index -> {origin: Vector2, player: int}
var swipes: Dictionary = {}

func _ready() -> void:
	preload("res://scripts/games/snake/snake_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = SnakeEngine.new()
	_load_best()
	_build_ui()
	engine.reset(COLS, 30)
	_show_start_overlay()
	start_overlay.visible = false  # the Home screen replaces it (online still uses it)
	_music("lively")

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	theme = HomeKit.neon_theme()
	var bg := HomeKit.backdrop()
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	var top_margin := MarginContainer.new()
	top_margin.add_theme_constant_override("margin_top", 16)
	top_margin.add_theme_constant_override("margin_left", 16)
	top_margin.add_theme_constant_override("margin_right", 16)
	root.add_child(top_margin)

	var top_bar := HBoxContainer.new()
	top_margin.add_child(top_bar)

	var hub_btn := Button.new()
	# (until 2026-12-23: hub_btn.text = "⏸", a boxed emoji tile; now two drawn bars, §19f)
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		hub_btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	hub_btn.draw.connect(_draw_pause.bind(hub_btn))
	hub_btn.custom_minimum_size = Vector2(76, 64)
	hub_btn.add_theme_font_size_override("font_size", 30)
	hub_btn.pressed.connect(_on_pause_home)
	top_bar.add_child(hub_btn)

	var title := Label.new()
	title.text = tr("🐍 Snake")
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", HomeKit.LIME.lerp(Color.WHITE, 0.7))
	title.add_theme_color_override("font_outline_color", Color(HomeKit.LIME, 0.5))
	title.add_theme_constant_override("outline_size", 8)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_bar.add_child(title)

	var restart_btn := Button.new()
	restart_btn.text = "↺"
	restart_btn.custom_minimum_size = Vector2(76, 64)
	restart_btn.add_theme_font_size_override("font_size", 30)
	HomeKit.bare_button(restart_btn, HomeKit.LIME.lerp(Color.WHITE, 0.7))
	restart_btn.pressed.connect(_on_restart_pressed)
	top_bar.add_child(restart_btn)

	var stats_row := HBoxContainer.new()
	stats_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stats_row.add_theme_constant_override("separation", 30)
	root.add_child(stats_row)

	score_label = Label.new()
	score_label.add_theme_font_size_override("font_size", 26)
	score_label.add_theme_color_override("font_color", Color(0.4, 0.9, 0.5))
	stats_row.add_child(score_label)

	best_label = Label.new()
	best_label.add_theme_font_size_override("font_size", 26)
	best_label.add_theme_color_override("font_color", Color(0.7, 0.75, 0.85))
	stats_row.add_child(best_label)

	var bm := MarginContainer.new()
	bm.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bm.add_theme_constant_override("margin_left", 10)
	bm.add_theme_constant_override("margin_right", 10)
	root.add_child(bm)
	board_bg = Control.new()
	board_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_bg.draw.connect(_draw_field)
	board_bg.resized.connect(board_bg.queue_redraw)
	bm.add_child(board_bg)
	board = Control.new()
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.draw.connect(_draw_board)
	board.resized.connect(board.queue_redraw)
	bm.add_child(board)

	hint_label = Label.new()
	hint_label.text = tr("Swipe anywhere to turn")
	hint_label.add_theme_font_size_override("font_size", 24)
	hint_label.add_theme_color_override("font_color", Color(0.55, 0.6, 0.65))
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var hm := MarginContainer.new()
	hm.add_theme_constant_override("margin_bottom", 18)
	hm.add_child(hint_label)
	root.add_child(hm)

	step_timer = Timer.new()
	step_timer.wait_time = STEP_SECONDS
	step_timer.timeout.connect(_on_step)
	add_child(step_timer)

	_build_start_overlay()
	_build_game_over_dialog()
	if ResourceLoader.exists(ONLINE_MATCH_PATH):
		online = load(ONLINE_MATCH_PATH).new("snake", tr("🐍 Snake"), _online_state)
		add_child(online)
		online.remote_move.connect(_on_remote_move)
		online.remote_state.connect(_on_remote_state)
		online.remote_new_game.connect(_on_remote_new_game)
		online.started.connect(_on_online_started)
		online.status_changed.connect(_on_online_status)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(preload("res://scripts/games/snake/snake_help.gd"))
	_build_home()
	if info:
		add_child(info)
		if best_score > 0:
			info.high("Best score", best_score)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.975)  # by the hint line, off the field
	add_child(drawer)

func _go_hub() -> void:
	get_tree().change_scene_to_file("res://scenes/hub/hub.tscn")

func _build_start_overlay() -> void:
	start_overlay = ColorRect.new()
	start_overlay.color = Color(0, 0, 0, 0.8)
	start_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	start_overlay.visible = false
	add_child(start_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	start_overlay.add_child(center)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(box)

	start_title = Label.new()
	start_title.text = tr("🐍 Snake")
	start_title.add_theme_font_size_override("font_size", 40)
	start_title.add_theme_color_override("font_color", Color(1, 1, 1))
	start_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(start_title)

	start_status = Label.new()
	start_status.add_theme_font_size_override("font_size", 24)
	start_status.add_theme_color_override("font_color", Color(0.75, 0.8, 0.85))
	start_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	start_status.autowrap_mode = TextServer.AUTOWRAP_WORD
	start_status.custom_minimum_size = Vector2(320, 0)
	box.add_child(start_status)

	for spec in [[tr("Solo"), Mode.SOLO], [tr("2 Players (same phone)"), Mode.TWO_PLAYER], [tr("vs Computer"), Mode.VS_CPU]]:
		var b := Button.new()
		b.text = spec[0]
		b.custom_minimum_size = Vector2(340, 64)
		b.add_theme_font_size_override("font_size", 28)
		b.pressed.connect(_start_game.bind(spec[1]))
		box.add_child(b)
		start_buttons.append(b)
	start_buttons[0].set_meta("go", true)   # Start / Solo: dressed like the Landing's PLAY

	online_btn = Button.new()
	online_btn.text = tr("🌐 Play Online")
	online_btn.custom_minimum_size = Vector2(340, 64)
	online_btn.add_theme_font_size_override("font_size", 28)
	online_btn.pressed.connect(_on_online_pressed)
	online_btn.visible = ResourceLoader.exists(ONLINE_MATCH_PATH)
	box.add_child(online_btn)

	# A way out while waiting for a friend (N2).
	var home_btn := Button.new()
	home_btn.text = tr("🏠 Home")
	home_btn.custom_minimum_size = Vector2(340, 56)
	HomeKit.bare_button(home_btn, Color(0.8, 0.95, 1.0))
	home_btn.pressed.connect(_go_home)
	box.add_child(home_btn)

func _build_game_over_dialog() -> void:
	game_over_dialog = Ui.build_dialog("", [
		{"text": tr("Play Again"), "action": _on_over_main},
		{"text": tr("❤ Continue"), "action": _on_over_second},
		{"text": tr("🏠 Home"), "action": _go_home},
		# (until 2026-12-23: "Change Mode" -> _go_home and "Back to Hub" -> _go_hub; only the Landing links to the hub, N1)
	], true)
	game_over_label = game_over_dialog.get_meta("message_label")
	game_over_label.add_theme_font_size_override("font_size", 32)
	add_child(game_over_dialog)
	_bare_dialog()
	_find_over_buttons()

## Two drawn bars for Pause (no box, §19f).
func _draw_pause(b: Button) -> void:
	var c := b.size * 0.5
	for dx in [-11.0, 5.0]:
		b.draw_rect(Rect2(c.x + dx, c.y - 14.0, 6.0, 28.0), HomeKit.LIME.lerp(Color.WHITE, 0.7))

## Result card (§19f): only the first button keeps its box; the rest, and anything the app adds later, is bare text.
func _bare_dialog() -> void:
	var box: Node = game_over_label.get_parent()
	_bare_dialog_buttons(box)
	box.child_entered_tree.connect(_on_dialog_child.bind(box))

func _on_dialog_child(_c: Node, box: Node) -> void:
	_bare_dialog_buttons.call_deferred(box)

func _bare_dialog_buttons(box: Node) -> void:
	if not is_instance_valid(box):
		return
	var first := true
	for c in box.get_children():
		if c is Button:
			if not first and not c.has_meta("sn_bare"):
				c.set_meta("sn_bare", true)
				HomeKit.bare_button(c, Color(0.8, 0.95, 1.0))
			first = false

# ---------- Continue (the kit's help; solo only) ----------

var helped := false          # this round used its Continue
var over_main: Button        # the card's one boxed button: Continue while there is a help, else Play Again
var over_second: Button      # the other of the two, bare
var help_out: Label          # the wait, inside the card, shown on a tap

func _find_over_buttons() -> void:
	var box := game_over_label.get_parent()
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

## A solo round that ended in a crash (not a filled board), first time.
func _may_continue() -> bool:
	return not _versus() and not helped and engine.game_over and not engine.snakes.is_empty() and not engine.snakes[0].alive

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
		_play_again()

func _on_over_second() -> void:
	if _can_continue():
		_play_again()
		return
	help_out.text = HomeKit.help_out_text(home._game_id())
	help_out.visible = true

## The snake lies where it crashed, half as long, and waits for the first swipe.
func _help_continue() -> bool:
	if running or not _may_continue() or not engine.revive():
		return false
	helped = true
	game_over_dialog.visible = false
	swipes.clear()
	step_timer.stop()
	running = true
	waiting_start = true
	_sfx("powerup")
	_update_hint()
	_render()
	_save_game()
	return true

# ---------- box-count / screenshot hooks (tools/box_steps.json) ----------

func review_play() -> void:
	home.play_now(_start_game.bind(Mode.SOLO))

func _review_crash() -> void:
	if not running:
		_start_game(mode)
	engine.snakes[0].alive = false
	engine.game_over = true
	engine.winner = 1 if _versus() else -1
	_end_round()

func review_over() -> void:
	mode = Mode.SOLO
	_review_crash()

func review_over_out() -> void:
	while HomeKit.use_help(home._game_id()):
		pass
	_set_over_buttons()
	_on_over_second()

func review_versus() -> void:
	_start_game(Mode.VS_CPU)

func review_versus_over() -> void:
	_review_crash()

func review_online_start() -> void:
	_show_start_overlay()
	for b in start_buttons.slice(1) + [online_btn]:
		b.visible = false
	start_buttons[0].text = tr("Start")
	start_status.text = tr("You are Green. Tap Start when you're both ready!")

# ---------- game flow ----------

func _is_online() -> bool:
	return online != null and online.is_online()

func _versus() -> bool:
	return mode != Mode.SOLO

func _show_start_overlay() -> void:
	step_timer.stop()
	running = false
	game_over_dialog.visible = false
	start_overlay.visible = true
	_on_online_status()

## Rows that fit the board area at COLS columns.
func _rows_for_board() -> int:
	var cell: float = board.size.x / COLS
	if cell <= 0.0:
		return 30
	return clampi(int(board.size.y / cell), 12, 60)

func _start_game(p_mode: int) -> void:
	if _is_online():
		if not online.is_host():
			return  # the host starts online rounds
		p_mode = Mode.ONLINE
	mode = p_mode
	SaveUtil.delete(SAVE_PATH)  # a new round replaces any saved one
	helped = false
	engine.reset(COLS, _rows_for_board(), 2 if _versus() else 1)
	start_overlay.visible = false
	game_over_dialog.visible = false
	swipes.clear()
	waiting_start = false
	running = true
	step_timer.wait_time = VERSUS_STEP_SECONDS if _versus() else STEP_SECONDS
	step_timer.start()
	_update_hint()
	_render()
	board_bg.queue_redraw()  # the rows may have changed
	if _is_online():
		online.push_state()

func _play_again() -> void:
	if _is_online() and not online.is_host():
		online.new_game()  # asks the host
		return
	_start_game(mode)

## ↺ in the top bar: a fresh round in the same mode (online: back to the
## Start box, where the host starts the next round).
func _on_restart_pressed() -> void:
	if _is_online():
		_show_start_overlay()
	else:
		_play_again()

func _update_hint() -> void:
	if waiting_start:
		hint_label.text = tr("Swipe to continue")
		return
	match mode:
		Mode.TWO_PLAYER:
			hint_label.text = tr("Green swipes on the bottom half, blue on the top half")
		Mode.ONLINE:
			hint_label.text = tr("You are %s — swipe anywhere to turn") % (tr("Green") if my_player == 1 else tr("Blue"))
		_:
			hint_label.text = tr("Swipe anywhere to turn")

func _on_step() -> void:
	if not running:
		return
	if mode == Mode.VS_CPU and engine.snakes[1].alive:
		engine.set_direction(1, engine.ai_direction(1))
	var eaten := _total_score()
	var ended: bool = engine.step()
	_render()
	if ended:
		_sfx("hit")
		_end_round()  # before the push, so the guest sees running = false
	elif _total_score() > eaten:
		_sfx("pickup")
	if _is_online():
		online.push_state()

func _total_score() -> int:
	var n := 0
	for s in engine.snakes:
		n += int(s.score)
	return n

## Plays a sound from the app's library (silent on apps from before v0.23).
func _sfx(sound: String) -> void:
	if LIB_SOUNDS.has(sound):
		SoundLib.play(self, LIB_SOUNDS[sound], -4.0)
		return
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

## The hub's shared music library (Music autoload, apps from v0.33; older ones play none).
func _music(style: String) -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play(style, self, 1, 1.5)

func _process(_delta: float) -> void:
	if running:
		board.queue_redraw()  # the food pulses and the snakes glide

func _end_round() -> void:
	step_timer.stop()
	running = false
	SaveUtil.delete(SAVE_PATH)
	if not _versus():
		if engine.score > best_score and not helped:
			best_score = engine.score
			_save_best()
		if info and not helped:   # counted when the round first ended; what a Continue adds never reaches a record
			info.add("Games played")
			info.best("Best score", best_score)
		var won: bool = engine.food.x < 0  # the snake filled the whole board
		game_over_label.text = (tr("You filled the board!\nScore: %d") if won else tr("Score: %d")) % engine.score
		if helped:
			game_over_label.text += "\n" + tr("Record counted before the Continue.")
	else:
		if engine.winner >= 0:
			wins[engine.winner] += 1
		var text: String
		if engine.winner < 0:
			text = tr("Head-on crash — a draw!")
		elif mode == Mode.ONLINE:
			text = online.result_text(engine.winner == my_player - 1)
		elif mode == Mode.VS_CPU:
			text = tr("You win!") if engine.winner == 0 else tr("The computer wins!")
		else:
			text = tr("%s wins!") % (tr("Green") if engine.winner == 0 else tr("Blue"))
		if info and mode != Mode.TWO_PLAYER:
			var me: int = (my_player - 1) if mode == Mode.ONLINE else 0
			info.result("draw" if engine.winner < 0 else ("win" if engine.winner == me else "loss"), mode == Mode.ONLINE)
		_set_dialog_title(text)
		game_over_label.text = tr("Green %d — %d Blue") % [wins[0], wins[1]]
	if not _versus():
		_set_dialog_title(tr("Game Over!"))
	_set_over_buttons()
	game_over_dialog.visible = true

func _set_dialog_title(text: String) -> void:
	# build_dialog's title is the first label in its card
	var box: VBoxContainer = game_over_label.get_parent()
	var first: Node = box.get_child(0)
	if first is Label and first != game_over_label:
		first.text = text
	else:
		var t := Label.new()
		t.add_theme_font_size_override("font_size", 40)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.text = text
		box.add_child(t)
		box.move_child(t, 0)

func _render() -> void:
	if _versus():
		score_label.text = tr("Green: %d") % engine.snakes[0].score
		best_label.text = tr("Blue: %d") % (engine.snakes[1].score if engine.snakes.size() > 1 else 0)
		score_label.add_theme_color_override("font_color", SNAKE_COLORS[0][1])
		best_label.add_theme_color_override("font_color", SNAKE_COLORS[1][1])
	else:
		score_label.text = tr("Score: %d") % engine.score
		best_label.text = tr("Best: %d") % best_score
		score_label.add_theme_color_override("font_color", Color(0.4, 0.9, 0.5))
		best_label.add_theme_color_override("font_color", Color(0.7, 0.75, 0.85))
	board.queue_redraw()

# ---------- drawing ----------

func _geom() -> Dictionary:
	var cell: float = minf(board.size.x / engine.cols, board.size.y / engine.rows)
	var size := Vector2(engine.cols, engine.rows) * cell
	return {"cell": cell, "origin": (board.size - size) / 2.0, "size": size}

func _draw_field() -> void:
	if engine.snakes.is_empty():
		return
	var g := _geom()
	var c: float = g.cell
	var o: Vector2 = g.origin
	board_bg.draw_rect(Rect2(o, g.size), COLOR_BG)
	for y in engine.rows:  # faint checkerboard
		for x in range(y % 2, engine.cols, 2):
			board_bg.draw_rect(Rect2(o + Vector2(x, y) * c, Vector2(c, c)), COLOR_BG_ALT)
	board_bg.draw_rect(Rect2(o, g.size), Color(0.3, 0.5, 0.35, 0.6), false, 2.0)

func _draw_board() -> void:
	if engine.snakes.is_empty():
		return
	var g := _geom()
	var c: float = g.cell
	var o: Vector2 = g.origin
	var pulse := 0.85 + 0.15 * sin(Time.get_ticks_msec() / 160.0)
	for f in engine.foods:
		var fc: Vector2 = o + (Vector2(f) + Vector2(0.5, 0.55)) * c
		board.draw_circle(fc, c * 0.34 * pulse, COLOR_FOOD)
		board.draw_circle(fc + Vector2(-c * 0.1, -c * 0.1), c * 0.08, Color(1, 1, 1, 0.5))
		board.draw_line(fc + Vector2(0, -c * 0.3), fc + Vector2(c * 0.15, -c * 0.45), Color(0.3, 0.8, 0.3), maxf(2.0, c * 0.1))
	for i in engine.snakes.size():
		_draw_snake(engine.snakes[i], SNAKE_COLORS[i % 2], o, c)

## How far into the current step we are (0..1), for gliding between cells.
func _step_progress() -> float:
	if not running or step_timer.is_stopped() or get_tree().paused:
		return 0.0
	return clampf(1.0 - step_timer.time_left / step_timer.wait_time, 0.0, 1.0)

## A thin, rounded snake: a thick line through the segment centres, a
## slightly bigger head with eyes looking where it's going. Between steps the
## head glides toward its next cell (already bending the way you swiped) and
## the tail follows, so the snake moves smoothly and a swipe shows at once.
func _draw_snake(s: Dictionary, colors: Array, o: Vector2, c: float) -> void:
	var body: Array = s.body
	if body.is_empty():
		return
	var alpha: float = 1.0 if s.alive else 0.35
	var col: Color = Color(colors[0], alpha)
	var head_col: Color = Color(colors[1], alpha)
	var w: float = c * 0.5
	var pts := PackedVector2Array()
	for seg in body:
		pts.append(o + (Vector2(seg) + Vector2(0.5, 0.5)) * c)
	var t: float = _step_progress() if s.alive else 0.0
	var dir: int = s.dir
	if t > 0.0:
		dir = s.pending
		var next: Vector2i = body[0] + SnakeEngine.DELTA[dir]
		pts.insert(0, pts[0] + Vector2(SnakeEngine.DELTA[dir]) * c * t)
		if pts.size() > 2 and not engine.foods.has(next):  # not growing: the tail follows
			var n := pts.size()
			pts[n - 1] = pts[n - 1].lerp(pts[n - 2], t)
	if pts.size() > 1:
		board.draw_polyline(pts, col, w, true)
		# Round the ends and corners. (Until 2026-12-23 every segment: a circle costs 60-110 µs, so a long
		# snake cost several ms a frame; on a straight stretch the line already covers it.)
		for i in pts.size():
			var end: bool = i == 0 or i == pts.size() - 1
			if end or absf((pts[i] - pts[i - 1]).cross(pts[i + 1] - pts[i])) > 0.01:
				board.draw_circle(pts[i], w / 2.0, col)
	var head: Vector2 = pts[0]
	board.draw_circle(head, c * 0.36, head_col)
	var d: Vector2 = Vector2(SnakeEngine.DELTA[dir])
	var side := Vector2(-d.y, d.x)
	for k in [-1.0, 1.0]:
		var e: Vector2 = head + d * c * 0.12 + side * k * c * 0.16
		board.draw_circle(e, c * 0.09, Color(1, 1, 1, alpha))
		board.draw_circle(e + d * c * 0.03, c * 0.045, Color(0, 0, 0, alpha))

# ---------- input: swipe anywhere ----------

## Each finger steers from where it last turned: once it has moved SWIPE_PX
## along one axis, that's a turn, and the next turn is measured from there --
## so one long drag can make several turns. In 2-player mode the bottom
## half steers green and the top half steers blue (sitting across the phone,
## so their swipes are mirrored).
func _input(event: InputEvent) -> void:
	if not running:
		return
	if event is InputEventKey and event.pressed:
		_on_key(event.keycode)
		return
	var idx := -1
	var pos := Vector2.ZERO
	var pressed := false
	var released := false
	if event is InputEventScreenTouch:
		idx = event.index
		pos = event.position
		pressed = event.pressed
		released = not event.pressed
	elif event is InputEventScreenDrag:
		idx = event.index
		pos = event.position
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not DisplayServer.is_touchscreen_available():
		idx = 0
		pos = event.position
		pressed = event.pressed
		released = not event.pressed
	elif event is InputEventMouseMotion and not DisplayServer.is_touchscreen_available() and swipes.has(0):
		idx = 0
		pos = event.position
	else:
		return
	if pressed:
		swipes[idx] = {"origin": pos, "player": _player_for(pos)}
		return
	if not swipes.has(idx):
		return
	var sw: Dictionary = swipes[idx]
	if released:  # a quick flick can end before any drag event arrives
		swipes.erase(idx)
	var delta: Vector2 = pos - sw.origin
	if maxf(absf(delta.x), absf(delta.y)) < SWIPE_PX:
		return
	var d: int
	if absf(delta.x) > absf(delta.y):
		d = SnakeEngine.Dir.RIGHT if delta.x > 0 else SnakeEngine.Dir.LEFT
	else:
		d = SnakeEngine.Dir.DOWN if delta.y > 0 else SnakeEngine.Dir.UP
	if mode == Mode.TWO_PLAYER and sw.player == 1:
		d = SnakeEngine.OPPOSITE[d]  # they're holding the phone upside down
	sw.origin = pos
	_steer(sw.player, d)

func _player_for(pos: Vector2) -> int:
	if mode == Mode.TWO_PLAYER:
		return 1 if pos.y < get_viewport_rect().size.y / 2.0 else 0
	if mode == Mode.ONLINE:
		return my_player - 1
	return 0

func _on_key(key: int) -> void:
	var map := {KEY_UP: [0, SnakeEngine.Dir.UP], KEY_DOWN: [0, SnakeEngine.Dir.DOWN],
		KEY_LEFT: [0, SnakeEngine.Dir.LEFT], KEY_RIGHT: [0, SnakeEngine.Dir.RIGHT],
		KEY_W: [1, SnakeEngine.Dir.UP], KEY_S: [1, SnakeEngine.Dir.DOWN],
		KEY_A: [1, SnakeEngine.Dir.LEFT], KEY_D: [1, SnakeEngine.Dir.RIGHT]}
	if not map.has(key):
		return
	var who: int = map[key][0]
	if mode == Mode.ONLINE:
		who = my_player - 1
	elif mode != Mode.TWO_PLAYER and who == 1:
		who = 0
	_steer(who, map[key][1])

func _steer(who: int, d: int) -> void:
	if mode == Mode.ONLINE and not online.is_host():
		online.send_move({"d": d})  # the host moves our snake
		return
	if waiting_start:  # a resumed round: the first swipe sets it going
		if engine.start_blocked(who, d):
			return   # straight into the wall it lies against (after a Continue): keep waiting
		waiting_start = false
		step_timer.start()
		_update_hint()
	if not engine.set_direction(who, d):
		return
	# Solo: a late turn steps right away rather than waiting out the step.
	# (Versus keeps a fixed clock -- an early step would move both snakes.)
	var s: Dictionary = engine.snakes[who]
	if mode == Mode.SOLO and s.pending != s.dir and not step_timer.is_stopped() 			and step_timer.time_left < step_timer.wait_time * EARLY_STEP:
		step_timer.start()
		_on_step()

# ---------- online (host runs the game, guest sends turns) ----------

func _on_online_pressed() -> void:
	if online:
		online.open_lobby()

func _online_state() -> Dictionary:
	var st: Dictionary = engine.to_dict()
	st["running"] = running
	st["wins"] = wins
	return st

func _on_online_started(p_my_player: int) -> void:
	my_player = p_my_player
	mode = Mode.ONLINE
	wins = [0, 0]
	home.hide_home()
	_show_start_overlay()

func _on_online_status() -> void:
	if start_status == null:
		return
	var is_on := _is_online()
	start_buttons[1].visible = not is_on
	start_buttons[2].visible = not is_on
	online_btn.visible = not is_on and online != null
	if not is_on:
		start_status.text = tr("Swipe anywhere to turn. In versus, make the other snake run into your side!")
		start_buttons[0].text = tr("Solo")
		start_buttons[0].disabled = false
		return
	start_buttons[0].text = tr("Start")
	start_buttons[0].disabled = not (online.is_host() and online.opponent_here)
	if not online.opponent_here:
		start_status.text = online.status_text(false, "") if online.has_method("opponent_name") else tr("Opponent disconnected — waiting...")
	elif online.is_host():
		start_status.text = tr("You are Green. Tap Start when you're both ready!")
	else:
		start_status.text = tr("You are Blue. Waiting for your friend to start...")

func _on_remote_move(p: Dictionary) -> void:
	if online.is_host() and p.has("d"):
		engine.set_direction(1, int(p.d))

func _on_remote_new_game() -> void:
	if online.is_host():
		_start_game(Mode.ONLINE)

func _on_remote_state(st: Dictionary) -> void:
	if online.is_host():
		# Only a host that came back after a drop-out takes the guest's copy;
		# it then carries on running the game from there.
		if running:
			return
		engine.from_dict(st)
		var hw = st.get("wins", [0, 0])
		wins = [int(hw[0]), int(hw[1])]
		mode = Mode.ONLINE
		if bool(st.get("running", false)) and not engine.game_over:
			start_overlay.visible = false
			game_over_dialog.visible = false
			running = true
			step_timer.wait_time = VERSUS_STEP_SECONDS
			step_timer.start()
			_update_hint()
		_render()
		return
	engine.from_dict(st)
	var w = st.get("wins", [0, 0])
	wins = [int(w[0]), int(w[1])]
	var was_running := running
	running = bool(st.get("running", false))
	mode = Mode.ONLINE
	if running:
		start_overlay.visible = false
		game_over_dialog.visible = false
		_update_hint()
	_render()
	if was_running and not running and engine.game_over:
		_end_round_guest()

## The guest doesn't step the game; it just shows how the round ended.
func _end_round_guest() -> void:
	var text: String
	if engine.winner < 0:
		text = tr("Head-on crash — a draw!")
	else:
		text = online.result_text(engine.winner == my_player - 1)
	if info:
		info.result("draw" if engine.winner < 0 else ("win" if engine.winner == my_player - 1 else "loss"), true)
	_set_dialog_title(text)
	game_over_label.text = tr("Green %d — %d Blue") % [wins[0], wins[1]]
	_set_over_buttons()
	game_over_dialog.visible = true

# ---------- persistence ----------

func _save_best() -> void:
	SaveUtil.write(BEST_PATH, {"best": best_score})
	if Auth.is_logged_in():
		Auth.push_stat("snake_best", best_score)

func _load_best() -> void:
	var data = SaveUtil.read(BEST_PATH)
	best_score = int(data.get("best", 0)) if data != null else 0
	if Auth.is_logged_in():
		# A method, not a lambda: if the player leaves before the reply lands,
		# a method callable on a freed scene is skipped instead of erroring.
		Auth.reconcile_stat("snake_best", best_score, _on_best_reconciled)

func _on_best_reconciled(merged: int) -> void:
	best_score = merged
	if info:
		info.high("Best score", merged)
	SaveUtil.write(BEST_PATH, {"best": merged})
	if best_label and not _versus():  # can land before _build_ui() if the request fails instantly
		best_label.text = tr("Best: %d") % best_score

# ---------- auto-pause ----------

## Leaving the app (home button, a phone call) pauses mid-round instead of
## letting the game run on unseen, and saves it in case Android closes the
## app. Online rounds can't pause -- the other player is still playing.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if not is_node_ready():
			return
		_save_game()
		if running and mode != Mode.ONLINE and not get_tree().paused and home:
			home.pause()

## Never leave the tree paused behind us -- the next scene would be frozen.
func _exit_tree() -> void:
	get_tree().paused = false

## Called by HomeKit on pause, Home and Hub. Only a live offline round is
## worth keeping; a finished one was already deleted in _end_round().
func _save_game() -> void:
	if not running or mode == Mode.ONLINE or engine.game_over or engine.snakes.is_empty():
		return
	SaveUtil.write(SAVE_PATH, {"mode": mode, "wins": wins, "engine": engine.to_dict(), "helped": helped})

func _load_saved_game() -> void:
	var data = SaveUtil.read(SAVE_PATH)
	if data == null or not data.has("engine"):
		_start_game(Mode.SOLO)
		return
	mode = int(data.get("mode", Mode.SOLO))
	helped = bool(data.get("helped", false))
	var w = data.get("wins", [0, 0])
	wins = [int(w[0]), int(w[1])]
	engine.from_dict(data.engine)
	if engine.snakes.is_empty() or engine.game_over:
		_start_game(mode)
		return
	start_overlay.visible = false
	game_over_dialog.visible = false
	swipes.clear()
	step_timer.stop()
	step_timer.wait_time = VERSUS_STEP_SECONDS if _versus() else STEP_SECONDS
	running = true
	waiting_start = true
	_update_hint()
	_render()
	board_bg.queue_redraw()

## Shown on Home's Resume button.
func _resume_text() -> String:
	var data = SaveUtil.read(SAVE_PATH)
	if data == null:
		return ""
	var m := int(data.get("mode", Mode.SOLO))
	var ss: Array = data.get("engine", {}).get("snakes", [])
	if m == Mode.SOLO or ss.size() < 2:
		return tr("Score: %d") % (int(ss[0].get("s", 0)) if not ss.is_empty() else 0)
	return tr("Green %d — %d Blue") % [int(ss[0].get("s", 0)), int(ss[1].get("s", 0))]

# ---------- Home screen (home_kit.gd) ----------

func _build_home() -> void:
	home = HomeKit.new({
		# Carousel standard since 2026-12-23 (snake_carousel.gd). Was "landing": "cinema",
		# "landing_style": MenuStyles (S7 Diegetic Cinema, nine small text rows).
		"landing": "carousel",
		"landing_style": Carousel,
		"card_look": Callable(Carousel, "card_look"),
		"pause_look": Callable(Carousel, "pause_look"),
		"thread": Callable(Carousel, "thread"),
		"menu_color": Color("8cff3a"),
		"records": true,       # one 🏆 Records screen (leaderboard, achievements, stats)
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"title_font": "res://games/snake/title.ttf",
		"title_colors": [Color("8cff3a"), Color("ff3ec8"), Color("3ee0ff")],
		"landing_colors": [Color("020806"), Color("0a2416")],
		"retro": true,
		"help": preload("res://scripts/games/snake/snake_help.gd"),
		"info": info,
		"play_look": "snake", "play_color": Color("8fd03c"),  # STANDARDS §9.8a
		"accent": HomeKit.LIME,
		"subtitle": "Eat, grow, don't crash. Swipe anywhere to turn.",
		"art": ART,
		"logo": _draw_home_logo,
		"modes": [
			{"text": "🐍 Solo", "sub": "Beat your best score", "action": _start_game.bind(Mode.SOLO)},
			{"text": "🤖 vs Computer", "sub": "Make its snake crash first", "action": _start_game.bind(Mode.VS_CPU)},
			{"text": "👥 2 Players", "sub": "Same phone: bottom half vs top half", "multi": true, "action": _start_game.bind(Mode.TWO_PLAYER)},
		] + ([{"text": "🌐 Online", "sub": "Play a friend on another phone", "multi": true, "color": HomeKit.PURPLE, "action": _on_online_pressed}] if online else []),
		"restart": _play_again,
		# (until 2026-12-23: "helps": [{"text": "✂ Shrink", "how": "Cuts your snake to half its length (solo games).", "action": _help_shrink}])
		# The one help is a Continue on the solo result card (money model, owner 2026-12-23), not in the pause menu.
		"daily_helps": true,
		"helps": [{"text": "❤ Continue", "how": "Solo: after a crash, go on from the same spot with a snake half as long. Once a round. Your best score stays as it was before the Continue.", "action": _help_continue, "pause": false}],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"online": online,
		"board_note": "Your best solo score.",
	})
	add_child(home)

func _on_pause_home() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _draw_home_logo(c: Control) -> void:
	var k := minf(c.size.y / 5.0, 34.0)
	var o := Vector2(c.size.x / 2.0 - k * 3.5, c.size.y / 2.0 - k * 1.5)
	var body := [Vector2(0, 2), Vector2(1, 2), Vector2(2, 2), Vector2(2, 1), Vector2(3, 1), Vector2(4, 1), Vector2(5, 1), Vector2(5, 0)]
	var pts := PackedVector2Array()
	for b in body:
		pts.append(o + (b + Vector2(0.5, 0.5)) * k)
	HomeKit.glow_polyline(c, pts, SNAKE_COLORS[0][0], k * 0.3)
	HomeKit.glow_circle(c, pts[pts.size() - 1], k * 0.36, SNAKE_COLORS[0][1], 2.5, 0.6)
	HomeKit.glow_circle(c, o + Vector2(6.8, 0.5) * k, k * 0.28, HomeKit.PINK, 2.5, 0.5)

# ---------- helps (STANDARDS §17) ----------

## ✂ help (solo): the snake loses half its length (at least 3 stay).
func _help_shrink() -> bool:
	if not running or _versus() or engine.game_over or engine.snakes.is_empty():
		return false
	var body: Array = engine.snakes[0].body
	if body.size() <= 4:
		return false
	engine.snakes[0].body = body.slice(0, maxi(3, body.size() / 2))
	_sfx("powerup")
	board.queue_redraw()
	return true
