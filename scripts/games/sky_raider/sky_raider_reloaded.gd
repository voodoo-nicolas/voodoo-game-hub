extends Node

## Sky Strike RELOADED (owner 2026-12-02: "the ship flies through a 3D world").
## A real 3D scene over the unchanged engine: a chase camera behind your jet.
## Owner 2026-12-13 ("sky strike should be in the city!"): the canyon run moved
## to Star Runner; Sky Strike now flies down a neon megacity at night. Towers
## with lit rooms and glowing crowns line the avenue, glyph signs, flying
## traffic far below on the wet street, sky bridges passing overhead, a city
## skyline and the moon on the horizon, rain. The solid islands of the engine
## are towers rising out of the street right into your path (roof with a
## helipad, an antenna with a blinking light; turrets stand on the roofs).
## When the battleship comes the towers sink away: you burst out over the bay,
## the whole skyline on the horizon.
##
## Hit tests stay in the engine's 2D field: everything flies on one plane
## (y = 0) mapped straight from engine x/y (x across, y ahead), so what you see
## lines up with what hits you, from any camera angle.
## Look: glow (bloom), own distance haze in the shaders (Godot's fog washes it
## out), depth of field; the `post` overlay adds chromatic aberration, a teal
## and magenta grade, vignette, film grain, rain and letterbox bars.
## All code; the jet is a model from the library (games/sky_raider/models/).

const S := 0.02             # engine unit -> world unit across (720 wide = 14.4)
const ZS := 1.6             # ...and ahead (depth is stretched)
const WALL_X := 9.4         # the first row of towers either side of the avenue
const FLOOR_Y := -16.0      # the street far below
const ROOF_Y := 0.12        # roofs of the towers in your path (the engine's islands)
const SPEED := 16.0         # the city rushing past, world units / s
const STRIP := 180.0        # one strip of city; two copies leapfrog
const TOWERS := 120
const SIGNS := 48
const CARS := 44
const BRIDGES := 3
const BRIDGE_GAP := 70.0
const MAX_BULLETS := 420
const MAX_SHOTS := 220
const MAX_SPARKS := 600
var pixels := 380000.0      # the 3D's pixel budget (see tick)
## The scenery keeps to blues and violets, dimmed (owner 2026-12-26: "its way too hard to see things"): red,
## yellow, green and bright cyan belong to what hurts, what is solid, what to grab and you (the colour code in
## sky_raider_game.gd). Until then cyan, magenta, orange, violet at full glow:
## const NEONS := [Color(0.1, 1.0, 0.95), Color(1.0, 0.2, 0.85), Color(1.0, 0.55, 0.1), Color(0.55, 0.35, 1.0)]
const NEONS := [Color(0.2, 0.45, 1.0), Color(0.5, 0.35, 1.0), Color(0.15, 0.6, 0.85), Color(0.7, 0.35, 0.95)]
const DANGER := Color("ff3b30")
const SOLID := Color("ffd21f")
## The player's jet: a library model (Quaternius Spaceships "Spaceship3", CC0: wings,
## canopy, long nose; the model's nose is +Z, turned to -Z here), about JET_LEN long. Older packs without it fall back to the code-built fighter.
const JET_MODEL := "res://games/sky_raider/models/Spaceship3.glb"
const JET_LEN := 2.1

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
vec3 lin(vec3 c) { return pow(max(c, vec3(0.0)), vec3(2.2)); }   // colours below are picked as screen colours
uniform float haze = 0.012;
uniform vec3 haze_col = vec3(0.13, 0.13, 0.34);
// Distance haze, the city's blue glow (Godot's own fog washes the scene out).
void hazed(float dist, inout vec3 albedo, inout vec3 emission) {
	float f = 1.0 - exp(-dist * haze);
	albedo *= 1.0 - f;
	emission = emission * (1.0 - f) + lin(haze_col) * f * 0.5;
}
float fbm(vec2 p) { return vnoise(p) * 0.6 + vnoise(p * 2.3) * 0.28 + vnoise(p * 5.1) * 0.12; }
"""

## City towers (one MultiMesh): dark glass with lit rooms (mostly warm, some in
## the tower's neon), a glowing crown, neon ribs on some. Instance colour = neon,
## custom data = (seed, how busy, ribs).
const TOWER := """
shader_type spatial;
varying vec3 lp;
varying vec3 ln;
varying vec3 sc;
varying vec4 cd;
%s
void vertex() {
	sc = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	lp = VERTEX * sc;
	ln = NORMAL;
	cd = INSTANCE_CUSTOM;
}
void fragment() {
	vec2 f = abs(ln.x) > 0.5 ? lp.zy : lp.xy;
	vec2 cell = floor(f / vec2(0.7, 1.0));
	vec2 inr = fract(f / vec2(0.7, 1.0));
	float win = step(0.16, inr.x) * step(inr.x, 0.84) * step(0.22, inr.y) * step(inr.y, 0.8);
	float hh = hash(cell + cd.x * 37.0);
	float side = abs(ln.y) < 0.5 ? 1.0 : 0.0;
	float lit = step(0.7 - cd.y * 0.15, hh) * win * side;
	vec3 room = mix(vec3(0.62, 0.66, 0.85), COLOR.rgb, step(0.86, hh));
	room *= 0.3 + 0.6 * hash(cell * 1.7 + 3.0);
	float crown = step(sc.y * 0.5 - 0.7, lp.y) * side;
	float edge = abs(ln.x) > 0.5 ? sc.z : sc.x;
	float rib = (1.0 - step(0.16, abs(abs(f.x) - edge * 0.5))) * step(0.5, cd.z) * side;
	float roof = step(0.5, ln.y);
	vec3 al = vec3(0.02, 0.022, 0.04);
	vec3 em = lin(room) * lit * 0.22 + lin(COLOR.rgb) * (crown * 0.7 + rib * 0.4 + roof * 0.06);
	hazed(length(VERTEX), al, em);
	ALBEDO = al;
	ROUGHNESS = 0.3;
	METALLIC = 0.6;
	EMISSION = em;
}
"""

## Neon signs: a column of invented glyphs (each a 3 x 4 grid of strokes picked at random).
const SIGN := """
shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec4 cd;
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 15731.743); }
void vertex() { cd = INSTANCE_CUSTOM; }
void fragment() {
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
	ALBEDO = COLOR.rgb * (0.04 + on * 0.6 + frame * 0.35) * flick;
}
"""

## The street far below: wet asphalt, glowing lane lines, the towers' neon smeared
## in the puddles. On the reveal it turns into the bay (ripples, reflections).
## `travel` is kept small by the script (mod 96: lane dashes repeat every 6).
const STREET := """
shader_type spatial;
uniform float travel;
uniform float t;
uniform float open_k = 0.0;
uniform vec3 line_col = vec3(0.2, 0.45, 1.0);
%s
void fragment() {
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = vec2(w.x, w.z - travel);
	float dash = step(0.5, fract(p.y / 6.0));
	float ax = abs(w.x);
	float lanes = (1.0 - smoothstep(0.06, 0.14, abs(ax - 2.6))) * dash
		+ (1.0 - smoothstep(0.08, 0.18, abs(ax - 7.6)))
		+ (1.0 - smoothstep(0.05, 0.1, ax)) * 0.6;
	float stripes = pow(vnoise(vec2(w.x * 0.9, 3.0)), 3.0);
	vec3 refl = mix(vec3(0.15, 0.4, 0.9), vec3(0.45, 0.25, 0.9), step(0.5, vnoise(vec2(w.x * 0.35, 7.0))));
	refl *= stripes * (0.5 + 0.5 * vnoise(p * vec2(0.3, 0.06)));
	float walk = step(8.4, ax) * (1.0 - step(9.4, ax));
	vec3 em_street = lin(line_col) * lanes * 0.3 + lin(refl) * 0.2 * (1.0 - walk) + lin(vec3(0.5, 0.6, 1.0)) * walk * 0.05;
	float rip = vnoise(p * vec2(0.6, 0.25) + vec2(0.0, t * 0.6)) * vnoise(p * vec2(1.3, 0.5) - vec2(t * 0.4, 0.0));
	float far_glow = smoothstep(-40.0, -160.0, w.z);
	vec3 em_water = lin(refl) * rip * rip * 0.6 + lin(vec3(0.06, 0.08, 0.2)) * (0.15 + far_glow * 0.3);
	vec3 al = mix(vec3(0.012, 0.014, 0.03), vec3(0.004, 0.01, 0.024), open_k);
	vec3 em = mix(em_street, em_water, open_k);
	hazed(length(VERTEX), al, em);
	ALBEDO = al;
	METALLIC = 0.7;
	ROUGHNESS = mix(0.22, 0.08, open_k);
	EMISSION = em;
}
"""

## A tower in your path (one engine island): walls with lit rooms and two neon
## bands under the roof; the roof has a glowing helipad. Vertex colour red = roof.
## UV on the walls = (along the wall, down from the roof) in world units; on the
## roof = position / the island's smallest radius (the pad ring sits inside it).
const BLOCK := """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 neon = vec3(1.0, 0.82, 0.12);
uniform float seed = 0.0;
uniform float dead = 0.0;
%s
void fragment() {
	vec3 al;
	vec3 em;
	float live = 1.0 - dead * 0.8;
	if (COLOR.r > 0.5) {
		// Yellow and black hazard stripes round the exact edge that hits you (COLOR.g = 1 there, 0 in the
		// middle). Until 2026-12-26 a glowing helipad with an H: it looked like a place to land.
		float rim = smoothstep(0.76, 0.79, COLOR.g);
		float line = smoothstep(0.94, 0.96, COLOR.g);
		float stripe = step(0.5, fract((UV.x + UV.y) * 2.2));
		al = vec3(0.10, 0.10, 0.12);
		em = lin(neon) * max(line, rim * stripe) * 1.1 * live + vec3(0.02, 0.02, 0.028) * (1.0 - rim);
	} else {
		vec2 cell = floor(UV / vec2(0.9, 1.2));
		vec2 inr = fract(UV / vec2(0.9, 1.2));
		float win = step(0.18, inr.x) * step(inr.x, 0.82) * step(0.25, inr.y) * step(inr.y, 0.78);
		float hh = hash(cell + seed);
		float lit = step(0.55, hh) * win;
		vec3 room = vec3(0.62, 0.66, 0.85) * (0.4 + 0.6 * hash(cell * 1.3 + 5.0));
		float band = 1.0 - smoothstep(0.3, 0.4, UV.y);
		float band2 = 1.0 - smoothstep(0.04, 0.1, abs(UV.y - 0.75));
		al = vec3(0.025, 0.028, 0.05);
		em = lin(room) * lit * 0.4 * live + lin(neon) * (band * 1.1 + band2 * 0.6) * live;
	}
	hazed(length(VERTEX), al, em);
	ALBEDO = al;
	ROUGHNESS = 0.35;
	METALLIC = 0.5;
	EMISSION = em;
}
"""

## Night sky over the city: magenta glow on the horizon, clouds lit from below,
## stars, the moon, and the far skyline drawn round the horizon (seen ahead
## between the towers, and all of it over the bay). Godot looks down -Z.
const SKY := """
shader_type sky;
uniform float open_k;
uniform float clock;
// No sin(): it loses precision far from the origin on phones and makes blocky patterns.
float hash(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
vec3 lin(vec3 c) { return pow(max(c, vec3(0.0)), vec3(2.2)); }
void sky() {
	vec3 rd = vec3(EYEDIR.x, EYEDIR.y, -EYEDIR.z);
	float h = rd.y;
	vec3 col = mix(vec3(0.2, 0.16, 0.42), vec3(0.06, 0.05, 0.2), smoothstep(-0.02, 0.2, h));
	col = mix(col, vec3(0.012, 0.01, 0.045), smoothstep(0.2, 0.7, h));
	vec2 cp = rd.xz / max(h, 0.05) * 0.5 + vec2(0.0, clock * 0.015);
	float cl = smoothstep(0.5, 0.85, vnoise(cp) * 0.65 + vnoise(cp * 2.7) * 0.35) * smoothstep(0.03, 0.15, h);
	col = mix(col, vec3(0.2, 0.16, 0.4) * (0.4 + 0.6 * (1.0 - smoothstep(0.05, 0.5, h))), cl * 0.65);
	float st = step(0.997, hash(floor(vec2(atan(rd.x, rd.z) * 160.0, h * 160.0)))) * smoothstep(0.22, 0.45, h) * (1.0 - cl);
	col += vec3(st) * 0.7;
	vec3 md = normalize(vec3(-0.22, 0.2, 1.0));
	float m = dot(rd, md);
	col += vec3(0.95, 0.9, 1.0) * smoothstep(0.9990, 0.9994, m) * 0.6 + vec3(0.3, 0.3, 0.6) * pow(max(m, 0.0), 80.0) * 0.3;
	float az = atan(rd.x, rd.z);
	float bh = 0.012 + pow(hash(vec2(floor(az * 60.0), 3.0)), 3.0) * 0.085 + hash(vec2(floor(az * 21.0), 1.0)) * 0.022;
	if (h < bh && h > -0.3) {
		float lit = step(0.93, hash(vec2(floor(az * 240.0), floor(h * 260.0)))) * step(0.4, fract(az * 240.0)) * step(0.45, fract(h * 260.0));
		vec3 bcol = mix(vec3(0.025, 0.015, 0.06), vec3(0.6, 0.65, 0.9), lit * 0.4);
		bcol += vec3(0.2, 0.18, 0.45) * (1.0 - smoothstep(0.0, 0.006, bh - h)) * 0.8;
		bcol += vec3(0.2, 0.45, 0.9) * step(0.93, hash(vec2(floor(az * 60.0), 9.0))) * (1.0 - smoothstep(0.0, 0.004, abs(h - bh * 0.8))) * 0.8;
		col = bcol;
	}
	COLOR = lin(col);
}
"""

## Glowing bits that take their colour per instance (sparks, traffic lights).
const SPARK := """
shader_type spatial;
render_mode unshaded;
void fragment() { ALBEDO = COLOR.rgb * 1.4; }   // 3.0 until 2026-12-26
"""

const POST := """
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float t;
uniform float bars = 0.03;
uniform float ca = 0.001;   // was 0.006: it split every small bright thing into colours
uniform float flash = 0.0;
uniform float rain = 1.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = UV - 0.5;
	vec2 o = d * ca * (0.4 + dot(d, d) * 4.0);
	vec3 col = vec3(texture(screen, uv + o).r, texture(screen, uv).g, texture(screen, uv - o).b);
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	vec3 tint = mix(vec3(0.85, 1.0, 1.12), vec3(1.0), smoothstep(0.1, 0.35, lum));
	col = mix(col, col * tint, 0.6);
	col = (col - 0.5) * 1.06 + 0.5;
	col *= 1.0 - dot(d, d) * 1.1;
	col += (hash(UV * 731.0 + fract(t) * 37.0) - 0.5) * 0.02;
	// Rain: thin slanted streaks falling past the lens.
	vec2 ru = vec2(UV.x * 140.0 + UV.y * 14.0, UV.y * 7.0 + t * 11.0);
	float rc = floor(ru.x);
	float ph = hash(vec2(rc, 1.0)) * 9.0;
	float drop = step(0.9, hash(vec2(rc, floor(ru.y + ph))));
	float streak = drop * smoothstep(0.0, 0.7, fract(ru.y + ph)) * (1.0 - smoothstep(0.08, 0.2, abs(fract(ru.x) - 0.5)));
	col += vec3(0.6, 0.75, 1.0) * streak * rain * 0.03;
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
var city: Node3D
var city_copies: Array = []
var city_mats: Array = []      # every shader that hazes (their haze changes on the reveal)
var street_mat: ShaderMaterial
var street: MeshInstance3D
var towers_mm: MultiMesh
var signs_mm: MultiMesh
var bridges_mm: MultiMesh
var bridge_trim_mm: MultiMesh
var cars_mm: MultiMesh
var car_lanes: Array = []
var blocks: Array = []         # MeshInstance3D per island on screen, reused in order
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
var rng := RandomNumberGenerator.new()
var t := 0.0
var travel := 0.0
var open_k := 0.0
var open_to := 0.0
var bank := 0.0
var bars := 0.03
var bars_to := 0.03
var flash := 0.0
var last_x := 360.0

## `game`: the game's root Control; the 3D view fills it right above `under`
## (the backdrop), so the HUD and field draw on top.
var field_ref: Control

func setup(game: Control, under: Node, field: Control, e) -> void:
	engine = e
	field_ref = field
	rng.seed = 2049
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
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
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

## Into the city: a fresh stage (bars close in for the opening shot). Name kept from the canyon days.
func enter_canyon() -> void:
	open_to = 0.0
	bars = 0.12
	bars_to = 0.03

## The battleship: the towers sink and you burst out over the bay.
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

## Pixels in the field per engine unit at `p` (things shrink with distance); 0 behind the camera.
func unit_px(p: Vector2) -> float:
	if cam == null or cam.is_position_behind(world(p)):
		return 0.0
	var away := (world(p) - cam.global_position).dot(-cam.global_basis.z)
	# KEEP_WIDTH: the field of view is the width.
	return S * box.size.x * 0.5 / (tan(deg_to_rad(cam.fov * 0.5)) * maxf(away, 0.1))

# ---------- building ----------

## One Shader per code (each new Shader compiles again: a hitch per tower block).
var shaders := {}

func _shader_mat(code: String) -> ShaderMaterial:
	if not shaders.has(code):
		var sh := Shader.new()
		sh.code = code
		shaders[code] = sh
	var m := ShaderMaterial.new()
	m.shader = shaders[code]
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

## What hurts you: lit by itself, so it is as bright far away as near, in a black outline.
func _threat(c: Color) -> StandardMaterial3D:
	var m := _solid(c, 0.0, 0.6)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 0.55
	var edge := StandardMaterial3D.new()
	edge.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	edge.albedo_color = Color(0.03, 0.0, 0.01)
	edge.cull_mode = BaseMaterial3D.CULL_FRONT
	edge.grow = true
	edge.grow_amount = 0.05
	m.next_pass = edge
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
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.3, 0.6)
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	# Glow loses the Vulkan device on older Adreno drivers (Adreno 618 / Galaxy A52,
	# 2020 driver: the app dies ~10 s into play, 2026-12-06), so those phones go without it.
	var gpu_name := RenderingServer.get_video_adapter_name()
	env.glow_enabled = not ("Adreno" in gpu_name and gpu_name.to_int() < 700)
	env.glow_intensity = 0.6
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.2
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.set_glow_level(1, 1.0)
	env.set_glow_level(3, 1.0)
	env.set_glow_level(5, 0.7)
	env.fog_enabled = false   # see hazed() in the shaders
	var we := WorldEnvironment.new()
	we.environment = env
	root3d.add_child(we)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.6, 0.65, 1.0)
	moon.light_energy = 0.55
	moon.light_specular = 0.0   # its reflection was a white ball on the water, brighter than any bullet
	root3d.add_child(moon)
	moon.rotation = Vector3(-0.5, PI - 0.4, 0)
	cam = Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 78.0
	cam.far = 300.0
	# No depth of field: it cost ~38 ms a frame on the UHD 600 PC (2026-12-13 bench), the haze does the job.
	root3d.add_child(cam)

	_build_city()
	_build_ship()
	_build_boss()
	bullets_mm = _multi(_sphere(0.17, 8), _glow(DANGER, 2.0), MAX_BULLETS, false)
	shots_mm = _multi(_box(Vector3(0.06, 0.06, 0.8)), _glow(Color(0.2, 0.6, 0.8), 1.2), MAX_SHOTS, false)
	sparks_mm = _multi(_box(Vector3(0.09, 0.09, 0.09)), _shader_mat(SPARK), MAX_SPARKS, true)

## The avenue: rows of towers both sides (two copies of one strip leapfrog as you
## fly, each one MultiMesh: few draw calls), signs on the street-facing walls,
## sky bridges overhead, traffic far below, the wet street at the bottom.
func _build_city() -> void:
	city = Node3D.new()
	root3d.add_child(city)
	var tmat := _shader_mat(TOWER % NOISE)
	city_mats.append(tmat)
	towers_mm = MultiMesh.new()
	towers_mm.transform_format = MultiMesh.TRANSFORM_3D
	towers_mm.use_colors = true
	towers_mm.use_custom_data = true
	towers_mm.mesh = _box(Vector3.ONE)
	towers_mm.instance_count = TOWERS
	signs_mm = MultiMesh.new()
	signs_mm.transform_format = MultiMesh.TRANSFORM_3D
	signs_mm.use_colors = true
	signs_mm.use_custom_data = true
	signs_mm.mesh = QuadMesh.new()
	signs_mm.instance_count = SIGNS
	var si := 0
	var bottom := FLOOR_Y - 2.0
	for i in TOWERS:
		var side := 1.0 if i % 2 == 0 else -1.0
		var w := rng.randf_range(4.0, 9.0)
		var d := rng.randf_range(4.0, 11.0)
		# Two rows line the avenue; the rest fill the city out to the sides.
		var row := i % 4
		var lat := WALL_X + w * 0.5 + rng.randf_range(0.0, 1.2)
		if row == 2:
			lat = WALL_X + 9.0 + w * 0.5 + rng.randf_range(0.0, 3.0)
		elif row == 3:
			lat = rng.randf_range(26.0, 80.0)
		var z := -rng.randf() * STRIP
		var top := rng.randf_range(3.0, 16.0) if row < 2 else rng.randf_range(8.0, 45.0)
		if rng.randf() < 0.15:
			top += rng.randf_range(10.0, 25.0)   # now and then a giant
		var c := Vector3(side * lat, (top + bottom) * 0.5, z)
		towers_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(w, top - bottom, d)), c))
		towers_mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), 1.0 if rng.randf() < 0.4 else 0.0, 0))
		towers_mm.set_instance_color(i, NEONS[rng.randi() % NEONS.size()])
		if si < SIGNS and row < 2 and rng.randf() < 0.8:
			var sw := rng.randf_range(1.0, 1.8)
			var sh := sw * rng.randf_range(4.0, 6.0)
			var face := Vector3(-side, 0, 0)
			var pos := Vector3(c.x - side * (w * 0.5 + 0.25), top - rng.randf_range(sh * 0.6, sh + 8.0), z + rng.randf_range(-d * 0.3, d * 0.3))
			pos.y = maxf(pos.y, FLOOR_Y + sh * 0.6)
			signs_mm.set_instance_transform(si, Transform3D(Basis.looking_at(-face, Vector3.UP) * Basis.from_scale(Vector3(sw, sh, 1.0)), pos))
			signs_mm.set_instance_custom_data(si, Color(rng.randf(), rng.randf(), 0, 0))
			signs_mm.set_instance_color(si, NEONS[rng.randi() % NEONS.size()])
			si += 1
	signs_mm.visible_instance_count = si
	var smat := _shader_mat(SIGN)
	for k in 2:
		var copy := Node3D.new()
		city.add_child(copy)
		for pair in [[towers_mm, tmat], [signs_mm, smat]]:
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = pair[0]
			mi.material_override = pair[1]
			mi.extra_cull_margin = 16384.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			copy.add_child(mi)
		city_copies.append(copy)
	# Sky bridges overhead (lit like the towers) with a neon strip under each.
	bridges_mm = MultiMesh.new()
	bridges_mm.transform_format = MultiMesh.TRANSFORM_3D
	bridges_mm.use_colors = true
	bridges_mm.use_custom_data = true
	bridges_mm.mesh = _box(Vector3.ONE)
	bridges_mm.instance_count = BRIDGES
	bridge_trim_mm = MultiMesh.new()
	bridge_trim_mm.transform_format = MultiMesh.TRANSFORM_3D
	bridge_trim_mm.use_colors = true
	bridge_trim_mm.mesh = _box(Vector3.ONE)
	bridge_trim_mm.instance_count = BRIDGES * 2
	for i in BRIDGES:
		bridges_mm.set_instance_custom_data(i, Color(rng.randf(), 0.9, 0.0, 0))
		bridges_mm.set_instance_color(i, NEONS[i % NEONS.size()])
		for k in 2:
			bridge_trim_mm.set_instance_color(i * 2 + k, NEONS[(i + 1) % NEONS.size()] * 0.12)
	for pair in [[bridges_mm, tmat], [bridge_trim_mm, _shader_mat(SPARK)]]:
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = pair[0]
		mi.material_override = pair[1]
		mi.extra_cull_margin = 16384.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		city.add_child(mi)
	# Flying traffic far below, both ways, dim.
	cars_mm = MultiMesh.new()
	cars_mm.transform_format = MultiMesh.TRANSFORM_3D
	cars_mm.use_colors = true
	cars_mm.mesh = _box(Vector3(0.7, 0.25, 1.8))
	cars_mm.instance_count = CARS
	var cars := MultiMeshInstance3D.new()
	cars.multimesh = cars_mm
	cars.material_override = _shader_mat(SPARK)
	cars.extra_cull_margin = 16384.0
	cars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	city.add_child(cars)
	for i in CARS:
		var coming := i % 2 == 0
		car_lanes.append({"x": rng.randf_range(-7.5, 7.5), "y": rng.randf_range(FLOOR_Y + 2.0, -4.0),
			"v": rng.randf_range(10.0, 26.0) * (1.0 if coming else -0.6), "ph": rng.randf() * 240.0,
			"col": Color(0.012, 0.02, 0.05) if coming else Color(0.02, 0.012, 0.05)})   # dim: white and red lights read as bullets
	# The street (later the bay), wide enough to reach the far rows.
	street_mat = _shader_mat(STREET % NOISE)
	city_mats.append(street_mat)
	var pm := PlaneMesh.new()
	pm.size = Vector2(200.0, 320.0)
	street = _part(root3d, pm, street_mat, Vector3(0, FLOOR_Y, -120.0))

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

## A library model, fitted: nose turned to -Z, `length` long, centred.
## Null when the pack has no such file (then the caller builds its own).
func _library_model(path: String, length: float, yaw: float = 0.0) -> Node3D:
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
	root3d.add_child(ship)
	var jet := _library_model(JET_MODEL, JET_LEN, PI)
	var flame_z := 1.25
	if jet:
		ship.add_child(jet)
		flame_z = JET_LEN * 0.5 + 0.35
		# A neon underglow so the dark jet reads over the street.
		_part(ship, _box(Vector3(0.05, 0.03, JET_LEN * 0.6)), _mat("ship_edge", _glow.bind(Color("29e6ff"), 3.0)), Vector3(0, -0.2, 0.1))
	else:
		var hull := _mat("ship_hull", _solid.bind(Color("2a1a5e"), 0.7, 0.3))
		var edge := _mat("ship_edge", _glow.bind(Color("29e6ff"), 3.0))
		var trim := _mat("ship_trim", _glow.bind(Color("ffae2b"), 2.5))
		_part(ship, _prism(Vector3(0.55, 1.9, 0.35)), hull, Vector3(0, 0, -0.1), Vector3(-PI / 2.0, 0, 0))
		_part(ship, _prism(Vector3(2.3, 0.9, 0.08)), hull, Vector3(0, -0.02, 0.25), Vector3(-PI / 2.0, 0, 0))
		for sd in [-1.0, 1.0]:
			_part(ship, _box(Vector3(0.05, 0.05, 0.8)), edge, Vector3(sd * 0.62, 0.0, 0.42), Vector3(0, sd * 0.95, 0))
			_part(ship, _box(Vector3(0.05, 0.25, 0.3)), trim, Vector3(sd * 1.1, 0.1, 0.62))
		_part(ship, _sphere(0.16, 10), _mat("cockpit", _glow.bind(Color(0.3, 0.9, 1.0), 1.6)), Vector3(0, 0.15, -0.25))
	for sd in [-1.0, 1.0]:
		_part(ship, _sphere(0.13, 8), _mat("ship_jet", _glow.bind(Color(0.8, 0.97, 1.0), 3.0)), Vector3(sd * 0.18, 0, flame_z - 0.5))
		var fl := CylinderMesh.new()
		fl.top_radius = 0.12
		fl.bottom_radius = 0.0
		fl.height = 1.0
		fl.radial_segments = 8
		flames.append(_part(ship, fl, _mat("ship_flame", _glow.bind(Color(0.16, 0.8, 1.0), 2.5)), Vector3(sd * 0.18, 0, flame_z), Vector3(PI / 2.0, 0, 0)))
	# The hitbox, the white dot, is drawn by the game at the exact spot (it floated 0.45 above it here).
	var light := OmniLight3D.new()
	light.light_color = Color(0.3, 0.9, 1.0)
	light.omni_range = 5.0
	light.light_energy = 1.8
	light.position = Vector3(0, 1.0, 0.6)
	ship.add_child(light)

func _build_boss() -> void:
	boss_node = Node3D.new()
	root3d.add_child(boss_node)
	boss_node.visible = false
	var hull := _mat("boss_hull", _threat.bind(Color("8a1a24")))
	var trim := _mat("boss_trim", _glow.bind(Color("ff9a7a"), 1.4))
	_part(boss_node, _box(Vector3(5.2, 0.9, 3.0)), hull, Vector3.ZERO)
	_part(boss_node, _prism(Vector3(6.2, 2.4, 0.5)), hull, Vector3(0, 0, -0.2), Vector3(-PI / 2.0, 0, 0))
	_part(boss_node, _box(Vector3(3.6, 0.7, 1.6)), hull, Vector3(0, 0.7, 0.2))
	_part(boss_node, _box(Vector3(5.25, 0.06, 0.06)), trim, Vector3(0, 0.45, 1.5))
	_part(boss_node, _box(Vector3(0.06, 0.06, 3.0)), trim, Vector3(-2.6, 0.45, 0))
	_part(boss_node, _box(Vector3(0.06, 0.06, 3.0)), trim, Vector3(2.6, 0.45, 0))
	for x in [-2.0, -1.2, 1.2, 2.0]:
		_part(boss_node, _sphere(0.28, 8), _mat("boss_gun", _glow.bind(DANGER, 2.0)), Vector3(x, 0.6, 0.6))
	boss_core = _part(boss_node, _sphere(0.5, 14), _glow(Color("ff4f9a"), 4.0), Vector3(0, 0.9, 0.9))
	laser = _part(root3d, _box(Vector3(1, 1, 1)), _glow(DANGER, 4.0), Vector3.ZERO)
	laser_sight = _part(root3d, _box(Vector3(1, 1, 1)), _glow(DANGER, 3.0), Vector3.ZERO)
	laser.visible = false
	laser_sight.visible = false

func _model(kind: String) -> Node3D:
	var n := Node3D.new()
	var col: Color = {"dart": Color("ff5a3c"), "gunship": Color("ff4a5a"), "turret": DANGER, "bomber": Color("ff6a2b")}[kind]
	# Bright red bodies with pale trim (until 2026-12-26 nearly black ones with green, violet and orange trim).
	var hull := _mat("hull_" + kind, _threat.bind(col))
	var glow := _mat("glow_" + kind, _glow.bind(col.lerp(Color.WHITE, 0.6), 1.2))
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
				_part(n, _sphere(0.18, 8), _mat("bomb_pod", _solid.bind(Color(0.15, 0.0, 0.02), 0.2, 0.5)), Vector3(sd * 1.6, 0, 0.2))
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

# ---------- the towers in your path (engine islands) ----------

## The i-th block node (one per island on screen), built on first use.
func _block(i: int) -> MeshInstance3D:
	while blocks.size() <= i:
		var mi := MeshInstance3D.new()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = _shader_mat(BLOCK % NOISE)
		city_mats.append(mi.material_override)
		root3d.add_child(mi)
		var mast := _part(mi, _box(Vector3(0.06, 1.6, 0.06)), _mat("mast", _solid.bind(Color(0.1, 0.1, 0.14), 0.8, 0.4)), Vector3.ZERO)
		mast.name = "mast"
		var blink := _part(mast, _sphere(0.1, 8), _mat("blink", _glow.bind(SOLID, 2.0)), Vector3(0, 0.8, 0))
		blink.name = "blink"
		for k in 2:
			_part(mi, _box(Vector3(0.6, 0.3, 0.5)), _mat("ac", _solid.bind(Color(0.12, 0.13, 0.16), 0.6, 0.5)), Vector3.ZERO).name = "ac%d" % k
		blocks.append(mi)
	return blocks[i]

## One island as a tower: its outline extruded from the street up to ROOF_Y.
func _block_mesh(pts: PackedVector2Array) -> ArrayMesh:
	var q: Array = []
	var minr := INF
	for p in pts:
		var v := Vector3(p.x * S, 0.0, p.y * S * ZS)
		q.append(v)
		minr = minf(minr, Vector2(v.x, v.z).length())
	var bot := FLOOR_Y - ROOF_Y - 2.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var u := 0.0
	var n := q.size()
	for i in n:
		var a: Vector3 = q[i]
		var b: Vector3 = q[(i + 1) % n]
		var len := a.distance_to(b)
		var nrm := (b - a).cross(Vector3.UP).normalized()
		if nrm.dot((a + b) * 0.5) < 0.0:
			nrm = -nrm
		var quad := [[a, Vector2(u, 0.0)], [b, Vector2(u + len, 0.0)], [b + Vector3(0, bot, 0), Vector2(u + len, -bot)],
			[a + Vector3(0, bot, 0), Vector2(u, -bot)]]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_color(Color(0, 0, 0))
			st.set_normal(nrm)
			st.set_uv(quad[k][1])
			st.add_vertex(quad[k][0])
		u += len
	for i in n:
		var a: Vector3 = q[i]
		var b: Vector3 = q[(i + 1) % n]
		for v in [Vector3.ZERO, a, b]:
			st.set_color(Color(1, 0 if v == Vector3.ZERO else 1, 0))
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(v.x, v.z) / maxf(0.2, minr))
			st.add_vertex(v)
	return st.commit()

func _sync_blocks() -> void:
	var n := 0
	for isl in engine.islands:
		var mi := _block(n)
		n += 1
		mi.visible = true
		var pts: PackedVector2Array = isl.pts
		if mi.get_meta("key", Vector2.INF) != pts[0]:
			mi.set_meta("key", pts[0])
			mi.mesh = _block_mesh(pts)
			var seed_f := absf(pts[0].x) * 0.37
			var m: ShaderMaterial = mi.material_override
			m.set_shader_parameter("seed", fmod(seed_f, 50.0))
			m.set_shader_parameter("neon", SOLID)   # every solid tower the same yellow (its own neon until 2026-12-26)
			# Antenna and air units on the roof, somewhere inside the outline.
			var minr := INF
			for p in pts:
				minr = minf(minr, Vector2(p.x * S, p.y * S * ZS).length())
			var mast := mi.get_node("mast") as Node3D
			var a0 := seed_f * 5.0
			mast.position = Vector3(cos(a0), 0.0, sin(a0)) * minr * 0.85 + Vector3(0, 0.8, 0)
			for k in 2:
				var ac := mi.get_node("ac%d" % k) as Node3D
				ac.position = Vector3(cos(a0 + 2.2 + k * 1.3), 0.0, sin(a0 + 2.2 + k * 1.3)) * minr * 0.8 + Vector3(0, 0.15, 0)
		mi.position = world(isl.p, ROOF_Y)
		(mi.material_override as ShaderMaterial).set_shader_parameter("dead", 1.0 if isl.get("hit", false) else 0.0)
		var blink := mi.get_node("mast/blink") as Node3D
		blink.visible = fmod(t + float(n) * 0.37, 1.3) < 0.3
	for j in range(n, blocks.size()):
		blocks[j].visible = false

# ---------- every frame ----------

## `sparks`: the game's [pos, vel, life, colour] list; `anim_t` for blinking.
func tick(dt: float, sparks: Array, anim_t: float, boss_col: Color) -> void:
	if not on:
		return
	# The 3D draws at most ~`pixels` pixels and is stretched to the screen (the 2D on top stays sharp):
	# the frame time follows the pixel count (2026-12-13 bench, UHD 600 PC at 720 x 1280: the 3D cost ~25 ms at 480k pixels, ~12 ms at 300k).
	var px := float(vp.size.x * vp.size.y)
	vp.scaling_3d_scale = clampf(sqrt(pixels / maxf(1.0, px)), 0.4, 1.0)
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

	# The city scrolls past; on the reveal the towers sink and the street becomes the bay.
	var off_z := fmod(travel, STRIP)
	city_copies[0].position.z = off_z
	city_copies[1].position.z = off_z - STRIP
	city.position.y = -open_k * 70.0
	street.position.y = FLOOR_Y + open_k * 8.0
	street_mat.set_shader_parameter("travel", fmod(travel, 96.0))
	street_mat.set_shader_parameter("t", t)
	street_mat.set_shader_parameter("open_k", open_k)
	street_mat.set_shader_parameter("line_col", NEONS[(engine.stage - 1) % 2])
	for m in city_mats:
		m.set_shader_parameter("haze", lerpf(0.017, 0.008, open_k))
	sky_mat.set_shader_parameter("open_k", open_k)
	sky_mat.set_shader_parameter("clock", t)
	for i in BRIDGES:
		var z := fmod(travel + i * BRIDGE_GAP, BRIDGE_GAP * BRIDGES) - BRIDGE_GAP * BRIDGES + 12.0
		var y := 9.0 + float(i % 2) * 3.0
		bridges_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(WALL_X * 2.0 + 6.0, 1.6, 3.0)), Vector3(0, y, z)))
		for k in 2:
			bridge_trim_mm.set_instance_transform(i * 2 + k, Transform3D(Basis.from_scale(Vector3(WALL_X * 2.0 + 6.0, 0.08, 0.08)), Vector3(0, y - 0.82, z + (k - 0.5) * 2.9)))
	for i in CARS:
		var L: Dictionary = car_lanes[i]
		var z := fmod(float(L.ph) + travel * 0.7 + t * float(L.v) + 9600.0, 240.0) - 220.0
		cars_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(L.x, L.y, z)))
		cars_mm.set_instance_color(i, L.col)

	# Chase camera: behind and above, sliding with the ship, banking.
	var sp := world(engine.pos)
	var cx := sp.x * 0.55
	cam.position = Vector3(cx, lerpf(5.4, 6.4, open_k), 3.6)
	cam.look_at(Vector3(cx * 0.8, -1.6, -17.0), Vector3.UP)
	cam.rotate_object_local(Vector3.BACK, -bank * 0.12)

	# The jet.
	ship.visible = engine.state != "dead" and (engine.invuln <= 0.0 or fmod(anim_t, 0.16) < 0.09)
	ship.position = sp
	ship.rotation = Vector3(0.0, -bank * 0.15, -bank * 0.7)
	for f in flames:
		f.scale = Vector3(1, randf_range(0.7, 1.4), 1)

	_sync_blocks()

	var counts := {}
	var white := _mat("hit", _glow.bind(Color(1, 1, 1), 2.0))
	for e in engine.enemies:
		var i: int = counts.get(e.kind, 0)
		counts[e.kind] = i + 1
		var node := _pool(e.kind, i)
		node.position = world(e.p, ROOF_Y + 0.25 if e.kind == "turret" else 0.0)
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

	# Pick-ups are drawn by the game on top (_draw_item), sharp and always facing you.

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
				laser_sight.scale = Vector3(0.14, 0.06, length)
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
	pm.set_shader_parameter("rain", 1.0 - open_k * 0.6)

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
