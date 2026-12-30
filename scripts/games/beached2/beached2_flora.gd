extends RefCounted

## Beached: everything that grows, and the wood the sea brings, made in code (owner 2026-12-30: "make the graphics
## better"). Replaces the kits' chunky palms, paper bushes, strip-leaved bamboo, orange barrel and pyramid pebbles:
##   - coconut palms: a curved trunk with ring scars, feathered fronds with real leaflets, coconuts, dead fronds;
##   - the undergrowth: ferns, broad leaves, hibiscus, grass, drawn in batches (one call per kind and part of the
##     island, where every bush used to be a call of its own);
##   - gather piles: fallen fronds, kelp, scallop shells, driftwood; staved barrels.
## The leaf / fern / flower builders come from Amazonia (ancient_assassins/aa_land.gd). No files, no licences.
## The owner's PC (Intel UHD 600) pays per lit pixel, not per triangle: shapes are cheap, texture reads are few.
## Corner colours: rgb = the colour, alpha = how far the wind moves that corner.

const PLANT_SHADER := """
shader_type spatial;
render_mode cull_disabled, world_vertex_coords, diffuse_lambert_wrap, specular_disabled#mode;
uniform float sway = 1.0;       // 0 on the six palms the game itself rocks (their glow is a second skin)
uniform float wind = 0.25;
varying vec3 vn;
varying float lum;
void vertex() {
	float free = COLOR.a * sway;
	float slow = sin(TIME * 0.9 + VERTEX.x * 0.35 + VERTEX.z * 0.3);
	float flutter = sin(TIME * 3.1 + VERTEX.x * 2.3 + VERTEX.z * 1.9);
	float k = free * (0.06 + wind * 0.30);
	VERTEX.x += (slow * 0.8 + wind * 0.5 + flutter * 0.22) * k;
	VERTEX.z += (slow * 0.45 - flutter * 0.18) * k;
	VERTEX.y += flutter * 0.25 * k;
	vn = NORMAL;
	// broad patches of lighter and darker green over the island
	lum = 0.90 + 0.14 * sin(VERTEX.x * 0.53 + 1.3) * sin(VERTEX.z * 0.61);
}
void fragment() {
	// the leaf's own side of the light, whichever side of it is seen: no black undersides
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vn), 0.0)).xyz);
	ALBEDO = COLOR.rgb * lum;
	ROUGHNESS = 1.0;
	BACKLIGHT = COLOR.rgb * vec3(0.55, 0.62, 0.18);
}
"""

## Trunks, staves, driftwood: UV.x runs across the grain, UV.y along it, in metres. `rings` = a palm's leaf scars.
const WOOD_SHADER := """
shader_type spatial;
render_mode specular_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float rings = 0.0;
void fragment() {
	float grain = texture(noise_tex, vec2(UV.x * 2.6, UV.y * 0.17)).r;
	float blot = texture(noise_tex, UV * 0.41 + 0.3).r;
	vec3 c = COLOR.rgb * (0.62 + 0.76 * grain);
	if (rings > 0.5) {
		float at = fract(UV.y * 3.1 + (blot - 0.5) * 0.35);
		c *= 0.74 + 0.36 * smoothstep(0.0, 0.32, at) - 0.30 * smoothstep(0.86, 1.0, at);
	}
	c = mix(c, c * vec3(1.16, 1.12, 1.04), smoothstep(0.45, 0.7, blot));      // bleached by the sun
	ALBEDO = c;
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
}
"""

## The kits' models (Kenney Survival / Pirate / Nature): their palette colours, with the toy orange turned into
## weathered wood and the yellow canvas into sailcloth, and a grain laid over it all.
const PROP_SHADER := """
shader_type spatial;
render_mode specular_disabled;
uniform sampler2D tex : source_color, filter_nearest;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 base : source_color = vec4(1.0);
uniform vec4 tint : source_color = vec4(1.0);
uniform float has_tex = 0.0;
uniform float weather = 1.0;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = VERTEX * length(MODEL_MATRIX[1].xyz);      // the model's own metres: a tool in her hand keeps its grain
	wn = NORMAL;
}
void fragment() {
	vec3 c = base.rgb;
	if (has_tex > 0.5) { c *= texture(tex, UV).rgb; }
	float light = dot(c, vec3(0.35, 0.5, 0.15));
	float red = clamp((c.r - c.b) / max(c.r, 0.02), 0.0, 1.0);
	float yellow = c.g / max(c.r, 0.02);
	float wood = weather > 1.5 ? 1.0 : smoothstep(0.35, 0.65, red) * (1.0 - smoothstep(0.52, 0.66, yellow)) * weather;
	float cloth = smoothstep(0.35, 0.65, red) * smoothstep(0.52, 0.66, yellow) * (1.0 - smoothstep(1.0, 1.15, yellow)) * weather * (1.0 - wood);
	c = mix(c, light * vec3(0.98, 0.66, 0.40) * 1.05 + vec3(0.012, 0.008, 0.004), wood);
	c = mix(c, light * vec3(1.18, 1.06, 0.82), cloth * 0.85);
	vec3 an = abs(wn);
	vec2 q = an.y > max(an.x, an.z) ? wp.xz * vec2(0.5, 4.5) : vec2(wp.x + wp.z, wp.y) * vec2(3.2, 0.55);
	float n = texture(noise_tex, q).r;
	float blot = texture(noise_tex, vec2(wp.x + wp.z, wp.y * 1.2 + wp.x * 0.3) * 0.33).r;
	c *= mix(0.86 + 0.28 * blot, (0.56 + 0.86 * n) * (0.80 + 0.40 * blot), max(wood, cloth * 0.4));
	ALBEDO = c * tint.rgb;
	ROUGHNESS = 0.9;
	SPECULAR = 0.25;
}
"""

const LEAF := Color("4c8f2c")

## Plain lists that become one mesh: far quicker than SurfaceTool, one draw call.
class Geo:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()

	func corner(p: Vector3, nm: Vector3, col: Color, t := Vector2.ZERO) -> void:
		v.append(p)
		n.append(nm)
		c.append(col)
		uv.append(t)

	func tri(a: Vector3, b: Vector3, d: Vector3, ca: Color, cb: Color, cd: Color, nm: Vector3) -> void:
		corner(a, nm, ca)
		corner(b, nm, cb)
		corner(d, nm, cd)

	## Solid things (wood) are drawn from outside only: every face must run clockwise seen from there.
	func face_out() -> void:
		for t in range(0, v.size(), 3):
			if (v[t + 1] - v[t]).cross(v[t + 2] - v[t]).dot(n[t] + n[t + 1] + n[t + 2]) > 0.0:
				var a := v[t + 1]; v[t + 1] = v[t + 2]; v[t + 2] = a
				var b := n[t + 1]; n[t + 1] = n[t + 2]; n[t + 2] = b
				var d := c[t + 1]; c[t + 1] = c[t + 2]; c[t + 2] = d
				var e := uv[t + 1]; uv[t + 1] = uv[t + 2]; uv[t + 2] = e

	func into(am: ArrayMesh, m: Material, solid := false) -> void:
		if v.is_empty():
			return
		if solid:
			face_out()
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_TEX_UV] = uv
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		am.surface_set_material(am.get_surface_count() - 1, m)

static var _web := RenderingServer.get_current_rendering_method() == "gl_compatibility"

## Corner colours go to the shader as they are: linear light, except on the web renderer.
static func lin(c: Color, a := 1.0) -> Color:
	var l := c if _web else c.srgb_to_linear()
	l.a = a
	return l

var noise: Texture2D
var _shaders := {}
var _mats := {}
var _meshes := {}

func _init(noise_tex: Texture2D) -> void:
	noise = noise_tex

func _mat(key: String, code: String, params := {}) -> ShaderMaterial:
	if not _mats.has(key):
		if not _shaders.has(code):
			var s := Shader.new()
			s.code = code
			_shaders[code] = s
		var m := ShaderMaterial.new()
		m.shader = _shaders[code]
		if "noise_tex" in code:
			m.set_shader_parameter("noise_tex", noise)
		for k in params:
			m.set_shader_parameter(k, params[k])
		_mats[key] = m
	return _mats[key]

func plant_mat(moves := true) -> ShaderMaterial:
	return _mat("plant" if moves else "still", PLANT_SHADER.replace("#mode", ""), {"sway": 1.0 if moves else 0.0})

## The same for the low plants: lit per corner instead of per pixel (they are small and many).
func bush_mat() -> ShaderMaterial:
	return _mat("bush", PLANT_SHADER.replace("#mode", ", vertex_lighting").replace("BACKLIGHT = COLOR.rgb * vec3(0.55, 0.62, 0.18);", ""), {"sway": 1.0})

func bark_mat() -> ShaderMaterial:
	return _mat("bark", WOOD_SHADER, {"rings": 1.0})

func wood_mat() -> ShaderMaterial:
	return _mat("wood", WOOD_SHADER)

## A piece by the name the parts list uses ("#barrel", "#kelp"...); null = not one of ours.
func piece(key: String) -> Node3D:
	match key:
		"#bamboo": return bamboo()
		"#frond": return fallen_frond(false)
		"#dry_frond": return fallen_frond(true)
		"#shelter": return shelter()
		"#bed": return bed()
		"#kelp": return kelp()
		"#shell": return shell()
		"#barrel": return barrel(false)
		"#barrel_open": return barrel(true)
	if key.begins_with("#driftwood"):
		return driftwood(int(key.trim_prefix("#driftwood")))
	return null

## The kit material `m` in this island's paint. `old` = its toy orange becomes weathered wood.
func prop_mat(m: BaseMaterial3D, old: bool) -> ShaderMaterial:
	return _mat("prop%d%s" % [m.get_instance_id(), old], PROP_SHADER, {"tex": m.albedo_texture, "base": m.albedo_color,
		"has_tex": 1.0 if m.albedo_texture else 0.0, "weather": 1.0 if old else 0.0})

func set_wind(w: float) -> void:
	plant_mat().set_shader_parameter("wind", w)
	bush_mat().set_shader_parameter("wind", w)

func _node(m: Mesh) -> Node3D:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = m
	n.add_child(mi)
	return n

# ================================================================ leaves

## One leaf, bent along its length and folded at the rib. `rise` / `droop` in radians.
func leaf(g: Geo, p: Vector3, way: float, ln: float, wd: float, rise: float, droop: float, a: Color, b: Color, segs := 4,
		blunt := 0.7, fold := 0.35, sway0 := 0.0) -> void:
	var out := Vector3(cos(way), 0, sin(way))
	var side := Vector3(-out.z, 0, out.x)
	var at := p
	var last := [p, p, p]
	var rib := a.lerp(Color(1, 1, 0.8), 0.10)
	var last_c := a
	for k in segs + 1:
		var t := float(k) / segs
		var th := rise - droop * t
		var fw := out * cos(th) + Vector3.UP * sin(th)
		if k > 0:
			at += fw * ln / segs
		var w := wd * pow(maxf(sin(PI * pow(t, blunt)), 0.0), 0.75)
		if k == 0:
			w = wd * 0.06
		var up := side.cross(fw).normalized() * -1.0
		var l := at - side * w + up * w * fold
		var r := at + side * w + up * w * fold
		var c := a.lerp(b, t)
		c.a = sway0 + (1.0 - sway0) * t * 0.5
		var mid := rib.lerp(b, t * 0.6)
		mid.a = c.a
		if k > 0:
			var nl := (up + side * fold * -1.0).normalized()
			var nr := (up + side * fold).normalized()
			var lm := rib.lerp(b, (t - 1.0 / segs) * 0.6)
			lm.a = last_c.a
			g.tri(last[1], last[0], l, lm, last_c, c, nr)
			g.tri(last[1], l, at, lm, c, mid, nr)
			g.tri(last[1], at, r, lm, mid, c, nl)
			g.tri(last[1], r, last[2], lm, c, last_c, nl)
		last = [l, at, r]
		last_c = c

## A palm frond: a bent rib with pairs of narrow leaflets that hang from it. `limp` 0 = fresh, 1 = hanging straight
## down. `sway0` = how much its root moves with the wind already.
func frond(g: Geo, p: Vector3, way: float, ln: float, rise: float, droop: float, a: Color, b: Color, pairs := 15,
		limp := 0.35, sway0 := 0.0, wide := 0.27, lite := false, rib := true) -> void:
	var out := Vector3(cos(way), 0, sin(way))
	var side := Vector3(-out.z, 0, out.x)
	var at := p
	var bone := a.lerp(lin(Color("b9b35a")), 0.45)
	var bare := 0.14      # the stalk before the first leaflets
	var step := ln / (pairs + 2)
	var w0 := ln * 0.011
	for k in pairs + 2:
		var t := float(k) / (pairs + 1)
		var th := rise - droop * pow(t, 1.15)
		var fw := out * cos(th) + Vector3.UP * sin(th)
		var up := (Vector3.UP * cos(th) - out * sin(th)).normalized()
		var nxt := at + fw * step
		var sw := sway0 + (1.0 - sway0) * t * t
		var bc := bone
		bc.a = sw
		var w := w0 * (1.0 - t * 0.8)
		if rib:      # small ferns do without
			g.tri(at - side * w, at + side * w, nxt + side * w * 0.9, bc, bc, bc, up)
			g.tri(at - side * w, nxt + side * w * 0.9, nxt - side * w * 0.9, bc, bc, bc, up)
		if t >= bare:
			var u := (t - bare) / (1.0 - bare)
			var reach := ln * wide * (0.30 + 0.70 * sin(PI * pow(clampf(u, 0.0, 1.0), 0.62))) * (1.0 - 0.45 * u * u)
			var c := a.lerp(b, u)
			c.a = sw
			var tip := b.lerp(lin(Color("a9b63e")), 0.30 * u)
			tip.a = minf(sw + 0.16, 1.0)
			for s: float in [-1.0, 1.0]:
				# forward along the rib, out to the side, and down by its own weight
				var dir := (side * s * (1.0 - 0.35 * u) + fw * (0.50 + 0.55 * u) + up * (0.20 * (1.0 - limp)) - Vector3.UP * (0.18 + limp)).normalized()
				var mid := at + dir * reach * 0.45 + Vector3.UP * reach * 0.07
				var end := at + dir * reach - Vector3.UP * reach * 0.16
				var half := fw * step * 0.56
				var nm := (up * 0.85 + side * s * 0.45 + Vector3.UP * 0.25).normalized()
				if lite:      # one triangle a leaflet
					g.tri(at - half, end, at + half, c, tip, c, nm)
					continue
				g.tri(at, mid - half, mid + half, c, c, c, nm)
				g.tri(mid - half, end, mid + half, c, tip, c, nm)
		at = nxt

func fern(g: Geo, size: float, rng: RandomNumberGenerator, a: Color, b: Color) -> void:
	var n := 9
	for k in n:
		var way := TAU * k / n + rng.randf_range(-0.25, 0.25)
		frond(g, Vector3.ZERO, way, size * rng.randf_range(0.8, 1.15), rng.randf_range(1.0, 1.4), rng.randf_range(1.1, 1.6), a, b, 7, 0.05, 0.0, 0.30, true, false)

## Big paddle leaves on short stalks (banana, elephant ear).
func broad(g: Geo, size: float, rng: RandomNumberGenerator, a: Color, b: Color, n := 7) -> void:
	for k in n:
		var way := TAU * k / n + rng.randf_range(-0.35, 0.35)
		leaf(g, Vector3.ZERO, way, size * rng.randf_range(0.8, 1.15), size * rng.randf_range(0.15, 0.21), rng.randf_range(0.7, 1.4),
			rng.randf_range(0.9, 1.7), a, b, 5, 0.8, 0.3)

## A low leafy bush with open flowers: five petals and a yellow heart.
func hibiscus(g: Geo, size: float, rng: RandomNumberGenerator, a: Color, b: Color, col: Color) -> void:
	for k in 12:
		var way := TAU * k * 0.382 + rng.randf_range(-0.3, 0.3)
		leaf(g, Vector3(cos(way), 0, sin(way)) * size * 0.08 + Vector3(0, rng.randf() * size * 0.42, 0), way, size * rng.randf_range(0.42, 0.66),
			size * 0.14, rng.randf_range(0.3, 1.2), 0.9, a, b, 2, 0.8, 0.25)
	for k in 5:
		var way := TAU * k / 5.0 + rng.randf_range(-0.4, 0.4)
		var p := Vector3(cos(way) * size * 0.34, size * rng.randf_range(0.40, 0.62), sin(way) * size * 0.34)
		var s := size * rng.randf_range(0.15, 0.20)
		for q in 5:
			var a0 := way + TAU * (q - 0.55) / 5.0
			var a1 := way + TAU * (q + 0.55) / 5.0
			var deep := col.lerp(Color(0.3, 0.0, 0.05), 0.6)
			g.tri(p, p + Vector3(cos(a0) * s * 0.75, s * 0.62, sin(a0) * s * 0.75), p + Vector3(cos(a1) * s * 0.75, s * 0.62, sin(a1) * s * 0.75), deep, col, col,
				(Vector3.UP + Vector3(cos(way), 0, sin(way)) * 0.4).normalized())

func tuft(g: Geo, size: float, rng: RandomNumberGenerator, a: Color, b: Color, blades := 7) -> void:
	for q in blades:
		var way := rng.randf() * TAU
		var out := Vector3(cos(way), 0, sin(way))
		var side := Vector3(-out.z, 0, out.x) * size * rng.randf_range(0.022, 0.036)
		var p := out * rng.randf() * size * 0.22
		var h := size * rng.randf_range(0.6, 1.15)
		var bend := rng.randf_range(0.15, 0.75) * h
		var mid := p + out * bend * 0.3 + Vector3(0, h * 0.6, 0)
		var end := p + out * bend + Vector3(0, h * 0.95, 0)
		var m := a.lerp(b, 0.6)
		a.a = 0.0
		m.a = 0.3
		b.a = 0.7
		var nm := (Vector3.UP + out * 0.35).normalized()
		g.tri(p - side, p + side, mid + side * 0.8, a, a, m, nm)
		g.tri(p - side, mid + side * 0.8, mid - side * 0.8, a, m, m, nm)
		g.tri(mid - side * 0.8, mid + side * 0.8, end, m, m, b, nm)

# ================================================================ palms

## A tube along `pts` (radius per point), colours from `ca` to `cb`; UV in metres.
func tube(g: Geo, pts: PackedVector3Array, rad: PackedFloat32Array, ca: Color, cb: Color, sides := 8) -> void:
	var run := 0.0
	for k in pts.size() - 1:
		var fw := (pts[k + 1] - pts[k]).normalized()
		var fw2 := (pts[mini(k + 2, pts.size() - 1)] - pts[k + 1]).normalized() if k + 2 < pts.size() else fw
		var ln := pts[k].distance_to(pts[k + 1])
		var ref := Vector3.RIGHT if absf(fw.y) > 0.7 else Vector3.UP
		var s0 := ref.cross(fw).normalized()
		var t0 := fw.cross(s0).normalized()
		var s1 := ref.cross(fw2).normalized()
		var t1 := fw2.cross(s1).normalized()
		var c0 := ca.lerp(cb, float(k) / (pts.size() - 1))
		var c1 := ca.lerp(cb, float(k + 1) / (pts.size() - 1))
		for q in sides:
			var a0 := TAU * q / sides
			var a1 := TAU * (q + 1) / sides
			var n00 := s0 * cos(a0) + t0 * sin(a0)
			var n01 := s0 * cos(a1) + t0 * sin(a1)
			var n10 := s1 * cos(a0) + t1 * sin(a0)
			var n11 := s1 * cos(a1) + t1 * sin(a1)
			var u0 := float(q) / sides
			var u1 := float(q + 1) / sides
			var p00 := pts[k] + n00 * rad[k]
			var p01 := pts[k] + n01 * rad[k]
			var p10 := pts[k + 1] + n10 * rad[k + 1]
			var p11 := pts[k + 1] + n11 * rad[k + 1]
			for e in [[p00, n00, c0, u0, 0.0], [p11, n11, c1, u1, ln], [p01, n01, c0, u1, 0.0],
					[p00, n00, c0, u0, 0.0], [p10, n10, c1, u0, ln], [p11, n11, c1, u1, ln]]:
				g.corner(e[0], e[1], e[2], Vector2(e[3], run + e[4]))
		run += ln

## A small ball (coconuts, buds): `up` flattens it.
func ball(g: Geo, at: Vector3, r: float, c: Color, sides := 7, rings := 4) -> void:
	for j in rings:
		for i in sides:
			var q := []
			for e in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var la := PI * float(e[1]) / rings
				var lo := TAU * float(e[0]) / sides
				q.append(Vector3(sin(la) * cos(lo), cos(la), sin(la) * sin(lo)))
			for e in [0, 1, 2, 0, 2, 3]:
				var dark := c.lerp(Color(0, 0, 0, c.a), 0.45 * clampf(0.5 - q[e].y * 0.5, 0.0, 1.0))
				g.corner(at + q[e] * r, q[e], dark, Vector2(q[e].x, q[e].y) * 0.2)

const PALM_KINDS := 5
const PALM_H := 7.5      # every kind is built this tall, then scaled
## Where the crown of palm kind `k`, `h` metres tall, sits over its foot.
func palm_heart(k: int, h: float) -> Vector3:
	var lean: float = [0.70, 1.25, 0.30, 0.95, 1.7][k % PALM_KINDS]
	return Vector3(lean, PALM_H - 0.55, 0.0) * h / PALM_H

## A coconut palm `h` metres tall, foot at the origin, leaning to +x. `moves` = the wind shader moves it (jungle);
## the six game palms are rocked by the world instead, so the glow laid over them stays on them.
func palm(k: int, h: float, moves: bool) -> Node3D:
	var n := _node(_palm_mesh(k % PALM_KINDS))
	var mi: MeshInstance3D = n.get_child(0)
	mi.scale = Vector3.ONE * h / PALM_H
	if not moves:
		mi.set_surface_override_material(1, plant_mat(false))
	return n

func _palm_mesh(k: int) -> ArrayMesh:
	var key := "palm%d" % k
	if _meshes.has(key):
		return _meshes[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 4100 + k * 31
	var h := PALM_H
	var heart := palm_heart(k, h)
	var pts := PackedVector3Array()
	var rad := PackedFloat32Array()
	var wob := rng.randf() * TAU
	for s in 13:
		var t := s / 12.0
		var y := heart.y * t - (0.25 if s == 0 else 0.0)
		pts.append(Vector3(heart.x * pow(t, 1.9) + 0.06 * sin(t * 5.0 + wob) * t * (1.0 - t) * 4.0, y, 0.10 * sin(t * 3.6 + wob * 2.0) * t * (1.0 - t) * 4.0))
		# a swollen foot, a slim waist, a little thicker again under the leaves
		rad.append(0.125 + 0.16 * exp(-t * h * 1.5) + 0.035 * (1.0 - t) + 0.04 * smoothstep(0.9, 1.0, t))
	var tr := Geo.new()
	tube(tr, pts, rad, lin(Color("8f7a62")), lin(Color("a89a80")), 8)
	var g := Geo.new()
	var size := rng.randf_range(2.95, 3.3)
	var n := 17
	for f in n:      # from the oldest (low, drooping) to the youngest (upright, short)
		var age := 1.0 - float(f) / (n - 1)
		var way := f * 2.39996 + rng.randf_range(-0.16, 0.16)
		var rise := lerpf(1.28, 0.02, pow(age, 0.85)) + rng.randf_range(-0.08, 0.08)
		var droop := lerpf(0.75, 1.35, age) + rng.randf_range(-0.12, 0.18)
		var tone := LEAF.lerp(Color("7fa336"), rng.randf_range(0.0, 0.35)).lerp(Color("2f7030"), age * 0.45)
		frond(g, heart + Vector3(cos(way), 0.1, sin(way)) * 0.10, way, size * lerpf(0.70, 1.0, minf(age * 2.2, 1.0)), rise, droop,
			lin(tone.darkened(0.42)), lin(tone.lightened(0.10)), 15, 0.30 + 0.25 * age, 0.0, 0.27, true)
	for f in 3:      # dead ones hang against the trunk
		var way := rng.randf() * TAU
		frond(g, heart + Vector3(cos(way) * 0.12, -0.12, sin(way) * 0.12), way, size * 0.62, -0.65, 0.75, lin(Color("6e5230")), lin(Color("a98550")), 9, 0.9, 0.0, 0.20, true)
	for f in 5:
		var way := TAU * f / 5.0 + rng.randf_range(-0.3, 0.3)
		ball(g, heart + Vector3(cos(way) * 0.24, -0.16 - 0.09 * (f % 2), sin(way) * 0.24), 0.135, lin(Color("7d8a35") if f % 3 == 0 else Color("7a5a34"), 0.0))
	var am := ArrayMesh.new()
	tr.into(am, bark_mat(), true)
	g.into(am, plant_mat())
	_meshes[key] = am
	return am

# ================================================================ undergrowth

## The bushes behind the beach as batches. `spots` = [kind, position, size, turn] with kind 0 fern, 1 broad leaf,
## 2 red / 3 pink / 4 yellow hibiscus, 5 grass, 6 beach grass (dry). Three slices, so what is off to the side is not drawn.
const KINDS := 7
func undergrowth(parent: Node3D, spots: Array) -> void:
	var lots := {}
	for s in spots:
		var slice := 0 if s[1].x < -9.0 else (1 if s[1].x < 9.0 else 2)
		var key := int(s[0]) * 3 + slice
		if not lots.has(key):
			lots[key] = []
		lots[key].append(s)
	var rng := RandomNumberGenerator.new()
	rng.seed = 612
	for key in lots:
		var kind: int = key / 3
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _plant(kind)
		mm.instance_count = lots[key].size()
		for i in lots[key].size():
			var s: Array = lots[key][i]
			var b := Basis(Vector3.UP, float(s[3])).scaled(Vector3.ONE * float(s[2]))
			mm.set_instance_transform(i, Transform3D(b, s[1]))
			var k := rng.randf_range(0.78, 1.16)
			mm.set_instance_color(i, Color(k * rng.randf_range(0.92, 1.12), k, k * rng.randf_range(0.85, 1.0), 1.0))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # low plants: their shade is painted into the ground
		parent.add_child(mi)
		_low.append(mm)

## The lightest picture draws 7 low plants in 10 (they were sown in random order, so none of the hill goes bare).
var _low: Array[MultiMesh] = []

func thin(on: bool) -> void:
	for mm in _low:
		mm.visible_instance_count = int(mm.instance_count * 0.7) if on else -1

func _plant(kind: int) -> ArrayMesh:
	var key := "plant%d" % kind
	if not _meshes.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = 70 + kind
		var g := Geo.new()
		var dark := lin(Color("1f4d1e"))
		match kind:
			0:
				fern(g, 1.0, rng, dark, lin(Color("74b83c")))
			1:
				broad(g, 1.0, rng, lin(Color("1c5228")), lin(Color("63b044")), 8)
			2, 3, 4:
				hibiscus(g, 1.0, rng, dark, lin(Color("3f8a30")), lin([Color("e0281c"), Color("f0609a"), Color("ffc52e")][kind - 2]))
			5:
				tuft(g, 1.0, rng, lin(Color("2d5c22")), lin(Color("98c44e")))
			_:
				tuft(g, 1.0, rng, lin(Color("7d7a3c")), lin(Color("c9bf74")), 6)
		var am := ArrayMesh.new()
		g.into(am, bush_mat())
		_meshes[key] = am
	return _meshes[key]

# ================================================================ things to pick up, things of wood

## Bamboo: canes with a pale ring at each joint and sprays of hanging leaves; 1 unit tall (the world's `_fit` scales it).
func bamboo() -> Node3D:
	if not _meshes.has("bamboo"):
		var rng := RandomNumberGenerator.new()
		rng.seed = 77
		var g := Geo.new()
		for k in 5:
			var h := rng.randf_range(0.74, 1.0)
			var ang := TAU * k / 5.0 + rng.randf_range(-0.4, 0.4)
			var foot := Vector3(cos(ang), 0.0, sin(ang)) * rng.randf_range(0.015, 0.075)
			var lean := Vector3(cos(ang), 0.0, sin(ang)) * rng.randf_range(0.03, 0.12)
			var joints := 11
			var tone := Color("8fa53c").lerp(Color("c2b458"), rng.randf() * 0.6)
			for j in joints:
				var t0 := float(j) / joints
				var t1 := float(j + 1) / joints
				var a := foot + lean * t0 * t0 + Vector3(0, h * t0, 0)
				var b := foot + lean * t1 * t1 + Vector3(0, h * t1, 0)
				var r := lerpf(0.0115, 0.005, t0)
				for q in 5:
					var a0 := TAU * q / 5.0
					var a1 := TAU * (q + 1) / 5.0
					var n0 := Vector3(cos(a0), 0, sin(a0))
					var n1 := Vector3(cos(a1), 0, sin(a1))
					var low := lin(tone.darkened(0.34), 0.06 * t0)
					var top := lin(tone.lightened(0.22), 0.06 * t1)
					for e in [[a + n0 * r, n0, low], [b + n1 * r, n1, top], [a + n1 * r, n1, low], [a + n0 * r, n0, low], [b + n0 * r, n0, top], [b + n1 * r, n1, top]]:
						g.corner(e[0], e[1], e[2])
				if t0 > 0.32:
					for l in 5:
						var way := rng.randf() * TAU
						leaf(g, b, way, rng.randf_range(0.055, 0.095), 0.0075, rng.randf_range(-0.2, 0.8), rng.randf_range(0.7, 1.5),
							lin(Color("3f7a26")), lin(Color("8dbb48")), 2, 0.6, 0.2, 0.08)
		var am := ArrayMesh.new()
		g.into(am, plant_mat())
		_meshes["bamboo"] = am
	return _node(_meshes["bamboo"])

## One fallen palm frond lying on the sand, about 1 unit long. `dry` = brown.
func fallen_frond(dry: bool) -> Node3D:
	var key := "fallen%s" % dry
	if not _meshes.has(key):
		var g := Geo.new()
		var a := lin(Color("7d5c34") if dry else Color("2f6a24"))
		var b := lin(Color("c9a766") if dry else Color("6fa83a"))
		frond(g, Vector3(-0.5, 0.03, 0.0), 0.0, 1.0, 0.22, 0.42, a, b, 13, -0.05, 0.0, 0.25)
		for i in g.c.size():
			g.c[i].a = 0.0
		var am := ArrayMesh.new()
		g.into(am, plant_mat(false))
		_meshes[key] = am
	return _node(_meshes[key])

## The frond bed: fronds pressed flat, side by side and crossed over; 2.1 long, BED_H thick where she lies.
const BED_H := 0.10
func bed() -> Node3D:
	if not _meshes.has("bed"):
		var g := Geo.new()
		for k in 7:
			var z := -0.54 + 0.18 * k
			var turn := 0.0 if k % 2 == 0 else PI
			var tone := Color("3f7d2b").lerp(Color("8f9a45"), 0.25 * (k % 3))
			frond(g, Vector3(-1.05 if k % 2 == 0 else 1.05, 0.03 + 0.012 * ((k * 3) % 7), z), turn + 0.05 * (k % 3 - 1), 2.1, 0.03, 0.05,
				lin(tone.darkened(0.35)), lin(tone.lightened(0.12)), 14, -0.17, 0.0, 0.20)
		for i in g.c.size():
			g.c[i].a = 0.0
		var am := ArrayMesh.new()
		g.into(am, plant_mat(false))
		_meshes["bed"] = am
	return _node(_meshes["bed"])

## The frond shelter: two crossed poles at each end, a ridge pole, and rows of fronds laid over both sides like tiles.
## Open towards the camera's side, 1.95 units tall.
func shelter() -> Node3D:
	if not _meshes.has("shelter"):
		var rng := RandomNumberGenerator.new()
		rng.seed = 21
		var w := Geo.new()
		var a := lin(Color("77593a"))
		var b := lin(Color("a58a63"))
		for z: float in [-1.05, 1.05]:
			for s: float in [-1.0, 1.0]:
				tube(w, PackedVector3Array([Vector3(s * 1.12, -0.1, z), Vector3(s * 0.55, 0.9, z), Vector3(-s * 0.10, 1.95, z)]), PackedFloat32Array([0.05, 0.045, 0.035]), a, b, 6)
		tube(w, PackedVector3Array([Vector3(0, 1.74, -1.3), Vector3(0.02, 1.77, 0), Vector3(0, 1.74, 1.3)]), PackedFloat32Array([0.045, 0.05, 0.045]), a, b, 6)
		for s: float in [-1.0, 1.0]:
			tube(w, PackedVector3Array([Vector3(s * 0.64, 0.80, -1.2), Vector3(s * 0.64, 0.80, 1.2)]), PackedFloat32Array([0.03, 0.03]), a, b, 5)
		var g := Geo.new()
		for s: float in [-1.0, 1.0]:
			# a dark mat of old leaves under the fresh rows, so no daylight comes through
			var under := lin(Color("4a3d20"), 0.0)
			var ridge := Vector3(0, 1.74, 0)
			var eave := Vector3(s * 1.0, 0.16, 0)
			var nm := Vector3(s * 0.85, 0.5, 0)
			for e in [[ridge, -1.12], [eave, -1.05], [eave, 1.05], [ridge, -1.12], [eave, 1.05], [ridge, 1.12]]:
				g.corner(e[0] + Vector3(0, 0, e[1]), nm, under)
			for row in 4:      # from the ground up: each row lies over the one below
				for k in 11:
					var z := -1.15 + 2.3 * (k + 0.5 * (row % 2)) / 10.5
					var top := Vector3(s * lerpf(0.56, 0.02, row / 3.0), lerpf(0.92, 1.84, row / 3.0) + 0.015 * row, z + rng.randf_range(-0.05, 0.05))
					var dry := rng.randf() < 0.55
					frond(g, top, (0.0 if s > 0.0 else PI) + rng.randf_range(-0.14, 0.14), rng.randf_range(1.05, 1.22), -0.92 + rng.randf_range(-0.05, 0.05), 0.16,
						lin(Color("7d6236") if dry else Color("3f6a2a")), lin(Color("c2a462") if dry else Color("86a045")), 11, 0.02, 0.0, 0.24)
		for i in g.c.size():
			g.c[i].a = 0.0
		var am := ArrayMesh.new()
		w.into(am, wood_mat(), true)
		g.into(am, plant_mat(false))
		_meshes["shelter"] = am
	return _node(_meshes["shelter"])

## A clump of kelp left by the tide.
func kelp() -> Node3D:
	if not _meshes.has("kelp"):
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var g := Geo.new()
		for k in 16:
			var way := rng.randf() * TAU
			leaf(g, Vector3(rng.randf_range(-0.15, 0.15), 0.02, rng.randf_range(-0.15, 0.15)), way, rng.randf_range(0.35, 0.6), 0.045, rng.randf_range(0.2, 1.0),
				rng.randf_range(0.9, 1.6), lin(Color("26351a")), lin(Color("6e7a2c") if k % 3 else Color("3d6b3a")), 5, 0.5, 0.35)
		for i in g.c.size():
			g.c[i].a = 0.0
		var am := ArrayMesh.new()
		g.into(am, plant_mat(false))
		_meshes["kelp"] = am
	return _node(_meshes["kelp"])

## A scallop shell: a ribbed fan, a little domed.
func shell() -> Node3D:
	if not _meshes.has("shell"):
		var g := Geo.new()
		var ribs := 11
		for k in ribs * 2:
			var a0 := lerpf(-1.25, 1.25, float(k) / (ribs * 2))
			var a1 := lerpf(-1.25, 1.25, float(k + 1) / (ribs * 2))
			for j in 4:
				var q := []
				for e in [[a0, j, k], [a1, j, k + 1], [a1, j + 1, k + 1], [a0, j + 1, k]]:
					var r := float(e[1]) / 4.0
					var rim := 1.0 - 0.10 * float(e[0]) * float(e[0]) + (0.03 if int(e[2]) % 2 else 0.0)
					var y := 0.30 * sin(PI * clampf(r * 0.86 + 0.06, 0.0, 1.0)) * (1.0 - 0.45 * pow(absf(float(e[0])) / 1.25, 2.0)) + (0.03 if int(e[2]) % 2 else 0.0) * r
					var c := Color("f6d9c6").lerp(Color("d9805f"), absf(sin(r * 7.0)) * 0.55 * r)
					if int(e[2]) % 2 == 0:
						c = c.darkened(0.22 * r)
					q.append([Vector3(sin(e[0]) * r * rim * 0.62, y + 0.01, cos(e[0]) * r * rim * 0.72 - 0.35), lin(c, 0.0)])
				var nm: Vector3 = (q[3][0] - q[0][0] + q[2][0] - q[1][0]).cross(q[1][0] - q[0][0] + q[2][0] - q[3][0])
				nm = nm.normalized() if nm.length() > 0.00001 else Vector3.UP
				if nm.y < 0.0:
					nm = -nm
				g.tri(q[0][0], q[1][0], q[2][0], q[0][1], q[1][1], q[2][1], nm)
				g.tri(q[0][0], q[2][0], q[3][0], q[0][1], q[2][1], q[3][1], nm)
		var am := ArrayMesh.new()
		g.into(am, plant_mat(false))
		_meshes["shell"] = am
	return _node(_meshes["shell"])

## Driftwood: grey, crooked, forked branches, about 1 unit long. `k` picks one of three.
func driftwood(k: int) -> Node3D:
	var key := "drift%d" % k
	if not _meshes.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = 300 + k
		var g := Geo.new()
		var a := lin(Color("8c755a"))
		var b := lin(Color("b8a58a"))
		var pts := PackedVector3Array()
		var rad := PackedFloat32Array()
		for s in 7:
			var t := s / 6.0
			pts.append(Vector3(t - 0.5, 0.05 + 0.05 * sin(t * 5.0 + k), 0.07 * sin(t * 4.0 + k * 2.0)))
			rad.append(lerpf(0.045, 0.012, t) * (0.9 + 0.3 * rng.randf()))
		tube(g, pts, rad, a, b, 6)
		for f in 2:
			var at := pts[2 + f * 2]
			var dir := Vector3(0.7, rng.randf_range(0.1, 0.5), 1.0 if f == 0 else -1.0).normalized() * rng.randf_range(0.2, 0.34)
			tube(g, PackedVector3Array([at, at + dir * 0.55 + Vector3(0, 0.02, 0), at + dir]), PackedFloat32Array([0.02, 0.014, 0.005]), a, b, 5)
		var am := ArrayMesh.new()
		g.into(am, wood_mat(), true)
		_meshes[key] = am
	return _node(_meshes[key])

## A staved barrel, 1 unit tall, with three hoops; `open` = no lid, rain water inside.
func barrel(open: bool) -> Node3D:
	var key := "barrel%s" % open
	if not _meshes.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = 9
		var g := Geo.new()
		var staves := 14
		var rows := 6
		var bulge := func(t: float) -> float: return 0.30 + 0.085 * sin(PI * t)
		for k in staves:
			var a0 := TAU * k / staves
			var a1 := TAU * (k + 0.93) / staves
			var am0 := (a0 + a1) / 2.0
			var tone := lin(Color("8a5f3a").lerp(Color("a98258"), rng.randf()).darkened(rng.randf() * 0.18))
			for j in rows:
				var t0 := float(j) / rows
				var t1 := float(j + 1) / rows
				var r0: float = bulge.call(t0)
				var r1: float = bulge.call(t1)
				var out := Vector3(cos(am0), 0, sin(am0))
				var n0 := (out + Vector3(0, (0.5 - t0) * -0.5, 0)).normalized()
				var dirs := [Vector3(cos(a0), 0, sin(a0)), Vector3(cos(a1), 0, sin(a1))]
				var c0 := tone.lerp(Color(0, 0, 0, 1), 0.35 * (1.0 - minf(t0 * 4.0, 1.0)))
				var c1 := tone.lerp(Color(0, 0, 0, 1), 0.35 * (1.0 - minf(t1 * 4.0, 1.0)))
				var p := [dirs[0] * r0 + Vector3(0, t0, 0), dirs[1] * r0 + Vector3(0, t0, 0), dirs[1] * r1 + Vector3(0, t1, 0), dirs[0] * r1 + Vector3(0, t1, 0)]
				var uv := [Vector2(k * 0.3, t0), Vector2(k * 0.3 + 0.14, t0), Vector2(k * 0.3 + 0.14, t1), Vector2(k * 0.3, t1)]
				for e in [0, 2, 1, 0, 3, 2]:
					g.corner(p[e], (n0 + dirs[1 if e in [1, 2] else 0] * 0.5).normalized(), c0 if e < 2 else c1, uv[e])
		var seam := lin(Color("33231a"))      # the dark between the staves
		for q in 14:
			for j in rows:
				var d0 := Vector3(cos(TAU * q / 14.0), 0, sin(TAU * q / 14.0))
				var d1 := Vector3(cos(TAU * (q + 1) / 14.0), 0, sin(TAU * (q + 1) / 14.0))
				var y0 := Vector3(0, float(j) / rows, 0)
				var y1 := Vector3(0, float(j + 1) / rows, 0)
				var i0: float = bulge.call(y0.y) - 0.012
				var i1: float = bulge.call(y1.y) - 0.012
				for e in [d0 * i0 + y0, d1 * i1 + y1, d1 * i0 + y0, d0 * i0 + y0, d0 * i1 + y1, d1 * i1 + y1]:
					g.corner(e, d0, seam)
		var iron := lin(Color("4b4540"))
		for t: float in [0.13, 0.5, 0.87]:
			var r: float = bulge.call(t) + 0.012
			for q in 18:
				var d0 := Vector3(cos(TAU * q / 18.0), 0, sin(TAU * q / 18.0))
				var d1 := Vector3(cos(TAU * (q + 1) / 18.0), 0, sin(TAU * (q + 1) / 18.0))
				var lo := Vector3(0, t - 0.03, 0)
				var hi := Vector3(0, t + 0.03, 0)
				for e in [[d0, lo], [d1, hi], [d1, lo], [d0, lo], [d0, hi], [d1, hi]]:
					g.corner(e[0] * r + e[1], e[0], iron, Vector2(q * 0.1, 0.0))
		var lid := 0.86 if open else 0.95
		for q in 18:
			var d0 := Vector3(cos(TAU * q / 18.0), 0, sin(TAU * q / 18.0)) * 0.31
			var d1 := Vector3(cos(TAU * (q + 1) / 18.0), 0, sin(TAU * (q + 1) / 18.0)) * 0.31
			var c := lin(Color("3f93a8") if open else Color("80583a"))
			for e in [Vector3.ZERO, d0, d1]:
				g.corner(e + Vector3(0, lid, 0), Vector3.UP, c, Vector2(e.x, e.z))
			if open:      # the inside of the staves above the water
				for e in [[d0, lid], [d1, lid], [d1, 1.0], [d0, lid], [d1, 1.0], [d0, 1.0]]:
					g.corner(e[0] * 0.97 + Vector3(0, e[1], 0), -e[0].normalized(), lin(Color("4a3322")), Vector2(q * 0.1, e[1]))
		var am := ArrayMesh.new()
		g.into(am, wood_mat(), true)
		_meshes[key] = am
	return _node(_meshes[key])
