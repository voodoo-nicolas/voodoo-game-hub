extends RefCounted

## Moon Lander RELOADED: every object of the 3D view, made in code (no model files but the two rovers):
## the four landers, pads, base buildings, the astronaut, crates, pick-ups, gates, rocks.
## One mesh per material, corner colours for the paint. Sizes: 1 = ten of the rules engine's units;
## a lander's centre is the origin, its feet stand at y = -1.8.

const FOOT := -1.8

static var _mats := {}

## Builder: collects triangles with flat or smooth normals and a corner colour.
class Build:
	var st := SurfaceTool.new()
	var any := false

	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	func tri(a: Vector3, b: Vector3, c: Vector3, col: Color, na := Vector3.ZERO, nb := Vector3.ZERO, nc := Vector3.ZERO) -> void:
		var n := (c - a).cross(b - a)
		if n.length_squared() < 1e-12:
			return
		n = n.normalized()
		any = true
		st.set_color(col)
		st.set_uv(Vector2(a.x + a.z, a.y))
		st.set_normal(na if na != Vector3.ZERO else n)
		st.add_vertex(a)
		st.set_color(col)
		st.set_uv(Vector2(b.x + b.z, b.y))
		st.set_normal(nb if nb != Vector3.ZERO else n)
		st.add_vertex(b)
		st.set_color(col)
		st.set_uv(Vector2(c.x + c.z, c.y))
		st.set_normal(nc if nc != Vector3.ZERO else n)
		st.add_vertex(c)

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
		tri(a, b, c, col)
		tri(a, c, d, col)

	func box(at: Vector3, s: Vector3, col: Color, b := Basis.IDENTITY) -> void:
		var h := s / 2.0
		var p: Array = []
		for i in 8:
			p.append(at + b * Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z))
		quad(p[4], p[6], p[7], p[5], col)
		quad(p[1], p[3], p[2], p[0], col)
		quad(p[0], p[2], p[6], p[4], col)
		quad(p[5], p[7], p[3], p[1], col)
		quad(p[2], p[3], p[7], p[6], col)
		quad(p[0], p[4], p[5], p[1], col)

	## A turned shape: rings [radius, y], round (`smooth`) or faceted with n sides.
	func turn(at: Vector3, rings: Array, n: int, col: Color, smooth := false, b := Basis.IDENTITY, twist := 0.0, col2 = null) -> void:
		for r in rings.size() - 1:
			var r0: Array = rings[r]
			var r1: Array = rings[r + 1]
			var lean := Vector2(float(r1[1]) - float(r0[1]), float(r0[0]) - float(r1[0]))
			if lean.length() < 1e-6:
				continue
			lean = lean.normalized()
			for i in n:
				var a0 := TAU * i / n + twist
				var a1 := TAU * (i + 1) / n + twist
				var d0 := Vector3(cos(a0), 0, sin(a0))
				var d1 := Vector3(cos(a1), 0, sin(a1))
				var up := Vector3.UP
				var p00 := at + b * (d0 * float(r0[0]) + up * float(r0[1]))
				var p10 := at + b * (d1 * float(r0[0]) + up * float(r0[1]))
				var p01 := at + b * (d0 * float(r1[0]) + up * float(r1[1]))
				var p11 := at + b * (d1 * float(r1[0]) + up * float(r1[1]))
				var c: Color = col2 if (col2 != null and i % 2 == 1) else col
				if smooth:
					var n0 := b * (d0 * lean.x + up * lean.y)
					var n1 := b * (d1 * lean.x + up * lean.y)
					tri(p00, p11, p01, c, n0, n1, n0)          # (the winding decides which side is lit)
					tri(p00, p10, p11, c, n0, n1, n1)
				else:
					quad(p00, p10, p11, p01, c)

	func rod(a: Vector3, c: Vector3, r: float, col: Color, n := 6) -> void:
		var up := (c - a).normalized()
		var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
		turn(a, [[r, 0.0], [r, a.distance_to(c)]], n, col, true, Basis(side, up, side.cross(up)))

	func ball(at: Vector3, r: Vector3, col: Color, n := 12) -> void:
		var rings: Array = []
		var m := maxi(4, int(n / 2.0))
		for i in m + 1:
			var a := -PI / 2.0 + PI * i / m
			rings.append([maxf(0.001, cos(a)), sin(a)])
		turn(at, rings, n, col, true, Basis.from_scale(r))

	func into(parent: Node3D, mat: Material, shadow := true) -> MeshInstance3D:
		if not any:
			return null
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		return mi

const FOIL := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D fbm : repeat_enable, filter_linear_mipmap;
uniform vec3 lo : source_color = vec3(0.3);
uniform vec3 hi : source_color = vec3(0.0);
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	// crumpled foil: small flat facets that each catch the light their own way
	vec2 q = lp.xy * 1.9 + lp.z * 1.3;
	float a = texture(fbm, q).r;
	float b = texture(fbm, q * 1.7 + 0.31).r;
	NORMAL = normalize(NORMAL + vec3(a - 0.5, b - 0.5, 0.0) * 1.7);
	ALBEDO = COLOR.rgb * (0.55 + 0.9 * a);
	METALLIC = 0.35;
	ROUGHNESS = 0.34;
	SPECULAR = 0.8;
	vec3 r = reflect(-VIEW, NORMAL);
	EMISSION = COLOR.rgb * (mix(lo, hi, smoothstep(-0.2, 0.7, r.y)) * 0.55 + pow(max(NORMAL.y, 0.0), 6.0) * 0.30);
}
"""

## Painted metal: plates with seams and bolts, a little dirt, and the world's sky mirrored along the edges.
const HULL := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D fbm : repeat_enable, filter_linear_mipmap;
uniform vec3 lo : source_color = vec3(0.3);
uniform vec3 hi : source_color = vec3(0.0);
uniform float plate = 1.35;
varying vec3 lp;
varying vec3 ln;
void vertex() { lp = VERTEX; ln = NORMAL; }
void fragment() {
	vec3 a = abs(ln);
	vec2 q = a.y > max(a.x, a.z) ? lp.xz : (a.x > a.z ? lp.zy : lp.xy);
	vec2 g = q * plate;
	vec2 f = abs(fract(g) - 0.5);
	float w = max(fwidth(g.x) + fwidth(g.y), 0.02);
	float show = smoothstep(0.55, 0.12, w);
	float seam = smoothstep(0.5 - w * 0.9 - 0.012, 0.5, max(f.x, f.y)) * show;
	float bolt = smoothstep(0.035 + w * 0.4, 0.02, length(f - vec2(0.43))) * show;
	float n1 = texture(fbm, q * 0.35).r;
	float n2 = texture(fbm, q * 1.7 + 0.3).r;
	vec2 id = floor(g);
	float tone = fract(sin(dot(id, vec2(12.99, 78.23))) * 437.5);
	vec3 col = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) { col = mix(pow((col + 0.055) / 1.055, vec3(2.4)), col / 12.92, step(col, vec3(0.04045))); }
	col *= mix(1.0, 0.90 + 0.11 * tone, show) * (0.84 + 0.32 * n1);
	col *= 1.0 - 0.34 * seam;
	col *= 1.0 - 0.35 * bolt;
	col = mix(col, col * vec3(0.80, 0.76, 0.71), smoothstep(0.58, 0.85, n2 * 0.7 + n1 * 0.4));
	ALBEDO = col;
	ROUGHNESS = clamp(0.36 + 0.4 * n2, 0.0, 1.0);
	SPECULAR = 0.55;
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fr = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
	vec3 up = reflect(-normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz), wn);
	EMISSION = mix(lo, hi, smoothstep(-0.1, 0.8, up.y)) * (0.05 + 0.55 * fr) * (0.5 + 0.5 * n1);
}
"""

## The sky every plate and every bit of foil mirrors.
static func sky(lo: Color, hi: Color, fbm: Texture2D) -> void:
	for k in ["foil", "hull"]:
		var m := mat(k) as ShaderMaterial
		m.set_shader_parameter("fbm", fbm)
		m.set_shader_parameter("lo", lo)
		m.set_shader_parameter("hi", hi)

static func mat(kind: String) -> Material:
	if _mats.has(kind):
		return _mats[kind]
	var m: Material
	if kind in ["foil", "hull"]:
		var s := ShaderMaterial.new()
		s.shader = Shader.new()
		s.shader.code = FOIL if kind == "foil" else HULL
		m = s
	else:
		var s := StandardMaterial3D.new()
		s.vertex_color_use_as_albedo = true
		s.vertex_color_is_srgb = true
		s.cull_mode = BaseMaterial3D.CULL_DISABLED
		match kind:
			"suit":
				s.roughness = 0.5
				s.metallic_specular = 0.5
				s.rim_enabled = true
				s.rim = 0.35
				s.rim_tint = 0.4
			"dark":
				s.roughness = 0.7
				s.metallic_specular = 0.35
			"rock":
				s.roughness = 1.0
				s.metallic_specular = 0.0
			"glass":
				s.roughness = 0.08
				s.metallic_specular = 1.0
				s.rim_enabled = true
				s.rim = 0.8
			"light":
				s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				s.albedo_color = Color(2.0, 2.0, 2.0)
			"gem":
				s.roughness = 0.12
				s.metallic_specular = 1.0
				s.emission_enabled = true
				s.emission = Color(0.35, 0.35, 0.35)
				s.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		m = s
	_mats[kind] = m
	return m

# ---------- the landers ----------

const STEEL := Color("aeb4c0")
const GUN := Color("3a3e49")
const BLACK := Color("14161c")

## A lander with its paint. Children: "Body" (everything), "Nozzles" (Marker3D per engine), "Lamp".
static func lander(ship: String, foil: Color, cabin: Color, skull: Texture2D = null) -> Node3D:
	var root := Node3D.new()
	var f := Build.new()
	var h := Build.new()
	var d := Build.new()
	var g := Build.new()
	var l := Build.new()
	var nozzles: Array = [Vector3(0, -1.0, 0)]
	match ship:
		"wasp": _wasp(f, h, d, g, l, foil, cabin)
		"ox":
			_ox(f, h, d, g, l, foil, cabin)
			nozzles = [Vector3(-0.72, -1.1, 0), Vector3(0.72, -1.1, 0)]
		"comet":
			_comet(f, h, d, g, l, foil, cabin)
			nozzles = [Vector3(0, -1.25, 0)]
		_: _pioneer(f, h, d, g, l, foil, cabin)
	f.into(root, mat("foil"))
	h.into(root, mat("hull"))
	d.into(root, mat("dark"))
	g.into(root, mat("glass"))
	l.into(root, mat("light"), false)
	if skull != null:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.95, 0.95)
		q.mesh = qm
		var m := StandardMaterial3D.new()
		m.albedo_texture = skull
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		q.material_override = m
		q.position = Vector3(0, 0.62 if ship != "ox" else 0.5, 1.12 if ship != "ox" else 1.32)
		root.add_child(q)
	root.set_meta("nozzles", nozzles)
	return root

static func _leg(d: Build, h: Build, top: Vector3, foot: Vector3, col: Color, thick := 0.055) -> void:
	h.rod(top, foot + Vector3(0, 0.08, 0), thick, col)
	h.rod(top.lerp(foot, 0.42), top.lerp(foot, 0.84), thick * 1.7, col.darkened(0.2))
	d.rod(Vector3(top.x * 0.85, top.y - 0.5, top.z * 0.85), top.lerp(foot, 0.7), thick * 0.6, STEEL)
	d.rod(Vector3(top.x * 0.45, top.y - 0.5, top.z * 1.05), top.lerp(foot, 0.7), thick * 0.5, STEEL)
	h.turn(Vector3(foot.x, FOOT, foot.z), [[0.02, 0.0], [0.3, 0.02], [0.34, 0.1], [0.12, 0.16], [0.02, 0.18]], 10, col.lightened(0.15), true)

static func _thrusters(d: Build, h: Build, at: Vector3) -> void:
	h.box(at, Vector3(0.16, 0.16, 0.16), STEEL)
	for v in [Vector3(0.0, 0.17, 0.0), Vector3(0.0, -0.17, 0.0), Vector3(signf(at.x) * 0.17, 0.0, 0.0)]:
		var up: Vector3 = v.normalized()
		var side := up.cross(Vector3.FORWARD).normalized()
		d.turn(at + v * 0.5, [[0.03, 0.0], [0.075, 0.13]], 6, GUN, true, Basis(side, up, side.cross(up)))

static func _dish(h: Build, d: Build, foot: Vector3, at: Vector3, r: float, look: Vector3, col: Color) -> void:
	d.rod(foot, at, 0.03, STEEL)
	var up := look.normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.8 else Vector3.RIGHT).normalized()
	h.turn(at, [[0.02, 0.0], [r * 0.6, r * 0.12], [r, r * 0.4]], 12, col, true, Basis(side, up, side.cross(up)))
	d.rod(at, at + up * r * 0.75, 0.015, STEEL)

## The classic two-stage lander: a foil octagon on four legs, the cabin above it.
static func _pioneer(f: Build, h: Build, d: Build, g: Build, l: Build, foil: Color, cabin: Color) -> void:
	var t := PI / 8.0
	f.turn(Vector3.ZERO, [[0.6, -0.62], [1.22, -0.55], [1.25, 0.12], [1.05, 0.2]], 8, foil, false, Basis.IDENTITY, t, foil.darkened(0.18))
	d.turn(Vector3.ZERO, [[1.27, -0.27], [1.27, -0.17]], 8, BLACK, false, Basis.IDENTITY, t)
	d.turn(Vector3.ZERO, [[1.06, 0.19], [1.0, 0.27], [0.4, 0.27]], 8, GUN, false, Basis.IDENTITY, t)
	d.turn(Vector3(0, -0.6, 0), [[0.16, 0.0], [0.24, -0.12], [0.44, -0.46]], 14, GUN, true)
	# cabin: a faceted drum, a face plate with two windows looking down, round tanks at the sides
	h.turn(Vector3(0, 0, 0.0), [[0.86, 0.27], [0.92, 0.5], [0.84, 0.98], [0.5, 1.2], [0.0, 1.2]], 8, cabin, false, Basis.IDENTITY, t, cabin.darkened(0.12))
	h.box(Vector3(0, 0.62, 0.78), Vector3(0.95, 0.62, 0.22), cabin.lightened(0.08), Basis(Vector3.RIGHT, -0.12))
	for s in [-1.0, 1.0]:
		g.tri(Vector3(s * 0.1, 0.86, 0.93), Vector3(s * 0.42, 0.88, 0.92), Vector3(s * 0.34, 0.6, 0.9), Color("1d3f6e"))
		l.tri(Vector3(s * 0.14, 0.845, 0.94), Vector3(s * 0.3, 0.855, 0.935), Vector3(s * 0.28, 0.77, 0.93), Color(0.35, 0.6, 0.85))
		f.ball(Vector3(s * 0.96, 0.52, 0.1), Vector3(0.3, 0.36, 0.36), foil.lightened(0.05), 20)
		_thrusters(d, h, Vector3(s * 1.12, 0.95, 0.42))
		_thrusters(d, h, Vector3(s * 1.12, 0.95, -0.42))
		d.rod(Vector3(s * 0.7, 0.9, 0.35), Vector3(s * 1.12, 0.95, 0.42), 0.03, STEEL)
		for z in [-1.0, 1.0]:
			_leg(d, h, Vector3(s * 0.98, 0.05, z * 0.62), Vector3(s * 1.6, FOOT, z * 1.0), foil.lerp(STEEL, 0.55))
	h.box(Vector3(0, 0.38, 0.9), Vector3(0.36, 0.1, 0.12), STEEL)          # the hatch and its ladder
	for i in 5:
		d.box(Vector3(0, 0.12 - i * 0.2, 1.24), Vector3(0.3, 0.035, 0.04), STEEL)
	d.rod(Vector3(-0.15, 0.2, 1.22), Vector3(-0.15, -0.85, 1.26), 0.018, STEEL)
	d.rod(Vector3(0.15, 0.2, 1.22), Vector3(0.15, -0.85, 1.26), 0.018, STEEL)
	h.turn(Vector3(0, 1.18, 0), [[0.36, 0.0], [0.36, 0.2], [0.28, 0.26], [0.0, 0.26]], 12, STEEL, true)
	_dish(h, d, Vector3(0.5, 1.05, -0.1), Vector3(0.74, 1.52, 0.0), 0.27, Vector3(0.45, 0.8, 0.5), Color("e8eaf0"))
	d.rod(Vector3(-0.45, 1.1, 0), Vector3(-0.6, 1.95, 0), 0.016, STEEL)
	l.ball(Vector3(-0.6, 1.97, 0), Vector3.ONE * 0.05, Color(1.0, 0.25, 0.2), 6)
	l.ball(Vector3(-1.26, 0.0, 0.3), Vector3.ONE * 0.05, Color(1.0, 0.2, 0.2), 6)
	l.ball(Vector3(1.26, 0.0, 0.3), Vector3.ONE * 0.05, Color(0.3, 1.0, 0.4), 6)

## Small and quick: a glass bubble on a slim frame, stubby fins, long thin legs.
static func _wasp(f: Build, h: Build, d: Build, g: Build, l: Build, foil: Color, cabin: Color) -> void:
	g.ball(Vector3(0, 0.55, 0.28), Vector3(0.66, 0.68, 0.66), Color("274a78"), 26)
	h.ball(Vector3(0, 0.5, -0.12), Vector3(0.74, 0.76, 0.66), cabin, 26)
	h.turn(Vector3(0, 0.42, 0.24), [[0.7, -0.06], [0.74, 0.0], [0.7, 0.06]], 18, foil, true)
	f.turn(Vector3.ZERO, [[0.35, -0.55], [0.8, -0.42], [0.84, -0.05], [0.6, 0.08]], 6, foil, false, Basis.IDENTITY, 0.0, BLACK)
	d.turn(Vector3(0, -0.5, 0), [[0.14, 0.0], [0.2, -0.12], [0.36, -0.5]], 12, GUN, true)
	for s in [-1.0, 1.0]:
		h.tri(Vector3(s * 0.62, 0.55, -0.25), Vector3(s * 1.55, 0.12, -0.5), Vector3(s * 0.7, -0.1, -0.3), foil)
		h.tri(Vector3(s * 0.62, 0.55, -0.31), Vector3(s * 0.7, -0.1, -0.36), Vector3(s * 1.55, 0.12, -0.55), foil.darkened(0.3))
		f.turn(Vector3(s * 1.0, -0.2, 0.0), [[0.05, -0.3], [0.19, -0.2], [0.19, 0.2], [0.05, 0.34]], 10, cabin, true)
		_thrusters(d, h, Vector3(s * 0.95, 0.72, 0.1))
		l.ball(Vector3(s * 1.55, 0.12, -0.5), Vector3.ONE * 0.06, Color(1.0, 0.2, 0.2) if s < 0 else Color(0.3, 1.0, 0.4), 6)
		for z in [-1.0, 1.0]:
			_leg(d, h, Vector3(s * 0.62, -0.05, z * 0.4), Vector3(s * 1.45, FOOT, z * 0.85), STEEL, 0.04)
	d.rod(Vector3(0.1, 1.2, -0.2), Vector3(0.35, 1.9, -0.3), 0.015, STEEL)
	l.ball(Vector3(0.35, 1.92, -0.3), Vector3.ONE * 0.045, Color(1.0, 0.8, 0.3), 6)

## The hauler: two engines, a cage of beams, a wide cabin, thick legs.
static func _ox(f: Build, h: Build, d: Build, g: Build, l: Build, foil: Color, cabin: Color) -> void:
	f.box(Vector3(0, -0.2, 0), Vector3(2.5, 0.72, 1.7), foil)
	d.box(Vector3(0, -0.2, 0), Vector3(2.56, 0.12, 1.76), BLACK)
	h.box(Vector3(0, 0.55, 0.1), Vector3(1.7, 0.78, 1.35), cabin)
	h.box(Vector3(0, 1.0, -0.05), Vector3(1.3, 0.2, 1.0), cabin.darkened(0.15))
	g.box(Vector3(0, 0.68, 0.8), Vector3(1.4, 0.34, 0.06), Color("1d3f6e"), Basis(Vector3.RIGHT, -0.15))
	l.box(Vector3(-0.3, 0.76, 0.85), Vector3(0.5, 0.05, 0.02), Color(0.35, 0.6, 0.85), Basis(Vector3.RIGHT, -0.15))
	for i in 7:                                  # warning stripes under the window
		h.box(Vector3(-0.66 + i * 0.22, 0.28, 0.8), Vector3(0.11, 0.12, 0.03), Color("e8b020") if i % 2 == 0 else BLACK)
	for s in [-1.0, 1.0]:
		d.turn(Vector3(s * 0.72, -0.55, 0), [[0.18, 0.0], [0.24, -0.12], [0.42, -0.55]], 12, GUN, true)
		f.turn(Vector3(s * 1.12, 0.62, -0.1), [[0.1, -0.42], [0.34, -0.3], [0.34, 0.35], [0.1, 0.5]], 12, STEEL.lightened(0.2), true)
		d.rod(Vector3(s * 1.2, 0.2, 0.75), Vector3(s * 0.6, 1.05, 0.5), 0.05, STEEL)
		_thrusters(d, h, Vector3(s * 1.5, 0.3, 0.5))
		_thrusters(d, h, Vector3(s * 1.5, 0.3, -0.5))
		l.box(Vector3(s * 1.0, 0.0, 0.87), Vector3(0.22, 0.1, 0.03), Color(1.0, 0.95, 0.75))
		for z in [-1.0, 1.0]:
			_leg(d, h, Vector3(s * 1.15, -0.2, z * 0.75), Vector3(s * 1.7, FOOT, z * 1.1), foil.lerp(STEEL, 0.5), 0.085)
	_dish(h, d, Vector3(-0.5, 1.1, -0.2), Vector3(-0.6, 1.45, -0.1), 0.3, Vector3(-0.4, 0.8, 0.5), Color("e8eaf0"))
	l.ball(Vector3(0.5, 1.16, 0.2), Vector3.ONE * 0.06, Color(1.0, 0.6, 0.15), 6)

## A racer: a smooth pointed body on three swept fins that are its legs.
static func _comet(f: Build, h: Build, d: Build, g: Build, l: Build, foil: Color, cabin: Color) -> void:
	cabin = cabin.darkened(0.30)          # a big smooth body: full white would burn out in the sun
	foil = foil.darkened(0.15)
	h.turn(Vector3.ZERO, [[0.42, -0.85], [0.7, -0.45], [0.8, 0.1], [0.72, 0.7]], 20, cabin, true)
	h.turn(Vector3.ZERO, [[0.72, 0.7], [0.55, 1.25], [0.3, 1.7], [0.0, 2.0]], 20, foil, true)
	h.turn(Vector3.ZERO, [[0.815, 0.0], [0.815, 0.16]], 20, foil, true)
	d.turn(Vector3(0, -0.85, 0), [[0.3, 0.05], [0.26, -0.05], [0.42, -0.42]], 14, GUN, true)
	g.ball(Vector3(0, 0.62, 0.6), Vector3(0.24, 0.27, 0.16), Color("1d3f6e"), 12)
	h.turn(Vector3(0, 0.62, 0.68), [[0.3, -0.03], [0.32, 0.03]], 14, STEEL, true, Basis(Vector3.RIGHT, PI / 2.0))
	l.ball(Vector3(-0.07, 0.7, 0.75), Vector3(0.06, 0.05, 0.02), Color(0.5, 0.8, 1.0), 6)
	for q in [[-1.0, 0.35], [1.0, 0.35], [0.0, -1.0]]:
		var out := Vector3(q[0], 0, q[1]).normalized()
		var side := out.cross(Vector3.UP) * 0.05
		var a := out * 0.7 + Vector3(0, 0.15, 0)
		var b := out * 1.45 + Vector3(0, -0.9, 0)
		var c := out * 1.6 + Vector3(0, FOOT + 0.05, 0)
		var e := out * 0.6 + Vector3(0, -0.6, 0)
		for s in [-1.0, 1.0]:
			f.tri(a + side * s, b + side * s, e + side * s, foil)
			f.tri(b + side * s, c + side * s, e + side * s, foil.darkened(0.12))
		h.turn(Vector3(c.x, FOOT, c.z), [[0.02, 0.0], [0.24, 0.02], [0.24, 0.1], [0.05, 0.16]], 10, STEEL, true)
	l.ball(Vector3(0, 2.02, 0), Vector3.ONE * 0.06, Color(1.0, 0.3, 0.2), 6)

# ---------- on the ground ----------

## A landing pad w wide: a thick deck, a painted ring, edge lamps, legs into the rock.
static func pad(w: float, floats: bool, col: Color) -> Node3D:
	var root := Node3D.new()
	var h := Build.new()
	var d := Build.new()
	var l := Build.new()
	h.box(Vector3(0, -0.18, 0), Vector3(w, 0.36, 5.4), Color("70778a"))
	d.box(Vector3(0, 0.0, 0), Vector3(w - 0.5, 0.05, 4.9), Color("2b2f3a"))
	h.turn(Vector3(0, 0.035, 0), [[2.05, 0.0], [1.75, 0.005]], 28, Color("e9edf5"), true)
	for s in [-1.0, 1.0]:
		h.box(Vector3(0, 0.04, 0), Vector3(0.24, 0.012, 2.6), Color("e9edf5"), Basis(Vector3.UP, s * PI / 4.0))
	h.box(Vector3(0, -0.2, 2.72), Vector3(w, 0.42, 0.06), Color("8b93a6"))
	var n := maxi(3, int(w / 1.6))
	for i in n:                                 # warning stripes along the front edge
		h.box(Vector3(-w / 2.0 + (i + 0.5) * w / n, -0.2, 2.77), Vector3(w / n * 0.45, 0.3, 0.02), Color("e8b020") if i % 2 == 0 else Color("20232b"))
	for sx in [-1.0, 1.0]:
		for z in [-2.5, 0.0, 2.5]:
			d.box(Vector3(sx * (w / 2.0 - 0.12), 0.14, z), Vector3(0.2, 0.22, 0.2), GUN)
			l.ball(Vector3(sx * (w / 2.0 - 0.12), 0.32, z), Vector3(0.13, 0.11, 0.13), col, 8)
	if floats:                                  # the barge hangs on four round lifters
		for sx in [-1.0, 1.0]:
			for z in [-1.8, 1.8]:
				d.turn(Vector3(sx * w * 0.32, -0.36, z), [[0.3, 0.0], [0.75, -0.2], [0.65, -0.65], [0.4, -0.7]], 12, GUN, true)
				l.turn(Vector3(sx * w * 0.32, -1.04, z), [[0.0, -0.02], [0.5, 0.0]], 12, Color(0.35, 0.8, 1.0), true)
	else:
		for sx in [-1.0, 1.0]:
			for z in [-2.2, 2.2]:
				d.box(Vector3(sx * (w / 2.0 - 0.4), -1.3, z), Vector3(0.34, 2.0, 0.34), GUN)
	h.into(root, mat("hull"))
	d.into(root, mat("dark"))
	l.into(root, mat("light"), false)
	return root

## A flat spot marked for a pick-up: four corner lamps and a cloth cross on the ground.
static func spot(w: float) -> Node3D:
	var root := Node3D.new()
	var h := Build.new()
	var l := Build.new()
	for s in [-1.0, 1.0]:
		h.box(Vector3(0, 0.05, 0.6), Vector3(3.4, 0.03, 0.5), Color("ff8a2a"), Basis(Vector3.UP, s * 0.7))
		for z in [-1.8, 2.4]:
			h.turn(Vector3(s * (w / 2.0 - 0.3), 0, z), [[0.2, 0.0], [0.05, 0.5]], 6, Color("d9dce4"))
			l.ball(Vector3(s * (w / 2.0 - 0.3), 0.56, z), Vector3.ONE * 0.12, Color(1.0, 0.65, 0.2), 6)
	h.into(root, mat("hull"), false)
	l.into(root, mat("light"), false)
	return root

## Someone in a white suit, about a third of a lander tall. Children "ArmL", "ArmR", "LegL", "LegR".
static func astronaut(suit := Color("eef0f4"), trim := Color("ff7a2a")) -> Node3D:
	var root := Node3D.new()
	var b := Build.new()
	var g := Build.new()
	b.ball(Vector3(0, 0.72, 0), Vector3(0.21, 0.27, 0.17), suit, 10)
	b.box(Vector3(0, 0.76, -0.2), Vector3(0.32, 0.4, 0.16), suit.darkened(0.2))
	b.box(Vector3(0, 0.74, 0.155), Vector3(0.18, 0.12, 0.05), trim)
	b.ball(Vector3(0, 1.1, 0), Vector3(0.17, 0.18, 0.17), suit, 10)
	g.ball(Vector3(0, 1.11, 0.06), Vector3(0.14, 0.13, 0.13), Color("e0a030"), 10)
	b.into(root, mat("suit"))
	g.into(root, mat("glass"))
	for s in [["ArmL", -0.22, 0.9, 0.36, 0.06], ["ArmR", 0.22, 0.9, 0.36, 0.06], ["LegL", -0.1, 0.5, 0.48, 0.085], ["LegR", 0.1, 0.5, 0.48, 0.085]]:
		var j := Node3D.new()
		j.name = s[0]
		j.position = Vector3(s[1], s[2], 0)
		var p := Build.new()
		p.rod(Vector3.ZERO, Vector3(0, -s[3], 0), s[4], suit)
		p.ball(Vector3(0, -s[3], 0.02), Vector3.ONE * s[4] * 1.35, trim if str(s[0]).begins_with("Arm") else suit.darkened(0.45), 8)
		p.into(j, mat("suit"))
		root.add_child(j)
	return root

static func crate(col := Color("d98a2b")) -> Node3D:
	var root := Node3D.new()
	var h := Build.new()
	var l := Build.new()
	h.box(Vector3(0, 0.5, 0), Vector3(1.1, 0.95, 1.0), col)
	for s in [-1.0, 1.0]:
		h.box(Vector3(s * 0.5, 0.5, 0), Vector3(0.14, 1.03, 1.08), STEEL)
		h.box(Vector3(0, 0.5 + s * 0.45, 0), Vector3(1.18, 0.1, 1.08), GUN)
	l.box(Vector3(0, 0.55, 0.52), Vector3(0.4, 0.12, 0.02), Color(0.4, 1.0, 0.6))
	h.into(root, mat("hull"))
	l.into(root, mat("light"), false)
	return root

## What hangs in the air to be picked up.
static func item(kind: String, gem: Color) -> Node3D:
	var root := Node3D.new()
	var h := Build.new()
	var l := Build.new()
	var j := Build.new()
	match kind:
		"crystal":
			for q in [[Vector3.ZERO, 1.0], [Vector3(0.45, -0.35, 0.1), 0.5], [Vector3(-0.42, -0.4, -0.1), 0.42]]:
				var k: float = q[1]
				j.turn(q[0], [[0.0, -0.75 * k], [0.42 * k, -0.15 * k], [0.34 * k, 0.25 * k], [0.0, 0.95 * k]], 6, gem, false, Basis.IDENTITY, 0.3, gem.lightened(0.35))
		"fuel":
			h.turn(Vector3.ZERO, [[0.0, -0.7], [0.45, -0.66], [0.48, -0.5], [0.48, 0.5], [0.45, 0.66], [0.0, 0.7]], 14, Color("e0392b"), true)
			h.turn(Vector3.ZERO, [[0.5, -0.14], [0.5, 0.2]], 14, Color("f5d76a"), true)
			h.turn(Vector3(0, 0.68, 0), [[0.14, 0.0], [0.14, 0.16], [0.0, 0.16]], 8, STEEL, true)
			l.turn(Vector3.ZERO, [[0.51, 0.0], [0.51, 0.07]], 14, Color(1.0, 0.7, 0.2), true)
		"battery":
			l.ball(Vector3.ZERO, Vector3.ONE * 0.36, Color(0.25, 0.75, 1.0), 12)
			for a in 3:
				h.turn(Vector3.ZERO, [[0.62, -0.05], [0.68, 0.0], [0.62, 0.05]], 20, STEEL, true, Basis(Vector3(1, 0.4 * a, 0.7).normalized(), a * 1.1))
		"repair":
			l.box(Vector3.ZERO, Vector3(0.95, 0.32, 0.3), Color(0.35, 1.0, 0.45))
			l.box(Vector3.ZERO, Vector3(0.32, 0.95, 0.3), Color(0.35, 1.0, 0.45))
			h.turn(Vector3.ZERO, [[0.78, -0.06], [0.84, 0.0], [0.78, 0.06]], 22, STEEL, true, Basis(Vector3.RIGHT, PI / 2.0))
	h.into(root, mat("hull"), false)
	l.into(root, mat("light"), false)
	j.into(root, mat("gem"), false)
	return root

static func gate(r: float) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = r - 0.28
	t.outer_radius = r + 0.1
	t.rings = 40
	t.ring_segments = 8
	var mi := MeshInstance3D.new()
	mi.mesh = t
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = m
	return mi

# ---------- a base, rocks ----------

## Buildings round a pad, behind it (z < 0). seed picks which.
static func base(r: RandomNumberGenerator, lamp: Color) -> Node3D:
	var root := Node3D.new()
	var h := Build.new()
	var d := Build.new()
	var l := Build.new()
	var white := Color("d5d9e2")
	match r.randi_range(0, 3):
		0:                                      # two domes and a tunnel
			h.ball(Vector3(0, 0, 0), Vector3(2.4, 2.1, 2.4), white, 30)
			h.ball(Vector3(4.4, 0, -0.6), Vector3(1.7, 1.5, 1.7), white.darkened(0.08), 26)
			h.rod(Vector3(0.5, 0.6, 0), Vector3(4.2, 0.6, -0.4), 0.62, white.darkened(0.2), 10)
			for i in 5:
				l.box(Vector3(sin(-0.9 + i * 0.45) * 2.3, 0.95, cos(-0.9 + i * 0.45) * 2.3), Vector3(0.36, 0.24, 0.1), lamp, Basis(Vector3.UP, -0.9 + i * 0.45))
			l.box(Vector3(4.4, 0.7, 1.05), Vector3(0.5, 0.24, 0.1), lamp)
		1:                                      # lying tanks and a mast
			for i in 2:
				var z := -i * 2.2
				h.rod(Vector3(-2.4, 1.1, z), Vector3(2.0, 1.1, z), 0.95, white.darkened(0.1 * i), 24)
				h.ball(Vector3(-2.4, 1.1, z), Vector3(0.5, 0.95, 0.95), Color("c9743a"), 22)
				h.ball(Vector3(2.0, 1.1, z), Vector3(0.5, 0.95, 0.95), Color("c9743a"), 22)
				for x in [-1.6, 1.2]:
					d.box(Vector3(x, 0.2, z), Vector3(0.3, 0.6, 1.5), GUN)
			d.rod(Vector3(3.6, 0, 0), Vector3(3.6, 6.2, 0), 0.09, STEEL)
			for k in 3:
				d.rod(Vector3(3.6, 4.6 - k, 0), Vector3(3.6 + cos(k * 2.1) * 1.6, 0, sin(k * 2.1) * 1.6), 0.025, STEEL)
			l.ball(Vector3(3.6, 6.3, 0), Vector3.ONE * 0.17, Color(1.0, 0.25, 0.2), 8)
			l.box(Vector3(-0.6, 1.3, 0.96), Vector3(1.6, 0.2, 0.05), lamp)
		2:                                      # solar wings
			for i in 3:
				var x := -3.4 + i * 3.4
				d.rod(Vector3(x, 0, 0), Vector3(x, 1.5, 0), 0.09, STEEL)
				var b := Basis(Vector3.RIGHT, 0.65)
				h.box(Vector3(x, 1.75, 0), Vector3(2.9, 0.07, 1.9), Color("20386e"), b)
				for k in 5:
					d.box(Vector3(x - 1.16 + k * 0.58, 1.75, 0) + b.y * 0.045, Vector3(0.035, 0.02, 1.9), STEEL, b)
				d.box(Vector3(x, 1.75, 0) + b.y * 0.045, Vector3(2.9, 0.02, 0.04), STEEL, b)
		_:                                      # a block of cabins with a big dish
			h.box(Vector3(0, 0.95, 0), Vector3(3.6, 1.9, 2.2), white)
			h.box(Vector3(0.9, 2.3, -0.1), Vector3(1.7, 0.9, 1.7), white.darkened(0.1))
			h.box(Vector3(0, 1.93, 0), Vector3(3.75, 0.12, 2.35), Color("c9743a"))
			for i in 4:
				l.box(Vector3(-1.35 + i * 0.75, 1.15, 1.11), Vector3(0.46, 0.34, 0.04), lamp)
			d.box(Vector3(1.4, 0.6, 1.12), Vector3(0.6, 1.2, 0.06), GUN)
			_dish(h, d, Vector3(-1.1, 1.9, 0), Vector3(-1.1, 3.0, 0), 1.15, Vector3(-0.5, 0.75, 0.6), Color("e8eaf0"))
	h.into(root, mat("hull"))
	d.into(root, mat("dark"))
	l.into(root, mat("light"), false)
	return root

static func rover_simple() -> Node3D:
	var root := Node3D.new()
	var h := Build.new()
	var d := Build.new()
	h.box(Vector3(0, 0.8, 0), Vector3(2.3, 0.5, 1.2), Color("d5d9e2"))
	h.box(Vector3(0.3, 1.25, 0), Vector3(1.0, 0.5, 1.0), Color("c9743a"))
	for x in [-0.85, 0.0, 0.85]:
		for z in [-0.72, 0.72]:
			d.turn(Vector3(x, 0.36, z), [[0.36, -0.14], [0.36, 0.14]], 12, BLACK, true, Basis(Vector3.RIGHT, PI / 2.0))
	h.into(root, mat("hull"))
	d.into(root, mat("dark"))
	return root

## What lies about on a world (`look.rocks`): boulders, ice shards, crystals, stumps of stone columns. About 1 wide.
static func stone(look: Dictionary, kind: int) -> ArrayMesh:
	var c := Color(look.c3)
	match look.rocks:
		"shard": return shard(kind + 3, Color(look.c3).lerp(Color.WHITE, 0.25), Color(look.c4).lerp(Color(look.c3), 0.5), 0.0)
		"crystal": return shard(kind + 3, Color("7af0ff") if kind == 0 else Color(look.gcol).lightened(0.15), Color("3a6ad0") if kind == 0 else Color("7a2ac0"), 0.35)
		"column": return columns(kind + 5, 5, 0.17, 0.5, c.darkened(0.25), Color(look.c4))
	return rock(kind * 7 + 2, 0.0, c.lerp(Color(look.c2), 0.5).lerp(Color(look.c4), 0.25))

## A boulder about 1 wide, standing on y = 0.
static func rock(sd: int, spiky := 0.0, col := Color.WHITE) -> ArrayMesh:
	var nz := FastNoiseLite.new()
	nz.seed = sd
	nz.frequency = 0.9
	var b := Build.new()
	var rows := 6
	var cols := 11
	var pt := func(i: int, k: int) -> Vector3:
		var a := TAU * (k % cols) / cols
		var e := -0.45 + (PI / 2.0 + 0.45) * i / rows
		var v := Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e))
		var s := 0.5 * (1.0 + 0.75 * nz.get_noise_3d(v.x * 1.3, v.y * 1.3 + sd, v.z * 1.3) + 0.22 * nz.get_noise_3d(v.x * 4.0, v.y * 4.0, v.z * 4.0))
		return v * s * Vector3(1.15, 0.85 + spiky * (1.0 + sin(e)) * 1.5, 1.0) * (1.0 - spiky * 0.45 * maxf(0.0, sin(e)))
	for i in rows:
		for k in cols:
			var p00: Vector3 = pt.call(i, k)
			var p10: Vector3 = pt.call(i, k + 1)
			var p01: Vector3 = pt.call(i + 1, k)
			var p11: Vector3 = pt.call(i + 1, k + 1)
			var c := col.darkened(0.10 * float((i * 3 + k * 5 + sd) % 4) / 3.0)
			b.tri(p00, p11, p01, c)
			b.tri(p00, p10, p11, c)
	return b.st.commit()

## A crystal / ice shard cluster about 1 tall. `own` = how much it shines by itself.
static func shard(sd: int, col := Color.WHITE, col2 := Color(0.72, 0.72, 0.72), own := 0.0, n := 5) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = sd
	var b := Build.new()
	for i in n:
		var k := 1.0 if i == 0 else r.randf_range(0.32, 0.75)
		var lean := Basis(Vector3(r.randf_range(-1, 1), 0, r.randf_range(-1, 1)).normalized(), 0.12 if i == 0 else r.randf_range(0.25, 0.7))
		var a := Color(col, 1.0 - own * 0.5)
		var c := Color(col2, 1.0 - own)
		var at := Vector3(r.randf_range(-0.2, 0.2) * signf(i), -0.1, r.randf_range(-0.2, 0.2) * signf(i))
		var tw := r.randf()
		b.turn(at, [[0.09 * k, -0.4], [0.12 * k, 0.0], [0.16 * k, 0.62 * k]], 6, a, false, lean, tw, c)      # (it stands deep: slopes)
		b.turn(at, [[0.16 * k, 0.62 * k], [0.0, 1.05 * k]], 6, a.lightened(0.12), false, lean, tw, a)
	return b.st.commit()

## Six-sided stone columns standing together, broken off at different heights.
static func columns(sd: int, n: int, thick: float, tall: float, col: Color, col2: Color, glow := 0.0) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = sd
	var b := Build.new()
	for y in range(-n, n + 1):
		for x in range(-n, n + 1):
			var at := Vector3((x + 0.5 * absf(y % 2)) * 1.74, 0, y * 1.5) * thick
			var d := at.length() / (thick * n * 0.9)
			if d > 1.0 or r.randf() < d * 0.35:
				continue
			var h := tall * (1.15 - d * d) * r.randf_range(0.7, 1.05)
			var c := col.darkened(r.randf_range(0.0, 0.3))
			b.turn(at, [[thick, -0.4], [thick * 0.97, h]], 6, c, false, Basis.IDENTITY, PI / 6.0, c.lerp(col2, 0.5))
			b.turn(at, [[thick * 0.97, h], [0.0, h + thick * 0.15]], 6, col.lightened(0.12), false, Basis.IDENTITY, PI / 6.0)
			if glow > 0.0 and r.randf() < 0.3:
				b.turn(at, [[thick * 1.04, -0.4], [thick * 1.03, h * 0.18]], 6, Color(0.1, 0.1, 0.1, 1.0 - glow), false, Basis.IDENTITY, PI / 6.0)
	return b.st.commit()

## A bent tube through points, thick in the middle or thin at the end.
static func _tube(b: Build, pts: Array, radii: Array, col: Color, n := 9, rough := 0.0, sd := 1) -> void:
	var nz := FastNoiseLite.new()
	nz.seed = sd
	nz.frequency = 0.35
	var ring := func(i: int, k: int) -> Vector3:
		var dir: Vector3 = ((pts[mini(pts.size() - 1, i + 1)] as Vector3) - pts[maxi(0, i - 1)]).normalized()
		var side := dir.cross(Vector3.BACK if absf(dir.z) < 0.9 else Vector3.RIGHT).normalized()
		var up := side.cross(dir)
		var a := TAU * (k % n) / n
		var v: Vector3 = side * cos(a) + up * sin(a)
		var p: Vector3 = pts[i]
		return p + v * float(radii[i]) * (1.0 + rough * nz.get_noise_3dv((p + v * float(radii[i])) * 2.0))
	for i in pts.size() - 1:
		for k in n:
			var p00: Vector3 = ring.call(i, k)
			var p10: Vector3 = ring.call(i, k + 1)
			var p01: Vector3 = ring.call(i + 1, k)
			var p11: Vector3 = ring.call(i + 1, k + 1)
			b.tri(p00, p11, p01, col)
			b.tri(p00, p10, p11, col)

## Each world's own big things (two kinds), 5 to 12 units tall. Corner alpha below 1 = it shines there.
static func landmark(world: int, kind: int) -> ArrayMesh:
	var b := Build.new()
	var r := RandomNumberGenerator.new()
	r.seed = 31 + world * 5 + kind
	match world * 2 + kind:
		0:                                      # an old probe from the first days
			b.box(Vector3(0, 1.7, 0), Vector3(1.5, 0.7, 1.2), Color("c9a24a"))
			for s in [-1.0, 1.0]:
				b.box(Vector3(s * 2.0, 2.2, 0), Vector3(1.9, 0.06, 1.2), Color("2a4480"), Basis(Vector3.BACK, s * 0.25))
				for z in [-0.6, 0.6]:
					b.rod(Vector3(s * 0.6, 1.4, z), Vector3(s * 1.4, 0.0, z * 1.8), 0.07, STEEL)
			b.rod(Vector3(0, 2.0, 0), Vector3(0, 3.4, 0), 0.06, STEEL)
			b.turn(Vector3(0, 3.3, 0), [[0.05, 0.0], [0.55, 0.12], [0.85, 0.4]], 14, Color("e8eaf0"), true, Basis(Vector3(0.7071068, 0, 0.7071068), 0.7))
		1:                                      # a flag, and the boulder it stands by
			b.rod(Vector3.ZERO, Vector3(0, 4.2, 0), 0.06, STEEL)
			for i in 6:
				var a := Vector3(i * 0.42, 4.1, sin(i * 1.1) * 0.12)
				var c := Vector3((i + 1) * 0.42, 4.1, sin((i + 1) * 1.1) * 0.12)
				b.quad(a, c, c + Vector3(0, -1.5, 0), a + Vector3(0, -1.5, 0), Color("ff7a2a") if i % 6 < 3 else Color("f2f4f8"))
		2:                                      # Mars: a stone arch
			var pts: Array = []
			var rad: Array = []
			for i in 15:
				var a := PI * i / 14.0
				pts.append(Vector3(-cos(a) * 4.6, sin(a) * 5.6 - 0.6, sin(a * 2.0) * 0.6))
				rad.append(1.9 - 0.95 * sin(a))
			_tube(b, pts, rad, Color("a9694a"), 11, 0.8, 4)
		3:                                      # Mars: a stack of balancing stones
			var y := 0.0
			for i in 5:
				var s: float = [1.7, 1.2, 1.5, 0.95, 1.5][i]
				b.ball(Vector3(r.randf_range(-0.3, 0.3), y + 0.62 * s, 0), Vector3(1.25, 0.72, 1.1) * s, Color(["9a5234", "c98058", "a85c3a", "d8986c", "b56a44"][i]), 11)
				y += 1.12 * s
		4, 5:                                   # ice needles, higher than a house
			return _scaled(shard(20 + kind * 3, Color("bfeaf8"), Color("4f9fd0"), 0.0, 7), 9.5 + kind * 3.0)
		6:                                      # lava: a fort of basalt columns
			return columns(4, 6, 0.62, 6.0, Color("46403f"), Color("211b1f"), 0.6)
		7:                                      # lava: a small cone with fire in its mouth
			b.turn(Vector3.ZERO, [[4.2, -0.5], [2.6, 1.9], [1.5, 4.2], [1.25, 4.5], [0.9, 4.0]], 15, Color("453a3a"), true)
			b.turn(Vector3.ZERO, [[1.0, 4.1], [0.0, 4.2]], 15, Color(0.2, 0.05, 0.0, 0.0))
			for a in [0.9, 1.75, 2.6]:
				_tube(b, [Vector3(cos(a) * 1.3, 4.45, sin(a) * 1.3), Vector3(cos(a + 0.1) * 2.0, 3.0, sin(a + 0.1) * 2.0), Vector3(cos(a) * 2.75, 1.75, sin(a) * 2.75), Vector3(cos(a + 0.15) * 4.0, -0.1, sin(a + 0.15) * 4.0)], [0.16, 0.2, 0.26, 0.42], Color(0.2, 0.05, 0.0, 0.1), 6)
		8:                                      # dunes: the ribs of something very big
			for i in 6:
				var k := 1.0 - absf(i - 2.3) * 0.16
				for s in [-1.0, 1.0]:
					var pts: Array = []
					var rad: Array = []
					for j in 9:
						var a := 2.5 * j / 8.0
						pts.append(Vector3(i * 1.7 - 4.2 + j * 0.05, sin(a * 0.72) * 5.4 * k - 0.4, s * (0.6 + cos(a * 0.9 - 0.35) * 2.5 * k)))
						rad.append(lerpf(0.34, 0.07, j / 8.0))
					_tube(b, pts, rad, Color("f0e6d0"), 7)
		9:                                      # dunes: a wind-worn pillar
			b.turn(Vector3.ZERO, [[2.3, -0.5], [1.5, 0.8], [0.95, 2.4], [0.8, 3.8], [1.25, 4.6], [2.1, 5.2], [2.0, 5.9], [1.2, 6.4], [0.0, 6.5]], 13, Color("c98d55"), true)
			for y in [2.9, 4.9]:
				b.turn(Vector3(0, y, 0), [[1.0 if y < 4.0 else 1.75, -0.25], [1.06 if y < 4.0 else 1.95, 0.0], [0.98 if y < 4.0 else 2.0, 0.2]], 13, Color("8f5530"), true)
		10:                                     # crystals as tall as towers
			return _scaled(shard(41, Color("7ff2ff"), Color("2a56c8"), 0.35, 7), 8.0)
		11:
			return _scaled(shard(52, Color("ff8cf0"), Color("6a24b8"), 0.35, 7), 9.5)
		12:                                     # toxic: giant mushrooms that shine underneath
			for q in [[Vector3.ZERO, 1.0, 0.15], [Vector3(2.6, 0, 0.6), 0.6, -0.2], [Vector3(-2.2, 0, 0.9), 0.45, 0.3]]:
				var at: Vector3 = q[0]
				var k: float = q[1]
				var top := at + Vector3(q[2] * 3.0 * k, 5.6 * k, 0)
				_tube(b, [at + Vector3(0, -0.4, 0), at.lerp(top, 0.35) + Vector3(-q[2], 0, 0), at.lerp(top, 0.75), top], [0.62 * k, 0.42 * k, 0.36 * k, 0.5 * k], Color("b9b08a"), 9)
				b.turn(top, [[2.5 * k, -0.35 * k], [2.45 * k, 0.1 * k], [1.95 * k, 0.8 * k], [1.0 * k, 1.35 * k], [0.0, 1.5 * k]], 16, Color("8a3a6a"), true)
				b.turn(top, [[0.45 * k, 0.05 * k], [2.45 * k, -0.33 * k]], 16, Color(0.3, 0.45, 0.1, 0.35), true)
				for i in 7:
					var a := i * 2.4
					var d := 0.8 + 0.22 * i
					b.ball(top + Vector3(cos(a) * d, 1.38 - 0.12 * d * d, sin(a) * d) * k, Vector3(0.24, 0.12, 0.24) * k, Color("e8d8b0"), 7)
		13:                                     # toxic: swollen pods
			for i in 6:
				var a := i * 1.05
				var d := 0.0 if i == 0 else 1.5
				var k := 1.6 if i == 0 else r.randf_range(0.6, 1.0)
				b.turn(Vector3(cos(a) * d, -0.2, sin(a) * d), [[0.35 * k, 0.0], [0.95 * k, 0.6 * k], [1.0 * k, 1.2 * k], [0.55 * k, 1.9 * k], [0.32 * k, 2.1 * k]], 11, Color("6a7a34"), true)
				b.turn(Vector3(cos(a) * d, -0.2, sin(a) * d), [[0.32 * k, 2.1 * k], [0.0, 2.0 * k]], 11, Color(0.4, 0.6, 0.1, 0.0))
		14:                                     # storm: black stone columns
			return columns(9, 6, 0.6, 9.0, Color("56606c"), Color("262c38"))
		_:                                      # storm: a lightning mast
			b.rod(Vector3.ZERO, Vector3(0, 11.0, 0), 0.13, Color("8a92a0"))
			for k in 4:
				b.box(Vector3(0, 2.0 + k * 2.2, 0), Vector3(1.5 - k * 0.25, 0.12, 0.12), Color("8a92a0"))
			for a in 3:
				b.rod(Vector3(0, 8.5, 0), Vector3(cos(a * 2.1) * 3.0, -0.3, sin(a * 2.1) * 3.0), 0.035, STEEL)
			b.ball(Vector3(0, 11.2, 0), Vector3.ONE * 0.3, Color(0.4, 0.7, 1.0, 0.0), 8)
	return b.st.commit()

static func _scaled(m: ArrayMesh, k: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.append_from(m, 0, Transform3D(Basis.from_scale(Vector3(k, k, k)), Vector3.ZERO))
	return st.commit()
