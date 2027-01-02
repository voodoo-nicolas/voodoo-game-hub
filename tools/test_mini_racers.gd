extends SceneTree

## Mini Racers engine test (headless):
##   godot --headless --path . --script res://tools/test_mini_racers.gd -- --tracks=0-5
## Every course: bends no tighter than the cars can drive, no two stretches touching at one height, six computer drivers
## finish at every speed class, laps in order, nobody stuck, jumps cleared, falls rare. "--rules": jumps, falls,
## animals, the cat, Knockout, Coin Rush, a race kept and taken up again. No argument = everything.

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
	Tracks.house()                 # (read once, before the workers start)
	for ti in range(a0, a1 + 1):
		_geometry(ti)
		for sc in classes:
			_jobs.append([ti, sc])
	if not _jobs.is_empty():       # the races side by side: each has an engine of its own
		_told.resize(_jobs.size())
		var group := WorkerThreadPool.add_group_task(_race, _jobs.size(), 4, true)
		WorkerThreadPool.wait_for_group_task_completion(group)
		for told in _told:
			print(told[0])
			for f in told[1]:
				_check(false, f)
	if rules:
		_jumps()
		_falls()
		_loops()
		_ground()
		_animals()
		_nothing_to_throw()
		_cat()
		_modes()
		_kept()
	print("FAILED: %d" % fails if fails > 0 else "ALL OK")
	quit(1 if fails > 0 else 0)

var _jobs: Array = []
var _told: Array = []

## (Bends, distances, furniture in the road: tools/mini_racers_house.py checks them as it lays a course.)
func _geometry(ti: int) -> void:
	for mirror in [false, true]:
		var t := Tracks.build(ti, mirror)
		_check(t.n > 500, "%s is short" % t.id)
		for i in t.n:
			_check(is_finite(t.dir[i].x) and t.dir[i].length() > 0.9, "%s: no heading at %d" % [t.id, i])
			if i != int(t.seam) and t.rail[i] == 0 and t.rail[(i + 1) % t.n] == 0:
				_check(t.dir[i].dot(t.dir[(i + 1) % t.n]) > 0.95, "%s: a kink at %d" % [t.id, i])
		for b in Beasts.setup(t, t.beasts):
			_check(b.pos.is_finite(), "%s: %s nowhere" % [t.id, b.kind])

func _race(job: int) -> void:
	var ti: int = _jobs[job][0]
	var sc: int = _jobs[job][1]
	var bad: Array = []
	var e = Eng.new()
	e.setup(ti, 0, sc, false, 6, 100 + ti, {"rule": "cat"})
	var count := {}
	var falls := {}
	var still := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var worst := 0.0
	var where := 0
	var airs := 0.0
	while not e.done and e.t < 300.0:
		e.step(DT)
		for ev in e.events:
			count[ev[0]] = int(count.get(ev[0], 0)) + 1
			if ev[0] in ["beast", "boing"]:
				count["by " + str(ev[2])] = int(count.get("by " + str(ev[2]), 0)) + 1
			if ev[0] == "land":
				airs = maxf(airs, float(ev[2]))
			elif ev[0] == "fall":
				var at: int = e.kart(ev[1]).idx / 10 * 10
				falls[at] = int(falls.get(at, 0)) + 1
		e.events.clear()
		for k in e.karts:
			if not is_finite(k.y) or k.y < -60.0:
				bad.append("%s: height %.1f" % [e.track.id, k.y])
			if e.t > 1.0 and absf(k.f) < 2.0 and k.fall_t <= 0.0 and not k.finished and not k.out:
				still[k.id] += DT
				if still[k.id] > worst:
					worst = still[k.id]
					where = k.idx
			else:
				still[k.id] = 0.0
	var falls_n := int(count.get("fall", 0))
	if not e.done:
		bad.append("%s class %d: not finished after %.0f s (%s)" % [e.track.id, sc, e.t, e.karts.map(func(k): return k.idx)])
	if worst > 6.0:
		bad.append("%s class %d: a car stood still for %.1f s at %d" % [e.track.id, sc, worst, where])
	if falls_n > 6:
		bad.append("%s class %d: %d falls, at %s" % [e.track.id, sc, falls_n, falls])
	var win: float = INF
	for k in e.karts:
		if k.finished:
			win = minf(win, k.finish_time)
	var last := ""
	if e.hunted():
		var eaten: int = e.ko_log.size()
		last = "  eaten %d (%s)" % [eaten, " ".join(e.ko_log.map(func(q): return "%.0f" % q[1]))]
		if eaten > 4 or eaten < 2 or e.finish_count < 2:
			bad.append("%s class %d: the cat ate %d, %d came in" % [e.track.id, sc, eaten, e.finish_count])
	var who := {}
	for key in count:
		if str(key).begins_with("by "):
			who[str(key).substr(3)] = count[key]
	last += "  " + str(who).replace('"', "")
	_told[job] = ["%-11s %d  %5.1f s  lap %4.1f  %s  air %.2f%s" % [e.track.id, sc, win, win / e.laps, " ".join(["fall", "jump", "beast", "boing", "ant", "wakes", "wall", "spin", "flip", "slip_on", "pad"].map(func(k): return "%s %d" % [k, int(count.get(k, 0))])), airs, last], bad]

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
			var fast := _run(_alone(ti, q.i, 24, 26.0), 3.8)
			_check("jump" in fast and "land" in fast, "%s: no flight off the ramp at %d: %s" % [t.id, q.i, fast])
			_check(not "fall" in fast, "%s: a full-speed jump falls short" % t.id)
			if int(q.gap) > 0:
				var e = _alone(ti, q.i, 7, 5.0)
				e.kart(0).speed_mul = 0.3
				var slow := _run(e, 5.0)
				_check("fall" in slow and "respawn" in slow, "%s: a slow car clears the hole at %d: %s, idx %d, f %.1f" % [t.id, q.i, slow, e.kart(0).idx, e.kart(0).f])

func _find(id: String) -> int:
	return range(Tracks.count()).filter(func(i): return Tracks.TRACKS[i].id == id)[0]

## Every loop is driven round, fast or slow, and turns the car over on the way.
func _loops() -> void:
	var seen := 0
	for ti in Tracks.count():
		var t := Tracks.build(ti)
		for q in t.loops:
			for f in [26.0, 9.0]:
				var e = _alone(ti, q.i, 12, f)
				var high := 0.0
				var ev := {}
				for s in 400:
					e.kart(0).in_gas = true
					e.step(DT)
					high = maxf(high, e.kart(0).y - float(q.y))
					for x in e.events:
						ev[x[0]] = true
					e.events.clear()
				_check(ev.has("loop") and ev.has("loop_out") and high > 20.0 and not ev.has("fall") and absf(e.kart(0).prog - e.kart(0).idx) < 1.1 and e.kart(0).idx > int(q.i) + int(q.n), "%s: the loop at %d from %.0f units/s (%s, %.0f high, idx %d, prog %.1f)" % [t.id, q.i, f, ev.keys(), high, e.kart(0).idx, e.kart(0).prog])
				seen += 1
	print("loops driven: ", seen)

## Dirt is slower than the track and shakes, a spill spins you, a pad only works where it is drawn.
func _ground() -> void:
	var dirt := _find("anthill")
	var e = _alone(dirt, 40, 0, 20.0)
	_run(e, 2.0)
	_check(e.kart(0).f < e.kart(0).top * 0.9 and e.kart(0).shake > 0.2, "dirt: %.1f units/s, shake %.2f" % [e.kart(0).f, e.kart(0).shake])
	var n := 0
	for ti in Tracks.count():
		var t := Tracks.build(ti)
		for z in t.mud:
			e = _alone(ti, z.i, 6, 20.0)
			var k = e.kart(0)
			var p := Tracks.at(t, z.i - 6, z.d)
			k.pos = Vector2(p.x, p.z)
			var seen := {}
			for s in 60:
				k.in_gas = true
				var to: Vector3 = Tracks.at(t, k.idx + 4.0, z.d)
				k.in_steer = clampf(wrapf((Vector2(to.x, to.z) - k.pos).angle() - k.a, -PI, PI) * 3.0, -1.0, 1.0)
				e.step(DT)
				for ev in e.events:
					seen[ev[0]] = true
				if k.mud:
					seen["mud"] = true
				e.events.clear()
			_check(seen.has({"juice": "spin", "milk": "spin", "coffee": "spin", "soda": "spin", "soap": "slip_on", "puddle": "slip_on"}.get(z.kind, "mud")), "%s: the %s does nothing (%s)" % [t.id, z.kind, seen.keys()])
			n += 1
		for b in t.boosts:
			for off in [0.0, 3.0]:
				e = _alone(ti, b.i, 5, 20.0)
				var k = e.kart(0)
				var side: float = float(b.d) + (off if b.d <= 0.0 else -off)
				var p := Tracks.at(t, b.i - 5, side)
				k.pos = Vector2(p.x, p.z)
				var got := false
				for s in 40:
					var to: Vector3 = Tracks.at(t, k.idx + 3.0, side)
					k.in_gas = true
					k.in_steer = clampf(wrapf((Vector2(to.x, to.z) - k.pos).angle() - k.a, -PI, PI) * 3.0, -1.0, 1.0)
					e.step(DT)
					got = got or e.events.any(func(ev): return ev[0] == "pad")
					e.events.clear()
				_check(got == (off == 0.0), "%s: the pad at %d %s" % [t.id, b.i, "does nothing" if off == 0.0 else "works from beside it"])
	print("spills and patches tried: ", n)

func _falls() -> void:
	var sofa := _find("sofa")
	var t := Tracks.build(sofa)
	var high: int = range(int(t.finish)).filter(func(i): return t.fall[i] == 1 and t.hole[i] == 0 and t.hole[i + 4] == 0 and t.fall[i + 5] == 1)[0]
	var e = _alone(sofa, high + 2, 0, 20.0)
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
	# the side walls hold
	e = _alone(0, 60, 0, 20.0)
	k = e.kart(0)
	k.a += PI / 2.0
	k.vel = Vector2.from_angle(k.a) * 20.0
	for s in 100:
		k.in_gas = true
		e.step(DT)
		_check(absf(k.d) <= float(e.track.limit) + 0.5, "through the side walls")

## Every animal on every course wakes when a car comes, touches one that stands in its way, and leaves one in the air alone.
func _animals() -> void:
	var met := {}
	for ti in Tracks.count():
		var t := Tracks.build(ti)
		for which in t.beasts.size():
			var e = Eng.new()
			e.setup(ti, 1, 1, true, 1, 9)
			var b: Dictionary = e.beasts[which]
			e.beasts = [b]
			var k = e.kart(0)
			if b.has("go"):        # driven up to it
				e.t = 20.0
				k.idx = posmod(int(b.i) - 70, int(t.n))
				k.prog = maxf(float(int(b.i) - 70), 1.0)
				k.f = 29.0
				var woke := false
				for s in 400:
					k.prog += 29.0 * DT / 2.0
					e.t += DT
					e._wakes(b)
					if float(b.go) >= 0.0:
						woke = true
						break
				_check(woke, "%s: the %s never wakes" % [t.id, b.kind])
			var from: float = e.t
			var told := ""
			for s in 1400:
				e.t = from + s * 0.01
				for c in Beasts.touch(b, e.t):
					if told != "" or (b.kind == "dog" and absf((Vector2(c[0], c[1]) - b.pos).dot(b.right)) > 7.0):
						continue
					k.pos = Vector2(c[0], c[1])
					k.y = c[5]
					for key in ["safe_t", "beast_t", "spin_t", "flip_t"]:
						k.set(key, 0.0)
					e.events.clear()
					e._beasts_meet()
					for ev in e.events:
						if ev[0] in ["beast", "boing", "ant"]:
							told = ev[0]
					k.pos = Vector2(c[0], c[1])
					for key in ["safe_t", "beast_t", "spin_t", "flip_t"]:
						k.set(key, 0.0)
					k.y = float(c[5]) + 4.0
					e.events.clear()
					e._beasts_meet()
					_check(e.events.is_empty(), "%s touches a car in the air" % b.kind)
			_check(told != "", "%s: the %s touches nobody" % [t.id, b.kind])
			if b.has("go") and not (b.kind in Beasts.AGAIN):       # once in a race
				e.t += 30.0
				for s in 200:
					k.prog += 20.0
					e._wakes(b)
				_check(int(b.count) == 1, "%s: the %s comes %d times" % [t.id, b.kind, b.count])
			met[b.kind] = int(met.get(b.kind, 0)) + 1
	print("animals: ", met)

## A race, not a battle: no boxes, no items, and nothing in the engine that could throw one.
func _nothing_to_throw() -> void:
	var e = Eng.new()
	for word in ["boxes", "objs"]:
		_check(e.get(word) == null, "the engine still has %s" % word)
	for word in ["item", "shield_t", "in_use"]:
		_check(Eng.Kart.new().get(word) == null, "a car still has %s" % word)

## The cat: it waits, runs, catches who dawdles, leaves alone who drives, and in a Knockout eats the last at each flag.
func _cat() -> void:
	for ti in Tracks.chases():
		# one that stops is eaten, and the race goes on
		var e = Eng.new()
		e.setup(ti, 1, 1, false, 6, 11, {"rule": "cat"})
		var seen: Array = []
		while not e.done and e.t < 200.0:
			e.kart(0).in_gas = e.t < 6.0
			e.step(DT)
			for ev in e.events:
				if ev[0] in ["cat_go", "knocked", "gulp", "finish"]:
					seen.append(ev[0] if ev[1] != 0 else ev[0] + "!")
			e.events.clear()
			for k in e.karts:
				_check(k.out or k.finished or k.idx <= int(e.track.seam) or k.idx > int(e.track.seam) + 1, "%s: off its end" % e.track.id)
		_check(seen.size() > 2 and seen[0] == "cat_go" and seen[1] == "knocked!" and seen[2] == "gulp!", "%s: who stops is eaten first (%s)" % [e.track.id, seen])
		_check(e.done and e.kart(0).out and e.results()[-1] == 0, "%s: eaten first is last" % e.track.id)
		e = Eng.new()
		e.setup(ti, 1, 1, false, 6, 11, {"rule": "cat"})
		_check(e.rule == "cat" and not e.track.loops.size() and e.hunter.on and e.laps == 1, "%s is no Cat Chase" % e.track.id)
	# round courses have no cat behind them, except in a Knockout; and then none beside the road
	var e2 = Eng.new()
	e2.setup(0, 1, 1, false, 6, 1)
	_check(not e2.hunter.on, "a cat in an ordinary race")
	e2 = Eng.new()
	e2.setup(1, 1, 1, false, 6, 1, {"rule": "ko"})
	_check(e2.hunter.on and not e2.beasts.any(func(b): return b.kind == "cat"), "two cats at once")

func _modes() -> void:
	for ci in Tracks.CUPS.size():
		for ri in Tracks.CUPS[ci].tracks.size():
			var r := Tracks.race_of(ci, ri)
			_check(r.track >= 0 and r.track < Tracks.count(), "cup %d race %d" % [ci, ri])
	var e = Eng.new()
	e.setup(_find("bubbles"), 0, 1, false, 6, 4, {"rule": "ko"})
	var out := 0
	while not e.done and e.t < 260.0:
		e.step(DT)
		for ev in e.events:
			if ev[0] == "gulp":
				out += 1
				_check(absf(e.hunter.s - e.kart(ev[1]).prog - e.kart(ev[1]).along) < 3.0, "eaten from afar")
		e.events.clear()
	_check(e.done and out == 5, "Knockout: %d eaten" % out)
	e = Eng.new()
	e.setup(_find("veggies"), 0, 1, true, 1, 4, {"rule": "coins"})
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
