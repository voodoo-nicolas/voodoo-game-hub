extends Control

## Speed vs the computer -- tap a card that's one higher or lower than a
## centre pile to play it. Be quick: the computer plays at the same time.

## Landing menu style: S9 Arcade Marquee (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/speed/menu_styles.gd")
const SpeedEngine = preload("res://scripts/games/speed/speed_engine.gd")
const CardBacks = preload("res://scripts/games/speed/card_backs.gd")
const HomeKit = preload("res://scripts/games/speed/home_kit.gd")
const SoundLib = preload("res://scripts/games/speed/sound_lib.gd")
# Recorded sounds from the shared library (Dec-2026 audit); the rest stay on the Sfx autoload.
const LIB_SOUNDS := {"card_deal": "casino/card_place", "card_place": "casino/card_place", "card_flip": "casino/card_slide", "card_shuffle": "casino/card_shuffle"}
const Cards = preload("res://scripts/games/speed/speed_cards.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it,
## and the game must still run there (without the ? button).
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"

const COLOR_FELT := Color(0.03, 0.04, 0.1)
const CPU_SPEEDS := [1.8, 1.2, 0.8]

## A help was used in this game: its win is not counted on the board or in the records (§17.2c).
var helped := false
var result_recorded := false  # this game's result is already in the stats
var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit: Home screen + pause menu
var engine: SpeedEngine
var board: Control
var status_label: Label
var level_btn: Button
var cpu_timer: Timer
var stuck_timer: Timer
var start_dialog: ColorRect
var end_dialog: ColorRect
var pause_dialog: ColorRect
var level: int = 1
var running := false
var flash_card: int = -1
var font: Font

## Two players face to face: Player 2's hand is at the top, upside down, and
## both play at once (multi-touch). No computer.
var two_player := false
var touch_seen := false

func _ready() -> void:
	preload("res://scripts/games/speed/speed_i18n.gd").install(self)
	Orientation.lock_portrait()
	font = ThemeDB.fallback_font
	engine = SpeedEngine.new()
	_build_ui()
	_show_start()
	start_dialog.visible = false  # the Home screen picks the speed now
	_table_music()  # [Dec-2026 audit] music from the shared library (owner OK 2026-12-17)

## Background music from the hub's Music library (techno); apps without Music play none.
func _table_music() -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play("techno", self, 0, 2.0)

## Look (STANDARDS §9): "classic" = traditional ivory cards on green felt (default); "voodoo" = the neon
## board. Set by the kit (Options → Look).
var skin: String = "classic"
var bg: ColorRect

func _set_skin(name: String) -> void:
	skin = "voodoo" if name == "voodoo" else "classic"
	if bg:
		bg.color = HomeKit.CLASSIC.felt_dark if skin == "classic" else HomeKit.BG
		if bg.get_child_count() > 0:
			bg.get_child(0).visible = skin != "classic"
	Cards.classic = skin == "classic"
	_redraw_cards()

func _redraw_cards() -> void:
	for n in find_children("*", "CanvasItem", true, false):
		n.queue_redraw()

func _is_classic() -> bool:
	return skin == "classic"

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	bg = HomeKit.backdrop()
	add_child(bg)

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
	var hub_btn := Button.new()
	hub_btn.text = "⏸"
	hub_btn.custom_minimum_size = Vector2(96, 64)
	HomeKit.bare_button(hub_btn, HomeKit.GOLD)  # §19f: a bare icon
	hub_btn.add_theme_font_size_override("font_size", 30)
	hub_btn.pressed.connect(_on_pause_home)
	bar.add_child(hub_btn)
	var title := Label.new()
	title.text = tr("⚡ Speed")
	title.add_theme_font_size_override("font_size", 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(title)
	var restart_btn := Button.new()
	restart_btn.text = "↺"
	restart_btn.custom_minimum_size = Vector2(96, 64)
	HomeKit.bare_button(restart_btn, HomeKit.GOLD)  # §19f: a bare icon
	restart_btn.add_theme_font_size_override("font_size", 30)
	restart_btn.add_theme_font_size_override("font_size", 26)
	restart_btn.pressed.connect(_show_start)
	bar.add_child(restart_btn)

	status_label = Label.new()
	status_label.add_theme_font_size_override("font_size", 25)
	status_label.add_theme_color_override("font_color", Color(1, 0.9, 0.5))
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(status_label)

	board = Control.new()
	board.custom_minimum_size.y = 800  # a sideways window zooms out until the whole table fits (§8.4)
	# portrait-only ok: one centred table that zooms to fit any window
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.mouse_filter = Control.MOUSE_FILTER_STOP
	board.draw.connect(_draw_board)
	board.gui_input.connect(_on_board_input)
	board.resized.connect(board.queue_redraw)
	root.add_child(board)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 30)
	root.add_child(spacer)

	cpu_timer = Timer.new()
	cpu_timer.timeout.connect(_cpu_play)
	add_child(cpu_timer)
	stuck_timer = Timer.new()
	stuck_timer.one_shot = true
	stuck_timer.wait_time = 1.2
	stuck_timer.timeout.connect(_on_stuck_flip)
	add_child(stuck_timer)

	start_dialog = UI.build_dialog(tr("⚡ Speed"), [
		{"text": tr("Start"), "action": _start_game},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	var box: Node = start_dialog.get_meta("message_label").get_parent()
	level_btn = Button.new()
	level_btn.custom_minimum_size = Vector2(320, 64)
	level_btn.add_theme_font_size_override("font_size", 26)
	level_btn.pressed.connect(_cycle_level)
	box.add_child(level_btn)
	box.move_child(level_btn, 2)
	_bare_dialog(start_dialog)
	HomeKit.bare_button(level_btn, HomeKit.GOLD)
	add_child(start_dialog)
	end_dialog = UI.build_dialog("", [
		{"text": tr("Play Again"), "action": _show_start},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	_bare_dialog(end_dialog)
	add_child(end_dialog)
	pause_dialog = UI.build_dialog(tr("Paused"), [
		{"text": tr("Resume"), "action": _resume},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	])
	_bare_dialog(pause_dialog)
	add_child(pause_dialog)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(preload("res://scripts/games/speed/speed_help.gd"))
	_build_home()
	if info:
		add_child(info)
	add_child(SettingsDrawer.new())

func _cycle_level() -> void:
	level = (level + 1) % CPU_SPEEDS.size()
	_update_level_text()

func _update_level_text() -> void:
	var names := [tr("Relaxed"), tr("Quick"), tr("Lightning")]
	level_btn.text = tr("Computer: %s") % names[level]

func _show_start() -> void:
	running = false
	cpu_timer.stop()
	stuck_timer.stop()
	end_dialog.visible = false
	engine.new_game()
	_update_level_text()
	start_dialog.get_meta("message_label").text = tr("Play cards one higher or lower than a centre pile. Empty your cards first!")
	start_dialog.visible = true
	status_label.text = ""
	board.queue_redraw()

func _start_game() -> void:
	helped = false
	result_recorded = false
	running = true
	cpu_timer.wait_time = CPU_SPEEDS[level]
	if not two_player:
		cpu_timer.start()
	status_label.text = tr("Go!")
	_check_state()

func _resume() -> void:
	running = true
	if not two_player:
		cpu_timer.start()
	_check_state()

## Leaving the app mid-race pauses it.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_node_ready() and running and home:
			home.pause()
			return
		if is_node_ready() and running:
			running = false
			cpu_timer.stop()
			stuck_timer.stop()
			pause_dialog.visible = true

func _cpu_play() -> void:
	if not running or two_player:
		return
	for c in engine.hands[1]:
		var t := engine.target_for(c, randi() % 2)
		if t >= 0:
			engine.play(1, c, t)
			_sfx("card_place")
			# a little human-like jitter
			cpu_timer.wait_time = CPU_SPEEDS[level] * randf_range(0.7, 1.3)
			break
	_check_state()

func _check_state() -> void:
	board.queue_redraw()
	if engine.winner != -1:
		running = false
		cpu_timer.stop()
		stuck_timer.stop()
		if two_player:
			var msg := tr("Player %d wins!") % (engine.winner + 1)
			if info and not result_recorded:
				result_recorded = true
				info.add("2-player games")
				info.celebrate(msg)
			end_dialog.get_meta("message_label").text = msg
			end_dialog.visible = true
			return
		end_dialog.get_meta("message_label").text = (tr("You win!") if engine.winner == 0 else tr("The computer was faster!")) + _record_result("win" if engine.winner == 0 else "loss")
		end_dialog.visible = true
		return
	if engine.stuck():
		status_label.text = tr("Nobody can play — flipping new centre cards...")
		if stuck_timer.is_stopped():
			stuck_timer.start()
	elif two_player:
		status_label.text = tr("Player 1: %d cards left  ·  Player 2: %d") % [engine.cards_left(0), engine.cards_left(1)]
	else:
		status_label.text = tr("You: %d cards left  ·  Computer: %d") % [engine.cards_left(0), engine.cards_left(1)]

func _on_stuck_flip() -> void:
	if not running:
		return
	var before := [engine.top(0), engine.top(1)]
	engine.flip()
	_sfx("card_flip")
	if [engine.top(0), engine.top(1)] == before and engine.stuck():
		# nothing left to flip: fewest cards wins
		engine.winner = 0 if engine.cards_left(0) <= engine.cards_left(1) else 1
	_check_state()

# ---------- drawing ----------

func _card_size() -> Vector2:
	var w: float = min(120.0, (board.size.x - 40.0) / 5.4)
	return Vector2(w, w * 1.4)

func _center_rects() -> Array:
	var cs := _card_size() * 1.15
	var y := board.size.y / 2.0 - cs.y / 2.0
	return [Rect2(Vector2(board.size.x / 2.0 - cs.x - 14, y), cs), Rect2(Vector2(board.size.x / 2.0 + 14, y), cs)]

func _hand_rects(p: int = 0) -> Array:
	var cs := _card_size()
	var out: Array = []
	var n: int = engine.hands[p].size()
	var step := cs.x + 8.0
	var x0 := (board.size.x - (step * (n - 1) + cs.x)) / 2.0
	for i in n:
		if p == 0:
			out.append(Rect2(Vector2(x0 + i * step, board.size.y - cs.y - 50.0), cs))
		else:
			# Player 2 sits opposite: their cards run right-to-left along the top.
			out.append(Rect2(Vector2(board.size.x - (x0 + i * step) - cs.x, 50.0), cs))
	return out

## A card drawn upside down (for the player across the table).
func _draw_flipped(rect: Rect2, card: int, face_up: bool, hilite: bool) -> void:
	var c := rect.get_center()
	board.draw_set_transform(c, PI, Vector2.ONE)
	Cards.draw_card(board, Rect2(-rect.size / 2.0, rect.size), card, face_up, hilite)
	board.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _flipped_text(center: Vector2, text: String, size: int) -> void:
	board.draw_set_transform(center, PI, Vector2.ONE)
	board.draw_string(font, Vector2(-300, size * 0.35), text, HORIZONTAL_ALIGNMENT_CENTER, 600, size, Color(0.85, 0.9, 0.85))
	board.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_board() -> void:
	if engine.hands[0].is_empty() and engine.draws[0].is_empty() and engine.winner == -1:
		return
	var cs := _card_size()
	var small := cs * 0.7
	if two_player:
		# Player 2's hand, face up and upside down, across the table.
		var top_rects := _hand_rects(1)
		for i in top_rects.size():
			var c2: int = engine.hands[1][i]
			_draw_flipped(top_rects[i], c2, true, running and engine.target_for(c2) >= 0)
		_flipped_text(Vector2(board.size.x / 2.0, 24), tr("Player 2 — draw pile: %d") % engine.draws[1].size(), 22)
	else:
		# computer's hand (backs) and pile
		var n: int = engine.hands[1].size()
		var x0 := (board.size.x - (n * (small.x + 6))) / 2.0
		for i in n:
			Cards.draw_card(board, Rect2(Vector2(x0 + i * (small.x + 6), 36), small), 0, false)
		board.draw_string(font, Vector2(0, 26), tr("Computer — draw pile: %d") % engine.draws[1].size(),
			HORIZONTAL_ALIGNMENT_CENTER, board.size.x, 22, Color(0.85, 0.9, 0.85))
	var centers := _center_rects()
	for k in 2:
		Cards.draw_card(board, centers[k], engine.top(k))
		var side := Rect2(Vector2(20 if k == 0 else board.size.x - 20 - small.x, centers[k].position.y + 20), small)
		if engine.sides[k].is_empty():
			Cards.draw_card(board, side, -1)
		else:
			Cards.draw_card(board, side, 0, false)
		board.draw_string(font, side.position + Vector2(0, side.size.y + 24), str(engine.sides[k].size()),
			HORIZONTAL_ALIGNMENT_CENTER, side.size.x, 20, Color(0.85, 0.9, 0.85))
	var rects := _hand_rects()
	for i in rects.size():
		var c: int = engine.hands[0][i]
		var ok: bool = running and engine.target_for(c) >= 0
		Cards.draw_card(board, rects[i], c, true, ok or c == flash_card)
	board.draw_string(font, Vector2(0, board.size.y - 14), (tr("Player 1 — draw pile: %d") if two_player else tr("Your draw pile: %d")) % engine.draws[0].size(),
		HORIZONTAL_ALIGNMENT_CENTER, board.size.x, 22, Color(0.85, 0.9, 0.85))

func _on_board_input(event: InputEvent) -> void:
	var pos := Vector2.ZERO
	if event is InputEventScreenTouch and event.pressed:
		touch_seen = true
		pos = event.position
	# On a touchscreen the mouse click is the phone's emulated copy of the
	# same tap (it arrives first), which could play a second card.
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not touch_seen \
			and not DisplayServer.is_touchscreen_available():
		pos = event.position
	else:
		return
	if not running:
		return
	for p in ([0, 1] if two_player else [0]):
		var rects := _hand_rects(p)
		for i in rects.size():
			if rects[i].has_point(pos):
				var c: int = engine.hands[p][i]
				# play on the pile nearest to where the card is
				var prefer := 0 if rects[i].get_center().x < board.size.x / 2.0 else 1
				var t := engine.target_for(c, prefer)
				if t >= 0:
					engine.play(p, c, t)
					_sfx("card_place")
					_check_state()
				return


## Records this game's result in the stats once (end checks can run again
## after a game is over) and returns the recap line for the end screen.
func _record_result(outcome: String) -> String:
	if not info:
		return ""
	if helped and outcome == "win":
		result_recorded = true
		return "\n" + tr("Won with a hint: not counted in the records.")
	if not result_recorded:
		result_recorded = true
		info.result(outcome)
	return "\n" + info.summary()

# ---------- Home screen (home_kit.gd) ----------

const TITLE_FOR_HOME := preload("res://scripts/games/speed/speed_help.gd").TITLE

func _build_home() -> void:
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S9 Arcade Marquee; colours complementary orange/blue.
		"landing": "marquee",
		"landing_style": MenuStyles,
		"title_font": "res://games/speed/title.ttf",
		"title_colors": [Color("ff8a1e"), Color("1e8aff")],
		"landing_colors": [Color("0a0a1c"), Color("1a1440")],
		"menu_color": Color("ff8a1e"),
		"help": preload("res://scripts/games/speed/speed_help.gd"),
		"info": info,
		"play_look": "chevrons", "play_color": Color("ff5a3c"),  # STANDARDS §9.8a
		"accent": HomeKit.PINK,
		"subtitle": "No turns — race the computer to empty your hand.",
		"logo": _draw_home_logo,
		"solo_heading": "vs Computer",
		"modes": [
			{"text": "🐢 Relaxed", "row": "lvl", "color": HomeKit.LIME, "action": _start_level.bind(0)},
			{"text": "🐇 Quick", "row": "lvl", "color": HomeKit.CYAN, "action": _start_level.bind(1)},
			{"text": "⚡ Lightning", "row": "lvl", "color": HomeKit.PINK, "action": _start_level.bind(2)},
			{"text": "👥 2 Players", "sub": "Face to face — both play at once", "multi": true, "action": _start_two},
		],
		"restart": _show_start,
		"pause": "carousel", "pause_plain": true,  # §19f: pause menu as bare words
		"daily_helps": true,  # money model (owner 2026-12-23): 1 help per 12 h, subscribers 5 a day
		"options": _add_card_backs,
		"helps": [{"text": "💡 Hint", "how": "Plays one of your cards that fits a pile. A race won with a hint is not counted in Wins.", "action": _help_play}],
		"board": "Wins",
		"board_note": "Races won against the computer.",
	})
	add_child(home)
	CardBacks.refresh(HomeKit.full_access())

func _on_pause_home() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _draw_home_logo(c: Control) -> void:
	var h := minf(c.size.y * 0.85, 150.0)
	var w := h * 0.68
	var ctr := Vector2(c.size.x / 2.0, c.size.y / 2.0)
	Cards.draw_card(c, Rect2(ctr + Vector2(-w * 1.15, -h / 2.0), Vector2(w, h)), 8)
	Cards.draw_card(c, Rect2(ctr + Vector2(w * 0.15, -h / 2.0), Vector2(w, h)), 22)
	for k in 3:
		HomeKit.glow_line(c, ctr + Vector2(-w * 1.55 - k * 8, -h * 0.2 + k * h * 0.2), ctr + Vector2(-w * 1.3 - k * 8, -h * 0.2 + k * h * 0.2), HomeKit.GOLD, 2.0)

func _start_two() -> void:
	two_player = true
	_show_start()
	start_dialog.visible = false
	_start_game()

func _start_level(l: int) -> void:
	level = l
	two_player = false
	_show_start()
	start_dialog.visible = false
	_start_game()

func _sfx(sound: String) -> void:
	if LIB_SOUNDS.has(sound):
		SoundLib.play(self, LIB_SOUNDS[sound], -4.0)
		return
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

# ---------- helps (STANDARDS §17) ----------

## 💡 help (against the computer): plays one of your cards that fits a pile.
func _help_play() -> bool:
	if not running or two_player:
		return false
	for c in engine.hands[0]:
		var t := engine.target_for(c)
		if t >= 0:
			helped = true
			engine.play(0, c, t)
			_sfx("card_place")
			_check_state()
			return true
	return false

## §19f: only the first button of a pop-up keeps its box.
func _bare_dialog(d: Control) -> void:
	for b in d.find_children("*", "Button", true, false).slice(1):
		if b.text == tr("Start"):   # the card's main button: the level line above it is the bare one
			continue
		HomeKit.bare_button(b, HomeKit.BUTTON)

## ⚙ Options: the card backs (subscriber looks).
func _add_card_backs(body: VBoxContainer) -> void:
	CardBacks.add_options(home, body, _redraw_cards)

## Reviews for hub.py boxes (tools/box_steps.json).
func review_play() -> void:
	home.play_now(_start_level.bind(0))
	cpu_timer.stop()

func review_win() -> void:
	engine.winner = 0
	_check_state()
