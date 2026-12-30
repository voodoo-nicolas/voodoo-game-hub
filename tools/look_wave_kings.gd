extends SceneTree

## Pictures of Wave Kings for judging its look (not a test). Needs a window.
##   ... --script res://tools/look_wave_kings.gd -- <out folder> close racer,marlin,1f7bff comet,skate,ff7a14      boats close up
##   ... --script res://tools/look_wave_kings.gd -- <out folder> ride:12 4,12,30 [skull] [top] [weak] [fps]      a race on course 12
##   ... --script res://tools/look_wave_kings.gd -- <out folder> tricks 0,1,2                                      a trick from the side
##   ... --script res://tools/look_wave_kings.gd -- <out folder> at:6 fall,ramp,can,rock,whirl,check               just before each of these
## ride: course number, then the seconds at which to take a picture; prints how long the world took to build and what a
## frame costs. "top" adds a picture from above; "weak" draws it as the game does on a weak chip.
const World := preload("res://scripts/games/wave_kings/wave_kings_world.gd")
const Eng := preload("res://scripts/games/wave_kings/wave_kings_engine.gd")
const LOOKS := [["marlin", "racer", "1f7bff"], ["skate", "comet", "ff7a14"], ["wasp", "robot", "ffcc14"], ["bolt", "ninja", "e5322a"], ["shark", "cowboy", "35c13a"], ["duck", "astro", "9a45e6"]]
const KIND := {"marlin": "speed", "varnish": "speed", "shark": "speed", "gold": "speed", "skate": "hydro", "bolt": "hydro", "bones": "hydro", "wasp": "jet", "bull": "jet", "duck": "jet"}

func _initialize() -> void:
	_go()

func _shot(path: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("SHOT ", path.get_file(), " at ", Time.get_ticks_msec())

func _go() -> void:
	var args := OS.get_cmdline_user_args()
	if args[1] == "close":
		await _close(args)
	elif args[1] == "tricks":
		await _tricks(args)
	elif args[1].begins_with("at:"):
		await _spots(args)
	else:
		await _ride(args)
	print("SHOT done")
	quit()

func _world(args: PackedStringArray):
	var w := World.new()
	if "skull" in args:
		w.skin = "voodoo"
	root.add_child(w)
	if "weak" in args:
		root.msaa_3d = Viewport.MSAA_DISABLED
		root.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		root.scaling_3d_scale = 0.7
	return w

func _race(w, ti: int, n: int = 6):
	var e = Eng.new()
	e.setup(ti, 1, 1, n == 1, n, 3, {"types": LOOKS.map(func(q): return KIND[q[0]])})
	w.looks = {}
	for i in n:
		w.looks[i] = {"boat": LOOKS[i][0], "rider": LOOKS[i][1], "col": Color(LOOKS[i][2]), "shine": false, "trail": "none"}
	w.load_race(e)
	return e

func _ride(args: PackedStringArray) -> void:
	var w = _world(args)
	await process_frame
	for ti in args[1].get_slice(":", 1).split(","):
		var t0 := Time.get_ticks_msec()
		var e = _race(w, int(ti))
		w.add_camera(0).make_current()
		var t1 := Time.get_ticks_msec()
		await process_frame
		await process_frame
		print("SHOT built ", t1 - t0, " first two frames ", Time.get_ticks_msec() - t1)
		e.t = -0.02
		var costs: Array = []
		for at in args[2].split(","):
			while e.t < float(at):
				if e.t > 0.2:
					e.boat(0).human = false
				e.step(1.0 / 60.0)
				e.events.clear()
				if float(at) - e.t < 3.0:       # the wakes want their last seconds
					for v in w.boats:
						v.sync(e.boat(v.id), 1.0 / 60.0)
					w.clock += 1.0 / 60.0
			w.snap_cameras()
			for q in 30:
				e.step(1.0 / 60.0)
				e.events.clear()
				w.update(1.0 / 60.0)
				if q % 10 == 0:
					await process_frame
			if "fps" in args:
				DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
				var a := Time.get_ticks_usec()
				for q in 20:
					await process_frame
				costs.append(snappedf((Time.get_ticks_usec() - a) / 20000.0, 0.1))
			await _shot("%s/ride_%s_%s.png" % [args[0], ti, at])
		print("course %s: built in %d ms, frame ms %s, draws %d, triangles %d" % [ti, t1 - t0, costs, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		if "top" in args:
			var cam: Camera3D = root.get_camera_3d()
			var tr: Dictionary = e.track
			var p: Vector3 = tr.pos[int(tr.fin) / 3]
			cam.look_at_from_position(p + Vector3(-90, 95, 120), p, Vector3.UP)
			w.sea.update(e.t)
			await _shot("%s/ride_%s_top.png" % [args[0], ti])

func _spots(args: PackedStringArray) -> void:
	var w = _world(args)
	await process_frame
	var ti := int(args[1].get_slice(":", 1))
	var e = _race(w, ti, 1)
	w.add_camera(0).make_current()
	var b = e.boat(0)
	var tr: Dictionary = e.track
	for want in args[2].split(","):
		var list: Array = {"fall": tr.falls, "ramp": tr.ramps, "can": tr.nitro, "rock": tr.rocks, "whirl": tr.whirls, "check": Array(tr.checks).map(func(c): return {"i": c})}[want.get_slice("*", 0)]
		var k := int(want.get_slice("*", 1)) if "*" in want else 0
		if k >= list.size():
			print("SHOT no ", want)
			continue
		var i: int = list[k].i
		for back in [38.0, 9.0]:
			e._put(b, i - back - 24.0, 0.0)
			b.vel = b.fwd() * 24.0
			b.human = false
			e.t = maxf(e.t, 1.0)
			w.snap_cameras()
			for q in 60:
				e.step(1.0 / 60.0)
				w.update(1.0 / 60.0)
				if q % 12 == 0:
					await process_frame
			await _shot("%s/at_%d_%s_%d.png" % [args[0], ti, want.replace("*", ""), int(back)])

func _tricks(args: PackedStringArray) -> void:
	var w = _world(args)
	await process_frame
	var e = _race(w, 0, 1)
	var cam := Camera3D.new()
	cam.fov = 40.0
	root.add_child(cam)
	cam.make_current()
	w.sea.still(cam)
	var b = e.boat(0)
	for k in args[2].split(","):
		for part in 4:
			b.air = true
			b.air_t = 0.8
			b.pos = Vector2(e.track.pos[60].x, e.track.pos[60].z)
			b.y = e.track.pos[60].y + 4.0
			b.pitch = 0.12
			b.trick = int(k)
			b.trick_dir = 1.0
			for q in 24:
				b.trick_t = float(Eng.TRICKS[int(k)][1]) * (0.2 + 0.2 * part)
				w.update(1.0 / 60.0)
			var c := Vector3(b.pos.x, b.y + 0.6, b.pos.y)
			var side := Vector3(-sin(b.a), 0, cos(b.a))
			cam.look_at_from_position(c + side * 9.0 - Vector3(cos(b.a), 0, sin(b.a)) * 6.0 + Vector3(0, 1.6, 0), c)
			w.sea.update(1.0)
			await _shot("%s/trick_%s_%d.png" % [args[0], k, part])

func _close(args: PackedStringArray) -> void:
	var w = _world(args)
	await process_frame
	for i in range(2, args.size()):
		var q := args[i].split(",")
		if q.size() < 3:
			continue
		w.preview(q[1], Color(q[2]), {"rider": q[0]})
		var cam: Camera3D = root.get_camera_3d()
		var k := 0
		for v in [[0.75, Vector3(0, 3.0, -10.2)], [2.5, Vector3(0, 3.4, -10.2)]]:
			w._preview.rotation.y = v[0]
			cam.look_at_from_position(v[1], Vector3(0, 0.55, 0))
			await _shot("%s/close_%s_%d.png" % [args[0], q[1], k])
			k += 1
