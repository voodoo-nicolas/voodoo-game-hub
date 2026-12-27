extends SceneTree

## Pictures of Throttle's 3D world, many in one start (the computer rides; no sound, no taps):
##   godot --path . --audio-driver Dummy --rendering-method forward_plus --script res://tools/shot_throttle.gd -- <out_dir> <track>:<seconds>[:<what>] ...
## <what>: skull / air (waits for a jump) / trick<N> / crash / slide / wet / side (camera beside the bike) / high (from above) /
##   grid / feat-<kind> (just before that feature) / bikes (all bikes in the garage light: 0:0:bikes) / bench
## Run it with APPDATA on an empty folder. THR_QUALITY=0..2 as in the game.

const World = preload("res://scripts/games/throttle/throttle_world.gd")
const Eng = preload("res://scripts/games/throttle/throttle_engine.gd")

var world
var eng
var out := ""

func _initialize() -> void:
	_run(OS.get_cmdline_user_args())

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("SHOT ", name, "  draw calls ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), "  tris ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))

func _tick(n: int = 1) -> void:
	for f in n:
		eng.step(1.0 / 60.0)
		eng.events.clear()
		world.update(1.0 / 60.0)
		await process_frame

func _run(args: PackedStringArray) -> void:
	out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	for i in 3:
		await process_frame
	for i in range(1, args.size()):
		var p := args[i].split(":")
		var what := p[2] if p.size() > 2 else ""
		if world != null:
			world.queue_free()
			await process_frame
		world = World.new()
		if what == "skull":
			world.skin = "voodoo"
		root.add_child(world)
		if what == "bikes":
			await _bikes()
			continue
		eng = Eng.new()
		eng.setup(int(p[0]), 0, 1, false, 6, 11)
		eng.people_n = 0
		var t0 := Time.get_ticks_msec()
		world.load_race(eng)
		t0 = Time.get_ticks_msec() - t0
		var me = eng.bike(0)
		me.off_to = 0.0
		var cam: Camera3D = world.add_camera(0)
		cam.make_current()
		if what == "grid":
			eng.t = -0.8
			await _tick(14)
		else:
			while eng.t < float(p[1]):
				eng.step(1.0 / 60.0)
			eng.events.clear()
		if what.begins_with("feat-"):
			for f in eng.track.feats:
				if f.kind == what.trim_prefix("feat-"):
					var back := float(p[3]) if p.size() > 3 else 14.0
					eng._put(me, float(f.i) - back, 0.0)
					me.vel = me.fwd() * 19.0
					me.f = 19.0
					break
		if what == "air" or what.begins_with("trick"):
			for f in 1500:
				if me.air and me.air_t > 0.32 and me.crash_t <= 0.0 and me.y - world.Tracks.ground(eng.track, me.s, me.d) > 1.6:
					break
				eng.step(1.0 / 60.0)
			if what.begins_with("trick"):
				me.trick = int(what.trim_prefix("trick"))
				me.trick_t = float(Eng.TRICKS[me.trick][1]) * (0.42 if me.trick < 4 else 0.33)
		if what == "slide" or what == "bend":
			for f in 1500:
				if absf(eng.track.curv[me.idx]) > 0.035 and not me.air and me.crash_t <= 0.0:
					break
				eng.step(1.0 / 60.0)
			if what == "slide":
				me.slide = 1.0
				me.slide_dir = signf(eng.track.curv[me.idx])
		if what == "wet":
			for f in 4000:
				if me.wet_t > 0.4:
					break
				eng.step(1.0 / 60.0)
		if what == "crash":
			eng._crash(me, "trick")
		world.snap_cameras()
		for f in 24:
			world.update(1.0 / 60.0)      # poses and cameras settle
			await process_frame
		if what.begins_with("trick") or what == "slide" or what == "air":
			pass
		else:
			await _tick(16 if what != "crash" else 32)
		if what in ["side", "crash", "air", "slide", "front"] or what.begins_with("trick"):
			var c := Camera3D.new()
			c.fov = 50
			world.add_child(c)
			var fw := Vector3(cos(me.a), 0, sin(me.a))
			var rt := Vector3(-fw.z, 0, fw.x)
			var at := Vector3(me.pos.x, me.y + 0.9, me.pos.y)
			var q: Vector3 = {"front": fw * 3.4 + rt * 1.2, "crash": rt * 4.5 - fw * 3.0}.get(what, rt * 3.6 + fw * 1.3)
			c.global_position = at + q + Vector3(0, 0.7, 0)
			c.look_at(at)
			c.make_current()
		if what == "high":
			var c := Camera3D.new()
			c.far = 3000
			world.add_child(c)
			c.global_position = Vector3(world.land.mid.x, world.land.high + float(world.land.span) * 1.15, world.land.mid.y + float(world.land.span) * 1.2)
			c.look_at(Vector3(world.land.mid.x, 0, world.land.mid.y))
			c.make_current()
		for f in 3:
			await process_frame
		if what == "bench":
			await _bench(int(p[0]))
		else:
			await _shot("t%02d_%s%s" % [int(p[0]), p[1], ("_" + "_".join(p.slice(2))) if what != "" else ""])
		print("SHOT   built in ", t0, " ms")
	quit(0)

func _bench(i: int) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var t0 := Time.get_ticks_usec()
	var last := t0
	var worst := 0
	var frames := 0
	var cpu := 0
	var env := OS.get_environment("THR_OFF")      # leave a part out, to see what it costs: land,trail,shadow,fog,glow,trees,bikes
	if "shadow" in env:
		world._sun.shadow_enabled = false
	if "fog" in env:
		world._env.fog_enabled = false
	if "glow" in env:
		world._env.glow_enabled = false
	if "sky" in env:
		world._env.background_mode = Environment.BG_COLOR
	for n in world._root.get_children():
		if n is MultiMeshInstance3D and "trees" in env or n.get_script() != null and "bikes" in env:
			n.visible = false
		if n is MeshInstance3D and n.material_override is ShaderMaterial and "land" in env:
			n.material_override = world._lit
	if "scale" in env:
		root.scaling_3d_scale = 0.6
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var gpu := 0.0
	var ren := 0.0
	while last - t0 < 4000000:
		var c0 := Time.get_ticks_usec()
		eng.step(1.0 / 60.0)
		world.update(1.0 / 60.0)
		cpu += Time.get_ticks_usec() - c0
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
		ren += RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid())
		await process_frame
		var now := Time.get_ticks_usec()
		worst = maxi(worst, now - last)
		last = now
		frames += 1
	print("SHOT bench %d: %.1f ms average (ours %.1f, render cpu %.1f, gpu %.1f), slowest %.0f ms, %d draw calls, %d tris" % [i, (last - t0) / 1000.0 / frames, cpu / 1000.0 / frames, ren / frames, gpu / frames, worst / 1000.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])

func _bikes() -> void:
	var B = world.Bikes
	for i in B.BIKES.size():
		var r: Dictionary = B.RIDERS[i % B.RIDERS.size()]
		world.preview(str(B.BIKES[i].id), B.paint(i), {"rider": str(r.id)})
		world._preview.rotation.y = 0.75
		for f in 4:
			await process_frame
		await _shot("bike_%d_%s_%s" % [i, B.BIKES[i].id, r.id])
