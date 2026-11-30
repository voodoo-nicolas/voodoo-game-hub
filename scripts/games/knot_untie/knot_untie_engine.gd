extends RefCounted

## Knot Untie: coloured ropes are stretched between pegs on a board and cross
## each other. Move rope ends to free pegs until no two ropes cross (and no rope
## runs over a peg that holds another rope's end). Own design (2026-11-30):
## nailed ends that can't move (from level 12), par from the scramble, stars.
##
## Levels: a crossing-free board is built first, then ends are moved to random
## free pegs; the result must have crossings. Since the untangled board exists,
## every level is solvable; par = the number of ends that were moved.

const MAX_LEVEL := 240

var cols := 4
var rows := 5
var ropes: Array = []        # [[a_peg, b_peg], ...] peg = index row * cols + col
var nailed: Dictionary = {}  # "rope:end" -> true (that end can't move)
var moves := 0
var par := 0
var level := 1
var history: Array = []

func peg_pos(i: int) -> Vector2:
	return Vector2(i % cols, i / cols)

func peg_count() -> int:
	return cols * rows

func occupied(i: int) -> int:
	## The rope index holding peg i, or -1.
	for r in ropes.size():
		if ropes[r][0] == i or ropes[r][1] == i:
			return r
	return -1

static func spec(lv: int) -> Dictionary:
	var k := clampi(lv - 1, 0, 200)
	var c := 4 + mini(3, k / 30)
	var rw := 5 + mini(5, k / 20)
	var n := 3 + mini(11, k / 12)
	return {"cols": c, "rows": rw, "ropes": mini(n, (c * rw) / 2 - 2), "scramble": 2 + mini(10, k / 14), "nails": 0 if lv < 12 else 1 + mini(3, (lv - 12) / 40)}

func load_level(lv: int) -> void:
	level = clampi(lv, 1, MAX_LEVEL)
	var s := spec(level)
	_generate(s, 4200 + level * 6151)

func load_seed(s: Dictionary, seed: int) -> void:
	level = 0
	_generate(s, seed)

func _generate(s: Dictionary, seed: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	cols = int(s.cols)
	rows = int(s.rows)
	for attempt in 200:
		ropes = []
		var tries := 0
		while ropes.size() < int(s.ropes) and tries < 3000:
			tries += 1
			var a := r.randi() % peg_count()
			var b := r.randi() % peg_count()
			if a == b or occupied(a) >= 0 or occupied(b) >= 0:
				continue
			if peg_pos(a).distance_to(peg_pos(b)) > 3.2:
				continue
			ropes.append([a, b])
			if crossings_of(ropes.size() - 1) > 0:
				ropes.pop_back()
		if ropes.size() < int(s.ropes):
			continue
		# Nails on random ends of the solved board (they stay put while scrambling).
		nailed = {}
		for i in int(s.nails):
			nailed["%d:%d" % [r.randi() % ropes.size(), r.randi() % 2]] = true
		var moved := {}
		for i in int(s.scramble) * 3:
			var ri := r.randi() % ropes.size()
			var e := r.randi() % 2
			if nailed.has("%d:%d" % [ri, e]):
				continue
			var to := r.randi() % peg_count()
			if occupied(to) >= 0 or to == ropes[ri][1 - e]:
				continue
			ropes[ri][e] = to
			moved["%d:%d" % [ri, e]] = true
			if moved.size() >= int(s.scramble):
				break
		if total_crossings() >= maxi(1, int(s.scramble) / 2):
			par = moved.size()
			break
	moves = 0
	history.clear()

static func _cross(p1: Vector2, p2: Vector2, q1: Vector2, q2: Vector2) -> bool:
	var d1 := (p2 - p1).cross(q1 - p1)
	var d2 := (p2 - p1).cross(q2 - p1)
	var d3 := (q2 - q1).cross(p1 - q1)
	var d4 := (q2 - q1).cross(p2 - q1)
	if ((d1 > 0.0 and d2 < 0.0) or (d1 < 0.0 and d2 > 0.0)) and ((d3 > 0.0 and d4 < 0.0) or (d3 < 0.0 and d4 > 0.0)):
		return true
	return false

## Does the segment a-b pass over point p (not at its ends)?
static func _over(a: Vector2, b: Vector2, p: Vector2) -> bool:
	if p == a or p == b:
		return false
	if absf((b - a).cross(p - a)) > 0.001:
		return false
	var t := (p - a).dot(b - a) / (b - a).length_squared()
	return t > 0.0 and t < 1.0

## True if ropes i and j cross, or one runs over the other's peg, or they overlap.
func ropes_clash(i: int, j: int) -> bool:
	var a1 := peg_pos(ropes[i][0])
	var a2 := peg_pos(ropes[i][1])
	var b1 := peg_pos(ropes[j][0])
	var b2 := peg_pos(ropes[j][1])
	if _cross(a1, a2, b1, b2):
		return true
	return _over(a1, a2, b1) or _over(a1, a2, b2) or _over(b1, b2, a1) or _over(b1, b2, a2)

func crossings_of(i: int) -> int:
	var n := 0
	for j in ropes.size():
		if j != i and ropes_clash(i, j):
			n += 1
	return n

func total_crossings() -> int:
	var n := 0
	for i in ropes.size():
		for j in range(i + 1, ropes.size()):
			if ropes_clash(i, j):
				n += 1
	return n

func is_tangled(i: int) -> bool:
	return crossings_of(i) > 0

func solved() -> bool:
	return total_crossings() == 0

func can_move(rope: int, end: int) -> bool:
	return not nailed.has("%d:%d" % [rope, end])

## Moves one end of a rope to a free peg; false if not allowed.
func move_end(rope: int, end: int, to: int) -> bool:
	if not can_move(rope, end) or to < 0 or to >= peg_count():
		return false
	if to == ropes[rope][end]:
		return false
	if occupied(to) >= 0:
		return false
	history.append([rope, end, ropes[rope][end]])
	ropes[rope][end] = to
	moves += 1
	return true

func undo() -> bool:
	if history.is_empty():
		return false
	var h: Array = history.pop_back()
	ropes[h[0]][h[1]] = h[2]
	moves = maxi(0, moves - 1)
	return true

func stars() -> int:
	if moves <= par:
		return 3
	if moves <= par * 2:
		return 2
	return 1

func to_dict() -> Dictionary:
	return {"cols": cols, "rows": rows, "ropes": ropes, "nailed": nailed.keys(), "moves": moves, "par": par, "level": level}

func from_dict(d: Dictionary) -> void:
	cols = int(d.cols)
	rows = int(d.rows)
	ropes = []
	for rp in d.ropes:
		ropes.append([int(rp[0]), int(rp[1])])
	nailed = {}
	for k in d.get("nailed", []):
		nailed[str(k)] = true
	moves = int(d.moves)
	par = int(d.par)
	level = int(d.level)
	history.clear()
