extends Control

## Turned (3D): everything drawn over the world. Quiet by rule: one gold line for what to do, a prompt on the thing
## itself, her thoughts at the bottom, film bars and big lettering when somebody speaks. Nothing shows before its
## moment (reveal). The world (turned2_world.gd) sets the values; keys, mouse, touch and gamepad all end up here.

const T = preload("res://scripts/games/turned2/turned2_tuning.gd")
const Text = preload("res://scripts/games/turned2/turned2_text.gd")
const Engine_ = preload("res://scripts/games/turned2/turned2_engine.gd")
const Journal = preload("res://scripts/games/turned2/turned2_journal.gd")

signal a_pressed
signal b_pressed
signal pause_pressed
signal menu_toggled(open: bool)
signal dialogue_option(index: int)
signal card_requested(id: String)
## Something she carries is used (the inventory in the notebook).
signal item_used(id: String)
## The camera is turned: how far, and with what ("mouse", "touch").
signal looked(rel: Vector2, how: String)
## The camera comes nearer (-) or goes further off (+); 0 = the next of its three distances.
signal zoomed(steps: float)

const GOLD := Color("d9a860")
const GOLD_DIM := Color("9c8258")
const SILVER := Color("c3ccd6")
const PAPER := Color("f1e8d6")
const THOUGHT := Color("d5dbe6")
const INK := Color(0.030, 0.026, 0.024)
const BLOOD := Color("b3292b")
const PAD_PARTS := {"dpad": "move", "a": "a", "b": "b", "run": "x", "menu": "info"}
const TITLE_FONT := "res://games/turned2/art/cinzel.ttf"

var engine: Engine_ = null
var world = null
var a_label := "":
	set(v):
		if v != a_label:
			a_label = v
			_dirty = true
var a_active := false
var prompt_at := Vector3.INF          # where the thing is that A would use (INF = no prompt in the picture)
var fade := 0.0
var fade_color := Color.BLACK        # (red for a moment, turned2_act2.gd)
var loading := 0.0
var throb := 0.0
var burn := 0.0
var closeup := 0.0
var clock_text := ""
var wanted := false                  # the constables look for her: it stands beside the clock
var clock_sun := 1.0
var clock_moon := 0.0
var menu_open := false
var capture_ok := false               # the game says so: a PC window that is being played
var pad: Control = null
var pad_on_pc := false                # "On-screen controls" in Options
var text_scale := 1.0

var _rv := {"dpad": 0.0, "a": 0.0, "b": 0.0, "run": 0.0, "bars": 0.0, "mission": 0.0, "menu": 0.0, "pause": 1.0}
var _rv_target := {"dpad": false, "a": false, "b": false, "run": false, "bars": false, "mission": false, "menu": false, "pause": true}
var _touch_seen := false
var _drags := {}                      # finger -> [where it went down, where it is, moved]
var _dirty := true
var _clock := 0.0
var _hp := 1.0
var _blood := 1.0
var _mission := ""
var _mission_h := 0.0                 # how much its second line takes
var _mission_t := 99.0                # seconds since the line changed
var _note_t := 0.0
var _had: Array = []                  # what she carried in the last picture, and what has come to it since
var _got := ""
var _got_t := 0.0
var _bag := Rect2()                   # where a finger opens the inventory
var _cap := {}                        # {"text", "kind", "who", "t", "len"}
var _banner := ""
var _banner_t := 0.0
var _banner_len := 1.0
var _place := ""
var _place_t := 99.0
var _cap_box := Rect2()          # where the line that is being said stands in this picture
var _dlg := {}                        # the line or question on screen (translated)
var _raw := {}
var _dlg_n := 0.0
var _dlg_k := 0.0                     # film bars 0..1
var _choice_rects: Array = []
var _black: ColorRect
var _art: Control                     # the drawing (only redrawn when something changed)
var _dial: Control                    # the compass (redrawn while the view turns)
var _beat := Vector2(0, 9.0)          # something ticks near her: how loud, and how long ago (turned2_errands.gd, the crate)
var _dial_now: Array = []             # what it showed last: the heading and where the goals lie
var _prompt: Control
var _journal: Control
var _title_font: Font
var _body_font: Font
var _told_font: Font                  # what happens and what she thinks leans; what somebody says stands upright (owner 2027-01-02)
var _plain := {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body_font = _make_body()
	_told_font = _make_body(true)
	_title_font = load(TITLE_FONT) if ResourceLoader.exists(TITLE_FONT) else _body_font
	_black = ColorRect.new()
	_black.color = Color(0, 0, 0, 1)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_black)
	_prompt = Control.new()
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.draw.connect(_draw_prompt)
	add_child(_prompt)
	_art = Control.new()
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_art.draw.connect(_draw_all)
	add_child(_art)
	_dial = Control.new()
	_dial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dial.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dial.draw.connect(_draw_compass)
	add_child(_dial)
	_journal = Journal.new()
	_journal.hud = self
	_journal.visible = false
	add_child(_journal)
	resized.connect(_touch_up)

## The device's own serif, so nothing has to be shipped; the app's font where there is none.
static func _make_body(leaning: bool = false) -> Font:
	if OS.has_feature("web"):
		if not leaning:
			return ThemeDB.fallback_font
		var v := FontVariation.new()                  # no slanted letters of its own: these are pushed over
		v.base_font = ThemeDB.fallback_font
		v.variation_transform = Transform2D(Vector2(1.0, 0.2), Vector2(0.0, 1.0), Vector2.ZERO)
		return v
	var f := SystemFont.new()
	f.font_italic = leaning
	f.font_names = PackedStringArray(["Georgia", "Noto Serif", "Palatino", "serif"])
	f.fallbacks = [ThemeDB.fallback_font]
	return f

func body_font() -> Font:
	return _body_font

func title_font() -> Font:
	return _title_font

func _exit_tree() -> void:
	release_inputs()
	if Input.mouse_mode in [Input.MOUSE_MODE_CAPTURED, Input.MOUSE_MODE_HIDDEN]:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _touch_up() -> void:
	_dirty = true

# ---------------------------------------------------------------- the shared Pad

func use_pad(p: Control) -> void:
	pad = p
	pad.set_map({
		"move": ["tn_left", "tn_right", "tn_up", "tn_down"],
		"a": ["tn_a"], "b": ["tn_b"], "pause": ["tn_pause"], "info": ["tn_menu"],
		"x": ["tn_run"], "lb": ["tn_run"], "ls": ["tn_run"],      # held: she runs (on a gamepad also LB, or the stick pressed in)
	})
	if "joy_map" in pad:
		pad.joy_map = {"y": "map"}           # (Y is hidden on the screen, and a hidden part takes nothing from a gamepad either)
	pad.set_state("info", {"icon": "menu"})
	for part in ["y", "aim"]:
		pad.set_hidden(part, true)           # (the free right half of the screen turns the camera)
	for n in PAD_PARTS:
		pad.set_hidden(PAD_PARTS[n], not _rv_target.get(n, false))
	pad.button_pressed.connect(_on_pad_button)
	# PLAY was pressed with the gamepad: it is one from the first moment, not only from the next button on
	var c := _pointer()
	if c != null and c.active() and pad.has_method("_set_joy"):
		pad._joy_dev = c._dev
		pad._set_joy(true)

## The app's gamepad pointer (scripts/common/gamepad_cursor.gd), which works its menus; null on an app without one.
func _pointer() -> Node:
	var s := get_node_or_null("/root/Settings")
	for c in s.get_children() if s != null else []:
		if c.has_method("active") and c.has_method("_gamepad_owned_elsewhere"):
			return c
	return null

func _on_pad_button(id: String) -> void:
	if menu_open and hands() == "gamepad" and not world._card_open():
		_journal.button(id)
		return
	match id:
		"a": a_pressed.emit()
		"b": b_pressed.emit()
		"pause":
			var c := _pointer()
			if c != null and "_back_down" in c:
				c._back_down = true          # (app 0.53.0: the pointer took a Start still held for its own "back" and closed the menu again)
			pause_pressed.emit()
		"info": toggle_menu()
		"y", "map": toggle_map()
		"rs": zoomed.emit(0.0)

const JOY_IDS := [[JOY_BUTTON_A, "a"], [JOY_BUTTON_B, "b"], [JOY_BUTTON_X, "x"], [JOY_BUTTON_Y, "map"], [JOY_BUTTON_START, "pause"],
	[JOY_BUTTON_BACK, "info"], [JOY_BUTTON_LEFT_SHOULDER, "lb"], [JOY_BUTTON_LEFT_STICK, "ls"], [JOY_BUTTON_RIGHT_STICK, "rs"]]

## Back from the pause menu: the button that closed it is still down, and must not also sneak, or pause again, in the game.
func swallow_held() -> void:
	if pad == null or not is_instance_valid(pad) or not pad.get("_joy_block") is Dictionary:
		return
	for q in JOY_IDS:
		if Input.is_joy_button_pressed(pad._joy_dev, q[0]):
			pad._joy_block[q[1]] = true

var _joy_ms := 0                      # when the gamepad last did something
var _mouse_way := 0.0

## Who puts the gamepad down and takes the keyboard or the mouse is followed at once, not only at the next click.
func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion and absf(event.axis_value) >= 0.2:
		_joy_ms = Time.get_ticks_msec()
		_mouse_way = 0.0
		return
	if hands() != "gamepad" or not pad.has_method("_set_joy") or event.has_meta("gamepad_cursor"):
		return
	var other := false
	if event is InputEventKey:
		other = event.pressed and not event.echo
	elif event is InputEventScreenTouch or event is InputEventMouseButton:
		other = event.pressed
	elif event is InputEventMouseMotion and not _touch_seen and Time.get_ticks_msec() - _joy_ms > 500:      # (hiding the arrow moves it too)
		_mouse_way += event.relative.length()
		other = _mouse_way > 40.0
	if other:
		_mouse_way = 0.0
		pad._set_joy(false)
		if menu_open or closeup > 0.4:
			pad.visible = false                # (the buttons of the screen lie under the notebook: this click is not for them)

## "keys", "touch" or "gamepad": how the player is playing now.
func hands() -> String:
	if pad != null and pad.has_method("gamepad_active") and pad.gamepad_active():
		return "gamepad"
	if _touch_seen or DisplayServer.is_touchscreen_available() and not OS.has_feature("pc"):
		return "touch"
	return "keys"

func on_keys() -> bool:
	return hands() == "keys"

func look_stick() -> Vector2:
	if menu_open:
		return Vector2.ZERO
	var v := right_stick()
	if v == Vector2.ZERO:                    # Q and R: nobody is stuck with one view because a mouse does not do what it should (owner 2027-01-01)
		v.x = Input.get_axis("tn_turn_l", "tn_turn_r") * 0.7
	return v

## How the view is turned, in the words of what the player holds.
func look_words() -> String:
	return {"keys": "To look around: move the mouse, or hold Q or R.", "gamepad": "To look around: the right stick."}.get(hands(), "To look around: drag a finger across the picture.")

func right_stick() -> Vector2:
	if hands() != "gamepad":
		return Vector2.ZERO
	var d: int = pad.get("_joy_dev") if pad.get("_joy_dev") != null else 0
	var v := Vector2(Input.get_joy_axis(d, JOY_AXIS_RIGHT_X), Input.get_joy_axis(d, JOY_AXIS_RIGHT_Y))
	var n := v.length()
	return Vector2.ZERO if n < 0.16 else v / n * pow((minf(n, 1.0) - 0.16) / 0.84, 1.6)

func mouse_look() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

# ---------------------------------------------------------------- what the world says

func reveal(n: String, _animate: bool = true) -> void:
	if _rv_target.get(n, false):
		return
	_rv_target[n] = true
	_dirty = true
	if n == "mission":
		_mission_t = 0.0
	if pad != null and PAD_PARTS.has(n):
		pad.reveal(PAD_PARTS[n])

func set_revealed(n: String, on: bool) -> void:
	_rv_target[n] = on
	_rv[n] = 1.0 if on else 0.0
	_dirty = true
	if pad != null and PAD_PARTS.has(n):
		pad.set_hidden(PAD_PARTS[n], not on)

func is_revealed(n: String) -> bool:
	return bool(_rv_target.get(n, false))

## A line at the bottom: her thought ("inner") or what somebody says in passing ("speech").
func say(text: String, kind: String = "inner", who: String = "", seconds: float = -1.0) -> float:
	var s := tr(text)
	var ln := seconds if seconds > 0.0 else maxf(T.f("text.min_seconds"), float(s.length()) * T.f("text.seconds_per_char"))
	_cap = {"text": s, "kind": kind, "who": tr(who) if who != "" else "", "t": 0.0, "len": ln}
	_dirty = true
	return ln

func clear_caption() -> void:
	_cap = {}
	_dirty = true

func caption_busy() -> bool:
	return not _cap.is_empty()

func caption_text() -> String:
	return str(_cap.get("text", ""))

func banner(text: String, seconds: float = 0.0) -> void:
	_banner = tr(text)
	_banner_len = seconds if seconds > 0.0 else T.f("ui.banner_s")
	_banner_t = _banner_len
	_dirty = true

func banner_active() -> bool:
	return _banner_t > 0.0

func note_added() -> void:
	_note_t = 3.6
	_dirty = true

## The name of the place, the first time she stands in it.
func place(id: String) -> void:
	var n: String = Text.PLACES.get(id, "")
	if n == "" or engine == null or engine.has_flag("seen:" + id):
		return
	engine.set_flag("seen:" + id)
	_place = tr(n)
	_place_t = 0.0

func show_dialogue(view: Dictionary) -> void:
	var fresh: bool = _dlg.is_empty() or _raw.get("text", "") != view.get("text", "") or _raw.get("options", []) != view.get("options", [])
	_raw = view
	_dlg = view.duplicate(true)
	_dlg["text"] = tr(str(view.get("text", "")))
	_dlg["speaker_name"] = tr(str(view.get("speaker_name", "")))
	_dlg["options"] = (view.get("options", []) as Array).map(func(o): return tr(str(o)))
	if fresh:
		_dlg_n = 0.0
	_dirty = true

func hide_dialogue() -> void:
	_dlg = {}
	_choice_rects = []
	_dirty = true

func dialogue_active() -> bool:
	return not _dlg.is_empty()

func choosing() -> bool:
	return str(_dlg.get("kind", "")) == "choice"

func dialogue_typed() -> bool:
	return _dlg.is_empty() or _dlg_n >= float(str(_dlg.get("text", "")).length())

func dialogue_skip() -> void:
	_dlg_n = 99999.0
	_dirty = true

func release_inputs() -> void:
	_drags.clear()
	if pad != null and is_instance_valid(pad):
		pad.release_all()
	for a in ["tn_left", "tn_right", "tn_up", "tn_down", "tn_run", "tn_turn_l", "tn_turn_r"]:
		if InputMap.has_action(a) and Input.is_action_pressed(a):
			Input.action_release(a)

# ---------------------------------------------------------------- the journal

func open_menu(tab: String = "journal") -> void:
	if menu_open or not _rv_target["menu"]:
		return
	menu_open = true
	release_inputs()
	_journal.open(tab)
	menu_toggled.emit(true)

func close_menu() -> void:
	if not menu_open:
		return
	menu_open = false
	_journal.close()
	menu_toggled.emit(false)

func toggle_menu() -> void:
	if menu_open:
		close_menu()
	else:
		open_menu()

## The map: opens the notebook at it, turns to it, or closes it again.
func toggle_map() -> void:
	if not _rv_target["menu"] or not _journal.has_map() or discard_input():
		return
	if not menu_open:
		open_menu("map")
	elif _journal.on_map():
		close_menu()
	else:
		_journal.show_page("map")

## The inventory (key I): opens the notebook at it, turns to it, or closes it again.
func toggle_items() -> void:
	if not _rv_target["menu"] or discard_input():
		return
	if not menu_open:
		open_menu("things")
	elif _journal.on_things():
		close_menu()
	else:
		_journal.show_page("things")

## How the inventory is opened, in the words of what the player holds.
func items_words() -> String:
	return {"keys": "To open the inventory: press I.", "gamepad": "To open the inventory: View, then RB."}.get(hands(), "To open the inventory: tap it, at the top right.")

func discard_input() -> bool:
	return world == null or world.kit_up or world._card_open() or world.mode == "ending"

# ---------------------------------------------------------------- hands

func _unhandled_input(event: InputEvent) -> void:
	if world == null or menu_open or world.kit_up:
		return
	if event is InputEventScreenTouch:
		_touch_seen = true
		if event.pressed:
			_drags[event.index] = [event.position, event.position, false]
		elif _drags.has(event.index):
			var d: Array = _drags[event.index]
			_drags.erase(event.index)
			if not d[2]:
				_tap(event.position)
	elif event is InputEventScreenDrag and _drags.has(event.index):
		var d2: Array = _drags[event.index]
		if d2[2] or event.position.distance_to(d2[0]) > 12.0:
			if d2[2] and _drags.size() == 2:             # two fingers: nearer and further
				var other: Vector2 = _drags[_drags.keys().filter(func(q): return q != event.index)[0]][1]
				zoomed.emit(((d2[1] as Vector2).distance_to(other) - event.position.distance_to(other)) * _per_px() / 45.0)
			elif d2[2]:
				looked.emit((event.position - d2[1]) * _per_px(), "touch")
			d2[2] = true
			d2[1] = event.position
	elif _touch_seen:
		return                                       # (a phone sends every touch as a mouse too)
	elif event is InputEventMouseMotion:
		if mouse_look():
			looked.emit(event.relative, "mouse")
		elif _drags.has(-1):
			var d3: Array = _drags[-1]
			if d3[2] or event.position.distance_to(d3[0]) > 8.0:
				if d3[2]:
					looked.emit((event.position - d3[1]) * _per_px(), "touch")
				d3[2] = true
				d3[1] = event.position
	elif event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if event.pressed:
			zoomed.emit(-1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if mouse_look():
				a_pressed.emit()
			else:
				_drags[-1] = [event.position, event.position, false]
		elif _drags.has(-1):
			var d4: Array = _drags[-1]
			_drags.erase(-1)
			if not d4[2]:
				_tap(event.position)

func _per_px() -> float:
	return 720.0 / maxf(size.y, 1.0)

## A press that did not move: the prompt, an answer, or simply "go on".
func _tap(p: Vector2) -> void:
	p = get_global_transform().affine_inverse() * p
	if not _dlg.is_empty():
		if str(_dlg.get("kind", "")) == "choice" and dialogue_typed():
			for i in _choice_rects.size():
				if (_choice_rects[i] as Rect2).has_point(p):
					dialogue_option.emit(i)
					return
			return
		a_pressed.emit()
	elif world.mode in ["prologue", "closeup", "ending", "gaze", "feed", "plate", "still"]:
		a_pressed.emit()
	elif _rv["mission"] > 0.5 and Rect2(size.x * 0.5 - _compass_w() * 0.5, _compass_y() - 30.0 * _k(), _compass_w(), 60.0 * _k()).has_point(p):
		toggle_map()
	elif _bag.size.x > 0.0 and _bag.has_point(p):
		toggle_items()
	elif _prompt.visible and Rect2(_prompt.position - Vector2(120, 44) * _k(), Vector2(240, 88) * _k()).has_point(p):
		a_pressed.emit()

func _tick_mouse() -> void:
	var to := Input.MOUSE_MODE_VISIBLE
	if capture_ok and world != null and not world.kit_up and get_window().has_focus():
		if hands() == "gamepad":
			to = Input.MOUSE_MODE_HIDDEN       # no arrow stands in the picture
		elif hands() == "keys" and world.wants_mouse():
			to = Input.MOUSE_MODE_CAPTURED
	if Input.mouse_mode != to and (to != Input.MOUSE_MODE_VISIBLE or Input.mouse_mode in [Input.MOUSE_MODE_CAPTURED, Input.MOUSE_MODE_HIDDEN]):
		Input.mouse_mode = to

# ---------------------------------------------------------------- the frame

func _process(dt: float) -> void:
	_clock += dt
	_read_text_size()
	_tick_mouse()
	var still := true
	for k in _rv:
		var to := 1.0 if _rv_target[k] else 0.0
		if _rv[k] != to:
			_rv[k] = move_toward(_rv[k], to, dt / maxf(T.f("ui.reveal_s"), 0.05))
			still = false
	if engine != null:
		if engine.mission != _mission:
			_mission = engine.mission
			_mission_t = 0.0
		if absf(engine.hp - _hp) > 0.05 or absf(engine.blood - _blood) > 0.05:
			_hp = lerpf(_hp, engine.hp, 1.0 - exp(-6.0 * dt))
			_blood = lerpf(_blood, engine.blood, 1.0 - exp(-4.0 * dt))
			still = false
	if engine != null and engine.items != _had:
		for id in engine.items:
			if not id in _had and _rv["menu"] > 0.0 and world != null and world.mode != "prologue":
				_got = tr(str(Text.ITEMS.get(id, {}).get("name", id)))
				_got_t = 7.0
		_had = engine.items.duplicate()
		still = false
	if _got_t > 0.0:
		_got_t -= dt
		still = false
	for q in [["_mission_t", 9.0], ["_place_t", 6.0]]:
		if get(q[0]) < q[1]:
			set(q[0], float(get(q[0])) + dt)
			still = false
	if _note_t > 0.0:
		_note_t -= dt
		still = false
	if not _cap.is_empty():
		var before: float = _cap.t
		_cap.t += dt
		if _cap.t > _cap.len:
			_cap = {}
		if before < 0.4 or _cap.is_empty() or _cap.t > _cap.len - 0.5:
			still = false
	if _banner_t > 0.0:
		_banner_t -= dt
		still = false
	if not _dlg.is_empty() and not dialogue_typed():
		_dlg_n += dt * T.f("text.dialogue_cps")
		still = false
	var bars := 1.0 if not _dlg.is_empty() or closeup > 0.0 else 0.0
	if _dlg_k != bars:
		_dlg_k = move_toward(_dlg_k, bars, dt * 3.0)
		still = false
	if loading > 0.0 or closeup > 0.0 and closeup < 1.0 or not still:
		_dirty = true
	if clock_text != _plain.get("clock", ""):
		_plain["clock"] = clock_text
		_dirty = true
	_black.color = Color(fade_color, clampf(fade, 0.0, 1.0))
	_black.visible = fade > 0.001
	if pad != null:
		var verb := tr(Text.VERBS.get(a_label, a_label)) if a_label != "" else ""
		pad.set_state("a", {"sub": verb, "enabled": a_active and a_label != "", "ring": a_active and a_label != "" and _dlg.is_empty()})
		pad.set_state("b", {"ring": engine != null and engine.sneaking})
		pad.set_state("x", {"sub": tr(Text.VERBS["run"])})
		# a gamepad's buttons are never drawn, and it keeps them in the notebook and before the mirror (else the app's pointer comes)
		pad.visible = visible and (hands() == "gamepad" or not menu_open and closeup <= 0.4)
		if _plain.get("hands", "") != hands():
			_plain["hands"] = hands()
			_dirty = true
		pad.modulate.a = 1.0 if hands() != "keys" or pad_on_pc else 0.0
	_place_prompt()
	_tick_compass()
	if _dirty:
		_dirty = false
		_art.queue_redraw()

func _k() -> float:
	if size.y > size.x:                    # a phone held upright (Options > Rotate Screen): its width decides
		return clampf(size.x / 740.0, 0.55, 2.4)
	return clampf(minf(size.y / 720.0, size.x / 1000.0), 0.55, 2.4)

## Options > Text size, for the words of the game too (the menus grow through the window's own scale, which _k() cancels here).
func _read_text_size() -> void:
	var s := get_node_or_null("/root/Settings")
	var i: int = int(s.text_size) if s != null and "text_size" in s else 0
	var want: float = [1.0, 1.2, 1.4][clampi(i, 0, 2)]
	if want != text_scale:
		text_scale = want
		_dirty = true

func _fs(px: float) -> int:
	return maxi(11, int(round(px * _k() * text_scale)))

func _safe() -> Vector4:
	# left, top, right, bottom: notches and round corners
	var out := Vector4(26, 20, 26, 22) * _k()
	var win := Vector2(DisplayServer.window_get_size())
	var sa := DisplayServer.get_display_safe_area()
	if OS.has_feature("mobile") and win.x > 0.0 and sa.size.x > 0:
		var s := size.x / win.x
		out.x = maxf(out.x, sa.position.x * s + 8.0)
		out.y = maxf(out.y, sa.position.y * s + 6.0)
		out.z = maxf(out.z, (win.x - sa.end.x) * s + 8.0)
		out.w = maxf(out.w, (win.y - sa.end.y) * s + 6.0)
	return out

# ---------------------------------------------------------------- the prompt on the thing

func _place_prompt() -> void:
	var on: bool = a_label != "" and a_active and _dlg.is_empty() and fade < 0.5 and not menu_open
	var where := Vector2(size.x * 0.5, size.y * 0.72)
	if on and prompt_at != Vector3.INF and world != null and world.rig != null:
		var cam: Camera3D = world.rig.cam
		var off := cam.is_position_behind(prompt_at)
		if not off:
			var vs := Vector2(world.get_viewport().get_visible_rect().size)
			where = cam.unproject_position(prompt_at) * size / vs
			off = where.x < -size.x * 0.12 or where.x > size.x * 1.12
		if off:                                                  # out of the picture: under her, not in a corner
			where = Vector2(size.x * 0.5, size.y * 0.66)
		var m := _safe() + Vector4(110, (175.0 if size.y > size.x else 112.0), 110, 130) * _k()
		m.y += _mission_h
		where = where.clamp(Vector2(m.x, m.y), size - Vector2(m.z, m.w))
	elif on and world != null and world.mode == "closeup":
		where = Vector2(size.x * 0.5, size.y * 0.86)
	elif on and world != null and world.mode == "prologue":
		where = Vector2(size.x * 0.5, size.y * 0.62)
	var key := a_label + hands()
	if on and not _prompt.visible:
		_prompt.position = where
		_prompt.modulate.a = 0.0
	_prompt.visible = on or _prompt.modulate.a > 0.01 and _prompt.visible
	if on:
		_prompt.position = _prompt.position.lerp(where, 1.0 - exp(-18.0 * get_process_delta_time()))
		if _plain.get("prompt", "") != key or _plain.get("psize", Vector2.ZERO) != size:
			_plain["prompt"] = key
			_plain["psize"] = size
			_prompt.queue_redraw()
	_prompt.modulate.a = move_toward(_prompt.modulate.a, 1.0 if on else 0.0, get_process_delta_time() * 7.0)

func _key_name() -> String:
	return {"keys": "E", "gamepad": "A"}.get(hands(), "")

func _draw_prompt() -> void:
	var verb := tr(Text.VERBS.get(a_label, a_label))
	var fs := _fs(23)
	var k := _k()
	var key := _key_name()
	var w := _body_font.get_string_size(verb, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var kw := 30.0 * k if key != "" else 12.0 * k
	var total := kw + 12.0 * k + w
	var h := 40.0 * k
	var r := Rect2(Vector2(-total * 0.5 - 16 * k, -h * 0.5), Vector2(total + 32 * k, h))
	_glow_strip(_prompt, r.grow_individual(46 * k, 4 * k, 46 * k, 4 * k), 0.62)
	var x := -total * 0.5
	if key != "":
		var c := Vector2(x + 15 * k, 0)
		if hands() == "gamepad":
			_prompt.draw_circle(c, 15 * k, GOLD)
		else:
			_prompt.draw_rect(Rect2(c - Vector2(14, 14) * k, Vector2(28, 28) * k), GOLD)
		var kf := _fs(18)
		var kwid := _title_font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, kf).x
		_prompt.draw_string(_title_font, c + Vector2(-kwid * 0.5, kf * 0.36), key, HORIZONTAL_ALIGNMENT_LEFT, -1, kf, INK)
	else:
		_diamond(_prompt, Vector2(x + 6 * k, 0), 6 * k, GOLD)
	_prompt.draw_string(_body_font, Vector2(x + kw + 12 * k, fs * 0.35), verb, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, PAPER)

func _diamond(c: Control, at: Vector2, r: float, col: Color) -> void:
	c.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)]), col)

## A dark band that fades out to both sides, behind a line of text.
func _glow_strip(c: Control, r: Rect2, a: float) -> void:
	var f := minf(r.size.x * 0.28, 120.0 * _k())
	var d := Color(INK, a)
	var o := Color(INK, 0.0)
	c.draw_rect(Rect2(r.position + Vector2(f, 0), r.size - Vector2(f * 2.0, 0)), d)
	for s in [0, 1]:
		var x0 := r.position.x if s == 0 else r.end.x
		var x1 := x0 + (f if s == 0 else -f)
		c.draw_polygon(PackedVector2Array([Vector2(x0, r.position.y), Vector2(x1, r.position.y), Vector2(x1, r.end.y), Vector2(x0, r.end.y)]), PackedColorArray([o, d, d, o]))

func _text(font: Font, at: Vector2, s: String, fs: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	_art.draw_string_outline(font, at, s, align, w, fs, maxi(3, fs / 6), Color(0, 0, 0, 0.55 * col.a))
	_art.draw_string(font, at, s, align, w, fs, col)

# ---------------------------------------------------------------- the picture

func _draw_all() -> void:
	var k := _k()
	var m := _safe()
	if _dlg_k > 0.0:
		var h := size.y * 0.105 * smoothstep(0.0, 1.0, _dlg_k)
		_art.draw_rect(Rect2(0, 0, size.x, h), Color.BLACK)
		_art.draw_rect(Rect2(0, size.y - h, size.x, h), Color.BLACK)
	if _dlg.is_empty() and closeup <= 0.0:
		_draw_mission(k, m)
		_draw_corner(k, m)
		_draw_bars(k, m)
	_cap_box = Rect2()
	if not _dlg.is_empty():
		_draw_dialogue(k, m)
	elif not _cap.is_empty():
		_draw_caption(k, m)
	if _place_t < 5.0 and _dlg.is_empty():
		var a := smoothstep(0.5, 1.6, _place_t) * (1.0 - smoothstep(3.8, 5.0, _place_t))
		var fs := _fs(38)
		var w := _title_font.get_string_size(_place, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var foot := size.y - m.w
		if _cap_box.size.x > 0.0 and m.x + 6 * k + w + 20 * k > _cap_box.position.x:      # on a narrow screen the words reach this far: above them
			foot = minf(foot, _cap_box.position.y - 6 * k)
		_text(_title_font, Vector2(m.x + 6 * k, foot - 34 * k), _place, fs, Color(PAPER, a))
		_art.draw_rect(Rect2(m.x + 6 * k, foot - 20 * k, w * smoothstep(0.7, 2.2, _place_t), 1.5 * k), Color(GOLD, a))
	if _banner_t > 0.0:
		_draw_banner(k)
	if loading > 0.0:
		var c := Vector2(size.x - m.z - 26 * k, size.y - m.w - 26 * k)
		for i in 5:
			var a2 := 0.25 + 0.75 * pow(maxf(0.0, sin(_clock * 3.0 - i * 0.6)), 3.0)
			_diamond(_art, c - Vector2((4 - i) * 16 * k, 0), 4.5 * k, Color(GOLD, a2 * minf(loading, 1.0)))

func _draw_mission(k: float, m: Vector4) -> void:
	var a: float = _rv["mission"]
	if a <= 0.0 or _mission == "":
		return
	var s := tr(Text.MISSIONS.get(_mission, _mission))
	var fs := _fs(25)
	var t := _mission_t
	var slide := (1.0 - smoothstep(0.0, 0.7, t)) * 26.0 * k
	# (as wide as the compass leaves it; a long one takes two lines)
	var room := size.x * 0.55 if size.y > size.x else size.x * 0.5 - _compass_w() * 0.5 - m.x - 60 * k
	var lines := _wrap(_body_font, s, room, fs)
	var lh := fs * 1.28
	var longest := 0.0
	for q in lines:
		longest = maxf(longest, _body_font.get_string_size(q, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	_mission_h = lh * (lines.size() - 1)
	a *= smoothstep(0.0, 0.7, t) * lerpf(1.0, 0.62, smoothstep(5.0, 8.0, t))
	var at := Vector2(m.x + 24 * k - slide, m.y + 26 * k)
	# a breath of dark in the corner, so the line reads on a white wall too
	var sw := minf(longest + at.x + 150 * k, size.x * 0.7)
	var sh := at.y + 34 * k + _mission_h
	_art.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(sw, 0), Vector2(0, sh)]), PackedColorArray([Color(INK, 0.62 * a), Color(INK, 0.0), Color(INK, 0.0)]))
	_glow_strip(_art, Rect2(0, at.y - 22 * k, sw, 32 * k + _mission_h), 0.34 * a)
	_diamond(_art, at + Vector2(-13 * k, -7 * k), (6.0 + 5.0 * maxf(0.0, 1.0 - absf(t - 0.6) / 0.5)) * k, Color(GOLD, a))
	for i in lines.size():
		_text(_body_font, at + Vector2(0, i * lh), lines[i], fs, Color(PAPER, a))
	if t < 5.0:
		_art.draw_rect(Rect2(at.x, at.y + 9 * k + _mission_h, longest * smoothstep(0.3, 1.4, t), 1.5 * k), Color(GOLD, a * (1.0 - smoothstep(3.5, 5.0, t))))

## Top right: the sun or the moon with the hour, and the keys (or the buttons of a gamepad) for the menu, the notebook and the map.
func _draw_corner(k: float, m: Vector4) -> void:
	var by_pad := hands() == "gamepad"
	var keys := by_pad or hands() == "keys" and not pad_on_pc
	var x := size.x - m.z - 6 * k
	var y := m.y + 18 * k
	if keys:
		# what each key opens stands beside it, one under the other (owner 2027-01-02: "where is the inventory!?")
		var names: Array = ["Start", "View", "Y", "View"] if by_pad else ["Esc", "Tab", "M", "I"]
		var yy := y + 34 * k
		for q in [[names[3], _rv["menu"], "bag", _got_t], [names[1], _rv["menu"], "book", _note_t], [names[2], _rv["menu"] if _journal.has_map() else 0.0, "map", 0.0], [names[0], 1.0, "pause", 0.0]]:
			if q[1] <= 0.0 or by_pad and q[2] == "bag":
				continue
			var kf := _fs(16)
			var w := maxf(_title_font.get_string_size(q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, kf).x + 14 * k, 26 * k)
			var r := Rect2(x - w, yy - 12 * k, w, 24 * k)
			var hot: float = clampf(q[3], 0.0, 1.0)
			var tw := _title_font.get_string_size(q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, kf).x
			_art.draw_rect(r, Color(INK, 0.55).lerp(GOLD, hot * (0.6 + 0.4 * sin(_clock * 6.0))))
			_art.draw_rect(r, Color(GOLD_DIM, 0.8 * q[1]), false, 1.2 * k)
			_art.draw_string(_title_font, Vector2(r.get_center().x - tw * 0.5, yy + kf * 0.36), q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, kf, Color(PAPER, 0.85 * q[1]).lerp(INK, hot))
			var s0 := tr("Notebook, inventory") if by_pad and q[2] == "book" else tr(Text.UI[q[2]])
			var sw0 := _body_font.get_string_size(s0, HORIZONTAL_ALIGNMENT_LEFT, -1, kf).x
			_text(_body_font, Vector2(r.position.x - 9 * k - sw0, yy + kf * 0.36), s0, kf, Color(PAPER, lerpf(0.66, 1.0, hot) * q[1]))
			if q[2] == ("book" if by_pad else "bag") and _got_t > 0.0:
				var s1 := "+ " + _got
				_text(_body_font, Vector2(r.position.x - 24 * k - sw0 - _body_font.get_string_size(s1, HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(18)).x, yy + kf * 0.36), s1, _fs(18), Color(GOLD.lightened(0.25), clampf(_got_t, 0.0, 1.0)))
			yy += 29 * k
	_bag = Rect2()
	if not keys and _rv["menu"] > 0.0:                    # a finger: a button of its own under the hour
		var bf := _fs(17)
		var s2 := tr(Text.UI["bag"])
		var bw := _body_font.get_string_size(s2, HORIZONTAL_ALIGNMENT_LEFT, -1, bf).x + 28 * k
		var br := Rect2(x - bw, y + 20 * k, bw, 34 * k)
		_bag = br.grow(9 * k)
		var hot2: float = clampf(_got_t, 0.0, 1.0)
		_art.draw_rect(br, Color(INK, 0.60).lerp(GOLD, hot2 * (0.45 + 0.3 * sin(_clock * 6.0))))
		_art.draw_rect(br, Color(GOLD_DIM, 0.9), false, 1.4 * k)
		_text(_body_font, Vector2(br.position.x + 14 * k, br.get_center().y + bf * 0.36), s2, bf, Color(PAPER, 0.95))
		if _got_t > 0.0:
			var s3 := "+ " + _got
			_text(_body_font, Vector2(br.position.x - 12 * k - _body_font.get_string_size(s3, HORIZONTAL_ALIGNMENT_LEFT, -1, bf).x, br.get_center().y + bf * 0.36), s3, bf, Color(GOLD.lightened(0.25), hot2))
	if _rv["mission"] <= 0.0 or clock_text == "":
		return
	var fs := _fs(20)
	var w2 := _body_font.get_string_size(clock_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	x -= w2 + 10 * k
	_text(_body_font, Vector2(x, y + fs * 0.36), clock_text, fs, Color(PAPER, 0.75))
	var c := Vector2(x - 16 * k, y)
	if clock_sun > 0.02:
		_art.draw_circle(c, 5.5 * k, Color(GOLD, 0.9))
		for i in 8:
			var d := Vector2.from_angle(TAU * i / 8.0)
			_art.draw_line(c + d * 8 * k, c + d * (8.0 + 4.0 * clock_sun) * k, Color(GOLD, 0.9), 1.5 * k)
	else:
		_art.draw_circle(c, 7 * k, Color(THOUGHT, 0.35 + 0.55 * clock_moon))
		_art.draw_circle(c + Vector2(3.5, -2) * k, 6 * k, Color(INK, 0.95))
	if wanted:
		var s := tr(Text.UI["wanted"])
		var wf := _fs(18)
		var ww := _title_font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, wf).x
		_text(_title_font, Vector2(c.x - 18 * k - ww, y + wf * 0.36), s, wf, Color(BLOOD.lightened(0.25), 0.85 + 0.15 * sin(_clock * 3.0)))

## Health and blood, as two thin lines under the mission, once the sun has begun to burn.
func _draw_bars(k: float, m: Vector4) -> void:
	var a: float = _rv["bars"]
	if a <= 0.0 or engine == null:
		return
	var y := m.y + 52 * k + _mission_h
	for q in [["health", _hp / engine.max_hp, BLOOD], ["blood", _blood / engine.max_blood, Color("7f1d3a")]]:
		var x := m.x + 24 * k
		var w := 190.0 * k
		_art.draw_rect(Rect2(x - 1, y - 1, w + 2, 8 * k + 2), Color(INK, 0.65 * a))
		_art.draw_rect(Rect2(x, y, w * clampf(q[1], 0.0, 1.0), 8 * k), Color(q[2], a))
		_art.draw_rect(Rect2(x, y, w * clampf(q[1], 0.0, 1.0), 2 * k), Color(1, 0.8, 0.7, 0.25 * a))
		_text(_body_font, Vector2(x + w + 10 * k, y + 9 * k), tr(Text.UI[q[0]]), _fs(16), Color(PAPER, 0.85 * a))
		y += 20 * k

# ---------------------------------------------------------------- the compass

## A strip of brass at the top that turns with the view, as in Stonewater (owner 2026-12-27: "she should have something like that,
## and the quest goal should appear as a blip"): N E S W, and a gold mark for where the story goes on. The mark grows as she
## comes near, waits at the strip's end when the way is behind her, and points up or down when it is on another floor.
const SPAN := PI * 0.5                # what the strip shows to each side of straight ahead

func _compass_w() -> float:
	return minf(420.0 * _k(), size.x * (0.62 if size.y > size.x else 0.36))

func compass_on() -> bool:
	return _rv["mission"] > 0.0 and _dlg.is_empty() and closeup <= 0.0 and not menu_open and world != null and world.mode in ["play", "transition", "squeeze"] and fade < 0.9

func _tick_compass() -> void:
	_dial.visible = compass_on()
	if not _dial.visible:
		_dial_now = []
		return
	var now: Array = [snappedf(world.rig.yaw, 0.004), size, _rv["mission"], text_scale]
	for p in world.goal_points():
		now.append(snapped(p - world.player.position, Vector3(0.05, 0.5, 0.05)))
	for p in world.side_points():
		now.append(snapped(p - world.player.position, Vector3(0.05, 0.5, 0.05)))
	if _beat.y < 0.9:
		_beat.y += get_process_delta_time()
		now.append(snappedf(_beat.y, 0.02))
	if now != _dial_now or now.size() > 4 and Engine.get_process_frames() % 3 == 0:         # (the mark breathes)
		_dial_now = now
		_dial.queue_redraw()

## A ring runs out from under the compass, wider and brighter the nearer she is to what ticks.
func beat(loud: float) -> void:
	_beat = Vector2(loud, 0.0)

func _compass_y() -> float:
	return _safe().y + (112.0 if size.y > size.x else 20.0) * _k()

func _draw_compass() -> void:
	if world == null or world.rig == null or _dial_now.is_empty():
		return
	var k := _k()
	var m := _safe()
	var a: float = _rv["mission"]
	var w := _compass_w()
	var c := Vector2(size.x * 0.5, _compass_y())
	var hh := 15.5 * k
	var half := w * 0.5 - 14.0 * k
	_glow_strip(_dial, Rect2(c.x - w * 0.5 - 30 * k, c.y - hh, w + 60 * k, hh * 2.0), 0.74 * a)
	# the brass: two thin rails that fade out towards the ends, and a knob at each end
	var none := Color(GOLD_DIM, 0.0)
	var brass := Color(GOLD_DIM, 0.95 * a)
	for s in [-1.0, 1.0]:
		for y in [-hh, hh]:
			var y0: float = c.y + y
			_dial.draw_polygon(PackedVector2Array([Vector2(c.x, y0 - 0.8 * k), Vector2(c.x + s * w * 0.5, y0 - 0.3 * k), Vector2(c.x + s * w * 0.5, y0 + 0.3 * k), Vector2(c.x, y0 + 0.8 * k)]),
				PackedColorArray([brass, Color(GOLD_DIM, 0.35 * a), Color(GOLD_DIM, 0.35 * a), brass]))
		_diamond(_dial, Vector2(c.x + s * (w * 0.5 + 6 * k), c.y), 4.5 * k, brass)
	# every 15 degrees a tick, the four winds as letters. North is -z; the way the view looks is in the middle
	var ticks := PackedVector2Array()
	var fs := int(round(21.0 * k * minf(text_scale, 1.2)))
	for i in 24:
		var rel := _bearing(Vector3(sin(i * PI / 12.0), 0, -cos(i * PI / 12.0)))
		if absf(rel) > SPAN * 0.96:
			continue
		var x := c.x + rel / SPAN * half
		if i % 6 == 0:
			var s: String = tr(Text.WINDS[i / 6])
			var tw := _title_font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			_dial.draw_string(_title_font, Vector2(x - tw * 0.5, c.y + fs * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(PAPER, a * clampf((1.0 - absf(rel) / SPAN) * 4.0, 0.0, 0.95)))
		else:
			var ln := (5.5 if i % 3 == 0 else 3.0) * k
			ticks.append(Vector2(x, c.y - ln))
			ticks.append(Vector2(x, c.y + ln))
	if ticks.size() > 1:
		_dial.draw_multiline(ticks, Color(PAPER, 0.5 * a), 1.3 * k)
	_dial.draw_colored_polygon(PackedVector2Array([Vector2(c.x - 4.5 * k, c.y + hh + 6 * k), Vector2(c.x + 4.5 * k, c.y + hh + 6 * k), Vector2(c.x, c.y + hh - 1 * k)]), Color(PAPER, 0.8 * a))
	if _beat.y < 0.9:
		var u := _beat.y / 0.9
		var at := Vector2(c.x, c.y + hh + 24 * k)
		_dial.draw_circle(at, lerpf(3.0, 7.0, _beat.x) * k * (1.2 - 0.5 * u), Color(SILVER.lightened(0.3), (0.35 + 0.65 * _beat.x) * a))
		_dial.draw_arc(at, (6.0 + (10.0 + 34.0 * _beat.x) * u) * k, 0.0, TAU, 28, Color(SILVER.lightened(0.3), (1.0 - u) * (0.30 + 0.70 * _beat.x) * a), 2.2 * k, true)
	for p in world.side_points():                                   # the errands: silver, small, and they do not beat
		var d: Vector3 = p - world.player.position
		var far := Vector2(d.x, d.z).length()
		var x := c.x + clampf(_bearing(d) if far > 0.6 else 0.0, -SPAN, SPAN) / SPAN * half
		var r := lerpf(8.0, 5.5, smoothstep(3.0, 45.0, far)) * k
		_diamond(_dial, Vector2(x, c.y), r + 1.6 * k, Color(INK, 0.9 * a))
		_diamond(_dial, Vector2(x, c.y), r, Color(SILVER, 0.92 * a))
	for p in world.goal_points():
		var d: Vector3 = p - world.player.position
		var far := Vector2(d.x, d.z).length()
		var rel := _bearing(d) if far > 0.6 else 0.0
		var x := c.x + clampf(rel, -SPAN, SPAN) / SPAN * half
		var r := lerpf(12.0, 8.5, smoothstep(3.0, 45.0, far)) * k
		var beat := 0.5 + 0.5 * sin(_clock * 3.2)
		_dial.draw_circle(Vector2(x, c.y), r * (1.5 + 0.5 * beat), Color(GOLD, (0.10 + 0.14 * beat) * a))
		_diamond(_dial, Vector2(x, c.y), r + 1.8 * k, Color(INK, 0.9 * a))
		_diamond(_dial, Vector2(x, c.y), r, Color(GOLD.lightened(0.25), a))
		if absf(rel) > SPAN:                                        # behind her: turn this way
			var s := signf(rel)
			_dial.draw_colored_polygon(PackedVector2Array([Vector2(x + s * (r + 3 * k), c.y - 6 * k), Vector2(x + s * (r + 12 * k), c.y), Vector2(x + s * (r + 3 * k), c.y + 6 * k)]), Color(GOLD.lightened(0.25), a))
		var up: int = world.goal_floor(p)
		if up != 0:
			var y := c.y - up * (hh + 9 * k)
			_dial.draw_colored_polygon(PackedVector2Array([Vector2(x - 6 * k, y + up * 4 * k), Vector2(x + 6 * k, y + up * 4 * k), Vector2(x, y - up * 5 * k)]), Color(GOLD.lightened(0.25), a))

## How far a direction lies to the right (+) or left (-) of the way the view looks.
func _bearing(d: Vector3) -> float:
	var f := Vector3(sin(world.rig.yaw), 0, cos(world.rig.yaw))
	return atan2(d.dot(f.cross(Vector3.UP)), d.dot(f))

func _wrap(font: Font, s: String, w: float, fs: int) -> PackedStringArray:
	var out := PackedStringArray()
	var line := ""
	for word in s.split(" "):
		var t := word if line == "" else line + " " + word
		if line != "" and font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
			out.append(line)
			line = word
		else:
			line = t
	if line != "":
		out.append(line)
	return out

## Where the pause and notebook buttons begin on a phone (words stay above them); the foot of the picture when there are none.
func _pills_top() -> float:
	var top := size.y
	if pad != null and pad.visible and pad.modulate.a > 0.0 and hands() != "gamepad" and pad.get("_placed") is Array:
		for el in pad.get("_placed"):
			if str(el.get("kind", "")) == "pill" and el.get("rect") is Rect2:
				top = minf(top, (el["rect"] as Rect2).position.y)
	return top

func _draw_caption(k: float, m: Vector4) -> void:
	var a := minf(smoothstep(0.0, 0.35, _cap.t), 1.0 - smoothstep(_cap.len - 0.45, _cap.len, _cap.t))
	var fs := _fs(24)
	var font := _told_font if _cap.kind == "inner" else _body_font
	var w := minf(size.x * 0.62, 860.0 * k)
	var lines := _wrap(font, _cap.text, w, fs)
	var lh := fs * 1.34
	var foot := minf(size.y - m.w - 34 * k, _pills_top() - fs * 0.75)
	var y := foot - lh * (lines.size() - 1)
	var widest := 0.0
	for s in lines:
		widest = maxf(widest, font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	var top := y - fs * 1.15 - (fs * 1.0 if _cap.who != "" else 0.0)
	_cap_box = Rect2(size.x * 0.5 - widest * 0.5, top, widest, foot + fs * 0.6 - top)
	_glow_strip(_art, Rect2(size.x * 0.5 - widest * 0.5 - 90 * k, top, widest + 180 * k, foot + fs * 0.6 - top), 0.58 * a)
	if _cap.who != "":
		_text(_title_font, Vector2(size.x * 0.5 - w * 0.5, y - lh * 0.95), _cap.who, _fs(17), Color(GOLD, a), HORIZONTAL_ALIGNMENT_CENTER, w)
	for s in lines:
		_text(font, Vector2(size.x * 0.5 - w * 0.5, y), s, fs, Color(THOUGHT if _cap.kind == "inner" else PAPER, a), HORIZONTAL_ALIGNMENT_CENTER, w)
		y += lh

func _draw_dialogue(k: float, m: Vector4) -> void:
	var bar := size.y * 0.105
	var choice := str(_dlg.get("kind", "")) == "choice"
	var thought := str(_dlg.get("speaker", "")) == ""
	var fs := _fs(27)
	var w := minf(size.x * 0.70, 980.0 * k)
	var full := str(_dlg.get("text", ""))
	var font := _told_font if thought else _body_font
	var lines := _wrap(font, full, w, fs)
	var lh := fs * 1.32
	var opts: Array = _dlg.get("options", []) if choice else []
	var typed := dialogue_typed()
	var oh := maxf(46.0 * k, _fs(23) * 1.7)
	var y := size.y - bar - 26 * k - lh * maxf(0.0, lines.size() - 1)
	if choice:
		y -= (oh + 6 * k) * opts.size() + 6 * k
	# the lower part of the picture darkens, so the words can be read on anything
	var top := y - fs * 4.6
	var knee := y - lh * 1.95                          # just over the speaker's name: dark enough to read it on a white collar
	var c0 := Color(0, 0, 0, 0)
	var c1 := Color(0, 0, 0, 0.58)
	var c2 := Color(0, 0, 0, 0.84)
	_art.draw_polygon(PackedVector2Array([Vector2(0, top), Vector2(size.x, top), Vector2(size.x, knee), Vector2(0, knee)]), PackedColorArray([c0, c0, c1, c1]))
	_art.draw_polygon(PackedVector2Array([Vector2(0, knee), Vector2(size.x, knee), Vector2(size.x, size.y - bar), Vector2(0, size.y - bar)]), PackedColorArray([c1, c1, c2, c2]))
	if not thought:
		_text(_title_font, Vector2(size.x * 0.5 - w * 0.5, y - lh * 1.08), str(_dlg.get("speaker_name", "")), _fs(25), GOLD.lightened(0.25), HORIZONTAL_ALIGNMENT_CENTER, w)
	var left := int(_dlg_n)
	for s in lines:
		if left <= 0:
			break
		# each line is centred by its full width, so nothing slides while it types out
		var x := size.x * 0.5 - font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * 0.5
		_text(font, Vector2(x, y), s.substr(0, left), fs, THOUGHT if thought else PAPER)
		left -= s.length() + 1
		y += lh
	_choice_rects = []
	if choice:
		y = size.y - bar - 14 * k - (oh + 6 * k) * opts.size()
		# as wide as the longest answer needs; one too long for the screen makes the letters of all of them smaller
		var of := _fs(23)
		var widest := 1.0
		for o in opts:
			widest = maxf(widest, _body_font.get_string_size(str(o), HORIZONTAL_ALIGNMENT_LEFT, -1, of).x)
		var room := size.x * 0.94 - 56 * k
		if widest > room:
			of = maxi(11, int(floor(of * room / widest)))
		var ow := clampf(widest + 56 * k, minf(size.x * 0.56, 660.0 * k), size.x * 0.94)
		for i in opts.size():
			var r := Rect2(size.x * 0.5 - ow * 0.5, y, ow, oh)
			_choice_rects.append(r)
			if typed:
				var on := i == int(_dlg.get("selected", 0))
				if on:
					_glow_strip(_art, r, 0.0)
					var g := Color(GOLD, 0.24)
					_art.draw_rect(r, g)
					_diamond(_art, Vector2(r.position.x + 18 * k, r.get_center().y), 6 * k, GOLD)
				_text(_body_font, Vector2(r.position.x + 38 * k, r.get_center().y + of * 0.35), str(opts[i]), of, PAPER if on else Color(PAPER, 0.70), HORIZONTAL_ALIGNMENT_LEFT, ow - 44 * k)
			y += oh + 6 * k
	elif typed:
		var by := size.y - bar * 0.5
		var hint := {"keys": "E", "gamepad": "A"}.get(hands(), "") as String
		var bob := sin(_clock * 3.0) * 2.0 * k
		_diamond(_art, Vector2(size.x * 0.5 + bob, by), 7.0 * k, GOLD.lightened(0.2))
		if hint != "":
			_text(_title_font, Vector2(size.x * 0.5 + 18 * k + bob, by + _fs(22) * 0.36), hint, _fs(22), GOLD.lightened(0.2))

func _draw_banner(k: float) -> void:
	var ln := _banner_len
	var t := ln - _banner_t
	var a := smoothstep(0.0, 0.8, t) * (1.0 - smoothstep(ln - 0.9, ln, t))
	var fs := _fs(40)
	var y := size.y * 0.36
	_glow_strip(_art, Rect2(size.x * 0.12, y - fs * 1.5, size.x * 0.76, fs * 2.3), 0.72 * a)
	_text(_title_font, Vector2(0, y), _banner, fs, Color(PAPER, a), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	var w := size.x * 0.24 * smoothstep(0.2, 1.4, t)
	_art.draw_rect(Rect2(size.x * 0.5 - w, y + fs * 0.45, w * 2.0, 1.5 * k), Color(GOLD, a))
