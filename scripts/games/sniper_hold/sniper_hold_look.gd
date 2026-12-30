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
		"far": [300.0, "b9b4ae", "6c7890", 0.45, 1.0], "water": ["17384a", "4f8a94"]},
	"alps": {"sky": ["2f74c8", "74b0e6", "e6f0f4"], "sun": ["fff6e2", 1.5, 46.0, -0.6], "amb": ["b0c8e4", 0.62], "fog": ["cfe0ec", 0.0013], "cloud": 0.7,
		"g": ["3f7030", "79a548"], "floor": "4a4a2c", "dirt": "6e5c42", "rock": ["6a6c70", "a8a6a0"], "snow_from": 52.0,
		"trees": [["fir", 15.0, "24502e", "49341f", 2.8], ["fir", 11.0, "2f6034", "49341f", 2.4], ["fir", 18.0, "224a2c", "49341f", 3.1], ["tree", 10.0, "5f8f38", "5a4632", 1.0]],
		"bushes": [["bush", 1.1, "3f6a34"], ["bush", 0.8, "a43d5c"], ["fern", 0.8, "4f8038"]], "grass": [0.34, 0.9, 13, "6f9c44", "f4f2ff"], "tufts": 1.0,
		"far": [430.0, "c9c8c8", "68799a", 0.32, 1.35], "water": ["114455", "4aa0a4"]},
	"jungle": {"sky": ["5a94b8", "9cc4cc", "e4ead8"], "sun": ["fff0cc", 1.25, 54.0, 0.4], "amb": ["b0ccb4", 0.70], "fog": ["b9d0c0", 0.0046], "cloud": 0.85,
		"g": ["3a6426", "74a23c"], "floor": "43402a", "dirt": "7c5a38", "rock": ["55594c", "8b8c78"], "snow_from": 999.0,
		"trees": [["giant", 22.0, "2f6a2a", "6a5a44", 1.0], ["palm", 11.0, "4c8a34", "77644a", 1.0], ["tree", 13.0, "3a7a30", "5c4a36", 1.0], ["palm", 8.0, "5f9a3a", "77644a", 1.0]],
		"bushes": [["broad", 1.5, "3f8a34"], ["fern", 1.2, "549a3a"], ["bush", 1.6, "3a7430"]], "grass": [0.55, 0.9, 12, "6a9c3c", null], "tufts": 1.0,
		"far": [130.0, "5c8460", "3c6458", 9.0, 0.5], "water": ["2c3c2a", "7c8a58"]},
	"outback": {"sky": ["2568b8", "6fa8dc", "f0dcc0"], "sun": ["ffe8c0", 1.6, 38.0, -0.9], "amb": ["d4bca8", 0.60], "fog": ["e8cdb0", 0.0012], "cloud": 0.25,
		"g": ["a8522c", "c98044"], "floor": "93502e", "dirt": "a4482a", "rock": ["7c3a24", "c06a3e"], "snow_from": 999.0,
		"trees": [["tree", 9.0, "7f8f52", "dcd4c4", 1.0], ["tree", 11.0, "72864a", "e4dccc", 1.0], ["tree", 7.0, "8a9458", "c8b8a4", 1.0], ["acacia", 6.0, "7c8a48", "5c4434", 1.0]],
		"bushes": [["bush", 0.9, "8f9660"], ["grass", 0.8, "c8b46a"], ["bush", 0.7, "a59a58"]], "grass": [0.50, 0.8, 14, "cdb468", null], "tufts": 0.42,
		"far": [95.0, "c4683e", "8a4434", 9.0, 0.15], "water": ["5c4630", "a88858"]},
	"himalaya": {"sky": ["2a62b0", "7aaede", "e8eef4"], "sun": ["fff2de", 1.5, 40.0, 0.7], "amb": ["aac0de", 0.62], "fog": ["cddbe8", 0.0014], "cloud": 0.5,
		"g": ["66713a", "a4a05a"], "floor": "554a30", "dirt": "82694a", "rock": ["66625e", "a49c90"], "snow_from": 62.0,
		"trees": [["fir", 14.0, "31583a", "553c28", 2.4], ["tree", 7.0, "3f6a34", "6c5440", 1.0], ["tree", 6.0, "b83a52", "6c5440", 1.0], ["fir", 17.0, "2c5034", "553c28", 2.6]],
		"bushes": [["bush", 1.4, "4e6e34"], ["bush", 1.2, "c04a68"], ["fern", 0.9, "6a8a3e"]], "grass": [0.36, 0.9, 13, "a09c54", "e07898"], "tufts": 0.9,
		"far": [620.0, "d2cec8", "6a7c9e", 0.24, 1.6], "water": ["164a5c", "58a8a8"]},
	"taiga": {"sky": ["5a7ea6", "9db6cc", "f0dcc6"], "sun": ["ffdcae", 1.35, 17.0, -0.7], "amb": ["b4c4dc", 0.72], "fog": ["d4d9e0", 0.0030], "cloud": 0.7,
		"g": ["c9d3dc", "eef2f6"], "floor": "8f8a80", "dirt": "6a5a48", "rock": ["585b62", "9298a0"], "snow_from": -9.0,
		"trees": [["fir", 15.0, "28483a", "443224", 2.3], ["fir", 11.0, "305242", "443224", 2.0], ["tree", 10.0, "b89a50", "e8e6e0", 1.0], ["fir", 18.0, "243f34", "443224", 2.5]],
		"bushes": [["bush", 1.0, "7d6a4c"], ["bush", 0.8, "9aa08c"], ["grass", 0.8, "b8a878"]], "grass": [0.40, 0.8, 10, "c0b48c", null], "tufts": 0.35,
		"far": [170.0, "e4e8f0", "8398b8", 0.1, 0.7], "water": ["1c3040", "587488"]},
	"savanna": {"sky": ["3a80c4", "92bcd8", "f6e2b8"], "sun": ["ffe6b0", 1.55, 28.0, 0.9], "amb": ["ccc0a8", 0.60], "fog": ["ecdab0", 0.0014], "cloud": 0.35,
		"g": ["a98a3e", "d8ba62"], "floor": "8a7040", "dirt": "9a6c40", "rock": ["6c5a48", "a48e70"], "snow_from": 999.0,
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

const GROUND := """
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform vec3 g1 : source_color;
uniform vec3 g2 : source_color;
uniform vec3 leaf_floor : source_color;
uniform vec3 dirt : source_color;
uniform vec3 rock1 : source_color;
uniform vec3 rock2 : source_color;
uniform float snow_from = 999.0;
uniform float glow = 0.0;
uniform float dim = 1.0;       // the shot film darkens the ground
varying vec3 at;
varying vec3 up;
void vertex() { at = VERTEX; up = NORMAL; }
void fragment() {
	vec2 p = at.xz;
	vec3 a = texture(detail, p * 0.21).rgb;
	vec3 b = texture(detail, p * 0.047 + 0.3).rgb;
	vec3 c = texture(detail, p * 0.0091 + 0.6).rgb;
	float wood = COLOR.r;
	float wet = COLOR.g;
	vec3 col = mix(g1, g2, smoothstep(0.34, 0.66, b.g * 0.55 + c.g * 0.45));
	col = mix(col, leaf_floor * (0.75 + 0.5 * a.g), clamp(wood * 1.15 - 0.1 + (b.r - 0.5) * 0.7, 0.0, 0.9));
	col = mix(col, dirt * (0.75 + 0.5 * a.r), smoothstep(0.60, 0.72, b.b * 0.6 + c.r * 0.4) * 0.6);
	col = mix(col, dirt * (0.55 + 0.4 * a.r), wet);
	float slope = 1.0 - normalize(up).y;
	vec3 stone = mix(rock1, rock2, smoothstep(0.3, 0.7, a.g * 0.5 + texture(detail, vec2(at.y * 0.11, (p.x + p.y) * 0.03)).r * 0.5));
	col = mix(col, stone, smoothstep(0.13, 0.24, slope + (b.r - 0.5) * 0.12));
	float s = smoothstep(-4.0, 6.0, at.y - snow_from + (c.g - 0.5) * 22.0 + (b.g - 0.5) * 8.0) * (1.0 - smoothstep(0.22, 0.42, slope));
	if (snow_from > 0.0) col = mix(col, vec3(0.90, 0.94, 1.0) * (0.92 + 0.1 * a.b), s);
	col *= 0.80 + 0.40 * a.b;
	ALBEDO = col * dim;
	if (glow > 0.0) {
		vec2 g = abs(fract(p * 0.125) - 0.5) / max(fwidth(p * 0.125), vec2(1e-4));
		EMISSION = vec3(0.10, 0.75, 0.70) * (1.0 - smoothstep(0.0, 1.6, min(g.x, g.y))) * glow * 0.35 * dim;
	}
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
uniform float stars = 0.0;
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
varying vec3 dir;
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() { dir = VERTEX; }
void fragment() {
	vec3 n = normalize(dir);
	float y = max(n.y, 0.0);
	vec3 c = mix(low, mid, smoothstep(0.0, 0.22, y));
	c = mix(c, high, smoothstep(0.15, 0.75, y));
	c = mix(haze, c, smoothstep(-0.02, 0.10, n.y));
	float d = max(dot(n, sun_dir), 0.0);
	c += sun_col * (0.22 * pow(d, 14.0) + 0.45 * pow(d, 160.0));
	c = mix(c, sun_col * 1.7, smoothstep(0.9993, 0.9997, d));
	float a = atan(n.x, -n.z) / 6.2831853;
	// (which picture size to read is worked out by hand: the angle jumps behind you and would leave a line in the sky)
	float lod = max(0.0, log2(length(fwidth(n)) * float(textureSize(clouds, 0).x) * 0.32));
	float k = textureLod(clouds, vec2(a * 2.0 + TIME * 0.0006, 0.485 - 0.43 * pow(clamp(y * 1.7, 0.0, 1.0), 0.72)), lod).r;
	k = max(k, 0.8 * textureLod(clouds, vec2(a * 3.0 + 0.37 + TIME * 0.0009, 0.485 - 0.40 * pow(clamp(y * 1.3, 0.0, 1.0), 0.8)), lod).r);
	vec3 cc = mix(mix(haze, mid, 0.3) * 0.86, vec3(1.0) * mix(0.35, 1.0, 1.0 - stars), smoothstep(0.2, 0.8, k)) + sun_col * 0.25 * pow(d, 6.0);
	c = mix(c, cc, clamp(k * 1.3, 0.0, 1.0) * cloudy * smoothstep(0.0, 0.06, n.y));
	if (stars > 0.0) {
		vec2 g = vec2(a * 260.0, y * 90.0);
		c += vec3(0.8, 0.85, 1.0) * step(0.985, h2(floor(g))) * smoothstep(0.35, 0.0, length(fract(g) - 0.5)) * stars;
	}
	ALBEDO = c;
}
"""

const WATER := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color;
uniform vec3 shallow : source_color;
uniform vec3 sky_col : source_color;
uniform vec3 sky_low : source_color;
uniform vec3 sun_col : source_color;
uniform vec3 sun_dir;
varying vec3 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = at.xz;
	vec3 view = normalize(CAMERA_POSITION_WORLD - at);
	vec2 a = texture(detail, p * 0.031 + vec2(TIME * 0.010, TIME * 0.006)).rg - 0.5;
	vec2 b = texture(detail, p * 0.11 - vec2(TIME * 0.017, -TIME * 0.012)).gb - 0.5;
	vec3 n = normalize(vec3((a.x * 0.5 + b.x) * 0.32, 1.0, (a.y * 0.5 + b.y) * 0.42));
	float fres = 0.05 + 0.95 * pow(1.0 - clamp(dot(n, view), 0.0, 1.0), 4.0);
	vec3 r = reflect(-view, n);
	vec3 col = mix(mix(deep, shallow, clamp(0.4 + (a.x + b.y) * 1.2, 0.0, 1.0)), mix(sky_low, sky_col, smoothstep(0.0, 0.35, r.y)), clamp(fres, 0.0, 1.0) * 0.75);
	float g = max(dot(r, sun_dir), 0.0);
	ALBEDO = col + sun_col * (pow(g, 220.0) * 1.6 + pow(g, 30.0) * 0.12);
}
"""

const HILL := """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform vec3 lit : source_color;
uniform vec3 shade : source_color;
uniform vec3 haze : source_color;
uniform vec3 wood : source_color;
uniform float snow_from = 9.0;
uniform float tall = 100.0;
uniform vec3 light;
varying vec3 at;
varying vec3 up;
void vertex() { at = VERTEX; up = NORMAL; }
void fragment() {
	vec3 n = normalize(up);
	float y = at.y / tall;
	vec2 p = vec2(at.x + at.z * 0.7, at.y * 1.3) / (tall * 2.4);
	float f = texture(detail, p).g;
	float g = texture(detail, p * 3.3 + 0.4).r;
	float fx = texture(detail, p + vec2(0.014, 0.006)).g;
	float side = smoothstep(-0.15, 0.75, dot(n, light) + (fx - f) * 1.9 + (g - 0.5) * 0.25);
	vec3 col = mix(shade, lit, side);
	float grow = 1.0 - smoothstep(0.20, 0.36, y + (f - 0.5) * 0.25);
	col = mix(col, wood * (0.6 + 0.6 * side), grow * 0.8);
	float s = smoothstep(-0.06, 0.08, y - snow_from + (f - 0.5) * 0.5 + (g - 0.5) * 0.16);
	col = mix(col, mix(vec3(0.62, 0.72, 0.90), vec3(1.0), side), s * step(snow_from, 5.0));
	ALBEDO = mix(haze, col, mix(0.30, 0.86, smoothstep(0.0, 0.8, y)));
}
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

const BLOB := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, unshaded, shadows_disabled;
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	ALBEDO = vec3(0.0);
	ALPHA = smoothstep(1.0, 0.1, r) * 0.42;
}
"""

## The dark room round an animal in the shot film. You stand inside it.
const ROOM := """
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform float dark = 0.0;
uniform vec3 tone : source_color = vec3(0.012, 0.03, 0.055);
varying vec3 dir;
void vertex() { dir = normalize(VERTEX); }
void fragment() {
	ALBEDO = tone * (1.0 + 1.6 * smoothstep(0.5, -0.4, dir.y));
	ALPHA = dark;
}
"""

const TRACE := """
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
uniform vec3 col : source_color = vec3(1.0, 0.85, 0.45);
uniform float to = 1.0;
void fragment() {
	float edge = 1.0 - abs(UV.x * 2.0 - 1.0);
	float on = step(UV.y, to);
	float head = smoothstep(0.10, 0.0, abs(UV.y - to));
	ALBEDO = col * (0.8 + head * 2.0);
	ALPHA = edge * edge * on * (0.55 + 0.45 * head);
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

static func art(name: String) -> Texture2D:
	return load(ART + name + ".webp")
