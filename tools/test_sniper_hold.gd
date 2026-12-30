extends SceneTree

## The Hunt: the rules without a window.  python tools/hunt_run.py res://tools/test_sniper_hold.gd --timeout 100 [part]
## parts: money (points, shop, goals, two devices), body, land, hunt, bot (no part = all). Prints SHOT lines; the last says how many checks failed.

const E = preload("res://scripts/games/sniper_hold/sniper_hold_engine.gd")
const Data = preload("res://scripts/games/sniper_hold/sniper_hold_data.gd")
const Rig = preload("res://scripts/games/sniper_hold/sniper_hold_rig.gd")
const Progress = preload("res://scripts/games/sniper_hold/sniper_hold_progress.gd")
const Land = preload("res://scripts/games/sniper_hold/sniper_hold_land.gd")
var bad := 0

func ok(v: bool, what: String) -> void:
	if not v:
		bad += 1
		print("SHOT BAD ", what)

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var part := a[0] if a.size() > 0 else ""
	if not (E as GDScript).can_instantiate() or not (Land as GDScript).can_instantiate():
		print("SHOT failed: does not compile")
		quit(1)
		return
	for p in ["money", "body", "land", "hunt", "bot"]:
		if part == "" or part == p:
			var t0 := Time.get_ticks_msec()
			call(p)
			print("SHOT %s done in %d ms" % [p, Time.get_ticks_msec() - t0])
	print("SHOT failed: %d" % bad)
	quit(1 if bad > 0 else 0)

## Every animal: a shot from its side at the heart meets the heart, at the lungs the lungs, and so on.
func body() -> void:
	var order: Array = Data.ORGANS.keys()
	for id in Data.ANIMALS:
		ok(Rig.all().has(id), id + " has no body")
		for pose in ["stand", "walk", "graze", "alert"]:
			var r := Rig.new()
			r.setup(id)
			r.speed = Data.animal(id).walk if pose == "walk" else 0.0
			r.want_graze = 1.0 if pose == "graze" else 0.0
			r.want_alert = 1.0 if pose == "alert" else 0.0
			for i in 50:
				r.step(0.04)
			for o in ["heart", "liver", "stomach", "guts", "brain"]:
				var c := r.organ_at(o)
				var s := r.strike(c + Vector3(0, 0, 50), Vector3(0, 0, -100), order)
				ok(not s.is_empty() and o in s.organs, "%s %s: %s not met (%s)" % [id, pose, o, s.get("organs", "miss")])
			var h := r.strike(r.organ_at("heart") + Vector3(0, 0, 50), Vector3(0, 0, -100), order)
			ok(h.get("organ", "") == "heart", "%s %s heart -> %s" % [id, pose, h.get("organ", "miss")])
			var l := r.organ_at("lung_r") + Vector3(0, r.h * 0.03, 0)
			h = r.strike(l + Vector3(0, 0, 50), Vector3(0, 0, -100), order)
			ok(h.get("organ", "") in ["lungs", "heart"], "%s %s lungs -> %s" % [id, pose, h.get("organ", "miss")])
			ok(r.strike(Vector3(0, r.h * 2.6, 50), Vector3(0, 0, -100), order).is_empty(), id + " hit in the air")
		# from the front the chest is still a way in
		var r := Rig.new()
		r.setup(id)
		var c := r.organ_at("heart")
		var s := r.strike(c + Vector3(60, 0, 0), Vector3(-120, 0, 0), order)
		ok(not s.is_empty(), id + " no hit from the front")

func land() -> void:
	for l in Land.LANDS:
		for sd in 5:
			var g := Land.new()
			var t0 := Time.get_ticks_msec()
			g.make(l, sd)
			var low := INF
			var top := -INF
			for v in g.h:
				low = minf(low, v)
				top = maxf(top, v)
			var n := {}
			for home in ["open", "forest", "edge", "water", "hill"]:
				var k := 0
				for i in 256:
					if g.suits(home, -232 + (i % 16) * 31.0, -232 + (i / 16) * 31.0) > 0.5:
						k += 1
				n[home] = k
				ok(k >= 3, "%s %d has no %s" % [l, sd, home])
			if sd == 0:
				print("SHOT %s %d ms, %.1f..%.1f m, trees %d bushes %d rocks %d, %s" % [l, Time.get_ticks_msec() - t0, low, top, g.trees.size(), g.bushes.size(), g.rocks.size(), n])
			ok(g.water_edge(g.start.x, g.start.z) > 20.0, l + " starts in water")
			ok(g.steep(g.start.x, g.start.z) < 0.25, "%s %d starts on a cliff %.2f" % [l, sd, g.steep(g.start.x, g.start.z)])

func hunt() -> void:
	for r in Data.REGIONS.size():
		var e := E.new()
		e.begin(r, 100 + r, ["r22", "r308", "r416"], "r308", {}, {})
		ok(e.animals.size() >= 8, "few animals")
		var c := {}
		for a in e.animals:
			c[a.id] = c.get(a.id, 0) + 1
			ok(e.land.water_edge(a.pos.x, a.pos.z) > -1.0, "%s stands in deep water" % a.id)
			ok(a.sus == 0.0, "nervous at the start")
		print("SHOT %s: %s, tracks %d" % [Data.REGIONS[r].name, c, e.tracks.size()])
		# standing still at the start for 35 s scares nobody
		var t0 := Time.get_ticks_usec()
		var fled := 0
		for i in 700:
			for v in e.step(0.05):
				if v.e == "flee":
					fled += 1
		print("SHOT   step %.2f ms, fled %d, %s" % [(Time.get_ticks_usec() - t0) / 700000.0, fled, _states(e)])
		ok(fled <= 1, "herds flee from nobody")
		# save and load
		var s = JSON.parse_string(JSON.stringify(e.to_dict()))
		var f := E.new()
		ok(f.from_dict(s), "load")
		ok(f.animals.size() == e.animals.size() and f.pos.distance_to(e.pos) < 0.01 and f.rounds == e.rounds, "save differs")
	# rifles against sizes
	ok(E.reaches(3, 3, "lungs") and not E.reaches(2, 3, "lungs") and E.reaches(2, 3, "heart") and not E.reaches(1, 3, "heart"), "reaches")

func _states(e) -> Dictionary:
	var o := {}
	for a in e.animals:
		o[a.state] = o.get(a.state, 0) + 1
	return o

## A patient computer hunter: walks up to the nearest game it may take against the wind, crouches and shoots at the lungs.
func bot() -> void:
	for r in Data.REGIONS.size():
		var line := "SHOT bot %s:" % Data.REGIONS[r].id
		for sd in 1:
			var e := E.new()
			e.begin(r, 7 + sd * 13, ["r22", "r243", "r308", "r300", "r416"], "r308", {}, {})
			var note := {}
			var guard := 0
			while not e.over and guard < 11000:
				guard += 1
				_bot(e)
				for v in e.step(0.05):
					note[v.e] = note.get(v.e, 0) + 1
					if v.e == "hit":
						note[v.card.organ] = note.get(v.card.organ, 0) + 1
			line += " | %d pts, %s, %d shots, %.0f s left, flee %d charge %d alert %d %s" % [e.points, e.why, e.shots, e.time_left, note.get("flee", 0), note.get("charge", 0), note.get("alert", 0),
				e.bag.map(func(x): return x.id + "/" + x.organ)]
			ok(e.over, "the hunt never ends")
		print(line)

func _bot(e) -> void:
	var a: Dictionary = e.nearest_game()
	e.move = Vector2.ZERO
	if a.is_empty():
		e.scoped = false
		return
	var c: Vector3 = e.middle(a)
	var to: Vector3 = c - e.eye()
	var d := to.length()
	var clear: bool = e.land.clear(e.eye(), c) >= 0.99
	if d < 95.0 and clear and a.speed < 2.0:
		e.scoped = true
		e.set_hold(true)
		if e.rifle.power < Data.animal(a.id).size or e.rifle.power > Data.animal(a.id).size + 1:
			for x in Data.RIFLES:
				if x.power == Data.animal(a.id).size and x.id in e.rifles:
					e.take_rifle(x.id)
					break
		e.yaw = atan2(-to.x, -to.z)
		e.pitch = asin(to.y / d) + e.hold_over(d)
		if e.can_fire() and a.spotted and absf(sin(wrapf(a.yaw - e.yaw, -PI, PI) + PI * 0.5)) < 0.75:
			e.fire([])
	else:
		e.scoped = false
		e.crouch = d < 120.0
		e.run = d > 200.0
		e.yaw = atan2(-to.x, -to.z)
		e.move = Vector2(0.25 * sin(e.t * 0.2), 1.0)

static func _card(id: String, organ: String, d: float, calm: bool, pts: int) -> Dictionary:
	return {"id": id, "organ": organ, "d": d, "calm": calm, "fresh": false, "pts": pts, "small": false, "big": false, "legal": true, "organs": [organ], "far": 0.0}

## Points, the Shop, the goals, and two devices put together. Nothing is written.
func money() -> void:
	var p := Progress.new()
	p.mem_only = true
	p.data = Progress.clean({})
	ok(p.points() == 0 and p.has_region("north_america") and p.has_rifle("r22") and p.rifles() == ["r22"], "a new hunter starts bare")
	ok(not p.buy("rf", "r243") and not p.can_afford_any(), "nothing to be had for nothing")
	var r := p.hunted("north_america", [_card("jackrabbit", "heart", 40.0, true, 100), _card("jackrabbit", "lungs", 90.0, false, 80)], 180, 0)
	ok(r.best and r.fresh == ["jackrabbit"] and p.taken("jackrabbit") == 2, "the first hunt is written down")
	ok(p.points() == 180 + r.goal_pts and p.data.far == 90, "the purse holds the hunt: %d" % p.points())
	ok(p.buy("rf", "r243") and p.points() == 30 + r.goal_pts and str(p.data.rifle) == "r243" and p.best_power() == 2, "a rifle is bought and in hand")
	ok(p.cost("rf", "r243") == 0 and not p.buy("rf", "r243"), "not twice")
	var had := p.points()
	p.hunted("north_america", [], -300, 300)
	ok(p.points() == maxi(0, had - 300), "a fine is paid from the purse, never under zero: %d" % p.points())
	# every goal of every region can be reached, and pays once
	for reg in Data.REGIONS:
		var q := Progress.new()
		q.mem_only = true
		q.data = Progress.clean({})
		var paid := 0
		for i in 12:
			var bag := []
			for a in reg.animals:
				for o in ["heart", "lungs", "brain"]:
					bag.append(_card(a, o, 500.0, true, 1))
			paid += int(q.hunted(reg.id, bag, 0, 0).goal_pts)
		ok(q.goals_done(reg.id) == 5 and paid == Data.GOAL_POINTS.reduce(func(x, y): return x + y, 0), "%s goals: %d done, %d paid" % [reg.id, q.goals_done(reg.id), paid])
		for g in Data.GOALS[reg.id]:
			ok(not g.has("a") or g.a in reg.animals, "%s: goal animal %s does not live there" % [reg.id, g.get("a", "")])
	# gear goes up three steps and stops
	p.data.earned = 1000000
	for g in Data.GEAR:
		for k in 3:
			ok(p.buy("g", g.id) and p.gear(g.id) == k + 1, "%s step %d" % [g.id, k + 1])
		ok(p.cost("g", g.id) == 0 and not p.buy("g", g.id), g.id + " is full")
	# two devices: nothing lost, nothing doubled, and any order gives the same
	var a := Progress.clean({"earned": 900, "paid": {"rf:r243": 150}, "book": {"elk": {"n": 2, "far": 100}}, "seen": {"elk": true}, "gp": ["north_america:0"]})
	var b := Progress.clean({"earned": 1500, "paid": {"rg:europe": 600}, "book": {"elk": {"n": 1, "far": 210}, "hare": {"n": 4}}, "gp": ["north_america:0", "europe:1"]})
	var x := Progress.merge(a, b)
	var y := Progress.merge(b, a)
	ok(x.paid.size() == 2 and x.earned == 1500 and x.book.elk.n == 2 and x.book.elk.far == 210 and x.book.hare.n == 4 and x.gp.size() == 2, "two devices together: %s" % x)
	ok(x.earned == y.earned and x.paid == y.paid and x.book == y.book, "whichever comes first")
	ok(Progress.merge(x, x).earned == x.earned and Progress.merge(x, a).paid.size() == 2, "again changes nothing")
	# junk in a save is thrown out
	var j := Progress.clean({"earned": "x", "paid": {"rf:r999": 5, "g:camo:9": 1}, "region": "africa", "rifle": "r416", "book": {"dragon": {"n": 1}}, "gp": ["nowhere:3"], "did": 4})
	ok(j.earned == 0 and j.paid.is_empty() and j.region == "north_america" and j.rifle == "r22" and j.book.is_empty() and j.gp.is_empty(), "junk is dropped: %s" % j)
