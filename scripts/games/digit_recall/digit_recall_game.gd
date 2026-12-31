extends Control

## Digit Recall -- memorize a number, type it back, get one digit longer.
## Builds its whole UI in code.

## Landing menu style: S7 Diegetic Cinema (docs/MENU_STYLES.md).
const MenuStyles = preload("res://scripts/games/digit_recall/menu_styles.gd")
const DigitRecallEngine = preload("res://scripts/games/digit_recall/digit_recall_engine.gd")
const HomeKit = preload("res://scripts/games/digit_recall/home_kit.gd")
const SoundLib = preload("res://scripts/games/digit_recall/sound_lib.gd")
# Recorded sounds from the shared library (Dec-2026 audit); the rest stay on the Sfx autoload.
const LIB_SOUNDS := {"letter_wrong": "ui/wrong", "powerup": "reward/powerup", "tap": "ui/click", "win": "reward/accomplished"}
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
## How to Play + stats. Not preloaded: apps before v0.20 don't have it,
## and the game must still run there (without the ? button).
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"

const COLOR_KEY := Color(0.22, 0.26, 0.4)

enum Phase { IDLE, SHOW, ENTER, BETWEEN, OVER }

var info = null  # GameInfo; null on apps without it, so guard every use
var home  # HomeKit: Home screen + pause menu
var engine
var phase: int = Phase.IDLE
var phase_id: int = 0  # bumped on every change, so a stale timer is ignored

var start_box: Control
var play_box: Control
var end_box: Control
var level_label: Label
var lives_label: Label
var status_label: Label
var number_label: Label
var time_bar: ProgressBar
var keys: Array = []
var end_label: Label
var key_pad: GridContainer
var show_tween: Tween

func _ready() -> void:
	preload("res://scripts/games/digit_recall/digit_recall_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = DigitRecallEngine.new()
	_build_ui()
	_show_start()  # Home covers it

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
	title.text = tr("🔟 Digit Recall")
	title.add_theme_font_size_override("font_size", 28)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_bar.add_child(title)

	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	help_btn = Button.new()
	help_btn.custom_minimum_size = Vector2(76, 64)
	help_btn.add_theme_font_size_override("font_size", 22)
	_bare(help_btn, HomeKit.GOLD)
	help_btn.pressed.connect(func(): home.try_help(_help_life))
	top_bar.add_child(help_btn)

	_build_start(root)
	_build_play(root)
	_build_end(root)

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(preload("res://scripts/games/digit_recall/digit_recall_help.gd"))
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
	box.add_child(_label(tr("Memorize the number, then type it back. How long can you go?"), 30, Color(1, 1, 1), 440))
	var go := Button.new()
	go.text = tr("Start")
	go.custom_minimum_size = Vector2(300, 80)
	go.add_theme_font_size_override("font_size", 34)
	go.pressed.connect(_start_game)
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
	level_label = _label("", 30, Color(1, 0.84, 0.3))
	level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hud.add_child(level_label)
	lives_label = _label("", 30, Color(1, 0.4, 0.5))
	lives_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud.add_child(lives_label)

	status_label = _label("", 26, Color(1, 1, 1))
	box.add_child(status_label)

	time_bar = ProgressBar.new()
	time_bar.show_percentage = false
	time_bar.min_value = 0.0
	time_bar.max_value = 1.0
	time_bar.custom_minimum_size = Vector2(0, 14)
	box.add_child(time_bar)

	var n_center := CenterContainer.new()
	n_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(n_center)
	number_label = _label("", 72, Color(1, 1, 1), 640)
	n_center.add_child(number_label)

	var pad := GridContainer.new()
	key_pad = pad
	pad.columns = 3
	pad.add_theme_constant_override("h_separation", 12)
	pad.add_theme_constant_override("v_separation", 12)
	box.add_child(pad)
	for label in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "⌫", "0", ""]:
		if label == "":
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(0, 96)
			pad.add_child(gap)
			continue
		var b := Button.new()
		b.text = label
		b.custom_minimum_size = Vector2(0, 96)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 40)
		b.set_meta("sfx", "")  # the game plays its own sounds
		_bare(b, Color.WHITE)   # §19f: bare digits
		if label == "⌫":
			b.pressed.connect(_on_backspace)
		else:
			b.pressed.connect(_on_key.bind(int(label)))
		pad.add_child(b)
		keys.append(b)

func _build_end(root: VBoxContainer) -> void:
	end_box = CenterContainer.new()
	end_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(end_box)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 20)
	end_box.add_child(box)
	box.add_child(_label(tr("Game Over"), 44, Color(1, 0.84, 0.3)))
	end_label = _label("", 30, Color(1, 1, 1), 440)
	box.add_child(end_label)
	var again := Button.new()
	again.text = tr("Play Again")
	again.custom_minimum_size = Vector2(300, 72)
	again.add_theme_font_size_override("font_size", 30)
	again.pressed.connect(_start_game)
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

func _paint(button: Button, color: Color) -> void:
	var rim: Color = HomeKit.CYAN if color == COLOR_KEY else color
	var sb := HomeKit.neon_box(rim, "normal")
	sb.bg_color = Color(rim, 0.1)
	sb.set_corner_radius_all(14)
	var pressed := HomeKit.neon_box(rim, "pressed")
	pressed.set_corner_radius_all(14)
	button.add_theme_stylebox_override("normal", sb)
	button.add_theme_stylebox_override("hover", sb)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", sb)

func _show_start() -> void:
	phase = Phase.IDLE
	start_box.visible = true
	play_box.visible = false
	end_box.visible = false

func _start_game() -> void:
	engine.reset()
	_fresh_run()
	start_box.visible = false
	end_box.visible = false
	play_box.visible = true
	_begin_round()

## Shows the number, then hides it and waits for the player's entry.
func _begin_round() -> void:
	phase = Phase.SHOW
	phase_id += 1
	_update_hud()
	status_label.text = tr("Memorize the number…")
	number_label.add_theme_color_override("font_color", Color(1, 1, 1))
	number_label.text = _spaced(engine.digits)
	time_bar.value = 1.0
	time_bar.visible = true
	if show_tween:
		show_tween.kill()
	show_tween = create_tween()
	show_tween.tween_property(time_bar, "value", 0.0, engine.show_secs())
	show_tween.tween_callback(_after_wait.bind(phase_id, _begin_enter))

func _begin_enter() -> void:
	phase = Phase.ENTER
	phase_id += 1
	time_bar.visible = false
	status_label.text = tr("Type the number")
	_show_entry()

func _after_wait(id: int, then: Callable) -> void:
	if id == phase_id:
		then.call()

func _wait(secs: float, then: Callable) -> void:
	var id := phase_id
	var tw := create_tween()
	tw.tween_interval(secs)
	tw.tween_callback(_after_wait.bind(id, then))

## "4 8 1" -- digits spaced so long numbers wrap neatly.
func _spaced(list: Array) -> String:
	var parts: PackedStringArray = []
	for d in list:
		parts.append(str(d))
	return " ".join(parts)

## The typed digits, then an underscore for each one still to come.
func _show_entry() -> void:
	var parts: PackedStringArray = []
	for d in engine.entry:
		parts.append(str(d))
	for i in engine.length - engine.entry.size():
		parts.append("_")
	number_label.add_theme_color_override("font_color", Color(1, 0.84, 0.3))
	number_label.text = " ".join(parts)

func _update_hud() -> void:
	level_label.text = tr("%d digits") % engine.length
	lives_label.text = "♥".repeat(maxi(engine.lives, 0))

func _on_key(digit: int) -> void:
	if phase != Phase.ENTER:
		return
	var result: String = engine.press(digit)
	if result == "ignored":
		return
	_show_entry()
	match result:
		"typing":
			_sfx("tap")
		"clear":
			_sfx("win")
			phase = Phase.BETWEEN
			phase_id += 1
			number_label.add_theme_color_override("font_color", Color(0.5, 1, 0.6))
			status_label.text = tr("Correct!")
			_wait(1.0, _new_round)
		"miss":
			_sfx("letter_wrong")
			_reveal()
			phase = Phase.BETWEEN
			phase_id += 1
			status_label.text = tr("Not quite. The number was:")
			_update_hud()
			_wait(2.2, _new_round)
		"over":
			_sfx("letter_wrong")
			_reveal()
			phase = Phase.BETWEEN
			phase_id += 1
			status_label.text = tr("Not quite. The number was:")
			_update_hud()
			_wait(2.2, _finish)

## A keyboard works too: digits / numpad type, Backspace erases.
func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo or get_tree().paused or phase != Phase.ENTER:
		return
	var code := k.physical_keycode
	if code >= KEY_0 and code <= KEY_9:
		_on_key(code - KEY_0)
	elif code >= KEY_KP_0 and code <= KEY_KP_9:
		_on_key(code - KEY_KP_0)
	elif code == KEY_BACKSPACE or code == KEY_DELETE:
		_on_backspace()
	else:
		return
	get_viewport().set_input_as_handled()

func _on_backspace() -> void:
	if phase == Phase.ENTER:
		engine.backspace()
		_show_entry()

func _reveal() -> void:
	number_label.add_theme_color_override("font_color", Color(1, 0.5, 0.5))
	number_label.text = _spaced(engine.digits)

## A fresh number: one digit longer after a clear, the same length after a miss.
func _new_round() -> void:
	engine.start_round()
	_begin_round()

func _finish() -> void:
	phase = Phase.OVER
	phase_id += 1
	play_box.visible = false
	end_box.visible = true
	SaveUtil.delete(SAVE_PATH)
	var text := tr("Longest number: %d digits") % engine.best_length
	if info:
		info.add("Games played")
		var record: bool = info.high("Best score", int(clean.get("score", engine.best_length))) and engine.best_length > 0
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

const TITLE_FOR_HOME := preload("res://scripts/games/digit_recall/digit_recall_help.gd").TITLE

func _build_home() -> void:
	home = HomeKit.new({
		# Menu style (docs/MENU_STYLES.md): S7 Diegetic Cinema; colours complementary cyan/coral.
		"landing": "cinema",
		"landing_style": MenuStyles,
		"title_font": "res://games/digit_recall/title.ttf",
		"title_colors": [Color("29e6c8"), Color("ff5a5f")],
		"landing_colors": [Color("040a12"), Color("0c1a2a")],
		"menu_color": Color("29e6c8"),
		"retro": true,
		"records": true,
		"pause": "carousel",
		"pause_plain": true,   # §19f: bare words
		"options": _look_options,
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"daily_helps": true,   # one help (money model, owner 2026-12-23)
		"help": preload("res://scripts/games/digit_recall/digit_recall_help.gd"),
		"info": info,
		"play_look": "pixel", "play_color": Color("ff5a5f"),  # STANDARDS §9.8a
		"accent": HomeKit.CYAN,
		"subtitle": "Remember the number, then type it back. It grows every round.",
		"logo": _draw_home_logo,
		"modes": [{"text": "▶  Play", "sub": "Three misses and you're out", "action": _start_game}],
		"restart": _start_game,
		"helps": [{"text": "❤ Extra life", "how": "Gives you one more life in this game.", "action": _help_life}],
		"board_note": "Your best score.",
	})
	add_child(home)
	home.track_help_button(help_btn, "❤ Extra life")
	resized.connect(_fit)
	_fit.call_deferred()

func _on_pause_home() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

func _draw_home_logo(c: Control) -> void:
	var h := minf(c.size.y, 170.0)
	var ctr := Vector2(c.size.x / 2.0, c.size.y / 2.0)
	HomeKit.glow_text(c, ctr + Vector2(0, -h * 0.18), "3 1 4 1 5", int(h * 0.3), HomeKit.CYAN)
	HomeKit.glow_text(c, ctr + Vector2(0, h * 0.22), "3 1 4 _ _", int(h * 0.24), HomeKit.LIME)

# ---------- helps (STANDARDS §17) ----------

## ❤ help: one more life.
func _help_life() -> bool:
	if phase == Phase.IDLE or phase == Phase.OVER:
		return false
	_mark_help()
	engine.lives += 1
	_update_hud()
	_sfx("powerup")
	return true

# ---------- save, help, look and layout (2026-12-25) ----------

const SaveUtil = preload("res://scripts/common/save_util.gd")
const VOODOO_PATH := "res://scripts/common/voodoo.gd"   # loaded, never preloaded (apps before v0.21)
const SAVE_PATH := "user://digit_recall_save.json"
const LOOK_PATH := "user://digit_recall_look.json"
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
		clean = {"score": engine.best_length}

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
		_start_game()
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
	return tr("%d digits") % int(e.length) if e is Dictionary else ""

func _extra() -> Dictionary:
	return {"asked": phase == Phase.ENTER}

## Left while answering: the same one again, straight to the answer. Left while it was still
## showing: a new one of the same size.
func _resume_run(x: Dictionary) -> void:
	if engine.lives <= 0:
		_finish()
	elif bool(x.get("asked", false)):
		_begin_round()
		show_tween.kill()
		_begin_enter()
	else:
		_new_round()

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
	number_label.custom_minimum_size.x = room
	number_label.add_theme_font_size_override("font_size", 50 if low else 72)
	key_pad.columns = 6 if low else 3
	for b in key_pad.get_children():
		b.custom_minimum_size.y = 72 if low else 96

# ---------- box-count hooks (tools/box_steps.json) ----------

func review_play() -> void:
	home.play_now(_start_game)

func review_over() -> void:
	_finish()
