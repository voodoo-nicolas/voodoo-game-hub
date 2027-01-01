extends Control

## Trivia -- pick a topic, answer ten questions. Builds its whole UI in code.

## Landing menu style: S6 Stone Slabs (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/trivia/menu_styles.gd")
const TriviaEngine = preload("res://scripts/games/trivia/trivia_engine.gd")
const HomeKit = preload("res://scripts/games/trivia/home_kit.gd")
const SoundLib = preload("res://scripts/games/trivia/sound_lib.gd")
# Recorded sounds from the shared library (Dec-2026 audit); the rest stay on the Sfx autoload.
const LIB_SOUNDS := {"letter_right": "reward/coin_short"}
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it,
## and the game must still run there (without the ? button).
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"

const COLOR_RIGHT := Color("7dff3a")
const COLOR_WRONG := Color("ff4f6a")
const COLOR_BUTTON := Color("29e6ff")

var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit: Home screen + pause menu
var engine
var answering: bool = false
var elapsed: float = 0.0
var topic: String = ""

var topic_box: Control
var play_box: Control
var end_box: Control
var count_label: Label
var score_label: Label
var time_bar: ProgressBar
var question_label: Label
var feedback_label: Label
var answer_buttons: Array = []
var topic_grid: GridContainer
var answer_grid: GridContainer
var end_label: Label

func _ready() -> void:
	preload("res://scripts/games/trivia/trivia_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = TriviaEngine.new()
	engine.load_bank()
	_build_ui()
	_show_topics()  # behind the Home screen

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
	title.text = tr("❓ Trivia")
	title.add_theme_font_size_override("font_size", 28)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_bar.add_child(title)

	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	help_btn = Button.new()
	help_btn.custom_minimum_size = Vector2(76, 64)
	help_btn.add_theme_font_size_override("font_size", 22)
	_bare(help_btn, HomeKit.GOLD)
	help_btn.pressed.connect(func(): home.try_help(_help_fifty))
	top_bar.add_child(help_btn)

	_build_topics(root)
	_build_play(root)
	_build_end(root)

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(preload("res://scripts/games/trivia/trivia_help.gd"))
	_build_home()
	if info:
		add_child(info)
	# Must stay the last child so its tab sits above any dialog.
	add_child(SettingsDrawer.new())

func _build_topics(root: VBoxContainer) -> void:
	topic_box = MarginContainer.new()
	topic_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	topic_box.add_theme_constant_override("margin_left", 16)
	topic_box.add_theme_constant_override("margin_right", 16)
	topic_box.add_theme_constant_override("margin_bottom", 24)
	root.add_child(topic_box)
	var center := CenterContainer.new()
	topic_box.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	center.add_child(box)
	box.add_child(_label(tr("Choose a topic"), 36, Color(1, 1, 1)))
	var grid := GridContainer.new()
	topic_grid = grid
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	box.add_child(grid)
	for t in engine.TOPICS:
		var b := Button.new()
		b.text = t.icon + "\n" + tr(t.name)
		b.custom_minimum_size = Vector2(300, 120)
		b.add_theme_font_size_override("font_size", 28)
		_bare(b, Color.WHITE)   # §19f: a picture and its name
		b.pressed.connect(_start_game.bind(t.id))
		grid.add_child(b)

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
	count_label = _label("", 28, Color(1, 0.84, 0.3))
	count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hud.add_child(count_label)
	score_label = _label("", 28, Color(0.5, 1, 0.6))
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud.add_child(score_label)

	time_bar = ProgressBar.new()
	time_bar.show_percentage = false
	time_bar.min_value = 0.0
	time_bar.max_value = TriviaEngine.TIME_LIMIT
	time_bar.custom_minimum_size = Vector2(0, 14)
	box.add_child(time_bar)

	var q_center := CenterContainer.new()
	q_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(q_center)
	var q_box := VBoxContainer.new()
	q_box.add_theme_constant_override("separation", 14)
	q_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	q_center.add_child(q_box)
	question_label = _label("", 38, Color(1, 1, 1), 640)
	q_box.add_child(question_label)
	feedback_label = _label(" ", 26, Color(1, 1, 1), 640)
	q_box.add_child(feedback_label)

	answer_grid = GridContainer.new()
	answer_grid.add_theme_constant_override("h_separation", 20)
	answer_grid.add_theme_constant_override("v_separation", 10)
	var list := answer_grid
	box.add_child(list)
	for i in 4:
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 92)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 28)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.set_meta("sfx", "")  # the game plays its own right / wrong sound
		b.pressed.connect(_on_answer.bind(i))
		list.add_child(b)
		answer_buttons.append(b)

func _build_end(root: VBoxContainer) -> void:
	end_box = CenterContainer.new()
	end_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(end_box)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 20)
	end_box.add_child(box)
	box.add_child(_label(tr("Quiz complete!"), 44, Color(1, 0.84, 0.3)))
	end_label = _label("", 30, Color(1, 1, 1), 440)
	box.add_child(end_label)
	var again := Button.new()
	again.text = tr("Play Again")
	again.custom_minimum_size = Vector2(300, 72)
	again.add_theme_font_size_override("font_size", 30)
	again.pressed.connect(func(): _start_game(topic))   # bound at build time it was always no topic: back to the list
	box.add_child(again)
	var other := Button.new()
	other.text = tr("Change topic")
	other.custom_minimum_size = Vector2(300, 64)
	other.add_theme_font_size_override("font_size", 26)
	_bare(other, Color.WHITE)
	other.pressed.connect(_show_topics)
	box.add_child(other)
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

func _paint(button: Button, color: Color) -> void:
	var sb := HomeKit.neon_box(color, "normal")
	sb.bg_color = Color(color, 0.12 if color == COLOR_BUTTON else 0.35)
	sb.set_corner_radius_all(14)
	for st in ["normal", "hover", "focus", "disabled"]:
		button.add_theme_stylebox_override(st, sb)
	button.add_theme_stylebox_override("pressed", HomeKit.neon_box(color, "pressed"))

func _show_topics() -> void:
	answering = false
	topic_box.visible = true
	play_box.visible = false
	end_box.visible = false

func _start_game(topic_id: String) -> void:
	topic = topic_id
	var spanish := TranslationServer.get_locale().begins_with("es")
	engine.start(topic, spanish)
	_fresh_run()
	topic_box.visible = false
	end_box.visible = false
	if engine.total() == 0:
		_show_topics()
		return
	play_box.visible = true
	_show_question()

func _show_question() -> void:
	var q: Dictionary = engine.current()
	question_label.text = q.text
	for i in 4:
		answer_buttons[i].text = q.choices[i]
		_bare(answer_buttons[i], Color.WHITE, true)   # §19f: words on a line, no boxes
		answer_buttons[i].disabled = false
		answer_buttons[i].modulate.a = 1.0
	count_label.text = tr("Question %d of %d") % [engine.index + 1, engine.total()]
	score_label.text = tr("Score: %d") % engine.score
	feedback_label.text = " "
	elapsed = 0.0
	time_bar.value = engine.TIME_LIMIT
	answering = true

func _process(delta: float) -> void:
	if not answering:
		return
	elapsed += delta
	time_bar.value = maxf(0.0, engine.TIME_LIMIT - elapsed)
	if elapsed >= engine.TIME_LIMIT:
		_resolve(-1)

func _on_answer(index: int) -> void:
	if answering:
		_resolve(index)

## Marks the answer, then moves on shortly.
func _resolve(choice: int) -> void:
	answering = false
	var correct: int = engine.current().correct
	var earned: int = engine.submit(choice, elapsed)
	var ok := choice == correct
	_sfx("letter_right" if ok else "letter_wrong")
	_paint(answer_buttons[correct], COLOR_RIGHT)
	if not ok and choice >= 0:
		_paint(answer_buttons[choice], COLOR_WRONG)
	if ok:
		feedback_label.text = tr("Correct! +%d") % earned
	elif choice < 0:
		feedback_label.text = tr("Time's up!")
	else:
		feedback_label.text = tr("Not quite.")
	feedback_label.add_theme_color_override("font_color", Color(0.5, 1, 0.6) if ok else Color(1, 0.55, 0.5))
	score_label.text = tr("Score: %d") % engine.score
	var tw := create_tween()
	tw.tween_interval(1.3 if ok else 2.0)
	tw.tween_callback(_next_of.bind(run_id))

func _next() -> void:
	engine.advance()
	if engine.is_done():
		_finish()
	else:
		_show_question()

func _finish() -> void:
	play_box.visible = false
	end_box.visible = true
	SaveUtil.delete(SAVE_PATH)
	var text := tr("Score: %d") % engine.score + "\n" + tr("Correct: %d of %d") % [engine.correct_count, engine.total()]
	if info:
		info.add("Games played")
		info.add("Correct answers", engine.correct_count)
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

const TITLE_FOR_HOME := preload("res://scripts/games/trivia/trivia_help.gd").TITLE

func _build_home() -> void:
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S6 Stone Slabs, own title font + colours.
		"landing": "slabs",
		"landing_style": MenuStyles,
		"title_font": "res://games/trivia/title.ttf",
		"title_colors": [Color("ff5ac8"), Color("ffe14a"), Color("4affc3"), Color("6a8bff")],
		"landing_colors": [Color("1a0636"), Color("3b0f6e")],
		"menu_font": true,
		"retro": true,
		"records": true,
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"options": _look_options,
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"daily_helps": true,   # one help (money model, owner 2026-12-23)
		"help": preload("res://scripts/games/trivia/trivia_help.gd"),
		"info": info,
		"play_look": "buzzer", "play_color": Color("ff4f6d"),  # STANDARDS §9.8a
		"accent": HomeKit.PURPLE,
		"subtitle": "Ten questions. Answer fast for more points.",
		"logo": _draw_home_logo,
		"modes": [{"text": "🧠  Play", "sub": "Pick a topic", "action": _show_topics}],
		"restart": _restart,
		"helps": [{"text": "✂ 50:50", "how": "Takes away two wrong answers.", "action": _help_fifty}],
		"board_note": "Your best score in one game.",
	})
	add_child(home)
	home.track_help_button(help_btn, "✂ 50:50")
	resized.connect(_fit)
	_fit.call_deferred()

func _restart() -> void:
	_fresh_run()
	_show_topics()

func _on_pause_home() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _draw_home_logo(c: Control) -> void:
	var h := minf(c.size.y, 170.0)
	var ctr := Vector2(c.size.x / 2.0, c.size.y / 2.0)
	HomeKit.glow_circle(c, ctr, h * 0.42, HomeKit.PURPLE, 3.0, 0.1)
	HomeKit.glow_text(c, ctr + Vector2(0, h * 0.03), "?", int(h * 0.6), HomeKit.GOLD)

# ---------- helps (STANDARDS §17) ----------

## ✂ help: takes away two wrong answers.
func _help_fifty() -> bool:
	if not answering:
		return false
	var wrong: Array = []
	for i in 4:
		if i != engine.current().correct and not answer_buttons[i].disabled:
			wrong.append(i)
	if wrong.size() < 2:
		return false
	wrong.shuffle()
	for i in wrong.slice(0, 2):
		answer_buttons[i].disabled = true
		answer_buttons[i].modulate.a = 0.25
	_mark_help()
	return true

# ---------- save, help, look and layout (2026-12-25) ----------

const SaveUtil = preload("res://scripts/common/save_util.gd")
const VOODOO_PATH := "res://scripts/common/voodoo.gd"   # loaded, never preloaded (apps before v0.21)
const SAVE_PATH := "user://trivia_save.json"
const LOOK_PATH := "user://trivia_look.json"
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
		_start_game("mixed")
		return
	run_id += 1
	for k in e:
		engine.set(k, e[k])
	helped = bool(d.get("helped", false))
	var c = str_to_var(str(d.get("clean", "{}")))
	clean = c if c is Dictionary else {}
	topic_box.visible = false
	end_box.visible = false
	play_box.visible = true
	_resume_run(d.get("x", {}))

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	var e = str_to_var(str(d.get("e", ""))) if d is Dictionary else null
	return tr("Question %d of %d") % [int(e.index) + 1, (e.questions as Array).size()] if e is Dictionary else ""

func _extra() -> Dictionary:
	var off: Array = []
	for i in 4:
		if answer_buttons[i].disabled:
			off.append(i)
	return {"el": elapsed, "next": not answering, "off": off, "topic": topic}

func _resume_run(x: Dictionary) -> void:
	topic = str(x.get("topic", "mixed"))
	if bool(x.get("next", false)):   # left just after an answer: that one is done
		_next()
		return
	_show_question()
	elapsed = float(x.get("el", 0.0))
	for i in x.get("off", []):
		answer_buttons[int(i)].disabled = true
		answer_buttons[int(i)].modulate.a = 0.25

func _next_of(id: int) -> void:
	if id == run_id and play_box.visible:
		_next()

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
	question_label.custom_minimum_size.x = room
	feedback_label.custom_minimum_size.x = room
	question_label.add_theme_font_size_override("font_size", 28 if low else 38)
	answer_grid.columns = 2 if is_wide else 1
	for b in answer_buttons:
		b.custom_minimum_size.y = 72 if low else 92
		b.add_theme_font_size_override("font_size", 24 if low else 28)
	topic_grid.columns = 4 if is_wide else 2
	for b in topic_grid.get_children():
		b.custom_minimum_size = Vector2(minf(300.0, (s.x - 60.0) / topic_grid.columns), 100 if low else 120)

# ---------- box-count hooks (tools/box_steps.json) ----------

func review_play() -> void:
	home.play_now(_start_game.bind("mixed"))

func review_topics() -> void:
	home.play_now(_show_topics)

func review_over() -> void:
	_finish()
