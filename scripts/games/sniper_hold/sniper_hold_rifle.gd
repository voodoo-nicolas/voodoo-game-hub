extends RefCounted

## The Hunt: the six rifles, built in code (no real make). They point along -z, metres, the trigger near (0, 0, 0).
## The same mesh is in your hands and on the shop's shelf.

const SHADER := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
varying vec3 at;
varying vec3 out_n;
void vertex() { at = VERTEX; out_n = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz; }
float h(vec2 p) { return fract(sin(dot(p, vec2(12.98, 78.23))) * 43758.5); }
void fragment() {
	NORMAL = normalize(out_n);          // as given: the faces are not all wound the same way
	float kind = COLOR.a;              // 1 wood, 0.5 steel, 0.2 rubber, 0 glass
	vec3 c = COLOR.rgb * COLOR.rgb;
	float w = step(0.8, kind);
	float grain = sin(at.y * 420.0 + sin(at.z * 26.0) * 5.0 + sin(at.z * 9.0 + at.x * 60.0) * 4.0);
	ALBEDO = c * (1.0 + w * 0.20 * grain);
	METALLIC = step(0.4, kind) * (1.0 - w) * 0.45;
	ROUGHNESS = mix(mix(0.75, 0.36, step(0.4, kind)), 0.5, w);
	if (kind < 0.1) { ROUGHNESS = 0.08; METALLIC = 0.3; }
	SPECULAR = 0.5;
}
"""

class Maker:
	var st := SurfaceTool.new()

	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, n: Vector3 = Vector3.ZERO) -> void:
		if n == Vector3.ZERO:
			n = (c - a).cross(b - a).normalized()
		for p in [a, b, c, a, c, d]:
			st.set_color(col)
			st.set_normal(n)
			st.add_vertex(p)

	## A tube along z through rings [z, x, y, half width, half height]; `seg` corners, softly lit.
	func loft(rings: Array, col: Color, seg: int = 12) -> void:
		for k in rings.size() - 1:
			var a: Array = rings[k]
			var b: Array = rings[k + 1]
			for i in seg:
				var u0 := TAU * i / seg
				var u1 := TAU * (i + 1) / seg
				var q := []
				for e in [[a, u0], [a, u1], [b, u1], [b, u0]]:
					var r: Array = e[0]
					var n := Vector3(cos(e[1]) / maxf(r[3], 0.001), sin(e[1]) / maxf(r[4], 0.001), 0).normalized()
					q.append([Vector3(r[1] + cos(e[1]) * r[3], r[2] + sin(e[1]) * r[4], r[0]), n])
				for e in [0, 2, 1, 0, 3, 2]:
					st.set_color(col)
					st.set_normal(q[e][1])
					st.add_vertex(q[e][0])
		for k in [0, rings.size() - 1]:                    # lids
			var r: Array = rings[k]
			for i in seg:
				var u0 := TAU * i / seg
				var u1 := TAU * (i + 1) / seg
				for p in [Vector3(r[1], r[2], r[0]), Vector3(r[1] + cos(u0) * r[3], r[2] + sin(u0) * r[4], r[0]), Vector3(r[1] + cos(u1) * r[3], r[2] + sin(u1) * r[4], r[0])]:
					st.set_color(col)
					st.set_normal(Vector3(0, 0, 1 if k > 0 else -1))
					st.add_vertex(p)

	func box(p: Vector3, s: Vector3, col: Color) -> void:
		var a := p - s * 0.5
		var b := p + s * 0.5
		quad(Vector3(a.x, a.y, b.z), Vector3(a.x, b.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, a.y, b.z), col, Vector3(0, 0, 1))
		quad(Vector3(b.x, a.y, a.z), Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z), Vector3(a.x, a.y, a.z), col, Vector3(0, 0, -1))
		quad(Vector3(a.x, a.y, a.z), Vector3(a.x, b.y, a.z), Vector3(a.x, b.y, b.z), Vector3(a.x, a.y, b.z), col, Vector3(-1, 0, 0))
		quad(Vector3(b.x, a.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, b.y, a.z), Vector3(b.x, a.y, a.z), col, Vector3(1, 0, 0))
		quad(Vector3(a.x, b.y, b.z), Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), col, Vector3(0, 1, 0))
		quad(Vector3(a.x, a.y, a.z), Vector3(a.x, a.y, b.z), Vector3(b.x, a.y, b.z), Vector3(b.x, a.y, a.z), col, Vector3(0, -1, 0))

	func done() -> ArrayMesh:
		return st.commit()

static func material() -> ShaderMaterial:
	var s := Shader.new()
	s.code = SHADER
	var m := ShaderMaterial.new()
	m.shader = s
	return m

static func mesh(r: Dictionary) -> ArrayMesh:
	var m := Maker.new()
	var big := float(r.power) / 5.0
	var wood := Color(r.wood)
	wood.a = 1.0 if r.id in ["r22", "r243", "r416"] else 0.2
	var steel := Color(0.36, 0.36, 0.38, 0.5) if r.id != "r338" else Color(0.30, 0.29, 0.25, 0.5)
	var dark := Color(0.27, 0.26, 0.25, 0.2)
	var thick := lerpf(0.75, 1.25, big)
	var barrel := lerpf(0.50, 0.66, big) if r.id != "r338" else 0.74
	# stock: butt, wrist, fore-end
	m.loft([[0.40, 0, -0.075, 0.016, 0.052], [0.385, 0, -0.072, 0.021 * thick, 0.062], [0.27, 0, -0.050, 0.020 * thick, 0.046], [0.14, 0, -0.030, 0.017 * thick, 0.030], [0.09, 0, -0.034, 0.017 * thick, 0.032],
		[0.05, 0, -0.022, 0.021 * thick, 0.026], [-0.10, 0, -0.018, 0.023 * thick, 0.027], [-0.26, 0, -0.014, 0.021 * thick, 0.022], [-0.36, 0, -0.008, 0.015 * thick, 0.014]], wood, 14)
	m.loft([[0.412, 0, -0.075, 0.018, 0.058], [0.398, 0, -0.075, 0.020, 0.060]], dark, 12)
	# receiver, barrel, muzzle
	m.loft([[0.09, 0, 0.012, 0.017 * thick, 0.017], [-0.14, 0, 0.012, 0.019 * thick, 0.019], [-0.19, 0, 0.012, 0.015 * thick, 0.015]], steel, 12)
	m.loft([[-0.16, 0, 0.012, 0.0135 * thick, 0.0135 * thick], [-0.30, 0, 0.012, 0.0105 * thick, 0.0105 * thick], [-0.16 - barrel, 0, 0.012, 0.0080 * thick, 0.0080 * thick]], steel.darkened(0.12), 12)
	if r.id in ["r338", "r300", "r416"]:
		m.loft([[-0.16 - barrel, 0, 0.012, 0.0125 * thick, 0.0125 * thick], [-0.225 - barrel, 0, 0.012, 0.0125 * thick, 0.0125 * thick]], steel.darkened(0.3), 10)
	else:
		m.box(Vector3(0, 0.024, -0.14 - barrel), Vector3(0.003, 0.012, 0.012), dark)
	# bolt handle, trigger and its guard, magazine
	m.loft([[0.030, 0.030, 0.006, 0.004, 0.004], [0.040, 0.030, 0.006, 0.004, 0.004]], steel, 6)
	m.box(Vector3(0.026, 0.006, 0.035), Vector3(0.026, 0.006, 0.007), steel)
	m.loft([[0.045, 0.044, -0.004, 0.0085, 0.0085], [0.025, 0.044, -0.004, 0.0085, 0.0085]], steel.lightened(0.1), 8)
	m.box(Vector3(0, -0.056, 0.055), Vector3(0.004, 0.022, 0.004), steel)
	m.box(Vector3(0, -0.071, 0.040), Vector3(0.008, 0.003, 0.070), steel)
	m.box(Vector3(0, -0.058, 0.006), Vector3(0.008, 0.026, 0.003), steel)
	if r.id != "r416":
		m.box(Vector3(0, -0.058, -0.035), Vector3(0.022 * thick, 0.036, 0.062), dark)
	# scope: tube, bells, turrets, rings, glass
	var up := 0.062
	var bell := 0.017 + 0.010 * clampf((r.zoom - 4.0) / 10.0, 0.0, 1.0)
	var glass := Color(0.20, 0.23, 0.26, 0.0)
	m.loft([[0.13, 0, up, 0.0185, 0.0185], [0.075, 0, up, 0.0185, 0.0185], [0.055, 0, up, 0.0125, 0.0125], [-0.085, 0, up, 0.0125, 0.0125], [-0.115, 0, up, bell, bell], [-0.185, 0, up, bell, bell]], dark.lightened(0.05), 16)
	m.loft([[0.1315, 0, up, 0.0155, 0.0155], [0.1310, 0, up, 0.0155, 0.0155]], glass, 14)
	m.loft([[-0.1860, 0, up, bell * 0.86, bell * 0.86], [-0.1865, 0, up, bell * 0.86, bell * 0.86]], glass, 14)
	m.box(Vector3(0, up + 0.018, -0.012), Vector3(0.015, 0.016, 0.015), dark)
	m.box(Vector3(0.018, up, -0.012), Vector3(0.016, 0.015, 0.015), dark)
	for z in [0.035, -0.065]:
		m.box(Vector3(0, up - 0.022, z), Vector3(0.012, 0.030, 0.016), steel)
		m.loft([[z + 0.008, 0, up, 0.0145, 0.0145], [z - 0.008, 0, up, 0.0145, 0.0145]], steel, 12)
	if r.id == "r338":                            # its own two legs
		for s in [-1.0, 1.0]:
			m.loft([[-0.34, s * 0.022, -0.028, 0.006, 0.006], [-0.52, s * 0.030, -0.034, 0.005, 0.005]], dark, 6)
	return m.done()
