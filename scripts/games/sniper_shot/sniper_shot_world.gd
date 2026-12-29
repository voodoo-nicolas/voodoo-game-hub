extends Node3D

## Sniper Shot in 3D: two shores facing each other, the cover on them, the two women, bullets, dust and
## the cameras. It shows what sniper_shot_engine.gd holds; it decides nothing.
## Side 0 stands on z = 0 and looks towards -z, side 1 stands on z = -GAP and looks towards +z.

const Eng = preload("res://scripts/games/sniper_shot/sniper_shot_engine.gd")
const Data = preload("res://scripts/games/sniper_shot/sniper_shot_data.gd")
const Woman = preload("res://scripts/games/sniper_shot/sniper_shot_woman.gd")
const Scenery = preload("res://scripts/games/sniper_shot/sniper_shot_scenery.gd")
const Land = preload("res://scripts/games/sniper_shot/sniper_shot_land.gd")
const DIR := "res://games/sniper_shot/models/"
const GAP := 26.0
const STEP_Z := 1.0              # the firing step, behind the hider's line
const STEP_H := 0.9
var steps := [null, null]        # the two firing steps; a hider's own is put away so it never hides her
const CHUNKS := 260

## sky top / middle / low, cloud lit / dark, how clear the sky is (higher = fewer clouds), sun colour, sun direction
## (degrees), ambient, ground (dust), soil: the two tones of the ground, rock: the two tones of its sides, brick
## tones, water (deep, light), far land (three tones, how thick the air is, the most it hides)
const LOOKS := {
	"cove": {"sky": ["2a5a9e", "e8906c", "ffd99a"], "cloud": ["fff0d2", "b0627a"], "cover": 0.44, "sun": "ffd6a0", "dir": [-24, 58], "amb": "a9a2c8", "ground": "e6c88f",
		"soil": ["f0d6a4", "7d9040"], "rock": ["c79a62", "a8794c"], "brick": ["d8b48a", "b98a62", "ecd2a8"], "water": ["056080", "30c4c0"], "mirror": 0.36, "far": ["2f6238", "6f9040", "8a6a52", 0.0027, 0.52], "stars": 0.0},
	"canyon": {"sky": ["2f74c0", "9fcbe6", "f3dfbb"], "cloud": ["ffffff", "a9b4cc"], "cover": 0.50, "sun": "fff0d0", "dir": [-48, -40], "amb": "a9b4d4", "ground": "cf7d4c",
		"soil": ["d2814e", "b4602f"], "rock": ["9c4526", "d98d58"], "brick": ["e4c79e", "cba578", "f0dcba"], "water": ["2a6a5c", "7fae8c"], "far": ["a34a28", "dc9060", "c98a58", 0.0040, 0.66], "stars": 0.0},
	"glacier": {"sky": ["1f529c", "74a8dc", "cfe4f5"], "cloud": ["ffffff", "93acce"], "cover": 0.46, "sun": "fff2dc", "dir": [-32, 62], "amb": "93b2e4", "ground": "f1f6fb",
		"soil": ["f4f8fc", "b9d2ea"], "rock": ["2f7fb4", "bfe4f4"], "brick": ["86aac8", "6d92b4", "a6c6de"], "water": ["0a3f60", "2f8fb0"], "far": ["4c6076", "6f86a0", "f7fbff", 0.0042, 0.66], "stars": 0.0},
	"rooftop": {"sky": ["080a20", "2a1a58", "b8407f"], "cloud": ["a04a92", "2a1c50"], "cover": 0.46, "sun": "cdd6ff", "dir": [-42, 30], "amb": "7c7ca8", "ground": "4d4a66",
		"soil": ["55545f", "3c3b48"], "rock": ["2a2840", "2a2840"], "brick": ["b8685a", "934c48", "d08a72"], "water": ["0a0a1c", "2a1c4c"], "far": ["14122a", "14122a", "14122a", 0.004, 0.7], "stars": 1.0},
}
## Skull mode: the same places at the witching hour.
const SKULL := {"sky": ["05060c", "0e2219", "2fae5a"], "cloud": ["2c6a48", "08140f"], "sun": "b8ffd0", "dir": [-40, 40], "amb": "5a7a78", "stars": 1.0}

var engine
var skin := "classic"
var arena_built := ""
var stage: Node3D                 # sky, water, ground, scenery (per arena)
var cover_root: Node3D
var women: Array = [null, null]
var cam: Camera3D
var bricks: Array = [null, null]  # MultiMeshInstance3D per side
var brick_ids: Array = [{}, {}]   # "wall:cell" -> instance
var crates: Array = [[], []]      # per side, per stack: [Node3D..]
var barrels: Array = [[], []]
var chunk_mm: MultiMesh
var chunks: Array = []            # {p, v, r, w, s, on}
var chunk_next := 0
var chunks_awake := 0.0
var laser: MeshInstance3D
var laser_dot: MeshInstance3D
var tracer: MeshInstance3D
var bullet: Node3D
var money: Array = []             # {node, x}
var puffs: Array = []
var shake := 0.0
var shot_flash: OmniLight3D
var fire_light: OmniLight3D       # a barrel burning out
var fire_t := 0.0
var _dust_t := [0.0, 0.0]
var scenery                       # grass, clouds, animals, lamps (sniper_shot_scenery.gd)
var _t := 0.0
var _lamp_on := false
var _tube: MeshInstance3D
var _tex := {}
var _mats := {}
var sun_at := Vector3.UP          # the way to the sun
var ground_mat: ShaderMaterial
var stone_mat: ShaderMaterial
var shade_mat: ShaderMaterial     # weak chips: what lays a flat shadow under things; null = real shadows

func _init() -> void:
	cam = Camera3D.new()
	cam.near = 0.08
	cam.far = 400.0
	add_child(cam)

static func line_z(side: int) -> float:
	return 0.0 if side == 0 else -GAP

## +1 / -1: the way this side looks.
static func ahead(side: int) -> float:
	return -1.0 if side == 0 else 1.0

## A point of `side`'s cover plane in the world.
static func cover_point(side: int, a: Vector2) -> Vector3:
	return Vector3(a.x, a.y, line_z(side) + ahead(side) * Eng.WALL_D)

static func eye(side: int) -> Vector3:
	return Vector3(0.0, Eng.EYE_Y, line_z(side) - ahead(side) * (Eng.EYE_D - GAP))

func tex(n: String) -> Texture2D:
	if not _tex.has(n):
		_tex[n] = load(DIR + "world/" + n + ".webp")
	return _tex[n]

func mat(c: Color, t: String = "", scl: float = 1.0, rough: float = 0.95) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [c.to_html(), t, scl]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	if t != "":
		m.albedo_texture = tex(t)
		if weak:
			m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		if scl > 0.0 and t == "ground":
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			m.uv1_scale = Vector3.ONE * scl
	_mats[key] = m
	return m

func look() -> Dictionary:
	var l: Dictionary = LOOKS[Data.ARENAS[engine.arena if engine != null else 0].id].duplicate()
	if skin == "voodoo":
		for k in SKULL:
			l[k] = SKULL[k]
	return l

# ---------- building a place ----------

## Shows a duel: the place, the cover as it stands, both women.
func load_duel(e, looks: Array, rifles: Array) -> void:
	engine = e
	var key: String = str(engine.arena) + skin
	if arena_built != key:
		arena_built = key
		_build_stage()
	_build_cover()
	for s in 2:
		if women[s] == null:
			women[s] = Woman.new()
			add_child(women[s])
		var wkey: String = Woman.key_of(looks[s], rifles[s])
		if women[s].get_meta("key", "") != wkey:
			women[s].set_meta("key", wkey)
			women[s].build(looks[s], rifles[s])
		women[s].lay_shadow(shade_mat)
		women[s].stagger = 0.0
		women[s].visible = true
	clear_money()
	laser.visible = false
	laser_dot.visible = false
	for c in chunks:
		c.on = false
	for i in CHUNKS:
		chunk_mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))

## A weak built-in graphics chip: real shadows cost it half its time, so each woman gets a soft disc instead.
static var weak: bool = is_weak(RenderingServer.get_video_adapter_name())
static func is_weak(gpu: String) -> bool:
	if OS.get_environment("HUB_FULL_3D") == "1":      # to look at the full picture on a weak PC
		return false
	return "Intel" in gpu and ("UHD" in gpu or "HD Graphics" in gpu)

var blobs := []

func _place_blobs() -> void:
	if not weak or women[0] == null:
		return
	if blobs.is_empty():
		for s in 2:
			var q := QuadMesh.new()
			q.orientation = PlaneMesh.FACE_Y
			var m := StandardMaterial3D.new()
			m.albedo_texture = _soft()
			m.albedo_color = Color(0, 0, 0, 0.42)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			blobs.append(_mesh(self, q, m, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false))
	for s in 2:
		var w = women[s]
		var flat: float = w.prone_k
		blobs[s].visible = w.visible
		blobs[s].position = w.position + Vector3(0, 0.035, 0)
		blobs[s].rotation.y = w.rotation.y
		blobs[s].scale = Vector3(lerpf(0.95, 0.9, flat), 1, lerpf(0.95, 2.1, flat))

func _clear(n: Node) -> void:
	if n != null and is_instance_valid(n):
		n.queue_free()

func _mesh(parent: Node3D, m: Mesh, material: Material, at: Vector3, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = material
	mi.position = at
	mi.rotation_degrees = rot
	mi.scale = scl
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _build_stage() -> void:
	_clear(stage)
	stage = Node3D.new()
	add_child(stage)
	var l := look()
	var id: String = Data.ARENAS[engine.arena].id
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	var e := env.environment
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(str(l.sky[2]))
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(str(l.amb))
	e.ambient_light_energy = Land.AMB_E
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	# haze towards the far shore, and bright things bloom a little (not on weak chips)
	e.fog_enabled = true
	e.fog_light_color = Color(str(l.sky[2])).lerp(Color(str(l.sky[1])), 0.35)
	e.fog_light_energy = 0.9 if float(l.stars) < 0.5 else 0.5
	e.fog_density = 0.0045
	e.fog_sun_scatter = 0.2
	e.fog_sky_affect = 0.0
	e.glow_enabled = not weak
	e.glow_intensity = 0.55
	e.glow_bloom = 0.04
	e.glow_hdr_threshold = 0.92
	stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(l.dir[0], l.dir[1], 0)
	sun.light_color = Color(str(l.sun))
	sun.light_energy = Land.sun_power(l)
	sun.shadow_enabled = not weak
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 48.0
	sun.shadow_bias = 0.05
	sun.shadow_blur = 1.4
	sun.light_specular = 0.6
	stage.add_child(sun)
	sun_at = Basis.from_euler(sun.rotation) * Vector3(0, 0, 1)
	var dome := SphereMesh.new()
	dome.radius = 300.0
	dome.height = 600.0
	dome.radial_segments = 40
	dome.rings = 20
	_mesh(stage, dome, Land.sky(l, sun_at), Vector3(0, 0, -GAP / 2.0), Vector3.ZERO, Vector3.ONE, false).set_meta("keep", true)
	# the drop between the shores: water, a river far below, or the streets
	var deep := {"cove": -0.42, "canyon": -16.0, "glacier": -0.5, "rooftop": -30.0}[id] as float
	if id != "rooftop":
		var pm := PlaneMesh.new()
		pm.size = Vector2(500, 500 if id != "canyon" else 60)
		_mesh(stage, pm, Land.water(l, sun_at, 1.0 if id != "canyon" else 0.0), Vector3(0, deep, 0 if id != "canyon" else -GAP / 2.0), Vector3.ZERO, Vector3.ONE, false).set_meta("keep", true)
	ground_mat = Land.ground(id, l, sun_at, weak)
	stone_mat = Land.stone(id, l, sun_at, weak)
	shade_mat = Land.flat_shadow(id, l, sun_at) if weak else null
	for s in 2:
		_shore(s, id, deep)
		_step(s, id)
	call("_scene_" + id, l)
	scenery = Scenery.new()
	scenery.set_meta("keep", true)      # it moves
	stage.add_child(scenery)
	scenery.build(self, id, l, deep)
	Land.join(stage, shade_mat)
	for st in steps:
		Land.join(st, shade_mat)
	if laser == null:
		_make_tools()

## One shore: a flat top, and what lies past its edge (the roof: a square slab on its tower).
func _shore(s: int, id: String, deep: float) -> void:
	var m: Mesh
	var at := Vector3.ZERO
	if id == "rooftop":
		m = _box(Vector3(19.0, 0.3, 13.2))
		at = Vector3(0, -0.15, line_z(s) - ahead(s) * 3.4)
	else:
		m = Land.shore(s, id, deep)
	_mesh(stage, m, ground_mat, at, Vector3.ZERO, Vector3.ONE, false).set_meta("keep", true)

## The firing step: sandbags and a plank platform behind the hider's line.
func _step(s: int, id: String) -> void:
	var root := Node3D.new()
	stage.add_child(root)
	root.set_meta("keep", true)
	steps[s] = root
	var z := line_z(s) - ahead(s) * STEP_Z
	var wood := mat(Color("8a6238") if id != "rooftop" else Color("565a70"), "ground", 0.8)
	_mesh(root, _box(Vector3(1.5, 0.08, 0.85)), wood, Vector3(0, STEP_H - 0.04, z))
	var bag := CapsuleMesh.new()
	bag.radius = 0.13
	bag.height = 0.56
	bag.radial_segments = 10
	bag.rings = 3
	var bm := mat(Color("b89a68") if id != "glacier" else Color("d5dde6"), "ground", 0.9)
	for r in 4:
		for c in 3:
			for d in [-0.24, 0.24]:
				_mesh(root, bag, bm, Vector3((c - 1) * 0.5 + (0.12 if r % 2 else -0.06), 0.12 + r * 0.21, z + d), Vector3(0, 0, 90))

func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b

func _model(file: String, at: Vector3, height: float, yaw: float, tint: Color = Color.WHITE) -> void:
	var p := DIR + "decor/" + file + ".glb"
	if not ResourceLoader.exists(p):
		return
	var n: Node3D = (load(p) as PackedScene).instantiate()
	stage.add_child(n)
	var box := _bounds(n)
	var k := height / maxf(0.01, box.size.y)
	n.scale = Vector3.ONE * k
	n.position = at - Vector3(0, box.position.y * k, 0)
	n.rotation_degrees.y = yaw
	for m in _all_meshes(n):
		for i in m.mesh.get_surface_count():
			var key := "%s|%s|%d|%s" % [file, m.name, i, tint.to_html()]
			if not _mats.has(key):
				var mm = m.mesh.surface_get_material(i)
				if not (mm is StandardMaterial3D):
					continue
				var c: StandardMaterial3D = mm.duplicate()
				c.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
				c.metallic = 0.0
				c.roughness = 1.0
				c.albedo_color = c.albedo_color * tint
				if weak:
					c.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
				if c.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:      # leaves: cut out, not see-through
					c.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					c.alpha_scissor_threshold = 0.4
					c.cull_mode = BaseMaterial3D.CULL_DISABLED
				_mats[key] = c
			m.set_surface_override_material(i, _mats[key])

static func _all_meshes(n: Node, out: Array = []) -> Array:
	if n is MeshInstance3D and n.mesh != null:
		out.append(n)
	for c in n.get_children():
		_all_meshes(c, out)
	return out

static func _bounds(n: Node3D) -> AABB:
	var b := AABB()
	var first := true
	for m in _all_meshes(n):
		var x := Transform3D.IDENTITY
		var p: Node = m
		while p != n and p is Node3D:
			x = p.transform * x
			p = p.get_parent()
		var bb: AABB = x * m.get_aabb()
		b = bb if first else b.merge(bb)
		first = false
	return b

func _scene_cove(l: Dictionary) -> void:
	for s in 2:
		var z := line_z(s)
		var b := -ahead(s)
		for t in [[-8.2, 3.0, 6.0, "PalmTree_1"], [7.8, 4.6, 6.8, "PalmTree_3"], [-5.6, 6.6, 7.2, "PalmTree_3"], [4.6, 7.6, 5.8, "PalmTree_1"], [9.0, 1.0, 5.0, "PalmTree_1"]]:
			_model(t[3], Vector3(t[0], 0, z + b * t[1]), t[2], t[0] * 50.0, Color(1.12, 1.16, 0.95))
		for t in [[-9.0, 0.3, 1.0, "Rock_2"], [8.6, -1.2, 0.8, "Rock_5"], [-7.0, 8.0, 1.7, "Rock_5"], [1.4, 8.4, 1.5, "Rock_2"], [-9.9, 1.9, 0.6, "Rock_5"], [9.9, -0.2, 0.5, "Rock_2"]]:
			_model(t[3], Vector3(t[0], -0.05, z + b * t[1]), t[2], t[0] * 33.0, Color("ffdcae"))
		_hut(Vector3(-1.6, 0, z + b * 8.0), b)
	stage.add_child(Land.far_islands(l, sun_at))
	stage.get_child(-1).set_meta("keep", true)

## A beach hut: plank walls on posts, a thatched roof in three layers, a door left ajar, a window, a surfboard.
func _hut(at: Vector3, b: float) -> void:
	var planks := [mat(Color("c79a66"), "ground", 0.7), mat(Color("b38552"), "ground", 0.7), mat(Color("d6ad78"), "ground", 0.7)]
	var dark := mat(Color("4a2f1c"), "ground", 0.8)
	for i in 11:      # the front, board by board, and the back wall behind it
		var x := -1.5 + i * 0.3
		if absf(x - 0.45) > 0.45:
			_mesh(stage, _box(Vector3(0.285, 2.0 - 0.05 * (i % 3), 0.08)), planks[i * 7 % 3], at + Vector3(x, 1.0, -b * 1.05))
	_mesh(stage, _box(Vector3(3.1, 1.95, 2.0)), dark, at + Vector3(0, 0.97, 0))
	for sx in [-1.0, 1.0]:
		for i in 7:
			_mesh(stage, _box(Vector3(0.08, 2.0, 0.285)), planks[(i * 5 + 1) % 3], at + Vector3(sx * 1.58, 1.0, (i - 3) * 0.3))
		_mesh(stage, _box(Vector3(0.14, 2.3, 0.14)), dark, at + Vector3(sx * 1.95, 1.15, -b * 1.75))
	_mesh(stage, _box(Vector3(0.82, 1.72, 0.06)), planks[1], at + Vector3(0.86, 0.86, -b * 1.36), Vector3(0, 62.0 * b, 0))
	_mesh(stage, _box(Vector3(0.62, 0.52, 0.05)), mat(Color("2c4a56")), at + Vector3(-0.85, 1.25, -b * 1.1))
	for k in 2:
		_mesh(stage, _box(Vector3(0.72, 0.07, 0.09)), dark, at + Vector3(-0.85, 0.97 + k * 0.56, -b * 1.11))
	for k in 3:      # thatch
		var roof := PrismMesh.new()
		roof.size = Vector3(4.7 - k * 1.15, 1.35 - k * 0.30, 3.9 - k * 0.22)
		_mesh(stage, roof, mat(Color("b88a4c").lerp(Color("dcb878"), k * 0.4), "ground", 1.3), at + Vector3(0, 2.58 + k * 0.30, -b * 0.25))
	var board := SphereMesh.new()
	board.radius = 0.5
	board.height = 1.0
	_mesh(stage, board, mat(Color("38b6c4")), at + Vector3(-1.95, 1.0, -b * 1.3), Vector3(0, 30.0, -9.0), Vector3(0.5, 2.05, 0.09))
	_mesh(stage, board, mat(Color("fff2d8")), at + Vector3(-1.95, 1.0, -b * 1.31), Vector3(0, 30.0, -9.0), Vector3(0.14, 1.9, 0.095))

func _scene_canyon(l: Dictionary) -> void:
	for s in 2:
		var z := line_z(s)
		var b := -ahead(s)
		for t in [[-8.0, 2.6, 3.4, "Cactus_2"], [7.6, 3.8, 3.0, "Cactus_4"], [-5.0, 7.2, 3.8, "Cactus_4"], [4.4, 6.8, 2.4, "Cactus_2"]]:
			_model(t[3], Vector3(t[0], 0, z + b * t[1]), t[2], t[0] * 50.0)
		for t in [[-9.2, 0.2, 1.3, "Rock_2"], [8.8, -0.8, 1.1, "Rock_5"], [1.8, 8.6, 2.6, "Rock_5"], [-2.6, 8.8, 1.8, "Rock_2"]]:
			_model(t[3], Vector3(t[0], -0.05, z + b * t[1]), t[2], t[0] * 33.0, Color("ffa06c"))
	for m in [Land.canyon_floor(l, sun_at, -16.0), Land.buttes(l, sun_at, -16.5)]:
		stage.add_child(m)
		m.set_meta("keep", true)
	# a rope bridge nobody uses any more
	for sx in [8.3, 9.5]:
		for k in 2:
			_mesh(stage, _box(Vector3(0.12, 1.8, 0.12)), mat(Color("5a3a22")), Vector3(sx, 0.9, -3.0 if k == 0 else -GAP + 3.0))
		for i in 18:      # the ropes
			var u0 := i / 18.0
			var u1 := (i + 1) / 18.0
			var p0 := Vector3(sx, 1.6 - 2.6 * sin(PI * u0), lerpf(-3.0, -GAP + 3.0, u0))
			var p1 := Vector3(sx, 1.6 - 2.6 * sin(PI * u1), lerpf(-3.0, -GAP + 3.0, u1))
			_mesh(stage, _box(Vector3(0.05, 0.05, p0.distance_to(p1) + 0.03)), mat(Color("8a6a44")), (p0 + p1) / 2.0, Vector3(rad_to_deg(asin((p0.y - p1.y) / p0.distance_to(p1))), 180, 0), Vector3.ONE, false)
	for i in 26:
		if i % 9 == 4 or i == 15:      # some planks are gone
			continue
		var u := (i + 0.5) / 26.0
		_mesh(stage, _box(Vector3(1.2, 0.06, 0.52)), mat(Color("8a6238").darkened(0.12 * (i % 3)), "ground", 0.8), Vector3(8.9, 0.1 - 2.6 * sin(PI * u), lerpf(-3.0, -GAP + 3.0, u)), Vector3(cos(PI * u) * 22.0, i * 13 % 7 - 3, 0), Vector3.ONE, false)

func _scene_glacier(l: Dictionary) -> void:
	for s in 2:
		var z := line_z(s)
		var b := -ahead(s)
		for t in [[-8.2, 3.0, 4.6, "PineTree_Snow_2"], [7.8, 4.4, 5.4, "PineTree_Snow_4"], [-5.2, 6.8, 6.0, "PineTree_Snow_4"], [4.4, 7.4, 5.0, "PineTree_Snow_2"], [0.8, 8.8, 6.4, "PineTree_Snow_2"], [9.2, 1.2, 3.4, "PineTree_Snow_2"]]:
			_model(t[3], Vector3(t[0], 0, z + b * t[1]), t[2], t[0] * 50.0, Color(1.10, 1.14, 1.16))
		for t in [[-9.0, 0.2, 1.1, "Rock_Snow_2"], [8.8, -1.0, 0.9, "Rock_Snow_2"], [-2.0, 8.2, 1.6, "Rock_Snow_2"]]:
			_model(t[3], Vector3(t[0], -0.05, z + b * t[1]), t[2], t[0] * 33.0, Color(1.0, 1.08, 1.16))
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for i in 16:   # floes: a white top on blue ice, no two the same shape
		var r := rng.randf_range(0.8, 2.6)
		var at := Vector3(rng.randf_range(-24, 24), -0.5, rng.randf_range(-20, -6.4))
		var rows := []
		var cut := []
		for c in 11:
			cut.append(rng.randf_range(0.78, 1.12))
		for p in [[0.0, 0.17], [0.6, 0.17], [0.96, 0.15], [1.02, 0.02], [0.93, -0.35]]:
			var row := []
			for c in 11:
				var a := -TAU * c / 11.0
				row.append(at + Vector3(cos(a) * r * 1.3, 0, sin(a) * r) * float(p[0]) * float(cut[c]) + Vector3(0, p[1], 0))
			rows.append(row)
		_mesh(stage, Land.sheet(rows, true), ground_mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)
	stage.add_child(Land.far_peaks(l, sun_at))
	stage.get_child(-1).set_meta("keep", true)

func _scene_rooftop(l: Dictionary) -> void:
	var roof_m := mat(Color("1d1b30"))
	for m in Land.city(l, skin == "voodoo"):
		stage.add_child(m)
		m.set_meta("keep", true)
	for s in 2:
		var z := line_z(s)
		var b := -ahead(s)
		# parapets at the sides and back with a pale coping, a water tank, a stair house, a sign
		var con := mat(Color("6a6684"), "ground", 0.4)
		var cap := mat(Color("9a96b4"), "ground", 0.4)
		for sx in [-1.0, 1.0]:
			_mesh(stage, _box(Vector3(0.35, 0.9, 13)), con, Vector3(sx * 9.3, 0.45, z + b * 3.4))
			_mesh(stage, _box(Vector3(0.47, 0.09, 13.1)), cap, Vector3(sx * 9.3, 0.93, z + b * 3.4))
		_mesh(stage, _box(Vector3(18.9, 0.9, 0.35)), con, Vector3(0, 0.45, z + b * 9.8))
		_mesh(stage, _box(Vector3(18.9, 0.09, 0.47)), cap, Vector3(0, 0.93, z + b * 9.8))
		_mesh(stage, _box(Vector3(19.0, 0.16, 0.3)), cap, Vector3(0, 0.0, z - b * 3.1))
		_mesh(stage, _box(Vector3(3.0, 2.6, 2.4)), con, Vector3(5.4, 1.3, z + b * 6.6))
		_mesh(stage, _box(Vector3(3.3, 0.14, 2.7)), cap, Vector3(5.4, 2.66, z + b * 6.6))
		_mesh(stage, _box(Vector3(0.9, 1.9, 0.08)), mat(Color("b0424e")), Vector3(5.4, 0.95, z + b * 5.38))
		var lamp := StandardMaterial3D.new()
		lamp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lamp.albedo_color = Color("ffd9a0")
		_mesh(stage, _box(Vector3(0.5, 0.12, 0.14)), lamp, Vector3(5.4, 2.12, z + b * 5.34), Vector3.ZERO, Vector3.ONE, false)
		var tank := CylinderMesh.new()
		tank.top_radius = 1.3
		tank.bottom_radius = 1.3
		tank.height = 2.2
		tank.radial_segments = 20
		_mesh(stage, tank, mat(Color("8a6650"), "ground", 0.6), Vector3(-5.6, 2.9, z + b * 6.8))
		var hat := CylinderMesh.new()
		hat.top_radius = 0.05
		hat.bottom_radius = 1.5
		hat.height = 0.75
		hat.radial_segments = 20
		_mesh(stage, hat, mat(Color("5a4654"), "ground", 0.6), Vector3(-5.6, 4.36, z + b * 6.8))
		for k in 3:      # hoops
			var hoop := CylinderMesh.new()
			hoop.top_radius = 1.335
			hoop.bottom_radius = 1.335
			hoop.height = 0.06
			hoop.radial_segments = 20
			_mesh(stage, hoop, roof_m, Vector3(-5.6, 2.15 + k * 0.75, z + b * 6.8))
		for k in 4:
			_mesh(stage, _box(Vector3(0.14, 1.9, 0.14)), roof_m, Vector3(-5.6 + (k % 2 - 0.5) * 1.7, 0.95, z + b * 6.8 + (k / 2 - 0.5) * 1.7))
		var neon := StandardMaterial3D.new()
		neon.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		neon.albedo_color = Color("ff4fa0") if s == 1 else Color("4fe0ff")
		var ring := TorusMesh.new()
		ring.inner_radius = 1.02
		ring.outer_radius = 1.16
		var sign_at := Vector3(0.2, 4.2, z + b * 9.0)
		_mesh(stage, ring, neon, sign_at, Vector3(90, 0, 0), Vector3.ONE, false)
		_mesh(stage, _box(Vector3(3.2, 0.12, 0.12)), neon, sign_at, Vector3.ZERO, Vector3.ONE, false)
		_mesh(stage, _box(Vector3(0.12, 3.2, 0.12)), neon, sign_at, Vector3.ZERO, Vector3.ONE, false)
		var halo := StandardMaterial3D.new()      # its glow in the damp air
		halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		halo.cull_mode = BaseMaterial3D.CULL_DISABLED
		halo.albedo_texture = _soft()
		halo.albedo_color = Color(neon.albedo_color, 0.42)
		var q := QuadMesh.new()
		q.size = Vector2(7.0, 7.0)
		_mesh(stage, q, halo, sign_at + Vector3(0, 0, b * 0.2), Vector3.ZERO, Vector3.ONE, false).set_meta("keep", true)
		for sx in [-1.0, 1.0]:
			_mesh(stage, _box(Vector3(0.12, 3.2, 0.12)), roof_m, Vector3(0.2 + sx * 0.9, 1.6, z + b * 9.1), Vector3.ZERO, Vector3.ONE, false)

# ---------- the cover ----------

func _build_cover() -> void:
	_clear(cover_root)
	cover_root = Node3D.new()
	add_child(cover_root)
	var l := look()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var brick := BoxMesh.new()
	brick.size = Vector3(Eng.CW * 0.99, Eng.CH * 0.985, 0.32)
	brick.material = stone_mat
	for s in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = brick
		var n := 0
		for w in engine.cover[s].walls:
			n += w.cells.size()
		mm.instance_count = n
		brick_ids[s] = {}
		var i := 0
		for wi in engine.cover[s].walls.size():
			var w: Dictionary = engine.cover[s].walls[wi]
			for c in w.cells.size():
				var p := cover_point(s, Eng.cell_pos(w, c)) + Vector3(0, 0, rng.randf_range(-0.028, 0.028))
				var b := Basis()
				mm.set_instance_transform(i, Transform3D(b if w.cells[c] == 1 else b.scaled(Vector3.ZERO), p))
				mm.set_instance_color(i, Color(str(l.brick[rng.randi() % 3])) * Color.from_hsv(0, 0, rng.randf_range(0.80, 1.12)))
				brick_ids[s]["%d:%d" % [wi, c]] = i
				i += 1
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_overlay = shade_mat
		cover_root.add_child(mi)
		bricks[s] = mi
		crates[s] = []
		for k in engine.cover[s].crates:
			var stack := []
			for lv in k.hp.size():
				stack.append(_crate(s, k.x, lv, k.hp[lv] < 2))
			crates[s].append(stack)
		barrels[s] = []
		for b in engine.cover[s].barrels:
			var node := Node3D.new()
			node.position = cover_point(s, Vector2(b.x, 0))
			cover_root.add_child(node)
			node.visible = b.on
			var cy := CylinderMesh.new()
			cy.top_radius = Eng.BARREL_R
			cy.bottom_radius = Eng.BARREL_R
			cy.height = Eng.BARREL_H
			cy.radial_segments = 20
			cy.rings = 1
			cy.cap_top = false
			var m := StandardMaterial3D.new()
			m.albedo_texture = tex("barrel")
			m.roughness = 0.6
			m.metallic_specular = 0.2
			m.uv1_scale = Vector3(1, 2, 1)
			if skin == "voodoo":
				m.albedo_color = Color("9dff8a")
				m.emission_enabled = true
				m.emission = Color("1c6a2a")
			_mesh(node, cy, m, Vector3(0, Eng.BARREL_H / 2.0, 0), Vector3(0, 40, 0)).material_overlay = shade_mat
			for h in [0.02, 0.33, 0.66, 0.985]:      # the ribs of the drum
				var rib := TorusMesh.new()
				rib.inner_radius = Eng.BARREL_R * 0.95
				rib.outer_radius = Eng.BARREL_R * 1.045
				rib.rings = 20
				rib.ring_segments = 6
				_mesh(node, rib, mat(Color("a02c1e") if skin != "voodoo" else Color("4a8a4a"), "", 1.0, 0.6), Vector3(0, Eng.BARREL_H * h, 0), Vector3.ZERO, Vector3.ONE, false)
			var lid := CylinderMesh.new()
			lid.top_radius = Eng.BARREL_R * 0.94
			lid.bottom_radius = Eng.BARREL_R * 0.94
			lid.height = 0.03
			_mesh(node, lid, mat(Color("8a2018")), Vector3(0, Eng.BARREL_H - 0.02, 0))
			barrels[s].append(node)

func _crate(s: int, x: float, lv: int, hurt: bool) -> Node3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex("crate")
	m.uv1_scale = Vector3(3, 2, 1)
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var d := Eng.CRATE * 0.97
	if weak:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	var c := _mesh(cover_root, _box(Vector3(d, d, d * 0.8)), m, cover_point(s, Vector2(x, (lv + 0.5) * Eng.CRATE)), Vector3(0, 3 - lv * 5, 0))
	c.material_overlay = shade_mat
	if hurt:
		_hurt_crate(c)
	return c

func _hurt_crate(c: MeshInstance3D) -> void:
	c.material_override.albedo_color = Color(0.68, 0.62, 0.58)
	c.rotation_degrees.z = 4.0

# ---------- tools: laser, tracer, bullet, dust ----------

func _make_tools() -> void:
	var red := StandardMaterial3D.new()
	red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	red.albedo_color = Color(1.0, 0.12, 0.1, 0.75)
	red.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	red.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	laser = _mesh(self, _box(Vector3(0.028, 0.028, 1)), red, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)
	var dot := SphereMesh.new()
	dot.radius = 0.07
	dot.height = 0.14
	dot.radial_segments = 12
	dot.rings = 6
	var dm := red.duplicate() as StandardMaterial3D
	dm.albedo_color = Color(1.0, 0.25, 0.2, 1.0)
	laser_dot = _mesh(self, dot, dm, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)
	var tm := red.duplicate() as StandardMaterial3D
	tm.albedo_color = Color(1.0, 0.9, 0.6, 0.9)
	tracer = _mesh(self, _box(Vector3(0.05, 0.05, 1)), tm, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)
	bullet = Node3D.new()
	add_child(bullet)
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color("e8a848")
	brass.metallic = 0.6
	brass.roughness = 0.3
	brass.emission_enabled = true
	brass.emission = Color("5a3208")
	var cap := CapsuleMesh.new()
	cap.radius = 0.035
	cap.height = 0.2
	_mesh(bullet, cap, brass, Vector3.ZERO, Vector3(90, 0, 0), Vector3.ONE, false)
	for i in 3:   # rings of air behind it
		var ring := TorusMesh.new()
		ring.inner_radius = 0.07 + i * 0.05
		ring.outer_radius = 0.078 + i * 0.05
		var rm := StandardMaterial3D.new()
		rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rm.albedo_color = Color(1, 1, 1, 0.35 - i * 0.09)
		rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mesh(bullet, ring, rm, Vector3(0, 0, 0.14 + i * 0.24), Vector3(90, 0, 0), Vector3.ONE, false)
	for n in [laser, laser_dot, tracer, bullet]:
		n.visible = false
	shot_flash = OmniLight3D.new()
	shot_flash.light_color = Color("ffc27a")
	shot_flash.omni_range = 9.0
	shot_flash.light_energy = 0.0
	add_child(shot_flash)
	fire_light = OmniLight3D.new()
	fire_light.light_color = Color("ff8a3a")
	fire_light.omni_range = 13.0
	fire_light.light_energy = 0.0
	fire_light.shadow_enabled = false
	add_child(fire_light)
	chunk_mm = MultiMesh.new()
	chunk_mm.transform_format = MultiMesh.TRANSFORM_3D
	chunk_mm.use_colors = true
	var cm := BoxMesh.new()
	cm.size = Vector3(0.2, 0.14, 0.2)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex("brick")
	m.vertex_color_use_as_albedo = true
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	cm.material = m
	chunk_mm.mesh = cm
	chunk_mm.instance_count = CHUNKS
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = chunk_mm
	mi.custom_aabb = AABB(Vector3(-20, -2, -GAP - 12), Vector3(40, 14, GAP + 24))
	add_child(mi)
	for i in CHUNKS:
		chunks.append({"p": Vector3.ZERO, "v": Vector3.ZERO, "r": Vector3.ZERO, "w": Vector3.ZERO, "s": 1.0, "on": false})
		chunk_mm.set_instance_color(i, Color.WHITE)

static func _stretch(n: Node3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	if d.length() < 0.01:
		return
	n.global_transform = Transform3D(Basis.looking_at(d.normalized(), Vector3.UP).scaled_local(Vector3(1, 1, d.length())), (a + b) / 2.0)

func show_laser(shooter: int, a: Vector2, locked: bool) -> void:
	var to := cover_point(1 - shooter, a)
	if engine.what_at(1 - shooter, a).is_empty():
		var q := Eng.behind(a)
		to = Vector3(q.x, q.y, line_z(1 - shooter))
	laser.visible = true
	laser_dot.visible = true
	_stretch(laser, women[shooter].muzzle(), to)
	laser_dot.global_position = to + Vector3(0, 0, ahead(1 - shooter) * 0.18)
	laser_dot.scale = Vector3.ONE * (1.7 + 0.5 * sin(_t * 40.0) if locked else 1.0)
	laser.scale.x = 2.2 if locked else 1.0

func hide_laser() -> void:
	if laser != null:
		laser.visible = false
		laser_dot.visible = false

func chunk(p: Vector3, v: Vector3, col: Color, s: float = 1.0) -> void:
	var c: Dictionary = chunks[chunk_next]
	c.p = p
	c.v = v
	c.r = Vector3(randf(), randf(), randf()) * TAU
	c.w = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
	c.s = s
	c.on = true
	chunk_mm.set_instance_color(chunk_next, col)
	chunk_next = (chunk_next + 1) % CHUNKS
	chunks_awake = 4.0

func puff(at: Vector3, col: Color, n: int, size: float, up: float = 0.6, life: float = 0.9) -> void:
	burst(at, [Color(col, 0.85), Color(col, 0.0)], n, size, up, up * 3.2, life)

## A one-off cloud of soft specks. cols: its colours from birth to death. grow: how much each speck swells
## (1 = stays, under 1 = shrinks). add: glowing (fire, sparks) instead of dusty.
func burst(at: Vector3, cols: Array, n: int, size: float, v0: float, v1: float, life: float, grav: Vector3 = Vector3(0, 0.5, 0),
		spread: float = 110.0, grow: float = 1.0, add: bool = false, dir: Vector3 = Vector3.UP, damp: float = 2.5) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = maxi(1, n * 3 / 5) if weak else n
	p.lifetime = life
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = v0
	p.initial_velocity_max = v1
	p.gravity = grav
	p.damping_min = damp * 0.4
	p.damping_max = damp
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	if grow != 1.0:
		var c := Curve.new()
		c.add_point(Vector2(0, 1.0 / grow if grow > 1.0 else 1.0))
		c.add_point(Vector2(1, 1.0 if grow > 1.0 else grow))
		p.scale_amount_curve = c
	var q := QuadMesh.new()
	q.size = Vector2(size, size) * (grow if grow > 1.0 else 1.0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _soft()
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	q.material = m
	p.mesh = q
	var g := Gradient.new()
	var offs := PackedFloat32Array()
	for i in cols.size():
		offs.append(float(i) / maxf(1.0, cols.size() - 1.0))
	g.offsets = offs
	g.colors = PackedColorArray(cols)
	p.color_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.global_position = at
	p.emitting = true
	puffs.append([p, life + 0.4])

## A shape that swells and fades, then goes (the heart of a blast, its ring on the ground).
func _swell(mesh: Mesh, at: Vector3, rot: Vector3, c0: Color, c1: Color, s0: Vector3, s1: Vector3, secs: float, soft: bool = false) -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = c0
	if soft:
		m.albedo_texture = _soft()
	var n := _mesh(self, mesh, m, at, rot, s0, false)
	var tw := n.create_tween().set_parallel(true)
	tw.tween_property(n, "scale", s1, secs).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color", c1, secs).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(n.queue_free)

## A barrel goes up (owner 2026-12-25: "make the explosion look better"): a white-hot heart, a ring racing
## over the ground, a ball of fire that rolls up into black smoke, sparks that arc and fall, burning bits,
## a scorched patch, and firelight that flickers out.
func boom(p: Vector3, out: float) -> void:
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 16
	ball.rings = 8
	_swell(ball, p, Vector3.ZERO, Color(1.0, 0.95, 0.75, 0.85), Color(1.0, 0.4, 0.1, 0.0), Vector3.ONE * 0.5, Vector3.ONE * 3.4, 0.26)
	_swell(ball, p, Vector3.ZERO, Color(1.0, 0.6, 0.2, 0.38), Color(0.8, 0.2, 0.05, 0.0), Vector3.ONE * 0.8, Vector3.ONE * 5.0, 0.42)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.42
	ring.outer_radius = 0.5
	ring.rings = 40
	ring.ring_segments = 6
	_swell(ring, Vector3(p.x, 0.07, p.z), Vector3.ZERO, Color(1.0, 0.9, 0.7, 0.8), Color(1.0, 0.6, 0.3, 0.0), Vector3(1.0, 0.3, 1.0), Vector3(13.0, 0.3, 13.0), 0.5)
	var flat := QuadMesh.new()
	flat.size = Vector2.ONE
	_swell(flat, Vector3(p.x, 0.09, p.z), Vector3(-90, 0, 0), Color(1.0, 0.8, 0.5, 0.7), Color(1.0, 0.5, 0.2, 0.0), Vector3.ONE * 2.0, Vector3.ONE * 9.0, 0.35, true)
	# fire: bright, rising, turning to smoke
	burst(p, [Color(1.0, 0.97, 0.8, 0.95), Color(1.0, 0.72, 0.2, 0.9), Color(0.95, 0.3, 0.06, 0.6), Color(0.25, 0.1, 0.06, 0.0)], 26, 1.3, 1.2, 5.5, 0.75, Vector3(0, 2.4, 0), 180.0, 1.8, true)
	burst(p + Vector3(0, 0.4, 0), [Color(1.0, 0.85, 0.4, 0.9), Color(1.0, 0.45, 0.1, 0.7), Color(0.3, 0.1, 0.05, 0.0)], 14, 1.0, 2.5, 6.5, 0.6, Vector3(0, 3.5, 0), 60.0, 2.2, true)
	# smoke: dark, slow, climbing and spreading for a few seconds
	burst(p + Vector3(0, 0.6, 0), [Color(0.16, 0.13, 0.13, 0.0), Color(0.16, 0.13, 0.13, 0.78), Color(0.3, 0.28, 0.28, 0.5), Color(0.45, 0.43, 0.43, 0.0)], 24, 1.2, 0.6, 3.0, 3.4, Vector3(0.25, 1.1, 0), 75.0, 2.6, false, Vector3.UP, 1.4)
	# dust thrown out along the ground
	var dust := _dust(0.25)
	burst(Vector3(p.x, 0.25, p.z), [Color(dust, 0.7), Color(dust, 0.0)], 18, 1.1, 2.0, 6.5, 1.3, Vector3(0, 0.3, 0), 88.0, 2.0, false, Vector3.UP, 4.0)
	# sparks
	burst(p, [Color(1.0, 0.95, 0.7, 1.0), Color(1.0, 0.6, 0.15, 1.0), Color(1.0, 0.3, 0.05, 0.0)], 46, 0.09, 4.0, 13.0, 1.1, Vector3(0, -11.0, 0), 80.0, 0.3, true, Vector3.UP, 0.6)
	for k in 22:
		chunk(p, Vector3(randf_range(-5.5, 5.5), randf_range(3.0, 10.0), randf_range(-5.5, 5.5)), [Color("c43a24"), Color("2a2426"), Color("ff9a3a")][k % 3], randf_range(0.4, 1.15))
	# the ground stays black where it stood
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_texture = _soft()
	sm.albedo_color = Color(0.03, 0.02, 0.02, 0.0)
	var scorch := _mesh(cover_root, flat, sm, Vector3(p.x, 0.022, p.z), Vector3(-90, randf() * 360.0, 0), Vector3(4.2, 3.4, 1.0), false)
	scorch.create_tween().tween_property(sm, "albedo_color:a", 0.78, 0.3)
	shot_flash.global_position = p + Vector3(0, 0.6, out)
	shot_flash.light_energy = 10.0
	fire_light.global_position = p + Vector3(0, 1.0, out * 0.5)
	fire_t = 1.0
	shake = maxf(shake, 1.0)

## The colour of dust thrown up here: the ground's own, dim by night (specks take no light themselves).
func _dust(pale: float) -> Color:
	var l := look()
	return Color(str(l.ground)).lerp(Color.WHITE, pale).darkened(0.0 if float(l.stars) < 0.5 else 0.45)

## A little dust under a running foot.
func step_dust(s: int) -> void:
	if women[s] == null:
		return
	var c := _dust(0.2)
	burst(women[s].position + Vector3(0, 0.06, 0), [Color(c, 0.5), Color(c, 0.0)], 3, 0.32, 0.2, 0.7, 0.55, Vector3(0, 0.3, 0), 70.0, 1.8)

static var _soft_tex: GradientTexture2D
static func _soft() -> Texture2D:
	if _soft_tex == null:
		_soft_tex = GradientTexture2D.new()
		_soft_tex.width = 64
		_soft_tex.height = 64
		_soft_tex.fill = GradientTexture2D.FILL_RADIAL
		_soft_tex.fill_from = Vector2(0.5, 0.5)
		_soft_tex.fill_to = Vector2(0.5, 0.0)
		_soft_tex.gradient = Gradient.new()
		_soft_tex.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.0)])
	return _soft_tex

## Muzzle flash and the streak of the shot.
func muzzle(shooter: int, a: Vector2) -> void:
	var from: Vector3 = women[shooter].muzzle()
	_stretch(tracer, from, cover_point(1 - shooter, a))
	tracer.visible = true
	tracer.set_meta("left", 0.07)
	shot_flash.global_position = from
	shot_flash.light_energy = 5.0
	var dir := (cover_point(1 - shooter, a) - from).normalized()
	burst(from, [Color(1.0, 0.92, 0.6, 1.0), Color(1.0, 0.6, 0.2, 0.0)], 8, 0.34, 1.0, 5.0, 0.16, Vector3.ZERO, 22.0, 1.0, true, dir, 6.0)
	burst(from, [Color(0.8, 0.8, 0.82, 0.45), Color(0.8, 0.8, 0.82, 0.0)], 5, 0.3, 0.2, 0.9, 1.1, Vector3(0, 0.5, 0), 40.0, 2.4, false, dir)
	# the spent case flips out to her right
	var right := dir.cross(Vector3.UP).normalized()
	chunk(from - dir * 0.75, right * randf_range(1.6, 2.4) + Vector3(0, randf_range(2.0, 3.0), 0), Color("e8b04a"), 0.22)
	if scenery != null and is_instance_valid(scenery):
		scenery.scare = 1.0

## Everything one shot did to the cover and to her (r = engine.fire()).
func show_hit(r: Dictionary) -> void:
	var s: int = r.target
	var at := cover_point(s, r.a)
	var out := ahead(s)
	var l := look()
	if not r.bricks.is_empty():
		var i := 0
		for b in r.bricks:
			var id: int = brick_ids[s]["%d:%d" % b]
			var mm: MultiMesh = bricks[s].multimesh
			var p := mm.get_instance_transform(id).origin
			var col := mm.get_instance_color(id)
			mm.set_instance_transform(id, Transform3D(Basis().scaled(Vector3.ZERO), p))
			var away := (p - at) * 3.0
			for k in (2 if r.bricks.size() < 30 else 1):
				chunk(p + Vector3(randf_range(-0.1, 0.1), 0, 0), Vector3(away.x + randf_range(-1.2, 1.2), away.y + randf_range(0.6, 3.2), -out * randf_range(-0.8, 2.6)), col, randf_range(0.55, 1.25))
			if i % 6 == 0:
				var dust := Color(str(l.brick[2])).lerp(Color.WHITE, 0.3).darkened(0.0 if float(l.stars) < 0.5 else 0.45)
				burst(p, [Color(dust, 0.8), Color(dust, 0.0)], 5, 0.6, 0.5, 2.0, 1.2, Vector3(0, 0.25, 0), 110.0, 1.8)
			i += 1
		if r.blasts.is_empty():      # the bullet strikes stone: sparks and a spray of grit back at the shooter
			burst(at, [Color(1.0, 0.95, 0.7, 1.0), Color(1.0, 0.55, 0.15, 0.0)], 12, 0.07, 2.5, 8.0, 0.45, Vector3(0, -9.0, 0), 55.0, 0.4, true, Vector3(0, 0.3, out), 0.5)
			burst(at, [Color(str(l.brick[1]), 0.9), Color(str(l.brick[1]), 0.0)], 10, 0.11, 2.0, 6.0, 0.7, Vector3(0, -8.0, 0), 50.0, 1.0, false, Vector3(0, 0.4, out), 0.5)
	for c in r.crates:
		var stack: Array = crates[s][c[0]]
		if c[1] >= stack.size():
			continue
		var n: MeshInstance3D = stack[c[1]]
		if c[2]:
			stack.remove_at(c[1])
			for k in 12:
				chunk(n.position + Vector3(randf_range(-0.4, 0.4), randf_range(-0.4, 0.4), randf_range(-0.3, 0.3)), Vector3(randf_range(-2.5, 2.5), randf_range(1, 4), randf_range(-2, 2)), Color("a87440"), randf_range(0.7, 1.6))
			puff(n.position, Color("c9a678"), 8, 0.9)
			n.queue_free()
			for k in range(c[1], stack.size()):
				create_tween().tween_property(stack[k], "position:y", (k + 0.5) * Eng.CRATE, 0.28).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		else:
			_hurt_crate(n)
			puff(at, Color("c9a678"), 5, 0.4)
	for b in r.blasts:
		var n: Node3D = barrels[s][b]
		n.visible = false
		boom(n.position + Vector3(0, 0.5, 0), out)
	if r.kind == "miss":
		# past everything: dust where it lands, or a splash
		var from := eye(1 - s)
		var dir := (at - from).normalized()
		if dir.y < -0.002:
			var hit := from + dir * (from.y / -dir.y)
			if hit.distance_to(from) < 60.0:
				puff(hit, _dust(0.0), 6, 0.5, 1.0)
	if r.dmg > 0.0:
		var q := Eng.behind(r.a)
		puff(Vector3(q.x, q.y, line_z(s)), Color("ff6a5a"), 5, 0.28, 0.8, 0.4)
	if r.dmg > 0.0 or r.blast_dmg > 0.0:
		# thrown back from the shot; a blast throws her away from the barrel
		var push := Vector3(0, 0, -out)
		if r.dmg <= 0.0 and not r.blasts.is_empty():
			push = Vector3(signf(women[s].position.x - barrels[s][r.blasts[0]].position.x), 0, -out * 0.5)
		women[s].hit(r.part == "head", push)
	if r.dead:
		women[s].pose("dead", 0.1)

# ---------- money ----------

func clear_money() -> void:
	for m in money:
		if is_instance_valid(m.node):
			m.node.queue_free()
	money.clear()

func lay_money(side: int, xs: Array) -> void:
	clear_money()
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("ffc93a")
	gold.metallic = 0.3
	gold.roughness = 0.35
	gold.emission_enabled = true
	gold.emission = Color("6a4204")
	var coin := CylinderMesh.new()
	coin.top_radius = 0.17
	coin.bottom_radius = 0.17
	coin.height = 0.05
	coin.radial_segments = 18
	coin.rings = 1
	for x in xs:
		var n := Node3D.new()
		add_child(n)
		n.position = Vector3(x, 0, line_z(side))
		for i in 4:
			_mesh(n, coin, gold, Vector3(0.012 * sin(i * 2.3), 0.05 + i * 0.056, 0.012 * cos(i * 1.7)))
		var up := _mesh(n, coin, gold, Vector3(0, 0.55, 0), Vector3(90, 0, 0), Vector3.ONE * 1.15)
		up.name = "Spin"
		money.append({"node": n, "x": x})

## Picks up what lies at x; true when there was something.
func take_money(x: float) -> bool:
	for m in money:
		if absf(m.x - x) < 0.45:
			puff(m.node.position + Vector3(0, 0.4, 0), Color("ffe28a"), 8, 0.22, 1.2, 0.5)
			m.node.queue_free()
			money.erase(m)
			return true
	return false

# ---------- the women ----------

## Puts one hider where the engine has her. moving: is she on the go?
func place_hider(s: int, moving: bool, dt: float) -> void:
	var b: Dictionary = engine.body[s]
	var w = women[s]
	if s == 0 and steps[0] != null:
		steps[0].visible = false
	# from the firing step she drops down to her line, not in one jump
	var k := 1.0 - exp(-9.0 * dt)
	w.position = Vector3(b.x, lerpf(w.position.y, 0.0, k), lerpf(w.position.z, line_z(s), k))
	var to := PI if s == 0 else 0.0
	if int(b.stance) == Eng.PRONE or moving:
		to = float(b.dir) * PI / 2.0
	w.rotation.y = lerp_angle(w.rotation.y, to, minf(1.0, dt * 12.0))
	_dust_t[s] -= dt
	if moving and int(b.stance) != Eng.PRONE and _dust_t[s] <= 0.0:
		_dust_t[s] = 0.3 if int(b.stance) == Eng.STAND else 0.5
		step_dust(s)
	if w.now == "dead" or (w.now == "hit" and w.ap.is_playing() and (not moving or w.reeling())):
		return
	match int(b.stance):
		Eng.STAND:
			w.pose("run" if moving else "idle")
		Eng.CROUCH:
			w.pose("crouch_run" if moving else "crouch")
		Eng.PRONE:
			w.pose("crawl" if moving else "prone")

## Puts the shooter on her step, rifle up, turned to where she aims.
func place_shooter(s: int, a: Vector2) -> void:
	var w = women[s]
	if steps[s] != null:
		steps[s].visible = true
	w.position = Vector3(0, STEP_H - 0.02, line_z(s) - ahead(s) * STEP_Z)
	var from := eye(s)
	var d := cover_point(1 - s, a) - from
	w.rotation.y = atan2(d.x, d.z)
	w.ik.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	w.pose("aim")

# ---------- cameras ----------

## Behind the hider: her, her wall and the far shore.
func cam_hide(s: int, dt: float, portrait: bool) -> void:
	var b: Dictionary = engine.body[s]
	var back := -ahead(s)
	var low: float = [0.0, 0.35, 0.8][int(b.stance)]
	var at := Vector3(b.x * 0.94, 2.75 - low * 0.8, line_z(s) + back * (5.4 if portrait else 5.9))
	var to := Vector3(b.x * 0.9, 1.25 - low * 0.35, line_z(s) - back * 5.0)
	_glide(at, to, 66.0 if portrait else 50.0, dt, 6.0)

## Down the rifle: a = the aimed point, h = how many metres of the far cover fit the screen's height.
func cam_scope(s: int, a: Vector2, h: float) -> void:
	cam.near = 3.0       # looks past her own wall, which may be as tall as the step
	steps[1 - s].visible = true
	cam.position = eye(s)
	cam.look_at(cover_point(1 - s, a))
	cam.fov = rad_to_deg(2.0 * atan(h / 2.0 / (Eng.EYE_D - Eng.WALL_D)))
	_jolt()

## Weak chips: hole = the scope's glass as a share of half the screen (x, y); zero = no scope before the eye.
func tube(hole: Vector2) -> void:
	if not weak or (_tube == null and hole == Vector2.ZERO):
		return
	if _tube == null:
		_tube = Land.tube()
		add_child(_tube)
	_tube.visible = hole != Vector2.ZERO
	if _tube.visible:
		_tube.material_override.set_shader_parameter("hole", hole)

func _glide(at: Vector3, to: Vector3, fov: float, dt: float, speed: float) -> void:
	cam.near = 0.05
	tube(Vector2.ZERO)
	var k := 1.0 if dt <= 0.0 else 1.0 - exp(-speed * dt)
	cam.position = cam.position.lerp(at, k)
	var want := cam.global_transform.looking_at(to, Vector3.UP).basis.get_rotation_quaternion()
	cam.quaternion = cam.quaternion.slerp(want, k)
	cam.fov = lerpf(cam.fov, fov, k)
	_jolt()

func _jolt() -> void:
	if shake > 0.01:
		cam.h_offset = randf_range(-1, 1) * shake * 0.12
		cam.v_offset = randf_range(-1, 1) * shake * 0.12
	else:
		cam.h_offset = 0.0
		cam.v_offset = 0.0

## Beside the bullet; u = 0..1 of the way.
func cam_bullet(shooter: int, a: Vector2, u: float) -> void:
	var from: Vector3 = women[shooter].muzzle()
	var q := Eng.behind(a)
	var to := Vector3(q.x, q.y, line_z(1 - shooter))
	var p := from.lerp(to, u)
	bullet.visible = u < 1.0
	bullet.global_transform = Transform3D(Basis.looking_at((to - from).normalized(), Vector3.UP), p)
	bullet.rotate_object_local(Vector3.FORWARD, _t * 24.0)
	var dir := (to - from).normalized()
	var side := dir.cross(Vector3.UP).normalized()
	cam.near = 0.05
	tube(Vector2.ZERO)
	cam.fov = 48.0
	cam.position = p - dir * lerpf(0.9, 1.5, u) + side * 0.16 + Vector3(0, lerpf(0.13, 0.2, u), 0)
	cam.look_at(p + dir * 3.0)
	_jolt()

## The hit, seen from beside her along the shore, behind the cover line, where nothing stands in between.
func cam_hit(s: int, dt: float) -> void:
	var w = women[s]
	var sx := -1.0 if w.position.x > 0.0 else 1.0
	tube(Vector2.ZERO)
	steps[s].visible = false
	var at: Vector3 = Vector3(w.position.x + sx * 3.1, 1.45, line_z(s) - ahead(s) * 0.9)
	var to: Vector3 = Vector3(w.position.x, 0.95, line_z(s) - ahead(s) * 0.1)
	if dt <= 0.0:
		cam.position = at
	else:
		cam.position += Vector3(-sx * dt * 0.35, 0, 0)
	cam.look_at(to)
	cam.fov = 48.0
	_jolt()

## In front of a woman (the end of the duel, the shop's turntable).
func cam_face(s: int, dt: float, dist: float = 3.3, turn: float = 0.0) -> void:
	var w = women[s]
	cover_root.visible = false       # what is left of her wall would stand between
	var f := Vector3(sin(turn) * 0.8, 0, ahead(s)).normalized()
	_glide(w.position + f * dist + Vector3(0, 1.35, 0), w.position + Vector3(0, 1.0, 0), 50.0, dt, 4.0)

func _process(dt: float) -> void:
	_t += dt
	_place_blobs()
	shake = maxf(0.0, shake - dt * 1.6)
	if shot_flash != null and shot_flash.light_energy > 0.0:
		shot_flash.light_energy = maxf(0.0, shot_flash.light_energy - dt * 40.0)
	if fire_light != null and fire_t > 0.0:
		fire_t = maxf(0.0, fire_t - dt / 1.6)
		fire_light.light_energy = fire_t * fire_t * 7.0 * (0.75 + 0.25 * sin(_t * 31.0) * sin(_t * 17.0))
	if weak and ground_mat != null and shot_flash != null:      # its ground and walls take these lights by hand
		var on: OmniLight3D = shot_flash if shot_flash.light_energy > fire_light.light_energy else fire_light
		var v := Vector4(on.global_position.x, on.global_position.y, on.global_position.z, on.light_energy * 0.55)
		if v.w > 0.0 or _lamp_on:
			_lamp_on = v.w > 0.0
			ground_mat.set_shader_parameter("lamp", v)
			stone_mat.set_shader_parameter("lamp", v)
	if tracer != null and tracer.visible:
		tracer.set_meta("left", float(tracer.get_meta("left", 0.0)) - dt)
		if float(tracer.get_meta("left")) <= 0.0:
			tracer.visible = false
	for m in money:
		var c = m.node.get_node_or_null("Spin")
		if c != null:
			c.rotation.y = _t * 3.0
			c.position.y = 0.55 + sin(_t * 3.0 + m.x) * 0.06
	for i in range(puffs.size() - 1, -1, -1):
		puffs[i][1] -= dt
		if puffs[i][1] <= 0.0:
			puffs[i][0].queue_free()
			puffs.remove_at(i)
	if chunks_awake > 0.0:
		chunks_awake -= dt
		var d := minf(dt, 0.04)
		for i in CHUNKS:
			var c: Dictionary = chunks[i]
			if not c.on:
				continue
			c.v.y -= 11.0 * d
			c.p += c.v * d
			c.r += c.w * d
			var lie: float = 0.06 * c.s
			if c.p.y < lie and c.v.y < 0.0 and _on_land(c.p):
				c.p.y = lie
				c.v = Vector3(c.v.x * 0.45, -c.v.y * 0.28, c.v.z * 0.45)
				c.w *= 0.35
				if c.v.length() < 0.5:
					c.v = Vector3.ZERO
					c.w = Vector3.ZERO
			elif c.p.y < -20.0:
				c.on = false
			chunk_mm.set_instance_transform(i, Transform3D(Basis.from_euler(c.r).scaled(Vector3.ONE * c.s), c.p))

static func _on_land(p: Vector3) -> bool:
	return absf(p.x) < 9.5 and (p.z > -3.2 or p.z < -GAP + 3.2) and p.y > -0.5
