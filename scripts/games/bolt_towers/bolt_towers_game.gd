extends Control

## Bolt Towers -- a round table full of tall bolts, every bolt a stack of coloured nuts. Tap a bolt, tap
## another: the top nuts screw off one and onto the other, five at a time. A bolt filled with one colour
## disappears; two small bolts in front hold a group each. No timer, free undo.
## Rules + hint solver: bolt_towers_engine.gd. 3D view: bolt_towers_world.gd (in a SubViewport).
## Levels: games/bolt_towers/levels.json (tools/bolt_towers_bake.mjs), then Endless.
##
## Menus: carousel standard (bolt_towers_carousel.gd, games/bolt_towers/MENU_MAP.md).
## Money model (2026-12-23): Free game. One help, 💡 Hint (kit counter). A level cleared with a hint opens the
## next one but earns no stars, for free players and subscribers alike (stars are the ranked number).
## Subscribers may choose how the nuts look (FINISHES).

## Recorded sounds from the shared library (metal on metal); UI and win stay synth.
const SoundLib = preload("res://scripts/games/bolt_towers/sound_lib.gd")
const Carousel = preload("res://scripts/games/bolt_towers/bolt_towers_carousel.gd")
const E = preload("res://scripts/games/bolt_towers/bolt_towers_engine.gd")
const World = preload("res://scripts/games/bolt_towers/bolt_towers_world.gd")
const HELP = preload("res://scripts/games/bolt_towers/bolt_towers_help.gd")
const HomeKit = preload("res://scripts/games/bolt_towers/home_kit.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const UI = preload("res://scripts/common/ui.gd")
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const I18N_PATH := "res://scripts/games/bolt_towers/bolt_towers_i18n.gd"
const CLOUD_SAVE := "res://scripts/common/cloud_save.gd"  # STANDARDS §18; APK-side, load() guarded
const LEVELS_PATH := "res://games/bolt_towers/levels.json"
const SAVE_PATH := "user://bolt_towers_save.json"
const PROGRESS_PATH := "user://bolt_towers_progress.json"
const PREFS_PATH := "user://bolt_towers_prefs.json"
const ENDLESS_FROM := 350          # Endless re-deals baked levels from here on

const FINISHES := ["Painted", "Brushed", "Candy"]

var info = null
var home
var cloud: Node = null
var engine: E
var world: World
var view: SubViewport
var backdrop: Control
var title_label: Label
var sub_label: Label
var feedback_label: Label
var undo_btn: Button
var hint_btn: Button
var bottom_margin: MarginContainer
var end_dialog: ColorRect
var stuck_dialog: ColorRect
var feedback_timer: Timer
var my_buttons: Array = []

var skin := "classic"
var marks_on := false   # colour-blind shapes on the nuts: off unless the player asks for them
var finish := 0
var mode := "levels"               # levels | endless
var level := 1
var hinted := false                # a hint was used in this try
var playing := false
var progress: Dictionary = {}
var _baked: Array = []
var _solving := false              # 💡 is thinking (a few steps a frame)
var _back := 0                     # moves 💡 has gone back so far to find a position with an answer
var _hint_way: Array = []          # the answer it found from here
var _closing := 0                  # 1 = level cleared, 2 = no moves left: the card waits for the last nuts

func _ready() -> void:
	if ResourceLoader.exists(I18N_PATH):
		load(I18N_PATH).install(self)
	Orientation.lock_portrait()
	engine = E.new()
	_load_progress()
	_load_prefs()
	if ResourceLoader.exists(CLOUD_SAVE):
		cloud = load(CLOUD_SAVE).new()
		cloud.setup("bolt_towers", PROGRESS_PATH, _progress_score, _load_progress)
		add_child(cloud)
	_build_ui()
	var m = get_node_or_null("/root/Music")
	if m:
		m.play("calm", self, 1, 2.0)

## MSAA loses the Vulkan device on older Adreno drivers (see arrow_cube_game.gd, Galaxy A52, 2026-12-13).
static func msaa() -> int:
	var gpu := RenderingServer.get_video_adapter_name()
	return Viewport.MSAA_DISABLED if ("Adreno" in gpu and gpu.to_int() < 700) else Viewport.MSAA_2X

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()

	backdrop = Control.new()
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.draw.connect(_draw_backdrop)
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var vc := SubViewportContainer.new()
	vc.stretch = true
	vc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vc)
	vc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view = SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = msaa()
	vc.add_child(view)
	world = World.new()
	world.vp = view
	view.add_child(world)
	world.tapped.connect(_on_bolt)
	world.landed.connect(_on_landed)
	view.size_changed.connect(_fit)

	var touch := Control.new()
	touch.mouse_filter = Control.MOUSE_FILTER_STOP
	touch.gui_input.connect(world.handle_input)
	add_child(touch)
	touch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var top := MarginContainer.new()
	top.add_theme_constant_override("margin_top", 20)
	top.add_theme_constant_override("margin_left", 16)
	top.add_theme_constant_override("margin_right", 16)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	var bar := HBoxContainer.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(bar)
	var pause_btn := _button("", _on_pause)
	pause_btn.draw.connect(_draw_pause.bind(pause_btn))
	pause_btn.custom_minimum_size = Vector2(96, 80)
	bar.add_child(pause_btn)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 0)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(mid)
	title_label = _label(38)
	title_label.clip_text = true
	mid.add_child(title_label)
	sub_label = _label(25)
	sub_label.clip_text = true
	mid.add_child(sub_label)
	var gap := Control.new()           # as wide as the pause button, so the title sits in the middle
	gap.custom_minimum_size = Vector2(96, 0)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(gap)

	feedback_label = _label(25)
	feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var fm := MarginContainer.new()
	fm.add_theme_constant_override("margin_left", 28)
	fm.add_theme_constant_override("margin_right", 28)
	fm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fm.add_child(feedback_label)
	root.add_child(fm)

	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(space)

	bottom_margin = MarginContainer.new()
	bottom_margin.add_theme_constant_override("margin_bottom", 26)
	bottom_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bottom_margin)
	var actions := HBoxContainer.new()
	actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_margin.add_child(actions)
	undo_btn = _button(tr("↶ Undo"), _on_undo)
	undo_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(undo_btn)
	hint_btn = _button(tr("💡 Hint"), _on_hint)
	hint_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(hint_btn)

	feedback_timer = Timer.new()
	feedback_timer.one_shot = true
	feedback_timer.timeout.connect(_clear_feedback)
	add_child(feedback_timer)

	end_dialog = UI.build_dialog(tr("Cleared!"), [
		{"text": tr("Next level"), "action": _next_level},
		{"text": tr("↺ Play again"), "action": _restart},
		{"text": tr("🏠 Home"), "action": _go_home},
	], true)
	stuck_dialog = UI.build_dialog(tr("No moves left"), [
		{"text": tr("↶ Undo"), "action": _on_undo},
		{"text": tr("↺ Start over"), "action": _restart},
		{"text": tr("🏠 Home"), "action": _go_home},
	], true)
	for d in [end_dialog, stuck_dialog]:
		d.color = Color(0, 0, 0, 0.5)
		add_child(d)
		_bare_dialog(d)

	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	home = HomeKit.new({
		"landing": "carousel",
		"landing_style": Carousel,
		"card_look": Callable(Carousel, "card_look"),
		"pause_look": Callable(Carousel, "pause_look"),
		"thread": Callable(Carousel, "thread"),
		"records": true,
		"pause": "carousel",
		"pause_plain": true,  # STANDARDS §19f: bare words
		"title_colors": [Color("fff3d6"), Color("ffb52e"), Color("ff7a1a")],
		"landing_colors": [Color("0b2630"), Color("174a57")],
		"menu_color": Carousel.ACCENT,
		"help": HELP,
		"info": info,
		"play_look": "hazard", "play_color": Color("ffb02e"),  # STANDARDS §9.8a
		"accent": Carousel.ACCENT,
		"no_rotate": true,
		"modes": [
			{"text": "▶ Levels", "color": HomeKit.CYAN, "action": _start_levels},
		],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _restart,
		"daily_helps": true,
		"helps": [
			{"text": "💡 Hint", "how": "Makes the next good move glow. If there is no way on, it first goes back to where there was one. A level finished with a hint earns no stars.", "action": _hint_now},
		],
		"board": "Total stars",
		"board_note": "Stars of all levels together. A level finished with a hint earns none.",
		"options": _add_options,
	})
	add_child(home)
	home.track_help_button(hint_btn, "💡 Hint")
	if info:
		add_child(info)
	resized.connect(_fit)
	_set_skin(skin)
	world.set_marks(marks_on)
	world.set_finish(finish_worn())
	_fit()

## HUD rows stay free of the table, whichever way the window is shaped.
func _fit() -> void:
	if view == null or size.x < 8.0:
		return
	var side := maxf(8.0, (size.x - 620.0) * 0.5)
	bottom_margin.add_theme_constant_override("margin_left", int(side))
	bottom_margin.add_theme_constant_override("margin_right", int(side))
	var t := (178.0 if size.x < 600.0 else 150.0) / size.y   # large text: tips take two lines
	var b := 130.0 / size.y
	world.area = Rect2(0.03, t, 0.94, 1.0 - t - b)
	world.set_view_size(Vector2(view.size))

func _label(fs: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", fs)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("outline_size", 8)
	return l

## A bare button (STANDARDS §19f): its text, no box.
func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(96, 88)
	b.add_theme_font_size_override("font_size", 32)
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	b.add_theme_constant_override("outline_size", 8)
	b.pressed.connect(action)
	my_buttons.append(b)
	return b

## On a result card only the main action (the first button) keeps its box; the others, and the "See board"
## button the app adds a moment later, are bare words.
func _bare_dialog(dialog: Control) -> void:
	var box: Node = dialog.get_child(0).get_child(0).get_child(0)  # overlay > centre > panel > box
	_bare_dialog_buttons(box)
	box.child_entered_tree.connect(_on_dialog_child.bind(box))

func _on_dialog_child(_c: Node, box: Node) -> void:
	_bare_dialog_buttons.call_deferred(box)

func _bare_dialog_buttons(box: Node) -> void:
	if not is_instance_valid(box):
		return
	var first := true
	for c in box.get_children():
		if c is Button:
			if not first and not c.has_meta("bt_bare"):
				c.set_meta("bt_bare", true)
				HomeKit.bare_button(c, Color(0.95, 0.9, 0.8))
			first = false

func _on_pause() -> void:
	home.pause()

func _go_home() -> void:
	home.go_home()

# ---------- looks ----------

func _set_skin(which: String) -> void:
	skin = "voodoo" if which == "voodoo" else "classic"
	world.set_skin(skin)
	backdrop.queue_redraw()
	var ink := Color("fff6e4") if skin == "classic" else Color("e9d9ff")
	title_label.add_theme_color_override("font_color", ink)
	sub_label.add_theme_color_override("font_color", Color(ink, 0.85))
	feedback_label.add_theme_color_override("font_color", Color("ffd98a") if skin == "classic" else Color("9dffb0"))
	for b in my_buttons:
		for fc in ["font_color", "font_focus_color"]:
			b.add_theme_color_override(fc, ink)
		for fc in ["font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(fc, Carousel.ACCENT if skin == "classic" else Color("39ff14"))
		b.add_theme_color_override("font_disabled_color", Color(ink, 0.35))

## The workshop wall behind the table: one soft light, no picture.
func _draw_backdrop() -> void:
	var s := backdrop.size
	var up := Color("0b2630") if skin == "classic" else Color("06030d")
	var mid := Color("1d5a68") if skin == "classic" else Color("1c0b38")
	var low := Color("0c222b") if skin == "classic" else Color("07040f")
	var y := s.y * 0.46
	backdrop.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), Vector2(s.x, y), Vector2(0, y)]), PackedColorArray([up, up, mid, mid]))
	backdrop.draw_polygon(PackedVector2Array([Vector2(0, y), Vector2(s.x, y), s, Vector2(0, s.y)]), PackedColorArray([mid, mid, low, low]))

func _draw_pause(b: Button) -> void:
	var c := b.size * 0.5
	for dx in [-11.0, 5.0]:
		b.draw_rect(Rect2(c.x + dx - 2.0, c.y - 17.0, 10.0, 34.0), Color(0, 0, 0, 0.6))
		b.draw_rect(Rect2(c.x + dx, c.y - 15.0, 6.0, 30.0), Color.WHITE)

## The finish on screen: a subscriber's own choice, paint for everyone else.
func finish_worn() -> int:
	return finish if HomeKit.full_access() else 0

func _add_options(body: VBoxContainer) -> void:
	body.add_child(home.section("Color-blind shapes"))
	body.add_child(home.choice_row(["Off", "On"], 1 if marks_on else 0, _pick_marks))
	if not HomeKit.full_access() and not HomeKit.can_offer():
		return
	body.add_child(home.section("Nut finish"))
	var names: Array = []
	for i in FINISHES.size():
		names.append(FINISHES[i])
	var row: HBoxContainer = home.choice_row(names, finish_worn(), _pick_finish)
	row.name = "finish_row"
	body.add_child(row)
	if not HomeKit.full_access():
		body.add_child(HomeKit.label(tr("★ Subscribers choose the finish."), 21, Color(0.75, 0.8, 0.9), true))

func _pick_marks(i: int) -> void:
	marks_on = i == 1
	world.set_marks(marks_on)
	_save_prefs()

func _pick_finish(i: int) -> void:
	if i > 0 and not HomeKit.full_access():
		var row := home.find_child("finish_row", true, false) as HBoxContainer
		if row:
			row.get_child(0).button_pressed = true
		home.open_offer()
		return
	finish = i
	world.set_finish(finish_worn())
	_save_prefs()

func _load_prefs() -> void:
	var d = SaveUtil.read(PREFS_PATH)
	if d is Dictionary:
		marks_on = bool(d.get("shapes", false))   # was "marks" (on by default) until 2026-12-25
		finish = clampi(int(d.get("finish", 0)), 0, FINISHES.size() - 1)

func _save_prefs() -> void:
	SaveUtil.write(PREFS_PATH, {"shapes": marks_on, "finish": finish})

# ---------- levels ----------

func _levels() -> Array:
	if _baked.is_empty() and FileAccess.file_exists(LEVELS_PATH):
		var d = JSON.parse_string(FileAccess.get_file_as_string(LEVELS_PATH))
		if d is Dictionary and d.get("levels") is Array:
			_baked = d.levels
	return _baked

func level_open(n: int) -> bool:
	return n <= int(progress.next) or progress.stars.has(str(n))

func stars_of(n: int) -> int:
	return int(progress.stars.get(str(n), 0))

func _endless_open() -> bool:
	return progress.stars.has(str(E.LEVEL_COUNT))

func next_text() -> String:
	return _name_of(E.LEVEL_COUNT + int(progress.endless) + 1 if _endless_open() else int(progress.next))

func _name_of(n: int) -> String:
	return tr("Endless %d") % (n - E.LEVEL_COUNT) if n > E.LEVEL_COUNT else tr("Level %d") % n

func _start_levels() -> void:
	_start_level(E.LEVEL_COUNT + int(progress.endless) + 1 if _endless_open() else clampi(int(progress.next), 1, E.LEVEL_COUNT))

func _pick_level(n: int) -> void:
	home.play_now(_start_level.bind(n))

func _start_level(n: int) -> void:
	level = n
	mode = "endless" if n > E.LEVEL_COUNT else "levels"
	var all := _levels()
	var d: Dictionary = E.endless_dict(n - E.LEVEL_COUNT, all.slice(ENDLESS_FROM)) if mode == "endless" else all[n - 1]
	engine.load_dict(d)
	engine.level_no = n
	hinted = false
	if info and info.has_method("level_start"):
		info.level_start(n)
	_begin_play()
	_intro()

## One line where something is new; the first level's stays until the first move.
func _intro() -> void:
	_clear_feedback()
	if level == 1:
		_feedback(tr("Tap a bolt, then tap where its top nuts go."), 0.0)
	elif level == 2:
		_feedback(tr("The two small bolts in front hold any colour for a while."), 0.0)
	elif level == 4:
		_feedback(tr("Drag to turn the table."), 5.0)
	elif not progress.get("seen_hidden", false) and _has_hidden():
		progress["seen_hidden"] = true
		_save_progress()
		_feedback(tr("Grey nuts show their colour at the top."), 7.0)

func _has_hidden() -> bool:
	for h in engine.hidden:
		if "1" in h:
			return true
	return false

func _begin_play() -> void:
	playing = true
	_closing = 0
	_solving = false
	_hint_way = []
	end_dialog.visible = false
	stuck_dialog.visible = false
	world.interactive = true
	world.set_finish(finish_worn())
	world.show_level(engine)
	_fit()
	_update_hud()
	_save_game()

func _restart() -> void:
	if _closing == 2 and info and info.has_method("fail"):
		info.fail()   # §6b: a try that ran out of moves
	_start_level(level)

func _next_level() -> void:
	_start_level(level + 1)

func _update_hud() -> void:
	title_label.text = _name_of(level)
	var stars := engine.stars()
	if hinted:
		sub_label.text = tr("Moves %d") % engine.moves
	elif stars > 1:
		sub_label.text = "%s   %s %d" % [tr("Moves %d") % engine.moves, "★".repeat(stars), engine.star_moves(stars)]
	else:
		sub_label.text = "%s   ★" % (tr("Moves %d") % engine.moves)
	Carousel.Base.fit(sub_label, 25, maxf(120.0, size.x - 232.0))
	undo_btn.disabled = engine.history.is_empty()

# ---------- play ----------

func _on_bolt(i: int) -> void:
	if not playing or _solving:
		return
	var s := world.selected
	if s == i:
		world.deselect()
		_sound("rpg/metal_click", -8.0, 0.8)
	elif s >= 0 and engine.can_move(s, i) > 0:
		_move(s, i)
	elif engine.top_run(i) > 0:
		world.select(i)
		_sound("rpg/metal_click", -5.0)
		_buzz(10)
	elif s >= 0:
		world.deselect()

func _move(a: int, b: int) -> void:
	var r := engine.move(a, b)
	if r.is_empty():
		return
	world.play_move(a, b, r)
	_sound("rpg/metal_latch", -9.0, randf_range(0.95, 1.1))
	if _hint_way.size() > 1 and _hint_way[0] == [a, b]:
		_hint_way.pop_front()   # still on the hint's own path: the next hint is ready
	else:
		_hint_way = []
	if feedback_timer.is_stopped():
		_clear_feedback()
	if r.done and info:
		info.add("Bolts cleared")
	_update_hud()
	if engine.won():
		playing = false
		_closing = 1
		_record_win()
		return
	_save_game()
	if not engine.any_useful():
		_closing = 2

func _on_landed(done: bool) -> void:
	if done:
		_sound("impact/glass_medium", -6.0)
		_sfx("powerup")
		_buzz(40)
	else:
		_sound("impact/metal_light", -9.0, randf_range(0.92, 1.08))
		_buzz(12)

func _on_undo() -> void:
	if _closing == 1 or _solving or not engine.undo():
		return
	_closing = 0
	_hint_way = []
	stuck_dialog.visible = false
	playing = true
	world.play_undo()
	_sfx("back")
	_clear_feedback()
	_update_hud()
	_save_game()

func _process(_dt: float) -> void:
	if _solving:
		_think()
	if _closing > 0 and not world.busy():
		if _closing == 1 and not end_dialog.visible:
			_show_win()
		elif _closing == 2 and not stuck_dialog.visible and playing:
			playing = false
			stuck_dialog.get_meta("message_label").text = tr("Take back a few moves, or start the level over.")
			_sfx("draw")
			stuck_dialog.visible = true

# ---------- 💡 hint ----------

func _on_hint() -> void:
	if not playing or _solving or _closing > 0:
		return
	if HomeKit.helps_left(HELP.ID) <= 0 or not _hint_way.is_empty():
		home.try_help(_hint_now)   # none left: the kit says when the next one comes
		return
	_start_thinking()

func _start_thinking() -> void:
	_solving = true
	_back = 0
	world.deselect()
	_ask_solver([], [], engine.history.is_empty())
	_feedback(tr("Thinking..."), 0.0)

## A short look from a position in play; a full one from the start, which always has an answer.
func _ask_solver(bolts: Array, gone: Array, at_start: bool) -> void:
	if not at_start:
		engine.solver_start(bolts, gone, 1500)
	else:
		engine.solver_start(bolts, gone, 20000, engine.RUN if mode == "endless" else engine.RUN_BAKED)

## A few milliseconds a frame. No answer from here: the same question a few moves back, until there is one.
func _think(ask_kit: bool = true) -> void:
	var until := Time.get_ticks_usec() + 9000
	while Time.get_ticks_usec() < until:
		var r := engine.solver_step(4)
		if r == 0:
			continue
		if r < 0 and _back < engine.history.size():
			_back = mini(engine.history.size(), _back + maxi(1, _back / 2))
			var h: Array = engine.history[engine.history.size() - _back]
			_ask_solver(h[0], h[2], _back == engine.history.size())
			continue
		_solving = false
		_clear_feedback()
		if r > 0:
			_hint_way = engine.solution.duplicate()
			if ask_kit:
				home.try_help(_hint_now)
		else:
			_feedback(tr("No hint found here. Undo a few moves and ask again."), 5.0)
		return

## The kit's help action (hint button, pause menu). False = not used up.
func _hint_now() -> bool:
	if not playing or _closing > 0:
		return false
	if _hint_way.is_empty():        # from the pause menu: think here and now for a second, then on in play
		_start_thinking()
		var until := Time.get_ticks_msec() + 1000
		while _solving and Time.get_ticks_msec() < until:
			_think(false)
		if _solving:                 # not used up: _think asks the kit again when it has the answer
			return false
		if _hint_way.is_empty():
			_feedback(tr("No hint found here. Undo a few moves and ask again."), 5.0)
			return false
	if _back > 0:
		for k in _back:
			engine.undo()
		world.play_undo()
		_feedback(tr("That was a dead end: %d moves taken back.") % _back, 6.0)
		_back = 0
	hinted = true
	world.show_hint(_hint_way[0][0], _hint_way[0][1])
	_sfx("powerup")
	_update_hud()
	_save_game()
	return true

# ---------- end of level ----------

func _record_win() -> void:
	SaveUtil.delete(SAVE_PATH)
	var stars := 0 if hinted else engine.stars()
	if mode == "levels":
		progress.stars[str(level)] = maxi(stars_of(level), stars)
		progress.next = maxi(int(progress.next), mini(level + 1, E.LEVEL_COUNT))
	else:
		progress.endless = maxi(int(progress.endless), level - E.LEVEL_COUNT)
	_save_progress()

func _show_win() -> void:
	world.interactive = false
	var note := ""
	if hinted:
		note = tr("Finished with a hint: no stars this time.")
	else:
		note = "★".repeat(engine.stars()) + "☆".repeat(3 - engine.stars()) + "\n" + tr("Moves %d") % engine.moves
	end_dialog.get_meta("message_label").text = note
	end_dialog.visible = true
	if info:
		info.add("Wins")
		if mode == "levels":
			info.high("Levels cleared", progress.stars.size())
			info.high("Highest level", level)
			info.high("Total stars", _total_stars())
			info.high("3-star levels", _count_stars(3))
		else:
			info.high("Endless cleared", int(progress.endless))
		info.celebrate(tr("Cleared!"))

func _total_stars() -> int:
	var t := 0
	for k in progress.stars:
		t += int(progress.stars[k])
	return t

func _count_stars(at_least: int) -> int:
	var t := 0
	for k in progress.stars:
		if int(progress.stars[k]) >= at_least:
			t += 1
	return t

# ---------- feedback ----------

## `secs` 0 keeps the text until the next move.
func _feedback(text: String, secs: float = 3.0) -> void:
	feedback_label.text = text
	feedback_timer.stop()
	if secs > 0.0:
		feedback_timer.start(secs)

func _clear_feedback() -> void:
	feedback_timer.stop()
	feedback_label.text = ""

func _sound(id: String, db: float = 0.0, pitch: float = 1.0) -> void:
	SoundLib.play(self, id, db, "game", pitch)

func _sfx(sound: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(sound)

func _buzz(ms: int) -> void:
	var st = get_node_or_null("/root/Settings")
	if st and st.has_method("buzz"):
		st.buzz(ms)

# ---------- save / progress ----------

func _load_progress() -> void:
	var d = SaveUtil.read(PROGRESS_PATH)
	progress = d if d is Dictionary else {}
	if not progress.get("stars") is Dictionary:
		progress["stars"] = {}
	progress["next"] = clampi(int(progress.get("next", 1)), 1, E.LEVEL_COUNT)
	progress["endless"] = maxi(0, int(progress.get("endless", 0)))

func _save_progress() -> void:
	SaveUtil.write(PROGRESS_PATH, progress)
	if cloud:
		cloud.saved()
		cloud.report_completion(progress.stars.size(), E.LEVEL_COUNT)

## Cloud vs device (STANDARDS §18): the copy with more levels cleared (Endless too), then stars.
func _progress_score(d: Dictionary) -> int:
	var st = d.get("stars", {})
	var n := 0
	if st is Dictionary:
		for k in st:
			n += 4 + int(st[k])
	return n + int(d.get("endless", 0)) * 4

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

func _save_game() -> void:
	if engine == null or engine.plate == 0 or engine.won() or not (playing or _closing == 2):
		return
	var d := engine.to_save()
	d["mode"] = mode
	d["hinted"] = hinted
	SaveUtil.write(SAVE_PATH, d)

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	return _name_of(int(d.get("level", 1))) if d is Dictionary else ""

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary or not engine.from_save(d):
		SaveUtil.delete(SAVE_PATH)
		_start_levels()
		return
	level = engine.level_no
	mode = "endless" if level > E.LEVEL_COUNT else "levels"
	hinted = bool(d.get("hinted", false))
	if info and info.has_method("level_start"):
		info.level_start(level)
	_begin_play()
	_clear_feedback()
	if not engine.any_useful():
		_closing = 2

# ---------- review (tools/box_steps.json: `hub.py boxes bolt_towers` opens these screens) ----------

func review_first() -> void:
	home.play_now(_start_level.bind(1))

func review_play() -> void:
	home.play_now(_start_level.bind(60))

func review_big() -> void:
	home.play_now(_start_level.bind(_levels().size()))

## Nuts in hand and nuts in the air, the table a little turned.
func review_move() -> void:
	engine.solver_start()
	while engine.solver_step(50) == 0:
		pass
	for k in 2:
		var m: Array = engine.solution[k]
		_move(m[0], m[1])
	world.turn(0.3)

func review_select() -> void:
	engine.solver_start()
	while engine.solver_step(50) == 0:
		pass
	world.select(engine.solution[0][0])

func review_win() -> void:
	for i in engine.bolts.size():
		engine.bolts[i] = ""
		engine.hidden[i] = ""
		engine.gone[i] = i < engine.plate
	stuck_dialog.visible = false
	world.show_level(engine, false)
	playing = false
	_closing = 1
	_record_win()

func review_stuck() -> void:
	_closing = 2

func review_skull() -> void:
	_set_skin("voodoo")

func review_brushed() -> void:
	world.set_finish(1)

func review_candy() -> void:
	world.set_finish(2)

func review_text_large() -> void:
	get_tree().root.content_scale_factor = 1.4
