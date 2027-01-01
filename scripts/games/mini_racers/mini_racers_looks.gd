extends RefCounted

## Mini Racers: how surfaces and light look. Shaders (things, floor, road, wall, glow), the hours of the day a course is
## driven at (LIGHTS), and what each room is made of (ROOMS). Skull mode is the same house at the witching hour.
## Everything reads ONE small picture, games/mini_racers/art/detail.webp (R fine grain, G blotches, B wood grain).

const DETAIL := "res://games/mini_racers/art/detail.webp"

## Time of day. sky / hz: what stands behind the windows (and over the garden) · amb: light in the shade · sun: colour,
## strength, height in degrees, compass · night: the cars drive with their lamps on, lines glow a little.
const LIGHTS := {
	"morning": {"sky": Color("7cc4f2"), "hz": Color("fff0cf"), "amb": Color("e6e4f2"), "amb_e": 0.60, "sun": Color("ffe6b4"), "sun_e": 1.30, "high": 40.0, "yaw": 38.0, "fog": Color("f4e6cf"), "fog_d": 0.0011},
	"day": {"sky": Color("4aa2ec"), "hz": Color("d6efff"), "amb": Color("e2ebfa"), "amb_e": 0.62, "sun": Color("fff6e2"), "sun_e": 1.36, "high": 50.0, "yaw": 32.0, "fog": Color("dde9f2"), "fog_d": 0.0009},
	"evening": {"sky": Color("7a6cc0"), "hz": Color("ffb070"), "amb": Color("d9c8dc"), "amb_e": 0.52, "sun": Color("ffbd78"), "sun_e": 1.36, "high": 28.0, "yaw": 48.0, "fog": Color("eab58c"), "fog_d": 0.0014},
	"dusk": {"sky": Color("3d3a78"), "hz": Color("e08a80"), "amb": Color("a8a0cc"), "amb_e": 0.56, "sun": Color("f0a890"), "sun_e": 0.92, "high": 30.0, "yaw": 52.0, "fog": Color("8a7aa0"), "fog_d": 0.0020, "night": true},
	"night": {"sky": Color("0b1436"), "hz": Color("2c4a86"), "amb": Color("7f96d8"), "amb_e": 0.50, "sun": Color("a8c2ff"), "sun_e": 0.66, "high": 46.0, "yaw": 40.0, "fog": Color("1a2852"), "fog_d": 0.0022, "night": true},
	"tv": {"sky": Color("0a1030"), "hz": Color("24386e"), "amb": Color("8a88c8"), "amb_e": 0.50, "sun": Color("9ab4ff"), "sun_e": 0.60, "high": 40.0, "yaw": 20.0, "fog": Color("1c2048"), "fog_d": 0.0022, "night": true},
	"dark": {"sky": Color("7cc4f2"), "hz": Color("fff0cf"), "amb": Color("8fa0b8"), "amb_e": 0.46, "sun": Color("ffe2b0"), "sun_e": 0.62, "high": 36.0, "yaw": 40.0, "fog": Color("2c3444"), "fog_d": 0.0034, "night": true},
}
const SKULL := {"sky": Color("0a0418"), "hz": Color("3a1258"), "amb": Color("9a80d8"), "amb_e": 0.50, "sun": Color("a890ff"), "sun_e": 0.72, "fog": Color("1e0c34"), "fog_d": 0.0022, "night": true}

## Floor kinds: 0 tiles, 1 boards, 2 carpet, 3 checked cloth, 4 bathroom tiles, 5 old planks, 6 soil, 7 lawn.
## Wall kinds: 0 paint over kitchen tiles, 1 striped paper, 2 dots, 3 bathroom tiles, 4 old boards, 5 none (outdoors), 6 glass.
const ROOMS := {
	"kitchen": {"floor": 0, "f1": Color("e8dcc4"), "f2": Color("b9603f"), "wall": 0, "w1": Color("f3d489"), "w2": Color("f4f1e8"), "trim": Color("fbf8ef")},
	"table": {"dim": 0.9, "floor": 3, "f1": Color("f7f3ea"), "f2": Color("4a86c4"), "wall": 0, "w1": Color("f3d489"), "w2": Color("f4f1e8"), "trim": Color("fbf8ef")},
	"living": {"floor": 1, "f1": Color("a86a3c"), "f2": Color("8a5230"), "wall": 1, "w1": Color("5f8f8a"), "w2": Color("6f9e97"), "trim": Color("f4eee0")},
	"play": {"floor": 2, "f1": Color("6fb7d8"), "f2": Color("5aa2c6"), "wall": 2, "w1": Color("ffd98a"), "w2": Color("ff8fa8"), "trim": Color("ffffff")},
	"bath": {"dim": 0.84, "floor": 4, "f1": Color("eef4f5"), "f2": Color("6fb4c4"), "wall": 3, "w1": Color("e9f3f4"), "w2": Color("8ccbd8"), "trim": Color("ffffff")},
	"attic": {"floor": 5, "f1": Color("8a6642"), "f2": Color("6b4c30"), "wall": 4, "w1": Color("7d5c3e"), "w2": Color("62462e"), "trim": Color("4f3824")},
	"greenhouse": {"floor": 6, "f1": Color("5b3d28"), "f2": Color("7a5638"), "wall": 6, "w1": Color("f2f5ee"), "w2": Color("bfe3ea"), "trim": Color("f4f6f0")},
	"garden": {"floor": 7, "f1": Color("5da23f"), "f2": Color("7bbd4e"), "wall": 5, "w1": Color("ffffff"), "w2": Color("ffffff"), "trim": Color("ffffff")},
	"anthill": {"floor": 6, "f1": Color("8a5e38"), "f2": Color("a97a4a"), "wall": 5, "w1": Color("ffffff"), "w2": Color("ffffff"), "trim": Color("ffffff")},
}

## What the road is laid with: kind in the shader, its colour, a second colour, its line colour, the edge.
const ROADS := {
	"paper": {"kind": 0, "c1": Color("f2ead6"), "c2": Color("d8c8a4"), "line": Color("e0552f"), "edge": Color("e0552f")},
	"cloth": {"kind": 1, "c1": Color("d8483c"), "c2": Color("b93228"), "line": Color("fff3dc"), "edge": Color("ffd257")},
	"wood": {"kind": 2, "c1": Color("e3b678"), "c2": Color("c9955a"), "line": Color("ffffff"), "edge": Color("2f7fd0")},
	"books": {"kind": 3, "c1": Color("c8402c"), "c2": Color("2f6fb0"), "line": Color("ffe28a"), "edge": Color("f2ead2")},
	"plastic": {"kind": 4, "c1": Color("ff8a24"), "c2": Color("ee6f12"), "line": Color("ffffff"), "edge": Color("2a6fdc")},
	"towel": {"kind": 5, "c1": Color("ff8f7a"), "c2": Color("ece4d2"), "line": Color("2f9fc0"), "edge": Color("2f9fc0")},
	"planks": {"kind": 6, "c1": Color("c79257"), "c2": Color("a87442"), "line": Color("fff3d8"), "edge": Color("8a5a30")},
	"dirt": {"kind": 7, "c1": Color("b98654"), "c2": Color("8f6238"), "line": Color("f2e2bd"), "edge": Color("6f4a2a")},
}

## Shared by every surface: the sun comes in through tall windows and lies in panes over floor, road, toys and cars alike
## (outdoors: through leaves), polished things show the windows, and light bounces up off the floor.
const AIR := """
uniform vec3 sun_dir = vec3(0.4, 0.8, 0.4);        // towards the sun
uniform int panes = 1;                             // 0 none, 1 windows, 2 leaves
uniform vec2 pane_k = vec2(0.80, 1.18);            // how dark beside, how bright within
uniform vec3 bounce = vec3(0.5, 0.4, 0.3);         // the floor's colour, thrown back up
uniform vec3 above = vec3(0.6, 0.7, 0.8);
uniform float mirror = 1.0;
uniform vec3 sun_c = vec3(1.0);                    // for the lean version, which lights itself
uniform vec3 amb_c = vec3(0.5);
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable;
float lit_at(vec3 p) {
	if (panes == 0) { return 1.0; }
	vec2 q = p.xz - sun_dir.xz / max(sun_dir.y, 0.25) * p.y;
	if (panes == 2) {
		float a = textureLod(detail, q * 0.0065 + vec2(0.004 * sin(TIME * 0.7), 0.0), 1.0).g;
		float b = textureLod(detail, q.yx * 0.019 + vec2(0.0, 0.006 * sin(TIME * 1.1)), 1.0).g;
		return mix(pane_k.x, pane_k.y, smoothstep(0.40, 0.56, a * 0.65 + b * 0.35));
	}
	vec2 al = normalize(sun_dir.xz + vec2(0.0001));
	vec2 m = vec2(dot(q, vec2(-al.y, al.x)), dot(q, al));
	vec2 f = abs(mod(m + vec2(37.0, 61.0), vec2(128.0, 190.0)) - vec2(64.0, 95.0));
	float in_ = (1.0 - smoothstep(38.0, 44.0, f.x)) * (1.0 - smoothstep(56.0, 66.0, f.y));
	float bar = smoothstep(1.2, 3.6, f.x) * smoothstep(1.6, 4.6, abs(f.y - 19.0));
	return mix(pane_k.x, pane_k.y, in_ * mix(0.35, 1.0, bar));
}
// the windows, as something polished shows them
float window_in(vec3 r) {
	vec2 f = vec2(abs(fract(atan(r.z, r.x) * 0.4775) - 0.5) * 2.0, r.y);
	float a = (1.0 - smoothstep(0.17, 0.22, f.x)) * smoothstep(0.10, 0.17, f.y) * (1.0 - smoothstep(0.62, 0.72, f.y));
	return a * smoothstep(0.012, 0.035, f.x) * smoothstep(0.015, 0.04, abs(f.y - 0.40)) * mirror;
}
"""

const THING := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, CULL;
AIR
uniform vec3 tint = vec3(1.0);
uniform float foot = 0.0;          // 1: darker towards the floor it stands on
uniform float bright = 1.0;        // how strongly lamps and screens glow
uniform float rim = 0.18;
uniform float grain = 0.05;        // how fine the grain is, in rounds of the picture per unit
uniform float sway = 0.0;          // 1: a plant in the wind, the more the higher up
varying float low;
varying vec3 base;
varying float finish;
varying vec3 own;
varying vec3 own_n;
varying vec3 at;
varying vec3 world_n;
void vertex() {
	base = pow(COLOR.rgb, vec3(2.2)) * tint;
	finish = COLOR.a;
	own = VERTEX;
	if (sway > 0.0) {
		float high = min(VERTEX.y, 24.0);
		vec2 where = MODEL_MATRIX[3].xz * 0.045;
		float gust = 0.6 + 0.4 * sin(TIME * 0.7 + where.x * 1.3);
		VERTEX.x += sway * high * 0.030 * gust * sin(TIME * 1.9 + where.x * 3.0 + where.y * 2.0 + high * 0.05);
		VERTEX.z += sway * high * 0.022 * gust * cos(TIME * 1.5 + where.y * 3.0 + high * 0.07);
	}
	own_n = abs(NORMAL);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	low = mix(1.0, 0.55 + 0.45 * smoothstep(0.0, 4.0, VERTEX.y), foot) * (0.90 + 0.10 * NORMAL.y);
}
void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec2 uv = own_n.y > max(own_n.x, own_n.z) ? own.xz : (own_n.x > own_n.z ? own.zy : own.xy);
	vec3 d = texture(detail, uv * grain).rgb;
	vec3 fine = texture(detail, uv * grain * 5.0).rgb;
	float light = mix(lit_at(at), 0.86, smoothstep(0.3, 0.9, -world_n.y));
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	vec3 c = base * low * light;
	if (finish < 0.1) {
		ALBEDO = base * 0.4;
		EMISSION = base * bright;
		ROUGHNESS = 0.6;
		SPECULAR = 0.2;
	} else if (finish < 0.28) {
		// metal without a mirror: a sky band and the windows, painted by the angle
		float sky = smoothstep(-0.2, 0.9, r.y);
		c *= mix(0.40, 1.15, sky);
		ALBEDO = c;
		EMISSION = (vec3(0.30) + 0.35 * base) * window_in(r) * above;
		ROUGHNESS = 0.25;
		SPECULAR = 0.9;
	} else if (finish < 0.5) {
		c *= 0.95 + 0.10 * d.g;
		ALBEDO = c;
		EMISSION = above * (window_in(r) * (0.16 + 0.5 * edge) + 0.07 * smoothstep(0.55, 1.0, r.y) + 0.13 * edge * mirror);
		ROUGHNESS = 0.18;
		SPECULAR = 0.6;
	} else if (finish < 0.8) {
		c *= 0.86 + 0.18 * d.g + 0.12 * fine.b;
		ALBEDO = c;
		EMISSION = above * window_in(r) * 0.12 * edge;
		ROUGHNESS = 0.5;
		SPECULAR = 0.35;
	} else {
		c *= 0.78 + 0.20 * d.g + 0.26 * fine.r;
		ALBEDO = c;
		ROUGHNESS = 0.95;
		SPECULAR = 0.08;
	}
	// from below the floor's colour, from above the sky's
	EMISSION += c * (mix(bounce, above, 0.5 + 0.5 * world_n.y) * 0.13 + edge * rim * (0.5 + 0.5 * above));
}
"""

## What grows, for weak chips and phones: the look of THING with everything worked out per corner, so a bed of a thousand
## plants costs the pixels next to nothing (UHD 600, 2026-12-31; numbers in docs/claude/mini-racers.md).
const LEAF := """
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_back;
AIR
uniform vec3 tint = vec3(1.0);
uniform float foot = 0.0;
uniform float bright = 1.0;
uniform float rim = 0.18;
uniform float sway = 0.0;
varying vec3 seen;
void vertex() {
	vec3 base = pow(COLOR.rgb, vec3(2.2)) * tint;
	float low = mix(1.0, 0.55 + 0.45 * smoothstep(0.0, 4.0, VERTEX.y), foot) * (0.90 + 0.10 * NORMAL.y);
	float high = min(VERTEX.y, 24.0);
	vec2 where = MODEL_MATRIX[3].xz * 0.045;
	float gust = 0.6 + 0.4 * sin(TIME * 0.7 + where.x * 1.3);
	VERTEX.x += sway * high * 0.030 * gust * sin(TIME * 1.9 + where.x * 3.0 + where.y * 2.0 + high * 0.05);
	VERTEX.z += sway * high * 0.022 * gust * cos(TIME * 1.5 + where.y * 3.0 + high * 0.07);
	vec3 n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float edge = pow(1.0 - clamp(dot(n, normalize(CAMERA_POSITION_WORLD - at)), 0.0, 1.0), 3.0);
	vec3 c = base * low * mix(lit_at(at), 0.86, smoothstep(0.3, 0.9, -n.y));
	seen = c * (amb_c + sun_c * max(dot(n, sun_dir), 0.0)) + c * (mix(bounce, above, 0.5 + 0.5 * n.y) * 0.13 + edge * rim * (0.5 + 0.5 * above));
}
void fragment() { ALBEDO = seen; }
"""

const FLOOR := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform int kind = 0;
uniform vec3 f1 : source_color;
uniform vec3 f2 : source_color;
uniform vec3 tint = vec3(1.0);
AIR
uniform sampler2D dark : filter_linear, repeat_disable;       // shade under and round what stands here
uniform vec4 area = vec4(0.0, 0.0, 1.0, 1.0);                 // its corner and size
varying vec2 at;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() {
	vec3 d = texture(detail, at * 0.11).rgb;
	vec3 big = texture(detail, at * 0.009).rgb;
	float px = max(fwidth(at.x), fwidth(at.y)) + 0.0001;
	vec3 col = f1;
	float rough = 0.6;
	float spec = 0.3;
	if (kind == 0 || kind == 4) {
		float size = kind == 0 ? 21.0 : 13.0;
		vec2 c = at / size;
		vec2 id = floor(c);
		vec2 f = abs(fract(c) - 0.5) * size;
		float grout = smoothstep(size * 0.5 - 0.42 - px, size * 0.5 - 0.42 + px, max(f.x, f.y));
		float odd = mod(id.x + id.y, 2.0);
		col = kind == 0 ? mix(f1, f2, odd) : (hash(id) > 0.86 ? f2 : f1);
		col *= 0.93 + 0.11 * hash(id + 3.0) - 0.06 * (d.r - 0.5) + 0.08 * (big.g - 0.5);
		// a bevel that catches the light on the near edges
		float bev = smoothstep(size * 0.5 - 1.1, size * 0.5 - 0.42, max(f.x, f.y)) * (1.0 - grout);
		col *= 1.0 + 0.10 * bev;
		col = mix(col, kind == 0 ? vec3(0.42, 0.36, 0.30) : vec3(0.55, 0.62, 0.64), grout);
		rough = mix(0.22 + 0.12 * d.g, 0.9, grout);
		spec = mix(0.5, 0.05, grout);
	} else if (kind == 1 || kind == 5) {
		float w = kind == 1 ? 7.5 : 11.0;
		float row = floor(at.y / w);
		float shift = hash(vec2(row, 1.0)) * 80.0;
		float len = 78.0;
		float cell = floor((at.x + shift) / len);
		float tone = hash(vec2(cell, row));
		vec2 e = vec2(abs(fract((at.x + shift) / len) - 0.5) * len, abs(fract(at.y / w) - 0.5) * w);
		float gap = kind == 1 ? 0.07 : 0.22;
		float seam = max(smoothstep(len * 0.5 - gap - px, len * 0.5 - gap + px, e.x), smoothstep(w * 0.5 - gap - px, w * 0.5 - gap + px, e.y));
		float g = texture(detail, vec2(at.x * 0.013 + tone * 3.0, at.y * 0.09 + tone * 7.0)).b;
		float fine = texture(detail, vec2(at.x * 0.05 + tone, at.y * 0.34)).b;
		col = mix(f1, f2, tone * 0.75) * (0.80 + 0.30 * g + 0.12 * (fine - 0.5));
		col = mix(col, col * 0.25, seam);
		if (kind == 5) {
			vec2 nail = vec2(min(e.x, abs(e.x - len * 0.5 + 2.0)), abs(e.y - w * 0.28));
			col *= 1.0 - 0.6 * (1.0 - smoothstep(0.25, 0.25 + px, length(vec2(len * 0.5 - 2.0 - e.x, e.y - w * 0.28))));
			col *= 0.82 + 0.3 * big.g;
			rough = 0.95; spec = 0.05;
		} else { rough = 0.30 + 0.2 * g + 0.5 * seam; spec = 0.5; }
	} else if (kind == 2) {
		float tuft = texture(detail, at * 0.33).r;
		float swirl = 0.5 + 0.5 * sin(at.x * 0.10 + 2.0 * big.g * 6.28) * sin(at.y * 0.09);
		col = mix(f1, f2, smoothstep(0.35, 0.65, swirl)) * (0.80 + 0.34 * tuft);
		// roads and spots of a play mat
		vec2 q = mod(at, 96.0) - 48.0;
		float dotty = 1.0 - smoothstep(7.0 - px, 7.0 + px, length(q));
		vec3 hue = hash(floor(at / 96.0)) > 0.5 ? vec3(0.95, 0.62, 0.12) : vec3(0.86, 0.22, 0.36);
		col = mix(col, hue * (0.80 + 0.34 * tuft), dotty);
		rough = 1.0; spec = 0.0;
	} else if (kind == 3) {
		vec2 c = floor(at / 9.0);
		float a = mod(c.x, 2.0) + mod(c.y, 2.0);
		float weave = 0.5 + 0.25 * (sin(at.x * 9.0) + sin(at.y * 9.0)) * (1.0 - smoothstep(0.1, 0.3, px));
		col = mix(f1, f2, a * 0.5) * (0.90 + 0.13 * weave) * (0.96 + 0.08 * big.g);
		rough = 0.95; spec = 0.05;
	} else {
		vec3 mid = texture(detail, at.yx * 0.041).rgb;
		if (kind == 6) {
			col = mix(f1, f2, smoothstep(0.25, 0.8, big.g * 0.6 + mid.g * 0.4)) * (0.62 + 0.62 * d.r);
			vec2 cell = floor(at * 0.9);
			vec2 q = fract(at * 0.9) - 0.5 - (vec2(hash(cell), hash(cell + 5.0)) - 0.5) * 0.5;
			float s = 0.10 + 0.16 * hash(cell + 9.0);
			float on = step(0.72, hash(cell + 2.0)) * (1.0 - smoothstep(0.12, 0.4, px));
			col *= 1.0 - 0.45 * on * (1.0 - smoothstep(s, s * 1.4, length(q - vec2(0.05, 0.06))));
			col = mix(col, mix(vec3(0.42, 0.36, 0.30), vec3(0.62, 0.52, 0.40), hash(cell + 7.0)), on * (1.0 - smoothstep(s * 0.8, s, length(q))));
		} else {
			float blade = texture(detail, vec2(at.x * 0.55 + at.y * 0.12, at.y * 0.09)).r;
			float mow = 0.5 + 0.5 * sin(at.x * 0.075);
			col = mix(f1, f2, smoothstep(0.3, 0.7, mid.g * 0.5 + big.g * 0.5)) * (0.55 + 0.72 * blade) * (0.92 + 0.12 * smoothstep(0.4, 0.6, mow));
		}
		rough = 1.0; spec = 0.0;
	}
	float shade = texture(dark, (at - area.xy) / area.zw).r;
	vec3 away = (INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz;
	ALBEDO = col * tint * shade * lit_at(vec3(at.x, 0.0, at.y));
	if (spec > 0.25) {          // polished: the windows lie in it, the more so the flatter you look
		vec3 r = normalize(vec3(away.x + 0.05 * (d.g - 0.5), abs(away.y) + 0.03 * (d.r - 0.5), away.z));
		float flat_ = pow(1.0 - abs(away.y), 4.0);
		EMISSION = above * (window_in(vec3(r.x, r.y * 2.2, r.z)) * 0.42 + 0.07) * flat_ * shade * (1.0 - rough);
	}
	ROUGHNESS = rough;
	SPECULAR = spec * shade;
}
"""

## The road. UV = units from its middle, units along it. COLOR: r = shade, g = ramp of a jump (0..1), b = 1 on the strip
## beside the road where it leaves the floor, a = 1 where the road is high enough to fall off.
const ROAD := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
uniform int kind = 0;
uniform vec3 c1 : source_color;
uniform vec3 c2 : source_color;
uniform vec3 line : source_color;
uniform vec3 edge : source_color;
uniform vec3 tint = vec3(1.0);
uniform float half_w = 6.5;
uniform float glow = 0.0;
uniform vec3 neon : source_color = vec3(0.2, 1.0, 0.1);
AIR
uniform sampler2D dark : filter_linear, repeat_disable;
uniform vec4 area = vec4(0.0, 0.0, 1.0, 1.0);
varying vec3 at;
float hash(float p) { return fract(sin(p * 12.9898) * 43758.5453); }
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 m = UV;
	float px = fwidth(m.x) + 0.0001;
	float py = fwidth(m.y) + 0.0001;
	vec3 d = texture(detail, m * 0.17).rgb;
	vec3 big = texture(detail, m * vec2(0.03, 0.012)).rgb;
	vec3 col = c1;
	float rough = 0.8;
	float spec = 0.15;
	float e = abs(m.x);
	float dash = smoothstep(0.0, py, fract(m.y / 9.0) * 9.0 - 0.3) * (1.0 - smoothstep(4.3 - py, 4.3 + py, fract(m.y / 9.0) * 9.0));
	float mid = (1.0 - smoothstep(0.17, 0.17 + px, e)) * dash;
	float side = smoothstep(half_w - 0.75 - px, half_w - 0.75 + px, e);
	if (kind == 0) {            // baking paper, a printed line down each side
		col = mix(c1, c2, 0.35 * big.g + 0.12 * d.r) * (0.95 + 0.06 * sin(m.x * 1.1 + 3.0 * big.g));
		float fold = 1.0 - smoothstep(0.05, 0.05 + py, abs(fract(m.y / 26.0) - 0.5) * 26.0);
		col *= 1.0 - 0.16 * fold;
		rough = 0.7;
	} else if (kind == 1) {     // a table runner
		float stripe = smoothstep(0.5 - 0.02, 0.5 + 0.02, abs(fract(e / 3.1) - 0.5) * 2.0);
		float weave = 0.5 + 0.25 * (sin(m.x * 14.0) + sin(m.y * 14.0)) * (1.0 - smoothstep(0.06, 0.2, px + py));
		col = mix(c1, c2, stripe) * (0.86 + 0.2 * weave);
		rough = 1.0; spec = 0.0;
	} else if (kind == 2) {     // wooden track pieces, clicked together
		float piece = floor(m.y / 24.0);
		float g = texture(detail, vec2(m.y * 0.02 + hash(piece), m.x * 0.11 + hash(piece + 3.0))).b;
		col = mix(c1, c2, g * 0.7) * (0.94 + 0.10 * hash(piece));
		float seam = 1.0 - smoothstep(0.10, 0.10 + py, abs(fract(m.y / 24.0) - 0.5) * -24.0 + 12.0);
		float knob = 1.0 - smoothstep(0.0, 0.10 + px, abs(length(vec2(m.x, (fract(m.y / 24.0)) * 24.0 - 1.4)) - 1.3) - 0.05);
		col *= 1.0 + 0.16 * (1.0 - smoothstep(0.1, 0.55, abs(abs(fract(m.y / 24.0) - 0.5) * -24.0 + 12.0)));
		col *= 1.0 - 0.6 * max(seam, knob);
		float groove = 1.0 - smoothstep(0.35, 0.35 + px, abs(e - 3.3));
		col *= 1.0 - 0.30 * groove;
		rough = 0.45; spec = 0.35;
	} else if (kind == 3) {     // book covers laid end to end
		float piece = floor(m.y / 17.0);
		float u = fract(m.y / 17.0) * 17.0;
		float h = hash(piece + 1.0);
		col = h < 0.25 ? c1 : (h < 0.5 ? c2 : (h < 0.75 ? vec3(0.03, 0.22, 0.10) : vec3(0.25, 0.09, 0.32)));
		float frame = 1.0 - smoothstep(0.13, 0.13 + px + py, abs(max(e - half_w + 1.9, abs(u - 8.5) - 6.6)));
		col = mix(col * (0.80 + 0.35 * d.r), line, frame * 0.8);
		float gap = smoothstep(8.1, 8.1 + py + 0.05, abs(u - 8.5));
		col = mix(col, vec3(0.78, 0.72, 0.58) * (0.7 + 0.5 * fract(m.x * 0.0 + u * 3.0)), gap);
		mid *= 0.0;
		rough = 0.6; spec = 0.25;
	} else if (kind == 4) {     // toy race track: smooth plastic, clips every so often
		col = mix(c1, c2, smoothstep(0.35, 0.65, big.g));
		float seam = 1.0 - smoothstep(0.12, 0.12 + py, 11.0 - abs(fract(m.y / 22.0) - 0.5) * 22.0);
		col *= 1.0 - 0.45 * seam;
		rough = 0.28; spec = 0.5;
	} else if (kind == 5) {     // terry towel with broad stripes
		float loops = texture(detail, m * 0.42).r;
		float stripe = step(0.5, fract(m.y / 22.0));
		col = mix(c1, c2, stripe) * (0.74 + 0.40 * loops);
		rough = 1.0; spec = 0.0;
	} else if (kind == 6) {     // planks across, nailed down
		float w = 2.7;
		float id = floor(m.y / w);
		float u = abs(fract(m.y / w) - 0.5) * w;
		float g = texture(detail, vec2(m.x * 0.035 + hash(id) * 5.0, m.y * 0.10 + hash(id + 2.0))).b;
		col = mix(c1, c2, hash(id + 4.0)) * (0.66 + 0.55 * g);
		float gap = smoothstep(w * 0.5 - 0.09 - py, w * 0.5 - 0.09 + py, u);
		col *= 1.0 + 0.22 * smoothstep(w * 0.5 - 0.42, w * 0.5 - 0.12, u) * (1.0 - gap);      // the sawn edge
		col *= 1.0 - 0.85 * gap;
		float nail = 1.0 - smoothstep(0.12, 0.12 + px + py, length(vec2(e - half_w + 1.1, u - 0.6)));
		col = mix(col, vec3(0.30, 0.31, 0.34), nail);
		rough = 0.85; spec = 0.1;
		mid *= 0.55;
	} else {                    // a trodden path
		vec3 r2 = texture(detail, m.yx * 0.05).rgb;
		col = mix(c1, c2, 0.55 * r2.g + 0.45 * big.g) * (0.66 + 0.56 * d.r);
		float rut = 1.0 - smoothstep(0.7, 1.7, abs(e - 2.6 - 0.5 * sin(m.y * 0.11)));
		float tread = 0.5 + 0.5 * sin(m.y * 5.2);
		col *= 1.0 - rut * (0.16 + 0.12 * tread * (1.0 - smoothstep(0.1, 0.35, py)));
		side *= smoothstep(0.2, 0.6, r2.r + 0.4 * r2.g) * 0.7;
		mid *= 0.35;
		rough = 1.0; spec = 0.0;
	}
	col = mix(col, line * (0.88 + 0.15 * d.r), max(mid, 0.0));
	col = mix(col, edge * (0.88 + 0.15 * d.r), side);
	// where one can fall off: red and white along the edge
	float warn = side * COLOR.a;
	vec3 bars = step(0.5, fract(m.y / 4.0)) > 0.5 ? vec3(0.86, 0.06, 0.05) : vec3(0.95);
	col = mix(col, bars, warn);
	// the strip beside the road where it comes off the floor
	col = mix(col, edge * 0.5 * (0.75 + 0.4 * d.r), COLOR.b);
	// a jump: a yellow ruler with its marks
	if (COLOR.g > 0.01) {
		vec3 r = vec3(0.93, 0.62, 0.06) * (0.90 + 0.14 * d.r);
		float t = fract(m.x / 1.0 + 0.5);
		float cm = 1.0 - smoothstep(0.05, 0.05 + px, abs(t - 0.5));
		r = mix(r, vec3(0.10, 0.07, 0.05), cm * step(COLOR.g, 0.35 + 0.15 * step(4.5, mod(abs(m.x), 5.0))));
		vec2 c = vec2(m.x, COLOR.g * 9.0);
		float chev = abs(fract((c.y - abs(c.x) * 0.55) / 4.5) - 0.5);
		r = mix(r, vec3(0.86, 0.10, 0.05), (1.0 - smoothstep(0.16, 0.18, chev)) * (1.0 - smoothstep(2.6, 2.7, e)) * step(0.45, COLOR.g));
		col = r;
		rough = 0.4; spec = 0.4;
	}
	// where everybody drives it is worn, and rubber stays behind
	col *= 1.0 - (kind == 7 ? 0.0 : 0.16) * smoothstep(0.25, 0.75, big.r * 0.5 + d.g * 0.6) * exp(-pow((e - 2.0) / 1.1, 2.0));
	float shade = mix(texture(dark, (at.xz - area.xy) / area.zw).r, 1.0, smoothstep(0.3, 2.0, at.y));
	ALBEDO = col * tint * COLOR.r * mix(1.0, shade, 0.75) * lit_at(at);
	ROUGHNESS = rough;
	SPECULAR = spec * 0.7;
	vec3 polish = vec3(0.0);
	if (spec > 0.2) {
		vec3 away = (INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz;
		float flat_ = pow(1.0 - abs(away.y), 4.0);
		polish = above * (window_in(normalize(vec3(away.x + 0.05 * (d.g - 0.5), abs(away.y) * 2.2, away.z))) * 0.42 + 0.05) * flat_ * (1.0 - rough);
	}
	EMISSION = polish + glow * neon * smoothstep(half_w - 1.6, half_w - 0.2, e) * (1.0 - COLOR.b) * 0.9 + glow * 0.25 * neon * mid;
}
"""

const WALL := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
uniform int kind = 0;
uniform vec3 w1 : source_color;
uniform vec3 w2 : source_color;
uniform vec3 tint = vec3(1.0);
AIR
// UV = units along the wall, units up
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 m = UV;
	float px = max(fwidth(m.x), fwidth(m.y)) + 0.0001;
	vec3 d = texture(detail, m * 0.05).rgb;
	vec3 big = texture(detail, m * 0.006).rgb;
	vec3 col = w1;
	float rough = 0.95;
	float spec = 0.05;
	if (kind == 0) {
		col = w1 * (0.95 + 0.08 * big.g);
		if (m.y < 62.0) {
			vec2 c = m / vec2(12.0, 8.0);
			c.x += 0.5 * mod(floor(c.y), 2.0);
			vec2 f = abs(fract(c) - 0.5) * vec2(12.0, 8.0);
			float grout = max(smoothstep(5.75 - px, 5.75 + px, f.x), smoothstep(3.75 - px, 3.75 + px, f.y));
			vec3 t = hash(floor(c)) > 0.9 ? vec3(0.24, 0.55, 0.66) : w2;
			col = mix(t * (0.94 + 0.08 * hash(floor(c) + 1.0)), vec3(0.62, 0.60, 0.55), grout);
			rough = 0.3; spec = 0.4;
		}
		col = mix(col, vec3(0.85, 0.32, 0.16), smoothstep(62.0, 62.2, m.y) * (1.0 - smoothstep(64.0, 64.2, m.y)));
	} else if (kind == 1) {
		float s = fract(m.x / 15.0);
		col = mix(w1, w2, smoothstep(0.48, 0.5, s) * (1.0 - smoothstep(0.98, 1.0, s)));
		vec2 q = vec2(fract(m.x / 15.0) - 0.25, fract(m.y / 22.0 + 0.5 * floor(m.x / 15.0) * 1.0) - 0.5) * vec2(15.0, 22.0);
		float leaf = min(length(q * vec2(1.0, 0.55)) - 2.0, min(length(q - vec2(2.6, -2.4)) - 1.1, length(q - vec2(-2.6, -2.4)) - 1.1));
		col = mix(col, w2 * 1.35, 1.0 - smoothstep(-px, px, leaf));
		if (m.y < 34.0) { col = vec3(0.86, 0.82, 0.72) * (0.96 + 0.05 * d.r); float p = abs(fract(m.x / 26.0) - 0.5) * 26.0; float fr = 1.0 - smoothstep(0.3, 0.3 + px, abs(max(p - 9.5, abs(m.y - 20.0) - 9.0))); col *= 1.0 - 0.22 * fr; }
	} else if (kind == 2) {
		vec2 c = m / 17.0;
		c.x += 0.5 * mod(floor(c.y), 2.0);
		vec2 q = (fract(c) - 0.5) * 17.0;
		float h = hash(floor(c));
		float a = atan(q.y, q.x);
		float shape = h > 0.5 ? length(q) - 2.5 : length(q) * (0.72 + 0.28 * cos(a * 5.0)) - 2.3;
		vec3 hue = h > 0.75 ? w2 : (h > 0.5 ? vec3(0.22, 0.62, 0.86) : (h > 0.25 ? vec3(1.0) : vec3(0.36, 0.72, 0.36)));
		col = mix(w1, hue, 1.0 - smoothstep(-px, px, shape));
	} else if (kind == 3) {
		vec2 c = m / 9.0;
		vec2 f = abs(fract(c) - 0.5) * 9.0;
		float grout = smoothstep(4.25 - px, 4.25 + px, max(f.x, f.y));
		float band = step(72.0, m.y) * step(m.y, 81.0);
		col = mix(mix(w1, w2, band), w2, step(0.93, hash(floor(c))));
		col = mix(col * (0.95 + 0.07 * hash(floor(c) + 2.0)), vec3(0.66, 0.74, 0.76), grout);
		rough = mix(0.22, 0.9, grout); spec = 0.45;
	} else if (kind == 4) {
		float id = floor(m.y / 11.0);
		float u = abs(fract(m.y / 11.0) - 0.5) * 11.0;
		float g = texture(detail, vec2(m.x * 0.012 + hash(vec2(id, 1.0)), m.y * 0.07)).b;
		col = mix(w1, w2, hash(vec2(id, 4.0))) * (0.68 + 0.5 * g);
		col *= 1.0 - 0.75 * smoothstep(5.3 - px, 5.3 + px, u);
	}
	col *= 0.80 + 0.20 * smoothstep(0.0, 26.0, m.y);
	ALBEDO = col * tint * COLOR.r * (0.94 + 0.12 * d.g);
	ROUGHNESS = rough;
	SPECULAR = spec;
}
"""

const GHOST := """
shader_type spatial;
render_mode unshaded, cull_back, blend_add, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color = vec3(0.4, 0.9, 1.0);
uniform float strength = 1.0;
varying float high;
void vertex() { high = VERTEX.y; }
void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = tint * (0.16 + edge * 0.95) * (0.75 + 0.25 * sin(high * 34.0 - TIME * 5.0));
	ALPHA = strength;
}
"""

## A beam of dusty light from a window, and the view through it.
const SHAFT := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 tint : source_color = vec3(1.0, 0.9, 0.7);
uniform float strength = 0.10;
void fragment() {
	float a = smoothstep(0.0, 0.25, UV.x) * smoothstep(0.0, 0.25, 1.0 - UV.x) * smoothstep(1.0, 0.1, UV.y);
	ALBEDO = tint * strength * a * (0.85 + 0.15 * sin(UV.x * 21.0 + TIME * 0.3));
}
"""

## The sky over the garden, and what little of it the attic shows.
const SKY := """
shader_type sky;
uniform vec3 top : source_color;
uniform vec3 low : source_color;
uniform vec3 sun : source_color;
uniform vec3 sun_dir = vec3(0.4, 0.8, 0.4);
uniform float night = 0.0;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
void sky() {
	float h = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 c = mix(low, top, pow(smoothstep(0.0, 0.62, h), 0.75));
	float s = clamp(dot(EYEDIR, normalize(sun_dir)), 0.0, 1.0);
	c += sun * (0.35 * pow(s, 9.0) + 1.2 * pow(s, 420.0)) * (1.0 - 0.6 * night);
	vec2 q = EYEDIR.xz / (0.16 + h);
	float n = textureLod(detail, q * 0.055, 0.0).g * 0.62 + textureLod(detail, q * 0.15 + 0.3, 0.0).g * 0.26 + textureLod(detail, q * 0.42, 0.0).g * 0.12;
	float n2 = textureLod(detail, q * 0.055 - normalize(sun_dir.xz) * 0.012, 0.0).g * 0.62 + textureLod(detail, q * 0.15 + 0.3 - normalize(sun_dir.xz) * 0.02, 0.0).g * 0.38;
	float cloud = smoothstep(0.50, 0.66, n) * smoothstep(0.02, 0.16, h);
	vec3 puff = mix(mix(low, top, 0.35) * 0.92, vec3(1.0) * mix(vec3(1.0), sun, 0.35), clamp(0.55 + (n - n2) * 5.0, 0.0, 1.0));
	c = mix(c, puff, cloud * mix(0.86, 0.25, night));
	COLOR = c;
}
"""

## Dust in the light: specks that hang in the air round the camera.
const DUST := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
uniform vec3 tint : source_color = vec3(1.0, 0.92, 0.75);
uniform float strength = 0.5;
varying float on;
void vertex() {
	vec3 home = MODEL_MATRIX[3].xyz;
	vec3 size = vec3(46.0, 17.0, 46.0);
	vec3 p = home + vec3(sin(TIME * 0.21 + home.y) * 1.8, TIME * 0.22, cos(TIME * 0.17 + home.x) * 1.8);
	vec3 c = CAMERA_POSITION_WORLD;
	p = c + mod(p - c + size * 0.5, size) - size * 0.5;
	float far = distance(p, c);
	on = smoothstep(23.0, 14.0, far) * smoothstep(1.5, 4.0, far) * (0.45 + 0.55 * sin(TIME * 0.9 + home.x * 3.0 + home.z));
	float s = 0.035 + 0.05 * fract(home.x * 7.3);
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(p, 1.0) + vec4(VERTEX.xy * s, 0.0, 0.0));
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = tint * strength * max(on, 0.0) * smoothstep(1.0, 0.0, r);
}
"""

## What the light of the course gives every surface (set by the world before anything is built).
static var air := {}

static var _shaders := {}
static var _detail: Texture2D = null

static var THING2 := THING.replace("CULL;", "cull_disabled;")      # for what is built open, seen from both sides

## Weak chips and phones (quality 0 and 1): the same surface without the renderer's light, which costs three times as much
## per pixel there (UHD 600, 2026-12-31: 96 ms -> see docs/claude/mini-racers.md). Sun, sky and a glint are worked out here;
## what is lost is the live shadow, so floors carry a painted one and cars a soft spot.
static var lean := false:
	set(v):
		if v != lean:
			lean = v
			_shaders.clear()

const OWN_LIGHT := """
	vec3 lean_n = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec3 lean_v = (INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz;
	float lean_l = max(dot(lean_n, sun_dir), 0.0);
	float lean_g = max(dot(reflect(lean_v, lean_n), sun_dir), 0.0);
	ALBEDO = ALBEDO * (amb_c + sun_c * lean_l) + EMISSION + sun_c * SPECULAR * 0.7 * smoothstep(0.7, 0.1, ROUGHNESS) * pow(lean_g, 48.0);
}"""

static func _lean(code: String) -> String:
	code = code.replace("diffuse_burley, specular_schlick_ggx", "unshaded, shadows_disabled")
	var end := code.rfind("}")
	return code.substr(0, end) + OWN_LIGHT.substr(1) + "\n"

static func shader(code: String) -> Shader:
	if not _shaders.has(code):
		var s := Shader.new()
		# git checks this file out with Windows line ends: without the first step AIR is never put in and the shader fails
		s.code = code.replace("\r\n", "\n").replace("AIR\n", AIR + "\n").replace("CULL;", "cull_back;")
		if lean and code in [FLOOR, ROAD, WALL, THING, THING2]:
			s.code = _lean(s.code)
		_shaders[code] = s
	return _shaders[code]

static func detail() -> Texture2D:
	if _detail == null and ResourceLoader.exists(DETAIL):
		_detail = load(DETAIL)
	return _detail

static func material(code: String, params: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader(code)
	if code == THING and lean and float(params.get("sway", 0.0)) > 0.0:
		code = LEAF
		m.shader = shader(code)
	if code in [FLOOR, ROAD, WALL, THING, THING2, SKY, LEAF]:
		m.set_shader_parameter("detail", detail())
	if code in [FLOOR, ROAD, WALL, THING, THING2, LEAF]:
		for k in air:
			m.set_shader_parameter(k, air[k])
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m

## Which entry of ROOMS a course is driven in.
static func room_of(t: Dictionary) -> String:
	if str(t.on) == "table":
		return "table"
	if str(t.id) in ["greenhouse", "anthill"]:
		return str(t.id)
	return ["kitchen", "living", "play", "bath", "attic", "garden"][int(t.place)]

static func light_of(t: Dictionary, skull: bool) -> Dictionary:
	var l: Dictionary = (LIGHTS[str(t.light)] as Dictionary).duplicate()
	if skull:
		l.merge(SKULL, true)
	return l

## 1 while there is plenty of time left; over the last `span` seconds it sinks to 0, beating quicker and quicker.
static func fading(left: float, span: float) -> float:
	if left <= 0.0:
		return 0.0
	if left >= span:
		return 1.0
	var u := left / span
	var beat := 0.5 + 0.5 * cos((1.0 - u) * (1.0 - u) * TAU * 6.0)
	return lerpf(0.12, 1.0, u) * lerpf(0.45, 1.0, beat)
