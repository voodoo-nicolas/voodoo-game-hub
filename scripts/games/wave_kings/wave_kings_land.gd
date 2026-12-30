extends RefCounted

## Wave Kings: the country a course runs through. From the course alone it makes
##  - the bed and the banks: a height grid, deep in the fairway, shallow beside it, then the shore of that country: beaches
##    and islands, canyon walls, swamp, ice cliffs, or a town on a quay;
##  - what the water needs to know at every dot of the same grid (wave_kings_sea.gd makes pictures of it): its level, swell,
##    white water and current;
##  - quay walls along canals and docks, and a red-and-white boom where a course runs through open water: one always sees
##    what ends it.
## height(x, z) and away(x, z) (metres beyond the edge of the course) are what the scenery stands on.

const Tracks = preload("res://scripts/games/wave_kings/wave_kings_tracks.gd")
const Fx = preload("res://scripts/games/wave_kings/wave_kings_fx.gd")
const SURE := 54.0            # up to here from the middle of the course the distance is known exactly
const QUAY := 1.35            # metres a quay stands over the water

## theme -> open = water all round, with islands (else a channel between banks); isle = how much land stands in it (-1..1);
## tall = how high the islands or the banks rise; steep = metres up per metre at the waterline; hills, rough, peaks = the
## country behind; deep = the bed of the fairway; rim = a lake: land all round beyond this many metres.
const LAY := {
	"lake": {"open": true, "isle": 0.02, "tall": 9.0, "steep": 0.22, "hills": 9.0, "rough": 0.011, "peaks": 60.0, "deep": 7.0, "rim": 62.0},
	"lagoon": {"open": true, "isle": -0.04, "tall": 5.0, "steep": 0.10, "hills": 3.0, "rough": 0.012, "peaks": 0.0, "deep": 5.0, "rim": 0.0},
	"canal": {"open": false, "isle": 0.0, "tall": 0.0, "steep": 1.0, "hills": 0.4, "rough": 0.01, "peaks": 0.0, "deep": 4.0, "rim": 0.0},
	"canyon": {"open": false, "isle": 0.0, "tall": 26.0, "steep": 0.8, "hills": 7.0, "rough": 0.013, "peaks": 22.0, "deep": 5.0, "rim": 0.0},
	"bayou": {"open": false, "isle": 0.0, "tall": 0.9, "steep": 0.18, "hills": 1.5, "rough": 0.02, "peaks": 0.0, "deep": 2.4, "rim": 0.0},
	"fjord": {"open": false, "isle": 0.0, "tall": 11.0, "steep": 0.6, "hills": 12.0, "rough": 0.012, "peaks": 105.0, "deep": 14.0, "rim": 0.0},
	"ocean": {"open": true, "isle": -0.26, "tall": 15.0, "steep": 0.8, "hills": 5.0, "rough": 0.012, "peaks": 0.0, "deep": 20.0, "rim": 0.0},
	"neon": {"open": false, "isle": 0.0, "tall": 0.0, "steep": 1.0, "hills": 0.0, "rough": 0.01, "peaks": 0.0, "deep": 6.0, "rim": 0.0},
}

## theme -> what stands on the far slopes, and how thickly
const WOODS := {"lake": [Color("234f30"), 0.95], "bayou": [Color("35552c"), 0.9], "fjord": [Color("3d5f5a"), 0.6]}

const COMMON := """
uniform vec3 g1 : source_color;
uniform vec3 g2 : source_color;
uniform vec3 rock1 : source_color;
uniform vec3 rock2 : source_color;
uniform vec3 dirt : source_color;
uniform vec3 snow : source_color;
uniform float snow_from = 9999.0;
uniform float bands = 0.0;
uniform int kind = 0;            // what grows: 1 sand, 2 grass, 3 snow, 0 bare
uniform float glow = 0.0;        // cracks of fire in the ground
uniform float groom = 0.0;       // an arena floor: raked and watered
uniform vec3 beach : source_color = vec3(0.8, 0.7, 0.5);
uniform float pebbly = 1.0;      // the shore: 1 shingle, 0 sand
uniform float litter = 0.0;      // fallen leaves between the grass (jungle)
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stones : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 wood : source_color = vec3(0.1, 0.25, 0.14);      // the far slopes, where trees stand on them
uniform float wooded = 0.0;      // how thickly (0 = none grow here)
uniform float wood_top = 9999.0; // and up to what height
uniform float clouds = 0.0;      // how dark the shadows are that the clouds draw over the land
varying vec3 at;
varying vec3 up;
varying float shade;
varying float forest_k;
uniform vec3 fog_col : source_color = vec3(0.8);
uniform vec3 fog_far : source_color = vec3(0.6, 0.7, 0.85);
uniform float fog_d = 0.0;

// The ground draws its own haze: the same as everything else close by, but it never swallows the far slopes whole
// (the plain fog turned every mountain into one flat patch of its own colour), and it goes bluer with distance.
vec4 haze(float d) {
	float f = 1.0 - exp(-d * fog_d);
	float g = 0.56 * (1.0 - exp(-f / 0.56));
	return vec4(mix(fog_col, fog_far, smoothstep(0.15, 0.6, f) * 0.55), g);
}

float overcast(vec2 p) {         // asked per corner, not per dot: it costs next to nothing
	if (clouds <= 0.0) return 1.0;
	float c = textureLod(detail, p * 0.0021 + vec2(TIME * 0.0042, TIME * 0.0017), 3.0).g;
	return 1.0 - clouds * smoothstep(0.47, 0.60, c);
}

vec3 country(vec2 p, float y, vec3 nrm, float dirty, float px, out float fire) {
	vec3 big = texture(detail, p * 0.0093).rgb;
	vec3 mid = texture(detail, p.yx * 0.043).rgb;
	vec3 d = texture(detail, p * 0.17).rgb;
	vec3 s = texture(stones, p * 0.21).rgb;
	float slope = 1.0 - nrm.y;
	vec3 col = mix(g1, g2, smoothstep(0.28, 0.72, big.g * 0.6 + mid.g * 0.4));
	float near = 1.0 - smoothstep(0.02, 0.12, px);
	if (kind == 2) {
		col *= 0.62 + 0.72 * d.r;
		float blade = smoothstep(0.55, 0.9, texture(detail, vec2(p.x * 1.9 + p.y * 0.5, p.y * 0.42)).r);
		col *= 1.0 + near * (0.4 * blade - 0.1);
		if (litter > 0.0) {     // the floor of a forest: brown leaves lying in drifts, moss-dark hollows
			float fall = smoothstep(0.5, 0.7, mid.r * 0.55 + d.g * 0.45 + (big.b - 0.5) * 0.3);
			col = mix(col, dirt * (0.75 + 0.5 * s.g), litter * 0.55 * fall);
			col *= 1.0 - litter * 0.22 * smoothstep(0.4, 0.7, big.r);
		}
	} else if (kind == 1) {
		col *= 0.88 + 0.24 * d.b;
		col *= 1.0 + near * 0.1 * sin(p.x * 4.1 + p.y * 2.3 + 5.0 * mid.g + 2.0 * sin(p.y * 0.7));
		// the lines the wind draws over the dunes, read from further off than the ripples
		col *= 1.0 + 0.075 * (1.0 - smoothstep(0.12, 0.7, px)) * sin(p.x * 0.52 + p.y * 0.83 + 7.0 * big.g + 1.5 * sin(p.y * 0.11));
	} else if (kind == 3) {
		col *= 0.93 + 0.12 * d.b;
		// drifts the wind has combed, blue where they lie in their own lee, a glitter of crystals close by
		col *= 1.0 + 0.1 * (1.0 - smoothstep(0.15, 0.9, px)) * sin(p.x * 0.9 + p.y * 0.35 + 6.0 * mid.g + 1.6 * sin(p.y * 0.19));
		col = mix(col, col * vec3(0.72, 0.85, 1.0), 0.6 * smoothstep(0.38, 0.62, big.r * 0.5 + mid.r * 0.5));
		col += 0.4 * near * step(0.9, s.r) * step(0.55, texture(detail, p * 1.3 + 0.31).g);
	} else {
		col *= 0.66 + 0.62 * s.r;
		if (groom > 0.0) {      // raked in long lines, darker where the water cart went
			col *= 1.0 + groom * near * 0.1 * sin((p.x * 0.96 + p.y * 0.28) * 6.5 + 2.5 * mid.g);
			col *= 1.0 - groom * 0.34 * smoothstep(0.4, 0.62, big.r * 0.55 + mid.r * 0.45);
		}
	}
	// bare earth: beside the trail, and in worn patches
	float bare = clamp(dirty * 1.25 + (mid.g - 0.55) * 0.9 - (1.0 - s.b) * 0.3, 0.0, 1.0) * step(0.001, dirty + 0.0);
	col = mix(col, dirt * (0.7 + 0.55 * s.r), smoothstep(0.25, 0.7, bare));
	// rock where it is steep
	vec3 side = texture(stones, vec2((p.x + p.y) * 0.06, y * 0.09)).rgb;
#ifdef LIGHT
	vec3 side2 = mid;
#else
	vec3 side2 = texture(detail, vec2((p.x - p.y) * 0.021, y * 0.05)).rgb;
#endif
	// gullies: long streaks down the face, big enough to be read from a kilometre off
	float gully = smoothstep(0.36, 0.64, texture(stones, vec2((p.x + p.y) * 0.031 + big.g * 0.3, y * 0.0045 + (p.x - p.y) * 0.004)).r * 0.6 + texture(detail, vec2((p.x - p.y) * 0.013, y * 0.003)).g * 0.4);
	float rib = texture(detail, vec2((p.x - p.y) * 0.0043, (p.x + p.y) * 0.0043 + y * 0.011)).g;
	float off = smoothstep(0.05, 0.5, px);      // far off the fine grain is gone: the streaks carry the rock
	float table = step(0.9, bands);             // table land: sand lies up the foot of every wall
	float steep = smoothstep(0.2 + 0.1 * table, 0.33 + 0.13 * table, slope + (side2.g - 0.5) * 0.16 + (gully - 0.5) * 0.14 * off);
	vec3 rock = mix(rock2, rock1, clamp(0.5 + (side.r - 0.5) * 1.4 + (side2.g - 0.5) * 1.2, 0.0, 1.0));
	rock *= mix(1.0, 0.56 + 0.72 * gully + 0.4 * (rib - 0.5), 0.3 + 0.7 * off);
	rock *= 1.0 + bands * 0.17 * sin(y * 1.15 + side2.g * 3.0) + bands * 0.09 * sin(y * 3.7 + side2.r * 2.0);
	if (table > 0.5) {          // beds of stone lying level: a pale one every so often, a dark one under it
		float lay = y * 0.5 + side2.g * 1.8 + big.g * 2.4;
		rock *= 1.0 + 0.2 * sin(lay * 2.3 + 1.0) * sin(lay * 0.9);
		rock = mix(rock, mix(g2, rock1, 0.35), 0.5 * smoothstep(0.62, 0.85, sin(lay * 0.61 + 0.7)));
		rock *= 1.0 - 0.3 * smoothstep(0.7, 0.9, sin(lay * 0.61 - 0.5));
	}
	if (wooded > 0.0) {         // trees on the far slopes: dark, ragged at the top, thinning out as it steepens
		float stand = wooded * forest_k * smoothstep(0.30, 0.48, mid.g * 0.45 + big.r * 0.55 + 0.12 * gully) * (1.0 - smoothstep(0.5, 0.72, slope));
		stand *= 1.0 - smoothstep(-9.0, 5.0, y - wood_top + (big.g - 0.5) * 30.0 + (gully - 0.5) * 12.0);
		float tops = 0.66 + 0.62 * texture(detail, p * 0.061).r;
		col = mix(col, wood * tops, stand);
		steep *= 1.0 - 0.92 * stand;
	}
	col = mix(col, rock, steep);
	float white = smoothstep(-1.2, 1.6, y - snow_from + (big.g - 0.5) * 16.0 + (gully - 0.5) * 9.0) * (1.0 - smoothstep(0.3, 0.44, slope + (gully - 0.5) * 0.1));
	col = mix(col, snow * (0.94 + 0.1 * d.b), white);
	fire = 0.0;
	if (glow > 0.0) {
		float crack = abs(texture(detail, p * 0.021).g - 0.5);
		// a hot seam, a dull red glow either side of it, the rock scorched black around; it breathes
		float vein = smoothstep(0.5, 0.75, big.g) * (1.0 - dirty);
		col *= 1.0 - 0.5 * glow * vein * (1.0 - smoothstep(0.0, 0.11, crack));
		fire = glow * vein * ((1.0 - smoothstep(0.0, 0.014, crack)) + 0.3 * (1.0 - smoothstep(0.0, 0.055, crack))) * (0.8 + 0.2 * sin(TIME * 1.3 + p.x * 0.05 + p.y * 0.03));
	}
	return col;
}
"""

const LAND_SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
""" + COMMON + """
void vertex() { at = VERTEX; up = NORMAL; shade = overcast(at.xz); forest_k = 1.0 - COLOR.a; }
void fragment() {
	float fire;
	vec3 col = country(at.xz, at.y, normalize(up), COLOR.r, max(fwidth(at.x), fwidth(at.z)), fire);
	if (COLOR.b > 0.01) {       // the shore: shingle up the bank, dark and wet at the water
		vec3 pb = texture(stones, at.xz * 0.36).rgb;
		vec3 pb2 = texture(stones, at.zx * 0.93 + 0.37).rgb;
		float sh = COLOR.b + (pb.b - 0.5) * 0.34 + (pb2.r - 0.5) * 0.12;
		vec3 pale = mix(rock1, vec3(0.66, 0.64, 0.6), 0.55);
		vec3 shingle = mix(mix(rock2, pale, 0.35), pale, smoothstep(0.3, 0.6, pb.r)) * (0.72 + 0.8 * pb2.g);
		float bar = texture(detail, at.xz * 0.037).g;      // bars of gravel, sand between them, the old ground showing through
		shingle = mix(shingle, mix(dirt, pale, 0.45) * (0.9 + 0.25 * pb.g), smoothstep(0.42, 0.58, bar) * 0.75);
		vec3 sand = beach * (0.86 + 0.2 * pb2.b) * (1.0 + 0.05 * sin(at.x * 1.7 + at.z * 1.1 + 4.0 * bar));
		shingle = mix(sand, shingle, pebbly);
		col = mix(col, shingle, smoothstep(0.42, 0.68, sh + (bar - 0.5) * 0.3) * (kind == 3 ? 0.5 : 0.95));
		col *= 1.0 - 0.36 * smoothstep(0.84, 0.97, sh);
	}
	ALBEDO = col * (COLOR.g * shade);
	FOG = haze(length(VERTEX));
	EMISSION = vec3(2.4, 0.55, 0.06) * fire;
	ROUGHNESS = 1.0;
}
"""


const QUAY_SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert;
uniform sampler2D stones : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 stone : source_color;
uniform vec3 top : source_color;
uniform float modern = 0.0;        // concrete, not blocks
void fragment() {
	// UV = metres along, metres up the wall (then on over the pavement); COLOR.r = 1 on the wall
	vec2 q = UV;
	vec3 g = texture(stones, q * 0.31).rgb;
	vec3 d = texture(detail, q * 0.09).rgb;
	float wall = COLOR.r;
	vec2 size = mix(vec2(1.5, 1.5), mix(vec2(1.15, 0.46), vec2(4.0, 2.0), modern), wall);
	float row = floor(q.y / size.y);
	vec2 c = vec2(q.x / size.x + 0.5 * mod(row, 2.0) * wall, q.y / size.y);
	vec2 e = abs(fract(c) - 0.5);
	float soft = clamp(fwidth(c.x) + fwidth(c.y), 0.0, 1.0);
	float joint = max(smoothstep(0.5 - 0.035 / size.x - soft, 0.5, e.x), smoothstep(0.5 - 0.035 / size.y - soft, 0.5, e.y)) * (1.0 - smoothstep(0.3, 0.9, soft));
	float tone = fract(sin(dot(floor(c), vec2(12.9, 78.2))) * 43758.5);
	vec3 col = mix(top, stone, wall) * (0.72 + 0.4 * g.r + 0.2 * (tone - 0.5) * (1.0 - soft)) * (1.0 - 0.5 * joint) * (0.85 + 0.3 * d.g);
	float wet = wall * (1.0 - smoothstep(0.25, 0.75, q.y + (d.r - 0.5) * 0.5));
	col = mix(col, vec3(0.05, 0.09, 0.05) + col * 0.28, wet);       // weed and wet stone up to the tide line
	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.35, wet);
	SPECULAR = 0.3 * wet;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
"""

var w                              # the world
var tr: Dictionary
var lay: Dictionary
var cell := 6.0
var nx := 0
var nz := 0
var x0 := 0.0
var z0 := 0.0
var hs := PackedFloat32Array()     # the ground's height at each grid point (under water too)
var far := PackedFloat32Array()    # metres from the course (exact up to SURE, then rough), as if it were equally wide
var damp := PackedFloat32Array()   # the shore
var lv := PackedFloat32Array()     # the water's level there
var sw := PackedFloat32Array()     # its swell
var wh := PackedFloat32Array()     # how white
var fl := PackedVector2Array()     # its current
var sea := 0.0                     # nothing grows below this
var low := 0.0
var high := 0.0
var mid := Vector2.ZERO
var span := 0.0
var land_mat: ShaderMaterial

func build(world) -> void:
	w = world
	tr = w.track
	lay = LAY[tr.theme]
	cell = [7.0, 6.0, 5.0][w.quality]
	_materials()
	_heights()
	_terrain()
	if tr.walls:
		_quays()
	elif lay.open:
		pass                         # the boom needs the water's maps: the world calls boom() once they are made

func _materials() -> void:
	var p: Dictionary = w.pal
	land_mat = ShaderMaterial.new()
	var light := "#define LIGHT\n" if w.quality < 2 else ""
	land_mat.shader = Fx._shader(LAND_SHADER.replace("render_mode", light + "render_mode"))
	var m := land_mat
	for key in ["g1", "g2", "rock1", "rock2", "dirt", "snow", "beach"]:
		m.set_shader_parameter(key, p[key])
	m.set_shader_parameter("pebbly", 0.0 if tr.theme in ["lagoon", "canyon"] else 1.0)
	m.set_shader_parameter("snow_from", float(p.snow_from))
	m.set_shader_parameter("bands", float(p.bands))
	m.set_shader_parameter("kind", int(p.kind))
	m.set_shader_parameter("litter", {"bayou": 0.9, "lake": 0.5}.get(str(tr.theme), 0.0))
	m.set_shader_parameter("fog_col", p.fog)
	m.set_shader_parameter("fog_far", (p.fog as Color).lerp(p.sky, 0.6).lerp(p.hz, 0.25))
	m.set_shader_parameter("fog_d", float(p.fog_d))
	var woods: Array = WOODS.get(str(tr.theme), [])
	if not woods.is_empty():
		m.set_shader_parameter("wood", (woods[0] as Color).darkened(0.4 if w._voodoo() else 0.0))
		m.set_shader_parameter("wooded", float(woods[1]))
	m.set_shader_parameter("detail", Fx.art("ground"))
	m.set_shader_parameter("stones", Fx.art("trail"))

# ---------- the height of the land ----------

func _heights() -> void:
	var n: int = tr.n
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	low = INF
	high = -INF
	for i in n:
		var p: Vector3 = tr.pos[i]
		lo = lo.min(Vector2(p.x, p.z))
		hi = hi.max(Vector2(p.x, p.z))
		low = minf(low, p.y)
		high = maxf(high, p.y)
	mid = (lo + hi) / 2.0
	var margin := 130.0
	span = (hi - lo).length() / 2.0
	x0 = lo.x - margin
	z0 = lo.y - margin
	nx = int(ceil((hi.x - lo.x + margin * 2.0) / cell)) + 1
	nz = int(ceil((hi.y - lo.y + margin * 2.0) / cell)) + 1
	sea = low - 0.2
	# --- the nearest bit of course to each grid point
	var total := nx * nz
	var near := PackedInt32Array()
	near.resize(total)
	near.fill(-1)
	far.resize(total)
	far.fill(SURE * SURE)
	var rc := int(ceil(SURE / cell))
	for i in range(0, n, 4):
		var p: Vector3 = tr.pos[i]
		var px := p.x - x0
		var pz := p.z - z0
		var cx := int(px / cell)
		var cz := int(pz / cell)
		for gz in range(maxi(cz - rc, 0), mini(cz + rc + 1, nz)):
			var dz := gz * cell - pz
			var zz := dz * dz
			var row := gz * nx
			for gx in range(maxi(cx - rc, 0), mini(cx + rc + 1, nx)):
				var dx := gx * cell - px
				var dd := dx * dx + zz
				if dd < far[row + gx]:
					far[row + gx] = dd
					near[row + gx] = i
	# --- further off: the level of the course spread out over a coarse grid, and how far away it is
	var cs := cell * 4.0
	var mx := int(ceil(nx / 4.0)) + 2
	var mz := int(ceil(nz / 4.0)) + 2
	var wide := PackedFloat32Array()
	var gone := PackedFloat32Array()
	wide.resize(mx * mz)
	gone.resize(mx * mz)
	var anchors: Array[Vector3] = []
	for i in range(0, n, 22):
		var p: Vector3 = tr.pos[i]
		anchors.append(Vector3(p.x - x0, p.y, p.z - z0))
	for gz in mz:
		for gx in mx:
			var sum := 0.0
			var ws := 0.0
			var least := INF
			for q in anchors:
				var dx := gx * cs - q.x
				var dz := gz * cs - q.z
				var dd := dx * dx + dz * dz
				least = minf(least, dd)
				var k := 1.0 / ((dd + 200.0) * (dd + 200.0))
				sum += q.y * k
				ws += k
			wide[gz * mx + gx] = sum / ws
			gone[gz * mx + gx] = sqrt(least)
	var hills := FastNoiseLite.new()
	hills.seed = 40 + int(tr.index)
	hills.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	hills.frequency = float(lay.rough)
	hills.fractal_octaves = 4
	var crag := FastNoiseLite.new()
	crag.seed = 300 + int(tr.index)
	crag.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	crag.frequency = 0.0075
	crag.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	crag.fractal_octaves = 4
	for a in [hs, damp, lv, sw, wh]:
		a.resize(total)
	fl.resize(total)
	var open: bool = lay.open
	var walls: bool = tr.walls
	var deep := float(lay.deep)
	var tall := float(lay.tall)
	var steep := float(lay.steep)
	var peaks := float(lay.peaks)
	var roll := float(lay.hills)
	var rim := float(lay.rim)
	var limit: float = tr.limit
	var theme := str(tr.theme)
	var slack := cell * 0.35
	for gz in nz:
		var fz := gz / 4.0
		var cz := int(fz)
		var tz := fz - cz
		var z := z0 + gz * cell
		for gx in nx:
			var j := gz * nx + gx
			var fx := gx / 4.0
			var cx := int(fx)
			var tx := fx - cx
			var c := cz * mx + cx
			var gone_m := lerpf(lerpf(gone[c], gone[c + 1], tx), lerpf(gone[c + mx], gone[c + mx + 1], tx), tz)
			var x := x0 + gx * cell
			var i := near[j]
			var e := gone_m
			var li := limit
			var level := lerpf(lerpf(wide[c], wide[c + 1], tx), lerpf(wide[c + mx], wide[c + mx + 1], tx), tz)
			var amp: float = tr.sea
			var white := 0.0
			if i >= 0:
				e = sqrt(far[j])
				li = tr.lim[i]
				level = lerpf(tr.level[i], level, smoothstep(li + 4.0, li + 26.0, e)) if tr.way else 0.0
				amp = tr.amp[i]
				white = float(tr.white[i])
				fl[j] = (tr.dir[i] as Vector2) * float(tr.along[i]) * (1.0 - 0.55 * smoothstep(li * 0.4, li, e))
			elif not tr.way:
				level = 0.0
			var u := e - li                             # metres beyond the edge
			var v := hills.get_noise_2d(x, z)
			var h := 0.0
			if u < 0.0:                                 # the fairway: deep, shoaling at the sides
				var hw: float = tr.hw[i] if i >= 0 else limit - 2.6
				h = -lerpf(deep, 0.75 if not walls else 3.0, smoothstep(hw - 5.0, hw + 1.6, e)) + v * 0.6
			elif walls:
				h = -3.0 if u < slack + 0.8 else QUAY - 0.25 + maxf(v, 0.0) * roll * smoothstep(30.0, 90.0, u)
			elif open:
				var land_ := v + float(lay.isle) + 0.16 * sin(x * 0.017 + tr.index) * sin(z * 0.019)
				if rim > 0.0:                           # a lake ends somewhere
					land_ += 1.2 * smoothstep(rim * 0.55, rim * 1.5, u)
				land_ -= 0.35 * (1.0 - smoothstep(1.0, 16.0, u))
				h = -4.5 + clampf(land_ * 26.0, -deep, 4.5)
				if h > -0.6:                            # ashore: up the beach, then up the hill
					var in_ := land_ - 0.15
					h = minf(-0.6 + in_ * 120.0 * steep, tall * smoothstep(0.0, 0.45, in_) + 0.7 + in_ * 7.0)
				if u < 9.0:                             # the reef beside the course goes down into the open water
					h = lerpf(-0.75, h, smoothstep(0.0, 9.0, u))
				if rim > 0.0:
					var c2 := crag.get_noise_2d(x, z) * 0.5 + 0.5
					h += peaks * smoothstep(rim * 1.3, rim * 2.6, u) * (0.2 + 0.9 * c2 * c2)
			else:
				var up := maxf(u - slack, 0.0)
				var c2 := crag.get_noise_2d(x, z) * 0.5 + 0.5
				h = -0.75 + minf(up * steep * 1.6, 1.3 + up * steep * 0.5)
				match theme:
					"canyon":                           # two sheer steps with a ledge between them, broken by side valleys
						var q := up + v * 9.0 + 3.0 * sin(x * 0.045) * sin(z * 0.05)
						h += tall * (0.42 * smoothstep(3.0, 7.5, q) + 0.58 * smoothstep(13.0, 19.0, q)) + peaks * smoothstep(40.0, 110.0, u) * c2 * c2 + v * roll * smoothstep(16.0, 50.0, u)
					"fjord":
						h += tall * smoothstep(1.0, 14.0, up + v * 7.0) + peaks * smoothstep(12.0, 120.0, u) * (0.22 + 0.95 * c2 * c2) + v * roll * smoothstep(5.0, 40.0, u)
					"bayou":                            # hardly ashore at all: hummocks, and black pools between them
						h = minf(h, 0.35 + tall * smoothstep(-0.2, 0.5, v)) - 1.5 * smoothstep(0.08, 0.3, -v) * smoothstep(10.0, 26.0, u)
			hs[j] = level + h
			lv[j] = level
			if h > 1.0 and not open:                    # inside the land the water lies well below it
				lv[j] = level + minf(h - 1.5, 0.0)
			sw[j] = amp * (1.0 if u < 0.0 else lerpf(1.0, 0.45, smoothstep(0.0, 14.0, u)) if h < -1.5 else 0.5)
			wh[j] = white * (1.0 - 0.5 * smoothstep(0.0, 5.0, u))
			damp[j] = (1.0 - smoothstep(0.5, 1.9 if not open else 1.5, h)) if not walls else 0.0
			far[j] = u + limit
	for m in [land_mat]:                                # the tree line on the mountains around
		m.set_shader_parameter("wood_top", high + 8.0 + peaks * 0.45)
	if theme == "lake":
		land_mat.set_shader_parameter("snow_from", high + 58.0)

func height(x: float, z: float) -> float:
	return _read(hs, x, z)

func away(x: float, z: float) -> float:
	return _read(far, x, z)

func _read(a: PackedFloat32Array, x: float, z: float) -> float:
	var fx := clampf((x - x0) / cell, 0.0, nx - 1.001)
	var fz := clampf((z - z0) / cell, 0.0, nz - 1.001)
	var gx := int(fx)
	var gz := int(fz)
	var u := fx - gx
	var v := fz - gz
	var j := gz * nx + gx
	return lerpf(lerpf(a[j], a[j + 1], u), lerpf(a[j + nx], a[j + nx + 1], u), v)

## How steep it is there (0 = flat, 1 = 45 degrees).
func slope(x: float, z: float) -> float:
	return Vector2(height(x + 3.0, z) - height(x - 3.0, z), height(x, z + 3.0) - height(x, z - 3.0)).length() / 6.0

func inside(x: float, z: float, by: float = 6.0) -> bool:
	return x > x0 + by and z > z0 + by and x < x0 + (nx - 1) * cell - by and z < z0 + (nz - 1) * cell - by

## Which way the country's surface looks.
func facing(x: float, z: float) -> Vector3:
	return Vector3(height(x - cell, z) - height(x + cell, z), cell * 2.0, height(x, z - cell) - height(x, z + cell)).normalized()


# ---------- where the water ends ----------

## The stone edge of a canal or a dock: a wall out of the water, a coping, a strip of pavement.
func _quays() -> void:
	var m := ShaderMaterial.new()
	m.shader = Fx._shader(QUAY_SHADER)
	m.set_shader_parameter("stones", Fx.art("trail"))
	m.set_shader_parameter("detail", Fx.art("ground"))
	m.set_shader_parameter("stone", w.pal.rock1)
	m.set_shader_parameter("top", w.pal.dirt)
	m.set_shader_parameter("modern", 1.0 if tr.theme == "neon" else 0.0)
	# [metres beyond the edge, height over the water, colour.r, normal: 0 = towards the water, 1 = up]
	var prof := [[0.0, -2.0, 1.0, 0], [0.0, QUAY - 0.16, 1.0, 0], [-0.10, QUAY - 0.16, 0.0, 0], [-0.10, QUAY + 0.06, 0.0, 0], [-0.10, QUAY + 0.06, 0.0, 1], [0.7, QUAY + 0.06, 0.0, 1], [0.7, QUAY, 0.0, 1], [10.5, QUAY - 0.02, 0.0, 1]]
	var np := prof.size()
	_along_edges(3, func(_i, _s): return true, func(i: int, side: float, m_: float, v: PackedVector3Array, nn: PackedVector3Array, uv: PackedVector2Array, _uv2: PackedVector2Array, cc: PackedColorArray) -> void:
		var c: Vector3 = tr.pos[i]
		var rt: Vector2 = tr.right[i] * side
		var run := 0.0
		for k in np:
			var q: Array = prof[k]
			var d: float = float(tr.lim[i]) + float(q[0])
			if k > 0:
				run += Vector2(q[0] - prof[k - 1][0], q[1] - prof[k - 1][1]).length()
			v.append(Vector3(c.x + rt.x * d, c.y + float(q[1]), c.z + rt.y * d))
			nn.append(Vector3(-rt.x, 0, -rt.y) if q[3] == 0 else Vector3.UP)
			uv.append(Vector2(m_, float(q[1]) if q[3] == 0 else run))
			cc.append(Color(float(q[2]), 0, 0)), np, m, w.quality == 2)

## The inflated boom: a red-and-white tube on both sides wherever there is no shore near.
func boom(m: Material) -> void:
	var sides := 6
	var open_at := func(i: int, side: float) -> bool:
		var c: Vector3 = tr.pos[i]
		var rt: Vector2 = tr.right[i] * side
		for q in [2.5, 7.0]:
			var d: float = float(tr.lim[i]) + float(q)
			if height(c.x + rt.x * d, c.z + rt.y * d) > c.y + 0.1:
				return false
		return true
	_along_edges(2, open_at, func(i: int, side: float, m_: float, v: PackedVector3Array, nn: PackedVector3Array, uv: PackedVector2Array, uv2: PackedVector2Array, cc: PackedColorArray) -> void:
		var c: Vector3 = tr.pos[i]
		var rt: Vector2 = tr.right[i] * side
		var d: float = float(tr.lim[i]) + 0.35
		var at_ := Vector2(c.x + rt.x * d, c.z + rt.y * d)
		var fat := 0.36 * (1.0 - 0.45 * pow(absf(sin(m_ * PI / 7.0)), 24.0))      # tied off where the colour changes
		for k in sides:
			var a := TAU * k / (sides - 1)
			var o := Vector2(cos(a), sin(a))
			v.append(Vector3(at_.x + rt.x * o.x * fat, c.y + 0.12 + o.y * fat, at_.y + rt.y * o.x * fat))
			nn.append(Vector3(rt.x * o.x, o.y, rt.y * o.x))
			uv.append(Vector2(m_, float(k)))
			uv2.append(at_)
			cc.append(Color.WHITE * (0.42 if w._voodoo() or w.is_night() else 1.0)), sides, m, false)

## Runs along both edges of the course in pieces: `want` (sample, side) says whether something stands there, `row` lays the
## points of one cross-section, `per` of them.
func _along_edges(by: int, want: Callable, row: Callable, per: int, m: Material, shadow: bool) -> void:
	var n: int = tr.n
	var piece := 48
	for side in [-1.0, 1.0]:
		for i0 in range(0, n, piece):
			var v := PackedVector3Array()
			var nn := PackedVector3Array()
			var uv := PackedVector2Array()
			var uv2 := PackedVector2Array()
			var cc := PackedColorArray()
			var idx := PackedInt32Array()
			var was := false
			var stop := mini(i0 + piece, n)
			var i := i0
			var rows := 0
			while true:
				var s := i % n
				var here: bool = want.call(s, side) and not (tr.way and (i > int(tr.end) - 3 and i < int(tr.end) + 3 or i >= n))
				if here:
					row.call(s, side, float(i) * float(tr.step), v, nn, uv, uv2, cc)
					if was:
						for k in per - 1:
							var a := (rows - 1) * per + k
							idx.append_array([a, a + per, a + per + 1, a, a + per + 1, a + 1])
					rows += 1
				was = here
				if i >= stop:
					break
				i = mini(i + by, stop)
			if not idx.is_empty():
				_add(v, nn, cc, uv, uv2, idx, m, shadow)

# ---------- meshes ----------

func _terrain() -> void:
	var nr := PackedVector3Array()
	var cl := PackedColorArray()
	var vs := PackedVector3Array()
	nr.resize(nx * nz)
	cl.resize(nx * nz)
	vs.resize(nx * nz)
	var town: bool = tr.walls
	for gz in nz:
		var u0 := maxi(gz - 1, 0) * nx
		var u1 := mini(gz + 1, nz - 1) * nx
		for gx in nx:
			var j := gz * nx + gx
			var a := hs[gz * nx + maxi(gx - 1, 0)]
			var b := hs[gz * nx + mini(gx + 1, nx - 1)]
			var c := hs[u0 + gx]
			var d := hs[u1 + gx]
			nr[j] = Vector3(a - b, cell * 2.0, c - d).normalized()
			vs[j] = Vector3(x0 + gx * cell, hs[j], z0 + gz * cell)
			var hollow := clampf(((a + b + c + d) * 0.25 - hs[j]) / cell, -0.5, 0.5)
			cl[j] = Color(1.0 if town else damp[j] * 0.4, clampf(1.0 - hollow * 0.8, 0.72, 1.12), damp[j], 1.0 - smoothstep(60.0, 120.0, far[j]))
	var size := 20
	for bz in range(0, nz - 1, size):
		for bx in range(0, nx - 1, size):
			var ex := mini(bx + size, nx - 1)
			var ez := mini(bz + size, nz - 1)
			var v := PackedVector3Array()
			var nn := PackedVector3Array()
			var cc := PackedColorArray()
			var idx := PackedInt32Array()
			var row := ex - bx + 1
			var dry := false                      # nothing of it above the water: nobody will ever see it
			for gz in range(bz, ez + 1):
				for gx in range(bx, ex + 1):
					var j := gz * nx + gx
					v.append(vs[j])
					nn.append(nr[j])
					cc.append(cl[j])
					dry = dry or hs[j] > lv[j] - 0.9
			if not dry:
				continue
			for gz in ez - bz:
				for gx in ex - bx:
					var j := gz * row + gx
					# the shorter way across, so ridges stay sharp
					if absf(v[j].y - v[j + row + 1].y) < absf(v[j + 1].y - v[j + row].y):
						idx.append_array([j, j + 1, j + row + 1, j, j + row + 1, j + row])
					else:
						idx.append_array([j, j + 1, j + row, j + 1, j + row + 1, j + row])
			_add(v, nn, cc, PackedVector2Array(), PackedVector2Array(), idx, land_mat)

func _add(v: PackedVector3Array, nn: PackedVector3Array, cc: PackedColorArray, uv: PackedVector2Array, uv2: PackedVector2Array, idx: PackedInt32Array, mat: Material, shadow: bool = false) -> MeshInstance3D:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	if not cc.is_empty():
		arr[Mesh.ARRAY_COLOR] = cc
	if not uv.is_empty():
		arr[Mesh.ARRAY_TEX_UV] = uv
	if not uv2.is_empty():
		arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w._root.add_child(mi)
	return mi
