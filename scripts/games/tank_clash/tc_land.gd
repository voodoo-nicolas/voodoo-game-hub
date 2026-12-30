extends RefCounted

## Tank Clash's land, made in code (graphics pass 2026-12-30): meadow farmland, a dry golden steppe, pine
## highlands at dusk and Skull mode's neon night. Ground, grass, flowers, trees, rocks, a farm, fences,
## telegraph poles, far hills and mountains, sky. tank_clash_world.gd places the tanks and the camera; the
## engine never sees any of this: ground heights and what stops a shell stay its own.
##
## Cheap on purpose (Android, and the owner's Intel UHD 600 PC): one small noise picture feeds every shader,
## trees are leaf cards lit per corner, everything of one kind is one MultiMesh or one mesh.
## The tools at the top (Geo, shader, mat, sky, leaves, boulders) follow Amazonia's aa_land.gd.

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
	col += sun_color * (pow(s, 7.0) * 0.16 + pow(s, 90.0) * 0.5);
	col += sun_color * smoothstep(0.9990, 0.9996, s) * 5.0;
	if (!AT_CUBEMAP_PASS && h > 0.0) {
		if (stars > 0.0) {
			vec2 g = d.xz / (h + 0.3) * 60.0;
			float pick = h21(floor(g));
			float dotted = smoothstep(0.22, 0.0, length(fract(g) - 0.5));
			col += vec3(0.85, 0.9, 1.0) * step(0.97, pick) * dotted * (0.7 + 0.5 * sin(TIME * 2.0 + pick * 900.0)) * stars * smoothstep(0.03, 0.25, h);
		}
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

## The valley floor. Corner colours: r = bare earth, g = shade (trees, tanks), b = farmland, a = woodland floor.
## UV = metres from the middle of the dirt track, and along it.
const GROUND := """
shader_type spatial;
#light
uniform vec3 sun_v = vec3(1.0);       // weak chips: the ground works out its own light and the tanks' shadows
uniform vec3 sky_v = vec3(0.4);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec4 tank_a = vec4(9999.0);   // x, z, and the way its front looks
uniform vec4 tank_b = vec4(9999.0);
uniform vec4 grass_a : source_color;
uniform vec4 grass_b : source_color;
uniform vec4 dry : source_color;
uniform vec4 earth : source_color;
uniform vec4 crop_a : source_color;
uniform vec4 crop_b : source_color;
uniform vec4 stone : source_color;
uniform vec4 glow_col : source_color = vec4(0.5, 0.1, 1.0, 1.0);
uniform float glow = 0.0;
#noise
varying vec3 wp;
varying vec4 mask;
varying vec2 road;
varying vec3 wn;
float boxed(vec2 p, vec4 t) {
	vec2 q = p - t.xy;
	vec2 slide = -sun_dir.xz / max(sun_dir.y, 0.3);
	float d = 9.0;
	for (int i = 0; i < 3; i++) {
		float h = 0.15 + 0.6 * float(i);
		vec2 e = q - slide * h;
		e = abs(vec2(e.x * t.w - e.y * t.z, e.x * t.z + e.y * t.w)) - (i == 2 ? vec2(0.6, 0.8) : vec2(1.32, 1.72));
		d = min(d, length(max(e, vec2(0.0))));
	}
	return smoothstep(0.28, 0.0, d);
}
void vertex() { wn = NORMAL; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; mask = COLOR; road = UV; }
void fragment() {
	vec2 p = wp.xz;
	float big = tx(p * 0.013);
	vec3 ms = texture(noise_tex, p * 0.09).rgb;
	vec3 fs = texture(noise_tex, p.yx * 0.47).rgb;
	float fine = tx(p * 1.9);
	vec3 g = mix(grass_a.rgb, grass_b.rgb, smoothstep(0.36, 0.64, big + (ms.r - 0.5) * 0.7));
	g = mix(g, dry.rgb, smoothstep(0.54, 0.74, ms.r * 0.55 + tx(p * 0.031 + 0.3) * 0.5) * 0.75);
	g *= (0.55 + 0.9 * fs.r) * (0.72 + 0.56 * fine);
	// Fields far from the fight: strips of different crops with their rows.
	vec2 fp = vec2(p.x * 0.94 + p.y * 0.34, p.y * 0.94 - p.x * 0.34);
	vec2 id = floor(fp / vec2(46.0, 30.0));
	float kind = fract(sin(dot(id, vec2(12.9, 78.2))) * 43758.5);
	float rows = 0.5 + 0.5 * sin((kind > 0.5 ? fp.x : fp.y) * 4.2);
	vec3 crop = kind < 0.36 ? crop_a.rgb : (kind < 0.62 ? crop_b.rgb : (kind < 0.8 ? earth.rgb * 0.95 : g * 1.12));
	crop *= (0.74 + 0.36 * rows) * (0.65 + 0.7 * fs.r);
	g = mix(g, crop, smoothstep(0.35, 0.65, mask.b));
	g = mix(g, earth.rgb * vec3(0.62, 0.62, 0.5) * (0.6 + 0.8 * fs.r), smoothstep(0.2, 0.9, mask.a));
	// Bare earth: trodden round the tanks, on banks, and the track with two ruts and grass between them.
	vec3 e = earth.rgb * (0.55 + 0.6 * fs.r) * (0.75 + 0.5 * fine);
	e = mix(e, stone.rgb * (0.7 + 0.6 * fine), smoothstep(0.62, 0.72, tx(p * 0.83 + 0.2)) * 0.6);
	float bare = mask.r + (ms.r - 0.5) * 0.55 + (fs.r - 0.5) * 0.5;
	float side = abs(road.x + (ms.r - 0.5) * 0.7);
	float rut = smoothstep(0.42, 0.16, abs(side - 0.85));
	float lane = smoothstep(2.1, 1.2, side) * (0.62 + 0.38 * smoothstep(0.1, 0.5, side));
	bare = max(bare, lane + (fs.r - 0.5) * 0.7);
	vec3 col = mix(g, e, smoothstep(0.38, 0.62, bare));
	col *= 1.0 - 0.38 * rut;
	col *= 1.0 - mask.g;
	vec3 bump = vec3((ms.g - 0.5) * 0.5 + (fs.g - 0.5), 0.0, (ms.b - 0.5) * 0.5 + (fs.b - 0.5)) * 1.25;
	// Skull mode: contour lines of cold light over the dark ground.
	float line = smoothstep(0.06, 0.0, abs(fract(wp.y * 1.6 + ms.r * 0.8) - 0.5) - 0.01);
	vec3 cold = glow_col.rgb * glow * (line * 0.55 + smoothstep(0.56, 0.7, fs.r) * 0.12) * (1.0 - mask.g);
#ifdef CHEAP
	float sun = max(dot(normalize(wn + bump), sun_dir), 0.0) * (1.0 - max(boxed(p, tank_a), boxed(p, tank_b)));
	ALBEDO = col * (sun_v * sun + sky_v) + cold;
#else
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(bump, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = 0.95;
	EMISSION = cold;
#endif
}
"""

const GRASS := """
shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, shadows_disabled;
uniform vec3 light = vec3(1.0);   // what level ground gets here: the blades are lit like it
uniform float glow = 0.0;
uniform float push = 1.0;      // how hard the wind blows
uniform vec4 glow_col : source_color = vec4(0.16, 0.9, 1.0, 1.0);
varying float tip;
varying vec3 tint;
void vertex() {
	tip = UV.y;
	tint = mix(INSTANCE_CUSTOM.rgb, COLOR.rgb, UV.x);   // UV.x = 1: a flower head keeps its own colour
	vec3 at = MODEL_MATRIX[3].xyz;
	float d = distance(at, CAMERA_POSITION_WORLD);
	float gust = sin(TIME * 1.1 + at.x * 0.16 + at.z * 0.11) * 0.5 + 0.5;
	float sway = (sin(TIME * 2.7 + at.x * 1.7 + at.z * 1.3) * 0.05 + gust * 0.14) * push;
	VERTEX.x += sway * tip * tip;
	VERTEX.z += sway * 0.5 * tip * tip;
	VERTEX = mix(at, VERTEX, 1.0 - smoothstep(48.0, 66.0, d));   // far tufts sink away: the ground has their colour
}
void fragment() {
	ALBEDO = tint * light * mix(0.5, 1.45, tip) + glow_col.rgb * glow * tip * tip;
}
"""

## Crowns of leaf cards, lit per corner, no real lights. UV.x > 1.5 = trunk.
const CANOPY := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform sampler2D leaf_tex : filter_linear_mipmap, repeat_disable;
uniform vec4 sun_col : source_color;
uniform vec4 sky_col : source_color;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec4 wood : source_color = vec4(0.45, 0.38, 0.3, 1.0);
uniform vec4 glow_col : source_color = vec4(0.4, 0.1, 1.0, 1.0);
uniform float glow = 0.0;
varying vec3 lit;
void vertex() {
	vec3 n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float d = max(dot(n, sun_dir) * 0.7 + 0.3, 0.0);
	float open = clamp(n.y * 0.5 + 0.5, 0.0, 1.0);
	lit = sun_col.rgb * d * (0.4 + 0.6 * open) + sky_col.rgb * (0.14 + 0.4 * open);
	lit *= mix(0.2, 1.05, COLOR.a);
	vec3 look = normalize((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD);
	lit += sun_col.rgb * pow(max(dot(look, sun_dir), 0.0), 5.0) * 0.55 * COLOR.a;
	lit += glow_col.rgb * glow * pow(open, 3.0);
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

## Rock: worn beds, cracks, moss where it lies flat. `joints`: laid stone (the old towers).
const ROCK := """
shader_type spatial;
render_mode diffuse_lambert;
uniform vec4 base : source_color;
uniform vec4 moss : source_color = vec4(0.33, 0.48, 0.2, 1.0);
uniform vec4 foot : source_color = vec4(0.4, 0.3, 0.2, 1.0);
uniform float moss_amt = 1.0;
uniform float size = 1.0;
uniform float joints = 0.0;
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
	vec3 fz = texture(noise_tex, q.xy * 0.62).rgb;
	vec3 fy = texture(noise_tex, q.xz * 0.62).rgb;
	float fine = fx.r * b.x + fy.r * b.y + fz.r * b.z;
	float bed = sin(q.y * 3.4 + n * 9.0) * 0.5 + 0.5;
	float crack = smoothstep(0.03, 0.0, abs(n - 0.47)) * (1.0 - b.y);
	vec3 col = base.rgb * (0.5 + 0.95 * fine) * (0.8 + 0.3 * bed);
	col = mix(col, col * vec3(1.14, 0.95, 0.76), smoothstep(0.5, 0.7, n));
	if (joints > 0.0) {
		float row = wp.y / joints;
		float around = atan(wn.x, wn.z) * 2.6;
		float along = around / (joints * 1.9) + 0.5 * mod(floor(row), 2.0);
		float gap = max(smoothstep(0.42, 0.5, abs(fract(row) - 0.5)), smoothstep(0.45, 0.5, abs(fract(along) - 0.5)));
		float each = fract(sin(dot(vec2(floor(row), floor(along)), vec2(12.98, 78.23))) * 43758.5);
		col *= (0.8 + 0.4 * each) * (1.0 - 0.55 * gap * (1.0 - b.y));
		crack = 0.0;
	}
	col *= 1.0 - 0.6 * crack;
	float top = smoothstep(0.5, 0.85, wn.y + (n - 0.5) * 0.9);
	col = mix(col, moss.rgb * (0.45 + 1.0 * fine), clamp(top * moss_amt, 0.0, 0.9));
	vec3 nw = wn + (vec3(0.0, fx.b - 0.5, fx.g - 0.5) * b.x + vec3(fy.g - 0.5, 0.0, fy.b - 0.5) * b.y + vec3(fz.g - 0.5, fz.b - 0.5, 0.0) * b.z) * 2.2;
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ALBEDO = mix(col, foot.rgb * (0.5 + fine), COLOR.r * 0.7);
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
	EMISSION = glow_col.rgb * glow * (crack * 2.4 + 0.04);
}
"""

## Houses, fences, poles, bales, logs: colour in the corners, weathered by the noise picture.
const PROP := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform float glow = 0.0;      // lit windows (corner alpha 0)
#noise
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = VERTEX; wn = abs(NORMAL); }
void fragment() {
	vec2 q = wn.y > 0.7 ? wp.xz : (wn.x > wn.z ? wp.zy : wp.xy);
	float n = tx(q * vec2(0.21, 0.13));
	float f = tx(q * 0.9);
	ALBEDO = COLOR.rgb * (0.55 + 0.55 * n + 0.4 * f);
	ROUGHNESS = 0.95;
	EMISSION = (1.0 - COLOR.a) * vec3(1.0, 0.62, 0.22) * glow;
}
"""

## Far mountains: one band of faces with made-up relief from the slope of the noise picture.
const RIDGE := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 lit_col : source_color;
uniform vec4 shade_col : source_color;
uniform vec4 low : source_color;
uniform vec4 snow_col : source_color = vec4(1.0);
uniform float snow = 2.0;      // from this height up (0..1); 2 = none
uniform float side = 1.0;      // which way the light falls
uniform float tall = 1.0;
#noise
void fragment() {
	vec2 q = vec2(UV.x * 7.0 + UV2.y * 0.25, UV2.y * tall * 0.0042);   // long faces running down
	vec3 a = texture(noise_tex, q).rgb;
	vec3 b = texture(noise_tex, q * vec2(3.0, 2.6) + 0.3).rgb;
	float l = smoothstep(0.0, 1.0, 0.5 + side * ((a.g - 0.5) * 1.5 + (b.g - 0.5) * 0.5));
	vec3 c = mix(shade_col.rgb, lit_col.rgb, l) * (0.92 + 0.16 * b.r);
	float up = UV2.y;            // height as a part of the highest peak
	float sn = smoothstep(snow - 0.05, snow + 0.05, up + (b.r - 0.5) * 0.35 + (l - 0.5) * 0.12);
	c = mix(c, mix(snow_col.rgb * vec3(0.62, 0.7, 0.86), snow_col.rgb, l), sn);
	ALBEDO = mix(low.rgb, c, smoothstep(-0.05, 0.75, UV.y));
}
"""

## Smoke standing over the far hills: a war somewhere else.
const PLUME := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
uniform vec4 tone : source_color;
uniform vec4 fire : source_color = vec4(1.0, 0.45, 0.12, 1.0);
uniform float seed = 0.0;
#noise
void fragment() {
	float y = 1.0 - UV.y;
	float bend = y * y * 0.34 + (tx(vec2(seed, y * 0.7 - TIME * 0.01)) - 0.5) * 0.25 * y;
	float x = (UV.x - 0.18 - bend) / (0.035 + 0.26 * y);
	float n = tx(vec2(UV.x * 0.9 + seed, UV.y * 0.8 + TIME * 0.016)) * 0.6 + tx(vec2(UV.x * 2.6, UV.y * 2.0 + TIME * 0.03)) * 0.4;
	float a = smoothstep(1.0, 0.35, abs(x) + (n - 0.5) * 1.6);
	ALBEDO = tone.rgb * (0.7 + 0.65 * n) + fire.rgb * smoothstep(0.1, 0.0, y) * 0.8;
	ALPHA = a * smoothstep(0.98, 0.45, y) * 0.72;
}
"""

## Mist lying in the hollows of the far fields.
const MIST := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
uniform vec4 tone : source_color;
uniform float amount = 0.4;
#noise
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float shape = (1.0 - q.x * q.x) * (1.0 - q.y * q.y);
	float n = tx(vec2(UV.x * 0.5 + TIME * 0.003, UV.y * 0.16));
	ALBEDO = tone.rgb;
	ALPHA = amount * shape * shape * smoothstep(0.3, 0.7, n);
}
"""

const RING_IN := 140.0        # the hills round the valley start here: outside what the engine lets a shell reach
const RING_OUT := 300.0

static var _kept: Dictionary = {}     # pictures and meshes that never change, kept between fights
var noise_tex: ImageTexture
var leaf_tex: ImageTexture
var noise := FastNoiseLite.new()
var shaders: Dictionary = {}
var mats: Dictionary = {}
var mood: Dictionary = {}
var skull := false
var few := false                      # a weak graphics chip: fewer of everything
var engine
var mid := Vector3.ZERO
var xs := PackedFloat32Array()        # the ground's grid lines (close together where the fight is)
var zs := PackedFloat32Array()
var hs := PackedFloat32Array()        # ground heights on the grid
var shade := PackedFloat32Array()     # how much stands over each corner

# ---------- small tools ----------

func _init() -> void:
	noise.seed = 77
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	noise.frequency = 1.0
	if not _kept.has("noise"):
		_kept["noise"] = _paint_noise()
		_kept["leaves"] = _paint_leaves()
	noise_tex = _kept.noise
	leaf_tex = _kept.leaves

## One seamless picture of cloudy noise for every shader (made here, no thread: the web build has none).
## Red = the noise, green / blue = its slope.
func _paint_noise() -> ImageTexture:
	var fn := FastNoiseLite.new()
	fn.seed = 5
	fn.frequency = 0.022
	fn.fractal_octaves = 5
	fn.fractal_gain = 0.55
	var img := fn.get_seamless_image(256, 256, false, false, 0.12, true)
	img.convert(Image.FORMAT_L8)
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
	return ImageTexture.create_from_image(img)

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

static var _web := RenderingServer.get_current_rendering_method() == "gl_compatibility"
static func _lin(c: Color, a: float = 1.0) -> Color:
	var l := c if _web else c.srgb_to_linear()   # the web renderer takes corner colours as they look
	l.a = a
	return l

func shader(code: String) -> Shader:
	if not shaders.has(code):
		var s := Shader.new()
		s.code = code.replace("#noise", NOISE_FN).replace("#light", "render_mode unshaded, shadows_disabled;\n#define CHEAP" if few else "render_mode diffuse_lambert, specular_disabled;")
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

## Towards the sun (or moon): `sun_at` = [height, direction] in degrees, 0 = straight ahead of tank 0.
func to_sun() -> Vector3:
	var el := deg_to_rad(mood.sun_at[0])
	var az := deg_to_rad(mood.sun_at[1])
	return Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el))

## The light of the sun and of the open sky, as shaders without Godot's lights take it.
func sun_light() -> Vector3:
	var c := (mood.sun as Color).srgb_to_linear()
	return Vector3(c.r, c.g, c.b) * float(mood.sun_e)

func sky_light() -> Vector3:
	var c := (mood.horizon as Color).srgb_to_linear().lerp((mood.top as Color).srgb_to_linear(), 0.55)
	return Vector3(c.r, c.g, c.b) * float(mood.ambient) * 1.15

## Plain lists that become one mesh: far quicker than SurfaceTool, one draw call per material.
class Geo:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()

	func corner(p: Vector3, nm: Vector3, col: Color, t: Vector2 = Vector2.ZERO) -> void:
		v.append(p); n.append(nm); c.append(col); uv.append(t)

	## A flat face that looks towards `out`, whatever order its corners come in.
	func face(a: Vector3, b: Vector3, d: Vector3, out: Vector3, col: Color, t: Vector2 = Vector2.ZERO) -> void:
		var nm := (d - a).cross(b - a)
		if nm.length_squared() < 1e-12:
			return
		nm = nm.normalized()
		if nm.dot(out) < 0.0:
			nm = -nm
			var s := b
			b = d
			d = s
		corner(a, nm, col, t); corner(b, nm, col, t); corner(d, nm, col, t)

	func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, out: Vector3, col: Color, t: Vector2 = Vector2.ZERO) -> void:
		face(a, b, d, out, col, t)
		face(a, d, e, out, col, t)

	## A box: middle, half sizes along the axes of `b`.
	func box(at: Vector3, half: Vector3, b: Basis, col: Color, t: Vector2 = Vector2.ZERO) -> void:
		var ax := [b.x * half.x, b.y * half.y, b.z * half.z]
		for i in 3:
			for s in [-1.0, 1.0]:
				var o: Vector3 = ax[i] * s
				var u: Vector3 = ax[(i + 1) % 3]
				var w: Vector3 = ax[(i + 2) % 3]
				quad(at + o - u - w, at + o + u - w, at + o + u + w, at + o - u + w, o, col, t)

	## A round bar from a to b.
	func bar(a: Vector3, b: Vector3, ra: float, rb: float, segs: int, col: Color, t: Vector2 = Vector2.ZERO, caps := false) -> void:
		var d := (b - a).normalized()
		var x := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		var y := d.cross(x)
		for k in segs:
			var d0 := x * cos(TAU * k / segs) + y * sin(TAU * k / segs)
			var d1 := x * cos(TAU * (k + 1) / segs) + y * sin(TAU * (k + 1) / segs)
			var p := [a + d0 * ra, a + d1 * ra, b + d1 * rb, b + d0 * rb]
			var nn := [d0, d1, d1, d0]
			var order := [0, 1, 2, 0, 2, 3]
			if (p[2] - p[0]).cross(p[1] - p[0]).dot(d0 + d1) < 0.0:
				order = [0, 2, 1, 0, 3, 2]
			for i in order:
				corner(p[i], nn[i], col, t)
			if caps:
				face(b, p[2], p[3], d, col, t)
				face(a, p[0], p[1], -d, col, t)

	func mesh(m: Material = null) -> ArrayMesh:
		var am := ArrayMesh.new()
		if v.is_empty():
			return am
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_TEX_UV] = uv
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		if m:
			am.surface_set_material(0, m)
		return am

func node(m: Mesh, parent: Node3D, shadows: bool, part: String, use: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.set_meta("part", part)
	if use:
		mi.material_override = use
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

## Many of one mesh: at = [[Transform3D, Color], ...].
func many(parent: Node3D, m: Mesh, at: Array, use: Material, part: String, custom := false, shadows := false) -> void:
	if at.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not custom
	mm.use_custom_data = custom
	mm.mesh = m
	mm.instance_count = at.size()
	for k in at.size():
		mm.set_instance_transform(k, at[k][0])
		if custom:
			mm.set_instance_custom_data(k, at[k][1])
		else:
			mm.set_instance_color(k, at[k][1])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = use
	mi.set_meta("part", part)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

func ground(x: float, z: float) -> float:
	return engine.ground_h(x, z)

## Ground height read off the grid: near enough for plants, far quicker than the engine's noise.
func low(x: float, z: float) -> float:
	var i := clampi(xs.bsearch(x) - 1, 0, xs.size() - 2)
	var j := clampi(zs.bsearch(z) - 1, 0, zs.size() - 2)
	var u := clampf((x - xs[i]) / (xs[i + 1] - xs[i]), 0.0, 1.0)
	var w := clampf((z - zs[j]) / (zs[j + 1] - zs[j]), 0.0, 1.0)
	var n := xs.size()
	return lerpf(lerpf(hs[j * n + i], hs[j * n + i + 1], u), lerpf(hs[(j + 1) * n + i], hs[(j + 1) * n + i + 1], u), w)

# ---------- the valley ----------

## Everything but the tanks, for the engine's present map.
func build(parent: Node3D, p_engine) -> void:
	engine = p_engine
	mid = (engine.base(0) + engine.base(1)) / 2.0
	mid.y = 0.0
	var r := RandomNumberGenerator.new()
	r.seed = int(engine.seed_)
	_measure()
	_blocks(parent, r)
	var trees: Array = [[], [], [], []]      # oak, poplar, pine, bush
	_farm(parent, r, trees)
	_plant_trees(r, trees)
	_ring(parent, r, trees)
	_ground(parent)
	_grass(parent, r)
	_stones(parent, r)
	_crowns(parent, trees)
	_mountains(parent)
	_air(parent, r)

## Where the dirt track runs at depth z (a lazy S down the valley).
func track_x(z: float) -> float:
	var h: Array = engine.hills
	var u := z / maxf(1.0, float(h[1].z))
	return lerpf(h[0].x, h[1].x, u) + sin(u * 5.0 + float(int(engine.seed_) % 7)) * 9.0 + 6.0

## How far a spot is from the line between the tanks.
func _off_line(x: float, z: float) -> float:
	var a := Vector2(engine.hills[0].x, engine.hills[0].z)
	var b := Vector2(engine.hills[1].x, engine.hills[1].z)
	return Geometry2D.get_closest_point_to_segment(Vector2(x, z), a, b).distance_to(Vector2(x, z))

## How far a spot is from the edge of the nearer tank's hill.
func _off_hills(x: float, z: float) -> float:
	var d := 1e9
	for h in engine.hills:
		d = minf(d, Vector2(x - h.x, z - h.z).length() - float(h.r))
	return d

## The grid: 1.3 m apart round the tanks, up to 6 m far off, and the ground's height on it.
func _measure() -> void:
	xs = _lines(mid.x - 156.0, mid.x + 156.0, [float(engine.hills[0].x), float(engine.hills[1].x)])
	zs = _lines(mid.z - 156.0, mid.z + 156.0, [float(engine.hills[0].z), float(engine.hills[1].z)])
	hs.resize(xs.size() * zs.size())
	shade.resize(hs.size())
	shade.fill(0.0)
	var at := 0
	for z in zs:
		for x in xs:
			hs[at] = engine.ground_h(x, z)
			at += 1

func _lines(from: float, to: float, close: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var p := from
	while p < to:
		out.append(p)
		var d := 1e9
		for c in close:
			d = minf(d, absf(p - float(c)))
		p += lerpf(1.35 if not few else 1.6, 6.0, clampf((d - 13.0) / 60.0, 0.0, 1.0))
	out.append(to)
	return out

## Something `rad` wide and `high` stands here: the ground is darker under it and away from the sun.
func cast(x: float, z: float, rad: float, high: float, dark: float) -> void:
	var s := to_sun()
	var away := Vector2(-s.x, -s.z).normalized()
	var ln := minf(high / maxf(s.y, 0.25) * 0.55, 9.0)
	var a := Vector2(x, z)
	var b := a + away * ln
	var n := xs.size()
	var i0 := maxi(0, xs.bsearch(minf(a.x, b.x) - rad * 1.5))
	var i1 := mini(n - 1, xs.bsearch(maxf(a.x, b.x) + rad * 1.5))
	var j0 := maxi(0, zs.bsearch(minf(a.y, b.y) - rad * 1.5))
	var j1 := mini(zs.size() - 1, zs.bsearch(maxf(a.y, b.y) + rad * 1.5))
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var p := Vector2(xs[i], zs[j])
			var d := Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p)
			var k := dark * (1.0 - smoothstep(rad * 0.45, rad * 1.5, d))
			if k > shade[j * n + i]:
				shade[j * n + i] = k

func _ground_mat() -> ShaderMaterial:
	if not mats.has("ground"):
		mats["ground"] = mat(GROUND, {"grass_a": mood.grass, "grass_b": mood.grass_b, "dry": mood.dry, "earth": mood.dirt,
			"crop_a": mood.crop_a, "crop_b": mood.crop_b, "stone": mood.rock, "glow": 0.8 if skull else 0.0,
			"sun_v": sun_light(), "sky_v": sky_light(), "sun_dir": to_sun(), "tank_a": _stands(0), "tank_b": _stands(1)})
	return mats["ground"]

func _stands(i: int) -> Vector4:
	var b: Vector3 = engine.base(i)
	var f: Vector3 = engine.forward(i)
	return Vector4(b.x, b.z, f.x, f.z)

func _ground(parent: Node3D) -> void:
	var n := xs.size()
	var m := zs.size()
	for t in 2:
		cast(engine.tanks[t].x, engine.tanks[t].z, 1.7, 0.1, 0.3)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	for j in m:
		var z := zs[j]
		var tr := track_x(z)
		for i in n:
			var at := j * n + i
			var x := xs[i]
			var il := maxi(i - 1, 0)
			var ir := mini(i + 1, n - 1)
			var jd := maxi(j - 1, 0)
			var ju := mini(j + 1, m - 1)
			var nv := Vector3(-(hs[j * n + ir] - hs[j * n + il]) / (xs[ir] - xs[il]), 1.0, -(hs[ju * n + i] - hs[jd * n + i]) / (zs[ju] - zs[jd])).normalized()
			verts.append(Vector3(x, hs[at], z))
			norms.append(nv)
			var bare := clampf((0.975 - nv.y) * 9.0, 0.0, 0.75)
			for h in engine.hills:       # trodden where the tank stands
				var d := Vector2(x - h.x, z - h.z).length()
				bare = maxf(bare, 0.95 * (1.0 - smoothstep(float(h.r) * 0.55, float(h.r) * 1.25, d)))
			var off := absf(x - lerpf(engine.hills[0].x, engine.hills[1].x, clampf((z - float(engine.hills[0].z)) / (float(engine.hills[1].z) - float(engine.hills[0].z)), 0.0, 1.0)))
			var fields := smoothstep(26.0, 34.0, off + maxf(0.0, z - float(engine.hills[1].z) - 14.0) + maxf(0.0, -14.0 - z)) * float(mood.fields)
			cols.append(Color(bare, shade[at], fields, 0.0))
			uvs.append(Vector2(clampf(x - tr, -9.0, 9.0), z))
	var idx := PackedInt32Array()
	for j in m - 1:
		for i in n - 1:
			var a := j * n + i
			idx.append(a); idx.append(a + 1); idx.append(a + n)
			idx.append(a + 1); idx.append(a + n + 1); idx.append(a + n)
	_indexed(parent, verts, norms, cols, uvs, idx, "ground")

func _indexed(parent: Node3D, v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, uv: PackedVector2Array, idx: PackedInt32Array, part: String) -> void:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	node(am, parent, false, part, _ground_mat())

# ---------- the hills round the valley, and the mountains behind them ----------

func _ring_h(a: float, t: float) -> float:
	var x := cos(a)
	var z := sin(a)
	var up := 0.62 + noise.get_noise_2d(x * 2.6 + float(int(engine.seed_) % 91), z * 2.6) * 0.5 + noise.get_noise_2d(x * 7.0 + 40.0, z * 7.0) * 0.16
	return smoothstep(0.0, 0.62, t) * float(mood.hills) * maxf(up, 0.16)

func _ring_spot(a: float, t: float) -> Vector3:
	var d := lerpf(RING_IN, RING_OUT, t)
	var p := Vector3(mid.x + cos(a) * d, 0.0, mid.z + sin(a) * d)
	p.y = _ring_h(a, t) - 0.9 * (1.0 - smoothstep(0.0, 0.12, t))
	return p

func _ring(parent: Node3D, r: RandomNumberGenerator, trees: Array) -> void:
	var segs := 96
	var rows := 9
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	for i in rows + 1:
		var t := pow(float(i) / rows, 1.25)
		for j in segs + 1:
			var a := TAU * (j % segs) / segs
			var p := _ring_spot(a, t)
			var pa := _ring_spot(a + 0.02, t) - _ring_spot(a - 0.02, t)
			var pt := _ring_spot(a, t + 0.02) - _ring_spot(a, maxf(t - 0.02, 0.0))
			v.append(p)
			n.append(pt.cross(pa).normalized() * (1.0 if pt.cross(pa).y > 0.0 else -1.0))
			var wood := smoothstep(0.02, 0.3, noise.get_noise_2d(p.x * 0.012 + 7.0, p.z * 0.012) + float(mood.woods) - 0.3)
			c.append(Color(0.0, wood * 0.35, float(mood.fields) * (1.0 - wood), wood))
			uv.append(Vector2(9.0, p.z))
			if i > 0 and i < rows:
				for q in (2 if few else 3):
					if r.randf() > wood * 0.95 + 0.04:
						continue
					var at := _ring_spot(a + r.randf_range(-0.5, 0.5) * TAU / segs, clampf(t + r.randf_range(-0.06, 0.06), 0.02, 1.0))
					var kind: int = mood.trees[r.randi() % (mood.trees as Array).size()]
					_tree(trees, kind, at - Vector3(0, 0.6, 0), r.randf_range(1.5, 2.3), r)
	var idx := PackedInt32Array()
	for i in rows:
		for j in segs:
			var a := i * (segs + 1) + j
			idx.append(a); idx.append(a + segs + 1); idx.append(a + 1)
			idx.append(a + 1); idx.append(a + segs + 1); idx.append(a + segs + 2)
	_indexed(parent, v, n, c, uv, idx, "hills")

func _mountains(parent: Node3D) -> void:
	var s := to_sun()
	for k in 2:
		var d := 330.0 + 110.0 * k
		var segs := 200
		var peak: float = float(mood.peaks) * (0.72 if k == 0 else 1.25)
		var v := PackedVector3Array()
		var uv := PackedVector2Array()
		var uv2 := PackedVector2Array()
		for j in segs + 1:
			var a := TAU * (j % segs) / segs
			var f := 1.9 + k * 0.5
			var swell := noise.get_noise_2d(cos(a) * f + 40.0 * (k + 1), sin(a) * f) * 0.5 + 0.5
			var ridge := 1.0 - absf(noise.get_noise_2d(cos(a) * f * 2.6 + 9.0, sin(a) * f * 2.6 + 40.0 * k))
			var small := noise.get_noise_2d(cos(a) * f * 9.0, sin(a) * f * 9.0 + k)
			var high := clampf(0.12 + swell * 0.5 + pow(ridge, 1.6) * 0.36 * (0.4 + swell) + small * 0.045, 0.12, 1.0)
			var foot := mid + Vector3(cos(a) * d, -4.0, sin(a) * d)
			for y in [0.0, 1.0]:
				v.append(foot + Vector3(0, (4.0 + peak * high) * y, 0))
				uv.append(Vector2(float(j) / segs, y))
				uv2.append(Vector2(float(j) / segs, high * y))
		var idx := PackedInt32Array()
		for j in segs:
			var a := j * 2
			for q in [a, a + 1, a + 2, a + 1, a + 3, a + 2]:
				idx.append(q)
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		arr[Mesh.ARRAY_INDEX] = idx
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var haze: Color = mood.horizon
		var far := 0.42 + 0.24 * k
		node(am, parent, false, "mountains", mat(RIDGE, {"lit_col": (mood.peak_lit as Color).lerp(haze, far), "shade_col": (mood.peak_shade as Color).lerp(haze, far * 0.8),
			"low": haze.lerp(mood.fog, 0.4), "snow": float(mood.snow) + 0.06 * (1 - k), "snow_col": Color.WHITE.lerp(mood.sun, 0.45).lerp(haze, far * 0.55),
			"side": -signf(s.x) if s.x != 0.0 else 1.0, "tall": peak}))

# ---------- trees ----------

## Crowns of leaf cards round a dark heart. The normals point out from the middle, so each is lit as one round tree.
## 0 oak, 1 poplar, 2 pine, 3 bush.
func crown(kind: int) -> ArrayMesh:
	var key := "crown%d" % kind
	if _kept.has(key):
		return _kept[key]
	var g := Geo.new()
	var r := RandomNumberGenerator.new()
	r.seed = 40 + kind
	var lobes: Array = [
		[[Vector3(0, 4.3, 0), 1.9], [Vector3(1.4, 3.6, 0.5), 1.45], [Vector3(-1.3, 3.7, -0.7), 1.5], [Vector3(0.2, 3.4, -1.45), 1.3], [Vector3(-0.4, 3.3, 1.45), 1.35]],
		[[Vector3(0, 1.5, 0), 0.85], [Vector3(0.05, 2.5, 0), 1.05], [Vector3(-0.05, 3.6, 0.05), 1.05], [Vector3(0, 4.7, 0), 0.92], [Vector3(0, 5.7, 0), 0.68], [Vector3(0, 6.4, 0), 0.42]],
		[[Vector3(0, 1.4, 0), 1.75], [Vector3(0, 2.5, 0), 1.45], [Vector3(0, 3.6, 0), 1.12], [Vector3(0, 4.6, 0), 0.8], [Vector3(0, 5.5, 0), 0.45]],
		[[Vector3(0, 0.75, 0), 1.05], [Vector3(0.85, 0.55, 0.2), 0.8], [Vector3(-0.8, 0.55, -0.15), 0.85]],
	][kind]
	var heart := Vector3.ZERO
	for l in lobes:
		heart += (l[0] as Vector3) / lobes.size()
	heart.y -= 0.8
	var flat: float = [0.82, 1.3, 0.5, 0.82][kind]
	for l in lobes:
		var c: Vector3 = l[0]
		var rad: float = l[1]
		var cards: int = [9, 7, 9, 8][kind]
		for k in cards:
			var y := 1.0 - 1.45 * (k + 0.5) / cards
			if kind == 2:
				y = 0.25 - 0.35 * (k % 2)            # a skirt of boughs, hanging a little
			var ph := k * 2.39996 + r.randf() * 0.5
			var ring := sqrt(maxf(0.0, 1.0 - y * y))
			var d := Vector3(cos(ph) * ring, y, sin(ph) * ring)
			var at := c + d * rad * 0.62 * Vector3(1, flat, 1)
			var tilt := d if kind != 2 else (d * 0.55 + Vector3(0, 0.95, 0))
			var fc := (tilt + Vector3(r.randfn(), r.randfn(), r.randfn()) * (0.35 if kind != 2 else 0.12)).normalized()
			var u := fc.cross(Vector3.UP if absf(fc.y) < 0.9 else Vector3.RIGHT).normalized()
			var w := fc.cross(u)
			var spin := r.randf() * TAU
			var s := rad * r.randf_range(0.72, 0.95)
			var uu := (u * cos(spin) + w * sin(spin)) * s
			var ww := (w * cos(spin) - u * sin(spin)) * s
			var open := clampf(0.35 + 0.65 * (d.y * 0.5 + 0.5) + (at.y - c.y) * 0.05, 0.0, 1.0)
			for e in [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]:
				var p: Vector3 = at + uu * float(e[0]) + ww * float(e[1])
				var nn := (p - heart).normalized()
				if kind == 2:
					var top: Vector3 = p - Vector3(0, c.y - rad * 0.6, 0)
					nn = Vector3(top.x, 0.55, top.z).normalized()
					open = clampf(0.45 + 0.5 * Vector2(p.x, p.z).length() / 1.6, 0.0, 1.0)
				g.corner(p, nn, Color(1, 1, 1, open), Vector2(float(e[0]) * 0.5 + 0.5, float(e[1]) * 0.5 + 0.5))
	if kind < 3:
		var high: float = [3.7, 1.5, 4.8][kind]
		var thick: float = [0.17, 0.12, 0.1][kind]
		for k in 5:
			var d0 := Vector3(cos(TAU * k / 5.0), 0, sin(TAU * k / 5.0))
			var d1 := Vector3(cos(TAU * (k + 1) / 5.0), 0, sin(TAU * (k + 1) / 5.0))
			var up := Vector3(0, high, 0)
			for p in [d0 * thick * 1.7, d1 * thick * 1.7, d1 * thick + up, d0 * thick * 1.7, d1 * thick + up, d0 * thick + up]:
				g.corner(p, (d0 + d1).normalized(), Color(1, 1, 1, 0.75), Vector2(2.0, 0.0))
	_kept[key] = g.mesh()
	return _kept[key]

func _tree(trees: Array, kind: int, p: Vector3, size: float, r: RandomNumberGenerator) -> void:
	var b := Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(size * r.randf_range(0.9, 1.12), size * r.randf_range(0.85, 1.15), size))
	var c: Color = (mood.leaf as Array)[r.randi() % (mood.leaf as Array).size()]
	if kind == 2:
		c = mood.pine
	c = c.lerp(Color(1.0, 0.95, 0.5), r.randf() * 0.12).darkened(r.randf() * 0.2)
	(trees[kind] as Array).append([Transform3D(b, p), _lin(c)])

## Groves, single trees and hedges, never on the tanks' hills or in the line of fire.
func _plant_trees(r: RandomNumberGenerator, trees: Array) -> void:
	var off := float(int(engine.seed_) % 977)
	for k in (190 if few else 280):
		var x := mid.x + r.randf_range(-105.0, 105.0)
		var z := r.randf_range(-42.0, float(engine.hills[1].z) + 60.0)
		var bush := k % 5 < 2
		var grove := noise.get_noise_2d(x * 0.028 + off, z * 0.028)
		if grove < (0.0 if bush else 0.12) - float(mood.woods) * 0.3 and r.randf() > 0.12:
			continue
		if _off_hills(x, z) < 3.5 or _off_line(x, z) < (7.0 if bush else 12.5) or absf(x - track_x(z)) < 3.2 or _in_farm(x, z, 11.0):
			continue
		var size := r.randf_range(0.6, 1.15) if bush else r.randf_range(0.95, 1.5)
		_tree(trees, 3 if bush else int(mood.trees[r.randi() % (mood.trees as Array).size()]), Vector3(x, low(x, z) - 0.12, z), size, r)
		cast(x, z, (1.0 if bush else 1.9) * size, (1.0 if bush else 4.0) * size, 0.42)

func _crowns(parent: Node3D, trees: Array) -> void:
	var s := to_sun()
	var m := mat(CANOPY, {"leaf_tex": leaf_tex, "sun_dir": s, "sun_col": (mood.sun as Color) * float(mood.tree_light), "sky_col": mood.tree_sky,
		"wood": Color("8a7a66") if not skull else Color("2a1c40"), "glow": 0.28 if skull else 0.0})
	for kind in 4:
		# In front of tank 0, beside and behind it: what the camera does not see is not drawn.
		var far: Array = [[], [], []]
		for e in trees[kind]:
			var z: float = (e[0] as Transform3D).origin.z
			(far[0 if z < 0.0 else (1 if z < mid.z * 2.0 else 2)] as Array).append(e)
		for f in far:
			many(parent, crown(kind), f, m, "trees")

# ---------- grass, flowers, stones ----------

func _tuft(flower: bool) -> ArrayMesh:
	var key := "tuft%s" % flower
	if _kept.has(key):
		return _kept[key]
	var g := Geo.new()
	var r := RandomNumberGenerator.new()
	r.seed = 12
	for q in (4 if flower else 9):
		var way := r.randf() * TAU
		var out := Vector3(cos(way), 0, sin(way))
		var side := Vector3(-out.z, 0, out.x) * r.randf_range(0.014, 0.026)
		var p := out * r.randf_range(0.02, 0.2)
		var h := r.randf_range(0.22, 0.42) * (1.25 if flower else 1.0)
		var bend := r.randf_range(0.1, 0.6) * h
		var knee := p + out * bend * 0.3 + Vector3(0, h * 0.6, 0)
		var end := p + out * bend + Vector3(0, h, 0)
		for e in [[p - side, 0.0], [p + side, 0.0], [knee + side * 0.75, 0.6], [p - side, 0.0], [knee + side * 0.75, 0.6], [knee - side * 0.75, 0.6], [knee - side * 0.75, 0.6], [knee + side * 0.75, 0.6], [end, 1.0]]:
			g.corner(e[0], Vector3.UP, Color.WHITE, Vector2(0.0, e[1]))
		if flower:                 # petals: a small open cup
			for k in 5:
				var d0 := Vector3(cos(TAU * k / 5.0), 0.35, sin(TAU * k / 5.0)) * 0.055
				var d1 := Vector3(cos(TAU * (k + 1) / 5.0), 0.35, sin(TAU * (k + 1) / 5.0)) * 0.055
				for p2 in [end, end + d0, end + d1]:
					g.corner(p2, Vector3.UP, Color.WHITE, Vector2(1.0, 0.75))
	_kept[key] = g.mesh()
	return _kept[key]

func _grass(parent: Node3D, r: RandomNumberGenerator) -> void:
	var tufts: Array = [[], []]           # round tank 0, round tank 1
	var flowers: Array = [[], [], []]
	var a: Color = mood.grass
	var b: Color = mood.grass_b
	for t in 2:
		var h: Dictionary = engine.hills[t]
		for k in (1900 if few else 3800):
			var d := 1.8 + pow(r.randf(), 1.05) * 46.0
			var w := r.randf() * TAU
			var x: float = float(h.x) + cos(w) * d
			var z: float = float(h.z) + sin(w) * d
			var thick := noise.get_noise_2d(x * 0.12, z * 0.12)
			var worn := absf(x - track_x(z)) < 1.7 or d < 3.4
			if (thick < -0.25 and r.randf() < 0.7) or (worn and r.randf() < 0.9):
				continue
			var s := r.randf_range(0.65, 1.35) * (1.0 + 0.5 * maxf(thick, 0.0)) * (0.6 if d < 4.4 else 1.0) * float(mood.grass_tall)
			var c := a.lerp(b, r.randf()).lerp(mood.dry, clampf(noise.get_noise_2d(x * 0.05 + 60.0, z * 0.05) * 1.2 + r.randf() * 0.35, 0.0, 0.9)).lightened(r.randf() * 0.1)
			var tr := Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s, s * r.randf_range(0.8, 1.25), s)), Vector3(x, low(x, z) - 0.02, z))
			var patch := noise.get_noise_2d(x * 0.07 + 200.0, z * 0.07)
			if patch > 0.24 and r.randf() < 0.45 and not (mood.flowers as Array).is_empty() and d > 5.0:
				(flowers[(int(floor(x / 14.0)) + int(floor(z / 14.0))) & 1 if r.randf() < 0.85 else 2] as Array).append([tr, _lin(c)])
			else:
				(tufts[t] as Array).append([tr, _lin(c)])
	var gm := mat(GRASS, {"light": sun_light() * to_sun().y + sky_light(), "glow": 0.3 if skull else 0.0, "push": 0.6 + 0.7 * engine.wind.length()})
	for t in tufts:
		many(parent, _tuft(false), t, gm, "grass", true)
	for k in mini(3, (mood.flowers as Array).size()):
		many(parent, _petals(mood.flowers[k]), flowers[k], gm, "flowers", true)

## The flower tuft with its heads in one colour.
func _petals(col: Color) -> ArrayMesh:
	var src: Array = _tuft(true).surface_get_arrays(0)
	var c: PackedColorArray = src[Mesh.ARRAY_COLOR]
	c.fill(_lin(col))
	src[Mesh.ARRAY_COLOR] = c
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src)
	return am

## A boulder: a ball cut by a dozen planes, roughened; flat faces, as broken rock has.
func boulder(k: int) -> ArrayMesh:
	var key := "boulder%d" % k
	if _kept.has(key):
		return _kept[key]
	var r := RandomNumberGenerator.new()
	r.seed = 91 + k * 7
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 12
	sm.rings = 7
	var arrays := sm.get_mesh_arrays()
	var pts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var cuts: Array = []
	for j in 12:
		cuts.append([Vector3(r.randfn(), r.randfn() * 0.8, r.randfn()).normalized(), r.randf_range(0.6, 0.9)])
	var off := r.randf() * 50.0
	for i in pts.size():
		var p := pts[i]
		for cut in cuts:
			var over: float = p.dot(cut[0]) - float(cut[1])
			if over > 0.0:
				p -= (cut[0] as Vector3) * over
		pts[i] = p * (1.0 + noise.get_noise_3d(p.x * 1.7 + off, p.y * 1.7, p.z * 1.7) * 0.07)
	var g := Geo.new()
	for i in range(0, idx.size(), 3):
		var m := (pts[idx[i]] + pts[idx[i + 1]] + pts[idx[i + 2]]) / 3.0
		g.face(pts[idx[i]], pts[idx[i + 1]], pts[idx[i + 2]], m, Color(0, 0, 0, 1))
	_kept[key] = g.mesh()
	return _kept[key]

func rock_mat(moss := 1.0, joints := 0.0) -> ShaderMaterial:
	var key := "rock%s_%s" % [moss, joints]
	if not mats.has(key):
		mats[key] = mat(ROCK, {"base": mood.rock, "moss": mood.moss, "moss_amt": moss * float(mood.mossy), "joints": joints, "foot": mood.dirt, "glow": 0.5 if skull else 0.0})
	return mats[key]

func _stones(parent: Node3D, r: RandomNumberGenerator) -> void:
	var lots: Array = [[], [], []]
	var n: int = int(mood.stones) / (2 if few else 1)
	for k in n:
		var x := mid.x + r.randf_range(-45.0, 45.0)
		var z := r.randf_range(-22.0, float(engine.hills[1].z) + 26.0)
		var big := r.randf()
		var s := 0.1 + 0.28 * big * big
		if big > 0.93 and _off_line(x, z) > 9.0 and _off_hills(x, z) > 3.0:
			s = r.randf_range(0.6, 1.3)
			cast(x, z, s, s, 0.35)
		if _off_hills(x, z) < -1.6 or absf(x - track_x(z)) < 1.6:
			continue
		var b := Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s * r.randf_range(0.9, 1.5), s * r.randf_range(0.55, 0.9), s))
		(lots[k % 3] as Array).append([Transform3D(b, Vector3(x, low(x, z) + s * 0.12, z)), Color(0, 0, 0, 1)])
	# Rubble at the foot of what stands in the way.
	for bl in engine.blocks:
		for k in 9:
			var w := r.randf() * TAU
			var d: float = float(bl.r) * r.randf_range(1.0, 1.45)
			var s := r.randf_range(0.16, 0.42)
			var x: float = float(bl.x) + cos(w) * d
			var z: float = float(bl.z) + sin(w) * d
			(lots[k % 3] as Array).append([Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s * 1.2, s * 0.8, s)), Vector3(x, ground(x, z) + s * 0.2, z)), Color(0.2, 0, 0, 1)])
	for k in 3:
		many(parent, boulder(k), lots[k], rock_mat(0.5), "stones")

# ---------- what stops a shell ----------

## The engine's round blocks, drawn as wide and as high as they really are: crags, and old stone towers.
func _blocks(parent: Node3D, r: RandomNumberGenerator) -> void:
	for b in engine.blocks:
		var g := ground(b.x, b.z)
		var tower := str(b.kind) == "wall"
		var m: ArrayMesh = _tower(float(b.r), float(b.top) - g, r) if tower else _crag(float(b.r), float(b.top) - g, r)
		var mi := node(m, parent, true, "blocks", rock_mat(0.45, 0.34) if tower else rock_mat(1.0))
		mi.position = Vector3(b.x, g, b.z)
		cast(b.x, b.z, float(b.r) * 1.1, float(b.top) - g, 0.5)

func _crag(rad: float, high: float, r: RandomNumberGenerator) -> ArrayMesh:
	var off := r.randf() * 90.0
	var segs := 26
	var rows := 12
	var grid: Array = []
	var lean := Vector3(r.randf_range(-0.1, 0.1), 0, r.randf_range(-0.1, 0.1)) * rad
	for i in rows + 1:
		var u := float(i) / rows                    # 0 = the middle of the top, 1 = the foot
		var row := PackedVector3Array()
		var y := high * (1.0 - pow(maxf(0.0, (u - 0.16) / 0.84), 1.15)) if u > 0.16 else high * (1.0 + 0.02 * (0.16 - u))
		if u > 0.999:
			y = -0.8
		for j in segs + 1:
			var a := TAU * (j % segs) / segs
			var d := Vector3(cos(a), 0, sin(a))
			var wide := (u / 0.16) * 0.7 if u < 0.16 else lerpf(0.78, 1.1, pow((u - 0.16) / 0.84, 0.8))
			var bump := noise.get_noise_3d(d.x * 1.3 + off, y * 0.32, d.z * 1.3) * 0.26 + noise.get_noise_3d(d.x * 3.1 + off, y * 0.9, d.z * 3.1) * 0.1
			var shelf := (fposmod(y * 0.75 + bump * 2.0, 1.0) - 0.5) * 0.1
			var p: Vector3 = d * rad * wide * (1.0 + (bump + shelf) * smoothstep(0.1, 0.3, u)) + lean * (y / maxf(high, 1.0))
			p.y = y + (noise.get_noise_2d(p.x * 0.8 + off, p.z * 0.8) * 0.35 * smoothstep(0.0, 0.2, 1.0 - u) if u < 0.9 else 0.0)
			row.append(p)
		grid.append(row)
	return _skin(grid, high)

## What is left of a round watchtower: a broken wall, hollow inside.
func _tower(rad: float, high: float, r: RandomNumberGenerator) -> ArrayMesh:
	var segs := 24
	var tops := PackedFloat32Array()
	var off := r.randf() * 60.0
	for j in segs:
		var a := TAU * j / segs
		var step := snappedf(noise.get_noise_2d(cos(a) * 1.5 + off, sin(a) * 1.5) * 0.9 + 0.55, 0.17)
		tops.append(high * clampf(step + 0.25, 0.42, 1.0))
	var grid: Array = []
	for e in [[0.7, 0.2, false], [0.7, 1.0, true], [1.0, 1.0, true], [1.02, 0.5, false], [1.08, 0.12, false], [1.14, 0.0, false]]:
		var row := PackedVector3Array()
		for j in segs + 1:
			var a := TAU * (j % segs) / segs
			var y: float = tops[j % segs] if e[2] else minf(high * float(e[1]), tops[j % segs] * 0.98)
			row.append(Vector3(cos(a) * rad * float(e[0]), y if float(e[1]) > 0.0 else -0.8, sin(a) * rad * float(e[0])))
		grid.append(row)
	return _skin(grid, high)

## Rows of points from the middle of the top out and down, as faces with broken edges.
func _skin(grid: Array, high: float) -> ArrayMesh:
	var g := Geo.new()
	for i in grid.size() - 1:
		var a: PackedVector3Array = grid[i]
		var b: PackedVector3Array = grid[i + 1]
		for j in a.size() - 1:
			var m := (a[j] + b[j + 1]) * 0.5
			var out := Vector3(m.x, 0, m.z).normalized() + Vector3(0, 0.02, 0)
			if (b[j] - a[j]).slide(Vector3.UP).length() > absf(b[j].y - a[j].y) * 1.5:
				out = Vector3.UP
			elif b[j].y > a[j].y:
				out = -out                 # the inside of a tower
			var foot := Color(clampf(1.0 - m.y / (high * 0.22), 0.0, 1.0), 0, 0, 1)
			g.quad(a[j], a[j + 1], b[j + 1], b[j], out, foot)
	return g.mesh()

# ---------- people lived here ----------

var farm := Vector3.ZERO

func _in_farm(x: float, z: float, d: float) -> bool:
	return Vector2(x - farm.x, z - farm.z).length() < d

func _farm(parent: Node3D, r: RandomNumberGenerator, trees: Array) -> void:
	var g := Geo.new()
	var z1: float = engine.hills[1].z
	var way := -signf(float(engine.hills[1].x)) if engine.hills[1].x != 0.0 else 1.0
	var fz := z1 * r.randf_range(0.62, 0.76)
	farm = Vector3(lerpf(engine.hills[0].x, engine.hills[1].x, fz / z1) + way * r.randf_range(24.0, 29.0), 0, fz)
	var wall: Color = mood.wall
	var roof: Color = mood.roof
	var turn := r.randf_range(-0.5, 0.5)
	_house(g, farm, Vector3(3.6, 2.6, 5.0), turn, wall, roof, 2.3, false)
	var barn := farm + Vector3(way * 8.5, 0, 5.5)
	_house(g, barn, Vector3(4.4, 3.0, 7.0), turn + 1.35, wall.darkened(0.25).lerp(mood.wood, 0.55), roof.darkened(0.25), 3.0, true)
	cast(farm.x, farm.z, 4.6, 4.5, 0.45)
	cast(barn.x, barn.z, 5.6, 5.5, 0.45)
	if bool(mood.mill):
		_mill(parent, farm + Vector3(way * 21.0, 0, 26.0), wall, roof)
	# A fence round the yard, open towards the track.
	var wood: Color = mood.wood
	var last := Vector3.ZERO
	for k in 17:
		var a := PI * 0.25 + TAU * 0.86 * k / 16.0 + (0.0 if way > 0.0 else PI)
		var p := farm + Vector3(way * 4.0 + cos(a) * 15.0, 0, 3.0 + sin(a) * 12.0)
		p.y = low(p.x, p.z)
		if k % 6 != 5:
			g.box(p + Vector3(0, 0.55, 0), Vector3(0.07, 0.65, 0.07), Basis.IDENTITY, _lin(wood.darkened(r.randf() * 0.3)))
			if k % 6 != 0:
				for h in [0.55, 0.95]:
					g.bar(last + Vector3(0, h, 0), p + Vector3(0, h + r.randf_range(-0.12, 0.05), 0), 0.045, 0.045, 4, _lin(wood.darkened(0.1)))
		last = p
	# Telegraph poles along the track: they show how far things are.
	var wires := PackedVector3Array()
	var before: Array = []
	var pz := -30.0
	while pz < z1 + 70.0:
		var x := lerpf(engine.hills[0].x, engine.hills[1].x, pz / z1) - way * 17.0 + sin(pz * 0.05) * 1.5
		var p := Vector3(x, low(x, pz) - 0.2, pz)
		var tilt := Vector3(r.randf_range(-0.25, 0.25), 6.2, r.randf_range(-0.25, 0.25))
		g.bar(p, p + tilt, 0.13, 0.09, 6, _lin(wood.darkened(0.25)))
		var arm := p + tilt * 0.93
		g.box(arm, Vector3(0.85, 0.06, 0.06), Basis.IDENTITY, _lin(wood.darkened(0.35)))
		var pins: Array = []
		for s in [-0.75, 0.0, 0.75]:
			g.box(arm + Vector3(s, 0.13, 0), Vector3(0.035, 0.08, 0.035), Basis.IDENTITY, _lin(Color("cfe0dc")))
			pins.append(arm + Vector3(s, 0.2, 0))
		if not before.is_empty() and r.randf() > 0.12:
			for w in 3:
				var q0: Vector3 = before[w]
				for s in 6:
					var t0 := s / 6.0
					var t1 := (s + 1) / 6.0
					for t in [t0, t1]:
						wires.append(q0.lerp(pins[w], t) - Vector3(0, 0.9 * 4.0 * t * (1.0 - t), 0))
		before = pins
		pz += 19.0
	if not wires.is_empty():
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = wires
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arr)
		var wm := StandardMaterial3D.new()
		wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		wm.albedo_color = Color(0.13, 0.12, 0.12) if not skull else Color(0.35, 0.12, 0.6)
		node(am, parent, false, "wires", wm)
	# Bales or cut logs in the fields.
	for k in 14:
		var x := mid.x + (1.0 if r.randf() < 0.5 else -1.0) * r.randf_range(15.0, 44.0)
		var z := r.randf_range(12.0, z1 + 12.0)
		if _in_farm(x, z, 14.0) or _off_line(x, z) < 11.0 or _off_hills(x, z) < 6.0 or absf(x - track_x(z)) < 3.5:
			continue
		var p := Vector3(x, low(x, z), z)
		var d := Vector3(cos(k * 1.9), 0, sin(k * 1.9))
		if str(mood.litter) == "bales":
			g.bar(p + Vector3(0, 0.72, 0) - d * 0.6, p + Vector3(0, 0.72, 0) + d * 0.6, 0.78, 0.78, 14, _lin((mood.crop_a as Color).lightened(0.12)), Vector2.ZERO, true)
			cast(x, z, 0.9, 1.2, 0.4)
		else:
			var s := Vector3(-d.z, 0, d.x)
			for q in [[-0.5, 0.25], [0.0, 0.25], [0.5, 0.25], [-0.25, 0.68], [0.25, 0.68]]:
				var c := p + s * float(q[0]) + Vector3(0, q[1], 0)
				g.bar(c - d * 1.5, c + d * 1.5, 0.25, 0.25, 8, _lin(wood.lerp(Color("c9a06a"), 0.25).darkened(r.randf() * 0.2)), Vector2.ZERO, true)
			cast(x, z, 1.4, 0.8, 0.4)
	node(g.mesh(), parent, false, "farm", mat(PROP, {"glow": float(mood.windows)}))
	# Poplars or pines by the house, a hedge along the field.
	for k in 5:
		var p := farm + Vector3(way * (15.0 + r.randf() * 2.0), 0, -9.0 + k * 4.6)
		p.y = low(p.x, p.z) - 0.1
		_tree(trees, int(mood.yard_tree), p, r.randf_range(1.05, 1.35), r)
		cast(p.x, p.z, 1.2, 6.0, 0.4)
	var hx := farm.x - way * 1.0
	for k in 16:
		var p := Vector3(hx + way * k * 2.1, 0, farm.z - 17.0 + sin(k * 0.7) * 0.8)
		if _off_line(p.x, p.z) < 11.0:
			continue
		p.y = low(p.x, p.z) - 0.15
		_tree(trees, 3, p, r.randf_range(0.85, 1.2), r)
		cast(p.x, p.z, 1.1, 1.0, 0.35)

## A house: half sizes, gable roof with eaves, windows, door, chimney. `barn`: no windows, big doors, a hole in the roof.
func _house(g: Geo, at: Vector3, half: Vector3, turn: float, wall: Color, roof: Color, rise: float, barn: bool) -> void:
	var b := Basis(Vector3.UP, turn)
	var y := low(at.x, at.z) - 0.5
	var o := Vector3(at.x, y, at.z)
	var p := func(x: float, h: float, z: float) -> Vector3: return o + b * Vector3(x, h, z)
	var h := half.y * 2.0
	var w := _lin(wall)
	for s in [-1.0, 1.0]:
		g.quad(p.call(s * half.x, 0, -half.z), p.call(s * half.x, 0, half.z), p.call(s * half.x, h, half.z), p.call(s * half.x, h, -half.z), b.x * s, w)
		g.quad(p.call(-half.x, 0, s * half.z), p.call(half.x, 0, s * half.z), p.call(half.x, h, s * half.z), p.call(-half.x, h, s * half.z), b.z * s, w)
		g.face(p.call(-half.x, h, s * half.z), p.call(half.x, h, s * half.z), p.call(0, h + rise, s * half.z), b.z * s, w)
		# The roof: planks or tiles as rows of slightly different colour, wider than the walls.
		var rows := 7
		for k in rows:
			var u0 := float(k) / rows
			var u1 := float(k + 1) / rows
			var e0 := 1.14 * (1.0 - u0)
			var e1 := 1.14 * (1.0 - u1)
			var hole: bool = barn and s > 0.0 and k >= 2 and k < 5
			var y0 := h + rise * (1.0 - e0) + 0.12
			var y1 := h + rise * (1.0 - e1) + 0.12
			var tone := _lin(roof.darkened(0.12 if k % 2 == 0 else 0.0))
			var out: Vector3 = b * Vector3(s * rise, half.x, 0)
			for part in ([[-1.1, 1.1]] if not hole else [[-1.1, 0.1 + 0.08 * k], [0.62 - 0.05 * k, 1.1]]):
				g.quad(p.call(s * half.x * e0, y0, half.z * float(part[0])), p.call(s * half.x * e0, y0, half.z * float(part[1])),
					p.call(s * half.x * e1, y1, half.z * float(part[1])), p.call(s * half.x * e1, y1, half.z * float(part[0])), out, tone)
	var dark := _lin(Color(0.09, 0.08, 0.09), 0.0 if not barn else 1.0)
	var frame := _lin(wall.lightened(0.35) if not barn else wall.darkened(0.35))
	for s in [-1.0, 1.0]:
		if barn:
			g.box(p.call(0, 1.7, s * half.z), Vector3(1.5, 1.7, 0.06), b, _lin(roof.darkened(0.45)))
		else:
			for q in [-0.55, 0.0, 0.55]:
				if s > 0.0 and q == 0.0:
					g.box(p.call(s * half.x, 1.45, 0), Vector3(0.07, 1.1, 0.55), b, _lin(roof.darkened(0.4)))
				else:
					g.box(p.call(s * half.x, 2.5, q * half.z), Vector3(0.05, 0.72, 0.58), b, frame)
					g.box(p.call(s * half.x, 2.5, q * half.z), Vector3(0.09, 0.58, 0.44), b, dark)
			g.box(p.call(0, 2.5, s * half.z), Vector3(0.6, 0.72, 0.05), b, frame)
			g.box(p.call(0, 2.5, s * half.z), Vector3(0.46, 0.58, 0.09), b, dark)
	if not barn:
		g.box(p.call(half.x * 0.45, h + rise * 0.85, half.z * 0.55), Vector3(0.38, 1.1, 0.38), b, _lin(roof.lerp(Color("8a8078"), 0.6)))

var sails: Node3D

func _mill(parent: Node3D, at: Vector3, wall: Color, roof: Color) -> void:
	var g := Geo.new()
	at.y = low(at.x, at.z) - 0.4
	g.bar(Vector3.ZERO, Vector3(0, 9.0, 0), 2.7, 1.8, 12, _lin(wall))
	g.bar(Vector3(0, 9.0, 0), Vector3(0, 11.0, 0), 2.1, 0.1, 12, _lin(roof))
	var face_ := (Vector3(engine.hills[0].x, 0, engine.hills[0].z) - Vector3(at.x, 0, at.z)).normalized()
	for k in 3:
		g.box(face_ * (2.35 - 0.22 * k) + Vector3(0, 2.2 + k * 2.4, 0), Vector3(0.4, 0.6, 0.12), Basis.looking_at(face_), _lin(Color(0.09, 0.08, 0.09), 0.0))
	var pm := mat(PROP, {"glow": float(mood.windows)})
	node(g.mesh(), parent, false, "mill", pm).position = at
	var s := Geo.new()
	var wood := _lin((mood.wood as Color).darkened(0.2))
	for k in 4:
		var u := Vector3(cos(TAU * k / 4.0), sin(TAU * k / 4.0), 0)
		var w := Vector3(-u.y, u.x, 0)
		s.quad(-w * 0.07, w * 0.07, u * 6.2 + w * 0.07, u * 6.2 - w * 0.07, Vector3.BACK, wood)
		s.quad(u * 1.2 + w * 0.1, u * 1.2 + w * 1.2, u * 6.1 + w * 1.2, u * 6.1 + w * 0.1, Vector3.BACK, _lin(Color("e6dcc4") if not skull else Color("5a2a9a")))
	sails = node(s.mesh(), parent, false, "mill", pm)
	sails.position = at + Vector3(0, 9.2, 0) + face_ * 2.4
	sails.basis = Basis.looking_at(-face_)
	cast(at.x, at.z, 3.0, 8.0, 0.4)

func tick(delta: float) -> void:
	if sails != null and is_instance_valid(sails):
		sails.rotate_object_local(Vector3.BACK, delta * (0.25 + 0.5 * engine.wind.length()))

# ---------- air ----------

func _air(parent: Node3D, r: RandomNumberGenerator) -> void:
	var fw: Vector3 = engine.forward(0)
	var right := fw.cross(Vector3.UP).normalized()
	# Smoke of a far battle.
	for k in 2:
		var q := QuadMesh.new()
		q.size = Vector2(64.0, 58.0) * (1.0 - 0.25 * k)
		var p: Vector3 = mid + fw * 215.0 + right * (-92.0 if k == 0 else 118.0)
		var mi := node(q, parent, false, "far smoke", mat(PLUME, {"tone": mood.plume, "seed": 0.3 * k, "fire": Color("ff7020") if not skull else Color("ff2bd6")}))
		mi.position = p + Vector3(0, 22.0 + q.size.y * 0.5 - 12.0, 0)
		mi.rotation.y = atan2(mid.x - p.x, mid.z - p.z)
	var mist: float = mood.mist
	if mist > 0.0:
		var mm := mat(MIST, {"tone": (mood.fog as Color).lerp(Color.WHITE, 0.25) if not skull else Color("5a2a9a"), "amount": mist})
		for k in (5 if few else 8):
			var q := QuadMesh.new()
			q.size = Vector2(r.randf_range(60.0, 90.0), r.randf_range(5.0, 9.0))
			var a := TAU * (k + r.randf() * 0.5) / 8.0
			var p := mid + Vector3(cos(a), 0, sin(a)) * r.randf_range(122.0, 138.0)
			p.y = 3.2
			var mi := node(q, parent, false, "mist", mm)
			mi.position = p
			mi.rotation.y = atan2(mid.x - p.x, mid.z - p.z)
