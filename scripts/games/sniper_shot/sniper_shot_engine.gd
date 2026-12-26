extends RefCounted

## Sniper Shot: the rules of a duel. No nodes, no clock: sniper_shot_game.gd runs time and calls in here.
##
## Two sides (0 = this player, 1 = the rival) face each other over the water. One side shoots SHOTS bullets
## while the other hides, then they swap, until somebody drops. Cover never comes back.
## Coordinates, the same for both sides: x along the shore (metres), y up, depth = distance from the hider's
## line towards the shooter. The hider moves on depth 0, everything she hides behind stands on depth WALL_D,
## the shooter's eye is at depth EYE_D. A shot is given as the point where it crosses the WALL_D plane.
## fire() is deterministic: the same cover, aim and body give the same result on both phones of an online duel.

const Data = preload("res://scripts/games/sniper_shot/sniper_shot_data.gd")

const HP := 100.0
const SHOTS := 3
const TURN_TIME := 18.0          # seconds to fire them; what is not fired is lost
const MAX_ROUNDS := 12           # after that the healthier one wins
const X_MAX := 6.8
const WALL_D := 1.0
const EYE_D := 27.0
const EYE_Y := 2.45
const CW := 0.4                  # one brick
const CH := 0.2
const BOND := 0.2                # every other row of bricks sits this much to the side
const CRATE := 0.9
const BARREL_R := 0.3
const BARREL_H := 0.92
const BLAST_R := 2.6             # an exploding barrel hurts this far
const BLAST_DMG := 42.0
enum {STAND, CROUCH, PRONE}
const SPEED := [2.6, 1.7, 0.95]
const HEAD_K := 2.0
const LIMB_K := 0.6
const THROUGH_K := 0.45          # she stood right behind the brick that was hit
## Owner 2026-12-25: shots took too much wall. Of the bricks in a bullet's (or a barrel's) reach only the nearest
## 58% break; with the bricks that then fall that is about 30% fewer a shot over the six rifles (measured:
## 18% to 46% fewer, the heavy rifles lose most).
const WALL_K := 0.58
const BARREL_WALL := 1.05        # how far an exploding barrel reaches into a wall (metres)
const MONEY := 3                 # bundles lying in the open each time you hide
const MONEY_COINS := 5

var arena := 0
var hp := [HP, HP]
var hp_max := [HP, HP]
var dmg := [25.0, 25.0]
var blast := [0.60, 0.60]
var turn := 0                    # who shoots
var shots_left := SHOTS
var round_no := 1
var first := 0
var cover := [{}, {}]            # {walls: [{x, cols, rows, cells: PackedByteArray}], crates: [{x, hp: [..]}], barrels: [{x, on}]}
var body := [{"x": 0.0, "stance": STAND, "dir": 1}, {"x": 0.0, "stance": STAND, "dir": 1}]
var tally := [{"shots": 0, "hits": 0, "heads": 0, "barrels": 0, "bricks": 0, "dealt": 0.0}, {"shots": 0, "hits": 0, "heads": 0, "barrels": 0, "bricks": 0, "dealt": 0.0}]

func setup(p_arena: int, p_first: int = 0) -> void:
	arena = p_arena
	first = p_first
	turn = p_first
	var a: Dictionary = Data.ARENAS[arena]
	for s in 2:
		var walls := []
		for w in a.walls:
			var cells := PackedByteArray()
			var cols := roundi(float(w[1]) / CW)
			var rows := roundi(float(w[2]) / CH)
			cells.resize(cols * rows)
			cells.fill(1)
			walls.append({"x": float(w[0]), "cols": cols, "rows": rows, "cells": cells})
		var crates := []
		for c in a.crates:
			var h := []
			for i in int(c[1]):
				h.append(2)
			crates.append({"x": float(c[0]), "hp": h})
		var barrels := []
		for b in a.barrels:
			barrels.append({"x": float(b), "on": true})
		cover[s] = {"walls": walls, "crates": crates, "barrels": barrels}

# ---------- geometry ----------

## The point on the hider's line behind a point of the cover plane, seen from the shooter's eye, and back.
static func behind(a: Vector2) -> Vector2:
	var eye := Vector2(0, EYE_Y)
	return eye + (a - eye) * (EYE_D / (EYE_D - WALL_D))

static func in_front(q: Vector2) -> Vector2:
	var eye := Vector2(0, EYE_Y)
	return eye + (q - eye) * ((EYE_D - WALL_D) / EYE_D)

## Which brick of a wall holds this point: index into cells, -1 none.
static func cell_at(w: Dictionary, a: Vector2) -> int:
	var r := floori(a.y / CH)
	var c := floori((a.x - float(w.x) - (r % 2 - 0.5) * BOND) / CW + int(w.cols) * 0.5)
	if c < 0 or r < 0 or c >= int(w.cols) or r >= int(w.rows):
		return -1
	return r * int(w.cols) + c

static func cell_pos(w: Dictionary, i: int) -> Vector2:
	var cols := int(w.cols)
	var row := i / cols
	return Vector2(float(w.x) + (i % cols + 0.5 - cols * 0.5) * CW + (row % 2 - 0.5) * BOND, (row + 0.5) * CH)

## What a point of the cover plane belongs to: ["barrel", i], ["crate", i, level], ["wall", i, cell] or [].
func what_at(side: int, a: Vector2) -> Array:
	var cv: Dictionary = cover[side]
	for i in cv.barrels.size():
		if cv.barrels[i].on and absf(a.x - cv.barrels[i].x) < BARREL_R and a.y >= 0.0 and a.y < BARREL_H:
			return ["barrel", i]
	for i in cv.crates.size():
		var k: Dictionary = cv.crates[i]
		if absf(a.x - k.x) < CRATE * 0.5 and a.y >= 0.0 and a.y < CRATE * k.hp.size():
			return ["crate", i, floori(a.y / CRATE)]
	for i in cv.walls.size():
		var n := cell_at(cv.walls[i], a)
		if n >= 0 and cv.walls[i].cells[n] == 1:
			return ["wall", i, n]
	return []

## Her body as shapes on her line: [part, from, to, radius]. Lying down she is long and low, head towards dir.
static func shapes(b: Dictionary) -> Array:
	var x := float(b.x)
	var d := float(b.dir)
	match int(b.stance):
		STAND:
			return [["head", Vector2(x, 1.64), Vector2(x, 1.68), 0.125], ["body", Vector2(x, 1.02), Vector2(x, 1.36), 0.17],
				["limb", Vector2(x - 0.11, 0.1), Vector2(x - 0.09, 0.85), 0.085], ["limb", Vector2(x + 0.11, 0.1), Vector2(x + 0.09, 0.85), 0.085],
				["limb", Vector2(x - 0.25, 0.85), Vector2(x - 0.21, 1.36), 0.06], ["limb", Vector2(x + 0.25, 0.85), Vector2(x + 0.21, 1.36), 0.06]]
		CROUCH:
			return [["head", Vector2(x + d * 0.10, 1.12), Vector2(x + d * 0.10, 1.16), 0.125], ["body", Vector2(x - d * 0.02, 0.58), Vector2(x + d * 0.05, 0.88), 0.18],
				["limb", Vector2(x - 0.17, 0.1), Vector2(x - 0.12, 0.48), 0.10], ["limb", Vector2(x + 0.17, 0.1), Vector2(x + 0.12, 0.48), 0.10]]
	return [["head", Vector2(x + d * 0.72, 0.24), Vector2(x + d * 0.76, 0.24), 0.125], ["body", Vector2(x + d * 0.05, 0.17), Vector2(x + d * 0.48, 0.17), 0.16],
		["limb", Vector2(x - d * 0.85, 0.10), Vector2(x - d * 0.05, 0.13), 0.10]]

## "" or the part a point on her line touches (head first).
static func part_at(b: Dictionary, q: Vector2) -> String:
	for s in shapes(b):
		var p := Geometry2D.get_closest_point_to_segment(q, s[1], s[2])
		if p.distance_to(q) <= s[3]:
			return s[0]
	return ""

## 0..1: how much of her the shooter can see. Head and chest count double.
func seen(side: int, b: Dictionary) -> float:
	var all := 0.0
	var open := 0.0
	for s in shapes(b):
		var k := 1.0 if s[0] == "limb" else 2.0
		for u in [0.0, 0.5, 1.0]:
			all += k
			if what_at(side, in_front((s[1] as Vector2).lerp(s[2], u))).is_empty():
				open += k
	return open / all

# ---------- shooting ----------

## `shooter` fires at the point `a` of the other side's cover plane. Returns everything that happened, in order:
## {target, a, kind: "hit" / "wall" / "crate" / "barrel" / "miss", part, dmg, through, bricks: [[wall, cell]..],
##  crates: [[i, level, broken]..], blasts: [barrel..], blast_dmg, dead}
func fire(shooter: int, a: Vector2) -> Dictionary:
	var t := 1 - shooter
	var b: Dictionary = body[t]
	var r := {"target": t, "a": a, "kind": "miss", "part": "", "dmg": 0.0, "through": false, "bricks": [], "crates": [], "blasts": [], "blast_dmg": 0.0, "dead": false}
	shots_left = maxi(0, shots_left - 1)
	tally[shooter].shots += 1
	var w := what_at(t, a)
	var part := part_at(b, behind(a))
	if w.is_empty():
		if part != "":
			r.kind = "hit"
	else:
		r.kind = w[0]
		match w[0]:
			"wall":
				_break(t, a, blast[shooter], r)
				r.through = part != ""
			"crate":
				_hit_crate(t, w[1], w[2], 1, r)
				r.through = part != ""
			"barrel":
				_explode(t, w[1], r)
	if part != "" and w.is_empty() or r.through:
		r.part = part
		r.dmg = dmg[shooter] * (HEAD_K if part == "head" else (LIMB_K if part == "limb" else 1.0)) * (THROUGH_K if r.through else 1.0)
	r.dmg = float(roundi(r.dmg))
	r.blast_dmg = float(roundi(r.blast_dmg))
	var total: float = minf(hp[t], r.dmg + r.blast_dmg)
	hp[t] = maxf(0.0, hp[t] - r.dmg - r.blast_dmg)
	r.dead = hp[t] <= 0.0
	tally[shooter].dealt += total
	if total > 0.0:
		tally[shooter].hits += 1
	if r.part == "head" and not r.through:
		tally[shooter].heads += 1
	tally[shooter].barrels += r.blasts.size()
	tally[shooter].bricks += r.bricks.size()
	return r

func _break(side: int, a: Vector2, rad: float, r: Dictionary) -> void:
	for i in cover[side].walls.size():
		var w: Dictionary = cover[side].walls[i]
		var near := []                 # [how far, which brick]: the brick that was hit first, then outwards
		var at := cell_at(w, a)
		for n in w.cells.size():
			if w.cells[n] == 1:
				var d := cell_pos(w, n).distance_to(a)
				if d <= rad or at == n:
					near.append([0.0 if at == n else d, n])
		if near.is_empty():
			continue
		near.sort_custom(_nearer)
		for k in maxi(1, roundi(near.size() * WALL_K)):
			w.cells[near[k][1]] = 0
			r.bricks.append([i, near[k][1]])
		_settle(i, w, r)

static func _nearer(x: Array, y: Array) -> bool:
	return x[0] < y[0] or (x[0] == y[0] and x[1] < y[1])

## Bricks with nothing under them come down: a brick holds when one of the three below holds, or when it
## hangs at most two bricks out from one that does.
func _settle(i: int, w: Dictionary, r: Dictionary) -> void:
	var cols := int(w.cols)
	var ok := PackedByteArray()
	ok.resize(w.cells.size())
	for row in int(w.rows):
		var base := row * cols
		for c in cols:
			if w.cells[base + c] == 0:
				continue
			if row == 0:
				ok[base + c] = 1
				continue
			for d in [-1, 0, 1]:
				if c + d >= 0 and c + d < cols and ok[base - cols + c + d] > 0:
					ok[base + c] = 1
		for step in 2:
			var now := ok.duplicate()
			for c in cols:
				if w.cells[base + c] == 1 and ok[base + c] == 0:
					if (c > 0 and now[base + c - 1] > 0) or (c < cols - 1 and now[base + c + 1] > 0):
						ok[base + c] = 1
	for n in w.cells.size():
		if w.cells[n] == 1 and ok[n] == 0:
			w.cells[n] = 0
			r.bricks.append([i, n])

func _hit_crate(side: int, i: int, level: int, power: int, r: Dictionary) -> void:
	var h: Array = cover[side].crates[i].hp
	h[level] -= power
	var gone: bool = h[level] <= 0
	r.crates.append([i, level, gone])
	if gone:
		h.remove_at(level)      # the one above drops down

func _explode(side: int, i: int, r: Dictionary) -> void:
	var cv: Dictionary = cover[side]
	if not cv.barrels[i].on:
		return
	cv.barrels[i].on = false
	r.blasts.append(i)
	var at := Vector2(cv.barrels[i].x, 0.5)
	var near := 99.0
	for s in shapes(body[side]):
		near = minf(near, Geometry2D.get_closest_point_to_segment(at, s[1], s[2]).distance_to(at))
	if near < BLAST_R:
		r.blast_dmg += BLAST_DMG * clampf(1.15 - near / BLAST_R, 0.0, 1.0)
	_break(side, at, BARREL_WALL, r)
	for k in cv.crates.size():
		if absf(cv.crates[k].x - at.x) < 1.5 and not cv.crates[k].hp.is_empty():
			_hit_crate(side, k, 0, 2, r)
	for k in cv.barrels.size():
		if cv.barrels[k].on and absf(cv.barrels[k].x - at.x) < 1.6:
			_explode(side, k, r)

# ---------- turns ----------

func turn_over() -> bool:
	return shots_left <= 0 or winner() != -1

## The other side shoots now.
func next_turn() -> void:
	turn = 1 - turn
	shots_left = SHOTS
	if turn == first:
		round_no += 1

## -1 going on, 0 / 1 the winner, 2 a draw.
func winner() -> int:
	if hp[0] <= 0.0:
		return 1
	if hp[1] <= 0.0:
		return 0
	if round_no > MAX_ROUNDS:
		var a: float = hp[0] / hp_max[0]
		var b: float = hp[1] / hp_max[1]
		return 2 if is_equal_approx(a, b) else (0 if a > b else 1)
	return -1

func move(side: int, dx: float, dt: float, k: float = 1.0) -> void:
	var b: Dictionary = body[side]
	if absf(dx) > 0.05:
		b.dir = 1 if dx > 0.0 else -1
		b.x = clampf(b.x + clampf(dx, -1.0, 1.0) * SPEED[int(b.stance)] * k * dt, -X_MAX, X_MAX)

## Where money lies while `side` hides: spots with no cover left in front, spread out.
func money_spots(side: int, rng: RandomNumberGenerator) -> Array:
	var open := []
	var x := -X_MAX + 0.4
	while x < X_MAX - 0.3:
		open.append([seen(side, {"x": x, "stance": CROUCH, "dir": 1}) + rng.randf() * 0.35, x])
		x += 0.3
	open.sort_custom(func(p, q): return p[0] > q[0])
	var out := []
	for o in open:
		if out.size() >= MONEY:
			break
		var far := true
		for u in out:
			far = far and absf(u - o[1]) > 2.4
		if far and absf(o[1] - body[side].x) > 1.0:
			out.append(o[1])
	return out

# ---------- the computer ----------

## The cover of one side as a small picture (0.1 m a square, 1 = something stands there): asking this is far
## cheaper than what_at(), and best_hide() asks thousands of times.
const MASK_W := 180
const MASK_H := 26
func _mask(side: int) -> PackedByteArray:
	var m := PackedByteArray()
	m.resize(MASK_W * MASK_H)
	var cv: Dictionary = cover[side]
	for w in cv.walls:
		for n in w.cells.size():
			if w.cells[n] == 1:
				var p := cell_pos(w, n)
				_fill(m, p.x - CW * 0.5, p.y - CH * 0.5, CW, CH)
	for k in cv.crates:
		_fill(m, k.x - CRATE * 0.5, 0.0, CRATE, CRATE * k.hp.size())
	for b in cv.barrels:
		if b.on:
			_fill(m, b.x - BARREL_R, 0.0, BARREL_R * 2.0, BARREL_H)
	return m

static func _fill(m: PackedByteArray, x: float, y: float, w: float, h: float) -> void:
	var x0 := maxi(0, roundi(x * 10.0) + MASK_W / 2)
	var x1 := mini(MASK_W, roundi((x + w) * 10.0) + MASK_W / 2)
	for r in range(maxi(0, roundi(y * 10.0)), mini(MASK_H, roundi((y + h) * 10.0))):
		for c in range(x0, x1):
			m[r * MASK_W + c] = 1

static func _seen_on(m: PackedByteArray, b: Dictionary) -> float:
	var all := 0.0
	var open := 0.0
	var f := (EYE_D - WALL_D) / EYE_D
	for s in shapes(b):
		var k := 1.0 if s[0] == "limb" else 2.0
		var p0: Vector2 = s[1]
		var p1: Vector2 = s[2]
		for u in [0.0, 0.5, 1.0]:
			all += k
			var c := int(floorf(lerpf(p0.x, p1.x, u) * f * 10.0)) + MASK_W / 2
			var r := int(floorf((EYE_Y + (lerpf(p0.y, p1.y, u) - EYE_Y) * f) * 10.0))
			if c < 0 or c >= MASK_W or r < 0 or r >= MASK_H or m[r * MASK_W + c] == 0:
				open += k
	return open / all

## Where the computer should hide on `side`: {x, stance}. Low skill settles for worse places.
func best_hide(side: int, skill: float, rng: RandomNumberGenerator) -> Dictionary:
	var best := {"x": float(body[side].x), "stance": CROUCH}
	var top := -99.0
	var m := _mask(side)
	var x := -X_MAX + 0.3 + rng.randf() * 0.4
	while x <= X_MAX - 0.3:
		for st in [STAND, CROUCH, PRONE]:
			var v := -_seen_on(m, {"x": x, "stance": st, "dir": 1 if x > body[side].x else -1}) * 3.0
			v -= absf(x - body[side].x) * 0.05
			for b in cover[side].barrels:
				if b.on:
					v -= maxf(0.0, 1.0 - absf(b.x - x) / BLAST_R) * (0.2 + skill)
			v += rng.randf() * lerpf(2.2, 0.35, skill)
			v += [0.12, 0.10, 0.0][st]
			if v > top:
				top = v
				best = {"x": x, "stance": st}
		x += 0.4
	return best

## Where the computer aims on the cover plane of `side`, given where it last saw her (known) and how sure it is.
func best_aim(side: int, known: Vector2, skill: float, rng: RandomNumberGenerator) -> Vector2:
	var b: Dictionary = body[side]
	var vis := seen(side, b)
	if vis > lerpf(0.30, 0.08, skill):
		# she can be seen: the best open part
		var pick := []
		for s in shapes(b):
			var p := in_front((s[1] as Vector2).lerp(s[2], 0.5))
			if what_at(side, p).is_empty():
				var want: float = {"head": lerpf(0.3, 1.6, skill), "body": 1.2, "limb": 0.5}[s[0]]
				pick.append([want + rng.randf() * 0.6, p])
		if not pick.is_empty():
			pick.sort_custom(func(p, q): return p[0] > q[0])
			return pick[0][1]
	# a barrel close to where she must be
	for k in cover[side].barrels:
		if k.on and absf(k.x - known.x) < lerpf(0.9, 1.7, skill) and rng.randf() < lerpf(0.25, 0.8, skill):
			return Vector2(k.x, 0.45)
	# otherwise the cover she is probably behind
	return Vector2(known.x + rng.randfn(0.0, lerpf(1.3, 0.45, skill)), clampf(known.y + rng.randfn(0.0, 0.25), 0.15, 2.0))

## How far the computer's bullet lands from where it aimed (metres, one standard deviation).
static func cpu_spread(skill: float) -> float:
	return lerpf(0.42, 0.085, skill)

# ---------- keeping a duel ----------

func state() -> Dictionary:
	var cv := []
	for s in 2:
		var ws := []
		for w in cover[s].walls:
			ws.append({"x": w.x, "cols": w.cols, "rows": w.rows, "cells": Marshalls.raw_to_base64(w.cells)})
		cv.append({"walls": ws, "crates": cover[s].crates.duplicate(true), "barrels": cover[s].barrels.duplicate(true)})
	return {"v": 1, "arena": arena, "hp": hp.duplicate(), "hp_max": hp_max.duplicate(), "dmg": dmg.duplicate(), "blast": blast.duplicate(), "turn": turn,
		"shots": shots_left, "round": round_no, "first": first, "cover": cv, "body": body.duplicate(true), "tally": tally.duplicate(true)}

func restore(d: Dictionary) -> bool:
	if int(d.get("v", 0)) != 1 or not d.has("cover") or int(d.get("arena", -1)) < 0 or int(d.arena) >= Data.ARENAS.size():
		return false
	setup(int(d.arena), int(d.first))
	for s in 2:
		hp[s] = float(d.hp[s])
		hp_max[s] = float(d.hp_max[s])
		dmg[s] = float(d.dmg[s])
		blast[s] = float(d.blast[s])
		body[s] = {"x": float(d.body[s].x), "stance": int(d.body[s].stance), "dir": int(d.body[s].dir)}
		for k in tally[s]:
			tally[s][k] = float(d.tally[s].get(k, 0)) if k == "dealt" else int(d.tally[s].get(k, 0))
		var from: Dictionary = d.cover[s]
		for i in mini(from.walls.size(), cover[s].walls.size()):
			var c := Marshalls.base64_to_raw(str(from.walls[i].cells))
			if c.size() == cover[s].walls[i].cells.size():
				cover[s].walls[i].cells = c
		for i in mini(from.crates.size(), cover[s].crates.size()):
			var h := []
			for v in from.crates[i].hp:
				h.append(int(v))
			cover[s].crates[i].hp = h
		for i in mini(from.barrels.size(), cover[s].barrels.size()):
			cover[s].barrels[i].on = bool(from.barrels[i].on)
	turn = int(d.turn)
	shots_left = int(d.shots)
	round_no = int(d.round)
	return true
