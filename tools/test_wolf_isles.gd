extends SceneTree

## Stonewater: the Far Isles (2026-12-29), the band of open sea and islands south of the Saltwind Shore.
## godot --headless --path . --script res://tools/test_wolf_isles.gd
## - everything older is untouched by it: every terrain cell, place, find, herd, post, pool, bush and old kill
## - an old save (made without the isles) loads into the bigger map
## - the isles are a land of their own, closed until the Sea Mark on the lighthouse's headland is marked, and the
##   closed sea says so in its own words
## - the islands are dry with sea round them; the stacks are sheer; the Drowned Road is dry at low water and a swim
##   at high; the tarn on Stormwatch is fresh water
## - its sites, cave, den things, named finds, herds (goat, walrus, puffin) and scattered finds are on dry ground
## - no border posts and no rival pack out there (the six lands to hold stay six)
## - Sable's two tasks can be walked through

const E = preload("res://scripts/games/wolf_pack/wolf_pack_engine.gd")
const D = preload("res://scripts/games/wolf_pack/wolf_pack_data.gd")
const Pl = preload("res://scripts/games/wolf_pack/wolf_pack_places.gd")
const Life = preload("res://scripts/games/wolf_pack/wolf_pack_life.gd")

var fails := 0
var checks := 0

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		print("FAIL ", msg)
		fails += 1

## The home map as it was before the isles: the band gone, and everything that lies in it.
func old_map() -> Dictionary:
	var m: Dictionary = (D.MAPS.home as Dictionary).duplicate(true)
	var old_h: float = float(m.h) - float(m.far)
	m.h = int(old_h)
	m.erase("far")
	m.erase("far_land")
	for key in ["sites", "caves", "den_things", "finds"]:
		m[key] = (m[key] as Array).filter(func(x): return (x.at as Vector2).y < old_h)
	m.regions = (m.regions as Array).filter(func(x): return str(x.id) != "isles")
	for key in ["lakes", "lakes_more"]:
		if m.has(key):
			m[key] = (m[key] as Array).filter(func(x): return not (x is Dictionary) or not x.has("c") or (x.c as Vector2).y < old_h)
	return m

func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	var e = E.new()
	e.start(D.MAPS.home, D.WORLD_MISSION, 0, D.campaign_role(0), D.rank(0).roster)
	print("with the isles: built in %d ms, %d x %d cells, %d places, %d finds, %d animals, %d posts" % [Time.get_ticks_msec() - t0, e.terrain.gw, e.terrain.gh, e.places.size(), e.finds.size(), e.herd.size(), e.posts.size()])
	var t = e.terrain
	var o = E.new()
	o.start(old_map(), D.WORLD_MISSION, 0, D.campaign_role(0), D.rank(0).roster)
	var ot = o.terrain
	print("without them: %d x %d cells, %d places, %d finds, %d animals, %d posts" % [ot.gw, ot.gh, o.places.size(), o.finds.size(), o.herd.size(), o.posts.size()])
	var k: float = e.map_k

	# ---- everything older is untouched ----
	check(t.gw == ot.gw and t.gh == ot.gh + int(t.far_rows) and int(t.far_y0) == ot.gh and int(t.far_rows) == 120, "grid: the old rows, then the isles' (%d + %d)" % [ot.gh, int(t.far_rows)])
	var n_old: int = ot.gw * ot.gh
	for nm in ["height", "water", "trail", "forest", "snow", "sheer", "sand", "salt"]:
		var a: PackedFloat32Array = t.get(nm)
		var b: PackedFloat32Array = ot.get(nm)
		var diff := 0
		for i in mini(n_old, b.size()):
			if a[i] != b[i]:
				diff += 1
		check(diff == 0 and b.size() == n_old, "old land: %s is the same in every old cell (%d differ)" % [nm, diff])
	var sdiff := 0
	for i in int(t.shore_rows) * t.gw:
		if t.shore_s[i] != ot.shore_s[i]:
			sdiff += 1
	check(sdiff == 0, "old land: the shore's coast line is the same in every cell (%d differ)" % sdiff)
	var old_by := {}
	for pl in e.places:
		old_by[str(pl.id)] = pl
	var moved := 0
	for pl in o.places:
		if not old_by.has(str(pl.id)) or (old_by[str(pl.id)].p as Vector2).distance_to(pl.p) > 0.5 or str(old_by[str(pl.id)].name) != str(pl.name):
			moved += 1
	check(moved == 0, "old land: every place is where it was, by id (%d of %d changed)" % [moved, o.places.size()])
	var f_by := {}
	for fd in e.finds:
		f_by[str(fd.id)] = fd
	var fmoved := 0
	for fd in o.finds:
		if not f_by.has(str(fd.id)) or (f_by[str(fd.id)].p as Vector2).distance_to(fd.p) > 0.5 or str(f_by[str(fd.id)].kind) != str(fd.kind) or str(f_by[str(fd.id)].name) != str(fd.name):
			fmoved += 1
	check(fmoved == 0, "old land: every find is where it was, by id (%d of %d changed)" % [fmoved, o.finds.size()])
	var same := true
	for i in o.posts.size():
		same = same and (e.posts[i].p as Vector2).distance_to(o.posts[i].p) < 0.5
	check(same and e.posts.size() == o.posts.size(), "old land: the border posts are the same, and there are no new ones (%d, %d)" % [e.posts.size(), o.posts.size()])
	same = true
	for i in o.herd.size():
		same = same and str(e.herd[i].sp) == str(o.herd[i].sp) and int(e.herd[i].g) == int(o.herd[i].g) and (e.herd[i].home as Vector2).distance_to(o.herd[i].home) < 0.5 and bool(e.herd[i].weak) == bool(o.herd[i].weak)
	check(same, "old land: the herds keep their numbers, kinds and homes")
	same = o.fish.size() <= e.fish.size() and o.berries.size() <= e.berries.size()
	for i in mini(o.fish.size(), e.fish.size()):
		same = same and (e.fish[i].p as Vector2).distance_to(o.fish[i].p) < 0.5
	for i in mini(o.berries.size(), e.berries.size()):
		same = same and (e.berries[i].p as Vector2).distance_to(o.berries[i].p) < 0.5
	var o_fixed: Array = o.carcasses.filter(func(c): return not bool(c.get("dyn", false)))
	for i in o_fixed.size():
		same = same and (e.carcasses[i].p as Vector2).distance_to(o_fixed[i].p) < 0.5
	check(same, "old land: fishing pools, berry bushes and old kills keep their numbers and places")
	same = e.rivals.size() == o.rivals.size()
	for i in mini(o.rivals.size(), e.rivals.size()):
		# (where each one stands at the start of a new game is thrown with the dice the herds use too: only its
		# pack's home and its job are compared)
		same = same and (e.rivals[i].home as Vector2).distance_to(o.rivals[i].home) < 0.5 and str(e.rivals[i].mode) == str(o.rivals[i].mode) and bool(e.rivals[i].boss) == bool(o.rivals[i].boss)
	check(same, "old land: the rival wolves are the same, by home and job (%d, %d)" % [e.rivals.size(), o.rivals.size()])
	for i in 12:
		check(str(e.wild.things[i].id) == str(o.wild.things[i].id) and (e.wild.things[i].p as Vector2).distance_to(o.wild.things[i].p) < 0.5, "old land: den thing %d is the same" % i)

	# ---- an old save loads into the bigger map ----
	o.hero.p = o.den + Vector2(400, 0)
	o.finds[3].got = true
	o.posts[2].marked = true
	o.open_region("shore")
	var osv: Dictionary = JSON.parse_string(JSON.stringify(o.to_dict()))
	var e2 = E.new()
	e2.start(D.MAPS.home, D.WORLD_MISSION, 0, D.campaign_role(0), D.rank(0).roster)
	e2.from_dict(osv)
	check(e2.hero.p.distance_to(o.hero.p) < 2.0, "old save: the wolf stands where it stood")
	check(bool(e2.finds[3].got) and bool(e2.posts[2].marked) and e2.finds_got() == 1 and e2.marked_count() == 1, "old save: what was found and marked is kept, nothing else")
	check(e2.places_found() == o.places_found(), "old save: the places found are kept (%d, was %d)" % [e2.places_found(), o.places_found()])
	check(bool(e2.region("shore").open) and not bool(e2.region("isles").open), "old save: the shore stays open, the isles start closed")
	var fog_ok := true
	for y in range(0, o.FOG_H, 7):
		for x in range(0, o.FOG_W, 7):
			fog_ok = fog_ok and e2.revealed[y * e2.FOG_W + x] == o.revealed[y * o.FOG_W + x]
	var dark := true
	for y in range(o.FOG_H + 1, e2.FOG_H):
		for x in range(0, e2.FOG_W, 5):
			dark = dark and e2.revealed[y * e2.FOG_W + x] == 0
	check(fog_ok and dark and e2.FOG_H > o.FOG_H, "old save: the map's seen part is kept, the isles start dark (%d rows, was %d)" % [e2.FOG_H, o.FOG_H])
	var alive0 := 0
	for a in e2.herd:
		if bool(a.alive):
			alive0 += 1
	check(e2.herd.size() == e.herd.size() and alive0 >= e.herd.size() - 2, "old save: the isles' animals are there and alive (%d of %d)" % [alive0, e2.herd.size()])
	# and a save of the bigger map comes back whole
	e2.open_region("isles")
	var nsv: Dictionary = JSON.parse_string(JSON.stringify(e2.to_dict()))
	var e3 = E.new()
	e3.start(D.MAPS.home, D.WORLD_MISSION, 0, D.campaign_role(0), D.rank(0).roster)
	e3.from_dict(nsv)
	check(bool(e3.region("isles").open) and e3.revealed == e2.revealed, "save: the isles stay open, the seen map is kept")

	# ---- a land of its own ----
	var rg: Dictionary = e.region("isles")
	check(not rg.is_empty() and not bool(rg.open) and str(rg.name) == "The Far Isles", "isles: a land of its own, closed at first")
	check(absf((rg.rect as Rect2).position.y - float(t.far_y0) * t.CELL) <= t.CELL and is_equal_approx((rg.rect as Rect2).end.y, t.world.y) and is_equal_approx((rg.rect as Rect2).size.x, t.world.x), "isles: the land is the new band, to within a cell (%s)" % str(rg.rect))
	var ps: Vector2 = rg.pass
	check(str(e.region_at(ps)) == "shore" and t.water_at(ps) < 0.03 and t.coast_at(ps) < -0.01, "isles: the Sea Mark stands on dry ground on the shore (water %.2f, coast %.3f)" % [t.water_at(ps), t.coast_at(ps)])
	var lh := Vector2.ZERO
	for pl in e.places:
		if str(pl.id) == "site_light":
			lh = pl.p
	check(lh != Vector2.ZERO and ps.distance_to(lh) < 9000.0 and ps.y > lh.y, "isles: the Sea Mark is on the lighthouse's headland, seaward of the tower (%.0f px away)" % ps.distance_to(lh))
	# the closed sea turns a swimmer back, and says why
	e.open_region("shore")
	var edge := Vector2(ps.x, (rg.rect as Rect2).position.y - 30.0)
	check(t.is_sea(edge), "isles: the seam is open sea")
	e.pending_events.clear()
	var back: Vector2 = e._gate(edge, edge + Vector2(0, 80), true)
	var said := ""
	for ev in e.pending_events:
		if str(ev[0]) == "gate":
			said = str(ev[2])
	check(back == edge and said.begins_with("The open sea.") and said == str(D.MAPS.home.regions[5].gate), "isles: the closed sea turns the wolf back with its own words (%s)" % said)
	check(str(D.MAPS.home.regions[5].id) == "isles" and D.MAPS.home.regions.size() == 6, "isles: the sixth closed land in the list")
	e.set_task({"id": "t_pass", "orders": [{"k": "pass", "region": "isles", "text": ""}]})
	e.step(0.05, {})
	check(e.order_marker() == ps, "pass: the mark is the Sea Mark")
	e.hero.p = ps
	e.hero.v = Vector2.ZERO
	for i in 4:
		e.step(0.05, {})
	check(bool(e.region("isles").open) and e.task_id == "", "pass: marking the Sea Mark opens the isles")
	check(e._gate(edge, edge + Vector2(0, 80), true) == edge + Vector2(0, 80), "pass: the sea is open now")

	# ---- the islands ----
	var fl: Dictionary = D.MAPS.home.far_land
	check(t.isles.size() == (fl.isles as Array).size() and t.isles.size() == 12, "isles: twelve of them (%d)" % t.isles.size())
	var land := 0
	var seac := 0
	var rocky := 0
	for y in range(int(t.far_y0), t.gh):
		for x in t.gw:
			var i: int = y * t.gw + x
			if t.water[i] > 0.5:
				seac += 1
			elif t.water[i] < 0.03:
				land += 1
				if t.rock[i] > 0.5:
					rocky += 1
	var all: int = int(t.far_rows) * t.gw
	print("isles: %d cells, %d dry land (%.1f%%), %d of it bare rock, %d deep sea" % [all, land, 100.0 * land / all, rocky, seac])
	check(land > all * 15 / 100 and land < all * 32 / 100 and seac > all * 60 / 100, "isles: mostly open sea, islands in it (%d land, %d sea of %d)" % [land, seac, all])
	var seam_wet := true
	for x in t.gw:
		seam_wet = seam_wet and t.water[int(t.far_y0) * t.gw + x] > 0.5 and t.water[(int(t.far_y0) + 1) * t.gw + x] > 0.5
	check(seam_wet, "isles: no island touches the seam with the shore")
	for isl in fl.isles:
		var c: Vector2 = (isl.c as Vector2) * k
		var r: Vector2 = (isl.r as Vector2) * k
		check(t.water_at(c) < 0.03 and t.coast_at(c) < 0.0, "island %s: dry land (water %.2f)" % [str(isl.id), t.water_at(c)])
		check(not t.isle_at(c).is_empty() and str(t.isle_at(c).id) == str(isl.id), "island %s: the terrain knows it by name" % str(isl.id))
		var ring := 0
		for a in 16:
			var q: Vector2 = c + Vector2.from_angle(TAU * a / 16.0) * r * 1.55
			if t.is_sea(q) or q.y > t.world.y or q.x > t.world.x or q.x < 0.0:
				ring += 1
		check(ring >= (9 if str(isl.kind) == "stack" or str(isl.id) in ["hermit", "cay"] else 13), "island %s: sea round it (%d of 16)" % [str(isl.id), ring])
		var top: float = t.height_at(c) - float(t.sea0)
		if float(isl.top) >= 0.4:
			check(top > float(isl.top) * 0.45, "island %s: it stands high over the sea (%.2f of %.2f)" % [str(isl.id), top, float(isl.top)])
		if str(isl.kind) == "stack":
			var steep := 0.0
			for a in 8:
				for s in 6:
					steep = maxf(steep, t.sheer_at(c + Vector2.from_angle(TAU * a / 8.0) * r * (0.3 + 0.14 * s)))
			check(steep > 0.5 and t.rock_at(c) > 0.5 and t.forest_at(c) < 0.01, "stack %s: bare rock, sheer sides (%.2f)" % [str(isl.id), steep])
		elif str(isl.kind) == "rock":
			check(t.rock_at(c) > 0.5 and t.forest_at(c) < 0.01, "skerry %s: bare rock, no trees" % str(isl.id))
		elif str(isl.kind) == "sand":
			check(t.sand_at(c) > 0.6, "cay %s: sand" % str(isl.id))
	var wood := 0
	for y in range(int(t.far_y0), t.gh):
		for x in t.gw:
			if t.forest[y * t.gw + x] > 0.4:
				wood += 1
				if t.water[y * t.gw + x] > 0.15 or t.rock[y * t.gw + x] > 0.3:
					wood += 100000
	check(wood > 150 and wood < 100000, "isles: woods on the big island, none in the sea or on bare rock (%d cells)" % wood)
	# the tarn: fresh water a wolf can drink
	var tarn := Vector2(7050, 14380) * k
	check(t.water_at(tarn) > 0.3 and not t.is_sea(tarn), "tarn: fresh water on Stormwatch (%.2f)" % t.water_at(tarn))
	e.hero.p = tarn + Vector2(0, 120.0 * k * 0.9)
	var edge_p: Vector2 = e.hero.p
	var tries := 0
	while t.water_at(edge_p) < 0.06 and tries < 60:
		edge_p = edge_p.move_toward(tarn, 40.0)
		tries += 1
	e.hero.p = edge_p
	e.hero.v = Vector2.ZERO
	e.thirst = 30.0
	for i in 40:
		e.step(0.05, {})
	check(e.thirst > 30.0, "tarn: standing in it slakes thirst (%.1f)" % e.thirst)
	# the Drowned Road
	t.tide_on = true
	for br in fl.bars:
		var a0: Vector2 = (br[0] as Vector2) * k
		var b0: Vector2 = ((br as Array).back() as Vector2) * k
		var deep_low := 0.0
		var deep_mid := 0.0
		var deep_high := 0.0
		for s in 61:
			var q2: Vector2 = a0.lerp(b0, s / 60.0)
			t.tide = -1.0
			deep_low = maxf(deep_low, t.water_at(q2))
			t.tide = 0.0
			deep_mid = maxf(deep_mid, t.water_at(q2))
			t.tide = 1.0
			deep_high = maxf(deep_high, t.water_at(q2))
		check(deep_low < 0.03 and deep_mid <= 0.45 and deep_high > 0.45, "Drowned Road %s: dry at low water, a wade at the mean tide, a swim at high (%.2f / %.2f / %.2f)" % [str(br[0]), deep_low, deep_mid, deep_high])
		t.tide = 0.0
		check(t.water_at(a0) < 0.3 and t.water_at(b0) < 0.3, "Drowned Road %s: from island to island (%.2f, %.2f)" % [str(br[0]), t.water_at(a0), t.water_at(b0)])
	t.tide = 0.0

	# ---- what is out there ----
	var n_sites := 0
	for st in D.MAPS.home.sites:
		if (st.at as Vector2).y < float(D.MAPS.home.h) - float(D.MAPS.home.far):
			continue
		n_sites += 1
		var pl2: Dictionary = {}
		for pl in e.places:
			if str(pl.id) == "site_" + str(st.id):
				pl2 = pl
		check(not pl2.is_empty() and t.water_at(pl2.p) < 0.03 and (pl2.p as Vector2).distance_to((st.at as Vector2) * k) < 600.0 and str(e.region_at(pl2.p)) == "isles", "site %s: on dry ground on the isles where the map puts it" % str(st.name))
		check(E.KIND_TIER.get(str(st.kind), "") == "major", "site %s: seen from afar (a major place)" % str(st.name))
		for a in 8:
			var q3: Vector2 = (pl2.p as Vector2) + Vector2.from_angle(TAU * a / 8.0) * 420.0
			check(t.water_at(q3) < 0.2 and t.sheer_at(q3) < 0.5, "site %s: ground to stand on beside it (%d)" % [str(st.name), a])
	check(n_sites == 3, "isles: three sites (%d)" % n_sites)
	var cave: Dictionary = {}
	for pl in e.places:
		if str(pl.id) == "cave_tide":
			cave = pl
	check(not cave.is_empty() and t.water_at(cave.p) < 0.03 and str(e.region_at(cave.p)) == "isles", "Tide Cave: on dry ground on the isles")
	check(e.wild.things.size() == 16, "den: sixteen things to bring home (%d)" % e.wild.things.size())
	var far_things := 0
	for th in e.wild.things:
		if str(e.region_at(th.p)) == "isles":
			far_things += 1
			check(t.water_at(th.p) < 0.05 and t.sheer_at(th.p) < 0.4 and str(th.get("ask", "")).begins_with("Ash: "), "den thing %s: on ground a wolf can reach, and Ash asks for it" % str(th.id))
	check(far_things == 4, "den: four of them lie on the isles (%d)" % far_things)
	var by_sp := {}
	var bad := 0
	for a in e.herd:
		if str(e.region_at(a.home)) == "isles":
			by_sp[str(a.sp)] = int(by_sp.get(str(a.sp), 0)) + 1
			if t.water_at(a.p) > 0.1 or t.sheer_at(a.p) > 0.5:
				bad += 1
		elif str(a.sp) in ["goat", "walrus", "puffin"]:
			bad += 1000
	print("isles animals: ", by_sp)
	check(int(by_sp.get("goat", 0)) >= 5 and int(by_sp.get("walrus", 0)) >= 2 and int(by_sp.get("puffin", 0)) >= 5 and int(by_sp.get("seal", 0)) >= 4, "isles: goats, walruses, puffins and seals live there")
	check(bad == 0, "isles: all of them start on dry ground, and the new kinds live nowhere else (%d)" % bad)
	for sp in ["goat", "walrus", "puffin"]:
		var d: Dictionary = D.SPECIES[sp]
		var miss := ""
		for key in ["name", "speed", "stam", "stam_weak", "hp", "hp_weak", "hold_weak", "hold", "kick", "alert", "herd"]:
			if not d.has(key):
				miss += key + " "
		check(miss == "" and D.ACTIVE.has(sp) and Pl.GROUND_NAMES.has(sp), "%s: all its numbers, its hours and its ground's name (%s)" % [sp, miss])
	var deep_p := Vector2(t.world.x * 0.5, t.world.y - 600.0)
	check(t.is_sea(deep_p) and is_equal_approx(e.prey_ground(D.SPECIES.walrus, deep_p), 2.2) and is_equal_approx(e.prey_ground(D.SPECIES.goat, deep_p), E.SWIM), "swim: a walrus is more than twice as fast in the sea, a goat swims like any land animal")
	var kinds := {}
	var far_finds := 0
	var wet := 0
	for fd in e.finds:
		if str(e.region_at(fd.p)) != "isles":
			continue
		far_finds += 1
		kinds[str(fd.kind)] = int(kinds.get(str(fd.kind), 0)) + 1
		if t.water_at(fd.p) > 0.1 or t.sheer_at(fd.p) > 0.5:
			wet += 1
		check(Pl.FIND_NAMES.has(str(fd.kind)) or str(fd.kind) == "bell", "find %s: a kind the game knows (%s)" % [str(fd.id), str(fd.kind)])
	print("isles finds: %d, by kind: %s" % [far_finds, str(kinds)])
	check(far_finds >= 34 and wet == 0, "isles: finds to pick up, none under water or on a rock face (%d, %d bad)" % [far_finds, wet])
	for kd in ["pearl", "coin", "bottle"]:
		check(int(kinds.get(kd, 0)) >= 3 and (Pl.FIND_NAMES[kd] as Array).size() == 4, "finds: the new kind %s is out there (%d)" % [kd, int(kinds.get(kd, 0))])
	for n in range(33, 43):
		var hit := false
		for fd in e.finds:
			if str(fd.id) == "f%d" % n:
				hit = str(e.region_at(fd.p)) == "isles" and t.water_at(fd.p) < 0.1
		check(hit, "named find f%d: on dry ground on the isles" % n)
	var far_places := {}
	for pl in e.places:
		if str(e.region_at(pl.p)) == "isles":
			far_places[str(pl.kind)] = int(far_places.get(str(pl.kind), 0)) + 1
			check(t.water_at(pl.p) < 0.1 or str(pl.kind) in ["fish", "water"], "place %s (%s): on dry ground" % [str(pl.id), str(pl.name)])
	print("isles places: ", far_places)
	check(int(far_places.get("spring", 0)) >= 1 and int(far_places.get("landmark", 0)) >= 2 and int(far_places.get("hunt", 0)) >= 7 and int(far_places.get("plant", 0)) >= 3 and int(far_places.get("water", 0)) == 1, "isles: springs, landmarks, hunting grounds, plants and the tarn")
	check(int(far_places.get("border", 0)) == 0, "isles: no border posts")
	var far_rivals := 0
	for rv in e.rivals:
		if str(e.region_at(rv.p)) == "isles":
			far_rivals += 1
	check(far_rivals == 0 and not ("isles" in Life.LANDS) and Life.LANDS.size() == 6 and e.life.pack_in("isles").is_empty(), "isles: no rival pack; the lands to hold stay six")

	# ---- Sable's two tasks ----
	check(D.WORLD_TASKS.size() == 18 and str(D.WORLD_TASKS[16].id) == "w17" and str(D.WORLD_TASKS[17].id) == "w18", "tasks: eighteen, the isles' two last")
	var w = E.new()
	w.start(D.MAPS.home, D.WORLD_MISSION, 4, D.campaign_role(4), D.rank(4).roster)
	w.open_region("shore")
	w.set_task(D.WORLD_TASKS[16])
	w.step(0.05, {})
	check(w.order_i == 0 and w.order_marker() == w.region("isles").pass, "w17: first to the Sea Mark")
	w.hero.p = w.order_marker()
	for i in 4:
		w.step(0.05, {})
	check(w.order_i == 1 and bool(w.region("isles").open), "w17: marking it opens the isles")
	for n in 2:
		var mk: Vector2 = w.order_marker()
		check(str(w.region_at(mk)) == "isles" and w.terrain.water_at(mk) < 0.1, "w17: stage %d leads to dry ground on the isles" % (n + 1))
		w.hero.p = mk
		w.hero.v = Vector2.ZERO
		w.step(0.05, {})
		w.step(0.05, {})
	check(w.order_i == 3, "w17: landing and the beacon hill do it (stage %d)" % w.order_i)
	w.thirst = 20.0
	w.step(0.05, {})
	var wm = w.order_marker()
	check(wm != null and not w.terrain.is_sea(wm), "w17: the drink leads to fresh water, never the sea (%s)" % str(wm))
	check(wm != null and (wm as Vector2).distance_to(Vector2(7050, 14380) * k) < 400.0 * k, "w17: the nearest fresh water from the beacon is the island's tarn")
	var goat := {}
	for a in w.herd:
		if str(a.sp) == "goat" and goat.is_empty():
			goat = a
	check(not goat.is_empty(), "w17: goats to hunt")
	check(D.WORLD_TASKS[16].orders[4].sp == "goat" and D.WORLD_TASKS[16].orders[5].k == "howlat" and D.WORLD_TASKS[16].orders[5].at == Vector2(5200, 14300), "w17: a goat, then a howl from the beacon hill")
	w.set_task(D.WORLD_TASKS[17])
	w.step(0.05, {})
	for n in 2:
		var mk2: Vector2 = w.order_marker()
		check(str(w.region_at(mk2)) == "isles" and w.terrain.water_at(mk2) < 0.1, "w18: stage %d leads to dry ground on the isles" % n)
		w.hero.p = mk2
		w.hero.v = Vector2.ZERO
		w.step(0.05, {})
		w.step(0.05, {})
	check(w.order_i == 2 and str(D.WORLD_TASKS[17].orders[2].k) == "denthing" and str(D.WORLD_TASKS[17].orders[3].k) == "den", "w18: the whale and the hermitage do it, then a thing for the den, then home")
	var total := 0
	for tk in D.WORLD_TASKS:
		total += int(tk.reward)
	print("tasks: %d, rewards %d in all; w17 %d, w18 %d" % [D.WORLD_TASKS.size(), total, int(D.WORLD_TASKS[16].reward), int(D.WORLD_TASKS[17].reward)])

	if "--map" in OS.get_cmdline_user_args():
		_picture(e)
	print("%d checks, %d failed" % [checks, fails])
	print("ALL PASSED" if fails == 0 else "FAILED")
	quit(1 if fails > 0 else 0)

func _picture(e) -> void:
	var t = e.terrain
	var marks := {}
	for st in D.MAPS.home.sites:
		marks[Vector2i(((st.at as Vector2) * e.map_k / t.CELL / Vector2(6, 4)).floor())] = str(st.kind)[0].to_upper()
	for th in e.wild.things:
		marks[Vector2i(((th.p as Vector2) / t.CELL / Vector2(6, 4)).floor())] = "o"
	for a in e.herd:
		if str(a.sp) in ["goat", "walrus", "puffin", "seal"]:
			marks[Vector2i(((a.home as Vector2) / t.CELL / Vector2(6, 4)).floor())] = str(a.sp)[0]
	for y in range(int(t.far_y0) - 8, t.gh, 4):
		var line := ""
		for x in range(0, t.gw, 6):
			var i: int = y * t.gw + x
			var c := " "
			if marks.has(Vector2i(x / 6, y / 4)):
				c = str(marks[Vector2i(x / 6, y / 4)])
			elif t.water[i] > 0.45:
				c = "~"
			elif t.water[i] > 0.06:
				c = "-"
			elif t.rock[i] > 0.5:
				c = "A" if t.sheer[i] > 0.4 else "r"
			elif t.trail[i] > 0.5:
				c = "#"
			elif t.forest[i] > 0.4:
				c = "t"
			elif t.sand[i] > 0.5:
				c = "."
			else:
				c = "\""
			line += c
		print(line)
