extends RefCounted

## Turned (3D): every material. One surface shader draws all of Vellmoor from two texture arrays
## (games/turned2/tex/surfaces.pak, painted by tools/turned2_textures.py); windows have real rooms behind
## the glass (interior mapping); people have cloth, skin and hair shaders. `level` 0 Low .. 3 Ultra picks
## the size of the pictures and which costly parts of a shader are compiled in at all.

const Build = preload("res://scripts/games/turned2/turned2_mesh.gd")
const PAK := "res://games/turned2/tex/surfaces.pak"
const TEX := "res://games/turned2/tex/"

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

## A window: glass over a room that is not there. UV 0..1 over the pane, UV2 = its size in metres,
## COLOR: r random, g lit 0/1, b curtains 0..1, a see-through depth.
const GLASS := "shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
uniform float night = 0.0;
uniform float glow = 1.0;
uniform float wet = 0.0;
varying flat vec2 v_size;
varying flat vec4 v_c;
float hash(float n) { return fract(sin(n * 127.1) * 43758.5453); }
void vertex() { v_size = UV2; v_c = COLOR; }
void fragment() {
	vec2 p = vec2(UV.x, 1.0 - UV.y) * v_size;
	vec3 vd = -vec3(dot(VIEW, TANGENT), dot(VIEW, BINORMAL), dot(VIEW, NORMAL));
	vd.z = min(vd.z, -0.02);
	float r = v_c.r;
	// the room: wider and higher than the pane
	vec3 lo = vec3(-0.7 - r, -0.9, -2.6 - 1.4 * hash(r * 7.0));
	vec3 hi = vec3(v_size.x + 0.9, v_size.y + 0.55, 0.0);
	vec3 o = vec3(p, 0.0);
	vec3 t = vec3(vd.x > 0.0 ? (hi.x - o.x) / vd.x : (lo.x - o.x) / min(vd.x, -0.0001),
		vd.y > 0.0 ? (hi.y - o.y) / max(vd.y, 0.0001) : (lo.y - o.y) / min(vd.y, -0.0001), (lo.z - o.z) / vd.z);
	float k = min(t.x, min(t.y, t.z));
	vec3 h = o + vd * k;
	vec3 wall = mix(vec3(0.16, 0.24, 0.22), vec3(0.27, 0.19, 0.13), step(0.5, hash(r * 3.1)));
	wall = mix(wall, vec3(0.30, 0.26, 0.17), step(0.7, hash(r * 5.7)));
	vec3 c = wall * (0.85 + 0.15 * step(0.5, fract(h.x * 5.0)));
	if (k == t.y) { c = vd.y > 0.0 ? vec3(0.40, 0.37, 0.32) : vec3(0.13, 0.075, 0.045); }
	else if (h.y < 0.1) { c = vec3(0.12, 0.07, 0.045); }
	if (k == t.z) {
		vec2 f = abs(h.xy - vec2(v_size.x * (0.3 + 0.4 * hash(r * 9.0)), 1.05));
		if (f.x < 0.32 && f.y < 0.24) { c = f.x < 0.27 && f.y < 0.19 ? vec3(0.10, 0.12, 0.10) + 0.10 * hash(floor(h.x * 9.0) + r) : vec3(0.42, 0.28, 0.10); }
	}
	vec3 lamp = vec3(v_size.x * 0.5 + (hash(r * 13.0) - 0.5) * 1.2, 0.95, lo.z * 0.55);
	float d = length(h - lamp);
	float lit = v_c.g * night;
	vec3 room = c * (lit * vec3(1.0, 0.62, 0.28) * 2.4 / (0.35 + d * d) + (1.0 - night) * 0.05);
	// the lamp itself
	vec3 q = o + vd * max(0.0, dot(lamp - o, vd));
	room += lit * vec3(1.0, 0.70, 0.35) * 3.0 * smoothstep(0.13, 0.05, length(q - lamp));
	// lace over the lower half, drapes at the sides
	float s = abs(UV.x - 0.5) * 2.0;
	float open_ = mix(0.92, 0.30, v_c.b);
	float fold = 0.72 + 0.28 * sin(UV.x * v_size.x * 62.0 + sin(UV.y * 5.0) * 0.8);
	float drape = smoothstep(open_ - 0.03, open_ + 0.02, s + 0.10 * (1.0 - UV.y) * v_c.b);
	vec3 dc = mix(vec3(0.17, 0.055, 0.045), vec3(0.10, 0.17, 0.14), step(0.55, hash(r * 17.0)));
	vec3 back = dc * fold * lit * vec3(1.0, 0.6, 0.3) * 1.1;
	float lace = v_c.a * 0.55 * smoothstep(0.42, 0.46, UV.y) * (0.75 + 0.25 * sin(UV.x * v_size.x * 90.0));
	room = mix(room, vec3(0.62, 0.55, 0.42) * (lit * 0.75 + (1.0 - night) * 0.02), lace);
	room = mix(room, back, drape);
	ALBEDO = mix(vec3(0.012, 0.016, 0.018), dc * fold * 0.30, drape * 0.8) + lace * 0.16;
	EMISSION = room * glow;
	ROUGHNESS = 0.06 + 0.10 * wet;
	METALLIC = 0.0;
	SPECULAR = 0.85;
}
"

## Greenhouse glass you can see through: thin, wavy, green with dirt. COLOR.r = which pane, UV = metres on it.
const PANE := "shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, diffuse_lambert, specular_schlick_ggx;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float night = 0.0;
varying flat float v_r;
void vertex() { v_r = COLOR.r; }
void fragment() {
	vec2 p = UV * 0.30 + vec2(v_r * 7.3, v_r * 3.1);
	float n = texture(noise_tex, p).r;
	float runs = texture(noise_tex, vec2(UV.x * 1.9 + v_r * 5.0, UV.y * 0.12)).g;      // where the rain ran down
	float dirt = smoothstep(0.38, 0.78, n * 0.65 + runs * 0.45 + 0.12 * v_r);
	vec3 moss = mix(vec3(0.13, 0.15, 0.11), vec3(0.24, 0.27, 0.24), runs);
	ALBEDO = moss * (0.55 + 0.75 * dirt);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4((n - 0.5) * 0.10, 0.0, (runs - 0.5) * 0.08, 0.0)).xyz);
	ROUGHNESS = mix(0.08, 0.75, dirt);
	SPECULAR = 0.55;
	ALPHA = mix(0.10, 0.60, dirt);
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

const FLAME := "shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
uniform float clock = 0.0;
uniform float glow = 1.0;
varying vec3 v_c;
void vertex() { v_c = COLOR.rgb; }
void fragment() {
	vec2 p = vec2((UV.x - 0.5) * 2.0, 1.0 - UV.y);
	float t = clock * 6.0 + v_c.b * 40.0;
	p.x += sin(p.y * 7.0 - t * 1.3) * 0.12 * p.y + sin(p.y * 13.0 - t * 2.1) * 0.05 * p.y;
	float w = sqrt(max(0.0, p.y * 1.4)) * (1.0 - p.y) * 1.15;
	float f = smoothstep(w, w * 0.25, abs(p.x)) * step(0.02, p.y);
	vec3 c = mix(vec3(1.0, 0.30, 0.05), vec3(1.0, 0.86, 0.52), smoothstep(0.1, 0.75, f * (1.15 - p.y)));
	ALBEDO = c * f * glow * (3.0 + 0.5 * sin(t));
	ALPHA = f;
}
"

const WATER := "shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float clock = 0.0;
uniform vec3 deep : source_color = vec3(0.010, 0.030, 0.034);
varying vec3 v_w;
float wave(vec2 p) {
	return texture(noise_tex, p * 0.031 + clock * vec2(0.010, 0.004)).b * 0.6 + texture(noise_tex, p * 0.083 - clock * vec2(0.013, 0.017)).b * 0.3
		+ texture(noise_tex, p * 0.21 + clock * vec2(-0.02, 0.03)).b * 0.10;
}
void vertex() {
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += (sin(v_w.x * 0.35 + clock * 0.9) + sin(v_w.z * 0.5 - clock * 0.7)) * 0.05;
}
void fragment() {
	float e = 0.12;
	float h = wave(v_w.xz);
	vec3 n = normalize(vec3((h - wave(v_w.xz + vec2(e, 0.0))) * 2.6, e * 1.0, (h - wave(v_w.xz + vec2(0.0, e))) * 2.6));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = deep + vec3(0.03, 0.05, 0.05) * smoothstep(0.62, 0.80, h);
	ROUGHNESS = 0.05;
	SPECULAR = 0.6;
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
varying vec4 v_c;
void vertex() {
	v_c = COLOR;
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
	METALLIC = v_c.g * 0.9;
	ROUGHNESS = clamp(v_c.b - wet * 0.3, 0.1, 1.0);
	SPECULAR = 0.35;
	// the fuzz of wool against the light
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	RIM = 0.22 * (1.0 - v_c.g) * (1.0 - smoothstep(0.15, 0.55, dot(s.rgb, vec3(0.33))));      // dark wool only
	RIM_TINT = 0.7;
	EMISSION = vec3(1.0, 0.35, 0.10) * burn * f * 2.0;
}
"

const SKIN := "shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap;
uniform vec3 tone : source_color = vec3(1.0);
uniform float pale = 0.0;
uniform float marks = 0.0;
uniform float burn = 0.0;
void fragment() {
	vec3 c = texture(tex, UV).rgb * tone;
	float g = dot(c, vec3(0.3, 0.55, 0.15));
	c = mix(c, vec3(g) * vec3(1.04, 0.97, 0.98) * 1.10, pale);
	// two small punctures on the side of her neck, and the bruise round them
	if (marks > 0.0) {
		// Placed on the skin picture, not in space: the body is bent before this shader runs, so a point in space
		// slides off her neck as soon as she moves. 1.16 x 1.22 = metres in one whole picture, just here.
		// (you.glb and you_coat.glb share the picture; measured from the points 0.0200 1.5195 0.0005 and 0.0215 1.5035 -0.0008)
		vec2 q = (UV - vec2(0.83204, 0.16730)) * vec2(-1.16, 1.22);
		float d1 = length(q - vec2(0.0006, 0.0158));
		float d2 = length(q);
		float br = smoothstep(0.024, 0.004, min(d1, d2));
		c = mix(c, c * vec3(0.80, 0.42, 0.45), br * 0.6 * marks);
		// a thread of dried blood under the lower one
		float run = smoothstep(0.0026, 0.0008, abs(q.x + q.y * -0.10 - sin(q.y * 260.0) * 0.0010)) * smoothstep(-0.030, -0.012, q.y) * step(q.y, 0.0);
		c = mix(c, vec3(0.20, 0.012, 0.012), run * 0.75 * marks);
		c = mix(c, vec3(0.16, 0.01, 0.01), smoothstep(0.0050, 0.0030, min(d1, d2)) * marks);
	}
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
	EMISSION = vec3(1.0, 0.3, 0.08) * burn * f * 2.5;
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

var level := 2
var by_kind := {}            # material keys of turned2_mesh.gd -> Material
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

## Unpacks the pictures for the level. Slow (a second or two), so turned2_world.gd runs it on a thread.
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
	var water := make(WATER)
	water.set_shader_parameter("noise_tex", noise)
	var pane := make(PANE)
	pane.set_shader_parameter("noise_tex", noise)
	by_kind = {"s": s, "glass": make(GLASS), "leaf": leaf, "flame": make(FLAME), "water": water, "pane": pane}

func make(code: String, defines: Array = []) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader(code, defines)
	_all.append(m)
	return m

## Sets a value on every material that has it (wet, night, clock...).
func put(name: String, v: Variant) -> void:
	for m in _all:
		m.set_shader_parameter(name, v)
