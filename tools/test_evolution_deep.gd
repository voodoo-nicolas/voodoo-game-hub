extends SceneTree

## Headless test for Evolution's deep-water finds (pearls, warm plumes, whale falls, anglerfish lures):
## godot --headless --path . --script res://tools/test_evolution_deep.gd

const Ev = preload("res://scripts/games/evolution/evolution_engine.gd")
const Data = preload("res://scripts/games/evolution/evolution_data.gd")
var fails := 0

func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", msg)

func _veteran(e, seed_: int) -> void:
	e.reset(seed_)
	e.move_rank = 1
	e.sight_rank = 2
	e._story = 4
	e.tree_unlocked = true
	e.missions.clear()
	e.npcs.clear()
	e.food.clear()
	e.owned = {"cold_tol": 3, "blubber": 3, "pressure_tol": 3, "deep_body": 3, "abyssal": 3}
	e._recompute_ranks()

## The first site of a kind in the cells around the start, at least `min_m` deep.
func _find(e, kind: String, min_m: float = 0.0) -> Dictionary:
	for cy in range(0, 60):
		for cx in range(-30, 30):
			var st: Dictionary = e.deep_site(cx, cy)
			if not st.is_empty() and st.kind == kind and st.pos.y / 50.0 >= min_m and not (kind == "pearl" and st.gold):
				return st
	return {}

func _types(e) -> Array:
	var out: Array = []
	for ev in e.events:
		out.append(ev.type)
	return out

func _init() -> void:
	var e = Ev.new()
	_veteran(e, 11)
	# 1. where finds are
	var cell: float = e.deep_cell()
	var shallow := 0
	var count := {"pearl": 0, "plume": 0, "fall": 0, "lure": 0}
	var cells := 0
	for cy in range(0, 80):
		for cx in range(-40, 40):
			var st: Dictionary = e.deep_site(cx, cy)
			if (float(cy) + 0.2) * cell / 50.0 >= 90.0:
				cells += 1
			if st.is_empty():
				continue
			count[st.kind] += 1
			if st.pos.y / 50.0 < 90.0:
				shallow += 1
			if st.kind == "fall":
				check(st.pos.y / 50.0 >= 160.0, "a whale fall above 160 m")
			check(e.deep_site(cx, cy).pos == st.pos, "a find moved")
	print("cell %d units, deep cells %d, finds %s" % [int(cell), cells, str(count)])
	check(shallow == 0, "finds above 90 m: %d" % shallow)
	for k in count:
		check(count[k] > 20, "hardly any %s: %d" % [k, count[k]])
	var total: int = count.pearl + count.plume + count.fall + count.lure
	check(total > cells * 0.4 and total < cells * 0.9, "share of cells with a find: %d of %d" % [total, cells])
	# 2. a pearl
	var st := _find(e, "pearl")
	check(not st.is_empty(), "no pearl found")
	e.player.pos = st.pos + Vector2(e.view_r * 0.5, 0.0)
	e.events.clear()
	e.step(0.05, Vector2.ZERO)
	check(_types(e).has("deep_find"), "no first-find event for a pearl")
	var has_mission := false
	for m in e.missions:
		has_mission = has_mission or m.kind == "pearls"
	check(has_mission, "no pearl mission")
	var bar0: float = e.dna_bar
	var dna0: int = e.dna
	e.player.pos = st.pos
	e._deep_cd = 0.0
	e.events.clear()
	e.step(0.05, Vector2.ZERO)
	check(e.pearls == 1 and _types(e).has("pearl"), "pearl not taken")
	check(e.dna_bar > bar0 or e.dna > dna0, "pearl gave nothing")
	e.step(0.5, Vector2.ZERO)
	check(e.pearls == 1, "pearl taken twice")
	# 3. a warm plume
	st = _find(e, "plume", 300.0)
	e.player.pos = st.pos
	e._deep_cd = 0.0
	e.step(0.05, Vector2.ZERO)
	var warm: float = e.temp() - Ev.temp_at(e.player.pos)
	check(warm > 10.0, "plume middle only %.1f °C warmer" % warm)
	e.player.pos = st.pos + Vector2(st.r * 60.0, 0.0)
	check(e.plume_warmth(e.player.pos) == 0.0, "plume warm far away")
	e.player.pos = st.pos
	e.food.clear()
	for i in 400:
		e._tick_deep(0.1)
	var near := 0
	for f in e.food:
		if f.distance_to(st.pos) < st.r * 40.0:
			near += 1
	check(near >= 5 and near <= 9, "plume food: %d" % near)
	# 4. a lure: a pearl while you are small, an anglerfish from size 5
	st = _find(e, "lure")
	e.player.pos = st.pos + Vector2(e.view_r * 0.4, 0.0)
	e._deep_cd = 0.0
	e._tick_deep(0.05)
	var as_pearl := false
	for s2 in e.deep_sites:
		if s2.key == st.key:
			as_pearl = s2.kind == "pearl"
	check(as_pearl, "a lure for a small creature")
	e.xp = e.xp_at(6) + 1.0
	e.player.mass = e.mass_of_xp(e.xp)
	check(e.level() >= 5, "test could not reach size 5 (%d)" % e.level())
	e.npcs.clear()
	e.grace = 0.0
	e.player.pos = st.pos
	e._deep_cd = 0.0
	e.events.clear()
	e._tick_deep(0.05)
	var angler := false
	for n in e.npcs:
		angler = angler or (n.species == "angler" and Ev.can_eat(n.mass, e.player.mass))
	check(angler and _types(e).has("ambush"), "the lure did not bring an anglerfish that can eat you")
	# 5. a whale fall
	st = _find(e, "fall")
	e.food.clear()
	e.player.pos = st.pos + Vector2(e.view_r, 0.0)
	e._deep_cd = 0.0
	e._tick_deep(0.05)
	check(e.food.size() >= 30, "whale fall food: %d" % e.food.size())
	e.player.hp = 1.0
	e.player.pos = st.pos
	e.events.clear()
	e._tick_deep(0.05)
	check(_types(e).has("whale_fall") and e.player.hp > 1.0, "whale fall did not feed")
	var n0: int = e.food.size()
	e._tick_deep(0.5)
	check(e.food.size() <= n0 + 1, "whale fall laid out twice")
	# 6. saved and resumed
	var d: Dictionary = e.to_save()
	var e2 = Ev.new()
	check(e2.from_save(d), "save did not load")
	check(e2.pearls == e.pearls and e2.deep_salt == e.deep_salt, "pearls / deep map not kept by the save")
	# 7. a long seeded run in the deep does not break
	_veteran(e, 5)
	e._fill()
	e.player.pos = Vector2(0.0, 300.0 * 50.0)
	for i in 3000:
		e.step(0.033, Vector2.RIGHT.rotated(float(i) * 0.002))
		e.events.clear()
		if e.player.hp <= 0.0:
			break
	# 8. deep-only species: never in the shallows, a good share of what you meet at 300 m, at every size;
	#    reef and surface species ("shallow") never down there
	var deep_kinds := 0
	for sp in Data.SPECIES:
		if sp.has("deep"):
			deep_kinds += 1
	check(deep_kinds >= 24, "deep-only species: %d" % deep_kinds)
	for lv in range(1, 11):
		for where in [14.0, 300.0]:
			var p = Ev.new()
			p.reset(700 + lv)
			p.sight_rank = 2
			p.move_rank = 1
			p.player.mass = Data.LEVELS[lv - 1] + 1.0
			p._mass_seen = -1.0
			p._sync_mass()
			p.player.pos.y = where * 50.0
			var picks := 0
			var deep_picks := 0
			var kinds := {}
			for i in 500:
				p.npcs.clear()
				p._hunter_cd = 0.0
				var sp: Dictionary = p._pick_species()
				if sp.is_empty():
					continue
				picks += 1
				if sp.has("deep"):
					deep_picks += 1
					kinds[sp.id] = true
					check(where >= float(sp.deep), "%s at %d m (lives from %d m)" % [sp.id, int(where), int(sp.deep)])
				if sp.has("shallow"):
					check(where <= float(sp.shallow), "%s at %d m (lives down to %d m)" % [sp.id, int(where), int(sp.shallow)])
			check(picks > 0, "size %d meets someone at %d m" % [lv, int(where)])
			if where > 100.0:
				print("size %d at 300 m: %d%% deep-only, %d kinds" % [lv, int(100.0 * deep_picks / maxf(picks, 1)), kinds.size()])
				check(deep_picks * 4 >= picks, "size %d at 300 m: deep-only species are %d of %d" % [lv, deep_picks, picks])
			else:
				check(deep_picks == 0, "size %d meets deep-only species at 14 m" % lv)
	# 9. missions: every one has a picture, and one for a deep (or shallow) species says where it lives
	var mm = Ev.new()
	mm.reset(9)
	mm.missions.clear()
	mm._add_mission({"kind": "species", "species": "vampiresquid", "target": 1, "text": "Eat a %s", "args": ["Vampire squid"], "reward": "dna"})
	mm._add_mission({"kind": "species", "species": "clownfish", "target": 1, "text": "Eat a %s", "args": ["Clownfish"], "reward": "dna"})
	mm._add_mission({"kind": "species", "species": "guppy", "target": 1, "text": "Eat a %s", "args": ["Guppy"], "reward": "dna"})
	for k in [["jolts", "move"], ["pearls", "pearl"], ["surface", "surface"], ["depth", "dive"], ["mass", "grow"], ["rare", "mystery"], ["boss", "boss"]]:
		mm._add_mission({"kind": k[0], "species": "snapjaw" if k[0] == "boss" else "", "target": 99, "text": "x", "reward": "dna"})
	mm._add_mission({"kind": "value", "target": 99, "text": "Evolve", "reward": "tail"})
	mm._add_mission({"kind": "value", "target": 99, "text": "Evolve further", "reward": "eye"})
	mm._add_mission({"kind": "value", "target": 99, "text": "Keep hunting", "reward": "dna"})
	mm._add_mission({"kind": "rare", "target": 1, "text": "Catch a Golden spore", "reward": "dna", "icon": "gold"})
	var rows: Array = mm.mission_rows()
	check(is_equal_approx(float(rows[0].get("deep", 0.0)), float(Data.species_of("vampiresquid").deep)), "a vampire squid mission says how deep it lives")
	check(rows[1].has("shallow") and not rows[1].has("deep"), "a clownfish mission says it lives near the surface")
	check(not rows[2].has("deep") and not rows[2].has("shallow"), "a guppy mission has no depth note")
	var want := ["species", "species", "species", "move", "pearl", "surface", "dive", "grow", "mystery", "boss", "tail", "eye", "feast", "species"]
	var Icons = load("res://scripts/games/evolution/evolution_icons.gd")
	for i in rows.size():
		check(str(rows[i].get("pic", "")) == want[i], "mission %d has the picture '%s' (%s)" % [i, want[i], rows[i].get("pic", "")])
		var pc: String = rows[i].pic
		check(pc == "species" or pc == "boss" or Icons.MISSION_SIGNS.has(pc), "the picture '%s' is one the game can draw" % pc)
	check(rows[9].get("boss", "") == "snapjaw", "a boss mission names its boss")
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)
