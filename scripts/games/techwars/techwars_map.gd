extends RefCounted

## TechWars: one battlefield, made from a seed. Everything solid is an upright box (a = low corner, b = high corner);
## the 3D world dresses each box by its kind. Also: what stands where (for the rules), and the way to the player for
## robots that cannot see them (a flow field over 4 m squares). No nodes.
## The field is not for ever: boxes have hp; topple() lays a house down as rubble, a bridge falls into the canal, a post
## (lamp or tree) becomes a log. What fell is kept in `fell`, in order, so that a saved fight finds the same ruins.

const HALF := 182.0              # half as wide as the field
const TOWN := 144.0              # the city: eight by eight blocks; round it lies open land
const BLOCKS := 4                # city blocks on each side of the middle
const WALL := 152.0              # where the city wall runs, in the missions where you choose your way in
const CELL := 4.0
const N := 91
const START := Vector3(0, 0, 116)
const STEP := 0.7                # what a suit steps over without jumping

var zone := 0
const DEEP := -2.5               # the bottom of the canal
const BANK := 5.0                # half as wide as the canal

var walled := false              # a wall round the city, with a few ways in
var gates: Array = []            # those: {id: gate / side / breach, p: where you stand, in: where it opens, yaw}
var canal := 999.0               # z of its middle line; 999 = there is none
var hot := false                 # it is not water
var posts: Array = []            # {p, k: lamp / tree / mast, h, yaw, hp, down}: lamps and trees along the streets
var fell: Array = []             # [what "b"ox or "p"ost, number, dx, dz]
var boxes: Array = []            # {a, b, k, s, hp, max, gone}: k = tower low wall crate tank stack rock block pylon beam bridge rubble log ... (techwars_build.gd draws them)
var cars: Array = []             # {p, yaw, k, flat}: no obstacle, they get crushed
var rng := RandomNumberGenerator.new()
var _in: Array = []              # square -> boxes that touch it
var _shut := PackedByteArray()   # square -> 1 when a robot cannot walk there
var flow := PackedInt32Array()   # square -> steps to the target (big = no way)
var _next := PackedInt32Array()  # the way being worked out; shut squares hold SHUT
var _blank := PackedInt32Array()
var _q := PackedInt32Array()
var _i := 0
var _any := PackedByteArray()    # square -> 1 when a box touches it
var _lim := PackedFloat32Array() # the six sides of every box
var _post_at := {}               # square -> numbers of the posts in it
const SHUT := 100000

func _init(p_zone: int, seed_: int, open_middle: bool, p_walled: bool = false) -> void:
	zone = p_zone
	walled = p_walled
	rng.seed = seed_ * 7919 + p_zone * 101 + 5
	_blocks(open_middle)
	_plan_gates()
	_outskirts()
	if walled:
		_wall_in()
	_water()
	_overpass()
	for b in boxes:
		b.hp = strength(b)
		b.max = b.hp
		b.gone = false
	_posts()
	_index()

## How much a box takes before it comes down.
static func strength(b: Dictionary) -> float:
	var s: Vector3 = b.b - b.a
	match str(b.k):
		"tower":
			return 250.0 + 6.0 * s.y
		"block":
			return 380.0 + 7.0 * s.y
		"stack":
			return 280.0
		"low":
			return 340.0
		"rock":
			return 260.0 + 9.0 * s.y
		"tank":
			return 130.0
		"bridge":
			return 240.0
		"pylon":
			return 150.0
		"wall", "crate":
			return 110.0 + 8.0 * s.y
		"beam":
			return 200.0
		"road":
			return 210.0
		"pillar":
			return 120.0
		"leg":
			return 60.0
		"house", "hall", "canopy":
			return 190.0
		"water", "silo":
			return 130.0
		"hulk", "deck":
			return 380.0
		"radome":
			return 170.0
		"cooler", "spire":
			return 420.0
		"rampart":
			return 150.0
	return 1e9

## A canal along a street in most places, with three bridges over it.
func _water() -> void:
	if rng.randf() > [0.6, 1.0, 0.6, 0.55, 0.6][zone]:
		return
	canal = 36.0 if rng.randf() < 0.5 else -36.0
	hot = zone in [2, 4]
	for i in boxes.size():                             # nothing stands in it
		var b: Dictionary = boxes[i]
		if b.b.z > canal - BANK - 1.0 and b.a.z < canal + BANK + 1.0 and b.a.y < 5.0:
			if (b.a.z + b.b.z) * 0.5 < canal:
				b.b.z = minf(b.b.z, canal - BANK - 1.0)
			else:
				b.a.z = maxf(b.a.z, canal + BANK + 1.0)
	boxes = boxes.filter(func(b): return b.b.z - b.a.z > 0.8)
	for x in [-144.0, -72.0, 0.0, 72.0, 144.0]:
		boxes.append({"a": Vector3(x - 5.0, -0.9, canal - BANK - 0.6), "b": Vector3(x + 5.0, 0.12, canal + BANK + 0.6), "k": "bridge", "s": int(x) + 200})
	cars = cars.filter(func(c): return absf(c.p.z - canal) > BANK + 1.5)

## In the cities an old high road crosses the field: ramps at its ends (jets help), gaps in it, pillars you can shoot away.
func _overpass() -> void:
	if not (zone in [0, 1, 4]) or rng.randf() > [0.75, 0.6, 0, 0, 0.7][zone]:
		return
	var z := 0.0 if zone != 0 else (36.0 if canal == -36.0 else -36.0)
	var gap := rng.randi() % 13
	for i in 13:
		var x := -108.0 + i * 18.0
		if i == gap or i == (gap + 5) % 13 and rng.randf() < 0.6:
			continue
		var a := Vector3(x - 9.0, 8.6, z - 4.4)
		var b := Vector3(x + 9.0, 9.7, z + 4.4)
		var hits := false
		for q in boxes:
			hits = hits or q.b.x > a.x and q.a.x < b.x and q.b.z > a.z and q.a.z < b.z and q.b.y > 0.5
		if hits:
			continue
		boxes.append({"a": a, "b": b, "k": "road", "s": i * 13 + 5})
		for e in [-1, 1]:
			boxes.append({"a": Vector3(x + e * 7.2 - 0.8, 0, z - 0.8), "b": Vector3(x + e * 7.2 + 0.8, 8.6, z + 0.8), "k": "pillar", "s": i * 13 + 6 + e})

func in_canal(x: float, z: float) -> bool:
	return absf(z - canal) < BANK and absf(x) < HALF

## Lamps and trees at the edge of the streets.
func _posts() -> void:
	var kinds: Array = [["lamp", "lamp", "tree"], ["lamp"], ["tree", "mast"], ["tree", "tree", "mast"], ["lamp"]][zone]
	for ix in range(-BLOCKS, BLOCKS + 1):
		for iz in range(-BLOCKS, BLOCKS):
			for turn in 2:                               # along a street that runs in z, and one that runs in x
				if rng.randf() < 0.22:
					continue
				var side := 1.0 if rng.randf() < 0.5 else -1.0
				var u := (iz + 0.5) * 36.0 + rng.randf_range(-13.0, 13.0)
				var p := Vector3(ix * 36.0 + side * 6.4, 0, u) if turn == 0 else Vector3(u, 0, ix * 36.0 + side * 6.4)
				if absf(p.x) > HALF - 7.0 or absf(p.z) > HALF - 7.0 or p.distance_to(START) < 9.0 or absf(p.z - canal) < BANK + 0.8:
					continue
				var shut := false
				for b in boxes:
					shut = shut or p.x > b.a.x - 1.0 and p.x < b.b.x + 1.0 and p.z > b.a.z - 1.0 and p.z < b.b.z + 1.0 and b.a.y < 9.0
				if shut:
					continue
				var k: String = kinds[rng.randi() % kinds.size()]
				posts.append({"p": p, "k": k, "h": rng.randf_range(7.0, 10.5) if k == "tree" else 8.6, "yaw": (atan2(-side, 0.0) if turn == 0 else (PI if side > 0.0 else 0.0)), "hp": 28.0 if k != "tree" else 40.0, "down": false})

	for c in _grove:
		for i in 9:
			var a := i * TAU / 9.0 + rng.randf_range(-0.2, 0.2)
			var p := Vector3(c.x + cos(a) * rng.randf_range(7, 11.5), 0, c.y + sin(a) * rng.randf_range(7, 11.5))
			if absf(p.z - canal) > BANK + 0.8 and not boxes.any(func(b): return p.x > b.a.x - 1.0 and p.x < b.b.x + 1.0 and p.z > b.a.z - 1.0 and p.z < b.b.z + 1.0):
				posts.append({"p": p, "k": "tree", "h": rng.randf_range(7.0, 10.5), "yaw": rng.randf() * TAU, "hp": 40.0, "down": false})

func _add(k: String, x: float, z: float, w: float, d: float, h: float, y: float = 0.0) -> void:
	boxes.append({"a": Vector3(x - w * 0.5, y, z - d * 0.5), "b": Vector3(x + w * 0.5, y + h, z + d * 0.5), "k": k, "s": rng.randi() % 10000})

## Eight by eight city blocks of 36 m with 12 m streets between them. The start and, for the big fights, the middle stay open.
func _blocks(open_middle: bool) -> void:
	for ix in range(-BLOCKS, BLOCKS):
		for iz in range(-BLOCKS, BLOCKS):
			var c := Vector2((ix + 0.5) * 36.0, (iz + 0.5) * 36.0)
			if c.distance_to(Vector2(START.x, START.z)) < 22.0:
				continue
			var clear := 44.0 if open_middle else 20.0
			if c.length() < clear:
				if open_middle and rng.randf() < 0.75:
					_add(["wall", "crate", "crate", "tank", "rock", "block"][zone + 1 if zone < 5 else 0], c.x + rng.randf_range(-6, 6), c.y + rng.randf_range(-6, 6), rng.randf_range(4, 7), rng.randf_range(3, 5), rng.randf_range(2.5, 4.5))
				continue
			match zone:
				0:
					_city(c)
				1:
					_harbor(c)
				2:
					_refinery(c)
				3:
					_ice(c)
				_:
					_foundry(c)
	for i in 72:
		var lane := (rng.randi_range(-BLOCKS, BLOCKS)) * 36.0 + rng.randf_range(-3.5, 3.5)
		var along := rng.randf_range(-HALF + 14.0, HALF - 14.0)
		var side := rng.randf() < 0.5
		var p := Vector3(lane, 0, along) if side else Vector3(along, 0, lane)
		if p.distance_to(START) < 9.0 or p.length() < 7.0 or maxf(absf(p.x), absf(p.z)) > TOWN - 4.0 and minf(absf(p.x), absf(p.z)) < 12.0 or absf(absf(p.x) - 108.0) < 8.0 and p.z > TOWN:
			continue
		cars.append({"p": p, "yaw": (0.0 if side else PI * 0.5) + rng.randf_range(-0.5, 0.5), "k": rng.randi() % 3, "flat": false})

func _city(c: Vector2) -> void:
	var r := rng.randf()
	if rng.randf() < 0.24:
		match rng.randi() % 4:
			0:                                             # a filling station
				_station(c)
			1:                                             # a parking deck
				_add("deck", c.x, c.y, rng.randf_range(18, 22), rng.randf_range(14, 18), 3.2 * rng.randi_range(2, 4))
			2:                                             # a market hall with a round roof
				_add("hall", c.x, c.y, 20.0, rng.randf_range(13, 17), 8.5)
			_:                                             # a park: only a fountain, a kiosk, and trees (_posts)
				_add("crate", c.x + rng.randf_range(-3, 3), c.y + rng.randf_range(-3, 3), 4.6, 4.6, 1.2)
				_add("house", c.x + 8.0, c.y - 7.0, 4.4, 4.4, 3.2)
				_grove.append(c)
		return
	if r < 0.50:
		_add("tower", c.x, c.y, rng.randf_range(15, 22), rng.randf_range(15, 22), rng.randf_range(14, 40))
	elif r < 0.75:
		for s in [-1, 1]:
			_add("tower", c.x + s * 6.2, c.y + rng.randf_range(-3, 3), 9.0, rng.randf_range(12, 20), rng.randf_range(8, 24))
	elif r < 0.9:
		_ruin(c)
	else:
		for i in 4:
			_add("crate", c.x + rng.randf_range(-9, 9), c.y + rng.randf_range(-9, 9), rng.randf_range(2.5, 5), rng.randf_range(2.5, 5), rng.randf_range(1.8, 3.6))

## What is left of a house: broken walls to hide behind.
func _ruin(c: Vector2) -> void:
	for s in [-1, 1]:
		_add("wall", c.x + s * 9.0, c.y + rng.randf_range(-3, 3), 1.2, rng.randf_range(8, 15), rng.randf_range(3, 8))
		_add("wall", c.x + rng.randf_range(-3, 3), c.y + s * 9.0, rng.randf_range(6, 12), 1.2, rng.randf_range(3, 8))
	_add("low", c.x, c.y, 6, 6, 2.6)

## A roof on four legs, with the pumps under it and a shop behind.
func _station(c: Vector2) -> void:
	for s in [-1, 1]:
		for t in [-1, 1]:
			_add("leg", c.x + s * 6.0, c.y + 4.0 + t * 3.0, 0.7, 0.7, 5.5)
	_add("canopy", c.x, c.y + 4.0, 16.0, 9.0, 0.9, 5.5)
	_add("low", c.x, c.y - 8.0, 15.0, 6.0, 4.4)

func _harbor(c: Vector2) -> void:
	var r := rng.randf()
	if rng.randf() < 0.24:
		match rng.randi() % 3:
			0:
				_add("hall", c.x, c.y, 21.0, rng.randf_range(12, 16), 9.0)
			1:                                             # silos in a row
				for i in 3:
					_add("silo", c.x - 7.6 + i * 7.6, c.y + rng.randf_range(-3, 3), 6.6, 6.6, rng.randf_range(12, 19))
			_:                                             # a boat on its stocks
				_add("hulk", c.x, c.y, 19.0, 5.6, 6.0)
		return
	if r < 0.62:
		for row in 3:
			if rng.randf() < 0.85:
				var n := rng.randi_range(1, 3)
				_add("crate", c.x + rng.randf_range(-2, 2), c.y - 8.0 + row * 8.0, 12.2, 2.9, 2.9 * n)
	elif r < 0.85:
		_add("low", c.x, c.y, rng.randf_range(17, 23), rng.randf_range(13, 20), rng.randf_range(7, 11))
	else:
		for s in [-1, 1]:
			for t in [-1, 1]:
				_add("pylon", c.x + s * 7.0, c.y + t * 7.0, 1.8, 1.8, 24.0)
		_add("beam", c.x, c.y, 34.0, 4.0, 3.0, 24.0)

func _refinery(c: Vector2) -> void:
	var r := rng.randf()
	if rng.randf() < 0.24:
		if rng.randf() < 0.55:
			_add("cooler", c.x, c.y, 18.0, 18.0, rng.randf_range(21, 29))
		else:
			for i in 3:
				_add("silo", c.x - 7.6 + i * 7.6, c.y + rng.randf_range(-3, 3), 6.6, 6.6, rng.randf_range(11, 17))
		return
	if r < 0.45:
		for s in [-1, 1]:
			var w := rng.randf_range(8, 11)
			_add("tank", c.x + s * 6.6, c.y + rng.randf_range(-5, 5), w, w, rng.randf_range(7, 13))
	elif r < 0.65:
		_add("stack", c.x + 5, c.y - 4, 5, 5, rng.randf_range(28, 46))
		_add("low", c.x - 5, c.y + 3, 8, 12, 6)
	elif r < 0.88:
		_add("low", c.x, c.y, rng.randf_range(12, 20), rng.randf_range(12, 20), rng.randf_range(6, 13))
	else:
		_ruin(c)

func _ice(c: Vector2) -> void:
	var r := rng.randf()
	if rng.randf() < 0.26:
		if rng.randf() < 0.5:                              # a listening post: domes and a hut
			_add("radome", c.x - 5.0, c.y + rng.randf_range(-3, 3), 11.0, 11.0, 9.0)
			_add("low", c.x + 7.0, c.y, 7.0, 10.0, 4.2)
		else:
			_add("hall", c.x, c.y, 18.0, 12.0, 7.0)
		return
	if r < 0.5:
		for i in rng.randi_range(2, 4):
			var w := rng.randf_range(4, 10)
			_add("rock", c.x + rng.randf_range(-9, 9), c.y + rng.randf_range(-9, 9), w, w * rng.randf_range(0.7, 1.2), rng.randf_range(3.5, 13))
	elif r < 0.75:
		_add("low", c.x, c.y, rng.randf_range(12, 18), rng.randf_range(10, 14), rng.randf_range(4, 6))
		_add("low", c.x, c.y, 5, 5, 4, 5.0)
	elif r < 0.9:
		_ruin(c)
	else:
		_add("pylon", c.x, c.y, 2.4, 2.4, 30)

func _foundry(c: Vector2) -> void:
	var r := rng.randf()
	if rng.randf() < 0.24:
		if rng.randf() < 0.5:                              # a spire with four guards
			_add("spire", c.x, c.y, 9.0, 9.0, rng.randf_range(26, 40))
			for s in [-1, 1]:
				for t in [-1, 1]:
					_add("block", c.x + s * 9.6, c.y + t * 9.6, 3.0, 3.0, rng.randf_range(2.5, 6))
		else:
			_add("deck", c.x, c.y, 20.0, 16.0, 9.6)
		return
	if r < 0.45:
		_add("block", c.x, c.y, rng.randf_range(14, 22), rng.randf_range(14, 22), rng.randf_range(10, 30))
	elif r < 0.7:
		for s in [-1, 1]:
			for t in [-1, 1]:
				_add("block", c.x + s * 7.0, c.y + t * 7.0, 5.0, 5.0, rng.randf_range(4, 16))
	elif r < 0.85:
		_add("stack", c.x, c.y, 7, 7, rng.randf_range(24, 40))
	else:
		for i in 3:
			_add("block", c.x, c.y - 8.0 + i * 8.0, 14, 2.2, 3.4)

# ------------------------------------------------ round the city

var _grove: Array = []           # blocks that are a park

## Three ways into the city. They are there in every field (the same dice), and open in the wall when there is one.
func _plan_gates() -> void:
	var e := 1.0 if rng.randf() < 0.5 else -1.0
	var w := 1.0 if rng.randf() < 0.5 else -1.0
	gates = [
		{"id": "gate", "p": Vector3(0, 0, HALF - 7.0), "in": Vector3(0, 0, WALL), "yaw": 0.0},
		{"id": "side", "p": Vector3(e * 108.0, 0, HALF - 7.0), "in": Vector3(e * 108.0, 0, WALL), "yaw": 0.0},
		{"id": "breach", "p": Vector3(w * (HALF - 7.0), 0, 0), "in": Vector3(w * WALL, 0, 0), "yaw": PI * 0.5 * w},
	]

func _free(p: Vector3, r: float) -> bool:
	for g in gates:
		var q := Geometry3D.get_closest_point_to_segment(p, g.p, g.in * 0.9)
		if q.distance_to(p) < r + 7.0:                      # the way from where you stand to the gate
			return false
	return p.distance_to(START) > r + 14.0

## The belt of open land between the last street and the rim: farms, wrecks, heaps, masts.
func _outskirts() -> void:
	for side in 4:
		for i in 13:
			if rng.randf() < 0.16:
				continue
			var u := -HALF + 20.0 + (i + rng.randf_range(0.2, 0.8)) * (HALF * 2.0 - 40.0) / 13.0
			var o := (WALL + 9.0 if walled else TOWN + 13.0) + rng.randf_range(0.0, 12.0 if walled else 16.0)
			var c: Vector2 = [Vector2(u, o), Vector2(u, -o), Vector2(o, u), Vector2(-o, u)][side]
			if absf(u) > o - 6.0 and side > 1:             # the corners only once
				continue
			var long := side < 2                           # what is long lies along the rim
			var k: String = [["house", "house", "mound", "mound", "hulk", "water", "pylon"], ["crate", "hulk", "mound", "house", "silo", "pylon"], ["mound", "mound", "tank", "pylon", "silo", "hulk"], ["rock", "rock", "mound", "house", "radome", "hulk", "pylon"], ["mound", "block", "block", "pylon", "hulk", "tank"]][zone][rng.randi() % [7, 6, 6, 7, 6][zone]]
			var s := Vector3(4, 4, 4)
			match k:
				"house":
					s = Vector3(rng.randf_range(8, 11), rng.randf_range(4.0, 5.2), rng.randf_range(6.5, 8.5))
				"mound":
					s = Vector3(rng.randf_range(10, 20), rng.randf_range(2.6, 6.0), rng.randf_range(7, 11))
				"hulk":
					s = Vector3(rng.randf_range(17, 23), 5.0, 5.4)
				"water":
					s = Vector3(5.6, rng.randf_range(12, 15), 5.6)
				"silo":
					s = Vector3(6.0, rng.randf_range(10, 16), 6.0)
				"pylon":
					s = Vector3(2.4, 21.0, 2.4)
				"crate":
					s = Vector3(12.2, 2.9 * rng.randi_range(1, 2), 2.9)
				"tank":
					s = Vector3(8.5, rng.randf_range(6, 9), 8.5)
				"rock":
					s = Vector3(rng.randf_range(6, 12), rng.randf_range(4, 11), rng.randf_range(6, 10))
				"radome":
					s = Vector3(10, 8, 10)
				"block":
					s = Vector3(rng.randf_range(4, 9), rng.randf_range(3, 9), rng.randf_range(4, 7))
			if not long:
				s = Vector3(s.z, s.y, s.x)
			if not _free(Vector3(c.x, 0, c.y), maxf(s.x, s.z) * 0.5) or maxf(absf(c.x) + s.x * 0.5, absf(c.y) + s.z * 0.5) > HALF - 7.0:
				continue
			_add(k, c.x, c.y, s.x, s.z, s.y)

## The city wall: pieces of 12 m that can be shot down, open at the three ways in and here and there broken.
func _wall_in() -> void:
	for i in boxes.size():                                 # room for it
		var b: Dictionary = boxes[i]
		if maxf(maxf(absf(b.a.x), absf(b.b.x)), maxf(absf(b.a.z), absf(b.b.z))) > WALL - 3.0 and maxf(minf(absf(b.a.x), absf(b.b.x)), minf(absf(b.a.z), absf(b.b.z))) < WALL + 2.0 and b.k != "bridge":
			b["off"] = true
	boxes = boxes.filter(func(b): return not b.has("off"))
	var n := int(WALL * 2.0 / 12.0) + 1
	var long := WALL * 2.0 / n
	for side in 4:
		for i in n:
			var u := -WALL + (i + 0.5) * long
			var p: Vector3 = [Vector3(u, 0, WALL), Vector3(u, 0, -WALL), Vector3(WALL, 0, u), Vector3(-WALL, 0, u)][side]
			var open_ := rng.randf() < (0.10 if side else 0.0)
			for g in gates:
				open_ = open_ or Vector2(p.x - g.in.x, p.z - g.in.z).length() < 6.5
			if open_:
				continue
			_add("rampart", p.x, p.z, long if side < 2 else 2.0, long if side > 1 else 2.0, 5.2)
	for g in gates:                                        # two towers at every way in
		var across := Vector3(1, 0, 0) if g.id != "breach" else Vector3(0, 0, 1)
		for e in [-1, 1]:
			var p: Vector3 = g.in + across * e * 11.0
			if g.id == "gate":
				_add("block", p.x, p.z, 4.6, 4.6, 8.4)

# ------------------------------------------------ who is where

static func cell_of(x: float, z: float) -> int:
	return clampi(int((x + HALF) / CELL), 0, N - 1) + clampi(int((z + HALF) / CELL), 0, N - 1) * N

static func middle_of(c: int) -> Vector3:
	return Vector3((c % N + 0.5) * CELL - HALF, 0, (c / N + 0.5) * CELL - HALF)

func _index() -> void:
	_in.resize(N * N)
	_shut.resize(N * N)
	flow.resize(N * N)
	for i in N * N:
		_in[i] = PackedInt32Array()
	_any.resize(N * N)
	_blank.resize(N * N)
	_lim.clear()
	for i in boxes.size():
		_put(i)
	_judge_all()
	_next.resize(N * N)
	flow = _blank.duplicate()
	_post_at.clear()
	for i in posts.size():
		var c := cell_of(posts[i].p.x, posts[i].p.z)
		if not _post_at.has(c):
			_post_at[c] = []
		_post_at[c].append(i)

func _cells(b: Dictionary, more: float) -> Array:
	var out := []
	for z in range(maxi(0, int((b.a.z - more + HALF) / CELL)), mini(N - 1, int((b.b.z + more + HALF) / CELL)) + 1):
		for x in range(maxi(0, int((b.a.x - more + HALF) / CELL)), mini(N - 1, int((b.b.x + more + HALF) / CELL)) + 1):
			out.append(z * N + x)
	return out

func _put(i: int) -> void:
	var b: Dictionary = boxes[i]
	_lim.append_array(PackedFloat32Array([b.a.x, b.a.y, b.a.z, b.b.x, b.b.y, b.b.z]))
	for c in _cells(b, 0.0):
		_in[c].append(i)

## The same as _judge() for every square, box by box: that is many times quicker for a whole field.
func _judge_all() -> void:
	_shut.fill(0)
	var over := {}
	for b in boxes:
		var bridge: bool = b.k == "bridge"
		if not bridge and b.a.y > 5.0:
			continue
		var m := 1.4 if not bridge else -1.0
		var x0 := maxi(0, ceili((b.a.x - m + HALF) / CELL - 0.5))
		var x1 := mini(N - 1, floori((b.b.x + m + HALF) / CELL - 0.5))
		var z0 := maxi(0, ceili((b.a.z - 1.4 + HALF) / CELL - 0.5))
		var z1 := mini(N - 1, floori((b.b.z + 1.4 + HALF) / CELL - 0.5))
		for z in range(z0, z1 + 1):
			for x in range(x0, x1 + 1):
				if bridge:
					over[z * N + x] = true
				else:
					_shut[z * N + x] = 1
	for i in N:
		_shut[i] = 1
		_shut[i + N * (N - 1)] = 1
		_shut[i * N] = 1
		_shut[i * N + N - 1] = 1
	for z in N:
		if absf((z + 0.5) * CELL - HALF - canal) < BANK + 1.4:
			for x in N:
				if not over.has(z * N + x):
					_shut[z * N + x] = 1
	_blank.fill(99999)
	for c in N * N:
		if _shut[c] == 1:
			_blank[c] = SHUT
		if not _in[c].is_empty():
			_any[c] = 1

## Can a robot walk on square c?
func _judge(c: int) -> void:
	var x := c % N
	var z := c / N
	var m := middle_of(c)
	var shut := x == 0 or z == 0 or x == N - 1 or z == N - 1
	var over := false                                 # a bridge
	if not shut:
		for oz in [-1, 0, 1]:
			for ox in [-1, 0, 1]:
				for i in _in[c + ox + oz * N]:
					var b: Dictionary = boxes[i]
					var on: bool = m.x > b.a.x - 1.4 and m.x < b.b.x + 1.4 and m.z > b.a.z - 1.4 and m.z < b.b.z + 1.4
					if b.k == "bridge":
						over = over or on and m.x > b.a.x + 1.0 and m.x < b.b.x - 1.0
					elif on and b.a.y <= 5.0:
						shut = true
	if not shut and absf(m.z - canal) < BANK + 1.4 and not over:
		shut = true
	_shut[c] = 1 if shut else 0
	_any[c] = 0 if _in[c].is_empty() else 1
	_blank[c] = SHUT if shut else 99999

## Box i is not there any more.
func _take(i: int) -> void:
	var b: Dictionary = boxes[i]
	b.gone = true
	for c in _cells(b, 0.0):
		var l: PackedInt32Array = _in[c]
		var at := l.find(i)
		if at >= 0:
			l.remove_at(at)
			_in[c] = l
	for c in _cells(b, 6.0):
		_judge(c)

func _new(a: Vector3, b: Vector3, k: String, s: int) -> int:
	boxes.append({"a": a, "b": b, "k": k, "s": s, "hp": 1e9, "max": 1e9, "gone": false})
	_put(boxes.size() - 1)
	for c in _cells(boxes[-1], 6.0):
		_judge(c)
	return boxes.size() - 1

## The way a house falls: along x or z, whichever the push is closer to.
static func lean(d: Vector3) -> Vector3:
	return Vector3(signf(d.x), 0, 0) if absf(d.x) > absf(d.z) else Vector3(0, 0, signf(d.z) if d.z != 0.0 else 1.0)

## What lies there when box i has fallen towards d (one of the four ways): {a, b} of the long heap, or {} when it sinks into itself.
func heap_of(i: int, d: Vector3) -> Dictionary:
	var b: Dictionary = boxes[i]
	var s: Vector3 = b.b - b.a
	if s.y < 9.0 or b.k in ["bridge", "beam", "rock", "pillar", "leg", "canopy", "radome", "mound"] or b.a.y > 2.0:
		return {}
	var long := minf(s.y * 0.72, 26.0)
	var a := Vector3(b.a.x, 0, b.a.z)
	var c := Vector3(b.b.x, 1.7, b.b.z)
	if d.x > 0.0:
		a.x = b.b.x
		c.x = b.b.x + long
	elif d.x < 0.0:
		c.x = b.a.x
		a.x = b.a.x - long
	elif d.z > 0.0:
		a.z = b.b.z
		c.z = b.b.z + long
	else:
		c.z = b.a.z
		a.z = b.a.z - long
	if d.x != 0.0:                                    # a little narrower than the house
		a.z += s.z * 0.12
		c.z -= s.z * 0.12
	else:
		a.x += s.x * 0.12
		c.x -= s.x * 0.12
	var m := HALF - 8.0
	a.x = clampf(a.x, -m, m)
	a.z = clampf(a.z, -m, m)
	c.x = clampf(c.x, -m, m)
	c.z = clampf(c.z, -m, m)
	if absf(canal) < HALF and a.z < canal + BANK + 1.0 and c.z > canal - BANK - 1.0:      # it stops at the water
		if (b.a.z + b.b.z) * 0.5 < canal:
			c.z = minf(c.z, canal - BANK - 1.0)
		else:
			a.z = maxf(a.z, canal + BANK + 1.0)
	return {"a": a, "b": c} if c.x - a.x > 1.5 and c.z - a.z > 1.5 else {}

## Box i comes down towards d; the new boxes that lie there instead.
func topple(i: int, d: Vector3) -> Array:
	var b: Dictionary = boxes[i]
	if b.gone:
		return []
	fell.append(["b", i, int(d.x), int(d.z)])
	var heap := heap_of(i, d)
	_take(i)
	var out := []
	if b.k == "road":                                       # the slab lies in the street, broken in two
		out.append(_new(Vector3(b.a.x + 0.8, 0, b.a.z + 0.6), Vector3(b.a.x + 8.2, 1.2, b.b.z - 0.6), "rubble", int(b.s)))
		out.append(_new(Vector3(b.b.x - 7.6, 0, b.a.z + 0.2), Vector3(b.b.x - 0.6, 1.6, b.b.z - 1.0), "rubble", int(b.s) + 3))
		return out
	if b.k in ["bridge", "pillar", "leg", "rampart"] or b.a.y > 2.0:
		return out
	var s: Vector3 = b.b - b.a
	if s.y > 3.0 and s.x > 2.5 and s.z > 2.5:              # the stump
		var low := 1.5 if s.y < 9.0 else 2.3
		out.append(_new(Vector3(b.a.x + s.x * 0.06, 0, b.a.z + s.z * 0.06), Vector3(b.b.x - s.x * 0.06, low, b.b.z - s.z * 0.06), "rubble", int(b.s)))
	if not heap.is_empty():
		out.append(_new(heap.a, heap.b, "rubble", int(b.s) + 7))
	return out

## Post i falls towards d (any way); it lies as a log along x or z.
func fell_post(i: int, d: Vector3) -> int:
	var p: Dictionary = posts[i]
	if p.down:
		return -1
	p.down = true
	p["d"] = lean(d)
	fell.append(["p", i, int(signf(d.x)) if absf(d.x) > absf(d.z) else 0, int(signf(d.z)) if absf(d.x) <= absf(d.z) else 0])
	var way_ := lean(d)
	var to: Vector3 = p.p + way_ * float(p.h)
	var a := Vector3(minf(p.p.x, to.x), 0, minf(p.p.z, to.z)) - Vector3(absf(way_.z), 0, absf(way_.x)) * 0.45
	var b := Vector3(maxf(p.p.x, to.x), 0.62, maxf(p.p.z, to.z)) + Vector3(absf(way_.z), 0, absf(way_.x)) * 0.45
	if in_canal(to.x, to.z) or absf(to.x) > HALF - 6.0 or absf(to.z) > HALF - 6.0:
		return -1
	return _new(a, b, "log", i)

## The post a point is in, or -1.
func post_at(p: Vector3, r: float = 0.55) -> int:
	if p.y > 10.5 or absf(p.x) >= HALF or absf(p.z) >= HALF:
		return -1
	var c := cell_of(p.x, p.z)
	if not _post_at.has(c):
		return -1
	for i in _post_at[c]:
		var q: Dictionary = posts[i]
		if not q.down and p.y < q.h and Vector2(p.x - q.p.x, p.z - q.p.z).length() < r:
			return i
	return -1

## A saved fight: everything that had come down, once more.
func again(list: Array) -> void:
	for f in list:
		if not (f is Array) or f.size() < 4:
			continue
		var d := Vector3(float(f[2]), 0, float(f[3]))
		if str(f[0]) == "b" and int(f[1]) >= 0 and int(f[1]) < boxes.size():
			topple(int(f[1]), d)
		elif str(f[0]) == "p" and int(f[1]) >= 0 and int(f[1]) < posts.size():
			fell_post(int(f[1]), d)

## Boxes within r of p: [number, distance].
func near(p: Vector3, r: float) -> Array:
	var out := []
	var done := {}
	for c in _cells({"a": p, "b": p}, r):
		for i in _in[c]:
			if done.has(i):
				continue
			done[i] = true
			var b: Dictionary = boxes[i]
			var q := p.clamp(b.a, b.b)
			var d := q.distance_to(p)
			if d < r:
				out.append([i, d])
	return out

## Keeps something that walks out of the canal, except on a bridge.
func dry(was: Vector3, p: Vector3) -> Vector3:
	if absf(p.z - canal) >= BANK + 0.4 or floor_at(p.x, p.z, 0.5) > 0.0:
		return p
	if absf(was.z - canal) >= BANK + 0.4:
		p.z = canal + signf(was.z - canal) * (BANK + 0.4)
	elif floor_at(was.x, was.z, 0.5) > 0.0:          # on a bridge: not over its side
		p.x = was.x
	return p

func open_at(x: float, z: float) -> bool:
	return _shut[cell_of(x, z)] == 0

## The box this point is inside of, or -1.
func solid_at(p: Vector3) -> int:
	if absf(p.x) >= HALF or absf(p.z) >= HALF:
		return -1
	var c := cell_of(p.x, p.z)
	if _any[c] == 0:
		return -1
	for i in _in[c]:
		var k: int = i * 6
		if p.y < _lim[k + 4] and p.y > _lim[k + 1] and p.x > _lim[k] and p.x < _lim[k + 3] and p.z > _lim[k + 2] and p.z < _lim[k + 5]:
			return i
	return -1

## The highest thing to stand on under feet at height y.
func floor_at(x: float, z: float, y: float) -> float:
	var top := DEEP if absf(z - canal) < BANK and absf(x) < HALF else 0.0
	for i in _in[cell_of(x, z)]:
		var b: Dictionary = boxes[i]
		if b.b.y <= y + STEP and b.b.y > top and x > b.a.x and x < b.b.x and z > b.a.z and z < b.b.z:
			top = b.b.y
	return top

## Pushes a round body (radius r, height h) out of the walls and back from the rim.
func push_out(p: Vector3, r: float, h: float) -> Vector3:
	for turn in 2:
		for z in range(maxi(0, int((p.z - r + HALF) / CELL)), mini(N - 1, int((p.z + r + HALF) / CELL)) + 1):
			for x in range(maxi(0, int((p.x - r + HALF) / CELL)), mini(N - 1, int((p.x + r + HALF) / CELL)) + 1):
				for i in _in[z * N + x]:
					var b: Dictionary = boxes[i]
					if b.b.y <= p.y + STEP or b.a.y >= p.y + h:
						continue
					var nx := clampf(p.x, b.a.x, b.b.x)
					var nz := clampf(p.z, b.a.z, b.b.z)
					var dx := p.x - nx
					var dz := p.z - nz
					var d2 := dx * dx + dz * dz
					if d2 >= r * r:
						continue
					if d2 > 0.0001:
						var d := sqrt(d2)
						p.x = nx + dx / d * r
						p.z = nz + dz / d * r
					else:                             # its middle is inside: out by the nearest side
						var out := [p.x - b.a.x, b.b.x - p.x, p.z - b.a.z, b.b.z - p.z]
						var k := out.find(out.min())
						if k == 0:
							p.x = b.a.x - r
						elif k == 1:
							p.x = b.b.x + r
						elif k == 2:
							p.z = b.a.z - r
						else:
							p.z = b.b.z + r
	var m := HALF - 5.0
	p.x = clampf(p.x, -m, m)
	p.z = clampf(p.z, -m, m)
	return p

## How far a ray gets (metres along d, a unit vector) before a wall or the ground; `reach` when nothing stops it.
## Walks from square to square and only looks at the boxes standing there.
func ray(o: Vector3, d: Vector3, reach: float) -> float:
	var best := reach
	if d.y < -0.0001:
		best = minf(best, -o.y / d.y)
	var dx := d.x if absf(d.x) > 1e-6 else 1e-6
	var dy := d.y if absf(d.y) > 1e-6 else 1e-6
	var dz := d.z if absf(d.z) > 1e-6 else 1e-6
	var ix := 1.0 / dx
	var iy := 1.0 / dy
	var iz := 1.0 / dz
	var t := 0.0
	if absf(o.x) >= HALF or absf(o.z) >= HALF:       # comes from outside: up to the rim first
		var hx := (-signf(dx) * HALF - o.x) * ix if absf(o.x) >= HALF else 0.0
		var hz := (-signf(dz) * HALF - o.z) * iz if absf(o.z) >= HALF else 0.0
		t = maxf(hx, hz) + 0.001
		if t < 0.0 or t > best:
			return best
	var cx := int(floorf((o.x + d.x * t + HALF) / CELL))
	var cz := int(floorf((o.z + d.z * t + HALF) / CELL))
	var sx := 1 if dx > 0.0 else -1
	var sz := 1 if dz > 0.0 else -1
	var nx := ((cx + (1 if sx > 0 else 0)) * CELL - HALF - o.x) * ix
	var nz := ((cz + (1 if sz > 0 else 0)) * CELL - HALF - o.z) * iz
	var gx := absf(CELL * ix)
	var gz := absf(CELL * iz)
	while t < best and cx >= 0 and cz >= 0 and cx < N and cz < N:
		var c := cz * N + cx
		if _any[c] == 1:
			for i in _in[c]:
				var k: int = i * 6
				var x1 := (_lim[k] - o.x) * ix
				var x2 := (_lim[k + 3] - o.x) * ix
				var z1 := (_lim[k + 2] - o.z) * iz
				var z2 := (_lim[k + 5] - o.z) * iz
				var lo := maxf(minf(x1, x2), minf(z1, z2))
				var hi := minf(maxf(x1, x2), maxf(z1, z2))
				if hi < 0.0 or lo > hi or lo > best:
					continue
				var y1 := (_lim[k + 1] - o.y) * iy
				var y2 := (_lim[k + 4] - o.y) * iy
				lo = maxf(lo, minf(y1, y2))
				hi = minf(hi, maxf(y1, y2))
				if hi >= maxf(lo, 0.0) and lo < best and lo > 0.0:
					best = lo
		if nx < nz:
			t = nx
			nx += gx
			cx += sx
		else:
			t = nz
			nz += gz
			cz += sz
	return best

func sees(from: Vector3, to: Vector3) -> bool:
	var d := to - from
	var l := d.length()
	return l < 0.1 or ray(from, d / l, l) > l - 0.3

## Steps from every square to p, over open ground: all at once.
func aim_flow(p: Vector3) -> void:
	_next.fill(0)                                     # throws away a half-made one
	_q.clear()
	flow_step(p, N * N)

## The square p stands in; right against a wall (a shut square) the nearest open one on the same side, or the way there
## would lead to the other side of a thin wall.
func _doorstep(p: Vector3) -> int:
	var c := cell_of(p.x, p.z)
	if _shut[c] == 0:
		return c
	var best := 99.0
	var to := c
	for oz in range(-2, 3):
		for ox in range(-2, 3):
			var o: int = c + ox + oz * N
			if c % N + ox < 0 or c % N + ox >= N or o < 0 or o >= N * N or _shut[o] == 1:
				continue
			var m := middle_of(o)
			var d := Vector2(m.x - p.x, m.z - p.z).length()
			if d < best and sees(p + Vector3(0, 1.5, 0), m + Vector3(0, 1.5, 0)):
				best = d
				to = o
	return to

## The same, a few squares at a time (the rules call it every step); the new way counts when it is complete.
func flow_step(p: Vector3, some: int) -> void:
	if _q.is_empty():
		_next = _blank.duplicate()
		_i = 0
		var s := _doorstep(p)
		_next[s] = 0
		_q.append(s)
	var end := _i + some
	while _i < _q.size() and _i < end:
		var c := _q[_i]
		_i += 1
		var n := _next[c] + 1
		# the rim is shut, so no square here has a neighbour outside the map
		if _next[c - 1] == 99999:
			_next[c - 1] = n
			_q.append(c - 1)
		if _next[c + 1] == 99999:
			_next[c + 1] = n
			_q.append(c + 1)
		if _next[c - N] == 99999:
			_next[c - N] = n
			_q.append(c - N)
		if _next[c + N] == 99999:
			_next[c + N] = n
			_q.append(c + N)
	if _i >= _q.size():
		flow = _next
		_q.clear()

## The way to go from p, along the flow (zero when there is none).
func way(p: Vector3) -> Vector3:
	var c := cell_of(p.x, p.z)
	var best := flow[c] if _shut[c] == 0 else 99998
	var to := -1
	var x := c % N
	for oz in [-1, 0, 1]:
		for ox in [-1, 0, 1]:
			if (ox == 0 and oz == 0) or x + ox < 0 or x + ox >= N:
				continue
			var o: int = c + ox + oz * N
			if o < 0 or o >= N * N or flow[o] >= best:
				continue
			if ox != 0 and oz != 0 and (_shut[c + ox] == 1 or _shut[c + oz * N] == 1):
				continue                              # never across the corner of a wall
			best = flow[o]
			to = o
	if to < 0:
		return Vector3.ZERO
	var d := middle_of(to) - p
	d.y = 0.0
	return d.normalized()

## An open square about `far` metres from p, seen or not.
var limit := HALF - 12.0           # how far out open_spot() may look: the city only, when a mission begins at its wall
func open_spot(p: Vector3, near: float, far: float, r: RandomNumberGenerator) -> Vector3:
	var best := Vector3.ZERO
	for i in 60:
		var a := r.randf() * TAU
		var d := r.randf_range(near, far)
		var q := Vector3(p.x + cos(a) * d, 0, p.z + sin(a) * d)
		if absf(q.x) > limit or absf(q.z) > limit or not open_at(q.x, q.z):
			continue
		var c := cell_of(q.x, q.z)
		q = middle_of(c)                              # the middle of a square: never half inside a wall
		if flow[c] < 9999:
			return q
		best = q
	if best == Vector3.ZERO and not open_at(0, 0):       # nothing by chance: the first open square there is
		for c in N * N:
			if _shut[c] == 0 and flow[c] < 9999 and absf(middle_of(c).x) <= limit and absf(middle_of(c).z) <= limit and middle_of(c).distance_to(p) < far + 20.0:
				return middle_of(c)
	return best
