extends RefCounted

## Turned (3D): the people of the city once the story lets her go where she likes (docs/claude/turned2.md, "The folk"). Everybody in
## turned2_folk_data.gd has a home, a place of work, hours, and somewhere they go besides. Where somebody is follows from the clock
## alone: a day is a row of stretches (at a place, on the way, at home), so nobody has to be moved while nobody looks, and after a
## night's sleep or a ride in the cab everybody simply is where they are at that hour. Only those near her have a figure.
##
## The ways between the doors are worked out beforehand (tools/turned2_ways.gd -> games/turned2/ways.json). turned2_city.gd owns this.

const T = preload("res://scripts/games/turned2/turned2_tuning.gd")
const Text = preload("res://scripts/games/turned2/turned2_text.gd")
const TSfx = preload("res://scripts/games/turned2/turned2_sfx.gd")
const Data = preload("res://scripts/games/turned2/turned2_folk_data.gd")
const Tunnels = preload("res://scripts/games/turned2/turned2_tunnels.gd")
const Walker = preload("res://scripts/games/turned2/turned2_walker.gd")
const Small = preload("res://scripts/games/turned2/turned2_small.gd")
const PEOPLE_DIR := "res://games/turned2/people/"
const BOOK := "res://games/turned2/ways.json"

const PACE := 1.15                     # metres a second
const HOUR := 60.0                     # seconds of play to an hour while she roams (turned2_sun_clock.gd day_s = 24 of them)
const OUTDOOR := ["street", "works", "hill", "rail", "harbor", "sewer"]
const APART := ["", "harbor", "sewer"]       # places whose metres are not the streets' (ways.json: the fourth number of a node)
const FAR := [28.0, 42.0, 60.0, 70.0]
const CROWD := [7, 12, 20, 28]         # how many of them are seen at once

var world
var city
var _days := {}                        # pid -> [day, variant, stretches]
var _legs := {}                        # pid -> {"key", "s", "lat", "since"}: how far the figure really is
var _figures := {}                     # pid -> walker
var _dist := {}                        # pid -> metres from her, INF = not out of doors here
var _ids: Array = []
var _turn := 0
var _pick := 0.0
var _asked := {}
var _grid: AStarGrid2D = null          # the floor of the room she is in
var _shown_out := false
var _pinned := {}                      # who a scene needs, whatever the clock says

func _init(p_world, p_city) -> void:
	world = p_world
	city = p_city

func on() -> bool:
	return city.act.roams()

func has(f: String) -> bool:
	return world.engine.has_flag(f)

# ---------------------------------------------------------------- the ways

static var _book := {}

static func book() -> Dictionary:
	if _book.is_empty():
		var raw = JSON.parse_string(FileAccess.get_file_as_string(BOOK)) if FileAccess.file_exists(BOOK) else {}
		_book = {"nodes": {}, "ways": {}, "rounds": {}}
		if raw is Dictionary and raw.has("nodes"):
			for n in raw.nodes:
				var p := Vector2(raw.nodes[n][0], raw.nodes[n][1])
				_book.nodes[n] = [p, float(raw.nodes[n][2]), APART[int(raw.nodes[n][3])] if raw.nodes[n][3] > 0.0 else _side(p)]
			for kind in ["ways", "rounds"]:
				for k in raw[kind]:
					var a: Array = raw[kind][k]
					var p := PackedVector2Array()
					for i in a.size() / 2:
						p.append(Vector2(a[i * 2], a[i * 2 + 1]))
					_book[kind][k] = measured(p)
	return _book

## [points, how far along the way each of them is]
static func measured(p: PackedVector2Array) -> Array:
	var l := PackedFloat32Array([0.0])
	for i in range(1, p.size()):
		l.append(l[i - 1] + p[i].distance_to(p[i - 1]))
	return [p, l]

static func _back(w: Array) -> Array:
	var p: PackedVector2Array = (w[0] as PackedVector2Array).duplicate()
	p.reverse()
	return measured(p)

static func way(a: String, z: String) -> Array:
	if a == z:
		return []
	var b := book()
	var k := a + ">" + z
	if b.ways.has(k):
		return b.ways[k]
	if b.ways.has(z + ">" + a):
		b.ways[k] = _back(b.ways[z + ">" + a])
		return b.ways[k]
	return []

static func length(w: Array) -> float:
	return 0.0 if w.is_empty() else (w[1] as PackedFloat32Array)[-1]

## [point, direction] s metres along a way.
static func along(w: Array, s: float) -> Array:
	var p: PackedVector2Array = w[0]
	var l: PackedFloat32Array = w[1]
	var i := clampi(l.bsearch(s) - 1, 0, p.size() - 2)
	var d := p[i + 1] - p[i]
	var n := maxf(l[i + 1] - l[i], 0.0001)
	return [p[i] + d * clampf((s - l[i]) / n, 0.0, 1.0), d / n]

## The point out of doors that belongs to a stop.
static func node_of(at: String) -> String:
	if at.begins_with("@"):
		return at.substr(1)
	var what := at.get_slice(":", 0)
	match what:
		"in", "visit":
			return at.get_slice(":", 1)
		"front", "walk":
			return at
	return Data.ROOMS[what][0]

static func outdoors(at: String) -> bool:
	return at.begins_with("@") or at.begins_with("front:") or at.begins_with("walk:")

## Everything turned2_ways.gd has to find: {"nodes": [...], "ways": [[key, from, to]], "rounds": [...]}
static func needed() -> Dictionary:
	var nodes := {}
	var ways := {}
	var rounds := {}
	for pid in Data.PEOPLE:
		var home: String = Data.PEOPLE[pid].h
		nodes[home] = true
		for v in ["", "go", "done", "lit"]:
			var row: Array = []
			for day in range(1, 16):
				row.append_array(stops(pid, day, v))
			for i in row.size():
				var n := node_of(row[i][2])
				nodes[n] = true
				if n.begins_with("walk:"):
					rounds[n.substr(5)] = true
				for m in [home, node_of(row[i + 1][2]) if i + 1 < row.size() else home]:
					if m != n and not ways.has(m + ">" + n):
						ways[n + ">" + m] = [n, m]
	return {"nodes": nodes.keys(), "ways": ways, "rounds": rounds.keys()}

# ---------------------------------------------------------------- the hours

static func sunday(day: int) -> bool:
	return posmod(day - 1, 7) == 2

## What somebody has to do on a day (1 = a Friday). variant: how an errand has changed it.
static func stops(pid: String, day: int, variant: String = "") -> Array:
	var q: Dictionary = Data.PEOPLE[pid]
	match pid:
		"thief":
			return [[19.2, 29.4, "@flour_boy"]] if variant == "go" else ([[15.0, 18.6, "@flour_boy"]] if variant == "done" and not sunday(day) else [])
		"bench_man":
			if variant == "go":
				return [[9.0, 13.0, "@bench_mill"], [18.6, 29.6, "@bench_quay"]]
			if variant == "lit":                                # somebody has lit the lamp over his bench
				return [[9.0, 13.0, "@bench_mill"], [18.6, 23.6, "@bench_read"]]
	if sunday(day):
		return q.get("s", [])
	if q.has("shop"):
		var d: String = q.shop[0]
		var a: float = q.shop[1]
		var z: float = q.shop[2]
		var m := roundf((a + z) * 0.5)
		return [[a, a + 0.8, "front:" + d], [a + 0.8, m, "in:" + d], [m, m + 0.9, "front:" + d], [m + 0.9, z, "in:" + d]] + q.get("after", [])
	return q.o if q.has("o") and day % 2 == 0 else q.get("w", [])

func _variant(pid: String) -> String:
	match pid:
		"thief":
			var f: String = world.engine.quest("flour")
			return f if f == "go" else ("done" if f.begins_with("done") else "")
		"bench_man":
			if has("lamp_quay"):
				return "lit"
			return "go" if world.engine.quest("lamps") == "go" and not has("lamp_left") else ""
	return ""

## Hours it takes from one place to another.
static func hours(a: String, z: String) -> float:
	return length(way(a, z)) / PACE / HOUR

## The stretches of three days round `day`, in hours from its midnight: [from, to, "at" | "way" | "home", where | [from, to]].
static func stretches(pid: String, day: int, variant: String = "") -> Array:
	var home: String = Data.PEOPLE[pid].h
	var row: Array = []
	for d in [-1, 0, 1]:
		for q in stops(pid, day + d, variant):
			row.append([q[0] + d * 24.0, q[1] + d * 24.0, q[2]])
	var out: Array = []
	for i in row.size():
		var a: Array = row[i]
		if i == 0:
			out.append([-INF, a[0], "home", ""])
		if i == row.size() - 1:
			out.append([a[0], a[1], "at", a[2]])
			out.append([a[1], INF, "home", ""])
			break
		var b: Array = row[i + 1]
		var na := node_of(a[2])
		var nb := node_of(b[2])
		var there := hours(na, home)
		var back := hours(home, nb)
		var gap: float = b[0] - a[1]
		if gap > there + back + 0.35:
			out.append([a[0], a[1], "at", a[2]])
			if there > 0.0:
				out.append([a[1], a[1] + there, "way", [na, home]])
			out.append([a[1] + there, b[0] - back, "home", ""])
			if back > 0.0:
				out.append([b[0] - back, b[0], "way", [home, nb]])
		else:
			var d := hours(na, nb)
			var leave := maxf(a[1], b[0] - d)
			out.append([a[0], leave, "at", a[2]])
			if d > 0.0:
				out.append([leave, leave + d, "way", [na, nb]])
			b[0] = maxf(b[0], leave + d)
	if out.is_empty():
		out.append([-INF, INF, "home", ""])
	return out

func now_h() -> float:
	return world.clock.hour

## What somebody does now: {"do": "at" | "way" | "home", "at", "s", "way", "key", "from", "to"}.
func state(pid: String) -> Dictionary:
	var day: int = world.clock.day
	var v := _variant(pid)
	if not _days.has(pid) or _days[pid][0] != day or _days[pid][1] != v:
		_days[pid] = [day, v, stretches(pid, day, v)]
	return at_hour(_days[pid][2], now_h())

static func at_hour(row: Array, t: float) -> Dictionary:
	for q in row:
		if t >= q[0] and t < q[1]:
			match q[2]:
				"way":
					var w := way(q[3][0], q[3][1])
					return {"do": "way", "way": w, "key": q[3][0] + ">" + q[3][1], "from": q[3][0], "to": q[3][1], "s": minf((t - q[0]) * HOUR * PACE, length(w)), "left": q[1] - t, "at": ""}
				"at":
					var st := {"do": "at", "at": q[3], "left": q[1] - t}
					if (q[3] as String).begins_with("walk:"):          # as many rounds as fit, so that he ends where he began
						var r: Array = book().rounds.get((q[3] as String).substr(5), [])
						if not r.is_empty():
							var ln := length(r)
							var whole: float = (q[1] - q[0]) * HOUR * PACE
							var pace := maxf(1.0, roundf(whole / ln)) * ln / whole
							st.merge({"way": r, "key": q[3], "s": fmod((t - q[0]) * HOUR * PACE * pace, ln), "pace": pace})
					return st
			break
	return {"do": "home", "at": ""}

func asleep(pid: String) -> bool:
	var z: Array = Data.PEOPLE[pid].z
	var h: float = now_h()
	return h >= z[0] and h < z[1] if z[0] < z[1] else h >= z[0] or h < z[1]

## Is there such a person at all, on this road and still?
func lives(pid: String) -> bool:
	var q: Dictionary = Data.PEOPLE[pid]
	return not has("dead:" + pid) and (not q.has("road") or q.road == world.engine.path)

## Whoever died of her is back after three days (bite.back_h), as if nothing had been, and says one thing about it (owner 2027-01-01:
## "all NPCs respawn after 3 days game time, except if their death is part of the storyline"; whom the story kills never has this flag).
func _returns() -> void:
	var t: float = world.clock.day * 24.0 + world.clock.hour
	for f in world.engine.flags.keys():
		if not (f as String).begins_with("dead:"):
			continue
		if world.engine.flags[f] is bool:                          # (a save from before pack 6 does not know when)
			world.engine.flags[f] = t
		elif t - float(world.engine.flags[f]) >= T.f("bite.back_h"):
			world.engine.clear_flag(f)
			world.engine.set_flag("back:" + (f as String).get_slice(":", 1))
			_days.erase((f as String).get_slice(":", 1))

static func id_of(pid: String) -> String:
	return Data.PEOPLE[pid].get("id", pid)

## Which place a door or a spot belongs to: one of OUTDOOR.
static func house_in(node: String) -> String:
	return book().nodes[node][2] if book().nodes.has(node) else ""

static func node_at(n: String) -> Vector2:
	return book().nodes.get(n, [Vector2.ZERO, 0.0])[0]

static func _side(p: Vector2) -> String:
	return Tunnels.side(p.x, p.y)

## Where somebody is to be seen out of doors now: [place, Vector2, yaw]; [] behind some door.
func seen_at(pid: String) -> Array:
	var st := state(pid)
	var apart := house_in(Data.PEOPLE[pid].h)                 # (those of the harbor and of the sewer never leave it)
	if not apart in APART:
		apart = ""
	if st.has("way") and not (st.way as Array).is_empty():
		var q := along(st.way, st.s)
		return [apart if apart != "" else _side(q[0]), q[0], atan2(q[1].x, q[1].y)]
	if st.do == "at" and outdoors(st.at):
		var n: Array = book().nodes.get(node_of(st.at), [])
		if not n.is_empty():
			return [apart if apart != "" else _side(n[0]), n[0], n[1]]
	return []

## The front door behind which somebody is now ("" = out of doors).
func door_of(pid: String) -> String:
	var st := state(pid)
	if st.do == "home":
		return Data.PEOPLE[pid].h
	if st.do == "at" and not outdoors(st.at):
		return node_of(st.at)
	return ""

## An errand's scene begins: whoever speaks in it is there, whatever the clock says (the dealer whose bell she rings at midnight).
func cast(scene: String) -> void:
	if not on() or not world.area.id in OUTDOOR:
		return
	for n in world.dlg.scenes.get(scene, {}).get("nodes", {}).values():
		if n is Dictionary:
			var id := str(n.get("speaker", ""))
			if Data.PEOPLE.has(id) or id == "docker":
				var pid := "crate_man" if id == "docker" else id
				var w = _figures.get(pid)
				if (w == null or not w.visible) and not _others(id) and not stops(pid, 1, _variant(pid)).is_empty() and house_in(node_of(stops(pid, 1, _variant(pid))[0][2])) == world.area.id:
					fetch(pid)
				_pinned[pid] = true

func _others(id: String) -> bool:
	return world._npcs.any(func(n): return n.id == id and n.visible)

func scene_over() -> void:
	_pinned = {}

## For the compass and the map: [place, Vector3], out of doors or the door he is behind.
func find(pid: String) -> Array:
	var q := seen_at(pid)
	if q.is_empty():
		var p := node_at(door_of(pid))
		return [house_in(door_of(pid)), Vector3(p.x, 0, p.y)]
	return [q[0], Vector3(q[1].x, 0, q[1].y)]

## Is somebody at the place where the errands know them?
func at_post(pid: String) -> bool:
	var st := state(pid)
	return st.do == "at" and (st.at as String).begins_with("@")

# ---------------------------------------------------------------- coming and going

func clear() -> void:
	_legs = {}
	_figures = {}
	_dist = {}
	_grid = null
	_shown_out = false
	_pinned = {}

## Does this place belong to them now?
func mine(id: String) -> bool:
	return on() and (id in OUTDOOR or Data.ROOMS.has(id) or Data.PLACES.has(id))

## The front door of the place she is in ("" = none).
func door_here() -> String:
	var id: String = world.area.id
	return Data.ROOMS[id][0] if Data.ROOMS.has(id) else (str(world.engine.visit) if Data.PLACES.has(id) else "")

## A place has been built: its doors, and those who are in it.
func fill() -> void:
	var id: String = world.area.id
	if not mine(id):
		return
	_ids = Data.PEOPLE.keys()
	var a = world.area
	if id in OUTDOOR:
		for n in book().nodes:
			if not a.spots.has(n) and not (n as String).begins_with("walk:"):
				var q: Array = book().nodes[n]
				a.spots[n] = [Vector3(q[0].x, a.ground(Vector3(q[0].x, 0, q[0].y)), q[0].y), q[1]]
		for d in Data.HOMES:
			if house_in(d) == id:
				_front(d)
		for r in Data.ROOMS:
			var d: String = Data.ROOMS[r][0]
			if house_in(d) == id and not a.spawns.has("from_" + r):
				a.spawns["from_" + r] = _outside(d)
		for pid in _ids:
			if Data.PEOPLE[pid].has("shop") and house_in(Data.PEOPLE[pid].shop[0]) == id:
				var at: Vector3 = _outside(Data.PEOPLE[pid].shop[0])[0]
				city._use("shop:" + str(pid), at, "look", 1.15, 1.5)
		return
	for n in Data.INSIDE.get(id, {}):
		var q: Array = Data.INSIDE[id][n]
		a.spots[n] = [Vector3(q[0], a.ground(Vector3(q[0], 0, q[1])), q[1]), q[2]]
	if id == "church":
		for i in Data.PEWS.size():
			var q: Array = Data.PEWS[i]
			a.spots["pew%d" % i] = [Vector3(8.6 + q[0] * 1.35 + 0.02, 0, 4.0 + q[1] * 2.35 + q[2]), PI * 0.5]

## Before a front door, looking away from it: [Vector3, yaw].
func _outside(d: String) -> Array:
	var p := node_at(d)
	var yaw: float = book().nodes.get(d, [p, 0.0])[1]
	var at := Vector3(p.x - sin(yaw) * 0.55, 0, p.y - cos(yaw) * 0.55)
	at.y = world.area.ground(at)
	return [at, yaw + PI]

func _front(d: String) -> void:
	var o := _outside(d)
	world.area.spawns["at_" + d] = [Vector3(o[0].x, 0.0, o[0].z), o[1]]
	city._use("home:" + d, o[0], "knock", 1.05, 1.5)

## While the screen is still black: everybody is there before she looks.
func arrive() -> void:
	if not mine(world.area.id):
		return
	_returns()
	if world.area.id in OUTDOOR:
		for pid in _ids:
			_look_for(pid)
		_choose(true)
	else:
		_inside(true)

func tick(dt: float) -> void:
	if world.area == null or not mine(world.area.id) or _ids.is_empty():
		return
	if world.area.id in OUTDOOR:
		for i in mini(9, _ids.size()):
			_turn = (_turn + 1) % _ids.size()
			_look_for(_ids[_turn])
		_pick -= dt
		if _pick <= 0.0:
			_pick = 0.2
			_returns()
			_choose(false)
	else:
		_pick -= dt
		if _pick <= 0.0:
			_pick = 0.4
			_inside(false)

func _look_for(pid: String) -> void:
	_dist[pid] = INF
	if not lives(pid):
		return
	var q := seen_at(pid)
	if q.is_empty() or q[0] != world.area.id:
		return
	var her: Vector3 = world.player.position
	_dist[pid] = (q[1] as Vector2).distance_to(Vector2(her.x, her.z))

## Those nearest to her get their figure; whoever has gone out of sight gives it up.
func _choose(now: bool) -> void:
	var level: int = world.level
	var near: Array = []
	for pid in _ids:
		var d: float = _dist.get(pid, INF)
		var w = _figures.get(pid)
		var here: bool = w != null and w.visible
		if d < FAR[level] + (5.0 if here else 0.0) and (now or d < 14.0 or world.area.id != "street" or city._seen_side(Vector3(node_xz(pid).x, 0, node_xz(pid).y))):
			near.append([d - (4.0 if here else 0.0), pid])
	near.sort_custom(func(a, b): return a[0] < b[0])
	near.resize(mini(near.size(), CROWD[level]))
	var on_stage := {}
	for q in near:
		on_stage[q[1]] = true
	for pid in _figures:
		var w = _figures[pid]
		if w.visible and not on_stage.has(pid) and not _pinned.has(pid) and not _still_going_in(pid, w) and (now or not _walks_off(pid, w)):
			_door_sound(pid, w)
			city._show(w, false)
			_legs.erase(pid)
	var made := false
	for q in near:
		var pid: String = q[1]
		var w = _figures.get(pid)
		if w != null and w.visible:
			continue
		if not now and _in_the_middle_of_the_picture(pid):
			continue
		if w == null:
			if made or not _figure_ready(pid, now):
				continue
			w = _make(pid)
			made = not now
		_legs.erase(pid)
		_put(pid, w)
		var st := state(pid)
		if not now and (st.at as String).begins_with("front:"):    # out of the door, and a step to the side
			w.put(_floor(node_at((st.at as String).substr(6))), w.yaw)
			_legs.erase(pid)
		city._show(w, true)
		if not now:
			_door_sound(pid, w)

func node_xz(pid: String) -> Vector2:
	var q := seen_at(pid)
	return q[1] if not q.is_empty() else Vector2(INF, INF)

## He is behind the door by the clock, but his feet are still two steps before it.
func _still_going_in(pid: String, w) -> bool:
	var d := door_of(pid)
	if d == "" or _dist.get(pid, INF) != INF or not lives(pid):
		return false
	var p := node_at(d)
	var left := Vector2(w.position.x, w.position.z).distance_to(p)
	return left > 0.45 and left < 7.0

## An errand has sent him home, or somebody has turned the clock: he does not vanish before her eyes, he walks.
func _walks_off(pid: String, w) -> bool:
	var leg: Dictionary = _legs.get(pid, {})
	if world.mode == "transition" or not lives(pid) or not leg.has("node"):
		return false
	if leg.get("key", "") != "off":
		var path := way(leg.node, door_of(pid)) if door_of(pid) != "" else []
		if path.is_empty() or w.position.distance_to(world.player.position) > 26.0:
			return false
		_legs[pid] = {"key": "off", "path": path, "s": 0.0, "lat": 0.0, "node": leg.node}
	return w.position.distance_to(world.player.position) < 34.0 and _legs[pid].s < length(_legs[pid].path) - 0.1

## Nobody drops out of the air before her eyes: he comes round a corner, out of a door, or when she looks away.
func _in_the_middle_of_the_picture(pid: String) -> bool:
	var d: float = _dist.get(pid, INF)
	if d > 24.0:
		return false
	var st := state(pid)
	if st.do == "way" and (st.s < 1.6 or length(st.way) - st.s < 0.8) or (st.at as String).begins_with("front:"):
		return false
	var p := node_xz(pid)
	var leg: Dictionary = _legs.get(pid, {})
	if leg.is_empty():
		_legs[pid] = {"key": "", "since": world._t}
	elif leg.has("since") and world._t - leg.since > 6.0:
		return false
	return world.rig.cam.is_position_in_frustum(Vector3(p.x, 1.0, p.y))

## Somebody has gone in or come out near her.
func _door_sound(pid: String, w) -> void:
	var her: Vector3 = world.player.position
	var d := her.distance_to(w.position)
	if d > 16.0 or world.mode == "transition":
		return
	for n in [door_of(pid), state(pid).get("from", "")]:
		if n != "" and node_at(n).distance_to(Vector2(w.position.x, w.position.z)) < 1.6:
			TSfx.play(world, "door", -12.0 - d * 0.9)
			return

## Is the figure read from the disk? (asked for beside the game, so that nothing stops)
func _figure_ready(pid: String, now: bool) -> bool:
	if now:
		return true
	var all := true
	for ext in [".glb", ".webp"]:
		var f: String = PEOPLE_DIR + Data.PEOPLE[pid].f + ext
		if ResourceLoader.has_cached(f) or not ResourceLoader.exists(f):
			continue
		if not _asked.has(f):
			_asked[f] = true
			ResourceLoader.load_threaded_request(f)
		if ResourceLoader.load_threaded_get_status(f) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			all = false
	return all

func _make(pid: String):
	var q: Dictionary = Data.PEOPLE[pid]
	var w := Walker.new()
	w.set_up(q.f, world.level, world.mats, world.area)
	w.id = id_of(pid)
	w.set_meta("pid", pid)
	world.add_child(w)
	world._npcs.append(w)
	w.who.walk_clip = "Walk_Formal_Loop" if q.f in ["gent", "parasol", "widow", "grey", "thin"] else "Walk_Loop"
	if q.has("l"):
		w.who.hair.set_shader_parameter("tone", q.l[0])
		w.who._root.scale *= q.l[1]
		if q.l.size() > 2:
			w.who.cloth.set_shader_parameter("dye", Vector3(q.l[2].r, q.l[2].g, q.l[2].b))
	w.lead = _lead.bind(pid)
	match pid:
		"parasol", "governess", "walker_wife":
			if world.area.id in OUTDOOR:                         # (never under a roof: it brings bad luck)
				world.extras.carry_parasol(w)
		"reader", "paper_boy", "newspaper":
			w.who.hold("hand_l", world.extras.thing("paper"))
			w.who.reach("hand_l", Vector3(0.10, 1.18, 0.34) if pid == "reader" else Vector3(0.16, 1.18, 0.26), 0.1)
		"thin":
			w.who.hold("hand_l", world.extras.thing("notebook"))
			w.who.reach("hand_l", Vector3(0.10, 1.16, 0.30), 0.1)
	_figures[pid] = w
	return w

## The figure of somebody, wherever they are now: for a scene that needs them (the dealer whose bell she rings).
func fetch(pid: String):
	_pinned[pid] = true
	var w = _figures.get(pid)
	if w == null:
		w = _make(pid)
	_legs.erase(pid)
	var st := state(pid)
	if st.do != "at" or not outdoors(st.at):
		var row: Array = stops(pid, 1)
		var q: Array = world.area.spots.get(node_of(row[0][2]), []) if not row.is_empty() else []
		if not q.is_empty():
			w.put(q[0], q[1])
	else:
		_put(pid, w)
	city._show(w, true)
	return w

# ---------------------------------------------------------------- on their feet

## At once where the clock has them.
func _put(pid: String, w) -> void:
	var st := state(pid)
	if st.has("way") and not (st.way as Array).is_empty():
		var q := along(st.way, st.s)
		w.seated = false
		w._own = ""
		w.who.idle_clip = "Idle_Loop"
		w.put(_floor(q[0]), atan2(q[1].x, q[1].y))
		_legs[pid] = {"key": st.key, "s": st.s, "lat": 0.0}
	elif st.do == "at":
		_stand(pid, w, _post(st.at))

func _floor(p: Vector2) -> Vector3:
	var at := Vector3(p.x, 0, p.y)
	at.y = world.area.ground(at)
	return at

## [Vector3, yaw] of a stop in the place she is in.
func _post(at: String) -> Array:
	var n := at.substr(1) if at.begins_with("@") else (at if outdoors(at) else at.get_slice(":", 1))
	return world.area.spots.get(n, [world.player.position, 0.0])

func _how(at: String) -> String:
	var n := at.substr(1) if at.begins_with("@") else at.get_slice(":", 1)
	if at.begins_with("@"):
		if Data.POSTS.has(n):
			return Data.POSTS[n][3]
		return Data.HOW.get(n, "")
	if at.begins_with("front:"):
		return ""
	return "sit" if n.begins_with("pew") or n.begins_with("patron_") and n != "patron_3" or n.length() == 2 and n[0] == "s" else ""

## He has arrived: sits down, folds his arms, looks where he always looks.
func _stand(pid: String, w, q: Array) -> void:
	var st := state(pid)
	var how := _how(st.at) if st.at != "" else _how("x:" + str(_legs.get(pid, {}).get("seat", "")))
	w.put(q[0], q[1])
	w.goes = false
	if how == "sit":
		w.seated = true
		w.who.play("Sitting_Idle_Loop", 0.25)
		if pid == "bench_man" and city.dark():
			w.who.propped = 0.34
			w.who.gasp = 0.4
			w.who.gasp_rate = 1.2
			w.who.nod = Vector3(0.55, 0.12, 0.30)
			w.who.nod_to = w.who.nod
	else:
		w.seated = false
		w.stand(how if how != "" else "Idle_Loop")
	_legs[pid] = {"key": "post", "at": st.at, "node": node_of(st.at) if st.at != "" else ""}
	if pid == "lamplighter":                                    # (turned2_city.gd talk: by day he has something else to say)
		w.set_meta("when", "day" if st.at == "@lamplighter" else "night")

func _get_up(w) -> void:
	if w.seated or w._own != "":
		w.seated = false
		w._own = ""
		w.who.propped = 0.0
		w.who.gasp = 0.0
		w.who.nod_to = Vector3.ZERO
		w.who.idle_clip = "Idle_Loop"

## One frame of somebody's own life (turned2_walker.gd asks).
func _lead(w, dt: float, her: Node3D, exposed: bool, pid: String) -> void:
	var d: float = her.position.distance_to(w.position)
	if d < T.f("npc.glance_range_m") and (exposed or w.knows > 0) or w.stare and d < T.f("npc.stare_range_m"):
		w.who.look(her.position + Vector3(0, 1.48, 0))
	else:
		w.who.look(Vector3.INF)
	if not world.area.id in OUTDOOR:
		_lead_inside(w, dt, her, pid)
		return
	if _pinned.has(pid):
		return
	if _legs.get(pid, {}).get("key", "") == "off":
		_get_up(w)
		var o: Dictionary = _legs[pid]
		_follow(w, dt, her, o.path, minf(float(o.s) + 1.0, length(o.path)), pid, "off", false, PACE)
		return
	var st := state(pid)
	if st.has("way") and not (st.way as Array).is_empty():
		_get_up(w)
		_follow(w, dt, her, st.way, st.s, pid, st.key, st.do == "at", PACE * float(st.get("pace", 1.0)))
		return
	if st.do == "at" and outdoors(st.at):
		var leg: Dictionary = _legs.get(pid, {})
		if leg.get("key", "") == "post" and leg.get("at", "") == st.at:
			if not w.seated:
				w.face_dir(Vector3(sin(w._home), 0, cos(w._home)), dt, 2.0)
			return
		_get_up(w)
		var q := _post(st.at)
		if _step_to(w, q[0], dt, her):
			_stand(pid, w, q)
		return
	_get_up(w)                                                 # behind the door by the clock: the last two steps
	_step_to(w, _floor(node_at(door_of(pid))), dt, her)

func _step_to(w, to: Vector3, dt: float, _her: Node3D) -> bool:
	var d: Vector3 = to - w.position
	d.y = 0.0
	if d.length() < 0.07:
		w.speed = 0.0
		w.who.walk_at(0.0)
		return true
	var v := minf(PACE, 0.35 + d.length() * 2.2)
	w.face_dir(d, dt, 7.0)
	w.position += d.normalized() * minf(v * dt, d.length())
	w.position.y = move_toward(w.position.y, world.area.ground(w.position), 1.6 * dt)
	w.speed = v
	w.who.walk_at(v)
	return false

## Along a way, as far as the clock says; whoever is late walks a little faster, whoever meets her steps aside.
func _follow(w, dt: float, her: Node3D, path: Array, want: float, pid: String, key: String, ring: bool, pace: float) -> void:
	var ln := length(path)
	var leg: Dictionary = _legs.get(pid, {})
	if leg.get("key", "") != key:
		var s0 := want
		if w.position.distance_to(_floor(along(path, 0.0)[0])) < 3.0 and want < 9.0:
			s0 = 0.0
		leg = {"key": key, "s": s0, "lat": float(leg.get("lat", 0.0)), "node": key.get_slice(">", 0) if not ring else key}
		_legs[pid] = leg
	var late := want - float(leg.s)
	if ring:
		late = wrapf(late, -ln * 0.5, ln * 0.5)
	if absf(late) > (14.0 if w.position.distance_to(her.position) > 22.0 or world.mode == "transition" else 40.0):      # the clock has been set on
		leg.s = want
		late = 0.0
		w.position = _floor(along(path, want)[0])
	var v := pace * clampf(1.0 + late * 0.22, 0.45, 1.5)
	var q := along(path, leg.s)
	var dir: Vector2 = q[1]
	var right := Vector2(-dir.y, dir.x)
	# her, in his way
	var lane := 0.24
	var to_her := Vector2(her.position.x, her.position.z) - (q[0] as Vector2)
	var ahead := to_her.dot(dir)
	var side := to_her.dot(right)
	if ahead > -0.3 and ahead < 2.4 and absf(side - float(leg.lat)) < 0.74:
		var gap: Array = [side - 0.80, side + 0.80]
		gap.sort_custom(func(a, b): return absf(a - leg.lat) < absf(b - leg.lat))
		lane = leg.lat
		var free := false
		for g in gap:
			var p: Vector2 = q[0] + dir * minf(ahead, 0.8) + right * g
			if absf(g) < 1.7 and _open(p, 0.26) and _clear_aside(q[0] + dir * minf(ahead, 0.8), right, leg.lat, g) and _clear_aside(q[0], right, leg.lat, g):
				lane = g
				free = true
				break
		if not free and ahead > 0.0 and ahead < 1.0:
			v = 0.0
		elif ahead > 0.0 and ahead < 0.9 and absf(side - float(leg.lat)) < 0.5:
			v = minf(v, 0.35)
	leg.lat = move_toward(leg.lat, lane, dt * 0.85)
	leg.s = float(leg.s) + v * dt
	if ring:
		leg.s = fposmod(leg.s, ln)
	else:
		leg.s = minf(leg.s, ln)
	q = along(path, leg.s)
	for i in 6:                                                # (round a corner there may be a wall where he still walks beside his way)
		if absf(leg.lat) <= 0.3 or _open(q[0] + Vector2(-q[1].y, q[1].x) * float(leg.lat), 0.16):
			break
		leg.lat = float(leg.lat) * 0.7
	var end := 1.0 if ring else clampf(minf(float(leg.s), ln - float(leg.s)) / 0.8, 0.0, 1.0)
	var p2: Vector2 = q[0] + Vector2(-q[1].y, q[1].x) * float(leg.lat) * end
	var at := Vector3(p2.x, w.position.y, p2.y)
	var gone: Vector3 = at - w.position
	if gone.length() > 6.0 and not world.rig.cam.is_position_in_frustum(w.position + Vector3(0, 1, 0)) and not world.rig.cam.is_position_in_frustum(at + Vector3(0, 1, 0)):
		w.position = _floor(p2)                                 # (hours have gone by at one go, and she looks elsewhere: not across the walls to where the clock has him)
		return
	if gone.length() > 0.9:                                    # (from his bench to the pavement, not through the air)
		_step_to(w, _floor(p2), dt, her)
		return
	w.position = at
	w.position.y = move_toward(w.position.y, world.area.ground(at), 1.6 * dt)
	if gone.length() > 0.002:
		w.face_dir(gone, dt, 5.0)
	w.speed = v
	w.who.walk_at(v if v > 0.05 else 0.0)

func _open(p: Vector2, r: float) -> bool:
	return world.area.is_free(Vector3(p.x, world.area.ground(Vector3(p.x, 0, p.y)), p.y), r)

## Nothing in the way between walking `a` and walking `b` metres beside the line: a wall can be thin, and free behind.
func _clear_aside(p: Vector2, right: Vector2, a: float, b: float) -> bool:
	var n := ceili(absf(b - a) / 0.3)
	for i in range(1, n):
		if not _open(p + right * lerpf(a, b, float(i) / n), 0.18):
			return false
	return true

# ---------------------------------------------------------------- behind the doors

## Who is in the room she is in: pid -> the spot.
func guests() -> Dictionary:
	var id: String = world.area.id
	var out := {}
	var free: Array = (Data.PLACES.get(id, []) as Array).duplicate()
	var door: String = world.engine.visit if Data.PLACES.has(id) and id != "sanatorium" else ""
	for pid in _ids:
		if not lives(pid):
			continue
		var st := state(pid)
		if st.do == "at" and (st.at as String).begins_with(id + ":"):
			out[pid] = (st.at as String).get_slice(":", 1)
	if door == "":
		return out
	for pass_ in 2:                                            # those who live there choose first, then the visitors
		for pid in _ids:
			if free.is_empty() or out.has(pid) or not lives(pid):
				continue
			var st := state(pid)
			if pass_ == 0 and st.do == "home" and Data.PEOPLE[pid].h == door or pass_ == 1 and st.do == "at" and st.at == "visit:" + door:
				if pass_ == 0 and asleep(pid) and world.engine.path != "embrace":
					continue
				out[pid] = free.pop_front()
	return out

func _inside(now: bool) -> void:
	var g := guests()
	for pid in g:
		var w = _figures.get(pid)
		if w != null and w.visible:
			continue
		if w == null:
			if not _figure_ready(pid, now):
				continue
			w = _make(pid)
		_legs[pid] = {"seat": g[pid], "key": ""}
		if now:
			_seat(pid, w)
		else:
			var d: Array = _in_door()
			w.put(d[0], d[1])
			TSfx.play(world, "door", -9.0)
		city._show(w, true)
		if not now:
			break
	for pid in _figures:
		var w = _figures[pid]
		if not w.visible or g.has(pid):
			continue
		var leg: Dictionary = _legs.get(pid, {})
		if leg.get("seat", "") != "door":
			_legs[pid] = {"seat": "door", "key": ""}
	if not now:
		_closing()

func _in_door() -> Array:
	var a = world.area
	if a.spots.has("door"):
		return a.spots.door
	for s in ["from_street", "door"]:
		if a.spawns.has(s):
			return a.spawns[s]
	return [world.player.position, 0.0]

func _seat(pid: String, w) -> void:
	var leg: Dictionary = _legs[pid]
	var q: Array = world.area.spots.get(leg.seat, _in_door())
	w.put(q[0], q[1])
	if _how("x:" + str(leg.seat)) == "sit":
		w.seated = true
		w.who.play("Sitting_Idle_Loop", 0.25)
		if asleep(pid) and Data.PLACES.has(world.area.id):
			w.who.propped = 0.34
			w.who.gasp = 0.4
			w.who.gasp_rate = 1.1
			w.who.nod = Vector3(0.50, 0.10, 0.26)
			w.who.nod_to = w.who.nod
	else:
		w.seated = false
		w.stand("Idle_FoldArms_Loop" if world.area.id == "mill" and leg.seat == "p5" else "Idle_Loop")
	leg.key = "post"

func _lead_inside(w, dt: float, her: Node3D, pid: String) -> void:
	var leg: Dictionary = _legs.get(pid, {})
	if leg.get("key", "") == "post":
		if not w.seated:
			w.face_dir(Vector3(sin(w._home), 0, cos(w._home)), dt, 2.0)
		return
	_get_up(w)
	var q: Array = _in_door() if leg.get("seat", "") == "door" else world.area.spots.get(leg.get("seat", ""), _in_door())
	if not leg.has("way"):
		leg["way"] = _through(w.position, q[0])
		leg["i"] = 1
		_legs[pid] = leg
	var path: PackedVector2Array = leg.way
	if leg.i < path.size():
		if _step_to(w, _floor(path[leg.i]), dt, her):
			leg.i += 1
		elif leg.i < path.size() - 1 and Vector2(w.position.x, w.position.z).distance_to(path[leg.i]) < 0.25:
			leg.i += 1
		return
	if leg.seat == "door":
		TSfx.play(world, "door", -9.0)
		city._show(w, false)
		_legs.erase(pid)
		return
	_seat(pid, w)

## A way across the room, round the tables.
func _through(from: Vector3, to: Vector3) -> PackedVector2Array:
	const CELL := 0.2
	var a = world.area
	if _grid == null:
		_grid = AStarGrid2D.new()
		var n := Vector2i(int(a.bounds.size.x / CELL) + 1, int(a.bounds.size.z / CELL) + 1)
		_grid.region = Rect2i(Vector2i.ZERO, n)
		_grid.cell_size = Vector2(CELL, CELL)
		_grid.offset = Vector2(a.bounds.position.x, a.bounds.position.z)
		_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_grid.update()
		for j in n.y:
			for i in n.x:
				var p := _grid.get_point_position(Vector2i(i, j))
				if not a.bounds.has_point(Vector3(p.x, 0.5, p.y)) or not a.is_free(Vector3(p.x, a.ground(Vector3(p.x, 0, p.y)), p.y), 0.24):
					_grid.set_point_solid(Vector2i(i, j))
	var ends: Array = []
	for q in [from, to]:
		var c := Vector2i(((Vector2(q.x, q.z) - _grid.offset) / CELL).round())
		var best := c
		var bd := INF
		for j in range(-6, 7):
			for i in range(-6, 7):
				var k := c + Vector2i(i, j)
				if _grid.is_in_boundsv(k) and not _grid.is_point_solid(k) and Vector2(i, j).length() < bd:
					bd = Vector2(i, j).length()
					best = k
		ends.append(best)
	var out := PackedVector2Array([Vector2(from.x, from.z)])
	if _grid.is_in_boundsv(ends[0]) and _grid.is_in_boundsv(ends[1]):
		var raw := _grid.get_point_path(ends[0], ends[1])
		for i in raw.size():
			if i % 3 == 2 or i == raw.size() - 1:
				out.append(raw[i])
	out.append(Vector2(to.x, to.z))
	return out

# ---------------------------------------------------------------- doors

## Is a place with a room of its own open to her now?
func opened(room: String) -> bool:
	var q: Array = Data.ROOMS[room]
	var h: float = now_h()
	var day: int = world.clock.day
	for back in [0, 1]:                                        # (past midnight it is still last night's opening)
		var s := sunday(day - back)
		var a: Array = q[3] if s else [q[1], q[2]]
		if not a.is_empty() and h + back * 24.0 >= a[0] and h + back * 24.0 < a[1]:
			return true
	return false

func household(door: String) -> Array:
	return _ids.filter(func(p): return Data.PEOPLE[p].h == door and lives(p))

## Who is behind a front door now: [awake, asleep, out], visitors with the awake.
func behind(door: String) -> Array:
	var out: Array = [[], [], []]
	for pid in _ids:
		if not lives(pid):
			continue
		var st := state(pid)
		if Data.PEOPLE[pid].h == door:
			out[(1 if asleep(pid) else 0) if st.do == "home" else 2].append(pid)
		elif st.do == "at" and st.at == "visit:" + door:
			out[0].append(pid)
	return out

func hidden(iid: String) -> int:
	if not on():
		return -1
	if iid.begins_with("home:") or iid.begins_with("shop:"):
		return 0
	if iid in ["bar_door", "apothecary_door", "church_door", "greenhouse_door", "bakery_door"]:
		return 0
	return -1

## 1 = answered, 0 = not mine.
func interact(iid: String) -> bool:
	if not on():
		return false
	if iid.begins_with("home:"):
		_knock(iid.get_slice(":", 1))
		return true
	if iid.begins_with("shop:"):
		_shop(iid.get_slice(":", 1))
		return true
	if iid.ends_with("_door") and Data.ROOMS.has(iid.trim_suffix("_door")):
		_enter(iid.trim_suffix("_door"))
		return true
	if iid in ["mill_door", "foundry_door", "match_door"]:
		_works_door(iid.trim_suffix("_door"))
		return true
	if iid.ends_with("_exit"):
		var id := iid.trim_suffix("_exit")
		if id == world.area.id and mine(id):
			leave()
			return true
	return false

func leave() -> void:
	var id: String = world.area.id
	TSfx.play(world, "door", -4.0)
	if Data.ROOMS.has(id):
		world._go_area(house_in(Data.ROOMS[id][0]), "from_" + id, true)
	else:
		var d: String = world.engine.visit
		world._go_area(house_in(d), "at_" + d, true)

func _say(id: String, a: Variant = null) -> void:
	var t: String = world.tr(Text.DIALOGUE[id])
	world.hud.say(t % a if a != null else t, "inner", "", maxf(3.2, float(t.length()) * 0.055))

func _hour_text(h: float) -> String:
	var m := int(roundf(fposmod(h, 24.0) * 60.0 / 30.0)) * 30
	return "%d:%02d" % [m / 60, m % 60]

func _enter(room: String) -> void:
	var fight: bool = world.engine.path == "fight"
	if room == "church" and not fight:
		_say("sH_11")
		return
	if room == "research":
		_research()
		return
	if not opened(room):
		TSfx.play(world, "locked", -8.0)
		var q: Array = Data.ROOMS[room]
		if sunday(world.clock.day) and (q[3] as Array).is_empty() and now_h() > 4.0:
			_say("sH_2")
		else:
			var a: Array = q[3] if sunday(world.clock.day) and not (q[3] as Array).is_empty() else [q[1], q[2]]
			_say("sH_1", [_hour_text(a[0]), _hour_text(a[1])])
		return
	TSfx.play(world, "door", -4.0)
	world._go_area(room, "door" if room in ["church", "greenhouse"] else "from_street", true)

## The mill lets her in to look; behind the other two gates there is only noise.
func _works_door(what: String) -> void:
	TSfx.play(world, "locked", -8.0)
	var busy: bool = not sunday(world.clock.day) and now_h() >= 6.0 and now_h() < 18.0
	_say({"foundry": "sH_12", "match": "sH_13"}[what] if busy else "sH_14")

func _shop(pid: String) -> void:
	var q: Array = Data.PEOPLE[pid].shop
	var h: float = now_h()
	var is_open: bool = not sunday(world.clock.day) and h >= q[1] and h < q[2]
	if not is_open:
		TSfx.play(world, "locked", -10.0)
		_say("sH_1", [_hour_text(q[1]), _hour_text(q[2])])
		return
	var line: String = Text.NPC_LINES.get("w_" + pid, {}).get("all", "")
	TSfx.play(world, "door", -10.0, 1.1)
	world.hud.say(line, "speech", Text.SPEAKERS.get(pid, ""))

func _knock(door: String) -> void:
	TSfx.play(world, "knock", -7.0)
	match door:
		"hs_vampires", "hs_devotees", "hs_hunter":
			_special(door)
			return
	var b := behind(door)
	if not (b[0] as Array).is_empty():
		_go_in(door)
	elif not (b[1] as Array).is_empty():
		if world.engine.path == "embrace" and has("in:" + door) and (b[1] as Array).any(func(p): return Data.PEOPLE[p].get("bite", false)):
			_say("sH_28")                                      # (she has been let in here once: nothing is said about the other doors)
			world._after(1.8, _go_in.bind(door))
		else:
			_say("sH_4")
	elif (b[2] as Array).is_empty():
		_say("sH_30" if Data.PEOPLE.keys().any(func(p): return Data.PEOPLE[p].h == door and has("dead:" + p)) else "sH_6")
	else:
		var st := state(b[2][0])
		_say("sH_5" if st.do == "way" or (st.at as String).begins_with("walk:") else ("sH_7" if (st.at as String).begins_with("church:") else "sH_3"))

func _go_in(door: String) -> void:
	world.engine.visit = door
	world.engine.set_flag("in:" + door)
	TSfx.play(world, "door", -5.0)
	world._go_area(Data.HOMES[door], "from_street", true)

func _special(door: String) -> void:
	var fight: bool = world.engine.path == "fight"
	var h: float = now_h()
	match door:
		"hs_hunter":
			if fight:
				if state("silver").do != "home":
					_say("sH_5")
				elif asleep("silver"):
					_say("sH_17")
				else:
					_go_in(door)
			elif h >= 20.5 or h < 4.5:                         # he is out, hunting the likes of her
				_say("sH_18")
				world._after(2.2, _go_in.bind(door))
			else:
				_say("sH_19")
		"hs_vampires":
			if not fight:
				_go_in(door)
			elif h >= 19.0 or h < 6.0:
				_say("sH_20")
			elif state("devotee").do == "at":
				_say("sH_21")
			else:                                             # the one who guards the door by day is not there yet, or has gone home
				_say("sH_22")
				world._after(2.2, _go_in.bind(door))
		"hs_devotees":
			var b := behind(door)
			if (b[0] as Array).is_empty():
				_say("sH_4" if not (b[1] as Array).is_empty() else "sH_3")
			else:
				_go_in(door)

func _research() -> void:
	var fight: bool = world.engine.path == "fight"
	if opened("research"):
		if fight:
			TSfx.play(world, "locked", -8.0)
			_say("sH_23")
			return
	elif fight:
		_say("sH_24")
	else:
		_say("sH_25")
	TSfx.play(world, "door", -5.0)
	world._go_area("research", "from_street", true)

## Time to go: the shop shuts, or everybody of the house has to be off to work or to bed.
func _closing() -> void:
	if _shown_out or world.mode != "play":
		return
	var id: String = world.area.id
	var fight: bool = world.engine.path == "fight"
	var h: float = now_h()
	if id == "sanatorium" or id == "hunter_home" and fight or id in ["vampires", "research"] and not fight:
		return
	var late := {"vampires": h >= 18.5 or h < 6.5, "research": h >= 20.0 or h < 6.0, "hunter_home": h >= 4.2 and h < 20.5}
	if late.has(id):                                           # in a house where she must not be found: her own good sense sends her out
		if late[id]:
			_shown_out = true
			_say({"vampires": "sH_26", "research": "sH_27", "hunter_home": "sH_29"}[id])
			world._after(4.0, _see_out.bind(str(id) + str(world.engine.visit)))
		return
	if Data.ROOMS.has(id):
		if opened(id):
			return
		_out_with_her("sH_8")
	else:
		var b := behind(world.engine.visit)
		if (b[0] as Array).is_empty() and world.engine.path != "embrace" or (b[0] as Array).is_empty() and (b[1] as Array).is_empty():
			_out_with_her("sH_9" if (b[1] as Array).is_empty() else "sH_10")

func _out_with_her(line: String) -> void:
	_shown_out = true
	var by := ""
	for pid in _figures:
		if _figures[pid].visible:
			by = Text.SPEAKERS.get(pid, Text.SPEAKERS.get(id_of(pid), ""))
			_figures[pid].who.look(world.player.position + Vector3(0, 1.45, 0))
			break
	if by != "":
		world.hud.say(Text.DIALOGUE[line], "speech", by)
	world._after(3.0, _see_out.bind(str(world.area.id) + str(world.engine.visit)))

func _see_out(from: String) -> void:
	if from != str(world.area.id) + str(world.engine.visit):    # (she has gone by herself)
		return
	if world.mode == "play" and mine(world.area.id) and not world.area.id in OUTDOOR:
		leave()
	elif world.mode != "transition":
		_shown_out = false

# ---------------------------------------------------------------- talking

## The words of somebody who is not at the place where the errands know him, or whom only this register knows.
func talk(n) -> bool:
	if not on() or not n.has_meta("pid"):
		return false
	var pid: String = n.get_meta("pid")
	var st := state(pid)
	var key := ""
	if world.area.id in OUTDOOR:
		if st.do == "way":
			key = _on_the_way(pid, st)
		elif st.do != "at":
			key = "way_home_%d" % (hash(pid) % 3)
		else:
			key = "w_" + pid
	elif Data.PLACES.has(world.area.id) and world.area.id != "sanatorium":
		if asleep(pid):
			_say("sH_15")
			return true
		key = "h_boy_lost" if pid == "boy" and world.engine.quest("duke") != "done" else "h_" + pid
	else:
		var at: String = (st.at as String).get_slice(":", 1)
		key = "pew_%d" % (hash(pid) % 3) if at.begins_with("pew") else ("queue" if world.area.id == "bakery" and at != "p0" else "w_" + pid)
	if world.area.id in OUTDOOR and somebody_died():
		if id_of(pid) in ["paper_boy", "newspaper"] and st.do == "at":
			key = "paper_dead"
		elif key.begins_with("way_") and (hash(pid) + world.clock.day) % 3 == 0:
			key = "way_dead"
	match key:
		"w_bench_man":
			if st.at != "@bench_mill":
				return false
		"w_thief":
			if world.engine.quest("flour") == "go":
				return false
		"w_devotee", "w_devotee_b":
			if world.engine.path == "embrace":
				key += "_e"
	if has("back:" + pid) and not asleep(pid):
		world.engine.clear_flag("back:" + pid)
		n.talk_to(world.player.position)
		world.hud.say(Text.DIALOGUE["sV_12"], "speech", Text.SPEAKERS.get(pid, Text.SPEAKERS.get(id_of(pid), "")))
		city._lines = [[Text.DIALOGUE["sV_13"], ""]]
		return true
	if not Text.NPC_LINES.has(key):
		key = key.left(2) + id_of(pid)
	if not Text.NPC_LINES.has(key):
		return false                                           # the errands know what he says at his post
	n.talk_to(world.player.position)
	city._lines = []
	world.hud.say(Text.NPC_LINES[key]["all"], "speech", Text.SPEAKERS.get(pid, Text.SPEAKERS.get(id_of(pid), "")))
	return true

## Has somebody been found in the last two days? (turned2_bite.gd)
func somebody_died() -> bool:
	return has("dead_on:%d" % world.clock.day) or has("dead_on:%d" % (world.clock.day - 1))

func _on_the_way(pid: String, st: Dictionary) -> String:
	var to: String = st.to
	var q: Dictionary = Data.PEOPLE[pid]
	if to == q.h:
		return "way_home_late" if city.dark() else "way_home_%d" % (hash(pid) % 3)
	if to == "church" and pid != "clerk":
		return "way_church_%d" % (hash(pid) % 2)
	if to == "sh_bar" and pid != "tavernkeep":
		return "way_bar"
	if Data.HOMES.has(to):
		return "way_visit"
	return "way_work_%d" % (hash(pid) % 3)

## A name for the head of the screen.
func title() -> String:
	return "home:" + str(world.engine.visit) if Data.PLACES.has(world.area.id) and world.area.id.begins_with("home_") else str(world.area.id)
