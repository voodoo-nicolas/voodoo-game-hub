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
var fx: Array = []             # {"n", "age", "life", "kind", ...} (see burst())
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
	cam.fov = 58.0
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
	if _tank_look:
		# Weathered paint (realism pass, 2026-12-09): a mottled noise over every part.
		m.albedo_texture = _noise_tex("metal")
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(0.7, 0.7, 0.7)
		m.normal_enabled = true
		m.normal_texture = _noise_tex("metal_n")
		m.normal_scale = 0.35
		m.metallic = maxf(m.metallic, 0.25)
		m.roughness = minf(m.roughness, 0.7)
		# Tanks stand out from the land (owner 2026-12-09): a bright rim and a dark outline.
		m.rim_enabled = true
		m.rim = 0.7
		m.rim_tint = 0.4
		var ol := StandardMaterial3D.new()
		ol.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ol.cull_mode = BaseMaterial3D.CULL_FRONT
		ol.grow = true
		ol.grow_amount = 0.022
		ol.albedo_color = Color(0.04, 0.04, 0.05) if not voodoo else Color(0.9, 0.3, 1.0)
		m.next_pass = ol
	return m

var _tank_look := false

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
	env.fog_density = 0.0022   # was 0.006: washed the far tank out (owner screenshot 2026-12-09)
	env.fog_sky_affect = 0.0
	# Glow loses the Vulkan device on older Adreno drivers (Adreno 618 / Galaxy A52,
	# 2020 driver: the app dies ~10 s into play, 2026-12-06), so those phones go without it.
	var gpu_name := RenderingServer.get_video_adapter_name()
	env.glow_enabled = not ("Adreno" in gpu_name and gpu_name.to_int() < 700)
	env.glow_intensity = 0.5
	env.glow_hdr_threshold = 1.3   # only real lights glow, not the bright grass
	# More contrast and colour (owner 2026-12-09: "more contrast was needed").
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.18
	env.adjustment_saturation = 1.25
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
	env.ambient_light_energy = 0.45 if voodoo else 0.5   # was 0.85: flat, shadowless look
	sun.light_color = mood.sun
	sun.light_energy = 0.6 if voodoo else 1.7
	sun.look_at_from_position(Vector3.ZERO, Vector3(-0.4, -0.75, 0.5).normalized(), Vector3.UP)
	if level:
		level.queue_free()
	level = Node3D.new()
	add_child(level)
	var r := RandomNumberGenerator.new()
	r.seed = int(engine.seed_)
	_build_land(r)
	_build_cover(r)
	for b in engine.blocks:
		match str(b.kind):
			"wall":   # a dry-stone wall: a short pile of stones, no straight edges
				for k in 3:
					var off := (k - 1) * float(b.r) * 0.7
					var side: Vector3 = engine.forward(0).cross(Vector3.UP).normalized()
					var st := _rock(r, Vector3(b.r * 0.75, b.top * (0.55 if k != 1 else 0.6), b.r * 0.6), mood.rock)
					var gp := Vector3(b.x, 0, b.z) + side * off
					st.position = gp + Vector3(0, engine.ground_h(gp.x, gp.z) + b.top * 0.42, 0)
					level.add_child(st)
			"ridge":
				var rg := _rock(r, Vector3(b.r * 1.15, b.top * 0.62, b.r * 1.05), (mood.rock as Color).lerp(mood.dirt, 0.35))
				rg.position = Vector3(b.x, engine.ground_h(b.x, b.z) + b.top * 0.4, b.z)
				level.add_child(rg)
			_:
				var rk := _rock(r, Vector3(b.r * 1.05, b.top * 0.6, b.r * 1.05), mood.rock)
				rk.position = Vector3(b.x, engine.ground_h(b.x, b.z) + b.top * 0.42, b.z)
				level.add_child(rk)
	# Scenery: far hills, trees and bushes (never on the tanks' hills or the line of fire).
	var mid: Vector3 = (engine.base(0) + engine.base(1)) / 2.0
	for k in 30:
		var a := r.randf() * TAU
		var d := r.randf_range(140.0, 200.0)
		var hill := _rock(r, Vector3(r.randf_range(14.0, 28.0), r.randf_range(6.0, 14.0), r.randf_range(14.0, 28.0)), (mood.grass as Color).darkened(r.randf_range(0.05, 0.25)), 0.35)
		hill.scale *= 1.6
		hill.position = Vector3(mid.x + cos(a) * d, -3.0, mid.z + sin(a) * d)
		level.add_child(hill)
	var t0: Vector3 = engine.base(0)
	var t1: Vector3 = engine.base(1)
	for k in 160:
		var p := Vector3(mid.x + r.randf_range(-75, 75), 0, r.randf_range(-30, t1.z + 30.0))
		var near := false
		for h in engine.hills:
			if Vector2(p.x - h.x, p.z - h.z).length() < h.r + 2.5:
				near = true
		var seg := Geometry3D.get_closest_point_to_segment(Vector3(p.x, 0, p.z), Vector3(t0.x, 0, t0.z), Vector3(t1.x, 0, t1.z))
		var tree := k % 3 == 0
		if near or (tree and seg.distance_to(Vector3(p.x, 0, p.z)) < 12.0):
			continue
		p.y = engine.ground_h(p.x, p.z)
		if tree:
			_tree(r, p)
		else:
			var bush := _rock(r, Vector3.ONE * r.randf_range(0.5, 1.1), (mood.grass as Color).darkened(r.randf_range(0.15, 0.35)), 0.25, 1)
			bush.position = p + Vector3(0, 0.25, 0)
			level.add_child(bush)
	_build_tanks()

## The valley as one mesh: heights from engine.ground_h(), grass shaded by noise,
## bare dirt on slopes and round the hilltops.
func _build_land(r: RandomNumberGenerator) -> void:
	var c0 := Vector3((engine.hills[0].x + engine.hills[1].x) / 2.0, 0, (engine.hills[0].z + engine.hills[1].z) / 2.0)
	var n := 160
	var step := 2.0
	var h0 := -n * step / 2.0
	var hs := PackedFloat32Array()
	hs.resize((n + 1) * (n + 1))
	for zi in n + 1:
		for xi in n + 1:
			hs[zi * (n + 1) + xi] = engine.ground_h(c0.x + h0 + xi * step, c0.z + h0 + zi * step)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var grass: Color = mood.grass
	var dirt: Color = mood.dirt
	for zi in n + 1:
		for xi in n + 1:
			var x := c0.x + h0 + xi * step
			var z := c0.z + h0 + zi * step
			var y: float = hs[zi * (n + 1) + xi]
			var hl: float = hs[zi * (n + 1) + maxi(xi - 1, 0)]
			var hr: float = hs[zi * (n + 1) + mini(xi + 1, n)]
			var hd: float = hs[maxi(zi - 1, 0) * (n + 1) + xi]
			var hu: float = hs[mini(zi + 1, n) * (n + 1) + xi]
			var nv := Vector3(hl - hr, 2.0 * step, hd - hu).normalized()
			verts.append(Vector3(x, y, z))
			norms.append(nv)
			var tint: float = engine._vnoise(x * 0.35, z * 0.35, 5)
			var col := grass.darkened(0.18 * tint).lightened(0.08 * engine._vnoise(x * 0.9, z * 0.9, 6))
			var bare := clampf((0.985 - nv.y) * 9.0, 0.0, 1.0)
			for hh in engine.hills:
				var d := Vector2(x - hh.x, z - hh.z).length()
				bare = maxf(bare, clampf(1.0 - absf(d - float(hh.r)) / 1.6, 0.0, 1.0) * 0.7)
			bare = maxf(bare, clampf((engine._vnoise(x * 0.12, z * 0.12, 7) - 0.72) * 4.0, 0.0, 0.8))
			# a winding dirt track along the valley, and hollows darker / crests sunlit
			var tx := x - _track_x(z)
			bare = maxf(bare, clampf(1.0 - absf(tx) / 1.6, 0.0, 1.0) * 0.85)
			var shade := clampf(y * 0.08, -0.15, 0.15)
			var c2 := col.lerp(dirt, bare)
			cols.append(c2.lightened(shade) if shade > 0.0 else c2.darkened(-shade))
	var idx := PackedInt32Array()
	for zi in n:
		for xi in n:
			var a := zi * (n + 1) + xi
			idx.append_array([a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var land := MeshInstance3D.new()
	land.mesh = am
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = _noise_tex("ground")   # grass / soil mottling over the vertex colours
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.12, 0.12, 0.12)
	m.normal_enabled = true
	m.normal_texture = _noise_tex("ground_n")
	m.normal_scale = 0.8
	land.material_override = m
	level.add_child(land)

## Where the dirt track runs at depth z (a lazy S down the valley).
func _track_x(z: float) -> float:
	var x0: float = engine.hills[0].x
	var x1: float = engine.hills[1].x
	var z1: float = maxf(1.0, engine.hills[1].z)
	var u := z / z1
	return lerpf(x0, x1, u) + sin(u * 5.0 + float(engine.seed_ % 7)) * 9.0 + 6.0

## Grass tufts and pebbles over the whole valley: two MultiMeshes (two draw calls).
func _build_cover(r: RandomNumberGenerator) -> void:
	var blade := PrismMesh.new()
	blade.size = Vector3(0.18, 0.55, 0.04)
	var pebble := SphereMesh.new()
	pebble.radius = 0.16
	pebble.height = 0.18
	pebble.radial_segments = 6
	pebble.rings = 3
	var mid: Vector3 = (engine.base(0) + engine.base(1)) / 2.0
	for kind in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = blade if kind == 0 else pebble
		var count := 3500 if kind == 0 else 500
		mm.instance_count = count
		var base_col: Color = (mood.grass as Color) if kind == 0 else (mood.rock as Color)
		for k in count:
			var x := mid.x + r.randf_range(-90.0, 90.0)
			var z := r.randf_range(-35.0, float(engine.hills[1].z) + 35.0)
			var y: float = engine.ground_h(x, z)
			var b := Basis(Vector3.UP, r.randf() * TAU)
			var sc := r.randf_range(0.7, 1.6)
			if kind == 0:
				b = b * Basis(Vector3.RIGHT, r.randf_range(-0.3, 0.3))
				b = b.scaled(Vector3(sc, sc * r.randf_range(0.8, 1.5), sc))
			else:
				b = b.scaled(Vector3(sc, sc * 0.6, sc * r.randf_range(0.7, 1.3)))
			mm.set_instance_transform(k, Transform3D(b, Vector3(x, y + (0.2 * sc if kind == 0 else 0.03), z)))
			var tint := r.randf_range(-0.2, 0.2)
			mm.set_instance_color(k, base_col.lightened(tint) if tint > 0.0 else base_col.darkened(-tint))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 1.0
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		level.add_child(mi)

## A lumpy, faceted stone (or bush / far hill): a sphere pushed in and out by noise.
## size = radii (x, y, z); lump = how bumpy.
func _rock(r: RandomNumberGenerator, size: Vector3, col: Color, lump := 0.3, detail := 2) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radial_segments = 10 if detail >= 2 else 7
	sm.rings = 6 if detail >= 2 else 4
	var arrs := sm.get_mesh_arrays()
	var vs: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
	var ph := Vector3(r.randf() * 50.0, r.randf() * 50.0, r.randf() * 50.0)
	for k in vs.size():
		var v: Vector3 = vs[k]
		var dir := v.normalized() if v.length() > 0.001 else Vector3.UP
		var q := dir * 2.3 + ph
		var bump := sin(q.x * 1.7 + q.y) * sin(q.y * 1.3 + q.z) * sin(q.z * 1.9 + q.x)
		vs[k] = dir * (1.0 + bump * lump) * 1.0
	arrs[Mesh.ARRAY_VERTEX] = vs
	var st := SurfaceTool.new()
	st.create_from_arrays(arrs)
	st.deindex()
	st.set_smooth_group(-1)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.scale = size
	mi.rotation.y = r.randf() * TAU
	var rm := _mat(col, 1.0)
	rm.normal_enabled = true
	rm.normal_texture = _noise_tex("ground_n")
	rm.uv1_triplanar = true
	rm.uv1_scale = Vector3(0.6, 0.6, 0.6)
	rm.albedo_texture = _noise_tex("ground")
	mi.material_override = rm
	return mi

## A low-poly tree: a trunk and two lumpy crowns.
func _tree(r: RandomNumberGenerator, p: Vector3) -> void:
	var hgt := r.randf_range(2.6, 4.2)
	var trunk := _cyl(0.12, 0.22, hgt * 0.5, Color("5a4030") if not voodoo else Color("2a1840"))
	trunk.position = p + Vector3(0, hgt * 0.25, 0)
	level.add_child(trunk)
	var leaf: Color = (mood.grass as Color).darkened(r.randf_range(0.2, 0.4))
	for k in 2:
		var cr := _rock(r, Vector3(1.2, 1.1, 1.2) * hgt * (0.38 - k * 0.1), leaf.lightened(k * 0.06), 0.22, 1)
		cr.position = p + Vector3(0, hgt * (0.62 + k * 0.25), 0)
		level.add_child(cr)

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
	_tank_look = true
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
		for sx in [-1.0, 1.0]:
			var tx: float = sx * (hl.x / 2.0 - 0.1)
			for e in [-1.0, 1.0]:   # drive sprocket / idler: bigger wheels at the track ends
				var sp := _cyl(0.3, 0.3, 0.6, Color(0.2, 0.2, 0.21))
				sp.rotation.z = PI / 2.0
				sp.position = Vector3(tx, 0.3, e * (hl.z / 2.0 - 0.05))
				root.add_child(sp)
			for l in 14:   # tread links along the top of the track
				_box(root, Vector3(0.58, 0.05, 0.1), Vector3(tx, engine.TRACK_H + 0.01, -hl.z / 2.0 + 0.1 + l * (hl.z - 0.2) / 13.0), Color(0.08, 0.08, 0.08), 0.9, 0.4)
			var skirt := _box(root, Vector3(0.06, 0.26, hl.z - 0.3), Vector3(sx * (hl.x / 2.0 + 0.2), engine.TRACK_H - 0.05, 0), body.darkened(0.08))
			skirt.rotation.z = sx * 0.12
			var light := MeshInstance3D.new()   # headlight
			var lm := SphereMesh.new()
			lm.radius = 0.09
			lm.height = 0.18
			light.mesh = lm
			light.material_override = _mat(Color("fff2c0"), 0.2, 0.0, true)
			light.position = Vector3(sx * 0.75, engine.TRACK_H + hl.y * 0.75, hl.z / 2.0 + 0.05)
			root.add_child(light)
			_box(root, Vector3(0.3, 0.42, 0.18), Vector3(sx * 0.55, engine.TRACK_H + hl.y * 0.6, -hl.z / 2.0 - 0.1), Color("4a4a30") if not voodoo else Color("2a1840"), 0.8, 0.1)   # jerrycans
		var glacis := _box(root, Vector3(hl.x - 0.3, 0.12, 0.9), Vector3(0, engine.TRACK_H + hl.y * 0.55, hl.z / 2.0 + 0.25), body.lightened(0.08))
		glacis.rotation.x = 0.9   # sloped front armour
		for sx in [-1.0, 1.0]:
			_box(root, Vector3(0.62, 0.08, hl.z + 0.3), Vector3(sx * (hl.x / 2.0 - 0.1), engine.TRACK_H + 0.04, 0), body.darkened(0.15))   # track guards
			var band := _box(root, Vector3(0.04, 0.12, hl.z * 0.8), Vector3(sx * ((hl.x - 0.3) / 2.0 + 0.02), engine.TRACK_H + hl.y * 0.85, 0), trim)
			band.material_override = _mat(trim, 0.4, 0.0, true)   # glowing team stripe on each side
			var ex := _cyl(0.08, 0.08, 0.3, Color(0.15, 0.15, 0.15))
			ex.position = Vector3(sx * 0.6, engine.TRACK_H + hl.y + 0.1, -hl.z / 2.0 + 0.2)
			root.add_child(ex)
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
		var stripe := _cyl(engine.TURRET_R + 0.12, engine.TURRET_R + 0.12, 0.14, trim)
		stripe.position = Vector3(0, -0.05, 0)
		stripe.material_override = _mat(trim, 0.4, 0.0, true)
		turret.add_child(stripe)
		var hatch := _cyl(0.22, 0.24, 0.12, body.darkened(0.1))
		hatch.position = Vector3(-0.2, engine.TURRET_R * 0.68, -0.15)
		turret.add_child(hatch)
		_box(turret, Vector3(0.55, 0.42, 0.3), Vector3(0, 0.22, engine.TURRET_R + 0.02), body.darkened(0.12))   # gun mantlet
		var mg := _cyl(0.035, 0.035, 0.6, Color(0.1, 0.1, 0.1))   # roof machine gun
		mg.rotation.x = PI / 2.0
		mg.position = Vector3(0.25, engine.TURRET_R * 0.78, 0.15)
		turret.add_child(mg)
		var ant := _cyl(0.012, 0.02, 1.6, Color(0.15, 0.15, 0.15))   # whip antenna
		ant.position = Vector3(0.3, engine.TURRET_R + 0.7, -0.35)
		turret.add_child(ant)
		for sx in [-1.0, 1.0]:   # smoke dischargers
			for k in 2:
				var sd := _cyl(0.05, 0.05, 0.2, Color(0.2, 0.2, 0.2))
				sd.rotation.x = -0.6
				sd.position = Vector3(sx * (engine.TURRET_R - 0.05), 0.2 + k * 0.12, engine.TURRET_R * 0.4)
				turret.add_child(sd)
		var pivot := Node3D.new()
		pivot.position = Vector3(0, 0.25, 0.3)
		turret.add_child(pivot)
		var barrel := _cyl(0.1, 0.12, 2.0, body.darkened(0.3))
		barrel.rotation.x = PI / 2.0
		barrel.position = Vector3(0, 0, 1.0)
		pivot.add_child(barrel)
		var tip := _cyl(0.17, 0.17, 0.34, Color(0.1, 0.1, 0.1))   # muzzle brake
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
	_tank_look = false
	damage_fx.clear()
	for i in 2:   # a hurt tank smokes (more as it weakens), a badly hurt one burns too
		var root2: Node3D = tank_nodes[i][0]
		var sm := _emit(Vector3.ZERO, {"tex": _tex("puff"), "amount": 18, "life": 3.0, "dir": Vector3.UP, "spread": 15.0, "vel": [1.2, 2.4],
			"scale": [0.7, 1.2], "grow": 3.0, "ramp": [Color(0.1, 0.09, 0.08, 0.0), Color(0.12, 0.11, 0.1, 0.75), Color(0.4, 0.38, 0.36, 0.0)], "grav": Vector3(0, 0.4, 0), "explode": 0.0})
		var fl := _emit(Vector3.ZERO, {"tex": _tex("puff"), "add": true, "amount": 14, "life": 0.6, "dir": Vector3.UP, "spread": 20.0, "vel": [1.0, 2.5],
			"scale": [0.5, 0.9], "sphere": 0.3, "ramp": [Color(1, 0.8, 0.4, 1), Color(1, 0.35, 0.08, 0.7), Color(0.2, 0.05, 0, 0)], "grav": Vector3(0, 1.5, 0), "explode": 0.0})
		for e in [sm, fl]:
			fx = fx.filter(func(f): return f.n != e)   # these stay: not timed effects
			(e as CPUParticles3D).one_shot = false
			(e as CPUParticles3D).emitting = false
			e.reparent(root2, false)
			e.position = Vector3(-0.4, engine.TRACK_H + engine.HULL.y + 0.3, -0.6)
		damage_fx.append([sm, fl])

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
		recoil[i] = maxf(0.0, recoil[i] - delta * 2.5)
		if i < damage_fx.size():
			var hpk: float = float(engine.tanks[i].hp) / float(engine.tanks[i].get("max", engine.MAX_HP))
			var smk: CPUParticles3D = damage_fx[i][0]
			var fir: CPUParticles3D = damage_fx[i][1]
			if smk.emitting != (hpk < 0.65):
				smk.emitting = hpk < 0.65
			if fir.emitting != (hpk < 0.3):
				fir.emitting = hpk < 0.3
		var rk: float = recoil[i] * recoil[i]
		pivot.position.z = 0.3 - rk * 0.4          # the barrel kicks back
		root.rotation.x = -rk * 0.07                # the hull rocks on its tracks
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
	_tick_fx(delta)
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
		var g: float = float(wpn.g)
		# Owner 2026-12-10: "no idea how far it's going to go" -- the dashed arc now runs all the
		# way down to the ground with a landing ring (still no wind: that part is up to you).
		var land := p0
		var n_seg := 0
		var t := 0.0
		while n_seg < 160:
			t += 0.06
			n_seg += 1
			var p := p0 + v * t + Vector3(0, -0.5 * g * t * t, 0)
			var hit: bool = p.y <= engine.ground_h(p.x, p.z) + 0.1 and t > 0.2
			var fade := clampf(1.0 - float(n_seg) / 200.0, 0.35, 1.0)
			var col := Color(1, 1, 1, fade) if n_seg % 2 == 0 else Color(1.0, 0.8, 0.3, fade)
			if voodoo:
				col = Color(0.2, 1.0, 0.6, fade) if n_seg % 2 == 0 else Color(1.0, 0.17, 0.84, fade)
			_seg(prev, p, eye, 0.07, col)
			prev = p
			land = p
			if hit or absf(p.x) > 140.0 or p.z > 200.0:
				break
		var rr := 2.2 * float(wpn.splash) + 0.6
		var ring_col := Color(1.0, 0.85, 0.3, 0.9) if not voodoo else Color(0.2, 1.0, 0.6, 0.9)
		var gy: float = engine.ground_h(land.x, land.z) + 0.15
		for k in 24:
			var a0 := TAU * k / 24.0
			var a1 := TAU * (k + 1) / 24.0
			if k % 2 == 0:
				_seg(Vector3(land.x + cos(a0) * rr, gy, land.z + sin(a0) * rr), Vector3(land.x + cos(a1) * rr, gy, land.z + sin(a1) * rr), eye, 0.12, ring_col)
		_seg(Vector3(land.x - rr * 0.5, gy, land.z), Vector3(land.x + rr * 0.5, gy, land.z), eye, 0.1, ring_col)
		_seg(Vector3(land.x, gy, land.z - rr * 0.5), Vector3(land.x, gy, land.z + rr * 0.5), eye, 0.1, ring_col)
	guide_mesh.surface_end()

func _seg(a: Vector3, b: Vector3, eye: Vector3, w: float, col: Color) -> void:
	w = maxf(w, a.distance_to(eye) * w * 0.04)   # about the same thickness on screen near and far (owner 2026-12-10: the preview was not visible)
	var side := (b - a).cross((eye - a).normalized()).normalized() * w
	for p in [a - side, a + side, b + side, a - side, b + side, b - side]:
		guide_mesh.surface_set_color(col)
		guide_mesh.surface_add_vertex(p)

var recoil := [0.0, 0.0]
var damage_fx: Array = []   # per tank: [smoke, fire] emitters

## Tank i fires: recoil, a muzzle flash, a cone of gun smoke and dust kicked up round the tank.
func fire_fx(i: int) -> void:
	recoil[i] = 1.0
	var mp: Vector3 = engine.muzzle(i)
	var dv: Vector3 = engine.direction(i, engine.yaw_of(i), engine.angle_of(i))
	var flash := Color(1.0, 0.8, 0.4) if not voodoo else Color(0.3, 1.0, 0.6)
	_emit(mp, {"tex": _tex("soft"), "add": true, "amount": 10, "life": 0.18, "dir": dv, "spread": 25.0, "vel": [2.0, 8.0],
		"scale": [0.8, 1.6], "ramp": [Color(1, 1, 0.9, 1), flash, Color(flash, 0)], "grav": Vector3.ZERO})
	_emit(mp, {"tex": _tex("puff"), "amount": 14, "life": 1.8, "dir": dv, "spread": 30.0, "vel": [1.5, 6.0], "damp": 3.0,
		"scale": [0.9, 1.8], "grow": 2.5, "ramp": [Color(0.75, 0.72, 0.68, 0.55), Color(0.6, 0.58, 0.55, 0.0)], "grav": Vector3(0, 0.6, 0)})
	var b: Vector3 = engine.base(i)
	_emit(b + Vector3(0, 0.3, 0), {"tex": _tex("puff"), "amount": 16, "life": 1.4, "dir": Vector3.UP, "spread": 90.0, "vel": [1.0, 3.0], "damp": 2.0,
		"box": Vector3(1.8, 0.1, 2.0), "scale": [0.8, 1.4], "grow": 2.0, "ramp": [Color((mood.dirt as Color).lightened(0.25), 0.45), Color((mood.dirt as Color).lightened(0.3), 0.0)], "grav": Vector3(0, 0.2, 0)})
	shake = maxf(shake, 0.35)

## An explosion (owner 2026-12-09: "more realistic: fire, smoke, dirt splatter, mud spots,
## particles"): light flash, a billowing fireball of soft sprites, sparks, clods of dirt and
## a spray of soil thrown out, a dust skirt rolling along the ground, a column of dark smoke
## drifting with the wind, and a crater with mud splatters left on the ground (decals).
func burst(p: Vector3, big: bool) -> void:
	var sc := 1.5 if big else 1.0
	var fire := Color(1.0, 0.55, 0.15) if not voodoo else Color(0.25, 1.0, 0.6)
	var dirt: Color = mood.dirt
	var w3 := Vector3(engine.wind_vec().x, 0, engine.wind_vec().z)
	var light := OmniLight3D.new()
	light.light_color = fire
	light.omni_range = 18.0 * sc
	light.light_energy = 8.0
	light.position = p + Vector3(0, 1.0, 0)
	add_child(light)
	fx.append({"n": light, "age": 0.0, "life": 0.45, "kind": "light"})
	# fireball: hot core, then orange, then sooty
	_emit(p + Vector3(0, 0.5, 0), {"tex": _tex("puff"), "add": true, "amount": int(28 * sc), "life": 0.8, "dir": Vector3.UP, "spread": 80.0,
		"vel": [2.0, 7.0 * sc], "damp": 5.0, "sphere": 0.6 * sc, "scale": [1.2 * sc, 2.4 * sc], "grow": 1.8,
		"ramp": [Color(1, 0.95, 0.75, 1), fire, Color(0.6, 0.15, 0.05, 0.6), Color(0.1, 0.05, 0.02, 0)], "grav": Vector3(0, 2.0, 0)})
	# sparks streaking out
	_emit(p + Vector3(0, 0.4, 0), {"tex": _tex("soft"), "add": true, "amount": int(36 * sc), "life": 1.0, "dir": Vector3.UP, "spread": 75.0,
		"vel": [8.0, 18.0 * sc], "scale": [0.12, 0.25], "stretch": true, "ramp": [Color(1, 0.9, 0.6, 1), Color(1, 0.5, 0.1, 0)], "grav": Vector3(0, -12, 0)})
	# clods of dirt
	_emit(p + Vector3(0, 0.3, 0), {"mesh": "clod", "col": dirt.darkened(0.25), "amount": int(30 * sc), "life": 1.6, "dir": Vector3.UP, "spread": 60.0,
		"vel": [5.0, 13.0 * sc], "scale": [0.6, 1.6], "grav": Vector3(0, -14, 0), "spin": true})
	# fine soil spray
	_emit(p + Vector3(0, 0.3, 0), {"tex": _tex("puff"), "amount": int(24 * sc), "life": 1.3, "dir": Vector3.UP, "spread": 35.0,
		"vel": [6.0, 14.0 * sc], "damp": 2.0, "scale": [0.5, 1.0], "grow": 1.8, "ramp": [Color(dirt.darkened(0.2), 0.9), Color(dirt, 0.0)], "grav": Vector3(0, -9, 0)})
	# dust skirt rolling out along the ground
	_emit(p + Vector3(0, 0.4, 0), {"tex": _tex("puff"), "amount": int(20 * sc), "life": 2.2, "dir": Vector3.UP, "spread": 88.0, "flat": true,
		"vel": [4.0, 8.0 * sc], "damp": 4.0, "scale": [1.4 * sc, 2.4 * sc], "grow": 2.2, "ramp": [Color(dirt.lightened(0.3), 0.6), Color(dirt.lightened(0.35), 0.0)], "grav": w3 * 0.3})
	# smoke column
	_emit(p + Vector3(0, 1.2, 0), {"tex": _tex("puff"), "amount": int(26 * sc), "life": 4.5, "dir": Vector3.UP, "spread": 18.0, "explode": 0.55,
		"vel": [2.0, 4.5], "damp": 0.6, "sphere": 0.8 * sc, "scale": [1.5 * sc, 2.6 * sc], "grow": 2.8,
		"ramp": [Color(0.08, 0.07, 0.06, 0.0), Color(0.1, 0.09, 0.08, 0.85) if not voodoo else Color(0.35, 0.12, 0.5, 0.8), Color(0.35, 0.33, 0.3, 0.0)], "grav": Vector3(0, 0.5, 0) + w3 * 0.5})
	_fx_ball(p + Vector3(0, 0.3, 0), 1.0 * sc, Color(1, 1, 1, 0.3), 0.3, "shock", Vector3.ZERO, 6.0)
	_marks(p, sc)
	shake = 1.2 if big else 0.6

## Draws every explosion material once, as specks beside tank 0, when the match opens: the
## first real explosion then finds its sprites made and its shaders compiled (owner on the
## phone 2026-12-13: "a little lag when the shell hits and the explosion begins").
func prewarm_fx() -> void:
	for kind in ["soft", "puff", "splat", "crater"]:
		_tex(kind)
	var p: Vector3 = engine.base(0) + Vector3(0, 0.5, 0)
	var speck := {"amount": 1, "life": 0.3, "vel": [0.0, 0.0], "scale": [0.01, 0.01], "grav": Vector3.ZERO}
	var a := speck.duplicate(); a["tex"] = _tex("puff")
	var b := speck.duplicate(); b["tex"] = _tex("puff"); b["add"] = true
	var c := speck.duplicate(); c["tex"] = _tex("soft"); c["add"] = true; c["stretch"] = true
	var d := speck.duplicate(); d["mesh"] = "clod"; d["spin"] = true
	for o in [a, b, c, d]:
		_emit(p, o)
	_fx_ball(p, 0.01, Color(1, 1, 1, 0.02), 0.3, "shock", Vector3.ZERO, 1.0)
	var light := OmniLight3D.new()
	light.omni_range = 0.5
	light.light_energy = 0.05
	light.position = p
	add_child(light)
	fx.append({"n": light, "age": 0.0, "life": 0.3, "kind": "node"})
	if level != null:
		for kind in ["crater", "splat"]:
			var dc := Decal.new()
			dc.texture_albedo = _tex(kind)
			dc.size = Vector3(0.02, 0.5, 0.02)
			dc.position = Vector3(p.x, engine.ground_h(p.x, p.z), p.z)
			dc.cull_mask = 1
			level.add_child(dc)
			fx.append({"n": dc, "age": 0.0, "life": 0.3, "kind": "node"})

## A crater and mud splatters left on the ground (Decals; the web build draws none).
func _marks(p: Vector3, sc: float) -> void:
	var gy: float = engine.ground_h(p.x, p.z)
	if absf(p.y - gy) > 1.0 or level == null:
		return
	var spots: Array = [[Vector3(p.x, gy, p.z), 3.2 * sc, "crater"]]
	for k in randi_range(4, 7):
		var a := randf() * TAU
		var d := randf_range(1.5, 4.5) * sc
		spots.append([Vector3(p.x + cos(a) * d, 0, p.z + sin(a) * d), randf_range(0.6, 1.4) * sc, "splat"])
	for sp in spots:
		var at: Vector3 = sp[0]
		at.y = engine.ground_h(at.x, at.z)
		var dc := Decal.new()
		dc.texture_albedo = _tex(str(sp[2]))
		dc.size = Vector3(sp[1], 2.0, sp[1])
		dc.modulate = Color(0.25, 0.18, 0.12) if str(sp[2]) == "splat" else Color(0.9, 0.85, 0.8)
		dc.position = at
		dc.rotation.y = randf() * TAU
		dc.cull_mask = 1
		level.add_child(dc)

## Seamless noise textures (made on a thread by Godot): "metal" / "ground" mottling,
## "metal_n" / "ground_n" bumps as normal maps.
func _noise_tex(kind: String) -> Texture2D:
	if _texs.has(kind):
		return _texs[kind]
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	var fn := FastNoiseLite.new()
	fn.seed = kind.hash()
	fn.fractal_octaves = 4
	fn.frequency = 0.02 if kind.begins_with("ground") else 0.035
	nt.noise = fn
	if kind.ends_with("_n"):
		nt.as_normal_map = true
		nt.bump_strength = 4.0 if kind.begins_with("ground") else 2.0
	else:
		var g := Gradient.new()
		g.set_color(0, Color(0.72, 0.72, 0.7) if kind == "ground" else Color(0.8, 0.79, 0.76))
		g.set_color(1, Color(1.0, 1.0, 0.98) if kind == "ground" else Color(1.0, 1.0, 1.0))
		nt.color_ramp = g
	_texs[kind] = nt
	return nt

# ---------- particles ----------

var _texs := {}

## Soft sprites made once in code: "soft" (round glow), "puff" (cloudy smoke ball),
## "splat" (irregular mud blob with droplets), "crater" (scorched pit with a lighter rim).
func _tex(kind: String) -> Texture2D:
	if _texs.has(kind):
		return _texs[kind]
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var fn := FastNoiseLite.new()
	fn.seed = kind.hash()
	fn.frequency = 0.09
	var drops: Array = []
	if kind == "splat":
		for k in 9:
			var a := randf() * TAU
			drops.append([Vector2(cos(a), sin(a)) * randf_range(0.45, 0.85), randf_range(0.05, 0.12)])
	for y in n:
		for x in n:
			var u := Vector2(x + 0.5, y + 0.5) / n * 2.0 - Vector2.ONE
			var r := u.length()
			var nz := fn.get_noise_2d(x, y) * 0.5 + 0.5
			var c := Color(1, 1, 1, 0)
			match kind:
				"soft":
					c.a = pow(clampf(1.0 - r, 0.0, 1.0), 2.0)
				"puff":
					var f := clampf(1.0 - r, 0.0, 1.0)
					c.a = clampf(f * f * (0.5 + nz * 0.9), 0.0, 1.0)
					c = Color(0.85 + nz * 0.15, 0.85 + nz * 0.15, 0.85 + nz * 0.15, c.a)
				"splat":
					var edge := 0.42 + (nz - 0.5) * 0.35
					var a2 := 1.0 if r < edge else 0.0
					for d in drops:
						if u.distance_to(d[0]) < float(d[1]):
							a2 = 1.0
					c = Color(1, 1, 1, a2 * 0.85)
				"crater":
					var e := r + (nz - 0.5) * 0.25
					var dark := clampf(1.0 - e / 0.55, 0.0, 1.0)
					var rim := clampf(1.0 - absf(e - 0.62) / 0.12, 0.0, 1.0)
					var out := clampf(1.0 - (e - 0.62) / 0.35, 0.0, 1.0) if e > 0.62 else 1.0
					c = Color(0.05, 0.04, 0.03).lerp(Color(0.45, 0.36, 0.25), rim * 0.8)
					c.a = clampf(maxf(dark, rim * 0.7) * out + (0.35 * out if e < 0.9 else 0.0), 0.0, 0.92)
			img.set_pixel(x, y, c)
	var t := ImageTexture.create_from_image(img)
	_texs[kind] = t
	return t

## One burst of particles that frees itself. o: "tex" or "mesh" ("clod"), "add" (glow),
## "amount", "life", "dir", "spread", "vel" [min, max], "damp", "sphere" / "box" (emission),
## "scale" [min, max], "grow" (end size / start), "ramp" [colours], "col", "grav",
## "stretch" (sparks), "spin", "flat" (spray sideways), "explode" (0..1, default 1).
func _emit(at: Vector3, o: Dictionary) -> CPUParticles3D:
	var pt := CPUParticles3D.new()
	pt.one_shot = true
	pt.amount = maxi(1, int(o.get("amount", 10)))
	pt.lifetime = float(o.get("life", 1.0))
	pt.explosiveness = float(o.get("explode", 1.0))
	pt.randomness = 0.5
	pt.local_coords = false
	pt.direction = o.get("dir", Vector3.UP)
	pt.spread = float(o.get("spread", 45.0))
	if o.get("flat", false):
		pt.flatness = 0.85
	var v: Array = o.get("vel", [1.0, 3.0])
	pt.initial_velocity_min = float(v[0])
	pt.initial_velocity_max = float(v[1])
	pt.damping_min = float(o.get("damp", 0.0)) * 0.6
	pt.damping_max = float(o.get("damp", 0.0))
	pt.gravity = o.get("grav", Vector3(0, -9.8, 0))
	if o.has("sphere"):
		pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		pt.emission_sphere_radius = float(o.sphere)
	elif o.has("box"):
		pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		pt.emission_box_extents = o.box
	var sc: Array = o.get("scale", [1.0, 1.0])
	pt.scale_amount_min = float(sc[0])
	pt.scale_amount_max = float(sc[1])
	var grow := float(o.get("grow", 1.0))
	var cv := Curve.new()
	if grow > 1.0:
		cv.max_value = grow
		cv.add_point(Vector2(0, 0.4))
		cv.add_point(Vector2(1, grow), 0.0, 0.0)
	else:
		cv.add_point(Vector2(0, 1))
		cv.add_point(Vector2(1, 0.6))
	pt.scale_amount_curve = cv
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	if o.has("mesh"):
		var bm := BoxMesh.new()
		bm.size = Vector3(0.22, 0.16, 0.2)
		m.albedo_color = o.get("col", Color(0.3, 0.2, 0.1))
		m.roughness = 1.0
		bm.material = m
		pt.mesh = bm
		pt.color = Color.WHITE
		if o.get("spin", false):
			pt.particle_flag_rotate_y = true
			pt.angular_velocity_min = -360.0
			pt.angular_velocity_max = 360.0
	else:
		var qm := QuadMesh.new()
		qm.size = Vector2.ONE
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.albedo_texture = o.get("tex")
		m.disable_receive_shadows = true
		if o.get("add", false):
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		if o.get("stretch", false):
			pt.particle_flag_align_y = true
			qm.size = Vector2(0.4, 2.2)
			m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		else:
			pt.angle_min = 0.0
			pt.angle_max = 360.0
		qm.material = m
		pt.mesh = qm
	if o.has("ramp"):
		var gr := Gradient.new()
		var cols: Array = o.ramp
		gr.offsets = PackedFloat32Array()
		gr.colors = PackedColorArray()
		for k in cols.size():
			gr.add_point(float(k) / maxf(1.0, cols.size() - 1.0), cols[k])
		pt.color_ramp = gr
	pt.position = at
	pt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pt)
	pt.emitting = true
	fx.append({"n": pt, "age": 0.0, "life": pt.lifetime * 1.6 + 0.2, "kind": "node"})
	return pt

func _fx_ball(p: Vector3, rad: float, col: Color, life: float, kind: String, v: Vector3, grow: float) -> void:
	var n := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = rad
	sm.height = rad * 2.0
	sm.radial_segments = 12
	sm.rings = 6
	n.mesh = sm
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if kind != "smoke" else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	if kind == "shock":
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = col
	if kind == "fire":
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 2.0
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = p
	n.scale = Vector3.ONE * 0.3
	add_child(n)
	fx.append({"n": n, "age": 0.0, "life": life, "kind": kind, "v": v, "grow": grow, "a0": col.a})

func _tick_fx(delta: float) -> void:
	for f in fx:
		f.age += delta
		if not is_instance_valid(f.n):
			f.age = f.life   # its node went with a rebuilt round (rematch): drop the entry (audit 2026-12-14)
			continue
		var node: Node3D = f.n
		var k: float = clampf(f.age / f.life, 0.0, 1.0)
		match str(f.kind):
			"node":
				pass
			"light":
				(node as OmniLight3D).light_energy = 6.0 * (1.0 - k) * (1.0 - k)
			"debris":
				f.v += Vector3(0, -14.0, 0) * delta
				node.position += f.v * delta
				node.rotation += f.spin * delta
				var gy: float = engine.ground_h(node.position.x, node.position.z)
				if node.position.y < gy + 0.05:
					node.position.y = gy + 0.05
					f.v *= Vector3(0.4, -0.25, 0.4)
				if k > 0.7:
					node.scale = Vector3.ONE * (1.0 - k) / 0.3
			"ring":
				var r2: float = 0.3 + f.size * (1.0 - pow(1.0 - k, 3.0))
				node.scale = Vector3(r2, 0.25, r2)
				((node as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a = 0.6 * (1.0 - k)
			_:
				node.position += f.v * delta
				if f.kind == "smoke":
					f.v *= 1.0 - minf(1.0, delta * 0.8)
				var ease_k := 1.0 - pow(1.0 - k, 2.0)
				node.scale = Vector3.ONE * (0.3 + ease_k * f.grow)
				var m: StandardMaterial3D = (node as MeshInstance3D).material_override
				if f.kind == "fire":
					m.albedo_color = Color(1.0, lerpf(0.62, 0.25, k), lerpf(0.2, 0.08, k), 1.0 - k) if not voodoo else Color(0.25, 1.0, 0.6, 1.0 - k)
					m.emission_energy_multiplier = 2.0 * (1.0 - k)
				else:
					m.albedo_color.a = float(f.a0) * (1.0 - k)
	for f in fx:
		if f.age >= f.life and is_instance_valid(f.n):
			(f.n as Node).queue_free()
	fx = fx.filter(func(f): return f.age < f.life)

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
	var pos := b + Vector3(0, 3.6, 0) - fw * 7.5 + right * 1.2
	var look := b + Vector3(0, 1.0, 0) + fw * 45.0   # was 22 m: the enemy is ~100 m off now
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
