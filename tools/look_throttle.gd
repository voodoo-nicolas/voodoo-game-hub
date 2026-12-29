extends SceneTree

## Pictures of Throttle for judging its look (not a test). Needs a window.
##   ... --script res://tools/look_throttle.gd -- <out folder> racer,ridge,ff7a14 comet,volt,1f7bff      close-ups of rider + bike
##   ... --script res://tools/look_throttle.gd -- <out folder> tricks 6,7,8                              every trick (or these) from the side
##   ... --script res://tools/look_throttle.gd -- <out folder> feat:4 gorge,run,climb weak               a rider on each kind of ground
##   ... --script res://tools/look_throttle.gd -- <out folder> ride:15 4,12,30,55 [skull] [top] [drops the frame limit: fps]
## ride: course number, then the seconds at which to take a picture; prints how long the world took to build and what a
## frame costs. "top" adds a picture from above.
const World := preload("res://scripts/games/throttle/throttle_world.gd")
const Eng := preload("res://scripts/games/throttle/throttle_engine.gd")

func _initialize() -> void:
	_go()

func _shot(path: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("SHOT ", path.get_file(), " at ", Time.get_ticks_msec())

func _go() -> void:
	var args := OS.get_cmdline_user_args()
	if args[1].begins_with("ride:"):
		await _ride(args)
	elif args[1].begins_with("land:"):
		await _land(args)
	elif args[1].begins_with("start:"):
		await _start(args)
	elif args[1] == "tricks":
		await _tricks(args)
	elif args[1].begins_with("feat:"):
		await _feats(args)
	else:
		await _close(args)
	print("SHOT done")
	quit()

func _ride(args: PackedStringArray) -> void:
	var w := World.new()
	if "skull" in args:
		w.skin = "voodoo"
	root.add_child(w)
	await process_frame
	for ti in args[1].get_slice(":", 1).split(","):
		var e = Eng.new()
		e.setup(int(ti), 1, 1, false, 6, 3)
		w.looks = {}
		var kinds := [["ridge", "racer", "ff7a14"], ["volt", "comet", "1f7bff"], ["ranger", "robot", "35c04a"], ["ridge", "cowboy", "e5322a"], ["retro", "ninja", "f2c21e"], ["ridge", "racer", "9a4be0"]]
		for i in 6:
			w.looks[i] = {"bike": kinds[i][0], "rider": kinds[i][1], "col": Color(kinds[i][2]), "shine": false, "trail": "none"}
		var t0 := Time.get_ticks_msec()
		w.load_race(e)
		w.add_camera(0).make_current()
		if w.quality < 2 and "weak" in args:            # as throttle_game.gd draws it on a weak chip
			root.msaa_3d = Viewport.MSAA_DISABLED
			root.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			root.scaling_3d_scale = 0.7
		var t1 := Time.get_ticks_msec()
		await process_frame
		await process_frame
		print("SHOT built ", t1 - t0, " first two frames ", Time.get_ticks_msec() - t1, " started ", t0)
		e.t = -0.02
		var costs: Array = []
		for at in args[2].split(","):
			while e.t < float(at):
				if e.t > 0.2:
					e.bike(0).human = false
				e.step(1.0 / 60.0)
				e.events.clear()
			w.snap_cameras()
			for q in 40:       # let the camera settle; dust needs drawn frames, a few of them
				e.step(1.0 / 60.0)
				e.events.clear()
				w.update(1.0 / 60.0)
				if q % 10 == 0 or "fps" in args:
					await process_frame
			if "fps" in args:
				DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
				var a := Time.get_ticks_usec()
				for q in 30:
					await process_frame
				costs.append(snappedf((Time.get_ticks_usec() - a) / 30000.0, 0.1))
			await _shot("%s/ride_%s_%s.png" % [args[0], ti, at])
		print("course %s: built in %d ms, frame ms %s, draws %d, triangles %d" % [ti, t1 - t0, costs, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		if "top" in args:
			var cam: Camera3D = root.get_camera_3d()
			var tr: Dictionary = e.track
			var p: Vector3 = tr.pos[int(tr.fin) / 3]
			cam.look_at_from_position(p + Vector3(-90, 95, 120), p, Vector3.UP)
			await _shot("%s/ride_%s_top.png" % [args[0], ti])

## The first seconds as the player sees them, frame by frame: "start:3 5 6" = course 3, 5 seconds, a picture every 6 frames.
## For anything that flickers while the gate is still up.
func _start(args: PackedStringArray) -> void:
	var w := World.new()
	root.add_child(w)
	await process_frame
	var e = Eng.new()
	e.setup(int(args[1].get_slice(":", 1)), 1, 1, false, 6, 3)
	w.looks = {}
	var kinds := [["ridge", "racer", "ff7a14"], ["volt", "comet", "1f7bff"], ["ranger", "robot", "35c04a"], ["ridge", "cowboy", "e5322a"], ["retro", "ninja", "f2c21e"], ["ridge", "racer", "9a4be0"]]
	for i in 6:
		w.looks[i] = {"bike": kinds[i][0], "rider": kinds[i][1], "col": Color(kinds[i][2]), "shine": false, "trail": "none"}
	w.load_race(e)
	w.add_camera(0).make_current()
	var every := int(args[3]) if args.size() > 3 else 6
	for f in int(float(args[2]) * 60.0):
		if e.t > 0.2:
			e.bike(0).human = false
		e.step(1.0 / 60.0)
		e.events.clear()
		w.update(1.0 / 60.0)
		if f % every == 0:
			await _shot("%s/start_%03d.png" % [args[0], f])
		else:
			await process_frame

func _close(args: PackedStringArray) -> void:
	var out := args[0]
	var w := World.new()
	root.add_child(w)
	await process_frame
	var first := args[1].split(",")
	w.preview(first[1], Color(first[2]), {"rider": first[0]})
	var cam: Camera3D = root.get_camera_3d()
	for i in range(1, args.size()):
		var q := args[i].split(",")
		w.preview(q[1], Color(q[2]), {"rider": q[0]})
		w._preview.pose(0.0, 0.1, 0.0, 0.0, -1, 0.0, 1.0)
		var k := 0
		var views := [[Vector3(-3.0, 1.7, -3.0), Vector3(0, 0.95, 0), 34.0], [Vector3(-4.2, 1.2, 0.0), Vector3(0, 0.95, 0), 34.0], [Vector3(0.5, 2.6, 5.0), Vector3(0, 1.0, 0), 34.0], [Vector3(-1.3, 1.9, -1.7), Vector3(0, 1.66, -0.1), 26.0], [Vector3(-0.9, 0.7, -1.9), Vector3(0, 1.62, -0.1), 26.0], [Vector3(0.0, 1.5, -2.2), Vector3(0, 1.62, -0.1), 26.0]]
		w._preview.rotation.y = 0.0
		for v in views:
			cam.fov = v[2]
			cam.look_at_from_position(v[0], v[1])
			await _shot("%s/look_%d_%d.png" % [out, i, k])
			k += 1

func _alone(ti: int, w, weak: bool):
	var e = Eng.new()
	e.setup(ti, 1, 1, false, 1, 3)
	w.looks = {0: {"bike": "ridge", "rider": "racer", "col": Color("ff7a14"), "shine": false, "trail": "none"}}
	w.load_race(e)
	if w.quality < 2 and weak:
		root.msaa_3d = Viewport.MSAA_DISABLED
		root.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		root.scaling_3d_scale = 0.7
	return e

func _tricks(args: PackedStringArray) -> void:
	var w := World.new()
	root.add_child(w)
	await process_frame
	var e = _alone(14, w, false)
	var cam := Camera3D.new()
	cam.fov = 40.0
	root.add_child(cam)
	cam.make_current()
	var which: Array = range(Eng.TRICKS.size()) if args.size() < 3 else Array(args[2].split(",")).map(func(x): return int(x))
	var b = e.bike(0)
	for k in which:
		for part in 4:
			b.air = true
			b.air_t = 0.8
			b.crash_t = 0.0
			b.pos = Vector2(e.track.pos[30].x, e.track.pos[30].z)
			b.y = e.track.pos[30].y + 5.0
			b.vy = 0.0
			b.pitch = 0.12
			b.trick = k
			b.trick_dir = 1.0
			for q in 24:                                   # lets the pose settle
				b.trick_t = float(Eng.TRICKS[k][1]) * (0.2 + 0.2 * part)
				w.update(1.0 / 60.0)
			var c := Vector3(b.pos.x, b.y + 1.0, b.pos.y)
			var side := Vector3(-sin(b.a), 0, cos(b.a))
			cam.look_at_from_position(c + side * 4.6 - Vector3(cos(b.a), 0, sin(b.a)) * 3.2 + Vector3(0, 1.0, 0), c)
			await _shot("%s/trick_%02d_%d.png" % [args[0], k, part])

## One picture (or as many as asked: "run*3") while riding over each kind of ground; "run" and "climb" are slopes.
func _feats(args: PackedStringArray) -> void:
	var w := World.new()
	if "skull" in args:
		w.skin = "voodoo"
	root.add_child(w)
	await process_frame
	var ti := int(args[1].get_slice(":", 1))
	var e = _alone(ti, w, "weak" in args)
	w.add_camera(0).make_current()
	var b = e.bike(0)
	for want in args[2].split(","):
		var kind := want.get_slice("*", 0)
		var at := -1
		var n: int = e.track.n
		if kind in ["run", "climb"]:
			for i in n:
				if e.track[kind][i] > 0.5:
					at = i
					break
		else:
			for f in e.track.feats:
				if str(f.kind) == kind:
					at = int(f.i)
					break
		if at < 0:
			print("SHOT no ", kind, " here")
			continue
		e._put(b, at - 22.0, 0.0)
		b.vel = b.fwd() * 19.0
		b.human = false
		e.t = maxf(e.t, -0.02)
		var step := 0
		for k in maxi(1, int(want.get_slice("*", 1)) if "*" in want else 1):
			var to := 6 + k * 10
			while step < 60 * (5 + 2 * k) and not (posmod(b.idx - at, n) >= to and posmod(b.idx - at, n) < 200):
				e.step(1.0 / 60.0)
				e.events.clear()
				w.update(1.0 / 60.0)
				step += 1
			print("SHOT ", kind, " ", k, ": ", posmod(b.idx - at, n), " m on, ", snappedf(b.f, 0.1), " m/s, step ", step, " crash ", b.crash_kind)
			await _shot("%s/feat_%d_%s_%d.png" % [args[0], ti, kind, k])

## The country itself, nobody riding: "land:16" = from above the start to the four winds (the far mountains), then each
## water from its bank, looking at the crossing and away down the stream.
func _land(args: PackedStringArray) -> void:
	var w := World.new()
	root.add_child(w)
	await process_frame
	for ti in args[1].get_slice(":", 1).split(","):
		var e = _alone(int(ti), w, "weak" in args)
		var cam := Camera3D.new()
		cam.fov = 62.0
		cam.far = 3000.0
		root.add_child(cam)
		cam.make_current()
		for q in 6:
			w.update(1.0 / 60.0)
			await process_frame
		var tr: Dictionary = e.track
		var p: Vector3 = tr.pos[int(tr.n) / 3]
		if "far" in args or args.size() < 3:
			for k in 4:
				var a := k * PI * 0.5 + 0.4
				var at := p + Vector3(0, 16.0, 0)
				cam.look_at_from_position(at, at + Vector3(cos(a), 0.06, sin(a)) * 10.0)
				await _shot("%s/land_%s_far%d.png" % [args[0], ti, k])
		if "water" in args or args.size() < 3:
			var k := 0
			for st in w.land.streams:
				if k >= 3:
					break
				var pts: Array = st.arms[k % 2][0]
				if pts.size() < 9:
					continue
				var a: Vector3 = pts[5]
				var b: Vector3 = pts[1]
				var side := Vector3(-(b.z - a.z), 0, b.x - a.x).normalized()
				cam.look_at_from_position(a + side * 7.0 + Vector3(0, 2.6, 0), b + Vector3(0, 0.3, 0))
				await _shot("%s/land_%s_water%d_in.png" % [args[0], ti, k])
				var c: Vector3 = pts[3]
				var d: Vector3 = pts[mini(12, pts.size() - 1)]
				cam.look_at_from_position(c + side * 3.0 + Vector3(0, 1.9, 0), d + Vector3(0, 0.2, 0))
				await _shot("%s/land_%s_water%d_out.png" % [args[0], ti, k])
				for ai in 2:
					var arm: Array = st.arms[ai]
					if arm.size() > 2 and arm[2].size() > 0:
						var lo: Vector3 = arm[0][arm[2][0]]
						var hi: Vector3 = arm[0][arm[2][0] + 1]
						if lo.y > hi.y:
							var sw := lo
							lo = hi
							hi = sw
						var back := Vector3(lo.x - hi.x, 0, lo.z - hi.z).normalized()
						cam.look_at_from_position(lo + back * 20.0 + Vector3(0, 3.2, 0) + back.cross(Vector3.UP) * 5.0, (lo + hi) * 0.5)
						await _shot("%s/land_%s_water%d_fall%d.png" % [args[0], ti, k, ai])
				var ford: Vector3 = st.arms[0][0][0]
				cam.look_at_from_position(ford + Vector3(-60, 170, 110), ford)
				await _shot("%s/land_%s_water%d_top.png" % [args[0], ti, k])
				var e2: Vector3 = pts[mini(22, pts.size() - 1)]
				var e1: Vector3 = pts[mini(14, pts.size() - 2)]
				cam.look_at_from_position(e1 + Vector3(0, 5.0, 0) + side * 6.0, e2 + Vector3(0, 0.5, 0))
				await _shot("%s/land_%s_water%d_far.png" % [args[0], ti, k])
				k += 1
		cam.queue_free()
