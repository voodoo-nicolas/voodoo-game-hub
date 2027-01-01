extends RefCounted

## Mini Racers: the giant house round a course. For the course just loaded (`w` = mini_racers_world.gd) it builds the floor,
## the walls (mini_racers_walls.gd), a few pieces the road runs UNDER (chairs, tables, an arch of toy bricks), the furniture
## along the walls, and then the towers: household things set close beside the road all the way round, big ones where there
## is room, small stuff on the floor. Nothing here is placed by hand: a map of how far every spot is from the road (`near`)
## decides what fits, with a seed per course, so a course always looks the same.

const Parts = preload("res://scripts/games/mini_racers/mini_racers_parts.gd")
const Looks = preload("res://scripts/games/mini_racers/mini_racers_looks.gd")
const Cars = preload("res://scripts/games/mini_racers/mini_racers_cars.gd")
const Tracks = preload("res://scripts/games/mini_racers/mini_racers_tracks.gd")
const Walls = preload("res://scripts/games/mini_racers/mini_racers_walls.gd")

const FLOOR_Y := -0.14
const MARGIN := 58.0
const CELL := 3.0

## Per room: "wall" = furniture along the walls (front = -z), "under" = things the road runs beneath [prop, scale, road along
## x or z], "big" = landmarks [prop, scale, how many], "near" = the towers beside the road [prop, scale], "low" = what may
## stand on the inside of a bend, "bits" = litter on the floor, "@id" = a toy car of that kind.
const STUFF := {
	"kitchen": {
		"wall": ["fridge", "cupboard", "cupboard", "stove", "cupboard", "broom", "cupboard", "cupboard"],
		"under": [["chair", 1.75, "z"], ["chair", 1.75, "x"], ["chair", 1.75, "z"]],
		"big": [["petbowl", 1.7, 1], ["chair", 1.35, 2], ["kettle", 1.8, 1], ["toaster", 1.6, 1], ["@stripe", 5.0, 1], ["towels", 1.3, 1]],
		"near": [["cereal", 1.8], ["milk", 1.9], ["oats", 1.8], ["can_a", 2.3], ["can_b", 2.3], ["can_c", 2.3], ["bottle_a", 2.0], ["bottle_b", 2.0], ["jam_a", 2.1], ["jam_b", 2.1], ["jam_c", 2.1], ["pepper", 2.2], ["salt", 2.3], ["mug_a", 2.0], ["mug_c", 2.0], ["eggcup", 2.0]],
		"low": [["orange", 1.4], ["apple", 1.4], ["cookie", 1.5], ["banana", 1.4], ["toast", 1.5], ["plate", 1.3], ["bowl", 1.3], ["wspoon", 1.4], ["rolling", 1.3], ["sugar", 1.6]],
		"bits": [["crumbs", 1.0], ["crumbs", 1.6], ["cork", 1.2], ["coin", 1.0], ["button", 0.9], ["fork", 1.3], ["spoon", 1.3]]},
	"table": {
		"wall": [], "under": [], "big": [["kettle", 2.2, 1], ["toaster", 2.0, 1], ["vase", 1.6, 1], ["bowl", 2.6, 2], ["plate", 2.4, 3], ["towels", 1.0, 1]],
		"near": [["cereal", 1.8], ["milk", 1.9], ["oats", 1.8], ["jam_a", 2.2], ["jam_b", 2.2], ["jam_c", 2.2], ["mug_a", 2.2], ["mug_b", 2.2], ["mug_c", 2.2], ["pepper", 2.2], ["salt", 2.3], ["eggcup", 2.2], ["bottle_a", 1.8]],
		"low": [["orange", 1.5], ["apple", 1.5], ["cookie", 1.6], ["banana", 1.5], ["toast", 1.7], ["plate", 1.3], ["bowl", 1.3], ["sugar", 1.8], ["fork", 2.0], ["spoon", 2.0]],
		"bits": [["crumbs", 1.0], ["crumbs", 1.5], ["sugar", 1.0], ["crumbs", 0.8]]},
	"living": {
		"wall": ["sofa", "lamp", "bookcase", "tv", "plant", "armchair", "bookcase", "lamp", "armchair", "plant"],
		"under": [["coffeetable", 1.5, "x"], ["coffeetable", 1.5, "x"]],
		"big": [["doll", 1.3, 1], ["@bubble", 5.0, 1], ["vase", 1.3, 1], ["clock", 1.8, 1], ["teddy", 1.3, 1], ["popcorn", 2.0, 1]],
		"near": [["books_a", 1.8], ["books_b", 1.8], ["books_c", 1.8], ["book_up", 1.9], ["popcorn", 1.6], ["sodacup", 1.9], ["mug_a", 2.0], ["mug_b", 2.0], ["tablelamp", 1.3], ["vase", 0.9], ["clock", 1.4], ["candle", 1.4], ["spool", 3.0]],
		"low": [["remote", 1.7], ["gamepad", 1.6], ["cookie", 1.5], ["dice", 1.8], ["marble_a", 1.3], ["marble_b", 1.4], ["orange", 1.3]],
		"bits": [["button", 1.0], ["coin", 1.0], ["crumbs", 1.0], ["dice", 1.0], ["domino", 1.2], ["bunny_dust", 0.8]]},
	"play": {
		"wall": ["dollhouse", "toychest", "bookcase", "dollhouse", "toychest", "armchair", "bookcase"],
		"under": [["archway", 1.65, "z"], ["archway", 1.65, "z"], ["archway", 1.65, "z"]],
		"big": [["teddy", 1.8, 1], ["doll", 1.6, 2], ["@stripe", 5.5, 1], ["@buggy", 5.0, 1], ["@cruiser", 5.0, 1], ["robot", 1.6, 1], ["rocket", 1.7, 1], ["ballbig", 1.6, 1], ["jackbox", 1.6, 1]],
		"near": [["tower", 1.4], ["block_a", 1.5], ["block_b", 1.4], ["block_c", 1.5], ["block_d", 1.4], ["rings", 1.5], ["drum", 1.2], ["rocket", 1.2], ["robot", 1.1], ["top", 1.4], ["jackbox", 1.1], ["block_a", 2.2], ["block_c", 2.0]],
		"low": [["dice", 2.0], ["marble_a", 1.4], ["marble_b", 1.5], ["xylophone", 0.9], ["brick_a", 2.0], ["brick_b", 2.2], ["top", 0.9], ["block_b", 0.7]],
		"bits": [["brick_a", 1.2], ["brick_b", 1.2], ["brick_c", 1.2], ["brick_d", 1.2], ["marble_a", 0.7], ["crayon_a", 1.2], ["crayon_c", 1.2], ["button", 1.0], ["domino", 1.2]]},
	"bath": {
		"wall": ["bathtub", "basin", "basket", "toilet", "cupboard", "basket", "bathtub", "plunger"],
		"under": [["stool", 1.0, "z"], ["stool", 1.0, "z"]],
		"big": [["duck", 1.8, 2], ["bucket", 1.6, 1], ["scale", 1.4, 1], ["towels", 1.6, 1], ["@bubble", 4.6, 1], ["basket", 1.1, 1]],
		"near": [["shampoo_a", 2.0], ["shampoo_b", 2.0], ["shampoo_c", 2.0], ["pump", 2.0], ["rolls", 1.5], ["roll", 2.0], ["brushcup", 2.0], ["towels", 1.0], ["duck", 1.0], ["bucket", 0.9]],
		"low": [["soap", 1.5], ["sponge", 1.6], ["roll", 0.9], ["towelroll_a", 1.0], ["towelroll_b", 1.0], ["towelroll_c", 1.0], ["paste", 1.4], ["duck", 0.5]],
		"bits": [["comb", 1.2], ["brush", 1.4], ["swab", 1.4], ["button", 1.0], ["swab", 1.2]]},
	"attic": {
		"wall": ["trunk", "cartons", "bookcase", "carton", "oldchair", "trunk", "cartons", "frame", "carton"],
		"under": [["oldchair", 1.95, "z"], ["oldchair", 1.95, "z"]],
		"big": [["gramophone", 1.6, 1], ["birdcage", 1.6, 1], ["globe", 1.7, 1], ["guitar", 1.3, 1], ["doll", 1.4, 1], ["@cruiser", 5.0, 1], ["trunk", 1.0, 1], ["shoe", 1.3, 1], ["teddy", 1.2, 1]],
		"near": [["carton", 0.7], ["cartons", 0.6], ["books_a", 1.6], ["books_b", 1.6], ["books_c", 1.6], ["candle", 1.4], ["hatbox", 1.1], ["birdcage", 1.0], ["globe", 1.1], ["vase", 0.9], ["spool", 3.2], ["frame", 0.8], ["bottle_a", 1.9]],
		"low": [["spool", 1.8], ["shoe", 0.6], ["button", 2.2], ["dice", 1.8], ["marble_b", 1.6], ["books_b", 0.8]],
		"bits": [["bunny_dust", 1.0], ["bunny_dust", 0.7], ["coin", 1.0], ["button", 1.0], ["bolt", 1.0], ["cork", 1.2]]},
	"greenhouse": {
		"wall": ["crate", "tomatoplant_b", "tomatoplant_a", "pots", "tomatoplant_b", "can", "tomatoplant_a", "tomatoplant_b", "crate", "tomatoplant_a"],
		"under": [],
		"big": [["can", 1.5, 2], ["crate", 1.2, 2], ["potlying", 1.6, 1], ["gnome", 1.4, 1], ["trowel", 2.2, 1], ["pot", 1.6, 2], ["sunflower", 1.0, 1]],
		"near": [["tomatoplant_a", 1.0], ["tomatoplant_b", 1.0], ["tomatoplant_a", 1.1], ["tomatoplant_b", 0.9], ["pot", 1.2], ["pots", 1.3], ["trowel", 1.7], ["tulip_a", 1.2], ["tomatoplant_a", 0.9]],
		"low": [["tomato", 1.0], ["tomato", 0.8], ["strawberries", 1.2], ["pebbles", 1.5], ["potlying", 0.7], ["mushrooms", 0.8], ["clover", 1.1]],
		"bits": [["pebbles", 0.9], ["grass_a", 0.7], ["clover", 0.8], ["pebbles", 0.6], ["twig", 0.9], ["tomato", 0.45]]},
	"garden": {
		"wall": ["fence"], "under": [["gardentable", 1.0, "z"]],
		"big": [["gnome", 1.7, 2], ["can", 1.6, 1], ["hose", 1.5, 1], ["football", 1.7, 1], ["sunflower", 1.1, 3], ["stone_a", 2.2, 3], ["@scout", 5.0, 1], ["shoe", 1.4, 1], ["bucket", 1.3, 1], ["pot", 1.7, 1]],
		"near": [["tulip_a", 1.4], ["tulip_b", 1.4], ["tulip_c", 1.4], ["dandelion", 1.3], ["sunflower", 0.8], ["mushrooms", 1.6], ["stone_b", 1.5], ["pot", 1.2], ["grass_b", 1.7], ["dandelion", 1.1], ["grass_b", 2.0]],
		"low": [["clover", 1.3], ["mushrooms", 0.8], ["stone_a", 0.7], ["strawberries", 1.1], ["acorn", 1.0], ["pebbles", 1.5], ["grass_a", 0.8]],
		"bits": [["acorn", 0.8], ["pebbles", 0.8], ["clover", 0.9], ["twig", 1.0]]},
	"anthill": {
		"wall": ["fence"], "under": [],
		"big": [["anthill", 1.25, 4], ["gnome", 1.6, 1], ["stone_a", 2.4, 4], ["stone_b", 2.6, 3], ["trowel", 2.4, 1], ["@buggy", 5.0, 1], ["football", 1.7, 1], ["doll", 1.3, 1]],
		"near": [["dandelion", 1.3], ["mushrooms", 1.6], ["mushrooms", 1.9], ["stone_a", 1.5], ["stone_b", 1.6], ["grass_b", 1.9], ["tulip_b", 1.3], ["grass_b", 1.6], ["anthill", 0.42]],
		"low": [["clover", 1.3], ["mushrooms", 0.8], ["stone_b", 0.7], ["acorn", 1.1], ["pebbles", 1.6], ["grass_a", 0.8]],
		"bits": [["acorn", 0.8], ["pebbles", 1.0], ["pebbles", 0.6], ["twig", 1.1], ["grass_a", 0.8]]},
}
## What grows (owner 2026-12-31: "make the garden more full of plants"): [plant, scale, how often], low = right beside the road and
## on the inside of bends, mid = behind it, high = farther off and along the walls. "close" = how near to each other they stand.
const BEDS := {
	"garden": {"close": 1.0,
		"low": [["thyme", 1.0, 5], ["clover", 1.2, 3], ["marigolds", 0.8, 3], ["moss", 1.0, 2], ["fern_b", 0.62, 2], ["grass_a", 0.8, 3], ["hosta_a", 0.5, 2], ["strawberries", 0.8, 1]],
		"mid": [["daisies", 1.0, 5], ["lavender", 1.0, 5], ["hosta_a", 1.0, 3], ["hosta_b", 1.05, 3], ["fern_b", 1.1, 4], ["poppies", 0.95, 4], ["coneflowers", 0.95, 4], ["salvia", 0.95, 3], ["tulip_a", 0.75, 2], ["tulip_b", 0.75, 2], ["tulip_c", 0.75, 2], ["marigolds", 1.2, 2], ["mushrooms", 0.8, 1]],
		"high": [["fern_a", 1.3, 5], ["rosebush_a", 1.15, 4], ["rosebush_b", 1.15, 3], ["hydrangea_a", 1.2, 4], ["hydrangea_b", 1.2, 3], ["foxglove", 1.15, 5], ["rhubarb", 1.2, 4], ["tallgrass_a", 1.2, 5], ["shrub", 1.1, 4], ["dandelion", 1.1, 2], ["sunflower", 0.62, 1]]},
	"greenhouse": {"close": 1.25,
		"low": [["thyme", 0.9, 3], ["moss", 1.0, 3], ["clover", 1.0, 2], ["fern_b", 0.6, 3], ["strawberries", 0.9, 4], ["hosta_a", 0.5, 2]],
		"mid": [["fern_b", 1.1, 4], ["hosta_b", 1.0, 3], ["hosta_a", 1.0, 3], ["marigolds", 1.2, 4], ["strawberries", 1.4, 3], ["salvia", 0.9, 2]],
		"high": [["fern_a", 1.35, 5], ["rhubarb", 1.2, 5], ["shrub", 1.0, 2], ["foxglove", 1.0, 2]]},
	"anthill": {"close": 1.45,
		"low": [["thyme", 0.9, 3], ["moss", 1.0, 4], ["grass_a", 0.8, 3], ["clover", 1.0, 2]],
		"mid": [["tallgrass_b", 0.8, 5], ["poppies", 0.95, 4], ["fern_b", 1.0, 3], ["daisies", 0.9, 2], ["mushrooms", 1.0, 3]],
		"high": [["tallgrass_a", 1.15, 5], ["tallgrass_b", 1.2, 4], ["fern_a", 1.2, 3], ["shrub", 1.0, 3], ["foxglove", 1.0, 2], ["dandelion", 1.1, 3]]},
}
## Shapes that come from parts.bin and how they take light (0 fur, 1 toy, 2 shell).
const SOFT := {"doll": 1, "teddy": 0, "duck": 1, "gnome": 1, "shoe": 1, "tomato": 2}
## The feet of what the road runs under: [x, z, radius] from its middle.
const FEET := {"chair": [9.0, 9.4, 1.4], "oldchair": [8.0, 8.4, 1.4], "coffeetable": [26.0, 13.0, 2.2], "archway": [12.0, 0.0, 3.6], "stool": [18.0, 15.0, 1.6], "gardentable": [21.0, 17.0, 1.8]}

var w
var t: Dictionary
var room := ""
var root: Node3D
var walls = null                       # Walls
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
var legs: Array = []                   # where the legs of what the road runs under stand (read by the tests)
var counts := {"near": 0, "low": 0, "big": 0, "wall": 0, "bits": 0, "under": 0}

func build(world) -> void:
	w = world
	t = w.track
	root = w.root
	room = Looks.room_of(t)
	rng.seed = 7001 + int(t.index) * 31
	var margin := MARGIN if room != "table" else 40.0
	lo = Vector2(INF, INF)
	hi = -lo
	for p in t.pos:
		lo = lo.min(Vector2(p.x, p.z))
		hi = hi.max(Vector2(p.x, p.z))
	lo -= Vector2(margin, margin)
	hi += Vector2(margin, margin)
	_map()
	_keep_free()
	shade_n = Vector2i(((hi - lo) / 1.6).ceil())
	shade.resize(shade_n.x * shade_n.y)
	shade.fill(255)
	var stuff: Dictionary = STUFF[room]
	_under(stuff.under)
	if str(t.id) == "underbed":
		_bed()
	elif room == "kitchen":
		_kitchen_table()
	walls = Walls.new()
	if bool(t.open):
		walls.r = self
		walls.w = w
		walls.root = root
		walls.room = room
		walls.mouse_hole(int(t.finish))
	walls.build(self, stuff.wall)
	_big(stuff.big)
	_beside(stuff.near, stuff.low)
	_bits(stuff.bits)
	if BEDS.has(room):
		_beds(BEDS[room])
	if room in ["garden", "anthill"]:
		_lawn()
	_shade_road()
	_floor()

# ---------- the map of free ground ----------

func _map() -> void:
	cols = int(ceil((hi.x - lo.x) / CELL)) + 1
	rows = int(ceil((hi.y - lo.y) / CELL)) + 1
	near.resize(cols * rows)
	near.fill(60.0)
	var reach := 42.0
	for i in range(0, int(t.n), 2):
		var p := Vector2(t.pos[i].x, t.pos[i].z)
		var edge: float = float(t.lims[i])
		var c0 := maxi(0, int((p.x - reach - lo.x) / CELL))
		var c1 := mini(cols - 1, int((p.x + reach - lo.x) / CELL))
		var r0 := maxi(0, int((p.y - reach - lo.y) / CELL))
		var r1 := mini(rows - 1, int((p.y + reach - lo.y) / CELL))
		for r in range(r0, r1 + 1):
			var dy := lo.y + r * CELL - p.y
			for c in range(c0, c1 + 1):
				var dx := lo.x + c * CELL - p.x
				var d := sqrt(dx * dx + dy * dy) - edge
				var k := r * cols + c
				if d < near[k]:
					near[k] = d

func free_at(p: Vector2) -> float:
	var c := int(round((p.x - lo.x) / CELL))
	var r := int(round((p.y - lo.y) / CELL))
	if c < 0 or r < 0 or c >= cols or r >= rows:
		return -9.0
	return near[r * cols + c]

func _keep_free() -> void:
	for b in w.engine.beasts:
		var kind := str(b.kind)
		if kind == "cat":
			var s: Dictionary = w.Critters.cat_seat(t, b)
			taken.append([s.at, 13.0 * float(s.size)])
			continue
		var wide: float = {"dog": 13.0, "vacuum": 10.0, "train": 5.5, "roller": 7.0, "ants": 5.0, "roach": 11.0, "drip": 7.0, "spider": 9.0}.get(kind, 6.0)
		var long: float = {"dog": 70.0, "vacuum": 56.0, "train": 68.0, "roller": 46.0, "ants": 32.0, "roach": 14.0, "drip": 10.0, "spider": 20.0}.get(kind, 18.0)
		lanes.append([b.pos, b.right, long, wide, kind])

func in_lane(p: Vector2, r: float) -> bool:
	for l in lanes:
		var d: Vector2 = p - (l[0] as Vector2)
		if absf(d.dot(l[1])) < float(l[2]) + r and absf((l[1] as Vector2).cross(d)) < float(l[3]) + r:
			return true
	return false

func is_taken(p: Vector2, r: float) -> bool:
	for c in taken:
		var m: float = float(c[1]) + r
		if (c[0] as Vector2).distance_squared_to(p) < m * m:
			return true
	return false

## Is a circle clear of the road, the walls, the animals' lanes and everything standing already?
func fits(p: Vector2, r: float, gap: float = 0.8) -> bool:
	if p.x - r < lo.x + 1.0 or p.y - r < lo.y + 1.0 or p.x + r > hi.x - 1.0 or p.y + r > hi.y - 1.0:
		return false
	if free_at(p) < r + gap + 0.8:
		return false
	return not in_lane(p, r) and not is_taken(p, r + gap * 0.5)

# ---------- things ----------

func shape(name: String) -> ArrayMesh:
	if name.begins_with("@"):
		return null
	if SOFT.has(name):
		return Parts.mesh(name, {}, [Parts.FUR, Parts.TOY, Parts.SHELL][SOFT[name]])
	return Parts.mesh(name)

func reach_of(name: String, k: float) -> float:
	if name.begins_with("@"):
		return 1.75 * k
	var m := shape(name)
	if m.get_surface_count() == 0:
		return 5.0 * k
	var a := m.get_aabb()
	var x := maxf(absf(a.position.x), absf(a.end.x))
	var z := maxf(absf(a.position.z), absf(a.end.z))
	return minf(maxf(x, z) * 1.12, sqrt(x * x + z * z)) * k

## Sets one thing down, with the dark it leaves on the floor.
func put(name: String, p: Vector2, k: float, yaw: float, y: float = FLOOR_Y, shadow: bool = true) -> Node3D:
	var node: Node3D
	if name.begins_with("@"):
		node = Cars.toy(w, name.substr(1), Cars.PAINTS[rng.randi_range(0, Cars.PAINTS.size() - 1)][0])
	else:
		var mi := MeshInstance3D.new()
		mi.mesh = shape(name)
		mi.material_override = w.thing_mat
		if mi.mesh.get_surface_count() > 0 and mi.mesh.get_aabb().size.y * k < 2.0:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 150.0
		node = mi
	node.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * k), Vector3(p.x, y, p.y))
	root.add_child(node)
	if shadow:
		blot(p, reach_of(name, k) * 1.25, 0.5)
	return node

## Darkens the floor in a soft round spot.
func blot(p: Vector2, r: float, strength: float) -> void:
	var f := Vector2(shade_n) / (hi - lo)
	var u := (p - lo) * f
	var ru := Vector2(r, r) * f
	for y in range(maxi(0, int(u.y - ru.y)), mini(shade_n.y - 1, int(u.y + ru.y) + 1) + 1):
		for x in range(maxi(0, int(u.x - ru.x)), mini(shade_n.x - 1, int(u.x + ru.x) + 1) + 1):
			var d := Vector2((x + 0.5 - u.x) / ru.x, (y + 0.5 - u.y) / ru.y).length()
			if d < 1.0:
				var k := y * shade_n.x + x
				shade[k] = int(shade[k] * (1.0 - strength * minf(1.0, (1.0 - d) * 2.0)))

func _shade_road() -> void:
	for i in range(0, int(t.n), 3):
		var h: float = t.pos[i].y
		if h > 1.6:
			blot(Vector2(t.pos[i].x, t.pos[i].z), float(t.half) + 5.0, clampf(0.30 - h * 0.008, 0.10, 0.26))
	if room in ["garden", "anthill", "table"]:
		return
	for y in shade_n.y:                # darker towards the walls
		var ey := mini(y, shade_n.y - 1 - y)
		for x in (range(shade_n.x) if ey < 11 else range(0, 11) + range(shade_n.x - 11, shade_n.x)):
			var e: int = mini(mini(x, shade_n.x - 1 - x), ey)
			var k: int = y * shade_n.x + x
			shade[k] = int(shade[k] * (0.62 + 0.38 * e / 11.0))

func _floor() -> void:
	var tex := ImageTexture.create_from_image(Image.create_from_data(shade_n.x, shade_n.y, false, Image.FORMAT_L8, shade))
	var area := Vector4(lo.x, lo.y, hi.x - lo.x, hi.y - lo.y)
	plane(room, lo, hi, FLOOR_Y, tex, area)
	w.road_mat.set_shader_parameter("dark", tex)
	w.road_mat.set_shader_parameter("area", area)
	if room in ["garden", "anthill", "greenhouse"]:       # the lawn outside
		plane("garden", lo - Vector2(700, 700), hi + Vector2(700, 700), FLOOR_Y - 0.5)
	if room == "table":
		walls.below(self)

## A piece of floor made of what `style` (Looks.ROOMS) says.
func plane(style: String, a: Vector2, b: Vector2, y: float, tex: Texture2D = null, area: Vector4 = Vector4(-9000, -9000, 1, 1)) -> void:
	var s: Dictionary = Looks.ROOMS[style]
	var m: ShaderMaterial = Looks.material(Looks.FLOOR, {"kind": s.floor, "f1": s.f1, "f2": s.f2, "tint": w.wash, "area": area})
	if tex != null:
		m.set_shader_parameter("dark", tex)
	else:
		m.set_shader_parameter("dark", w.white_tex)
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = b - a
	mi.mesh = pm
	mi.material_override = m
	mi.position = Vector3((a.x + b.x) / 2.0, y, (a.y + b.y) / 2.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

# ---------- what the road runs under ----------

func yaw_at(i: int) -> float:
	var d: Vector2 = t.dir[i]
	return atan2(-d.x, -d.y)

func _feet(i: int, yaw: float, f: Array, k: float) -> Array:
	var p := Vector2(t.pos[i].x, t.pos[i].z)
	var out: Array = []
	for x in [-1.0, 1.0]:
		for z in ([-1.0, 1.0] if float(f[1]) > 0.0 else [0.0]):
			var v := Basis(Vector3.UP, yaw) * Vector3(x * float(f[0]) * k, 0, z * float(f[1]) * k)
			out.append(p + Vector2(v.x, v.z))
	return out

func _gap(i: int, j: int) -> int:
	var d := absi(i - j)
	return mini(d, int(t.n) - d)

## Straight, flat stretches with room for legs on both sides.
func _under(list: Array) -> void:
	var n := int(t.n)
	var used: Array = []
	for q in list:
		var name := str(q[0])
		var k: float = q[1]
		var feet: Array = FEET[name]
		var turned := 0.0 if str(q[2]) == "z" else PI / 2.0
		var best := -1
		var start := rng.randi_range(20, n - 20)
		for off in n:
			var i := (start + off * 7) % n
			if i < 16 or i > n - 16 or (bool(t.open) and i > int(t.finish) - 45) or float(t.pos[i].y) > 0.05 or used.any(func(u): return _gap(i, u) < 46) or w.engine.beasts.any(func(b): return _gap(i, int(b.i)) < 24):
				continue
			var ok := true
			for s in range(-9, 10):
				var j := posmod(i + s, n)
				if float(t.pos[j].y) > 0.05 or float(t.rise[j]) > 0.0 or absf(float(t.curv[j])) > 0.012:
					ok = false
					break
			if not ok:
				continue
			for f in _feet(i, yaw_at(i) + turned, feet, k):
				ok = ok and fits(f, float(feet[2]) * k * 0.6, 0.4)
			if ok:
				best = i
				break
		if best < 0:
			continue
		used.append(best)
		var p := Vector2(t.pos[best].x, t.pos[best].z)
		var yaw := yaw_at(best) + turned
		if name in ["stool", "gardentable"]:
			_stool(p, yaw, name == "gardentable")
		else:
			put(name, p, k, yaw, FLOOR_Y, false)
		for f in _feet(best, yaw, feet, k):
			taken.append([f, float(feet[2]) * k])
			legs.append(f)
			blot(f, float(feet[2]) * k * 2.2, 0.45)
		blot(p, 20.0 if name == "archway" else 26.0, 0.2)
		counts.under += 1

## A bathroom stool (or a garden table) the road runs under.
func _stool(p: Vector2, yaw: float, garden: bool) -> void:
	var st: SurfaceTool = w.new_st()
	var c := Color("f7f7f2") if not garden else Color("8a5f3a")
	var fx := 18.0 if not garden else 21.0
	var fz := 15.0 if not garden else 17.0
	var h := 26.0 if not garden else 36.0
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			w.rod(st, Vector3(x * fx, 0, z * fz), Vector3(x * (fx - 2.0), h, z * (fz - 2.0)), 1.1, c, 10)
		w.rod(st, Vector3(x * (fx - 0.7), 9, -fz + 0.7), Vector3(x * (fx - 0.7), 9, fz - 0.7), 0.6, c, 8)
	if garden:
		for k in 7:
			w.rbox(st, w.at(-19.2 + k * 6.4, h + 0.8, 0), Vector3(5.8, 1.6, 42), Color("a8774a").darkened(0.06 * (k % 3)), 0.3)
	else:
		w.rbox(st, w.at(0, h + 1.4, 0), Vector3(42, 3.2, 36), Color("5ab8d8"), 1.2)
	w.mesh_of(st, w.lit_mat, root).transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, FLOOR_Y, p.y))

## The kitchen table, as big as a square: its four legs stand wherever the road leaves room.
func _kitchen_table() -> void:
	for turn in 80:
		var p := (lo + hi) / 2.0 + Vector2(rng.randf_range(-60, 60), rng.randf_range(-60, 60))
		var yaw := rng.randf_range(-0.5, 0.5)
		var feet: Array = []
		for x in [-52.0, 52.0]:
			for z in [-34.0, 34.0]:
				feet.append(p + Vector2(x, z).rotated(-yaw))
		if not feet.all(func(f): return fits(f, 3.6, 0.3)):
			continue
		for f in feet:
			put("tableleg", f, 1.35, yaw)
			taken.append([f, 4.2])
			legs.append(f)
		var st: SurfaceTool = w.new_st()
		w.rbox(st, w.at(0, 50.0, 0), Vector3(122, 3.0, 86), Color("b87a48"), 0.8)
		w.box(st, w.at(0, 46.6, 0), Vector3(108, 4.4, 72), Color("8f5a34"))
		w.box(st, w.at(0, 51.62, 0), Vector3(123, 0.3, 87), Color("e9e0cc"))
		for s in [-1.0, 1.0]:     # the cloth hangs over its edge in folds
			for k in 12:
				var x0 := -61.0 + k * 10.17
				var y0 := 41.0 + 2.4 * (k % 2)
				var y1 := 41.0 + 2.4 * ((k + 1) % 2)
				w.quad(st, Vector3(x0, 51.7, s * 43.3), Vector3(x0 + 10.17, 51.7, s * 43.3), Vector3(x0 + 10.17, y1, s * 44.6), Vector3(x0, y0, s * 44.6), Color("d8483c") if k % 2 == 0 else Color("f3ead6"), Vector3(0, 0.1, s))
		w.mesh_of(st, w.lit_mat, root).transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, FLOOR_Y, p.y))
		blot(p, 66.0, 0.2)
		return

## Under the Bed: slats and a mattress overhead, a blanket hanging down at the sides, daylight beyond.
func _bed() -> void:
	var a := lo + Vector2(34, 34)
	var b := hi - Vector2(34, 34)
	var mid := (a + b) / 2.0
	var size := b - a
	var y := 41.0
	var st: SurfaceTool = w.new_st()
	for k in 15:
		w.box(st, w.at(mid.x, y, a.y + size.y * (k + 0.5) / 15.0), Vector3(size.x, 1.2, 7.0), Color("a87a4c").darkened(0.07 * (k % 3)))
	for x in [a.x + 2.0, mid.x, b.x - 2.0]:
		w.box(st, w.at(x, y - 2.4, mid.y), Vector3(4.0, 4.4, size.y), Color("8a5f38"))
	w.box(st, w.at(mid.x, y + 5.0, mid.y), Vector3(size.x, 8.0, size.y), Color("cfd8e6"))
	for side in 4:        # the blanket's hem, in waves
		var yaw: float = [0.0, PI, PI / 2.0, -PI / 2.0][side]
		var bs := Basis(Vector3.UP, yaw)
		var long := size.x if side < 2 else size.y
		var out := (size.y if side < 2 else size.x) / 2.0
		for k in 40:
			var q: Array = []
			for j in [k, k + 1]:
				var u: float = j / 40.0
				var wave := sin(u * 60.0) * 1.3
				var low := 21.0 + 5.0 * sin(u * 9.0 + side * 2.0) + 2.0 * sin(u * 31.0)
				for v in [Vector3((u - 0.5) * long, y + 9.0, out + 1.5 + wave), Vector3((u - 0.5) * long, low, out + 2.0 + wave * 1.5)]:
					q.append(bs * v + Vector3(mid.x, 0, mid.y))
			w.quad(st, q[0], q[2], q[3], q[1], Color("5f86d8") if (k / 2) % 2 == 0 else Color("86a6ea"), bs * Vector3(0, 0, 1))
	w.mesh_of(st, w.lit_mat, root).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var done := 0
	for turn in 400:
		if done >= 6:
			break
		var p := Vector2(rng.randf_range(a.x + 4, b.x - 4), rng.randf_range(a.y + 4, b.y - 4))
		if fits(p, 4.0, 0.6):
			var ls: SurfaceTool = w.new_st()
			w.rbox(ls, w.at(0, y / 2.0, 0), Vector3(6.4, y, 6.4), Color("8a5f38"), 0.9)
			w.mesh_of(ls, w.lit_mat, root).position = Vector3(p.x, FLOOR_Y, p.y)
			taken.append([p, 5.0])
			blot(p, 9.0, 0.5)
			done += 1
	blot(mid, size.length() * 0.46, 0.34)

# ---------- the towers ----------

func _big(list: Array) -> void:
	for q in list:
		var name := str(q[0])
		var k: float = q[1]
		var r := reach_of(name, k)
		for c in int(q[2]):
			var best := Vector2.ZERO
			var best_s := INF
			for turn in 90:
				var p := Vector2(rng.randf_range(lo.x + r, hi.x - r), rng.randf_range(lo.y + r, hi.y - r))
				var f := free_at(p) - r
				if f < best_s and fits(p, r, 1.2):        # as close to the road as it can stand
					best_s = f
					best = p
			if best_s == INF:
				continue
			taken.append([best, r])
			put(name, best, k, _toward_road(best) + rng.randf_range(-0.5, 0.5) + (PI / 2.0 if name.begins_with("@") else 0.0))
			counts.big += 1

## The angle at which a thing's front (-z) looks at the nearest stretch of road.
func _toward_road(p: Vector2) -> float:
	var best := Vector2.ZERO
	var d := INF
	for i in range(0, int(t.n), 5):
		var q := Vector2(t.pos[i].x, t.pos[i].z)
		if q.distance_squared_to(p) < d:
			d = q.distance_squared_to(p)
			best = q
	return atan2(p.x - best.x, p.y - best.y)

func _beside(tall: Array, low: Array) -> void:
	var n := int(t.n)
	var last := ["", ""]
	for i in range(3, n, 5 if w.quality > 0 else 7):
		for s in 2:
			var side := 1.0 if s == 1 else -1.0
			# nothing tall on the inside of a bend: it would hide the road
			var short: bool = float(t.curv[i]) * side > 0.013 or rng.randf() < 0.30
			var from: Array = low if short else tall
			for turn in 3:
				var q: Array = from[rng.randi_range(0, from.size() - 1)]
				var name := str(q[0])
				if name == last[s]:
					continue
				var k: float = float(q[1]) * rng.randf_range(0.88, 1.14)
				var r := reach_of(name, k)
				var gap := rng.randf_range(0.9, 3.4) + (rng.randf_range(0.0, 9.0) if rng.randf() < 0.35 else 0.0)
				var j := posmod(i + rng.randi_range(-2, 2), n)
				var spot := Tracks.at(t, j, side * (float(t.lims[j]) + gap + r))
				var p := Vector2(spot.x, spot.z)
				if not fits(p, r, 0.7):
					continue
				taken.append([p, r])
				put(name, p, k, yaw_at(j) + rng.randf_range(-0.6, 0.6) + (PI / 2.0 if rng.randf() < 0.5 else -PI / 2.0))
				last[s] = name
				counts["low" if short else "near"] += 1
				break
	# what is still empty further off: a few more tall ones
	for turn in (170 if w.quality > 0 else 90):
		var q: Array = tall[rng.randi_range(0, tall.size() - 1)]
		var k: float = float(q[1]) * rng.randf_range(1.0, 1.35)
		var r := reach_of(str(q[0]), k)
		var p := Vector2(rng.randf_range(lo.x + r, hi.x - r), rng.randf_range(lo.y + r, hi.y - r))
		if fits(p, r, 2.0):
			taken.append([p, r + 2.0])
			put(str(q[0]), p, k, rng.randf() * TAU)
			counts.near += 1

func _bits(list: Array) -> void:
	for turn in ([50, 110, 150][w.quality] as int):
		var q: Array = list[rng.randi_range(0, list.size() - 1)]
		var i := rng.randi_range(0, int(t.n) - 1)
		var k: float = float(q[1]) * rng.randf_range(0.8, 1.2)
		var r := reach_of(str(q[0]), k)
		var spot := Tracks.at(t, i, (1.0 if rng.randf() < 0.5 else -1.0) * (float(t.lims[i]) + r + rng.randf_range(0.6, 16.0)))
		var p := Vector2(spot.x, spot.z)
		if fits(p, r, 0.2):
			taken.append([p, r])
			put(str(q[0]), p, k, rng.randf() * TAU)
			counts.bits += 1

## Flower beds over all the open ground: the nearer the road the lower, so you still see where it goes. Many of a kind are one
## picture for the graphics chip (a MultiMesh per plant and patch of ground), and a patch out of sight costs nothing.
func _beds(b: Dictionary) -> void:
	var tall_ok := PackedByteArray()          # per sample and side: may something high stand there (never inside a bend)
	tall_ok.resize(int(t.n) * 2)
	for i in int(t.n):
		var c := 0.0
		for q in range(-6, 7, 3):
			var v := float(t.curv[posmod(i + q, int(t.n))])
			if absf(v) > absf(c):
				c = v
		tall_ok[i * 2] = 0 if c < -0.012 else 1
		tall_ok[i * 2 + 1] = 0 if c > 0.012 else 1
	var bags := {}
	for kind in ["low", "mid", "high"]:
		var bag: Array = []
		for q in b[kind]:
			for k in int(q[2]):
				bag.append([str(q[0]), float(q[1]), reach_of(str(q[0]), float(q[1]))])
		bags[kind] = bag
	var gap: float = [6.4, 4.9, 4.1][w.quality] * float(b.close)
	var spots := {}                            # what grows already, by cells of 8
	var patches := {}
	var z := lo.y + 3.0
	while z < hi.y - 3.0:
		var x := lo.x + 3.0
		while x < hi.x - 3.0:
			var p := Vector2(x, z) + Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5)) * gap
			x += gap
			var f := free_at(p)
			if f < 1.4 or in_lane(p, 0.0):
				continue
			var kind := "low" if f < 5.0 else ("mid" if f < 13.0 else "high")
			if f < 24.0 and kind != "low":
				var who := _nearest(p)
				if tall_ok[who] == 0:
					kind = "low" if kind == "mid" else "mid"
			if kind == "high" and rng.randf() < 0.25:
				kind = "mid"
			var q: Array = bags[kind][rng.randi_range(0, bags[kind].size() - 1)]
			var k: float = float(q[1]) * rng.randf_range(0.78, 1.2)
			var r: float = float(q[2]) * k / float(q[1])
			if f < r * 0.72 + 0.8 or is_taken(p, r * 0.45):
				continue
			var cell := Vector2i(int(p.x / 8.0), int(p.y / 8.0))
			var clash := false
			for cx in [-1, 0, 1]:
				for cz in [-1, 0, 1]:
					for o in spots.get(cell + Vector2i(cx, cz), []):
						if (o[0] as Vector2).distance_to(p) < (float(o[1]) + r) * 0.56:
							clash = true
			if clash:
				continue
			if not spots.has(cell):
				spots[cell] = []
			spots[cell].append([p, r])
			var key := [str(q[0]), int((p.x - lo.x) / 76.0), int((p.y - lo.y) / 76.0)]
			if not patches.has(key):
				patches[key] = []
			patches[key].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * k), Vector3(p.x, FLOOR_Y, p.y)))
			if r > 3.0:
				blot(p, r * 1.1, 0.30)
			counts["plants"] = int(counts.get("plants", 0)) + 1
		z += gap
	for key in patches:
		var node: MultiMeshInstance3D = w.many(Parts.mesh(key[0]), patches[key], w.plant_mat, root)
		var high: float = Parts.mesh(key[0]).get_aabb().size.y
		node.visibility_range_end = (120.0 if high < 5.0 else (175.0 if high < 16.0 else 330.0)) * (1.0 if w.quality == 2 else 0.72)

## The nearest road sample * 2, + 1 when p lies to its right.
func _nearest(p: Vector2) -> int:
	var best := 0
	var d := INF
	for i in range(0, int(t.n), 4):
		var q := Vector2(t.pos[i].x, t.pos[i].z).distance_squared_to(p)
		if q < d:
			d = q
			best = i
	var rel := p - Vector2(t.pos[best].x, t.pos[best].z)
	return best * 2 + (1 if rel.dot(t.right[best]) > 0.0 else 0)

## Tufts of grass over the lawn, thick beside the road, in patches that are skipped when out of sight.
func _lawn() -> void:
	var many: int = [260, 620, 1200][w.quality]
	if room == "anthill":
		many /= 3
	var patches := {}
	for turn in many * 2:
		if many <= 0:
			break
		var p := Vector2(rng.randf_range(lo.x + 3, hi.x - 3), rng.randf_range(lo.y + 3, hi.y - 3))
		var f := free_at(p)
		if f < 2.2 or (f > 26.0 and rng.randf() < 0.6) or in_lane(p, 0.0):
			continue
		many -= 1
		var key := Vector3i(int((p.x - lo.x) / 70.0), int((p.y - lo.y) / 70.0), turn % 2)
		if not patches.has(key):
			patches[key] = []
		patches[key].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.6, 1.25) * (0.75 if f < 6.0 else 1.1)), Vector3(p.x, FLOOR_Y, p.y)))
	for key in patches:
		var node: MultiMeshInstance3D = w.many(Parts.mesh("grass_a" if key.z == 0 else "grass_b"), patches[key], w.plant_mat, root)
		node.visibility_range_end = 170.0
