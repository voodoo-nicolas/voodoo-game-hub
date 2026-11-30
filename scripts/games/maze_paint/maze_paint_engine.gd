extends RefCounted

## Maze Paint: a paint ball in a walled maze. A swipe sends it rolling until it
## hits a wall; every tile it rolls over is painted. Paint every tile to finish.
## Own design (2026-11-30): stars for pace (par = the generator's own route),
## 300 seeded levels, a Daily maze, and undo as the game's help.
##
## Levels are made by "carving": start in a solid block, roll the ball in random
## directions and dig out the tiles it passes, leaving a wall where each roll
## stops. The carving rolls are themselves a solution (stop walls are never dug
## out later), so every level is solvable; par = the number of carving rolls.

const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const MAX_LEVEL := 300

var w := 7
var h := 9
var floor_ := PackedByteArray()     # 1 = floor
var paint := PackedByteArray()      # 1 = painted
var ball := Vector2i.ZERO
var start := Vector2i.ZERO
var moves := 0
var par := 0
var level := 1
var solution: Array = []            # carving rolls (Vector2i dirs) from `start`
var history: Array = []             # [ball, paint copy] before each move (undo)

func idx(c: Vector2i) -> int:
	return c.y * w + c.x

func inside(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < w and c.y < h

func is_floor(c: Vector2i) -> bool:
	return inside(c) and floor_[idx(c)] == 1

func is_painted(c: Vector2i) -> bool:
	return is_floor(c) and paint[idx(c)] == 1

## Board size for a level: grows slowly, capped to fit a phone.
static func size_for(lv: int) -> Vector2i:
	var k := mini(lv - 1, 120)
	return Vector2i(5 + mini(6, k / 14), 7 + mini(7, k / 11))

static func rolls_for(lv: int) -> int:
	return 6 + mini(28, lv / 4)

## Seeded generation; the same level is always the same maze.
func load_level(lv: int) -> void:
	level = clampi(lv, 1, MAX_LEVEL)
	var sz := size_for(level)
	_generate(sz.x, sz.y, rolls_for(level), 9000 + level * 7919)

func load_seed(sz: Vector2i, rolls: int, seed: int) -> void:
	level = 0
	_generate(sz.x, sz.y, rolls, seed)

func _generate(gw: int, gh: int, rolls: int, seed: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	for attempt in 40:
		w = gw
		h = gh
		floor_ = PackedByteArray()
		floor_.resize(w * h)
		var blocked := PackedByteArray()
		blocked.resize(w * h)
		start = Vector2i(r.randi_range(0, w - 1), r.randi_range(0, h - 1))
		floor_[idx(start)] = 1
		var p := start
		solution = []
		var last := Vector2i.ZERO
		var fails := 0
		while solution.size() < rolls and fails < 60:
			var d: Vector2i = DIRS[r.randi() % 4]
			if d == -last and r.randf() < 0.7:
				fails += 1
				continue
			# Longest legal roll: every tile on the way not a stop wall.
			var opts: Array = []
			var q := p + d
			var n := 0
			while inside(q) and blocked[idx(q)] == 0:
				n += 1
				var stop := q + d
				if not inside(stop) or floor_[idx(stop)] == 0:
					opts.append(n)
				q += d
			if opts.is_empty():
				fails += 1
				continue
			var L: int = opts[r.randi() % opts.size()]
			# An already-floor tile right after the stop would make the ball run on: rejected above.
			var end := p + d * L
			var stop2 := end + d
			if inside(stop2):
				blocked[idx(stop2)] = 1
			for i in range(1, L + 1):
				floor_[idx(p + d * i)] = 1
			p = end
			solution.append(d)
			last = d
		if _replays():
			break
	par = solution.size()
	reset_paint()

## True if rolling `solution` from `start` paints the whole floor (guards generation).
func _replays() -> bool:
	reset_paint()
	for d in solution:
		roll(d, false)
	return all_painted() and solution.size() >= 3

func reset_paint() -> void:
	paint = PackedByteArray()
	paint.resize(w * h)
	ball = start
	paint[idx(ball)] = 1
	moves = 0
	history.clear()

## Rolls the ball; returns the tiles it passed (empty = it could not move).
func roll(d: Vector2i, count := true) -> Array:
	var path: Array = []
	var q := ball + d
	while is_floor(q):
		path.append(q)
		q += d
	if path.is_empty():
		return path
	if count:
		history.append([ball, paint.duplicate(), moves])
		moves += 1
	for c in path:
		paint[idx(c)] = 1
	ball = path[-1]
	return path

func undo() -> bool:
	if history.is_empty():
		return false
	var hst: Array = history.pop_back()
	ball = hst[0]
	paint = hst[1]
	moves = hst[2]
	return true

func floor_count() -> int:
	var n := 0
	for v in floor_:
		n += v
	return n

func painted_count() -> int:
	var n := 0
	for i in floor_.size():
		if floor_[i] == 1 and paint[i] == 1:
			n += 1
	return n

func all_painted() -> bool:
	return painted_count() == floor_count()

## 3 stars at par or better, 2 up to 1.5 x par, else 1.
func stars() -> int:
	if moves <= par:
		return 3
	if moves <= int(ceil(par * 1.5)):
		return 2
	return 1

func to_dict() -> Dictionary:
	return {"w": w, "h": h, "floor": Array(floor_), "paint": Array(paint), "ball": [ball.x, ball.y],
		"start": [start.x, start.y], "moves": moves, "par": par, "level": level,
		"solution": solution.map(func(d): return [d.x, d.y])}

func from_dict(d: Dictionary) -> void:
	w = int(d.w)
	h = int(d.h)
	floor_ = PackedByteArray(d.floor)
	paint = PackedByteArray(d.paint)
	ball = Vector2i(int(d.ball[0]), int(d.ball[1]))
	start = Vector2i(int(d.start[0]), int(d.start[1]))
	moves = int(d.moves)
	par = int(d.par)
	level = int(d.level)
	solution = []
	for s in d.get("solution", []):
		solution.append(Vector2i(int(s[0]), int(s[1])))
	history.clear()
