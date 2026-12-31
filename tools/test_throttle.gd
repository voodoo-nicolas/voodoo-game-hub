extends SceneTree

## Throttle's rules, headless:
##   godot --headless --path . --script res://tools/test_throttle.gd -- [--tracks=0-7] [--rest] [--oneway] [--geo] [--laps, after --tracks]
## Every course: bends wide enough, stretches apart, every feature laid, streams under water; then six computer riders
## finish a race at each speed class. --rest: jumps, landings, tricks, crashes, start, surfaces, snapshot, online, knockout.

const Eng = preload("res://scripts/games/throttle/throttle_engine.gd")
const Tracks = preload("res://scripts/games/throttle/throttle_tracks.gd")
const DT := 1.0 / 60.0
var fails := 0
var rules_done := true

func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("  FAIL: ", what)

func _initialize() -> void:
	var first := 0
	var last := Tracks.count() - 1
	var rest := true
	var geo := false
	var classes := [0, 1, 2]
	var all := true
	var one_way := true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tracks="):
			first = int(a.get_slice("=", 1).get_slice("-", 0))
			last = mini(last, int(a.get_slice("=", 1).get_slice("-", 1)))
			rest = false
			one_way = false
		elif a.begins_with("--class="):
			classes = [int(a.get_slice("=", 1))]
		elif a == "--geo":
			geo = true
			rest = false
			one_way = false
		elif a == "--rest":
			all = false
			one_way = false
		elif a == "--oneway":
			all = false
			rest = false
		elif a == "--laps":
			_lap_times(first, last)
			quit(0)
			return
	if all:
		for ti in range(first, last + 1):
			_geometry(ti)
			if not geo:
				for sc in classes:
					_race(ti, sc)
	if rest:
		rules_done = false
		_rules()
		_check(rules_done, "the rules test stopped half way (a script error above)")
	if one_way:
		rules_done = false
		_one_way()
		_check(rules_done, "the one-way test stopped half way (a script error above)")
	print("THROTTLE TEST: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails > 0 else 0)

func _geometry(ti: int) -> void:
	for mir in [false, true]:
		var t := Tracks.build(ti, mir)
		var n: int = t.n
		var maxc := 0.0
		var steep := 0.0
		var pinch := INF
		for i in n:
			if t.way and i > n - 8 or i == int(t.end) - 1 or (t.way and i > int(t.end) - 6 and i < int(t.end) + 4):      # the seam
				continue
			maxc = maxf(maxc, absf(t.curv[i]))
			pinch = minf(pinch, 1.0 / maxf(absf(t.curv[i]), 0.001) - float(t.lim[i]))
			var ledge := false
			for f in t.feats:
				ledge = ledge or (f.kind == "ledge" and posmod(i - int(f.i) + 4, n) < 14) or (f.kind == "cliff" and posmod(i - int(f.i) + 4, n) < 20)
			if not ledge:
				steep = maxf(steep, absf(t.base[(i + 4) % n] - t.base[i]) / 4.0)
		_check(pinch > 1.0, "%s: the inside edge of a bend is only %.1f m from its middle" % [t.id, pinch])
		if t.way:
			_check(int(t.fin) < int(t.end) - 50 and int(t.end) < n - 40, "%s: room to stop behind the finish" % t.id)
		_check(steep < 0.47, "%s: %.2f steep" % [t.id, steep])
		var close := INF
		for i in range(0, n, 3):
			for j in range(i + 3, n, 3):
				if mini(j - i, n - j + i) < 60:
					continue
				close = minf(close, Vector2(t.pos[i].x - t.pos[j].x, t.pos[i].z - t.pos[j].z).length())
		_check(close > float(t.limit) * 2.0 + 8.0, "%s: two stretches %.1f m apart" % [t.id, close])
		var asked: int = Tracks.TRACKS[ti].feats.size()
		_check(t.feats.size() >= asked - (2 if t.tight else 0), "%s: %d of %d features found room" % [t.id, t.feats.size(), asked])
		var bend := 0.0
		for f in t.feats:
			if f.kind in ["stream", "whoops", "river"]:
				_check(f.bend < 0.66, "%s: a %s turns %.0f degrees" % [t.id, f.kind, rad_to_deg(f.bend)])
			elif f.kind not in ["roll", "rocks", "log", "garden"]:
				bend = maxf(bend, f.bend)
				if f.bend > 0.44:
					print("    ", t.id, " ", f.kind, " at ", snappedf(float(f.i) / n, 0.01), " turns ", int(rad_to_deg(f.bend)))
		_check(bend < 0.46, "%s: a jump turns %.0f degrees" % [t.id, rad_to_deg(bend)])
		for i in n:
			if t.wet[i] == 1:
				for f in t.feats:
					if f.kind in ["stream", "river"] and posmod(i - int(f.i), n) <= int(f.n):
						_check(t.pos[i].y < float(f.level) + 0.3, "%s: the bed of a stream stands out of the water" % t.id)
		var down := 0
		var up := 0
		for i in n:
			down += 1 if t.run[i] > 0.0 else 0
			up += 1 if t.climb[i] > 0.0 else 0
		if t.way:
			_check(down > 200 and up > 60, "%s: only %d m of steep way down, %d m of climb" % [t.id, down, up])
		if not mir:
			print("%-11s down %d m, up %d m; " % [t.id, down, up], "%-11s %4.0f m, tightest %.0f m, steepest %.2f, apart %.0f m, %d features, a jump turns %.0f deg at most, checks %s" % [t.id, t.length, 1.0 / maxc, steep, close, t.feats.size(), rad_to_deg(bend), str(t.checks)])

func _race(ti: int, sc: int) -> void:
	var e = Eng.new()
	e.people_n = 0
	e.setup(ti, 0, sc, false, 6, 100 + ti * 10 + sc)
	var c := {}
	var steps := 0
	var ms := Time.get_ticks_msec()
	var air := 0.0
	while not e.done and steps < 48 * 330:
		e.step(1.0 / 48.0)
		steps += 1
		for ev in e.events:
			c[ev[0]] = int(c.get(ev[0], 0)) + 1
		e.events.clear()
	for b in e.bikes:
		air = maxf(air, b.best_air)
	_check(e.done, "%s class %d: never ended (%d of 6 in)" % [e.track.id, sc, e.finish_count])
	var win: float = e.bike(e.results()[0]).finish_time
	var tail: float = e.bike(e.results()[-1]).finish_time
	_check(tail - win < 60.0, "%s class %d: the last one came %.0f s after the winner" % [e.track.id, sc, tail - win])
	_check(int(c.get("crash", 0)) <= (14 if e.track.way else 6 * e.laps), "%s class %d: %d crashes" % [e.track.id, sc, int(c.get("crash", 0))])
	print("  class %d: %.1f s .. %.1f s (lap %.1f)  crashes %d edges %d tricks %d lands %d splashes %d longest air %.2f s (%.3f ms a step)" % [sc, win, tail, win / e.laps, int(c.get("crash", 0)), int(c.get("edge", 0)),
		int(c.get("trick", 0)), int(c.get("land", 0)), int(c.get("splash", 0)), air, float(Time.get_ticks_msec() - ms) / steps])

## The best lap of three by the computer's best rider, alone, as Practice runs it: Tracks.GOLD comes from here.
func _lap_times(first: int, last: int) -> void:
	for ti in range(first, last + 1):
		var e = Eng.new()
		e.setup(ti, 1, 1, true, 1, 7, {"rule": "free", "skill": 1.0})
		e.bike(0).human = false
		var steps := 0
		while e.bike(0).laps_done.size() < 3 and steps < 48 * 330:
			e.step(1.0 / 48.0)
			steps += 1
			e.events.clear()
		var best := INF
		for l in e.bike(0).laps_done:
			best = minf(best, float(l))
		print("LAP \"%s\": %.1f  (%s)" % [Tracks.TRACKS[ti].id, best, e.bike(0).laps_done.map(func(x): return snappedf(x, 0.1))])

func _alone(ti: int, sc: int = 1, opts: Dictionary = {}):
	var e = Eng.new()
	e.setup(ti, 1, sc, true, 1, 7, opts)
	e.t = -0.01
	e.step(DT)
	e.events.clear()
	return e

func _feat(e, kind: String) -> Dictionary:
	for f in e.track.feats:
		if f.kind == kind:
			return f
	return {}

## Rides one jump with a fixed lean; returns [events, longest air, speed after].
func _jump(ti: int, kind: String, lean: float, speed: float, trick: int = -1, lean_air: float = 0.0, assist: bool = true) -> Array:
	var e = _alone(ti, 1, {"assist": assist})
	var b = e.bike(0)
	var f := _feat(e, kind)
	e._put(b, float(f.i) - 14.0, 0.0)
	b.vel = b.fwd() * speed
	b.f = speed
	var seen: Array = []
	var hit := false
	var pressed := false
	for i in 60 * 6:
		b.in_gas = true
		b.in_steer = 0.0
		var td: Vector2 = e.track.dir[(b.idx + 6) % int(e.track.n)]
		var c: Vector3 = e.track.pos[(b.idx + 8) % int(e.track.n)]
		if not b.air:
			b.in_steer = clampf(wrapf((Vector2(c.x, c.z) - b.pos).angle() - b.a, -PI, PI) * 3.0, -1, 1)
		b.in_lean = lean if not b.air else lean_air
		b.in_trick = false
		var past: float = fposmod(b.s - float(f.i) + 100.0, float(e.track.n)) - 100.0
		if b.air and trick >= 0 and b.air_t > 0.08 and past > 5.0 and past < 60.0 and not pressed:
			pressed = true
			b.in_trick = true
			b.in_lean = -1.0 if trick == Eng.BACKFLIP else 0.0
		e.step(DT)
		for ev in e.events:
			seen.append(ev)
			if (ev[0] == "land" and fposmod(b.s - float(f.i) + 100.0, float(e.track.n)) > 111.0) or ev[0] == "crash":
				hit = true
		e.events.clear()
		if hit:
			break
	return [seen.map(func(x): return x[0]), b.best_air, b.f, b.boost]

func _trick_on_mega(q: Array) -> Array:
	var e = _alone(14)
	var b = e.bike(0)
	var f := _feat(e, "mega")
	e._put(b, float(f.i) - 14.0, 0.0)
	b.vel = b.fwd() * 27.0
	var seen: Array = []
	var pushed := 0
	for i in 60 * 5:
		b.in_gas = true
		b.in_steer = 0.0
		b.in_lean = 0.0
		b.in_trick = false
		if b.air and b.air_t > 0.08:
			if b.trick < 0 and pushed == 0 or (pushed == 1 and q[0] in [Eng.DOUBLE, Eng.SPIN] and b.trick_t > 0.15):
				b.in_trick = true
				b.in_lean = q[1]
				b.in_steer = q[2]
				pushed += 1
		e.step(DT)
		for ev in e.events:
			if ev[0] in ["trick", "crash"]:
				seen.append(ev[0])
				if ev[0] == "trick":
					_check(q[0] in ev[2][0], "asked for %s, got %s" % [q[0], str(ev[2][0])])
				return seen
		e.events.clear()
	return seen

## Rides the first long slope of a course; returns [why it crashed (or nothing), seconds, speed after 2.5 s].
func _slope(what: String, lean: float, brake: bool) -> Array:
	var e = _alone(17)
	var b = e.bike(0)
	var i0 := 0
	while e.track[what][i0] <= 0.3:
		i0 += 1
	e._put(b, i0, 0.0)
	b.vel = b.fwd() * (22.0 if what == "run" else 18.0)
	var secs := 0.0
	var at := 0.0
	while secs < (6.0 if what == "run" else 2.6):
		b.in_gas = true
		b.in_lean = lean if what == "climb" else 0.0
		b.in_brake = brake and b.f > b.top * 0.66
		var c: Vector3 = e.track.pos[(b.idx + 8) % int(e.track.n)]
		b.in_steer = clampf(wrapf((Vector2(c.x, c.z) - b.pos).angle() - b.a, -PI, PI) * 3.0, -1, 1)
		e.step(DT)
		secs += DT
		at = b.f
		for ev in e.events:
			if ev[0] == "crash":
				return [[ev[2]], secs, at]
		e.events.clear()
	return [[], secs, at]

func _rules() -> void:
	var e
	var b
	# ---- a jump: longer at speed, higher leaning back than forward
	var slow := _jump(0, "table", 0.0, 12.0)
	var fast := _jump(0, "table", 0.0, 26.0)
	var back := _jump(0, "table", -0.5, 26.0)
	var fore := _jump(0, "table", 1.0, 26.0)
	print("  table: air %.2f s at 12 m/s, %.2f at 26, back %.2f, forward %.2f" % [slow[1], fast[1], back[1], fore[1]])
	_check(fast[1] > 1.2 and fast[1] > slow[1] + 0.2, "a fast jump flies no longer than a slow one")
	_check(back[1] > fast[1] and fore[1] < fast[1], "leaning at the lip changes nothing")
	_check("land" in fast[0] and not "crash" in fast[0], "a plain jump with balance help crashed: %s" % str(fast[0]))
	# ---- tricks
	var flip := _jump(14, "mega", 0.0, 27.0, Eng.BACKFLIP)
	print("  mega: air %.2f s, backflip gave %s, nitro %.2f" % [flip[1], str(flip[0]), flip[3]])
	_check("trick" in flip[0], "a backflip over the biggest jump does not come round")
	var late := _jump(0, "roll", 0.0, 13.0, Eng.BACKFLIP)
	_check("crash" in late[0], "a backflip over a small jump at low speed was landed")
	# ---- nose first without help
	var nose := _jump(14, "mega", 0.0, 27.0, -1, 1.0, false)
	_check("crash" in nose[0], "landing on the nose is not a crash: %s" % str(nose[0]))
	# ---- the bigger tricks fit into the biggest jump: a double, a roll, a full spin
	for q in [[Eng.DOUBLE, -1.0, 0.0], [Eng.ROLL, -1.0, 1.0], [Eng.TAILWHIP, 1.0, 1.0], [Eng.SPIN, 0.0, 1.0]]:
		var got2 := _trick_on_mega(q)
		_check("trick" in got2 and not "crash" in got2, "%s over the biggest jump: %s" % [Eng.TRICKS[q[0]][0], str(got2)])
	# ---- a long way down: flat out you are thrown, on the brake you are not
	var wild := _slope("run", 1.0, false)
	var calm := _slope("run", 1.0, true)
	print("  down: flat out %s after %.1f s, braking %s" % [str(wild[0]), wild[1], str(calm[0])])
	_check("wobble" in wild[0] and wild[1] > 1.2, "flat out down a long slope: %s" % str(wild))
	_check(calm[0].is_empty(), "braking down a long slope: %s" % str(calm))
	# ---- a climb: forward is quicker than sitting back, far back with the gas open goes over
	var fore2 := _slope("climb", 1.0, false)
	var sit := _slope("climb", 0.0, false)
	var over2 := _slope("climb", -1.0, false)
	print("  up: %.1f m/s leaning forward, %.1f sitting, %s leaning back" % [fore2[2], sit[2], str(over2[0])])
	_check(fore2[2] > sit[2] + 1.0 and "back" in over2[0], "climbing: %s %s %s" % [str(fore2), str(sit), str(over2)])
	# ---- a river carries you off, and steering holds against it
	e = _alone(16)
	b = e.bike(0)
	var riv := _feat(e, "river")
	e._put(b, float(riv.i) + 2.0, 0.0)
	b.vel = b.fwd() * 14.0
	while posmod(b.idx - int(riv.i), int(e.track.n)) < 46:
		b.in_gas = true
		e.step(DT)
	print("  river: carried %.1f m aside (its current %.1f)" % [b.d, riv.flow])
	_check(b.d * float(riv.flow) > 0.0 and absf(b.d) > 1.5, "a river does not push: %.2f" % b.d)
	# ---- the gorge: too slow and you are in it, then behind it
	for sp in [15.0, 20.0, 27.0]:
		var g2 := _jump(16, "gorge", 0.0, sp)
		_check(not "crash" in g2[0], "the gorge at %.0f m/s: %s" % [sp, str(g2[0])])
	e = _alone(16)
	b = e.bike(0)
	var gor := _feat(e, "gorge")
	e._put(b, float(gor.i) + 8.0, 0.0)
	b.vel = b.fwd() * 7.0
	for i in 60 * 4:
		b.in_gas = false
		e.step(DT)
	_check(b.crashes == 1 and posmod(b.idx - int(gor.i), int(e.track.n)) > int(gor.n) - 2, "rolling into the gorge: %d crashes, back at %d" % [b.crashes, posmod(b.idx - int(gor.i), int(e.track.n))])
	# ---- the surfaces: top speed on each
	e = _alone(0)
	b = e.bike(0)
	var got := {}
	for kind in [Tracks.DIRT, Tracks.MUD, Tracks.SAND, Tracks.ICE]:
		for i in int(e.track.n):
			e.track.kind[i] = kind
			e.track.from[i] = -20.0
			e.track.to[i] = 20.0
			e.track.lift[i] = 0.0
			e.track.base[i] = 5.0
			e.track.berm[i] = 0.0
			e.track.wet[i] = 0
		e._put(b, 5.0, 0.0)
		b.vel = Vector2.ZERO
		for i in 60 * 6:
			b.in_gas = true
			var c: Vector3 = e.track.pos[(b.idx + 9) % int(e.track.n)]
			b.in_steer = clampf(wrapf((Vector2(c.x, c.z) - b.pos).angle() - b.a, -PI, PI) * 3.0, -1, 1)
			e.step(DT)
			e.events.clear()
		got[kind] = b.f
	print("  speed on dirt %.1f mud %.1f sand %.1f ice %.1f" % [got[Tracks.DIRT], got[Tracks.MUD], got[Tracks.SAND], got[Tracks.ICE]])
	_check(got[Tracks.MUD] < got[Tracks.SAND] and got[Tracks.SAND] < got[Tracks.DIRT], "mud, sand and dirt are not slower in that order")
	# ---- the start
	var gone := {}
	for row in [[3.4, "spin_start"], [0.75, "rocket"], [0.3, ""]]:
		e = Eng.new()
		e.setup(0, 1, 1, true, 1, 1)
		b = e.bike(0)
		var seen: Array = []
		while e.t < 2.0:
			b.in_gas = e.t > -float(row[0])
			e.step(DT)
			for ev in e.events:
				seen.append(ev[0])
			e.events.clear()
		gone[row[1]] = b.prog
		_check(row[1] == "" or row[1] in seen, "start: gas %.2f s before the gate gave %s" % [row[0], str(seen)])
	_check(gone["rocket"] > gone[""] + 1.5 and gone["spin_start"] < gone[""] - 1.5, "start: %s" % str(gone))
	# ---- lava is lava, and you come back behind it
	e = _alone(12)
	b = e.bike(0)
	var f := _feat(e, "lava")
	e._put(b, float(f.i) + 13.0, 0.0)
	b.air = false
	e.step(DT)
	_check(b.crash_t > 0.0, "standing in lava is no crash")
	for i in 150:
		e.step(DT)
	_check(b.crash_t <= 0.0 and posmod(b.idx - int(f.i), int(e.track.n)) > int(f.n), "put back in front of the lava")
	# ---- slow riders still clear it
	for sp in [15.0, 20.0, 26.0]:
		var over := _jump(12, "lava", 0.0, sp)
		_check(not "crash" in over[0], "the lava gap cannot be cleared at %.0f m/s" % sp)
	# ---- knockout: one goes every lap, one is left
	e = Eng.new()
	e.people_n = 0
	e.setup(14, 0, 1, false, 6, 3, {"rule": "ko"})
	var outs := 0
	for i in 60 * 400:
		e.step(DT)
		for ev in e.events:
			outs += 1 if ev[0] == "knocked" else 0
		e.events.clear()
		if e.done:
			break
	_check(e.done and outs == 4, "knockout: %d went out, over: %s" % [outs, e.done])
	var places: Array = e.bikes.map(func(x): return x.place)
	places.sort()
	_check(places == [1, 2, 3, 4, 5, 6], "knockout places %s" % str(places))
	# ---- kept and taken up again
	e = Eng.new()
	e.setup(1, 1, 1, false, 6, 9)
	e.bike(0).human = false
	for i in 60 * 40:
		e.step(DT)
	var snap = JSON.parse_string(JSON.stringify(e.snapshot()))
	var e2 = Eng.new()
	e2.setup(1, 1, 1, false, 6, 9)
	_check(e2.restore(snap), "a kept race does not come back")
	e2.bike(0).human = false
	for i in 6:
		_check(absf(e2.bike(i).prog - e.bike(i).prog) < 1.5, "bike %d comes back %.1f m away" % [i, e2.bike(i).prog - e.bike(i).prog])
	for i in 60 * 300:
		e2.step(DT)
		if e2.done:
			break
	_check(e2.done, "a race taken up again never ends")
	# ---- online: two phones see the same race
	var a = Eng.new()
	var c = Eng.new()
	for x in [a, c]:
		x.people_n = 2
		x.setup(0, 2, 1, false, 6, 5)
	a.net_setup([0, 2, 3, 4, 5])
	c.net_setup([1])
	var worst := 0.0
	for i in 60 * 300:
		a.bike(0).human = false
		c.bike(1).human = false
		a.step(DT)
		c.step(DT)
		a.events.clear()
		c.events.clear()
		if i % 12 == 0:
			c.net_apply(JSON.parse_string(JSON.stringify(a.net_pack())))
			a.net_apply(JSON.parse_string(JSON.stringify(c.net_pack())))
		if a.t > 6.0 and not a.done and a.bike(0).crash_t <= 0.0 and c.bike(0).crash_t <= 0.0:
			worst = maxf(worst, a.bike(0).pos.distance_to(c.bike(0).pos))
		if a.done and c.done:
			break
	_check(a.done and c.done, "online: the race did not end on both phones")
	c.net_hear(JSON.parse_string(JSON.stringify(a.net_word(1))))
	_check(a.results() == c.results(), "online: results differ %s %s" % [str(a.results()), str(c.results())])
	print("  online: a bike is at most %.1f m away on the other phone" % worst)
	_check(worst < 16.0, "online: %.1f m apart" % worst)
	rules_done = true

## From A to B: the finish, stopping behind it, practice runs one after the other, Knockout, a kept race.
func _one_way() -> void:
	const TI := 17
	var e = Eng.new()
	e.people_n = 0
	e.setup(TI, 0, 1, false, 6, 3)
	_check(absf(e.to_go(e.bike(0)) - (e.track.fin + 8.0)) < 24.0, "on the grid %.0f m to go of %d" % [e.to_go(e.bike(0)), e.track.fin])
	while not e.done and e.t < 400.0:
		e.step(DT)
		e.events.clear()
	_check(e.done, "one way: the race never ends")
	for i in 60 * 6:
		e.step(DT)
	for b in e.bikes:
		_check(b.idx >= int(e.track.fin) - 2 and b.idx < int(e.track.end), "one way: bike %d ends up at %d (finish %d, end %d)" % [b.id, b.idx, e.track.fin, e.track.end])
	e = _alone(TI, 1, {"rule": "free"})
	e.bike(0).human = false
	var said: Array = []
	for i in 60 * 420:
		e.step(DT)
		for ev in e.events:
			if ev[0] in ["lap", "again"]:
				said.append(ev[0])
		e.events.clear()
		if said.size() >= 3:
			break
	_check(said == ["lap", "again", "lap"] and absf(float(e.bike(0).laps_done[0]) - float(e.bike(0).laps_done[1])) < 12.0, "practice runs: %s %s" % [str(said), str(e.bike(0).laps_done)])
	e = Eng.new()
	e.people_n = 0
	e.setup(TI, 0, 1, false, 6, 3, {"rule": "ko"})
	var outs := 0
	while not e.done and e.t < 400.0:
		e.step(DT)
		for ev in e.events:
			outs += 1 if ev[0] == "knocked" else 0
		e.events.clear()
	_check(e.done and outs == 4, "one way knockout: %d went out, over: %s" % [outs, e.done])
	var places: Array = e.bikes.map(func(x): return x.place)
	places.sort()
	_check(places == [1, 2, 3, 4, 5, 6], "one way knockout places %s" % str(places))
	e = Eng.new()
	e.setup(TI, 1, 1, false, 6, 9)
	e.bike(0).human = false
	for i in 60 * 50:
		e.step(DT)
	var snap = JSON.parse_string(JSON.stringify(e.snapshot()))
	var e2 = Eng.new()
	e2.setup(TI, 1, 1, false, 6, 9)
	_check(e2.restore(snap) and absf(e2.bike(0).prog - e.bike(0).prog) < 1.5, "one way: a kept race does not come back")
	snap.geo = 1
	_check(not e2.restore(snap), "a race kept on the old courses came back")
	rules_done = true
