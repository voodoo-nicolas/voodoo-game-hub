extends RefCounted

## Ball Climb: the pictures and shaders of the climb. tex/places.pak (painted by tools/ball_climb_textures.py)
## holds a colour and a relief picture per surface; only the ones a place needs are unpacked.
## Four shaders draw everything but the ball: SURFACE (walls, ledges, textured scenery), PROP (things coloured
## by their vertices; vertex alpha < 1 glows), GROUND (land, water, lava, a sea of clouds) and SKY.

const PAK := "res://games/bouncy_ball/tex/places.pak"

## Relief without tangents: the frame comes from how the picture lies on the surface.
const SURFACE := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex_a : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_b : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 glow_col : source_color = vec3(1.0);
uniform float glow = 1.4;
uniform float metal = 0.0;
uniform float relief = 1.0;
uniform float scroll = 0.0;
varying float up;
void vertex() { up = (MODEL_MATRIX * vec4(NORMAL, 0.0)).y; }
void fragment() {
	vec2 uv = UV + vec2(scroll, 0.0);
	vec4 a = texture(tex_a, uv);
	vec4 b = texture(tex_b, uv);
	vec3 n = NORMAL;
	vec3 d1 = dFdx(VERTEX);
	vec3 d2 = dFdy(VERTEX);
	vec2 u1 = dFdx(UV);
	vec2 u2 = dFdy(UV);
	vec3 p2 = cross(d2, n);
	vec3 p1 = cross(n, d1);
	vec3 t = p2 * u1.x + p1 * u2.x;
	vec3 bt = p2 * u1.y + p1 * u2.y;
	float s = sign(dot(d1, p2)) * inversesqrt(max(max(dot(t, t), dot(bt, bt)), 1e-12));
	vec2 k = (b.xy * 2.0 - 1.0) * relief;
	NORMAL = normalize(n * sqrt(max(0.05, 1.0 - dot(k, k))) + (t * k.x - bt * k.y) * s);
	ALBEDO = a.rgb * tint * COLOR.rgb * mix(0.55, 1.0, b.a) * mix(0.72, 1.0, up * 0.5 + 0.5);
	ROUGHNESS = b.z;
	METALLIC = metal;
	SPECULAR = 0.4;
	EMISSION = a.rgb * glow_col * a.a * glow;
}
"""

## Land far away: no relief, lit per corner. Half the picture is this, and it is what small GPUs feel.
const SURFACE_FAR := """
shader_type spatial;
render_mode cull_disabled, vertex_lighting, specular_disabled, shadows_disabled;
uniform sampler2D tex_a : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
varying float up;
void vertex() { up = (MODEL_MATRIX * vec4(NORMAL, 0.0)).y; }
void fragment() {
	ALBEDO = texture(tex_a, UV).rgb * tint * COLOR.rgb * mix(0.66, 0.95, up * 0.5 + 0.5);
}
"""

const PROP_FAR := """
shader_type spatial;
render_mode cull_disabled, vertex_lighting, specular_disabled, shadows_disabled;
uniform vec3 tint : source_color = vec3(1.0);
uniform float glow = 1.6;
varying float up;
void vertex() { up = (MODEL_MATRIX * vec4(NORMAL, 0.0)).y; }
void fragment() {
	ALBEDO = COLOR.rgb * tint * mix(0.62, 1.0, up * 0.5 + 0.5);
	EMISSION = COLOR.rgb * (1.0 - COLOR.a) * glow;
}
"""

const PROP := """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 tint : source_color = vec3(1.0);
uniform float glow = 1.6;
uniform float rough = 0.7;
varying float up;
void vertex() { up = (MODEL_MATRIX * vec4(NORMAL, 0.0)).y; }
void fragment() {
	ALBEDO = COLOR.rgb * tint * mix(0.62, 1.0, up * 0.5 + 0.5);
	ROUGHNESS = rough;
	SPECULAR = 0.35;
	EMISSION = COLOR.rgb * (1.0 - COLOR.a) * glow;
}
"""

const GROUND := """
shader_type spatial;
render_mode cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D tex_a : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 haze : source_color = vec3(0.6, 0.7, 0.9);
uniform vec3 sky_top : source_color = vec3(0.3, 0.5, 0.9);
uniform float size = 9.0;
uniform int kind = 0;
uniform float far = 150.0;
varying vec3 w;
float h2(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }   // no sin(): it breaks into blocks on small GPUs
float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = w.xz;
	float dist = length(w - CAMERA_POSITION_WORLD);
	vec3 c;
	vec3 e = vec3(0.0);
	float r = 0.95;
	if (kind == 1) {                                  // water
		float a = vn(p * 0.55 + TIME * vec2(0.35, 0.2)) + 0.6 * vn(p * 1.3 - TIME * vec2(0.3, 0.45));
		float b = vn(p * 0.55 + vec2(0.3, 0.0) + TIME * vec2(0.35, 0.2)) + 0.6 * vn(p * 1.3 + vec2(0.3, 0.0) - TIME * vec2(0.3, 0.45));
		vec3 n = normalize(vec3((a - b) * 0.9, 1.0, (a - 0.8) * 0.35));
		vec3 v = normalize(CAMERA_POSITION_WORLD - w);
		float fr = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 3.0);
		c = mix(tint * (0.55 + 0.35 * a), mix(sky_top, haze, 0.6), clamp(fr * 1.1, 0.0, 0.85));
		c += smoothstep(1.28, 1.42, a) * 0.35;
		r = 0.25;
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	} else if (kind == 3) {                           // a sea of clouds
		vec2 q = p * 0.045 + TIME * 0.01;
		float a = vn(q) * 0.55 + vn(q * 2.3 + 7.0) * 0.28 + vn(q * 5.1) * 0.17;
		c = mix(mix(sky_top, haze, 0.75) * tint, vec3(1.0) * tint, smoothstep(0.30, 0.68, a));
		e = c * 0.25;
	} else {
		vec3 t1 = texture(tex_a, p / size).rgb;
		vec4 t2 = texture(tex_a, p.yx / (size * 4.3) + 0.37);
		c = mix(t1, t2.rgb, 0.4) * tint;
		float patches = vn(p * 0.045) * 0.6 + vn(p * 0.13 + 9.0) * 0.4;
		c *= 0.72 + 0.5 * patches;
		if (kind == 2) {                                // lava
			float g = texture(tex_a, p / size + vec2(TIME * 0.006, 0.0)).a;
			c = mix(c * 0.8, vec3(1.0, 0.35, 0.05), g * 0.4);
			e = vec3(1.0, 0.30, 0.04) * g * (0.75 + 0.25 * sin(TIME * 0.8 + patches * 9.0));
		}
	}
	float k = 1.0 - exp(-max(0.0, dist - 26.0) / far);
	k = max(k, smoothstep(150.0, 230.0, length(p)));
	ALBEDO = c * (1.0 - k);
	ROUGHNESS = r;
	SPECULAR = 0.3;
	EMISSION = e * (1.0 - k) + haze * k;
}
"""

## No TIME in here: the sky is drawn into the reflection map again only when a uniform changes.
const SKY := """
shader_type sky;
uniform vec3 top : source_color = vec3(0.2, 0.4, 0.8);
uniform vec3 hor : source_color = vec3(0.8, 0.8, 0.9);
uniform vec3 far_col : source_color = vec3(0.3, 0.3, 0.5);
uniform vec3 lit : source_color = vec3(1.0, 0.8, 0.4);
uniform float stars = 0.0;
uniform float clouds = 0.5;
uniform float moon = 0.0;
uniform vec3 moon_col : source_color = vec3(1.0);
uniform int far_kind = 0;
float h1(float p) { p = fract(p * 0.1031); p *= p + 33.33; p *= p + p; return fract(p); }
float h2(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }   // no sin(): it breaks into blocks on small GPUs
float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) { return vn(p) * 0.5 + vn(p * 2.1 + 3.1) * 0.27 + vn(p * 4.3 + 7.7) * 0.15 + vn(p * 8.7) * 0.08; }
// how high the skyline stands at angle x (0..1 round), for layer l (0 far .. 2 near)
float line(float x, float l) {
	float n = 24.0 + l * 10.0;
	float s = x * n + l * 17.3;
	float wrapn = vn(vec2(s, l * 5.0));
	if (far_kind == 1) { return 0.03 + 0.10 * vn(vec2(x * 18.0 + l * 9.0, l)) * (1.0 - l * 0.22); }                 // hills
	if (far_kind == 2 || far_kind == 3) {                                                                             // city
		float c = floor(x * (70.0 + l * 30.0));
		float big = far_kind == 3 ? 0.30 : 0.15;
		return 0.02 + big * pow(h1(c + l * 31.0), 2.2) * (1.1 - l * 0.3) + 0.03 * vn(vec2(x * 12.0, l));
	}
	if (far_kind == 4) { return 0.03 + 0.05 * vn(vec2(x * 16.0, l)) + 0.022 * abs(fract(x * (150.0 + l * 40.0)) - 0.5) * (0.5 + h1(floor(x * (150.0 + l * 40.0)))); }   // forest
	if (far_kind == 5) { float m = vn(vec2(x * 20.0 + l * 5.0, l)); return 0.015 + 0.13 * smoothstep(0.48, 0.60, m) * (0.6 + 0.4 * h1(l + 2.0)) + 0.01 * wrapn; }          // mesas
	if (far_kind == 6 || far_kind == 7) {                                                                             // peaks, volcano
		float q = 1.0 - abs(vn(vec2(x * 22.0 + l * 7.0, l * 3.0)) * 2.0 - 1.0);
		float v = far_kind == 7 ? 0.24 * max(0.0, 1.0 - abs(x - 0.3) * 9.0) * step(l, 0.5) : 0.0;
		return max(0.02 + 0.17 * q * q * (1.0 - l * 0.25) + 0.02 * vn(vec2(x * 90.0, l)), min(v, 0.17));
	}
	if (far_kind == 8) { return 0.02 + 0.07 * abs(sin(x * 31.4159 * (1.0 + l) + l * 2.0)) * vn(vec2(x * 9.0, l)); }    // dunes
	return -1.0;
}
void sky() {
	float e = EYEDIR.y;
	float x = atan(EYEDIR.z, EYEDIR.x) / TAU + 0.5;
	float g = pow(clamp(1.0 - max(e, 0.0) * 1.5, 0.0, 1.0), 2.4);
	vec3 c = mix(top, hor, g);
	if (e < 0.0) { c = hor; }
	if (stars > 0.0) {
		vec2 q = vec2(x * 220.0, e * 70.0);
		vec2 i = floor(q);
		float s = step(0.955, h2(i)) * smoothstep(0.32, 0.0, length(fract(q) - 0.5)) * (0.4 + 0.6 * h2(i + 5.0));
		c += s * stars * (far_kind == 10 ? 1.0 : clamp(e * 7.0, 0.0, 1.0));
	}
	if (moon > 0.0) {
		float d = distance(EYEDIR, normalize(vec3(-0.75, 0.13, -0.65)));
		c = mix(c, moon_col, smoothstep(0.066, 0.060, d) * (0.85 + 0.15 * vn(EYEDIR.xy * 60.0)));
		c += moon_col * 0.25 * exp(-d * 9.0) * moon;
	}
	if (far_kind == 9) {                                                                                              // a great hall
		float a = abs(fract(x * 14.0) - 0.5);
		float win = smoothstep(0.17, 0.16, a) * smoothstep(-0.34, -0.33, e) * smoothstep(0.30, 0.28, e + a * a * 3.0);
		float mull = step(0.012, abs(fract(x * 14.0 * 3.0) - 0.5) / 14.0) * step(0.02, abs(fract(e * 9.0) - 0.5));
		vec3 wall = mix(far_col * 0.55, far_col * 1.4, smoothstep(0.5, 0.3, a));
		c = mix(wall, mix(hor, vec3(1.0, 0.86, 0.6), 0.5) * (0.45 + 0.6 * mull), win);
	} else if (far_kind == 10) {                                                                                      // space
		float n = fbm(vec2(x * 9.0, e * 4.0 + 3.0)) * fbm(vec2(x * 5.0 + 4.0, e * 6.0));
		c += mix(vec3(0.5, 0.15, 0.7), vec3(0.1, 0.5, 0.9), vn(vec2(x * 6.0, e * 3.0))) * smoothstep(0.16, 0.45, n) * 0.9;
	} else {
		if (clouds > 0.0 && e > -0.02) {
			float n = fbm(vec2(x * 26.0, e * 15.0));
			vec3 cl = mix(hor, vec3(1.0), 0.45);
			c = mix(c, cl, smoothstep(0.50, 0.72, n) * clouds * smoothstep(0.0, 0.08, e));
		}
		for (int l = 0; l < 3; l++) {
			float fl = float(l);
			float hgt = line(x, fl);
			if (e < hgt && e > -0.3) {
				float up = clamp(e / max(hgt, 0.01), 0.0, 1.0);
				vec3 s = mix(hor, far_col, 0.30 + 0.28 * fl);
				if (far_kind == 6) { s = mix(s, mix(hor, vec3(1.0), 0.7), smoothstep(0.62, 0.72, up + 0.2 * vn(vec2(x * 200.0, e * 60.0))) * step(0.09, hgt)); }
				if (far_kind == 7 && l == 0 && hgt > 0.15) { s = mix(s, lit, smoothstep(0.9, 1.0, up) + 0.6 * smoothstep(0.56, 0.62, vn(vec2(x * 260.0, e * 12.0))) * up); }
				if (far_kind == 2 || far_kind == 3) {
					vec2 q = vec2(x * (70.0 + fl * 30.0) * 5.0, e * 160.0);
					float on = step(far_kind == 3 ? 0.55 : 0.86, h2(floor(q))) * step(0.25, fract(q.x)) * step(0.35, fract(q.y));
					s = mix(s, h2(floor(q) + 3.0) > 0.7 && far_kind == 3 ? vec3(0.3, 0.9, 1.0) : lit, on * (far_kind == 3 ? 0.8 : 0.45));
				}
				c = mix(s, hor, 0.55 * (1.0 - up));
			}
		}
	}
	COLOR = c;
}
"""
const FAR := {"none": 0, "hills": 1, "city": 2, "neoncity": 3, "forest": 4, "mesa": 5, "peaks": 6, "volcano": 7, "dunes": 8, "hall": 9, "space": 10, "sea": 0}

static var _index := {}
static var _base := 0
static var _tex := {}
static var _shaders := {}

static func shader(code: String) -> Shader:
	if not _shaders.has(code):
		var s := Shader.new()
		s.code = code
		_shaders[code] = s
	return _shaders[code]

static func _open() -> FileAccess:
	var f := FileAccess.open(PAK, FileAccess.READ)
	if f and _index.is_empty():
		var n := f.get_32()
		var d = JSON.parse_string(f.get_buffer(n).get_string_from_utf8())
		if d is Dictionary:
			_index = d
			_base = 4 + n
	return f

## The metres one picture covers.
static func metres(name_: String) -> float:
	if _index.is_empty():
		_open()
	return float(_index.get(name_, {"m": 4.0}).m)

## [colour + glow, relief]; kept for the places that share them, dropped by keep_only().
static func pictures(name_: String) -> Array:
	if _tex.has(name_):
		return _tex[name_]
	var f := _open()
	var got: Array = [null, null]
	if f and _index.has(name_):
		for k in 2:
			var at: Array = _index[name_]["ab"[k]]
			f.seek(_base + int(at[0]))
			var img := Image.new()
			if img.load_webp_from_buffer(f.get_buffer(int(at[1]))) == OK:
				img.generate_mipmaps()
				got[k] = ImageTexture.create_from_image(img)
	_tex[name_] = got
	return got

static func keep_only(names: Array) -> void:
	for k in _tex.keys():
		if not k in names:
			_tex.erase(k)

static func surface(name_: String, tint := Color.WHITE, opt := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader(SURFACE_FAR if opt.get("far", false) else SURFACE)
	var t := pictures(name_)
	m.set_shader_parameter("tex_a", t[0])
	m.set_shader_parameter("tex_b", t[1])
	m.set_shader_parameter("tint", tint)
	for k in opt:
		if k == "far":
			continue
		m.set_shader_parameter(k, opt[k])
	return m

static func prop(tint := Color.WHITE, glow := 1.6, rough := 0.7, far := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader(PROP_FAR if far else PROP)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("glow", glow)
	m.set_shader_parameter("rough", rough)
	return m
