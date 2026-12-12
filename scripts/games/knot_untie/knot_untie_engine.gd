extends RefCounted

## Knot Untie: coloured ropes are stretched between pegs and cross each other.
## Own design (2026-11-30), rules reworked by the owner 2026-12-08:
## - a rope keeps its place in the weave when picked up (it never passes through
##   another rope); only crossings it makes NEW when placed lie under it;
## - a rope that no other rope crosses any more is sucked away (`gone`);
## - the board is won when every rope is gone;
## - boards are shaped (grid, honeycomb, diamond, rings, cross, scatter), not
##   just square grids; nailed ends can't move (from level 6).
##
## Levels: a crossing-free board is built first, then ends are moved to random
## free pegs; ropes left uncrossed are dropped. The untangled board exists and
## removing ropes never adds crossings, so every level is solvable; par = the
## number of ends that were moved.

const MAX_LEVEL := 240
const SHAPES := ["grid", "honey", "diamond", "rings", "cross", "scatter"]
const NEAR := 0.2  # a rope passing this close to another rope's end peg clashes with it

var pegs: Array = []          # Vector2 in board units (neighbours ~1 apart)
var shape := "grid"
var ropes: Array = []         # [[a_peg, b_peg], ...]
var gone: Array = []          # bool per rope: sucked away
var order: Array = []         # rope indices, bottom first: the last one is drawn on top
var over: Dictionary = {}     # "i,j" (i < j) -> the rope that lies on top at that crossing (woven look)
var nailed: Dictionary = {}   # "rope:end" -> true (that end can't move)
var lens: Array = []          # max length per rope in board units (empty = ropes don't limit)
var held := -1                # rope being carried right now
var held_pairs: Dictionary = {}  # pair keys it crossed when picked up
var moves := 0
var par := 0
var level := 1
var history: Array = []

func peg_pos(i: int) -> Vector2:
	return pegs[i]

func peg_count() -> int:
	return pegs.size()

func occupied(i: int) -> int:
	## The live rope index holding peg i, or -1.
	for r in ropes.size():
		if not gone[r] and (ropes[r][0] == i or ropes[r][1] == i):
			return r
	return -1

func alive() -> int:
	return gone.count(false)

static func spec(lv: int) -> Dictionary:
	var k := clampi(lv - 1, 0, 200)
	var size := 4 + mini(4, k / 25)          # board size parameter for the shape
	var shape_: String = "grid" if lv <= 4 else SHAPES[(lv - 5) % SHAPES.size()]
	return {"shape": shape_, "size": size, "ropes": 4 + mini(12, k / 9), "scramble": 3 + mini(14, k / 9),
		"reach": 2.4 + minf(2.0, k / 50.0), "nails": 0 if lv < 6 else 1 + mini(4, (lv - 6) / 30),
		"limit": lv >= 7 and lv % 3 == 1}  # about a third of the levels: ropes have a max length

func load_level(lv: int) -> void:
	level = clampi(lv, 1, MAX_LEVEL)
	_generate(spec(level), 4200 + level * 6151)

func load_seed(s: Dictionary, seed: int) -> void:
	level = 0
	_generate(s, seed)

## Peg positions for a shape; `n` grows the board.
static func layout(shape_: String, n: int, r: RandomNumberGenerator) -> Array:
	var out: Array = []
	match shape_:
		"honey":  # staggered rows
			for y in n + 2:
				for x in n - (y % 2):
					out.append(Vector2(x + 0.5 * (y % 2), y * 0.87))
		"diamond":
			var c := n
			for y in 2 * n + 1:
				for x in 2 * n + 1:
					if absi(x - c) + absi(y - c) <= n:
						out.append(Vector2(x, y) * 0.72)
		"rings":  # centre peg + rings
			out.append(Vector2.ZERO)
			for ring in range(1, n / 2 + 2):
				var cnt := 6 * ring
				for i in cnt:
					out.append(Vector2.from_angle(TAU * i / cnt + ring * 0.3) * ring)
		"cross":
			var w := n / 3 + 1
			for y in n + 3:
				for x in n + 1:
					var inx: bool = absi(x - n / 2) < w
					var iny: bool = absi(y - (n + 2) / 2) < w
					if inx or iny:
						out.append(Vector2(x, y))
		"scatter":  # jittered grid with holes
			for y in n + 2:
				for x in n:
					if r.randf() < 0.82:
						out.append(Vector2(x + r.randf_range(-0.22, 0.22), y + r.randf_range(-0.22, 0.22)))
		_:
			for y in n + 2:
				for x in n:
					out.append(Vector2(x, y))
	return out

func _generate(s: Dictionary, seed: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	shape = str(s.get("shape", "grid"))
	if s.has("cols"):  # old daily/level specs
		s = s.duplicate()
		s["size"] = int(s.cols)
	pegs = layout(shape, int(s.get("size", 4)), r)
	var reach := float(s.get("reach", 3.2))
	var want := mini(int(s.ropes), peg_count() / 2 - 2)
	var moved := {}
	for attempt in 200:
		ropes = []
		gone = []
		var tries := 0
		while ropes.size() < want and tries < 4000:
			tries += 1
			var a := r.randi() % peg_count()
			var b := r.randi() % peg_count()
			if a == b or occupied(a) >= 0 or occupied(b) >= 0:
				continue
			if peg_pos(a).distance_to(peg_pos(b)) > reach:
				continue
			ropes.append([a, b])
			gone.append(false)
			if crossings_of(ropes.size() - 1) > 0:
				ropes.pop_back()
				gone.pop_back()
		if ropes.size() < want:
			continue
		moved = {}
		lens = []
		if s.get("limit", false):  # the untangled board's rope plus some slack
			for rp in ropes:
				lens.append(peg_pos(rp[0]).distance_to(peg_pos(rp[1])) * 1.3 + 0.4)
		for i in int(s.scramble) * 4:
			var ri := r.randi() % ropes.size()
			var e := r.randi() % 2
			var to := r.randi() % peg_count()
			if occupied(to) >= 0 or to == ropes[ri][1 - e]:
				continue
			if not lens.is_empty() and peg_pos(to).distance_to(peg_pos(ropes[ri][1 - e])) > lens[ri]:
				continue
			ropes[ri][e] = to
			moved["%d:%d" % [ri, e]] = true
			if moved.size() >= int(s.scramble):
				break
		# Ropes nothing crosses would vanish at once: drop them.
		var keep: Array = []
		var keep_lens: Array = []
		var keep_moved := {}
		for ri in ropes.size():
			if crossings_of(ri) > 0:
				for e in 2:
					if moved.has("%d:%d" % [ri, e]):
						keep_moved["%d:%d" % [keep.size(), e]] = true
				keep.append(ropes[ri])
				if not lens.is_empty():
					keep_lens.append(lens[ri])
		ropes = keep
		lens = keep_lens
		gone = []
		gone.resize(ropes.size())
		gone.fill(false)
		moved = keep_moved
		if ropes.size() >= maxi(3, want * 2 / 3):
			break
	# Nails only on ends that were not scrambled (they sit where the solution has them).
	nailed = {}
	var free_ends: Array = []
	for ri in ropes.size():
		for e in 2:
			if not moved.has("%d:%d" % [ri, e]):
				free_ends.append("%d:%d" % [ri, e])
	for i in mini(int(s.nails), free_ends.size()):
		var k: String = free_ends[r.randi() % free_ends.size()]
		free_ends.erase(k)
		nailed[k] = true
	order = range(ropes.size())
	# The tangle is woven: at every crossing one rope lies over the other, at random.
	over = {}
	for i in ropes.size():
		for j in range(i + 1, ropes.size()):
			if ropes_clash(i, j):
				over[pair_key(i, j)] = i if r.randf() < 0.5 else j
	par = moved.size()
	moves = 0
	held = -1
	held_pairs = {}
	history.clear()

static func _cross(p1: Vector2, p2: Vector2, q1: Vector2, q2: Vector2) -> bool:
	var d1 := (p2 - p1).cross(q1 - p1)
	var d2 := (p2 - p1).cross(q2 - p1)
	var d3 := (q2 - q1).cross(p1 - q1)
	var d4 := (q2 - q1).cross(p2 - q1)
	return ((d1 > 0.0 and d2 < 0.0) or (d1 < 0.0 and d2 > 0.0)) and ((d3 > 0.0 and d4 < 0.0) or (d3 < 0.0 and d4 > 0.0))

## Does the segment a-b pass over (close to) point p, away from its own ends?
static func _over(a: Vector2, b: Vector2, p: Vector2) -> bool:
	if p.distance_to(a) < 0.01 or p.distance_to(b) < 0.01:
		return false
	var t := (p - a).dot(b - a) / (b - a).length_squared()
	if t <= 0.0 or t >= 1.0:
		return false
	return p.distance_to(a + (b - a) * t) < NEAR

## True if live ropes i and j cross, or one runs over the other's peg.
func ropes_clash(i: int, j: int) -> bool:
	if gone[i] or gone[j]:
		return false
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
	return alive() == 0

func can_move(rope: int, end: int) -> bool:
	return not gone[rope] and not nailed.has("%d:%d" % [rope, end])

static func pair_key(i: int, j: int) -> String:
	return "%d,%d" % [mini(i, j), maxi(i, j)]

## Which of two ropes lies on top where they meet. While one is carried it lies
## under whatever it crossed when picked up, and over everything it didn't.
func top_of(i: int, j: int) -> int:
	var k := pair_key(i, j)
	if held >= 0 and (i == held or j == held) and not held_pairs.has(k):
		return held
	var w: int = int(over.get(k, -1))
	if w == i or w == j:
		return w
	return i if order.find(i) > order.find(j) else j

## Pair keys of the live ropes crossing `rope` right now.
func clash_keys(rope: int) -> Dictionary:
	var out := {}
	for j in ropes.size():
		if j != rope and ropes_clash(rope, j):
			out[pair_key(rope, j)] = true
	return out

## Picks a rope up: it keeps its place in the weave (no passing through others).
func hold(rope: int) -> void:
	held = rope
	held_pairs = clash_keys(rope)

func drop() -> void:
	held = -1
	held_pairs = {}

## After `rope` moved: crossings that already existed keep their order, the new
## ones lie under it (it was carried over them).
func settle_layers(rope: int, before: Dictionary) -> void:
	order.erase(rope)
	order.append(rope)
	for j in ropes.size():
		if j != rope and ropes_clash(rope, j):
			var k := pair_key(rope, j)
			if not before.has(k) or not over.has(k):
				over[k] = rope

## Longest the rope may be, in board units (INF when this level doesn't limit it).
func max_len(rope: int) -> float:
	return INF if lens.is_empty() or rope >= lens.size() else float(lens[rope])

## Can this end of the rope sit on peg `to` (not stretched past its length)?
func can_reach(rope: int, end: int, to: int) -> bool:
	return peg_pos(to).distance_to(peg_pos(ropes[rope][1 - end])) <= max_len(rope) + 0.001

## Moves one end of a rope to a free peg; false if not allowed.
func move_end(rope: int, end: int, to: int) -> bool:
	if not can_move(rope, end) or to < 0 or to >= peg_count():
		return false
	if to == ropes[rope][end] or occupied(to) >= 0 or not can_reach(rope, end, to):
		return false
	var before := clash_keys(rope)
	history.append([rope, end, ropes[rope][end], order.duplicate(), gone.duplicate(), nailed.duplicate(), over.duplicate()])
	ropes[rope][end] = to
	settle_layers(rope, before)
	moves += 1
	return true

## Sucks away every live rope nothing crosses; returns their indices.
func settle() -> Array:
	var free_: Array = []
	for r in ropes.size():
		if not gone[r] and crossings_of(r) == 0:
			free_.append(r)
	for r in free_:
		gone[r] = true
	return free_

## Removes a rope at once (✂ help); kept in the undo history.
func cut(rope: int) -> void:
	history.append([rope, 0, ropes[rope][0], order.duplicate(), gone.duplicate(), nailed.duplicate(), over.duplicate()])
	gone[rope] = true

## Pulls the nails out of a rope's ends (🔓 help); kept in the undo history.
func unnail(rope: int) -> void:
	history.append([rope, 0, ropes[rope][0], order.duplicate(), gone.duplicate(), nailed.duplicate(), over.duplicate()])
	nailed.erase("%d:0" % rope)
	nailed.erase("%d:1" % rope)

func undo() -> bool:
	if history.is_empty():
		return false
	var h: Array = history.pop_back()
	ropes[h[0]][h[1]] = h[2]
	order = h[3]
	gone = h[4]
	nailed = h[5]
	over = h[6]
	moves = maxi(0, moves - 1)
	return true

func stars() -> int:
	if moves <= par:
		return 3
	if moves <= par * 2:
		return 2
	return 1

func to_dict() -> Dictionary:
	var ps: Array = []
	for p in pegs:
		ps.append([p.x, p.y])
	return {"shape": shape, "pegs": ps, "ropes": ropes, "gone": gone, "order": order, "nailed": nailed.keys(), "over": over, "lens": lens, "moves": moves, "par": par, "level": level}

func from_dict(d: Dictionary) -> void:
	pegs = []
	if d.has("pegs"):
		for p in d.pegs:
			pegs.append(Vector2(float(p[0]), float(p[1])))
	else:  # saves from before 2026-12-08: a cols x rows grid
		for y in int(d.rows):
			for x in int(d.cols):
				pegs.append(Vector2(x, y))
	shape = str(d.get("shape", "grid"))
	ropes = []
	for rp in d.ropes:
		ropes.append([int(rp[0]), int(rp[1])])
	gone = []
	for g in d.get("gone", []):
		gone.append(bool(g))
	gone.resize(ropes.size())
	for i in gone.size():
		gone[i] = gone[i] == true
	order = []
	for o in d.get("order", range(ropes.size())):
		order.append(int(o))
	nailed = {}
	for k in d.get("nailed", []):
		nailed[str(k)] = true
	over = {}
	var od = d.get("over", {})
	if od is Dictionary:
		for k in od:
			over[str(k)] = int(od[k])
	lens = []
	for l in d.get("lens", []):
		lens.append(float(l))
	held = -1
	held_pairs = {}
	moves = int(d.moves)
	par = int(d.par)
	level = int(d.level)
	history.clear()
