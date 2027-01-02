extends RefCounted

## Turned (3D): every material. One surface shader draws all of Vellmoor from two texture arrays
## (games/turned2/tex/surfaces.pak, painted by tools/turned2_textures.py); windows have real rooms behind
## the glass (interior mapping); people have cloth, skin and hair shaders. `level` 0 Low .. 3 Ultra picks
## the size of the pictures and which costly parts of a shader are compiled in at all.

const Build = preload("res://scripts/games/turned2/turned2_mesh.gd")
const Air = preload("res://scripts/games/turned2/turned2_air.gd")
const PAK := "res://games/turned2/tex/surfaces.pak"
const TEX := "res://games/turned2/tex/"

## Light out of the grid of the place (turned2_air.gd). Put in front of every shader that says AIR.
## air(where, ...) = colour and side of the lamps' light and of the sky's; facing(side, normal) = how much of it a surface gets.
const AIR_CODE := "shader_type spatial;        // (taken off again where it is put in: turned2_mats.gd shader())
uniform sampler3D air_l : filter_linear, repeat_disable;
uniform sampler3D air_s : filter_linear, repeat_disable;
uniform sampler3D air_d : filter_linear, repeat_disable;
#ifdef REAL
uniform sampler3D air_e : filter_linear, repeat_disable;
#endif
uniform float air_on = 0.0;
uniform vec3 air_lo = vec3(0.0);
uniform vec3 air_size = vec3(1.0);
uniform float air_off = 0.3;
uniform vec3 lamp_k = vec3(1.0);
uniform vec3 sky_k = vec3(1.0);
uniform vec3 base_k = vec3(0.0);
uniform float roofed = 0.0;
uniform float air_open = 1.0;
void air(vec3 w, out vec3 l, out vec3 ld, out vec3 s, out vec3 sd) {
	vec3 q = ((w - air_lo) / air_size).xzy;
	vec4 a = textureLod(air_l, q, 0.0);
	vec4 b = textureLod(air_s, q, 0.0);
	vec4 c = textureLod(air_d, q, 0.0);
	l = a.rgb * a.rgb * lamp_k;
	l = mix(l, vec3(dot(l, vec3(0.30, 0.59, 0.11))), 0.24);         // light thrown back twice by a warm wall is pure orange; the eye sees less of it
	s = b.rgb * b.rgb * sky_k;
#ifdef REAL
	ld = vec3(a.a, textureLod(air_e, q, 0.0).rg) * 2.0 - 1.0;
#else
	ld = vec3(a.a, b.a, c.a) * 2.0 - 1.0;
#endif
	sd = c.rgb * 2.0 - 1.0;
}
float facing(vec3 d, vec3 n) {
	float far = length(d);
	float k = min(far, 0.97);
	float q = min(0.5 + 0.5 * dot(d, n) / max(far, 0.001), 1.0);
	float p = 1.0 + 2.0 * k;
	float a = (1.0 - k) / (1.0 + k);
	return a + (1.0 - a) * (p + 1.0) * pow(max(q, 0.001), p);
}
// The faint light that goes with her (turned2_look.gd fill). On the two low levels it is no lamp of Godot's: one lamp that reaches every
// wall near her cost a small chip 2 to 5 ms a picture, and this is the same sum.
#ifdef REAL
vec3 by_her(vec3 w, vec3 n) { return vec3(0.0); }
#else
uniform vec4 fill_at = vec4(0.0, 0.0, 0.0, 1.0);       // where, and how far it reaches
uniform vec3 fill_c = vec3(0.0);
vec3 by_her(vec3 w, vec3 n) {
	vec3 d = fill_at.xyz - w;
	float m = dot(d, d);
	float q = m / (fill_at.w * fill_at.w);
	if (q >= 1.0) { return vec3(0.0); }
	float far = inversesqrt(max(m, 0.0001));
	float k = 1.0 - q * q;
	return fill_c * (k * k * pow(far, 1.1) * max(dot(d, n) * far, 0.0));
}
#endif
// a narrow light from one side, on what is smooth
float glint(vec3 d, vec3 n, vec3 v, float rough) {
	float to = dot(d, n);
	if (to <= 0.0) { return 0.0; }
	float k = length(d);
	vec3 h = normalize(d / max(k, 0.001) + v);
	float al = max(rough * rough, 0.03);
	float c = max(dot(n, h), 0.0);
	float dd = c * c * (al * al - 1.0) + 1.0;
	return min(al * al / (dd * dd), 10.0) * k * k * smoothstep(0.0, 0.25, to);
}
// the lamps mirrored in wet stone and water, drawn out towards the eye as they are at night
uniform vec4 shine_at[6];
uniform vec4 shine_c[6];
vec3 shine(vec3 w, vec3 r, float rough) {
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 6; i++) {
		vec3 v = shine_at[i].xyz - w;
		float t = max(dot(v, r), 0.0);
		vec3 o = v - r * t;
		o.y *= 0.40;
		float wide = shine_at[i].w + t * (0.03 + rough * rough * 0.85);
		sum += shine_c[i].rgb * exp(-dot(o, o) / (wide * wide)) * 0.30 / (wide * wide + 0.05) * step(0.05, t);
	}
	return sum / (1.0 + dot(sum, vec3(0.33)) * 0.55);
}
"

const SURFACE := "shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2DArray tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tex_b : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float wet = 0.0;
uniform float rain = 0.0;
uniform float clock = 0.0;
//AIR
uniform vec4 folk[4];
varying flat vec2 v_id;
varying vec3 v_world;
varying vec3 v_out;
varying float v_up;
void vertex() {
	v_id = UV2;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_out = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_up = v_out.y;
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
	if (v_id.x > 33.5) { big.r = 0.55; }      // (the last layer is paint: one colour from corner to corner)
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
	if (air_on > 0.5) {
		vec3 l; vec3 ld; vec3 s; vec3 sd;
		vec3 eye_n = normalize(TANGENT * n.x + BINORMAL * n.y + NORMAL * n.z);
		vec3 wn = (INV_VIEW_MATRIX * vec4(eye_n, 0.0)).xyz;
		air(v_world + v_out * air_off, l, ld, s, sd);
		// where somebody stands, the ground gets less: a soft dark patch away from the light
		float under = 1.0;
		if (flat_ > 0.5) {
			for (int i = 0; i < 4; i++) {
				vec3 d = v_world - folk[i].xyz;
				if (abs(d.x) + abs(d.z) > 1.3) { continue; }
				d.xz += (ld.xz * 0.8 + sd.xz * 0.2) * 0.35;
				under *= 1.0 - folk[i].w * smoothstep(0.62, 0.06, length(d.xz)) * smoothstep(0.5, 0.1, abs(d.y));
			}
		}
		IRRADIANCE = vec4((l * facing(ld, wn) + s * facing(sd, wn) + base_k * (0.72 + 0.28 * wn.y)) * under + by_her(v_world, wn), 1.0);
		vec3 r = reflect(-(INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, wn);
		float open_ = smoothstep(0.08, 0.48, facing(sd, r) * dot(s, vec3(0.33)) / max(dot(sky_k, vec3(0.33)), 0.0001) * air_open);
		RADIANCE = vec4((l * facing(ld, r) + s * facing(sd, r) * roofed) * mix(0.16, 0.42, rough) * a.a + base_k * 0.35, max(roofed, 1.0 - open_));
		vec3 to_eye = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
		vec3 glow = s * roofed * glint(sd, wn, to_eye, rough);         // the window in it
#ifndef REAL
		glow += l * glint(ld, wn, to_eye, rough) * (1.0 - w * flat_);  // no real lamp shines on this level
		if (max(w, roofed * 0.6 * smoothstep(0.55, 0.30, rough)) * flat_ > 0.05) {
			EMISSION += shine(v_world, r, rough) * mix(0.25, 1.0, max(pool, 1.0 - rough)) * max(w, roofed * 0.35 * smoothstep(0.55, 0.30, rough)) * under;
		}
#endif
		EMISSION += glow * mix(vec3(0.05), col * 1.2, metal) * AO * under;
	}
}
#ifndef REAL
// Sun, moon and flashes, worked out cheaply: Godot's own formula costs a small chip a fifth of the whole frame, and looks the same here.
void light() {
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	vec3 e = LIGHT_COLOR * (ATTENUATION * nl);
	DIFFUSE_LIGHT += e * 0.3183;
	if (ROUGHNESS < 0.66 && nl * ATTENUATION > 0.002) {      // (on a rougher wall the shine is a hundredth of the light: nobody sees it, every pixel paid for it)
	vec3 h = normalize(LIGHT + VIEW);
	float al = max(ROUGHNESS * ROUGHNESS, 0.02);
	float c = clamp(dot(NORMAL, h), 0.0, 1.0);
	float lh = clamp(dot(LIGHT, h), 0.0, 1.0);
	float dd = c * c * (al * al - 1.0) + 1.0;
	SPECULAR_LIGHT += e * mix(vec3(0.04), ALBEDO, METALLIC) * (0.0796 * al * al / (dd * dd * max(0.1, lh * lh) * (ROUGHNESS + 0.5)));
	}
}
#endif
"

## A window: glass over a room that is not there. UV 0..1 over the pane, UV2 = its size in metres,
## COLOR: r random, g lit 0/1, b curtains 0..1, a see-through depth.
const GLASS := "shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
uniform float night = 0.0;
uniform float glow = 1.0;
uniform float wet = 0.0;
uniform vec3 sun_at = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_c = vec3(0.0);
//AIR
varying flat vec2 v_size;
varying flat vec4 v_c;
varying vec3 v_world;
varying vec3 v_out;
float hash(float n) { return fract(sin(n * 127.1) * 43758.5453); }
void vertex() {
	v_size = UV2;
	v_c = COLOR;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_out = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec2 p = vec2(UV.x, 1.0 - UV.y) * v_size;
	vec3 vd = -vec3(dot(VIEW, TANGENT), dot(VIEW, BINORMAL), dot(VIEW, NORMAL));
	vd.z = min(vd.z, -0.02);
	float r = v_c.r;
	float lit = v_c.g * night;
	vec3 room = vec3(0.010, 0.009, 0.008) * (1.0 - night);
	if (lit > 0.01) {        // (a dark room behind a mirror of the street is only dark: by day that is every window there is)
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
	room = c * (lit * vec3(1.0, 0.62, 0.28) * 2.4 / (0.35 + d * d) + (1.0 - night) * 0.05);
	// the lamp itself
	vec3 q = o + vd * max(0.0, dot(lamp - o, vd));
	room += lit * vec3(1.0, 0.70, 0.35) * 3.0 * smoothstep(0.13, 0.05, length(q - lamp));
	}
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
	if (air_on > 0.5) {
		vec3 l; vec3 ld; vec3 s; vec3 sd;
		air(v_world + v_out * air_off, l, ld, s, sd);
		// old glass: every pane hangs a little askew and is not quite flat, so each mirrors another bit of the street
		vec2 pane = floor(UV * vec2(2.0, 4.0));
		float pr = hash(r * 31.0 + pane.x * 3.7 + pane.y * 9.1);
		vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), v_out + vec3(0.0001, 0.0, 0.0)));
		vec3 gn = normalize(v_out + side * ((hash(r * 23.0) - 0.5) * 0.10 + (pr - 0.5) * 0.045 + sin(p.y * 6.0 + r * 40.0) * 0.006) + vec3(0.0, (hash(r * 41.0) - 0.5) * 0.06 + (hash(pr * 7.0) - 0.5) * 0.04 + sin(p.x * 7.0 + pr * 20.0) * 0.007, 0.0));
		vec3 to_eye = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
		vec3 wr = reflect(-to_eye, gn);
		IRRADIANCE = vec4(l * facing(ld, v_out) + s * facing(sd, v_out) + base_k, 1.0);
		// what stands in it: the houses over the way up to their roofs, and the sky above them
		float seen = smoothstep(0.08, 0.48, facing(sd, wr) * dot(s, vec3(0.33)) / max(dot(sky_k, vec3(0.33)), 0.0001) * air_open);
		float along = (atan(wr.x, wr.z) + dot(v_world.xz, vec2(0.031))) * 5.0;
		float roof = 0.36 + 0.16 * hash(floor(along)) + 0.05 * step(0.82, fract(along * 2.0)) - clamp(v_world.y * 0.022, 0.0, 0.30);
		float sky = smoothstep(roof - 0.012, roof + 0.02, wr.y);
		vec3 skyc = sky_k * mix(0.62, 0.30, smoothstep(0.0, 0.9, wr.y)) * (0.85 + 0.30 * sin(wr.x * 9.0 + wr.y * 13.0));
		vec3 house = sky_k * vec3(0.105, 0.085, 0.070) * (0.8 + 0.4 * hash(floor(along) + 3.0));
		RADIANCE = vec4(mix(l * facing(ld, wr) + s * 0.35, mix(house, skyc, sky), max(seen, 0.30)), 1.0);
		float fres = 0.05 + 0.95 * pow(1.0 - clamp(dot(to_eye, gn), 0.0, 1.0), 4.0);
		EMISSION += skyc * sky * fres * 0.45 * max(seen, 0.30);
		EMISSION += sun_c * smoothstep(3.0, 7.0, v_world.y) * (pow(max(dot(wr, sun_at), 0.0), 60.0) * 2.2 + pow(max(dot(wr, sun_at), 0.0), 9.0) * 0.10);
	}
}
"

## Gilt letters on a shop front (turned2_area.gd _write): lit like the walls they stand on.
const SIGN := "shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
uniform vec3 paint : source_color = vec3(0.85, 0.72, 0.40);
//AIR
varying vec3 v_l;
varying vec3 v_ld;
varying vec3 v_s;
varying vec3 v_sd;
void vertex() {
	vec3 l; vec3 ld; vec3 s; vec3 sd;
	air((MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz + normalize(MODEL_NORMAL_MATRIX * vec3(0.0, 0.0, 1.0)) * 0.35, l, ld, s, sd);
	v_l = l; v_ld = ld; v_s = s; v_sd = sd;
}
void fragment() {
	ALBEDO = paint;
	ROUGHNESS = 0.40;
	METALLIC = 0.30;
	SPECULAR = 0.6;
	EMISSION = paint * 0.012;
	if (air_on > 0.5) {
		vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		IRRADIANCE = vec4((v_l * facing(v_ld, wn) + v_s * facing(v_sd, wn)) * 1.35 + base_k + by_her((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, wn), 1.0);
		vec3 to_eye = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
		vec3 wr = reflect(-to_eye, wn);
		RADIANCE = vec4(v_l * facing(v_ld, wr) + v_s * facing(v_sd, wr) + base_k, 1.0);
		EMISSION += paint * v_l * glint(v_ld, wn, to_eye, 0.40) * 0.35;
	}
}
"

## Greenhouse glass you can see through: thin, wavy, green with dirt. COLOR.r = which pane, UV = metres on it.
const PANE := "shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, diffuse_lambert, specular_schlick_ggx;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float night = 0.0;
//AIR
varying flat float v_r;
varying vec3 v_e;
void vertex() {
	v_r = COLOR.r;
	vec3 l; vec3 ld; vec3 s; vec3 sd;
	air((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, l, ld, s, sd);
	v_e = (l + s) * 1.6 + base_k;
}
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
	if (air_on > 0.5) { IRRADIANCE = vec4(v_e, 1.0); }
}
"

const LEAF := "shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, depth_prepass_alpha;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float wind = 1.0;
uniform float clock = 0.0;
uniform float wet = 0.0;
//AIR
varying vec3 v_tint;
varying vec3 v_e;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float k = COLOR.a;
	float s = sin(clock * 1.7 + w.x * 0.8 + w.z * 0.6) + 0.5 * sin(clock * 3.9 + w.x * 2.1 + w.y * 1.7);
	VERTEX.x += s * 0.045 * k * wind;
	VERTEX.z += s * 0.030 * k * wind;
	VERTEX.y += sin(clock * 2.9 + w.z * 2.0) * 0.018 * k * wind;
	v_tint = pow(COLOR.rgb, vec3(2.2));
	vec3 l; vec3 ld; vec3 s2; vec3 sd;
	air(w, l, ld, s2, sd);
	v_e = l * mix(facing(ld, vec3(0.0, 1.0, 0.0)), 1.6, 0.6) + s2 * facing(sd, vec3(0.0, 1.0, 0.0)) + base_k + by_her(w, vec3(0.0, 1.0, 0.0));
}
void fragment() {
	vec4 c = texture(tex, UV);
	ALBEDO = c.rgb * v_tint * mix(1.0, 0.7, wet);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ROUGHNESS = 0.9;
	BACKLIGHT = c.rgb * v_tint * 0.55;
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.55));
	if (air_on > 0.5) { IRRADIANCE = vec4(v_e, 1.0); }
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
uniform float night = 0.0;
uniform vec4 bank = vec4(0.0);       // houses that stand in it: z of their fronts, how high, how many of their windows are lit
//AIR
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
	if (air_on > 0.5) {
		vec3 r = reflect(normalize(v_w - (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz), normalize(mix(vec3(0.0, 1.0, 0.0), n, 0.55)));
		EMISSION = shine(v_w, r, 0.10) * 0.8;
		// the row of houses on the other bank, upside down and torn by the ripples
		if (bank.y > 0.0) {
			float go = (bank.x - v_w.z) / max(r.z, 0.02);
			vec2 at_ = vec2(v_w.x + r.x * go, max(r.y, 0.0) * go);
			float in_ = step(0.02, r.z) * smoothstep(bank.y + 1.2, bank.y - 1.2, at_.y);
			vec2 cell = floor(at_ / vec2(2.9, 3.1));
			vec2 q = fract(at_ / vec2(2.9, 3.1)) - 0.5;
			float h_ = fract(sin(dot(cell, vec2(12.99, 78.23))) * 43758.5);
			float win = smoothstep(0.30, 0.14, abs(q.x)) * smoothstep(0.42, 0.22, abs(q.y));
			vec3 front = mix(vec3(0.150, 0.105, 0.085), vec3(0.125, 0.120, 0.110), step(0.5, fract(floor(at_.x / 8.7) * 0.37)));
			RADIANCE = vec4(sky_k * front * 0.8 + base_k * 0.2, in_ * 0.92);
			float f = 0.10 + 0.90 * pow(1.0 - clamp(dot(normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz), n), 0.0, 1.0), 3.0);
			EMISSION += vec3(1.0, 0.56, 0.22) * win * step(h_, bank.z) * in_ * night * f * 1.5;
		}
	}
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
uniform vec3 dye = vec3(1.0);     // the same figure in another coat (turned2_errands.gd)
uniform float night = 0.0;
uniform float grey = 0.0;          // painted from head to foot, like the Lady on the stage
//BED
//AIR
varying vec3 v_l;
varying vec3 v_ld;
varying vec3 v_s;
varying vec3 v_sd;
varying vec2 v_bed;
varying vec4 v_c;
void vertex() {
	{
		vec3 at_ = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + normalize(MODEL_NORMAL_MATRIX * NORMAL) * 0.14;
		vec3 l; vec3 ld; vec3 s; vec3 sd;
		air(at_, l, ld, s, sd);
		v_l = l; v_ld = ld; v_s = s; v_sd = sd;
	}
	v_c = COLOR;
	float k = COLOR.r * COLOR.r;
	VERTEX += (lag * k + vec3(sin(clock * 1.9 + VERTEX.y * 5.0 + VERTEX.x * 6.0), 0.0, cos(clock * 1.6 + VERTEX.x * 7.0)) * 0.012 * wind * k);
	if (bed.w > 0.5) {      // what hangs lies on her legs, under the blanket, and inside the edges of the bed
		vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float on = smoothstep(0.0, 0.06, COLOR.r);
		float side = clamp(dot(w.xz - bed.xz, vec2(-bed_way.y, bed_way.x)), -0.9, 0.9);
		float near_ = 0.36 * tanh(side / 0.36);
		w.xz += vec2(-bed_way.y, bed_way.x) * (near_ - side) * on;
		w.y = mix(w.y, clamp(w.y, bed.y + 0.004, bed_lid(w, near_)), on);
		VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
		v_bed = vec2(dot(w.xz - bed.xz, bed_way), dot(w.xz - bed.xz, vec2(-bed_way.y, bed_way.x)));
	}
}
void fragment() {
	// under a blanket (bed.w 2) nothing of her is drawn but the arms that lie on it
	if (bed.w > 1.5 && v_bed.x < 0.405 && (v_c.r > 0.02 || abs(v_bed.y) < 0.21)) { discard; }
	//SOUND
	vec4 s = texture(sheet, UV);
	vec2 px = 1.0 / vec2(textureSize(sheet, 0));
	float hx = texture(sheet, UV + vec2(px.x, 0.0)).a - texture(sheet, UV - vec2(px.x, 0.0)).a;
	float hy = texture(sheet, UV + vec2(0.0, px.y)).a - texture(sheet, UV - vec2(0.0, px.y)).a;
	vec2 weave = vec2(0.0);
	float near = 1.0 - smoothstep(1.2, 4.0, length(VERTEX));
	vec2 thread = UV2 * 3400.0;
	vec2 wide = fwidth(thread);
	weave = vec2(cos(thread.x), cos(thread.y)) * 0.16 * near * (1.0 - smoothstep(0.7, 1.8, max(wide.x, wide.y)));      // too fine to see: gone, not a shimmer
	// what hangs (skirt, coat tails) falls in folds: deeper towards the hem, dark between them
	float hang = smoothstep(0.02, 0.55, v_c.r);
	float round_ = UV.x * 6.4114;
	float ph = round_ * 13.0 + 1.5 * sin(round_ * 3.0 + 0.7) + 0.9 * sin(round_ * 5.0 + 2.1);
	float fold = 0.5 + 0.5 * sin(ph);
	vec3 n = normalize(vec3(-hx * 2.6 + weave.x - cos(ph) * 0.62 * hang, hy * 2.6 + weave.y, 1.0));
	vec3 nn = NORMAL;      // (Godot has already turned it to the side we see; turned twice, a skirt was lit by the lamp behind it)
	NORMAL = normalize(TANGENT * n.x + BINORMAL * n.y + nn * n.z);
	ALBEDO = s.rgb * mix(1.0, 0.62, wet) * (1.0 - 0.20 * smoothstep(0.45, 0.80, dot(s.rgb, vec3(0.33))));      // white linen keeps its folds in the light
	ALBEDO *= 1.0 - 0.55 * hang * (1.0 - fold) * (1.0 - fold);
	ALBEDO = mix(ALBEDO, vec3(dot(ALBEDO, vec3(0.30, 0.59, 0.11))) * 0.55 + 0.07, grey) * dye;
	METALLIC = v_c.g * 0.9;
	ROUGHNESS = clamp(v_c.b - wet * 0.3, 0.1, 1.0);
	SPECULAR = 0.35;
	// the fuzz of wool against the light
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	RIM = 0.22 * (1.0 - v_c.g) * (1.0 - smoothstep(0.15, 0.55, dot(s.rgb, vec3(0.33))));      // dark wool only
	RIM_TINT = 0.7;
	EMISSION = vec3(1.0, 0.35, 0.10) * burn * f * 2.0;
	ALBEDO = mix(ALBEDO, ALBEDO * 0.55 + vec3(0.030, 0.024, 0.017), smoothstep(0.62, 1.0, v_c.r) * 0.55 * (1.0 - grey));      // a hem that has been through the streets
	if (air_on > 0.5) {
		vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		IRRADIANCE = vec4(v_l * facing(v_ld, wn) + v_s * facing(v_sd, wn) + base_k * (1.0 + 2.2 * night) * (0.75 + 0.35 * wn.y) + by_her((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, wn), 1.0);      // (dark wool at night is a dark blue, not a hole)
		// a lamp or the sky behind somebody draws their edge
		vec3 away = -(INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
		float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6) * (1.0 - v_c.g);
		EMISSION += (v_l * facing(v_ld, normalize(away + wn * 0.7)) * 0.55 + v_s * facing(v_sd, normalize(away + wn * 0.7 + vec3(0.0, 0.4, 0.0))) * 0.16) * edge * (ALBEDO * 1.6 + 0.030);
		vec3 wr = reflect(-(INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, wn);
		RADIANCE = vec4((v_l * facing(v_ld, wr) + v_s * facing(v_sd, wr) + base_k) * mix(0.30, 1.0, v_c.g), 1.0);      // wool gives no mirror light back: with it dark cloth is pale grey
	}
}
"

## The family tree in the church: a painting under old varnish. Its alpha is no hole: 0.5 = nothing, 1 = the way from the two
## names up to where they are one; trace 0..1 lets that way light up from below (tools/turned2_tree.py).
const PICTURE := "shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float trace = 0.0;
uniform float clock = 0.0;
//AIR
varying vec3 v_l;
varying vec3 v_ld;
varying vec3 v_s;
varying vec3 v_sd;
void vertex() {
	vec3 at_ = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + normalize(MODEL_NORMAL_MATRIX * NORMAL) * 0.22;
	vec3 l; vec3 ld; vec3 s; vec3 sd;
	air(at_, l, ld, s, sd);
	v_l = l; v_ld = ld; v_s = s; v_sd = sd;
}
void fragment() {
	vec4 c = texture(tex, UV);
	ALBEDO = c.rgb;
	ROUGHNESS = 0.42;
	SPECULAR = 0.35;
	float up = 1.0 - UV.y;
	float way = clamp((c.a - 0.5) * 2.0, 0.0, 1.0) * smoothstep(0.03, -0.03, up - trace * 1.06 + 0.03);
	float head = exp(-pow((up - trace) * 16.0, 2.0)) * step(trace, 0.985);
	way *= smoothstep(0.02, 0.40, dot(c.rgb, vec3(0.33))) * (UV.y < 0.165 ? 0.16 : 1.0);      // the burnt name at the top stays black
	EMISSION = vec3(1.0, 0.56, 0.17) * way * (0.42 + 0.06 * sin(clock * 1.7) + 1.3 * head);
	if (air_on > 0.5) {
		vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		IRRADIANCE = vec4(v_l * facing(v_ld, wn) + v_s * facing(v_sd, wn) + base_k + by_her((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, wn), 1.0);
		vec3 wr = reflect(-(INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, wn);
		RADIANCE = vec4(v_l * facing(v_ld, wr) + v_s * facing(v_sd, wr) + base_k, 1.0);
	}
}
"

## Lying down, a skirt would stand out from her legs like a board and loose hair would hang in the air. bed = the middle of her body on the
## mattress (w 1 = she lies), bed_way = from her feet to her head. The lid has the shape of the blanket (turned2_act2_rooms.gd).
const BED := "shader_type spatial;        // (taken off again in shader(), like that of AIR_CODE)
uniform vec4 bed = vec4(0.0);
uniform vec2 bed_way = vec2(1.0, 0.0);
float bed_lid(vec3 w, float side) {
	float u = clamp((dot(w.xz - bed.xz, bed_way) + 0.90) / 1.32, 0.0, 1.0);
	float toes = exp(-pow((u - 0.10) / 0.09, 2.0));
	float across = side / mix(mix(0.17, 0.26, u), 0.27, toes);
	return bed.y - 0.016 + (mix(0.12, 0.31, smoothstep(0.05, 0.62, u)) * (1.0 - 0.18 * smoothstep(0.62, 1.0, u)) + 0.15 * toes) * exp(-across * across);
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
//AIR
varying vec3 v_l;
varying vec3 v_ld;
varying vec3 v_s;
varying vec3 v_sd;
void vertex() {
	{
		vec3 at_ = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + normalize(MODEL_NORMAL_MATRIX * NORMAL) * 0.14;
		vec3 l; vec3 ld; vec3 s; vec3 sd;
		air(at_, l, ld, s, sd);
		v_l = l; v_ld = ld; v_s = s; v_sd = sd;
	}
}
void fragment() {
	//SOUND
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
	vec3 bump = texture(nrm, UV).rgb * 2.0 - 1.0;
	vec3 skin_n = normalize(NORMAL + (TANGENT * bump.x + BINORMAL * bump.y) * 0.7);
	if (air_on > 0.5) {
		vec3 wn = (INV_VIEW_MATRIX * vec4(skin_n, 0.0)).xyz;
		IRRADIANCE = vec4(v_l * facing(v_ld, wn) + v_s * facing(v_sd, wn) + base_k + by_her((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, wn), 1.0);
		vec3 wr = reflect(-(INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, wn);
		RADIANCE = vec4(v_l * facing(v_ld, wr) + v_s * facing(v_sd, wr) + base_k, 1.0);
	}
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
//BED
//AIR
varying vec3 v_l;
varying vec3 v_ld;
varying vec3 v_s;
varying vec3 v_sd;
varying float v_k;
float h1(float x) { return fract(sin(x * 127.1) * 43758.5453); }
float n1(float x) { float i = floor(x); float f = fract(x); return mix(h1(i), h1(i + 1.0), f * f * (3.0 - 2.0 * f)); }
void vertex() {
	{
		vec3 at_ = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + normalize(MODEL_NORMAL_MATRIX * NORMAL) * 0.14;
		vec3 l; vec3 ld; vec3 s; vec3 sd;
		air(at_, l, ld, s, sd);
		v_l = l; v_ld = ld; v_s = s; v_sd = sd;
	}
	v_k = COLOR.r;
	float k = COLOR.r * smoothstep(1.55, 1.15, VERTEX.y);
	VERTEX.xz += normalize(VERTEX.xz + vec2(1e-4)) * puff * COLOR.r * smoothstep(1.52, 1.42, VERTEX.y);
	VERTEX += (lag * 0.4 + vec3(sin(clock * 2.1 + VERTEX.y * 9.0), 0.0, cos(clock * 1.7 + VERTEX.x * 11.0)) * 0.010 * wind) * k;
	if (bed.w > 0.5) {      // loose hair falls back onto the pillow
		vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float on = smoothstep(0.10, 0.45, COLOR.r);
		w.y = mix(w.y, min(w.y, bed.y + 0.105 + 0.030 * sin(UV.x * 40.0)), on);
		VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	}
}
void fragment() {
	//SOUND
	vec3 t = texture(tex, UV).rgb;
	float g = dot(t, vec3(0.33));
	g = smoothstep(0.16, 0.42, g);                 // the strands
	float sx = UV.x * 260.0 + n1(UV.y * 5.0) * 1.6;
	float fine = 1.0 - smoothstep(0.35, 1.1, fwidth(sx));
	float st = mix(0.5, n1(sx), fine) * 0.6 + n1(UV.x * 70.0 + 9.0) * 0.4;      // single hairs, and locks of them
	ALBEDO = tone * (0.30 + g * 0.55 + st * st * 1.35);
	// The shine of hair needs three directions square to each other. At the tip of a strand they run together, and then every lamp
	// made a white-hot dot there; so they are put square here, and the fine strands are pressed in by hand instead of by NORMAL_MAP.
	vec3 n0 = NORMAL / max(length(NORMAL), 0.05);
	vec3 t0 = TANGENT - n0 * dot(n0, TANGENT);
	t0 = dot(t0, t0) > 1e-3 ? normalize(t0) : normalize(cross(n0, vec3(0.31, 0.90, 0.30)));
	vec3 b0 = cross(n0, t0);
	b0 *= dot(b0, BINORMAL) < 0.0 ? -1.0 : 1.0;
	vec2 nm = texture(nrm, UV).rg * 2.0 - 1.0;
	nm.x = clamp(nm.x + (st - 0.5) * 0.90, -0.88, 0.88);
	vec3 n1 = normalize(t0 * nm.x + b0 * nm.y + n0 * sqrt(max(0.12, 1.0 - dot(nm, nm))));
	NORMAL = n1;
	TANGENT = normalize(t0 - n1 * dot(n1, t0));
	BINORMAL = normalize(b0 - n1 * dot(n1, b0) - TANGENT * dot(TANGENT, b0));
	ROUGHNESS = 0.72 - 0.16 * g;
	SPECULAR = 0.16 + 0.16 * g;
	ANISOTROPY = -0.6;
	RIM = 0.14;
	RIM_TINT = 0.8;
	BACKLIGHT = tone * 0.5;
	if (air_on > 0.5) {
		vec3 wn = (INV_VIEW_MATRIX * vec4(n0, 0.0)).xyz;
		IRRADIANCE = vec4(v_l * facing(v_ld, wn) + v_s * facing(v_sd, wn) + base_k + by_her((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, wn), 1.0);
		vec3 wr = reflect(-(INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, wn);
		RADIANCE = vec4(v_l * facing(v_ld, wr) + v_s * facing(v_sd, wr) + base_k, 1.0);
		vec3 away = -(INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;      // a lamp behind her sets the outer strands alight
		float edge = pow(1.0 - clamp(abs(dot(n0, VIEW)), 0.0, 1.0), 2.0);
		EMISSION += (v_l * facing(v_ld, normalize(away + wn * 0.6)) * 0.55 + v_s * facing(v_sd, normalize(away + wn * 0.6 + vec3(0.0, 0.5, 0.0))) * 0.20) * edge * tone * (0.5 + st) * 1.3;
	}
}
"

const EYE := "shader_type spatial;
uniform sampler2D tex : source_color, filter_linear_mipmap;
//AIR
varying vec3 v_l;
varying vec3 v_ld;
varying vec3 v_s;
varying vec3 v_sd;
void vertex() {
	{
		vec3 at_ = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + normalize(MODEL_NORMAL_MATRIX * NORMAL) * 0.14;
		vec3 l; vec3 ld; vec3 s; vec3 sd;
		air(at_, l, ld, s, sd);
		v_l = l; v_ld = ld; v_s = s; v_sd = sd;
	}
}
void fragment() {
	//SOUND
	ALBEDO = texture(tex, UV).rgb;
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
	if (air_on > 0.5) {
		vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		IRRADIANCE = vec4(v_l * facing(v_ld, wn) + v_s * facing(v_sd, wn) + base_k + by_her((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, wn), 1.0);
		vec3 wr = reflect(-(INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, wn);
		RADIANCE = vec4(v_l * facing(v_ld, wr) + v_s * facing(v_sd, wr) + base_k, 1.0);
	}
#ifndef REAL
	if (air_on > 0.5) {      // the spark of the nearest lamp in them
		vec3 h = normalize((VIEW_MATRIX * vec4(normalize(v_ld + vec3(0.0, 0.05, 0.0)), 0.0)).xyz + VIEW);
		EMISSION = v_l * pow(max(dot(NORMAL, h), 0.0), 260.0) * 3.0;
	}
#endif
}
"

var level := 2
var by_kind := {}            # material keys of turned2_mesh.gd -> Material
var noise: Texture2D
var real: Array = []           # ["REAL"] on the levels with real lamps on walls and people
var _air := {}
# Who gets a value: only the materials whose shader has it, and only when it is another one. (Every value used to go to every material in
# every frame, and the materials of people long gone were kept and written to for ever: the longer one played, the slower it got.)
var _has := {}                 # name of a value -> [WeakRef of a material that has it]
var _new := {}                 # the same for materials made since that value was last given out
var _is := {}                  # name -> the value they have now
static var _asks := {}         # Shader -> the names of its values
static var _shaders := {}
static var _arrays := {}     # picture size -> [Texture2DArray, Texture2DArray]

## Between two points whose directions are opposite there is a pixel with none. Dividing by its length gives "not a number", and the glow
## makes a white ball as big as a face out of that one pixel.
const SOUND := "shader_type spatial;
	if (!(dot(NORMAL, NORMAL) > 1e-6)) NORMAL = VIEW;
	if (!(dot(TANGENT, TANGENT) > 1e-6) || !(dot(BINORMAL, BINORMAL) > 1e-6)) {
		TANGENT = normalize(cross(NORMAL, abs(NORMAL.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
		BINORMAL = cross(NORMAL, TANGENT);
	}
	TANGENT = normalize(TANGENT);      // (too short, at the edge of a strand, the shine of a lamp becomes a white dot)
	BINORMAL = normalize(BINORMAL);
"

static func shader(code: String, defines: Array = []) -> Shader:
	var key := str(hash(code)) + ",".join(PackedStringArray(defines))
	if not _shaders.has(key):
		var s := Shader.new()
		var head := ""
		for d in defines:
			head += "#define %s\n" % d
		# (a checkout that git gave Windows line ends has "//AIR\r\n" in these texts: nothing was put in, and every shader
		# that stands in the worked-out light failed to build, 2026-12-28)
		code = code.replace("\r", "")
		var air_code := AIR_CODE.replace("\r", "")
		var sound := SOUND.replace("\r", "")
		var cut := code.find("\n") + 1
		s.code = (code.substr(0, cut) + head + code.substr(cut)).replace("//BED\n", BED.replace("\r", "").substr(BED.replace("\r", "").find("\n") + 1)).replace("//AIR\n", air_code.substr(air_code.find("\n") + 1)).replace("//SOUND\n", sound.substr(sound.find("\n") + 1))
		_shaders[key] = s
	return _shaders[key]

static func size_for(lv: int) -> int:
	if lv <= 0:                              # a weak PC has the memory for sharper walls, a weak phone has not
		return 512 if RenderingServer.has_method("get_current_rendering_method") and str(RenderingServer.call("get_current_rendering_method")) == "forward_plus" else 256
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
	real = [] if Air.whole(lv) else ["REAL"]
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
	var lit := "//AIR" in code
	m.shader = shader(code, defines + real if lit else defines)
	var me: WeakRef = weakref(m)
	for n in _names(m.shader):
		if not _new.has(n):
			_new[n] = []
		_new[n].append(me)
	if lit:                                  # somebody who comes in later stands in the same light
		for k in _air:
			m.set_shader_parameter(k, _air[k])
	return m

## Values of the light grid: kept, for materials that are made later.
func put_air(name: String, v: Variant) -> void:
	_air[name] = v
	put(name, v)

## Sets a value on every material that has it (wet, night, clock...).
func put(name: String, v: Variant) -> void:
	var late: Array = _new.get(name, [])
	if not _is.has(name) or typeof(_is[name]) != typeof(v) or _is[name] != v:
		_is[name] = v
		var old: Array = _has.get(name, [])
		var gone := false
		for w in old:
			var m = w.get_ref()
			if m == null:
				gone = true
			else:
				m.set_shader_parameter(name, v)
		if gone:
			_has[name] = old.filter(func(w): return w.get_ref() != null)
	if late.is_empty():
		return
	for w in late:
		var m = w.get_ref()
		if m != null:
			m.set_shader_parameter(name, v)
	if not _has.has(name):
		_has[name] = []
	_has[name].append_array(late)
	_new.erase(name)

static func _names(sh: Shader) -> Array:
	if not _asks.has(sh):
		var out: Array = []
		var r := RegEx.create_from_string("(?m)^uniform\\s+\\w+\\s+(\\w+)")
		for q in r.search_all(sh.code):
			out.append(q.get_string(1))
		_asks[sh] = out
	return _asks[sh]
