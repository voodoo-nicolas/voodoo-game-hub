extends SceneTree

## Turned (3D): what a change is worth, measured fairly. tools/turned2_perf.gd turns the camera all the time, so two tests never see the
## same picture; here she stands still and looks three ways, and in each of them every test is taken right beside the picture as it is.
##   ... --script res://tools/turned2_pairs.gd -- <level> <roam@street:market:21.0> [parts of names, with commas]      (a window; vsync off)
## Prints how many milliseconds of the graphics chip, of the whole frame and how many triangles each test takes away.

const Prefs = preload("res://scripts/games/turned2/turned2_prefs.gd")
const Save = preload("res://scripts/games/turned2/turned2_save.gd")
const WAYS := 3

## The leaner versions that were tried (2027-01-01): [what stood there, what stands there instead].
const LEAN := [
	["float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);", "float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);\n\tif (nl * ATTENUATION > 0.002) {"],
	["	vec3 h = normalize(LIGHT + VIEW);", "	if (ROUGHNESS < 0.62) {\n	vec3 h = normalize(LIGHT + VIEW);"],
	["* (ROUGHNESS + 0.5)));\n", "* (ROUGHNESS + 0.5)));\n	}\n	}\n"],
	["				vec3 d = v_world - folk[i].xyz;\n", "				vec3 d = v_world - folk[i].xyz;\n				if (abs(d.x) + abs(d.z) > 1.3) { continue; }\n"],
]
const LEAN_LENS := [
	["fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233)) + clock * 61.0) * 43758.5453)", "fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy) + floor(clock * 61.0) * 5.588238, vec2(0.06711056, 0.00583715))))"],
]

var _t_frame := 0
var _us_script := 0
var _rid: RID
var _w
var _g
var _v: SubViewport

func _initialize() -> void:
	_run()

func _run() -> void:
	if FileAccess.file_exists("user://auth_session.json"):
		print("REFUSED: this is a real user folder. Run with APPDATA set to an empty folder.")
		quit(2)
		return
	var a := OS.get_cmdline_user_args()
	Prefs.test_level = int(a[0])
	process_frame.connect(func(): _t_frame = Time.get_ticks_usec())
	RenderingServer.frame_pre_draw.connect(func(): _us_script += Time.get_ticks_usec() - _t_frame)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await process_frame
	for f in ["mats", "look", "world", "game"]:
		var sc: GDScript = load("res://scripts/games/turned2/turned2_%s.gd" % f)
		if sc == null or not sc.can_instantiate():
			print("turned2_%s.gd does not load" % f)
			quit(1)
			return
	_g = load("res://scenes/games/turned2/turned2.tscn").instantiate()
	root.add_child(_g)
	await process_frame
	_g.home.play_now(_g._new_game)
	while _g.world == null:
		await process_frame
	_w = _g.world
	var c: String = a[1].get_slice("@", 0)
	_w.jump_to(c)
	var t := 0
	while not (_w.mode in ["play", "dialogue"] and _w.area.id == _w.CHAPTERS[c][0]) and t < 2000:
		t += 1
		await process_frame
	var to: PackedStringArray = a[1].get_slice("@", 1).split(":")
	_w._go_area(to[0], to[1], true)
	var t0 := Time.get_ticks_msec()
	for i in 240:
		await process_frame
		if i > 60 and _w.mode == "play":
			break
	_w.clock.hour = float(to[2])
	for i in 60:
		await process_frame
	for i in 900:                                             # until the next quarter is built and nothing else goes on
		await process_frame
		if i % 30 == 0 and _w._plans.is_empty():
			break
	print("the next quarter took ", (Time.get_ticks_msec() - t0) / 1000.0, " s from the moment she stood here")
	print("plans still under way: ", _w._plans.keys(), ", kept: ", _w._keep.keys())
	_v = _g._view
	_v.scaling_3d_scale = [0.42, 0.55, 0.60, 0.60][Prefs.test_level]
	_rid = _v.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_rid, true)
	var her: Dictionary = RenderingServer.mesh_get_surface(_w.player.who.body.mesh.get_rid(), 0)
	for m in [_w.player.who.body]:
		for i in m.mesh.get_surface_count():
			her = RenderingServer.mesh_get_surface(m.mesh.get_rid(), i)
			print("  her ", m.mesh.get("surface_%d/name" % i), ": ", her.index_count / 3, " triangles, simpler ones: ", her.get("lods", []).map(func(l): return [snappedf(l.edge_length, 0.001), l.index_data.size() / (her.index_data.size() / her.index_count) / 3]))
	_scripts()
	var only: PackedStringArray = a[2].split(",") if a.size() > 2 else PackedStringArray()
	var tests: Array = _tests().filter(func(q): return only.is_empty() or Array(only).any(func(o): return o in q[0]))
	var sum := {}
	var base: Array = []
	print("ready after ", Time.get_ticks_msec() / 1000, " s")
	for d in WAYS:
		_w.rig.yaw = TAU * d / WAYS
		for i in 6:
			await process_frame
		var was: Array = await _take()
		base.append(was)
		for q in tests:
			q[1].call(false)
			var off: Array = await _take()
			q[1].call(true)
			var now: Array = await _take()
			for i in 4:
				sum[q[0]] = sum.get(q[0], [0.0, 0.0, 0.0, 0.0])
				sum[q[0]][i] += ((was[i] + now[i]) * 0.5 - off[i]) / WAYS
			was = now
	var b := [0.0, 0.0, 0.0, 0.0]
	for q in base:
		for i in 4:
			b[i] += q[i] / WAYS
	print("AS IT IS                     chip %5.1f ms   frame %5.1f ms   triangles %4dk   draws %d" % b)
	print("  each way: ", ", ".join(PackedStringArray(base.map(func(q): return "%.0f ms %dk" % [q[0], q[2]]))))
	for n in sum:
		print("  %-27s chip %5.1f ms   frame %5.1f ms   triangles %4dk   draws %d" % ([n] + sum[n]))
	if only.is_empty() or "soft shadows" in only:              # (another filter makes Godot build its shaders again: long waits)
		for round_ in 3:
			for q in [["medium", RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM], ["low", RenderingServer.SHADOW_QUALITY_SOFT_LOW], ["very low", RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW]]:
				RenderingServer.directional_soft_shadow_filter_set_quality(q[1])
				for i in 70:
					await process_frame
				var r: Array = await _take(12)
				print("  shadow filter %-10s    chip %5.1f ms   frame %5.1f ms" % [q[0], r[0], r[1]])
	_w.discard = true
	Save.clear()
	quit()

## [graphics chip ms, frame ms, thousand triangles, draw calls]: the quickest of some frames (other programs only ever make one slower)
func _take(n: int = 4) -> Array:
	for i in 3:
		await process_frame
	var chip: Array = []
	var all: Array = []
	for i in n:
		var t0 := Time.get_ticks_usec()
		await process_frame
		all.append((Time.get_ticks_usec() - t0) / 1000.0)
		chip.append(RenderingServer.viewport_get_measured_render_time_gpu(_rid))
	chip.sort()
	all.sort()
	return [chip[0], all[0], Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]

func _meshes(f: Callable) -> Array:
	return _w.area.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.visible and f.call(m, m.global_transform * m.get_aabb()))

func _hide(list: Array) -> Callable:
	return func(on):
		for m in list:
			m.visible = on

func _tests() -> Array:
	var look = _w.look
	var people: Array = _v.find_children("*", "Skeleton3D", true, false)
	var bodies: Array = []
	for p in people:
		bodies.append_array(p.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.cast_shadow == 1))
	var cells: Array = _meshes(func(m, _b): return m.cast_shadow == 1 and not m in bodies)
	var lights: Array = _v.find_children("*", "Light3D", true, false)
	var omni: Array = look.lamps.map(func(l): return l.light)
	var ranges: Array = omni.map(func(o): return o.omni_range)
	var twins: Array = []
	var small: Array = cells.filter(func(m): return m.name.begins_with("s_") == false)
	var casting := func(list): return func(on): for m in list: m.cast_shadow = 1 if on else 0
	var env: Environment = look.env
	var gone := ShaderMaterial.new()                          # a part of everybody that throws itself away before a pixel is drawn
	gone.shader = Shader.new()
	gone.shader.code = "shader_type spatial;\nrender_mode unshaded, shadows_disabled;\nvoid vertex() { VERTEX = vec3(0.0); }"
	var was := {}
	var part := func(what): return func(on):
		for m in bodies:
			for i in m.mesh.get_surface_count():
				var now = m.get_surface_override_material(i)
				if on and was.has([m, i, what]):
					m.set_surface_override_material(i, was[[m, i, what]])
				elif not on and now is ShaderMaterial and now.shader == _w.player.who.get(what).shader:
					was[[m, i, what]] = now
					m.set_surface_override_material(i, gone)
	var lens = _g._box.material
	var fill: float = look.fill.omni_range
	# ---- the same picture by cheaper means: shaders with a part taken out or written otherwise
	var Mats = load("res://scripts/games/turned2/turned2_mats.gd")
	var stone: ShaderMaterial = _w.mats.by_kind["s"]
	var as_is: Shader = stone.shader
	var other := func(cuts: Array) -> Callable:
		var code: String = Mats.SURFACE.replace("\r", "")
		for c in cuts:
			if not c[0] in code:
				print("  (not found: ", c[0].left(60), ")")
			code = code.replace(c[0], c[1])
		var sh: Shader = Mats.shader(code, [])
		return func(on): stone.shader = as_is if on else sh
	var lens_m: ShaderMaterial = _g._box.material
	var lens_is: Shader = lens_m.shader
	var cut_lens := func(cuts: Array) -> Callable:
		var code: String = lens_is.code
		for c in cuts:
			if not c[0] in code:
				print("  (not found: ", c[0].left(60), ")")
			code = code.replace(c[0], c[1])
		var sh := Shader.new()
		sh.code = code
		return func(on): lens_m.shader = lens_is if on else sh
	for m in cells:                                           # shadows thrown by the simplest version of every wall
		var d: Dictionary = RenderingServer.mesh_get_surface(m.mesh.get_rid(), 0)
		if not d.has("lods") or d.lods.is_empty():
			continue
		var wide: int = d.index_data.size() / int(d.index_count)
		d.index_data = d.lods[-1].index_data
		d.index_count = d.index_data.size() / wide
		d.erase("lods")
		var rid := RenderingServer.mesh_create()
		RenderingServer.mesh_add_surface(rid, d)
		var inst := RenderingServer.instance_create2(rid, _w.area.get_world_3d().scenario)
		RenderingServer.instance_set_transform(inst, m.global_transform)
		RenderingServer.instance_geometry_set_material_override(inst, m.material_override.get_rid())
		RenderingServer.instance_geometry_set_cast_shadows_setting(inst, RenderingServer.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
		RenderingServer.instance_set_visible(inst, false)
		twins.append([m, inst])
	return [
		["cheap: simple shadows", func(on):
			for q in twins:
				q[0].cast_shadow = 1 if on else 0
				RenderingServer.instance_set_visible(q[1], not on)],
		["cheap: no glint", other.call([["		glow += l * glint(ld, wn, to_eye, rough) * (1.0 - w * flat_);", ""], ["vec3 glow = s * roofed * glint(sd, wn, to_eye, rough);", "vec3 glow = vec3(0.0);"]])],
		["cheap: no mirror light", other.call([["		float open_ = smoothstep(0.08, 0.48, facing(sd, r) * dot(s, vec3(0.33)) / max(dot(sky_k, vec3(0.33)), 0.0001) * air_open);", ""],
			["RADIANCE = vec4((l * facing(ld, r) + s * facing(sd, r) * roofed) * mix(0.16, 0.42, rough) * a.a + base_k * 0.35, max(roofed, 1.0 - open_));", "RADIANCE = vec4(base_k, 1.0);"]])],
		["cheap: no lamps in wet", other.call([["if (max(w, roofed * 0.6 * smoothstep(0.55, 0.30, rough)) * flat_ > 0.05) {", "if (false) {"]])],
		["cheap: no feet", other.call([["if (flat_ > 0.5) {\n			for", "if (false) {\n			for"]])],
		["cheap: plain", other.call([["if (air_on > 0.5) {", "if (false) {"]])],
		["cheap: no moon formula", other.call([["SPECULAR_LIGHT += e", "if (false) SPECULAR_LIGHT += e"]])],
		["cheap: no sky mirrored", func(on): env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY if on else Environment.REFLECTION_SOURCE_DISABLED],
		["lens: no sharpening", cut_lens.call([["	vec3 s1 = texture(TEXTURE, uv + vec2(e.x, e.y * 0.35)).rgb;", "	vec3 s1 = col;"], ["	vec3 s2 = texture(TEXTURE, uv - vec2(e.x, e.y * 0.35)).rgb;", "	vec3 s2 = col;"],
			["	vec3 s3 = texture(TEXTURE, uv + vec2(-e.x * 0.35, e.y)).rgb;", "	vec3 s3 = col;"], ["	vec3 s4 = texture(TEXTURE, uv - vec2(-e.x * 0.35, e.y)).rgb;", "	vec3 s4 = col;"]])],
		["lens: no grain", cut_lens.call([["	float n = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233)) + clock * 61.0) * 43758.5453) - 0.5;", "	float n = 0.0;"]])],
["lens: leaner", cut_lens.call(LEAN_LENS)],
		["stone: leaner", other.call(LEAN)],
		["her in fewer triangles", func(on): _w.player.who.body.lod_bias = 0.6 if on else 0.22],
		["all in fewer triangles", func(on): for m in bodies: m.lod_bias = 0.6 if on else 0.22],
		["nothing (how good is this)", func(_on): pass],
		["no shadows", func(on): for l in [look.sun, look.moon]: l.shadow_enabled = on],
		["people throw none", casting.call(bodies)],
		["walls throw none", casting.call(cells)],
		["leaves and the like none", casting.call(small)],
		["no moon or sun", func(on): for l in [look.sun, look.moon]: l.light_cull_mask = 0xFFFFF if on else 0; l.shadow_enabled = on],
		["no fill light", func(on): look.fill.omni_range = fill if on else 0.01],
		["no lamps", func(on): for i in omni.size(): omni[i].omni_range = ranges[i] if on else 0.01],
		["no people", func(on): for p in people: p.visible = on],
		["her alone", func(on): _w.player.who.skel.visible = on],
		["the hair of all", part.call("hair")],
		["the skin of all", part.call("skin")],
		["the cloth of all", part.call("cloth")],
		["people still", func(on): for p in people: p.get_parent().get_parent().set_process(on)],
		["physics 15 a second", func(on): Engine.physics_ticks_per_second = 60 if on else 15],
		["lod 5", func(on): _v.mesh_lod_threshold = 2.5 if on else 5.0],
		["ways behind the houses", _hide(_meshes(func(_m, b): return b.position.z > 56.5))],
		["over the canal", _hide(_meshes(func(_m, b): return b.position.z > 53.0))],
		["past 40 m", _hide(_meshes(func(_m, b): return b.get_center().distance_to(_w.player.position) > 40.0))],
		["signs", _hide(_w.area.find_children("*", "Label3D", true, false) + _meshes(func(m, _b): return m.mesh is TextMesh))],
		["glass", _hide(_meshes(func(m, _b): return m.name.begins_with("glass")))],
		["leaves", _hide(_meshes(func(m, _b): return m.name.begins_with("leaf")))],
		["water", _hide(_meshes(func(m, _b): return m.name.begins_with("water")))],
		["mist", func(on): _w.extras._mist.map(func(m): m[0].scale = Vector3.ONE if on else Vector3.ONE * 0.001)],
		["singles", _hide(_w.area.things.values())],
		["sky dome", func(on): if look.dome != null: look.dome.visible = on],
		["halos", func(on): for l in look.lamps: if l.halo != null: l.halo.transparency = 0.0 if on else 1.0; l.halo.layers = 1 if on else 0],
		["fog", func(on): env.fog_enabled = on],
		["FXAA", func(on): _v.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if on else Viewport.SCREEN_SPACE_AA_DISABLED],
		["no light at all", func(on): _v.debug_draw = Viewport.DEBUG_DRAW_DISABLED if on else Viewport.DEBUG_DRAW_UNSHADED],
		["lens", func(on): _g._box.material = lens if on else null],
		["letters and dials", func(on): _w.hud.visible = on],
		["scripts of the world", func(on): _w.set_process(on)],
	]

## How long each part of the game's own code takes in a frame (each run twenty times over with next to no time passing).
func _scripts() -> void:
	var city = _w.act2.city
	var d := 0.0001
	var parts := {
		"world._process": func(): _w._process(d), "act2.tick (city and all)": func(): _w.act2.tick(d), "city.tick": func(): city.tick(d),
		"folk.tick": func(): city.folk.tick(d), "bite.tick": func(): city.bite.tick(d), "shelters.tick": func(): city.shelters.tick(d), "marks.tick": func(): city.marks.tick(d),
		"beasts.tick": func(): city.beasts.tick(d), "errands.tick": func(): city.errands.tick(d), "_tick_play": func(): _w._tick_play(d), "_tick_visuals": func(): _w._tick_visuals(d),
		"_update_sky": func(): _w._update_sky(), "look.tick": func(): _w.look.tick(d), "extras.tick": func(): _w.extras.tick(d), "rig.tick": func(): _w.rig.tick(d),
		"area.seen_from": func(): _w.area.seen_from(_w.rig.cam.position), "_tick_ways": func(): _w._tick_ways(), "hud._process": func(): _w.hud._process(d),
		"people (pose, all)": func(): for n in _w._npcs: if n.visible: n.who._process(d),
	}
	print("engine: whole process step %.1f ms, physics %.1f ms; memory %d MB, pictures and meshes %d MB" % [Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576])
	print("people in sight or near: ", _w._npcs.filter(func(n): return n.visible).size(), " of ", _w._npcs.size())
	for n in parts:
		var t0 := Time.get_ticks_usec()
		for i in 20:
			parts[n].call()
		print("  %-28s %6.2f ms" % [n, (Time.get_ticks_usec() - t0) / 20000.0])
	for q in _w.find_children("*", "", true, false).filter(func(x): return x.get_script() != null and (x.is_processing() or x.is_physics_processing())):
		_seen[q.get_script().resource_path.get_file()] = _seen.get(q.get_script().resource_path.get_file(), 0) + 1
	print("  nodes with a frame of their own: ", _seen)
var _seen := {}
