extends Node3D

## Star Runner Reloaded (owner 2026-12-02): the rail shooter flown through the neon
## megacity of Ball Run (rain-soaked towers with lit rooms, invented-glyph signs,
## flying traffic, bloom). Reads star_runner_engine.gd each frame; nothing here
## changes the game, it only draws it.
##
## Engine to world: X = x, Y = -y * VS, Z = -z (the ship sits at z 0, the camera
## Z0 behind it). The camera is an off-centre frustum that matches the Classic 2D
## projection exactly (_proj in star_runner_game.gd), so what you see is where the
## hit tests are. The city scrolls towards the camera (two copies of one tower
## strip, each a MultiMesh: few draw calls). Planet stages fly a street canyon;
## the rock belt climbs over the roofs; deep space flies high above the city.

const VS := 1.6               # the Classic view's vertical stretch (V_STRETCH)
const Z0 := 2.0
const STRIP := 520.0          # length of one city strip
const TOWERS := 150
const SIGNS := 70
const CARS := 28
const MAX_SHOTS := 96
const SCHEMES := [
	[Color(0.1, 1.0, 0.95), Color(1.0, 0.2, 0.85)],
	[Color(1.0, 0.2, 0.85), Color(1.0, 0.55, 0.1)],
	[Color(1.0, 0.55, 0.1), Color(0.1, 1.0, 0.95)],
]
const SKULL_SCHEMES := [
	[Color(0.25, 1.0, 0.4), Color(0.65, 0.2, 1.0)],
	[Color(0.65, 0.2, 1.0), Color(1.0, 0.35, 0.05)],
	[Color(1.0, 0.35, 0.05), Color(0.25, 1.0, 0.4)],
]
## Roof height under the flight lane per stage look (how high above the city we fly).
## Skyline (owner 2026-12-02): half-way up the towers, the taller ones still rise beside you.
const LIFT := {"planet": 0.0, "skyline": 32.0, "belt": 85.0, "space": 170.0}

const STREET_SHADER := """
shader_type spatial;
uniform float scroll = 0.0;
uniform vec3 line_col = vec3(0.1, 1.0, 0.95);
varying vec3 wp;
void vertex() { wp = VERTEX; }
void fragment() {
	// Small numbers only (mobile half floats): scroll is kept below 64.
	float z = wp.z + scroll;
	float lane = 1.0 - smoothstep(0.03, 0.07, abs(fract(wp.x / 1.2 + 0.5) - 0.5));
	float dash = step(0.5, fract(z / 4.0));
	float edge = 1.0 - smoothstep(0.02, 0.06, abs(abs(wp.x) - 2.6));
	float wet = 0.5 + 0.5 * sin(z * 0.9 + wp.x * 3.0);
	ALBEDO = vec3(0.012, 0.014, 0.028);
	METALLIC = 0.7;
	ROUGHNESS = 0.08 + 0.2 * wet;
	SPECULAR = 0.9;
	EMISSION = line_col * (lane * dash * 0.18 + edge * 0.7);
}
"""
const GLOW_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float boost = 1.5;
void fragment() {
	ALBEDO = COLOR.rgb * boost;
}
"""

const TOWER_SHADER := """
shader_type spatial;
varying vec3 lp;
varying vec3 ln;
varying vec3 sc;
varying vec4 cd;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() {
	sc = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	lp = VERTEX * sc;
	ln = NORMAL;
	cd = INSTANCE_CUSTOM;
}
void fragment() {
	vec2 f = abs(ln.x) > 0.5 ? lp.zy : lp.xy;
	vec2 cell = floor(f / vec2(1.2, 1.8));
	vec2 inr = fract(f / vec2(1.2, 1.8));
	float win = step(0.16, inr.x) * step(inr.x, 0.84) * step(0.22, inr.y) * step(inr.y, 0.8);
	float hh = hash(cell + cd.x * 37.0);
	float side = abs(ln.y) < 0.5 ? 1.0 : 0.0;
	float lit = step(0.74 - cd.y * 0.12, hh) * win * side;
	// Rooms: mostly warm, some in the tower's own neon tint, a few flickering.
	vec3 room = mix(vec3(1.0, 0.72, 0.42), COLOR.rgb, step(0.86, hh));
	room *= 0.25 + 0.5 * hash(cell * 1.7 + 3.0);
	float crown = step(sc.y * 0.5 - 1.2, lp.y) * side;
	float rib = (1.0 - step(0.25, abs(abs(f.x) - (abs(ln.x) > 0.5 ? sc.z : sc.x) * 0.5))) * step(0.5, cd.z) * side;
	ALBEDO = vec3(0.015, 0.02, 0.035);
	ROUGHNESS = 0.35;
	METALLIC = 0.5;
	EMISSION = room * lit * 0.9 + COLOR.rgb * (crown * 1.4 + rib * 1.0);
}
"""

const SIGN_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec4 cd;
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 15731.743); }
void vertex() { cd = INSTANCE_CUSTOM; }
void fragment() {
	// A column of invented glyphs: each glyph is a 3 x 4 grid of strokes picked at random.
	vec2 uv = UV * vec2(1.0, 5.0);
	vec2 g = floor(uv);
	vec2 q = fract(uv);
	vec2 inner = (q - vec2(0.15, 0.1)) / vec2(0.7, 0.8);
	float on = 0.0;
	if (inner.x > 0.0 && inner.x < 1.0 && inner.y > 0.0 && inner.y < 1.0) {
		vec2 b = floor(inner * vec2(3.0, 4.0));
		vec2 bq = fract(inner * vec2(3.0, 4.0));
		float pick = hash(g + b * 7.0 + cd.x * 91.0);
		float hor = step(0.55, pick) * step(0.35, bq.y) * step(bq.y, 0.65);
		float ver = step(pick, 0.4) * step(0.35, bq.x) * step(bq.x, 0.65);
		on = max(hor, ver);
	}
	float frame = 1.0 - step(0.04, min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y) * 5.0));
	float flick = 0.85 + 0.15 * step(0.5, fract(TIME * (0.5 + cd.y) + cd.x));
	ALBEDO = COLOR.rgb * (0.08 + on * 2.4 + frame * 1.6) * flick;
}
"""

var engine
var voodoo := false
var env: Environment
var cam: Camera3D
var city: Node3D
var city_copies: Array = []
var street_mat: ShaderMaterial
var towers_mm: MultiMesh
var signs_mm: MultiMesh
var cars_mm: MultiMesh
var car_lanes: Array = []
var laser_mm: MultiMesh
var shot_mms := {}            # weapon look -> MultiMesh (twin = laser_mm)
var bolt_mm: MultiMesh
var bosses := {}              # boss kind -> Node3D
var barrier: MeshInstance3D
var wingmen: Array = []
var ship: Node3D
var ship_trail: MeshInstance3D
var trail_mesh: ImmediateMesh
var trail_pts: Array = []
var boss_node: Node3D
var boss_ring: Node3D
var pools := {}               # kind -> Array of Node3D, reused in order every frame
var mats := {}
var rng := RandomNumberGenerator.new()
var clock := 0.0
var lift := 0.0

func setup(e) -> void:
	engine = e
	rng.seed = 2077
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = 0.3
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# Glow loses the Vulkan device on older Adreno drivers (Adreno 618 / Galaxy A52,
	# 2020 driver: the app dies ~10 s into play, 2026-12-06), so those phones go without it.
	var gpu_name := RenderingServer.get_video_adapter_name()
	env.glow_enabled = not ("Adreno" in gpu_name and gpu_name.to_int() < 700)
	env.glow_intensity = 0.7
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.set_glow_level(2, 1.0)
	env.set_glow_level(4, 0.8)
	env.fog_enabled = true
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.2
	env.adjustment_contrast = 1.08
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-45, 25, 0)
	moon.light_energy = 0.3
	moon.light_color = Color(0.55, 0.6, 1.0)
	add_child(moon)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_FRUSTUM
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.near = 0.05
	cam.far = 900.0
	cam.size = 0.09
	add_child(cam)
	cam.current = true
	_build_city()
	_build_ship()
	_build_shots()
	_build_boss()
	set_skin(false)

static func _shader(code: String) -> Shader:
	var sh := Shader.new()
	sh.code = code
	return sh

func _glow(c: Color, k: float = 1.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(c.r * k, c.g * k, c.b * k, c.a)
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _solid(c: Color, metal: float = 0.6, rough: float = 0.3) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	return m

func _mat(key: String, make: Callable) -> Material:
	if not mats.has(key):
		mats[key] = make.call()
	return mats[key]

static func _box(sz: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = sz
	return m

static func _sphere(r: float, seg: int = 16) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = seg
	m.rings = maxi(2, seg / 2)
	return m

func _part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

func _scheme() -> Array:
	return (SKULL_SCHEMES if voodoo else SCHEMES)[(engine.stage - 1) % 3]

func _tint() -> Color:
	var pal: Array = SKULL_SCHEMES if voodoo else SCHEMES
	return (pal[rng.randi() % 3] as Array)[rng.randi() % 2]

func ground_y() -> float:
	return -float(engine.GROUND_Y) * VS

# ---------- the city ----------

func _build_city() -> void:
	city = Node3D.new()
	add_child(city)
	towers_mm = MultiMesh.new()
	towers_mm.transform_format = MultiMesh.TRANSFORM_3D
	towers_mm.use_colors = true
	towers_mm.use_custom_data = true
	var tb := _box(Vector3.ONE)
	var tmat := ShaderMaterial.new()
	tmat.shader = _shader(TOWER_SHADER)
	tb.material = tmat
	towers_mm.mesh = tb
	towers_mm.instance_count = TOWERS
	signs_mm = MultiMesh.new()
	signs_mm.transform_format = MultiMesh.TRANSFORM_3D
	signs_mm.use_colors = true
	signs_mm.use_custom_data = true
	var q := QuadMesh.new()
	var smat := ShaderMaterial.new()
	smat.shader = _shader(SIGN_SHADER)
	q.material = smat
	signs_mm.mesh = q
	signs_mm.instance_count = SIGNS
	var g := ground_y()
	var si := 0
	for i in TOWERS:
		var side := 1.0 if i % 2 == 0 else -1.0
		var w := rng.randf_range(4.0, 12.0)
		var d := rng.randf_range(4.0, 12.0)
		# Near rows line the street canyon; the rest fill the city out to the sides.
		var lat := (3.8 + w * 0.5 + rng.randf_range(0.0, 2.0)) if i % 3 != 2 else rng.randf_range(16.0, 90.0)
		var z := -rng.randf() * STRIP
		var top := g + rng.randf_range(8.0, 70.0)
		var bottom := g - 120.0
		var c := Vector3(side * lat, (top + bottom) * 0.5, z)
		towers_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(w, top - bottom, d)), c))
		towers_mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), 1.0 if rng.randf() < 0.4 else 0.0, 0))
		if si < SIGNS and rng.randf() < 0.55:
			var sw := rng.randf_range(1.2, 2.2)
			var sh := sw * rng.randf_range(4.0, 6.0)
			var face := Vector3(-side, 0, 0)
			var pos := Vector3(c.x - side * (w * 0.5 + 0.3), top - rng.randf_range(sh * 0.6, sh + 20.0), z + rng.randf_range(-d * 0.3, d * 0.3))
			pos.y = maxf(pos.y, g + sh * 0.6)
			signs_mm.set_instance_transform(si, Transform3D(Basis.looking_at(-face, Vector3.UP) * Basis.from_scale(Vector3(sw, sh, 1.0)), pos))
			signs_mm.set_instance_custom_data(si, Color(rng.randf(), rng.randf(), 0, 0))
			si += 1
	signs_mm.visible_instance_count = si
	for k in 2:
		var copy := Node3D.new()
		city.add_child(copy)
		var ti := MultiMeshInstance3D.new()
		ti.multimesh = towers_mm
		ti.extra_cull_margin = 16384.0
		copy.add_child(ti)
		var sg := MultiMeshInstance3D.new()
		sg.multimesh = signs_mm
		sg.extra_cull_margin = 16384.0
		copy.add_child(sg)
		city_copies.append(copy)
	# The street: a wet road with glowing lane lines, and dark ground round it.
	street_mat = ShaderMaterial.new()
	street_mat.shader = _shader(STREET_SHADER)
	var street := PlaneMesh.new()
	street.size = Vector2(7.2, 1200.0)
	_part(city, street, street_mat, Vector3(0, g, -560.0))
	var floor_ := PlaneMesh.new()
	floor_.size = Vector2(400.0, 1200.0)
	_part(city, floor_, _solid(Color(0.01, 0.012, 0.025), 0.3, 0.6), Vector3(0, g - 0.05, -560.0))
	# Flying traffic.
	cars_mm = MultiMesh.new()
	cars_mm.transform_format = MultiMesh.TRANSFORM_3D
	cars_mm.use_colors = true
	var car := _box(Vector3(0.9, 0.35, 2.2))
	var cmat := StandardMaterial3D.new()
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.vertex_color_use_as_albedo = true
	car.material = cmat
	cars_mm.mesh = car
	cars_mm.instance_count = CARS
	var cars := MultiMeshInstance3D.new()
	cars.multimesh = cars_mm
	cars.extra_cull_margin = 16384.0
	city.add_child(cars)
	for i in CARS:
		var lane_x := rng.randf_range(12.0, 70.0) * (1.0 if i % 2 == 0 else -1.0)
		car_lanes.append({"x": lane_x, "y": g + rng.randf_range(10.0, 45.0), "v": rng.randf_range(-30.0, 30.0), "ph": rng.randf() * 600.0,
			"col": Color(2.2, 0.25, 0.3) if i % 3 else Color(0.6, 1.8, 2.2)})

func _recolour() -> void:
	for i in TOWERS:
		towers_mm.set_instance_color(i, _tint())
	for i in SIGNS:
		signs_mm.set_instance_color(i, _tint())

# ---------- ship, shots, boss ----------

func _build_ship() -> void:
	ship = Node3D.new()
	add_child(ship)
	# A faceted delta fighter (nose to -Z): hull, swept wings, twin engine pods, tail fins,
	# neon edge strips, a canopy, and glowing exhausts. About 0.56 wide, a bit wider than the hit box.
	var hull_mat := _solid(Color(0.55, 0.62, 0.75), 0.75, 0.32)
	hull_mat.emission_enabled = true
	hull_mat.emission = Color(0.06, 0.1, 0.16)
	hull_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_part(ship, _ship_mesh(), hull_mat, Vector3.ZERO)
	var edge := _mat("ship_edge", _glow.bind(Color(0.1, 1.0, 0.95), 2.4))
	var pink := _mat("ship_pink", _glow.bind(Color(1.0, 0.2, 0.75), 2.0))
	for sx in [-1.0, 1.0]:
		# Leading edge of each wing, from the hull root out to the tip.
		var a := Vector3(sx * 0.07, 0.0, -0.12)
		var b := Vector3(sx * 0.29, -0.015, 0.2)
		var strip := _part(ship, _box(Vector3(0.018, 0.018, a.distance_to(b))), edge, (a + b) * 0.5)
		strip.look_at_from_position((a + b) * 0.5, b, Vector3.UP)
		_part(ship, _box(Vector3(0.022, 0.05, 0.08)), pink, Vector3(sx * 0.29, 0.005, 0.2))
		# Engine pod with a glowing exhaust ring and core.
		var pod := _part(ship, CylinderMesh.new(), hull_mat, Vector3(sx * 0.1, -0.005, 0.17))
		pod.scale = Vector3(0.05, 0.13, 0.05)
		pod.rotation_degrees = Vector3(90, 0, 0)
		_part(ship, _sphere(0.042, 10), _mat("ship_jet", _glow.bind(Color(0.4, 0.9, 1.0), 3.2)), Vector3(sx * 0.1, -0.005, 0.3))
		# Tail fin.
		var fin := _part(ship, PrismMesh.new(), hull_mat, Vector3(sx * 0.1, 0.06, 0.2))
		fin.scale = Vector3(0.012, 0.09, 0.12)
		fin.rotation_degrees = Vector3(0, 0, sx * -12.0)
		_part(ship, _box(Vector3(0.014, 0.014, 0.1)), edge, Vector3(sx * 0.11, 0.1, 0.22))
	# Spine stripe and canopy.
	_part(ship, _box(Vector3(0.016, 0.012, 0.3)), pink, Vector3(0, 0.052, 0.04))
	var canopy := _part(ship, _sphere(0.05, 12), _mat("ship_cockpit", _glow.bind(Color(0.3, 0.85, 1.0), 1.5)), Vector3(0, 0.05, -0.08))
	canopy.scale = Vector3(0.9, 0.7, 2.0)
	var light := OmniLight3D.new()
	light.light_color = Color(0.3, 0.9, 1.0)
	light.omni_range = 4.0
	light.light_energy = 0.6
	light.position = Vector3(0, 0.5, 0.9)
	ship.add_child(light)
	barrier = _part(ship, _sphere(0.5, 16), _glow(Color(0.3, 0.8, 1.0, 0.25), 1.6), Vector3.ZERO)
	barrier.scale = Vector3(1.0, 0.6, 1.0)
	barrier.visible = false
	for sx in [-1.0, 1.0]:
		var w := Node3D.new()
		add_child(w)
		_part(w, _ship_mesh(), hull_mat, Vector3.ZERO).scale = Vector3.ONE * 0.5
		_part(w, _sphere(0.03, 8), _mat("wing_jet", _glow.bind(Color(1.0, 0.9, 0.2), 3.0)), Vector3(0, 0, 0.14))
		w.set_meta("side", sx)
		w.visible = false
		wingmen.append(w)
	trail_mesh = ImmediateMesh.new()
	ship_trail = MeshInstance3D.new()
	ship_trail.mesh = trail_mesh
	var tm := StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.vertex_color_use_as_albedo = true
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	tm.cull_mode = BaseMaterial3D.CULL_DISABLED
	ship_trail.material_override = tm
	ship_trail.extra_cull_margin = 16384.0
	add_child(ship_trail)

## The fighter's main body: one flat-shaded mesh of hull + wings, nose at -Z.
static func _ship_mesh() -> ArrayMesh:
	var nose := Vector3(0, 0.0, -0.42)
	var top := Vector3(0, 0.06, 0.02)
	var bot := Vector3(0, -0.04, 0.04)
	var tail := Vector3(0, 0.03, 0.26)
	var tail_b := Vector3(0, -0.02, 0.26)
	var tris := []
	for sx in [-1.0, 1.0]:
		var shoulder := Vector3(sx * 0.08, 0.0, -0.05)
		var tip := Vector3(sx * 0.3, -0.015, 0.2)
		var root := Vector3(sx * 0.09, 0.0, 0.26)
		var f := [[nose, shoulder, top], [nose, bot, shoulder], [shoulder, root, top], [top, root, tail],
			[shoulder, bot, root], [bot, tail_b, root], [shoulder, tip, root], [shoulder, root, tip],
			[root, tail, tail_b]]
		for t in f:
			tris.append(t if sx > 0 else [t[0], t[2], t[1]])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in tris:
		var n: Vector3 = (t[2] - t[0]).cross(t[1] - t[0]).normalized()
		var mid: Vector3 = (t[0] + t[1] + t[2]) / 3.0
		if n.dot(mid - Vector3(0, 0.01, mid.z)) < 0.0:
			n = -n
		for v in t:
			st.set_normal(n)
			st.add_vertex(v)
	return st.commit()

func _build_shots() -> void:
	laser_mm = MultiMesh.new()
	laser_mm.transform_format = MultiMesh.TRANSFORM_3D
	laser_mm.mesh = _box(Vector3(0.035, 0.035, 3.0))
	laser_mm.mesh.material = _glow(Color(0.5, 1.0, 0.25), 2.4)
	laser_mm.instance_count = MAX_SHOTS
	laser_mm.visible_instance_count = 0
	var li := MultiMeshInstance3D.new()
	li.multimesh = laser_mm
	li.extra_cull_margin = 16384.0
	add_child(li)
	shot_mms["twin"] = laser_mm
	_shot_mm("wing", _box(Vector3(0.03, 0.03, 2.2)), Color(1.0, 0.9, 0.2))
	_shot_mm("spread", _box(Vector3(0.04, 0.04, 1.6)), Color(0.2, 0.9, 1.0))
	_shot_mm("rail", _box(Vector3(0.025, 0.025, 7.0)), Color(0.75, 0.85, 1.0), 3.0)
	_shot_mm("pulse", _sphere(1.0, 10), Color(1.0, 0.55, 0.1), 2.6)
	_shot_mm("missile", _box(Vector3(0.06, 0.06, 0.45)), Color(1.0, 0.3, 0.8), 2.6)
	bolt_mm = MultiMesh.new()
	bolt_mm.transform_format = MultiMesh.TRANSFORM_3D
	bolt_mm.mesh = _sphere(0.08, 8)
	bolt_mm.mesh.material = _glow(Color(1.0, 0.6, 0.15), 2.6)
	bolt_mm.instance_count = MAX_SHOTS
	bolt_mm.visible_instance_count = 0
	var bi := MultiMeshInstance3D.new()
	bi.multimesh = bolt_mm
	bi.extra_cull_margin = 16384.0
	add_child(bi)

func _shot_mm(w: String, mesh: Mesh, col: Color, k: float = 2.4) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.mesh.material = _glow(col, k)
	mm.instance_count = MAX_SHOTS
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.extra_cull_margin = 16384.0
	add_child(mi)
	shot_mms[w] = mm

func _build_boss() -> void:
	boss_node = Node3D.new()
	boss_node.visible = false
	add_child(boss_node)
	_part(boss_node, _sphere(0.45, 20), _glow(Color(1.0, 0.2, 0.7), 1.8), Vector3.ZERO)
	boss_ring = Node3D.new()
	boss_node.add_child(boss_ring)
	var t := TorusMesh.new()
	t.inner_radius = 0.6
	t.outer_radius = 0.72
	_part(boss_ring, t, _glow(Color(1.0, 0.55, 0.1), 2.0), Vector3.ZERO).rotation_degrees = Vector3(90, 0, 0)
	var hull := _solid(Color(0.08, 0.06, 0.14), 0.9, 0.25)
	var edge := _glow(Color(1.0, 0.2, 0.7), 2.0)
	for k in 4:
		var a := TAU * k / 4.0 + PI / 4.0
		var arm := _part(boss_ring, _box(Vector3(0.9, 0.16, 0.3)), hull, Vector3(cos(a), sin(a), 0) * 0.95)
		arm.rotation.z = a
		var lip := _part(boss_ring, _box(Vector3(0.92, 0.04, 0.32)), edge, Vector3(cos(a), sin(a), 0) * 0.95 + Vector3(0, 0, 0.01))
		lip.rotation.z = a
	bosses["core"] = boss_node
	bosses["carrier"] = _build_carrier()
	bosses["hydra"] = _build_hydra()

## Carrier: a wide armoured deck with a glowing hangar mouth and side guns.
func _build_carrier() -> Node3D:
	var n := Node3D.new()
	n.visible = false
	add_child(n)
	var hull := _solid(Color(0.08, 0.07, 0.13), 0.9, 0.25)
	_part(n, _box(Vector3(2.2, 0.38, 1.2)), hull, Vector3.ZERO)
	_part(n, _box(Vector3(1.2, 0.3, 0.9)), hull, Vector3(0, 0.3, 0.1))
	_part(n, _box(Vector3(1.4, 0.12, 0.05)), _glow(Color(1.0, 0.55, 0.1), 2.6), Vector3(0, -0.02, 0.61))
	var edge := _glow(Color(0.1, 1.0, 0.95), 2.2)
	for sx in [-1.0, 1.0]:
		_part(n, _box(Vector3(0.05, 0.42, 1.22)), edge, Vector3(sx * 1.1, 0, 0))
		_part(n, _sphere(0.2, 10), _glow(Color(1.0, 0.2, 0.7), 2.0), Vector3(sx * 0.85, 0.3, 0.4))
		_part(n, _box(Vector3(0.6, 0.06, 0.2)), edge, Vector3(sx * 0.55, 0.2, 0.62))
	return n

## Hydra: a core with three heads on glowing necks that sway.
func _build_hydra() -> Node3D:
	var n := Node3D.new()
	n.visible = false
	add_child(n)
	var hull := _solid(Color(0.06, 0.08, 0.1), 0.9, 0.25)
	var neon := _glow(Color(0.3, 1.0, 0.4), 2.2)
	_part(n, _sphere(0.4, 16), hull, Vector3(0, 0.1, 0))
	_part(n, _sphere(0.18, 10), _glow(Color(1.0, 0.55, 0.1), 2.6), Vector3(0, 0.1, 0.32))
	for i in 3:
		var hx: float = [-0.7, 0.0, 0.7][i]
		var hy: float = 0.25 if hx != 0.0 else -0.1
		var head := Node3D.new()
		head.name = "head%d" % i
		n.add_child(head)
		head.position = Vector3(hx, -hy * VS, 0.1)
		_part(head, _sphere(0.24, 10), hull, Vector3.ZERO)
		_part(head, _box(Vector3(0.3, 0.06, 0.06)), neon, Vector3(0, 0.02, 0.22))
		_part(head, _sphere(0.07, 8), _glow(Color(1.0, 0.2, 0.3), 3.0), Vector3(0, 0.06, 0.2))
		# A neck from the core out to the head.
		var a := Vector3(0, 0.1, 0)
		var b := head.position
		var neck := _part(n, _box(Vector3(0.07, 0.07, a.distance_to(b))), neon, (a + b) * 0.5)
		if absf(b.x) > 0.01:
			neck.look_at_from_position((a + b) * 0.5, b, Vector3.FORWARD)
		else:
			neck.rotation_degrees = Vector3(90, 0, 0)
	return n

## The i-th node of this kind, built on first use.
func _pooled(kind: String, i: int) -> Node3D:
	if not pools.has(kind):
		pools[kind] = []
	var p: Array = pools[kind]
	while p.size() <= i:
		p.append(_make(kind))
	return p[i]

func _make(kind: String) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var sch := _scheme()
	var hull := _mat("enemy_hull", _solid.bind(Color(0.07, 0.06, 0.12), 0.9, 0.2))
	match kind:
		"fighter", "ace":
			var big := kind == "ace"
			var col: Color = Color(1.0, 0.25, 0.75) if not voodoo else Color(0.4, 1.0, 0.4)
			if big:
				col = Color(1.0, 0.3, 0.35) if not voodoo else Color(0.8, 0.3, 1.0)
			var k := 1.3 if big else 1.0
			var body := _part(n, PrismMesh.new(), hull, Vector3.ZERO)
			body.scale = Vector3(0.3, 0.12, 0.5) * k
			body.rotation_degrees = Vector3(90, 0, 0)
			_part(n, _box(Vector3(0.7, 0.03, 0.2) * k), hull, Vector3(0, 0, 0.05))
			var glow := _mat("enemy_glow" + kind + str(voodoo), _glow.bind(col, 2.2))
			for sx in [-1.0, 1.0]:
				_part(n, _box(Vector3(0.04, 0.04, 0.24) * k), glow, Vector3(sx * 0.35 * k, 0, 0.05))
			_part(n, _sphere(0.07 * k, 8), _mat("enemy_eye" + kind + str(voodoo), _glow.bind(col, 2.6)), Vector3(0, 0.03, 0.15))
		"rock":
			var r := _part(n, _sphere(1.0, 6), _mat("rock", _solid.bind(Color(0.13, 0.14, 0.2), 0.2, 0.8)), Vector3.ZERO)
			r.name = "spin"
			_part(r, _sphere(0.35, 6), _mat("rock_core" + str(voodoo), _glow.bind(sch[0], 1.4)), Vector3(0.55, 0.55, 0.3))
		"tower":
			# A neon pylon from the street up to where it stops a ship (engine y -0.2).
			var h := 60.0   # down past the street; the top sits where the engine says (o.top)
			_part(n, _box(Vector3(0.6, h, 0.6)), _mat("pylon", _solid.bind(Color(0.04, 0.04, 0.07), 0.8, 0.3)), Vector3(0, -h * 0.5, 0))
			var e := _mat("pylon_edge" + str(voodoo), _glow.bind(sch[1], 2.0))
			for sx in [-1.0, 1.0]:
				_part(n, _box(Vector3(0.05, h, 0.62)), e, Vector3(sx * 0.31, -h * 0.5, 0))
			_part(n, _box(Vector3(0.66, 0.08, 0.66)), _mat("pylon_top" + str(voodoo), _glow.bind(sch[0], 2.4)), Vector3.ZERO)
		"drone":
			var col: Color = Color(1.0, 0.85, 0.2) if not voodoo else Color(1.0, 0.4, 0.1)
			_part(n, _sphere(0.14, 8), hull, Vector3.ZERO)
			var band := TorusMesh.new()
			band.inner_radius = 0.15
			band.outer_radius = 0.2
			_part(n, band, _mat("drone_band" + str(voodoo), _glow.bind(col, 2.4)), Vector3.ZERO).name = "spin"
			_part(n, _sphere(0.05, 6), _mat("drone_eye" + str(voodoo), _glow.bind(col, 3.0)), Vector3(0, 0, 0.13))
		"diver":
			var col: Color = Color(1.0, 0.45, 0.1) if not voodoo else Color(0.9, 1.0, 0.3)
			var body := _part(n, PrismMesh.new(), hull, Vector3.ZERO)
			body.scale = Vector3(0.22, 0.1, 0.6)
			body.rotation_degrees = Vector3(-90, 0, 0)
			var g := _mat("diver_glow" + str(voodoo), _glow.bind(col, 2.6))
			for sx in [-1.0, 1.0]:
				var fin := _part(n, _box(Vector3(0.3, 0.025, 0.12)), g, Vector3(sx * 0.18, 0, -0.05))
				fin.rotation_degrees = Vector3(0, sx * 30.0, 0)
			_part(n, _sphere(0.06, 8), g, Vector3(0, 0, 0.3))
		"gunship":
			var col: Color = Color(1.0, 0.25, 0.3) if not voodoo else Color(0.75, 0.3, 1.0)
			var g := _mat("gun_glow" + str(voodoo), _glow.bind(col, 2.2))
			_part(n, _box(Vector3(0.9, 0.3, 0.9)), hull, Vector3.ZERO)
			_part(n, _box(Vector3(0.5, 0.2, 0.5)), hull, Vector3(0, 0.22, 0))
			for sx in [-1.0, 1.0]:
				_part(n, CylinderMesh.new(), hull, Vector3(sx * 0.55, 0, 0)).scale = Vector3(0.2, 0.25, 0.2)
				_part(n, _box(Vector3(0.05, 0.05, 0.5)), g, Vector3(sx * 0.3, -0.12, 0.35))
			_part(n, _box(Vector3(0.92, 0.04, 0.92)), g, Vector3(0, 0.05, 0))
			_part(n, _sphere(0.1, 8), _mat("gun_eye", _glow.bind(Color(1.0, 0.6, 0.1), 3.0)), Vector3(0, 0.05, 0.46))
		"mine":
			_part(n, _sphere(0.2, 8), _mat("mine_body", _solid.bind(Color(0.1, 0.08, 0.1), 0.9, 0.3)), Vector3.ZERO)
			var g := _mat("mine_glow", _glow.bind(Color(1.0, 0.15, 0.2), 2.6))
			for ax in [Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)]:
				_part(n, _box(Vector3(0.04, 0.04, 0.04) + ax * 0.5), g, Vector3.ZERO)
			_part(n, _sphere(0.08, 8), g, Vector3.ZERO)
		"bridge":
			# A sky bridge right across the lane: go over it or under it.
			var t: float = 0.22 * VS
			var e := _mat("bridge_edge" + str(voodoo), _glow.bind(sch[0], 2.2))
			_part(n, _box(Vector3(40.0, t * 2.0, 1.0)), _mat("pylon", _solid.bind(Color(0.04, 0.04, 0.07), 0.8, 0.3)), Vector3.ZERO)
			for sy in [-1.0, 1.0]:
				_part(n, _box(Vector3(40.0, 0.05, 1.02)), e, Vector3(0, sy * t, 0))
			for k in 9:
				_part(n, _box(Vector3(0.5, 0.15, 0.04)), _mat("bridge_win", _glow.bind(Color(1.0, 0.72, 0.42), 1.4)), Vector3(-4.0 + k, 0, 0.52))
		"power_w", "power_s", "power_t", "power_h":
			var col: Color = {"power_w": Color(0.2, 0.9, 1.0), "power_s": Color(1.0, 0.55, 0.1),
				"power_t": Color(1.0, 0.9, 0.2), "power_h": Color(0.4, 1.0, 0.4)}[kind]
			var gem := _part(n, _sphere(0.2, 4), _mat(kind, _glow.bind(col, 2.4)), Vector3.ZERO)
			gem.name = "spin"
			gem.scale = Vector3(1.0, 1.4, 1.0)
			var halo := TorusMesh.new()
			halo.inner_radius = 0.3
			halo.outer_radius = 0.34
			_part(n, halo, _mat(kind + "_halo", _glow.bind(Color(col, 0.6), 2.0)), Vector3.ZERO).rotation_degrees = Vector3(90, 0, 0)
		"ring":
			var t := TorusMesh.new()
			t.inner_radius = 0.85
			t.outer_radius = 1.0
			_part(n, t, _mat("ring", _glow.bind(Color(0.5, 1.0, 0.25), 2.2)), Vector3.ZERO).rotation_degrees = Vector3(90, 0, 0)
	return n

func _sync_objects() -> void:
	var used := {}
	for o in engine.objects:
		var kind: String = o.kind
		if kind == "power":
			var pw: String = o.get("pw", "")
			kind = "power_w" if pw.begins_with("w_") else ("power_s" if pw.begins_with("s_") else ("power_t" if pw in ["rapid", "wing"] else "power_h"))
		var i: int = used.get(kind, 0)
		used[kind] = i + 1
		var n := _pooled(kind, i)
		n.visible = true
		n.position = Vector3(o.x, -float(o.y) * VS, -float(o.z))
		match kind:
			"tower":
				n.position.y = -float(o.get("top", -0.2)) * VS
			"drone", "mine", "power_w", "power_s", "power_t", "power_h":
				var sp := n.get_node_or_null("spin") as Node3D
				if sp:
					sp.rotation = Vector3(0, float(o.t) * 3.0, float(o.t) * 1.5)
				n.scale = Vector3.ONE * (1.3 if float(o.hit) > 0.0 else 1.0)
				if kind == "mine":
					n.scale *= 1.0 + 0.12 * sin(float(o.t) * 8.0)
			"diver":
				n.rotation = Vector3(0, 0, float(o.t) * 4.0 if float(o.z) < 28.0 else 0.0)
			"gunship":
				n.scale = Vector3.ONE * (1.1 if float(o.hit) > 0.0 else 1.0)
				n.rotation = Vector3(0, 0, sin(float(o.t) * 0.7) * 0.15)
			"fighter", "ace":
				n.rotation = Vector3(0, 0, sin(float(o.t) * float(o.sway)) * 0.5)
				n.scale = Vector3.ONE * (1.25 if float(o.hit) > 0.0 else 1.0)
			"rock":
				n.scale = Vector3(o.r, float(o.r) * 1.15, o.r)
				(n.get_node("spin") as Node3D).rotation = Vector3(float(o.t) * 0.7, float(o.t) * 0.5, 0)
			"ring":
				n.scale = Vector3(o.r, float(o.r) * VS, o.r)
				n.rotation.z = clock * 1.5
	for kind in pools:
		var p: Array = pools[kind]
		for i in range(used.get(kind, 0), p.size()):
			p[i].visible = false
	var counts := {}
	for l in engine.lasers:
		var w: String = l.get("w", "twin")
		var mm: MultiMesh = shot_mms.get(w, laser_mm)
		var li: int = counts.get(w, 0)
		if li >= MAX_SHOTS:
			continue
		counts[w] = li + 1
		var pos := Vector3(l.x, -float(l.y) * VS, -float(l.z))
		var b := Basis.IDENTITY
		match w:
			"pulse":
				b = Basis.from_scale(Vector3.ONE * float(l.r) * (1.0 + 0.2 * sin(clock * 30.0 + li)))
			"missile":
				var dir := Vector3(float(l.vx), -float(l.vy) * VS, -float(l.v)).normalized()
				b = Basis.looking_at(dir, Vector3.UP)
			"rail":
				pos.z -= 3.5
			_:
				pos.z -= 1.5
		mm.set_instance_transform(li, Transform3D(b, pos))
	for w in shot_mms:
		shot_mms[w].visible_instance_count = counts.get(w, 0)
	var bi := 0
	for b in engine.bolts:
		if bi >= MAX_SHOTS:
			break
		var s := 1.0 + 0.3 * sin(clock * 20.0 + bi)
		bolt_mm.set_instance_transform(bi, Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3(b.x, -float(b.y) * VS, -float(b.z))))
		bi += 1
	bolt_mm.visible_instance_count = bi
	var bk: String = engine.boss.get("kind", "core")
	for k in bosses:
		bosses[k].visible = not engine.boss.is_empty() and k == bk
	if not engine.boss.is_empty():
		var bs: Dictionary = engine.boss
		var bn: Node3D = bosses[bk]
		bn.position = Vector3(bs.x, -float(bs.y) * VS, -float(bs.z))
		bn.scale = Vector3.ONE * (1.12 if float(bs.hit) > 0.0 else 1.0)
		match bk:
			"core":
				boss_ring.rotation.z = float(bs.spin)
			"carrier":
				bn.rotation = Vector3(0, 0, sin(float(bs.t) * 0.45) * 0.2)
			"hydra":
				for i in 3:
					var h := bn.get_node("head%d" % i) as Node3D
					h.rotation = Vector3(sin(float(bs.t) * 3.0 + i) * 0.3, sin(float(bs.t) * 2.0 + i * 2.0) * 0.4, 0)
				bn.rotation = Vector3(0, 0, sin(float(bs.t) * 0.7) * 0.15)

# ---------- per frame ----------

func set_skin(on: bool) -> void:
	voodoo = on
	env.background_color = Color(0.02, 0.025, 0.06) if not on else Color(0.025, 0.01, 0.035)
	env.ambient_light_color = Color(0.25, 0.35, 0.6) if not on else Color(0.35, 0.2, 0.45)
	env.fog_light_color = Color(0.04, 0.07, 0.13) if not on else Color(0.08, 0.03, 0.1)
	env.fog_density = 0.006 if not on else 0.011
	_recolour()
	for kind in pools:
		for n in pools[kind]:
			n.queue_free()
	pools.clear()

## field: where the Classic view is drawn, in this viewport's pixels; the camera
## matches its projection (_proj in star_runner_game.gd) exactly.
func tick(dt: float, field: Rect2, view: Vector2) -> void:
	clock += dt
	var sv: Vector2 = engine.ship
	var camv := sv * Vector2(0.55, 0.25) + Vector2(0.0, -0.6)
	cam.position = Vector3(camv.x, -camv.y * VS, Z0)
	if view.x > 1.0 and field.size.x > 1.0:
		var f := minf(field.size.x * 0.5625, field.size.y * 0.55)     # pixels per unit at depth 1 (_f() in the game)
		cam.size = cam.near * view.x / f
		var center := field.position + Vector2(field.size.x / 2.0, field.size.y * 0.3)
		var off := (view / 2.0 - center) * (cam.near / f)
		cam.frustum_offset = Vector2(off.x, -off.y)
	var want: float = LIFT.get(engine.look(), 0.0)
	lift = lerpf(lift, want, minf(1.0, dt * 0.6))
	city.position.y = -lift
	var off_z := fmod(float(engine.travelled), STRIP)
	city_copies[0].position.z = off_z
	city_copies[1].position.z = off_z - STRIP
	street_mat.set_shader_parameter("scroll", fmod(float(engine.travelled), 64.0))
	var sc: Color = _scheme()[0]
	street_mat.set_shader_parameter("line_col", Vector3(sc.r, sc.g, sc.b))
	for i in CARS:
		var L: Dictionary = car_lanes[i]
		var z := fmod(float(L.ph) + float(engine.travelled) * 0.6 + clock * float(L.v) + 6000.0, 600.0) - 560.0
		cars_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(L.x, L.y, z)))
		cars_mm.set_instance_color(i, L.col)
	ship.visible = engine.state != "dead" and (engine.invuln <= 0.0 or fmod(clock, 0.16) < 0.1)
	ship.position = Vector3(sv.x, -sv.y * VS, 0.0)
	ship.rotation = Vector3(0.0, 0.0, float(engine.ship_vx) * 0.12)
	barrier.visible = float(engine.barrier_t) > 0.0 and (float(engine.barrier_t) > 1.5 or fmod(clock, 0.2) < 0.12)
	barrier.rotation.y = clock * 2.0
	for w in wingmen:
		w.visible = ship.visible and float(engine.wing_t) > 0.0
		var sd: float = w.get_meta("side")
		w.position = ship.position + Vector3(sd * 0.6, -0.12 * VS + sin(clock * 3.0 + sd) * 0.05, 0.1)
		w.rotation = Vector3(0, 0, sin(clock * 2.0 + sd) * 0.2)
	_trail(ship.position + Vector3(0, 0, 0.3))
	_sync_objects()

## Where a point of the game (engine x, y, z) lands on screen, in viewport pixels.
func screen_pos(p: Vector3) -> Vector2:
	return cam.unproject_position(Vector3(p.x, -p.y * VS, -p.z))

func _trail(p: Vector3) -> void:
	trail_pts.push_front(p)
	while trail_pts.size() > 10:
		trail_pts.pop_back()
	trail_mesh.clear_surfaces()
	if trail_pts.size() < 2 or not ship.visible:
		return
	for sx in [-0.08, 0.08]:
		trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var n := trail_pts.size()
		for i in n:
			var q: Vector3 = trail_pts[i] + Vector3(sx, 0, float(i) * 0.35)
			var k := 1.0 - float(i) / float(n - 1)
			var c := Color(0.4, 1.0, 1.0, k * 0.6) if not voodoo else Color(1.0, 0.45, 0.1, k * 0.7)
			trail_mesh.surface_set_color(c)
			trail_mesh.surface_add_vertex(q + Vector3(0, 0.03 * k, 0))
			trail_mesh.surface_set_color(c)
			trail_mesh.surface_add_vertex(q - Vector3(0, 0.03 * k, 0))
		trail_mesh.surface_end()
