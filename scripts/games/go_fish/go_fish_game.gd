extends Control

## Go Fish vs the computer, or two players passing the phone -- tap one of
## your cards to ask for that rank. With two players a cover screen hides
## the hands whenever the phone changes hands.

## Landing menu style: S2 Center Ring (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/go_fish/menu_styles.gd")
const GFEngine = preload("res://scripts/games/go_fish/go_fish_engine.gd")
const CardBacks = preload("res://scripts/games/go_fish/card_backs.gd")
const HomeKit = preload("res://scripts/games/go_fish/home_kit.gd")
const SoundLib = preload("res://scripts/games/go_fish/sound_lib.gd")
# Recorded sounds from the shared library (Dec-2026 audit); the rest stay on the Sfx autoload.
const LIB_SOUNDS := {"card_deal": "casino/card_place", "card_place": "casino/card_place", "card_flip": "casino/card_slide", "card_shuffle": "casino/card_shuffle"}
const Cards = preload("res://scripts/games/go_fish/go_fish_cards.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it,
## and the game must still run there (without the ? button).
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"

const COLOR_FELT := Color(0.03, 0.04, 0.1)
const SaveUtil = preload("res://scripts/common/save_util.gd")
const SAVE_PATH := "user://go_fish_save.json"

## A help was used in this game: its win is not counted on the board or in the records (§17.2c).
var helped := false
var result_recorded := false  # this game's result is already in the stats
var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit: Home screen + pause menu
var engine: GFEngine
var board: Control
var status_label: Label
var log_text: String = ""
var cpu_timer: Timer
var end_dialog: ColorRect
var started := false  # a game is on (not just the one behind Home)
var font: Font
## Two players on one phone: `viewer` is whose hand is face up.
var hotseat := false
var viewer: int = 0
var cover: ColorRect
var cover_label: Label

func _ready() -> void:
	preload("res://scripts/games/go_fish/go_fish_i18n.gd").install(self)
	Orientation.lock_portrait()
	font = ThemeDB.fallback_font
	engine = GFEngine.new()
	_build_ui()
	_start_new_game()
	started = false
	_table_music()  # [Dec-2026 audit] music from the shared library (owner OK 2026-12-17)

## Background music from the hub's Music library (lively); apps without Music play none.
func _table_music() -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play("lively", self, 2, 2.0)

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
	HomeKit.bare_button(hub_btn, HomeKit.CYAN)  # §19f: a bare icon
	hub_btn.add_theme_font_size_override("font_size", 30)
	hub_btn.pressed.connect(_on_pause_home)
	bar.add_child(hub_btn)
	var title := Label.new()
	title.text = tr("🐟 Go Fish")
	title.add_theme_font_size_override("font_size", 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(title)
	var new_btn := Button.new()
	new_btn.text = tr("New")
	new_btn.add_theme_font_size_override("font_size", 26)
	new_btn.custom_minimum_size = Vector2(96, 64)
	HomeKit.bare_button(new_btn, HomeKit.CYAN)  # §19f
	new_btn.pressed.connect(_start_new_game)
	bar.add_child(new_btn)

	status_label = Label.new()
	status_label.add_theme_font_size_override("font_size", 26)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.add_theme_color_override("font_color", Color(1, 0.9, 0.5))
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
	cpu_timer.one_shot = true
	cpu_timer.wait_time = 1.3
	cpu_timer.timeout.connect(_cpu_turn)
	add_child(cpu_timer)

	end_dialog = UI.build_dialog("", [
		{"text": tr("Play Again"), "action": _start_new_game},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	_bare_dialog(end_dialog)
	add_child(end_dialog)
	_build_cover()
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(preload("res://scripts/games/go_fish/go_fish_help.gd"))
	_build_home()
	if info:
		add_child(info)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.5)  # the hand fills the bottom edge
	add_child(drawer)

func _start_new_game() -> void:
	started = true
	helped = false
	result_recorded = false
	cpu_timer.stop()
	engine.new_game()
	_sfx("card_shuffle")
	end_dialog.visible = false
	viewer = 0
	cover.visible = false
	log_text = tr("Tap one of your cards to ask the computer for that rank.")
	if hotseat:
		log_text = tr("Tap one of your cards to ask the other player for that rank.")
		viewer = -1  # nobody has looked yet: start behind the cover
	_begin_turn()

func _pname(p: int) -> String:
	if hotseat:
		return tr("Player %d") % (p + 1)
	return tr("You") if p == 0 else tr("Computer")

## The seat whose hand is face up on this phone.
func _me() -> int:
	return maxi(0, viewer) if hotseat else 0

func _build_cover() -> void:
	cover = ColorRect.new()
	cover.color = Color(0.01, 0.02, 0.06, 1.0)
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.mouse_filter = Control.MOUSE_FILTER_STOP
	cover.visible = false
	add_child(cover)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 30)
	center.add_child(box)
	cover_label = Label.new()
	cover_label.add_theme_font_size_override("font_size", 34)
	cover_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cover_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cover_label.custom_minimum_size = Vector2(560, 0)
	box.add_child(cover_label)
	var go := Button.new()
	go.text = tr("I'm ready")
	go.custom_minimum_size = Vector2(360, 90)
	go.add_theme_font_size_override("font_size", 32)
	go.pressed.connect(_on_cover_ready)
	box.add_child(go)

func _on_cover_ready() -> void:
	cover.visible = false
	viewer = engine.turn
	_begin_turn()

func _rank_name(r: int) -> String:
	return Cards.rank_str(r)

func _begin_turn() -> void:
	if engine.is_over():
		_finish()
		return
	var skipped := not engine.prepare_turn()
	if skipped:
		# that player had no cards and the deck is empty
		_begin_turn()
		return
	if hotseat and viewer != engine.turn:
		cover_label.text = log_text + "\n\n" + tr("Pass the phone to %s") % _pname(engine.turn)
		cover.visible = true
		board.queue_redraw()
		return
	engine.hands[_me()].sort_custom(func(a, b): return GFEngine.rank(a) < GFEngine.rank(b))
	if hotseat:
		status_label.text = tr("%s, ask for a rank.") % _pname(engine.turn)
	elif engine.turn == 0:
		status_label.text = tr("Your turn — ask for a rank.")
	else:
		status_label.text = tr("Computer's turn...")
		cpu_timer.start()
	board.queue_redraw()

func _describe(who_asks: int, r: int, res: Dictionary) -> String:
	var rn := _rank_name(r)
	var msg: String
	if hotseat:
		var asker := _pname(who_asks)
		var other := _pname(1 - who_asks)
		if res.got > 0:
			msg = tr("%s asked for %s — %s handed over %d!") % [asker, rn, other, res.got]
		else:
			msg = tr("%s asked for %s — go fish!") % [asker, rn]
			if res.again:
				msg += " " + tr("They drew it and go again.")
		for b in res.new_books:
			msg += "\n" + tr("%s made a book of %s!") % [asker, _rank_name(b)]
		return msg
	if who_asks == 0:
		if res.got > 0:
			msg = tr("The computer gives you %d × %s!") % [res.got, rn]
		elif res.drew >= 0:
			msg = tr("Go fish! You drew %s.") % Cards.label(res.drew)
			if res.again:
				msg += " " + tr("That's what you asked for — go again!")
		else:
			msg = tr("Go fish! The pond is empty.")
	else:
		if res.got > 0:
			msg = tr("Computer asked for %s — you hand over %d.") % [rn, res.got]
		else:
			msg = tr("Computer asked for %s — go fish!") % rn
			if res.again:
				msg += " " + tr("It drew one and goes again.")
	for b in res.new_books:
		msg += "\n" + (tr("You made a book of %s!") if who_asks == 0 else tr("Computer made a book of %s.")) % _rank_name(b)
	return msg

func _cpu_turn() -> void:
	if engine.turn != 1 or engine.is_over():
		return
	var r := engine.cpu_pick()
	var res := engine.ask(r)
	_ask_sfx(res)
	log_text = _describe(1, r, res)
	_begin_turn()

func _finish() -> void:
	var a: int = engine.books[0].size()
	var b: int = engine.books[1].size()
	cover.visible = false
	if hotseat:
		var head := tr("It's a tie!") if a == b else tr("%s wins!") % _pname(0 if a > b else 1)
		if info and not result_recorded:
			result_recorded = true
			info.add("2-player games")
			info.celebrate(head)
		SaveUtil.delete(SAVE_PATH)
		end_dialog.get_meta("message_label").text = tr("Books: %s %d, %s %d.") % [_pname(0), a, _pname(1), b] + "\n" + head
		end_dialog.visible = true
		board.queue_redraw()
		return
	var msg := tr("Books: you %d, computer %d.") % [a, b] + "\n"
	msg += tr("You win!") if a > b else tr("You lose!")
	msg += _record_result("win" if a > b else "loss")
	end_dialog.get_meta("message_label").text = msg
	end_dialog.visible = true
	board.queue_redraw()

# ---------- drawing ----------

func _card_size() -> Vector2:
	var w: float = min(120.0, board.size.x / 6.0)
	return Vector2(w, w * 1.4)

func _hand_rects() -> Array:
	var cs := _card_size()
	var n: int = engine.hands[_me()].size()
	var out: Array = []
	var per_row: int = n if n <= 8 else ceili(n / 2.0)
	var rows: int = ceili(float(n) / max(1, per_row))
	for i in n:
		var row: int = i / per_row
		var col: int = i % per_row
		var in_row: int = min(per_row, n - row * per_row)
		var step: float = min(cs.x + 6.0, (board.size.x - 20.0 - cs.x) / max(1, in_row - 1))
		var x0: float = (board.size.x - (step * (in_row - 1) + cs.x)) / 2.0
		out.append(Rect2(Vector2(x0 + col * step, board.size.y - cs.y - 10.0 - (rows - 1 - row) * cs.y * 0.6), cs))
	return out

func _draw_books(y: float, p: int) -> void:
	var small := _card_size() * 0.45
	var list: Array = engine.books[p]
	for i in list.size():
		Cards.draw_card(board, Rect2(Vector2(20 + i * (small.x * 0.55), y), small), list[i] - 1)

func _draw_board() -> void:
	if engine.hands[0].is_empty() and engine.hands[1].is_empty() and engine.deck.is_empty() and engine.books[0].is_empty():
		return
	if hotseat and cover.visible:
		return  # nothing on show while the phone changes hands
	var me := _me()
	var them := 1 - me
	var cs := _card_size()
	var small := cs * 0.5
	var n: int = engine.hands[them].size()
	var spread: float = min(small.x * 0.4, 300.0 / max(1, n))
	var x0 := board.size.x / 2.0 - (spread * (n - 1) + small.x) / 2.0
	for k in n:
		Cards.draw_card(board, Rect2(Vector2(x0 + k * spread, 34), small), 0, false)
	var top_line := tr("Computer: %d cards, %d books") % [n, engine.books[them].size()]
	if hotseat:
		top_line = tr("%s: %d cards, %d books") % [_pname(them), n, engine.books[them].size()]
	board.draw_string(font, Vector2(0, 24), top_line, HORIZONTAL_ALIGNMENT_CENTER, board.size.x, 22, Color(0.85, 0.9, 0.85))
	_draw_books(34 + small.y + 10, them)
	# the pond
	var pond := Rect2(Vector2(board.size.x / 2.0 - cs.x / 2.0, board.size.y * 0.3), cs)
	if engine.deck.is_empty():
		Cards.draw_card(board, pond, -1)
	else:
		for k in min(4, engine.deck.size()):
			Cards.draw_card(board, Rect2(pond.position + Vector2(k * 3, -k * 3), cs), 0, false)
	board.draw_string(font, pond.position + Vector2(-100, cs.y + 30), tr("Pond: %d") % engine.deck.size(),
		HORIZONTAL_ALIGNMENT_CENTER, cs.x + 200, 25, Color(0.85, 0.9, 0.85))
	# log text between pond and hand
	var log_y := pond.position.y + cs.y + 70
	# wrapped to the board's width, so long (Spanish) lines stay on screen
	board.draw_multiline_string(font, Vector2(10, log_y), log_text, HORIZONTAL_ALIGNMENT_CENTER, board.size.x - 20, 25, 4, Color(1, 1, 1))
	var rects := _hand_rects()
	var top_y: float = rects[0].position.y if not rects.is_empty() else board.size.y - cs.y
	board.draw_string(font, Vector2(20, top_y - 64), tr("Your books: %d") % engine.books[me].size(),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.85, 0.9, 0.85))
	_draw_books(top_y - 56, me)
	for i in rects.size():
		Cards.draw_card(board, rects[i], engine.hands[me][i], true, engine.turn == me)

func _on_board_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if engine.turn != _me() or engine.is_over() or end_dialog.visible or (hotseat and cover.visible):
		return
	var rects := _hand_rects()
	for i in range(rects.size() - 1, -1, -1):
		if rects[i].has_point(event.position):
			var asker: int = engine.turn
			var r := GFEngine.rank(engine.hands[asker][i])
			var res := engine.ask(r)
			_ask_sfx(res)
			if hotseat:
				log_text = _describe(asker, r, res)
			else:
				log_text = tr("You asked for %s.") % _rank_name(r) + " " + _describe(0, r, res)
			_begin_turn()
			return


## Records this game's result in the stats once (end checks can run again
## after a game is over) and returns the recap line for the end screen.
func _record_result(outcome: String) -> String:
	SaveUtil.delete(SAVE_PATH)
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

const TITLE_FOR_HOME := preload("res://scripts/games/go_fish/go_fish_help.gd").TITLE

func _build_home() -> void:
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S2 Center Ring; colours analogous blues/teal.
		"landing": "ring",
		"landing_style": MenuStyles,
		"title_font": "res://games/go_fish/title.ttf",
		"title_colors": [Color("3cc8ff"), Color("2ee6c8"), Color("4d7cff")],
		"landing_colors": [Color("04142a"), Color("0a2f52")],
		"menu_color": Color("2ee6c8"),
		"help": preload("res://scripts/games/go_fish/go_fish_help.gd"),
		"info": info,
		"play_look": "fish", "play_color": Color("2fb8e8"),  # STANDARDS §9.8a
		"accent": HomeKit.CYAN,
		"subtitle": "Ask for ranks, collect books of four. You vs the computer.",
		"logo": _draw_home_logo,
		"modes": [
			{"text": "🐟  Play", "sub": "vs the computer", "action": _fresh_game.bind(false)},
			{"text": "👥 2 Players", "sub": "Pass the phone; hands stay hidden", "multi": true, "action": _fresh_game.bind(true)},
		],
		"resume_text": _resume_text,
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"restart": _start_new_game,
		"pause": "carousel", "pause_plain": true,  # §19f: pause menu as bare words
		"daily_helps": true,  # money model (owner 2026-12-23): 1 help per 12 h, subscribers 5 a day
		"options": _add_card_backs,
		"helps": [{"text": "🔍 Sure catch", "how": "Asks for a rank the computer is holding: a sure catch. A game won with it is not counted in Wins.", "action": _help_ask}],
		"board": "Wins",
		"board_note": "Games won against the computer.",
	})
	add_child(home)
	CardBacks.refresh(HomeKit.full_access())

func _on_pause_home() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _draw_home_logo(c: Control) -> void:
	var h := minf(c.size.y, 170.0)
	var ctr := Vector2(c.size.x / 2.0, c.size.y / 2.0)
	# a neon fish
	var body := PackedVector2Array()
	for i in 33:
		var a := TAU * i / 32.0
		body.append(ctr + Vector2(cos(a) * h * 0.32, sin(a) * h * 0.18))
	HomeKit.glow_polyline(c, body, HomeKit.CYAN, 3.0)
	var tail := PackedVector2Array([ctr + Vector2(h * 0.3, 0), ctr + Vector2(h * 0.55, -h * 0.17), ctr + Vector2(h * 0.55, h * 0.17)])
	HomeKit.glow_polyline(c, tail, HomeKit.CYAN, 3.0, true)
	HomeKit.glow_circle(c, ctr + Vector2(-h * 0.18, -h * 0.04), h * 0.035, Color.WHITE, 2.0, 1.0)
	for k in 3:
		HomeKit.glow_circle(c, ctr + Vector2(-h * (0.42 + k * 0.08), -h * (0.18 + k * 0.1)), h * (0.025 + k * 0.01), HomeKit.BLUE, 1.5)

func _fresh_game(two: bool = false) -> void:
	hotseat = two
	SaveUtil.delete(SAVE_PATH)
	_start_new_game()

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null:
		return ""
	return tr("2 Players") if bool(d.get("two", false)) else tr("vs Computer")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

func _save_game() -> void:
	if not started or engine.is_over():
		return
	var mem: Array = []
	for r in engine.cpu_memory:
		mem.append(int(r))
	SaveUtil.write(SAVE_PATH, {"hands": engine.hands, "deck": engine.deck, "books": engine.books,
		"turn": engine.turn, "memory": mem, "two": hotseat, "helped": helped})

static func _ints(a: Variant) -> Array:
	var out: Array = []
	for v in a:
		out.append(int(v))
	return out

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null:
		_start_new_game()
		return
	hotseat = bool(d.get("two", false))
	_start_new_game()
	cpu_timer.stop()
	cover.visible = false
	viewer = -1
	helped = bool(d.get("helped", false))
	engine.hands = [_ints(d.hands[0]), _ints(d.hands[1])]
	engine.deck = _ints(d.deck)
	engine.books = [_ints(d.books[0]), _ints(d.books[1])]
	engine.turn = int(d.turn)
	engine.cpu_memory = {}
	for r in d.get("memory", []):
		engine.cpu_memory[int(r)] = true
	_begin_turn()

func _sfx(sound: String) -> void:
	if LIB_SOUNDS.has(sound):
		SoundLib.play(self, LIB_SOUNDS[sound], -4.0)
		return
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

func _ask_sfx(res: Dictionary) -> void:
	if not res.get("new_books", []).is_empty():
		_sfx("pickup")
	elif int(res.get("got", 0)) > 0:
		_sfx("card_place")
	else:
		_sfx("card_deal")  # go fish: drew from the pond

# ---------- helps (STANDARDS §17) ----------

## 🔍 help (against the computer): asks for a rank it really holds.
func _help_ask() -> bool:
	if hotseat or engine.turn != _me() or engine.is_over() or end_dialog.visible:
		return false
	var other: int = 1 - engine.turn
	for r in engine.ranks_in_hand(engine.turn):
		if engine.count_rank(other, r) > 0:
			helped = true
			var res := engine.ask(r)
			_ask_sfx(res)
			log_text = tr("You asked for %s.") % _rank_name(r) + " " + _describe(0, r, res)
			_begin_turn()
			return true
	return false

## §19f: only the first button of a pop-up keeps its box.
func _bare_dialog(d: Control) -> void:
	for b in d.find_children("*", "Button", true, false).slice(1):
		HomeKit.bare_button(b, HomeKit.BUTTON)

## ⚙ Options: the card backs (subscriber looks).
func _add_card_backs(body: VBoxContainer) -> void:
	CardBacks.add_options(home, body, _redraw_cards)

## Review for hub.py boxes (tools/box_steps.json).
func review_win() -> void:
	engine.books = [[1, 3, 5, 7, 9, 11, 13], [2, 4, 6, 8, 10, 12]]
	_finish()
