extends RefCounted

## Last Shift 3D: every material (from Turned 3D). One surface shader draws all rooms from two texture arrays
## (games/last_shift2/tex/surfaces.pak, painted by tools/last_shift2_textures.py); the light panels, screens
## and LEDs are LIT; people have cloth, skin and hair shaders. `level` 0 Low .. 3 Ultra picks
## the size of the pictures and which costly parts of a shader are compiled in at all.

const Build = preload("res://scripts/games/last_shift2/last_shift2_mesh.gd")
const PAK := "res://games/last_shift2/tex/surfaces.pak"
const TEX := "res://games/last_shift2/tex/"

const SURFACE := "shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2DArray tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tex_b : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float wet = 0.0;
uniform float rain = 0.0;
uniform float clock = 0.0;
varying flat vec2 v_id;
varying vec3 v_world;
varying float v_up;
void vertex() {
	v_id = UV2;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_up = (MODEL_NORMAL_MATRIX * NORMAL).y;
}
#ifdef RIPPLES
vec2 ripple(vec2 p, float t) {
	vec2 c = floor(p);
	vec2 f = fract(p) - 0.5;
	float r1 = fract(sin(dot(c, vec2(12.99, 78.23))) * 43758.5);
	float r2 = fract(r1 * 91.7);
	vec2 d = f - (vec2(r1, r2) - 0.5) * 0.5;
	float k = fract(t + r1);
	float l = length(d);
	float w = sin((l - k * 0.45) * 60.0) * smoothstep(0.10, 0.0, abs(l - k * 0.45)) * (1.0 - k);
	return d / max(l, 0.001) * w;
}
#endif
void fragment() {
	vec2 uv = UV;
	float metal = step(1.5, v_id.y);
	float out_ = v_id.y - 2.0 * metal;
#ifdef PARALLAX
	float far = length(VERTEX);
	if (far < 14.0 && metal < 0.5) {
		vec3 vt = vec3(dot(VIEW, TANGENT), -dot(VIEW, BINORMAL), dot(VIEW, NORMAL));
		vec2 st = -vt.xy / max(vt.z, 0.28) * 0.018 / 6.0 * smoothstep(14.0, 6.0, far);
		float h = 1.0;
		float t = 0.0;
		for (int i = 0; i < 6; i++) {
			t = texture(tex_a, vec3(uv, v_id.x)).a;
			if (t >= h) { break; }
			h -= 1.0 / 6.0;
			uv += st;
		}
	}
#endif
	vec4 a = texture(tex_a, vec3(uv, v_id.x));
	vec4 b = texture(tex_b, vec3(uv, v_id.x));
	vec4 big = texture(noise_tex, v_world.xz * 0.037 + vec2(v_world.y * 0.051, v_world.y * 0.023));
	vec3 tint = pow(COLOR.rgb, vec3(1.75));
	vec3 col = a.rgb * tint * mix(0.74, 1.22, big.r);
	vec3 n = vec3(b.xy * 2.0 - 1.0, 0.0);
	float rough = b.z;
	float w = wet * out_ * (1.0 - metal * 0.6);
	float flat_ = smoothstep(0.6, 0.97, v_up);
	// rain soaks in, then stands in the low places
	float soak = w * mix(0.55 + 0.45 * big.g, 1.0, flat_);
	col *= mix(1.0, 0.56, soak * (1.0 - metal));
	rough = mix(rough, rough * 0.52, soak);
	float pool = smoothstep(0.50, 0.66, big.g * 0.95 + (0.55 - a.a) * 0.30) * flat_ * w;
	rough = mix(rough, 0.035, pool);
	col *= mix(1.0, 0.55, pool);
	n.xy *= 1.0 - pool * 0.96;
#ifdef RIPPLES
	if (rain > 0.01 && flat_ > 0.5) {
		n.xy += (ripple(v_world.xz * 2.7, clock * 1.3) + ripple(v_world.xz * 3.9 + 7.3, clock * 1.7)) * rain * pool * 0.35;
	}
#endif
	n.z = sqrt(max(0.0, 1.0 - dot(n.xy, n.xy)));
	ALBEDO = col;
	NORMAL_MAP = n * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.0;
	ROUGHNESS = clamp(rough, 0.03, 1.0);
	METALLIC = metal * 0.85;
	SPECULAR = 0.5;
	AO = b.w * COLOR.a;
	AO_LIGHT_AFFECT = 0.45;
}
"

const GLASS := "shader_type spatial;
render_mode blend_mix, diffuse_lambert, specular_schlick_ggx, cull_disabled, depth_draw_never;
varying vec3 v_t;
void vertex() { v_t = COLOR.rgb; }
void fragment() {
	float f = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0);
	float s = smoothstep(0.55, 0.60, fract((UV.x + UV.y) * 0.55)) * smoothstep(0.78, 0.70, fract((UV.x + UV.y) * 0.55));
	ALBEDO = v_t;
	ALPHA = 0.16 + 0.45 * f + 0.05 * s;
	ROUGHNESS = 0.05;
	SPECULAR = 0.8;
}
"

## Things that give light: COLOR as it is, `power` times. The ceiling lamps follow the room (lit), beacons turn, LEDs blink.
const LIT := "shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform float power = 1.6;
uniform float lit = 1.0;
uniform vec3 shine : source_color = vec3(1.0);
uniform float clock = 0.0;
uniform float blink = 0.0;
varying vec3 v_c;
varying float v_k;
void vertex() {
	v_c = COLOR.rgb;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float r = fract(sin(dot(floor(w * 9.0), vec3(12.98, 78.23, 37.71))) * 43758.5);
	v_k = mix(1.0, 0.25 + step(0.35, fract(clock * (0.6 + r * 2.2) + r * 9.0)), blink);
}
void fragment() {
	ALBEDO = v_c * shine * (0.06 + power * lit * v_k);
}
"

## Soft shade on the floor (UV metres from the middle, UV2 half size).
const SHADE := "shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
varying float v_k;
void vertex() { v_k = COLOR.r; }
void fragment() {
	vec2 q = max(abs(UV) - UV2 + 0.10, 0.0);
	ALBEDO = vec3(0.0);
	ALPHA = v_k * pow(clamp(1.0 - length(q) / 0.34, 0.0, 1.0), 1.4);
}
"

## Blood on floors and walls: a MultiMesh of flat cards. INSTANCE_CUSTOM = (cell 0..7, dried 0..1, frost, -).
const BLOOD := "shader_type spatial;
render_mode blend_mix, depth_draw_never, diffuse_burley, specular_schlick_ggx, shadows_disabled;
uniform sampler2D tex : filter_linear_mipmap;
varying flat vec4 v_c;
void vertex() {
	v_c = INSTANCE_CUSTOM;
	UV = (UV + vec2(mod(v_c.x, 4.0), floor(v_c.x / 4.0))) * vec2(0.25, 0.5);
}
void fragment() {
	float a = texture(tex, UV).a;
	float e = 0.004;
	vec2 g = vec2(texture(tex, UV + vec2(e, 0.0)).a - texture(tex, UV - vec2(e, 0.0)).a, texture(tex, UV + vec2(0.0, e * 2.0)).a - texture(tex, UV - vec2(0.0, e * 2.0)).a);
	ALBEDO = mix(vec3(0.060, 0.003, 0.004), vec3(0.034, 0.005, 0.004), v_c.y) * mix(0.8, 1.15, a);
	NORMAL = normalize(NORMAL - TANGENT * g.x * 0.7 + BINORMAL * g.y * 0.7);
	ALPHA = smoothstep(0.25, 0.60, a) * 0.96;
	ROUGHNESS = mix(0.10, 0.55, v_c.y);
	SPECULAR = 0.7;
}
"

## Flying drops, sparks, dust and steam: cards that face the camera. INSTANCE_CUSTOM = (soft 0/1, glow, random, -).
const BITS := "shader_type spatial;
render_mode BLEND, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D tex : filter_linear_mipmap;
uniform vec3 air : source_color = vec3(0.5);
varying vec4 v_c;
varying flat vec4 v_k;
void vertex() {
	v_c = COLOR;
	v_k = INSTANCE_CUSTOM;
	vec3 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float s = length(MODEL_MATRIX[0].xyz);
	float a = v_k.z * 6.28;
	vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy * s;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz + vec3(q, 0.0);
	MODELVIEW_MATRIX = mat4(1.0);
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float a = mix(smoothstep(1.0, 0.75, r), texture(tex, UV).a, v_k.x);
	ALBEDO = v_c.rgb * mix(air, vec3(1.0 + v_k.y * 2.0), v_k.y);
	ALPHA = v_c.a * a * smoothstep(0.15, 0.7, -VERTEX.z);
}
"

## The sky over the car park, the yard and the street: a dome, with the city on its edge.
const DOME := "shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float clock = 0.0;
uniform vec3 top : source_color = vec3(0.10, 0.10, 0.22);
uniform vec3 low : source_color = vec3(0.90, 0.42, 0.22);
uniform vec3 sun_dir = vec3(0.6, 0.12, 0.5);
varying vec3 v_d;
float h1(float n) { return fract(sin(n * 127.1) * 43758.5453); }
void vertex() { v_d = VERTEX; }
void fragment() {
	vec3 d = normalize(v_d);
	float up = max(d.y, 0.0);
	vec3 c = mix(low, top, pow(up, 0.42));
	float s = max(0.0, dot(d, normalize(sun_dir)));
	c += low * (pow(s, 8.0) * 0.55 + pow(s, 90.0) * 1.2);
	vec2 p = d.xz / (up + 0.14);
	float n = texture(noise_tex, p * 0.05 + clock * 0.0012).r + 0.5 * texture(noise_tex, p * 0.13 - clock * 0.001).g;
	float k = smoothstep(0.72, 1.02, n) * smoothstep(0.02, 0.18, d.y);
	c = mix(c, mix(top * 0.7, low * 1.1, pow(s, 2.0) * 0.8 + 0.12), k * 0.8);
	float a = atan(d.x, d.z) * 28.0;
	for (int i = 0; i < 2; i++) {
		float q = a * (1.0 + float(i) * 0.7) + float(i) * 31.0;
		float id = floor(q);
		float ht = (0.020 + 0.115 * pow(h1(id + float(i) * 57.0), 2.2)) * (1.0 - 0.35 * float(i)) + 0.012;
		if (d.y < ht) {
			vec3 b = mix(low * 0.34, top * 0.20, 0.45 + 0.4 * float(i));
			vec2 w = vec2(fract(q) * 7.0, d.y * 230.0);
			float on = step(0.76, h1(dot(floor(w), vec2(3.7, 11.3)) + id * 7.0)) * step(0.25, fract(w.x)) * step(0.35, fract(w.y)) * step(0.004, d.y);
			c = b + vec3(1.0, 0.74, 0.40) * on * 0.55;
		}
	}
	ALBEDO = c;
}
"

const LEAF := "shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, depth_prepass_alpha;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float wind = 1.0;
uniform float clock = 0.0;
uniform float wet = 0.0;
varying vec3 v_tint;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float k = COLOR.a;
	float s = sin(clock * 1.7 + w.x * 0.8 + w.z * 0.6) + 0.5 * sin(clock * 3.9 + w.x * 2.1 + w.y * 1.7);
	VERTEX.x += s * 0.045 * k * wind;
	VERTEX.z += s * 0.030 * k * wind;
	VERTEX.y += sin(clock * 2.9 + w.z * 2.0) * 0.018 * k * wind;
	v_tint = pow(COLOR.rgb, vec3(2.2));
}
void fragment() {
	vec4 c = texture(tex, UV);
	ALBEDO = c.rgb * v_tint * mix(1.0, 0.7, wet);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ROUGHNESS = 0.9;
	BACKLIGHT = c.rgb * v_tint * 0.55;
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.55));
}
"



## People: the outfit's sheet (colour, bump in alpha) and a woven weft, the hem swinging behind the walk.
const CLOTH := "shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 lag = vec3(0.0);
uniform float clock = 0.0;
uniform float wind = 0.3;
uniform float wet = 0.0;
uniform float burn = 0.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float gore = 0.0;
uniform float dirt = 0.0;
uniform float frost = 0.0;
uniform float hit = 0.0;
uniform vec3 dye : source_color = vec3(1.0);
varying vec4 v_c;
varying vec3 v_rest;
void vertex() {
	v_c = COLOR;
	v_rest = VERTEX;
	float k = COLOR.r * COLOR.r;
	VERTEX += (lag * k + vec3(sin(clock * 1.9 + VERTEX.y * 5.0 + VERTEX.x * 6.0), 0.0, cos(clock * 1.6 + VERTEX.x * 7.0)) * 0.012 * wind * k);
}
void fragment() {
	vec4 s = texture(sheet, UV);
	vec2 px = 1.0 / vec2(textureSize(sheet, 0));
	float hx = texture(sheet, UV + vec2(px.x, 0.0)).a - texture(sheet, UV - vec2(px.x, 0.0)).a;
	float hy = texture(sheet, UV + vec2(0.0, px.y)).a - texture(sheet, UV - vec2(0.0, px.y)).a;
	vec2 weave = vec2(0.0);
	float near = 1.0 - smoothstep(1.2, 4.0, length(VERTEX));
	vec2 thread = UV2 * 3400.0;
	vec2 wide = fwidth(thread);
	weave = vec2(cos(thread.x), cos(thread.y)) * 0.16 * near * (1.0 - smoothstep(0.7, 1.8, max(wide.x, wide.y)));      // too fine to see: gone, not a shimmer
	vec3 n = normalize(vec3(-hx * 2.6 + weave.x, hy * 2.6 + weave.y, 1.0));
	vec3 nn = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = normalize(TANGENT * n.x + BINORMAL * n.y + nn * n.z);
	ALBEDO = s.rgb * mix(1.0, 0.62, wet) * (1.0 - 0.20 * smoothstep(0.45, 0.80, dot(s.rgb, vec3(0.33))));      // white linen keeps its folds in the light
	vec3 q = texture(noise_tex, UV * 1.7).rgb;
	ALBEDO = mix(ALBEDO, ALBEDO * vec3(0.42, 0.40, 0.34) + 0.006, dirt * smoothstep(0.35, 0.75, q.g));
	float bl = smoothstep(1.02 - gore * 0.46, 1.14 - gore * 0.46, q.r + 0.35 * texture(noise_tex, UV * 6.1).b) * clamp(gore * 8.0, 0.0, 1.0);      // none at all on clean clothes
	ALBEDO = mix(ALBEDO, vec3(0.034, 0.0022, 0.0026), bl * 0.94);
	ALBEDO = mix(ALBEDO, vec3(0.78, 0.86, 0.97), frost * (0.35 + 0.5 * smoothstep(0.4, 0.7, q.b)));
	METALLIC = v_c.g * 0.9;
	ROUGHNESS = clamp(v_c.b - wet * 0.3 - bl * 0.45, 0.1, 1.0);
	SPECULAR = 0.35;
	// the fuzz of wool against the light
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	RIM = 0.22 * (1.0 - v_c.g) * (1.0 - smoothstep(0.15, 0.55, dot(s.rgb, vec3(0.33))));      // dark wool only
	RIM_TINT = 0.7;
	EMISSION = vec3(1.0, 0.35, 0.10) * burn * f * 2.0 + vec3(1.0, 0.85, 0.8) * hit * (0.12 + f);
}
"

const SKIN := "shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap;
uniform vec3 tone : source_color = vec3(1.0);
uniform float pale = 0.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float sick = 0.0;
uniform float gore = 0.0;
uniform float frost = 0.0;
uniform float hit = 0.0;
uniform float burn = 0.0;
void fragment() {
	vec3 c = texture(tex, UV).rgb * tone;
	float g = dot(c, vec3(0.3, 0.55, 0.15));
	c = mix(c, vec3(g) * vec3(1.04, 0.97, 0.98) * 1.10, pale);
	// the infected: grey-green, dark veins, a mouth and chin that have been eating (mouth at UV 0.186, 0.222)
	if (sick > 0.0) {
		vec3 q = texture(noise_tex, UV * 3.1).rgb;
		c = mix(c, vec3(g) * vec3(0.72, 0.86, 0.66) * 0.95, sick * 0.85);
		float vein = smoothstep(0.050, 0.012, abs(q.r - 0.5)) * smoothstep(0.35, 0.6, q.g);
		c = mix(c, vec3(0.10, 0.07, 0.12), vein * 0.55 * sick);
		c *= mix(1.0, 0.72, smoothstep(0.45, 0.8, q.b) * sick);
	}
	if (gore > 0.0) {
		vec2 m = (UV - vec2(0.186, 0.234)) * vec2(1.0, 0.72);
		float n = texture(noise_tex, UV * 9.0).r;
		float bl = smoothstep(0.040, 0.022, length(m) + (n - 0.5) * 0.030);
		bl = max(bl, smoothstep(1.06 - gore * 0.55, 1.12 - gore * 0.55, texture(noise_tex, UV * 2.3 + 0.37).r + 0.35 * n));
		c = mix(c, vec3(0.040, 0.0025, 0.003), bl * min(1.0, gore * 1.6));
	}
	c = mix(c, vec3(0.78, 0.86, 0.97), frost * 0.55);
	c = mix(c, vec3(0.75, 0.18, 0.08), burn * 0.45);
	ALBEDO = c;
	NORMAL_MAP = texture(nrm, UV).rgb;
	NORMAL_MAP_DEPTH = 0.7;
	ROUGHNESS = 0.52;
	SPECULAR = 0.42;
#ifdef SSS
	SSS_STRENGTH = 0.35;
#endif
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	EMISSION = vec3(1.0, 0.3, 0.08) * burn * f * 2.5 + vec3(1.0, 0.85, 0.8) * hit * (0.12 + f);
}
"

const HAIR := "shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap;
uniform vec3 tone : source_color = vec3(0.30, 0.10, 0.045);
uniform vec3 lag = vec3(0.0);
uniform float clock = 0.0;
uniform float wind = 0.3;
uniform float puff = 0.0;
varying float v_k;
float h1(float x) { return fract(sin(x * 127.1) * 43758.5453); }
float n1(float x) { float i = floor(x); float f = fract(x); return mix(h1(i), h1(i + 1.0), f * f * (3.0 - 2.0 * f)); }
void vertex() {
	v_k = COLOR.r;
	float k = COLOR.r * smoothstep(1.55, 1.15, VERTEX.y);
	VERTEX.xz += normalize(VERTEX.xz + vec2(1e-4)) * puff * COLOR.r * smoothstep(1.52, 1.42, VERTEX.y);
	VERTEX += (lag * 0.4 + vec3(sin(clock * 2.1 + VERTEX.y * 9.0), 0.0, cos(clock * 1.7 + VERTEX.x * 11.0)) * 0.010 * wind) * k;
}
void fragment() {
	vec3 t = texture(tex, UV).rgb;
	float g = dot(t, vec3(0.33));
	g = smoothstep(0.16, 0.42, g);                 // the strands
	float sx = UV.x * 260.0 + n1(UV.y * 5.0) * 1.6;
	float fine = 1.0 - smoothstep(0.35, 1.1, fwidth(sx));
	float st = mix(0.5, n1(sx), fine) * 0.6 + n1(UV.x * 70.0 + 9.0) * 0.4;      // single hairs, and locks of them
	ALBEDO = tone * (0.30 + g * 0.55 + st * st * 1.35);
	vec3 nm = texture(nrm, UV).rgb;
	nm.x = clamp(nm.x + (st - 0.5) * 0.45, 0.0, 1.0);
	NORMAL_MAP = nm;
	vec3 nn = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = nn;
	ROUGHNESS = 0.72 - 0.16 * g;
	SPECULAR = 0.16 + 0.16 * g;
	ANISOTROPY = -0.6;
	RIM = 0.14;
	RIM_TINT = 0.8;
	BACKLIGHT = tone * 0.5;
}
"

## The Mixamo zombies (people/z_*.scn): their own pictures, plus what the game does to a body. CUT: hair and rags.
const ROT := "shader_type spatial;
#ifdef CUT
render_mode cull_disabled, diffuse_burley;
#else
render_mode diffuse_burley;
#endif
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 tone : source_color = vec3(1.0);
uniform float gore = 0.0;
uniform float frost = 0.0;
uniform float hit = 0.0;
uniform float burn = 0.0;
void fragment() {
	vec4 s = texture(tex, UV);
	vec3 c = s.rgb * tone * 1.15;
	vec3 q = texture(noise_tex, UV * 2.3).rgb;
	float bl = smoothstep(1.06 - gore * 0.42, 1.14 - gore * 0.42, q.r + 0.35 * texture(noise_tex, UV * 7.0).b) * clamp(gore * 8.0, 0.0, 1.0);
	c = mix(c, vec3(0.036, 0.0024, 0.0028), bl * 0.9);
	c = mix(c, vec3(0.78, 0.86, 0.97), frost * (0.35 + 0.4 * smoothstep(0.4, 0.7, q.b)));
	c = mix(c, vec3(0.75, 0.18, 0.08), burn * 0.45);
	ALBEDO = c;
	NORMAL_MAP = texture(nrm, UV).rgb;
	NORMAL_MAP_DEPTH = 0.9;
	ROUGHNESS = clamp(0.72 - bl * 0.4 - 0.15 * smoothstep(0.02, 0.12, c.r - c.g * 1.8), 0.1, 1.0);
	SPECULAR = 0.35;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	EMISSION = vec3(1.0, 0.85, 0.8) * hit * (0.12 + f);
#ifdef CUT
	ALPHA = s.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
#endif
}
"

## Eyes; the infected have a cyan light in theirs (cyan = infected, the art rule), brighter while they wind up.
const EYES := "shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float sick = 0.0;
uniform float glare = 0.0;
void fragment() {
	vec3 c = texture(tex, UV).rgb;
	float g = dot(c, vec3(0.33));
	ALBEDO = mix(c, vec3(g) * vec3(0.8, 0.95, 0.95), sick);
	EMISSION = vec3(0.022, 0.79, 1.0) * sick * (0.55 + glare * 4.0);
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
}
"

var level := 2
var by_kind := {}            # material keys of last_shift2_mesh.gd -> Material
var noise: Texture2D
var _all: Array[ShaderMaterial] = []
static var _shaders := {}
static var _arrays := {}     # picture size -> [Texture2DArray, Texture2DArray]

static func shader(code: String, defines: Array = []) -> Shader:
	var key := str(hash(code)) + ",".join(PackedStringArray(defines))
	if not _shaders.has(key):
		var s := Shader.new()
		var head := ""
		for d in defines:
			head += "#define %s\n" % d
		var cut := code.find("\n") + 1
		s.code = code.substr(0, cut) + head + code.substr(cut)
		_shaders[key] = s
	return _shaders[key]

static func size_for(lv: int) -> int:
	return [256, 512, 1024, 1024][clampi(lv, 0, 3)]

## Unpacks the pictures for the level. Slow (a second or two), so last_shift2_world.gd runs it on a thread.
static func load_arrays(px: int) -> Array:
	if _arrays.has(px):
		return _arrays[px]
	var f := FileAccess.open(PAK, FileAccess.READ)
	if f == null:
		return []
	var n := f.get_32()
	var lens: Array[int] = []
	for i in n:
		lens.append(f.get_32())
	var sets: Array = [[], []]
	for i in n:
		var im := Image.new()
		im.load_webp_from_buffer(f.get_buffer(lens[i]))
		if im.get_format() != Image.FORMAT_RGBA8:
			im.convert(Image.FORMAT_RGBA8)
		if im.get_width() != px:
			im.resize(px, px, Image.INTERPOLATE_LANCZOS if px * 2 >= im.get_width() else Image.INTERPOLATE_BILINEAR)
		im.generate_mipmaps()
		sets[i % 2].append(im)
	var out: Array = []
	for s in sets:
		var t := Texture2DArray.new()
		t.create_from_images(s)
		out.append(t)
	_arrays = {px: out}                      # only one size is ever kept
	return out

func setup(lv: int, arrays: Array) -> void:
	level = lv
	noise = load(TEX + "noise.webp")
	var d: Array = []
	if lv >= 3:
		d.append("PARALLAX")
	if lv >= 2:
		d.append("RIPPLES")
	var s := make(SURFACE, d)
	if arrays.size() == 2:
		s.set_shader_parameter("tex_a", arrays[0])
		s.set_shader_parameter("tex_b", arrays[1])
	s.set_shader_parameter("noise_tex", noise)
	var leaf := make(LEAF)
	leaf.set_shader_parameter("tex", load(TEX + "leaves.webp"))
	var lamp := make(LIT)
	lamp.set_shader_parameter("power", 2.6)
	var led := make(LIT)
	led.set_shader_parameter("blink", 1.0)
	led.set_shader_parameter("power", 2.2)
	var beacon := make(LIT)
	beacon.set_shader_parameter("power", 3.2)
	beacon.set_shader_parameter("lit", 0.0)
	by_kind = {"s": s, "glass": make(GLASS), "leaf": leaf, "e": make(LIT), "lamp": lamp, "led": led, "beacon": beacon, "ao": make(SHADE)}

func make(code: String, defines: Array = []) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader(code, defines)
	_all.append(m)
	return m

## Sets a value on every material that has it (wet, night, clock...).
func put(name: String, v: Variant) -> void:
	for m in _all:
		m.set_shader_parameter(name, v)
