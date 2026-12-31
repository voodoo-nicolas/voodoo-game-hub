extends RefCounted

## TechWars: one battlefield, made from a seed. Everything solid is an upright box (a = low corner, b = high corner);
## the 3D world dresses each box by its kind. Also: what stands where (for the rules), and the way to the player for
## robots that cannot see them (a flow field over 4 m squares). No nodes.

const HALF := 110.0
const CELL := 4.0
const N := 55
const STEP := 0.7                # what a suit steps over without jumping

var zone := 0
var boxes: Array = []            # {a, b, k, s}: k = tower low wall crate tank stack rock block pylon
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
const SHUT := 100000

func _init(p_zone: int, seed_: int, open_middle: bool) -> void:
	zone = p_zone
	rng.seed = seed_ * 7919 + p_zone * 101 + 5
	_blocks(open_middle)
	_index()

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
	for i in boxes.size():
		var b: Dictionary = boxes[i]
		for z in range(maxi(0, int((b.a.z + HALF) / CELL)), mini(N - 1, int((b.b.z + HALF) / CELL)) + 1):
			for x in range(maxi(0, int((b.a.x + HALF) / CELL)), mini(N - 1, int((b.b.x + HALF) / CELL)) + 1):
				_in[z * N + x].append(i)
		if b.a.y > 5.0:
			continue
		for z in range(maxi(0, int((b.a.z - 1.2 + HALF) / CELL)), mini(N - 1, int((b.b.z + 1.2 + HALF) / CELL)) + 1):
			for x in range(maxi(0, int((b.a.x - 1.2 + HALF) / CELL)), mini(N - 1, int((b.b.x + 1.2 + HALF) / CELL)) + 1):
				var m := middle_of(z * N + x)
				if m.x > b.a.x - 1.4 and m.x < b.b.x + 1.4 and m.z > b.a.z - 1.4 and m.z < b.b.z + 1.4:
					_shut[z * N + x] = 1
	for i in N:                                       # the rim
		for c in [i, (N - 1) * N + i, i * N, i * N + N - 1]:
			_shut[c] = 1
	_any.resize(N * N)
	_blank.resize(N * N)
	_lim.clear()
	for i in N * N:
		_any[i] = 0 if _in[i].is_empty() else 1
		_blank[i] = SHUT if _shut[i] == 1 else 99999
	_next.resize(N * N)
	flow = _blank.duplicate()
	for b in boxes:
		_lim.append_array(PackedFloat32Array([b.a.x, b.a.y, b.a.z, b.b.x, b.b.y, b.b.z]))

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
	var top := 0.0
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
