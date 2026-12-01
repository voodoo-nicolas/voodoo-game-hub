extends RefCounted

## Lot Escape engine: pure logic. 6x6 car park, exit on the right of row 2.
## cars[i] = {x, y, len, horiz}; car 0 is the red car. A move = slide one car
## any distance along its axis; the red car drives off past the right edge.

const Levels = preload("res://scripts/games/lot_escape/lot_escape_levels.gd")
const N := 6
const EXIT_ROW := 2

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
	start_cars = []
	for c in d[1]:
		start_cars.append({"x": int(c[0]), "y": int(c[1]), "len": int(c[2]), "horiz": int(c[3]) == 1})
	restart()

func restart() -> void:
	cars = _copy(start_cars)
	moves = 0
	history = []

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

## How far car i can slide: [back, forward] in cells (red car's forward counts the exit).
func slide_range(i: int) -> Vector2i:
	var c: Dictionary = cars[i]
	var dx := 1 if c.horiz else 0
	var dy := 0 if c.horiz else 1
	var back := 0
	while true:
		var p := Vector2i(c.x - dx * (back + 1), c.y - dy * (back + 1))
		if p.x < 0 or p.y < 0 or car_at(p) != -1:
			break
		back += 1
	var fwd := 0
	while true:
		var p := Vector2i(c.x + dx * (c.len + fwd), c.y + dy * (c.len + fwd))
		if p.x >= N or p.y >= N:
			if i == 0 and c.y == EXIT_ROW:
				fwd += 1  # the exit: one more step takes it out
			break
		if car_at(p) != -1:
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

## True when nothing blocks row 2 to the right of the red car.
func lane_clear() -> bool:
	var c: Dictionary = cars[0]
	if c.y != EXIT_ROW:
		return false
	for x in range(c.x + c.len, N):
		if car_at(Vector2i(x, EXIT_ROW)) != -1:
			return false
	return true

## Drives the red car out through the exit; returns the cells it travelled. Counts as a move if count.
func drive_out(count: bool) -> int:
	var steps := slide_range(0).y
	history.append([_copy(cars), moves])
	cars[0].x += steps
	if count:
		moves += 1
	return steps

## Solved once the red car has driven off the right edge.
func is_solved() -> bool:
	var c: Dictionary = cars[0]
	return c.x + c.len > N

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
func hint() -> Array:
	var start := _key(cars)
	var seen := {start: true}
	var q := [[_copy(cars), []]]
	var head := 0
	while head < q.size():
		var cur: Array = q[head]
		head += 1
		var state: Array = cur[0]
		if state[0].x + state[0].len > N:
			return cur[1]
		var saved := cars
		cars = state
		for i in cars.size():
			var r := slide_range(i)
			for d in range(-r.x, r.y + 1):
				if d == 0:
					continue
				var nxt := _copy(state)
				if nxt[i].horiz:
					nxt[i].x += d
				else:
					nxt[i].y += d
				var k := _key(nxt)
				if seen.has(k):
					continue
				seen[k] = true
				q.append([nxt, cur[1] if not cur[1].is_empty() else [i, d]])
		cars = saved
	return []

func _key(a: Array) -> String:
	var s := ""
	for c in a:
		s += "%d,%d;" % [c.x, c.y]
	return s
