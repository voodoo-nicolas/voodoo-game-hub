extends Node3D

## TechWars: the 3D view from inside the suit. Everything stands where the rules (techwars_engine.gd) say; nothing here
## decides anything. build() lists its work, build_step() does one piece (so a bar can move), show_events() turns what
## happened into light and smoke, sync() follows the fight every frame.

const E = preload("res://scripts/games/techwars/techwars_engine.gd")
const Data = preload("res://scripts/games/techwars/techwars_data.gd")
const Map = preload("res://scripts/games/techwars/techwars_map.gd")
const Look = preload("res://scripts/games/techwars/techwars_look.gd")
const Build = preload("res://scripts/games/techwars/techwars_build.gd")
const Robot = preload("res://scripts/games/techwars/techwars_robot.gd")
const Fx = preload("res://scripts/games/techwars/techwars_fx.gd")
const Parts = preload("res://scripts/games/techwars/techwars_parts.gd")
const Bloom = preload("res://scripts/games/techwars/techwars_bloom.gd")
const Life = preload("res://scripts/games/techwars/techwars_life.gd")

const FOV := 66.0
const SLICES := 5                # the field in five by five pieces: what is behind you is not drawn

var engine: E
var look: Dictionary
var skin := "classic"
var quality := 1
var paint: Dictionary = Data.PAINTS[0]
var cam := Camera3D.new()
var hands := Node3D.new()
var arm: Array = [MeshInstance3D.new(), MeshInstance3D.new()]
var arm_mat: ShaderMaterial
var stage := Node3D.new()
var fx: Fx
var robots := {}                 # id -> Robot
var pilot_paint := Callable()    # online: seat -> an entry of Data.PAINTS
var cars := {}                   # car of the map -> node
var shake := 0.0
var bob := 0.0
var kick := [0.0, 0.0]
var fov_push := 0.0
var land_dip := 0.0
var green := 0.0                 # how far the Rustbloom has come here, 0..1: set it before build()
var _goal: Node3D                # the blooms at the light you walk to
var free_cam := false            # pictures: the camera stays where it was put
var t := 0.0
var _turn := Vector2.ZERO        # how fast the view turns: the arms lag behind
var _was_yaw := 0.0
var _was_pitch := 0.0
var _jobs: Array = []
var _count := 1
var _bits: ShaderMaterial
var _plan: SubViewport
var _ground: ShaderMaterial
var _city: ShaderMaterial
var _stacks: Array = []
var _packs: Array = []
var _lamp: OmniLight3D
var _lamp_t := 0.0
var _smoke_t := 0.0
var _spans := {}                 # box of the map -> [its mesh, first corner, corners]: so that one house can go
var _made := {}                  # box -> node: rubble that came later
var _falls: Array = []           # {n: pivot, d, t, secs, way: the angle it ends at, sink}
var _posts := {}                 # kind and quarter -> MultiMesh
var _post_no := []               # post -> its place in there
var _post_in: Array[String] = []  # post -> which MultiMesh
var _post_falls: Array = []      # [post, seconds so far]
var _plan_old := false
var _domes := {}                 # id of an Umbrella -> its bubble
var _crate: Node3D
var _ammo: Array = []
var _own := {}                   # our drones: id -> node
var _decoy: Robot
var nv := 0.0                    # how far the night vision is on, 0..1
var _env: Environment
var _over := 0.0                 # how far up the picture from above is, 0..1

static func is_weak() -> bool:
	var gpu := RenderingServer.get_video_adapter_name()
	return "Intel" in gpu and ("UHD" in gpu or "HD Graphics" in gpu)

static func best_quality() -> int:
	if is_weak() or OS.has_feature("web"):
		return 0
	return 1 if OS.has_feature("mobile") or OS.has_feature("pc_low") else 2

## How finely the picture is drawn: weak chips get a third of a million dots, phones two thirds, stretched to fit. px = the size of the view.
static func fine(px: Vector2, q: int) -> float:
	return clampf(sqrt([360000.0, 640000.0, 2600000.0][q] / maxf(px.x * px.y, 1.0)), 0.4, 1.0)

func _init() -> void:
	add_child(cam)
	cam.fov = FOV
	cam.near = 0.08
	cam.far = 900.0
	cam.add_child(hands)
	for a in arm:
		hands.add_child(a)
		a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stage)

func build(e: E, p_skin: String, p_quality: int, p_paint: Dictionary) -> void:
	engine = e
	skin = p_skin
	quality = p_quality
	paint = p_paint
	look = Look.of(e.zone, skin, e.night)
	Look.plainly = quality == 0
	for c in stage.get_children():
		c.queue_free()
	robots.clear()
	cars.clear()
	_near.clear()
	_stacks.clear()
	_packs.clear()
	_glow_mat = null
	_post_in.clear()
	for d in [_spans, _made, _posts, _glow, _domes, _own, _big]:
		d.clear()
	for d in [_falls, _post_no, _post_falls, _ammo]:
		d.clear()
	_crate = null
	_decoy = null
	_lumps.clear()
	_lump_mesh.clear()
	_lump_n = 0
	nv = 0.0
	_sky_nv = 0.0
	_over = 0.0
	shake = 0.0
	_jobs = [_make_noise, _make_light, _make_sky, _make_plan, _make_ground]
	for k in SLICES * SLICES:
		_jobs.append(_make_blocks.bind(k))
	_jobs.append_array([_make_canal, _make_posts, _make_things])
	for k in 16:
		_jobs.append(_make_street.bind(k))
	for k in 4:
		_jobs.append(_make_land.bind(k))
	for k in 3:
		_jobs.append(_make_green.bind(k))
	_jobs.append(_make_goal)
	_jobs.append_array([_make_rim.bind(0), _make_rim.bind(1), _make_far, _make_cars, _make_life, _make_bits, _make_fx, _make_arms])
	var kinds := {}
	for g in e.goals:
		for w in g.waves:
			for k in w:
				kinds[k] = true
	if e.mission < 0:
		for k in ["skitter", "grunt", "drone", "lancer", "warden", "brute", "roller", "tank", "sniper", "mite", "hopper", "wreck", "jet", "coil", "digger"]:
			kinds[k] = true
	if kinds.has("hive") or e.sneaky:
		kinds["mite"] = true
	for k in kinds:
		_jobs.append(Robot.meshes.bind(k, bool(look.neon)))
	_jobs.append(_make_giant)
	_count = _jobs.size()

func build_step() -> bool:
	if _jobs.is_empty():
		return false
	var job: Callable = _jobs.pop_front()
	var was := stage.get_child_count()
	job.call()
	for i in range(was, stage.get_child_count()):          # who made it (tools count the corners by it)
		stage.get_child(i).set_meta("by", job.get_method())
	return not _jobs.is_empty()

func progress() -> float:
	return 1.0 - _jobs.size() / float(maxi(_count, 1))

func _mesh(m: Mesh, mat: Material, shadow: bool = false) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = m
	i.material_override = mat
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow and _real() else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(i)
	return i

func _real() -> bool:
	return quality > 1

func _make_noise() -> void:
	Look.noise()

func _make_light() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(look.fog[0])
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.9
	if quality > 0:
		env.glow_enabled = true
		env.glow_intensity = 0.75
		env.glow_bloom = 0.03
		env.glow_hdr_threshold = 0.95
		env.adjustment_enabled = true
		env.adjustment_contrast = 1.07
		env.adjustment_saturation = 1.12
	cam.environment = env
	_env = env
	if _real():
		var sun := DirectionalLight3D.new()
		sun.light_color = Color(look.sun[0])
		sun.light_energy = look.sun[1]
		sun.look_at_from_position(Look.sun_dir(look), Vector3.ZERO, Vector3.UP)
		sun.shadow_enabled = true
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = 130.0
		sun.shadow_normal_bias = 1.6
		stage.add_child(sun)
		_lamp = OmniLight3D.new()
		_lamp.omni_range = 26.0
		_lamp.light_energy = 0.0
		stage.add_child(_lamp)
	else:
		_lamp = null

var _sky: ShaderMaterial
var _sky_light := []
func _make_sky() -> void:
	var dome := SphereMesh.new()
	dome.radius = 700.0
	dome.height = 1400.0
	dome.radial_segments = 32
	dome.rings = 16
	var m := Look.plain(Look.SKY, look, {"high": Color(look.sky[0]), "middle": Color(look.sky[1]), "low": Color(look.sky[2]), "cloudy": look.cloud, "stars": 1.0 if look.neon or engine.zone == 4 or look.night else 0.0,
		"storm": Color(0, 0, 0) if look.neon else [Color(0, 0, 0), Color("8fb8a0"), Color("ff9a5a"), Color(0, 0, 0), Color("6a7cd8")][engine.zone], "aurora": (0.9 if look.night else 0.16) if engine.zone == 3 and not look.neon else 0.0})
	m.render_priority = -100
	_sky = m
	_sky_light = [m.get_shader_parameter("storm"), m.get_shader_parameter("aurora")]
	var s := _mesh(dome, m)
	s.name = "Sky"
	s.extra_cull_margin = 2000.0

func _make_plan() -> void:
	_plan = SubViewport.new()
	_plan.size = Vector2i.ONE * (1536 if quality > 0 else 1024)
	_plan.disable_3d = true
	_plan.render_target_update_mode = SubViewport.UPDATE_ONCE
	var p := Build.Plan.new()
	p.map = engine.map
	p.sun = Look.sun_dir(look)
	p.size = Vector2(_plan.size)
	_plan.add_child(p)
	stage.add_child(_plan)

func _make_ground() -> void:
	_ground = Look.surface(Look.GROUND, look, _real(), {"plan": _plan.get_texture(), "dirt_a": Color(look.dirt[0]), "dirt_b": Color(look.dirt[1]), "road_col": Color(look.road), "pool_col": Color(look.wet[0]), "pool": look.wet[1],
		"use_shade": 0.0 if _real() else 1.0, "neon": 1.0 if look.neon else 0.0})
	var c: float = engine.map.canal
	var parts := [Rect2(-700, -700, 1400, 1400)]
	if absf(c) < Map.HALF:                             # the canal is a gap in the ground
		var h := Map.HALF
		parts = [Rect2(-700, -700, 1400, 700 + c - Map.BANK), Rect2(-700, c + Map.BANK, 1400, 700 - c - Map.BANK), Rect2(-700, c - Map.BANK, 700 - h, Map.BANK * 2.0), Rect2(h, c - Map.BANK, 700 - h, Map.BANK * 2.0)]
	for q in parts:
		var p := PlaneMesh.new()
		p.size = q.size
		var n := _mesh(p, _ground)
		n.name = "Ground"
		n.position = Vector3(q.get_center().x, 0, q.get_center().y)
	_city = Look.surface(Look.CITY, look, _real(), {"lamp": Color(look.glow), "dust": Color(look.dirt[1]), "snow": 1.0 if engine.zone == 3 and not look.neon else 0.0, "neon": 1.0 if look.neon else 0.0})

## The buildings, a slice of the field at a time (so what is behind you is not drawn).
func _make_blocks(part: int) -> void:
	var m := Look.Maker.new()
	m.coarse = quality == 0
	var mine := []
	var wide := Map.HALF * 2.0 / SLICES
	for i in engine.map.boxes.size():
		var b: Dictionary = engine.map.boxes[i]
		if b.gone:
			continue
		var c: Vector3 = (b.a + b.b) * 0.5
		var k := clampi(int((c.x + Map.HALF) / wide), 0, SLICES - 1) + clampi(int((c.z + Map.HALF) / wide), 0, SLICES - 1) * SLICES
		if k == part:
			var from := m.v.size()
			Build.dress(m, b, look, quality > 0)
			mine.append([i, from, m.v.size() - from])
			if b.k == "stack":
				_stacks.append([Vector3(c.x, b.b.y, c.z), i])
	if not m.idx.is_empty():
		var n := _mesh(m.mesh(), _city, true)
		for x in mine:
			_spans[x[0]] = [n.mesh, x[1], x[2]]

func _make_canal() -> void:
	if absf(engine.map.canal) > Map.HALF:
		return
	var m := Look.Maker.new()
	Build.canal(m, engine.map, engine.zone, look, quality > 0)
	_mesh(m.mesh(), _city)
	var p := PlaneMesh.new()
	p.size = Vector2(Map.HALF * 2.0 + 8.0, Map.BANK * 2.0 + 0.6)
	var deep: Color = [Color("2c2a22"), Color("1c3a20"), Color("201410"), Color("1c3c50"), Color("141c30")][engine.zone]
	var n := _mesh(p, Look.surface(Look.WATER, look, false, {"deep": deep if not look.night else deep.darkened(0.7), "hot": 1.0 if engine.map.hot else 0.0}))
	n.position = Vector3(0, -0.95, engine.map.canal)

func _post_at(i: int, k: float) -> Transform3D:
	var p: Dictionary = engine.map.posts[i]
	var b := Basis(Vector3.UP, p.yaw) * (float(p.h) / (8.6 if p.k != "tree" else 8.75))
	if k > 0.0 and p.has("d"):
		b = Basis((p.d as Vector3).cross(Vector3.UP) * -1.0, k * 1.52) * b
	return Transform3D(b, p.p + Vector3(0, 0.25 * k, 0))

var _glow := {}                  # the same for the light of the lamps
var _glow_mat: ShaderMaterial
const GLOW_K := 0.62

func _light_at(i: int) -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -50, 0)) if engine.map.posts[i].down else _post_at(i, 0.0)

func _make_posts() -> void:
	var by := {}
	var shapes := {}
	for i in engine.map.posts.size():
		# by kind and by quarter of the field: what is behind you is not drawn
		var o: Vector3 = engine.map.posts[i].p
		var k: String = engine.map.posts[i].k + ("a" if o.x < 0.0 else "b") + ("a" if o.z < 0.0 else "b")
		_post_in.append(k)
		if not by.has(k):
			by[k] = []
		_post_no.append(by[k].size())
		by[k].append(i)
	for key in by:
		var k: String = (key as String).left(-2)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		if not shapes.has(k):
			shapes[k] = Build.post(k, engine.zone, look, quality > 0)
		mm.mesh = shapes[k]
		mm.instance_count = by[key].size()
		for n in by[key].size():
			mm.set_instance_transform(n, _post_at(by[key][n], 1.0 if engine.map.posts[by[key][n]].down else 0.0))
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = _city
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _real() else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = AABB(Vector3(-195 if key[-2] == "a" else -12, -5, -195 if key[-1] == "a" else -12), Vector3(207, 30, 207))
		stage.add_child(node)
		_posts[key] = mm
		if k == "lamp" and (look.night or look.neon or engine.zone == 4):      # they burn: the light goes out when they fall
			var gm := MultiMesh.new()
			_glow[key] = gm
			gm.transform_format = MultiMesh.TRANSFORM_3D
			gm.mesh = Build.glow()
			gm.instance_count = by[key].size()
			for n in by[key].size():
				gm.set_instance_transform(n, _light_at(by[key][n]))
			var g := MultiMeshInstance3D.new()
			g.multimesh = gm
			if _glow_mat == null:
				_glow_mat = Look.plain(Look.GLOW, look, {"lamp": Color(look.glow).lerp(Color("ffc98a"), 0.0 if look.neon else (0.85 if look.night else 0.4))})
			_glow_mat.set_shader_parameter("strong", GLOW_K)
			g.material_override = _glow_mat
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			g.custom_aabb = node.custom_aabb
			stage.add_child(g)

## The yellow crate, and your drones: made now, so that nothing stops the picture later.
func _make_things() -> void:
	var mat := Look.surface(Look.HULL, look, _real())
	if engine.crate != null:
		_crate = _mesh(Parts.crate(), mat)
	var id := engine.drone_id()
	if id in ["scout", "wasp", "gunner", "medic"]:
		_own[id] = _mesh(Parts.drone(id, Color(paint.col)), mat)
		_own[id].visible = false

func _make_street(part: int) -> void:
	var m := Look.Maker.new()
	m.coarse = quality == 0
	Build.street(m, engine.map, engine.zone, look, part, quality > 0)
	if not m.idx.is_empty():
		var n := _mesh(m.mesh(), _city, true)
		n.visibility_range_end = 170.0 if quality > 0 else 105.0

## Grass, stones, wires in the open land, one side at a time; and the gates of the city wall.
func _make_land(side: int) -> void:
	var m := Look.Maker.new()
	m.coarse = quality == 0
	Build.Town.land(m, engine.map, side, engine.zone, look, quality > 0)
	if side == 0 and engine.map.walled:
		Build.Town.gates(m, engine.map, look, quality > 0)
	if not m.idx.is_empty():
		_mesh(m.mesh(), _city, true)

func _dirt() -> Color:
	return Color(look.dirt[0]).lerp(Color(look.dirt[1]), 0.4)

## The Rustbloom where it has come back. A third of the patches at a time.
func _make_green(part: int) -> void:
	var list := Bloom.places(engine.map, green)
	var m := Look.Maker.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 + part
	for i in range(part, list.size(), 3):
		Bloom.patch(m, list[i], rng.randf_range(1.1, 2.1), rng.randi_range(3, 7) if quality > 0 else 3, rng.randf_range(0.7, 1.5), rng, _dirt(), quality > 0)
	if not m.idx.is_empty():
		_mesh(m.mesh(), _city)

func _make_goal() -> void:
	var m := Look.Maker.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	Bloom.patch(m, Vector3.ZERO, 3.0, 13 if quality > 0 else 8, 2.3, rng, _dirt(), quality > 0)
	_goal = _mesh(m.mesh(), _city)
	_goal.position.y = -50.0

func _make_rim(k: int) -> void:
	var m := Look.Maker.new()
	m.coarse = quality == 0
	Build.rim(m, k * 2, look, engine.seed_used)
	Build.rim(m, k * 2 + 1, look, engine.seed_used)
	_mesh(m.mesh(), _city)

func _make_far() -> void:
	var m := Look.Maker.new()
	Build.far(m, engine.zone, look, engine.seed_used, [64, 96, 130][quality])
	_mesh(m.mesh(), _city)
	var g := Look.Maker.new()                          # the giant stands clear of the haze
	Build.landmark(g, engine.zone, look)
	var mat := _city.duplicate() as ShaderMaterial
	mat.set_shader_parameter("fog_k", float(look.fog[1]) * (0.40 if engine.zone != 3 else 0.30))
	_big[mat] = mat.get_shader_parameter("fog_k")
	_mesh(g.mesh(), mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _make_cars() -> void:
	var mat := Look.surface(Look.HULL, look, _real(), {"burnt": 0.35, "power": 0.0})
	var kinds := [Build.car(0, look), Build.car(1, look), Build.car(2, look)]
	for c in engine.map.cars:
		var n := _mesh(kinds[c.k], mat, true)
		n.position = c.p
		n.rotation.y = c.yaw
		n.visibility_range_end = 120.0 if quality > 0 else 90.0
		if c.flat:
			n.scale.y = 0.24
		cars[c] = n

## Stones and grass round your feet, fires, smoke on the horizon, birds.
var _near: Array[MultiMeshInstance3D] = []
func _make_life() -> void:
	_near = Life.litter(look, engine.zone, quality, _real(), _plan.get_texture(), engine.map.canal)
	for n in _near:
		stage.add_child(n)
	stage.add_child(Life.life(look, engine.map, engine.zone, quality, engine.pos))

func _make_bits() -> void:
	var q := QuadMesh.new()
	var r: float = look.bits[3]
	q.size = Vector2(r, r) * 2.0
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = [130, 260, 520][quality]
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(randf(), randf(), randf(), randf()))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	_bits = Look.plain(Look.BITS, look, {})
	_bits.shader = Look.shader(Look.BITS)
	_bits.set_shader_parameter("col", Color(look.bits[0]))
	_bits.set_shader_parameter("strong", look.bits[1])
	_bits.set_shader_parameter("fall", look.bits[2])
	n.material_override = _bits
	n.custom_aabb = AABB(Vector3(-500, -500, -500), Vector3(1000, 1000, 1000))
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(n)

func _make_fx() -> void:
	fx = Fx.new()
	fx.cam = cam
	stage.add_child(fx)
	fx.setup(look, quality, _real())
	# a speck of every effect far below, so the first explosion does not stop the picture
	for k in [Fx.SMOKE, Fx.FIRE, Fx.STREAK, Fx.GLOW, Fx.RING, Fx.STAR]:
		fx.puff(k, Vector3(0, 1, 60), Vector3.ZERO, 0.05, 0.01, 0.01, Color(1, 1, 1, 0.1))

func _make_arms() -> void:
	arm_mat = Look.surface(Look.HULL, look, _real(), {"near_cam": 1.0})
	for i in 2:
		arm[i].mesh = Robot.arm_mesh(engine.arms[i].id, Color(paint.col), Color(paint.trim), bool(look.neon), 1.0 if i == 0 else -1.0)
		arm[i].material_override = arm_mat
		arm[i].scale = Vector3.ONE * 0.56

## A dead machine as big as a hill, on the horizon.
func _make_giant() -> void:
	var g := Robot.new()
	stage.add_child(g)
	g.setup("king" if engine.zone != 1 else "claw", look, _real())
	g.scale = Vector3.ONE * 36.0
	var a: float = look.sun[3] + 0.42
	g.position = Vector3(sin(a) * 420.0, -50.0, cos(a) * 420.0)
	g.rotation = Vector3(0.12, a + 0.5, -0.20)
	g.mat.set_shader_parameter("burnt", 0.4)
	g.mat.set_shader_parameter("power", 0.0)
	_big[g.mat] = g.mat.get_shader_parameter("fog_k")
	if g.j.has("arm_l"):
		g.j.arm_l.rotation.x = 1.9
		g.j.head.rotation = Vector3(-0.5, 0.3, 0.2)
	for k in g.j:
		(g.j[k] as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ================================================================ what happened

func _pop(o: Vector3, c: Color, strong: float) -> void:
	if nv > 0.5 and strong > 3.0:
		_blind = minf(1.0, _blind + strong * 0.06)
	if _lamp != null:
		_lamp.position = o
		_lamp.light_color = c
		_lamp.light_energy = strong
		_lamp_t = 1.0

func show_events(list: Array) -> void:
	var glow := Color("39ff88") if look.neon else Color("ffb45a")
	for ev in list:
		match str(ev.e):
			"shot":
				kick[ev.arm] = 1.0
				var c: Color = {"slug": Color("ffc070"), "rail": Color("8fe8ff"), "plasma": Color("9a7cff"), "missile": Color("ffb060"), "shell": Color("ffb060")}[ev.w.kind]
				fx.puff(Fx.STAR, ev.from, engine.vel, 0.06, 0.42, 0.62, c, 0.0, 0.0, 1.3)
				_pop(ev.from, c, 2.4)
				if ev.w.kind == "rail":
					shake = minf(1.0, shake + 0.35)
					fx.puff(Fx.GLOW, ev.to, Vector3.ZERO, 0.3, 1.8, 2.6, c, 0.0, 0.0, 1.6)
					fx.sparks(ev.to, 12, c, 14.0)
					for i in 16:
						var q: Vector3 = ev.from.lerp(ev.to, (i + randf()) / 16.0)
						fx.puff(Fx.GLOW, q, Vector3(randfn(0, 0.5), randfn(0, 0.5), randfn(0, 0.5)), randf_range(0.35, 0.7), 0.35, 0.1, c, 0.0, 1.0, 0.8)
					_rail = {"a": ev.from, "b": ev.to, "t": 0.22}
				elif ev.w.id == "scatter":
					shake = minf(1.0, shake + 0.22)
				elif ev.w.kind in ["missile", "shell"]:
					shake = minf(1.0, shake + 0.16)
					fx.smoke(ev.from, 2, 0.6, Color(0.5, 0.48, 0.45, 0.4), 0.6, 0.8)
				else:
					shake = minf(1.0, maxf(shake, 0.09))
			"flame":
				for i in (2 if quality > 0 else 1):
					fx.puff(Fx.FIRE, ev.from + ev.d * randf_range(0.0, 1.0), ev.d.rotated(Vector3.UP, randf_range(-0.12, 0.12)) * ev.reach * 2.1 + Vector3(0, randf_range(-1, 2), 0), 0.52, 0.30, ev.reach * 0.17, Color(1, 0.5, 0.1, 0), -4.0, 1.4, 0.85)
				_pop(ev.from + ev.d * 5.0, Color("ff8030"), 2.0)
			"beam":
				if ev.arm >= 0:
					kick[ev.arm] = 0.25
				var c := Color("ff5038") if not look.neon else glow
				_beams.append({"a": ev.from, "b": ev.to, "c": c})
				if randf() < 0.5:
					fx.sparks(ev.to, 2, Color("ffd090"), 9.0)
			"hit":
				if ev.d > 3.0:
					var c := Color("ffe0a0") if ev.crit else Color("ffb060")
					fx.sparks(ev.p, 4 if ev.d < 30.0 else 9, c, 10.0)
					if ev.crit or ev.d > 25.0:
						fx.puff(Fx.GLOW, ev.p, Vector3.ZERO, 0.12, 0.7, 1.1, c, 0.0, 0.0, 1.0)
			"spark":
				if ev.get("ground", false):
					fx.puff(Fx.SMOKE, ev.p, Vector3(0, 2.4, 0), 0.6, 0.25, 0.9, Color(Color(look.dirt[1]), 0.55), 1.0, 2.0)
				else:
					fx.sparks(ev.p, 3, Color("ffc880"), 7.0)
			"break":
				var r: Robot = robots.get(ev.r.id)
				if r != null:
					for n in r.loose(ev.part):
						fx.fling(n, (ev.p - ev.r.pos - Vector3(0, 1.5, 0)).normalized() * 7.0 + Vector3(0, 6.0, 0))
				fx.boom(ev.p, 1.7 * ev.r.size)
				fx.chips(ev.p, 5, Color(Data.ROBOTS[ev.r.kind].col), 0.5 * ev.r.size, 9.0)
			"kill":
				var s: float = ev.r.size
				fx.boom(ev.p, 3.4 * s)
				fx.chips(ev.p, 8 if s < 2.0 else 18, Color(Data.ROBOTS[ev.r.kind].col), 0.55 * s, 11.0 + s * 2.0)
				_pop(ev.p, Color("ff9040"), 7.0)
				var near := clampf(1.0 - ev.p.distance_to(engine.pos) / 45.0, 0.0, 1.0)
				shake = minf(1.4, shake + 0.7 * near + (0.6 if s > 2.0 else 0.0))
				var r: Robot = robots.get(ev.r.id)
				if r != null and s < 2.0 and randf() < 0.7:
					for part in ["head", "arm_l", "arm_r"]:
						if randf() < 0.5:
							for n in r.loose(part):
								fx.fling(n, Vector3(randfn(0, 5), randf_range(5, 11), randfn(0, 5)))
			"boom":
				var cold := Color(0, 0, 0, 0)
				if ev.get("kind", "") == "plasma":
					cold = Color("8a6cff") if not look.neon else glow
				fx.boom(ev.p, ev.r * 0.75, cold)
				_pop(ev.p, Color("ff9040"), 4.0)
				shake = minf(1.3, shake + 0.5 * clampf(1.0 - ev.p.distance_to(engine.pos) / 30.0, 0.0, 1.0) * ev.r * 0.25)
			"arrive":
				fx.dust(ev.p, 4.2 * ev.size, 9, Color(look.dirt[1]))
				fx.boom(ev.p + Vector3(0, 0.4, 0), 2.0 * ev.size)
				shake = minf(1.2, shake + 0.6 * clampf(1.0 - ev.p.distance_to(engine.pos) / 60.0, 0.0, 1.0) * ev.size)
			"wake":
				fx.dust(ev.p, 3.0, 8, Color(look.dirt[1]))
				fx.sparks(ev.p + Vector3(0, 0.8, 0), 14, Color("ffc880"), 8.0)
			"rumble":
				shake = minf(1.0, shake + 0.35)
			"erupt":
				fx.dust(ev.p, 5.5, 14, Color(look.dirt[1]))
				fx.chips(ev.p + Vector3(0, 0.6, 0), 16, Color(look.dirt[1]).darkened(0.35), 0.9, 13.0)
				shake = minf(1.3, shake + 0.9 * clampf(1.3 - ev.p.distance_to(engine.pos) / 40.0, 0.0, 1.0))
			"dive":
				fx.dust(ev.p, 4.0, 8, Color(look.dirt[1]))
			"leap":
				fx.dust(ev.p, 3.4, 8, Color(look.dirt[1]))
			"arc":
				var a: Vector3 = ev.from
				for i in 2:                                   # two crooked bolts, new ones every frame
					var was := a
					for k in 6:
						var q: Vector3 = a.lerp(ev.to, (k + 1) / 6.0) + (Vector3(randfn(0, 0.5), randfn(0, 0.5), randfn(0, 0.5)) if k < 5 else Vector3.ZERO)
						fx.streak(was, q, 0.07 if i == 0 else 0.035, Color("9ad4ff"), 2.4)
						was = q
				fx.glow(a, 1.6, Color("58b8ff"), 1.6)
				fx.glow(ev.to, 0.9, Color("58b8ff"), 0.9)
				if randf() < 0.3:
					fx.sparks(ev.to, 2, Color("b8e2ff"), 6.0)
			"brood":
				fx.smoke(ev.p, 4, 0.8, Color(0.75, 0.6, 0.3, 0.5), 1.4, 1.2)
			"hurled":
				fx.dust(ev.r.pos, 2.6, 5, Color(look.dirt[1]))
			"taken":
				var n = cars.get(ev.c)
				if n != null:
					n.visible = false
				fx.dust(ev.c.p, 3.0, 6, Color(look.dirt[1]))
			"crash":
				fx.boom(ev.p + Vector3(0, 1.5, 0), 1.6)
			"stomp":
				fx.dust(ev.p, 6.0 * ev.size * 0.6, 12, Color(look.dirt[1]))
				shake = minf(1.3, shake + 0.8)
			"step":
				land_dip = maxf(land_dip, 0.20 * ev.v)
				shake = maxf(shake, 0.06 * ev.v)
			"land":
				land_dip = clampf(ev.v * 0.05, 0.3, 0.8)
				shake = minf(1.0, shake + 0.3)
				fx.dust(engine.pos, 3.4, 8, Color(look.dirt[1]))
			"jump":
				fx.dust(engine.pos, 2.6, 6, Color(look.dirt[1]))
			"dash":
				fov_push = 1.0
				fx.dust(engine.pos, 2.4, 4, Color(look.dirt[1]))
			"ram":
				shake = minf(1.3, shake + 0.7)
				fx.sparks(ev.p, 16, Color("ffd090"), 13.0)
			"hurt":
				shake = minf(1.2, shake + clampf(ev.d * 0.035, 0.05, 0.6))
			"robot_shot":
				var r: Robot = robots.get(ev.r.id)
				if r != null:
					r.kick = 1.0
				fx.puff(Fx.STAR, ev.p, Vector3.ZERO, 0.07, 0.6 * ev.r.size, 0.9 * ev.r.size, Color("ff7a4a") if not look.neon else glow, 0.0, 0.0, 1.2)
			"robot_missile":
				fx.smoke(ev.p, 2, 0.7, Color(0.45, 0.42, 0.4, 0.5), 0.8, 0.8)
			"lance":
				_lances.append({"a": ev.from, "b": ev.to, "t": 0.30})
				fx.sparks(ev.to, 10, Color("ff8060"), 12.0)
				_pop(ev.from, Color("ff4030"), 4.0)
			"point":
				if ev.get("bloom", false):                    # gathered: petals all round you
					for i in 26 if quality > 0 else 14:
						var a := randf() * TAU
						var c := Bloom.PINK.lerp(Bloom.PALE, randf())
						fx.puff(Fx.GLOW, ev.p + Vector3(cos(a), randf_range(0.3, 2.4), sin(a)) * randf_range(0.5, 2.5), Vector3(cos(a) * 2.6, randf_range(2.0, 5.5), sin(a) * 2.6), randf_range(1.0, 2.2), 0.24, 0.10, c, 1.6, 0.8, 1.2)
					fx.puff(Fx.GLOW, ev.p + Vector3(0, 2, 0), Vector3.ZERO, 0.6, 2.0, 6.0, Bloom.PINK, 0.0, 0.0, 0.5)
					continue
				fx.sparks(ev.p + Vector3(0, 2, 0), 24, Color("ffe08a"), 14.0)
				fx.puff(Fx.GLOW, ev.p + Vector3(0, 3, 0), Vector3.ZERO, 0.5, 3.0, 9.0, Color("ffd24a"), 0.0, 0.0, 1.4)
			"wind", "respawn":
				shake = minf(1.2, shake + 0.5)
				for i in 14:
					fx.puff(Fx.GLOW, engine.eye() + engine.forward() * 2.6 + Vector3(randfn(0, 1.3), randfn(-0.8, 0.8), randfn(0, 1.3)), Vector3(0, 2.4, 0), 0.7, 0.25, 0.05, Color("8fe8ff"), 0.0, 0.0, 0.9)
			"downed":
				fx.boom(engine.pos + engine.forward() * 4.0 + Vector3(0, 2, 0), 3.0)
				shake = 1.4
			"crush":
				var n = cars.get(ev.c)
				if n != null:
					n.scale.y = 0.24
				fx.sparks(ev.c.p + Vector3(0, 0.8, 0), 10, Color("ffc880"), 8.0)
				fx.chips(ev.c.p + Vector3(0, 0.8, 0), 4, Color("6c5a4c"), 0.4, 6.0)
				shake = minf(1.0, shake + 0.2)
			"splash":
				shake = minf(1.0, shake + 0.25)
				for i in 10:
					fx.puff(Fx.SMOKE, Vector3(ev.p.x + randfn(0, 1.2), -0.6, ev.p.z + randfn(0, 1.2)), Vector3(randfn(0, 1.5), randf_range(3, 7), randfn(0, 1.5)), 0.8, 0.4, 1.4, Color(0.75, 0.82, 0.86, 0.6) if not ev.hot else Color(1.0, 0.4, 0.1, 0.8), 9.0)
			"crack":
				var b: Dictionary = engine.map.boxes[ev.b]
				var o: Vector3 = (b.a + b.b) * 0.5
				for i in 5:
					fx.dust(Vector3(randf_range(b.a.x, b.b.x), randf_range(1.0, minf(b.b.y, 14.0)), b.b.z if engine.pos.z > o.z else b.a.z), 1.8, 2, Color(look.dirt[1]))
				fx.chips(Vector3(o.x, minf(o.y, 6.0), o.z), 6, Color(look.wall[0]), 0.5, 9.0)
			"fall":
				_let_fall(ev)
			"fell":
				_has_fallen(ev)
			"timber":
				_post_falls.append([ev.i, 0.0, ev.d])
			"log":
				fx.dust(ev.p, 2.6, 5, Color(look.dirt[1]))
				_plan_old = true
			"dome":
				if _domes.has(ev.r.id):
					_domes[ev.r.id].set_meta("hit", 1.0)
				if ev.d > 3.0:
					fx.puff(Fx.GLOW, ev.p, Vector3.ZERO, 0.25, 0.5, 1.8, Color("63d8ff"), 0.0, 0.0, 1.2)
			"dome_down":
				for i in 16:
					fx.sparks(ev.p + Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)).normalized() * E.DOME_R, 2, Color("63d8ff"), 5.0)
			"mend":
				if randf() < 0.5:
					fx.streak(ev.from, ev.to, 0.09 + randf() * 0.05, Color("50ff90"), 1.0)
					if randf() < 0.3:
						fx.sparks(ev.to, 1, Color("90ffb0"), 4.0)
			"squash":
				shake = minf(1.3, shake + 0.3)
			"drone":
				fx.puff(Fx.GLOW, ev.p, Vector3.ZERO, 0.3, 0.4, 1.6, Color("63e8ff"), 0.0, 0.0, 1.0)
			"wing":
				fx.puff(Fx.STAR, ev.p, engine.vel, 0.05, 0.16, 0.24, Color("ffd060"), 0.0, 0.0, 1.2)
			"sting":
				shake = minf(1.3, shake + 0.5)
			"crate":
				for i in 30:
					var a := randf() * TAU
					fx.puff(Fx.GLOW, engine.pos + Vector3(cos(a) * 1.6, randf_range(0.5, 3.0), sin(a) * 1.6), Vector3(cos(a) * 2.0, randf_range(2, 6), sin(a) * 2.0), 1.1, 0.24, 0.05, Color("ffd24a"), 1.0, 0.5, 1.4)
			"loaded":
				for i in 8:
					fx.puff(Fx.GLOW, engine.eye() + engine.forward() * 2.6 + Vector3(randfn(0, 1.2), randfn(-0.8, 0.8), randfn(0, 1.2)), Vector3(0, 1.8, 0), 0.6, 0.20, 0.05, Color("ffc83a"), 0.0, 0.0, 0.8)
			"fixed":
				for i in 8:
					fx.puff(Fx.GLOW, engine.eye() + engine.forward() * 2.6 + Vector3(randfn(0, 1.2), randfn(-0.8, 0.8), randfn(0, 1.2)), Vector3(0, 1.8, 0), 0.6, 0.20, 0.05, Color("50ff90"), 0.0, 0.0, 0.8)

# ================================================================ what falls down

## The house leaves its big mesh and becomes a thing of its own that tips over.
func _let_fall(ev: Dictionary) -> void:
	var b: Dictionary = engine.map.boxes[ev.b]
	if _spans.has(ev.b):                               # its corners all go to one point: nothing is drawn any more
		var sp: Array = _spans[ev.b]
		var none := PackedByteArray()
		none.resize(int(sp[2]) * 12)
		(sp[0] as ArrayMesh).surface_update_vertex_region(0, int(sp[1]) * 12, none)
		_spans.erase(ev.b)
	elif _made.has(ev.b):
		_made[ev.b].queue_free()
		_made.erase(ev.b)
	var m := Look.Maker.new()
	Build.dress(m, b, look, quality > 1)
	if m.idx.is_empty():
		return
	var o: Vector3 = (b.a + b.b) * 0.5
	var foot := Vector3(o.x, b.a.y, o.z) + Vector3(ev.d.x * (b.b.x - b.a.x), 0, ev.d.z * (b.b.z - b.a.z)) * 0.5
	var piv := Node3D.new()
	stage.add_child(piv)
	piv.position = foot
	var n := MeshInstance3D.new()
	n.mesh = m.mesh()
	n.material_override = _city
	n.position = -foot
	piv.add_child(n)
	_falls.append({"n": piv, "d": ev.d, "t": 0.0, "secs": float(ev.secs), "tip": not (ev.heap as Dictionary).is_empty(), "b": b})
	fx.dust(Vector3(o.x, b.a.y, o.z), 5.0, 8, Color(look.dirt[1]))

func _has_fallen(ev: Dictionary) -> void:
	for f in _falls.duplicate():
		if is_same(f.b, engine.map.boxes[ev.b]):
			f.n.queue_free()
			_falls.erase(f)
	for i in ev.made:
		var m := Look.Maker.new()
		Build.dress(m, engine.map.boxes[i], look, quality > 0)
		_made[i] = _mesh(m.mesh(), _city, true)
	var near := clampf(1.0 - ev.p.distance_to(engine.pos) / 90.0, 0.0, 1.0)
	shake = minf(1.5, shake + 1.1 * near * clampf(ev.high / 16.0, 0.3, 1.0))
	var c := Color(look.dirt[1]).lerp(Color(look.wall[0]), 0.4)
	var n: int = [5, 9, 14][quality]
	if ev.high > 8.0 and not ev.made.is_empty():
		var b: Dictionary = engine.map.boxes[ev.made[-1]]
		for i in n:                                        # a wall of dust where it lies
			var p := Vector3(randf_range(b.a.x, b.b.x), 1.0, randf_range(b.a.z, b.b.z))
			fx.puff(Fx.SMOKE, p, Vector3(randfn(0, 3.0), randf_range(1.0, 3.5), randfn(0, 3.0)), randf_range(2.4, 4.2), 2.2, randf_range(5.0, 8.0), Color(c, 0.75), -0.1, 1.2)
		fx.chips(Vector3((b.a.x + b.b.x) * 0.5, 2.0, (b.a.z + b.b.z) * 0.5), 12, c.darkened(0.2), 0.9, 10.0)
	else:
		fx.dust(ev.p, 4.5, 8, c)
		fx.chips(ev.p + Vector3(0, 1.5, 0), 7, c.darkened(0.2), 0.7, 8.0)
	_plan_old = true

func _falling(dt: float) -> void:
	for f in _falls:
		f.t += dt
		var k: float = clampf(f.t / f.secs, 0.0, 1.0)
		if f.tip:
			f.n.basis = Basis((f.d as Vector3).cross(Vector3.UP) * -1.0, pow(k, 2.4) * 1.50)
		else:
			f.n.position.y += -dt * (2.0 + 16.0 * k)
			f.n.basis = Basis((f.d as Vector3).cross(Vector3.UP) * -1.0, k * 0.22)
		if randf() < dt * 26.0:
			var b: Dictionary = f.b
			fx.puff(Fx.SMOKE, Vector3(randf_range(b.a.x, b.b.x), b.a.y + randf_range(0.0, 2.0), randf_range(b.a.z, b.b.z)), Vector3(randfn(0, 2), 2.0, randfn(0, 2)), 1.8, 1.4, 4.4, Color(Color(look.dirt[1]), 0.6), 0.0, 1.0)
	for q in _post_falls.duplicate():
		q[1] += dt / 0.75
		var p: Dictionary = engine.map.posts[q[0]]
		p["d"] = q[2]
		if _glow.has(_post_in[q[0]]):
			(_glow[_post_in[q[0]]] as MultiMesh).set_instance_transform(_post_no[q[0]], _light_at(q[0]))
		(_posts[_post_in[q[0]]] as MultiMesh).set_instance_transform(_post_no[q[0]], _post_at(q[0], minf(1.0, q[1] * q[1])))
		if q[1] >= 1.0:
			_post_falls.erase(q)
	if _plan_old and _plan != null:                    # the ground gets its new shadows
		_plan_old = false
		_plan.get_child(0).queue_redraw()
		_plan.render_target_update_mode = SubViewport.UPDATE_ONCE

var _rail := {}
var _beams: Array = []
var _lances: Array = []

# ================================================================ every frame

func sync(dt: float) -> void:
	t += dt
	var e := engine
	shake = maxf(0.0, shake - dt * 1.9)
	fov_push = maxf(0.0, fov_push - dt * 3.4)
	land_dip = lerpf(land_dip, 0.0, minf(1.0, dt * 9.0))
	if not free_cam:
		_camera(dt)
	fx.begin()
	if _lamp != null:
		_lamp_t = maxf(0.0, _lamp_t - dt * 9.0)
		if _lamp_t <= 0.0:
			_lamp.light_energy = 0.0
	_bits.set_shader_parameter("eye", cam.global_position)
	for n in _near:
		(n.material_override as ShaderMaterial).set_shader_parameter("eye", cam.global_position)
	_falling(dt)
	_robots(dt)
	_flying(dt)
	_drones(dt)
	nv = move_toward(nv, 1.0 if (e.nv if e.wasp == null else e.night) else 0.0, dt * 5.0)   # the Wasp has its own eyes for the dark
	if _env != null:                                   # night vision makes the most of what light there is; fire blinds it
		_blind = maxf(0.0, _blind - dt * 1.6)
		if _glow_mat != null:
			_glow_mat.set_shader_parameter("strong", GLOW_K * lerpf(1.0, 0.09, nv))
		if nv != _sky_nv:                              # night vision would burn the aurora and the lightning white
			_sky_nv = nv
			_sky.set_shader_parameter("storm", _sky_light[0] * lerpf(1.0, 0.12, nv))
			_sky.set_shader_parameter("aurora", _sky_light[1] * lerpf(1.0, 0.10, nv))
		_env.tonemap_exposure = lerpf(1.0, 13.0 if e.night else 1.7, nv) * (1.0 + _blind * 1.5 * nv)
	_smoke_t -= dt
	if _smoke_t <= 0.0:
		_smoke_t = 0.42
		for q in _stacks:
			var s: Vector3 = q[0]
			if s.distance_to(e.pos) < 120.0 and not e.map.boxes[q[1]].gone:
				fx.puff(Fx.SMOKE, s, Vector3(1.4, 3.6, 0.3), 5.0, 2.0, 7.0, Color(0.06, 0.05, 0.05, 0.5), -0.1, 0.1)
	if e.jets:
		for s in [-1, 1]:
			fx.puff(Fx.FIRE, e.pos + e.right() * s * 0.7 + Vector3(0, 0.8, 0), Vector3(0, -9.0, 0) + e.vel * 0.6, 0.2, 0.35, 0.15, Color(0.4, 0.8, 1.0, 1.0), 0.0, 0.0, 0.8)
	fx.finish(dt)

var _blind := 0.0
var _sky_nv := 0.0

func _drones(dt: float) -> void:
	var e := engine
	if _crate != null:
		_crate.visible = e.crate != null
		if e.crate != null:
			_crate.position = e.crate.p
			_crate.rotation.y = 0.6
			var d: float = e.crate.p.distance_to(e.pos)
			fx.glow(e.crate.p + Vector3(0, 0.8, 0), 2.6, Color("ffd24a"), 0.35 + 0.15 * sin(t * 4.0))
			if d < 42.0 or e.scan_t > 0.0:
				fx.streak(e.crate.p, e.crate.p + Vector3(0, 16, 0), 0.22, Color("ffd24a"), 0.35)
	var id := e.drone_id()
	if _own.has(id):
		var n: Node3D = _own[id]
		match id:
			"gunner":
				n.visible = e.gunner_t > 0.0
				n.position = e.wing()
				n.rotation = Vector3(e.pitch * 0.6, e.yaw, sin(t * 2.0) * 0.08)
				if n.visible and e.gunner_t < 0.7:
					n.position.y += (0.7 - e.gunner_t) * 12.0
			"medic":
				n.visible = e.medic_t > 0.0
				var a := t * 1.3
				n.position = e.eye() + e.right() * sin(a) * 1.9 + Vector3(-sin(e.yaw), 0, -cos(e.yaw)) * (2.4 + 0.5 * cos(a)) + Vector3(0, 0.5 + 0.2 * sin(t * 2.7), 0)
				n.rotation.y = e.yaw + PI + sin(a) * 0.5
				if n.visible and randf() < dt * 22.0:
					fx.streak(n.position, e.eye() + e.right() * randfn(0, 0.8) + Vector3(0, -1.0, 0) + e.forward() * 1.2, 0.03, Color("50ff90"), 1.3)
			"scout":
				n.visible = false
	if e.decoy != null:
		if _decoy == null:
			_decoy = Robot.new()
			stage.add_child(_decoy)
			_decoy.setup_suit(e.kit.build, [e.arms[0].id, e.arms[1].id], look, false, Color("4ec8ff"), Color("a8f0ff"))
		_decoy.visible = true
		_decoy.follow({"pos": e.decoy.p, "yaw": e.decoy.yaw, "v": Vector3.ZERO, "hit_t": 9.0, "state": "walk", "hp": 1.0, "max": 1.0, "stun": 0.0, "act": "", "act_t": 0.0, "slow": 1.0, "sees": true, "boss": false, "hid": 0.35 + 0.25 * sin(t * 9.0)}, dt, Vector3.ZERO)
		_decoy.mat.set_shader_parameter("hurt", 0.25)
		fx.ring(e.decoy.p + Vector3(0, 0.2, 0), 2.0 + 0.3 * sin(t * 5.0), Color("4ec8ff"), 1.0)
		fx.streak(e.decoy.p, e.decoy.p + Vector3(0, 9, 0), 1.6, Color("4ec8ff"), 0.10)
	elif _decoy != null:
		_decoy.visible = false

func _camera(dt: float) -> void:
	var e := engine
	hands.visible = e.wasp == null and _over < 0.05
	if e.wasp != null:                                 # you are the drone
		var w: Dictionary = e.wasp
		var by := wrapf(w.yaw - _was_yaw, -PI, PI) / maxf(dt, 0.001)
		_was_yaw = w.yaw
		_lean = lerpf(_lean, clampf(by * 0.16, -0.7, 0.7), minf(1.0, dt * 7.0))
		cam.position = w.p + Vector3(randfn(0, 0.012), randfn(0, 0.012), 0)
		cam.rotation = Vector3(w.pitch, w.yaw, _lean)
		cam.fov = 88.0
		_was_pitch = e.pitch
		return
	var before := _over
	_over = clampf(_over + (dt if e.over_t > 0.55 else -dt) * 1.8, 0.0, 1.0)
	if _over != before:                                # from up there the haze would hide everything
		var thin: float = float(look.fog[1]) * (1.0 - 0.76 * _over)
		for m in [_ground, _city]:
			m.set_shader_parameter("fog_k", thin)
		for n in _near:
			n.visible = _over < 0.4
		for id in robots:
			robots[id].mat.set_shader_parameter("fog_k", thin)
	if _over > 0.0:                                    # up to the Eagle and down again
		var k := smoothstep(0.0, 1.0, _over)
		var from := e.eye()
		var up := Vector3(e.pos.x * 0.72, 140.0, e.pos.z * 0.72) + Vector3(sin(e.yaw), 0, cos(e.yaw)) * 26.0
		cam.position = from.lerp(up, k)
		cam.rotation = Vector3(lerpf(e.pitch, -1.36, k), e.yaw, 0)
		cam.fov = lerpf(FOV, 74.0, k)
		_was_yaw = e.yaw
		_was_pitch = e.pitch
		return
	var v := Vector2(e.vel.x, e.vel.z).length() / E.WALK if e.on_ground else 0.0
	bob = lerpf(bob, v, minf(1.0, dt * 6.0))
	var ph: float = e.stride * PI
	var side: float = sin(e.stride * TAU) * 0.0 + (cos(ph) * 0.05 * bob)
	var up := absf(sin(ph)) * 0.13 * bob - land_dip * 0.55
	var fallen := 0.0
	if e.hp <= 0.0:
		_down = minf(1.0, _down + dt * 0.8)
		fallen = _down * _down
	else:
		_down = 0.0
	var s := shake * shake
	var roll := (sin(t * 37.0) * 0.5 + sin(t * 23.0) * 0.5) * 0.045 * s
	var lean: Vector3 = e.vel.rotated(Vector3.UP, -e.yaw) / E.WALK
	cam.position = e.eye() + e.right() * side + Vector3(0, up - 2.6 * fallen, 0)
	cam.rotation = Vector3(e.pitch + sin(t * 41.0) * 0.028 * s - land_dip * 0.05 - fallen * 0.5, e.yaw + sin(t * 31.0) * 0.022 * s, roll - lean.x * 0.022 + fallen * 0.7)
	cam.fov = FOV + fov_push * 13.0 + (3.0 if e.jets else 0.0)
	var turn := Vector2(wrapf(e.yaw - _was_yaw, -PI, PI), e.pitch - _was_pitch) / maxf(dt, 0.001)
	_was_yaw = e.yaw
	_was_pitch = e.pitch
	_turn = _turn.lerp(turn.limit_length(5.0), minf(1.0, dt * 9.0))
	var ratio := cam.get_viewport().get_visible_rect().size.aspect() if cam.is_inside_tree() else 1.7
	var wide := clampf(ratio / 1.78, 0.55, 1.25)
	for i in 2:
		kick[i] = maxf(0.0, kick[i] - dt * (9.0 if e.arms[i].gap < 0.3 else 4.0))
		var k := -1.0 if i == 1 else 1.0
		var a: MeshInstance3D = arm[i]
		var off: float = 1.0 if e.melted else 0.0
		_low[i] = lerpf(_low[i], off, minf(1.0, dt * 5.0))
		a.position = Vector3(k * 0.60 * wide + _turn.x * 0.020, -0.43 + cos(ph * 2.0) * 0.010 * bob - _turn.y * 0.016 - land_dip * 0.10 - _low[i] * 0.16, -0.62 + kick[i] * 0.13 + fov_push * 0.10)
		a.rotation = Vector3(kick[i] * 0.05 + _turn.y * 0.02 - _low[i] * 0.35, k * 0.055 + _turn.x * 0.035, -_turn.x * 0.03 + k * 0.05 * lean.x)
	arm_mat.set_shader_parameter("hurt", clampf((e.heat - 55.0) / 45.0, 0.0, 1.0) * (0.10 + 0.05 * sin(t * 9.0)))

var _lean := 0.0
var _down := 0.0
var _low := [0.0, 0.0]

func _robots(dt: float) -> void:
	var e := engine
	var here := {}
	for r in e.robots:
		here[r.id] = true
		var n: Robot = robots.get(r.id)
		if n == null:
			n = Robot.new()
			stage.add_child(n)
			if r.has("seat"):                         # another pilot: your kind of suit, in their paint
				var c: Dictionary = pilot_paint.call(int(r.seat)) if pilot_paint.is_valid() else Data.PAINTS[0]
				n.setup_suit(r.get("build", Data.START_BUILD), r.get("arms", ["autocannon", "missiles"]), look, _real(), Color(c.col), Color(c.trim))
				n.size = r.size
				n.scale = Vector3.ONE * r.size
			else:
				n.setup(r.kind, look, _real())
				if r.cap:
					n.size = r.size
					n.scale = Vector3.ONE * r.size
					n.crown()
			robots[r.id] = n
			for part in r.parts:                    # loaded from a save: what was already gone
				if part != "core" and r.parts[part].hp <= 0.0:
					for x in n.loose(part):
						x.queue_free()
		var prey: Vector3 = e.eye()
		if r.has("seat"):                             # looks where that pilot looks
			prey = r.pos + Vector3(0, 2.8 * r.size, 0) + Vector3(-sin(r.yaw), tan(float(r.get("pitch", 0.0))), -cos(r.yaw)) * 40.0
			if r.state != "dead":
				if r.get("jets", false):
					for s in [-1, 1]:
						fx.puff(Fx.FIRE, r.pos + Vector3(cos(r.yaw), 0, -sin(r.yaw)) * s * 0.5 + Vector3(0, 0.8, 0), Vector3(0, -9.0, 0), 0.2, 0.35, 0.15, Color(0.4, 0.8, 1.0, 1.0), 0.0, 0.0, 0.8)
				if r.get("safe", false):
					fx.ring(Vector3(r.pos.x, r.pos.y + 0.2, r.pos.z), 2.2, Color("8fe8ff"), 0.9)
		n.follow(r, dt, prey if r.state != "dead" and r.team == 1 else Vector3.ZERO)
		var o: Vector3 = r.pos
		if r.state == "dead":
			if r.dead_t < 7.0 and randf() < dt * 5.0:
				fx.puff(Fx.SMOKE, e.middle(r) + Vector3(0, 0.3, 0), Vector3(0.5, 2.6, 0.2), 2.6, 0.8 * r.size, 2.6 * r.size, Color(0.07, 0.065, 0.06, 0.65), -0.3, 0.4)
			if r.dead_t < 4.0 and randf() < dt * 7.0:
				fx.puff(Fx.FIRE, e.middle(r) + Vector3(randfn(0, 0.4), 0, randfn(0, 0.4)) * r.size - Vector3(0, 0.8 * r.size, 0), Vector3(0, 2.4, 0), 0.6, 0.5 * r.size, 0.9 * r.size, Color(1, 0.5, 0.1, 0), -1.0, 1.0, 1.0)
			continue
		if r.state == "drop":
			fx.puff(Fx.FIRE, o + Vector3(randfn(0, 0.5), 0.3, randfn(0, 0.5)) * r.size, Vector3(0, 14, 0), 0.35, 0.9 * r.size, 0.3 * r.size, Color(1, 0.5, 0.1, 0), 0.0, 1.0, 1.0)
			fx.ring(Vector3(o.x, 0.15, o.z), (2.0 + o.y * 0.08) * r.size, Color("ff5030"), 0.8)
		if r.dome_max > 0.0:
			_dome(r, dt)
		if r.body == "worm":
			if r.deep > 0.3:                              # the street moves where it digs
				var at := r.pos * Vector3(1, 0, 1) as Vector3
				if randf() < dt * 14.0:
					fx.puff(Fx.SMOKE, at + Vector3(randfn(0, 0.9), 0.3, randfn(0, 0.9)), Vector3(randfn(0, 0.6), 1.8, randfn(0, 0.6)), 0.9, 0.5, 1.7, Color(Color(look.dirt[1]), 0.6), 0.6, 1.2)
				if r.act == "rise":
					fx.ring(r.aim + Vector3(0, 0.2, 0), 5.0 * (1.15 - 0.15 * sin(t * 16.0)), Color("ff3a20"), 1.6)
					if randf() < dt * 22.0:
						fx.chips(r.aim + Vector3(randfn(0, 1.2), 0.2, randfn(0, 1.2)), 1, Color(look.dirt[1]).darkened(0.3), 0.35, 5.0)
				continue
		elif r.act in ["crouch", "leap"]:                # a Leaper: here it comes down
			fx.ring(r.aim + Vector3(0, 0.2, 0), 4.6 * (0.8 + 0.2 * sin(t * 14.0)), Color("ff3a20"), 1.6)
		elif r.air and r.body == "biped":
			for s in [-1, 1]:
				var jet: Vector3 = r.pos + Vector3(s * 0.62, 2.15, 1.10).rotated(Vector3.UP, r.yaw) * r.size
				fx.streak(jet, jet - Vector3(0, 1.0 + randf() * 0.5, 0), 0.20, Color("ff9a3a") if not look.neon else Color("39ff88"), 1.4)
				if randf() < dt * 9.0:
					fx.puff(Fx.SMOKE, jet - Vector3(0, 1.2, 0), Vector3(0, -5.0, 0), 0.7, 0.2, 0.8, Color(0.5, 0.48, 0.46, 0.35))
		if r.kind == "hauler":
			for i in range(e.route_i + 1, mini(e.route_i + 7, e.route.size())):       # where it is going
				fx.ring(e.route[i] + Vector3(0, 0.15, 0), 1.0 + 0.25 * sin(t * 4.0 - i), Color("4ec8ff"), 1.0 - 0.13 * (i - e.route_i))
			fx.streak(o + Vector3(0, 4, 0), o + Vector3(0, 70, 0), 0.35, Color("4ec8ff"), 0.22)
		elif look.night and r.team == 1 and r.hid < 0.5 and r.body != "core":
			fx.glow(e.spot(r, "head") if not e.gone(r, "head") and r.parts.has("head") else e.middle(r), 1.0 * r.size, Color("ff3a24"), 0.5)
		if quality < 2 or r.air or r.act == "leap":
			var low := e.map.floor_at(o.x, o.z, o.y)
			fx.blob(Vector3(o.x, low + 0.06, o.z), 2.3 * r.size, clampf(0.75 - (o.y - low) * 0.012, 0.0, 0.75))
		var hurt: float = 1.0 - r.hp / r.max
		if hurt > 0.55 and randf() < dt * 6.0 * hurt:
			fx.puff(Fx.SMOKE, e.middle(r) + Vector3(0, 0.6 * r.size, 0), Vector3(0, 2.2, 0), 1.3, 0.35 * r.size, 1.1 * r.size, Color(0.08, 0.08, 0.08, 0.5))
		if r.burn > 0.0 and randf() < dt * 16.0:
			fx.puff(Fx.FIRE, e.middle(r) + Vector3(randfn(0, 0.5), randfn(0, 0.5), randfn(0, 0.5)) * r.size, Vector3(0, 3, 0), 0.4, 0.5, 0.8, Color(1, 0.5, 0.1, 0))
		for part in r.parts:                            # stumps spark
			if part != "core" and r.parts[part].hp <= 0.0 and randf() < dt * 1.6:
				fx.sparks(e.spot(r, part), 4, Color("9ad8ff"), 6.0)
		if r.kind == "core":
			fx.glow(o + Vector3(0, 2.3, 0), 5.0, Color("ff7a1c") if not look.neon else Color("39ff88"), 0.35 + 0.12 * sin(t * 3.0))
		elif r.kind == "beacon":
			fx.glow(o + Vector3(0, 7.7, 0), 4.0, Color("4ec8ff"), 0.3 + 0.8 * pow(maxf(0.0, sin(t * 2.2)), 4.0))
			fx.streak(o + Vector3(0, 8, 0), o + Vector3(0, 120, 0), 0.35, Color("4ec8ff"), 0.22)
	for id in robots.keys():
		if not here.has(id):
			robots[id].queue_free()
			robots.erase(id)
	for id in _domes.keys():
		if not here.has(id):
			_domes[id].queue_free()
			_domes.erase(id)

func _dome(r: Dictionary, dt: float) -> void:
	var n: MeshInstance3D = _domes.get(r.id)
	if n == null:
		var ball := SphereMesh.new()
		ball.radius = E.DOME_R
		ball.height = E.DOME_R * 2.0
		ball.radial_segments = 32
		ball.rings = 16
		var m := ShaderMaterial.new()
		m.shader = Look.shader(Look.DOME)
		n = _mesh(ball, m)
		n.set_meta("hit", 0.0)
		_domes[r.id] = n
	n.visible = r.dome > 0.0 and r.state == "walk"
	n.position = engine.middle(r)
	var hit: float = maxf(0.0, float(n.get_meta("hit")) - dt * 4.0)
	n.set_meta("hit", hit)
	n.material_override.set_shader_parameter("hit", hit)
	n.material_override.set_shader_parameter("full", r.dome / maxf(r.dome_max, 1.0))

## Cars and lumps of street in the air: a few nodes that are used again. what 0..2 = a car, 3 = a lump.
var _lumps: Array[MeshInstance3D] = []
var _lump_n := 0
var _lump_mesh: Array = []

func _carry(what: int, at: Vector3, turn: Vector3) -> void:
	if _lump_n >= 6:
		return
	if _lump_mesh.is_empty():
		_lump_mesh = [Build.car(0, look), Build.car(1, look), Build.car(2, look), Build.lump(look)]
	if _lumps.size() <= _lump_n:
		_lumps.append(_mesh(_lump_mesh[0], Look.surface(Look.HULL, look, _real(), {"burnt": 0.35, "power": 0.0}), true))
	var n := _lumps[_lump_n]
	n.mesh = _lump_mesh[clampi(what, 0, 3)]
	n.basis = Basis.from_euler(turn)
	n.position = at - n.basis * Vector3(0, 0.8 if what < 3 else 0.0, 0)
	_lump_n += 1

func _flying(dt: float) -> void:
	var e := engine
	var hot := Color("ff5a3a") if not look.neon else Color("ff3df0")
	var tick := int(t * 30.0) != int((t - dt) * 30.0)
	for s in e.shots:
		if s.get("wait", 0.0) > 0.0:
			continue
		var d: Vector3 = s.v.normalized()
		match str(s.kind):
			"slug":
				fx.streak(s.p - d * 4.2, s.p, 0.075, Color("ffb050") if not look.neon else Color("39ff88"), 1.6)
			"bolt":
				fx.streak(s.p - d * 2.6, s.p + d * 0.3, 0.17, hot, 1.7)
				fx.glow(s.p, 0.75, hot, 0.8)
			"plasma":
				fx.streak(s.p - d * 2.2, s.p, 0.30, Color("8a6cff"), 1.3)
				fx.glow(s.p, 1.0, Color("a890ff"), 1.8)
			"missile":
				fx.streak(s.p - d * 1.0, s.p, 0.13, Color("d8d0c0"), 1.2)
				fx.glow(s.p - d * 1.1, 0.8, Color("ff9a40") if s.team == 0 else hot, 1.5)
				if tick:
					fx.puff(Fx.SMOKE, s.p - d * 1.2, -d * 2.0, 0.8, 0.22, 0.75, Color(0.62, 0.58, 0.54, 0.42))
			"cannon":
				fx.streak(s.p - d * 4.0, s.p, 0.20, Color("ffb060"), 1.8)
				fx.glow(s.p, 1.2, hot, 1.4)
			"bomb", "lob":
				fx.glow(s.p, 0.9, hot, 1.3)
				fx.streak(s.p - d * 1.2, s.p, 0.16, Color("e8d8c0"), 1.0)
				if s.has("mark"):                              # where it will come down
					fx.ring(s.mark + Vector3(0, 0.25, 0), s.blast * (0.75 + 0.25 * sin(t * 12.0)), Color("ff3a20"), 1.7)
				if tick:
					fx.puff(Fx.SMOKE, s.p, Vector3.ZERO, 0.6, 0.2, 0.6, Color(0.4, 0.38, 0.36, 0.35))
			"rock":
				_carry(int(s.what), s.p, Vector3(t * 5.0, t * 2.3, t * 3.1))
				if s.has("mark"):
					fx.ring(s.mark + Vector3(0, 0.25, 0), s.blast * (0.75 + 0.25 * sin(t * 12.0)), Color("ff3a20"), 1.9)
				if tick:
					fx.puff(Fx.SMOKE, s.p, Vector3.ZERO, 0.8, 0.5, 1.2, Color(Color(look.dirt[1]), 0.4))
			"shell":
				fx.glow(s.p, 1.1, Color("ffb050"), 1.4)
				if tick:
					fx.puff(Fx.SMOKE, s.p, Vector3.ZERO, 0.7, 0.25, 0.7, Color(0.4, 0.38, 0.36, 0.4))
	for r in e.robots:                                   # what a Hurler holds over its head
		if r.act == "hurl" and r.holds >= 0 and r.act_t < 1.2:
			_carry(int(r.holds), r.pos + Vector3(0, lerpf(0.8, 5.9, smoothstep(1.2, 0.75, r.act_t)) * r.size, 0) + Vector3(-sin(r.yaw), 0, -cos(r.yaw)) * 1.4 * smoothstep(0.7, 1.2, r.act_t) * r.size, Vector3(0, r.yaw + PI * 0.5, 0.1 * sin(t * 9.0)))
	for i in _lumps.size():
		_lumps[i].visible = i < _lump_n
	_lump_n = 0
	for w in e.waves_out:
		fx.ring(Vector3(w.p.x, 0.22, w.p.z), w.r + 0.6, Color("ffa040") if not look.neon else hot, 2.2 * (1.0 - w.r / (w.far * 1.15)))
		if tick:
			for i in 5:
				var a := randf() * TAU
				fx.puff(Fx.SMOKE, w.p + Vector3(cos(a) * w.r, 0.4, sin(a) * w.r), Vector3(cos(a), 0.7, sin(a)) * 3.0, 0.6, 0.5, 1.6, Color(Color(look.dirt[1]), 0.5))
	if not _rail.is_empty():
		_rail.t -= dt
		var k: float = maxf(0.0, _rail.t / 0.22)
		fx.streak(_rail.a, _rail.b, 0.06 + 0.16 * k, Color("8fe8ff"), 2.4 * k)
		if _rail.t <= 0.0:
			_rail = {}
	for b in _beams:
		fx.streak(b.a, b.b, 0.13 + randf() * 0.03, b.c, 2.0)
		fx.glow(b.b, 0.9, b.c, 1.4)
		fx.glow(b.a, 0.5, b.c, 1.0)
	_beams.clear()
	if not e.over and e.point_i < e.points.size():        # the light of a run: a column you see over the roofs
		var o: Vector3 = e.points[e.point_i]
		var lit := Color("ffd24a") if not look.neon else Color("39ff88")
		var bloom: bool = e.spec.type == "go"
		if bloom:
			lit = Bloom.PINK
			_goal.position = Vector3(o.x, 0.0, o.z)
			if randf() < dt * 5.0:                             # pollen
				fx.puff(Fx.GLOW, o + Vector3(randfn(0, 1.4), randf_range(0.6, 2.0), randfn(0, 1.4)), Vector3(randfn(0, 0.3), 0.8, randfn(0, 0.3)), 2.4, 0.10, 0.04, Bloom.HEART, 0.0, 0.2, 1.2)
		elif _goal.position.y > -40.0:
			_goal.position.y = -50.0
		fx.streak(o, o + Vector3(0, 140, 0), 1.5 + 0.25 * sin(t * 3.0), lit, 0.30)
		fx.streak(o, o + Vector3(0, 140, 0), 0.45, lit, 0.8)
		fx.ring(Vector3(o.x, 0.2, o.z), 5.0 + 0.4 * sin(t * 3.0), lit, 1.2)
		fx.glow(o + Vector3(0, 2.0, 0), 5.0, lit, 0.12 if bloom else 0.5)
	elif _goal != null:
		_goal.position.y = -50.0
	for l in _lances.duplicate():
		l.t -= dt
		var k: float = maxf(0.0, l.t / 0.30)
		fx.streak(l.a, l.b, 0.12 + 0.45 * k, hot, 2.6 * k)
		if l.t <= 0.0:
			_lances.erase(l)
	for r in e.robots:
		if r.act == "lance" and r.state != "dead":
			var from: Vector3 = e.barrel(r)
			var sure: bool = r.act_t <= 0.32
			var to: Vector3 = from + (r.aim - from).normalized() * e.map.ray(from, (r.aim - from).normalized(), 200.0)
			fx.streak(from, to, 0.13 if sure else 0.05, Color("ff2a1c"), 1.8 if sure else 0.75)
			fx.glow(from, 0.5 + 1.1 * (1.0 - clampf(r.act_t / 1.5, 0.0, 1.0)), Color("ff5038"), 1.5)
	# repair packs
	while _packs.size() < e.drops.size():
		var m := Look.Maker.new()
		m.paint(Color("d8dcd8"), 0.0, 0.4).plate(Vector3.ZERO, Vector3(0.9, 0.7, 0.9), 0.1)
		m.paint(Color("30ff78"), 2.0)
		m.box(Vector3.ZERO, Vector3(0.94, 0.20, 0.94))
		_packs.append(_mesh(m.mesh(), arm_mat))
	while _ammo.size() < e.drops.size():
		_ammo.append(_mesh(Parts.ammo(), arm_mat))
	for i in _ammo.size():
		_ammo[i].visible = i < e.drops.size() and e.drops[i].get("k", "") == "ammo" and (e.drops[i].t > 5.0 or fmod(t, 0.4) < 0.25)
		if _ammo[i].visible:
			_ammo[i].position = e.drops[i].p + Vector3(0, 1.3 + sin(t * 2.0) * 0.2, 0)
			_ammo[i].rotation.y = t * 1.6
			fx.glow(_ammo[i].position, 1.9, Color("ffc83a"), 0.55)
	for i in _packs.size():
		if i < e.drops.size() and e.drops[i].get("k", "") == "ammo":
			_packs[i].visible = false
			continue
		_packs[i].visible = i < e.drops.size() and (e.drops[i].t > 5.0 or fmod(t, 0.4) < 0.25)
		if i < e.drops.size():
			_packs[i].position = e.drops[i].p + Vector3(0, 1.3 + sin(t * 2.0) * 0.2, 0)
			if e.drops[i].get("pad", false):              # a repair station
				fx.ring(Vector3(e.drops[i].p.x, 0.2, e.drops[i].p.z), 2.6, Color("30ff78"), 0.9)
				fx.streak(e.drops[i].p, e.drops[i].p + Vector3(0, 26, 0), 0.35, Color("30ff78"), 0.25)
			_packs[i].rotation.y = t * 1.6
			fx.glow(_packs[i].position, 1.9, Color("30ff78"), 0.55)

## The field from above, to choose your way in: the camera stands high behind the first gate, the haze lifts.
var _big := {}                   # what is as big as a hill, far out: its material -> its haze

func show_entries(on: bool) -> void:
	for m in _big:
		m.set_shader_parameter("fog_k", float(look.fog[1]) * 0.12 if on else _big[m])
	free_cam = on
	hands.visible = not on
	var thin: float = float(look.fog[1]) * (0.12 if on else 1.0)
	for m in [_ground, _city]:
		m.set_shader_parameter("fog_k", thin)
	if on:
		var ratio := cam.get_viewport().get_visible_rect().size.aspect() if cam.is_inside_tree() else 1.7
		cam.fov = 52.0 if ratio > 1.0 else 76.0
		var far := clampf(1.62 / ratio, 0.90, 1.7) if ratio > 1.0 else clampf(0.78 / ratio, 0.90, 1.6)      # a narrow screen: a wider lens and further away, but never out of the sky's dome (700 m)
		cam.look_at_from_position(Vector3(0, 262.0 * far, 78.0 + 235.0 * far), Vector3(0, 0, 78.0), Vector3.UP)

## Where a point of the field is on the screen (behind the camera: (-1, -1)).
var spot_k := Vector2.ONE        # dots of the 3D picture -> the canvas the visor is drawn on

func spot(p: Vector3) -> Vector2:
	if cam.is_position_behind(p):
		return Vector2(-1, -1)
	return cam.unproject_position(p) * spot_k
