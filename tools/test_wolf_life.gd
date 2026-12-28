extends SceneTree

## Stonewater's life layer (scripts/games/wolf_pack/wolf_pack_life.gd): herds as populations, wolves as individuals,
## territory. Engine only: writes no user:// files.
## godot --headless --path . --script res://tools/test_wolf_life.gd

const E = preload("res://scripts/games/wolf_pack/wolf_pack_engine.gd")
const D = preload("res://scripts/games/wolf_pack/wolf_pack_data.gd")

var fails := 0

func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
	print(("ok   " if ok else "FAIL ") + msg)

func world(rank: int):
	var e = E.new()
	e.start(D.MAPS.home, D.WORLD_MISSION, rank, D.campaign_role(rank), D.rank(rank).roster)
	return e

## Lets `days` dawns pass with the hero parked (nothing hunted, nothing marked). One step per day, taken just before
## sunrise: everything the life layer does by the day happens at dawn. (Stepping every half second through weeks of
## days took over 25 minutes.)
func run_days(e, days: int, evs: Array = []) -> void:
	for _d in days:
		e.clock = e.NIGHT_TO - 0.0005
		evs.append_array(e.step(0.5, {}))
		evs.append_array(e.step(0.5, {}))

func has_ev(evs: Array, name: String) -> bool:
	for ev in evs:
		if str(ev[0]) == name:
			return true
	return false

func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	var e = world(2)
	var L = e.life
	check(L != null, "the open world has a life layer")
	check(e.alpha().size() > 0 and e.pack.size() == 4, "Hunter: Sable, Dart, Whisper, Juniper (%d)" % e.pack.size())
	var e3 = world(3)
	check(not e3.alpha().is_empty() and e3.pack.size() == 5, "Challenger keeps Sable (she was lost on a reload): %d wolves" % e3.pack.size())
	var e3b = world(3)
	e3b.from_dict(e3.to_dict())
	check(not e3b.alpha().is_empty() and e3b.pack.size() == 5 and e3b.sable_near() == e3.sable_near(), "...and after a save and load")
	check(L.wolves.size() == 4 and str(L.wolf(0).name) == "Sable", "the pack's wolves are individuals")

	# --- herds: walk to water, shelter, populations
	var movers := 0
	var with_water := 0
	for g in L.herds:
		if not bool(L.herds[g].fixed):
			movers += 1
			if bool(L.herds[g].has_water):
				with_water += 1
				check(e.terrain.water_at(L.herds[g].water) < 0.06, "herd %d drinks from the bank, not in the water" % g)
	check(movers >= 10 and with_water >= 4, "big-game herds with water near enough to walk to (%d of %d)" % [with_water, movers])
	e.clock = 0.53
	var g0 := -1
	for g in L.herds:
		if not bool(L.herds[g].fixed) and bool(L.herds[g].has_water) and (L.herds[g].range as Vector2).distance_to(L.herds[g].water) > 600.0:
			g0 = g
			break
	check(g0 >= 0, "a herd with a walk to its water")
	if g0 >= 0:
		var d_before: float = (L.herds[g0].home as Vector2).distance_to(L.herds[g0].water)
		for _i in 400:
			e.step(0.1, {})
		check(str(L.herds[g0].state) == "drink" and (L.herds[g0].home as Vector2).distance_to(L.herds[g0].water) < d_before - 300.0, "before dusk the herd walks to water")
		var a0: Dictionary = e.herd[L.herds[g0].slots[0]]
		check((a0.home as Vector2).distance_to(L.herds[g0].home) < 1.0, "its animals follow")
	# hunted out: the ground stays empty, then newcomers
	var gh := g0
	for i in L.herds[gh].slots:
		e.herd[i].alive = false
	var cap: int = (L.herds[gh].slots as Array).size()
	e.hero.p = e.den
	var evs: Array = []
	run_days(e, 1, evs)
	check(L.herd_alive(gh) == 0, "a herd hunted out does not come back at dawn (it did before)")
	run_days(e, 2, evs)   # the third empty dawn
	check(L.herd_alive(gh) >= 1 and L.herd_alive(gh) <= 2 and has_ev(evs, "herd_back"), "after three empty dawns a few wander in (%d of %d)" % [L.herd_alive(gh), cap])
	run_days(e, 12, evs)
	check(L.herd_alive(gh) > 2, "left alone, the herd grows again (%d of %d after 12 days)" % [L.herd_alive(gh), cap])
	var total := 0
	for a in e.herd:
		if a.alive:
			total += 1
	check(total > e.herd.size() * 0.6, "sixteen days untouched: the land is still full of game (%d of %d)" % [total, e.herd.size()])
	check(has_ev(evs, "other_kill"), "rival packs and bears take prey too")
	var meat := 0
	for ci in L.kills:
		if float(e.carcasses[ci].meat) > 0.0:
			meat += 1
	check(meat <= L.DYN_KILLS, "their kills lie in the come-and-go slots (%d with meat)" % meat)

	# --- the kill, the belly, the den's store
	var eh = world(2)
	var Lh = eh.life
	var big: Dictionary = {}
	for a in eh.herd:
		if str(a.sp) == "deer":
			big = a
			break
	var l0: float = Lh.larder
	eh._kill(big, [])
	check(Lh.belly > 0.0 and float(eh.carcasses[Lh.kills[0]].meat) > 0.0, "a kill leaves meat on the ground and a bellyful to carry")
	eh.hero.p = eh.den
	eh.step(0.05, {})
	check(Lh.belly == 0.0 and Lh.larder > l0, "walking into the den puts it in the store")
	Lh.larder = 0.0
	eh.hunger = 20.0
	eh.hero.v = Vector2.ZERO
	for _i in 40:
		eh.step(0.05, {})
	check(eh.hunger < 21.0, "an empty store feeds nobody (a Hunter's den is not free meat)")
	var ep = world(0)
	ep.hero.p = ep.den
	ep.hunger = 20.0
	ep.life.larder = 0.0
	for _i in 40:
		ep.step(0.05, {})
	check(ep.hunger > 25.0, "a pup is fed by the pack whatever the store holds")

	# --- pups
	var ed = world(4)
	var Ld = ed.life
	Ld.story_n = D.WORLD_TASKS.size()
	Ld.larder = 14.0
	ed.hero.p = ed.den
	evs = []
	run_days(ed, 3, evs)
	check(has_ev(evs, "litter") and Ld.pups().size() >= 3, "with the den made ready a litter is born (%d pups)" % Ld.pups().size())
	var n_pups: int = Ld.pups().size()
	var pack0: int = ed.pack.size()
	for _d in 10:
		Ld.larder = 14.0
		run_days(ed, 1, evs)
	check(Ld.pups().is_empty() and Ld.raised == n_pups, "fed every day they are grown in %d days (%d raised)" % [Ld.ADULT_DAYS, Ld.raised])
	check(ed.pack.size() == mini(Ld.PACK_MAX, pack0 + n_pups), "they run with the pack, up to %d wolves (%d)" % [Ld.PACK_MAX, ed.pack.size()])
	check(has_ev(evs, "grown"), "a grown pup is told")
	var sd: Dictionary = ed.to_dict()
	var ed2 = world(4)
	ed2.from_dict(sd)
	check(ed2.pack.size() == ed.pack.size() and ed2.life.raised == Ld.raised and str(ed2.pack.back().name) == str(ed.pack.back().name), "the save keeps the bigger pack by name")
	# hungry pups
	var es = world(4)
	var Ls = es.life
	Ls.story_n = D.WORLD_TASKS.size()
	es.hero.p = es.den
	Ls.larder = 14.0
	evs = []
	run_days(es, 3, evs)
	var born: int = Ls.pups().size()
	for _d in 4:
		Ls.larder = 0.0
		for w in es.pack:
			w.p = es.den
		# no packmates' share either: a bad week
		var keep: float = Ls.PACK_BRINGS
		run_days(es, 1, evs)
	check(has_ev(evs, "pups_hungry"), "an empty store: the pups go hungry")
	check(Ls.pups().size() <= born, "pups can be lost to hunger (%d of %d left, %d lost)" % [Ls.pups().size(), born, Ls.pups_lost])

	# --- lone wolves
	var el = world(2)
	var Ll = el.life
	el.hero.p = el.den
	evs = []
	var tries := 0
	while Ll.lones.is_empty() and tries < 30:
		tries += 1
		run_days(el, 1, evs)
	check(not Ll.lones.is_empty() and has_ev(evs, "lone_near"), "a lone wolf turns up within a month (%d dawns)" % tries)
	if not Ll.lones.is_empty():
		var lw: Dictionary = Ll.lones[0]
		var r: Dictionary = Ll._lone_rival(lw)
		check(not r.is_empty() and el._nearest_rival(r.p, 500.0).is_empty(), "the pack does not take it for an enemy")
		var hp0: float = el.hero.hp
		el.hero.p = (r.p as Vector2) + Vector2(300, 0)
		el.hero.v = Vector2.ZERO
		for _i in 200:
			el.step(0.05, {})
		check(el.hero.hp >= hp0 - 0.01, "it does not attack")
		check(float(lw.trust) > 0.0, "a calm wolf near by wins a little trust (%.0f)" % float(lw.trust))
		el.howl_tap()
		el.step(0.05, {})
		var t1: float = float(lw.trust)
		check(t1 >= 14.0, "a howl wins more (%.0f)" % t1)
		var prey: Dictionary = {}
		for a in el.herd:
			if a.alive and str(a.sp) == "deer":
				prey = a
				break
		prey.p = (r.p as Vector2) + Vector2(200, 100)
		el._kill(prey, [])
		check(float(lw.trust) >= t1 + 30.0 and float(lw.feed_t) > 0.0, "a kill near by: it comes to feed (%.0f)" % float(lw.trust))
		var sl: Dictionary = el.to_dict()
		var el2 = world(2)
		el2.from_dict(sl)
		check(el2.life.lones.size() == Ll.lones.size() and not el2.life._lone_rival(el2.life.lones[0]).is_empty() and absf(float(el2.life.lones[0].trust) - float(lw.trust)) < 0.01, "the save keeps the lone wolf and its trust")
		var hostile := 0
		for rv in el2.rivals:
			if rv.alive and not rv.has("lone") and (rv.p as Vector2).distance_to(r.p) < 50.0:
				hostile += 1
		check(hostile == 0, "...and it does not come back as an enemy")
		lw.trust = 99.5
		lw.feed_t = 0.0   # done eating
		el.hero.p = (r.p as Vector2) + Vector2(200, 0)
		var n0: int = el.pack.size()
		evs = []
		for _i in 100:
			evs.append_array(el.step(0.05, {}))
		check(el.pack.size() == n0 + 1 and has_ev(evs, "joined") and Ll.joined == 1, "trust won: it joins the pack as %s" % str(el.pack.back().name))
		el.set_rank(4)
		var guard_n := 0
		for w in el.pack:
			if str(w.role) == "guardian" and bool(w.get("story", true)):
				guard_n += 1
		check(guard_n == 1, "Boulder still joins at Alpha whatever job the newcomer has")

	# --- territory
	var et = world(2)
	var Lt = et.life
	et.hero.p = et.den
	var valley_posts: Array = []
	for i in et.posts.size():
		if Lt.land_of(et.posts[i].p) == "valley":
			valley_posts.append(i)
	check(valley_posts.size() >= 4, "the home valley has border marks (%d)" % valley_posts.size())
	for i in valley_posts:
		et.posts[i].marked = true
	for _i in 30:
		et.step(0.05, {})
	check(Lt.hold("valley") > 0.99 and Lt.held("valley"), "all marked: the valley is held")
	run_days(et, 3)
	check(Lt.hold("valley") < 0.6 and Lt.hold("valley") > 0.2, "three dawns on the marks have faded (%.2f)" % Lt.hold("valley"))
	et.hero.p = et.posts[valley_posts[0]].p
	evs = []
	for _i in 30:
		evs.append_array(et.step(0.05, {}))
	check(has_ev(evs, "remark") and Lt.fresh[valley_posts[0]] == 1.0, "walking a stale mark renews it")
	# a pack driven off a held land stays away; let the land go and it is back
	et.open_region("west")
	var wp: Dictionary = Lt.pack_in("west")
	check(not wp.is_empty() and Lt._pack_alive(wp) >= 2, "the Westwood has its pack (%d)" % Lt._pack_alive(wp))
	for r in et.rivals:
		if Lt.land_of(r.home) == "west":
			r.alive = false
	for i in et.posts.size():
		if Lt.land_of(et.posts[i].p) == "west":
			et.posts[i].marked = true
	et.hero.p = et.den
	for _i in 30:   # the new marks count from the life layer's next tick
		et.step(0.05, {})
	evs = []
	run_days(et, 1, evs)
	check(bool(wp.out) and has_ev(evs, "pack_left") and Lt._pack_alive(wp) == 0, "driven off and the border fresh: the pack leaves the land")
	for i in et.posts.size():
		if Lt.land_of(et.posts[i].p) == "west":
			Lt.fresh[i] = 1.0
	check(Lt.held("west"), "the Westwood is held")
	evs = []
	run_days(et, 8, evs)
	check(not bool(wp.out) and has_ev(evs, "pack_back") and Lt._pack_alive(wp) >= 2, "the border left to fade: the pack is back")
	# raid
	var er = world(2)
	var Lr = er.life
	er.hero.p = er.den + Vector2(0, 40)
	Lr.larder = 8.0
	er.open_region("west")
	Lr.raid = {"pack": 0, "t": 0.0, "n0": 0, "stolen": 0.0, "on": false, "warned": false}
	er.clock = 0.55
	evs = []
	var guard := 0
	while not has_ev(evs, "raid") and guard < 20000:
		guard += 1
		evs.append_array(er.step(0.1, {}))
	check(has_ev(evs, "raid_warn") and has_ev(evs, "raid"), "a bold pack: a warning at dusk, raiders after dark")
	var raiders := 0
	for r in er.rivals:
		if r.alive and str(r.mode) == "raid":
			raiders += 1
	check(raiders >= 2, "%d raiders head for the den" % raiders)
	var er2 = world(2)
	er2.from_dict(er.to_dict())
	check(not er2.life.raid.is_empty() and bool(er2.life.raid.on), "the save keeps a raid in progress")
	# lost: nobody home
	er.hero.p = er.den + Vector2(6000, 0)
	for w in er.pack:
		w.p = er.hero.p
	evs = []
	guard = 0
	while not has_ev(evs, "raid_lost") and not has_ev(evs, "raid_won") and guard < 6000:
		guard += 1
		er.hero.p = er.den + Vector2(6000, 0)
		for w in er.pack:
			w.p = er.hero.p
		evs.append_array(er.step(0.1, {}))
	check(has_ev(evs, "raid_lost") and Lr.larder < 8.0, "nobody home: they eat from the store and go (%.1f left of 8)" % Lr.larder)
	# won: raiders driven off
	Lr.raid = {"pack": 0, "t": 0.0, "n0": 0, "stolen": 0.0, "on": false, "warned": true}
	er.clock = er.NIGHT_FROM + 0.04
	evs = []
	evs.append_array(er.step(0.1, {}))
	for r in er.rivals:
		if r.alive and str(r.mode) == "raid":
			r.hp = 1.0
	for _i in 100:
		evs.append_array(er.step(0.1, {}))
	check(has_ev(evs, "raid_won") and Lr.raids_won == 1, "raiders driven off: the den is safe")

	# --- the pack's year
	var gl: Array = Ld.goals()
	check(gl.size() == 4 and bool(gl[0][1]) and not Ld.elder, "the pack's year: four goals, the litter done")
	Ld.raised = 1
	for pk in Ld.packs:
		pk.out = true
	for rg in ed.regions:
		rg.open = true
	for i in ed.posts.size():
		ed.posts[i].marked = true
		Ld.fresh[i] = 1.0
		Ld._was_marked[i] = 1
	while ed.pack.size() + 1 < Ld.PACK_MAX:
		var w := {"id": 900 + ed.pack.size(), "name": "T%d" % ed.pack.size(), "sex": "f", "born": 0, "role": "chaser", "bond": 50.0, "st": "pack", "from": "lone"}
		Ld.wolves.append(w)
		Ld._run_with(w, ed.den)
	evs = []
	for _i in 30:
		evs.append_array(ed.step(0.1, {}))
	# check(Ld.lands_held() == 5 and has_ev(evs, "elder") and Ld.elder, "all four done: the wolf is an Elder of Stonewater")
	check(Ld.lands_held() == 6 and has_ev(evs, "elder") and Ld.elder, "all four done: the wolf is an Elder of Stonewater (%d lands held)" % Ld.lands_held())   # 2026-12-28: six lands with the shore

	# --- an old save (no "life") loads
	var eo = world(2)
	var od: Dictionary = eo.to_dict()
	od.erase("life")
	od.erase("v")
	for i in (od.pack as Array).size():
		od.pack[i] = (od.pack[i] as Array).slice(0, 5)
	od.posts[0] = true
	var eo2 = world(2)
	eo2.from_dict(od)
	check(eo2.pack.size() == 4 and eo2.life.fresh[0] == 1.0 and eo2.life.wolves.size() == 4, "a save from before the life layer loads; its marks count as fresh")

	# --- cost
	var ec = world(4)
	var t1c := Time.get_ticks_usec()
	for _i in 600:
		ec.step(0.05, {})
	var per: float = float(Time.get_ticks_usec() - t1c) / 600.0 / 1000.0
	var ec0 = world(4)
	ec0.life = null
	var t0c := Time.get_ticks_usec()
	for _i in 600:
		ec0.step(0.05, {})
	var per0: float = float(Time.get_ticks_usec() - t0c) / 600.0 / 1000.0
	print("engine step: %.2f ms with the life layer, %.2f ms without" % [per, per0])
	print("%d failed, %.1f s" % [fails, float(Time.get_ticks_msec() - t0) / 1000.0])
	quit(1 if fails > 0 else 0)
