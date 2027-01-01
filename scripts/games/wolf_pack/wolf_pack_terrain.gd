extends RefCounted

## Stonewater's ground (2026-11-25 map pass, owner: "much bigger maps, greater
## difference between high and low points, water / streams / waterfalls").
## Pure data, headless-testable. A height field on a 64 px grid, terraced into
## TIERS ledges with sharp cliffs (and soft ramps where the ramp noise says so),
## rivers carved downhill (a drop across a ledge = a waterfall), a lake, a dirt
## trail with fords, and a forest density for the tree placer.
## The game turns it into two textures for the ground shader; the engine asks it
## about water (wading / swimming) and cliffs (elk can't climb them, wolves scramble).
## A map is a RECIPE: later story levels add their own (rivers, lakes, falls on/off).

## World stretch (owner 2026-12-12: "just like Thrust, but bigger, another 3.5x"): the same recipes on a world 3.5x
## wider (the engine scales every map and mission position), cells 3.5x wider (was 64), same grid size.
const K := 3.5
const CELL := 64.0 * K
const TIERS := 5.0
const STEP := 1.0 / TIERS
## Height gain per cell above which the ground counts as a cliff face.
const CLIFF_SLOPE := 0.1

var gw: int = 0
var gh: int = 0
var world := Vector2.ZERO
var base := Vector2.ZERO            # the size the recipe's fractions are of (2026-12-28: the land without the shore)
var height := PackedFloat32Array()   # 0..1, terraced
var water := PackedFloat32Array()    # 0 dry .. 1 deep
var trail := PackedFloat32Array()    # 0..1 dirt trail
var forest := PackedFloat32Array()   # 0..1 tree density
var falls: Array = []                # world positions of waterfalls
var lake_c := Vector2.ZERO
var lakes: Array = []                # [{c: world pos, r: Vector2 radii}]
var autumn := false                  # the open world's season (2026-12-22): the 2D map shows turned leaves and dry grass
var snowy := false                   # snow on the ground (shader + trees + weather)
var snow := PackedFloat32Array()     # 0..1 snow lying here (the open world's North; a snowy map type is all snow)
## The great mountain (2026-12-16, owner: "in the north... make a HUGE mountain, that takes a while to climb, and offers
## a good view of the world"): its flanks are sheer (1 = no wolf scrambles up here), only its spiral trail climbs.
var sheer := PackedFloat32Array()
var peak := Vector2(-1, -1)          # world px of the summit (-1 = no mountain on this map)
var peak_r: float = 0.0              # its foot's radius, world px
var peak_trail: Array = []           # the spiral trail, foot to summit (world px)
var north_rows: int = 0              # grid rows added on top of the old land (the North); 0 on every other map
var east_cols: int = 0               # grid columns added right of the old land (the Greymane Steppe)
var south_rows: int = 0              # grid rows added under the old land (Millbrook)
var shore_rows: int = 0              # grid rows added under Millbrook, the whole width (the Saltwind Shore, 2026-12-28)
var shore_y0: int = 0                # its first row
var shore_s := PackedFloat32Array()  # per shore cell: how far out to sea (> 0) or inland (< 0), in parts of the band's depth
var sand := PackedFloat32Array()     # 0..1 sand lying here (beach, dunes, islands); empty on maps without a shore
var salt := PackedFloat32Array()     # 0..1 salt marsh (the shore's wet heath)
## The Far Isles (2026-12-29, owner: "make the map bigger"): `far_rows` more rows of open sea under the shore, with
## islands. They carry on the shore's own arrays (shore_s, sand, _fresh run to the last row; the unit of shore_s
## stays the SHORE's depth), so the tide, the swimming and the 3D sea work there as they do off the beach.
var far_rows: int = 0
var far_y0: int = 0                  # its first row (= shore_y0 + shore_rows)
var rock := PackedFloat32Array()     # 0..1 bare rock (skerries, sea stacks); empty on maps without the Far Isles
var heath := PackedFloat32Array()    # 0..1 the islands' own ground: 1 = heather moor, about 0.5 = short sea turf
var isles: Array = []                # the Far Isles' islands: [{id, kind, c, r (world px), top}]
const ISLE_KINDS := ["wood", "heath", "cliff", "rock", "sand", "stack"]
var _far_kind := PackedByteArray()   # per far cell: 0 = open sea, else 1 + the index in ISLE_KINDS of its island
var _isle_n := PackedFloat32Array()  # the islands as plain numbers, 7 each: c.x, c.y, r.x, r.y, sk, kind, top
var _row_isles := PackedInt32Array() # while building: where in _isle_n the islands near the row being built start
var _far_in := PackedFloat32Array()  # per far cell: how far in from the island's edge (0) to its middle (1)
## The tide (2026-12-29, owner: "add swimming animals and a tide"). The sea's bed and the beach are one slow slope
## through the shore line, and the sea's level rises and falls over it: `tide` -1 (low) .. 1 (high) moves the level
## by TIDE_H each way, which moves the water's edge about three cells (10 m) up or down the sand. The arrays stay as
## they were generated (the mean tide: every place and find is put down against those); water_at() works the sea's
## part out from the bed's height once the game has set a tide (tide_on).
const TIDE_H := 0.01125              # height the sea gains at high tide (0.18 m in the 3D world)
const TIDE_REACH := 0.05             # shore cells nearer the line than this (shore_s) are the sea's to wet
const SEA_SLOPE := 0.0225            # bed this far under the sea's level = full depth (water 1.0)
var tide: float = 0.0
var tide_on := false
var sea0: float = 0.0                # the mean sea level, in height units (the foot of the beach)
var _fresh := PackedFloat32Array()   # per shore cell: the water that is not the sea's (marsh pools, river mouths)
var _tide_py: float = INF            # world y above (north of) which no spot is the sea's
var core_gw: int = 0                 # the old land's grid size (it never changes, so its noise and shape do not either)
var core_gh: int = 0
var frozen := false                  # water is ice: walkable, slippery
var _path_grid: AStarGrid2D = null
var places_made := {}                # wolf_pack_places.gd ready_for(): this land's places, and for which map
var places_for := 0

## What each map type does to the ground (2026-12-12 world-gen pass): tiers = ledges (more = more
## stepped), cliff = how many ledge edges are sharp cliffs (0 = all soft ramps), rivers / lakes =
## counts, forest = tree density multiplier, big = frequency of the large hills, tilt = how much the
## ground rises towards one corner (the high country), snow / frozen = winter look and rules.
const KNOBS := {
	"hills": {"tiers": 5.0, "cliff": 0.9, "rivers": 2, "lakes": 1, "forest": 1.0, "big": 0.012, "tilt": 0.34},
	"valleys": {"tiers": 5.0, "cliff": 0.7, "rivers": 3, "lakes": 1, "forest": 1.25, "big": 0.010, "tilt": 0.45},
	"highlands": {"tiers": 7.0, "cliff": 1.0, "rivers": 1, "lakes": 1, "forest": 0.55, "big": 0.014, "tilt": 0.5},
	"marsh": {"tiers": 3.0, "cliff": 0.25, "rivers": 4, "lakes": 3, "forest": 0.7, "big": 0.008, "tilt": 0.1},
	"badlands": {"tiers": 7.0, "cliff": 1.0, "rivers": 1, "lakes": 0, "forest": 0.25, "big": 0.016, "tilt": 0.35},
	"tundra": {"tiers": 5.0, "cliff": 0.5, "rivers": 2, "lakes": 2, "forest": 0.9, "big": 0.011, "tilt": 0.3, "snow": true, "frozen": true},
	"ice": {"tiers": 4.0, "cliff": 0.4, "rivers": 1, "lakes": 4, "forest": 0.35, "big": 0.009, "tilt": 0.15, "snow": true, "frozen": true},
}

## Builds a recipe from a map dictionary (wolf_pack_data MAPS / quick maps): the den, Howl Point
## and herds decide where the flat ground, the meadow and the trail go; the rest comes from the
## seed and the type's knobs. Positions are fractions of the map, like the old VALLEY recipe.
static func recipe_for(map_d: Dictionary) -> Dictionary:
	# var size := Vector2(float(map_d.w), float(map_d.h))
	# 2026-12-28: every fraction in a recipe is of the land WITHOUT the shore ("base"), so a spot of the older lands
	# comes back as exactly the number it was before the shore was added (x / old * old, not x / new * new: the
	# last bits differed, and a lake edge or a fishing pool moved with them). The shore's own spots go past 1 in y.
	# var size := Vector2(float(map_d.w), float(map_d.h) - float(map_d.get("shore", 0.0)))
	# 2026-12-29: nor the Far Isles ("far") under the shore.
	var size := Vector2(float(map_d.w), float(map_d.h) - float(map_d.get("shore", 0.0)) - float(map_d.get("far", 0.0)))
	var kn: Dictionary = KNOBS.get(str(map_d.get("type", "hills")), KNOBS.hills)
	var r := RandomNumberGenerator.new()
	r.seed = int(map_d.seed) * 977 + 31
	var den: Vector2 = map_d.den
	var lm: Vector2 = map_d.landmark
	var meadow := lm
	var trail_pts: Array = [den / size]
	var herds: Array = map_d.get("herds", [])
	if herds.size() > 0:
		var sum := Vector2.ZERO
		for hd in herds:
			sum += hd.at as Vector2
		meadow = sum / float(herds.size())
	# A map that names its meadow keeps it when herds are added (the open world, 2026-12-16).
	meadow = map_d.get("meadow", meadow)
	trail_pts.append(lm / size)
	if herds.size() > 0:
		trail_pts.append((herds[0].at as Vector2) / size)
	# The North (2026-12-16): `north` map px were added on top of the old land. The random rivers and lake are
	# drawn in the old land's fractions (`core`) and moved into the new map, so the old land keeps its shape.
	var north: float = float(map_d.get("north", 0.0))
	# The Greymane Steppe (east) and Millbrook (south) were added the same way (2026-12-16, second round).
	var east: float = float(map_d.get("east", 0.0))
	var south: float = float(map_d.get("south", 0.0))
	# The Saltwind Shore (2026-12-28, owner: "make the map bigger"): `shore` map px under Millbrook, the whole width.
	var shore: float = float(map_d.get("shore", 0.0))
	var core := Rect2(0.0, north / size.y, (size.x - east) / size.x, (size.y - north - south) / size.y)
	var core_size := Vector2(size.x - east, size.y - north - south)
	# (2026-12-28, a few hours: the shore was taken off here while `size` still held it)
	# var core := Rect2(0.0, north / size.y, (size.x - east) / size.x, (size.y - north - south - shore) / size.y)
	# var core_size := Vector2(size.x - east, size.y - north - south - shore)
	var den_c := den - Vector2(0, north)
	var lm_c := lm - Vector2(0, north)
	# Rivers: from a random point on one edge to a point on another, with bends; they keep
	# clear of the den and the Howl Point (pushed aside in _auto_river).
	var rivers: Array = []
	for k in int(kn.rivers):
		var rv: Dictionary = _auto_river(r, core_size, den_c, lm_c, 0.8 if k == 0 else 0.6)
		var pts2: Array = []
		for q in rv.pts:
			pts2.append(core.position + (q as Vector2) * core.size)
		rv.pts = pts2
		rivers.append(rv)
	var lk: Array = []
	var lk_core: Array = []   # the same lakes in old-land fractions, for the spacing test below
	# The open world (2026-12-13) places a pond by hand, next to the den: {c, r} in map px (like every other
	# spot in a map, so the engine's stretch scales them too).
	for q0 in map_d.get("lakes", []):
		lk.append({"c": (q0.c as Vector2) / size, "r": (q0.r as Vector2) / size})
		lk_core.append(((q0.c as Vector2) - Vector2(0, north)) / core_size)
	for q1 in map_d.get("trail_more", []):
		trail_pts.append(core.position + (q1 as Vector2) * core.size)   # (old land's fractions: the line keeps its way)
	for k in int(kn.lakes):
		for _t in 12:
			var c := Vector2(r.randf_range(0.12, 0.88), r.randf_range(0.12, 0.88))
			var ok := (c * core_size).distance_to(den_c) > 1400.0 * K and (c * core_size).distance_to(lm_c) > 1100.0 * K
			for q in lk_core:
				if (q as Vector2).distance_to(c) < 0.25:
					ok = false
			if ok:
				var rr: Vector2 = Vector2(r.randf_range(0.04, 0.075), r.randf_range(0.045, 0.08)) * (1.5 if str(map_d.get("type", "")) == "ice" else 1.0)
				lk.append({"c": core.position + c * core.size, "r": rr * core.size})
				lk_core.append(c)
				break
	# Lakes and rivers of the new lands go after the old ones (the old ones keep their numbers: places are saved by them).
	for q4 in map_d.get("lakes_more", []):
		lk.append({"c": (q4.c as Vector2) / size, "r": (q4.r as Vector2) / size})
	var sl: Dictionary = map_d.get("south_land", {})
	if (sl.get("river", []) as Array).size() > 1:
		rivers.append({"pts": (sl.river as Array).map(func(q5): return (q5 as Vector2) / size), "w": 1.3, "fixed": true})
	var out := {"seed": int(map_d.seed), "den": den / size, "landmark": lm / size, "meadow": meadow / size, "rivers": rivers,
		"base": size, "lakes": lk, "trail": trail_pts, "knobs": kn, "ridge": map_d.get("ridge", {}), "tilt_dir": Vector2.from_angle(r.randf() * TAU)}
	if north > 0.0:
		var nd: Dictionary = map_d.get("north_land", {})
		var nt: Array = []
		for q2 in nd.get("trail", []):
			nt.append((q2 as Vector2) / size)
		out["north"] = {"frac": north / size.y, "pass_x": float(nd.get("pass_x", 0.5)), "trail": nt,
			"flat": ((nd.get("flat", []) as Array).map(func(q3): return (q3 as Vector2) / size))}
		if nd.has("peak"):
			var pk: Dictionary = nd.peak
			# "top", not "h": the engine stretches every "h" with the map (an 8.5 became 74 and a flat mesa).
			out["north"]["peak"] = {"c": (pk.c as Vector2) / size, "r": (pk.r as Vector2) / size, "h": float(pk.get("top", 8.5)), "turn0": float(pk.get("turn0", 0.6))}
			out["north"]["trail_peak"] = (nd.get("trail_peak", []) as Array).map(func(q10): return (q10 as Vector2) / size)
	if east > 0.0:
		var ed: Dictionary = map_d.get("east_land", {})
		out["east"] = {"frac": east / size.x, "pass_y": float(ed.get("pass_y", 0.5)),
			"trail": (ed.get("trail", []) as Array).map(func(q6): return (q6 as Vector2) / size),
			"flat": (ed.get("flat", []) as Array).map(func(q7): return (q7 as Vector2) / size)}
	if south > 0.0:
		var roads: Array = []
		for rd in sl.get("road", []):
			roads.append((rd as Array).map(func(q8): return (q8 as Vector2) / size))
		var fields: Array = []
		for fr in sl.get("fields", []):
			fields.append(Rect2((fr as Rect2).position / size, (fr as Rect2).size / size))
		out["south"] = {"frac": south / size.y, "pass_x": float(sl.get("pass_x", 0.5)), "road": roads, "fields": fields,
			"flat": (sl.get("flat", []) as Array).map(func(q9): return (q9 as Vector2) / size)}
	if shore > 0.0:
		var hl: Dictionary = map_d.get("shore_land", {})
		var trails: Array = []
		for tr0 in hl.get("trails", []):
			trails.append((tr0 as Array).map(func(q12): return (q12 as Vector2) / size))
		var bars: Array = []
		for br0 in hl.get("bars", []):
			bars.append((br0 as Array).map(func(q13): return (q13 as Vector2) / size))
		var isles: Array = []
		for is0 in hl.get("isles", []):
			isles.append({"c": (is0.c as Vector2) / size, "r": (is0.r as Vector2) / size, "top": float(is0.get("top", 0.0))})
		out["shore"] = {"frac": shore / size.y, "pass_x": float(hl.get("pass_x", 0.5)), "trails": trails, "bars": bars, "isles": isles,
			"head_x": float(hl.get("head_x", -1.0)), "bay_x": float(hl.get("bay_x", -1.0)),
			"flat": (hl.get("flat", []) as Array).map(func(q14): return (q14 as Vector2) / size),
			"hill": (hl.get("hill", []) as Array).map(func(q15): return (q15 as Vector2) / size)}
		if (hl.get("creek", []) as Array).size() > 1:
			rivers.append({"pts": (hl.creek as Array).map(func(q16): return (q16 as Vector2) / size), "w": 0.9, "fixed": true})
	# The Far Isles (2026-12-29): `far` map px of open sea under the shore (only on a map that has a shore).
	var far: float = float(map_d.get("far", 0.0))
	if far > 0.0 and shore > 0.0:
		var fl: Dictionary = map_d.get("far_land", {})
		var f_isles: Array = []
		for is1 in fl.get("isles", []):
			f_isles.append({"id": str(is1.get("id", "")), "c": (is1.c as Vector2) / size, "r": (is1.r as Vector2) / size,
				"top": float(is1.get("top", 0.0)), "kind": str(is1.get("kind", "rock"))})
		var f_bars: Array = []
		for br1 in fl.get("bars", []):
			f_bars.append((br1 as Array).map(func(q17): return (q17 as Vector2) / size))
		var f_trails: Array = []
		for tr2 in fl.get("trails", []):
			f_trails.append((tr2 as Array).map(func(q18): return (q18 as Vector2) / size))
		var f_flat: Array = []
		for fl1 in fl.get("flat", []):
			f_flat.append({"c": (fl1.c as Vector2) / size, "lift": float(fl1.get("lift", 0.05))})
		out["far"] = {"frac": far / size.y, "isles": f_isles, "bars": f_bars, "trails": f_trails, "flat": f_flat}
	return out

static func _auto_river(r: RandomNumberGenerator, size: Vector2, den: Vector2, lm: Vector2, w: float) -> Dictionary:
	var a := _edge_point(r)
	var b := _edge_point(r)
	for _t in 8:
		if a.distance_to(b) > 0.7:
			break
		b = _edge_point(r)
	var pts: Array = [a]
	var n := 5
	for i in range(1, n):
		var t := float(i) / float(n)
		var q := a.lerp(b, t) + Vector2(r.randf_range(-0.08, 0.08), r.randf_range(-0.08, 0.08))
		# Keep the banks off the den and the Howl Point.
		for keep in [den / size, lm / size]:
			var d: Vector2 = q - keep
			if d.length() < 0.16:
				q = keep + (d.normalized() if d.length() > 0.001 else Vector2.RIGHT) * 0.16
		pts.append(q.clamp(Vector2(0.02, 0.02), Vector2(0.98, 0.98)))
	pts.append(b)
	return {"pts": pts, "w": w + r.randf_range(0.0, 0.4)}

static func _edge_point(r: RandomNumberGenerator) -> Vector2:
	match r.randi() % 4:
		0: return Vector2(r.randf_range(0.1, 0.9), 0.0)
		1: return Vector2(r.randf_range(0.1, 0.9), 1.0)
		2: return Vector2(0.0, r.randf_range(0.1, 0.9))
	return Vector2(1.0, r.randf_range(0.1, 0.9))

static var _cache := {}
static var halt := false                # the land being built is not wanted any more (wolf_pack_prep.gd): stop at the next row

## Built maps are kept (one per recipe seed, type and size): building one takes a moment.
static func get_map(map_d: Dictionary):
	var key := _map_key(map_d)
	if not _cache.has(key):
		if _cache.size() > 6:
			_cache.clear()
		var t = load("res://scripts/games/wolf_pack/wolf_pack_terrain.gd").new()
		t.build(Vector2(float(map_d.w), float(map_d.h)), recipe_for(map_d))
		if halt:
			return t
		_cache[key] = t
	return _cache[key]

## The map if it was built before in this session, else null.
static func made(map_d: Dictionary):
	return _cache.get(_map_key(map_d))

## A land read back from the disk (wolf_pack_prep.gd): what packed() gave.
static func restored(map_d: Dictionary, d: Dictionary):
	var t = load("res://scripts/games/wolf_pack/wolf_pack_terrain.gd").new()
	for k in d:
		t.set(k, d[k])
	_cache[_map_key(map_d)] = t
	return t

## Everything build() worked out, by the name of its variable.
func packed() -> Dictionary:
	var out := {}
	for q in get_property_list():
		if q.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not q.name in ["_path_grid", "places_made", "places_for", "halt", "_cache"]:
			out[str(q.name)] = get(q.name)
	return out

static func _map_key(map_d: Dictionary) -> String:
	# var key := "%d_%s_%d_%d_%d_%d_%d_%d" % [int(map_d.seed), str(map_d.get("type", "")), int(map_d.w), int(map_d.h), int(map_d.get("north", 0.0)), int(map_d.get("east", 0.0)), int(map_d.get("south", 0.0)), int(map_d.get("shore", 0.0))]
	var key := "%d_%s_%d_%d_%d_%d_%d_%d_%d" % [int(map_d.seed), str(map_d.get("type", "")), int(map_d.w), int(map_d.h), int(map_d.get("north", 0.0)), int(map_d.get("east", 0.0)), int(map_d.get("south", 0.0)), int(map_d.get("shore", 0.0)), int(map_d.get("far", 0.0))]
	return key

func build(size: Vector2, recipe: Dictionary) -> void:
	world = size
	base = recipe.get("base", size)   # what the recipe's fractions are of (the land without the shore)
	var fs: Vector2 = base
	var kn: Dictionary = recipe.knobs
	snowy = bool(kn.get("snow", false))
	frozen = bool(kn.get("frozen", false))
	gw = int(ceil(size.x / CELL)) + 1
	gh = int(ceil(size.y / CELL)) + 1
	var n := gw * gh
	height.resize(n)
	water.resize(n)
	trail.resize(n)
	forest.resize(n)
	snow.resize(n)
	sheer.resize(n)
	sheer.fill(0.0)
	peak = Vector2(-1, -1)
	peak_r = 0.0
	peak_trail = []
	water.fill(0.0)
	trail.fill(0.0)
	snow.fill(1.0 if snowy else 0.0)
	# The North: whole grid rows on top of the old land. The noise is shifted by as many rows, so every old
	# cell reads the same noise it always did; `fc` below is a cell's place in the old land's fractions.
	var nrec: Dictionary = recipe.get("north", {})
	north_rows = int(round(float(nrec.get("frac", 0.0)) * fs.y / CELL))
	var erec: Dictionary = recipe.get("east", {})
	var srec: Dictionary = recipe.get("south", {})
	east_cols = int(round(float(erec.get("frac", 0.0)) * fs.x / CELL))
	south_rows = int(round(float(srec.get("frac", 0.0)) * fs.y / CELL))
	var hrec: Dictionary = recipe.get("shore", {})
	shore_rows = int(round(float(hrec.get("frac", 0.0)) * fs.y / CELL))
	core_gw = gw - east_cols
	# core_gh = gh - north_rows - south_rows
	# core_gh = gh - north_rows - south_rows - shore_rows
	var frec: Dictionary = recipe.get("far", {}) if shore_rows > 0 else {}
	far_rows = int(round(float(frec.get("frac", 0.0)) * fs.y / CELL))
	core_gh = gh - north_rows - south_rows - shore_rows - far_rows
	shore_y0 = north_rows + core_gh + south_rows
	far_y0 = shore_y0 + shore_rows
	rock = PackedFloat32Array()
	heath = PackedFloat32Array()
	_far_kind = PackedByteArray()
	_far_in = PackedFloat32Array()
	isles = []
	if far_rows > 0:
		rock.resize(n)
		rock.fill(0.0)
		heath.resize(n)
		heath.fill(0.0)
		_far_kind.resize(far_rows * gw)
		_far_kind.fill(0)
		_far_in.resize(far_rows * gw)
		_far_in.fill(0.0)
		for is2 in frec.get("isles", []):
			var ir: Vector2 = (is2.r as Vector2) * fs
			isles.append({"id": str(is2.id), "kind": str(is2.kind), "ki": maxi(0, ISLE_KINDS.find(str(is2.kind))), "c": (is2.c as Vector2) * fs,
				"r": ir, "top": float(is2.top), "sk": minf(ir.x, ir.y) / (float(shore_rows) * CELL)})
		_isle_n = PackedFloat32Array()
		for isl in isles:
			_isle_n.append_array(PackedFloat32Array([(isl.c as Vector2).x, (isl.c as Vector2).y, (isl.r as Vector2).x, (isl.r as Vector2).y, float(isl.sk), float(isl.ki), float(isl.top)]))
	shore_s = PackedFloat32Array()
	sand = PackedFloat32Array()
	salt = PackedFloat32Array()
	_fresh = PackedFloat32Array()
	_tide_py = INF
	tide = 0.0
	tide_on = false
	sea0 = STEP + 0.0025   # _shore_height's beach starts here
	var smooth := PackedFloat32Array()   # the shore's heights before the ledges are cut (dunes and beach have none)
	if shore_rows > 0:
		shore_s.resize((gh - shore_y0) * gw)
		smooth.resize((gh - shore_y0) * gw)
		sand.resize(n)
		sand.fill(0.0)
		salt.resize(n)
		salt.fill(0.0)
	_noise_rows = north_rows
	falls.clear()
	lakes.clear()
	_path_grid = null
	var sd: int = recipe.seed
	var tiers: float = float(kn.tiers)
	var big := _noise(sd, float(kn.big), 5)
	var mid := _noise(sd + 1, 0.04, 3)
	var ramp := _noise(sd + 2, 0.03, 2)
	var woods := _noise(sd + 3, 0.035, 4)
	var den: Vector2 = recipe.den * fs
	var lm: Vector2 = recipe.landmark * fs
	var meadow: Vector2 = recipe.meadow * fs
	var tilt: Vector2 = recipe.tilt_dir
	var tilt_k: float = float(kn.tilt)
	var core_hf: float = float(core_gh)
	var outer: bool = north_rows > 0 or east_cols > 0 or south_rows > 0 or shore_rows > 0
	var bigs := _noise(sd + 21, 0.05, 3) if outer else PackedFloat32Array()
	# A ridge across the map with one pass through it (the open world's border of a region): {x, gap} in
	# fractions of the map. West of it the woods are thicker.
	var ridge: Dictionary = recipe.get("ridge", {})
	var ridge_x: float = float(ridge.get("x", -1.0))
	var ridge_gap: float = float(ridge.get("gap", 0.5))
	# 1. Raw height: noise over a tilt towards one corner (high country), a hill under Howl Point.
	for y in gh:
		if halt:
			return
		if far_rows > 0 and y >= far_y0:
			# which islands can reach this row at all (most rows: none, or one)
			_row_isles.clear()
			var py: float = float(y) * CELL
			var m0 := 0
			while m0 < _isle_n.size():
				if absf((py - _isle_n[m0 + 1]) / _isle_n[m0 + 3]) < 2.2:
					_row_isles.append(m0)
				m0 += 7
		for x in gw:
			var i := y * gw + x
			var p := Vector2(x, y) * CELL
			if far_rows > 0 and y >= far_y0:
				# The Far Isles: the shore's line carried on (all sea down here), and the islands. Nothing of the
				# old land's shape reaches this far, so none of it is worked out.
				var jf0 := (y - shore_y0) * gw + x
				shore_s[jf0] = _coast(x, y, i, p, big, mid, bigs, hrec)
				height[i] = clampf(_far_cell(jf0, (y - far_y0) * gw + x, i, p, big, mid, bigs, frec), 0.0, 2.2)
				smooth[jf0] = height[i]
				continue
			var f := Vector2(float(x) / core_gw, float(y - north_rows) / core_hf)
			var along: float = (f - Vector2(0.5, 0.5)).dot(tilt) + 0.5
			var hv: float = big[i] * 0.62 + mid[i] * 0.16 + along * tilt_k + (0.5 - tilt_k * 0.5) * 0.4 - 0.12
			hv += 0.30 * exp(-p.distance_squared_to(lm) / (1500.0 * K * 1500.0 * K))
			# Flat ground at the den and in the meadow (soft pull to one level).
			hv = lerpf(hv, 0.33, exp(-p.distance_squared_to(den) / (900.0 * K * 900.0 * K)))
			hv = lerpf(hv, 0.5, 0.8 * exp(-p.distance_squared_to(meadow) / (1700.0 * K * 1700.0 * K)))
			if ridge_x >= 0.0:
				var rdx: float = (f.x - ridge_x) / 0.02
				var rgy: float = (f.y - ridge_gap) / 0.045
				hv = lerpf(hv, 0.92, exp(-rdx * rdx) * (1.0 - exp(-rgy * rgy)))
				hv = lerpf(hv, 0.42, exp(-rdx * rdx * 0.25) * exp(-rgy * rgy))
			if shore_rows > 0 and y >= shore_y0:
				# The shore runs under Millbrook AND under the steppe: it is asked first.
				var j0 := (y - shore_y0) * gw + x
				shore_s[j0] = _coast(x, y, i, p, big, mid, bigs, hrec)
				var edge: float = _east_height(hv, f, i, big, mid, bigs, erec, p) if x >= core_gw else _south_height(hv, f, i, big, mid, srec, p)
				height[i] = clampf(_shore_height(edge, shore_s[j0], x, y, i, p, big, mid, bigs, hrec), 0.0, 1.2)
				smooth[j0] = height[i]
				continue
			if x >= core_gw:
				height[i] = clampf(_east_height(hv, f, i, big, mid, bigs, erec, p), 0.0, 2.4)
				continue
			if y >= north_rows + core_gh:
				height[i] = clampf(_south_height(hv, f, i, big, mid, srec, p), 0.0, 1.6)
				continue
			if f.y < 0.0:
				hv = _north_height(hv, f, i, big, mid, bigs, nrec, p)
				height[i] = clampf(hv, 0.0, 11.0)   # 2.4 until the great mountain (2026-12-16)
				continue
			height[i] = clampf(hv, 0.0, 0.999)
	# 2. Trail mask first: the trail ramps through the ledges instead of cliffing.
	var tr_pts: Array = []
	for q in recipe.trail:
		tr_pts.append((q as Vector2) * fs)
	_stamp_line(_wiggle(tr_pts, sd + 9, 80.0 * K), 1.6, trail)
	if north_rows > 0:
		var nt_pts: Array = []
		for q in nrec.get("trail", []):
			nt_pts.append((q as Vector2) * fs)
		if nt_pts.size() > 1:
			_stamp_line(_wiggle(nt_pts, sd + 19, 60.0 * K), 1.9, trail)
		# The great mountain's trail: a spiral round and up, from the foot on the side of the pass to the summit.
		if peak.x >= 0.0:
			peak_trail = _peak_spiral(float((nrec.peak as Dictionary).get("turn0", 0.6)))
			_stamp_line(peak_trail, 2.2, trail)
			var tp: Array = (nrec.get("trail_peak", []) as Array).map(func(q11): return (q11 as Vector2) * fs)
			if tp.size() > 1:
				_stamp_line(_wiggle(tp, sd + 29, 40.0 * K), 1.7, trail)   # from the Frost Cave to the mountain's foot
	if east_cols > 0:
		var et_pts: Array = (erec.get("trail", []) as Array).map(func(q): return (q as Vector2) * fs)
		if et_pts.size() > 1:
			_stamp_line(_wiggle(et_pts, sd + 23, 70.0 * K), 1.7, trail)
	# Millbrook's road (2026-12-16): people made it, so it runs nearly straight and wide.
	var ri := 0
	for rd in srec.get("road", []):
		var rd_pts: Array = (rd as Array).map(func(q): return (q as Vector2) * fs)
		if rd_pts.size() > 1:
			_stamp_line(_wiggle(rd_pts, sd + 31 + ri, 14.0 * K), 2.1, trail)
		ri += 1
	var hi2 := 0
	for tr1 in hrec.get("trails", []):
		var ht_pts: Array = (tr1 as Array).map(func(q): return (q as Vector2) * fs)
		if ht_pts.size() > 1:
			_stamp_line(_wiggle(ht_pts, sd + 41 + hi2, 26.0 * K), 1.7, trail)
		hi2 += 1
	var fi2 := 0
	for tr3 in frec.get("trails", []):
		var ft_pts: Array = (tr3 as Array).map(func(q): return (q as Vector2) * fs)
		if ft_pts.size() > 1:
			_stamp_line(_wiggle(ft_pts, sd + 61 + fi2, 22.0 * K), 1.5, trail)
		fi2 += 1
	_mark_sheer()
	# 3. Terraces: sharp ledges, soft ramps where the ramp noise is low or on the trail.
	var cliff_k: float = float(kn.cliff)
	for i in n:
		var x: float = height[i] * tiers
		var k := floorf(x)
		var fr := x - k
		var sharp := smoothstep(0.46, 0.54, fr)
		var cl := smoothstep(0.44 - 0.12 * cliff_k, 0.52 - 0.08 * cliff_k, ramp[i]) * (1.0 - trail[i])
		height[i] = (k + lerpf(fr, sharp, cl)) / tiers
	# The shore keeps its smooth shape (sand does not stand in ledges); its first rows ease out of Millbrook's.
	if shore_rows > 0:
		for y in range(shore_y0, gh):
			var ease := smoothstep(0.0, 5.0, float(y - shore_y0))
			for x in gw:
				var i := y * gw + x
				height[i] = lerpf(height[i], smooth[(y - shore_y0) * gw + x], ease)
	# 4. Lakes, then rivers carved downhill.
	var level := 1.0 / tiers
	for lk in recipe.lakes:
		var lc: Vector2 = lk.c * fs
		var rr: Vector2 = lk.r * fs
		lakes.append({"c": lc, "r": rr})
		if lake_c == Vector2.ZERO:
			lake_c = lc
		# for y in gh:
		#	for x in gw:
		# 2026-12-29: only the cells a lake can reach (its edge wobbles by a quarter of its size at most, and its
		# shore ends at 1.6): the same cells change as before, without walking the whole land once per lake.
		for y in range(maxi(0, int(floor((lc.y - rr.y * 1.9) / CELL))), mini(gh, int(ceil((lc.y + rr.y * 1.9) / CELL)) + 1)):
			for x in range(maxi(0, int(floor((lc.x - rr.x * 1.9) / CELL))), mini(gw, int(ceil((lc.x + rr.x * 1.9) / CELL)) + 1)):
				var i := y * gw + x
				var d := ((Vector2(x, y) * CELL - lc) / rr)
				var edge: float = d.length() + (mid[i] - 0.5) * 0.5
				if edge < 1.0:
					height[i] = minf(height[i], level - 0.02)
					water[i] = maxf(water[i], clampf((1.0 - edge) * 2.5, 0.08, 1.0))
				elif edge < 1.6:
					height[i] = minf(height[i], lerpf(level, height[i], (edge - 1.0) / 0.6))
	for rv in recipe.rivers:
		var pts: Array = []
		for q in rv.pts:
			pts.append((q as Vector2) * fs)
		_carve_river(_wiggle(pts, sd + pts.size(), (30.0 if rv.get("fixed", false) else 140.0) * K), float(rv.w), level)
	# The sea (2026-12-28): one flat bed past the shore line, so its sheet lies level; deeper the further out. A bar
	# of sand is shallow all the way (a wolf wades it to the island). Sand and salt marsh for the ground's colours.
	if shore_rows > 0:
		var bar := PackedFloat32Array()
		bar.resize(n)
		bar.fill(0.0)
		for br in hrec.get("bars", []):
			var b_pts: Array = (br as Array).map(func(q): return (q as Vector2) * fs)
			if b_pts.size() > 1:
				_stamp_line(_wiggle(b_pts, sd + 47, 10.0 * K), 2.4, bar)
		var fb := 0
		for br2 in frec.get("bars", []):
			var fb_pts: Array = (br2 as Array).map(func(q): return (q as Vector2) * fs)
			if fb_pts.size() > 1:
				_stamp_line(_wiggle(fb_pts, sd + 53 + fb, 14.0 * K), 2.6, bar)
			fb += 1
		for y in range(shore_y0, gh):
			var tt := float(y - shore_y0 + 1) / float(shore_rows)
			for x in gw:
				var i := y * gw + x
				var s0: float = shore_s[(y - shore_y0) * gw + x]
				if s0 > 0.0:
					height[i] = level - 0.02
					water[i] = maxf(water[i], clampf(0.1 + s0 / 0.05, 0.1, 1.0))
					if bar[i] > 0.25:
						water[i] = minf(water[i], 0.2)
					sand[i] = 1.0
				elif y >= far_y0 and far_rows > 0:
					# An island of the Far Isles: sand only round its edge (a cay is all sand, a stack has none).
					var fkd: int = int(_far_kind[(y - far_y0) * gw + x]) - 1
					var dry: float = 1.0 - clampf(water[i] * 4.0, 0.0, 1.0)
					var ring: float = [smoothstep(-0.085, -0.04, s0), smoothstep(-0.085, -0.04, s0), smoothstep(-0.04, -0.012, s0),
						0.12 + 0.5 * smoothstep(-0.012, 0.0, s0), 1.0, 0.25 * smoothstep(-0.012, 0.0, s0)][maxi(fkd, 0)]
					sand[i] = ring * dry
					rock[i] = [0.0, 0.0, 0.0, 0.85, 0.0, 1.0][maxi(fkd, 0)] * (1.0 - sand[i])
					heath[i] = [0.4, 1.0, 0.55, 0.0, 0.0, 0.0][maxi(fkd, 0)] * (1.0 - sand[i]) * dry
				else:
					sand[i] = smoothstep(-0.34, -0.2, s0) * (1.0 - clampf(water[i] * 4.0, 0.0, 1.0))
					salt[i] = smoothstep(0.03, 0.1, tt) * (1.0 - smoothstep(-0.34, -0.2, s0))
	# 5. Fords: where the trail crosses water it is shallow.
	for i in n:
		if trail[i] > 0.5 and water[i] > 0.0:
			water[i] = minf(water[i], 0.22)
	# 5b. The tide's bed (2026-12-29): under the sea the ground carries on down from the foot of the beach as deep
	# as the water above it says (it was one flat shelf), so a falling sea uncovers it strip by strip and the sand
	# bar comes up dry. What is not the sea's water in the shore's cells is kept apart for water_at().
	if shore_rows > 0:
		# _fresh.resize(shore_rows * gw)
		_fresh.resize((gh - shore_y0) * gw)   # (2026-12-29: the Far Isles' rows too)
		var top := gh
		for y in range(shore_y0, gh):
			for x in gw:
				var i := y * gw + x
				var j := (y - shore_y0) * gw + x
				if shore_s[j] > 0.0:
					height[i] = sea0 - (water[i] - 0.1) * SEA_SLOPE
					_fresh[j] = 0.0
				else:
					_fresh[j] = water[i]
				if shore_s[j] > -TIDE_REACH and y < top:
					top = y
		_tide_py = float(top - 1) * CELL
	# 6. Forest: clumps, none in water, on the trail, at the den or in the meadow.
	var fk: float = float(kn.forest)
	for y in gh:
		if halt:
			return
		for x in gw:
			var i := y * gw + x
			if far_rows > 0 and y >= far_y0 and _far_kind[(y - far_y0) * gw + x] == 0:
				forest[i] = 0.0   # the open sea of the Far Isles
				continue
			var p := Vector2(x, y) * CELL
			var fo := smoothstep(0.42 - 0.06 * minf(fk, 1.3), 0.62 - 0.04 * minf(fk, 1.3), woods[i]) * minf(1.0, fk + 0.2)
			if ridge_x >= 0.0 and float(x) / core_gw < ridge_x - 0.02:
				fo = maxf(fo, smoothstep(0.3, 0.46, woods[i]))
			fo *= 1.0 - clampf(water[i] * 6.0, 0.0, 1.0)
			fo *= 1.0 - trail[i]
			fo *= smoothstep(500.0, 900.0, p.distance_to(den))
			fo *= smoothstep(900.0, 1700.0, p.distance_to(meadow)) * 0.85 + 0.15
			fo *= smoothstep(350.0, 600.0, p.distance_to(lm))
			if far_rows > 0 and y >= far_y0:
				# The Far Isles: pines in the lee on a wooded island, a few wind-bent ones on a heath, none elsewhere.
				var fk2: int = int(_far_kind[(y - far_y0) * gw + x]) - 1
				var fin: float = _far_in[(y - far_y0) * gw + x]
				var keep: float = (1.0 - clampf(water[i] * 6.0, 0.0, 1.0)) * (1.0 - trail[i])
				if fk2 == 0:
					fo = smoothstep(0.36, 0.58, woods[i]) * smoothstep(0.2, 0.42, fin) * 0.85 * keep
				elif fk2 == 1:
					fo = smoothstep(0.5, 0.7, woods[i]) * smoothstep(0.3, 0.55, fin) * 0.3 * keep
				else:
					fo = 0.0
				for q in frec.get("flat", []):
					fo *= smoothstep(300.0 * K * 0.5, 560.0 * K * 0.5, p.distance_to((q.c as Vector2) * fs))
			elif shore_rows > 0 and y >= shore_y0:
				# The shore: none on the sand, pine and birch stands on the back of the dunes, clumps out in the marsh.
				var s1: float = shore_s[(y - shore_y0) * gw + x]
				fo *= 0.75 * smoothstep(-0.24, -0.36, s1) * (0.25 + 0.75 * smoothstep(0.42, 0.62, big[i]))
				for q in hrec.get("flat", []):
					fo *= smoothstep(300.0 * K * 0.5, 560.0 * K * 0.5, p.distance_to((q as Vector2) * fs))
			elif x >= core_gw:
				# The steppe: open grass, a few stands, more up in its snowy north. No cover for a hunter.
				fo *= (0.55 if y < north_rows else 0.16) * (1.0 - smoothstep(1.1, 1.5, height[i]))
			elif y >= north_rows + core_gh:
				# Millbrook: woods in the west round the cabin, hedgerow clumps elsewhere, none on the fields.
				var fx := float(x) / core_gw
				fo *= 0.3 + 0.9 * smoothstep(0.36, 0.14, fx)
				for fr in srec.get("fields", []):
					if (Rect2((fr as Rect2).position * fs, (fr as Rect2).size * fs)).grow(260.0).has_point(p):
						fo = 0.0
				for q in srec.get("flat", []):
					fo *= smoothstep(300.0 * K * 0.5, 560.0 * K * 0.5, p.distance_to((q as Vector2) * fs))
			elif y < north_rows:
				# The North: thin pine stands in the snow, none on the bare peaks.
				fo *= 0.6 * (1.0 - smoothstep(1.1, 1.5, height[i]))
			forest[i] = fo
	# 7. Snow: everything past the wall of peaks, and the wall's tops.
	if north_rows > 0:
		for y in north_rows + 2:
			for x in gw:
				var i := y * gw + x
				var fy := float(y - north_rows) / core_hf
				snow[i] = maxf(snow[i], maxf(smoothstep(-0.025, -0.06, fy), smoothstep(0.85, 1.15, height[i])))
	# The steppe's high ground keeps snow too (its peaks, the tops of its wall).
	for y in gh:
		for x in range(core_gw, gw):
			var i := y * gw + x
			snow[i] = maxf(snow[i], smoothstep(0.95, 1.2, height[i]))
## Noise as a flat array (FastNoiseLite's image is made in C++, quick on phones).
var _noise_rows: int = 0   # the North's extra rows: the noise moves down by them (old cells keep their noise)

## The North's height for a cell above the old land (f.y < 0): a wall of peaks along the old edge with one pass,
## a snowy upland behind it, and high peaks along the far edge. Heights go past 1 here (taller than the valley).
func _north_height(hv: float, f: Vector2, i: int, big: PackedFloat32Array, mid: PackedFloat32Array, bigs: PackedFloat32Array, nrec: Dictionary, p: Vector2) -> float:
	var nf := -f.y                                   # 0 at the old edge .. ~0.55 at the top
	var pk: Dictionary = nrec.get("peak", {})
	if not pk.is_empty():
		if peak.x < 0.0:
			peak = (pk.c as Vector2) * base
			peak_r = (pk.r as Vector2).x * base.x
		var d: float = p.distance_to(peak) / peak_r
		if d < 1.3:
			# Steep near the top, easing out into a wide foot; a little crag noise, less of it high up.
			# The top tenth is a low rounded dome, so the last walk to the summit is a slope, not a wall.
			var cone: float = pow(clampf(1.0 - maxf(d, 0.1), 0.0, 1.0), 1.35) * float(pk.get("h", 8.5))
			cone += 0.35 * maxf(0.0, 1.0 - d * d / 0.01)
			cone += (mid[i] - 0.5) * 0.5 * clampf(1.0 - d, 0.0, 0.5)
			var foot: float = smoothstep(1.3, 0.85, d)
			var under: float = _north_base(hv, f, i, big, mid, bigs, nrec, p)
			return maxf(under, lerpf(under, 0.75 + cone, foot))
	return _north_base(hv, f, i, big, mid, bigs, nrec, p)

## The spiral trail up the great mountain: from just outside its foot (at turn0 x a full turn from east, clockwise
## on the map) round and up for 3.25 turns to near the top, then straight to the summit. Points every half cell.
func _peak_spiral(turn0: float) -> Array:
	var out: Array = []
	var turns := 3.25
	var a0 := turn0 * TAU
	var n := 2400
	for k in n + 1:
		var t := float(k) / float(n)
		var r: float = lerpf(1.08, 0.1, t) * peak_r
		var a: float = a0 - t * turns * TAU
		var q: Vector2 = peak + Vector2.from_angle(a) * r
		if out.is_empty() or (out.back() as Vector2).distance_to(q) > CELL * 0.45:
			out.append(q)
	var last: Vector2 = out.back()
	for k in range(1, 6):
		out.append(last.lerp(peak, float(k) / 5.0))
	return out

## The sheer flanks: the mountain from a little above its foot up, wherever its trail is not.
func _mark_sheer() -> void:
	if peak.x < 0.0:
		return
	for y in gh:
		for x in gw:
			var q := Vector2(x, y) * CELL
			var d: float = q.distance_to(peak) / peak_r
			if d < 0.9:
				var i := y * gw + x
				sheer[i] = clampf((0.9 - d) / 0.08, 0.0, 1.0) * (1.0 - smoothstep(0.15, 0.45, trail[i]))

func sheer_at(p: Vector2) -> float:
	return sample(sheer, p) if sheer.size() == gw * gh else 0.0

func _north_base(hv: float, f: Vector2, i: int, big: PackedFloat32Array, mid: PackedFloat32Array, bigs: PackedFloat32Array, nrec: Dictionary, p: Vector2) -> float:
	var nf := -f.y
	var upland: float = 0.6 + (big[i] - 0.5) * 0.55 + mid[i] * 0.12 + smoothstep(0.3, 0.55, nf) * 1.05 + maxf(0.0, bigs[i] - 0.58) * 1.6
	for q in nrec.get("flat", []):
		var c: Vector2 = (q as Vector2) * base
		upland = lerpf(upland, 0.72, exp(-p.distance_squared_to(c) / (420.0 * K * 420.0 * K)))
	var h := lerpf(hv, upland, smoothstep(0.0, 0.05, nf))
	var wall := exp(-pow((nf - 0.042) / 0.02, 2.0))
	var gap := exp(-pow((f.x - float(nrec.get("pass_x", 0.5))) / 0.03, 2.0))
	h = lerpf(h, 1.3 + big[i] * 0.35, wall * (1.0 - gap))
	h = lerpf(h, 0.6, wall * gap)
	return h

## The Greymane Steppe (f.x > 1): a wall of hills along the old east edge with one gap (pass_y, in the old land's
## height fractions), open rolling grass behind it, snowy peaks where it runs up beside the Snowpeaks.
func _east_height(hv: float, f: Vector2, i: int, big: PackedFloat32Array, mid: PackedFloat32Array, bigs: PackedFloat32Array, erec: Dictionary, p: Vector2) -> float:
	var ef := f.x - 1.0
	var steppe: float = 0.42 + (big[i] - 0.5) * 0.32 + mid[i] * 0.08
	if f.y < 0.0:
		steppe += smoothstep(0.0, -0.35, f.y) * 1.0 + maxf(0.0, bigs[i] - 0.55) * 1.3
	for q in erec.get("flat", []):
		var c: Vector2 = (q as Vector2) * base
		steppe = lerpf(steppe, 0.44, exp(-p.distance_squared_to(c) / (420.0 * K * 420.0 * K)))
	var h := lerpf(hv, steppe, smoothstep(0.0, 0.05, ef))
	var wall := exp(-pow((ef - 0.03) / 0.017, 2.0))
	var gap := exp(-pow((f.y - float(erec.get("pass_y", 0.5))) / 0.035, 2.0))
	h = lerpf(h, 1.25 + big[i] * 0.3, wall * (1.0 - gap))
	h = lerpf(h, 0.46, wall * gap)
	return h

## Millbrook (f.y > 1): low hills along the old south edge with a gap for the road (pass_x), then flat farmland
## with level ground for the buildings; a little higher and wooded in the west.
func _south_height(hv: float, f: Vector2, i: int, big: PackedFloat32Array, mid: PackedFloat32Array, srec: Dictionary, p: Vector2) -> float:
	var sf := f.y - 1.0
	var farm: float = 0.3 + (big[i] - 0.5) * 0.14 + mid[i] * 0.04 + smoothstep(0.38, 0.05, f.x) * 0.22 * big[i]
	for q in srec.get("flat", []):
		var c: Vector2 = (q as Vector2) * base
		farm = lerpf(farm, 0.3, exp(-p.distance_squared_to(c) / (380.0 * K * 380.0 * K)))
	for fr in srec.get("fields", []):
		if (Rect2((fr as Rect2).position * base, (fr as Rect2).size * base)).grow(200.0).has_point(p):
			farm = 0.3
	var h := lerpf(hv, farm, smoothstep(0.0, 0.05, sf))
	var wall := exp(-pow((sf - 0.035) / 0.016, 2.0))
	var gap := exp(-pow((f.x - float(srec.get("pass_x", 0.5))) / 0.03, 2.0))
	h = lerpf(h, 0.95 + big[i] * 0.25, wall * (1.0 - gap))
	h = lerpf(h, 0.36, wall * gap)
	return h

## The Saltwind Shore (2026-12-28): where a cell lies against the shore line, in parts of the band's depth: above 0
## out to sea, below 0 inland. The line wanders with the big noise, a headland (head_x) pushes it out, a bay (bay_x)
## pulls it in, and each island is a patch of "inland" out in the water. x fractions are of the whole width.
func _coast(x: int, y: int, i: int, p: Vector2, big: PackedFloat32Array, mid: PackedFloat32Array, bigs: PackedFloat32Array, hrec: Dictionary) -> float:
	var tt := float(y - shore_y0 + 1) / float(maxi(1, shore_rows))
	var u := float(x) / float(maxi(1, gw - 1))
	var line: float = 0.7 + (big[i] - 0.5) * 0.22 + (bigs[i] - 0.5) * 0.05
	var hx: float = float(hrec.get("head_x", -1.0))
	if hx >= 0.0:
		line += 0.2 * exp(-pow((u - hx) / 0.045, 2.0))
	var bx: float = float(hrec.get("bay_x", -1.0))
	if bx >= 0.0:
		line -= 0.14 * exp(-pow((u - bx) / 0.08, 2.0))
	var s: float = tt - line
	for isl in hrec.get("isles", []):
		var c: Vector2 = (isl.c as Vector2) * base
		var r: float = (isl.r as Vector2).x * base.x
		var d: float = p.distance_to(c) / r + (mid[i] - 0.5) * 0.35
		if d < 1.0:
			s = minf(s, (d - 1.0) * 0.14)
	return s

## The shore's height: Millbrook's (or the steppe's) own ground at the seam, a line of dunes behind it with one gap
## (pass_x), salt marsh barely above the tide, a belt of dunes, the beach, then the sea bed (set flat later).
func _shore_height(edge: float, s: float, x: int, y: int, i: int, p: Vector2, big: PackedFloat32Array, mid: PackedFloat32Array, bigs: PackedFloat32Array, hrec: Dictionary) -> float:
	var tt := float(y - shore_y0 + 1) / float(maxi(1, shore_rows))
	var u := float(x) / float(maxi(1, gw - 1))
	var lvl := STEP   # the tide line (one ledge up, like every lake)
	var marsh: float = lvl + 0.03 + (big[i] - 0.5) * 0.04 + (mid[i] - 0.5) * 0.03
	var ridge: float = 1.0 - absf(bigs[i] * 2.0 - 1.0)
	var belt: float = smoothstep(-0.06, -0.13, s) * smoothstep(-0.36, -0.22, s)
	var h: float = marsh + belt * (0.05 + 0.17 * ridge * ridge)
	# The beach: a slow rise from the tide line.
	h = lerpf(lvl + 0.0025 + clampf(-s, 0.0, 0.08) * 0.45, h, smoothstep(-0.03, -0.09, s))
	for isl in hrec.get("isles", []):
		var c: Vector2 = (isl.c as Vector2) * base
		var r: float = (isl.r as Vector2).x * base.x
		var d: float = p.distance_to(c) / r
		if d < 1.0:
			h += float(isl.get("top", 0.0)) * pow(1.0 - d, 1.6)
	for q in hrec.get("hill", []):
		h += 0.2 * exp(-p.distance_squared_to((q as Vector2) * base) / (300.0 * K * 300.0 * K))
	for q in hrec.get("flat", []):
		var fc: Vector2 = (q as Vector2) * base
		h = lerpf(h, maxf(lvl + 0.04, h - 0.02), exp(-p.distance_squared_to(fc) / (260.0 * K * 260.0 * K)) * 0.6)
	if s > 0.0:
		h = lvl - 0.02
	h = lerpf(edge, h, smoothstep(0.0, 0.05, tt))
	var wall := exp(-pow((tt - 0.045) / 0.02, 2.0))
	var gap := exp(-pow((u - float(hrec.get("pass_x", 0.5))) / 0.024, 2.0))
	h = lerpf(h, 0.5 + big[i] * 0.22, wall * (1.0 - gap))
	h = lerpf(h, 0.3, wall * gap)
	return h

## The Far Isles (2026-12-29): one cell of the open sea under the shore. Sets its place against the water's edge
## (shore_s[j0], in the SHORE's unit so every rule of the beach holds: the nearest island's edge is 0, inland below,
## out to sea above) and notes its island's kind and how far in it lies; returns its height. An island's edge is its
## oval, bent by the noise; from the edge the ground rises as a beach and then by its kind.
func _far_cell(j0: int, jf: int, i: int, p: Vector2, big: PackedFloat32Array, mid: PackedFloat32Array, bigs: PackedFloat32Array, frec: Dictionary) -> float:
	var s: float = shore_s[j0]
	var best: Dictionary = {}
	var best_d := 0.0
	# (the islands' numbers lie in one flat array, 7 each: asking twelve dictionaries per cell took 2 s)
	for m in _row_isles:
		var qx: float = (p.x - _isle_n[m]) / _isle_n[m + 2]
		if absf(qx) < 2.2:
			var qy: float = (p.y - _isle_n[m + 1]) / _isle_n[m + 3]
			var ki0: int = int(_isle_n[m + 5])
			var d: float = sqrt(qx * qx + qy * qy) + (mid[i] - 0.5) * (0.3 if ki0 < 3 else 0.2) + (big[i] - 0.5) * (0.22 if ki0 < 2 else 0.0)
			var si: float = (d - 1.0) * _isle_n[m + 4]
			if si < s:
				s = si
				best = isles[m / 7]
				best_d = d
	shore_s[j0] = s
	var lvl := STEP
	if s > 0.0 or best.is_empty():
		return lvl - 0.02
	var ki: int = int(best.ki)
	var inl: float = clampf(1.0 - best_d, 0.0, 1.0)
	_far_kind[jf] = ki + 1
	_far_in[jf] = inl
	var top: float = float(best.top)
	var ridge: float = 1.0 - absf(bigs[i] * 2.0 - 1.0)
	var beach: float = lvl + 0.0025 + clampf(-s, 0.0, 0.08) * 0.45
	var body := 0.0
	match ki:
		0:   # wood: a long whaleback with knolls
			body = top * pow(smoothstep(0.06, 0.7, inl), 1.15) * (0.5 + 0.5 * ridge) + (mid[i] - 0.5) * 0.06 * smoothstep(0.1, 0.3, inl)
		1:   # heath: low and rolling
			body = top * pow(smoothstep(0.05, 0.75, inl), 1.1) * (0.6 + 0.4 * ridge)
		2:   # cliff: a table with steep sides
			body = top * smoothstep(0.03, 0.22, inl) * (0.82 + 0.18 * ridge)
		3:   # rock: a low shelf, rough
			body = top * smoothstep(0.0, 0.5, inl) * (0.4 + 1.2 * ridge * mid[i])
		4:   # sand: a cay
			body = top * inl
		5:   # stack: a tooth of rock, sheer from a narrow ledge up
			body = top * smoothstep(0.04, 0.42, inl) * (0.85 + 0.3 * mid[i])
			sheer[i] = smoothstep(0.1, 0.22, inl)
	var h: float = beach + body
	for fl in frec.get("flat", []):
		var fc: Vector2 = (fl.c as Vector2) * base
		h = lerpf(h, lvl + float(fl.lift), exp(-p.distance_squared_to(fc) / (300.0 * K * 300.0 * K)) * 0.9)
	return h

func rock_at(p: Vector2) -> float:
	return sample(rock, p) if rock.size() == gw * gh else 0.0

## The island of the Far Isles that p stands on ({} = none: the sea, or any other land).
func isle_at(p: Vector2) -> Dictionary:
	if far_rows <= 0 or p.y < float(far_y0) * CELL or coast_at(p) > 0.0:
		return {}
	var best: Dictionary = {}
	var bd := 1e18
	for isl in isles:
		var d: float = ((p - (isl.c as Vector2)) / (isl.r as Vector2)).length()
		if d < bd:
			bd = d
			best = isl
	return best if bd < 1.6 else {}

func heath_at(p: Vector2) -> float:
	return sample(heath, p) if heath.size() == gw * gh else 0.0

func sand_at(p: Vector2) -> float:
	return sample(sand, p) if sand.size() == gw * gh else 0.0

func salt_at(p: Vector2) -> float:
	return sample(salt, p) if salt.size() == gw * gh else 0.0

## Above 0 = out at sea off the shore, below = inland of its line; -1 for every spot north of the shore.
func coast_at(p: Vector2) -> float:
	if shore_rows <= 0 or p.y < float(shore_y0) * CELL:
		return -1.0
	var x := clampi(int(round(p.x / CELL)), 0, gw - 1)
	var y := clampi(int(round(p.y / CELL)), shore_y0, gh - 1)
	return shore_s[(y - shore_y0) * gw + x]

## coast_at, but smooth from cell to cell (the 3D ground fades its bumps out with it towards the tide's strip).
func coast_soft(p: Vector2) -> float:
	if shore_rows <= 0 or p.y < float(shore_y0) * CELL:
		return -1.0
	var fx := clampf(p.x / CELL, 0.0, gw - 1.001)
	# var fy := clampf(p.y / CELL - float(shore_y0), 0.0, float(shore_rows) - 1.001)
	var fy := clampf(p.y / CELL - float(shore_y0), 0.0, float(gh - shore_y0) - 1.001)
	var x0 := int(fx)
	var y0 := int(fy)
	var i := y0 * gw + x0
	var a := lerpf(shore_s[i], shore_s[i + 1], fx - x0)
	var b := lerpf(shore_s[i + gw], shore_s[i + gw + 1], fx - x0)
	return lerpf(a, b, fy - y0)

## Sea water (salt: a wolf cannot drink it), as against a lake, a river, a marsh pool.
func is_sea(p: Vector2) -> bool:
	# return shore_rows > 0 and coast_at(p) > -0.012 and water_at(p) > 0.06
	# 2026-12-29: a high tide's water further up the beach than that is the sea too.
	if shore_rows <= 0:
		return false
	var c := coast_at(p)
	if c > -0.012:
		return water_at(p) > 0.06
	return tide_on and c > -TIDE_REACH and sea_depth(p) > 0.06

## Where the sea can come at some tide (the bed, the strip the tide covers and uncovers, a little of the beach).
func tidal(p: Vector2) -> bool:
	return shore_rows > 0 and p.y >= _tide_py and coast_at(p) > -TIDE_REACH

## The sea's level now, in height units.
func sea_level() -> float:
	return sea0 + tide * TIDE_H

## How deep the sea stands over p now (0 dry .. 1 deep), by the bed's height under the sea's level.
func sea_depth(p: Vector2) -> float:
	if not tidal(p):
		return 0.0
	var d := sea0 + tide * TIDE_H - sample(height, p)
	return clampf(0.1 + d / SEA_SLOPE, 0.1, 1.0) if d > 0.0 else 0.0

## The way out to sea from p (towards deeper water, off an island too).
func seaward(p: Vector2) -> Vector2:
	var e := CELL * 2.0
	var g := Vector2(coast_at(p + Vector2(e, 0.0)) - coast_at(p - Vector2(e, 0.0)), coast_at(p + Vector2(0.0, e)) - coast_at(p - Vector2(0.0, e)))
	return g.normalized() if g.length() > 0.00001 else Vector2.DOWN

func _fresh_at(p: Vector2) -> float:
	var fx := clampf(p.x / CELL, 0.0, gw - 1.001)
	# var fy := clampf(p.y / CELL - float(shore_y0), 0.0, float(shore_rows) - 1.001)
	var fy := clampf(p.y / CELL - float(shore_y0), 0.0, float(gh - shore_y0) - 1.001)
	var x0 := int(fx)
	var y0 := int(fy)
	var i := y0 * gw + x0
	var a := lerpf(_fresh[i], _fresh[i + 1], fx - x0)
	var b := lerpf(_fresh[i + gw], _fresh[i + gw + 1], fx - x0)
	return lerpf(a, b, fy - y0)

## The nearest water a wolf can drink: wet_spot, but never the sea.
func fresh_spot(p: Vector2, deep: float = 0.12) -> Vector2:
	if shore_rows <= 0:
		return wet_spot(p, deep)
	var best := p
	var bd := 1e18
	for y in gh:
		for x in gw:
			if water[y * gw + x] >= deep:
				# if y >= shore_y0 and shore_s[(y - shore_y0) * gw + x] > -0.012:
				# 2026-12-29: nor a pool so near the beach that a high tide runs into it.
				if y >= shore_y0 and shore_s[(y - shore_y0) * gw + x] > -TIDE_REACH:
					continue
				var q := Vector2(x, y) * CELL
				var d := q.distance_squared_to(p)
				if d < bd:
					bd = d
					best = q
	return best

## r sand, g salt marsh (the ground's second picture; null on maps without a shore).
func coast_image() -> Image:
	if sand.size() != gw * gh:
		return null
	# var img := Image.create(gw, gh, false, Image.FORMAT_RG8)
	# b = how wet the sand is: 1 in the sea and at its edge, 0 from about 12 m up the beach (the dark band the
	# last wave leaves).
	# var img := Image.create(gw, gh, false, Image.FORMAT_RGB8)
	# 2026-12-29 (the Far Isles): a = bare rock (skerries and sea stacks).
	var has_rock: bool = rock.size() == gw * gh
	var img := Image.create(gw, gh, false, Image.FORMAT_RGBA8)
	for y in range(shore_y0 - 2, gh):
		for x in gw:
			var i := y * gw + x
			# img.set_pixel(x, y, Color(sand[i], salt[i], 0.0))
			var wet := 0.0
			if y >= shore_y0:
				wet = smoothstep(-0.03, -0.004, shore_s[(y - shore_y0) * gw + x])
			# img.set_pixel(x, y, Color(sand[i], salt[i], wet))
			# img.set_pixel(x, y, Color(sand[i], salt[i], wet, rock[i] if has_rock else 0.0))
			# (the Far Isles have no salt marsh: from their first row on, g = heath)
			img.set_pixel(x, y, Color(sand[i], heath[i] if (has_rock and y >= far_y0) else salt[i], wet, rock[i] if has_rock else 0.0))
	return img

func _noise(sd: int, freq: float, octaves: int) -> PackedFloat32Array:
	var nz := FastNoiseLite.new()
	nz.seed = sd
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = freq
	nz.fractal_octaves = octaves
	# The old land's rows come from one picture exactly as before the North was added (same size, so the
	# same normalising); the North's rows are read point by point above it, on the same scale.
	var cw := core_gw if core_gw > 0 else gw
	var core_h := core_gh if core_gh > 0 else gh - _noise_rows
	var img := nz.get_image(cw, core_h, false, false, true)
	var raw := img.get_data()
	var out := PackedFloat32Array()
	out.resize(gw * gh)
	var bpp := raw.size() / (cw * core_h)
	for y in core_h:
		var base := (y + _noise_rows) * gw
		for x in cw:
			out[base + x] = raw[(y * cw + x) * bpp] / 255.0
	if halt:
		return out
	if cw < gw or core_h + _noise_rows < gh or _noise_rows > 0:
		var lo := INF
		var hi := -INF
		for y in range(0, core_h, 2):
			for x in range(0, cw, 2):
				var v := nz.get_noise_2d(float(x), float(y))
				lo = minf(lo, v)
				hi = maxf(hi, v)
		var span := maxf(hi - lo, 0.0001)
		for y in gh:
			var inside_y: bool = y >= _noise_rows and y < _noise_rows + core_h
			for x in gw:
				if inside_y and x < cw:
					continue
				out[y * gw + x] = clampf((nz.get_noise_2d(float(x), float(y - _noise_rows)) - lo) / span, 0.0, 1.0)
	return out

## Densifies a polyline (every ~half a cell) and bends it so it meanders.
func _wiggle(pts: Array, sd: int, amp: float) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = sd
	var ph := r.randf() * TAU
	var out: Array = []
	var total := 0.0
	for k in pts.size() - 1:
		var a: Vector2 = pts[k]
		var b: Vector2 = pts[k + 1]
		var steps := maxi(1, int(a.distance_to(b) / (CELL * 0.5)))
		var side := (b - a).normalized().orthogonal()
		for s in steps:
			var t := float(s) / steps
			total += a.distance_to(b) / steps
			var bend := sin(total / (900.0 * K) + ph) * amp + sin(total / (330.0 * K) + ph * 2.0) * amp * 0.35
			# No bend at the ends, so rivers meet the lake and the trail its stops.
			var fade := minf(1.0, minf(float(k) + t, float(pts.size() - 1) - float(k) - t))
			out.append(a.lerp(b, t) + side * bend * fade)
	out.append(pts[pts.size() - 1])
	return out

## Stamps a soft disc of radius r (cells) along the line into arr (max).
func _stamp_line(line: Array, r: float, arr: PackedFloat32Array) -> void:
	var ri := int(ceil(r)) + 1
	for p in line:
		var cx := int((p as Vector2).x / CELL)
		var cy := int((p as Vector2).y / CELL)
		for y in range(maxi(0, cy - ri), mini(gh, cy + ri + 1)):
			for x in range(maxi(0, cx - ri), mini(gw, cx + ri + 1)):
				var d := (Vector2(x, y) * CELL).distance_to(p) / CELL
				var v := clampf(1.0 - (d - r * 0.5) / (r * 0.5), 0.0, 1.0)
				var i := y * gw + x
				arr[i] = maxf(arr[i], v)

## Carves a river: its surface only ever goes down (a big drop is a waterfall),
## the bed sits under it, and the banks slope down to it.
func _carve_river(line: Array, w: float, base_level: float) -> void:
	var surf := PackedFloat32Array()
	var lvl := 1.0
	var lake_lvl := base_level - 0.02
	for p in line:
		lvl = minf(lvl, sample(height, p))
		lvl = maxf(lvl, lake_lvl)
		surf.append(lvl)
	# A fall: the surface drops most of a ledge within ~3 cells (one per ledge crossing).
	var last := -99
	for k in range(6, line.size()):
		if surf[k - 6] - surf[k] > base_level * 0.5 and k - last > 12:
			falls.append(line[k - 3])
			last = k
	var bank := 4.0
	var ri := int(ceil(w + bank)) + 1
	for k in line.size():
		var p: Vector2 = line[k]
		var s: float = surf[k]
		var cx := int(p.x / CELL)
		var cy := int(p.y / CELL)
		for y in range(maxi(0, cy - ri), mini(gh, cy + ri + 1)):
			for x in range(maxi(0, cx - ri), mini(gw, cx + ri + 1)):
				var i := y * gw + x
				var d := (Vector2(x, y) * CELL).distance_to(p) / CELL
				if d < w:
					height[i] = minf(height[i], s - 0.025)
					water[i] = maxf(water[i], 0.25 + 0.75 * (1.0 - d / w))
				elif d < w + bank:
					height[i] = minf(height[i], lerpf(s, height[i], smoothstep(0.0, 1.0, (d - w) / bank)))

# ---------- queries ----------

func sample(arr: PackedFloat32Array, p: Vector2) -> float:
	var fx := clampf(p.x / CELL, 0.0, gw - 1.001)
	var fy := clampf(p.y / CELL, 0.0, gh - 1.001)
	var x0 := int(fx)
	var y0 := int(fy)
	var tx := fx - x0
	var ty := fy - y0
	var i := y0 * gw + x0
	var a := lerpf(arr[i], arr[i + 1], tx)
	var b := lerpf(arr[i + gw], arr[i + gw + 1], tx)
	return lerpf(a, b, ty)

func height_at(p: Vector2) -> float:
	return sample(height, p)

func water_at(p: Vector2) -> float:
	# return sample(water, p)
	# 2026-12-29: on the shore the sea's part follows the tide (see `tide`).
	if not tide_on or p.y < _tide_py or coast_at(p) <= -TIDE_REACH:
		return sample(water, p)
	return maxf(sea_depth(p), _fresh_at(p))

## The water as the land was made (the mean tide): what the 3D world builds its ground and plants against, so a
## square built at high tide is the same as one built at low tide.
func water0_at(p: Vector2) -> float:
	return sample(water, p)

func forest_at(p: Vector2) -> float:
	return sample(forest, p)

func trail_at(p: Vector2) -> float:
	return sample(trail, p)

func snow_at(p: Vector2) -> float:
	return sample(snow, p) if snow.size() == gw * gh else (1.0 if snowy else 0.0)

## Height gained per cell moving from a to b (negative = going down).
func climb(a: Vector2, b: Vector2) -> float:
	var d := a.distance_to(b)
	if d < 0.01:
		return 0.0
	return (height_at(b) - height_at(a)) / d * CELL

## Steepest slope round p (per cell): cliffs, for the tree placer.
func slope_at(p: Vector2) -> float:
	var e := CELL * 0.5
	var gx := height_at(p + Vector2(e, 0)) - height_at(p - Vector2(e, 0))
	var gy := height_at(p + Vector2(0, e)) - height_at(p - Vector2(0, e))
	return Vector2(gx, gy).length()

## Nearest dry, gentle ground to p (herds, posts and rivals are placed with it, so none
## start in a river or on a cliff face).
## The nearest point with water at least `deep` (0..1) to p, or p itself when the map has none.
func wet_spot(p: Vector2, deep: float = 0.12) -> Vector2:
	# Already in water (the big land's fish pools are placed in it): no search over the whole land (2026-12-16).
	var c0 := Vector2i(int(p.x / CELL), int(p.y / CELL))
	if c0.x >= 0 and c0.y >= 0 and c0.x < gw and c0.y < gh and water[c0.y * gw + c0.x] >= deep:
		return Vector2(c0) * CELL
	var best := p
	var bd := 1e18
	for y in gh:
		for x in gw:
			if water[y * gw + x] >= deep:
				var q := Vector2(x, y) * CELL
				var d := q.distance_squared_to(p)
				if d < bd:
					bd = d
					best = q
	return best

func dry_spot(p: Vector2, max_ring: int = 24) -> Vector2:
	if _spot_ok(p):
		return p
	for ring in range(1, max_ring + 1):
		for k in 8 * ring:
			var a := TAU * float(k) / float(8 * ring)
			var q := p + Vector2.from_angle(a) * float(ring) * CELL * 0.5
			q = Vector2(clampf(q.x, 60.0, world.x - 60.0), clampf(q.y, 60.0, world.y - 60.0))
			if _spot_ok(q):
				return q
	return p

func _spot_ok(p: Vector2) -> bool:
	return water_at(p) < 0.03 and slope_at(p) < 0.06

# ---------- paths (scent trails, orders) ----------

func _grid() -> AStarGrid2D:
	if _path_grid != null:
		return _path_grid
	var g := AStarGrid2D.new()
	g.region = Rect2i(0, 0, gw, gh)
	g.cell_size = Vector2.ONE
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.default_compute_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	g.update()
	for y in gh:
		for x in gw:
			var wp := Vector2(x + 0.5, y + 0.5) * CELL
			var i := y * gw + x
			var wet: float = water[i]
			var solid: bool = (slope_at(wp) > CLIFF_SLOPE * 1.25 and trail[i] < 0.3) or (wet > 0.6 and not frozen) or sheer[i] > 0.5
			if solid:
				g.set_point_solid(Vector2i(x, y), true)
			else:
				var w := 1.0
				if wet > 0.06 and not frozen:
					w += 2.0
				w += forest[i] * 0.8
				g.set_point_weight_scale(Vector2i(x, y), w)
	_path_grid = g
	return g

func _free_cell(c: Vector2i) -> Vector2i:
	var g := _grid()
	c = Vector2i(clampi(c.x, 0, gw - 1), clampi(c.y, 0, gh - 1))
	if not g.is_point_solid(c):
		return c
	for ring in range(1, 6):
		for dy in range(-ring, ring + 1):
			for dx in range(-ring, ring + 1):
				var q := Vector2i(clampi(c.x + dx, 0, gw - 1), clampi(c.y + dy, 0, gh - 1))
				if not g.is_point_solid(q):
					return q
	return c

## A walkable route between two world points (cliffs and deep water avoided, shallows and
## forest cost more), as world positions ~64 px apart. A straight line if there is no route.
func path(a: Vector2, b: Vector2) -> PackedVector2Array:
	var g := _grid()
	var ca := _free_cell(Vector2i(int(a.x / CELL), int(a.y / CELL)))
	var cb := _free_cell(Vector2i(int(b.x / CELL), int(b.y / CELL)))
	var ids: Array[Vector2i] = g.get_id_path(ca, cb)
	var out := PackedVector2Array()
	if ids.is_empty():
		out.append(a)
		out.append(b)
		return out
	out.append(a)
	for k in range(1, ids.size() - 1):
		out.append((Vector2(ids[k]) + Vector2(0.5, 0.5)) * CELL)
	out.append(b)
	return out

# ---------- textures ----------

## Height as half floats (no banding in the hill shading).
func height_image() -> Image:
	var img := Image.create(gw, gh, false, Image.FORMAT_RH)
	for y in gh:
		for x in gw:
			img.set_pixel(x, y, Color(height[y * gw + x], 0, 0))
	return img

## r water, g trail, b forest, a snow lying in patches (the North; a snowy map type has its own palette, so 0).
func info_image() -> Image:
	var img := Image.create(gw, gh, false, Image.FORMAT_RGBA8)
	for y in gh:
		for x in gw:
			var i := y * gw + x
			img.set_pixel(x, y, Color(water[i], trail[i], forest[i], 0.0 if snowy else snow[i]))
	return img

## Minimap colour of a spot.
func map_color(p: Vector2) -> Color:
	var w := water_at(p)
	if w > 0.15:
		if frozen:
			return Color(0.62, 0.8, 0.9).lerp(Color(0.5, 0.7, 0.84), w)
		return Color(0.16, 0.36, 0.5).lerp(Color(0.08, 0.2, 0.34), w)
	var h := height_at(p)
	#var c := Color(0.36, 0.5, 0.2).lerp(Color(0.5, 0.52, 0.46), smoothstep(0.75, 1.0, h))
	var c := (Color(0.5, 0.47, 0.2) if autumn else Color(0.36, 0.5, 0.2)).lerp(Color(0.5, 0.52, 0.46), smoothstep(0.75, 1.0, h))
	# The shore: pale sand, grey-green salt marsh.
	var sd0: float = sand_at(p)
	if sd0 > 0.0 or salt_at(p) > 0.0:
		c = c.lerp(Color(0.46, 0.47, 0.3), salt_at(p) * 0.7).lerp(Color(0.8, 0.74, 0.54), sd0)
	var sn: float = 1.0 if snowy else snow_at(p)
	if sn > 0.0:
		c = c.lerp(Color(0.82, 0.88, 0.94).lerp(Color(0.62, 0.68, 0.76), smoothstep(0.5, 1.0, minf(h, 1.0))), sn)
	#c = c.lerp(Color(0.12, 0.28, 0.14).lerp(Color(0.2, 0.32, 0.34), sn), forest_at(p) * 0.8)
	# Autumn: the woods are russet and gold with dark pines among them, not summer green.
	var wood := Color(0.12, 0.28, 0.14)
	if autumn:
		wood = Color(0.5, 0.29, 0.1).lerp(Color(0.16, 0.27, 0.14), 0.45 + 0.3 * sin(p.x * 0.0007) * sin(p.y * 0.00061))
	c = c.lerp(wood.lerp(Color(0.2, 0.32, 0.34), sn), forest_at(p) * 0.8)
	c = c.lerp(Color(0.5, 0.38, 0.22), trail_at(p) * 0.8)
	if slope_at(p) > CLIFF_SLOPE * 1.2:
		c = Color(0.42, 0.42, 0.4)
	var rk0: float = rock_at(p)   # the Far Isles' skerries and stacks: grey rock
	if rk0 > 0.0:
		c = c.lerp(Color(0.47, 0.46, 0.44), rk0)
	var ht0: float = heath_at(p)  # their heather moor and sea turf
	if ht0 > 0.0:
		c = c.lerp(Color(0.4, 0.31, 0.33) if ht0 > 0.75 else Color(0.33, 0.43, 0.22), minf(ht0 * 1.4, 0.75) * (1.0 - forest_at(p)))
	return c * (0.7 + 0.5 * minf(h, 1.15))
