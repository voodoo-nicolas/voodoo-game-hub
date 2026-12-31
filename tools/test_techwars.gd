extends SceneTree

## TechWars: the rules without a window.  python tools/hunt_run.py res://tools/test_techwars.gd --timeout 100 [part]
## Parts: map | parts | chain (or chain:0, chain:1 = halves) | fall | things | haul:0 | haul:1 | save | money | net:<people>[:seed] (an online battle between computer pilots, messages 90 ms late) | bot:<from>:<to>[:level] (a simple computer pilot plays those missions).

const E = preload("res://scripts/games/techwars/techwars_engine.gd")
const Data = preload("res://scripts/games/techwars/techwars_data.gd")
const Map = preload("res://scripts/games/techwars/techwars_map.gd")

const Story = preload("res://scripts/games/techwars/techwars_story.gd")

const CAP := 1500.0              # seconds a bot may need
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
	elif part.begins_with("chain"):             # chain, or chain:0 / chain:1 = every other mission
		_chain(int(part.split(":")[1]) if ":" in part else -1)
	elif part == "fall":
		_falls()
	elif part == "things":
		_new_things()
	elif part.begins_with("haul"):              # haul:0 / haul:1 = every other mission with a Hauler
		_hauls(int(part.split(":")[1]))
	elif part == "save":
		_save()
	elif part == "money":
		_money()
	elif part == "story":
		_story()
	elif part == "silent":
		_silent()
	elif part.begins_with("net"):               # net:people[:seed]
		var n := part.split(":")
		_net(int(n[1]), int(n[2]) if n.size() > 2 else 1)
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
		if k in ["beacon", "pilot", "hauler"]:
			continue
		for part in E.new().Data.BODIES[Data.ROBOTS[k].body]:
			var e := _fresh()
			var r := e._spawn(k, Vector3(0, 0, 60))
			r.pos.y = 0.0
			r.state = "walk"
			var core: float = r.hp
			e._harm(r, part, r.parts[part].max / Data.ROBOTS[k].get("front", 1.0) + 1.0 if part != "core" else 10.0, e.spot(r, part))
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
		e.map.posts.clear()
		e.map.canal = 999.0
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
	# modules
	var em := E.new()
	em.begin(0, 0, 1, 11, ["autocannon", "missiles"], {"mod": "wind"})
	em._hurt(9999.0, Vector3.ZERO)
	ok(em.hp > 0.0 and not em.over, "Second Wind saves you once")
	em._hurt(9999.0, Vector3.ZERO)
	ok(em.over and em.hp == 0.0, "but not twice")
	em = E.new()
	em.begin(0, 0, 1, 11, ["autocannon", "missiles"], {"mod": "nano"})
	em.hp = 50.0
	em.quiet = 9.0
	em.wave_wait = 99.0
	for i in 600:
		em.step(1.0 / 60.0)
	ok(em.hp > 58.0 and em.hp < 64.0, "Nano Repair mends: %.0f" % em.hp)
	# a run: the lights one after the other
	var er := E.new()
	er.begin(2, 0, 1, 11, ["autocannon", "missiles"], {})
	er.goals = [er.goals[1]]                          # its run alone
	er._open(0)
	ok(er.points.size() == 4, "four lights")
	for i in 4:
		ok(er.point_i == i and not er.over, "light %d" % i)
		er.pos = er.points[i]
		er.hp = er.hp_max
		er.step(0.02)
	ok(er.won, "the last light wins")
	er = E.new()
	er.begin(2, 0, 1, 11, ["autocannon", "missiles"], {})
	er.goals = [er.goals[1]]                          # its run alone
	er._open(0)
	er.hold_t = 0.01
	er.step(0.02)
	ok(er.over and not er.won and er.why == "late", "too late")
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

## Ammo, builds, drones, falling houses, canals, crates, night.
func _new_things() -> void:
	# ammo runs out, and comes back
	var e := _fresh()
	e.wave_wait = 99.0
	e.robots.clear()
	e.trigger = [true, false]
	e.ammo[0] = 3.0
	for i in 60:
		e.heat = 0.0
		e.step(1.0 / 60.0)
	ok(e.fired <= 7 and e.fired >= 3, "three rounds are three shots: %d" % e.fired)
	e.trigger = [false, false]
	for i in 120:
		e.step(1.0 / 60.0)
	ok(e.ammo[0] > 20.0, "the suit makes new rounds: %.0f" % e.ammo[0])
	# sprint eats running energy, jets eat fuel
	e = _fresh()
	e.move = Vector2(0, -1)
	e.sprint = true
	for i in 90:
		e.step(1.0 / 60.0)
	ok(e.energy < 75.0 and e.fuel > 99.0, "running: %.0f / %.0f" % [e.energy, e.fuel])
	e.sprint = false
	e.jump = true
	for i in 60:
		e.step(1.0 / 60.0)
	ok(e.fuel < 80.0 and e.pos.y > 1.0, "flying: %.0f" % e.fuel)
	# every build walks, weighs something and is worth something
	for f in Data.FRAMES:
		var b: Dictionary = Data.START_BUILD.duplicate()
		b[f.slot] = f.id
		var x := E.new()
		x.begin(0, 0, 1, 11, ["autocannon", "missiles"], {"build": b})
		ok(x.pace > 0.6 and x.pace < 1.3 and x.hp_max >= 60.0, "%s: pace %.2f armor %d" % [f.id, x.pace, x.hp_max])
	var heavy := Data.pace({"head": "horn", "torso": "bunker", "back": "drum", "legs": "runner"}, ["doomsday", "mortar"])
	ok(heavy < 0.75, "too heavy for its legs: %.2f" % heavy)
	_drones()

## Falling houses, in every place.
func _falls() -> void:
	for z in 5:
		var x := E.new()
		x.begin(z * 15, 0, 1, 21, ["autocannon", "missiles"], {})
		x.wave_wait = 99.0
		x.robots.clear()
		var n := x.map.boxes.size()
		var done := 0
		for i in n:
			var b: Dictionary = x.map.boxes[i]
			if b.gone or b.hp > 1e8 or b.hp <= 0.0:
				continue
			done += 1
			if done % 6 == 0:
				x._knock(i, 99999.0, Vector3(randf() - 0.5, 0, randf() - 0.5))
		for i in 150:
			x.step(1.0 / 60.0)
			x.hp = x.hp_max
		ok(x.felled >= done / 6, "place %d: %d of %d houses came down" % [z, x.felled, n])
		var f := E.new()
		ok(f.from_dict(JSON.parse_string(JSON.stringify(x.to_dict()))) and f.map.fell == x.map.fell.map(func(q): return q) or f.map.fell.size() == x.map.fell.size(), "the ruins are saved")
		ok(f.map._shut == x.map._shut and f.map.boxes.size() == x.map.boxes.size(), "and the same ways are open")
		ok(x.map.posts.size() > 15, "lamps and trees: %d" % x.map.posts.size())
		x.map.aim_flow(E.START)                          # can you still get around?
		var free := 0
		var cut := 0
		for c in Map.N * Map.N:
			if x.map._shut[c] == 0:
				free += 1
				cut += int(x.map.flow[c] > 9000)
		ok(cut < free * 0.14, "place %d: %d of %d squares cut off" % [z, cut, free])
		print("  place %d: canal %.0f, %d boxes, %d posts, %d felled, %d of %d squares cut off" % [z, x.map.canal, n, x.map.posts.size(), x.felled, cut, free])
	# one falls on a robot
	var e := _fresh()
	e.robots.clear()
	e.wave_wait = 99.0
	var tower := -1
	for i in e.map.boxes.size():
		var b: Dictionary = e.map.boxes[i]
		if b.k == "tower" and b.b.y > 14.0 and b.a.y < 1.0 and tower < 0 and not e.map.heap_of(i, Vector3(1, 0, 0)).is_empty():
			tower = i
	var heap := e.map.heap_of(tower, Vector3(1, 0, 0))
	var r := e._spawn("grunt", (heap.a + heap.b) * 0.5)
	r.state = "walk"
	r.stun = 99.0
	r.pos = Vector3((heap.a.x + heap.b.x) * 0.5, 0, (heap.a.z + heap.b.z) * 0.5)
	e._knock(tower, 99999.0, Vector3(1, 0, 0.2))
	for i in 120:
		e.step(1.0 / 60.0)
	ok(r.state == "dead" and e.squashed == 1, "a tower on a Grunt")
	# a bridge
	for s in 40:
		var m := Map.new(1, s, false)
		var over := -1
		for i in m.boxes.size():
			if m.boxes[i].k == "bridge":
				over = i
		if over < 0:
			continue
		var c := Vector3((m.boxes[over].a.x + m.boxes[over].b.x) * 0.5, 0, m.canal)
		ok(m.open_at(c.x, c.z) and m.floor_at(c.x, c.z, 0.5) > 0.0, "a bridge can be walked on")
		m.topple(over, Vector3(0, 0, 1))
		ok(not m.open_at(c.x, c.z) and m.floor_at(c.x, c.z, 0.5) < -2.0, "and then it can not")
		break

func _drones() -> void:
	for d in Data.DRONES:
		var x := E.new()
		x.begin(0, 0, 1, 11, ["autocannon", "missiles"], {"drone": d.id})
		x.robots.clear()
		x.wave_wait = 99.0
		ok(x.launch() and x.drone_wait > 5.0, "%s flies" % d.id)
		if d.id == "wasp":
			var g := x._spawn("brute", x.pos + Vector3(0, 0, -30))
			g.pos.y = 0.0
			g.state = "walk"
			g.stun = 99.0
			var hp0: float = g.hp
			var to: Vector3 = x.middle(g) - x.wasp.p
			x.wasp.yaw = atan2(-to.x, -to.z)
			x.wasp.pitch = asin(to.normalized().y)
			for i in 200:
				g.stun = 99.0
				x.step(1.0 / 60.0)
			ok(x.wasp == null and g.hp < hp0 - 150.0, "the Wasp stings: %.0f" % (hp0 - g.hp))
		else:
			for i in 300:
				x.step(1.0 / 60.0)
			ok(not x.launch() or d.id == "scout", "one at a time")
	# crates: always somewhere, and found by walking there
	for i in Data.MISSIONS.size():
		var x := E.new()
		x.begin(i, 0, 1, 40 + i, ["autocannon", "missiles"], {"crate": true})
		ok(x.crate != null and absf(x.crate.p.x) < 105.0 and absf(x.crate.p.z) < 105.0, "a crate in mission %d" % i)
		x.robots.clear()
		x.wave_wait = 99.0
		x.pos = x.crate.p
		x.step(0.01)
		ok(x.crate_got, "found, mission %d: %s, pilot at %s" % [i, x.crate, x.pos])
	# in the dark they do not see you from afar until you shoot
	var e := E.new()
	e.begin(10, 0, 1, 11, ["autocannon", "missiles"], {})
	ok(e.night, "Night Market is at night")

## A Hauler gets there when nobody bothers it.
func _hauls(half: int) -> void:
	var n := 0
	for i in Data.MISSIONS.size():
		var gs: Array = Data.goals(i)
		for g in gs.size():
			if gs[g].type != "escort":
				continue
			n += 1
			if n % 2 != half:
				continue
			var x := E.new()
			x.begin(i, 0, 1, 40 + i, ["autocannon", "missiles"], {})
			x.goals = [gs[g]]
			x._open(0)
			var secs := 0.0
			while not x.over and secs < 200.0:
				x.robots = x.robots.filter(func(q): return q.team == 0)
				x.hp = x.hp_max
				x.pos = Vector3(-100, 0, -100)
				x.step(0.05)
				secs += 0.05
			ok(x.won, "the Hauler of mission %d arrives after %.0f s" % [i, secs])

## Every mission: enough objectives, each of them opens, the next one follows, the last one wins; a checkpoint loads.
func _chain(half := -1) -> void:
	var least := 99
	var escorts := 0
	var all := 0
	for m in Data.MISSIONS.size():
		if half >= 0 and m % 2 != half:
			continue
		var gs: Array = Data.goals(m)
		least = mini(least, gs.size())
		all += gs.size()
		ok(gs.size() >= 5, "mission %d has %d objectives" % [m + 1, gs.size()])
		ok(gs == Data.goals(m), "the same every time")
		ok(str(Data.MISSIONS[m].way).split("/").count("main") == 1, "one main objective")
		ok(Data.is_boss(m) == (str(Data.MISSIONS[m].way).ends_with("main") and Data.MISSIONS[m].type in ["boss", "hunt"]), "a boss comes last: %d" % (m + 1))
		var e := E.new()
		e.begin(m, 0, 1, 7 + m, ["autocannon", "missiles"], {})
		for g in gs.size():
			ok(e.stage == g and not e.over and e.spec.type == gs[g].type, "mission %d objective %d" % [m + 1, g + 1])
			ok(not e.spec.waves.is_empty() and e.spec.waves.all(func(w): return not w.is_empty()), "it sends robots")
			ok((e.beacon() != null) == (gs[g].type in ["hold", "escort"]), "a Beacon only when it is needed")
			if gs[g].type == "escort":
				escorts += 1
				var way_ := 0.0
				for q in range(1, e.route.size()):
					way_ += e.route[q].distance_to(e.route[q - 1])
				ok(way_ > 60.0 and way_ < 320.0, "a way for the Hauler: %.0f m of %d" % [way_, gs[g].metres])
			if gs[g].type == "cores":
				ok(e.cores_left() == int(gs[g].cores) and e.spec.waves.size() > 1, "Reactors")
			if gs[g].type in ["run", "go"]:
				ok(e.points.size() == int(gs[g].points), "lights")
				var far := 0.0
				var at: Vector3 = Vector3(e.pos.x, 0, e.pos.z)
				for p in e.points:
					ok(e.map.open_at(p.x, p.z), "a light you can reach")
					far += at.distance_to(p)
					at = p
				ok(far > (45.0 if gs[g].type == "go" else 25.0) * e.points.size(), "a real walk: %.0f m, %d lights" % [far, e.points.size()])
			e.hp = 20.0
			var f := E.new()
			ok(f.from_dict(JSON.parse_string(JSON.stringify(e.to_dict()))) and f.stage == g and f.points.size() == e.points.size() and f.cores_left() == e.cores_left(), "a checkpoint loads")
			e.robots = e.robots.filter(func(x): return x.team == 0)
			e._goal_done()
			ok(e.over or e.hp > 50.0, "repairs")
		ok(e.won and e.stars()[0], "the last objective wins mission %d" % (m + 1))
	print("  %d missions, %d objectives, at least %d each, %d with a Hauler" % [Data.MISSIONS.size(), all, least, escorts])

func _save() -> void:
	for m in [0, 1, 2, 3, 9, 44, 74, -1]:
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
		ok(f.pos.distance_to(e.pos) < 0.01 and absf(f.hp - e.hp) < 0.01 and f.wave == e.wave and f.point_i == e.point_i and f.points == e.points and f.alive() == e.alive() and f.score == e.score, "the same fight %d" % m)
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
	ok(p.xp() == 0 and p.has_weapon("autocannon") and p.has_weapon("missiles") and not p.has_weapon("railgun"), "a new pilot")
	ok(p.open_missions() == 1, "one mission open")
	ok(not p.buy("w", "railgun"), "no money, no gun")
	p.data.earned = 6000
	ok(p.buy("w", "railgun") and p.xp() == 5000 and p.data.arm_r == "railgun", "bought and worn")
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
	# the hangar
	p.wear("w", "railgun", "l")
	ok(p.data.arm_l == "railgun" and P.clean(p.data).arm_l == "railgun", "any weapon on any arm")
	ok(not p.has("f", "horn") and not p.has("f", "runner") and p.has("f", "strider"), "frames")
	p.data.stars[Data.key(4)] = 1
	ok(p.has("f", "horn"), "the Hound leaves its horns")
	p.wear("f", "horn")
	ok(P.clean(JSON.parse_string(JSON.stringify(p.data))).build.head == "horn" and P.clean({"build": {"head": "horn", "legs": "runner"}}).build == Data.START_BUILD, "a build is kept, a stolen one is not")
	ok(p.mark("plating") == 0 and p.found_crate(0) and not p.found_crate(0) and p.mark("plating") == 1 and p.data.chips == ["plating"], "a crate gives a chip once, and it is fitted")
	ok(p.found_crate(15) and p.mark("plating") == 2 and is_equal_approx(p.kit().chips.armor, 16.0), "the second one makes it stronger")
	ok(p.toggle_chip("plating") and p.data.chips.is_empty() and p.kit().chips.is_empty(), "and it comes out again")
	var two: Dictionary = P.merge(p.data, P.clean({"crates": {Data.key(1): 1}}))
	ok(two.crates.size() == 3, "crates of two phones add up")
	ok(p.data.drone == "scout" and P.clean({"drone": "wasp"}).drone == "scout", "a drone has to be bought")
	var all := 0
	for w in Data.WEAPONS:
		all += w.price
	for x in Data.PAINTS:
		all += x.price
	for s in Data.STEP_PRICES:
		all += s * Data.UPGRADES.size()
	for x in Data.MODULES + Data.FRAMES + Data.DRONES:
		all += x.price
	print("  everything costs %d XP" % all)
	# feats
	for f in Data.FEATS:
		var g: PackedStringArray = str(f.gives).split(":")
		var q = P.new()
		q.mem_only = true
		q.data = P.clean({})
		var before: int = q.steps(g[1]) if g[0] == "u" else int(q.has(g[0], g[1]))
		ok(before == 0, "%s is not given at once" % f.id)
		match str(f.stat):
			"stars":
				for i in 20:
					q.data.stars[Data.key(i)] = 7
			"bosses":
				for i in int(f.goal):
					q.data.stars[Data.key(i * 5 + 4)] = 1
			_:
				q.data[f.stat] = int(f.goal) - 1
				ok(not P.feat_done(q.data, f.id), "%s is not done one short" % f.id)
				q.count({f.stat: 1})
		ok(P.feat_count(q.data, f.id) == int(f.goal) and f.id in q.done_feats(), "%s is done: %d" % [f.id, P.feat_count(q.data, f.id)])
		ok((q.steps(g[1]) if g[0] == "u" else int(q.has(g[0], g[1]))) == 1, "%s gives %s" % [f.id, f.gives])
		ok(q.cost(g[0], g[1]) == (int(Data.STEP_PRICES[0]) if g[0] == "u" else 0), "%s is not sold" % f.gives)
		if g[0] != "u":
			q.wear(g[0], g[1])
			var w2: Dictionary = P.clean(JSON.parse_string(JSON.stringify(q.data)))
			ok(g[1] in [w2.arm_r, w2.arm_l, w2.paint, w2.mod], "%s is worn after a load" % g[1])
			ok(not (g[1] in [P.clean({"arm_r": g[1], "mod": g[1], "paint": g[1]}).arm_r, P.clean({"mod": g[1]}).mod, P.clean({"paint": g[1]}).paint]), "%s is not worn without its feat" % g[1])
	for w in Data.WEAPONS + Data.MODULES + Data.PAINTS + Data.UPGRADES:
		if w.has("feat"):
			ok(str(Data.feat(w.feat).get("gives", "")).ends_with(":" + str(w.id)), "the feat of %s gives it" % w.id)
	var bp = P.new()
	bp.mem_only = true
	bp.data = P.clean({})
	bp.badge("boss", 40)
	bp.badge("boss", 40)
	ok(bp.xp() == 40, "a badge pays once")
	ok(Data.MISSIONS.size() == 75, "75 missions")
	var names := {}
	var keys := {}
	for i in Data.MISSIONS.size():
		names[Data.MISSIONS[i].name] = true
		keys[Data.key(i)] = true
	ok(names.size() == 75 and keys.size() == 75, "all different")
	# a save file from when a place had ten missions: 0-11 won, that is Rust City and two of the harbor
	var o = P.new()
	o.mem_only = true
	var was := {}
	for i in 12:
		was[str(i)] = 7
	o.data = P.clean({"stars": was})
	ok(o.star_total() == 36 and o.stars(9) == 3 and o.stars(10) == 0 and o.stars(15) == 3 and o.stars(16) == 3 and o.stars(17) == 0, "old stars stay with their missions")
	ok(Data.MISSIONS[15].name == "Dead Ships" and Data.MISSIONS[60].name == "Assembly Line", "old missions at their new places")
	ok(o.open_missions() == 18 and o.next_mission() == 10 and o.open_zones() == 2, "what was open stays open: %d" % o.open_missions())
	for i in Data.MISSIONS.size():
		var mm: Dictionary = Data.MISSIONS[i]
		ok(int(mm.z) == i / Data.PER_PLACE and Data.is_boss(i) == (mm.type in ["boss", "hunt"]), "mission %d is where it belongs" % (i + 1))

## A plain pilot: turns to the nearest robot at a human speed, shoots when on it, strafes, dashes from lances, jumps waves.
## runs: how often each mission is played.
func _bot(mis: int, level: int, runs: int = 2, zone: int = 0) -> void:
	var wins := 0
	var says := []
	for run in maxi(1, runs):                       # 0 = one run that tells every hit
		var e := E.new()
		var at: int = mis / Data.PER_PLACE if mis >= 0 else zone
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
		var nav := Map.new(e.zone, e.seed_used, Data.MISSIONS[mis].type in ["boss", "hunt"] if mis >= 0 else false)
		var fell := 0
		while not e.over and e.t < CAP:
			if e.map.fell.size() != fell:                # a house came down: the streets are not what they were
				fell = e.map.fell.size()
				nav = Map.new(e.zone, e.seed_used, Data.MISSIONS[mis].type in ["boss", "hunt"] if mis >= 0 else false)
				nav.again(e.map.fell)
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
			if e.spec.type in ["run", "go"] and (best == null or near > 26.0):       # on to the next light
				nav.flow_step(e.points[e.point_i], 150)
				var w := nav.way(e.pos)
				if w == Vector3.ZERO:
					w = (e.points[e.point_i] - e.pos).normalized()
				if best == null:
					e.trigger = [false, false]
				var f := Vector3(-sin(e.yaw), 0, -cos(e.yaw))
				e.move = Vector2(w.dot(e.right()), w.dot(f)).limit_length(1.0)
				if best == null:
					continue
				var tt := e.middle(best) - e.eye()
				e.look(-clampf(wrapf(atan2(-tt.x, -tt.z) - e.yaw, -PI, PI), -0.10, 0.10), -clampf(asin(clampf(tt.normalized().y, -1, 1)) - e.pitch, -0.07, 0.07))
				e.trigger = [best.sees and e.heat < 82.0, false]
				continue
			if best == null:
				e.trigger = [false, false]
				e.move = Vector2.ZERO
				continue
			var to := e.middle(best) - e.eye()
			var wy := wrapf(atan2(-to.x, -to.z) + sin(e.t * 2.3) * 0.02 - e.yaw, -PI, PI)
			var wp := asin(clampf(to.normalized().y, -1, 1)) - e.pitch
			e.look(-clampf(wy, -0.10, 0.10), -clampf(wp, -0.07, 0.07))
			var sees: bool = e.map.sees(e.eye(), e.middle(best)) or best.sees and near < 25.0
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
		says.append("%s %d/%d objectives %d m %ds (par %d) hp%d kills%d acc%d%% scrap%d stars%s step %.2fms worst %.0fms" % ["WON" if e.won else ("lost " + e.why), e.stage + (1 if e.won else 0), e.goals.size(), e.walked, e.t, e.par, e.hp, e.kills, 100.0 * e.hits / maxi(1, e.fired), e.scrap, e.stars().count(true), all / 1000.0 / n, worst / 1000.0])
		if e.t >= CAP - 1.0 and mis >= 0:                # who is left, and can anybody get there?
			nav.aim_flow(e.pos)
			for r in e.robots:
				if r.state != "dead":
					for b in e.map.boxes if r.roof < 0 else []:
						if b.b.x > r.pos.x - 3.0 and b.a.x < r.pos.x + 3.0 and b.b.z > minf(r.pos.z, e.pos.z) - 1.0 and b.a.z < maxf(r.pos.z, e.pos.z) + 1.0:
							print("      box %s %s - %s" % [b.k, b.a, b.b])
					print("    left: %s at %s, %s, %d m, flow %d, act %s stun %.1f sees %s; pilot at %s" % [r.kind, r.pos, r.state, r.pos.distance_to(e.pos), nav.flow[nav.cell_of(r.pos.x, r.pos.z)], r.act, r.stun, r.sees, e.pos])
		ok(e.t < CAP - 1.0 or mis < 0, "mission %d ends" % mis)
		if mis < 0:
			says[-1] += " wave %d" % (e.wave + 1)
	print("  %d %s: %d of %d | %s" % [mis, Data.MISSIONS[mis].name if mis >= 0 else "Survival in place %d" % zone, wins, runs, " | ".join(says)])

## A whole online battle: every pilot has an engine of its own; what they send arrives 90 ms later, as JSON, and one
## message in 40 never arrives.
func _net(people: int, seed_: int) -> void:
	var B = load("res://scripts/games/techwars/techwars_battle.gd")
	var es: Array = []
	var mail: Array = []                         # [when, to, from, event, text]
	var guns := [["autocannon", "missiles"], ["scatter", "beam"], ["railgun", "mortar"], ["plasma", "flamer"]]
	var rn := RandomNumberGenerator.new()
	rn.seed = seed_
	for i in people:
		var e = B.new()
		e.begin_battle(seed_ % 5, seed_ * 7, i, people, guns[i], {"plate": i * 2}, true)
		ok(e.hp_max == 140.0, "equal mechs")
		es.append(e)
	for i in range(1, people):
		ok(es[i].pads.map(func(x): return x.p) == es[0].pads.map(func(x): return x.p), "the same repair stations")
		ok(es[i].pos.distance_to(es[0].pos) > 40.0, "pilots start apart: %.0f m" % es[i].pos.distance_to(es[0].pos))
	var navs := []
	for i in people:
		navs.append(Map.new(es[0].zone, es[0].seed_used, false))
	var t := 0.0
	var sent := 0
	var gone := -1
	var worst := 0.0
	var off := 0.0
	var offs := 0
	var ends := {}
	var dt := 1.0 / 30.0
	while t < 330.0 and ends.size() < people - (1 if gone >= 0 else 0):
		t += dt
		if people == 3 and gone < 0 and t > 40.0:           # the judge walks away
			gone = 0
			for e in es:
				e.judge = 1
		for i in people:
			if i == gone:
				continue
			var e = es[i]
			_net_pilot(e, navs[i], rn, dt)
			for x in e.step(dt):
				if x.e == "over" and not ends.has(i):
					ends[i] = t
			for m in e.net_out:
				for j in people:
					if j != i and rn.randf() > 0.025:
						mail.append([t + 0.09, j, i, m[0], JSON.stringify(m[1])])
				sent += 1
			e.net_out.clear()
		while not mail.is_empty() and mail[0][0] <= t:
			var m: Array = mail.pop_front()
			if m[1] != gone:
				es[m[1]].net_in(m[2], m[3], JSON.parse_string(m[4]))
		if int(t * 30.0) % 15 == 0:                          # how far the picture of a pilot is from the pilot
			for i in people:
				for s in es[i].pilots:
					var r = es[i].pilots[s].robot
					if i != gone and s != gone and r != null and es[s].hp > 0.0 and es[s].t > 3.0:
						var d: float = r.pos.distance_to(es[s].pos)
						worst = maxf(worst, d)
						off += d
						offs += 1
	var alive := range(people).filter(func(i): return i != gone)
	print("  %d pilots, %.0f s, table %s, %.1f messages a second each, off by %.1f m on average (worst %.0f)" % [people, t, es[alive[0]].final, sent / t / people, off / maxi(1, offs), worst])
	ok(ends.size() == alive.size(), "the battle ends on every phone")
	for i in alive:
		ok(es[i].final == es[alive[0]].final, "the same table on phone %d: %s" % [i, es[i].final])
		ok(es[i].kills == es[i].kills_of(i) or absi(es[i].kills - es[i].kills_of(i)) <= 1, "phone %d counted %d of its %d" % [i, es[i].kills, es[i].kills_of(i)])
	var total := 0
	for x in es[alive[0]].final:
		total += x[0]
	ok(total > 3, "pilots go down: %d" % total)
	ok(alive.any(func(i): return es[i].won), "somebody won")
	ok(off / maxi(1, offs) < 2.5, "the others stand where they are")
	ok(sent / t / people < 9.5, "not too many messages")

## A phone that goes quiet, on its feet or while down, is gone after a few seconds.
## Chapters come after bosses, in order; blooms are counted, kept in a save and bring their paint.
func _story() -> void:
	var P = load("res://scripts/games/techwars/techwars_progress.gd")
	var p = P.new()
	p.mem_only = true
	p.data = P.clean({})
	ok(Story.CHAPTERS.size() == Data.MISSIONS.size() / Data.BOSS_EVERY + 1, "a chapter for every boss, and the prologue")
	ok(Story.open_count(p) == 1, "a new player has the prologue only")
	var n := 0
	for i in Data.MISSIONS.size():
		p.finished(i, 1, [true, false, false], 100, 0)
		var c: int = Story.after(i)
		if c > 0:
			n += 1
			ok(c == n and Story.open_count(p) == n + 1, "chapter %d after mission %d" % [n, i])
		else:
			ok(Story.open_count(p) == n + 1, "no chapter after mission %d" % i)
		ok(absf(Story.green(p, i / Data.PER_PLACE) - float(i % Data.PER_PLACE + 1) / Data.PER_PLACE) < 0.001, "green grows, mission %d" % i)
	ok(n == 15, "fifteen chapters")
	var e := _fresh(0)
	e._open(1)
	ok(e.spec.type == "go", "mission 1, objective 2 is a walk")
	var had := 0
	while e.stage == 1 and had < 9:
		e.pos = e.points[e.point_i]
		e.hp = e.hp_max
		had += 1
		var seen := e.step(0.02).filter(func(v): return v.e == "point")
		ok(seen.size() == 1 and seen[0].bloom, "a bloom was gathered")
	ok(e.blooms == int(Data.goals(0)[1].points) and had == e.blooms, "every bloom counts once: %d" % e.blooms)
	var f := E.new()
	ok(f.from_dict(JSON.parse_string(JSON.stringify(e.to_dict()))) and f.blooms == e.blooms, "blooms are in the save")
	ok(not P._owned(p.data, "p", Data.paint("bloom")), "the paint is not there yet")
	p.count({"blooms": 60})
	ok(P._owned(p.data, "p", Data.paint("bloom")), "60 blooms bring the paint")
	ok(int(P.clean(JSON.parse_string(JSON.stringify(p.data))).blooms) == 60, "blooms stay in the progress file")

func _silent() -> void:
	var a = load("res://scripts/games/techwars/techwars_battle.gd").new()
	a.begin_battle(0, 77, 0, 3, ["autocannon", "missiles"], {}, true)
	var up := {"p": [0, 0, 40], "v": [0, 0, 0], "y": 0.0, "t": 0.0, "h": 200, "m": 220, "f": 0, "w": ["autocannon", "missiles"], "d": [0, 0, 0, 0]}
	var low := up.duplicate(true)
	low.f = 16
	low.d = [1, 0, 0, 0]
	a.net_in(1, "k", up)
	a.net_in(2, "k", up)
	a.net_in(2, "k", low)
	ok(a.is_there(1) and a.is_there(2) and a.pilots[2].robot == null, "two others, one of them down")
	ok(a.kills_of(0) == 1, "the one who is down counts for me")
	for i in 60 * 7:
		a.step(1.0 / 60.0)
	ok(not a.is_there(1) and not a.is_there(2), "both are gone after seven silent seconds")
	ok(a.robots.filter(func(r): return r.has("seat") and r.state != "dead").is_empty(), "and nobody stands there")
	a.net_in(1, "k", up)
	ok(a.is_there(1) and a.pilots[1].robot != null, "a phone that comes back is back")

func _net_pilot(e, nav, rn: RandomNumberGenerator, dt: float) -> void:
	e.trigger = [false, false]
	e.move = Vector2.ZERO
	e.jump = false
	if e.over or e.hp <= 0.0:
		return
	var best = null
	var near := 999.0
	for r in e.robots:
		if r.state != "dead" and r.has("seat"):
			var d: float = r.pos.distance_to(e.pos) + (0.0 if r.sees else 50.0)
			if d < near:
				near = d
				best = r
	if best == null:
		return
	var to: Vector3 = e.middle(best) - e.eye()
	var wy: float = wrapf(atan2(-to.x, -to.z) + sin(e.t * 2.1 + e.me) * 0.03 - e.yaw, -PI, PI)
	var wp: float = asin(clampf(to.normalized().y, -1, 1)) - e.pitch
	e.look(-clampf(wy, -0.10, 0.10), -clampf(wp, -0.07, 0.07))
	var on: bool = absf(wy) < 0.10 and absf(wp) < 0.10 and best.sees
	e.trigger = [on and e.heat < 82.0, on and e.heat < 55.0]
	if best.sees and near < 45.0:
		e.move = Vector2(1.0 if sin(e.t * 0.9 + e.me) > 0.0 else -1.0, 0.1)
		if rn.randf() < dt * 0.4:
			e.dash()
	else:
		nav.flow_step(best.pos, 150)
		var w: Vector3 = nav.way(e.pos)
		if w == Vector3.ZERO:
			w = to.normalized()
		e.move = Vector2(w.dot(e.right()), w.dot(Vector3(-sin(e.yaw), 0, -cos(e.yaw)))).limit_length(1.0)
