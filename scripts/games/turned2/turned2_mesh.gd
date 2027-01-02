extends RefCounted

## Turned (3D): the geometry builder. Everything still in Vellmoor (walls, streets, furniture) is written
## into a few big meshes, cut into cells, with one material each (turned2_mats.gd), so a whole street is a
## handful of draw calls. Units: metres, y up.
##   use("brick_red", tint)      the surface the next pieces are made of (LAYERS, tools/turned2_textures.py)
##   quad / poly / box / wall / lathe / tube / sweep / prop   the pieces; `xf` moves all of them
##   solid(...)                  a box the player and the camera bump into
##   finish(parent, mats)        makes the meshes, the bodies and the sun blockers
## Vertex data: UV metres / the surface's tile, UV2 = (layer, wet 0..1 + 2 if metal), COLOR = tint, a = shade.

const LAYERS := ["cobble", "flagstone", "brick_red", "brick_brown", "ashlar", "rubble", "plaster", "floor", "deck", "paintwood", "slate", "damask",
	"checker", "flowerpaper", "rug_red", "rug_green", "dirt", "grass", "bark", "cloth", "iron", "varnish", "ivy", "porcelain", "books", "sack", "leaves", "gravel",
	"trim_furniture", "trim_metal", "trim_props", "trim_cloth", "limewash", "paintings", "paint"]
const METRES := {"cobble": 2.0, "flagstone": 2.4, "brick_red": 2.0, "brick_brown": 2.0, "ashlar": 3.0, "rubble": 2.6, "plaster": 3.0, "floor": 2.0, "deck": 2.0,
	"paintwood": 1.0, "slate": 2.6, "damask": 1.6, "checker": 1.8, "flowerpaper": 1.4, "dirt": 3.0, "grass": 2.6, "bark": 1.6, "cloth": 0.5, "iron": 0.7,
	"varnish": 1.2, "ivy": 1.6, "porcelain": 1.0, "books": 1.0, "sack": 0.6, "leaves": 1.4, "gravel": 2.0, "limewash": 3.0, "paintings": 1.0, "paint": 1.6}
const GRAINED := ["floor", "deck", "paintwood", "varnish", "bark"]
const METAL := ["iron", "trim_metal"]
const Air = preload("res://scripts/games/turned2/turned2_air.gd")
const PROPS := "res://games/turned2/props.bin"

class Part extends RefCounted:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedFloat32Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()
	var u2 := PackedVector2Array()
	var i := PackedInt32Array()
	var l1 := PackedInt32Array()     # the same pieces in fewer triangles, for further off: never more than NEAR1 metres wrong
	var l2 := PackedInt32Array()     # ... and NEAR2

## Two thirds of a street's triangles are thinner than 3 cm (the rounded edges of bars, sills, steps): nobody sees them from a few
## metres away, but a small graphics chip pays for each one three times (depth, shadow, picture). So every piece here writes itself
## three times: in full, simple, and simplest. Godot picks by how large the error would look on the screen (mesh_lod_threshold).
const NEAR1 := 0.016
const NEAR2 := 0.060

var xf := Transform3D.IDENTITY
var cell := 13.0             # metres of a chunk; 0 = everything in one
var mat := "s"               # which material the pieces go to: s surface, glass, leaf, flame, water, pane
var group := ""              # pieces of one group are meshes of their own (a storey that can be left out of the picture)
var wet := 0.0               # 1 = the rain reaches it
var blocks_sun := false      # the pieces are kept as sun blockers too
const L_NO_VIEW := 16         # what the camera behind her cannot see through (railings it can)
var solids: Array = []       # [Transform3D, Vector3 size, true = bars: they stop her, not the camera]
var sun_faces := PackedVector3Array()
var tris := 0
var _parts := {}             # "mat|x|z" -> Part
var _layer := 0
var _name := "plaster"
var _m := 1.0
var _tint := Color.WHITE
var _flag := 0.0
static var _props := {}
static var _raw := PackedByteArray()
static var _base := 0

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
	if group != "":
		key += "|" + group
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
	var ix := PackedInt32Array([k, k + 3, k + 2, k, k + 2, k + 1])
	p.i.append_array(ix)
	p.l1.append_array(ix)
	p.l2.append_array(ix)
	tris += 2
	if blocks_sun:
		sun_faces.append_array(PackedVector3Array([a, d, c, a, c, b]))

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
		var ix := PackedInt32Array([k, k + i + 1, k + i])
		p.i.append_array(ix)
		p.l1.append_array(ix)
		p.l2.append_array(ix)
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
	var from := p.i.size()
	var plain := PackedVector3Array()          # the same box with sharp edges, for further off
	var plain_u := PackedVector2Array()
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
			var e := s * h
			plain.append(o + bw * e)
			plain_u.append(Vector2(e.dot(t) + o.x * 0.37 + o.z * 0.21, -e.dot(bt) + o.y * 0.13 + o.z * 0.17) / _m)
	for ax in 3:
		var a1 := 1 << ((ax + 1) % 3)
		var a2 := 1 << ((ax + 2) % 3)
		for s in 2:
			var b0 := (1 << ax) if s == 1 else 0
			var q := [b0, b0 | a1, b0 | a1 | a2, b0 | a2]
			if s == 0:
				q.reverse()
			_tri4(p, k + q[0] * 3 + ax, k + q[1] * 3 + ax, k + q[2] * 3 + ax, k + q[3] * 3 + ax)
	var faces := p.i.slice(from)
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
	if r > NEAR2:
		p.l1.append_array(p.i.slice(from))
		p.l2.append_array(p.i.slice(from))
		return
	p.n.append_array(p.n.slice(k, k + 24))
	p.t.append_array(p.t.slice(k * 4, k * 4 + 96))
	p.c.append_array(p.c.slice(k, k + 24))
	p.u2.append_array(p.u2.slice(k, k + 24))
	p.v.append_array(plain)
	p.u.append_array(plain_u)
	for i in faces.size():
		faces[i] += 24
	p.l1.append_array(faces if r <= NEAR1 * 1.5 else p.i.slice(from))
	if maxf(h.x, maxf(h.y, h.z)) * 2.0 > NEAR2:
		p.l2.append_array(faces)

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

## Which of the points 0..seg of a round are enough: `turn` radians of radius r, no more than `off` metres wrong.
static func _round(r: float, seg: int, turn: float, off: float) -> PackedInt32Array:
	var n := 3 if turn > 6.2 else 1
	while n < seg and r * (1.0 - cos(turn / n * 0.5)) > off:
		n += 1
	var out := PackedInt32Array()
	for q in n + 1:
		out.append(roundi(float(q * seg) / n))
	return out

## Which rows of a profile are enough.
static func _rows(prof: Array, off: float) -> PackedInt32Array:
	var out := PackedInt32Array([0])
	var a := 0
	while a < prof.size() - 1:
		var b := prof.size() - 1
		while b > a + 1:
			var ok := true
			for q in range(a + 1, b):
				if (prof[q] as Vector2).distance_to(Geometry2D.get_closest_point_to_segment(prof[q], prof[a], prof[b])) > off:
					ok = false
					break
			if ok:
				break
			b -= 1
		out.append(b)
		a = b
	return out

## The net between chosen rows and points of a round piece whose vertices start at k, `wide` in a row.
static func _net(into: PackedInt32Array, k: int, wide: int, rows: PackedInt32Array, pts: PackedInt32Array, flip: bool) -> void:
	for j in rows.size() - 1:
		for i in pts.size() - 1:
			var a := k + rows[j] * wide + pts[i]
			var b := k + rows[j] * wide + pts[i + 1]
			var c := k + rows[j + 1] * wide + pts[i + 1]
			var d := k + rows[j + 1] * wide + pts[i]
			into.append_array(PackedInt32Array([a, b, c, a, c, d]) if flip else PackedInt32Array([a, d, c, a, c, b]))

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
	var big := _lathe_r(prof)
	_net(p.l1, k, seg + 1, _rows(prof, NEAR1), _round(big, seg, to - from, NEAR1), false)
	if big * 2.0 > NEAR2 or absf((prof[m - 1] as Vector2).y - (prof[0] as Vector2).y) > NEAR2:
		_net(p.l2, k, seg + 1, _rows(prof, NEAR2), _round(big, seg, to - from, NEAR2), false)

## A soft sheet (cloth): at(u, v) -> Vector3 with u, v 0..1 (u to the right, v away from the reader, seen from above); size in metres for the weave.
func sheet(nu: int, nv: int, at: Callable, size: Vector2) -> void:
	var p := _part(xf * (at.call(0.5, 0.5) as Vector3))
	var k := p.v.size()
	for j in nv + 1:
		for i in nu + 1:
			var u := float(i) / nu
			var v := float(j) / nv
			var c: Vector3 = xf * (at.call(u, v) as Vector3)
			var du: Vector3 = xf * (at.call(u + 0.01, v) as Vector3) - xf * (at.call(u - 0.01, v) as Vector3)
			var dv: Vector3 = xf * (at.call(u, v + 0.01) as Vector3) - xf * (at.call(u, v - 0.01) as Vector3)
			var t := du.normalized()
			p.v.append(c)
			p.n.append(du.cross(dv).normalized())
			p.t.append_array(PackedFloat32Array([t.x, t.y, t.z, 1.0]))
			p.c.append(_tint)
			p.u.append(Vector2(u * size.x, -v * size.y) / _m)
			p.u2.append(Vector2(_layer, _flag))
	for j in nv:
		for i in nu:
			var a := k + j * (nu + 1) + i
			var d := a + nu + 1
			p.i.append_array(PackedInt32Array([a, d, d + 1, a, d + 1, a + 1]))
			tris += 2
	var few := func(n: int, by: int) -> PackedInt32Array:
		var out := PackedInt32Array()
		for q in ceili(float(n) / by) + 1:
			out.append(mini(n, q * by))
		return out
	_net(p.l1, k, nu + 1, few.call(nv, 1), few.call(nu, 1), false)
	_net(p.l2, k, nu + 1, few.call(nv, 2), few.call(nu, 2), false)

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
	var all := PackedInt32Array(range(n))
	_net(p.l1, k, seg + 1, all, _round(maxf(r0, r1), seg, TAU, NEAR1), true)
	_net(p.l2, k, seg + 1, all, _round(maxf(r0, r1), seg, TAU, NEAR2), true)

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

# ---------------------------------------------------------------- ready-made props

static func _load_props() -> void:
	if not _props.is_empty():
		return
	var f := FileAccess.open(PROPS, FileAccess.READ)
	if f == null:
		return
	var n := f.get_32()
	_raw = f.get_buffer(f.get_length() - 4).decompress(n, FileAccess.COMPRESSION_DEFLATE)
	var hl := _raw.decode_u32(0)
	_props = JSON.parse_string(_raw.slice(4, 4 + hl).get_string_from_utf8())
	_base = 4 + hl

## Its size box: [lowest corner, highest corner].
static func prop_box(name: String) -> AABB:
	_load_props()
	var b: Array = _props[name].box
	return AABB(Vector3(b[0], b[1], b[2]), Vector3(b[3] - b[0], b[4] - b[1], b[5] - b[2]))

## A prop standing at `at`, turned by yaw (radians).
func prop(name: String, at: Vector3, yaw: float = 0.0, scale: float = 1.0, t: Color = Color.WHITE, tilt: Basis = Basis.IDENTITY) -> void:
	_load_props()
	var h: Dictionary = _props.get(name, {})
	if h.is_empty():
		push_warning("turned2: no prop " + name)
		return
	var w := xf * Transform3D((Basis(Vector3.UP, yaw) * tilt).scaled(Vector3.ONE * scale), at)
	var nb := w.basis.orthonormalized()
	var nv := int(h.v)
	var at0 := _base + int(h.at)
	var a := _raw.slice(at0, at0 + nv * 14 * 4).to_float32_array()
	var ix := _raw.slice(at0 + nv * 14 * 4, at0 + nv * 14 * 4 + int(h.i) * 4).to_int32_array()
	var p := _part(w.origin)
	var k := p.v.size()
	var o1 := nv * 3
	var o2 := nv * 6
	var o3 := nv * 10
	var o4 := nv * 12
	var cc := Color(t.r, t.g, t.b, 1.0)
	for i in nv:
		p.v.append(w * Vector3(a[i * 3], a[i * 3 + 1], a[i * 3 + 2]))
		p.n.append(nb * Vector3(a[o1 + i * 3], a[o1 + i * 3 + 1], a[o1 + i * 3 + 2]))
		var tt := nb * Vector3(a[o2 + i * 4], a[o2 + i * 4 + 1], a[o2 + i * 4 + 2])
		p.t.append(tt.x)
		p.t.append(tt.y)
		p.t.append(tt.z)
		p.t.append(a[o2 + i * 4 + 3])
		p.c.append(cc)
		p.u.append(Vector2(a[o3 + i * 2], a[o3 + i * 2 + 1]))
		var ly := a[o4 + i]
		p.u2.append(Vector2(ly, wet + (2.0 if ly == 29.0 else 0.0)))
	for i in ix.size():
		ix[i] += k
	p.i.append_array(ix)
	tris += ix.size() / 3
	for q in 2:                                  # its simpler versions (tools/turned2_prop_lods.gd)
		var l: Array = h.get("l%d" % (q + 1), [])
		if not l.is_empty():
			ix = _raw.slice(_base + int(l[0]), _base + int(l[0]) + int(l[1]) * 4).to_int32_array()
			for i in ix.size():
				ix[i] += k
		(p.l1 if q == 0 else p.l2).append_array(ix)

# ---------------------------------------------------------------- bodies and the end

## A box that stops people and the camera (its middle, its size).
func solid(at: Vector3, size: Vector3, yaw: float = 0.0, bars: bool = false) -> void:
	solids.append([xf * Transform3D(Basis(Vector3.UP, yaw), at), size, bars])

## Box that is seen and stops you.
func block(at: Vector3, size: Vector3, bevel: float = 0.0, yaw: float = 0.0) -> void:
	box(at, size, bevel, Basis(Vector3.UP, yaw))
	solid(at, size, yaw)

## Makes everything built so far part of `parent`. mats: material key -> Material.
func finish(parent: Node3D, mats: Dictionary, far: float = 0.0) -> void:
	while not finish_some(parent, mats, far):
		pass

## The same, a piece at a time (one mesh, or the bodies, or the sun blockers): true when there is nothing left. A whole quarter
## made in one go would hold the picture still while she walks through the way to it.
func finish_some(parent: Node3D, mats: Dictionary, far: float = 0.0) -> bool:
	while not _parts.is_empty():
		var key: String = _parts.keys()[0]
		var p: Part = _parts[key]
		_parts.erase(key)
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
		var simple := {}
		if p.l1.size() > 0 and p.l1.size() < p.i.size() * 0.85:
			simple[NEAR1] = p.l1
		if p.l2.size() > 0 and p.l2.size() < p.i.size() * 0.75:
			simple[NEAR2] = p.l2
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], simple)
		var mi := MeshInstance3D.new()
		mi.mesh = m
		var kind := str(key).get_slice("|", 0)
		if str(key).get_slice_count("|") > 3:
			mi.set_meta("group", str(key).get_slice("|", 3))
		mi.name = str(key).replace("|", "_").replace("-", "m")
		mi.material_override = mats.get(kind)
		mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		mi.layers = Air.LAYER
		if kind in ["glass", "flame", "water", "pane"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if far > 0.0:
			mi.visibility_range_end = far
		parent.add_child(mi)
		return false
	if not solids.is_empty():
		var bodies: Array = []
		for bars in [false, true]:
			var body := StaticBody3D.new()
			body.name = "Bars" if bars else "Solids"
			body.collision_layer = 1 if bars else 1 | L_NO_VIEW
			body.collision_mask = 0
			bodies.append(body)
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
			bodies[1 if s[2] else 0].add_child(cs)
		for body in bodies:
			if body.get_child_count() > 0:
				parent.add_child(body)
			else:
				body.free()
		solids = []
		return false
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
		return false
	return true
