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
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D ripple_tex : repeat_enable, filter_linear_mipmap, hint_normal;
uniform vec3 sand_a : source_color = vec3(0.93, 0.85, 0.66);
uniform vec3 sand_b : source_color = vec3(0.85, 0.74, 0.52);
uniform vec3 grass_a : source_color = vec3(0.44, 0.64, 0.26);
uniform vec3 grass_b : source_color = vec3(0.24, 0.46, 0.17);
uniform vec3 bed : source_color = vec3(0.80, 0.80, 0.64);
uniform float level = 0.0;      // the tide (metres)
uniform float rain = 0.0;       // 1 = the whole beach is wet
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
	vec3 dry = mix(sand_b, sand_a, smoothstep(0.25, 0.75, n1));
	dry *= 0.90 + 0.20 * n3;
	dry = mix(dry, dry * vec3(0.95, 0.91, 0.84), smoothstep(0.5, 0.75, n2) * 0.55);
	float hw = wp.y - level;                                   // height above the water right now
	float lap = 0.035 * sin(TIME * 0.8 + wp.x * 0.27 + n1 * 6.0);   // the last film of each wave
	float damp = 1.0 - smoothstep(0.08, 0.50 + 0.22 * (n2 - 0.5), hw);
	float wet = 1.0 - smoothstep(0.0, 0.07 + lap, hw);
	damp = max(damp, rain * 0.85);
	vec3 col = mix(dry, dry * vec3(0.76, 0.70, 0.60), damp);
	col = mix(col, dry * vec3(0.56, 0.52, 0.47), wet);
	// the wrack line: dark specks of weed and shell where the last high tide stopped
	float wr = smoothstep(0.045, 0.0, abs(hw - 0.50 - 0.10 * (n2 - 0.5))) * step(0.60, n3);
	col = mix(col, vec3(0.20, 0.15, 0.09), wr * 0.6);
	// grass comes in through the noise, in tufts, not along a line
	float gm = smoothstep(0.40, 0.62, g + (n2 - 0.5) * 0.55 + (n3 - 0.5) * 0.25);
	vec3 grass = mix(grass_b, grass_a, n1) * (0.78 + 0.44 * n3);
	col = mix(col, grass, gm);
	// under the water the bed is paler and a little green
	col = mix(col, bed, smoothstep(0.0, -1.4, hw) * 0.7);
	ALBEDO = col;
	float gloss = max(wet, damp * 0.35) * (1.0 - gm);
	ROUGHNESS = mix(0.96, 0.22, gloss);
	SPECULAR = mix(0.25, 0.65, gloss);
	NORMAL_MAP = texture(ripple_tex, wp.xz * 0.55).rgb;
	NORMAL_MAP_DEPTH = mix(0.30, 0.08, max(damp, gm));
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
	// two layers of slow swell: their sum shades the water, their slopes tilt its mirror
	vec2 u1 = wp.xz * 0.043 + vec2(TIME * 0.011, TIME * 0.006);
	vec2 u2 = wp.xz * 0.117 - vec2(TIME * 0.015, -TIME * 0.009);
	float w1 = texture(noise_tex, u1).r;
	float w2 = texture(noise_tex, u2).r;
	vec2 slope = (texture(wave_tex, u1 * 2.3).rg + texture(wave_tex, u2 * 2.9).rg - 1.0) * (0.35 + amp * 0.5);
	vec3 col = mix(shallow, mid, smoothstep(0.0, 1.0, depth));
	col = mix(col, deep, smoothstep(0.7, 3.2, depth));
	col *= 0.93 + 0.14 * (w1 + w2 - 1.0) * (0.6 + amp);
	col *= tint;
	// the sky in the water: more of it the flatter you look
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	vec3 nrm = normalize(vec3(slope.x, 1.0, slope.y));
	float fres = pow(1.0 - clamp(dot(v, nrm), 0.0, 1.0), 4.0);
	col = mix(col, horizon_col * mix(tint, vec3(1.0), 0.4), fres * 0.62);
	// the sun's glitter path by day, a few plankton glints by night
	vec3 r = reflect(-v, nrm);
	float sd = max(dot(r, normalize(sun_dir)), 0.0);
	col += sun_col * (pow(sd, 240.0) * 1.5 + pow(sd, 22.0) * 0.05) * sun_on;
	float glint = smoothstep(0.80, 0.93, texture(noise_tex, wp.xz * 0.71 + vec2(TIME * 0.02, 0.0)).r)
		* pow(max(0.0, sin(TIME * 1.4 + w1 * 31.0)), 6.0);
	col += vec3(0.25, 0.95, 0.85) * glint * night * 0.5 * (1.0 - smoothstep(4.0, 30.0, d));
	// rollers that follow the shore and break up into lace as they die on the sand
	float lace = texture(noise_tex, wp.xz * 0.36 + vec2(TIME * 0.025, TIME * 0.012)).r;
	float wob = (w1 - 0.5) * 5.0;
	float band = sin(d * 1.7 + wob + TIME * (0.9 + amp * 0.9));
	float foam = smoothstep(0.78 - amp * 0.2, 1.0, band + (lace - 0.5) * 0.8)
		* (1.0 - smoothstep(0.3, 4.0 + amp * 5.0, d)) * step(0.0, d) * smoothstep(0.30, 0.55, lace + 0.12);
	float edge = (1.0 - smoothstep(0.0, 0.40 + 0.35 * lace, d)) * step(-0.3, d);
	float white = clamp(foam * 0.8 + edge * 0.85, 0.0, 1.0);
	col = mix(col, vec3(1.0) * mix(tint, vec3(1.0), 0.35), white);
	// far out it settles to the open-sea colour, then the weather's haze: the sky dome paints the same colour
	// under its horizon, so the sea never ends and meets the sky in one clean line (owner 2026-12-15)
	float dist = length(wp.xz - CAMERA_POSITION_WORLD.xz);
	col = mix(col, far_col, smoothstep(40.0, 300.0, dist));
	col = mix(col, fog_col, 1.0 - exp(-fog_d * min(dist, 440.0)));
	ALBEDO = col;
	ALPHA = clamp(mix(0.30, 0.97, smoothstep(0.0, 1.3, depth)) + white * 0.5 + fres * 0.3, 0.0, 1.0);
}
"""

const ROCK_SHADER := """
shader_type spatial;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 rock_a : source_color = vec3(0.60, 0.56, 0.50);
uniform vec3 rock_b : source_color = vec3(0.46, 0.43, 0.41);
uniform vec3 moss : source_color = vec3(0.40, 0.47, 0.22);
uniform float level = 0.0;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
float tri(vec3 p, vec3 b, float s) {
	return texture(noise_tex, p.zy * s).r * b.x + texture(noise_tex, p.xz * s).r * b.y + texture(noise_tex, p.xy * s).r * b.z;
}
void fragment() {
	vec3 b = pow(abs(wn), vec3(4.0));
	b /= (b.x + b.y + b.z);
	float n1 = tri(wp, b, 0.27);
	float n2 = tri(wp, b, 1.9);
	float strata = 0.5 + 0.5 * sin(wp.y * 6.0 + n1 * 7.0);
	vec3 col = mix(rock_b, rock_a, smoothstep(0.15, 0.85, n1));
	col *= 0.88 + 0.22 * n2;
	col *= 1.0 - strata * 0.10;
	float top = smoothstep(0.45, 0.9, wn.y);
	col = mix(col, col * 1.22 + vec3(0.03, 0.025, 0.0), top * 0.6);          // bleached by the sun
	col = mix(col, moss, top * smoothstep(0.60, 0.74, n2) * 0.4);            // lichen on the flats
	float hw = wp.y - level;
	float wet = 1.0 - smoothstep(0.02, 0.55, hw + (n2 - 0.5) * 0.35);       // the dark wet skirt at the waterline
	col = mix(col, col * 0.48 + vec3(0.0, 0.03, 0.015), wet);
	ALBEDO = col;
	ROUGHNESS = mix(0.93, 0.35, wet);
	SPECULAR = mix(0.3, 0.6, wet);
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

func sand_material() -> ShaderMaterial:
	var m := _shader_mat(SAND_SHADER)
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
		_rock_mat = _shader_mat(ROCK_SHADER)
		_rock_mat.set_shader_parameter("noise_tex", noise_tex())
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
			idx[w] = a
			idx[w + 1] = a + 1
			idx[w + 2] = a + nx + 1
			idx[w + 3] = a + 1
			idx[w + 4] = a + nx + 2
			idx[w + 5] = a + nx + 1
			w += 6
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
	for c in 6:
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
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_rocks[key] = mesh
	return mesh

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

## A few bamboo canes with leaves, 1 unit tall (the world's `_fit` scales it): one mesh, two surfaces.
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
