extends RefCounted

## Knot Untie: coloured ropes are stretched between pegs and cross each other.
## Own design (2026-11-30), rules reworked by the owner 2026-12-08:
## - a rope keeps its place in the weave when picked up (it never passes through
##   another rope); only crossings it makes NEW when placed lie under it;
## - real over/under (owner, 2026-12-13): the end you carry always travels OVER the
##   other ropes. Carrying the top rope off a crossing frees it; the bottom rope
##   can't be carried out from under the rope that covers it: it would end up hooked
##   around it, so the move is refused and the end springs back (`HOOKS`, `caught_by`).
##   See `tw` and `_toggle`;
## - a rope that is not woven with any other rope any more is sucked away (`gone`);
## - the board is won when every rope is gone;
## - boards are shaped (grid, honeycomb, diamond, rings, cross, scatter), not
##   just square grids; nailed ends can't move (from level 6).
##
## Levels: a crossing-free board is built first, then ends are moved to random
## free pegs with the same rules the player has (the moved rope goes over), and
## ropes left unwoven are dropped. Taking the scramble moves back in reverse order
## (`solution`) undoes every crossing, so every level is solvable; par = the
## number of scramble moves.

const MAX_LEVEL := 240
const SHAPES := ["grid", "honey", "diamond", "rings", "cross", "scatter"]
## Lasting hooks off (owner feedback 2026-12-13, "strands still behaving strangely"): a
## hooked rope bends, and its bent legs cross other ropes on screen that the rules
## (straight lines between pegs) don't see. So a rope lying under another is simply
## caught: its end can't be put down where that would hook it (`caught_by`), it springs
## back. Every allowed move can be taken back by an allowed move, so no board gets stuck.
## true = the earlier behaviour (the hook stays on the board, shown bent).
const HOOKS := false
const NEAR := 0.2  # a rope passing this close to another rope's end peg clashes with it

var pegs: Array = []          # Vector2 in board units (neighbours ~1 apart)
var shape := "grid"
var ropes: Array = []         # [[a_peg, b_peg], ...]
var gone: Array = []          # bool per rope: sucked away
var order: Array = []         # rope indices, bottom first: the last one is drawn on top
## The weave. "i,j" (i < j) -> {"t": [...], "rev": bool}. `t` lists the places where
## ropes i and j pass each other, in order along rope i from its end 0; each entry is
## the rope on top there. One entry = a plain crossing, two = one rope hooked around
## the other (their straight lines don't cross, but they hold each other), three =
## a crossing with a full turn in it... Tops always alternate. `rev`: rope j meets
## the same places in the opposite order (counted from its end 0).
var tw: Dictionary = {}
var solution: Array = []      # scramble moves [rope, end, peg it came from]; undone last-first they clear the board
var nailed: Dictionary = {}   # "rope:end" -> true (that end can't move)
var lens: Array = []          # max length per rope in board units (empty = ropes don't limit)
var held := -1                # rope being carried right now
var held_end := 0             # which of its ends is in the hand
var carry_pos := Vector2.ZERO # where that end is (board units)
var _held_tw: Dictionary = {}   # the weave when it was picked up
var _held_was: Dictionary = {}  # other rope -> did the straight lines cross when it was picked up
var moves := 0
var par := 0
var level := 1
var history: Array = []

func peg_pos(i: int) -> Vector2:
	return pegs[i]

## Where a rope's end is: on its peg, or in the hand while carried.
func end_pos(rope: int, e: int) -> Vector2:
	if rope == held and e == held_end:
		return carry_pos
	return pegs[ropes[rope][e]]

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
	held = -1
	for attempt in 200:
		ropes = []
		gone = []
		tw = {}
		solution = []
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
			if _line_crossings(ropes.size() - 1) > 0:
				ropes.pop_back()
				gone.pop_back()
		if ropes.size() < want:
			continue
		moved = {}
		lens = []
		if s.get("limit", false):  # the untangled board's rope plus some slack
			for rp in ropes:
				lens.append(peg_pos(rp[0]).distance_to(peg_pos(rp[1])) * 1.3 + 0.4)
		for i in int(s.scramble) * 16:  # many tries: moves that would hook or run over a ring are skipped
			var ri := r.randi() % ropes.size()
			var e := r.randi() % 2
			var to := r.randi() % peg_count()
			if occupied(to) >= 0 or to == ropes[ri][1 - e]:
				continue
			if not lens.is_empty() and peg_pos(to).distance_to(peg_pos(ropes[ri][1 - e])) > lens[ri]:
				continue
			if moved.has("%d:%d" % [ri, e]):
				continue  # each end is moved once: par = the ends that were moved
			var from: int = ropes[ri][e]
			var tw_before := tw.duplicate(true)
			_shift(ri, e, to)  # same rules as a player's move: the moved rope goes over
			if _has_hook() or _ring_passes(ri):  # boards start with plain, clear crossings: no hooks, no rope running over another rope's ring
				ropes[ri][e] = from
				tw = tw_before
				continue
			solution.append([ri, e, from])
			moved["%d:%d" % [ri, e]] = true
			if moved.size() >= int(s.scramble):
				break
		# Ropes nothing crosses would vanish at once: drop them.
		var keep: Array = []
		var keep_lens: Array = []
		var keep_moved := {}
		var new_index := {}
		for ri in ropes.size():
			if crossings_of(ri) > 0:
				for e in 2:
					if moved.has("%d:%d" % [ri, e]):
						keep_moved["%d:%d" % [keep.size(), e]] = true
				new_index[ri] = keep.size()
				keep.append(ropes[ri])
				if not lens.is_empty():
					keep_lens.append(lens[ri])
		ropes = keep
		lens = keep_lens
		var keep_tw := {}
		for k in tw:
			var ij: PackedStringArray = k.split(",")
			var tops: Array = []
			for top in tw[k].t:
				tops.append(new_index[top])
			keep_tw[pair_key(new_index[int(ij[0])], new_index[int(ij[1])])] = {"t": tops, "rev": tw[k].rev}
		tw = keep_tw
		var keep_solution: Array = []
		for mv in solution:
			if new_index.has(mv[0]):
				keep_solution.append([new_index[mv[0]], mv[1], mv[2]])
		solution = keep_solution
		gone = []
		gone.resize(ropes.size())
		gone.fill(false)
		moved = keep_moved
		if ropes.size() >= maxi(3, want * 2 / 3) and _solution_works():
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
	par = solution.size()
	moves = 0
	held = -1
	history.clear()

## Does rope i run over another rope's ring (or another over its ring) without their lines crossing?
func _ring_passes(i: int) -> bool:
	for j in ropes.size():
		if j != i and ropes_clash(i, j) and not _cross(end_pos(i, 0), end_pos(i, 1), end_pos(j, 0), end_pos(j, 1)):
			return true
	return false

func _has_hook() -> bool:
	for k in tw:
		if tw[k].t.size() > 1:
			return true
	return false

## Plays the scramble back, last move first, on a copy: true if the board clears.
func _solution_works() -> bool:
	var keep_ropes := ropes.duplicate(true)
	var keep_tw := tw.duplicate(true)
	for n in range(solution.size() - 1, -1, -1):
		var mv: Array = solution[n]
		if gone[mv[0]]:
			continue
		if occupied(mv[2]) >= 0:
			break
		_shift(mv[0], mv[1], mv[2])
		settle()
	settle()
	var ok := alive() == 0
	ropes = keep_ropes
	tw = keep_tw
	gone.fill(false)
	return ok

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

## True if the straight lines of live ropes i and j cross, or one runs over the
## other's peg. (Ropes can also hold each other without this: see `twist`.)
func ropes_clash(i: int, j: int) -> bool:
	if gone[i] or gone[j]:
		return false
	var a1 := end_pos(i, 0)
	var a2 := end_pos(i, 1)
	var b1 := end_pos(j, 0)
	var b2 := end_pos(j, 1)
	if _cross(a1, a2, b1, b2):
		return true
	return _over(a1, a2, b1) or _over(a1, a2, b2) or _over(b1, b2, a1) or _over(b1, b2, a2)

func _line_crossings(i: int) -> int:
	var n := 0
	for j in ropes.size():
		if j != i and ropes_clash(i, j):
			n += 1
	return n

## The places where ropes i and j pass each other (the rope on top at each, in
## order along the lower-numbered rope); empty when they are free of each other.
func twist(i: int, j: int) -> Array:
	var st = tw.get(pair_key(i, j))
	return st.t if st != null else []

## How many times rope i passes over or under other ropes (0 = free).
func crossings_of(i: int) -> int:
	var n := 0
	for j in ropes.size():
		if j != i:
			n += twist(i, j).size()
	return n

func total_crossings() -> int:
	var n := 0
	for k in tw:
		n += tw[k].t.size()
	return n

func is_tangled(i: int) -> bool:
	return crossings_of(i) > 0

func solved() -> bool:
	return alive() == 0

func can_move(rope: int, end: int) -> bool:
	return not gone[rope] and not nailed.has("%d:%d" % [rope, end])

static func pair_key(i: int, j: int) -> String:
	return "%d,%d" % [mini(i, j), maxi(i, j)]

static func _along(a: Vector2, b: Vector2, p: Vector2) -> float:
	return (p - a).dot(b - a) / maxf((b - a).length_squared(), 0.000001)

## End `e` of rope `m` was just carried across rope `o` (their straight lines
## started or stopped crossing). The carried end travels over `o`:
## - if the place nearest that end already has `m` on top, `m` simply lifts off it;
## - otherwise a new place with `m` on top is added at that end: a first crossing,
##   or, when `m` lay under `o`, a hook around `o`.
## Doing it again with the same end takes it back exactly.
func _toggle(m: int, e: int, o: int) -> void:
	var k := pair_key(m, o)
	var st: Dictionary = tw.get(k, {"t": [], "rev": false})
	var t: Array = st.t
	var lo := mini(m, o)
	var front: bool = (e == 0) if m == lo else ((e == 0) != bool(st.rev))
	if t.is_empty():
		t.append(m)
	elif int(t[0] if front else t[t.size() - 1]) == m:
		if front:
			t.pop_front()
		else:
			t.pop_back()
	elif t.size() == 1:
		# A hook: along `o`, the old place lies towards m's other end, the new one towards the carried end.
		var oa := end_pos(o, 0)
		var ob := end_pos(o, 1)
		var new_first_on_o: bool = _along(oa, ob, end_pos(m, e)) < _along(oa, ob, end_pos(m, 1 - e))
		var new_first_on_m: bool = e == 0
		if new_first_on_m if m == lo else new_first_on_o:
			t.push_front(m)
		else:
			t.push_back(m)
		st["rev"] = new_first_on_m != new_first_on_o
	elif front:
		t.push_front(m)
	else:
		t.push_back(m)
	if t.is_empty():
		tw.erase(k)
	else:
		st["t"] = t
		tw[k] = st

## Puts one end of a rope on another peg and updates the weave.
func _shift(rope: int, end: int, to: int) -> void:
	var was := {}
	for j in ropes.size():
		if j != rope and not gone[j]:
			was[j] = ropes_clash(rope, j)
	ropes[rope][end] = to
	for j in was:
		if ropes_clash(rope, j) != was[j]:
			_toggle(rope, end, j)

## Picks a rope's end up. While it is carried, `carry` keeps the weave showing
## what it would be if the end were put down right there.
func hold(rope: int, end: int) -> void:
	drop()
	_held_tw = tw.duplicate(true)
	_held_was = {}
	for j in ropes.size():
		if j != rope and not gone[j]:
			_held_was[j] = ropes_clash(rope, j)
	held = rope
	held_end = end
	carry_pos = pegs[ropes[rope][end]]

func carry(pos: Vector2) -> void:
	if held < 0:
		return
	carry_pos = pos
	tw = _held_tw.duplicate(true)
	for j in _held_was:
		if ropes_clash(held, j) != _held_was[j]:
			_toggle(held, held_end, j)

## Lets go: the end is back on its peg and the weave is as it was when picked up.
func drop() -> void:
	if held >= 0:
		tw = _held_tw
	held = -1
	_held_tw = {}
	_held_was = {}

func _snap(rope: int, end: int) -> Array:
	return [rope, end, ropes[rope][end], order.duplicate(), gone.duplicate(), nailed.duplicate(), tw.duplicate(true), moves]

func _unlink(rope: int) -> void:
	for j in ropes.size():
		tw.erase(pair_key(rope, j))

## Longest the rope may be, in board units (INF when this level doesn't limit it).
func max_len(rope: int) -> float:
	return INF if lens.is_empty() or rope >= lens.size() else float(lens[rope])

## Can this end of the rope sit on peg `to` (not stretched past its length)?
func can_reach(rope: int, end: int, to: int) -> bool:
	return peg_pos(to).distance_to(peg_pos(ropes[rope][1 - end])) <= max_len(rope) + 0.001

## Moves one end of a rope to a free peg; false if not allowed.
func move_end(rope: int, end: int, to: int) -> bool:
	drop()
	if not can_move(rope, end) or to < 0 or to >= peg_count():
		return false
	if to == ropes[rope][end] or occupied(to) >= 0 or not can_reach(rope, end, to):
		return false
	if not HOOKS and caught_by(rope, end, to) >= 0:
		return false
	history.append(_snap(rope, end))
	_shift(rope, end, to)
	order.erase(rope)
	order.append(rope)
	moves += 1
	return true

## The rope that holds `rope` down if this end were put on peg `to` (the move would
## leave it hooked around that rope), or -1 when the move is clean.
func caught_by(rope: int, end: int, to: int) -> int:
	var keep := tw.duplicate(true)
	var old: int = ropes[rope][end]
	var sizes := {}
	for j in ropes.size():
		sizes[j] = twist(rope, j).size()
	_shift(rope, end, to)
	var by := -1
	for j in ropes.size():
		var n: int = twist(rope, j).size() if j != rope else 0
		if n >= 2 and n > int(sizes[j]):
			by = j
			break
	ropes[rope][end] = old
	tw = keep
	return by

## While an end is carried: the ropes it is hooked under right now (it can't be put down here).
func carried_caught() -> Array:
	var out: Array = []
	if held < 0:
		return out
	for j in ropes.size():
		if j == held:
			continue
		var n: int = twist(held, j).size()
		var st = _held_tw.get(pair_key(held, j))
		if n >= 2 and n > (st.t.size() if st != null else 0):
			out.append(j)
	return out

## The same move without counting it (💡 help); kept in the undo history.
func nudge(rope: int, end: int, to: int) -> void:
	drop()
	history.append(_snap(rope, end))
	_shift(rope, end, to)

## How many crossings moving this end to peg `to` would take away (negative: adds).
func gain(rope: int, end: int, to: int) -> int:
	if not HOOKS and caught_by(rope, end, to) >= 0:
		return -9999
	var before := total_crossings()
	var keep := tw.duplicate(true)
	var old: int = ropes[rope][end]
	_shift(rope, end, to)
	var after := total_crossings()
	ropes[rope][end] = old
	tw = keep
	return before - after

## Sucks away every live rope that is free of all the others; returns their indices.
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
	history.append(_snap(rope, 0))
	gone[rope] = true
	_unlink(rope)

## Pulls the nails out of a rope's ends (🔓 help); kept in the undo history.
func unnail(rope: int) -> void:
	history.append(_snap(rope, 0))
	nailed.erase("%d:0" % rope)
	nailed.erase("%d:1" % rope)

func undo() -> bool:
	drop()
	if history.is_empty():
		return false
	var h: Array = history.pop_back()
	ropes[h[0]][h[1]] = h[2]
	order = h[3]
	gone = h[4]
	nailed = h[5]
	tw = h[6]
	moves = int(h[7])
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
	return {"shape": shape, "pegs": ps, "ropes": ropes, "gone": gone, "order": order, "nailed": nailed.keys(), "tw": tw, "lens": lens, "moves": moves, "par": par, "level": level}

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
	held = -1
	tw = {}
	var td = d.get("tw", {})
	if td is Dictionary:
		for k in td:
			var tops: Array = []
			for top in td[k].get("t", []):
				tops.append(int(top))
			if not tops.is_empty():
				tw[str(k)] = {"t": tops, "rev": bool(td[k].get("rev", false))}
	if not d.has("tw"):  # saves from before 2026-12-13: one top rope per crossing
		var od = d.get("over", {})
		for i in ropes.size():
			for j in range(i + 1, ropes.size()):
				if ropes_clash(i, j):
					var k2 := pair_key(i, j)
					var top2: int = int(od.get(k2, i)) if od is Dictionary else i
					tw[k2] = {"t": [top2 if top2 == i or top2 == j else i], "rev": false}
	solution = []
	lens = []
	for l in d.get("lens", []):
		lens.append(float(l))
	moves = int(d.moves)
	par = int(d.par)
	level = int(d.level)
	history.clear()
