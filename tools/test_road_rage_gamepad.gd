extends SceneTree

## Road Rage with a gamepad (owner, 2026-12-28): right trigger = gas, left trigger = brake,
## A = handbrake (drift), X / B / Y = item. Fakes a controller on the shared Pad wearing the game's own map.
##   python -c "import sys; sys.path.insert(0,'tools'); import hub; print(hub.run_godot('--script','res://tools/test_road_rage_gamepad.gd')[1])"
## Writes no saves.

const Pad = preload("res://scripts/common/pad/pad_controller.gd")
const Prefs = preload("res://scripts/common/pad/pad_prefs.gd")
const Game = preload("res://scripts/games/road_rage/road_rage_game.gd")

var fails := 0
var pad: Control

func _btn(b: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _axis(a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = a
	e.axis_value = v
	Input.parse_input_event(e)
	Input.flush_buffered_events()

## Which of gas / brake / drift / item are held, as "a b x y" letters.
func _held() -> String:
	var s := ""
	for id in ["a", "b", "x", "y"]:
		if pad.is_down(id):
			s += id
	return s

func check(label: String, want: String) -> void:
	pad._joy_poll()
	var got := _held()
	if got != want:
		fails += 1
		print("FAIL ", label, ": got '", got, "' want '", want, "'")

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	Pad.ensure_actions()
	var p: Dictionary = Prefs.DEFAULTS.duplicate()
	p["layout"] = "stick_4"
	pad = Pad.new()
	pad.prefs = p
	root.add_child(pad)
	pad.size = Vector2(1280, 720)
	pad._replace()
	pad.joy_map = Game.JOY_MAP.duplicate()
	check("nothing held", "")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	check("right trigger = gas", "a")
	_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	check("both triggers = gas + brake", "ab")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	check("left trigger = brake", "b")
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	_btn(JOY_BUTTON_A, true)
	check("A = handbrake (drift)", "x")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	check("gas + A = drift at speed", "ax")
	_btn(JOY_BUTTON_A, false)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	for b in [JOY_BUTTON_X, JOY_BUTTON_B, JOY_BUTTON_Y]:
		_btn(b, true)
		check("button %d = item" % b, "y")
		_btn(b, false)
	check("all let go", "")
	_axis(JOY_AXIS_LEFT_X, 1.0)
	pad._joy_poll()
	if pad.get_vector("move").x < 0.9:
		fails += 1
		print("FAIL the left stick steers")
	_axis(JOY_AXIS_LEFT_X, 0.0)
	print("test_road_rage_gamepad: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails > 0 else 0)
