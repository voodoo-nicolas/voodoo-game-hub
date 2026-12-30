extends RefCounted

## The Hunt: everything that grows, built in code from flat cards that carry a grey picture of leaves (art/flora.webp, painted by
## tools/hunt_art.py). All plants share one material, so the wind, the light and the shade of a region treat them alike.
## A corner's colour = its tint (dark inside, light at the tips); alpha = how far the wind may move it.
## `full`: 1 near .. 0.55 on a weak chip; 0.15 = a tree far off: a painted picture of the whole tree on crossed cards.

const LEAVES := "res://games/sniper_hold/art/flora.webp"
static var _shaders: Dictionary = {}

const Look = preload("res://scripts/games/sniper_hold/sniper_hold_look.gd")
const SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform sampler2D leaves : filter_linear_mipmap, repeat_disable;
uniform sampler2D mask : filter_linear_mipmap, repeat_disable, hint_default_white;   // the shade of the region (sniper_hold_shade.gd)
uniform vec3 shade : source_color = vec3(0.60, 0.66, 0.76);       // what is left of the light in it
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform float snow = 0.0;
uniform float near = 1.4;        // metres: leaves closer than this to the eye are not drawn (further in the scope); trunks stay
uniform float wind = 1.0;        // 1 = a light breeze: how hard it blows shows in the trees
""" + Look.CLOUD + """
void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float h = fract(sin(dot(floor(at.xz * 2.0), vec2(12.9898, 78.233))) * 43758.5);
	float w = COLOR.a * wind;
	float gust = 0.6 + 0.4 * sin(TIME * 0.7 + at.x * 0.03 + at.z * 0.02);
	VERTEX.x += w * gust * 0.16 * sin(TIME * 1.9 + at.x * 0.35 + VERTEX.y * 0.8 + h * 5.0);
	VERTEX.z += w * gust * 0.12 * sin(TIME * 1.4 + at.z * 0.35 + VERTEX.x * 1.1 + h * 3.0);
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// the shade of others lies on its foot; its head stands in the sun unless a hill is in the way
	vec2 m = textureLod(mask, p.xz / 600.0 + 0.5, 1.0).rg;
	m *= m;
	float sun = mix(m.r, m.g, clamp((p.y - at.y) * 0.16, 0.0, 1.0)) * (1.0 - cloud(at.xz));
	// no two of the same colour: a little lighter, darker, warmer
	COLOR.rgb *= (0.84 + 0.32 * h) * mix(vec3(1.0), vec3(1.12, 1.0, 0.82), fract(h * 7.3)) * mix(shade, vec3(1.0), sun);
	// a gust runs over the grass as a band of light
	COLOR.rgb *= 1.0 + 0.13 * w * sin(p.x * 0.17 + p.z * 0.11 - TIME * 1.7 + 0.8 * sin(p.z * 0.05));
	// against the light leaves glow
	float through = pow(max(dot(normalize(p - CAMERA_POSITION_WORLD), sun_dir), 0.0), 3.0) * sun;
	COLOR.rgb *= 1.0 + vec3(0.75, 0.70, 0.25) * through * step(0.02, COLOR.a);
}
void fragment() {
	vec4 t = texture(leaves, UV, -0.6);
	// from far off the small pictures get thin: take more of them
	float px = max(fwidth(UV.x) * 2048.0, fwidth(UV.y) * 1024.0);
	if (t.a < 0.5 - 0.20 * clamp((px - 1.0) * 0.25, 0.0, 1.0)) discard;
	bool trunk = UV.x > 0.75 && UV.y < 0.5;
	// a picture of a whole tree is only good from some steps away
	float room = UV.y > 0.5 && UV.x > 0.5 ? near * 3.0 : near;
	if (!trunk && length(VERTEX) < room * (0.75 + 0.5 * fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584)))))) discard;
	vec3 c = COLOR.rgb * t.r * 1.60 * mix(vec3(1.0), vec3(1.30, 1.05, 0.62), trunk ? 0.0 : t.b);
	ALBEDO = mix(c, vec3(0.90, 0.94, 1.0) * (0.55 + 0.5 * t.r) * min(COLOR.g * 5.0 + 0.35, 1.0), trunk ? 0.0 : t.g * snow);
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ROUGHNESS = 1.0;
}
"""

const CELL_FIR := 0
const CELL_LEAF := 1
const CELL_FROND := 2
const CELL_BARK := 3
const CELL_BROAD := 4
const CELL_TUFT := 5
const CELL_FIRS := 6              # a whole fir
const CELL_CROWN := 7             # a whole crown of leaves

## `quick` = the light is worked out at the corners of a card, not at every dot: the same picture (a card faces one way),
## a good deal cheaper on a weak chip. Not with real shadows, those need every dot.
static func material(quick: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	if not _shaders.has(quick):
		_shaders[quick] = Shader.new()
		_shaders[quick].code = SHADER.replace("render_mode ", "render_mode vertex_lighting, ") if quick else SHADER
	m.shader = _shaders[quick]
	m.set_shader_parameter("leaves", load(LEAVES))
	return m

class Maker:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var rng := RandomNumberGenerator.new()

	func corner(p: Vector3, nrm: Vector3, col: Color, sway: float, cell: int, u: float, w: float) -> void:
		v.append(p)
		n.append(nrm)
		c.append(Color(col.srgb_to_linear(), sway))
		uv.append(Vector2((cell % 4 + clampf(u, 0.012, 0.988)) / 4.0, (cell / 4 + clampf(w, 0.012, 0.988)) / 2.0))

	## A card from `a` along `out` (its length) and `side` (half its width); dark at the foot, light at the tip.
	func card(a: Vector3, out: Vector3, side: Vector3, nrm: Vector3, c0: Color, c1: Color, sway0: float, sway1: float, cell: int) -> void:
		var i := v.size()
		corner(a - side, nrm, c0, sway0, cell, 0.0, 1.0)
		corner(a + side, nrm, c0, sway0, cell, 1.0, 1.0)
		corner(a + out + side, nrm, c1, sway1, cell, 1.0, 0.0)
		corner(a + out - side, nrm, c1, sway1, cell, 0.0, 0.0)
		idx.append_array([i, i + 1, i + 2, i, i + 2, i + 3])

	## A tuft of grass: the same card, cut to the fan of its blades (the chip pays for empty corners too).
	func fan(a: Vector3, out: Vector3, side: Vector3, nrm: Vector3, c0: Color, c1: Color, sway1: float) -> void:
		var i := v.size()
		for q in [[0.18, 1.0], [0.82, 1.0], [1.0, 0.36], [0.80, 0.06], [0.20, 0.06], [0.0, 0.36]]:
			var up: float = 1.0 - q[1]
			corner(a + out * up + side * (2.0 * q[0] - 1.0), nrm, c0.lerp(c1, up), sway1 * up, CELL_TUFT, q[0], q[1])
		idx.append_array([i, i + 1, i + 2, i, i + 2, i + 5, i + 5, i + 2, i + 3, i + 5, i + 3, i + 4])

	## A card bent in the middle: it goes out along `o1`, then on along `o2`.
	func bent(a: Vector3, o1: Vector3, o2: Vector3, side: Vector3, nrm: Vector3, c0: Color, c1: Color, sway0: float, sway1: float, cell: int) -> void:
		var i := v.size()
		var cm := c0.lerp(c1, 0.55)
		for q in [[a, c0, sway0, 1.0], [a + o1, cm, (sway0 + sway1) * 0.5, 0.5], [a + o1 + o2, c1, sway1, 0.0]]:
			corner(q[0] - side, nrm, q[1], q[2], cell, 0.0, q[3])
			corner(q[0] + side, nrm, q[1], q[2], cell, 1.0, q[3])
		idx.append_array([i, i + 1, i + 3, i, i + 3, i + 2, i + 2, i + 3, i + 5, i + 2, i + 5, i + 4])

	## Crossed cards with a picture of the whole thing, standing on `foot`, lit as if it were round.
	func whole(foot: Vector3, tall: float, half: float, count: int, c0: Color, c1: Color, sway: float, cell: int, turn: float = 0.0) -> void:
		for k in count:
			var an := turn + PI * k / count
			var s := Vector3(cos(an), 0, sin(an))
			var i := v.size()
			var up := Vector3(0, 1.25, 0)                # mostly from above: the two halves of a card must not part in light and dark
			corner(foot - s * half, (up - s).normalized(), c0, 0.0, cell, 0.0, 1.0)
			corner(foot + s * half, (up + s).normalized(), c0, 0.0, cell, 1.0, 1.0)
			corner(foot + s * half + Vector3(0, tall, 0), (up + s).normalized(), c1, sway, cell, 1.0, 0.0)
			corner(foot - s * half + Vector3(0, tall, 0), (up - s).normalized(), c1, sway, cell, 0.0, 0.0)
			idx.append_array([i, i + 1, i + 2, i, i + 2, i + 3])

	## A trunk or a branch: a tapering tube.
	func bark(a: Vector3, b: Vector3, r0: float, r1: float, col: Color, seg: int = 6, sway0: float = 0.0, sway1: float = 0.0) -> void:
		var d := (b - a).normalized()
		var x := d.cross(Vector3.RIGHT if absf(d.x) < 0.9 else Vector3.UP).normalized()
		var z := d.cross(x)
		var i := v.size()
		var tall := a.distance_to(b)
		for k in seg + 1:
			var an := TAU * k / seg
			var o := x * cos(an) + z * sin(an)
			var u := 0.86 * (1.0 - absf(2.0 * k / seg - 1.0))       # there and back: no seam, and never into the flower's corner
			corner(a + o * r0, o, col.darkened(0.12), sway0, CELL_BARK, u, 1.0)
			corner(b + o * r1, o, col, sway1, CELL_BARK, u, 1.0 - minf(tall * 0.2, 1.0))
		for k in seg:
			var q := i + k * 2
			idx.append_array([q, q + 2, q + 1, q + 1, q + 2, q + 3])

	## A board root: a thin wall that runs out from the trunk and sinks in a curve.
	func fin(way: Vector3, reach: float, high: float, thick: float, col: Color) -> void:
		var z := Vector3(-way.z, 0, way.x)
		for s in [-1.0, 1.0]:
			var i := v.size()
			var nrm: Vector3 = (z * s + Vector3.UP * 0.25).normalized()
			for k in 5:
				var u := k / 4.0
				var y := high * pow(1.0 - u, 2.2) - 0.55 * u * u
				corner(way * reach * u + z * s * thick * (1.0 - 0.6 * u) + Vector3(0, -0.6, 0), nrm, col.darkened(0.25), 0.0, CELL_BARK, 0.8 * u, 1.0)
				corner(way * reach * u + Vector3(0, y, 0), nrm, col.lightened(0.05), 0.0, CELL_BARK, 0.8 * u, 1.0 - clampf(y * 0.25, 0.0, 1.0))
			for k in 4:
				var q := i + k * 2
				idx.append_array([q, q + 1, q + 2, q + 1, q + 3, q + 2])

	func done() -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return m

static func _new(seed_: int) -> Maker:
	var m := Maker.new()
	m.rng.seed = seed_
	return m

## A fir, larch or spruce: boughs that hang and lift their tips, in tiers up the trunk.
static func fir(seed_: int, h: float, wide: float, leaf: Color, trunk: Color, full: float = 1.0) -> ArrayMesh:
	var m := _new(seed_)
	var r := m.rng
	if full < 0.4:
		m.whole(Vector3(0, -0.15, 0), h * 1.02, wide * 1.12, 2 if full < 0.2 else 3, leaf.darkened(0.12), leaf.lightened(0.08), 0.5, CELL_FIRS, r.randf() * PI)
		return m.done()
	m.bark(Vector3(0, -0.6, 0), Vector3(0, h * 0.9, 0), h * 0.022, h * 0.005, trunk, 6, 0.0, 0.2)
	m.whole(Vector3(0, h * 0.09, 0), h * 0.88, wide * 0.74, 2, leaf.darkened(0.55), leaf.darkened(0.22), 0.4, CELL_FIRS, r.randf() * PI)      # the dark inside
	var tiers := int(round(18 * (0.35 + 0.65 * full)))
	for t in tiers:
		var u := float(t) / (tiers - 1)
		var y := h * lerpf(0.115, 0.93, pow(u, 0.95))
		var rad := wide * (pow(1.0 - u, 0.82) * 1.02 + 0.07) * r.randf_range(0.88, 1.12)
		var cards := maxi(int(round(lerpf(8.0, 4.0, u) * (0.45 + 0.55 * full))), 4)
		var a0 := t * 2.39996
		for k in cards:
			var an := a0 + TAU * (k + r.randf_range(-0.2, 0.2)) / cards
			var o := Vector3(cos(an), 0, sin(an))
			var tilt := lerpf(-0.30, 0.75, u * u) + r.randf_range(-0.10, 0.10)
			var long_ := rad * r.randf_range(0.90, 1.14)
			var o1 := (o * cos(tilt - 0.16) + Vector3.UP * sin(tilt - 0.16)) * long_ * 0.5
			var o2 := (o * cos(tilt + 0.20) + Vector3.UP * sin(tilt + 0.20)) * long_ * 0.5
			var side := Vector3(-o.z, r.randf_range(-0.30, 0.30), o.x).normalized() * rad * (0.50 if full > 0.8 else 0.62)
			var tone := r.randf_range(-0.07, 0.09)
			var tip := leaf.lightened(0.10 + maxf(tone, 0.0)) if tone > 0.0 else leaf.darkened(-tone)
			m.bent(Vector3(0, y + h * r.randf_range(-0.016, 0.016), 0) + o * rad * 0.02, o1, o2, side, (o * 0.62 + Vector3.UP * 0.75).normalized(), leaf.darkened(0.58), tip, 0.10 * u, 0.35 + 0.5 * u, CELL_FIR)
	m.whole(Vector3(0, h * 0.80, 0), h * 0.22, h * 0.040, 2, leaf, leaf.lightened(0.12), 0.9, CELL_FIRS)
	return m.done()

## A round heap of leaves: a full picture in the middle, sprays round it.
static func _clump(m: Maker, at: Vector3, rad: float, cards: int, leaf: Color, sway: float, low: float = -0.35) -> void:
	var r := m.rng
	for k in 2:
		var an := r.randf() * PI + k * PI * 0.5
		var s := Vector3(cos(an), 0, sin(an)) * rad * 0.95
		m.card(at - Vector3(0, rad * 0.90, 0), Vector3(0, rad * 1.8, 0), s, (Vector3.UP + s.cross(Vector3.UP).normalized() * 0.4).normalized(), leaf.darkened(0.42), leaf.darkened(0.16), sway * 0.7, sway, CELL_CROWN)
	for k in cards:
		var y := lerpf(low, 1.0, (k + 0.5) / cards)
		var an := k * 2.39996 + r.randf_range(-0.3, 0.3)
		var q := sqrt(maxf(1.0 - y * y, 0.0))
		var o := Vector3(cos(an) * q, y, sin(an) * q)
		var big := rad * r.randf_range(0.60, 0.82)
		var up := o.cross(Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1))).normalized()
		var side := up.cross(o).normalized()
		var lit := 0.5 + 0.5 * o.y
		var col := leaf.darkened(0.40 * (1.0 - lit)).lightened(0.14 * lit * r.randf())
		var p := at + o * rad * 0.62
		m.card(p - up * big, up * big * 2.0, side * big, (o + Vector3.UP * 0.35).normalized(), col.darkened(0.08), col, sway, sway, CELL_LEAF)

static func tree(seed_: int, h: float, leaf: Color, trunk: Color, full: float = 1.0, slim: bool = false) -> ArrayMesh:
	var m := _new(seed_)
	var r := m.rng
	var top := Vector3(r.randf_range(-0.05, 0.05) * h, h * 0.62, r.randf_range(-0.05, 0.05) * h)
	if full < 0.4:
		m.bark(Vector3(0, -0.6, 0), top, h * (0.02 if slim else 0.032), h * 0.012, trunk, 4)
		m.whole(Vector3(top.x, h * 0.32, top.z), h * 0.74, h * (0.27 if slim else 0.40), 2 if full < 0.2 else 3, leaf.darkened(0.20), leaf.lightened(0.06), 0.5, CELL_CROWN, r.randf() * PI)
		return m.done()
	var mid := top * 0.5 + Vector3(r.randf_range(-0.02, 0.02), 0, r.randf_range(-0.02, 0.02)) * h
	m.bark(Vector3(0, -0.6, 0), mid, h * (0.021 if slim else 0.034), h * (0.016 if slim else 0.022), trunk, 7, 0.0, 0.05)
	m.bark(mid, top, h * (0.016 if slim else 0.022), h * 0.011, trunk, 6, 0.05, 0.15)
	var cards := int((16 if full > 0.7 else 12) * full)
	var spots: Array = [[Vector3(0, h * 0.80, 0), 0.23]]
	var arms := 5 if not slim else 4
	for k in arms:
		var an := k * TAU / arms + r.randf_range(-0.4, 0.4)
		var out := h * (0.21 if not slim else 0.12) * r.randf_range(0.8, 1.15)
		spots.append([Vector3(cos(an) * out, h * r.randf_range(0.50, 0.70), sin(an) * out), r.randf_range(0.15, 0.20) * (1.0 if not slim else 0.8)])
	for s in spots:
		m.bark(top * r.randf_range(0.60, 0.92), s[0], h * 0.010, h * 0.004, trunk, 4, 0.1, 0.3)
		_clump(m, s[0], float(s[1]) * h, maxi(int(cards * (1.2 if s[1] > 0.22 else 0.8)), 5), leaf.lightened(r.randf_range(-0.04, 0.06)) if r.randf() > 0.3 else leaf.darkened(0.08), 0.6)
	return m.done()

static func bush(seed_: int, h: float, leaf: Color, full: float = 1.0) -> ArrayMesh:
	var m := _new(seed_)
	for k in 3:
		var an := k * 2.1 + m.rng.randf()
		var out := h * (0.0 if k == 0 else 0.5)
		_clump(m, Vector3(cos(an) * out, h * (0.42 if k == 0 else 0.28), sin(an) * out), h * (0.58 if k == 0 else 0.42), int((10 if k == 0 else 6) * full), leaf.darkened(0.06 * k), 0.25, -0.1)
	return m.done()

## A long leaf that bends down: `segs` pieces.
static func _frond(m: Maker, at: Vector3, an: float, long_: float, rise: float, drop: float, wide: float, leaf: Color, segs: int, sway: float, cell: int = CELL_FROND) -> void:
	var o := Vector3(cos(an), 0, sin(an))
	var side := Vector3(-o.z, 0, o.x) * wide
	var i := m.v.size()
	for k in segs + 1:
		var u := float(k) / segs
		var p := at + o * long_ * u * (1.0 - 0.12 * u) + Vector3.UP * (rise * u - drop * u * u)
		var col := leaf.darkened(0.4 * (1.0 - u)).lightened(0.08 * u)
		var nrm := (Vector3.UP + o * 0.4 * u).normalized()
		m.corner(p - side, nrm, col, sway * u, cell, 0.0, 1.0 - u)
		m.corner(p + side, nrm, col, sway * u, cell, 1.0, 1.0 - u)
	for k in segs:
		var q := i + k * 2
		m.idx.append_array([q, q + 1, q + 3, q, q + 3, q + 2])

static func palm(seed_: int, h: float, leaf: Color, trunk: Color, full: float = 1.0) -> ArrayMesh:
	var m := _new(seed_)
	var r := m.rng
	var bend := Vector3(r.randf_range(0.08, 0.2) * h, 0, r.randf_range(-0.1, 0.1) * h)
	var prev := Vector3(0, -0.6, 0)
	var parts := 5 if full > 0.4 else 2
	for k in parts:
		var u := float(k + 1) / parts
		var p := Vector3(0, h * u, 0) + bend * u * u
		m.bark(prev, p, h * lerpf(0.028, 0.016, (k + 0.0) / parts), h * lerpf(0.028, 0.016, u), trunk, 6 if full > 0.4 else 4, 0.1 * u, 0.1 * u)
		prev = p
	var count := int(16 * (0.5 + 0.5 * full))
	for k in count:                     # the old ones hang, the young ones stand
		var old := fmod(k * 0.618, 1.0)
		_frond(m, prev, TAU * k * 0.382 + r.randf_range(-0.2, 0.2), h * r.randf_range(0.36, 0.46), h * lerpf(0.36, 0.0, old), h * lerpf(0.30, 0.46, old), h * 0.082, leaf.darkened(0.22 * old).lightened(r.randf_range(0.0, 0.08)), 4 if full > 0.4 else 3, 1.0)
	return m.done()

## A giant of the rain forest: a bare trunk on board roots, a flat crown far up, lianas hanging out of it.
static func giant(seed_: int, h: float, leaf: Color, trunk: Color, full: float = 1.0) -> ArrayMesh:
	var m := _new(seed_)
	var r := m.rng
	var top := Vector3(r.randf_range(-0.04, 0.04) * h, h * 0.74, r.randf_range(-0.04, 0.04) * h)
	m.bark(Vector3(0, -0.6, 0), top, h * 0.032, h * 0.018, trunk, 8 if full > 0.4 else 5, 0.0, 0.08)
	if full > 0.4:
		for k in 5:                 # board roots
			var an := k * TAU / 5.0 + r.randf_range(-0.3, 0.3)
			m.fin(Vector3(cos(an), 0, sin(an)), h * r.randf_range(0.10, 0.16), h * r.randf_range(0.12, 0.20), h * 0.010, trunk.darkened(0.08))
	var arms := 7 if full > 0.4 else 3
	var hang: Array = []
	for k in arms:
		var an := k * TAU / arms + r.randf_range(-0.3, 0.3)
		var out := h * (0.0 if k == 0 else r.randf_range(0.2, 0.3))
		var at := Vector3(cos(an) * out, h * (0.9 if k == 0 else r.randf_range(0.76, 0.86)), sin(an) * out)
		if full > 0.4 and k > 0:
			m.bark(top * r.randf_range(0.8, 0.98), at, h * 0.012, h * 0.005, trunk, 4, 0.08, 0.2)
		if full > 0.4:
			_clump(m, at, h * (0.2 if k == 0 else r.randf_range(0.15, 0.19)), maxi(int((12 if full > 0.7 else 9) * full), 4), leaf.lightened(r.randf_range(-0.05, 0.06)), 0.5, -0.25)
		else:
			m.whole(at - Vector3(0, h * 0.15, 0), h * 0.33, h * 0.23, 2, leaf.darkened(0.25), leaf.lightened(0.05), 0.5, CELL_CROWN, r.randf() * PI)
		hang.append(at)
	for k in (9 if full > 0.8 else (6 if full > 0.4 else 0)):     # lianas
		var from: Vector3 = hang[1 + k % (arms - 1)] + Vector3(r.randf_range(-1, 1), -0.08, r.randf_range(-1, 1)) * h * 0.08
		var an := r.randf() * TAU
		var side := Vector3(cos(an), 0, sin(an)) * h * 0.022
		var col := leaf.darkened(0.3)
		m.card(from, Vector3(r.randf_range(-0.03, 0.03) * h, -h * r.randf_range(0.25, 0.55), r.randf_range(-0.03, 0.03) * h), side, Vector3(-side.z, 0, side.x).normalized(), col, col.lightened(0.15), 0.1, 0.9, CELL_FROND)
	return m.done()

## A plant of the forest floor with leaves as long as a man's arm: they stand up and bend over.
static func broad(seed_: int, h: float, leaf: Color, full: float = 1.0) -> ArrayMesh:
	var m := _new(seed_)
	var r := m.rng
	var count := int(9 * (0.5 + 0.5 * full))
	for k in count:
		_frond(m, Vector3(0, -0.05, 0), TAU * k / count + r.randf_range(-0.3, 0.3), h * r.randf_range(0.5, 0.8), h * r.randf_range(1.0, 1.35), h * r.randf_range(0.35, 0.7), h * r.randf_range(0.18, 0.25), leaf.lightened(r.randf_range(-0.06, 0.1)), 4 if full > 0.8 else 3, 0.3, CELL_BROAD)
	return m.done()

static func fern(seed_: int, h: float, leaf: Color, full: float = 1.0) -> ArrayMesh:
	var m := _new(seed_)
	var r := m.rng
	var count := int(13 * (0.4 + 0.6 * full))
	for k in count:
		_frond(m, Vector3(0, -0.05, 0), TAU * k / count + r.randf_range(-0.25, 0.25), h * r.randf_range(0.8, 1.2), h * r.randf_range(1.0, 1.7), h * r.randf_range(0.9, 1.4), h * 0.20, leaf.lightened(r.randf_range(-0.05, 0.1)), 4 if full > 0.8 else 3, 0.35)
	return m.done()

## A patch of grass about a metre across: crossed cards full of blades. `foot` = the colour of the ground it grows out of,
## `bloom` = the colour of a few flowers in it.
static func grass(seed_: int, h: float, wide: float, cards: int, leaf: Color, foot: Color, bloom = null) -> ArrayMesh:
	var m := _new(seed_)
	var r := m.rng
	for k in cards:
		var an := k * 2.39996 + r.randf_range(-0.3, 0.3)
		var d := wide * 0.42 * sqrt((k + 0.3) / cards)
		var at := Vector3(cos(k * 2.39996), 0, sin(k * 2.39996)) * d - Vector3(0, h * 0.10, 0)
		var side := Vector3(cos(an), 0, sin(an)) * h * r.randf_range(0.62, 0.85)
		var lean := Vector3(r.randf_range(-0.22, 0.22), 1.0, r.randf_range(-0.22, 0.22)) * h * r.randf_range(0.85, 1.25)
		m.fan(at, lean, side, Vector3(lean.x * 0.3, 1, lean.z * 0.3).normalized(), foot, leaf.lightened(r.randf_range(0.0, 0.14)), 0.55)
	if bloom != null:
		for k in 5:
			var top := Vector3(r.randfn(0, 0.36) * wide, h * r.randf_range(0.7, 1.05), r.randfn(0, 0.36) * wide)
			var bc: Color = (bloom as Color).lightened(r.randf_range(0, 0.25))
			var up := Vector3(r.randf_range(-0.6, 0.6), 1.0, r.randf_range(-0.6, 0.6)).normalized()      # it looks up, a little to one side
			var sx := up.cross(Vector3(0, 0, 1)).normalized() * minf(h * 0.085, 0.045)
			var sy := up.cross(sx.normalized()) * sx.length()
			var j := m.v.size()
			for w in [[-1, -1, 0.0, 0.0], [1, -1, 1.0, 0.0], [1, 1, 1.0, 1.0], [-1, 1, 0.0, 1.0]]:
				m.corner(top + sx * w[0] + sy * w[1], Vector3.UP, bc, 0.5, CELL_BARK, 0.878 + 0.11 * w[2], 0.878 + 0.11 * w[3])
			m.idx.append_array([j, j + 1, j + 2, j, j + 2, j + 3])
	return m.done()

## A boulder: a ball cut by a dozen planes, with hard edges between them. `flat_` < 1 = a slab. Its colour runs from a to b.
static func rock(seed_: int, size: float, a: Color, b: Color, flat_: float = 0.8, fine: int = 2) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var planes: Array = []
	for k in 15:                    # spread evenly, each cut to its own depth
		var y := 1.0 - 2.0 * (k + 0.5) / 15.0
		var an := k * 2.39996 + r.randf_range(-0.35, 0.35)
		var q := sqrt(1.0 - y * y)
		planes.append([Vector3(cos(an) * q, y + r.randf_range(-0.2, 0.2), sin(an) * q).normalized(), r.randf_range(0.56, 0.84)])
	var g := (1.0 + sqrt(5.0)) / 2.0
	var v: Array[Vector3] = []
	for q in [[-1, g, 0], [1, g, 0], [-1, -g, 0], [1, -g, 0], [0, -1, g], [0, 1, g], [0, -1, -g], [0, 1, -g], [g, 0, -1], [g, 0, 1], [-g, 0, -1], [-g, 0, 1]]:
		v.append(Vector3(q[0], q[1], q[2]).normalized())
	var tri: Array = [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8, 3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1]
	for pass_i in fine:
		var memo := {}
		var out: Array = []
		for t in range(0, tri.size(), 3):
			var m: Array = []
			for e in 3:
				var i: int = tri[t + e]
				var j: int = tri[t + (e + 1) % 3]
				var key := mini(i, j) * 100000 + maxi(i, j)
				if not memo.has(key):
					memo[key] = v.size()
					v.append((v[i] + v[j]).normalized())
				m.append(memo[key])
			out.append_array([tri[t], m[0], m[2], tri[t + 1], m[1], m[0], tri[t + 2], m[2], m[1], m[0], m[1], m[2]])
		tri = out
	var wide := Vector3(r.randf_range(0.85, 1.25), flat_ * r.randf_range(0.85, 1.15), r.randf_range(0.8, 1.1)) * size * 0.62
	var pts := PackedVector3Array()
	for d in v:
		var far := 1.0
		for p in planes:
			var k: float = (p[0] as Vector3).dot(d)
			if k > 0.05:
				far = minf(far, float(p[1]) / k)
		far *= 1.0 + 0.045 * sin(d.x * 9.0 + seed_) * sin(d.y * 11.0) * sin(d.z * 8.0)
		pts.append(d * far * wide)
	# hard edges: every triangle its own corners; the light of a face runs a little into the next one
	var nn := PackedVector3Array()
	var vv := PackedVector3Array()
	var cc := PackedColorArray()
	for t in range(0, tri.size(), 3):
		var f := (pts[tri[t + 2]] - pts[tri[t]]).cross(pts[tri[t + 1]] - pts[tri[t]]).normalized()
		var mid: Vector3 = (v[tri[t]] + v[tri[t + 1]] + v[tri[t + 2]]).normalized()
		var turned := f.dot(mid) < 0.0        # its corners the other way round: a face that looks inwards gets no light
		if turned:
			f = -f
		for e in [0, 2, 1] if turned else [0, 1, 2]:
			var i: int = tri[t + e]
			vv.append(pts[i])
			nn.append((f * 0.86 + v[i] * 0.14).normalized())
			var u := clampf(0.5 + 0.42 * f.y + 0.2 * sin(v[i].x * 5.0 + v[i].z * 4.0 + seed_), 0.0, 1.0)
			cc.append(b.lerp(a, u).srgb_to_linear())
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vv
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_COLOR] = cc
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


## The umbrella tree of the savanna: a leaning trunk that forks, and flat trays of leaves on top.
static func acacia(seed_: int, h: float, leaf: Color, trunk: Color, full: float = 1.0) -> ArrayMesh:
	var m := _new(seed_)
	var r := m.rng
	var fork := Vector3(r.randf_range(-0.10, 0.10) * h, h * 0.42, r.randf_range(-0.10, 0.10) * h)
	m.bark(Vector3(0, -0.5, 0), fork, h * 0.036, h * 0.024, trunk, 7 if full > 0.4 else 4, 0.0, 0.05)
	var arms := 6 if full > 0.4 else 4
	for k in arms:
		var an := k * TAU / arms + r.randf_range(-0.35, 0.35)
		var out := h * r.randf_range(0.26, 0.46)
		var at := Vector3(cos(an) * out, h * r.randf_range(0.80, 0.96), sin(an) * out)
		m.bark(fork, at, h * 0.018, h * 0.006, trunk, 4 if full > 0.4 else 3, 0.05, 0.2)
		# seen from the side a tray is a low dome of leaves
		m.whole(at - Vector3(0, h * 0.055, 0), h * 0.15, h * 0.27, 2, leaf.darkened(0.30), leaf.lightened(0.04), 0.4, CELL_CROWN, an)
		var cards := maxi(int(9 * full), 3)
		for q in cards:
			var a2 := q * 2.39996
			var d := h * 0.19 * sqrt((q + 0.5) / cards)
			var o := Vector3(cos(a2), 0, sin(a2))
			var big := h * r.randf_range(0.12, 0.16) * (1.0 if full > 0.4 else 1.5)
			var side := Vector3(-o.z, 0, o.x) * big
			var tilt := (o + Vector3(0, r.randf_range(-0.22, 0.26), 0)).normalized()
			var col := leaf.lightened(r.randf_range(-0.05, 0.10))
			m.card(at + o * d - tilt * big, tilt * big * 2.0, side, (Vector3.UP + o * 0.3).normalized(), col.darkened(0.18), col, 0.35, 0.5, CELL_LEAF)
	return m.done()
