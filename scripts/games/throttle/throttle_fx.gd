extends RefCounted

## Throttle: shaders kept once, far-away versions of meshes, the hills on the horizon, people, weather, confetti, ghosts
## and trails (grown out of Road Rage's fx file; `w` is always the world, throttle_world.gd).

const Warm = preload("res://scripts/games/throttle/warm_start.gd")
const ART := "res://games/throttle/art/"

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

static var _shaders := {}
static func _shader(code: String) -> Shader:
	if not _shaders.has(code):
		var s := Shader.new()
		Warm.code(s, code)       # may wait for its turn (warm_start.gd)
		_shaders[code] = s
	else:
		Warm.need(_shaders[code])
	return _shaders[code]

# ---------- far-away versions ----------

## The same shape with its corners pulled together into cells of `cell` metres: triangles that fall flat
## go. null when that saves too little to be worth a second mesh.
## Shapes that take time to make (people, shops, the simpler versions of everything) are made once and kept: the next
## race starts sooner. key = whatever decides how it looks. Emptied when it grows (a tour of every country).
static var _kept := {}
const STONE_SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform sampler2D stones : filter_linear_mipmap, repeat_enable;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform vec3 cover : source_color;            // moss, sand or snow that lies on top
uniform float much = 0.5;
varying vec3 at;
varying vec3 up;
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec2 q = abs(up.x) > abs(up.z) ? at.zy : at.xy;
	vec2 flat_ = mix(q, at.xz, step(0.6, up.y));
	vec3 a = texture(detail, flat_ * vec2(0.16, 0.42)).rgb;       // layers lying in the rock
	vec3 b = texture(detail, at.xz * 0.11 + q * 0.13).rgb;
	float crack = 1.0 - smoothstep(0.0, 0.035, abs(b.g - 0.5));
	float grain = texture(stones, flat_ * 1.7).b;
	vec3 col = COLOR.rgb * (0.72 + 0.55 * a.g + 0.3 * (grain - 0.5)) * (1.0 - 0.38 * crack);
	float top = smoothstep(0.35, 0.75, up.y + (b.r - 0.5) * 0.7) * much;
	ALBEDO = mix(col, cover * (0.7 + 0.5 * b.r), top);
	ROUGHNESS = 1.0;
}
"""

## A full house for the price of one flat face: people painted on the step behind each row of an arena's stand. Each
## is a head and shoulders in their own colours, some bob up and down, now and then a camera flashes.
## UV.x = metres along the stand, UV.y = 0 at the seat .. 1 at the next row's feet, UV2.x = which row.
const CROWD := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec3 seat : source_color = vec3(0.07, 0.08, 0.14);
uniform float lit = 0.8;
float h1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
// one row of people: xy = where on the step (metres along, metres up), row = which row. rgb + how much of them is there
vec4 folk(vec2 at, float row, float shade) {
	float cell = at.x / 0.56;
	vec2 key = vec2(floor(cell), row);
	float who = h1(key);
	float up = 0.09 * step(0.45, h1(key + 9.0)) * max(0.0, sin(TIME * (2.5 + 3.0 * h1(key + 3.1)) + who * 40.0));
	vec2 m = vec2((fract(cell) - 0.5) * 0.56, at.y - up - 0.1 * (h1(key + 4.4) - 0.5));
	float body = (1.0 - smoothstep(0.24, 0.29, abs(m.x) + max(m.y - 0.6, 0.0) * 0.7)) * (1.0 - smoothstep(0.84, 0.88, m.y));
	float head = 1.0 - smoothstep(0.115, 0.14, length(m - vec2(0.0, 1.0)));
	vec3 shirt = 0.5 + 0.45 * cos(6.2832 * (h1(key + 1.7) + vec3(0.0, 0.33, 0.67)));
	shirt = mix(shirt, vec3(0.55, 0.52, 0.5), 0.45);                // a crowd is mostly ordinary coats
	shirt = mix(shirt, vec3(h1(key + 5.3) > 0.5 ? 0.85 : 0.1), step(0.55, h1(key + 7.9)));
	vec3 skin = mix(vec3(0.9, 0.7, 0.55), vec3(0.4, 0.26, 0.18), h1(key + 2.3));
	vec3 hair = mix(vec3(0.08, 0.06, 0.05), vec3(0.6, 0.45, 0.2), step(0.7, h1(key + 6.1)) * h1(key + 8.2));
	skin = mix(skin, hair, step(1.04, m.y) * step(0.3, h1(key + 11.0)));       // hair, or a cap in the colour of the shirt
	float here = step(who, 0.95);
	float flash = step(0.9988, h1(key + floor(TIME * 7.0) * 0.371)) * here * (1.0 - smoothstep(0.0, 0.3, length(m - vec2(0.0, 0.95))));
	return vec4(mix(shirt, skin, head) * shade + vec3(2.6, 2.6, 2.3) * flash, max(body, head) * here + flash);
}
void fragment() {
	vec2 at = vec2(UV.x, UV.y * 1.7);
	vec4 back = folk(at + vec2(0.28, -0.42), UV2.x + 0.5, lit * 0.62);     // the row behind looks over their shoulders
	vec4 front = folk(at, UV2.x, lit);
	vec3 col = mix(seat, back.rgb, min(back.a, 1.0));
	col = mix(col, front.rgb, min(front.a, 1.0));
	// far off a person is smaller than a dot: the stand goes over into the colour of them all
	float far = smoothstep(0.3, 1.1, fwidth(at.x / 0.56));
	ALBEDO = mix(col, mix(seat, vec3(0.42, 0.39, 0.4) * lit, 0.75), far);
}
"""

static func crowd_material(dim: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader(CROWD)
	m.set_shader_parameter("lit", 0.62 * (1.0 - dim))
	return m

## Rock with grain in it, and what the country lays on top of it.
static func stone_material(w) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader(STONE_SHADER)
	m.set_shader_parameter("stones", art("trail"))
	m.set_shader_parameter("detail", art("ground"))
	var t := str(w.track.theme)
	m.set_shader_parameter("cover", w.pal.snow if t == "snow" else (w.pal.sand if t == "desert" else (w.pal.dirt if t in ["volcano", "arena"] else (w.pal.g1 as Color).lightened(0.05))))
	m.set_shader_parameter("much", {"snow": 0.95, "forest": 0.6, "jungle": 0.8, "wild": 0.45, "desert": 0.25}.get(t, 0.2))
	return m

static func keep(key: String, make: Callable) -> Variant:
	if not _kept.has(key):
		if _kept.size() > 260:
			_kept.clear()
		_kept[key] = make.call()
	return _kept[key]

## Faces laid the wrong way round get their light from behind (the renderer turns their normals): lay them right.
static func sunny(mesh: ArrayMesh) -> ArrayMesh:
	if mesh == null or mesh.get_surface_count() == 0:
		return mesh
	var arr := mesh.surface_get_arrays(0)
	if arr[Mesh.ARRAY_NORMAL] == null:
		return mesh
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var ix := PackedInt32Array()
	if arr[Mesh.ARRAY_INDEX] != null:
		ix = arr[Mesh.ARRAY_INDEX]
	if ix.is_empty():
		ix = PackedInt32Array(range(v.size()))
	var turned := false
	for t in range(0, ix.size(), 3):
		var a := ix[t]
		var b := ix[t + 1]
		var c := ix[t + 2]
		if (v[c] - v[a]).cross(v[b] - v[a]).dot(n[a] + n[b] + n[c]) < 0.0:
			ix[t + 1] = c
			ix[t + 2] = b
			turned = true
	if not turned:
		return mesh
	arr[Mesh.ARRAY_INDEX] = ix
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out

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
uniform vec3 wood : source_color = vec3(0.1, 0.25, 0.14);
uniform float wood_to = 0.0;     // trees up to this share of the height (0 = none)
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
	if (wood_to > 0.0) {         // woods up the foot of it, ragged where they end, thin where it is steep
		float edge_ = wood_to * (0.6 + 0.8 * h) + (f - 0.5) * 0.16;
		float grow = (1.0 - smoothstep(edge_ - 0.06, edge_ + 0.03, UV.y / max(UV2.x, 1.0))) * (0.55 + 0.45 * smoothstep(0.25, 0.6, f2 + (side - 0.5) * 0.3));
		col = mix(col, wood * (0.74 + 0.4 * side) * (0.86 + 0.28 * f), grow);
	}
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
	var sharp: bool = theme in ["forest", "jungle", "snow", "volcano"]
	var dry: bool = theme == "desert"
	var haze: Color = w.pal.hz
	var dark := 0.5 if w._voodoo() else 0.0
	var noise := FastNoiseLite.new()
	noise.seed = 900 + int(w.track.index)
	noise.frequency = 1.0
	noise.fractal_octaves = 5 if sharp else 3
	noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED if sharp else FastNoiseLite.FRACTAL_FBM
	var foot: float = float(w.land.low) - 14.0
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
		var burnt: bool = theme == "volcano"        # black teeth against the glow
		m.set_shader_parameter("lit", top * 1.12 if burnt else top.lightened(0.16))
		m.set_shader_parameter("shade", top.darkened((0.4 if burnt else 0.24) - 0.04 * far))
		m.set_shader_parameter("haze", top.lerp(haze.lerp(w.pal.sky, 0.5) if theme == "forest" else haze, 0.7))
		m.set_shader_parameter("tall", tall)
		m.set_shader_parameter("grain", 0.85 - 0.1 * far if sharp else 0.32)
		m.set_shader_parameter("bands", 1.0 if theme in ["desert", "volcano"] else 0.0)
		if theme in ["snow", "forest"]:
			var white := Color("fbfdff").lerp(haze, 0.03 + 0.05 * far).lerp(w.pal.sky, 0.13 * far).darkened(dark)
			m.set_shader_parameter("snow", white)
			m.set_shader_parameter("snow_shade", white.lerp(Color("7f9cc6"), 0.42 - 0.06 * far).darkened(dark * 0.4))
			m.set_shader_parameter("snow_from", (0.2 if theme == "snow" else 0.62) + 0.04 * far)
		if theme in ["forest", "wild", "jungle", "snow"]:
			var leafy: Color = {"forest": Color("234f30"), "wild": Color("3b5a34"), "jungle": Color("226a34"), "snow": Color("3d5f5a")}[theme]
			m.set_shader_parameter("wood", leafy.darkened(dark * 0.8).lerp(haze, air * 0.42).lerp(w.pal.sky, air * 0.3))
			m.set_shader_parameter("wood_to", [0.86, 0.72, 0.58, 0.46][far] * (0.7 if theme == "snow" else 1.0))
		_ring(w, mid, r, foot, hs, m)

# ---------- people ----------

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
	if (!FRONT_FACING) NORMAL = -NORMAL;      // the light goes by the normals given, whichever way a face was laid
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
	return [sunny(st.commit()), sunny(far.commit())]

# ---------- the air ----------

## Bits that drift round the first camera; null for a track with clear air.
## Rain: thin streaks that fall past the camera.
static func _rain(w) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 420 if w.quality == 2 else 240
	p.lifetime = 0.55
	p.preprocess = 0.5
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(15, 3, 17)
	p.direction = Vector3(0.12, -1, 0)
	p.spread = 1.5
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 24.0
	p.initial_velocity_max = 30.0
	var q := QuadMesh.new()
	q.size = Vector2(0.026, 1.3)
	p.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.86, 0.92, 0.97, 0.34)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	p.material_override = m
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.set_meta("high", 9.0)
	w._root.add_child(p)
	return p

static func air(w) -> CPUParticles3D:
	var kinds := {
		"snow": [Color(1, 1, 1, 0.95), 0.14, -3.0, 260], "volcano": [Color(1.6, 0.6, 0.15), 0.12, 1.8, 100], "desert": [Color("ffe0b0", 0.5), 0.1, 0.0, 70],
		"forest": [Color("fff6c8", 0.75), 0.08, 0.1, 50], "jungle": [Color("d8f0a0", 0.8), 0.09, 0.2, 60], "arena": [Color("fff0d0", 0.35), 0.1, 0.1, 50],
	}
	var theme := str(w.track.theme)
	if bool(w.light.mood.get("storm", false)) and not w._voodoo():
		return _rain(w)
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
	var sh := _shader("""shader_type spatial;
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
""")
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