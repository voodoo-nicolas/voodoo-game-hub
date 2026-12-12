extends RefCounted

## Lot Escape engine: pure logic. cars[i] = {x, y, len, horiz}; car 0 is the player's car.
## A move = slide one car any distance along its axis; car 0 drives off through the exit.
## 2026-12-12 (owner): the lot is w x h (5..8 each, was always 6x6), some cells are off the lot or hold
## an obstacle (grass median, trash can, cone, pillar: `walls`), and the exit can be on any side
## (exit_side 0 right, 1 left, 2 bottom, 3 top) in any lane (a row for 0/1, a column for 2/3).

const Levels = preload("res://scripts/games/lot_escape/lot_escape_levels.gd")
const N := 6         # the old fixed size (kept for older callers; use w / h)
const EXIT_ROW := 2  # the old fixed exit row (kept for older callers; use exit_lane)
const OFF := 9       # wall type: not part of the lot

var w := N
var h := N
var exit_side := 0
var exit_lane := EXIT_ROW
var walls: Dictionary = {}   # Vector2i -> obstacle type
var cars: Array = []
var start_cars: Array = []
var level := 0
var par := 0
var moves := 0
var history: Array = []  # of [cars snapshot, moves]

static func level_count() -> int:
	return Levels.LEVELS.size()

func load_level(n: int) -> void:
	level = clampi(n, 1, level_count())
	var d: Array = Levels.LEVELS[level - 1]
	par = int(d[0])
	w = int(d[1])
	h = int(d[2])
	exit_side = int(d[3])
	exit_lane = int(d[4])
	start_cars = []
	for c in d[5]:
		start_cars.append({"x": int(c[0]), "y": int(c[1]), "len": int(c[2]), "horiz": int(c[3]) == 1})
	walls = {}
	for o in d[6]:
		walls[Vector2i(int(o[0]), int(o[1]))] = int(o[2])
	restart()

func restart() -> void:
	cars = _copy(start_cars)
	moves = 0
	history = []

## True for a cell cars can drive on (inside the lot, no obstacle).
func is_lot(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < w and p.y < h and walls.get(p, -1) != OFF

func open_cell(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < w and p.y < h and not walls.has(p)

## +1 if car 0 leaves by sliding forward (right / down), -1 if backward (left / up).
func exit_sign() -> int:
	return 1 if exit_side == 0 or exit_side == 2 else -1

func exit_horiz() -> bool:
	return exit_side <= 1

## The exit's cell just outside the lot.
func exit_cell() -> Vector2i:
	match exit_side:
		0: return Vector2i(w, exit_lane)
		1: return Vector2i(-1, exit_lane)
		2: return Vector2i(exit_lane, h)
	return Vector2i(exit_lane, -1)

## Car c sits in the exit lane, pointing along it.
func _in_exit_lane(c: Dictionary) -> bool:
	return c.horiz == exit_horiz() and (c.y if c.horiz else c.x) == exit_lane

func _copy(a: Array) -> Array:
	var r := []
	for c in a:
		r.append(c.duplicate())
	return r

func cells_of(c: Dictionary) -> Array:
	var r := []
	for i in c.len:
		r.append(Vector2i(c.x + i, c.y) if c.horiz else Vector2i(c.x, c.y + i))
	return r

func car_at(p: Vector2i) -> int:
	for i in cars.size():
		if cells_of(cars[i]).has(p):
			return i
	return -1

## How far car i can slide: [back, forward] in cells (car 0 gets one more step through the exit).
func slide_range(i: int) -> Vector2i:
	var c: Dictionary = cars[i]
	var dx := 1 if c.horiz else 0
	var dy := 0 if c.horiz else 1
	var exits := i == 0 and _in_exit_lane(c)
	var back := 0
	while true:
		var p := Vector2i(c.x - dx * (back + 1), c.y - dy * (back + 1))
		if p.x < 0 or p.y < 0:
			if exits and exit_sign() < 0:
				back += 1  # the exit: one more step takes it out
			break
		if not open_cell(p) or car_at(p) != -1:
			break
		back += 1
	var fwd := 0
	while true:
		var p := Vector2i(c.x + dx * (c.len + fwd), c.y + dy * (c.len + fwd))
		if p.x >= w or p.y >= h:
			if exits and exit_sign() > 0:
				fwd += 1
			break
		if not open_cell(p) or car_at(p) != -1:
			break
		fwd += 1
	return Vector2i(back, fwd)

## Slide car i by delta cells (negative = back). Returns true if it moved.
func slide(i: int, delta: int) -> bool:
	if delta == 0:
		return false
	var r := slide_range(i)
	if delta < 0 and -delta > r.x:
		return false
	if delta > 0 and delta > r.y:
		return false
	history.append([_copy(cars), moves])
	if cars[i].horiz:
		cars[i].x += delta
	else:
		cars[i].y += delta
	moves += 1
	return true

## True when nothing blocks the lane between car 0 and the exit.
func lane_clear() -> bool:
	var c: Dictionary = cars[0]
	if not _in_exit_lane(c):
		return false
	return slide_range(0)[1 if exit_sign() > 0 else 0] > 0 and _lane_free(c)

func _lane_free(c: Dictionary) -> bool:
	var d := Vector2i(1, 0) if c.horiz else Vector2i(0, 1)
	var p: Vector2i = Vector2i(c.x, c.y) + d * c.len if exit_sign() > 0 else Vector2i(c.x, c.y) - d
	if exit_sign() < 0:
		d = -d
	while p.x >= 0 and p.y >= 0 and p.x < w and p.y < h:
		if not open_cell(p) or car_at(p) != -1:
			return false
		p += d
	return true

## Drives car 0 out through the exit; returns the signed cells it travelled. Counts as a move if count.
func drive_out(count: bool) -> int:
	var r := slide_range(0)
	var steps := r.y if exit_sign() > 0 else -r.x
	history.append([_copy(cars), moves])
	if cars[0].horiz:
		cars[0].x += steps
	else:
		cars[0].y += steps
	if count:
		moves += 1
	return steps

## Solved once car 0 has left the lot.
func is_solved() -> bool:
	return _out(cars[0])

func _out(c: Dictionary) -> bool:
	if c.horiz:
		return c.x < 0 or c.x + c.len > w
	return c.y < 0 or c.y + c.len > h

func undo() -> bool:
	if history.is_empty():
		return false
	var h: Array = history.pop_back()
	cars = h[0]
	moves = h[1]
	return true

## Stars (gentler since 2026-12-01, owner): par + 1 or better = 3, within +50 % (at least
## 3 spare moves) = 2, else 1.
func stars() -> int:
	if moves <= par + 1:
		return 3
	if moves <= par + maxi(3, int(ceil(par * 0.5))):
		return 2
	return 1

## BFS min moves from the current position (cars slid any distance), for 💡 hints:
## returns [car index, delta] of the first move of an optimal solution, or [] if none.
## A state is each car's offset along its lane (PackedByteArray); 2026-12-12: rewritten on flat arrays
## so 8x8 lots answer fast on phones.
func hint() -> Array:
	var nc := cars.size()
	var fixed := PackedInt32Array()   # the coordinate across the lane
	var lens := PackedInt32Array()
	var hz: Array[bool] = []
	var start := PackedByteArray()
	start.resize(nc)
	for i in nc:
		var c: Dictionary = cars[i]
		hz.append(bool(c.horiz))
		lens.append(int(c.len))
		fixed.append(int(c.y) if c.horiz else int(c.x))
		start[i] = (int(c.x) if c.horiz else int(c.y)) + 1  # +1: the exit on the left / top is offset -1
	var base := PackedByteArray()      # 1 = obstacle / off the lot
	base.resize(w * h)
	for p in walls:
		base[p.y * w + p.x] = 1
	var exits := _in_exit_lane(cars[0])
	var seen := {start.hex_encode(): true}
	var q: Array = [start]
	var first: Array = [[]]
	var head := 0
	var grid := PackedByteArray()
	while head < q.size() and head < 60000:
		var st: PackedByteArray = q[head]
		var fm: Array = first[head]
		head += 1
		grid = base.duplicate()
		for i in nc:
			var o := int(st[i]) - 1
			for k in lens[i]:
				if hz[i]:
					grid[fixed[i] * w + o + k] = 1
				else:
					grid[(o + k) * w + fixed[i]] = 1
		for i in nc:
			var o := int(st[i]) - 1
			var lim := w if hz[i] else h
			for dir in [-1, 1]:
				var d := 0
				while true:
					var nxt: int = o - d - 1 if dir < 0 else o + lens[i] + d
					if nxt < 0 or nxt >= lim:
						if i == 0 and exits and dir == exit_sign():
							# out through the exit: solved
							return fm if not fm.is_empty() else [0, dir * (d + 1)]
						break
					var cell: int = fixed[i] * w + nxt if hz[i] else nxt * w + fixed[i]
					if grid[cell] != 0:
						break
					d += 1
					var ns := st.duplicate()
					ns[i] = o + dir * d + 1
					var key := ns.hex_encode()
					if seen.has(key):
						continue
					seen[key] = true
					q.append(ns)
					first.append(fm if not fm.is_empty() else [i, dir * d])
	return []

func _key(a: Array) -> String:
	var s := ""
	for c in a:
		s += "%d,%d;" % [c.x, c.y]
	return s
