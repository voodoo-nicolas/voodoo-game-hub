extends RefCounted

## TechWars: how things look. Colours of the five zones, the shaders, and Maker: collects bevelled plates, boxes, tubes
## and rocks into one mesh. Everything is made in code; the only picture is a noise texture made while loading.
## Every shader works out sun, sky light and haze itself, so weak chips get the same look without real lights
## ("flat"); on strong ones the sun and its shadows are real ("lit").
## A corner carries: COLOR = paint (alpha = how worn), UV = metres on the face, UV2 = (kind, number of the building).
## Kinds: 0 painted metal, 1 bare dark metal, 2 glows, 3 concrete, 4 wall with windows, 5 corrugated steel, 6 ice,
## 7 dark plates with strips of light, 8 brick, 9 dead glass, 10 a living leaf (alpha = how far the wind moves it), 11 soil.

## sky = [high, middle, low], sun = [colour, strength, height in degrees, turn], amb = [from above, from below], fog = [colour, density]
const ZONES := [
	{"sky": ["2c5468", "9c8a6c", "f2b670"], "sun": ["ffc88a", 1.55, 21.0, -2.5], "amb": ["62748a", "4c3626"], "fog": ["c98f56", 0.0043], "cloud": 0.62,
		"dirt": ["7a5636", "a47a4c"], "road": "3c3834", "wall": ["8a7a68", "6f665c", "96826a", "5e564e"], "glow": "ffa040", "wet": ["2a2420", 0.0], "bits": ["c9a070", 0.5, 0.3, 0.10]},
	{"sky": ["173c4c", "4f8478", "d6d290"], "sun": ["fff0ac", 1.25, 34.0, 2.2], "amb": ["4e7484", "2e3a28"], "fog": ["8a9c74", 0.0056], "cloud": 0.85,
		"dirt": ["4a4c38", "6c6a4a"], "road": "33362f", "wall": ["5f6d64", "6b6352", "4c5a56", "73705c"], "glow": "9dff4a", "wet": ["58b020", 1.0], "bits": ["c4e89a", 0.2, 0.9, 0.05]},
	{"sky": ["12121e", "4e2226", "e0601e"], "sun": ["ffa868", 1.15, 15.0, 0.7], "amb": ["4c4a62", "5e2614"], "fog": ["6e2c1c", 0.0054], "cloud": 0.95,
		"dirt": ["241e1c", "443a36"], "road": "1c1a1a", "wall": ["4a423e", "3a3432", "5a4a40", "2e2a2a"], "glow": "ff6a1c", "wet": ["ff4a08", 2.0], "bits": ["ff8a3a", 1.6, -0.7, 0.07]},
	{"sky": ["3a5c86", "8fb0cc", "eadfd4"], "sun": ["ffdcb0", 1.42, 19.0, 2.7], "amb": ["7f9cc8", "7d8a9a"], "fog": ["c2d0de", 0.0050], "cloud": 0.45,
		"dirt": ["b4c2d0", "e6edf3"], "road": "78828e", "wall": ["6c7682", "808a94", "5a646e", "949ca4"], "glow": "7fd4ff", "wet": ["8fc8e8", 0.6], "bits": ["ffffff", 0.9, 0.9, 0.07]},
	{"sky": ["060a18", "161c42", "5c2c66"], "sun": ["9ab0ff", 0.85, 42.0, -0.8], "amb": ["39406a", "4a2440"], "fog": ["241f46", 0.0048], "cloud": 0.6,
		"dirt": ["1c1e28", "343848"], "road": "14161e", "wall": ["2c303e", "3a3f50", "23262f", "424656"], "glow": "33e0ff", "wet": ["ff5a1c", 1.4], "bits": ["7fe8ff", 1.2, -0.2, 0.05]},
]
## Skull mode: any zone on a neon midnight.
const NEON := {"sky": ["06030c", "14082a", "4a0f5a"], "sun": ["b48cff", 0.55, 40.0, -2.2], "amb": ["3a2c5c", "2a0f34"], "fog": ["200a34", 0.0052], "cloud": 0.6,
	"dirt": ["120e1c", "251c36"], "road": "0c0a14", "glow": "39ff88", "wet": ["39ff88", 1.2], "bits": ["39ff88", 1.3, -0.3, 0.05]}

## Without night vision there is only this: a moon behind clouds.
const NIGHT := {"sky": ["04060c", "080c16", "0e1422"], "sun": ["8ea6e0", 0.10, 38.0, -2.2], "amb": ["262d3c", "14161e"], "fog": ["080b12", 0.0085], "cloud": 0.75}

static func of(zone: int, skin: String, night: bool = false) -> Dictionary:
	var l: Dictionary = ZONES[zone].duplicate(true)
	if skin == "voodoo":
		for k in NEON:
			l[k] = NEON[k]
		l.wall = l.wall.map(func(c): return Color(c).lerp(Color("1a1428"), 0.72).to_html(false))
	l["night"] = night
	l["zone"] = zone
	if night:
		for k in NIGHT:
			l[k] = NIGHT[k]
		l.wet = [l.wet[0], float(l.wet[1]) * 0.22]
		l.bits = [l.bits[0], float(l.bits[1]) * 0.25, l.bits[2], l.bits[3]]
	l.neon = skin == "voodoo"
	return l

static func sun_dir(l: Dictionary) -> Vector3:
	var up := deg_to_rad(l.sun[2])
	return Vector3(cos(up) * sin(l.sun[3]), sin(up), cos(up) * cos(l.sun[3])).normalized()

# ================================================================ shaders

const HEAD := """
uniform vec3 sun_dir = vec3(0.4, 0.5, 0.3);
uniform vec3 sun_col : source_color = vec3(1.0);
uniform float sun_k = 1.0;
uniform vec3 amb_up : source_color = vec3(0.5);
uniform vec3 amb_low : source_color = vec3(0.3);
uniform vec3 fog_col : source_color = vec3(0.6);
uniform float fog_k = 0.005;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
float h1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float haze(float d) { return 1.0 - exp(-pow(d * fog_k, 1.35)); }
vec3 haze_col(vec3 dir) {
	float s = max(dot(dir, sun_dir), 0.0);
	return fog_col * (0.88 + 0.12 * s) + sun_col * pow(s, 6.0) * 0.28 * sun_k;
}
"""

## The end of every shader: col, glow, n (world), rough, metal, shade must be set by then.
const TAIL_FLAT := """
	vec3 vdir = normalize(CAMERA_POSITION_WORLD - at);
	float nl = max(dot(n, sun_dir), 0.0) * shade;
	vec3 amb = mix(amb_low, amb_up, n.y * 0.5 + 0.5);
	vec3 c = col * (amb * occ + sun_col * sun_k * nl);
	vec3 hv = normalize(sun_dir + vdir);
	float sp = pow(max(dot(n, hv), 0.0), mix(140.0, 7.0, rough)) * (1.0 - rough) * (0.35 + 1.6 * metal);
	c += sun_col * sun_k * sp * shade;
	float rim = pow(1.0 - max(dot(n, vdir), 0.0), 3.0);
	c += amb_up * rim * (0.10 + 0.35 * metal) * occ;
	c += mix(amb_low * 0.35, amb_up * 1.25, smoothstep(-0.25, 0.45, reflect(-vdir, n).y)) * metal * (1.0 - rough) * occ * 0.55;
	float f = haze(length(CAMERA_POSITION_WORLD - at));
	ALBEDO = mix(c + glow, haze_col(-vdir), f);
"""
const TAIL_LIT := """
	vec3 vdir = normalize(CAMERA_POSITION_WORLD - at);
	float f = haze(length(CAMERA_POSITION_WORLD - at));
	vec3 amb = mix(amb_low, amb_up, n.y * 0.5 + 0.5);
	float rim = pow(1.0 - max(dot(n, vdir), 0.0), 3.0);
	glow += mix(amb_low * 0.35, amb_up * 1.25, smoothstep(-0.25, 0.45, reflect(-vdir, n).y)) * metal * (1.0 - rough) * occ * 0.55;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = col * (1.0 - f);
	ROUGHNESS = clamp(rough, 0.08, 1.0);
	METALLIC = metal * 0.35;
	SPECULAR = 0.3 * (1.0 - f);
	EMISSION = (glow + col * amb * occ + amb_up * rim * (0.10 + 0.35 * metal) * occ) * (1.0 - f) + haze_col(-vdir) * f;
"""

## Robots, weapons, wrecks: painted plates with scratches, rust and dirt.
const HULL := """
uniform float hurt = 0.0;             // flashes white-hot when hit
uniform float burnt = 0.0;
uniform float power = 1.0;            // how strongly its lights burn
uniform float ghost = 0.0;            // 1 = nearly not there
uniform float near_cam = 0.0;         // 1 = the arms in front of the camera: no haze
varying vec3 at;
varying vec3 own;
varying vec3 wn;
varying vec3 on;
varying flat vec2 id;
void vertex() {
	id = UV2;
	own = VERTEX;
	on = NORMAL;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}
void fragment() {
	vec3 n = normalize(wn);
	if (!FRONT_FACING) n = -n;
	vec3 a = abs(on);
	vec2 q = a.y > a.x && a.y > a.z ? own.xz : (a.x > a.z ? own.zy : own.xy);
	vec4 big = texture(noise_tex, q * 0.23 + 0.17);
	vec4 fine = texture(noise_tex, q * 1.1);
	float kind = id.x;
	vec3 col = COLOR.rgb;
	float rough = 0.55;
	float metal = 0.45;
	float shade = 1.0;
	float occ = 0.72 + 0.28 * big.r;
	vec3 glow = vec3(0.0);
	float worn = COLOR.a;
	if (kind < 0.5) {
		vec4 tiny = texture(noise_tex, q * 4.3 + 0.4);
		float chip = smoothstep(0.800, 0.822, fine.g * 0.46 + big.r * 0.44 + tiny.g * 0.26 + worn * 0.12);
		float rust = smoothstep(0.50, 0.80, big.b * 0.75 + fine.r * 0.35);
		float pale = 0.22 + 0.78 * smoothstep(0.05, 0.12, dot(col, vec3(0.3333)));   // black paint stays black: less rust, no shine
		col *= 0.80 + 0.40 * big.g;
		col = mix(col, vec3(0.30, 0.115, 0.045) * (0.6 + 0.8 * fine.b), rust * 0.45 * worn * pale);
		col *= 1.0 - 0.35 * smoothstep(0.55, 0.75, fine.b) * worn;
		col *= 0.90 + 0.20 * tiny.g;
		vec2 pg = q / vec2(0.62, 0.46) + 0.5 * h1(vec2(id.y, 2.0));
		vec2 pf = abs(fract(pg) - 0.5);
		vec2 pw = fwidth(pg);
		float near_ = clamp(1.0 - max(pw.x, pw.y) * 9.0, 0.0, 1.0);          // gone before it would flicker
		float seam = max(smoothstep(0.490 - pw.x, 0.497, pf.x), smoothstep(0.487 - pw.y, 0.496, pf.y)) * near_;
		float rivet = smoothstep(0.030, 0.018, length((pf - vec2(0.43, 0.41)) * vec2(1.0, 0.75))) * near_;
		col *= (0.93 + 0.14 * h1(floor(pg + 0.5) + id.y)) * (1.0 - 0.55 * seam);
		col = mix(col, vec3(0.33, 0.32, 0.31), chip * 0.75 * pale);
		col = mix(col, col * 1.5 + 0.03, rivet * 0.6);
		rough = mix(mix(0.93, 0.62, pale), 0.36, chip * pale);
		metal = mix(0.16 * pale, 0.9, chip * pale);
	} else if (kind < 1.5) {
		col *= 0.65 + 0.7 * fine.g;
		rough = 0.40 + 0.25 * big.g;
		metal = 0.85;
	} else if (kind < 2.5) {
		glow = col * col * (2.1 * power + 0.1);
		col *= 0.25;
	} else {                                             // warning stripes: the colour and black
		float st = step(0.5, fract((q.x + q.y) * 3.1));
		float off = smoothstep(0.60, 0.68, fine.g * 0.6 + big.r * 0.45);
		col = mix(mix(vec3(0.03), col, st), vec3(0.20, 0.17, 0.15), off * 0.8);
		rough = 0.7;
		metal = 0.2;
	}
	if (ghost > 0.01) {                                  // seen through: only its edges and a shimmer are left
		float web = fract(sin(dot(floor(FRAGCOORD.xy * 0.5), vec2(12.99, 78.23))) * 43758.5);
		float edge = pow(1.0 - abs(dot(n, normalize(CAMERA_POSITION_WORLD - at))), 2.5);
		if (web < ghost * (0.93 - 0.5 * edge)) discard;
	}
	col = mix(col, vec3(0.016, 0.014, 0.013) * (0.5 + fine.r), burnt * (0.72 + 0.28 * big.r));
	glow *= 1.0 - burnt;
	glow += vec3(1.0, 0.24, 0.03) * burnt * smoothstep(0.62, 0.74, fine.g) * power * 1.5;
	rough = max(rough, 0.52 * near_cam);
	glow += vec3(1.0, 0.62, 0.32) * hurt * (0.10 + 0.55 * smoothstep(0.35, 0.7, fine.g));
"""

## Buildings and everything that stands still.
const CITY := """
uniform vec3 lamp : source_color = vec3(1.0, 0.6, 0.2);
uniform vec3 dust : source_color = vec3(0.6, 0.45, 0.3);
uniform float snow = 0.0;
uniform float neon = 0.0;
varying vec3 at;
varying vec3 wn;
varying flat vec2 id;
void vertex() {
	id = UV2;
	if (UV2.x > 9.5 && UV2.x < 10.5) {
		vec2 gust = vec2(sin(TIME * 1.7 + VERTEX.x * 0.35 + VERTEX.z * 0.21), cos(TIME * 1.3 + VERTEX.z * 0.4)) + 0.4 * sin(TIME * 4.1 + VERTEX.x * 2.0);
		VERTEX.xz += gust * COLOR.a * 0.055;
	}
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}
void fragment() {
	vec3 n = normalize(wn);
	vec3 a = abs(n);
	vec2 q = a.y > 0.6 ? at.xz : (a.x > a.z ? at.zy : at.xy);
	vec4 big = texture(noise_tex, q * 0.031);
	vec4 mid = texture(noise_tex, q * 0.13);
	vec4 fine = texture(noise_tex, q * 0.61);
	float kind = id.x;
	vec3 col = COLOR.rgb;
	float rough = 0.92;
	float metal = 0.0;
	float shade = 1.0;
	float wall = 1.0 - smoothstep(0.4, 0.7, a.y);
	float occ = mix(1.0, 0.45 + 0.55 * smoothstep(0.0, 5.0, at.y), wall);
	vec3 glow = vec3(0.0);
	float streak = texture(noise_tex, vec2(q.x * 0.21, q.y * 0.012)).r;
	if (kind > 3.5 && kind < 4.5 && wall > 0.5) {
		// floors of 3.6 m, bays of 3.2 m: most of the glass is gone
		vec2 g = UV / vec2(3.2, 3.6);
		vec2 cell = floor(g);
		vec2 f = fract(g);
		float r = h1(cell + id.y);
		float r2 = h1(cell * 1.7 + id.y + 4.0);
		float half_w = 0.27 + 0.09 * h1(vec2(id.y, 3.0));
		vec2 e = vec2(half_w, 0.30) - abs(f - vec2(0.5, 0.52));
		float rag = (mid.g - 0.45) * 0.5 * step(0.80, r2) * step(r2, 0.96);         // some openings are blown wide
		float open_ = smoothstep(0.0, 0.025, min(e.x, e.y) + rag);
		float hole = smoothstep(0.80, 0.83, big.g * 0.74 + mid.r * 0.42);
		float deep = max(open_, hole);
		// a floor slab and a back wall seen through the hole
		vec3 vd = normalize(at - CAMERA_POSITION_WORLD);
		float into = clamp((f.y - 0.5) * 1.6 - vd.y * 1.2 + 0.4, 0.0, 1.0);
		vec3 inside = COLOR.rgb * mix(vec3(0.035), vec3(0.15), into * mid.b);
		float slab = smoothstep(0.045, 0.02, abs(f.y - 0.02)) + smoothstep(0.045, 0.02, abs(f.y - 0.98));
		col *= 0.72 + 0.5 * mid.g;
		col = mix(col, col * 1.35, slab * 0.6);
		col *= mix(1.0, 0.62, smoothstep(0.10, 0.0, abs(min(e.x, e.y) + rag)) * (1.0 - deep));   // soot round the openings
		float glass = open_ * (1.0 - hole) * step(0.72, r);
		float cut = step(0.35 + 0.5 * h1(cell + 9.0), f.x * 0.7 + f.y * 0.6);
		col = mix(col, inside, deep);
		col = mix(col, vec3(0.07, 0.09, 0.10), glass * cut * 0.9);
		rough = mix(rough, 0.22, glass * cut);
		metal = glass * cut * 0.35;
		float lit = step(0.988, r2) * open_ * (1.0 - hole);
		glow += lamp * lit * (0.10 + 0.5 * f.y * mid.b);
		glow += lamp * neon * smoothstep(0.03, 0.0, abs(min(e.x, e.y))) * step(0.55, r) * 0.7 * (1.0 - hole);
	} else if (kind > 4.5 && kind < 5.5) {
		float rib = sin(UV.x * 14.0);
		col *= 0.72 + 0.22 * rib;
		n = normalize(n + (a.x > a.z ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0)) * cos(UV.x * 14.0) * 0.35 * wall);
		float rust = smoothstep(0.44, 0.66, mid.r * 0.55 + streak * 0.6);
		col = mix(col, vec3(0.24, 0.10, 0.045) * (0.5 + fine.g), rust * 0.8);
		rough = 0.6 + 0.3 * rust;
		metal = 0.4 * (1.0 - rust);
	} else if (kind > 5.5 && kind < 6.5) {
		float layer = texture(noise_tex, vec2(q.x * 0.02, at.y * 0.23 + mid.r * 0.10)).g;
		float deep = 1.0 - smoothstep(0.15, 0.65, n.y);
		col = mix(col, vec3(0.16, 0.42, 0.66), deep * (0.30 + 0.55 * smoothstep(0.38, 0.62, layer)));
		col = mix(col, vec3(0.05, 0.20, 0.40), deep * smoothstep(0.030, 0.0, abs(mid.b - 0.5 + (fine.r - 0.5) * 0.10)) * 0.55);
		col *= 0.84 + 0.30 * fine.g;
		glow += vec3(0.05, 0.16, 0.24) * deep * smoothstep(0.5, 0.75, big.r);
		rough = mix(0.80, 0.20, deep);
		metal = 0.35 * deep;
	} else if (kind > 6.5 && kind < 7.5) {
		vec2 g = UV / vec2(4.0, 2.6);
		vec2 f = abs(fract(g) - 0.5);
		vec2 aa = fwidth(g) + 0.003;
		float seam = max(smoothstep(0.485 - aa.x, 0.495, f.x), smoothstep(0.475 - aa.y, 0.49, f.y));
		float c_no = floor(g.x + 0.5);
		float strip = smoothstep(0.482 - aa.x, 0.493, f.x) * step(0.70, h1(vec2(c_no, id.y)));
		float run = fract(at.y * 0.045 - TIME * (0.10 + 0.12 * h1(vec2(c_no, id.y + 3.0))) + h1(vec2(c_no, 7.0)));
		float gap = step(0.22, h1(vec2(floor(g.y), c_no + id.y)));
		vec2 slot = abs(fract(g * vec2(2.0, 3.0)) - 0.5);
		float eye_ = step(0.955, h1(floor(g * vec2(2.0, 3.0)) + id.y * 1.3)) * step(slot.x, 0.30) * step(slot.y, 0.10);
		col *= (0.62 + 0.62 * h1(floor(g) + id.y)) * (0.72 + 0.5 * fine.g);
		col *= 1.0 - 0.6 * seam;
		vec2 vent = fract(g * vec2(1.0, 9.0));
		float grille = step(0.86, h1(floor(g) + id.y * 2.1)) * step(f.x, 0.34) * step(f.y, 0.36);
		col *= 1.0 - 0.55 * grille * step(0.5, vent.y);
		glow += lamp * wall * (strip * gap * (0.28 + 1.5 * pow(run, 7.0)));
		glow += vec3(1.0, 0.42, 0.14) * eye_ * wall * 1.1;
		rough = 0.42;
		metal = 0.7;
	} else if (kind > 10.5) {
		col *= 0.55 + 0.9 * fine.g;
		occ = 1.0;
	} else if (kind > 9.5) {
		col *= 0.86 + 0.14 * smoothstep(0.0, 0.5, abs(UV.x));                       // a rib down the middle
		float back = max(dot(-normalize(CAMERA_POSITION_WORLD - at), sun_dir), 0.0);
		glow = col * (0.10 + 0.40 * pow(back, 3.0)) + col * step(0.45, col.r - col.g) * 0.16;    // light comes through it
		rough = 0.75;
		occ = 1.0;
	} else if (kind > 8.5) {
		float cut = step(0.45 + 0.4 * h1(vec2(id.y, floor(at.x + at.z))), fract(UV.x * 0.45) * 0.7 + fract(UV.y * 0.6) * 0.6);
		col = mix(vec3(0.012, 0.014, 0.016), vec3(0.05, 0.07, 0.08), cut);
		rough = mix(0.95, 0.25, cut);
		metal = 0.35 * cut;
	} else if (kind > 7.5) {
		vec2 g = UV / vec2(0.62, 0.26);
		g.x += 0.5 * step(0.5, fract(g.y * 0.5));
		vec2 f = abs(fract(g) - 0.5);
		float fade = clamp(1.0 - fwidth(g.x) * 1.4, 0.0, 1.0);
		col *= 1.0 - 0.35 * fade * max(smoothstep(0.42, 0.49, f.x), smoothstep(0.36, 0.48, f.y));
		col *= mix(1.0, 0.75 + 0.5 * h1(floor(g)), fade);
	} else if (kind > 1.5 && kind < 2.5) {
		glow = col * 2.6;
		col *= 0.2;
	} else if (kind < 1.5) {
		float rust = smoothstep(0.45, 0.7, mid.r * 0.7 + fine.b * 0.35);
		col *= 0.75 + 0.5 * fine.g;
		col = mix(col, vec3(0.25, 0.10, 0.04), rust * 0.6);
		rough = 0.5;
		metal = 0.6 * (1.0 - rust);
	} else {
		col *= 0.70 + 0.36 * mid.g + 0.24 * fine.r;
		vec2 g = (wall > 0.5 ? UV : q) / vec2(3.0, 2.4);
		vec2 f = abs(fract(g) - 0.5);
		vec2 aa = fwidth(g) + 0.002;
		float fade = clamp(1.0 - max(aa.x, aa.y) * 6.0, 0.0, 1.0) * wall;
		float seam = max(smoothstep(0.488 - aa.x, 0.496, f.x), smoothstep(0.485 - aa.y, 0.495, f.y));
		float hole = smoothstep(0.022, 0.014, length((f - vec2(0.30, 0.28)) * vec2(1.0, 0.8)));
		col *= mix(1.0, (0.90 + 0.20 * h1(floor(g) + id.y)) * (1.0 - 0.45 * seam) * (1.0 - 0.6 * hole), fade);
		float crack = smoothstep(0.012, 0.0, abs(mid.b - 0.5 + (fine.g - 0.5) * 0.06)) * smoothstep(0.56, 0.70, big.r);
		float spall = smoothstep(0.655, 0.675, big.g * 0.5 + mid.r * 0.3 + fine.g * 0.22) * wall;      // the face has come off
		col = mix(col, col * vec3(0.66, 0.60, 0.55), spall);
		col *= 1.0 - 0.55 * crack;
	}
	col *= 1.0 - 0.42 * wall * smoothstep(0.42, 0.72, streak) * (1.0 - neon) * step(kind, 9.5);
	float dusty = step(kind, 8.5);
	float low = wall * smoothstep(4.5 + 3.0 * mid.r, 0.0, at.y) * dusty;
	float flat_ = smoothstep(0.55, 0.85, n.y + (mid.r - 0.5) * 0.3) * dusty;
	col = mix(col, dust * (0.7 + 0.5 * mid.g), max(low * 0.55, flat_ * mix(0.55, 0.96, snow)));
	glow *= 1.0 - flat_ * 0.8 * step(kind, 1.5);
"""

## The ground. `plan` = the battlefield from above: r light, g road, b scorched.
const GROUND := """
uniform sampler2D plan : filter_linear_mipmap, repeat_disable;
uniform vec3 dirt_a : source_color;
uniform vec3 dirt_b : source_color;
uniform vec3 road_col : source_color;
uniform vec3 pool_col : source_color;
uniform float pool = 0.0;              // how much the puddles glow (over 1.5: cracks of fire)
uniform float use_shade = 1.0;
uniform float neon = 0.0;
varying vec3 at;
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 n = vec3(0.0, 1.0, 0.0);
	float d = length(CAMERA_POSITION_WORLD - at);
	vec4 far_ = texture(noise_tex, at.xz * 0.011);
	vec4 mid = texture(noise_tex, at.xz * 0.073);
	vec4 fine = texture(noise_tex, at.xz * 0.47);
	vec2 uv = at.xz / 384.0 + 0.5;
	vec3 pl = texture(plan, uv).rgb;
	float inside = step(abs(uv.x - 0.5), 0.5) * step(abs(uv.y - 0.5), 0.5);
	pl = mix(vec3(1.0, 0.0, 0.0), pl, inside);
	float close_ = exp(-d * 0.022);
	float by_foot = exp(-d * 0.075);
	vec4 grit = texture(noise_tex, at.xz * 2.3 + 0.13);
	float lift = 0.0;
	lift = texture(noise_tex, at.xz * 0.47 + sun_dir.xz * 0.012).g - fine.g; //+
	vec3 col = mix(dirt_a, dirt_b, clamp(mid.r * 0.75 + far_.g * 0.6 - 0.18, 0.0, 1.0));
	col *= mix(1.0, 0.66 + 0.68 * fine.g, 0.35 + 0.65 * close_);
	float peb = smoothstep(0.66, 0.74, texture(noise_tex, at.zx * 1.37 + 0.3).b) * close_; //+
	col = mix(col, col * 1.3, peb * 0.35); //+
	col *= 1.0 + (grit.g - 0.5) * 0.75 * by_foot;
	col *= 1.0 - clamp(lift * 3.2, -0.45, 0.45) * close_;
	float wheel = smoothstep(0.55, 0.0, abs(abs(abs(fract(at.x / 36.0 + 0.5) - 0.5) * 36.0 - 2.4) - 0.5) - 0.18) * step(0.45, far_.b);
	col *= 1.0 - 0.16 * wheel * close_;
	// the streets: asphalt broken up by dirt, cracks, what is left of the lines
	float broken = smoothstep(0.54, 0.66, mid.g * 0.65 + fine.r * 0.25 + far_.r * 0.22);
	float road = pl.g * (1.0 - 0.85 * broken) * 0.94;
	float town = step(max(abs(at.x), abs(at.z)), 150.0);
	vec3 tar = road_col * (0.72 + 0.5 * fine.b) * (1.0 + (grit.g - 0.5) * 0.9 * by_foot);
	tar *= mix(1.0, 0.62, step(0.60, h1(floor(at.xz / vec2(5.5, 7.0)))) * smoothstep(0.35, 0.55, mid.r));       // patched
	float crack = smoothstep(0.014, 0.0, abs(mid.b - 0.5 + (fine.g - 0.5) * 0.05)) + smoothstep(0.012, 0.0, abs(fine.r - 0.5)) * close_ * 0.6;
	tar *= 1.0 - 0.55 * clamp(crack, 0.0, 1.0);
	vec2 lane = abs(fract(at.xz / 36.0 + 0.5) - 0.5) * 36.0;
	vec2 dash_ = step(0.45, fract(at.zx / 7.0));
	float line = max(smoothstep(0.17, 0.12, lane.x) * dash_.x * step(8.0, lane.y), smoothstep(0.17, 0.12, lane.y) * dash_.y * step(8.0, lane.x));
	vec2 zebra = step(8.0, lane.yx) * step(lane.yx, vec2(10.6)) * step(lane.xy, vec2(5.0)) * step(0.5, fract(at.xz / 1.3));
	line = max(line, max(zebra.x, zebra.y) * town);
	tar = mix(tar, vec3(0.62, 0.56, 0.40), line * 0.6 * smoothstep(0.35, 0.6, fine.g + 0.2));
	float edge = min(lane.x, lane.y);
	float walk = smoothstep(5.55, 5.65, edge) * (1.0 - smoothstep(7.9, 8.0, edge)) * town * (1.0 - 0.9 * smoothstep(0.52, 0.62, mid.r * 0.6 + fine.b * 0.42));
	vec2 slab = abs(fract(at.xz / 1.15) - 0.5);
	float joint = smoothstep(0.44, 0.49, max(slab.x, slab.y)) * by_foot;
	vec3 stone = mix(road_col, dirt_b, 0.45) * (0.92 + 0.34 * h1(floor(at.xz / 1.15))) * (1.0 - 0.45 * joint) * (0.75 + 0.5 * fine.b);
	col = mix(col, stone, walk * 0.85);
	col = mix(col, tar, clamp(road, 0.0, 1.0));
	col = mix(col, col * 0.22, pl.b);
	float rough = 0.93;
	float metal = 0.0;
	vec3 glow = vec3(0.0);
	float shade = mix(1.0, pl.r, use_shade);
	float occ = mix(0.55, 1.0, pl.r);
	if (pool > 1.5) {
		float vein = smoothstep(0.034, 0.0, abs(mid.b * 0.6 + far_.b * 0.4 - 0.5)) * smoothstep(0.48, 0.62, far_.r);
		vein *= 0.55 + 0.9 * smoothstep(0.35, 0.65, fine.g);
		glow = mix(pool_col, vec3(1.0, 0.62, 0.16), vein * vein * 0.6) * vein * (1.5 + 0.6 * sin(TIME * 0.9 + at.x * 0.2)) * (1.0 - 0.8 * pl.g) * inside;
		col *= 1.0 - 0.7 * smoothstep(0.12, 0.0, abs(mid.b * 0.6 + far_.b * 0.4 - 0.5)) * smoothstep(0.44, 0.6, far_.r);
	} else if (pool > 0.01) {
		float pw = far_.r * 0.7 + mid.r * 0.36;
		float wet = smoothstep(0.69, 0.71, pw + (fine.g - 0.5) * 0.03) * inside;
		vec3 v = normalize(at - CAMERA_POSITION_WORLD);
		vec2 rip = (texture(noise_tex, at.xz * 0.21 + TIME * 0.018).rg - 0.5) * 0.12;
		n = normalize(mix(n, vec3(rip.x, 1.0, rip.y), wet));
		float mirror = pow(1.0 - clamp(-v.y, 0.0, 1.0), 3.0);
		vec3 pc = mix(pool_col * (0.06 + 0.16 * texture(noise_tex, at.xz * 0.05 + TIME * 0.006).g), haze_col(reflect(v, n)) * 0.55, clamp(mirror * 1.1 + 0.04, 0.0, 0.85));
		pc *= mix(1.0, 0.30, step(1.05, pool));                                // the Foundry: oil, not water
		col = mix(col, pc, wet * 0.95);
		glow = pool_col * pool * (0.16 * smoothstep(0.645, 0.695, pw) * smoothstep(0.755, 0.70, pw) + 0.03 * wet) * inside;
		rough = mix(rough, 0.10, wet);
		metal = wet * mix(0.8, 0.15, step(1.05, pool));
	}
	vec2 net = abs(fract(at.xz / 6.0) - 0.5) * 6.0;
	glow += pool_col * neon * (smoothstep(0.06, 0.0, net.x) + smoothstep(0.06, 0.0, net.y)) * 0.22 * exp(-d * 0.03);
"""

## The canal: dark water that mirrors the haze, or slag that glows.
const WATER := """
uniform vec3 deep : source_color = vec3(0.05, 0.09, 0.09);
uniform float hot = 0.0;
varying vec3 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec4 a = texture(noise_tex, at.xz * vec2(0.035, 0.09) + vec2(TIME * 0.012, TIME * 0.004));
	vec4 b = texture(noise_tex, at.xz * vec2(0.11, 0.19) - vec2(TIME * 0.02, 0.0));
	vec2 rip = (a.rg + b.gb - 1.0) * 0.22;
	vec3 n = normalize(vec3(rip.x, 1.0, rip.y));
	vec3 v = normalize(at - CAMERA_POSITION_WORLD);
	float mirror = pow(1.0 - clamp(dot(-v, n), 0.0, 1.0), 3.0);
	vec3 col = mix(deep * (0.6 + 0.8 * a.r), haze_col(reflect(v, n)) * 0.75, clamp(mirror * 0.95 + 0.05, 0.0, 0.9));
	float foam = smoothstep(0.66, 0.72, b.g * 0.6 + a.g * 0.45);
	col = mix(col, amb_up * 1.3, foam * 0.25 * (1.0 - hot));
	float crust = smoothstep(0.42, 0.62, a.r * 0.65 + b.r * 0.40);
	vec3 glow = mix(vec3(0.0), mix(vec3(2.2, 0.55, 0.06), vec3(0.16, 0.02, 0.0), crust), hot);
	col = mix(col, vec3(0.03), hot);
	float rough = 0.12;
	float metal = 0.6 * (1.0 - hot);
	float shade = 1.0;
	float occ = 1.0;
"""

## The bubble of an Umbrella.
const DOME := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 col : source_color = vec3(0.3, 0.8, 1.0);
uniform float full = 1.0;
uniform float hit = 0.0;
varying vec3 at;
varying vec3 wn;
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	float e = 1.0 - abs(dot(normalize(wn), normalize(CAMERA_POSITION_WORLD - at)));
	vec2 h = vec2(UV.x * 40.0, UV.y * 20.0);
	h.x += 0.5 * step(0.5, fract(h.y * 0.5));
	vec2 f = abs(fract(h) - 0.5);
	float web = smoothstep(0.42, 0.49, max(f.x, f.y));
	ALBEDO = col * (pow(e, 2.5) * 0.9 + web * (0.10 + 0.6 * hit) + 0.03 + hit * 0.25) * (0.35 + 0.65 * full);
}
"""

## The light under a street lamp: a cone in the air (UV2.x 0) and a pool on the ground (1).
const GLOW := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 lamp : source_color = vec3(1.0, 0.8, 0.5);
uniform float strong = 1.0;
varying float far;
void vertex() {
	far = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}
void fragment() {
	float a;
	if (UV2.x > 0.5) {
		float r = length(UV * 2.0 - 1.0);
		a = pow(max(1.0 - r, 0.0), 1.6) * 0.55;
	} else {
		float rim = abs(dot(normalize(NORMAL), normalize(VIEW)));
		a = pow(1.0 - UV.y, 1.5) * rim * rim * 0.34;
	}
	a *= smoothstep(1.0, 6.0, far) * exp(-far * 0.011) * strong;
	ALBEDO = lamp * a;
}
"""

const SKY := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform vec3 high : source_color;
uniform vec3 middle : source_color;
uniform vec3 low : source_color;
uniform float cloudy = 0.5;
uniform float stars = 0.0;
uniform vec3 storm : source_color = vec3(0.0);
uniform float aurora = 0.0;
HEAD
varying vec3 dir;
void vertex() { dir = VERTEX; }
void fragment() {
	vec3 d = normalize(dir);
	float y = max(d.y, 0.0);
	vec3 c = mix(low, middle, smoothstep(0.0, 0.24, y));
	c = mix(c, high, smoothstep(0.16, 0.75, y));
	float s = max(dot(d, sun_dir), 0.0);
	c += sun_col * (pow(s, 5.0) * 0.28 + pow(s, 60.0) * 0.55) * sun_k;
	c += sun_col * smoothstep(0.99935, 0.99955, s) * 2.2 * sun_k;
	vec2 q = d.xz / (y + 0.16);
	float a = texture(noise_tex, q * 0.045 + TIME * 0.0011).r * 0.62 + texture(noise_tex, q * 0.13 - TIME * 0.0016).g * 0.38;
	float b = texture(noise_tex, q * 0.045 + sun_dir.xz * 0.02 + TIME * 0.0011).r * 0.62 + texture(noise_tex, q * 0.13 - TIME * 0.0016).g * 0.38;
	float cl = smoothstep(0.62 - cloudy * 0.30, 0.86 - cloudy * 0.22, a) * smoothstep(0.02, 0.16, y);
	vec3 cc = mix(middle * 0.52, low * 0.9 + sun_col * 0.30 * sun_k, clamp((a - b) * 5.0 + 0.38, 0.0, 1.0));
	c = mix(c, cc, cl * 0.85);
	if (storm.r > 0.01) {                                // sheet lightning: a part of the clouds lights up from inside, softly
		float no = floor(TIME / 6.0);
		float t = fract(TIME / 6.0) * 6.0 - 1.5 - 3.0 * h1(vec2(no, 3.0));
		float on = smoothstep(0.0, 0.12, t) * exp(-max(t, 0.0) * 2.6) * (0.7 + 0.3 * sin(t * 26.0));
		float az = h1(vec2(no, 7.0)) * 6.283;
		float near_ = pow(max(dot(d, normalize(vec3(cos(az), 0.35, sin(az)))), 0.0), 9.0);
		c += storm * on * near_ * (0.35 + 0.65 * cl) * (0.5 + 1.3 * b);
	}
	if (aurora > 0.01) {                               // curtains of light over the ice
		vec2 w = d.xz / (y + 0.30);
		float bend = texture(noise_tex, vec2(w.x * 0.10 + TIME * 0.002, w.y * 0.03)).r;
		float band = w.y * 0.55 + (bend - 0.5) * 2.4;
		float fold = pow(max(1.0 - abs(fract(band) - 0.5) * 2.6, 0.0), 2.5);
		float ray = 0.55 + 0.45 * texture(noise_tex, vec2(w.x * 0.9 + bend, 0.3 + TIME * 0.004)).g;
		c += mix(vec3(0.10, 0.85, 0.50), vec3(0.45, 0.25, 0.90), smoothstep(0.25, 0.75, y)) * fold * ray * aurora * smoothstep(0.06, 0.25, y) * (1.0 - cl * 0.7);
	}
	c += vec3(0.8, 0.9, 1.0) * stars * step(0.9982, h1(floor(q * 170.0))) * (1.0 - cl) * smoothstep(0.1, 0.4, y);
	c = mix(c, haze_col(d), exp(-y * 13.0));
	ALBEDO = c;
}
"""

## One draw call for all smoke, fire, sparks, tracers and rings. INSTANCE_CUSTOM = (kind, age 0..1, seed, strength).
const PUFF := """
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
HEAD
varying flat vec4 k;
varying vec4 tint;
varying float dist;
void vertex() {
	k = INSTANCE_CUSTOM;
	tint = COLOR;
	dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float age = k.y;
	vec3 add = vec3(0.0);
	vec3 col = tint.rgb;
	float al = 0.0;
	if (k.x < 0.5) {                                  // smoke, dust
		float no = texture(noise_tex, UV * 0.42 + vec2(k.z, k.z * 7.3) + vec2(0.0, age * 0.05)).r;
		float no2 = texture(noise_tex, UV * 0.95 + vec2(k.z * 3.1, k.z)).g;
		float body = smoothstep(1.0, 0.25, r + (0.5 - no) * 0.9 + (0.5 - no2) * 0.35);
		al = body * smoothstep(0.0, 0.10, age) * (1.0 - smoothstep(0.45, 1.0, age)) * tint.a * smoothstep(1.5, 7.0, dist);
		col *= 0.62 + 0.55 * (no2 * 0.6 + 0.5 - p.y * 0.30);
		col = mix(col, haze_col(vec3(0.0, 0.0, 1.0)), haze(dist) * 0.8);
	} else if (k.x < 1.5) {                           // fire
		float no = texture(noise_tex, UV * 0.55 + vec2(k.z, k.z * 5.1 + age * 0.35)).r;
		float no2 = texture(noise_tex, UV * 1.3 + vec2(k.z * 2.0, age * 0.5)).g;
		float body = 1.0 - r * 0.95 + (no - 0.5) * 1.1 + (no2 - 0.5) * 0.45 - age * 0.85;
		float hot = clamp(body * 1.7, 0.0, 1.0) * (1.0 - smoothstep(0.86, 1.0, r)) * smoothstep(0.6, 3.5, dist);
		vec3 f = mix(vec3(0.55, 0.06, 0.01), vec3(1.0, 0.42, 0.06), smoothstep(0.08, 0.42, hot));
		f = mix(f, vec3(1.0, 0.90, 0.62), smoothstep(0.45, 0.95, hot));
		f = mix(f, col * (0.4 + hot), tint.a);
		add = f * smoothstep(0.02, 0.22, hot) * k.w;
		al = smoothstep(0.05, 0.4, hot) * 0.75;
		col = vec3(0.0);
	} else if (k.x < 2.5) {                           // a streak: tracer, spark, beam
		float w = 1.0 - abs(p.y);
		float end = smoothstep(1.0, 0.72, abs(p.x));
		add = (col * w * w * 1.3 + vec3(1.0) * pow(w, 9.0) * 0.8) * end * k.w;
	} else if (k.x < 3.5) {                           // a soft light
		float g = pow(max(1.0 - r, 0.0), 2.2);
		add = (col * g + vec3(1.0) * pow(g, 5.0) * 0.5) * k.w;
	} else if (k.x < 4.5) {                           // a ring that runs over the ground
		float g = smoothstep(0.80, 0.955, r) * smoothstep(1.0, 0.965, r);
		float no = texture(noise_tex, vec2(atan(p.y, p.x) * 0.9, k.z)).r;
		add = col * g * (0.5 + no) * k.w;
	} else if (k.x > 5.5) {                           // the shadow under something
		al = pow(max(1.0 - r, 0.0), 0.8) * k.w;
		col = vec3(0.0);
	} else {                                          // muzzle fire: a star
		float an = atan(p.y, p.x);
		float ray = 0.45 + 0.55 * pow(abs(sin(an * 2.5 + k.z * 6.0)), 3.0);
		float g = max(1.0 - r / ray, 0.0);
		add = (col * g * 1.8 + vec3(1.0, 0.95, 0.8) * pow(g, 2.0) * 1.6) * k.w;
	}
	float fg = haze(dist) * 0.55;
	ALBEDO = col * al + add * (1.0 - fg);
	ALPHA = al;
}
"""

## Dust, rain, embers, snow round the camera: moved by the graphics chip alone.
const BITS := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 col : source_color;
uniform float fall = 0.3;
uniform float strong = 0.5;
uniform vec3 eye;
varying float fade;
void vertex() {
	vec3 s = INSTANCE_CUSTOM.xyz;
	vec3 box = vec3(44.0, 22.0, 44.0);
	vec3 p = s * box + vec3(sin(TIME * 0.5 + s.x * 30.0) * 1.2 + TIME * 1.6, -TIME * fall * (2.0 + 2.0 * s.y), cos(TIME * 0.4 + s.z * 20.0) * 1.2);
	p = mod(p - eye, box) - box * 0.5 + eye;
	vec4 v = VIEW_MATRIX * vec4(p, 1.0);
	fade = smoothstep(1.2, 4.0, -v.z) * smoothstep(22.0, 12.0, -v.z);
	v.xy += VERTEX.xy * (0.5 + s.z);
	POSITION = PROJECTION_MATRIX * v;
}
void fragment() {
	float g = max(1.0 - length(UV * 2.0 - 1.0), 0.0);
	ALBEDO = col * g * g * strong * fade;
}
"""

static var _codes := {}
static func shader(code: String) -> Shader:
	if not _codes.has(code):
		var s := Shader.new()
		s.code = code
		_codes[code] = s
	return _codes[code]

static var plainly := false        # the lowest quality: set by the world before it builds
## body: HULL, CITY, GROUND or WATER. real: the sun is a real light with shadows.
static func surface(body: String, l: Dictionary, real: bool, more: Dictionary = {}) -> ShaderMaterial:
	if plainly:                                            # weak chips: without the lines that end in //+
		body = "\n".join(Array(body.split("\n")).filter(func(x: String): return not x.ends_with("//+")))
	var head := "shader_type spatial;\nrender_mode %s;\n" % ("diffuse_lambert, specular_schlick_ggx, fog_disabled, ambient_light_disabled" if real else "unshaded, fog_disabled, shadows_disabled")
	if body == HULL:
		head = head.replace("fog_disabled", "fog_disabled, cull_disabled")
	var tail := (TAIL_LIT if real else TAIL_FLAT)
	if body == HULL:
		tail = tail.replace("float f = haze(length(CAMERA_POSITION_WORLD - at));", "float f = haze(length(CAMERA_POSITION_WORLD - at)) * (1.0 - near_cam);")
	return _fill(head + HEAD + body + tail + "}\n", l, more)

static func plain(code: String, l: Dictionary, more: Dictionary = {}) -> ShaderMaterial:
	return _fill(code.replace("HEAD", HEAD), l, more)

static func _fill(code: String, l: Dictionary, more: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader(code)
	m.set_shader_parameter("sun_dir", sun_dir(l))
	m.set_shader_parameter("sun_col", Color(l.sun[0]))
	m.set_shader_parameter("sun_k", l.sun[1])
	m.set_shader_parameter("amb_up", Color(l.amb[0]))
	m.set_shader_parameter("amb_low", Color(l.amb[1]))
	m.set_shader_parameter("fog_col", Color(l.fog[0]))
	m.set_shader_parameter("fog_k", l.fog[1])
	m.set_shader_parameter("noise_tex", noise())
	for k in more:
		m.set_shader_parameter(k, more[k])
	return m

## Four kinds of noise in one picture that repeats: r clouds, g grain, b veins, a the same as g.
static var _noise: Texture2D
static func noise() -> Texture2D:
	if _noise != null:
		return _noise
	var px := 256
	var im: Array = []
	for i in 3:
		var n := FastNoiseLite.new()
		n.seed = 11 + i * 7
		n.noise_type = [FastNoiseLite.TYPE_SIMPLEX_SMOOTH, FastNoiseLite.TYPE_VALUE_CUBIC, FastNoiseLite.TYPE_PERLIN][i]
		n.frequency = [0.012, 0.055, 0.02][i]
		n.fractal_octaves = [5, 4, 3][i]
		im.append(n.get_seamless_image(px, px, false, false, 0.15, true))
	var a: PackedByteArray = im[0].get_data()
	var b: PackedByteArray = im[1].get_data()
	var c: PackedByteArray = im[2].get_data()
	var out := PackedByteArray()
	out.resize(px * px * 3)
	for i in px * px:
		out[i * 3] = a[i]
		out[i * 3 + 1] = b[i]
		out[i * 3 + 2] = c[i]
	var all := Image.create_from_data(px, px, false, Image.FORMAT_RGB8, out)
	all.generate_mipmaps()
	_noise = ImageTexture.create_from_image(all)
	return _noise

# ================================================================ shapes

class Maker extends RefCounted:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	var col := Color.GRAY
	var kind := 0.0
	var no := 0.0
	var at := Transform3D.IDENTITY   # where the next shapes go
	var coarse := false              # weak chips: fewer corners on what is round

	func paint(p_col: Color, p_kind: float = 0.0, worn: float = 0.5) -> Maker:
		col = Color(p_col, worn)
		kind = p_kind
		return self

	func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, cc: Color, k: float = -1.0) -> void:
		var m := v.size()
		a = at * a
		b = at * b
		d = at * d
		e = at * e
		var nn := (b - a).cross(d - a).normalized()
		if nn == Vector3.ZERO:
			nn = (d - a).cross(e - a).normalized()
		var w := a.distance_to(b)
		var h := b.distance_to(d)
		v.append_array(PackedVector3Array([a, b, d, e]))
		n.append_array(PackedVector3Array([nn, nn, nn, nn]))
		c.append_array(PackedColorArray([cc, cc, cc, cc]))
		uv.append_array(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]))
		var u := Vector2(kind if k < 0.0 else k, no)
		uv2.append_array(PackedVector2Array([u, u, u, u]))
		idx.append_array(PackedInt32Array([m, m + 2, m + 1, m, m + 3, m + 2]))

	## A plain box; faces: which sides (x- x+ y- y+ z- z+) are drawn.
	func box(o: Vector3, s: Vector3, faces: int = 0b111111) -> void:
		var h := s * 0.5
		var p := []
		for y in [-1, 1]:
			for q in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				p.append(o + Vector3(q[0] * h.x, y * h.y, q[1] * h.z))
		if faces & 16:
			quad(p[1], p[0], p[4], p[5], col)        # -z
		if faces & 32:
			quad(p[3], p[2], p[6], p[7], col)        # +z
		if faces & 1:
			quad(p[0], p[3], p[7], p[4], col)        # -x
		if faces & 2:
			quad(p[2], p[1], p[5], p[6], col)        # +x
		if faces & 8:
			quad(p[7], p[6], p[5], p[4], col)        # +y
		if faces & 4:
			quad(p[0], p[1], p[2], p[3], col)        # -y

	## An armor plate: a box with cut edges (they shine: worn to the metal). top = how much smaller its upper side is.
	func plate(o: Vector3, s: Vector3, cut: float = 0.06, top: Vector2 = Vector2.ONE, lean: Vector2 = Vector2.ZERO) -> void:
		var h := s * 0.5
		cut = minf(cut, minf(h.x, minf(h.y, h.z)) * 0.7)
		var edge := Color(col.lerp(Color(0.62, 0.60, 0.56), 0.42 if kind < 1.5 else 0.0), 1.0)
		# every corner of the box becomes three points, one on each face
		var q := {}
		for sx in [-1, 1]:
			for sy in [-1, 1]:
				for sz in [-1, 1]:
					var k := Vector2.ONE if sy < 0 else top
					var off := Vector3.ZERO if sy < 0 else Vector3(lean.x, 0, lean.y)
					var full := Vector3(sx * h.x * k.x, sy * h.y, sz * h.z * k.y) + off + o
					var ix := Vector3(-sx * cut, 0, 0)
					var iy := Vector3(0, -sy * cut, 0)
					var iz := Vector3(0, 0, -sz * cut)
					q[Vector3i(sx, sy, sz)] = [full + iy + iz, full + ix + iz, full + ix + iy]
		var g := func(x: int, y: int, z: int, f: int) -> Vector3: return q[Vector3i(x, y, z)][f]
		# faces
		quad(g.call(-1, -1, -1, 0), g.call(-1, -1, 1, 0), g.call(-1, 1, 1, 0), g.call(-1, 1, -1, 0), col)
		quad(g.call(1, -1, 1, 0), g.call(1, -1, -1, 0), g.call(1, 1, -1, 0), g.call(1, 1, 1, 0), col)
		quad(g.call(-1, 1, 1, 1), g.call(1, 1, 1, 1), g.call(1, 1, -1, 1), g.call(-1, 1, -1, 1), col)
		quad(g.call(-1, -1, -1, 1), g.call(1, -1, -1, 1), g.call(1, -1, 1, 1), g.call(-1, -1, 1, 1), col)
		quad(g.call(1, -1, -1, 2), g.call(-1, -1, -1, 2), g.call(-1, 1, -1, 2), g.call(1, 1, -1, 2), col)
		quad(g.call(-1, -1, 1, 2), g.call(1, -1, 1, 2), g.call(1, 1, 1, 2), g.call(-1, 1, 1, 2), col)
		# cut edges
		for a in [-1, 1]:
			for b in [-1, 1]:
				_edge(g.call(a, -1, b, 0), g.call(a, 1, b, 0), g.call(a, 1, b, 2), g.call(a, -1, b, 2), edge, o)
				_edge(g.call(a, b, -1, 0), g.call(a, b, 1, 0), g.call(a, b, 1, 1), g.call(a, b, -1, 1), edge, o)
				_edge(g.call(-1, a, b, 1), g.call(1, a, b, 1), g.call(1, a, b, 2), g.call(-1, a, b, 2), edge, o)
				for d in [-1, 1]:
					var t: Array = q[Vector3i(a, b, d)]
					_edge(t[0], t[1], t[2], t[2], edge, o)

	## A quad that must look away from o, whichever way round its corners come.
	func _edge(a: Vector3, b: Vector3, d: Vector3, e: Vector3, cc: Color, o: Vector3) -> void:
		var nn := (b - a).cross(d - a)
		if nn.dot((a + b + d) / 3.0 - o) >= 0.0:
			quad(a, b, d, e, cc)
		else:
			quad(b, a, e, d, cc) if d != e else quad(b, a, d, d, cc)

	## A tube along the given axis (0 x, 1 y, 2 z) from o - l/2 to o + l/2.
	func tube(o: Vector3, r1: float, r2: float, l: float, axis: int = 1, seg: int = 10, caps: bool = true) -> void:
		if coarse:
			seg = maxi(mini(seg, 6), int(seg * 0.65))
		var was := at
		if axis == 0:
			at = at * Transform3D(Basis(Vector3(0, 0, 1), -PI * 0.5), o)
		elif axis == 2:
			at = at * Transform3D(Basis(Vector3(1, 0, 0), PI * 0.5), o)
		else:
			at = at * Transform3D(Basis.IDENTITY, o)
		var m := v.size()
		var u := Vector2(kind, no)
		var slope := (r1 - r2) / maxf(l, 0.001)
		for i in seg + 1:
			var a := TAU * i / seg
			var d := Vector3(cos(a), 0, sin(a))
			var nn := (at.basis * (d + Vector3(0, slope, 0))).normalized()
			v.append(at * (d * r1 + Vector3(0, -l * 0.5, 0)))
			v.append(at * (d * r2 + Vector3(0, l * 0.5, 0)))
			n.append(nn)
			n.append(nn)
			c.append(col)
			c.append(col)
			uv.append(Vector2(a * maxf(r1, r2), l))
			uv.append(Vector2(a * maxf(r1, r2), 0))
			uv2.append(u)
			uv2.append(u)
			if i < seg:
				var k := m + i * 2
				idx.append_array(PackedInt32Array([k, k + 3, k + 1, k, k + 2, k + 3]))
		if caps:
			for e in [-1, 1]:
				var r := r1 if e < 0 else r2
				if r < 0.01:
					continue
				var mid := v.size()
				var cn := (at.basis * Vector3(0, e, 0)).normalized()
				for i in seg:
					var a := TAU * i / seg
					v.append(at * Vector3(cos(a) * r, e * l * 0.5, sin(a) * r))
					n.append(cn)
					c.append(col)
					uv.append(Vector2(cos(a), sin(a)) * r)
					uv2.append(u)
				for i in range(1, seg - 1):
					idx.append_array(PackedInt32Array([mid, mid + i + 1, mid + i] if e < 0 else [mid, mid + i, mid + i + 1]))
		at = was

	## A lump: a ball of few faces pushed about by chance. s = size, rough = how ragged.
	func rock(o: Vector3, s: Vector3, rng: RandomNumberGenerator, rough: float = 0.28, seg: int = 7, rows: int = 4) -> void:
		if coarse:
			seg = maxi(4, seg - 2)
			rows = maxi(2, rows - 1)
		var p := []
		for j in rows + 1:
			var row := []
			var th := PI * j / rows
			for i in seg:
				var a := TAU * (i + 0.5 * (j % 2)) / seg
				var k := 1.0 + rng.randf_range(-rough, rough)
				row.append(o + Vector3(sin(th) * cos(a) * s.x, cos(th) * s.y, sin(th) * sin(a) * s.z) * 0.5 * k)
			p.append(row)
		for j in rows:
			for i in seg:
				var i2 := (i + 1) % seg
				var a: Vector3 = p[j][i]
				var b: Vector3 = p[j][i2]
				var d: Vector3 = p[j + 1][i2]
				var e: Vector3 = p[j + 1][i]
				_edge(a, b, d, d, col, o)
				_edge(a, d, e, e, col, o)

	## A splinter of ice or stone: flat faces, a slanting tip. o = middle of its foot.
	func spike(o: Vector3, r: float, h: float, lean: Vector3, rng: RandomNumberGenerator, seg: int = 5) -> void:
		var low := []
		var high := []
		var turn := rng.randf() * TAU
		for i in seg:
			var a := turn + TAU * (i + rng.randf_range(-0.22, 0.22)) / seg
			var d := Vector3(cos(a), 0, sin(a))
			low.append(o + d * r * rng.randf_range(0.85, 1.15))
			high.append(o + lean + Vector3(0, h * rng.randf_range(0.70, 0.88), 0) + d * r * rng.randf_range(0.45, 0.72))
		var tip: Vector3 = o + lean * 1.2 + Vector3(rng.randf_range(-0.2, 0.2) * r, h, rng.randf_range(-0.2, 0.2) * r)
		var mid := o + lean * 0.5 + Vector3(0, h * 0.4, 0)
		for i in seg:
			var k := (i + 1) % seg
			_edge(low[i], low[k], high[k], high[i], col, mid)
			_edge(high[i], high[k], tip, tip, col, mid)

	func add_to(m: ArrayMesh) -> void:
		if idx.is_empty():
			return
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		arr[Mesh.ARRAY_INDEX] = idx
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)

	func mesh() -> ArrayMesh:
		var m := ArrayMesh.new()
		add_to(m)
		return m
