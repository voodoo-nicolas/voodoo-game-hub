extends SceneTree

## Mini Racers engine test (headless):
##   godot --headless --path . --script res://tools/test_mini_racers.gd -- --tracks=0-5
## Every course: bends no tighter than the cars can drive, no two stretches touching at one height, six computer drivers
## finish at every speed class, laps in order, nobody stuck, jumps cleared, falls rare. "--rules": jumps, falls, items,
## animals, Knockout, Coin Rush, a race kept and taken up again. No argument = everything.

const Eng = preload("res://scripts/games/mini_racers/mini_racers_engine.gd")
const Tracks = preload("res://scripts/games/mini_racers/mini_racers_tracks.gd")
const Beasts = preload("res://scripts/games/mini_racers/mini_racers_beasts.gd")
const DT := 1.0 / 50.0

var fails := 0

func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("  FAIL: ", what)

func _initialize() -> void:
	var a0 := 0
	var a1 := Tracks.count() - 1
	var rules := true
	var classes := [0, 1, 2]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tracks="):
			a0 = int(a.get_slice("=", 1).get_slice("-", 0))
			a1 = int(a.get_slice("=", 1).get_slice("-", 1))
			rules = false
		elif a.begins_with("--class="):
			classes = [int(a.get_slice("=", 1))]
		elif a == "--rules":
			a1 = -1
	for ti in range(a0, a1 + 1):
		_geometry(ti)
		for sc in classes:
			_race(ti, sc)
	if rules:
		_jumps()
		_falls()
		_animals()
		_items()
		_modes()
		_kept()
	print("FAILED: %d" % fails if fails > 0 else "ALL OK")
	quit(1 if fails > 0 else 0)

func _geometry(ti: int) -> void:
	for mirror in [false, true]:
		var t := Tracks.build(ti, mirror)
		var tight := 0.0
		for c in t.curv:
			tight = maxf(tight, absf(c))
		_check(1.0 / tight > 14.0, "%s: a bend of %.1f" % [t.id, 1.0 / tight])
		var near := INF
		for i in range(0, t.n, 2):
			for j in range(i + 30, t.n, 2):
				if t.n - (j - i) < 30 or absf(t.pos[i].y - t.pos[j].y) > 8.0:
					continue
				near = minf(near, Vector2(t.pos[i].x - t.pos[j].x, t.pos[i].z - t.pos[j].z).length())
		_check(near > 27.0, "%s: two stretches %.1f apart" % [t.id, near])
	var t2 := Tracks.build(ti)
	for b in Beasts.setup(t2, Tracks.TRACKS[ti].beasts):
		_check(t2.pos[b.i].y < 0.4, "%s: %s stands on a lift" % [t2.id, b.kind])

func _race(ti: int, sc: int) -> void:
	var e = Eng.new()
	e.setup(ti, 0, sc, false, 6, 100 + ti)
	var count := {}
	var still := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var worst := 0.0
	var airs := 0.0
	while not e.done and e.t < 260.0:
		e.step(DT)
		for ev in e.events:
			count[ev[0]] = int(count.get(ev[0], 0)) + 1
			if ev[0] == "land":
				airs = maxf(airs, float(ev[2]))
		e.events.clear()
		for k in e.karts:
			_check(is_finite(k.y) and k.y > -40.0, "%s: height %.1f" % [e.track.id, k.y])
			if e.t > 1.0 and absf(k.f) < 2.0 and k.fall_t <= 0.0 and not k.finished:
				still[k.id] += DT
				worst = maxf(worst, still[k.id])
			else:
				still[k.id] = 0.0
	_check(e.done, "%s class %d: not finished after %.0f s" % [e.track.id, sc, e.t])
	_check(worst < 6.0, "%s class %d: a car stood still for %.1f s" % [e.track.id, sc, worst])
	_check(int(count.get("fall", 0)) <= 5, "%s class %d: %d falls" % [e.track.id, sc, int(count.get("fall", 0))])
	var win: float = INF
	for k in e.karts:
		if k.finished:
			win = minf(win, k.finish_time)
	print("%-11s %d  %5.1f s  lap %4.1f  %s  air %.2f" % [e.track.id, sc, win, win / 3.0, " ".join(["fall", "jump", "beast", "boing", "ant", "spider", "wall", "spin", "flip"].map(func(k): return "%s %d" % [k, int(count.get(k, 0))])), airs])

## A car alone on a course, put `back` samples before sample i at speed f, full throttle down the middle.
func _alone(ti: int, i: int, back: int, f: float):
	var e = Eng.new()
	e.setup(ti, 1, 1, true, 1, 5, {"tame": true})
	e.t = 0.01
	var k = e.kart(0)
	var at := posmod(i - back, int(e.track.n))
	var p: Vector3 = Tracks.at(e.track, at, 0.0)
	k.pos = Vector2(p.x, p.z)
	k.y = p.y
	k.idx = at
	k.prog = at
	k.a = e.track.dir[at].angle()
	k.vel = e.track.dir[at] * f
	k.f = f
	return e

func _run(e, secs: float) -> Array:
	var seen: Array = []
	var k = e.kart(0)
	for s in int(secs / DT):
		k.in_gas = true
		var to: Vector3 = Tracks.at(e.track, k.idx + 5.0, 0.0)
		k.in_steer = clampf(wrapf((Vector2(to.x, to.z) - k.pos).angle() - k.a, -PI, PI) * 3.0, -1.0, 1.0)
		e.step(DT)
		for ev in e.events:
			seen.append(ev[0])
		e.events.clear()
	return seen

func _jumps() -> void:
	for ti in Tracks.count():
		var t := Tracks.build(ti)
		for q in t.jumps:
			var fast := _run(_alone(ti, q.i, 24, 26.0), 2.6)
			_check("jump" in fast and "land" in fast, "%s: no flight off its ramp" % t.id)
			_check(not "fall" in fast, "%s: a full-speed jump falls short" % t.id)
			if int(q.gap) > 0:
				var e = _alone(ti, q.i, 7, 5.0)
				e.kart(0).speed_mul = 0.3
				var slow := _run(e, 4.0)
				_check("fall" in slow and "respawn" in slow, "%s: a slow car clears the hole" % t.id)

func _falls() -> void:
	var t := Tracks.build(4)      # Sofa Summit
	var high := 0
	for i in t.n:
		if t.pos[i].y > t.pos[high].y:
			high = i
	var e = _alone(4, high, 0, 20.0)
	var k = e.kart(0)
	k.a += PI / 2.0
	k.vel = Vector2.from_angle(k.a) * 20.0
	var seen: Array = []
	for s in 150:
		e.step(DT)
		for ev in e.events:
			seen.append(ev[0])
		e.events.clear()
	_check("fall" in seen and "respawn" in seen, "off the sofa's edge: no fall")
	_check(absf(k.y - t.pos[k.idx].y) < 0.6, "put back at the wrong height")
	# on the floor the bumpers hold
	e = _alone(0, 60, 0, 20.0)
	k = e.kart(0)
	k.a += PI / 2.0
	k.vel = Vector2.from_angle(k.a) * 20.0
	for s in 100:
		k.in_gas = true
		e.step(DT)
		_check(absf(k.d) <= float(e.track.limit) + 0.01, "through the bumpers")

func _animals() -> void:
	var met := {}
	for ti in Tracks.count():
		for q in Tracks.TRACKS[ti].beasts:
			if met.has(q[0]):
				continue
			var e = Eng.new()
			e.setup(ti, 1, 1, true, 1, 9)
			var b: Dictionary = {}
			for x in e.beasts:
				if x.kind == q[0]:
					b = x
					break
			var k = e.kart(0)
			var told := ""
			if q[0] == "spider":
				e.t = 20.0
				k.prog = float(e.track.n) + int(b.i) - Beasts.SPIDER_AHEAD + 1.0
				k.idx = posmod(int(k.prog), int(e.track.n))
				var p: Vector3 = e.track.pos[k.idx]
				k.pos = Vector2(p.x, p.z)
				e.step(DT)
				told = "beast" if e.events.any(func(ev): return ev[0] == "spider") else ""
				_check(not Beasts.touch(b, e.t + 1.0).is_empty(), "the spider touches nobody")
			else:
				# a car parked wherever the thing passes within the next 40 seconds
				for s in 4000:
					e.t = 1.0 + s * 0.01
					var c := Beasts.touch(b, e.t)
					if c.is_empty():
						continue
					k.pos = Vector2(c[0][0], c[0][1])
					k.y = b.y
					k.safe_t = 0.0
					k.beast_t = 0.0
					e.events.clear()
					e._beasts_meet()
					for ev in e.events:
						if ev[0] in ["beast", "boing", "ant"]:
							told = ev[0]
					if told != "":
						# and high above it nothing happens
						k.beast_t = 0.0
						k.safe_t = 0.0
						k.spin_t = 0.0
						k.y = b.y + 4.0
						e.events.clear()
						e._beasts_meet()
						_check(e.events.is_empty(), "%s touches a car in the air" % q[0])
						break
			_check(told != "", "%s: never touches anyone" % q[0])
			met[q[0]] = told
	print("animals: ", met)

func _items() -> void:
	for it in Eng.ITEM_NAMES.size():
		var e = Eng.new()
		e.setup(0, 1, 1, false, 6, 3, {"tame": true})
		e.t = 1.0
		var k = e.kart(0)
		var foe = e.kart(1)
		e._rank()
		# the foe 12 samples ahead, standing; for the butter: behind
		var i := 40
		for x in e.karts:
			var p: Vector3 = Tracks.at(e.track, 200 + x.id * 12, 0.0)
			x.pos = Vector2(p.x, p.z)
			x.idx = 200 + x.id * 12
			x.prog = x.idx
			x.remote = x.id > 1
			x.n_pos = x.pos
		var a: Vector3 = e.track.pos[i]
		var b: Vector3 = e.track.pos[i + 12]
		k.pos = Vector2(a.x, a.z)
		k.idx = i
		k.prog = i
		foe.pos = Vector2(b.x, b.z)
		k.a = (foe.pos - k.pos).angle()
		foe.idx = i + 12
		foe.prog = i + 12
		foe.human = true
		k.place = 6
		foe.place = 5 if it != Eng.SKYFALL else 1
		k.item = it
		k.item_n = 3 if it == Eng.TRIPLE else 1
		e._use_item(k)
		var hit := false
		for s in 200:
			if it == Eng.SLICK and s == 40:
				foe.pos = e.objs[0].pos
			e._step_objs(DT)
			for ev in e.events:
				if ev[0] in ["spin", "flip"] and ev[1] == 1:
					hit = true
			e.events.clear()
		match it:
			Eng.NITRO, Eng.TRIPLE:
				_check(k.boost_t > 0.0, "no boost")
				_check(it == Eng.NITRO or k.item_n == 2, "three do not make three")
			Eng.SHIELD:
				_check(not e.hit(k, "flip", 1) and k.flip_t <= 0.0, "the bubble does not hold")
			_:
				_check(hit, "%s hits nobody" % Eng.ITEM_NAMES[it])
	var e2 = Eng.new()
	e2.setup(0, 0, 1)
	for row in Eng.ITEM_ODDS:
		var sum := 0
		for key in row:
			sum += row[key]
		_check(sum == 100, "odds that are not 100: %d" % sum)

func _modes() -> void:
	for ci in Tracks.CUPS.size():
		for ri in Tracks.CUPS[ci].tracks.size():
			var r := Tracks.race_of(ci, ri)
			_check(r.track >= 0 and r.track < Tracks.count(), "cup %d race %d" % [ci, ri])
	var e = Eng.new()
	e.setup(3, 0, 1, false, 6, 4, {"rule": "ko"})
	var out := 0
	while not e.done and e.t < 260.0:
		e.step(DT)
		for ev in e.events:
			if ev[0] == "knocked":
				out += 1
		e.events.clear()
	_check(e.done and out == 5, "Knockout: %d out" % out)
	e = Eng.new()
	e.setup(15, 0, 1, true, 1, 4, {"rule": "coins"})
	while not e.done and e.t < 200.0:
		e.step(DT)
		e.events.clear()
	_check(e.done and e.coins_got > 20, "Coin Rush: %d coins" % e.coins_got)
	print("coins ", e.coins_got, " of ", e.coins.size())

func _kept() -> void:
	var e = Eng.new()
	e.setup(16, 0, 1, false, 6, 8)
	for s in 1500:
		e.step(DT)
		e.events.clear()
	var kept = JSON.parse_string(JSON.stringify(e.snapshot()))
	var f = Eng.new()
	f.setup(16, 0, 1, false, 6, 8)
	_check(f.restore(kept), "a kept race is refused")
	for i in 6:
		_check(f.kart(i).pos.distance_to(e.kart(i).pos) < 0.01 and f.kart(i).place == e.kart(i).place, "a kept race comes back different")
	while not f.done and f.t < 260.0:
		f.step(DT)
		f.events.clear()
	_check(f.done, "a kept race never ends")
