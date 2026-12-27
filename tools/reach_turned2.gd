extends SceneTree

## Turned (3D): can she get to everything? Builds each place without the story and searches a way on foot from every
## spawn to every thing she can use (and to every marked spot of the people), round the same bodies the game uses.
##   godot --headless --path . --script res://tools/reach_turned2.gd [-- area ...]

const Area = preload("res://scripts/games/turned2/turned2_area.gd")
const Rooms = preload("res://scripts/games/turned2/turned2_rooms.gd")
const Town = preload("res://scripts/games/turned2/turned2_town.gd")
const Act2Rooms = preload("res://scripts/games/turned2/turned2_act2_rooms.gd")
const Mats = preload("res://scripts/games/turned2/turned2_mats.gd")
const CELL := 0.2
const SPLIT := {"house_down": ["cellar"], "cigar_shop": []}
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
		ids = ["house", "house_down", "street", "bar", "bakery", "harbor", "cigar_shop", "night_road", "priest_house", "greenhouse"]
	var mats := Mats.new()
	mats.setup(0, [])
	var hold := Node3D.new()
	root.add_child(hold)
	for id in ids:
		var a := Area.new()
		(Town if id in ["street", "harbor", "night_road"] else (Act2Rooms if id in ["priest_house", "greenhouse"] else Rooms)).new().plan(a, id)
		a.finish(mats, ThemeDB.fallback_font)
		hold.add_child(a)
		for i in 3:
			await physics_frame
		for s in _story_places(id):
			if not a.spawns.has(s):
				_bad(id, "the story file sends her to '%s', which is not there" % s)
		for s in a.spawns:
			if s in ["bed", "witness", "witness_shop", "keeper_stool"]:
				continue
			var p: Vector3 = a.spawns[s][0]
			var from := _cell(p)
			if not _free(a, from):
				var bodies := _what(a, p)
				_bad(id, "spawn '%s' %s stands in something: %s" % [s, str(p), bodies])
			var seen := _flood(a, from)
			for it in a.interacts:                                        # she can reach the gap: the other side counts too
				if THROUGH.has(it.id) and _near(seen, it.pos, float(it.r) * 0.8):
					seen.merge(_flood(a, _cell(a.spawns[THROUGH[it.id]][0])))
			for it in a.interacts:
				if not _near(seen, it.pos, float(it.r) * 0.8):
					_bad(id, "from '%s' she cannot reach '%s' %s" % [s, it.id, str(it.pos)])
			if a.paths.has("road"):
				for q in a.paths["road"]:
					if not _near(seen, q, 1.0):
						_bad(id, "the road is blocked at %s" % str(q))
						break
			print(id, " from ", s, ": ", seen.size(), " cells, ", a.interacts.size(), " things")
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

func _cell(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x / CELL), roundi(p.z / CELL))

var _known := {}
var _of: Object = null

func _free(a: Area, c: Vector2i) -> bool:
	if _of != a:
		_of = a
		_known = {}
	if not _known.has(c):
		var p := Vector3(c.x * CELL, 0, c.y * CELL)
		p.y = a.ground(p)
		_known[c] = a.bounds.has_point(p + Vector3(0, 0.5, 0)) and a.is_free(p, 0.28)
	return _known[c]

func _what(a: Area, p: Vector3) -> String:
	return "bounds" if not a.bounds.has_point(p + Vector3(0, 0.5, 0)) else "a body"

func _flood(a: Area, from: Vector2i) -> Dictionary:
	var seen := {from: true}
	var todo: Array[Vector2i] = [from]
	while not todo.is_empty() and seen.size() < 300000:
		var c: Vector2i = todo.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = c + d
			if not seen.has(q) and _free(a, q):
				seen[q] = true
				todo.append(q)
	return seen

func _near(seen: Dictionary, p: Vector3, r: float) -> bool:
	var n := int(r / CELL) + 1
	var c := _cell(p)
	for x in range(-n, n + 1):
		for z in range(-n, n + 1):
			if seen.has(c + Vector2i(x, z)) and Vector2((c.x + x) * CELL - p.x, (c.y + z) * CELL - p.z).length() <= r:
				return true
	return false
