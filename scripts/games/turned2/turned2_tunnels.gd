extends RefCounted

## Turned (3D): the covered ways between the quarters of the city. Every quarter is a place of its own ("street", "works", "hill",
## "rail"), all of them lie in the same coordinates, and the two places a way joins both draw it alike, legs and lamps and all. A way
## bends twice, so in the middle of it neither end can be seen: there turned2_world.gd puts the one place in the stead of the other,
## without a black screen and without anybody noticing.
##   WEST     from the market's quay over the stone bridge and under the warehouses to Mill Street
##   EAST     from the church square through the gatehouse to the square of the new quarter
##   PASSAGE  on from the covered passage by the market, up to Chapter Row under the cathedral
##   TOWER    beside the church tower, and behind it to the lane before the cemetery
##   ARCHES   over the second bridge of the canal, to the station
##   COAL     out of the first leg of WEST, behind the warehouses to the gasworks
## A way: first leg along z from z0 to zm at x0, middle leg along x at zm, last leg along z from zm to z1 at x1. "a" is the place at
## its first end, "b" the one at its last; 2 x hw wide. "turn": the same numbers, but laid on their side (z runs west, x runs south).

const WEST := {"a": "street", "b": "works", "x0": -1.0, "z0": 57.0, "zm": 67.0, "x1": 14.0, "z1": 76.0, "hw": 2.0}
const EAST := {"a": "street", "b": "works", "x0": 121.9, "z0": 20.5, "zm": 31.0, "x1": 104.0, "z1": 40.0, "hw": 2.0}
const PASSAGE := {"a": "hill", "b": "street", "x0": -24.0, "z0": -24.0, "zm": -14.0, "x1": -10.0, "z1": -2.0, "hw": 2.0}
const TOWER := {"a": "hill", "b": "street", "x0": 84.0, "z0": -38.0, "zm": -33.0, "x1": 98.5, "z1": -20.5, "hw": 1.4}
const ARCHES := {"a": "street", "b": "rail", "x0": -49.0, "z0": 57.0, "zm": 66.0, "x1": -62.0, "z1": 74.0, "hw": 2.0}
const COAL := {"a": "street", "b": "rail", "x0": 60.0, "z0": 3.0, "zm": 13.0, "x1": 76.0, "z1": 20.0, "hw": 2.0, "turn": true}
const ALL := [WEST, EAST, PASSAGE, TOWER, ARCHES, COAL]
## Two more, to places that have metres of their own (the harbor lies east of the church square, and the old road out of the city
## begins behind the harbor). Their numbers are in the metres of "home"; the other place's are those plus "shift". They are open
## while the story goes that way, and always once it lets her go (turned2_act2.gd link_open).
##   QUAY     from the church square, beside the churchyard, down to the harbor
##   WOODS    from the far end of the harbor to the last street before the city's gate, and the wood
const QUAY := {"name": "quay", "a": "harbor", "b": "street", "x0": -1.0, "z0": 4.0, "zm": 14.0, "x1": -14.0, "z1": 24.0, "hw": 2.0, "turn": true, "home": "harbor", "shift": Vector3(149.0, 0, 4.7)}
const WOODS := {"name": "woods", "a": "night_road", "b": "harbor", "x0": 0.0, "z0": 5.0, "zm": 15.0, "x1": 13.0, "z1": 25.0, "hw": 2.0, "turn": true, "home": "night_road", "shift": Vector3(129.0, 0, -14.0)}
const LINKS := [QUAY, WOODS]
const JOINED := ["street", "works", "hill", "rail"]
const H := 4.45

## From the numbers of a way to the metres of the city, and back.
static func world_of(w: Dictionary, x: float, z: float) -> Vector3:
	return Vector3(-z, 0, x) if w.has("turn") else Vector3(x, 0, z)

static func own(w: Dictionary, p: Vector3) -> Vector2:
	return Vector2(p.z, -p.x) if w.has("turn") else Vector2(p.x, p.z)

## The middle of a way: where the one place ends and the other begins.
static func middle(w: Dictionary) -> Vector3:
	return world_of(w, (w.x0 + w.x1) * 0.5, w.zm)

## Which place this point of a way belongs to, or "" (not in the middle leg of a way: no change here).
static func owner(p: Vector3) -> String:
	for w in ALL:
		var q := own(w, p)
		var s := signf(w.x1 - w.x0)
		if absf(q.y - w.zm) > w.hw + 0.3 or (q.x - w.x0) * s < 0.6 or (w.x1 - q.x) * s < 0.6:
			continue
		var d: float = (q.x - (w.x0 + w.x1) * 0.5) * s
		if absf(d) > 0.45:
			return w.b if d > 0.0 else w.a
	return ""

## From the metres of a link's home to those of this place.
static func link_shift(w: Dictionary, here: String) -> Vector3:
	return Vector3.ZERO if w.home == here else w.shift

## The links that leave this place: [the link, the place at its other end, its middle in the metres of this place].
static func links(here: String) -> Array:
	var out: Array = []
	for w in LINKS:
		if here == w.a or here == w.b:
			out.append([w, w.b if here == w.a else w.a, middle(w) + link_shift(w, here)])
	return out

## Is she past the middle of this link, on the other place's side?
static func link_past(w: Dictionary, here: String, p: Vector3) -> bool:
	var q := own(w, p - link_shift(w, here))
	if absf(q.y - w.zm) > w.hw + 0.3:
		return false
	var d: float = (q.x - (w.x0 + w.x1) * 0.5) * signf(w.x1 - w.x0)
	return d > 0.45 if here == w.a else d < -0.45

## Does this point lie in the covered way itself?
static func link_in(w: Dictionary, here: String, p: Vector3) -> bool:
	var q := own(w, p - link_shift(w, here))
	return q.y > w.z0 - 0.5 and q.y < w.z1 + 0.5 and q.x > minf(w.x0, w.x1) - w.hw and q.x < maxf(w.x0, w.x1) + w.hw

static func draw_link(b, k, w: Dictionary, here: String, stone: bool) -> void:
	draw(b, k, w, stone, [], link_shift(w, here))

## Is this point inside one of the ways (or on a bridge that leads to one)?
static func inside(x: float, z: float) -> bool:
	if on_bridge(x) and z > 40.9 and z < 57.5:
		return true
	for w in ALL:
		var q := own(w, Vector3(x, 0, z))
		if q.y > w.z0 - 0.5 and q.y < w.zm + w.hw and absf(q.x - w.x0) < w.hw or q.y > w.zm - w.hw and q.y < w.z1 + 0.5 and absf(q.x - w.x1) < w.hw or absf(q.y - w.zm) < w.hw and q.x > minf(w.x0, w.x1) - w.hw and q.x < maxf(w.x0, w.x1) + w.hw:
			return true
	return false

## The same for a map or a route: every point of the city belongs to one of the four.
static func side(x: float, z: float) -> String:
	if z < -11.0:                                           # the old town on its hill
		if x < -2.5:
			return "hill" if z < -16.4 or x < -17.0 else "street"
		return "hill" if z < -35.6 or z < -22.5 and x < 91.3 else "street"
	if x < -2.5 and z > 57.0:                                # the railway
		if x > -30.0:
			return "rail" if z > 68.0 or x < -15.6 else "street"
		return "rail" if z > 68.4 or z > 63.6 and x < -55.5 else "street"
	if x < 60.0:
		return "works" if z > 69.5 or z > 57.0 and x > 6.5 else "street"
	return "works" if z > 33.4 or z > 28.5 and x < middle(EAST).x else "street"

## The place at the other end of the nearest way that leads out of `here`: [metres to its middle, that place, the middle]. [] = none.
static func next(p: Vector3, here: String) -> Array:
	var best: Array = []
	for w in ALL:
		if w.a != here and w.b != here:
			continue
		var m := middle(w)
		var d := Vector2(p.x, p.z).distance_to(Vector2(m.x, m.z))
		if best.is_empty() or d < best[0]:
			best = [d, w.b if w.a == here else w.a, m]
	return best

## Metres to the middle of the nearest way between two quarters (INF: no way joins them).
static func to_middle(p: Vector3, here: String, there: String) -> float:
	var best := INF
	for w in ALL:
		if w.a == here and w.b == there or w.b == here and w.a == there:
			var m := middle(w)
			best = minf(best, Vector2(p.x, p.z).distance_to(Vector2(m.x, m.z)))
	return best

## Where to go first to get from one quarter to another: the middle of the way that makes it shortest. INF = there is none.
static func toward(p: Vector3, here: String, there: String, at: Vector3, deep: int = 2) -> Array:
	if here == there:
		return [Vector2(p.x, p.z).distance_to(Vector2(at.x, at.z)), at]
	var best := [INF, Vector3.INF]
	if deep == 0:
		return best
	for w in ALL:
		if w.a != here and w.b != here:
			continue
		var m := middle(w)
		var d: float = Vector2(p.x, p.z).distance_to(Vector2(m.x, m.z)) + float(toward(m, w.b if w.a == here else w.a, there, at, deep - 1)[0])
		if d < best[0]:
			best = [d, m]
	return best

## The ground of the two bridges (0 beside them). z 41 .. 56
const BRIDGES := [-1.0, -49.0]
static func on_bridge(x: float) -> bool:
	return absf(x + 1.0) < 2.4 or absf(x + 49.0) < 2.4

static func bridge(x: float, z: float) -> float:
	if not on_bridge(x) or z <= 41.0 or z >= 56.0:
		return 0.0
	return 1.35 * sin(PI * (z - 41.0) / 15.0)

## gap [z from, z to]: a hole in the outer wall of the first leg, where another way begins.
static func draw(b, k, w: Dictionary, stone: bool, gap: Array = [], off: Vector3 = Vector3.ZERO) -> void:
	var s := signf(w.x1 - w.x0)
	var x0: float = w.x0
	var x1: float = w.x1
	var z0: float = w.z0
	var zm: float = w.zm
	var z1: float = w.z1
	var hw: float = w.hw
	b.xf = Transform3D(Basis(Vector3.UP, -PI * 0.5), off) if w.has("turn") else Transform3D(Basis.IDENTITY, off)
	b.use("cobble", Color(0.86, 0.86, 0.86))
	for q in [[x0 - hw, x0 + hw, z0 - 0.4, zm - hw], [minf(x0, x1) - hw, maxf(x0, x1) + hw, zm - hw, zm + hw], [x1 - hw, x1 + hw, zm + hw, z1 + 0.4]]:
		_floor(b, q[0], q[1], q[2], q[3])
	b.use("ashlar" if stone else "brick_brown", Color(0.74, 0.74, 0.72) if stone else Color(0.80, 0.74, 0.69))
	b.blocks_sun = true
	# [from, to, the wall looks towards ...]
	_wall(b, Vector2(x0 + s * hw, z0), Vector2(x0 + s * hw, zm - hw), Vector2(-s, 0))
	for q in ([[z0, zm + hw]] if gap.is_empty() else [[z0, gap[0]], [gap[1], zm + hw]]):
		_wall(b, Vector2(x0 - s * hw, q[0]), Vector2(x0 - s * hw, q[1]), Vector2(s, 0))
	_wall(b, Vector2(x0 - s * hw, zm + hw), Vector2(x1 - s * hw, zm + hw), Vector2(0, -1))
	_wall(b, Vector2(x0 + s * hw, zm - hw), Vector2(x1 + s * hw, zm - hw), Vector2(0, 1))
	_wall(b, Vector2(x1 - s * hw, zm + hw), Vector2(x1 - s * hw, z1), Vector2(s, 0))
	_wall(b, Vector2(x1 + s * hw, zm - hw), Vector2(x1 + s * hw, z1), Vector2(-s, 0))
	b.use("deck" if not stone else "brick_red", Color(0.34, 0.27, 0.21) if not stone else Color(0.62, 0.54, 0.50))
	for q in [[x0 - hw, x0 + hw, z0, zm - hw], [minf(x0, x1) - hw, maxf(x0, x1) + hw, zm - hw, zm + hw], [x1 - hw, x1 + hw, zm + hw, z1]]:
		b.quad(Vector3(q[0], H, q[2]), Vector3(q[1], H, q[2]), Vector3(q[1], H, q[3]), Vector3(q[0], H, q[3]))
	b.blocks_sun = false
	# what holds the ceiling
	for i in range(1, int((zm - hw - z0) / 1.6) + 1):
		_rib(b, Vector3(x0, 0, z0 + i * 1.6), 0.0, stone, hw)
	for i in range(1, int((absf(x1 - x0) - hw * 2.0) / 1.7) + 1):
		_rib(b, Vector3(x0 + s * (hw + i * 1.7), 0, zm), PI * 0.5, stone, hw)
	for i in range(1, int((z1 - zm - hw) / 1.6) + 1):
		_rib(b, Vector3(x1, 0, z1 - i * 1.6), 0.0, stone, hw)
	b.use("ashlar", Color(0.60, 0.60, 0.58))                 # guard stones where the wheels cut the corners
	for q in [Vector3(x0 + s * (hw - 0.16), 0, zm - (hw - 0.16)), Vector3(x1 - s * (hw - 0.16), 0, zm + (hw - 0.16)), Vector3(x0 - s * (hw - 0.25), 0, zm + (hw - 0.25)), Vector3(x1 + s * (hw - 0.25), 0, zm - (hw - 0.25))]:
		b.lathe(q, [Vector2(0.24, 0), Vector2(0.22, 0.4), Vector2(0.12, 0.62), Vector2(0, 0.68)], 10)
	for q in [Vector3(x0, 3.55, (z0 + zm) * 0.5 - 0.6), Vector3(x0, 3.55, zm), Vector3((x0 + x1) * 0.5, 3.55, zm), Vector3(x1, 3.55, zm), Vector3(x1, 3.55, (z1 + zm) * 0.5 + 0.6)]:
		b.use("iron", Color(0.40, 0.42, 0.44))
		b.tube([q + Vector3(0, 0.40, 0), q + Vector3(0, 0.95, 0)], 0.012, 0.012, 5)
		k.lantern(q, 0.12, 0.17, 0.34)
		k.lamp(q + Vector3(0, 0.1, 0), 1.0, 7.0, Color("ffab58"), "oil")
	# nobody walks through the walls
	var lo := minf(x0, x1)
	var hi := maxf(x0, x1)
	b.solid(Vector3(x0 + s * (hw + 0.3), 2, (z0 + zm - hw) * 0.5), Vector3(0.6, 4, zm - hw - z0))
	for q in ([[z0, zm + hw + 0.6]] if gap.is_empty() else [[z0, gap[0]], [gap[1], zm + hw + 0.6]]):
		b.solid(Vector3(x0 - s * (hw + 0.3), 2, (q[0] + q[1]) * 0.5), Vector3(0.6, 4, q[1] - q[0]))
	b.solid(Vector3(x1 - s * (hw + 0.3), 2, (z1 + zm + hw) * 0.5), Vector3(0.6, 4, z1 - zm - hw))
	b.solid(Vector3(x1 + s * (hw + 0.3), 2, (z1 + zm - hw) * 0.5), Vector3(0.6, 4, z1 - zm + hw + 0.6))
	b.solid(Vector3((lo + hi) * 0.5 - s * hw, 2, zm + hw + 0.3), Vector3(hi - lo + 0.5, 4, 0.6))
	b.solid(Vector3((lo + hi) * 0.5 + s * hw, 2, zm - hw - 0.3), Vector3(hi - lo + 0.5, 4, 0.6))

static func _floor(b, x0: float, x1: float, z0: float, z1: float) -> void:
	var nx := maxi(1, roundi((x1 - x0) / 5.0))
	var nz := maxi(1, roundi((z1 - z0) / 5.0))
	for i in nx:
		for j in nz:
			var xa := lerpf(x0, x1, float(i) / nx)
			var xb := lerpf(x0, x1, float(i + 1) / nx)
			var za := lerpf(z0, z1, float(j) / nz)
			var zb := lerpf(z0, z1, float(j + 1) / nz)
			b.quad(Vector3(xa, 0.004, zb), Vector3(xb, 0.004, zb), Vector3(xb, 0.004, za), Vector3(xa, 0.004, za))

## A wall between two points that shows its face towards `to`.
static func _wall(b, p: Vector2, q: Vector2, to: Vector2) -> void:
	var d := (q - p).normalized()
	if Vector2(-d.y, d.x).dot(to) > 0.0:                     # (its front is where p is left and q right)
		b.wall(p, q, 0, H)
	else:
		b.wall(q, p, 0, H)

static func _rib(b, p: Vector3, yaw: float, stone: bool, hw: float = 2.0) -> void:
	var keep: Transform3D = b.xf
	b.xf = keep * Transform3D(Basis(Vector3.UP, yaw), p)
	if stone:                                                 # a pointed rib on two half columns
		b.use("ashlar", Color(0.66, 0.66, 0.64))
		for s in [-1.0, 1.0]:
			b.box(Vector3(s * (hw - 0.10), 1.35, 0), Vector3(0.22, 2.7, 0.36), 0.03)
			b.box(Vector3(s * (hw - 0.14), 2.74, 0), Vector3(0.32, 0.14, 0.44), 0.03)
			var arc: Array = []
			for i in 6:
				var u := i / 5.0
				arc.append(Vector3(s * (hw - 0.16) * cos(u * PI * 0.5) if i < 5 else 0.0, 2.78 + 1.52 * sin(u * PI * 0.5), 0))
			b.tube(arc, 0.13, 0.12, 6)
	else:
		b.use("varnish", Color(0.20, 0.145, 0.105))
		b.box(Vector3(0, H - 0.14, 0), Vector3(hw * 2.0, 0.28, 0.24), 0.02)
		for s in [-1.0, 1.0]:
			b.box(Vector3(s * (hw - 0.10), H * 0.5, 0), Vector3(0.20, H, 0.22), 0.02)
			b.tube([Vector3(s * (hw - 0.18), 3.45, 0), Vector3(s * (hw - 0.90), H - 0.22, 0)], 0.075, 0.075, 6)
	b.xf = keep
