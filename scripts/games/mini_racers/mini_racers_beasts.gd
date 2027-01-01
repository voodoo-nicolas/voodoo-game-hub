extends RefCounted

## Mini Racers: everything alive or rolling on a course, as pure logic: where it is at race clock T and what it does to
## a car that touches it. All of it is a function of the clock (only the spider waits for a car), so the phones of an
## online race agree without a message, the computer drivers can look ahead, and the 3D view
## (mini_racers_critters.gd) just reads the same functions.
##
## setup() makes one Dictionary per beast: kind, i (sample), pos / dir / right (world, x-z) of the spot, y, reach (how far
## from pos it can touch anyone), and what its kind needs. touch() gives circles [x, z, r, what] at a time:
## what = "flip" (sent flying), "spin" (spun round), "bounce" (thrown back), "knock" (the ant tumbles, the car slows).

const Tracks = preload("res://scripts/games/mini_racers/mini_racers_tracks.gd")

const CAT_BEAT := 6.4          # seconds between two swipes
const CAT_WARN := 1.25         # the paw is up and its shadow lies on the road
const CAT_HIT := 0.5
const CAT_R := 4.6
const DOG_SPEED := 9.0
const DOG_WAIT := 2.4          # it sniffs about at each end
const DOG_PAWS := [Vector2(4.1, 10.5), Vector2(-4.1, 10.5), Vector2(4.1, -10.5), Vector2(-4.1, -10.5)]   # sideways, forward
const SPIDER_DROP := 0.42
const SPIDER_STAY := 4.6
const SPIDER_UP := 1.4
const SPIDER_AHEAD := 17       # samples in front of the car it frightens
const ANTS := 9
const ANT_GAP := 6.4
const ANT_SPEED := 4.6
const TRAIN_SPEED := 17.0
const TRAIN_LEN := 5           # engine and wagons
const TRAIN_GAP := 6.6
const ROLLERS := {             # r, speed, seconds between two, way on both sides
	"orange": [3.6, 17.0, 6.4, 44.0], "tomato": [3.3, 15.0, 5.6, 40.0], "ball": [5.2, 14.0, 7.4, 46.0], "marble": [2.0, 21.0, 4.2, 40.0]}

static func setup(t: Dictionary, defs: Array) -> Array:
	var out: Array = []
	for q in defs:
		var kind := str(q[0])
		var room: int = {"dog": 12, "vacuum": 9, "cat": 7, "spider": 5}.get(kind, 4)
		var i := Tracks.flat_spot(t, float(q[1]), room, 0.012 if kind in ["ants", "train", "dog", "vacuum", "spider"] else 0.03)
		var p: Vector3 = t.pos[i]
		var b := {"kind": kind, "i": i, "pos": Vector2(p.x, p.z), "y": p.y, "dir": t.dir[i], "right": t.right[i], "half": float(t.half),
			"seed": float(out.size()) * 1.7 + float(i % 7) * 0.31, "id": out.size(), "extra": str(q[2]) if q.size() > 2 else ""}
		match kind:
			"cat":
				# it sits on the side with more room
				b["side"] = 1.0 if _clear(t, i, 1.0) >= _clear(t, i, -1.0) else -1.0
				b["sit"] = float(t.half) + 19.0
				b["reach"] = 16.0
			"dog":
				b["a"] = -minf(_clear(t, i, -1.0) - 9.0, 62.0)
				b["b"] = minf(_clear(t, i, 1.0) - 9.0, 62.0)
				if float(b.b) - float(b.a) < 34.0:
					b.a = -20.0
					b.b = 20.0
				b["reach"] = maxf(float(b.b), -float(b.a)) + 16.0
			"spider":
				b["reach"] = 60.0
				b["go"] = -1.0       # race clock when it dropped
				b["lap"] = 0 if bool(t.open) else 1         # the lap it lies in wait on (0 = the first)
				b["done"] = false
			"ants":
				b["way"] = 30.0
				b["reach"] = 36.0
				b["down"] = {}       # ant -> clock when it was knocked over
			"roller":
				b["roll"] = ROLLERS.get(b.extra, ROLLERS.ball)
				b["reach"] = float(b.roll[3]) + 6.0
			"train":
				b["reach"] = 70.0
			"vacuum":
				b["reach"] = 60.0
			"drip":
				b["reach"] = 9.0
			_:
				b["reach"] = 24.0
		out.append(b)
	return out

## Units of free floor beside the road at sample i on one side, before another stretch of road is met.
static func _clear(t: Dictionary, i: int, side: float) -> float:
	var p: Vector3 = t.pos[i]
	var r: Vector2 = t.right[i] * side
	var best := 90.0
	for j in range(0, int(t.n), 2):
		var off := absi(j - i)
		if mini(off, int(t.n) - off) < 14:
			continue
		var q: Vector3 = t.pos[j]
		var rel := Vector2(q.x - p.x, q.z - p.z)
		var ahead := rel.dot(r)
		if ahead > 0.0 and absf(rel.dot(t.dir[i])) < 14.0:
			best = minf(best, ahead - float(t.half))
	return best

static func _hash(x: float) -> float:
	return fposmod(sin(x * 127.1) * 43758.5453, 1.0)

static func on_road(b: Dictionary, side: float, along: float) -> Vector2:
	return (b.pos as Vector2) + (b.right as Vector2) * side + (b.dir as Vector2) * along

# ---------- where each of them is at clock T ----------

## The cat: {"up" 0..1 (the paw is raised), "hit" 0..1 (it comes down across the road), "at" (where it strikes)}.
static func cat(b: Dictionary, T: float) -> Dictionary:
	var u: float = T + b.seed
	var beat := floorf(u / CAT_BEAT)
	var s: float = u - beat * CAT_BEAT
	var from := CAT_BEAT - CAT_WARN - CAT_HIT - 0.7
	var lane := (_hash(beat + b.seed) - 0.5) * 1.0 * float(b.half)
	var at := on_road(b, lane, (_hash(beat * 3.3 + b.seed) - 0.5) * 5.0)
	var up := smoothstep(from, from + 0.5, s) * (1.0 - smoothstep(from + CAT_WARN, from + CAT_WARN + 0.12, s))
	var hit := smoothstep(from + CAT_WARN, from + CAT_WARN + 0.12, s) * (1.0 - smoothstep(from + CAT_WARN + CAT_HIT, CAT_BEAT, s))
	return {"up": up, "hit": hit, "at": at, "live": s > from + CAT_WARN + 0.06 and s < from + CAT_WARN + CAT_HIT, "warn": clampf((s - from) / CAT_WARN, 0.0, 1.0) if s < from + CAT_WARN + CAT_HIT else 0.0}

## The dog: {"at", "way" (+1 / -1 along the road's right), "go" (is it walking), "step" (stride)}.
static func dog(b: Dictionary, T: float) -> Dictionary:
	var span: float = float(b.b) - float(b.a)
	var walk := span / DOG_SPEED
	var round_ := (walk + DOG_WAIT) * 2.0
	var u: float = fposmod(T + b.seed * 3.0, round_)
	var way := 1.0
	if u >= walk + DOG_WAIT:
		u -= walk + DOG_WAIT
		way = -1.0
	var x: float = minf(u, walk) * DOG_SPEED
	return {"at": on_road(b, float(b.a) + x if way > 0.0 else float(b.b) - x, 0.0), "way": way, "go": u < walk, "step": x, "rest": maxf(0.0, u - walk) / DOG_WAIT}

## A thing that rolls or drives across: {"on", "x" (along the road's right), "way"}.
static func crossing(b: Dictionary, T: float, speed: float, every: float, way_len: float) -> Dictionary:
	var u: float = T + b.seed * 2.0
	var beat := floorf(u / every)
	var x: float = (u - beat * every) * speed - way_len
	var way := 1.0 if int(beat) % 2 == 0 else -1.0
	return {"on": x < way_len, "x": x * way, "way": way, "beat": beat}

static func roller(b: Dictionary, T: float) -> Dictionary:
	var c := crossing(b, T, float(b.roll[1]), float(b.roll[2]) + float(b.roll[3]) * 2.0 / float(b.roll[1]) * 0.35, float(b.roll[3]))
	c["at"] = on_road(b, c.x, (_hash(float(c.beat) + b.seed) - 0.5) * 6.0)
	return c

static func train(b: Dictionary, T: float) -> Dictionary:
	return crossing(b, T, TRAIN_SPEED, 9.5, 66.0)

static func vacuum(b: Dictionary, T: float) -> Dictionary:
	var c := crossing(b, T, 10.0, 12.5, 54.0)
	c["at"] = on_road(b, c.x, sin(T * 0.8) * 2.5)
	return c

static func ant(b: Dictionary, k: int, T: float) -> Vector2:
	var way: float = b.way
	var x: float = fposmod(T * ANT_SPEED + k * ANT_GAP, ANTS * ANT_GAP) - ANTS * ANT_GAP * 0.5
	return on_road(b, x, sin(x * 0.18 + b.seed) * 2.6)

## Quick dashes from one place to the next: [where, heading, is it running].
static func dash(b: Dictionary, T: float, every: float, run: float) -> Array:
	var u: float = T + b.seed
	var beat := floorf(u / every)
	var s := clampf((u - beat * every) / run, 0.0, 1.0)
	var spot := func(k: float) -> Vector2:
		return on_road(b, (_hash(k * 1.7 + b.seed) * 2.0 - 1.0) * (float(b.half) + 3.5) * (1.0 if int(k) % 2 == 0 else -1.0), (_hash(k * 2.9 + b.seed + 4.0) - 0.5) * 17.0)
	var p0: Vector2 = spot.call(beat)
	var p1: Vector2 = spot.call(beat + 1.0)
	return [p0.lerp(p1, s), (p1 - p0).angle(), s < 1.0]

static func roach(b: Dictionary, T: float) -> Array:
	return dash(b, T, 1.5, 0.55)

## Slow walkers, to and fro over the road: beetle, snail, ladybug.
static func walker(b: Dictionary, T: float) -> Array:
	var speed: float = {"beetle": 3.4, "snail": 1.1, "ladybug": 2.6}.get(str(b.kind), 2.0)
	var span: float = float(b.half) * 2.0 + 14.0
	var u: float = fposmod(T * speed + b.seed * 9.0, span * 2.0)
	var way := 1.0 if u < span else -1.0
	var x: float = (u if u < span else span * 2.0 - u) - span * 0.5
	return [on_road(b, x, sin(x * 0.35) * 2.0), (b.right as Vector2 * way).angle(), true]

## A drop from the tap or a wet pipe: {"at", "fall" 1 (up high) .. 0 (it lands), "splash" 0..1 after that}.
static func drip(b: Dictionary, T: float) -> Dictionary:
	var u: float = T + b.seed
	var beat := floorf(u / 1.7)
	var s: float = u - beat * 1.7
	return {"at": on_road(b, (_hash(beat + b.seed) - 0.5) * 1.5 * float(b.half), (_hash(beat * 5.1) - 0.5) * 12.0), "fall": clampf(1.0 - s / 0.95, 0.0, 1.0), "splash": clampf((s - 0.95) / 0.45, 0.0, 1.0)}

## The spider's state at T: 0 = waiting on the ceiling, else {"y" (height of its body), "leg" 0..1 (standing), "at"}.
static func spider(b: Dictionary, T: float) -> Dictionary:
	if float(b.go) < 0.0:
		return {}
	var s: float = T - float(b.go)
	if s < 0.0 or s > SPIDER_DROP + SPIDER_STAY + SPIDER_UP:
		return {}
	var y := 0.0
	if s < SPIDER_DROP:
		y = 46.0 * (1.0 - s / SPIDER_DROP) * (1.0 - s / SPIDER_DROP)
	elif s > SPIDER_DROP + SPIDER_STAY:
		y = 46.0 * pow((s - SPIDER_DROP - SPIDER_STAY) / SPIDER_UP, 2.0)
	else:
		y = 1.2 * exp(-(s - SPIDER_DROP) * 4.0) * absf(sin((s - SPIDER_DROP) * 11.0))
	# it stands and shows its fangs; then it darts from side to side, dead still between two dashes
	var x := 0.0
	var dash := 0.0
	var turn := 0.0
	var u := (s - SPIDER_DROP - 1.25) / 0.62
	if u > 0.0 and s < SPIDER_DROP + SPIDER_STAY + 0.2:
		var i := floorf(u)
		var from := _dart(b, i - 1.0)
		var to := _dart(b, i)
		var f := smoothstep(0.0, 0.42, u - i)
		x = lerpf(from, to, f) * float(b.half) * 0.62
		dash = sin(clampf((u - i) / 0.42, 0.0, 1.0) * PI)
		turn = (from - to) * 0.22 * dash
	elif u > 0.0:
		x = _dart(b, floorf((SPIDER_STAY + 0.2 - 1.25) / 0.62)) * float(b.half) * 0.62
	return {"y": y, "at": on_road(b, x, 0.0), "leg": clampf(1.0 - y / 10.0, 0.0, 1.0), "age": s, "dash": dash, "turn": turn}

## Where the spider stands after its i-th dash, -1..1 across the road.
static func _dart(b: Dictionary, i: float) -> float:
	if i < 0.0:
		return 0.0
	return (1.0 if int(i) % 2 == 0 else -1.0) * (0.35 + 0.65 * _hash(i * 3.7 + float(b.seed)))

# ---------- touching ----------

static func touch(b: Dictionary, T: float) -> Array:
	var out: Array = []
	match str(b.kind):
		"cat":
			var c := cat(b, T)
			if c.live:
				out.append([c.at.x, c.at.y, CAT_R, "flip"])
		"dog":
			var d := dog(b, T)
			var f: Vector2 = (b.right as Vector2) * float(d.way)
			var s := Vector2(-f.y, f.x)
			for k in 4:
				var p: Vector2 = d.at + s * DOG_PAWS[k].x + f * (DOG_PAWS[k].y + (sin(float(d.step) * 0.42 + (PI if k in [1, 2] else 0.0)) * 3.0 if d.go else 0.0))
				out.append([p.x, p.y, 1.9, "spin"])
		"spider":
			var q := spider(b, T)
			if not q.is_empty() and float(q.y) < 3.0:
				out.append([q.at.x, q.at.y, 3.9, "flip"])
		"ants":
			for k in ANTS:
				if T - float(b.down.get(k, -99.0)) > 2.6:
					var p := ant(b, k, T)
					out.append([p.x, p.y, 1.7, "knock", k])
		"roller":
			var r := roller(b, T)
			if r.on:
				out.append([r.at.x, r.at.y, float(b.roll[0]) * 0.86, "flip"])
		"vacuum":
			var v := vacuum(b, T)
			if v.on:
				out.append([v.at.x, v.at.y, 7.6, "bounce"])
		"train":
			var c := train(b, T)
			for k in TRAIN_LEN:
				var x: float = c.x - float(c.way) * TRAIN_GAP * k
				if absf(x) < 66.0:
					var p := on_road(b, x, 0.0)
					out.append([p.x, p.y, 2.7, "flip"])
		"roach":
			var r := roach(b, T)
			out.append([r[0].x, r[0].y, 2.2, "spin"])
		"beetle", "snail", "ladybug":
			var w := walker(b, T)
			out.append([w[0].x, w[0].y, {"beetle": 3.3, "snail": 3.0, "ladybug": 2.4}[str(b.kind)], "bounce"])
		"drip":
			var d := drip(b, T)
			if float(d.splash) > 0.0 and float(d.splash) < 0.6:
				out.append([d.at.x, d.at.y, 2.6, "spin"])
	return out
