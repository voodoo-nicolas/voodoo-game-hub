extends SceneTree
const World := preload("res://scripts/games/throttle/throttle_world.gd")
const Eng := preload("res://scripts/games/throttle/throttle_engine.gd")
var w
func _initialize(): _go()
func ms(n := 30) -> float:
	for i in 4: await process_frame
	var t := Time.get_ticks_usec()
	for i in n: await process_frame
	return (Time.get_ticks_usec() - t) / 1000.0 / n
func _go():
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0
	w = World.new(); root.add_child(w); await process_frame
	var e = Eng.new(); e.setup(int(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() > 0 and OS.get_cmdline_user_args()[0].is_valid_int() else 15,1,1,false,6,3)
	w.load_race(e); w.add_camera(0).make_current()
	root.msaa_3d = Viewport.MSAA_DISABLED; root.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA; root.scaling_3d_scale = 0.7
	e.t = -0.02
	while e.t < 20.0:
		if e.t > 0.2: e.bike(0).human = false
		e.step(1.0/60.0); e.events.clear()
	for i in 20: w.sync(e, 1.0/60.0) if w.has_method("sync") else null; await process_frame
	var vp = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	print("PROBE all ", await ms(40), " cpu ", RenderingServer.viewport_get_measured_render_time_cpu(vp), " gpu ", RenderingServer.viewport_get_measured_render_time_gpu(vp))
	var prim := func(): return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	print("PROBE quality ", w.quality, " tris ", prim.call())
	var t0 := Time.get_ticks_usec()
	for i in 120: e.step(1.0/60.0); e.events.clear()
	var t1 := Time.get_ticks_usec()
	for i in 60: w.update(1.0/60.0)
	print("PROBE one step ", (t1 - t0) / 120000.0, " ms, one world update ", (Time.get_ticks_usec() - t1) / 60000.0, " ms")
	if OS.get_cmdline_user_args().has("quick"): quit(); return
	var groups := {}
	var todo := [w]
	while not todo.is_empty():
		var n = todo.pop_back(); todo.append_array(n.get_children())
		if not (n is GeometryInstance3D) or not n.visible: continue
		var m = n.material_override
		var tag := "other"
		for k in ["_lit", "_glow", "_car", "_cloth", "_leaf_mat", "_stone_mat", "crowd_mat"]:
			if m != null and w.get(k) == m: tag = k
		for k in ["land_mat", "trail_mat", "middle_mat"]:
			if m != null and w.land.get(k) == m: tag = k
		if not groups.has(tag): groups[tag] = []
		groups[tag].append(n)
	groups["_leaf far tiers"] = (groups["_leaf_mat"] as Array).filter(func(n): return n.visibility_range_begin > 1.0)
	groups["_leaf near tiers"] = (groups["_leaf_mat"] as Array).filter(func(n): return n.visibility_range_begin <= 1.0)
	var all0: int = prim.call()
	for g in groups:
		for n in groups[g]: n.visible = false
		var a: float = await ms(24)
		var gone: int = all0 - int(prim.call())
		for n in groups[g]: n.visible = true
		var on: Array = groups[g].filter(func(n): return n.cast_shadow != 0)
		for n in on: n.cast_shadow = 0
		for q in 3: await process_frame
		print("PROBE ", g, " n ", groups[g].size(), " ms without ", snappedf(a, 0.1), " tris ", gone, " of them shadow ", all0 - int(prim.call()), " casters ", on.size())
		for n in on: n.cast_shadow = 1
		for q in 2: await process_frame
	quit(); return
	for s in [0.5, 1.0]:
		root.scaling_3d_scale = s
		print("PROBE scale ", s, " ", await ms())
	quit()
