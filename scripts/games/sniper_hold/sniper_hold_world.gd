extends Node3D

## The Hunt: the 3D view of a hunt. Everything stands where the rules (sniper_hold_engine.gd) and the land say it does;
## nothing here decides anything. build() lists its work, build_step() does one piece (so a bar can move), sync() follows
## the hunt, film_*() plays the see-through film after a hit.

const E = preload("res://scripts/games/sniper_hold/sniper_hold_engine.gd")
const Data = preload("res://scripts/games/sniper_hold/sniper_hold_data.gd")
const Land = preload("res://scripts/games/sniper_hold/sniper_hold_land.gd")
const Look = preload("res://scripts/games/sniper_hold/sniper_hold_look.gd")
const Plants = preload("res://scripts/games/sniper_hold/sniper_hold_plants.gd")
const Beast = preload("res://scripts/games/sniper_hold/sniper_hold_beast.gd")
const Rig = preload("res://scripts/games/sniper_hold/sniper_hold_rig.gd")
const Shade = preload("res://scripts/games/sniper_hold/sniper_hold_shade.gd")
const Hands = preload("res://scripts/games/sniper_hold/sniper_hold_hands.gd")
const Fx = preload("res://scripts/games/sniper_hold/sniper_hold_fx.gd")

const FOV := 52.0
const SPAN := 25                  # land squares a side of a piece (100 m)
const PARTS := 6
const TILE := 10.0                # grass comes in squares of this size
const REACH := [30.0, 42.0, 58.0] # how far the grass goes, by quality

var engine: E
var look: Dictionary
var skin := "classic"
var quality := 1
var cam := Camera3D.new()
var env: Environment
var sun: DirectionalLight3D
var stage := Node3D.new()         # what a new hunt throws away
var plants := Node3D.new()
var beasts: Dictionary = {}       # uid -> Beast
var blobs: Dictionary = {}
var hands: Hands                  # the rifle you hold, as a picture (null without a screen)
var gun_shown := false            # the game lays it over the view, moved by gun_off (screen heights) and turned by gun_turn
var gun_off := Vector2.ZERO
var gun_turn := 0.0
var gun_px := Vector2(1280, 720)
var shade: Shade                  # the shadows of the region, drawn while it loads
var hills: ImageTexture
var dark := Color.WHITE           # what the shade leaves of the light
var _casts: Array = []
var _masked: Array = []
var prints: MultiMeshInstance3D
var print_mat: ShaderMaterial
var sway_t := 0.0
var _gun_id := ""
var _jobs: Array = []
var _count := 0
var _tiles: Dictionary = {}
var _free: Array = []
var _tuft: ArrayMesh
var _frame := 0
var _under: Array = []           # the materials that know of the clouds
var _drift := Vector2.ZERO
var _warm := 0
var _recoil := 0.0
var _leaf_mat: ShaderMaterial
var _air: ShaderMaterial

# the film
var film := {}                    # {} = none, else what is being shown
var _room: MeshInstance3D
var fx: Fx                        # bullet, flash, dust
var studio := false              # the film has reached its dark room: little to draw, so the game may draw it finer

static func is_weak() -> bool:
	var gpu := RenderingServer.get_video_adapter_name()
	return "Intel" in gpu and ("UHD" in gpu or "HD Graphics" in gpu)

static func best_quality() -> int:
	if is_weak() or OS.has_feature("web"):
		return 0
	return 1 if OS.has_feature("mobile") or OS.has_feature("pc_low") else 2

## How finely the picture is drawn: weak chips get a third of a million dots, stretched to fit.
static func fine(px: Vector2, q: int) -> float:
	return clampf(sqrt([330000.0, 950000.0, 2600000.0][q] / maxf(px.x * px.y, 1.0)), 0.4, 1.0)

func _init() -> void:
	add_child(cam)
	cam.fov = FOV
	cam.near = 0.05
	cam.far = 4200.0
	add_child(stage)
	shade = Shade.new()
	add_child(shade)
	if DisplayServer.get_name() != "headless":
		hands = Hands.new()
		add_child(hands)

func build(e: E, p_skin: String, p_quality: int) -> void:
	engine = e
	skin = p_skin
	quality = p_quality
	look = Look.of(Data.REGIONS[e.region].land, skin, e.seed_used)
	var files := {Beast.DIR + "organs.res": true}
	for a in e.animals:
		files[Beast.DIR + a.id + ".res"] = true
	Look.hold(files.keys())
	dark = Look.shade_of(look)
	hills = Shade.hills_of(e.land)
	_casts.clear()
	_masked.clear()
	_leaf_mat = null
	_gun_id = ""
	_tuft = null
	film = {}
	for c in stage.get_children():
		c.queue_free()
	beasts.clear()
	blobs.clear()
	_tiles.clear()
	_free.clear()
	_under.clear()
	_drift = Vector2(engine.seed_used % 977, engine.seed_used % 613)
	_warm = 0
	studio = false
	plants = Node3D.new()
	stage.add_child(plants)
	_jobs = [_make_light, _make_sky, _make_far, _make_water]
	for k in PARTS:
		_jobs.append(_make_land.bind(k))
	_jobs.append(_make_rocks)
	for k in 4:
		_jobs.append(_make_trees.bind(k))
	_jobs.append(_make_bushes)
	_jobs.append(_make_prints)
	var ids := {}
	for a in e.animals:
		ids[a.id] = true
	for id in ids:
		_jobs.append(Beast.meshes.bind(id))
	for i in ceili(e.animals.size() / 6.0):
		_jobs.append(_make_beasts.bind(i * 6))
	_jobs.append(func(): gun_in_hand(engine.rifle.id))
	_jobs.append(_make_air)
	_jobs.append(_make_film)
	_jobs.append(func(): shade.start(hills, _casts, Look.sun_dir(look)))
	_count = _jobs.size()

## One piece of the work; false when all is done.
func build_step() -> bool:
	if _jobs.is_empty():
		return false
	(_jobs.pop_front() as Callable).call()
	return not _jobs.is_empty()

## After the last piece: true once the shadows are drawn too (that takes two or three frames; sync() calls it as well).
func ready_step() -> bool:
	if not shade.busy():
		return true
	if not shade.step():
		return false
	for m in _masked:
		m.set_shader_parameter("mask", shade.picture)
	_casts.clear()
	return true

## After ready_step(): draws everything a hunt can show once, one thing a frame, while the loading screen hides it. A shader
## that is met for the first time in the middle of a hunt stops the picture until the graphics chip has built it (the first
## hit used to stand still for over two seconds). True when all has been seen.
func warm_step() -> bool:
	_warm += 1
	var i := _warm - 1
	var glass: Array = [["ghost", Beast.GHOST], ["organ", Beast.ORGAN], ["lung", Beast.LUNG]]
	if i == 0:
		sync(0.01)                                # the land itself, from where the hunt begins
		return false
	i -= 1
	if i < glass.size():
		Beast.shader(glass[i][0], glass[i][1])
		return false
	i -= glass.size()
	if engine.animals.is_empty():
		return true
	var a: Dictionary = engine.animals[0]
	var b: Beast = beasts[a.uid]
	var p: Vector3 = a.pos + Vector3(0, a.rig.h * 0.6, 0)
	cam.position = p + Vector3(0.3, 0.4, 1.0).normalized() * (a.rig.long + 2.5)
	cam.look_at(p, Vector3.UP)
	cam.fov = 40.0
	b.transform = engine.placed(a)
	b.visible = true
	if i <= 1:                                    # the hide in the sun, then turned to glass in its dark room
		b.set_xray(float(i) * 0.5)
		_room.visible = i == 1
		_room.position = p
		_room.scale = Vector3.ONE * 30.0
		_room.material_override.set_shader_parameter("dark", 0.5)
		return false
	b.set_xray(0.0)
	_room.visible = false
	i -= 2
	if i < Fx.WARM:
		fx.warm(i, p.lerp(cam.position, 0.5), cam.position)
		return false
	fx.clear()
	cam.fov = FOV
	sync(0.01)
	return true

func progress() -> float:
	return 0.85 * (1.0 - _jobs.size() / float(maxi(_count, 1))) + 0.15 * minf(_warm / 12.0, 1.0)

func _mesh(m: Mesh, mat: Material, at: Transform3D = Transform3D.IDENTITY, shadow: bool = false, under: Node = null) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = m
	i.material_override = mat
	i.transform = at
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(under if under != null else stage).add_child(i)
	return i

# ------------------------------------------------ light, sky, land

func _make_light() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(look.fog[0])
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(look.amb[0])
	env.ambient_light_energy = look.amb[1]
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.7
	env.fog_enabled = true
	env.fog_light_color = Color(look.fog[0])
	env.fog_density = look.fog[1]
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.12 if quality > 1 and not look.neon else 0.0      # dear on a weak chip
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 0.98
	if quality > 0:
		env.glow_enabled = true
		env.glow_intensity = 0.6 if not look.neon else 1.0
		env.glow_bloom = 0.0 if not look.neon else 0.08
		env.glow_hdr_threshold = 1.0
	if quality > 1:
		env.ssao_enabled = true
		env.ssao_radius = 1.2
		env.ssao_intensity = 1.4
	cam.environment = env
	sun = DirectionalLight3D.new()
	sun.light_color = Color(look.sun[0])
	sun.light_energy = look.sun[1]
	sun.look_at_from_position(Look.sun_dir(look), Vector3.ZERO, Vector3.UP)
	sun.shadow_enabled = quality > 1
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 110.0
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.4
	stage.add_child(sun)
	var fill := DirectionalLight3D.new()            # the sky from the other side: no black backs
	fill.light_color = Color(look.amb[0])
	fill.light_energy = 0.24
	fill.light_specular = 0.0
	var d := Look.sun_dir(look)
	fill.look_at_from_position(Vector3(-d.x, 0.6, -d.z), Vector3.ZERO, Vector3.UP)
	stage.add_child(fill)

func _make_sky() -> void:
	var dome := SphereMesh.new()
	dome.radius = 3600.0
	dome.height = 7200.0
	dome.radial_segments = 32
	dome.rings = 16
	var m := Look.mat(Look.SKY, {"high": Color(look.sky[0]), "mid": Color(look.sky[1]), "low": Color(look.sky[2]), "haze": Color(look.fog[0]), "sun_col": Color(look.sun[0]),
		"sun_dir": Look.sun_dir(look), "cloudy": look.cloud, "turn": fmod(engine.region * 0.137 + engine.seed_used * 0.0717, 1.0), "stars": 1.0 if look.neon else 0.0, "clouds": Look.art("skies")})
	m.render_priority = 100            # drawn last, so only where nothing stands in front of it
	var s := _mesh(dome, m)
	s.name = "Sky"
	s.extra_cull_margin = 6000.0

## A ring of mountains behind the edge of the map.
func _make_far() -> void:
	var tall: float = look.far[0]
	var jag: float = look.far[4]
	var n := FastNoiseLite.new()
	n.seed = engine.region * 31 + 5
	n.frequency = 1.0
	n.fractal_octaves = 2
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	var ridge := FastNoiseLite.new()                       # sharp crests that break up into smaller ones
	ridge.seed = engine.region * 17 + 3
	ridge.frequency = 1.0
	ridge.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	ridge.fractal_octaves = 5
	ridge.fractal_gain = 0.40 + 0.10 * minf(jag, 1.4)
	ridge.domain_warp_enabled = false
	var rows := 18
	var cols := 264
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	for j in rows:
		var u := j / float(rows - 1)
		var r := lerpf(700.0, 2350.0, u)
		for i in cols + 1:
			var a := TAU * (i % cols) / cols
			var c := Vector3(sin(a), 0, cos(a))
			var q := c * r * 0.00115
			var h := n.get_noise_3d(q.x, q.z, 3.0) * 0.5 + 0.5
			if engine.land.name == "outback":                # flat-topped mesas
				h = smoothstep(0.50, 0.57, h) * 0.75 + 0.06
			elif engine.land.name == "savanna":              # one lone snowy mountain
				var off := absf(wrapf(a - 2.2, -PI, PI))
				h = maxf(h * 0.24, smoothstep(0.42, 0.05, off) * (0.92 + 0.05 * ridge.get_noise_3d(q.x * 1.6, q.z * 1.6, 1.0)))
			else:
				var k := ridge.get_noise_3d(q.x * 1.45, q.z * 1.45, 1.0) * 0.5 + 0.5
				h = lerpf(h, h * 0.36 + k * 0.80, minf(jag, 1.0) * 0.85 + 0.10)
			h = pow(clampf(h, 0.0, 1.08), 1.45)
			var y := tall * h * smoothstep(0.0, 0.60, u) * (1.0 - 0.35 * smoothstep(0.85, 1.0, u)) * (r / 1500.0) - 12.0 * (1.0 - u)
			v.append(c * r + Vector3(0, y, 0))
	for j in rows - 1:
		for i in cols:
			var k := j * (cols + 1) + i
			idx.append_array([k, k + 1, k + cols + 1, k + 1, k + cols + 2, k + cols + 1])
	var nn := PackedVector3Array()
	nn.resize(v.size())
	for t in range(0, idx.size(), 3):
		var f := (v[idx[t + 1]] - v[idx[t]]).cross(v[idx[t + 2]] - v[idx[t]])
		if f.y < 0.0:
			f = -f
		for e in 3:
			nn[idx[t + e]] += f
	for j in rows:                                          # the ring closes: one normal for its two ends
		var k := j * (cols + 1)
		nn[k] += nn[k + cols]
		nn[k + cols] = nn[k]
	for i in nn.size():
		nn[i] = nn[i].normalized()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var g := Color(look.g[0]).lerp(Color(look.trees[0][2]), 0.6)
	var hm := Look.mat(Look.HILL, {"detail": Look.art("grain"), "lit": Color(look.far[1]), "shade": Color(look.far[2]), "haze": Color(look.fog[0]).lerp(Color(look.sky[2]), 0.4),
		"wood": g, "snow_from": look.far[3], "tall": tall, "light": Look.sun_dir(look), "turf": Look.art("turf"), "bands": 1.0 if engine.land.name == "outback" else 0.0})
	hm.render_priority = 90
	_mesh(m, hm).name = "Far"

## A material that knows the shade of the region.
func _shaded(code: String, params: Dictionary) -> ShaderMaterial:
	var m := Look.mat(code, params)
	_masked.append(m)
	return m

func _cloudy(m: ShaderMaterial) -> void:
	_under.append(m)
	m.set_shader_parameter("cloudy", 0.0 if look.neon else 0.30 + 0.45 * float(look.cloud))
	m.set_shader_parameter("drift", _drift)

## The clouds move on.
func _blow(dt: float) -> void:
	_drift -= (engine.wind * 1.6 + engine.wind.normalized() * 2.0) * dt
	for m in _under:
		m.set_shader_parameter("drift", _drift)

## How much of a cloud lies over (x, z): the same sum as cloud() in Look.CLOUD.
func cloud(x: float, z: float) -> float:
	if look.neon:
		return 0.0
	var p := Vector2(x, z) + _drift
	var q := p * 0.021 + 1.2 * Vector2(sin(p.y * 0.0137 + 1.7), sin(p.x * 0.0117))
	return smoothstep(0.25, 1.25, sin(q.x) + sin(q.y * 1.13 + 0.6) + 0.5 * sin(q.x * 1.9 + q.y * 1.3)) * (0.30 + 0.45 * float(look.cloud))

func _make_water() -> void:
	var p := PlaneMesh.new()
	p.size = Vector2(Land.HALF * 2.0, Land.HALF * 2.0)
	var stand := Color(look.trees[0][2]).lerp(Color(look.g[0]), 0.4).darkened(0.45).lerp(Color(look.fog[0]), 0.22)
	_mesh(p, _shaded(Look.WATER, {"hills": hills, "bed": Color(look.dirt), "bank": stand, "wood": engine.land.lay.wood * 1.6,"detail": Look.art("grain"), "deep": Color(look.water[0]), "shallow": Color(look.water[1]), "sky_col": Color(look.sky[1]), "sky_low": Color(look.sky[2]),
		"sun_col": Color(look.sun[0]), "sun_dir": Look.sun_dir(look)})).name = "Water"

func _make_land(row: int) -> void:
	var l := engine.land
	var N := Land.N
	for col in PARTS:
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var c := PackedColorArray()
		var idx := PackedInt32Array()
		for j in SPAN + 1:
			for i in SPAN + 1:
				var a := col * SPAN + i
				var b := row * SPAN + j
				var k := b * N + a
				var x := a * Land.CELL - Land.HALF
				var z := b * Land.CELL - Land.HALF
				v.append(Vector3(x, l.h[k], z))
				var hx := l.h[b * N + maxi(a - 1, 0)] - l.h[b * N + mini(a + 1, N - 1)]
				var hz := l.h[maxi(b - 1, 0) * N + a] - l.h[mini(b + 1, N - 1) * N + a]
				n.append(Vector3(hx, Land.CELL * 2.0, hz).normalized())
				c.append(Color(l.wood[k], smoothstep(4.0, 0.5, l.shore[k]), 0))
		for j in SPAN:
			for i in SPAN:
				var k := j * (SPAN + 1) + i
				idx.append_array([k, k + 1, k + SPAN + 1, k + 1, k + SPAN + 2, k + SPAN + 1])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		if not stage.has_meta("ground"):
			stage.set_meta("ground", null)
		if row == 0 and col == 0:
			stage.set_meta("ground", _shaded(Look.GROUND.replace("render_mode ", "render_mode vertex_lighting, ") if quality < 2 else Look.GROUND, {"turf": Look.art("turf"), "shade": dark, "mask_from": 100.0 if quality > 1 else 0.0,"detail": Look.art("grain"), "g1": Color(look.g[0]), "g2": Color(look.g[1]), "leaf_floor": Color(look.floor), "dirt": Color(look.dirt),
				"rock1": Color(look.rock[0]), "rock2": Color(look.rock[1]), "snow_from": look.snow_from, "glow": 1.0 if look.neon else 0.0}))
			_cloudy(stage.get_meta("ground"))
		_mesh(m, stage.get_meta("ground"))

# ------------------------------------------------ what grows

func _plant(q: Array, seed_: int, full: float) -> ArrayMesh:
	match q[0]:
		"fir":
			return Plants.fir(seed_, q[1], q[4], Color(q[2]), Color(q[3]), full)
		"palm":
			return Plants.palm(seed_, q[1], Color(q[2]), Color(q[3]), full)
		"giant":
			return Plants.giant(seed_, q[1], Color(q[2]), Color(q[3]), full)
		"acacia":
			return Plants.acacia(seed_, q[1], Color(q[2]), Color(q[3]), full)
		"tree":
			return Plants.tree(seed_, q[1], Color(q[2]), Color(q[3]), full, q[1] > 8.5)
		"fern":
			return Plants.fern(seed_, q[1], Color(q[2]), full)
		"broad":
			return Plants.broad(seed_, q[1], Color(q[2]), full)
		"grass":
			return Plants.grass(seed_, q[1], 1.1, int(9 * full) + 2, Color(q[2]), Color(q[2]).darkened(0.45))
	return Plants.bush(seed_, q[1], Color(q[2]), full)

func leaf_mat() -> ShaderMaterial:
	if _leaf_mat == null:
		_leaf_mat = Plants.material(quality < 2)
		_leaf_mat.set_shader_parameter("shade", dark)
		_leaf_mat.set_shader_parameter("sun_dir", Look.sun_dir(look))
		_leaf_mat.set_shader_parameter("snow", 0.92 if engine.land.name == "taiga" and not look.neon else 0.0)
		_masked.append(_leaf_mat)
		_cloudy(_leaf_mat)
	return _leaf_mat

## Many of one thing, cut into squares of the map so that what is behind you is not drawn. near / far = from .. to metres.
func _many(list: Array, near_mesh: Mesh, far_mesh: Mesh, turn_at: float, end: float, mat: Material, shadow: bool, sink: float = 0.0) -> void:
	var cut := {}
	for t in list:
		var k := Vector2i(int(floor(t.p.x / 75.0)), int(floor(t.p.z / 75.0)))
		if not cut.has(k):
			cut[k] = []
		cut[k].append(t)
	for k in cut:
		var mid := Vector3((k.x + 0.5) * 75.0, 0, (k.y + 0.5) * 75.0)
		mid.y = engine.land.height(mid.x, mid.z)
		for lev in 2:
			var mesh := near_mesh if lev == 0 else far_mesh
			if mesh == null:
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = cut[k].size()
			for i in cut[k].size():
				var t: Dictionary = cut[k][i]
				mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, t.a).scaled(Vector3.ONE * t.s), t.p - mid - Vector3(0, sink * t.s, 0)))
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = mat
			mi.position = mid
			if lev == 0 and shadow:
				_casts.append([mm, Transform3D(Basis.IDENTITY, mid), mat == _leaf_mat])
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow and quality > 1 and lev == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if lev == 0:
				mi.visibility_range_end = turn_at + 38.0 if far_mesh != null else end + 38.0
			else:
				mi.visibility_range_begin = turn_at + 38.0
				mi.visibility_range_end = end + 38.0
			plants.add_child(mi)

func _make_trees(kind: int) -> void:
	var q: Array = look.trees[kind]
	var list := engine.land.trees.filter(func(t): return t.k == kind)
	_many(list, _plant(q, 11 + kind * 7, [0.55, 0.8, 1.0][quality]), _plant(q, 11 + kind * 7, 0.15 if quality < 2 else 0.3), [22.0, 45.0, 75.0][quality], 900.0, leaf_mat(), true)

func _make_bushes() -> void:
	for k in 3:
		var q: Array = look.bushes[k]
		var list := engine.land.bushes.filter(func(t): return t.k == k)
		_many(list, _plant(q, 5 + k * 3, [0.6, 0.85, 1.0][quality]), null, 0.0, [110.0, 170.0, 260.0][quality], leaf_mat(), true)

func _make_rocks() -> void:
	var m := _shaded(Look.STONE, {"turf": Look.art("turf"), "shade": dark, "moss": Color(look.g[0]).lerp(Color(look.g[1]), 0.3), "grown": 0.0 if look.snow_from < 0.0 or engine.land.name in ["outback", "savanna"] else 0.75, "snow": 1.0 if look.snow_from < 0.0 else 0.0})
	_cloudy(m)
	for k in 3:
		var mesh := Plants.rock(40 + k, 1.7, Color(look.rock[0]), Color(look.rock[1]), 0.7, 1 if quality < 2 else 2)
		_many(engine.land.rocks.filter(func(t): return t.k == k), mesh, null, 0.0, 400.0, m, true, 0.15)

func _tile(k: Vector2i) -> MultiMeshInstance3D:
	if _tuft == null:
		var g: Array = look.grass
		var foot := Color(look.g[0]).lerp(Color(look.g[1]), 0.5).darkened(0.22)
		_tuft = Plants.grass(3, g[0], g[1], [3, 6, 8][quality], Color(g[3]), foot, Color(g[4]) if g[4] != null else null)
	var mi: MultiMeshInstance3D
	if _free.is_empty():
		mi = MultiMeshInstance3D.new()
		mi.multimesh = MultiMesh.new()
		mi.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		mi.material_override = leaf_mat()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plants.add_child(mi)
	else:
		mi = _free.pop_back()
		mi.visible = true
	var l := engine.land
	var r := RandomNumberGenerator.new()
	r.seed = k.x * 7919 + k.y * 104729
	var at := Vector3((k.x + 0.5) * TILE, 0, (k.y + 0.5) * TILE)
	at.y = l.height(at.x, at.z)
	var list: Array[Transform3D] = []
	for i in int([44, 70, 105][quality] * float(look.tufts)):
		var x := at.x + r.randf_range(-0.5, 0.5) * TILE
		var z := at.z + r.randf_range(-0.5, 0.5) * TILE
		var a := r.randf() * TAU
		var s := r.randf_range(0.65, 1.25)
		var w := l.forest(x, z)
		if r.randf() < w * 0.75 or l.water_edge(x, z) < 0.6 or absf(x) > Land.HALF or absf(z) > Land.HALF or l.steep(x, z) > 0.2:
			continue
		list.append(Transform3D(Basis(Vector3.UP, a).scaled(Vector3.ONE * s), Vector3(x, l.height(x, z), z) - at))
	var mm := mi.multimesh
	mm.instance_count = 0
	mm.mesh = _tuft
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i])
	mi.position = at
	return mi

func _grass(budget: int) -> void:
	var want := {}
	var reach: float = REACH[quality]
	var p := engine.pos
	var n := int(reach / TILE) + 1
	var c := Vector2i(int(floor(p.x / TILE)), int(floor(p.z / TILE)))
	for j in range(-n, n + 1):
		for i in range(-n, n + 1):
			var k := c + Vector2i(i, j)
			var d := Vector2((k.x + 0.5) * TILE - p.x, (k.y + 0.5) * TILE - p.z).length()
			if d < reach:
				want[k] = d
	if engine.scoped:                       # through the glass the grass stands at the far end too
		var f := engine.facing(engine.yaw, engine.pitch)
		var at := _ground_along(engine.eye(), f)
		if at != Vector3.ZERO:
			var q := Vector2i(int(floor(at.x / TILE)), int(floor(at.z / TILE)))
			for j in range(-1, 2):
				for i in range(-1, 2):
					want[q + Vector2i(i, j)] = 5.0 + absf(i) + absf(j)
	for k in _tiles.keys():
		if not want.has(k):
			_tiles[k].visible = false
			_free.append(_tiles[k])
			_tiles.erase(k)
	var miss: Array = want.keys().filter(func(k): return not _tiles.has(k))
	if miss.is_empty():
		return
	miss.sort_custom(func(a, b): return want[a] < want[b])
	for i in mini(budget, miss.size()):
		_tiles[miss[i]] = _tile(miss[i])

func _ground_along(from: Vector3, f: Vector3) -> Vector3:
	var d := 12.0
	while d < 420.0:
		var p := from + f * d
		if absf(p.x) > Land.HALF or absf(p.z) > Land.HALF:
			return Vector3.ZERO
		if p.y < engine.land.height(p.x, p.z) + 0.6:
			return p
		d += maxf(3.0, d * 0.05)
	return Vector3.ZERO

## Snow or motes about the eye, and a few birds that circle far off.
func _make_air() -> void:
	var snow: bool = engine.land.name == "taiga"
	var r := RandomNumberGenerator.new()
	r.seed = engine.seed_used + 5
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	var tone := Color.WHITE if snow else Color(look.sun[0]).lerp(Color.WHITE, 0.4)
	if look.neon:
		tone = Color("7af0e0")
	var wind := Vector3(engine.wind.x, 0.0, engine.wind.y) * 0.22
	_air = Look.mat(Look.AIR, {"tone": tone, "drift": wind + Vector3(0, -0.85 if snow else -0.05, 0), "big": 0.017 if snow else 0.0085, "power": 0.85 if snow else 0.55})
	_air.render_priority = 10
	for k in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		if k == 0:
			mm.mesh = q
			mm.instance_count = ([170, 300, 420] if snow else [36, 60, 90])[quality]
		else:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for v in [[0, 0, -0.45], [0.95, 0, 0.12], [0, 0, 0.25], [0, 0, -0.45], [0, 0, 0.25], [-0.95, 0, 0.12], [0, 0, 0.2], [0.14, 0, 0.6], [-0.14, 0, 0.6]]:
				st.add_vertex(Vector3(v[0], v[1], v[2]))
			mm.mesh = st.commit()
			mm.instance_count = 9
		for i in mm.instance_count:
			mm.set_instance_transform(i, Transform3D.IDENTITY)
			mm.set_instance_custom_data(i, Color(r.randf(), r.randf(), r.randf(), r.randf()))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = _air if k == 0 else Look.mat(Look.BIRD, {"tone": Color("23262b").lerp(Color(look.fog[0]), 0.25)})
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-900, -300, -900), Vector3(1800, 800, 1800)) if k == 0 else AABB(Vector3(-100, -10, -100), Vector3(200, 60, 200))
		if k == 1:
			var at := Vector3(r.randf_range(-120, 120), 0, r.randf_range(-120, 120))
			mi.position = at + Vector3(0, engine.land.height(at.x, at.z) + 34.0, 0)
		plants.add_child(mi)

func _make_prints() -> void:
	var q := PlaneMesh.new()
	q.size = Vector2(1, 1)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = engine.tracks.size()
	for i in engine.tracks.size():
		var t: Dictionary = engine.tracks[i]
		var info: Dictionary = Rig.all()[t.id]
		var size := clampf(0.10 + 0.10 * float(info.h), 0.10, 0.42)
		var up := engine.land.normal(t.p.x, t.p.z)
		var f := Vector3(cos(t.yaw), 0, -sin(t.yaw))
		var r := f.cross(up).normalized()
		f = up.cross(r).normalized()
		mm.set_instance_transform(i, Transform3D(Basis(r * size, up * size, -f * size), t.p + up * 0.035))
		mm.set_instance_custom_data(i, Color(t.age, 1.0 if info.paw > 0.0 else 0.0, 0, 0))
	print_mat = Look.mat(Look.PRINT, {"glow": 0.0})
	prints = MultiMeshInstance3D.new()
	prints.multimesh = mm
	prints.material_override = print_mat
	prints.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(prints)

func _make_beasts(from: int) -> void:
	for i in range(from, mini(from + 6, engine.animals.size())):
		var a: Dictionary = engine.animals[i]
		var b := Beast.new()
		b.setup(a.id, a.rig)
		b.hide_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if quality > 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stage.add_child(b)
		beasts[a.uid] = b
		if quality < 2:
			var q := PlaneMesh.new()             # soft and dark right under it, and its own shape along the light
			q.size = Vector2(1, 1)
			blobs[a.uid] = _mesh(q, Look.mat(Look.BLOB, {"power": 0.30}))
			b.throw_shadow(Look.mat(Look.SHADOW, {"to_sun": Look.sun_dir(look), "power": 0.0}))

# ------------------------------------------------ every frame

func gun_in_hand(id: String) -> void:
	if hands != null and _gun_id != id + str(gun_px):
		_gun_id = id + str(gun_px)
		hands.make(Data.find(Data.RIFLES, id), look, engine.land.name, gun_px)

func z_now() -> float:
	return maxf(engine.zoom, 1.0)

func recoil() -> void:
	_recoil = 1.0

func sync(dt: float) -> void:
	_frame += 1
	var e := engine
	if shade.busy():
		ready_step()
	if film.is_empty():
		cam.position = e.eye() + Vector3(0, 0.02 * sin(e.walked * 3.6) * minf(e.vel.length() / 3.0, 1.0), 0)
		var f := e.aim()
		cam.look_at(cam.position + f, Vector3.UP)
		var z := e.zoom if e.scoped else 1.0
		cam.fov = lerpf(cam.fov, rad_to_deg(2.0 * atan(tan(deg_to_rad(FOV * 0.5)) / z)), 1.0 - exp(-dt * 16.0))
	_recoil = move_toward(_recoil, 0.0, dt * 3.0)
	gun_in_hand(e.rifle.id)
	gun_shown = not e.scoped and film.is_empty()
	if _air != null:
		_air.set_shader_parameter("narrow", clampf(1.0 / z_now(), 0.0, 1.0) if e.scoped else 1.0)
	leaf_mat().set_shader_parameter("near", 10.0 if e.scoped else 1.4)     # no leaf in front of the glass
	if gun_shown:
		sway_t += dt * (1.0 + e.vel.length() * 1.6)
		var k := minf(e.vel.length() / 3.0, 1.6)
		var low := sin(clampf(e.bolt / maxf(e.rifle.bolt, 0.1), 0.0, 1.0) * PI)
		var run := 1.0 if e.run and k > 1.0 else 0.0
		gun_off = Vector2(sin(sway_t * 1.8) * 0.013 * k + sin(sway_t * 0.7) * 0.003 - 0.10 * run, absf(cos(sway_t * 1.8)) * 0.024 * k + sin(sway_t * 1.1) * 0.003 + 0.12 * low - _recoil * 0.05 + 0.06 * run)
		gun_turn = lerpf(gun_turn, -0.055 * low * 2.0 + 0.10 * _recoil - 0.16 * run, 1.0 - exp(-dt * 14.0))
	print_mat.set_shader_parameter("glow", minf(0.25 * int(e.gear.get("tracker", 0)), 0.75))
	_grass(3 if _frame > 2 else 200)
	for a in e.animals:
		_beast(a)
	_blow(dt)
	fx.step(dt)

func _beast(a: Dictionary) -> void:
	var b: Beast = beasts.get(a.uid)
	if b == null:
		return
	var p: Vector3 = a.pos
	var d := cam.position.distance_to(p)
	var c := p + Vector3(0, a.rig.h * 0.6, 0)
	var seen: bool = d < 12.0 or (d < 360.0 and cam.is_position_in_frustum(c)) or (d < 60.0 and (c - cam.position).normalized().dot(-cam.global_basis.z) > 0.4)
	if not seen and d < 360.0:                 # part of it may still look into the picture
		var side: Vector3 = cam.global_basis.x * a.rig.long * 0.7
		seen = cam.is_position_in_frustum(c + side) or cam.is_position_in_frustum(c - side)
	b.visible = seen
	if blobs.has(a.uid):
		blobs[a.uid].visible = seen and d < 120.0
	if not seen:
		return
	b.transform = engine.placed(a)
	b.light((shade.lit(p.x, p.z) if quality < 2 else 1.0) * (1.0 - cloud(p.x, p.z)), dark, p, engine.land.normal(p.x, p.z), d < 90.0 or engine.scoped)
	var every := 1 if d < 70.0 or (engine.scoped and d < 200.0) else (2 if d < 140.0 else 4)
	if a.state != "dead" or a.rig.fall < 1.0 or not b.has_meta("lies"):
		if (a.uid + _frame) % every == 0 or a.rig.fall > 0.0:
			a.rig.pose()
			b.sync()
			if a.rig.fall >= 1.0:
				b.set_meta("lies", true)
	if blobs.has(a.uid) and blobs[a.uid].visible:
		var up := engine.land.normal(p.x, p.z)
		var f := Vector3(cos(a.yaw), 0, -sin(a.yaw))
		var r := f.cross(up).normalized()
		f = up.cross(r).normalized()
		blobs[a.uid].transform = Transform3D(Basis(f * a.rig.long * 1.05, up, r * maxf(a.rig.half * 4.2, 0.2)), p + up * 0.04)

## A puff of earth, splinters or water where a shot went by.
func puff(p: Vector3, what: String) -> void:
	var wet := what == "ground" and p.y < 0.1 and engine.land.height(p.x, p.z) < 0.0
	var col := Color(look.dirt)
	if wet:
		p.y = 0.05
		col = Color("dceaf2")
	elif what == "wood":
		col = Color("c8a878")
	elif look.snow_from < 0.0 and not look.neon:
		col = Color("dfe6f0")
	fx.puff(p, col, wet)

# ------------------------------------------------ the film of a hit

const FLY := 0.75                 # seconds behind the bullet
const GLASS := 0.45               # until the hide is glass
const THROUGH := 0.9              # the bullet's way through the body

func _make_film() -> void:
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 24
	s.rings = 12
	var rm := Look.mat(Look.ROOM, {"dark": 0.0})
	rm.render_priority = -20
	_room = _mesh(s, rm)
	_room.visible = false
	_room.extra_cull_margin = 200.0
	fx = Fx.new()
	stage.add_child(fx)
	fx.setup(look, engine.wind)

## Starts the film for a hit event. The hunt must stand still until film_step() says it is over.
func film_start(ev: Dictionary) -> void:
	var a: Dictionary = ev.a
	var b: Beast = beasts[a.uid]
	a.rig.pose()
	b.sync()
	var at := engine.placed(a)
	b.transform = at
	b.visible = true
	var hit: Dictionary = ev.b.hit
	var enter: Vector3 = hit.enter
	var way: Vector3 = hit.way
	var lung: Vector3 = a.rig.organ_at("lung_r")
	var mid := Vector3((a.rig.info.lo[0] + a.rig.info.hi[0]) * 0.5, a.rig.h * 0.62, 0)
	mid = mid.lerp(Vector3(lung.x, lung.y, 0), 0.45)
	# look from the side it was hit on, turned away from the bullet's own way so that its path shows
	var side := -1.0 if hit.from.z < 0.0 else 1.0
	var best := Vector3(0, 0.1, side)
	var top := -INF
	for ang in [-0.62, 0.62]:
		var c := Vector3(sin(ang), 0.16, cos(ang) * side).normalized()
		var s := 1.0 - absf(c.dot(way)) + (0.10 if ang > 0.0 else 0.0)
		if s > top:
			top = s
			best = c
	var fov := 30.0
	var dist: float = maxf(a.rig.long * 0.66 / (tan(deg_to_rad(fov * 0.5)) * 1.7), a.rig.h * 0.95 / tan(deg_to_rad(fov * 0.5)) * 0.92)
	var inside := 0.0
	for o in hit.depth:
		inside = maxf(inside, hit.depth[o])
	film = {"t": 0.0, "a": a, "b": b, "ev": ev, "at": at, "mid": mid, "cam": best, "dist": dist, "fov": fov, "enter": enter, "way": way, "organ": hit.organ,
		"fly": FLY if ev.b.d > 35.0 else 0.0, "path": ev.b.path, "len": a.rig.half * 2.6 + 0.5 * a.rig.h, "end": 0.0}
	film.end = film.fly + GLASS + THROUGH + (2.6 if ev.kill or hit.organ != "muscle" else 1.7)
	studio = false
	leaf_mat().set_shader_parameter("near", 1.4)          # the grass round the animal is there again
	fx.clear()

## Moves the film on. Returns {} when it is over, else {t: part "fly" / "glass" / "show", k: 0..1, spots: organ -> place in the picture 0..1, hit: ...}.
func film_step(dt: float, skip: bool = false) -> Dictionary:
	if film.is_empty():
		return {}
	film.t += dt
	_blow(dt)
	fx.step(dt)
	if skip and film.t > 0.25:
		film_stop()
		return {}
	var t: float = film.t
	var fly: float = film.fly
	if t < fly:
		_fly(t / fly, dt)
		return {"part": "fly", "k": t / fly, "spots": {}}
	if t > film.end:
		film_stop()
		return {}
	var b: Beast = film.b
	var at: Transform3D = film.at
	t -= fly
	if not film.has("struck"):
		film.struck = true
		fx.hide_bullet()
	var glass := smoothstep(0.0, GLASS, t)
	var turn := (t - 1.2) * 0.05
	var c: Vector3 = Basis(Vector3.UP, turn) * film.cam
	var push := lerpf(1.16, 0.96, 1.0 - pow(1.0 - clampf(t / 3.2, 0.0, 1.0), 3.0))      # it glides in and settles
	var mid: Vector3 = at * film.mid
	var up := (at.basis * Vector3.UP).normalized()
	cam.position = mid + at.basis * c * film.dist * push
	cam.position.y = maxf(cam.position.y, engine.land.height(cam.position.x, cam.position.z) + 0.25)
	cam.look_at(mid, Vector3.UP if absf(up.y) > 0.5 else up)
	cam.fov = film.fov
	b.set_xray(glass)
	if t <= dt * 1.5 and not film.has("lit"):
		film.lit = true
		fx.strike(at * film.enter, film.dist * 0.42, cam.position)
	plants.visible = glass < 0.55
	if glass >= 1.0 and not studio:                # the room is dark: what stands behind its wall need not be drawn
		studio = true
		for n in ["Sky", "Far", "Water"]:
			stage.get_node(n).visible = false
		prints.visible = false
		for u in beasts:
			beasts[u].visible = u == film.a.uid
		for u in blobs:
			blobs[u].visible = false
	_room.visible = true
	_room.position = mid
	_room.scale = Vector3.ONE * film.dist * 1.6
	_room.material_override.set_shader_parameter("dark", glass)
	var ground: ShaderMaterial = stage.get_meta("ground")
	ground.set_shader_parameter("dim", lerpf(1.0, 0.05, glass))
	ground.set_shader_parameter("pool", Vector3(mid.x, mid.z, film.a.rig.long * 0.85))
	# the bullet's way through the body
	var k := clampf((t - GLASS) / THROUGH, 0.0, 1.0)
	var from: Vector3 = at * (film.enter - film.way * 0.30 * film.dist)
	var to: Vector3 = at * (film.enter + film.way * film.len)
	Fx.strip(fx.trace, from, to, 0.013 * film.dist, cam.position)
	fx.trace.visible = t > GLASS * 0.7
	fx.trace.material_override.set_shader_parameter("to", k)
	if fx.trace.visible and k < 1.0:               # the bullet itself, on its slow way through
		fx.fly(from.lerp(to, k), (to - from).normalized(), 0.0062 * film.dist, dt * 0.5, cam.position, 0.0)
	else:
		fx.hide_bullet()
	var hot := smoothstep(0.35, 0.6, k) * (0.75 + 0.45 * sin(t * 9.0) * exp(-maxf(t - 2.0, 0.0) * 0.4))
	b.glow(film.organ, hot)
	b.sync()
	var spots := {}
	for o in ["heart", "lung_r", "liver", "stomach", "guts", "kidney_r", "brain"]:
		spots[Rig._organ(o)] = spot(at * b.rig.organ_at(o))
	var sp: Array = b.rig.info.spine
	spots["spine"] = spot(at * (b.rig.moved(0) * Rig.v3(sp[5])))
	spots["muscle"] = spot(at * film.enter)
	return {"part": "glass" if k < 0.5 else "show", "k": k, "glass": glass, "spots": spots, "left": film.end - film.t}

func spot(p: Vector3) -> Vector2:
	var v := cam.unproject_position(p)
	var s := Vector2(cam.get_viewport().get_visible_rect().size)
	return v / s

func _fly(k: float, dt: float) -> void:
	var path: Array = film.path
	var u := pow(k, 0.8) * (path.size() - 1)
	var i := clampi(int(u), 0, path.size() - 2)
	var p: Vector3 = (path[i] as Vector3).lerp(path[i + 1], u - i)
	var d: Vector3 = ((path[i + 1] as Vector3) - path[i]).normalized()
	# beside its shoulder first, so that you see what it is; then it pulls ahead and you fall in behind it
	var ease := smoothstep(0.0, 1.0, k)
	var side := d.cross(Vector3.UP).normalized()
	var ahead := lerpf(0.10, 7.0, ease * ease)
	cam.position = p - d * lerpf(0.12, 0.62, ease) + Vector3(0, lerpf(0.045, 0.12, ease), 0) + side * lerpf(0.21, 0.09, ease)
	cam.position.y = maxf(cam.position.y, engine.land.height(cam.position.x, cam.position.z) + 0.1)
	cam.look_at(p + d * ahead, Vector3.UP.rotated(d, 0.10 * (1.0 - ease)))
	cam.fov = lerpf(46.0, 56.0, sin(k * PI))
	fx.fly(p, d, 0.024, dt, cam.position, 1.0, minf(3.2, 0.2 + p.distance_to(path[0])))

func film_stop() -> void:
	if film.is_empty():
		return
	var b: Beast = film.b
	b.set_xray(0.0)
	stage.get_meta("ground").set_shader_parameter("dim", 1.0)
	_room.visible = false
	fx.clear()
	plants.visible = true
	studio = false
	for n in ["Sky", "Far", "Water"]:
		stage.get_node(n).visible = true
	prints.visible = true
	film = {}
