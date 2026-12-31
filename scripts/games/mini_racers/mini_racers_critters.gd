extends Node3D

## Mini Racers: the cat, the dog, the spider, the insects and whatever rolls or drives across, as you see them.
## Where each one is at race clock T comes from mini_racers_beasts.gd (the same functions the rules use), so what you see is
## what hits you. Shapes: parts.bin (sculpted), the dog is Quaternius' Shiba Inu (CC0), the vacuum is built here.

const Beasts = preload("res://scripts/games/mini_racers/mini_racers_beasts.gd")
const Parts = preload("res://scripts/games/mini_racers/mini_racers_parts.gd")
const Looks = preload("res://scripts/games/mini_racers/mini_racers_looks.gd")
const DOG := "res://games/mini_racers/models/dog.glb"

const FLOOR_Y := -0.14
const SHOULDER := Vector3(3.6, 16.0, -5.0)     # the cat's raised paw hangs here
const NECK := Vector3(0, 21.0, -2.4)
const PAW := 15.9
const DOG_K := 10.4            # the model's units -> ours (its paws stand where Beasts.DOG_PAWS says)
const DOG_STRIDE := 15.0       # units it walks in one round of its steps
const COATS := [               # MAIN, SECOND, A (stripes), eyes C
	[Color("e08a3c"), Color("fbeedd"), Color("b86020"), Color("a8d24a")], [Color("7d8490"), Color("f2f2ee"), Color("4f5560"), Color("e8b83a")],
	[Color("2c2c34"), Color("f4f4f0"), Color("23232a"), Color("b8e04a")], [Color("d9c3a0"), Color("fff6e6"), Color("8a6a4a"), Color("6fb8e8")]]

var w
var all: Array = []            # [{b, node, ...}]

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
			_: _walker(e)
		all.append(e)

func update(dt: float) -> void:
	var T: float = w.engine.t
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

# ---------- the cat ----------

## Where it sits and how big it can be there: {"at" (the middle of its body on the floor), "size", "front" (Vector2: it looks this way)}.
static func cat_seat(t: Dictionary, b: Dictionary) -> Dictionary:
	var side: float = b.side
	var room: float = Beasts._clear(t, int(b.i), side)
	var k := clampf((room - 9.0) / 28.0, 0.9, 1.7)
	var out: Vector2 = (b.right as Vector2) * side
	return {"at": (b.pos as Vector2) + out * (float(t.half) + 7.5 + 10.7 * k + 2.0), "size": k, "front": -out}

func _cat(e: Dictionary) -> void:
	var b: Dictionary = e.b
	var s := cat_seat(w.track, b)
	var c: Array = COATS[(int(w.track.index) + int(b.id)) % COATS.size()]
	var cols := {0: c[0], 1: c[1], 11: c[2], 13: c[3]}
	if w.skull():
		cols = {0: Color("1c1624"), 1: Color("39ff14"), 11: Color("0e0a14"), 13: Color("39ff14")}
	var node: Node3D = e.node
	node.position = _v3(s.at, float(b.y) + FLOOR_Y)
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
	node.position = _v3(d.at, float(b.y) + FLOOR_Y)
	# it turns round at the end of its walk, while it waits
	var want := _face(f)
	if not bool(d.go):
		want = _face(f) + PI * smoothstep(0.45, 1.0, float(d.rest))
	node.rotation.y = want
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
		e.soles[k].position = _v3(p, float(b.y) + 0.05)
		e.soles[k].rotation.y = node.rotation.y
	e.under.position = _v3(d.at, float(b.y) + 0.04)
	e.under.rotation.y = node.rotation.y

# ---------- the spider ----------

const HIPS := [Vector3(1.5, 0.3, -2.6), Vector3(1.9, 0.3, -1.5), Vector3(1.9, 0.3, -0.4), Vector3(1.6, 0.3, 0.5)]
const FEET := [Vector3(4.6, 0, -8.4), Vector3(8.0, 0, -4.0), Vector3(8.0, 0, 1.6), Vector3(5.2, 0, 7.0)]

func _spider(e: Dictionary) -> void:
	var cols := {} if not w.skull() else {0: Color("191022"), 1: Color("39ff14"), 9: Color("39ff14")}
	var node: Node3D = e.node
	node.scale = Vector3.ONE * 1.25
	e["body"] = _part("spider_body", cols, Parts.SHELL, node)
	e["legs"] = []
	for k in 8:
		e.legs.append([_part("spider_leg", cols, Parts.SHELL, node), _part("spider_leg", cols, Parts.SHELL, node)])
	var st: SurfaceTool = w.new_st()
	w.cyl(st, w.at(0, 0, 0), 0.09, 0.09, 70.0, Color("e8ecf4"), 5)
	e["thread"] = w.mesh_of(st, w.lit_mat, node)
	e.thread.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	e["mark"] = w.spot(Vector2(24.0, 24.0), Color(0, 0, 0, 0.6), false, self)
	node.visible = false
	e.mark.visible = false

func _spider_at(e: Dictionary, T: float, _dt: float) -> void:
	var b: Dictionary = e.b
	var s := Beasts.spider(b, T)
	var node: Node3D = e.node
	node.visible = not s.is_empty()
	e.mark.visible = node.visible
	if s.is_empty():
		return
	node.position = _v3(s.at, float(b.y) + float(s.y))
	node.rotation.y = _face(-(b.dir as Vector2))          # face to face with whoever comes
	e.mark.position = _v3(s.at, float(b.y) + 0.05)
	e.mark.scale = Vector3.ONE * clampf(1.2 - float(s.y) * 0.03, 0.3, 1.2)
	var leg := float(s.leg)
	var age := float(s.age)
	var rear := clampf(1.0 - absf(age - 1.15) / 0.5, 0.0, 1.0)       # it rears up at you
	var up := 3.3 + 0.25 * sin(w.clock * 5.0) + rear * 1.4
	e.body.position = Vector3(0, up, 0)
	e.body.rotation.x = 0.55 * rear + 0.06 * sin(w.clock * 7.0)
	e.thread.position = Vector3(0, up + 3.0, 4.0)
	var moving: bool = age > Beasts.SPIDER_DROP + 0.9 and float(s.y) < 2.0
	for k in 8:
		var sx := 1.0 if k < 4 else -1.0
		var q := k % 4
		var hip: Vector3 = Vector3(HIPS[q].x * sx, HIPS[q].y + up, HIPS[q].z)
		var foot: Vector3 = Vector3(FEET[q].x * sx, 0, FEET[q].z)
		var phase: float = w.clock * 13.0 + (PI if (q + (0 if sx > 0.0 else 1)) % 2 == 0 else 0.0)
		if moving:
			foot += Vector3(cos(phase) * 1.1, maxf(0.0, sin(phase)) * 1.6, 0)
		if q == 0:            # the front pair is lifted at you
			foot = foot.lerp(Vector3(3.4 * sx, 10.5 + sin(w.clock * 16.0 + k), -8.2), rear)
		# in the air the legs are drawn in
		foot = foot.lerp(Vector3(2.6 * sx, up - 3.0, FEET[q].z * 0.35), 1.0 - leg)
		var knee := (hip + foot) * 0.5 + Vector3(sx * 0.9, 4.6 * lerpf(0.45, 1.0, leg), 0)
		_link(e.legs[k][0], hip, knee, 5.4)
		_link(e.legs[k][1], knee, foot, 4.2)

## A leg link (length 1 along +y, r 0.055) between two points; `fat`: how thick.
func _link(mi: MeshInstance3D, a: Vector3, b: Vector3, fat: float) -> void:
	var f: Transform3D = w.along(a, b)
	mi.transform = Transform3D(Basis(f.basis.x * fat, f.basis.y * a.distance_to(b), f.basis.z * fat), a)

# ---------- ants, roaches, beetles, snails, ladybugs ----------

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
			node.position = _v3(p, float(b.y) + FLOOR_Y + sin(u * PI) * 5.0 + 1.6 * u * (1.0 - back))
			node.rotation = Vector3(0, node.rotation.y, lerpf(u * PI * 3.0, PI * 4.0, back) + (0.12 * sin(w.clock * 22.0) if u >= 1.0 else 0.0))
			continue
		node.position = _v3(p, float(b.y) + FLOOR_Y + 0.08 * absf(step))
		# gone at the ends of its way: it grows out of the dark under the furniture
		var edge: float = Beasts.ANTS * Beasts.ANT_GAP * 0.5 - absf((p - (b.pos as Vector2)).dot(b.right))
		node.scale = Vector3.ONE * clampf(edge / 4.0, 0.05, 1.0)
		node.rotation = Vector3(0, _face(q - p) + 0.06 * step, 0.05 * step)

func _walker(e: Dictionary) -> void:
	var kind := str(e.b.kind)
	if not Parts.has(kind):
		return
	var cols := {} if not w.skull() else {0: Color("241630"), 11: Color("39ff14")}
	e["mesh"] = _part(kind, cols, Parts.SHELL, e.node)
	e["k"] = {"beetle": 0.95, "roach": 0.9, "snail": 1.0, "ladybug": 1.35}.get(kind, 1.0)
	e.node.scale = Vector3.ONE * float(e.k)

func _walker_at(e: Dictionary, T: float) -> void:
	if not e.has("mesh"):
		return
	var b: Dictionary = e.b
	var s: Array = Beasts.roach(b, T) if str(b.kind) == "roach" else Beasts.walker(b, T)
	var node: Node3D = e.node
	var p: Vector2 = s[0]
	node.position = _v3(p, float(b.y) + FLOOR_Y)
	var a: float = s[1]
	var want := _face(Vector2(cos(a), sin(a)))
	node.rotation.y = lerp_angle(node.rotation.y, want, 0.25)
	if str(b.kind) == "snail":
		e.mesh.scale = Vector3(1.0, 1.0 - 0.03 * sin(w.clock * 2.4), 1.0 + 0.05 * sin(w.clock * 2.4))
	else:
		var run: float = 1.0 if bool(s[2]) else 0.12
		e.mesh.rotation = Vector3(0.03 * sin(w.clock * 23.0) * run, 0.07 * sin(w.clock * 19.0) * run, 0.05 * sin(w.clock * 21.0) * run)
		e.mesh.position.y = 0.1 * absf(sin(w.clock * 21.0)) * run

# ---------- what rolls and drives ----------

const BALLS := {"orange": "orange", "tomato": "tomato", "ball": "ballbig", "marble": "marble_a"}

func _roller(e: Dictionary) -> void:
	var name: String = BALLS.get(str(e.b.extra), "ballbig")
	var mesh := Parts.mesh(name, {}, Parts.SHELL) if name == "tomato" else Parts.mesh(name)
	var a := mesh.get_aabb()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = w.car_mat
	var k := float(e.b.roll[0]) * 2.0 / a.size.x
	mi.transform = Transform3D(Basis.from_scale(Vector3.ONE * k), -(a.position + a.size / 2.0) * k)
	var spin := Node3D.new()
	spin.add_child(mi)
	e.node.add_child(spin)
	e["spin"] = spin
	e["mark"] = w.spot(Vector2.ONE * float(e.b.roll[0]) * 3.0, Color(0, 0, 0, 0.55), false, e.node)
	e.mark.position.y = 0.05

func _roller_at(e: Dictionary, T: float) -> void:
	var b: Dictionary = e.b
	var c := Beasts.roller(b, T)
	var node: Node3D = e.node
	node.visible = bool(c.on)
	if not node.visible:
		return
	var r := float(b.roll[0])
	node.position = _v3(c.at, float(b.y))
	# it comes out from under the furniture and goes under it on the other side
	var edge: float = float(b.roll[3]) - absf(float(c.x))
	node.scale = Vector3.ONE * clampf(edge / 5.0 + 0.1, 0.1, 1.0)
	var axis := Vector3((b.right as Vector2).y, 0, -(b.right as Vector2).x)
	e.spin.transform = Transform3D(Basis(axis.normalized(), float(c.x) / r), Vector3(0, r + 0.06 * absf(sin(float(c.x) * 0.5)), 0))

func _train(e: Dictionary) -> void:
	var b: Dictionary = e.b
	var st: SurfaceTool = w.new_st()
	var long := 66.0
	for k in int(long * 2.0 / 5.0):            # sleepers and two rails, right across the road
		w.rbox(st, w.at(-long + 2.5 + k * 5.0, 0.04, 0), Vector3(1.4, 0.16, 6.4), Color("c79257"), 0.05)
	for z in [-1.9, 1.9]:
		w.rbox(st, w.at(0, 0.13, z), Vector3(long * 2.0, 0.18, 0.5), Color("e8b04a"), 0.06)
	var rails: MeshInstance3D = w.mesh_of(st, w.lit_mat, self)
	var turn := atan2(-(b.right as Vector2).y, (b.right as Vector2).x)
	rails.transform = Transform3D(Basis(Vector3.UP, turn), _v3(b.pos, float(b.y) + 0.0))
	rails.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
		node.visible = absf(x) < 66.0
		if node.visible:
			node.position = _v3(Beasts.on_road(b, x, 0.0), float(b.y) + 0.2 + 0.05 * sin(x * 2.5 + k))
			node.rotation = Vector3(0, _face((b.right as Vector2) * float(c.way)), 0.02 * sin(x * 1.3 + k))
			node.scale = Vector3.ONE * clampf((66.0 - absf(x)) / 4.0, 0.1, 1.0)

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
	node.visible = bool(c.on)
	if node.visible:
		node.position = _v3(c.at, float(e.b.y) + FLOOR_Y)
		node.rotation.y = _face((e.b.right as Vector2) * float(c.way)) + 0.25 * sin(T * 1.3)
		node.scale = Vector3.ONE * clampf((54.0 - absf(float(c.x))) / 5.0 + 0.1, 0.1, 1.0)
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
