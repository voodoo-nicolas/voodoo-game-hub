extends RefCounted

## Road Rage: firs built the way Throttle builds its plants (2026-12-28, owner: "the game throttle did really well with the
## graphics for mountains ... make this one better"). Packs cannot share files, so this is a copy of the fir from
## scripts/games/throttle/throttle_plants.gd: flat cards that carry a grey picture of a fir branch (art/leaves.webp), dark
## inside and light at the tips, moved by the wind. A fix in one is made by hand in the other.
## A corner's colour = its tint; alpha = how far the wind may move it.

const Fx = preload("res://scripts/games/road_rage/road_rage_fx.gd")

const SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform sampler2D leaves : filter_linear_mipmap, repeat_disable;
uniform float dim = 0.0;
varying float cut;
void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float h = fract(sin(dot(floor(at.xz * 2.0), vec2(12.9898, 78.233))) * 43758.5);
	float w = COLOR.a;
	float gust = 0.6 + 0.4 * sin(TIME * 0.7 + at.x * 0.03 + at.z * 0.02);
	VERTEX.x += w * gust * 0.16 * sin(TIME * 1.9 + at.x * 0.35 + VERTEX.y * 0.8 + h * 5.0);
	VERTEX.z += w * gust * 0.12 * sin(TIME * 1.4 + at.z * 0.35 + VERTEX.x * 1.1 + h * 3.0);
	// no two of the same colour: a little lighter, darker, warmer
	COLOR.rgb *= (0.82 + 0.36 * h) * mix(vec3(1.0), vec3(1.12, 1.0, 0.82), fract(h * 7.3)) * (1.0 - dim);
}
void fragment() {
	vec4 t = texture(leaves, UV);
	// from far off the small pictures get thin: take more of them
	float px = max(fwidth(UV.x) * 1024.0, fwidth(UV.y) * 256.0);
	cut = 0.5 - 0.34 * clamp((px - 1.0) * 0.3, 0.0, 1.0);
	if (t.a < cut) discard;
	ALBEDO = COLOR.rgb * t.r;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ROUGHNESS = 1.0;
}
"""

const CELL_FIR := 0
const CELL_LEAF := 1
const CELL_FROND := 2
const CELL_BARK := 3

static func material(dim: float) -> ShaderMaterial:
	return Fx.keep("firmat|%.2f" % dim, func() -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = Fx._shader(SHADER)
		m.set_shader_parameter("leaves", Fx.art("leaves"))
		m.set_shader_parameter("dim", dim)
		return m)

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
		uv.append(Vector2((cell + clampf(u, 0.02, 0.98)) / 4.0, clampf(w, 0.02, 0.98)))

	## A card from `a` along `out` (its length) and `side` (half its width); dark at the foot, light at the tip.
	func card(a: Vector3, out: Vector3, side: Vector3, nrm: Vector3, c0: Color, c1: Color, sway0: float, sway1: float, cell: int) -> void:
		var i := v.size()
		corner(a - side, nrm, c0, sway0, cell, 0.0, 1.0)
		corner(a + side, nrm, c0, sway0, cell, 1.0, 1.0)
		corner(a + out + side, nrm, c1, sway1, cell, 1.0, 0.0)
		corner(a + out - side, nrm, c1, sway1, cell, 0.0, 0.0)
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
			corner(a + o * r0, o, col.darkened(0.12), sway0, CELL_BARK, float(k) / seg, 1.0)
			corner(b + o * r1, o, col, sway1, CELL_BARK, float(k) / seg, 1.0 - minf(tall * 0.2, 1.0))
		for k in seg:
			var q := i + k * 2
			idx.append_array([q, q + 2, q + 1, q + 1, q + 2, q + 3])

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

## A fir, larch or spruce of height 1 .. scaled by the caller. `full` = cards (1 near, 0.45 far off); snow = white on top.
static func fir(seed_: int, h: float, wide: float, leaf: Color, trunk: Color, full: float = 1.0, snow: float = 0.0) -> ArrayMesh:
	var m := _new(seed_)
	var r := m.rng
	m.bark(Vector3(0, -0.6, 0), Vector3(0, h * 0.9, 0), h * 0.024, h * 0.005, trunk, 5, 0.0, 0.2)
	var tiers := int(round(17 * (0.5 + 0.5 * full))) if full > 0.2 else 9        # 0.1 = a tree far off: a few wide cards
	for t in tiers:
		var u := float(t) / (tiers - 1)
		var y := h * lerpf(0.13, 0.93, pow(u, 0.92))
		var rad := wide * (pow(1.0 - u, 0.8) * 0.94 + 0.07) * r.randf_range(0.86, 1.12)
		var cards := maxi(int(round(lerpf(8.0, 4.0, u) * (0.5 + 0.5 * full))), 3) if full > 0.2 else 3
		var a0 := r.randf() * TAU
		for k in cards:
			var an := a0 + TAU * (k + r.randf_range(-0.22, 0.22)) / cards
			var o := Vector3(cos(an), 0, sin(an))
			var tilt := lerpf(-0.42, 0.55, u * u) + r.randf_range(-0.12, 0.12)
			var out := (o * cos(tilt) + Vector3.UP * sin(tilt)) * rad * r.randf_range(0.9, 1.15)
			var side := Vector3(-o.z, r.randf_range(-0.35, 0.35), o.x).normalized() * rad * (0.52 if full > 0.8 else (0.74 if full > 0.2 else 1.0))
			var tone := r.randf_range(-0.08, 0.08)
			var tip := leaf.lightened(0.10 + tone) if tone > -0.1 else leaf
			var foot := leaf.darkened(0.55)
			if snow > 0.0:
				tip = tip.lerp(Color("f4f9ff"), snow * r.randf_range(0.7, 1.0))
				foot = foot.lerp(Color("c4d4e6"), snow * 0.3)
			m.card(Vector3(0, y + h * r.randf_range(-0.018, 0.018), 0) + o * rad * 0.04, out, side, (o * 0.55 + Vector3.UP * 0.75).normalized(), foot, tip, 0.12 * u, 0.4 + 0.5 * u, CELL_FIR)
	for k in 2:                               # the tip
		var side := Vector3(1, 0, 0) if k == 0 else Vector3(0, 0, 1)
		m.card(Vector3(0, h * 0.86, 0), Vector3(0, h * 0.18, 0), side * h * 0.045, Vector3(0, 1, 0), leaf, leaf.lightened(0.15).lerp(Color.WHITE, snow), 0.5, 0.9, CELL_FIR)
	return m.done()

## Firs along the lap, three shapes, near the road and thinner further back. `snow` 0..1 = how white they stand.
static func firs(w, rng: RandomNumberGenerator, dim: float, leaf: Color, snow: float, i0: int = 0, i1: int = -1) -> bool:
	if w.quality == 0 or Fx.art("leaves") == null:
		return false                        # (the web build and old packs keep their solid trees)
	w.whole = true
	w.scatter_mat = material(dim)
	for k in 3:
		var tall := 8.5 + 2.5 * k
		var near: ArrayMesh = Fx.keep("fir|%d|%s|%.1f|n" % [k, leaf.to_html(), snow], func() -> ArrayMesh: return fir(40 + k, tall, tall * 0.27, leaf, Color("4a3426"), 0.62, snow))
		var far: ArrayMesh = Fx.keep("fir|%d|%s|%.1f|f" % [k, leaf.to_html(), snow], func() -> ArrayMesh: return fir(50 + k, tall * 1.15, tall * 0.3, leaf, Color("4a3426"), 0.3, snow))
		w._scatter(near, null, 7 + k, 0.8, 3.0, 26.0, 0.8, 1.35, "bank", rng, false, i0, i1)
		w._scatter(far, null, 5 + k, 0.7, 26.0, 70.0, 0.9, 1.6, "bank", rng, false, i0, i1)
	w.scatter_mat = null
	w.whole = false
	return true
