extends RefCounted

## Ball Drop Reloaded (owner 2026-12-01): the ball bounces down a 3D screw-shaped
## pillar. The pillar carries rings of slabs that wind round it like a screw
## thread; each ring has gaps (fall through to the next ring) and, deeper and on
## later levels, traps (spiked slabs: lose a heart). Drag (or arrow keys) to turn
## the pillar under the ball. The bottom ring of each level is the gold goal.
## Pure logic, no Nodes, headless-testable.
##
## Angles: the ball always sits at world angle 0 (in front, towards the camera).
## Ring r's slab k covers local angles [k, k+1) * SEG_W; local angle a sits at world
## angle a + angle + ring.twist + ring.rot. Ring i's top is at height -i * RING_H.

const SEGS := 12
const SEG_W := TAU / SEGS
const RING_H := 2.4        # ring spacing (owner 2026-12-09: was 1.6, platforms too close together)
const BALL_R := 0.28
const GRAVITY := 22.0
const BASE_JUMP := 8.6     # bounce speed; the Shop's Jump Power adds 6% a rank
const HEARTS := 3
const TWIST := 0.55        # each ring turns this much more than the one above: the screw
const SOLID := 0
const GAP := 1
const TRAP := 2
const GOAL := 3

var rng := RandomNumberGenerator.new()
var rings: Array = []      # {"segs": PackedInt32Array, "twist": float, "rot": float, "spin": float}
var level := 1
var angle := 0.0           # how far the pillar is turned
var y := 0.0               # ball centre height
var vy := 0.0
var next_ring := 0         # the ring the ball will meet next going down
var hearts := HEARTS
var jump := BASE_JUMP
var streak := 0            # rings fallen through without a bounce
var best_streak := 0
var score := 0
var passed := 0            # rings fallen through this level
var traps_hit := 0
var shield := false        # a help: the next trap does nothing
var over := false
var won := false
var events: Array = []     # what happened since the UI last looked: "bounce", "pass", "trap", "smash", "goal", "dead"

func reset(lvl: int, jump_rank: int = 0, seed: int = 0) -> void:
	level = maxi(1, lvl)
	rng.seed = seed if seed != 0 else 9173 + level * 7919
	jump = BASE_JUMP * (1.0 + 0.06 * jump_rank)
	rings.clear()
	var n := ring_count(level)
	for i in n:
		rings.append(_make_ring(i, n))
	angle = 0.0
	# Start over a slab of ring 0, just above it.
	for k in SEGS:
		if rings[0].segs[seg_index(0, -float(k) * SEG_W - SEG_W * 0.5)] == SOLID:
			angle = -float(k) * SEG_W - SEG_W * 0.5
			break
	y = BALL_R + 1.2
	vy = 0.0
	next_ring = 0
	hearts = HEARTS
	streak = 0
	best_streak = 0
	score = 0
	passed = 0
	traps_hit = 0
	shield = false
	over = false
	won = false
	events.clear()

static func ring_count(lvl: int) -> int:
	return mini(14 + lvl * 2, 44)

func _make_ring(i: int, n: int) -> Dictionary:
	var segs := PackedInt32Array()
	segs.resize(SEGS)
	segs.fill(SOLID)
	var ring := {"segs": segs, "twist": float(i) * TWIST, "rot": 0.0, "spin": 0.0}
	if i == n - 1:
		segs.fill(GOAL)
		ring.segs = segs
		return ring
	var d := float(level - 1) + float(i) / float(n) * 2.0   # how hard this ring is
	# One opening of 2..3 slabs (narrower later), sometimes a second one of 1.
	var gw := 3 if d < 3.0 else 2
	var g0 := rng.randi() % SEGS
	for k in gw:
		segs[(g0 + k) % SEGS] = GAP
	if rng.randf() < 0.35:
		segs[(g0 + 6) % SEGS] = GAP
	# Traps: none on the first rings of level 1, then more as it gets deeper.
	if i >= 2 or level > 1:
		var traps := clampi(int(d * 0.8) + (1 if rng.randf() < 0.5 else 0), 0, 5)
		if level == 1 and i < 5:
			traps = mini(traps, 1)
		for t in traps:
			var k := rng.randi() % SEGS
			if segs[k] == SOLID:
				segs[k] = TRAP
	# Later levels: some rings turn on their own.
	if level >= 3 and rng.randf() < minf(0.15 + level * 0.04, 0.5):
		ring.spin = rng.randf_range(0.4, 0.8 + level * 0.05) * (1.0 if rng.randf() < 0.5 else -1.0)
	ring.segs = segs
	return ring

func ring_top(i: int) -> float:
	return -float(i) * RING_H

## Which slab of ring i is under world angle 0 when the pillar is turned to `ang`.
func seg_index(i: int, ang: float) -> int:
	var r: Dictionary = rings[i]
	var a := fposmod(-ang - float(r.twist) - float(r.rot), TAU)
	return int(a / SEG_W) % SEGS

func under(i: int) -> int:
	return rings[i].segs[seg_index(i, angle)]

func turn(d: float) -> void:
	if not over:
		angle += d

func step(dt: float) -> void:
	if over:
		return
	for r in rings:
		r.rot = float(r.rot) + float(r.spin) * dt
	vy -= GRAVITY * dt
	y += vy * dt
	if next_ring >= rings.size():
		return
	var top := ring_top(next_ring)
	if vy > 0.0 or y - BALL_R > top:
		return
	var kind := under(next_ring)
	if kind == GAP or (kind != GOAL and streak >= 3):
		# Fall through (three in a row smashes through whatever is next, once).
		if kind != GAP:
			events.append("smash")
		streak += 1
		best_streak = maxi(best_streak, streak)
		passed += 1
		score += streak
		if kind != GAP:
			streak = 0   # a smash uses the streak up
		next_ring += 1
		events.append("pass")
		return
	y = top + BALL_R
	vy = jump
	if kind == GOAL:
		won = true
		over = true
		score += 10 + level
		events.append("goal")
		return
	if kind == TRAP:
		streak = 0
		if shield:
			shield = false
			events.append("bounce")
			return
		hearts -= 1
		traps_hit += 1
		events.append("trap")
		if hearts <= 0:
			over = true
			events.append("dead")
		return
	streak = 0
	events.append("bounce")

## 0..1 down the level, for the progress bar.
func progress() -> float:
	return clampf(float(next_ring) / float(maxi(1, rings.size() - 1)), 0.0, 1.0)
