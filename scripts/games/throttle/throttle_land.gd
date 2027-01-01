extends RefCounted

## Throttle: the country a course runs through. From the course alone it makes
##  - the terrain: a height grid that meets the edge of the trail, then rolls away into hills, dunes, mesas or mountains
##    (each country its own), painted by a shader: grass or sand on the flat, bare rock on the steep, snow above a line;
##  - the trail: a ribbon that follows Tracks.ground() exactly (ramps, whoops, banks, stream beds), painted by a shader
##    that knows metre by metre what it is made of: ruts and tyre marks, wet mud, rippled sand, ice, gravel, puddles;
##  - water: streams that cross the trail in beds of their own, lakes in the low ground, lava where it burns.
## height(x, z) and away(x, z) (metres from the nearest trail) are what the scenery stands on.

const Tracks = preload("res://scripts/games/throttle/throttle_tracks.gd")
const Fx = preload("res://scripts/games/throttle/throttle_fx.gd")
const SURE := 40.0            # up to here from the trail the distance is known exactly

## theme -> the lie of the land: hills (metres of roll), rough (size of a hill), peaks (mountains further out), mesa,
## sea (metres below the lowest point of the trail; 0 = none)
const LAY := {
	"forest": {"hills": 9.0, "rough": 0.012, "peaks": 48.0, "mesa": 0.0, "sea": 0.0},
	"desert": {"hills": 4.0, "rough": 0.013, "peaks": 10.0, "mesa": 30.0, "sea": 0.0},
	"jungle": {"hills": 9.0, "rough": 0.014, "peaks": 40.0, "mesa": 0.0, "sea": 2.2},
	"snow": {"hills": 10.0, "rough": 0.011, "peaks": 85.0, "mesa": 0.0, "sea": 1.6},
	"volcano": {"hills": 9.0, "rough": 0.018, "peaks": 45.0, "mesa": 0.0, "sea": 2.0},
	"wild": {"hills": 15.0, "rough": 0.014, "peaks": 120.0, "mesa": 0.0, "sea": 1.8},
	"arena": {"hills": 0.0, "rough": 0.01, "peaks": 0.0, "mesa": 0.0, "sea": 0.0},
}

## theme -> what stands on the far slopes, and how thickly
const WOODS := {"forest": [Color("234f30"), 0.95], "wild": [Color("3b5a34"), 0.85], "jungle": [Color("226a34"), 1.0], "snow": [Color("3d5f5a"), 0.7]}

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
		col = mix(col, shingle, smoothstep(0.42, 0.68, sh + (bar - 0.5) * 0.3) * (kind == 3 ? 0.5 : 0.9));
		col *= 1.0 - 0.36 * smoothstep(0.84, 0.97, sh);
	}
	ALBEDO = col * (COLOR.g * shade);
	FOG = haze(length(VERTEX));
	EMISSION = vec3(2.4, 0.55, 0.06) * fire;
	ROUGHNESS = 1.0;
}
"""

const TRAIL_SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;
""" + COMMON + """
uniform vec3 base_col : source_color;
uniform vec3 sky_col : source_color;
uniform vec3 mud_col : source_color;
uniform vec3 sand_col : source_color;
uniform int base_kind = 0;
varying float half_w;              // half the trail's width here (it changes along the way)
uniform int count = 100;
uniform float shine = 1.0;
uniform sampler2D what : filter_nearest, repeat_disable;
void vertex() { at = VERTEX; up = NORMAL; half_w = UV2.y; shade = overcast(at.xz); forest_k = 0.0; }

vec3 made_of(int k, vec2 m, vec2 p, vec3 d, vec3 s, vec3 soft, float fres, out float rough, out float gloss) {
	rough = 0.95; gloss = 0.1;
	if (k == 2) {                              // mud: dark, wet, with standing water in it
		float lie = soft.g * 0.7 + d.g * 0.3 + (s.b - 0.5) * 0.12;
		float pool = smoothstep(0.56, 0.64, lie);             // puddles: fewer, with a dark wet rim (they read as snow patches before)
		float rim = smoothstep(0.46, 0.56, lie) * (1.0 - pool);
		vec3 c = mud_col * (0.62 + 0.6 * s.r) * (1.0 - 0.38 * rim);
		rough = mix(mix(0.42, 0.2, rim), 0.05, pool); gloss = mix(0.5, 0.9, pool);
		return mix(c, mix(mud_col * 0.34, sky_col * 0.8, 0.08 + 0.5 * fres * fres), pool);
	}
	if (k == 3) return sand_col * (0.86 + 0.2 * d.b) * (1.0 + 0.09 * sin(m.y * 5.2 + 3.0 * soft.g + m.x * 0.7));
	if (k == 1) return mix(vec3(0.30, 0.29, 0.28), vec3(0.52, 0.50, 0.47), s.g) * (0.55 + 0.75 * s.g);
	if (k == 8) {                              // bare rock: worn plates, one above the other, dark in the joints
		rough = 0.85;
		float q = soft.g * 7.0 + soft.b * 3.0 + d.r * 0.5;
		float plate = fract(sin(floor(q) * 12.9898) * 43758.5);
		float joint = smoothstep(0.02, 0.16, fract(q));
		float lit = 1.0 - smoothstep(0.16, 0.5, fract(q));
		vec3 c = mix(rock2, rock1, 0.45 + 0.4 * plate) * vec3(1.08, 1.0, 0.90);
		return mix(c, base_col, 0.16 + 0.22 * d.b) * (0.74 + 0.34 * s.r + 0.16 * lit) * mix(0.42, 1.0, joint);
	}
	if (k == 7) {                              // ice: blue, polished, cracked
		rough = 0.08; gloss = 0.8;
		float crack = 1.0 - smoothstep(0.0, 0.018, abs(soft.g - 0.5));
		vec3 c = mix(vec3(0.33, 0.58, 0.72), vec3(0.62, 0.80, 0.88), soft.b);
		return mix(mix(c, sky_col, 0.55 * fres), vec3(0.93, 0.97, 1.0), crack * 0.8);
	}
	if (k == 6) return snow * (0.84 + 0.14 * s.b);
	return base_col * (0.6 + 0.62 * s.r) * (0.84 + 0.32 * soft.g);
}

void fragment() {
	vec2 m = UV;                               // metres right of the middle, metres along the lap
	float si = UV2.x;
	int i = int(si) % count;
	vec4 w0 = texelFetch(what, ivec2(i, 0), 0);
	vec4 w1 = texelFetch(what, ivec2((i + 1) % count, 0), 0);
	float u = fract(si);
	vec2 p = at.xz;
	vec3 d = texture(detail, p * 0.19).rgb;
	vec3 s = texture(stones, p * 0.31).rgb;
	vec3 soft = texture(detail, p * 0.055).rgb;
	float fres = pow(1.0 - clamp(normalize(CAMERA_POSITION_WORLD - at).y, 0.0, 1.0), 2.0);
	float rough; float gloss;
	vec3 col = made_of(base_kind, m, p, d, s, soft, fres, rough, gloss);
	// the lines everybody takes: ruts, darker, with the print of the tyres in them
	float rut = 0.0; float lip = 0.0;
	for (int k = 0; k < 5; k++) {
		float c = (float(k) - 2.0) * half_w * 0.36 + sin(m.y * 0.031 + float(k) * 2.1) * half_w * 0.15 + sin(m.y * 0.11 + float(k)) * 0.25;
		float q = abs(m.x - c);
		rut = max(rut, 1.0 - smoothstep(0.10, 0.24, q));
		lip = max(lip, (1.0 - smoothstep(0.0, 0.14, abs(q - 0.32))));
	}
	float close = 1.0 - smoothstep(0.01, 0.07, fwidth(m.y));
	float knob = mix(0.5, step(0.45, fract(m.y * 3.1 + 0.25 * sign(sin(m.x * 26.0)))), close);
	float worn = smoothstep(0.3, 0.6, soft.g + 0.2);
	// what lies in the way
	float amount = 0.0;
	int over = int(w0.r + 0.5);
	vec2 span = w0.gb;
	if (w0.r >= 0.0 && w1.r >= 0.0) { amount = 1.0; span = mix(w0.gb, w1.gb, u); }
	else if (w0.r >= 0.0) amount = 1.0 - u;
	else if (w1.r >= 0.0) { amount = u; over = int(w1.r + 0.5); span = w1.gb; }
	if (amount > 0.0) {
		float e = min(m.x - span.x, span.y - m.x) + (soft.b - 0.5) * 1.3 + (s.b - 0.5) * 0.5;
		amount *= smoothstep(-0.25, 0.3, e);
		float r2; float g2_;
		vec3 c2 = made_of(over, m, p, d, s, soft, fres, r2, g2_);
		col = mix(col, c2, amount); rough = mix(rough, r2, amount); gloss = mix(gloss, g2_, amount);
	}
	float soft_ground = (over == 7 || over == 8) ? 1.0 - amount : 1.0;
	col *= 1.0 - (0.40 * rut * (0.5 + 0.5 * knob) - 0.16 * lip) * worn * soft_ground;
	// up close the ground has grain: grit, and pebbles lying on it (it was a soft smear under the wheels before)
	vec3 fine = texture(stones, p * 1.37 + vec2(0.37, 0.11)).rgb;
	float near_k = close * soft_ground * (1.0 - 0.8 * mix(w0.a, w1.a, u));
	col *= 1.0 + (fine.r - 0.5) * 0.34 * near_k;
	float pebble = smoothstep(0.71, 0.78, fine.g * 0.6 + d.r * 0.4) * near_k * (1.0 - rut);
	col = mix(col, mix(rock2, rock1, fine.b) * 1.15, pebble * 0.55);
	// damp near the streams
	float wet = mix(w0.a, w1.a, u);
	col *= 1.0 - 0.42 * wet; rough = mix(rough, 0.35, wet * 0.8); gloss = mix(gloss, 0.5, wet);
	// where the trail itself is steep the rock shows: ledges, the faces of jumps
	float cliff = smoothstep(0.24, 0.42, 1.0 - normalize(up).y);
	col = mix(col, mix(rock2, rock1, clamp(0.5 + (s.r - 0.5) * 1.6 + (soft.g - 0.5), 0.0, 1.0)), cliff * 0.85);
	// a cheap relief: the grain lit from one side
	float bump = texture(stones, p * 0.31 + vec2(0.006, 0.004)).r - s.r;
	col *= (1.0 + bump * 0.9 * close) * shade;
#ifdef MIDDLE
	ALBEDO = col;
	ROUGHNESS = rough;
	FOG = haze(length(VERTEX));
	SPECULAR = gloss * shine;
#else
	// and beside the trail the country itself
	float edge = abs(m.x) - half_w + (soft.g - 0.5) * 1.8 + (s.r - 0.5) * 0.5;
	float beside = smoothstep(-0.1, 0.45, edge);
	col *= 1.0 - 0.22 * smoothstep(-0.9, -0.1, edge) * (1.0 - beside);      // the verge: darker, damp earth under the grass's edge
	float fire;
	vec3 land = country(p, at.y, normalize(up), COLOR.r, max(fwidth(at.x), fwidth(at.z)), fire);
	ALBEDO = mix(col, land * ((1.0 - 0.3 * wet) * shade), beside);
	EMISSION = vec3(2.4, 0.55, 0.06) * fire * beside;
	ROUGHNESS = mix(rough, 1.0, beside);
	FOG = haze(length(VERTEX));
	SPECULAR = gloss * shine * (1.0 - beside);
#endif
}
"""

const WATER_SHADER := """
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx, shadows_disabled;
uniform vec3 deep : source_color;
uniform vec3 shallow : source_color;
uniform vec3 sky_col : source_color;
uniform float flow = 1.0;
uniform float clear_ = 0.72;
uniform float light = 1.0;
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable;
#ifdef SOFT
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
#endif
varying vec3 at;
void vertex() { at = VERTEX; VERTEX.y += 0.05 * sin(TIME * 2.0 + VERTEX.x * 0.8 + VERTEX.z * 0.6); }
void fragment() {
	// UV.x = 0 at one bank, 1 at the other; UV.y = metres down the stream; COLOR.g = half its width / 40; COLOR.r = how steeply it falls
	float run = step(0.01, flow);
	float x = (UV.x - 0.5) * 80.0 * COLOR.g;
	float t = TIME * flow;
	// everything in a river is drawn out along the current and travels with it at 3 to 5 metres a second
	vec2 q = mix(at.xz * 0.11 + vec2(TIME * 0.008), vec2(x * 0.16, UV.y * 0.028 - t * 0.085), run);
	float a = texture(detail, q).g;
	float b = texture(detail, mix(q * 2.3 + vec2(0.31) - vec2(TIME * 0.011), vec2(x * 0.34 + 0.31 + a * 0.1, UV.y * 0.05 - t * 0.2), run)).b;
	float w = a * 0.6 + b * 0.4;
	float fine = texture(detail, mix(at.xz * 0.5 + vec2(a * 0.3, TIME * 0.02), vec2(x * 1.0 + a * 0.35, UV.y * 0.06 - t * 0.27), run)).g;
	vec3 view = normalize(CAMERA_POSITION_WORLD - at);
	float fres = pow(1.0 - clamp(view.y, 0.0, 1.0), 3.0);
	float bank = min(UV.x, 1.0 - UV.x);
	float deepk = mix(1.0, smoothstep(0.0, 4.0, bank * 80.0 * COLOR.g), run);
	float soft = 1.0;
	float rim = 0.0;
#ifdef SOFT
	// how much water lies before the ground behind this dot: thin at the shore, where it clears, laps and foams
	float dz = textureLod(depth_tex, SCREEN_UV, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 behind = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, dz) * 2.0 - 1.0, 1.0);
#else
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, dz, 1.0);
#endif
	float gap = max((VERTEX.z - behind.z / behind.w) * (0.35 + 0.65 * clamp(view.y, 0.0, 1.0)), 0.0);
	float lap = 0.5 + 0.5 * sin(TIME * 1.7 + at.x * 0.9 + at.z * 0.7 + a * 6.0);
	soft = smoothstep(0.0, 0.10 + 0.05 * lap, gap);
	rim = (1.0 - smoothstep(0.08, 0.26 + 0.16 * lap, gap)) * smoothstep(0.35, 0.62, w + 0.25 * lap);
	deepk = smoothstep(0.0, 1.3, gap);
#endif
	// clear over the stones at the bank, dark in the channel; the moving light in it is faint, never stripes
	vec3 col = mix(shallow, deep, 0.2 + 0.8 * deepk);
	col = mix(col, shallow, clamp((w - 0.45) * 0.7 + (fine - 0.5) * 0.3, 0.0, 0.4));
	col *= 0.78 + 0.44 * a;
	col = mix(col, sky_col, 0.14 + 0.55 * fres);
	// threads of foam riding the current, white water where it falls, a thin line where it meets the land
	float thread = smoothstep(0.69, 0.80, fine) * smoothstep(0.50, 0.68, w);
	float foam = clamp(run * thread * (0.15 + 0.85 * COLOR.r) * 0.65 + 0.8 * rim, 0.0, 1.0);
	// a waterfall (COLOR.b): white, in ropes that race down it, and still boiling a little way below
	if (COLOR.b > 0.02) {
		float ropes = textureLod(detail, vec2(x * 0.9 + b * 0.2, UV.y * 0.05 - t * 0.55), 0.0).g;
		foam = max(foam, run * smoothstep(0.05, 0.75, COLOR.b) * (0.3 + 0.7 * smoothstep(0.34, 0.62, ropes)));
	}
	float glint = smoothstep(0.64, 0.72, fine) * smoothstep(0.50, 0.60, b) * (0.12 + 0.55 * fres);      // the sun in it
	ALBEDO = mix(col + glint, vec3(0.93, 0.97, 1.0), foam) * light;
	float body = mix(clear_, mix(0.42, 0.9, deepk), run);
	ALPHA = clamp(body + 0.25 * fres + 0.45 * foam, 0.0, 1.0) * COLOR.a * soft * mix(1.0, smoothstep(0.0, 0.03, bank), run);      // no hard edge where the ribbon ends on the bank
	ROUGHNESS = 0.16; SPECULAR = 0.6;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	// the ripples break the mirrored sun into glitter
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4((fine - 0.5) * 0.55, 0.0, (b - 0.5) * 0.55, 0.0)).xyz);
}
"""

const LAVA_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 hot : source_color = vec3(1.0, 0.72, 0.18);
uniform vec3 warm : source_color = vec3(0.95, 0.24, 0.03);
uniform vec3 crust : source_color = vec3(0.13, 0.05, 0.04);
uniform float power = 1.5;
#ifdef SOFT
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
#endif
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	vec2 q = at.xz * 0.035;
	float a = texture(detail, q + vec2(TIME * 0.006, -TIME * 0.004)).g;
	float b = texture(detail, q * 2.1 - vec2(TIME * 0.009, TIME * 0.005)).b;
	float h = a * 0.6 + b * 0.4;
	float skin = smoothstep(0.42, 0.56, h);
	// at the banks it has cooled to a dark crust with a ragged edge, and that crust runs out into the ground
	float tear = texture(detail, at.xz * 0.13).r * 0.6 + texture(detail, at.zx * 0.41).g * 0.4;
	float bank = min(UV.x, 1.0 - UV.x) + (tear - 0.5) * 0.3 + (b - 0.5) * 0.1;
	float tail = COLOR.a + (tear - 0.5) * 0.5;      // where the stream ends it cools and breaks up the same way
	skin = max(skin, max(1.0 - smoothstep(0.08, 0.27, bank), 1.0 - smoothstep(0.45, 0.95, tail)));
	float soft = smoothstep(0.01, 0.06, bank) * smoothstep(0.2, 0.45, tail);
#ifdef SOFT
	float dz = textureLod(depth_tex, SCREEN_UV, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 behind = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, dz) * 2.0 - 1.0, 1.0);
#else
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, dz, 1.0);
#endif
	vec3 view = normalize(CAMERA_POSITION_WORLD - at);
	float gap = max((VERTEX.z - behind.z / behind.w) * (0.35 + 0.65 * clamp(view.y, 0.0, 1.0)), 0.0) + (a - 0.5) * 0.25;
	skin = max(skin, 1.0 - smoothstep(0.12, 0.55, gap));
	soft *= smoothstep(0.0, 0.14, gap);
#endif
	vec3 col = mix(mix(hot, warm, smoothstep(0.25, 0.45, h)), crust, skin);
	ALBEDO = col * mix(power, 0.8, skin);
	ALPHA = soft;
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
var hs := PackedFloat32Array()     # the terrain's height at each grid point
var far := PackedFloat32Array()    # metres from the trail (exact up to SURE, then rough)
var damp := PackedFloat32Array()   # beside a stream
var sea := -999.0
var low := 0.0
var high := 0.0
var mid := Vector2.ZERO
var span := 0.0
var land_mat: ShaderMaterial
var trail_mat: ShaderMaterial      # the edge, where trail and country mix
var middle_mat: ShaderMaterial     # the trail alone: most of the picture, so it must be cheap
var water_mat: ShaderMaterial
var streams: Array = []            # [[points Vector3 (y = the water), widths, burning, mid sample]]

func build(world) -> void:
	w = world
	tr = w.track
	lay = LAY[tr.theme]
	cell = 6.0 if w.quality == 2 else (7.0 if tr.tight else 8.0)
	_materials()
	_heights()
	_streams()
	_clear()
	_terrain()
	_trail()
	_waters()

# ---------- what things are made of ----------

func _materials() -> void:
	var p: Dictionary = w.pal
	var detail: Texture2D = Fx.art("ground")
	var stones: Texture2D = Fx.art("trail")
	land_mat = ShaderMaterial.new()
	var light := "#define LIGHT\n" if w.quality < 2 else ""
	land_mat.shader = Fx._shader(LAND_SHADER.replace("render_mode", light + "render_mode"))
	trail_mat = ShaderMaterial.new()
	trail_mat.shader = Fx._shader(TRAIL_SHADER.replace("render_mode", light + "render_mode"))
	for m in [land_mat, trail_mat]:
		for key in ["g1", "g2", "rock1", "rock2", "dirt", "snow"]:
			m.set_shader_parameter(key, p[key])
		m.set_shader_parameter("snow_from", float(p.snow_from))
		m.set_shader_parameter("bands", float(p.bands))
		m.set_shader_parameter("kind", int(p.kind))
		m.set_shader_parameter("glow", float(p.glow))
		m.set_shader_parameter("groom", 1.0 if tr.theme == "arena" else 0.0)
		m.set_shader_parameter("litter", {"jungle": 1.0, "forest": 0.6, "wild": 0.75}.get(str(tr.theme), 0.0))
		m.set_shader_parameter("fog_col", p.fog)
		m.set_shader_parameter("fog_far", (p.fog as Color).lerp(p.sky, 0.6).lerp(p.hz, 0.25))
		m.set_shader_parameter("fog_d", float(p.fog_d))
		var woods: Array = WOODS.get(str(tr.theme), [])
		if not woods.is_empty():
			m.set_shader_parameter("wood", (woods[0] as Color).darkened(0.4 if w._voodoo() else 0.0))
			m.set_shader_parameter("wooded", float(woods[1]))
		m.set_shader_parameter("detail", detail)
		m.set_shader_parameter("stones", stones)
	trail_mat.set_shader_parameter("base_col", p.trail)
	trail_mat.set_shader_parameter("mud_col", p.mud)
	trail_mat.set_shader_parameter("sand_col", p.sand)
	trail_mat.set_shader_parameter("sky_col", (p.sky as Color).lerp(p.hz, 0.5))
	trail_mat.set_shader_parameter("base_kind", 6 if tr.main == Tracks.SNOW else 0)
	trail_mat.set_shader_parameter("count", int(tr.n))
	trail_mat.set_shader_parameter("shine", 1.0 if w.quality > 0 else 0.6)
	# metre by metre: what lies on the trail, from where to where, and how damp it is
	var n: int = tr.n
	var img := Image.create(n, 1, false, Image.FORMAT_RGBAF)
	for i in n:
		var k: int = tr.kind[i]
		var wet := 0.0
		for off in [-6, -3, 0, 3, 6]:
			wet = maxf(wet, (1.0 if tr.wet[posmod(i + off, n)] == 1 else 0.0) * (1.0 - absf(off) / 9.0))
		img.set_pixel(i, 0, Color(-1.0 if k == 255 else float(k), tr.from[i], tr.to[i], wet))
	trail_mat.set_shader_parameter("what", ImageTexture.create_from_image(img))
	middle_mat = Fx.Warm.twin(trail_mat)
	middle_mat.shader = Fx._shader(TRAIL_SHADER.replace("render_mode", light + "#define MIDDLE\nrender_mode"))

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
		low = minf(low, tr.base[i])
		high = maxf(high, tr.base[i])
	mid = (lo + hi) / 2.0
	var margin := 150.0 if tr.theme != "arena" else 60.0
	span = (hi - lo).length() / 2.0
	x0 = lo.x - margin
	z0 = lo.y - margin
	nx = int(ceil((hi.x - lo.x + margin * 2.0) / cell)) + 1
	nz = int(ceil((hi.y - lo.y + margin * 2.0) / cell)) + 1
	if float(lay.sea) > 0.0:
		sea = low - float(lay.sea)
	# --- the nearest bit of trail to each grid point
	var near := PackedInt32Array()
	near.resize(nx * nz)
	near.fill(-1)
	far.resize(nx * nz)
	far.fill(SURE * SURE)
	var rc := int(ceil(SURE / cell))
	for i in range(0, n, 3):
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
	# --- how far the trail's own height reaches (less where another stretch runs close by)
	var reach := PackedFloat32Array()
	var rs := 8
	for i in range(0, n, rs):
		var a: Vector3 = tr.pos[i]
		var best := 90.0 * 90.0
		for j in range(0, n, rs):
			if mini(absi(i - j), n - absi(i - j)) < 60:
				continue
			var b: Vector3 = tr.pos[j]
			best = minf(best, (a.x - b.x) * (a.x - b.x) + (a.z - b.z) * (a.z - b.z))
		reach.append(clampf(sqrt(best) * 0.5 - 1.0, float(tr.lim[i]) + 7.0, SURE - 2.0))
	# --- the open country: the heights of the trail, spread out (on a coarse grid), plus hills
	var cs := cell * 4.0
	var mx := int(ceil(nx / 4.0)) + 2
	var mz := int(ceil(nz / 4.0)) + 2
	var wide := PackedFloat32Array()
	var gone := PackedFloat32Array()
	wide.resize(mx * mz)
	gone.resize(mx * mz)
	var anchors: Array[Vector3] = []
	for i in range(0, n, 18):
		var p: Vector3 = tr.pos[i]
		anchors.append(Vector3(p.x - x0, tr.base[i], p.z - z0))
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
	# --- the trail is cut into the side of the hill: up on one hand, down on the other, changing over as it goes
	var bank := PackedFloat32Array()
	bank.resize(n)
	if tr.tight:
		for i in n:
			var m := float(i)
			var v := sin(m * 0.0161 + float(tr.index)) + 0.55 * sin(m * 0.037 + float(tr.index) * 2.0)
			var calm := smoothstep(20.0, 60.0, m) * (1.0 - smoothstep(float(tr.fin) - 40.0, float(tr.fin), m))
			bank[i] = clampf(v * 1.7, -1.0, 1.0) * (4.6 if tr.theme == "wild" else 3.4) * calm * (-1.0 if tr.mirror else 1.0)
		for f in tr.feats:                       # not beside the water: the bed has to find its way out
			if f.kind in ["stream", "lava", "river", "gorge"]:
				for k in range(-30, int(f.n) + 31):
					var j := posmod(int(f.i) + k, n)
					bank[j] *= clampf((absf(k - f.n * 0.5) - f.n * 0.5) / 30.0, 0.0, 1.0)
	hs.resize(nx * nz)
	damp.resize(nx * nz)
	var limit: float = tr.limit
	for gz in nz:
		var fz := gz / 4.0
		var cz := int(fz)
		var tz := fz - cz
		for gx in nx:
			var j := gz * nx + gx
			var fx := gx / 4.0
			var cx := int(fx)
			var tx := fx - cx
			var c := cz * mx + cx
			var open_h := lerpf(lerpf(wide[c], wide[c + 1], tx), lerpf(wide[c + mx], wide[c + mx + 1], tx), tz)
			var gone_m := lerpf(lerpf(gone[c], gone[c + 1], tx), lerpf(gone[c + mx], gone[c + mx + 1], tx), tz)
			var x := x0 + gx * cell
			var z := z0 + gz * cell
			var v := hills.get_noise_2d(x, z)
			var grow := smoothstep(8.0, 70.0, gone_m)
			open_h += v * float(lay.hills) * (0.35 + 1.1 * grow)
			if float(lay.peaks) > 0.0:
				var c2 := crag.get_noise_2d(x, z) * 0.5 + 0.5
				open_h += float(lay.peaks) * smoothstep(45.0, 170.0, gone_m) * (0.25 + 0.9 * c2 * c2)
			if float(lay.mesa) > 0.0:       # table mountains: flat tops, sheer sides, in steps
				var q := v + 0.25 * crag.get_noise_2d(z * 1.4, x * 1.4)
				open_h += float(lay.mesa) * grow * (0.55 * smoothstep(0.10, 0.17, q) + 0.45 * smoothstep(0.30, 0.36, q))
			var i := near[j]
			var h := open_h
			if i >= 0:
				# exact: sideways from the middle of the trail there
				var p: Vector3 = tr.pos[i]
				var rt: Vector2 = tr.right[i]
				var d := (x - p.x) * rt.x + (z - p.z) * rt.y
				var e := sqrt(far[j])
				var li: float = tr.lim[i]
				far[j] = e - li + limit         # everybody asks "how far from the edge": as if the trail were equally wide
				var g := Tracks.ground(tr, i, clampf(d, -li, li))
				if e < li - 1.0:
					h = g - 0.9
				else:
					var to: float = reach[mini(i / rs, reach.size() - 1)]
					h = lerpf(g - 0.12, open_h, smoothstep(li + 0.5, li + maxf(to - li, 8.0), e))
					if bank[i] != 0.0:           # cut into the hill on one side, a drop on the other
						h += bank[i] * signf(d) * smoothstep(li + 0.3, li + 6.5, e) * (1.0 - smoothstep(to * 0.55, to * 0.95, e))
			else:
				far[j] = maxf(gone_m, SURE)
			hs[j] = h
	for m in [land_mat, trail_mat, middle_mat]:      # the tree line on the mountains around
		m.set_shader_parameter("wood_top", high + 6.0 + float(lay.peaks) * 0.3)
	if tr.theme == "wild":                       # snow on the tops around, never on the trail
		for m in [land_mat, trail_mat, middle_mat]:
			m.set_shader_parameter("snow_from", high + 26.0)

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

# ---------- streams ----------

## A stream crosses the trail level, then finds its own way out over the land on both sides, in a bed dug into it.
func _streams() -> void:
	for f in tr.feats:
		if f.kind not in ["stream", "lava", "river", "gorge"]:
			continue
		var i: int = f.mid
		var c: Vector3 = tr.pos[i]
		var rt: Vector2 = tr.right[i]
		var td: Vector2 = tr.dir[i]
		var cross: float = {"stream": 13.6, "lava": 4.6, "river": 23.0, "gorge": 6.4}[f.kind]
		var arms: Array = []
		if f.kind in ["stream", "river"]:
			# it comes down one side, crosses, and runs on down the other: the side it pushes the bikes to
			var down_arm := 1 if float(f.get("flow", 1.0)) >= 0.0 else 0
			for ai in 2:
				arms.append(_arm(i, c, rt * [-1.0, 1.0][ai], cross, float(f.level), ai == down_arm))
			streams.append({"arms": arms, "hot": false, "i": i, "dir": td, "flow": float(f.get("flow", 1.0))})
			_valley(arms)
			continue
		for s in [-1.0, 1.0]:
			var pts: Array[Vector3] = []
			var wid := PackedFloat32Array()
			var level: float = f.level
			var q := Vector2(c.x, c.z)
			var head: Vector2 = rt * s
			var m := 0.0
			while m < 96.0:
				pts.append(Vector3(q.x, level, q.y))
				wid.append(lerpf(cross, 5.2, smoothstep(float(tr.lim[i]), float(tr.lim[i]) + 24.0, m)))
				head = (rt * s).rotated(0.55 * sin(m * 0.05 + i) * smoothstep(10.0, 40.0, m))
				q += head * 4.0
				m += 4.0
				if m > float(tr.lim[i]) + 6.0:
					if not inside(q.x, q.y, 16.0):
						break
					if m > 26.0 and away(q.x, q.y) < float(tr.limit) + 7.0:      # another stretch of the trail: it goes to ground here
						break
					var want := minf(height(q.x, q.y) - 0.9, level + 1.6)
					level = lerpf(level, want, 0.5)
					if sea > -900.0:
						level = maxf(level, sea)
			arms.append([pts, wid])
		streams.append({"arms": arms, "hot": f.kind == "lava", "i": i, "dir": td, "flow": float(f.get("flow", 1.0))})
		# dig the bed
		for arm in arms:
			for k in arm[0].size():
				var p: Vector3 = arm[0][k]
				var half: float = arm[1][k]
				var r := half + 13.0
				var g0 := int((p.x - r - x0) / cell)
				var g1 := int((p.x + r - x0) / cell) + 1
				var v0 := int((p.z - r - z0) / cell)
				var v1 := int((p.z + r - z0) / cell) + 1
				for gz in range(maxi(v0, 0), mini(v1 + 1, nz)):
					for gx in range(maxi(g0, 0), mini(g1 + 1, nx)):
						var j := gz * nx + gx
						if far[j] < float(tr.limit) - 1.0:
							continue
						var e := Vector2(x0 + gx * cell - p.x, z0 + gz * cell - p.z).length()
						if e > r:
							continue
						var bed := p.y - 1.5 + 1.9 * smoothstep(half * 0.55, half + 3.0, e)
						var t := smoothstep(half + 2.0, r, e)
						hs[j] = minf(hs[j], lerpf(bed, hs[j], t)) if hs[j] > bed else lerpf(bed, hs[j], t)
						# wet where the ground lies at the water's own height, not across the whole width of the bed
						damp[j] = maxf(damp[j], (1.0 - smoothstep(-0.15, 1.25, hs[j] - p.y)) * (1.0 - smoothstep(half + 1.0, half + 7.0, e)))

## One half of a river, from the trail outwards. With the current it runs downhill for as long as there is land, or
## into the lake; against it, it climbs the valley it came down. It never turns back to the trail.
func _arm(i: int, c: Vector3, out: Vector2, cross: float, level: float, down: bool) -> Array:
	var pts: Array[Vector3] = []
	var wid := PackedFloat32Array()
	var lim := float(tr.lim[i])
	var slim := maxf(cross * 0.62, 6.5)
	var q := Vector2(c.x, c.z)
	var head := out
	var m := 0.0
	var falls := PackedInt32Array()      # pts[k] and pts[k + 1] are the two ends of a waterfall
	var fell := -100.0
	while m < 232.0:
		pts.append(Vector3(q.x, level, q.y))
		wid.append(lerpf(cross, slim, smoothstep(lim, lim + 30.0, m)))
		if m > lim + 6.0:
			var best := head
			var cost := 1e9
			for turn in [0.0, -0.12, 0.12, -0.26, 0.26]:
				var h2: Vector2 = head.rotated(turn)
				if h2.dot(out) < 0.25:
					continue
				var a2 := q + h2 * 18.0
				var v := absf(turn) * 9.0
				if inside(a2.x, a2.y, 8.0):
					var g2 := height(a2.x, a2.y)
					v += (g2 - level) if down else absf(g2 - (level + 2.0))
					v += maxf(float(tr.limit) + 24.0 - away(a2.x, a2.y), 0.0) * 3.0
				if v < cost:
					cost = v
					best = h2
			head = best
		q += head * 4.0
		m += 4.0
		if m > lim + 6.0:
			if not inside(q.x, q.y, 16.0):
				break
			if m > 26.0 and away(q.x, q.y) < float(tr.limit) + 7.0:      # another stretch of the trail: it goes to ground here
				break
			var g := height(q.x, q.y) - 0.9
			# a waterfall: where the ground steps by itself, and one on each side of the trail whatever the ground does,
			# near enough to be seen from the saddle. Three to four and a half metres of white water over rock.
			var step := (level - g) if down else (g - level)
			var room := (level - sea) if (down and sea > -900.0) else 99.0
			if m - fell > 44.0 and m > lim + 24.0 and room > 3.4 and (step > 2.6 or (falls.is_empty() and m >= lim + (58.0 if down else 40.0))):
				var drop := minf(clampf(step, 3.0, 4.5), room - 0.3)
				falls.append(pts.size())
				pts.append(Vector3(q.x, level, q.y))
				wid.append(lerpf(cross, slim, smoothstep(lim, lim + 30.0, m)))
				level += -drop if down else drop
				q += head * 3.0
				fell = m
			elif down:
				level -= clampf((level - g) * 0.3, 0.03, 0.5)
			else:
				level += clampf((g - level) * 0.3, 0.03, 0.5)
			if sea > -900.0 and level <= sea:
				level = sea
				if down and m > lim + 30.0:      # it has reached the lake
					pts.append(Vector3(q.x, level, q.y))
					wid.append(slim)
					break
	for pass_i in 3:                              # bends, not corners
		for k in range(2, pts.size() - 1):
			var mid := (pts[k - 1] + pts[k + 1]) * 0.5
			pts[k] = Vector3(lerpf(pts[k].x, mid.x, 0.6), pts[k].y, lerpf(pts[k].z, mid.z, 0.6))
	var kept := PackedInt32Array()
	for fi in falls:                              # the smoothing pulled the two ends apart: three metres again
		if fi < 1 or fi + 1 >= pts.size():
			continue
		var d := Vector2(pts[fi].x - pts[fi - 1].x, pts[fi].z - pts[fi - 1].z).normalized() * 3.0
		pts[fi + 1] = Vector3(pts[fi].x + d.x, pts[fi + 1].y, pts[fi].z + d.y)
		kept.append(fi)
	return [pts, wid, kept]

## The valley a river lies in: the land comes down to it from both sides however the hills ran before, so the water
## never climbs a slope nor hangs over a hollow. Each spot of ground follows the nearest point of the river.
func _valley(arms: Array) -> void:
	var near := {}
	for arm in arms:
		for k in arm[0].size():
			var p: Vector3 = arm[0][k]
			var half: float = arm[1][k]
			var r := half + 30.0
			for gz in range(maxi(int((p.z - r - z0) / cell), 0), mini(int((p.z + r - z0) / cell) + 2, nz)):
				for gx in range(maxi(int((p.x - r - x0) / cell), 0), mini(int((p.x + r - x0) / cell) + 2, nx)):
					var e := Vector2(x0 + gx * cell - p.x, z0 + gz * cell - p.z).length()
					var j := gz * nx + gx
					if e < r and (not near.has(j) or e < float(near[j].x)):
						near[j] = Vector3(e, p.y, half)
	for j in near:
		if far[j] < float(tr.limit) - 1.0:
			continue
		var e: float = near[j].x
		var y: float = near[j].y
		var half: float = near[j].z
		var bed := y - 1.5 + 1.9 * smoothstep(half * 0.55, half + 3.0, e)
		var wide := lerpf(13.0, 30.0, smoothstep(float(tr.limit) + 2.0, float(tr.limit) + 24.0, far[j]))      # beside the trail only the bed itself
		hs[j] = lerpf(bed, hs[j], smoothstep(half + 2.0, half + wide, e))
		damp[j] = maxf(damp[j], (1.0 - smoothstep(-0.15, 1.25, hs[j] - y)) * (1.0 - smoothstep(half + 1.0, half + 7.0, e)))

## Which way the country's surface looks.
func facing(x: float, z: float) -> Vector3:
	return Vector3(height(x - cell, z) - height(x + cell, z), cell * 2.0, height(x, z - cell) - height(x, z + cell)).normalized()

## The grid is coarse beside a narrow trail: where a face of it would stand above the trail, its corners go down.
func _clear() -> void:
	var n: int = tr.n
	for pass_i in 4:
		var moved := 0
		for i in range(pass_i % 2, n, 1 if tr.tight else 2):
			var c: Vector3 = tr.pos[i]
			var rt: Vector2 = tr.right[i]
			var li: float = float(tr.lim[i])
			for k in 5:
				var d := li * (k - 2) / 2.0 * 1.04
				var x := c.x + rt.x * d
				var z := c.z + rt.y * d
				var over := roof(x, z) - Tracks.ground(tr, i, clampf(d, -li, li)) + 0.16
				if over <= 0.0:
					continue
				moved += 1
				var j := int((z - z0) / cell) * nx + int((x - x0) / cell)
				for q in [j, j + 1, j + nx, j + nx + 1]:
					hs[q] -= over
		if moved == 0:
			break

## The higher of the two ways a square of the grid can be folded into two faces.
func roof(x: float, z: float) -> float:
	var fx := (x - x0) / cell
	var fz := (z - z0) / cell
	var j := int(fz) * nx + int(fx)
	var u := fx - int(fx)
	var v := fz - int(fz)
	var a := hs[j]
	var b := hs[j + 1]
	var c := hs[j + nx]
	var d := hs[j + nx + 1]
	var one := a + u * (b - a) + v * (d - b) if u > v else a + v * (c - a) + u * (d - c)
	var two := a + u * (b - a) + v * (c - a) if u + v < 1.0 else d + (1.0 - u) * (c - d) + (1.0 - v) * (b - d)
	return maxf(one, two)

# ---------- meshes ----------

func _terrain() -> void:
	var limit: float = tr.limit
	# normals from the grid; how much bare earth, how dark in the hollows
	var nr := PackedVector3Array()
	var cl := PackedColorArray()
	var vs := PackedVector3Array()
	nr.resize(nx * nz)
	cl.resize(nx * nz)
	vs.resize(nx * nz)
	var arena: bool = tr.theme == "arena"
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
			var dirty := maxf(1.0 - smoothstep(limit - 1.0, limit + (0.0 if tr.tight else 9.0), far[j]), damp[j] * 0.45)
			if arena:
				dirty = 1.0
			var hollow := clampf(((a + b + c + d) * 0.25 - hs[j]) / cell, -0.5, 0.5)
			cl[j] = Color(dirty, clampf(1.0 - hollow * 0.8, 0.72, 1.12), damp[j], 1.0 - smoothstep(70.0, 135.0, far[j]))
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
			for gz in range(bz, ez + 1):
				for gx in range(bx, ex + 1):
					var j := gz * nx + gx
					v.append(vs[j])
					nn.append(nr[j])
					cc.append(cl[j])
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

func _trail() -> void:
	var n: int = tr.n
	# across: from the edge of the country to the edge of the trail to its middle; written as [share of the half width,
	# share of the rough beside it, metres more], because the trail is not equally wide everywhere
	var lanes: Array = [[1, 1, 3.6], [1, 1, 0.1], [1, 0.45, 0.0], [1, 0, 0.35], [1, 0, -0.9], [0.55, 0, 0.0], [0.26, 0, 0.0], [0, 0, 0]]
	var nl := lanes.size() * 2 - 1
	var worn := 1.1 if tr.tight else 7.5          # metres beside the trail where the earth is bare
	# a row every metre where the ground is shaped, every second (third on a phone) where it is plain
	var rows := PackedInt32Array()
	var skip := 2 if w.quality == 2 else 3
	var i := 0
	while i < n:
		rows.append(i)
		var shaped := false
		for k in skip:
			shaped = shaped or tr.lift[(i + k) % n] != 0.0 or absf(tr.base[(i + k + 1) % n] - tr.base[(i + k) % n]) > 0.45
		i += 1 if shaped else skip
	rows.append(n)
	var per := 40
	for r0 in range(0, rows.size() - 1, per):
		var r1 := mini(r0 + per, rows.size() - 1)
		var v := PackedVector3Array()
		var nn := PackedVector3Array()
		var uv := PackedVector2Array()
		var uv2 := PackedVector2Array()
		var cc := PackedColorArray()
		var idx := [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]      # the middle, the edges, the country beside
		for r in range(r0, r1 + 1):
			var s: int = rows[r] % n
			var wet := 1.0 if tr.wet[s] == 1 else 0.0
			var c: Vector3 = tr.pos[s]
			var rt: Vector2 = tr.right[s]
			var td: Vector2 = tr.dir[s]
			var half: float = tr.hw[s]
			var limit: float = tr.lim[s]
			for l in nl:
				var la: Array = lanes[l if l < lanes.size() else nl - 1 - l]
				var d: float = (half * float(la[0]) + (limit - half) * float(la[1]) + float(la[2])) * (-1.0 if l < lanes.size() else 1.0)
				var x := c.x + rt.x * d
				var z := c.z + rt.y * d
				var y := Tracks.ground(tr, s, clampf(d, -limit, limit))
				if l == 0 or l == nl - 1:
					y = minf(y, height(x, z)) - 0.5
				v.append(Vector3(x, y, z))
				# the ground's own slope, along and across
				var gs := (Tracks.ground(tr, s + 0.6, d) - Tracks.ground(tr, s - 0.6, d)) / 1.2
				var gd := (Tracks.ground(tr, s, d + 0.4) - Tracks.ground(tr, s, d - 0.4)) / 0.8
				var own := Vector3(-gs * td.x - gd * rt.x, 1.0, -gs * td.y - gd * rt.y).normalized()
				var rim: float = [1.0, 1.0, 0.6, 0.25][mini(l, nl - 1 - l)] if mini(l, nl - 1 - l) < 4 else 0.0
				if rim > 0.0:                  # towards the edge it takes the light as the country beside it does: no seam
					var out_: float = signf(d) * 2.0
					own = own.lerp(facing(x + rt.x * out_, z + rt.y * out_), rim).normalized()
				nn.append(own)
				uv.append(Vector2(d, rows[r] * float(tr.step)))
				uv2.append(Vector2(rows[r], half))
				cc.append(Color(clampf(1.0 - (absf(d) - half) / worn, 0.0, 1.0) * 0.85, 1.0 - 0.3 * wet, 0.0))
		for r in r1 - r0:
			if tr.way and rows[r0 + r] < int(tr.end) and rows[r0 + r + 1] >= int(tr.end):
				continue                       # the seam of a one-way course: no trail from its end back to its start
			for l in nl - 1:
				var j := r * nl + l
				var which := 2 if l < 2 or l > nl - 4 else (1 if l < 4 or l > nl - 6 else 0)
				idx[which].append_array([j, j + nl + 1, j + 1, j, j + nl, j + nl + 1])      # facing up, or the sun never reaches it
		for k in 3:
			_add(v, nn, cc, uv, uv2, idx[k], [middle_mat, trail_mat, land_mat][k], w.quality == 2 and k < 2)

func _waters() -> void:
	var p: Dictionary = w.pal
	var detail: Texture2D = Fx.art("ground")
	var hot: bool = tr.theme == "volcano"
	water_mat = ShaderMaterial.new()
	var water_code := LAVA_SHADER if hot else WATER_SHADER
	water_mat.shader = Fx._shader(water_code.replace("render_mode", "#define SOFT\nrender_mode") if w.quality > 0 else water_code)
	water_mat.set_shader_parameter("detail", detail)
	if hot:
		water_mat.set_shader_parameter("power", 1.5 if w.quality > 0 else 1.0)
		if w._voodoo():
			water_mat.set_shader_parameter("hot", Color("c8ff6a"))
			water_mat.set_shader_parameter("warm", Color("2fbf1a"))
			water_mat.set_shader_parameter("crust", Color("0c1a0a"))
	else:
		water_mat.set_shader_parameter("deep", p.water)
		water_mat.set_shader_parameter("shallow", (p.water as Color).lerp(Color("d8f4f0"), 0.35))
		water_mat.set_shader_parameter("sky_col", (p.sky as Color).lerp(p.hz, 0.28))
		water_mat.set_shader_parameter("light", 0.45 if w._voodoo() else 1.0)
	for st in streams:
		var v := PackedVector3Array()
		var nn := PackedVector3Array()
		var uv := PackedVector2Array()
		var cc := PackedColorArray()
		var idx := PackedInt32Array()
		# one ribbon from the end of one arm, over the trail, to the end of the other
		var line: Array = []
		var steep := {}
		for ai in 2:
			var arm: Array = st.arms[ai]
			if arm.size() > 2:
				for fi in arm[2]:
					steep[Vector2i(ai, fi)] = true
					steep[Vector2i(ai, fi + 1)] = true
		for k in range(st.arms[0][0].size() - 1, 0, -1):
			line.append([st.arms[0][0][k], st.arms[0][1][k], steep.has(Vector2i(0, k))])
		for k in st.arms[1][0].size():
			line.append([st.arms[1][0][k], st.arms[1][1][k], steep.has(Vector2i(1, k))])
		var run := 0.0
		for k in line.size():
			if k > 0:
				run += (line[k][0] as Vector3).distance_to(line[k - 1][0])
			var a: Vector3 = line[maxi(k - 1, 0)][0]
			var b: Vector3 = line[mini(k + 1, line.size() - 1)][0]
			var f := Vector2(b.x - a.x, b.z - a.z).normalized()
			var sd := Vector2(-f.y, f.x)
			var c: Vector3 = line[k][0]
			var half: float = float(line[k][1]) + (1.6 if st.hot else 2.0)
			var end := minf(k, line.size() - 1 - k)
			var fast := clampf(absf(b.y - a.y) / (3.0 if st.hot else 1.7), 0.0, 1.0)
			for u in [0.0, 0.33, 0.67, 1.0]:
				var q := Vector2(c.x, c.z) + sd * (float(u) * 2.0 - 1.0) * half
				v.append(Vector3(q.x, c.y - (0.5 if end == 0 else 0.0), q.y))
				nn.append(Vector3.UP)
				if st.hot:
					uv.append(Vector2(u, (k if float(st.flow) >= 0.0 else line.size() - k) * 4.0))
					cc.append(Color(0.25 + 0.75 * fast, 0, 0, 0.0 if end == 0 else 1.0))
				else:
					uv.append(Vector2(u, run if float(st.flow) >= 0.0 else -run))      # it runs the way it pushes the bikes
					cc.append(Color(1.0 if line[k][2] else minf(fast, 0.75), half / 40.0, 1.0 if line[k][2] else 0.0, clampf(end / 3.0, 0.0, 1.0)))
		for k in line.size() - 1:
			for u in 3:
				var j := k * 4 + int(u)
				idx.append_array([j, j + 1, j + 5, j, j + 5, j + 4])
		_add(v, nn, cc, uv, PackedVector2Array(), idx, water_mat)
	if sea > -900.0:
		var far_m := water_mat
		if not hot:
			far_m = Fx.Warm.twin(water_mat)
			far_m.set_shader_parameter("flow", 0.0)
			far_m.set_shader_parameter("clear_", 0.9)
		var x1 := x0 + (nx - 1) * cell
		var z1 := z0 + (nz - 1) * cell
		var c := Color(0.15, 0, 0, 1)
		_add(PackedVector3Array([Vector3(x0, sea, z0), Vector3(x1, sea, z0), Vector3(x1, sea, z1), Vector3(x0, sea, z1)]), PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP]),
			PackedColorArray([c, c, c, c]), PackedVector2Array([Vector2(0.5, 0), Vector2(0.5, 0), Vector2(0.5, 0), Vector2(0.5, 0)]), PackedVector2Array(), PackedInt32Array([0, 1, 2, 0, 2, 3]), far_m)
