extends RefCounted

## The Hunt: how a body stands, walks, runs, grazes and falls, and what a bullet meets inside it. Pure maths, no nodes:
## the rules (engine) and the 3D view (beast) both ask this, so what you see is what you hit.
## Body space: x forward, y up, z the animal's right, metres, feet on y = 0. All numbers come from beasts.json
## (tools/hunt_beasts.py), which also shaped the hide, the bones and the organs.

const FILE := "res://games/sniper_hold/beasts/beasts.json"
const PARENT := [-1, 0, 0, 2, 3, 4, 1, 6, 2, 8, 9, 2, 11, 12, 1, 14, 15, 1, 17, 18]
const ROOT := 0
const HIPS := 1
const CHEST := 2
const NECK1 := 3
const NECK2 := 4
const HEAD := 5
const TAIL1 := 6
const TAIL2 := 7
const LEGS := [8, 11, 14, 17]             # first bone of front right, front left, hind right, hind left
const WALK := [0.25, 0.75, 0.0, 0.5]      # when each foot leaves the ground, as a part of the step
const RUN := [0.55, 0.65, 0.0, 0.12]
const LUNGS := ["lung_r", "lung_l"]

static var _all: Dictionary = {}

var id := ""
var info: Dictionary
var h := 1.0
var roo := false
var rest: Array[Vector3] = []
var glob: Array[Transform3D] = []         # where every bone is now, in body space
var loc: Array[Basis] = []
var root_off := Vector3.ZERO
var feet: Array[Vector3] = []
var leg := 0.5                            # length of a hind leg
var half := 0.2                           # half its width: how high it lies when it is down
var graze_t := 1.0
var stoop := 0.0                          # how much the body tips forward to graze
var long := 1.0

# what it is doing (the engine sets these, step() eases into them)
var speed := 0.0                          # m/s over the ground
var want_graze := 0.0
var want_alert := 0.0
var want_look := 0.0                      # turn of the head, radians, + = to its right
var fall := 0.0                           # 0 standing .. 1 down
var side := 1.0                           # which side it falls on

var _phase := 0.0
var _amp := 0.0
var _run := 0.0
var _graze := 0.0
var _alert := 0.0
var _look := 0.0
var _t := 0.0

static func all() -> Dictionary:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _all

static func v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func setup(beast: String, start: float = 0.0) -> void:
	id = beast
	info = all()[beast]
	h = info.h
	roo = info.roo > 0
	for j in info.joints:
		rest.append(v3(j))
	for f in info.feet:
		feet.append(v3(f))
	loc.resize(20)
	glob.resize(20)
	leg = rest[14].y
	half = 0.08 * h
	for s in info.hit:
		if int(s[0]) == 0 and int(s[1]) <= CHEST:
			half = maxf(half, s[7])
	long = info.hi[0] - info.lo[0]
	_t = start * 10.0
	_phase = start
	graze_t = _solve_graze()
	pose()

## How far the neck has to bend for the nose to reach the grass.
func _solve_graze() -> float:
	var nose := v3(info.nose)
	var best := 0.0
	var most := 0.45 if id == "elephant" else (0.85 if float(info.paw) > 0.0 else 1.25)
	for i in int(most / 0.09) + 1:
		var t := i * 0.09
		_neck(t, 0.0, 0.0)
		_chain([0, 2, 3, 4, 5])
		best = t
		if (glob[HEAD] * (nose - rest[HEAD])).y < 0.05 * h:
			break
	# a short neck does not reach the grass alone: the shoulders come down with it
	var left := (glob[HEAD] * (nose - rest[HEAD])).y
	if id != "elephant" and not roo:
		stoop = clampf((left - 0.05 * h) / maxf(rest[NECK1].x + 0.3 * h, 0.1), 0.0, 0.16)
	return best

func _neck(g: float, up: float, look: float) -> void:
	var turn := Basis(Vector3.UP, -look * 0.4)
	loc[NECK1] = turn * Basis(Vector3.BACK, -g * 0.62 + up * 0.22)
	loc[NECK2] = turn * Basis(Vector3.BACK, -g * 0.30 + up * 0.10)
	loc[HEAD] = turn * Basis(Vector3.BACK, g * 0.92 - minf(g, 0.75) - up * 0.30)

func _chain(list: Array) -> void:
	for b in list:
		var p: int = PARENT[b]
		if p < 0:
			glob[b] = Transform3D(loc[b], rest[b] + root_off)
		else:
			glob[b] = glob[p] * Transform3D(loc[b], rest[b] - rest[p])

func step(dt: float) -> void:
	tick(dt)
	pose()

## Moves the clock only: cheap. pose() bends the bones when somebody looks (or shoots).
func tick(dt: float) -> void:
	_t += dt
	var k := 1.0 - exp(-dt * 5.0)
	_graze = lerpf(_graze, want_graze, 1.0 - exp(-dt * 2.6))
	_alert = lerpf(_alert, want_alert, k)
	_look = lerpf(_look, want_look, k)
	var fast := clampf((speed - 2.2) / 2.5, 0.0, 1.0)
	_run = lerpf(_run, fast, k)
	_amp = lerpf(_amp, clampf(speed / 0.5, 0.0, 1.0), 1.0 - exp(-dt * 8.0))
	_phase = fposmod(_phase + dt / _period(), 1.0)

func _period() -> float:
	var walk := clampf(1.15 * sqrt(leg) / maxf(speed / (leg * 1.1 + 0.2), 0.7), 0.35, 1.6)
	var run := clampf(0.52 * sqrt(maxf(leg, 0.12)) + 0.10, 0.22, 0.75)
	if roo:
		return clampf(0.40 + 0.10 * leg, 0.3, 0.6)
	return lerpf(walk, run, _run)

func pose() -> void:
	for i in 20:
		loc[i] = Basis.IDENTITY
	root_off = Vector3.ZERO
	if fall > 0.0:
		_fallen()
		return
	var ph := _phase * TAU
	var breath := sin(_t * 1.7) * 0.006 * h * (1.0 - _amp)
	root_off.y = breath * 0.3
	if roo:
		_hop(ph)
		return
	# a gallop rocks: the hips push while the chest rises, the back bends and stretches
	var g := _amp * _run
	root_off.y += g * 0.055 * h * sin(ph * 1.0 + 1.0) + _amp * (1.0 - _run) * 0.010 * h * sin(ph * 2.0)
	loc[ROOT] = Basis(Vector3.BACK, g * 0.075 * sin(ph + 2.4) - _graze * stoop)
	root_off.y -= _graze * stoop * 0.25 * h
	loc[HIPS] = Basis(Vector3.BACK, g * 0.14 * sin(ph + 0.4))
	loc[CHEST] = Basis(Vector3.BACK, -g * 0.07 * sin(ph + 0.4))
	var nod := _amp * (0.05 if _run < 0.5 else 0.10) * sin(ph * (2.0 if _run < 0.5 else 1.0) + 1.0)
	_neck(_graze * graze_t + _run * 0.16 + nod, _alert, _look * (1.0 - _graze * 0.7))
	var tail := sin(_t * 3.1) * 0.10 + _run * 0.5 * (1.0 if float(info.paw) < 1.0 else 0.9)
	loc[TAIL1] = Basis(Vector3.UP, sin(_t * 2.3) * 0.22 * (1.0 - _run)) * Basis(Vector3.BACK, -tail - _alert * 0.3)
	loc[TAIL2] = Basis(Vector3.UP, sin(_t * 2.3 - 0.8) * 0.25) * Basis(Vector3.BACK, -tail * 0.4)
	_chain([0, 1, 2, 3, 4, 5, 6, 7])
	var per := _period()
	for i in 4:
		var duty := lerpf(0.64, 0.30, _run)
		var p := fposmod(_phase + lerpf(WALK[i], RUN[i], 1.0 if _run > 0.5 else 0.0), 1.0)
		var reach := minf(speed * per * duty, leg * lerpf(0.95, 1.30, _run)) * _amp
		var x := 0.0
		var y := 0.0
		var curl := 0.0
		if p < duty:
			x = reach * (0.5 - p / duty)
			curl = -0.35 * smoothstep(0.7, 1.0, p / duty) * _amp
		else:
			var s := (p - duty) / (1.0 - duty)
			x = reach * (-0.5 + smoothstep(0.0, 1.0, s))
			y = sin(s * PI) * leg * lerpf(0.16, 0.34, _run) * _amp
			curl = -(1.15 if i < 2 else 0.8) * sin(s * PI) * _amp
		_leg(i, feet[i] + Vector3(x, y, 0.0), curl)

## Two bones and a foot: puts the foot at `to`, turned by `curl`, and bends knee and elbow the way they were made.
func _leg(i: int, to: Vector3, curl: float) -> void:
	var a: int = LEGS[i]
	var par := glob[PARENT[a]]
	var ja := par * (rest[a] - rest[PARENT[a]])
	var foot := Basis(Vector3.BACK, curl)
	var jc := to - foot * (feet[i] - rest[a + 2])
	var u := Vector2(rest[a + 1].x - rest[a].x, rest[a + 1].y - rest[a].y)
	var l := Vector2(rest[a + 2].x - rest[a + 1].x, rest[a + 2].y - rest[a + 1].y)
	var whole := u + l
	var d := Vector2(jc.x - ja.x, jc.y - ja.y)
	var lu := u.length()
	var ll := l.length()
	var dist := clampf(d.length(), absf(lu - ll) + 0.004, (lu + ll) * 0.998)
	var bend := signf(whole.cross(u))
	var ca := clampf((lu * lu + dist * dist - ll * ll) / (2.0 * lu * dist), -1.0, 1.0)
	var ang := d.angle() + bend * acos(ca)
	var b := Vector2(ja.x, ja.y) + Vector2.from_angle(ang) * lu
	var c := Vector2(ja.x, ja.y) + d.normalized() * dist
	var ra := ang - u.angle()
	var rb := (c - b).angle() - l.angle()
	var ga := Basis(Vector3.BACK, ra)
	var gb := Basis(Vector3.BACK, rb)
	loc[a] = par.basis.inverse() * ga
	loc[a + 1] = ga.inverse() * gb
	loc[a + 2] = gb.inverse() * foot
	_chain([a, a + 1, a + 2])

## A kangaroo: both hind feet together, the tail as a counterweight. Slow = small hops, bent over when it feeds.
func _hop(ph: float) -> void:
	var air := maxf(sin(ph), 0.0)
	var a := _amp
	root_off.y += a * air * h * lerpf(0.10, 0.30, _run)
	loc[ROOT] = Basis(Vector3.BACK, -a * lerpf(0.25, 0.55, _run) - _graze * 0.75 + _alert * 0.12 + a * 0.12 * sin(ph + 0.8))
	root_off.y -= _graze * 0.12 * h
	_neck(_graze * graze_t * 0.45 - a * 0.35, _alert * 0.4 + a * 0.2, _look)
	loc[TAIL1] = Basis(Vector3.BACK, _graze * 0.55 + a * (0.25 - 0.45 * sin(ph - 0.4)))
	loc[TAIL2] = Basis(Vector3.BACK, a * (0.35 - 0.35 * sin(ph - 1.0)))
	for i in 2:
		var b: int = LEGS[i]
		loc[b] = Basis(Vector3.BACK, _graze * 0.35 + a * 0.35)
		loc[b + 1] = Basis(Vector3.BACK, _graze * 0.25 + a * 0.3)
	_chain([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13])
	var y := a * air * h * lerpf(0.10, 0.34, _run)
	var x := a * lerpf(0.10, 0.45, _run) * leg * cos(ph)
	if ph > PI:
		y = 0.0
	for i in [2, 3]:
		_leg(i, feet[i] + Vector3(x, y, 0.0), -a * 0.6 * air)

func _fallen() -> void:
	var f := smoothstep(0.0, 1.0, fall)
	var fold := sin(clampf(fall * 1.6, 0.0, 1.0) * PI) * 0.5
	_neck(0.25 * f + fold * 0.5, 0.15 * f, side * 0.25 * f)
	loc[TAIL1] = Basis(Vector3.BACK, 0.25 * f)
	loc[ROOT] = Basis(Vector3.BACK, -fold * 0.12)
	for i in 4:
		var b: int = LEGS[i]
		var k := (0.30 if i < 2 else 0.18) * f + fold * 0.9
		loc[b] = Basis(Vector3.BACK, k * (0.8 if i < 2 else 0.7) + 0.10 * f * (i % 2))
		loc[b + 1] = Basis(Vector3.BACK, -k * 1.6 if i < 2 else -k * 1.3)
		loc[b + 2] = Basis(Vector3.BACK, -k * 0.8 if i < 2 else k * 0.8)
	root_off.y -= fold * leg * 0.35 * (1.0 - f)
	_chain(range(20))

## Body space -> the place where it stands (used by the view and by the bullet alike).
func place(at: Vector3, yaw: float, pitch: float) -> Transform3D:
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, pitch)
	var t := Transform3D(b, at)
	if fall > 0.0:
		var f := smoothstep(0.25, 1.0, fall)
		f *= f
		var ang := f * PI * 0.5 * side
		var mid := Vector3(0, rest[0].y, 0)
		var lie := Vector3(0, lerpf(mid.y, half * 0.92, f), 0)
		t = t * Transform3D(Basis(Vector3.RIGHT, ang), lie - Basis(Vector3.RIGHT, ang) * mid)
	return t

# ------------------------------------------------ what a bullet meets

## A bone's place now, as "resting body point -> body point now".
func moved(bone: int) -> Transform3D:
	return glob[bone] * Transform3D(Basis.IDENTITY, -rest[bone])

## The straight line p -> p + d (body space, d any length). Returns {} for a miss, else
## {t: where it enters (0..1 of d), bone, organs: [names in the order it passes], organ: the one that counts}.
func strike(p: Vector3, d: Vector3, order: Array) -> Dictionary:
	var best := INF
	var bone := -1
	var neck := false
	for s in info.hit:
		var b := int(s[1])
		var inv := moved(b).affine_inverse()
		var t := INF
		if int(s[0]) == 0:
			t = _ellipsoid(inv * p, inv.basis * d, Vector3(s[2], s[3], s[4]), Vector3(s[5], s[6], s[7]), s[8])
		else:
			t = _cone(inv * p, inv.basis * d, Vector3(s[2], s[3], s[4]), Vector3(s[5], s[6], s[7]), s[8], s[9], s[10])
			if t < INF and (b == NECK1 or b == NECK2) and _cone(inv * p, inv.basis * d, Vector3(s[2], s[3], s[4]), Vector3(s[5], s[6], s[7]), s[8] * 0.24, s[9] * 0.30, 1.0) < INF:
				neck = true
		if t < best:
			best = t
			bone = b
	if bone < 0 or best > 1.0:
		return {}
	var met := {}
	if neck:
		met["spine"] = best
	for k in info.organs:
		var o: Array = info.organs[k]
		var inv := moved(int(o[3])).affine_inverse()
		var t := _ellipsoid(inv * p, inv.basis * d, v3(o[0]), v3(o[1]), o[2])
		if t < INF:
			var n := _organ(k)
			met[n] = minf(met.get(n, INF), t)
	var inv := moved(ROOT).affine_inverse()
	var sp: Array = info.spine
	for i in sp.size() - 1:
		var t := _cone(inv * p, inv.basis * d, v3(sp[i]), v3(sp[i + 1]), 0.024 * h, 0.024 * h, 1.0)
		if t < INF:
			met["spine"] = minf(met.get("spine", INF), t)
	var names: Array = met.keys()
	names.sort_custom(func(a, b): return met[a] < met[b])
	var organ := "muscle"
	for o in order:
		if met.has(o):
			organ = o
			break
	return {"t": best, "bone": bone, "organs": names, "organ": organ, "depth": met}

static func _organ(k: String) -> String:
	if k.begins_with("lung"):
		return "lungs"
	if k.begins_with("kidney"):
		return "kidneys"
	return k

static func _ellipsoid(p: Vector3, d: Vector3, c: Vector3, r: Vector3, turn: float) -> float:
	var b := Basis(Vector3.BACK, -turn)
	var o := (b * (p - c)) / r
	var v := (b * d) / r
	var a := v.dot(v)
	var hb := o.dot(v)
	var q := hb * hb - a * (o.dot(o) - 1.0)
	if q < 0.0 or a < 1e-12:
		return INF
	var t := (-hb - sqrt(q)) / a
	return t if t >= 0.0 else INF

static func _cone(p: Vector3, d: Vector3, a: Vector3, b: Vector3, ra: float, rb: float, zs: float) -> float:
	# flat limbs: stretch z until they are round
	var k := Vector3(1, 1, 1.0 / maxf(zs, 0.2))
	var mz := (a.z + b.z) * 0.5
	p = (p - Vector3(0, 0, mz)) * k
	d = d * k
	a = (a - Vector3(0, 0, mz)) * k
	b = (b - Vector3(0, 0, mz)) * k
	var w := b - a
	var r := p - a
	var dd := d.dot(d)
	var ww := maxf(w.dot(w), 1e-9)
	var dw := d.dot(w)
	var den := dd * ww - dw * dw
	var s := 0.0
	if den > 1e-12:
		s = clampf((dd * w.dot(r) - dw * d.dot(r)) / den, 0.0, 1.0)
	var t := (a + w * s - p).dot(d) / dd
	s = clampf((p + d * t - a).dot(w) / ww, 0.0, 1.0)
	t = (a + w * s - p).dot(d) / dd
	var gap := (p + d * t - a - w * s).length_squared()
	var rad := lerpf(ra, rb, s)
	if gap > rad * rad:
		return INF
	t -= sqrt((rad * rad - gap) / dd)
	return t if t >= 0.0 else INF

func organ_at(k: String) -> Vector3:
	var o: Array = info.organs[k]
	return moved(int(o[3])) * v3(o[0])
