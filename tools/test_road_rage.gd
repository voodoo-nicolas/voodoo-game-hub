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
	# in parts, side by side: -- --tracks=0-6 / --tracks=7-13 / --rest (no argument = everything)
	var first := 0
	var last := Tracks.count() - 1
	var rest := true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tracks="):
			first = int(a.get_slice("=", 1).get_slice("-", 0))
			last = mini(last, int(a.get_slice("=", 1).get_slice("-", 1)))
			rest = false
		elif a == "--rules":     # shortcuts, Knockout, Coin Rush, the campaign's data
			last = -1
			rest = false
			_cuts()
			_modes()
		elif a.begins_with("--cuts="):     # the shortcuts of some tracks only
			last = -1
			rest = false
			_cuts(int(a.get_slice("=", 1).get_slice("-", 0)), int(a.get_slice("=", 1).get_slice("-", 1)))
		elif a.begins_with("--exits="):     # out of a shortcut and straight across the road into the far side
			last = -1
			rest = false
			_exits(int(a.get_slice("=", 1).get_slice("-", 0)), int(a.get_slice("=", 1).get_slice("-", 1)))
		elif a == "--modes":
			last = -1
			rest = false
			_modes()
		elif a == "--rest":
			last = -1
	for ti in range(first, last + 1):
		_geometry(ti)
		for sc in (0 if geo_only else 3):
			_race(ti, sc)
	if geo_only:
		quit(0)
		return
	if rest and not "--rest" in OS.get_cmdline_user_args():
		_cuts()
		_modes()
		_exits()
	if rest:
		_techniques()
		_items()
		_garage()
		_online()
		_fading()
		_sounds()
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
	var low := INF
	for p in t.pos:
		low = minf(low, p.y)
	_check(low >= 0.0, "%s: the road dips %.2f m under the ground" % [t.id, -low])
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
	_walls(t)
	print("%-9s %4d samples, %4.0f m, tightest bend %.0f m at %.2f, nearest other stretch %.0f m" % [t.id, n, t.length, 1.0 / maxc, float(at) / n, closest])

## Tunnels and lifted stretches: a hill needs room, no checkpoint or shortcut in the way, and a wall that holds a kart
## which steers straight into it, on the tracks you can fall off too.
func _walls(t: Dictionary) -> void:
	for kind in ["tunnels", "lifts"]:
		for q in t[kind]:
			_check(int(q.b) - int(q.a) >= 40 and int(q.a) > 25 and int(q.b) < int(t.n) - 20, "%s: a %s at %d-%d" % [t.id, kind, q.a, q.b])
			for c in t.checks:
				_check(int(c) < int(q.a) - 4 or int(c) > int(q.b) + 4 or kind == "lifts", "%s: checkpoint at %d in a %s" % [t.id, c, kind])
			for c in t.cuts:
				for m in [c.i0, c.i1]:
					_check(int(m) < int(q.a) - 10 or int(m) > int(q.b) + 10, "%s: a shortcut's mouth at %d in a %s" % [t.id, m, kind])
			var near := INF       # everything else keeps clear of the hill over a tunnel
			if kind == "tunnels":
				for i in range(int(q.a), int(q.b) + 1, 4):
					var p: Vector3 = t.pos[i]
					for j in range(0, int(t.n), 3):
						if j < int(q.a) - 25 or j > int(q.b) + 25:
							near = minf(near, Vector2(p.x - t.pos[j].x, p.z - t.pos[j].z).length() - float(t.half) * 2.0)
				_check(near > 12.0, "%s: another stretch %.0f m from a tunnel" % [t.id, near])
			for side in [-1.0, 1.0]:
				var e = Engine_.new()
				e.setup(int(t.index), 1, 1, true, 1, 1)
				e.t = 0.0
				var k = e.kart(0)
				var i: int = (int(q.a) + int(q.b)) / 2
				k.pos = Vector2(t.pos[i].x, t.pos[i].z)
				k.idx = i
				k.prog = float(i)
				k.a = (t.dir[i] as Vector2).angle() + side * 0.5
				k.in_gas = true
				var out := 0.0
				for step in 90:
					e.step(DT)
					out = maxf(out, absf(k.d) - float(t.lims[k.idx]))
				_check(k.fall_t <= 0.0 and out < 0.05, "%s: got %.1f m through a wall at %d" % [t.id, out, i])

func _race(ti: int, sc: int) -> void:
	var e = Engine_.new()
	e.setup(ti, 0, sc, false, 6, 100 + ti * 10 + sc)
	var counts := {}
	var steps := 0
	var ms := Time.get_ticks_msec()
	while not e.done and steps < 60 * 660:      # (The Long Way on Easy: 9 minutes)
		e.step(DT)
		steps += 1
		for ev in e.events:
			counts[ev[0]] = int(counts.get(ev[0], 0)) + 1
		e.events.clear()
	_check(e.done, "%s class %d: the race never ended (%d of 6 finished)" % [e.track.id, sc, e.finish_count])
	var first: float = e.kart(e.results()[0]).finish_time
	var last: float = e.kart(e.results()[-1]).finish_time
	# (the computer's drivers find no bend worth a drift on the two ovals or round Skyline Dash's wide corners)
	_check(sc == 0 or str(e.track.id) in ["speedway", "rome", "newyork"] or int(counts.get("turbo", 0)) > 0, "%s class %d: nobody fired a drift mini-turbo" % [e.track.id, sc])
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
	# the start: how long before GO the throttle goes down -> what happens, and the speed 2 s later
	var e
	var seen: Array
	var speed := {}
	for row in [[0.0, "even"], [0.4, "even"], [0.72, "rocket"], [1.2, "burnout"], [3.5, "burnout"]]:
		e = Engine_.new()
		e.setup(0, 1, 1, true, 1, 1)
		_run(e, -Engine_.COUNT_FROM - float(row[0]))
		e.kart(0).in_gas = true
		seen = _run(e, float(row[0]) + 0.05)
		var what := "rocket" if "rocket" in seen else ("burnout" if "burnout" in seen else "even")
		_check(what == row[1], "start: throttle down %.2f s before GO gave %s (rev %.2f), not %s" % [row[0], what, e.kart(0).rev, row[1]])
		_check(("redline" in seen) == (row[1] == "burnout"), "start: the red was %s" % ("never told" if row[1] == "burnout" else "told by mistake"))
		_run(e, 2.0)
		speed[row[1]] = e.kart(0).prog
	_check(float(speed.rocket) > float(speed.even) + 2.0 and float(speed.burnout) < float(speed.even) - 2.0, "start: rocket %.0f, even %.0f, burnt %.0f samples after 2 s" % [speed.rocket, speed.even, speed.burnout])
	# into the red and back to the yellow before GO: still burnt
	e = Engine_.new()
	e.setup(0, 1, 1, true, 1, 1)
	e.kart(0).in_gas = true
	_run(e, 1.2)
	e.kart(0).in_gas = false
	seen = _run(e, 0.3)
	_check(e.kart(0).cooked and e.kart(0).rev < Engine_.REV_RED, "start: the red is not remembered")
	# checkpoints: each in order, every lap, and the second kart through hears how far behind it is
	e = Engine_.new()
	e.setup(0, 0, 1, false, 2, 5)
	var order := {0: [], 1: []}
	for i in 60 * 200:
		e.step(DT)
		for ev in e.events:
			if ev[0] == "check":
				order[ev[1]].append(ev[2])
		e.events.clear()
		if e.done:
			break
	var per: int = e.track.checks.size()
	for id in 2:
		_check(order[id].size() == per * e.laps, "checkpoints: kart %d passed %d of %d" % [id, order[id].size(), per * e.laps])
		for i in order[id].size():
			_check(int(order[id][i][0]) == i % per, "checkpoints: out of order")
	for i in mini(order[0].size(), order[1].size()):
		_check(minf(order[0][i][1], order[1][i][1]) == 0.0 and maxf(order[0][i][1], order[1][i][1]) >= 0.0, "checkpoints: nobody was first at %d" % i)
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
	# (no shortcuts for the computer here: progress along the road is what is measured)
	e.setup(0, 0, 1, false, 6, 5, {"cuts": 0.0})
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
	# a Seeker may miss now and then (its target picks up a shield, or is hit by something else first: 45 of 48
	# measured), so six races with fixed dice; at least four must be hits
	var hits := 0
	for sd in 6:
		var r = Engine_.new()
		r.setup(0, 0, 1, false, 6, 700 + sd, {"cuts": 0})
		_run(r, 14.0)
		var second = r.kart(r.results()[1])
		var first = r.kart(r.results()[0])
		second.safe_t = 0.0
		second.item = Engine_.SEEKER
		second.item_n = 1
		first.safe_t = 0.0
		first.shield_t = 0.0
		r._use_item(second)
		if "flip" in _run(r, 6.0):
			hits += 1
	print("  Seeker: %d of 6 hit" % hits)
	_check(hits >= 4, "Seeker: only %d of 6 reached the kart ahead" % hits)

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
	var where := ""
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
						var gap: float = phones[j].kart(i).pos.distance_to(phones[i].kart(i).pos)
						if gap > worst:
							worst = gap
							var rk = phones[i].kart(i)
							where = "kart %d at %.1f s: on cut %d, f %.0f, boost %.1f rage %.1f safe %.1f" % [i, phones[i].t, rk.br, rk.f, rk.boost_t, rk.rage_t, rk.safe_t]
	print("online: 3 phones, %d s, worst gap %.1f m between a kart and its copy, %d things thrown (%s)" % [int(phones[0].t), worst, made, where])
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

# ---------- round 3: vehicles, paints, cups ----------

func _garage() -> void:
	var Cars = load("res://scripts/games/road_rage/road_rage_cars.gd")
	var World = load("res://scripts/games/road_rage/road_rage_world.gd")
	var Themes = load("res://scripts/games/road_rage/road_rage_themes.gd")
	var w = World.new()   # never enters the tree: only its shape helpers are used
	var ids := {}
	for c in Cars.CARS:
		ids[str(c.id)] = true
		for skull in [false, true]:
			var st: SurfaceTool = w.new_st()
			var gl: SurfaceTool = w.new_st()
			var spec: Dictionary = Cars.build(w, st, gl, str(c.id), Cars.PAINTS[0], skull)
			var mesh: ArrayMesh = st.commit()
			_check(mesh.get_surface_count() == 1 and mesh.get_aabb().size.length() > 1.5, "vehicle %s: no body" % c.id)
			var box: AABB = mesh.get_aabb()
			_check(box.size.x < 3.0 and box.size.z < 4.6 and box.position.y > -0.05, "vehicle %s is %.1f x %.1f m (a kart is 1.7 x 3.4), lowest point %.2f" % [c.id, box.size.x, box.size.z, box.position.y])
			_check(spec.wheels.size() == 4 or bool(spec.hover), "vehicle %s: %d wheels and it does not hover" % [c.id, spec.wheels.size()])
			_check(not spec.flames.is_empty(), "vehicle %s: no flame for a boost" % c.id)
	w.free()
	_check(ids.size() == Cars.CARS.size() and Cars.CARS.size() >= 12, "vehicles: ids repeat, or fewer than 12")
	_check(str(Cars.CARS[0].id) == "kart" and int(Cars.CARS[0].price) == 0, "vehicles: the first must be the free kart")
	for i in range(1, Cars.CARS.size()):
		if Cars.CARS[i].has("price"):
			_check(int(Cars.CARS[i].price) > int(Cars.CARS[i - 1].price), "vehicles: prices must rise (%s)" % Cars.CARS[i].id)
	# earned items: none for sale, each asks something that exists
	var Unlocks = load("res://scripts/games/road_rage/road_rage_unlocks.gd")
	var cup_ids: Array = Tracks.CUPS.map(func(c): return str(c.id))
	for kind in Unlocks.KINDS:
		var had := {}
		var earned := 0
		for it in Unlocks.list(kind):
			_check(not had.has(it.id), "%s %s is there twice" % [kind, it.id])
			had[it.id] = true
			_check(it.has("need") != it.has("price"), "%s %s must have a price or a need, not both" % [kind, it.id])
			if it.has("need"):
				earned += 1
				_check((it.need.has("cup") and str(it.need.cup) in cup_ids) or it.need.has("rush") or Unlocks.FEATS.has(it.need.get("feat", "")), "%s %s: nobody can earn it (%s)" % [kind, it.id, it.need])
				_check(not Unlocks.met(it.need, {}), "%s %s is earned by doing nothing" % [kind, it.id])
		_check(earned >= 4, "%s: only %d to earn" % [kind, earned])
	var cuts_there := 0
	for ti in Tracks.count():
		cuts_there += Tracks.build(ti).cuts.size()
	_check(cuts_there >= 12, "a trail asks for 12 shortcuts, there are %d" % cuts_there)
	var rw = World.new()
	for r in Unlocks.RACERS:
		var st: SurfaceTool = rw.new_st()
		var gl: SurfaceTool = rw.new_st()
		Cars.build(rw, st, gl, "kart", Cars.PAINTS[0], false, str(r.id))
		_check(st.commit().get_aabb().size.y > 1.4, "racer %s: no figure" % r.id)
	rw.free()
	for i in Cars.PAINTS.size():
		for j in i:
			var a: Color = Cars.PAINTS[i]
			var b: Color = Cars.PAINTS[j]
			_check(Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length() > 0.2, "paints %d and %d look alike" % [j, i])
	# every track is raced in some cup or is one of the tours, and has colours for the sky and for the menu
	var seen := {}
	for cup in Tracks.CUPS:
		for ti in cup.tracks:
			_check(int(ti) < Tracks.count(), "cups: track %d does not exist" % int(ti))
			seen[int(ti)] = true
	for ti in Tracks.TOURS:
		seen[int(ti)] = true
	_check(seen.size() == Tracks.count(), "cups: %d of %d tracks are in a cup" % [seen.size(), Tracks.count()])
	for cup in Tracks.CUPS:
		for metal in ["gold", "silver", "bronze"]:
			_pic("cup_%s_%s" % [cup.id, metal])
	for kind in ["car", "racer"]:
		for it in load("res://scripts/games/road_rage/road_rage_unlocks.gd").list(kind):
			_pic("%s_%s" % [kind, it.id])
	var names := {}
	for t in Tracks.TRACKS:
		_check(World.THEMES.has(str(t.theme)) or Themes.PALETTES.has(str(t.theme)), "track %s: no colours for theme %s" % [t.id, t.theme])
		_pic("track_" + str(t.id))
		_check(not names.has(str(t.name)), "two tracks are called %s" % t.name)
		names[str(t.name)] = true
	_check(Themes.SECTORS.size() == 8, "the Viral Lap has %d stretches (8 gantries)" % Themes.SECTORS.size())
	for sc in Themes.SECTORS:
		for key in ["sky", "hz", "ground", "shoulder", "sun", "sun_e", "fog", "fog_d", "title", "key"]:
			_check(sc.has(key), "Viral Lap stretch %s lacks %s" % [sc.get("key", "?"), key])

## The menus show photos (tools/bake_road_rage.gd makes them): every track, vehicle, racer and trophy has its own.
func _pic(id: String) -> void:
	_check(ResourceLoader.exists("res://games/road_rage/pics/%s.webp" % id), "no menu picture " + id)

## What wears off sinks towards nothing before it ends, and is full until then.
func _fading() -> void:
	var fx = load("res://scripts/games/road_rage/road_rage_fx.gd")
	_check(fx.fading(8.0, 3.0) == 1.0 and fx.fading(3.0, 3.0) == 1.0, "a fresh bubble is not at full strength")
	_check(fx.fading(0.0, 3.0) == 0.0, "a bubble that is over still shows")
	var peak := 1.0
	for step in 6:      # the strongest moment of each half second is weaker than the one before
		var here := 0.0
		for i in 60:
			here = maxf(here, fx.fading(3.0 - step * 0.5 - (i + 1) / 120.0, 3.0))
		_check(here < peak + 0.001 and here > 0.0, "the bubble does not sink steadily (part %d: %.2f after %.2f)" % [step, here, peak])
		peak = here
	_check(peak < 0.35, "the bubble is still strong in its last half second (%.2f)" % peak)

## Every loop is there and loops; the revs rise through the gears and fall when the throttle closes.
func _sounds() -> void:
	var au = load("res://scripts/games/road_rage/road_rage_audio.gd")
	for n in ["engine_idle", "engine_low", "engine_mid", "engine_high", "engine_off", "tyre_squeal", "gravel", "wind"]:
		var st = au._load(n, true)
		_check(st != null and st.loop and st.get_length() > 1.0, "no loop %s" % n)
	for n in ["nitro", "backfire_1", "backfire_2", "backfire_3", "bubble_on", "bubble_out", "bubble_pop"]:
		_check(au._load(n, false) != null, "no sound %s" % n)
	var e := Engine_.new()
	e.setup(0, 1, 1, true, 1, 5)
	var k = e.kart(0)
	var revs = au.Revs.new()
	e.t = -2.0
	k.in_gas = true
	for i in 50:
		e._rev_up(k, DT)
		revs.step(k, e, DT, false)
	_check(revs.rpm > 0.7, "the throttle does not rev the engine on the grid (%.2f)" % revs.rpm)
	k.in_gas = false
	for i in 100:
		e._rev_up(k, DT)
		revs.step(k, e, DT, false)
	_check(revs.rpm < 0.1, "the engine does not fall back to idle (%.2f)" % revs.rpm)
	e.t = 1.0
	k.in_gas = true
	var shifts := 0
	for i in 400:
		k.f = k.top * minf(i / 300.0, 1.0)
		revs.step(k, e, DT, false)
		shifts += int(revs.shifted)
	_check(shifts == au.GEARS.size() - 2 and revs.gear == au.GEARS.size() - 2, "%d gear changes up to top speed" % shifts)
	_check(revs.rpm > 0.8 and revs.load_ > 0.9, "not at full song at top speed (%.2f)" % revs.rpm)

## Every hidden shortcut: a driver who means to take it gets in, comes out at the far end ahead of one who stays on
## the road, never loses or gains a lap; the same on the mirror image.
func _cuts(from: int = 0, to: int = 999) -> void:
	for ti in range(from, mini(to + 1, Tracks.count())):
		for mirror in [false, true]:
			var probe := Tracks.build(ti, mirror)
			for ci in probe.cuts.size():
				var times: Array = []
				for take in [1.0, 0.0]:
					var e = Engine_.new()
					e.setup(ti, 0, 1, true, 1, 7, {"mirror": mirror, "cuts": take})
					e.t = 0.0
					var k = e.kart(0)
					k.item = -1
					var c: Dictionary = e.track.cuts[ci]
					var i := int(c.i0) - 24
					var p: Vector3 = e.track.pos[i]
					k.pos = Vector2(p.x, p.z)
					k.idx = i
					k.prog = float(i)
					k.a = (e.track.dir[i] as Vector2).angle()
					k.vel = (e.track.dir[i] as Vector2) * 26.0
					var seen := {}
					var t0: float = e.t
					var goal := float(int(c.i1) + 12)
					var jump := 0.0
					for step in 60 * 40:
						var was: float = k.prog
						e.step(DT)
						jump = maxf(jump, absf(k.prog - was))
						for ev in e.events:
							seen[ev[0]] = int(seen.get(ev[0], 0)) + 1
						e.events.clear()
						if k.prog >= goal:
							break
					times.append(e.t - t0)
					var name := "%s%s cut %d" % [probe.id, " (mirror)" if mirror else "", ci]
					_check(k.prog >= goal, "%s: never got past it (take %s, prog %.0f of %.0f, on cut %d at %d)" % [name, take, k.prog, goal, k.br, k.bi])
					_check(posmod(int(k.prog), int(e.track.n)) == k.idx, "%s: prog and idx disagree" % name)
					if take > 0.5:
						_check(seen.has("cut_in") and seen.has("cut_out"), "%s: did not go in and out (%s)" % [name, seen])
						_check(int(seen.get("fall", 0)) == 0 and int(seen.get("wall", 0)) < 12, "%s: hard to drive (%s)" % [name, seen])
						_check(jump < 45.0, "%s: progress jumped by %.0f samples" % [name, jump])
					else:
						_check(not seen.has("cut_in"), "%s: a driver who stays on the road got pulled in" % name)
				_check(times[0] < times[1] - 0.4, "%s cut %d saves nothing (%.1f s against %.1f s)" % [probe.id, ci, times[0], times[1]])
				if not mirror:
					print("  cut %-9s %d: %.1f s instead of %.1f s" % [probe.id, ci, times[0], times[1]])

## Beside the road, where the edge of a shortcut has left it but its middle has not: there is ground, so it must hold.
func _corners(ti: int, mirror: bool) -> void:
	var e = Engine_.new()
	e.setup(ti, 0, 1, true, 1, 7, {"mirror": mirror})
	e.t = 0.0
	var k = e.kart(0)
	var tr: Dictionary = e.track
	var spots := 0
	for ci in tr.cuts.size():
		var c: Dictionary = tr.cuts[ci]
		for j in int(c.n):
			if int(c.m[j]) < 0 or absf(c.md[j]) > float(tr.half) + 3.0:
				continue
			for d in [-3.0, -2.0, -1.0, 0.0, 1.0, 2.0, 3.0]:
				var p := Tracks.at_cut(c, j, d)
				var m: int = c.m[j]
				var near := INF
				for i in range(int(c.m[j]) - 5, int(c.m[j]) + 6):
					var q: Vector3 = tr.pos[posmod(i, int(tr.n))]
					if Vector2(q.x - p.x, q.z - p.z).length() < near:
						near = Vector2(q.x - p.x, q.z - p.z).length()
						m = posmod(i, int(tr.n))
				if near < float(tr.half) + 0.3 or m < int(c.i0) + 1 or m > int(c.i1) - 1:
					continue
				spots += 1
				k.br = -1
				k.fall_t = 0.0
				k.pos = Vector2(p.x, p.z)
				k.vel = Vector2.ZERO
				k.idx = m
				k.prog = float(m)
				k.a = (c.dir[j] as Vector2).angle()
				k.in_gas = false
				for step in 4:
					e.step(DT)
				_check(k.fall_t <= 0.0 and k.pos.distance_to(Vector2(p.x, p.z)) < 0.6, "%s%s cut %d sample %d of %d, %.0f across: the ground beside the road does not hold" % [tr.id, " (mirror)" if mirror else "", ci, j, c.n, d])
				e.events.clear()
	print("  corners %s%s: %d spots tried" % [tr.id, " (mirror)" if mirror else "", spots])

## Out of every shortcut and straight on across the road into the barrier on its far side (owner 2026-12-27: "you can
## kinda get stuck there, clipping into the far side"). Only the gas is held; then with the wheel turned the right way,
## and turned the wrong way. The kart has to be under way again soon, and its nose must not stand in the barrier.
func _exits(from: int = 0, to: int = 999) -> void:
	for ti in range(from, mini(to + 1, Tracks.count())):
		for mirror in [false, true]:
			var probe := Tracks.build(ti, mirror)
			if probe.edge != "grass":
				_corners(ti, mirror)
			if probe.edge == "fall":       # nothing to stand against there: you fall off and come back
				continue
			for ci in probe.cuts.size():
				var worst := 0.0
				var deep := 0.0
				var met := 0
				var slowest := ""
				for angle in [0.0, 0.5, 1.0]:       # 0 = as the shortcut runs, 1 = square across the road
					for hands in ["off", "right way", "wrong way"]:
						var e = Engine_.new()
						e.setup(ti, 1, 1, true, 1, 7, {"mirror": mirror})
						e.t = 0.0
						var k = e.kart(0)
						var c: Dictionary = e.track.cuts[ci]
						var i1 := int(c.i1)
						var side := signf(c.md[int(c.b)])       # the side of the road it comes in from
						var p := Tracks.at(e.track, i1, side * float(e.track.half) * 0.9)
						var square: float = (-(e.track.right[i1] as Vector2) * side).angle()
						k.pos = Vector2(p.x, p.z)
						k.idx = i1
						k.prog = float(i1)
						k.a = lerp_angle((c.dir[int(c.b)] as Vector2).angle(), square, angle)
						k.vel = Vector2.from_angle(k.a) * 24.0
						k.in_gas = true
						var hit := -1.0
						var free := -1.0
						for step in 60 * 8:
							e.step(DT)
							e.events.clear()
							# against the far side (the "wall" event comes only at speed)
							var there: float = float(e.track.lims[k.idx]) - 1.5 * absf(Vector2.from_angle(k.a).dot(e.track.right[k.idx])) - 1.0
							if hit < 0.0 and k.br < 0 and k.d * -side > there:
								hit = e.t
							var road: Vector2 = e.road_dir(k)
							var off := wrapf(road.angle() - k.a, -PI, PI)
							if hit >= 0.0 and hands != "off":
								k.in_steer = clampf(off * 3.0, -1.0, 1.0) * (1.0 if hands == "right way" or e.t > hit + 1.0 else -1.0)
							if k.br < 0:
								deep = maxf(deep, absf(k.d) + 1.5 * absf(Vector2.from_angle(k.a).dot(e.track.right[k.idx])) - float(e.track.lims[k.idx]))
							if hit >= 0.0 and e.t > hit + 0.3 and k.vel.dot(road) > 10.0:
								free = e.t
								break
							if hit < 0.0 and e.t > 4.0:
								break       # it never met the far side
						if hit >= 0.0:
							var took := (free - hit) if free >= 0.0 else 99.0
							if took > worst:
								slowest = "%s, angle %.1f" % [hands, angle]
							worst = maxf(worst, took)
							met += 1
				var name := "%s%s cut %d" % [probe.id, " (mirror)" if mirror else "", ci]
				_check(worst < 2.6, "%s: stuck in the far side for %.1f s" % [name, worst])
				_check(deep < 0.35, "%s: the nose %.1f m deep in the barrier" % [name, deep])
				if not mirror:
					print("  exit %-9s %d: met the far side %d of 9 times, under way again after %.1f s at worst (%s), nose %.1f m in" % [probe.id, ci, met, worst, slowest, deep])

func _modes() -> void:
	# Knockout: one kart out at each of the five checkpoints, the one left wins, places 1-6 each once
	for ti in [0, 4, 9]:
		var e = Engine_.new()
		e.setup(ti, 0, 1, false, 6, 40 + ti, {"rule": "ko"})
		var outs: Array = []
		for i in 60 * 300:
			e.step(DT)
			for ev in e.events:
				if ev[0] == "knocked":
					outs.append([ev[1], e.ko_at(outs.size()), e.t])
			e.events.clear()
			if e.done:
				break
		_check(e.done and outs.size() == 5, "knockout on track %d: %d karts out, done %s" % [ti, outs.size(), e.done])
		var res: Array = e.results()
		for i in outs.size():
			_check(res[5 - i] == outs[i][0], "knockout: kart %d went out as number %d but is placed %d" % [outs[i][0], i + 1, res.find(outs[i][0]) + 1])
	# a person knocked out ends the race for them at once
	var e = Engine_.new()
	e.setup(0, 1, 1, false, 6, 3, {"rule": "ko"})
	for i in 60 * 120:
		e.step(DT)
		e.events.clear()
		if e.done:
			break
	_check(e.done and e.kart(0).out and e.results()[-1] == 0, "a person who stands still in a Knockout is out first")
	# Coin Rush: one lap against the clock, coins on the road, the count adds up
	for ti in [0, 4, 13, 19]:
		e = Engine_.new()
		e.setup(ti, 0, 1, true, 1, 9, {"rule": "coins"})
		_check(e.coins.size() > 60, "coin rush on track %d has only %d coins" % [ti, e.coins.size()])
		var got := 0
		var limit: float = e.time_left
		for i in 60 * 100:
			e.step(DT)
			for ev in e.events:
				if ev[0] == "coin":
					got += int(ev[2][1])
			e.events.clear()
			if e.done:
				break
		_check(e.done and e.kart(0).finished and e.t <= limit + 0.1, "coin rush on track %d: not over after a lap or %.0f s (%.1f)" % [ti, limit, e.t])
		if not e.track.long:
			_check(e.lap_of(e.kart(0)) == 1, "coin rush on track %d: a driver who does not dawdle gets round in %.0f s (at %.2f of the lap)" % [ti, limit, e.kart(0).prog / e.track.n])
		_check(got == e.coins_got and got > 5, "coin rush count (%d / %d)" % [got, e.coins_got])
		print("  coin rush track %d: a driver who does not aim for them gets %d of %d" % [ti, got, e.coins.size()])
	# the campaign: every race exists, each cup is faster and tougher than the one before
	for i in Tracks.CUPS.size():
		var c: Dictionary = Tracks.CUPS[i]
		for r in c.tracks.size():
			_check(int(Tracks.race_of(i, r).track) < Tracks.count(), "%s race %d: no such track" % [c.id, r])
		# one region a cup, three races, two to four laps; nowhere to fall off before the eighth cup; then all regions
		# (since 2026-12-28 a second season follows the Grand Prix: two more cups of three, and the Legends Cup of five long races)
		if str(c.id) not in ["crown", "legend"]:
			_check(c.tracks.size() == 3, "%s has %d races" % [c.id, c.tracks.size()])
			for ti in c.tracks:
				_check(i >= 7 or str(Tracks.TRACKS[ti].edge) != "fall", "%s: you can fall off %s" % [c.id, Tracks.TRACKS[ti].id])
		elif str(c.id) == "legend":
			_check(i == Tracks.CUPS.size() - 1 and c.tracks.size() == 5, "the Legends Cup is the last one, of five races")
			for ti in c.tracks:
				_check(bool(Tracks.TRACKS[ti].get("long", false)), "Legends Cup: %s is not a long track" % Tracks.TRACKS[ti].id)
		else:
			for j in i:
				_check(c.tracks.any(func(ti): return ti in Tracks.CUPS[j].tracks), "the Grand Prix has no race of the %s" % Tracks.CUPS[j].id)
		for r in c.tracks.size():
			_check(int(Tracks.race_of(i, r).laps) in [2, 3, 4], "%s race %d has %d laps" % [c.id, r, Tracks.race_of(i, r).laps])
		_check(not bool(Tracks.TRACKS[int(c.bonus)].get("long", false)), "%s: the bonus lap is a long one" % c.id)
		if i > 0:
			_check(float(c.top) > float(Tracks.CUPS[i - 1].top) and float(c.skill) > float(Tracks.CUPS[i - 1].skill), "%s is not harder than the cup before" % c.id)
