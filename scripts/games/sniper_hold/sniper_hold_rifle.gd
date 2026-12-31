extends RefCounted

## The Hunt: the six rifles, built in code (no real make). They point along -z, metres, the trigger near (0, 0, 0).
## The same mesh is in your hands and on the shop's shelf.

const SHADER := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform vec3 cloth_a : source_color = vec3(0.35, 0.36, 0.22);
uniform vec3 cloth_b : source_color = vec3(0.18, 0.20, 0.12);
uniform vec3 cloth_c : source_color = vec3(0.55, 0.48, 0.30);
varying vec3 at;
varying vec3 n0;
varying vec3 out_n;
void vertex() { at = VERTEX; n0 = NORMAL; out_n = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz; }
vec3 wrap(vec3 p) {
	vec3 w = abs(normalize(n0)) + 0.001;
	w = w * w * w;
	w /= w.x + w.y + w.z;
	return texture(detail, p.zy).rgb * w.x + texture(detail, p.xz).rgb * w.y + texture(detail, p.xy).rgb * w.z;
}
void fragment() {
	vec3 n = normalize(out_n);          // as given: the faces are not all wound the same way
	float kind = COLOR.a;              // 1 wood, 0.8 cloth, 0.65 leather, 0.5 steel, 0.2 rubber, 0 glass
	vec3 c = COLOR.rgb * COLOR.rgb;
	vec3 fine = wrap(at * 24.0);
	float bump = 0.0;
	METALLIC = 0.0;
	ROUGHNESS = 0.75;
	if (kind > 0.9) {                   // walnut: long grain, dark veins, oil; cut diamonds where the hands hold it
		vec3 g = texture(detail, vec2(at.z * 1.1, at.y * 7.0 + at.x * 3.0)).rgb;
		float vein = abs(fract(g.r * 5.0 + at.y * 22.0) - 0.5) * 2.0;
		c *= 0.62 + 0.55 * g.g + 0.30 * smoothstep(0.1, 0.9, vein);
		c = mix(c, c * vec3(0.45, 0.36, 0.30), smoothstep(0.60, 0.72, g.b) * 0.7);
		float on = smoothstep(0.002, 0.0, abs(at.z + 0.16) - 0.075) * smoothstep(-0.010, -0.014, at.y) + smoothstep(0.002, 0.0, abs(at.z - 0.115) - 0.035) * smoothstep(-0.020, -0.024, at.y);
		vec2 d = abs(fract(vec2(at.z + at.y * 1.3, at.z - at.y * 1.3) * 210.0) - 0.5);
		float cut = smoothstep(0.36, 0.48, max(d.x, d.y)) * on;
		c *= 1.0 - 0.55 * cut;
		ROUGHNESS = 0.42 + 0.3 * on;
	} else if (kind > 0.72) {           // printed cloth
		vec3 m = wrap(at * 2.6 + 0.3);
		c = mix(cloth_a, cloth_b, smoothstep(0.50, 0.54, m.g));
		c = mix(c, cloth_c, smoothstep(0.58, 0.62, m.r * 0.7 + m.b * 0.3));
		float fold = sin(at.z * 95.0 + m.r * 14.0 + at.y * 60.0);
		c *= (0.80 + 0.30 * fine.b) * (0.88 + 0.12 * fold);
		bump = fold * 0.0010;
		ROUGHNESS = 0.95;
	} else if (kind > 0.6) {            // leather: worn pale on the knuckles
		c *= 0.68 + 0.55 * fine.g;
		c = mix(c, c * 1.7, smoothstep(0.58, 0.75, wrap(at * 5.0).r) * 0.5);
		bump = fine.g * 0.0006;
		ROUGHNESS = 0.68;
	} else if (kind > 0.4) {            // blued steel, bright along its edges
		c *= 0.82 + 0.36 * fine.g;
		float edge = clamp(length(fwidth(normalize(n0))) * 1.2, 0.0, 1.0);
		c = mix(c, vec3(0.34, 0.35, 0.37), edge * 0.40);
		METALLIC = 0.40;
		ROUGHNESS = 0.30 + 0.16 * fine.r;
	} else if (kind > 0.1) {
		c *= 0.80 + 0.40 * fine.b;
		ROUGHNESS = 0.62;
	} else {
		c = mix(c, vec3(0.30, 0.14, 0.42), pow(1.0 - abs(dot(n, VIEW)), 1.5));     // the lens is coated
		ROUGHNESS = 0.06;
		METALLIC = 0.4;
	}
	if (bump != 0.0) {
		vec3 px = dFdx(VERTEX), py = dFdy(VERTEX);
		vec3 r1 = cross(py, n), r2 = cross(n, px);
		float det = dot(px, r1);
		n = normalize(abs(det) * n - sign(det) * (dFdx(bump) * r1 + dFdy(bump) * r2));
	}
	NORMAL = n;
	ALBEDO = c;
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

	## A round limb from a to b, closed at both ends like a sausage.
	func limb(a: Vector3, b: Vector3, r0: float, r1: float, col: Color, seg: int = 10) -> void:
		var d := (b - a).normalized()
		var x := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		var y := d.cross(x)
		var rows: Array = []                            # [middle, radius, how far the normal leans along d]
		for k in 4:
			var u := (k / 3.0) * PI * 0.5
			rows.append([a - d * r0 * cos(u), r0 * sin(u), -cos(u)])
		for k in 4:
			var u := (k / 3.0) * PI * 0.5
			rows.append([b + d * r1 * sin(u), r1 * cos(u), sin(u)])
		for k in rows.size() - 1:
			for i in seg:
				var q := []
				for e in [[k, i], [k, i + 1], [k + 1, i + 1], [k + 1, i]]:
					var an: float = TAU * e[1] / seg
					var o := x * cos(an) + y * sin(an)
					var w: Array = rows[e[0]]
					q.append([w[0] + o * w[1], (o * sqrt(maxf(1.0 - w[2] * w[2], 0.0)) + d * w[2]).normalized()])
				for e in [0, 1, 2, 0, 2, 3]:
					st.set_color(col)
					st.set_normal(q[e][1])
					st.add_vertex(q[e][0])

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

static var _shader: Shader

## `cloth` = the three colours of the hunter's sleeves.
static func material(cloth: Array = []) -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("detail", load("res://games/sniper_hold/art/grain.webp"))
	for k in cloth.size():
		m.set_shader_parameter(["cloth_a", "cloth_b", "cloth_c"][k], Color(cloth[k]))
	return m

## Where the barrel ends.
static func tip(r: Dictionary) -> Vector3:
	var barrel := lerpf(0.50, 0.66, float(r.power) / 5.0) if r.id != "r338" else 0.74
	return Vector3(0, 0.012, (-0.225 if r.id in ["r338", "r300", "r416"] else -0.16) - barrel)

## `held` = with the hands that hold it.
static func mesh(r: Dictionary, held: bool = false) -> ArrayMesh:
	var m := Maker.new()
	var big := float(r.power) / 5.0
	var wood := Color(r.wood)
	wood.a = 1.0 if r.id in ["r22", "r243", "r416"] else 0.2
	var steel := Color(0.25, 0.27, 0.31, 0.5) if r.id != "r338" else Color(0.30, 0.29, 0.25, 0.5)
	var dark := Color(0.17, 0.18, 0.20, 0.2)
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
	if held:
		_hands(m, thick)
	return m.done()

## The left hand lies under the fore-end, the right one round the wrist of the stock; leather gloves, cloth sleeves.
static func _hands(m: Maker, thick: float) -> void:
	var glove := Color("6a5442", 0.65)
	var cloth := Color(0.6, 0.6, 0.6, 0.8)
	var w := 0.023 * thick
	# left: the palm under the wood, four fingers up its right side, the thumb up its left
	m.limb(Vector3(-0.012, -0.066, -0.185), Vector3(-0.006, -0.064, -0.255), 0.024, 0.022, glove, 12)
	for k in 4:
		var z := -0.193 - k * 0.0215
		m.limb(Vector3(0.000, -0.064, z), Vector3(w + 0.006, -0.046, z - 0.004), 0.0105, 0.0100, glove, 9)
		m.limb(Vector3(w + 0.006, -0.046, z - 0.004), Vector3(w + 0.002, -0.020, z - 0.007), 0.0098, 0.0085, glove.lightened(0.06), 9)
	m.limb(Vector3(-0.022, -0.060, -0.185), Vector3(-w - 0.008, -0.030, -0.208), 0.0125, 0.0110, glove, 9)
	m.limb(Vector3(-w - 0.008, -0.030, -0.208), Vector3(-w - 0.003, -0.012, -0.238), 0.0105, 0.0090, glove.lightened(0.06), 9)
	m.limb(Vector3(-0.016, -0.070, -0.185), Vector3(-0.036, -0.092, -0.135), 0.024, 0.026, glove.darkened(0.12), 12)
	m.limb(Vector3(-0.038, -0.094, -0.132), Vector3(-0.120, -0.230, 0.060), 0.035, 0.052, cloth, 14)
	# right: over the wrist, a finger along the trigger guard
	m.limb(Vector3(0.022, -0.052, 0.085), Vector3(0.018, -0.060, 0.125), 0.024, 0.026, glove, 12)
	for k in 3:
		m.limb(Vector3(0.026, -0.052 - k * 0.012, 0.082 + k * 0.010), Vector3(-0.018, -0.056 - k * 0.012, 0.072 + k * 0.010), 0.0105, 0.0095, glove.lightened(0.05), 9)
	m.limb(Vector3(0.030, -0.044, 0.085), Vector3(0.018, -0.046, 0.030), 0.0100, 0.0085, glove.lightened(0.06), 9)
	m.limb(Vector3(0.012, -0.012, 0.115), Vector3(-0.016, -0.010, 0.085), 0.0115, 0.0095, glove, 9)
	m.limb(Vector3(0.026, -0.066, 0.130), Vector3(0.120, -0.190, 0.330), 0.034, 0.052, cloth, 14)
