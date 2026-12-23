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
	_online()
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

# ---------- online: three phones, each its own engine, messages as JSON with a delay ----------

## One "phone": an engine that drives `owned` karts; the computer drives the person's kart too.
func _phone(track: int, people: int, me: int, host: bool):
	var e = Engine_.new()
	e.setup(track, people, 1)
	var owned: Array = [me]
	if host:
		for i in range(people, 6):
			owned.append(i)
	e.net_setup(owned)
	return e

func _deliver(phones: Array, from: int, ev: String, p) -> void:
	var copy = JSON.parse_string(JSON.stringify(p))   # numbers arrive as floats, like over the wire
	for j in phones.size():
		if j == from:
			continue
		match ev:
			"k":
				phones[j].net_apply(copy)
			"use":
				phones[j].net_use(copy)
				if int(copy.id) >= 0:
					var found := false
					for o in phones[j].objs:
						if int(o.id) == int(copy.id) and int(o.owner) == int(copy.k):
							found = true
					if found:
						_mirror_ok += 1
					else:
						_mirror_bad += 1
			"hit":
				phones[j].net_hit(copy)
			"gone":
				phones[j].net_gone(int(copy.o))

var _mirror_ok := 0
var _mirror_bad := 0

func _online() -> void:
	var people := 3
	var phones: Array = []
	for i in people:
		phones.append(_phone(1, people, i, i == 0))
	var queue: Array = []      # [due tick, from, event, payload]: every message is 9 ticks (0.15 s) late
	var tick := 0
	var worst := 0.0
	var seen := {}
	var made := 0
	while tick < 60 * 240 and not (phones[0].done and phones[1].done and phones[2].done):
		tick += 1
		for i in people:
			var e = phones[i]
			# the computer drives each person's kart (think runs for karts that are not `human`)
			e.kart(i).human = false
			e.step(1.0 / 60.0)
			e.kart(i).human = true
			for ev in e.events:
				seen["%d:%s" % [i, ev[0]]] = true
			e.events.clear()
			for m in e.net_out:
				queue.append([tick + 9, i, str(m[0]), m[1]])
				if str(m[0]) == "use" and int(m[1].id) >= 0:
					made += 1
			e.net_out.clear()
			if tick % 12 == i:
				queue.append([tick + 9, i, "k", e.net_pack()])
		while not queue.is_empty() and int(queue[0][0]) <= tick:
			var m: Array = queue.pop_front()
			_deliver(phones, int(m[1]), str(m[2]), m[3])
		# how far is a kart, as another phone shows it, from where its own phone has it?
		if phones[0].t > 2.0 and tick % 30 == 0:
			for i in people:
				for j in people:
					if i != j and not phones[i].kart(i).finished and phones[i].kart(i).fall_t <= 0.0 and phones[i].kart(i).spin_t <= 0.0 and phones[i].kart(i).flip_t <= 0.0:
						worst = maxf(worst, phones[j].kart(i).pos.distance_to(phones[i].kart(i).pos))
	print("online: 3 phones, %d s, worst gap %.1f m between a kart and its copy, %d things thrown" % [int(phones[0].t), worst, made])
	for i in people:
		_check(phones[i].done, "online: phone %d never ended its race" % i)
		_check(phones[i].kart(i).finished, "online: phone %d's own kart did not finish" % i)
	_check(worst < 9.0, "online: a kart's copy was %.1f m from the real one (0.15 s late messages at 33 m/s = 5 m)" % worst)
	_check(_mirror_bad == 0 and _mirror_ok >= made, "online: of %d things thrown, %d appeared on the other phones and %d did not" % [made, _mirror_ok, _mirror_bad])
	_check(seen.has("0:spin") or seen.has("0:flip") or seen.has("1:spin") or seen.has("1:flip"), "online: nobody was ever hit")
	_check(made > 3, "online: hardly any items were used (%d)" % made)
	# every phone agrees on who finished and when
	for i in people:
		for j in people:
			var a = phones[i].kart(i)
			var b = phones[j].kart(i)
			_check(b.finished and absf(a.finish_time - b.finish_time) < 0.01, "online: phone %d has another finish time for kart %d" % [j, i])
	# the computer karts live on the host only; guests show them
	_check(phones[1].kart(5).remote and not phones[0].kart(5).remote, "online: the computer karts are not the host's")
	_check(phones[1].kart(5).prog > 100.0, "online: the host's computer karts never moved on a guest (%.0f)" % phones[1].kart(5).prog)
	# a phone that stops sending: its kart is marked gone and the race still ends
	var a2 = _phone(0, 2, 0, true)
	var b2 = _phone(0, 2, 1, false)
	for n in 60 * 200:
		a2.kart(0).human = false
		a2.step(1.0 / 60.0)
		a2.kart(0).human = true
		a2.events.clear()
		a2.net_out.clear()
		if a2.done:
			break
	_check(a2.kart(1).gone, "online: a silent phone's kart was never marked gone")
	_check(a2.done, "online: the race never ended after the other phone went silent")
	b2 = null

