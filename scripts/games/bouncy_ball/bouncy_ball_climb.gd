extends RefCounted

## Ball Climb Reloaded (owner, 2026-12-02): climb a 3D castle tower. The ball rolls on
## ledges that wind around the tower; jump from ledge to ledge to the flag at the top.
## Pure logic (no nodes): position = (s, y), s = distance around the tower along the
## ledge ring (wraps at CIRC), y = height. bouncy_ball_world.gd draws it.
## Each level is built from a seed: steeper rises and harder ledges the higher the level,
## so later levels need the Shop's upgrades (Jump Power, Double Jump...).

enum { NORMAL, SPIKE, CRUMBLE, MOVING, BOUNCE, GOAL, ICE, CLOUD }

## Worlds of 10 levels (owner 2026-12-09: "more variety in colours, traps"): each world has
## its own colours (bouncy_ball_world.gd THEMES) and leans on one trap. New traps:
## ICE (slippery, the ball keeps sliding), CLOUD (fades away and comes back),
## saw blades that run along a ledge (touching one costs a heart).
const WORLD_LEVELS := 10
const WORLD_FAVOR := [-1, CRUMBLE, MOVING, ICE, SPIKE, CLOUD, BOUNCE, -2, ICE, -2]  # -2 = saw blades
const CLOUD_CYCLE := 3.4
const CLOUD_SOLID := 2.3
const SAW_R := 0.45

const R_PATH := 3.7                  # distance of the ball's path from the tower's axis
const CIRC := TAU * R_PATH
const GRAV := 22.0
const BALL_R := 0.4
const BASE_JUMP_V := 8.0             # = 1.45 high
const BOUNCE_V := 11.5               # slime pads
const BASE_SPEED := 4.6
const COYOTE := 0.12
const BUFFER := 0.14
const FALL_LIMIT := 7.0              # this far under the last safe ledge = a lost heart

var level := 1
var ledges: Array = []               # {s, w, y, kind, base_s, amp, spd, ph, t, gone, respawn, coin, got}
var saws: Array = []                 # {li, s, y, amp, spd, ph}: blades running along ledge li
var goal_y := 0.0
var s := 0.0
var y := 0.0
var vs := 0.0
var vy := 0.0
var ground := -1                     # ledge index the ball stands on, -1 = in the air
var air_t := 0.0
var buffer_t := 0.0
var extra_jump := 0
var hearts := 3
var max_hearts := 3
var hurt_t := 0.0
var coins := 0
var best_y := 0.0
var safe := 0                        # ledge to respawn on
var shield := 0                      # Safety net help: the next fall costs no heart
var input := 0.0                     # -1..1 roll
var clock := 0.0
var over := false
var won := false
var rolled := 0.0                    # distance rolled (the world spins the ball)
# Upgrades (set by the game from the Shop before reset()).
var jump_rank := 0
var speed_rank := 0
var double_jump := false
var magnet_rank := 0

func jump_v() -> float:
	return BASE_JUMP_V * (1.0 + 0.07 * jump_rank)

## How high one jump (plus the double jump, if owned) reaches.
func reach() -> float:
	var h := pow(jump_v(), 2.0) / (2.0 * GRAV)
	if double_jump:
		h += pow(jump_v() * 0.85, 2.0) / (2.0 * GRAV) * 0.75
	return h

## The highest rise between two ledges on a level (and what it takes to climb it).
static func rise(lv: int) -> float:
	return minf(0.85 + 0.05 * lv, 2.4)

static func need(lv: int) -> float:
	return rise(lv) + 0.35

func can_climb(lv: int) -> bool:
	return reach() >= need(lv)

func speed() -> float:
	return BASE_SPEED * (1.0 + 0.1 * speed_rank)

func reset(lv: int, heart_bonus := 0) -> void:
	level = maxi(1, lv)
	_build(level)
	max_hearts = 3 + heart_bonus
	hearts = max_hearts
	s = 0.0
	y = BALL_R
	vs = 0.0
	vy = 0.0
	ground = 0
	safe = 0
	air_t = 0.0
	buffer_t = 0.0
	extra_jump = 1 if double_jump else 0
	hurt_t = 0.0
	coins = 0
	best_y = 0.0
	clock = 0.0
	over = false
	won = false
	input = 0.0

static func world_of(lv: int) -> int:
	return int((maxi(1, lv) - 1) / WORLD_LEVELS)

## Is a cloud ledge solid right now?
func solid(l: Dictionary) -> bool:
	return l.kind != CLOUD or fposmod(clock + float(l.ph), CLOUD_CYCLE) < CLOUD_SOLID

## The ledge path: a base ring, then ledges winding up left or right, with decoys.
func _build(lv: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 * lv + 13
	ledges.clear()
	saws.clear()
	var favor: int = WORLD_FAVOR[world_of(lv) % WORLD_FAVOR.size()]
	ledges.append(_ledge(0.0, CIRC, 0.0, NORMAL))  # the ground ring all round the tower
	var steps := mini(14 + lv * 2, 60)
	var cs := 0.0
	var cy := 0.0
	var dir := 1.0
	var last_bounce := false
	for i in steps:
		if rng.randf() < 0.25:
			dir = -dir
		var top := minf(rise(lv) * 2.2, BOUNCE_V * BOUNCE_V / (2.0 * GRAV) - 0.5) if last_bounce else rise(lv)
		var dy := rng.randf_range(maxf(0.45, top * 0.5), top)
		var ds_abs := rng.randf_range(1.5, 2.0 + minf(lv * 0.03, 0.6))
		var ds := dir * ds_abs
		cs = fposmod(cs + ds, CIRC)
		cy += dy
		var kind := NORMAL
		var roll := rng.randf()
		if lv >= 3 and roll < 0.18:
			kind = CRUMBLE
		elif lv >= 4 and roll < 0.32:
			kind = MOVING
		elif lv >= 1 and roll < 0.42 and not last_bounce and i < steps - 1:
			kind = BOUNCE
		elif lv >= 6 and roll < 0.50:
			kind = ICE
		elif lv >= 12 and roll < 0.56 and i > 0:
			kind = CLOUD
		# The world's own trap turns up more often.
		if favor >= 0 and i > 0 and i < steps - 1 and rng.randf() < 0.3 and not (favor == BOUNCE and last_bounce):
			kind = SPIKE if favor == SPIKE else favor
		if kind == SPIKE:   # a spiked world: spikes stay decoys, the path ledge stays plain
			kind = NORMAL
		var w := rng.randf_range(maxf(1.3, 2.0 - lv * 0.02), 2.6 - minf(lv * 0.02, 0.6))
		var l := _ledge(cs, w, cy, kind)
		if kind == MOVING:
			l.amp = rng.randf_range(0.7, 1.3)
			l.spd = rng.randf_range(0.9, 1.4 + lv * 0.02)
			l.ph = rng.randf() * TAU
		if kind == CLOUD:
			l.ph = rng.randf() * CLOUD_CYCLE
		l.coin = rng.randf() < 0.45
		ledges.append(l)
		# Saw blades from level 8 (lots in the saw worlds), on wide plain ledges.
		var saw_p := 0.45 if favor == -2 else (0.15 if lv >= 8 else 0.0)
		if kind in [NORMAL, ICE] and w >= 1.9 and i > 1 and rng.randf() < saw_p:
			saws.append({"li": ledges.size() - 1, "s": cs, "y": cy + SAW_R + 0.05, "amp": w * 0.5 - 0.2,
				"spd": rng.randf_range(1.4, 2.0 + lv * 0.01), "ph": rng.randf() * TAU})
		last_bounce = kind == BOUNCE
		# A spiked decoy beside the path from level 2: don't land on it.
		if lv >= 2 and rng.randf() < (0.6 if favor == SPIKE else 0.35):
			var dside := -dir * (ds_abs + rng.randf_range(2.3, 3.0))  # well past the previous ledge
			ledges.append(_ledge(fposmod(cs + dside, CIRC), 1.4, cy + rng.randf_range(-0.3, 0.4), SPIKE))
	cs = fposmod(cs + dir * 2.2, CIRC)
	cy += minf(rise(lv), 1.2)
	ledges.append(_ledge(cs, 3.2, cy, GOAL))
	goal_y = cy

func _ledge(ls: float, w: float, ly: float, kind: int) -> Dictionary:
	return {"s": ls, "base_s": ls, "w": w, "y": ly, "kind": kind, "amp": 0.0, "spd": 0.0, "ph": 0.0,
		"t": -1.0, "gone": false, "respawn": 0.0, "coin": false, "got": false}

## Signed distance around the ring from b to a, in -CIRC/2..CIRC/2.
static func wrap_d(a: float, b: float) -> float:
	return fposmod(a - b + CIRC * 0.5, CIRC) - CIRC * 0.5

func jump() -> void:
	buffer_t = BUFFER

func progress() -> float:
	return clampf(best_y / maxf(goal_y, 0.1), 0.0, 1.0)

## One physics step; returns events: "jump", "double", "land", "bounce", "coin", "crumble",
## "hurt", "fall", "won", "over".
func step(dt: float) -> Array:
	var ev: Array = []
	if over or won:
		return ev
	clock += dt
	hurt_t = maxf(0.0, hurt_t - dt)
	buffer_t = maxf(0.0, buffer_t - dt)
	# Ledges: moving ones slide, crumbling ones fall, fallen ones come back.
	for i in ledges.size():
		var l: Dictionary = ledges[i]
		if l.kind == MOVING:
			var ns: float = fposmod(l.base_s + sin(clock * l.spd + l.ph) * l.amp * 1.4, CIRC)
			if ground == i:
				s = fposmod(s + wrap_d(ns, l.s), CIRC)
			l.s = ns
		if l.t >= 0.0 and not l.gone:
			l.t += dt
			if l.t > 0.55:
				l.gone = true
				l.respawn = 3.0
				if ground == i:
					ground = -1
		elif l.kind == CLOUD and ground == i and not solid(l):
			ground = -1
			air_t = COYOTE
		elif l.gone:
			l.respawn -= dt
			if l.respawn <= 0.0:
				l.gone = false
				l.t = -1.0
	# Saw blades run back and forth along their ledge.
	for sw in saws:
		var ll: Dictionary = ledges[int(sw.li)]
		sw.s = fposmod(float(ll.s) + sin(clock * float(sw.spd) + float(sw.ph)) * float(sw.amp), CIRC)
		if hurt_t <= 0.0 and absf(wrap_d(s, sw.s)) < SAW_R + BALL_R * 0.7 and absf(y - float(sw.y)) < SAW_R + BALL_R * 0.7:
			ev.append("spike")
			vy = 7.0
			ground = -1
			air_t = COYOTE
			_hurt(ev, false)
			if over:
				return ev
	# Roll (ice: little grip, the ball keeps sliding).
	var target := input * speed()
	var on_ice := ground >= 0 and int(ledges[ground].kind) == ICE
	var acc := (5.0 if on_ice else 30.0) if ground >= 0 else 16.0
	vs = move_toward(vs, target, acc * dt)
	s = fposmod(s + vs * dt, CIRC)
	rolled += vs * dt
	# Still on the ledge?
	if ground >= 0:
		var g: Dictionary = ledges[ground]
		if g.gone or absf(wrap_d(s, g.s)) > g.w * 0.5 + BALL_R * 0.3:
			ground = -1
			air_t = 0.0
	if ground < 0:
		air_t += dt
	# Jump (with coyote time and a short buffer).
	if buffer_t > 0.0:
		if ground >= 0 or air_t < COYOTE:
			vy = jump_v()
			ground = -1
			air_t = COYOTE
			buffer_t = 0.0
			ev.append("jump")
		elif extra_jump > 0:
			vy = jump_v() * 0.85
			extra_jump -= 1
			buffer_t = 0.0
			ev.append("double")
	if ground < 0:
		var prev_y := y
		vy -= GRAV * dt
		y += vy * dt
		if vy <= 0.0:
			for i in ledges.size():
				var l: Dictionary = ledges[i]
				if l.gone or not solid(l):
					continue
				var top: float = l.y + BALL_R
				if prev_y >= top - 0.02 and y <= top and absf(wrap_d(s, l.s)) <= l.w * 0.5 + BALL_R * 0.3:
					_land(i, ev)
					break
		# Fell too far: a heart, back to the last safe ledge.
		var sy: float = ledges[safe].y
		if y < sy - FALL_LIMIT:
			ev.append("fall")
			_hurt(ev, true)
	# Coins.
	var reach_c := 0.55 + magnet_rank * 0.35
	for l in ledges:
		if l.coin and not l.got:
			var cy: float = l.y + 0.7
			if absf(wrap_d(s, l.s)) < reach_c and absf(y - cy) < reach_c + 0.2:
				l.got = true
				coins += 1
				ev.append("coin")
	return ev

func _land(i: int, ev: Array) -> void:
	var l: Dictionary = ledges[i]
	y = l.y + BALL_R
	match int(l.kind):
		SPIKE:
			vy = 7.0
			ev.append("spike")
			_hurt(ev, false)
			return
		BOUNCE:
			vy = BOUNCE_V
			ev.append("bounce")
			best_y = maxf(best_y, l.y)
			safe = i
			extra_jump = 1 if double_jump else 0
			return
	vy = 0.0
	ground = i
	air_t = 0.0
	extra_jump = 1 if double_jump else 0
	best_y = maxf(best_y, l.y)
	ev.append("land")
	if l.kind == CLOUD:
		pass   # never a respawn point: it fades away
	elif l.kind == CRUMBLE:
		if l.t < 0.0:
			l.t = 0.0
			ev.append("crumble")
	else:
		safe = i
	if l.kind == GOAL:
		won = true
		ev.append("won")

## ❤ Continue: one heart, back on the last safe ledge.
func go_on() -> void:
	over = false
	hearts = 1
	hurt_t = 1.5
	buffer_t = 0.0
	input = 0.0
	s = ledges[safe].s
	y = ledges[safe].y + BALL_R
	vy = 0.0
	vs = 0.0
	ground = safe
	air_t = 0.0

## A heart lost (spikes, a long fall). respawn = put the ball back on the safe ledge.
func _hurt(ev: Array, respawn: bool) -> void:
	if hurt_t > 0.0 and not respawn:
		return
	if shield > 0 and respawn:
		shield -= 1
	else:
		hearts -= 1
		ev.append("hurt")
	hurt_t = 1.0
	if hearts <= 0:
		over = true
		ev.append("over")
		return
	if respawn:
		var l: Dictionary = ledges[safe]
		s = l.s
		y = l.y + BALL_R
		vy = 0.0
		vs = 0.0
		ground = safe
		air_t = 0.0
