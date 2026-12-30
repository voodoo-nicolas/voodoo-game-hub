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
const Bloom = preload("res://scripts/games/techwars/techwars_bloom.gd")

const FOV := 66.0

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
	look = Look.of(e.zone, skin)
	for c in stage.get_children():
		c.queue_free()
	robots.clear()
	cars.clear()
	_stacks.clear()
	_packs.clear()
	shake = 0.0
	_jobs = [_make_noise, _make_light, _make_sky, _make_plan, _make_ground]
	for k in 6:
		_jobs.append(_make_blocks.bind(k))
	for k in 4:
		_jobs.append(_make_street.bind(k))
	for k in 3:
		_jobs.append(_make_green.bind(k))
	_jobs.append(_make_goal)
	_jobs.append_array([_make_rim.bind(0), _make_rim.bind(1), _make_far, _make_cars, _make_bits, _make_fx, _make_arms])
	for k in ["skitter", "grunt", "drone", "lancer", "warden", "brute", "turret", "ace"]:
		_jobs.append(Robot.meshes.bind(k, bool(look.neon)))
	_jobs.append(_make_giant)
	_count = _jobs.size()

func build_step() -> bool:
	if _jobs.is_empty():
		return false
	(_jobs.pop_front() as Callable).call()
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

func _make_sky() -> void:
	var dome := SphereMesh.new()
	dome.radius = 700.0
	dome.height = 1400.0
	dome.radial_segments = 32
	dome.rings = 16
	var m := Look.plain(Look.SKY, look, {"high": Color(look.sky[0]), "middle": Color(look.sky[1]), "low": Color(look.sky[2]), "cloudy": look.cloud, "stars": 1.0 if look.neon or engine.zone == 4 else 0.0})
	m.render_priority = -100
	var s := _mesh(dome, m)
	s.name = "Sky"
	s.extra_cull_margin = 2000.0

func _make_plan() -> void:
	_plan = SubViewport.new()
	_plan.size = Vector2i.ONE * (1024 if quality > 0 else 768)
	_plan.disable_3d = true
	_plan.render_target_update_mode = SubViewport.UPDATE_ONCE
	var p := Build.Plan.new()
	p.map = engine.map
	p.sun = Look.sun_dir(look)
	p.size = Vector2(_plan.size)
	_plan.add_child(p)
	stage.add_child(_plan)

func _make_ground() -> void:
	var p := PlaneMesh.new()
	p.size = Vector2(1400, 1400)
	_ground = Look.surface(Look.GROUND, look, _real(), {"plan": _plan.get_texture(), "dirt_a": Color(look.dirt[0]), "dirt_b": Color(look.dirt[1]), "road_col": Color(look.road), "pool_col": Color(look.wet[0]), "pool": look.wet[1],
		"use_shade": 0.0 if _real() else 1.0, "neon": 1.0 if look.neon else 0.0})
	_mesh(p, _ground).name = "Ground"
	_city = Look.surface(Look.CITY, look, _real(), {"lamp": Color(look.glow), "dust": Color(look.dirt[1]), "snow": 1.0 if engine.zone == 3 and not look.neon else 0.0, "neon": 1.0 if look.neon else 0.0})

## The buildings, a slice of the field at a time (so what is behind you is not drawn).
func _make_blocks(part: int) -> void:
	var m := Look.Maker.new()
	for b in engine.map.boxes:
		var c: Vector3 = (b.a + b.b) * 0.5
		var k := clampi(int((c.x + 110.0) / 73.4), 0, 2) + (3 if c.z > 0.0 else 0)
		if k == part:
			Build.dress(m, b, look, quality > 0)
			if b.k == "stack":
				_stacks.append(Vector3(c.x, b.b.y, c.z))
	if not m.idx.is_empty():
		_mesh(m.mesh(), _city, true)

func _make_street(part: int) -> void:
	var m := Look.Maker.new()
	Build.street(m, engine.map, engine.zone, look, part, quality > 0)
	if not m.idx.is_empty():
		var n := _mesh(m.mesh(), _city, true)
		n.visibility_range_end = 170.0 if quality > 0 else 130.0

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
	Build.rim(m, k * 2, look, engine.seed_used)
	Build.rim(m, k * 2 + 1, look, engine.seed_used)
	_mesh(m.mesh(), _city)

func _make_far() -> void:
	var m := Look.Maker.new()
	Build.far(m, engine.zone, look, engine.seed_used, [54, 80, 110][quality])
	_mesh(m.mesh(), _city)

func _make_cars() -> void:
	var mat := Look.surface(Look.HULL, look, _real(), {"burnt": 0.35, "power": 0.0})
	var kinds := [Build.car(0, look), Build.car(1, look), Build.car(2, look)]
	for c in engine.map.cars:
		var n := _mesh(kinds[c.k], mat, true)
		n.position = c.p
		n.rotation.y = c.yaw
		n.visibility_range_end = 120.0
		if c.flat:
			n.scale.y = 0.24
		cars[c] = n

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
		arm[i].mesh = Robot.arm_mesh(engine.arms[i].id, Color(paint.col), Color(paint.trim), bool(look.neon))
		arm[i].material_override = arm_mat
		arm[i].scale = Vector3.ONE * 0.56

## A dead machine as big as a hill, on the horizon.
func _make_giant() -> void:
	var g := Robot.new()
	stage.add_child(g)
	g.setup("king" if engine.zone != 1 else "claw", look, _real())
	g.scale = Vector3.ONE * 26.0
	var a: float = look.sun[3] + 0.42
	g.position = Vector3(sin(a) * 300.0, -40.0, cos(a) * 300.0)
	g.rotation = Vector3(0.12, a + 0.5, -0.20)
	g.mat.set_shader_parameter("burnt", 0.4)
	g.mat.set_shader_parameter("power", 0.0)
	if g.j.has("arm_l"):
		g.j.arm_l.rotation.x = 1.9
		g.j.head.rotation = Vector3(-0.5, 0.3, 0.2)
	for k in g.j:
		(g.j[k] as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ================================================================ what happened

func _pop(o: Vector3, c: Color, strong: float) -> void:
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
			"fixed":
				for i in 8:
					fx.puff(Fx.GLOW, engine.eye() + engine.forward() * 2.6 + Vector3(randfn(0, 1.2), randfn(-0.8, 0.8), randfn(0, 1.2)), Vector3(0, 1.8, 0), 0.6, 0.20, 0.05, Color("50ff90"), 0.0, 0.0, 0.8)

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
	_robots(dt)
	_flying(dt)
	_smoke_t -= dt
	if _smoke_t <= 0.0:
		_smoke_t = 0.42
		for s in _stacks:
			if s.distance_to(e.pos) < 120.0:
				fx.puff(Fx.SMOKE, s, Vector3(1.4, 3.6, 0.3), 5.0, 2.0, 7.0, Color(0.06, 0.05, 0.05, 0.5), -0.1, 0.1)
	if e.jets:
		for s in [-1, 1]:
			fx.puff(Fx.FIRE, e.pos + e.right() * s * 0.7 + Vector3(0, 0.8, 0), Vector3(0, -9.0, 0) + e.vel * 0.6, 0.2, 0.35, 0.15, Color(0.4, 0.8, 1.0, 1.0), 0.0, 0.0, 0.8)
	fx.finish(dt)

func _camera(dt: float) -> void:
	var e := engine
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
				n.setup("hero", look, _real(), Color(c.col), Color(c.trim))
				n.size = r.size
				n.scale = Vector3.ONE * r.size
			else:
				n.setup(r.kind, look, _real())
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
		if quality < 2 or r.body == "drone":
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
			"shell":
				fx.glow(s.p, 1.1, Color("ffb050"), 1.4)
				if tick:
					fx.puff(Fx.SMOKE, s.p, Vector3.ZERO, 0.7, 0.25, 0.7, Color(0.4, 0.38, 0.36, 0.4))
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
	for i in _packs.size():
		_packs[i].visible = i < e.drops.size() and (e.drops[i].t > 5.0 or fmod(t, 0.4) < 0.25)
		if i < e.drops.size():
			_packs[i].position = e.drops[i].p + Vector3(0, 1.3 + sin(t * 2.0) * 0.2, 0)
			if e.drops[i].get("pad", false):              # a repair station
				fx.ring(Vector3(e.drops[i].p.x, 0.2, e.drops[i].p.z), 2.6, Color("30ff78"), 0.9)
				fx.streak(e.drops[i].p, e.drops[i].p + Vector3(0, 26, 0), 0.35, Color("30ff78"), 0.25)
			_packs[i].rotation.y = t * 1.6
			fx.glow(_packs[i].position, 1.9, Color("30ff78"), 0.55)

## Where a point of the field is on the screen (behind the camera: (-1, -1)).
var spot_k := Vector2.ONE        # dots of the 3D picture -> the canvas the visor is drawn on

func spot(p: Vector3) -> Vector2:
	if cam.is_position_behind(p):
		return Vector2(-1, -1)
	return cam.unproject_position(p) * spot_k
