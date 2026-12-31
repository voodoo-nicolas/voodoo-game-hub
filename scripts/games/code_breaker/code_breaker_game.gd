extends Control

## Code Breaker -- pick colours from the palette to fill the current row, then
## Check. Black pegs = right colour in the right spot, white = right colour,
## wrong spot. Tap a filled slot in the current row to clear it.

## Landing menu style: S7 Diegetic Cinema (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/code_breaker/menu_styles.gd")
const CBEngine = preload("res://scripts/games/code_breaker/code_breaker_engine.gd")
const HomeKit = preload("res://scripts/games/code_breaker/home_kit.gd")
const Extras = preload("res://scripts/games/code_breaker/game_extras.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it,
## and the game must still run there (without the ? button).
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const SaveUtil = preload("res://scripts/common/save_util.gd")
const SoundLib = preload("res://scripts/games/code_breaker/sound_lib.gd")
# Recorded sounds from the shared library (2026-12-15 audit); the rest stay on the Sfx autoload.
const LIB_SOUNDS := {"peg": "impact/wood_light", "invalid": "ui/wrong"}
const SAVE_PATH := "user://code_breaker_save.json"

const PEG_COLORS := [Color(0.93, 0.26, 0.26), Color(0.26, 0.6, 0.95), Color(0.3, 0.8, 0.35),
	Color(0.98, 0.84, 0.2), Color(0.7, 0.4, 0.95), Color(0.98, 0.55, 0.15)]

var result_recorded := false  # this game's result is already in the stats
var info = null  # GameInfo; null on apps without it, so guard every use
var help_btn: Button
var helped := false   # a 💡 was used in this puzzle: it sets no records, for anybody
var home  # HomeKit: Home screen + pause menu
var extras  # Extras: subscriber backgrounds, focus pause, wide layout (game_extras.gd)
var engine: CBEngine
var board: Control
var current: Array = []
var end_dialog: ColorRect
var check_btn: Button
var hint_label: Label
## Two players: the code master picks the secret first (setting = true).
var two_player := false
var setting := false
var color_box: HBoxContainer
var action_box: Control
var started := false  # a game is on (not just the one behind Home)

func _ready() -> void:
	preload("res://scripts/games/code_breaker/code_breaker_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = CBEngine.new()
	_build_ui()
	_play_music()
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
	root.add_theme_constant_override("separation", 12)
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
	title.text = tr("🧠 Code Breaker")
	title.add_theme_font_size_override("font_size", 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(title)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	help_btn = Button.new()   # 💡 in the bar (it was only in the pause menu)
	help_btn.custom_minimum_size = Vector2(64, 64)
	help_btn.add_theme_font_size_override("font_size", 26)
	help_btn.pressed.connect(func(): home.try_help(_help_peg))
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

	var hint := Label.new()
	hint_label = hint
	hint.text = tr("Crack the 4-colour code in 10 tries.\n● right colour & spot   ○ right colour, wrong spot")
	hint.add_theme_font_size_override("font_size", 24)
	hint.add_theme_color_override("font_color", Color(0.7, 0.7, 0.78))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(hint)

	board = Control.new()
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.mouse_filter = Control.MOUSE_FILTER_STOP
	board.draw.connect(_draw_board)
	board.gui_input.connect(_on_board_input)
	board.resized.connect(board.queue_redraw)
	root.add_child(board)

	var palette := HBoxContainer.new()
	palette.alignment = BoxContainer.ALIGNMENT_CENTER
	palette.add_theme_constant_override("separation", 12)
	root.add_child(palette)
	for i in CBEngine.COLORS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(88, 88)
		b.focus_mode = Control.FOCUS_NONE
		var sb := HomeKit.neon_box(PEG_COLORS[i], "pressed")
		sb.bg_color = Color(PEG_COLORS[i], 0.55)
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(44)
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)
		b.set_meta("sfx", "")  # a peg going in plays "peg"
		b.pressed.connect(_on_color.bind(i))
		palette.add_child(b)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 20)
	var am := MarginContainer.new()
	am.add_theme_constant_override("margin_bottom", 36)
	am.add_child(actions)
	root.add_child(am)
	var back := Button.new()
	back.text = "⌫"
	back.custom_minimum_size = Vector2(140, 70)
	back.add_theme_font_size_override("font_size", 30)
	back.pressed.connect(_on_backspace)
	extras.bare([back])
	actions.add_child(back)
	color_box = palette
	palette.set_meta("game_pieces", true)
	action_box = am
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	check_btn = Button.new()
	check_btn.text = tr("Check")
	check_btn.custom_minimum_size = Vector2(260, 70)
	check_btn.add_theme_font_size_override("font_size", 30)
	check_btn.pressed.connect(_on_check)
	actions.add_child(check_btn)

	end_dialog = UI.build_dialog("", [
		{"text": tr("Play Again"), "action": _start_new_game},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	add_child(end_dialog)
	# §19f: Check has nothing to do under the result; unseen, so the board does not jump.
	end_dialog.visibility_changed.connect(func(): action_box.modulate.a = 0.0 if end_dialog.visible else 1.0)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(preload("res://scripts/games/code_breaker/code_breaker_help.gd"))
	_build_home()
	if info:
		add_child(info)
	add_child(SettingsDrawer.new())

func _start_new_game() -> void:
	helped = false
	result_recorded = false
	started = true
	engine.reset()
	current = [-1, -1, -1, -1]
	end_dialog.visible = false
	setting = two_player
	_refresh()

func _refresh() -> void:
	check_btn.disabled = current.has(-1) or engine.is_over()
	check_btn.text = tr("🔒 Lock code") if setting else tr("Check")
	if setting:
		hint_label.text = tr("Code master: pick the secret code, then lock it.\nCode breaker — look away!")
	elif two_player:
		hint_label.text = tr("Code breaker: crack it in 10 tries.\n● right colour & spot   ○ right colour, wrong spot")
	else:
		hint_label.text = tr("Crack the 4-colour code in 10 tries.\n● right colour & spot   ○ right colour, wrong spot")
	board.queue_redraw()

func _on_color(i: int) -> void:
	if engine.is_over():
		return
	var slot := current.find(-1)
	if slot >= 0:
		current[slot] = i
		_sfx("peg")
	_refresh()

func _on_backspace() -> void:
	for i in range(CBEngine.SLOTS - 1, -1, -1):
		if current[i] != -1:
			current[i] = -1
			break
	_refresh()

func _on_check() -> void:
	if setting:
		if current.has(-1):
			return
		engine.secret = current.duplicate()
		current = [-1, -1, -1, -1]
		setting = false
		_refresh()
		return
	if not engine.submit(current):
		_sfx("invalid")
		return
	var last: Dictionary = engine.guesses[-1]
	_sfx("letter_right" if last.exact > 0 else ("letter_wrong" if last.near == 0 else "place"))
	current = [-1, -1, -1, -1]
	_refresh()
	if engine.is_over():
		SaveUtil.delete(SAVE_PATH)
		if two_player:
			var m2 := tr("The code breaker cracked it in %d tries!") % engine.guesses.size() if engine.solved \
				else tr("The code master wins — the code is shown at the top.")
			if info and not result_recorded:
				result_recorded = true
				info.add("Codes cracked (2 players)" if engine.solved else "Codes kept (2 players)")
				if engine.solved:
					info.celebrate(tr("Cracked!"))
			end_dialog.get_meta("message_label").text = m2
			end_dialog.visible = true
			return
		var msg: String
		if engine.solved:
			msg = tr("Cracked in %d tries!") % engine.guesses.size()
		else:
			msg = tr("Out of tries — the code is shown at the top.")
		if info and engine.solved and not result_recorded and not helped:
			if info.low("Fewest tries", engine.guesses.size()):
				msg += "\n" + tr("New best!")
		msg += _record_result("win" if engine.solved else "loss")
		end_dialog.get_meta("message_label").text = msg
		end_dialog.visible = true

# ---------- drawing ----------

func _row_h() -> float:
	return minf(minf(92.0, board.size.y / (CBEngine.MAX_GUESSES + 1.3)), (board.size.x - 76.0) / 5.2)   # narrow windows too

func _slot_center(row: int, slot: int) -> Vector2:
	var rh := _row_h()
	var left := board.size.x / 2.0 - minf(250.0, board.size.x / 2.0 - 8.0)
	return Vector2(left + 60.0 + slot * rh * 1.05, rh * 1.3 + rh * (row + 0.5))

## Look (STANDARDS §9): "classic" = solid pegs on a wooden board (default); "voodoo" = the neon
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

func _draw_peg(c: Vector2, r: float, v: int) -> void:
	if _is_classic():
		board.draw_circle(c + Vector2(1, 2), r, Color(0, 0, 0, 0.35))
		board.draw_circle(c, r, PEG_COLORS[v])
		board.draw_arc(c, r, 0, TAU, 24, PEG_COLORS[v].darkened(0.4), 2.0, true)
	else:
		HomeKit.glow_circle(board, c, r, PEG_COLORS[v], 2.0, 0.6)

func _is_classic() -> bool:
	return skin == "classic"

func _draw_board() -> void:
	if _is_classic():
		board.draw_rect(Rect2(Vector2.ZERO, board.size), HomeKit.CLASSIC.wood_frame.darkened(0.15))
	var rh := _row_h()
	var r := rh * 0.36
	var hw := minf(260.0, board.size.x / 2.0 - 4.0)
	# secret row
	for s in CBEngine.SLOTS:
		var c := _slot_center(-1, s) - Vector2(0, rh * 0.3)
		if engine.is_over():
			_draw_peg(c, r, engine.secret[s])
		else:
			board.draw_circle(c, r, Color(0.25, 0.25, 0.3))
			board.draw_string(ThemeDB.fallback_font, c + Vector2(-60, r * 0.45), "?", HORIZONTAL_ALIGNMENT_CENTER, 120, int(r * 1.3), Color(0.7, 0.7, 0.8))
	for row in CBEngine.MAX_GUESSES:
		var y := _slot_center(row, 0).y
		var is_current: bool = row == engine.guesses.size() and not engine.is_over()
		if is_current:
			if _is_classic():
				board.draw_rect(Rect2(board.size.x / 2.0 - hw, y - rh / 2.0 + 3, hw * 2.0, rh - 6), Color(1, 1, 1, 0.12))
			else:
				HomeKit.glow_rect(board, Rect2(board.size.x / 2.0 - hw, y - rh / 2.0 + 3, hw * 2.0, rh - 6), HomeKit.CYAN, 1.5, 0.06)
		var code: Array = []
		if row < engine.guesses.size():
			code = engine.guesses[row].code
		elif is_current:
			code = current
		for s in CBEngine.SLOTS:
			var c := _slot_center(row, s)
			var v: int = code[s] if s < code.size() else -1
			if v >= 0:
				_draw_peg(c, r, v)
			else:
				board.draw_circle(c, r * 0.4, HomeKit.CLASSIC.wood_frame.darkened(0.3) if _is_classic() else Color(0.3, 0.3, 0.36))
		if row < engine.guesses.size():
			var g: Dictionary = engine.guesses[row]
			# Feedback tray: a 2x2 block of key pegs on a plate so they read on any skin.
			# Solid white = right colour and spot (the ● in the legend), white ring = right colour wrong spot
			# (the ○), small dot = no match. Solid white reads on every plate; the old black peg did not.
			var pr := rh * 0.15
			var fx := _slot_center(row, CBEngine.SLOTS).x + 4.0
			var plate := Rect2(fx - pr * 0.4, y - pr * 2.3, pr * 5.6, pr * 4.6)
			board.draw_rect(plate, Color(0, 0, 0, 0.38) if _is_classic() else Color(0.05, 0.05, 0.1, 0.8))
			for k in CBEngine.SLOTS:
				var p := Vector2(fx + pr * 1.3 + (k % 2) * pr * 2.8, y + (-1.0 + (k / 2) * 2.0) * pr * 1.15)
				if k < g.exact:
					board.draw_circle(p, pr, Color(1, 1, 1))
					board.draw_arc(p, pr, 0, TAU, 20, Color(0.1, 0.1, 0.1), 1.5, true)
				elif k < g.exact + g.near:
					board.draw_circle(p, pr, Color(0.08, 0.08, 0.1))
					board.draw_arc(p, pr * 0.85, 0, TAU, 20, Color(1, 1, 1), 2.5, true)
				else:
					board.draw_circle(p, pr * 0.35, Color(0.3, 0.3, 0.36))

func _on_board_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if engine.is_over():
		return
	var row: int = engine.guesses.size()
	for s in CBEngine.SLOTS:
		if event.position.distance_to(_slot_center(row, s)) < _row_h() * 0.5:
			current[s] = -1
			_refresh()
			return


## Records this game's result in the stats once (end checks can run again
## after a game is over) and returns the recap line for the end screen.
func _record_result(outcome: String) -> String:
	if not info:
		return ""
	if helped:   # one rule for everybody: a code cracked with a hint sets no records
		return "\n" + tr("Solved with a hint: no records.")
	if not result_recorded:
		result_recorded = true
		info.result(outcome)
	return "\n" + info.summary(["Wins", "Losses", "Fewest tries"])

# ---------- Home screen (home_kit.gd) ----------

const TITLE_FOR_HOME := preload("res://scripts/games/code_breaker/code_breaker_help.gd").TITLE

func _build_home() -> void:
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S7 Diegetic Cinema, own title font + colours.
		"landing": "stagger",  # S17 Staircase (2026-12-15 audit): was "cinema", the same as Light Flip
		"menu_color": Color("c8243c"),
		"landing_style": MenuStyles,
		"title_font": "res://games/code_breaker/title.ttf",
		"title_colors": [Color("3ee0ff"), Color("ff3ec8"), Color("ffe14a")],
		"landing_colors": [Color("02060a"), Color("082030")],
		"help": preload("res://scripts/games/code_breaker/code_breaker_help.gd"),
		"records": true,
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"daily_helps": true,   # one help every 12 h, subscribers 5 a day
		"options": func(body): extras.options(body),
		"info": info,
		"play_look": "keycap", "play_color": Color("e0394f"),  # STANDARDS §9.8a
		"accent": HomeKit.MAGENTA,
		"subtitle": "Crack the secret 4-colour code in 10 tries.",
		"logo": _draw_home_logo,
		"modes": [
			{"text": "🧠  Crack the code", "sub": "Solo", "action": _new_game.bind(false)},
			{"text": "👥  Code master vs code breaker", "sub": "One player sets the code, the other cracks it", "multi": true, "action": _new_game.bind(true)},
		],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": func(): return tr("Try %d of %d") % [int((SaveUtil.read(SAVE_PATH) if SaveUtil.read(SAVE_PATH) else {}).get("guesses", []).size()) + 1, CBEngine.MAX_GUESSES],
		"restart": _start_new_game,
		"helps": [{"text": "💡 Hint", "how": "Puts one right colour in its right spot in your guess. That code then sets no records.", "action": _help_peg}],
		"board": "Wins",
		"board_note": "Codes cracked on your own, without a hint.",
	})
	add_child(home)
	extras.split(board, [hint_label, color_box, action_box])
	extras.setup(self, home, {"id": "code_breaker", "in_run": func(): return started and not engine.is_over(), "hide": [board]})
	extras.tidy(end_dialog)
	home.track_help_button(help_btn, "💡")
	extras.fitted.connect(_on_fit)

func _on_pause_home() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _draw_home_logo(c: Control) -> void:
	var r := minf(c.size.y / 7.0, 22.0)
	var o := Vector2(c.size.x / 2.0 - r * 5.5, c.size.y / 2.0 - r * 2.6)
	var rows := [[0, 3, 2, 5], [0, 1, 4, 2], [0, 1, 2, 3]]
	for y in 3:
		for x in 4:
			HomeKit.glow_circle(c, o + Vector2(x * r * 2.6, y * r * 2.6), r, PEG_COLORS[rows[y][x]], 2.0, 0.5)
		for k in 4:
			var p := o + Vector2(4 * r * 2.6 + (k % 2) * r * 0.9, y * r * 2.6 + (-0.4 + (k / 2) * 0.8) * r)
			var hit: int = [1, 2, 4][y]
			if k < hit:
				c.draw_circle(p, r * 0.25, Color.WHITE if y < 2 else HomeKit.LIME)
			else:
				c.draw_arc(p, r * 0.25, 0, TAU, 12, Color(1, 1, 1, 0.35), 1.5)

func _new_game(two: bool) -> void:
	two_player = two
	SaveUtil.delete(SAVE_PATH)
	_start_new_game()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

func _save_game() -> void:
	if not started or engine.is_over() or setting:
		return
	SaveUtil.write(SAVE_PATH, {"secret": engine.secret, "guesses": engine.guesses, "current": current, "two": two_player, "helped": helped})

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
	_start_new_game()
	two_player = bool(d.get("two", false))
	setting = false
	helped = bool(d.get("helped", false))
	engine.secret = _ints(d.secret)
	engine.guesses = []
	for g in d.get("guesses", []):
		engine.guesses.append({"code": _ints(g.code), "exact": int(g.exact), "near": int(g.near)})
	var cur := _ints(d.get("current", [-1, -1, -1, -1]))
	current = cur if cur.size() == CBEngine.SLOTS else [-1, -1, -1, -1]
	_refresh()

func _sfx(sound: String) -> void:
	if LIB_SOUNDS.has(sound):
		SoundLib.play(self, LIB_SOUNDS[sound], -4.0)
		return
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

# ---------- music ----------

## Music from the hub's shared library (apps before v0.33 play none).
func _play_music() -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play("calm", self, 3, 2.0)

# ---------- helps (STANDARDS §17) ----------

## 💡 help: puts one colour of the secret code in its spot in the guess.
func _help_peg() -> bool:
	if not started or setting or two_player or engine.is_over():
		return false
	var slots: Array = []
	for i in CBEngine.SLOTS:
		if current[i] != engine.secret[i]:
			slots.append(i)
	if slots.is_empty():
		return false
	var i: int = slots.pick_random()
	helped = true
	current[i] = engine.secret[i]
	_sfx("place")
	_refresh()
	return true

## Sizes for this window (game_extras.gd).
func _on_fit(wide: bool, low: bool) -> void:
	extras.pad_fit(color_box.get_children(), 6, Vector2(88, 88), 60.0, 12.0)
	action_box.add_theme_constant_override("margin_bottom", 8 if low else 36)
	board.queue_redraw()

# ---------- box-count hooks (tools/box_steps.json) ----------

func review_records() -> void:
	home.show_records()

func review_options() -> void:
	home._show_options()

func review_play() -> void:
	home.play_now(_new_game.bind(false))

func review_pause() -> void:
	home.pause()

func review_result() -> void:
	_new_game(false)
	_solve_all()

## Tests: the whole solution at once.
func _solve_all() -> void:
	current = engine.secret.duplicate()
	_on_check()
