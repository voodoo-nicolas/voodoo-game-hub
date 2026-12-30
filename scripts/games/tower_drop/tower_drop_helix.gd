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
##
## 2026-12-29 (owner: "expand this game"): eight worlds of ten levels, each with its own trick
## (WORLD_*), new slabs (CRACK, BOOST, ZAP, DOOR, WARP), crystals to collect, three stars a level,
## and The Abyss: rings without end and a laser grid coming down behind the ball (reset_endless).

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
const CRACK := 4           # holds one bounce, then it is a gap
const BOOST := 5           # a spring: throws the ball half as high again
const ZAP := 6             # electric: a trap while the current is on (zap_on), else solid
const DOOR := 7            # a shutter: a gap while it is open (door_open), else solid
const WARP := 8            # a portal: the ball shoots through WARP_RINGS rings

## The worlds, in order; ten levels each, then round again (harder, every trick mixed in).
const WORLD_CITY := 0      # traps and gaps, the basics
const WORLD_LAVA := 1      # cracked slabs, springs
const WORLD_ICE := 2       # the pillar glides on after you let go
const WORLD_JUNGLE := 3    # shutters
const WORLD_SEA := 4       # the ball floats: low gravity
const WORLD_STORM := 5     # electric slabs
const WORLD_SPACE := 6     # portals
const WORLD_CLOCK := 7     # rings that turn a notch on every tick
const WORLDS := 8
const PER_WORLD := 10
const DEEP_RINGS := 20     # The Abyss: rings per world
const WARP_RINGS := 3
const BOOST_K := 1.24      # speed; about 1.5 times the height
const GEMS := 5            # crystals in a level
const GEM_UP := 0.75       # how high a crystal hangs over its slab
const ZAP_ON := 1.1
const ZAP_OFF := 1.7
const DOOR_OPEN := 1.5
const DOOR_SHUT := 1.3
const TICK := 1.6          # Clockwork: seconds between two notches
const TICK_MOVE := 0.22    # and how long a notch takes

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
var events: Array = []     # what happened since the UI last looked: "bounce", "pass", "trap", "smash", "goal", "dead", "crack", "boost", "warp", "gem", "heart", "shield", "zap", "laser"
var world := 0
var endless := false
var clock := 0.0
var gravity := GRAVITY
var glide := 0.0           # ice: how fast the pillar still turns
var turned := 0.0          # turned by hand since the last step
var warping := 0           # rings the ball still shoots through
var gems := 0              # crystals collected
var gems_all := 0
var laser := INF           # The Abyss: the grid's height
var laser_speed := 0.0
var magnet := 0            # Shop: crystals come from this many slabs away
var broke := -1            # ring whose slabs changed since the view last looked

func reset(lvl: int, jump_rank: int = 0, seed: int = 0) -> void:
	level = maxi(1, lvl)
	endless = false
	world = world_of(level)
	rng.seed = seed if seed != 0 else 9173 + level * 7919
	rings.clear()
	var n := ring_count(level)
	for i in n:
		rings.append(_make_ring(i, n))
	_place_gems(n)
	_begin(jump_rank)

## The Abyss: no end; a new world every DEEP_RINGS rings, the laser grid behind the ball.
func reset_endless(seed: int = 0, jump_rank: int = 0) -> void:
	level = 1
	endless = true
	world = 0
	rng.seed = seed if seed != 0 else randi()
	rings.clear()
	for i in 14:
		_add_deep_ring()
	_begin(jump_rank)
	laser = y + 9.0
	laser_speed = 0.55

func _begin(jump_rank: int) -> void:
	gravity = GRAVITY
	jump = BASE_JUMP * (1.0 + 0.06 * jump_rank)
	_enter_world(jump_rank)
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
	clock = 0.0
	glide = 0.0
	turned = 0.0
	warping = 0
	gems = 0
	laser = INF
	broke = -1
	events.clear()

var _rank := 0

## Deep Sea: the ball floats. Its bounce keeps its height, it only takes longer.
func _enter_world(jump_rank: int) -> void:
	_rank = jump_rank
	gravity = GRAVITY * (0.62 if world == WORLD_SEA else 1.0)
	jump = BASE_JUMP * (1.0 + 0.06 * jump_rank) * sqrt(gravity / GRAVITY)

static func world_of(lvl: int) -> int:
	return ((maxi(1, lvl) - 1) / PER_WORLD) % WORLDS

static func ring_count(lvl: int) -> int:
	# Until 2026-12-29: mini(14 + lvl * 2, 44). Each world starts shorter again than the last one ended.
	var w := (maxi(1, lvl) - 1) / PER_WORLD
	return mini(14 + w * 2 + ((maxi(1, lvl) - 1) % PER_WORLD) * 2, 46)

## What ring i's world has besides gaps and traps: [kind, chance per ring, most in a ring].
static func _tricks(w: int, lvl: int, deep: bool) -> Array:
	var t: Array = []
	match w:
		WORLD_CITY:
			t = [[CRACK, 0.25, 1]] if lvl > 5 else []
		WORLD_LAVA:
			t = [[CRACK, 0.75, 3], [BOOST, 0.25, 1]]
		WORLD_ICE:
			t = [[CRACK, 0.35, 2], [BOOST, 0.2, 1]]
		WORLD_JUNGLE:
			t = [[DOOR, 0.65, 2], [CRACK, 0.2, 1]]
		WORLD_SEA:
			t = [[BOOST, 0.4, 2], [DOOR, 0.25, 1]]
		WORLD_STORM:
			t = [[ZAP, 0.75, 3], [CRACK, 0.2, 1]]
		WORLD_SPACE:
			t = [[WARP, 0.16, 1], [ZAP, 0.35, 2], [BOOST, 0.2, 1]]
		WORLD_CLOCK:
			t = [[DOOR, 0.35, 2], [CRACK, 0.3, 2]]
	if lvl > WORLDS * PER_WORLD or deep:   # round again: everything turns up everywhere
		t = t + [[CRACK, 0.25, 1], [ZAP, 0.2, 1], [WARP, 0.05, 1]]
	return t

func _make_ring(i: int, n: int) -> Dictionary:
	var segs := PackedInt32Array()
	segs.resize(SEGS)
	segs.fill(SOLID)
	var ring := {"segs": segs, "twist": float(i) * TWIST, "rot": 0.0, "spin": 0.0, "world": world, "tick": 0, "item": -1, "seg": 0}
	if i == n - 1:
		segs.fill(GOAL)
		ring.segs = segs
		return ring
	# var d := float(level - 1) + float(i) / float(n) * 2.0   (until 2026-12-29: straight up, everything at its hardest from level 7)
	var in_world := (level - 1) % PER_WORLD
	var lap := (level - 1) / PER_WORLD
	var d: float = float(in_world) * 0.55 + lap * 0.8 + float(i) / float(maxi(1, n)) * 2.0
	if endless:
		d = 1.0 + float(i) * 0.055
	_fill_ring(ring, i, d)
	return ring

## One ring's gaps, traps and the world's own slabs; `d` is how hard it is (0 easy .. 8).
func _fill_ring(ring: Dictionary, i: int, d: float) -> void:
	var segs: PackedInt32Array = ring.segs
	# One opening of 2..3 slabs (narrower later), sometimes a second one of 1.
	var gw := 3 if d < 3.0 else 2
	var g0 := rng.randi() % SEGS
	for k in gw:
		segs[(g0 + k) % SEGS] = GAP
	if rng.randf() < 0.35:
		segs[(g0 + 6) % SEGS] = GAP
	# Traps: none on the first rings of level 1, then more as it gets deeper.
	if i >= 2 or (level > 1 and i > 0):
		var traps := clampi(int(d * 0.8) + (1 if rng.randf() < 0.5 else 0), 0, 4)
		if level == 1 and i < 5:
			traps = mini(traps, 1)
		_scatter(segs, TRAP, traps)
	if i > 0:
		for t in _tricks(int(ring.world), level, endless and i > DEEP_RINGS * 3):
			if rng.randf() < float(t[1]) + (0.15 if i == 1 else 0.0):
				_scatter(segs, int(t[0]), 1 + rng.randi() % int(t[2]))
	# Always somewhere to stand: at least three plain slabs.
	var plain := 0
	for k in SEGS:
		plain += 1 if segs[k] == SOLID else 0
	for k in SEGS:
		if plain >= 3:
			break
		if segs[k] == TRAP or segs[k] == ZAP:
			segs[k] = SOLID
			plain += 1
	# Later levels: some rings turn on their own (Clockwork: a notch on every tick).
	if int(ring.world) == WORLD_CLOCK:
		if i > 0 and rng.randf() < 0.6:
			ring.tick = 1 if rng.randf() < 0.5 else -1
	elif d >= 1.6 and i > 1 and rng.randf() < minf(0.1 + d * 0.05, 0.4):
		ring.spin = rng.randf_range(0.4, 0.75 + d * 0.06) * (1.0 if rng.randf() < 0.5 else -1.0)
	ring.segs = segs

func _scatter(segs: PackedInt32Array, kind: int, n: int) -> void:
	for t in n:
		var k := rng.randi() % SEGS
		if segs[k] == SOLID:
			segs[k] = kind

const NONE := -1
const GEM := 0
const HEART := 1
const SHIELD := 2

func _item_on(ring: Dictionary, item: int) -> void:
	var spots: Array = []
	for k in SEGS:
		if ring.segs[k] == SOLID:
			spots.append(k)
	if spots.is_empty():
		return
	ring.item = item
	ring.seg = spots[rng.randi() % spots.size()]

## Five crystals spread down the level; one heart or shield in the second half from level 4.
func _place_gems(n: int) -> void:
	gems_all = GEMS
	for g in GEMS:
		var lo := 1 + g * (n - 2) / GEMS
		var hi := (g + 1) * (n - 2) / GEMS
		_item_on(rings[lo + rng.randi() % maxi(1, hi - lo + 1)], GEM)
	if level >= 4 and rng.randf() < 0.6:
		var i := n / 2 + rng.randi() % maxi(1, n / 2 - 2)
		if int(rings[i].item) == NONE:
			_item_on(rings[i], HEART if rng.randf() < 0.5 else SHIELD)

func _add_deep_ring() -> void:
	var i := rings.size()
	var was := world
	world = (i / DEEP_RINGS) % WORLDS
	var r := _make_ring(i, i + 1000)
	world = was
	if i > 1:
		var roll := rng.randf()
		if roll < 0.3:
			_item_on(r, GEM)
		elif roll < 0.33:
			_item_on(r, HEART)
		elif roll < 0.36:
			_item_on(r, SHIELD)
	rings.append(r)

func ring_top(i: int) -> float:
	return -float(i) * RING_H

## Which slab of ring i is under world angle 0 when the pillar is turned to `ang`.
func seg_index(i: int, ang: float) -> int:
	var r: Dictionary = rings[i]
	var a := fposmod(-ang - float(r.twist) - float(r.rot), TAU)
	return int(a / SEG_W) % SEGS

## The electric slabs' beat: 0 off .. 1 on (rises over the last 0.45 s before the shock: the warning).
func zap() -> float:
	var t := fposmod(clock, ZAP_ON + ZAP_OFF)
	if t < ZAP_ON:
		return 1.0
	return clampf((t - ZAP_ON - (ZAP_OFF - 0.45)) / 0.45, 0.0, 1.0) * 0.6

func zap_on() -> bool:
	return fposmod(clock, ZAP_ON + ZAP_OFF) < ZAP_ON

## The shutters: 0 shut .. 1 open, sliding for 0.2 s at each end.
func door() -> float:
	var t := fposmod(clock, DOOR_OPEN + DOOR_SHUT)
	return clampf(minf(t, DOOR_OPEN - t) / 0.2, 0.0, 1.0)

func door_open() -> bool:
	return door() > 0.5

## What the slab under the ball does right now: shutters and electric slabs change with the clock.
func under(i: int) -> int:
	var k: int = rings[i].segs[seg_index(i, angle)]
	if k == DOOR:
		return GAP if door_open() else SOLID
	if k == ZAP:
		return TRAP if zap_on() else SOLID
	return k

func turn(d: float) -> void:
	if not over:
		angle += d
		turned += d

func step(dt: float) -> void:
	if over:
		return
	clock += dt
	if endless:
		while rings.size() < next_ring + 14:
			_add_deep_ring()
	var w: int = rings[mini(next_ring, rings.size() - 1)].world
	if w != world:
		world = w
		_enter_world(_rank)
		events.append("world")
	# Ice: the pillar glides on after you let go.
	if world == WORLD_ICE and dt > 0.0:
		if turned != 0.0:
			glide = lerpf(glide, clampf(turned / dt, -5.0, 5.0), 0.35)
		else:
			angle += glide * dt
			glide *= exp(-dt * 3.2)
	else:
		glide = 0.0
	turned = 0.0
	var tick_n := floorf(clock / TICK)
	var tick_t := smoothstep(0.0, 1.0, clampf(fposmod(clock, TICK) / TICK_MOVE, 0.0, 1.0))
	for i in range(maxi(0, next_ring - 1), mini(rings.size(), next_ring + 14)):
		var r: Dictionary = rings[i]
		if int(r.tick) != 0:
			r.rot = (tick_n - 1.0 + tick_t) * SEG_W * float(r.tick)
		else:
			r.rot = float(r.rot) + float(r.spin) * dt
	vy -= gravity * dt
	if warping > 0:
		vy = -15.0
	y += vy * dt
	_pick_up()
	if endless:
		# Slow at first; it never falls more than 11 above the ball, so it always matters.
		laser_speed = minf(0.55 + passed * 0.012, 2.6)
		laser = minf(laser - laser_speed * dt, y + 11.0)
		if laser <= y + BALL_R:
			over = true
			events.append("laser")
			events.append("dead")
			return
	if next_ring >= rings.size():
		return
	var top := ring_top(next_ring)
	if vy > 0.0 or y - BALL_R > top:
		return
	var kind := under(next_ring)
	if warping > 0 and kind != GOAL:
		warping -= 1
		if kind != GAP:
			events.append("smash")
		_shake_loose()
		_fall(1)
		return
	warping = 0
	if kind == WARP:
		warping = WARP_RINGS
		events.append("warp")
		_fall(1)
		return
	if kind == GAP or (kind != GOAL and streak >= 3):
		# Fall through (three in a row smashes through whatever is next, once).
		if kind != GAP:
			events.append("smash")
			_shake_loose()
		streak += 1
		best_streak = maxi(best_streak, streak)
		_fall(streak)
		if kind != GAP:
			streak = 0   # a smash uses the streak up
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
		events.append("zap" if rings[next_ring].segs[seg_index(next_ring, angle)] == ZAP else "trap")
		if hearts <= 0:
			over = true
			events.append("dead")
		return
	streak = 0
	if kind == BOOST:
		vy = jump * BOOST_K
		events.append("boost")
		return
	if kind == CRACK:
		var segs: PackedInt32Array = rings[next_ring].segs
		segs[seg_index(next_ring, angle)] = GAP
		rings[next_ring].segs = segs
		broke = next_ring
		events.append("crack")
		return
	events.append("bounce")

func _fall(points: int) -> void:
	passed += 1
	score += points
	next_ring += 1
	events.append("pass")

## Crystals, hearts and shields hang over a slab of the ring under the ball.
func _pick_up() -> void:
	if next_ring >= rings.size():
		return
	var r: Dictionary = rings[next_ring]
	if int(r.item) == NONE:
		return
	var up := y - ring_top(next_ring)
	if up > GEM_UP + 0.6 or up < 0.0:
		return
	var off := absi(seg_index(next_ring, angle) - int(r.seg))
	off = mini(off, SEGS - off)
	if off > (magnet if int(r.item) == GEM else 0):
		return
	_take(r)

## A ring the ball smashes through gives its crystal, wherever it hangs.
func _shake_loose() -> void:
	if int(rings[next_ring].item) != NONE:
		_take(rings[next_ring])

func _take(r: Dictionary) -> void:
	match int(r.item):
		GEM:
			gems += 1
			score += 5
			events.append("gem")
		HEART:
			hearts = mini(hearts + 1, HEARTS)
			events.append("heart")
		SHIELD:
			shield = true
			events.append("shield")
	r.item = NONE

## Stars of a cleared level: cleared, no heart lost, every crystal.
func stars() -> int:
	if not won:
		return 0
	return 1 + (1 if traps_hit == 0 else 0) + (1 if gems >= gems_all else 0)

## ❤ Continue: back up to full height, the laser grid well above.
func revive() -> void:
	vy = jump
	if endless:
		laser = y + 9.0

## 0..1 down the level, for the progress bar.
func progress() -> float:
	if endless:
		return float(next_ring % DEEP_RINGS) / float(DEEP_RINGS)
	return clampf(float(next_ring) / float(maxi(1, rings.size() - 1)), 0.0, 1.0)
