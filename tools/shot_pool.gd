extends SceneTree

## Pool's 3D look (needs a window; runs on the hidden desktop):
##   python tools/solo_run.py "" res://tools/shot_pool.gd <out_dir> [skull] [es] [big] [menus | quick | cold | leave] --size 405x720 --timeout 120
## Pictures of the three views, a shot rolling, a pot, ball in hand, the menus' look; the frame time of each view.

var out := ""
var g: Control

func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	_run()

func _wait(secs: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(secs * 1000.0):
		await process_frame

func _shot(n: String) -> void:
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(out.path_join(n + ".png"))
	print("SHOT ", n)

func _pace(n: String) -> void:
	var t := Time.get_ticks_usec()
	for i in 40:
		await process_frame
	print("VIEW %s: %.1f ms a frame" % [n, (Time.get_ticks_usec() - t) / 40000.0])

func _click(at: Vector2, to = null) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = at
	g._on_field_input(e)
	if to != null:
		for i in 10:
			var m := InputEventMouseMotion.new()
			m.position = at.lerp(to, (i + 1) / 10.0)
			m.relative = (to - at) / 10.0
			g._on_field_input(m)
	var u := InputEventMouseButton.new()
	u.button_index = MOUSE_BUTTON_LEFT
	u.pressed = false
	u.position = at if to == null else to
	g._on_field_input(u)

func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	await _wait(0.5)      # the app picks its own language first
	root.get_node("Lang").set_language("es" if "es" in args else "en")
	if "big" in args:
		root.get_node("Settings").set_text_size(2)
	change_scene_to_file("res://scenes/games/pool/pool.tscn")
	await _wait(1.0)
	g = current_scene
	if "early" in args:     # closing the app during the intro film, nothing 3D built
		g.opener.set_process(false)
		await _wait(1.0)
		print("VIEW intro on: %s, quitting at %d ms" % [g.opener._intro_on(), Time.get_ticks_msec()])
		quit()
		return
	if "cold" in args:      # the very first start, a player in a hurry: how long do the steps take?
		g.opener.set_process(false)
		while "after" in args and g.opener._intro_on():
			await process_frame
		print("VIEW intro on: %s" % g.opener._intro_on())
		var worst := 0
		var steps := 0
		var all := Time.get_ticks_msec()
		var more := true
		while more:
			var t1 := Time.get_ticks_msec()
			more = g.world.warm_step()
			await process_frame
			await process_frame
			var ms := Time.get_ticks_msec() - t1
			if ms > 250:
				print("VIEW step %d took %d ms" % [steps, ms])
			worst = maxi(worst, ms)
			steps += 1
		print("VIEW quitting at %d ms" % Time.get_ticks_msec())
		print("VIEW %d steps in %d ms, longest %d ms" % [steps, Time.get_ticks_msec() - all, worst])
		quit()
		return
	if "half" in args:      # closing the app while the hall is still being built, with that many groups still to come
		var left := int(args[args.find("half") + 1])
		while g.world._todo.size() + g.world._warm.size() > left or not g.world._todo.is_empty():
			await process_frame
		print("VIEW leaving half built at %d ms, %d groups to go" % [Time.get_ticks_msec(), g.world._warm.size()])
		quit()
		return
	var t0 := Time.get_ticks_msec()
	while not g.opener.ready_ and Time.get_ticks_msec() - t0 < 30000:
		await process_frame
	if "leave" in args:     # closing the app on the Landing
		print("VIEW leaving from the Landing at %d ms, hall ready: %s" % [Time.get_ticks_msec(), g.opener.ready_])
		quit()
		return
	print("VIEW hall ready after %d ms" % (Time.get_ticks_msec() - t0))
	if "skull" in args:
		g._set_skin("voodoo")
	seed(4)
	g.home.play_now(g._new_game.bind(-1))
	g.engine.reset(7)
	await _wait(1.0)
	await _shot("1_cue")
	await _pace("cue")
	g._set_view("stand")
	await _wait(1.2)
	await _shot("2_stand")
	await _pace("stand")
	g._set_view("top")
	await _wait(1.2)
	await _shot("3_top")
	await _pace("top")
	if "menus" in args:
		g.home._show_options()
		await _wait(0.6)
		await _shot("m_options")
		g.home._show_overlay(null, "info")
		await _wait(0.6)
		await _shot("m_howto")
		quit()
		return
	if "quick" in args:
		quit()
		return
	g._set_view("cue")
	await _wait(1.0)
	g._shoot(Vector2(0.03, -1).normalized(), 1.0)
	await _wait(0.12)
	await _shot("4_hit")
	await _wait(1.0)
	await _shot("5_roll")
	var guard := 0
	while g.phase == "roll" and guard < 4000:
		guard += 1
		g._process(0.03)
	# a plain pot into a corner, seen going in
	g.engine.ball_in_hand = false
	g.engine.balls[0].p = Vector2(200, 330)
	g.engine.balls[0].in = true
	var n: int = -1
	for b in g.engine.balls:
		if b.n != 0 and b.n != 8 and b.in and n < 0:
			n = b.n
	g.engine.balls[n].p = Vector2(110, 180)
	g._start_turn()
	var a: Vector2 = g.engine.balls[0].p
	_click(g._to_screen(Vector2(100, 160)))
	g.aim = (Vector2(110, 180) + Vector2(110, 180).normalized() * 25.0 - a).angle()
	await _wait(1.0)
	await _shot("6_aim")
	g._on_shoot()
	for i in 60:
		await process_frame
		if not g.engine.balls[n].in:
			break
	await _shot("7_pot")
	guard = 0
	while g.phase == "roll" and guard < 4000:
		guard += 1
		g._process(0.03)
	g.engine.ball_in_hand = true
	g._start_turn()
	await _wait(1.2)
	await _shot("8_in_hand")
	g.world.pitch = 0.9
	g.placing = false
	await _wait(1.0)
	await _shot("9_high")
	quit()
