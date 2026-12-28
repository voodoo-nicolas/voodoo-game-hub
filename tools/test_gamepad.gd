extends SceneTree

## Headless checks for gamepad play (2026-12-15): the shared Pad driven by an Xbox-style controller
## and the gamepad cursor every other screen gets. Gamepad input is simulated with
## Input.parse_input_event (it updates Input.get_joy_axis / is_joy_button_pressed like a real pad).
##   python -c "import sys; sys.path.insert(0,'tools'); import hub; print(hub.run_godot('--script','res://tools/test_gamepad.gd')[1])"
## Writes no saves.

const Pad = preload("res://scripts/common/pad/pad_controller.gd")
const Prefs = preload("res://scripts/common/pad/pad_prefs.gd")
const Cursor = preload("res://scripts/common/gamepad_cursor.gd")
const SIZE := Vector2(1280, 720)
const DEV := 0

var fails := 0
var signals: Array = []

func check(label: String, got, want) -> void:
	if got != want:
		fails += 1
		print("FAIL ", label, ": got ", got, " want ", want)

func ok(label: String, cond: bool) -> void:
	if not cond:
		fails += 1
		print("FAIL ", label)

func _make(layout: String) -> Control:
	var p: Dictionary = Prefs.DEFAULTS.duplicate()
	p["layout"] = layout
	var c: Control = Pad.new()
	c.prefs = p
	root.add_child(c)
	c.size = SIZE
	c._replace()
	return c

func _btn(b: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = DEV
	e.button_index = b
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _axis(a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = DEV
	e.axis = a
	e.axis_value = v
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _clear() -> void:
	for a in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, JOY_AXIS_TRIGGER_RIGHT]:
		_axis(a, 0.0)
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	for b in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_START, JOY_BUTTON_BACK,
			JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_LEFT_STICK, JOY_BUTTON_RIGHT_STICK,
			JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]:
		_btn(b, false)

func _on_pressed(id: String) -> void:
	signals.append(id)

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	Pad.ensure_actions()
	_pad_tests()
	_cursor_tests()
	await _frame_test()
	print("test_gamepad: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails > 0 else 0)

func _pad_tests() -> void:
	var c := _make("stick_4")
	c.button_pressed.connect(_on_pressed)
	if not InputMap.has_action("test_a"):
		InputMap.add_action("test_a")
	c.set_map({"a": ["test_a"]})
	check("pad starts in touch mode", c.gamepad_active(), false)
	_btn(JOY_BUTTON_A, true)
	check("a gamepad button switches the pad to gamepad mode", c.gamepad_active(), true)
	c._process(0.016)
	check("A presses pad_a", c.is_down("a"), true)
	check("A presses the game's mapped action", Input.is_action_pressed("test_a"), true)
	ok("A emits button_pressed", signals.has("a"))
	_btn(JOY_BUTTON_A, false)
	c._process(0.016)
	check("A released", c.is_down("a"), false)
	check("mapped action released", Input.is_action_pressed("test_a"), false)
	# left stick: analog with a dead zone
	_axis(JOY_AXIS_LEFT_X, -1.0)
	c._process(0.016)
	ok("left stick moves left", c.get_vector("move").x < -0.9)
	_axis(JOY_AXIS_LEFT_X, 0.15)
	c._process(0.016)
	check("inside the dead zone = no move", c.get_vector("move"), Vector2.ZERO)
	_axis(JOY_AXIS_LEFT_X, 0.6)
	c._process(0.016)
	var mx: float = c.get_vector("move").x
	ok("half push is analog (%.2f)" % mx, mx > 0.3 and mx < 0.7)
	_axis(JOY_AXIS_LEFT_X, 0.0)
	# D-pad = move too
	_btn(JOY_BUTTON_DPAD_UP, true)
	c._process(0.016)
	ok("D-pad up moves up", c.get_vector("move").y < -0.9)
	_btn(JOY_BUTTON_DPAD_UP, false)
	c._process(0.016)
	check("D-pad let go", c.get_vector("move"), Vector2.ZERO)
	# right stick = aim, RT = fire, Start = pause, View = info
	_axis(JOY_AXIS_RIGHT_Y, 1.0)
	c._process(0.016)
	ok("right stick aims", c.get_vector("aim").y > 0.9)
	check("aim stick of a layout without a firing aim does not fire", c.is_down("fire"), false)
	_axis(JOY_AXIS_RIGHT_Y, 0.0)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	c._process(0.016)
	check("RT fires", c.is_down("fire"), true)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	c._process(0.016)
	check("RT let go", c.is_down("fire"), false)
	signals.clear()
	_btn(JOY_BUTTON_START, true)
	c._process(0.016)
	check("Start = pad_pause", c.is_down("pause"), true)
	ok("Start emits pause", signals.has("pause"))
	_btn(JOY_BUTTON_START, false)
	_btn(JOY_BUTTON_BACK, true)
	c._process(0.016)
	check("View = pad_info", c.is_down("info"), true)
	_btn(JOY_BUTTON_BACK, false)
	c._process(0.016)
	# a button held through a pause does not press again on resume
	_btn(JOY_BUTTON_B, true)
	c._process(0.016)
	check("B down", c.is_down("b"), true)
	c.release_all()
	c._process(0.016)
	check("B held through release_all stays up", c.is_down("b"), false)
	_btn(JOY_BUTTON_B, false)
	c._process(0.016)
	_btn(JOY_BUTTON_B, true)
	c._process(0.016)
	check("B pressed again after letting go", c.is_down("b"), true)
	_btn(JOY_BUTTON_B, false)
	c._process(0.016)
	# hidden parts ignore the gamepad as they ignore fingers
	c.set_hidden("x", true)
	_btn(JOY_BUTTON_X, true)
	c._process(0.016)
	check("hidden X ignores the gamepad", c.is_down("x"), false)
	_btn(JOY_BUTTON_X, false)
	c._process(0.016)
	# a touch brings the on-screen controller back
	var t := InputEventScreenTouch.new()
	t.index = 0
	t.pressed = true
	t.position = Vector2(5, 5)
	c._input(t)
	check("a touch shows the controller again", c.gamepad_active(), false)
	t.pressed = false
	c._input(t)
	# not shown = the pad leaves the gamepad alone
	c.visible = false
	_btn(JOY_BUTTON_A, true)
	c._process(0.016)
	check("hidden pad does not take the gamepad", c.gamepad_active(), false)
	_btn(JOY_BUTTON_A, false)
	c.free()
	_clear()
	# LB / RB / LT / stick clicks press their own actions; joy_map sends them to another part per game
	c = _make("stick_4")
	for pair in [[JOY_BUTTON_LEFT_SHOULDER, "lb"], [JOY_BUTTON_RIGHT_SHOULDER, "rb"], [JOY_BUTTON_LEFT_STICK, "ls"], [JOY_BUTTON_RIGHT_STICK, "rs"]]:
		_btn(pair[0], true)
		c._process(0.016)
		check("%s presses pad_%s" % [pair[1], pair[1]], c.is_down(pair[1]), true)
		_btn(pair[0], false)
		c._process(0.016)
		check("%s let go" % pair[1], c.is_down(pair[1]), false)
	_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	c._process(0.016)
	check("LT presses pad_lt", c.is_down("lt"), true)
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	c._process(0.016)
	check("LT let go", c.is_down("lt"), false)
	c.joy_map = {"lb": "x", "lt": "b"}
	_btn(JOY_BUTTON_LEFT_SHOULDER, true)
	c._process(0.016)
	check("joy_map: LB works as X", c.is_down("x"), true)
	check("joy_map: LB no longer presses pad_lb", c.is_down("lb"), false)
	_btn(JOY_BUTTON_X, true)
	_btn(JOY_BUTTON_LEFT_SHOULDER, false)
	c._process(0.016)
	check("X still held by the X button after LB lets go", c.is_down("x"), true)
	_btn(JOY_BUTTON_X, false)
	c._process(0.016)
	check("X let go", c.is_down("x"), false)
	_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	c._process(0.016)
	check("joy_map: LT works as B", c.is_down("b"), true)
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	c._process(0.016)
	c.free()
	_clear()
	# a layout without X still presses pad_x (as K L J I do on a keyboard)
	c = _make("stick_2")
	_btn(JOY_BUTTON_X, true)
	c._process(0.016)
	check("X on a 2-button layout presses pad_x", c.is_down("x"), true)
	_btn(JOY_BUTTON_X, false)
	c._process(0.016)
	check("pad_x let go", c.is_down("x"), false)
	c.free()
	_clear()
	# twin stick: the right stick aims and fires (like the touch aim stick)
	c = _make("dual_stick")
	_axis(JOY_AXIS_RIGHT_X, 1.0)
	c._process(0.016)
	check("twin-stick aim fires", c.is_down("fire"), true)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	c._process(0.016)
	check("twin-stick aim let go stops firing", c.is_down("fire"), false)
	c.free()
	_clear()

## Real frames, like a game: the game node (parent, so it runs before the pad) asks
## is_action_just_pressed in its _process. 0.51.0 pressed the actions in the pad's _process,
## a frame too late: Beached 2's A / B / X / Y never fired (owner, 2026-12-16).
func _frame_test() -> void:
	var gs := GDScript.new()
	gs.source_code = "extends Node\nvar seen := {}\nfunc _process(_d):\n\tfor a in [\"pad_a\", \"pad_b\", \"pad_x\", \"pad_y\"]:\n\t\tif Input.is_action_just_pressed(a): seen[a] = true\n"
	gs.reload()
	var game := Node.new()
	game.set_script(gs)
	root.add_child(game)
	var p: Dictionary = Prefs.DEFAULTS.duplicate()
	p["layout"] = "stick_4"
	var c: Control = Pad.new()
	c.prefs = p
	game.add_child(c)
	c.size = SIZE
	c._replace()
	for b in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y]:
		for down in [true, false]:
			var e := InputEventJoypadButton.new()
			e.device = DEV
			e.button_index = b
			e.pressed = down
			Input.parse_input_event(e)   # no flush: the main loop delivers it, as a real pad's would be
			for i in 3:
				await process_frame
	for a in ["pad_a", "pad_b", "pad_x", "pad_y"]:
		check("game sees %s just pressed (real frames)" % a, game.seen.get(a, false), true)
	game.free()
	_clear()

var clicks := 0

func _on_click() -> void:
	clicks += 1

class Backs extends Node:
	var n := 0
	func _notification(what: int) -> void:
		if what == NOTIFICATION_WM_GO_BACK_REQUEST:
			n += 1

func _cursor_tests() -> void:
	var cur: CanvasLayer = Cursor.new()
	root.add_child(cur)
	var b := Button.new()
	b.position = Vector2(100, 100)
	b.size = Vector2(200, 80)
	b.pressed.connect(_on_click)
	var holder := Control.new()
	holder.size = SIZE
	root.add_child(holder)
	holder.add_child(b)
	check("cursor starts off", cur.active(), false)
	_btn(JOY_BUTTON_A, true)
	_btn(JOY_BUTTON_A, false)
	check("a gamepad press turns the cursor on", cur.active(), true)
	cur._pos = Vector2(200, 140)
	cur._process(0.016)
	_btn(JOY_BUTTON_A, true)
	cur._process(0.016)
	_btn(JOY_BUTTON_A, false)
	cur._process(0.016)
	Input.flush_buffered_events()
	check("A taps the button under the cursor", clicks, 1)
	cur._pos = Vector2(600, 600)
	_btn(JOY_BUTTON_A, true)
	cur._process(0.016)
	_btn(JOY_BUTTON_A, false)
	cur._process(0.016)
	Input.flush_buffered_events()
	check("A elsewhere taps nothing", clicks, 1)
	# the stick moves the pointer
	var p0: Vector2 = cur._pos
	_axis(JOY_AXIS_LEFT_X, -1.0)
	cur._process(0.1)
	ok("left stick moves the pointer left", cur._pos.x < p0.x - 50.0)
	_axis(JOY_AXIS_LEFT_X, 0.1)
	var p1: Vector2 = cur._pos
	cur._process(0.1)
	check("dead zone keeps the pointer still", cur._pos, p1)
	_axis(JOY_AXIS_LEFT_X, 0.0)
	# a Pad on screen takes the gamepad from the cursor
	var pad := _make("stick_4")
	ok("a shown pad owns the gamepad", cur._gamepad_owned_elsewhere())
	pad.visible = false
	ok("a hidden pad does not", not cur._gamepad_owned_elsewhere())
	# Start pauses a Pad game: the pause menu hides the Pad while Start is still held. That press was the game's, not a "back"
	# (0.53.0: the pointer closed the menu again at once); let go and pressed again it is one
	var backs := Backs.new()
	root.add_child(backs)
	pad.visible = true
	_btn(JOY_BUTTON_START, true)
	cur._process(0.016)
	pad.visible = false
	cur._process(0.016)
	cur._process(0.016)
	check("Start held from the game is no back", backs.n, 0)
	_btn(JOY_BUTTON_START, false)
	cur._process(0.016)
	_btn(JOY_BUTTON_START, true)
	cur._process(0.016)
	check("Start pressed again is one", backs.n, 1)
	_btn(JOY_BUTTON_START, false)
	cur._process(0.016)
	# nor is an A held from the game a tap
	cur._pos = Vector2(200, 140)
	pad.visible = true
	_btn(JOY_BUTTON_A, true)
	cur._process(0.016)
	pad.visible = false
	cur._process(0.016)
	_btn(JOY_BUTTON_A, false)
	cur._process(0.016)
	Input.flush_buffered_events()
	check("A held from the game taps nothing", clicks, 1)
	_btn(JOY_BUTTON_A, true)
	cur._process(0.016)
	_btn(JOY_BUTTON_A, false)
	cur._process(0.016)
	Input.flush_buffered_events()
	check("the next A taps", clicks, 2)
	backs.free()
	pad.free()
	# a real mouse click hides the pointer (not on touch devices, where clicks come from touches)
	var m := InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_LEFT
	m.pressed = true
	cur._input(m)
	check("a real click hides the pointer", cur.active(), false)
	holder.free()
	cur.free()
	_clear()
