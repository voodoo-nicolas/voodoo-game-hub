extends RefCounted

## Road Rage: the second look pass (2026-12-26, owner: "make the graphics better", "when something wears
## off, it starts to fade"). Pieces the world (road_rage_world.gd, `w` here) calls while it builds a track:
## - road_material / ground_material: small shaders over baked detail (tools/road_rage_art.py). The road's
##   lines are worked out in the shader, so they stay sharp at any distance.
## - bubble_material: the shield and the RAGE glow. "life" 1 = fresh, towards 0 = wearing off; fading() gives it.
## - thin(): a far-away version of any mesh. Trees at full detail to the horizon took half of every frame.
## - ridges(): hills in three hazy layers. furniture(): tyre stacks, arrow boards, a grandstand, start lamps.
## - air(): petals, snow, embers, dust or fireflies drifting round the camera.

const ART := "res://games/road_rage/art/"
const Tracks = preload("res://scripts/games/road_rage/road_rage_tracks.gd")

static func art(name: String) -> Texture2D:
	var path := ART + name + ".webp"
	return load(path) if ResourceLoader.exists(path) else null

# ---------- wearing off ----------

## 1 while there is plenty of time left; over the last `span` seconds it sinks to 0, beating quicker and quicker.
static func fading(left: float, span: float) -> float:
	if left <= 0.0:
		return 0.0
	if left >= span:
		return 1.0
	var u := left / span
	var beat := 0.5 + 0.5 * cos((1.0 - u) * (1.0 - u) * TAU * 6.0)
	return lerpf(0.12, 1.0, u) * lerpf(0.45, 1.0, beat)

# ---------- shaders ----------

const ROAD_SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform vec3 tar : source_color;
uniform vec3 paint : source_color;
uniform vec3 edge_l : source_color;
uniform vec3 edge_r : source_color;
uniform float edge_glow = 0.0;
uniform float width = 15.0;
uniform float gloss = 0.25;
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable;
void fragment() {
	vec2 m = vec2((UV.x - 0.5) * width, UV.y * 8.0);
	vec3 d = texture(detail, m * 0.2).rgb;
	vec3 big = texture(detail, m * vec2(0.031, 0.013)).rgb;
	float half_w = width * 0.5;
	float soft = fwidth(m.x) + 0.02;
	float lane = max(0.0, 1.0 - abs(abs(m.x) - width * 0.2) / (width * 0.12));
	vec3 col = tar * (0.72 + 0.5 * d.r) * (0.82 + 0.36 * big.g);
	col *= 1.0 - 0.28 * lane * lane;
	col *= 1.0 - 0.45 * big.b;
	float e = abs(m.x);
	float line = smoothstep(half_w - 0.62 - soft, half_w - 0.62, e) * (1.0 - smoothstep(half_w - 0.22, half_w - 0.22 + soft, e));
	float along = fract(UV.y);
	float cut = fwidth(UV.y) + 0.004;
	line = max(line, (1.0 - smoothstep(0.15, 0.15 + soft, e)) * smoothstep(0.0, cut, along) * (1.0 - smoothstep(0.46, 0.46 + cut, along)));
	line *= 0.72 + 0.28 * d.r;
	ALBEDO = mix(col, paint, line);
	ROUGHNESS = mix(0.95 - gloss, 0.5, 0.4 * lane);
	SPECULAR = gloss;
	EMISSION = edge_glow * (edge_l * exp(-(half_w + m.x) * 0.55) + edge_r * exp(-(half_w - m.x) * 0.55)) * (0.55 + 0.45 * d.r);
}
"""

const GROUND_SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 mask = vec3(1.0, 0.0, 0.0);
uniform float strength = 0.5;
uniform int kind = 0;          // 1 sand, 2 grass, 3 snow, 0 bare
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec2 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() {
	vec3 d = texture(detail, at * 0.16).rgb;
	vec3 big = texture(detail, at * 0.011).rgb;
	vec3 mid = texture(detail, at.yx * 0.047).rgb;
	vec3 col = pow(COLOR.rgb, vec3(2.2)) * tint;
	float fine = dot(d, mask);
	col *= 1.0 + strength * (fine - 0.5) * 1.15;
	float dry = big.g * 0.65 + mid.g * 0.35;
	col = mix(col * vec3(0.78, 0.86, 0.84), col * vec3(1.16, 1.08, 0.9), smoothstep(0.25, 0.75, dry));
	// close by: little stones in sand, flowers and blades in grass, glints in snow (owner 2026-12-26: more detail)
	float px = max(fwidth(at.x), fwidth(at.y));
	float near = 1.0 - smoothstep(0.02, 0.10, px);
	if (kind > 0 && near > 0.0) {
		vec2 cell = floor(at * 1.7);
		vec2 in_cell = fract(at * 1.7) - 0.5;
		vec3 r = fract(sin(vec3(dot(cell, vec2(12.99, 78.23)), dot(cell, vec2(39.35, 11.13)), dot(cell, vec2(73.16, 52.24)))) * 43758.5);
		vec2 q = in_cell - (r.xy - 0.5) * 0.6;
		float size = 0.05 + 0.09 * r.z;
		if (kind == 2) {
			// blades: short strokes leaning with the wind, then a flower here and there
			float blade = smoothstep(0.55, 0.9, texture(detail, vec2(at.x * 1.9 + at.y * 0.5, at.y * 0.42)).r);
			col *= 1.0 + near * (0.42 * blade - 0.12);
			float petal = 1.0 - smoothstep(size * 0.8, size, length(q));
			float on = step(0.80, fract(r.x * 7.3 + r.y * 3.1)) * smoothstep(0.35, 0.65, mid.g);
			vec3 hue = r.z > 0.66 ? vec3(0.95, 0.80, 0.18) : (r.z > 0.33 ? vec3(0.95, 0.93, 0.95) : vec3(0.85, 0.28, 0.42));
			col = mix(col, mix(hue, vec3(0.9, 0.6, 0.1), 1.0 - smoothstep(size * 0.2, size * 0.35, length(q))), petal * on * near);
		} else if (kind == 1) {
			float wave = sin(at.x * 5.0 + at.y * 2.1 + 5.0 * mid.g + 2.2 * sin(at.y * 0.8 + at.x * 0.3));
			col *= 1.0 + near * 0.085 * wave;
			float on = step(0.72, fract(r.x * 7.3 + r.y * 3.1));
			float d1 = length(q * vec2(1.0, 1.4));
			float d2 = length((q - vec2(0.03, 0.04)) * vec2(1.0, 1.4));
			col *= 1.0 - 0.35 * near * on * (1.0 - smoothstep(size * 0.8, size * 1.2, d2));
			col = mix(col, col * mix(vec3(0.62, 0.58, 0.55), vec3(1.16), r.z), near * on * (1.0 - smoothstep(size * 0.8, size, d1)));
		} else {
			float wave = sin(at.x * 1.7 + at.y * 0.9 + 6.0 * mid.g);
			col *= 1.0 + near * 0.035 * wave;
			col += near * 0.35 * step(0.9, fract(r.x * 7.3 + r.y * 3.1)) * (1.0 - smoothstep(0.02, 0.05, length(q)));
		}
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
}
"""

const BUBBLE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color = vec3(0.35, 0.85, 1.0);
uniform vec3 tint2 : source_color = vec3(0.8, 0.55, 1.0);
uniform float life = 1.0;
uniform float fire = 0.0;
uniform float t = 0.0;
varying vec3 p;
void vertex() {
	p = VERTEX;
	VERTEX += NORMAL * (0.035 * sin(p.y * 4.0 + t * 5.0) + 0.03 * sin(p.x * 5.0 - t * 4.0)) * (1.0 + 2.0 * fire);
}
void fragment() {
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - face, 2.4);
	float swirl = 0.5 + 0.5 * sin(p.y * 3.2 + 1.6 * sin(p.x * 2.1 + t * 1.3) + t * 1.7);
	float tongues = smoothstep(0.35, 1.0, 0.5 + 0.5 * sin(p.x * 6.0 + p.z * 5.0 + 2.0 * sin(p.y * 3.0 - t * 9.0)) - 0.25 * p.y);
	float glint = pow(clamp(dot(NORMAL, normalize(vec3(-0.45, 0.75, 0.5))), 0.0, 1.0), 40.0);
	vec3 col = mix(tint, tint2, swirl * (0.35 + 0.65 * rim));
	ALBEDO = mix(col * (0.9 + 0.7 * rim), vec3(1.0), glint * (1.0 - fire));
	float a = 0.13 + 0.85 * rim + 0.14 * swirl * (1.0 - face) + 0.9 * glint * (1.0 - fire) + fire * 0.22 * tongues;
	ALPHA = clamp(a, 0.0, 1.0) * life;
}
"""

static var _shaders := {}
static func _shader(code: String) -> Shader:
	if not _shaders.has(code):
		var s := Shader.new()
		s.code = code
		_shaders[code] = s
	return _shaders[code]

static func road_material(w) -> Material:
	var tex := art("tar")
	if tex == null or (w.track.theme == "tropical" and w.track.edge == "fall"):   # the boardwalk keeps its planks
		return null
	var m := ShaderMaterial.new()
	m.shader = _shader(ROAD_SHADER)
	var night: bool = w.is_night()
	m.set_shader_parameter("tar", w.pal.road)
	m.set_shader_parameter("paint", Color("f2f2f2") if w.track.edge != "fall" else (w.pal.road as Color).lightened(0.5))
	m.set_shader_parameter("width", float(w.track.width))
	m.set_shader_parameter("gloss", 0.45 if night else 0.22)
	m.set_shader_parameter("detail", tex)
	# at night the glowing rails (or the lava) light the tar beside them
	var l := Color("ff3fa4")
	var r := Color("29d9ff")
	if w.track.theme == "lava":
		l = Color("ff5a1a")
		r = l
	if w._voodoo():
		l = Color("39ff14")
		r = l
	m.set_shader_parameter("edge_l", l)
	m.set_shader_parameter("edge_r", r)
	m.set_shader_parameter("edge_glow", 0.5 if (w.track.theme in ["city", "lava"] or (w._voodoo() and w.track.edge != "grass")) else 0.0)
	return m

static func ground_material(w, tint: Color) -> Material:
	var tex := art("ground")
	if tex == null:
		return null
	var m := ShaderMaterial.new()
	m.shader = _shader(GROUND_SHADER)
	m.set_shader_parameter("detail", tex)
	m.set_shader_parameter("tint", tint)
	var theme := str(w.track.theme)
	var sand: bool = theme in ["desert", "egypt", "rome", "snow", "tropical"]
	var bare: bool = theme in ["city", "newyork", "lava", "viral"]
	m.set_shader_parameter("mask", Vector3(0, 0, 1) if sand else (Vector3(0.4, 0.3, 0.3) if bare else Vector3(1, 0, 0)))
	if w.quality > 0:
		m.set_shader_parameter("kind", 3 if theme == "snow" else (1 if theme in ["desert", "egypt", "tropical"] else (2 if theme in ["meadow", "mountain", "france", "japan", "rome"] else 0)))
	m.set_shader_parameter("strength", 0.16 if theme == "snow" else (0.15 if sand else (0.35 if bare else 0.75)))
	return m

static func bubble_material(rage: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader(BUBBLE_SHADER)
	if rage:
		m.set_shader_parameter("tint", Color(1.0, 0.16, 0.06))
		m.set_shader_parameter("tint2", Color(1.0, 0.62, 0.1))
		m.set_shader_parameter("fire", 1.0)
	return m

# ---------- far-away versions ----------

## The same shape with its corners pulled together into cells of `cell` metres: triangles that fall flat
## go. null when that saves too little to be worth a second mesh.
## Shapes that take time to make (people, shops, the simpler versions of everything) are made once and kept: the next
## race starts sooner. key = whatever decides how it looks. Emptied when it grows (a tour of every country).
static var _kept := {}
static func keep(key: String, make: Callable) -> Variant:
	if not _kept.has(key):
		if _kept.size() > 260:
			_kept.clear()
		_kept[key] = make.call()
	return _kept[key]

static func thin(mesh: ArrayMesh, cell: float) -> ArrayMesh:
	var arr := mesh.surface_get_arrays(0)
	return keep("thin|%d|%d|%d|%.3f" % [arr[Mesh.ARRAY_VERTEX].size(), hash(arr[Mesh.ARRAY_VERTEX]), hash(arr[Mesh.ARRAY_COLOR]), cell], _thin.bind(arr, cell))

static func _thin(arr: Array, cell: float) -> ArrayMesh:
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var c: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var nr: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var index = arr[Mesh.ARRAY_INDEX]
	var count: int = index.size() if index != null and index.size() > 0 else v.size()
	var cells := {}
	var of := PackedInt32Array()
	of.resize(v.size())
	var sums: Array[Vector3] = []
	var hits := PackedInt32Array()
	for i in v.size():
		var key := Vector3i((v[i] / cell).floor())
		var id: int = cells.get(key, -1)
		if id < 0:
			id = sums.size()
			cells[key] = id
			sums.append(Vector3.ZERO)
			hits.append(0)
		of[i] = id
		sums[id] += v[i]
		hits[id] += 1
	var seen := {}
	var ov := PackedVector3Array()
	var on := PackedVector3Array()
	var oc := PackedColorArray()
	for t in range(0, count, 3):
		var i0: int = index[t] if count != v.size() or (index != null and index.size() > 0) else t
		var i1: int = index[t + 1] if index != null and index.size() > 0 else t + 1
		var i2: int = index[t + 2] if index != null and index.size() > 0 else t + 2
		var a := of[i0]
		var b := of[i1]
		var d := of[i2]
		if a == b or b == d or a == d:
			continue
		var lo := mini(a, mini(b, d))
		var hi := maxi(a, maxi(b, d))
		var key := Vector3i(lo, a + b + d - lo - hi, hi)
		if seen.has(key):
			continue
		seen[key] = true
		for q in [[i0, a], [i1, b], [i2, d]]:
			ov.append(sums[q[1]] / hits[q[1]])
			on.append(nr[q[0]])
			oc.append(c[q[0]])
	if ov.is_empty() or ov.size() > count * 0.7:
		return null
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = ov
	out[Mesh.ARRAY_NORMAL] = on
	out[Mesh.ARRAY_COLOR] = oc
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return m

# ---------- the horizon ----------

## The far hills, in layers like cut scenery (owner 2026-12-26: the old ones, shaded strip by strip, looked like
## paper folded back and forth). Four rings, each a clean outline of its own; the further, the taller and the paler.
## The slopes, the snow and its ragged edge are painted by the shader from one relief picture, so nothing folds.
## In front of them a line of far trees where trees grow. Colours are final (no light, no fog on them).
const HILL_SHADER := """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
uniform sampler2D relief : filter_linear_mipmap, repeat_enable;
uniform vec3 lit : source_color;
uniform vec3 shade : source_color;
uniform vec3 haze : source_color;
uniform vec3 snow : source_color;
uniform vec3 snow_shade : source_color;
uniform float snow_from = 9.0;
uniform float tall = 100.0;
uniform float grain = 1.0;
uniform float bands = 0.0;
uniform float fade = 0.6;
void fragment() {
	// UV = metres round the ring, metres above the foot; UV2.x = the ridge's own height here
	vec2 p = vec2(UV.x, UV.y * 0.62) / (tall * 1.9);
	float under = (UV2.x - UV.y) / tall;
	p.x += 0.10 * sin(UV.y / tall * 5.0 + UV.x / tall * 1.3) * under;
	float h = texture(relief, p).r;
	float h2 = texture(relief, p + vec2(0.022, 0.012)).r;
	float f = texture(relief, p * 3.7).r;
	float f2 = texture(relief, p * 3.7 + vec2(0.03, 0.02)).r;
	float side = clamp(0.5 + ((h - h2) * 4.2 + (f - f2) * 1.3) * grain, 0.0, 1.0);
	side = smoothstep(0.18, 0.82, side);
	vec3 col = mix(shade, lit, side);
	col *= 1.0 + bands * 0.10 * sin(UV.y * 0.42 + h * 5.0);
	float up = UV.y / tall;
	float s = smoothstep(-0.02, 0.05, up + (h - 0.5) * 0.55 + (f - 0.5) * 0.22 + (side - 0.5) * 0.16 - snow_from);
	col = mix(col, mix(snow_shade, snow, side), s);
	ALBEDO = mix(haze, col, mix(1.0 - fade, 1.0, smoothstep(0.0, 0.55, up)));
}
"""

static var _relief: ImageTexture
static func _relief_tex() -> ImageTexture:
	if _relief == null:
		var fn := FastNoiseLite.new()
		fn.seed = 77
		fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		fn.frequency = 0.012
		fn.fractal_type = FastNoiseLite.FRACTAL_RIDGED
		fn.fractal_octaves = 4
		var img := fn.get_seamless_image(256, 256)
		img.generate_mipmaps()
		_relief = ImageTexture.create_from_image(img)
	return _relief

## One ring standing round `mid`: `hs` = the height at each of its points.
static func _ring(w, mid: Vector2, r: float, foot: float, hs: PackedFloat32Array, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := hs.size()
	for i in n + 1:
		var a := TAU * i / n
		var p := mid + Vector2(cos(a), sin(a)) * r
		var h := hs[i % n]
		for y in [0.0, h]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(a * r, y))
			st.set_uv2(Vector2(h, 0.0))
			st.add_vertex(Vector3(p.x, foot + y, p.y))
	for i in n:
		for q in [0, 1, 3, 0, 3, 2]:
			st.add_index(i * 2 + q)
	w._mesh(st, mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func ridges(w, mid: Vector2, rad: float, base: Color) -> void:
	var theme := str(w.track.theme)
	var sharp: bool = theme in ["mountain", "snow", "lava"]
	var dry: bool = theme in ["desert", "egypt"]
	var haze: Color = w.pal.hz
	var dark := 0.5 if w._voodoo() else 0.0
	var noise := FastNoiseLite.new()
	noise.seed = 900 + int(w.track.index)
	noise.frequency = 1.0
	noise.fractal_octaves = 5 if sharp else 3
	noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED if sharp else FastNoiseLite.FRACTAL_FBM
	var foot: float = float(w.pal.floor) - 4.0
	var n := 420
	for layer in 4:                                    # the far ring first
		var far := 3 - layer
		var r := rad * (1.0 + 0.2 * far)
		var tall := ([46.0, 92.0, 150.0, 215.0] if sharp else [30.0, 52.0, 80.0, 112.0])[far] as float
		if dry:
			tall *= 0.6
		var hs := PackedFloat32Array()
		hs.resize(n)
		var wide := (2.2 if sharp else 1.7) + 0.7 * (3 - far)
		for i in n:
			var a := TAU * i / n
			var v := clampf(noise.get_noise_3d(cos(a) * wide, layer * 7.7, sin(a) * wide) * 0.5 + 0.5, 0.0, 1.0)
			hs[i] = tall * ((0.18 + 1.0 * v * v) if sharp else (0.3 + 0.8 * v * v))
		var air := 0.06 + 0.23 * far                    # how much of the sky's haze lies before this ring
		var top := base.lerp(haze, air)
		var m := ShaderMaterial.new()
		m.shader = _shader(HILL_SHADER)
		m.set_shader_parameter("relief", _relief_tex())
		m.set_shader_parameter("lit", top.lightened(0.16))
		m.set_shader_parameter("shade", top.darkened(0.24 - 0.04 * far))
		m.set_shader_parameter("haze", top.lerp(haze, 0.7))
		m.set_shader_parameter("tall", tall)
		m.set_shader_parameter("grain", 0.85 - 0.1 * far if sharp else 0.32)
		m.set_shader_parameter("bands", 1.0 if theme in ["desert", "rome", "lava"] else 0.0)
		if theme in ["snow", "mountain"]:
			var white := Color("fbfdff").lerp(haze, 0.03 + 0.05 * far).lerp(w.pal.sky, 0.13 * far).darkened(dark)
			m.set_shader_parameter("snow", white)
			m.set_shader_parameter("snow_shade", white.lerp(Color("7f9cc6"), 0.42 - 0.06 * far).darkened(dark * 0.4))
			m.set_shader_parameter("snow_from", (0.2 if theme == "snow" else 0.52) + 0.04 * far)
		_ring(w, mid, r, foot, hs, m)
	if theme in ["snow", "mountain", "meadow", "france", "japan"]:
		_treeline(w, mid, rad * 0.9, foot, base, haze, theme, dark)

## Far trees: a ragged line of firs, or of round tops, at the foot of the hills.
static func _treeline(w, mid: Vector2, r: float, foot: float, base: Color, haze: Color, theme: String, dark: float) -> void:
	var firs: bool = theme in ["snow", "mountain"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 31 + int(w.track.index)
	for row in 2:                                      # a paler row behind, a darker one before it
		var hs := PackedFloat32Array()
		var steps := 4
		var trees := int(TAU * r / (9.0 if firs else 15.0))
		for t in trees:
			var clump := 0.55 + 0.45 * sin(t * 0.11 + row * 2.0) * sin(t * 0.037)
			var h := (rng.randf_range(11.0, 21.0) if firs else rng.randf_range(9.0, 14.0)) * clump + 5.0 + (1 - row) * 5.0
			for q in steps:
				var u := float(q) / steps
				hs.append(h * (0.5 + 0.5 * (1.0 - absf(u * 2.0 - 1.0))) if firs else h * (0.72 + 0.28 * sin(PI * u)))
		var green: Color = {"snow": Color("4f7a78"), "mountain": Color("2f6a48"), "meadow": Color("3f8a3f"), "france": Color("5a8f45"), "japan": Color("e79ab8")}[theme]
		var c := green.lerp(haze, 0.42 - 0.2 * row).darkened(dark)
		var m := ShaderMaterial.new()
		m.shader = _shader(HILL_SHADER)
		m.set_shader_parameter("relief", _relief_tex())
		m.set_shader_parameter("lit", c.lightened(0.12))
		m.set_shader_parameter("shade", c.darkened(0.2))
		m.set_shader_parameter("haze", c.lerp(haze, 0.45))
		m.set_shader_parameter("tall", 24.0)
		if theme == "snow":
			m.set_shader_parameter("snow", Color("f4f8ff").lerp(haze, 0.2).darkened(dark))
			m.set_shader_parameter("snow_shade", Color("b9cbe2").darkened(dark))
			m.set_shader_parameter("snow_from", 0.75)
		_ring(w, mid, r * (1.02 - 0.03 * row), foot, hs, m)

# ---------- beside the road ----------

## What stands along every track with a barrier: stacks of tyres and arrow boards on the outside of the
## bends, and round the start two grandstands, flags and the lamps on the arch.
static func furniture(w) -> void:
	var tr: Dictionary = w.track
	var n: int = tr.n
	if tr.edge == "fall":
		_lamps(w)
		return
	var dim := 0.4 if w._voodoo() else 0.0
	var on_grass: bool = tr.edge == "grass"
	var rail: float = float(tr.limit) - 0.75 if on_grass else float(tr.half) + 0.75
	# where the road bends hard, and which side is outside
	var stacks: Array = []
	var boards: Array = []
	var last_board := -99
	for i in range(8, n - 8):
		var bend: float = tr.curv[i]
		if absf(bend) < 1.0 / 62.0:
			continue
		var out := -signf(bend)                       # + bends right, so the outside is the left
		var mouth := false                             # nothing stands in the way in or out of a shortcut
		for off in range(-3, 4):
			mouth = mouth or w.extras.gaps.has(posmod(i + off, n) * 2 + (1 if out > 0.0 else 0))
		if mouth:
			continue
		if on_grass and absf(bend) > 1.0 / 48.0:
			var p: Vector3 = Tracks.at(tr, i, out * rail)
			stacks.append(Transform3D(Basis(Vector3.UP, i * 1.7), p))
		if i - last_board >= 7:
			last_board = i
			var q: Vector3 = Tracks.at(tr, i, out * (float(tr.limit) + 1.3 if on_grass else float(tr.half) + 1.0))
			var d: Vector2 = tr.dir[i]
			# the board looks back up the road, its arrows point round the bend
			var look := Vector3(d.x, 0, d.y).rotated(Vector3.UP, 0.5 * out)
			var b := Basis.looking_at(look, Vector3.UP)
			if out > 0.0:
				b = b * Basis.from_scale(Vector3(-1, 1, 1))
			boards.append(Transform3D(b, q))
	if not stacks.is_empty():
		var st: SurfaceTool = w.new_st()
		for k in 3:
			var c: Color = [Color("22222a"), Color("e9e9ee"), Color("d8342a")][k]
			w.cyl(st, w.at(0.04 * (k - 1), 0.36 * k, 0), 0.6, 0.6, 0.33, c.darkened(dim), 9)
		w._place(st, null, stacks)
	if not boards.is_empty():
		var st: SurfaceTool = w.new_st()
		var gl: SurfaceTool = w.new_st()
		for sx in [-1.5, 1.5]:
			w.box(st, w.at(sx, 0.9, 0), Vector3(0.14, 1.8, 0.14), Color("4a4d58").darkened(dim))
		w.box(st, w.at(0, 2.3, 0), Vector3(4.4, 1.5, 0.12), Color("16161d"))
		var arrow: Color = Color("ffd23f") if not w._voodoo() else Color("39ff14")
		for k in 3:                                      # three chevrons, pointing to +x of the board
			var x := -1.35 + k * 1.3
			for s in [-1.0, 1.0]:
				var tip := Vector3(x + 0.62, 2.3, 0.08)
				var tail := Vector3(x - 0.05, 2.3 + s * 0.58, 0.08)
				w.quad(gl if w.is_night() else st, tail, tail + Vector3(0.42, 0, 0), tip + Vector3(0.42, 0, 0) * 0.62, tip - Vector3(0.16, 0, 0), arrow.darkened(0.35 if w.is_night() else 0.0), Vector3(0, 0, 1))
		w._place(st, gl if w.is_night() else null, boards)
	_lamps(w)
	if tr.theme != "viral":
		shops(w, dim)
	if on_grass and tr.theme != "viral":
		_stands(w, dim)

## Three lamps under the start arch: red one by one with the countdown, green at GO (world.update()).
static func _lamps(w) -> void:
	w.start_lamps.clear()
	var tr: Dictionary = w.track
	var d: Vector2 = tr.dir[0]
	var b := Basis.looking_at(Vector3(d.x, 0, d.y), Vector3.UP)
	var p: Vector3 = tr.pos[0] + Vector3(0, 4.75, 0)
	var st: SurfaceTool = w.new_st()
	w.box(st, Transform3D(b, p), Vector3(6.6, 1.9, 0.3), Color("16161d"))
	w.box(st, Transform3D(b, p + b * Vector3(0, 0, 0.02)), Vector3(6.3, 1.6, 0.3), Color("262630"))
	for k in 3:      # a hood over each lamp
		w.box(st, Transform3D(b, p + b * Vector3((k - 1) * 2.05, 0.78, 0.35)), Vector3(1.6, 0.12, 0.6), Color("0c0c12"))
	for sx in [-2.6, 2.6]:
		w.box(st, Transform3D(b, p + b * Vector3(sx, 1.05, 0)), Vector3(0.12, 0.5, 0.12), Color("8a8f99"))
	w._mesh(st, w._lit)
	var ball := SphereMesh.new()
	ball.radius = 0.68
	ball.height = 1.36
	ball.radial_segments = 14
	ball.rings = 7
	for k in 3:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var mi := MeshInstance3D.new()
		mi.mesh = ball
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.transform = Transform3D(b * Basis.from_scale(Vector3(1, 1, 0.5)), p + b * Vector3((k - 1) * 2.05, 0, 0.14))
		w._root.add_child(mi)
		w.start_lamps.append(m)

## Grandstands full of people on both sides of the start, with flags on their roofs.
static func _stands(w, dim: float) -> void:
	var tr: Dictionary = w.track
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var st: SurfaceTool = w.new_st()
	for row in 4:                                    # steps, back row highest; the front faces +z
		w.box(st, w.at(0, 0.5 + row * 0.45, -row * 1.3), Vector3(16, 1.0 + row * 0.9, 1.3), Color("b9bfca").darkened(dim + 0.04 * row))
	for sx in [-7.6, 0.0, 7.6]:
		w.cyl(st, w.at(sx, 0, -4.7), 0.14, 0.14, 7.0, Color("e9ecf2").darkened(dim), 6)
	for k in 8:                                      # a striped roof
		w.box(st, Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(-7.0 + k * 2.0, 6.7, -2.2)), Vector3(2.0, 0.16, 6.4), (Color("e23b2e") if k % 2 == 0 else Color("f6f6f6")).darkened(dim))
	for k in 3:
		var x := -7.6 + k * 7.6
		w.cyl(st, w.at(x, 7.0, -4.7), 0.06, 0.05, 2.4, Color("e9ecf2").darkened(dim), 5)
		w.quad(st, Vector3(x, 9.4, -4.7), Vector3(x + 1.7, 9.1, -4.5), Vector3(x + 1.6, 8.3, -4.6), Vector3(x, 8.4, -4.7), [Color("ffd23f"), Color("3aa0ff"), Color("3ed6a0")][k].darkened(dim))
	# the front: a rail, and a banner along the steps
	w.box(st, w.at(0, 1.75, 0.72), Vector3(16, 0.1, 0.1), Color("e9ecf2").darkened(dim))
	for k in 9:
		w.box(st, w.at(-8.0 + k * 2.0, 1.35, 0.72), Vector3(0.08, 0.85, 0.08), Color("c9ced6").darkened(dim))
	for k in 8:
		w.box(st, w.at(-7.0 + k * 2.0, 0.5, 0.69), Vector3(1.9, 0.75, 0.05), [Color("2a5fd0"), Color("ffd23f"), Color("e23b2e"), Color("f4f4f4")][k % 4].darkened(dim))
	var xfs: Array = []
	for i in [-14, -4, 9]:
		for s in [-1.0, 1.0]:
			var p: Vector3 = Tracks.at(tr, i, s * (float(tr.limit) + 5.0))
			if not w._clear_of_road(Vector2(p.x, p.z), float(tr.limit) + 3.5):
				continue
			var to_road: Vector3 = Tracks.at(tr, i, 0.0) - p
			to_road.y = 0.0
			p.y -= 1.2
			xfs.append(Transform3D(Basis.looking_at(-to_road, Vector3.UP), p))
	w._place(st, null, xfs)
	# two half rows of seven people, each used in every second place: nobody sees it, and a race starts much sooner
	# than with 52 different people (15 seats x 4 rows)
	for half in 2:
		var seats: Array = []
		for xf in xfs:
			for row in 4:
				seats.append(xf * w.at(-3.75 + 7.5 * ((row + half) % 2) + 0.2 * (row % 3 - 1), 1.0 + row * 0.9, -row * 1.3 + 0.15))
		var pair: Array = keep("row|%d|%.2f" % [half, dim], _people.bind(w, 7, 5 + half, dim, true))
		w._place(pair[0], null, seats, _cheer(w), pair[1], 4)
	if not xfs.is_empty():
		w.set_meta("stand", xfs[0])
	_fans(w, dim)

## One spectator, about 1.5 m tall, facing +z: legs, a shirt with a stripe or a scarf, a round head with hair,
## a cap or a hat, arms down, up, or holding a flag. (Before 2026-12-26: two boxes.)
const SHIRTS := [Color("e23b2e"), Color("ffd23f"), Color("3aa0ff"), Color("3ed6a0"), Color("f4f4f4"), Color("a35bd6"), Color("ff8a2a"), Color("ff7ab0"), Color("2b3a67")]
const SKINS := [Color("f0c8a0"), Color("c68a5a"), Color("8a5a3a"), Color("e0b088"), Color("5a3a28")]
const HAIRS := [Color("2a1c14"), Color("5a3a20"), Color("d9b25a"), Color("9a3a20"), Color("8a8a90"), Color("15151c")]
static func person(w, st: SurfaceTool, far: SurfaceTool, p: Vector3, rng: RandomNumberGenerator, dim: float, seated: bool = false) -> void:
	var b := Basis(Vector3.UP, rng.randf_range(-0.35, 0.35)) * Basis.from_scale(Vector3.ONE * rng.randf_range(0.9, 1.1))
	var shirt: Color = SHIRTS[rng.randi() % SHIRTS.size()].darkened(dim)
	var skin: Color = SKINS[rng.randi() % SKINS.size()].darkened(dim)
	var hair: Color = HAIRS[rng.randi() % HAIRS.size()].darkened(dim)
	var pants: Color = [Color("2b3350"), Color("4a4d58"), Color("6a5a42"), Color("1f2430")][rng.randi() % 4].darkened(dim)
	var hip := 0.05 if seated else 0.62
	var put := func(v: Vector3, tilt: Basis = Basis.IDENTITY) -> Transform3D: return Transform3D(b * tilt, p + b * v)
	# the far version: five plain blocks in the same colours
	if far != null:
		w.box(far, put.call(Vector3(0, hip * 0.5 + 0.02, 0.1 if seated else 0.0)), Vector3(0.4, maxf(hip, 0.2), 0.4 if seated else 0.22), pants)
		w.box(far, put.call(Vector3(0, hip + 0.28, 0)), Vector3(0.5, 0.56, 0.32), shirt)
		w.box(far, put.call(Vector3(0, hip + 0.74, 0.02)), Vector3(0.32, 0.3, 0.32), skin)
		w.box(far, put.call(Vector3(0, hip + 0.93, -0.02)), Vector3(0.38, 0.14, 0.38), hair)
	for sx in [-0.12, 0.12]:
		if seated:      # knees forward, shins down
			w.box(st, put.call(Vector3(sx, hip + 0.04, 0.2)), Vector3(0.17, 0.17, 0.46), pants)
		else:
			w.box(st, put.call(Vector3(sx, 0.31, 0)), Vector3(0.17, 0.62, 0.2), pants)
			w.box(st, put.call(Vector3(sx, 0.05, 0.06)), Vector3(0.18, 0.1, 0.32), Color("e9e9ee").darkened(dim))
	w.cyl(st, put.call(Vector3(0, hip, 0)), 0.2, 0.27, 0.56, shirt, 7)
	w.box(st, put.call(Vector3(0, hip + 0.32, 0.2)), Vector3(0.36, 0.09, 0.08), SHIRTS[rng.randi() % SHIRTS.size()].darkened(dim))
	w.ball(st, put.call(Vector3(0, hip + 0.78, 0)), 0.2, skin, 7, 5)
	match rng.randi() % 4:
		0:             # a cap with a peak
			w.ball(st, put.call(Vector3(0, hip + 0.85, -0.01)), 0.21, shirt.darkened(0.15), 7, 4)
			w.box(st, put.call(Vector3(0, hip + 0.87, 0.22)), Vector3(0.26, 0.04, 0.2), shirt.darkened(0.25))
		1:             # a sun hat
			w.cyl(st, put.call(Vector3(0, hip + 0.87, 0)), 0.34, 0.34, 0.04, Color("f0dfb0").darkened(dim), 8)
			w.cyl(st, put.call(Vector3(0, hip + 0.89, 0)), 0.2, 0.17, 0.16, Color("e6cf94").darkened(dim), 7)
		_:             # hair, short or long
			w.ball(st, put.call(Vector3(0, hip + 0.84, -0.05)), 0.215, hair, 7, 4)
			if rng.randf() < 0.5:
				w.box(st, put.call(Vector3(0, hip + 0.66, -0.15)), Vector3(0.32, 0.34, 0.1), hair)
	var pose := rng.randf()
	for sx in [-1.0, 1.0]:
		var up: bool = pose < 0.22 or (pose < 0.5 and sx > 0.0)
		var tilt := Basis(Vector3.BACK, -sx * (rng.randf_range(0.15, 0.55) if up else PI - 0.3))
		var shoulder := Vector3(sx * 0.27, hip + 0.5, 0)
		w.box(st, put.call(shoulder + tilt * Vector3(0, 0.13, 0), tilt), Vector3(0.12, 0.28, 0.13), shirt)
		w.box(st, put.call(shoulder + tilt * Vector3(0, 0.36, 0), tilt), Vector3(0.1, 0.22, 0.11), skin)
		if up and far != null:
			w.box(far, put.call(shoulder + tilt * Vector3(0, 0.24, 0), tilt), Vector3(0.13, 0.5, 0.13), skin)
		if up and sx > 0.0 and pose > 0.38:       # a little flag
			var hand := shoulder + tilt * Vector3(0, 0.45, 0)
			w.box(st, put.call(hand + Vector3(0, 0.3, 0)), Vector3(0.03, 0.7, 0.03), Color("e9ecf2").darkened(dim))
			w.box(st, put.call(hand + Vector3(0.24, 0.5, 0)), Vector3(0.46, 0.3, 0.02), SHIRTS[rng.randi() % SHIRTS.size()].darkened(dim))

## The crowd's own look: lit like the scenery, and everybody hops at their own moment.
const CHEER_SHADER := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
void vertex() {
	vec2 who = vec2(floor(VERTEX.x / 1.03 + 0.5), floor(VERTEX.z / 1.3 + 0.5)) + MODEL_MATRIX[3].xz * 0.37;
	float r = fract(sin(dot(who, vec2(12.99, 78.23))) * 43758.5);
	float jump = max(0.0, sin(TIME * (5.0 + 3.0 * r) + r * 40.0)) * step(0.45, fract(r * 7.7 + floor(TIME * 0.35 + r * 9.0) * 0.37));
	VERTEX.y += 0.16 * jump;
}
void fragment() {
	ALBEDO = pow(COLOR.rgb, vec3(2.2));
	ROUGHNESS = 0.95;
}
"""
static func _cheer(w) -> Material:
	if w.crowd_mat == null:
		w.crowd_mat = ShaderMaterial.new()
		w.crowd_mat.shader = _shader(CHEER_SHADER)
	return w.crowd_mat

## `count` people side by side: [the mesh, its simple version for further off].
static func _people(w, count: int, seed_: int, dim: float, seated: bool) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var st: SurfaceTool = w.new_st()
	var far: SurfaceTool = w.new_st()
	for k in count:
		var side := rng.randf_range(-0.12, 0.12)
		person(w, st, far, Vector3((k - (count - 1) / 2.0) * 1.03 + side, 0, 0.0 if seated else side * 3.0), rng, dim, seated)
	return [st.commit(), far.commit()]

static func _shop_meshes(w, c: Array, v: int, dim: float, flat: bool) -> Array:
	var st: SurfaceTool = w.new_st()
	var glow: SurfaceTool = w.new_st()
	var far: SurfaceTool = w.new_st()
	var wall := (c[0] as Color).darkened(0.05 * (v / 2))
	shop(w, st, glow, wall, c[1], c[2], v, dim, flat)
	_shop_far(w, far, wall, c[1], c[2], dim, flat)
	return [st.commit(), glow.commit(), far.commit()]

## Little groups behind the barrier, all round the lap: more of them where there is something to see (the bends).
static func _fans(w, dim: float) -> void:
	var tr: Dictionary = w.track
	var n: int = tr.n
	var rng := RandomNumberGenerator.new()
	rng.seed = 91 + int(tr.index)
	var groups: Array = [[], [], []]
	var last := -99
	for i in range(18, n - 16):
		var bend: float = tr.curv[i]
		if i - last < (9 if absf(bend) > 1.0 / 60.0 else 26) or rng.randf() > 0.4:
			continue
		var s := -signf(bend) if absf(bend) > 1.0 / 60.0 else (1.0 if rng.randf() < 0.5 else -1.0)
		var p: Vector3 = Tracks.at(tr, i, s * (float(tr.limit) + 2.6))
		if not w._clear_of_road(Vector2(p.x, p.z), float(tr.limit) + 1.6) or w.extras.gaps.has(i * 2 + (1 if s > 0.0 else 0)):
			continue
		last = i
		var to_road: Vector3 = Tracks.at(tr, i, 0.0) - p
		to_road.y = 0.0
		p.y -= 0.12
		groups[rng.randi() % 3].append(Transform3D(Basis.looking_at(-to_road, Vector3.UP), p))
	for g in 3:
		var pair: Array = keep("fans|%d|%.2f" % [g, dim], _people.bind(w, 5 + g, 91 + g, dim, false))
		w._place(pair[0], null, groups[g], _cheer(w), pair[1])
		if not groups[g].is_empty():
			w.set_meta("fans", groups[g][0])

# ---------- shops and houses ----------

## A small shop, its front to +z, about 7 m wide: a plinth, a striped awning, a window with goods in it, a door
## with a step, a sign with a picture, upper windows with shutters and flower boxes, a ledge and a chimney.
## `look`: 0 baker, 1 fruit, 2 garage, 3 café.
static func shop(w, st: SurfaceTool, glow: SurfaceTool, wall: Color, trim: Color, roof: Color, look: int, dim: float, flat: bool = false) -> void:
	var c := func(x: Color) -> Color: return x.darkened(dim)
	var glass: Color = Color("ffe2a0") if w.is_night() else Color("4a6f8f")
	var pane: SurfaceTool = glow if w.is_night() and glow != null else st
	w.box(st, w.at(0, 2.9, 0), Vector3(7.0, 5.8, 5.0), c.call(wall))
	w.box(st, w.at(0, 0.25, 0), Vector3(7.2, 0.5, 5.2), c.call(wall.darkened(0.35)))
	w.box(st, w.at(0, 3.25, 0.05), Vector3(7.2, 0.18, 5.2), c.call(trim))
	for sx in [-3.45, 3.45]:                         # corner stones
		for k in 6:
			w.box(st, w.at(sx, 0.95 + k * 0.85, 2.45), Vector3(0.5 if k % 2 == 0 else 0.32, 0.5, 0.2), c.call(wall.lightened(0.25)))
	# the shop window: frame, glass, two shelves of goods
	w.box(st, w.at(-1.1, 1.65, 2.52), Vector3(3.7, 2.2, 0.1), c.call(trim))
	w.box(pane, w.at(-1.1, 1.65, 2.56), Vector3(3.4, 1.9, 0.08), glass if pane == glow else c.call(glass))
	var goods: Array = [[Color("d99a4a"), Color("b5702a")], [Color("e23b2e"), Color("ff9a2e"), Color("6fc04a")], [Color("22222a"), Color("d8342a")], [Color("f4f4f4"), Color("7a4a2a")]][look % 4]
	for shelf in 2:
		w.box(st, w.at(-1.1, 0.95 + shelf * 0.8, 2.66), Vector3(3.3, 0.06, 0.2), c.call(Color("8a6a42")))
		for k in 7:
			w.ball(st, w.at(-2.5 + k * 0.47, 1.12 + shelf * 0.8, 2.68), 0.16, c.call(goods[(k + shelf) % goods.size()]), 6, 3)
	# the door, with a step, a pane and a handle
	w.box(st, w.at(2.1, 0.12, 2.9), Vector3(1.7, 0.24, 0.8), c.call(Color("9a9a9a")))
	w.box(st, w.at(2.1, 1.45, 2.52), Vector3(1.4, 2.5, 0.1), c.call(trim))
	w.box(st, w.at(2.1, 1.4, 2.57), Vector3(1.15, 2.3, 0.08), c.call(trim.darkened(0.3)))
	w.box(pane, w.at(2.1, 1.85, 2.62), Vector3(0.75, 1.0, 0.05), glass if pane == glow else c.call(glass))
	w.ball(st, w.at(1.68, 1.25, 2.68), 0.07, c.call(Color("ffd23f")), 5, 3)
	# the awning: stripes, with a scalloped edge
	var tilt := Basis(Vector3.RIGHT, 0.42)
	for k in 10:
		var col: Color = c.call(trim if k % 2 == 0 else Color("fbf6ea"))
		w.box(st, Transform3D(tilt, Vector3(-3.0 + k * 0.66, 3.05, 3.15)), Vector3(0.66, 0.07, 1.6), col)
		w.box(st, w.at(-3.0 + k * 0.66, 2.62, 3.86), Vector3(0.6, 0.3, 0.05), col)
	# the sign over it
	w.box(st, w.at(0, 3.85, 2.58), Vector3(4.6, 0.75, 0.14), c.call(Color("2a2430")))
	w.box(st, w.at(0, 3.85, 2.66), Vector3(4.3, 0.5, 0.05), c.call(trim.lightened(0.1)))
	for k in 5:
		w.ball(st, w.at(-1.5 + k * 0.75, 3.85, 2.7), 0.17, c.call(goods[k % goods.size()]), 6, 3)
	# upstairs: windows with shutters and flower boxes
	for sx in [-2.0, 0.0, 2.0]:
		w.box(st, w.at(sx, 5.0, 2.52), Vector3(1.0, 1.1, 0.08), c.call(Color("fbf6ea")))
		w.box(pane, w.at(sx, 5.0, 2.56), Vector3(0.8, 0.9, 0.06), glass if pane == glow else c.call(glass))
		w.box(st, w.at(sx, 5.0, 2.6), Vector3(0.06, 0.9, 0.04), c.call(Color("fbf6ea")))
		for side in [-0.68, 0.68]:
			w.box(st, w.at(sx + side, 5.0, 2.55), Vector3(0.3, 1.1, 0.07), c.call(trim))
		w.box(st, w.at(sx, 4.36, 2.72), Vector3(1.1, 0.2, 0.3), c.call(Color("8a5a36")))
		for k in 4:
			w.ball(st, w.at(sx - 0.4 + k * 0.27, 4.54, 2.74), 0.13, c.call([Color("ff5a7a"), Color("ffd23f"), Color("5fae4a")][k % 3]), 5, 3)
	if flat:                                         # a flat roof with a wall round it, a tank and a pipe
		w.box(st, w.at(0, 6.0, 0), Vector3(7.4, 0.5, 5.4), c.call(roof))
		w.box(st, w.at(0, 6.3, 0), Vector3(6.6, 0.1, 4.6), c.call(roof.darkened(0.3)))
		w.cyl(st, w.at(-1.8, 6.3, -0.6), 0.7, 0.7, 1.2, c.call(Color("b9bfca")), 8)
	else:                                            # a tiled roof: rows of tiles, a ridge, a chimney
		for side in [-1.0, 1.0]:
			for k in 5:
				w.box(st, Transform3D(Basis(Vector3.RIGHT, side * 0.62), Vector3(0, 7.45 - k * 0.42, side * (0.35 + k * 0.59))), Vector3(7.8, 0.16, 0.82), c.call(roof.darkened(0.07 * (k % 2))))
		for sx in [-3.45, 3.45]:                     # the gable ends
			for k in 5:
				w.box(st, w.at(sx, 6.0 + k * 0.34, 0), Vector3(0.1, 0.36, 4.7 - k * 0.95), c.call(wall.darkened(0.06)))
		w.cyl(st, Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(3.9, 7.62, 0)), 0.16, 0.16, 7.8, c.call(roof.darkened(0.25)), 6)
		w.box(st, w.at(-2.2, 7.5, -1.0), Vector3(0.7, 1.9, 0.7), c.call(Color("9a5a42")))
		w.box(st, w.at(-2.2, 8.5, -1.0), Vector3(0.9, 0.16, 0.9), c.call(Color("7a4432")))
	# out in front: crates of goods, a menu board
	for k in 2:
		w.box(st, w.at(-2.6 + k * 1.1, 0.3, 4.1), Vector3(0.9, 0.6, 0.7), c.call(Color("9a7446")))
		for q in 4:
			w.ball(st, w.at(-2.85 + k * 1.1 + (q % 2) * 0.45, 0.66, 3.95 + (q / 2) * 0.3), 0.17, c.call(goods[(q + k) % goods.size()]), 5, 3)
	w.box(st, Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(0.9, 0.55, 4.2)), Vector3(0.7, 1.1, 0.06), c.call(Color("2a3a30")))

## The same shop from further off: the same shapes and colours, without the small things.
static func _shop_far(w, st: SurfaceTool, wall: Color, trim: Color, roof: Color, dim: float, flat: bool) -> void:
	var c := func(x: Color) -> Color: return x.darkened(dim)
	var glass: Color = Color("ffe2a0") if w.is_night() else c.call(Color("4a6f8f"))
	w.box(st, w.at(0, 2.9, 0), Vector3(7.0, 5.8, 5.0), c.call(wall))
	w.box(st, w.at(-1.1, 1.65, 2.52), Vector3(3.7, 2.2, 0.1), c.call(trim))
	w.box(st, w.at(-1.1, 1.65, 2.58), Vector3(3.4, 1.9, 0.08), glass)
	w.box(st, w.at(2.1, 1.45, 2.54), Vector3(1.4, 2.5, 0.1), c.call(trim.darkened(0.2)))
	for k in 10:
		w.box(st, Transform3D(Basis(Vector3.RIGHT, 0.42), Vector3(-3.0 + k * 0.66, 3.05, 3.15)), Vector3(0.66, 0.07, 1.6), c.call(trim if k % 2 == 0 else Color("fbf6ea")))
	w.box(st, w.at(0, 3.85, 2.58), Vector3(4.6, 0.75, 0.14), c.call(Color("2a2430")))
	w.box(st, w.at(0, 3.85, 2.67), Vector3(4.3, 0.5, 0.05), c.call(trim.lightened(0.1)))
	for sx in [-2.0, 0.0, 2.0]:
		w.box(st, w.at(sx, 5.0, 2.54), Vector3(1.66, 1.1, 0.06), c.call(trim))
		w.box(st, w.at(sx, 5.0, 2.58), Vector3(0.9, 1.0, 0.06), glass)
		w.box(st, w.at(sx, 4.4, 2.72), Vector3(1.1, 0.3, 0.3), c.call(Color("c0506a")))
	if flat:
		w.box(st, w.at(0, 6.0, 0), Vector3(7.4, 0.5, 5.4), c.call(roof))
		return
	for side in [-1.0, 1.0]:
		w.box(st, Transform3D(Basis(Vector3.RIGHT, side * 0.62), Vector3(0, 6.65, side * 1.5)), Vector3(7.8, 0.16, 3.7), c.call(roof))
	for sx in [-3.45, 3.45]:
		for k in 3:
			w.box(st, w.at(sx, 6.1 + k * 0.55, 0), Vector3(0.1, 0.56, 4.2 - k * 1.5), c.call(wall.darkened(0.06)))
	w.box(st, w.at(-2.2, 7.6, -1.0), Vector3(0.8, 2.0, 0.8), c.call(Color("9a5a42")))

## Shops along the road for the tracks with people living beside them.
static func shops(w, dim: float) -> void:
	var tr: Dictionary = w.track
	var all: Dictionary = {
		"meadow": [[Color("f4e2c0"), Color("d8433a"), Color("b5502e")], [Color("dfe9f2"), Color("2f7ab5"), Color("6a4a3a")]],
		"france": [[Color("f6ecd6"), Color("3a7ab5"), Color("c96a3a")], [Color("f2d9c4"), Color("4f8a5a"), Color("b5552e")]],
		"japan": [[Color("f3ead8"), Color("b5322a"), Color("3a3a48")], [Color("e6d2b0"), Color("2a5a8a"), Color("4a4a58")]],
		"rome": [[Color("f0dcb8"), Color("a5402e"), Color("c0683c")], [Color("e8c9a0"), Color("5a7a3a"), Color("b5603a")]],
		"tropical": [[Color("f7f2e2"), Color("2fa8b8"), Color("d9b36a")], [Color("ffe9c4"), Color("ff7a5a"), Color("c99a5a")]],
		"desert": [[Color("f0dcae"), Color("1fa39a"), Color("d9b87a")], [Color("e8c690"), Color("c0392b"), Color("cfa968")]],
		"egypt": [[Color("ecd3a0"), Color("2a6ab5"), Color("d9b87a")], [Color("e0c08a"), Color("b5322a"), Color("cba666")]],
		"mountain": [[Color("a06a40"), Color("3f7a4a"), Color("6a3a2e")], [Color("c9a070"), Color("b5322a"), Color("4a5a6a")]],
		"snow": [[Color("9a6440"), Color("2f6fb0"), Color("eef4fb")], [Color("b5744a"), Color("c0392b"), Color("eef4fb")]],
		"newyork": [[Color("a5553a"), Color("2f6a4a"), Color("7a7f8a")], [Color("c9b08a"), Color("b5322a"), Color("6a6f7a")]],
		"city": [[Color("2a2d4a"), Color("ff3fa4"), Color("1c2038")], [Color("23304a"), Color("29d9ff"), Color("1c2038")]],
	}
	var stages: Array = tr.stages if not tr.stages.is_empty() else [str(tr.theme)]    # a tour: each country its own shops
	var rng := RandomNumberGenerator.new()
	rng.seed = 400 + int(tr.index)
	var n: int = tr.n
	for v in maxi(4, stages.size()):
		var s_i := v % stages.size()
		var theme := str(stages[s_i])
		var looks: Array = all.get(theme, [])
		if looks.is_empty():
			continue
		var flat: bool = theme in ["desert", "egypt", "newyork", "city"]
		var xfs: Array = []
		for i in range(12 + (v % 4) * 9, n - 14, 36 if stages.size() == 1 else 16):
			if rng.randf() < 0.25 or i * stages.size() / n != s_i:
				continue
			var s := 1.0 if rng.randf() < 0.5 else -1.0
			var off := float(tr.limit) + rng.randf_range(8.0, 11.0)
			var p: Vector3 = Tracks.at(tr, i, s * off)
			if not w._clear_of_road(Vector2(p.x, p.z), float(tr.limit) + 6.5):
				continue
			var to_road: Vector3 = Tracks.at(tr, i, 0.0) - p
			to_road.y = 0.0
			p.y = lerpf(p.y, float(w.pal.floor), clampf((off - float(tr.limit)) / 34.0, 0.0, 1.0)) - 0.5
			xfs.append(Transform3D(Basis.looking_at(-to_road, Vector3.UP), p))
		if xfs.is_empty():
			continue
		var m: Array = keep("shop|%s|%d|%.2f|%s" % [theme, v, dim, w.is_night()], _shop_meshes.bind(w, looks[v % looks.size()], v, dim, flat))
		w._place(m[0], m[1] if w.is_night() else null, xfs, null, m[2])
		if not xfs.is_empty():
			w.set_meta("shop", xfs[0])          # (for the picture tool)

# ---------- the air ----------

## Bits that drift round the first camera; null for a track with clear air.
static func air(w) -> CPUParticles3D:
	var kinds := {
		"snow": [Color(1, 1, 1, 0.95), 0.12, -3.0, 160], "japan": [Color("ff9fc0"), 0.2, -1.1, 70], "lava": [Color(1.6, 0.6, 0.15), 0.12, 1.8, 90],
		"desert": [Color("ffe6b8", 0.55), 0.1, 0.0, 60], "egypt": [Color("ffeec0", 0.55), 0.1, 0.0, 60], "meadow": [Color("fff6c8", 0.8), 0.09, 0.15, 45],
		"france": [Color("d9b8ff", 0.85), 0.11, -0.3, 45], "mountain": [Color("ffffff", 0.8), 0.09, -0.4, 40], "city": [Color(0.6, 0.9, 1.5, 0.8), 0.08, 0.4, 50],
	}
	var theme := str(w.track.theme)
	if w._voodoo():
		kinds[theme] = [Color(0.4, 1.5, 0.3, 0.9), 0.12, 0.5, 70]
	if not kinds.has(theme):
		return null
	var k: Array = kinds[theme]
	var p := CPUParticles3D.new()
	p.amount = int(k[3]) if w.quality == 2 else int(k[3]) / 2
	p.lifetime = 2.6
	p.preprocess = 2.0
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(20, 7, 26)
	p.direction = Vector3(1, 0, 0.3)
	p.spread = 40.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 2.2
	p.angular_velocity_min = -160.0
	p.angular_velocity_max = 160.0
	p.scale_amount_min = float(k[1]) * 0.7
	p.scale_amount_max = float(k[1]) * 1.6
	p.gravity = Vector3(0, float(k[2]) * 0.7, 0)
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.15, 0.8, 1.0])
	var c: Color = k[0]
	var none := Color(c, 0.0)
	fade.colors = PackedColorArray([none, c, c, none])
	p.color_ramp = fade
	p.mesh = w._puff_mesh
	p.material_override = w._puff_mat
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w._root.add_child(p)
	return p

## Paper in every colour over a kart that has just finished.
## Falls around the kart itself (it still does 230 km/h over the line: confetti left there is never seen).
static func confetti(w, kart: Node3D) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.85
	p.amount = 90 if w.quality == 2 else 50
	p.lifetime = 2.4
	p.direction = Vector3.UP
	p.spread = 50.0
	p.initial_velocity_min = 7.0
	p.initial_velocity_max = 14.0
	p.gravity = Vector3(0, -9, 0)
	p.damping_min = 1.0
	p.damping_max = 3.0
	p.angular_velocity_min = -400.0
	p.angular_velocity_max = 400.0
	var bm := BoxMesh.new()
	bm.size = Vector3(0.22, 0.02, 0.14)
	p.mesh = bm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	p.material_override = m
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8])
	g.colors = PackedColorArray([Color("ff3b30"), Color("ffd23f"), Color("3aa0ff"), Color("3ed6a0"), Color("ff6bd0")])
	p.color_initial_ramp = g
	p.local_coords = true
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(3.0, 0.3, 3.0)
	p.position = Vector3(0, 1.0, -3.0)
	kart.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)

# ---------- ghosts and trails (2026-12-26) ----------

## A kart made of light: clear in the middle, bright at its edges, thin lines running down it.
static func ghost_material(col: Color) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, cull_back, blend_add, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color = vec3(0.4, 0.9, 1.0);
uniform float strength = 1.0;
varying float high;
void vertex() {
	high = VERTEX.y;
}
void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float lines = 0.75 + 0.25 * sin(high * 34.0 - TIME * 5.0);
	ALBEDO = tint * (0.16 + edge * 0.95) * lines;
	ALPHA = strength;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("tint", col)
	return m

static func trail(w, kind: String) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = [18, 26, 48][w.quality]
	p.lifetime = 0.9
	p.local_coords = false
	p.emitting = false
	p.direction = Vector3(0, 0.4, 1)
	p.spread = 22.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.6
	p.gravity = Vector3.ZERO
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.75, 0.25, 0.1)
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.2
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0.05))
	p.scale_amount_curve = shrink
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 0.2
	p.mesh = bm
	p.material_override = w._glow
	p.angular_velocity_min = -260.0
	p.angular_velocity_max = 260.0
	var ramp := Gradient.new()
	var set_ramp := func(cols: Array) -> void:
		ramp.offsets = PackedFloat32Array(range(cols.size()).map(func(i): return float(i) / maxi(cols.size() - 1, 1)))
		ramp.colors = PackedColorArray(cols)
	match kind:
		"bubbles":
			p.mesh = _dot(w, 0.17, 8)
			p.gravity = Vector3(0, 2.4, 0)
			set_ramp.call([Color("7fe0ff"), Color("d8f7ff")])
		"petals":
			bm.size = Vector3(0.24, 0.02, 0.16)
			p.gravity = Vector3(0, -1.2, 0)
			p.lifetime = 1.3
			set_ramp.call([Color("ff8fb8"), Color("ffc4d8")])
		"sparks":
			bm.size = Vector3.ONE * 0.09
			p.initial_velocity_max = 6.0
			p.spread = 50.0
			p.gravity = Vector3(0, -9, 0)
			set_ramp.call([Color("fff3b0"), Color("ff9a2e")])
		"coins":
			var st: SurfaceTool = w.new_st()
			w.cyl(st, w.at(0, -0.02, 0), 0.17, 0.17, 0.05, Color.WHITE, 10)
			p.mesh = st.commit()
			p.gravity = Vector3(0, -5, 0)
			p.initial_velocity_max = 4.0
			set_ramp.call([Color("ffcf2e"), Color("e09a10")])
		"fire":
			p.mesh = _dot(w, 0.24, 6)
			p.gravity = Vector3(0, 3.4, 0)
			p.lifetime = 0.7
			set_ramp.call([Color("fff0a0"), Color("ff8a1a"), Color("c81a0a")])
		"ice":
			var st: SurfaceTool = w.new_st()
			w.cyl(st, w.at(0, 0, 0), 0.1, 0.0, 0.26, Color.WHITE, 4)
			w.cyl(st, Transform3D(Basis(Vector3.RIGHT, PI), Vector3.ZERO), 0.1, 0.0, 0.14, Color.WHITE, 4)
			p.mesh = st.commit()
			p.gravity = Vector3(0, -2.2, 0)
			set_ramp.call([Color("eaffff"), Color("5ab8ff")])
		"stars":
			var st: SurfaceTool = w.new_st()
			for k in 5:
				var a := TAU * k / 5.0 + PI / 2.0
				var tip := Vector3(cos(a), sin(a), 0) * 0.24
				var l := Vector3(cos(a + 0.63), sin(a + 0.63), 0) * 0.1
				var r := Vector3(cos(a - 0.63), sin(a - 0.63), 0) * 0.1
				w.quad(st, Vector3.ZERO, l, tip, r, Color.WHITE, Vector3.BACK)
			p.mesh = st.commit()
			p.lifetime = 1.2
			set_ramp.call([Color("fffbe0"), Color("ffd23f"), Color("ff8ad0")])
		"rainbow":
			bm.size = Vector3(0.22, 0.07, 0.5)
			p.spread = 4.0
			p.angular_velocity_min = 0.0
			p.angular_velocity_max = 0.0
			p.lifetime = 1.0
			set_ramp.call([Color.WHITE, Color.WHITE])
			var hue := Gradient.new()
			hue.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8, 1.0])
			hue.colors = PackedColorArray([Color("ff3b3b"), Color("ff9a2e"), Color("ffe14a"), Color("4ae06a"), Color("3aa0ff"), Color("b25bff")])
			p.color_initial_ramp = hue
	p.color_ramp = ramp
	return p

static func _dot(w, r: float, seg: int) -> ArrayMesh:
	var st: SurfaceTool = w.new_st()
	w.ball(st, w.at(0, 0, 0), r, Color.WHITE, seg, 4)
	return st.commit()
