extends SceneTree

## Pictures of Throttle for judging its look (not a test). Needs a window.
##   ... --script res://tools/look_throttle.gd -- <out folder> racer,ridge,ff7a14 comet,volt,1f7bff      close-ups of rider + bike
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
		var views := [[Vector3(-3.0, 1.7, -3.0), Vector3(0, 0.95, 0), 34.0], [Vector3(-4.2, 1.2, 0.0), Vector3(0, 0.95, 0), 34.0], [Vector3(0.5, 2.6, 5.0), Vector3(0, 1.0, 0), 34.0], [Vector3(-1.3, 1.9, -1.7), Vector3(0, 1.66, -0.1), 26.0]]
		w._preview.rotation.y = 0.0
		for v in views:
			cam.fov = v[2]
			cam.look_at_from_position(v[0], v[1])
			await _shot("%s/look_%d_%d.png" % [out, i, k])
			k += 1
