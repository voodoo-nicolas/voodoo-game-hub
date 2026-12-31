extends Control

## Landing menu style: S4 Monument (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/hangman/menu_styles.gd")
const HangmanEngine = preload("res://scripts/games/hangman/hangman_engine.gd")
const HomeKit = preload("res://scripts/games/hangman/home_kit.gd")
const Extras = preload("res://scripts/games/hangman/game_extras.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it,
## and the game must still run there (without the ? button).
const UI = preload("res://scripts/common/ui.gd")
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"

const WOOD := Color("9b4dff")
const WOOD_DARK := Color(0.25, 0.1, 0.45)
const ROPE := Color("ffae2b")
const FIGURE := Color("29e6ff")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const SoundLib = preload("res://scripts/games/hangman/sound_lib.gd")
# Recorded sounds from the shared library (2026-12-16 audit); the rest stay on the Sfx autoload.
const LIB_SOUNDS := {"letter_right": "reward/coin_short", "letter_wrong": "rpg/creak"}
const SAVE_PATH := "user://hangman_save.json"
const ALPHABET := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
const ALPHABET_ES := "ABCDEFGHIJKLMNÑOPQRSTUVWXYZ"

var result_recorded := false  # this game's result is already in the stats
var info = null  # GameInfo; null on apps without it, so guard every use
var help_btn: Button
var helped := false   # a 💡 was used in this one: it sets no records, for anybody
var started := false  # a word is on (not just the one behind the Landing)
var home  # HomeKit: Home screen + pause menu
var extras  # Extras: subscriber backgrounds, focus pause, wide layout (game_extras.gd)
var engine
var game_active: bool = false

var category_label: Label
var word_label: Label
var gallows: Control
var shown_parts: int = 0
## 0..1 while the newest body part fades in; redraws as it changes.
var part_fade: float = 1.0:
	set(v):
		part_fade = v
		if gallows:
			gallows.queue_redraw()
var status_label: Label
var letter_buttons: Dictionary = {}  # letter -> Button
var end_dialog: Control
## Two players on one phone: one types the word (setting), the other guesses.
var two_player := false
var setting := false
var typed := ""
var set_row: HBoxContainer
var keyboard: GridContainer
var end_label: Label

func _ready() -> void:
	preload("res://scripts/games/hangman/hangman_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = HangmanEngine.new()
	# Language is fixed for the visit: switching happens in the hub.
	engine.spanish = TranslationServer.get_locale().begins_with("es")
	_build_ui()
	_start_new_game()
	started = false   # only the word behind the Landing: closing the app there used to save it over the real one
	var m = get_node_or_null("/root/Music")
	if m:
		m.play("calm", self, 5, 2.0)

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
	title.text = tr("Hangman")
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", HomeKit.LIME.lerp(Color.WHITE, 0.7))
	title.add_theme_color_override("font_outline_color", Color(HomeKit.LIME, 0.5))
	title.add_theme_constant_override("outline_size", 8)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_bar.add_child(title)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	help_btn = Button.new()   # 💡 in the bar (it was only in the pause menu)
	help_btn.custom_minimum_size = Vector2(64, 64)
	help_btn.add_theme_font_size_override("font_size", 26)
	help_btn.pressed.connect(func(): home.try_help(_help_letter))
	top_bar.add_child(help_btn)
	extras.bare([help_btn], HomeKit.GOLD)

	var restart_btn := Button.new()
	restart_btn.text = "↺"
	restart_btn.custom_minimum_size = Vector2(76, 64)
	restart_btn.pressed.connect(_start_new_game)
	extras.bare([restart_btn])
	top_bar.add_child(restart_btn)

	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(center)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	# A CenterContainer shrinks its child to its minimum width, which squeezed
	# the letter keys into a narrow column. Claim the screen's width instead.
	box.custom_minimum_size = Vector2(get_viewport_rect().size.x - 24, 0)
	box.name = "Box"
	center.add_child(box)

	var category_tag := Label.new()
	category_tag.text = tr("Topic").to_upper()
	category_tag.name = "Tag"
	category_tag.add_theme_font_size_override("font_size", 24)
	category_tag.add_theme_color_override("font_color", Color(0.5, 0.55, 0.53))
	category_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(category_tag)

	category_label = Label.new()
	category_label.add_theme_font_size_override("font_size", 28)
	category_label.add_theme_color_override("font_color", Color(0.4, 0.95, 0.6))
	category_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(category_label)

	gallows = Control.new()
	gallows.custom_minimum_size = Vector2(260, 250)
	gallows.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	gallows.draw.connect(_draw_gallows)
	box.add_child(gallows)

	word_label = Label.new()
	word_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	word_label.add_theme_font_size_override("font_size", 50)
	word_label.add_theme_color_override("font_color", Color(1, 1, 1))
	word_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(word_label)

	status_label = Label.new()
	status_label.add_theme_font_size_override("font_size", 24)
	status_label.add_theme_color_override("font_color", Color(0.8, 0.8, 0.85))
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(status_label)

	set_row = HBoxContainer.new()
	set_row.alignment = BoxContainer.ALIGNMENT_CENTER
	set_row.add_theme_constant_override("separation", 16)
	set_row.visible = false
	box.add_child(set_row)
	var back_btn := HomeKit.neon_button("⌫", HomeKit.PINK, 30, 72)
	back_btn.custom_minimum_size.x = 140
	back_btn.pressed.connect(_on_set_back)
	set_row.add_child(back_btn)
	var done_btn := HomeKit.neon_button(tr("🔒 Lock word"), HomeKit.LIME, 28, 72)
	done_btn.custom_minimum_size.x = 280
	done_btn.pressed.connect(_on_set_done)
	set_row.add_child(done_btn)

	var keyboard_margin := MarginContainer.new()
	keyboard_margin.add_theme_constant_override("margin_left", 14)
	keyboard_margin.add_theme_constant_override("margin_right", 14)
	keyboard_margin.add_theme_constant_override("margin_bottom", 24)
	keyboard_margin.add_theme_constant_override("margin_top", 8)
	box.add_child(keyboard_margin)

	keyboard = GridContainer.new()
	keyboard.set_meta("game_pieces", true)
	keyboard.columns = 7
	keyboard.add_theme_constant_override("h_separation", 6)
	keyboard.add_theme_constant_override("v_separation", 6)
	keyboard_margin.add_child(keyboard)

	for letter in (ALPHABET_ES if engine.spanish else ALPHABET):
		var btn := Button.new()
		btn.text = letter
		btn.custom_minimum_size = Vector2(0, 84)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 28)
		_style_letter_button(btn)
		btn.set_meta("sfx", "key")
		btn.pressed.connect(_on_letter_pressed.bind(letter))
		keyboard.add_child(btn)
		letter_buttons[letter] = btn

	_build_end_dialog()
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(preload("res://scripts/games/hangman/hangman_help.gd"))
	_build_home()
	if info:
		add_child(info)
	add_child(SettingsDrawer.new())

func _style_letter_button(btn: Button) -> void:
	var sb := HomeKit.neon_box(HomeKit.CYAN)
	sb.set_corner_radius_all(10)
	for state in ["normal", "hover", "pressed", "focus"]:
		btn.add_theme_stylebox_override(state, sb)
	var sb_disabled := sb.duplicate()
	sb_disabled.bg_color = Color(0.04, 0.05, 0.1)
	sb_disabled.border_color = Color(HomeKit.CYAN, 0.2)
	sb_disabled.shadow_size = 0
	btn.add_theme_stylebox_override("disabled", sb_disabled)
	btn.add_theme_color_override("font_color", Color(1, 1, 1))

func _build_end_dialog() -> void:
	end_dialog = UI.build_dialog("", [
		{"text": tr("Play Again"), "action": _start_new_game},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	add_child(end_dialog)
	end_label = end_dialog.get_meta("message_label")

# ---------- game flow ----------

func _start_new_game() -> void:
	started = true
	helped = false
	result_recorded = false
	engine.reset()
	game_active = true
	end_dialog.visible = false
	for letter in letter_buttons:
		var btn: Button = letter_buttons[letter]
		btn.disabled = false
		btn.add_theme_color_override("font_color", Color(1, 1, 1))
		btn.add_theme_color_override("font_disabled_color", Color(1, 1, 1))
	_render()
	if two_player:
		_begin_setting()

func _on_letter_pressed(letter: String) -> void:
	if setting:
		if typed.length() < 14:
			typed += letter
		_render_setting()
		return
	if not game_active:
		return
	var result: String = engine.guess(letter)
	if result != "ignored":
		_sfx("letter_right" if result == "correct" else "letter_wrong")
	var btn: Button = letter_buttons[letter]
	btn.disabled = true
	btn.add_theme_color_override("font_disabled_color", HomeKit.LIME if result == "correct" else HomeKit.PINK)
	_render()

	if engine.is_won() or engine.is_lost():
		SaveUtil.delete(SAVE_PATH)
	if two_player and (engine.is_won() or engine.is_lost()):
		if info and not result_recorded and not helped:
			result_recorded = true
			info.add("Words guessed (2 players)" if engine.is_won() else "Words kept (2 players)")
		var t := (tr("The guesser wins! The word was %s") if engine.is_won() else tr("The setter wins — the word was %s")) % engine.word
		_end_game(t, HomeKit.LIME if engine.is_won() else HomeKit.PINK)
		return
	if engine.is_won():
		_end_game(tr("You win! The word was %s") % engine.word + _record_result("win"), Color(0.4, 0.9, 0.4))
	elif engine.is_lost():
		_end_game(tr("Game over — the word was %s") % engine.word + _record_result("loss"), Color(0.9, 0.4, 0.4))

## 💡 help (STANDARDS §17): guesses one letter that is in the word.
func _help_letter() -> bool:
	if not game_active or setting:
		return false
	var missing: Array = []
	for ch in engine.word:
		if letter_buttons.has(ch) and not engine.guessed.has(ch) and not missing.has(ch):
			missing.append(ch)
	if missing.is_empty():
		return false
	helped = true
	_on_letter_pressed(missing.pick_random())
	return true

## A keyboard works too: letters guess (or type the word when setting),
## Backspace / Enter edit and finish the setter's word.
func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo or get_tree().paused:
		return
	if setting and (k.keycode == KEY_BACKSPACE or k.keycode == KEY_DELETE):
		_on_set_back()
	elif setting and (k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER):
		_on_set_done()
	else:
		var letter := String.chr(k.unicode).to_upper() if k.unicode > 0 else ""
		if not letter_buttons.has(letter) or letter_buttons[letter].disabled or not (setting or game_active):
			return
		_on_letter_pressed(letter)
	get_viewport().set_input_as_handled()

func _end_game(text: String, color: Color) -> void:
	game_active = false
	end_label.text = text
	end_label.add_theme_color_override("font_color", color)
	end_dialog.visible = true

func _render() -> void:
	category_label.text = engine.category
	word_label.text = engine.display_word()
	# Long words ("FIREFIGHTER" = 21 characters with spaces) would run off a
	# narrow phone at full size.
	word_label.add_theme_font_size_override("font_size", 50 if engine.word.length() <= 8 else 40)
	if engine.wrong_count != shown_parts:
		# The newest body part fades in instead of popping.
		shown_parts = engine.wrong_count
		part_fade = 0.0
		var tw := create_tween()
		tw.tween_property(self, "part_fade", 1.0, 0.35)
	gallows.queue_redraw()
	status_label.text = tr("Wrong guesses: %d/%d") % [engine.wrong_count, HangmanEngine.MAX_WRONG]


## The wooden gallows, then one body part per wrong guess: head, body, left
## arm, right arm, left leg, right leg (HangmanEngine.MAX_WRONG = 6).
## Look (STANDARDS §9): "classic" = a plain wooden gallows (default); "voodoo" = the neon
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
	if gallows:
		gallows.queue_redraw()

func _is_classic() -> bool:
	return skin == "classic"

func _draw_gallows() -> void:
	var s: Vector2 = gallows.size
	var k: float = minf(s.x / 260.0, s.y / 250.0)
	var o := Vector2((s.x - 260.0 * k) / 2.0, (s.y - 250.0 * k) / 2.0)
	var p := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * k
	var beam := 12.0 * k
	# Base, post, top beam, brace -- planks with a darker edge.
	var wood: Color = HomeKit.CLASSIC.wood_dark if _is_classic() else WOOD
	var wood_dark: Color = HomeKit.CLASSIC.wood_frame if _is_classic() else WOOD_DARK
	var rope: Color = Color("c8a165") if _is_classic() else ROPE
	for seg in [[p.call(20, 240), p.call(180, 240)], [p.call(60, 240), p.call(60, 18)],
			[p.call(54, 18), p.call(190, 18)], [p.call(60, 62), p.call(104, 18)]]:
		gallows.draw_line(seg[0], seg[1], wood_dark, beam + 4.0 * k, true)
		gallows.draw_line(seg[0], seg[1], wood, beam, true)
	gallows.draw_line(p.call(180, 18), p.call(180, 56), rope, 4.0 * k, true)

	var n: int = engine.wrong_count if engine else 0
	var lost: bool = engine != null and engine.is_lost()
	var w := 5.0 * k
	for i in n:
		var c := FIGURE
		if _is_classic():
			c = Color("f4efe4")
		if i == n - 1:
			c.a = part_fade
		match i:
			0:
				gallows.draw_arc(p.call(180, 78), 22.0 * k, 0, TAU, 32, c, w, true)
				if lost:  # X eyes
					for ex in [172.0, 188.0]:
						gallows.draw_line(p.call(ex - 4, 72), p.call(ex + 4, 80), c, 3.0 * k, true)
						gallows.draw_line(p.call(ex + 4, 72), p.call(ex - 4, 80), c, 3.0 * k, true)
			1:
				gallows.draw_line(p.call(180, 100), p.call(180, 168), c, w, true)
			2:
				gallows.draw_line(p.call(180, 116), p.call(150, 146), c, w, true)
			3:
				gallows.draw_line(p.call(180, 116), p.call(210, 146), c, w, true)
			4:
				gallows.draw_line(p.call(180, 166), p.call(156, 212), c, w, true)
			5:
				gallows.draw_line(p.call(180, 166), p.call(204, 212), c, w, true)

## Records this game's result in the stats once (end checks can run again
## after a game is over) and returns the recap line for the end screen.
func _record_result(outcome: String) -> String:
	if not info:
		return ""
	if helped:   # one rule for everybody: a word with a hint sets no records
		return "\n" + tr("Played with a hint: no records.")
	if not result_recorded:
		result_recorded = true
		info.result(outcome)
	return "\n" + info.summary(["Wins", "Losses", "Best streak"])

# ---------- Home screen (home_kit.gd) ----------

const TITLE_FOR_HOME := preload("res://scripts/games/hangman/hangman_help.gd").TITLE

func _build_home() -> void:
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S4 Monument, own title font + colours.
		"landing": "monument",
		"landing_style": MenuStyles,
		"title_font": "res://games/hangman/title.ttf",
		"title_colors": [Color("e8e2d0"), Color("c8ff4a")],
		"landing_colors": [Color("0a0b08"), Color("2b2e1e")],
		"help": preload("res://scripts/games/hangman/hangman_help.gd"),
		"records": true,
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"daily_helps": true,   # one help every 12 h, subscribers 5 a day
		"options": func(body): extras.options(body),
		"info": info,
		"play_look": "rope", "play_color": Color("c9a26a"),  # STANDARDS §9.8a
		"accent": HomeKit.LIME,
		"subtitle": "Guess the word one letter at a time.",
		"logo": _draw_home_logo,
		"modes": [
			{"text": "🔤  Guess a word", "sub": "Solo", "action": _new_game.bind(false)},
			{"text": "👥  Set a word for a friend", "sub": "One player picks the word, the other guesses", "multi": true, "action": _new_game.bind(true)},
		],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"restart": _start_new_game,
		"helps": [{"text": "💡 Hint", "how": "Reveals one missing letter of the word.", "action": _help_letter}],
		"board": "Wins",
		"board_note": "Words guessed on your own, without a hint.",
	})
	add_child(home)
	var side: Array = gallows.get_parent().get_children()
	side.erase(gallows)
	extras.split(gallows, side, 1.6)
	extras.setup(self, home, {"id": "hangman", "in_run": func(): return started and game_active, "hide": [word_label, gallows]})
	extras.tidy(end_dialog)
	home.track_help_button(help_btn, "💡")
	extras.fitted.connect(_on_fit)

func _on_pause_home() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _draw_home_logo(c: Control) -> void:
	var k := minf(c.size.y / 250.0, 0.75)
	var o := Vector2(c.size.x / 2.0 - 130 * k, (c.size.y - 250 * k) / 2.0)
	var p := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * k
	for seg in [[p.call(20, 240), p.call(180, 240)], [p.call(60, 240), p.call(60, 18)], [p.call(54, 18), p.call(190, 18)], [p.call(60, 62), p.call(104, 18)]]:
		HomeKit.glow_line(c, seg[0], seg[1], WOOD, 3.0)
	HomeKit.glow_line(c, p.call(180, 18), p.call(180, 56), ROPE, 2.0)
	HomeKit.glow_circle(c, p.call(180, 78), 22.0 * k, FIGURE, 2.5)
	HomeKit.glow_line(c, p.call(180, 100), p.call(180, 168), FIGURE, 2.5)

func _new_game(two: bool) -> void:
	two_player = two
	SaveUtil.delete(SAVE_PATH)
	_start_new_game()

## Two players: the setter types the word with the letter keys first.
func _begin_setting() -> void:
	setting = true
	typed = ""
	game_active = false
	set_row.visible = true
	for letter in letter_buttons:
		letter_buttons[letter].disabled = false
	_render_setting()

func _render_setting() -> void:
	category_label.text = tr("Word setter: type a word")
	word_label.text = " ".join(typed.split("")) if typed != "" else "…"
	status_label.text = tr("Guesser — look away!")
	gallows.queue_redraw()

func _on_set_back() -> void:
	typed = typed.substr(0, maxi(0, typed.length() - 1))
	_render_setting()

func _on_set_done() -> void:
	if typed.length() < 2:
		status_label.text = tr("At least 2 letters.")
		return
	setting = false
	set_row.visible = false
	engine.word = typed
	engine.category = tr("A friend's word")
	engine.guessed = {}
	engine.wrong_count = 0
	game_active = true
	_render()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

func _save_game() -> void:
	if not started or not game_active or setting or engine.is_won() or engine.is_lost():
		return
	SaveUtil.write(SAVE_PATH, {"word": engine.word, "category": engine.category, "guessed": engine.guessed.keys(),
		"wrong": engine.wrong_count, "two": two_player, "helped": helped})

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null:
		_start_new_game()
		return
	two_player = bool(d.get("two", false))
	_start_new_game()
	helped = bool(d.get("helped", false))
	setting = false
	set_row.visible = false
	game_active = true
	engine.word = str(d.word)
	engine.category = str(d.category)
	engine.guessed = {}
	for l in d.get("guessed", []):
		engine.guessed[str(l)] = true
		if letter_buttons.has(str(l)):
			var btn: Button = letter_buttons[str(l)]
			btn.disabled = true
			btn.add_theme_color_override("font_disabled_color", HomeKit.LIME if engine.word.contains(str(l)) else HomeKit.PINK)
	engine.wrong_count = int(d.get("wrong", 0))
	_render()

func _sfx(sound: String) -> void:
	if LIB_SOUNDS.has(sound):
		SoundLib.play(self, LIB_SOUNDS[sound], -4.0)
		return
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

## Sizes for this window (game_extras.gd).
func _on_fit(wide: bool, low: bool) -> void:
	var box: Control = extras._split[0]
	box.custom_minimum_size.x = size.x - 24.0
	gallows.custom_minimum_size = Vector2(200, 192) if low else Vector2(260, 250)
	box.add_theme_constant_override("separation", 4 if low else 14)
	for l in letter_buttons:
		letter_buttons[l].custom_minimum_size.y = 50 if low else 84
	gallows.queue_redraw()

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
	var left: Array = []
	for ch in engine.word:
		if letter_buttons.has(ch) and not engine.guessed.has(ch) and not left.has(ch):
			left.append(ch)
	for ch in left:
		_on_letter_pressed(ch)
