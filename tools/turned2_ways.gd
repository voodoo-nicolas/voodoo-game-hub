extends SceneTree

## Turned (3D): works out the ways of the townsfolk (docs/claude/turned2.md, "The folk"). Everybody in turned2_folk_data.gd who goes
## from one place to another needs a way on foot there; this tool builds the streets, marks what is in the way, searches the ways
## (pavements before the carriageway, a hand's breadth off the walls) and writes them to games/turned2/ways.json.
##   godot --headless --path . --script res://tools/turned2_ways.gd [-- map <out.png>]
## The game only reads the file; tools/test_turned2_folk.gd checks that it still fits the houses.

const Area = preload("res://scripts/games/turned2/turned2_area.gd")
const Plans = preload("res://scripts/games/turned2/turned2_plans.gd")
const Tunnels = preload("res://scripts/games/turned2/turned2_tunnels.gd")
const Folk = preload("res://scripts/games/turned2/turned2_folk.gd")
const Data = preload("res://scripts/games/turned2/turned2_folk_data.gd")
const Finds = preload("res://scripts/games/turned2/turned2_finds.gd")
const OUT := "res://games/turned2/ways.json"
const CELL := 0.25
const BODY := 0.30                      # how near a wall somebody's middle may come
const SHUT := ["market_shut", "bridge_shut", "gatehouse_shut", "park_gate_shut", "arches_shut", "passage_shut", "tower_shut"]
const MAPS := ["city", "harbor", "sewer"]
## The ground each map covers.
const LAND := {"city": Rect2(-121.5, -98.0, 248.5, 248.5), "harbor": Rect2(-3.5, -6.5, 107.5, 17.5), "sewer": Rect2(-94.5, -92.0, 246.5, 240.5)}

var spots := {}                         # "city" / "harbor" -> name -> [Vector2, yaw]
var paths := {}                         # the old rounds: name -> [Vector2]

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var t := Time.get_ticks_msec()
	var maps := {}
	for id in MAPS:
		maps[id] = grid(id)
		print("%s planned, %d ms" % [id, Time.get_ticks_msec() - t])
	if a.size() > 1 and a[0] == "map":
		for id in maps:
			picture(maps[id], a[1].replace(".png", "_%s.png" % id))
	var need: Dictionary = Folk.needed()
	var out := {"nodes": {}, "ways": {}, "rounds": {}}
	var bad := 0
	var on := {}                                            # node -> which map
	for r in need.rounds:
		var pts: Array = Data.ROUNDS.get(r, paths.get(r, []))
		var ring := PackedVector2Array()
		for i in pts.size():
			if pts.size() < 2:
				break
			var w := search(maps["sewer" if (r as String).begins_with("sw_") else "city"], pts[i], pts[(i + 1) % pts.size()], true)
			if w.is_empty():
				bad += 1
				print("NO ROUND ", r, " ", pts[i], " -> ", pts[(i + 1) % pts.size()])
			ring.append_array(w.slice(0 if i == 0 else 1))
		if ring.is_empty():
			bad += 1
			print("NO ROUND ", r)
			continue
		out.rounds[r] = _flat(ring)
		out.nodes["walk:" + str(r)] = [snappedf(ring[0].x, 0.01), snappedf(ring[0].y, 0.01), 0.0, 2 if (r as String).begins_with("sw_") else 0]
		on["walk:" + str(r)] = "sewer" if (r as String).begins_with("sw_") else "city"
	for n in need.nodes:
		if out.nodes.has(n):
			continue
		var q := _node(n, maps)
		if q.is_empty():
			bad += 1
			print("NO PLACE ", n)
			continue
		out.nodes[n] = [snappedf(q[0].x, 0.01), snappedf(q[0].y, 0.01), snappedf(q[1], 0.001), MAPS.find(q[2])]
		on[n] = q[2]
	var far := 0.0
	for k in need.ways:
		var x: String = need.ways[k][0]
		var y: String = need.ways[k][1]
		if not on.has(x) or not on.has(y):
			continue
		if on[x] != on[y]:
			bad += 1
			print("ACROSS THE WATER ", k)
			continue
		var w := search(maps[on[x]], _at(out, x), _at(out, y), false)
		if w.is_empty():
			bad += 1
			print("NO WAY ", k, " ", _at(out, x), " -> ", _at(out, y))
			continue
		out.ways[k] = _flat(w)
		var ln := Folk.length(Folk.measured(w))
		far += ln
		if ln > 130.0:
			print("LONG ", k, " ", roundi(ln), " m")
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	print("WAYS %d ways, %d rounds, %d places, %d m in all, %d missing, %d ms" % [out.ways.size(), out.rounds.size(), out.nodes.size(), far, bad, Time.get_ticks_msec() - t])
	quit(1 if bad > 0 else 0)

static func _at(out: Dictionary, n: String) -> Vector2:
	return Vector2(out.nodes[n][0], out.nodes[n][1])

static func _flat(w: PackedVector2Array) -> Array:
	var flat: Array = []
	for p in w:
		flat.append(snappedf(p.x, 0.01))
		flat.append(snappedf(p.y, 0.01))
	return flat

## [point, which way one looks there, one of MAPS]: a front door (the way in), a place before one, a spot.
func _node(n: String, maps: Dictionary) -> Array:
	for m in MAPS:
		var d: Dictionary = spots[m]
		if n.begins_with("front:"):
			var q: Array = d.get("d/" + n.substr(6), [])
			if q.is_empty():
				continue
			var into := Vector2(sin(q[1]), cos(q[1]))
			var side := Vector2(into.y, -into.x)
			for r in [1.05, 1.35, 0.8, 1.7]:
				for s in [1.0, -1.0]:
					for o in [0.75, 1.0, 1.3]:
						var p: Vector2 = q[0] - into * o + side * s * r
						if not (maps[m].g as AStarGrid2D).is_point_solid(cell(maps[m], p)):
							return [p, wrapf(q[1] + PI, -PI, PI), m]
			return [q[0] - into * 0.9, wrapf(q[1] + PI, -PI, PI), m]
		if d.has("d/" + n):
			return [d["d/" + n][0], wrapf(d["d/" + n][1], -PI, PI), m]
		if d.has(n):
			return [d[n][0], d[n][1], m]
	return []

## {"g": AStarGrid2D, "at": corner, "n": size}: the streets of the city (all quarters in one), the harbour or the sewer.
func grid(id: String) -> Dictionary:
	var lo: Vector2 = LAND[id].position
	var hi: Vector2 = LAND[id].end
	var n := Vector2i(((hi - lo) / CELL).ceil())
	var block := PackedByteArray()                           # 1 = something stands there
	block.resize(n.x * n.y)
	var road := PackedByteArray()
	road.resize(n.x * n.y)
	spots[id] = {}
	var of := PackedByteArray()                              # which quarter a cell belongs to (its number in Plans.CITY)
	if id == "city":
		of.resize(n.x * n.y)
		for i in of.size():
			of[i] = Plans.CITY.find(Tunnels.side(lo.x + (i % n.x + 0.5) * CELL, lo.y + (i / n.x + 0.5) * CELL))
		for d in Data.DOORS:
			spots[id]["d/" + str(d)] = [Vector2(Data.DOORS[d][0], Data.DOORS[d][1]), Data.DOORS[d][2]]
		for p in Data.POSTS:
			spots[id][p] = [Vector2(Data.POSTS[p][0], Data.POSTS[p][1]), Data.POSTS[p][2]]
	for w in Finds.YAWS:
		if (Finds.WHERE[w][0] == "harbor") == (id == "harbor") and id != "sewer":
			spots[id][w] = [Vector2(Finds.WHERE[w][1].x, Finds.WHERE[w][1].z), Finds.YAWS[w]]
	for q in (Plans.CITY.map(func(c): return [c]) if id == "city" else [[id]]):
		var ar := Area.new()
		var pl = Plans.planner(q[0])
		pl.plan(ar, q[0])
		var solids: Array = ar.b.solids.duplicate()
		for s in ar.singles:
			if not s in SHUT:
				for w in ar.singles[s][0].solids:
					solids.append([ar.singles[s][1] * (w[0] as Transform3D), w[1]])
		for s in solids:
			_mark(block, n, lo, s, of, Plans.CITY.find(q[0]))
		if id == "city":
			for w in ([[Vector3(-26.55, 0.5, 13.18), Vector3(1.3, 1.0, 0.6)], [Vector3(-19.2, 0.5, 36.75), Vector3(0.8, 1.2, 0.8)]] if q[0] == "street" else []):
				_mark(block, n, lo, [Transform3D(Basis.IDENTITY, w[0]), w[1]], of, 0)      # the toy maker's table, the camera (turned2_errands.gd)
			var mine := Plans.CITY.find(q[0])
			for i in n.x * n.y:                              # nothing to walk on there (yards, the canal)
				if of[i] != mine or block[i] == 1:
					continue
				var p := lo + Vector2(i % n.x + 0.5, i / n.x + 0.5) * CELL
				if not ar.bounds.has_point(Vector3(p.x, 0.5, p.y)) and not Tunnels.inside(p.x, p.y) or ar.ground(Vector3(p.x, 0, p.y)) < -0.3:
					block[i] = 1
				if _carriage(p):
					road[i] = 1
		else:
			if id == "sewer":                                # only where the tunnels and the halls are
				var dug := PackedByteArray()
				dug.resize(n.x * n.y)
				for g in pl._rects:
					var from := Vector2i((((pl._rects[g][0] as Rect2).position - lo) / CELL).round())
					var to := Vector2i((((pl._rects[g][0] as Rect2).end - lo) / CELL).round())
					for j in range(maxi(from.y, 0), mini(to.y, n.y)):
						for i in range(maxi(from.x, 0), mini(to.x, n.x)):
							dug[j * n.x + i] = 1
				for i in n.x * n.y:
					if dug[i] == 0:
						block[i] = 1
			else:
				for i in n.x * n.y:
					var p := lo + Vector2(i % n.x + 0.5, i / n.x + 0.5) * CELL
					if not ar.bounds.has_point(Vector3(p.x, 0.5, p.y)):
						block[i] = 1
		for d in pl.k.doors:
			spots[id]["d/" + str(d)] = [Vector2(pl.k.doors[d][0].x, pl.k.doors[d][0].z), pl.k.doors[d][1]]
		for w in ar.spots:
			if not spots[id].has(w):
				spots[id][w] = [Vector2(ar.spots[w][0].x, ar.spots[w][0].z), ar.spots[w][1]]
		for w in ar.paths:
			if id == "city" and not paths.has(w):
				paths[w] = Array(ar.paths[w]).map(func(p): return Vector2(p.x, p.z))
		ar.free()
	# how far it is to the next wall, in cells (two passes, 3-4 chamfer)
	var far := PackedInt32Array()
	far.resize(n.x * n.y)
	for i in far.size():
		far[i] = 0 if block[i] == 1 else 9999
	for turn in 2:
		for j in range(n.y) if turn == 0 else range(n.y - 1, -1, -1):
			for i in range(n.x) if turn == 0 else range(n.x - 1, -1, -1):
				var c: int = j * n.x + i
				if far[c] == 0:
					continue
				for d in ([[-1, 0, 3], [0, -1, 3], [-1, -1, 4], [1, -1, 4]] if turn == 0 else [[1, 0, 3], [0, 1, 3], [1, 1, 4], [-1, 1, 4]]):
					var x: int = i + d[0]
					var y: int = j + d[1]
					if x >= 0 and y >= 0 and x < n.x and y < n.y:
						far[c] = mini(far[c], far[y * n.x + x] + d[2])
	var g := AStarGrid2D.new()
	g.region = Rect2i(Vector2i.ZERO, n)
	g.cell_size = Vector2(CELL, CELL)
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.update()
	g.fill_solid_region(g.region, true)
	for i in far.size():
		if far[i] == 0:
			continue
		var c := Vector2i(i % n.x, i / n.x)
		var m := far[i] / 3.0 * CELL
		if m > BODY:
			g.set_point_solid(c, false)
			g.set_point_weight_scale(c, 1.0 + 2.2 * clampf((1.0 - m) / 0.7, 0.0, 1.0) + (1.1 if road[i] == 1 else 0.0))
	return {"g": g, "at": lo, "n": n, "far": far, "road": road}

## The middle of her street and of Mill Street belongs to the carts.
static func _carriage(p: Vector2) -> bool:
	return p.x > 0.0 and p.x < 88.0 and absf(p.y) < 3.1 or p.x > 17.0 and p.x < 62.0 and p.y > 79.6 and p.y < 84.4

static func _mark(block: PackedByteArray, n: Vector2i, lo: Vector2, s: Array, of: PackedByteArray, mine: int) -> void:
	var t: Transform3D = s[0]
	var h: Vector3 = (s[1] as Vector3) * 0.5
	var low := INF
	var high := -INF
	var box := Rect2(Vector2(t.origin.x, t.origin.z), Vector2.ZERO)
	for i in 8:
		var p := t * Vector3(h.x * (1 if i & 1 else -1), h.y * (1 if i & 2 else -1), h.z * (1 if i & 4 else -1))
		low = minf(low, p.y)
		high = maxf(high, p.y)
		box = box.expand(Vector2(p.x, p.z))
	if low > 1.75 or high < 0.22:
		return
	var inv := t.affine_inverse()
	var a := Vector2i(((box.position - lo) / CELL).floor()).clampi(0, 100000)
	var e := Vector2i(((box.end - lo) / CELL).ceil())
	for j in range(a.y, mini(e.y, n.y)):
		for i in range(a.x, mini(e.x, n.x)):
			var p := lo + Vector2(i + 0.5, j + 0.5) * CELL
			if not of.is_empty() and of[j * n.x + i] != mine:
				continue
			var q := inv * Vector3(p.x, t.origin.y, p.y)
			if absf(q.x) <= h.x + 0.02 and absf(q.z) <= h.z + 0.02:
				block[j * n.x + i] = 1

static func cell(m: Dictionary, p: Vector2) -> Vector2i:
	return Vector2i(((p - m.at) / CELL).floor())

## The nearest free cell.
static func free_near(m: Dictionary, p: Vector2, reach: int = 9) -> Vector2i:
	var c := cell(m, p)
	var g: AStarGrid2D = m.g
	var best := Vector2i(-1, -1)
	var bd := INF
	for j in range(-reach, reach + 1):
		for i in range(-reach, reach + 1):
			var q := c + Vector2i(i, j)
			if g.is_in_boundsv(q) and not g.is_point_solid(q) and Vector2(i, j).length() < bd:
				bd = Vector2(i, j).length()
				best = q
	return best

## on_ground: it begins and ends on free ground, not at the very points (the rounds).
static func search(m: Dictionary, a: Vector2, z: Vector2, on_ground: bool) -> PackedVector2Array:
	var g: AStarGrid2D = m.g
	var ca := free_near(m, a)
	var cz := free_near(m, z)
	if ca.x < 0 or cz.x < 0:
		return PackedVector2Array()
	var ids := g.get_id_path(ca, cz)
	if ids.is_empty():
		return PackedVector2Array()
	var way := PackedVector2Array() if on_ground else PackedVector2Array([a])
	for c in ids:
		way.append((m.at as Vector2) + (Vector2(c) + Vector2(0.5, 0.5)) * CELL)
	if not on_ground:
		way.append(z)
	return _straight(m, way)

## Fewer corners: from every point straight on to the furthest one that costs no more than the way itself.
static func _straight(m: Dictionary, way: PackedVector2Array) -> PackedVector2Array:
	var cost := PackedFloat32Array([0.0])
	for i in range(1, way.size()):
		cost.append(cost[i - 1] + way[i].distance_to(way[i - 1]) * (_w(m, way[i]) + _w(m, way[i - 1])) * 0.5)
	var out := PackedVector2Array([way[0]])
	var i := 0
	while i < way.size() - 1:
		var j := mini(i + 90, way.size() - 1)
		var top := j
		while j > i + 1 and not _short(m, way, cost, i, j):      # in strides, then back step by step
			j = maxi(i + 1, j - 6)
		while j < top and j > i + 1 and _short(m, way, cost, i, j + 1):
			j += 1
		out.append(way[j])
		i = j
	return out

static func _short(m: Dictionary, way: PackedVector2Array, cost: PackedFloat32Array, i: int, j: int) -> bool:
	return _line(m, way[i], way[j]) <= (cost[j] - cost[i]) * 1.02 + 0.05

static func _w(m: Dictionary, p: Vector2) -> float:
	var c := cell(m, p)
	var g: AStarGrid2D = m.g
	if not g.is_in_boundsv(c):
		return 99.0
	return 1.0 if g.is_point_solid(c) and false else (30.0 if g.is_point_solid(c) else g.get_point_weight_scale(c))

static func _line(m: Dictionary, a: Vector2, z: Vector2) -> float:
	var d := a.distance_to(z)
	var n := maxi(1, int(d / 0.12))
	var s := 0.0
	for i in n:
		s += _w(m, a.lerp(z, (i + 0.5) / n)) * d / n
	return s

func picture(m: Dictionary, file: String) -> void:
	var n: Vector2i = m.n
	var im := Image.create(n.x, n.y, false, Image.FORMAT_RGB8)
	var g: AStarGrid2D = m.g
	for j in n.y:
		for i in n.x:
			var p := (m.at as Vector2) + (Vector2(i, j) + Vector2(0.5, 0.5)) * CELL
			var c := Color(0.12, 0.12, 0.15) if g.is_point_solid(Vector2i(i, j)) else (Color(0.62, 0.62, 0.60) if m.road[j * n.x + i] == 1 else Color(0.92, 0.90, 0.84))
			if fposmod(p.x, 10.0) < CELL or fposmod(p.y, 10.0) < CELL:
				c = c.lerp(Color(0.2, 0.4, 0.9), 0.45)
			im.set_pixel(i, j, c)
	im.save_png(file)
