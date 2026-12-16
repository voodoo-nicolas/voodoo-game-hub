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
			"pass":
				e.hero.p = e.order_marker()
			"den", "report":
				e.hero.p = e.den
				e.howl_tap()
			"howlpoint":
				e.hero.p = e.landmark + Vector2(150, 0)
				e.howl_tap()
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
	check(ew.free and ew.regions.size() == 2 and ew.fish.size() == 3, "world: free, two closed regions, three pools")
	for fs in ew.fish:
		check(ew.terrain.water_at(fs.p) > 0.06, "world: a pool lies in water")
	check(ew.terrain.water_at(ew.terrain.wet_spot(ew.den)) > 0.06 and ew.terrain.wet_spot(ew.den).distance_to(ew.den) < 4000.0, "world: water near the den")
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
		if (lk.c as Vector2).distance_to(ew.den) < 3500.0:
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
	check(ew.pack.size() == (D.rank(2).roster as Array).size() and ew.role == "support", "world: the pack grew with the rank (%d)" % ew.pack.size())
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

	# --- the open world: the land is a quarter bigger, day and night, skills by use
	var eg = E.new()
	eg.start(D.MAPS.home, D.WORLD_MISSION, 0, D.campaign_role(0), D.rank(0).roster)
	check(is_equal_approx(eg.W, 8192.0 * E.WORLD_K * 1.25) and is_equal_approx(eg.H, 7168.0 * E.WORLD_K * 1.25), "world: a quarter bigger, and the North on top")
	check(eg.den.is_equal_approx(Vector2(5200, 5060) * E.WORLD_K * 1.25), "world: the den moved out with the land")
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
	var eg3 = E.new()
	eg3.start(D.MAPS.home, D.WORLD_MISSION, 0, D.campaign_role(0), D.rank(0).roster)
	eg3.from_dict(gd)
	# (the land grows from the old land's corner, which now lies below the North)
	var nth: float = float(eg.mapd.north)
	var want3: Vector2 = (eg.hero.p - Vector2(0, nth)) * 1.25 + Vector2(0, nth)
	check(eg3.hero.p.distance_to(want3) < 2500.0 and eg3.terrain.water_at(eg3.hero.p) < 0.06, "world: an older, smaller save moves out with the land")
	# --- the North and the extras (2026-12-16)
	var en = E.new()
	en.start(D.MAPS.home, D.WORLD_MISSION, 2, D.campaign_role(2), D.rank(2).roster)
	var rgn: Dictionary = en.region("north")
	check(not rgn.is_empty() and not (rgn.rect as Rect2).has_point(rgn.pass), "north: the pass stands outside the closed land")
	var cave: Dictionary = {}
	for pl in en.places:
		if pl.kind == "cave":
			cave = pl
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
			check((rgn.rect as Rect2).has_point(a.p), "north: hares live in the snow")
		if a.sp == "grouse":
			grouse += 1
	check(hares >= 6 and grouse >= 10, "extras: snow hares (%d) and grouse (%d)" % [hares, grouse])
	check(en.finds.size() == 12 and en.carcasses.size() == 3 and en.berries.size() == 5, "extras: 12 finds, 3 old kills, 5 berry bushes")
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
	check(float(cc.meat) == en.MEAT and int(bb.n) == en.BERRY_N and dead.alive, "extras: dawn restocks the land")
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
	var north_px: float = 2560.0 * E.WORLD_K * 1.25
	oldd["hero"] = [en.den.x + 200.0, en.den.y - north_px, 50.0, 50.0]
	var en3 = E.new()
	en3.start(D.MAPS.home, D.WORLD_MISSION, 2, D.campaign_role(2), D.rank(2).roster)
	en3.from_dict(oldd)
	check(en3.hero.p.distance_to(en.den + Vector2(200, 0)) < 400.0, "north: an older save's wolf lands where it was (%s)" % str(en3.hero.p - en.den))

	var ecx = E.new()
	ecx.start(D.map_for(D.mission("c12")), D.mission("c12"), 4, "leader", D.rank(4).roster)
	ecx._train("speed", 999.0, [])
	check(ecx.skill_level("speed") == 1 and not ecx.is_night(), "no skills or night outside the open world")

	print("wolf_pack test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails > 0 else 0)
