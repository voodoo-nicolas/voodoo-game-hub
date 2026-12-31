extends Node3D

## Mini Racers: the 3D world. It only SHOWS the race: mini_racers_engine.gd decides everything.
## Here: light, sky, cameras, the toys that are thrown, rubber marks. The rest is built by
##   mini_racers_road.gd (what the course is laid with), _rooms.gd + _walls.gd (the giant house), _critters.gd (cat, dog,
##   spider, insects, rolling things), _extras.gd (checkpoints, coins, gate, slipstream), _view.gd (one car).
## 1 unit = 2 cm; a car is 3 units long and drives towards -z of its own node.
## `quality`: 2 = a PC with a real graphics card, 1 = phones and weak built-in chips, 0 = the web build
## (MR_QUALITY in the environment overrides it, for review shots).

const Tracks = preload("res://scripts/games/mini_racers/mini_racers_tracks.gd")
const Eng = preload("res://scripts/games/mini_racers/mini_racers_engine.gd")
const Looks = preload("res://scripts/games/mini_racers/mini_racers_looks.gd")
const Parts = preload("res://scripts/games/mini_racers/mini_racers_parts.gd")
const Cars = preload("res://scripts/games/mini_racers/mini_racers_cars.gd")
const View = preload("res://scripts/games/mini_racers/mini_racers_view.gd")
const Road = preload("res://scripts/games/mini_racers/mini_racers_road.gd")
const Rooms = preload("res://scripts/games/mini_racers/mini_racers_rooms.gd")
const Critters = preload("res://scripts/games/mini_racers/mini_racers_critters.gd")
const Extras = preload("res://scripts/games/mini_racers/mini_racers_extras.gd")
const Ghosts = preload("res://scripts/games/mini_racers/mini_racers_ghosts.gd")

const GHOST := 100           # Time Trial: ids of the cars of light start here
const GHOST_COLORS := {"mine": Color("6be3ff"), "world": Color("ffd23f"), "dev": Color("ff6bd0")}
const SKIDS := 420

var engine
var track: Dictionary = {}
var light: Dictionary = {}
var skin := "classic"
var quality := 2
var looks := {}              # car id -> {"car", "col", "racer", "trail"}; the game fills it before load_race()
var root: Node3D             # everything of the current course (freed on the next load)
var clock := 0.0
var karts: Array = []        # View
var cams: Array = []         # [{cam, kart, yaw, fov, orbit}]
var ghosts: Array = []
var ghost_looks: Array = []
var obj_nodes := {}          # engine object id -> Node3D
var box_nodes: Array = []
var rooms = null
var critters = null
var extras = null
var start_lamps: Array = []  # the three lamps on the start arch (materials)
var tv_at := Vector3.INF     # where the television's light falls in
var tv_lamp: OmniLight3D = null
var shake := 0.0
# materials
var lit_mat: ShaderMaterial
var glow_mat: StandardMaterial3D
var thing_mat: ShaderMaterial        # what stands on a floor (darker towards its foot)
var car_mat: ShaderMaterial
var road_mat: ShaderMaterial
var pad_mat: StandardMaterial3D
var puff_mat: StandardMaterial3D
var puff_mesh: QuadMesh
var clod_mesh: BoxMesh
var blob: ImageTexture
var white_tex: ImageTexture
var wheel_mesh: ArrayMesh
var flame_mesh: ArrayMesh
var box_mesh: ArrayMesh
var wash := Vector3.ONE              # what Skull mode does to every colour
var _env: Environment
var _sun: DirectionalLight3D
var _skids: MultiMesh
var _skid_i := 0
var _preview = null
var _atlas_before := -1

func skull() -> bool:
	return skin == "voodoo"

func _voodoo() -> bool:
	return skull()

func is_night() -> bool:
	return bool(light.get("night", false))

func neon() -> Color:
	return Color("39ff14") if skull() else Color("ffd23f")

func _ready() -> void:
	var gpu := RenderingServer.get_video_adapter_name()
	if OS.has_feature("web") or str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "")) == "gl_compatibility":
		quality = 0
	elif OS.has_feature("mobile") or ("Intel" in gpu and ("UHD" in gpu or "HD Graphics" in gpu)):
		quality = 1
	if OS.get_environment("MR_QUALITY") != "":
		quality = clampi(int(OS.get_environment("MR_QUALITY")), 0, 2)
	Looks.lean = quality < 2
	_materials()
	var we := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = Sky.new()
	_env.sky.sky_material = Looks.material(Looks.SKY)
	_env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_env.fog_enabled = true
	_env.fog_sky_affect = 0.0
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC      # bright cloth and porcelain roll off instead of burning out
	_env.tonemap_white = 1.55
	_env.tonemap_exposure = 1.0
	if quality > 0:
		_env.glow_intensity = 0.7
		_env.glow_bloom = 0.0
		_env.glow_hdr_threshold = 1.05
		_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
		if quality == 1:             # the bloom in two steps instead of seven: a third of the cost on a weak chip
			for lv in 7:
				_env.set_glow_level(lv, 1.0 if lv in [2, 4] else 0.0)
	if quality == 2:
		_env.ssao_enabled = str(RenderingServer.get_current_rendering_method()) == "forward_plus"
		_env.ssao_radius = 2.2
		_env.ssao_intensity = 2.4
		_env.ssao_power = 1.5
	_env.adjustment_enabled = true
	_env.adjustment_contrast = 1.10
	_env.adjustment_saturation = 1.20
	we.environment = _env
	add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = quality == 2
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if quality == 2 else DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 130.0 if quality == 2 else 62.0
	_sun.shadow_bias = 0.08
	_sun.shadow_normal_bias = 1.4
	_sun.shadow_opacity = 0.66
	_sun.shadow_blur = 1.3
	add_child(_sun)
	if quality == 1:
		_atlas_before = int(ProjectSettings.get_setting_with_override("rendering/lights_and_shadows/directional_shadow/size"))
		RenderingServer.directional_shadow_atlas_set_size(2048, true)

func _exit_tree() -> void:
	if _atlas_before > 0:
		RenderingServer.directional_shadow_atlas_set_size(_atlas_before, bool(ProjectSettings.get_setting_with_override("rendering/lights_and_shadows/directional_shadow/16_bits")))
		_atlas_before = -1

func _materials() -> void:
	lit_mat = Looks.material(Looks.THING2, {"foot": 0.0, "rim": 0.10})
	glow_mat = StandardMaterial3D.new()
	glow_mat.vertex_color_use_as_albedo = true
	glow_mat.vertex_color_is_srgb = true
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow_mat.disable_fog = true
	if quality > 0:
		glow_mat.albedo_color = Color(1.7, 1.7, 1.7)
	pad_mat = glow_mat.duplicate()
	thing_mat = Looks.material(Looks.THING, {"foot": 1.0, "bright": 1.0, "rim": 0.16})
	car_mat = Looks.material(Looks.THING, {"foot": 0.0, "bright": 1.0, "rim": 0.30})
	# a soft round spot, painted once: shadows, dust, pools of light
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var r := Vector2(x - 15.5, y - 15.5).length() / 15.5
			img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - r, 0.0, 1.0) * clampf(1.6 - r, 0.0, 1.0)))
	blob = ImageTexture.create_from_image(img)
	var wi := Image.create(4, 4, false, Image.FORMAT_L8)
	wi.fill(Color.WHITE)
	white_tex = ImageTexture.create_from_image(wi)
	puff_mat = StandardMaterial3D.new()
	puff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff_mat.albedo_texture = blob
	puff_mat.vertex_color_use_as_albedo = true
	puff_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	puff_mat.billboard_keep_scale = true
	puff_mesh = QuadMesh.new()
	puff_mesh.size = Vector2.ONE
	clod_mesh = BoxMesh.new()
	clod_mesh.size = Vector3.ONE * 0.1
	wheel_mesh = _make_wheel()
	box_mesh = _make_present()
	var fst := new_st()
	cyl(fst, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO), 0.17, 0.0, 1.0, Color("ff8a1a"), 8)
	cyl(fst, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0, -0.02)), 0.10, 0.0, 0.7, Color("fff3b0"), 8)
	flame_mesh = fst.commit()

# ---------- shape helpers (vertex-coloured, into a SurfaceTool) ----------

static func new_st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

static func at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))

static func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, nrm: Vector3 = Vector3.ZERO) -> void:
	if nrm == Vector3.ZERO:
		nrm = (b - a).cross(d - a).normalized()
		if nrm.y < 0.0:
			nrm = -nrm
	var g := (c - a).cross(b - a)          # wound so that the side the normal points to is the front
	if g.length_squared() < 1e-10:
		g = (d - a).cross(c - a)
	for v in ([a, b, c, a, c, d] if g.dot(nrm) >= 0.0 else [a, c, b, a, d, c]):
		st.set_color(col)
		st.set_normal(nrm)
		st.add_vertex(v)

static func box(st: SurfaceTool, xf: Transform3D, size: Vector3, col: Color) -> void:
	var h := size / 2.0
	var faces := [
		[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)], [Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
		[Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)], [Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)],
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)], [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 1, 0)]]
	for f in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1] * h
		var v: Vector3 = f[2] * h
		var c: Vector3 = n * h
		var shade := col if n.y > 0.5 else (col.darkened(0.24) if n.y < -0.5 else col.darkened(0.08 + 0.06 * absf(n.x)))
		var wn := (xf.basis * n).normalized()
		var out: bool = (f[2] as Vector3).cross(f[1]).dot(n) > 0.0
		for p in ([c - u - v, c + u - v, c + u + v, c - u - v, c + u + v, c - u + v] if out else [c - u - v, c + u + v, c + u - v, c - u - v, c - u + v, c + u + v]):
			st.set_color(shade)
			st.set_normal(wn)
			st.add_vertex(xf * p)

## A box with rounded edges (radius `r`), smooth normals.
static func rbox(st: SurfaceTool, xf: Transform3D, size: Vector3, col: Color, r: float = 0.08) -> void:
	var h := size / 2.0
	r = minf(r, minf(h.x, minf(h.y, h.z)) * 0.96)
	var inner := h - Vector3(r, r, r)
	for axis in 3:
		var ua := (axis + 1) % 3
		var va := (axis + 2) % 3
		var us := [-h[ua], -inner[ua], inner[ua], h[ua]]
		var vs := [-h[va], -inner[va], inner[va], h[va]]
		for sgn in [-1.0, 1.0]:
			var pts: Array = []
			var nrm: Array = []
			for iv in 4:
				for iu in 4:
					var p := Vector3.ZERO
					p[axis] = sgn * h[axis]
					p[ua] = us[iu]
					p[va] = vs[iv]
					var c := Vector3(clampf(p.x, -inner.x, inner.x), clampf(p.y, -inner.y, inner.y), clampf(p.z, -inner.z, inner.z))
					var n := (p - c).normalized()
					pts.append(xf * (c + n * r))
					nrm.append((xf.basis * n).normalized())
			for iv in 3:
				for iu in 3:
					var i0 := iv * 4 + iu
					var tri := [i0, i0 + 1, i0 + 5, i0, i0 + 5, i0 + 4] if sgn < 0.0 else [i0, i0 + 5, i0 + 1, i0, i0 + 4, i0 + 5]
					for k in tri:
						st.set_color(col)
						st.set_normal(nrm[k])
						st.add_vertex(pts[k])

## A tube / cone standing on y = 0 (r1 at the bottom, r2 at the top), with a lid when r2 > 0.
static func cyl(st: SurfaceTool, xf: Transform3D, r1: float, r2: float, h: float, col: Color, seg: int = 8) -> void:
	var slope := (r1 - r2) / maxf(h, 0.001)
	for s in seg:
		var d0 := Vector3(cos(TAU * s / seg), 0, sin(TAU * s / seg))
		var d1 := Vector3(cos(TAU * (s + 1) / seg), 0, sin(TAU * (s + 1) / seg))
		var top := Vector3(0, h, 0)
		var pts := [d0 * r1, d1 * r1, d1 * r2 + top, d0 * r1, d1 * r2 + top, d0 * r2 + top]
		var nrm := [d0, d1, d1, d0, d1, d0]
		for i in 6:
			st.set_color(col)
			st.set_normal((xf.basis * ((nrm[i] as Vector3) + Vector3(0, slope, 0))).normalized())
			st.add_vertex(xf * pts[i])
		if r2 > 0.0:
			for p in [top, d0 * r2 + top, d1 * r2 + top]:
				st.set_color(col.lightened(0.06))
				st.set_normal((xf.basis * Vector3.UP).normalized())
				st.add_vertex(xf * p)

static func ball(st: SurfaceTool, xf: Transform3D, r: float, col: Color, seg: int = 10, rings: int = 6) -> void:
	for i in rings:
		var p0 := PI * i / rings
		var p1 := PI * (i + 1) / rings
		for s in seg:
			var a0 := TAU * s / seg
			var a1 := TAU * (s + 1) / seg
			var q := [Vector3(sin(p0) * cos(a0), cos(p0), sin(p0) * sin(a0)), Vector3(sin(p0) * cos(a1), cos(p0), sin(p0) * sin(a1)),
				Vector3(sin(p1) * cos(a1), cos(p1), sin(p1) * sin(a1)), Vector3(sin(p1) * cos(a0), cos(p1), sin(p1) * sin(a0))]
			for k in [0, 2, 1, 0, 3, 2]:
				var up: float = (q[k] as Vector3).y
				st.set_color(col.lightened(0.06 * up) if up > 0.0 else col.darkened(-0.18 * up))
				st.set_normal((xf.basis * q[k]).normalized())
				st.add_vertex(xf * (q[k] * r))

## A ring lying flat round the y axis: `r` to the middle of the tube, `t` the tube's own radius.
static func ring(st: SurfaceTool, xf: Transform3D, r: float, t: float, col: Color, seg: int = 14, sides: int = 6) -> void:
	for s in seg:
		for k in sides:
			var q: Array = []
			var nn: Array = []
			for c in [[s, k], [s + 1, k], [s + 1, k + 1], [s, k + 1]]:
				var a: float = TAU * float(c[0]) / seg
				var b: float = TAU * float(c[1]) / sides
				var n := Vector3(cos(a) * cos(b), sin(b), sin(a) * cos(b))
				q.append(Vector3(cos(a) * r, 0, sin(a) * r) + n * t)
				nn.append(n)
			for i in [0, 1, 2, 0, 2, 3]:
				st.set_color(col)
				st.set_normal((xf.basis * nn[i]).normalized())
				st.add_vertex(xf * q[i])

## A tube from point a to point b.
static func rod(st: SurfaceTool, a: Vector3, b: Vector3, r: float, col: Color, seg: int = 6, r2: float = -1.0) -> void:
	cyl(st, along(a, b), r, r if r2 < 0.0 else r2, a.distance_to(b), col, seg)

## A frame at a whose y axis points at b.
static func along(a: Vector3, b: Vector3) -> Transform3D:
	var up := (b - a).normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	return Transform3D(Basis(side, up, side.cross(up)), a)

func mesh_of(st: SurfaceTool, mat: Material, parent: Node = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	(parent if parent != null else root).add_child(mi)
	return mi

## The same shape many times over.
func many(mesh: Mesh, xfs: Array, mat: Material, parent: Node = null) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent != null else root).add_child(node)
	return node

## A soft spot lying on the ground: a shadow (dark) or a pool of light (add).
func spot(size: Vector2, col: Color, add: bool, parent: Node = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = blob
	m.albedo_color = col
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent != null else root).add_child(mi)
	return mi

## A word in the world (START, a checkpoint's number).
func word(text: String, xf: Transform3D, high: float, col: Color, parent: Node = null) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 96
	l.outline_size = 0
	l.pixel_size = high / 70.0
	l.modulate = col
	l.shaded = false
	l.double_sided = false
	l.transform = xf
	(parent if parent != null else root).add_child(l)
	return l

# ---------- a course ----------

func set_skin(name_: String) -> void:
	if skin == name_:
		return
	skin = name_
	if engine != null and not track.is_empty():
		load_race(engine)

func load_race(p_engine) -> void:
	engine = p_engine
	track = engine.track
	if root != null:
		root.queue_free()
	root = Node3D.new()
	add_child(root)
	karts.clear()
	obj_nodes.clear()
	box_nodes.clear()
	start_lamps.clear()
	ghosts.clear()
	tv_at = Vector3.INF
	tv_lamp = null
	for c in cams:
		if is_instance_valid(c.cam):
			c.cam.queue_free()
	cams.clear()
	light = Looks.light_of(track, skull())
	wash = Vector3(0.62, 0.50, 0.92) if skull() else Vector3.ONE
	thing_mat.set_shader_parameter("tint", Vector3(0.74, 0.64, 0.98) if skull() else Vector3.ONE)
	for m in [car_mat, lit_mat]:
		m.set_shader_parameter("tint", Vector3(0.74, 0.64, 0.98) if skull() and m == lit_mat else Vector3.ONE)
	_apply_light()
	var road := Road.new()
	road_mat = road.material(self)
	rooms = Rooms.new()
	rooms.build(self)
	road.build(self)
	critters = Critters.new()
	critters.build(self)
	root.add_child(critters)
	extras = Extras.new()
	extras.w = self
	root.add_child(extras)
	extras.build()
	for b in engine.boxes:
		var mi := MeshInstance3D.new()
		mi.mesh = box_mesh
		mi.material_override = car_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = (b.pos as Vector3) + Vector3(0, 1.2, 0)
		root.add_child(mi)
		box_nodes.append(mi)
	_lay_skid_mesh()
	_hang_dust()
	if tv_at != Vector3.INF and str(track.light) == "tv":
		tv_lamp = OmniLight3D.new()
		tv_lamp.position = tv_at
		tv_lamp.omni_range = 190.0
		tv_lamp.omni_attenuation = 0.8
		tv_lamp.light_color = Color("8fb4ff")
		tv_lamp.light_energy = 2.4
		root.add_child(tv_lamp)
	for k in engine.karts:
		var kv := View.new()
		root.add_child(kv)
		kv.setup(self, k.id)
		karts.append(kv)
	update(0.0)

static func _rgb(c: Color) -> Vector3:
	var l := c.srgb_to_linear()
	return Vector3(l.r, l.g, l.b)

func _apply_light() -> void:
	var yaw := deg_to_rad(float(light.yaw))
	var high := deg_to_rad(float(light.high))
	var to_sun := Vector3(sin(yaw) * cos(high), sin(high), cos(yaw) * cos(high))
	var sky: ShaderMaterial = _env.sky.sky_material
	for q in [["top", light.sky], ["low", light.hz], ["sun", light.sun], ["sun_dir", to_sun], ["night", 1.0 if is_night() else 0.0]]:
		sky.set_shader_parameter(q[0], q[1])
	var room := Looks.room_of(track)
	var fl := (Looks.ROOMS[room].f1 as Color).srgb_to_linear()
	var hz := (light.hz as Color).lerp(light.sky, 0.35).srgb_to_linear()
	Looks.air = {"sun_dir": to_sun, "bounce": Vector3(fl.r, fl.g, fl.b) * wash, "above": Vector3(hz.r, hz.g, hz.b) * (0.8 if not is_night() else 1.5),
		"panes": 0 if str(track.light) == "dark" else (2 if room in ["garden", "greenhouse", "anthill"] else 1),
		"pane_k": Vector2(0.60, 1.22) if not is_night() else Vector2(0.72, 1.7), "mirror": 1.0 if quality > 0 else 0.6,
		"sun_c": _rgb(light.sun) * float(light.sun_e) * 0.9, "amb_c": _rgb(light.amb) * float(light.amb_e) * 0.86}
	var dim := float(Looks.ROOMS[room].get("dim", 1.0))      # white rooms would burn out
	Looks.air.sun_c *= dim
	Looks.air.amb_c *= dim
	for m in [thing_mat, car_mat, lit_mat]:
		for k in Looks.air:
			m.set_shader_parameter(k, Looks.air[k])
	_env.fog_enabled = true
	_env.fog_light_color = light.fog
	_env.fog_density = float(light.fog_d)
	_env.ambient_light_color = light.amb
	_env.ambient_light_energy = float(light.amb_e) * dim * 0.86
	_env.glow_enabled = quality == 2 or (quality == 1 and is_night())
	_sun.light_color = light.sun
	_sun.light_energy = float(light.sun_e) * dim
	_sun.rotation_degrees = Vector3(-float(light.high), float(light.yaw), 0)

func _hang_dust() -> void:
	if quality == 0:
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 2.0
	mm.mesh = q
	mm.instance_count = 220 if quality == 2 else 110
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(rng.randf() * 46.0, rng.randf() * 17.0, rng.randf() * 46.0)))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = Looks.material(Looks.DUST, {"tint": neon() if skull() else light.sun, "strength": 0.9 if is_night() else 0.6})
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-4000, -400, -4000), Vector3(8000, 800, 8000))
	root.add_child(node)

func _lay_skid_mesh() -> void:
	_skids = MultiMesh.new()
	_skids.transform_format = MultiMesh.TRANSFORM_3D
	var strip := PlaneMesh.new()
	strip.size = Vector2(0.24, 1.0)
	_skids.mesh = strip
	_skids.instance_count = SKIDS
	_skids.visible_instance_count = 0
	_skid_i = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = _skids
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.04, 0.03, 0.03, 0.42)
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-2000, -200, -2000), Vector3(4000, 400, 4000))
	root.add_child(node)

## One strip of rubber on the road under a sliding rear wheel.
func lay_skid(p: Vector3, heading: float, length: float) -> void:
	if _skids == null:
		return
	_skids.set_instance_transform(_skid_i % SKIDS, Transform3D(Basis(Vector3.UP, -heading - PI / 2.0).scaled_local(Vector3(1, 1, maxf(length, 0.3))), p))
	_skid_i += 1
	_skids.visible_instance_count = mini(_skid_i, SKIDS)

## The colour of what a wheel throws up off the road.
func ground_dust() -> Color:
	var c: Color = Looks.ROOMS[Looks.room_of(track)].f1
	return c.lerp(Color("e8dcc8"), 0.45) if Looks.room_of(track) not in ["greenhouse", "anthill", "garden"] else c.lerp(Color("b98a5a"), 0.5)

# ---------- looks, ghosts, the Garage ----------

func look_of(id: int) -> Dictionary:
	if looks.has(id):
		return looks[id]
	if id >= GHOST:
		return ghost_looks[id - GHOST] if id - GHOST < ghost_looks.size() else {"car": "stripe", "col": Color.WHITE}
	return {"car": str(Cars.CARS[id % 5].id), "col": Cars.paint(id), "racer": str(Cars.DRIVERS[id % 6].id)}

## A car changes its look mid-race (online: another phone's choice arrives).
func set_look(id: int, car: String, col: Color, more: Dictionary = {}) -> void:
	looks[id] = {"car": car, "col": col}
	looks[id].merge(more)
	if id < karts.size() and is_instance_valid(karts[id]):
		karts[id].build()

func add_ghosts(runs: Array) -> void:
	for g in ghosts:
		if is_instance_valid(g.view):
			g.view.queue_free()
	ghosts.clear()
	ghost_looks.clear()
	for i in runs.size():
		ghost_looks.append({"car": "stripe", "col": GHOST_COLORS[runs[i].kind]})
		var k = Eng.Kart.new()
		k.id = GHOST + i
		k.top = 33.0
		var kv := View.new()
		kv.ghost = true
		root.add_child(kv)
		kv.setup(self, k.id)
		ghosts.append({"k": k, "view": kv, "raw": runs[i].raw, "kind": runs[i].kind})

func _drive_ghosts(dt: float) -> void:
	for g in ghosts:
		var going := Ghosts.pose(g.k, g.raw, engine.t, track)
		g.view.sync(g.k, dt)
		var near := 99.0         # a ghost right on top of you would hide the road: it thins out as you come near
		if not cams.is_empty():
			near = engine.kart(int(cams[0].kart)).pos.distance_to(g.k.pos)
		g.view.visible = going and engine.t > -0.5
		g.view.ghost_mat.set_shader_parameter("strength", clampf(near / 9.0, 0.25, 1.0))

## The Garage: this world shows one car on a saucer instead of a race. Call turn(dt) each frame.
func preview(car: String, col: Color, more: Dictionary = {}) -> void:
	looks[0] = {"car": car, "col": col}
	looks[0].merge(more)
	if _preview != null:
		_preview.build()
		return
	engine = null
	root = Node3D.new()
	add_child(root)
	track = {"id": "garage", "on": "", "place": 0, "light": "morning"}
	light = Looks.light_of(track, skull())
	light.yaw = 152.0        # from over the shoulder of whoever looks
	light.high = 44.0
	_apply_light()
	_env.fog_enabled = false
	_env.glow_enabled = quality > 0
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color("1a1024") if skull() else Color("4f9ea3")
	_sun.directional_shadow_max_distance = 34.0
	var st := new_st()       # a china saucer on a checked cloth
	cyl(st, at(0, -0.62, 0), 2.2, 3.6, 0.5, Color("cbc3b0"), 44)
	cyl(st, at(0, -0.13, 0), 3.6, 3.56, 0.12, Color("4a86c4") if not skull() else Color("2a8a12"), 44)
	cyl(st, at(0, -0.02, 0), 3.2, 3.2, 0.02, Color("d3cbb8"), 44)
	for x in range(-9, 9):
		for z in range(-9, 9):
			var c := Color("d8483c") if (x + z) % 2 == 0 else Color("f3ead6")
			quad(st, Vector3(x * 1.6, -0.63, z * 1.6), Vector3(x * 1.6 + 1.6, -0.63, z * 1.6), Vector3(x * 1.6 + 1.6, -0.63, z * 1.6 + 1.6), Vector3(x * 1.6, -0.63, z * 1.6 + 1.6), c.darkened(0.25 if not skull() else 0.6), Vector3.UP)
	for x in range(-14, 14):      # the kitchen wall far behind, in stripes, and its shelf
		quad(st, Vector3(x * 3.0 + 3.0, -2.0, 22.0), Vector3(x * 3.0, -2.0, 22.0), Vector3(x * 3.0, 16.0, 22.0), Vector3(x * 3.0 + 3.0, 16.0, 22.0), (Color("6fbcbf") if x % 2 == 0 else Color("5fabaf")) if not skull() else (Color("2a1a44") if x % 2 == 0 else Color("23153a")), Vector3(0, 0, -1))
	box(st, at(0, 5.6, 20.5), Vector3(80, 0.4, 3.0), Color("a8703f") if not skull() else Color("3a2650"))
	mesh_of(st, lit_mat)
	for q in [["mug_a", Vector3(-7.0, 5.8, 20.4), 0.9], ["jam_a", Vector3(-11.0, 5.8, 20.4), 0.8], ["sugar", Vector3(6.0, 5.8, 20.4), 0.8], ["jam_a", Vector3(10.5, 5.8, 20.4), 0.8], ["mug_a", Vector3(-6.6, -0.6, 6.0), 0.45], ["jam_a", Vector3(6.4, -0.6, 6.4), 0.42], ["sugar", Vector3(-4.6, -0.6, 2.4), 0.5], ["cookie", Vector3(4.9, -0.6, 2.6), 0.5]]:
		var mi := MeshInstance3D.new()
		mi.mesh = Parts.mesh(q[0])
		mi.material_override = thing_mat
		mi.position = q[1]
		mi.scale = Vector3.ONE * float(q[2])
		root.add_child(mi)
	_preview = View.new()
	root.add_child(_preview)
	_preview.setup(self, 0)
	var cam := Camera3D.new()
	cam.fov = 34.0
	add_child(cam)
	cam.look_at_from_position(Vector3(0, 2.7, -7.4), Vector3(0, 0.62, 0), Vector3.UP)
	cam.make_current()

func turn(dt: float) -> void:
	clock += dt
	if _preview != null:
		_preview.turn(dt)

# ---------- cameras ----------

## A chase camera on a car. `parent`: the SubViewport that shows it (null = this world's own).
func add_camera(kart_id: int, parent: Node = null) -> Camera3D:
	var cam := Camera3D.new()
	cam.fov = 70.0
	cam.near = 0.12
	cam.far = 1100.0
	if quality == 2:             # far off it goes soft, as in a photograph of something small
		var lens := CameraAttributesPractical.new()
		lens.dof_blur_far_enabled = true
		lens.dof_blur_far_distance = 95.0
		lens.dof_blur_far_transition = 160.0
		lens.dof_blur_amount = 0.045
		cam.attributes = lens
	(parent if parent != null else self).add_child(cam)
	cams.append({"cam": cam, "kart": kart_id, "yaw": engine.kart(kart_id).a, "fov": 70.0, "orbit": 0.0})
	_place_camera(cams[-1], 1.0, true)
	return cam

func snap_cameras() -> void:
	for c in cams:
		_place_camera(c, 1.0, true)

## Low behind the car: from down here a jam jar is a tower.
func _place_camera(c: Dictionary, dt: float, snap: bool = false) -> void:
	var who := int(c.kart)
	if engine.kart(who).out and not engine.results().is_empty():    # Knockout: out, so watch the leader
		who = int(engine.results()[0])
	var k = engine.kart(who)
	var cam: Camera3D = c.cam
	var kp := Vector3(k.pos.x, k.y, k.pos.y)
	if k.finished or engine.t < -3.0:
		# a slow circle round the car: before the lights, and after the flag
		c.orbit = float(c.orbit) + dt * 0.5
		var ang: float = k.a + PI + sin(float(c.orbit)) * 1.2 if engine.t < 0.0 else k.a + float(c.orbit)
		var want := kp + Vector3(cos(ang) * 6.0, 1.9, sin(ang) * 6.0)
		cam.position = want if snap else cam.position.lerp(want, clampf(dt * 3.0, 0.0, 1.0))
		cam.look_at(kp + Vector3(0, 1.3, 0))
		return
	c.yaw = lerp_angle(float(c.yaw), k.a - 0.16 * k.drift, clampf(dt * 5.5, 0.0, 1.0)) if not snap else k.a
	var fwd := Vector3(cos(float(c.yaw)), 0, sin(float(c.yaw)))
	var want := kp - fwd * 6.0 + Vector3(0, 2.15, 0)
	var back: int = posmod(int(k.idx) - 3, int(track.n))       # just off a step the road is still high behind it: stay above that
	if track.hole[back] == 0 and k.fall_t <= 0.0:
		want.y = maxf(want.y, (track.pos[back] as Vector3).y + float(track.rise[back]) + 1.5)
	if k.fall_t > 0.0:
		want = cam.position
	cam.position = want if snap else cam.position.lerp(want, clampf(dt * 10.0, 0.0, 1.0))
	if shake > 0.0:
		cam.position += Vector3(sin(clock * 61.0), sin(clock * 73.0 + 1.0), sin(clock * 57.0 + 2.0)) * shake * 0.16
	cam.look_at(kp + fwd * 5.0 + Vector3(0, 2.35, 0))
	var fast: float = 1.0 if k.boost_t > 0.0 else 0.0
	c.fov = lerpf(float(c.fov), 68.0 + 8.0 * clampf(k.f / k.top, 0.0, 1.0) + 11.0 * fast, clampf(dt * 4.0, 0.0, 1.0))
	cam.fov = c.fov

# ---------- every frame ----------

func update(dt: float) -> void:
	if engine == null or track.is_empty():
		return
	clock += dt
	shake = maxf(0.0, shake - dt * 1.6)
	for kv in karts:
		kv.sync(engine.kart(kv.id), dt)
	if not ghosts.is_empty():
		_drive_ghosts(dt)
	critters.update(dt)
	for i in box_nodes.size():
		var mi: MeshInstance3D = box_nodes[i]
		mi.visible = float(engine.boxes[i].t) <= 0.0
		if mi.visible:
			mi.rotation = Vector3(0.16 * sin(clock * 2.0 + i), clock * 1.5 + i, 0.16 * cos(clock * 1.6 + i))
			mi.position.y = float((engine.boxes[i].pos as Vector3).y) + 1.2 + 0.15 * sin(clock * 2.6 + i * 0.7)
	pad_mat.albedo_color = (neon() * (1.1 if quality > 0 else 1.0)).lerp(Color("ff5a1a") if not skull() else Color("b48cff"), 0.5 + 0.5 * sin(clock * 9.0))
	_show_objs()
	if extras != null:
		extras.update(dt)
	if tv_lamp != null:          # the film flickers over the walls
		tv_lamp.light_energy = 2.2 + 0.7 * sin(clock * 5.3) * sin(clock * 1.7) + (0.8 if fmod(clock * 0.43, 1.0) < 0.08 else 0.0)
		tv_lamp.light_color = Color("8fb4ff").lerp(Color("ffb890"), 0.5 + 0.5 * sin(clock * 0.9))
	for c in cams:
		_place_camera(c, dt)
	for i in start_lamps.size():
		# red one by one with 3, 2, 1; all green from GO until the field has gone
		var c := Color(0.16, 0.05, 0.05)
		if engine.t >= 0.0 and engine.t < 6.0:
			c = Color(0.25, 1.5, 0.4)
		elif engine.t < 0.0 and engine.t >= -3.0 + i:
			c = Color(1.7, 0.22, 0.16)
		start_lamps[i].albedo_color = c

func _show_objs() -> void:
	var seen := {}
	for o in engine.objs:
		seen[o.id] = true
		var node: Node3D = obj_nodes.get(o.id)
		if node == null:
			node = _make_obj(int(o.kind))
			root.add_child(node)
			obj_nodes[o.id] = node
		var p: Vector2 = o.pos
		match int(o.kind):
			Eng.SEEKER:
				var np := Vector3(p.x, float(o.y), p.y)
				if np.distance_squared_to(node.position) > 0.0004 and float(o.t) > 0.03:
					node.look_at_from_position(np, np + (np - node.position), Vector3.UP)
				else:
					node.position = np
				node.get_child(1).rotation.z = clock * 16.0          # its key
			Eng.BOUNCER:
				node.position = Vector3(p.x, float(o.y) + 0.85, p.y)
				var v: Vector2 = o.vel
				if v.length() > 0.1:
					node.rotate(Vector3(v.y, 0, -v.x).normalized(), get_process_delta_time() * v.length() / 0.85)
			Eng.SKYFALL:
				node.position = Vector3(p.x, float(o.y) + 0.12, p.y)
				var u := clampf(float(o.t) / 2.4, 0.0, 1.0)
				node.get_child(0).scale = Vector3.ONE * (1.0 + 0.10 * sin(clock * 14.0))
				# the swatter hangs back, then whips down
				var down := pow(clampf((u - 0.86) / 0.14, 0.0, 1.0), 2.0)
				node.get_child(1).rotation.x = lerpf(1.25 + 0.08 * sin(clock * 7.0), 0.0, down)
			_:
				node.position = Vector3(p.x, float(o.y) + 0.03, p.y)
		# what is about to run out shrinks away over its last moments
		if int(o.kind) != Eng.SKYFALL:
			var left: float = (90.0 if int(o.kind) == Eng.SLICK else 7.0) - float(o.t)
			node.scale = Vector3.ONE * clampf(left / (3.0 if int(o.kind) == Eng.SLICK else 0.7), 0.05, 1.0)
	for id in obj_nodes.keys():
		if not seen.has(id):
			obj_nodes[id].queue_free()
			obj_nodes.erase(id)

func _make_obj(kind: int) -> Node3D:
	var node := Node3D.new()
	var st := new_st()
	match kind:
		Eng.SEEKER:           # a wind-up tin mouse
			ball(st, Transform3D(Basis.from_scale(Vector3(0.8, 0.8, 1.35)), Vector3(0, 0.75, 0.1)), 0.9, Color(0.60, 0.64, 0.72, 0.38), 16, 10)
			ball(st, at(0, 0.62, -1.25), 0.2, Color(0.95, 0.35, 0.45, 0.38), 10, 6)
			for sx in [-1.0, 1.0]:
				ball(st, Transform3D(Basis.from_scale(Vector3(1, 1, 0.35)), Vector3(sx * 0.52, 1.42, -0.42)), 0.42, Color(0.95, 0.55, 0.62, 0.38), 12, 7)
				ball(st, at(sx * 0.3, 0.98, -0.95), 0.12, Color(0.05, 0.05, 0.08, 0.38), 8, 5)
				cyl(st, Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(sx * 0.72 + 0.09, 0.28, 0.5)), 0.3, 0.3, 0.18, Color(0.15, 0.15, 0.2, 1), 10)
			for k in 6:
				rod(st, Vector3(sin(k * 0.8) * 0.2, 0.5, 1.2 + k * 0.3), Vector3(sin((k + 1) * 0.8) * 0.2, 0.5, 1.5 + k * 0.3), 0.07, Color(0.95, 0.55, 0.62, 0.67), 6)
			mesh_of(st, car_mat, node)
			var key := new_st()
			rod(key, Vector3.ZERO, Vector3(0, 0, 0.5), 0.07, Color(0.9, 0.72, 0.2, 0.19), 8)
			for sx in [-1.0, 1.0]:
				ring(key, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(sx * 0.26, 0, 0.55)), 0.22, 0.07, Color(0.9, 0.72, 0.2, 0.19), 12, 6)
			mesh_of(key, car_mat, node).position = Vector3(0, 1.35, 0.85)
		Eng.BOUNCER:          # a glass marble
			ball(st, Transform3D.IDENTITY, 0.85, Color(0.16, 0.62, 0.86, 0.38), 20, 12)
			for k in 3:
				ring(st, Transform3D(Basis(Vector3(1, 0.3 * k, 0.5).normalized(), 1.1 * k), Vector3.ZERO), 0.72, 0.17, [Color(1, 0.8, 0.2, 0.38), Color(1, 0.35, 0.3, 0.38), Color(1, 1, 1, 0.38)][k], 18, 5)
			mesh_of(st, car_mat, node)
		Eng.SLICK:            # butter, trodden flat
			for q in [[0.0, 0.0, 1.7], [1.0, 0.7, 0.95], [-0.95, -0.7, 0.8], [0.5, -1.2, 0.55]]:
				ball(st, Transform3D(Basis.from_scale(Vector3(1, 0.10, 1)), Vector3(q[0], 0.03, q[1])), float(q[2]), Color(0.98, 0.82, 0.28, 0.38), 18, 6)
			rbox(st, Transform3D(Basis(Vector3.UP, 0.5), Vector3(0.1, 0.32, 0.0)), Vector3(1.2, 0.5, 0.8), Color(1.0, 0.88, 0.42, 0.38), 0.16)
			mesh_of(st, car_mat, node).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		Eng.SKYFALL:          # its shadow on the road, and the fly swatter on a long handle
			var ring_st := new_st()
			var r := Eng.SKY_R
			for k in 4:
				var b := Basis(Vector3.UP, k * PI / 2.0)
				box(ring_st, Transform3D(b, b * Vector3(0, 0, r)), Vector3(r * 2.0 + 0.3, 0.06, 0.34), Color("e0301e"))
			mesh_of(ring_st, glow_mat, node).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var arm := Node3D.new()
			node.add_child(arm)
			arm.position = Vector3(0, 0.2, 26.0)
			var red := Color(0.90, 0.20, 0.18, 0.38)
			for k in 9:
				var x := -r + k * r / 4.0
				rod(st, Vector3(x, 0, -26.0 - r), Vector3(x, 0, -26.0 + r), 0.13, red, 5)
				rod(st, Vector3(-r, 0, -26.0 + x), Vector3(r, 0, -26.0 + x), 0.13, red, 5)
			for q in [[-r, -r, r, -r], [r, -r, r, r], [r, r, -r, r], [-r, r, -r, -r]]:
				rod(st, Vector3(q[0], 0, -26.0 + q[1]), Vector3(q[2], 0, -26.0 + q[3]), 0.38, red, 8)
			rod(st, Vector3(0, 0, -26.0 + r), Vector3.ZERO, 0.34, Color(0.8, 0.82, 0.86, 0.19), 8)
			mesh_of(st, car_mat, arm)
	return node

## A flash where something went off.
func blast(p: Vector2, y: float, radius: float = Eng.SKY_R, col: Color = Color("ffb02e")) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 14
	sm.rings = 7
	mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(p.x, y + 0.5, p.y)
	mi.scale = Vector3.ONE * 0.5
	root.add_child(mi)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * radius, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, 0.45)
	tw.tween_callback(mi.queue_free)

# ---------- shared shapes ----------

## A wheel of radius 1, its axle along x, the outside towards +x: whitewall-free tyre, chrome dish, five spokes, a cap.
func _make_wheel() -> ArrayMesh:
	var st := new_st()
	var tyre := Color(0.09, 0.09, 0.11, 1.0)
	var rim := Color(0.86, 0.88, 0.92, 0.19)
	var deep := Color(0.42, 0.44, 0.48, 0.67)
	var prof := [[-0.2, 0.0, tyre], [-0.2, 0.7, tyre], [-0.17, 0.92, tyre], [-0.1, 1.0, tyre], [0.1, 1.0, tyre], [0.17, 0.92, tyre],
		[0.2, 0.72, tyre], [0.19, 0.67, rim], [0.12, 0.6, rim], [0.08, 0.56, deep], [0.08, 0.0, deep]]
	var seg := 28
	for i in prof.size() - 1:
		var p0: Array = prof[i]
		var p1: Array = prof[i + 1]
		var slope := Vector2(float(p0[1]) - float(p1[1]), float(p1[0]) - float(p0[0])).normalized()
		for sg in seg:
			var a0 := TAU * sg / seg
			var a1 := TAU * (sg + 1) / seg
			for c in [[p0, a0], [p1, a1], [p0, a1], [p0, a0], [p1, a0], [p1, a1]]:
				var pp: Array = c[0]
				var a: float = c[1]
				st.set_color(pp[2])
				st.set_normal(Vector3(slope.x, cos(a) * slope.y, sin(a) * slope.y))
				st.add_vertex(Vector3(float(pp[0]), cos(a) * float(pp[1]), sin(a) * float(pp[1])))
	for k in 5:
		var b := Basis(Vector3.RIGHT, k * TAU / 5.0)
		rbox(st, Transform3D(b, b * Vector3(0.12, 0.3, 0)), Vector3(0.09, 0.6, 0.18), rim, 0.04)
	ball(st, Transform3D(Basis.from_scale(Vector3(0.6, 1, 1)), Vector3(0.14, 0, 0)), 0.15, rim, 10, 6)
	return st.commit()

## What the items come in: a small wrapped present with a bow and a "?" on each side.
func _make_present() -> ArrayMesh:
	var st := new_st()
	var paper := Color(0.95, 0.35, 0.16, 0.38)
	var band := Color(1.0, 0.86, 0.30, 0.38)
	rbox(st, Transform3D.IDENTITY, Vector3.ONE * 1.5, paper, 0.10)
	for x in [-0.52, 0.52]:
		box(st, at(x, 0, 0), Vector3(0.16, 1.54, 1.54), band)
		box(st, at(0, 0, x), Vector3(1.54, 1.54, 0.16), band)
	for sx in [-1.0, 1.0]:
		ring(st, Transform3D(Basis(Vector3.BACK, sx * 0.6) * Basis(Vector3.RIGHT, PI / 2.0) * Basis.from_scale(Vector3(1.0, 1.6, 0.7)), Vector3(sx * 0.3, 0.98, 0)), 0.26, 0.08, band, 12, 6)
	ball(st, at(0, 0.84, 0), 0.15, band, 8, 5)
	var white := Color(1, 1, 1, 0.03)
	var strokes := [[-0.2, 0.3, 0.16, 0.12], [0.0, 0.42, 0.28, 0.12], [0.2, 0.28, 0.12, 0.26], [0.09, 0.09, 0.18, 0.12], [0.0, -0.04, 0.12, 0.2], [0.0, -0.36, 0.14, 0.14]]
	for face in 4:
		var b := Basis(Vector3.UP, face * PI / 2.0)
		for sq in strokes:
			box(st, Transform3D(b, b * Vector3(float(sq[0]), float(sq[1]), 0.77)), Vector3(float(sq[2]), float(sq[3]), 0.04), white)
	return st.commit()
