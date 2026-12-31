extends SceneTree

## Wave Kings' rules, headless:
##   godot --headless --path . --script res://tools/test_wave_kings.gd -- [--geo] [--tracks=0-7] [--class=1] [--rest] [--river] [--laps, after --tracks] [--types]
## Every course: bends wide enough, stretches apart, ramps, rocks and cans in their places; then six computer drivers
## finish a race at each speed class. --rest: ramps, waves, tricks, blow-over, start, wake, snapshot, online, knockout.
## --river: one-way courses. --laps: best lap of the computer's best driver, for Tracks.GOLD. --types: the three hulls compared.
## The parts do not depend on each other: run them side by side.

const Eng = preload("res://scripts/games/wave_kings/wave_kings_engine.gd")
const Tracks = preload("res://scripts/games/wave_kings/wave_kings_tracks.gd")
const DT := 1.0 / 60.0
var fails := 0
var whole := true

func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("  FAIL: ", what)

func _initialize() -> void:
	var first := 0
	var last := Tracks.count() - 1
	var classes := [0, 1, 2]
	var parts: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tracks="):
			first = int(a.get_slice("=", 1).get_slice("-", 0))
			last = mini(last, int(a.get_slice("=", 1).get_slice("-", 1)))
		elif a.begins_with("--class="):
			classes = [int(a.get_slice("=", 1))]
		else:
			parts.append(a.trim_prefix("--"))
	if parts.is_empty() or "geo" in parts:
		for ti in range(first, last + 1):
			_geometry(ti)
	if parts.is_empty() or "race" in parts:
		for ti in range(first, last + 1):
			for sc in classes:
				_race(ti, sc)
	if "laps" in parts:
		_lap_times(first, last)
	if "types" in parts:
		_types(first, last)
	if parts.is_empty() or "rest" in parts:
		whole = false
		_rules()
		_check(whole, "the rules test stopped half way (a script error above)")
	if parts.is_empty() or "net" in parts:
		whole = false
		_online()
		_check(whole, "the online test stopped half way (a script error above)")
	if parts.is_empty() or "river" in parts:
		whole = false
		_river()
		_check(whole, "the river test stopped half way (a script error above)")
	print("WAVE KINGS TEST %s: " % str(parts), "OK" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails > 0 else 0)

func _geometry(ti: int) -> void:
	for mir in [false, true]:
		var t := Tracks.build(ti, mir)
		var n: int = t.n
		var maxc := 0.0
		var pinch := INF
		for i in n:
			if t.way and (i > n - 8 or absi(i - int(t.end)) < 8):      # the seam
				continue
			maxc = maxf(maxc, absf(t.curv[i]))
			pinch = minf(pinch, 1.0 / maxf(absf(t.curv[i]), 0.001) - float(t.lim[i]))
		_check(pinch > 4.0, "%s: the inside shore of a bend is only %.1f m from its middle" % [t.id, pinch])
		var close := INF
		var where := [0, 0]
		for i in range(0, n, 4):
			for j in range(i + 4, n, 4):
				if mini(j - i, n - j + i) < 75:
					continue
				var dd := Vector2(t.pos[i].x - t.pos[j].x, t.pos[i].z - t.pos[j].z).length_squared()
				if dd < close:
					close = dd
					where = [i, j]
		close = sqrt(close)
		_check(close > float(t.limit) * 2.0 + 9.0, "%s: two stretches %.1f m apart (at %s)" % [t.id, close, str(where.map(func(q): return snappedf(float(q) / n, 0.01)))])
		var src: Dictionary = Tracks.TRACKS[ti]
		_check(t.ramps.size() == src.ramps.size() and t.rocks.size() == src.rocks.size(), "%s: %d of %d ramps, %d of %d rocks" % [t.id, t.ramps.size(), src.ramps.size(), t.rocks.size(), src.rocks.size()])
		var turns := 0.0
		for r in t.ramps:
			turns = maxf(turns, absf((t.dir[r.i] as Vector2).angle_to(t.dir[posmod(int(r.i) + 45, n)])))
			_check(absf(float(r.d)) + float(r.w) < float(t.hw[r.i]) + 0.1, "%s: a ramp stands on the shore" % t.id)
			for q in t.rocks + t.whirls:
				var behind := posmod(int(q.i) - int(r.i), n)
				_check(behind > 48 or absf(float(q.d) - float(r.d)) > float(q.r) + float(r.w), "%s: a rock %d m behind a ramp" % [t.id, behind])
		_check(turns < 0.62, "%s: a ramp throws you %.0f degrees off the course" % [t.id, rad_to_deg(turns)])
		for r in t.rocks:                      # room to pass on one side at least
			var room := maxf(float(t.hw[r.i]) - float(r.d) - float(r.r), float(t.hw[r.i]) + float(r.d) - float(r.r))
			_check(room > 5.0, "%s: a rock leaves only %.1f m" % [t.id, room])
		if t.way:
			_check(int(t.fin) < int(t.end) - 90 and int(t.end) < n - 60, "%s: room to stop behind the finish" % t.id)
		if not mir:
			print("%-12s %4.0f m, tightest %.0f m, inside %.0f, apart %.0f m, ramps turn %.0f deg, checks %s, drop %.0f m" % [t.id, t.length, 1.0 / maxc, pinch, close, rad_to_deg(turns), str(t.checks), t.level[0] - t.level[int(t.end) - 1]])

func _race(ti: int, sc: int) -> void:
	var e = Eng.new()
	e.people_n = 0
	e.setup(ti, 0, sc, false, 6, 100 + ti * 10 + sc)
	var c := {}
	var steps := 0
	var ms := Time.get_ticks_msec()
	var air := 0.0
	var why := {}
	while not e.done and steps < 48 * 400:
		e.step(1.0 / 48.0)
		steps += 1
		for ev in e.events:
			c[ev[0]] = int(c.get(ev[0], 0)) + 1
			if ev[0] == "crash":
				why[ev[2]] = int(why.get(ev[2], 0)) + 1
		e.events.clear()
	for b in e.boats:
		air = maxf(air, b.best_air)
	_check(e.done, "%s class %d: never ended (%d of 6 in)" % [e.track.id, sc, e.finish_count])
	var win: float = e.boat(e.results()[0]).finish_time
	var tail: float = e.boat(e.results()[-1]).finish_time
	_check(tail - win < 45.0, "%s class %d: the last one came %.0f s after the winner" % [e.track.id, sc, tail - win])
	_check(int(c.get("crash", 0)) <= (12 if e.track.way else 5 * e.laps), "%s class %d: %d crashes" % [e.track.id, sc, int(c.get("crash", 0))])
	print("  %-11s class %d: %.1f s .. %.1f s (lap %.1f)  crashes %s edges %d bumps %d tricks %d lands %d cans %d longest air %.2f s, won by %s (%.3f ms a step)" % [e.track.id, sc, win, tail, win / e.laps, str(why), int(c.get("edge", 0)), int(c.get("bump", 0)),
		int(c.get("trick", 0)), int(c.get("land", 0)), int(c.get("can", 0)), air, e.boat(e.results()[0]).type, float(Time.get_ticks_msec() - ms) / steps])

func _best(ti: int, type: String, runs: int = 3) -> float:
	var e = Eng.new()
	e.setup(ti, 1, 1, true, 1, 7, {"rule": "free", "skill": 1.0, "types": [type]})
	e.boat(0).human = false
	var steps := 0
	while e.boat(0).laps_done.size() < runs and steps < 48 * 330:
		e.step(1.0 / 48.0)
		steps += 1
		e.events.clear()
	var best := INF
	for l in e.boat(0).laps_done:
		best = minf(best, float(l))
	return best

## The best lap of three by the computer's best driver, alone, as Practice runs it: Tracks.GOLD comes from here.
func _lap_times(first: int, last: int) -> void:
	for ti in range(first, last + 1):
		print("LAP \"%s\": %.1f," % [Tracks.TRACKS[ti].id, _best(ti, "speed") * 1.02])

func _types(first: int, last: int) -> void:
	for ti in range(first, last + 1):
		print("%-12s speed %.1f  hydro %.1f  jet %.1f" % [Tracks.TRACKS[ti].id, _best(ti, "speed", 2), _best(ti, "hydro", 2), _best(ti, "jet", 2)])

func _slipstream(course: int) -> void:
	var after := {}
	for d in [0.0, 9.0]:
		var e = Eng.new()
		e.setup(course, 2, 1, true, 2, 3, {"types": ["speed", "speed"], "rule": "free"})
		e.t = 0.0
		for i in 2:
			var b = e.boat(i)
			e._put(b, (100.0 if course == 12 else 300.0) + 14.0 * i, d if i == 0 else 0.0)      # a stretch without a ramp
			b.vel = b.fwd() * 30.0
			b.f = 30.0
			b.lap = 0
			b.prog = b.s
		for i in 60 * 2:
			for k in 2:
				e.boat(k).in_gas = true
				_hold(e, e.boat(k), d if k == 0 else 0.0)
			e.step(DT)
		after[d] = e.boat(0).f
	print("  behind another boat %.2f m/s, beside its wake %.2f" % [after[0.0], after[9.0]])
	_check(after[0.0] > after[9.0] + 0.4, "no slipstream on course %d" % course)

func _alone(ti: int, sc: int = 1, opts: Dictionary = {}):
	var e = Eng.new()
	if not opts.has("types"):
		opts["types"] = ["speed"]
	e.setup(ti, 1, sc, true, 1, 7, opts)
	e.t = -0.01
	e.step(DT)
	e.events.clear()
	return e

func _hold(e, b, d: float = 0.0) -> void:      # keep to the line d metres right of the middle
	var i: int = (b.idx + 14) % int(e.track.n)
	var c: Vector3 = e.track.pos[i]
	var goal: Vector2 = Vector2(c.x, c.z) + (e.track.right[i] as Vector2) * d
	b.in_steer = clampf(wrapf((goal - b.pos).angle() - b.a, -PI, PI) * 3.0, -1, 1)

## Over ramp `k` of a course; returns [events, longest air, speed after, boat].
func _jump(ti: int, k: int, lean: float, speed: float, stick: Vector2 = Vector2.INF, again: bool = false, lean_air: float = 0.0, assist: bool = true) -> Array:
	var e = _alone(ti, 2, {"assist": assist})
	var b = e.boat(0)
	var r: Dictionary = e.track.ramps[k]
	e._put(b, float(r.i) - 24.0, float(r.d))
	b.vel = b.fwd() * speed
	b.f = speed
	var seen: Array = []
	var pushed := 0
	for i in 60 * 6:
		b.in_gas = b.f < speed
		b.in_steer = 0.0
		if not b.air:
			_hold(e, b, float(r.d))
		b.in_lean = lean if not b.air else lean_air
		b.in_trick = false
		var past: int = posmod(b.idx - int(r.i), int(e.track.n))
		if b.air and stick != Vector2.INF and b.air_t > 0.08 and past < 90 and (pushed == 0 or (again and pushed == 1 and b.trick_t > 0.15)):
			pushed += 1
			b.in_trick = true
			b.in_steer = stick.x
			b.in_lean = stick.y
		e.step(DT)
		for ev in e.events:
			seen.append(ev[0])
			if ev[0] == "trick":
				seen.append(ev[2][0])
		e.events.clear()
		if "crash" in seen or (past > 30 and past < 200 and not b.air):
			break
	return [seen, b.best_air, b.f, b]

func _rules() -> void:
	var e
	var b
	# ---- a ramp: longer at speed, higher with the nose up than down
	var slow := _jump(0, 0, 0.0, 14.0)
	var fast := _jump(0, 0, 0.0, 31.0)
	var back := _jump(0, 0, -0.8, 31.0)
	var fore := _jump(0, 0, 1.0, 31.0)
	print("  ramp: air %.2f s at 14 m/s, %.2f at 31, nose up %.2f, nose down %.2f" % [slow[1], fast[1], back[1], fore[1]])
	_check(fast[1] > 1.1 and fast[1] > slow[1] + 0.2, "a fast jump flies no longer than a slow one")
	_check(back[1] > fast[1] and fore[1] < fast[1], "trim at the lip changes nothing")
	_check("land" in fast[0] and not "crash" in fast[0], "a plain jump with balance help crashed: %s" % str(fast[0]))
	# ---- every trick fits over the biggest ramp
	for q in [[Eng.ROLL, Vector2(1, 0), false], [Eng.BACKFLIP, Vector2(0, -1), false], [Eng.FRONTFLIP, Vector2(0, 1), false], [Eng.SPIN, Vector2(0, 0), false], [Eng.DOUBLE, Vector2(1, 0), true], [Eng.CORK, Vector2(0, 0), true]]:
		var got := _jump(13, 1, -0.6, 34.0, q[1], q[2])
		_check(got[0].any(func(x): return x is Array and q[0] in x) and not "crash" in got[0], "%s over the biggest ramp: %s, %.2f s" % [Eng.TRICKS[q[0]][0], str(got[0]), got[1]])
	var late := _jump(0, 0, 0.0, 13.0, Vector2(0, -1))
	_check("crash" in late[0], "a backflip over a small ramp at low speed was landed: %s" % str(late[0]))
	var nose := _jump(13, 1, 0.0, 33.0, Vector2.INF, false, 1.0, false)
	_check("crash" in nose[0], "landing on the nose is not a crash: %s" % str(nose[0]))
	# ---- the sea: flat out over a storm the hull leaves the water, over a lake it does not
	for row in [[0, false], [13, true]]:
		e = _alone(int(row[0]), 1)
		b = e.boat(0)
		e._put(b, e.track.n * 0.26 if row[0] == 13 else e.track.n * 0.14, 0.0)
		b.vel = b.fwd() * 31.0
		var flew := 0.0
		var deep := 0.0
		for i in 60 * 5:
			b.in_gas = true
			_hold(e, b, 0.0)
			e.step(DT)
			flew += DT if b.air else 0.0
			deep = maxf(deep, b.sea_y - b.y)
		print("  %s: %.2f s of 5 in the air, pressed in %.2f m at most, %.1f m/s, %d crashes" % [e.track.id, flew, deep, b.f, b.crashes])
		_check((flew > 0.4) == row[1], "%s: %.2f s in the air" % [e.track.id, flew])
		_check(deep < 0.8, "the hull goes %.2f m under" % deep)
	# ---- trim: nose up is faster on flat water, and in the end blows over; nose down is slower and safe
	var sp := {}
	for lean in [-1.0, 0.0, 1.0]:
		e = _alone(0, 1, {"types": ["hydro"]})
		b = e.boat(0)
		var top := 0.0
		var blown := false
		for i in 60 * 14:
			b.in_gas = true
			b.in_lean = lean
			_hold(e, b, 6.0 if absf(e.track.curv[b.idx]) < 0.01 else 0.0)
			e.step(DT)
			top = maxf(top, b.f)
			for ev in e.events:
				blown = blown or (ev[0] == "crash" and ev[2] == "blow")
			e.events.clear()
		sp[lean] = [top, blown]
	print("  hydroplane: nose up %s, level %s, nose down %s" % [str(sp[-1.0]), str(sp[0.0]), str(sp[1.0])])
	_check(sp[-1.0][0] > sp[0.0][0] + 0.4 and sp[0.0][0] > sp[1.0][0] + 0.3, "trim does not change the speed")
	_check(sp[-1.0][1] and not sp[0.0][1] and not sp[1.0][1], "blow-over: only the nose held up may do it")
	# ---- the power turn comes round quicker, and fills the tank
	var turned := {}
	for hold in [false, true]:
		e = _alone(12, 1)
		b = e.boat(0)
		e._put(b, 40.0, 0.0)
		b.vel = b.fwd() * 28.0
		b.f = 28.0
		b.boost = 0.0
		var a0: float = b.a
		for i in 45:
			b.in_gas = true
			b.in_steer = 1.0
			b.in_trick = hold
			e.step(DT)
		turned[hold] = [rad_to_deg(b.a - a0), b.f, b.boost]
	print("  turn in 0.75 s: %.0f deg at %.1f m/s, power turn %.0f deg at %.1f, nitro %.2f" % [turned[false][0], turned[false][1], turned[true][0], turned[true][1], turned[true][2]])
	_check(turned[true][0] > turned[false][0] * 1.2 and turned[true][2] > 0.03, "a power turn is no use")
	# ---- in another boat's wake: quicker straight behind it
	for course in [12, 0]:          # in the swell and on calm water
		_slipstream(course)
	# ---- the start
	var gone := {}
	for row in [[3.4, "spin_start"], [0.75, "rocket"], [0.3, ""]]:
		e = Eng.new()
		e.setup(0, 1, 1, true, 1, 1, {"types": ["speed"]})
		b = e.boat(0)
		var seen: Array = []
		while e.t < 2.0:
			b.in_gas = e.t > -float(row[0])
			e.step(DT)
			for ev in e.events:
				seen.append(ev[0])
			e.events.clear()
		gone[row[1]] = b.prog
		_check(row[1] == "" or row[1] in seen, "start: gas %.2f s before the lights gave %s" % [row[0], str(seen)])
	_check(gone["rocket"] > gone[""] + 1.5 and gone["spin_start"] < gone[""] - 1.5, "start: %s" % str(gone))
	# ---- a rock head on is a wreck, and you come back beside it
	e = _alone(1)
	b = e.boat(0)
	var r: Dictionary = e.track.rocks[0]
	e._put(b, float(r.i) - 40.0, float(r.d))
	b.vel = b.fwd() * 28.0
	for i in 60 * 5:
		b.in_gas = true
		_hold(e, b, float(r.d) if b.crashes == 0 else float(b.d))
		e.step(DT)
	_check(b.crashes == 1 and posmod(b.idx - int(r.i), int(e.track.n)) in range(5, 200), "a rock: %d crashes, then %d m past it" % [b.crashes, posmod(b.idx - int(r.i), int(e.track.n))])
	# ---- a can: taken once, fills the tank, floats up again
	e = _alone(0)
	b = e.boat(0)
	var can: Dictionary = e.track.nitro[0]
	for go in 2:
		e._put(b, float(can.i) - 8.0, float(can.d))
		b.vel = b.fwd() * 20.0
		b.boost = 0.0
		for i in 50:
			e.step(DT)
		_check((b.boost > 0.3) == (go == 0), "can, time %d: tank %.2f" % [go + 1, b.boost])
	e.t += Eng.CAN_BACK
	_check(e.t - e.cans[0] > Eng.CAN_BACK, "the can stays away")
	# ---- knockout: one goes every lap, one is left
	e = Eng.new()
	e.people_n = 0
	e.setup(14, 0, 1, false, 6, 3, {"rule": "ko"})
	var outs := 0
	for i in 60 * 420:
		e.step(DT)
		for ev in e.events:
			outs += 1 if ev[0] == "knocked" else 0
		e.events.clear()
		if e.done:
			break
	_check(e.done and outs == 4, "knockout: %d went out, over: %s" % [outs, e.done])
	var places: Array = e.boats.map(func(x): return x.place)
	places.sort()
	_check(places == [1, 2, 3, 4, 5, 6], "knockout places %s" % str(places))
	whole = true

func _online() -> void:
	# ---- kept and taken up again
	var e = Eng.new()
	e.setup(1, 1, 1, false, 6, 9)
	e.boat(0).human = false
	for i in 60 * 40:
		e.step(DT)
	var snap = JSON.parse_string(JSON.stringify(e.snapshot()))
	var e2 = Eng.new()
	e2.setup(1, 1, 1, false, 6, 9)
	_check(e2.restore(snap), "a kept race does not come back")
	e2.boat(0).human = false
	for i in 6:
		_check(absf(e2.boat(i).prog - e.boat(i).prog) < 1.5, "boat %d comes back %.1f m away" % [i, e2.boat(i).prog - e.boat(i).prog])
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
		a.boat(0).human = false
		c.boat(1).human = false
		a.step(DT)
		c.step(DT)
		a.events.clear()
		c.events.clear()
		if i % 12 == 0:
			c.net_apply(JSON.parse_string(JSON.stringify(a.net_pack())))
			a.net_apply(JSON.parse_string(JSON.stringify(c.net_pack())))
		if a.t > 6.0 and not a.done and a.boat(0).crash_t <= 0.0 and c.boat(0).crash_t <= 0.0:
			worst = maxf(worst, a.boat(0).pos.distance_to(c.boat(0).pos))
		if a.done and c.done:
			break
	_check(a.done and c.done, "online: the race did not end on both phones")
	c.net_hear(JSON.parse_string(JSON.stringify(a.net_word(1))))
	_check(a.results() == c.results(), "online: results differ %s %s" % [str(a.results()), str(c.results())])
	print("  online: a boat is at most %.1f m away on the other phone" % worst)
	_check(worst < 18.0, "online: %.1f m apart" % worst)
	whole = true

## From A to B: the finish, stopping behind it, practice runs one after the other, Knockout, a kept race, a waterfall.
func _river() -> void:
	const TI := 6
	var e = Eng.new()
	e.people_n = 0
	e.setup(TI, 0, 1, false, 6, 3)
	_check(absf(e.to_go(e.boat(0)) - (e.track.fin + 9.0)) < 24.0, "on the grid %.0f m to go of %d" % [e.to_go(e.boat(0)), e.track.fin])
	while not e.done and e.t < 400.0:
		e.step(DT)
		e.events.clear()
	_check(e.done, "river: the race never ends")
	for i in 60 * 6:
		e.step(DT)
	for b in e.boats:
		_check(b.idx >= int(e.track.fin) - 2 and b.idx < int(e.track.end), "river: boat %d ends up at %d (finish %d, end %d)" % [b.id, b.idx, e.track.fin, e.track.end])
	e = _alone(TI, 1, {"rule": "free"})
	e.boat(0).human = false
	var said: Array = []
	for i in 60 * 420:
		e.step(DT)
		for ev in e.events:
			if ev[0] in ["lap", "again"]:
				said.append(ev[0])
		e.events.clear()
		if said.size() >= 3:
			break
	_check(said == ["lap", "again", "lap"] and absf(float(e.boat(0).laps_done[0]) - float(e.boat(0).laps_done[1])) < 12.0, "practice runs: %s %s" % [str(said), str(e.boat(0).laps_done)])
	e = Eng.new()
	e.people_n = 0
	e.setup(TI, 0, 1, false, 6, 3, {"rule": "ko"})
	var outs := 0
	while not e.done and e.t < 400.0:
		e.step(DT)
		for ev in e.events:
			outs += 1 if ev[0] == "knocked" else 0
		e.events.clear()
	_check(e.done and outs == 4, "river knockout: %d went out, over: %s" % [outs, e.done])
	# over a waterfall, at any speed
	for sp in [12.0, 22.0, 32.0]:
		e = _alone(TI)
		var b = e.boat(0)
		var f: Dictionary = e.track.falls[1]
		e._put(b, float(f.i) - 20.0, 0.0)
		b.vel = b.fwd() * sp
		var bad: Array = []
		for i in 60 * 4:
			b.in_gas = b.f < sp
			_hold(e, b, 0.0)
			e.step(DT)
			for ev in e.events:
				if ev[0] == "crash":
					bad.append(ev[2])
			e.events.clear()
		print("  waterfall of %.1f m at %.0f m/s: %.2f s in the air" % [f.h, sp, b.best_air])
		_check(bad.is_empty() and b.best_air > 0.3, "waterfall at %.0f m/s: %s, %.2f s in the air" % [sp, str(bad), b.best_air])
	whole = true
