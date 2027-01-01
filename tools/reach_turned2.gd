extends SceneTree

## Turned (3D): can she get to everything? Builds each place without the story and searches a way on foot from every
## spawn to every thing she can use (and to every marked spot of the people), round the same bodies the game uses.
##   godot --headless --path . --script res://tools/reach_turned2.gd [-- area ...]

const Area = preload("res://scripts/games/turned2/turned2_area.gd")
const Plans = preload("res://scripts/games/turned2/turned2_plans.gd")
const Hatches = preload("res://scripts/games/turned2/turned2_hatches.gd")
const Folk = preload("res://scripts/games/turned2/turned2_folk.gd")
const Data = preload("res://scripts/games/turned2/turned2_folk_data.gd")
const Mats = preload("res://scripts/games/turned2/turned2_mats.gd")
const City = preload("res://scripts/games/turned2/turned2_city.gd")
const Act4 = preload("res://scripts/games/turned2/turned2_act4.gd")
const CELL := 0.2
## Closed on purpose: using this thing sets her down at that spawn (the bent rail of the park fence).
const THROUGH := {"park_rail": "in_park", "park_rail_in": "out_park"}

var fails := 0

func _initialize() -> void:
	_run()

func _run() -> void:
	# never on a real player's folder: it is signed in, and what a bot earns would go to the live server as awards
	if FileAccess.file_exists("user://auth_session.json"):
		print("REFUSED: this is a real user folder. Run with APPDATA set to an empty folder (as hub.py boxes does).")
		quit(2)
		return
	var ids: Array = Array(OS.get_cmdline_user_args())
	if ids.is_empty():
		ids = Plans.OF.keys()
	var mats := Mats.new()
	mats.setup(0, [])
	var hold := Node3D.new()
	root.add_child(hold)
	for id in ids:
		var t0 := Time.get_ticks_msec()
		var a := Area.new()
		var plan: Object = Plans.planner(id)
		plan.plan(a, id)
		if a.low < 0.0:
			a.planner = plan
		a.finish(mats, ThemeDB.fallback_font)
		hold.add_child(a)
		_of = a
		_known = {}
		if a.things.has("market_shut"):                                   # the gate stands open, as in the game's days
			for c in a.things["market_shut"].find_children("*", "CollisionShape3D", true, false):
				c.disabled = true
		var finds := []                                                   # what lies about in the city, the lamps, the dog, the blood
		for d in [City.FLOWERS.get(id, {}), City.CUTTINGS.get(id, {})]:
			for k in d:
				finds.append([k, d[k][0] if d[k] is Array else d[k], 0.8])
		for c in City.CATS.get(id, []):
			finds.append(["cat", c[0], 1.3])
		for h in Hatches.ALL:                                     # the lids in the streets, the ladders under them
			var q: Array = Hatches.ALL[h]
			if id == q[0]:
				finds.append(["lid " + h, Vector3(q[1].x, 0, q[1].y), 0.6])
			elif id == "sewer":
				finds.append(["ladder " + h, Vector3(q[3].x, 0, q[3].y), 0.3])
		if id in Plans.CITY + ["sewer"]:                         # every front door, and wherever somebody stands or sits
			for n in Folk.book().nodes:
				if Folk.house_in(n) == id:
					finds.append([n, Vector3(Folk.node_at(n).x, 0, Folk.node_at(n).y), 1.7])
			for i in a.singles:                                           # (the park's gate stands open by day)
				if i == "park_gate_shut" and a.things.has(i):
					for c in a.things[i].find_children("*", "CollisionShape3D", true, false):
						c.disabled = true
		if id == "street":
			for k in City.LEAF_AT:
				finds.append([k, Vector3(City.LEAF_AT[k].x, 0, minf(City.LEAF_AT[k].z, 41.2)), 0.8])
			finds.append(["duke", City.DUKE_AT, 1.8])
			for q in Act4.TRAIL:
				finds.append(["blood", q, 1.0])
		for i in 3:
			await physics_frame
		for s in _story_places(id):
			if not a.spawns.has(s):
				_bad(id, "the story file sends her to '%s', which is not there" % s)
		var walks: Array = []
		var faults: Array = []                                            # of each walk: what cannot be reached (the same for every spawn on it)
		var t1 := Time.get_ticks_msec()
		for s in a.spawns:
			if s in ["bed", "witness", "witness_shop", "keeper_stool"]:
				continue
			var p: Vector3 = a.spawns[s][0]
			var from := _cell(p)
			if not _free(a, from):
				var bodies := _what(a, p)
				_bad(id, "spawn '%s' %s stands in something: %s" % [s, str(p), bodies])
			var at := -1                                                  # (a walk that already came past here is the same walk)
			for i in walks.size():
				if walks[i].has(from):
					at = i
			if at < 0:
				var seen := _flood(a, from)
				for it in a.interacts:                                    # she can reach the gap: the other side counts too
					if THROUGH.has(it.id) and _near(seen, it.pos, float(it.r) * 0.8):
						seen.merge(_flood(a, _cell(a.spawns[THROUGH[it.id]][0])))
				var miss: Array = []
				for it in a.interacts:
					if not _near(seen, it.pos, float(it.r) * 0.8):
						miss.append("she cannot reach '%s' %s" % [it.id, str(it.pos)])
				for f in finds:
					if not _near(seen, f[1], f[2]):
						miss.append("she cannot reach the find '%s' %s" % [f[0], str(f[1])])
				if a.paths.has("road"):
					for q in a.paths["road"]:
						if not _near(seen, q, 1.0):
							miss.append("the road is blocked at %s" % str(q))
							break
				at = walks.size()
				walks.append(seen)
				faults.append(miss)
			var seen: Dictionary = walks[at]
			for m in faults[at]:
				_bad(id, "from '%s' %s" % [s, m])
			print(id, " from ", s, ": ", seen.size(), " cells, ", a.interacts.size(), " things")
		var most := 0
		for w in walks:
			most = maxi(most, w.size())
		if OS.get_environment("REACH_MAP") != "":                          # a picture of it, a pixel a cell
			var im := Image.create(1300, 1300, false, Image.FORMAT_L8)
			for w in walks:
				for q in w:
					im.set_pixel(clampi(q.x + 630, 0, 1299), clampi(q.y + 510, 0, 1299), Color.WHITE)
			im.save_png(OS.get_environment("REACH_MAP").path_join(id + ".png"))
		print("GROUND %s: %d m2 to walk on (built in %.1f s, walked in %.1f s)" % [id, roundi(most * CELL * CELL), (t1 - t0) * 0.001, (Time.get_ticks_msec() - t1) * 0.001])
		a.queue_free()
		await process_frame
	print("REACH ", "OK" if fails == 0 else "%d FAULTS" % fails)
	quit(1 if fails else 0)

## The spawns of a place that the scenes name ("area:<id>:<spawn>" in the dialogue file).
func _story_places(id: String) -> Array:
	var got := {}
	var re := RegEx.create_from_string("\"area:%s:([a-z0-9_]+)\"" % id)
	for m in re.search_all(FileAccess.get_file_as_string("res://scripts/games/turned2/turned2_dialogues.json")):
		got[m.get_string(1)] = true
	return got.keys()

func _bad(id: String, msg: String) -> void:
	fails += 1
	print("FAIL ", id, ": ", msg)

## A cell is x, z and the floor (0, or -1 for the ground floor of a house with two).
func _cell(p: Vector3) -> Vector3i:
	return Vector3i(roundi(p.x / CELL), roundi(p.z / CELL), -1 if _of != null and _of.below(p) else 0)

var _known := {}
var _of: Area = null

func _free(a: Area, c: Vector3i) -> bool:
	if not _known.has(c):
		var p := _at(a, c)
		_known[c] = a.bounds.has_point(p + Vector3(0, 0.5, 0)) and a.is_free(p, 0.28)
	return _known[c]

func _what(a: Area, p: Vector3) -> String:
	return "bounds" if not a.bounds.has_point(p + Vector3(0, 0.5, 0)) else "a body"

func _at(a: Area, c: Vector3i) -> Vector3:
	var p := Vector3(c.x * CELL, a.low if c.z < 0 else 0.0, c.y * CELL)
	p.y = a.ground(p)
	return p

func _flood(a: Area, from: Vector3i) -> Dictionary:
	var seen := {from: true}
	var todo: Array[Vector3i] = [from]
	while not todo.is_empty() and seen.size() < 300000:
		var c: Vector3i = todo.pop_back()
		var h := _at(a, c).y
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			var next := Vector3((c.x + d.x) * CELL, h, (c.y + d.y) * CELL)      # (on the stairs the floor under her changes as she walks)
			next.y = a.ground(next)
			if absf(next.y - h) > 0.5:                                       # a step nobody takes
				continue
			var q := _cell(next)
			if not seen.has(q) and _free(a, q):
				seen[q] = true
				todo.append(q)
	return seen

func _near(seen: Dictionary, p: Vector3, r: float) -> bool:
	var n := int(r / CELL) + 1
	var c := _cell(p)
	for x in range(-n, n + 1):
		for z in range(-n, n + 1):
			if seen.has(c + Vector3i(x, z, 0)) and Vector2((c.x + x) * CELL - p.x, (c.y + z) * CELL - p.z).length() <= r:
				return true
	return false
