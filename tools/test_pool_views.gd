extends SceneTree

## Pool's three views and the finger (2026-12-30), about 40 s:
##   python tools/solo_run.py "" res://tools/test_pool_views.gd <out_dir> --size 405x720 --timeout 90
## (and --size 1280x720 for the wide layout). Prints "SOLO OK" or "SOLO FAIL: ...".

const Engine_ = preload("res://scripts/games/pool/pool_engine.gd")

var fails := 0
var g: Control

func _initialize() -> void:
	_run()

func ok(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		print("SOLO FAIL: ", what)

func _wait(n: int) -> void:
	for i in n:
		await process_frame

## Lets the camera arrive.
func _settle() -> void:
	g.world.snap()
	await _wait(3)

func _button(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	g._on_field_input(e)

func _drag(from: Vector2, to: Vector2) -> void:
	_button(from, true)
	for i in 12:
		var m := InputEventMouseMotion.new()
		m.position = from.lerp(to, (i + 1) / 12.0)
		m.relative = (to - from) / 12.0
		g._on_field_input(m)
	_button(to, false)

func _run() -> void:
	await _wait(3)
	change_scene_to_file("res://scenes/games/pool/pool.tscn")
	await _wait(4)
	g = current_scene
	ok(g.view == "cue", "a new player starts behind the cue")
	seed(3)
	g.home.play_now(g._new_game.bind(-1))
	await _wait(3)
	ok(g.world.built and g.opener.ready_, "a game that starts early finds the hall built")
	var mid: Vector2 = g.field.size / 2.0

	# the whole table is on the free part of the screen, and finger -> table -> finger agrees
	for v in ["stand", "top"]:
		g._set_view(v)
		await _settle()
		var area := Rect2(Vector2.ZERO, g.field.size).grow(2.0)
		for x in [0.0, Engine_.W]:
			for y in [0.0, Engine_.H]:
				ok(area.has_point(g._to_screen(Vector2(x, y))), "%s: corner %d, %d on screen" % [v, x, y])
		var p := Vector2(140, 620)
		ok(g._to_world(g._to_screen(p)).distance_to(p) < 2.0, "%s: the finger lands where it points" % v)
		_drag(g._to_screen(Vector2(250, 500)), g._to_screen(Vector2(400, 300)))
		var want: float = (Vector2(400, 300) - g.engine.balls[0].p).angle()
		ok(absf(wrapf(g.aim - want, -PI, PI)) < 0.02, "%s: the cue points at the finger" % v)
		var spot := Vector2(330, 900)
		_drag(g._to_screen(g.engine.balls[0].p), g._to_screen(spot))
		ok((g.engine.balls[0].p as Vector2).distance_to(spot) < 4.0, "%s: the white ball goes where it is dragged" % v)
		g.engine.place_cue(Vector2(250, 820))

	# behind the cue: the white ball is always in view, from every spot and in every direction
	g._set_view("cue")
	g.engine.ball_in_hand = false
	for at in [Vector2(250, 820), Vector2(13, 13), Vector2(487, 987), Vector2(13, 500), Vector2(250, 13)]:
		g.engine.balls[0].p = at
		for k in 6:
			g.aim = TAU * k / 6.0
			g.world.pitch = [g.PITCH_LOW, 0.35, g.PITCH_HIGH][k % 3]
			await _settle()
			var s: Vector2 = g._to_screen(at)
			ok(Rect2(Vector2.ZERO, g.field.size).has_point(s) and absf(s.x + g.field.global_position.x - g.size.x / 2.0) < 3.0, "white ball in the middle of the view: %s, aim %d" % [at, k])
			ok(g.world.cam.global_position.y > 0.1, "the camera stays above the rails")
			ok(g.world.cue.visible, "the cue is there")
			var far: Vector2 = at + Vector2.RIGHT.rotated(g.aim) * 150.0
			ok(g._to_screen(far).y < s.y and absf(g._to_screen(far).x - s.x) < 3.0, "the shot goes straight up the screen")
	g.world.pitch = 0.35
	g.engine.balls[0].p = Vector2(250, 820)
	g.aim = -PI / 2.0
	await _settle()
	var a: float = g.aim
	_drag(mid, mid + Vector2(120, 6))
	ok(g.aim > a + 0.02 and is_equal_approx(g.world.pitch, 0.35), "dragging right turns the cue right and leaves the camera's height")
	a = g.aim
	_drag(mid, mid + Vector2(-5, -90))
	ok(is_equal_approx(g.aim, a) and g.world.pitch > 0.36, "dragging up raises the camera and leaves the aim")
	g.aim = -PI / 2.0
	g.world.pitch = 0.35
	await _settle()
	var target := Vector2(300, 560)
	var px: Vector2 = g._to_screen(target)
	_button(px, true)
	_button(px, false)
	ok(absf(wrapf(g.aim - (target - Vector2(250, 820)).angle(), -PI, PI)) < 0.03, "a tap points the cue at that spot")

	# ball in hand after a foul: the whole table first, then down behind the ball once aimed
	g.engine.break_shot = false
	g.engine.ball_in_hand = true
	g._start_turn()
	await _wait(2)
	ok(g.world.stage == "place", "ball in hand shows the whole table")
	await _settle()
	_drag(g._to_screen(g.engine.balls[0].p), g._to_screen(Vector2(120, 700)))
	ok((g.engine.balls[0].p as Vector2).distance_to(Vector2(120, 700)) < 4.0, "the ball in hand is put down there")
	_drag(g._to_screen(Vector2(250, 300)), g._to_screen(Vector2(250, 250)))
	await _wait(2)
	ok(g.world.stage == "aim", "aiming brings the camera down behind the ball")

	# the view is remembered; the button goes round
	for v in ["stand", "top", "cue"]:
		g.view_btn.pressed.emit()
		ok(g.view == v and g.world.mode == v, "the camera button: " + v)
	g._set_view("top")
	var look: Dictionary = g.SaveUtil.read(g.LOOK_PATH)
	ok(look.get("view", "") == "top" and look.has("cue") and look.has("pitch"), "the view is saved")

	# a full game of shots: every ball shown is where the rules have it, potted ones go away
	g._set_view("cue")
	g._new_game(-1)
	var potted := 0
	for shot in 8:
		if g.engine.winner >= 0 or not g.started:
			break
		var c: Array = g.engine.candidates(g.engine.turn)
		g._shoot(c[0].dir if not c.is_empty() else Vector2(0.03, -1).normalized(), 0.95 if c.is_empty() else c[0].power)
		var guard := 0
		while g.phase == "roll" and guard < 3000:
			guard += 1
			g._process(0.04)
		for i in 30:
			g._show_world(0.04)
		for b in g.engine.balls:
			var n: MeshInstance3D = g.world.balls[b.n]
			ok(n.visible == b.in, "ball %d shown or gone" % b.n)
			if b.in:
				ok(n.position.distance_to(g.world.w3(b.p, g.world.BALL)) < 0.002, "ball %d in its place" % b.n)
			else:
				potted += 1
	print("VIEW potted seen: ", potted)
	await _wait(3)
	g.home.pause()
	g.opener.extra = 0               # a change of view draws on for a moment
	await _wait(6)
	ok(g.opener.vp.render_target_update_mode == SubViewport.UPDATE_DISABLED, "nothing is drawn in 3D while paused")
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)
