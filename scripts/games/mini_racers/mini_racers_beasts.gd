extends RefCounted

## Mini Racers: everything alive or rolling on a course, as pure logic: where it is at race clock T and what it does to
## a car that touches it. Ants, the drip, the slug and the sitting cat are a function of the clock alone; all the others
## wait ("go") until the first person comes near (the engine's _wakes), and then they too follow the clock. So the phones
## of an online race agree without a message, the computer drivers can look ahead, and the 3D view
## (mini_racers_critters.gd) just reads the same functions.
## Nothing runs to and fro (owner 2027-01-01): a fruit comes loose once, a beetle crosses once, a roach flees once.
##
## setup() makes one Dictionary per beast from house.bin: kind, i (sample), pos / dir / right (world, x-z) of the spot, y,
## reach (how far from pos it can touch anyone), and what its kind needs. touch() gives circles [x, z, r, what, k, y] at a
## time: what = "flip" (sent flying), "spin" (spun round), "bounce" (thrown back), "knock" (ant k tumbles, the car slows).

const Tracks = preload("res://scripts/games/mini_racers/mini_racers_tracks.gd")

const CAT_BEAT := 5.0          # seconds between two swipes
const CAT_WARN := 1.1          # the paw is up and its shadow lies on the road
const CAT_HIT := 0.55
const CAT_R := 5.4
const DOG_SPEED := 19.0
const DOG_PAWS := [Vector2(4.1, 10.5), Vector2(-4.1, 10.5), Vector2(4.1, -10.5), Vector2(-4.1, -10.5)]   # sideways, forward
const SPIDER_DROP := 0.42
const SPIDER_STAY := 4.6
const SPIDER_UP := 1.4
const ANTS := 9
const ANT_GAP := 6.4
const ANT_SPEED := 4.6
const TRAIN_SPEED := 20.0
const TRAIN_LEN := 5           # engine and wagons
const TRAIN_GAP := 6.6
const VAC_SPEED := 13.0
const MANTIS_BEAT := 1.3       # seconds between two strikes
const MANTIS_N := 4            # strikes once it is awake
const SLUG_SPEED := 1.7
const SLUG_WAY := 64.0         # units it travels along the road, then it rests
const SLUG_BEHIND := 34.0      # and how long its slime already is at the start
const SLUG_R := 1.9            # half the width of the slime
const ROLL := 9.0              # units/s a loose fruit rolls towards you
const ROLL_LIFE := 5.6
const BALLS := {               # radius, how many, what it does (true sizes: an orange is 8 cm = 4 units)
	"orange": [2.0, 1, "flip"], "apple": [2.0, 1, "flip"], "tomato": [1.9, 1, "flip"], "ball": [3.1, 1, "flip"], "football": [4.2, 1, "flip"],
	"beachball": [5.0, 1, "bounce"], "marble": [0.85, 5, "spin"], "acorn": [1.0, 4, "spin"]}
## Seconds before the first person arrives that it starts (the dog, the vacuum and the train need as long as their way is).
const LEAD := {"roller": 1.9, "roach": 1.15, "spider": 1.35, "mantis": 1.25, "beetle": 3.5, "ladybug": 2.3}
## These do it again on every lap; the others once in a race.
const AGAIN := ["dog", "vacuum", "train", "mantis"]

static func setup(t: Dictionary, defs: Array) -> Array:
	var out: Array = []
	for q in defs:
		var kind := str(q[0])
		var o: Dictionary = q[2]
		var i := int(q[1])
		var p: Vector3 = t.pos[i]
		var far: Array = [float(o.get("l", 40.0)), float(o.get("r", 40.0))]
		if bool(t.mirror):
			far.reverse()
		var b := {"kind": kind, "i": i, "t": t, "pos": Vector2(p.x, p.z), "y": p.y, "dir": t.dir[i], "right": t.right[i], "half": float(t.half),
			"seed": float(out.size()) * 1.7 + float(i % 7) * 0.31, "id": out.size(), "extra": str(o.get("what", "")), "far": far, "count": 0}
		b["side"] = 1.0 if _hash(b.seed + 2.0) > 0.5 else -1.0
		if kind in LEAD or kind in AGAIN:
			b["go"] = -1.0       # race clock when it started
			b["lap"] = 0         # the lap it lies in wait on (0 = the first)
			b["lead"] = LEAD.get(kind, 0.0)
		match kind:
			"cat":
				var seat: Array = o.seat
				b["side"] = float(seat[0]) * float(t.flip)
				b["sit"] = float(seat[1])
				b["reach"] = 18.0
			"dog", "vacuum", "train":
				var size: float = {"dog": 15.0, "vacuum": 9.0, "train": 3.0}[kind]
				b["a"] = -clampf(float(far[0]) - size, 14.0, 72.0)
				b["b"] = clampf(float(far[1]) - size, 14.0, 72.0)
				b["side"] = -1.0 if -float(b.a) > float(b.b) else 1.0         # it starts where it has the longer way
				b["reach"] = maxf(float(b.b), -float(b.a)) + 20.0
				_aim(b)
			"spider":
				b["reach"] = 30.0
			"ants":
				b["reach"] = 36.0
				b["down"] = {}       # ant -> clock when it was knocked over
			"roller":
				b["roll"] = BALLS.get(b.extra, BALLS.ball)
				b["reach"] = 70.0
			"roach":
				b["reach"] = 120.0
			"slug":
				b["reach"] = SLUG_WAY + 10.0
			_:
				b["reach"] = 26.0
		out.append(b)
	return out

static func _hash(x: float) -> float:
	return fposmod(sin(x * 127.1) * 43758.5453, 1.0)

static func on_road(b: Dictionary, side: float, along: float) -> Vector2:
	return (b.pos as Vector2) + (b.right as Vector2) * side + (b.dir as Vector2) * along

## A point on the road itself, `along` units further on than the beast's spot, `d` units right of the middle: it follows bends and slopes.
static func spot(b: Dictionary, along: float, d: float) -> Vector3:
	return Tracks.at(b.t, float(b.i) + along / float(b.t.step), d)

static func heading(b: Dictionary, along: float) -> Vector2:
	return b.t.dir[posmod(int(b.i) + int(along / float(b.t.step)), int(b.t.n))]

## Seconds since it started, or -1.
static func age(b: Dictionary, T: float) -> float:
	return T - float(b.go) if float(b.go) >= 0.0 and T >= float(b.go) else -1.0

## It has started and is through with it: the next lap it may come again.
static func over(b: Dictionary, T: float) -> bool:
	var s := age(b, T)
	return s > {"roller": ROLL_LIFE + 1.5, "roach": 5.5, "spider": SPIDER_DROP + SPIDER_STAY + SPIDER_UP, "mantis": MANTIS_BEAT * (MANTIS_N + 1), "beetle": 9.0, "ladybug": 8.0}.get(str(b.kind), 12.0)

## Wakes it. What crosses the road comes from the other side each time.
static func wake(b: Dictionary, T: float) -> void:
	b.go = T
	b.count += 1

## It has been across: the next time it comes from where it is now.
static func turn_round(b: Dictionary) -> void:
	if b.has("a"):
		b.side = -float(b.side)
		b.turned = int(b.get("turned", 0)) + 1
		_aim(b)

static func _aim(b: Dictionary) -> void:
	var from := absf(float(b.a) if float(b.side) < 0.0 else float(b.b))
	match str(b.kind):
		"dog": b.lead = from / DOG_SPEED
		"vacuum": b.lead = from / VAC_SPEED - 0.1
		"train": b.lead = from / TRAIN_SPEED + 0.2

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

## What crosses from one side to the other and stays there: {"x" (along the road's right), "way", "go" (is it moving), "step"}.
static func crossing(b: Dictionary, T: float, speed: float) -> Dictionary:
	var ends := [float(b.a), float(b.b)]             # (turn_round() swaps them after each crossing)
	if float(b.side) > 0.0:
		ends.reverse()
	var s := age(b, T)
	var from: float = ends[0]
	var to: float = ends[1]
	var way := signf(to - from)
	var x := from
	if s >= 0.0:
		x = from + way * minf(s * speed, absf(to - from))
	return {"x": x, "way": way, "go": s >= 0.0 and x != to, "step": absf(x - from), "there": absf(x - to) < 0.01, "end": absf(to - x)}

static func dog(b: Dictionary, T: float) -> Dictionary:
	var c := crossing(b, T, DOG_SPEED)
	c["at"] = on_road(b, c.x, 0.0)
	return c

static func vacuum(b: Dictionary, T: float) -> Dictionary:
	var c := crossing(b, T, VAC_SPEED)
	c["at"] = on_road(b, c.x, sin(float(c.step) * 0.09) * 2.5)
	return c

## The train goes on until its last wagon is in the tunnel.
static func train(b: Dictionary, T: float) -> Dictionary:
	var c := crossing(b, T, TRAIN_SPEED)
	if c.there:
		c.x += float(c.way) * minf(age(b, T) * TRAIN_SPEED - float(c.step), TRAIN_LEN * TRAIN_GAP)
	return c

## What has come loose: a list of {"at" (Vector2), "y", "r", "turn" (how far it has rolled), "on" (out on the road)}. Before
## that its pile stands beside the road ("rest"). It hops over the side wall, rolls towards you from wall to wall, and out.
static func roller(b: Dictionary, T: float) -> Array:
	var out: Array = []
	var s := age(b, T)
	var r := float(b.roll[0])
	var w := float(b.half) - r - 0.5
	var sd := float(b.side)
	for k in int(b.roll[1]):
		var u := s - k * 0.16
		if u < 0.0 or u > ROLL_LIFE + 1.0:
			continue
		var d0 := sd * (float(b.half) + 7.0)
		var d := 0.0
		var along := (_hash(b.seed + k * 3.1) - 0.5) * (3.0 if k > 0 else 0.0)
		var up := 0.0
		var rolled := maxf(0.0, minf(u, ROLL_LIFE) - 0.5)
		var swing := fposmod(rolled * (5.0 + 1.3 * _hash(b.seed + k)) + 0.6, 4.0 * w)         # from wall to wall
		var zig := sd * (w - swing if swing < 2.0 * w else swing - 3.0 * w)
		along -= rolled * ROLL * (1.0 + 0.16 * k)
		if u < 0.5:
			var f := u / 0.5
			d = lerpf(d0, sd * (w - 0.6), f)
			up = lerpf(3.0, 0.0, f) + sin(f * PI) * 3.4
		elif u < ROLL_LIFE:
			d = zig
			up = absf(sin(rolled * 6.0)) * 1.6 * exp(-rolled * 1.6)
		else:
			var f := u - ROLL_LIFE
			var to := signf(zig) if zig != 0.0 else 1.0
			d = zig + to * f * 16.0
			up = 9.0 * f - 30.0 * f * f
		var p := spot(b, along, d)
		out.append({"at": Vector2(p.x, p.z), "y": p.y + up, "r": r, "turn": rolled * ROLL / r, "side": d / r, "along": along, "on": u < ROLL_LIFE and up < 2.0, "k": k})
	return out

static func ant(b: Dictionary, k: int, T: float) -> Vector2:
	var x: float = fposmod(T * ANT_SPEED + k * ANT_GAP, ANTS * ANT_GAP) - ANTS * ANT_GAP * 0.5
	return on_road(b, x, sin(x * 0.18 + b.seed) * 2.6)

## A roach over the wall, and away from you down the road in quick zigzags: {"at", "y", "turn" (heading), "run"} or {}.
static func roach(b: Dictionary, T: float) -> Dictionary:
	var s := age(b, T)
	if s < 0.0 or s > 5.0:
		return {}
	var w := float(b.half) - 1.8
	var sd := float(b.side)
	var dart := func(i: float) -> float:
		return sd * (float(b.half) + 6.0) if i < 0.0 else (w * (0.25 + 0.75 * _hash(i * 2.3 + b.seed)) * (1.0 if int(i) % 2 == 0 else -1.0) * -sd)
	var i := floorf(s / 0.55)
	var u := clampf((s - i * 0.55) / 0.42, 0.0, 1.0)
	var along := 20.0 * (i * 0.55 + 0.55 * smoothstep(0.0, 1.0, u))
	var d: float = lerpf(dart.call(i - 1.0), dart.call(i), smoothstep(0.0, 1.0, u))
	if s > 4.4:
		d = lerpf(d, sd * (float(b.half) + 8.0), (s - 4.4) / 0.6)
	var p := spot(b, along, d)
	var f := heading(b, along)
	var side: float = (float(dart.call(i)) - float(dart.call(i - 1.0))) / 11.0
	return {"at": Vector2(p.x, p.z), "y": p.y + _over(b, d), "turn": (f + Vector2(-f.y, f.x) * side * (1.0 if u < 1.0 else 0.2)).angle(), "run": u < 1.0, "along": along}

## How high something small has to climb where it crosses the side walls of the track.
static func _over(b: Dictionary, d: float) -> float:
	var edge := absf(absf(d) - float(b.half) - 0.6)
	return 2.0 * clampf(1.4 - edge, 0.0, 1.0) if int(b.t.surf[b.i]) == 0 and int(b.t.fall[b.i]) == 0 else 0.0

## A beetle, once across the road: [where, heading, is it walking].
static func beetle(b: Dictionary, T: float) -> Array:
	var span := minf(float(b.half) + 10.0, minf(float(b.far[0]), float(b.far[1])) - 2.0)
	var x := clampf(maxf(age(b, T), 0.0) * 4.7 - span, -span, span) * float(b.side)
	if int(b.count) == 0:
		x = -span * float(b.side)
	return [on_road(b, x, sin(x * 0.35) * 2.0), ((b.right as Vector2) * float(b.side)).angle(), age(b, T) >= 0.0 and absf(x) < span]

## A ladybug comes down on the road, walks along it, and flies off: {"at", "y", "turn", "fly" 0..1} or {}.
static func ladybug(b: Dictionary, T: float) -> Dictionary:
	var s := age(b, T)
	if s < 0.0 or s > 7.0:
		return {}
	var d := float(b.side) * 2.6 + sin(s * 0.9 + b.seed) * 2.2
	var fly := 1.0 - smoothstep(0.0, 1.0, s) + smoothstep(6.0, 7.0, s)
	var p := spot(b, maxf(0.0, s - 1.0) * 2.6, d)
	return {"at": Vector2(p.x, p.z), "y": p.y + fly * 26.0, "turn": heading(b, 0.0).angle() + 0.5 * cos(s * 0.9 + b.seed), "fly": fly}

## The slug creeps along the road, the way you drive, and leaves its slime behind: how far it has come, and the lane it keeps.
static func slug(b: Dictionary, T: float) -> float:
	return minf(maxf(T, 0.0) * SLUG_SPEED, SLUG_WAY)

static func slime_d(b: Dictionary, along: float) -> float:
	return sin(along * 0.085 + b.seed) * 3.4

## Is a car at sample `fi`, d units right of the middle, in the slime?
static func slimy(b: Dictionary, T: float, fi: float, d: float) -> bool:
	var n := float(b.t.n)
	var along := (fposmod(fi - float(b.i) + n / 2.0, n) - n / 2.0) * float(b.t.step)
	return along > -SLUG_BEHIND and along < slug(b, T) and absf(d - slime_d(b, along)) < SLUG_R + 0.5

## The mantis beside the road: {"warn" 0..1 (its arms are drawn back), "hit" 0..1 (they are out), "live", "d" (the lane it strikes at)}.
static func mantis(b: Dictionary, T: float) -> Dictionary:
	var s := age(b, T)
	var beat := floorf(s / MANTIS_BEAT)
	var u := s - beat * MANTIS_BEAT
	if s < 0.0 or beat >= MANTIS_N:
		return {"warn": 0.0, "hit": 0.0, "live": false, "d": 0.0, "awake": s >= 0.0 and not over(b, T)}
	var d := (_hash(beat * 1.9 + b.seed + int(b.count)) - 0.5) * 1.5 * float(b.half)
	return {"warn": smoothstep(0.1, 0.5, u) * (1.0 - smoothstep(0.66, 0.72, u)), "hit": smoothstep(0.66, 0.74, u) * (1.0 - smoothstep(0.95, 1.25, u)), "live": u > 0.70 and u < 1.0, "d": d, "awake": true}

## A drop from the tap or a wet pipe: {"at", "fall" 1 (up high) .. 0 (it lands), "splash" 0..1 after that}.
static func drip(b: Dictionary, T: float) -> Dictionary:
	var u: float = T + b.seed
	var beat := floorf(u / 1.35)
	var s: float = u - beat * 1.35
	return {"at": on_road(b, (_hash(beat + b.seed) - 0.5) * 1.5 * float(b.half), (_hash(beat * 5.1) - 0.5) * 12.0), "fall": clampf(1.0 - s / 0.8, 0.0, 1.0), "splash": clampf((s - 0.8) / 0.45, 0.0, 1.0)}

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
	var y := float(b.y)
	match str(b.kind):
		"cat":
			var c := cat(b, T)
			if c.live:
				out.append([c.at.x, c.at.y, CAT_R, "flip", -1, y])
		"dog":
			var d := dog(b, T)
			if absf(float(d.x)) > float(b.half) + 18.0:
				return out
			var f: Vector2 = (b.right as Vector2) * float(d.way)
			var s := Vector2(-f.y, f.x)
			for k in 4:
				var p: Vector2 = d.at + s * DOG_PAWS[k].x + f * (DOG_PAWS[k].y + (sin(float(d.step) * 0.42 + (PI if k in [1, 2] else 0.0)) * 3.0 if d.go else 0.0))
				out.append([p.x, p.y, 3.0, "flip", -1, y])
		"spider":
			var q := spider(b, T)
			if not q.is_empty() and float(q.y) < 3.0:
				out.append([q.at.x, q.at.y, 5.0, "flip", -1, y])
		"ants":
			for k in ANTS:
				if T - float(b.down.get(k, -99.0)) > 2.6:
					var p := ant(b, k, T)
					out.append([p.x, p.y, 2.1, "knock", k, y])
		"roller":
			for q in roller(b, T):
				if q.on:
					out.append([q.at.x, q.at.y, float(q.r) * 1.2 + 0.4, str(b.roll[2]), -1, float(q.y)])
		"vacuum":
			var v := vacuum(b, T)
			if absf(float(v.x)) < float(b.half) + 12.0:
				out.append([v.at.x, v.at.y, 8.0, "bounce", -1, y])
		"train":
			var c := train(b, T)
			if int(b.count) == 0:
				return out
			for k in TRAIN_LEN:
				var x: float = c.x - float(c.way) * TRAIN_GAP * k
				if absf(x) < float(b.half) + 8.0:
					var p := on_road(b, x, 0.0)
					out.append([p.x, p.y, 3.2, "flip", -1, y])
		"roach":
			var r := roach(b, T)
			if not r.is_empty():
				out.append([r.at.x, r.at.y, 2.9, "spin", -1, float(r.y)])
		"beetle":
			var w := beetle(b, T)
			out.append([w[0].x, w[0].y, 4.0, "bounce", -1, y])
		"ladybug":
			var l := ladybug(b, T)
			if not l.is_empty() and float(l.fly) < 0.1:
				out.append([l.at.x, l.at.y, 2.7, "bounce", -1, float(l.y)])
		"slug":
			var s := slug(b, T)
			var p := spot(b, s, slime_d(b, s))
			out.append([p.x, p.z, 2.9, "bounce", -1, p.y])
		"mantis":
			var m := mantis(b, T)
			if m.live:
				var p := on_road(b, m.d, 0.0)
				out.append([p.x, p.y, 4.0, "flip", -1, y])
		"drip":
			var d := drip(b, T)
			if float(d.splash) > 0.0 and float(d.splash) < 0.6:
				out.append([d.at.x, d.at.y, 3.3, "spin", -1, y])
	return out
