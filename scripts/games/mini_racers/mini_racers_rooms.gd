extends RefCounted

## Mini Racers: the giant room round a course. The furniture, walls, rugs, hills and the pool come from house.bin, where
## tools/mini_racers_zones.py set each thing down by hand at its true size (1 unit = 2 cm), and tools/mini_racers_house.py
## made sure that none of it stands in the road. Here: the floor (a lawn with hills, a roof, a pool where there is one), the
## things, rugs, water, the soft shade on the floor, and outdoors the flower beds over what is left free.
## mini_racers_walls.gd builds walls, doors, windows, beams and stairs.
##
## A mirrored course gets the very same room turned round by its node ("house", z * -1). Everything in here is therefore
## written in the room's own coordinates; only the shade map, `near` and `lanes` are in the world's.

const Parts = preload("res://scripts/games/mini_racers/mini_racers_parts.gd")
const Looks = preload("res://scripts/games/mini_racers/mini_racers_looks.gd")
const Cars = preload("res://scripts/games/mini_racers/mini_racers_cars.gd")
const Tracks = preload("res://scripts/games/mini_racers/mini_racers_tracks.gd")
const Walls = preload("res://scripts/games/mini_racers/mini_racers_walls.gd")

const FLOOR_Y := -0.02
const CELL := 4.0
const OFF := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
## Shapes that come from parts.bin and how they take light (0 fur, 1 toy, 2 shell).
const SOFT := {"doll": 1, "teddy": 0, "duck": 1, "gnome": 1, "shoe": 1, "tomato": 2}
## What grows by itself where there is room (owner 2026-12-31: "make the garden more full of plants"): [plant, scale, how
## often], low = right beside the road, mid = behind it, high = along the fence and in clumps.
const BEDS := {
	"low": [["thyme", 0.8, 5], ["clover", 0.9, 3], ["moss", 0.9, 2], ["grass_a", 0.7, 4], ["hosta_a", 0.4, 1]],
	"mid": [["daisies", 0.9, 5], ["lavender", 0.9, 4], ["hosta_a", 0.9, 3], ["hosta_b", 0.95, 2], ["fern_b", 1.0, 3], ["poppies", 0.9, 4], ["coneflowers", 0.9, 3], ["salvia", 0.9, 3], ["tulip_a", 0.7, 2], ["tulip_b", 0.7, 2], ["tulip_c", 0.7, 2], ["marigolds", 1.0, 2], ["mushrooms", 0.42, 1]],
	"high": [["fern_a", 1.2, 5], ["rosebush_a", 1.15, 4], ["rosebush_b", 1.15, 3], ["hydrangea_a", 1.2, 4], ["hydrangea_b", 1.2, 3], ["foxglove", 1.15, 5], ["rhubarb", 1.1, 3], ["tallgrass_a", 1.2, 4], ["shrub", 1.1, 4], ["sunflower", 1.0, 1]]}

var w
var t: Dictionary
var r: Dictionary                      # the room, as house.bin has it
var room := ""
var root: Node3D                       # the room's own node (mirrored with the course)
var walls = null                       # Walls
var flip := 1.0
var rng := RandomNumberGenerator.new()
var lo := Vector2.ZERO                 # the room's corners
var hi := Vector2.ZERO
var cols := 0
var rows := 0
var near := PackedFloat32Array()       # units from each spot to the road's outer line
var taken: Array = []                  # circles [Vector2, r]
var lanes: Array = []                  # strips kept free for the animals [middle, right, half length, half width]
var shade := PackedByteArray()
var shade_n := Vector2i.ZERO
var counts := {"things": 0, "plants": 0}

func build(world) -> void:
	w = world
	t = w.track
	flip = float(t.flip)
	r = Tracks.room_of(t)
	room = str(t.room)
	root = Node3D.new()
	root.name = "House"
	root.scale = Vector3(1, 1, flip)
	w.root.add_child(root)
	rng.seed = 7001 + int(t.index) * 31
	lo = Vector2(r.lo[0], r.lo[1])
	hi = Vector2(r.hi[0], r.hi[1])
	_map()
	_keep_free()
	shade_n = Vector2i(((hi - lo) / 2.0).ceil())
	shade.resize(shade_n.x * shade_n.y)
	shade.fill(255)
	walls = Walls.new()
	walls.build(self)
	for q in r.things:
		_thing(q)
	for q in r.get("rugs", []):
		_rug(q)
	for q in r.get("tubwater", []):
		_water(Vector2(q[0], q[1]), Vector2(q[2], q[3]), float(q[4]), true)
	if r.has("pool"):
		_pool(r.pool)
	if r.has("garden"):
		_beds()
		_lawn()
	_shade_road()
	_floor()

# ---------- the map of free ground ----------

func _map() -> void:
	cols = int(ceil((hi.x - lo.x) / CELL)) + 1
	rows = int(ceil((hi.y - lo.y) / CELL)) + 1
	near.resize(cols * rows)
	near.fill(60.0)
	if not r.has("garden"):
		return
	var reach := 42.0
	for i in range(0, int(t.n), 2):
		var p := Vector2(t.pos[i].x, t.pos[i].z)
		var edge: float = float(t.lims[i]) + 1.2
		var c0 := maxi(0, int((p.x - reach - lo.x) / CELL))
		var c1 := mini(cols - 1, int((p.x + reach - lo.x) / CELL))
		var r0 := maxi(0, int((p.y - reach - lo.y) / CELL))
		var r1 := mini(rows - 1, int((p.y + reach - lo.y) / CELL))
		for q in range(r0, r1 + 1):
			var dy := lo.y + q * CELL - p.y
			for c in range(c0, c1 + 1):
				var dx := lo.x + c * CELL - p.x
				var d := sqrt(dx * dx + dy * dy) - edge
				var k := q * cols + c
				if d < near[k]:
					near[k] = d

## Units from a spot of the world to the edge of the road.
func free_at(p: Vector2) -> float:
	var c := int(round((p.x - lo.x) / CELL))
	var q := int(round((p.y - lo.y) / CELL))
	if c < 0 or q < 0 or c >= cols or q >= rows:
		return -9.0
	return near[q * cols + c]

func _keep_free() -> void:
	for b in w.engine.beasts:
		var kind := str(b.kind)
		if kind == "cat":
			taken.append([(b.pos as Vector2) + (b.right as Vector2) * float(b.side) * float(b.sit), 16.0])
			continue
		var wide: float = {"dog": 15.0, "vacuum": 10.0, "train": 5.5, "roller": 9.0, "ants": 5.0, "roach": 11.0, "drip": 9.0, "spider": 11.0, "mantis": 12.0}.get(kind, 7.0)
		var long: float = {"dog": 72.0, "vacuum": 70.0, "train": 72.0, "roller": 24.0, "ants": 32.0, "roach": 15.0, "drip": 14.0, "spider": 20.0, "mantis": 30.0}.get(kind, 20.0)
		lanes.append([b.pos, b.right, long, wide, kind])

func in_lane(p: Vector2, rad: float) -> bool:
	for l in lanes:
		var d: Vector2 = p - (l[0] as Vector2)
		if absf(d.dot(l[1])) < float(l[2]) + rad and absf((l[1] as Vector2).cross(d)) < float(l[3]) + rad:
			return true
	return false

func is_taken(p: Vector2, rad: float) -> bool:
	for c in taken:
		var m: float = float(c[1]) + rad
		if (c[0] as Vector2).distance_squared_to(p) < m * m:
			return true
	return false

## Which way the road runs at sample i, as a turn about the y axis.
func yaw_at(i: int) -> float:
	var d: Vector2 = t.dir[i]
	return atan2(-d.x, -d.y)

# ---------- things ----------

func shape(name: String) -> ArrayMesh:
	if SOFT.has(name):
		return Parts.mesh(name, {}, [Parts.FUR, Parts.TOY, Parts.SHELL][SOFT[name]])
	return Parts.mesh(name)

func reach_of(name: String, k: float) -> float:
	var m := shape(name)
	if m.get_surface_count() == 0:
		return 5.0 * k
	var a := m.get_aabb()
	return Vector2(maxf(absf(a.position.x), absf(a.end.x)), maxf(absf(a.position.z), absf(a.end.z))).length() * 0.8 * k

## One thing of the room: [name, x, z, turn in degrees, foot, size].
func _thing(q: Array) -> void:
	var name := str(q[0])
	var k: float = float(q[5]) if q.size() > 5 else 1.0
	if k < 0.05:
		return
	var y: float = float(q[4]) if q.size() > 4 else 0.0
	var node: Node3D
	var size := 4.0
	if name.begins_with("@"):
		node = Cars.toy(w, name.substr(1), Cars.PAINTS[rng.randi_range(0, Cars.PAINTS.size() - 1)][0])
	else:
		var mi := MeshInstance3D.new()
		mi.mesh = shape(name)
		mi.material_override = w.thing_mat if name not in PLANTS else w.plant_mat
		if mi.mesh.get_surface_count() > 0:
			size = mi.mesh.get_aabb().size.length() * k
		if size < 9.0:
			mi.visibility_range_end = 190.0 if w.quality == 2 else 130.0
			if size < 4.0:
				mi.cast_shadow = OFF
		node = mi
	node.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(q[3]))).scaled(Vector3.ONE * k), Vector3(float(q[1]), y + FLOOR_Y, float(q[2])))
	root.add_child(node)
	counts.things += 1
	if name == "tv":
		var b := node.transform.basis
		var at := node.transform.origin - b.z * 14.0 + Vector3(0, 40, 0)
		w.tv_at = Vector3(at.x, at.y, at.z * flip)
	if y > Tracks.floor_at(t, float(q[1]), float(q[2]) * flip) + 1.5:
		return                 # it stands on something
	var a: AABB = shape(name).get_aabb() if not name.begins_with("@") else AABB(Vector3(-1, 0, -2), Vector3(2, 1, 4))
	if a.size.length() > 1.0 and name != "web":
		# the dark it leaves: a row of soft spots over its foot
		var turn := node.transform.basis
		var nx := maxi(1, int(ceil(a.size.x / maxf(a.size.z, 8.0))))
		var nz := maxi(1, int(ceil(a.size.z / maxf(a.size.x, 8.0))))
		var rad := minf(a.size.x / nx, a.size.z / nz) * k * 0.5
		for ix in nx:
			for iz in nz:
				var p := turn * Vector3(a.position.x + a.size.x * (ix + 0.5) / nx, 0, a.position.z + a.size.z * (iz + 0.5) / nz) + node.transform.origin
				var at := Vector2(p.x, p.z * flip)
				blot(at, rad * 1.7 + 1.5, 0.42)
				taken.append([at, rad])

## Darkens the floor in a soft round spot (in the world's coordinates).
func blot(p: Vector2, rad: float, strength: float) -> void:
	var f := Vector2(shade_n) / (hi - lo)
	var u := (p - lo) * f
	var ru := Vector2(rad, rad) * f
	for y in range(maxi(0, int(u.y - ru.y)), mini(shade_n.y - 1, int(u.y + ru.y) + 1) + 1):
		for x in range(maxi(0, int(u.x - ru.x)), mini(shade_n.x - 1, int(u.x + ru.x) + 1) + 1):
			var d := Vector2((x + 0.5 - u.x) / ru.x, (y + 0.5 - u.y) / ru.y).length()
			if d < 1.0:
				var k := y * shade_n.x + x
				shade[k] = int(shade[k] * (1.0 - strength * minf(1.0, (1.0 - d) * 2.0)))

func _shade_road() -> void:
	for i in range(0, int(t.n), 4):
		var p: Vector3 = t.pos[i]
		var h: float = p.y - Tracks.floor_at(t, p.x, p.z)
		if int(t.surf[i]) == 0 and t.rail[i] == 0:
			blot(Vector2(p.x, p.z), 10.5 + minf(h, 30.0) * 0.10, clampf(0.34 - h * 0.007, 0.06, 0.32))
	if r.has("garden") or r.has("roof"):
		return
	for y in shade_n.y:                # darker towards the walls
		var ey := mini(y, shade_n.y - 1 - y)
		for x in (range(shade_n.x) if ey < 11 else range(0, 11) + range(shade_n.x - 11, shade_n.x)):
			var e: int = mini(mini(x, shade_n.x - 1 - x), ey)
			var k: int = y * shade_n.x + x
			shade[k] = int(shade[k] * (0.62 + 0.38 * e / 11.0))

# ---------- the floor ----------

func _floor() -> void:
	var tex := ImageTexture.create_from_image(Image.create_from_data(shade_n.x, shade_n.y, false, Image.FORMAT_L8, shade))
	var area := Vector4(lo.x, lo.y, hi.x - lo.x, hi.y - lo.y)
	for m in [w.road_mat] + w.road.mats.values():
		m.set_shader_parameter("dark", tex)
		m.set_shader_parameter("area", area)
	var bumpy: bool = r.has("hills")
	var hole := Rect2()
	if r.has("pool"):
		hole = Rect2(float(r.pool[0]) - float(r.pool[2]) / 2.0, float(r.pool[1]) - float(r.pool[3]) / 2.0, float(r.pool[2]), float(r.pool[3]))
	elif r.has("hatch"):
		hole = Rect2(float(r.hatch[0]) - float(r.hatch[2]) / 2.0, float(r.hatch[1]) - float(r.hatch[3]) / 2.0, float(r.hatch[2]), float(r.hatch[3]))
	sheet(str(Looks.FLOOR_OF.get(str(r.floor), r.floor)), lo, hi, 5.0 if bumpy else 0.0, hole, tex, area)
	for q in r.get("terrace", []):
		var half := Vector2(float(q[2]), float(q[3])) / 2.0
		sheet("paving", Vector2(q[0], q[1]) - half, Vector2(q[0], q[1]) + half, 0.0, hole, tex, area, 0.05)
	if r.has("garden"):              # the lawn goes on outside
		plane("lawn", lo - Vector2(600, 600), hi + Vector2(600, 600), -0.6)
	elif r.has("roof"):
		plane("lawn", lo - Vector2(900, 900), hi + Vector2(900, 900), -190.0)

## A floor of what `style` (Looks.FLOORS) is made of, from corner a to corner b, `cell` = how fine where it is not flat, with a hole in it.
func sheet(style: String, a: Vector2, b: Vector2, cell: float, hole: Rect2, tex: Texture2D, area: Vector4, lift: float = 0.0) -> void:
	var xs := _lines(a.x, b.x, cell, hole.position.x, hole.end.x, hole.size.x > 0.0)
	var zs := _lines(a.y, b.y, cell, hole.position.y, hole.end.y, hole.size.y > 0.0)
	if r.has("roof"):
		zs = PackedFloat32Array([a.y, 0.0, b.y])
	var ys := PackedFloat32Array()
	ys.resize(xs.size() * zs.size())
	for j in zs.size():
		for i in xs.size():
			ys[j * xs.size() + i] = Tracks.floor_at(t, xs[i], zs[j] * flip) + FLOOR_Y + lift
	if cell > 0.0:                   # the ground gives way to the road: it never stands up through it
		for i in int(t.n):
			var p: Vector3 = t.pos[i]
			var z := p.z * flip
			var deep := 0.16 if int(t.surf[i]) > 0 else 1.1
			for zi in range(maxi(0, int((z - 21.0 - a.y) / cell) - 1), mini(zs.size(), int((z + 21.0 - a.y) / cell) + 3)):
				for xi in range(maxi(0, int((p.x - 21.0 - a.x) / cell) - 1), mini(xs.size(), int((p.x + 21.0 - a.x) / cell) + 3)):
					var d := Vector2(xs[xi] - p.x, zs[zi] - z).length()
					if d < 20.0:
						var k := zi * xs.size() + xi
						ys[k] = minf(ys[k], p.y - deep + maxf(0.0, d - 12.5) * 0.5)
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var ix := PackedInt32Array()
	var nx := xs.size()
	for j in zs.size():
		for i in nx:
			v.append(Vector3(xs[i], ys[j * nx + i], zs[j]))
			var i0 := maxi(i - 1, 0)
			var i1 := mini(i + 1, nx - 1)
			var j0 := maxi(j - 1, 0)
			var j1 := mini(j + 1, zs.size() - 1)
			nn.append(Vector3((ys[j * nx + i0] - ys[j * nx + i1]) / (xs[i1] - xs[i0]), 1.0, (ys[j0 * nx + i] - ys[j1 * nx + i]) / (zs[j1] - zs[j0])).normalized())
	for j in zs.size() - 1:
		for i in nx - 1:
			if hole.has_area() and hole.has_point(Vector2((xs[i] + xs[i + 1]) / 2.0, (zs[j] + zs[j + 1]) / 2.0)):
				continue
			var k := j * nx + i
			ix.append_array([k, k + 1, k + nx + 1, k, k + nx + 1, k + nx])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_INDEX] = ix
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _floor_mat(style, tex, area)
	mi.cast_shadow = OFF
	mi.name = "Floor_" + style
	root.add_child(mi)

func _lines(a: float, b: float, cell: float, h0: float, h1: float, cut: bool) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var n := maxi(1, int(ceil((b - a) / cell))) if cell > 0.0 else 1
	for i in n + 1:
		out.append(lerpf(a, b, float(i) / n))
	if cut:
		for h in [h0, h1]:
			if h > a and h < b:
				if cell > 0.0:       # the nearest line moves there
					var best := 1
					for i in range(1, out.size() - 1):
						if absf(out[i] - h) < absf(out[best] - h):
							best = i
					out[best] = h
				else:
					out.append(h)
		out.sort()
	return out

func _floor_mat(style: String, tex: Texture2D = null, area: Vector4 = Vector4(-9000, -9000, 1, 1)) -> ShaderMaterial:
	var s: Dictionary = Looks.FLOORS[style]
	return Looks.material(Looks.FLOOR, {"kind": s.kind, "f1": s.f1, "f2": s.f2, "tint": w.wash, "area": area, "dark": tex if tex != null else w.white_tex})

## A plain flat piece of floor.
func plane(style: String, a: Vector2, b: Vector2, y: float, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = b - a
	mi.mesh = pm
	mi.material_override = _floor_mat(style)
	mi.position = Vector3((a.x + b.x) / 2.0, y, (a.y + b.y) / 2.0)
	mi.cast_shadow = OFF
	(parent if parent != null else root).add_child(mi)
	return mi

func _rug(q: Array) -> void:
	var s: Array = Looks.RUGS[int(q[4])]
	var mi := MeshInstance3D.new()
	var bm := PlaneMesh.new()
	bm.size = Vector2(q[2], q[3])
	mi.mesh = bm
	mi.material_override = Looks.material(Looks.RUG, {"kind": s[0], "c1": s[1], "c2": s[2], "c3": s[3], "size": bm.size, "tint": w.wash})
	mi.position = Vector3(q[0], 0.06, q[1])
	mi.cast_shadow = OFF
	root.add_child(mi)

# ---------- water ----------

func _water(c: Vector2, size: Vector2, y: float, foam: bool) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	mi.mesh = pm
	mi.material_override = Looks.material(Looks.WATER, {"deep": Color("2f9ec8") if not w.skull() else Color("1a6a2a"), "pale": Color("a8e6f4") if not w.skull() else Color("58e04a"), "tint": w.wash})
	mi.position = Vector3(c.x, y, c.y)
	mi.cast_shadow = OFF
	root.add_child(mi)
	if foam:                 # islands of bath foam
		var st: SurfaceTool = w.new_st()
		for k in 90:
			var a := rng.randf() * TAU
			var u := sqrt(rng.randf())
			var isle: Vector2 = [Vector2(-0.30, -0.18), Vector2(0.26, 0.20), Vector2(0.10, -0.26)][k % 3] * size
			var p := isle + Vector2(cos(a) * size.x * 0.16, sin(a) * size.y * 0.20) * u
			w.ball(st, w.at(p.x, 0.2 + (1.0 - u) * 1.6, p.y), rng.randf_range(0.7, 2.3), Color(1, 1, 1, Parts.SATIN), 9, 6)
		var node: MeshInstance3D = w.mesh_of(st, w.car_mat, root)
		node.position = mi.position

func _pool(q: Array) -> void:
	var c := Vector2(q[0], q[1])
	var half := Vector2(q[2], q[3]) / 2.0
	_water(c, half * 2.0, -4.0, false)
	var st: SurfaceTool = w.new_st()
	var tile := Color("4fb8d8")
	for s in 4:
		var long := half.x if s < 2 else half.y
		var out := half.y if s < 2 else half.x
		var b := Basis(Vector3.UP, [0.0, PI, PI / 2.0, -PI / 2.0][s])
		var o := Vector3(c.x, 0, c.y)
		for k in int(long / 6.0):           # little tiles down to the water, and the coping round it
			var x0 := -long + k * 12.0
			w.quad(st, o + b * Vector3(x0, 0, out), o + b * Vector3(x0 + 12.0, 0, out), o + b * Vector3(x0 + 12.0, -5.0, out), o + b * Vector3(x0, -5.0, out), tile.lightened(0.12 * (k % 2)), b * Vector3(0, 0, -1))
			w.rbox(st, Transform3D(b, o + b * Vector3(x0 + 6.0, 0.35, out + 3.0)), Vector3(11.7, 0.9, 7.0), Color("e8dcc4").darkened(0.05 * (k % 3)), 0.3)
	var mi: MeshInstance3D = w.mesh_of(st, w.lit_mat, root)
	mi.cast_shadow = OFF

# ---------- outdoors: what grows ----------

const PLANTS := ["boxwood", "fern_a", "fern_b", "foxglove", "hosta_a", "hosta_b", "hydrangea_a", "hydrangea_b", "marigolds", "rhubarb", "rosebush_a", "rosebush_b", "shrub", "strawberries",
	"sunflower", "tallgrass_a", "tallgrass_b", "thyme", "tomatoplant_a", "tomatoplant_b", "clover", "daisies", "dandelion", "orangetree", "tree"]

## Flower beds along the fence and in islands, low herbs beside the road, lawn between them. Many of a kind are one picture
## for the graphics chip (a MultiMesh per plant and patch of ground), and a patch out of sight costs nothing.
func _beds() -> void:
	var full: bool = room == "garden"
	var bags := {}
	for kind in ["low", "mid", "high"]:
		var bag: Array = []
		for q in BEDS[kind]:
			for k in int(q[2]):
				bag.append([str(q[0]), float(q[1]), reach_of(str(q[0]), float(q[1]))])
		bags[kind] = bag
	var isles := FastNoiseLite.new()
	isles.seed = 5 + int(t.index)
	isles.frequency = 0.016
	var gap: float = [9.0, 6.6, 5.2][w.quality]
	var keep: Array = [] if not r.has("pool") else [Rect2(float(r.pool[0]) - float(r.pool[2]) / 2.0, float(r.pool[1]) - float(r.pool[3]) / 2.0, float(r.pool[2]), float(r.pool[3])).grow(10.0)]
	for q in r.get("terrace", []):
		keep.append(Rect2(float(q[0]) - float(q[2]) / 2.0, float(q[1]) - float(q[3]) / 2.0, float(q[2]), float(q[3])).grow(4.0))
	for q in r.get("blocks", []):
		keep.append(Rect2(float(q[0]) - float(q[3]) / 2.0, float(q[2]) - float(q[5]) / 2.0, float(q[3]), float(q[5])).grow(4.0))
	var spots := {}                            # what grows already, by cells of 8
	var patches := {}
	var z := lo.y + 4.0
	while z < hi.y - 4.0:
		var x := lo.x + 4.0
		while x < hi.x - 4.0:
			var p := Vector2(x, z) + Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5)) * gap        # (in the world)
			x += gap
			var f := free_at(p)
			if f < 1.6:
				continue
			var rim := minf(minf(p.x - lo.x, hi.x - p.x), minf(p.y - lo.y, hi.y - p.y))
			var isle := isles.get_noise_2d(p.x, p.y)
			var kind := ""
			if rim < 30.0:
				kind = "high" if f > 15.0 and rim < 20.0 else ("mid" if f > 6.0 else "low")
			elif isle > (0.20 if full else 0.34):
				kind = "high" if f > 26.0 and isle > 0.36 else ("mid" if f > 7.0 else "low")
			elif f < 5.0 and rng.randf() < 0.4:
				kind = "low"
			if kind == "" or in_lane(p, 0.0):
				continue
			var own := Vector2(p.x, p.y * flip)
			if keep.any(func(k): return k.has_point(own)):
				continue
			var q: Array = bags[kind][rng.randi_range(0, bags[kind].size() - 1)]
			var k: float = float(q[1]) * rng.randf_range(0.78, 1.15)
			var rad: float = float(q[2]) * k / float(q[1])
			if f < rad * 0.8 + 1.0 or is_taken(p, rad * 0.45):
				continue
			var cell := Vector2i(int(p.x / 8.0), int(p.y / 8.0))
			var clash := false
			for cx in [-1, 0, 1]:
				for cz in [-1, 0, 1]:
					for o in spots.get(cell + Vector2i(cx, cz), []):
						if (o[0] as Vector2).distance_to(p) < (float(o[1]) + rad) * 0.56:
							clash = true
			if clash:
				continue
			if not spots.has(cell):
				spots[cell] = []
			spots[cell].append([p, rad])
			var key := [str(q[0]), int((p.x - lo.x) / 90.0), int((p.y - lo.y) / 90.0)]
			if not patches.has(key):
				patches[key] = []
			patches[key].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * k), Vector3(own.x, Tracks.floor_at(t, p.x, p.y) - 0.1, own.y)))
			if rad > 3.0:
				blot(p, rad * 1.1, 0.30)
			counts.plants += 1
		z += gap
	for key in patches:
		var node: MultiMeshInstance3D = w.many(Parts.mesh(key[0]), patches[key], w.plant_mat, root)
		var high: float = Parts.mesh(key[0]).get_aabb().size.y
		node.visibility_range_end = (130.0 if high < 5.0 else (200.0 if high < 16.0 else 380.0)) * (1.0 if w.quality == 2 else 0.68)

## Tufts of grass over the lawn, thick beside the road, in patches that are skipped when out of sight.
func _lawn() -> void:
	var many: int = [300, 900, 2000][w.quality]
	var patches := {}
	for turn in many * 2:
		if many <= 0:
			break
		var p := Vector2(rng.randf_range(lo.x + 3, hi.x - 3), rng.randf_range(lo.y + 3, hi.y - 3))
		var f := free_at(p)
		if f < 2.4 or (f > 26.0 and rng.randf() < 0.6) or in_lane(p, 0.0) or is_taken(p, 1.0):
			continue
		var own := Vector2(p.x, p.y * flip)
		if r.has("terrace") and r.terrace.any(func(q): return absf(own.x - float(q[0])) < float(q[2]) / 2.0 + 2.0 and absf(own.y - float(q[1])) < float(q[3]) / 2.0 + 2.0):
			continue
		many -= 1
		var key := Vector3i(int((p.x - lo.x) / 80.0), int((p.y - lo.y) / 80.0), turn % 2)
		if not patches.has(key):
			patches[key] = []
		patches[key].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.5, 1.0) * (0.7 if f < 6.0 else 1.0)), Vector3(own.x, Tracks.floor_at(t, p.x, p.y) - 0.1, own.y)))
	for key in patches:
		var node: MultiMeshInstance3D = w.many(Parts.mesh("grass_a" if key.z == 0 else "grass_b"), patches[key], w.plant_mat, root)
		node.visibility_range_end = 150.0 if w.quality == 2 else 100.0
