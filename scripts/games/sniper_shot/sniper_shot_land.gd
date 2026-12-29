extends RefCounted

## Deadly Divas: the land itself (graphics pass, owner 2026-12-29: "fix the graphics"). Sky with real clouds,
## water that mirrors the sky and breaks on the shore, shores with a beach / cliff / ice edge, far islands,
## buttes and peaks as one mesh each, a lit city, the stone of the walls, and flat shadows for weak chips.
## Everything here is drawn by shaders that work out their own light, so a weak chip pays little for it.
## `cheap` (a weak chip): the ground and the walls take the sun in the vertex shader instead of Godot's lights.

const GAP := 26.0
const DIR := "res://games/sniper_shot/models/world/"
const KIND := {"cove": 0, "canyon": 1, "glacier": 2, "rooftop": 3}
const SUN_E := 1.15              # the sun's strength by day (World gives its lamp the same)
const AMB_E := 0.62

const WHICH := """#define KIND %d
"""

const SKY := """shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, fog_disabled, shadows_disabled;
uniform vec4 top : source_color; uniform vec4 mid : source_color; uniform vec4 low : source_color;
uniform vec4 sun_col : source_color; uniform vec3 sun_dir; uniform float stars = 0.0; uniform float cover = 0.5;
uniform vec4 cloud_lit : source_color; uniform vec4 cloud_dark : source_color;
uniform sampler2D ripple : filter_linear_mipmap, repeat_enable;
varying vec3 d;
void vertex() { d = VERTEX; }
float h(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
void fragment() {
	vec3 n = normalize(d);
	float y = max(n.y, 0.0);
	vec3 c = mix(low.rgb, mid.rgb, smoothstep(0.0, 0.20, y));
	c = mix(c, top.rgb, smoothstep(0.12, 0.70, y));
	float s = max(dot(n, sun_dir), 0.0);
	float s4 = s * s * s * s; s4 *= s4;
	c += sun_col.rgb * (s4 * s4 * s4 * 0.30 + s4 * 0.07);
	c += vec3(step(0.9975, h(floor(n * 260.0)))) * stars * smoothstep(0.05, 0.4, y);
	// the disc: a sun, or a moon with its grey seas
	float disc = smoothstep(0.99885, 0.9991, s);
	float seas = stars > 0.5 ? 0.62 + 0.5 * texture(ripple, n.xy * 5.0).b : 1.0;
	c = mix(c, (sun_col.rgb * 0.5 + 0.55) * seas, disc);
	if (n.y > 0.015) {
		vec2 p = n.xz / (n.y + 0.16) * 0.11;
		vec2 go = vec2(TIME * 0.0011, TIME * 0.0004);
		float a = texture(ripple, p + go).b * 0.66 + texture(ripple, p * 3.1 - go * 1.7).b * 0.34;
		float b = texture(ripple, p + go + sun_dir.xz * 0.022).b * 0.66 + texture(ripple, p * 3.1 - go * 1.7 + sun_dir.xz * 0.03).b * 0.34;
		float den = smoothstep(cover, cover + 0.17, a) * smoothstep(0.015, 0.11, n.y);
		vec3 cl = mix(cloud_dark.rgb, cloud_lit.rgb, clamp(0.55 + (a - b) * 5.0, 0.0, 1.0));
		c = mix(c, mix(cl, c, 0.12), den * 0.92);
	}
	ALBEDO = c;
}"""

## s4 = how far out from the middle of a shore, to the 4th power: 1 on the edge of its flat top.
const SHORE_FN := """
float shore4(vec2 p, float zc) { vec2 q = vec2(p.x / 10.5, (p.y - zc) / 7.0); q *= q; return q.x * q.x + q.y * q.y; }
"""
const WATER := """shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
uniform vec4 deep : source_color; uniform vec4 light : source_color;
uniform vec4 low : source_color; uniform vec4 mid : source_color;
uniform vec4 sun_col : source_color; uniform vec3 sun_dir; uniform float surf = 1.0; uniform float mirror = 0.62;
uniform sampler2D ripple : filter_linear_mipmap, repeat_enable;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
""" + SHORE_FN + """
void fragment() {
	vec3 v = w - CAMERA_POSITION_WORLD;
	float dist = length(v);
	v /= dist;
	vec3 t1 = texture(ripple, w.xz * 0.045 + vec2(TIME * 0.011, TIME * 0.007)).rgb;
	vec2 t2 = texture(ripple, w.xz * 0.16 + vec2(-TIME * 0.018, TIME * 0.022)).rg;
	vec2 sl = ((t1.rg - 0.5) * 0.42 + (t2 - 0.5) * 0.40) / (1.0 + dist * 0.022);
	vec3 n = normalize(vec3(-sl.x, 1.0, -sl.y));
	float up = clamp(-dot(v, n), 0.0, 1.0);
	float fr = 1.0 - up; fr = 0.04 + mirror * fr * fr * fr * fr;
	vec3 r = reflect(v, n);
	vec3 sky = mix(low.rgb, mid.rgb, smoothstep(0.0, 0.35, abs(r.y)));
	vec3 body = mix(deep.rgb, light.rgb, clamp(0.16 + (t1.b - 0.5) * 0.45 + (sl.x + sl.y) * 0.7, 0.0, 1.0));
	float foam = 0.0;
	if (surf > 0.0) {
		float s4 = min(shore4(w.xz, 3.4), shore4(w.xz, -GAPM - 3.4));
		float s = sqrt(sqrt(s4));
		float shallow = 1.0 - smoothstep(1.02, 1.62, s);
		body = mix(body, light.rgb * 1.08, shallow * 0.8 * surf);
		// surf: a wash line that comes and goes, and a thinner one behind it
		float wob = (t2.x - 0.5) * 0.30 + (t1.g - 0.5) * 0.22;
		float swell = sin(TIME * 0.7 + t1.b * 9.0) * 0.022;
		float e = s + wob * 0.16 + swell;
		foam = (1.0 - smoothstep(1.085, 1.125, e)) * 0.95 + smoothstep(1.17, 1.20, e) * (1.0 - smoothstep(1.20, 1.255, e)) * smoothstep(0.42, 0.62, t2.y) * 0.8;
		foam *= surf;
	}
	vec3 c = mix(body, sky, fr);
	float g = max(dot(r, sun_dir), 0.0);
	g *= g; g *= g; g *= g; g *= g;
	float g2 = g * g * g * g;
	c += sun_col.rgb * (g * 0.16 + g2 * g2 * 1.1);
	c += vec3(0.75) * smoothstep(0.80, 0.92, t1.b * 0.5 + t2.x * 0.62) * (1.0 - smoothstep(20.0, 70.0, dist)) * surf;
	c = mix(c, vec3(1.0, 0.99, 0.96) * (0.72 + 0.28 * sun_col.rgb), clamp(foam, 0.0, 1.0));
	ALBEDO = mix(c, low.rgb, smoothstep(60.0, 235.0, dist) * 0.92);
}"""

## The ground of both shores and their sides. KIND 0 cove, 1 canyon, 2 glacier, 3 roof. UV.x = 0 middle .. 1 edge.
const GROUND := """
uniform vec3 a : source_color; uniform vec3 b : source_color; uniform vec3 side : source_color; uniform vec3 side2 : source_color;
uniform vec3 neon : source_color;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
varying float rim;
void vertex() {
	rim = UV.x;
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	SUNLIGHT
}
void fragment() {
	vec3 g1 = texture(grain, w.xz * 0.33).rgb;
	vec3 g2 = texture(grain, w.xz * 0.055 + 0.31).rgb;
	float lay = smoothstep(0.60, 0.86, n.y);
	vec3 c;
	float gl = 0.0;
#if KIND == 0
	float green = smoothstep(0.50, 0.66, g2.g + (g1.r - 0.5) * 0.35) * (1.0 - smoothstep(0.62, 0.90, rim)) * smoothstep(0.8, 2.2, abs(abs(w.z + 13.0) - 13.0));
	c = mix(a, b, green * 0.85);
	c *= 0.93 + 0.14 * g2.g + (1.0 - green) * 0.045 * sin((w.z + w.x * 0.35 + g2.g * 5.0) * 8.0);
	c *= 0.80 + 0.40 * g1.r;
	c = mix(c, c * vec3(0.55, 0.52, 0.52), 1.0 - smoothstep(-0.46, -0.20, w.y));
#elif KIND == 1
	vec3 topc = mix(a, b, smoothstep(0.35, 0.65, g2.g));
	topc *= mix(0.62, 1.0, smoothstep(0.02, 0.22, g1.b)) * (0.80 + 0.40 * g1.r);
	float st = texture(grain, vec2(0.137, w.y * 0.055 + g2.g * 0.05)).g;
	float fine = texture(grain, vec2((w.x + w.z) * 0.05, w.y * 0.21)).r;
	vec3 wall = mix(side, side2, smoothstep(0.38, 0.62, st)) * (0.68 + 0.6 * fine);
	c = mix(wall, topc, lay);
#elif KIND == 2
	vec3 topc = mix(a, b, smoothstep(0.42, 0.70, g2.g) * 0.55) * (0.94 + 0.10 * g1.r);
	topc += vec3(0.25) * step(0.86, g1.r) * step(0.6, g1.g);
	float st = texture(grain, vec2((w.x + w.z) * 0.035, w.y * 0.32)).g;
	vec3 wall = mix(side, side2, clamp(st * 1.1 + (w.y + 0.5) * 0.35, 0.0, 1.0)) * (0.86 + 0.25 * texture(grain, vec2((w.x - w.z) * 0.11, w.y * 0.11)).b);
	c = mix(wall, topc, lay);
#else
	c = mix(a, b, g2.g) * (0.72 + 0.56 * g1.r);
	vec2 q = abs(fract(w.xz / vec2(3.15, 3.3) + vec2(0.5, 0.03)) - 0.5);
	c *= 0.72 + 0.28 * smoothstep(0.0, 0.012, min(q.x, q.y));
	float z = w.z > -13.0 ? w.z : -26.0 - w.z;
	float line = 1.0 - smoothstep(0.0, 0.02, abs(z + 2.55) - 0.10);
	c = mix(c, vec3(0.55, 0.40, 0.06) * (step(0.5, fract((w.x + z) * 1.1)) * 0.9 + 0.1), line * (0.55 + 0.45 * g1.r));
	gl = smoothstep(0.66, 0.74, g2.g) * lay;      // puddles, with the neon in them
	c = mix(c, c * 0.35, gl);
#endif
	SHOW
#if KIND == 3
	vec3 vv = normalize(w - CAMERA_POSITION_WORLD);
	float f = 1.0 - clamp(-vv.y, 0.0, 1.0);
	EMIT(neon * gl * (0.05 + 0.40 * f * f * f * f));
#endif
}"""

## The stone of the walls: one block's picture, its own tone, dirt at the foot, snow on top where it is cold.
const STONE := """
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 foot : source_color; uniform float snow = 0.0;
varying vec4 tone;
varying vec2 uv;
void vertex() {
	uv = UV * vec2(3.0, 2.0);
	tone = COLOR;
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	SUNLIGHT
}
void fragment() {
	vec3 c = texture(tex, uv).rgb * tone.rgb;
	float g = texture(grain, vec2(w.x + w.z, w.y) * 0.13).g;
	c *= 0.74 + 0.50 * g;
	c = mix(c, foot * (0.5 + 0.5 * c.g), (1.0 - smoothstep(0.0, 0.55, w.y + (g - 0.5) * 0.7)) * 0.55);
	c = mix(c, vec3(0.92, 0.95, 1.0), snow * smoothstep(0.6, 0.8, n.y));
	SHOW
}"""

const LIT_HEAD := """shader_type spatial;
render_mode specular_disabled, diffuse_lambert;
varying vec3 w; varying vec3 n;
#define SUNLIGHT
#define SHOW ALBEDO = c; ROUGHNESS = 1.0;
#define EMIT(x) EMISSION = x;
"""
const CHEAP_HEAD := """shader_type spatial;
render_mode unshaded, shadows_disabled;
varying vec3 w; varying vec3 n; varying vec3 lit;
uniform vec3 to_sun; uniform vec3 sun_c : source_color; uniform vec3 amb_c : source_color; uniform vec2 power;
uniform vec4 lamp = vec4(0.0); uniform vec3 lamp_c : source_color = vec3(1.0, 0.6, 0.3);
#define SUNLIGHT lit = sun_c * power.x * max(dot(n, to_sun), 0.0) + amb_c * power.y;
#define SHOW vec3 lv = lamp.xyz - w; ALBEDO = c * (lit + lamp_c * lamp.w * max(0.0, 1.0 - dot(lv, lv) / 90.0));
#define EMIT(x) ALBEDO += x;
"""

## Far land: islands, buttes, peaks. Its own sun, and the air between: the further, the more it takes the sky's colour.
const FAR := """shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
uniform vec3 to_sun; uniform vec3 sun_c : source_color; uniform vec3 amb_c : source_color; uniform vec3 haze : source_color;
uniform vec3 a : source_color; uniform vec3 b : source_color; uniform vec3 c2 : source_color;
uniform float thick = 0.004; uniform float most = 0.75; uniform float base = 0.0;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
varying vec3 w; varying vec3 n;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; n = NORMAL; }
void fragment() {
	vec3 nn = normalize(n);
	vec3 g = texture(grain, vec2(w.x + w.z * 0.6, w.y * 1.3 + w.z * 0.5) * 0.022).rgb;
	vec3 c;
#if KIND == 0
	c = mix(a, b, smoothstep(0.35, 0.7, g.g + (nn.y - 0.7) * 0.5));
	c = mix(c, c2, (1.0 - smoothstep(0.40, 0.62, nn.y + (g.r - 0.5) * 0.3)) * 0.8);
	c = mix(vec3(0.80, 0.66, 0.42), c, smoothstep(0.2, 1.6, w.y - base));
	c *= 0.62 + 0.76 * g.r;
#elif KIND == 1
	float st = texture(grain, vec2(0.137, w.y * 0.021 + g.g * 0.03)).g;
	float fine = texture(grain, vec2((w.x + w.z) * 0.012, w.y * 0.085)).r;
	c = mix(a, b, smoothstep(0.36, 0.64, st));
	c = mix(c, c2, smoothstep(0.70, 0.92, nn.y));
	c *= 0.62 + 0.72 * fine;
#else
	float sn = smoothstep(0.42, 0.62, nn.y + (g.g - 0.5) * 0.75 + (w.y - 24.0) * 0.006);
	c = mix(mix(a, b, g.r), c2, sn);
	c *= 0.86 + 0.26 * g.r;
#endif
	float l = max(dot(nn, to_sun), 0.0);
	c *= sun_c * l * 1.15 + amb_c * (0.45 + 0.25 * nn.y);
	float dist = length(w - CAMERA_POSITION_WORLD);
	float air = (1.0 - exp(-dist * thick)) * mix(1.0, 0.62, clamp((w.y - base) / 60.0, 0.0, 1.0));
	ALBEDO = mix(c, haze, min(air, most));
}"""

## The city: every tower in one draw. The windows are worked out from the place, no two storeys alike.
const TOWERS := """shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
uniform vec3 haze : source_color; uniform vec3 wall : source_color; uniform float skull = 0.0;
varying vec3 w; varying vec3 n; varying float id; varying float top;
float h1(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n = NORMAL;
	id = COLOR.r * 97.0;
	top = MODEL_MATRIX[3].y + length(MODEL_MATRIX[1].xyz) * 0.5;
}
void fragment() {
	float dist = length(w - CAMERA_POSITION_WORLD);
	vec3 c;
	if (n.y > 0.5) {
		c = wall * 0.75;
	} else {
		float u = abs(n.x) > 0.5 ? w.z : w.x;
		float style = floor(h1(vec2(id, 3.0)) * 3.0);
		vec2 q = vec2(u / (style == 1.0 ? 3.1 : 1.7), (top - w.y) / 2.7);
		vec2 cell = floor(q);
		vec2 f = fract(q);
		vec2 aa = clamp(fwidth(q) * 0.75, vec2(0.01), vec2(0.5));
		vec2 lo = style == 1.0 ? vec2(0.05, 0.22) : vec2(0.20, 0.20);
		vec2 in_ = smoothstep(lo - aa, lo + aa, f) * (1.0 - smoothstep(1.0 - lo - aa, 1.0 - lo + aa, f));
		float win = in_.x * in_.y;
		float r = h1(cell + floor(id) + (abs(n.x) > 0.5 ? 31.0 : 0.0));
		float r2 = fract(r * 17.3);
		vec3 glow = r2 < 0.62 ? vec3(1.0, 0.66, 0.30) : (r2 < 0.84 ? vec3(0.42, 0.78, 1.0) : vec3(1.0, 0.34, 0.66));
		glow = mix(glow, vec3(0.35, 1.0, 0.5), skull);
		float on = step(0.64, r) * (0.30 + 0.70 * fract(r * 7.7)) * step(0.35, q.y);
		float side = abs(n.x) > 0.5 ? 0.82 : 1.0;
		c = wall * side * (0.85 + 0.35 * smoothstep(-30.0, 20.0, w.y));
		c = mix(c, mix(wall * 0.45 + vec3(0.01, 0.015, 0.03), glow, on), win);
		c += glow * on * 0.10 * (1.0 - win);
		// light from the street climbs the first storeys, and some roofs wear a line of neon
		c += vec3(0.55, 0.20, 0.28) * exp(-(w.y + 30.0) * 0.16) * 0.8 * (1.0 - 0.6 * skull);
		float edge = 1.0 - smoothstep(0.18, 0.34, top - w.y);
		vec3 ne = fract(id * 1.7) < 0.5 ? vec3(1.0, 0.22, 0.62) : vec3(0.22, 0.80, 1.0);
		c += ne * edge * step(0.55, fract(id * 3.1)) * (1.0 - skull * 0.7);
	}
	ALBEDO = mix(c, haze, (1.0 - exp(-dist * 0.0060)) * 0.80);
}"""

const STREET := """shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
uniform vec3 haze : source_color;
varying vec3 w;
float h1(float p) { return fract(sin(p * 91.17) * 43758.5453); }
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
vec3 road(float across, float along, float k) {
	float lane = abs(across);
	vec3 c = vec3(0.020, 0.018, 0.034) * (1.0 - smoothstep(3.2, 3.6, lane)) + vec3(0.05, 0.03, 0.05) * smoothstep(3.2, 3.6, lane);
	float d = across > 0.0 ? 1.0 : -1.0;
	float s = along / 11.0 - TIME * (0.55 + 0.25 * h1(k)) * d;
	float car = step(0.62, h1(floor(s) + k * 7.0 + d));
	float f = fract(s);
	float body = smoothstep(0.30, 0.36, f) * (1.0 - smoothstep(0.42, 0.56, f)) * (1.0 - smoothstep(0.5, 1.3, abs(lane - 1.6)));
	c += (d > 0.0 ? vec3(1.0, 0.85, 0.6) : vec3(1.0, 0.10, 0.08)) * body * car * 1.3;
	float lamp = abs(fract(along / 9.0) - 0.5) * 9.0;
	float l = length(vec2(lamp, lane - 3.4));
	return c + vec3(1.0, 0.55, 0.22) * (0.10 / (0.12 + l * l) + 0.05);
}
void fragment() {
	float kx = round((w.x - 13.0) / 26.0);
	float kz = round((w.z + 13.0) / 32.8);
	float ax = w.x - 13.0 - kx * 26.0;
	float az = w.z + 13.0 - kz * 32.8;
	vec3 c = vec3(0.030, 0.022, 0.045);
	if (abs(ax) < 5.0) c = road(ax, w.z, kx);
	if (abs(az) < 5.0 && abs(az) < abs(ax)) c = max(c, road(az, w.x, kz + 40.0));
	float dist = length(w - CAMERA_POSITION_WORLD);
	ALBEDO = mix(c, haze, (1.0 - exp(-dist * 0.0060)) * 0.80);
}"""

## Weak chips: a thing's own shape laid flat on the ground, away from the sun. The stencil keeps it one even
## tone where shapes overlap; off the shore it is not drawn.
const FLAT_SHADOW := """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
stencil_mode read, compare_not_equal, write, 9;
uniform vec3 to_sun; uniform float power = 0.4; uniform vec3 tone : source_color; uniform float roof = 0.0;
varying vec3 w;
""" + SHORE_FN + """
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w.xz -= to_sun.xz / max(to_sun.y, 0.42) * max(w.y, 0.0);
	w.y = 0.018;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
}
void fragment() {
	float zc = w.z > -13.0 ? 3.4 : -GAPM - 3.4;
	if (roof > 0.5 ? max(abs(w.x) - 9.4, abs(w.z - zc) - 6.55) > 0.0 : shore4(w.xz, zc) > 0.86) discard;
	ALBEDO = tone;
	ALPHA = power;
}"""

## The black tube round the scope's glass, right before the eye and drawn first: the world behind it costs nothing.
const TUBE := """shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform vec2 hole = vec2(1.0);
void vertex() { POSITION = vec4(VERTEX.xy * mix(hole * 1.03, vec2(4.0), UV.x), 1.0, 1.0); }
void fragment() { ALBEDO = vec3(0.0); }"""

static func tube() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 64:
		var a := Vector3(cos(TAU * k / 64.0), sin(TAU * k / 64.0), 0)
		var b := Vector3(cos(TAU * (k + 1) / 64.0), sin(TAU * (k + 1) / 64.0), 0)
		for q in [[a, 0.0], [b, 0.0], [b, 1.0], [a, 0.0], [b, 1.0], [a, 1.0]]:
			st.set_uv(Vector2(q[1], 0))
			st.add_vertex(q[0])
	var mat := fill(TUBE, {})
	mat.render_priority = -128
	var mi := _put(st.commit(), mat)
	mi.custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)
	return mi

static var _made := {}

static func shader(code: String) -> Shader:
	if not _made.has(code):
		var s := Shader.new()
		s.code = code.replace("GAPM", "%.1f" % GAP)
		_made[code] = s
	return _made[code]

static func pic(n: String) -> Texture2D:
	return load(DIR + n + ".webp")

static func fill(code: String, p: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader(code)
	for k in p:
		m.set_shader_parameter(k, p[k])
	return m

# ---------- the materials ----------

static func sky(l: Dictionary, sun: Vector3) -> ShaderMaterial:
	return fill(SKY, {"top": Color(str(l.sky[0])), "mid": Color(str(l.sky[1])), "low": Color(str(l.sky[2])), "sun_col": Color(str(l.sun)),
		"sun_dir": sun, "stars": float(l.stars), "cover": float(l.cover), "cloud_lit": Color(str(l.cloud[0])), "cloud_dark": Color(str(l.cloud[1])), "ripple": pic("ripple")})

static func water(l: Dictionary, sun: Vector3, surf: float) -> ShaderMaterial:
	return fill(WATER, {"deep": Color(str(l.water[0])), "light": Color(str(l.water[1])), "low": Color(str(l.sky[2])), "mid": Color(str(l.sky[1])),
		"sun_col": Color(str(l.sun)) * (1.0 if float(l.stars) < 0.5 else 0.45), "sun_dir": sun, "surf": surf, "mirror": float(l.get("mirror", 0.62)), "ripple": pic("ripple")})

static func _light(l: Dictionary, sun: Vector3, cheap: bool) -> Dictionary:
	if not cheap:
		return {}
	return {"to_sun": sun, "sun_c": Color(str(l.sun)), "amb_c": Color(str(l.amb)), "power": Vector2(sun_power(l), AMB_E)}

static func sun_power(l: Dictionary) -> float:
	return SUN_E if float(l.stars) < 0.5 else SUN_E * 0.72

static func ground(id: String, l: Dictionary, sun: Vector3, cheap: bool) -> ShaderMaterial:
	var code := (CHEAP_HEAD if cheap else LIT_HEAD) + WHICH % KIND[id] + GROUND
	var p := _light(l, sun, cheap)
	p.merge({"a": Color(str(l.soil[0])), "b": Color(str(l.soil[1])), "side": Color(str(l.rock[0])), "side2": Color(str(l.rock[1])), "grain": pic("grain"), "neon": Color(str(l.sky[2]))})
	return fill(code, p)

static func stone(id: String, l: Dictionary, sun: Vector3, cheap: bool) -> ShaderMaterial:
	var p := _light(l, sun, cheap)
	p.merge({"tex": pic("block"), "grain": pic("grain"), "foot": Color(str(l.soil[0])).darkened(0.35), "snow": 1.0 if id == "glacier" else 0.0})
	return fill((CHEAP_HEAD if cheap else LIT_HEAD) + STONE, p)

static func flat_shadow(id: String, l: Dictionary, sun: Vector3) -> ShaderMaterial:
	return fill(FLAT_SHADOW, {"to_sun": sun, "power": 0.46 if float(l.stars) < 0.5 else 0.5, "tone": Color(str(l.amb)).darkened(0.86), "roof": 1.0 if id == "rooftop" else 0.0})

static func _far(id: String, l: Dictionary, sun: Vector3, base: float) -> ShaderMaterial:
	var code := FAR.replace("render_mode", WHICH % KIND[id] + "render_mode")
	return fill(code, {"to_sun": sun, "sun_c": Color(str(l.sun)), "amb_c": Color(str(l.amb)), "haze": Color(str(l.sky[2])).lerp(Color(str(l.sky[1])), 0.35),
		"a": Color(str(l.far[0])), "b": Color(str(l.far[1])), "c2": Color(str(l.far[2])), "grain": pic("grain"), "base": base,
		"thick": float(l.far[3]), "most": float(l.far[4])})

# ---------- shapes ----------

## A grid of points turned into a smooth mesh. pts: rows of the same length; wrap: the last column meets the first.
static func sheet(pts: Array, wrap: bool, uv_row: Array = []) -> ArrayMesh:
	var rows := pts.size()
	var cols: int = pts[0].size()
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	for r in rows:
		for c in cols:
			var p: Vector3 = pts[r][c]
			v.append(p)
			var l: Vector3 = pts[r][(c - 1 + cols) % cols] if wrap or c > 0 else p
			var g: Vector3 = pts[r][(c + 1) % cols] if wrap or c < cols - 1 else p
			var d: Vector3 = pts[maxi(0, r - 1)][c]
			var u: Vector3 = pts[mini(rows - 1, r + 1)][c]
			var nn := (u - d).cross(g - l)
			nn = Vector3.UP if nn.length() < 0.000001 else nn.normalized()
			n.append(nn)
			uv.append(Vector2(uv_row[r] if not uv_row.is_empty() else 0.0, 0.0))
	for r in rows - 1:
		for c in (cols if wrap else cols - 1):
			var a := r * cols + c
			var b := r * cols + (c + 1) % cols
			ix.append_array([a, b, a + cols, b, b + cols, a + cols])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

static func _noise(s: int, f: float, oct: int = 4, ridged: bool = false) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = s
	n.frequency = f
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.fractal_type = FastNoiseLite.FRACTAL_RIDGED if ridged else FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = oct
	return n

## One shore. Its top is flat out to the same line as ever (the rules and the animals count on it); past that a
## beach runs into the water, a cliff drops to the river, or an ice shelf hangs over the sea.
static func shore(s: int, id: String, deep: float) -> ArrayMesh:
	var back := 1.0 if s == 0 else -1.0
	var z0 := 0.0 if s == 0 else -GAP
	# [how far out (1 = the edge of the flat top), height, how much the edge wanders]
	var prof: Array
	match id:
		"cove":
			prof = [[0.0, 0.0, 0.0], [0.5, 0.0, 0.0], [0.80, 0.0, 0.0], [0.955, 0.0, 0.0], [1.0, -0.05, 0.2], [1.045, -0.17, 0.5], [1.09, -0.36, 0.8], [1.15, -0.62, 1.0], [1.30, -1.2, 1.0]]
		"canyon":
			prof = [[0.0, 0.0, 0.0], [0.5, 0.0, 0.0], [0.93, 0.0, 0.0], [1.0, 0.0, 0.5], [1.02, -0.35, 1.0], [0.985, -1.5, 1.2], [1.03, -1.9, 1.5], [1.0, -4.6, 1.6], [1.07, -5.2, 1.9], [1.05, -9.0, 2.0], [1.16, -10.0, 2.4], [1.20, -13.0, 2.6], [1.55, deep - 0.5, 3.0]]
		_:
			prof = [[0.0, 0.0, 0.0], [0.5, 0.0, 0.0], [0.93, 0.0, 0.0], [1.0, -0.02, 0.6], [1.03, -0.12, 1.0], [1.02, -0.32, 1.4], [0.985, -0.5, 1.4], [0.97, -1.3, 1.2]]
	var wob := _noise(31 + s * 7, 0.9 if id != "glacier" else 1.3, 3)
	var rows := []
	var uvs := []
	var n := 88
	for p in prof:
		var row := []
		for i in n:
			var a := -TAU * i / n * back
			var r: float = p[0]
			r *= 1.0 + wob.get_noise_3d(cos(a) * 2.0, float(p[1]) * 0.35, sin(a) * 2.0) * 0.075 * float(p[2])
			var q := Vector2(signf(cos(a)) * pow(absf(cos(a)), 0.5) * 10.5, signf(sin(a)) * pow(absf(sin(a)), 0.5) * 7.0) * r
			row.append(Vector3(q.x, float(p[1]), z0 + back * (3.4 + q.y)))
		rows.append(row)
		uvs.append(minf(1.0, float(p[0])))
	return sheet(rows, true, uvs)

## Land all round, far off: height(angle, 0 near .. 1 far, x, z) in metres above `base`.
static func ring(r0: float, r1: float, cols: int, rows: int, base: float, height: Callable) -> ArrayMesh:
	var pts := []
	for r in rows:
		var k := float(r) / (rows - 1)
		var rad := lerpf(r0, r1, k)
		var row := []
		for c in cols:
			var a := -TAU * c / cols
			var x := cos(a) * rad
			var z := sin(a) * rad
			row.append(Vector3(x, base + float(height.call(a, k, x, z)), z - GAP / 2.0))
		pts.append(row)
	return sheet(pts, true)

static func far_islands(l: Dictionary, sun: Vector3) -> MeshInstance3D:
	var ridge := _noise(5, 0.021, 4, true)
	var gap := _noise(9, 1.0, 2)
	var h := func(a: float, k: float, x: float, z: float) -> float:
		var land := smoothstep(-0.14, 0.20, gap.get_noise_2d(cos(a) * 2.6, sin(a) * 2.6))
		return -3.0 + land * pow(sin(PI * k), 0.8) * (8.0 + 26.0 * maxf(0.0, ridge.get_noise_2d(x, z) * 0.5 + 0.5))
	return _put(ring(95, 205, 200, 15, 0.0, h), _far("cove", l, sun, -0.6))

static func far_peaks(l: Dictionary, sun: Vector3) -> MeshInstance3D:
	var ridge := _noise(12, 0.0125, 5, true)
	var big := _noise(3, 1.0, 2)
	var h := func(a: float, k: float, x: float, z: float) -> float:
		var tall := 0.55 + 0.75 * clampf(big.get_noise_2d(cos(a) * 2.2, sin(a) * 2.2) + 0.5, 0.0, 1.0)
		var r := clampf(ridge.get_noise_2d(x, z) * 0.5 + 0.5, 0.0, 1.0)
		return -4.0 + smoothstep(0.0, 0.62, k) * (8.0 + 62.0 * r * r) * tall
	return _put(ring(88, 235, 220, 20, 0.0, h), _far("glacier", l, sun, -0.6))

## Buttes: a skirt of rubble, a cliff, a ledge, a second cliff, a flat top. All of them one mesh.
static func buttes(l: Dictionary, sun: Vector3, floor_y: float) -> MeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 14
	var bump := _noise(8, 0.09, 4)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var made := []
	for i in 34:
		var a := TAU * i / 34.0 + rng.randf_range(-0.07, 0.07)
		var d := rng.randf_range(58, 92) if i % 2 == 0 else rng.randf_range(105, 165)
		var at := Vector2(cos(a) * d, sin(a) * d - GAP / 2.0)
		if absf(at.y + GAP / 2.0) < 14.0 and d < 100.0:      # the river's way out
			continue
		var r := rng.randf_range(9, 17) * (1.0 if d < 100.0 else 1.6)
		var h := rng.randf_range(20, 34) * (1.0 if d < 100.0 else 1.45)
		var slim := rng.randf_range(0.55, 0.85)
		var prof := [[1.85, 0.0], [1.35, 0.13], [1.06, 0.26], [1.0, 0.28], [0.97, 0.58], [0.93, 0.60], [slim + 0.10, 0.63], [slim, 0.66], [slim * 0.96, 0.97], [slim * 0.90, 1.0], [0.0, 1.015]]
		var rows := []
		var stretch := rng.randf_range(0.75, 1.5)
		for p in prof:
			var row := []
			for c in 30:
				var b := TAU * c / 30.0      # (these rows climb inwards)
				var dir := Vector2(cos(b) * stretch, sin(b))
				var y: float = float(p[1]) * h
				var wob := bump.get_noise_3d(at.x + dir.x * 14.0, y * 0.12, at.y + dir.y * 14.0) * 0.55 + 1.0
				var q := dir.rotated(a) * r * float(p[0]) * wob
				row.append(Vector3(at.x + q.x, floor_y + y, at.y + q.y))
			rows.append(row)
		st.append_from(sheet(rows, true), 0, Transform3D())
		made.append(at)
	return _put(st.commit(), _far("canyon", l, sun, floor_y))

## The canyon's bed, with a channel down its middle for the river.
static func canyon_floor(l: Dictionary, sun: Vector3, floor_y: float) -> MeshInstance3D:
	var bump := _noise(21, 0.05, 3)
	var rows := []
	for r in 41:
		var row := []
		for c in 41:
			var x := (c - 20) * 12.0
			var z := (absf(r - 20.0) / 20.0) ** 1.7 * 240.0 * signf(r - 20.0) - GAP / 2.0
			var off := absf(z + GAP / 2.0 + sin(x * 0.03) * 7.0)
			row.append(Vector3(x, floor_y - 2.2 * (1.0 - smoothstep(4.0, 10.0, off)) + bump.get_noise_2d(x, z) * 2.0 * smoothstep(8.0, 30.0, off), z))
		rows.append(row)
	return _put(sheet(rows, false), _far("canyon", l, sun, floor_y))

## Blocks of towers between streets; the two roofs of the duel stand in the same grid.
static func city(l: Dictionary, skull: bool) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var at := []
	for i in range(-6, 7):
		for j in range(-5, 6):
			var mid := Vector2(i * 26.0, 3.4 + j * 32.8)
			if i == 0 and (j == 0 or j == -1):
				at.append([Vector3(mid.x, 0.0, mid.y), Vector3(18.9, 29.7, 13.1), 0.42 + j * 0.3])
				continue
			var d := Vector2(mid.x, mid.y + GAP / 2.0).length()
			var parts := 1 if rng.randf() < 0.45 else 2
			for k in parts:
				var w := Vector3(rng.randf_range(11.0, 17.5), 0, rng.randf_range(16.0, 23.0) if parts == 1 else rng.randf_range(8.0, 11.0))
				var h := rng.randf_range(17.0, 40.0) + clampf(d - 45.0, 0.0, 90.0) * 0.26
				if i == 0 and absi(j) < 3:       # right behind a duellist: lower, so the sky frames her
					h = rng.randf_range(20.0, 30.0)
				if rng.randf() < 0.12:
					h *= 1.35
				at.append([Vector3(mid.x + rng.randf_range(-1.5, 1.5), 0, mid.y + (0.0 if parts == 1 else (k - 0.5) * 12.6)), Vector3(w.x, h, w.z), rng.randf()])
				if rng.randf() < 0.5:            # a smaller storey on its roof
					at.append([Vector3(mid.x, h, mid.y + (0.0 if parts == 1 else (k - 0.5) * 12.6)), Vector3(w.x * 0.55, rng.randf_range(3.0, 8.0), w.z * 0.55), rng.randf()])
	var box := BoxMesh.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = box
	mm.instance_count = at.size()
	for i in at.size():
		var p: Vector3 = at[i][0]
		var s: Vector3 = at[i][1]
		mm.set_instance_transform(i, Transform3D(Basis().scaled(s), Vector3(p.x, -30.0 + p.y + s.y / 2.0, p.z)))
		mm.set_instance_color(i, Color(float(at[i][2]), 0, 0))
	var haze := Color(str(l.sky[2])).lerp(Color(str(l.sky[1])), 0.45)
	var t := MultiMeshInstance3D.new()
	t.multimesh = mm
	t.material_override = fill(TOWERS, {"haze": haze, "wall": Color(str(l.far[0])), "skull": 1.0 if skull else 0.0})
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := PlaneMesh.new()
	pm.size = Vector2(520, 520)
	var street := _put(pm, fill(STREET, {"haze": haze}))
	street.position = Vector3(0, -30.0, -GAP / 2.0)
	return [t, street]

static func _put(m: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

# ---------- fewer draws ----------

## Joins everything under `root` that never moves and shares a material into one mesh per side of the water.
## overlay: the flat shadow for a weak chip (only what casts a shadow gets it).
static func join(root: Node3D, overlay: Material = null) -> void:
	var groups := {}
	_collect(root, root, Transform3D.IDENTITY, groups)
	for k in groups:
		var g: Dictionary = groups[k]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for p in g.parts:
			st.append_from(p[0], p[1], p[2])
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = g.mat
		if g.cast:
			mi.material_overlay = overlay
		else:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		for n in g.nodes:
			if is_instance_valid(n) and not n.is_queued_for_deletion():
				n.queue_free()
				n.visible = false

static func _collect(root: Node3D, n: Node3D, x: Transform3D, groups: Dictionary) -> void:
	for c in n.get_children():
		if not (c is Node3D) or c.has_meta("keep"):
			continue
		var cx: Transform3D = x * (c as Node3D).transform
		if c is MeshInstance3D and c.mesh != null and c.visible:
			for i in c.mesh.get_surface_count():
				var m: Material = c.material_override
				if m == null:
					m = c.get_surface_override_material(i)
				if m == null:
					m = c.mesh.surface_get_material(i)
				var cast: bool = c.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var key := "%d|%s|%s" % [m.get_instance_id() if m != null else 0, cast, cx.origin.z > -GAP / 2.0]
				if not groups.has(key):
					groups[key] = {"mat": m, "cast": cast, "parts": [], "nodes": []}
				groups[key].parts.append([c.mesh, i, cx])
				groups[key].nodes.append(c)
		_collect(root, c, cx, groups)
