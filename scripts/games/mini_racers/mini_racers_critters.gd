extends Node3D

## Mini Racers: the cat, the dog, the spider, the insects and whatever rolls or drives across, as you see them.
## Where each one is at race clock T comes from mini_racers_beasts.gd (the same functions the rules use), so what you see is
## what hits you. Shapes: parts.bin (sculpted), the dog is Quaternius' Shiba Inu (CC0), the vacuum is built here.

const Beasts = preload("res://scripts/games/mini_racers/mini_racers_beasts.gd")
const Parts = preload("res://scripts/games/mini_racers/mini_racers_parts.gd")
const Looks = preload("res://scripts/games/mini_racers/mini_racers_looks.gd")
const Tracks = preload("res://scripts/games/mini_racers/mini_racers_tracks.gd")
const Hunter = preload("res://scripts/games/mini_racers/mini_racers_hunter.gd")
const DOG := "res://games/mini_racers/models/dog.glb"

const FLOOR_Y := -0.14
const SHOULDER := Vector3(3.6, 16.0, -5.0)     # the cat's raised paw hangs here
const NECK := Vector3(0, 21.0, -2.4)
const PAW := 15.9
const CAT_K := 0.92             # it sits about 65 cm high: a big tom, and smaller than any chair
const DOG_K := 10.4            # the model's units -> ours (its paws stand where Beasts.DOG_PAWS says)
const DOG_STRIDE := 27.0       # units it walks in one round of its steps
const COATS := [               # MAIN, SECOND, A (stripes), eyes C
	[Color("e08a3c"), Color("fbeedd"), Color("b86020"), Color("a8d24a")], [Color("7d8490"), Color("f2f2ee"), Color("4f5560"), Color("e8b83a")],
	[Color("2c2c34"), Color("f4f4f0"), Color("23232a"), Color("b8e04a")], [Color("d9c3a0"), Color("fff6e6"), Color("8a6a4a"), Color("6fb8e8")]]

var w
var all: Array = []            # [{b, node, ...}]
var hunter = null              # the cat that runs behind the field

func build(world) -> void:
	w = world
	for b in w.engine.beasts:
		var e := {"b": b, "node": Node3D.new()}
		add_child(e.node)
		match str(b.kind):
			"cat": _cat(e)
			"dog": _dog(e)
			"spider": _spider(e)
			"ants": _ants(e)
			"roller": _roller(e)
			"train": _train(e)
			"vacuum": _vacuum(e)
			"drip": _drip(e)
			"slug": _slug(e)
			"mantis": _mantis(e)
			_: _walker(e)
		all.append(e)
	if w.engine.hunter.on:
		hunter = Hunter.new()
		add_child(hunter)
		hunter.build(w)

## Somebody has been eaten: what flies about.
func crumbs(who: int) -> void:
	if hunter != null:
		hunter.crumbs(who)

func update(dt: float) -> void:
	var T: float = w.engine.t
	if hunter != null:
		hunter.update(dt)
	for e in all:
		match str(e.b.kind):
			"cat": _cat_at(e, T, dt)
			"dog": _dog_at(e, T, dt)
			"spider": _spider_at(e, T, dt)
			"ants": _ants_at(e, T)
			"roller": _roller_at(e, T)
			"train": _train_at(e, T)
			"vacuum": _vacuum_at(e, T)
			"drip": _drip_at(e, T)
			"slug": _slug_at(e, T)
			"mantis": _mantis_at(e, T, dt)
			_: _walker_at(e, T)

func _part(name: String, cols: Dictionary = {}, finish: Array = Parts.SHELL, parent: Node = null, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Parts.mesh(name, cols, finish)
	mi.material_override = w.car_mat
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if parent != null:
		parent.add_child(mi)
	return mi

static func _v3(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)

## Turns a node whose front is -z to look along `d`.
static func _face(d: Vector2) -> float:
	return atan2(-d.x, -d.y)

## The floor under a spot of the world.
func _floor(p: Vector2) -> float:
	return Tracks.floor_at(w.track, p.x, p.y)

## How high something walks that crosses the road at x (units right of its middle): on the road, over its lips, and beside it
## on the floor if that is near.
func _walks(b: Dictionary, p: Vector2, x: float) -> float:
	var out := smoothstep(float(b.half) + 1.0, float(b.half) + 5.0, absf(x))
	return lerpf(float(b.y) + Beasts._over(b, x), _floor(p), out if float(b.y) - _floor(p) < 2.5 else 0.0)

## What a fruit lies on, or the mantis stands on, where the road is high up: a dish on a post, clipped to the track.
func _perch(b: Dictionary, d: float, r: float, y: float) -> void:
	var p := Beasts.on_road(b, d, 0.0)
	if y - _floor(p) >= 1.2:
		w.road.dish(_v3(p, y), y, r)

# ---------- the cat ----------

## Where it sits: {"at" (the middle of its body on the floor), "size", "front" (Vector2: it looks this way)}.
static func cat_seat(b: Dictionary) -> Dictionary:
	var out: Vector2 = (b.right as Vector2) * float(b.side)
	return {"at": (b.pos as Vector2) + out * float(b.sit), "size": CAT_K, "front": -out}

func _cat(e: Dictionary) -> void:
	var b: Dictionary = e.b
	var s := cat_seat(b)
	var c: Array = COATS[(int(w.track.index) + int(b.id)) % COATS.size()]
	var cols := {0: c[0], 1: c[1], 11: c[2], 13: c[3]}
	if w.skull():
		cols = {0: Color("1c1624"), 1: Color("39ff14"), 11: Color("0e0a14"), 13: Color("39ff14")}
	var node: Node3D = e.node
	node.position = _v3(s.at, _floor(s.at) + FLOOR_Y)
	node.rotation.y = _face(s.front)
	node.scale = Vector3.ONE * float(s.size)
	_part("cat_body", cols, Parts.FUR, node)
	e["head"] = _part("cat_head", cols, Parts.FUR, node)
	e.head.position = NECK
	e["paw"] = _part("cat_paw", cols, Parts.FUR, node)
	e["tail"] = []
	var from: Node3D = node
	for k in 6:
		var link := Node3D.new()
		link.position = Vector3(5.0, 1.8, 13.0) if k == 0 else Vector3(0, 0, 4.3)
		from.add_child(link)
		var m := _part("cat_tail", cols, Parts.FUR, link)
		m.scale = Vector3.ONE * (1.0 - 0.05 * k)
		e.tail.append(link)
		from = link
	e["mark"] = w.spot(Vector2(13.0, 13.0), Color(0.02, 0.0, 0.05, 0.0), false, self)
	var rs: SurfaceTool = w.new_st()
	w.ring(rs, Transform3D(Basis.from_scale(Vector3(1, 0.1, 1)), Vector3.ZERO), Beasts.CAT_R, 0.16, Color("ff4a2a"), 40, 4)
	e["ring"] = w.mesh_of(rs, w.glow_mat, self)
	e.ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	e["yaw"] = 0.0
	e["pitch"] = 0.0
	e["size"] = s.size

func _cat_at(e: Dictionary, T: float, dt: float) -> void:
	var b: Dictionary = e.b
	var c := Beasts.cat(b, T)
	var node: Node3D = e.node
	var strike := _v3(c.at, float(b.y) + 0.4)
	# the paw: standing, lifted beside its cheek, or down on the road
	var to: Vector3 = SHOULDER + Vector3(0, -PAW, 0)
	var high := SHOULDER + Vector3(2.0, 5.5, -10.5)
	var hit: Vector3 = node.global_transform.affine_inverse() * strike if node.is_inside_tree() else to
	to = to.lerp(high, float(c.up)).lerp(hit, float(c.hit))
	var d := to - SHOULDER
	var long := maxf(d.length(), 5.0)
	var down := -d.normalized()             # the paw hangs along -y
	var side := down.cross(Vector3.BACK)
	side = side.normalized() if side.length() > 0.05 else Vector3.RIGHT
	e.paw.transform = Transform3D(Basis(side, down * (long / PAW), side.cross(down).normalized()), SHOULDER)
	# it watches whoever comes, or its own paw
	var look := strike
	if not w.cams.is_empty() and float(c.up) < 0.3 and float(c.hit) < 0.3:
		look = w.cams[0].cam.global_position
	var rel: Vector3 = node.global_transform.affine_inverse() * look - NECK if node.is_inside_tree() else Vector3.FORWARD
	var yaw := clampf(atan2(-rel.x, -rel.z), -1.15, 1.15)
	var pitch := clampf(atan2(rel.y, Vector2(rel.x, rel.z).length()), -0.75, 0.3)
	e.yaw = lerp_angle(float(e.yaw), yaw, clampf(dt * 5.0, 0.0, 1.0))
	e.pitch = lerpf(float(e.pitch), pitch, clampf(dt * 5.0, 0.0, 1.0))
	e.head.rotation = Vector3(float(e.pitch), float(e.yaw), 0.05 * sin(w.clock * 1.3))
	for k in e.tail.size():
		e.tail[k].rotation = Vector3(0.05 if k < 4 else 0.2 + 0.2 * sin(w.clock * 2.6 + k), 0.36 * sin(w.clock * 1.7 - k * 0.7) + (0.6 if k == 0 else -0.12), 0)
	# where it will come down
	var warn := float(c.warn)
	e.mark.visible = warn > 0.01
	e.ring.visible = warn > 0.01 and float(c.hit) < 0.6
	if warn > 0.01:
		e.mark.position = strike - Vector3(0, 0.32, 0)
		e.mark.scale = Vector3.ONE * lerpf(0.5, 1.0, warn)
		(e.mark.material_override as StandardMaterial3D).albedo_color.a = 0.75 * warn
		e.ring.position = strike - Vector3(0, 0.3, 0)
		e.ring.scale = Vector3.ONE * (lerpf(1.7, 1.0, warn) + 0.03 * sin(w.clock * 20.0))
	if bool(c.live) and not bool(e.get("was", false)) and not w.cams.is_empty():
		var far: float = w.cams[0].cam.global_position.distance_to(strike)
		w.shake = maxf(w.shake, clampf(1.0 - far / 60.0, 0.0, 1.0))
	e["was"] = c.live

# ---------- the dog ----------

func _dog(e: Dictionary) -> void:
	var scene = load(DOG) if ResourceLoader.exists(DOG) else null
	if scene == null:
		return
	var m: Node3D = scene.instantiate()
	m.scale = Vector3.ONE * DOG_K
	m.rotation.y = PI                       # it was made looking at +z
	e.node.add_child(m)
	e["anim"] = m.find_child("AnimationPlayer", true, false)
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var mat = mi.mesh.surface_get_material(s)
			if mat is StandardMaterial3D:
				var c: StandardMaterial3D = mat.duplicate()
				c.roughness = 1.0
				c.metallic_specular = 0.05
				c.metallic = 0.0
				if w.skull():
					c.albedo_color = Color("39ff14") if "Eyes" in str(mat.resource_name) else (c.albedo_color as Color).darkened(0.55).lerp(Color("3a1a5a"), 0.4)
				mi.set_surface_override_material(s, c)
	if e.anim != null:
		for name in ["Walk", "Idle_2_HeadLow", "Idle"]:
			if e.anim.has_animation(name):
				e.anim.get_animation(name).loop_mode = Animation.LOOP_LINEAR
	e["soles"] = []
	for k in 4:
		e.soles.append(w.spot(Vector2(6.0, 7.0), Color(0, 0, 0, 0.45), false, self))
	e["under"] = w.spot(Vector2(24.0, 40.0), Color(0, 0, 0, 0.32), false, self)
	e["face"] = 0.0

func _dog_at(e: Dictionary, T: float, dt: float) -> void:
	if not e.has("anim"):
		return
	var b: Dictionary = e.b
	var d := Beasts.dog(b, T)
	var f: Vector2 = (b.right as Vector2) * float(d.way)
	var node: Node3D = e.node
	var high := _walks(b, d.at, d.x)
	node.position = _v3(d.at, high + FLOOR_Y + (0.16 * absf(sin(float(d.step) * TAU / DOG_STRIDE)) if d.go else 0.0))
	# when it has come across it turns round, and stays there
	var turned := clampf((Beasts.age(b, T) - absf(float(b.b) - float(b.a)) / Beasts.DOG_SPEED - 0.5) / 1.1, 0.0, 1.0) if d.there else 0.0
	node.rotation.y = _face(f) + PI * smoothstep(0.0, 1.0, turned)
	if e.anim != null:
		var a: AnimationPlayer = e.anim
		var name := "Walk" if bool(d.go) else "Idle_2_HeadLow"
		if not a.has_animation(name):
			name = "Idle"
		if a.current_animation != name:
			a.play(name, 0.35)
			a.speed_scale = 0.0 if name == "Walk" else 1.0
		if name == "Walk":
			a.seek(fposmod(float(d.step) / DOG_STRIDE, 1.0) * a.current_animation_length, true)
	var s := Vector2(-f.y, f.x)
	for k in 4:
		var q: Vector2 = Beasts.DOG_PAWS[k]
		var p: Vector2 = d.at + s * q.x + f * q.y
		e.soles[k].position = _v3(p, high + 0.05)
		e.soles[k].rotation.y = node.rotation.y
	e.under.position = _v3(d.at, high + 0.04)
	e.under.rotation.y = node.rotation.y

# ---------- the spider ----------

# (sculpted in tools/mini_racers_models.py; as wide as the road is, and every leg has three links)
const SPIDER_K := 0.96         # its legs span the road, and no more
const BRISTLE := [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.38, 0.19, 0.03, 0.67, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]
const HIPS := [Vector3(1.55, 0.1, -2.9), Vector3(1.95, 0.1, -1.9), Vector3(2.0, 0.1, -0.8), Vector3(1.65, 0.1, 0.2)]
const FEET := [Vector3(5.0, 0, -10.6), Vector3(9.4, 0, -5.2), Vector3(9.6, 0, 2.2), Vector3(6.2, 0, 9.6)]
const LINKS := ["spider_leg_a", "spider_leg_b", "spider_leg_c"]
const LEG := 18.5             # its links together

func _spider(e: Dictionary) -> void:
	var cols := {} if not w.skull() else {0: Color("15101c"), 1: Color("2fd61a"), 9: Color("39ff14"), 12: Color("3a5a34"), 6: Color("d4ff4a")}
	var node: Node3D = e.node
	node.scale = Vector3.ONE * SPIDER_K
	e["body"] = Node3D.new()
	node.add_child(e.body)
	_part("spider_body", cols, BRISTLE, e.body)
	e["back"] = _part("spider_back", cols, BRISTLE, e.body)
	e.back.position = Vector3(0, 0.35, 1.0)
	e["jaws"] = []
	for sx: float in [-1.0, 1.0]:
		var j := _part("spider_jaw", cols, BRISTLE, e.body)
		j.position = Vector3(0.62 * sx, 0.35, -3.75)
		j.scale.x = sx
		e.jaws.append(j)
	e["legs"] = []
	for k in 8:
		e.legs.append(LINKS.map(func(l): return _part(l, cols, BRISTLE, node)))
	e["palps"] = []
	for k in 2:
		e.palps.append(["spider_leg_b", "spider_leg_c"].map(func(l): return _part(l, cols, BRISTLE, node, false)))
	e["steps"] = []            # per leg: where the foot stands (world), where it steps to, how far that step is
	var st: SurfaceTool = w.new_st()
	w.cyl(st, w.at(0, 0, 0), 0.07, 0.07, 70.0, Color("e8ecf4"), 5)
	e["thread"] = w.mesh_of(st, w.lit_mat, node)
	e.thread.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	e["mark"] = w.spot(Vector2(34.0, 34.0), Color(0, 0, 0, 0.72), false, self)
	node.visible = false
	e.mark.visible = false

func _spider_at(e: Dictionary, T: float, dt: float) -> void:
	var b: Dictionary = e.b
	var s := Beasts.spider(b, T)
	var node: Node3D = e.node
	node.visible = not s.is_empty()
	e.mark.visible = node.visible
	if s.is_empty():
		e.steps.clear()
		return
	var road := float(b.y)
	node.position = _v3(s.at, road + float(s.y))
	node.rotation.y = _face(-(b.dir as Vector2)) + float(s.turn)          # face to face with whoever comes
	e.mark.position = _v3(s.at, road + 0.05)
	e.mark.scale = Vector3.ONE * clampf(1.15 - float(s.y) * 0.02, 0.35, 1.15)
	var leg := float(s.leg)
	var age := float(s.age)
	var down: bool = float(s.y) < 2.0
	var rear := smoothstep(0.62, 0.80, age) * (1.0 - smoothstep(1.45, 1.7, age))       # it throws up its front legs at you
	var twitch: float = sin(w.clock * 31.0) * sin(w.clock * 7.3)
	var up := lerpf(2.9, 2.2, float(s.dash)) + 0.10 * twitch + rear * 0.9
	e.body.position = Vector3(0, up, 0)
	e.body.rotation = Vector3(0.20 * rear + 0.03 * twitch, 0, 0.03 * sin(w.clock * 9.0))
	e.back.rotation = Vector3(-0.16 - 0.34 * rear + 0.05 * sin(w.clock * 11.0), 0.05 * sin(w.clock * 6.0), 0)
	e.back.scale = Vector3.ONE * (1.0 + 0.025 * sin(w.clock * 8.0))
	for i in 2:            # the jaws part, the fangs swing out
		var sx := -1.0 if i == 0 else 1.0
		var gape := clampf(rear + 0.35 * maxf(0.0, sin(w.clock * 12.0)), 0.0, 1.0)
		e.jaws[i].rotation = Vector3(0.95 * gape, 0, sx * 0.42 * gape)
	e.thread.position = Vector3(0, up + 2.6, 6.0)
	e.thread.visible = not down or age > Beasts.SPIDER_DROP + Beasts.SPIDER_STAY
	if e.steps.size() != 8 or not down:
		e.steps = []
		for k in 8:
			e.steps.append([_foot(node, k, road), _foot(node, k, road), 1.0])
	var to_node := node.transform.affine_inverse()
	for k in 8:
		var sx := 1.0 if k < 4 else -1.0
		var q := k % 4
		var f: Array = e.steps[k]
		var rest := _foot(node, k, road)
		if down:          # a foot stays where it is until the body has left it behind; then it is quick
			var other: Array = e.steps[(k + 4) % 8]
			if float(f[2]) >= 1.0 and rest.distance_to(f[1]) > 2.6 and (float(other[2]) >= 1.0 or rest.distance_to(f[1]) > 6.0):
				f[0] = f[1]
				f[1] = rest + (rest - (f[1] as Vector3)).limit_length(2.4)
				f[2] = 0.0
			f[2] = minf(1.0, float(f[2]) + dt / 0.085)
		var at: Vector3 = (f[0] as Vector3).lerp(f[1], float(f[2])) + Vector3(0, sin(float(f[2]) * PI) * 3.0, 0)
		var foot: Vector3 = to_node * at
		if q == 0:
			foot = foot.lerp(Vector3(4.6 * sx + 0.6 * sin(w.clock * 17.0 + k), 14.5 + 0.8 * sin(w.clock * 23.0 + k * 2.0), -9.5), rear)
		elif q == 1:
			foot = foot.lerp(Vector3(8.8 * sx, 6.5 + 0.7 * sin(w.clock * 21.0 + k), -8.6), rear * 0.8)
		foot = foot.lerp(Vector3((2.2 + 0.5 * q) * sx, up - 5.0, (q - 1.5) * 2.0), 1.0 - leg)        # in the air the legs are drawn in
		var hip: Vector3 = e.body.transform * ((HIPS[q] as Vector3) * Vector3(sx, 1, 1))
		_leg(e.legs[k], hip, foot, sx)
	for i in 2:            # the feelers beside its mouth never stand still
		var sx := -1.0 if i == 0 else 1.0
		var hip: Vector3 = e.body.transform * Vector3(1.0 * sx, 0.1, -3.7)
		var tip: Vector3 = e.body.transform * Vector3((1.5 + 0.3 * sin(w.clock * 14.0 + i * 2.0)) * sx, -1.9 + 0.7 * sin(w.clock * 19.0 + i * 3.0), -7.2)
		var knee := (hip + tip) / 2.0 + Vector3(0.35 * sx, 1.6, 0)
		_link(e.palps[i][0], hip, knee, 0.95)
		_link(e.palps[i][1], knee, tip, 1.15)

func _foot(node: Node3D, k: int, road: float) -> Vector3:
	var p: Vector3 = node.transform * ((FEET[k % 4] as Vector3) * Vector3(1.0 if k < 4 else -1.0, 1, 1))
	return Vector3(p.x, road, p.z)

## Hip to foot over two knees, high as a spider carries them: as high as its length allows.
func _leg(links: Array, hip: Vector3, foot: Vector3, sx: float) -> void:
	var out := Vector3(foot.x - hip.x, 0, foot.z - hip.z)
	out = out.normalized() if out.length() > 0.3 else Vector3(sx, 0, 0)
	var a := hip
	var b := foot
	var lo := 0.0
	var hi := 1.0
	for i in 7:
		var u := (lo + hi) / 2.0
		a = hip.lerp(foot, 0.24) + Vector3(0, 7.6 * u, 0) + out * (0.5 * u)
		b = hip.lerp(foot, 0.72) + Vector3(0, 6.6 * u, 0) + out * (1.5 * u)
		if hip.distance_to(a) + a.distance_to(b) + b.distance_to(foot) < LEG:
			lo = u
		else:
			hi = u
	_link(links[0], hip, a, 1.0)
	_link(links[1], a, b, 1.0)
	_link(links[2], b, foot, 1.0)

## A leg link (1 long along +y) between two points; `fat`: how thick.
func _link(mi: MeshInstance3D, a: Vector3, b: Vector3, fat: float) -> void:
	var f: Transform3D = w.along(a, b)
	mi.transform = Transform3D(Basis(f.basis.x * fat, f.basis.y * a.distance_to(b), f.basis.z * fat), a)

# ---------- ants, roaches, beetles, ladybugs ----------

const ANT_K := 0.62

func _ants(e: Dictionary) -> void:
	e["list"] = []
	for k in Beasts.ANTS:
		var pivot := Node3D.new()
		e.node.add_child(pivot)
		var cols := {} if not w.skull() else {0: Color("1a1024"), 10: Color("39ff14")}
		_part("ant", cols, Parts.SHELL, pivot)
		if k % 3 == 1:                  # some carry a crumb, a leaf or a sugar cube home
			var load_ := MeshInstance3D.new()
			load_.mesh = Parts.mesh(["sugar", "clover", "crumbs"][(k / 3) % 3])
			load_.material_override = w.car_mat
			load_.scale = Vector3.ONE * [0.7, 0.42, 0.55][(k / 3) % 3]
			load_.position = Vector3(0, 2.0, -1.8)
			pivot.add_child(load_)
		e.list.append(pivot)

func _ants_at(e: Dictionary, T: float) -> void:
	var b: Dictionary = e.b
	for k in e.list.size():
		var node: Node3D = e.list[k]
		var p := Beasts.ant(b, k, T)
		var q := Beasts.ant(b, k, T + 0.12)
		var gone: float = T - float(b.down.get(k, -99.0))
		var step := sin(w.clock * 17.0 + k * 2.1)
		if gone < 2.6:                  # knocked over: a somersault, its legs in the air, then up again
			var u := clampf(gone / 0.6, 0.0, 1.0)
			var back := smoothstep(2.1, 2.6, gone)
			node.position = _v3(p, float(b.y) + sin(u * PI) * 5.0 + 1.0 * u * (1.0 - back))
			node.rotation = Vector3(0, node.rotation.y, lerpf(u * PI * 3.0, PI * 4.0, back) + (0.12 * sin(w.clock * 22.0) if u >= 1.0 else 0.0))
			continue
		var x := (p - (b.pos as Vector2)).dot(b.right)
		node.position = _v3(p, _walks(b, p, x) + 0.08 * absf(step))
		# gone at the ends of its way: it grows out of the dark under the furniture
		var edge: float = Beasts.ANTS * Beasts.ANT_GAP * 0.5 - absf((p - (b.pos as Vector2)).dot(b.right))
		node.scale = Vector3.ONE * ANT_K * clampf(edge / 4.0, 0.05, 1.0)
		node.rotation = Vector3(0, _face(q - p) + 0.06 * step, 0.05 * step)

func _walker(e: Dictionary) -> void:
	var kind := str(e.b.kind)
	if not Parts.has(kind):
		return
	var cols := {} if not w.skull() else {0: Color("241630"), 11: Color("39ff14")}
	e["mesh"] = _part(kind, cols, Parts.SHELL, e.node)
	e["k"] = {"beetle": 0.80, "roach": 0.74, "ladybug": 0.90}.get(kind, 1.0)
	e.node.scale = Vector3.ONE * float(e.k)

func _walker_at(e: Dictionary, T: float) -> void:
	if not e.has("mesh"):
		return
	var b: Dictionary = e.b
	var node: Node3D = e.node
	var p := Vector2.ZERO
	var y := 0.0
	var a := 0.0
	var run := 1.0
	var fly := 0.0
	match str(b.kind):
		"beetle":
			var s := Beasts.beetle(b, T)
			p = s[0]
			a = s[1]
			run = 1.0 if s[2] else 0.1
			y = _walks(b, p, (p - (b.pos as Vector2)).dot(b.right))
		_:
			var s: Dictionary = Beasts.roach(b, T) if str(b.kind) == "roach" else Beasts.ladybug(b, T)
			node.visible = not s.is_empty()
			if s.is_empty():
				return
			p = s.at
			y = s.y
			a = s.turn
			fly = float(s.get("fly", 0.0))
			run = 1.0 if bool(s.get("run", true)) else 0.15
	node.position = _v3(p, y + (1.0 * sin(w.clock * 9.0) * fly))
	node.rotation.y = lerp_angle(node.rotation.y, _face(Vector2(cos(a), sin(a))), 0.3)
	e.mesh.rotation = Vector3(0.03 * sin(w.clock * 23.0) * run + 0.35 * fly, 0.07 * sin(w.clock * 19.0) * run, 0.05 * sin(w.clock * 21.0) * run + 0.25 * fly * sin(w.clock * 47.0))
	e.mesh.position.y = 0.1 * absf(sin(w.clock * 21.0)) * run

# ---------- the slug and its slime ----------

func _slug(e: Dictionary) -> void:
	var b: Dictionary = e.b
	var cols := {} if not w.skull() else {0: Color("2a1a3a"), 1: Color("2fd61a"), 11: Color("150c20"), 12: Color("39ff14")}
	e["mesh"] = _part("slug", cols, GLOSSY, e.node)
	e["lumps"] = []
	# the trail: a ribbon along the whole way it will come; the shader shows what it has done so far
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := int((Beasts.SLUG_BEHIND + Beasts.SLUG_WAY) / 1.6)
	for k in rows + 1:
		var along := -Beasts.SLUG_BEHIND + k * 1.6
		for sx: float in [-1.0, 1.0]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(sx, along))
			st.add_vertex(Beasts.spot(b, along, Beasts.slime_d(b, along) + sx * (Beasts.SLUG_R + 0.35)) + Vector3(0, 0.07, 0))
	for k in rows:
		for q in [0, 1, 3, 0, 3, 2]:
			st.add_index(k * 2 + q)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	e["slime"] = Looks.material(Looks.SLIME, {"col": Color("c8e6a0") if not w.skull() else Color("39ff14"), "shine": w.light.hz})
	mi.material_override = e.slime
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _slug_at(e: Dictionary, T: float) -> void:
	var b: Dictionary = e.b
	var s := Beasts.slug(b, T)
	var p := Beasts.spot(b, s, Beasts.slime_d(b, s))
	var q := Beasts.spot(b, s + 1.5, Beasts.slime_d(b, s + 1.5))
	var d := q - p
	var node: Node3D = e.node
	node.position = p + Vector3(0, 0.05, 0)
	node.rotation = Vector3(atan2(d.y, Vector2(d.x, d.z).length()), _face(Vector2(d.x, d.z)), 0)
	var wave := sin(w.clock * 2.6) if s < Beasts.SLUG_WAY else 0.3 * sin(w.clock)
	e.mesh.scale = Vector3(1.0 - 0.04 * wave, 1.0 - 0.05 * wave, 1.0 + 0.09 * wave)
	e.slime.set_shader_parameter("till", s)

# ---------- the praying mantis ----------

const GLOSSY := [0.62, 0.62, 0.62, 0.62, 0.62, 0.62, 0.03, 0.62, 0.62, 0.62, 0.62, 0.62, 0.62, 0.30, 0.62, 0.62]
const MANTIS_ARM := Vector3(0.75, 10.9, -3.1)
const MANTIS_REACH := 7.2      # how long each half of its arm is

func _mantis(e: Dictionary) -> void:
	var b: Dictionary = e.b
	var cols := {} if not w.skull() else {0: Color("241630"), 1: Color("39ff14"), 11: Color("150c20"), 12: Color("b48cff"), 13: Color("39ff14"), 14: Color("2a1a3a"), 9: Color("39ff14")}
	var d := float(b.side) * (float(b.half) + 10.5)
	var at_ := Beasts.on_road(b, d, 0.0)
	var low := _floor(at_)
	var y: float = low if float(b.y) - low < 1.2 else float(b.y) - 0.2
	_perch(b, d, 8.2, y)
	var node: Node3D = e.node
	node.position = _v3(at_, y)
	node.rotation.y = _face(-(b.right as Vector2) * float(b.side))
	e["lean"] = Node3D.new()
	node.add_child(e.lean)
	_part("mantis", cols, Parts.SHELL, e.lean)
	e["arms"] = []
	for k in 2:
		e.arms.append(["mantis_arm_a", "mantis_arm_b"].map(func(l): return _part(l, cols, Parts.SHELL, node)))
	e["mark"] = w.spot(Vector2(10.0, 10.0), Color(0.02, 0.0, 0.05, 0.0), false, self)
	e["was"] = false

func _mantis_at(e: Dictionary, T: float, _dt: float) -> void:
	var b: Dictionary = e.b
	var m := Beasts.mantis(b, T)
	var warn := float(m.warn)
	var hit := float(m.hit)
	var awake := 1.0 if m.awake else 0.0
	var sway := sin(w.clock * 1.5) * (1.0 - hit)         # it rocks like a leaf in the wind
	e.lean.rotation = Vector3(-0.42 * hit + 0.16 * warn, 0.05 * sway, 0.05 * sway)
	e.lean.position = Vector3(0, -1.0 * hit, -3.4 * hit + 0.8 * warn)
	var to_node: Transform3D = (e.node as Node3D).transform.affine_inverse()
	var strike := _v3(Beasts.on_road(b, m.d, 0.0), float(b.y) + 0.6)
	for k in 2:
		var sx := 1.0 if k == 0 else -1.0
		var hip: Vector3 = e.lean.transform * (MANTIS_ARM * Vector3(sx, 1, 1))
		# folded as if in prayer; drawn back and spread; out on the road
		var fold := hip + Vector3(0.9 * sx, -0.6 + 0.3 * sin(w.clock * 2.2 + k), -2.8)
		var back := hip + Vector3(3.6 * sx, 3.0, -2.2)
		var tip := fold.lerp(back, maxf(warn, awake * 0.35 * (1.0 - hit))).lerp(to_node * strike + Vector3(1.5 * sx, 0, 0), hit)
		var far := hip.distance_to(tip)
		var l := maxf(MANTIS_REACH, far * 0.53)
		var mid := (hip + tip) / 2.0
		var bend := sqrt(maxf(0.0, l * l - far * far / 4.0))
		var along := (tip - hip).normalized()
		var out := Vector3(0.35 * sx, 0.55, -1.0)
		out = (out - along * out.dot(along)).normalized()
		var knee := mid + out * bend
		_link(e.arms[k][0], hip, knee, 1.25)
		_link(e.arms[k][1], knee, tip, 1.25)
	e.mark.visible = warn > 0.01 or hit > 0.3
	e.mark.position = strike - Vector3(0, 0.5, 0)
	(e.mark.material_override as StandardMaterial3D).albedo_color.a = 0.7 * maxf(warn, hit)
	if bool(m.live) and not bool(e.was) and not w.cams.is_empty():
		var away: float = w.cams[0].cam.global_position.distance_to(strike)
		w.shake = maxf(w.shake, 0.6 * clampf(1.0 - away / 45.0, 0.0, 1.0))
	e.was = m.live

# ---------- what rolls and drives ----------

const BALLS := {"orange": "orange", "apple": "apple", "tomato": "tomato", "ball": "ballbig", "football": "football", "beachball": "beachball", "marble": "marble_a", "acorn": "acorn"}
const ACORN := 0.42            # (the library's acorn lies between its leaves: only the nut is meant)

## A ball of radius r with its middle at the node's origin.
func _ball(name: String, r: float, parent: Node3D) -> Node3D:
	var mesh := Parts.mesh(name, {}, Parts.SHELL) if name == "tomato" else Parts.mesh(name)
	var pivot := Node3D.new()
	parent.add_child(pivot)
	if name == "acorn":
		var st: SurfaceTool = w.new_st()
		w.cyl(st, w.at(0, -0.2, 0), 0.78, 0.10, 1.25, Color("c8903c"), 12)
		w.ball(st, w.at(0, -0.05, 0), 0.80, Color("c8903c"), 12, 8)
		w.ball(st, Transform3D(Basis.from_scale(Vector3(1, 0.62, 1)), Vector3(0, -0.32, 0)), 0.94, Color("7a5230"), 12, 7)
		w.mesh_of(st, w.car_mat, pivot).scale = Vector3.ONE * r
		return pivot
	var a := mesh.get_aabb()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = w.car_mat
	var k := r * 2.0 / a.size.x
	mi.transform = Transform3D(Basis.from_scale(Vector3.ONE * k), -(a.position + Vector3(a.size.x / 2.0, minf(a.size.y, a.size.x) / 2.0, a.size.z / 2.0)) * k)
	pivot.add_child(mi)
	return pivot

## A heap of fruit beside the road, from which one comes loose (and only one, only once).
func _roller(e: Dictionary) -> void:
	var b: Dictionary = e.b
	var name: String = BALLS.get(str(b.extra), "ballbig")
	var r := float(b.roll[0])
	var many := int(b.roll[1])
	var d := float(b.side) * (float(b.half) + 7.0)
	var p := Beasts.on_road(b, d, 0.0)
	var low := _floor(p)
	var y: float = low if float(b.y) - low < 1.2 else float(b.y) + 1.6
	var small := r < 1.5
	_perch(b, d, maxf(r * 1.5, 4.2) if r > 3.0 or small else 4.9, y)
	var heap := Node3D.new()
	heap.position = _v3(p, y)
	add_child(heap)
	e["loose"] = []
	if r < 3.0:          # three or more below, the loose one on top
		var ring_ := 3 if not small else 7
		var wide := r * 1.18 if not small else r * 2.3
		for k in ring_:
			var a := TAU * k / ring_ + 0.4
			_ball(name, r * (0.98 - 0.05 * (k % 3)), heap).transform = Transform3D(Basis(Vector3(cos(a), 0.4, sin(a)).normalized(), a * 2.0), Vector3(cos(a) * wide, r, sin(a) * wide))
		if small:
			for k in 3:
				_ball(name, r, heap).position = Vector3(cos(k * 2.1) * r * 1.1, r, sin(k * 2.1) * r * 1.1)
	e["spin"] = []
	e["marks"] = []
	for k in many:
		var top := _ball(name, r, heap)
		top.position = Vector3(0, r * (2.55 if not small else 2.6), 0) + (Vector3(cos(k * 1.7), 0, sin(k * 1.7)) * r * 1.2 if small else Vector3.ZERO) if r < 3.0 else Vector3(0, r, 0)
		e.loose.append(top)
		e.spin.append(_ball(name, r, e.node))
		e.marks.append(w.spot(Vector2.ONE * r * 3.0, Color(0, 0, 0, 0.55), false, e.node))

func _roller_at(e: Dictionary, T: float) -> void:
	var b: Dictionary = e.b
	var s := Beasts.age(b, T)
	for k in e.loose.size():
		e.loose[k].visible = s < k * 0.16
		e.spin[k].visible = false
		e.marks[k].visible = false
	if s < 0.0:          # the heap stirs a moment before anything falls: look there
		return
	for q in Beasts.roller(b, T):
		var k := int(q.k)
		var node: Node3D = e.spin[k]
		var f := Beasts.heading(b, float(q.along))
		var r := float(q.r)
		node.visible = true
		node.position = _v3(q.at, float(q.y) + r)
		node.basis = Basis(Vector3(f.y, 0, -f.x), float(q.turn)) * Basis(Vector3(f.x, 0, f.y), float(q.side))
		e.marks[k].visible = bool(q.on)
		e.marks[k].position = _v3(q.at, Tracks.at(w.track, float(b.i) + float(q.along) / float(w.track.step), 0.0).y + 0.05)

func _train(e: Dictionary) -> void:
	var b: Dictionary = e.b
	var st: SurfaceTool = w.new_st()
	var x := float(b.a)
	while x < float(b.b):            # sleepers and two rails, right across the road, from tunnel to tunnel
		w.rbox(st, w.at(x + 2.5, 0.04, 0), Vector3(1.4, 0.16, 6.4), Color("c79257"), 0.05)
		x += 5.0
	for z in [-1.9, 1.9]:
		w.rbox(st, w.at((float(b.a) + float(b.b)) / 2.0, 0.13, z), Vector3(float(b.b) - float(b.a), 0.18, 0.5), Color("e8b04a"), 0.06)
	for end: float in [b.a, b.b]:    # a tunnel of wooden blocks
		var s := signf(end)
		for sd: float in [-1.0, 1.0]:
			w.rbox(st, w.at(end + s * 1.5, 4.4, sd * 5.4), Vector3(9.0, 8.8, 2.6), Color("d8482f") if sd > 0.0 else Color("3f8ed0"), 0.3)
		w.rbox(st, w.at(end + s * 1.5, 10.2, 0), Vector3(9.4, 2.8, 13.6), Color("f2c12e"), 0.3)
		w.cyl(st, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(end + s * 1.5, 11.6, -4.5)), 4.4, 4.4, 9.0, Color("4fae5a"), 24)
		w.box(st, w.at(end + s * 3.5, 4.4, 0), Vector3(5.0, 8.8, 8.4), Color("2a1c14"))
	var rails: MeshInstance3D = w.mesh_of(st, w.lit_mat, self)
	var turn := atan2(-(b.right as Vector2).y, (b.right as Vector2).x)
	rails.transform = Transform3D(Basis(Vector3.UP, turn), _v3(b.pos, float(b.y) - 0.05))
	e["cars"] = []
	for k in Beasts.TRAIN_LEN:
		var name: String = "train_engine" if k == 0 else ["train_wagon_a", "train_wagon_b"][k % 2]
		var mesh := Parts.mesh(name)
		var a := mesh.get_aabb()
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = w.car_mat
		var pivot := Node3D.new()
		pivot.add_child(mi)
		var len_ := maxf(a.size.x, a.size.z)
		var s := (Beasts.TRAIN_GAP - 0.5) / len_
		mi.transform = Transform3D(Basis(Vector3.UP, PI / 2.0 if a.size.x > a.size.z else 0.0).scaled(Vector3.ONE * s), Vector3.ZERO)
		e.node.add_child(pivot)
		e.cars.append(pivot)

func _train_at(e: Dictionary, T: float) -> void:
	var b: Dictionary = e.b
	var c := Beasts.train(b, T)
	for k in e.cars.size():
		var x: float = float(c.x) - float(c.way) * Beasts.TRAIN_GAP * k
		var node: Node3D = e.cars[k]
		node.visible = x > float(b.a) and x < float(b.b)
		if node.visible:
			node.position = _v3(Beasts.on_road(b, x, 0.0), float(b.y) + 0.2 + 0.05 * sin(x * 2.5 + k))
			node.rotation = Vector3(0, _face((b.right as Vector2) * float(c.way)), 0.02 * sin(x * 1.3 + k))

func _vacuum(e: Dictionary) -> void:
	var st: SurfaceTool = w.new_st()
	var shell := Color(0.17, 0.19, 0.24, Parts.GLOSS)
	w.cyl(st, w.at(0, 0.5, 0), 7.2, 7.6, 0.7, shell.lightened(0.1), 40)
	w.cyl(st, w.at(0, 1.2, 0), 7.6, 7.6, 1.9, shell, 40)
	w.cyl(st, w.at(0, 3.1, 0), 7.6, 7.0, 0.5, Color(0.80, 0.83, 0.88, Parts.GLOSS), 40)
	w.cyl(st, w.at(0, 3.6, 0), 6.5, 6.4, 0.08, shell, 40)
	w.cyl(st, w.at(0, 3.6, 2.2), 1.9, 1.7, 1.0, shell.lightened(0.15), 24)
	w.ring(st, w.at(0, 2.2, 0), 7.62, 0.22, Color(0.35, 0.75, 1.0, Parts.LIGHT), 40, 5)
	for sx in [-1.0, 1.0]:
		w.ball(st, w.at(sx * 2.0, 2.3, -7.4), 0.55, Color(0.4, 1.0, 0.7, Parts.LIGHT), 12, 7)
	w.mesh_of(st, w.car_mat, e.node)
	var br: SurfaceTool = w.new_st()
	for k in 5:
		var a := TAU * k / 5.0
		w.rod(br, Vector3(0, 0.3, 0), Vector3(cos(a) * 3.0, 0.1, sin(a) * 3.0), 0.12, Color(0.95, 0.6, 0.2, 1.0), 4)
	e["brush"] = w.mesh_of(br, w.car_mat, e.node)
	e.brush.position = Vector3(5.2, 0, -5.4)

func _vacuum_at(e: Dictionary, T: float) -> void:
	var c := Beasts.vacuum(e.b, T)
	var node: Node3D = e.node
	node.position = _v3(c.at, _walks(e.b, c.at, c.x) + FLOOR_Y)
	node.rotation.y = _face((e.b.right as Vector2) * float(c.way)) + 0.25 * sin(float(c.step) * 0.1)
	e.brush.rotation.y = w.clock * 14.0

func _drip(e: Dictionary) -> void:
	var st: SurfaceTool = w.new_st()
	var c := Color(0.55, 0.82, 0.95, Parts.GLOSS)
	w.ball(st, w.at(0, 0, 0), 0.9, c, 16, 10)
	w.cyl(st, w.at(0, 0.5, 0), 0.76, 0.03, 1.7, c, 16)
	e["drop"] = w.mesh_of(st, w.car_mat, e.node)
	var rs: SurfaceTool = w.new_st()
	w.ring(rs, Transform3D(Basis.from_scale(Vector3(1, 0.35, 1)), Vector3.ZERO), 1.0, 0.12, c.lightened(0.3), 28, 5)
	for k in 9:
		var a := TAU * k / 9.0
		w.ball(rs, w.at(cos(a) * 0.8, 0.35 + 0.2 * (k % 2), sin(a) * 0.8), 0.10, c.lightened(0.2), 7, 5)
	e["crown"] = w.mesh_of(rs, w.car_mat, e.node)
	e["mark"] = w.spot(Vector2(4.6, 4.6), Color(0.0, 0.05, 0.12, 0.6), false, e.node)
	var ps: SurfaceTool = w.new_st()
	w.ball(ps, Transform3D(Basis.from_scale(Vector3(1, 0.015, 1)), Vector3.ZERO), 2.4, Color(0.62, 0.84, 0.92, Parts.GLOSS), 24, 6)
	e["pool"] = w.mesh_of(ps, w.car_mat, e.node)
	e.pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _drip_at(e: Dictionary, T: float) -> void:
	var d := Beasts.drip(e.b, T)
	var p := _v3(d.at, float(e.b.y))
	var fall := float(d.fall)
	var sp := float(d.splash)
	e.drop.visible = fall > 0.0
	e.drop.position = p + Vector3(0, 0.8 + 48.0 * (1.0 - (1.0 - fall) * (1.0 - fall)), 0)
	e.mark.position = p + Vector3(0, 0.06, 0)
	e.mark.scale = Vector3.ONE * lerpf(1.0, 0.3, fall)
	e.mark.visible = fall > 0.0
	e.crown.visible = sp > 0.0 and sp < 1.0
	e.crown.position = p + Vector3(0, 0.1 + 1.4 * sin(sp * PI), 0)
	e.crown.scale = Vector3(1.0 + sp * 2.6, 1.0 + 2.0 * sin(sp * PI), 1.0 + sp * 2.6)
	e.pool.position = p + Vector3(0, 0.03, 0)
	e.pool.scale = Vector3.ONE * (sp if fall <= 0.0 else 0.01)
