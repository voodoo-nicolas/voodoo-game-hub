extends Control

## Anagrams -- tap the letter tiles in order to spell the hidden word. The
## word checks itself once every tile is used.

const AnEngine = preload("res://scripts/games/anagrams/anagrams_engine.gd")
const HomeKit = preload("res://scripts/games/anagrams/home_kit.gd")
const Extras = preload("res://scripts/games/anagrams/game_extras.gd")
const MenuStyles = preload("res://scripts/games/anagrams/menu_styles.gd")
## Recorded sounds from the shared library (tile taps, solved word); a miss stays synth.
const SoundLib = preload("res://scripts/games/anagrams/sound_lib.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const UI = preload("res://scripts/common/ui.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it,
## and the game must still run there (without the ? button).
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"

const BEST_PATH := "user://anagrams_best.json"
const SAVE_PATH := "user://anagrams_save.json"
const COLOR_TILE := HomeKit.GOLD
const COLOR_USED := Color(0.35, 0.35, 0.42)
const COLOR_INK := Color.WHITE

var info = null  # GameInfo; null on apps without it, so guard every use
var helped := false   # a 💡 was used in this one: it sets no records, for anybody
var started := false  # a round is on (not just the one behind the Landing)
var home  # HomeKit: Home screen + pause menu
var extras  # Extras: subscriber backgrounds, focus pause, wide layout (game_extras.gd)
var engine: AnEngine
var progress_label: Label
var answer_label: Label
var feedback_label: Label
var tiles_box: HBoxContainer
var end_dialog: ColorRect
var picked: Array = []      # indices into engine.letters, in order
var tiles: Array = []
var best: int = 0
var locked: int = 0         # letters fixed in place by hints
var feedback_timer: Timer

var hint_btn: Button  # 💡 Hint (the kit keeps its count)

func _ready() -> void:
	preload("res://scripts/games/anagrams/anagrams_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = AnEngine.new()
	engine.load_words()
	var data = SaveUtil.read(BEST_PATH)
	if data != null:
		best = int(data.get("best", 0))
	_build_ui()
	_start_new_game()
	started = false   # only the round behind the Landing: closing the app there used to save it over the real one
	var m = get_node_or_null("/root/Music")
	if m:
		m.play("calm", self, 4, 2.0)

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	bg = HomeKit.backdrop()
	add_child(bg)
	extras = Extras.new(HomeKit)
	add_child(extras)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 22)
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
	title.text = tr("🔀 Anagrams")
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", Color(1, 0.93, 0.8))
	title.add_theme_color_override("font_outline_color", Color(HomeKit.GOLD, 0.5))
	title.add_theme_constant_override("outline_size", 8)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(title)
	var restart_btn := Button.new()
	restart_btn.text = "↺"
	restart_btn.custom_minimum_size = Vector2(76, 64)
	restart_btn.add_theme_font_size_override("font_size", 30)
	restart_btn.add_theme_font_size_override("font_size", 26)
	restart_btn.pressed.connect(_start_new_game)
	extras.bare([restart_btn])
	bar.add_child(restart_btn)

	progress_label = Label.new()
	progress_label.add_theme_font_size_override("font_size", 26)
	progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(progress_label)

	var spacer_top := Control.new()
	spacer_top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(spacer_top)

	answer_label = Label.new()
	answer_label.add_theme_font_size_override("font_size", 64)
	answer_label.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
	answer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(answer_label)

	feedback_label = Label.new()
	feedback_label.add_theme_font_size_override("font_size", 28)
	feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback_label.custom_minimum_size = Vector2(0, 40)
	root.add_child(feedback_label)

	tiles_box = HBoxContainer.new()
	tiles_box.set_meta("game_pieces", true)
	tiles_box.alignment = BoxContainer.ALIGNMENT_CENTER
	tiles_box.add_theme_constant_override("separation", 8)
	root.add_child(tiles_box)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(spacer)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	var rm := MarginContainer.new()
	rm.add_theme_constant_override("margin_bottom", 40)
	rm.add_child(row)
	root.add_child(rm)
	row.add_child(_button(tr("🔀 Shuffle"), _on_shuffle))
	row.add_child(_button(tr("Clear"), _on_clear))
	hint_btn = _button(tr("💡 Hint"), _on_hint)
	row.add_child(hint_btn)
	row.add_child(_button(tr("Skip"), _on_skip))

	feedback_timer = Timer.new()
	feedback_timer.one_shot = true
	feedback_timer.wait_time = 1.4
	feedback_timer.timeout.connect(_clear_feedback)
	add_child(feedback_timer)

	end_dialog = UI.build_dialog(tr("Round Over"), [
		{"text": tr("Play Again"), "action": _start_new_game},
		{"text": tr("🏠 %s Home") % tr(TITLE_FOR_HOME), "action": _go_home},
	], true)
	add_child(end_dialog)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(preload("res://scripts/games/anagrams/anagrams_help.gd"))
	_build_home()
	if info:
		add_child(info)
		if best > 0:
			info.high("Best score", best)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.75)  # between the tiles and the buttons
	add_child(drawer)

func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(128, 76)
	b.add_theme_font_size_override("font_size", 26)
	b.pressed.connect(action)
	extras.bare([b])   # §19f: words, no boxes
	return b

func _start_new_game() -> void:
	started = true
	helped = false
	engine.new_round(TranslationServer.get_locale().begins_with("es"))
	end_dialog.visible = false
	_new_word()

func _new_word() -> void:
	picked = []
	locked = 0
	for t in tiles:
		t.queue_free()
	tiles = []
	var n: int = engine.letters.size()
	var w: float = min(66.0 if extras.is_low else 96.0, (get_viewport_rect().size.x - 40.0) / n - 8.0)
	for i in n:
		var b := Button.new()
		b.custom_minimum_size = Vector2(w, w * 1.15)
		b.add_theme_font_size_override("font_size", int(w * 0.55))
		b.add_theme_color_override("font_color", COLOR_INK)
		b.add_theme_color_override("font_disabled_color", Color(0.6, 0.6, 0.65))
		b.focus_mode = Control.FOCUS_NONE
		b.set_meta("sfx", "key")
		b.pressed.connect(_on_tile.bind(i))
		tiles_box.add_child(b)
		tiles.append(b)
	_render()

## Look (STANDARDS §9): "classic" = cream letter tiles (default); "voodoo" = the neon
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
	if not tiles.is_empty() and engine:
		_render()

func _is_classic() -> bool:
	return skin == "classic"

func _render() -> void:
	progress_label.text = tr("Word %d of %d   Score: %d   Best: %d") % [min(engine.index + 1, AnEngine.ROUND), AnEngine.ROUND, engine.score, best]
	var shown := ""
	for k in engine.target.length():
		shown += (engine.letters[picked[k]] if k < picked.size() else "_") + " "
	answer_label.text = shown.strip_edges()
	for i in mini(tiles.size(), engine.letters.size()):   # the next word can be shorter than the tiles still on screen
		var used: bool = picked.has(i)
		tiles[i].text = engine.letters[i]
		tiles[i].disabled = used
		var sb := HomeKit.neon_box(COLOR_USED if used else COLOR_TILE, "disabled" if used else "normal")
		sb.bg_color = Color(COLOR_USED, 0.15) if used else Color(COLOR_TILE, 0.16)
		if _is_classic():
			sb = StyleBoxFlat.new()
			sb.bg_color = Color("b9b3a3") if used else Color("f4efe4")
			sb.border_color = Color("8a8473")
			sb.set_border_width_all(3)
			sb.set_corner_radius_all(10)
			sb.shadow_color = Color(0, 0, 0, 0.3)
			sb.shadow_size = 3
			sb.shadow_offset = Vector2(1, 2)
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			tiles[i].add_theme_stylebox_override(st, sb)
		for cn in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
			tiles[i].add_theme_color_override(cn, (HomeKit.CLASSIC.ink if not used else HomeKit.CLASSIC.pencil) if _is_classic() else COLOR_INK)

func _on_tile(i: int) -> void:
	if picked.has(i) or engine.is_over():
		return
	picked.append(i)
	SoundLib.play(self, "impact/wood_light", -8.0)
	_render()
	if picked.size() == engine.letters.size():
		_check()

func _guess() -> String:
	var s := ""
	for i in picked:
		s += engine.letters[i]
	return s

func _check() -> void:
	var g := _guess()
	var pts := engine.points_for_current()
	if engine.submit(g):
		SoundLib.play(self, "reward/accomplished")
		_feedback(tr("✓ %s  +%d") % [g, pts], Color(0.5, 0.95, 0.5))
		_advance()
	else:
		_sfx("letter_wrong")
		_feedback(tr("✗ Not it — try again"), Color(1, 0.45, 0.45))
		picked = picked.slice(0, locked)
		_render()

func _advance() -> void:
	if engine.is_over():
		SaveUtil.delete(SAVE_PATH)
		if helped:   # one rule for everybody: a round with a hint sets no records
			end_dialog.get_meta("message_label").text = tr("Score: %d") % engine.score + "\n" + tr("Played with a hint: no records.")
			end_dialog.visible = true
			_render()
			return
		if engine.score > best:
			best = engine.score
			SaveUtil.write(BEST_PATH, {"best": best})
		if info:
			info.add("Rounds played")
			info.best("Best score", best)
		end_dialog.get_meta("message_label").text = tr("Score: %d") % engine.score + "\n" + tr("Best: %d") % best
		end_dialog.visible = true
		_render()
		return
	_new_word()

func _feedback(text: String, col: Color) -> void:
	feedback_label.text = text
	feedback_label.add_theme_color_override("font_color", col)
	feedback_timer.start()

func _clear_feedback() -> void:
	feedback_label.text = ""

func _on_shuffle() -> void:
	# keep hinted letters where they are; reshuffle the rest
	var keep: Array = []
	for k in locked:
		keep.append(engine.letters[picked[k]])
	engine.letters.shuffle()
	picked = []
	for ch in keep:
		for i in engine.letters.size():
			if engine.letters[i] == ch and not picked.has(i):
				picked.append(i)
				break
	_render()

func _on_clear() -> void:
	picked = picked.slice(0, locked)
	_render()

func _on_hint() -> void:
	home.try_help(_hint_now)

## 💡 help (STANDARDS §17): places the next letter of the answer.
func _hint_now() -> bool:
	if engine.is_over() or locked >= engine.target.length() - 1:
		return false
	helped = true
	engine.hints += 1
	locked += 1
	# rebuild: first `locked` letters of the answer, taken from the tiles
	picked = []
	for k in locked:
		var ch: String = engine.target[k]
		for i in engine.letters.size():
			if engine.letters[i] == ch and not picked.has(i):
				picked.append(i)
				break
	_render()
	return true

func _on_skip() -> void:
	if engine.is_over():
		return
	_feedback(tr("It was %s") % engine.target, Color(0.9, 0.8, 0.4))
	engine.skip()
	_advance()

# ---------- Home screen (home_kit.gd) ----------

const TITLE_FOR_HOME := preload("res://scripts/games/anagrams/anagrams_help.gd").TITLE

func _build_home() -> void:
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S16 Brass Plaque (gears, like the owner's
		# typewriter art); Cinzel Decorative, gold on teal.
		"landing": "brass",
		"landing_style": MenuStyles,
		"title_font": "res://games/anagrams/title.ttf",
		"title_colors": [Color("f2d38a"), Color("e8b04a")],
		"landing_colors": [Color("0b1f24"), Color("163a3c")],
		"menu_color": Color("e8b04a"),
		"help": preload("res://scripts/games/anagrams/anagrams_help.gd"),
		"records": true,
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"daily_helps": true,   # one help every 12 h, subscribers 5 a day
		"options": func(body): extras.options(body),
		"info": info,
		"play_look": "plaque", "play_color": Color("b8842f"),  # STANDARDS §9.8a
		"accent": HomeKit.GOLD,
		"subtitle": "Unscramble the letters. Ten words a round.",
		"logo": _draw_home_logo,
		"modes": [{"text": "▶  New round", "sub": "10 words", "action": _new_round}],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _start_new_game,
		"helps": [{"text": "💡 Hint", "how": "Places the next letter of the answer.", "action": _hint_now}],
		"board_note": "Your best round without a hint: 10 points per letter.",
	})
	add_child(home)
	extras.setup(self, home, {"id": "anagrams", "in_run": func(): return started and not engine.is_over(), "hide": [tiles_box, answer_label]})
	extras.tidy(end_dialog)
	extras.fitted.connect(_on_fit)
	home.track_help_button(hint_btn, "💡 Hint")

func _on_pause_home() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _draw_home_logo(c: Control) -> void:
	var word := ["W", "O", "R", "D"]
	var k := minf(c.size.y * 0.42, 62.0)
	var o := Vector2(c.size.x / 2.0 - k * 2.2, c.size.y / 2.0 - k / 2.0)
	var tilt := [-0.12, 0.08, -0.05, 0.14]
	for i in 4:
		var ctr := o + Vector2(i * k * 1.12 + k / 2.0, k / 2.0 + (8 if i % 2 == 0 else -8))
		c.draw_set_transform(ctr, tilt[i], Vector2.ONE)
		HomeKit.glow_rect(c, Rect2(Vector2(-k / 2.0, -k / 2.0), Vector2(k, k)), COLOR_TILE, 2.5, 0.12)
		HomeKit.glow_text(c, Vector2.ZERO, ["R", "D", "W", "O"][i], int(k * 0.6), Color.WHITE)
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

func _save_game() -> void:
	if engine == null or not started or engine.is_over() or engine.target == "":
		return
	SaveUtil.write(SAVE_PATH, {"queue": engine.queue, "target": engine.target, "letters": engine.letters,
		"index": engine.index, "score": engine.score, "hints": engine.hints, "spanish": engine.spanish, "locked": locked, "helped": helped})

## From Home: a fresh round replaces any saved one.
func _new_round() -> void:
	SaveUtil.delete(SAVE_PATH)
	_start_new_game()

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	return "" if d == null else tr("Word %d of %d") % [int(d.get("index", 0)) + 1, AnEngine.ROUND]

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if d == null or str(d.get("target", "")) == "":
		_start_new_game()
		return
	started = true
	helped = bool(d.get("helped", false))
	engine.spanish = bool(d.get("spanish", false))
	engine.queue = Array(d.get("queue", []))
	engine.target = str(d.target)
	engine.letters = Array(d.get("letters", []))
	engine.index = int(d.get("index", 0))
	engine.score = int(d.get("score", 0))
	engine.hints = int(d.get("hints", 0))
	end_dialog.visible = false
	_new_word()
	locked = clampi(int(d.get("locked", 0)), 0, engine.target.length() - 1)
	for k in locked:
		var ch: String = engine.target[k]
		for i in engine.letters.size():
			if engine.letters[i] == ch and not picked.has(i):
				picked.append(i)
				break
	_render()

func _sfx(sound: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

## Sizes for this window (game_extras.gd).
func _on_fit(wide: bool, low: bool) -> void:
	tiles_box.get_parent().add_theme_constant_override("separation", 6 if low else 22)
	answer_label.add_theme_font_size_override("font_size", 44 if low else 64)
	if not tiles.is_empty():
		var w: float = min(66.0 if low else 96.0, (size.x - 40.0) / tiles.size() - 8.0)
		for t in tiles:
			t.custom_minimum_size = Vector2(w, w * 1.15)
			t.add_theme_font_size_override("font_size", int(w * 0.55))

# ---------- box-count hooks (tools/box_steps.json) ----------

func review_records() -> void:
	home.show_records()

func review_options() -> void:
	home._show_options()

func review_play() -> void:
	home.play_now(_new_round)

func review_pause() -> void:
	home.pause()

func review_result() -> void:
	_new_round()
	_solve_all()

## Tests: the whole solution at once.
func _solve_all() -> void:
	while not engine.is_over():
		engine.submit(engine.target)
	_advance()
