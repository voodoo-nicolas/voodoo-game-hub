extends RefCounted

## The Runner's 3D kit (owner 2026-12-13: the game as a 3D space shooter, seen from inside or
## outside the ship). Everything the two 3D screens share: the SubViewport, the space sky (stars +
## nebula per sector), planets / suns / black holes / the gate / stations made in code, the ship
## models (Quaternius, CC0, games/runner2/models, see media/CREDITS.json) recoloured per side,
## engine flames, shield bubbles, laser beams, explosions, and the 2D pieces drawn over the 3D
## picture (cockpit frame, radar, target brackets).
## The rules stay flat: the engine and the battle sim work on a 2D plane (map pixels / arena units);
## the screens (runner2_flight.gd, runner2_battle3d.gd) place things with to3().

const D = preload("res://scripts/games/runner2/runner2_data.gd")

const MODELS := "res://games/runner2/models/"

## Ship model per hull (the player's by ship + tier) and per enemy colour family (the 2D sprite's
## name tells the family). Every Quaternius ship has its nose on +Z; ship() turns it to -Z.
const PLAYER_MODELS := {"moth": "Spaceship", "runner_1": "Striker", "runner_2": "Spitfire", "runner_3": "Insurgent", "runner_4": "Imperial"}
const PLAYER_LENGTH := {"moth": 3.0, "runner_1": 3.4, "runner_2": 4.0, "runner_3": 4.8, "runner_4": 5.8}
const ENEMY_MODELS := {
	"black": ["Omen", "Executioner", "Spaceship3"], "blue": ["Challenger", "Dispatcher", "Spaceship2"],
	"red": ["Zenith", "Executioner", "Spaceship3"], "green": ["Spaceship2", "Dispatcher", "Omen"],
	"ufo": ["Zenith", "Omen", "Challenger"]}
## Hue turn (0..1), saturation and brightness per side: the models are orange and grey.
const ENEMY_LOOK := {"black": [0.86, 0.55, 0.62], "blue": [0.52, 1.0, 1.0], "red": [0.93, 1.25, 1.0],
	"green": [0.25, 1.0, 1.0], "ufo": [0.68, 1.1, 1.05]}

## Sky per sector: space colour, two nebula colours, the star's light.
const MOODS := {
	"cradle_reach": {"base": Color(0.012, 0.016, 0.035), "a": Color(0.10, 0.32, 0.62), "b": Color(0.05, 0.50, 0.46), "light": Color(1.0, 0.93, 0.80), "seed": 1.7},
	"veil_expanse": {"base": Color(0.018, 0.012, 0.035), "a": Color(0.46, 0.20, 0.66), "b": Color(0.72, 0.26, 0.50), "light": Color(0.90, 0.93, 1.0), "seed": 5.3},
	"ember_drift": {"base": Color(0.030, 0.012, 0.012), "a": Color(0.70, 0.22, 0.10), "b": Color(0.80, 0.50, 0.14), "light": Color(1.0, 0.96, 0.92), "seed": 9.1},
	"hollow_deep": {"base": Color(0.006, 0.014, 0.016), "a": Color(0.05, 0.36, 0.34), "b": Color(0.22, 0.12, 0.42), "light": Color(0.62, 0.86, 0.90), "seed": 13.9},
}

## Planet looks by the world's arrival picture: [low, mid, high, atmosphere, bands, glow, scale].
const PLANETS := {
	"earth": [Color("14407a"), Color("2f7d4a"), Color("e8eef2"), Color("6fb4ff"), 0.0, 0.0, 2.4],
	"moon": [Color("5a5c63"), Color("8d9099"), Color("c4c6cc"), Color("9aa4b8"), 0.0, 0.0, 3.6],
	"port_moon": [Color("55504c"), Color("8a8279"), Color("c9c0b4"), Color("b0a898"), 0.0, 0.0, 3.6],
	"world_asteroid": [Color("3d3630"), Color("6e6255"), Color("a39582"), Color("8a7a66"), 0.0, 0.0, 4.2],
	"hazard_meteors": [Color("3a3238"), Color("6a5a60"), Color("a08c8c"), Color("8a6a70"), 0.0, 0.0, 4.2],
	"world_fire": [Color("ff7a1a"), Color("5a1c10"), Color("1c1210"), Color("ff6a2a"), 0.0, 1.6, 3.0],
	"world_fungus": [Color("3a1c5e"), Color("7a3fa6"), Color("3fd6c0"), Color("b06cff"), 0.0, 0.25, 3.0],
	"world_ice": [Color("7fb4d8"), Color("cfe6f4"), Color("ffffff"), Color("a8dcff"), 0.0, 0.0, 2.6],
	"world_jungle": [Color("0f3a3c"), Color("1f6b34"), Color("7fbf4a"), Color("7fe0a0"), 0.0, 0.0, 2.8],
	"world_rocky": [Color("5a2c1c"), Color("9a5a36"), Color("d4a47a"), Color("e09a6a"), 0.0, 0.0, 3.4],
	"world_sandy": [Color("9a6a34"), Color("d4a860"), Color("f0dca8"), Color("f0c890"), 0.6, 0.0, 2.2],
	"world_water": [Color("0c2f6a"), Color("1a6fb0"), Color("7fd8e8"), Color("6fd0ff"), 0.0, 0.0, 1.8],
	"sky_dragon": [Color("3a1c4a"), Color("a0407a"), Color("f0a070"), Color("ff8ac0"), 1.0, 0.0, 1.6],
	"sky_milkyway": [Color("1c2c5a"), Color("4a6ab0"), Color("c0d4f0"), Color("8ab0ff"), 1.0, 0.0, 1.6],
	"sky_ridge": [Color("4a3420"), Color("b07a40"), Color("f0d8a0"), Color("ffc880"), 1.0, 0.0, 1.6],
	"hazard_blackholes": [Color("1a1030"), Color("4a2a7a"), Color("9a6ad0"), Color("a070ff"), 1.0, 0.15, 1.6],
}

const NOISE := """
float hash3(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float noise3(vec3 x) {
	vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float fbm(vec3 p) { float a = 0.5; float s = 0.0; for (int i = 0; i < 4; i++) { s += a * noise3(p); p = p * 2.03 + vec3(7.1); a *= 0.5; } return s; }
"""

const SKY_SHADER := """
shader_type sky;
render_mode use_quarter_res_pass;
uniform vec3 base : source_color;
uniform vec3 neb_a : source_color;
uniform vec3 neb_b : source_color;
uniform float seed = 0.0;
%s
vec3 nebula(vec3 d) {
	float n = fbm(d * 1.6 + vec3(seed));
	float m = fbm(d * 3.1 - vec3(seed * 2.0) + vec3(n));
	vec3 c = base;
	c += neb_a * pow(smoothstep(0.40, 0.85, n), 1.5) * 0.55;
	c += neb_b * pow(smoothstep(0.48, 0.90, m), 2.0) * 0.40;
	float band = exp(-pow(d.y * 2.2 + (n - 0.5) * 0.8, 2.0) * 3.0);
	c += mix(neb_a, vec3(0.6, 0.6, 0.8), 0.5) * band * 0.12 * (0.5 + m);
	return c;
}
float star_layer(vec3 d, float cells, float cut) {
	vec3 p = d * cells;
	vec3 i = floor(p);
	float h = hash3(i);
	vec3 f = fract(p) - 0.5;
	return step(cut, h) * smoothstep(0.16, 0.0, length(f)) * (0.35 + 0.65 * fract(h * 57.0));
}
void sky() {
	if (AT_QUARTER_RES_PASS || AT_CUBEMAP_PASS) {
		COLOR = nebula(EYEDIR);
	} else {
		float s = star_layer(EYEDIR, 60.0, 0.988) * 1.2 + star_layer(EYEDIR, 130.0, 0.975) * 0.8 + star_layer(EYEDIR, 260.0, 0.97) * 0.45;
		COLOR = QUARTER_RES_COLOR.rgb + vec3(s) * vec3(0.92, 0.95, 1.0);
	}
}
"""

const PLANET_SHADER := """
shader_type spatial;
render_mode specular_disabled;
uniform vec3 col_a : source_color;
uniform vec3 col_b : source_color;
uniform vec3 col_c : source_color;
uniform vec3 atmo : source_color;
uniform float seed = 0.0;
uniform float bands = 0.0;
uniform float glow = 0.0;
uniform float scale = 2.4;
varying vec3 opos;
%s
void vertex() { opos = normalize(VERTEX); }
void fragment() {
	float n = fbm(opos * scale + vec3(seed));
	float b = fbm(vec3(seed, opos.y * 6.0 + n * 0.8, 0.5));
	float v = mix(n, b, bands);
	vec3 col = v < 0.46 ? mix(col_a, col_b, smoothstep(0.26, 0.46, v)) : mix(col_b, col_c, smoothstep(0.46, 0.68, v));
	ALBEDO = col;
	ROUGHNESS = 0.9;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = atmo * rim * 0.55 + col_a * glow * (1.0 - smoothstep(0.30, 0.50, v));
}
"""

const SUN_SHADER := """
shader_type spatial;
render_mode unshaded;
uniform vec3 col : source_color;
varying vec3 opos;
%s
void vertex() { opos = normalize(VERTEX); }
void fragment() {
	float n = fbm(opos * 3.0 + vec3(TIME * 0.08, 0.0, TIME * 0.05));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = col * (0.42 + n * 0.62) + vec3(1.0, 0.75, 0.4) * rim * 0.22;
}
"""

## A soft round glow on a camera-facing quad (sun halo, black hole ring light, gate core).
const HALO_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 col : source_color;
uniform float hole = 0.0;
uniform float swirl = 0.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float a = pow(clamp(1.0 - d, 0.0, 1.0), 2.2) * smoothstep(hole, hole + 0.12, d);
	a *= 1.0 + swirl * sin(atan(p.y, p.x) * 3.0 + TIME * 1.5 + d * 9.0) * 0.5;
	ALBEDO = col.rgb * a * col.a;
}
"""

## A flat ring of light (accretion disc, gate surface): a horizontal quad.
const DISC_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 col : source_color;
uniform float inner = 0.35;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float a = smoothstep(inner, inner + 0.08, d) * pow(clamp(1.0 - d, 0.0, 1.0), 1.4);
	a *= 0.7 + 0.3 * sin(atan(p.y, p.x) * 5.0 - TIME * 1.2 + d * 14.0);
	ALBEDO = col.rgb * a * col.a * 2.0;
}
"""

## Ship paint: the model's own picture with its hue turned (one model, many sides).
const SHIP_SHADER := """
shader_type spatial;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec4 base : source_color = vec4(1.0);
uniform float hue = 0.0;
uniform float sat = 1.0;
uniform float val = 1.0;
uniform float use_vc = 0.0;
uniform float metal = 0.35;
uniform float rough = 0.5;
uniform float ghost = 0.0;
uniform vec4 tint : source_color = vec4(0.0);   // a faction's paint: colour, alpha = how much
vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-6)), d / (q.x + 1e-6), q.x);
}
vec3 hsv2rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}
void fragment() {
	vec3 c = texture(tex, UV).rgb * base.rgb * mix(vec3(1.0), COLOR.rgb, use_vc);
	vec3 h = rgb2hsv(c);
	h.x = fract(h.x + hue);
	h.y = clamp(h.y * sat, 0.0, 1.0);
	h.z = clamp(h.z * val, 0.0, 1.0);
	vec3 outc = hsv2rgb(h);
	float luma = dot(outc, vec3(0.3, 0.59, 0.11));
	ALBEDO = mix(outc, tint.rgb * (0.35 + luma), tint.a);
	METALLIC = metal;
	ROUGHNESS = rough;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	EMISSION = vec3(0.35, 0.9, 1.0) * rim * ghost;
}
"""

const SHIELD_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;
uniform vec4 col : source_color;
uniform float power = 0.0;
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	ALBEDO = col.rgb * (pow(rim, 3.0) * 0.9 + 0.01) * power;
}
"""

static var _shaders := {}
static var _scenes := {}
static var _norm := {}
static var _ship_mats := {}
static var _rocks: Array = []
static var _white: Texture2D = null

static func _shader(key: String, code: String) -> Shader:
	if not _shaders.has(key):
		var sh := Shader.new()
		sh.code = code % NOISE if code.contains("%s") else code
		_shaders[key] = sh
	return _shaders[key]

static func _mat(key: String, code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader(key, code)
	return m

## Map / arena point -> 3D (x stays x, the plane's y becomes z).
static func to3(p: Vector2, k: float = 1.0, up: float = 0.0) -> Vector3:
	return Vector3(p.x * k, up, p.y * k)

## Rotation about Y that points a node's -Z along the plane angle `h` (0 = +x).
static func yaw_of(h: float) -> float:
	return -h - PI / 2.0

# ================================================================ viewport + sky

## A full-rect 3D picture under `parent`'s later children. Returns the SubViewport.
static func viewport(parent: Control) -> SubViewport:
	var vc := SubViewportContainer.new()
	vc.name = "View3D"
	vc.stretch = true
	vc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(vc)
	vc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	# MSAA loses the Vulkan device on older Adreno drivers (Galaxy A52, checked 2026-12-13 in Thrust).
	vp.msaa_3d = Viewport.MSAA_DISABLED if _old_adreno() else Viewport.MSAA_2X
	vc.add_child(vp)
	return vp

static func _old_adreno() -> bool:
	var gpu := RenderingServer.get_video_adapter_name()
	return "Adreno" in gpu and gpu.to_int() < 700

static func environment(sector: String) -> WorldEnvironment:
	var mood: Dictionary = MOODS.get(sector, MOODS.cradle_reach)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := _mat("sky", SKY_SHADER)
	sm.set_shader_parameter("base", mood.base)
	sm.set_shader_parameter("neb_a", mood.a)
	sm.set_shader_parameter("neb_b", mood.b)
	sm.set_shader_parameter("seed", float(mood.seed))
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(mood.a).lerp(Color(0.5, 0.55, 0.7), 0.6)
	env.ambient_light_energy = 0.38
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = not _old_adreno()
	env.glow_hdr_threshold = 1.2
	env.glow_intensity = 0.7
	env.glow_bloom = 0.08
	we.environment = env
	return we

# ================================================================ bodies

static func _sphere(r: float, segs: int = 48) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = segs
	m.rings = segs / 2
	return m

static func planet(view: String, r: float, seed_v: float) -> MeshInstance3D:
	var look: Array = PLANETS.get(view, PLANETS.world_rocky)
	var mi := MeshInstance3D.new()
	mi.mesh = _sphere(r)
	var m := _mat("planet", PLANET_SHADER)
	m.set_shader_parameter("col_a", look[0])
	m.set_shader_parameter("col_b", look[1])
	m.set_shader_parameter("col_c", look[2])
	m.set_shader_parameter("atmo", look[3])
	m.set_shader_parameter("bands", float(look[4]))
	m.set_shader_parameter("glow", float(look[5]))
	m.set_shader_parameter("scale", float(look[6]))
	m.set_shader_parameter("seed", seed_v)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.rotation.z = 0.25 + fmod(seed_v, 0.4)
	return mi

static func halo(size: float, col: Color, hole: float = 0.0, swirl: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	mi.mesh = q
	var m := _mat("halo", HALO_SHADER)
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("hole", hole)
	m.set_shader_parameter("swirl", swirl)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = size
	return mi

static func disc(size: float, col: Color, inner: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(size, size)
	mi.mesh = q
	var m := _mat("disc", DISC_SHADER)
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("inner", inner)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

## A star: the burning ball, its halo and the light it gives the whole sector.
static func sun(r: float, col: Color) -> Node3D:
	var n := Node3D.new()
	var ball := MeshInstance3D.new()
	ball.mesh = _sphere(r)
	var m := _mat("sun", SUN_SHADER)
	m.set_shader_parameter("col", Color(col.r, col.g * 0.80, col.b * 0.52))   # the surface burns warmer than its light
	ball.material_override = m
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(ball)
	n.add_child(halo(r * 4.2, Color(col.r, col.g * 0.85, col.b * 0.6, 0.20)))
	var l := OmniLight3D.new()
	l.light_color = col.lerp(Color.WHITE, 0.6)
	l.light_energy = 1.25
	l.omni_range = 6000.0
	l.omni_attenuation = 0.02
	n.add_child(l)
	return n

## A black hole: a ball that eats light, a tilted disc of fire and a faint glow.
static func black_hole(r: float, col: Color) -> Node3D:
	var n := Node3D.new()
	var ball := MeshInstance3D.new()
	ball.mesh = _sphere(r)
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color.BLACK
	ball.material_override = bm
	n.add_child(ball)
	var dsc := disc(r * 6.0, Color(col, 0.9), 0.36)
	dsc.rotation_degrees = Vector3(12, 0, 8)
	n.add_child(dsc)
	n.add_child(halo(r * 5.0, Color(col, 0.35), 0.42))
	return n

static func _metal(col: Color, emit: Color = Color.BLACK, energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = 0.6
	m.roughness = 0.45
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = energy
	return m

static func glow_mat(col: Color, energy: float = 2.0, add: bool = true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(col.r * energy, col.g * energy, col.b * energy, col.a)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

## The port above a world: a ring station with lit windows (where the ship docks).
static func station(size: float, col: Color) -> Node3D:
	var n := Node3D.new()
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = size * 0.78
	tm.outer_radius = size
	tm.rings = 24
	tm.ring_segments = 8
	ring.mesh = tm
	ring.material_override = _metal(Color(0.55, 0.58, 0.64))
	n.add_child(ring)
	var hub := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = size * 0.22
	cm.bottom_radius = size * 0.22
	cm.height = size * 0.9
	cm.radial_segments = 10
	hub.mesh = cm
	hub.material_override = _metal(Color(0.42, 0.45, 0.52), col, 1.4)
	n.add_child(hub)
	for i in 3:
		var arm := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(size * 1.7, size * 0.07, size * 0.07)
		arm.mesh = bx
		arm.rotation.y = i * PI / 3.0
		arm.material_override = ring.material_override
		n.add_child(arm)
	var lamp := MeshInstance3D.new()
	var lt := TorusMesh.new()
	lt.inner_radius = size * 1.0
	lt.outer_radius = size * 1.04
	lt.rings = 24
	lt.ring_segments = 4
	lamp.mesh = lt
	lamp.material_override = glow_mat(col, 1.6, false)
	n.add_child(lamp)
	return n

## The sector's jump gate: a standing ring with a swirling surface.
static func gate(r: float) -> Node3D:
	var n := Node3D.new()
	var spin := Node3D.new()
	spin.name = "Spin"
	n.add_child(spin)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = r * 0.86
	tm.outer_radius = r
	tm.rings = 40
	tm.ring_segments = 8
	ring.mesh = tm
	ring.material_override = _metal(Color(0.36, 0.30, 0.50), Color(0.7, 0.4, 1.0), 0.6)
	ring.rotation_degrees.x = 90
	spin.add_child(ring)
	for i in 8:
		var lamp := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(r * 0.10, r * 0.10, r * 0.22)
		lamp.mesh = bx
		lamp.material_override = glow_mat(Color(0.8, 0.55, 1.0), 1.25, false)
		var a := i * TAU / 8.0
		lamp.position = Vector3(cos(a), sin(a), 0.0) * r * 0.93
		spin.add_child(lamp)
	var core := halo(r * 1.9, Color(0.62, 0.40, 1.0, 0.85), 0.0, 1.0)
	n.add_child(core)
	return n

## A handful of lumpy rock meshes, made once (belts and battle scenery use them by MultiMesh).
static func rock_mesh(i: int) -> ArrayMesh:
	if _rocks.is_empty():
		for k in 3:
			var rng := RandomNumberGenerator.new()
			rng.seed = 77 + k * 13
			var src := SphereMesh.new()
			src.radius = 1.0
			src.height = 2.0
			src.radial_segments = 10
			src.rings = 6
			var arr := src.get_mesh_arrays()
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var lump := {}
			for v in verts.size():
				var key := (verts[v] * 50.0).round()
				if not lump.has(key):
					lump[key] = rng.randf_range(0.62, 1.18)
				verts[v] = verts[v] * float(lump[key]) * Vector3(1.0, 0.8, 0.9 + k * 0.12)
			arr[Mesh.ARRAY_VERTEX] = verts
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			for t in idx:
				st.add_vertex(verts[t])
			st.generate_normals()
			var am := st.commit()
			var rm := StandardMaterial3D.new()
			rm.albedo_color = Color(0.36, 0.33, 0.31)
			rm.roughness = 1.0
			am.surface_set_material(0, rm)
			_rocks.append(am)
	return _rocks[i % _rocks.size()]

## `count` rocks scattered by `place` (func(i, rng) -> Transform3D) as one draw call.
static func rocks(count: int, seed_v: int, place: Callable) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = rock_mesh(seed_v)
	mm.instance_count = count
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	for i in count:
		mm.set_instance_transform(i, place.call(i, rng))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mmi

static func rock_xform(rng: RandomNumberGenerator, at: Vector3, size: float) -> Transform3D:
	var b := Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)).scaled(Vector3.ONE * size)
	return Transform3D(b, at)

# ================================================================ ships

static func _meshes(root: Node) -> Array:
	var out: Array = []
	var stack: Array = [[root, (root as Node3D).transform if root is Node3D else Transform3D()]]
	if root is MeshInstance3D and (root as MeshInstance3D).mesh != null:
		out.append([root, stack[0][1]])
	while stack.size() > 0:
		var n = stack.pop_back()
		for ch in (n[0] as Node).get_children():
			var tr: Transform3D = n[1]
			if ch is Node3D:
				tr = tr * (ch as Node3D).transform
				if ch is MeshInstance3D and (ch as MeshInstance3D).mesh != null:
					out.append([ch, tr])
			stack.append([ch, tr])
	return out

static func _scene(name: String) -> PackedScene:
	if _scenes.has(name):
		return _scenes[name]
	var path := MODELS + "Ship_" + name + ".scn"   # baked by tools/runner2_bake.gd
	var ps: PackedScene = null
	if ResourceLoader.exists(path):
		ps = load(path) as PackedScene
		var n: Node3D = ps.instantiate()
		var box := AABB()
		var first := true
		for mi in _meshes(n):
			var bb: AABB = (mi[1] as Transform3D) * ((mi[0] as MeshInstance3D).mesh as Mesh).get_aabb()
			box = bb if first else box.merge(bb)
			first = false
		_norm[name] = [1.0 / maxf(maxf(box.size.x, box.size.z), 0.01), box.get_center()]
		n.free()
	_scenes[name] = ps
	return ps

static func _paint(src: Material, look: Array, ghost: float) -> Material:
	var key := "%d:%s:%s" % [src.get_instance_id() if src != null else 0, look, ghost]
	if _ship_mats.has(key):
		return _ship_mats[key]
	if _white == null:
		var img := Image.create(2, 2, false, Image.FORMAT_RGB8)
		img.fill(Color.WHITE)
		_white = ImageTexture.create_from_image(img)
	var m := _mat("ship", SHIP_SHADER)
	var bm := src as BaseMaterial3D
	m.set_shader_parameter("tex", bm.albedo_texture if bm != null and bm.albedo_texture != null else _white)
	m.set_shader_parameter("base", bm.albedo_color if bm != null else Color(0.6, 0.6, 0.65))
	m.set_shader_parameter("use_vc", 1.0 if bm != null and bm.vertex_color_use_as_albedo else 0.0)
	m.set_shader_parameter("hue", float(look[0]))
	m.set_shader_parameter("sat", float(look[1]))
	m.set_shader_parameter("val", float(look[2]))
	m.set_shader_parameter("ghost", ghost)
	m.set_shader_parameter("tint", look[3] if look.size() > 3 else Color(0, 0, 0, 0))
	_ship_mats[key] = m
	return m

## A ship model `length` long, nose along -Z, centred. look = [hue turn, saturation, brightness].
## Falls back to a plain dart when the model file is missing.
static func ship(model: String, length: float, look: Array = [0.0, 1.0, 1.0], ghost: float = 0.0) -> Node3D:
	var holder := Node3D.new()
	var src := _scene(model)
	if src == null:
		var mi := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(length * 0.6, length, length * 0.18)
		mi.mesh = pm
		mi.rotation_degrees.x = -90
		mi.material_override = _metal(Color(0.6, 0.62, 0.7))
		holder.add_child(mi)
		return holder
	var n: Node3D = src.instantiate()
	var norm: Array = _norm[model]
	var k: float = float(norm[0]) * length
	n.scale = n.scale * k
	n.position = -(norm[1] as Vector3) * k
	var turn := Node3D.new()
	turn.rotation.y = PI
	turn.add_child(n)
	holder.add_child(turn)
	for it in _meshes(n):
		var mi2: MeshInstance3D = it[0]
		for s in mi2.mesh.get_surface_count():
			mi2.set_surface_override_material(s, _paint(mi2.get_active_material(s), look, ghost))
	return holder

static func player_key(e) -> String:
	return "moth" if e.ship != "runner" else "runner_%d" % clampi(int(e.tier), 1, 4)

## The player's ship from the engine: model by hull tier, gold when the paint job is on.
static func player_ship(e) -> Node3D:
	var key := player_key(e)
	var look := [0.0, 1.0, 1.0]
	if e.ship != "runner":
		look = [0.30, 0.8, 0.95]
	var fpaint: Array = load("res://scripts/games/runner2/runner2_estate.gd").paint_look(e)   # a faction's colours
	if not fpaint.is_empty():
		look = fpaint
	if str(e.flags.get("paint", "")) == "vend" and e.flags.get("paint_on", true):
		look = [0.03, 1.4, 1.1]
	return ship(str(PLAYER_MODELS[key]), float(PLAYER_LENGTH[key]), look, 0.5 if e.ghost_core() else 0.0)

static func enemy_family(sprite: String) -> String:
	for f in ["black", "blue", "red", "green"]:
		if sprite.contains("_" + f):
			return f
	return "ufo"

static func enemy_ship(sprite: String, length: float = 3.2) -> Node3D:
	var fam := enemy_family(sprite)
	var list: Array = ENEMY_MODELS[fam]
	return ship(str(list[sprite.to_int() % list.size()]), length, ENEMY_LOOK[fam])

## An engine flame out of the tail (a ship's tail is +Z): scale.z = how hard it burns.
static func flame(width: float, col: Color = Color(0.30, 0.62, 1.0, 0.75)) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = width
	cm.bottom_radius = 0.0
	cm.height = 1.0
	cm.radial_segments = 8
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = glow_mat(col, 1.7)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pivot := MeshInstance3D.new()   # the cone lies along +Z, its wide end at the hull
	mi.rotation_degrees.x = -90
	mi.position.z = 0.5
	pivot.add_child(mi)
	return pivot

static func shield(r: float, col: Color = Color(0.35, 0.75, 1.0)) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _sphere(r, 24)
	var m := _mat("shield", SHIELD_SHADER)
	m.set_shader_parameter("col", col)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

# ================================================================ shots and blasts

static func beam(col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = Vector3.ONE
	mi.mesh = bx
	mi.material_override = glow_mat(col, 1.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	return mi

static func place_beam(mi: MeshInstance3D, a: Vector3, b: Vector3, width: float, alpha: float) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.05:
		mi.visible = false
		return
	var up := Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT
	var basis := Basis.looking_at(d / l, up)
	mi.transform = Transform3D(basis.scaled_local(Vector3(width, width, l)), (a + b) / 2.0)
	mi.transparency = clampf(1.0 - alpha, 0.0, 1.0)
	mi.visible = true

## A blast at `at`: a flash ball, sparks, a light. Frees itself.
static func explode(parent: Node3D, at: Vector3, size: float, col: Color = Color(1.0, 0.62, 0.22)) -> void:
	var n := Node3D.new()
	parent.add_child(n)
	n.position = at
	var ball := MeshInstance3D.new()
	ball.mesh = _sphere(1.0, 16)
	ball.material_override = glow_mat(Color(col, 0.9), 2.4)
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ball.scale = Vector3.ONE * size * 0.2
	n.add_child(ball)
	var sparks := CPUParticles3D.new()
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.amount = 28
	sparks.lifetime = 0.8
	sparks.direction = Vector3.UP
	sparks.spread = 180.0
	sparks.gravity = Vector3.ZERO
	sparks.initial_velocity_min = size * 2.0
	sparks.initial_velocity_max = size * 5.0
	sparks.scale_amount_min = size * 0.05
	sparks.scale_amount_max = size * 0.12
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	sparks.mesh = bm
	sparks.material_override = glow_mat(Color(1.0, 0.85, 0.5), 2.4, false)
	n.add_child(sparks)
	sparks.emitting = true
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = 4.0
	l.omni_range = size * 8.0
	n.add_child(l)
	var tw := n.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ball, "scale", Vector3.ONE * size, 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(ball, "transparency", 1.0, 0.45)
	tw.tween_property(l, "light_energy", 0.0, 0.5)
	tw.chain().tween_interval(0.6)
	tw.chain().tween_callback(n.queue_free)

# ================================================================ space dust (the feel of speed)

## Streaks around the camera that slide past as the ship moves. update_dust() keeps them near.
static func dust(count: int = 70) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bx := BoxMesh.new()
	bx.size = Vector3(0.04, 0.04, 1.0)
	mm.mesh = bx
	mm.instance_count = count
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = glow_mat(Color(0.75, 0.85, 1.0, 0.55), 1.2)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.extra_cull_margin = 10000.0
	var pts := PackedVector3Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in count:
		pts.append(Vector3(rng.randf(), rng.randf(), rng.randf()))
	mmi.set_meta("pts", pts)
	return mmi

static func update_dust(mmi: MultiMeshInstance3D, centre: Vector3, vel: Vector3, box: float = 70.0) -> void:
	var pts: PackedVector3Array = mmi.get_meta("pts")
	var mm := mmi.multimesh
	var speed := vel.length()
	var basis := Basis.IDENTITY
	if speed > 0.5:
		var dir := vel / speed
		basis = Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
	basis = basis.scaled_local(Vector3(1.0, 1.0, clampf(speed * 0.06, 0.05, 3.0)))
	for i in pts.size():
		var p := pts[i] * box
		var o := Vector3(fposmod(p.x - centre.x, box), fposmod(p.y - centre.y, box), fposmod(p.z - centre.z, box)) - Vector3.ONE * box / 2.0
		# a streak right in front of the lens would be a fat white bar: hide the nearest ones
		mm.set_instance_transform(i, Transform3D(basis if o.length() > 6.0 else Basis.from_scale(Vector3.ZERO), centre + o))

# ================================================================ 2D pieces over the 3D picture

## Where a 3D point lands on the screen; ok = false when it is behind the camera.
static func project(cam: Camera3D, p: Vector3) -> Dictionary:
	if cam.is_position_behind(p):
		return {"ok": false, "at": Vector2.ZERO}
	return {"ok": true, "at": cam.unproject_position(p)}

## Four corner brackets around a point.
static func brackets(ci: CanvasItem, at: Vector2, r: float, col: Color, w: float = 2.0) -> void:
	var c := r * 0.4
	var pts := PackedVector2Array()
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var corner := at + Vector2(sx, sy) * r
			pts.append(corner)
			pts.append(corner - Vector2(sx * c, 0))
			pts.append(corner)
			pts.append(corner - Vector2(0, sy * c))
	ci.draw_multiline(pts, col, w)

## An arrow on the screen's edge pointing at something out of view (`dir`: screen direction).
static func edge_arrow(ci: CanvasItem, size: Vector2, dir: Vector2, col: Color, top: float = 60.0) -> Vector2:
	var mid := Vector2(size.x / 2.0, (size.y + top) / 2.0)
	var half := Vector2(size.x / 2.0 - 46.0, (size.y - top) / 2.0 - 46.0)
	var d := dir.normalized() if dir.length() > 0.001 else Vector2.UP
	var k := minf(half.x / maxf(absf(d.x), 0.001), half.y / maxf(absf(d.y), 0.001))
	var at := mid + d * k
	var n := d.orthogonal()
	ci.draw_colored_polygon(PackedVector2Array([at + d * 18.0, at - d * 8.0 + n * 12.0, at - d * 8.0 - n * 12.0]), col)
	return at

## A round scope: `blips` = [[offset (already turned so ahead = up, in scope radii), colour, size]].
static func radar(ci: CanvasItem, at: Vector2, r: float, blips: Array, col: Color) -> void:
	ci.draw_circle(at, r, Color(0.0, 0.05, 0.08, 0.72))
	ci.draw_arc(at, r, 0, TAU, 40, Color(col, 0.9), 2.0, true)
	ci.draw_arc(at, r * 0.5, 0, TAU, 28, Color(col, 0.3), 1.0, true)
	ci.draw_multiline(PackedVector2Array([at + Vector2(0, -r), at + Vector2(0, r), at + Vector2(-r, 0), at + Vector2(r, 0)]), Color(col, 0.22), 1.0)
	ci.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -7), at + Vector2(5, 5), at + Vector2(-5, 5)]), Color.WHITE)
	for b in blips:
		var o: Vector2 = b[0]
		var s: float = float(b[2])
		var p := at + o.limit_length(0.92) * r
		ci.draw_rect(Rect2(p - Vector2(s, s) / 2.0, Vector2(s, s)), b[1], o.length() <= 0.92)

## The view from the pilot's seat: canopy struts and a dashboard along the bottom. Returns the
## dashboard's top edge (y) so the caller can put its gauges on it.
static func cockpit(ci: CanvasItem, size: Vector2, col: Color, t: float) -> float:
	var w := size.x
	var h := size.y
	var dy := h * 0.76
	var dark := Color(0.05, 0.06, 0.085)
	var edge := Color(col, 0.75)
	# struts from the canopy's top to the dashboard
	for sx in [0.0, 1.0]:
		var f := func(x: float) -> float: return x * w if sx == 0.0 else (1.0 - x) * w
		ci.draw_colored_polygon(PackedVector2Array([Vector2(f.call(0.085), 0), Vector2(f.call(0.115), 0),
			Vector2(f.call(0.20), dy), Vector2(f.call(0.15), dy)]), dark)
		ci.draw_line(Vector2(f.call(0.115), 0), Vector2(f.call(0.20), dy), Color(col, 0.35), 2.0)
	# the dashboard, raised in the middle for the scope
	var top := PackedVector2Array([Vector2(0, dy + h * 0.05), Vector2(w * 0.15, dy), Vector2(w * 0.36, dy),
		Vector2(w * 0.41, dy - h * 0.10), Vector2(w * 0.59, dy - h * 0.10), Vector2(w * 0.64, dy), Vector2(w * 0.85, dy),
		Vector2(w, dy + h * 0.05)])
	var poly := PackedVector2Array(top)
	poly.append(Vector2(w, h))
	poly.append(Vector2(0, h))
	ci.draw_colored_polygon(poly, dark)
	ci.draw_polyline(top, edge, 2.5)
	# a slow pulse of light along the console
	var glow := 0.5 + 0.5 * sin(t * 2.0)
	ci.draw_line(Vector2(w * 0.42, dy - h * 0.085), Vector2(w * 0.58, dy - h * 0.085), Color(col, 0.25 + 0.25 * glow), 3.0)
	return dy

## A labelled bar on the dashboard.
static func gauge(ci: CanvasItem, font: Font, at: Vector2, width: float, name: String, frac: float, col: Color) -> void:
	ci.draw_string(font, at + Vector2(0, -4), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.75, 0.82, 0.9))
	ci.draw_rect(Rect2(at, Vector2(width, 9)), Color(0, 0, 0, 0.6))
	ci.draw_rect(Rect2(at, Vector2(width * clampf(frac, 0.0, 1.0), 9)), col)
	ci.draw_rect(Rect2(at, Vector2(width, 9)), Color(col, 0.6), false, 1.0)
