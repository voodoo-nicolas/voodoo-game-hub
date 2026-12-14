extends Node3D

## Star Runner Reloaded: the rail shooter drawn in 3D. Reads star_runner_engine.gd
## each frame; nothing here changes the game, it only draws it.
## Owner 2026-12-13 ("star runner should be on different planets"): the neon city
## moved to Sky Strike; every stage now flies over another world. Five planets
## (red dunes, an ice moon under a ringed giant, a lava world, a jungle moon, a
## crystal world), each with its own ground, sky, light, haze, weather and
## glow, cycling with the stages. The ground is the shared terrain generator
## (terrain_gen.gd): a valley round the flight lane with the land rising to
## both sides. Stage looks: planet = low through the valley (towers are rock
## spires with a glowing crystal tip), skyline = among the mesas (bridges are
## rock arches across the lane), belt = high above the land between asteroids,
## space = in orbit, the planet's curve below.
##
## Engine to world: X = x, Y = -y * VS, Z = -z (the ship sits at z 0, the camera
## Z0 behind it). The camera is an off-centre frustum that matches the Classic 2D
## projection exactly (_proj in star_runner_game.gd), so what you see is where the
## hit tests are. The land scrolls towards the camera (two copies of one strip of
## terrain that tiles end to start).

const TerrainGen = preload("res://scripts/games/star_runner/terrain_gen.gd")
const VS := 1.6               # the Classic view's vertical stretch (V_STRETCH)
const Z0 := 2.0
const STRIP := 240.0          # length of one strip of land
const GW := 56                # terrain columns (finer near the lane)
const GH := 120               # terrain rows along one strip
const BLEND := 16             # rows blended so the strip's end meets its start
const HALF_W := 75.0          # the land reaches this far to each side
const ROCKS := 70             # boulders scattered along each strip
const MAX_SHOTS := 96
## Height of the land under the flight lane per stage look (how high above it we fly).
const LIFT := {"planet": 0.0, "skyline": 0.0, "belt": 70.0, "space": 400.0}
## The worlds, one per stage in turn. Colours are screen colours. glow: 0 none,
## 1 lava in the lows, 2 veins on the slopes, 3 cracks in the ice. land: TerrainGen knobs.
const PLANETS := [
	{"name": "Red Dunes", "low": Color(0.46, 0.24, 0.14), "mid": Color(0.74, 0.47, 0.3), "high": Color(0.93, 0.77, 0.58),
		"cliff": Color(0.36, 0.17, 0.1), "top": Color(0.16, 0.08, 0.1), "hor": Color(0.92, 0.62, 0.44),
		"sun": Color(1.0, 0.85, 0.6), "glow": 0, "glow_col": Color(1.0, 0.5, 0.15), "moons": 2, "ring": 0.0,
		"weather": "dust", "amp": 26.0, "land": {"hill": 9.0, "warp": 1.0, "ridge": 0.15, "macro": 0.6}},
	{"name": "Ice Moon", "low": Color(0.5, 0.62, 0.76), "mid": Color(0.72, 0.82, 0.92), "high": Color(0.9, 0.95, 1.0),
		"cliff": Color(0.26, 0.36, 0.52), "top": Color(0.02, 0.04, 0.12), "hor": Color(0.36, 0.6, 0.84),
		"sun": Color(0.85, 0.95, 1.0), "glow": 3, "glow_col": Color(0.3, 0.9, 1.0), "moons": 0, "ring": 1.0,
		"weather": "snow", "amp": 34.0, "land": {"hill": 8.0, "ridge": 0.7, "curve": 1.4, "macro": 0.8}},
	{"name": "Lava World", "low": Color(0.12, 0.06, 0.05), "mid": Color(0.2, 0.12, 0.1), "high": Color(0.32, 0.22, 0.2),
		"cliff": Color(0.08, 0.05, 0.05), "top": Color(0.06, 0.01, 0.02), "hor": Color(0.55, 0.16, 0.08),
		"sun": Color(1.0, 0.55, 0.3), "glow": 1, "glow_col": Color(1.0, 0.38, 0.06), "moons": 1, "ring": 0.0,
		"weather": "embers", "amp": 30.0, "land": {"hill": 10.0, "ridge": 0.45, "valleys": 0.4, "macro": 0.7}},
	{"name": "Jungle Moon", "low": Color(0.08, 0.3, 0.22), "mid": Color(0.15, 0.5, 0.3), "high": Color(0.45, 0.7, 0.4),
		"cliff": Color(0.2, 0.22, 0.25), "top": Color(0.1, 0.03, 0.2), "hor": Color(0.6, 0.35, 0.75),
		"sun": Color(1.0, 0.9, 0.75), "glow": 2, "glow_col": Color(0.3, 1.0, 0.6), "moons": 2, "ring": 0.0,
		"weather": "spores", "amp": 24.0, "land": {"hill": 12.0, "warp": 0.8, "ridge": 0.1, "macro": 1.0}},
	{"name": "Crystal World", "low": Color(0.16, 0.1, 0.3), "mid": Color(0.3, 0.2, 0.5), "high": Color(0.6, 0.5, 0.85),
		"cliff": Color(0.12, 0.08, 0.22), "top": Color(0.02, 0.01, 0.06), "hor": Color(0.45, 0.25, 0.8),
		"sun": Color(0.9, 0.8, 1.0), "glow": 2, "glow_col": Color(0.85, 0.35, 1.0), "moons": 1, "ring": 1.0,
		"weather": "sparkle", "amp": 30.0, "land": {"hill": 9.0, "terrace": 5, "terrace_soft": 0.3, "ridge": 0.3}},
]
## The player's ship: a library model (Quaternius Ultimate Spaceships "Omen", CC0),
## the model's nose is +Z (turned round here), about SHIP_LEN long. Older packs without
## it fall back to the faceted delta fighter built in code.
const SHIP_MODEL := "res://games/star_runner/models/Omen.glb"
const SHIP_LEN := 0.78
const ROCK_MODELS := ["res://games/star_runner/models/Rock_1.glb", "res://games/star_runner/models/Rock_4.glb",
	"res://games/star_runner/models/Rock_6.glb"]

const NOISE := """
// No sin(): it loses precision far from the origin on phones and makes blocky patterns.
float hash(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) { return vnoise(p) * 0.6 + vnoise(p * 2.3) * 0.28 + vnoise(p * 5.1) * 0.12; }
vec3 lin(vec3 c) { return pow(max(c, vec3(0.0)), vec3(2.2)); }   // colours are picked as screen colours
"""

## The land: coloured by height (UV.x, 0..1 from the generator), slope and noise;
## lava / veins / ice cracks glow; distance haze in the sky's horizon colour
## (Godot's fog washes it out). Noise uses the mesh's own coordinates so it
## travels with the land.
const LAND := """
shader_type spatial;
uniform vec3 c_low;
uniform vec3 c_mid;
uniform vec3 c_high;
uniform vec3 c_cliff;
uniform vec3 glow_col;
uniform vec3 haze_col;
uniform float glow_mode = 0.0;
uniform float haze = 0.008;
uniform float t = 0.0;
varying vec3 lp;
varying vec3 wn;
varying float hh;
%s
void vertex() {
	lp = VERTEX;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	hh = UV.x;
}
void fragment() {
	float slope = 1.0 - clamp(wn.y, 0.0, 1.0);
	float n = fbm(lp.xz * 0.15);
	float d = vnoise(lp.xz * 1.6);
	vec3 col = mix(c_low, c_mid, smoothstep(0.08, 0.45, hh + (n - 0.5) * 0.3));
	col = mix(col, c_high, smoothstep(0.55, 0.9, hh + (n - 0.5) * 0.2));
	col = mix(col, c_cliff, smoothstep(0.3, 0.65, slope + (d - 0.5) * 0.2));
	col *= 0.78 + 0.4 * d;
	// Ripples on the valley floor (dunes, snow drifts, ash).
	col *= 0.92 + 0.08 * sin(lp.z * 2.2 + lp.x * 0.6 + n * 9.0);
	vec3 em = vec3(0.0);
	if (glow_mode > 0.5 && glow_mode < 1.5) {
		float lava = 1.0 - smoothstep(0.03, 0.16, hh + (n - 0.5) * 0.12);
		float crack = 1.0 - smoothstep(0.0, 0.05, abs(fract(fbm(lp.xz * 0.35) * 5.0) - 0.5));
		em = lin(glow_col) * (lava * (1.6 + 0.6 * sin(t * 1.7 + lp.z * 0.25)) + crack * 0.7 * (1.0 - lava) * step(slope, 0.5));
	} else if (glow_mode > 1.5 && glow_mode < 2.5) {
		float vein = 1.0 - smoothstep(0.0, 0.018, abs(fract(n * 5.0 + hh * 2.0) - 0.5));
		em = lin(glow_col) * vein * (0.7 + 0.4 * sin(t * 2.0 + lp.z * 0.2)) * smoothstep(0.2, 0.6, hh + slope);
	} else if (glow_mode > 2.5) {
		float crack = 1.0 - smoothstep(0.0, 0.012, abs(fract(fbm(lp.xz * 0.5) * 4.0) - 0.5));
		em = lin(glow_col) * crack * 0.35 * (1.0 - smoothstep(0.1, 0.35, hh));
	}
	vec3 al = lin(col);
	float f = 1.0 - exp(-length(VERTEX) * haze);
	al *= 1.0 - f;
	em = em * (1.0 - f) + lin(haze_col) * f * 0.6;
	ALBEDO = al;
	ROUGHNESS = 0.92;
	EMISSION = em;
}
"""

## Boulders on the land and the spires / arches in your path: tinted rock with the
## same haze; `glow` lights the tips (crystals) where vertex height is high.
const ROCK := """
shader_type spatial;
uniform vec3 tint;
uniform vec3 glow_col;
uniform vec3 haze_col;
uniform float haze = 0.008;
uniform float tip = 0.0;
varying vec3 lp;
%s
void vertex() { lp = VERTEX; }
void fragment() {
	float d = vnoise(lp.xz * 4.0 + lp.y * 3.0);
	vec3 al = lin(tint) * (0.7 + 0.5 * d);
	vec3 em = lin(glow_col) * tip * smoothstep(0.75, 0.95, UV.y) * 2.0;
	float f = 1.0 - exp(-length(VERTEX) * haze);
	al *= 1.0 - f;
	em = em * (1.0 - f) + lin(haze_col) * f * 0.6;
	ALBEDO = al;
	ROUGHNESS = 0.9;
	EMISSION = em;
}
"""

## The sky of each world: horizon to zenith, sun, moons, a ringed giant on some,
## stars that come out as you climb (stars_k), and in orbit (orbit_k) the planet's
## curved limb filling the bottom of the view with a glowing rim. Godot looks down -Z.
const SKY := """
shader_type sky;
uniform vec3 top_col;
uniform vec3 hor_col;
uniform vec3 sun_col;
uniform vec3 land_col;
uniform vec3 land_col2;
uniform float moons = 0.0;
uniform float ring = 0.0;
uniform float stars_k = 0.0;
uniform float orbit_k = 0.0;
uniform float clock = 0.0;
%s
void sky() {
	vec3 rd = vec3(EYEDIR.x, EYEDIR.y, -EYEDIR.z);
	float h = rd.y;
	vec3 col = mix(hor_col, top_col, smoothstep(-0.05, 0.45, h));
	col = mix(col, vec3(0.004, 0.005, 0.02), stars_k * smoothstep(-0.15, 0.3, h));
	float st = step(0.996, hash(floor(vec2(atan(rd.x, rd.z) * 200.0, h * 200.0))));
	col += vec3(st) * (0.15 + stars_k * 0.85) * smoothstep(0.02, 0.3, h + stars_k * 0.4);
	vec3 sd = normalize(vec3(0.42, 0.16, 1.0));
	float s = max(dot(rd, sd), 0.0);
	col += sun_col * (pow(s, 12.0) * 0.45 + smoothstep(0.9993, 0.9996, s) * 2.5);
	if (ring > 0.5) {
		vec3 pc = normalize(vec3(-0.5, 0.3, 1.0));
		vec2 v = rd.xy / max(rd.z, 0.05) - pc.xy / pc.z;
		float R = 0.2;
		float r = length(v);
		float ca = cos(-0.3), sa = sin(-0.3);
		vec2 e = vec2(ca * v.x - sa * v.y, sa * v.x + ca * v.y);
		float re = length(vec2(e.x, e.y * 4.2));
		float band = smoothstep(R * 1.35, R * 1.42, re) * (1.0 - smoothstep(R * 2.3, R * 2.4, re));
		band *= 0.55 + 0.45 * sin(re * 90.0);
		vec3 ringc = mix(hor_col, vec3(1.0), 0.5) * band * 0.8 * step(0.0, rd.z);
		if (r < R && rd.z > 0.0) {
			vec3 n = normalize(vec3(v / R, sqrt(max(1.0 - r * r / (R * R), 0.0))));
			float lit = clamp(dot(n, normalize(vec3(0.9, 0.2, 0.4))), 0.0, 1.0);
			vec3 pcol = mix(top_col * 0.6, mix(hor_col, vec3(1.0, 0.9, 0.8), 0.4), lit);
			pcol *= 0.85 + 0.15 * sin(v.y * 60.0 + sin(v.x * 9.0));
			col = pcol;
			if (e.y < 0.0) col += ringc;
		} else {
			col += ringc;
		}
	}
	for (int i = 0; i < 2; i++) {
		if (float(i) < moons) {
			vec3 md = normalize(i == 0 ? vec3(-0.25, 0.28, 1.0) : vec3(0.18, 0.42, 1.0));
			float m = dot(rd, md);
			float rad = i == 0 ? 0.9985 : 0.9994;
			float disc = smoothstep(rad, rad + 0.0003, m);
			vec3 mc = mix(vec3(0.85, 0.82, 0.8), hor_col, 0.35);
			col = mix(col, mc * (0.7 + 0.3 * vnoise(rd.xy * 400.0)), disc);
		}
	}
	if (orbit_k > 0.0) {
		float limb = -0.05 - 0.06 * rd.x * rd.x;
		if (h < limb) {
			vec2 q = rd.xz / max(-h, 0.02);
			float b = fbm(q * 0.6 + vec2(0.0, clock * 0.02));
			vec3 lc = mix(land_col, land_col2, smoothstep(0.35, 0.7, b));
			lc *= 0.55 + 0.45 * smoothstep(0.4, 0.75, fbm(q * 1.7 + 3.0));
			vec3 ground = mix(lc, hor_col, exp((h - limb) * 14.0) * 0.9);
			col = mix(col, ground, orbit_k);
		}
		col += hor_col * exp(-abs(h - limb) * 40.0) * 0.8 * orbit_k;
	}
	COLOR = lin(col);
}
"""

var engine
var voodoo := false
var env: Environment
var cam: Camera3D
var sun: DirectionalLight3D
var sky_mat: ShaderMaterial
var land: Node3D                # both strips (moved up / down by the look's lift)
var land_copies: Array = []
var land_mat: ShaderMaterial
var land_mesh: ArrayMesh
var rock_mms: Array = []        # one MultiMesh per boulder model
var rock_mat: ShaderMaterial
var rock_tip_mat: ShaderMaterial   # the spires: same rock, a glowing crystal tip
var rock_meshes: Array = []     # the library rocks' meshes (also used for the belt's asteroids)
var spire_mesh: ArrayMesh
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
var shaders := {}
var rng := RandomNumberGenerator.new()
var clock := 0.0
var lift := 0.0
var planet_i := -1            # the world on screen (index into PLANETS)
var look_now := ""
var pixels := 380000.0        # the 3D's pixel budget (see tick)

func setup(e) -> void:
	engine = e
	rng.seed = 2077
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = _smat(SKY % NOISE)
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# Glow loses the Vulkan device on older Adreno drivers (Adreno 618 / Galaxy A52,
	# 2020 driver: the app dies ~10 s into play, 2026-12-06), so those phones go without it.
	var gpu_name := RenderingServer.get_video_adapter_name()
	env.glow_enabled = not ("Adreno" in gpu_name and gpu_name.to_int() < 700)
	env.glow_intensity = 0.6
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.15
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.set_glow_level(2, 1.0)
	env.set_glow_level(4, 0.8)
	env.fog_enabled = false     # own haze in the shaders
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.05
	env.adjustment_contrast = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.light_energy = 1.1
	add_child(sun)
	sun.rotation = Vector3(-0.35, PI - 0.4, 0)   # low sun ahead and to the right, like the sky's
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_FRUSTUM
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.near = 0.05
	cam.far = 900.0
	cam.size = 0.09
	add_child(cam)
	cam.current = true
	_build_land()
	_build_ship()
	_build_shots()
	_build_boss()
	set_skin(false)

static func _shader(code: String) -> Shader:
	var sh := Shader.new()
	sh.code = code
	return sh

## One Shader per code (a new Shader compiles again), a fresh material each call.
func _smat(code: String) -> ShaderMaterial:
	if not shaders.has(code):
		shaders[code] = _shader(code)
	var m := ShaderMaterial.new()
	m.shader = shaders[code]
	return m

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
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func planet() -> Dictionary:
	return PLANETS[maxi(0, planet_i)]

## The world of stage n (1-based).
static func planet_of(stage: int) -> Dictionary:
	return PLANETS[(stage - 1) % PLANETS.size()]

## For the game's banner and weather.
func planet_name() -> String:
	return planet_of(engine.stage).name

## Weather drawn over the view by the game: dust, snow, embers, spores, sparkle, or
## "" high up (belt, space).
func weather() -> String:
	var lk: String = engine.look()
	return "" if lk in ["belt", "space"] else String(planet_of(engine.stage).weather)

func ground_y() -> float:
	return -float(engine.GROUND_Y) * VS

## The glowing colour of the world (Skull Mode swaps it for its green / violet).
func _glow_col() -> Color:
	var p := planet()
	if voodoo:
		return Color(0.25, 1.0, 0.4) if p.glow != 2 else Color(0.65, 0.2, 1.0)
	return p.glow_col

# ---------- the land ----------

func _build_land() -> void:
	land = Node3D.new()
	add_child(land)
	land_mat = _smat(LAND % NOISE)
	rock_mat = _smat(ROCK % NOISE)
	rock_tip_mat = _smat(ROCK % NOISE)
	rock_tip_mat.set_shader_parameter("tip", 1.0)
	land_mesh = ArrayMesh.new()
	for path in ROCK_MODELS:
		var m := _first_mesh(path)
		if m:
			rock_meshes.append(m)
	if rock_meshes.is_empty():
		rock_meshes.append(_sphere(0.5, 6))
	for m in rock_meshes:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = m
		mm.instance_count = ROCKS
		mm.visible_instance_count = 0
		rock_mms.append(mm)
	for k in 2:
		var copy := Node3D.new()
		land.add_child(copy)
		var mi := MeshInstance3D.new()
		mi.mesh = land_mesh
		mi.material_override = land_mat
		mi.extra_cull_margin = 16384.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		copy.add_child(mi)
		for mm in rock_mms:
			var ri := MultiMeshInstance3D.new()
			ri.multimesh = mm
			ri.material_override = rock_mat
			ri.extra_cull_margin = 16384.0
			ri.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			copy.add_child(ri)
		land_copies.append(copy)
	spire_mesh = _spire_mesh()

## The first mesh inside a library model (null when the pack has no such file).
func _first_mesh(path: String) -> Mesh:
	if not ResourceLoader.exists(path):
		return null
	var ps = load(path)
	if not (ps is PackedScene):
		return null
	var n: Node = (ps as PackedScene).instantiate()
	var out: Mesh = null
	for c in n.find_children("*", "MeshInstance3D", true, false):
		out = (c as MeshInstance3D).mesh
		break
	n.free()
	return out

## Where column c of the land sits across: fine near the lane, coarse far out.
static func _col_x(c: int) -> float:
	var u := float(c) / float(GW - 1) * 2.0 - 1.0
	return signf(u) * pow(absf(u), 1.7) * HALF_W

## A new world: its land, rocks, sky, light and haze. Runs at each stage start
## (a few ms of noise; the banner covers it).
func _make_planet(i: int, lk: String) -> void:
	planet_i = i
	look_now = lk
	var p: Dictionary = PLANETS[i]
	var opts: Dictionary = (p.land as Dictionary).duplicate()
	var amp: float = p.amp
	if lk == "skyline":
		# Among the mesas: taller land, cut into flat steps.
		amp *= 1.35
		opts["terrace"] = 4
		opts["terrace_soft"] = 0.25
	var rows := GH + BLEND
	var h: PackedFloat32Array = TerrainGen.generate(GW, rows, 1000 + i * 77 + (engine.stage / PLANETS.size()) * 13, opts)
	# The strip's last rows lead into its first, so two copies tile with no seam.
	for r in BLEND:
		var k := float(r) / float(BLEND)
		for c in GW:
			h[r * GW + c] = lerpf(h[(r + GH) * GW + c], h[r * GW + c], k)
	var dz := STRIP / float(GH)
	var g := ground_y() - 0.4
	var ys := PackedFloat32Array()
	ys.resize(GW * GH)
	for r in GH:
		for c in GW:
			var x := _col_x(c)
			var side := smoothstep(2.4, 16.0, absf(x))
			var v: float = h[r * GW + c]
			ys[r * GW + c] = g + side * v * amp + v * 0.5
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	verts.resize(GW * (GH + 1))
	norms.resize(GW * (GH + 1))
	uvs.resize(GW * (GH + 1))
	for r in GH + 1:
		var rr := r % GH
		for c in GW:
			var x := _col_x(c)
			var y: float = ys[rr * GW + c]
			var i_ := r * GW + c
			verts[i_] = Vector3(x, y, -float(r) * dz)
			var xl := _col_x(maxi(0, c - 1))
			var xr := _col_x(mini(GW - 1, c + 1))
			var yl: float = ys[rr * GW + maxi(0, c - 1)]
			var yr: float = ys[rr * GW + mini(GW - 1, c + 1)]
			var yb: float = ys[((rr + GH - 1) % GH) * GW + c]
			var yf: float = ys[((rr + 1) % GH) * GW + c]
			var gx := (yr - yl) / maxf(0.01, xr - xl)
			var gz := (yf - yb) / (2.0 * dz)
			norms[i_] = Vector3(-gx, 1.0, gz).normalized()
			uvs[i_] = Vector2(h[rr * GW + c], 0.0)
	var idx := PackedInt32Array()
	for r in GH:
		for c in GW - 1:
			var a := r * GW + c
			var b := a + 1
			var d := a + GW
			var e := d + 1
			idx.append_array([a, d, b, b, d, e])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	land_mesh.clear_surfaces()
	land_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	# Boulders along the valley sides, sitting on the land.
	for mm in rock_mms:
		var n := 0
		for k in ROCKS:
			var x := rng.randf_range(3.2, 26.0) * (1.0 if rng.randf() < 0.5 else -1.0)
			var r := rng.randf_range(0.0, float(GH - 1))
			var c := 0
			while c < GW - 1 and _col_x(c + 1) < x:
				c += 1
			var y: float = ys[int(r) * GW + c]
			var s := rng.randf_range(0.6, 2.4) * (1.0 + absf(x) * 0.08)
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.7, 1.4), s))
			mm.set_instance_transform(n, Transform3D(b, Vector3(x, y - 0.2, -r * dz)))
			n += 1
		mm.visible_instance_count = n
	_paint_planet()

## Colours, light and sky of the world on screen (also on a skin change).
func _paint_planet() -> void:
	var p := planet()
	var gc := _glow_col()
	land_mat.set_shader_parameter("c_low", p.low)
	land_mat.set_shader_parameter("c_mid", p.mid)
	land_mat.set_shader_parameter("c_high", p.high)
	land_mat.set_shader_parameter("c_cliff", p.cliff)
	land_mat.set_shader_parameter("glow_col", gc)
	land_mat.set_shader_parameter("glow_mode", float(p.glow))
	land_mat.set_shader_parameter("haze_col", p.hor)
	for rm in [rock_mat, rock_tip_mat]:
		rm.set_shader_parameter("tint", (p.cliff as Color).lerp(p.mid, 0.35))
		rm.set_shader_parameter("glow_col", gc)
		rm.set_shader_parameter("haze_col", p.hor)
	sky_mat.set_shader_parameter("top_col", p.top if not voodoo else (p.top as Color).lerp(Color(0.05, 0.0, 0.08), 0.6))
	sky_mat.set_shader_parameter("hor_col", p.hor if not voodoo else (p.hor as Color).lerp(Color(0.4, 0.15, 0.6), 0.45))
	sky_mat.set_shader_parameter("sun_col", p.sun)
	sky_mat.set_shader_parameter("land_col", p.mid)
	sky_mat.set_shader_parameter("land_col2", p.high)
	sky_mat.set_shader_parameter("moons", float(p.moons))
	sky_mat.set_shader_parameter("ring", p.ring)
	sun.light_color = p.sun
	env.ambient_light_color = (p.hor as Color).lerp(Color(0.5, 0.5, 0.6), 0.4)
	for kind in pools:
		for n in pools[kind]:
			n.queue_free()
	pools.clear()

## A rock spire, ~1 across and 1 tall (base at 0, tip at 1), jagged; UV.y = height
## so the ROCK shader can light a crystal tip.
static func _spire_mesh() -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var seg := 7
	var rings := 6
	var pts: Array = []
	for j in rings + 1:
		var y := float(j) / rings * 0.9
		var rad := lerpf(0.5, 0.12, pow(y, 0.8))
		var ring: Array = []
		for k in seg:
			var a := TAU * k / seg + j * 0.4
			var q := rad * r.randf_range(0.8, 1.2)
			ring.append(Vector3(cos(a) * q, y, sin(a) * q))
		pts.append(ring)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in rings:
		for k in seg:
			var a: Vector3 = pts[j][k]
			var b: Vector3 = pts[j][(k + 1) % seg]
			var c: Vector3 = pts[j + 1][k]
			var d: Vector3 = pts[j + 1][(k + 1) % seg]
			for v in [a, c, b, b, c, d]:
				st.set_uv(Vector2(0.0, v.y))
				st.add_vertex(v)
	var top := Vector3(0, 1.0, 0)
	for k in seg:
		for v in [pts[rings][k], top, pts[rings][(k + 1) % seg]]:
			st.set_uv(Vector2(0.0, 1.0))
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()

# ---------- ship, shots, boss ----------

## A library model, fitted: nose turned to -Z, `length` long, centred.
## Null when the pack has no such file (then the code-built fighter flies).
func _library_model(path: String, length: float, yaw: float = PI) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var ps = load(path)
	if not (ps is PackedScene):
		return null
	var inner: Node3D = (ps as PackedScene).instantiate()
	var holder := Node3D.new()
	holder.add_child(inner)
	inner.rotation.y = yaw
	var bb := _aabb(inner, holder)
	var k := length / maxf(0.01, bb.size.z)
	inner.scale = Vector3.ONE * k
	inner.position = -bb.get_center() * k
	for mi in inner.find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return holder

## Bounds of every mesh under `n`, in `space`'s coordinates.
static func _aabb(n: Node3D, space: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		var tr := Transform3D.IDENTITY
		var p: Node = mi
		while p != null and p != space:
			if p is Node3D:
				tr = (p as Node3D).transform * tr
			p = p.get_parent()
		var a: AABB = tr * mi.get_aabb()
		out = a if first else out.merge(a)
		first = false
	return out

func _build_ship() -> void:
	ship = Node3D.new()
	add_child(ship)
	var hull_mat := _solid(Color(0.55, 0.62, 0.75), 0.75, 0.32)
	hull_mat.emission_enabled = true
	hull_mat.emission = Color(0.06, 0.1, 0.16)
	hull_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var edge := _mat("ship_edge", _glow.bind(Color(0.1, 1.0, 0.95), 2.4))
	var model := _library_model(SHIP_MODEL, SHIP_LEN)
	if model:
		ship.add_child(model)
		for sx in [-1.0, 1.0]:
			_part(ship, _sphere(0.04, 10), _mat("ship_jet", _glow.bind(Color(0.4, 0.9, 1.0), 3.2)), Vector3(sx * 0.06, 0.0, SHIP_LEN * 0.5))
	else:
		# The faceted delta fighter (nose to -Z): hull, swept wings, twin engine pods, tail fins,
		# neon edge strips, a canopy, and glowing exhausts. About 0.56 wide, a bit wider than the hit box.
		_part(ship, _ship_mesh(), hull_mat, Vector3.ZERO)
		var pink := _mat("ship_pink", _glow.bind(Color(1.0, 0.2, 0.75), 2.0))
		for sx in [-1.0, 1.0]:
			var a := Vector3(sx * 0.07, 0.0, -0.12)
			var b := Vector3(sx * 0.29, -0.015, 0.2)
			var strip := _part(ship, _box(Vector3(0.018, 0.018, a.distance_to(b))), edge, (a + b) * 0.5)
			strip.look_at_from_position((a + b) * 0.5, b, Vector3.UP)
			_part(ship, _box(Vector3(0.022, 0.05, 0.08)), pink, Vector3(sx * 0.29, 0.005, 0.2))
			_part(ship, _sphere(0.042, 10), _mat("ship_jet", _glow.bind(Color(0.4, 0.9, 1.0), 3.2)), Vector3(sx * 0.1, -0.005, 0.3))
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
		var wm := _library_model(SHIP_MODEL, SHIP_LEN * 0.5)
		if wm:
			w.add_child(wm)
		else:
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

## The fighter's main body: one flat-shaded mesh of hull + wings, nose at -Z (older packs' ship).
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
			# An asteroid: a library rock in the world's colours with a glowing seam.
			var mesh: Mesh = rock_meshes[rng.randi() % rock_meshes.size()]
			var r := _part(n, mesh, rock_mat, Vector3.ZERO)
			r.name = "spin"
			var bb := mesh.get_aabb()
			r.scale = Vector3.ONE * (2.0 / maxf(0.01, maxf(bb.size.x, maxf(bb.size.y, bb.size.z))))
			r.position = -bb.get_center() * r.scale.x
			var core := _part(n, _sphere(0.22, 6), _mat("rock_core%d%s" % [planet_i, voodoo], _glow.bind(_glow_col(), 1.6)), Vector3(0.6, 0.5, 0.35))
			core.name = "core"
		"tower":
			# A rock spire from the valley floor up to where it stops a ship (o.top), a crystal on its tip.
			var sp := _part(n, spire_mesh, rock_tip_mat, Vector3.ZERO)
			sp.name = "spire"
			var cr := _part(n, _sphere(0.14, 5), _mat("spire_tip%d%s" % [planet_i, voodoo], _glow.bind(_glow_col(), 2.4)), Vector3(0, 0.05, 0))
			cr.scale = Vector3(1.0, 2.2, 1.0)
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
			# A natural rock arch right across the lane, glowing runes along it: go over it or under it.
			var t: float = 0.22 * VS
			var mesh: Mesh = rock_meshes[0]
			var bb := mesh.get_aabb()
			var slab := _part(n, mesh, rock_mat, Vector3.ZERO)
			slab.scale = Vector3(40.0 / maxf(0.01, bb.size.x), t * 2.3 / maxf(0.01, bb.size.y), 1.6 / maxf(0.01, bb.size.z))
			slab.position = -bb.get_center() * slab.scale
			var rune := _mat("bridge_rune%d%s" % [planet_i, voodoo], _glow.bind(_glow_col(), 2.2))
			# Crystals grown into the arch's face.
			for k in 6:
				var cr := _part(n, _sphere(0.09, 4), rune, Vector3(-2.75 + k * 1.1, (0.35 if k % 2 else -0.3) * t, 0.75))
				cr.scale = Vector3(1.0, 1.8, 1.0)
				cr.rotation.z = 0.4 * (k % 3 - 1)
			for sx in [-1.0, 1.0]:
				var leg := _part(n, spire_mesh, rock_mat, Vector3(sx * 6.5, -60.0, 0))
				leg.scale = Vector3(3.0, 60.0, 2.0)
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
				var hgt := n.position.y - (ground_y() - 0.4) + 0.3
				var sp := n.get_node("spire") as Node3D
				sp.scale = Vector3(0.62, hgt, 0.62)
				sp.position.y = -hgt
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
	if planet_i >= 0:
		_paint_planet()   # also rebuilds the pooled things in the new colours

func _scheme() -> Array:
	return [_glow_col(), (planet().hor as Color).lerp(Color.WHITE, 0.3)]

## field: where the Classic view is drawn, in this viewport's pixels; the camera
## matches its projection (_proj in star_runner_game.gd) exactly.
func tick(dt: float, field: Rect2, view: Vector2) -> void:
	clock += dt
	# The 3D draws at most ~`pixels` pixels and is stretched to the screen (the 2D on top stays
	# sharp): frame time follows the pixel count (2026-12-13, UHD 600 PC; Sky Strike's bench).
	var vp := get_viewport() as SubViewport
	if vp:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = clampf(sqrt(pixels / maxf(1.0, float(vp.size.x * vp.size.y))), 0.4, 1.0)
	var sv: Vector2 = engine.ship
	var camv := sv * Vector2(0.55, 0.25) + Vector2(0.0, -0.6)
	cam.position = Vector3(camv.x, -camv.y * VS, Z0)
	if view.x > 1.0 and field.size.x > 1.0:
		var f := minf(field.size.x * 0.5625, field.size.y * 0.55)     # pixels per unit at depth 1 (_f() in the game)
		cam.size = cam.near * view.x / f
		var center := field.position + Vector2(field.size.x / 2.0, field.size.y * 0.3)
		var off := (view / 2.0 - center) * (cam.near / f)
		cam.frustum_offset = Vector2(off.x, -off.y)
	# A new stage: a new world (and the land shaped for its look).
	var lk: String = engine.look()
	var pi := (int(engine.stage) - 1) % PLANETS.size()
	if pi != planet_i or lk != look_now:
		_make_planet(pi, lk)
	var want: float = LIFT.get(lk, 0.0)
	lift = lerpf(lift, want, minf(1.0, dt * 0.6))
	land.position.y = -lift
	land.visible = lift < 200.0
	var off_z := fmod(float(engine.travelled), STRIP)
	land_copies[0].position.z = off_z
	land_copies[1].position.z = off_z - STRIP
	var high := clampf(lift / 70.0, 0.0, 1.0)
	land_mat.set_shader_parameter("t", clock)
	land_mat.set_shader_parameter("haze", lerpf(0.008, 0.004, high))
	sky_mat.set_shader_parameter("stars_k", clampf(lift / 160.0, 0.0, 1.0))
	sky_mat.set_shader_parameter("orbit_k", clampf((lift - 120.0) / 200.0, 0.0, 1.0))
	sky_mat.set_shader_parameter("clock", clock)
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
