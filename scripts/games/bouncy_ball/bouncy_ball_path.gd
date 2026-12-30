extends RefCounted

## Ball Climb: the line a wall follows, seen from above (2026-12-29, owner: "rotating towers that you climb,
## as well as non rotating buildings, walls, etc."). The ball always rolls along s (metres along this line)
## and climbs y, so the same rules work on a round tower, a square building, a flat or bent wall and the
## inside of a shaft. Pure maths, no nodes.
## A line is a list of pieces: ["l", metres] straight, ["a", radius, degrees] bend; degrees > 0 bends away
## from the player (a corner of a building), < 0 bends round the player (an alcove, the inside of a well).

const STEP := 0.1

## closed = goes all the way round. "ext" = how the wall runs on past both ends of an open one (drawn only).
const SHAPES := {
	"round": {"closed": true, "cam": 12.5, "pieces": [["a", 3.7, 360.0]]},
	"block": {"closed": true, "cam": 12.5, "pieces": [["l", 4.8], ["a", 1.3, 90.0], ["l", 4.8], ["a", 1.3, 90.0], ["l", 4.8], ["a", 1.3, 90.0], ["l", 4.8], ["a", 1.3, 90.0]]},
	"hex": {"closed": true, "cam": 12.5, "pieces": [["l", 2.7], ["a", 1.3, 60.0], ["l", 2.7], ["a", 1.3, 60.0], ["l", 2.7], ["a", 1.3, 60.0], ["l", 2.7], ["a", 1.3, 60.0], ["l", 2.7], ["a", 1.3, 60.0], ["l", 2.7], ["a", 1.3, 60.0]]},
	"oct": {"closed": true, "cam": 12.5, "pieces": [["l", 1.9], ["a", 1.3, 45.0], ["l", 1.9], ["a", 1.3, 45.0], ["l", 1.9], ["a", 1.3, 45.0], ["l", 1.9], ["a", 1.3, 45.0], ["l", 1.9], ["a", 1.3, 45.0], ["l", 1.9], ["a", 1.3, 45.0], ["l", 1.9], ["a", 1.3, 45.0], ["l", 1.9], ["a", 1.3, 45.0]]},
	# An L of two wings: five outer corners and the inner one.
	"ell": {"closed": true, "cam": 13.0, "pieces": [["l", 7.6], ["a", 1.3, 90.0], ["l", 3.0], ["a", 1.3, 90.0], ["l", 2.0], ["a", 1.3, -90.0], ["l", 2.0], ["a", 1.3, 90.0], ["l", 3.0], ["a", 1.3, 90.0], ["l", 7.6], ["a", 1.3, 90.0]]},
	# The inside of a shaft: the wall is all round the player.
	"well": {"closed": true, "cam": 12.0, "pieces": [["a", 8.5, -360.0]]},
	"flat": {"closed": false, "cam": 13.5, "pieces": [["l", 19.0]], "ext": [["l", 1.0], ["a", 1.0, -90.0], ["l", 5.0]]},
	"canyon": {"closed": false, "cam": 13.5, "pieces": [["l", 2.0], ["a", 5.0, 32.0], ["l", 1.4], ["a", 4.0, -52.0], ["l", 2.2], ["a", 4.0, 44.0], ["l", 2.0], ["a", 4.5, -36.0], ["l", 1.5], ["a", 5.0, 26.0], ["l", 1.6]], "ext": [["l", 0.6], ["a", 1.4, 80.0], ["l", 7.0]]},
	# A fortress wall with a tower standing out in the middle.
	"bastion": {"closed": false, "cam": 13.5, "pieces": [["l", 4.2], ["a", 1.3, -55.0], ["l", 1.6], ["a", 1.3, 55.0], ["l", 3.4], ["a", 1.3, 55.0], ["l", 1.6], ["a", 1.3, -55.0], ["l", 4.2]], "ext": [["l", 0.8], ["a", 1.3, 90.0], ["l", 6.0]]},
	"dam": {"closed": false, "cam": 13.0, "pieces": [["a", 17.0, -72.0]], "ext": [["l", 0.8], ["a", 1.3, 90.0], ["l", 6.0]]},
}

var closed := true
var length := 0.0
var cam_d := 12.5
var ext_len := 0.0                   # drawn past each end of an open wall
var kind := ""
var _p := PackedVector2Array()       # points every STEP, from -ext_len
var _n := PackedVector2Array()       # outward (towards the player)
var _k := PackedFloat32Array()       # bend, 1 / metres (> 0 = corner)

static func make(shape: String):
	var o = new()
	o._build(shape)
	return o

func _build(shape: String) -> void:
	kind = shape
	var d: Dictionary = SHAPES[shape]
	closed = d.closed
	cam_d = d.cam
	length = _len(d.pieces)
	var all: Array = []
	if d.has("ext"):
		ext_len = _len(d.ext)
		var before: Array = (d.ext as Array).duplicate()
		before.reverse()
		all = before + d.pieces + d.ext
	else:
		all = d.pieces
	var total := length + ext_len * 2.0
	var count := int(ceil(total / STEP)) + 1
	# Walk the line in fine steps; the heading comes from the bends, so corners are exact.
	var fine := 8
	var h := total / float((count - 1) * fine)
	var pos := Vector2.ZERO
	var ang := PI / 2.0
	var pi := 0
	var left := _piece_len(all[0])
	_p.resize(count)
	_n.resize(count)
	_k.resize(count)
	for i in count:
		_p[i] = pos
		_n[i] = Vector2(sin(ang), -cos(ang))
		_k[i] = _bend(all[pi])
		if i == count - 1:
			break
		for j in fine:
			var k := _bend(all[pi])
			pos += Vector2.from_angle(ang + k * h * 0.5) * h
			ang += k * h
			left -= h
			while left <= 0.0 and pi < all.size() - 1:
				pi += 1
				left += _piece_len(all[pi])
	if closed:   # the last hair of a gap, spread over the whole round
		var gap := _p[count - 1] - _p[0]
		for i in count:
			_p[i] -= gap * float(i) / float(count - 1)
	# Centre it: the axis of a tower, the middle of a wall.
	var mid := Vector2.ZERO
	var m := 0
	for i in count:
		var si := i * total / float(count - 1) - ext_len
		if si >= 0.0 and si < length:
			mid += _p[i]
			m += 1
	mid /= maxf(1.0, m)
	for i in count:
		_p[i] -= mid

static func _piece_len(q: Array) -> float:
	return q[1] if q[0] == "l" else float(q[1]) * absf(deg_to_rad(float(q[2])))

static func _bend(q: Array) -> float:
	return 0.0 if q[0] == "l" else signf(float(q[2])) / float(q[1])

static func _len(pieces: Array) -> float:
	var t := 0.0
	for q in pieces:
		t += _piece_len(q)
	return t

func _at(s: float) -> float:
	if closed:
		s = fposmod(s, length)
	return clampf((s + ext_len) / (length + ext_len * 2.0), 0.0, 1.0) * (_p.size() - 1)

func pos(s: float) -> Vector2:
	var f := _at(s)
	var i := mini(int(f), _p.size() - 2)
	return _p[i].lerp(_p[i + 1], f - i)

func normal(s: float) -> Vector2:
	var f := _at(s)
	var i := mini(int(f), _p.size() - 2)
	return _n[i].lerp(_n[i + 1], f - i).normalized()

## The point `out` metres in front of the line (negative = towards the wall) at height y.
func at(s: float, out: float, y: float) -> Vector3:
	var p := pos(s) + normal(s) * out
	return Vector3(p.x, y, p.y)

## Axes at s: x = towards the player, y = up, z = along the wall (growing s).
func frame(s: float, y := 0.0) -> Transform3D:
	var n := normal(s)
	var p := pos(s)
	return Transform3D(Basis(Vector3(n.x, 0, n.y), Vector3.UP, Vector3(-n.y, 0, n.x)), Vector3(p.x, y, p.y))

## The outward direction averaged over a stretch: the camera turns corners softly.
func soft_normal(s: float, half := 2.2) -> Vector2:
	var t := Vector2.ZERO
	for i in range(-4, 5):
		t += normal(s + half * i / 4.0)
	return t.normalized() if t.length() > 0.01 else normal(s)

## Does the wall bend the same way all along a..b? (Only there may a ledge slide sideways.)
func uniform(a: float, b: float) -> bool:
	if not closed and (a < 0.0 or b > length):
		return false
	var k0: float = _k[int(_at(a))]
	var s := a
	while s < b:
		if absf(_k[int(_at(s))] - k0) > 0.001:
			return false
		s += STEP
	return absf(_k[int(_at(b))] - k0) <= 0.001

## Signed distance along the wall from b to a (the short way round on a closed one).
func diff(a: float, b: float) -> float:
	return fposmod(a - b + length * 0.5, length) - length * 0.5 if closed else a - b

func wrap(s: float) -> float:
	return fposmod(s, length) if closed else clampf(s, 0.0, length)
