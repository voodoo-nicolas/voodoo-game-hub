extends RefCounted

## Bolt Towers: rules, undo, save and the hint solver. Pure logic, no nodes.
##
## A bolt is a String of groups, bottom first; one letter = one group of GROUP nuts that always move
## together ("a" = colour 0). hidden[i] holds "1" where the group still shows "?" and "0" elsewhere.
## The plate's bolts come first, then the TRAYS small bolts at the front (they hold one group each).
## A bolt filled with one colour is taken off the plate (gone[i]).
## Levels: games/bolt_towers/levels.json, baked by tools/bolt_towers_bake.mjs (same rules there).

const GROUP := 5          # nuts in a group (looks only; the rules count groups)
const TRAYS := 2
const LEVEL_COUNT := 500  # baked levels; after the last one they go on as Endless (see endless_dict)
const UNDO_MAX := 400
const UNDO_SAVED := 60    # undo steps kept in the resume save

var level_no := 1
var cap := 4              # groups a plate bolt holds
var plate := 0            # number of plate bolts
var par := 0
var bolts: Array[String] = []
var hidden: Array[String] = []
var gone: Array[bool] = []
var moves := 0
var history: Array = []   # [bolts, hidden, gone] before each move

# ---------- setting up ----------

## {cap, par, bolts: ["aabC", ...]}: a capital letter starts hidden.
func load_dict(d: Dictionary) -> bool:
	var list = d.get("bolts")
	if not list is Array or list.is_empty() or int(d.get("cap", 0)) < 2:
		return false
	cap = int(d.cap)
	par = int(d.get("par", 0))
	plate = list.size()
	bolts.clear()
	hidden.clear()
	gone.clear()
	for w in list:
		var s := str(w)
		var h := ""
		for c in s:
			h += "1" if c != c.to_lower() else "0"
		bolts.append(s.to_lower())
		hidden.append(h)
		gone.append(false)
	for i in TRAYS:
		bolts.append("")
		hidden.append("")
		gone.append(false)
	moves = 0
	history.clear()
	return true

## Endless level n (1, 2, 3...): one of the hardest baked levels with its colours and bolts dealt anew,
## so it is always solvable. `pool` = the baked levels to draw from.
static func endless_dict(n: int, pool: Array) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 90001 + n * 7919
	var src: Dictionary = pool[rng.randi() % pool.size()]
	var letters := range(14)
	for i in range(13, 0, -1):
		var j := rng.randi_range(0, i)
		var t = letters[i]
		letters[i] = letters[j]
		letters[j] = t
	var out: Array = []
	for w in src.bolts:
		var s := ""
		for c in str(w):
			var up: bool = c != c.to_lower()
			var k: int = letters[c.to_lower().unicode_at(0) - 97]
			s += String.chr((65 if up else 97) + k)
		out.insert(rng.randi_range(0, out.size()), s)
	return {"cap": src.cap, "par": src.par, "bolts": out}

# ---------- questions ----------

func is_tray(i: int) -> bool:
	return i >= plate

func cap_of(i: int) -> int:
	return 1 if i >= plate else cap

func space(i: int) -> int:
	return cap_of(i) - bolts[i].length()

## Groups of one colour on top that show their colour: what a tap picks up.
func top_run(i: int) -> int:
	var s := bolts[i]
	var n := s.length()
	if n == 0:
		return 0
	var c := s[n - 1]
	var k := 0
	while k < n and s[n - 1 - k] == c and hidden[i][n - 1 - k] == "0":
		k += 1
	return k

## How many groups would move from a to b (0 = not allowed).
func can_move(a: int, b: int) -> int:
	if a == b or a < 0 or b < 0 or a >= bolts.size() or b >= bolts.size() or gone[a] or gone[b]:
		return 0
	if bolts[a] == "" or space(b) <= 0:
		return 0
	if bolts[b] != "" and bolts[b].right(1) != bolts[a].right(1):
		return 0
	return mini(top_run(a), space(b))

func won() -> bool:
	for s in bolts:
		if s != "":
			return false
	return true

func groups_left() -> int:
	var n := 0
	for s in bolts:
		n += s.length()
	return n

## A move that gets somewhere: not a one-colour pile shifted to an empty bolt, or a group swapped
## between the two small bolts.
func useful(a: int, b: int) -> bool:
	if can_move(a, b) == 0:
		return false
	if bolts[b] == "":
		if is_tray(a):
			return not is_tray(b)
		return is_tray(b) or top_run(a) < bolts[a].length()
	return true

func any_useful() -> bool:
	for a in bolts.size():
		for b in bolts.size():
			if useful(a, b):
				return true
	return false

# ---------- playing ----------

## {n: groups moved, revealed: length of a's new top run if it holds groups that just showed their colour, done: b was completed}; {} = not allowed.
func move(a: int, b: int) -> Dictionary:
	var n := can_move(a, b)
	if n == 0:
		return {}
	history.append([bolts.duplicate(), hidden.duplicate(), gone.duplicate()])
	if history.size() > UNDO_MAX:
		history.pop_front()
	moves += 1
	var s := bolts[a]
	bolts[b] += s.right(n)
	hidden[b] += "0".repeat(n)
	bolts[a] = s.left(s.length() - n)
	hidden[a] = hidden[a].left(s.length() - n)
	var r := {"n": n, "revealed": _reveal(a), "done": false}
	if not is_tray(b) and bolts[b].length() == cap and _one_colour(bolts[b]) and not "1" in hidden[b]:
		gone[b] = true
		bolts[b] = ""
		hidden[b] = ""
		r.done = true
	return r

## The new top shows its colour, and so does every "?" of the same colour that belongs to its run.
## Returns the length of the run if anything new was shown, else 0.
func _reveal(i: int) -> int:
	var n := bolts[i].length()
	if n == 0:
		return 0
	var c := bolts[i][n - 1]
	var k := 0
	while k < n and bolts[i][n - 1 - k] == c:
		k += 1
	if not "1" in hidden[i].right(k):
		return 0
	hidden[i] = hidden[i].left(n - k) + "0".repeat(k)
	return k

static func _one_colour(s: String) -> bool:
	return s != "" and s == s[0].repeat(s.length())

func undo() -> bool:
	if history.is_empty():
		return false
	_restore(history.pop_back())
	moves = maxi(0, moves - 1)
	return true

func _restore(h: Array) -> void:
	bolts.assign(h[0])
	hidden.assign(h[1])
	gone.assign(h[2])

## The most moves that still earn this many stars: 3 near the par, 2 a little over it, 1 for any win.
func star_moves(stars: int) -> int:
	return par + 1 + int(par * 0.08) if stars >= 3 else par + 3 + int(par * 0.35)

func stars() -> int:
	return 3 if moves <= star_moves(3) else (2 if moves <= star_moves(2) else 1)

# ---------- save ----------

func to_save() -> Dictionary:
	return {"level": level_no, "cap": cap, "par": par, "plate": plate, "moves": moves,
		"bolts": bolts.duplicate(), "hidden": hidden.duplicate(), "gone": gone.duplicate(),
		"history": history.slice(maxi(0, history.size() - UNDO_SAVED))}

func from_save(d: Dictionary) -> bool:
	var b = d.get("bolts")
	var h = d.get("hidden")
	var g = d.get("gone")
	var p := int(d.get("plate", 0))
	if not b is Array or not h is Array or not g is Array or p < 1 or b.size() != p + TRAYS or h.size() != b.size() or g.size() != b.size():
		return false
	for i in b.size():
		if str(b[i]).length() != str(h[i]).length():
			return false
	level_no = int(d.get("level", 1))
	cap = int(d.get("cap", 4))
	par = int(d.get("par", 0))
	plate = p
	moves = int(d.get("moves", 0))
	_restore([b, h, g])
	history.clear()
	var old = d.get("history", [])
	if old is Array:
		for s in old:
			if s is Array and s.size() == 3 and s[0] is Array and s[0].size() == b.size():
				history.append(s)
	return not won()

# ---------- the hint solver ----------
# Depth first, best-looking move first, in slices so the game can spread it over frames:
#   solver_start(); while solver_step(100) == 0: next frame;  1 = solved, solution = [[from, to], ...]; -1 = none
# It sees through "?" (a hint is a help). A run that wholly joins a one-colour bolt is always taken at once,
# so "no answer" means "none found this way", not a proof.
# Equal moves keep a fixed order (the same as tools/bolt_towers_bake.mjs, which solved every level that way);
# a search that drags on starts over with the order a little shaken, which beats digging on in a bad branch.

var solution: Array = []
var _seen: Dictionary = {}
var _stack: Array = []    # [state, moves, next index]
var _way: Array = []
var _nodes := 0
const RUN := 300          # measured on Endless levels: half as much searching as one long run
const RUN_BAKED := 1250   # a baked level from its start: the bake solved it in one run this long
var _limit := 0
var _run_end := 0         # nodes at which this run is given up
var _noise := 0.0
var _root: Array = []
var _rng := RandomNumberGenerator.new()

func solver_start(from: Array = [], gone_now: Array = [], limit: int = 20000, first_run: int = RUN) -> void:
	var s: Array = []
	s.assign(bolts if from.is_empty() else from)
	var g: Array = []
	g.assign(gone if from.is_empty() else gone_now)
	for i in s.size():
		if g[i]:
			s[i] = "#"
	solution = []
	_seen = {}
	_way = []
	_nodes = 0
	_limit = limit
	_run_end = first_run
	_noise = 0.0
	_rng.seed = 7
	_root = s
	_stack = [[s, _moves(s), 0]]

func solver_step(budget: int) -> int:
	while budget > 0:
		budget -= 1
		if _stack.is_empty() or _nodes > _limit:
			return -1
		if _nodes > _run_end:
			_run_end = _nodes + RUN
			_noise = 14.0
			_seen = {}
			_way = []
			_stack = [[_root, _moves(_root), 0]]
		var f: Array = _stack[-1]
		if f[2] >= f[1].size():
			_stack.pop_back()
			if not _way.is_empty():
				_way.pop_back()
			continue
		var m: Array = f[1][f[2]]
		f[2] += 1
		var t: Array = _apply(f[0], m)
		var left := false
		for w in t:
			if w != "" and w != "#":
				left = true
				break
		if not left:
			_way.append([m[1], m[2]])
			solution = _way.duplicate()
			return 1
		var k := _key(t)
		if _seen.has(k):
			continue
		_seen[k] = true
		_nodes += 1
		_way.append([m[1], m[2]])
		_stack.append([t, _moves(t), 0])
	return 0

func _key(s: Array) -> String:
	var a := s.slice(0, plate)
	var b := s.slice(plate)
	a.sort()
	b.sort()
	return "|".join(PackedStringArray(a)) + "~" + "|".join(PackedStringArray(b))

func _apply(s: Array, m: Array) -> Array:
	var t := s.duplicate()
	var a: String = s[m[1]]
	t[m[1]] = a.left(a.length() - m[3])
	var d: String = s[m[2]] + a.right(m[3])
	t[m[2]] = "#" if m[2] < plate and d.length() == cap and _one_colour(d) else d
	return t

static func _run(s: String) -> int:
	return s.length() - s.rstrip(s.right(1)).length()

## [score, from, to, groups], best first.
func _moves(s: Array) -> Array:
	var out: Array = []
	var tops: Array = []
	var empty_plate := -1
	var empty_tray := -1
	for i in s.size():
		var w: String = s[i]
		tops.append(w.right(1))
		if w == "":
			if i < plate:
				if empty_plate < 0:
					empty_plate = i
			elif empty_tray < 0:
				empty_tray = i
	for i in s.size():
		var a: String = s[i]
		if a == "" or a == "#":
			continue
		var n := _run(a)
		var c: String = tops[i]
		var from_tray := i >= plate
		var mono := n == a.length()
		var opens := 0
		if not mono:
			var under := a[a.length() - 1 - n]
			for j in plate:
				if j != i and tops[j] == under and s[j].length() < cap:
					opens = 1
					break
		for j in plate:
			if j == i or tops[j] != c:
				continue
			var d: String = s[j]
			if d.length() >= cap:
				continue
			var k := mini(n, cap - d.length())
			var dm := _run(d) == d.length()
			if mono and not from_tray and dm and a.length() > d.length():
				continue  # the smaller pile joins the bigger one
			if dm and k == n:
				return [[1000, i, j, k]]  # a whole run onto its own colour
			var v := 50 if k == n else 14
			if dm:
				v += 12
				if d.length() + k == cap:
					v = 100 + k
			if from_tray:
				v += 25
			elif mono:
				v += 14
			if k == n:
				v += opens * 10
			out.append([v, i, j, k])
		if empty_plate >= 0:
			if from_tray:
				out.append([6, i, empty_plate, n])
			elif not mono:
				out.append([16 + opens * 12 + n * 2, i, empty_plate, n])
		if empty_tray >= 0 and not from_tray:
			if n > 1:
				out.append([2, i, empty_tray, 1])
			elif not (mono and empty_plate >= 0):
				out.append([9 + opens * 14 + (12 if mono else 0), i, empty_tray, 1])
	for x in out.size():
		out[x][0] += _rng.randf_range(-0.5, 0.5) * _noise - x * 0.001   # equal ones: first found first
	out.sort_custom(_better)
	return out

static func _better(x: Array, y: Array) -> bool:
	return x[0] > y[0]
