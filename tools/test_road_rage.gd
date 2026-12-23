extends SceneTree

## Road Rage engine test (headless, under a minute):
##   godot --headless --path . --script res://tools/test_road_rage.gd
## Every track: the road never folds over itself or touches another stretch at the same height,
## six computer karts finish a full race at all three speed classes, laps are counted in order.
## Then the driving techniques (rocket start, wheelspin, drift mini-turbo, slipstream), the item
## odds by place, and each item's effect.

const Engine_ = preload("res://scripts/games/road_rage/road_rage_engine.gd")
const Tracks = preload("res://scripts/games/road_rage/road_rage_tracks.gd")
const DT := 1.0 / 60.0

var fails := 0

func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("  FAIL: ", what)

func _initialize() -> void:
	var geo_only := "--geo" in OS.get_cmdline_user_args()
	for ti in Tracks.count():
		_geometry(ti)
		for sc in (0 if geo_only else 3):
			_race(ti, sc)
	if geo_only:
		quit(0)
		return
	_techniques()
	_items()
	print("ROAD RAGE TEST: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails > 0 else 0)

func _geometry(ti: int) -> void:
	var t := Tracks.build(ti)
	var n: int = t.n
	var maxc := 0.0
	var at := 0
	for i in n:
		if absf(t.curv[i]) > maxc:
			maxc = absf(t.curv[i])
			at = i
	var reach: float = float(t.limit) + 1.0
	_check(maxc < 1.0 / float(t.limit), "%s: bend radius %.1f m is tighter than the road's edge %.1f m" % [t.id, 1.0 / maxc, reach])
	var closest := INF
	for i in range(0, n, 2):
		for j in range(i + 2, n, 2):
			var gap := mini(j - i, n - (j - i))
			if gap * float(t.step) < float(t.width) * 3.0:
				continue
			var a: Vector3 = t.pos[i]
			var b: Vector3 = t.pos[j]
			if absf(a.y - b.y) > 5.0:
				continue
			closest = minf(closest, Vector2(a.x - b.x, a.z - b.z).length())
	_check(closest > reach * 2.0, "%s: two stretches come within %.1f m (need %.1f)" % [t.id, closest, reach * 2.0])
	print("%-9s %4d samples, %4.0f m, tightest bend %.0f m at %.2f, nearest other stretch %.0f m" % [t.id, n, t.length, 1.0 / maxc, float(at) / n, closest])

func _race(ti: int, sc: int) -> void:
	var e = Engine_.new()
	e.setup(ti, 0, sc, false, 6, 100 + ti * 10 + sc)
	var counts := {}
	var steps := 0
	var ms := Time.get_ticks_msec()
	while not e.done and steps < 60 * 400:
		e.step(DT)
		steps += 1
		for ev in e.events:
			counts[ev[0]] = int(counts.get(ev[0], 0)) + 1
		e.events.clear()
	_check(e.done, "%s class %d: the race never ended (%d of 6 finished)" % [e.track.id, sc, e.finish_count])
	var first: float = e.kart(e.results()[0]).finish_time
	var last: float = e.kart(e.results()[-1]).finish_time
	_check(sc == 0 or ti == 0 or int(counts.get("turbo", 0)) > 0, "%s class %d: nobody fired a drift mini-turbo" % [e.track.id, sc])
	_check(first > 30.0, "%s class %d: won in %.1f s (laps miscounted?)" % [e.track.id, sc, first])
	print("  (%.3f ms a step)" % (float(Time.get_ticks_msec() - ms) / maxi(steps, 1)))
	print("  class %d: winner %.1f s, last %.1f s  falls %d walls %d turbos %d slips %d items %d hits %d" % [sc, first, last,
		int(counts.get("fall", 0)), int(counts.get("wall", 0)), int(counts.get("turbo", 0)), int(counts.get("slip", 0)),
		int(counts.get("use", 0)), int(counts.get("spin", 0)) + int(counts.get("flip", 0))])

func _run(e, secs: float) -> Array:
	var seen: Array = []
	for i in int(secs / DT):
		e.step(DT)
		for ev in e.events:
			seen.append(ev[0])
		e.events.clear()
	return seen

func _techniques() -> void:
	# rocket start: throttle down 0.5 s before GO
	var e = Engine_.new()
	e.setup(0, 1, 1, true, 1, 1)
	_run(e, -Engine_.COUNT_FROM - 0.5)
	e.kart(0).in_gas = true
	var seen := _run(e, 0.6)
	_check("rocket" in seen, "rocket start: no boost for a throttle pressed 0.5 s before GO")
	# wheelspin: held all through the countdown
	e = Engine_.new()
	e.setup(0, 1, 1, true, 1, 1)
	e.kart(0).in_gas = true
	seen = _run(e, -Engine_.COUNT_FROM + 0.1)
	_check("burnout" in seen, "wheelspin: none for a throttle held through the whole countdown")
	# slipstream: a kart parked 8 m behind a rival at the same speed
	e = Engine_.new()
	e.setup(0, 0, 1, false, 2, 3)
	_run(e, -Engine_.COUNT_FROM + 4.0)
	var a = e.kart(0)
	var b = e.kart(1)
	seen = []
	for i in 200:
		b.pos = a.pos - Vector2(cos(a.a), sin(a.a)) * 8.0
		b.a = a.a
		b.y = a.y
		b.idx = a.idx
		b.vel = a.vel
		b.f = a.f
		b.boost_t = 0.0
		e._drafts(DT)
		for ev in e.events:
			seen.append(ev[0])
		e.events.clear()
	_check("slip" in seen, "slipstream: no pull after 3 s close behind a rival")

func _items() -> void:
	var e = Engine_.new()
	e.setup(0, 0, 1, false, 6, 5)
	var got := [{}, {}]
	for which in 2:
		var k = e.kart(0)
		k.place = 1 if which == 0 else 6
		for i in 3000:
			var it: int = e.roll_item(k)
			got[which][it] = int(got[which].get(it, 0)) + 1
	_check(not got[0].has(Engine_.RAGE) and not got[0].has(Engine_.STORM) and not got[0].has(Engine_.SKYFALL), "odds: the leader drew a comeback item")
	_check(not got[1].has(Engine_.OIL) and not got[1].has(Engine_.DECOY), "odds: last place drew a leader's item")
	_check(int(got[1].get(Engine_.RAGE, 0)) > 600, "odds: last place rarely draws RAGE")
	# each item does its job
	_run(e, -Engine_.COUNT_FROM + 5.0)
	var order: Array = e.results()
	var lead = e.kart(order[0])
	var tail = e.kart(order[5])
	tail.item = Engine_.STORM
	tail.item_n = 1
	e._use_item(tail)
	_check(lead.spin_t > 0.0 and lead.zap_t > 0.0, "Storm: the leader was not struck")
	lead.safe_t = 0.0
	lead.spin_t = 0.0
	lead.shield_t = 5.0
	_check(not e.hit(lead, "flip", tail.id) and lead.shield_t == 0.0, "Bubble Shield: did not take the hit")
	lead.safe_t = 0.0
	tail.item = Engine_.SKYFALL
	tail.item_n = 1
	e._use_item(tail)
	var seen := _run(e, 3.0)
	_check("blast" in seen and "flip" in seen, "Skyfall: did not land on the leader (saw %s)" % str(seen))
	tail.item = Engine_.RAGE
	tail.item_n = 1
	var before: float = tail.prog
	e._use_item(tail)
	_check(not e.hit(tail, "flip", 0), "RAGE: was hit while raging")
	_run(e, 4.0)
	_check(tail.prog - before > 4.0 * 33.0 / 2.0, "RAGE: covered only %.0f samples in 4 s" % (tail.prog - before))
	var second = e.kart(e.results()[1])
	second.safe_t = 0.0
	second.item = Engine_.SEEKER
	second.item_n = 1
	e.kart(e.results()[0]).safe_t = 0.0
	e._use_item(second)
	seen = _run(e, 6.0)
	_check("flip" in seen, "Seeker: never reached the kart ahead")
