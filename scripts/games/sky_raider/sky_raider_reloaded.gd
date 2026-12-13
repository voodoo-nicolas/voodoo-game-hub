extends Node

## Sky Strike RELOADED (owner 2026-12-02: "the ship flies through a 3D world").
## A real 3D scene over the unchanged engine: a chase camera behind your
## fighter, down a deep canyon lit by glowing seams, under natural rock arches;
## the purple asteroids are floating boulders, every plane, bullet, power-up
## and battleship is a 3D model. When the battleship comes the canyon walls
## sink away: open desert under a huge ringed planet at sunrise.
##
## Hit tests stay in the engine's 2D field: everything flies on one plane
## (y = 0) mapped straight from engine x/y (x across, y ahead), so what you see
## lines up with what hits you, from any camera angle.
## Look: glow (bloom), fog, depth of field from the Environment; the `post`
## overlay adds chromatic aberration, a teal and orange grade, vignette, film
## grain and letterbox bars (wide on the reveal). All code, no assets.

const S := 0.02             # engine unit -> world unit across (720 wide = 14.4)
const ZS := 1.6             # ...and ahead (depth is stretched)
const WALL_X := 9.4         # canyon walls
const FLOOR_Y := -1.6
const SPEED := 16.0         # canyon rushing past, world units / s
const ARCH_GAP := 70.0
const ARCHES := 3
const MAX_BULLETS := 420
const MAX_SHOTS := 220
const MAX_SPARKS := 600

const NOISE := """
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
vec3 lin(vec3 c) { return pow(c, vec3(2.2)); }   // colours below are picked as screen colours
uniform float haze = 0.012;
// Distance haze, dusty orange toward the horizon (Godot's own fog washes the scene out).
void hazed(float dist, inout vec3 albedo, inout vec3 emission) {
	float f = 1.0 - exp(-dist * haze);
	albedo *= 1.0 - f;
	emission = emission * (1.0 - f) + lin(vec3(0.62, 0.42, 0.3)) * f * 0.55;
}
float fbm(vec2 p) { return vnoise(p) * 0.6 + vnoise(p * 2.3) * 0.28 + vnoise(p * 5.1) * 0.12; }
"""

## Canyon rock: displaced along its normal, glowing strata seams (teal / orange)
## that pulse; scrolls by `travel` so the mesh itself never moves.
const ROCK := """
shader_type spatial;
render_mode cull_disabled;
uniform float travel;
uniform float t;
uniform float bump = 1.8;
uniform float seams = 1.0;
uniform float lean = 0.14;
uniform vec3 tint : source_color = vec3(0.45, 0.24, 0.14);
varying vec3 wp;
%s
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 q = vec2(w.y * 0.35, (w.z - travel) * 0.22);
	float n = fbm(q);
	VERTEX += NORMAL * (n * bump - max(w.y - %f, 0.0) * lean);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wp.z -= travel;
}
void fragment() {
	NORMAL = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	float n = fbm(wp.yz * vec2(0.5, 0.3));
	ALBEDO = tint * (0.5 + 0.9 * n);
	ROUGHNESS = 0.95;
	float sv = wp.y * 0.33 + n * 1.1 + wp.z * 0.004;
	float line = abs(fract(sv) - 0.5);
	float seam = 1.0 - smoothstep(0.0, 0.05, line);
	float hue = step(0.5, hash(vec2(floor(sv), floor(wp.z / 30.0))));
	vec3 sc = mix(vec3(0.1, 0.95, 1.0), vec3(1.0, 0.45, 0.1), hue);
	float pulse = 0.6 + 0.4 * sin(t * 3.0 + wp.z * 0.2 + floor(sv) * 2.0);
	vec3 em = lin(sc) * seam * pulse * 2.5 * seams;
	vec3 al = ALBEDO;
	hazed(length(VERTEX), al, em);
	ALBEDO = al;
	EMISSION = em;
}
"""

const FLOOR := """
shader_type spatial;
uniform float travel;
uniform float t;
uniform float crack = 1.0;
%s
void fragment() {
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = vec2(w.x, w.z - travel);
	float n = fbm(p * 0.25);
	ALBEDO = lin(mix(vec3(0.2, 0.12, 0.08), vec3(0.5, 0.33, 0.21), n));
	ROUGHNESS = 1.0;
	float c = abs(w.x - sin(p.y * 0.08) * 2.0 - sin(p.y * 0.5) * 0.3);
	vec3 em = lin(vec3(0.1, 0.85, 1.0)) * (1.0 - smoothstep(0.0, 0.12, c)) * 2.5 * crack;
	vec3 al = ALBEDO;
	hazed(length(VERTEX), al, em);
	ALBEDO = al;
	EMISSION = em;
}
"""

## Sunrise sky with the huge ringed planet (Godot looks down -Z).
const SKY := """
shader_type sky;
uniform float open_k;
vec3 lin(vec3 c) { return pow(max(c, vec3(0.0)), vec3(2.2)); }
void sky() {
	vec3 rd = vec3(EYEDIR.x, EYEDIR.y, -EYEDIR.z);
	vec3 sun = normalize(vec3(0.35, 0.08, 1.0));
	float h = rd.y;
	vec3 col = mix(vec3(1.0, 0.5, 0.2), vec3(0.12, 0.32, 0.38), smoothstep(-0.05, 0.18, h));
	col = mix(col, vec3(0.02, 0.06, 0.11), smoothstep(0.18, 0.8, h));
	float s = max(dot(rd, sun), 0.0);
	col += vec3(1.0, 0.6, 0.25) * pow(s, 10.0) * 0.6 + vec3(1.0, 0.85, 0.6) * pow(s, 500.0) * 3.0;
	vec3 pc = normalize(vec3(-0.45, 0.32, 1.0));
	vec2 v = rd.xy / max(rd.z, 0.05) - pc.xy / pc.z;
	float R = 0.24;
	float r = length(v);
	float ca = cos(-0.32), sa = sin(-0.32);
	vec2 e = vec2(ca * v.x - sa * v.y, sa * v.x + ca * v.y);
	float re = length(vec2(e.x, e.y * 4.2));
	float band = smoothstep(R * 1.35, R * 1.42, re) * (1.0 - smoothstep(R * 2.3, R * 2.4, re));
	band *= 0.55 + 0.45 * sin(re * 90.0);
	vec3 ringc = vec3(0.95, 0.78, 0.55) * band * 0.9 * step(0.0, rd.z);
	if (r < R && rd.z > 0.0) {
		vec3 n = normalize(vec3(v / R, sqrt(max(1.0 - r * r / (R * R), 0.0))));
		float lit = clamp(dot(n, normalize(vec3(0.9, 0.2, 0.4))), 0.0, 1.0);
		vec3 pcol = mix(vec3(0.04, 0.1, 0.14), vec3(0.95, 0.6, 0.35), lit);
		pcol *= 0.85 + 0.15 * sin(v.y * 60.0 + sin(v.x * 9.0));
		col = pcol + vec3(0.2, 0.5, 0.6) * pow(1.0 - n.z, 3.0);
		if (e.y < 0.0) col += ringc;
	} else {
		col += ringc + vec3(0.2, 0.45, 0.55) * exp(-(r - R) * 30.0) * 0.4 * step(0.0, rd.z);
	}
	COLOR = lin(col);
}
"""

## Glowing bits that take their colour per instance (sparks).
const SPARK := """
shader_type spatial;
render_mode unshaded;
void fragment() { ALBEDO = COLOR.rgb * 3.0; }
"""

const POST := """
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float t;
uniform float bars = 0.03;
uniform float ca = 0.006;
uniform float flash = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = UV - 0.5;
	vec2 o = d * ca * (0.4 + dot(d, d) * 4.0);
	vec3 col = vec3(texture(screen, uv + o).r, texture(screen, uv).g, texture(screen, uv - o).b);
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	vec3 tint = mix(vec3(0.75, 1.05, 1.15), vec3(1.18, 0.95, 0.75), smoothstep(0.15, 0.7, lum));
	col = mix(col, col * tint, 0.6);
	col = (col - 0.5) * 1.06 + 0.5;
	col *= 1.0 - dot(d, d) * 1.1;
	col += (hash(UV * 731.0 + fract(t) * 37.0) - 0.5) * 0.05;
	col += vec3(1.0, 0.9, 0.8) * flash;
	float bar = smoothstep(bars, bars + 0.004, UV.y) * smoothstep(bars, bars + 0.004, 1.0 - UV.y);
	COLOR = vec4(col * bar, 1.0);
}
"""

var engine
var on := false
var box: SubViewportContainer
var vp: SubViewport
var root3d: Node3D
var post: ColorRect
var env: Environment
var cam: Camera3D
var sky_mat: ShaderMaterial
var rock_mats: Array = []
var floor_mat: ShaderMaterial
var walls: Node3D
var arches: Array = []
var ship: Node3D
var flames: Array = []
var boss_node: Node3D
var boss_core: MeshInstance3D
var boss_key := ""
var laser: MeshInstance3D
var laser_sight: MeshInstance3D
var pools := {}
var mats := {}
var bullets_mm: MultiMesh
var shots_mm: MultiMesh
var sparks_mm: MultiMesh
var t := 0.0
var travel := 0.0
var open_k := 0.0
var open_to := 0.0
var bank := 0.0
var bars := 0.03
var bars_to := 0.03
var flash := 0.0
var last_x := 360.0

## `game`: the game's root Control; the 3D view fills it (like Star Runner's
## city) right above `under` (the backdrop), so the HUD and field draw on top.
var field_ref: Control

func setup(game: Control, under: Node, field: Control, e) -> void:
	engine = e
	field_ref = field
	box = SubViewportContainer.new()
	box.stretch = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.add_child(box)
	game.move_child(box, under.get_index() + 1)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vp = SubViewport.new()
	vp.own_world_3d = true
	# MSAA loses the Vulkan device on older Adreno drivers (Adreno 618 / Galaxy A52: every 3D game died
	# ~2 s into play; off = no crash, checked on the phone 2026-12-13), so those phones go without it.
	var msaa_gpu := RenderingServer.get_video_adapter_name()
	vp.msaa_3d = Viewport.MSAA_DISABLED if ("Adreno" in msaa_gpu and msaa_gpu.to_int() < 700) else Viewport.MSAA_2X
	box.add_child(vp)
	post = ColorRect.new()
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post.material = _shader_mat(POST)
	game.add_child(post)
	game.move_child(post, box.get_index() + 1)
	post.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_world()
	set_on(false)

func set_on(v: bool) -> void:
	on = v
	box.visible = v
	post.visible = v
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if v else SubViewport.UPDATE_DISABLED

## Into the canyon: a fresh stage (bars close in for the opening shot).
func enter_canyon() -> void:
	open_to = 0.0
	bars = 0.12
	bars_to = 0.03

## The battleship: the walls sink and you burst out over the desert.
func reveal() -> void:
	open_to = 1.0
	bars_to = 0.1
	flash = 0.5

func boom(strength: float = 0.4) -> void:
	flash = maxf(flash, strength)

## Engine point -> world, on the flight plane.
func world(p: Vector2, y: float = 0.0) -> Vector3:
	return Vector3((p.x - 360.0) * S, y, -(1100.0 - p.y) * S * ZS)

## Engine point -> pixel in the field (for the 2D lens streaks).
func screen(p: Vector2) -> Vector2:
	if cam == null or cam.is_position_behind(world(p)):
		return Vector2(-9999, -9999)
	var q := cam.unproject_position(world(p)) * (box.size / Vector2(maxf(1.0, vp.size.x), maxf(1.0, vp.size.y)))
	return q + box.global_position - field_ref.global_position

# ---------- building ----------

func _shader_mat(code: String) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	return m

func _glow(c: Color, k: float = 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = k
	return m

func _solid(c: Color, metal: float = 0.5, rough: float = 0.35) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	return m

func _mat(key: String, make: Callable) -> Material:
	if not mats.has(key):
		mats[key] = make.call()
	return mats[key]

func _part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b

func _prism(s: Vector3) -> PrismMesh:
	var p := PrismMesh.new()
	p.size = s
	return p

func _sphere(r: float, seg: int = 10) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = maxi(4, seg / 2)
	return s

func _build_world() -> void:
	root3d = Node3D.new()
	vp.add_child(root3d)
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = _shader_mat(SKY)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.5, 0.6)
	env.ambient_light_energy = 0.5
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	# Glow loses the Vulkan device on older Adreno drivers (Adreno 618 / Galaxy A52,
	# 2020 driver: the app dies ~10 s into play, 2026-12-06), so those phones go without it.
	var gpu_name := RenderingServer.get_video_adapter_name()
	env.glow_enabled = not ("Adreno" in gpu_name and gpu_name.to_int() < 700)
	env.glow_intensity = 0.5
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.3
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.set_glow_level(1, 1.0)
	env.set_glow_level(3, 1.0)
	env.set_glow_level(5, 0.7)
	env.fog_enabled = false   # see hazed() in the shaders
	env.fog_light_color = Color(0.5, 0.36, 0.3)
	env.fog_density = 0.012
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	root3d.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.8, 0.6)
	sun.light_energy = 1.0
	root3d.add_child(sun)
	sun.rotation = Vector3(-0.25, PI - 0.33, 0)   # low sun ahead and to the right
	cam = Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 78.0
	cam.far = 260.0
	var ca := CameraAttributesPractical.new()
	ca.dof_blur_far_enabled = true
	ca.dof_blur_far_distance = 55.0
	ca.dof_blur_far_transition = 40.0
	ca.dof_blur_amount = 0.06
	cam.attributes = ca
	root3d.add_child(cam)

	# The canyon: two long walls of displaced rock, a floor, arches overhead.
	walls = Node3D.new()
	root3d.add_child(walls)
	for sd in [-1.0, 1.0]:
		var pm := PlaneMesh.new()
		pm.orientation = PlaneMesh.FACE_X
		pm.size = Vector2(170.0, 26.0)
		pm.subdivide_width = 110
		pm.subdivide_depth = 22
		var m := _shader_mat(ROCK % [NOISE, 6.0])
		rock_mats.append(m)
		_part(walls, pm, m, Vector3(sd * WALL_X, FLOOR_Y + 11.0, -70.0), Vector3(0, 0.0 if sd < 0 else PI, 0))
	var fm := PlaneMesh.new()
	fm.size = Vector2(80.0, 200.0)
	floor_mat = _shader_mat(FLOOR % NOISE)
	_part(root3d, fm, floor_mat, Vector3(0, FLOOR_Y, -80.0))
	for i in ARCHES:
		var tm := TorusMesh.new()
		tm.inner_radius = WALL_X - 0.6
		tm.outer_radius = WALL_X + 2.2
		tm.rings = 28
		tm.ring_segments = 10
		var am := _shader_mat(ROCK % [NOISE, 99.0])
		am.set_shader_parameter("bump", 0.8)
		am.set_shader_parameter("lean", 0.0)
		rock_mats.append(am)
		arches.append(_part(root3d, tm, am, Vector3(0, FLOOR_Y + 2.0, -40.0 - i * ARCH_GAP), Vector3(PI / 2.0, 0, 0)))

	_build_ship()
	_build_boss()
	bullets_mm = _multi(_sphere(0.17, 8), _glow(Color(1.0, 0.3, 0.6), 4.0), MAX_BULLETS, false)
	shots_mm = _multi(_box(Vector3(0.07, 0.07, 0.9)), _glow(Color(0.35, 0.85, 1.0), 4.0), MAX_SHOTS, false)
	sparks_mm = _multi(_box(Vector3(0.09, 0.09, 0.09)), _shader_mat(SPARK), MAX_SPARKS, true)

func _multi(mesh: Mesh, mat: Material, n: int, colors: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.mesh = mesh
	mm.instance_count = n
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root3d.add_child(mi)
	return mm

func _build_ship() -> void:
	ship = Node3D.new()
	root3d.add_child(ship)
	var hull := _mat("ship_hull", _solid.bind(Color("2a1a5e"), 0.7, 0.3))
	var edge := _mat("ship_edge", _glow.bind(Color("29e6ff"), 3.0))
	var trim := _mat("ship_trim", _glow.bind(Color("ffae2b"), 2.5))
	_part(ship, _prism(Vector3(0.55, 1.9, 0.35)), hull, Vector3(0, 0, -0.1), Vector3(-PI / 2.0, 0, 0))
	_part(ship, _prism(Vector3(2.3, 0.9, 0.08)), hull, Vector3(0, -0.02, 0.25), Vector3(-PI / 2.0, 0, 0))
	for sd in [-1.0, 1.0]:
		_part(ship, _box(Vector3(0.05, 0.05, 0.8)), edge, Vector3(sd * 0.62, 0.0, 0.42), Vector3(0, sd * 0.95, 0))
		_part(ship, _box(Vector3(0.05, 0.25, 0.3)), trim, Vector3(sd * 1.1, 0.1, 0.62))
		_part(ship, _sphere(0.13, 8), _mat("ship_jet", _glow.bind(Color(1.0, 0.95, 0.85), 5.0)), Vector3(sd * 0.18, 0, 0.75))
		var fl := CylinderMesh.new()
		fl.top_radius = 0.12
		fl.bottom_radius = 0.0
		fl.height = 1.0
		fl.radial_segments = 8
		flames.append(_part(ship, fl, _mat("flame", _glow.bind(Color(1.0, 0.5, 0.15), 4.0)), Vector3(sd * 0.18, 0, 1.25), Vector3(PI / 2.0, 0, 0)))
	_part(ship, _sphere(0.16, 10), _mat("cockpit", _glow.bind(Color(0.3, 0.9, 1.0), 1.6)), Vector3(0, 0.15, -0.25))
	# The hitbox: the white dot.
	_part(ship, _sphere(0.1, 8), _mat("hitdot", _glow.bind(Color(1, 1, 1), 3.0)), Vector3(0, 0.25, 0))

func _build_boss() -> void:
	boss_node = Node3D.new()
	root3d.add_child(boss_node)
	boss_node.visible = false
	var hull := _mat("boss_hull", _solid.bind(Color("2a160c"), 0.8, 0.35))
	_part(boss_node, _box(Vector3(5.2, 0.9, 3.0)), hull, Vector3.ZERO)
	_part(boss_node, _prism(Vector3(6.2, 2.4, 0.5)), hull, Vector3(0, 0, -0.2), Vector3(-PI / 2.0, 0, 0))
	_part(boss_node, _box(Vector3(3.6, 0.7, 1.6)), hull, Vector3(0, 0.7, 0.2))
	for x in [-2.0, -1.2, 1.2, 2.0]:
		_part(boss_node, _sphere(0.28, 8), _mat("boss_gun", _glow.bind(Color("ff2bd6"), 2.5)), Vector3(x, 0.6, 0.6))
	boss_core = _part(boss_node, _sphere(0.5, 14), _glow(Color("ff4f9a"), 4.0), Vector3(0, 0.9, 0.9))
	laser = _part(root3d, _box(Vector3(1, 1, 1)), _glow(Color("ff2bd6"), 6.0), Vector3.ZERO)
	laser_sight = _part(root3d, _box(Vector3(1, 1, 1)), _glow(Color("ff2bd6"), 2.5), Vector3.ZERO)
	laser.visible = false
	laser_sight.visible = false

func _model(kind: String) -> Node3D:
	var n := Node3D.new()
	var col: Color = {"dart": Color("7dff3a"), "gunship": Color("c8ff3a"), "turret": Color("9b4dff"), "bomber": Color("ffae2b"),
		"rock": Color("ff8a3a"), "P": Color("5ad8ff"), "B": Color("ffae2b"), "1": Color("29e6ff")}[kind]
	var hull := _mat("hull_" + kind, _solid.bind(col.darkened(0.75), 0.6, 0.4))
	var glow := _mat("glow_" + kind, _glow.bind(col, 2.6))
	var body: MeshInstance3D
	match kind:
		"dart":
			body = _part(n, _prism(Vector3(1.1, 1.3, 0.22)), hull, Vector3.ZERO, Vector3(PI / 2.0, 0, 0))
			_part(n, _box(Vector3(1.0, 0.06, 0.06)), glow, Vector3(0, 0.12, -0.45))
		"gunship":
			body = _part(n, _box(Vector3(0.55, 0.4, 1.7)), hull, Vector3.ZERO)
			_part(n, _box(Vector3(2.0, 0.1, 0.55)), hull, Vector3(0, 0, -0.1))
			for sd in [-1.0, 1.0]:
				_part(n, _box(Vector3(0.08, 0.08, 0.7)), glow, Vector3(sd * 1.0, 0.08, -0.1))
		"turret":
			var c := CylinderMesh.new()
			c.top_radius = 0.35
			c.bottom_radius = 0.5
			c.height = 0.5
			c.radial_segments = 8
			body = _part(n, c, hull, Vector3.ZERO)
			_part(n, _box(Vector3(0.12, 0.12, 0.8)), glow, Vector3(0, 0.25, 0.4))
		"bomber":
			body = _part(n, _box(Vector3(0.8, 0.6, 2.4)), hull, Vector3.ZERO)
			_part(n, _box(Vector3(4.4, 0.14, 0.9)), hull, Vector3(0, 0, 0.1))
			for sd in [-1.0, 1.0]:
				_part(n, _box(Vector3(2.0, 0.08, 0.08)), glow, Vector3(sd * 1.2, 0.1, -0.35))
				_part(n, _sphere(0.18, 8), _mat("glow_bullet", _glow.bind(Color(1.0, 0.3, 0.6), 3.0)), Vector3(sd * 1.6, 0, 0.2))
		"rock":
			var m := _shader_mat(ROCK % [NOISE, 99.0])
			m.set_shader_parameter("bump", 0.35)
			m.set_shader_parameter("lean", 0.0)
			m.set_shader_parameter("tint", Color(0.42, 0.2, 0.1))
			rock_mats.append(m)
			body = _part(n, _sphere(1.0, 14), m, Vector3.ZERO)
		_:
			body = _part(n, _sphere(0.42, 12), glow, Vector3.ZERO)
			var l := Label3D.new()
			l.text = "1UP" if kind == "1" else kind
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			l.font_size = 64
			l.pixel_size = 0.012
			l.outline_size = 12
			l.position = Vector3(0, 0.9, 0)
			l.modulate = col.lerp(Color.WHITE, 0.4)
			n.add_child(l)
	if kind in ["dart", "gunship", "bomber"]:
		_part(n, _sphere(0.11, 6), _mat("flame", _glow.bind(Color(1.0, 0.5, 0.15), 4.0)), Vector3(0, 0, -0.9 if kind != "dart" else -0.55))
	n.set_meta("body", body)
	n.set_meta("hull", body.material_override)
	root3d.add_child(n)
	return n

## Reuses one node per thing each frame (hides the rest).
func _pool(kind: String, i: int) -> Node3D:
	var arr: Array = pools.get(kind, [])
	pools[kind] = arr
	while arr.size() <= i:
		arr.append(_model(kind))
	var n: Node3D = arr[i]
	n.visible = true
	return n

func _hide_from(kind: String, i: int) -> void:
	var arr: Array = pools.get(kind, [])
	for j in range(i, arr.size()):
		arr[j].visible = false

# ---------- every frame ----------

## `sparks`: the game's [pos, vel, life, colour] list; `anim_t` for blinking.
func tick(dt: float, sparks: Array, anim_t: float, boss_col: Color) -> void:
	if not on:
		return
	t += dt
	travel += dt * SPEED * lerpf(1.0, 0.8, open_k)
	open_k = move_toward(open_k, open_to, dt * 0.45)
	if open_to > 0.5 and open_k > 0.95:
		bars_to = 0.05
	bars = move_toward(bars, bars_to, dt * 0.05)
	flash = maxf(0.0, flash - dt * 1.6)
	var vx: float = (engine.pos.x - last_x) / maxf(dt, 0.001)
	last_x = engine.pos.x
	bank = lerpf(bank, clampf(vx / 500.0, -1.0, 1.0), minf(1.0, dt * 6.0))

	# Canyon: walls sink, arches pass overhead.
	walls.position.y = -open_k * 30.0
	for m in rock_mats:
		m.set_shader_parameter("travel", travel)
		m.set_shader_parameter("t", t)
	floor_mat.set_shader_parameter("travel", travel)
	floor_mat.set_shader_parameter("crack", 1.0 - open_k * 0.7)
	sky_mat.set_shader_parameter("open_k", open_k)
	for i in arches.size():
		var a: MeshInstance3D = arches[i]
		a.position.z = fmod(travel + i * ARCH_GAP, ARCH_GAP * ARCHES) - ARCH_GAP * ARCHES + 12.0
		a.position.y = FLOOR_Y + 2.0 - open_k * 30.0
	for m in rock_mats:
		m.set_shader_parameter("haze", lerpf(0.016, 0.007, open_k))
	floor_mat.set_shader_parameter("haze", lerpf(0.016, 0.007, open_k))

	# Chase camera: behind and above, sliding with the ship, banking.
	var sp := world(engine.pos)
	var cx := sp.x * 0.55
	cam.position = Vector3(cx, lerpf(5.4, 6.2, open_k), 3.6)
	cam.look_at(Vector3(cx * 0.8, -1.6, -17.0), Vector3.UP)
	cam.rotate_object_local(Vector3.BACK, -bank * 0.12)

	# The fighter.
	ship.visible = engine.state != "dead" and (engine.invuln <= 0.0 or fmod(anim_t, 0.16) < 0.09)
	ship.position = sp
	ship.rotation = Vector3(0.0, -bank * 0.15, -bank * 0.7)
	for f in flames:
		f.scale = Vector3(1, randf_range(0.7, 1.4), 1)

	# Boulders (the engine's asteroids).
	var n := 0
	for isl in engine.islands:
		var r: float = 0.0
		for q in isl.pts:
			r = maxf(r, (q as Vector2).length())
		var b := _pool("rock", n)
		b.position = world(isl.p)
		b.scale = Vector3(r * S * 0.9, r * S * 0.32, r * S * ZS * 0.8)
		b.rotation = Vector3(0.3, float(n) * 1.7, 0.2)
		n += 1
	_hide_from("rock", n)

	var counts := {}
	var white := _mat("hit", _glow.bind(Color(1, 1, 1), 2.0))
	for e in engine.enemies:
		var i: int = counts.get(e.kind, 0)
		counts[e.kind] = i + 1
		var node := _pool(e.kind, i)
		node.position = world(e.p, 0.35 if e.kind == "turret" else 0.0)
		var yaw := 0.0
		if e.kind == "turret":
			var to: Vector2 = engine.pos - e.p
			yaw = atan2(to.x, to.y)
		else:
			var v: Vector2 = e.get("v", Vector2(0, 1))
			yaw = atan2(v.x, maxf(v.y, 1.0)) * 0.6
		node.rotation = Vector3(0, yaw, sin(t * 3.0 + i) * 0.15)
		var body: MeshInstance3D = node.get_meta("body")
		body.material_override = white if e.hit > 0.0 else node.get_meta("hull")
	for kind in ["dart", "gunship", "turret", "bomber"]:
		_hide_from(kind, counts.get(kind, 0))

	var ni := {}
	for it in engine.items:
		var j: int = ni.get(it.kind, 0)
		ni[it.kind] = j + 1
		var node := _pool(it.kind, j)
		node.position = world(it.p, 0.3 + 0.2 * sin(anim_t * 5.0))
		node.rotation.y = anim_t * 2.0
	for kind in ["P", "B", "1"]:
		_hide_from(kind, ni.get(kind, 0))

	# The battleship.
	boss_node.visible = not engine.boss.is_empty()
	laser.visible = false
	laser_sight.visible = false
	if boss_node.visible:
		var b: Dictionary = engine.boss
		boss_node.position = world(b.p, 0.6)
		boss_node.rotation = Vector3(0, 0, sin(t * 0.8) * 0.05)
		var key := boss_col.to_html()
		if key != boss_key:
			boss_key = key
			boss_core.material_override = _glow(boss_col, 4.0)
		boss_core.scale = Vector3.ONE * (1.0 + 0.2 * sin(t * (9.0 + 4.0 * int(b.get("phase", 0)))))
		if b.hit > 0.0:
			boss_core.scale *= 1.3
		var lz: Dictionary = b.get("laser", {})
		if not lz.is_empty():
			var top := world(Vector2(lz.x, b.p.y + 40.0))
			var bottom := world(Vector2(lz.x, 1100.0))
			var mid := (top + bottom) / 2.0
			var length := absf(top.z - bottom.z)
			if lz.on <= 0.0:
				laser_sight.visible = fmod(anim_t, 0.2) < 0.13
				laser_sight.position = mid
				laser_sight.scale = Vector3(0.06, 0.06, length)
			else:
				laser.visible = true
				laser.position = mid
				laser.scale = Vector3(48.0 * S, 0.5, length)

	_fill(bullets_mm, engine.bullets, false)
	_fill(shots_mm, engine.shots, true)
	var k := 0
	for s in sparks:
		if k >= MAX_SPARKS:
			break
		var col: Color = s[3]
		sparks_mm.set_instance_transform(k, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * (0.6 + s[2])), world(s[0], fmod(k * 0.37, 0.8) - 0.2)))
		sparks_mm.set_instance_color(k, col * clampf(s[2] * 2.0, 0.0, 1.0))
		k += 1
	sparks_mm.visible_instance_count = k

	var pm: ShaderMaterial = post.material
	pm.set_shader_parameter("t", t)
	pm.set_shader_parameter("bars", bars)
	pm.set_shader_parameter("flash", flash * 0.5)

func _fill(mm: MultiMesh, list: Array, aim: bool) -> void:
	var n := mini(list.size(), mm.instance_count)
	for i in n:
		var o: Dictionary = list[i]
		var bs := Basis.IDENTITY
		if aim:
			var v: Vector2 = o.v
			bs = Basis(Vector3.UP, atan2(-v.x, -v.y))
		mm.set_instance_transform(i, Transform3D(bs, world(o.p)))
	mm.visible_instance_count = n
