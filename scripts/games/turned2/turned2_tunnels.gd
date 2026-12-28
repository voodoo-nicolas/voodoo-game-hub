extends RefCounted

## Turned (3D): the two covered ways between the old streets (the place "street") and the new quarter (the place "works").
## Both places lie in the same coordinates and both draw these ways alike, legs and lamps and all. A way bends twice, so in
## the middle of it neither end can be seen: there turned2_world.gd puts the one place in the stead of the other, without a
## black screen and without anybody noticing.
##   WEST  from the market's quay over the stone bridge and under the warehouses to Mill Street
##   EAST  from the church square through the gatehouse to the square of the new quarter
## A way: first leg along z from z0 to zm at x0, middle leg along x at zm, last leg along z from zm to z1 at x1. 4 m wide.

const WEST := {"x0": -1.0, "z0": 57.0, "zm": 67.0, "x1": 14.0, "z1": 76.0}
const EAST := {"x0": 121.9, "z0": 20.5, "zm": 31.0, "x1": 104.0, "z1": 40.0}
const H := 4.45

## The middle of a way: where the one place ends and the other begins.
static func middle(w: Dictionary) -> Vector3:
	return Vector3((w.x0 + w.x1) * 0.5, 0, w.zm)

## Which place this point of a way belongs to: "street", "works", or "" (not in the middle leg of a way: no change here).
static func owner(p: Vector3) -> String:
	for w in [WEST, EAST]:
		var s := signf(w.x1 - w.x0)
		if absf(p.z - w.zm) > 2.3 or (p.x - w.x0) * s < 0.6 or (w.x1 - p.x) * s < 0.6:
			continue
		var d: float = (p.x - (w.x0 + w.x1) * 0.5) * s
		if absf(d) > 0.45:
			return "works" if d > 0.0 else "street"
	return ""

## The same for a map or a route: every point of the city belongs to one of the two.
static func side(x: float, z: float) -> String:
	if x < 60.0:
		return "works" if z > 69.5 or z > 57.0 and x > 6.5 else "street"
	return "works" if z > 33.4 or z > 28.5 and x < middle(EAST).x else "street"

## How far it is to the nearest middle.
static func away(p: Vector3) -> float:
	return minf(Vector2(p.x, p.z).distance_to(Vector2(6.5, 67.0)), Vector2(p.x, p.z).distance_to(Vector2(middle(EAST).x, 31.0)))

## The ground of the bridge (0 beside it). z 41 .. 56
static func bridge(x: float, z: float) -> float:
	if absf(x + 1.0) > 2.4 or z <= 41.0 or z >= 56.0:
		return 0.0
	return 1.35 * sin(PI * (z - 41.0) / 15.0)

static func draw(b, k, w: Dictionary, stone: bool) -> void:
	var s := signf(w.x1 - w.x0)
	var x0: float = w.x0
	var x1: float = w.x1
	var z0: float = w.z0
	var zm: float = w.zm
	var z1: float = w.z1
	b.xf = Transform3D.IDENTITY
	b.use("cobble", Color(0.86, 0.86, 0.86))
	for q in [[x0 - 2.0, x0 + 2.0, z0 - 0.4, zm - 2.0], [minf(x0, x1) - 2.0, maxf(x0, x1) + 2.0, zm - 2.0, zm + 2.0], [x1 - 2.0, x1 + 2.0, zm + 2.0, z1 + 0.4]]:
		_floor(b, q[0], q[1], q[2], q[3])
	b.use("ashlar" if stone else "brick_brown", Color(0.74, 0.74, 0.72) if stone else Color(0.80, 0.74, 0.69))
	b.blocks_sun = true
	# [from, to, the wall looks towards ...]
	_wall(b, Vector2(x0 + s * 2.0, z0), Vector2(x0 + s * 2.0, zm - 2.0), Vector2(-s, 0))
	_wall(b, Vector2(x0 - s * 2.0, z0), Vector2(x0 - s * 2.0, zm + 2.0), Vector2(s, 0))
	_wall(b, Vector2(x0 - s * 2.0, zm + 2.0), Vector2(x1 - s * 2.0, zm + 2.0), Vector2(0, -1))
	_wall(b, Vector2(x0 + s * 2.0, zm - 2.0), Vector2(x1 + s * 2.0, zm - 2.0), Vector2(0, 1))
	_wall(b, Vector2(x1 - s * 2.0, zm + 2.0), Vector2(x1 - s * 2.0, z1), Vector2(s, 0))
	_wall(b, Vector2(x1 + s * 2.0, zm - 2.0), Vector2(x1 + s * 2.0, z1), Vector2(-s, 0))
	b.use("deck" if not stone else "brick_red", Color(0.34, 0.27, 0.21) if not stone else Color(0.62, 0.54, 0.50))
	for q in [[x0 - 2.0, x0 + 2.0, z0, zm - 2.0], [minf(x0, x1) - 2.0, maxf(x0, x1) + 2.0, zm - 2.0, zm + 2.0], [x1 - 2.0, x1 + 2.0, zm + 2.0, z1]]:
		b.quad(Vector3(q[0], H, q[2]), Vector3(q[1], H, q[2]), Vector3(q[1], H, q[3]), Vector3(q[0], H, q[3]))
	b.blocks_sun = false
	# what holds the ceiling
	for i in range(1, int((zm - 2.0 - z0) / 1.6) + 1):
		_rib(b, Vector3(x0, 0, z0 + i * 1.6), 0.0, stone)
	for i in range(1, int((absf(x1 - x0) - 4.0) / 1.7) + 1):
		_rib(b, Vector3(x0 + s * (2.0 + i * 1.7), 0, zm), PI * 0.5, stone)
	for i in range(1, int((z1 - zm - 2.0) / 1.6) + 1):
		_rib(b, Vector3(x1, 0, z1 - i * 1.6), 0.0, stone)
	b.use("ashlar", Color(0.60, 0.60, 0.58))                 # guard stones where the wheels cut the corners
	for q in [Vector3(x0 + s * 1.84, 0, zm - 1.84), Vector3(x1 - s * 1.84, 0, zm + 1.84), Vector3(x0 - s * 1.75, 0, zm + 1.75), Vector3(x1 + s * 1.75, 0, zm - 1.75)]:
		b.lathe(q, [Vector2(0.24, 0), Vector2(0.22, 0.4), Vector2(0.12, 0.62), Vector2(0, 0.68)], 10)
	for q in [Vector3(x0, 3.55, (z0 + zm) * 0.5 - 0.6), Vector3(x0, 3.55, zm), Vector3((x0 + x1) * 0.5, 3.55, zm), Vector3(x1, 3.55, zm), Vector3(x1, 3.55, (z1 + zm) * 0.5 + 0.6)]:
		b.use("iron", Color(0.40, 0.42, 0.44))
		b.tube([q + Vector3(0, 0.40, 0), q + Vector3(0, 0.95, 0)], 0.012, 0.012, 5)
		k.lantern(q, 0.12, 0.17, 0.34)
		k.lamp(q + Vector3(0, 0.1, 0), 1.0, 7.0, Color("ffab58"), "oil")
	# nobody walks through the walls
	var lo := minf(x0, x1)
	var hi := maxf(x0, x1)
	b.solid(Vector3(x0 + s * 2.3, 2, (z0 + zm - 2.0) * 0.5), Vector3(0.6, 4, zm - 2.0 - z0))
	b.solid(Vector3(x0 - s * 2.3, 2, (z0 + zm + 2.0) * 0.5), Vector3(0.6, 4, zm + 2.6 - z0))
	b.solid(Vector3(x1 - s * 2.3, 2, (z1 + zm + 2.0) * 0.5), Vector3(0.6, 4, z1 - zm - 2.0))
	b.solid(Vector3(x1 + s * 2.3, 2, (z1 + zm - 2.0) * 0.5), Vector3(0.6, 4, z1 - zm + 2.6))
	b.solid(Vector3((lo + hi) * 0.5 - s * 2.0, 2, zm + 2.3), Vector3(hi - lo + 0.5, 4, 0.6))
	b.solid(Vector3((lo + hi) * 0.5 + s * 2.0, 2, zm - 2.3), Vector3(hi - lo + 0.5, 4, 0.6))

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

static func _rib(b, p: Vector3, yaw: float, stone: bool) -> void:
	var keep: Transform3D = b.xf
	b.xf = Transform3D(Basis(Vector3.UP, yaw), p)
	if stone:                                                 # a pointed rib on two half columns
		b.use("ashlar", Color(0.66, 0.66, 0.64))
		for s in [-1.0, 1.0]:
			b.box(Vector3(s * 1.90, 1.35, 0), Vector3(0.22, 2.7, 0.36), 0.03)
			b.box(Vector3(s * 1.86, 2.74, 0), Vector3(0.32, 0.14, 0.44), 0.03)
			var arc: Array = []
			for i in 6:
				var u := i / 5.0
				arc.append(Vector3(s * 1.84 * cos(u * PI * 0.5) if i < 5 else 0.0, 2.78 + 1.52 * sin(u * PI * 0.5), 0))
			b.tube(arc, 0.13, 0.12, 6)
	else:
		b.use("varnish", Color(0.20, 0.145, 0.105))
		b.box(Vector3(0, H - 0.14, 0), Vector3(4.0, 0.28, 0.24), 0.02)
		for s in [-1.0, 1.0]:
			b.box(Vector3(s * 1.90, H * 0.5, 0), Vector3(0.20, H, 0.22), 0.02)
			b.tube([Vector3(s * 1.82, 3.45, 0), Vector3(s * 1.10, H - 0.22, 0)], 0.075, 0.075, 6)
	b.xf = keep
