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

var _st: SurfaceTool

## A turned shape: `prof` = [radius, height] from the bottom up; `lobes` > 0 gives it flutes.
func _lathe(prof: Array, seg: int = 48, lobes: int = 0, deep: float = 0.06, x := Transform3D.IDENTITY) -> void:
	for i in prof.size() - 1:
		for k in seg:
			var q: Array = []
			for c in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k + 1]]:
				var a: float = TAU * c[1] / seg
				var r: float = prof[c[0]][0]
				if lobes > 0:
					r *= 1.0 + deep * cos(a * lobes)
				q.append(x * Vector3(sin(a) * r, prof[c[0]][1], cos(a) * r))
			for t in [[0, 1, 2], [0, 2, 3]]:
				for z in t:
					_st.add_vertex(q[z])

## A bent tube along points.
func _tube(pts: Array, r: float, seg: int = 10) -> void:
	for i in pts.size() - 1:
		for k in seg:
			var q: Array = []
			for c in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k + 1]]:
				var p: Vector3 = pts[c[0]]
				var d: Vector3 = (pts[mini(c[0] + 1, pts.size() - 1)] - pts[maxi(c[0] - 1, 0)]).normalized()
				var n := d.cross(Vector3(0, 0, 1)).normalized()
				var b := d.cross(n)
				var a: float = TAU * c[1] / seg
				q.append(p + (n * cos(a) + b * sin(a)) * r)
			for t in [[0, 1, 2], [0, 2, 3]]:
				for z in t:
					_st.add_vertex(q[z])

## A flat shape pushed out `deep` thick, facing the camera.
func _plate(pts: PackedVector2Array, z: float, deep: float) -> void:
	var tri := Geometry2D.triangulate_polygon(pts)
	for side in [-1.0, 1.0]:
		for i in range(0, tri.size(), 3):
			var o := [0, 1, 2] if side < 0.0 else [0, 2, 1]
			for k in o:
				var p := pts[tri[i + k]]
				_st.add_vertex(Vector3(p.x, p.y, z + side * deep / 2.0))
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		var q := [Vector3(a.x, a.y, z - deep / 2.0), Vector3(b.x, b.y, z - deep / 2.0), Vector3(b.x, b.y, z + deep / 2.0), Vector3(a.x, a.y, z + deep / 2.0)]
		for k in [0, 1, 2, 0, 2, 3]:
			_st.add_vertex(q[k])

func _box(c: Vector3, s: Vector3) -> void:
	_plate(PackedVector2Array([Vector2(c.x - s.x / 2, c.y - s.y / 2), Vector2(c.x + s.x / 2, c.y - s.y / 2), Vector2(c.x + s.x / 2, c.y + s.y / 2), Vector2(c.x - s.x / 2, c.y + s.y / 2)]), c.z, s.z)

func _ball(c: Vector3, r: float) -> void:
	var prof: Array = []
	for i in 13:
		var a := -PI / 2.0 + PI * i / 12.0
		prof.append([cos(a) * r, sin(a) * r])
	_lathe(prof, 24, 0, 0.0, Transform3D(Basis.IDENTITY, c))

func _star(n: int, r0: float, r1: float, c: Vector2, turn: float = 0.0) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n * 2:
		var a := PI / 2.0 + turn + PI * i / n
		p.append(c + Vector2(cos(a), sin(a)) * (r0 if i % 2 == 0 else r1))
	return p

func _handles(y0: float, y1: float, out_: float, r: float, x0: float, x1: float) -> void:
	for s in [-1.0, 1.0]:
		var pts: Array = []
		for i in 17:
			var u := i / 16.0
			var bulge := sin(u * PI)
			pts.append(Vector3(s * (lerpf(x0, x1, u) + out_ * bulge), lerpf(y0, y1, u) + 0.1 * bulge * bulge, 0))
		_tube(pts, r)

const BOWL := [[0.1, 0.0], [0.16, 0.05], [0.42, 0.22], [0.66, 0.5], [0.76, 0.86], [0.8, 1.2], [0.86, 1.24], [0.86, 1.3], [0.78, 1.3], [0.7, 0.9], [0.0, 0.6]]
const FOOT := [[0.52, -0.78], [0.52, -0.72], [0.4, -0.66], [0.16, -0.5], [0.1, -0.28], [0.17, -0.2], [0.17, -0.14], [0.1, -0.06], [0.1, 0.02]]

## The metal of one cup: each region's trophy has its own shape and its own sign.
func _trophy(id: String) -> void:
	var up := Transform3D.IDENTITY
	match id:
		"rookie":      # countryside: a plain two-handled cup with a windmill
			_lathe(FOOT)
			_lathe(BOWL)
			_handles(1.08, 0.36, 0.42, 0.055, 0.78, 0.6)
			for k in 4:
				var a := PI / 4.0 + k * PI / 2.0
				var d := Vector2(cos(a), sin(a))
				var n := Vector2(-d.y, d.x)
				_plate(PackedVector2Array([Vector2(0, 0.82) + d * 0.06, Vector2(0, 0.82) + d * 0.1 + n * 0.12, Vector2(0, 0.82) + d * 0.36 + n * 0.12, Vector2(0, 0.82) + d * 0.36]), -0.84, 0.05)
			_ball(Vector3(0, 0.82, -0.86), 0.07)
		"rage":        # beach: a cup of waves with a palm over it
			_lathe(FOOT)
			_lathe([[0.1, 0.0], [0.3, 0.1], [0.62, 0.36], [0.74, 0.62], [0.8, 0.78], [0.8, 0.84], [0.7, 0.84], [0.0, 0.7]], 48, 8, 0.05)
			_tube([Vector3(0.05, 0.7, 0), Vector3(-0.05, 1.0, 0), Vector3(-0.02, 1.25, 0), Vector3(0.08, 1.5, 0)], 0.06)
			for a in [0.15, 0.75, 1.5, 2.35, 3.0]:
				var tip := Vector3(0.08 + cos(a) * 0.62, 1.5 + sin(a) * 0.3 - 0.12, 0)
				_tube([Vector3(0.08, 1.5, 0), Vector3(0.08 + cos(a) * 0.32, 1.56 + sin(a) * 0.26, 0), tip], 0.055, 8)
		"voyager":     # desert: a pyramid in a lamp's bowl
			_lathe(FOOT)
			_lathe([[0.1, 0.0], [0.4, 0.06], [0.78, 0.26], [0.9, 0.44], [0.9, 0.5], [0.6, 0.5], [0.0, 0.42]])
			_lathe([[0.72, 0.5], [0.0, 1.34]], 4, 0, 0.0, Transform3D(Basis(Vector3.UP, 0.35), Vector3.ZERO))
			_ball(Vector3(0, 1.42, 0), 0.1)
			_handles(0.46, 0.18, 0.34, 0.05, 0.84, 0.66)
		"heritage":    # sakura: a slim vase with a blossom
			_lathe(FOOT)
			_lathe([[0.1, 0.0], [0.34, 0.1], [0.5, 0.36], [0.44, 0.7], [0.26, 0.94], [0.3, 1.1], [0.42, 1.22], [0.36, 1.22], [0.0, 1.0]], 48, 5, 0.05)
			for k in 5:
				var a := PI / 2.0 + TAU * k / 5.0
				var c := Vector2(0, 0.5) + Vector2(cos(a), sin(a)) * 0.2
				var pet := PackedVector2Array()
				for i in 12:
					pet.append(c + Vector2(cos(a) * cos(TAU * i / 12.0) * 0.17 - sin(a) * sin(TAU * i / 12.0) * 0.12, sin(a) * cos(TAU * i / 12.0) * 0.17 + cos(a) * sin(TAU * i / 12.0) * 0.12))
				_plate(pet, -0.56, 0.05)
			_ball(Vector3(0, 0.5, -0.59), 0.07)
			_handles(1.1, 0.5, 0.3, 0.04, 0.36, 0.46)
		"longhaul":    # Rome: a laurel wreath round a column
			_lathe([[0.52, -0.78], [0.52, -0.7], [0.36, -0.64], [0.3, -0.58]])
			_lathe([[0.26, -0.6], [0.23, 0.7]], 48, 12, 0.07)
			_lathe([[0.24, 0.68], [0.36, 0.76], [0.36, 0.84], [0.0, 0.84]])
			_ball(Vector3(0, 1.06, 0), 0.24)
			for s in [-1.0, 1.0]:
				for i in 9:
					var a: float = -1.25 + i * 0.32
					var c := Vector2(s * cos(a) * 0.74, 0.35 + sin(a) * 0.78)
					var d := Vector2(-s * sin(a), cos(a)).rotated(-s * 0.5)
					var n := Vector2(-d.y, d.x)
					_plate(PackedVector2Array([c - d * 0.16, c + n * 0.075, c + d * 0.17, c - n * 0.075]), 0.0, 0.05)
		"mirror":      # snow: a mountain peak on a chalice, a snowflake before it
			_lathe(FOOT)
			_lathe([[0.1, 0.0], [0.3, 0.08], [0.66, 0.34], [0.74, 0.5], [0.74, 0.56], [0.0, 0.5]])
			_plate(PackedVector2Array([Vector2(-0.72, 0.54), Vector2(-0.4, 1.0), Vector2(-0.26, 0.9), Vector2(0.04, 1.44), Vector2(0.3, 0.98), Vector2(0.42, 1.1), Vector2(0.72, 0.54)]), 0.0, 0.34)
			for k in 3:
				var a := PI * k / 3.0
				var d := Vector2(cos(a), sin(a))
				var n := Vector2(-d.y, d.x)
				_plate(PackedVector2Array([Vector2(0, 0.26) - d * 0.2 - n * 0.025, Vector2(0, 0.26) + d * 0.2 - n * 0.025, Vector2(0, 0.26) + d * 0.2 + n * 0.025, Vector2(0, 0.26) - d * 0.2 + n * 0.025]), -0.66, 0.05)
		"night":       # city: towers
			_lathe(FOOT)
			_lathe([[0.1, 0.0], [0.34, 0.06], [0.7, 0.2], [0.74, 0.3], [0.0, 0.3]], 6)
			for b in [[-0.42, 0.62, 0.26], [-0.14, 0.96, 0.26], [0.16, 1.26, 0.28], [0.45, 0.74, 0.24]]:
				_box(Vector3(b[0], 0.28 + b[1] / 2.0, 0), Vector3(b[2], b[1], 0.3))
				for w_ in int(b[1] / 0.16):
					_box(Vector3(b[0], 0.38 + w_ * 0.16, -0.17), Vector3(b[2] * 0.62, 0.05, 0.04))
			_tube([Vector3(0.16, 1.5, 0), Vector3(0.16, 1.78, 0)], 0.022)
		"fire":        # lava: a flame rising out of the bowl
			_lathe(FOOT, 48, 6, 0.08)
			_lathe([[0.1, 0.0], [0.34, 0.1], [0.68, 0.36], [0.8, 0.62], [0.72, 0.62], [0.0, 0.46]], 48, 6, 0.08)
			_plate(PackedVector2Array([Vector2(-0.34, 0.5), Vector2(-0.5, 0.8), Vector2(-0.36, 1.06), Vector2(-0.3, 0.92), Vector2(-0.16, 1.24), Vector2(0.04, 1.62), Vector2(0.12, 1.24), Vector2(0.24, 1.08), Vector2(0.32, 1.26), Vector2(0.48, 0.86), Vector2(0.36, 0.5)]), 0.0, 0.24)
		"champion":    # sky: a winged star
			_lathe(FOOT)
			_lathe([[0.1, 0.0], [0.2, 0.2], [0.1, 0.42], [0.0, 0.46]])
			_plate(_star(5, 0.52, 0.22, Vector2(0, 0.92)), 0.0, 0.2)
			for s in [-1.0, 1.0]:
				for i in 4:
					var y := 1.16 - i * 0.2
					_plate(PackedVector2Array([Vector2(s * 0.2, y - 0.16), Vector2(s * (1.02 - i * 0.17), y + 0.16 - i * 0.03), Vector2(s * (0.94 - i * 0.17), y - 0.02 - i * 0.03), Vector2(s * 0.24, y - 0.28)]), 0.05, 0.07)
		"crown":       # the Grand Prix: the tall lidded cup with every handle there is, a globe on top
			_lathe([[0.7, -0.86], [0.7, -0.76], [0.5, -0.68], [0.2, -0.5], [0.12, -0.28], [0.2, -0.2], [0.2, -0.12], [0.12, -0.04], [0.12, 0.02]])
			_lathe(BOWL, 48, 16, 0.03)
			_lathe([[0.88, 1.26], [0.86, 1.34], [0.6, 1.5], [0.24, 1.6], [0.1, 1.64], [0.1, 1.7]])
			_ball(Vector3(0, 1.88, 0), 0.2)
			_handles(1.16, 0.3, 0.52, 0.06, 0.8, 0.56)
			_plate(_star(5, 0.3, 0.13, Vector2(0, 0.8)), -0.86, 0.07)
			for s in [-1.0, 1.0]:
				_ball(Vector3(s * 1.2, 0.9, 0), 0.08)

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
		_st = SurfaceTool.new()
		_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st.set_smooth_group(0)
		_trophy(str(c.id))
		_st.index()
		_st.generate_normals()
		var mesh := _st.commit()
		_st = SurfaceTool.new()
		_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st.set_smooth_group(-1)
		_lathe([[0.0, -1.26], [0.74, -1.26], [0.74, -1.2], [0.64, -1.14], [0.64, -0.86], [0.7, -0.82], [0.7, -0.77], [0.0, -0.77]], 8, 0, 0.0, Transform3D(Basis(Vector3.UP, PI / 8.0), Vector3.ZERO))
		_st.generate_normals()
		var base := _st.commit()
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
