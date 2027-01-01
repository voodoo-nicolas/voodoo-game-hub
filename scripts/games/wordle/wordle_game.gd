extends Control

## Wordle: 6 rows of 5 tiles and an on-screen keyboard whose keys take on the
## best color each letter has earned so far. A physical keyboard works too.

const WordleEngine = preload("res://scripts/games/wordle/wordle_engine.gd")
const HomeKit = preload("res://scripts/games/wordle/home_kit.gd")
const MenuStyles = preload("res://scripts/games/wordle/menu_styles.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const SoundLib = preload("res://scripts/games/wordle/sound_lib.gd")
# Recorded sounds from the shared library (2026-12-16 audit); the rest stay on the Sfx autoload.
const LIB_SOUNDS := {"key": "ui/click", "back": "ui/select", "invalid": "ui/wrong", "letter_right": "reward/coin_short", "letter_wrong": "impact/wood_light", "powerup": "reward/powerup"}
const UI = preload("res://scripts/common/ui.gd")
const Daily = preload("res://scripts/games/wordle/wordle_daily.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it,
## and the game must still run there (without the ? button).
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"

const STATS_PATH := "user://wordle_stats.json"
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"  # [2026-12-16 audit] STANDARDS §18; APK-side, load() guarded
const KEY_ROWS := ["QWERTYUIOP", "ASDFGHJKL", "ZXCVBNM"]
const KEY_ROWS_ES := ["QWERTYUIOP", "ASDFGHJKLÑ", "ZXCVBNM"]
const COLOR_BG := HomeKit.BG
const COLOR_EMPTY := Color(0.24, 0.32, 0.55)
const COLOR_TYPED := Color("29e6ff")
const COLOR_KEY := Color(0.45, 0.55, 0.85)
const MARK_COLORS := {
	WordleEngine.Mark.ABSENT: Color(0.4, 0.42, 0.5),
	WordleEngine.Mark.PRESENT: Color("ffe03a"),
	WordleEngine.Mark.CORRECT: Color("7dff3a"),
}
const SAVE_PATH := "user://wordle_save.json"

var info = null  # GameInfo; null on apps without it, so guard every use
var cloud: Node = null  # CloudSave: the win streak follows the account (STANDARDS §18)
var home  # HomeKit: Home screen + pause menu
var engine
var current: String = ""
var stats: Dictionary = {"played": 0, "wins": 0, "streak": 0, "best_streak": 0}

var tiles: Array = []  # 6 x 5 {panel, label}
var key_buttons: Dictionary = {}  # letter -> Button
var message_label: Label
var result_dialog: Control
var result_label: Label
## Two players: one types the secret word first (setting), the other guesses.
var two_player := false
var setting := false
var daily_day := ""   # the day being played ("" = no word of the day)
var expert := false   # Expert: five tries, clues must be used (subscribers)
var helped := false   # 💡 used on this word: it counts for no record
var title_label: Label
var playing := false  # a word is being guessed (not just the one behind Home)

func _ready() -> void:
	preload("res://scripts/games/wordle/wordle_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = WordleEngine.new()
	# Language is fixed for the visit: switching happens in the hub.
	engine.spanish = TranslationServer.get_locale().begins_with("es")
	_load_stats()
	_build_ui()
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("wordle", STATS_PATH, _stats_score, _load_stats)
		add_child(cloud)
	_new_game()
	playing = false
	_chill_music()

## Played / won / streak. Also the cloud's "copy replaced" callback (STANDARDS §18).
func _load_stats() -> void:
	var data = SaveUtil.read(STATS_PATH)
	if data != null:
		for k in stats:
			stats[k] = int(data.get(k, 0))

## Which copy has more progress: the one with more words played.
func _stats_score(d: Dictionary) -> int:
	return int(d.get("played", 0))

## Chill background music from the hub's Music library (apps before v0.33 play none).
func _chill_music() -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play("calm", self, 2, 2.0)

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	bg = HomeKit.backdrop()
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 14)
	add_child(root)

	var top_margin := MarginContainer.new()
	top_margin.add_theme_constant_override("margin_top", 20)
	top_margin.add_theme_constant_override("margin_left", 16)
	top_margin.add_theme_constant_override("margin_right", 16)
	root.add_child(top_margin)
	var bar := HBoxContainer.new()
	top_margin.add_child(bar)
	var hub_btn := Button.new()
	hub_btn.text = "⏸"
	hub_btn.custom_minimum_size = Vector2(76, 64)
	hub_btn.add_theme_font_size_override("font_size", 30)
	HomeKit.bare_button(hub_btn, Color.WHITE)   # §19f: no box
	hub_btn.pressed.connect(_on_pause_home)
	bar.add_child(hub_btn)
	var title := Label.new()
	title.text = tr("🟩 Five Letters")
	title.add_theme_font_size_override("font_size", 34)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.clip_text = true
	title_label = title
	bar.add_child(title)
	var new_btn := Button.new()
	new_btn.text = tr("New")
	new_btn.add_theme_font_size_override("font_size", 26)
	HomeKit.bare_button(new_btn, Color.WHITE)
	new_btn.pressed.connect(_restart)   # was: _new_game
	bar.add_child(new_btn)

	message_label = Label.new()
	message_label.add_theme_font_size_override("font_size", 26)
	message_label.add_theme_color_override("font_color", Color(1, 0.84, 0.3))
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.custom_minimum_size = Vector2(0, 36)
	root.add_child(message_label)

	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# A wide window (PC, sideways phone) is too low for a board above a keyboard: side by side there.
	var wide := get_viewport_rect().size.x > get_viewport_rect().size.y * 1.15
	var stage: Control = root
	if wide:
		stage = HBoxContainer.new()
		stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
		root.add_child(stage)
	stage.add_child(center)
	var board := GridContainer.new()
	board.columns = WordleEngine.WORD_LENGTH
	# Tiles and keys follow the screen, so the game keeps the full text size.
	var view := get_viewport_rect().size
	var tile_px: float = floor(clampf(minf((view.x - 80.0) / 5.0, (view.y - 600.0) / 6.6), 56.0, 104.0))
	var key_px: float = floor((view.x - 16.0 - 9 * 6.0) / 10.0)
	if wide:
		tile_px = floor(clampf((view.y - 190.0) / 6.0 - 10.0, 44.0, 104.0))
		key_px = floor((view.x * 0.56 - 16.0 - 9 * 6.0) / 10.0)
	board.set_meta("game_pieces", true)   # letter tiles are the game, not boxes (§19f)
	board.add_theme_constant_override("h_separation", 10)
	board.add_theme_constant_override("v_separation", 10)
	center.add_child(board)
	for r in range(WordleEngine.MAX_GUESSES):
		var row: Array = []
		for c in range(WordleEngine.WORD_LENGTH):
			var panel := PanelContainer.new()
			panel.custom_minimum_size = Vector2(tile_px, tile_px)
			var label := Label.new()
			label.add_theme_font_size_override("font_size", int(tile_px * 0.5))
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			panel.add_child(label)
			board.add_child(panel)
			row.append({"panel": panel, "label": label})
		tiles.append(row)

	var kb_margin := MarginContainer.new()
	kb_margin.add_theme_constant_override("margin_bottom", 36)
	kb_margin.add_theme_constant_override("margin_left", 8)
	kb_margin.add_theme_constant_override("margin_right", 8)
	if wide:
		kb_margin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stage.add_child(kb_margin)
	var kb := VBoxContainer.new()
	kb.add_theme_constant_override("separation", 10)
	kb_margin.add_child(kb)
	var key_rows: Array = KEY_ROWS_ES if engine.spanish else KEY_ROWS
	for i in range(key_rows.size()):
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 6)
		row.set_meta("game_pieces", true)   # a key gets a tile only once its letter has a colour mark
		kb.add_child(row)
		if i == 2:
			row.add_child(_make_key(tr("Enter").to_upper(), int(key_px * 1.6), _submit))
		for letter in key_rows[i]:
			key_buttons[letter] = _make_key(letter, int(key_px), _type_letter.bind(letter))
			row.add_child(key_buttons[letter])
		if i == 2:
			row.add_child(_make_key("⌫", int(key_px * 1.6), _backspace))

	result_dialog = UI.build_dialog("", [
		{"text": tr("Next Word"), "action": _new_game},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	result_label = result_dialog.get_meta("message_label")
	HomeKit.bare_button(result_label.get_parent().get_child(-1), Color.WHITE)   # §19f: only Next Word keeps its box
	add_child(result_dialog)

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(preload("res://scripts/games/wordle/wordle_help.gd"))
		info.stats["_seen"] = 1  # How to Play is on the Landing; no card before it (owner 2026-10-07)
	_build_home()
	if info:
		add_child(info)
		info.high("Wins", int(stats.wins))
		info.high("Losses", int(stats.played) - int(stats.wins))
		info.high("Best streak", int(stats.best_streak))
	add_child(SettingsDrawer.new())

func _make_key(text: String, width: int, action: Callable) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(width, 88)
	btn.add_theme_font_size_override("font_size", 28 if text.length() == 1 else 22)
	btn.focus_mode = Control.FOCUS_NONE
	btn.set_meta("sfx", "")  # no tap: typing sounds play in _type_letter etc. (PC keyboard too)
	HomeKit.bare_button(btn, Color.WHITE)   # §19f: bare letters
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.pressed.connect(action)
	return btn

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
		_submit()
	elif event.keycode == KEY_BACKSPACE:
		_backspace()
	elif event.unicode > 0:
		var letter := char(event.unicode).to_upper()
		if key_buttons.has(letter):  # A-Z, plus Ñ in Spanish
			_type_letter(letter)

# ---------- flow ----------

## A new word of the kind being played: normal and two players as before, Expert again Expert.
## A word of the day can't be dealt again: it goes on with a normal word.
func _new_game() -> void:
	daily_day = ""
	_deal()

## Restart / New: the word of the day stays the same word.
func _restart() -> void:
	if daily_day != "":
		if engine.game_over:
			_new_game()
		return
	_new_game()

func _deal(word: String = "") -> void:
	playing = true
	setting = false
	helped = false
	engine.tries = WordleEngine.EXPERT_TRIES if expert else WordleEngine.MAX_GUESSES
	engine.use_clues = expert
	engine.reset(word)
	title_label.text = tr("🟩 Five Letters")
	if daily_day != "":
		title_label.text = tr("Word of the day") if daily_day == Daily.date() else daily_day
	elif expert:
		title_label.text = tr("Expert")
	current = ""
	message_label.text = ""
	result_dialog.visible = false
	_render()

func _type_letter(letter: String) -> void:
	if engine.game_over or current.length() >= WordleEngine.WORD_LENGTH:
		return
	current += letter
	message_label.text = ""
	_sfx("key")
	_render()

func _backspace() -> void:
	if engine.game_over or current.is_empty():
		return
	current = current.left(current.length() - 1)
	_sfx("back")
	_render()

func _submit() -> void:
	if setting:
		if current.length() != WordleEngine.WORD_LENGTH:
			message_label.text = tr("Not enough letters")
			return
		engine.reset(current)
		current = ""
		setting = false
		message_label.text = tr("Guesser: your turn!")
		_render()
		return
	if engine.game_over:
		return
	if engine.use_clues and current.length() == WordleEngine.WORD_LENGTH and engine.is_valid_guess(current):
		var miss: Dictionary = engine.missing_clue(current)
		if not miss.is_empty():
			message_label.text = (tr("Letter %d must be %s") % [miss.pos + 1, miss.letter]) if miss.has("pos") else (tr("Use the letter %s") % miss.letter)
			_sfx("invalid")
			return
	var result: String = engine.submit(current)
	if result == "short":
		message_label.text = tr("Not enough letters")
		_sfx("invalid")
		return
	if result == "not_word":
		message_label.text = tr("Not in word list")
		_sfx("invalid")
		return
	current = ""
	_render()
	if result == "won" or result == "lost":
		_record_result(result == "won")
	else:
		# Bright if the guess hit a letter in its right spot, dull if not.
		_sfx("letter_right" if WordleEngine.Mark.CORRECT in engine.marks[-1] else "letter_wrong")

## Plays a sound from the app's library (silent on apps from before v0.23).
func _sfx(sound: String) -> void:
	if LIB_SOUNDS.has(sound):
		SoundLib.play(self, LIB_SOUNDS[sound], -4.0)
		return
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

func _record_result(won: bool) -> void:
	SaveUtil.delete(_save_path())
	if two_player:
		if info:
			info.add("Words guessed (2 players)" if won else "Words kept (2 players)")
		result_label.text = (tr("The guesser wins!") if won else tr("The setter wins — the word was %s") % engine.answer)
		create_tween().tween_callback(_show_result).set_delay(0.6)
		return
	var first_today: bool = daily_day != "" and Daily.result(daily_day, engine.spanish) < 0
	if first_today:
		Daily.mark(daily_day, engine.spanish, engine.guesses.size() if won else Daily.LOST)
	# Only a normal word and today's own word count for the shared records (free for everybody);
	# Expert has its own counter, past days and words with a hint count for nothing.
	if helped or expert or (daily_day != "" and (not first_today or daily_day != Daily.date())):
		var line := ""
		if helped:
			line = tr("Solved with a hint: no records.") if won else ""
		elif expert:
			if info:
				info.add("Expert wins" if won else "Expert losses")
				line = tr("Expert: %d won, %d lost") % [int(info.get_stat("Expert wins")), int(info.get_stat("Expert losses"))]
		elif daily_day != "" and won:
			line = tr("Solved in %d") % engine.guesses.size()
		result_label.text = (tr("You found it!") if won else tr("The word was %s") % engine.answer) + ("\n\n" + line if line != "" else "")
		create_tween().tween_callback(_show_result).set_delay(0.6)
		return
	if daily_day != "" and info:
		info.add("Words of the day solved" if won else "Words of the day missed")
	stats.played += 1
	if won:
		stats.wins += 1
		stats.streak += 1
		stats.best_streak = max(stats.best_streak, stats.streak)
	else:
		stats.streak = 0
	SaveUtil.write(STATS_PATH, stats)
	if cloud:
		cloud.saved()
	if info:
		info.result("win" if won else "loss")
		if won:
			info.low("Fewest guesses", engine.guesses.size())
	var headline: String
	if won:
		headline = [tr("Genius!"), tr("Magnificent!"), tr("Impressive!"), tr("Splendid!"), tr("Great!"), tr("Phew!")][engine.guesses.size() - 1]
	else:
		headline = tr("The word was %s") % engine.answer
	result_label.text = tr("%s\n\nPlayed %d · Won %d%%\nStreak %d · Best %d") % [
		headline, stats.played, int(round(100.0 * stats.wins / max(stats.played, 1))), stats.streak, stats.best_streak]
	create_tween().tween_callback(_show_result).set_delay(0.6)

func _show_result() -> void:
	if engine.game_over:
		result_dialog.visible = true

# ---------- rendering ----------

## Neon tile: tinted glass with a glowing rim in the mark's colour.
## Look (STANDARDS §9): "classic" = paper tiles with green and yellow marks (default); "voodoo" = the neon
## board. Set by the kit (Options → Look).
var skin: String = "classic"
var bg: ColorRect

func _set_skin(name: String) -> void:
	skin = "voodoo" if name == "voodoo" else "classic"
	if bg:
		bg.color = HomeKit.CLASSIC.table if skin == "classic" else HomeKit.BG
		if bg.get_child_count() > 0:
			bg.get_child(0).visible = skin != "classic"
	if not tiles.is_empty():
		_render()

func _is_classic() -> bool:
	return skin == "classic"

func _tile_style(color: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	if _is_classic():
		var marked: bool = color in MARK_COLORS.values()
		var fill := HomeKit.CLASSIC.paper
		if marked:
			fill = Color("6b7385") if color == MARK_COLORS[WordleEngine.Mark.ABSENT] else (Color("4a9a3f") if color == MARK_COLORS[WordleEngine.Mark.CORRECT] else Color("c99a00"))
		sb.bg_color = fill
		sb.border_color = HomeKit.CLASSIC.ink if color == COLOR_TYPED else HomeKit.CLASSIC.pencil
		sb.set_border_width_all(3 if color == COLOR_TYPED else 2)
		sb.shadow_color = Color(0, 0, 0, 0.25)
		sb.shadow_size = 2
		sb.shadow_offset = Vector2(1, 2)
		sb.set_corner_radius_all(6)
		return sb
	sb.bg_color = Color(color, 0.25 if color in MARK_COLORS.values() else 0.07)
	sb.border_color = color
	sb.set_border_width_all(2)
	sb.shadow_color = Color(color, 0.3)
	sb.shadow_size = 5
	sb.set_corner_radius_all(8)
	return sb

func _render() -> void:
	for r in range(WordleEngine.MAX_GUESSES):
		for c in range(WordleEngine.WORD_LENGTH):
			var tile: Dictionary = tiles[r][c]
			tile.panel.visible = r < engine.tries   # Expert has a row less
			var letter := ""
			var color := COLOR_EMPTY
			if r < engine.guesses.size():
				letter = engine.guesses[r][c]
				color = MARK_COLORS[engine.marks[r][c]]
			elif r == engine.guesses.size() and c < current.length():
				letter = current[c]
				color = COLOR_TYPED
			tile.label.text = letter
			tile.panel.add_theme_stylebox_override("panel", _tile_style(color))
			var marked: bool = r < engine.guesses.size()
			tile.label.add_theme_color_override("font_color", (Color.WHITE if marked else HomeKit.CLASSIC.ink) if _is_classic() else Color.WHITE)

	var states: Dictionary = engine.letter_states()
	for letter in key_buttons:
		var color: Color = MARK_COLORS[states[letter]] if states.has(letter) else COLOR_KEY
		var sb: StyleBox = _tile_style(color) if states.has(letter) else StyleBoxEmpty.new()
		for state in ["normal", "hover", "pressed", "focus"]:
			key_buttons[letter].add_theme_stylebox_override(state, sb)
		var kcol: Color = Color.WHITE
		if _is_classic():
			kcol = Color.WHITE   # was: ink on a paper key; unmarked keys are bare letters now
		for cn in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			key_buttons[letter].add_theme_color_override(cn, kcol)

# ---------- Home screen (home_kit.gd) ----------

const TITLE_FOR_HOME := preload("res://scripts/games/wordle/wordle_help.gd").TITLE

func _build_home() -> void:
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S9 Arcade Marquee (2026-12-16 audit; first in Word), tile colours.
		"daily_helps": true,   # one 💡 every 12 h, subscribers 5 a day
		"pause": "carousel",   # pause_plain needs it
		"pause_plain": true,   # §19f: bare words
		"records": true,   # one 🏆 screen: leaderboard, badges, stats
		"landing": "marquee",
		"landing_style": MenuStyles,
		"title_colors": [Color("7dff3a"), Color("ffe03a")],
		"landing_colors": [Color("0b0f1e"), Color("1b2448")],
		"help": preload("res://scripts/games/wordle/wordle_help.gd"),
		"info": info,
		"play_look": "tiles", "play_color": Color("e8b93a"),  # STANDARDS §9.8a
		"accent": HomeKit.LIME,
		"subtitle": "Guess the five-letter word in six tries.",
		"logo": _draw_home_logo,
		"modes": [
			{"text": "🔤  Guess a word", "sub": "Solo", "action": _new_word.bind(false)},
			{"text": "🎯  Expert", "sub": "Five tries, and you must use every clue", "action": _new_expert},
			{"text": "👥  Set a word for a friend", "sub": "One types a secret word, the other guesses", "multi": true, "action": _new_word.bind(true)},
		],
		"play": [{"text": "📅  Word of the day", "sub": "The same word for everybody", "action": _open_days, "card": true}],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": func(): var d = SaveUtil.read(SAVE_PATH); return "" if d == null else (tr("Guess %d of 5") if d.get("expert", false) else tr("Guess %d of 6")) % (d.guesses.size() + 1),
		"restart": _restart,
		"helps": [{"text": "💡 Hint", "how": "Tells you one letter of the word and where it goes. That word then counts for no records.", "action": _help_letter}],
		"board": "Wins",
		"board_note": "Words guessed on your own.",
	})
	add_child(home)

func _on_pause_home() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _draw_home_logo(c: Control) -> void:
	var k := minf(c.size.y / 2.4, 62.0)
	var o := Vector2(c.size.x / 2.0 - k * 2.5, c.size.y / 2.0 - k * 1.05)
	var rows := [["W", 0], ["O", 1], ["R", 2], ["D", 0], ["S", 0]]
	var rows2 := [["V", 2], ["I", 2], ["R", 2], ["A", 2], ["L", 2]]
	for i in 5:
		for spec in [[rows[i], 0], [rows2[i], 1]]:
			var cell: Array = spec[0]
			var r := Rect2(o + Vector2(i * k, spec[1] * k * 1.1), Vector2(k, k)).grow(-4)
			var col: Color = MARK_COLORS[[WordleEngine.Mark.ABSENT, WordleEngine.Mark.PRESENT, WordleEngine.Mark.CORRECT][cell[1]]]
			HomeKit.glow_rect(c, r, col, 2.0, 0.3)
			HomeKit.glow_text(c, r.get_center(), cell[0], int(k * 0.5), Color.WHITE)

func _save_path() -> String:
	return Daily.SAVE_PATH if daily_day != "" else SAVE_PATH

## 🎯 Expert (subscribers).
func _new_expert() -> void:
	if not HomeKit.full_access():
		home.show_home()
		home.open_offer({}, _new_expert)
		return
	home.hide_home()
	two_player = false
	expert = true
	SaveUtil.delete(SAVE_PATH)
	_new_game()

## 📅 Today's word (free) and, under it, the four weeks before it (subscribers), found ones in green.
func _open_days() -> void:
	var parts: Array = home.card(tr("📅 Word of the day"))
	var body: VBoxContainer = parts[1]
	var today := Daily.date()
	var r := Daily.result(today, engine.spanish)
	if r < 0:
		var go := HomeKit.neon_button(tr("Today"), HomeKit.GO, 30, 96)
		go.pressed.connect(_play_day.bind(today))
		body.add_child(go)
		home.dress_play(go)   # §9.8a: like the Landing's first row
	else:   # nothing to press: a line of text (a disabled tiles button showed its own words over the tiles)
		body.add_child(HomeKit.label(tr("Today: solved in %d") % r if r > 0 else tr("Today: not found"), 36, HomeKit.GO if r > 0 else Color("ff8a8a"), true))
		body.add_child(HomeKit.label(tr("A new word comes at midnight."), 24, HomeKit.DIM, true))
	if HomeKit.full_access() or home.can_offer():
		body.add_child(home.section("Past days" if HomeKit.full_access() else "★ Past days"))
		var grid := GridContainer.new()
		grid.columns = 7
		body.add_child(grid)
		for back in range(Daily.ARCHIVE_DAYS, 0, -1):
			var day := Daily.date(back)
			var got := Daily.result(day, engine.spanish)
			var b := HomeKit.neon_button(str(int(day.right(2))), HomeKit.BUTTON, 28, 84)
			HomeKit.bare_button(b, HomeKit.GO if got > 0 else Color.WHITE)
			b.add_theme_color_override("font_color", HomeKit.GO if got > 0 else (Color("ff8a8a") if got == Daily.LOST else Color(1, 1, 1, 0.85 if HomeKit.full_access() else 0.45)))
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.pressed.connect(_play_day.bind(day))
			grid.add_child(b)
	home.show_card(parts[0])

func _play_day(day: String) -> void:
	if day != Daily.date() and not HomeKit.full_access():
		home.open_offer({}, _play_day.bind(day))
		return
	home.play_now(_start_day.bind(day))

func _start_day(day: String) -> void:
	two_player = false
	expert = false
	daily_day = day
	_deal(Daily.word(day, WordleEngine.ANSWERS_ES if engine.spanish else WordleEngine.ANSWERS))
	var d = SaveUtil.read(Daily.SAVE_PATH)   # this day's word was left half done
	if d is Dictionary and str(d.get("day", "")) == day and bool(d.get("spanish", false)) == engine.spanish:
		helped = bool(d.get("helped", false))
		_put_guesses(d.get("guesses", []))
	_render()

func _put_guesses(list: Array) -> void:
	for g in list:
		engine.guesses.append(str(g))
		engine.marks.append(WordleEngine.score_guess(str(g), engine.answer))

func _new_word(two: bool) -> void:
	two_player = two
	expert = false
	SaveUtil.delete(SAVE_PATH)
	_new_game()
	if two_player:
		setting = true
		message_label.text = tr("Word setter: type a 5-letter word, then Enter. Guesser — look away!")
		_render()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

func _save_game() -> void:
	if not playing or setting or engine.game_over:
		return
	SaveUtil.write(_save_path(), {"answer": engine.answer, "guesses": engine.guesses, "spanish": engine.spanish, "two": two_player,
		"expert": expert, "helped": helped, "day": daily_day})

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null:
		_new_game()
		return
	two_player = bool(d.get("two", false))
	expert = bool(d.get("expert", false))
	daily_day = ""
	_deal(str(d.answer))
	helped = bool(d.get("helped", false))
	_put_guesses(d.get("guesses", []))
	_render()

## hub.py boxes / contact sheet: a word half guessed, and the result card.
func review_play() -> void:
	home.play_now(_new_word.bind(false))
	engine.reset("PLANT")
	for w in ["CRANE", "SLANT"]:
		engine.submit(w)
	_render()

func review_over() -> void:
	_record_result(engine.submit("PLANT") == "won")

# ---------- helps (STANDARDS §17) ----------

## 💡 help: tells one letter of the answer and its place (one you have
## not already got green).
func _help_letter() -> bool:
	if not playing or setting or engine.game_over or engine.answer == "":
		return false
	var open: Array = []
	for i in engine.answer.length():
		var got := false
		for g in engine.marks.size():
			got = got or engine.marks[g][i] == WordleEngine.Mark.CORRECT
		if not got:
			open.append(i)
	if open.is_empty():
		return false
	var i: int = open.pick_random()
	message_label.text = "💡 " + tr("Letter %d is %s") % [i + 1, engine.answer[i].to_upper()]
	helped = true
	_sfx("powerup")
	return true
