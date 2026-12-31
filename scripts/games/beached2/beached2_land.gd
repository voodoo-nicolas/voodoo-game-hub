extends RefCounted

## Beached 2: the look of the land and the sea (owner 2026-12-22: "work on the scenery, make sure its good,
## smooth contours, realistic, and beautiful"). The world (beached2_world.gd) owns the island's shape
## (`n_of`, `ground_h`, `coast`); this file makes what is drawn on it:
##   - the sand: a fine mesh with a shader (dry / damp / wet sand that follows the tide, a wrack line, grass
##     that fades in through noise instead of along the mesh's squares, fine ripples);
##   - the sea: depth colours, lacy foam, the sky's reflection towards the horizon, a glitter path under the sun;
##   - rocks made in code: rounded boulders with smooth shading and a stone shader (strata, bleached tops, a dark
##     wet skirt at the waterline). They replace the kits' flat grey blocks;
##   - a bamboo clump of thin canes with leaves (the kit's bamboo was four fat green posts).
## One Land per island (World.land) keeps the textures, meshes and materials it made.
## Everything is cheap on purpose: noise comes from two small textures, never from maths per pixel (the owner's
## PC is an Intel UHD 600).

## The same sum as World.coast(): `xz` in metres -> how far out (0 middle, 1 waterline at mean tide).
const COAST_GLSL := """
float coast_n(vec2 xz) {
	float xx = xz.x / 30.0;
	float zz = (xz.y + 7.0) / 17.0;
	vec2 q = abs(vec2(xx, zz));
	float n = pow(q.x * q.x * q.x + q.y * q.y * q.y, 1.0 / 3.0);
	float a = atan(zz, xx);
	float back = smoothstep(0.15, -0.35, sin(a));
	float s2 = sin(2.0 * a);
	float c = 1.0 + back * (0.09 * sin(2.0 * a + 0.7) + 0.06 * sin(3.0 * a + 2.1) + 0.035 * sin(5.0 * a + 0.3))
		+ 0.010 * sin(7.0 * a + 1.3) + 0.006 * sin(11.0 * a + 0.5) - 0.05 * s2 * s2;
	return n / c;
}
"""

const SAND_SHADER := """
shader_type spatial;
//lite
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D ripple_tex : repeat_enable, filter_linear_mipmap, hint_normal;
uniform sampler2D shade_tex : repeat_disable, filter_linear, hint_default_white;      // beached2_shade.gd
uniform vec4 shade_rect = vec4(-36.0, -28.0, 0.0139, 0.0238);
uniform vec3 sand_a : source_color = vec3(0.95, 0.86, 0.67);
uniform vec3 sand_b : source_color = vec3(0.86, 0.73, 0.51);
uniform vec3 grass_a : source_color = vec3(0.45, 0.60, 0.24);
uniform vec3 grass_b : source_color = vec3(0.20, 0.37, 0.14);
uniform vec3 bed : source_color = vec3(0.82, 0.86, 0.70);
uniform float level = 0.0;      // the tide (metres)
uniform float rain = 0.0;       // 1 = the whole beach is wet
uniform vec4 feet = vec4(0.0, 0.0, 0.0, 0.0);      // where she stands (x, z) and where her shadow falls from there
uniform float feet_on = 0.0;    // 0 = real shadows are on
uniform float caustic = 1.0;    // the net of light on the bed of the shallows
varying vec3 wp;
void vertex() {
	wp = VERTEX;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	float g = COLOR.g;
	float n1 = texture(noise_tex, wp.xz * 0.031).r;
	float n2 = texture(noise_tex, wp.xz * 0.19 + vec2(0.37, 0.11)).r;
	float n3 = texture(noise_tex, wp.xz * 1.63).r;
	vec3 dry = mix(sand_b, sand_a, smoothstep(0.22, 0.70, n1 * 0.6 + n2 * 0.4));
	dry *= 0.90 + 0.20 * n3;
	// shell crumbs and dark grains
	dry = mix(dry, vec3(1.0, 0.95, 0.88), smoothstep(0.735, 0.80, n3) * 0.7);
	dry *= 1.0 - 0.28 * smoothstep(0.27, 0.20, n3);
	float hw = wp.y - level;                                   // height above the water right now
	float lap = 0.035 * sin(TIME * 0.8 + wp.x * 0.27 + n1 * 6.0);   // the last film of each wave
	float damp = 1.0 - smoothstep(0.08, 0.50 + 0.22 * (n2 - 0.5), hw);
	float wet = 1.0 - smoothstep(0.0, 0.07 + lap, hw);
	damp = max(damp, rain * 0.85);
	vec3 col = mix(dry, dry * vec3(0.78, 0.71, 0.60), damp);
	col = mix(col, dry * vec3(0.58, 0.53, 0.47), wet);
	// the wrack line: dark specks of weed and shell where the last high tide stopped
	float wr = smoothstep(0.022, 0.0, abs(hw - 0.50 - 0.16 * (n2 - 0.5))) * smoothstep(0.58, 0.70, n3);
	col = mix(col, vec3(0.24, 0.18, 0.10), wr * 0.55);
	// grass comes in through the noise, in tufts, not along a line; dark earth shows at its edge
	float gg = g + (n2 - 0.5) * 0.55 + (n3 - 0.5) * 0.25;
	col = mix(col, dry * vec3(0.62, 0.52, 0.38), smoothstep(0.28, 0.44, gg) * 0.6);
	float gm = smoothstep(0.40, 0.62, gg);
	vec3 grass = mix(grass_b, grass_a, smoothstep(0.25, 0.75, n1 * 0.5 + n3 * 0.5)) * (0.70 + 0.50 * n2);
	col = mix(col, grass, gm);
	// under the water the bed is paler and a little green, with a moving net of light
	float under = smoothstep(0.02, -0.25, hw);
	col = mix(col, bed, smoothstep(0.0, -1.4, hw) * 0.7);
	if (under > 0.01) {
		float net = 1.0 - abs(textureLod(noise_tex, wp.xz * 0.29 + vec2(TIME * 0.021, TIME * 0.013), 0.5).r + n2 - 1.0) * 5.5;
		col *= 1.0 + 0.55 * caustic * under * smoothstep(0.45, 1.0, net);
	}
	// painted shade: where things touch the ground, and what the sun throws when there are no real shadows
	float lit = texture(shade_tex, (wp.xz - shade_rect.xy) * shade_rect.zw).r;
	vec2 q = wp.xz - feet.xy;
	float along = clamp(dot(q, feet.zw) / max(dot(feet.zw, feet.zw), 0.001), 0.0, 1.0);
	float off = length(q - feet.zw * along) / mix(0.24, 0.17, along);
	lit *= 1.0 - feet_on * 0.50 * smoothstep(1.35, 0.55, off);
	lit *= 1.0 - 0.40 * smoothstep(0.46, 0.10, length(q));
	col *= mix(vec3(0.34, 0.37, 0.50), vec3(1.0), lit);      // shade is cool, not just darker
	float gloss = max(wet, damp * 0.35) * (1.0 - gm);
#ifdef LITE
	// weak chips: no ripples in the light and no real shine, only the sky's brightness on wet sand
	float slope = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = col + vec3(0.16, 0.20, 0.22) * gloss * slope * slope;
#else
	ALBEDO = col;
	ROUGHNESS = mix(0.96, 0.18, gloss);
	SPECULAR = mix(0.20, 0.65, gloss);
	NORMAL_MAP = texture(ripple_tex, wp.xz * 0.55).rgb;
	NORMAL_MAP_DEPTH = mix(0.38, 0.08, max(damp, gm));
#endif
}
"""

const SEA_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D wave_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 shallow : source_color = vec3(0.42, 0.90, 0.84);
uniform vec3 mid : source_color = vec3(0.10, 0.66, 0.78);
uniform vec3 deep : source_color = vec3(0.04, 0.33, 0.60);
uniform vec3 horizon_col : source_color = vec3(0.8, 0.93, 0.95);
uniform vec3 top_col : source_color = vec3(0.24, 0.6, 0.84);
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 far_col : source_color = vec3(0.27, 0.53, 0.72);   // the open sea far out (the sky dome uses it too)
uniform vec3 fog_col : source_color = vec3(0.8, 0.93, 0.95);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_col : source_color = vec3(1.0, 0.95, 0.8);
uniform float sun_on = 1.0;
uniform float fog_d = 0.0015;
uniform float amp = 0.4;
uniform float night = 0.0;
uniform float level = 0.0;
varying vec3 wp;
""" + COAST_GLSL + """
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float n = coast_n(wp.xz);
	float o = n - 1.0;
	float depth = level + 2.3 * o + 9.0 * max(o, 0.0) * max(o, 0.0);   // metres of water here (the sand's own slope)
	float d = (o + level / 2.3) * 17.0;                                  // about metres out from the waterline
	vec3 to_cam = CAMERA_POSITION_WORLD - wp;
	float dist = length(to_cam.xz);
	vec3 v = normalize(to_cam);
	// three layers of waves, the long ones drawn out along the shore: their slopes tilt the water's mirror.
	// The small ones die with distance (they would only shimmer), the long ones carry on to the horizon
	// how sharp a picture to read is worked out from the distance: left to itself the chip goes by the long way of a
	// pixel lying flat on the sea and blurs every wave into one blue slab a few metres out (2026-12-30)
	float lod = log2(max(dist, 1.0)) - 1.6;
	float w1 = texture(noise_tex, wp.xz * 0.043 + vec2(TIME * 0.011, TIME * 0.006)).r;
	vec2 s1 = textureLod(wave_tex, wp.xz * vec2(0.17, 0.30) + vec2(TIME * 0.020, -TIME * 0.030), lod - 0.4).rg - 0.5;
	vec2 s2 = textureLod(wave_tex, wp.xz * vec2(0.050, 0.095) + vec2(-TIME * 0.009, -TIME * 0.016), lod - 2.0).rg - 0.5;
	vec2 s3 = textureLod(wave_tex, wp.xz * vec2(0.011, 0.024) + vec2(TIME * 0.002, -TIME * 0.005), lod - 4.0).rg - 0.5;
	vec2 slope = (s1 * 1.2 * exp(-dist * 0.030) + s2 * 1.6 * exp(-dist * 0.006) + s3 * 1.7) * (0.65 + amp * 0.75);
	vec3 col = mix(shallow, mid, smoothstep(0.0, 1.0, depth));
	col = mix(col, deep, smoothstep(0.7, 3.4, depth));
	col *= 0.90 + 0.20 * w1;
	col *= 1.0 - slope.y * 0.75;                                         // the side of a wave that faces you is darker
	col += (mid - col) * 0.35 * clamp(-slope.y * 2.0, 0.0, 1.0);         // light comes through the crests
	col *= tint;
	// the sky in the water: more of it the flatter you look, pale near the horizon, blue from higher up
	vec3 nrm = normalize(vec3(slope.x, 1.0, slope.y));
	float fres = pow(1.0 - clamp(dot(v, nrm), 0.0, 1.0), 4.0);
	vec3 r = reflect(-v, nrm);
	vec3 sky = mix(horizon_col, top_col, sqrt(clamp(r.y * 1.3, 0.0, 1.0)));
	col = mix(col, sky, clamp(fres * 0.72 + 0.03, 0.0, 0.72));
	// the sun's glitter path by day, a few plankton glints by night
	float sd = max(dot(r, normalize(sun_dir)), 0.0);
	col += sun_col * (pow(sd, 180.0) * 2.2 + pow(sd, 18.0) * 0.10) * sun_on;
	float lace = texture(noise_tex, wp.xz * 0.36 + vec2(TIME * 0.025, TIME * 0.012)).r;
	float glint = smoothstep(0.80, 0.93, lace) * pow(max(0.0, sin(TIME * 1.4 + w1 * 31.0)), 6.0);
	col += vec3(0.25, 0.95, 0.85) * glint * night * 0.5 * (1.0 - smoothstep(4.0, 30.0, d));
	// rollers that follow the shore, glow green as they rise and break up into lace as they die on the sand
	float wob = (w1 - 0.5) * 5.0;
	float ph = d * 1.7 + wob + TIME * (0.9 + amp * 0.9);
	float band = sin(ph);
	float near = 1.0 - smoothstep(0.3, 4.0 + amp * 5.0, d);
	col += (shallow * tint - col) * 0.30 * smoothstep(0.1, 0.9, sin(ph + 1.1)) * (1.0 - smoothstep(2.0, 12.0, d)) * step(0.0, d);
	float foam = smoothstep(0.78 - amp * 0.2, 1.0, band + (lace - 0.5) * 0.8) * near * step(0.0, d) * smoothstep(0.30, 0.55, lace + 0.12);
	float trail = smoothstep(0.54, 0.62, lace) * smoothstep(-0.7, 0.6, sin(ph - 0.9)) * near * step(0.0, d) * 0.45;      // what a wave leaves behind it
	float edge = (1.0 - smoothstep(0.0, 0.40 + 0.35 * lace, d)) * step(-0.3, d);
	float caps = smoothstep(0.62, 0.75, w1 + slope.y * 0.5) * smoothstep(0.60, 0.72, lace) * smoothstep(0.45, 0.9, amp) * smoothstep(6.0, 14.0, d);
	float white = clamp(foam * 0.85 + trail + edge * 0.85 + caps * 0.8, 0.0, 1.0);
	col = mix(col, vec3(1.0) * mix(tint, vec3(1.0), 0.35), white);
	// far out it settles to the open-sea colour, then the weather's haze: the sky dome paints the same colour
	// under its horizon, so the sea never ends and meets the sky in one clean line (owner 2026-12-15)
	vec3 far = far_col * (1.0 - slope.y * 1.1 * (1.0 - smoothstep(180.0, 430.0, dist)));
	col = mix(col, far, smoothstep(70.0, 400.0, dist));
	col = mix(col, fog_col, 1.0 - exp(-fog_d * min(dist, 440.0)));
	ALBEDO = col;
	ALPHA = clamp(mix(0.22, 1.0, smoothstep(0.0, 1.5, depth)) + white * 0.6 + fres * 0.3, 0.0, 1.0);
}
"""

const ROCK_SHADER := """
shader_type spatial;
//lite
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D relief_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 rock_a : source_color = vec3(0.72, 0.68, 0.61);
uniform vec3 rock_b : source_color = vec3(0.56, 0.53, 0.50);
uniform vec3 moss : source_color = vec3(0.40, 0.47, 0.22);
uniform float level = 0.0;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 b = pow(abs(wn), vec3(4.0));
	b /= (b.x + b.y + b.z);
	float n1 = texture(noise_tex, vec2(wp.x + wp.z * 0.6, wp.y + (wp.z - wp.x) * 0.35) * 0.27).r;      // big soft stains: one skewed read does for every side
	// the relief: slopes read from the ripple picture, pushed into the surface and into its colour (worn edges
	// light, cracks dark)
	vec2 fx = texture(relief_tex, wp.zy * vec2(0.42, 0.62)).rg - 0.5;
	vec2 fy = texture(relief_tex, wp.xz * 0.45).rg - 0.5;
	vec2 fz = texture(relief_tex, wp.xy * vec2(0.42, 0.62)).rg - 0.5;
	vec2 f = fx * b.x + fy * b.y + fz * b.z;
	float n2 = clamp(0.5 + (f.x + f.y) * 1.3, 0.0, 1.0);
	float strata = sin(wp.y * 5.2 + n1 * 9.0 + (wp.x + wp.z) * 0.25);
	vec3 col = mix(rock_b, rock_a, smoothstep(0.20, 0.80, n1));
	col *= 0.86 + 0.28 * n2;
	col *= 0.92 + 0.10 * strata;
	float crack = smoothstep(0.032, 0.0, abs(n1 - 0.46)) * (1.0 - b.y);
	col *= 1.0 - 0.48 * crack;
	float top = smoothstep(0.35, 0.85, wn.y);
	col = mix(col, col * vec3(1.32, 1.27, 1.14), top * 0.7);                  // bleached by the sun
	col = mix(col, moss * (0.7 + 0.6 * n2), top * smoothstep(0.60, 0.74, n1) * 0.45);      // lichen on the flats
	col *= 0.70 + 0.30 * smoothstep(-0.5, 0.35, wn.y);                        // undersides see the sand, not the sky
	float hw = wp.y - level;
	float wet = 1.0 - smoothstep(0.02, 0.55, hw + (n2 - 0.5) * 0.35);       // the dark wet skirt at the waterline
	col = mix(col, col * 0.48 + vec3(0.0, 0.03, 0.015), wet);
	vec3 nw = wn + (vec3(0.0, fx.g, fx.r) * b.x + vec3(fy.r, 0.0, fy.g) * b.y + vec3(fz.r, fz.g, 0.0) * b.z) * 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ALBEDO = col;
#ifndef LITE
	ROUGHNESS = mix(0.93, 0.35, wet);
	SPECULAR = mix(0.25, 0.6, wet);
#endif
}
"""

## The dark inside the cave: black in the middle, the rock's own shade towards its rim.
const CAVE_SHADER := """
shader_type spatial;
render_mode unshaded;
uniform vec3 rim : source_color = vec3(0.20, 0.18, 0.17);
uniform float light = 1.0;
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	ALBEDO = mix(vec3(0.006, 0.006, 0.010), rim * light, f);
}
"""

var _noise: NoiseTexture2D
var _ripple: NoiseTexture2D
var _wave: NoiseTexture2D
var _rocks := {}      # "seed:detail" -> ArrayMesh
var _rock_mat: ShaderMaterial
var _bamboo: ArrayMesh

## One soft grey cloud texture, tiled: every shader here reads its noise from it.
func noise_tex() -> NoiseTexture2D:
	if _noise == null:
		_noise = NoiseTexture2D.new()
		_noise.width = 256
		_noise.height = 256
		_noise.seamless = true
		_noise.generate_mipmaps = true
		var fn := FastNoiseLite.new()
		fn.seed = 11
		fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		fn.frequency = 0.022
		fn.fractal_octaves = 4
		_noise.noise = fn
	return _noise

## Fine wind ripples for the dry sand (a normal map).
func ripple_tex() -> NoiseTexture2D:
	if _ripple == null:
		_ripple = NoiseTexture2D.new()
		_ripple.width = 256
		_ripple.height = 256
		_ripple.seamless = true
		_ripple.as_normal_map = true
		_ripple.bump_strength = 3.5
		_ripple.generate_mipmaps = true
		var fn := FastNoiseLite.new()
		fn.seed = 5
		fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		fn.frequency = 0.05
		fn.fractal_octaves = 3
		_ripple.noise = fn
	return _ripple

## Wave slopes for the sea's mirror (a normal map; only its red and green are read).
func wave_tex() -> NoiseTexture2D:
	if _wave == null:
		_wave = NoiseTexture2D.new()
		_wave.width = 256
		_wave.height = 256
		_wave.seamless = true
		_wave.as_normal_map = true
		_wave.bump_strength = 9.0
		_wave.generate_mipmaps = true
		var fn := FastNoiseLite.new()
		fn.seed = 23
		fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		fn.frequency = 0.03
		fn.fractal_octaves = 3
		_wave.noise = fn
	return _wave

func _shader_mat(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = code
	m.shader = sh
	return m

## The lightest picture (World.quality 2) has its own sand and stone: same look, but no shine to work out and, on
## the sand, no ripples in the light.
const LITE := "#define LITE\nrender_mode specular_disabled, diffuse_lambert;\n"
var lite := false      # set before the first material is made, then by set_lite
var _lite := {}      # material -> [full shader, light shader]

func set_lite(on: bool) -> void:
	lite = on
	for m: ShaderMaterial in _lite:
		var two: Array = _lite[m]
		if two[int(on)] == null:
			two[int(on)] = Shader.new()
			two[int(on)].code = String(two[2]).replace("//lite", LITE if on else "")      # no line end in the search: git gives these files either kind
		m.shader = two[int(on)]

func _two_way(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	_lite[m] = [null, null, code]
	set_lite(lite)
	return m

func sand_material() -> ShaderMaterial:
	var m := _two_way(SAND_SHADER)
	m.set_shader_parameter("noise_tex", noise_tex())
	m.set_shader_parameter("ripple_tex", ripple_tex())
	return m

func sea_material() -> ShaderMaterial:
	var m := _shader_mat(SEA_SHADER)
	m.set_shader_parameter("noise_tex", noise_tex())
	m.set_shader_parameter("wave_tex", wave_tex())
	return m

## One stone material for every rock (the tide reaches it through `level`).
func rock_material() -> ShaderMaterial:
	if _rock_mat == null:
		_rock_mat = _two_way(ROCK_SHADER)
		_rock_mat.set_shader_parameter("noise_tex", noise_tex())
		_rock_mat.set_shader_parameter("relief_tex", wave_tex())
	return _rock_mat

## The island's ground as one mesh: `cell` metres a square, heights from `height` (island units -> metres),
## the grass share in the vertex colour's green (the shader breaks its edge up).
func terrain_mesh(height: Callable, dist: Callable, units: float, cell := 0.5) -> ArrayMesh:
	var x0 := -52.0
	var z0 := -42.0
	var nx := int(104.0 / cell)
	var nz := int(76.0 / cell)
	var hs := PackedFloat32Array()
	hs.resize((nx + 1) * (nz + 1))
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var norms := PackedVector3Array()
	verts.resize(hs.size())
	cols.resize(hs.size())
	norms.resize(hs.size())
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.09
	for j in nz + 1:
		for i in nx + 1:
			var x := x0 + float(i) * cell
			var z := z0 + float(j) * cell
			var p := Vector2(x, z) * units
			var k := j * (nx + 1) + i
			var n: float = dist.call(p)
			var h: float = -3.0 if n > 1.6 else height.call(p)      # far out the bed is flat: no need to ask
			hs[k] = h
			verts[k] = Vector3(x, h, z)
			var kn := noise.get_noise_2d(x, z)
			var g := smoothstep(-9.5, -14.0, z + kn * 3.0) * (1.0 - smoothstep(0.76, 0.9, n))
			cols[k] = Color(clampf(n * 0.5, 0.0, 1.0), g, 0.0)
	for j in nz + 1:      # normals from the height grid itself (four neighbours)
		for i in nx + 1:
			var k := j * (nx + 1) + i
			var hl := hs[k - 1] if i > 0 else hs[k]
			var hr := hs[k + 1] if i < nx else hs[k]
			var hu := hs[k - nx - 1] if j > 0 else hs[k]
			var hd := hs[k + nx + 1] if j < nz else hs[k]
			norms[k] = Vector3(hl - hr, 2.0 * cell, hu - hd).normalized()
	var idx := PackedInt32Array()
	idx.resize(nx * nz * 6)
	var w := 0
	for j in nz:
		for i in nx:
			var a := j * (nx + 1) + i
			# nothing under the deep sea, where the water hides it: half the squares, and no sand lit for nothing
			if cols[a].r > 0.68 and cols[a + 1].r > 0.68 and cols[a + nx + 1].r > 0.68 and cols[a + nx + 2].r > 0.68:
				continue
			idx[w] = a
			idx[w + 1] = a + 1
			idx[w + 2] = a + nx + 1
			idx[w + 3] = a + 1
			idx[w + 4] = a + nx + 2
			idx[w + 5] = a + nx + 1
			w += 6
	idx.resize(w)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh

## A boulder about 2 units across: a ball pushed about by noise, sliced by a few flat faces (so it reads as stone,
## not as a potato), flat underneath, with smooth shading. The same `seed` gives the same rock.
func rock_mesh(seed: int, detail := 1) -> ArrayMesh:
	var key := "%d:%d" % [seed, detail]
	if _rocks.has(key):
		return _rocks[key]
	var rings := 10 * detail + 4
	var segs := 16 * detail + 6
	var rng := RandomNumberGenerator.new()
	rng.seed = 9000 + seed
	var noise := FastNoiseLite.new()
	noise.seed = seed
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.55
	noise.fractal_octaves = 3
	var cuts: Array = []
	for c in (6 if detail < 2 else 15):      # the cave's cliffs: many flat faces, like broken stone (owner 2026-12-30)
		var nk := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.25, 0.9), rng.randf_range(-1.0, 1.0)).normalized()
		cuts.append([nk, rng.randf_range(0.62, 0.92)])
	var verts := PackedVector3Array()
	verts.append(Vector3.ZERO)      # the top, set below like any other point
	for r in range(1, rings):
		for s in segs:
			verts.append(Vector3.ZERO)
	verts.append(Vector3.ZERO)
	for k in verts.size():
		var dir: Vector3
		if k == 0:
			dir = Vector3.UP
		elif k == verts.size() - 1:
			dir = Vector3.DOWN
		else:
			var r := (k - 1) / segs + 1
			var s := (k - 1) % segs
			var lat := PI * float(r) / float(rings)
			var lon := TAU * float(s) / float(segs)
			dir = Vector3(sin(lat) * cos(lon), cos(lat), sin(lat) * sin(lon))
		var pt := dir * (1.0 + 0.24 * noise.get_noise_3dv(dir * 1.6) + 0.07 * noise.get_noise_3dv(dir * 5.3 + Vector3(9.1, 0.0, 3.3)))
		for c in cuts:
			var over: float = pt.dot(c[0]) - float(c[1])
			if over > 0.0:
				pt -= c[0] * over * 0.82
		if pt.y < -0.5:      # sits on the ground
			pt.y = -0.5 + (pt.y + 0.5) * 0.12
		verts[k] = pt
	var idx := PackedInt32Array()
	var last := verts.size() - 1
	for s in segs:
		var s1 := (s + 1) % segs
		idx.append_array(PackedInt32Array([0, 1 + s, 1 + s1]))
		var base := 1 + (rings - 2) * segs
		idx.append_array(PackedInt32Array([last, base + s1, base + s]))
	for r in rings - 2:
		for s in segs:
			var s1 := (s + 1) % segs
			var a := 1 + r * segs + s
			var b := 1 + r * segs + s1
			var c2 := 1 + (r + 1) * segs + s
			var d := 1 + (r + 1) * segs + s1
			idx.append_array(PackedInt32Array([a, c2, b, b, c2, d]))
	var norms := PackedVector3Array()
	norms.resize(verts.size())
	for t in range(0, idx.size(), 3):
		var fa := verts[idx[t]]
		var fn := (verts[idx[t + 1]] - fa).cross(verts[idx[t + 2]] - fa)
		var mid := fa + verts[idx[t + 1]] + verts[idx[t + 2]]
		if fn.dot(mid) > 0.0:      # Godot's front faces run clockwise: this cross product must point INTO the rock
			var sw := idx[t + 1]
			idx[t + 1] = idx[t + 2]
			idx[t + 2] = sw
			fn = -fn
		for q in 3:
			norms[idx[t + q]] -= fn      # the shading normal points out
	for k in norms.size():
		norms[k] = norms[k].normalized()
	# each face keeps part of its own flatness: planes and edges read as stone, not as clay
	var fv := PackedVector3Array()
	var fns := PackedVector3Array()
	for t in range(0, idx.size(), 3):
		var face := -(verts[idx[t + 1]] - verts[idx[t]]).cross(verts[idx[t + 2]] - verts[idx[t]]).normalized()
		for q in 3:
			fv.append(verts[idx[t + q]])
			fns.append((norms[idx[t + q]] * 0.55 + face * 0.45).normalized())
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = fv
	arr[Mesh.ARRAY_NORMAL] = fns
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_rocks[key] = mesh
	return mesh

## A broken pillar of stone, 1 unit tall and about 1 wide: seven flat sides, a slanted top. The cave is built of them.
func crag_mesh(seed: int) -> ArrayMesh:
	var key := "crag%d" % seed
	if _rocks.has(key):
		return _rocks[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 700 + seed
	var sides := 7
	var ys := [-0.1, 0.34, 0.68, 0.90]
	var tilt := Vector2(rng.randf_range(-0.22, 0.22), rng.randf_range(-0.22, 0.22))
	var rows: Array = []
	var turn: Array = []
	var reach: Array = []
	for s in sides:
		turn.append(TAU * (s + rng.randf_range(-0.28, 0.28)) / sides)
		reach.append(rng.randf_range(0.42, 0.56))
	for j in ys.size():
		var row := PackedVector3Array()
		for s in sides:
			var r: float = float(reach[s]) * [1.08, 0.98, 0.86, 0.62][j] * rng.randf_range(0.93, 1.07)
			var x := cos(turn[s]) * r
			var z := sin(turn[s]) * r
			row.append(Vector3(x, float(ys[j]) + (x * tilt.x + z * tilt.y) * float(ys[j]) + (rng.randf_range(-0.05, 0.05) if j in [1, 2] else 0.0), z))
		rows.append(row)
	var peak := Vector3(rng.randf_range(-0.1, 0.1), 1.0, rng.randf_range(-0.1, 0.1))
	var fv := PackedVector3Array()
	var fns := PackedVector3Array()
	var tri := func(a: Vector3, b: Vector3, c: Vector3) -> void:
		var nm := (b - a).cross(c - a).normalized()
		var mid := (a + b + c) / 3.0 - Vector3(0, 0.45, 0)
		if nm.dot(mid) > 0.0:      # clockwise from outside
			var t := b
			b = c
			c = t
		else:
			nm = -nm
		for p: Vector3 in [a, b, c]:
			fv.append(p)
			fns.append((nm * 0.82 + Vector3(p.x, 0.1, p.z).normalized() * 0.18).normalized())
	for j in rows.size() - 1:
		for s in sides:
			var s1 := (s + 1) % sides
			tri.call(rows[j][s], rows[j][s1], rows[j + 1][s1])
			tri.call(rows[j][s], rows[j + 1][s1], rows[j + 1][s])
	for s in sides:
		tri.call(rows[-1][s], rows[-1][(s + 1) % sides], peak)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = fv
	arr[Mesh.ARRAY_NORMAL] = fns
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_rocks[key] = mesh
	return mesh

func crag(seed: int, wide: float, tall: float) -> Node3D:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = crag_mesh(seed)
	mi.material_override = rock_material()
	mi.scale = Vector3(wide, tall, wide)
	n.add_child(mi)
	return n

## A boulder standing on the ground at its own centre: `size` = its width, `tall` = its height, `deep` = its depth (m).
func rock(seed: int, size: float, tall: float, deep := 0.0, detail := 1) -> Node3D:
	var pivot := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = rock_mesh(seed, detail)
	mi.material_override = rock_material()
	var b: AABB = mi.mesh.get_aabb()
	var sc := Vector3(size / b.size.x, tall / b.size.y, (deep if deep > 0.0 else size) / b.size.z)
	mi.scale = sc
	mi.position = Vector3(-(b.position.x + b.size.x / 2.0) * sc.x, -b.position.y * sc.y, -(b.position.z + b.size.z / 2.0) * sc.z)
	pivot.add_child(mi)
	return pivot

func cave_material() -> ShaderMaterial:
	return _shader_mat(CAVE_SHADER)

## (Retired 2026-12-30: Flora.bamboo draws the clump now.) A few bamboo canes with leaves, 1 unit tall (the world's `_fit` scales it): one mesh, two surfaces.
func bamboo() -> Node3D:
	if _bamboo == null:
		var rng := RandomNumberGenerator.new()
		rng.seed = 77
		var canes := SurfaceTool.new()
		canes.begin(Mesh.PRIMITIVE_TRIANGLES)
		var leaves := SurfaceTool.new()
		leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 5:
			var h := rng.randf_range(0.72, 1.0)
			var cm := CylinderMesh.new()
			cm.top_radius = 0.007
			cm.bottom_radius = 0.013
			cm.height = h
			cm.radial_segments = 6
			cm.rings = 0
			var ang := TAU * k / 5.0 + rng.randf_range(-0.4, 0.4)
			var foot := Vector3(cos(ang), 0.0, sin(ang)) * rng.randf_range(0.02, 0.085)
			var lean := Basis(Vector3(sin(ang), 0.0, -cos(ang)), rng.randf_range(0.02, 0.10))
			var xf := Transform3D(lean, foot) * Transform3D(Basis.IDENTITY, Vector3(0.0, h / 2.0, 0.0))
			canes.append_from(cm, 0, xf)
			for l in 14:      # leaf sprays up the top half
				var at := rng.randf_range(0.42, 1.0) * h
				var q := QuadMesh.new()
				q.size = Vector2(rng.randf_range(0.04, 0.075), 0.008)
				var turn := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.FORWARD, rng.randf_range(-0.9, 0.35))
				var lx := Transform3D(lean, foot) * Transform3D(turn, Vector3(0.0, at, 0.0)) * Transform3D(Basis.IDENTITY, Vector3(q.size.x / 2.0, 0.0, 0.0))
				leaves.append_from(q, 0, lx)
		var cane_mat := StandardMaterial3D.new()
		cane_mat.albedo_color = Color("9cb24a")
		cane_mat.roughness = 0.6
		var gt := GradientTexture2D.new()      # a darker ring at each joint
		var gr := Gradient.new()
		gr.offsets = PackedFloat32Array([0.0, 0.80, 0.90, 1.0])
		gr.colors = PackedColorArray([Color(1, 1, 1), Color(0.96, 0.98, 0.9), Color(0.55, 0.6, 0.4), Color(1, 1, 1)])
		gt.gradient = gr
		gt.width = 4
		gt.height = 64
		gt.fill_from = Vector2(0, 0)
		gt.fill_to = Vector2(0, 1)
		cane_mat.albedo_texture = gt
		cane_mat.uv1_scale = Vector3(1, 18, 1)
		var leaf_mat := StandardMaterial3D.new()
		leaf_mat.albedo_color = Color("5c9a2e")
		leaf_mat.roughness = 0.8
		leaf_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_bamboo = ArrayMesh.new()
		canes.commit(_bamboo)
		leaves.generate_normals()
		leaves.commit(_bamboo)
		_bamboo.surface_set_material(0, cane_mat)
		_bamboo.surface_set_material(1, leaf_mat)
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = _bamboo
	n.add_child(mi)
	return n
