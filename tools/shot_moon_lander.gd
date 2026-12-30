extends SceneTree

## Pictures of Moon Lander RELOADED's 3D view without playing: one map per level given, the lander put near its goal.
##   godot --path . --rendering-method forward_plus --audio-driver Dummy --script res://tools/shot_moon_lander.gd -- out_dir [wide] [home] 1 9 17 ...
## (run it on the hidden desktop: tools/hub.py hidden_desktop_run)

const E := preload("res://scripts/games/moon_lander/moon_lander_reloaded.gd")
const View := preload("res://scripts/games/moon_lander/moon_lander_world.gd")
const Ships := preload("res://scripts/games/moon_lander/moon_lander_ships.gd")

func _initialize() -> void:
	_run()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	var size := Vector2i(1280, 720) if a.has("wide") else Vector2i(704, 1280)
	# its own picture: a window may not grow taller than the screen
	var port := SubViewport.new()
	port.size = size
	port.own_world_3d = true
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.size = Vector2i(200, 200)
	root.add_child(port)
	RenderingServer.viewport_set_measure_render_time(port.get_viewport_rid(), true)
	var v = View.new()
	v.quality = 1 if a.has("q1") else 2
	port.add_child(v)
	View.set_port(port, v.quality)
	if a.has("noglow"):
		v._env.glow_enabled = false
	if a.has("full"):
		port.scaling_3d_scale = 1.0
	await process_frame
	for s in a:
		if not s.is_valid_int():
			continue
		var lv := int(s)
		var e = E.new()
		var ship: String = Ships.ORDER[lv % 4]
		e.prepare("campaign", lv, ship)
		var t0 := Time.get_ticks_msec()
		v.menu = "home" if a.has("home") else ("hangar" if a.has("hangar") else "")
		v.picture = Vector2(size)
		v.setup(e, Color("d9a441"), Color("d7dbe4"))
		var built := Time.get_ticks_msec() - t0
		if a.has("far"):                  # far mountains straight from out_dir/../far (not imported yet)
			v._lit[1].set_shader_parameter("pic", ImageTexture.create_from_image(Image.load_from_file("%s/../farbig/far_%d.webp" % [out, e.world_index()])))
		if a.has("low"):
			var g: Dictionary = e.goal()
			e.pos = Vector2(g.pos.x - 60.0, minf(g.pos.y - 110.0, e.ground_at(g.pos.x - 60.0) - 60.0))
		e.vel = Vector2(20, 12)
		e.angle = 0.14
		e.clock = 4.4
		if a.has("shield"):
			e.active.shield = 5.0
		v._place_camera(1.0, true)
		var t2 := Time.get_ticks_msec()
		while not v.land._todo.is_empty():
			await process_frame
		print("   painted in %d ms" % (Time.get_ticks_msec() - t2))
		for i in 14:
			e.clock += 0.05
			v.tick(0.05, true)
			await process_frame
		var gpu := 0.0
		var cpu := 0
		for i in 8:
			var t1 := Time.get_ticks_usec()
			v.tick(0.016, true)
			cpu += Time.get_ticks_usec() - t1
			await process_frame
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(port.get_viewport_rid())
		if a.has("parts"):                 # what costs what
			for part in [["all", null], ["no sky", v._sky], ["no ground", v._map.get_child(0)], ["no air", v._air], ["no lander", v.lander], ["no glow", "glow"], ["nothing", v._map]]:
				if part[1] is String:
					v._env.glow_enabled = false
				elif part[1] != null:
					part[1].visible = false
				var g := 0.0
				for i in 10:
					await process_frame
					if i >= 4:
						g += RenderingServer.viewport_get_measured_render_time_gpu(port.get_viewport_rid()) / 6.0
				print("   %-10s %.1f ms" % [part[0], g])
				if part[1] is Node:
					part[1].visible = true
		port.get_texture().get_image().save_png("%s/ml_%02d%s.png" % [out, lv, ("_w" if a.has("wide") else "") + ("_q1" if a.has("q1") else "")])
		print("level %d %s: built in %d ms, drawn in %.1f ms (gpu), moved in %.2f ms, %d draw calls" % [lv, e.mission, built, gpu / 8.0, cpu / 8000.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	quit()
