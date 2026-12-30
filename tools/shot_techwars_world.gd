extends SceneTree

## Pictures of the TechWars 3D world without the hub (run by tools/techwars_lab.py).
## Steps: q0 q1 q2 (quality) · skull · zone0..zone4 (build that place) · lineup, bosses, arms (robots side by side) ·
## poster (the Landing's picture) · cards (one picture a place for the menus) ·
## view (from the cockpit) · walk (3 s of a fight) · fight (robots near) · up (over the field) · boom · lance · speed

var out := ""
var world
var engine
var quality := 1
var skin := "classic"
var zone := 0
var no := 0

var alive := 0
var was := 0
var still := 0

## A script fault ends a coroutine without a word: stop after 20 s in which nothing happened.
func _process(_dt: float) -> bool:
	still = still + 1 if alive == was else 0
	was = alive
	if Time.get_ticks_msec() - alive > 20000 and still > 100:   # frames too: one frame that builds shaders can take long
		print("ERROR: stuck, stopped")
		quit(1)
	return false

func _initialize() -> void:
	alive = Time.get_ticks_msec()
	for f in ["look", "build", "fx", "robot", "world"]:
		var g = load("res://scripts/games/techwars/techwars_%s.gd" % f)
		if g == null or not g.can_instantiate():
			quit(1)
			return
	out = OS.get_cmdline_user_args()[0]
	_run(OS.get_cmdline_user_args()[1].split(","))

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _shot(nm: String) -> void:
	no += 1
	alive = Time.get_ticks_msec()
	await _wait(2)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join("%02d_%s.png" % [no, nm]))
	print("SHOT ", nm)

func _build(arms: Array = ["autocannon", "missiles"], mission: int = -1) -> void:
	var W = load("res://scripts/games/techwars/techwars_world.gd")
	var E = load("res://scripts/games/techwars/techwars_engine.gd")
	if world != null:
		world.queue_free()
		await _wait(2)
	engine = E.new()
	engine.begin(mission, zone, 1, 11 + zone, arms, {})
	world = W.new()
	root.add_child(world)
	world.build(engine, skin, quality, W.Data.PAINTS[0])
	var t := Time.get_ticks_msec()
	var worst := 0
	while true:
		var a := Time.get_ticks_msec()
		var go: bool = world.build_step()
		worst = maxi(worst, Time.get_ticks_msec() - a)
		if not go:
			break
	print("TIME build %d ms, longest step %d ms" % [Time.get_ticks_msec() - t, worst])
	world.cam.make_current()
	world.sync(0.016)
	await _wait(3)

func _go(secs: float, act: Callable = Callable()) -> void:
	var dt := 1.0 / 30.0
	for i in int(secs / dt):
		if act.is_valid():
			act.call()
		world.show_events(engine.step(dt))
		world.sync(dt)
		if i % 3 == 0:
			await process_frame

func _place(kind: String, p: Vector3, yaw: float) -> Dictionary:
	var r: Dictionary = engine._spawn(kind, p)
	r.pos = p + Vector3(0, 8.0 if kind == "drone" else 0.0, 0)
	r.state = "walk"
	r.yaw = yaw
	return r

func _look(p: Vector3) -> void:
	var d: Vector3 = p - engine.eye()
	engine.yaw = atan2(-d.x, -d.z)
	engine.pitch = atan2(d.y, Vector2(d.x, d.z).length())

func _run(steps: Array) -> void:
	await _wait(2)
	root.msaa_3d = Viewport.MSAA_2X
	for s in steps:
		alive = Time.get_ticks_msec()
		match str(s):
			"q0", "q1", "q2":
				quality = int(str(s).right(1))
			"skull":
				skin = "voodoo"
			"z0", "z4":
				zone = int(str(s).right(1))
			"zone0", "zone1", "zone2", "zone3", "zone4":
				zone = int(str(s).right(1))
				await _build()
				await _shot("%s_start" % s)
			"lineup", "bosses":
				await _build()
				engine.robots.clear()
				var list: Array = ["skitter", "grunt", "lancer", "warden", "brute", "turret", "drone"] if s == "lineup" else ["king", "claw", "furnace", "widow", "foreman", "ace"]
				var step := 4.4 if s == "lineup" else 13.0
				for i in list.size():
					var r := _place(list[i], Vector3((i - (list.size() - 1) * 0.5) * step, 0, 60), PI + 0.45)
					r.sees = true
					if list[i] == "drone":
						r.pos.y = 5.0
				world.free_cam = true
				world.hands.visible = false
				world.cam.position = Vector3(0, 3.6, 60 + (17 if s == "lineup" else 44))
				if s == "bosses":
					world.cam.position.y = 9.0
				world.cam.rotation = Vector3(-0.02, 0, 0)
				world.cam.fov = 60
				for i in 12:
					world.sync(0.05)
				await _shot(str(s))
				world.hands.visible = true
				world.free_cam = false
			"arms":
				for a in [["autocannon", "missiles"], ["scatter", "flamer"], ["railgun", "beam"], ["plasma", "mortar"]]:
					await _build(a)
					await _shot("arms_" + a[0])
			"poster":
				await _build()
				engine.robots.clear()
				world.free_cam = true
				world.hands.visible = false
				var o: Vector3 = engine.pos
				var suit = world.Robot.new()
				world.add_child(suit)
				suit.setup("hero", world.look, quality > 1, Color(world.paint.col), Color(world.paint.trim))
				suit.position = o + Vector3(-2.5, 0, -6.4)
				suit.rotation.y = -0.55
				suit.j.arm_r.rotation.x = 0.80
				suit.j.arm_l.rotation.x = 0.35
				suit.j.arm_l.rotation.z = -0.12
				for q in [["king", 9.0, -62.0], ["grunt", 2.0, -26.0], ["skitter", 6.0, -19.0], ["brute", 13.0, -36.0]]:
					var r := _place(q[0], o + Vector3(q[1], 0, q[2]), PI + 0.1)
					r.sees = true
				var dn := _place("drone", o + Vector3(7, 0, -30), PI)
				dn.pos.y = 11.0
				world.cam.position = o + Vector3(1.4, 1.15, 1.2)
				world.cam.rotation = Vector3(0.20, 0.03, 0)
				world.cam.fov = 56
				for i in 16:
					world.sync(0.05)
				world.fx.boom(o + Vector3(15, 2.0, -46), 7.0)
				for i in 4:
					world.sync(0.05)
				await _shot("poster")
				suit.queue_free()
				world.free_cam = false
				world.hands.visible = true
			"cards":
				for z in 5:
					zone = z
					await _build()
					engine.robots.clear()
					world.free_cam = true
					world.hands.visible = false
					var o: Vector3 = engine.pos
					var who: Array = [["grunt", "skitter"], ["warden", "drone"], ["brute", "turret"], ["lancer", "grunt"], ["ace", "brute"]][z]
					for i in 2:
						var r := _place(who[i], o + Vector3([-8.0, -1.0][i], 0, [-17.0, -31.0][i]), PI + [0.5, 0.2][i])
						r.sees = true
						if who[i] == "drone":
							r.pos.y = 8.0
					world.cam.position = o + Vector3(1.0, 6.5, 3.0)
					world.cam.rotation = Vector3(-0.03, 0.10, 0)
					world.cam.fov = 62
					for i in 14:
						world.sync(0.05)
					await _shot("card%d" % z)
				world.free_cam = false
				world.hands.visible = true
			"view":
				_look(Vector3(0, 4, 0))
				world.sync(0.03)
				await _shot("view")
			"up":
				world.free_cam = true
				world.hands.visible = false
				world.cam.position = Vector3(70, 75, 120)
				world.cam.look_at(Vector3(0, 0, 0))
				world.sync(0.03)
				await _shot("up")
				world.free_cam = false
				world.hands.visible = true
			"fight":
				engine.robots.clear()
				engine.yaw = 0.0
				var f := Vector3(0, 0, -1)
				var a: Vector3 = engine.pos + f * 22.0
				var sd := Vector3(1, 0, 0)
				_place("grunt", a, 0)
				_place("brute", a + sd * 7.0 + f * 8.0, 0)
				_place("skitter", a - sd * 5.0 - f * 6.0, 0)
				_place("lancer", a - sd * 9.0 + f * 12.0, 0)
				_look(a + Vector3(0, 3, 0))
				await _go(1.2, func(): engine.trigger = [true, false])
				await _shot("fight")
				engine.trigger = [true, true]
				await _go(0.5)
				await _shot("fight2")
				engine.trigger = [false, false]
				await _go(0.6)
				await _shot("fight3")
			"boom":
				for r in engine.robots.duplicate():
					if r.state != "dead":
						engine._harm(r, "core", 9999.0, engine.middle(r))
				await _go(0.25)
				await _shot("boom")
				await _go(1.0)
				await _shot("boom_later")
			"lance":
				engine.robots.clear()
				engine.yaw = 0.0
				var r := _place("lancer", engine.pos + Vector3(3, 0, -26), PI)
				r.sees = true
				_look(engine.middle(r))
				engine._begin(r, "lance", 1.0)
				await _go(0.8)
				await _shot("lance_aim")
				await _go(0.25)
				await _shot("lance")
			"speed":
				var n := 0
				var t0 := Time.get_ticks_usec()
				var cpu := 0
				while Time.get_ticks_usec() - t0 < 5000000:
					var a := Time.get_ticks_usec()
					engine.look(0.004, 0)
					world.show_events(engine.step(0.033))
					world.sync(0.033)
					cpu += Time.get_ticks_usec() - a
					n += 1
					await process_frame
				print("TIME speed q%d: %.1f frames a second, own work %.2f ms a frame, %d draw calls" % [quality, n / 5.0, cpu / 1000.0 / n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	quit()
