extends RefCounted

## Last Shift 3D: the geometry builder (from Turned 3D). Everything that stands still (walls, floors, furniture) is written
## into a few big meshes, cut into cells, with one material each (last_shift2_mats.gd), so a whole room is a
## handful of draw calls. Units: metres, y up.
##   use("brick_red", tint)      the surface the next pieces are made of (LAYERS, tools/last_shift2_textures.py)
##   quad / poly / box / wall / lathe / tube / sweep   the pieces; `xf` moves all of them
##   solid(...)                  a box the player and the camera bump into
##   finish(parent, mats)        makes the meshes, the bodies and the sun blockers
## Vertex data: UV metres / the surface's tile, UV2 = (layer, wet 0..1 + 2 if metal), COLOR = tint, a = shade.

const LAYERS := ["concrete", "vinyl", "carpet", "ceramic", "stone", "asphalt", "blockwall", "drywall", "walltile", "panels", "ceiling",
	"metal", "corrugated", "wood", "fabric", "plastic", "facade", "paving", "hedge", "cardboard", "grass", "bark"]
const METRES := {"concrete": 4.0, "vinyl": 2.4, "carpet": 2.4, "ceramic": 1.4, "stone": 2.4, "asphalt": 4.0, "blockwall": 2.0, "drywall": 3.0, "walltile": 1.5,
	"panels": 2.4, "ceiling": 2.4, "metal": 1.5, "corrugated": 1.5, "wood": 1.4, "fabric": 0.5, "plastic": 1.0, "facade": 4.0, "paving": 2.0, "hedge": 1.6,
	"cardboard": 0.8, "grass": 2.6, "bark": 1.6}
const GRAINED := ["wood", "bark"]
const METAL := ["metal", "corrugated"]

class Part extends RefCounted:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedFloat32Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()
	var u2 := PackedVector2Array()
	var i := PackedInt32Array()

var xf := Transform3D.IDENTITY
var cell := 12.0             # metres of a chunk; 0 = everything in one
var mat := "s"               # which material the pieces go to: s surface, e light, lamp ceiling light, led blinking, ao shade, glass, leaf, water
var wet := 0.0               # 1 = the rain reaches it
var blocks_sun := false      # the pieces are kept as sun blockers too
var solids: Array = []       # [Transform3D, Vector3 size]
var sun_faces := PackedVector3Array()
var tris := 0
var _last: Part
var _parts := {}             # "mat|x|z" -> Part
var _layer := 0
var _name := "drywall"
var _m := 1.0
var _tint := Color.WHITE
var _flag := 0.0

func use(surface: String, tint: Color = Color.WHITE, scale: float = 1.0) -> void:
	_name = surface
	_layer = maxi(0, LAYERS.find(surface))
	_m = float(METRES.get(surface, 1.0)) * scale
	_tint = tint
	_tint.a = 1.0
	_flag = wet + (2.0 if surface in METAL else 0.0)

func tint(c: Color) -> void:
	_tint = Color(c.r, c.g, c.b, 1.0)

func _part(at: Vector3) -> Part:
	var key := mat + "|0|0" if cell <= 0.0 else "%s|%d|%d" % [mat, floori(at.x / cell), floori(at.z / cell)]
	var p: Part = _parts.get(key)
	if p == null:
		p = Part.new()
		_parts[key] = p
	return p

# ---------------------------------------------------------------- flat pieces

## a bottom-left, b bottom-right, c top-right, d top-left, as seen from the front.
## uv: [] = tiled in metres; else four Vector2 (own picture coordinates).
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv: Array = [], shade_low: float = 1.0, shade_top: float = 1.0) -> void:
	a = xf * a
	b = xf * b
	c = xf * c
	d = xf * d
	var n := (b - a).cross(d - a)
	if n.length_squared() < 1e-10:
		n = (c - b).cross(d - b)
		if n.length_squared() < 1e-10:
			return
	n = n.normalized()
	var t := (b - a).normalized() if a.distance_squared_to(b) > 1e-9 else (c - d).normalized()
	var bt := n.cross(t)
	var p := _part((a + c) * 0.5)
	_last = p
	var k := p.v.size()
	p.v.append(a)
	p.v.append(b)
	p.v.append(c)
	p.v.append(d)
	var c0 := Color(_tint.r, _tint.g, _tint.b, shade_low)
	var c1 := Color(_tint.r, _tint.g, _tint.b, shade_top)
	p.c.append(c0)
	p.c.append(c0)
	p.c.append(c1)
	p.c.append(c1)
	var f2 := Vector2(_layer, _flag)
	for q in 4:
		p.n.append(n)
		p.t.append(t.x)
		p.t.append(t.y)
		p.t.append(t.z)
		p.t.append(1.0)
		p.u2.append(f2)
	if uv.is_empty():
		p.u.append(Vector2(a.dot(t), -a.dot(bt)) / _m)
		p.u.append(Vector2(b.dot(t), -b.dot(bt)) / _m)
		p.u.append(Vector2(c.dot(t), -c.dot(bt)) / _m)
		p.u.append(Vector2(d.dot(t), -d.dot(bt)) / _m)
	else:
		for q in 4:
			p.u.append(uv[q])
	p.i.append_array(PackedInt32Array([k, k + 3, k + 2, k, k + 2, k + 1]))
	tris += 2
	if blocks_sun:
		sun_faces.append_array(PackedVector3Array([a, d, c, a, c, b]))

## The shade (a) of the last quad's four corners, in its order a, b, c, d.
func shade_last(k: Array) -> void:
	var p := _last
	var n := p.c.size()
	for i in 4:
		var q := p.c[n - 4 + i]
		q.a = k[i]
		p.c[n - 4 + i] = q

## A flat many-sided piece, points in order as seen from the front (left to right at the bottom first).
func poly(pts: Array, along: Vector3 = Vector3.ZERO) -> void:
	var w: Array[Vector3] = []
	for q in pts:
		w.append(xf * (q as Vector3))
	var n := Vector3.ZERO
	for i in w.size():
		n += (w[i] - w[0]).cross(w[(i + 1) % w.size()] - w[0])
	if n.length_squared() < 1e-10:
		return
	n = n.normalized()
	var t := (xf.basis * along).normalized() if along != Vector3.ZERO else (w[1] - w[0]).normalized()
	t = (t - n * n.dot(t)).normalized()
	var bt := n.cross(t)
	var p := _part(w[0])
	var k := p.v.size()
	for q in w:
		p.v.append(q)
		p.n.append(n)
		p.t.append_array(PackedFloat32Array([t.x, t.y, t.z, 1.0]))
		p.c.append(_tint)
		p.u.append(Vector2(q.dot(t), -q.dot(bt)) / _m)
		p.u2.append(Vector2(_layer, _flag))
	for i in range(1, w.size() - 1):
		p.i.append_array(PackedInt32Array([k, k + i + 1, k + i]))
		tris += 1
		if blocks_sun:
			sun_faces.append_array(PackedVector3Array([w[0], w[i + 1], w[i]]))

## A picture lying or hanging: uv 0..1 over the whole piece.
func panel(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	quad(a, b, c, d, [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])

## A box with its middle at `at`. bevel > 0: soft lit edges (wood, stone); skip = faces left out ("-y", "+x"...).
func box(at: Vector3, size: Vector3, bevel: float = 0.0, basis: Basis = Basis.IDENTITY, skip: Array = [], shade_low: float = 1.0) -> void:
	var h := size * 0.5
	bevel = minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.8)
	if bevel <= 0.0:
		var c: Array[Vector3] = []
		for i in 8:
			c.append(at + basis * Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z))
		if not "+z" in skip:
			_face(c[4], c[5], c[7], c[6], shade_low)
		if not "-z" in skip:
			_face(c[1], c[0], c[2], c[3], shade_low)
		if not "+x" in skip:
			_face(c[5], c[1], c[3], c[7], shade_low)
		if not "-x" in skip:
			_face(c[0], c[4], c[6], c[2], shade_low)
		if not "+y" in skip:
			_face(c[6], c[7], c[3], c[2], 1.0)
		if not "-y" in skip:
			_face(c[0], c[1], c[5], c[4], shade_low)
		return
	_soft_box(at, h, bevel, basis, shade_low)

## One face of a box, its grain along the longer side.
func _face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, low: float) -> void:
	if _name in GRAINED and a.distance_squared_to(d) > a.distance_squared_to(b):
		quad(b, c, d, a, [], low, 1.0)
	else:
		quad(a, b, c, d, [], low, 1.0)

func _soft_box(at: Vector3, h: Vector3, r: float, basis: Basis, low: float) -> void:
	var bw := xf.basis * basis
	var o := xf * at
	var p := _part(o)
	var k := p.v.size()
	var lens := [h.x, h.y, h.z]
	# three vertices on every corner, each with the pure normal of its own face
	for i in 8:
		var s := Vector3(1.0 if i & 1 else -1.0, 1.0 if i & 2 else -1.0, 1.0 if i & 4 else -1.0)
		for ax in 3:
			var q := Vector3(s.x * (h.x - r), s.y * (h.y - r), s.z * (h.z - r))
			q[ax] = s[ax] * h[ax]
			var n := Vector3.ZERO
			n[ax] = s[ax]
			var a1 := (ax + 1) % 3
			var a2 := (ax + 2) % 3
			if (lens[a2] > lens[a1]) == (_name in GRAINED or ax != 1) and not (ax != 1 and not _name in GRAINED and a1 != 1):
				var sw := a1
				a1 = a2
				a2 = sw
			if not _name in GRAINED and a1 == 1:
				a1 = a2
				a2 = 1
			var t := Vector3.ZERO
			t[a1] = 1.0
			var bt := n.cross(t)
			p.v.append(o + bw * q)
			p.n.append((bw * n).normalized())
			var tw := (bw * t).normalized()
			p.t.append_array(PackedFloat32Array([tw.x, tw.y, tw.z, 1.0]))
			p.c.append(Color(_tint.r, _tint.g, _tint.b, low if s.y < 0.0 else 1.0))
			p.u.append(Vector2(q.dot(t) + o.x * 0.37 + o.z * 0.21, -q.dot(bt) + o.y * 0.13 + o.z * 0.17) / _m)
			p.u2.append(Vector2(_layer, _flag))
	for ax in 3:
		var a1 := 1 << ((ax + 1) % 3)
		var a2 := 1 << ((ax + 2) % 3)
		for s in 2:
			var b0 := (1 << ax) if s == 1 else 0
			var q := [b0, b0 | a1, b0 | a1 | a2, b0 | a2]
			if s == 0:
				q.reverse()
			_tri4(p, k + q[0] * 3 + ax, k + q[1] * 3 + ax, k + q[2] * 3 + ax, k + q[3] * 3 + ax)
	# the twelve soft edges and the eight corners
	for ax in 3:
		var u := (ax + 1) % 3
		var w := (ax + 2) % 3
		for su in 2:
			for sw in 2:
				var c0 := (su << u) | (sw << w)
				var c1 := c0 | (1 << ax)
				var q := [k + c0 * 3 + u, k + c1 * 3 + u, k + c1 * 3 + w, k + c0 * 3 + w]
				if su != sw:
					q.reverse()
				_tri4(p, q[3], q[2], q[1], q[0])
	for i in 8:
		var odd := ((i & 1) + ((i >> 1) & 1) + ((i >> 2) & 1)) % 2 == 1
		if odd:
			p.i.append_array(PackedInt32Array([k + i * 3, k + i * 3 + 2, k + i * 3 + 1]))
		else:
			p.i.append_array(PackedInt32Array([k + i * 3, k + i * 3 + 1, k + i * 3 + 2]))
		tris += 1

func _tri4(p: Part, a: int, b: int, c: int, d: int) -> void:
	p.i.append_array(PackedInt32Array([a, c, b, a, d, c]))
	tris += 2

## A wall from a to b (x, z), seen from its right-hand side going a -> b... i.e. the front is where a is left and b right.
## holes: [[from, to, bottom, top], ...] in metres along the wall and up from y0.
func wall(a: Vector2, b: Vector2, y0: float, y1: float, holes: Array = [], reveal: float = 0.0, foot: float = 0.75) -> void:
	var ln := a.distance_to(b)
	var us: Array[float] = [0.0, ln]
	var vs: Array[float] = [0.0, y1 - y0]
	if y1 - y0 > 1.4 and foot < 1.0:
		vs.append(0.9)                    # the shade near the ground ends here
	for h in holes:
		us.append(h[0])
		us.append(h[1])
		vs.append(h[2])
		vs.append(h[3])
	us.sort()
	vs.sort()
	var d := (b - a) / ln
	var at := func(u: float, v: float, back: float = 0.0) -> Vector3:
		return Vector3(a.x + d.x * u + d.y * back, y0 + v, a.y + d.y * u - d.x * back)
	for j in vs.size() - 1:
		if vs[j + 1] - vs[j] < 0.001:
			continue
		var run := -1.0
		for i in us.size():
			var open := i == us.size() - 1
			if not open:
				if us[i + 1] - us[i] < 0.001:
					continue
				var mu := (us[i] + us[i + 1]) * 0.5
				var mv := (vs[j] + vs[j + 1]) * 0.5
				for h in holes:
					if mu > h[0] and mu < h[1] and mv > h[2] and mv < h[3]:
						open = true
						break
			if not open and run < 0.0:
				run = us[i]
			elif open and run >= 0.0:
				var s0 := foot if vs[j] < 0.01 else 1.0
				quad(at.call(run, vs[j]), at.call(us[i], vs[j]), at.call(us[i], vs[j + 1]), at.call(run, vs[j + 1]), [], s0, 1.0)
				run = -1.0
	if reveal > 0.0:
		for h in holes:
			quad(at.call(h[0], h[2]), at.call(h[0], h[2], reveal), at.call(h[0], h[3], reveal), at.call(h[0], h[3]), [], 0.8, 0.8)
			quad(at.call(h[1], h[2], reveal), at.call(h[1], h[2]), at.call(h[1], h[3]), at.call(h[1], h[3], reveal), [], 0.8, 0.8)
			quad(at.call(h[0], h[3]), at.call(h[0], h[3], reveal), at.call(h[1], h[3], reveal), at.call(h[1], h[3]), [], 0.6, 0.6)
			if h[2] > 0.02:
				quad(at.call(h[0], h[2], reveal), at.call(h[0], h[2]), at.call(h[1], h[2]), at.call(h[1], h[2], reveal), [], 1.0, 1.0)

# ---------------------------------------------------------------- round and drawn-out pieces

## Turned on a lathe: prof = [Vector2(radius, height), ...] from the bottom up, round the y axis at `at`.
func lathe(at: Vector3, prof: Array, seg: int = 12, basis: Basis = Basis.IDENTITY, from: float = 0.0, to: float = TAU) -> void:
	var rows: Array = []
	var m := prof.size()
	var ln := 0.0
	var o := xf * at
	var bw := (xf.basis * basis)
	var p := _part(o)
	var k := p.v.size()
	var round_ := maxf(1.0, roundf(TAU * _lathe_r(prof) / _m)) / float(seg) if to - from >= TAU - 0.01 else (to - from) * _lathe_r(prof) / _m / float(seg)
	for j in m:
		var q: Vector2 = prof[j]
		if j > 0:
			ln += q.distance_to(prof[j - 1])
		var a: Vector2 = prof[maxi(0, j - 1)]
		var b: Vector2 = prof[mini(m - 1, j + 1)]
		var sl := (b - a).normalized()
		for i in seg + 1:
			var ang := from + (to - from) * float(i) / float(seg)
			var out := Vector3(sin(ang), 0.0, cos(ang))
			p.v.append(o + bw * (out * q.x + Vector3(0, q.y, 0)))
			p.n.append((bw * (out * sl.y - Vector3(0, sl.x, 0))).normalized())
			var t := (bw * Vector3(cos(ang), 0.0, -sin(ang))).normalized()
			p.t.append_array(PackedFloat32Array([t.x, t.y, t.z, 1.0]))
			p.c.append(_tint)
			p.u.append(Vector2(float(i) * round_, -ln / _m))
			p.u2.append(Vector2(_layer, _flag))
	for j in m - 1:
		for i in seg:
			var a0 := k + j * (seg + 1) + i
			var b0 := a0 + seg + 1
			p.i.append_array(PackedInt32Array([a0, b0, b0 + 1, a0, b0 + 1, a0 + 1]))
			tris += 2

func _lathe_r(prof: Array) -> float:
	var r := 0.0
	for q in prof:
		r = maxf(r, q.x)
	return maxf(r, 0.001)

## A round bar along a path; r0 -> r1 thick.
func tube(path: Array, r0: float, r1: float = -1.0, seg: int = 7) -> void:
	if r1 < 0.0:
		r1 = r0
	var n := path.size()
	var p := _part(xf * (path[0] as Vector3))
	var k := p.v.size()
	var ref := Vector3.UP
	var d0: Vector3 = (path[n - 1] - path[0]).normalized()
	if absf(d0.y) > 0.8:
		ref = Vector3.RIGHT
	var ln := 0.0
	for j in n:
		var d: Vector3 = (path[mini(n - 1, j + 1)] - path[maxi(0, j - 1)]).normalized()
		var side := d.cross(ref).normalized()
		var up := side.cross(d)
		var r := lerpf(r0, r1, float(j) / float(n - 1))
		if j > 0:
			ln += (path[j] - path[j - 1]).length()
		var dw := (xf.basis * d).normalized()
		for i in seg + 1:
			var a := TAU * float(i) / float(seg)
			var out := side * cos(a) + up * sin(a)
			p.v.append(xf * (path[j] + out * r))
			p.n.append((xf.basis * out).normalized())
			p.t.append_array(PackedFloat32Array([dw.x, dw.y, dw.z, 1.0]))
			p.c.append(_tint)
			p.u.append(Vector2(ln / _m, float(i) / float(seg) * maxf(1.0, roundf(TAU * r0 / _m))))
			p.u2.append(Vector2(_layer, _flag))
	for j in n - 1:
		for i in seg:
			var a0 := k + j * (seg + 1) + i
			var b0 := a0 + seg + 1
			p.i.append_array(PackedInt32Array([a0, a0 + 1, b0 + 1, a0, b0 + 1, b0]))
			tris += 2

## A moulding: the profile (Vector2(out, up), from the bottom up) drawn from a to b; `out` is the side it sticks out to.
func sweep(a: Vector3, b: Vector3, out: Vector3, prof: Array, ends: bool = true) -> void:
	for j in prof.size() - 1:
		var p0: Vector2 = prof[j]
		var p1: Vector2 = prof[j + 1]
		var q0 := out * p0.x + Vector3(0, p0.y, 0)
		var q1 := out * p1.x + Vector3(0, p1.y, 0)
		quad(a + q0, b + q0, b + q1, a + q1)
	if ends:
		var ea: Array = []
		var eb: Array = []
		for q in prof:
			ea.append(a + out * q.x + Vector3(0, q.y, 0))
			eb.append(b + out * q.x + Vector3(0, q.y, 0))
		eb.reverse()
		if ea.size() > 2:
			poly(ea, out)
			poly(eb, out)

# ---------------------------------------------------------------- shade and light

## Soft shade on the floor under a thing w x d standing at `at` (its middle).
func shade(at: Vector3, w: float, d: float, k: float = 0.75) -> void:
	var was := mat
	var wn := _name
	var wt := _tint
	mat = "ao"
	tint(Color(k, k, k))
	var g := 0.22
	var x := w * 0.5 + g
	var z := d * 0.5 + g
	# UV carries metres from the middle, UV2 the half size: the shader rounds the edge
	var y := at.y + 0.012
	quad(Vector3(at.x - x, y, at.z + z), Vector3(at.x + x, y, at.z + z), Vector3(at.x + x, y, at.z - z), Vector3(at.x - x, y, at.z - z),
		[Vector2(-x, z), Vector2(x, z), Vector2(x, -z), Vector2(-x, -z)])
	var p := _last
	var n := p.u2.size()
	for i in 4:
		p.u2[n - 1 - i] = Vector2(w * 0.5, d * 0.5)
	mat = was
	use(wn, wt)

## A lit thing: colour c, `power` times as bright (kinds "e", "lamp", "led", "beacon").
func lit(kind: String, c: Color) -> void:
	mat = kind
	tint(c)

func dull() -> void:
	mat = "s"

# ---------------------------------------------------------------- bodies and the end

## A box that stops people and the camera (its middle, its size).
func solid(at: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	solids.append([xf * Transform3D(Basis(Vector3.UP, yaw), at), size])

## Box that is seen and stops you.
func block(at: Vector3, size: Vector3, bevel: float = 0.0, yaw: float = 0.0) -> void:
	box(at, size, bevel, Basis(Vector3.UP, yaw))
	solid(at, size, yaw)

## Makes everything built so far part of `parent`. mats: material key -> Material.
func finish(parent: Node3D, mats: Dictionary, far: float = 0.0) -> void:
	for key in _parts:
		var p: Part = _parts[key]
		if p.i.is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = p.v
		arr[Mesh.ARRAY_NORMAL] = p.n
		arr[Mesh.ARRAY_TANGENT] = p.t
		arr[Mesh.ARRAY_COLOR] = p.c
		arr[Mesh.ARRAY_TEX_UV] = p.u
		arr[Mesh.ARRAY_TEX_UV2] = p.u2
		arr[Mesh.ARRAY_INDEX] = p.i
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.mesh = m
		var kind := str(key).get_slice("|", 0)
		mi.name = str(key).replace("|", "_").replace("-", "m")
		mi.material_override = mats.get(kind)
		mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		if kind in ["glass", "e", "lamp", "led", "ao", "beacon"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if far > 0.0:
			mi.visibility_range_end = far
		parent.add_child(mi)
	_parts = {}
	if not solids.is_empty():
		var body := StaticBody3D.new()
		body.name = "Solids"
		body.collision_layer = 1
		body.collision_mask = 0
		var shapes := {}
		for s in solids:
			var size: Vector3 = s[1]
			var key := size.snapped(Vector3.ONE * 0.01)
			if not shapes.has(key):
				var b := BoxShape3D.new()
				b.size = size
				shapes[key] = b
			var cs := CollisionShape3D.new()
			cs.shape = shapes[key]
			cs.transform = s[0]
			body.add_child(cs)
		parent.add_child(body)
		solids = []
	if not sun_faces.is_empty():
		var sb := StaticBody3D.new()
		sb.name = "SunBlockers"
		sb.collision_layer = 2
		sb.collision_mask = 0
		var sh := ConcavePolygonShape3D.new()
		sh.backface_collision = true
		sh.set_faces(sun_faces)
		var c := CollisionShape3D.new()
		c.shape = sh
		sb.add_child(c)
		parent.add_child(sb)
		sun_faces = PackedVector3Array()
