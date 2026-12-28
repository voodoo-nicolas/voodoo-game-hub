extends CanvasLayer

## Gamepad cursor (2026-12-15, owner: "an xbox controller ... for ALL GAMES"). Every game and every hub
## screen is built for fingers, so a controller drives a pointer that taps like a finger:
##   left stick / D-pad  move the pointer (it speeds up the further the stick is pushed)
##   A                   tap (hold A and move = drag / swipe)
##   right stick         scroll (mouse wheel at the pointer); LB / RB a page up / down
##   B / Start           back (Android back: Landing -> hub, play -> pause menu; the hub's own back)
## A game with the shared Pad on screen gets the gamepad itself (pad_controller.gd: sticks and
## buttons, not a pointer); the pointer comes back in its menus and pause menu. Games that read
## the gamepad in their own code while playing are in GAMEPAD_OWN_GAMES.
## Taps are sent as a finger (ScreenTouch, which Godot turns into a mouse click as well) on a touch
## device and as a mouse click elsewhere, exactly what each game already gets from a real tap.
## Added by Settings (APK side), so every game gets it without a pack update.
## Not here: right-stick camera in 3D games without the Pad, two-finger pinch, focus-ring navigation.

const SPEED := 1300.0          # viewport px / s at full stick, on a 720-high screen
const DPAD_SPEED := 650.0
const DEADZONE := 0.2
const SCROLL_EVERY := 0.09     # seconds between wheel steps at full right stick
const HIDE_AFTER := 20.0       # idle seconds before the pointer fades out
## Games that read the gamepad themselves during play (their menus still get the pointer).
const GAMEPAD_OWN_GAMES := ["red_mist"]
const PAD_GROUP := "viral_pad"

var _on := false               # the gamepad is the last input used
var _pos := Vector2(-1, -1)    # pointer, in root viewport coordinates
var _dev := 0
var _a_down := false
var _a_wait := false           # A is still held from the game: it taps once it was let go
var _back_down := false
var _scroll_t := 0.0
var _page_down := {}           # shoulder button -> held last frame
const PAGE_STEPS := 6          # wheel steps per LB / RB press
var _idle := 0.0
var _dot: Control

func _ready() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	_dot = Control.new()
	_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dot.draw.connect(_draw_dot)
	add_child(_dot)
	set_process(false)
	Input.joy_connection_changed.connect(_on_joy_connection)

func _on_joy_connection(device: int, connected: bool) -> void:
	if not connected and device == _dev:
		_set_on(false)   # unplugged

func active() -> bool:
	return _on

func _input(e: InputEvent) -> void:
	if e is InputEventJoypadButton or e is InputEventJoypadMotion:
		if _gamepad_owned_elsewhere():
			return
		var strong: bool = e is InputEventJoypadButton or absf((e as InputEventJoypadMotion).axis_value) >= DEADZONE
		if strong:
			_dev = e.device
			if not _on:
				_set_on(true)
		# The pointer is the only thing the gamepad drives: no GUI focus press on top of its tap.
		get_viewport().set_input_as_handled()
	elif _on and not _ours(e) and _real_pointer(e):
		_set_on(false)   # a real finger or mouse: hide the pointer

## A real finger, click or mouse move. On a touch device mouse events are ignored: Godot makes
## them from every touch, ours included.
func _real_pointer(e: InputEvent) -> bool:
	if e is InputEventScreenTouch:
		return e.pressed
	if _finger():
		return false
	if e is InputEventMouseButton:
		return e.pressed
	if e is InputEventMouseMotion:
		return (e as InputEventMouseMotion).relative.length() > 2.0
	return false

## Events we made ourselves carry this meta so they don't switch the pointer off.
func _ours(e: InputEvent) -> bool:
	return e.has_meta("gamepad_cursor")

func _set_on(on: bool) -> void:
	if on == _on:
		return
	_on = on
	if not on:
		_let_go()
	elif _pos.x < 0.0:
		_pos = _vp_size() * 0.5
	_idle = 0.0
	set_process(on)
	_dot.queue_redraw()

func _vp_size() -> Vector2:
	return get_viewport().get_visible_rect().size

## A shared Pad on screen and running owns the gamepad; so does a game in GAMEPAD_OWN_GAMES while it plays.
func _gamepad_owned_elsewhere() -> bool:
	for p in get_tree().get_nodes_in_group(PAD_GROUP):
		if p is CanvasItem and (p as CanvasItem).is_visible_in_tree() and (p as Node).can_process():
			return true
	var social = get_node_or_null("/root/Social")
	if social != null and str(social.get("current_game")) in GAMEPAD_OWN_GAMES and not get_tree().paused:
		var scene := get_tree().current_scene
		if scene != null and scene.get("playing") == true:
			return true
	return false

func _process(delta: float) -> void:
	if _gamepad_owned_elsewhere():
		_let_go()
		_dot.visible = false
		_theirs()
		return
	_dot.visible = true
	var k := _vp_size().y / 720.0
	var v := Vector2(Input.get_joy_axis(_dev, JOY_AXIS_LEFT_X), Input.get_joy_axis(_dev, JOY_AXIS_LEFT_Y)).limit_length(1.0)
	var m := v.length()
	var step := Vector2.ZERO
	if m > DEADZONE:
		var t := (m - DEADZONE) / (1.0 - DEADZONE)
		step = v / m * t * t * SPEED   # squared: small pushes aim finely, full push crosses the screen
	var dp := Vector2(float(Input.is_joy_button_pressed(_dev, JOY_BUTTON_DPAD_RIGHT)) - float(Input.is_joy_button_pressed(_dev, JOY_BUTTON_DPAD_LEFT)),
		float(Input.is_joy_button_pressed(_dev, JOY_BUTTON_DPAD_DOWN)) - float(Input.is_joy_button_pressed(_dev, JOY_BUTTON_DPAD_UP)))
	if dp != Vector2.ZERO:
		step = dp.normalized() * DPAD_SPEED
	if step != Vector2.ZERO:
		var sz := _vp_size()
		var np := (_pos + step * k * delta).clamp(Vector2.ZERO, sz - Vector2.ONE)
		if np != _pos:
			var rel := np - _pos
			_pos = np
			_send_move(rel)
		_idle = 0.0
	# A: tap / drag
	var a := Input.is_joy_button_pressed(_dev, JOY_BUTTON_A)
	if _a_wait:
		_a_wait = a
		a = false
	if a != _a_down:
		_a_down = a
		_send_press(a)
		_idle = 0.0
	# B / Start: back
	var back := _back_pressed()
	if back and not _back_down:
		_back()
		_idle = 0.0
	_back_down = back
	# LB / RB: a page up / down
	for pair in [[JOY_BUTTON_LEFT_SHOULDER, MOUSE_BUTTON_WHEEL_UP], [JOY_BUTTON_RIGHT_SHOULDER, MOUSE_BUTTON_WHEEL_DOWN]]:
		var held := Input.is_joy_button_pressed(_dev, pair[0])
		if held and not _page_down.get(pair[0], false):
			for i in PAGE_STEPS:
				_send_wheel(pair[1])
			_idle = 0.0
		_page_down[pair[0]] = held
	# right stick: scroll
	var sy := Input.get_joy_axis(_dev, JOY_AXIS_RIGHT_Y)
	var sx := Input.get_joy_axis(_dev, JOY_AXIS_RIGHT_X)
	var s := sy if absf(sy) >= absf(sx) else sx
	if absf(s) > DEADZONE:
		_scroll_t -= delta * absf(s)
		if _scroll_t <= 0.0:
			_scroll_t = SCROLL_EVERY
			var btn := MOUSE_BUTTON_WHEEL_DOWN if sy > DEADZONE else MOUSE_BUTTON_WHEEL_UP
			if absf(sx) > absf(sy):
				btn = MOUSE_BUTTON_WHEEL_RIGHT if sx > 0.0 else MOUSE_BUTTON_WHEEL_LEFT
			_send_wheel(btn)
		_idle = 0.0
	else:
		_scroll_t = 0.0
	_idle += delta
	_dot.queue_redraw()

func _back_pressed() -> bool:
	return Input.is_joy_button_pressed(_dev, JOY_BUTTON_B) or Input.is_joy_button_pressed(_dev, JOY_BUTTON_START)

## While a game has the gamepad: what is held now is the game's press. (Start pauses a Pad game, the Pad goes, and the same Start
## counted here as "back" closed the pause menu at once. Found in Turned, 2026-12-28.)
func _theirs() -> void:
	_back_down = _back_pressed()
	_a_wait = Input.is_joy_button_pressed(_dev, JOY_BUTTON_A)
	for b in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		_page_down[b] = Input.is_joy_button_pressed(_dev, b)

# ---------------------------------------------------------------- events
## Root viewport coordinates -> window coordinates (events pushed into the window are scaled back).
func _win(p: Vector2) -> Vector2:
	return get_tree().root.get_final_transform() * p

func _finger() -> bool:
	return DisplayServer.is_touchscreen_available()

func _send_press(down: bool) -> void:
	var e: InputEvent
	if _finger():
		var t := InputEventScreenTouch.new()
		t.index = 0
		t.pressed = down
		t.position = _win(_pos)
		e = t
	else:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT
		b.pressed = down
		b.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		b.position = _win(_pos)
		b.global_position = b.position
		e = b
	e.set_meta("gamepad_cursor", true)
	Input.parse_input_event(e)

func _send_move(rel: Vector2) -> void:
	var e: InputEvent
	var scale := get_tree().root.get_final_transform().get_scale()
	if _finger():
		if not _a_down:
			return   # a finger only moves while it touches
		var d := InputEventScreenDrag.new()
		d.index = 0
		d.position = _win(_pos)
		d.relative = rel * scale
		e = d
	else:
		var m := InputEventMouseMotion.new()
		m.position = _win(_pos)
		m.global_position = m.position
		m.relative = rel * scale
		m.button_mask = MOUSE_BUTTON_MASK_LEFT if _a_down else 0
		e = m
	e.set_meta("gamepad_cursor", true)
	Input.parse_input_event(e)

func _send_wheel(btn: MouseButton) -> void:
	for down in [true, false]:
		var w := InputEventMouseButton.new()
		w.button_index = btn
		w.pressed = down
		w.factor = 1.0
		w.position = _win(_pos)
		w.global_position = w.position
		w.set_meta("gamepad_cursor", true)
		Input.parse_input_event(w)

## Lets go of a held A (pause, the Pad taking over, the pointer hiding).
func _let_go() -> void:
	if _a_down:
		_a_down = false
		_send_press(false)

## B / Start = the back every screen already answers. The hub reads ui_cancel; games that read Esc
## themselves (Settings.ESC_OWN_GAMES) get an Esc key; all others the Android back notification.
func _back() -> void:
	_let_go()
	var scene := get_tree().current_scene
	if scene != null and scene.scene_file_path == "res://scenes/hub/hub.tscn":
		var ac := InputEventAction.new()
		ac.action = "ui_cancel"
		ac.pressed = true
		ac.set_meta("gamepad_cursor", true)
		Input.parse_input_event(ac)
		var up := ac.duplicate()
		up.pressed = false
		Input.parse_input_event(up)
		return
	var social = get_node_or_null("/root/Social")
	var own: Array = []
	if get_parent() != null and get_parent().get_script() != null:
		own = get_parent().get_script().get_script_constant_map().get("ESC_OWN_GAMES", [])
	if social != null and str(social.get("current_game")) in own:
		for down in [true, false]:
			var k := InputEventKey.new()
			k.keycode = KEY_ESCAPE
			k.physical_keycode = KEY_ESCAPE
			k.pressed = down
			k.set_meta("gamepad_cursor", true)
			Input.parse_input_event(k)
		return
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)

# ---------------------------------------------------------------- drawing
func _draw_dot() -> void:
	if not _on:
		return
	var a := clampf(1.0 - (_idle - HIDE_AFTER), 0.0, 1.0)
	if a <= 0.0:
		return
	var k := maxf(0.8, _vp_size().y / 720.0)
	var r := 13.0 * k
	var fill := Color(1, 1, 1, 0.35 * a) if not _a_down else Color(0.45, 0.85, 1.0, 0.6 * a)
	_dot.draw_circle(_pos, r, fill)
	_dot.draw_arc(_pos, r, 0.0, TAU, 32, Color(0, 0, 0, 0.8 * a), 4.0 * k, true)
	_dot.draw_arc(_pos, r, 0.0, TAU, 32, Color(1, 1, 1, 0.95 * a), 2.0 * k, true)
	_dot.draw_circle(_pos, 2.5 * k, Color(1, 1, 1, a))
