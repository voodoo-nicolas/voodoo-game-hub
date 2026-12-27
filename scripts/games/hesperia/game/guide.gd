extends RefCounted
const Data = preload("res://scripts/games/hesperia/data.gd")
const Cond = preload("res://scripts/games/hesperia/core/cond.gd")
## Where the story wants you next (2026-12-27). Nothing here is written by hand per quest: the target of a quest
## step is read from its event and the maps ("enter:d0" = the map that says enter d0, "item:gaff" = the chest
## that holds it, "kill:b00" = the boss room, "flag:x" = the find that sets it or the person whose talk sets it),
## and the way there is the first step of the shortest path through the maps' doors and edges.
## The HUD's gold arrow, the "!" over people with something for you and the Map tab all read from here.

const T := 16.0

static var _built := false
static var _flag_npc := {}     # flag -> the person whose talk sets it
static var _npc_at := {}       # person -> [[map, Vector2], ...]
static var _links := {}        # map -> [{to, pos}]

static func _c(x, y) -> Vector2:
	return Vector2((float(x) + 0.5) * T, (float(y) + 0.5) * T)

static func build() -> void:
	if _built:
		return
	_built = true
	for npc in Data.dialogue.keys():
		var nodes: Dictionary = Data.dialogue[npc].get("nodes", {})
		for nid in nodes.keys():
			for a in _actions(nodes[nid]):
				if String(a).begins_with("flag:"):
					_flag_npc[String(a).substr(5)] = String(npc)
	for mid in Data.maps.keys():
		var m: Dictionary = Data.maps[mid]
		var out: Array = []
		for n in m.get("npcs", []):
			if not _npc_at.has(n["id"]):
				_npc_at[n["id"]] = []
			_npc_at[n["id"]].append([String(mid), _c(n["x"], n["y"])])
		for d in m.get("doors", []):
			out.append({"to": String(d["to"]), "pos": _c(d["x"], d["y"])})
		var edges: Dictionary = m.get("edges", {}) if m.get("edges") is Dictionary else {}
		for dir in edges.keys():
			out.append({"to": String(edges[dir]), "pos": _edge_pos(m, String(dir))})
		_links[String(mid)] = out

## Everything a talk node can do: its own "do" and the "do" of each of its choices.
static func _actions(node: Dictionary) -> Array:
	var out: Array = []
	out.append_array(node.get("do", []) if node.get("do") is Array else [])
	for c in node.get("choices", []):
		out.append_array(c.get("do", []) if c.get("do") is Array else [])
	return out

## The middle of the open tiles on one side of a map (where the road leaves it).
static func _edge_pos(m: Dictionary, dir: String) -> Vector2:
	var w := int(m["w"])
	var h := int(m["h"])
	var rows: Array = m["rows"]
	var sum := 0.0
	var n := 0
	var along := w if (dir == "n" or dir == "s") else h
	for i in along:
		var x := i if (dir == "n" or dir == "s") else (0 if dir == "w" else w - 1)
		var y := (0 if dir == "n" else h - 1) if (dir == "n" or dir == "s") else i
		if not "#TH~".contains(String(rows[y])[x]):
			sum += float(i)
			n += 1
	var mid := (sum / float(n)) if n > 0 else float(along) * 0.5
	match dir:
		"n": return Vector2((mid + 0.5) * T, 0.0)
		"s": return Vector2((mid + 0.5) * T, float(h) * T)
		"w": return Vector2(0.0, (mid + 0.5) * T)
	return Vector2(float(w) * T, (mid + 0.5) * T)

## How many doors / edges lie between two maps (-1 = no way).
static func distance(from: String, to: String) -> int:
	build()
	if from == to:
		return 0
	var seen := {from: 0}
	var queue: Array = [from]
	while not queue.is_empty():
		var cur: String = queue.pop_front()
		for l in _links.get(cur, []):
			if not seen.has(l["to"]):
				seen[l["to"]] = int(seen[cur]) + 1
				if l["to"] == to:
					return int(seen[l["to"]])
				queue.append(l["to"])
	return -1

## The spot in map `from` to walk to on the shortest way to map `to` (null = already there / no way).
static func hop(from: String, to: String):
	build()
	if from == to:
		return null
	var best = null
	var best_d := 9999
	for l in _links.get(from, []):
		var d := distance(String(l["to"]), to)
		if d >= 0 and d < best_d:
			best_d = d
			best = l["pos"]
	return best

## Where a place shows on the Map tab: [outdoor map, spot in it]. Rooms and caves show at their way in.
static func locate(map_id: String, pos: Vector2) -> Array:
	build()
	if String(Data.maps.get(map_id, {}).get("kind", "outdoor")) == "outdoor":
		return [map_id, pos]
	var best: Array = []
	var best_d := 9999
	for mid in Data.maps.keys():
		if String(Data.maps[mid].get("kind", "outdoor")) != "outdoor":
			continue
		var d := distance(String(mid), map_id)
		if d > 0 and d < best_d:
			best_d = d
			best = [String(mid), hop(String(mid), map_id)]
	return best

## The current step of a quest as a place: {} = nowhere in particular, else {"map": id, "pos": Vector2 or null,
## "enemy": id (kill steps: any of these in that map)}. `here` = the map you are in (the nearer of two choices wins).
static func quest_target(qid: String, ws, here: String = "") -> Dictionary:
	build()
	if qid == "" or ws.quest_state(qid) != "active":
		return {}
	var steps: Array = Data.quest_defs.get(qid, {}).get("steps", [])
	var i: int = ws.quest_step(qid)
	if i < 0 or i >= steps.size():
		return {}
	var ev := String(steps[i].get("ev", ""))
	var key := ev.get_slice(":", 1)
	var found: Array = []            # [{map, pos, enemy?}]
	match ev.get_slice(":", 0):
		"enter":
			for mid in Data.maps.keys():
				if String(Data.maps[mid].get("enter", "")) == key:
					found.append({"map": String(mid), "pos": null})
		"item", "flag":
			for mid in Data.maps.keys():
				for c in Data.maps[mid].get("chests", []):
					var hit: bool = (String(c.get("item", "")) == key) if ev.begins_with("item") else (String(c.get("flag", "")) == key)
					if hit and not ws.has_flag(String(c.get("flag", ""))):
						found.append({"map": String(mid), "pos": _c(c["x"], c["y"])})
			if found.is_empty() and ev.begins_with("flag") and _flag_npc.has(key):
				for at in _npc_at.get(_flag_npc[key], []):
					found.append({"map": at[0], "pos": at[1]})
		"kill":
			for mid in Data.maps.keys():
				var m: Dictionary = Data.maps[mid]
				if m.has("boss") and String(m["boss"].get("id", "")) == key:
					found.append({"map": String(mid), "pos": _c(m["boss"]["x"], m["boss"]["y"])})
				else:
					for e in m.get("enemies", []):
						if String(e["id"]) == key:
							found.append({"map": String(mid), "pos": null, "enemy": key})
							break
	var best: Dictionary = {}
	var best_d := 9999
	for f in found:
		var d := distance(here, String(f["map"])) if here != "" else 0
		if d >= 0 and d < best_d:
			best_d = d
			best = f
	return best

## "!" over a person who would start a quest or move one on if you talked to them now.
static func npc_mark(npc_id: String, ws) -> bool:
	build()
	if not Data.dialogue.has(npc_id):
		return false
	var dlg: Dictionary = Data.dialogue[npc_id]
	for e in dlg.get("entries", []):
		if not Cond.eval(e.get("if", ""), ws):
			continue
		var node: Dictionary = dlg["nodes"].get(e["node"], {})
		var acts: Array = node.get("do", []) if node.get("do") is Array else []
		for c in node.get("choices", []):
			if Cond.eval(c.get("if", ""), ws):
				acts = acts + (c.get("do", []) if c.get("do") is Array else [])
		for a in acts:
			var s := String(a)
			if s.begins_with("quest:") and ws.quest_state(s.substr(6)) == "inactive" and Data.quest_defs.has(s.substr(6)):
				return true
			if s.begins_with("flag:") and not ws.has_flag(s.substr(5)):
				for qid in Data.quest_defs.keys():
					if ws.quest_state(qid) == "active":
						var steps: Array = Data.quest_defs[qid]["steps"]
						var i: int = ws.quest_step(qid)
						if i >= 0 and i < steps.size() and String(steps[i]["ev"]) == s:
							return true
		return false
	return false
