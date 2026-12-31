extends SceneTree

## Mini Racers with a gamepad (owner, 2026-12-28): right trigger = gas, left trigger = brake,
## A = handbrake (drift), X / B / Y = look back while held. Starts a real race in the game's own scene, fakes a controller and
## reads what reaches the kart (a first version only asked the Pad, and missed what the game did around it).
## Run it with APPDATA on an EMPTY folder, in a window (not headless), audio driver Dummy.

const GAME := "res://scenes/games/mini_racers/mini_racers.tscn"

var fails := 0
var g

func _btn(b: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = down
	Input.parse_input_event(e)

func _axis(a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = a
	e.axis_value = v
	Input.parse_input_event(e)

func _frames(n: int) -> void:
	for i in n:
		await process_frame

## What the player's kart is told: g(as) b(rake) d(rift).
func _state() -> String:
	var k = g.engine.kart(g.my_id)
	return ("g" if k.in_gas else "") + ("b" if k.in_brake else "") + ("d" if k.in_drift else "")

func check(label: String, want: String) -> void:
	await _frames(4)
	var got := _state()
	if got != want:
		fails += 1
		print("FAIL ", label, ": got '", got, "' want '", want, "'")
	else:
		print("ok   ", label)

func _initialize() -> void:
	_run()

func _run() -> void:
	g = load(GAME).instantiate()
	root.add_child(g)
	await _frames(4)
	if g.info:
		g.info.close()
	g.prefs.auto_gas = false
	g.start("race", 0)
	if g.home.is_home_visible():
		g.home.hide_home()
	await _frames(10)
	print("started: ", g.started, "  home: ", g.home.is_home_visible(), "  mode: ", g.mode)
	print("pad: ", g.pad, "  has joy_map: ", g.pad != null and "joy_map" in g.pad, "  map: ", g.pad.joy_map if g.pad != null else null,
		"  visible: ", g.pad != null and g.pad.is_visible_in_tree())
	g.engine.t = 1.0       # past the countdown
	await check("nothing held", "")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await check("right trigger = gas", "g")
	_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await check("both triggers = gas + brake", "gb")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await check("left trigger = brake", "b")
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	_btn(JOY_BUTTON_A, true)
	await check("A = handbrake (drift)", "d")
	_btn(JOY_BUTTON_A, false)
	for b in [JOY_BUTTON_X, JOY_BUTTON_B, JOY_BUTTON_Y]:
		_btn(b, true)
		await _frames(4)
		var back: bool = g.world.cams[0].back
		var also := _state()
		_btn(b, false)
		await _frames(4)
		if not back or also != "" or g.world.cams[0].back:
			fails += 1
			print("FAIL button ", b, " = look back while held: ", back, ", also '", also, "', after it ", g.world.cams[0].back)
		else:
			print("ok   button ", b, " = look back")
	_axis(JOY_AXIS_LEFT_X, 1.0)
	await _frames(4)
	if g.engine.kart(g.my_id).in_steer < 0.9:
		fails += 1
		print("FAIL the left stick steers: ", g.engine.kart(g.my_id).in_steer)
	_axis(JOY_AXIS_LEFT_Y, -1.0)
	_axis(JOY_AXIS_LEFT_X, 0.0)
	await check("stick up does not drive with a gamepad", "")
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	# An app whose Pad takes no button map (it turns A B X Y into gas, brake, drift, look back by itself): the same
	# buttons all the same, because the game reads the gamepad too.
	g._pad_maps = false
	g.pad.joy_map = {}
	await _frames(3)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await check("old app: right trigger = gas", "g")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await check("old app: left trigger = brake", "b")
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	_btn(JOY_BUTTON_A, true)
	await check("old app: A = handbrake, not gas", "d")
	_btn(JOY_BUTTON_A, false)
	_btn(JOY_BUTTON_B, true)
	await check("old app: B does not brake", "")
	if not g.world.cams[0].back:
		fails += 1
		print("FAIL old app: B = look back")
	_btn(JOY_BUTTON_B, false)
	_btn(JOY_BUTTON_X, true)
	await check("old app: X does not drift", "")
	_btn(JOY_BUTTON_X, false)
	await _frames(3)
	print("test_mini_racers_gamepad: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails > 0 else 0)
