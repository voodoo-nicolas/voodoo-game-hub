extends RefCounted

## The Hunt: how each region looks. Colours, light, what grows there, and the shaders of ground, sky, water and far hills.

const ART := "res://games/sniper_hold/art/"

## sky = [high, mid, low], sun = [colour, strength, height above the horizon in degrees, turn], amb = [colour, strength],
## g = grass dark / light, floor = under the trees, dirt, rock dark / light, snow_from = metres (999 = none),
## trees = four kinds [what, height, leaf, trunk, wide], bushes = three [what, height, leaf], grass = [height, wide, blades, leaf, flowers or null],
## far = distant mountains [height, lit, shade, snow from 0..1 (9 = none), jagged], water = [deep, shallow]
const LANDS := {
	"rockies": {"sky": ["3f7fc4", "7fb2e0", "e3ecec"], "sun": ["fff0d4", 1.45, 34.0, 0.8], "amb": ["a9c0dc", 0.62], "fog": ["c4d6e2", 0.0016], "cloud": 0.55,
		"g": ["596b2c", "9a9b4a"], "floor": "57492e", "dirt": "7a6345", "rock": ["5f5f60", "9a968e"], "snow_from": 44.0,
		"trees": [["fir", 13.0, "2f5a34", "4a3524", 2.7], ["fir", 10.0, "3b6638", "4a3524", 2.3], ["tree", 9.0, "d8a62c", "d8d2c0", 1.0], ["fir", 16.0, "2a5030", "4a3524", 3.0]],
		"bushes": [["bush", 1.3, "6d7a36"], ["bush", 1.0, "a8632c"], ["fern", 0.8, "6e8a3a"]], "grass": [0.42, 0.9, 13, "8c9444", "e8d060"], "tufts": 1.0,
		"far": [300.0, "b9b4ae", "6c7890", 0.60, 1.0], "water": ["17384a", "4f8a94"]},
	"alps": {"sky": ["2f74c8", "74b0e6", "e6f0f4"], "sun": ["fff6e2", 1.5, 46.0, -0.6], "amb": ["b0c8e4", 0.62], "fog": ["cfe0ec", 0.0013], "cloud": 0.7,
		"g": ["3f7030", "79a548"], "floor": "4a4a2c", "dirt": "6e5c42", "rock": ["6a6c70", "a8a6a0"], "snow_from": 52.0,
		"trees": [["fir", 15.0, "24502e", "49341f", 2.8], ["fir", 11.0, "2f6034", "49341f", 2.4], ["fir", 18.0, "224a2c", "49341f", 3.1], ["tree", 10.0, "5f8f38", "5a4632", 1.0]],
		"bushes": [["bush", 1.1, "3f6a34"], ["bush", 0.8, "a43d5c"], ["fern", 0.8, "4f8038"]], "grass": [0.34, 0.9, 13, "6f9c44", "f4f2ff"], "tufts": 1.0,
		"far": [430.0, "c9c8c8", "68799a", 0.46, 1.35], "water": ["114455", "4aa0a4"]},
	"jungle": {"sky": ["5a94b8", "9cc4cc", "e4ead8"], "sun": ["fff0cc", 1.25, 54.0, 0.4], "amb": ["b0ccb4", 0.70], "fog": ["b9d0c0", 0.0046], "cloud": 0.85,
		"g": ["38602a", "68913a"], "floor": "43402a", "dirt": "7c5a38", "rock": ["55594c", "8b8c78"], "snow_from": 999.0,
		"trees": [["giant", 22.0, "2f6a2a", "6a5a44", 1.0], ["palm", 11.0, "4c8a34", "77644a", 1.0], ["tree", 13.0, "3a7a30", "5c4a36", 1.0], ["palm", 8.0, "5f9a3a", "77644a", 1.0]],
		"bushes": [["broad", 1.5, "3f8a34"], ["fern", 1.2, "549a3a"], ["bush", 1.6, "3a7430"]], "grass": [0.55, 0.9, 12, "6a9c3c", null], "tufts": 1.0,
		"far": [130.0, "5c8460", "3c6458", 9.0, 0.5], "water": ["2c3c2a", "7c8a58"]},
	"outback": {"sky": ["2568b8", "6fa8dc", "f0dcc0"], "sun": ["ffe8c0", 1.6, 38.0, -0.9], "amb": ["d4bca8", 0.60], "fog": ["e8cdb0", 0.0012], "cloud": 0.25,
		"g": ["9c5636", "be8558"], "floor": "93502e", "dirt": "a4482a", "rock": ["7c3a24", "c06a3e"], "snow_from": 999.0,
		"trees": [["tree", 9.0, "7f8f52", "dcd4c4", 1.0], ["tree", 11.0, "72864a", "e4dccc", 1.0], ["tree", 7.0, "8a9458", "c8b8a4", 1.0], ["acacia", 6.0, "7c8a48", "5c4434", 1.0]],
		"bushes": [["bush", 0.9, "8f9660"], ["grass", 0.8, "c8b46a"], ["bush", 0.7, "a59a58"]], "grass": [0.50, 0.8, 14, "cdb468", null], "tufts": 0.42,
		"far": [95.0, "c4683e", "8a4434", 9.0, 0.15], "water": ["5c4630", "a88858"]},
	"himalaya": {"sky": ["2a62b0", "7aaede", "e8eef4"], "sun": ["fff2de", 1.5, 40.0, 0.7], "amb": ["aac0de", 0.62], "fog": ["cddbe8", 0.0014], "cloud": 0.5,
		"g": ["66713a", "a4a05a"], "floor": "554a30", "dirt": "82694a", "rock": ["66625e", "a49c90"], "snow_from": 62.0,
		"trees": [["fir", 14.0, "31583a", "553c28", 2.4], ["tree", 7.0, "3f6a34", "6c5440", 1.0], ["tree", 6.0, "b83a52", "6c5440", 1.0], ["fir", 17.0, "2c5034", "553c28", 2.6]],
		"bushes": [["bush", 1.4, "4e6e34"], ["bush", 1.2, "c04a68"], ["fern", 0.9, "6a8a3e"]], "grass": [0.36, 0.9, 13, "a09c54", "e07898"], "tufts": 0.9,
		"far": [620.0, "d2cec8", "6a7c9e", 0.36, 1.6], "water": ["164a5c", "58a8a8"]},
	"taiga": {"sky": ["5a7ea6", "9db6cc", "f0dcc6"], "sun": ["ffdcae", 1.35, 17.0, -0.7], "amb": ["b4c4dc", 0.72], "fog": ["d4d9e0", 0.0030], "cloud": 0.7,
		"g": ["c9d3dc", "eef2f6"], "floor": "8f8a80", "dirt": "6a5a48", "rock": ["585b62", "9298a0"], "snow_from": -9.0,
		"trees": [["fir", 15.0, "28483a", "443224", 2.3], ["fir", 11.0, "305242", "443224", 2.0], ["tree", 10.0, "b89a50", "e8e6e0", 1.0], ["fir", 18.0, "243f34", "443224", 2.5]],
		"bushes": [["bush", 1.0, "7d6a4c"], ["bush", 0.8, "9aa08c"], ["grass", 0.8, "b8a878"]], "grass": [0.40, 0.8, 10, "c0b48c", null], "tufts": 0.35,
		"far": [170.0, "e4e8f0", "8398b8", 0.1, 0.7], "water": ["1c3040", "587488"]},
	"savanna": {"sky": ["3a80c4", "92bcd8", "f6e2b8"], "sun": ["ffe6b0", 1.55, 28.0, 0.9], "amb": ["ccc0a8", 0.60], "fog": ["ecdab0", 0.0014], "cloud": 0.35,
		"g": ["9c8548", "cbb573"], "floor": "8a7040", "dirt": "9a6c40", "rock": ["6c5a48", "a48e70"], "snow_from": 999.0,
		"trees": [["acacia", 8.0, "6c8038", "5c4634", 1.0], ["acacia", 10.0, "748a3c", "5c4634", 1.0], ["acacia", 7.0, "7f8c40", "64503c", 1.0], ["tree", 11.0, "64783a", "7c6650", 1.0]],
		"bushes": [["grass", 1.2, "d4b25a"], ["bush", 1.1, "84884a"], ["grass", 1.0, "c8a44e"]], "grass": [0.72, 0.9, 14, "d6b660", null], "tufts": 1.0,
		"far": [240.0, "8f98a0", "6c7c94", 0.72, 0.28], "water": ["4c4a34", "94906a"]},
}

## Skull mode: the same land on a neon night.
const NEON := {"sky": ["0b0618", "1c0d3a", "4a1a6a"], "sun": ["c79cff", 0.75, 40.0, 0.6], "amb": ["5a4a9c", 0.62], "fog": ["2a1246", 0.0030], "cloud": 0.5,
	"g": ["1c2a3c", "26505a"], "floor": "241a34", "dirt": "3a1f4c", "rock": ["2a2140", "5a4884"], "far": [0, "5a2a8c", "1c0f38", 9.0, 1.0], "water": ["0a0820", "3a1f8c"]}

const TOD := [
	{"name": "Morning", "sun": Color(1, 1, 1), "k": 1.0, "up": 1.0, "side": 1.0},
	{"name": "Late afternoon", "sun": Color(1.0, 0.82, 0.58), "k": 1.0, "up": 0.55, "side": -1.0},
]

static func of(land: String, skin: String, seed_: int) -> Dictionary:
	var l: Dictionary = LANDS[land].duplicate(true)
	var d: Dictionary = TOD[1] if seed_ % 3 == 2 else TOD[0]
	l["neon"] = skin == "voodoo"
	if skin == "voodoo":
		var tall: float = l.far[0]
		var jag: float = l.far[4]
		for k in NEON:
			l[k] = NEON[k].duplicate(true) if NEON[k] is Array else NEON[k]
		l.far[0] = tall
		l.far[4] = jag
		l.snow_from = 999.0
		for t in l.trees:
			t[2] = Color(t[2]).lerp(Color("1fae9a"), 0.55).darkened(0.25).to_html(false)
			t[3] = "5a3a86"
		for b in l.bushes:
			b[2] = Color(b[2]).lerp(Color("b03ad0"), 0.6).darkened(0.15).to_html(false)
		l.grass[3] = "2c8a84"
		l.grass[4] = "ff4fd8"
	else:
		l.sun[0] = (Color(l.sun[0]) * d.sun).to_html(false)
		l.sun[2] = maxf(l.sun[2] * d.up, 13.0)
		l.sun[3] = l.sun[3] * d.side
		if d.up < 1.0:
			l.sky[2] = Color(l.sky[2]).lerp(Color("f6c890"), 0.55).to_html(false)
			l.fog[0] = Color(l.fog[0]).lerp(Color("f0cda0"), 0.35).to_html(false)
	return l

static func sun_dir(l: Dictionary) -> Vector3:          # towards the sun
	var up := deg_to_rad(float(l.sun[2]))
	var a: float = l.sun[3] * PI
	return Vector3(sin(a) * cos(up), sin(up), cos(a) * cos(up))

## What is left of the light where the sun does not reach, a little blue.
static func shade_of(l: Dictionary) -> Color:
	var a: float = l.amb[1] + 0.17
	var k := a / (a + float(l.sun[1]) * sin(deg_to_rad(float(l.sun[2]))) * 1.05)
	return Color(k * 0.90, k * 0.99, minf(k * 1.16, 1.0)).linear_to_srgb()

## Clouds that pass over the land: 0 = sun, 1 = in the shade of one. `drift` moves on with the wind (sniper_hold_world.gd);
## cloud() there works out the same for the animals.
const CLOUD := """
uniform vec2 drift = vec2(0.0);
uniform float cloudy = 0.0;
float cloud(vec2 p) {
	p += drift;
	vec2 q = p * 0.021 + 1.2 * vec2(sin(p.y * 0.0137 + 1.7), sin(p.x * 0.0117));
	return smoothstep(0.25, 1.25, sin(q.x) + sin(q.y * 1.13 + 0.6) + 0.5 * sin(q.x * 1.9 + q.y * 1.3)) * cloudy;
}
"""

const GROUND := """
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform sampler2D turf : filter_linear_mipmap, repeat_enable;       // red grass, green forest floor, blue rock; each 0.5 on average
uniform sampler2D mask : filter_linear_mipmap, repeat_disable, hint_default_white;
uniform vec3 shade : source_color = vec3(0.7);
uniform float mask_from = 0.0; // metres: nearer than this the real shadows do the work
uniform vec3 g1 : source_color;
uniform vec3 g2 : source_color;
uniform vec3 leaf_floor : source_color;
uniform vec3 dirt : source_color;
uniform vec3 rock1 : source_color;
uniform vec3 rock2 : source_color;
uniform float snow_from = 999.0;
uniform float glow = 0.0;
uniform float dim = 1.0;       // the shot film darkens the ground
uniform vec3 pool = vec3(0.0, 0.0, 1.0);   // ... but for a pool of light round the animal: x, z, how wide
""" + CLOUD + """
varying float over;            // a cloud
varying vec3 at;
varying vec3 up;
varying vec3 big;              // the widest patches change so slowly that the corners of the ground are enough
void vertex() { at = VERTEX; up = NORMAL; over = cloud(VERTEX.xz); big = textureLod(detail, VERTEX.xz * 0.0041 + 0.6, 0.0).rgb; }
void fragment() {
	vec2 p = at.xz;
	vec3 mid = texture(detail, p * 0.031).rgb;
	vec3 u = texture(turf, p.yx * 0.052 + 0.37).rgb;                       // seen from further on
	vec3 t = u;
	float far = -VERTEX.z;
	vec2 dx = dFdx(p), dy = dFdy(p);
	vec2 ex = vec2(dFdx(at.y), dFdy(at.y));
	if (far < 42.0) {                                                      // and at your feet
		t = textureGrad(turf, p * 0.23 + (mid.rg - 0.5) * 0.10, dx * 0.23, dy * 0.23).rgb;
		t = mix(t, u, smoothstep(6.0, 40.0, far) * 0.88 + 0.12);
	}
	float slope = 1.0 - normalize(up).y;
	float wet = COLOR.g;
	vec3 col = mix(g1, g2, smoothstep(0.30, 0.70, big.g * 0.55 + mid.r * 0.45)) * (0.30 + 1.40 * t.r);
	// where one thing meets the other the higher of the two shows: blades over leaves, stones out of the grass
	float w = smoothstep(0.42, 0.62, COLOR.r * 0.95 + (mid.g - 0.5) * 0.55 + (t.g - t.r) * 0.30 + 0.06);
	col = mix(col, leaf_floor * (0.25 + 1.50 * t.g), w * 0.94);
	float bare = smoothstep(0.62, 0.74, big.b * 0.55 + mid.b * 0.45 + (t.g - t.r) * 0.16);
	col = mix(col, dirt * (0.35 + 1.30 * t.g), max(bare * 0.85, 0.0));
	col = mix(col, dirt * (0.62 - 0.22 * wet) * (0.55 + 0.90 * t.g), smoothstep(0.15, 0.75, wet + (mid.r - 0.5) * 0.4));
	float r = smoothstep(0.125, 0.205, slope + (mid.g - 0.5) * 0.10 + (t.b - t.r) * 0.06);
	if (r > 0.0) {
		// from two sides and from above, so that a steep face is not pulled into streaks
		vec3 nn = abs(normalize(up));
		nn.y *= 0.55;
		nn = nn * nn * nn + 0.0005;
		nn /= nn.x + nn.y + nn.z;
		vec3 q = textureGrad(turf, at.zy * 0.11, vec2(dx.y, ex.x) * 0.11, vec2(dy.y, ex.y) * 0.11).rgb * nn.x + u * nn.y + textureGrad(turf, at.xy * 0.11 + 0.4, vec2(dx.x, ex.x) * 0.11, vec2(dy.x, ex.y) * 0.11).rgb * nn.z;
		float close = nn.y * 0.45;                      // the picture seen at your feet only fits where it lies flat
		vec3 stone = mix(rock1, rock2, smoothstep(0.25, 0.75, mid.r * 0.6 + q.b * 0.4)) * (0.20 + 1.60 * mix(q.b, t.b, close));
		col = mix(col, stone, r);
	}
	if (snow_from < 900.0) {
		float s = smoothstep(-3.0, 4.0, at.y - snow_from + (big.g - 0.5) * 24.0 + (mid.g - 0.5) * 12.0 - (t.r - 0.5) * 4.0) * (1.0 - smoothstep(0.20, 0.34, slope + (mid.r - 0.5) * 0.10));
		s *= 1.0 - 0.85 * smoothstep(0.75, 1.0, wet);
		vec3 white = vec3(0.86, 0.91, 0.99) * (0.88 + 0.16 * mid.b + 0.10 * t.b);
		if (far < 16.0) {                                                  // crystals that catch the sun as you move
			vec2 g = floor(p * 55.0);
			float speck = smoothstep(0.50, 0.15, length(fract(p * 55.0) - 0.5));
			float h = fract(sin(dot(g, vec2(127.1, 311.7))) * 43758.5453);
			float turn = fract(h * 57.0 + dot(VIEW, vec3(3.1, 5.3, 2.7)) * 1.6);
			white += vec3(1.0, 0.97, 0.90) * step(0.965, h) * smoothstep(0.86, 1.0, turn) * smoothstep(16.0, 5.0, far) * speck * 1.5;
		}
		col = mix(col, white, s);
	}
	col *= 0.84 + 0.32 * big.r;
	float sun = texture(mask, p / 600.0 + 0.5).r;
	sun = mix(1.0, sun * sun, smoothstep(mask_from * 0.75, mask_from, far + 0.01)) * (1.0 - over);
	ALBEDO = col * mix(shade, vec3(1.0), sun) * (dim >= 1.0 ? 1.0 : mix(dim, 1.0, exp(-dot(p - pool.xy, p - pool.xy) / (pool.z * pool.z)) * 0.16));
	if (glow > 0.0) {
		vec2 g = abs(fract(p * 0.125) - 0.5) / max(fwidth(p * 0.125), vec2(1e-4));
		EMISSION = vec3(0.10, 0.75, 0.70) * (1.0 - smoothstep(0.0, 1.6, min(g.x, g.y))) * glow * 0.35 * dim;
	}
}
"""

const STONE := """
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform sampler2D turf : filter_linear_mipmap, repeat_enable;
uniform sampler2D mask : filter_linear_mipmap, repeat_disable, hint_default_white;
uniform vec3 shade : source_color = vec3(0.7);
uniform vec3 moss : source_color;
uniform float grown = 0.7;
uniform float snow = 0.0;
""" + CLOUD + """
varying vec3 at;
varying vec3 up;
varying float sun;
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float foot = clamp((at.y - MODEL_MATRIX[3].y) * 0.7 + 0.35, 0.0, 1.0);
	vec2 m = textureLod(mask, at.xz / 600.0 + 0.5, 2.0).rg;
	sun = mix(m.g * m.g * 0.5 + m.r * m.r * 0.5, m.g * m.g, foot) * (1.0 - cloud(MODEL_MATRIX[3].xz));
}
void fragment() {
	vec3 w = abs(up);
	w = w * w * w;
	w /= w.x + w.y + w.z;
	vec3 t = texture(turf, at.zy * 0.30).rgb * w.x + texture(turf, at.xz * 0.30).rgb * w.y + texture(turf, at.xy * 0.30).rgb * w.z;
	vec3 c = COLOR.rgb * (0.22 + 1.56 * t.b);
	c = mix(c, moss * (0.25 + 1.4 * t.r), smoothstep(0.52, 0.78, up.y + (t.r - 0.5) * 0.7) * grown);
	c = mix(c, vec3(0.88, 0.92, 1.0) * (0.85 + 0.25 * t.b), smoothstep(0.35, 0.55, up.y + (t.b - 0.5) * 0.3) * snow);
	ALBEDO = c * mix(shade, vec3(1.0), sun);
}
"""

const SKY := """
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, fog_disabled, shadows_disabled;
uniform vec3 high : source_color;
uniform vec3 mid : source_color;
uniform vec3 low : source_color;
uniform vec3 haze : source_color;
uniform vec3 sun_col : source_color;
uniform vec3 sun_dir;
uniform float cloudy = 0.5;
uniform float turn = 0.0;        // each region sees another side of the picture
uniform float stars = 0.0;
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
varying vec3 dir;
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() { dir = VERTEX; }
void fragment() {
	vec3 n = normalize(dir);
	float y = max(n.y, 0.0);
	vec3 c = mix(low, mid, smoothstep(0.0, 0.24, y));
	c = mix(c, high, smoothstep(0.12, 0.70, y));
	c = mix(haze, c, smoothstep(-0.02, 0.13, n.y));
	float d = max(dot(n, sun_dir), 0.0);
	c += sun_col * (0.16 * pow(d, 8.0) + 0.17 * pow(d, 90.0) + 0.38 * pow(d, 900.0));
	c = mix(c, mix(sun_col, vec3(1.0), 0.55) * 2.2, smoothstep(0.99925, 0.99985, d));      // its edge melts into the glow
	// thin cloud high up, drawn on a flat ceiling
	float thin = texture(clouds, n.xz / (y + 0.16) * 0.21 + vec2(TIME * 0.0004 + turn, turn * 1.7), -1.0).b;
	c = mix(c, mix(mid, vec3(1.0), 0.86) * mix(1.0, 0.35, stars), thin * thin * (0.22 + 0.36 * cloudy) * smoothstep(0.03, 0.22, y));
	// heaps of cloud round the horizon; the dome itself knows the angle round (UV.x) and up (UV.y)
	float a = 0.5 - UV.x;
	float up = 1.8 - 3.6 * UV.y;                                 // 50 degrees = 1
	vec2 k = texture(clouds, vec2(a + turn + TIME * 0.00012, clamp(1.0 - up, 0.004, 0.996))).rg;
	float on = smoothstep(0.04, 0.96, k.r) * smoothstep(1.0, 0.86, up) * smoothstep(0.0, 0.02, up) * min(cloudy * 1.7, 1.0);
	vec3 dark = mix(mix(haze, high, 0.38) * 0.80, mid * 0.5, stars);
	vec3 lit = mix(vec3(1.0), sun_col, 0.45) * mix(1.06, 0.30, stars);
	vec3 cc = mix(dark, lit, smoothstep(0.20, 0.86, k.g)) + sun_col * 0.30 * pow(d, 5.0) * (1.0 - 0.6 * k.r);
	cc = mix(haze, cc, 0.42 + 0.58 * smoothstep(0.0, 0.45, up));           // the far ones fade into the air
	c = mix(c, cc, on);
	if (stars > 0.0) {
		vec2 g = vec2(a * 260.0, y * 90.0);
		c += vec3(0.8, 0.85, 1.0) * step(0.985, h2(floor(g))) * smoothstep(0.35, 0.0, length(fract(g) - 0.5)) * stars * (1.0 - on);
	}
	ALBEDO = c;
}
"""

const WATER := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform sampler2D hills : filter_linear, repeat_disable;
uniform sampler2D mask : filter_linear_mipmap, repeat_disable, hint_default_white;
uniform vec3 deep : source_color;
uniform vec3 shallow : source_color;
uniform vec3 bed : source_color;
uniform vec3 bank : source_color;       // what stands on the other side: its picture lies on the water
uniform float wood = 0.5;
uniform vec3 sky_col : source_color;
uniform vec3 sky_low : source_color;
uniform vec3 sun_col : source_color;
uniform vec3 sun_dir;
varying vec3 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = at.xz;
	vec3 view = normalize(CAMERA_POSITION_WORLD - at);
	float depth = max(-textureLod(hills, ((p + 300.0) / 4.0 + 0.5) / 151.0, 0.0).r, 0.0);
	vec2 a = texture(detail, p * 0.024 + vec2(TIME * 0.008, TIME * 0.005)).rg - 0.5;
	vec2 b = texture(detail, p * 0.115 - vec2(TIME * 0.016, -TIME * 0.011)).gb - 0.5;
	float calm = smoothstep(0.0, 0.7, depth);
	vec2 w = (a * 0.40 + b * 0.62) * mix(0.35, 1.0, calm);
	vec3 n = normalize(vec3(w.x * 0.30, 1.0, w.y * 0.30));
	float fres = 0.03 + 0.97 * pow(1.0 - clamp(dot(n, view), 0.0, 1.0), 4.5);
	vec3 r = reflect(-view, n);
	r.y = abs(r.y);
	vec3 body = mix(bed * 0.85, shallow, 1.0 - exp(-depth * 2.6));
	body = mix(body, deep, 1.0 - exp(-max(depth - 0.25, 0.0) * 1.1));
	float sun = texture(mask, p / 600.0 + 0.5).r;
	sun *= sun;
	body *= mix(0.62, 1.0, sun);
	vec3 mirror = mix(sky_low, sky_col, smoothstep(0.0, 0.42, r.y));
	// the trees and hills of the far bank, broken up by the ripples
	float az = atan(r.x, r.z);
	float line = 0.05 + 0.13 * wood * (0.35 + texture(detail, vec2(az * 0.9, 0.31)).r + 0.5 * texture(detail, vec2(az * 4.7, 0.77)).g);
	mirror = mix(bank, mirror, smoothstep(line - 0.04, line + 0.06, r.y + b.x * 0.03));
	vec3 col = mix(body, mirror, clamp(fres, 0.0, 1.0) * 0.88);
	float g = max(dot(r, sun_dir), 0.0);
	col += sun_col * (pow(g, 300.0) * 2.2 + pow(g, 26.0) * 0.10) * sun;
	// a thin seam of light where it laps at the bank
	float lap = depth + 0.05 * sin(TIME * 0.9 + a.x * 22.0) + b.y * 0.10;
	col = mix(col, mix(sky_low, vec3(1.0), 0.4) * mix(0.55, 0.95, sun), smoothstep(0.11, 0.03, abs(lap - 0.07)) * 0.42);
	ALBEDO = col;
}
"""

const HILL := """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform sampler2D turf : filter_linear_mipmap, repeat_enable;
uniform vec3 lit : source_color;
uniform vec3 shade : source_color;
uniform vec3 haze : source_color;
uniform vec3 wood : source_color;
uniform float snow_from = 9.0;
uniform float tall = 100.0;
uniform float bands = 0.0;
uniform vec3 light;
varying vec3 at;
varying vec3 up;
varying float f;               // wide patches: the corners are enough
void vertex() { at = VERTEX; up = NORMAL; f = textureLod(detail, vec2(VERTEX.x + VERTEX.z * 0.6, VERTEX.y * 1.3 + VERTEX.z * 0.4) / 310.0, 1.0).r; }
void fragment() {
	vec3 n = normalize(up);
	float y = at.y / tall;
	// from two sides, so that nothing is pulled into streaks
	vec2 w = n.xz * n.xz + 0.02;
	w /= w.x + w.y;
	vec2 p1 = at.zy * vec2(1.0, 1.25) / 310.0;
	vec2 p2 = at.xy * vec2(1.0, 1.25) / 310.0;
	float g = texture(turf, p1 * 1.9).b * w.x + texture(turf, p2 * 1.9).b * w.y;
	float steep = 1.0 - n.y;
	float side = smoothstep(-0.10, 0.62, dot(n, light) + (f - 0.5) * 0.35 + (g - 0.5) * 0.55);
	vec3 col = mix(shade, lit, side) * (0.62 + 0.76 * g);
	col *= 1.0 + bands * (0.16 * sin(y * 30.0 + f * 5.0) + 0.09 * sin(y * 71.0 + g * 3.0));
	float grow = 1.0 - smoothstep(-0.05, 0.06, y - 0.26 + (f - 0.5) * 0.30 + (steep - 0.35) * 0.30);
	col = mix(col, wood * (0.36 + 0.62 * side) * (0.35 + 1.3 * g), grow * step(bands, 0.01) * 0.95);
	if (snow_from < 5.0) {
		float s = smoothstep(-0.07, 0.07, y - snow_from + (f - 0.5) * 0.42 + (0.5 - g) * 0.10) * (1.0 - 0.80 * smoothstep(0.50, 0.66, steep + (g - 0.5) * 0.24));
		col = mix(col, mix(vec3(0.30, 0.42, 0.66), vec3(0.93, 0.93, 0.92), side) * (0.80 + 0.40 * g), s);
	}
	ALBEDO = mix(haze, col, mix(0.28, 0.93, smoothstep(0.0, 0.62, y)));
}
"""

## What floats in the air round you: snow, or motes of light. One draw call; the shader keeps them in a box about the eye.
const AIR := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 tone : source_color;
uniform vec3 drift = vec3(0.3, -0.9, 0.1);
uniform float big = 0.012;
uniform float power = 0.8;
uniform float narrow = 1.0;          // the scope: fewer of them, or they would fill the glass
varying float a;
void vertex() {
	vec3 r = INSTANCE_CUSTOM.xyz;
	vec3 box = vec3(22.0, 11.0, 22.0);
	vec3 p = r * box + drift * TIME * (0.7 + 0.6 * INSTANCE_CUSTOM.w);
	p += vec3(sin(TIME * 0.9 + r.x * 40.0), 0.4 * sin(TIME * 0.7 + r.z * 40.0), cos(TIME * 0.8 + r.y * 40.0)) * 0.35;
	p = CAMERA_POSITION_WORLD + mod(p - CAMERA_POSITION_WORLD, box) - box * 0.5;
	vec3 v = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	float d = length(v);
	a = smoothstep(11.0, 7.0, d) * smoothstep(0.7, 1.8, d) * power * narrow * (0.45 + 0.55 * INSTANCE_CUSTOM.w);
	v.xy += VERTEX.xy * big * (0.6 + 0.8 * INSTANCE_CUSTOM.w);
	POSITION = PROJECTION_MATRIX * vec4(v, 1.0);
}
void fragment() {
	ALBEDO = tone;
	ALPHA = a * smoothstep(1.0, 0.25, length(UV * 2.0 - 1.0));
}
"""

const BIRD := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec3 tone : source_color;
void vertex() {
	float t = TIME * 0.10 * (0.7 + 0.5 * INSTANCE_CUSTOM.y) + INSTANCE_CUSTOM.x * 6.283;
	float beat = sin(TIME * 7.0 * (0.8 + 0.4 * INSTANCE_CUSTOM.y) + INSTANCE_CUSTOM.x * 40.0) * smoothstep(-0.2, 0.6, sin(TIME * 0.5 + INSTANCE_CUSTOM.x * 30.0));
	VERTEX.y += abs(VERTEX.x) * (0.22 + 0.55 * beat);
	float r = 40.0 + 45.0 * INSTANCE_CUSTOM.z;
	vec3 q = vec3(VERTEX.x * cos(t) - VERTEX.z * sin(t), VERTEX.y + VERTEX.x * -0.25, VERTEX.x * sin(t) + VERTEX.z * cos(t));
	VERTEX = q + vec3(cos(t) * r, 14.0 * INSTANCE_CUSTOM.w + 3.0 * sin(t * 1.7), sin(t) * r);
}
void fragment() { ALBEDO = tone; }
"""

const PRINT := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, unshaded, shadows_disabled;
uniform float glow = 0.0;
varying float fresh;
varying float kind;
void vertex() { fresh = INSTANCE_CUSTOM.x; kind = INSTANCE_CUSTOM.y; }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;          // -y = forward
	float d;
	if (kind < 0.5) {                  // two toes of a hoof
		vec2 q = vec2(abs(p.x) - 0.34 - p.y * 0.08, p.y * 0.62);
		d = length(q * vec2(1.0 / 0.30, 1.0 / 0.52));
	} else {                           // a pad and four toes
		d = length((p - vec2(0.0, 0.30)) * vec2(1.0 / 0.46, 1.0 / 0.36));
		for (int i = 0; i < 4; i++) {
			float x = (float(i) - 1.5) * 0.36;
			d = min(d, length((p - vec2(x, -0.36 - 0.22 * (1.0 - abs(x) * 1.6))) / 0.19));
		}
	}
	float a = smoothstep(1.0, 0.72, d);
	float far = length(VERTEX);
	ALBEDO = mix(vec3(0.045, 0.03, 0.02), vec3(1.0, 0.80, 0.35), glow * (0.55 + 0.45 * sin(TIME * 2.5)));
	ALPHA = a * mix(0.85, 0.35, fresh) * smoothstep(34.0, 14.0, far);
}
"""

## The shadow of an animal: its own shape, laid on the ground (drawn over its hide as a second skin). Each dot darkens once.
const SHADOW := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
stencil_mode read, compare_not_equal, write, 9;
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);
uniform vec3 foot = vec3(0.0);
uniform vec3 nrm = vec3(0.0, 1.0, 0.0);
uniform float power = 0.5;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = max(dot(w - foot, nrm), 0.0);
	w -= to_sun * (h / max(dot(to_sun, nrm), 0.45));
	w += nrm * 0.05;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	VERTEX *= 0.997;                      // a hair nearer to the eye than the ground it lies on
}
void fragment() {
	ALBEDO = vec3(0.006, 0.010, 0.020);
	ALPHA = power;
}
"""

const BLOB := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, unshaded, shadows_disabled;
uniform float power = 0.42;
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	ALBEDO = vec3(0.0);
	ALPHA = smoothstep(1.0, 0.1, r) * power;
}
"""

## The dark room round an animal in the shot film. You stand inside it.
const ROOM := """
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform float dark = 0.0;
uniform vec3 tone : source_color = vec3(0.10, 0.17, 0.24);
uniform vec3 back : source_color = vec3(0.26, 0.46, 0.60);
void fragment() {
	// a studio: a cold light on the wall behind the animal, dark towards the corners
	vec2 p = (SCREEN_UV - vec2(0.5, 0.52)) * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
	float glow = exp(-dot(p, p) * 5.5);
	float grain = fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584)))) - 0.5;      // no bands in so dark a slope
	ALBEDO = tone * 0.10 + back * glow * 0.30 + grain * 0.006;
	ALPHA = dark;
}
"""

static var _sh: Dictionary = {}

static func mat(code: String, params: Dictionary = {}) -> ShaderMaterial:
	if not _sh.has(code):
		var s := Shader.new()
		s.code = code
		_sh[code] = s
	var m := ShaderMaterial.new()
	m.shader = _sh[code]
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m

static var _held: Array = []

## Reads every picture and animal of a region from disk and keeps them. This comes before the first shader is built: a file
## that is read while shaders are being built can hang a first start for good (Amazonia, 2026-12-30).
static func hold(files: Array) -> void:
	_held.clear()
	for n in ["flora", "grain", "turf", "skies"]:
		_held.append(art(n))
	for f in files:
		_held.append(load(f))

static func art(name: String) -> Texture2D:
	return load(ART + name + ".webp")
