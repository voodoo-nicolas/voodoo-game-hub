extends SceneTree

## Road Rage's menu pictures, made with the game itself (self-made, no outside art): a photo of every track, a cut-out
## of every vehicle and racer, and the ten trophies in gold, silver and bronze. Written to games/road_rage/pics/ as
## webp. Run it again after a track, a vehicle or a cup changed its look:
##   godot --path . --rendering-method forward_plus --audio-driver Dummy --resolution 800x500 --script res://tools/bake_road_rage.gd -- <out_dir> <what> ...
## <what>: tracks[:<from>-<to>] | cars | racers | cups. APPDATA on an empty folder, as for shot_road_rage.gd.

const World = preload("res://scripts/games/road_rage/road_rage_world.gd")
const Cars = preload("res://scripts/games/road_rage/road_rage_cars.gd")
const Unlocks = preload("res://scripts/games/road_rage/road_rage_unlocks.gd")
const Tracks = preload("res://scripts/games/road_rage/road_rage_tracks.gd")

## track id -> which share of the lap the photo is taken at (default 0.06). Three karts are put on the road there by
## hand and the race stands still, so every photo is composed the same way.
const SHOTS := {"longway": 0.02, "viral": 0.02}

var out := ""

func _initialize() -> void:
	_run(OS.get_cmdline_user_args())

func _save(im: Image, name: String, q: float) -> void:
	im.save_webp(out.path_join(name + ".webp"), true, q)
	print("SHOT ", name)

func _run(args: PackedStringArray) -> void:
	if FileAccess.file_exists("user://auth_session.json"):
		print("STEP FAILED: this is a signed-in user folder; point APPDATA at an empty one")
		quit(2)
		return
	out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	for i in 4:
		await process_frame
	for a in args.slice(1):
		var p := a.split(":")
		match p[0]:
			"tracks":
				var r := (p[1] if p.size() > 1 else "0-%d" % (Tracks.count() - 1)).split("-")
				await _tracks(int(r[0]), int(r[-1]), p[2] if p.size() > 2 else "")
			"cars", "racers":
				await _wearables(p[0])
			"cups":
				await _cups()
	quit(0)

func _tracks(from: int, to: int, force: String) -> void:
	change_scene_to_file("res://scenes/games/road_rage/road_rage.tscn")
	var game = null
	var until := Time.get_ticks_msec() + 30000
	while Time.get_ticks_msec() < until:
		await process_frame
		if current_scene != null and current_scene.has_method("review_track"):
			game = current_scene
			if game.is_node_ready() and game.home != null:
				break
	game.home.hide_home()
	for ti in range(from, to + 1):
		var id := str(Tracks.TRACKS[ti].id)
		var share := float(SHOTS.get(id, 0.06)) if force == "" else float(force)
		game.review_track(ti, 0.5)
		game._hold = 9999.0
		var e = game.engine
		var n: int = e.track.n
		var i0 := posmod(int(n * share), n)
		var spots := [[0, 0.0, -0.9], [-4, 0.0, 3.4], [-7, 0.0, -3.6], [-13, 0.0, 1.0], [-18, 0.0, -2.5], [-22, 0.0, 3.0]]
		for z in e.karts.size():
			var k = e.kart(z)
			var i := posmod(i0 + int(spots[z][0]), n)
			var at := Tracks.at(e.track, i, float(spots[z][2]))
			k.idx = i
			k.prog = i
			k.along = 0.0
			k.pos = Vector2(at.x, at.z)
			k.y = at.y
			k.a = (e.track.dir[i] as Vector2).angle() + (0.05 if z % 2 == 0 else -0.04)
			k.f = 26.0
			k.vel = Vector2.from_angle(k.a) * 26.0
			k.item = -1
			k.boost_t = 0.7 if z == 0 else 0.0
			k.drift = 0
		game.world.update(2.0)
		var cam := Camera3D.new()
		game.world.add_child(cam)
		var eye := Tracks.at(e.track, posmod(i0 + 4, n), 2.4) + Vector3(0, 1.3, 0)
		cam.global_position = eye
		var aim := Tracks.at(e.track, posmod(i0 - 3, n), 0.6) + Vector3(0, 1.7, 0)
		cam.look_at(aim)
		cam.fov = 48.0
		for h in game.huds:
			h.visible = false
		for mi in game.world.find_children("*", "MeshInstance3D", true, false):      # no crates in the way
			if mi.mesh == game.world._box_mesh or mi.mesh == game.world._box_mesh.get_meta("marks"):
				mi.layers = 0
		for f in 4:
			cam.make_current()
			await process_frame
		await RenderingServer.frame_post_draw
		var im: Image = game.views[0].get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.resize(640, 400, Image.INTERPOLATE_LANCZOS)
		im.adjust_bcs(1.04, 1.06, 1.12)
		_save(im, "track_" + id, 0.72)
		cam.queue_free()
	game.queue_free()
	await process_frame

func _studio(w: int, h: int) -> SubViewport:
	var v := SubViewport.new()
	v.own_world_3d = true
	v.transparent_bg = true
	v.size = Vector2i(w, h)
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(v)
	return v

func _shoot(v: SubViewport, w: int, h: int) -> Image:
	for f in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var im := v.get_texture().get_image()
	im.convert(Image.FORMAT_RGBA8)
	im.fix_alpha_edges()
	# cut to what is really there, then fitted into w x h with a little air (standing on the lower edge)
	var lo := Vector2i(im.get_size())
	var hi := Vector2i.ZERO
	for y in im.get_height():
		for x in im.get_width():
			if im.get_pixel(x, y).a > 0.45:
				lo = lo.min(Vector2i(x, y))
				hi = hi.max(Vector2i(x, y))
	im = im.get_region(Rect2i(lo - Vector2i.ONE * 3, hi - lo + Vector2i.ONE * 7))
	var k := minf((w - 8.0) / im.get_width(), (h - 8.0) / im.get_height())
	im.resize(int(im.get_width() * k), int(im.get_height() * k), Image.INTERPOLATE_LANCZOS)
	var page := Image.create(w, h, false, Image.FORMAT_RGBA8)
	page.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i((w - im.get_width()) / 2, h - 4 - im.get_height()))
	return page

func _wearables(kind: String) -> void:
	var v := _studio(720, 500)
	var w = World.new()
	v.add_child(w)
	w.preview("classic", Cars.PAINTS[0], {})
	w._env.background_mode = Environment.BG_CLEAR_COLOR
	w._env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	w._env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	w._env.ambient_light_energy = 0.75
	w._env.glow_enabled = false
	for c in w._root.get_children():
		if c != w._preview and c is MeshInstance3D:
			c.visible = false
	for c in w.get_children():
		if c is MeshInstance3D:
			c.visible = false
	var cam: Camera3D = v.get_camera_3d()
	var all: Array = Cars.CARS if kind == "cars" else Unlocks.RACERS
	for i in all.size():
		var id := str(all[i].id)
		if kind == "cars":
			w.preview(id, Cars.PAINTS[[0, 3, 1, 4, 2, 5][i % 6]], {})
			cam.fov = 38.0
			cam.look_at_from_position(Vector3(-4.6, 2.5, -5.6), Vector3(0, 0.78, 0))
		else:
			w.preview("classic", Cars.PAINTS[[3, 0, 1, 4][i % 4]], {"racer": id})
			cam.fov = 20.0
			cam.look_at_from_position(Vector3(-2.2, 2.0, -5.0), Vector3(0, 1.4, 0.1))
		w._preview.rotation.y = 0.0
		if w._preview.trail != null:
			w._preview.trail.emitting = false
		var im: Image = await _shoot(v, 288, 200)
		_save(im, ("car_" if kind == "cars" else "racer_") + id, 0.85)
	v.queue_free()
	await process_frame

# ---------- trophies ----------

const Trophies = preload("res://scripts/games/road_rage/road_rage_trophies.gd")       # their shapes

func _cups() -> void:
	var v := _studio(560, 640)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	var sky := Sky.new()
	var sh := Shader.new()       # a photo studio: dark room, bright softboxes: that is what makes metal look like metal
	sh.code = """shader_type sky;
void sky() {
	vec3 d = EYEDIR;
	float a = atan(d.x, d.z);
	float strip = smoothstep(0.24, 0.16, abs(abs(a) - 1.15)) * smoothstep(-0.5, -0.2, d.y);
	float back = smoothstep(0.35, 0.2, abs(abs(a) - 2.55)) * smoothstep(-0.6, 0.1, d.y);
	float top = smoothstep(0.55, 0.9, d.y);
	vec3 c = mix(vec3(0.05, 0.05, 0.07), vec3(0.34, 0.36, 0.42), smoothstep(-0.3, 1.0, d.y));
	c = mix(c, vec3(0.16, 0.12, 0.1), smoothstep(0.0, -0.5, d.y));
	COLOR = c + vec3(3.2) * strip + vec3(1.5, 1.55, 1.7) * back + vec3(1.8) * top;
}"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	v.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 155, 0)
	sun.light_energy = 0.9
	v.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 32.0
	v.add_child(cam)
	cam.look_at_from_position(Vector3(0, 0.95, -6.6), Vector3(0, 0.38, 0))
	cam.make_current()
	var metals := {"gold": Color(1.0, 0.68, 0.16), "silver": Color(0.82, 0.86, 0.92), "bronze": Color(0.84, 0.44, 0.2)}
	for c in Tracks.CUPS:
		var shapes: Array = Trophies.meshes(str(c.id))
		var mesh: ArrayMesh = shapes[0]
		var base: ArrayMesh = shapes[1]
		var wood := StandardMaterial3D.new()
		wood.albedo_color = Color("1a1116")
		wood.roughness = 0.25
		wood.metallic = 0.3
		wood.cull_mode = BaseMaterial3D.CULL_DISABLED
		for m in metals:
			var mat := StandardMaterial3D.new()
			mat.albedo_color = metals[m]
			mat.metallic = 1.0
			mat.roughness = 0.2
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			var both := Node3D.new()
			v.add_child(both)
			for pair in [[mesh, mat], [base, wood]]:
				var mi := MeshInstance3D.new()
				mi.mesh = pair[0]
				mi.material_override = pair[1]
				both.add_child(mi)
			both.rotation.y = 0.12
			var im: Image = await _shoot(v, 224, 256)
			_save(im, "cup_%s_%s" % [c.id, m], 0.88)
			both.queue_free()
			await process_frame
	v.queue_free()
