extends RefCounted

## TechWars: one battlefield, made from a seed. Everything solid is an upright box (a = low corner, b = high corner);
## the 3D world dresses each box by its kind. Also: what stands where (for the rules), and the way to the player for
## robots that cannot see them (a flow field over 4 m squares). No nodes.
## The field is not for ever: boxes have hp; topple() lays a house down as rubble, a bridge falls into the canal, a post
## (lamp or tree) becomes a log. What fell is kept in `fell`, in order, so that a saved fight finds the same ruins.

const HALF := 110.0
const CELL := 4.0
const N := 55
const STEP := 0.7                # what a suit steps over without jumping

var zone := 0
const DEEP := -2.5               # the bottom of the canal
const BANK := 5.0                # half as wide as the canal

var canal := 999.0               # z of its middle line; 999 = there is none
var hot := false                 # it is not water
var posts: Array = []            # {p, k: lamp / tree / mast, h, yaw, hp, down}: lamps and trees along the streets
var fell: Array = []             # [what "b"ox or "p"ost, number, dx, dz]
var boxes: Array = []            # {a, b, k, s, hp, max, gone}: k = tower low wall crate tank stack rock block pylon beam bridge rubble log
var cars: Array = []             # {p, yaw, k, flat}: no obstacle, they get crushed
var rng := RandomNumberGenerator.new()
var _in: Array = []              # square -> boxes that touch it
var _shut := PackedByteArray()   # square -> 1 when a robot cannot walk there
var flow := PackedInt32Array()   # square -> steps to the target (big = no way)
var _next := PackedInt32Array()  # the way being worked out; shut squares hold SHUT
var _blank := PackedInt32Array()
var _q := PackedInt32Array()
var _i := 0
var _any := PackedByteArray()    # square -> 1 when a box touches it
var _lim := PackedFloat32Array() # the six sides of every box
var _post_at := {}               # square -> numbers of the posts in it
const SHUT := 100000

func _init(p_zone: int, seed_: int, open_middle: bool) -> void:
	zone = p_zone
	rng.seed = seed_ * 7919 + p_zone * 101 + 5
	_blocks(open_middle)
	_water()
	_overpass()
	for b in boxes:
		b.hp = strength(b)
		b.max = b.hp
		b.gone = false
	_posts()
	_index()

## How much a box takes before it comes down.
static func strength(b: Dictionary) -> float:
	var s: Vector3 = b.b - b.a
	match str(b.k):
		"tower":
			return 250.0 + 6.0 * s.y
		"block":
			return 380.0 + 7.0 * s.y
		"stack":
			return 280.0
		"low":
			return 340.0
		"rock":
			return 260.0 + 9.0 * s.y
		"tank":
			return 130.0
		"bridge":
			return 240.0
		"pylon":
			return 150.0
		"wall", "crate":
			return 110.0 + 8.0 * s.y
		"beam":
			return 200.0
		"road":
			return 210.0
		"pillar":
			return 120.0
	return 1e9

## A canal along a street in most places, with three bridges over it.
func _water() -> void:
	if rng.randf() > [0.6, 1.0, 0.6, 0.55, 0.6][zone]:
		return
	canal = 36.0 if rng.randf() < 0.5 else -36.0
	hot = zone in [2, 4]
	for i in boxes.size():                             # nothing stands in it
		var b: Dictionary = boxes[i]
		if b.b.z > canal - BANK - 1.0 and b.a.z < canal + BANK + 1.0 and b.a.y < 5.0:
			if (b.a.z + b.b.z) * 0.5 < canal:
				b.b.z = minf(b.b.z, canal - BANK - 1.0)
			else:
				b.a.z = maxf(b.a.z, canal + BANK + 1.0)
	boxes = boxes.filter(func(b): return b.b.z - b.a.z > 0.8)
	for x in [-72.0, 0.0, 72.0]:
		boxes.append({"a": Vector3(x - 5.0, -0.9, canal - BANK - 0.6), "b": Vector3(x + 5.0, 0.12, canal + BANK + 0.6), "k": "bridge", "s": int(x) + 100})
	cars = cars.filter(func(c): return absf(c.p.z - canal) > BANK + 1.5)

## In the cities an old high road crosses the field: ramps at its ends (jets help), gaps in it, pillars you can shoot away.
func _overpass() -> void:
	if not (zone in [0, 1, 4]) or rng.randf() > [0.75, 0.6, 0, 0, 0.7][zone]:
		return
	var z := 0.0 if zone != 0 else (36.0 if canal == -36.0 else -36.0)
	var gap := rng.randi() % 9
	for i in 9:
		var x := -81.0 + i * 18.0
		if i == gap or i == (gap + 4) % 9 and rng.randf() < 0.5:
			continue
		var a := Vector3(x - 9.0, 8.6, z - 4.4)
		var b := Vector3(x + 9.0, 9.7, z + 4.4)
		var hits := false
		for q in boxes:
			hits = hits or q.b.x > a.x and q.a.x < b.x and q.b.z > a.z and q.a.z < b.z and q.b.y > 0.5
		if hits:
			continue
		boxes.append({"a": a, "b": b, "k": "road", "s": i * 13 + 5})
		for e in [-1, 1]:
			boxes.append({"a": Vector3(x + e * 7.2 - 0.8, 0, z - 0.8), "b": Vector3(x + e * 7.2 + 0.8, 8.6, z + 0.8), "k": "pillar", "s": i * 13 + 6 + e})

func in_canal(x: float, z: float) -> bool:
	return absf(z - canal) < BANK and absf(x) < HALF

## Lamps and trees at the edge of the streets.
func _posts() -> void:
	var kinds: Array = [["lamp", "lamp", "tree"], ["lamp"], ["tree", "mast"], ["tree", "tree", "mast"], ["lamp"]][zone]
	for ix in range(-3, 4):
		for iz in range(-3, 3):
			for turn in 2:                               # along a street that runs in z, and one that runs in x
				if rng.randf() < 0.22:
					continue
				var side := 1.0 if rng.randf() < 0.5 else -1.0
				var u := (iz + 0.5) * 36.0 + rng.randf_range(-13.0, 13.0)
				var p := Vector3(ix * 36.0 + side * 6.4, 0, u) if turn == 0 else Vector3(u, 0, ix * 36.0 + side * 6.4)
				if absf(p.x) > HALF - 7.0 or absf(p.z) > HALF - 7.0 or p.distance_to(Vector3(0, 0, 80)) < 9.0 or absf(p.z - canal) < BANK + 0.8:
					continue
				var shut := false
				for b in boxes:
					shut = shut or p.x > b.a.x - 1.0 and p.x < b.b.x + 1.0 and p.z > b.a.z - 1.0 and p.z < b.b.z + 1.0 and b.a.y < 9.0
				if shut:
					continue
				var k: String = kinds[rng.randi() % kinds.size()]
				posts.append({"p": p, "k": k, "h": rng.randf_range(7.0, 10.5) if k == "tree" else 8.6, "yaw": (atan2(-side, 0.0) if turn == 0 else (PI if side > 0.0 else 0.0)), "hp": 28.0 if k != "tree" else 40.0, "down": false})

func _add(k: String, x: float, z: float, w: float, d: float, h: float, y: float = 0.0) -> void:
	boxes.append({"a": Vector3(x - w * 0.5, y, z - d * 0.5), "b": Vector3(x + w * 0.5, y + h, z + d * 0.5), "k": k, "s": rng.randi() % 10000})

## Six by six city blocks of 36 m with 12 m streets between them. The start (0, 80) and, for the big fights, the middle stay open.
func _blocks(open_middle: bool) -> void:
	for ix in range(-3, 3):
		for iz in range(-3, 3):
			var c := Vector2((ix + 0.5) * 36.0, (iz + 0.5) * 36.0)
			if c.distance_to(Vector2(0, 80)) < 22.0:
				continue
			var clear := 44.0 if open_middle else 20.0
			if c.length() < clear:
				if open_middle and rng.randf() < 0.75:
					_add(["wall", "crate", "crate", "tank", "rock", "block"][zone + 1 if zone < 5 else 0], c.x + rng.randf_range(-6, 6), c.y + rng.randf_range(-6, 6), rng.randf_range(4, 7), rng.randf_range(3, 5), rng.randf_range(2.5, 4.5))
				continue
			match zone:
				0:
					_city(c)
				1:
					_harbor(c)
				2:
					_refinery(c)
				3:
					_ice(c)
				_:
					_foundry(c)
	for i in 34:
		var lane := (rng.randi_range(-2, 2)) * 36.0 + rng.randf_range(-3.5, 3.5)
		var along := rng.randf_range(-95, 95)
		var side := rng.randf() < 0.5
		var p := Vector3(lane, 0, along) if side else Vector3(along, 0, lane)
		if p.distance_to(Vector3(0, 0, 80)) < 9.0 or p.length() < 7.0:
			continue
		cars.append({"p": p, "yaw": (0.0 if side else PI * 0.5) + rng.randf_range(-0.5, 0.5), "k": rng.randi() % 3, "flat": false})

func _city(c: Vector2) -> void:
	var r := rng.randf()
	if r < 0.50:
		_add("tower", c.x, c.y, rng.randf_range(15, 22), rng.randf_range(15, 22), rng.randf_range(14, 40))
	elif r < 0.75:
		for s in [-1, 1]:
			_add("tower", c.x + s * 6.2, c.y + rng.randf_range(-3, 3), 9.0, rng.randf_range(12, 20), rng.randf_range(8, 24))
	elif r < 0.9:
		_ruin(c)
	else:
		for i in 4:
			_add("crate", c.x + rng.randf_range(-9, 9), c.y + rng.randf_range(-9, 9), rng.randf_range(2.5, 5), rng.randf_range(2.5, 5), rng.randf_range(1.8, 3.6))

## What is left of a house: broken walls to hide behind.
func _ruin(c: Vector2) -> void:
	for s in [-1, 1]:
		_add("wall", c.x + s * 9.0, c.y + rng.randf_range(-3, 3), 1.2, rng.randf_range(8, 15), rng.randf_range(3, 8))
		_add("wall", c.x + rng.randf_range(-3, 3), c.y + s * 9.0, rng.randf_range(6, 12), 1.2, rng.randf_range(3, 8))
	_add("low", c.x, c.y, 6, 6, 2.6)

func _harbor(c: Vector2) -> void:
	var r := rng.randf()
	if r < 0.62:
		for row in 3:
			if rng.randf() < 0.85:
				var n := rng.randi_range(1, 3)
				_add("crate", c.x + rng.randf_range(-2, 2), c.y - 8.0 + row * 8.0, 12.2, 2.9, 2.9 * n)
	elif r < 0.85:
		_add("low", c.x, c.y, rng.randf_range(17, 23), rng.randf_range(13, 20), rng.randf_range(7, 11))
	else:
		for s in [-1, 1]:
			for t in [-1, 1]:
				_add("pylon", c.x + s * 7.0, c.y + t * 7.0, 1.8, 1.8, 24.0)
		_add("beam", c.x, c.y, 34.0, 4.0, 3.0, 24.0)

func _refinery(c: Vector2) -> void:
	var r := rng.randf()
	if r < 0.45:
		for s in [-1, 1]:
			var w := rng.randf_range(8, 11)
			_add("tank", c.x + s * 6.6, c.y + rng.randf_range(-5, 5), w, w, rng.randf_range(7, 13))
	elif r < 0.65:
		_add("stack", c.x + 5, c.y - 4, 5, 5, rng.randf_range(28, 46))
		_add("low", c.x - 5, c.y + 3, 8, 12, 6)
	elif r < 0.88:
		_add("low", c.x, c.y, rng.randf_range(12, 20), rng.randf_range(12, 20), rng.randf_range(6, 13))
	else:
		_ruin(c)

func _ice(c: Vector2) -> void:
	var r := rng.randf()
	if r < 0.5:
		for i in rng.randi_range(2, 4):
			var w := rng.randf_range(4, 10)
			_add("rock", c.x + rng.randf_range(-9, 9), c.y + rng.randf_range(-9, 9), w, w * rng.randf_range(0.7, 1.2), rng.randf_range(3.5, 13))
	elif r < 0.75:
		_add("low", c.x, c.y, rng.randf_range(12, 18), rng.randf_range(10, 14), rng.randf_range(4, 6))
		_add("low", c.x, c.y, 5, 5, 4, 5.0)
	elif r < 0.9:
		_ruin(c)
	else:
		_add("pylon", c.x, c.y, 2.4, 2.4, 30)

func _foundry(c: Vector2) -> void:
	var r := rng.randf()
	if r < 0.45:
		_add("block", c.x, c.y, rng.randf_range(14, 22), rng.randf_range(14, 22), rng.randf_range(10, 30))
	elif r < 0.7:
		for s in [-1, 1]:
			for t in [-1, 1]:
				_add("block", c.x + s * 7.0, c.y + t * 7.0, 5.0, 5.0, rng.randf_range(4, 16))
	elif r < 0.85:
		_add("stack", c.x, c.y, 7, 7, rng.randf_range(24, 40))
	else:
		for i in 3:
			_add("block", c.x, c.y - 8.0 + i * 8.0, 14, 2.2, 3.4)

# ------------------------------------------------ who is where

static func cell_of(x: float, z: float) -> int:
	return clampi(int((x + HALF) / CELL), 0, N - 1) + clampi(int((z + HALF) / CELL), 0, N - 1) * N

static func middle_of(c: int) -> Vector3:
	return Vector3((c % N + 0.5) * CELL - HALF, 0, (c / N + 0.5) * CELL - HALF)

func _index() -> void:
	_in.resize(N * N)
	_shut.resize(N * N)
	flow.resize(N * N)
	for i in N * N:
		_in[i] = PackedInt32Array()
	_any.resize(N * N)
	_blank.resize(N * N)
	_lim.clear()
	for i in boxes.size():
		_put(i)
	for c in N * N:
		_judge(c)
	_next.resize(N * N)
	flow = _blank.duplicate()
	_post_at.clear()
	for i in posts.size():
		var c := cell_of(posts[i].p.x, posts[i].p.z)
		if not _post_at.has(c):
			_post_at[c] = []
		_post_at[c].append(i)

func _cells(b: Dictionary, more: float) -> Array:
	var out := []
	for z in range(maxi(0, int((b.a.z - more + HALF) / CELL)), mini(N - 1, int((b.b.z + more + HALF) / CELL)) + 1):
		for x in range(maxi(0, int((b.a.x - more + HALF) / CELL)), mini(N - 1, int((b.b.x + more + HALF) / CELL)) + 1):
			out.append(z * N + x)
	return out

func _put(i: int) -> void:
	var b: Dictionary = boxes[i]
	_lim.append_array(PackedFloat32Array([b.a.x, b.a.y, b.a.z, b.b.x, b.b.y, b.b.z]))
	for c in _cells(b, 0.0):
		_in[c].append(i)

## Can a robot walk on square c?
func _judge(c: int) -> void:
	var x := c % N
	var z := c / N
	var m := middle_of(c)
	var shut := x == 0 or z == 0 or x == N - 1 or z == N - 1
	var over := false                                 # a bridge
	if not shut:
		for oz in [-1, 0, 1]:
			for ox in [-1, 0, 1]:
				for i in _in[c + ox + oz * N]:
					var b: Dictionary = boxes[i]
					var on: bool = m.x > b.a.x - 1.4 and m.x < b.b.x + 1.4 and m.z > b.a.z - 1.4 and m.z < b.b.z + 1.4
					if b.k == "bridge":
						over = over or on and m.x > b.a.x + 1.0 and m.x < b.b.x - 1.0
					elif on and b.a.y <= 5.0:
						shut = true
	if not shut and absf(m.z - canal) < BANK + 1.4 and not over:
		shut = true
	_shut[c] = 1 if shut else 0
	_any[c] = 0 if _in[c].is_empty() else 1
	_blank[c] = SHUT if shut else 99999

## Box i is not there any more.
func _take(i: int) -> void:
	var b: Dictionary = boxes[i]
	b.gone = true
	for c in _cells(b, 0.0):
		var l: PackedInt32Array = _in[c]
		var at := l.find(i)
		if at >= 0:
			l.remove_at(at)
			_in[c] = l
	for c in _cells(b, 6.0):
		_judge(c)

func _new(a: Vector3, b: Vector3, k: String, s: int) -> int:
	boxes.append({"a": a, "b": b, "k": k, "s": s, "hp": 1e9, "max": 1e9, "gone": false})
	_put(boxes.size() - 1)
	for c in _cells(boxes[-1], 6.0):
		_judge(c)
	return boxes.size() - 1

## The way a house falls: along x or z, whichever the push is closer to.
static func lean(d: Vector3) -> Vector3:
	return Vector3(signf(d.x), 0, 0) if absf(d.x) > absf(d.z) else Vector3(0, 0, signf(d.z) if d.z != 0.0 else 1.0)

## What lies there when box i has fallen towards d (one of the four ways): {a, b} of the long heap, or {} when it sinks into itself.
func heap_of(i: int, d: Vector3) -> Dictionary:
	var b: Dictionary = boxes[i]
	var s: Vector3 = b.b - b.a
	if s.y < 9.0 or b.k in ["bridge", "beam", "rock", "pillar"] or b.a.y > 2.0:
		return {}
	var long := minf(s.y * 0.72, 26.0)
	var a := Vector3(b.a.x, 0, b.a.z)
	var c := Vector3(b.b.x, 1.7, b.b.z)
	if d.x > 0.0:
		a.x = b.b.x
		c.x = b.b.x + long
	elif d.x < 0.0:
		c.x = b.a.x
		a.x = b.a.x - long
	elif d.z > 0.0:
		a.z = b.b.z
		c.z = b.b.z + long
	else:
		c.z = b.a.z
		a.z = b.a.z - long
	if d.x != 0.0:                                    # a little narrower than the house
		a.z += s.z * 0.12
		c.z -= s.z * 0.12
	else:
		a.x += s.x * 0.12
		c.x -= s.x * 0.12
	var m := HALF - 8.0
	a.x = clampf(a.x, -m, m)
	a.z = clampf(a.z, -m, m)
	c.x = clampf(c.x, -m, m)
	c.z = clampf(c.z, -m, m)
	if absf(canal) < HALF and a.z < canal + BANK + 1.0 and c.z > canal - BANK - 1.0:      # it stops at the water
		if (b.a.z + b.b.z) * 0.5 < canal:
			c.z = minf(c.z, canal - BANK - 1.0)
		else:
			a.z = maxf(a.z, canal + BANK + 1.0)
	return {"a": a, "b": c} if c.x - a.x > 1.5 and c.z - a.z > 1.5 else {}

## Box i comes down towards d; the new boxes that lie there instead.
func topple(i: int, d: Vector3) -> Array:
	var b: Dictionary = boxes[i]
	if b.gone:
		return []
	fell.append(["b", i, int(d.x), int(d.z)])
	var heap := heap_of(i, d)
	_take(i)
	var out := []
	if b.k == "road":                                       # the slab lies in the street, broken in two
		out.append(_new(Vector3(b.a.x + 0.8, 0, b.a.z + 0.6), Vector3(b.a.x + 8.2, 1.2, b.b.z - 0.6), "rubble", int(b.s)))
		out.append(_new(Vector3(b.b.x - 7.6, 0, b.a.z + 0.2), Vector3(b.b.x - 0.6, 1.6, b.b.z - 1.0), "rubble", int(b.s) + 3))
		return out
	if b.k in ["bridge", "pillar"] or b.a.y > 2.0:
		return out
	var s: Vector3 = b.b - b.a
	if s.y > 3.0 and s.x > 2.5 and s.z > 2.5:              # the stump
		var low := 1.5 if s.y < 9.0 else 2.3
		out.append(_new(Vector3(b.a.x + s.x * 0.06, 0, b.a.z + s.z * 0.06), Vector3(b.b.x - s.x * 0.06, low, b.b.z - s.z * 0.06), "rubble", int(b.s)))
	if not heap.is_empty():
		out.append(_new(heap.a, heap.b, "rubble", int(b.s) + 7))
	return out

## Post i falls towards d (any way); it lies as a log along x or z.
func fell_post(i: int, d: Vector3) -> int:
	var p: Dictionary = posts[i]
	if p.down:
		return -1
	p.down = true
	p["d"] = lean(d)
	fell.append(["p", i, int(signf(d.x)) if absf(d.x) > absf(d.z) else 0, int(signf(d.z)) if absf(d.x) <= absf(d.z) else 0])
	var way_ := lean(d)
	var to: Vector3 = p.p + way_ * float(p.h)
	var a := Vector3(minf(p.p.x, to.x), 0, minf(p.p.z, to.z)) - Vector3(absf(way_.z), 0, absf(way_.x)) * 0.45
	var b := Vector3(maxf(p.p.x, to.x), 0.62, maxf(p.p.z, to.z)) + Vector3(absf(way_.z), 0, absf(way_.x)) * 0.45
	if in_canal(to.x, to.z) or absf(to.x) > HALF - 6.0 or absf(to.z) > HALF - 6.0:
		return -1
	return _new(a, b, "log", i)

## The post a point is in, or -1.
func post_at(p: Vector3, r: float = 0.55) -> int:
	if p.y > 10.5 or absf(p.x) >= HALF or absf(p.z) >= HALF:
		return -1
	var c := cell_of(p.x, p.z)
	if not _post_at.has(c):
		return -1
	for i in _post_at[c]:
		var q: Dictionary = posts[i]
		if not q.down and p.y < q.h and Vector2(p.x - q.p.x, p.z - q.p.z).length() < r:
			return i
	return -1

## A saved fight: everything that had come down, once more.
func again(list: Array) -> void:
	for f in list:
		if not (f is Array) or f.size() < 4:
			continue
		var d := Vector3(float(f[2]), 0, float(f[3]))
		if str(f[0]) == "b" and int(f[1]) >= 0 and int(f[1]) < boxes.size():
			topple(int(f[1]), d)
		elif str(f[0]) == "p" and int(f[1]) >= 0 and int(f[1]) < posts.size():
			fell_post(int(f[1]), d)

## Boxes within r of p: [number, distance].
func near(p: Vector3, r: float) -> Array:
	var out := []
	var done := {}
	for c in _cells({"a": p, "b": p}, r):
		for i in _in[c]:
			if done.has(i):
				continue
			done[i] = true
			var b: Dictionary = boxes[i]
			var q := p.clamp(b.a, b.b)
			var d := q.distance_to(p)
			if d < r:
				out.append([i, d])
	return out

## Keeps something that walks out of the canal, except on a bridge.
func dry(was: Vector3, p: Vector3) -> Vector3:
	if absf(p.z - canal) >= BANK + 0.4 or floor_at(p.x, p.z, 0.5) > 0.0:
		return p
	if absf(was.z - canal) >= BANK + 0.4:
		p.z = canal + signf(was.z - canal) * (BANK + 0.4)
	elif floor_at(was.x, was.z, 0.5) > 0.0:          # on a bridge: not over its side
		p.x = was.x
	return p

func open_at(x: float, z: float) -> bool:
	return _shut[cell_of(x, z)] == 0

## The box this point is inside of, or -1.
func solid_at(p: Vector3) -> int:
	if absf(p.x) >= HALF or absf(p.z) >= HALF:
		return -1
	var c := cell_of(p.x, p.z)
	if _any[c] == 0:
		return -1
	for i in _in[c]:
		var k: int = i * 6
		if p.y < _lim[k + 4] and p.y > _lim[k + 1] and p.x > _lim[k] and p.x < _lim[k + 3] and p.z > _lim[k + 2] and p.z < _lim[k + 5]:
			return i
	return -1

## The highest thing to stand on under feet at height y.
func floor_at(x: float, z: float, y: float) -> float:
	var top := DEEP if absf(z - canal) < BANK and absf(x) < HALF else 0.0
	for i in _in[cell_of(x, z)]:
		var b: Dictionary = boxes[i]
		if b.b.y <= y + STEP and b.b.y > top and x > b.a.x and x < b.b.x and z > b.a.z and z < b.b.z:
			top = b.b.y
	return top

## Pushes a round body (radius r, height h) out of the walls and back from the rim.
func push_out(p: Vector3, r: float, h: float) -> Vector3:
	for turn in 2:
		for z in range(maxi(0, int((p.z - r + HALF) / CELL)), mini(N - 1, int((p.z + r + HALF) / CELL)) + 1):
			for x in range(maxi(0, int((p.x - r + HALF) / CELL)), mini(N - 1, int((p.x + r + HALF) / CELL)) + 1):
				for i in _in[z * N + x]:
					var b: Dictionary = boxes[i]
					if b.b.y <= p.y + STEP or b.a.y >= p.y + h:
						continue
					var nx := clampf(p.x, b.a.x, b.b.x)
					var nz := clampf(p.z, b.a.z, b.b.z)
					var dx := p.x - nx
					var dz := p.z - nz
					var d2 := dx * dx + dz * dz
					if d2 >= r * r:
						continue
					if d2 > 0.0001:
						var d := sqrt(d2)
						p.x = nx + dx / d * r
						p.z = nz + dz / d * r
					else:                             # its middle is inside: out by the nearest side
						var out := [p.x - b.a.x, b.b.x - p.x, p.z - b.a.z, b.b.z - p.z]
						var k := out.find(out.min())
						if k == 0:
							p.x = b.a.x - r
						elif k == 1:
							p.x = b.b.x + r
						elif k == 2:
							p.z = b.a.z - r
						else:
							p.z = b.b.z + r
	var m := HALF - 5.0
	p.x = clampf(p.x, -m, m)
	p.z = clampf(p.z, -m, m)
	return p

## How far a ray gets (metres along d, a unit vector) before a wall or the ground; `reach` when nothing stops it.
## Walks from square to square and only looks at the boxes standing there.
func ray(o: Vector3, d: Vector3, reach: float) -> float:
	var best := reach
	if d.y < -0.0001:
		best = minf(best, -o.y / d.y)
	var dx := d.x if absf(d.x) > 1e-6 else 1e-6
	var dy := d.y if absf(d.y) > 1e-6 else 1e-6
	var dz := d.z if absf(d.z) > 1e-6 else 1e-6
	var ix := 1.0 / dx
	var iy := 1.0 / dy
	var iz := 1.0 / dz
	var t := 0.0
	if absf(o.x) >= HALF or absf(o.z) >= HALF:       # comes from outside: up to the rim first
		var hx := (-signf(dx) * HALF - o.x) * ix if absf(o.x) >= HALF else 0.0
		var hz := (-signf(dz) * HALF - o.z) * iz if absf(o.z) >= HALF else 0.0
		t = maxf(hx, hz) + 0.001
		if t < 0.0 or t > best:
			return best
	var cx := int(floorf((o.x + d.x * t + HALF) / CELL))
	var cz := int(floorf((o.z + d.z * t + HALF) / CELL))
	var sx := 1 if dx > 0.0 else -1
	var sz := 1 if dz > 0.0 else -1
	var nx := ((cx + (1 if sx > 0 else 0)) * CELL - HALF - o.x) * ix
	var nz := ((cz + (1 if sz > 0 else 0)) * CELL - HALF - o.z) * iz
	var gx := absf(CELL * ix)
	var gz := absf(CELL * iz)
	while t < best and cx >= 0 and cz >= 0 and cx < N and cz < N:
		var c := cz * N + cx
		if _any[c] == 1:
			for i in _in[c]:
				var k: int = i * 6
				var x1 := (_lim[k] - o.x) * ix
				var x2 := (_lim[k + 3] - o.x) * ix
				var z1 := (_lim[k + 2] - o.z) * iz
				var z2 := (_lim[k + 5] - o.z) * iz
				var lo := maxf(minf(x1, x2), minf(z1, z2))
				var hi := minf(maxf(x1, x2), maxf(z1, z2))
				if hi < 0.0 or lo > hi or lo > best:
					continue
				var y1 := (_lim[k + 1] - o.y) * iy
				var y2 := (_lim[k + 4] - o.y) * iy
				lo = maxf(lo, minf(y1, y2))
				hi = minf(hi, maxf(y1, y2))
				if hi >= maxf(lo, 0.0) and lo < best and lo > 0.0:
					best = lo
		if nx < nz:
			t = nx
			nx += gx
			cx += sx
		else:
			t = nz
			nz += gz
			cz += sz
	return best

func sees(from: Vector3, to: Vector3) -> bool:
	var d := to - from
	var l := d.length()
	return l < 0.1 or ray(from, d / l, l) > l - 0.3

## Steps from every square to p, over open ground: all at once.
func aim_flow(p: Vector3) -> void:
	_next.fill(0)                                     # throws away a half-made one
	_q.clear()
	flow_step(p, N * N)

## The square p stands in; right against a wall (a shut square) the nearest open one on the same side, or the way there
## would lead to the other side of a thin wall.
func _doorstep(p: Vector3) -> int:
	var c := cell_of(p.x, p.z)
	if _shut[c] == 0:
		return c
	var best := 99.0
	var to := c
	for oz in range(-2, 3):
		for ox in range(-2, 3):
			var o: int = c + ox + oz * N
			if c % N + ox < 0 or c % N + ox >= N or o < 0 or o >= N * N or _shut[o] == 1:
				continue
			var m := middle_of(o)
			var d := Vector2(m.x - p.x, m.z - p.z).length()
			if d < best and sees(p + Vector3(0, 1.5, 0), m + Vector3(0, 1.5, 0)):
				best = d
				to = o
	return to

## The same, a few squares at a time (the rules call it every step); the new way counts when it is complete.
func flow_step(p: Vector3, some: int) -> void:
	if _q.is_empty():
		_next = _blank.duplicate()
		_i = 0
		var s := _doorstep(p)
		_next[s] = 0
		_q.append(s)
	var end := _i + some
	while _i < _q.size() and _i < end:
		var c := _q[_i]
		_i += 1
		var n := _next[c] + 1
		# the rim is shut, so no square here has a neighbour outside the map
		if _next[c - 1] == 99999:
			_next[c - 1] = n
			_q.append(c - 1)
		if _next[c + 1] == 99999:
			_next[c + 1] = n
			_q.append(c + 1)
		if _next[c - N] == 99999:
			_next[c - N] = n
			_q.append(c - N)
		if _next[c + N] == 99999:
			_next[c + N] = n
			_q.append(c + N)
	if _i >= _q.size():
		flow = _next
		_q.clear()

## The way to go from p, along the flow (zero when there is none).
func way(p: Vector3) -> Vector3:
	var c := cell_of(p.x, p.z)
	var best := flow[c] if _shut[c] == 0 else 99998
	var to := -1
	var x := c % N
	for oz in [-1, 0, 1]:
		for ox in [-1, 0, 1]:
			if (ox == 0 and oz == 0) or x + ox < 0 or x + ox >= N:
				continue
			var o: int = c + ox + oz * N
			if o < 0 or o >= N * N or flow[o] >= best:
				continue
			if ox != 0 and oz != 0 and (_shut[c + ox] == 1 or _shut[c + oz * N] == 1):
				continue                              # never across the corner of a wall
			best = flow[o]
			to = o
	if to < 0:
		return Vector3.ZERO
	var d := middle_of(to) - p
	d.y = 0.0
	return d.normalized()

## An open square about `far` metres from p, seen or not.
func open_spot(p: Vector3, near: float, far: float, r: RandomNumberGenerator) -> Vector3:
	var best := Vector3.ZERO
	for i in 60:
		var a := r.randf() * TAU
		var d := r.randf_range(near, far)
		var q := Vector3(p.x + cos(a) * d, 0, p.z + sin(a) * d)
		if absf(q.x) > HALF - 12.0 or absf(q.z) > HALF - 12.0 or not open_at(q.x, q.z):
			continue
		var c := cell_of(q.x, q.z)
		q = middle_of(c)                              # the middle of a square: never half inside a wall
		if flow[c] < 9999:
			return q
		best = q
	if best == Vector3.ZERO and not open_at(0, 0):       # nothing by chance: the first open square there is
		for c in N * N:
			if _shut[c] == 0 and flow[c] < 9999 and middle_of(c).distance_to(p) < far + 20.0:
				return middle_of(c)
	return best
