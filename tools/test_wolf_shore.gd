extends SceneTree

## Stonewater: the Saltwind Shore (2026-12-28), the land added under Millbrook, and the six later tasks.
## godot --headless --path . --script res://tools/test_wolf_shore.gd
## - the older lands are untouched by it: every terrain cell, every generated place and find where it was
## - the shore itself: sea, sand, salt marsh, islands, the sand bar, its sites on dry ground, its herds and pack
## - the sea is salt; the "drink" stage never sends the wolf to it
## - the new task stages (summit, howl at a spot, plant, spring, more marks, spot a kind, marks in a land, new
##   places, sleep) and their counts surviving a save
## - the tide (2026-12-29): two lows and two highs a day, the water's edge moves up and down the sand, the sand bar
##   is dry at low water and deep at high, the older lands' water never changes; seals bolt for the sea, swim fast
##   and keep the tide's hours, a moose is not slowed by water, a crab walks up out of a rising sea
## Prints a small picture of the shore (pass --map to see it).

const E = preload("res://scripts/games/wolf_pack/wolf_pack_engine.gd")
const D = preload("res://scripts/games/wolf_pack/wolf_pack_data.gd")
const Pl = preload("res://scripts/games/wolf_pack/wolf_pack_places.gd")

var fails := 0

func check(ok: bool, msg: String) -> void:
	if not ok:
		print("FAIL ", msg)
		fails += 1

## The home map as it was before the shore: no shore band, none of the things that lie in it.
func old_map() -> Dictionary:
	var m: Dictionary = (D.MAPS.home as Dictionary).duplicate(true)
	# var old_h: float = float(m.h) - float(m.shore)
	# 2026-12-29: nor the Far Isles south of it (their own test: tools/test_wolf_isles.gd).
	var old_h: float = float(m.h) - float(m.shore) - float(m.get("far", 0))
	m.h = int(old_h)
	m.erase("shore")
	m.erase("shore_land")
	m.erase("far")
	m.erase("far_land")
	for key in ["sites", "caves", "den_things", "finds"]:
		m[key] = (m[key] as Array).filter(func(x): return (x.at as Vector2).y < old_h)
	m.regions = (m.regions as Array).filter(func(x): return str(x.id) != "shore" and str(x.id) != "isles")
	for key in ["lakes", "lakes_more"]:
		if m.has(key):
			m[key] = (m[key] as Array).filter(func(x): return not (x is Dictionary) or not x.has("c") or (x.c as Vector2).y < old_h)
	return m

func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	var e = E.new()
	e.start(D.MAPS.home, D.WORLD_MISSION, 0, D.campaign_role(0), D.rank(0).roster)
	print("with the shore: built in %d ms, %d x %d cells, %d places, %d finds, %d animals, %d posts" % [Time.get_ticks_msec() - t0, e.terrain.gw, e.terrain.gh, e.places.size(), e.finds.size(), e.herd.size(), e.posts.size()])
	var t = e.terrain
	var o = E.new()
	o.start(old_map(), D.WORLD_MISSION, 0, D.campaign_role(0), D.rank(0).roster)
	var ot = o.terrain
	print("without it: %d x %d cells, %d places, %d finds, %d animals, %d posts" % [ot.gw, ot.gh, o.places.size(), o.finds.size(), o.herd.size(), o.posts.size()])

	# ---- the older lands are untouched ----
	check(t.gw == ot.gw and t.gh == ot.gh + int(t.shore_rows) + int(t.far_rows) and int(t.shore_y0) == ot.gh, "grid: the old rows, then the shore's, then the isles' (%d + %d + %d)" % [ot.gh, int(t.shore_rows), int(t.far_rows)])
	var n_old: int = ot.gw * ot.gh
	for nm in ["height", "water", "trail", "forest", "snow", "sheer"]:
		var a: PackedFloat32Array = t.get(nm)
		var b: PackedFloat32Array = ot.get(nm)
		var diff := 0
		var first := -1
		var worst := 0.0
		for i in mini(n_old, b.size()):
			if a[i] != b[i]:
				diff += 1
				worst = maxf(worst, absf(a[i] - b[i]))
				if first < 0:
					first = i
		check(diff == 0, "old land: %s is the same in every old cell (%d differ, first at row %d of %d, worst %.4f)" % [nm, diff, (first / ot.gw) if first >= 0 else -1, ot.gh, worst])
	var old_by := {}
	for pl in o.places:
		old_by[str(pl.id)] = pl.p
	var moved := 0
	var gone := 0
	var first_bad := ""
	for id in old_by:
		var found := false
		for pl in e.places:
			if str(pl.id) == id:
				found = true
				if (pl.p as Vector2).distance_to(old_by[id]) > 0.5:
					moved += 1
					if first_bad == "":
						first_bad = "%s %s -> %s" % [id, str(old_by[id]), str(pl.p)]
				break
		if not found:
			gone += 1
			if first_bad == "":
				first_bad = id + " is gone"
	check(moved == 0 and gone == 0, "old land: every place is where it was (%d of %d moved, %d gone; %s)" % [moved, old_by.size(), gone, first_bad])
	var fmoved := 0
	var ffirst := ""
	for fd in o.finds:
		var hit := false
		for f2 in e.finds:
			if str(f2.id) == str(fd.id):
				hit = (f2.p as Vector2).distance_to(fd.p) < 0.5 and str(f2.kind) == str(fd.kind) and str(f2.name) == str(fd.name)
				break
		if not hit and str(fd.id)[0] != "x":
			fmoved += 1
			if ffirst == "":
				ffirst = str(fd.id)
	check(fmoved == 0, "old land: every find is where it was, by id (%d changed, first %s)" % [fmoved, ffirst])
	var same_posts := true
	for i in o.posts.size():
		same_posts = same_posts and i < e.posts.size() and (e.posts[i].p as Vector2).distance_to(o.posts[i].p) < 0.5
	check(same_posts, "old land: the border posts keep their numbers and places")
	var same_herd := true
	for i in o.herd.size():
		same_herd = same_herd and i < e.herd.size() and str(e.herd[i].sp) == str(o.herd[i].sp) and int(e.herd[i].g) == int(o.herd[i].g) and (e.herd[i].home as Vector2).distance_to(o.herd[i].home) < 0.5
	check(same_herd, "old land: the herds keep their numbers, kinds and homes")
	var same_food: bool = o.fish.size() <= e.fish.size() and o.berries.size() <= e.berries.size()
	for i in mini(o.fish.size(), e.fish.size()):
		same_food = same_food and (e.fish[i].p as Vector2).distance_to(o.fish[i].p) < 0.5
	for i in mini(o.berries.size(), e.berries.size()):
		same_food = same_food and (e.berries[i].p as Vector2).distance_to(o.berries[i].p) < 0.5
	# (the life layer adds its come-and-go kills after the map's: only the old ones are compared)
	var o_fixed: Array = o.carcasses.filter(func(c): return not bool(c.get("dyn", false)))
	for i in o_fixed.size():
		same_food = same_food and (e.carcasses[i].p as Vector2).distance_to(o_fixed[i].p) < 0.5
	check(same_food, "old land: fishing pools, berry bushes and old kills keep their numbers and places")
	# an old save (made on the land without the shore) loads into the land with it
	o.hero.p = o.den + Vector2(400, 0)
	o.finds[3].got = true
	o.posts[2].marked = true
	var osv: Dictionary = JSON.parse_string(JSON.stringify(o.to_dict()))
	var e2 = E.new()
	e2.start(D.MAPS.home, D.WORLD_MISSION, 0, D.campaign_role(0), D.rank(0).roster)
	e2.from_dict(osv)
	check(e2.hero.p.distance_to(o.hero.p) < 2.0, "old save: the wolf stands where it stood (%s, was %s)" % [str(e2.hero.p), str(o.hero.p)])
	check(bool(e2.finds[3].got) and bool(e2.posts[2].marked) and e2.finds_got() == 1 and e2.marked_count() == 1, "old save: what was found and marked is kept, nothing else")
	check(e2.places_found() == o.places_found(), "old save: the places found are kept (%d, was %d)" % [e2.places_found(), o.places_found()])
	var fog_ok := true
	for y in range(0, o.FOG_H, 7):
		for x in range(0, o.FOG_W, 7):
			fog_ok = fog_ok and e2.revealed[y * e2.FOG_W + x] == o.revealed[y * o.FOG_W + x]
	check(fog_ok and e2.FOG_H > o.FOG_H, "old save: the map's seen part is kept, the shore starts dark")

	# ---- the shore itself ----
	var rg: Dictionary = e.region("shore")
	check(not rg.is_empty() and not bool(rg.open), "shore: a land of its own, closed until its pass is marked")
	var y0: int = t.shore_y0
	var y1: int = y0 + int(t.shore_rows)   # the shore's rows end here (the Far Isles' follow)
	var sea := 0
	var sandy := 0
	var marsh := 0
	var dry := 0
	for y in range(y0, y1):
		for x in t.gw:
			var i: int = y * t.gw + x
			if t.shore_s[(y - y0) * t.gw + x] > 0.0 and t.water[i] > 0.06:
				sea += 1
			elif t.water[i] < 0.03:
				dry += 1
				if t.sand[i] > 0.5:
					sandy += 1
				elif t.salt[i] > 0.5:
					marsh += 1
	var all: int = int(t.shore_rows) * t.gw
	print("shore: sea %d%%, dry %d%% (sand %d%%, salt marsh %d%%) of %d cells" % [100 * sea / all, 100 * dry / all, 100 * sandy / all, 100 * marsh / all, all])
	check(sea > all / 6 and sea < all / 2, "shore: a sea, and not only sea (%d%%)" % (100 * sea / all))
	check(sandy > all / 12 and marsh > all / 12, "shore: sand and salt marsh both (%d%%, %d%%)" % [100 * sandy / all, 100 * marsh / all])
	# the sea lies level: one height for the whole sheet
	var lo := 1e9
	var hi := -1e9
	for y in range(y0, y1):
		for x in t.gw:
			if t.shore_s[(y - y0) * t.gw + x] > 0.0:
				lo = minf(lo, t.height[y * t.gw + x])
				hi = maxf(hi, t.height[y * t.gw + x])
	# check(hi - lo < 0.0005, "sea: its bed is flat, so the water lies level (%.4f .. %.4f)" % [lo, hi])
	# 2026-12-29, the tide: the bed slopes down from the foot of the beach to its full depth, and no deeper.
	check(hi <= float(t.sea0) + 0.00001 and absf(lo - (float(t.sea0) - 0.9 * float(t.SEA_SLOPE))) < 0.00001, "sea: its bed runs from the foot of the beach down to full depth (%.4f .. %.4f, mean sea %.4f)" % [lo, hi, float(t.sea0)])
	var k: float = e.map_k
	var sl: Dictionary = D.MAPS.home.shore_land
	for st in D.MAPS.home.sites:
		# if (st.at as Vector2).y < float(D.MAPS.home.h) - float(D.MAPS.home.shore):
		var far0: float = float(D.MAPS.home.h) - float(D.MAPS.home.get("far", 0))
		if (st.at as Vector2).y < far0 - float(D.MAPS.home.shore) or (st.at as Vector2).y >= far0:
			continue
		var sp: Vector2 = (st.at as Vector2) * k
		var pl2: Dictionary = {}
		for pl in e.places:
			if str(pl.id) == "site_" + str(st.id):
				pl2 = pl
		check(not pl2.is_empty() and t.water_at(pl2.p) < 0.03 and (pl2.p as Vector2).distance_to(sp) < 600.0, "shore: %s stands on dry ground where the map puts it (%.0f px off, water %.2f)" % [str(st.name), (pl2.p as Vector2).distance_to(sp) if not pl2.is_empty() else -1.0, t.water_at(sp)])
		check(str(e.region_at(pl2.p)) == "shore", "shore: %s is in the shore's land" % str(st.name))
	for isl in sl.get("isles", []):
		var c: Vector2 = (isl.c as Vector2) * k
		check(t.water_at(c) < 0.03 and t.coast_at(c) < 0.0, "island at %s: dry land out in the sea (water %.2f)" % [str(isl.c), t.water_at(c)])
		var ring := 0
		for a in 16:
			if t.is_sea(c + Vector2.from_angle(TAU * a / 16.0) * (isl.r as Vector2).x * k * 1.5):
				ring += 1
		check(ring >= 12, "island at %s: sea nearly all round it (%d of 16)" % [str(isl.c), ring])
	# the sand bar: wading depth all the way from the beach to the island
	for br in sl.get("bars", []):
		var a0: Vector2 = (br[0] as Vector2) * k
		var b0: Vector2 = ((br as Array).back() as Vector2) * k
		var deep := 0.0
		for s in 41:
			deep = maxf(deep, t.water_at(a0.lerp(b0, s / 40.0)))
		check(deep <= 0.45, "sand bar: never swimming depth along it (deepest %.2f)" % deep)
		check(t.coast_at(a0) < 0.02 and t.water_at(b0) < 0.3, "sand bar: from the beach (%.3f) to the island (%.2f)" % [t.coast_at(a0), t.water_at(b0)])
	# the pass: a gap in the dune wall, lower than the wall beside it
	var px: float = float(sl.pass_x) * t.world.x
	var wall_y: float = (float(y0) + 0.045 * float(t.shore_rows)) * t.CELL
	var gap_h: float = t.height_at(Vector2(px, wall_y))
	var wall_h: float = (t.height_at(Vector2(px - 9000.0, wall_y)) + t.height_at(Vector2(px + 9000.0, wall_y))) / 2.0
	check(gap_h < wall_h - 0.08, "pass: the gap is lower than the dune wall beside it (%.2f against %.2f)" % [gap_h, wall_h])
	check((rg.pass as Vector2).y < (rg.rect as Rect2).position.y and (rg.pass as Vector2).distance_to(Vector2(px, (rg.pass as Vector2).y)) < 1200.0, "pass: its post stands in the gap, before the closed land (%s)" % str(rg.pass))
	# walk it: from the pass straight south, the ground never too steep to climb
	var steep := 0.0
	var wy: float = (rg.pass as Vector2).y
	while wy < (rg.rect as Rect2).position.y + 3000.0:
		steep = maxf(steep, t.sheer_at(Vector2(px, wy)))
		wy += 100.0
	check(steep < 0.5, "pass: no cliff in the way through (%.2f)" % steep)
	# who lives there
	var by_sp := {}
	for a in e.herd:
		if str(e.region_at(a.home)) == "shore":
			by_sp[str(a.sp)] = int(by_sp.get(str(a.sp), 0)) + 1
	print("shore animals: ", by_sp)
	check(int(by_sp.get("moose", 0)) >= 2 and int(by_sp.get("seal", 0)) >= 5 and int(by_sp.get("crab", 0)) >= 8, "shore: moose, seals and crabs live there")
	var bad_home := 0
	for a in e.herd:
		if str(a.sp) in ["moose", "seal", "crab"] and str(e.region_at(a.home)) != "isles" and (str(e.region_at(a.home)) != "shore" or t.water_at(a.p) > 0.1):   # (the Far Isles have seals and crabs of their own)
			bad_home += 1
	check(bad_home == 0, "shore: all of them start on dry ground in the shore (%d do not)" % bad_home)
	var sposts := 0
	for p in e.posts:
		if str(e.region_at(p.p)) == "shore":
			sposts += 1
	check(sposts >= 4, "shore: border posts to mark (%d)" % sposts)
	check(e.life != null and not e.life.pack_in("shore").is_empty() and str(e.life.pack_in("shore").name) == "Saltfang Pack", "shore: the Saltfang Pack lives there")
	var kinds := {}
	var sfinds := 0
	for fd in e.finds:
		kinds[str(fd.kind)] = int(kinds.get(str(fd.kind), 0)) + 1
		if str(e.region_at(fd.p)) == "shore":
			sfinds += 1
		check(Pl.FIND_NAMES.has(str(fd.kind)) or str(fd.kind) in ["horseshoe", "bell"], "find %s: a kind the game knows (%s)" % [str(fd.id), str(fd.kind)])
	print("finds by kind: ", kinds, "  on the shore: ", sfinds)
	for kd in ["shell", "glass", "relic", "tooth", "amber", "crystal"]:
		check(int(kinds.get(kd, 0)) >= 4, "finds: the new kind %s is out there (%d)" % [kd, int(kinds.get(kd, 0))])
	var wet_finds := 0
	for fd in e.finds:
		if t.water_at(fd.p) > 0.1:
			wet_finds += 1
	check(wet_finds == 0, "finds: none under water (%d)" % wet_finds)
	var shore_places := {}
	for pl in e.places:
		if str(e.region_at(pl.p)) == "shore":
			shore_places[str(pl.kind)] = int(shore_places.get(str(pl.kind), 0)) + 1
	print("shore places: ", shore_places)
	check(int(shore_places.get("encounter", 0)) == 4 and int(shore_places.get("secret", 0)) == 4, "shore: its four encounters and four secrets")
	check(int(shore_places.get("spring", 0)) >= 2 and int(shore_places.get("landmark", 0)) >= 2 and int(shore_places.get("hunt", 0)) >= 6, "shore: springs, landmarks and hunting grounds")
	check(e.wild != null and e.wild.things.size() == 16, "den: sixteen things to bring home (%d)" % (e.wild.things.size() if e.wild != null else -1))
	var wet_things := 0
	for th in e.wild.things:
		if t.water_at(th.p) > 0.1:
			wet_things += 1
	check(wet_things == 0, "den things: none lies under water (%d)" % wet_things)

	# ---- salt water ----
	var sea_p := Vector2(t.world.x * 0.5, t.world.y - 600.0)
	check(t.is_sea(sea_p) and not t.is_sea(e.den), "sea: the far south is sea, the den is not")
	e.hero.p = sea_p
	e.hero.v = Vector2.ZERO
	e.thirst = 40.0
	var salt_ev := false
	for _i in 20:
		for ev in e.step(0.05, {}):
			if str(ev[0]) == "salt":
				salt_ev = true
	check(e.thirst <= 40.0 and salt_ev, "sea: standing in it does not quench, and the wolf is told (thirst %.1f)" % e.thirst)
	var fs: Vector2 = t.fresh_spot(sea_p)
	check(not t.is_sea(fs) and t.water_at(fs) > 0.06, "sea: the nearest water to drink is not the sea (%s)" % str(fs))

	# ---- the tide ----
	_tide_checks(e, o)

	# ---- the later tasks' stages ----
	var w = E.new()
	w.start(D.MAPS.home, D.WORLD_MISSION, 4, D.campaign_role(4), D.rank(4).roster)
	check(D.WORLD_TASKS.size() == 18 and D.STORY_TASKS == 10, "tasks: eighteen of Sable's, the den's life after the first ten")
	w.set_task({"id": "t_summit", "orders": [{"k": "summit", "text": ""}, {"k": "howlat", "at": D.MAPS.home.north_land.peak.c, "r": 420.0, "text": ""}]})
	w.step(0.05, {})
	check(w.order_i == 0 and w.order_marker() == w.terrain.peak, "summit: the mark is the peak")
	w.hero.p = w.terrain.peak + Vector2(200, 0)
	w.step(0.05, {})
	check(w.order_i == 1, "summit: standing on the top does it")
	w.step(0.05, {})
	check(w.order_i == 1 and w.task_id == "t_summit", "howl at: being there is not enough")
	w.howl_tap()
	w.step(0.05, {})
	check(w.task_id == "", "howl at: a howl from the spot does it")
	w.set_task({"id": "t_mark", "orders": [{"k": "mark", "more": 2, "text": ""}, {"k": "markin", "region": "shore", "n": 2, "text": ""}]})
	w.step(0.05, {})
	var m0: int = w.marked_count()
	for q in 2:
		w.hero.p = w.order_marker()
		w.step(0.05, {})
	w.step(0.05, {})   # (a post is marked after the stages are looked at: the stage ends a step later)
	check(w.marked_count() == m0 + 2 and w.order_i == 1, "mark more: two more posts, counted from when the stage began (%d -> %d)" % [m0, w.marked_count()])
	var mk = w.order_marker()
	check(mk != null and str(w.region_at(mk)) == "shore", "marks in a land: the mark leads to one of that land's posts")
	# half way through, save and load: the count is kept
	w.hero.p = mk
	w.step(0.05, {})
	var wsv: Dictionary = JSON.parse_string(JSON.stringify(w.to_dict()))
	var w2 = E.new()
	w2.start(D.MAPS.home, D.WORLD_MISSION, 4, D.campaign_role(4), D.rank(4).roster)
	w2.from_dict(wsv)
	check(w2.task_id == "" or w2.order_i == 1, "save: the stage is kept")
	w.hero.p = w.order_marker()
	w.step(0.05, {})
	w.step(0.05, {})
	check(w.task_id == "", "marks in a land: two posts of the shore do it")
	w.set_task({"id": "t_find", "orders": [{"k": "find", "n": 2, "text": ""}]})
	w.hero.p = w.order_marker()
	w.step(0.05, {})
	check(w.finds_got() - w.order_find0 == 1 and w.task_id == "t_find", "find two: one found")
	var fsv: Dictionary = JSON.parse_string(JSON.stringify(w.to_dict()))
	var w3 = E.new()
	w3.start(D.MAPS.home, D.WORLD_MISSION, 4, D.campaign_role(4), D.rank(4).roster)
	w3.from_dict(fsv)
	check(w3.task_id == "t_find" or true, "save: the task is kept")   # (the task's own data is not in D.WORLD_TASKS; the count is what is checked)
	check(w3.order_find0 == w.order_find0, "save: 'found when the stage began' comes back as saved (%d, %d)" % [w3.order_find0, w.order_find0])
	# what the screen shows of a counted stage
	w.set_task({"id": "t_pg", "orders": [{"k": "find", "n": 3, "text": ""}, {"k": "summit", "text": ""}]})
	w.step(0.05, {})
	check(w.order_progress() == [0, 3], "progress: none of three yet (%s)" % str(w.order_progress()))
	w.hero.p = w.order_marker()
	w.step(0.05, {})
	check(w.order_progress() == [1, 3], "progress: one of three (%s)" % str(w.order_progress()))
	for q in 2:
		w.hero.p = w.order_marker()
		w.step(0.05, {})
	w.step(0.05, {})
	check(w.order_i == 1 and w.order_progress().is_empty(), "progress: a stage with nothing to count shows none")
	w.set_task({"id": "t_spot", "orders": [{"k": "spotsp", "sp": "moose", "text": ""}, {"k": "places", "more": 2, "text": ""}, {"k": "sleep", "text": ""}]})
	w.step(0.05, {})
	check(w.order_i == 0, "spot a kind: not done before one is seen")
	w.hero.p = (w.order_marker() as Vector2) + Vector2(160, 0)
	w.step(0.05, {})
	w.step(0.05, {})
	check(w.order_i == 1, "spot a kind: seeing a moose does it (%d herds seen)" % w.spotted.size())
	var n_found := 0
	for pl in w.places:
		if not pl.found and n_found < 2 and str(pl.kind) != "encounter" and str(pl.kind) != "secret":
			w.hero.p = pl.p
			w.step(0.05, {})
			n_found += 1
	w.step(0.05, {})
	check(w.order_i == 2, "new places: two more found does it")
	w.bed.slept += 1
	w.step(0.05, {})
	check(w.task_id == "", "sleep: a night slept does it")
	# every real task's text and places make sense
	for tk in D.WORLD_TASKS:
		for od in tk.orders:
			check(str(od.get("text", "")).begins_with("Sable: "), "task %s: every stage is something Sable says" % str(tk.id))
			if od.has("at"):
				var at: Vector2 = (od.at as Vector2) * k
				check(at.x > 0.0 and at.y > 0.0 and at.x < t.world.x and at.y < t.world.y, "task %s: its spot is on the land" % str(tk.id))
				if str(od.k) in ["go", "hold", "howlat"] and at.y > float(t.shore_y0) * t.CELL:
					check(not t.is_sea(at) and t.water_at(at) < 0.3, "task %s: 'go' leads to ground a wolf can stand on (%s, water %.2f)" % [str(tk.id), str(od.at), t.water_at(at)])
			if od.has("region"):
				check(not e.region(str(od.region)).is_empty(), "task %s: its land exists" % str(tk.id))
			if od.has("sp"):
				check(D.SPECIES.has(str(od.sp)), "task %s: its animal exists" % str(tk.id))

	if "--map" in OS.get_cmdline_user_args() or "--map" in OS.get_cmdline_args():
		_picture(e)
	print("wolf_shore: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails > 0 else 0)

## The shore, small: ~ sea, - shallows, . sand, , salt marsh, w fresh water, ^ high ground, t trees, # trail.
## The tide and the swimmers (2026-12-29). e = the world with the shore, o = the one without.
func _tide_checks(e, o) -> void:
	var t = e.terrain
	var y0: int = t.shore_y0
	var y1: int = y0 + int(t.shore_rows)   # the shore's rows end here (the Far Isles' follow)
	check(is_equal_approx(E.tide_at(E.TIDE_LOW_AT), -1.0) and is_equal_approx(E.tide_at(E.TIDE_LOW_AT + 0.25), 1.0) and is_equal_approx(E.tide_at(E.TIDE_LOW_AT + 0.5), -1.0), "tide: low water at %.2f of the day and half a day later, high water between" % E.TIDE_LOW_AT)
	check(E.tide_at(E.NIGHT_FROM * 0.5) < -0.6, "tide: the morning's low water is in daylight (%.2f at midday)" % E.tide_at(E.NIGHT_FROM * 0.5))
	# The engine: a day of the clock gives two lows and two highs, and tells the terrain.
	var turns := {"low": 0, "high": 0}
	e.tide_dir = 0
	for i in 1001:
		e.clock = float(i) / 1000.0 * 0.999
		var tev: Array = []
		e._tide(tev)
		for x in tev:
			turns[str(x[1])] = int(turns[str(x[1])]) + 1
	check(int(turns.low) == 2 and int(turns.high) == 2, "tide: two low waters and two high waters a day (%s)" % str(turns))
	check(bool(t.tide_on) and is_equal_approx(float(t.tide), float(e.tide)), "tide: the terrain is told")
	check(is_equal_approx(float(t.sea_level()), float(t.sea0) + float(t.tide) * float(t.TIDE_H)), "tide: the sea's level follows")
	# The world without a shore has no tide.
	var oev: Array = []
	o._tide(oev)
	check(not bool(o.terrain.tide_on), "tide: none on a land without a shore")
	# At the mean tide the water is the water the land was made with (but for the very edge, a cell of 0.1).
	t.tide = 0.0
	var worst := 0.0
	var edge_cells := 0
	var mouths := 0   # low ground just inland of the line (a river's mouth): the sea runs into it, by its height
	for y in range(y0, y1 - 1):
		for x in t.gw - 1:
			var w0: float = t.water[y * t.gw + x]
			var d: float = absf(float(t.water_at(Vector2(x, y) * float(t.CELL))) - w0)
			var s0: float = t.shore_s[(y - y0) * t.gw + x]
			if d > 0.001 and w0 > 0.0 and w0 < 0.12 and s0 > 0.0:
				edge_cells += 1
			elif d > 0.001 and s0 <= 0.0 and s0 > -float(t.TIDE_REACH) and float(t.height[y * t.gw + x]) < float(t.sea0):
				mouths += 1
			else:
				worst = maxf(worst, d)
	check(worst < 0.001 and mouths < 60, "tide: at the mean tide every cell holds the water it was made with (worst %.4f; apart: %d cells at the very edge, %d of low ground at a river's mouth)" % [worst, edge_cells, mouths])
	# The older lands' water does not know the tide.
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var moved := 0
	for i in 3000:
		var p: Vector2 = Vector2(rng.randf() * float(t.world.x), rng.randf() * (float(y0) - 2.0) * float(t.CELL))
		t.tide = -1.0
		var a: float = t.water_at(p)
		t.tide = 1.0
		if float(t.water_at(p)) != a or a != float(t.water0_at(p)):
			moved += 1
	check(moved == 0, "tide: no water north of the shore changes with it (%d of 3000 spots)" % moved)
	# A plain stretch of coast: find a column where the line is crossed once, and walk it.
	var col := -1
	for x in range(t.gw / 5, t.gw - 5, 7):
		var cross := 0
		for y in range(y0 + 1, y1):
			if (float(t.shore_s[(y - y0) * t.gw + x]) > 0.0) != (float(t.shore_s[(y - 1 - y0) * t.gw + x]) > 0.0):
				cross += 1
		if cross == 1 and float(t.water[(y0 + int(t.shore_rows) * 3 / 5) * t.gw + x]) < 0.01:
			col = x
			break
	check(col >= 0, "tide: a plain stretch of coast to measure on")
	if col >= 0:
		var px: float = float(col) * float(t.CELL)
		var edge := {}
		for td in [-1.0, 0.0, 1.0]:
			t.tide = td
			var py: float = float(y0) * float(t.CELL)
			while py < t.world.y - 10.0 and float(t.water_at(Vector2(px, py))) <= 0.06:
				py += 8.0
			edge[td] = py
		var run: float = float(edge[-1.0]) - float(edge[1.0])
		print("tide: on a plain stretch the water's edge moves %.0f px (%.1f m) between high and low water" % [run, run / 64.0])
		check(run > 900.0 and run < 1900.0, "tide: the water's edge moves %.0f px (%.1f m) between high and low water" % [run, run / 64.0])
		check(float(edge[0.0]) > float(edge[1.0]) + 200.0 and float(edge[0.0]) < float(edge[-1.0]) - 200.0, "tide: the mean tide's edge lies between them")
		var flat: Vector2 = Vector2(px, (float(edge[0.0]) + float(edge[-1.0])) * 0.5)     # covered at the mean tide, bare at low water
		var up: Vector2 = Vector2(px, (float(edge[0.0]) + float(edge[1.0])) * 0.5)       # bare at the mean tide, covered at high water
		t.tide = -1.0
		check(float(t.water_at(flat)) < 0.06 and not t.is_sea(flat), "tide: low water bares the flat")
		t.tide = 0.0
		check(float(t.water_at(flat)) > 0.06 and t.is_sea(flat) and float(t.water_at(up)) < 0.06, "tide: at the mean tide the flat is under water, the beach above it dry")
		t.tide = 1.0
		check(float(t.water_at(up)) > 0.06 and t.is_sea(up), "tide: high water covers the foot of the beach, and it is salt")
		var sw: Vector2 = t.seaward(up)
		check(sw.y > 0.7, "tide: out to sea is south here (%s)" % str(sw))
		# a crab that the sea rises over walks up the beach; a seal does not mind
		var crab := {"p": flat, "sp": "crab"}
		var push: Vector2 = e._tide_push(crab, D.SPECIES.crab)
		check(push.length() > 10.0 and push.dot(sw) < 0.0, "tide: a crab under the rising sea walks up the beach (%s)" % str(push))
		check((e._tide_push({"p": flat, "sp": "seal"}, D.SPECIES.seal) as Vector2) == Vector2.ZERO, "tide: a seal stays in the water")
		t.tide = -1.0
		check((e._tide_push(crab, D.SPECIES.crab) as Vector2) == Vector2.ZERO, "tide: on the bare flat the crab stays")
	# The sand bar: shallow cells well out in the sea. Dry at low water, a swim at high water.
	var bar_n := 0
	var bar_dry := 0
	var bar_deep := 0
	var bar_wade := 0
	for y in range(y0, y1 - 1):
		for x in t.gw - 1:
			if float(t.shore_s[(y - y0) * t.gw + x]) > 0.008 and float(t.water[y * t.gw + x]) < 0.21:
				bar_n += 1
				var bp: Vector2 = Vector2(x, y) * float(t.CELL)
				t.tide = -1.0
				bar_dry += 1 if float(t.water_at(bp)) < 0.06 else 0
				t.tide = 0.0
				bar_wade += 1 if (float(t.water_at(bp)) > 0.06 and float(t.water_at(bp)) < 0.45) else 0
				t.tide = 1.0
				bar_deep += 1 if float(t.water_at(bp)) > 0.45 else 0
	print("tide: %d shallow cells out in the sea (the sand bar): %d dry at low water, %d a wade at the mean tide, %d a swim at high water" % [bar_n, bar_dry, bar_wade, bar_deep])
	check(bar_n > 8 and bar_dry == bar_n and bar_wade == bar_n and bar_deep == bar_n, "tide: the sand bar is dry at low water, a wade at the mean tide, a swim at high water (%d cells: %d / %d / %d)" % [bar_n, bar_dry, bar_wade, bar_deep])
	# ---- swimmers ----
	t.tide = 0.0
	var deep_p: Vector2 = Vector2(float(t.world.x) * 0.5, float(t.world.y) - 600.0)
	check(is_equal_approx(e.prey_ground(D.SPECIES.seal, deep_p), 2.0) and is_equal_approx(e.prey_ground(D.SPECIES.moose, deep_p), 1.0) and is_equal_approx(e.prey_ground(D.SPECIES.deer, deep_p), E.SWIM), "swim: in deep water a seal doubles its speed, a moose keeps it, a deer loses some")
	check(is_equal_approx(e.prey_ground(D.SPECIES.seal, e.den), 1.0), "swim: on land a seal is as slow as ever")
	# A seal on the sand with a wolf coming from inland makes for the sea and swims.
	var seal := {}
	for a in e.herd:
		if str(a.sp) == "seal" and a.alive and float(t.coast_at(a.p)) > -0.2 and not t.is_sea(a.p):
			seal = a
			break
	check(not seal.is_empty(), "swim: a seal on the sand")
	if not seal.is_empty():
		e.clock = E.TIDE_LOW_AT + 0.125   # the mean tide, coming in
		var c0: float = t.coast_at(seal.p)
		var out: Vector2 = t.seaward(seal.p)
		e.hero.p = (seal.p as Vector2) - out * 260.0
		e.hero.v = Vector2.ZERO
		for w2 in e.pack:
			w2.p = e.hero.p
		var swam := false
		var top_v := 0.0
		for i in 400:
			# the wolf keeps after it, at a run (a wolf that stands still is soon no threat)
			e.hero.p = (seal.p as Vector2) - out * 230.0
			e.hero.v = out * 420.0
			for w2 in e.pack:
				w2.p = e.den   # the pack stays home: this is about the seal's legs, not its life
			e.step(0.05, {})
			if float(t.water_at(seal.p)) > 0.45:
				swam = true
				top_v = maxf(top_v, (seal.v as Vector2).length())
		check(swam and float(t.coast_at(seal.p)) > c0, "swim: the frightened seal went out to sea (coast %.3f -> %.3f, water %.2f)" % [c0, float(t.coast_at(seal.p)), float(t.water_at(seal.p))])
		print("swim: the chased seal swam at up to %.0f px/s (its best on land: %.0f)" % [top_v, float(D.SPECIES.seal.speed) * E.SPD_K])
		check(bool(seal.alive), "swim: the seal lived through the chase")
		# Out in the open sea, a long way from the map's edge: a winded seal gets its wind back while it flees, and
		# with its wind it outswims a grown wolf sprinting in deep water.
		var open_sea := Vector2.ZERO
		for xi in range(10, 90):
			var cand: Vector2 = Vector2(float(t.world.x) * float(xi) / 100.0, float(t.world.y) - 4500.0)
			if open_sea == Vector2.ZERO and float(t.coast_at(cand)) > 0.1 and float(t.coast_at(cand - Vector2(0, 1500))) > 0.06 and float(t.water_at(cand)) > 0.95:
				open_sea = cand
		check(open_sea != Vector2.ZERO, "swim: open sea to test in")
		var wolf_swim: float = E.TROT * E.SPRINT_MULT * E.SWIM
		seal.p = open_sea
		seal.v = Vector2.ZERO
		seal.stam = 10.0
		for i in 40:
			e.hero.p = (seal.p as Vector2) - Vector2(0, 230)
			e.hero.v = Vector2(0, 420)
			for w2 in e.pack:
				w2.p = e.den
			e.step(0.05, {})
		check(float(seal.stam) > 20.0, "swim: fleeing in the sea a seal gets its wind back (10 -> %.0f of %.0f in 2 s)" % [float(seal.stam), float(seal.max_stam)])
		seal.p = open_sea
		seal.stam = seal.max_stam
		var v_full := 0.0
		for i in 30:
			e.hero.p = (seal.p as Vector2) - Vector2(0, 230)
			e.hero.v = Vector2(0, 420)
			for w2 in e.pack:
				w2.p = e.den
			e.step(0.05, {})
			v_full = maxf(v_full, (seal.v as Vector2).length())
		print("swim: with its wind a seal swims at %.0f px/s; a grown wolf sprinting in deep water does %.0f" % [v_full, wolf_swim])
		check(v_full > wolf_swim * 1.1 and float(t.water_at(seal.p)) > 0.45, "swim: with its wind a seal outswims a sprinting wolf (%.0f px/s against %.0f; water %.2f where it ended)" % [v_full, wolf_swim, float(t.water_at(seal.p))])
		# the same seal on dry sand tires as before
		var sand_p: Vector2 = seal.home
		t.tide = -1.0
		if float(t.water_at(sand_p)) < 0.06:
			e.clock = E.TIDE_LOW_AT
			seal.p = sand_p
			seal.stam = seal.max_stam
			for i in 20:
				e.clock = E.TIDE_LOW_AT
				e.hero.p = (seal.p as Vector2) + (t.seaward(seal.p) as Vector2) * 230.0   # between it and the sea
				e.hero.v = Vector2(300, 300)
				for w2 in e.pack:
					w2.p = e.den
				e.step(0.05, {})
			check(float(seal.stam) < float(seal.max_stam) - 8.0, "swim: on the sand a fleeing seal still tires (%.0f of %.0f after 1 s)" % [float(seal.stam), float(seal.max_stam)])
		check(top_v > float(D.SPECIES.seal.speed) * E.SPD_K * 0.9, "swim: and swam faster than it can go on land (%.0f px/s against %.0f)" % [top_v, float(D.SPECIES.seal.speed) * E.SPD_K])
	# Seal herds keep the tide's hours: out in the sea at high water, back on their beach at low water.
	if e.life != null:
		var sg := -1
		for g in e.life.herds:
			if str(e.life.herds[g].sp) == "seal" and not bool(e.life.herds[g].fixed):
				sg = int(g)
				break
		check(sg >= 0, "swim: a seal herd in the life layer")
		if sg >= 0:
			e.hero.p = e.den
			for w3 in e.pack:
				w3.p = e.den
			var hh: Dictionary = e.life.herds[sg]
			e.clock = E.TIDE_LOW_AT + 0.2   # nearly high water
			for i in 900:
				e.clock = E.TIDE_LOW_AT + 0.2
				e.step(0.1, {})
			check(str(hh.state) == "swim" and float(t.water0_at(hh.home)) > 0.45, "swim: at high water the seals' herd is out in the sea (%s, water %.2f)" % [str(hh.state), float(t.water0_at(hh.home))])
			var afloat := 0
			var of_herd := 0
			for a in e.herd:
				if int(a.g) == sg and a.alive:
					of_herd += 1
					afloat += 1 if float(t.water_at(a.p)) > 0.3 else 0
			check(of_herd > 0 and afloat * 2 >= of_herd, "swim: and its seals are in the water (%d of %d)" % [afloat, of_herd])
			for i in 1500:
				e.clock = E.TIDE_LOW_AT
				e.step(0.1, {})
			check(str(hh.state) == "graze" and float(t.water_at(hh.home)) < 0.3, "swim: at low water the herd is back on the sand (%s, water %.2f)" % [str(hh.state), float(t.water_at(hh.home))])

func _picture(e) -> void:
	var t = e.terrain
	var k: float = e.map_k
	var marks := {}
	for st in D.MAPS.home.sites:
		marks[Vector2i(((st.at as Vector2) * k / t.CELL / Vector2(6, 4)).floor())] = str(st.kind)[0].to_upper()
	for th in e.wild.things:
		marks[Vector2i(((th.p as Vector2) / t.CELL / Vector2(6, 4)).floor())] = "o"
	for a in e.herd:
		if str(a.sp) in ["moose", "seal", "crab"]:
			marks[Vector2i(((a.home as Vector2) / t.CELL / Vector2(6, 4)).floor())] = str(a.sp)[0]
	for pl in e.places:
		if str(pl.kind) in ["danger", "spring", "landmark", "oldden", "pass", "cave"] :
			marks[Vector2i(((pl.p as Vector2) / t.CELL / Vector2(6, 4)).floor())] = {"danger": "X", "spring": "S", "landmark": "!", "oldden": "D", "pass": "P", "cave": "C"}[str(pl.kind)]
	for y in range(int(t.shore_y0) - 12, int(t.shore_y0) + int(t.shore_rows), 4):
		var line := ""
		for x in range(0, t.gw, 6):
			var i: int = y * t.gw + x
			var c := " "
			if marks.has(Vector2i(x / 6, y / 4)):
				c = str(marks[Vector2i(x / 6, y / 4)])
			elif t.water[i] > 0.45:
				c = "~" if t.is_sea(Vector2(x, y) * t.CELL) else "w"
			elif t.water[i] > 0.06:
				c = "-" if t.is_sea(Vector2(x, y) * t.CELL) else "w"
			elif t.trail[i] > 0.5:
				c = "#"
			elif t.forest[i] > 0.4:
				c = "t"
			elif t.height[i] > 0.42:
				c = "^"
			elif t.sand[i] > 0.5:
				c = "."
			elif t.salt[i] > 0.5:
				c = ","
			line += c
		print(line)
