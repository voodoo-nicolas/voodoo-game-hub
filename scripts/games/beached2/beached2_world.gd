extends Node

## Beached 2: the island in real 3D. The game still thinks in flat "island units" (a Vector2: x east,
## y towards the camera, 60 units = 1 metre, origin near the camp), exactly like Beached's plate pixels,
## so the rules, the stand spots and the Pad code stay the same. This node turns those into a 3D scene:
##   terrain (a sand island built in code, bigger than Beached's strip: about 60 x 34 m) -> sea (shader)
##   -> sky (shader: gradient, sun, moon with phase, stars, clouds) + sun / moon lights with shadows
##   -> models (beached2_models.gd) for palms, wreck debris, gather spots, structures, scenery
##   -> the castaway (beached2_castaway.gd), the campfire (beached2_fire.gd), crabs (beached2_crabs.gd).
## `to_screen()` / `from_screen()` / `hit_screen()` are how the game's taps and bubbles meet the 3D picture.

const D = preload("res://scripts/games/beached2/beached2_data.gd")
const M = preload("res://scripts/games/beached2/beached2_models.gd")
const Fire = preload("res://scripts/games/beached2/beached2_fire.gd")
const Castaway = preload("res://scripts/games/beached2/beached2_castaway.gd")
const Solids = preload("res://scripts/games/beached2/beached2_solids.gd")
const Nature = preload("res://scripts/games/beached2/beached2_nature.gd")
const Land = preload("res://scripts/games/beached2/beached2_land.gd")
const Flora = preload("res://scripts/games/beached2/beached2_flora.gd")
const Shade = preload("res://scripts/games/beached2/beached2_shade.gd")
const Cave = preload("res://scripts/games/beached2/beached2_cave_data.gd")
const CaveView = preload("res://scripts/games/beached2/beached2_cave.gd")

const U := 60.0              # island units per metre
# the island outline: a rounded box (|x/RX|^3 + |(z-CZ)/RZ|^3 = 1), metres
const RX := 30.0
const RZ := 17.0
const CZ := -7.0
const NORTH_LIMIT := -13.0   # the jungle starts here: nobody walks further back (metres)
const ROCK := Vector3(-21.0, 0.0, -7.2)    # the cave rock (centre, metres); ROCK_R keeps feet out of it
const ROCK_R := 4.6
const PALM_SOLID := 0.3        # trunk radius (m) she walks round (owner 2026-12-15: palms and the big rock are solid)
const TREE_SOLID := 0.45
const BAMBOO_SOLID := 0.75     # the clump's stems spread about 0.7 m from its centre
const TREE_SLIM := 0.78        # palms and jungle trees are this much as wide as the model (owner 2026-12-15)
const BUSH_COUNT := 170        # small bushes behind the beach (was 70 big ones)
## Built things she walks round (2026-12-16: she could stand in the campfire). Beds, shelters, the hammock, the
## garden and things in the water stay walk-through: she sleeps or works on them.
const SOLID_BUILT := ["campfire", "crafting_stump", "rain_catcher", "water_still", "drying_rack", "kiln", "smokehouse",
	"sundial", "sos_flag", "wood_chest", "birdcage", "desalinator", "windmill", "lighthouse", "spyglass_tower",
	"shellphone", "coconut_radio", "museum", "shrine", "slingshot", "seagull_post", "arcade", "cinema"]
const WADE := 1.035          # how far out she may wade (outline units)
## The camera, from the castaway's feet: low enough that the far sea and the sky sit in the top fifth of the screen.
const CAM_OFF := Vector3(0, 3.0, 8.4)      # closer since the cartoon castaways (about 1.6 m tall)

## (Retired 2026-12-22: the sea is drawn by Land.SEA_SHADER now. Kept for reference.)
const SEA_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform vec3 shallow : source_color = vec3(0.30, 0.82, 0.80);
uniform vec3 deep : source_color = vec3(0.05, 0.36, 0.62);
uniform vec3 horizon_col : source_color = vec3(0.8, 0.93, 0.95);
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 far_col : source_color = vec3(0.27, 0.53, 0.72);   // the open sea far out (the sky dome uses it too)
uniform vec3 fog_col : source_color = vec3(0.8, 0.93, 0.95);
uniform float fog_d = 0.0015;
uniform float amp = 0.4;
uniform float night = 0.0;
uniform float level = 0.0;
varying vec3 wp;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 q = abs(vec2(wp.x / 30.0, (wp.z + 7.0) / 17.0));
	float n = pow(q.x * q.x * q.x + q.y * q.y * q.y, 1.0 / 3.0);
	float d = (n - (1.0 - level / 4.0)) * 17.0;          // about metres out from the waterline
	float dep = smoothstep(0.0, 1.0, clamp(d / 10.0, 0.0, 1.0));
	vec3 col = mix(shallow, deep, dep);
	float w = sin(wp.x * 0.8 + TIME * 0.9) + sin(wp.z * 1.1 - TIME * 0.7 + wp.x * 0.3);
	col += 0.018 * w * (0.5 + amp);
	// rollers that follow the shore and die on the sand
	float wob = sin(wp.x * 0.35 + wp.z * 0.2 + TIME * 0.3) * 1.3;
	float band = sin(d * 1.9 + wob + TIME * (0.9 + amp * 0.9));
	float foam = smoothstep(0.80 - amp * 0.2, 1.0, band) * (1.0 - smoothstep(0.3, 4.0 + amp * 5.0, d)) * step(0.0, d);
	float edge = (1.0 - smoothstep(0.0, 0.45 + 0.15 * sin(TIME * 1.3 + wp.x), d)) * step(-0.3, d);
	float white = clamp(foam * 0.75 + edge * 0.9, 0.0, 1.0);
	// sun sparkles by day, plankton glints by night
	vec2 cell = floor(wp.xz * 2.2);
	float h = hash(cell);
	float tw = pow(max(0.0, sin(TIME * (1.5 + h * 3.0) + h * 40.0)), 24.0);
	vec3 sc = mix(vec3(1.0, 1.0, 0.92), vec3(0.4, 1.0, 0.95), night);
	float spark = step(0.992, h) * tw * 0.7;
	float dist = length(wp.xz - CAMERA_POSITION_WORLD.xz);
	col = mix(col * tint, vec3(1.0) * mix(tint, vec3(1.0), 0.35), white) + sc * spark * mix(0.8, 1.3, night);
	// far out it settles to the open-sea colour, then the weather's haze: the sky dome paints the same colour
	// under its horizon, so the sea never ends and meets the sky in one clean line (owner 2026-12-15)
	col = mix(col, far_col, smoothstep(40.0, 300.0, dist));
	col = mix(col, fog_col, 1.0 - exp(-fog_d * min(dist, 440.0)));
	ALBEDO = col;
	ALPHA = clamp(mix(0.5, 0.97, smoothstep(0.0, 5.0, d)) + white * 0.4, 0.0, 1.0);
}
"""

## The sky is a big dome round the camera with an unshaded shader, NOT a Godot Sky resource: a Sky whose shader
## uses TIME must rebuild its lighting cubemap every frame (measured 2026-12-13 on an Intel UHD 600: 100 ms a
## frame, the game ran at 3 fps), and nothing here is lit by the sky anyway (ambient = a colour).
const SKY_SHADER := """
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, fog_disabled, shadows_disabled;
varying vec3 v_dir;
uniform vec3 top : source_color = vec3(0.24, 0.6, 0.84);
uniform vec3 horizon : source_color = vec3(0.8, 0.93, 0.95);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_col : source_color = vec3(1.0, 0.95, 0.8);
uniform vec3 moon_dir = vec3(0.0, -1.0, 0.0);
uniform float moon_phase = 0.5;
uniform float moon_flip = 1.0;
uniform float stars = 0.0;
uniform float cloudiness = 0.2;
uniform vec3 cloud_col : source_color = vec3(1.0);
uniform float curse = 0.0;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 sea_col : source_color = vec3(0.4, 0.6, 0.75);   // the far sea, as the sea shader paints it
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() {
	v_dir = VERTEX;
}
void fragment() {
	vec3 d = normalize(v_dir);
	if (d.y < -0.01) {      // under the horizon the sea lies over it: no clouds or stars worked out for nothing
		ALBEDO = sea_col;
	} else {
	float h = clamp(d.y, 0.0, 1.0);
	vec3 col = mix(horizon, top, pow(h, 0.5));
	float up = smoothstep(-0.02, 0.06, d.y);
	// stars
	vec2 suv = d.xz / (abs(d.y) + 0.4) * 60.0;
	float sh = hash(floor(suv));
	float tw = 0.6 + 0.4 * sin(TIME * (1.0 + sh * 3.0) + sh * 50.0);
	// col += vec3(1.0, 0.97, 0.9) * step(0.985, sh) * tw * stars * up;      // square stars
	vec2 sf = fract(suv) - 0.5 - (vec2(hash(floor(suv) + 1.3), hash(floor(suv) + 2.7)) - 0.5) * 0.5;
	float sdot = smoothstep(0.05 + 0.12 * fract(sh * 91.0), 0.0, length(sf));
	col += vec3(1.0, 0.97, 0.9) * step(0.93, sh) * sdot * tw * stars * up;
	// sun: a disc, a tight glare and a wide warm wash
	float sd = max(dot(d, normalize(sun_dir)), 0.0);
	col += sun_col * (smoothstep(0.9990, 0.9994, sd) * 1.4 + pow(sd, 260.0) * 0.55 + pow(sd, 6.0) * 0.16) * up * step(-0.05, sun_dir.y);
	// moon with its phase
	vec3 md = normalize(moon_dir);
	vec3 mr = normalize(cross(md, vec3(0.0, 1.0, 0.0)));
	vec3 mu = cross(mr, md);
	vec2 m = vec2(dot(d, mr) * moon_flip, dot(d, mu)) / 0.05;
	float inside = step(length(m), 1.0) * step(0.0, dot(d, md)) * up;
	float k = cos(moon_phase * 6.28318);
	float limb = sqrt(max(0.0, 1.0 - m.y * m.y));
	float lit = moon_phase < 0.5 ? step(k * limb, m.x) : step(m.x, -k * limb);
	vec3 mcol = mix(vec3(0.95, 0.96, 1.0), vec3(0.85, 0.12, 0.1), curse);
	lit = mix(lit, 1.0, curse);
	col = mix(col, mix(col + vec3(0.04), mcol, lit), inside);
	col += mcol * pow(max(dot(d, md), 0.0), 60.0) * 0.12 * up * step(0.0, md.y);
	// clouds (2026-12-30: heaped fair-weather clouds with lit tops and grey undersides, read from the noise
	// picture; the old ones were three rounds of noise maths per pixel and looked smeared)
	vec2 cuv = d.xz / (d.y + 0.22) + vec2(TIME * 0.0035, TIME * 0.0012);
	float c1 = texture(noise_tex, cuv * 0.21).r;
	float c2 = texture(noise_tex, cuv * 0.83 + 0.37).r;
	float c3 = texture(noise_tex, cuv * 0.21 + sun_dir.xz * 0.028).r;
	float dens = c1 * 0.74 + c2 * 0.26;
	float at = 0.70 - cloudiness * 0.44;
	float cov = smoothstep(at, at + 0.10, dens);
	float thick = smoothstep(at, at + 0.30, dens);
	float lit_side = clamp(0.62 + (c1 - c3) * 3.2, 0.0, 1.0);
	vec3 low_col = mix(cloud_col * vec3(0.66, 0.73, 0.82), horizon, 0.25);
	vec3 cl = mix(low_col, cloud_col, clamp(lit_side + 0.30 - thick * 0.45, 0.0, 1.0));
	col = mix(col, cl, cov * smoothstep(0.03, 0.20, d.y) * 0.95);
	// a bank of far heaps standing on the horizon
	vec2 ring = normalize(d.xz + 0.0001);
	float heap = texture(noise_tex, ring * 0.33 + vec2(TIME * 0.0006, 0.2)).r;
	float puff = texture(noise_tex, vec2(ring.x * 2.6 + ring.y * 1.9, d.y * 3.4) + 0.1).r;
	float tall = max(heap - 0.42, 0.0) * (0.26 + cloudiness * 0.20) + (puff - 0.5) * 0.07;
	float bank = smoothstep(0.0, 0.016, tall - d.y) * smoothstep(-0.01, 0.03, d.y);
	vec3 bc = mix(mix(horizon, cloud_col, 0.45), cloud_col, clamp(d.y / max(tall, 0.03) * 0.9 + (puff - 0.5) * 1.3, 0.0, 1.0));
	col = mix(col, bc, bank * 0.85);
	// under the horizon: the far sea, so it reaches all the way round (the sea mesh stops at the camera's far
	// distance); a hair-thin soft edge keeps the line from shimmering
	col = mix(col, sea_col, 1.0 - smoothstep(-0.0025, 0.0012, d.y));
	ALBEDO = col;
	}
}
"""

## A soft pulsing rim laid over a model: the quest objective (gold) or what A would use (pale).
const RIM_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back;
uniform vec3 col : source_color = vec3(1.0, 0.8, 0.25);
uniform float amount = 1.0;
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	float pulse = 0.6 + 0.4 * sin(TIME * 5.0);
	ALBEDO = col * (0.16 + f * 1.1) * amount * pulse;
}
"""

var engine
var root: Node3D             # everything 3D hangs here
var cam: Camera3D
var castaway                 # Castaway node
var fire                     # Fire node (only once built)
var sorted: Node3D           # kept for the crabs (they add themselves here)
var env: Environment
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var water: MeshInstance3D
var focus_id := ""
var mark_ids: Array = []
var cursed := false
var _sea_mat: ShaderMaterial
var _sky_mat: ShaderMaterial
var _rim_mark: ShaderMaterial
var _rim_focus: ShaderMaterial
var _rimmed := {}            # node -> which rim it wears now
var _arrows: Array = []
var _goal_rings: Array = []  # a gold ring on the sand round each goal, under its arrow (2027-01-01)
var _dolphin: Node3D
var flora                    # beached2_flora.gd: palms, undergrowth, bamboo, driftwood, barrels (2026-12-30)
var shade                    # beached2_shade.gd: the painted shade on the sand (2026-12-30)
var _cave_mat: ShaderMaterial
var _mouth: MeshInstance3D   # the dark way into the rock: it glows when the rock is the goal
var _standing: Array = []    # scenery that never moves, for the shade: {"p", "r", "h", ...}
var _shade_dirty := true
var _shade_wait := 0.0
var _shade_way := Vector2.INF      # the sun the shade was painted for
var _shade_sun := -1.0
var _sun_from := Vector3.UP        # where the light comes from now, and how strong it is (0..1)
var _sun_now := 0.0
var _foot := {}              # node -> [radius, height] for the shade
var land                     # beached2_land.gd: sand, sea and rock materials, boulders, bamboo (2026-12-22)
var _sand_mat: ShaderMaterial
var nature                   # beached2_nature.gd: weather you see and hear, the island's animals (2026-12-16)
var cave                     # beached2_cave.gd: the three rooms in the rock (2027-01-01)
var place := ""              # the room on screen ("" = the island); the game moves it after engine.place, behind a fade
var _cam_out := [0.0, 0.343, 8.92]      # how the player had the camera outside
var cam_free := false        # tools: the camera stays where the tool put it
## The player turns the camera round the castaway (owner, 2026-12-14): `cam_yaw` 0 = from the sea looking
## inland, `cam_pitch` = how high it looks down from, `cam_dist` = how far back (metres).
var cam_yaw := 0.0
var cam_pitch := 0.343
var cam_dist := 8.92
const CAM_PITCH_MIN := 0.09
const CAM_PITCH_MAX := 1.25
const CAM_DIST_MIN := 4.5
const CAM_DIST_MAX := 16.0
var _packed := {}            # model key -> PackedScene (or null)
var _matte := {}             # model key -> its materials were made matte
var _palms := {}             # id -> Node3D
var _washed := {}            # buoy -> Node3D, shown once a storm brought it (Engine.washed_in)
var _stumps := {}
var _debris := {}
var _props := {}             # structure id -> Node3D
var _piles := {}             # spot id -> Node3D (its children vanish as the stock runs down)
var _looks := {}             # the opening's look-around spots (D.LOOKS): a glowing ring, shown only while it is the goal
var _shore: Node3D
var _garden_state := ""
var _garden_extra: Node3D
var _hammock: Node3D
var _rain: CPUParticles3D
var _curse_nodes: Array = []
var _wind := 0.25
var _t := 0.0
var _old_msaa := -1
var _old_scale := 1.0
var _dome: MeshInstance3D    # the sky
var _cam_foc := Vector3.INF
var quality := 0
var auto_quality := true     # tools switch this off for screenshots
var _q_frames := 0
var _q_time := 0.0
static var _kept_quality := 2
static var _kept_climb := true      # false once a level proved too slow: no more steps up
var _blades: Array = []
var _lamps: Array = []

# ================================================================ the shape of the island (static)

## The coast is not a neat oval (owner 2026-12-22: "smooth contours, realistic"): how far the waterline sits from
## the middle in the direction `a` (radians; 0 = east, a quarter turn = towards the camp's sea), as a share of
## the plain outline. The camp's own beach barely moves (everything on it was placed against the old line);
## the back and the two ends get bays and points, and the four corners are rounded off.
## The sea and sand shaders carry the same sum (Land.COAST_GLSL): change both together.
static func coast(a: float) -> float:
	var back := smoothstep(0.15, -0.35, sin(a))
	var s2 := sin(2.0 * a)
	return 1.0 + back * (0.09 * sin(2.0 * a + 0.7) + 0.06 * sin(3.0 * a + 2.1) + 0.035 * sin(5.0 * a + 0.3)) \
			+ 0.010 * sin(7.0 * a + 1.3) + 0.006 * sin(11.0 * a + 0.5) - 0.05 * s2 * s2

## How far out a spot is: 0 = the middle, 1 = the waterline (mean tide), more = out at sea.
static func n_of(p: Vector2) -> float:
	# var x := absf(p.x / U / RX)
	# var z := absf((p.y / U - CZ) / RZ)
	# return pow(x * x * x + z * z * z, 1.0 / 3.0)
	if p.x < -9000.0:      # in the cave: no sea there
		return 0.0
	var xx := p.x / U / RX
	var zz := (p.y / U - CZ) / RZ
	var x := absf(xx)
	var z := absf(zz)
	return pow(x * x * x + z * z * z, 1.0 / 3.0) / coast(atan2(zz, xx))

## Ground height in metres at an island-unit spot (the sea is at 0, plus the tide).
static func ground_h(p: Vector2) -> float:
	if p.x < -9000.0:
		return Cave.floor_h(p)
	var n := n_of(p)
	if n >= 1.0:
		# return maxf(-(n - 1.0) * 4.0, -3.0)
		var o := n - 1.0      # the beach's own slope carries on under the water, then drops away: no kink at the waterline
		return maxf(-2.3 * o - 9.0 * o * o, -3.0)
	var x := p.x / U
	var z := p.y / U
	var h := 1.15 * (1.0 - n * n)
	h += 3.2 * exp(-((x + 3.0) * (x + 3.0) / 260.0 + (z + 20.0) * (z + 20.0) / 26.0))      # the ridge behind the palms
	# h += 0.05 * sin(x * 0.9 + z * 0.5) * sin(z * 0.7 - x * 0.3) * (1.0 - n)                # low dunes
	var inland := 1.0 - n
	h += 0.05 * sin(x * 0.9 + z * 0.5) * sin(z * 0.7 - x * 0.3) * inland                   # low dunes
	h += 0.16 * sin(x * 0.31 + z * 0.23 + 1.0) * sin(z * 0.27 - x * 0.17) * minf(inland * 3.0, 1.0)      # long soft swells in the sand
	h += 0.07 * exp(-(n - 0.87) * (n - 0.87) / 0.0018)      # the berm: the low crest the highest waves leave
	return h

static func walkable(p: Vector2) -> bool:
	if p.x < -9000.0:
		return Cave.walkable(p) and not Solids.blocked(p)
	if n_of(p) > WADE:      # the whole island, jungle and ridge included (owner, 2026-12-14); NORTH_LIMIT is retired
		return false
	return Vector2(p.x / U - ROCK.x, p.y / U - ROCK.z).length() > ROCK_R and not Solids.blocked(p)

## Nearest spot to `p` she may stand on.
static func walk_point(p: Vector2) -> Vector2:
	if walkable(p):
		return p
	var a := Vector2(0, -60)
	if p.x < -9000.0:
		a = Cave.ROOMS[Cave.room_of(p)].c
	var lo := 0.0
	var hi := 1.0
	for i in 18:
		var mid := (lo + hi) / 2.0
		if walkable(a.lerp(p, mid)):
			lo = mid
		else:
			hi = mid
	return a.lerp(p, lo)

## Where to head for on the way from `a` to `b` (the cave's bridge).
func via(a: Vector2, b: Vector2) -> Vector2:
	return Cave.via(a, b) if a.x < -9000.0 else b

## Standing by the water (close enough to fish from here).
static func near_water(p: Vector2) -> bool:
	return n_of(p) > 0.9

func to3(p: Vector2, lift := 0.0) -> Vector3:
	return Vector3(p.x / U, ground_h(p) + lift, p.y / U)

## Screen position of an island spot, `lift` metres above the ground.
func to_screen(p: Vector2, lift := 0.0) -> Vector2:
	if cam == null:
		return Vector2.ZERO
	return cam.unproject_position(to3(p, lift))

## The island spot under a screen point.
func from_screen(sp: Vector2) -> Vector2:
	var o := cam.project_ray_origin(sp)
	var dir := cam.project_ray_normal(sp)
	var y := 0.3
	var hit := Vector3.ZERO
	for i in 3:      # the beach is nearly flat: two or three steps land on the real height
		if absf(dir.y) < 0.001:
			break
		var t := (y - o.y) / dir.y
		if t < 0.0:
			t = 400.0
		hit = o + dir * t
		y = maxf(ground_h(Vector2(hit.x, hit.z) * U), 0.0)
	return Vector2(hit.x, hit.z) * U

# ================================================================ building the scene

func setup(e) -> void:
	engine = e
	root = Node3D.new()
	add_child(root)
	sorted = root
	land = Land.new()
	land.lite = _kept_quality == 2
	flora = Flora.new(land.noise_tex())
	shade = Shade.new()
	_build_env()
	_build_terrain()
	_build_sea()
	_rim_mark = _rim_mat(Color(1.0, 0.78, 0.2))
	_rim_focus = _rim_mat(Color(1.0, 0.95, 0.8), 0.55)
	Solids.clear()
	_build_scenery()
	for id in D.PALMS:
		var spec: Array = M.PALMS[id]
		# var p := _fit(_model(spec[0]), float(spec[1]))      # the kit's palms, until 2026-12-30
		var kind := int(str(spec[0]).trim_prefix("#palm"))
		var p: Node3D = flora.palm(kind, float(spec[1]), false)
		p.position = to3(D.PALMS[id].pos, -0.1)
		p.rotation.y = deg_to_rad(float(spec[2]))
		p.set_meta("palm", _palm_shade(kind, float(spec[1]), p.rotation.y, D.PALMS[id].pos))
		root.add_child(p)
		_palms[id] = p
		Solids.add(D.PALMS[id].pos, PALM_SOLID * U)
		var st := _fit(_model(M.STUMP[0]), float(M.STUMP[1]))
		st.position = to3(D.PALMS[id].pos)
		st.visible = false
		root.add_child(st)
		_stumps[id] = st
	for id in D.DEBRIS:
		_debris[id] = _group(M.DEBRIS.get(id, []), D.DEBRIS[id].pos)
	for id in D.SPOTS:
		_piles[id] = _group(M.SPOTS.get(id, []), D.SPOTS[id].pos)
		if id == "bamboo":      # the bamboo clump is solid too (owner 2026-12-15); its stand spot stays clear
			Solids.add(D.SPOTS[id].pos, BAMBOO_SOLID * U)
	for id in D.LOOKS:
		_looks[id] = _look_ring(D.LOOKS[id].pos)
	_shore = _group(M.SHORE, D.SHORE.pos)
	for id in Cave.SOLID:
		Solids.add(Cave.thing_pos(id), float(Cave.SOLID[id]) * U)
	castaway = Castaway.new()
	castaway.world = self
	castaway.look = engine.look
	castaway.position = D.START_POS
	root.add_child(castaway)
	cam = Camera3D.new()
	cam.fov = 40.0
	cam.near = 0.3
	cam.far = 500.0
	root.add_child(cam)
	cam.position = to3(D.START_POS) + CAM_OFF
	cam.look_at(to3(D.START_POS, 1.3))
	cam.make_current()
	for i in 6:      # 4 until 2027-01-01: six palms may have a coconut
		_goal_rings.append(_look_ring(Vector2.ZERO))
		var a := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.26
		cm.bottom_radius = 0.0
		cm.height = 0.5
		cm.radial_segments = 4
		a.mesh = cm
		var am := StandardMaterial3D.new()
		am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		am.albedo_color = Color(1.0, 0.82, 0.25)
		a.material_override = am
		a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		a.visible = false
		root.add_child(a)
		_arrows.append(a)
	cave = CaveView.new()
	cave.world = self
	root.add_child(cave)
	nature = Nature.new()
	add_child(nature)
	nature.setup(self)
	_rain = CPUParticles3D.new()
	_rain.amount = 260
	_rain.lifetime = 0.9
	_rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain.emission_box_extents = Vector3(16, 0.2, 12)
	_rain.direction = Vector3(0.12, -1, 0)
	_rain.spread = 2.0
	_rain.gravity = Vector3.ZERO
	_rain.initial_velocity_min = 16.0
	_rain.initial_velocity_max = 20.0
	var rm := QuadMesh.new()
	rm.size = Vector2(0.025, 0.55)
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(0.8, 0.88, 1.0, 0.45)
	rmat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	rm.material = rmat
	_rain.mesh = rm
	_rain.emitting = false
	root.add_child(_rain)
	var vp := get_viewport()
	if vp:
		_old_msaa = vp.msaa_3d
		_old_scale = vp.scaling_3d_scale
	_set_quality(_kept_quality)
	sync()

func _exit_tree() -> void:
	var vp := get_viewport()
	if vp and _old_msaa >= 0:
		vp.msaa_3d = _old_msaa as Viewport.MSAA
		vp.scaling_3d_scale = _old_scale

## How much the picture costs: 0 = everything (smoothed edges, soft shadows, glow), 1 = no edge smoothing,
## simpler shadows, 85 % sharpness, 2 = no shadows, no glow, 70 % sharpness. `_watch_speed` picks the level
## and remembers it for the next island.
func _set_quality(q: int) -> void:
	quality = clampi(q, 0, 2)
	_kept_quality = quality
	var vp := get_viewport()
	if vp:
		vp.msaa_3d = Viewport.MSAA_2X if quality == 0 else Viewport.MSAA_DISABLED
		vp.scaling_3d_scale = [1.0, 0.85, 0.7][quality]
	if sun:
		sun.shadow_enabled = quality < 2
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if quality == 0 else DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 70.0 if quality == 0 else 42.0
		sun.shadow_blur = 1.6 if quality == 0 else 0.6
	if env:
		env.glow_enabled = quality < 2
	if land:
		land.set_lite(quality == 2)
	if flora:
		flora.thin(quality == 2)

## Starts on the lightest picture and climbs while there is room (owner's PC, 2026-12-14: starting on the
## full picture and stepping down left a weak chip crawling for many seconds, and never stepped down at all
## when every frame took over half a second). One step up at a time; a step that turns out too slow is taken
## back and the climb ends for the session.
func _watch_speed(dt: float) -> void:
	if not auto_quality:
		return
	_q_frames += 1
	if _q_frames <= 8:      # the first frames load models and build shaders: not a fair measure
		return
	_q_time += minf(dt, 1.0)
	if _q_frames < 8 + 20:
		return
	var avg := _q_time / 20.0
	_q_frames = 0
	_q_time = 0.0
	if avg > 0.045:      # under 22 frames a second: too slow here (or the last step up cost too much)
		if quality < 2:
			_set_quality(quality + 1)
		_kept_climb = false
	elif avg < 0.024 and quality > 0 and _kept_climb:      # over 40 frames a second: room for more
		_set_quality(quality - 1)

func _build_env() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	_sky_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SKY_SHADER
	_sky_mat.shader = sh
	_dome = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 440.0
	sm.height = 880.0
	sm.radial_segments = 32
	sm.rings = 16
	_sky_mat.set_shader_parameter("noise_tex", land.noise_tex())
	_dome.mesh = sm
	# drawn before every other see-through thing: a shader without depth writing counts as see-through, and sorted by
	# distance (0: the camera is its middle) the dome was painted OVER the sea wherever no sand lies under it. The
	# whole far sea was the dome's flat blue until 2026-12-30
	_sky_mat.render_priority = -100
	_dome.material_override = _sky_mat
	_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dome.extra_cull_margin = 1000.0
	root.add_child(_dome)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 2.2
	env.glow_enabled = true
	env.glow_intensity = 0.25
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.1
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.18
	env.adjustment_contrast = 1.04
	env.fog_enabled = true
	env.fog_density = 0.0015
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 70.0
	sun.shadow_bias = 0.06
	sun.shadow_blur = 1.6
	root.add_child(sun)
	moon = DirectionalLight3D.new()
	moon.shadow_enabled = false
	moon.light_color = Color(0.62, 0.72, 1.0)
	root.add_child(moon)

## The ground: a fine mesh (half-metre squares) with the sand shader (owner 2026-12-22: "smooth contours,
## realistic"). The old one-metre mesh with painted corners is `_build_terrain_flat` below, unused.
func _build_terrain() -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = land.terrain_mesh(ground_h, n_of, U)
	_sand_mat = land.sand_material()
	_sand_mat.set_shader_parameter("shade_tex", shade.tex)
	_sand_mat.set_shader_parameter("shade_rect", shade.rect())
	mi.material_override = _sand_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

func _build_terrain_flat() -> void:
	var x0 := -52.0
	var z0 := -42.0
	var nx := 104
	var nz := 76
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.09
	var sand := Color(0.88, 0.77, 0.54)
	var sand2 := Color(0.82, 0.70, 0.47)
	var wet := Color(0.66, 0.55, 0.39)
	var grass := Color(0.42, 0.66, 0.28)
	var grass2 := Color(0.30, 0.55, 0.24)
	var bed := Color(0.62, 0.74, 0.62)
	for j in nz + 1:
		for i in nx + 1:
			var x := x0 + float(i)
			var z := z0 + float(j)
			var p := Vector2(x, z) * U
			var h := ground_h(p)
			verts.append(Vector3(x, h, z))
			var e := 0.5
			var hx := ground_h(p + Vector2(e * U, 0)) - ground_h(p - Vector2(e * U, 0))
			var hz := ground_h(p + Vector2(0, e * U)) - ground_h(p - Vector2(0, e * U))
			norms.append(Vector3(-hx, 2.0 * e, -hz).normalized())
			uvs.append(Vector2(x, z) * 0.22)
			var n := n_of(p)
			var k := noise.get_noise_2d(x, z)
			var c := sand.lerp(sand2, clampf(0.5 + k * 1.4, 0.0, 1.0))
			var g := smoothstep(-9.5, -14.0, z + k * 3.0) * (1.0 - smoothstep(0.78, 0.9, n))
			c = c.lerp(grass.lerp(grass2, clampf(0.5 + k * 2.0, 0.0, 1.0)), g)
			c = c.lerp(wet, smoothstep(0.93, 0.985, n))
			c = c.lerp(bed, smoothstep(1.02, 1.25, n))
			cols.append(c)
	for j in nz:
		for i in nx:
			var a := j * (nx + 1) + i
			idx.append_array(PackedInt32Array([a, a + 1, a + nx + 1, a + 1, a + nx + 2, a + nx + 1]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	var nt := NoiseTexture2D.new()      # fine grain, so the sand is not a flat wash
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	var fn := FastNoiseLite.new()
	fn.frequency = 0.06
	nt.noise = fn
	var gr := Gradient.new()
	gr.set_color(0, Color(0.86, 0.86, 0.86))
	gr.set_color(1, Color(1, 1, 1))
	nt.color_ramp = gr
	mat.albedo_texture = nt
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

func _build_sea() -> void:
	water = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1000, 1000)      # follows the camera (tick): as far as the camera sees, every way
	water.mesh = pm
	# _sea_mat = ShaderMaterial.new()
	# var sh := Shader.new()
	# sh.code = SEA_SHADER
	# _sea_mat.shader = sh
	_sea_mat = land.sea_material()
	water.material_override = _sea_mat
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(water)

## Palms, bushes and flowers behind the beach, the cave rock, rocks along the shore and in the sea,
## the wreck offshore. A fixed seed: the same island every time.
func _build_scenery() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261213
	for i in 24:      # palms behind the beach: thin enough that the sea and the sky show between them
		var x := rng.randf_range(-24.0, 25.0)
		var z := rng.randf_range(-22.5, -14.2)
		var p := Vector2(x, z) * U
		if n_of(p) > 0.86:
			continue
		# var t := _fit(_model(M.JUNGLE_TREES[rng.randi() % M.JUNGLE_TREES.size()]), rng.randf_range(5.5, 9.5))
		var kind := rng.randi() % M.JUNGLE_TREES.size()      # the same draws as the kit trees took: each stays where it was
		var tall := rng.randf_range(5.5, 9.5)
		var t: Node3D = flora.palm(kind, tall, true)
		t.position = to3(p, -0.1)
		t.rotation.y = rng.randf() * TAU
		_standing.append(_palm_shade(kind, tall, t.rotation.y, p))
		root.add_child(t)
		Solids.add(p, TREE_SOLID * U)
	# bushes: smaller and more of them (owner 2026-12-15: "make the green bushes smaller and more plentiful";
	# was 70 at 0.6-1.5 m). Their own random stream, so the flowers and rocks after them stay where they were.
	var brng := RandomNumberGenerator.new()
	brng.seed = 20261215
	for i in 70:      # replay the old bush draws, so everything scattered after the bushes stays put
		var ox := rng.randf_range(-25.0, 26.0)
		var oz := rng.randf_range(-22.0, -13.4)
		if n_of(Vector2(ox, oz) * U) > 0.88:
			continue
		rng.randi()
		rng.randf_range(0.6, 1.5)
		rng.randf()
	# (the kits' paper bushes stood here until 2026-12-30: `_undergrowth` plants ferns, broad leaves, hibiscus and grass)
	_undergrowth(brng)
	for i in 60:      # replay the old flower draws, so the rocks after them stay put
		var x := rng.randf_range(-24.0, 25.0)
		var z := rng.randf_range(-20.0, -11.5)
		if n_of(Vector2(x, z) * U) > 0.84:
			continue
		rng.randi()
		rng.randf_range(0.25, 0.5)
		rng.randf()
	# the cave rock: cliffs piled round a dark mouth that faces the camp
	for c in [[0, 0.0, 0.0, 7.0, 0], [1, -3.2, 1.6, 5.2, 80], [2, 2.6, -2.2, 5.8, 200], [3, -1.0, -3.4, 6.4, 130], [1, 2.8, 2.6, 3.6, 300]]:
		# var cl := _fit(_model(M.CLIFFS[int(c[0])]), float(c[3]))      # the kit's flat grey cliffs
		var cl: Node3D = land.rock(40 + int(c[0]) + int(c[4]), float(c[3]) * 1.05, float(c[3]) * 0.72, float(c[3]) * 0.9, 2)
		cl.position = Vector3(ROCK.x + float(c[1]), ground_h(Vector2(ROCK.x + float(c[1]), ROCK.z + float(c[2])) * U) - 0.5, ROCK.z + float(c[2]))
		cl.rotation.y = deg_to_rad(float(c[4]))
		root.add_child(cl)
		_standing.append({"p": Vector2(cl.position.x, cl.position.z), "r": _footprint(cl), "h": float(c[3]) * 0.6})
		Solids.add(Vector2(ROCK.x + float(c[1]), ROCK.z + float(c[2])) * U, _footprint(cl) * U)
	# broken pillars leaning on the domes: [x, z from the middle, width, height, lean] (2026-12-30: the cave rock was a
	# pile of smooth lumps; the Landing picture shows grey crags)
	for c in [[-0.6, -1.4, 2.9, 6.4, 0.05], [1.2, -2.3, 2.5, 5.4, -0.10], [-2.2, -0.2, 2.6, 4.9, 0.13], [-1.2, 1.5, 2.3, 4.3, 0.10], [0.7, 0.5, 2.3, 5.2, -0.05],
			[-3.6, 1.6, 2.2, 3.3, 0.16], [-3.0, 3.0, 1.9, 2.1, 0.10], [-1.2, 3.3, 1.8, 2.7, 0.04], [0.8, 3.0, 1.7, 3.1, -0.06], [2.3, -3.4, 2.1, 4.0, -0.14],
			[3.7, -2.0, 1.8, 2.9, -0.16], [2.2, -0.9, 2.0, 4.4, -0.08], [-4.3, -0.6, 1.9, 2.4, 0.18], [0.2, -4.4, 2.4, 3.8, 0.0]]:
		var px := ROCK.x + float(c[0])
		var pz := ROCK.z + float(c[1])
		var pl: Node3D = land.crag(int(c[2] * 10.0) + int(c[3] * 10.0), float(c[2]), float(c[3]))
		pl.position = Vector3(px, ground_h(Vector2(px, pz) * U) - 0.2, pz)
		pl.rotation = Vector3(float(c[4]) * 0.6, float(c[2]) * 9.0, float(c[4]))
		root.add_child(pl)
	var mouth := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.25
	sm.height = 2.9
	mouth.mesh = sm
	_cave_mat = land.cave_material()
	mouth.material_override = _cave_mat
	_mouth = mouth
	mouth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mouth.position = to3(D.CAVE.pos, 0.9) + Vector3(-0.9, 0, -0.5)
	mouth.scale = Vector3(1.0, 1.0, 0.7)
	root.add_child(mouth)
	# broken stone round the mouth, so it is a hole in the rock and not a black egg on it (2026-12-30)
	var face := Vector3(mouth.position.x - ROCK.x, 0, mouth.position.z - ROCK.z).normalized()
	var across := Vector3(-face.z, 0, face.x)
	for f in [[-10.0, 1.05, 0.95], [18.0, 0.85, 0.9], [50.0, 0.95, 0.85], [84.0, 1.25, 0.8], [118.0, 1.0, 0.85], [150.0, 0.9, 0.95], [186.0, 1.1, 1.0]]:
		var a := deg_to_rad(float(f[0]))
		var st: Node3D = land.rock(70 + int(f[0]), float(f[1]), float(f[2]), float(f[1]) * 0.9)
		st.position = mouth.position + across * cos(a) * 1.35 + Vector3(0, sin(a) * 1.50 - 0.45, 0) + face * 0.10
		st.rotation.y = a * 2.0
		root.add_child(st)
	# rocks: along the far ends of the beach and out in the water
	for i in 34:
		var ang := rng.randf() * TAU
		var n := rng.randf_range(0.98, 1.5)
		var x := cos(ang) * RX * n
		var z := CZ + sin(ang) * RZ * n
		var p := Vector2(x, z) * U
		if absf(x) < 19.0 and z > 0.0 and n_of(p) < 1.22:
			continue      # the camp's own shore stays clear
		# var r := _fit(_model(M.ROCKS[rng.randi() % M.ROCKS.size()]), rng.randf_range(0.6, 2.6))
		var rk := rng.randi() % M.ROCKS.size()      # the same draws as the kit rocks took, so each stays where it was
		var rh := rng.randf_range(0.6, 2.6)
		var r: Node3D = land.rock(rk + (i % 3) * 7, rh * 1.45, rh, rh * 1.2)
		if n_of(p) < WADE + 0.05:      # only the ones she could reach
			Solids.add(p, _footprint(r) * U)
		r.position = to3(p, -0.25)
		r.rotation.y = rng.randf() * TAU
		root.add_child(r)
		if n_of(p) < 1.05:
			_standing.append({"p": p / U, "r": rh * 0.55, "h": rh * 0.7})
	# no shipwreck and no lifeboat (owner 2026-12-15: "it makes you think she could escape the island. THERE IS NO
	# ESCAPE. plus people will want to get in it. same w the broken boat, they will want to explore it").
	# Only the buoy comes, with a storm (Engine.WASHED_IN).
	_dolphin = _fit(_model("qfish/Dolphin"), -2.6)      # leaps past now and then, far out
	_dolphin.position = Vector3(0, -6, 60)
	root.add_child(_dolphin)
	var buoy := _fit(_model("kwater/buoy-flag"), 2.2)
	buoy.position = Vector3(9.0, -0.25, 24.0)
	buoy.rotation.z = deg_to_rad(7.0)
	root.add_child(buoy)
	_washed["buoy"] = buoy
	for k in _washed:
		_washed[k].visible = engine.has_method("washed_in") and engine.washed_in(k)
	# the broken dock is gone (owner 2026-12-15: "remove it all, perhaps the dock can be built later on");
	# the model qpir/Environment_Dock_Broken stays in the pack for that
	# Skull mode: a ghost ship on the horizon, bones on the sand (shown only when cursed)
	var ghost := _fit(_model("kpir/ship-ghost"), -16.0)
	ghost.position = Vector3(-34.0, -0.4, 46.0)
	ghost.rotation.y = deg_to_rad(40.0)
	_tint(ghost, Color(0.55, 1.0, 0.8))
	root.add_child(ghost)
	_curse_nodes.append(ghost)
	for b in [["qpir/Environment_LargeBones", Vector2(14.0, 3.0), -3.0], ["qpir/Environment_Skulls", Vector2(-8.0, 6.5), -1.4],
			["qpir/Prop_Skull", Vector2(6.0, 7.5), 0.4], ["qpir/Characters_Skeleton", Vector2(-13.0, 2.0), 1.8]]:
		var bn := _fit(_model(b[0]), float(b[2]))
		bn.position = to3(Vector2(b[1]) * U)
		bn.rotation.y = rng.randf() * TAU
		root.add_child(bn)
		_curse_nodes.append(bn)
	for nd in _curse_nodes:
		nd.visible = false

## Ferns, broad leaves, hibiscus and grass behind the beach (`rng` = the bushes' own stream), dry beach grass where the
## sand begins. Nothing grows on a spot she works at. Low and plentiful (owner 2026-12-15).
func _undergrowth(rng: RandomNumberGenerator) -> void:
	var noise := FastNoiseLite.new()      # the terrain mesh's own noise: plants stand where the ground is green
	noise.seed = 7
	noise.frequency = 0.09
	var keep: Array = []
	for lot in [D.SPOTS, D.PALMS, D.LOOKS, D.CAMP]:
		for id in lot:
			keep.append(lot[id].pos / U)
			if lot[id].has("stand"):
				keep.append(lot[id].stand / U)
	keep.append(D.CAVE.pos / U)
	keep.append(D.CAVE.stand / U)
	var spots: Array = []
	for i in 1500:
		var x := rng.randf_range(-27.0, 27.0)
		var z := rng.randf_range(-24.0, -8.5)
		var p := Vector2(x, z)
		var pick := rng.randf()
		var size := rng.randf()
		var turn := rng.randf() * TAU
		var n := n_of(p * U)
		if n > 0.90 or Vector2(x - ROCK.x, z - ROCK.z).length() < ROCK_R:
			continue
		var green := smoothstep(-9.5, -14.0, z + noise.get_noise_2d(x, z) * 3.0) * (1.0 - smoothstep(0.76, 0.9, n))
		var kind := 5
		if green < 0.12:
			continue
		if green < 0.42:
			if pick > 0.55:
				continue
			kind = 6
		elif pick < 0.19:
			kind = 0
		elif pick < 0.31:
			kind = 1
		elif pick < 0.42:
			kind = 2 + (i % 3)
		var tall: float = [lerpf(0.7, 1.25, size), lerpf(0.75, 1.3, size), 0.75 + 0.4 * size, 0.75 + 0.4 * size, 0.75 + 0.4 * size, lerpf(0.35, 0.75, size), lerpf(0.3, 0.6, size)][kind]
		var free := true
		for k in keep:
			if p.distance_squared_to(k) < pow(0.55 + (tall * 0.7 if kind < 5 else 0.0), 2.0):
				free = false
				break
		if not free:
			continue
		spots.append([kind, to3(p * U, -0.03), tall, turn])
		if kind < 5:
			_standing.append({"p": p, "r": tall * 0.32, "h": tall * 0.35})
	flora.undergrowth(root, spots)

# ================================================================ models

func _model(key: String) -> Node3D:
	# if key == "#bamboo":
	# 	return land.bamboo()
	if key.begins_with("#pebble"):
		var k := int(key.trim_prefix("#pebble"))
		return land.rock(k + 20, 1.0, 0.42 + 0.06 * (k % 3), 0.85)
	if key.begins_with("#"):
		var own: Node3D = flora.piece(key)
		return own if own else _shape(key)
	if not _packed.has(key):
		var path := M.BASE + key + ".glb"
		if not ResourceLoader.exists(path):
			path = M.BASE + key + ".fbx"      # the Quaternius Survival Pack ships FBX only
		_packed[key] = load(path) if ResourceLoader.exists(path) else null
	var ps = _packed[key]
	if ps == null:
		return _shape("#missing")
	var n: Node3D = ps.instantiate()
	if not _matte.has(key):      # the kits' files leave "metallic" at glTF's default (1 = black without reflections)
		_matte[key] = true
		_make_matte(n)
		if key.get_slice("/", 0) in ["ksurv", "kpir", "knat", "qsurv"]:
			_paint_kit(n, not PLAIN.any(func(w): return w in key))
			if "stump" in key or "/log" in key:      # pale pink in the kit: wood all over
				_all_wood(n)
	return n

## Kit models that keep their own colours (no weathered wood): flags, food, plants, glass.
const PLAIN := ["flag", "ksurv/fish", "crop", "bottle", "ghost", "flower", "grass", "plant", "tree_", "Backpack", "Knife", "Radio", "statue", "stone"]

static func _all_wood(n: Node) -> void:
	if n is MeshInstance3D and n.mesh:
		for s in n.mesh.get_surface_count():
			var m: Material = n.mesh.surface_get_material(s)
			if m is ShaderMaterial:
				m.set_shader_parameter("weather", 2.0)
	for c in n.get_children():
		_all_wood(c)

## The kits' toy colours in this island's paint (Flora.PROP_SHADER). The meshes are shared, so once per model.
func _paint_kit(n: Node, old: bool) -> void:
	if n is MeshInstance3D and n.mesh:
		for s in n.mesh.get_surface_count():
			var m: Material = n.mesh.surface_get_material(s)
			if m is BaseMaterial3D and m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				n.mesh.surface_set_material(s, flora.prop_mat(m, old))
	for c in n.get_children():
		_paint_kit(c, old)

static func _make_matte(n: Node) -> void:
	if n is MeshInstance3D and n.mesh:
		for s in n.mesh.get_surface_count():
			var m: Material = n.mesh.surface_get_material(s)
			if m is BaseMaterial3D:
				m.metallic = 0.0
				m.roughness = maxf(m.roughness, 0.8)
				var c: Color = m.albedo_color      # the kits' leaf colour is a mint teal: a tropical green instead
				if m.albedo_texture == null and c.g > 0.6 and c.b > 0.55 and c.g > c.r + 0.25 and c.b > c.r + 0.15:
					m.albedo_color = Color(0.36, 0.66, 0.22)
	for c in n.get_children():
		_make_matte(c)

static func _aabb_of(n: Node, xf: Transform3D, acc: Array) -> void:
	if n is Node3D:
		xf = xf * n.transform
	if n is MeshInstance3D and n.mesh:
		var b: AABB = xf * n.mesh.get_aabb()
		acc[0] = b if acc[0] == null else acc[0].merge(b)
	for c in n.get_children():
		_aabb_of(c, xf, acc)

## Radius (m) of a placed model's ground footprint, before it is moved: the mean of its half-width and half-depth,
## a little in (rocks and cliffs are wider at the top than where they meet the sand).
static func _footprint(n: Node3D) -> float:
	var acc := [null]
	_aabb_of(n, n.transform.affine_inverse(), acc)
	if acc[0] == null:
		return 0.5
	return (acc[0].size.x + acc[0].size.z) / 4.0 * 0.85

## Wraps `inner` so it stands on the ground at its own centre, `size` metres high (size > 0) or wide (size < 0).
static func _fit(inner: Node3D, size: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.add_child(inner)
	var acc := [null]
	_aabb_of(inner, Transform3D.IDENTITY, acc)
	if acc[0] == null:
		return pivot
	var b: AABB = acc[0]
	var ref := b.size.y if size > 0.0 else maxf(b.size.x, b.size.z)
	var k := absf(size) / maxf(ref, 0.0001)
	inner.scale = inner.scale * k
	inner.position = inner.position * k - Vector3((b.position.x + b.size.x / 2.0) * k, b.position.y * k, (b.position.z + b.size.z / 2.0) * k)
	return pivot

## Multiplies every surface colour under `n` by `c` (its own copies of the materials).
static func _tint(n: Node, c: Color) -> void:
	if n is MeshInstance3D and n.mesh:
		for s in n.mesh.get_surface_count():
			var m: Material = n.get_active_material(s)
			if m is BaseMaterial3D:
				var d: BaseMaterial3D = m.duplicate()
				d.albedo_color = d.albedo_color * c
				n.set_surface_override_material(s, d)
			elif m is ShaderMaterial and m.get_shader_parameter("base") != null:      # a kit model in our own paint
				var d: ShaderMaterial = m.duplicate()
				d.set_shader_parameter("tint", c)
				n.set_surface_override_material(s, d)
	for ch in n.get_children():
		_tint(ch, c)

## A soft golden ring on the sand: where she should go and look around (the opening, owner 2026-12-16).
func _look_ring(p: Vector2) -> Node3D:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.55
	tm.outer_radius = 0.68
	tm.rings = 24
	tm.ring_segments = 4
	mi.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.82, 0.3, 0.75)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = m
	mi.scale = Vector3(1.0, 0.15, 1.0)
	n.add_child(mi)
	n.position = to3(p, 0.05)
	n.visible = false
	root.add_child(n)
	return n

static func _mat(c: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m

## Shapes made in code for things no kit has: all about 1 unit big (then `_fit` scales them).
func _shape(key: String) -> Node3D:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	n.add_child(mi)
	match key:
		"#cage":      # a bamboo birdcage on a post: a ring of bars, a cap and a perch (the parrot is Nature's)
			mi.queue_free()
			var bam := _mat(Color("b59a5a"))
			var post := MeshInstance3D.new()
			var pc := CylinderMesh.new()
			pc.top_radius = 0.04
			pc.bottom_radius = 0.05
			pc.height = 0.45
			pc.radial_segments = 6
			post.mesh = pc
			post.position.y = 0.225
			post.material_override = bam
			n.add_child(post)
			for k in 12:
				var bar := MeshInstance3D.new()
				var bc := CylinderMesh.new()
				bc.top_radius = 0.012
				bc.bottom_radius = 0.012
				bc.height = 0.5
				bc.radial_segments = 4
				bar.mesh = bc
				bar.position = Vector3(cos(TAU * k / 12.0) * 0.22, 0.7, sin(TAU * k / 12.0) * 0.22)
				bar.material_override = bam
				n.add_child(bar)
			for y in [0.45, 0.95]:
				var ring := MeshInstance3D.new()
				var tm := TorusMesh.new()
				tm.inner_radius = 0.2
				tm.outer_radius = 0.24
				tm.rings = 16
				tm.ring_segments = 4
				ring.mesh = tm
				ring.position.y = y
				ring.material_override = bam
				n.add_child(ring)
			var cap := MeshInstance3D.new()
			var cc := CylinderMesh.new()
			cc.top_radius = 0.02
			cc.bottom_radius = 0.25
			cc.height = 0.18
			cc.radial_segments = 12
			cap.mesh = cc
			cap.position.y = 1.04
			cap.material_override = _mat(Color("8a6a3a"))
			n.add_child(cap)
			var perch := MeshInstance3D.new()
			var pm := CylinderMesh.new()
			pm.top_radius = 0.012
			pm.bottom_radius = 0.012
			pm.height = 0.4
			pm.radial_segments = 4
			perch.mesh = pm
			perch.rotation_degrees = Vector3(0, 0, 90)
			perch.position.y = 0.55
			perch.material_override = bam
			n.add_child(perch)
		"#stick":
			var c := CylinderMesh.new()
			c.top_radius = 0.03
			c.bottom_radius = 0.04
			c.height = 1.0
			c.radial_segments = 6
			mi.mesh = c
			mi.position.y = 0.5
			mi.material_override = _mat(Color("7a5232"))
		"#shell":
			var s := SphereMesh.new()
			s.radius = 0.5
			s.height = 0.55
			s.radial_segments = 10
			s.rings = 5
			mi.mesh = s
			mi.position.y = 0.2
			mi.material_override = _mat(Color(1.0, 0.86, 0.82), 0.4)
		"#coconut":
			var s := SphereMesh.new()
			s.radius = 0.5
			s.height = 1.0
			s.radial_segments = 10
			s.rings = 6
			mi.mesh = s
			mi.position.y = 0.5
			mi.material_override = _mat(Color("6b4a2c"))
		"#lamp":
			var s := SphereMesh.new()
			s.radius = 0.5
			s.height = 1.0
			mi.mesh = s
			var lm := _mat(Color(1.0, 0.95, 0.7))
			lm.emission_enabled = true
			lm.emission = Color(1.0, 0.9, 0.55)
			lm.emission_energy_multiplier = 2.5
			mi.material_override = lm
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.9, 0.6)
			l.omni_range = 14.0
			l.light_energy = 0.0
			n.add_child(l)
			_lamps.append(l)
		"#blades":
			n.remove_child(mi)
			mi.queue_free()
			var hub := Node3D.new()
			n.add_child(hub)
			for i in 4:
				var b := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.16, 0.5, 0.02)
				b.mesh = bm
				b.material_override = _mat(Color("ece4cf"))
				b.position = Vector3(0, 0.27, 0).rotated(Vector3(0, 0, 1), i * PI / 2.0)
				b.rotation.z = i * PI / 2.0
				hub.add_child(b)
			_blades.append(hub)
		"#wing":
			var bm := BoxMesh.new()
			bm.size = Vector3(1.0, 0.02, 0.3)
			mi.mesh = bm
			mi.position.y = 0.01
			mi.rotation.x = deg_to_rad(-8.0)
			mi.material_override = _mat(Color("ece4cf"))
		"#hull":
			var cp := CapsuleMesh.new()
			cp.radius = 0.16
			cp.height = 1.0
			mi.mesh = cp
			mi.rotation.z = PI / 2.0
			mi.position.y = 0.16
			mi.material_override = _mat(Color(0.35, 0.4, 0.42), 0.5)
		"#slingshot":      # GP09: a forked post with a rubber band (2026-12-16)
			n.remove_child(mi)
			mi.queue_free()
			var wood := _mat(Color("7a5232"))
			_cyl(n, wood, 0.06, 1.1, Vector3(0, 0.55, 0), 0.0)
			_cyl(n, wood, 0.045, 0.8, Vector3(-0.17, 1.42, 0), 25.0)
			_cyl(n, wood, 0.045, 0.8, Vector3(0.17, 1.42, 0), -25.0)
			var band := MeshInstance3D.new()
			var bb := BoxMesh.new()
			bb.size = Vector3(0.7, 0.04, 0.04)
			band.mesh = bb
			band.position = Vector3(0, 1.72, 0.06)
			band.material_override = _mat(Color(0.18, 0.14, 0.12), 0.6)
			n.add_child(band)
			var cup := MeshInstance3D.new()
			var cb := BoxMesh.new()
			cb.size = Vector3(0.16, 0.1, 0.18)
			cup.mesh = cb
			cup.position = Vector3(0, 1.72, 0.18)
			cup.material_override = _mat(Color(0.45, 0.32, 0.2))
			n.add_child(cup)
		"#bell":           # GP10: a small brass bell
			var c := CylinderMesh.new()
			c.top_radius = 0.18
			c.bottom_radius = 0.42
			c.height = 0.6
			mi.mesh = c
			mi.position.y = 0.3
			mi.material_override = _mat(Color(0.85, 0.66, 0.25), 0.35)
		"#cabinet":        # GP11: a wooden arcade cabinet with a glowing sea-glass screen
			n.remove_child(mi)
			mi.queue_free()
			var body := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.8, 1.8, 0.6)
			body.mesh = b
			body.position.y = 0.9
			body.material_override = _mat(Color("5a3a22"))
			n.add_child(body)
			var scr := MeshInstance3D.new()
			var sb := BoxMesh.new()
			sb.size = Vector3(0.62, 0.46, 0.03)
			scr.mesh = sb
			scr.position = Vector3(0, 1.3, 0.3)
			scr.rotation.x = deg_to_rad(-12.0)
			var sm := _mat(Color(0.3, 0.9, 0.85), 0.3)
			sm.emission_enabled = true
			sm.emission = Color(0.25, 0.95, 0.8)
			sm.emission_energy_multiplier = 1.6
			scr.material_override = sm
			n.add_child(scr)
			var top := MeshInstance3D.new()
			var tb := BoxMesh.new()
			tb.size = Vector3(0.8, 0.18, 0.1)
			top.mesh = tb
			top.position = Vector3(0, 1.72, 0.3)
			var tm := _mat(Color(1.0, 0.55, 0.3), 0.4)
			tm.emission_enabled = true
			tm.emission = Color(1.0, 0.5, 0.25)
			tm.emission_energy_multiplier = 1.2
			top.material_override = tm
			n.add_child(top)
			var desk := MeshInstance3D.new()
			var db := BoxMesh.new()
			db.size = Vector3(0.8, 0.08, 0.3)
			desk.mesh = db
			desk.position = Vector3(0, 0.95, 0.42)
			desk.rotation.x = deg_to_rad(12.0)
			desk.material_override = _mat(Color("3a2616"))
			n.add_child(desk)
			for k in 3:
				var btn := MeshInstance3D.new()
				var bs := SphereMesh.new()
				bs.radius = 0.035
				bs.height = 0.05
				btn.mesh = bs
				btn.position = Vector3(-0.2 + 0.2 * k, 1.0, 0.45)
				btn.material_override = _mat([Color(0.9, 0.2, 0.15), Color(0.95, 0.85, 0.2), Color(0.2, 0.5, 0.95)][k], 0.4)
				n.add_child(btn)
			var gl := OmniLight3D.new()
			gl.light_color = Color(0.4, 1.0, 0.85)
			gl.omni_range = 4.0
			gl.position = Vector3(0, 1.3, 0.8)
			gl.light_energy = 0.0
			n.add_child(gl)
			_lamps.append(gl)
		"#sheet":          # GP12: a sailcloth screen between two posts
			n.remove_child(mi)
			mi.queue_free()
			var wood := _mat(Color("7a5232"))
			_cyl(n, wood, 0.05, 2.2, Vector3(-1.15, 1.1, 0), 0.0)
			_cyl(n, wood, 0.05, 2.2, Vector3(1.15, 1.1, 0), 0.0)
			var sh := MeshInstance3D.new()
			var shb := BoxMesh.new()
			shb.size = Vector3(2.2, 1.3, 0.02)
			sh.mesh = shb
			sh.position = Vector3(0, 1.4, 0)
			var cm := _mat(Color("f1ead6"))
			cm.emission_enabled = true
			cm.emission = Color(1.0, 0.85, 0.6)
			cm.emission_energy_multiplier = 0.15
			sh.material_override = cm
			n.add_child(sh)
		"#candle":         # a wax candle with a flame that lights at night
			n.remove_child(mi)
			mi.queue_free()
			_cyl(n, _mat(Color(0.95, 0.9, 0.78), 0.5), 0.07, 0.3, Vector3(0, 0.15, 0), 0.0)
			var fl := MeshInstance3D.new()
			var fs := SphereMesh.new()
			fs.radius = 0.04
			fs.height = 0.11
			fl.mesh = fs
			fl.position.y = 0.35
			var fm := _mat(Color(1.0, 0.8, 0.4))
			fm.emission_enabled = true
			fm.emission = Color(1.0, 0.7, 0.3)
			fm.emission_energy_multiplier = 3.0
			fl.material_override = fm
			n.add_child(fl)
			var cl := OmniLight3D.new()
			cl.light_color = Color(1.0, 0.75, 0.45)
			cl.omni_range = 3.5
			cl.position.y = 0.45
			cl.light_energy = 0.0
			n.add_child(cl)
			_lamps.append(cl)
		"#cloth":
			# a sail washed up on the sand: a rippled sheet
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var seg := 10
			for j in seg:
				for i in seg:
					for q in [[0, 0], [1, 0], [0, 1], [1, 0], [1, 1], [0, 1]]:
						var u := float(i + q[0]) / seg
						var v := float(j + q[1]) / seg
						var y := 0.03 + 0.03 * sin(u * 9.0) * cos(v * 7.0) + 0.02 * sin((u + v) * 13.0)
						st.set_uv(Vector2(u, v))
						st.add_vertex(Vector3(u - 0.5, y, (v - 0.5) * 0.7))
			st.generate_normals()
			mi.mesh = st.commit()
			var cm := _mat(Color("ece4cf"))
			cm.cull_mode = BaseMaterial3D.CULL_DISABLED
			mi.material_override = cm
		_:
			var bm := BoxMesh.new()
			bm.size = Vector3(0.6, 0.6, 0.6)
			mi.mesh = bm
			mi.position.y = 0.3
			mi.material_override = _mat(Color(0.8, 0.3, 0.8))
	return n

## A cylinder of `h` metres centred at `at`, leaning `lean` degrees sideways (round the z axis).
func _cyl(parent: Node3D, m: Material, r: float, h: float, at: Vector3, lean: float) -> void:
	var c := CylinderMesh.new()
	c.top_radius = r * 0.85
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 6
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.position = at
	mi.rotation.z = deg_to_rad(lean)
	mi.material_override = m
	parent.add_child(mi)

## One part of a thing: see beached2_models.gd.
func _part(spec: Array) -> Node3D:
	var p := _fit(_model(str(spec[0])), float(spec[5]))
	p.position = Vector3(float(spec[1]), float(spec[2]), float(spec[3]))
	p.rotation.y = deg_to_rad(float(spec[4]))
	if spec.size() > 6 and float(spec[6]) != 0.0:
		p.rotation.x = deg_to_rad(float(spec[6]))
	if spec.size() > 7:
		_tint(p, Color(str(spec[7])))
	return p

## A thing made of parts, standing at island spot `pos`.
func _group(specs: Array, pos: Vector2) -> Node3D:
	var g := Node3D.new()
	g.position = to3(pos)
	if g.position.y < 0.0:
		g.position.y = maxf(g.position.y, -0.35)      # things in the shallows stand in the water, not under it
	for s in specs:
		g.add_child(_part(s))
	if specs.is_empty():
		g.add_child(_fit(_shape("#missing"), 0.6))
	root.add_child(g)
	return g

## A cloth hung between palms A and B.
func _make_hammock() -> Node3D:
	var a := to3(D.PALMS.A.pos, 1.55) + Vector3(0.25, 0, 0.1)
	var b := to3(D.PALMS.B.pos, 1.55) + Vector3(-0.25, 0, 0.1)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 14
	var pts: Array = []
	for i in seg + 1:
		var f := float(i) / seg
		var c := a.lerp(b, f)
		var sag := 0.75 * (1.0 - pow(2.0 * f - 1.0, 2.0))
		var half := 0.5 * sin(PI * clampf((f - 0.12) / 0.76, 0.0, 1.0))
		pts.append([c - Vector3(0, sag, 0), half])
	for i in seg:
		var p0: Vector3 = pts[i][0]
		var p1: Vector3 = pts[i + 1][0]
		var h0: float = pts[i][1]
		var h1: float = pts[i + 1][1]
		var q := [p0 + Vector3(0, h0 * 0.35, -h0), p0 + Vector3(0, h0 * 0.35, h0), p1 + Vector3(0, h1 * 0.35, -h1), p1 + Vector3(0, h1 * 0.35, h1)]
		for k in [0, 2, 1, 1, 2, 3]:
			st.add_vertex(q[k])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := _mat(Color("d8c9a0"))
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	var n := Node3D.new()
	n.add_child(mi)
	root.add_child(n)
	return n

## Where she lies in the hammock (island spot + metres above the ground).
func hammock_rest() -> Array:
	var mid: Vector2 = (D.PALMS.A.pos + D.PALMS.B.pos) / 2.0
	return [mid + Vector2(0, 6), 0.85]

# ================================================================ in step with the engine

## Matches what is on screen to the engine: debris, palms, structures, piles, the fire.
func sync() -> void:
	_shade_dirty = true      # looked at again within half a second (`_shade_tick`)
	for id in _debris:
		_debris[id].visible = engine.debris.get(id, false)
	for k in _washed:
		_washed[k].visible = engine.has_method("washed_in") and engine.washed_in(k)
	for id in _palms:
		var felled: bool = float(engine.palms[id].felled) > 0.0
		_palms[id].visible = not felled
		_stumps[id].visible = felled
	if cave:
		cave.sync()
	for id in D.CAMP:
		if id in Cave.BUILT:      # the cave draws its own
			continue
		var built: bool = engine.structures.has(id)
		if built and not _props.has(id):
			if id == "campfire":
				fire = Fire.new()
				fire.position = to3(D.CAMP[id].pos)
				root.add_child(fire)
				_make_matte(fire)
				_paint_kit(fire, true)
				_props[id] = fire
			elif id == "hammock":
				_hammock = _make_hammock()
				_props[id] = _hammock
			else:
				_props[id] = _group(M.STRUCT.get(id, []), D.CAMP[id].pos)
				if id == "garden_plot":
					_garden_state = ""
			if id in SOLID_BUILT:
				var r := 0.55 if id == "campfire" else clampf(_footprint(_props[id]), 0.25, 1.6)
				Solids.add(D.CAMP[id].pos, r * U)
		elif not built and _props.has(id):
			_props[id].queue_free()
			_props.erase(id)
			if id == "campfire":
				fire = null
	if _props.has("garden_plot"):      # sprouts while something grows, crops when it is ready
		var gs: String = engine.garden_state()
		if gs != _garden_state:
			_garden_state = gs
			if _garden_extra != null and is_instance_valid(_garden_extra):
				_garden_extra.queue_free()
			_garden_extra = null
			if M.GARDEN.has(gs):
				_garden_extra = Node3D.new()
				for s in M.GARDEN[gs]:
					_garden_extra.add_child(_part(s))
				_props.garden_plot.add_child(_garden_extra)
	for id in _piles:      # fewer pieces as the stock runs down
		var s: Dictionary = D.SPOTS[id]
		var stock := float(engine.spots.get(id, 0.0))
		var n: int = _piles[id].get_child_count()
		var shown := int(ceil(clampf(stock / float(s.max), 0.0, 1.0) * n)) if stock >= 1.0 else 0
		for i in n:
			_piles[id].get_child(i).visible = i < shown
	_shore.visible = not engine.shore.pile.is_empty()
	if castaway and castaway.look != engine.shown_look():
		castaway.set_look(engine.shown_look())

## Sleeping or napping in the hammock right now.
func in_hammock() -> bool:
	if engine.sleep.is_empty() or place != "":
		return false
	var bed := str(engine.sleep.get("bed", ""))
	return bed == "hammock" or (bed == "shade" and engine.structures.has("hammock"))

## Asleep on the frond bed right now.
func on_moss_bed() -> bool:
	return not engine.sleep.is_empty() and str(engine.sleep.get("bed", "")) == "moss_bed"

func on_frond_bed() -> bool:
	return not engine.sleep.is_empty() and str(engine.sleep.get("bed", "")) == "frond_bed"

## The sky and the light for this moment (the game works them out from the real clock):
## `sky` = the day's keyframe colours, `sun_arc` / `moon_arc` = x 0..1 across the sky, y = height (below 0 = down).
func set_sky(sky: Dictionary, sun_arc: Vector2, moon_arc: Vector2, moon_phase: float, stars: float, cloudiness: float,
		weather: String, south: bool, eclipse: float, skull: bool) -> void:
	cursed = skull
	for nd in _curse_nodes:
		nd.visible = skull
	var inten: float = float(sky.intensity)
	var sd := _arc_dir(sun_arc, false)
	var md := _arc_dir(moon_arc, true)
	var wet := weather in ["overcast", "rain", "storm", "fog", "drizzle"]
	var top: Color = sky.sky_top
	var hor: Color = sky.horizon
	if wet:
		var grey := (Color(0.34, 0.39, 0.45) if weather == "storm" else Color(0.5, 0.55, 0.6)) * lerpf(0.25, 1.0, inten)
		top = top.lerp(grey, 0.6)
		hor = hor.lerp(grey.lightened(0.15), 0.6)
	if eclipse > 0.0:
		top = top.lerp(Color(0.05, 0.06, 0.12), eclipse)
		hor = hor.lerp(Color(0.25, 0.2, 0.25), eclipse)
	var tint: Color = sky.light_tint
	_sky_mat.set_shader_parameter("top", top)
	_sky_mat.set_shader_parameter("horizon", hor)
	_sky_mat.set_shader_parameter("sun_dir", sd)
	_sky_mat.set_shader_parameter("sun_col", Color(1.0, 0.93, 0.78).lerp(tint, 0.5) * (0.0 if wet and weather != "drizzle" else 1.0))
	_sky_mat.set_shader_parameter("moon_dir", md)
	_sky_mat.set_shader_parameter("moon_phase", moon_phase)
	_sky_mat.set_shader_parameter("moon_flip", -1.0 if south else 1.0)
	_sky_mat.set_shader_parameter("stars", stars * (1.0 - cloudiness * 0.8))
	_sky_mat.set_shader_parameter("cloudiness", cloudiness)
	var cc := Color(1, 1, 1).lerp(tint, 0.6) * lerpf(0.22, 1.0, inten)
	if wet:
		cc = cc.lerp(Color(0.45, 0.48, 0.52) * lerpf(0.3, 1.0, inten), 0.7)
	_sky_mat.set_shader_parameter("cloud_col", cc)
	_sky_mat.set_shader_parameter("curse", 1.0 if skull else 0.0)
	# the sun: warm key light with shadows, fading out as it sets
	var day := clampf(sun_arc.y * 3.0, 0.0, 1.0)
	sun.visible = day > 0.01
	if sun.visible:
		sun.look_at_from_position(_key_from(sd) * 50.0, Vector3.ZERO, Vector3.UP)
	_sun_from = _key_from(sd)
	_sun_now = 0.0 if wet else snappedf(day * (1.0 - eclipse), 0.25)
	if _cave_mat:
		_cave_mat.set_shader_parameter("light", lerpf(0.12, 1.0, inten))
	sun.light_color = Color(1.0, 0.96, 0.88).lerp(tint, 0.75)
	sun.light_energy = 1.0 * day * (0.45 if wet else 1.0) * (1.0 - eclipse * 0.9)
	sun.shadow_opacity = 0.75 if not wet else 0.4
	var lit := 1.0 - absf(moon_phase - 0.5) * 2.0
	var mup := clampf(moon_arc.y * 3.0, 0.0, 1.0)
	moon.visible = mup > 0.01 and day < 0.5
	if moon.visible:
		moon.look_at_from_position(_key_from(md) * 50.0, Vector3.ZERO, Vector3.UP)
	moon.light_energy = 0.38 * mup * (0.25 + 0.75 * lit) * (1.0 - day)
	if skull:
		moon.light_color = Color(1.0, 0.45, 0.4)
	else:
		moon.light_color = Color(0.62, 0.72, 1.0)
	# fill light from the sky: never black (the night stays playable)
	var amb := hor.lerp(top, 0.45).lerp(Color(1, 1, 1), 0.25)
	amb = amb * lerpf(0.0, 1.0, clampf(inten, 0.0, 1.0)) + Color(0.20, 0.25, 0.42) * (1.0 - clampf(inten, 0.0, 1.0))
	if skull:
		amb = Color(amb.r * 1.05, amb.g * 0.6, amb.b * 0.7)
	env.ambient_light_color = amb
	env.ambient_light_energy = lerpf(0.7, 0.5, day)
	env.fog_light_color = hor
	env.fog_density = {"fog": 0.03, "storm": 0.008, "rain": 0.006, "drizzle": 0.005, "overcast": 0.004}.get(weather, 0.0015)
	_sea_mat.set_shader_parameter("horizon_col", hor)
	_sea_mat.set_shader_parameter("top_col", top)
	_sea_mat.set_shader_parameter("sun_dir", sd)
	_sea_mat.set_shader_parameter("sun_col", Color(1.0, 0.93, 0.78).lerp(tint, 0.5))
	_sea_mat.set_shader_parameter("sun_on", 0.0 if wet else day)
	if _sand_mat:
		_sand_mat.set_shader_parameter("caustic", 0.0 if wet else day)
		_sand_mat.set_shader_parameter("rain", 1.0 if weather in ["rain", "storm", "drizzle"] else 0.0)
	var water_light := (tint * lerpf(0.3, 1.0, inten)).lerp(Color(0.6, 0.64, 0.7) * lerpf(0.3, 1.0, inten), 0.5 if wet else 0.0)
	if skull:
		water_light = Color(water_light.r * 0.9, water_light.g * 0.5, water_light.b * 0.6)
	_sea_mat.set_shader_parameter("tint", water_light)
	# the open sea far out: deep water in today's light, a little hazed by the horizon; the dome paints the same
	# colour (plus the haze at its distance) under its horizon line
	var deep: Color = _sea_mat.get_shader_parameter("deep") if _sea_mat.get_shader_parameter("deep") != null else Color(0.05, 0.36, 0.62)
	var far := Color(deep.r * water_light.r, deep.g * water_light.g, deep.b * water_light.b).lerp(hor, 0.22)
	var haze := env.fog_density * 0.5      # the open sea stays blue on a clear day; fog and storms still swallow it
	_sea_mat.set_shader_parameter("far_col", far)
	_sea_mat.set_shader_parameter("fog_col", hor)
	_sea_mat.set_shader_parameter("fog_d", haze)
	_sky_mat.set_shader_parameter("sea_col", far.lerp(hor, 1.0 - exp(-haze * 440.0)))
	if nature:
		nature.set_weather(weather, day)
	var raining := weather in ["rain", "storm", "drizzle"]
	_rain.emitting = raining
	_rain.amount = 420 if weather == "storm" else (260 if weather == "rain" else 90)
	for l in _lamps:
		if is_instance_valid(l):
			l.light_energy = 2.5 * (1.0 - day)
	cave.day = day * (1.0 - eclipse) * (0.6 if wet else 1.0)
	if place != "":      # in the rock there is no sun, no rain and no sky
		sun.visible = false
		moon.visible = false
		_rain.emitting = false
		cave.apply_air(env)

## Shows a room of the cave ("" = the island again) and puts her at `at`. The game calls it behind its fade.
func go(to: String, at: Vector2) -> void:
	if place == "" and to != "":
		_cam_out = [cam_yaw, cam_pitch, cam_dist]
	elif place != "" and to == "":
		cam_yaw = _cam_out[0]
		cam_pitch = _cam_out[1]
		cam_dist = _cam_out[2]
	if to != "" and to != place:
		cam_yaw = 0.0
		cam_pitch = 0.34
		cam_dist = 7.6
	place = to
	var out := to == ""
	cam.far = 500.0 if out else 60.0      # the rooms stand 300 m from the island: nothing of it gets drawn
	_dome.visible = out
	water.visible = out
	_rain.visible = out
	env.fog_enabled = out
	if nature:
		nature.rest(not out)
	cave.show_room(to)
	castaway.walking = false
	castaway.position = at
	castaway.face_to(at + Vector2(0, 60) if out else Cave.ROOMS[to].c)
	castaway._place()      # the body goes at once: the camera set off from where it stood (300 m away) and showed nothing for a second
	_cam_foc = Vector3.INF
	sync()

## A sky arc (x 0..1 from rise to set, y = height) as a direction in the sky the camera sees (over the far
## sea): up on the right, over the top, down on the left, so sunrise and sunset are on screen.
func _arc_dir(arc: Vector2, far_side: bool) -> Vector3:
	var a := PI * clampf(arc.x, -0.2, 1.2)
	var el := clampf(arc.y, -0.25, 1.0) * deg_to_rad(62.0)
	var side := -1.0 if far_side else 1.0      # the moon crosses the other way
	return Vector3(side * 0.52 * cos(a) * cos(el), sin(el), -0.86 * cos(el)).normalized()

## Where the light comes FROM for a body at sky direction `d`: the same side and height, but from the
## camera's side of the island, so faces and fronts are lit (a film's key light, not the real geometry).
static func _key_from(d: Vector3) -> Vector3:
	return Vector3(d.x * 1.6, maxf(d.y, 0.16), 0.55).normalized()

## Every frame: sea motion from the weather, palms in the wind, the camera, the glows.
func tick(night: float, sea_amp: float, wind: float) -> void:
	var dt := get_process_delta_time()
	_t += dt
	_wind = wind
	_watch_speed(dt)
	if _dome != null and cam != null:
		_dome.position = cam.position
		water.position.x = cam.position.x      # the sea goes with the camera: it never ends
		water.position.z = cam.position.z
	if _dolphin != null:      # one leap every 14 s, along a slow circle round the island
		var ph := fmod(_t, 14.0)
		var ang := _t * 0.035
		var arc := sin(clampf(ph / 1.6, 0.0, 1.0) * PI)
		_dolphin.position = Vector3(sin(ang) * 20.0 + ph * 2.2 - 3.0, -1.6 + arc * 2.6, 27.0 + cos(ang) * 4.0)
		_dolphin.rotation = Vector3(0, PI / 2.0, 0)
		_dolphin.rotation.z = deg_to_rad(lerpf(50.0, -50.0, clampf(ph / 1.6, 0.0, 1.0))) if ph < 1.6 else 0.0
	_sea_mat.set_shader_parameter("amp", sea_amp)
	_sea_mat.set_shader_parameter("night", night)
	var tide: float = (engine.tide_level() - 0.5) * 0.3 if engine.has_method("tide_level") else 0.0
	water.position.y = tide
	_sea_mat.set_shader_parameter("level", tide)
	if _sand_mat:
		_sand_mat.set_shader_parameter("level", tide)
	land.rock_material().set_shader_parameter("level", tide)
	flora.set_wind(wind)
	if place == "":
		_shade_tick(dt)
	cave.tick(dt)
	var k := 0
	for id in _palms:
		k += 1
		_palms[id].rotation.z = sin(_t * 1.1 + k * 0.9) * (0.008 + wind * 0.03)
		_palms[id].rotation.x = sin(_t * 0.8 + k * 1.7) * (0.006 + wind * 0.02)
	for h in _blades:
		if is_instance_valid(h):
			h.rotation.z += dt * (0.6 + wind * 4.0)
	if fire:
		fire.state = engine.fire_state()
		fire.level = engine.fire_level()
		fire.night = night
		fire.wind = wind
	_follow(dt)
	_update_glows()
	if nature and place == "":
		nature.tick(dt)
		var fl: float = nature.flash()
		if fl > 0.0:      # lightning lights the whole island for a moment
			env.ambient_light_energy = lerpf(env.ambient_light_energy, 2.2, fl)

# ================================================================ the shade on the sand (2026-12-30)

## What the shade painter needs to know about a palm: where its crown hangs from its foot, which star it throws.
func _palm_shade(kind: int, h: float, turn: float, at: Vector2) -> Dictionary:
	var top: Vector3 = flora.palm_heart(kind, h).rotated(Vector3.UP, turn)
	return {"p": at / U, "r": 0.28, "h": h - 0.9, "kind": kind % Flora.PALM_KINDS, "top": Vector2(top.x, top.z), "turn": turn}

## [radius, height] of a placed thing (measured once).
func _foot_of(n: Node3D) -> Array:
	if not _foot.has(n):
		var acc := [null]
		_aabb_of(n, n.transform.affine_inverse(), acc)
		var b: AABB = acc[0] if acc[0] != null else AABB(Vector3.ZERO, Vector3.ONE * 0.4)
		_foot[n] = [clampf((b.size.x + b.size.z) / 4.0 * 0.8, 0.12, 1.4), b.end.y]
	return _foot[n]

## Paints the shade again when the sun has moved on, its strength changed, or something was built or taken away.
func _shade_tick(dt: float) -> void:
	if castaway:      # her own shadow goes with her
		var at: Vector3 = castaway.spot3()
		var here := Vector2(at.x, at.z)
		var on: bool = castaway.visible_on_land()
		var ln := _ground_way() * (1.45 if on and not castaway.lying() else 0.25)
		_sand_mat.set_shader_parameter("feet", Vector4(here.x, here.y, ln.x, ln.y) if on else Vector4(999.0, 999.0, 0.1, 0.0))
		_sand_mat.set_shader_parameter("feet_on", _sun_now if quality == 2 else 0.0)
	_shade_wait -= dt
	if _shade_wait > 0.0:
		return
	_shade_wait = 0.5
	var strength := _sun_now if quality == 2 else 0.0
	var way := _ground_way()
	if not _shade_dirty and strength == _shade_sun and (strength == 0.0 or way.distance_to(_shade_way) < 0.06):
		return
	_shade_dirty = false
	_shade_sun = strength
	_shade_way = way
	var things := _standing.duplicate()
	for id in _palms:
		if _palms[id].visible:
			things.append(_palms[id].get_meta("palm"))
		else:
			things.append({"p": D.PALMS[id].pos / U, "r": 0.3, "h": 0.4})
	for lot in [_debris, _props, _piles]:
		for id in lot:
			var n: Node3D = lot[id]
			if n.visible and n != _hammock and not id in ["fish_trap", "raft_section", "submarine", "seaweed"]:
				var f := _foot_of(n)
				things.append({"p": Vector2(n.position.x, n.position.z), "r": f[0], "h": f[1]})
	if _shore.visible:
		things.append({"p": Vector2(_shore.position.x, _shore.position.z), "r": 0.6, "h": 0.4})
	shade.paint(things, way, strength)

## Where shadows fall: metres on the ground per metre of height.
func _ground_way() -> Vector2:
	return (Vector2(-_sun_from.x, -_sun_from.z) / maxf(_sun_from.y, 0.1)).limit_length(1.9)

func _follow(dt: float) -> void:
	if cam_free:
		return
	if castaway == null or cam == null:
		return
	var foc: Vector3 = castaway.spot3()
	foc.y = maxf(foc.y, 0.0)
	_cam_foc = foc if _cam_foc == Vector3.INF else _cam_foc.lerp(foc, clampf(dt * 4.0, 0.0, 1.0))
	var at := _cam_foc + cam_offset()
	at.y = maxf(at.y, maxf(ground_h(Vector2(at.x, at.z) * U) if place == "" else 0.0, 0.0) + 0.6)      # never under the sand or the sea
	cam.position = at
	cam.look_at(_cam_foc + Vector3(0, 1.3, 0))
	var fwd := -cam.global_transform.basis.z
	_rain.position = cam.position + Vector3(fwd.x, 0, fwd.z).normalized() * 11.0 + Vector3(0, 3.0, 0)

## Where the camera sits from the spot it watches.
func cam_offset() -> Vector3:
	var flat := cos(cam_pitch) * cam_dist
	return Vector3(sin(cam_yaw) * flat, sin(cam_pitch) * cam_dist, cos(cam_yaw) * flat)

func turn_camera(d_yaw: float, d_pitch: float, d_dist := 0.0) -> void:
	cam_yaw = wrapf(cam_yaw + d_yaw, -PI, PI)
	cam_pitch = clampf(cam_pitch + d_pitch, CAM_PITCH_MIN, CAM_PITCH_MAX)
	cam_dist = clampf(cam_dist + d_dist, CAM_DIST_MIN, CAM_DIST_MAX if place == "" else 10.0)

## A stick direction (x right, y down on the screen) as an island direction, for the way the camera faces.
func stick_to_island(v: Vector2) -> Vector2:
	return Vector2(cos(cam_yaw) * v.x + sin(cam_yaw) * v.y, -sin(cam_yaw) * v.x + cos(cam_yaw) * v.y)

func set_wave_color(_c: Color) -> void:
	pass      # the sea takes its light from set_sky()

# ================================================================ tapping

func _targets() -> Array:
	if place != "":
		return cave.targets()
	var out: Array = []
	for id in _debris:
		if _debris[id].visible:
			out.append({"id": "debris:" + str(id), "node": _debris[id], "pos": D.DEBRIS[id].pos})
	for id in D.SPOTS:
		out.append({"id": "spot:" + str(id), "node": _piles.get(id), "pos": D.SPOTS[id].pos})
	for id in D.PALMS:
		out.append({"id": "palm:" + str(id), "node": _palms[id] if _palms[id].visible else _stumps[id], "pos": D.PALMS[id].pos})
	for id in _props:
		out.append({"id": "structure:" + str(id), "node": _props[id], "pos": D.CAMP[id].pos})
	if _shore and _shore.visible:
		out.append({"id": "shore", "node": _shore, "pos": D.SHORE.pos})
	for id in _looks:
		if _looks[id].visible:
			out.append({"id": "look:" + str(id), "node": _looks[id], "pos": D.LOOKS[id].pos})
	return out

## Everything the castaway can use: [{"probe": island spot, "id": text, "rect": a small box round it}].
func interactables() -> Array:
	var out: Array = []
	for t in _targets():
		var p: Vector2 = t.pos
		out.append({"probe": p, "id": t.id, "rect": Rect2(p - Vector2(40, 40), Vector2(80, 80))})
	if place != "":
		return out
	out.append({"probe": D.SHALLOWS.pos, "id": "shallows", "rect": Rect2(D.SHALLOWS.pos - Vector2(120, 40), Vector2(240, 80))})
	out.append({"probe": D.CAVE.pos, "id": "cave", "rect": Rect2(D.CAVE.pos - Vector2(80, 80), Vector2(160, 160))})
	return out

static func _hit_of(id: String) -> Dictionary:
	if ":" in id:
		return {"type": id.get_slice(":", 0), "id": id.get_slice(":", 1)}
	return {"type": id}

func _box(n: Node3D) -> AABB:
	var acc := [null]
	# _aabb_of(n, Transform3D.IDENTITY, acc)
	_aabb_of(n, n.get_parent_node_3d().global_transform if n.get_parent_node_3d() else Transform3D.IDENTITY, acc)      # includes n's own transform (its parent is `root` at the origin)
	return acc[0] if acc[0] != null else AABB(n.position - Vector3(0.4, 0, 0.4), Vector3(0.8, 0.8, 0.8))

## What is under a screen point: {"type": ..., "id": ...}; type "" = open ground.
func hit_screen(sp: Vector2) -> Dictionary:
	var o := cam.project_ray_origin(sp)
	var dir := cam.project_ray_normal(sp)
	var best := {"type": ""}
	var bt := 1.0e9
	if castaway:
		var c3: Vector3 = castaway.spot3()
		var hitc = AABB(c3 + Vector3(-0.4, 0, -0.4), Vector3(0.8, 1.9, 0.8)).intersects_ray(o, dir)
		if hitc != null:
			bt = o.distance_to(hitc)
			best = {"type": "johnny"}
	for t in _targets():
		if t.node == null:
			continue
		var b := _box(t.node).grow(0.2)
		if str(t.id).begins_with("palm:"):      # the trunk and the crown, not the air round them
			b = AABB(b.position + Vector3(b.size.x * 0.25, 0, b.size.z * 0.25), Vector3(b.size.x * 0.5, b.size.y, b.size.z * 0.5))
		var h = b.intersects_ray(o, dir)
		if h != null and o.distance_to(h) < bt:
			bt = o.distance_to(h)
			best = _hit_of(str(t.id))
	if str(best.type) != "":
		return best
	if place != "":
		return hit(from_screen(sp))
	var cave = AABB(ROCK + Vector3(-ROCK_R, 0, -ROCK_R), Vector3(ROCK_R * 2.0, 6.0, ROCK_R * 2.0)).intersects_ray(o, dir)
	if cave != null:
		return {"type": "cave"}
	return hit(from_screen(sp))

## What is at an island spot (by nearness; the game's A button and the tests use this).
func hit(p: Vector2) -> Dictionary:
	if castaway and p.distance_to(castaway.position) < 30.0:
		return {"type": "johnny"}
	for t in _targets():
		if p.distance_to(t.pos) < (70.0 if str(t.id).begins_with("structure") else 55.0):
			return _hit_of(str(t.id))
	if place != "":
		return {"type": ""}
	if p.distance_to(D.CAVE.pos) < 140.0:
		return {"type": "cave"}
	var n := n_of(p)
	if n > 0.985 and n < 1.4 and p.y > 0.0 and absf(p.x) < 1300.0:
		return {"type": "shallows"}
	return {"type": ""}

# ================================================================ glows, arrows, puffs

func _rim_mat(c: Color, amount := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = RIM_SHADER
	m.shader = sh
	m.set_shader_parameter("col", c)
	m.set_shader_parameter("amount", amount)
	return m

## Quest objectives: a golden rim on the model and a bobbing arrow over it. `ids` = interactable ids
## (plus "johnny" / "shallows"); `rects` is unused here (Beached's 2D boxes).
func set_marks(_rects: Array, ids: Array = []) -> void:
	mark_ids = ids

## What a button press would hit right now: a pale rim (empty = none).
func set_focus(_r: Rect2, id: String = "") -> void:
	focus_id = id

func _node_of(id: String) -> Node3D:
	if id == "johnny":
		return castaway
	if id == "cave":
		return _mouth if place == "" else null
	for t in _targets():
		if str(t.id) == id:
			return t.node
	return null

static func _set_overlay(n: Node, m: Material) -> void:
	if n is GeometryInstance3D:
		n.material_overlay = m
	for c in n.get_children():
		_set_overlay(c, m)

func _update_glows() -> void:
	for id in _looks:
		_looks[id].visible = ("look:" + str(id)) in mark_ids
		if _looks[id].visible:
			_looks[id].rotation.y = _t * 0.8
	var want := {}
	for id in mark_ids:
		var n := _node_of(str(id))
		if n and n.visible:
			want[n] = _rim_mark
	if focus_id != "" and not (focus_id in mark_ids):
		var n := _node_of(focus_id)
		if n and n.visible:
			want[n] = _rim_focus
	for n in _rimmed.keys():
		if not is_instance_valid(n):
			_rimmed.erase(n)
		elif not want.has(n) or want[n] != _rimmed[n]:
			_set_overlay(n, null)
			_rimmed.erase(n)
	for n in want:
		if not _rimmed.has(n):
			_set_overlay(n, want[n])
			_rimmed[n] = want[n]
	# arrows
	var i := 0
	for id in mark_ids:
		if i >= _arrows.size():
			break
		var at := Vector3.ZERO
		var ok := true
		match str(id):
			"johnny":
				at = castaway.spot3() + Vector3(0, 2.4, 0)
			"shallows":
				at = to3(D.SHALLOWS.pos) * Vector3(1, 0, 1) + Vector3(0, 1.0, 0)
			"cave":
				at = to3(D.CAVE.pos, 3.2)
			_:
				var n := _node_of(str(id))
				if n and n.visible:
					var b := _box(n)
					at = Vector3(b.position.x + b.size.x / 2.0, minf(b.end.y, b.position.y + 3.2) + 0.6, b.position.z + b.size.z / 2.0)
				else:
					ok = false
		if ok:
			_arrows[i].visible = true
			_arrows[i].position = at + Vector3(0, 0.15 * sin(_t * 4.0), 0)
			_arrows[i].rotation.y = _t * 2.0
			var ring: Node3D = _goal_rings[i]
			ring.visible = not str(id).begins_with("look:")      # that one is a ring already
			ring.position = Vector3(at.x, 0.0, at.z)
			var wide := 1.2
			if str(id) == "shallows":
				ring.position.y = water.position.y + 0.12
				wide = 1.9
			else:
				ring.position = to3(Vector2(at.x, at.z) * U, 0.06)
				var nd := _node_of(str(id))
				if nd and nd != castaway and not str(id).begins_with("palm:"):
					wide = clampf(float(_foot_of(nd)[0]) * 1.9, 1.0, 3.2)
				elif str(id) == "cave":
					ring.visible = false
			ring.scale = Vector3.ONE * wide * (1.0 + 0.06 * sin(_t * 4.0))
			i += 1
	while i < _arrows.size():
		_arrows[i].visible = false
		_goal_rings[i].visible = false
		i += 1

## Where the goal arrows are right now (the game points to them when they are off the screen).
func mark_points() -> Array:
	var out: Array = []
	for a in _arrows:
		if a.visible:
			out.append(a.position)
	return out

## A one-shot puff at island spot `p`: "dust" (gather / salvage), "spark" (made / built), "chips" (crate).
func burst(p: Vector2, kind: String) -> void:
	var c := CPUParticles3D.new()
	c.position = to3(p, 0.5)
	c.one_shot = true
	c.explosiveness = 0.95
	c.direction = Vector3.UP
	c.spread = 60.0
	c.lifetime = 0.8
	var col := Color(0.9, 0.78, 0.55, 0.8)
	var size := 0.14
	match kind:
		"spark":
			c.amount = 18
			c.initial_velocity_min = 1.2
			c.initial_velocity_max = 2.8
			c.gravity = Vector3(0, -1.5, 0)
			col = Color(1.0, 0.86, 0.4)
			size = 0.07
			c.position.y += 0.6
		"chips":
			c.amount = 14
			c.initial_velocity_min = 1.5
			c.initial_velocity_max = 3.5
			c.gravity = Vector3(0, -6.0, 0)
			col = Color(0.58, 0.4, 0.22)
			size = 0.09
		_:
			c.amount = 12
			c.initial_velocity_min = 0.5
			c.initial_velocity_max = 1.4
			c.gravity = Vector3(0, -0.8, 0)
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	if kind == "spark":
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	q.material = m
	if not kind in ["spark", "chips"]:      # dust: soft puffs, not little squares
		q.size *= 2.2
		q.material = Fire.puff_material()
	c.mesh = q
	c.color = col
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1))
	ramp.set_color(1, Color(1, 1, 1, 0))
	c.color_ramp = ramp
	root.add_child(c)
	c.emitting = true
	var tm := Timer.new()
	tm.one_shot = true
	tm.wait_time = 1.8
	c.add_child(tm)
	tm.timeout.connect(c.queue_free)
	tm.start()
