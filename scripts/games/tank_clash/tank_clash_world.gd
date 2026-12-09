extends Node3D

## Tank Clash 3D arena (2026-11-30): sky, a grassy valley with two flat hills,
## rocks / walls / a ridge, the two tanks (built from boxes and cylinders here,
## no model files), the shell in flight with its trail, bursts, and the camera:
## behind your tank while you aim, chasing the shell, then holding where it
## lands. Camera and sky follow Amazonia's aa_world.gd.

const SKY_SHADER := """
shader_type sky;
uniform vec3 top_color : source_color;
uniform vec3 horizon_color : source_color;
uniform vec3 ground_color : source_color;
uniform vec3 sun_color : source_color;
uniform float cloud_cover = 0.45;
uniform vec2 wind = vec2(0.02, 0.0);
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { float v = 0.0; float a = 0.5; for (int i = 0; i < 4; i++) { v += a * n2(p); p *= 2.03; a *= 0.5; } return v; }
void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 col = mix(horizon_color, top_color, pow(clamp(h, 0.0, 1.0), 0.5));
	col = mix(col, ground_color, smoothstep(0.0, -0.15, h));
	float s = max(dot(d, LIGHT0_DIRECTION), 0.0);
	col += sun_color * (pow(s, 6.0) * 0.28 + pow(s, 90.0) * 0.8);
	if (!AT_CUBEMAP_PASS && h > 0.0) {
		vec2 uv = d.xz / (h + 0.12);
		vec2 drift = wind * TIME;
		float c = smoothstep(1.0 - cloud_cover, 1.25 - cloud_cover, fbm(uv * 0.9 + drift) * 0.75 + fbm(uv * 2.3 - drift * 1.7 + 7.0) * 0.35);
		col = mix(col, mix(horizon_color, sun_color + vec3(0.1), 0.6), c * smoothstep(0.0, 0.18, h) * 0.9);
	}
	COLOR = col;
}
"""
## Daylight moods per map style (sky, ground, light); "voodoo" = the neon night.
const MOODS := [
	{"top": Color("3d7fd6"), "horizon": Color("bfe0f5"), "ground": Color("6b8a4a"), "sun": Color("fff2d8"), "grass": Color("5d8f3e"), "dirt": Color("8a6a44"), "rock": Color("8c8678"), "fog": Color("cfe2ee")},
	{"top": Color("4a6fa8"), "horizon": Color("e8c9a0"), "ground": Color("8a7a4a"), "sun": Color("ffd9a0"), "grass": Color("8a8a44"), "dirt": Color("a07a4a"), "rock": Color("9a7a5a"), "fog": Color("e8d2b4")},
	{"top": Color("2e4a7a"), "horizon": Color("f0b07a"), "ground": Color("5a6a3a"), "sun": Color("ffb070"), "grass": Color("4f7a36"), "dirt": Color("7a5a3a"), "rock": Color("6e6a66"), "fog": Color("e0b896")},
]
const NIGHT := {"top": Color("05020c"), "horizon": Color("3a1458"), "ground": Color("120a1c"), "sun": Color("b080ff"), "grass": Color("1d1030"), "dirt": Color("2a1040"), "rock": Color("3a2a4e"), "fog": Color("2a1040")}
const TANK_COLORS := [Color("4a6a3a"), Color("8a4a3a")]
const TANK_TRIM := [Color("3d8bff"), Color("e8333f")]
## Tank paints (Shop, 2026-11-30): body, trim. 0 and 1 are the old player / enemy colours
## (free); the rest are bought in the Shop. Indexes are saved: only ever add at the end.
const PAINTS := [
	{"id": "olive", "name": "Olive Drab", "body": Color("4a6a3a"), "trim": Color("3d8bff"), "cost": 0},
	{"id": "rust", "name": "Rust Red", "body": Color("8a4a3a"), "trim": Color("e8333f"), "cost": 0},
	{"id": "sand", "name": "Desert Sand", "body": Color("b8a070"), "trim": Color("ff8a2a"), "cost": 40},
	{"id": "arctic", "name": "Arctic White", "body": Color("d8e0e6"), "trim": Color("3ab0ff"), "cost": 40},
	{"id": "navy", "name": "Navy Blue", "body": Color("2a3e66"), "trim": Color("ffd23a"), "cost": 60},
	{"id": "black", "name": "Midnight", "body": Color("22232a"), "trim": Color("ff3a5a"), "cost": 80},
	{"id": "forest", "name": "Forest Camo", "body": Color("2f4a2a"), "trim": Color("b6e05a"), "cost": 80},
	{"id": "pink", "name": "Bubblegum", "body": Color("e07aa8"), "trim": Color("ffffff"), "cost": 100},
	{"id": "gold", "name": "Gold Plate", "body": Color("c89a2a"), "trim": Color("2a1a0a"), "cost": 200},
	{"id": "chrome", "name": "Chrome", "body": Color("a8b0b8"), "trim": Color("8a3aff"), "cost": 300},
]

static func paint(i: int) -> Dictionary:
	return PAINTS[clampi(i, 0, PAINTS.size() - 1)]

## Graffiti (Shop, owner 2026-12-01): a tag sprayed on both sides of the hull. 0 = none.
## Indexes are saved: only ever add at the end.
const GRAFFITI := [
	{"id": "none", "name": "No graffiti", "text": "", "color": Color.WHITE, "cost": 0},
	{"id": "boom", "name": "BOOM", "text": "BOOM", "color": Color("ffd23a"), "cost": 40},
	{"id": "ace", "name": "ACE", "text": "ACE", "color": Color("ffffff"), "cost": 40},
	{"id": "kaboom", "name": "KABOOM!", "text": "KABOOM!", "color": Color("ff5a3a"), "cost": 60},
	{"id": "nofear", "name": "NO FEAR", "text": "NO FEAR", "color": Color("3ae0ff"), "cost": 80},
	{"id": "lucky", "name": "LUCKY 13", "text": "LUCKY 13", "color": Color("7aff5a"), "cost": 80},
	{"id": "hotshot", "name": "HOT SHOT", "text": "HOT SHOT", "color": Color("ff8a2a"), "cost": 100},
	{"id": "bertha", "name": "BIG BERTHA", "text": "BIG BERTHA", "color": Color("ff7ad8"), "cost": 120},
	{"id": "rampage", "name": "RAMPAGE", "text": "RAMPAGE", "color": Color("ff2a4a"), "cost": 150},
]
## Flags (Shop, owner 2026-12-01): on a pole at the back. Made-up designs, no real
## countries. "kind": "h" stripes across, "v" stripes up, "check" chequered. 0 = none.
const FLAGS := [
	{"id": "none", "name": "No flag", "kind": "", "cols": [], "cost": 0},
	{"id": "sunrise", "name": "Sunrise", "kind": "h", "cols": [Color("ffd23a"), Color("ff8a2a"), Color("e8333f")], "cost": 40},
	{"id": "ocean", "name": "Ocean", "kind": "h", "cols": [Color("9ad8ff"), Color("3d8bff"), Color("1a3a8a")], "cost": 40},
	{"id": "jungle", "name": "Jungle", "kind": "v", "cols": [Color("1d5a2a"), Color("7aca4a"), Color("1d5a2a")], "cost": 60},
	{"id": "ice", "name": "Ice", "kind": "v", "cols": [Color("ffffff"), Color("6ae0ff"), Color("ffffff")], "cost": 60},
	{"id": "royal", "name": "Royal", "kind": "v", "cols": [Color("5a2a9a"), Color("ffc24a"), Color("5a2a9a")], "cost": 80},
	{"id": "fire", "name": "Fire", "kind": "h", "cols": [Color("ffe04a"), Color("ff6a1a"), Color("b0101a")], "cost": 80},
	{"id": "checker", "name": "Chequered", "kind": "check", "cols": [Color("111111"), Color("ffffff")], "cost": 100},
	{"id": "pirate", "name": "Pirate Black", "kind": "h", "cols": [Color("111111"), Color("f0f0f0"), Color("111111")], "cost": 150},
]

static func graffiti(i: int) -> Dictionary:
	return GRAFFITI[clampi(i, 0, GRAFFITI.size() - 1)]

static func flag(i: int) -> Dictionary:
	return FLAGS[clampi(i, 0, FLAGS.size() - 1)]

var engine
var voodoo := false
var mood: Dictionary = MOODS[0]
var env: Environment
var sun: DirectionalLight3D
var sky_mat: ShaderMaterial
var level: Node3D
var tank_nodes: Array = []     # [root, turret, barrel_pivot]
var shell_node: MeshInstance3D
var trail_mesh := ImmediateMesh.new()
var trail: MeshInstance3D
var guide_mesh := ImmediateMesh.new()
var guide: MeshInstance3D
var cam: Camera3D
var cam_pos := Vector3(0, 4, -6)
var cam_look := Vector3(0, 1, 10)
var chase_p := Vector3.ZERO
var chase_dir := Vector3.ZERO
var shake := 0.0
var _time := 0.0
var fx: Array = []             # [node, age, life, kind]
var drone_node: Node3D
var drone_from := Vector3.ZERO
var drone_to := Vector3.ZERO
var drone_t := -1.0            # 0..DRONE_TIME while a drone flies, else -1
const DRONE_TIME := 1.5

func setup(p_engine, p_voodoo: bool) -> void:
	engine = p_engine
	voodoo = p_voodoo
	_make_env()
	cam = Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 64.0
	cam.far = 500.0
	add_child(cam)
	cam.make_current()
	trail = _imm(trail_mesh)
	guide = _imm(guide_mesh)
	shell_node = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	shell_node.mesh = sm
	shell_node.material_override = _mat(Color("ffd070"), 0.3, 0.6, true)
	shell_node.visible = false
	add_child(shell_node)
	_build_drone()
	rebuild()

func _imm(m: ImmediateMesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

func _mat(col: Color, rough: float = 0.8, metal: float = 0.0, glow: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if glow:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 1.5
	return m

func _make_env() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SKY_SHADER
	sky_mat.shader = sh
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_density = 0.006
	env.fog_sky_affect = 0.0
	# Glow loses the Vulkan device on older Adreno drivers (Adreno 618 / Galaxy A52,
	# 2020 driver: the app dies ~10 s into play, 2026-12-06), so those phones go without it.
	var gpu_name := RenderingServer.get_video_adapter_name()
	env.glow_enabled = not ("Adreno" in gpu_name and gpu_name.to_int() < 700)
	env.glow_intensity = 0.5
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	add_child(sun)

func set_voodoo(on: bool) -> void:
	voodoo = on
	rebuild()

## Rebuilds the valley for the current engine map (new fight / skin change).
func rebuild() -> void:
	mood = NIGHT if voodoo else MOODS[clampi(int(engine.style), 0, MOODS.size() - 1)]
	sky_mat.set_shader_parameter("top_color", mood.top)
	sky_mat.set_shader_parameter("horizon_color", mood.horizon)
	sky_mat.set_shader_parameter("ground_color", mood.ground)
	sky_mat.set_shader_parameter("sun_color", mood.sun)
	env.fog_light_color = mood.fog
	env.ambient_light_energy = 0.55 if voodoo else 0.85
	sun.light_color = mood.sun
	sun.light_energy = 0.6 if voodoo else 1.25
	sun.look_at_from_position(Vector3.ZERO, Vector3(-0.4, -0.75, 0.5).normalized(), Vector3.UP)
	if level:
		level.queue_free()
	level = Node3D.new()
	add_child(level)
	var r := RandomNumberGenerator.new()
	r.seed = int(engine.seed_)
	# The valley floor.
	var floor_ := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(260, 260)
	floor_.mesh = pm
	floor_.material_override = _mat(mood.grass, 0.95)
	floor_.position = Vector3(0, 0, 25)
	level.add_child(floor_)
	# Hills: a dirt cylinder topped with grass, ringed by a slope.
	for h in engine.hills:
		var top: float = h.top
		var cyl := _cyl(h.r, h.r + 1.8, top, mood.dirt)
		cyl.position = Vector3(h.x, top / 2.0, h.z)
		level.add_child(cyl)
		var cap := _cyl(h.r, h.r, 0.08, mood.grass)
		cap.position = Vector3(h.x, top + 0.04, h.z)
		level.add_child(cap)
	for b in engine.blocks:
		var n: MeshInstance3D
		match str(b.kind):
			"wall":
				n = MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(b.r * 2.6, b.top, 0.8)
				n.mesh = bm
				n.material_override = _mat(Color("a8a094") if not voodoo else Color("4a2a6e"), 0.9)
				n.position = Vector3(b.x, b.top / 2.0, b.z)
				n.rotation.y = atan2(engine.forward(0).x, engine.forward(0).z) + PI / 2.0
			_:
				n = _cyl(b.r * 0.85, b.r, b.top, mood.rock)
				n.position = Vector3(b.x, b.top / 2.0, b.z)
				n.rotation.y = r.randf() * TAU
		level.add_child(n)
	# Scenery: far hills and scattered bushes (never between the tanks' hills).
	for k in 26:
		var a := r.randf() * TAU
		var d := r.randf_range(70.0, 120.0)
		var hill := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = r.randf_range(10.0, 22.0)
		sm.height = sm.radius * r.randf_range(0.6, 1.0)
		hill.mesh = sm
		hill.material_override = _mat((mood.grass as Color).darkened(r.randf_range(0.05, 0.25)), 1.0)
		hill.position = Vector3(cos(a) * d, -sm.height * 0.2, 25.0 + sin(a) * d)
		level.add_child(hill)
	for k in 40:
		var p := Vector3(r.randf_range(-40, 40), 0, r.randf_range(-15, 60))
		var near := false
		for h in engine.hills:
			if Vector2(p.x - h.x, p.z - h.z).length() < h.r + 3.0:
				near = true
		if near:
			continue
		var bush := MeshInstance3D.new()
		var bs := SphereMesh.new()
		bs.radius = r.randf_range(0.4, 1.0)
		bs.height = bs.radius * 1.4
		bush.mesh = bs
		bush.material_override = _mat((mood.grass as Color).darkened(0.25), 1.0)
		bush.position = p + Vector3(0, bs.radius * 0.5, 0)
		level.add_child(bush)
	_build_scenery(r)
	_build_tanks()

## One MultiMeshInstance3D for many copies of a mesh (per-instance colour): trees,
## bushes and flowers cost a handful of draw calls, not hundreds of nodes.
func _multi(mesh: Mesh, xforms: Array, colors: Array, rough: float = 0.9) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, colors[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = rough
	mi.material_override = m
	level.add_child(mi)

## Trees, bushes, flowers and boulders (owner 2026-12-09: "the scenery is still bad").
## Kept off the firing lane between the two hills; pure decoration, no collision.
func _build_scenery(r: RandomNumberGenerator) -> void:
	var a2 := Vector2(engine.hills[0].x, engine.hills[0].z)
	var b2 := Vector2(engine.hills[1].x, engine.hills[1].z)
	var lane := b2 - a2
	var lane_len := maxf(lane.length(), 1.0)
	var grass: Color = mood.grass
	var trunk_m := CylinderMesh.new()
	trunk_m.top_radius = 0.16
	trunk_m.bottom_radius = 0.24
	trunk_m.height = 1.0
	var cone_m := CylinderMesh.new()
	cone_m.top_radius = 0.0
	cone_m.bottom_radius = 1.0
	cone_m.height = 1.0
	var ball_m := SphereMesh.new()
	ball_m.radius = 1.0
	ball_m.height = 2.0
	ball_m.radial_segments = 10
	ball_m.rings = 6
	var rock_m := SphereMesh.new()
	rock_m.radius = 1.0
	rock_m.height = 1.4
	rock_m.radial_segments = 7
	rock_m.rings = 4
	var trunks := []
	var trunk_c := []
	var cones := []
	var cone_c := []
	var balls := []
	var ball_c := []
	var bushes := []
	var bush_c := []
	var flowers := []
	var flower_c := []
	var rocks := []
	var rock_c := []
	var bark := Color("5a3d24") if not voodoo else Color("20102c")
	var flower_cols := [Color("ffd23a"), Color("ff6a8a"), Color("ffffff"), Color("b07aff")] if not voodoo else [Color("ff3ad8"), Color("3affe0"), Color("a07aff")]
	var tries := 0
	var trees := 0
	while trees < 90 and tries < 900:
		tries += 1
		var p := Vector2(r.randf_range(-70, 70), r.randf_range(-25, 95))
		var rel := p - a2
		var along := rel.dot(lane) / lane_len
		var side: float = absf(rel.cross(lane) / lane_len)
		# keep the corridor between the tanks open (and the tanks' own surroundings)
		if along > -8.0 and along < lane_len + 8.0 and side < 7.0:
			continue
		if p.distance_to(a2) < 7.0 or p.distance_to(b2) < 7.0:
			continue
		var sc := r.randf_range(0.8, 1.7)
		var pine := r.randf() < 0.55
		var tall := (3.2 if pine else 2.4) * sc
		trunks.append(Transform3D(Basis.IDENTITY.scaled(Vector3(sc, tall * 0.6, sc)), Vector3(p.x, tall * 0.3, p.y)))
		trunk_c.append(bark)
		var leaf := grass.darkened(r.randf_range(0.1, 0.4)).lerp(Color("2f6a2f") if not voodoo else Color("3a1a5a"), 0.35)
		if pine:
			for L in 3:
				var rad := (1.7 - L * 0.4) * sc
				var h2 := 1.7 * sc
				cones.append(Transform3D(Basis.IDENTITY.scaled(Vector3(rad, h2, rad)), Vector3(p.x, tall * 0.45 + L * 1.0 * sc + h2 * 0.5, p.y)))
				cone_c.append(leaf.lightened(L * 0.05))
		else:
			var rad2 := 1.5 * sc
			balls.append(Transform3D(Basis.IDENTITY.scaled(Vector3(rad2, rad2 * 0.85, rad2)), Vector3(p.x, tall * 0.6 + rad2 * 0.7, p.y)))
			ball_c.append(leaf.lightened(0.08))
		trees += 1
	# bushes and flowers anywhere not on the hills, boulders at the edges
	for k in 70:
		var p2 := Vector2(r.randf_range(-45, 45), r.randf_range(-18, 62))
		var on_hill := false
		for h in engine.hills:
			if Vector2(p2.x - h.x, p2.y - h.z).length() < h.r + 2.0:
				on_hill = true
		if on_hill:
			continue
		var bs := r.randf_range(0.5, 1.2)
		bushes.append(Transform3D(Basis.IDENTITY.scaled(Vector3(bs * 1.2, bs * 0.8, bs * 1.2)), Vector3(p2.x, bs * 0.35, p2.y)))
		bush_c.append(grass.darkened(r.randf_range(0.15, 0.35)).lerp(Color("2f6a2f"), 0.3))
	for k in 160:
		var p3 := Vector2(r.randf_range(-40, 40), r.randf_range(-12, 56))
		var on_h := false
		for h in engine.hills:
			if Vector2(p3.x - h.x, p3.y - h.z).length() < h.r + 1.0:
				on_h = true
		if on_h:
			continue
		var fs := r.randf_range(0.10, 0.2)
		flowers.append(Transform3D(Basis.IDENTITY.scaled(Vector3(fs, fs, fs)), Vector3(p3.x, 0.12, p3.y)))
		flower_c.append(flower_cols[r.randi() % flower_cols.size()])
	for k in 14:
		var p4 := Vector2(r.randf_range(-60, 60), r.randf_range(-20, 80))
		var rel4 := p4 - a2
		if absf(rel4.cross(lane) / lane_len) < 8.0:
			continue
		var rs := r.randf_range(0.6, 1.8)
		rocks.append(Transform3D(Basis.IDENTITY.rotated(Vector3.UP, r.randf() * TAU).scaled(Vector3(rs * 1.3, rs, rs)), Vector3(p4.x, rs * 0.25, p4.y)))
		rock_c.append((mood.rock as Color).darkened(r.randf_range(0.0, 0.2)))
	_multi(trunk_m, trunks, trunk_c)
	_multi(cone_m, cones, cone_c)
	_multi(ball_m, balls, ball_c)
	_multi(ball_m, bushes, bush_c)
	_multi(ball_m, flowers, flower_c, 0.6)
	_multi(rock_m, rocks, rock_c)

func _cyl(top_r: float, bot_r: float, h: float, col: Color) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = 20
	n.mesh = cm
	n.material_override = _mat(col, 0.95)
	return n

func _box(parent: Node3D, size: Vector3, pos: Vector3, col: Color, rough := 0.7, metal := 0.2) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	n.mesh = bm
	n.material_override = _mat(col, rough, metal)
	n.position = pos
	parent.add_child(n)
	return n

## A tank: tracks with road wheels, hull, turret with a trim stripe, barrel on a pivot.
func _build_tanks() -> void:
	tank_nodes.clear()
	for i in 2:
		var root := Node3D.new()
		level.add_child(root)
		var pt := paint(int(engine.tanks[i].get("paint", i)))
		var body: Color = pt.body if not voodoo else Color("1a1030")
		var trim: Color = pt.trim if not voodoo else (Color("39ff88") if i == 0 else Color("ff2bd6"))
		var hl: Vector3 = engine.HULL
		for sx in [-1.0, 1.0]:
			_box(root, Vector3(0.55, engine.TRACK_H, hl.z + 0.2), Vector3(sx * (hl.x / 2.0 - 0.1), engine.TRACK_H / 2.0, 0), Color(0.12, 0.12, 0.12), 0.9, 0.3)
			for w in 5:
				var wheel := _cyl(0.2, 0.2, 0.62, Color(0.25, 0.25, 0.25))
				wheel.rotation.z = PI / 2.0
				wheel.position = Vector3(sx * (hl.x / 2.0 - 0.1), 0.22, -hl.z / 2.0 + 0.4 + w * (hl.z - 0.8) / 4.0)
				root.add_child(wheel)
		_box(root, Vector3(hl.x - 0.3, hl.y, hl.z), Vector3(0, engine.TRACK_H + hl.y / 2.0, 0), body)
		_box(root, Vector3(hl.x - 0.5, 0.12, hl.z - 0.4), Vector3(0, engine.TRACK_H + hl.y + 0.06, 0), body.lightened(0.1))
		var turret := Node3D.new()
		turret.position = Vector3(0, engine.TURRET_Y - 0.2, 0)
		root.add_child(turret)
		var dome := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = engine.TURRET_R + 0.1
		sm.height = engine.TURRET_R * 1.4
		dome.mesh = sm
		dome.material_override = _mat(body.lightened(0.05), 0.6, 0.25)
		turret.add_child(dome)
		var stripe := _cyl(engine.TURRET_R + 0.12, engine.TURRET_R + 0.12, 0.1, trim)
		stripe.position = Vector3(0, -0.05, 0)
		turret.add_child(stripe)
		var pivot := Node3D.new()
		pivot.position = Vector3(0, 0.25, 0.3)
		turret.add_child(pivot)
		var barrel := _cyl(0.1, 0.12, 2.0, body.darkened(0.3))
		barrel.rotation.x = PI / 2.0
		barrel.position = Vector3(0, 0, 1.0)
		pivot.add_child(barrel)
		var tip := _cyl(0.15, 0.15, 0.3, Color(0.1, 0.1, 0.1))
		tip.rotation.x = PI / 2.0
		tip.position = Vector3(0, 0, 2.0)
		pivot.add_child(tip)
		var b: Vector3 = engine.base(i)
		root.position = b
		var fw: Vector3 = engine.forward(i)
		root.rotation.y = atan2(fw.x, fw.z)
		var flare := MeshInstance3D.new()   # a flare up: a glowing ball bobbing over the tank
		var fm := SphereMesh.new()
		fm.radius = 0.28
		fm.height = 0.56
		flare.mesh = fm
		flare.material_override = _mat(Color("ff7ad8"), 0.3, 0.0, true)
		flare.position = Vector3(0, 3.4, 0)
		flare.visible = false
		root.add_child(flare)
		var gf := graffiti(int(engine.tanks[i].get("graffiti", 0)))
		if str(gf.text) != "":
			for sx in [-1.0, 1.0]:
				var l := Label3D.new()   # sprayed on the hull side, read from outside
				l.text = TranslationServer.translate(str(gf.text))
				l.font_size = 64
				l.pixel_size = 0.0045
				l.outline_size = 14
				l.modulate = gf.color if not voodoo else Color("39ff88")
				l.outline_modulate = Color(0, 0, 0, 0.85)
				l.position = Vector3(sx * ((hl.x - 0.3) / 2.0 + 0.01), engine.TRACK_H + hl.y / 2.0, 0)
				l.rotation.y = sx * PI / 2.0
				root.add_child(l)
		var fg := flag(int(engine.tanks[i].get("flag", 0)))
		var flag_node: Node3D = null
		if str(fg.kind) != "":
			var pole := _cyl(0.035, 0.035, 2.2, Color(0.75, 0.75, 0.72))
			pole.position = Vector3(-hl.x / 2.0 + 0.45, engine.TRACK_H + hl.y + 1.1, -hl.z / 2.0 + 0.35)
			root.add_child(pole)
			flag_node = Node3D.new()
			flag_node.position = pole.position + Vector3(0, 0.75, 0)
			root.add_child(flag_node)
			var cols: Array = fg.cols
			var fw2 := 0.9
			var fh := 0.6
			match str(fg.kind):
				"h":
					for k in cols.size():
						_box(flag_node, Vector3(0.02, fh / cols.size(), fw2), Vector3(0, fh / 2.0 - (k + 0.5) * fh / cols.size(), -fw2 / 2.0), cols[k], 0.9, 0.0)
				"v":
					for k in cols.size():
						_box(flag_node, Vector3(0.02, fh, fw2 / cols.size()), Vector3(0, 0, -(k + 0.5) * fw2 / cols.size()), cols[k], 0.9, 0.0)
				"check":
					for a in 4:
						for b2 in 3:
							_box(flag_node, Vector3(0.02, fh / 3.0, fw2 / 4.0), Vector3(0, fh / 2.0 - (b2 + 0.5) * fh / 3.0, -(a + 0.5) * fw2 / 4.0), cols[(a + b2) % 2], 0.9, 0.0)
		tank_nodes.append([root, turret, pivot, flare, flag_node])

# ---------- per frame ----------

## st: "view" (whose tank the camera sits behind), "aiming" (tank aiming or -1),
## "chase" (follow the shell), "winner", "guide" (draw the aim guide).
func tick(delta: float, st: Dictionary) -> void:
	_time += delta
	sky_mat.set_shader_parameter("wind", Vector2(0.01, 0.004) + engine.wind * 0.01)
	for i in tank_nodes.size():
		var tn: Array = tank_nodes[i]
		var root: Node3D = tn[0]
		var turret: Node3D = tn[1]
		var pivot: Node3D = tn[2]
		root.visible = engine.tanks[i].hp > 0 or fmod(_time, 0.3) < 0.15
		if tn.size() > 3:
			(tn[3] as Node3D).visible = int(engine.tanks[i].get("flare_up", 0)) == 1
			(tn[3] as Node3D).position.y = 3.4 + sin(_time * 3.0 + i) * 0.25
		if tn.size() > 4 and tn[4] != null:
			(tn[4] as Node3D).rotation.y = sin(_time * 2.3 + i * 1.7) * 0.25 + engine.wind.x * 0.1
		turret.rotation.y = lerp_angle(turret.rotation.y, -deg_to_rad(engine.yaw_of(i)), minf(1.0, delta * 10.0))
		pivot.rotation.x = lerp_angle(pivot.rotation.x, -deg_to_rad(engine.angle_of(i)), minf(1.0, delta * 10.0))
		if engine.tanks[i].hp <= 0:
			turret.position.y = engine.TURRET_Y - 0.2 + 0.3
			turret.rotation.z = 0.5
	if not engine.shot.is_empty():
		var s: Dictionary = engine.shot
		shell_node.visible = true
		shell_node.position = s.p
		chase_p = s.p
		var hv := Vector3(s.v.x, 0, s.v.z)
		if hv.length() > 0.5:
			chase_dir = hv.normalized()
		_draw_trail(s.trail, s.p)
	else:
		shell_node.visible = false
		trail_mesh.clear_surfaces()
	_draw_guide(st)
	_tick_drone(delta)
	for f in fx:
		f[1] += delta
		var node: Node3D = f[0]
		var k: float = f[1] / f[2]
		node.scale = Vector3.ONE * (0.3 + k * 1.7)
		var mat: StandardMaterial3D = (node as MeshInstance3D).material_override
		mat.albedo_color.a = 1.0 - k
	for f in fx.filter(func(f): return f[1] >= f[2]):
		(f[0] as Node3D).queue_free()
	fx = fx.filter(func(f): return f[1] < f[2])
	shake = maxf(0.0, shake - delta * 2.0)
	_camera(delta, st)

func _draw_trail(pts: Array, head: Vector3) -> void:
	trail_mesh.clear_surfaces()
	var all: Array = pts.duplicate()
	all.append(head)
	if all.size() < 2:
		return
	var eye := cam.global_position
	var base_col := Color(1.0, 0.85, 0.55) if not voodoo else Color(0.2, 1.0, 0.6)
	trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := all.size()
	for k in n:
		var p: Vector3 = all[k]
		var along := ((all[mini(k + 1, n - 1)] as Vector3) - (all[maxi(k - 1, 0)] as Vector3)).normalized()
		var side := along.cross((eye - p).normalized()).normalized()
		var a := float(k) / (n - 1)
		var w := 0.04 + a * a * 0.12
		trail_mesh.surface_set_color(Color(base_col, a * 0.9))
		trail_mesh.surface_add_vertex(p + side * w)
		trail_mesh.surface_set_color(Color(base_col, a * 0.9))
		trail_mesh.surface_add_vertex(p - side * w)
	trail_mesh.surface_end()

## While aiming: the first stretch of the shell's arc (no wind), striped; plus
## the previous shot's whole flight, see-through, to correct from.
func _draw_guide(st: Dictionary) -> void:
	guide_mesh.clear_surfaces()
	var i: int = st.get("aiming", -1)
	if i < 0:
		return
	var eye := cam.global_position
	guide_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var ghost: Dictionary = engine.last[i]
	if not ghost.is_empty():
		var g: PackedVector3Array = ghost.pts
		for k in g.size() - 1:
			_seg(g[k], g[k + 1], eye, 0.05, Color(1, 1, 1, 0.3))
	if st.get("guide", true):
		var w: int = engine.tanks[i].weapon
		var wpn: Dictionary = engine.WEAPONS[w]
		var v: Vector3 = engine.direction(i, engine.yaw_of(i), engine.angle_of(i)) * float(wpn.speed)
		var p0: Vector3 = engine.muzzle(i)
		var prev := p0
		for k in range(1, 24):
			var t := k * 0.035
			var p := p0 + v * t + Vector3(0, -0.5 * float(wpn.g) * t * t, 0)
			var fade := 1.0 - float(k) / 24.0
			var col := Color(1, 1, 1, fade) if k % 2 == 0 else Color(1.0, 0.8, 0.3, fade)
			if voodoo:
				col = Color(0.2, 1.0, 0.6, fade) if k % 2 == 0 else Color(1.0, 0.17, 0.84, fade)
			_seg(prev, p, eye, 0.07, col)
			prev = p
	guide_mesh.surface_end()

func _seg(a: Vector3, b: Vector3, eye: Vector3, w: float, col: Color) -> void:
	var side := (b - a).cross((eye - a).normalized()).normalized() * w
	for p in [a - side, a + side, b + side, a - side, b + side, b - side]:
		guide_mesh.surface_set_color(col)
		guide_mesh.surface_add_vertex(p)

## A burst: a bright flash and a dust / smoke ball that grow and fade.
func burst(p: Vector3, big: bool) -> void:
	for k in 2:
		var n := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = (1.4 if big else 0.9) * (1.0 if k == 0 else 1.8)
		sm.height = sm.radius * 2.0
		n.mesh = sm
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.0, 0.75, 0.3) if k == 0 else Color(0.35, 0.3, 0.25, 0.8)
		if voodoo:
			m.albedo_color = Color(0.2, 1.0, 0.6) if k == 0 else Color(0.5, 0.2, 0.8, 0.8)
		n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.position = p + Vector3(0, 0.3 * k, 0)
		add_child(n)
		fx.append([n, 0.0, 0.35 if k == 0 else 1.1])
	shake = 1.0 if big else 0.5

# ---------- the UAV ----------

## A small quad-rotor drone: body, four arms, rotor discs, a red light.
func _build_drone() -> void:
	drone_node = Node3D.new()
	drone_node.visible = false
	add_child(drone_node)
	_box(drone_node, Vector3(0.5, 0.16, 0.5), Vector3.ZERO, Color(0.2, 0.22, 0.25), 0.5, 0.5)
	for k in 4:
		var a := PI / 4.0 + k * PI / 2.0
		var arm := _box(drone_node, Vector3(0.08, 0.05, 0.6), Vector3(cos(a), 0, sin(a)) * 0.3, Color(0.15, 0.15, 0.15))
		arm.rotation.y = -a + PI / 2.0
		var rotor := _cyl(0.24, 0.24, 0.02, Color(0.8, 0.85, 0.9))
		rotor.position = Vector3(cos(a), 0, sin(a)) * 0.58 + Vector3(0, 0.08, 0)
		drone_node.add_child(rotor)
	var eye := MeshInstance3D.new()
	var em := SphereMesh.new()
	em.radius = 0.07
	em.height = 0.14
	eye.mesh = em
	eye.material_override = _mat(Color("ff3a3a"), 0.3, 0.0, true)
	eye.position = Vector3(0, -0.08, 0.25)
	drone_node.add_child(eye)

## Starts the drone's flight from tank a over tank b (DRONE_TIME seconds).
func fly_drone(a: int, b: int) -> void:
	drone_from = engine.base(a) + Vector3(0, 3.0, 0)
	drone_to = engine.base(b) + Vector3(0, 3.2, 0)
	drone_t = 0.0
	drone_node.visible = true

func _tick_drone(delta: float) -> void:
	if drone_t < 0.0:
		return
	drone_t += delta
	var k := clampf(drone_t / DRONE_TIME, 0.0, 1.0)
	drone_node.position = drone_from.lerp(drone_to, k) + Vector3(0, sin(k * PI) * 6.0, 0)
	var d := drone_to - drone_from
	drone_node.rotation = Vector3(0.25, atan2(d.x, d.z), sin(_time * 9.0) * 0.06)
	if drone_t >= DRONE_TIME:
		drone_t = -1.0
		drone_node.visible = false

## Where the drone is now (the camera watches it).
func drone_pos() -> Vector3:
	return drone_node.position

# ---------- camera ----------

func _behind(i: int, aiming: bool) -> Array:
	var b: Vector3 = engine.base(i)
	var fw: Vector3 = engine.direction(i, engine.yaw_of(i) * 0.9, 0.0) if aiming else engine.forward(i)
	var right := fw.cross(Vector3.UP).normalized()
	var pos := b + Vector3(0, 5.6, 0) - fw * 12.5 + right * 1.6
	var look := b + Vector3(0, 1.3, 0) + fw * 24.0
	return [pos, look]

func _camera(delta: float, st: Dictionary) -> void:
	var view: int = st.get("view", 0)
	var aiming: bool = st.get("aiming", -1) == view
	var want: Array = _behind(view, aiming)
	var k := minf(1.0, delta * 5.0)
	var winner: int = st.get("winner", -1)
	if st.get("chase", false) and chase_dir != Vector3.ZERO:
		var side := chase_dir.cross(Vector3.UP).normalized()
		want = [chase_p - chase_dir * 6.0 + Vector3(0, 2.6, 0) + side * 1.0, chase_p + chase_dir * 8.0 + Vector3(0, -0.8, 0)]
		k = minf(1.0, delta * 6.0)
	elif winner >= 0:
		var wb: Vector3 = engine.base(winner)
		var a := _time * 0.3
		want = [wb + Vector3(cos(a) * 9.0, 4.0, sin(a) * 9.0), wb + Vector3(0, 1.2, 0)]
		k = minf(1.0, delta * 2.0)
	cam_pos = cam_pos.lerp(want[0], k)
	cam_look = cam_look.lerp(want[1], k)
	var jolt := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.15
	cam.position = cam_pos + jolt
	if cam_pos.distance_to(cam_look) > 0.01:
		cam.look_at(cam_look + jolt, Vector3.UP)

func snap_camera(view: int) -> void:
	var w := _behind(view, false)
	cam_pos = w[0]
	cam_look = w[1]
	cam.position = cam_pos
	cam.look_at(cam_look, Vector3.UP)

func screen_of(p: Vector3):
	if cam.is_position_behind(p):
		return null
	return cam.unproject_position(p)
