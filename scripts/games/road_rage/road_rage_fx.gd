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
	if tex == null or w.track.theme == "tropical":   # the boardwalk keeps its planks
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
	var sand: bool = theme in ["desert", "egypt", "rome", "snow"]
	var bare: bool = theme in ["city", "newyork", "lava", "viral"]
	m.set_shader_parameter("mask", Vector3(0, 0, 1) if sand else (Vector3(0.4, 0.3, 0.3) if bare else Vector3(1, 0, 0)))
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
static func thin(mesh: ArrayMesh, cell: float) -> ArrayMesh:
	var arr := mesh.surface_get_arrays(0)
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

## Three rings of hills (or crags, or dunes), each further one paler, all of them sinking into the haze at
## their foot. Colours are final (no light, no fog on them), so the far one is as clear as the near one.
static func ridges(w, mid: Vector2, rad: float, base: Color) -> void:
	var theme := str(w.track.theme)
	var sharp: bool = theme in ["mountain", "snow", "lava"]
	var haze: Color = w.pal.hz
	var noise := FastNoiseLite.new()
	noise.seed = 900 + int(w.track.index)
	noise.frequency = 1.0
	noise.fractal_octaves = 4 if sharp else 3
	noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED if sharp else FastNoiseLite.FRACTAL_FBM
	var st: SurfaceTool = w.new_st()
	var n := 160
	var foot: float = float(w.pal.floor) - 4.0
	for layer in 3:                                    # the far ring first
		var far := 2 - layer
		var r := rad * (1.0 + 0.34 * far)
		var tall := ([62.0, 100.0, 150.0] if not sharp else [110.0, 190.0, 260.0])[far] as float
		if theme in ["desert", "egypt"]:
			tall *= 0.5
		var top := base.lerp(haze, 0.12 + 0.27 * far)
		var low := top.lerp(haze, 0.55)
		var hs: Array[float] = []
		for i in n:
			var a := TAU * i / n
			var v := noise.get_noise_3d(cos(a) * (2.6 + layer), layer * 7.7, sin(a) * (2.6 + layer)) * 0.5 + 0.5
			hs.append(tall * (0.22 + 0.95 * v * v))
		for i in n:
			var j := (i + 1) % n
			var d0 := Vector2(cos(TAU * i / n), sin(TAU * i / n))
			var d1 := Vector2(cos(TAU * j / n), sin(TAU * j / n))
			var p0 := mid + d0 * r
			var p1 := mid + d1 * r
			# a slope that faces the sun is lighter
			var lean := clampf((hs[j] - hs[i]) / tall * 2.2, -1.0, 1.0)
			var c := top.lightened(maxf(lean, 0.0) * 0.22).darkened(maxf(-lean, 0.0) * 0.2)
			var rows := [[0.0, low], [0.45, low.lerp(c, 0.65)], [1.0, c]]
			if theme in ["mountain", "snow"]:
				var snow := Color("f4f8ff").lerp(haze, 0.1 + 0.2 * far).darkened((0.5 if w._voodoo() else 0.0) + maxf(-lean, 0.0) * 0.18)
				rows = [[0.0, low], [0.45, low.lerp(c, 0.65)], [0.66, c], [0.7, snow], [1.0, snow]]
			for k in rows.size() - 1:
				var u0: float = rows[k][0]
				var u1: float = rows[k + 1][0]
				var corners := [[p0, hs[i] * u0, rows[k][1]], [p1, hs[j] * u0, rows[k][1]], [p1, hs[j] * u1, rows[k + 1][1]], [p0, hs[i] * u1, rows[k + 1][1]]]
				for q in [0, 1, 2, 0, 2, 3]:
					st.set_color(corners[q][2])
					st.set_normal(Vector3.UP)
					st.add_vertex(Vector3(corners[q][0].x, foot + corners[q][1], corners[q][0].y))
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_fog = true
	w._mesh(st, mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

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
	if on_grass and tr.theme != "viral":
		_stands(w, dim)

## Three lamps under the start arch: red one by one with the countdown, green at GO (world.update()).
static func _lamps(w) -> void:
	w.start_lamps.clear()
	var tr: Dictionary = w.track
	var d: Vector2 = tr.dir[0]
	var b := Basis.looking_at(Vector3(d.x, 0, d.y), Vector3.UP)
	var p: Vector3 = tr.pos[0] + Vector3(0, 5.0, 0)
	var st: SurfaceTool = w.new_st()
	w.box(st, Transform3D(b, p), Vector3(4.6, 1.3, 0.3), Color("16161d"))
	for sx in [-1.8, 1.8]:
		w.box(st, Transform3D(b, p + b * Vector3(sx, 0.75, 0)), Vector3(0.12, 0.5, 0.12), Color("8a8f99"))
	w._mesh(st, w._lit)
	var ball := SphereMesh.new()
	ball.radius = 0.46
	ball.height = 0.92
	ball.radial_segments = 14
	ball.rings = 7
	for k in 3:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var mi := MeshInstance3D.new()
		mi.mesh = ball
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.transform = Transform3D(b * Basis.from_scale(Vector3(1, 1, 0.5)), p + b * Vector3((k - 1) * 1.4, 0, 0.14))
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
	var shirts := [Color("e23b2e"), Color("ffd23f"), Color("3aa0ff"), Color("3ed6a0"), Color("f4f4f4"), Color("a35bd6"), Color("ff8a2a")]
	var skins := [Color("f0c8a0"), Color("c68a5a"), Color("8a5a3a"), Color("e0b088")]
	for row in 4:
		for k in 15:
			if rng.randf() < 0.16:
				continue
			var at := Vector3(-7.2 + k * 1.03 + rng.randf_range(-0.15, 0.15), 1.0 + row * 0.9, -row * 1.3 + 0.1)
			w.box(st, Transform3D(Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)), at + Vector3(0, 0.36, 0)), Vector3(0.52, 0.72, 0.34), shirts[rng.randi() % shirts.size()].darkened(dim))
			w.box(st, Transform3D(Basis.IDENTITY, at + Vector3(0, 0.93, 0)), Vector3(0.34, 0.36, 0.34), skins[rng.randi() % skins.size()].darkened(dim))
			if rng.randf() < 0.3:                    # an arm in the air
				w.box(st, Transform3D(Basis(Vector3.BACK, rng.randf_range(-0.4, 0.4)), at + Vector3(0.32, 1.0, 0)), Vector3(0.13, 0.7, 0.13), skins[rng.randi() % skins.size()].darkened(dim))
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
