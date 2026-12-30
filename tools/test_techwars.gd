extends SceneTree

## TechWars: the rules without a window.  python tools/hunt_run.py res://tools/test_techwars.gd --timeout 100 [part]
## Parts: map | parts | save | money | bot:<from>:<to>[:level] (a simple computer pilot plays those missions).

const E = preload("res://scripts/games/techwars/techwars_engine.gd")
const Data = preload("res://scripts/games/techwars/techwars_data.gd")
const Map = preload("res://scripts/games/techwars/techwars_map.gd")

var bad := 0

func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("FAIL ", what)

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var part := a[0] if a.size() > 0 else "map"
	var t0 := Time.get_ticks_msec()
	if part == "map":
		_map()
	elif part == "parts":
		_parts()
	elif part == "save":
		_save()
	elif part == "money":
		_money()
	elif part.begins_with("survive"):           # survive:zone[:level]
		var q := part.split(":")
		_bot(-1, int(q[2]) if q.size() > 2 else 1, 1, int(q[1]))
	elif part.begins_with("bot"):
		var p := part.split(":")
		for m in range(int(p[1]), int(p[2]) + 1):
			_bot(m, int(p[3]) if p.size() > 3 else 1, int(p[4]) if p.size() > 4 else 1)
	print("DONE %s in %d ms, %d wrong" % [part, Time.get_ticks_msec() - t0, bad])
	quit(1 if bad > 0 else 0)

func _map() -> void:
	for z in 5:
		for s in 5:
			for open in [false, true]:
				var m := Map.new(z, s * 37 + 1, open)
				ok(m.open_at(0, 80), "start is open %d %d" % [z, s])
				m.aim_flow(Vector3(0, 0, 80))
				var way := 0
				var free := 0
				for c in Map.N * Map.N:
					if m._shut[c] == 0:
						free += 1
						way += 1 if m.flow[c] < 9999 else 0
				ok(way > free * 0.95, "map in one piece z%d s%d: %d of %d" % [z, s, way, free])
				for i in 40:
					var p := m.open_spot(Vector3.ZERO, 0, 90, m.rng)
					ok(m.solid_at(p + Vector3(0, 1, 0)) < 0, "open spot is open")
				var q := m.push_out(Vector3(randf_range(-100, 100), 0, randf_range(-100, 100)), 1.5, 4.6)
				ok(m.solid_at(q + Vector3(0, 1.5, 0)) < 0, "pushed out of walls z%d s%d" % [z, s])
				for b in m.boxes:
					var c: Vector3 = (b.a + b.b) * 0.5
					ok(m.solid_at(c) >= 0, "a box is solid")
					var o := c + Vector3(0, 0, 200)
					ok(m.ray(o, Vector3(0, 0, -1), 400.0) < 200.5, "a ray meets it")

func _fresh(mis: int = 0, level: int = 1) -> E:
	var e := E.new()
	e.begin(mis, 0, level, 11, ["autocannon", "missiles"], {})
	e.step(0.01)
	return e

func _parts() -> void:
	for k in Data.ROBOTS:
		if k == "beacon":
			continue
		for part in E.new().Data.BODIES[Data.ROBOTS[k].body]:
			var e := _fresh()
			var r := e._spawn(k, Vector3(0, 0, 60))
			r.pos.y = 0.0
			r.state = "walk"
			var core: float = r.hp
			e._harm(r, part, r.parts[part].max + 1.0 if part != "core" else 10.0, e.spot(r, part))
			if part == "core":
				ok(r.hp == core - 10.0, "core takes it all")
			else:
				ok(e.gone(r, part) or r.state == "dead", "%s loses %s" % [k, part])
				ok(r.state != "dead" or not r.boss, "%s does not die from one %s" % [k, part])
				if part.begins_with("leg"):
					ok(r.slow < 1.0, "a leg slows it")
	# the guns hit what the cross lies on
	for w in Data.WEAPONS:
		var e := E.new()
		e.begin(0, 0, 1, 11, [w.id if w.side == "r" else "autocannon", w.id if w.side == "l" else "missiles"], {})
		e.map.boxes.clear()
		e.map._index()
		var r := e._spawn("brute", Vector3(0, 0, 66))
		r.pos.y = 0.0
		r.state = "walk"
		r.stun = 99.0
		r.yaw = PI
		var hp0: float = r.hp
		for i in 240:
			var to := e.middle(r) - e.eye()
			e.yaw = atan2(-to.x, -to.z)
			e.pitch = asin(to.normalized().y)
			e.trigger = [w.side == "r", w.side == "l"]
			r.stun = 99.0
			e.step(1.0 / 60.0)
			ok(e.heat <= 100.0, "heat stays under 100")
		ok(r.hp < hp0 - 60.0, "%s hurts: %d" % [w.id, hp0 - r.hp])
		print("  %s: %d damage in 4 s, heat %d%s" % [w.id, hp0 - r.hp, e.heat, " MELTED" if e.melted else ""])
	# jump over a shock wave, dash
	var e := _fresh()
	e.waves_out.append({"p": e.pos + Vector3(0, 0, -10), "r": 2.0, "dmg": 20.0, "hit": false, "far": 40.0})
	for i in 60:
		e.jump = i < 40
		e.step(1.0 / 60.0)
	ok(e.damage_in == 0.0, "a jump clears a shock wave")
	e = _fresh()
	e.move = Vector2(1, 0)
	var p0 := e.pos
	ok(e.dash(), "dash works")
	for i in 20:
		e.step(1.0 / 60.0)
	ok(e.pos.distance_to(p0) > 6.0, "dash moves %.1f m" % e.pos.distance_to(p0))

func _save() -> void:
	for m in [0, 1, 2, 7, -1]:
		var e := E.new()
		e.begin(m, 2, 1, 5 + m, ["plasma", "beam"], {"plate": 2})
		for i in 420:
			e.move = Vector2(sin(i * 0.02), 1)
			e.look(0.01, 0.0)
			e.trigger = [true, i % 200 < 60]
			e.step(1.0 / 60.0)
			if e.over:
				break
		if e.over:
			continue
		var d = JSON.parse_string(JSON.stringify(e.to_dict()))
		var f := E.new()
		ok(f.from_dict(d), "loads %d" % m)
		ok(f.pos.distance_to(e.pos) < 0.01 and absf(f.hp - e.hp) < 0.01 and f.wave == e.wave and f.alive() == e.alive() and f.score == e.score, "the same fight %d" % m)
		ok((f.beacon() == null) == (e.beacon() == null) and f.cores_left() == e.cores_left(), "the same goal %d" % m)
		for i in 120:
			f.step(1.0 / 60.0)
	ok(not E.new().from_dict({"v": 1}), "broken save is refused")
	ok(not E.new().from_dict({}), "empty save is refused")

func _money() -> void:
	var P = load("res://scripts/games/techwars/techwars_progress.gd")
	var p = P.new()
	p.mem_only = true
	p.data = P.clean({})
	ok(p.scrap() == 0 and p.has_weapon("autocannon") and p.has_weapon("missiles") and not p.has_weapon("railgun"), "a new pilot")
	ok(p.open_missions() == 1, "one mission open")
	ok(not p.buy("w", "railgun"), "no money, no gun")
	p.data.earned = 5000
	ok(p.buy("w", "railgun") and p.scrap() == 4000 and p.data.arm_r == "railgun", "bought and worn")
	ok(not p.buy("w", "railgun"), "not twice")
	for i in 5:
		ok(p.cost("u", "plate") == Data.STEP_PRICES[i], "step price")
		p.buy("u", "plate")
	ok(p.step_of("plate") == 5 and p.cost("u", "plate") == 0, "five steps")
	p.finished(0, 1, [true, true, false], 500, 100)
	ok(p.open_missions() == 2 and p.stars(0) == 2, "next one opens")
	p.finished(0, 1, [true, false, true], 300, 100)
	ok(p.stars(0) == 3, "stars add up")
	var a: Dictionary = p.data.duplicate(true)
	var b: Dictionary = P.clean({"earned": 9000, "paid": {"w:beam": 900}, "stars": {"0": 1, "1": 7}})
	var m: Dictionary = P.merge(a, b)
	ok(m.earned == 9000 and m.paid.has("w:railgun") and m.paid.has("w:beam") and int(m.stars["1"]) == 7, "two phones merge")
	ok(P.clean({"arm_r": "railgun"}).arm_r == "autocannon", "nobody wears what they do not own")
	var all := 0
	for w in Data.WEAPONS:
		all += w.price
	for x in Data.PAINTS:
		all += x.price
	for s in Data.STEP_PRICES:
		all += s * Data.UPGRADES.size()
	print("  everything costs %d scrap" % all)

## A plain pilot: turns to the nearest robot at a human speed, shoots when on it, strafes, dashes from lances, jumps waves.
## runs: how often each mission is played.
func _bot(mis: int, level: int, runs: int = 2, zone: int = 0) -> void:
	var wins := 0
	var says := []
	for run in maxi(1, runs):                       # 0 = one run that tells every hit
		var e := E.new()
		var at: int = mis / 4 if mis >= 0 else zone
		var tier := mini(5, at + 1)
		var kit := {}
		for u in Data.UPGRADES:
			kit[u.id] = tier - 1
		var gun: String = ["autocannon", "scatter", "autocannon", "plasma", "plasma"][at]
		var heavy: String = ["missiles", "missiles", "beam", "mortar", "beam"][at]
		e.begin(mis, zone, level, 100 + run * 13 + mis, [gun, heavy], kit)
		var rng := RandomNumberGenerator.new()
		rng.seed = run + mis * 3
		var side := 1.0
		var dodge := 0.0
		var worst := 0
		var all := 0
		var n := 0
		var nav := Map.new(e.zone, e.seed_used, e.spec.type in ["boss", "hunt"])
		while not e.over and e.t < 420.0:
			var t0 := Time.get_ticks_usec()
			var ev := e.step(1.0 / 30.0)
			worst = maxi(worst, Time.get_ticks_usec() - t0)
			all += Time.get_ticks_usec() - t0
			n += 1
			for x in ev:
				if x.e == "lance_aim" and x.set and rng.randf() < 0.30:
					e.dash()
				elif x.e == "hurt" and runs == 0:
					print("    %.1f s: -%.0f from %.0f m, armor %.0f shield %.0f, %s" % [e.t, x.d, x.from.distance_to(e.pos), e.hp, e.shield, e.robots.map(func(q): return "%s %d %s %s" % [q.kind, q.hp, q.act, q.sees])])
			var best = null
			var near := 999.0
			for r in e.robots:
				if r.team == 0 or r.state in ["dead", "drop"]:
					continue
				var d: float = r.pos.distance_to(e.pos) + (0.0 if r.sees or r.kind == "core" else 60.0) + (25.0 if r.kind == "core" else 0.0)
				if d < near:
					near = d
					best = r
			dodge -= 1.0 / 30.0
			if dodge <= 0.0:
				dodge = rng.randf_range(0.8, 2.2)
				side = -side
			e.jump = false
			for w in e.waves_out:
				if absf(Vector2(e.pos.x - w.p.x, e.pos.z - w.p.z).length() - w.r) < 7.0:
					e.jump = true
			if best == null:
				e.trigger = [false, false]
				e.move = Vector2.ZERO
				continue
			var to := e.middle(best) - e.eye()
			var wy := wrapf(atan2(-to.x, -to.z) + sin(e.t * 2.3) * 0.02 - e.yaw, -PI, PI)
			var wp := asin(clampf(to.normalized().y, -1, 1)) - e.pitch
			e.look(-clampf(wy, -0.10, 0.10), -clampf(wp, -0.07, 0.07))
			var sees := e.map.sees(e.eye(), e.middle(best))
			var on: bool = absf(wy) < 0.09 and absf(wp) < 0.09 and sees
			e.trigger = [on and e.heat < 82.0, on and e.heat < 55.0]
			var d2 := to.length()
			var fwd := 0.0
			if not sees or d2 > 38.0:
				nav.flow_step(best.pos, 150)
				var w := nav.way(e.pos)
				if w == Vector3.ZERO:
					w = to.normalized()
				var f := Vector3(-sin(e.yaw), 0, -cos(e.yaw))
				e.move = Vector2(w.dot(e.right()), w.dot(f)).limit_length(1.0)
			else:
				fwd = -0.6 if d2 < 15.0 else 0.1
				e.move = Vector2(side, fwd).limit_length(1.0)
		if e.won:
			wins += 1
		says.append("%s %ds hp%d kills%d acc%d%% scrap%d stars%s step %.2fms worst %.0fms" % ["WON" if e.won else ("lost " + e.why), e.t, e.hp, e.kills, 100.0 * e.hits / maxi(1, e.fired), e.scrap, e.stars().count(true), all / 1000.0 / n, worst / 1000.0])
		ok(e.t < 419.0 or mis < 0, "mission %d ends" % mis)
		if mis < 0:
			says[-1] += " wave %d" % (e.wave + 1)
	print("  %d %s: %d of %d | %s" % [mis, Data.MISSIONS[mis].name if mis >= 0 else "Survival in place %d" % zone, wins, runs, " | ".join(says)])
