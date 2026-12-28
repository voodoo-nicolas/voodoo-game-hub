extends RefCounted

## Turned (3D): small things of the city, made of a few plain bodies and melted into one mesh each, so a tin soldier is one thing to
## draw and not twelve: the tin soldiers, the pages of the penny dreadful, the moths, the camera on its three legs, the toy maker's
## table, the cuckoo clock, the frames on her wall and the boards of the Theatre Royal. turned2_errands.gd puts them where they belong.

const TEX_MOTHS := "res://games/turned2/tex/moths.webp"

static var _mats := {}
static var _forms := {}

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()

# ---------------------------------------------------------------- bodies

func add(m: Mesh, x: Transform3D, col: Color) -> void:
	var a: Array = m.get_mesh_arrays() if m is PrimitiveMesh else m.surface_get_arrays(0)
	var from := _v.size()
	var turn := x.basis.inverse().transposed()
	for p in (a[Mesh.ARRAY_VERTEX] as PackedVector3Array):
		_v.append(x * p)
		_c.append(col)
	for q in (a[Mesh.ARRAY_NORMAL] as PackedVector3Array):
		_n.append((turn * q).normalized())
	for j in (a[Mesh.ARRAY_INDEX] as PackedInt32Array):
		_i.append(from + j)

static func _form(id: String) -> Mesh:
	if not _forms.has(id):
		match id:
			"box":
				var b := BoxMesh.new()
				b.size = Vector3.ONE
				_forms[id] = b
			"ball":
				var s := SphereMesh.new()
				s.radial_segments = 14
				s.rings = 7
				_forms[id] = s
	return _forms[id]

func box(at: Vector3, s: Vector3, col: Color, turn := Vector3.ZERO) -> void:
	add(_form("box"), Transform3D(Basis.from_euler(turn) * Basis.from_scale(s), at), col)

func ball(at: Vector3, s: Vector3, col: Color, turn := Vector3.ZERO) -> void:
	add(_form("ball"), Transform3D(Basis.from_euler(turn) * Basis.from_scale(s), at), col)

## Its middle at `at`, r0 below, r1 above.
func tube(at: Vector3, r0: float, r1: float, h: float, col: Color, turn := Vector3.ZERO, sides: int = 12) -> void:
	var c := CylinderMesh.new()
	c.bottom_radius = r0
	c.top_radius = r1
	c.height = h
	c.radial_segments = sides
	c.rings = 0
	add(c, Transform3D(Basis.from_euler(turn), at), col)

func line(a: Vector3, z: Vector3, r: float, col: Color, r1: float = -1.0, sides: int = 7) -> void:
	var d := z - a
	var up := d.normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.BACK).normalized()
	var c := CylinderMesh.new()
	c.bottom_radius = r
	c.top_radius = r if r1 < 0.0 else r1
	c.height = d.length()
	c.radial_segments = sides
	c.rings = 0
	add(c, Transform3D(Basis(side, up, side.cross(up)), (a + z) * 0.5), col)

## All of it as one piece.
func make(rough: float = 0.7, metal: float = 0.0, glow: float = 0.0) -> MeshInstance3D:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _v
	arr[Mesh.ARRAY_NORMAL] = _n
	arr[Mesh.ARRAY_COLOR] = _c
	arr[Mesh.ARRAY_INDEX] = _i
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = paint(rough, metal, glow)
	return mi

static func paint(rough: float, metal: float = 0.0, glow: float = 0.0) -> StandardMaterial3D:
	var key := "%.2f %.2f %.2f" % [rough, metal, glow]
	if not _mats.has(key) or not is_instance_valid(_mats[key]):
		var s := StandardMaterial3D.new()
		s.vertex_color_use_as_albedo = true
		s.vertex_color_is_srgb = true
		s.roughness = rough
		s.metallic = metal
		if glow > 0.0:
			s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			s.albedo_color = Color.WHITE * glow
		_mats[key] = s
	return _mats[key]

static func _new():
	return load("res://scripts/games/turned2/turned2_small.gd").new()

# ---------------------------------------------------------------- the tin soldiers

## As long as a finger. what: "" a rifle, "bent" a rifle that is not straight any more, "drum".
static func soldier(what: String = "") -> Node3D:
	var s = _new()
	var red := Color(0.70, 0.07, 0.05)
	var blue := Color(0.09, 0.13, 0.36)
	var white := Color(0.92, 0.90, 0.82)
	var skin := Color(0.86, 0.60, 0.46)
	var black := Color(0.03, 0.03, 0.035)
	var wood := Color(0.33, 0.18, 0.08)
	s.tube(Vector3(0, 0.0018, 0), 0.0165, 0.0150, 0.0036, Color(0.16, 0.26, 0.10), Vector3.ZERO, 14)
	for x in [-0.0052, 0.0052]:
		s.box(Vector3(x, 0.0170, 0), Vector3(0.0086, 0.0290, 0.0105), blue)
		s.box(Vector3(x, 0.0050, 0.0022), Vector3(0.0092, 0.0050, 0.0150), black)
	s.box(Vector3(0, 0.0430, 0), Vector3(0.0220, 0.0270, 0.0140), red)
	s.box(Vector3(0, 0.0310, 0), Vector3(0.0232, 0.0036, 0.0150), white)
	for k in [-1.0, 1.0]:
		s.box(Vector3(0, 0.0440, 0.0073), Vector3(0.0035, 0.0275, 0.0012), white, Vector3(0, 0, k * 0.62))
		s.ball(Vector3(k * 0.0128, 0.0545, 0), Vector3(0.0088, 0.0066, 0.0100), Color(0.86, 0.66, 0.20))
	s.line(Vector3(-0.0128, 0.0530, 0), Vector3(-0.0140, 0.0330, 0.0012), 0.0030, red)
	s.ball(Vector3(-0.0140, 0.0318, 0.0012), Vector3.ONE * 0.0066, white)
	s.line(Vector3(0.0128, 0.0530, 0), Vector3(0.0128, 0.0400, 0.0066), 0.0030, red)
	s.ball(Vector3(0.0128, 0.0396, 0.0072), Vector3.ONE * 0.0066, white)
	s.ball(Vector3(0, 0.0640, 0.0004), Vector3(0.0122, 0.0136, 0.0124), skin)
	s.ball(Vector3(0, 0.0636, 0.0066), Vector3(0.0026, 0.0026, 0.0030), Color(0.88, 0.45, 0.34))
	for k in [-1.0, 1.0]:
		s.box(Vector3(k * 0.0024, 0.0660, 0.0062), Vector3(0.0014, 0.0014, 0.0008), black)
	s.box(Vector3(0, 0.0610, 0.0063), Vector3(0.0056, 0.0012, 0.0010), Color(0.18, 0.09, 0.04))
	s.tube(Vector3(0, 0.0780, 0), 0.0066, 0.0078, 0.0170, black, Vector3.ZERO, 12)
	s.box(Vector3(0, 0.0706, 0.0062), Vector3(0.0106, 0.0012, 0.0066), black, Vector3(0.25, 0, 0))
	s.box(Vector3(0, 0.0780, 0.0072), Vector3(0.0050, 0.0064, 0.0012), Color(0.90, 0.72, 0.24))
	s.ball(Vector3(0, 0.0890, 0), Vector3(0.0046, 0.0100, 0.0046), white if what == "drum" else red.lightened(0.1))
	if what == "drum":
		s.tube(Vector3(0.0, 0.0330, 0.0170), 0.0105, 0.0105, 0.0110, Color(0.10, 0.22, 0.46), Vector3(0.35, 0, 0), 14)
		s.tube(Vector3(0.0, 0.0384, 0.0190), 0.0098, 0.0098, 0.0010, white, Vector3(0.35, 0, 0), 14)
		s.line(Vector3(0.0128, 0.0396, 0.0072), Vector3(0.0030, 0.0420, 0.0200), 0.0009, wood)
		s.line(Vector3(-0.0140, 0.0380, 0.0060), Vector3(-0.0030, 0.0425, 0.0205), 0.0009, wood)
	else:
		var hold := Vector3(0.0138, 0.0310, 0.0080)
		var mid := Vector3(0.0146, 0.0640, 0.0020)
		s.line(hold, mid, 0.0019, wood)
		s.line(mid, Vector3(0.0215, 0.0850, -0.0080) if what == "bent" else Vector3(0.0152, 0.0930, -0.0030), 0.0011, Color(0.62, 0.64, 0.68))
	return s.make(0.34, 0.12)

# ---------------------------------------------------------------- paper

## A leaf out of a cheap book: a picture on top, lines under it, one corner turned up.
static func page(seed_: int) -> Node3D:
	var s = _new()
	var r := RandomNumberGenerator.new()
	r.seed = 40 + seed_
	var paper := Color(0.84, 0.77, 0.60)
	var ink := Color(0.13, 0.11, 0.12)
	s.box(Vector3(0, 0.004, 0), Vector3(0.150, 0.0012, 0.210), paper)
	s.box(Vector3(0.060, 0.0105, 0.090), Vector3(0.042, 0.0012, 0.048), paper.lightened(0.10), Vector3(-0.32, 0, 0.40))
	s.box(Vector3(0, 0.0050, -0.054), Vector3(0.104, 0.0006, 0.074), ink)
	for i in 5:                                               # (a stair, a door, something pale upon it)
		s.box(Vector3(-0.036 + i * 0.015, 0.0054, -0.030 - i * 0.008), Vector3(0.034, 0.0006, 0.0030), Color(0.62, 0.57, 0.46))
	s.box(Vector3(0.030, 0.0054, -0.062), Vector3(0.012, 0.0006, 0.030), Color(0.90, 0.88, 0.78))
	s.ball(Vector3(0.030, 0.0054, -0.080), Vector3(0.009, 0.0008, 0.010), Color(0.92, 0.90, 0.80))
	for i in 8:
		s.box(Vector3(-0.004 + r.randf_range(-0.003, 0.003), 0.0048, 0.000 + i * 0.0108), Vector3(r.randf_range(0.084, 0.118) if i < 7 else 0.05, 0.0005, 0.0024), Color(ink, 1.0).lightened(0.12))
	return s.make(0.95)

# ---------------------------------------------------------------- moths

const SPAN := {"hawk": 0.23, "peppered": 0.16, "tiger": 0.185, "swallow": 0.17, "brass": 0.135, "clothes": 0.085, "silver_y": 0.14, "old_lady": 0.20}
static var _moth_mat: StandardMaterial3D = null

## She sits with her head up (y), her back is at +z. Returns [the moth, left wing, right wing].
static func moth(id: String, no: int) -> Array:
	if _moth_mat == null or not is_instance_valid(_moth_mat):
		_moth_mat = StandardMaterial3D.new()
		_moth_mat.albedo_texture = load(TEX_MOTHS) if ResourceLoader.exists(TEX_MOTHS) else null
		_moth_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_moth_mat.alpha_scissor_threshold = 0.42
		_moth_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_moth_mat.roughness = 0.75
		_moth_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_moth_mat.emission_enabled = true                     # (a little of the lamp she sits under: she may be found)
		_moth_mat.emission_texture = _moth_mat.albedo_texture
		_moth_mat.emission_energy_multiplier = 0.16
	var n := Node3D.new()
	var w: float = SPAN[id]
	var out: Array = [n]
	var u0 := (no % 4) / 4.0
	var v0 := (no / 4) / 2.0
	for s in [-1.0, 1.0]:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		var vs := PackedVector3Array()
		var us := PackedVector2Array()
		var ns := PackedVector3Array()
		var ix := PackedInt32Array()
		for i in 5:                                           # (the wing bends a little: it is not a card)
			var x := i / 4.0
			for y in [1.0, -1.0]:
				vs.append(Vector3(s * x * w * 0.5, y * w * 0.5, sin(x * PI) * w * 0.035))
				us.append(Vector2(u0 + (0.5 + s * x * 0.498) * 0.25, v0 + (0.5 - y * 0.498) * 0.5))
				ns.append(Vector3(-s * cos(x * PI) * 0.1, 0, 1).normalized())
		for i in 4:
			var q := i * 2
			ix.append_array([q, q + 2, q + 1, q + 1, q + 2, q + 3] if s > 0.0 else [q, q + 1, q + 2, q + 1, q + 3, q + 2])
		a[Mesh.ARRAY_VERTEX] = vs
		a[Mesh.ARRAY_NORMAL] = ns
		a[Mesh.ARRAY_TEX_UV] = us
		a[Mesh.ARRAY_INDEX] = ix
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = _moth_mat
		if id == "clothes":                                     # (she sits where no lamp shines)
			mi.material_override = _moth_mat.duplicate()
			mi.material_override.emission_energy_multiplier = 0.8
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(mi)
		out.append(mi)
	return out

# ---------------------------------------------------------------- the camera, the toys, the bird

## The photographer's camera: it looks along +z. `cloth` hangs down behind it.
static func camera() -> Node3D:
	var s = _new()
	var oak := Color(0.42, 0.24, 0.11)
	var dark := Color(0.035, 0.030, 0.032)
	var brass := Color(0.82, 0.60, 0.24)
	for a in [0.0, TAU / 3.0, -TAU / 3.0]:
		var d := Vector3(sin(a), 0, cos(a))
		s.line(Vector3(0, 1.18, 0) + d * 0.06, d * 0.44, 0.017, oak, 0.010)
		s.line(Vector3(0, 0.62, 0) + d * 0.235, Vector3(0, 0.62, 0), 0.006, brass)
	s.tube(Vector3(0, 1.20, 0), 0.10, 0.10, 0.03, brass, Vector3.ZERO, 14)
	s.box(Vector3(0, 1.235, 0.03), Vector3(0.22, 0.035, 0.44), oak)
	s.box(Vector3(0, 1.40, -0.14), Vector3(0.30, 0.32, 0.07), oak)
	s.box(Vector3(0, 1.40, 0.16), Vector3(0.22, 0.25, 0.04), oak)
	for i in 7:                                               # the bellows
		var t := i / 6.0
		var w := lerpf(0.255, 0.165, t) * (1.0 if i % 2 == 0 else 0.90)
		s.box(Vector3(0, 1.40, -0.09 + t * 0.22), Vector3(w, w * 1.08, 0.032), dark.lightened(0.02 * (i % 2)))
	s.tube(Vector3(0, 1.40, 0.215), 0.052, 0.052, 0.08, brass, Vector3(PI * 0.5, 0, 0), 16)
	s.tube(Vector3(0, 1.40, 0.262), 0.058, 0.060, 0.016, brass.lightened(0.1), Vector3(PI * 0.5, 0, 0), 16)
	s.tube(Vector3(0, 1.40, 0.271), 0.044, 0.044, 0.002, Color(0.05, 0.08, 0.13), Vector3(PI * 0.5, 0, 0), 16)
	for q in [[Vector3(0, 1.575, -0.20), Vector3(0.35, 0.03, 0.26), 0.10], [Vector3(-0.175, 1.36, -0.22), Vector3(0.03, 0.46, 0.24), 0.0], [Vector3(0.175, 1.34, -0.22), Vector3(0.03, 0.50, 0.24), 0.0],
			[Vector3(0.0, 1.30, -0.335), Vector3(0.33, 0.56, 0.03), -0.12]]:
		s.box(q[0], q[1], dark, Vector3(q[2], 0, 0))
	return s.make(0.62, 0.0)

## A folding table before the toy maker's window, and what he did not lose. Its top is at 0.74, its front is +z.
static func toys() -> Node3D:
	var s = _new()
	var wood := Color(0.36, 0.22, 0.12)
	s.box(Vector3(0, 0.725, 0), Vector3(1.10, 0.03, 0.50), wood)
	s.box(Vector3(0, 0.66, 0.262), Vector3(1.14, 0.18, 0.012), Color(0.14, 0.26, 0.24))
	for x in [-0.48, 0.48]:
		s.line(Vector3(x, 0.71, -0.20), Vector3(x, 0.0, 0.20), 0.018, wood)
		s.line(Vector3(x, 0.71, 0.20), Vector3(x, 0.0, -0.20), 0.018, wood)
	var at := Vector3(-0.40, 0.74, -0.04)                      # a horse on wheels
	var grey := Color(0.44, 0.43, 0.41)
	s.box(at + Vector3(0, 0.022, 0), Vector3(0.17, 0.012, 0.07), Color(0.62, 0.12, 0.08))
	for x in [-0.065, 0.065]:
		s.tube(at + Vector3(x, 0.016, 0), 0.016, 0.016, 0.09, Color(0.84, 0.64, 0.20), Vector3(PI * 0.5, 0, 0), 12)
		for z in [-0.018, 0.018]:
			s.line(at + Vector3(x * 0.7, 0.09, z), at + Vector3(x * 0.85, 0.028, z), 0.007, grey)
	s.ball(at + Vector3(0, 0.105, 0), Vector3(0.135, 0.062, 0.056), grey)
	s.line(at + Vector3(0.050, 0.115, 0), at + Vector3(0.080, 0.170, 0), 0.021, grey, 0.014)
	s.ball(at + Vector3(0.096, 0.172, 0), Vector3(0.060, 0.030, 0.026), grey, Vector3(0, 0, -0.45))
	s.line(at + Vector3(0.046, 0.140, 0), at + Vector3(0.074, 0.185, 0), 0.010, Color(0.16, 0.12, 0.10))
	s.line(at + Vector3(-0.066, 0.115, 0), at + Vector3(-0.100, 0.070, 0), 0.009, Color(0.16, 0.12, 0.10), 0.004)
	at = Vector3(0.43, 0.74, 0.10)                             # a top
	s.tube(at + Vector3(0, 0.026, 0), 0.004, 0.044, 0.044, Color(0.12, 0.34, 0.52), Vector3(0, 0, 0.22), 16)
	s.tube(at + Vector3(-0.007, 0.056, 0), 0.044, 0.012, 0.018, Color(0.84, 0.64, 0.20), Vector3(0, 0, 0.22), 16)
	s.line(at + Vector3(-0.008, 0.060, 0), at + Vector3(-0.016, 0.096, 0), 0.005, wood)
	at = Vector3(0.38, 0.74, -0.13)                            # a box with somebody in it
	s.box(at + Vector3(0, 0.055, 0), Vector3(0.11, 0.11, 0.11), Color(0.20, 0.36, 0.22))
	s.box(at + Vector3(0, 0.150, -0.058), Vector3(0.11, 0.085, 0.008), Color(0.20, 0.36, 0.22), Vector3(-0.3, 0, 0))
	for i in 5:
		s.tube(at + Vector3(0, 0.116 + i * 0.012, 0), 0.020, 0.020, 0.005, Color(0.80, 0.72, 0.50), Vector3(0.1, 0, 0.1 * (i % 2)), 10)
	s.ball(at + Vector3(0, 0.196, 0), Vector3.ONE * 0.052, Color(0.66, 0.46, 0.34))
	s.tube(at + Vector3(0, 0.236, 0), 0.027, 0.002, 0.050, Color(0.66, 0.10, 0.10), Vector3.ZERO, 12)
	for q in [[-0.18, 0.12, Color(0.72, 0.14, 0.10)], [-0.13, 0.17, Color(0.18, 0.30, 0.56)], [-0.22, 0.18, Color(0.84, 0.66, 0.22)]]:       # marbles
		s.ball(Vector3(q[0] * 1.0 - 0.04, 0.754, q[1]), Vector3.ONE * 0.026, q[2])
	return s.make(0.55)

## A clock from the Black Forest; it hangs or stands with its face to +z. The bird is out.
static func cuckoo() -> Node3D:
	var s = _new()
	var wood := Color(0.30, 0.16, 0.08)
	var pale := Color(0.88, 0.84, 0.72)
	s.box(Vector3(0, 0.13, 0), Vector3(0.17, 0.20, 0.11), wood)
	for k in [-1.0, 1.0]:
		s.box(Vector3(k * 0.055, 0.262, 0.005), Vector3(0.155, 0.016, 0.15), wood.darkened(0.25), Vector3(0, 0, -k * 0.72))
		s.ball(Vector3(k * 0.092, 0.075, 0.050), Vector3(0.036, 0.070, 0.014), Color(0.22, 0.30, 0.12), Vector3(0, 0, k * 0.5))
		s.line(Vector3(k * 0.034, 0.03, 0.0), Vector3(k * 0.034, -0.10, 0.03), 0.0016, Color(0.70, 0.56, 0.26))
		s.ball(Vector3(k * 0.034, -0.13, 0.034), Vector3(0.024, 0.062, 0.024), Color(0.20, 0.11, 0.06))
		s.box(Vector3(k * 0.034, 0.222, 0.078), Vector3(0.006, 0.046, 0.032), Color(0.40, 0.22, 0.10), Vector3(0, k * 0.4, 0))
	s.tube(Vector3(0, 0.115, 0.058), 0.052, 0.052, 0.006, pale, Vector3(PI * 0.5, 0, 0), 20)
	for i in 12:
		var a := TAU * i / 12.0
		s.box(Vector3(sin(a) * 0.043, 0.115 + cos(a) * 0.043, 0.0618), Vector3(0.003, 0.009, 0.001), Color(0.10, 0.07, 0.05), Vector3(0, 0, -a))
	s.line(Vector3(0, 0.115, 0.063), Vector3(0.0115, 0.095, 0.063), 0.0022, Color(0.10, 0.07, 0.05))
	s.line(Vector3(0, 0.115, 0.064), Vector3(0, 0.152, 0.064), 0.0016, Color(0.10, 0.07, 0.05))
	s.box(Vector3(0, 0.222, 0.056), Vector3(0.050, 0.046, 0.004), Color(0.05, 0.03, 0.02))
	s.line(Vector3(0, 0.210, 0.050), Vector3(0, 0.212, 0.095), 0.003, wood)
	s.ball(Vector3(0, 0.226, 0.100), Vector3(0.020, 0.022, 0.038), Color(0.34, 0.42, 0.52))
	s.ball(Vector3(0, 0.240, 0.116), Vector3(0.016, 0.016, 0.018), Color(0.34, 0.42, 0.52))
	s.tube(Vector3(0, 0.239, 0.129), 0.0036, 0.0006, 0.011, Color(0.90, 0.62, 0.16), Vector3(PI * 0.5, 0, 0), 8)
	return s.make(0.6)

# ---------------------------------------------------------------- her wall

## A wooden frame with a sheet in it: it hangs with its back at z 0 and looks along +z.
static func frame(w: float, h: float, wood: Color, sheet: Color, thick: float = 0.028) -> Node3D:
	var s = _new()
	s.box(Vector3(0, 0, 0.006), Vector3(w, h, 0.010), sheet)
	for k in [-1.0, 1.0]:
		s.box(Vector3(k * (w * 0.5), 0, 0.012), Vector3(thick, h + thick, 0.024), wood)
		s.box(Vector3(0, k * (h * 0.5), 0.012), Vector3(w + thick, thick, 0.024), wood.lightened(0.04))
	s.line(Vector3(-0.06, h * 0.5 + 0.01, 0.006), Vector3(0, h * 0.5 + 0.09, 0.004), 0.0015, Color(0.5, 0.42, 0.24))
	s.line(Vector3(0.06, h * 0.5 + 0.01, 0.006), Vector3(0, h * 0.5 + 0.09, 0.004), 0.0015, Color(0.5, 0.42, 0.24))
	return s.make(0.72)

# ---------------------------------------------------------------- the boards of the Theatre Royal

## The stage as the prompter sees it: he looks along -x. Its boards are at y 0, its edge at x 0, it is 6 m deep, z 0 is its middle.
static func stage() -> Array:
	var s = _new()
	var red := Color(0.42, 0.035, 0.040)
	var gold := Color(0.78, 0.56, 0.20)
	var dark := Color(0.012, 0.010, 0.012)
	for i in 24:                                              # the boards run to the back
		var t: float = [0.0, 0.030, 0.012, 0.045, 0.02][i % 5]
		s.box(Vector3(-3.0, -0.04, -3.6 + i * 0.313), Vector3(6.2, 0.08, 0.306), Color(0.24 + t, 0.145 + t * 0.7, 0.085 + t * 0.5))
	s.box(Vector3(0.06, -0.12, 0), Vector3(0.10, 0.30, 7.6), Color(0.20, 0.05, 0.05))
	s.box(Vector3(0.115, -0.03, 0), Vector3(0.03, 0.035, 7.6), gold)
	# the hall of Harrow House: painted boards behind, a stair, a gallery
	var wall := Color(0.20, 0.13, 0.15)
	s.box(Vector3(-5.9, 2.3, 0), Vector3(0.10, 5.4, 9.8), wall)
	for i in 11:
		s.box(Vector3(-5.84, 0.55, -4.3 + i * 0.86), Vector3(0.03, 0.80, 0.66), wall.lightened(0.07))
		s.box(Vector3(-5.84, 2.65, -4.3 + i * 0.86), Vector3(0.03, 2.50, 0.62), wall.lightened(0.035))
	s.box(Vector3(-5.83, 1.10, 0), Vector3(0.06, 0.07, 9.8), wall.lightened(0.16))
	for i in 9:                                               # the stair goes up to the right, away from the light
		var x := -4.75
		var z := -0.15 - i * 0.34
		s.box(Vector3(x, 0.09 + i * 0.09, z), Vector3(1.45, 0.18 + i * 0.18, 0.345), Color(0.30, 0.19, 0.12).lightened(0.02 * (i % 2)))
		s.box(Vector3(x, 0.186 + i * 0.18, z + 0.01), Vector3(0.80, 0.012, 0.35), Color(0.46, 0.06, 0.07))
		s.line(Vector3(x + 0.72, 0.18 + i * 0.18, z), Vector3(x + 0.72, 1.02 + i * 0.18, z), 0.022, Color(0.62, 0.52, 0.40))
	s.line(Vector3(-4.03, 1.02, -0.05), Vector3(-4.03, 2.60, -3.0), 0.040, Color(0.36, 0.20, 0.10))
	s.tube(Vector3(-4.03, 0.62, 0.06), 0.075, 0.075, 1.24, Color(0.36, 0.20, 0.10))
	s.ball(Vector3(-4.03, 1.31, 0.06), Vector3.ONE * 0.19, gold)
	# the long gallery's gold frame, with an empty chair painted in it
	var c := Vector3(-5.78, 2.45, 1.75)
	s.box(c, Vector3(0.05, 1.70, 1.34), gold)
	s.box(c + Vector3(0.03, 0, 0), Vector3(0.03, 1.46, 1.10), Color(0.16, 0.13, 0.11))
	for q in [[Vector3(0, -0.18, 0), Vector3(0.012, 0.07, 0.48)], [Vector3(0, 0.12, -0.22), Vector3(0.012, 0.62, 0.05)], [Vector3(0, 0.12, 0.22), Vector3(0.012, 0.62, 0.05)], [Vector3(0, 0.38, 0), Vector3(0.012, 0.16, 0.44)],
			[Vector3(0, -0.40, -0.21), Vector3(0.012, 0.40, 0.045)], [Vector3(0, -0.40, 0.21), Vector3(0.012, 0.40, 0.045)]]:
		s.box(c + Vector3(0.052, 0, 0) + q[0], q[1], Color(0.55, 0.38, 0.20))
	# a tall window with a moon that hangs on a string
	var g := Vector3(-5.80, 2.7, 3.15)
	s.box(g, Vector3(0.05, 2.30, 0.92), Color(0.44, 0.34, 0.24))
	s.box(g + Vector3(0.03, 0, 0), Vector3(0.02, 2.14, 0.78), Color(0.10, 0.17, 0.33))
	s.ball(g + Vector3(0.05, 0.58, 0.10), Vector3(0.02, 0.34, 0.34), Color(0.92, 0.90, 0.74))
	for y in [-0.55, 0.0, 0.55]:
		s.box(g + Vector3(0.06, y, 0), Vector3(0.02, 0.045, 0.78), Color(0.44, 0.34, 0.24))
	s.box(g + Vector3(0.06, 0, 0), Vector3(0.02, 2.14, 0.045), Color(0.44, 0.34, 0.24))
	s.box(Vector3(-3.05, 0.42, 2.55), Vector3(0.55, 0.06, 0.95), Color(0.34, 0.19, 0.10))        # his table, and on it a candle that is real
	for q in [[-0.2, -0.4], [0.2, -0.4], [-0.2, 0.4], [0.2, 0.4]]:
		s.line(Vector3(-3.05 + q[0], 0.40, 2.55 + q[1]), Vector3(-3.05 + q[0] * 1.1, 0.0, 2.55 + q[1] * 1.1), 0.03, Color(0.34, 0.19, 0.10))
	s.tube(Vector3(-3.05, 0.52, 2.45), 0.024, 0.020, 0.16, Color(0.90, 0.86, 0.74))
	# the curtain: folds on both sides, a swag over the top; behind it black
	for k in [-1.0, 1.0]:
		for i in 12:
			var z = k * (3.20 - i * 0.135)
			s.tube(Vector3(-1.02 - 0.07 * (i % 2), 2.35, z), 0.098, 0.074, 4.9, red.lightened(0.045 * (i % 3)), Vector3.ZERO, 10)
			s.tube(Vector3(-1.02 - 0.07 * (i % 2), 0.05, z), 0.106, 0.102, 0.05, gold.darkened(0.3), Vector3.ZERO, 10)
		for i in 9:                                           # a second one, further in: nobody may see into the wings
			var z = k * (4.45 - i * 0.16)
			s.tube(Vector3(-3.55 - 0.07 * (i % 2), 2.35, z), 0.115, 0.090, 5.2, red.darkened(0.25 - 0.05 * (i % 3)), Vector3.ZERO, 8)
		s.box(Vector3(-3.0, 2.4, k * 4.95), Vector3(6.6, 5.6, 0.10), dark)
	for i in 26:                                              # the swag along the top, and its fringe
		var u := i / 25.0
		var y := 2.36 + 0.30 * absf(sin(u * PI * 3.0))
		s.tube(Vector3(-1.00, y + 0.55, lerpf(-3.2, 3.2, u)), 0.155, 0.125, 1.10, red.lightened(0.04 * (i % 2)), Vector3.ZERO, 8)
		s.tube(Vector3(-1.00, y - 0.02, lerpf(-3.2, 3.2, u)), 0.162, 0.158, 0.06, gold.darkened(0.2), Vector3.ZERO, 8)
	s.box(Vector3(-3.0, 5.05, 0), Vector3(6.6, 0.12, 10.0), dark)
	# the shells of the footlights
	var lit = _new()
	for i in 7:
		var z := -2.7 + i * 0.9
		if absf(z) < 0.2:
			continue                                              # (the prompter's own place)
		s.box(Vector3(-0.02, 0.06, z), Vector3(0.05, 0.15, 0.24), Color(0.62, 0.42, 0.16), Vector3(0, 0, -0.35))
		lit.ball(Vector3(-0.12, 0.055, z), Vector3(0.05, 0.09, 0.05), Color(1.0, 0.76, 0.36))
	lit.ball(Vector3(-3.05, 0.635, 2.45), Vector3(0.022, 0.060, 0.022), Color(1.0, 0.80, 0.42))
	return [s.make(0.86), lit.make(1.0, 0.0, 1.6)]
