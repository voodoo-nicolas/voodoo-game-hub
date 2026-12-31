extends SceneTree
## Renders the pictures: godot --path tools/city_defense_art --script res://bake.gd -- <out> <what> [px]
## what: comma list of sprite names, "sprites", "war" (the harder game's enemies), or city0..city11. Three pictures each:
## <name>_c.png colours, <name>_m.png mask, <name>_l.png lights only (cities). <name>.json = spots.

const Kit := preload("res://kit.gd")
const Sprites := preload("res://sprites.gd")
const Cities := preload("res://cities.gd")
const War := preload("res://sprites_war.gd")         # the harder game's enemies and towns 6-11 (owner 2026-12-30)
const WarCities := preload("res://cities_war.gd")
var out := ""
var vp: SubViewport
var world: Node3D

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	_run(a[1].split(","), float(a[2]) if a.size() > 2 else 0.0)

func _run(what: PackedStringArray, px: float) -> void:
	await process_frame
	var list: Array = []
	for w in what:
		if w == "sprites":
			list.append_array(Sprites.SPECS.keys())
		elif w == "war":
			list.append_array(War.WAR.keys())
		else:
			list.append(w)
	for w in list:
		var t := Time.get_ticks_msec()
		if w.begins_with("city"):
			await _city(int(w.substr(4)), px if px > 0.0 else 16.0)
		else:
			await _sprite(w, px if px > 0.0 else 60.0)
		print("BAKED %s %d ms" % [w, Time.get_ticks_msec() - t])
	quit()

func _stage(size: Vector2i) -> void:
	if vp:
		vp.queue_free()
		await process_frame
	vp = SubViewport.new()
	vp.size = size
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.positional_shadow_atlas_size = 2048
	root.add_child(vp)
	world = Node3D.new()
	vp.add_child(world)

func _shoot(path: String) -> void:
	for i in 3:
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		await process_frame
		await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(path)

func _mask(n: Node, mat: Material) -> void:
	for x in n.find_children("*", "MeshInstance3D", true, false):
		x.material_override = mat
		x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _env(o: Dictionary) -> Environment:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = o.get("back", Color(0.4, 0.42, 0.5))
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = o.get("top", Color(0.35, 0.45, 0.65))
	sm.sky_horizon_color = o.get("horizon", Color(0.75, 0.75, 0.8))
	sm.ground_bottom_color = o.get("below", Color(0.2, 0.2, 0.24))
	sm.ground_horizon_color = o.get("horizon", Color(0.75, 0.75, 0.8))
	sm.sun_angle_max = 0.0
	sky.sky_material = sm
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_sky_contribution = 1.0
	e.ambient_light_energy = o.get("ambient", 1.0)
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_white = 4.0
	e.ssao_enabled = true
	e.ssao_radius = o.get("ao", 0.8)
	e.ssao_intensity = 2.6
	return e

func _sun(rot: Vector3, c: Color, k: float, shadow := true, far := 60.0) -> DirectionalLight3D:
	var l := DirectionalLight3D.new()
	l.rotation_degrees = rot
	l.light_color = c
	l.light_energy = k
	l.shadow_enabled = shadow
	l.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if far < 100.0 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	l.directional_shadow_max_distance = far
	l.shadow_blur = 1.2
	world.add_child(l)
	return l

func _sprite(w: String, px: float) -> void:
	var s: Dictionary = War.WAR[w] if War.WAR.has(w) else Sprites.SPECS[w]
	var size: Vector2 = s.size          # game units /10
	px = minf(px, float(s.get("px", px)))
	await _stage(Vector2i(size * px))
	var we := WorldEnvironment.new()
	we.environment = _env({"ambient": 1.15, "ao": 0.35, "back": Color(0.3, 0.32, 0.4), "below": Color(0.42, 0.42, 0.48)})
	world.add_child(we)
	_sun(Vector3(-52, -28, 0), Color(1, 0.95, 0.86), 1.5, true, 80.0)
	_sun(Vector3(35, 20, 0), Color(0.62, 0.7, 0.95), 0.8, false)
	var k := Kit.new()
	k.rng.seed = 11
	var body := Node3D.new()
	world.add_child(body)
	k.at = body
	(War if War.WAR.has(w) else Sprites).new().make(k, w)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = size.y
	var pitch: float = s.get("pitch", -9.0)    # + = seen from below
	body.rotation_degrees.y = s.get("yaw", 0.0)
	var o: Vector2 = s.get("mid", Vector2.ZERO)
	var basis := Basis(Vector3.RIGHT, deg_to_rad(pitch))
	cam.basis = basis
	cam.position = Vector3(o.x, o.y, 0) + basis.y * 0.0 + basis.z * 40.0
	cam.far = 90.0
	world.add_child(cam)
	cam.make_current()
	RenderingServer.global_shader_parameter_set("cd_fog_near", 1000.0)
	RenderingServer.global_shader_parameter_set("cd_fog_far", 2000.0)
	RenderingServer.global_shader_parameter_set("cd_mist", 0.0)
	RenderingServer.global_shader_parameter_set("cd_emit", 1.0)
	await _shoot(out.path_join(w + "_c.png"))
	await _mask_pass(we, body, out.path_join(w + "_m.png"))

func _mask_pass(we: WorldEnvironment, body: Node, path: String) -> void:
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mask(body, white)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color.BLACK
	we.environment = e
	await _shoot(path)

func _city(i: int, px: float) -> void:
	var c = Cities.new() if i < 6 else WarCities.new()
	var L: Dictionary = Cities.LOOK[i] if i < 6 else WarCities.LOOK_WAR[i - 6]
	var W := Cities.WIDE
	var up := Cities.UP
	var down := Cities.DOWN
	await _stage(Vector2i(int(W * px), int((up + down) * px)))
	var we := WorldEnvironment.new()
	we.environment = _env(L)
	world.add_child(we)
	_sun(L.sun, L.sun_c, L.sun_k, true, 320.0)
	if L.has("fill"):
		_sun(L.fill, L.fill_c, L.fill_k, false)
	var k := Kit.new()
	k.rng.seed = 70 + i
	var body := Node3D.new()
	world.add_child(body)
	k.at = body
	c.make(k, i)
	# Upright camera with a shifted lens: walls stay vertical, the ground line (z = 0) sits DOWN over the bottom.
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_FRUSTUM
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	var near := 20.0
	cam.near = near
	cam.far = 1500.0
	cam.position = Vector3(0, Cities.EYE, Cities.DIST)
	cam.size = (up + down) * near / Cities.DIST
	cam.frustum_offset = Vector2(0, ((up - down) * 0.5 - Cities.EYE) * near / Cities.DIST)
	world.add_child(cam)
	cam.make_current()
	RenderingServer.global_shader_parameter_set("cd_fog", (L.fog as Color).srgb_to_linear())
	RenderingServer.global_shader_parameter_set("cd_fog_near", Cities.DIST + float(L.fog_from))
	RenderingServer.global_shader_parameter_set("cd_fog_far", Cities.DIST + float(L.fog_to))
	RenderingServer.global_shader_parameter_set("cd_mist", L.get("mist", 0.4))
	RenderingServer.global_shader_parameter_set("cd_base", 1.0)
	RenderingServer.global_shader_parameter_set("cd_emit", L.get("emit", 0.45))
	var name_ := "city%d" % i
	await _shoot(out.path_join(name_ + "_c.png"))
	# Lights only: no sun, no sky, no haze; the glow makes the halos.
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color.BLACK
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color.BLACK
	e.ambient_light_energy = 0.0
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	e.glow_enabled = true
	e.glow_intensity = 0.55
	e.glow_bloom = 0.0
	e.glow_hdr_threshold = 0.9
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	for l in 7:
		e.set_glow_level(l, [0.6, 1.0, 1.0, 0.8, 0.5, 0.0, 0.0][l])
	we.environment = e
	for l in world.find_children("*", "Light3D", true, false):
		if l is DirectionalLight3D:
			l.visible = false
	RenderingServer.global_shader_parameter_set("cd_base", 0.0)
	RenderingServer.global_shader_parameter_set("cd_emit", 1.0)
	await _shoot(out.path_join(name_ + "_l.png"))
	await _mask_pass(we, body, out.path_join(name_ + "_m.png"))
	# Spots in game units from the picture's middle / above the ground line.
	var spots := {}
	for n in c.spots:
		spots[n] = []
		for p in c.spots[n]:
			var s := cam.unproject_position(p) / px
			spots[n].append([snappedf((s.x - W * 0.5) * 10.0, 0.1), snappedf((up - s.y) * 10.0, 0.1)])
	var f := FileAccess.open(out.path_join(name_ + ".json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(spots))
