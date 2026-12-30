extends Node3D

## Ball Run's places outside the city (owner 2026-12-30: "not just the neon city: a beach level, a
## mountain level, etc."): sky, ground, scenery and weather of the beach, the snowy mountains, the
## jungle, the canyon, the reef, the volcano and space. ball_run_world.gd shows one of them while the
## ball is in a level with a "place" (engine.ZONES) and hides the city.
##
## Ground = one grid that follows the camera; its heights come from the noise picture, in the shader and
## again here (height_at), so things stand on it. Scenery = one MultiMesh per kind, filled as the road
## is built, like the towers. The shapes are made by tools/ball_run_places.py (models/parts.bin).

const Look = preload("res://scripts/games/ball_run/ball_run_look.gd")
const PARTS := "res://games/ball_run/models/parts.bin"
const WRAP := 1024.0         # every pattern on the ground repeats in this many metres
const GRID := 12.0           # metres between the ground's points

## top, haze, low, key, cloud, fog: as in Look.MOODS. sun = [height, how strong], ridge = [height of the far
## hills, colour], sky 0 = land, 1 = under water, 2 = space. ground: kind of the GROUND shader (0 none), y = metres
## under the height the road came in at, amp = metres up and down, sea = water / lava level (metres over y).
## road = surface of the ball's road (ROAD `surf`), body = colour of its sides and pillars, aura = how
## much light stands round the neon. things: [shape, tries per 24 m, nearest and farthest metres from the road, size from,
## to, where (land / sea / any / air), radius at size 1, metres sunk in]; "air" = [lowest, highest] metres over the road.
const PLACES := {
	"beach": {
		"top": "1763c4", "haze": "9fd8f0", "low": "3fb0c4", "key": "fff2d8", "cloud": "ffffff", "fog": 0.0040,
		"sun": [0.42, 1.0], "ridge": [0.045, "4f9a8c"], "clouds": 0.7, "sky": 0,
		"ground": 1, "y": 3.4, "amp": 6.4, "sea": 0.0, "bias": -3.6, "cap": 1.7,
		"road": 1, "body": "8a6440", "aura": 0.45, "portal": "38c8ff",
		"things": [["palm_a", 3, 6, 60, 0.8, 1.25, "land", 0.6, 0.2], ["palm_b", 2, 7, 90, 0.8, 1.3, "land", 0.6, 0.2],
			["umbrella_a", 2, 6, 30, 0.9, 1.2, "land", 1.8, 0.05], ["umbrella_b", 2, 6, 34, 0.9, 1.2, "land", 1.8, 0.05],
			["sailboat", 1, 16, 130, 0.9, 1.9, "sea", 3.6, 0.0], ["hut", 0.6, 13, 60, 0.9, 1.1, "sea", 3.6, -1.6],
			["shore_rock", 2, 8, 90, 0.5, 2.6, "any", 1.2, 0.2], ["islet", 0.8, 120, 260, 22.0, 60.0, "sea", 1.2, 0.6],
			["lighthouse", 0.22, 26, 70, 0.9, 1.1, "sea", 7.0, 0.0], ["gulls", 0.7, 10, 70, 0.8, 1.3, "air", 2.0, 6.0]],
		"weather": ["", 0]},
	"snow": {
		"top": "1f5cae", "haze": "a2c6ea", "low": "7ca2d0", "key": "fff0dc", "cloud": "f6f9ff", "fog": 0.0042,
		"sun": [0.30, 0.9], "ridge": [0.20, "7d9cc4"], "clouds": 0.55, "sky": 0,
		"ground": 2, "y": 30.0, "amp": 12.0, "sea": -5.0, "bias": -3.0, "cap": 6.0,
		"road": 2, "body": "56687e", "aura": 0.55, "portal": "d8f0ff",
		"things": [["peak_a", 0.8, 95, 250, 46.0, 86.0, "any", 0.95, 1.0], ["peak_b", 0.8, 95, 260, 50.0, 96.0, "any", 0.95, 1.0],
			["peak_c", 1.0, 60, 200, 28.0, 56.0, "any", 0.95, 1.0], ["pine_snow_a", 6, 7, 70, 0.9, 1.7, "land", 1.5, 0.3],
			["pine_snow_b", 5, 8, 90, 0.9, 1.7, "land", 1.8, 0.3], ["snow_rock", 2, 8, 80, 1.0, 4.5, "any", 1.2, 0.3],
			["chalet", 0.45, 16, 60, 1.0, 1.3, "land", 5.0, 0.4], ["ice", 1.2, 8, 60, 1.2, 3.4, "any", 1.6, 0.0]],
		"arch": "arch_ice", "weather": ["snow", 110]},
	"jungle": {
		"top": "2f86a4", "haze": "86bd92", "low": "1f4a2c", "key": "fff0b4", "cloud": "f2f8e2", "fog": 0.0046,
		"sun": [0.55, 0.7], "ridge": [0.12, "2f6a4c"], "clouds": 0.6, "sky": 0,
		"ground": 3, "y": 30.0, "amp": 11.0, "sea": -3.6, "bias": -1.5, "cap": 6.0,
		"road": 4, "body": "5a5a44", "aura": 0.55, "portal": "7cff6a",
		"things": [["giant_a", 2.4, 20, 120, 0.75, 1.25, "land", 12.0, 0.5], ["giant_b", 2.2, 20, 130, 0.75, 1.3, "land", 12.0, 0.5],
			["jungle_palm", 7, 8, 80, 1.3, 2.4, "land", 1.4, 0.3], ["fern", 7, 7, 46, 1.4, 3.0, "land", 1.7, 0.2],
			["temple", 0.3, 34, 90, 1.0, 1.4, "land", 14.0, 1.0], ["waterfall", 0.5, 34, 80, 1.0, 1.35, "any", 17.0, 1.0],
			["statue", 0.5, 14, 44, 1.6, 2.6, "land", 4.0, 0.8], ["column", 1.6, 8, 40, 1.4, 3.0, "land", 1.9, 0.6]],
		"arch": "arch_root", "weather": ["pollen", 46]},
	"canyon": {
		"top": "36408c", "haze": "f2a878", "low": "a4583a", "key": "ffc68c", "cloud": "ff9a70", "fog": 0.0046,
		"sun": [0.13, 1.0], "ridge": [0.10, "a85444"], "clouds": 0.6, "sky": 0,
		"ground": 4, "y": 31.0, "amp": 12.0, "sea": -100.0, "bias": -2.0, "cap": 7.0,
		"road": 3, "body": "8c5238", "aura": 0.55, "portal": "ff9a3c",
		"things": [["mesa_a", 1.2, 62, 220, 24.0, 52.0, "any", 1.1, 1.0], ["mesa_b", 1.2, 50, 200, 22.0, 46.0, "any", 1.1, 1.0],
			["butte", 1.6, 34, 150, 13.0, 30.0, "any", 1.1, 1.0], ["cactus_a", 4, 7, 60, 0.9, 1.9, "any", 1.4, 0.2],
			["cactus_b", 3, 7, 50, 0.9, 1.7, "any", 1.0, 0.2], ["desert_rock", 3, 8, 80, 1.0, 5.0, "any", 1.4, 0.4],
			["scrub", 4, 7, 50, 1.0, 2.2, "any", 1.0, 0.1], ["balloon_a", 0.35, 30, 130, 1.0, 1.7, "air", 5.0, 16.0],
			["balloon_b", 0.35, 30, 130, 1.0, 1.7, "air", 5.0, 16.0]],
		"tall": 1.6, "arch": "arch_red", "weather": ["dust", 40]},
	"reef": {
		"top": "2ab4d4", "haze": "0f7296", "low": "07415e", "key": "b4f2ff", "cloud": "9cf0ff", "fog": 0.0125,
		"sun": [0.80, 1.0], "ridge": [0.13, "0c5676"], "clouds": 0.0, "sky": 1,
		"ground": 5, "y": 28.0, "amp": 12.0, "sea": -100.0, "bias": -2.0, "cap": 7.0,
		"road": 5, "body": "2c5a64", "aura": 0.8, "portal": "2ce0d8",
		"things": [["sea_rock", 2.4, 14, 90, 4.0, 13.0, "any", 1.2, 0.6], ["coral_a", 3, 7, 45, 2.0, 5.0, "any", 1.0, 0.2],
			["coral_b", 3, 7, 45, 2.0, 5.0, "any", 1.0, 0.2], ["coral_c", 3, 7, 45, 1.8, 4.2, "any", 1.2, 0.2],
			["coral_d", 3, 7, 45, 1.8, 4.2, "any", 1.6, 0.2], ["coral_e", 2, 7, 50, 1.6, 5.0, "any", 1.0, 0.3],
			["kelp", 6, 7, 60, 1.3, 2.4, "any", 1.0, 0.2], ["kelp_b", 4, 8, 70, 1.3, 2.2, "any", 1.0, 0.2],
			["fish_a", 1.6, 5, 28, 0.9, 1.5, "air", 3.0, 0.0], ["fish_b", 1.6, 5, 34, 0.9, 1.6, "air", 3.0, 0.0],
			["jelly", 2.4, 5, 40, 0.8, 1.8, "air", 1.2, 0.0], ["wreck", 0.3, 20, 50, 1.0, 1.3, "any", 9.0, 0.5]],
		"arch": "arch_coral", "weather": ["bubbles", 60]},
	"lava": {
		"top": "140c18", "haze": "5e2a20", "low": "4a1408", "key": "ffb48c", "cloud": "8c3a26", "fog": 0.0050,
		"sun": [0.10, 0.25], "ridge": [0.13, "241218"], "clouds": 0.9, "sky": 0,
		"ground": 6, "y": 29.0, "amp": 12.0, "sea": -2.2, "bias": -1.6, "cap": 6.0,
		"road": 6, "body": "3c3236", "aura": 0.9, "portal": "ff5a1e",
		"things": [["volcano", 0.5, 130, 240, 60.0, 100.0, "any", 1.3, 1.0], ["spire_a", 2.0, 22, 120, 10.0, 30.0, "any", 1.0, 0.6],
			["spire_b", 2.0, 22, 120, 10.0, 34.0, "any", 1.0, 0.6], ["basalt", 1.5, 14, 70, 1.4, 3.2, "any", 4.0, 0.6],
			["lava_rock", 3, 8, 70, 1.0, 4.5, "any", 1.3, 0.3], ["dead_tree", 3, 7, 50, 1.4, 2.6, "land", 1.0, 0.2],
			["lava_fall", 0.45, 34, 80, 1.0, 1.4, "any", 17.0, 1.0]],
		"tall": 1.5, "arch": "arch_lava", "weather": ["embers", 70]},
	"space": {
		"top": "04030e", "haze": "140c30", "low": "06040f", "key": "fff8ee", "cloud": "7a34c0", "fog": 0.0026,
		"sun": [0.35, 0.0], "ridge": [0.0, "000000"], "clouds": 0.0, "sky": 2,
		"ground": 0, "y": 60.0, "amp": 0.0, "sea": -100.0, "bias": 0.0, "cap": 0.0,
		"road": 7, "body": "39405c", "aura": 1.0, "portal": "b46cff",
		"things": [["asteroid_a", 3, 9, 110, 0.8, 7.0, "air", 1.3, -20.0], ["asteroid_b", 3, 10, 130, 0.8, 9.0, "air", 1.3, -20.0],
			["asteroid_c", 3, 9, 90, 0.6, 5.0, "air", 1.3, -20.0], ["star_crystal", 2, 7, 45, 1.0, 2.6, "air", 2.0, -8.0],
			["star_crystal_b", 2, 7, 45, 1.0, 2.6, "air", 2.0, -8.0], ["station", 0.3, 32, 80, 1.0, 2.0, "air", 17.0, -4.0],
			["satellite", 0.8, 12, 60, 0.8, 1.6, "air", 6.0, -4.0]],
		"weather": ["stars", 60]},
}
## Skull Mode: the same places at night, in the colours of its three moods.
const SKULL := [
	{"top": "07040c", "haze": "3c2454", "low": "1c3c28", "key": "a8d8a0", "cloud": "40205c", "fog_k": 1.3},
	{"top": "040a06", "haze": "204430", "low": "341c4c", "key": "b8a4dc", "cloud": "284c30", "fog_k": 1.3},
	{"top": "0c0406", "haze": "4c2418", "low": "301844", "key": "e0a080", "cloud": "5c241c", "fog_k": 1.3},
]

const SKY := """
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
#air
uniform vec3 cloud = vec3(1.0);
uniform float clouds = 0.6;
uniform vec3 sun_dir = vec3(0.0, 0.4, -0.9);
uniform float sun = 1.0;
uniform float ridge = 0.1;
uniform vec3 ridge_col = vec3(0.2);
uniform float night = 0.0;
uniform int kind = 0;
varying vec3 dir;
void vertex() { dir = VERTEX; }
float speck(vec2 q, float many, float r) {
	vec2 id = floor(q);
	vec2 l = fract(q) - 0.5 - (vec2(hash(id), hash(id + 7.0)) - 0.5) * 0.6;
	return step(1.0 - many, hash(id + 3.0)) * smoothstep(r, 0.0, dot(l, l)) * (0.35 + 0.65 * hash(id + 11.0));
}
void fragment() {
	vec3 d = normalize(dir);
	float an = atan(d.z, d.x) / 6.2831853;
	vec3 c;
	float s = max(dot(d, sun_dir), 0.0);
	if (kind == 2) {
		// Space: stars, two veils of coloured dust, a ringed planet and its moon.
		vec2 q = vec2(an * 90.0, asin(clamp(d.y, -1.0, 1.0)) * 14.0);
		float g = texture(noise, d.xy * 0.30 + d.z * 0.17).r;
		float g2 = texture(noise, d.yz * 0.42 + d.x * 0.21).r;
		float v1 = 0.5 + 0.28 * sin(d.x * 3.1 + d.y * 2.3 + g * 3.0) + 0.24 * sin(d.z * 4.3 - d.y * 5.1 + g2 * 2.2);
		float v2 = 0.5 + 0.30 * sin(d.x * 2.2 - d.y * 4.1 + 1.9 + g2 * 2.6) + 0.22 * sin(d.z * 5.2 + d.y * 3.0 + g * 2.0);
		c = top + haze * 0.5 * exp(-abs(d.y) * 3.0);
		c += cloud * 0.26 * smoothstep(0.35, 1.15, v1) * (0.75 + g2 * 0.5);
		c += vec3(0.02, 0.15, 0.30) * smoothstep(0.40, 1.15, v2) * (0.75 + g * 0.5);
		c += vec3(0.85, 0.9, 1.0) * (speck(q * 1.6, 0.20, 0.0045) + speck(q * 3.4 + 5.0, 0.22, 0.010) * 0.5) * 1.4;
		vec3 P = normalize(vec3(-0.52, 0.30, -0.80));
		float a = dot(d, P);
		if (a > 0.5) {
			vec3 U = normalize(cross(vec3(0.0, 1.0, 0.0), P));
			vec3 V = cross(P, U);
			vec2 w = vec2(dot(d, U), dot(d, V)) / a / 0.24;
			vec2 t = vec2(w.x * 0.94 + w.y * 0.34, w.y * 0.94 - w.x * 0.34);
			float r2 = dot(w, w);
			float rr = length(vec2(t.x, t.y * 3.6));
			float band = 0.55 + 0.45 * texture(noise, vec2(rr * 0.9, 0.3)).g;
			float ring = smoothstep(1.32, 1.36, rr) * smoothstep(2.15, 2.05, rr) * smoothstep(0.0, 0.03, abs(rr - 1.74)) * band;
			vec3 rc = vec3(0.86, 0.66, 0.48) * ring * 0.75;
			if (r2 < 1.0) {
				vec3 n = vec3(w, sqrt(1.0 - r2));
				float l = clamp(dot(n, normalize(vec3(0.75, 0.35, 0.45))), 0.0, 1.0);
				float y = t.y * 1.3 + texture(noise, vec2(t.x * 0.12, t.y * 0.3)).r * 0.35;
				vec3 face = mix(vec3(0.80, 0.34, 0.14), vec3(0.95, 0.70, 0.42), 0.5 + 0.5 * sin(y * 11.0));
				face = mix(face, vec3(0.45, 0.14, 0.16), 0.5 + 0.5 * sin(y * 5.0 + 2.0));
				float rim = pow(1.0 - n.z, 3.0);
				c = mix(face * (0.02 + l * 0.95) + vec3(0.9, 0.45, 0.25) * rim * l * 0.7, c, smoothstep(0.985, 1.0, r2));
				if (t.y < 0.0) c = mix(c, rc, ring * 0.9);
			} else {
				c = mix(c, rc, ring * 0.9);
				c += vec3(0.6, 0.25, 0.12) * exp(-(sqrt(r2) - 1.0) * 9.0) * 0.18;
			}
			vec2 m = w - vec2(-1.9, 1.35);
			float m2 = dot(m, m) / 0.05;
			if (m2 < 1.0) c = vec3(0.62, 0.66, 0.74) * (0.03 + max(0.0, dot(vec3(m / 0.2236, sqrt(1.0 - m2)), normalize(vec3(0.75, 0.35, 0.45))))) * (0.7 + 0.5 * texture(noise, m * 1.4).g);
		}
	} else if (kind == 1) {
		// Under water: the lit surface above, beams coming down.
		c = air(d);
		vec2 p = d.xz / (abs(d.y) + 0.15);
		float n1 = texture(noise, p * 0.16 + vec2(TIME * 0.012, 0.0)).g;
		float n2 = texture(noise, p * 0.13 - vec2(0.0, TIME * 0.014)).r;
		float net = pow(1.0 - min(abs(n1 - n2) * 3.2, 1.0), 5.0);
		c += cloud * net * smoothstep(0.18, 0.9, d.y) * 0.22 * (0.3 + sun);
		vec3 U = normalize(cross(vec3(0.0, 0.0, 1.0), sun_dir));
		vec3 V = cross(sun_dir, U);
		float b = atan(dot(d, V), dot(d, U)) / 6.2831853;
		float ray = texture(noise, vec2(b * 6.0, TIME * 0.010)).g * texture(noise, vec2(b * 3.0, 0.5 - TIME * 0.007)).r;
		c += key * smoothstep(0.18, 0.55, ray) * smoothstep(-0.25, 0.9, s) * smoothstep(1.0, 0.86, s) * 0.26 * sun;
		c += key * pow(s, 12.0) * 0.30 * sun;
		float h = ridge * (0.25 + 1.3 * texture(noise, vec2(an * 3.0, 0.2)).r);
		c = mix(c, mix(haze, ridge_col, 0.7), smoothstep(0.015, -0.015, d.y - h));
	} else {
		c = air(d);
		if (night > 0.01 && d.y > 0.0) {
			c += vec3(0.7, 0.8, 1.0) * speck(vec2(an * 150.0, asin(d.y) * 24.0), 0.16, 0.005) * night * smoothstep(0.05, 0.3, d.y);
		}
		if (d.y > 0.0) {
			vec2 p = d.xz / (d.y + 0.12);
			float n = texture(noise, p * 0.055 + vec2(TIME * 0.002, 0.0)).r;
			float g = texture(noise, p * 0.17 - vec2(TIME * 0.003, 0.0)).g;
			float cl = smoothstep(0.80 - clouds * 0.42, 0.92 - clouds * 0.18, n * 0.70 + g * 0.30);
			vec3 cc = mix(haze * 0.85, cloud, clamp(0.35 + g * 0.9 + pow(s, 5.0) * 0.4, 0.0, 1.0));
			c = mix(c, cc, cl * smoothstep(0.015, 0.20, d.y) * 0.88);
		}
		vec3 sc = mix(key, vec3(1.0), 0.35);
		c += sc * (smoothstep(0.9984, 0.9990, s) * 1.6 + pow(s, 350.0) * 0.5 + pow(s, 24.0) * 0.22 + pow(s, 5.0) * 0.10) * sun;
		// Two rows of far hills in the haze.
		for (int i = 0; i < 2; i++) {
			float fi = float(i);
			float h1 = texture(noise, vec2(an * (3.0 + fi * 2.0) + fi * 0.37, 0.13 + fi * 0.3)).r;
			float h2 = texture(noise, vec2(an * (11.0 + fi * 6.0), 0.61)).g;
			float h = ridge * (1.55 - 0.75 * fi) * (smoothstep(0.25, 0.85, h1) * 0.85 + h2 * 0.35 - 0.12);
			c = mix(c, mix(haze, ridge_col, 0.32 + 0.34 * fi), smoothstep(0.003, -0.003, d.y - h) * step(0.001, ridge) * smoothstep(-0.10, 0.0, d.y + 0.03));
		}
	}
	ALBEDO = c;
}
"""

const GROUND := """
shader_type spatial;
render_mode unshaded;
#air
uniform vec2 off = vec2(0.0);
uniform vec4 shape = vec4(6.0, 0.0, -1.0, 4.0);   // amp, sea, bias, cap
uniform int kind = 1;
uniform vec3 sun_dir = vec3(0.0, 0.4, -0.9);
varying vec2 wp;
varying float hh;
varying vec3 vp;
float height(vec2 p) {
	float a = textureLod(noise, p * 3.0 / 1024.0, 0.0).r;
	float b = textureLod(noise, p * 8.0 / 1024.0 + 0.31, 0.0).r;
	return min((a * 0.72 + b * 0.28 - 0.5) * 2.0 * shape.x + shape.z, shape.w);
}
void vertex() {
	wp = VERTEX.xz + off;
	hh = height(wp);
	VERTEX.y = max(hh, shape.y - 0.4);
	vp = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 rel = (INV_VIEW_MATRIX * vec4(vp, 0.0)).xyz;
	float dist = length(rel);
	vec3 d = rel / dist;
	vec3 n = normalize(cross(dFdy(rel), dFdx(rel)));
	n *= sign(n.y);
	vec2 t = texture(noise, wp * 20.0 / 1024.0).rg;
	vec2 t2 = texture(noise, wp * 96.0 / 1024.0).rg;
	float near = smoothstep(90.0, 15.0, dist);
	float wet = hh - shape.y;
	vec3 col;
	vec3 glow = vec3(0.0);
	float shine = 0.0;
	if (kind == 1) {
		// Sand, and a clear warm sea over it.
		vec3 sand = mix(vec3(0.66, 0.47, 0.27), vec3(0.86, 0.68, 0.43), t.g * 0.8 + t2.g * 0.25 * near);
		sand *= 1.0 - 0.10 * near * smoothstep(0.4, 0.6, sin((wp.y + t.r * 9.0) * 2.4) * 0.5 + 0.5);
		sand *= mix(0.62, 1.0, smoothstep(0.05, 0.55, wet));
		float deep = -wet + (t.r - 0.5) * 0.8;
		vec3 sea = mix(vec3(0.10, 0.62, 0.58), vec3(0.015, 0.26, 0.42), smoothstep(0.1, 3.4, deep));
		sea = mix(sand * vec3(0.55, 0.85, 0.80), sea, smoothstep(0.0, 0.9, deep));
		float r1 = texture(noise, wp * 28.0 / 1024.0 + vec2(TIME * 0.020, TIME * 0.008)).g;
		float r2 = texture(noise, wp * 36.0 / 1024.0 - vec2(TIME * 0.012, TIME * 0.022)).g;
		float net = pow(1.0 - min(abs(r1 - r2) * 4.0, 1.0), 4.0);
		sea += vec3(0.30, 0.55, 0.50) * net * (0.10 + 0.32 * near) * smoothstep(3.0, 0.2, deep);
		float line = abs(deep - 0.22 - 0.16 * sin(TIME * 0.9 + t.r * 7.0));
		float foam = smoothstep(0.07, 0.01, line - t2.g * 0.05) * (0.35 + 0.65 * t2.r) * (0.4 + 0.6 * near);
		float in_ = smoothstep(-0.03, 0.05, deep);
		col = mix(sand, mix(sea, vec3(0.95), clamp(foam, 0.0, 1.0) * 0.85), in_);
		n = normalize(vec3((r1 - 0.5) * 0.35, 1.0, (r2 - 0.5) * 0.35) * vec3(in_, 1.0, in_) + n * (1.0 - in_));
		shine = in_;
	} else if (kind == 2) {
		// Snow: blue in the hollows, bare rock on the steep parts, a frozen river.
		col = mix(vec3(0.50, 0.63, 0.86), vec3(0.93, 0.96, 1.0), smoothstep(0.25, 0.65, t.r * 0.6 + t2.g * 0.25 + (hh - shape.z) * 0.03));
		col += vec3(1.0) * step(0.80, t2.g) * near * 0.12;
		col = mix(col, vec3(0.20, 0.23, 0.29) * (0.6 + 0.8 * t2.r), smoothstep(0.86, 0.72, n.y + (t.g - 0.5) * 0.2));
		float ice = smoothstep(0.5, 0.0, wet);
		vec3 blue = mix(vec3(0.16, 0.42, 0.62), vec3(0.42, 0.72, 0.88), t.g) + vec3(0.5) * smoothstep(0.02, 0.0, abs(t2.r - 0.5)) * near;
		col = mix(col, blue, ice);
		n = normalize(mix(n, vec3(0.0, 1.0, 0.0), ice));
		shine = ice * 0.7;
	} else if (kind == 3) {
		// Jungle floor: a carpet of greens, a slow river with light on it.
		col = mix(vec3(0.030, 0.090, 0.018), vec3(0.115, 0.250, 0.040), t.g * 0.7 + t2.g * 0.45);
		col = mix(col, vec3(0.16, 0.105, 0.05), smoothstep(0.60, 0.75, t.r) * 0.7);
		float in_ = smoothstep(0.35, 0.0, wet + (t2.r - 0.5) * 0.3);
		float r1 = texture(noise, wp * 30.0 / 1024.0 + vec2(TIME * 0.015, TIME * 0.02)).g;
		col = mix(col, mix(vec3(0.03, 0.20, 0.17), vec3(0.07, 0.34, 0.26), r1), in_);
		col += vec3(0.7, 0.8, 0.7) * smoothstep(0.10, 0.0, abs(wet - 0.05 - 0.1 * r1)) * 0.35;
		n = normalize(mix(n, vec3((r1 - 0.5) * 0.4, 1.0, 0.0), in_));
		shine = in_ * 0.8;
	} else if (kind == 4) {
		// Red desert: ripples in the sand, layers on every slope.
		col = mix(vec3(0.52, 0.215, 0.10), vec3(0.78, 0.40, 0.20), t.g * 0.7 + t2.g * 0.35);
		col *= 1.0 - 0.14 * near * (sin((wp.x + wp.y * 0.4 + t.r * 12.0) * 1.7) * 0.5 + 0.5);
		float lay = sin(hh * 2.6 + t.r * 3.0) * 0.5 + 0.5;
		col = mix(col, mix(vec3(0.40, 0.12, 0.07), vec3(0.72, 0.34, 0.18), lay), smoothstep(0.95, 0.80, n.y));
	} else if (kind == 5) {
		// Sea floor: pale sand, weed, the light net of the waves.
		col = mix(vec3(0.34, 0.42, 0.36), vec3(0.66, 0.68, 0.52), t.g * 0.8 + t2.g * 0.2);
		col = mix(col, vec3(0.06, 0.20, 0.15), smoothstep(0.52, 0.70, t.r) * 0.8);
		float r1 = texture(noise, wp * 24.0 / 1024.0 + vec2(TIME * 0.018, 0.0)).g;
		float r2 = texture(noise, wp * 30.0 / 1024.0 - vec2(0.0, TIME * 0.020)).g;
		glow = key * pow(1.0 - min(abs(r1 - r2) * 4.0, 1.0), 4.0) * 0.30;
	} else {
		// Black crust with fire in the cracks, and lakes of lava.
		float crack = smoothstep(0.045, 0.0, abs(t.r - 0.5)) + smoothstep(0.03, 0.0, abs(t2.r - 0.5)) * 0.5 * near;
		col = mix(vec3(0.020, 0.016, 0.020), vec3(0.085, 0.066, 0.070), t2.g * 0.8);
		float pulse = 0.65 + 0.35 * sin(TIME * 1.2 + t.g * 12.0);
		glow = vec3(1.0, 0.16, 0.015) * crack * pulse * smoothstep(3.5, 0.0, wet) * 1.1;
		float in_ = smoothstep(0.25, -0.05, wet + (t2.g - 0.5) * 0.5);
		float f1 = texture(noise, wp * 14.0 / 1024.0 + vec2(TIME * 0.006, TIME * 0.009)).r;
		float f2 = texture(noise, wp * 40.0 / 1024.0 - vec2(TIME * 0.010, 0.0)).g;
		vec3 lava = mix(vec3(0.30, 0.018, 0.004), vec3(1.0, 0.24, 0.02), smoothstep(0.35, 0.62, f1 * 0.6 + f2 * 0.4));
		lava = mix(lava, vec3(1.0, 0.72, 0.22), smoothstep(0.62, 0.78, f1 * 0.5 + f2 * 0.5));
		col = mix(col, vec3(0.0), in_);
		glow = mix(glow, lava * 1.15, in_) + vec3(1.0, 0.45, 0.10) * smoothstep(0.35, 0.0, abs(wet)) * 0.5;
	}
	col *= haze * 0.42 + key * max(dot(n, sun_dir) * 0.55 + 0.35, 0.05);
	if (shine > 0.0) {
		vec3 r = reflect(d, n);
		float f = pow(1.0 - max(dot(-d, n), 0.0), 4.0);
		col = mix(col, air(vec3(r.x, abs(r.y), r.z)), (0.05 + 0.60 * f) * shine);
		col += key * pow(max(dot(r, sun_dir), 0.0), 60.0) * shine * 0.9;
	}
	col += glow;
	ALBEDO = mix(col, air(vec3(d.x, max(d.y, -0.06), d.z)), 1.0 - exp(-dist * fog));
}
"""

## Everything that stands about. Colour alpha: 0 plain, 0.2 leaves, 0.4 rock, 0.6 falling water, 0.8 weed, 1 shines.
const LAND := """
shader_type spatial;
render_mode unshaded;
#air
uniform vec3 sun_dir = vec3(0.0, 0.4, -0.9);
uniform vec3 light_dir = vec3(-0.62, 0.62, 0.48);      // the sun stands ahead, but what we pass is lit on our side
uniform float now = 0.0;
uniform float under = 0.0;
uniform float cracks = 0.0;                             // fire in the rocks (lava)
varying vec3 wpos;
varying float mat;
varying float age;
void vertex() {
	mat = COLOR.a;
	wpos = VERTEX;
	age = mod(now - INSTANCE_CUSTOM.x + 256.0, 256.0);
	float ph = INSTANCE_CUSTOM.y * 6.28 + TIME;
	if (abs(mat - 0.2) < 0.05) {
		VERTEX.xz += vec2(sin(ph * 1.3 + VERTEX.y * 0.4), cos(ph * 1.1 + VERTEX.x * 0.5)) * 0.018 * VERTEX.y * 0.6;
	} else if (abs(mat - 0.8) < 0.05) {
		VERTEX.xz += vec2(sin(ph + VERTEX.y * 0.45), cos(ph * 0.8 + VERTEX.y * 0.4)) * 0.07 * VERTEX.y;
	}
	COLOR.rgb *= COLOR.rgb;      // stored as square roots (8 bits)
}
void fragment() {
	vec3 rel = (INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz;
	float dist = length(rel);
	vec3 d = rel / dist;
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 col = COLOR.rgb;
	float m = mat;
	vec3 fire = vec3(0.0);
	if (abs(m - 0.4) < 0.05) {
		vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float g = texture(noise, vec2(fract((w.x + w.z) * 0.03125), fract(w.y * 0.03125))).r;
		float g2 = texture(noise, vec2(fract((w.x - w.z) * 0.125), fract(w.y * 0.125))).g;
		col *= 0.55 + 0.55 * g + 0.40 * g2;
		if (cracks > 0.0) {
			float g3 = texture(noise, vec2(fract((w.x + w.z) * 0.0625), fract((w.y + w.x * 0.3) * 0.0625))).r;
			fire = vec3(1.0, 0.17, 0.015) * smoothstep(0.035, 0.0, abs(g3 - 0.5)) * smoothstep(0.42, 0.60, g) * (0.7 + 0.3 * sin(TIME * 1.4 + w.y)) * cracks * smoothstep(120.0, 45.0, dist);
		}
	}
	vec3 lit = col * (haze * (0.34 + 0.20 * n.y) + top * 0.10 + key * max(dot(n, light_dir) * 0.80 + 0.22, 0.0));
	if (abs(m - 0.2) < 0.05) lit += col * key * pow(max(dot(d, sun_dir), 0.0), 3.0) * 0.6;      // sun through the leaves
	lit += haze * pow(1.0 - max(dot(-d, n), 0.0), 4.0) * 0.10;
	if (abs(m - 0.6) < 0.05) {
		float s = texture(noise, vec2(wpos.x * 0.11, wpos.y * 0.035 + TIME * 0.42)).g;
		lit = (haze * 0.5 + key * 0.45) * mix(col * 0.55, vec3(1.0), smoothstep(0.42, 0.66, s));
	} else if (m > 0.9) {
		lit = col * (0.55 + 0.75 * max(dot(-d, n), 0.0)) * (1.15 + 0.2 * sin(TIME * 2.0 + wpos.y));
	} else if (under > 0.0) {
		vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float r1 = texture(noise, fract(w.xz * 0.0234) + vec2(TIME * 0.018, 0.0)).g;
		float r2 = texture(noise, fract(w.xz * 0.0293) - vec2(0.0, TIME * 0.02)).g;
		lit += col * key * pow(1.0 - min(abs(r1 - r2) * 4.0, 1.0), 4.0) * max(n.y, 0.0) * under;
	}
	lit += fire;
	float f = 1.0 - exp(-dist * fog * (m > 0.9 ? 0.6 : 1.0));
	f = max(f, 1.0 - smoothstep(0.0, 1.6, age));      // comes out of the haze, never pops up
	ALBEDO = mix(lit, air(vec3(d.x, max(d.y, -0.06), d.z)), f);
}
"""

static var _shapes := {}      # name -> ArrayMesh, once per game start
static var _raw := {}         # the unpacked file: {"head", "p", "n", "c"}

var engine
var place := ""
var skull := 0                # 0 = Classic, 1-3 = Skull Mode's moods
var base_y := 0.0             # height of the ground's zero line
var clock := 0.0
var rng := RandomNumberGenerator.new()
var mats: Array = []          # the materials that share the sky colours
var sky_mat: ShaderMaterial
var ground_mat: ShaderMaterial
var land_mat: ShaderMaterial
var ground: MeshInstance3D
var layers: Array = []        # {"mm", "node", "spec", "at", "spots": PackedVector4Array (x, z, radius, top)}
var arches: MultiMeshInstance3D
var has_arch := false
var arch_i := 0
var arch_last := -100
var arch_at: Array = []       # where the gates stand (metres), for the picture tool
var weather: CPUParticles3D
var height_px: PackedByteArray
var warm: Array = []          # shapes to unpack before the ball gets there (one a frame)
var warm_draw: Node3D
var warm_n := 0

func setup(e, dot_mat: StandardMaterial3D) -> void:
	engine = e
	rng.seed = 77
	sky_mat = _mat(SKY)
	ground_mat = _mat(GROUND)
	land_mat = _mat(LAND)
	var img := Look.noise().get_image()
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGB8)
	height_px = img.get_data()
	ground = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE * GRID * 72.0
	pm.subdivide_width = 71
	pm.subdivide_depth = 71
	ground.mesh = pm
	ground.material_override = ground_mat
	ground.extra_cull_margin = 16384.0
	ground.visible = false
	add_child(ground)
	arches = _pool(null, 12)
	weather = CPUParticles3D.new()
	weather.local_coords = false
	weather.emitting = false
	weather.visible = false
	weather.amount = 60
	weather.lifetime = 2.2
	weather.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	weather.emission_box_extents = Vector3(17, 9, 17)
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.2
	q.material = dot_mat
	weather.mesh = q
	add_child(weather)
	# The graphics chip prepares a shader when it first draws with it: a speck of ground and of scenery is drawn
	# in the first frames, so nothing stops the picture at the first portal.
	warm_draw = Node3D.new()
	add_child(warm_draw)
	for m in [ground_mat, land_mat, sky_mat]:
		var mi := MeshInstance3D.new()
		var tri := PlaneMesh.new()
		tri.size = Vector2.ONE * 0.01
		mi.mesh = tri
		mi.material_override = m
		if m == sky_mat:
			mi.rotation.x = PI      # (it is seen from inside: turn the speck over)
		mi.extra_cull_margin = 16384.0
		warm_draw.add_child(mi)

func _mat(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Look.shader(code)
	m.set_shader_parameter("noise", Look.noise())
	mats.append(m)
	return m

func _pool(mesh: Mesh, n: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = n
	mm.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = land_mat
	node.extra_cull_margin = 16384.0
	add_child(node)
	return node

# ---------- shapes ----------

static func _open() -> void:
	if not _raw.is_empty():
		return
	var b := FileAccess.get_file_as_bytes(PARTS)
	if b.size() < 8:
		push_error("Ball Run: %s is missing" % PARTS)
		_raw = {"head": {}}
		return
	var k := b.decode_u32(4)
	var js: Dictionary = JSON.parse_string(b.slice(8, 8 + k).get_string_from_utf8())
	var n := int(js.n)
	var raw := b.slice(8 + k).decompress(int(js.raw), FileAccess.COMPRESSION_GZIP)
	_raw = {"head": js.m, "p": raw.slice(0, n * 12).to_vector3_array(), "n": raw.slice(n * 12, n * 24).to_vector3_array(), "c": raw.slice(n * 24)}

static func shape(name_: String) -> ArrayMesh:
	if _shapes.has(name_):
		return _shapes[name_]
	_open()
	var m := ArrayMesh.new()
	if (_raw.head as Dictionary).has(name_):
		var at := int(_raw.head[name_][0])
		var n := int(_raw.head[name_][1])
		var c := PackedColorArray()
		c.resize(n)
		var src: PackedByteArray = _raw.c
		for i in n:
			var j := (at + i) * 4
			c[i] = Color8(src[j], src[j + 1], src[j + 2], src[j + 3])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = (_raw.p as PackedVector3Array).slice(at, at + n)
		arr[Mesh.ARRAY_NORMAL] = (_raw.n as PackedVector3Array).slice(at, at + n)
		arr[Mesh.ARRAY_COLOR] = c
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_shapes[name_] = m
	return m

## Gets the shapes of a place ready, one a frame, while the ball is still in the level before it.
func prepare(p: String) -> void:
	if p == "" or p == place:
		return
	for t in PLACES[p].things:
		if not _shapes.has(t[0]) and not warm.has(t[0]):
			warm.append(t[0])
	var a := str(PLACES[p].get("arch", ""))
	if a != "" and not _shapes.has(a) and not warm.has(a):
		warm.append(a)

# ---------- the place ----------

func mood(p: String) -> Dictionary:
	var src: Dictionary = PLACES[p]
	var m := {}
	for k in Look.MOOD_COLORS:
		var hex: String = src[k] if skull == 0 else SKULL[skull - 1][k]
		var c := Color(hex).srgb_to_linear()
		m[k] = Vector3(c.r, c.g, c.b)
	for k in Look.MOOD_NUMBERS:
		m[k] = 0.0
	m["fog"] = float(src.fog) * (1.0 if skull == 0 else float(SKULL[skull - 1].fog_k))
	return m

static func lin3(hex: String) -> Vector3:
	var c := Color(hex).srgb_to_linear()
	return Vector3(c.r, c.g, c.b)

func apply(m: Dictionary) -> void:
	for x in mats:
		for k in ["top", "haze", "low", "key", "fog"]:
			x.set_shader_parameter(k, m[k])

## Shows place `p` ("" = none, the city is back) with its ground at the height of level `lv`.
func enter(p: String, y: float) -> void:
	for l in layers:
		l.node.queue_free()
	layers.clear()
	place = p
	arch_i = 0
	arch_last = -100
	arch_at.clear()
	arches.multimesh.visible_instance_count = 0
	weather.emitting = false
	weather.visible = false
	ground.visible = false
	if p == "":
		return
	var src: Dictionary = PLACES[p]
	base_y = y - float(src.y)
	var sd := Vector3(-0.38, float(src.sun[0]), -0.82).normalized()
	for x in mats:
		x.set_shader_parameter("sun_dir", sd)
	sky_mat.set_shader_parameter("cloud", mood(p).cloud)
	sky_mat.set_shader_parameter("clouds", src.clouds)
	sky_mat.set_shader_parameter("sun", float(src.sun[1]) * (1.0 if skull == 0 else 0.25))
	sky_mat.set_shader_parameter("night", 0.0 if skull == 0 else 1.0)
	sky_mat.set_shader_parameter("ridge", src.ridge[0])
	sky_mat.set_shader_parameter("ridge_col", lin3(src.ridge[1]) * (1.0 if skull == 0 else 0.12))
	sky_mat.set_shader_parameter("kind", src.sky)
	land_mat.set_shader_parameter("cracks", 1.0 if p == "lava" else 0.0)
	land_mat.set_shader_parameter("under", 0.55 if int(src.sky) == 1 else 0.0)
	apply(mood(p))
	if int(src.ground) > 0:
		ground.visible = true
		ground_mat.set_shader_parameter("kind", src.ground)
		ground_mat.set_shader_parameter("shape", Vector4(src.amp, src.sea, src.bias, src.cap))
	for t in src.things:
		var most := clampi(int(ceil(float(t[1]) * 9.0)), 3, 90)   # nine stretches of road stand at a time
		var node := _pool(shape(t[0]), most)
		var sp := PackedVector4Array()
		sp.resize(most)
		layers.append({"mm": node.multimesh, "node": node, "spec": t, "at": 0, "spots": sp})
	has_arch = src.has("arch")
	arches.visible = has_arch
	if has_arch:
		arches.multimesh.mesh = shape(src.arch)
	_set_weather(src.weather)

func _set_weather(w: Array) -> void:
	if int(w[1]) == 0:
		return
	weather.amount = int(w[1])
	weather.direction = Vector3(0.2, -1, 0)
	weather.spread = 25.0
	weather.gravity = Vector3.ZERO
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.8, 1.0])
	var c := Color(1, 1, 1)
	var v := Vector2(1.0, 2.0)
	var s := Vector2(0.3, 0.8)
	match str(w[0]):
		"snow":
			c = Color(0.9, 0.95, 1.0, 0.8)
			v = Vector2(1.5, 3.5)
			s = Vector2(0.35, 0.95)
		"pollen":
			c = Color(1.0, 0.95, 0.5, 0.55)
			weather.direction = Vector3(0.3, 0.3, 0)
			weather.spread = 90.0
			v = Vector2(0.2, 0.8)
			s = Vector2(0.25, 0.6)
		"dust":
			c = Color(1.0, 0.72, 0.45, 0.30)
			weather.direction = Vector3(1, 0.05, 0)
			v = Vector2(3.0, 6.0)
			s = Vector2(0.3, 0.9)
		"bubbles":
			c = Color(0.6, 0.95, 1.0, 0.6)
			weather.direction = Vector3(0, 1, 0)
			weather.spread = 12.0
			v = Vector2(1.0, 2.6)
			s = Vector2(0.3, 1.1)
		"embers":
			c = Color(1.0, 0.42, 0.08, 1.0)
			weather.direction = Vector3(0.3, 1, 0)
			v = Vector2(1.0, 3.0)
			s = Vector2(0.25, 0.7)
		"stars":
			c = Color(0.8, 0.75, 1.0, 0.8)
			weather.spread = 180.0
			v = Vector2(0.0, 0.3)
			s = Vector2(0.15, 0.45)
	if skull > 0:
		c = c.lerp(Color(0.5, 1.0, 0.5, c.a), 0.4)
	var off := Color(c.r, c.g, c.b, 0.0)
	g.colors = PackedColorArray([off, c, c, off])
	weather.color_ramp = g
	weather.initial_velocity_min = v.x
	weather.initial_velocity_max = v.y
	weather.scale_amount_min = s.x
	weather.scale_amount_max = s.y
	weather.visible = true
	weather.emitting = true

# ---------- ground ----------

func _noise(u: float, v: float) -> float:
	var x := fposmod(u, 1.0) * 128.0 - 0.5
	var y := fposmod(v, 1.0) * 128.0 - 0.5
	var x0 := int(floor(x))
	var y0 := int(floor(y))
	var fx := x - x0
	var fy := y - y0
	var a := float(height_px[((y0 & 127) * 128 + (x0 & 127)) * 3])
	var b := float(height_px[((y0 & 127) * 128 + ((x0 + 1) & 127)) * 3])
	var c := float(height_px[(((y0 + 1) & 127) * 128 + (x0 & 127)) * 3])
	var d := float(height_px[(((y0 + 1) & 127) * 128 + ((x0 + 1) & 127)) * 3])
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy) / 255.0

## Height of the ground over its zero line at world (x, z): the same sum as in the GROUND shader.
func height_at(x: float, z: float) -> float:
	var src: Dictionary = PLACES[place]
	if int(src.ground) == 0:
		return 0.0
	var a := _noise(x * 3.0 / WRAP, z * 3.0 / WRAP)
	var b := _noise(x * 8.0 / WRAP + 0.31, z * 8.0 / WRAP + 0.31)
	return minf((a * 0.72 + b * 0.28 - 0.5) * 2.0 * float(src.amp) + float(src.bias), float(src.cap))

# ---------- scenery ----------

## Nothing may stand in the road: metres from (x, z) to the nearest road that is laid (up to `r`: closer = true).
func _near_road(x: float, z: float, r: float) -> bool:
	var i := 0
	var r2 := r * r
	while i < engine.pts.size():
		var p: Vector3 = engine.pts[i]
		var dx := p.x - x
		var dz := p.z - z
		if dx * dx + dz * dz < r2:
			return true
		i += 3
	return false

## Scenery beside the stretch of road whose middle is sample `mid`; `old` = it stands there already (no fading in).
func fill(mid: int, old: bool) -> void:
	if place == "" or mid < 0 or mid >= engine.pts.size():
		return
	var p: Vector3 = engine.pts[mid]
	var f: Vector3 = engine.fwds[mid]
	var flat := Vector3(f.x, 0, f.z)
	if flat.length() < 0.2:
		return
	flat = flat.normalized()
	var side := flat.cross(Vector3.UP)
	var tall := float(PLACES[place].get("tall", 1.0))
	var sea := float(PLACES[place].sea)
	for l in layers:
		var t: Array = l.spec
		var n := int(t[1]) + (1 if rng.randf() < fmod(float(t[1]), 1.0) else 0)
		for k in n:
			var sgn := 1.0 if rng.randf() < 0.5 else -1.0
			var size := lerpf(t[4], t[5], rng.randf() ** 1.4)
			var r := float(t[7]) * size
			# More of it near the road than far off.
			var lat := lerpf(float(t[2]), float(t[3]), rng.randf() ** 1.6) + minf(r, 30.0)
			var x := p.x + side.x * sgn * lat + flat.x * rng.randf_range(-14.0, 14.0)
			var z := p.z + side.z * sgn * lat + flat.z * rng.randf_range(-14.0, 14.0)
			if _near_road(x, z, r + 3.6):
				continue
			var y := 0.0
			var turn := rng.randf() * TAU
			var b := Basis.IDENTITY
			var top := 0.0
			if str(t[6]) == "air":
				y = p.y + float(t[8]) + rng.randf_range(-3.0, 13.0) + (rng.randf() * 26.0 if place == "space" else 0.0)
				if place == "space":
					b = Basis.from_euler(Vector3(rng.randf_range(-0.5, 0.5), turn, rng.randf_range(-0.5, 0.5)))
				else:
					b = Basis(Vector3.UP, atan2(flat.x, flat.z) + (rng.randf_range(-0.5, 0.5) if place == "reef" else turn))
				b = b.scaled_local(Vector3.ONE * size)
				top = y + size * 6.0
			else:
				var h := height_at(x, z)
				var wet := h < sea + 0.15
				if (str(t[6]) == "land" and (wet or h < sea + 0.4)) or (str(t[6]) == "sea" and h > sea - 1.6):
					continue
				y = base_y + maxf(h, sea) - float(t[8]) * (size if size < 8.0 else 1.5)
				var tl := tall * rng.randf_range(0.85, 1.2) if size > 8.0 else rng.randf_range(0.9, 1.12)
				# A waterfall, a statue, a shrine look at the road.
				if t[0] in ["waterfall", "lava_fall", "statue"]:
					turn = atan2(-side.x * sgn, -side.z * sgn) + rng.randf_range(-0.35, 0.35)
				b = Basis(Vector3.UP, turn).scaled_local(Vector3(size, size * tl, size))
				top = y + size * tl * (1.1 if size > 8.0 else 12.0)
			var i: int = l.at
			var mm: MultiMesh = l.mm
			mm.set_instance_transform(i, Transform3D(b, Vector3(x, y, z)))
			var v := rng.randf_range(0.90, 1.06)
			mm.set_instance_color(i, Color(v * rng.randf_range(0.97, 1.03), v, v * rng.randf_range(0.96, 1.04)))
			mm.set_instance_custom_data(i, Color(fposmod(clock - (20.0 if old else 0.0), 256.0), rng.randf(), 0, 0))
			l.spots[i] = Vector4(x, z, r, top)
			l.at = (i + 1) % mm.instance_count
			mm.visible_instance_count = maxi(mm.visible_instance_count, l.at if l.at > 0 else mm.instance_count)
	_arch(mid, old)

## Takes away what the road, laid later, now runs through (samples i0..i1).
func clear(i0: int, i1: int) -> void:
	if place == "":
		return
	i0 = maxi(i0, 0)
	i1 = mini(i1, engine.pts.size() - 1)
	if i1 <= i0:
		return
	var mid: Vector3 = engine.pts[(i0 + i1) / 2]
	for l in layers:
		var mm: MultiMesh = l.mm
		for k in mm.visible_instance_count:
			var s: Vector4 = l.spots[k]
			if s.z <= 0.0 or absf(s.x - mid.x) > s.z + 34.0 or absf(s.y - mid.z) > s.z + 34.0:
				continue
			for i in range(i0, i1 + 1, 2):
				var p: Vector3 = engine.pts[i]
				if Vector2(p.x - s.x, p.z - s.y).length() < s.z + 3.0 and p.y < s.w + 3.0:
					mm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -9999.0, 0)))
					l.spots[k] = Vector4.ZERO
					break

## A gate of rock (ice, coral) over a level stretch of road, now and then.
func _arch(mid: int, old: bool) -> void:
	if not has_arch:
		return
	var g: int = engine.s0 + mid
	if g - arch_last < 60 or rng.randf() < 0.25:
		return
	for i in range(mid - 9, mid + 10):
		if i < 0 or i >= engine.pts.size() or (engine.ups[i] as Vector3).y < 0.86 or engine.bare[i] != 0 or engine.kinds[i] != engine.SURF or absf((engine.fwds[i] as Vector3).y) > 0.22:
			return
	# Not over a gold arch, and no other stretch of road near its legs.
	var lev := fposmod(float(g) - 8.0, engine.ZONE_LEN)
	if lev < 26.0 or lev > engine.ZONE_LEN - 26.0:
		return
	var p: Vector3 = engine.pts[mid]
	for i in range(0, engine.pts.size(), 3):
		var q: Vector3 = engine.pts[i]
		var dd := Vector2(q.x - p.x, q.z - p.z).length()
		if absi(i - mid) > 24 and dd < 20.0:
			return
	arch_last = g
	arch_at.append(g)
	var f: Vector3 = engine.fwds[mid]
	var b := Basis(Vector3.UP, atan2(-f.x, -f.z))
	var mm := arches.multimesh
	mm.set_instance_transform(arch_i, Transform3D(b.scaled_local(Vector3(1.0, 1.0, rng.randf_range(0.9, 1.7))), p))
	mm.set_instance_color(arch_i, Color.WHITE)
	mm.set_instance_custom_data(arch_i, Color(fposmod(clock - (20.0 if old else 0.0), 256.0), 0, 0, 0))
	arch_i = (arch_i + 1) % mm.instance_count
	mm.visible_instance_count = maxi(mm.visible_instance_count, arch_i if arch_i > 0 else mm.instance_count)

# ---------- per frame ----------

func tick(dt: float, cam: Transform3D, ball: Vector3, fwd: Vector3) -> void:
	clock += dt
	if warm_draw != null:
		warm_n += 1
		warm_draw.global_position = cam.origin - cam.basis.z * 3.0
		if warm_n > 12:
			warm_draw.queue_free()
			warm_draw = null
	if not warm.is_empty():
		shape(warm.pop_front())
	if place == "":
		return
	land_mat.set_shader_parameter("now", fposmod(clock, 256.0))
	if ground.visible:
		var gx := snappedf(cam.origin.x, GRID)
		var gz := snappedf(cam.origin.z, GRID)
		ground.global_position = Vector3(gx, base_y, gz)
		ground_mat.set_shader_parameter("off", Vector2(fposmod(gx, WRAP), fposmod(gz, WRAP)))
	if weather.visible:
		weather.global_position = ball + fwd * 13.0 + Vector3(0, 3.0, 0)
