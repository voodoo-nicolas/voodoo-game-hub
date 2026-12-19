extends Control

## Quick Math -- 60 seconds of multiple-choice arithmetic. Builds its whole UI in code.

## Landing menu style: S6 Stone Slabs (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/quick_math/menu_styles.gd")
const QuickMathEngine = preload("res://scripts/games/quick_math/quick_math_engine.gd")
const HomeKit = preload("res://scripts/games/quick_math/home_kit.gd")
## Dec-2026 audit: recorded sounds from the shared sound library (others fall back to Sfx).
const SoundLib = preload("res://scripts/games/quick_math/sound_lib.gd")
const LIB_SOUNDS := {"letter_right": "reward/coin_short", "letter_wrong": "ui/wrong", "powerup": "reward/powerup"}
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
var level_label: Label
var question_label: Label
var feedback_label: Label
var answer_buttons: Array = []
var end_label: Label
var time_bar: ProgressBar    # Dec-2026 audit: the clock as a bar that runs out
var time_fill: StyleBoxFlat
var streak_label: Label      # shows a run of right answers (3 or more)
var wide: bool = false       # PC window: a centred column with bigger text

func _ready() -> void:
	preload("res://scripts/games/quick_math/quick_math_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = QuickMathEngine.new()
	_build_ui()
	_show_start()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	theme = HomeKit.neon_theme()
	var bg := HomeKit.backdrop()
	add_child(bg)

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
	HomeKit.bare_button(hub_btn, HomeKit.BUTTON)  # STANDARDS §19f: a bare icon, no box
	for _fc in ["font_color", "font_focus_color"]:
		hub_btn.add_theme_color_override(_fc, Color(1, 1, 1, 0.92))
	hub_btn.custom_minimum_size = Vector2(76, 64)
	hub_btn.add_theme_font_size_override("font_size", 30)
	hub_btn.pressed.connect(_on_pause_home)
	top_bar.add_child(hub_btn)

	var title := Label.new()
	title.text = tr("➕ Quick Math")
	title.add_theme_font_size_override("font_size", 28)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_bar.add_child(title)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(60, 0)
	top_bar.add_child(spacer)

	_build_start(root)
	_build_play(root)
	_build_end(root)

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(preload("res://scripts/games/quick_math/quick_math_help.gd"))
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
	box.add_child(_label(tr("How many sums can you solve in 60 seconds?"), 30, Color(1, 1, 1), 440))
	var go := Button.new()
	go.text = tr("Start")
	go.custom_minimum_size = Vector2(300, 80)
	go.add_theme_font_size_override("font_size", 34)
	go.pressed.connect(_start_round)
	box.add_child(go)

func _build_play(root: VBoxContainer) -> void:
	play_box = MarginContainer.new()
	play_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	#play_box.add_theme_constant_override("margin_left", 16)
	#play_box.add_theme_constant_override("margin_right", 16)
	# Dec-2026 audit: on a wide (PC) window the round plays in a centred column (the four answers were
	# bars as wide as the window) with bigger numbers.
	var vp := get_viewport_rect().size
	wide = vp.x > vp.y * 1.15
	var side: int = int(maxf(16.0, (vp.x - 980.0) / 2.0)) if wide else 16
	play_box.add_theme_constant_override("margin_left", side)
	play_box.add_theme_constant_override("margin_right", side)
	play_box.add_theme_constant_override("margin_bottom", 24)
	root.add_child(play_box)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	play_box.add_child(box)

	var hud := HBoxContainer.new()
	box.add_child(hud)
	time_label = _label("", 34, Color(1, 0.84, 0.3))
	time_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.add_child(time_label)
	level_label = _label("", 24, Color(0.7, 0.7, 0.78))
	level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.add_child(level_label)
	score_label = _label("", 34, Color(0.5, 1, 0.6))
	score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud.add_child(score_label)
	# The clock as a bar: gold, red in the last 10 seconds.
	time_bar = ProgressBar.new()
	time_bar.show_percentage = false
	time_bar.custom_minimum_size = Vector2(0, 14)
	time_bar.max_value = 60.0
	time_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.12)
	track.set_corner_radius_all(7)
	time_bar.add_theme_stylebox_override("background", track)
	time_fill = StyleBoxFlat.new()
	time_fill.bg_color = Color(1, 0.84, 0.3)
	time_fill.set_corner_radius_all(7)
	time_bar.add_theme_stylebox_override("fill", time_fill)
	box.add_child(time_bar)

	var q_center := CenterContainer.new()
	q_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(q_center)
	var q_box := VBoxContainer.new()
	q_center.add_child(q_box)
	#question_label = _label("", 84, Color(1, 1, 1))
	question_label = _label("", 120 if wide else 96, Color(1, 1, 1))
	question_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	question_label.add_theme_constant_override("outline_size", 12)
	q_box.add_child(question_label)
	#feedback_label = _label(" ", 30, Color(1, 1, 1))
	feedback_label = _label(" ", 40, Color(1, 1, 1))
	q_box.add_child(feedback_label)
	streak_label = _label(" ", 28, Color(1, 0.84, 0.3))
	q_box.add_child(streak_label)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	box.add_child(grid)
	for i in 4:
		var b := Button.new()
		#b.custom_minimum_size = Vector2(0, 130)
		b.custom_minimum_size = Vector2(0, 150 if wide else 140)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		#b.add_theme_font_size_override("font_size", 48)
		#b.add_theme_font_size_override("font_size", 60 if wide else 54)
		b.add_theme_font_size_override("font_size", 84 if wide else 76)  # bare numbers read bigger
		b.set_meta("sfx", "")  # the game plays its own right / wrong sound
		#_paint(b, Color(0.22, 0.26, 0.4))
		_paint_bare(b)  # STANDARDS §19f: four bare numbers, no boxes; the tapped one still flashes
		b.pressed.connect(_on_answer.bind(i))
		grid.add_child(b)
		answer_buttons.append(b)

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

func _paint(button: Button, color: Color) -> void:
	var sb := HomeKit.neon_box(color, "normal")
	sb.bg_color = Color(color, 0.14)
	sb.set_corner_radius_all(14)
	var pressed := HomeKit.neon_box(color, "pressed")
	pressed.set_corner_radius_all(14)
	button.add_theme_stylebox_override("normal", sb)
	button.add_theme_stylebox_override("hover", sb)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", sb)

func _show_start() -> void:
	running = false
	start_box.visible = true
	play_box.visible = false
	end_box.visible = false

func _start_round() -> void:
	engine.reset()
	running = true
	start_box.visible = false
	end_box.visible = false
	play_box.visible = true
	feedback_label.text = " "
	streak_label.text = " "
	time_bar.max_value = maxf(60.0, engine.time_left)
	_render()
	_show_clock()

func _process(delta: float) -> void:
	if not running:
		return
	engine.tick(delta)
	time_label.text = tr("⏱ %d") % ceili(engine.time_left)
	_show_clock()
	if engine.is_over():
		_finish()

## The time bar; it grows past 60 when a help adds seconds, and turns red in the last 10.
func _show_clock() -> void:
	if time_bar == null:
		return
	time_bar.max_value = maxf(time_bar.max_value, engine.time_left)
	time_bar.value = engine.time_left
	var low: bool = engine.time_left <= 10.0
	time_fill.bg_color = Color(1, 0.35, 0.3) if low else Color(1, 0.84, 0.3)
	time_label.add_theme_color_override("font_color", Color(1, 0.4, 0.35) if low else Color(1, 0.84, 0.3))

## A new sum pops in.
func _pop_question() -> void:
	question_label.pivot_offset = question_label.size / 2.0
	question_label.scale = Vector2(0.82, 0.82)
	create_tween().tween_property(question_label, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## The answer just tapped lights up green or red for a moment.
func _flash_answer(index: int, ok: bool) -> void:
	if index < 0 or index >= answer_buttons.size():
		return
	var b: Button = answer_buttons[index]
	_paint_flash(b, Color(0.3, 0.9, 0.45) if ok else Color(0.95, 0.3, 0.3))
	var t := create_tween()
	t.tween_interval(0.22)
	#t.tween_callback(_paint.bind(b, Color(0.22, 0.26, 0.4)))
	t.tween_callback(_paint_bare.bind(b))

## An answer as a bare number: no frame, a faint light only while it is pressed.
func _paint_bare(button: Button) -> void:
	for st in ["normal", "hover", "focus"]:
		button.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	var down := StyleBoxFlat.new()
	down.bg_color = Color(1, 1, 1, 0.16)
	down.set_corner_radius_all(14)
	button.add_theme_stylebox_override("pressed", down)

func _paint_flash(button: Button, color: Color) -> void:
	var sb := HomeKit.neon_box(color, "normal")
	sb.bg_color = Color(color, 0.55)
	sb.set_corner_radius_all(14)
	for st in ["normal", "hover", "pressed", "focus"]:
		button.add_theme_stylebox_override(st, sb)

func _render() -> void:
	question_label.text = engine.question
	for i in 4:
		answer_buttons[i].text = str(engine.choices[i])
	score_label.text = tr("Score: %d") % engine.score
	level_label.text = tr("Level %d") % (engine.level() + 1)
	time_label.text = tr("⏱ %d") % ceili(engine.time_left)

## A keyboard works too: type the answer's digits and it's picked as soon as
## exactly one choice fits; Enter picks an exact match, Backspace erases.
var typed_answer := ""

func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo or get_tree().paused or not play_box.visible:
		return
	var code := k.physical_keycode
	var ch := ""
	if code >= KEY_0 and code <= KEY_9:
		ch = str(code - KEY_0)
	elif code >= KEY_KP_0 and code <= KEY_KP_9:
		ch = str(code - KEY_KP_0)
	elif code == KEY_MINUS or code == KEY_KP_SUBTRACT:
		ch = "-"
	elif code == KEY_PERIOD or code == KEY_KP_PERIOD:
		ch = "."
	if code == KEY_BACKSPACE:
		typed_answer = typed_answer.substr(0, maxi(0, typed_answer.length() - 1))
	elif code == KEY_ENTER or code == KEY_KP_ENTER:
		var exact := _choices_matching(typed_answer, true)
		typed_answer = ""
		if exact.size() == 1:
			_on_answer(exact[0])
	elif ch != "":
		typed_answer += ch
		if _choices_matching(typed_answer, false).is_empty():
			typed_answer = ch
		var fits := _choices_matching(typed_answer, false)
		if fits.size() == 1 and str(engine.choices[fits[0]]) == typed_answer:
			typed_answer = ""
			_on_answer(fits[0])
	else:
		return
	get_viewport().set_input_as_handled()

func _choices_matching(prefix: String, exact: bool) -> Array:
	var out := []
	if prefix == "":
		return out
	for i in engine.choices.size():
		var t := str(engine.choices[i])
		if (t == prefix) if exact else t.begins_with(prefix):
			out.append(i)
	return out

func _on_answer(index: int) -> void:
	if not running:
		return
	var ok: bool = engine.submit(index)
	_sfx("letter_right" if ok else "letter_wrong")
	_flash_answer(index, ok)
	var run: int = int(engine.streak) if "streak" in engine else 0
	streak_label.text = ("🔥 x%d" % run) if (ok and run >= 3) else " "
	feedback_label.text = tr("✔") if ok else tr("✖ −3 s")
	feedback_label.add_theme_color_override("font_color", Color(0.5, 1, 0.6) if ok else Color(1, 0.4, 0.4))
	feedback_label.modulate.a = 1.0
	create_tween().tween_property(feedback_label, "modulate:a", 0.0, 0.6)
	if engine.is_over():
		_finish()
	else:
		_render()
		_pop_question()

func _finish() -> void:
	if not running:
		return
	running = false
	play_box.visible = false
	end_box.visible = true
	var text := tr("Score: %d") % engine.score + "\n" + tr("Best streak: %d") % engine.best_streak
	if info:
		info.add("Games played")
		info.high("Best streak", engine.best_streak)
		var record: bool = info.high("Best score", engine.score) and engine.score > 0
		if record:
			text += "\n" + tr("New best!")
			info.celebrate("New best!")
		else:
			text += "\n" + tr("Best: %d") % int(info.get_stat("Best score", 0))
	end_label.text = text

func _sfx(sound: String) -> void:
	if LIB_SOUNDS.has(sound):
		SoundLib.play(self, LIB_SOUNDS[sound], -4.0)
		return
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

# ---------- Home screen (home_kit.gd) ----------

const TITLE_FOR_HOME := preload("res://scripts/games/quick_math/quick_math_help.gd").TITLE

func _build_home() -> void:
	home = HomeKit.new({
		"pause": "carousel", "pause_plain": true,  # STANDARDS §19f: pause menu as bare words, no boxes
		# Menu style (docs/MENU_STYLES.md): S6 Stone Slabs, own title font + colours.
		# Dec-2026 audit: S8 Marquee. Was S6 Stone Slabs: its logo sat under the Skull Mode badge, and
		# Rectangles (same category) uses Slabs too.
		# "landing": "slabs",
		"landing": "marquee",
		"landing_style": MenuStyles,
		"title_font": "res://games/quick_math/title.ttf",
		"title_colors": [Color("3ee0ff"), Color("ffe14a"), Color("ff5ac8"), Color("7dff6a")],
		"landing_colors": [Color("061a33"), Color("0f4a6e")],
		"menu_font": true,
		"retro": true,
		"help": preload("res://scripts/games/quick_math/quick_math_help.gd"),
		"info": info,
		"accent": HomeKit.CYAN,
		"subtitle": "As many sums as you can in 60 seconds.",
		"logo": _draw_home_logo,
		"modes": [{"text": "▶  Play", "sub": "60-second round", "action": _start_round}],
		"restart": _start_round,
		"helps": [{"text": "⏱ +10 seconds", "how": "Adds 10 seconds to the clock.", "action": _help_time}],
		"board_note": "Your best score in one round.",
	})
	add_child(home)

func _on_pause_home() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _draw_home_logo(c: Control) -> void:
	var h := minf(c.size.y, 170.0)
	var ctr := Vector2(c.size.x / 2.0, c.size.y / 2.0)
	HomeKit.glow_text(c, ctr + Vector2(0, -h * 0.15), "7 × 8", int(h * 0.32), HomeKit.CYAN)
	HomeKit.glow_text(c, ctr + Vector2(0, h * 0.25), "= 56", int(h * 0.26), HomeKit.LIME)

# ---------- helps (STANDARDS §17) ----------

## ⏱ help: ten more seconds on the clock.
func _help_time() -> bool:
	if not running or engine.is_over():
		return false
	engine.time_left += 10.0
	_sfx("powerup")
	return true
