extends RefCounted

## Ball Climb Reloaded (owner, 2026-12-02): climb a 3D castle tower. The ball rolls on
## ledges that wind around the tower; jump from ledge to ledge to the flag at the top.
## Pure logic (no nodes): position = (s, y), s = distance around the tower along the
## ledge ring (wraps at CIRC), y = height. bouncy_ball_world.gd draws it.
## Each level is built from a seed: steeper rises and harder ledges the higher the level,
## so later levels need the Shop's upgrades (Jump Power, Double Jump...).

## 2026-12-29 (owner: "rotating towers that you climb, as well as non rotating buildings, walls"): the path is any
## wall line now (bouncy_ball_path.gd): s runs along it and wraps only where the wall goes all the way round.
## Where, and with what, is bouncy_ball_places.gd. New: floors that turn (bands), LIFT ledges, BELT ledges,
## things that fall (drops), gusts of wind, and walkways all round to rest on.

const Path = preload("res://scripts/games/bouncy_ball/bouncy_ball_path.gd")
const Places = preload("res://scripts/games/bouncy_ball/bouncy_ball_places.gd")

enum { NORMAL, SPIKE, CRUMBLE, MOVING, BOUNCE, GOAL, ICE, CLOUD, LIFT, BELT }

## Worlds of 10 levels (owner 2026-12-09: "more variety in colours, traps"): each world has
## its own colours (bouncy_ball_world.gd THEMES) and leans on one trap. New traps:
## ICE (slippery, the ball keeps sliding), CLOUD (fades away and comes back),
## saw blades that run along a ledge (touching one costs a heart).
## (2026-12-29: 20 places of 5 levels, bouncy_ball_places.gd; was 10 worlds of 10 on the same round tower.)
# const WORLD_LEVELS := 10
# const WORLD_FAVOR := [-1, CRUMBLE, MOVING, ICE, SPIKE, CLOUD, BOUNCE, -2, ICE, -2]  # -2 = saw blades
const WORLD_LEVELS := Places.LEVELS
const CLOUD_CYCLE := 3.4
const CLOUD_SOLID := 2.3
const SAW_R := 0.45

# const R_PATH := 3.7                # distance of the ball's path from the tower's axis (now SHAPES "round")
# const CIRC := TAU * R_PATH
const BELT_V := 1.7                  # a belt carries the ball this fast
const DROP_V := 7.5                  # falling things
const DROP_R := 0.36
const DROP_WARN := 0.8               # they shake this long first
const GUST_CYCLE := 7.0              # wind: calm, a warning, a gust
const GUST_WARN := 1.1
const GUST_LEN := 2.2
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
var path                             # the wall line of this level (Path)
var place: Dictionary = {}
var bands: Array = []                # {y0, y1, spd, off}: floors of the tower that turn
var drops: Array = []                # {li, off, y0, period, ph, s, y, on, hit}: things falling onto ledge li
var gust := 0.0                      # wind now, m/s along the wall (signed)
var gust_warn := 0.0                 # -1 / 1 while a gust is about to start
var safe_off := 0.0                  # where on a long walkway the ball last stood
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
	safe_off = 0.0
	gust = 0.0
	gust_warn = 0.0
	max_hearts = 3 + heart_bonus
	hearts = max_hearts
	s = ledges[0].s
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
	bands.clear()
	drops.clear()
	place = Places.of(lv)
	if path == null or path.kind != place.shape:
		path = Path.make(place.shape)
	var full: float = path.length
	var spin: bool = place.get("spin", false)
	var mix: Dictionary = place.get("mix", {})
	var favor: int = place.favor
	var first := 0.0 if path.closed else full * 0.5
	ledges.append(_ledge(first, full, 0.0, NORMAL))  # the ground ring all round the tower
	var steps := mini(14 + lv * 2, 60)
	# Walkways all round (the whole width of a wall): between the turning floors, half way up a long climb.
	var walk := {}
	if spin:
		var k := rng.randi_range(5, 7)
		while k < steps - 3:
			walk[k] = true
			k += rng.randi_range(6, 9)
	elif steps >= 24:
		walk[steps / 2] = true
	var band := -1
	var turn := 1.0 if rng.randf() < 0.5 else -1.0
	if spin:
		band = _band(rng, lv, 0.0, turn)
	var cs := first
	var cy := 0.0
	var dir := 1.0
	var last_bounce := false
	var hurry := false   # the ledge before this one does not let you wait (crumbles, fades, throws you)
	for i in steps:
		if rng.randf() < 0.25:
			dir = -dir
		var top := minf(rise(lv) * 2.2, BOUNCE_V * BOUNCE_V / (2.0 * GRAV) - 0.5) if last_bounce else rise(lv)
		var dy := rng.randf_range(maxf(0.45, top * 0.5), top)
		if walk.has(i):
			cy += minf(dy, rise(lv))
			var ring := _ledge(first, full, cy, NORMAL)
			ring.path = true
			ledges.append(ring)
			last_bounce = false
			hurry = false
			if spin:   # the next floor turns the other way
				bands[band].y1 = cy - 0.3
				turn = -turn
				band = _band(rng, lv, cy, turn)
			continue
		var ds_abs := rng.randf_range(1.5, 2.0 + minf(lv * 0.03, 0.6))
		if not path.closed and (cs + dir * ds_abs < 1.6 or cs + dir * ds_abs > full - 1.6):
			dir = -dir   # the end of the wall: back the other way
		var ds := dir * ds_abs
		cs = path.wrap(cs + ds)
		cy += dy
		var kind := NORMAL
		var roll := rng.randf()
		if lv >= 3 and roll < 0.16:
			kind = CRUMBLE
		elif lv >= 4 and roll < 0.29:
			kind = MOVING
		elif lv >= 1 and roll < 0.39 and not last_bounce and i < steps - 1:
			kind = BOUNCE
		else:   # what belongs to this place
			roll -= 0.39
			for m in [["lift", LIFT], ["belt", BELT], ["ice", ICE], ["cloud", CLOUD]]:
				var p: float = mix.get(m[0], 0.0)
				if roll >= 0.0 and roll < p and i > 0:
					kind = m[1]
				roll -= p
		# The place's own trap turns up more often.
		if favor >= 0 and i > 0 and i < steps - 1 and rng.randf() < 0.3 and not (favor == BOUNCE and last_bounce):
			kind = SPIKE if favor == SPIKE else favor
		if kind == SPIKE:   # a spiked world: spikes stay decoys, the path ledge stays plain
			kind = NORMAL
		if hurry and kind in [MOVING, LIFT]:   # nothing that has to be timed right after a ledge you cannot wait on
			kind = NORMAL
		if kind == CLOUD and _last_path().kind == CRUMBLE:   # no time to wait for it
			kind = NORMAL
		var w := rng.randf_range(maxf(1.3, 2.0 - lv * 0.02), 2.6 - minf(lv * 0.02, 0.6))
		if kind == BELT:
			w = maxf(w, 2.0)
		var amp := rng.randf_range(0.7, 1.3)
		if kind == MOVING and not path.uniform(cs - w * 0.5 - amp * 1.4, cs + w * 0.5 + amp * 1.4):
			kind = LIFT   # no sliding round a corner: it goes up and down instead
		var l := _ledge(cs, w, cy, kind)
		l.path = true
		l.band = band
		if kind == MOVING:
			l.amp = amp
			l.spd = rng.randf_range(0.9, 1.4 + minf(lv * 0.02, 1.6))
			l.ph = rng.randf() * TAU
		if kind == LIFT:
			l.amp = rng.randf_range(0.6, 1.1)
			l.spd = rng.randf_range(1.0, 1.4)
			l.ph = rng.randf() * TAU
		if kind == BELT:
			l.belt = BELT_V * (1.0 if rng.randf() < 0.5 else -1.0)
		if kind == CLOUD:
			# A cloud after a cloud comes 1.2 s after it: always time to hop on (they could blink against each other).
			var pl: Dictionary = _last_path()
			l.ph = float(pl.ph) - 1.2 if pl.kind == CLOUD else rng.randf() * CLOUD_CYCLE
		l.coin = rng.randf() < 0.45
		ledges.append(l)
		# Saw blades from level 8 (lots in the saw worlds), on wide plain ledges.
		var saw_p := 0.45 if favor == -2 else (0.15 if lv >= 8 else 0.0)
		# 2026-12-29: never right after a ledge you cannot wait on, and on a wide ledge, so there is always a safe half.
		if kind in [NORMAL, ICE] and w >= 1.6 and i > 1 and not hurry and rng.randf() < saw_p:
			w = maxf(w, 2.6)
			l.w = w
			saws.append({"li": ledges.size() - 1, "s": cs, "y": cy + SAW_R + 0.05, "amp": w * 0.5 - 0.2,
				"spd": rng.randf_range(1.4, 2.0 + minf(lv * 0.01, 1.2)), "ph": rng.randf() * TAU})
		last_bounce = kind == BOUNCE
		l.rush = hurry
		hurry = kind in [BOUNCE, CRUMBLE, CLOUD]
		# A spiked decoy beside the path from level 2: don't land on it.
		if lv >= 2 and rng.randf() < (0.6 if favor == SPIKE else 0.35):
			var dside := cs - dir * (ds_abs + rng.randf_range(2.3, 3.0))  # well past the previous ledge
			var dly := cy + rng.randf_range(-0.3, 0.4)
			if path.closed or (dside > 1.0 and dside < full - 1.0):
				var dl := _ledge(path.wrap(dside), 1.4, dly, SPIKE)
				dl.band = band
				ledges.append(dl)
	cy += minf(rise(lv), 1.2)
	if not path.closed and (cs + dir * 2.2 < 2.0 or cs + dir * 2.2 > full - 2.0):
		dir = -dir
	cs = path.wrap(cs + dir * 2.2)
	var g := _ledge(cs, 3.2, cy, GOAL)
	g.path = true
	g.band = band
	ledges.append(g)
	if spin:
		bands[band].y1 = cy + 40.0
	goal_y = cy
	_add_drops(rng, lv)

func _last_path() -> Dictionary:
	for i in range(ledges.size() - 1, 0, -1):
		if ledges[i].path:
			return ledges[i]
	return ledges[0]

## A floor of the tower that turns on its own, from y0 up.
func _band(rng: RandomNumberGenerator, lv: int, y0: float, turn: float) -> int:
	bands.append({"y0": y0, "y1": y0, "spd": turn * rng.randf_range(0.55, 0.8 + minf(lv * 0.004, 0.5)), "off": 0.0})
	return bands.size() - 1

## Rocks, icicles, books...: each falls again and again onto one ledge of the path, from as high as there is
## free air above it. You can always wait on the other half of the ledge.
func _add_drops(rng: RandomNumberGenerator, lv: int) -> void:
	if not place.has("drop"):
		return
	var sawn := {}
	for sw in saws:
		sawn[int(sw.li)] = true
	for i in range(3, ledges.size() - 1):
		var l: Dictionary = ledges[i]
		if not l.path or l.rush or l.w >= path.length or not l.kind in [NORMAL, ICE] or l.w < 1.5 or sawn.has(i) or rng.randf() >= float(place.drop[1]):
			continue
		var off: float = float(l.w) * 0.27 * (1.0 if rng.randf() < 0.5 else -1.0)
		var y0: float = l.y + 7.0
		for o in ledges:
			if o.y > l.y + 0.5 and absf(path.diff(l.s + off, o.s)) < float(o.w) * 0.5 + 0.25 + (o.amp * 1.4 if o.kind == MOVING else 0.0):
				y0 = minf(y0, float(o.y) - 1.0 - (o.amp if o.kind == LIFT else 0.0))
		if y0 < l.y + 2.4:
			continue
		drops.append({"li": i, "off": off, "y0": y0, "period": rng.randf_range(3.4, 4.8), "ph": rng.randf() * 4.0, "s": l.s, "y": y0, "on": false, "hit": false})

func _ledge(ls: float, w: float, ly: float, kind: int) -> Dictionary:
	return {"s": ls, "base_s": ls, "w": w, "y": ly, "kind": kind, "amp": 0.0, "spd": 0.0, "ph": 0.0,
		"t": -1.0, "gone": false, "respawn": 0.0, "coin": false, "got": false,
		"base_y": ly, "py": ly, "band": -1, "belt": 0.0, "path": false, "rush": false}

## Signed distance around the ring from b to a, in -CIRC/2..CIRC/2.
# static func wrap_d(a: float, b: float) -> float:
#	return fposmod(a - b + CIRC * 0.5, CIRC) - CIRC * 0.5
func wrap_d(a: float, b: float) -> float:
	return path.diff(a, b)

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
	for b in bands:
		b.off = fposmod(b.off + b.spd * dt, path.length)
	_blow(ev)
	# Ledges: moving ones slide, crumbling ones fall, fallen ones come back.
	for i in ledges.size():
		var l: Dictionary = ledges[i]
		if l.kind == MOVING or l.band >= 0:
			var at: float = l.base_s + (bands[l.band].off if l.band >= 0 else 0.0)
			if l.kind == MOVING:
				at += sin(clock * l.spd + l.ph) * l.amp * 1.4
			var ns: float = path.wrap(at)
			if ground == i:
				s = path.wrap(s + wrap_d(ns, l.s))
			l.s = ns
		if l.kind == LIFT:
			l.py = l.y
			l.y = l.base_y + sin(clock * l.spd + l.ph) * l.amp
			if ground == i:
				y = l.y + BALL_R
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
		sw.s = path.wrap(float(ll.s) + sin(clock * float(sw.spd) + float(sw.ph)) * float(sw.amp))
		if hurt_t <= 0.0 and absf(wrap_d(s, sw.s)) < SAW_R + BALL_R * 0.7 and absf(y - float(sw.y)) < SAW_R + BALL_R * 0.7:
			ev.append("spike")
			vy = 7.0
			ground = -1
			air_t = COYOTE
			_hurt(ev, false)
			if over:
				return ev
	if _fall_things(ev):
		return ev
	# Roll (ice: little grip, the ball keeps sliding).
	var target := input * speed()
	var on_ice := ground >= 0 and int(ledges[ground].kind) == ICE
	var acc := (5.0 if on_ice else 30.0) if ground >= 0 else 16.0
	vs = move_toward(vs, target, acc * dt)
	# s = fposmod(s + vs * dt, CIRC)
	var push := gust * (0.35 if ground >= 0 else 1.0)
	if ground >= 0:
		push += ledges[ground].belt
	var ns := s + (vs + push) * dt
	if not path.closed and (ns < 0.45 or ns > path.length - 0.45):   # the end of the wall
		ns = clampf(ns, 0.45, path.length - 0.45)
		vs = 0.0
	s = path.wrap(ns)
	rolled += vs * dt
	if ground >= 0 and ground == safe:
		safe_off = wrap_d(s, ledges[safe].s)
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
				var was: float = (l.py if l.kind == LIFT else l.y) + BALL_R   # a lift comes up to meet the ball
				if prev_y >= was - 0.02 and y <= top and absf(wrap_d(s, l.s)) <= l.w * 0.5 + BALL_R * 0.3:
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
	if l.w < path.length:
		safe_off = 0.0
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
	_back_to_safe()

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
		_back_to_safe()

## On the last safe ledge again; on a walkway where the ball last stood, on a ledge in its middle.
func _back_to_safe() -> void:
	var l: Dictionary = ledges[safe]
	s = path.wrap(l.s + (safe_off if l.w >= path.length else 0.0))
	y = l.y + BALL_R
	vy = 0.0
	vs = 0.0
	ground = safe
	air_t = 0.0

## Wind: calm, then arrows for a second, then a gust; the side changes.
func _blow(ev: Array) -> void:
	var force: float = place.get("wind", 0.0)
	if force <= 0.0:
		return
	var t := fposmod(clock, GUST_CYCLE)
	var n := int(clock / GUST_CYCLE)
	var side := 1.0 if (n * 7 + level) % 3 != 1 else -1.0
	var start := GUST_CYCLE - GUST_LEN
	if t > start - GUST_WARN and t < start and gust_warn == 0.0:
		ev.append("gust")
	gust_warn = side if t > start - GUST_WARN and t < start else 0.0
	gust = side * force * minf(1.5, 1.0 + level * 0.005) * sin((t - start) / GUST_LEN * PI) if t >= start else 0.0

## Falling things: shake, drop, break on the ledge. True = the last heart is gone.
func _fall_things(ev: Array) -> bool:
	for d in drops:
		var l: Dictionary = ledges[d.li]
		var t := fposmod(clock + float(d.ph), float(d.period))
		d.s = path.wrap(l.s + d.off)
		var was: bool = d.on
		var hgt := maxf(0.0, t - DROP_WARN) * DROP_V
		d.on = float(d.y0) - hgt > l.y + DROP_R * 0.6
		d.y = float(d.y0) - hgt
		if t < DROP_WARN:
			d.hit = false
		if was and not d.on and not d.hit and absf(d.y - y) < 9.0:
			ev.append("smash")
		if d.hit:
			d.on = false
		if d.on and t > DROP_WARN and hurt_t <= 0.0 and absf(wrap_d(s, d.s)) < DROP_R + BALL_R * 0.75 and absf(y - d.y) < DROP_R + BALL_R * 0.8:
			d.hit = true
			d.on = false
			ev.append("spike")
			_hurt(ev, false)
			if over:
				return true
	return false
