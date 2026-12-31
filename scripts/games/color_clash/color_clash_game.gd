extends Control

## Color Clash -- a Stroop test: does the color word match its ink? Builds its whole UI in code.

## Landing menu style: S11 Sticker Board (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/color_clash/menu_styles.gd")
const ColorClashEngine = preload("res://scripts/games/color_clash/color_clash_engine.gd")
const HomeKit = preload("res://scripts/games/color_clash/home_kit.gd")
const SoundLib = preload("res://scripts/games/color_clash/sound_lib.gd")
# Recorded sounds from the shared library (Dec-2026 audit); the rest stay on the Sfx autoload.
const LIB_SOUNDS := {"letter_right": "reward/coin_short", "powerup": "reward/powerup"}
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it,
## and the game must still run there (without the ? button).
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"

var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit: Home screen + pause menu
var engine
var running: bool = false

var start_box: Control
var play_box: Control
var end_box: Control
var time_label: Label
var score_label: Label
var word_label: Label
var feedback_label: Label
var end_label: Label
var answer_row: HBoxContainer

func _ready() -> void:
	preload("res://scripts/games/color_clash/color_clash_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = ColorClashEngine.new()
	_build_ui()
	_show_start()  # Home covers it; Play starts a round

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	theme = HomeKit.neon_theme()
	var bg := HomeKit.backdrop()
	add_child(bg)
	var look = SaveUtil.read(LOOK_PATH)
	if look is Dictionary:
		back_look = clampi(int(look.get("back", 0)), 0, BACKS.size() - 1)
	look_bg = Control.new()
	look_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	look_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	look_bg.draw.connect(_draw_look)
	look_bg.resized.connect(look_bg.queue_redraw)
	add_child(look_bg)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 12)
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
	_bare(hub_btn, Color.WHITE)   # §19f: no box
	hub_btn.pressed.connect(_on_pause_home)
	top_bar.add_child(hub_btn)

	var title := Label.new()
	title.text = tr("🎨 Color Clash")
	title.add_theme_font_size_override("font_size", 28)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_bar.add_child(title)

	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	help_btn = Button.new()
	help_btn.custom_minimum_size = Vector2(76, 64)
	help_btn.add_theme_font_size_override("font_size", 22)
	_bare(help_btn, HomeKit.GOLD)
	help_btn.pressed.connect(func(): home.try_help(_help_time))
	top_bar.add_child(help_btn)

	_build_start(root)
	_build_play(root)
	_build_end(root)

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(preload("res://scripts/games/color_clash/color_clash_help.gd"))
	_build_home()
	if info:
		add_child(info)
	# Must stay the last child so its tab sits above any dialog.
	add_child(SettingsDrawer.new())

func _build_start(root: VBoxContainer) -> void:
	start_box = CenterContainer.new()
	start_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(start_box)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 22)
	start_box.add_child(box)
	box.add_child(_label(tr("Does the color word match the color it is printed in?"), 30, Color(1, 1, 1), 440))
	var go := Button.new()
	go.text = tr("Start")
	go.custom_minimum_size = Vector2(300, 80)
	go.add_theme_font_size_override("font_size", 34)
	go.pressed.connect(_start_round)
	box.add_child(go)

func _build_play(root: VBoxContainer) -> void:
	play_box = MarginContainer.new()
	play_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	play_box.add_theme_constant_override("margin_left", 16)
	play_box.add_theme_constant_override("margin_right", 16)
	play_box.add_theme_constant_override("margin_bottom", 24)
	root.add_child(play_box)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	play_box.add_child(box)

	var hud := HBoxContainer.new()
	box.add_child(hud)
	time_label = _label("", 34, Color(1, 0.84, 0.3))
	time_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hud.add_child(time_label)
	score_label = _label("", 34, Color(0.5, 1, 0.6))
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud.add_child(score_label)

	var q_center := CenterContainer.new()
	q_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(q_center)
	var q_box := VBoxContainer.new()
	q_box.add_theme_constant_override("separation", 16)
	q_center.add_child(q_box)
	word_label = _label("", 96, Color(1, 1, 1))
	q_box.add_child(word_label)
	feedback_label = _label(" ", 30, Color(1, 1, 1))
	q_box.add_child(feedback_label)

	var row := HBoxContainer.new()
	answer_row = row
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	row.add_child(_answer_button(tr("✔ Match"), true, Color(0.2, 0.55, 0.3)))
	row.add_child(_answer_button(tr("✖ No match"), false, Color(0.65, 0.25, 0.25)))

func _answer_button(text: String, says_match: bool, color: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 150)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 34)
	b.set_meta("sfx", "")  # the game plays its own right / wrong sound
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(14)
	var pressed := sb.duplicate()
	pressed.bg_color = color.lightened(0.25)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("focus", sb)
	b.pressed.connect(_on_answer.bind(says_match))
	return b

func _build_end(root: VBoxContainer) -> void:
	end_box = CenterContainer.new()
	end_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(end_box)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 20)
	end_box.add_child(box)
	box.add_child(_label(tr("Time's up!"), 44, Color(1, 0.84, 0.3)))
	end_label = _label("", 30, Color(1, 1, 1), 440)
	box.add_child(end_label)
	var again := Button.new()
	again.text = tr("Play Again")
	again.custom_minimum_size = Vector2(300, 72)
	again.add_theme_font_size_override("font_size", 30)
	again.pressed.connect(_start_round)
	box.add_child(again)
	var hub := Button.new()
	hub.text = tr("🏠 %s Home") % tr(TITLE_FOR_HOME)
	hub.custom_minimum_size = Vector2(320, 64)
	_bare(hub, Color.WHITE)
	hub.pressed.connect(_go_home)
	box.add_child(hub)

func _label(text: String, size: int, color: Color, width: float = 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if width > 0.0:
		l.custom_minimum_size = Vector2(width, 0)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
	return l

func _show_start() -> void:
	running = false
	start_box.visible = true
	play_box.visible = false
	end_box.visible = false

func _start_round() -> void:
	engine.reset()
	_fresh_run()
	running = true
	start_box.visible = false
	end_box.visible = false
	play_box.visible = true
	feedback_label.text = " "
	_render()

func _process(delta: float) -> void:
	if not running:
		return
	engine.tick(delta)
	time_label.text = tr("⏱ %d") % ceili(engine.time_left)
	if engine.is_over():
		_finish()

func _render() -> void:
	# The names are mixed-case in the translation tables; shown in capitals.
	word_label.text = tr(engine.NAMES[engine.word]).to_upper()
	word_label.add_theme_color_override("font_color", engine.COLORS[engine.ink])
	score_label.text = tr("Score: %d") % engine.score
	time_label.text = tr("⏱ %d") % ceili(engine.time_left)

func _on_answer(says_match: bool) -> void:
	if not running:
		return
	var ok: bool = engine.answer(says_match)
	_sfx("letter_right" if ok else "letter_wrong")
	feedback_label.text = tr("✔") if ok else tr("✖ −2 s")
	feedback_label.add_theme_color_override("font_color", Color(0.5, 1, 0.6) if ok else Color(1, 0.4, 0.4))
	feedback_label.modulate.a = 1.0
	create_tween().tween_property(feedback_label, "modulate:a", 0.0, 0.6)
	if engine.is_over():
		_finish()
	else:
		_render()

func _finish() -> void:
	if not running:
		return
	running = false
	play_box.visible = false
	end_box.visible = true
	SaveUtil.delete(SAVE_PATH)
	var text := tr("Score: %d") % engine.score + "\n" + tr("Best streak: %d") % engine.best_streak
	if info:
		info.add("Games played")
		info.high("Best streak", int(clean.get("streak", engine.best_streak)))
		var record: bool = info.high("Best score", int(clean.get("score", engine.score))) and engine.score > 0
		if record:
			text += "\n" + tr("New best!")
			info.celebrate("New best!")
		else:
			text += "\n" + tr("Best: %d") % int(info.get_stat("Best score", 0))
	if helped:
		text += "\n" + tr("Records count from before the help.")
	end_label.text = text

func _sfx(sound: String) -> void:
	if LIB_SOUNDS.has(sound):
		SoundLib.play(self, LIB_SOUNDS[sound], -4.0)
		return
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

# ---------- Home screen (home_kit.gd) ----------

const TITLE_FOR_HOME := preload("res://scripts/games/color_clash/color_clash_help.gd").TITLE

func _build_home() -> void:
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S11 Sticker Board; colours triadic red/yellow/blue.
		"landing": "stickers",
		"landing_style": MenuStyles,
		"title_font": "res://games/color_clash/title.ttf",
		"title_colors": [Color("ff4040"), Color("ffd23c"), Color("3c78ff")],
		"landing_colors": [Color("1a1020"), Color("2a1838")],
		"menu_color": Color("ffd23c"),
		"retro": true,
		"records": true,
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"options": _look_options,
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"daily_helps": true,   # one help (money model, owner 2026-12-23)
		"help": preload("res://scripts/games/color_clash/color_clash_help.gd"),
		"info": info,
		"play_look": "brush", "play_color": Color("ff4fa0"),  # STANDARDS §9.8a
		"accent": HomeKit.MAGENTA,
		"subtitle": "Does the word match its ink? Answer fast — 45 seconds.",
		"logo": _draw_home_logo,
		"modes": [{"text": "▶  Play", "sub": "45-second round", "action": _start_round}],
		"restart": _start_round,
		"helps": [{"text": "⏱ +10 seconds", "how": "Adds 10 seconds to the clock.", "action": _help_time}],
		"board_note": "Your best score in one round.",
	})
	add_child(home)
	home.track_help_button(help_btn, "⏱ +10 seconds")
	resized.connect(_fit)
	_fit.call_deferred()

func _on_pause_home() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _draw_home_logo(c: Control) -> void:
	var h := minf(c.size.y, 170.0)
	var ctr := Vector2(c.size.x / 2.0, c.size.y / 2.0)
	var words := [[tr("Red").to_upper(), engine.COLORS[2] if engine.COLORS.size() > 2 else HomeKit.CYAN, -h * 0.28],
		[tr("Blue").to_upper(), engine.COLORS[0] if engine.COLORS.size() > 0 else HomeKit.PINK, h * 0.05],
		[tr("Green").to_upper(), engine.COLORS[3] if engine.COLORS.size() > 3 else HomeKit.GOLD, h * 0.36]]
	for w in words:
		HomeKit.glow_text(c, ctr + Vector2(0, w[2]), w[0], int(h * 0.24), w[1])

# ---------- helps (STANDARDS §17) ----------

## ⏱ help: ten more seconds on the clock.
func _help_time() -> bool:
	if not running or engine.is_over():
		return false
	_mark_help()
	engine.time_left += 10.0
	_sfx("powerup")
	return true

# ---------- save, help, look and layout (2026-12-25) ----------

const SaveUtil = preload("res://scripts/common/save_util.gd")
const VOODOO_PATH := "res://scripts/common/voodoo.gd"   # loaded, never preloaded (apps before v0.21)
const SAVE_PATH := "user://color_clash_save.json"
const LOOK_PATH := "user://color_clash_look.json"
## Backgrounds a subscriber can pick (looks only). The first one is everybody's.
const BACKS := ["Night", "Sunset", "Sea"]
const BACK_COLORS := [[], [Color("2a0f3a"), Color("8a3a32")], [Color("04203a"), Color("0f6a70")]]

var back_look := 0
var voodoo_on := false
var Voodoo = load(VOODOO_PATH) if ResourceLoader.exists(VOODOO_PATH) else null
var look_bg: Control
var help_btn: Button
var helped := false          # a help was used in this game: records stay as they were before it
var clean := {}              # the score (and streak) at that moment
var run_id := 0              # a timer from an abandoned game must not touch the new one

func _fresh_run() -> void:
	run_id += 1
	helped = false
	clean = {}
	SaveUtil.delete(SAVE_PATH)

func _mark_help() -> void:
	if not helped:
		helped = true
		clean = {"score": engine.score, "streak": engine.best_streak}

func _in_run() -> bool:
	return play_box != null and play_box.visible

## The engine's own numbers, whatever they are (its random source and question bank aside).
func _engine_state() -> Dictionary:
	var d := {}
	for p in engine.get_property_list():
		if int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE and not str(p.name) in ["rng", "bank"]:
			d[str(p.name)] = engine.get(p.name)
	return d

## The kit calls this on pausing and leaving.
func _save_game() -> void:
	if _in_run():
		SaveUtil.write(SAVE_PATH, {"e": var_to_str(_engine_state()), "helped": helped, "clean": var_to_str(clean), "x": _extra()})

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	var e = str_to_var(str(d.get("e", ""))) if d is Dictionary else null
	if not e is Dictionary:
		_start_round()
		return
	run_id += 1
	for k in e:
		engine.set(k, e[k])
	helped = bool(d.get("helped", false))
	var c = str_to_var(str(d.get("clean", "{}")))
	clean = c if c is Dictionary else {}
	start_box.visible = false
	end_box.visible = false
	play_box.visible = true
	_resume_run(d.get("x", {}))

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	var e = str_to_var(str(d.get("e", ""))) if d is Dictionary else null
	return tr("Score: %d") % int(e.score) if e is Dictionary else ""

func _extra() -> Dictionary:
	return {}

func _resume_run(_x: Dictionary) -> void:
	running = true
	feedback_label.text = " "
	_render()

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_PAUSED:
			if play_box:
				play_box.modulate.a = 0.0   # no reading or memorizing while the clock stands still
		NOTIFICATION_UNPAUSED:
			if play_box:
				play_box.modulate.a = 1.0
		NOTIFICATION_WM_CLOSE_REQUEST:
			_save_game()
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			if is_node_ready() and home and _in_run() and not get_tree().paused:
				home.pause()

func _bare(b: Button, color: Color, line: bool = false) -> void:
	HomeKit.bare_button(b, color, line)
	for st in ["font_color", "font_focus_color", "font_disabled_color"]:
		b.add_theme_color_override(st, color)

func _draw_look() -> void:
	var s := look_bg.size
	var k: int = back_look if HomeKit.full_access() else 0
	var cols: Array = [Color("0a0212"), Color("2a0a3a")] if voodoo_on else BACK_COLORS[k]
	if not cols.is_empty():
		look_bg.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)]),
			PackedColorArray([cols[0], cols[0], cols[1], cols[1]]))
	if voodoo_on and Voodoo:
		Voodoo.draw_skull(look_bg, Vector2(s.x / 2.0, s.y * 0.4), minf(s.x, s.y) * 0.55, Color(Voodoo.BONE, 0.10), Color(0, 0, 0, 0.35), Color(0, 0, 0, 0.15))

func _set_skin(name_: String) -> void:
	voodoo_on = name_ == "voodoo"
	if home:
		home._set_retro(false)   # the retro filter made small text and colours hard to read
	look_bg.queue_redraw()

func _look_options(body: Control) -> void:
	var sub: bool = HomeKit.full_access()
	if not sub and not home.can_offer():
		return   # an app with nothing to subscribe to: no locked row
	body.add_child(home.section("Background"))
	var names: Array = []
	for i in BACKS.size():
		names.append(tr(BACKS[i]) if sub or i == 0 else "★ " + tr(BACKS[i]))
	body.add_child(home.choice_row(names, back_look if sub else 0, _on_back))

func _on_back(i: int) -> void:
	if i > 0 and not HomeKit.full_access():
		home.open_offer({}, _on_back.bind(i))
		return
	back_look = i
	SaveUtil.write(LOOK_PATH, {"back": i})
	look_bg.queue_redraw()

## A wide window plays in a centred column; a low one (large text) gets smaller rows.
func _fit() -> void:
	var s := size
	var low := s.y < 620.0
	var is_wide := s.x > s.y * 1.15
	var side := int(maxf(16.0, (s.x - 980.0) / 2.0)) if is_wide else 16
	var room := minf(s.x - side * 2.0 - 8.0, 940.0)
	play_box.add_theme_constant_override("margin_left", side)
	play_box.add_theme_constant_override("margin_right", side)
	play_box.add_theme_constant_override("margin_bottom", 8 if low else 24)
	var card: Node = end_box.get_child(0)
	card.add_theme_constant_override("separation", 6 if low else 20)
	for c in card.get_children():   # the result, whole on a low window too
		if c is Button:
			c.custom_minimum_size.y = 50 if low else 72
		elif c == end_label:
			c.custom_minimum_size.x = minf(room, 760.0) if low else 440.0
			c.add_theme_font_size_override("font_size", 22 if low else 30)
		else:
			c.add_theme_font_size_override("font_size", 30 if low else 44)
	word_label.add_theme_font_size_override("font_size", int(minf(96.0 if low else (150.0 if is_wide else 110.0), room / 5.5)))
	for b in answer_row.get_children():
		b.custom_minimum_size.y = 100 if low else 150

# ---------- box-count hooks (tools/box_steps.json) ----------

func review_play() -> void:
	home.play_now(_start_round)

func review_over() -> void:
	_finish()
