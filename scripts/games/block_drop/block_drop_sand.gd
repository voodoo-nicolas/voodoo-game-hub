extends RefCounted

## Block Drop RELOADED (owner 2026-12-12): the falling pieces are the same four-square pieces, but
## each one is a single colour and, when it lands, it crumbles into coloured sand. Sand trickles
## down and sideways into gaps. A colour that forms one connected patch touching BOTH side walls
## clears (every grain of that patch), and the sand above it falls. Pure logic, no Nodes;
## tools/test_block_drop.gd runs it headless.
##
## The well is w x h cells like the classic mode; every cell is G x G grains.

const BD = preload("res://scripts/games/block_drop/block_drop_engine.gd")
const G := 4                         # grains per cell edge (4: cheap enough for phones)
const COLOR_COUNT := 4               # sand colours (Easy 3, Normal 4, Hard 5: see configure())
const POINTS_PER_GRAIN := 1

var w: int = 10                      # in cells
var h: int = 20
var gw: int = 40                     # in grains
var gh: int = 80
var colors: int = COLOR_COUNT
var start_level: int = 1
var speed_scale: float = 1.0
var grains := PackedByteArray()      # gw*gh: 0 empty, else colour index + 1
var piece: int = 0
var piece_col: int = 0
var rot: int = 0
var pos := Vector2i.ZERO             # in cells
var next_piece: int = 0
var next_col: int = 0
var bag: Array = []
var score: int = 0
var cleared_grains: int = 0
var clears: int = 0
var level: int = 1
var over: bool = false
var settling: bool = false           # sand still moving: the next piece waits until it stops
var landed: bool = false             # a piece turned to sand: once all is still, the next one comes
var flash := PackedByteArray()       # grains that just cleared (for the view), counted down per step
var flash_steps: int = 0
var rng := RandomNumberGenerator.new()

func configure(width: int, height: int, first_level: int = 1, slow: float = 1.0, n_colors: int = COLOR_COUNT) -> void:
	w = width
	h = height
	gw = w * G
	gh = h * G
	start_level = maxi(1, first_level)
	speed_scale = slow
	colors = clampi(n_colors, 2, 6)

func reset(seed_: int = -1) -> void:
	if seed_ >= 0:
		rng.seed = seed_
	else:
		rng.randomize()
	grains = PackedByteArray()
	grains.resize(gw * gh)
	flash = PackedByteArray()
	flash.resize(gw * gh)
	bag.clear()
	score = 0
	cleared_grains = 0
	clears = 0
	level = start_level
	over = false
	settling = false
	landed = false
	next_piece = _from_bag()
	next_col = rng.randi_range(0, colors - 1)
	_spawn()

func _from_bag() -> int:
	if bag.is_empty():
		bag = [0, 1, 2, 3, 4, 5, 6]
		for i in range(bag.size() - 1, 0, -1):  # own rng, so a seed replays the same game
			var j := rng.randi_range(0, i)
			var t = bag[i]
			bag[i] = bag[j]
			bag[j] = t
	return bag.pop_back()

func _spawn() -> void:
	piece = next_piece
	piece_col = next_col
	next_piece = _from_bag()
	next_col = rng.randi_range(0, colors - 1)
	rot = 0
	pos = Vector2i(w / 2 - 2, 0)
	if not _fits(piece, rot, pos):
		over = true

func cells(p: int = piece, r: int = rot, at: Vector2i = pos) -> Array:
	var out: Array = []
	var shape: Array = BD.PIECES[p][r % BD.PIECES[p].size()]
	for c in shape:
		out.append(at + c)
	return out

## A cell is free when it is inside the well and none of its grains hold sand.
func _cell_free(c: Vector2i) -> bool:
	if c.x < 0 or c.x >= w or c.y >= h:
		return false
	if c.y < 0:
		return true
	for gy in G:
		var row: int = (c.y * G + gy) * gw + c.x * G
		for gx in G:
			if grains[row + gx] != 0:
				return false
	return true

func _fits(p: int, r: int, at: Vector2i) -> bool:
	for c in cells(p, r, at):
		if not _cell_free(c):
			return false
	return true

func move(dx: int) -> bool:
	if over or settling or not _fits(piece, rot, pos + Vector2i(dx, 0)):
		return false
	pos.x += dx
	return true

func rotate(dir: int = 1) -> bool:
	if over or settling:
		return false
	var n: int = BD.PIECES[piece].size()
	var r: int = (rot + dir + n) % n
	for kick in [Vector2i.ZERO, Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-2, 0), Vector2i(2, 0), Vector2i(0, -1)]:
		if _fits(piece, r, pos + kick):
			rot = r
			pos += kick
			return true
	return false

## One gravity step for the piece. Returns true if it landed (and turned to sand).
func tick() -> bool:
	if over or settling:
		return false
	if _fits(piece, rot, pos + Vector2i(0, 1)):
		pos.y += 1
		return false
	_lock()
	return true

func hard_drop() -> int:
	if over or settling:
		return 0
	var dist := 0
	while _fits(piece, rot, pos + Vector2i(0, 1)):
		pos.y += 1
		dist += 1
	score += dist * 2
	_lock()
	return dist

func ghost_y() -> int:
	var y := pos.y
	while _fits(piece, rot, Vector2i(pos.x, y + 1)):
		y += 1
	return y

## The piece crumbles: every grain of its cells becomes sand of its colour (a few lighter or
## darker specks are the view's job; the colour index is what counts).
func _lock() -> void:
	for c in cells():
		if c.y < 0:
			over = true
			return
		for gy in G:
			var row: int = (c.y * G + gy) * gw + c.x * G
			for gx in G:
				grains[row + gx] = piece_col + 1
	settling = true
	landed = true

## One sand step (call ~60 times a second while settling). Grains fall straight down if they can,
## else slide one grain diagonally. Returns how many grains moved. When nothing moves: look for
## clears; if none, the next piece comes.
func sand_step() -> int:
	var moved := 0
	var flip := rng.randi() & 1 == 1
	for y in range(gh - 2, -1, -1):
		var row: int = y * gw
		var below: int = row + gw
		for i in gw:
			var x: int = i if flip else gw - 1 - i
			var v: int = grains[row + x]
			if v == 0:
				continue
			if grains[below + x] == 0:
				grains[below + x] = v
				grains[row + x] = 0
				moved += 1
				continue
			var first := -1 if (x + y + int(flip)) % 2 == 0 else 1
			for dx in [first, -first]:
				var nx: int = x + dx
				if nx >= 0 and nx < gw and grains[below + nx] == 0 and grains[row + nx] == 0:
					grains[below + nx] = v
					grains[row + x] = 0
					moved += 1
					break
	if flash_steps > 0:
		flash_steps -= 1
		if flash_steps == 0:
			flash.fill(0)
	if moved == 0 and settling:
		var got := clear_spans()
		if got == 0:
			settling = false
			level = start_level + clears / 4
			if landed:
				landed = false
				_spawn()
	return moved

## Clear every same-colour patch that touches both side walls. Returns grains cleared.
func clear_spans() -> int:
	var seen := PackedByteArray()
	seen.resize(gw * gh)
	var total := 0
	for y in gh:
		var start: int = y * gw
		var v: int = grains[start]
		if v == 0 or seen[start] != 0:
			continue
		var patch := _flood(start, v, seen)
		var right := false
		for k in patch:
			if int(k) % gw == gw - 1:
				right = true
				break
		if right:
			for k in patch:
				grains[int(k)] = 0
				flash[int(k)] = 1
			total += patch.size()
	if total > 0:
		flash_steps = 18
		clears += 1
		cleared_grains += total
		# Bigger patches pay more than their size: a full row of one colour is about 360 grains.
		score += int(total * POINTS_PER_GRAIN * (1.0 + total / 600.0)) * level
		settling = true  # the sand above falls into the hole
	return total

func _flood(start: int, v: int, seen: PackedByteArray) -> PackedInt32Array:
	var out := PackedInt32Array()
	var stack := PackedInt32Array([start])
	seen[start] = 1
	while not stack.is_empty():
		var k: int = stack[stack.size() - 1]
		stack.resize(stack.size() - 1)
		out.append(k)
		var x := k % gw
		if x > 0 and seen[k - 1] == 0 and grains[k - 1] == v:
			seen[k - 1] = 1
			stack.append(k - 1)
		if x < gw - 1 and seen[k + 1] == 0 and grains[k + 1] == v:
			seen[k + 1] = 1
			stack.append(k + 1)
		if k >= gw and seen[k - gw] == 0 and grains[k - gw] == v:
			seen[k - gw] = 1
			stack.append(k - gw)
		if k + gw < gw * gh and seen[k + gw] == 0 and grains[k + gw] == v:
			seen[k + gw] = 1
			stack.append(k + gw)
	return out

func step_seconds() -> float:
	return maxf(0.1, 0.8 * pow(0.88, level - 1) * speed_scale)

# ---------- save ----------

func to_save() -> Dictionary:
	return {"w": w, "h": h, "colors": colors, "start_level": start_level, "speed": speed_scale,
		"grains": Marshalls.raw_to_base64(grains), "piece": piece, "col": piece_col, "rot": rot,
		"pos": [pos.x, pos.y], "next": next_piece, "next_col": next_col, "bag": bag.duplicate(),
		"score": score, "cleared": cleared_grains, "clears": clears, "level": level}

func from_save(d: Dictionary) -> bool:
	configure(int(d.get("w", 10)), int(d.get("h", 20)), int(d.get("start_level", 1)), float(d.get("speed", 1.0)), int(d.get("colors", COLOR_COUNT)))
	reset()
	var g := Marshalls.base64_to_raw(str(d.get("grains", "")))
	if g.size() != gw * gh:
		return false
	grains = g
	piece = int(d.get("piece", 0))
	piece_col = int(d.get("col", 0))
	rot = int(d.get("rot", 0))
	var p: Array = d.get("pos", [w / 2 - 2, 0])
	pos = Vector2i(int(p[0]), int(p[1]))
	next_piece = int(d.get("next", 0))
	next_col = int(d.get("next_col", 0))
	bag = []
	for v in d.get("bag", []):
		bag.append(int(v))
	score = int(d.get("score", 0))
	cleared_grains = int(d.get("cleared", 0))
	clears = int(d.get("clears", 0))
	level = int(d.get("level", start_level))
	over = false
	settling = true  # let any loose sand land first
	landed = false
	return true
