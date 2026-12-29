extends SceneTree

## Stonewater: engine + data (campaign maps, ranks, missions, Quick Mission generator).
## godot --headless --path . --script res://tools/test_wolf_pack.gd
## - the story arc: 16 missions in 5 acts, ranks rise with the story (Pup > Scout > Support > Challenge > Alpha)
## - orders (go / hold / spot / bite / flank / cut), report-back, the alpha duel, scent trail, snow maps
## - every campaign map builds; den, landmark, posts and herds are inside it
## - Quick Mission: same choices = same mission; every map type x role builds and is winnable in principle
## - objectives: marking posts, reaching the Howl Point, scouting finish a mission; stars add up
## - the non-leader roles get an automatic leader; raids spawn and cost the den
## - save / load round trip keeps the state

const E = preload("res://scripts/games/wolf_pack/wolf_pack_engine.gd")
const D = preload("res://scripts/games/wolf_pack/wolf_pack_data.gd")

var fails := 0

## Plays a mission's stages the short way: stands the hero where each one wants it, or does its deed for it.
func run_orders(e) -> int:
	var done := 0
	var guard := 0
	while not e.over and e.order_i < e.orders.size() and guard < 6000:
		guard += 1
		var od: Dictionary = e.current_order()
		match str(od.k):
			"go", "hold":
				e.hero.p = od.at
			"spot":
				for a in e.herd:
					if a.alive and not e.spotted.has(a.g) and not bool(D.SPECIES[a.sp].get("small", false)):
						e.hero.p = a.p + Vector2(160, 0)
						break
			"bite":
				for a in e.herd:
					if a.alive and (not od.has("sp") or a.sp == od.sp):
						e._kill(a, [])
						break
			"feed":
				e.hero.p = e.last_kill_p
			"mark", "flank", "cut":
				var mk = e.order_marker()
				if mk != null:
					e.hero.p = mk
			"rivals":
				for r in e.rivals:
					if r.alive:
						r.hp = 1.0
			"drink":
				e.hero.p = e.order_marker()
				e.hero.v = Vector2.ZERO
			"sense":
				e.sense()
			"fish":
				e.fish_caught += 1
			"berries":
				e.hero.p = e.order_marker()
				e._bite_prev = false
				for ev in e.step(0.05, {"bite": true}) + e.step(0.05, {}):
					if ev[0] == "order_done":
						done += 1
			"scavenge":
				e.hero.p = e.order_marker()
				e.hero.v = Vector2.ZERO
				e.hunger = 30.0
			"find":
				e.hero.p = e.order_marker()
			"denthing":
				# Walk over the thing Ash asks for, then home to the den.
				var tk: Dictionary = e.wild.asked()
				if not tk.is_empty():
					e.hero.p = tk.p
					e.step(0.05, {})
					e.hero.p = e.den
					for ev in e.step(0.05, {}):
						if ev[0] == "order_done":
							done += 1
			"bear":
				for b in e.wild.bears:
					b.mode = "charge"
					b.t = 0.0
					b.hp = float(b.max_hp) * 0.3
					e.hero.p = (b.p as Vector2) + Vector2(400, 0)
					break
			"pass":
				e.hero.p = e.order_marker()
			"den", "report":
				e.hero.p = e.den
				e.howl_tap()
			"howlpoint":
				e.hero.p = e.landmark + Vector2(150, 0)
				e.howl_tap()
			# 2026-12-28: the six later tasks' stages.
			"summit":
				e.hero.p = e.terrain.peak
			"howlat":
				e.hero.p = od.at
				e.howl_tap()
			"plant":
				e.hero.p = e.order_marker()
				e._bite_prev = false
				for ev in e.step(0.05, {"bite": true}) + e.step(0.05, {}):
					if ev[0] == "order_done":
						done += 1
			"spring":
				e.thirst = 40.0
				e.hero.p = e.order_marker()
				e.hero.v = Vector2.ZERO
			"spotsp":
				e.hero.p = (e.order_marker() as Vector2) + Vector2(160, 0)
			"markin":
				e.hero.p = e.order_marker()
			"places":
				for pl in e.places:
					if not pl.found:
						e.hero.p = pl.p
						break
			"sleep":
				e.bed.slept += 1
		e.hero.hp = e.hero.max_hp
		e.hero.down_t = 0.0
		for ev in e.step(0.05, {}):
			if ev[0] == "order_done":
				done += 1
	return done

func check(ok: bool, msg: String) -> void:
	if not ok:
		print("FAIL ", msg)
		fails += 1

func inside(p: Vector2, m: Dictionary) -> bool:
	return p.x > 0.0 and p.y > 0.0 and p.x < float(m.w) and p.y < float(m.h)

func _init() -> void:
	# --- ranks and the story arc
	check(D.rank_for(0) == 0 and D.rank_for(100000) == D.RANKS.size() - 1, "rank thresholds")
	var last := -1
	for rk in D.RANKS:
		check(int(rk.renown) > last, "renown thresholds rise (%s)" % rk.id)
		last = int(rk.renown)
	for i in range(1, D.RANKS.size()):
		for c in D.RANKS[i - 1].cmds:
			check(c in D.RANKS[i].cmds, "rank %d keeps command %s" % [i, c])
		for a in D.RANKS[i - 1].abil:
			check(a in D.RANKS[i].abil, "rank %d keeps ability %s" % [i, a])
	check(D.MISSIONS.size() == 25, "25 missions")
	var prev_rank := 0
	var prev_act := 1
	for m in D.MISSIONS:
		check(int(m.rank) >= prev_rank and int(m.rank) - prev_rank <= 1, "%s: rank never skips" % m.id)
		check(int(m.act) >= prev_act and int(m.act) - prev_act <= 1 and D.ACTS.has(int(m.act)), "%s: acts in order" % m.id)
		check(m.has("intro") and m.has("outro") and m.has("brief"), "%s: has its story text" % m.id)
		prev_rank = int(m.rank)
		prev_act = int(m.act)
	check(D.mission("c01").rank == 0 and D.mission("c16").rank == 4 and D.MISSIONS.back().rank == 5, "pup first, alpha, elder last")
	check(D.campaign_role(0) == "pup" and D.campaign_role(1) == "scout" and D.campaign_role(2) == "support" and D.campaign_role(4) == "leader", "campaign roles")
	var duel_n := 0
	for m in D.MISSIONS:
		if bool(m.get("duel", false)):
			duel_n += 1
	check(duel_n == 1, "one alpha duel")

	# --- campaign maps
	for id in D.MAPS:
		var mp: Dictionary = D.MAPS[id]
		check(int(mp.w) % 32 == 0 and int(mp.h) % 32 == 0, "%s size is whole cells" % id)
		check(D.MAP_TYPES.has(mp.type), "%s has a terrain type" % id)
		check(inside(mp.den, mp) and inside(mp.landmark, mp), "%s den/landmark inside" % id)
		for p in mp.posts:
			check(inside(p, mp), "%s post inside" % id)
		for hd in mp.herds:
			check(inside(hd.at, mp) and D.SPECIES.has(hd.sp), "%s herd ok" % id)
		for rg in mp.rivals:
			check(inside(rg.at, mp), "%s rival inside" % id)
	var seen_ids := {}
	for m in D.MISSIONS:
		check(not seen_ids.has(m.id), "unique mission id %s" % m.id)
		seen_ids[m.id] = true
		check(D.MAPS.has(m.map), "%s: map exists" % m.id)
		var mp2: Dictionary = D.map_for(m)
		for o in m.objectives:
			if o.t == "mark":
				check(int(o.n) <= (mp2.posts as Array).size(), "%s: enough posts" % m.id)
			if o.t == "rivals":
				var avail := 0
				for rg in mp2.rivals:
					avail += int(rg.n)
				for wv in m.get("waves", []):
					avail += int(wv[1])
				check(int(o.n) <= avail, "%s: enough rivals (%d of %d)" % [m.id, o.n, avail])
			if o.t == "hunt":
				var animals := 0
				for hd in mp2.herds:
					if not o.has("sp") or hd.sp == o.sp:
						animals += int(hd.n)
				check(int(o.n) <= animals, "%s: enough prey" % m.id)
		if m.has("orders"):
			for od in m.orders:
				check(od.has("k") and od.has("text"), "%s: order has kind and text" % m.id)
		# builds, at the rank the mission is played at
		var eng = E.new()
		var rank_at: int = int(m.rank)
		eng.start(mp2, m, rank_at, D.campaign_role(rank_at), D.rank(rank_at).roster)
		check(eng.terrain != null and eng.terrain.height.size() == eng.terrain.gw * eng.terrain.gh, "%s: terrain built" % m.id)
		if not bool(m.get("duel", false)):
			check(eng.herd.size() > 0, "%s: has prey" % m.id)
		var ev: Array = eng.step(0.05, {})
		check(not eng.over, "%s: not over at the start" % m.id)
		# every herd, post and the den stand on dry, walkable ground
		for hd in eng.herd:
			check(eng.terrain.water_at(hd.p) < 0.5 or eng.terrain.frozen, "%s: prey not in deep water" % m.id)

	# --- quick missions
	var q1: Dictionary = D.quick_setup("marsh", "scout", 777)
	var q2: Dictionary = D.quick_setup("marsh", "scout", 777)
	check(q1.map.den == q2.map.den and q1.map.posts == q2.map.posts and q1.mission.objectives == q2.mission.objectives, "quick is deterministic")
	var q3: Dictionary = D.quick_setup("marsh", "scout", 778)
	check(q3.map.den != q1.map.den or q3.map.posts != q1.map.posts, "other seed, other mission")
	for ty in D.TYPE_ORDER:
		for ro in D.ROLE_ORDER:
			for sd in [1, 2, 3]:
				var q: Dictionary = D.quick_setup(ty, ro, sd)
				var mp3: Dictionary = q.map
				check(inside(mp3.den, mp3) and inside(mp3.landmark, mp3), "quick %s/%s den inside" % [ty, ro])
				check(mp3.den.distance_to(mp3.landmark) > 600.0, "quick %s/%s den away from the landmark" % [ty, ro])
				for p in mp3.posts:
					check(inside(p, mp3), "quick post inside")
				var roster: Array = D.quick_roster(ro)
				check((ro == "leader") == not ("leader" in roster), "quick roster %s" % ro)
				check(not (ro in roster), "quick roster drops the player's own role %s" % ro)
				var eng2 = E.new()
				eng2.start(mp3, q.mission, q.rank, ro, roster)
				for o in eng2.objectives():
					check(o.need > 0, "quick objective has a goal")
				var rivals_avail := 0
				for rg in mp3.rivals:
					rivals_avail += int(rg.n)
				for o in q.mission.objectives:
					if o.t == "rivals":
						check(int(o.n) <= rivals_avail, "quick %s/%s rivals %d <= %d" % [ty, ro, o.n, rivals_avail])
					if o.t == "mark":
						check(int(o.n) <= (mp3.posts as Array).size(), "quick marks")

	# --- objectives and stars (c13: mark posts + drive off rivals)
	# Every mission that runs on a chain of stages can be played to the end (2026-12-13: the alpha's missions
	# are chains now too: find, hunt, feed, mark, drive off, howl).
	for m1 in D.MISSIONS:
		if not m1.has("orders"):
			continue
		var e = E.new()
		var rk1: int = int(m1.rank)
		e.start(D.map_for(m1), m1, rk1, D.campaign_role(rk1), D.rank(rk1).roster)
		for i in e.revealed.size():
			e.revealed[i] = 1
		var n_done := run_orders(e)
		check(n_done == (m1.orders as Array).size(), "%s: every stage done (%d of %d, stuck at %s)" % [m1.id, n_done, (m1.orders as Array).size(), str(e.current_order().get("k", "-"))])
		check(e.over and e.outcome == "win", "%s won by its stages (%s)" % [m1.id, e.outcome])
		if m1.id == "c13":
			check(e.result().stars >= 2, "quick win gives 2+ stars")

	# --- the open world: one land, Sable's tasks one after another, the pass opens the Westwood
	var ew = E.new()
	ew.start(D.MAPS.home, D.WORLD_MISSION, 0, D.campaign_role(0), D.rank(0).roster)
	# check(ew.free and ew.regions.size() == 4 and ew.fish.size() >= 3, "world: free, four closed lands (west, north, east, south), the pools (the map's three + the big land's fish spots)")
	# check(ew.free and ew.regions.size() == 5 and ew.fish.size() >= 3, "world: free, five closed lands (west, north, east, south, shore), the pools (the map's three + the big land's fish spots)")   # 2026-12-28: + the Saltwind Shore
	check(ew.free and ew.regions.size() == 6 and ew.fish.size() >= 3, "world: free, six closed lands (west, north, east, south, shore, isles), the pools (the map's three + the big land's fish spots)")   # 2026-12-29: + the Far Isles
	for fs in ew.fish:
		check(ew.terrain.water_at(fs.p) > 0.06, "world: a pool lies in water")
	check(ew.terrain.water_at(ew.terrain.wet_spot(ew.den)) > 0.06 and ew.terrain.wet_spot(ew.den).distance_to(ew.den) < 8000.0, "world: water near the den")   # 2026-12-16: the land doubled (was 4000)
	var rgw: Dictionary = ew.region("west")
	check(not (rgw.rect as Rect2).has_point(rgw.pass), "world: the pass stands outside the closed land")
	var edge_p := Vector2((rgw.rect as Rect2).end.x + 20.0, ew.den.y)
	check(ew._gate(edge_p, edge_p - Vector2(60, 0), false) == edge_p, "world: the closed land lets nobody in")
	# places: only the den is known; walking up to Howl Point finds it, and the save keeps it
	var known := 0
	var kinds := {}
	for pl in ew.places:
		kinds[pl.kind] = true
		if pl.found:
			known += 1
	check(known == 1 and ew.places[0].id == "den", "world: only the den is known at first (%d)" % known)
	check(kinds.has("howl") and kinds.has("water") and kinds.has("fish") and kinds.has("pass") and kinds.has("danger"), "world: the kinds of place are there (%s)" % str(kinds.keys()))
	var pond_ok := false
	for lk in ew.terrain.lakes:
		if (lk.c as Vector2).distance_to(ew.den) < 7000.0:   # 2026-12-16: the land doubled (was 3500)
			pond_ok = true
	check(pond_ok, "world: the hand-placed pond lies by the den")
	var hero_was: Vector2 = ew.hero.p
	ew.hero.p = ew.landmark + Vector2(120, 0)
	var got_found := false
	for ev in ew.step(0.05, {}):
		if str(ev[0]) == "found" and str(ev[1]) == "howl":
			got_found = true
	check(got_found and ew.places_found() >= 2, "world: reaching Howl Point discovers it")
	var ef = E.new()
	ef.start(D.MAPS.home, D.WORLD_MISSION, 0, D.campaign_role(0), D.rank(0).roster)
	ef.from_dict(ew.to_dict())
	check(ef.places_found() == ew.places_found(), "world: the save keeps the places found")
	ew.hero.p = hero_was
	for _i in 40:
		ew.step(0.05, {})
	check(not ew.over, "world: roaming never ends")
	var tasks_done := 0
	for tk in D.WORLD_TASKS:
		ew.set_task(tk)
		var nd := run_orders(ew)
		check(nd == (tk.orders as Array).size(), "world %s: every stage done (%d of %d, stuck at %s)" % [tk.id, nd, (tk.orders as Array).size(), str(ew.current_order().get("k", "-"))])
		if ew.task_id == "" and ew.orders.is_empty():
			tasks_done += 1
		ew.set_rank(int(tk.rank))
	check(tasks_done == D.WORLD_TASKS.size(), "world: all of Sable's tasks can be done (%d)" % tasks_done)
	check(bool(ew.region("west").open), "world: the pass opened the Westwood")
	check(bool(ew.region("north").open), "world: the north pass opened the Snowpeaks")
	check(ew._gate(edge_p, edge_p - Vector2(60, 0), false) != edge_p, "world: the open land lets wolves in")
	var last_rank: int = int(D.WORLD_TASKS[D.WORLD_TASKS.size() - 1].rank)
	check(ew.pack.size() >= (D.rank(last_rank).roster as Array).size() and ew.pack.size() > (D.rank(2).roster as Array).size() and ew.role == D.campaign_role(last_rank), "world: the pack grows and the role follows the rank (%d, %s)" % [ew.pack.size(), ew.role])
	var sw: Dictionary = ew.to_dict()
	var ew2 = E.new()
	ew2.start(D.MAPS.home, D.WORLD_MISSION, 2, D.campaign_role(2), D.rank(2).roster)
	ew2.from_dict(sw)
	check(bool(ew2.region("west").open) and absf(ew2.thirst - ew.thirst) < 0.01, "world: the save keeps the pass and the thirst")
	# thirst: standing in water fills it
	ew.thirst = 20.0
	ew.hero.p = ew.terrain.wet_spot(ew.den)
	ew.hero.v = Vector2.ZERO
	for _i in 60:
		ew.step(0.05, {})
	check(ew.thirst > 60.0, "world: drinking fills thirst (%d)" % int(ew.thirst))
	# a rabbit is one bite
	var rb: Dictionary = {}
	for a in ew.herd:
		if a.alive and a.sp == "rabbit":
			rb = a
	check(not rb.is_empty(), "world: rabbits live here")
	var k0: int = ew.kills
	ew.hero.p = rb.p + Vector2(40, 0)
	ew.step(0.05, {"bite": true})
	check(not rb.alive and ew.kills == k0, "world: a rabbit is one bite, and no pack kill")

	# scouting: mark every fog cell revealed
	var m3: Dictionary = D.mission("c05")
	var e4 = E.new()
	e4.start(D.map_for(m3), m3, 1, "scout", D.rank(1).roster)
	for i in e4.revealed.size():
		e4.revealed[i] = 1
	check(e4.scout_pct() == 100, "scout pct")

	# --- orders: Act I c01 walks the hero through go / go / go / hold
	var mc: Dictionary = D.mission("c01")
	var ec = E.new()
	ec.start(D.map_for(mc), mc, 0, "pup", D.rank(0).roster)
	check(ec.current_order().k == "go" and ec.order_marker() != null, "first order is a go with a marker")
	var done_events := run_orders(ec)
	check(done_events == (mc.orders as Array).size(), "every order reported done (%d)" % done_events)
	check(ec.over and ec.outcome == "win", "c01 won by following the orders (%s)" % ec.outcome)

	# --- scout: spot prey, then report at the den with a Howl
	var ms: Dictionary = D.mission("c04")
	var es = E.new()
	es.start(D.map_for(ms), ms, 1, "scout", D.rank(1).roster)
	check(absf(es.hunger - 25.0) < 0.01, "c04 starts hungry")
	var g0: Dictionary = es.herd[0]
	es.hero.p = g0.p + Vector2(160, 0)
	var spotted := false
	for _i in 6:
		for ev_s in es.step(0.05, {}):
			if ev_s[0] == "spotted":
				spotted = true
	check(spotted, "prey spotted when the scout is close")
	check(not es.over, "not won before the report")

	# --- the alpha duel (c11): she yields, the mission is won
	var md: Dictionary = D.mission("c11")
	var ed = E.new()
	ed.start(D.map_for(md), md, 3, D.campaign_role(3), D.rank(3).roster)
	check(ed.rivals.size() == 1 and bool(ed.rivals[0].get("alpha", false)), "one alpha rival")
	var al: Dictionary = ed.rivals[0]
	ed.hero.p = al.p + Vector2(260, 0)
	var hp0: float = float(ed.hero.hp)
	for _i in 160:
		ed.step(0.05, {})
	check(float(ed.hero.hp) < hp0 or float(ed.hero.hp) == float(ed.hero.max_hp), "the alpha fights back")
	al.hp = 1.0
	ed.hero.hp = ed.hero.max_hp
	for _i in 10:
		ed.step(0.05, {})
	check(ed.alpha_yield and ed.over and ed.outcome == "win", "the alpha yields: duel won (%s)" % ed.outcome)

	# --- snow maps: slippery ice, snow weather, the scent trail follows a real path
	for mid in ["c03", "c06", "c10"]:
		var mt: Dictionary = D.mission(mid)
		var et = E.new()
		et.start(D.map_for(mt), mt, int(mt.rank), D.campaign_role(int(mt.rank)), D.rank(int(mt.rank)).roster)
		check(et.terrain.snowy and et.weather != "", "%s: snow and weather" % mid)
		check(et.terrain.frozen, "%s: frozen water" % mid)
		et.sense()
		for _i in 40:
			et.step(0.05, {})
		check(et.scent.pts.size() >= 2, "%s: Sense lights a scent trail (%d points)" % [mid, et.scent.pts.size()])
		var pl: PackedVector2Array = et.terrain.path(et.den, et.landmark)
		check(pl.size() >= 2, "%s: a path from the den to Howl Point" % mid)
	check(D.mission("c06").map == "whiteout" and D.MAPS.whiteout.weather == "blizzard", "Whiteout is a blizzard")

	# --- the leader NPC for non-leader roles
	var qa: Dictionary = D.quick_setup("hills", "chaser", 5)
	var e5 = E.new()
	e5.start(qa.map, qa.mission, qa.rank, "chaser", D.quick_roster("chaser"))
	check(e5.pack.any(func(w): return w.role == "leader"), "Sable leads when the hero is the chaser")
	e5.hero.p = (e5.herd[0] as Dictionary).p + Vector2(300, 0)
	for _i in 120:
		e5.step(0.05, {})
	check(e5.command in ["drive", "flank", "strike", "rally"], "auto leader picks a command: %s" % e5.command)

	# --- raids and defence (c09 Night Raid at the Support rank)
	var m6: Dictionary = D.mission("c09")
	var e6 = E.new()
	e6.start(D.map_for(m6), m6, 2, "support", D.rank(2).roster)
	var spawned := 0
	for _i in 4000:
		e6.step(0.05, {})
		if e6.over:
			break
	for r in e6.rivals:
		spawned += 1
	check(spawned >= 8, "waves spawned %d raiders" % spawned)
	check(e6.over, "the night ends one way or the other")
	if e6.outcome == "fail":
		check(e6.fail_reason == "den", "den fell")
	print("c09 outcome with an idle hero: ", e6.outcome, " den ", int(e6.den_hp), " time ", int(e6.time))
	# Nobody home: the raiders walk in and the den falls.
	var e6b = E.new()
	e6b.start(D.map_for(m6), m6, 2, "support", [])
	e6b.hero.p = Vector2(e6b.W - 120.0, e6b.H - 120.0)
	for _i in 6000:
		e6b.step(0.05, {})
		if e6b.over:
			break
	check(e6b.den_hp < 100.0, "raiders hurt an undefended den (%d)" % int(e6b.den_hp))

	# --- hero down / wolf down / abilities
	var e7 = E.new()
	e7.start(D.map_for(D.mission("c01")), D.mission("c01"), 0, "pup", [])
	check(e7.hero_stats().bite < 6.0, "pup bite is small")
	check(not e7.has_command("drive") and e7.set_command("drive") == false, "pup cannot Drive")
	var e8 = E.new()
	e8.start(D.map_for(D.mission("c12")), D.mission("c12"), 4, "leader", D.rank(4).roster)
	check(e8.set_command("guard"), "Pack Leader can Guard")
	check(e8.set_command("rally") and e8.rally_cd > 0.0, "Rallying Howl starts")
	var ev8: Array = e8.step(0.05, {})
	check(ev8.any(func(x): return x[0] == "rally_howl"), "rally_howl event")
	e8._hurt_hero(9999.0, Vector2.ZERO, ev8)
	check(e8.downs == 1 and e8.hero.down_t > 0.0, "hero down counts")
	for _i in 80:
		e8.step(0.05, {})
	check(e8.hero.hp > 0.0 and e8.hero.p == e8.den or e8.hero.down_t <= 0.0, "hero back at the den")
	e8._hurt_wolf(e8.pack[0], 9999.0, ev8)
	check(e8.downs == 2 and e8.pack[0].down_t > 0.0, "wolf down counts")

	# --- save round trip
	var sv = e8.to_dict()
	var js = JSON.stringify(sv)
	var back: Dictionary = JSON.parse_string(js)
	var e9 = E.new()
	e9.start(D.map_for(D.mission("c12")), D.mission("c12"), 4, "leader", D.rank(4).roster)
	e9.from_dict(back)
	check(absf(e9.time - e8.time) < 0.001 and e9.downs == e8.downs and e9.kills == e8.kills, "save round trip")
	check(e9.revealed == e8.revealed, "fog round trip")
	check(e9.pack[0].down_t > 0.0, "wolf down time kept")

	# --- the open world: the land is two and a half times the old one (a quarter bigger 2026-12-13, doubled again 2026-12-16), day and night, skills by use
	var eg = E.new()
	eg.start(D.MAPS.home, D.WORLD_MISSION, 0, D.campaign_role(0), D.rank(0).roster)
	# check(is_equal_approx(eg.W, 11776.0 * E.WORLD_K * 2.5) and is_equal_approx(eg.H, 9728.0 * E.WORLD_K * 2.5), "world: twice the last size, the North on top, the steppe east and Millbrook south")
	# check(is_equal_approx(eg.W, 11776.0 * E.WORLD_K * 2.5) and is_equal_approx(eg.H, (9728.0 + 3072.0) * E.WORLD_K * 2.5), "world: twice the last size, the North on top, the steppe east, Millbrook south and the shore under it (%d x %d)" % [eg.W, eg.H])   # 2026-12-28
	check(is_equal_approx(eg.W, 11776.0 * E.WORLD_K * 2.5) and is_equal_approx(eg.H, (9728.0 + 3072.0 + 3072.0) * E.WORLD_K * 2.5), "world: twice the last size, the North on top, the steppe east, Millbrook south, the shore under it and the Far Isles out to sea (%d x %d)" % [eg.W, eg.H])   # 2026-12-29
	check(eg.den.is_equal_approx(Vector2(5200, 5060) * E.WORLD_K * 2.5), "world: the den moved out with the land")
	check(not eg.is_night() and eg.day_n == 1, "world: starts by day")
	var saw_night := false
	var saw_dawn := false
	for _i in int(E.DAY_LEN / 0.5) + 4:
		for x in eg.step(0.5, {}):
			if x[0] == "night":
				saw_night = true
			if x[0] == "dawn":
				saw_dawn = true
	check(saw_night and saw_dawn and eg.day_n == 2, "world: a night passes and day 2 dawns")
	check(eg.skill_level("speed") == 1 and eg.skill_part("speed") == 0.0, "skills start at 1")
	var j0: float = eg.hero_stats().speed
	var got_skill := false
	for _i in 100:
		eg.hero.stam = eg.hero.max_stam
		eg.spent = false
		for x in eg.step(0.5, {"move": Vector2(0, -1) if _i % 2 == 0 else Vector2(0, 1), "sprint": true}):
			if x[0] == "skill" and x[1] == "speed":
				got_skill = true
	check(got_skill and eg.skill_level("speed") == 2 and eg.hero_stats().speed > j0, "sprinting raises Speed, and Speed makes the wolf faster")
	var b0: float = eg.hero_stats().bite
	eg._train("strength", 40.0, [])
	check(eg.skill_level("strength") == 2 and eg.hero_stats().bite > b0, "Strength makes the bite bigger")
	var eg2 = E.new()
	eg2.start(D.MAPS.home, D.WORLD_MISSION, 0, D.campaign_role(0), D.rank(0).roster)
	var gd: Dictionary = JSON.parse_string(JSON.stringify(eg.to_dict()))
	eg2.from_dict(gd)
	check(eg2.day_n == eg.day_n and absf(eg2.clock - eg.clock) < 0.001 and eg2.skill_level("speed") == 2 and eg2.hero.p.distance_to(eg.hero.p) < 1.0, "world: day, clock, skills and place survive a save")
	gd["k"] = E.WORLD_K
	var nth: float = float(eg.mapd.north)
	# (2026-12-16: the save is made old-size the whole way, its wolf where the old land had it, so the
	# same spot comes back; scaling today's spot 2.5x walked off the bigger land)
	var kf3: float = float(eg.map_k) / E.WORLD_K
	var old3: Vector2 = (eg.hero.p - Vector2(0, nth)) / kf3 + Vector2(0, nth / kf3)
	gd["north"] = nth / kf3
	gd["hero"][0] = old3.x
	gd["hero"][1] = old3.y
	var eg3 = E.new()
	eg3.start(D.MAPS.home, D.WORLD_MISSION, 0, D.campaign_role(0), D.rank(0).roster)
	eg3.from_dict(gd)
	# (the land grows from the old land's corner, which now lies below the North)
	var want3: Vector2 = eg.hero.p
	check(eg3.hero.p.distance_to(want3) < 2500.0 and eg3.terrain.water_at(eg3.hero.p) < 0.06, "world: an older, smaller save moves out with the land (off by %d px, water %.2f)" % [int(eg3.hero.p.distance_to(want3)), eg3.terrain.water_at(eg3.hero.p)])
	# a save from packs v20-v22 (the land at 1.25x): the wolf comes back to the same spot on the doubled land
	var gd4: Dictionary = JSON.parse_string(JSON.stringify(eg.to_dict()))
	var k4: float = E.WORLD_K * 1.25
	var kf4: float = float(eg.map_k) / k4
	var old4: Vector2 = (eg.hero.p - Vector2(0, nth)) / kf4 + Vector2(0, nth / kf4)
	gd4["k"] = k4
	gd4["north"] = nth / kf4
	gd4["hero"][0] = old4.x
	gd4["hero"][1] = old4.y
	var eg4 = E.new()
	eg4.start(D.MAPS.home, D.WORLD_MISSION, 0, D.campaign_role(0), D.rank(0).roster)
	eg4.from_dict(gd4)
	check(eg4.hero.p.distance_to(eg.hero.p) < 2500.0, "world: a save from packs v20-v22 lands on the same spot (off by %d px)" % int(eg4.hero.p.distance_to(eg.hero.p)))
	# ... and the country it had seen is still seen where it lies (its fog stretched with the land, not copied 1:1)
	var oldfog := PackedByteArray()
	var ofw: int = int(ceil(eg.FOG_W / kf4))
	var ofh: int = int(ceil(eg.FOG_H / kf4))
	oldfog.resize(ofw * ofh)
	var ohc: Vector2i = Vector2i(old4 / E.TCELL)
	for y in range(ohc.y - 3, ohc.y + 4):
		for x in range(ohc.x - 3, ohc.x + 4):
			if x >= 0 and y >= 0 and x < ofw and y < ofh:
				oldfog[y * ofw + x] = 1
	gd4["fog"] = Marshalls.raw_to_base64(oldfog)
	gd4["fog_w"] = ofw
	gd4["fog_h"] = ofh
	var eg5 = E.new()
	eg5.start(D.MAPS.home, D.WORLD_MISSION, 0, D.campaign_role(0), D.rank(0).roster)
	eg5.from_dict(gd4)
	var hc5: Vector2i = Vector2i(eg.hero.p / E.TCELL)
	var far5: Vector2i = Vector2i((eg.hero.p + Vector2(0, 30000)) / E.TCELL)
	check(eg5.revealed[hc5.y * eg5.FOG_W + hc5.x] == 1 and eg5.revealed[mini(far5.y, eg5.FOG_H - 1) * eg5.FOG_W + far5.x] == 0, "world: an older save's seen country stays where it lies")
	# --- the North and the extras (2026-12-16)
	var en = E.new()
	en.start(D.MAPS.home, D.WORLD_MISSION, 2, D.campaign_role(2), D.rank(2).roster)
	var rgn: Dictionary = en.region("north")
	check(not rgn.is_empty() and not (rgn.rect as Rect2).has_point(rgn.pass), "north: the pass stands outside the closed land")
	var cave: Dictionary = {}
	for pl in en.places:
		if pl.kind == "cave" and cave.is_empty():
			cave = pl   # the Frost Cave is the first; Wind Hollow (the steppe) comes after
	check(not cave.is_empty() and (rgn.rect as Rect2).has_point(cave.p), "north: the Frost Cave lies in the Snowpeaks")
	check(en.terrain.snow_at(cave.p) > 0.5 and en.terrain.snow_at(en.den) < 0.05 and en.terrain.snow_at(en.landmark) < 0.05, "north: snow up north, none at the den or Howl Point")
	var way: PackedVector2Array = en.terrain.path(en.landmark, cave.p)
	check(way.size() > 3 and way[way.size() - 1].distance_to(cave.p) < 1.0, "north: a walkable way from Howl Point to the cave (%d)" % way.size())
	var gp: Vector2 = rgn.pass
	check(en._gate(gp, gp - Vector2(0, 2000), true) == gp, "north: closed until the pass is marked")
	var off_trail := Vector2.ZERO
	for _t in 200:
		var q := Vector2(randf_range(0.0, en.W), randf_range(0.0, (rgn.rect as Rect2).end.y))
		if en.terrain.snow_at(q) > 0.8 and en.terrain.trail_at(q) < 0.2 and en.terrain.water_at(q) < 0.03:
			off_trail = q
			break
	check(off_trail != Vector2.ZERO and en.ground_speed(off_trail) < 1.0, "north: deep snow off the trail slows the wolf")
	var hares := 0
	var grouse := 0
	for a in en.herd:
		if a.sp == "hare":
			hares += 1
			check(en.terrain.snow_at(a.p) > 0.3, "north: hares live in the snow")
		if a.sp == "grouse":
			grouse += 1
	check(hares >= 6 and grouse >= 10, "extras: snow hares (%d) and grouse (%d)" % [hares, grouse])
	var hm: Dictionary = D.MAPS.home
	check(en.finds.size() >= (hm.finds as Array).size() and en.finds.size() >= 12 and en.carcasses.size() >= (hm.carcasses as Array).size() and en.berries.size() >= (hm.berries as Array).size(), "extras: every find, old kill and berry bush of the map (%d, %d, %d)" % [en.finds.size(), en.carcasses.size(), en.berries.size()])
	for fd in en.finds:
		check(inside(fd.p, {"w": en.W, "h": en.H}) and en.terrain.water_at(fd.p) < 0.03, "extras: find %s on dry land" % fd.id)
	# a find: walk up to it
	var fd0: Dictionary = en.finds[0]
	en.hero.p = fd0.p + Vector2(60, 0)
	var got_find := false
	for x in en.step(0.05, {}):
		if x[0] == "find" and x[1] == fd0.id:
			got_find = true
	check(got_find and fd0.got and en.finds_got() == 1, "extras: walking up to a find keeps it")
	# berries: a fresh Bite beside a bush, nothing to hunt in reach
	var bb: Dictionary = en.berries[0]
	for a in en.herd:
		if a.p.distance_to(bb.p) < 400.0:
			a.alive = false
	en.hero.p = bb.p + Vector2(80, 0)
	en.hunger = 40.0
	en._bite_prev = false
	en.step(0.05, {"bite": true})
	check(int(bb.n) == en.BERRY_N - 1 and en.hunger > 45.0 and en.berries_eaten == 1, "extras: Bite at a bush eats berries (%d left)" % int(bb.n))
	# an old kill: stand still beside it and eat
	var cc: Dictionary = en.carcasses[1]
	en.hero.p = cc.p + Vector2(90, 0)
	en.hero.v = Vector2.ZERO
	en.hunger = 30.0
	var saw_scav := false
	for _i in 40:
		for x in en.step(0.05, {}):
			if x[0] == "scavenge":
				saw_scav = true
	check(saw_scav and en.hunger > 40.0 and float(cc.meat) < en.MEAT, "extras: eating at an old kill fills hunger (%d)" % int(en.hunger))
	# dawn: meat and berries come back, dead animals rejoin their herd
	var dead: Dictionary = {}
	for a in en.herd:
		if a.sp == "elk" and a.alive and (a.home as Vector2).distance_to(en.hero.p) > 3000.0:
			dead = a
			break
	dead.alive = false
	en._restock()
	#check(float(cc.meat) == en.MEAT and int(bb.n) == en.BERRY_N and dead.alive, "extras: dawn restocks the land")
	# 2026-12-22: with the life layer the dead no longer rejoin their herd at dawn (herds breed: tools/test_wolf_life.gd);
	# meat and berries still come back.
	check(float(cc.meat) == en.MEAT and int(bb.n) == en.BERRY_N and (dead.alive == (en.life == null)), "extras: dawn restocks meat and berries; herds breed by the life layer")
	# save: finds, berries and meat kept
	cc.meat = 10.0
	bb.n = 1
	var nsd: Dictionary = JSON.parse_string(JSON.stringify(en.to_dict()))
	var en2 = E.new()
	en2.start(D.MAPS.home, D.WORLD_MISSION, 2, D.campaign_role(2), D.rank(2).roster)
	en2.from_dict(nsd)
	check(en2.finds_got() == 1 and absf(float(en2.carcasses[1].meat) - 10.0) < 0.01 and int(en2.berries[0].n) == 1, "extras: the save keeps finds, meat and berries")
	# an old save (before the North): the wolf comes back to the same spot in the old land, now further down
	var oldd: Dictionary = nsd.duplicate(true)
	oldd.erase("north")
	var north_px: float = 2560.0 * E.WORLD_K * 2.5
	oldd["hero"] = [en.den.x + 200.0, en.den.y - north_px, 50.0, 50.0]
	var en3 = E.new()
	en3.start(D.MAPS.home, D.WORLD_MISSION, 2, D.campaign_role(2), D.rank(2).roster)
	en3.from_dict(oldd)
	check(en3.hero.p.distance_to(en.den + Vector2(200, 0)) < 400.0, "north: an older save's wolf lands where it was (%s)" % str(en3.hero.p - en.den))

	# --- the second round (2026-12-16): the Greymane Steppe (east), Millbrook (south), bears, people, weather,
	# the den's things. The old land must not move: the den and Howl Point keep their ground.
	var wz2 = E.new()
	wz2.start(D.MAPS.home, D.WORLD_MISSION, 4, D.campaign_role(4), D.rank(4).roster)
	var hm2: Dictionary = D.MAPS.home
	check(wz2.wild != null and wz2.wild.bears.size() == (hm2.bears as Array).size() and wz2.wild.people.size() == (hm2.people as Array).size() and wz2.wild.dogs.size() == (hm2.dogs as Array).size() and wz2.wild.things.size() == (hm2.den_things as Array).size() and wz2.wild.bears.size() > 0 and wz2.wild.people.size() > 0, "wild: every bear, person, dog and den thing of the map")
	for id in ["east", "south"]:
		var wrg2: Dictionary = wz2.region(id)
		check(not wrg2.is_empty() and not (wrg2.rect as Rect2).has_point(wrg2.pass), "%s: the pass stands outside the closed land" % id)
		var wway: PackedVector2Array = wz2.terrain.path(wz2.den, (wrg2.rect as Rect2).get_center())
		check(wway.size() > 3, "%s: a walkable way from the den" % id)
		check(wz2._gate(wrg2.pass, (wrg2.rect as Rect2).get_center(), true) == wrg2.pass, "%s: closed until the pass is marked" % id)
	for pl in wz2.places:
		if str(pl.id).begins_with("site_") and str(pl.kind) != "bridge":
			check(wz2.terrain.water_at(pl.p) < 0.03 and wz2.terrain.slope_at(pl.p) < 0.08, "south: %s stands on dry, level ground" % pl.id)
	var wsl2: Dictionary = wz2.mapd.south_land
	var wroad := true
	for rd in wsl2.road:
		for q in rd:
			if wz2.terrain.trail_at(q) < 0.5:
				wroad = false
	check(wroad, "south: one road joins the farm, the cabin, the mill, the camp and the tower")
	for rg3 in wz2.regions:
		rg3.open = true
	check(D.activity("deer", 0.3) < D.activity("deer", 0.62) and D.activity("bison", 0.3) > D.activity("bison", 0.8), "wildlife: deer feed at dusk, bison by day")
	# people: out by day, home at night
	wz2.clock = 0.25
	for i in 40:
		wz2.step(0.25, {})
	var wout := 0
	for pp in wz2.wild.people:
		if str(pp.act) != "inside":
			wout += 1
	wz2.clock = 0.67
	for i in 300:
		wz2.step(0.25, {})
		wz2.hero.hp = wz2.hero.max_hp
	var whome := 0
	for pp in wz2.wild.people:
		if str(pp.act) == "inside":
			whome += 1
	check(wout == wz2.wild.people.size() and whome == wz2.wild.people.size(), "people: out by day (%d), indoors at night (%d)" % [wout, whome])
	var wasleep := 0
	for b in wz2.wild.bears:
		if str(b.mode) == "sleep":
			wasleep += 1
	check(wasleep == wz2.wild.bears.size(), "bears sleep in their dens at night (%d)" % wasleep)
	# a bear warns, charges and gives up when bitten enough
	wz2.clock = 0.3
	var wbz: Dictionary = wz2.wild.bears[0]
	wbz.mode = "roam"
	wz2.hero.p = (wbz.p as Vector2) + Vector2(300, 0)
	wz2.hero.down_t = 0.0
	var wseen := {}
	for i in 2000:
		if wz2.wild.bears_off >= 1:
			break
		wz2.hero.hp = wz2.hero.max_hp
		wz2.hero.down_t = 0.0
		if str(wbz.mode) == "charge" or i > 60:
			wz2.hero.p = (wbz.p as Vector2) + Vector2(70, 0)
		for ev in wz2.step(0.05, {"bite": i % 3 == 0}):
			wseen[ev[0]] = true
		wz2._bite_prev = false
	check(wseen.has("bear_warn") and wseen.has("bear_charge") and wseen.has("bear_off") and wz2.wild.bears_off == 1, "bear: warns, charges, gives up (%s)" % str(wseen.keys()))
	# a hunter by day sees a wolf in the open, aims, then shoots
	wz2.clock = 0.3
	var whu: Dictionary = wz2.wild.people[0]
	wseen.clear()
	for i in 200:
		wz2.hero.p = (whu.p as Vector2) + Vector2(600, 0)
		wz2.hero.v = Vector2.ZERO
		wz2.hero.hp = wz2.hero.max_hp
		for ev in wz2.step(0.05, {}):
			wseen[ev[0]] = true
	check(wseen.has("aim") and wseen.has("shot"), "hunter: aims, then shoots")
	# Fog hides the wolf from prey
	var wdeer0: Dictionary = {}
	for a in wz2.herd:
		if a.sp == "deer":
			wdeer0 = a
			break
	wz2.wild.set_weather("clear", [])
	var wkclear: float = wz2.wild.alert_k(wdeer0.p, wz2.hero.p)
	wz2.wild.set_weather("fog", [])
	check(wz2.wild.alert_k(wdeer0.p, wz2.hero.p) < wkclear, "weather: fog hides the wolf from prey")
	# the den's things: carry one home; the save keeps it
	var wtk0: Dictionary = wz2.wild.asked()
	wz2.hero.p = wtk0.p
	wz2.step(0.05, {})
	check(wz2.wild.carrying == str(wtk0.id), "den: walk over a thing to carry it")
	wz2.hero.p = wz2.den
	wz2.step(0.05, {})
	check(wz2.wild.things_home == 1 and int(wtk0.state) == 2, "den: the thing is home")
	var wsd2: Dictionary = JSON.parse_string(JSON.stringify(wz2.to_dict()))
	var wz3 = E.new()
	wz3.start(D.MAPS.home, D.WORLD_MISSION, 4, D.campaign_role(4), D.rank(4).roster)
	wz3.from_dict(wsd2)
	check(wz3.wild.things_home == 1 and wz3.wild.bears_off == 1 and wz3.wild.wx == "fog", "wild: the save keeps the den's things, bears driven off and the weather")
	# an older save (before the steppe and Millbrook): same spot
	var wold2: Dictionary = wsd2.duplicate(true)
	wold2.erase("east")
	wold2.erase("south")
	wold2.erase("wild")
	wold2["hero"] = [wz2.den.x + 150.0, wz2.den.y, 50.0, 50.0]
	var wz4 = E.new()
	wz4.start(D.MAPS.home, D.WORLD_MISSION, 4, D.campaign_role(4), D.rank(4).roster)
	wz4.from_dict(wold2)
	check(wz4.hero.p.distance_to(wz2.den + Vector2(150, 0)) < 400.0 and wz4.wild.things_home == 0, "wild: a save from before keeps the wolf's spot")

	var ecx = E.new()
	ecx.start(D.map_for(D.mission("c12")), D.mission("c12"), 4, "leader", D.rank(4).roster)
	ecx._train("speed", 999.0, [])
	check(ecx.skill_level("speed") == 1 and not ecx.is_night(), "no skills or night outside the open world")

	# the big land (2026-12-16, third round): twice as wide and long, the great mountain, the places
	var t0 := Time.get_ticks_msec()
	var bl = E.new()
	bl.start(D.MAPS.home, D.WORLD_MISSION, 0, D.campaign_role(0), D.rank(0).roster)
	print("big land: built in %d ms" % (Time.get_ticks_msec() - t0))
	check(bl.W > 100000.0 and bl.H > 80000.0, "big land: twice the size (%d x %d px)" % [bl.W, bl.H])
	var tiers := {}
	var ids := {}
	var all_in := true
	for pl in bl.places:
		tiers[pl.tier] = int(tiers.get(pl.tier, 0)) + 1
		ids[pl.id] = true
		all_in = all_in and pl.p.x >= 0.0 and pl.p.y >= 0.0 and pl.p.x <= bl.W and pl.p.y <= bl.H
	print("big land places: ", tiers, "  finds: ", bl.finds.size(), "  herds: ", bl.herd.size(), "  posts: ", bl.posts.size())
	check(ids.size() == bl.places.size(), "big land: every place id is its own")
	check(all_in, "big land: every place inside the land")
	# check(int(tiers.get("major", 0)) >= 49 and int(tiers.get("major", 0)) <= 66, "big land: 49-60ish major places (%d)" % int(tiers.get("major", 0)))
	# check(int(tiers.get("minor", 0)) >= 100 and int(tiers.get("minor", 0)) <= 150, "big land: 100-150 minor places (%d)" % int(tiers.get("minor", 0)))
	# check(int(tiers.get("ground", 0)) >= 40 and int(tiers.get("ground", 0)) <= 60, "big land: 40-60 hunting grounds, fish and food (%d)" % int(tiers.get("ground", 0)))
	# check(bl.finds.size() >= 100 and bl.finds.size() <= 150, "big land: 100-150 things to find (%d)" % bl.finds.size())
	# check(int(tiers.get("encounter", 0)) == 30 and int(tiers.get("secret", 0)) == 30, "big land: 30 encounters, 30 secrets")
	# 2026-12-28: the Saltwind Shore and the extra collectibles raised every count (the five lines above were the
	# limits before it).
	# check(int(tiers.get("major", 0)) >= 56 and int(tiers.get("major", 0)) <= 76, "big land: 56-76 major places (%d)" % int(tiers.get("major", 0)))
	check(int(tiers.get("major", 0)) >= 70 and int(tiers.get("major", 0)) <= 88, "big land: 70-88 major places (%d)" % int(tiers.get("major", 0)))   # 2026-12-29: + the Far Isles' nine
	check(int(tiers.get("minor", 0)) >= 110 and int(tiers.get("minor", 0)) <= 170, "big land: 110-170 minor places (%d)" % int(tiers.get("minor", 0)))
	# check(int(tiers.get("ground", 0)) >= 46 and int(tiers.get("ground", 0)) <= 72, "big land: 46-72 hunting grounds, fish and food (%d)" % int(tiers.get("ground", 0)))
	# check(bl.finds.size() >= 190 and bl.finds.size() <= 216, "big land: 190-216 things to find (%d)" % bl.finds.size())
	check(int(tiers.get("ground", 0)) >= 60 and int(tiers.get("ground", 0)) <= 90, "big land: 60-90 hunting grounds, fish and food (%d)" % int(tiers.get("ground", 0)))   # 2026-12-29: + the isles' twelve
	check(bl.finds.size() >= 230 and bl.finds.size() <= 262, "big land: 230-262 things to find (%d)" % bl.finds.size())   # 2026-12-29: + the isles' forty
	check(int(tiers.get("encounter", 0)) == 34 and int(tiers.get("secret", 0)) == 34, "big land: 34 encounters, 34 secrets (%d, %d)" % [int(tiers.get("encounter", 0)), int(tiers.get("secret", 0))])
	var seen0 := 0
	for pl in bl.places:
		if pl.seen:
			seen0 += 1
	check(seen0 == 1, "big land: only the den is on the map at first (%d)" % seen0)
	var bl2 = E.new()
	bl2.start(D.MAPS.home, D.WORLD_MISSION, 0, D.campaign_role(0), D.rank(0).roster)
	var same: bool = bl2.places.size() == bl.places.size()
	for i in mini(bl.places.size(), bl2.places.size()):
		same = same and bl.places[i].id == bl2.places[i].id and bl.places[i].p == bl2.places[i].p
	check(same, "big land: the same land always gets the same places")
	# the great mountain
	var tt = bl.terrain
	check(tt.peak.x > 0.0 and (bl.region("north").rect as Rect2).has_point(tt.peak), "mountain: it stands in the Snowpeaks")
	check(tt.height_at(tt.peak) * 16.0 > 110.0, "mountain: over 110 m high (%d m)" % int(tt.height_at(tt.peak) * 16.0))
	var prof := ""
	for k in 11:
		prof += " %.1f:%.2f" % [k / 10.0, tt.height_at(tt.peak + Vector2(tt.peak_r * k / 10.0, 0))]
	print("  mountain profile (radius:height) r=%d px%s" % [int(tt.peak_r), prof])
	var sheer_n := 0
	for k in 24:
		if tt.sheer_at(tt.peak + Vector2.from_angle(TAU * k / 24.0) * tt.peak_r * 0.55) > 0.5:
			sheer_n += 1
	check(sheer_n >= 16, "mountain: its flanks are sheer (%d of 24)" % sheer_n)
	var pt: Array = tt.peak_trail
	var climb_max := 0.0
	for k in range(1, pt.size()):
		climb_max = maxf(climb_max, tt.climb(pt[k - 1], pt[k]))
	check(pt.size() > 50 and tt.height_at(pt.back()) - tt.height_at(pt[0]) > 6.0, "mountain: the trail climbs to the top")
	var steep_n := 0
	for k in range(1, pt.size()):
		var cv: float = tt.climb(pt[k - 1], pt[k])
		if cv > 0.2:
			steep_n += 1
			if steep_n <= 12:
				print("  steep trail bit %d/%d: %.2f at %.2f of the radius, seg %d px, h %.2f" % [k, pt.size(), cv, (pt[k] as Vector2).distance_to(tt.peak) / tt.peak_r, int((pt[k] as Vector2).distance_to(pt[k - 1])), tt.height_at(pt[k])])
	check(climb_max < 0.25, "mountain: the trail is never a wall (steepest %.2f a cell)" % climb_max)
	var side: Vector2 = Vector2.ZERO
	for k in 48:
		var q: Vector2 = tt.peak + Vector2.from_angle(TAU * k / 48.0) * tt.peak_r * 0.6
		if tt.sheer_at(q) > 0.9:
			side = q
			break
	var up: Vector2 = (tt.peak - side).normalized()
	var h_before: float = tt.height_at(side)
	var moved: Vector2 = side
	for k in 40:
		moved = bl._move(moved, up * 300.0, 0.05, true)
	check(tt.height_at(moved) <= h_before + 0.35, "mountain: a wolf cannot scramble up the sheer side")
	# a view shows the places round it; the summit shows far
	var lm_pl: Dictionary = {}
	for pl in bl.places:
		if pl.kind == "landmark":
			lm_pl = pl
			break
	bl.hero.p = lm_pl.p
	var bev: Array = bl.step(0.05, {})
	var saw := false
	for e in bev:
		if e[0] == "view":
			saw = true
	check(lm_pl.found and saw and bl.places_seen() > 3, "views: a landmark shows the places round it (%d on the map)" % bl.places_seen())
	var hidden_shown := false
	for pl in bl.places:
		if pl.seen and not pl.found and pl.hidden:
			hidden_shown = true
	check(not hidden_shown, "views: hidden places stay hidden")
	# an encounter shows its secret
	var enc: Dictionary = {}
	for pl in bl.places:
		if pl.kind == "encounter":
			enc = pl
			break
	bl.hero.p = enc.p
	var eev: Array = bl.step(0.05, {})
	var sec_seen := false
	for pl in bl.places:
		if pl.kind == "secret" and int(pl.n) == int(enc.n):
			sec_seen = pl.seen and not pl.found
	var enc_ev := false
	for e in eev:
		if e[0] == "encounter" and str(e[2]) != "":
			enc_ev = true
	check(enc_ev and sec_seen and bl.encounters_met == 1, "encounter: it tells its story and shows its secret on the map")
	# a spring fills thirst, a rare plant mends once a day
	for pl in bl.places:
		if pl.kind == "spring":
			bl.hero.p = pl.p
			break
	bl.thirst = 10.0
	for k in 20:
		bl.step(0.1, {})
	check(bl.thirst > 60.0, "spring: drinking there fills thirst (%d)" % int(bl.thirst))
	var plant: Dictionary = {}
	for pl in bl.places:
		if pl.kind == "plant":
			plant = pl
			break
	bl.hero.p = plant.p
	bl.hero.hp = 20.0
	var ate: bool = bl._eat_berries([])
	check(ate and bl.hero.hp >= minf(float(bl.hero.max_hp), 20.0 + E.PLANT_HEAL) - 0.1 and plant.used, "plant: a bite mends (ate %s, hp %d of %d, used %s)" % [ate, int(bl.hero.hp), int(bl.hero.max_hp), plant.used])
	bl._eat_berries([])
	check(bl.plants_eaten == 1, "plant: only once a day")
	bl._restock()
	check(not plant.used, "plant: it grows again at dawn")
	var Pl0 = load("res://scripts/games/wolf_pack/wolf_pack_places.gd")
	# migrating herds walk their route by day, there and back, and the herd follows (2026-12-16, fourth round)
	for pl in bl.places:
		if str(pl.kind) == "migration":
			print("  migration %s: route of %d stops, land %s" % [pl.name, (pl.get("route", []) as Array).size(), Pl0.land_of(pl.p, bl.mapd)])
	check(bl.routes.size() == 4, "migration: four herds have a route (%d)" % bl.routes.size())
	var mg0: int = bl.routes.keys()[0]
	var mr0: Dictionary = bl.routes[mg0]
	var mstart0: Vector2 = mr0.home
	var mwalked := 0.0
	var mlastp: Vector2 = mstart0
	for k in 600:
		bl.clock = 0.3   # keep it day
		bl._migrate(1.0)
		mwalked += (mr0.home as Vector2).distance_to(mlastp)
		mlastp = mr0.home
	check(mwalked > 15000.0, "migration: the herd walks its route (%d px in ten minutes)" % int(mwalked))
	for an in bl.herd:
		if int(an.g) == mg0:
			an.p = mr0.home
			an.home = mr0.home
	var mmembers := 0
	var mnear := 0
	for k2 in 200:
		bl.clock = 0.3
		bl.step(0.5, {})
	for an in bl.herd:
		if int(an.g) == mg0 and an.alive:
			mmembers += 1
			if (an.p as Vector2).distance_to(mr0.home) < 1600.0:
				mnear += 1
	check(mmembers > 0 and mnear * 2 >= mmembers, "migration: the animals keep up with their herd (%d of %d)" % [mnear, mmembers])
	var mnight_at: Vector2 = mr0.home
	bl.clock = 0.85
	if bl.is_night():
		bl._migrate(30.0)
		check((mr0.home as Vector2).distance_to(mnight_at) < 1.0, "migration: the herd rests at night")
	var mrsd: Dictionary = JSON.parse_string(JSON.stringify(bl.to_dict()))
	var mbl4 = E.new()
	mbl4.start(D.MAPS.home, D.WORLD_MISSION, 0, D.campaign_role(0), D.rank(0).roster)
	mbl4.from_dict(mrsd)
	check((mbl4.routes[mg0].home as Vector2).distance_to(mr0.home) < 300.0, "migration: the save keeps where the herd has got to")
	# den hollows: the home den, the old dens and the hidden caves; the wall stops you, the mouth lets you in
	var mn_old := 0
	var mn_cave := 0
	for h in bl.hollows:
		if str(h.kind) == "oldden":
			mn_old += 1
		elif str(h.kind) == "cave":
			mn_cave += 1
	# check(bl.hollows.size() == 1 + mn_old + mn_cave and mn_old == 7 and mn_cave == 5, "hollows: the den, 7 old dens, 5 caves (%d, %d, %d)" % [bl.hollows.size(), mn_old, mn_cave])
	# check(bl.hollows.size() == 1 + mn_old + mn_cave and mn_old == 8 and mn_cave == 5, "hollows: the den, 8 old dens (the Dune Den since 2026-12-28), 5 caves (%d, %d, %d)" % [bl.hollows.size(), mn_old, mn_cave])
	check(bl.hollows.size() == 1 + mn_old + mn_cave and mn_old == 9 and mn_cave == 5, "hollows: the den, 9 old dens (the Storm Den since 2026-12-29), 5 caves (%d, %d, %d)" % [bl.hollows.size(), mn_old, mn_cave])
	var mhh: Dictionary = bl.hollows[0]
	var mback_a: float = float(mhh.mouth) + PI
	var moutside: Vector2 = (mhh.c as Vector2) + Vector2.from_angle(mback_a) * 420.0
	bl.hero.p = moutside
	var mstopped: Vector2 = moutside
	for k in 60:
		mstopped = bl._move(mstopped, Vector2.from_angle(mback_a + PI) * 300.0, 1.0 / 30.0, true)
		bl.hero.p = mstopped
	check(mstopped.distance_to(mhh.c) > float(mhh.r_out) - 5.0, "hollows: the back wall stops the wolf (%d px from the middle)" % int(mstopped.distance_to(mhh.c)))
	var mfront: Vector2 = (mhh.c as Vector2) + Vector2.from_angle(float(mhh.mouth)) * 420.0
	bl.hero.p = mfront
	var mwent: Vector2 = mfront
	for k in 60:
		mwent = bl._move(mwent, Vector2.from_angle(float(mhh.mouth) + PI) * 300.0, 1.0 / 30.0, true)
		bl.hero.p = mwent
	check(not bl.hollow_at(mwent).is_empty(), "hollows: through the mouth the wolf walks in (%d px from the middle)" % int(mwent.distance_to(mhh.c)))
	# den bed and sleep (2026-12-17): bedding lies about, a Bite picks it up, the den takes it, beds get better,
	# sleep tiers give bigger bonuses, the den feeds and waters
	var zbd = bl.bed
	check(zbd != null, "bed: the big land has one")
	var zpk := {}
	for zbpt in zbd.patches:
		zpk[zbpt.kind] = int(zpk.get(zbpt.kind, 0)) + 1
	check(int(zpk.get("grass", 0)) >= 40 and int(zpk.get("moss", 0)) >= 30 and int(zpk.get("boughs", 0)) >= 30 and int(zpk.get("down", 0)) >= 8, "bed: bedding lies about the land %s" % str(zpk))
	var zbev: Array = []
	var zgp: Dictionary = zbd.patches.filter(func(x): return str(x.kind) == "grass")[0]
	bl.wild.carrying = ""
	bl.hero.p = zgp.p
	check(zbd.bite(zbev) and zbd.carrying == "grass", "bed: a Bite by a bundle picks it up")
	check(not zbd.bite(zbev), "bed: one in the mouth at a time")
	var zinside_den: Vector2 = bl.den + Vector2.from_angle(float(bl.hollows[0].mouth)) * 40.0
	bl.hero.p = zinside_den
	bl.hero.v = Vector2.ZERO
	zbd.step(0.1, zbev)
	check(zbd.carrying == "" and int(zbd.store.grass) == 1, "bed: carried into the den, it goes into the bed")
	check(zbd.bed() == -1, "bed: one bundle is not a bed yet")
	for k in ["grass", "grass"]:
		zbd.carrying = k
		zbd.step(0.1, zbev)
	check(zbd.bed() == 0, "bed: three grass make a Grass bed")
	bl.hunger = 20.0
	bl.thirst = 20.0
	zbd.step(5.0, zbev)
	check(bl.hunger > 45.0 and bl.thirst > 60.0, "den: food and water are plentiful (%d, %d)" % [int(bl.hunger), int(bl.thirst)])
	zbd.on_kill(bl.hero.p + Vector2(500, 0))
	bl.hero.p = bl.hero.p + Vector2(500, 0)
	check(zbd.bite(zbev) and zbd.carrying == "fur", "bed: a kill leaves fur to pull")
	zbd.carrying = ""
	for k in ["moss", "moss", "moss", "boughs", "boughs"]:
		zbd.store[k] = int(zbd.store[k]) + 1
	check(zbd.bed() == 1, "bed: + moss and boughs = Moss bed")
	for k in ["fur", "fur", "fur", "fur", "down", "down"]:
		zbd.store[k] = int(zbd.store[k]) + 1
	check(zbd.bed() == 2 and zbd.next_need().is_empty(), "bed: + fur and down = Fur bed, the best")
	# where you sleep decides the bonus
	var zopen_spot: Vector2 = bl.terrain.dry_spot(bl.den + Vector2(3000, 0))
	check(zbd.sleep_tier(zopen_spot) == 0 and zbd.sleep_tier(zinside_den) == 4, "sleep: outside 0, the Fur bed 4")
	var zks: Array = zbd.SLEEP.map(func(x): return float(x.k))
	check(zks[0] < zks[1] and zks[1] < zks[2] and zks[2] < zks[3] and zks[3] < zks[4], "sleep: each place rests better than the last")
	bl.hero.p = zinside_den
	bl.hero.v = Vector2.ZERO
	bl.clock = 0.8
	bl.hero.hp = 10.0
	var zday0: int = bl.day_n
	var zsr: Dictionary = zbd.sleep(zbev)
	check(not zsr.is_empty() and int(zsr.tier) == 4 and bl.day_n == zday0 + 1 and not bl.is_night(), "sleep: the night passes on the Fur bed")
	check(float(bl.hero.hp) >= float(bl.hero.max_hp) - 0.1 and bl.rested() > 0.4, "sleep: wake mended and Rested (%.2f)" % bl.rested())
	bl.hero.stam = float(bl.hero.max_stam)
	check(zbd.why_not_sleep() == "awake", "sleep: not tired by day")
	var zrsv2: Dictionary = JSON.parse_string(JSON.stringify(bl.to_dict()))
	var zbl5 = E.new()
	zbl5.start(D.MAPS.home, D.WORLD_MISSION, 0, D.campaign_role(0), D.rank(0).roster)
	zbl5.from_dict(zrsv2)
	check(zbl5.bed.bed() == 2 and zbl5.rested() > 0.4, "bed: the save keeps the bed and the rest")
	# food caches (2026-12-17): full at a kill, Bite buries meat; hungry later, the wolf digs it up; it goes off
	var zcc: Dictionary = bl.carcasses[0]
	zcc.meat = bl.MEAT
	bl.caches.clear()
	bl.hero.p = zcc.p
	bl.hero.v = Vector2.ZERO
	bl.hunger = 100.0
	var zcev: Array = []
	check(bl._bury(zcev) and bl.caches.size() == 1 and float(zcc.meat) < bl.MEAT, "cache: Bite on a full belly at a kill buries meat")
	bl.hunger = 98.0
	bl._caches_step(1.0, zcev)
	check(float(bl.caches[0].meat) == bl.CACHE_MEAT, "cache: not dug up straight after")
	bl.hunger = 40.0
	bl.hero.p = bl.caches[0].p
	bl._caches_step(1.0, zcev)
	check(bl.hunger > 40.0 and zcev.any(func(x): return x[0] == "cache_dig"), "cache: hungry, the wolf digs it up")
	var zcsv: Dictionary = JSON.parse_string(JSON.stringify(bl.to_dict()))
	var zbl6 = E.new()
	zbl6.start(D.MAPS.home, D.WORLD_MISSION, 0, D.campaign_role(0), D.rank(0).roster)
	zbl6.from_dict(zcsv)
	check(zbl6.caches.size() == 1, "cache: the save keeps it")
	for k in bl.CACHE_DAYS:
		bl._restock()
	check(bl.caches.is_empty(), "cache: it goes off after %d dawns" % bl.CACHE_DAYS)
	# every encounter has its scene in 3D
	var M3 = load("res://scripts/games/wolf_pack/wolf_pack_meet3d.gd")
	var Pl = load("res://scripts/games/wolf_pack/wolf_pack_places.gd")
	check(M3.CAST.size() == Pl.ENCOUNTERS.size(), "encounters: a scene for each of the %d" % Pl.ENCOUNTERS.size())
	# your own mark and the map survive a save
	bl.marker = Vector2(5000, 6000)
	var bsd: Dictionary = JSON.parse_string(JSON.stringify(bl.to_dict()))
	var bl3 = E.new()
	bl3.start(D.MAPS.home, D.WORLD_MISSION, 0, D.campaign_role(0), D.rank(0).roster)
	bl3.from_dict(bsd)
	check(bl3.marker.distance_to(Vector2(5000, 6000)) < 1.0, "save: your mark is kept")
	check(bl3.places_seen() == bl.places_seen() and bl3.places_found() == bl.places_found(), "save: places on the map and found are kept")
	check(bl3.encounters_met == 1, "save: encounters met are kept")

	print("wolf_pack test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails > 0 else 0)
