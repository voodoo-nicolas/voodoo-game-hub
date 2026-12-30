extends RefCounted

## Amazonia's land, made in code (graphics pass 2026-12-29): the rainforest wall round the lagoon
## (canopy, bank, table mountains with waterfalls, a lost stepped temple, hazy ridges, mist), the
## crags the assassins stand on (turf, hanging vines), ferns, broad leaves, flowers, grass, boulders.
## aa_world.gd places them; the engine never sees any of it.
##
## Cheap on purpose (Android, and the owner's Intel UHD 600 PC): one small noise picture feeds every
## shader (was: value noise worked out per pixel), the forest is a handful of MultiMeshes lit per
## corner, the water is unshaded with its own sun, sky and treeline reflection.
## Colours written into meshes are linear (`_lin`), Godot reads corner colours as they are.

const CENTRE := Vector3(0, 0, 14)      # the middle of the lagoon
const TREELINE := 128                  # steps of the treeline picture (round the lagoon)

## Stands in for the line "#noise" in the shaders below.
const NOISE_FN := """
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
float tx(vec2 p) { return texture(noise_tex, p).r; }   // green / blue = the slope of the same picture
"""
const SKY := """
shader_type sky;
uniform vec3 top_color : source_color;
uniform vec3 horizon_color : source_color;
uniform vec3 ground_color : source_color;
uniform vec3 sun_color : source_color;
uniform float cloud_cover = 0.45;
uniform vec2 wind = vec2(0.012, 0.006);
uniform float stars = 0.0;
#noise
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 col = mix(horizon_color, top_color, pow(clamp(h, 0.0, 1.0), 0.55));
	col = mix(col, ground_color, smoothstep(0.0, -0.15, h));
	float s = max(dot(d, LIGHT0_DIRECTION), 0.0);
	col += sun_color * (pow(s, 6.0) * 0.14 + pow(s, 90.0) * 0.5);
	col += sun_color * smoothstep(0.9990, 0.9996, s) * 5.0;
	if (!AT_CUBEMAP_PASS && h > 0.0) {
		if (stars > 0.0) {
			vec2 g = d.xz / (h + 0.3) * 60.0;
			float pick = h21(floor(g));
			float dotted = smoothstep(0.22, 0.0, length(fract(g) - 0.5));
			col += vec3(0.85, 0.9, 1.0) * step(0.975, pick) * dotted * (0.7 + 0.5 * sin(TIME * 2.0 + pick * 900.0)) * stars * smoothstep(0.03, 0.25, h);
		}
		// Heaped clouds: the same picture read twice, the second time a step towards the sun,
		// so the side that faces it is bright and the belly is in shade.
		vec2 uv = d.xz / (h + 0.16) * 0.085 + wind * TIME * 0.12;
		vec2 to_sun = normalize(LIGHT0_DIRECTION.xz + vec2(0.001)) * 0.018;
		float a = tx(uv) * 0.68 + tx(uv * 3.1 + 0.37) * 0.32;
		float b = tx(uv + to_sun) * 0.68 + tx((uv + to_sun) * 3.1 + 0.37) * 0.32;
		float edge = 0.72 - cloud_cover * 0.42;
		float c = smoothstep(edge, edge + 0.15, a);
		float lit = clamp(0.62 + (a - b) * 5.5 - smoothstep(edge + 0.1, edge + 0.4, a) * 0.3, 0.0, 1.0);
		vec3 shade = mix(horizon_color, top_color, 0.35) * 0.8;
		vec3 cc = mix(shade, sun_color * 0.6 + horizon_color * 0.5, lit);
		cc += sun_color * pow(s, 10.0) * 0.35;
		col = mix(col, cc, c * smoothstep(0.02, 0.2, h) * 0.9);
	}
	COLOR = col;
}
"""

## Unshaded: body colour, a clear shallow round every rock, and a mirror of what is really there: the
## sky's gradient, the treeline all round (`treeline`: how high it stands per direction) and the first
## three crags (a flat ray against a circle). Sun glitter from the same mirrored ray.
const WATER := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform vec4 deep : source_color;
uniform vec4 shallow : source_color;
uniform vec4 sky_top : source_color;
uniform vec4 sky_low : source_color;
uniform vec4 trees : source_color;
uniform vec4 rock : source_color;
uniform vec4 sun_col : source_color;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform sampler2D wave_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D treeline : repeat_enable, filter_linear;
uniform vec4 foam_c[8];   // x, z, radius, 1 = used
uniform float foam_h[8];  // how high it stands
uniform float glow = 0.0;
uniform float glint = 0.3;
#noise
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz;
	vec3 to_eye = CAMERA_POSITION_WORLD - wp;
	float dist = length(to_eye);
	vec3 v = to_eye / dist;
	vec2 na = texture(wave_a, p * vec2(0.075, 0.12) + vec2(TIME * 0.011, TIME * 0.017)).rg - 0.5;
	vec2 nb = texture(wave_a, p.yx * vec2(0.41, 0.27) - vec2(TIME * 0.041, -TIME * 0.026)).rg - 0.5;
	vec2 slope = na * 0.4 + nb * 0.5;
	// The further away, the flatter: no grey noise at the horizon, a calm mirror instead.
	vec3 n = normalize(vec3(slope.x, 1.6 + dist * 0.035, slope.y));
	float near = 99.0;
	for (int i = 0; i < 8; i++) {
		if (foam_c[i].w > 0.5) { near = min(near, length(p - foam_c[i].xy) - foam_c[i].z); }
	}
	float ragged = tx(p * 0.21 + slope * 0.12) - 0.5;
	near += ragged * 0.9;
	float sh = 1.0 - smoothstep(-0.2, 4.6, near);
	vec3 body = mix(deep.rgb, shallow.rgb, sh * sh * 0.85 + 0.06 + ragged * 0.1);
	// Light dancing over the shallow bed.
	float net = 1.0 - abs(tx(p * 0.33 + slope * 0.25 + TIME * 0.012) - 0.5) * 9.0;
	body += shallow.rgb * max(net, 0.0) * sh * 0.4;
	vec3 r = reflect(-v, n);
	r.y = abs(r.y) + 0.004;
	vec3 mirror = mix(sky_low.rgb, sky_top.rgb, pow(r.y, 0.55));
	float az = atan(r.x, r.z) / 6.28318;
	float line = texture(treeline, vec2(az, 0.5)).r * 0.6 + (tx(vec2(az * 9.0, 0.3)) - 0.5) * 0.07;
	float wood = smoothstep(line + 0.09, line - 0.05, r.y);
	mirror = mix(mirror, trees.rgb * (0.75 + 1.2 * r.y), wood * 0.9);
	vec2 rd = normalize(r.xz + slope * 0.35);
	float climb = r.y / max(length(r.xz), 0.05);
	for (int i = 0; i < 3; i++) {
		if (foam_c[i].w < 0.5) { continue; }
		vec2 oc = p - foam_c[i].xy;
		float bq = dot(oc, rd);
		float cq = dot(oc, oc) - foam_c[i].z * foam_c[i].z;
		float disc = bq * bq - cq;
		if (disc > 0.0 && bq < 0.0 && cq > 0.0) {
			float t = -bq - sqrt(disc);
			float y = t * climb;
			mirror = mix(mirror, rock.rgb * (0.55 + 0.25 * y / max(foam_h[i], 0.5)), smoothstep(foam_h[i] + 0.5, foam_h[i] - 0.4, y) * 0.85 * smoothstep(0.0, foam_c[i].z * foam_c[i].z * 0.45, disc));
		}
	}
	float fres = 0.05 + 0.85 * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 4.0);
	mirror = max(mix(vec3(dot(mirror, vec3(0.3, 0.59, 0.11))), mirror, 1.45), vec3(0.0));   // teal under peach mixed to grey
	vec3 col = mix(body, mirror, fres);
	float s = max(dot(r, sun_dir), 0.0);
	col += sun_col.rgb * (pow(s, 420.0) * 1.8 + pow(s, 50.0) * 0.1);
	// The road of light under a low sun, broken into sparks by the ripples.
	vec2 chop = na * 0.9 + nb * 1.5;
	float road = max(dot(reflect(-v, normalize(vec3(chop.x, 1.6 + dist * 0.012, chop.y))), sun_dir), 0.0);
	col += sun_col.rgb * glint * (smoothstep(0.955, 0.995, road) * 0.9 + pow(road, 14.0) * 0.12);
	// Foam: a torn lip on the rock and one slow ripple leaving it.
	float lip = 1.0 - smoothstep(0.0, 0.26, near + ragged * 0.5);
	float ring = smoothstep(0.86, 1.0, sin((near - TIME * 0.22) * 4.2) * 0.5 + 0.5) * (1.0 - smoothstep(0.3, 2.4, near)) * smoothstep(-0.05, 0.2, ragged);
	float foam = clamp(lip * 0.8 + ring * 0.4, 0.0, 1.0);
	col = mix(col, mix(sky_low.rgb, vec3(1.0), 0.6), foam * 0.8);
	col += shallow.rgb * glow * (sh * sh * 0.9 + foam);
	ALBEDO = col;
}
"""

## Rock: worn beds, cracks, moss where it lies flat, dark and wet at the water. `turf_y`: from here up
## the grass of a crag hangs over its edge. `joints`: cut blocks (the temple, the idol's plinth).
const ROCK := """
shader_type spatial;
uniform vec4 base : source_color;
uniform vec4 moss : source_color = vec4(0.33, 0.48, 0.2, 1.0);
uniform float moss_amt = 1.0;
uniform float turf_y = 999.0;
uniform float size = 1.0;     // 1 = crags near by, bigger = coarser beds for far cliffs
uniform float joints = 0.0;   // height of a course of stones in metres (0 = natural rock)
uniform float glow = 0.0;
uniform vec4 glow_col : source_color = vec4(1.0, 0.17, 0.84, 1.0);
#noise
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
void fragment() {
	vec3 b = abs(wn); b *= b; b /= (b.x + b.y + b.z);
	vec3 q = wp / size;
	float n = tx(q.zy * 0.13) * b.x + tx(q.xz * 0.13) * b.y + tx(q.xy * 0.13) * b.z;
	vec3 fx = texture(noise_tex, q.zy * 0.62).rgb;
	vec3 fy = texture(noise_tex, q.xz * 0.62).rgb;
	vec3 fz = texture(noise_tex, q.xy * 0.62).rgb;
	float fine = fx.r * b.x + fy.r * b.y + fz.r * b.z;
	float bed = sin(q.y * 3.4 + n * 9.0) * 0.5 + 0.5;
	float crack = smoothstep(0.035, 0.0, abs(n - 0.47)) * (1.0 - b.y);
	vec3 col = base.rgb * (0.5 + 0.95 * fine) * (0.82 + 0.26 * bed);
	col = mix(col, col * vec3(1.12, 0.96, 0.78), smoothstep(0.5, 0.7, n));   // rusty beds
	col *= 1.0 - 0.6 * crack;
	if (joints > 0.0) {
		float row = wp.y / joints;
		float along = (abs(wn.x) > abs(wn.z) ? wp.z : wp.x) / (joints * 1.7) + 0.5 * mod(floor(row), 2.0);
		float gap = max(smoothstep(0.07, 0.0, abs(fract(row) - 0.5) * -1.0 + 0.5), smoothstep(0.045, 0.0, 0.5 - abs(fract(along) - 0.5)));
		col *= 1.0 - 0.4 * gap * (1.0 - b.y);
	}
	// Moss on what lies flat, and running down from it in streaks.
	float drip = tx(vec2((q.x + q.z) * 0.33, q.y * 0.05));
	float top = smoothstep(0.45, 0.8, wn.y + (n - 0.5) * 0.9) + smoothstep(0.56, 0.7, drip) * 0.55 * smoothstep(-0.2, 0.3, wn.y + 0.2);
	col = mix(col, moss.rgb * (0.45 + 1.0 * fine), clamp(top * moss_amt, 0.0, 0.92));
	float hang = turf_y - (tx(vec2(atan(wn.x, wn.z) * 1.9, 0.2)) - 0.32) * 1.5;
	float turf = smoothstep(hang - 0.05, hang + 0.03, wp.y);
	col = mix(col, moss.rgb * (0.4 + 1.1 * fine), turf);
	float wet = 1.0 - smoothstep(0.05, 0.75, wp.y + (n - 0.5) * 0.7);
	col *= 1.0 - 0.55 * wet;
	vec3 nw = wn + (vec3(0.0, fx.b - 0.5, fx.g - 0.5) * b.x + vec3(fy.g - 0.5, 0.0, fy.b - 0.5) * b.y + vec3(fz.g - 0.5, fz.b - 0.5, 0.0) * b.z) * 2.2;
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = mix(0.9, 0.3, wet);
	SPECULAR = 0.35;
	EMISSION = glow_col.rgb * glow * (crack * 2.2 + 0.05 + smoothstep(0.8, 0.0, wp.y) * 0.25);
}
"""

## The ground she stands on. Corner colour: r = trodden earth, g = how close to the edge.
const GROUND := """
shader_type spatial;
uniform vec4 base : source_color;
uniform vec4 earth : source_color = vec4(0.36, 0.25, 0.15, 1.0);
uniform float glow = 0.0;
uniform vec4 feet = vec4(9999.0);   // x, z of the two fighters: the ground is in their shade there
#noise
varying vec3 wp;
varying vec2 mask;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; mask = COLOR.rg; }
void fragment() {
	float big = tx(wp.xz * 0.13);
	vec3 ms = texture(noise_tex, wp.xz * 0.55).rgb;
	float mid = ms.r;
	float fine = tx(wp.xz * 2.3);
	vec3 g = base.rgb * (0.38 + 0.75 * mid) * (0.75 + 0.5 * fine);
	g = mix(g, g * vec3(1.35, 1.1, 0.55), smoothstep(0.52, 0.68, big));      // sun-dried patches
	vec3 e = earth.rgb * (0.5 + 0.75 * fine);
	e = mix(e, vec3(0.3, 0.18, 0.07) * (0.6 + fine), smoothstep(0.55, 0.72, tx(wp.xz * 1.7 + 0.4)) * 0.55);   // fallen leaves
	float bare = smoothstep(0.38, 0.62, mask.r + (mid - 0.5) * 0.9);
	vec3 col = mix(g, e, bare);
	col *= 1.0 - 0.3 * mask.g;
	float under = min(length(wp.xz - feet.xy), length(wp.xz - feet.zw));
	col *= 0.42 + 0.58 * smoothstep(0.08, 0.72, under);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(ms.g - 0.5, 0.0, ms.b - 0.5, 0.0)).xyz * 1.1);
	ALBEDO = col;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	EMISSION = base.rgb * glow * (0.3 + mid);
}
"""

const GRASS := """
shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
uniform float glow = 0.0;
uniform vec4 glow_col : source_color = vec4(0.16, 0.9, 1.0, 1.0);
varying float tip;
void vertex() {
	tip = UV.y;
	float gust = sin(TIME * 0.9 + VERTEX.x * 0.5 + VERTEX.z * 0.8) * 0.5 + 0.5;
	float sway = sin(TIME * 2.3 + VERTEX.x * 1.7 + VERTEX.z * 1.3) * 0.035 + gust * 0.045;
	VERTEX.x += sway * tip * tip;
	VERTEX.z += sway * 0.5 * tip * tip;
}
void fragment() {
	ALBEDO = COLOR.rgb * mix(0.42, 1.25, tip);
	ROUGHNESS = 0.75;
	SPECULAR = 0.25;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);   // lit like the ground: no dark backs
	BACKLIGHT = COLOR.rgb * 0.7 * tip;
	EMISSION = glow_col.rgb * glow * tip * tip;
}
"""

## Leaves, vines, flowers, palms. Our own meshes carry their colour in the corners (alpha = how much
## that corner sways, `own` 1); library models take `tint` and sway by height. `rings`: palm trunks.
const PLANT := """
shader_type spatial;
render_mode cull_disabled, world_vertex_coords, diffuse_lambert_wrap;
uniform vec4 tint : source_color = vec4(1.0);
uniform float own = 0.0;
uniform float rings = 0.0;
uniform float waxy = 0.55;
uniform float glow = 0.0;
uniform vec4 glow_col : source_color = vec4(0.16, 0.9, 1.0, 1.0);
#noise
varying vec3 wp;
varying float free;
varying float up;
void vertex() {
	float h = max(VERTEX.y - MODEL_MATRIX[3].y, 0.0);
	free = own > 1.5 ? 0.0 : (own > 0.5 ? COLOR.a : clamp(h * 0.09, 0.0, 1.0));   // own 2 = stiff
	vec2 at = MODEL_MATRIX[3].xz;
	float slow = sin(TIME * 0.8 + at.x * 0.7 + at.y) * 0.1;
	float flutter = sin(TIME * 2.6 + VERTEX.x * 2.1 + VERTEX.z * 1.7) * 0.05;
	VERTEX.xz += vec2(slow + flutter, (slow - flutter) * 0.6) * free * (1.0 - step(0.5, rings) * 0.6);
	VERTEX.y += flutter * 0.6 * free * (1.0 - step(0.5, rings));
	wp = VERTEX;
	up = NORMAL.y;
}
void fragment() {
	vec3 c = tint.rgb * COLOR.rgb;
	float n = tx(wp.xz * 0.4 + wp.y * 0.23);
	if (rings > 0.5) {
		c *= 0.6 + 0.35 * smoothstep(0.1, 0.5, abs(fract(wp.y * 5.5 + n * 0.6) - 0.5)) + 0.35 * n;
	} else {
		c *= 0.62 + 0.7 * n;
		c = mix(c, c * vec3(1.35, 1.2, 0.6), smoothstep(0.55, 0.75, n) * 0.5);   // yellowing leaves
	}
	ALBEDO = c;
	ROUGHNESS = rings > 0.5 ? 0.9 : waxy;
	SPECULAR = 0.35;
	if (rings < 0.5) { BACKLIGHT = c * vec3(0.9, 1.0, 0.35) * 0.8; }
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	EMISSION = glow_col.rgb * glow * (0.12 + 0.75 * rim);
}
"""

## The forest wall: crowns of leaf cards, lit per corner, no real lights. UV.x > 1.5 = trunk.
const CANOPY := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform sampler2D leaf_tex : filter_linear_mipmap, repeat_disable;
uniform vec4 sun_col : source_color;
uniform vec4 sky_col : source_color;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec4 wood : source_color = vec4(0.45, 0.38, 0.3, 1.0);
uniform float glow = 0.0;
varying vec3 lit;
varying float far_mip;
void vertex() {
	vec3 n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float d = max(dot(n, sun_dir) * 0.65 + 0.35, 0.0);
	float open = clamp(n.y * 0.5 + 0.5, 0.0, 1.0);
	lit = sun_col.rgb * d * (0.35 + 0.65 * open) + sky_col.rgb * (0.12 + 0.4 * open);
	lit *= mix(0.16, 1.05, COLOR.a);
	// Looking towards a low sun the leaves light up from behind.
	vec3 look = normalize((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD);
	lit += sun_col.rgb * pow(max(dot(look, sun_dir), 0.0), 5.0) * 0.55 * COLOR.a;
	lit += vec3(0.05, 0.6, 0.75) * glow * pow(open, 3.0);
	VERTEX.x += sin(TIME * 0.9 + MODEL_MATRIX[3].x) * 0.012 * max(VERTEX.y, 0.0);
}
void fragment() {
	if (UV.x > 1.5) {
		ALBEDO = wood.rgb * lit * 0.8;
	} else {
		vec4 t = texture(leaf_tex, UV);
		if (t.a < 0.42) { discard; }
		ALBEDO = COLOR.rgb * lit * (0.35 + 1.15 * t.r);
	}
}
"""

## The foot of the forest: wet mud, then leaf litter and shade.
const BANK := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec4 mud : source_color;
uniform vec4 floor_col : source_color;
uniform vec4 light : source_color;
#noise
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float n = tx(wp.xz * 0.07);
	float f = tx(wp.xz * 0.31);
	vec3 c = mix(mud.rgb, floor_col.rgb, smoothstep(0.7, 1.5, wp.y + (n - 0.5) * 1.6));
	c *= (0.55 + 0.9 * f) * mix(0.45, 1.0, smoothstep(0.0, 0.5, wp.y));
	ALBEDO = c * light.rgb;
}
"""

const RIDGE := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 high : source_color;
uniform vec4 low : source_color;
#noise
void fragment() {
	float n = tx(vec2(UV.x * 7.0, UV.y * 0.35));
	ALBEDO = mix(low.rgb, high.rgb * (0.82 + 0.36 * n), smoothstep(0.0, 1.0, UV.y));
}
"""

const FALLS := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_mix;
uniform vec4 water : source_color = vec4(0.93, 0.97, 1.0, 1.0);
#noise
void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float veil = tx(vec2(UV.x * 0.55, UV.y * 0.5 - TIME * 0.11)) * 0.6 + tx(vec2(UV.x * 1.3 + 0.3, UV.y * 0.9 - TIME * 0.19)) * 0.4;
	float edge = 1.0 - smoothstep(0.55, 1.0, abs(x) + (veil - 0.5) * 0.7);
	ALBEDO = water.rgb * (0.68 + 0.6 * veil);
	ALPHA = edge * (0.62 + 0.5 * veil) * smoothstep(1.0, 0.86, UV.y) * water.a;
}
"""

const MIST := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
uniform vec4 tone : source_color;
uniform float amount = 0.4;
#noise
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float shape = (1.0 - q.x * q.x) * (1.0 - q.y * q.y);
	float n = tx(vec2(UV.x * 0.5 + TIME * 0.004, UV.y * 0.16)) ;
	ALBEDO = tone.rgb;
	ALPHA = amount * shape * shape * smoothstep(0.3, 0.7, n);
}
"""

## Shafts of light over the trees under a low sun: they fan out from the real sun wherever you stand.
const RAYS := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled, blend_add;
uniform vec4 tone : source_color;
uniform vec3 sun_dir;
uniform float amount = 0.4;
#noise
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 d = normalize(wp - CAMERA_POSITION_WORLD);
	vec3 u = normalize(cross(sun_dir, vec3(0.0, 1.0, 0.0)));
	vec3 w = cross(u, sun_dir);
	float a = atan(dot(d, u), -dot(d, w));      // 0 = straight down from the sun
	float off = acos(clamp(dot(d, sun_dir), -1.0, 1.0));
	float beam = tx(vec2(a * 0.42 + TIME * 0.0035, 0.21)) * 0.55 + tx(vec2(a * 1.15 - TIME * 0.005, 0.67)) * 0.45;
	beam = smoothstep(0.46, 0.7, beam);
	float edge = smoothstep(0.0, 0.18, UV.x) * smoothstep(1.0, 0.82, UV.x) * smoothstep(0.0, 0.3, UV.y) * smoothstep(1.0, 0.7, UV.y);
	ALBEDO = tone.rgb;
	ALPHA = clamp((beam * 0.9 + 0.12) * exp(-off * 1.9) * amount * edge, 0.0, 1.0);
}
"""

## The war banner and its feathers: cloth hung from a cross-bar.
const BANNER := """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 cloth : source_color = vec4(0.72, 0.13, 0.1, 1.0);
uniform vec4 mark : source_color = vec4(0.95, 0.75, 0.3, 1.0);
uniform float glow = 0.0;
void vertex() {
	float d = UV.y;
	VERTEX.z += (sin(TIME * 1.7 + d * 3.0) * 0.07 + sin(TIME * 3.1 + UV.x * 4.0 + d * 5.0) * 0.02) * d;
	VERTEX.x += sin(TIME * 1.1 + d * 2.0) * 0.03 * d;
}
void fragment() {
	vec2 u = UV;
	float torn = 0.93 + 0.05 * sin(u.x * 23.0) + 0.03 * sin(u.x * 51.0);
	if (u.y > torn) { discard; }
	float zig = abs(fract(u.x * 4.0) - 0.5) * 0.09;
	float m = 0.0;
	for (int k = 0; k < 2; k++) {
		float at = k == 0 ? 0.12 : 0.76;
		m = max(m, step(abs(u.y - at - zig), 0.016));
		m = max(m, step(abs(u.y - at + 0.045), 0.008));
	}
	vec2 s = (u - vec2(0.5, 0.45)) * vec2(1.0, 1.9);   // a sun
	float r = length(s);
	m = max(m, step(r, 0.13));
	m = max(m, step(abs(r - 0.24), 0.07) * step(0.55, abs(sin(atan(s.y, s.x) * 5.0))));
	m = max(m, step(0.46, abs(u.x - 0.5)));
	ALBEDO = mix(cloth.rgb, mark.rgb, m) * (0.85 + 0.15 * sin(u.x * 9.0 + u.y * 4.0));
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
	BACKLIGHT = cloth.rgb * 0.5;
	EMISSION = mark.rgb * m * glow;
}
"""

var noise_tex: ImageTexture
var leaf_tex: ImageTexture
var noise := FastNoiseLite.new()
var shaders: Dictionary = {}
var boulders: Array = []
var crown: Array = []             # canopy meshes: 0 full tree, 1 tall kapok, 2 bush
var soft: Dictionary = {}         # cached dressed library meshes, by path
var mats: Dictionary = {}         # materials of the present mood
var mood: Dictionary = {}
var skull := false
var gap_at := PI                  # where the hills open (the low sun, or behind the near island)

# ---------- small tools ----------

func _init() -> void:
	noise.seed = 77
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	noise.frequency = 1.0
	# One seamless picture of cloudy noise for every shader (made here, no thread: the web build has none).
	var fn := FastNoiseLite.new()
	fn.seed = 5
	fn.frequency = 0.022
	fn.fractal_octaves = 5
	fn.fractal_gain = 0.55
	var img := fn.get_seamless_image(256, 256, false, false, 0.12, true)
	img.convert(Image.FORMAT_L8)
	# Red = the noise, green / blue = its slope, so rock and soil get their relief from the same reading.
	var h := img.get_data()
	var rgb := PackedByteArray()
	rgb.resize(256 * 256 * 3)
	for y in 256:
		for x in 256:
			var at := y * 256 + x
			rgb[at * 3] = h[at]
			rgb[at * 3 + 1] = clampi(128 + (h[y * 256 + ((x - 1) & 255)] - h[y * 256 + ((x + 1) & 255)]) * 5, 0, 255)
			rgb[at * 3 + 2] = clampi(128 + (h[((y - 1) & 255) * 256 + x] - h[((y + 1) & 255) * 256 + x]) * 5, 0, 255)
	img = Image.create_from_data(256, 256, false, Image.FORMAT_RGB8, rgb)
	img.generate_mipmaps()
	noise_tex = ImageTexture.create_from_image(img)
	leaf_tex = _paint_leaves()

static var _web := RenderingServer.get_current_rendering_method() == "gl_compatibility"
static func _lin(c: Color, a: float = 1.0) -> Color:
	var l := c if _web else c.srgb_to_linear()   # the web renderer takes corner colours as they look
	l.a = a
	return l

func shader(code: String) -> Shader:
	if not shaders.has(code):
		var s := Shader.new()
		s.code = code.replace("#noise", NOISE_FN)
		shaders[code] = s
	return shaders[code]

func mat(code: String, params: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader(code)
	if "#noise" in code:
		m.set_shader_parameter("noise_tex", noise_tex)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m

func set_mood(m: Dictionary, p_skull: bool) -> void:
	mood = m
	skull = p_skull
	mats.clear()
	# The hills open where the sun stands low; at noon (and by night) behind the near island.
	gap_at = PI
	if float(m.sun[0]) < 20.0:
		var az := deg_to_rad(m.sun[1])
		gap_at = atan2(sin(az), -cos(az))

func to_sun() -> Vector3:
	var el := deg_to_rad(mood.sun[0])
	var az := deg_to_rad(mood.sun[1])
	return Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))

## A sprig: about seventy leaves painted from the back to the front. Red = light, alpha = leaf.
func _paint_leaves() -> ImageTexture:
	var n := 96
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.35, 0.35, 0.35, 0.0))
	var r := RandomNumberGenerator.new()
	r.seed = 3
	for k in 74:
		var u := k / 73.0
		var a := r.randf() * TAU
		var d := sqrt(r.randf()) * (0.41 - 0.1 * u) * n
		var c := Vector2(n / 2.0 + cos(a) * d, n / 2.0 + sin(a) * d)
		var dir := Vector2.from_angle(a + r.randf_range(-0.9, 0.9))
		var side := dir.orthogonal()
		var ln := r.randf_range(6.0, 9.5)
		var wd := ln * r.randf_range(0.32, 0.44)
		var tone := lerpf(0.22, 0.8, u) * r.randf_range(0.8, 1.2)
		var box := int(ceil(ln))
		for y in range(maxi(0, int(c.y) - box), mini(n, int(c.y) + box + 1)):
			for x in range(maxi(0, int(c.x) - box), mini(n, int(c.x) + box + 1)):
				var q := Vector2(x, y) - c
				var along := q.dot(dir) / ln
				var across := q.dot(side) / wd
				if absf(along) < 1.0 and absf(across) < 1.0 - along * along:
					var t := clampf(tone * (1.0 + 0.25 * signf(across)) * (0.55 if absf(across) < 0.12 else 1.0), 0.0, 1.0)
					img.set_pixel(x, y, Color(t, t, t, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# ---------- mesh writing ----------

## Plain lists that become one mesh: far quicker than SurfaceTool, one draw call per material.
class Geo:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()

	func tri(a: Vector3, b: Vector3, d: Vector3, ca: Color, cb: Color, cd: Color, nm: Vector3) -> void:
		v.append(a); v.append(b); v.append(d)
		n.append(nm); n.append(nm); n.append(nm)
		c.append(ca); c.append(cb); c.append(cd)

	func corner(p: Vector3, nm: Vector3, col: Color, t: Vector2) -> void:
		v.append(p); n.append(nm); c.append(col); uv.append(t)

	func mesh(m: Material = null) -> ArrayMesh:
		var am := ArrayMesh.new()
		into(am, m)
		return am

	func into(am: ArrayMesh, m: Material) -> void:
		if v.is_empty():
			return
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		if c.size() == v.size():
			a[Mesh.ARRAY_COLOR] = c
		if uv.size() == v.size():
			a[Mesh.ARRAY_TEX_UV] = uv
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		if m:
			am.surface_set_material(am.get_surface_count() - 1, m)

func node(m: Mesh, parent: Node3D, shadows: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

## A boulder: a ball cut by a dozen planes, roughened; flat faces, as broken rock has. Eight shapes.
func boulder(k: int) -> ArrayMesh:
	while boulders.size() <= k:
		var r := RandomNumberGenerator.new()
		r.seed = 91 + boulders.size() * 7
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		sm.radial_segments = 18
		sm.rings = 11
		var arrays := sm.get_mesh_arrays()
		var pts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var cuts: Array = []
		for j in 13:
			var d := Vector3(r.randfn(), r.randfn() * 0.8, r.randfn()).normalized()
			cuts.append([d, r.randf_range(0.62, 0.9)])
		var off := r.randf() * 50.0
		for i in pts.size():
			var p := pts[i]
			for cut in cuts:
				var over: float = p.dot(cut[0]) - float(cut[1])
				if over > 0.0:
					p -= (cut[0] as Vector3) * over
			p *= 1.0 + noise.get_noise_3d(p.x * 1.7 + off, p.y * 1.7, p.z * 1.7) * 0.07
			pts[i] = p
		var g := Geo.new()
		for i in range(0, idx.size(), 3):
			var a := pts[idx[i]]
			var b := pts[idx[i + 1]]
			var c := pts[idx[i + 2]]
			var nm := (c - a).cross(b - a)
			if nm.length_squared() < 1e-9:
				continue
			nm = nm.normalized()
			for p in [a, b, c]:
				g.v.append(p)
				g.n.append(nm)
		boulders.append(g.mesh())
	return boulders[k]

func rock_mat(tint: float = 0.0, moss: float = 1.0, size: float = 1.0, turf_y: float = 999.0, joints: float = 0.0) -> ShaderMaterial:
	var key := "rock" + str([tint, moss, size, turf_y, joints])
	if not mats.has(key):
		var base: Color = (mood.rock as Color).darkened(tint) if tint >= 0.0 else (mood.rock as Color).lightened(-tint)
		mats[key] = mat(ROCK, {"base": base, "moss": mood.moss, "moss_amt": moss, "size": size, "turf_y": turf_y,
			"joints": joints, "glow": 0.35 if skull else 0.0})
	return mats[key]

## How far a crag's wall stands out at this height (0 top .. 1 foot) and direction: shelves and
## buttresses, nothing at the very top so the edge is where the engine says it is.
func _wall(v: float, a: float, y: float, r: float, off: float, rough: float) -> float:
	var dx := cos(a) * r
	var dz := sin(a) * r
	var k := minf(1.0, v * 5.0)
	var big := noise.get_noise_3d(dx * 0.32 + off, y * 0.18, dz * 0.32)
	var small := noise.get_noise_3d(dx * 1.05 + off, y * 0.85, dz * 1.05)
	var shelf := fposmod(y * 0.8 + big * 0.9, 1.0)
	return (big * 0.2 + small * 0.09 + (0.5 - shelf) * 0.1) * k * rough

## The wall of a crag from `top` down to `foot`, one smooth-shaded skin; its material reads the height.
## `dome`: how far the top draws in (0 = flat-topped, as wide as `r`).
func crag(r: float, top: float, foot: float, flare: float, seed_: int, segs: int, rings: int, rough: float = 1.0, dome: float = 0.0) -> ArrayMesh:
	var off := float(seed_ % 997) * 0.37
	var grid: Array = []
	for i in rings + 1:
		var v := float(i) / rings
		var y := lerpf(top, foot, v)
		var row := PackedVector3Array()
		for j in segs + 1:
			var a := TAU * (j % segs) / segs
			var rad := r * (1.0 + flare * pow(v, 1.25) + _wall(v, a, y, r, off, rough))
			if i == 1:
				rad = r * 0.955 + r * _wall(v, a, y, r, off, rough) * 0.5   # the turf overhangs a little
			rad *= 1.0 - dome * (1.0 - sqrt(minf(v * 1.35, 1.0)))
			row.append(Vector3(cos(a) * rad, y, sin(a) * rad))
		grid.append(row)
	return _skin(grid)

## A grid of points (rows from top to bottom) as an indexed skin with soft normals.
func _skin(grid: Array) -> ArrayMesh:
	var rows := grid.size()
	var cols: int = (grid[0] as PackedVector3Array).size()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in rows:
		var row: PackedVector3Array = grid[i]
		var above: PackedVector3Array = grid[maxi(0, i - 1)]
		var below: PackedVector3Array = grid[mini(rows - 1, i + 1)]
		for j in cols:
			verts.append(row[j])
			# The skin is closed: the last column is the first again.
			var left := row[j - 1] if j > 0 else row[cols - 2]
			var right := row[j + 1] if j < cols - 1 else row[1]
			norms.append((above[j] - below[j]).cross(right - left).normalized())
	for i in rows - 1:
		for j in cols - 1:
			var a := i * cols + j
			idx.append_array(PackedInt32Array([a, a + cols, a + 1, a + 1, a + cols, a + cols + 1]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am

# ---------- the ground of a crag ----------

## 0 = grass, 1 = trodden earth (where she stands, and a few bare spots).
func bare(x: float, z: float, off: float) -> float:
	var d := sqrt(x * x + z * z)
	var trod := 1.0 - smoothstep(0.35, 1.25, d + noise.get_noise_2d(x * 0.9 + off, z * 0.9) * 0.5)
	var spot := smoothstep(0.3, 0.6, noise.get_noise_2d(x * 0.55 + off, z * 0.55 + 9.0))
	return clampf(maxf(trod * 0.85, spot * 0.8), 0.0, 1.0)

## The flat top (the engine's `top` and `r`), slightly rolling, with the masks for GROUND in its corners.
func cap(r: float, off: float) -> ArrayMesh:
	var st := PackedVector3Array()
	var nm := PackedVector3Array()
	var cl := PackedColorArray()
	var idx := PackedInt32Array()
	var rings := 9
	var segs := 40
	for i in rings + 1:
		var u := float(i) / rings
		var d := r * 1.005 * u
		for j in segs + 1:
			var a := TAU * (j % segs) / segs
			var x := cos(a) * d
			var z := sin(a) * d
			st.append(Vector3(x, 0.02 - 0.05 * pow(u, 6.0), z))
			nm.append(Vector3(cos(a) * 0.35 * pow(u, 8.0), 1.0, sin(a) * 0.35 * pow(u, 8.0)).normalized())
			cl.append(Color(bare(x, z, off), smoothstep(0.75, 1.0, u), 0.0))
	for i in rings:
		for j in segs:
			var a := i * (segs + 1) + j
			var b := a + segs + 1
			idx.append_array(PackedInt32Array([a, b, a + 1, a + 1, b, b + 1]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = st
	arr[Mesh.ARRAY_NORMAL] = nm
	arr[Mesh.ARRAY_COLOR] = cl
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var key := "ground"
	if not mats.has(key):
		mats[key] = mat(GROUND, {"base": mood.grass, "glow": 0.12 if skull else 0.0})
	am.surface_set_material(0, mats[key])
	return am

## The soft shade under the two fighters.
func stand(at: Array) -> void:
	if mats.has("ground"):
		mats.ground.set_shader_parameter("feet", Vector4(at[0].x, at[0].z, at[1].x, at[1].z))

## Tufts of bent blades: none on the trodden earth, long ones at the edge.
func grass(r: float, off: float, tufts: int, rng: RandomNumberGenerator) -> ArrayMesh:
	var g := Geo.new()
	var green := _lin(mood.grass)
	var dry := _lin((mood.grass as Color).lerp(Color("b8a04a"), 0.55))
	var dark := _lin((mood.grass as Color).darkened(0.3))
	for k in tufts:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * r * 0.99
		var x := cos(a) * d
		var z := sin(a) * d
		var b := bare(x, z, off)
		if rng.randf() < b * 1.25:
			continue
		var u := d / r
		var col := green.lerp(dry, clampf(noise.get_noise_2d(x * 0.8 + off, z * 0.8 + 30.0) * 1.4 + 0.15, 0.0, 0.8))
		col = col.lerp(dark, rng.randf() * 0.6)
		var tall := rng.randf_range(0.08, 0.17) * (1.0 + 0.9 * smoothstep(0.8, 1.0, u)) * (1.0 - 0.5 * b)
		for q in 5:
			var way := rng.randf() * TAU
			var out := Vector3(cos(way), 0, sin(way))
			var side := Vector3(-out.z, 0, out.x) * rng.randf_range(0.007, 0.013)
			var p := Vector3(x, 0.0, z) + out * rng.randf() * 0.05
			var h := tall * rng.randf_range(0.65, 1.25)
			var bend := rng.randf_range(0.15, 0.7) * h
			var mid := p + out * bend * 0.3 + Vector3(0, h * 0.6, 0)
			var end := p + out * bend + Vector3(0, h, 0)
			var up := Vector3.UP
			g.corner(p - side, up, col, Vector2(0, 0))
			g.corner(p + side, up, col, Vector2(1, 0))
			g.corner(mid + side * 0.75, up, col, Vector2(1, 0.6))
			g.corner(p - side, up, col, Vector2(0, 0))
			g.corner(mid + side * 0.75, up, col, Vector2(1, 0.6))
			g.corner(mid - side * 0.75, up, col, Vector2(0, 0.6))
			g.corner(mid - side * 0.75, up, col, Vector2(0, 0.6))
			g.corner(mid + side * 0.75, up, col, Vector2(1, 0.6))
			g.corner(end, up, col, Vector2(0.5, 1))
	# The turf's edge: long blades that fall over it, so the crag has no drawn line round its top.
	for k in tufts / 2:
		var a := rng.randf() * TAU
		var out := Vector3(cos(a), 0, sin(a)).rotated(Vector3.UP, rng.randf_range(-0.5, 0.5))
		var side := Vector3(-out.z, 0, out.x)
		var root := Vector3(cos(a), 0, sin(a)) * r
		var col := green.lerp(dry if rng.randf() < 0.3 else dark, rng.randf() * 0.6)
		for q in 4:
			var p := root * rng.randf_range(0.93, 1.0) + side * rng.randf_range(-0.09, 0.09)
			var w := side * rng.randf_range(0.006, 0.012)
			var ln := rng.randf_range(0.07, 0.24)
			var mid := p + out * ln * 0.5 + side * rng.randf_range(-0.04, 0.04) + Vector3(0, ln * 0.35, 0)
			var end := mid + out * ln * 0.45 + Vector3(0, -ln * rng.randf_range(0.5, 1.3), 0)
			var up := Vector3.UP
			for e in [[p - w, 0.1], [p + w, 0.1], [mid + w, 0.7], [p - w, 0.1], [mid + w, 0.7], [mid - w, 0.7], [mid - w, 0.7], [mid + w, 0.7], [end, 0.95]]:
				g.corner(e[0], up, col, Vector2(0.5, e[1]))
	return g.mesh(mat(GRASS, {"glow": 0.22 if skull else 0.0}))

# ---------- plants (all written into one mesh per place) ----------

## One leaf, bent along its length and folded at the rib. rise / droop in radians.
func leaf(g: Geo, p: Vector3, way: float, ln: float, wd: float, rise: float, droop: float, a: Color, b: Color, segs: int = 5, blunt: float = 0.7, fold: float = 0.35, sway0: float = 0.0) -> void:
	var out := Vector3(cos(way), 0, sin(way))
	var side := Vector3(-out.z, 0, out.x)
	var at := p
	var last := [p, p, p]
	var rib := a.lerp(Color(1, 1, 0.8), 0.14)
	var last_c := a
	for k in segs + 1:
		var t := float(k) / segs
		var th := rise - droop * t
		var fw := out * cos(th) + Vector3.UP * sin(th)
		if k > 0:
			at += fw * ln / segs
		var w := wd * pow(maxf(sin(PI * pow(clampf(t, 0.0, 1.0), blunt)), 0.0), 0.75)
		if k == 0:
			w = wd * 0.06
		var up := side.cross(fw).normalized() * -1.0
		var l := at - side * w + up * w * fold
		var r := at + side * w + up * w * fold
		var c := a.lerp(b, t)
		c.a = sway0 + (1.0 - sway0) * t * 0.6
		var mid := rib.lerp(b, t * 0.6)
		mid.a = c.a
		if k > 0:
			var nl := (up + side * fold * -1.0).normalized()
			var nr := (up + side * fold).normalized()
			var lm := rib.lerp(b, (t - 1.0 / segs) * 0.6)
			lm.a = last_c.a
			g.tri(last[1], last[0], l, lm, last_c, c, nr)
			g.tri(last[1], l, at, lm, c, mid, nr)
			g.tri(last[1], at, r, lm, mid, c, nl)
			g.tri(last[1], r, last[2], lm, c, last_c, nl)
		last = [l, at, r]
		last_c = c

## A feathered frond: pairs of leaflets along a bent stalk.
func frond(g: Geo, p: Vector3, way: float, ln: float, rise: float, droop: float, a: Color, b: Color, pairs: int = 9) -> void:
	var out := Vector3(cos(way), 0, sin(way))
	var side := Vector3(-out.z, 0, out.x)
	var at := p
	for k in pairs:
		var t := float(k + 1) / pairs
		var th := rise - droop * t
		var fw := out * cos(th) + Vector3.UP * sin(th)
		var nxt := at + fw * ln / pairs
		var up := side.cross(fw).normalized() * -1.0
		var w := ln * 0.24 * sin(PI * pow(t, 0.62)) + ln * 0.015
		var c := a.lerp(b, t)
		c.a = t * 0.7
		var tip := b.lerp(Color(0.6, 0.75, 0.2), 0.15)
		tip.a = c.a
		for s in [-1.0, 1.0]:
			g.tri(at, nxt, at + (nxt - at) * 0.9 + side * w * s + fw * w * 0.45 - up * w * 0.25, c, c, tip, (up + side * s * 0.25).normalized())
		at = nxt

func fern(g: Geo, p: Vector3, size: float, rng: RandomNumberGenerator, a: Color, b: Color) -> void:
	var n := 9 + rng.randi() % 4
	for k in n:
		var way := TAU * k / n + rng.randf_range(-0.25, 0.25)
		frond(g, p, way, size * rng.randf_range(0.75, 1.1), rng.randf_range(0.95, 1.35), rng.randf_range(1.3, 1.9), a, b)

## Big paddle leaves on short stalks (banana, elephant ear).
func broad(g: Geo, p: Vector3, size: float, rng: RandomNumberGenerator, a: Color, b: Color, n: int = 7) -> void:
	for k in n:
		var way := TAU * k / n + rng.randf_range(-0.35, 0.35)
		var up := rng.randf_range(0.7, 1.4)
		leaf(g, p, way, size * rng.randf_range(0.8, 1.15), size * rng.randf_range(0.15, 0.21), up, rng.randf_range(0.9, 1.7), a, b, 6, 0.8, 0.3)

## A flower head: five petals and a yellow heart.
func bloom(g: Geo, p: Vector3, size: float, way: float, col: Color) -> void:
	var deep := col.darkened(0.45)
	for k in 5:
		leaf(g, p, way + TAU * k / 5.0, size, size * 0.46, 1.05, 1.25, deep, col, 4, 1.15, 0.2, 0.25)
	leaf(g, p, way + 0.5, size * 0.75, size * 0.07, 1.3, 0.4, _lin(Color("ffd34a")), _lin(Color("fff0a0")), 2, 0.9, 0.2, 0.25)

## Hibiscus: a low leafy bush with open flowers.
func hibiscus(g: Geo, p: Vector3, size: float, rng: RandomNumberGenerator, a: Color, b: Color, col: Color) -> void:
	for k in 11:
		var way := rng.randf() * TAU
		leaf(g, p + Vector3(0, rng.randf() * size * 0.35, 0), way, size * rng.randf_range(0.4, 0.62), size * 0.13, rng.randf_range(0.4, 1.2), 0.9, a, b, 3, 0.8, 0.25)
	for k in 3 + rng.randi() % 2:
		var way := rng.randf() * TAU
		bloom(g, p + Vector3(cos(way) * size * 0.3, size * rng.randf_range(0.42, 0.66), sin(way) * size * 0.3), size * rng.randf_range(0.17, 0.23), way, col)

## Heliconia: paddle leaves and a stalk of red and gold claws.
func heliconia(g: Geo, p: Vector3, size: float, rng: RandomNumberGenerator, a: Color, b: Color) -> void:
	broad(g, p, size * 0.95, rng, a, b, 5)
	var red := _lin(Color("d8281e"))
	var gold := _lin(Color("ffb52e"))
	for s in 2:
		var way := rng.randf() * TAU
		var stem := p + Vector3(cos(way), 0, sin(way)) * size * 0.1
		leaf(g, stem, way, size * 1.0, size * 0.035, 1.45, 0.25, red, red, 4, 0.6, 0.0)
		for k in 6:
			var at := stem + Vector3(cos(way) * 0.12 * k / 5.0, 0.42 + 0.1 * k, sin(way) * 0.12 * k / 5.0) * size
			leaf(g, at, way + (PI / 2.0 if k % 2 == 0 else -PI / 2.0), size * (0.25 - 0.022 * k), size * 0.06, 0.7, 0.45, red, gold, 3, 0.5, 0.7, 0.5)

## A creeper hanging down the rock face from the turf.
func vine(g: Geo, p: Vector3, out: Vector3, ln: float, rng: RandomNumberGenerator, a: Color, b: Color) -> void:
	var side := Vector3(-out.z, 0, out.x)
	var at := p
	var n := int(ln / 0.11) + 2
	for k in n:
		var t := float(k) / n
		var nxt := at + Vector3(0, -ln / n, 0) + side * sin(k * 0.9 + ln * 7.0) * 0.012 + out * (0.045 * (1.0 - t))
		var c := a
		c.a = t * 0.45
		g.tri(at - side * 0.008, at + side * 0.008, nxt, c, c, c, out)
		var s := -1.0 if k % 2 == 0 else 1.0
		var sz := 0.085 * (1.0 - 0.45 * t) * rng.randf_range(0.8, 1.3)
		var l := b.lerp(a, rng.randf() * 0.5)
		l.a = c.a + 0.1
		var tip := at + (side * s + Vector3(0, -0.75, 0) + out * 0.35) * sz
		var wide := (side * s * 0.4 + Vector3(0, 0.55, 0)) * sz * 0.6
		g.tri(at, at + (tip - at) * 0.45 + wide, tip, c, l, l, (out + Vector3.UP * 0.5).normalized())
		g.tri(at, tip, at + (tip - at) * 0.45 - wide, c, l, l, (out + Vector3.UP * 0.2).normalized())
		at = nxt

## [root colour, tip colour] of leaves, different for each plant.
func greens(rng: RandomNumberGenerator) -> Array:
	var leafy: Color = mood.leaf
	var h := leafy.lerp(Color("8aa83a"), rng.randf_range(0.0, 0.3)) if rng.randf() < 0.6 else leafy.lerp(Color("1f6a4a"), rng.randf_range(0.1, 0.45))
	if skull:
		h = leafy
	return [_lin(h.darkened(0.42)), _lin(h.lightened(rng.randf_range(0.02, 0.14)))]

func plant_mat() -> ShaderMaterial:
	if not mats.has("plant"):
		mats["plant"] = mat(PLANT, {"own": 1.0, "glow": 0.55 if skull else 0.0})
	return mats["plant"]

## Library plants in our own materials, by the name of the model's material.
func dress(n: Node3D) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m:
			(mi as MeshInstance3D).mesh = dressed(m)

func dressed(m: Mesh) -> Mesh:
	var key := "mesh" + str(m.get_instance_id())
	if mats.has(key):
		return mats[key]
	var d: Mesh = m.duplicate()
	for s in d.get_surface_count():
		var old := m.surface_get_material(s)
		d.surface_set_material(s, _model_mat(old.resource_name if old else (m as ArrayMesh).surface_get_name(s)))
	mats[key] = d
	return d

func _model_mat(name: String) -> Material:
	var key := "model_" + name
	if mats.has(key):
		return mats[key]
	var leafy: Color = mood.leaf
	var glow := 0.55 if skull else 0.0
	var m: Material
	match name:
		"stone", "stoneDark", "_defaultMat":
			m = mat(ROCK, {"base": (mood.rock as Color).darkened(0.12 if name == "stone" else 0.3), "moss": mood.moss, "moss_amt": 0.9,
				"size": 0.45, "glow": 0.35 if skull else 0.0})
		"Wood":
			m = mat(PLANT, {"tint": Color("7a6048") if not skull else Color("2a1c40"), "rings": 1.0, "glow": glow * 0.4})
		"wood", "leafsFall":
			m = mat(PLANT, {"tint": Color("7a4a28") if name == "wood" else Color("a87a48"), "rings": 1.0, "own": 2.0, "glow": glow * 0.4})
		"Coconuts":
			m = mat(PLANT, {"tint": Color("5a3a20"), "waxy": 0.8})
		"Green", "leafsGreen":
			m = mat(PLANT, {"tint": leafy.lightened(0.06), "glow": glow})
		"DarkGreen", "leafsDark":
			m = mat(PLANT, {"tint": leafy.darkened(0.28), "glow": glow})
		"Leaves":
			m = mat(PLANT, {"tint": leafy.lerp(Color("8a7a3a"), 0.4), "glow": glow})
		"Pink", "colorRed", "colorPurple":
			m = mat(PLANT, {"tint": Color("e0508a") if not skull else Color("ff2bd6"), "glow_col": Color("ff2bd6"), "glow": glow})
		"Yellow", "colorYellow":
			m = mat(PLANT, {"tint": leafy.lerp(Color("c8b040"), 0.5), "glow": glow})
		_:
			m = mat(PLANT, {"tint": leafy, "glow": glow})
	mats[key] = m
	return m

# ---------- the forest round the lagoon ----------

func shore_r(a: float) -> float:
	return 58.0 + 7.0 * noise.get_noise_2d(cos(a) * 1.6, sin(a) * 1.6) + 2.5 * noise.get_noise_2d(cos(a) * 6.0 + 20.0, sin(a) * 6.0)

func hill(a: float) -> float:
	var h := lerpf(3.0, 15.0, smoothstep(-0.45, 0.6, noise.get_noise_2d(cos(a) * 1.1 + 5.0, sin(a) * 1.1)))
	return h * lerpf(0.12, 1.0, smoothstep(0.12, 0.7, absf(angle_difference(a, gap_at))))

func ground(a: float, t: float) -> float:
	if t < 0.0:
		return t * 0.4
	return 0.85 * smoothstep(0.0, 3.0, t) + hill(a) * smoothstep(5.0, 80.0, t)

func spot(a: float, t: float) -> Vector3:
	var d := shore_r(a) + t
	return CENTRE + Vector3(sin(a) * d, ground(a, t), cos(a) * d)

## How high the wood stands over the water per direction (sine of the angle * 1/0.6), for the water's mirror.
func treeline() -> ImageTexture:
	var img := Image.create(TREELINE, 1, false, Image.FORMAT_L8)
	for k in TREELINE:
		var a := TAU * k / TREELINE
		var up := 0.0
		for t in [6.0, 30.0, 60.0]:
			var tall := 8.5 if t < 10.0 else 7.0
			var y := ground(a, t) + tall
			up = maxf(up, y / Vector2(shore_r(a) + t, y).length())
		img.set_pixel(k, 0, Color(clampf(up / 0.6, 0.0, 1.0), 0, 0))
	return ImageTexture.create_from_image(img)

## A crown of leaf cards round a dark heart. The normals point out from the middle, so it is lit as one round tree.
func _make_crowns() -> void:
	for kind in 3:
		var g := Geo.new()
		var r := RandomNumberGenerator.new()
		r.seed = 40 + kind
		var lobes: Array = [
			[[Vector3(0, 6.4, 0), 2.5], [Vector3(1.9, 5.5, 0.6), 1.9], [Vector3(-1.7, 5.7, -0.9), 2.0], [Vector3(0.2, 5.2, -1.9), 1.7], [Vector3(-0.5, 5.0, 1.9), 1.8]],
			[[Vector3(0, 11.4, 0), 2.6], [Vector3(2.7, 10.8, 0.5), 2.0], [Vector3(-2.6, 10.9, -0.6), 2.1], [Vector3(0.3, 10.7, 2.5), 1.9], [Vector3(-0.2, 10.6, -2.5), 1.9]],
			[[Vector3(0, 1.2, 0), 1.7], [Vector3(1.4, 0.9, 0.3), 1.2], [Vector3(-1.3, 0.9, -0.2), 1.3]],
		][kind]
		var mid := Vector3.ZERO
		for l in lobes:
			mid += (l[0] as Vector3) / lobes.size()
		mid.y -= 1.2
		var flat := 0.6 if kind == 1 else 0.82
		for l in lobes:
			var c: Vector3 = l[0]
			var rad: float = l[1]
			for k in 9:
				# Even directions, none pointing straight down.
				var y := 1.0 - 1.45 * (k + 0.5) / 9.0
				var ph := k * 2.39996 + r.randf() * 0.5
				var ring := sqrt(maxf(0.0, 1.0 - y * y))
				var d := Vector3(cos(ph) * ring, y, sin(ph) * ring)
				var at := c + d * rad * 0.62 * Vector3(1, flat, 1)
				var face := (d + Vector3(r.randfn(), r.randfn(), r.randfn()) * 0.35).normalized()
				var u := face.cross(Vector3.UP if absf(face.y) < 0.9 else Vector3.RIGHT).normalized()
				var w := face.cross(u)
				var spin := r.randf() * TAU
				var s := rad * r.randf_range(0.72, 0.95)
				var uu := (u * cos(spin) + w * sin(spin)) * s
				var ww := (w * cos(spin) - u * sin(spin)) * s
				var open := clampf(0.35 + 0.65 * (d.y * 0.5 + 0.5) + (at.y - c.y) * 0.05, 0.0, 1.0)
				var q := [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]
				for e in q:
					var p: Vector3 = at + uu * float(e[0]) + ww * float(e[1])
					g.corner(p, (p - mid).normalized(), Color(1, 1, 1, open), Vector2(float(e[0]) * 0.5 + 0.5, float(e[1]) * 0.5 + 0.5))
		if kind < 2:   # the trunk
			var high: float = 5.6 if kind == 0 else 10.8
			var thick := 0.2 if kind == 0 else 0.3
			for k in 5:
				var a0 := TAU * k / 5.0
				var a1 := TAU * (k + 1) / 5.0
				var d0 := Vector3(cos(a0), 0, sin(a0))
				var d1 := Vector3(cos(a1), 0, sin(a1))
				var foot := 2.2 if kind == 1 else 1.4
				var cc := Color(1, 1, 1, 0.75)
				var pts := [d0 * thick * foot, d1 * thick * foot, d1 * thick + Vector3(0, high, 0), d0 * thick * foot, d1 * thick + Vector3(0, high, 0), d0 * thick + Vector3(0, high, 0)]
				for p in pts:
					g.corner(p, (d0 + d1).normalized(), cc, Vector2(2.0, 0.0))
		crown.append(g.mesh())

func _wood(parent: Node3D, m: Mesh, at: Array, use_mat: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = m
	mm.instance_count = at.size()
	for k in at.size():
		mm.set_instance_transform(k, at[k][0])
		mm.set_instance_color(k, at[k][1])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = use_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

## The ring of trees in six slices, so what stands behind the camera is not drawn.
func _ring(parent: Node3D, m: Mesh, at: Array, use_mat: Material) -> void:
	var slices: Array = [[], [], [], [], [], []]
	for e in at:
		var p: Vector3 = (e[0] as Transform3D).origin - CENTRE
		slices[int(fposmod(atan2(p.x, p.z) / TAU + 1.0 / 12.0, 1.0) * 6.0) % 6].append(e)
	for s in slices:
		if not s.is_empty():
			_wood(parent, m, s, use_mat)

## Everything round the lagoon.
func build_shore(parent: Node3D) -> void:
	if crown.is_empty():
		_make_crowns()
	var r := RandomNumberGenerator.new()
	r.seed = 4242
	var sun: Vector3 = to_sun()
	var light: Color = (mood.sun_col as Color) * float(mood.shore_light)
	var leaves := mat(CANOPY, {"leaf_tex": leaf_tex, "sun_dir": sun, "sun_col": light, "sky_col": mood.shore_sky,
		"glow": 0.32 if skull else 0.0, "wood": Color("8a7a66") if not skull else Color("2a1c40")})
	# The bank and the forest floor behind it.
	var grid: Array = []
	var steps := [-4.0, 0.0, 1.5, 3.5, 9.0, 22.0, 45.0, 80.0, 110.0]
	for i in range(steps.size() - 1, -1, -1):
		var row := PackedVector3Array()
		for j in 97:
			row.append(spot(-TAU * (j % 96) / 96.0, steps[i]))
		grid.append(row)
	var bank := node(_skin(grid), parent, false)
	bank.material_override = mat(BANK, {"mud": mood.mud, "floor_col": (mood.leaf as Color).darkened(0.62), "light": Color.WHITE.lerp(mood.sun_col, 0.4) * float(mood.shore_light)})
	# The trees, row behind row: bushes over the water, the wall, then up the hills.
	var trees: Array = []
	var tall: Array = []
	var bushes: Array = []
	var temple_at := 0.27
	for row in [[0.6, 2.6, bushes, 0.8, 1.35], [4.0, 3.6, trees, 0.75, 1.1], [8.0, 3.0, bushes, 1.3, 2.0], [18.0, 4.2, bushes, 1.6, 2.4], [13.0, 5.2, trees, 0.95, 1.35], [27.0, 8.0, trees, 1.2, 1.6], [46.0, 11.0, trees, 1.4, 1.9], [70.0, 14.0, trees, 1.6, 2.2]]:
		var a := 0.0
		while a < TAU:
			var t: float = row[0] + r.randf_range(-0.5, 0.5) * minf(row[0], 6.0)
			a += float(row[1]) * r.randf_range(0.75, 1.25) / (shore_r(a) + t)
			if absf(angle_difference(a, temple_at)) < 0.155 and t < 34.0 and t > 1.8:
				continue   # the temple's clearing
			var s := r.randf_range(row[3], row[4])
			var b := Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s * r.randf_range(0.9, 1.15), s * r.randf_range(0.85, 1.15), s))
			(row[2] as Array).append([Transform3D(b, spot(a, t) - Vector3(0, 0.3, 0)), _tree_colour(r)])
	for k in 34:
		var a := TAU * (k + r.randf()) / 34.0
		var t := r.randf_range(5.0, 34.0)
		if absf(angle_difference(a, temple_at)) < 0.16:
			continue
		var s := r.randf_range(0.95, 1.35)
		tall.append([Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * s), spot(a, t)), _tree_colour(r)])
	_ring(parent, crown[0], trees, leaves)
	_ring(parent, crown[1], tall, leaves)
	_ring(parent, crown[2], bushes, leaves)
	# Table mountains with waterfalls: one beside the rival, one to each flank, one behind you.
	for m in [[-0.36, 118.0, 25.0, 39.0, 0.15], [0.78, 132.0, 30.0, 46.0, -0.3], [-1.5, 126.0, 27.0, 40.0, 0.2], [2.45, 124.0, 26.0, 38.0, -0.1]]:
		if absf(angle_difference(m[0], gap_at)) > 0.4:
			_table_mountain(parent, m[0], m[1], m[2], m[3], m[4], r, leaves)
	_temple(parent, temple_at, leaves, r)
	_ridges(parent)
	_mist(parent, r)
	if float(mood.rays) > 0.0:
		var q := QuadMesh.new()
		q.size = Vector2(110.0, 42.0)
		var a := atan2(sun.x, sun.z)
		var rays := node(q, parent, false)
		rays.position = CENTRE + Vector3(sin(a) * 40.0, 16.0, cos(a) * 40.0)
		rays.rotation.y = a + PI
		rays.material_override = mat(RAYS, {"tone": mood.sky_sun, "sun_dir": sun, "amount": mood.rays})

func _tree_colour(r: RandomNumberGenerator) -> Color:
	var c: Color = mood.leaf
	var pick := r.randf()
	if not skull:
		if pick < 0.3:
			c = c.lerp(Color("9ab23c"), r.randf_range(0.2, 0.5))
		elif pick < 0.55:
			c = c.lerp(Color("1d5a44"), r.randf_range(0.3, 0.6))
		elif pick < 0.59:
			c = c.lerp(Color("e0a83a"), 0.65)      # a tree in flower, here and there
		elif pick < 0.62:
			c = c.lerp(Color("c86a9a"), 0.6)
	return _lin(c * r.randf_range(0.85, 1.15), 1.0)

func _table_mountain(parent: Node3D, a: float, d: float, rad: float, high: float, fall: float, r: RandomNumberGenerator, leaves: Material) -> void:
	var c := CENTRE + Vector3(sin(a) * d, 0, cos(a) * d)
	var rock := node(crag(rad, high, 2.0, 0.32, 300 + int(a * 100.0), 44, 13, 1.5), parent, false)
	rock.position = c
	rock.material_override = rock_mat(-0.06, 0.55, 7.0)
	var lid := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = rad * 0.985
	cm.bottom_radius = rad * 0.985
	cm.height = 0.5
	cm.radial_segments = 44
	cm.rings = 0
	lid.mesh = cm
	lid.position = c + Vector3(0, high - 0.3, 0)
	lid.material_override = rock_mat(0.1, 3.0, 7.0)
	lid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(lid)
	# Trees along the rim that faces the lagoon.
	var at: Array = []
	var inward := atan2(-sin(a), -cos(a))
	for k in 26:
		var w := inward + r.randf_range(-1.6, 1.6)
		if absf(angle_difference(w, inward + fall)) < 0.12:
			continue
		var p := c + Vector3(sin(w), 0, cos(w)) * rad * r.randf_range(0.72, 0.95) + Vector3(0, high - 1.6, 0)
		var s := r.randf_range(0.7, 1.2)
		at.append([Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * s), p), _tree_colour(r)])
	_wood(parent, crown[0], at, leaves)
	# The waterfall: a bowed sheet that leaves the rim and lands in the trees.
	var way := inward + fall
	var out := Vector3(sin(way), 0, cos(way))
	var side := Vector3(-out.z, 0, out.x)
	var g := Geo.new()
	var rows := 8
	for i in rows:
		var pts: Array = []
		for e in [[i, -1.0], [i, 1.0], [i + 1, 1.0], [i, -1.0], [i + 1, 1.0], [i + 1, -1.0]]:
			var v: float = float(e[0]) / rows
			var wide := lerpf(2.0, 3.6, v)
			var p := c + out * (rad * (1.0 + 0.40 * pow(v, 0.8)) + 1.2 * sin(minf(v * 4.0, 1.0) * PI * 0.5)) + side * wide * float(e[1]) + Vector3(0, lerpf(high + 0.1, 5.0, v), 0)
			pts.append([p, Vector2(float(e[1]) * 0.5 + 0.5, v)])
		for q in pts:
			g.corner(q[0], out, Color.WHITE, q[1])
	var falls := node(g.mesh(), parent, false)
	falls.material_override = mat(FALLS, {"water": Color("eef6fa").lerp(mood.fog, 0.35) if not skull else Color("7a5aff")})
	_cloud(parent, c + out * (rad * 1.4 + 3.0) + Vector3(0, 9.0, 0), Vector2(26, 16), 0.6)

## A stepped temple the jungle has not quite swallowed: seven terraces, a stair, a shrine on top.
func _temple(parent: Node3D, a: float, leaves: Material, r: RandomNumberGenerator) -> void:
	var d := shore_r(a) + 13.0
	var root := Node3D.new()
	root.position = CENTRE + Vector3(sin(a) * d, 0.4, cos(a) * d)
	root.rotation.y = a + PI + 0.35      # a little turned: two sides show
	parent.add_child(root)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	var put := func(size: Vector3, at: Vector3) -> void:
		st.append_from(bm, 0, Transform3D(Basis.IDENTITY.scaled(size), at))
	var y := 0.0
	for k in 7:
		var w := 17.0 - k * 2.05
		put.call(Vector3(w, 1.55, w), Vector3(0, y + 0.775, 0))
		put.call(Vector3(w + 0.35, 0.28, w + 0.35), Vector3(0, y + 1.42, 0))
		y += 1.55
	for k in 22:      # the stair, and the walls beside it
		var u := k / 22.0
		put.call(Vector3(3.2, 0.5, 0.75), Vector3(0, u * y + 0.25, 9.6 - u * 7.0))
		for s in [-1.0, 1.0]:
			put.call(Vector3(0.55, 1.1, 0.75), Vector3(s * 1.9, u * y + 0.4, 9.6 - u * 7.0))
	for s in [-1.0, 1.0]:
		put.call(Vector3(0.95, 2.5, 3.0), Vector3(s * 1.25, y + 1.25, 0))
	put.call(Vector3(2.0, 2.5, 0.8), Vector3(0, y + 1.25, -1.1))
	put.call(Vector3(4.1, 0.55, 3.8), Vector3(0, y + 2.75, 0))
	put.call(Vector3(2.9, 1.5, 1.0), Vector3(0, y + 3.7, 0))
	st.generate_normals()
	var body := node(st.commit(), root, false)
	body.material_override = mat(ROCK, {"base": (mood.rock as Color).darkened(0.1) if not skull else mood.rock, "moss": mood.moss, "moss_amt": 0.75,
		"size": 5.0, "joints": 0.78, "glow": 0.25 if skull else 0.0})
	# The dark doorway (a light inside in Skull mode).
	var door := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.6, 2.2)
	door.mesh = q
	door.position = Vector3(0, y + 1.1, -0.55)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.albedo_color = Color("120d08") if not skull else Color("ff2bd6")
	door.material_override = dm
	root.add_child(door)
	# Trees and bushes that climb it.
	var bush: Array = []
	for k in 26:
		var step := r.randi() % 5
		var w := (17.0 - step * 2.05) * 0.5
		var s := r.randf_range(0.3, 0.62)
		var along := r.randf_range(-w, w)
		if absf(along) < 2.8:
			along = signf(along + 0.01) * r.randf_range(3.0, maxf(3.2, w))
		var p := Vector3(along, step * 1.55, w - 0.2) if k % 2 == 0 else Vector3(-w + 0.2 if k % 4 == 1 else w - 0.2, step * 1.55, along)
		bush.append([Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * s), p), _tree_colour(r)])
	_wood(root, crown[2], bush, leaves)
	var at: Array = []
	for p in [Vector3(-11.5, 0, 3), Vector3(-10, 0, -7), Vector3(11, 0, -4), Vector3(12.5, 0, 5), Vector3(-3, 0, -12), Vector3(5, 0, -13), Vector3(-8.5, 0, 9.5), Vector3(9.5, 0, 10.5)]:
		at.append([Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.9, 1.4)), p), _tree_colour(r)])
	_wood(root, crown[0], at, leaves)

## Two lines of far mountains, each closer to the colour of the sky.
func _ridges(parent: Node3D) -> void:
	for k in 2:
		var g := Geo.new()
		var d := 215.0 + 95.0 * k
		var segs := 240
		var tops := PackedVector3Array()
		var feet := PackedVector3Array()
		for j in segs + 1:
			var a := TAU * (j % segs) / segs
			var f := 2.2 + k * 0.9
			var up := noise.get_noise_2d(cos(a) * f + 40.0 * (k + 1), sin(a) * f) * 0.6 + noise.get_noise_2d(cos(a) * f * 3.0, sin(a) * f * 3.0 + 9.0) * 0.12
			var high := (40.0 + 34.0 * k) * (0.75 + up) * lerpf(0.45, 1.0, smoothstep(0.1, 0.8, absf(angle_difference(a, gap_at))))
			tops.append(CENTRE + Vector3(sin(a) * d, high, cos(a) * d))
			feet.append(CENTRE + Vector3(sin(a) * d, -2.0, cos(a) * d))
		for j in segs:
			var u0 := float(j) / segs
			var u1 := float(j + 1) / segs
			for e in [[feet[j], u0, 0.0], [tops[j], u0, 1.0], [tops[j + 1], u1, 1.0], [feet[j], u0, 0.0], [tops[j + 1], u1, 1.0], [feet[j + 1], u1, 0.0]]:
				g.corner(e[0], Vector3.UP, Color.WHITE, Vector2(e[1], e[2]))
		var mi := node(g.mesh(), parent, false)
		var haze: Color = (mood.horizon as Color).lerp(mood.fog, 0.5)
		mi.material_override = mat(RIDGE, {"high": haze.lerp((mood.leaf as Color).lerp(mood.top, 0.55), 0.55 - 0.23 * k), "low": haze.lerp(mood.leaf, 0.1)})

func _mist(parent: Node3D, r: RandomNumberGenerator) -> void:
	for k in 15:
		var a := TAU * (k + r.randf() * 0.6) / 15.0
		var p := spot(a, -5.0 if k % 2 == 0 else 24.0)
		p.y = 2.4 if k % 2 == 0 else ground(a, 24.0) + 9.0
		_cloud(parent, p, Vector2(r.randf_range(30.0, 44.0), r.randf_range(5.0, 9.0)), float(mood.mist))

## One bank of mist, facing the lagoon.
func _cloud(parent: Node3D, p: Vector3, size: Vector2, amount: float) -> void:
	var q := QuadMesh.new()
	q.size = size
	var mi := node(q, parent, false)
	mi.position = p
	mi.rotation.y = atan2(CENTRE.x - p.x, CENTRE.z - p.z)
	var key := "mist" + str(amount)
	if not mats.has(key):
		mats[key] = mat(MIST, {"tone": (mood.fog as Color).lerp(Color.WHITE, 0.35) if not skull else Color("5a2a9a"), "amount": amount})
	mi.material_override = mats[key]
