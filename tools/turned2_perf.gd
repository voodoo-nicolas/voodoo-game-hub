extends SceneTree

## Turned (3D): frames per second of the real game in each place, the camera turning slowly while she walks on the spot.
##   ... --script res://tools/turned2_perf.gd -- [level 0-3] [chapter ...]     (needs a window; vsync is switched off)
##   "roam@street:market:23.0" = the chapter, then this place, door and hour
##   with "why" as the second word: each chapter again with one thing switched off at a time, to see what costs what
##   ("why:traced,as it is" = only the tests with one of these in the name)

const Prefs = preload("res://scripts/games/turned2/turned2_prefs.gd")
const Save = preload("res://scripts/games/turned2/turned2_save.gd")

var _t_frame := 0
var _t_draw := 0
var _us_script := 0
var _us_draw := 0
var _why := false
var _only: PackedStringArray = []

func _initialize() -> void:
	_run()

func _run() -> void:
	# never on a real player's folder: it is signed in, and what a bot earns would go to the live server as awards
	if FileAccess.file_exists("user://auth_session.json"):
		print("REFUSED: this is a real user folder. Run with APPDATA set to an empty folder (as hub.py boxes does).")
		quit(2)
		return
	var a := OS.get_cmdline_user_args()
	Prefs.test_level = int(a[0]) if a.size() > 0 else 0
	_why = a.size() > 1 and a[1].begins_with("why")
	if _why and ":" in a[1]:
		_only = a[1].get_slice(":", 1).split(",")
	process_frame.connect(func(): _t_frame = Time.get_ticks_usec())
	RenderingServer.frame_pre_draw.connect(func(): _t_draw = Time.get_ticks_usec(); _us_script += _t_draw - _t_frame)
	RenderingServer.frame_post_draw.connect(func(): _us_draw += Time.get_ticks_usec() - _t_draw)
	var chapters: Array = Array(a).slice(2 if _why else 1) if a.size() > (2 if _why else 1) else ["bedroom", "street", "home", "harbor", "road"]
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await process_frame
	var backup := FileAccess.get_file_as_string(Save.PATH) if FileAccess.file_exists(Save.PATH) else ""
	var game: Control = load("res://scenes/games/turned2/turned2.tscn").instantiate()
	root.add_child(game)
	await _measure("landing", null, 3.0)
	game.home.play_now(game._new_game)
	while game.world == null:
		await process_frame
	for c0 in chapters:
		var c: String = str(c0).get_slice("@", 0)
		game.world.jump_to(c)
		var t := 0
		while not (game.world.mode in ["play", "dialogue"] and game.world.area.id == game.world.CHAPTERS[c][0]) and t < 2000:
			t += 1
			await process_frame
		if "@" in c0:                                             # "roam@street:market:23.0" = that chapter, then this place, door and hour
			var to: PackedStringArray = str(c0).get_slice("@", 1).split(":")
			game.world._go_area(to[0], to[1], true)
			for i in 200:
				await process_frame
				if i > 20 and game.world.mode == "play":
					break
			if to.size() > 2:
				game.world.clock.hour = float(to[2])
		game.watch = not _why
		RenderingServer.viewport_set_measure_render_time(game._view.get_viewport_rid(), true)
		if _why:
			game._view.scaling_3d_scale = 0.42
		await _measure(c0, game.world, 2.5 if _why else 4.0, game._view)
		if _why:
			await _ask_why(game)
		elif "_plans" in game.world and not game.world._plans.is_empty():      # (the next quarter was being built meanwhile)
			var t1 := Time.get_ticks_msec()
			while not game.world._plans.is_empty() and Time.get_ticks_msec() - t1 < 60000:
				await process_frame
			print("  the next quarter was ready after another ", (Time.get_ticks_msec() - t1) / 1000, " s")
			await _measure("  with nothing being built", game.world, 8.0, game._view)
	game.world.discard = true
	Save.clear()
	if backup != "":
		var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
		f.store_string(backup)
		f.close()
	quit()

func _ask_why(game) -> void:
	var w = game.world
	var env: Environment = w.look.env
	var v: SubViewport = game._view
	var lights: Array = v.find_children("*", "Light3D", true, false).filter(func(l): return l.shadow_enabled)
	var spots: Array = v.find_children("*", "Light3D", true, false).filter(func(l): return not l is DirectionalLight3D and l.visible)
	var people: Array = v.find_children("*", "Skeleton3D", true, false)
	var ranges := {}
	for l in spots:
		ranges[l] = l.omni_range
	var half: Array = spots.slice(0, spots.size() / 2)
	print("  lamps lit: ", spots.size(), ", all: ", w.look.lamps.size(), ", ranges ", ranges.values())
	var plain := StandardMaterial3D.new()
	plain.albedo_color = Color(0.4, 0.4, 0.4)
	var lens = game._box.material
	var meshes: Array = v.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.material_override == null)
	var tests := [
		["without the traced light", func(on):
			w.look.set_light(w.area.light if on else {})
			w.look.set_lamps(w.area.lamps, [0, 1, 4, 8][w.level])],
		["no shadows", func(on): for l in lights: l.shadow_enabled = on],
		["no lamps", func(on): for l in spots: l.omni_range = ranges[l] if on else 0.01],
		["half the lamps", func(on): for l in half: l.omni_range = ranges[l] if on else 0.01],
		["no sun or moon", func(on): for l in [w.look.sun, w.look.moon]: l.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY if on else DirectionalLight3D.SKY_MODE_SKY_ONLY],
		["no reflections", func(on): env.reflected_light_source = Environment.REFLECTION_SOURCE_BG if on else Environment.REFLECTION_SOURCE_DISABLED],
		["no lamps, reflections", func(on): env.reflected_light_source = Environment.REFLECTION_SOURCE_BG if on else Environment.REFLECTION_SOURCE_DISABLED; for l in spots: l.omni_range = ranges[l] if on else 0.01],
		["no people", func(on): for p in people: p.get_parent().visible = on],
		["no glow", func(on): env.glow_enabled = on],
		["no mist", func(on): w.extras._mist.map(func(m): m[0].scale = Vector3.ONE if on else Vector3.ONE * 0.001)],
		["no market", func(on): for q in v.find_children("mk*", "Node3D", true, false): q.visible = on],
		["no fog", func(on): env.fog_enabled = on],
		["small picture", func(on): v.scaling_3d_scale = v.scaling_3d_scale * (2.0 if on else 0.5)],
		["no light at all", func(on): v.debug_draw = Viewport.DEBUG_DRAW_DISABLED if on else Viewport.DEBUG_DRAW_UNSHADED],
		["grey surfaces", func(on): for m in meshes: m.material_override = null if on else plain],
		["no light, grey", func(on): v.debug_draw = Viewport.DEBUG_DRAW_DISABLED if on else Viewport.DEBUG_DRAW_UNSHADED; for m in meshes: m.material_override = null if on else plain],
		["no FXAA", func(on): v.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if on else Viewport.SCREEN_SPACE_AA_DISABLED],
		["no sky dome", func(on): w.look.dome.visible = on],
		["no far city", func(on): w.look._sky_put("city", 1.0 if on else 0.0)],
		["no flocks", func(on): w.extras._flocks.map(func(q): q[0].scale = Vector3.ONE if on else Vector3.ZERO; q[0].custom_aabb = AABB(q[0].custom_aabb.position, q[0].custom_aabb.size) if on else AABB(Vector3(0, -900, 0), Vector3.ONE))],
		["no glass", func(on): w.mats.by_kind["glass"].set_shader_parameter("air_on", 1.0 if on else 0.0)],
		["no window view", func(on): game._box.visible = on],
		["mirror and extras off", func(on): w.extras.visible = on; w.extras.set_process(on)],
		["shaded without textures", func(on): v.debug_draw = Viewport.DEBUG_DRAW_DISABLED if on else Viewport.DEBUG_DRAW_LIGHTING],
		["no lens", func(on): game._box.material = lens if on else null],
		["empty world", func(on): w.visible = on; w.area.visible = on],
		["no 3D at all", func(on): game.set_process(on); v.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED],
		["as it is, again", func(_on): pass],
	]
	for t in tests:
		if not _only.is_empty() and not Array(_only).any(func(q): return q in t[0]):
			continue
		t[1].call(false)
		await _measure("  " + t[0], w, 1.6, v)
		t[1].call(true)

func _measure(what: String, world, s: float, view: SubViewport = null) -> void:
	for i in 20:
		await process_frame
	var t0 := Time.get_ticks_usec()
	var n := 0
	var worst := 0
	var last := t0
	var gpu := 0.0
	_us_script = 0
	_us_draw = 0
	while Time.get_ticks_usec() - t0 < int(s * 1e6):
		if world != null:
			world.rig.yaw += 0.02
		await process_frame
		var now := Time.get_ticks_usec()
		worst = maxi(worst, now - last)
		last = now
		if view != null:
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(view.get_viewport_rid())
		n += 1
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / n
	print("%-24s%s %5.1f fps  %5.1f ms  worst %4d ms  script %.1f ms  draw %.1f ms  graphics chip %.1f ms  draw calls %d  triangles %dk  video memory %d MB" % [what, " at %.2f" % view.scaling_3d_scale if view != null else "", 1000.0 / ms, ms, worst / 1000, _us_script / 1000.0 / n, _us_draw / 1000.0 / n, gpu / n,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000), int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576)])
