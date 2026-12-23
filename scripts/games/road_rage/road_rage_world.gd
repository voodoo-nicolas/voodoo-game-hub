extends Node3D

## Road Rage: the 3D world. Everything is built in code from the track's centre line
## (road_rage_tracks.gd): the road ribbon, kerbs, shoulders, barriers, banks, a start arch, boost
## pads, item boxes, scenery for six themes (as MultiMeshes), the karts and whatever is flying or
## lying on the road. It only SHOWS the race: road_rage_engine.gd decides everything.
## Shapes are vertex-coloured boxes, tubes and balls merged into a few meshes (no model files).

const Tracks = preload("res://scripts/games/road_rage/road_rage_tracks.gd")
const Eng = preload("res://scripts/games/road_rage/road_rage_engine.gd")
const Cars = preload("res://scripts/games/road_rage/road_rage_cars.gd")       # paints and vehicles (looks only)
const Themes = preload("res://scripts/games/road_rage/road_rage_themes.gd")   # round-3 tracks + the Viral Lap

const KART_COLORS := [Color("e5392f"), Color("f5c518"), Color("3ed6a0"), Color("3aa0ff"), Color("a35bd6"), Color("9aa3ad")]
const TURBO_COLORS := [Color("4fc3ff"), Color("ff9a2e"), Color("c86bff")]
const THEMES := {
	"meadow": {"sky": Color("3f8fe8"), "hz": Color("ffd9a0"), "ground": Color("4f9b3a"), "shoulder": Color("63b548"), "road": Color("5a5d66"),
		"sun": Color("fff1d0"), "sun_e": 1.3, "fog": Color("ffe2b8"), "fog_d": 0.0016, "mud": Color("6b4a2a"), "floor": -0.6},
	"desert": {"sky": Color("3a9ad9"), "hz": Color("f7e3b0"), "ground": Color("d9b36a"), "shoulder": Color("e6c583"), "road": Color("6a5f58"),
		"sun": Color("fff4dc"), "sun_e": 1.5, "fog": Color("f3dfae"), "fog_d": 0.0018, "mud": Color("b58f4a"), "floor": -0.6},
	"snow": {"sky": Color("6fa8dc"), "hz": Color("e8f1fb"), "ground": Color("e9f0f7"), "shoulder": Color("f7fbff"), "road": Color("7d8794"),
		"sun": Color("f2f6ff"), "sun_e": 1.2, "fog": Color("e3edf8"), "fog_d": 0.003, "mud": Color("b9d6ef"), "floor": -0.6},
	"city": {"sky": Color("0a0d2a"), "hz": Color("3a1a5c"), "ground": Color("15182b"), "shoulder": Color("1d2038"), "road": Color("3a3d4d"),
		"sun": Color("8fa0ff"), "sun_e": 0.7, "fog": Color("2a1650"), "fog_d": 0.002, "mud": Color("222222"), "floor": -0.05},
	"lava": {"sky": Color("1a0806"), "hz": Color("7a2a10"), "ground": Color("ff5a1a"), "shoulder": Color("2a1c1a"), "road": Color("3a3030"),
		"sun": Color("ffb080"), "sun_e": 0.9, "fog": Color("5a1a08"), "fog_d": 0.004, "mud": Color("222222"), "floor": 0.0},
	"sky": {"sky": Color("2f6fe0"), "hz": Color("bfe6ff"), "ground": Color("ffffff"), "shoulder": Color("dfefff"), "road": Color("8fb8e8"),
		"sun": Color("ffffff"), "sun_e": 1.4, "fog": Color("cfeaff"), "fog_d": 0.0014, "mud": Color("222222"), "floor": 0.0},
}

var engine
var track: Dictionary = {}
var pal: Dictionary = {}
var skin := "classic"
var color_shift := 0      # (before the Garage: the player's colour as a shift along KART_COLORS; unused now)
## How each kart looks: kart id -> {"car": vehicle id, "col": Color}. The game fills it before
## load_race(); a kart it does not name wears the plain kart in its own colour.
var looks := {}
var _preview: KartView = null   # the Garage's turntable (preview())
## Skid marks: SKIDS dark strips on the road, one MultiMesh; the oldest is laid again when all are down.
const SKIDS := 520
var _skids: MultiMesh
var _skid_i := 0
var _puff_mat: StandardMaterial3D    # dust and tyre smoke: soft see-through squares that face the camera
var _puff_mesh: QuadMesh
var _clod_mesh: BoxMesh
var clock := 0.0
var karts: Array = []       # KartView
var obj_nodes := {}         # engine object id -> Node3D
var box_nodes: Array = []
var cams: Array = []        # [{cam, kart, yaw, fov}]
var _root: Node3D           # everything of the current track (freed on the next load)
var _lit: StandardMaterial3D
var _glow: StandardMaterial3D
var _pad_mat: StandardMaterial3D
var _box_mat: StandardMaterial3D
var _floor_mat: StandardMaterial3D
var _wheel_mesh: ArrayMesh
var _env: Environment
var _sun: DirectionalLight3D
var _obj_meshes := {}
var _sectors: Array = []    # the Viral Lap: one palette per stretch (empty on every other track)
var _now: Dictionary = {}   # the sky / light / fog showing now (eased towards the stretch the camera is in)

func _ready() -> void:
	_lit = StandardMaterial3D.new()
	_lit.vertex_color_use_as_albedo = true
	_lit.roughness = 0.9
	_lit.metallic_specular = 0.0     # no sky sheen: it washed every colour out to pastel
	_lit.cull_mode = BaseMaterial3D.CULL_DISABLED
	_glow = StandardMaterial3D.new()
	_glow.vertex_color_use_as_albedo = true
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	_pad_mat = _glow.duplicate()
	_box_mat = StandardMaterial3D.new()
	_box_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_box_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_box_mat.albedo_color = Color(1, 0.8, 0.2, 0.75)
	var we := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = Sky.new()
	_env.sky.sky_material = ProceduralSkyMaterial.new()
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.fog_enabled = true
	_env.fog_sky_affect = 0.25
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR   # filmic turned the flat cartoon colours pastel
	we.environment = _env
	add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-52, 35, 0)
	_sun.shadow_enabled = false
	add_child(_sun)
	_wheel_mesh = _make_wheel()
	# a soft round puff, painted once
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var r := Vector2(x - 15.5, y - 15.5).length() / 15.5
			img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - r, 0.0, 1.0) * clampf(1.6 - r, 0.0, 1.0)))
	_puff_mat = StandardMaterial3D.new()
	_puff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_puff_mat.albedo_texture = ImageTexture.create_from_image(img)
	_puff_mat.vertex_color_use_as_albedo = true
	_puff_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_puff_mat.billboard_keep_scale = true
	_puff_mesh = QuadMesh.new()
	_puff_mesh.size = Vector2(1.0, 1.0)
	_clod_mesh = BoxMesh.new()
	_clod_mesh.size = Vector3.ONE * 0.1

# ---------- shape helpers (vertex-coloured, into a SurfaceTool) ----------

static func new_st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

static func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, nrm: Vector3 = Vector3.ZERO) -> void:
	if nrm == Vector3.ZERO:
		nrm = (b - a).cross(d - a).normalized()
		if nrm.y < 0.0:
			nrm = -nrm
	for v in [a, b, c, a, c, d]:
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
		var shade := col if n.y > 0.5 else (col.darkened(0.28) if n.y < -0.5 else col.darkened(0.1 + 0.08 * absf(n.x)))
		var wn := (xf.basis * n).normalized()
		for p in [c - u - v, c + u - v, c + u + v, c - u - v, c + u + v, c - u + v]:
			st.set_color(shade)
			st.set_normal(wn)
			st.add_vertex(xf * p)

## A tube / cone standing on y = 0 (r1 at the bottom, r2 at the top), with a lid when r2 > 0.
static func cyl(st: SurfaceTool, xf: Transform3D, r1: float, r2: float, h: float, col: Color, seg: int = 8) -> void:
	for s in seg:
		var a0 := TAU * s / seg
		var a1 := TAU * (s + 1) / seg
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var pts := [d0 * r1, d1 * r1, d1 * r2 + Vector3(0, h, 0), d0 * r1, d1 * r2 + Vector3(0, h, 0), d0 * r2 + Vector3(0, h, 0)]
		var nrm := [d0, d1, d1, d0, d1, d0]
		for i in 6:
			st.set_color(col)
			st.set_normal((xf.basis * nrm[i]).normalized())
			st.add_vertex(xf * pts[i])
		if r2 > 0.0:
			for p in [Vector3(0, h, 0), d0 * r2 + Vector3(0, h, 0), d1 * r2 + Vector3(0, h, 0)]:
				st.set_color(col.lightened(0.08))
				st.set_normal((xf.basis * Vector3.UP).normalized())
				st.add_vertex(xf * p)

static func ball(st: SurfaceTool, xf: Transform3D, r: float, col: Color, seg: int = 8, rings: int = 5) -> void:
	for i in rings:
		var p0 := PI * i / rings
		var p1 := PI * (i + 1) / rings
		for s in seg:
			var a0 := TAU * s / seg
			var a1 := TAU * (s + 1) / seg
			var q := [Vector3(sin(p0) * cos(a0), cos(p0), sin(p0) * sin(a0)), Vector3(sin(p0) * cos(a1), cos(p0), sin(p0) * sin(a1)),
				Vector3(sin(p1) * cos(a1), cos(p1), sin(p1) * sin(a1)), Vector3(sin(p1) * cos(a0), cos(p1), sin(p1) * sin(a0))]
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_color(col)
				st.set_normal((xf.basis * q[k]).normalized())
				st.add_vertex(xf * (q[k] * r))

static func at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))

func _mesh(st: SurfaceTool, mat: Material, parent: Node = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	(parent if parent != null else _root).add_child(mi)
	return mi

# ---------- palette ----------

func set_skin(name_: String) -> void:
	if skin == name_:
		return
	skin = name_
	if engine != null and not track.is_empty():
		load_race(engine)

func _voodoo() -> bool:
	return skin == "voodoo"

func _palette(theme: String) -> Dictionary:
	var p: Dictionary = (Themes.PALETTES[theme] if Themes.PALETTES.has(theme) else THEMES[theme]).duplicate()
	return _skinned(p, theme)

## Skull mode's version of a palette (also of each stretch of the Viral Lap).
func _skinned(p: Dictionary, theme: String) -> Dictionary:
	if _voodoo():
		# the same place at a witching hour: black-violet sky, sickly green light
		p.sky = Color("07040f")
		p.hz = Color("2a0f3a")
		p.sun = Color("b48cff")
		p.sun_e = 0.75
		p.fog = Color("1a0a26")
		if theme != "lava":
			p.ground = (p.ground as Color).darkened(0.6).lerp(Color("2a0f3a"), 0.35)
		p.shoulder = (p.shoulder as Color).darkened(0.55).lerp(Color("2a0f3a"), 0.3)
		p.road = (p.road as Color).darkened(0.35)
	return p

func _neon() -> Color:
	return Color("39ff14") if _voodoo() else Color("ffd23f")

# ---------- building a track ----------

func load_race(p_engine) -> void:
	engine = p_engine
	track = engine.track
	if _root != null:
		_root.queue_free()
	_root = Node3D.new()
	add_child(_root)
	karts.clear()
	obj_nodes.clear()
	box_nodes.clear()
	for c in cams:
		if is_instance_valid(c.cam):
			c.cam.queue_free()
	cams.clear()
	pal = _palette(str(track.theme))
	_sectors.clear()
	if track.theme == "viral":
		for sc in Themes.SECTORS:
			var sp: Dictionary = (pal as Dictionary).duplicate()
			for key in ["sky", "hz", "ground", "shoulder", "sun", "sun_e", "fog", "fog_d"]:
				sp[key] = sc[key]
			_sectors.append(_skinned(sp, "viral"))
	_now = (pal as Dictionary).duplicate()
	_apply_sky(_now)
	_build_road()
	_build_floor()
	_build_scenery()
	for b in engine.boxes:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE * 1.5
		mi.mesh = bm
		mi.material_override = _box_mat
		mi.position = (b.pos as Vector3) + Vector3(0, 1.3, 0)
		_root.add_child(mi)
		box_nodes.append(mi)
	_skids = MultiMesh.new()
	_skids.transform_format = MultiMesh.TRANSFORM_3D
	var strip := PlaneMesh.new()
	strip.size = Vector2(0.3, 1.0)
	_skids.mesh = strip
	_skids.instance_count = SKIDS
	_skids.visible_instance_count = 0
	_skid_i = 0
	var skid_node := MultiMeshInstance3D.new()
	skid_node.multimesh = _skids
	var skid_mat := StandardMaterial3D.new()
	skid_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skid_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skid_mat.albedo_color = Color(0.03, 0.03, 0.04, 0.5) if track.theme != "snow" else Color(0.75, 0.82, 0.9, 0.7)
	skid_node.material_override = skid_mat
	_root.add_child(skid_node)
	for k in engine.karts:
		var kv := KartView.new()
		kv.setup(self, k.id)
		_root.add_child(kv)
		karts.append(kv)
	update(0.0)

## One strip of rubber on the road under a sliding rear wheel.
func lay_skid(p: Vector3, heading: float, length: float) -> void:
	if _skids == null:
		return
	var b := Basis(Vector3.UP, -heading - PI / 2.0).scaled(Vector3(1, 1, maxf(length, 0.3)))
	_skids.set_instance_transform(_skid_i % SKIDS, Transform3D(b, p))
	_skid_i += 1
	_skids.visible_instance_count = mini(_skid_i, SKIDS)

## The colour of what a wheel throws up beside the road at sample i.
func ground_dust(i: int) -> Color:
	var c: Color = _pal_at(i).shoulder
	return c.lerp(Color("c9b08a"), 0.35) if track.theme not in ["snow", "city", "lava", "newyork"] else c.lightened(0.15)

## Sky, light and fog from a palette (the Viral Lap changes them as you drive).
func _apply_sky(p: Dictionary) -> void:
	var sky: ProceduralSkyMaterial = _env.sky.sky_material
	sky.sky_top_color = p.sky
	sky.sky_horizon_color = p.hz
	sky.ground_horizon_color = p.hz
	sky.ground_bottom_color = (p.hz as Color).darkened(0.3)
	_env.ambient_light_color = (p.hz as Color).lerp(Color.WHITE, 0.6)
	_env.ambient_light_energy = 0.4 if (track.theme in ["city", "lava"] or _voodoo() or float(p.sun_e) < 1.0) else 0.45
	_env.fog_light_color = p.fog
	_env.fog_density = p.fog_d
	_sun.light_color = p.sun
	_sun.light_energy = float(p.sun_e) * 0.72
	if _floor_mat != null and _floor_mat.albedo_texture == null:
		_floor_mat.albedo_color = p.ground

## The ground colours at sample i: the track's own, or on the Viral Lap those of the stretch it is
## in, blended over a few samples where two stretches meet.
func _pal_at(i: int) -> Dictionary:
	if _sectors.is_empty():
		return pal
	var n: int = track.n
	var f := float(posmod(i, n)) * _sectors.size() / n
	var s0 := int(f) % _sectors.size()
	var u := clampf((f - int(f) - 0.9) / 0.1, 0.0, 1.0)
	if u <= 0.0:
		return _sectors[s0]
	var a: Dictionary = _sectors[s0]
	var b: Dictionary = _sectors[(s0 + 1) % _sectors.size()]
	return {"ground": (a.ground as Color).lerp(b.ground, u), "shoulder": (a.shoulder as Color).lerp(b.shoulder, u)}

func _edge(i: int, d: float, lift: float = 0.0) -> Vector3:
	var p := Tracks.at(track, i, d)
	p.y += lift
	return p

func _build_road() -> void:
	var n: int = track.n
	var half: float = track.half
	var limit: float = track.limit
	var edge: String = track.edge
	var floor_y: float = pal.floor
	var road := new_st()
	var lit := new_st()
	var glow := new_st()
	for i in n:
		var v0 := float(i) * float(track.step) / 8.0
		var v1 := float(i + 1) * float(track.step) / 8.0
		var corners := [_edge(i, -half, 0.03), _edge(i, half, 0.03), _edge(i + 1, half, 0.03), _edge(i + 1, -half, 0.03)]
		var uvs := [Vector2(0, v0), Vector2(1, v0), Vector2(1, v1), Vector2(0, v1)]
		for k in [0, 1, 2, 0, 2, 3]:
			road.set_uv(uvs[k])
			road.set_normal(Vector3.UP)
			road.add_vertex(corners[k])
		var stripe := (i / 2) % 2 == 0
		var gp: Dictionary = _pal_at(i)
		for s in [-1.0, 1.0]:
			var e0 := _edge(i, s * half)
			var e1 := _edge(i + 1, s * half)
			if edge == "grass":
				var kerb := Color("e23b2e") if stripe else Color("f4f4f4")
				if _voodoo():
					kerb = Color("39ff14") if stripe else Color("140a1c")
				quad(lit, _edge(i, s * half, 0.05), _edge(i, s * (half + 1.2), 0.05), _edge(i + 1, s * (half + 1.2), 0.05), _edge(i + 1, s * half, 0.05), kerb, Vector3.UP)
				quad(lit, e0, _edge(i, s * limit), _edge(i + 1, s * limit), e1, gp.shoulder, Vector3.UP)
				# tyre barrier, then the bank down to the land
				var b0 := _edge(i, s * limit)
				var b1 := _edge(i + 1, s * limit)
				var tyre := Color("2b2b33") if stripe else Color("d9d9de")
				quad(lit, b0, b1, b1 + Vector3(0, 1.0, 0), b0 + Vector3(0, 1.0, 0), tyre, Vector3(-track.right[i].x * s, 0, -track.right[i].y * s))
				var o0 := _edge(i, s * (limit + 34.0))
				var o1 := _edge(i + 1, s * (limit + 34.0))
				o0.y = floor_y
				o1.y = floor_y
				quad(lit, b0, o0, o1, b1, gp.ground)
			elif edge == "wall":
				var w0 := _edge(i, s * (half + 0.3))
				var w1 := _edge(i + 1, s * (half + 0.3))
				var inward := Vector3(-track.right[i].x * s, 0, -track.right[i].y * s)
				var day: bool = track.theme == "newyork"   # concrete and a yellow rail, not neon
				quad(lit, w0, w1, w1 + Vector3(0, 1.1, 0), w0 + Vector3(0, 1.1, 0), Color("9a9da6") if day else Color("2a2d44"), inward)
				var neon := (Color("ff3fa4") if s < 0.0 else Color("29d9ff")) if not _voodoo() else Color("39ff14")
				if day and not _voodoo():
					neon = Color("ffd23f")
				quad(glow, w0 + Vector3(0, 1.1, 0), w1 + Vector3(0, 1.1, 0), w1 + Vector3(0, 1.35, 0), w0 + Vector3(0, 1.35, 0), neon)
				if e0.y > 0.4 or e1.y > 0.4:   # the bridge: a skirt under the deck, a pillar now and then
					quad(lit, w0, w1, w1 - Vector3(0, 1.0, 0), w0 - Vector3(0, 1.0, 0), Color("23263a"))
					if i % 8 == 0 and e0.y > 2.5 and (day or absf(e0.y - 8.0) > 1.0):
						cyl(lit, at(e0.x, floor_y, e0.z), 0.7, 0.7, e0.y - floor_y - 0.9, Color("30344e"), 6)
			else:
				var lip := Color("ff7a1a") if track.theme == "lava" else Color("ffffff")
				if _voodoo():
					lip = Color("39ff14")
				quad(glow, _edge(i, s * (half - 0.45), 0.06), _edge(i, s * half, 0.06), _edge(i + 1, s * half, 0.06), _edge(i + 1, s * (half - 0.45), 0.06), lip)
				quad(lit, e0, e1, e1 - Vector3(0, 1.4, 0), e0 - Vector3(0, 1.4, 0), (pal.road as Color).darkened(0.5))
				if i % 10 == 0 and s > 0.0:    # what holds the road up
					var c := _edge(i, 0.0)
					if track.theme == "lava":
						cyl(lit, at(c.x, floor_y, c.z), 3.4, 2.2, c.y - floor_y - 1.3, Color("2a1c1a"), 6)
					elif track.theme == "tropical":   # a boardwalk on posts over the water
						for sx in [-1.0, 1.0]:
							var pp := _edge(i, sx * (half - 1.0))
							cyl(lit, at(pp.x, floor_y - 1.0, pp.z), 0.45, 0.45, pp.y - floor_y - 0.3, Color("7a5a36"), 6)
					else:
						ball(lit, Transform3D(Basis.from_scale(Vector3(1.0, 0.45, 1.0)), c - Vector3(0, 5.2, 0)), 7.5, Color("f4f9ff"), 8, 4)
	# start line: chequers across the road, and an arch
	var cells := 10
	for row in 2:
		for c in cells:
			var d0 := lerpf(-half, half, float(c) / cells)
			var d1 := lerpf(-half, half, float(c + 1) / cells)
			var col := Color.WHITE if (c + row) % 2 == 0 else Color("15151a")
			quad(lit, _edge(row, d0, 0.06), _edge(row, d1, 0.06), _edge(row + 1, d1, 0.06), _edge(row + 1, d0, 0.06), col, Vector3.UP)
	var post_d := half + (1.6 if edge != "fall" else -0.4)
	var pl := _edge(0, -post_d)
	var pr := _edge(0, post_d)
	for p in [pl, pr]:
		cyl(lit, at(p.x, p.y, p.z), 0.35, 0.35, 6.5, Color("d9d9de"), 6)
	var mid := (pl + pr) / 2.0 + Vector3(0, 6.6, 0)
	var across := Basis.looking_at(Vector3(track.dir[0].x, 0, track.dir[0].y), Vector3.UP)
	box(lit, Transform3D(across, mid), Vector3(post_d * 2.0 + 0.8, 1.3, 0.5), Color("e23b2e") if not _voodoo() else Color("5a1a8a"))
	box(glow, Transform3D(across, mid + Vector3(0, -0.75, 0)), Vector3(post_d * 2.0 + 0.8, 0.16, 0.56), _neon())
	# boost pads: chevrons pointing down the road
	var pads := new_st()
	for b in track.boosts:
		for j in 3:
			var i0 := int(b.i) + j
			var c0 := _edge(i0, float(b.d), 0.07)
			var tip := _edge(i0 + 1, float(b.d), 0.07)
			var l0 := _edge(i0, float(b.d) - 2.4, 0.07)
			var r0 := _edge(i0, float(b.d) + 2.4, 0.07)
			var lm := l0.lerp(_edge(i0 + 1, float(b.d) - 2.4, 0.07), 0.45)
			var rm := r0.lerp(_edge(i0 + 1, float(b.d) + 2.4, 0.07), 0.45)
			for v in [l0, c0.lerp(tip, 0.55), lm, l0, c0, c0.lerp(tip, 0.55), r0, rm, c0.lerp(tip, 0.55), r0, c0.lerp(tip, 0.55), c0]:
				pads.set_color(Color.WHITE)
				pads.set_normal(Vector3.UP)
				pads.add_vertex(v)
	for z in track.mud:
		var c := _edge(int(z.i), float(z.d), 0.05)
		cyl(lit, Transform3D(Basis.IDENTITY, c - Vector3(0, 0.02, 0)), float(z.r), float(z.r) * 0.9, 0.03, pal.mud, 12)
	# the road's own look: tarmac with white edge lines and a dashed middle
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	var base: Color = pal.road
	for y in 64:
		for x in 64:
			var c := base.darkened(0.06 * float((x * 7 + y * 13) % 5) / 4.0)
			if track.theme == "tropical":   # planks
				c = base.darkened(0.1 * float((y / 8 * 5 + x / 16) % 3) / 2.0 + (0.25 if y % 8 == 0 else 0.0))
			elif x < 3 or x > 60 or ((x == 31 or x == 32) and y < 30):
				c = Color("f2f2f2") if track.edge != "fall" else base.lightened(0.5)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var road_mat := StandardMaterial3D.new()
	road_mat.albedo_texture = ImageTexture.create_from_image(img)
	road_mat.roughness = 1.0
	road_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh(road, road_mat)
	_mesh(lit, _lit)
	_mesh(glow, _glow)
	if not track.boosts.is_empty():
		_mesh(pads, _pad_mat)

## The land (or what lies under a road in the air): one big plane; lava and the cloud sea drift.
func _build_floor() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2400, 2400)
	mi.mesh = pm
	_floor_mat = StandardMaterial3D.new()
	_floor_mat.albedo_color = pal.ground
	_floor_mat.roughness = 1.0
	if track.theme in ["lava", "sky", "tropical"]:
		var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
		var hot: bool = track.theme == "lava"
		var sea: bool = track.theme == "tropical"
		for y in 64:
			for x in 64:
				var u := TAU * x / 64.0
				var v := TAU * y / 64.0
				var w := 0.5 + 0.25 * sin(u * 2.0 + sin(v * 3.0) * 1.5) + 0.25 * sin(v * 2.0 + sin(u) * 2.0)
				var c := Color("7a1206").lerp(Color("ffb02e"), w) if hot else Color("b9d9f7").lerp(Color.WHITE, w)
				if sea:
					c = Color("0f8fb5").lerp(Color("5fe0e6"), w * w)
				if _voodoo():
					c = Color("12061c").lerp(Color("39ff14") if hot else Color("5a2a8a"), w * (0.9 if hot else 0.6))
				img.set_pixel(x, y, c)
		img.generate_mipmaps()
		_floor_mat.albedo_color = Color.WHITE
		_floor_mat.albedo_texture = ImageTexture.create_from_image(img)
		_floor_mat.uv1_scale = Vector3(40, 40, 1)
		_floor_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = _floor_mat
	mi.position.y = float(pal.floor) - (0.0 if track.edge != "fall" else 0.0)
	_root.add_child(mi)

# ---------- scenery ----------

func _clear_of_road(p: Vector2, need: float) -> bool:
	for i in range(0, track.n, 3):
		var s: Vector3 = track.pos[i]
		if Vector2(s.x, s.z).distance_squared_to(p) < need * need:
			return false
	return true

func _scatter(mesh_lit: SurfaceTool, mesh_glow: SurfaceTool, every: int, chance: float, near: float, far: float, scale_lo: float, scale_hi: float, mode: String, rng: RandomNumberGenerator, stretch: bool = false, i0: int = 0, i1: int = -1) -> void:
	var xfs: Array = []
	var limit: float = track.limit
	if i1 < 0:
		i1 = int(track.n) - 1
	for i in range(i0, i1 + 1, every):
		for s in [-1.0, 1.0]:
			if rng.randf() > chance:
				continue
			var off := limit + rng.randf_range(near, far)
			var p := Tracks.at(track, i, s * off)
			if not _clear_of_road(Vector2(p.x, p.z), limit + near - 0.5):
				continue
			var y: float = pal.floor
			if mode == "bank":
				y = lerpf(p.y, float(pal.floor), clampf((off - limit) / 34.0, 0.0, 1.0)) - 0.1
			elif mode == "air":
				y = p.y + rng.randf_range(-14.0, 10.0)
			var sc := rng.randf_range(scale_lo, scale_hi)
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * (rng.randf_range(0.6, 2.6) if stretch else 1.0), sc))
			xfs.append(Transform3D(b, Vector3(p.x, y, p.z)))
	_place(mesh_lit, mesh_glow, xfs)

## One mesh (a lit part and / or a glowing part) at many places.
func _place(mesh_lit: SurfaceTool, mesh_glow: SurfaceTool, xfs: Array) -> void:
	if xfs.is_empty():
		return
	for pair in [[mesh_lit, _lit], [mesh_glow, _glow]]:
		if pair[0] == null:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = (pair[0] as SurfaceTool).commit()
		mm.instance_count = xfs.size()
		for i in xfs.size():
			mm.set_instance_transform(i, xfs[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = pair[1]
		_root.add_child(mmi)

## A gate across the road at each of `samples`: the mesh's x runs across the road, its origin sits
## on the centre line (`sink` lowers it: a tower whose feet stand below a raised road).
func _gates(mesh_lit: SurfaceTool, mesh_glow: SurfaceTool, samples: Array, sink: float = 0.0) -> void:
	var xfs: Array = []
	for i in samples:
		var si := posmod(int(i), int(track.n))
		if si < 6 or si > int(track.n) - 6:
			continue   # the start arch stands there
		var d: Vector2 = track.dir[si]
		var p: Vector3 = track.pos[si]
		xfs.append(Transform3D(Basis.looking_at(Vector3(d.x, 0, d.y), Vector3.UP), p + Vector3(0, sink, 0)))
	_place(mesh_lit, mesh_glow, xfs)

## A gantry over the road with a name on it, read as you drive under (the Viral Lap's stretches).
func _sign(i: int, text: String) -> void:
	var si := posmod(i, int(track.n))
	var d: Vector2 = track.dir[si]
	var p: Vector3 = track.pos[si]
	var hw: float = float(track.limit) + 1.0
	var st := new_st()
	for sx in [-1.0, 1.0]:
		cyl(st, at(sx * hw, 0, 0), 0.35, 0.35, 9.6, Color("c9ced6"), 6)
	box(st, at(0, 8.2, 0), Vector3(hw * 2.0, 2.8, 0.4), Color("15151a"))
	var xf := Transform3D(Basis.looking_at(Vector3(d.x, 0, d.y), Vector3.UP), p)
	var mi := _mesh(st, _lit)
	mi.transform = xf
	var edge := new_st()
	box(edge, at(0, 9.7, 0), Vector3(hw * 2.0, 0.2, 0.46), _neon())
	box(edge, at(0, 6.7, 0), Vector3(hw * 2.0, 0.2, 0.46), _neon())
	_mesh(edge, _glow).transform = xf
	var lbl := Label3D.new()
	lbl.text = text
	lbl.font_size = 220
	lbl.pixel_size = 0.013
	lbl.outline_size = 0
	lbl.modulate = Color.WHITE
	lbl.shaded = false
	lbl.double_sided = false
	# the text faces the karts coming up the road (+z of a looking_at basis looks back down it)
	lbl.transform = xf * Transform3D(Basis.IDENTITY, Vector3(0, 8.2, 0.23))
	_root.add_child(lbl)

func _build_scenery() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 + int(track.index)
	var dim := 0.45 if _voodoo() else 0.0
	if Themes.build(self, str(track.theme), rng, dim):
		return
	match str(track.theme):
		"meadow":
			var tree := new_st()
			cyl(tree, at(0, 0, 0), 0.35, 0.25, 2.2, Color("7a5230").darkened(dim), 6)
			ball(tree, at(0, 3.4, 0), 1.9, Color("2f8f3a").darkened(dim), 7, 4)
			ball(tree, at(0.7, 4.3, 0.3), 1.2, Color("3fa648").darkened(dim), 6, 4)
			_scatter(tree, null, 2, 0.75, 3.0, 60.0, 0.9, 2.0, "bank", rng)
			var bush := new_st()
			ball(bush, Transform3D(Basis.from_scale(Vector3(1.3, 0.8, 1.3)), Vector3(0, 0.5, 0)), 1.0, Color("58b04a").darkened(dim), 6, 3)
			_scatter(bush, null, 2, 0.5, 1.5, 30.0, 0.7, 1.6, "bank", rng)
			var stand := new_st()   # a little grandstand with a striped roof
			box(stand, at(0, 1.5, 0), Vector3(9, 3, 4), Color("c9ced6").darkened(dim))
			box(stand, at(0, 3.6, 0), Vector3(10, 0.3, 5), Color("e23b2e").darkened(dim))
			_scatter(stand, null, 24, 0.5, 6.0, 9.0, 1.0, 1.2, "bank", rng)
		"snow":
			var pine := new_st()
			cyl(pine, at(0, 0, 0), 0.3, 0.25, 1.4, Color("6a4a30").darkened(dim), 6)
			for k in 3:
				cyl(pine, at(0, 1.1 + k * 1.3, 0), 1.9 - k * 0.45, 0.0, 2.0, Color("2a6a4a").lerp(Color.WHITE, 0.15 + 0.2 * k).darkened(dim), 7)
			_scatter(pine, null, 2, 0.75, 3.0, 60.0, 0.9, 2.0, "bank", rng)
			var snowman := new_st()
			ball(snowman, at(0, 0.8, 0), 0.9, Color("f4f8ff").darkened(dim), 7, 4)
			ball(snowman, at(0, 2.0, 0), 0.65, Color("f4f8ff").darkened(dim), 7, 4)
			ball(snowman, at(0, 2.9, 0), 0.45, Color("f4f8ff").darkened(dim), 7, 4)
			cyl(snowman, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 2.9, 0.4)), 0.1, 0.0, 0.5, Color("ff8a2a"), 5)
			_scatter(snowman, null, 6, 0.4, 2.0, 6.0, 0.9, 1.3, "bank", rng)
			var berg := new_st()
			cyl(berg, at(0, -1, 0), 5.0, 0.0, 9.0, Color("bcd9f2").darkened(dim), 5)
			_scatter(berg, null, 8, 0.6, 30.0, 100.0, 1.0, 3.0, "floor", rng)
		"city":
			var tower := new_st()
			var lights := new_st()
			box(tower, at(0, 5, 0), Vector3(10, 10, 10), Color("1c2038"))
			for fl in 4:
				for face in 4:
					var b := Basis(Vector3.UP, face * PI / 2.0)
					var wc: Color = [Color("ffd86b"), Color("6be3ff"), Color("ff6bd0"), Color("b8ff6b")][(fl + face) % 4]
					if _voodoo():
						wc = Color("39ff14") if (fl + face) % 2 == 0 else Color("b48cff")
					box(lights, Transform3D(b, b * Vector3(0, 1.6 + fl * 2.2, 5.03)), Vector3(8.0, 0.7, 0.05), wc)
			_scatter(tower, lights, 3, 0.8, 17.0, 90.0, 1.0, 2.2, "floor", rng, true)
			var lamp := new_st()
			var bulb := new_st()
			cyl(lamp, at(0, 0, 0), 0.15, 0.12, 6.0, Color("3a3d55"), 5)
			ball(bulb, at(0, 6.2, 0), 0.5, Color("fff2b0") if not _voodoo() else Color("39ff14"), 6, 3)
			_scatter(lamp, bulb, 7, 1.0, 1.6, 1.7, 1.0, 1.0, "bank", rng)
		"lava":
			var spire := new_st()
			cyl(spire, at(0, -1, 0), 4.0, 0.3, 22.0, Color("2a1c1a"), 6)
			cyl(spire, at(2.5, -1, 1.5), 2.2, 0.2, 11.0, Color("3a2622"), 5)
			_scatter(spire, null, 3, 0.65, 8.0, 90.0, 0.6, 2.2, "floor", rng)
			var gem := new_st()
			cyl(gem, at(0, 0, 0), 0.0001, 1.0, 1.6, Color("ff9a2e") if not _voodoo() else Color("39ff14"), 4)
			cyl(gem, at(0, 1.6, 0), 1.0, 0.0, 2.2, Color("ffd23f") if not _voodoo() else Color("b8ff6b"), 4)
			_scatter(null, gem, 4, 0.5, 5.0, 40.0, 0.8, 2.4, "floor", rng)
		"sky":
			var cloud := new_st()
			ball(cloud, at(0, 0, 0), 3.0, Color("ffffff").darkened(dim), 7, 4)
			ball(cloud, at(3.2, -0.4, 0.6), 2.2, Color("f2f8ff").darkened(dim), 7, 4)
			ball(cloud, at(-3.0, -0.5, -0.4), 2.4, Color("f2f8ff").darkened(dim), 7, 4)
			_scatter(cloud, null, 2, 0.6, 8.0, 110.0, 0.8, 3.0, "air", rng)
			var isle := new_st()
			ball(isle, Transform3D(Basis.from_scale(Vector3(1.0, 0.3, 1.0)), Vector3.ZERO), 6.0, Color("5fc45a").darkened(dim), 8, 4)
			cyl(isle, Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, -0.4, 0)), 5.6, 0.0, 8.0, Color("8a6a4a").darkened(dim), 7)
			cyl(isle, at(1.5, 1.0, 0), 0.3, 0.25, 2.0, Color("7a5230").darkened(dim), 5)
			ball(isle, at(1.5, 4.0, 0), 1.6, Color("2f8f3a").darkened(dim), 6, 4)
			_scatter(isle, null, 8, 0.7, 14.0, 80.0, 0.8, 1.8, "air", rng)
			var balloon := new_st()
			ball(balloon, Transform3D(Basis.from_scale(Vector3(1.0, 1.2, 1.0)), Vector3(0, 5, 0)), 3.0, Color("ff5a5a").darkened(dim), 8, 5)
			cyl(balloon, at(0, 0.6, 0), 0.7, 0.8, 1.0, Color("8a6a4a").darkened(dim), 5)
			_scatter(balloon, null, 12, 0.7, 10.0, 60.0, 0.8, 1.4, "air", rng)

# ---------- looks ----------

func look_of(id: int) -> Dictionary:
	if looks.has(id):
		return looks[id]
	return {"car": "kart", "col": Cars.paint(id)}

## A kart changes its look mid-race (online: another phone's choice arrives).
func set_look(id: int, car: String, col: Color) -> void:
	looks[id] = {"car": car, "col": col}
	if id < karts.size() and is_instance_valid(karts[id]):
		karts[id].build()

## The Garage: this world shows one vehicle on a turntable instead of a race. Call turn(dt) each frame.
func preview(car: String, col: Color) -> void:
	looks[0] = {"car": car, "col": col}
	if _preview != null:
		_preview.build()
		return
	engine = null
	_root = Node3D.new()
	add_child(_root)
	var sky: ProceduralSkyMaterial = _env.sky.sky_material
	sky.sky_top_color = Color("0a0d1f")
	sky.sky_horizon_color = Color("2a1a3a")
	sky.ground_horizon_color = Color("2a1a3a")
	sky.ground_bottom_color = Color("0a0d1f")
	_env.fog_enabled = false
	_env.ambient_light_color = Color.WHITE
	_env.ambient_light_energy = 0.55
	_sun.light_color = Color.WHITE
	_sun.light_energy = 1.0
	var st := new_st()
	cyl(st, at(0, -0.3, 0), 3.1, 3.1, 0.3, Color("171a2c"), 28)
	_mesh(st, _lit)
	var rim := new_st()
	cyl(rim, at(0, -0.32, 0), 3.25, 3.25, 0.26, _neon(), 28)
	_mesh(rim, _glow)
	_preview = KartView.new()
	_preview.setup(self, 0)
	_root.add_child(_preview)
	var cam := Camera3D.new()
	cam.fov = 38.0
	add_child(cam)
	cam.look_at_from_position(Vector3(0, 3.1, -8.0), Vector3(0, 1.15, 0), Vector3.UP)
	cam.make_current()

func turn(dt: float) -> void:
	clock += dt
	if _preview != null:
		_preview.turn(dt)

# ---------- cameras ----------

## A chase camera on a kart. `parent`: the SubViewport that shows it (null = this world's own).
func add_camera(kart_id: int, parent: Node = null) -> Camera3D:
	var cam := Camera3D.new()
	cam.fov = 68.0
	cam.far = 900.0
	(parent if parent != null else self).add_child(cam)
	var k = engine.kart(kart_id)
	cams.append({"cam": cam, "kart": kart_id, "yaw": k.a, "fov": 68.0, "orbit": 0.0})
	_place_camera(cams[-1], 1.0, true)
	return cam

func _place_camera(c: Dictionary, dt: float, snap: bool = false) -> void:
	var k = engine.kart(int(c.kart))
	var kv: Node3D = karts[int(c.kart)]
	var cam: Camera3D = c.cam
	var kp := Vector3(k.pos.x, k.y, k.pos.y)
	if k.finished or engine.t < -3.0:
		# a slow circle round the kart: before the lights, and after the flag
		c.orbit = float(c.orbit) + dt * 0.5
		var ang: float = k.a + PI + sin(float(c.orbit)) * 1.2 if engine.t < 0.0 else k.a + float(c.orbit)
		var want := kp + Vector3(cos(ang) * 7.5, 3.0, sin(ang) * 7.5)
		cam.position = want if snap else cam.position.lerp(want, clampf(dt * 3.0, 0.0, 1.0))
		cam.look_at(kp + Vector3(0, 0.9, 0))
		return
	c.yaw = lerp_angle(float(c.yaw), k.a - 0.18 * k.drift, clampf(dt * 5.5, 0.0, 1.0)) if not snap else k.a
	var fwd := Vector3(cos(float(c.yaw)), 0, sin(float(c.yaw)))
	var want := kp - fwd * 7.2 + Vector3(0, 3.3, 0)
	if k.fall_t > 0.0:
		want = cam.position
	cam.position = want if snap else cam.position.lerp(want, clampf(dt * 9.0, 0.0, 1.0))
	cam.look_at(Vector3(kv.position.x, maxf(kv.position.y, k.y - 6.0), kv.position.z) + fwd * 5.0 + Vector3(0, 1.0, 0))
	var fast: float = 1.0 if (k.boost_t > 0.0 or k.rage_t > 0.0) else 0.0
	c.fov = lerpf(float(c.fov), 66.0 + 8.0 * clampf(k.f / k.top, 0.0, 1.0) + 12.0 * fast, clampf(dt * 4.0, 0.0, 1.0))
	cam.fov = c.fov

# ---------- every frame ----------

func update(dt: float) -> void:
	if engine == null or track.is_empty():
		return
	clock += dt
	for kv in karts:
		kv.sync(engine.kart(kv.id), dt)
	for i in box_nodes.size():
		var mi: MeshInstance3D = box_nodes[i]
		mi.visible = float(engine.boxes[i].t) <= 0.0
		mi.rotation = Vector3(clock * 1.3, clock * 1.9, 0)
	_box_mat.albedo_color = Color.from_hsv(fmod(clock * 0.25, 1.0), 0.65, 1.0, 0.78)
	_pad_mat.albedo_color = _neon().lerp(Color("ff5a1a") if not _voodoo() else Color("b48cff"), 0.5 + 0.5 * sin(clock * 9.0))
	if _floor_mat != null and _floor_mat.albedo_texture != null:
		_floor_mat.uv1_offset = Vector3(clock * 0.02, clock * 0.013, 0)
	if not _sectors.is_empty() and not cams.is_empty():
		# the Viral Lap: the sky follows the stretch the first camera's kart is in
		var want: Dictionary = _sectors[Themes.sector_of(int(engine.kart(int(cams[0].kart)).idx) + 4, int(track.n))]
		var u := clampf(dt * 2.2, 0.0, 1.0)
		for key in ["sky", "hz", "fog", "sun", "ground"]:
			_now[key] = (_now[key] as Color).lerp(want[key], u)
		for key in ["sun_e", "fog_d"]:
			_now[key] = lerpf(float(_now[key]), float(want[key]), u)
		_apply_sky(_now)
	var seen := {}
	for o in engine.objs:
		seen[o.id] = true
		var node: Node3D = obj_nodes.get(o.id)
		if node == null:
			node = _make_obj(int(o.kind))
			_root.add_child(node)
			obj_nodes[o.id] = node
		var p: Vector2 = o.pos
		match int(o.kind):
			Eng.SEEKER:
				var np := Vector3(p.x, float(o.y) + 1.0, p.y)
				if np.distance_squared_to(node.position) > 0.0004 and float(o.t) > 0.03:
					node.look_at_from_position(np, np + (np - node.position), Vector3.UP)
				else:
					node.position = np
			Eng.BOUNCER:
				node.position = Vector3(p.x, float(o.y) + 0.8 + absf(sin(float(o.t) * 9.0)) * 0.5, p.y)
				node.rotation.y = clock * 12.0
			Eng.SKYFALL:
				node.position = Vector3(p.x, float(o.y) + 0.15, p.y)
				var u := clampf(float(o.t) / 2.4, 0.0, 1.0)
				node.get_child(0).scale = Vector3.ONE * (1.0 + 0.15 * sin(clock * 14.0))
				node.get_child(1).position.y = lerpf(46.0, 0.5, u * u)
			Eng.DECOY:
				node.position = Vector3(p.x, float(o.y) + 1.3, p.y)
				node.rotation = Vector3(clock * 1.3, clock * 1.9, 0)
			_:
				node.position = Vector3(p.x, float(o.y) + 0.06, p.y)
	for id in obj_nodes.keys():
		if not seen.has(id):
			obj_nodes[id].queue_free()
			obj_nodes.erase(id)
	for c in cams:
		_place_camera(c, dt)

func _make_obj(kind: int) -> Node3D:
	var node := Node3D.new()
	match kind:
		Eng.SEEKER:
			var st := new_st()
			var nose := Basis(Vector3.RIGHT, -PI / 2.0)   # +Y -> -Z (forward)
			cyl(st, Transform3D(nose, Vector3(0, 0, 0.7)), 0.32, 0.32, 1.1, Color("e23b2e"), 7)
			cyl(st, Transform3D(nose, Vector3(0, 0, -0.4)), 0.32, 0.0, 0.7, Color("f4f4f4"), 7)
			box(st, at(0, 0, 0.6), Vector3(1.2, 0.06, 0.4), Color("f4f4f4"))
			box(st, at(0, 0, 0.6), Vector3(0.06, 1.2, 0.4), Color("f4f4f4"))
			_mesh(st, _lit, node)
			var fl := new_st()
			cyl(fl, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0, 0.7)), 0.26, 0.0, 1.4, Color("ffb02e"), 6)
			_mesh(fl, _glow, node)
		Eng.BOUNCER:
			var st := new_st()
			ball(st, Transform3D(Basis.from_scale(Vector3(1, 0.55, 1)), Vector3.ZERO), 0.95, Color("ff7a1a"), 8, 4)
			cyl(st, at(0, -0.12, 0), 1.0, 1.0, 0.24, Color("1d1d24"), 10)
			_mesh(st, _lit, node)
		Eng.OIL:
			var st := new_st()
			cyl(st, at(0, 0, 0), 1.7, 1.5, 0.03, Color("0c0c12"), 10)
			cyl(st, at(0.5, 0.01, 0.4), 0.9, 0.8, 0.03, Color("1a1a2a"), 8)
			_mesh(st, _lit, node)
		Eng.DECOY:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3.ONE * 1.5
			mi.mesh = bm
			var m := StandardMaterial3D.new()   # a touch too red, and it never changes colour: look twice
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(1.0, 0.25, 0.35, 0.8)
			mi.material_override = m
			node.add_child(mi)
		Eng.SKYFALL:
			var ring := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 6.4
			tm.outer_radius = 7.0
			tm.rings = 24
			tm.ring_segments = 4
			ring.mesh = tm
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = Color("ff2a2a")
			ring.material_override = m
			node.add_child(ring)
			var st := new_st()
			ball(st, Transform3D(Basis.from_scale(Vector3(1, 1.5, 1)), Vector3.ZERO), 1.2, Color("2a2d44"), 8, 5)
			cyl(st, at(0, 1.4, 0), 1.3, 0.2, 1.6, Color("e23b2e"), 4)
			_mesh(st, _lit, node)
	return node

## A flash where something went off.
func blast(p: Vector2, y: float, radius: float = 7.0, col: Color = Color("ffb02e")) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 12
	sm.rings = 6
	mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	mi.material_override = m
	mi.position = Vector3(p.x, y + 0.5, p.y)
	mi.scale = Vector3.ONE * 0.5
	_root.add_child(mi)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * radius, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, 0.45)
	tw.tween_callback(mi.queue_free)

func _make_wheel() -> ArrayMesh:
	var st := new_st()
	var side := Basis(Vector3.FORWARD, PI / 2.0)   # the tube's axis along x
	cyl(st, Transform3D(side, Vector3(-0.17, 0, 0)), 1.0, 1.0, 0.34, Color("1b1b22"), 10)
	box(st, at(0, 0, 0), Vector3(0.36, 1.3, 0.3), Color("c9ced6"))
	box(st, at(0, 0, 0), Vector3(0.36, 0.3, 1.3), Color("c9ced6"))
	return st.commit()

## One kart: a merged body, four wheels, flames, drift sparks, a shield bubble, a soft shadow.
class KartView extends Node3D:
	var id := 0
	var world
	var tilt: Node3D
	var wheels: Array = []
	var flames: Array = []
	var sparks: Array = []
	var bubble: MeshInstance3D
	var aura: MeshInstance3D
	var shadow: MeshInstance3D
	var spark_mat: StandardMaterial3D
	var spin := 0.0
	var body: Node3D = null
	var hover := false
	var dust: CPUParticles3D
	var smoke: CPUParticles3D
	var dirt: CPUParticles3D
	var dirt_mat: StandardMaterial3D
	var skid_from := Vector2.ZERO   # where the last skid strip ended
	var skidding := false
	var shadow_size := Vector2(2.2, 3.0)

	func setup(p_world, p_id: int) -> void:
		world = p_world
		id = p_id
		tilt = Node3D.new()
		add_child(tilt)
		build()
		spark_mat = StandardMaterial3D.new()
		spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for sx in [-1.0, 1.0]:
			var p := CPUParticles3D.new()
			p.amount = 14
			p.lifetime = 0.3
			p.emitting = false
			p.local_coords = false
			p.direction = Vector3(0, 1, 0.6)
			p.spread = 35.0
			p.initial_velocity_min = 3.0
			p.initial_velocity_max = 6.0
			p.gravity = Vector3(0, -14, 0)
			var bm := BoxMesh.new()
			bm.size = Vector3.ONE * 0.12
			p.mesh = bm
			p.material_override = spark_mat
			p.position = Vector3(sx * 0.9, 0.1, 1.0)
			tilt.add_child(p)
			sparks.append(p)
		# what the rear wheels throw up: dust beside the road, tyre smoke in a slide, clods in the mud
		dust = _puffs(18, 0.8, 0.8, 2.4, 1.6)
		smoke = _puffs(16, 0.65, 0.6, 1.8, 0.9)
		dirt = CPUParticles3D.new()
		dirt.amount = 14
		dirt.lifetime = 0.5
		dirt.emitting = false
		dirt.local_coords = false
		dirt.direction = Vector3(0, 1, 0.9)
		dirt.spread = 28.0
		dirt.initial_velocity_min = 4.0
		dirt.initial_velocity_max = 8.0
		dirt.gravity = Vector3(0, -18, 0)
		dirt.mesh = world._clod_mesh
		dirt_mat = StandardMaterial3D.new()
		dirt_mat.roughness = 1.0
		dirt.material_override = dirt_mat
		dirt.position = Vector3(0, 0.15, 1.2)
		tilt.add_child(dirt)
		bubble = _sphere(1.9, Color(0.4, 0.9, 1.0, 0.3))
		aura = _sphere(2.1, Color(1.0, 0.15, 0.1, 0.35))
		shadow = MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = shadow_size
		shadow.mesh = pm
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.albedo_color = Color(0, 0, 0, 0.35)
		shadow.material_override = sm
		shadow.position.y = 0.09
		add_child(shadow)

	## A cloud of soft puffs behind the rear axle that grow and fade (dust, smoke).
	func _puffs(amount: int, life: float, size0: float, size1: float, rise: float) -> CPUParticles3D:
		var p := CPUParticles3D.new()
		p.amount = amount
		p.lifetime = life
		p.emitting = false
		p.local_coords = false
		p.direction = Vector3(0, 0.5, 1)
		p.spread = 30.0
		p.initial_velocity_min = 1.0
		p.initial_velocity_max = 3.0
		p.gravity = Vector3(0, rise, 0)
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(0.8, 0.05, 0.2)
		p.scale_amount_min = size0
		p.scale_amount_max = size0 * 1.5
		var grow := Curve.new()
		grow.add_point(Vector2(0, 0.5))
		grow.add_point(Vector2(1, size1 / size0))
		p.scale_amount_curve = grow
		var fade := Gradient.new()
		fade.set_color(0, Color(1, 1, 1, 0.75))
		fade.set_color(1, Color(1, 1, 1, 0.0))
		p.color_ramp = fade
		p.mesh = world._puff_mesh
		p.material_override = world._puff_mat
		p.position = Vector3(0, 0.25, 1.1)
		tilt.add_child(p)
		return p

	## The vehicle itself (again when its look changes): body, shining parts, wheels, flames.
	func build() -> void:
		if body != null:
			body.queue_free()
		body = Node3D.new()
		tilt.add_child(body)
		wheels.clear()
		flames.clear()
		var look: Dictionary = world.look_of(id)
		var st: SurfaceTool = world.new_st()
		var gl: SurfaceTool = world.new_st()
		var spec: Dictionary = Cars.build(world, st, gl, str(look.car), look.col, world._voodoo())
		hover = bool(spec.hover)
		shadow_size = spec.shadow
		world._mesh(st, world._lit, body)
		world._mesh(gl, world._glow, body)
		for w in spec.wheels:
			var pivot := Node3D.new()
			pivot.position = Vector3(w.x, w.y, w.z)
			body.add_child(pivot)
			var mi := MeshInstance3D.new()
			mi.mesh = world._wheel_mesh
			mi.material_override = world._lit
			var r: float = w.y
			mi.scale = Vector3((1.0 if w.x > 0.0 else -1.0) * maxf(1.0, r / 0.42), r, r)
			pivot.add_child(mi)
			wheels.append(pivot)
		for f in spec.flames:
			var fst: SurfaceTool = world.new_st()
			world.cyl(fst, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO), 0.16, 0.0, 1.0, Color("ffd23f"), 6)
			var fl: MeshInstance3D = world._mesh(fst, world._glow, body)
			fl.position = f
			fl.visible = false
			flames.append(fl)
		if shadow != null:
			(shadow.mesh as PlaneMesh).size = shadow_size

	## The Garage's turntable: no race, the vehicle just turns.
	func turn(dt: float) -> void:
		rotation.y += dt * 0.9
		spin += dt * 4.0
		for wn in wheels:
			wn.get_child(0).rotation.x = -spin
		tilt.position.y = (0.45 + 0.12 * sin(world.clock * 2.4)) if hover else 0.0

	func _sphere(r: float, col: Color) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = r
		sm.height = r * 2.0
		sm.radial_segments = 12
		sm.rings = 6
		mi.mesh = sm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = col
		mi.material_override = m
		mi.position.y = 0.8
		mi.visible = false
		tilt.add_child(mi)
		return mi

	func sync(k, dt: float) -> void:
		visible = not k.gone   # online: its phone stopped sending
		var tr: Dictionary = world.track
		var n: int = tr.n
		position = Vector3(k.pos.x, k.y, k.pos.y)
		var a: Vector3 = tr.pos[posmod(k.idx - 1, n)]
		var b: Vector3 = tr.pos[posmod(k.idx + 1, n)]
		var slope := (b.y - a.y) / (2.0 * float(tr.step))
		var facing: float = Vector2(cos(k.a), sin(k.a)).dot(tr.dir[k.idx])
		rotation = Vector3(atan(slope) * facing, -k.a - PI / 2.0, 0)
		var lift := 0.0
		var t_rot := Vector3.ZERO
		if k.hop_t > 0.0:
			lift = sin((0.22 - k.hop_t) / 0.22 * PI) * 0.45
		if k.drift != 0:
			t_rot.y = -0.42 * k.drift
			t_rot.z = -0.08 * k.drift
		else:
			t_rot.z = -0.06 * k.in_steer * clampf(k.f / k.top, 0.0, 1.0)
		if k.spin_t > 0.0:
			t_rot.y = (1.0 - k.spin_t) * TAU * 2.0
		if k.flip_t > 0.0:
			var u: float = 1.0 - k.flip_t / 1.3
			t_rot.x = u * TAU
			lift = sin(u * PI) * 2.6
		if k.fall_t > 0.0:
			var u: float = 1.3 - k.fall_t
			lift = -u * u * 14.0
			t_rot.x = u * 3.0
		if hover and k.fall_t <= 0.0:
			lift += 0.45 + 0.12 * sin(world.clock * 2.4 + id)
		tilt.position.y = lift
		tilt.rotation = t_rot
		tilt.scale = Vector3.ONE * (1.2 if k.rage_t > 0.0 else 1.0)
		shadow.visible = k.fall_t <= 0.0
		spin += k.f * dt / 0.4
		for i in wheels.size():
			wheels[i].get_child(0).rotation.x = -spin
			if i < 2:
				wheels[i].rotation.y = -0.4 * k.in_steer
		var fast: bool = k.boost_t > 0.0 or k.rage_t > 0.0
		for fl in flames:
			fl.visible = fast
			fl.scale = Vector3(1, 1, 0.8 + 0.5 * sin(world.clock * 40.0 + id))
		var lv: int = k.turbo_level()
		for p in sparks:
			p.emitting = k.drift != 0 and k.hop_t <= 0.0
		spark_mat.albedo_color = TURBO_COLORS[lv - 1] if lv > 0 else Color("fff3c0")
		# dust, smoke, clods, rubber
		var moving: bool = absf(k.f) > 5.0 and k.fall_t <= 0.0 and k.flip_t <= 0.0 and not k.gone and not k.finished
		var grounded: bool = k.hop_t <= 0.0 and not hover
		var off: bool = tr.edge == "grass" and absf(k.d) > float(tr.half) + 0.6
		var sliding: bool = k.drift != 0 or k.spin_t > 0.0 or (k.in_brake and k.f > 12.0) or (world.engine.t < 0.6 and k.in_gas and k.f < 6.0 and world.engine.t > -3.0)
		dust.emitting = moving and grounded and off
		if dust.emitting:
			dust.color = world.ground_dust(k.idx)
		smoke.emitting = grounded and sliding and not off and (moving or world.engine.t < 0.6)
		smoke.color = Color(0.92, 0.92, 0.95) if tr.theme != "snow" else Color(1, 1, 1)
		dirt.emitting = moving and grounded and (k.mud or off)
		if dirt.emitting:
			dirt_mat.albedo_color = (world.pal.mud as Color) if k.mud else world.ground_dust(k.idx).darkened(0.5)
		var lay: bool = moving and grounded and sliding and not off and k.rage_t <= 0.0
		if lay:
			if not skidding or skid_from.distance_to(k.pos) > 6.0:
				skid_from = k.pos
			var gone_by: float = skid_from.distance_to(k.pos)
			if gone_by > 0.9:
				var mid: Vector2 = (skid_from + k.pos) / 2.0
				var back := Vector2(cos(k.a), sin(k.a)) * -0.9
				var side := Vector2(-sin(k.a), cos(k.a)) * 0.85
				var heading: float = (k.pos - skid_from).angle()
				for sx in [-1.0, 1.0]:
					var q: Vector2 = mid + back + side * sx
					world.lay_skid(Vector3(q.x, k.y + 0.05, q.y), heading, gone_by + 0.1)
				skid_from = k.pos
		skidding = lay
		bubble.visible = k.shield_t > 0.0
		aura.visible = k.rage_t > 0.0
		if aura.visible:
			aura.scale = Vector3.ONE * (1.0 + 0.08 * sin(world.clock * 22.0))
		tilt.visible = not (k.safe_t > 0.0 and k.spin_t <= 0.0 and k.flip_t <= 0.0 and int(world.clock * 14.0) % 2 == 0)
