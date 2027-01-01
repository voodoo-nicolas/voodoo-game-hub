extends RefCounted

## Turned (3D): the animals that belong to nobody's errand (owner 2026-12-28: "Add in animals, dogs, cats, rats..."): two strays on
## their rounds, a dog that goes where his people go and one that lies by the watchman, cats on their way somewhere, and after
## dark the rats along the walls. Horses, the dog of the harbor and the dog Duke are older (turned2_extras.gd, turned2_city.gd).
## On the hunter's road a dog likes to be stroked. On the road of the three dogs and cats keep away from her, and only the
## rats do not: one of them holds the thirst back a little.
## Dogs are Quaternius models (games/turned2/beasts); cats on their feet and rats are shaped here, ring by ring (_loft).

const T = preload("res://scripts/games/turned2/turned2_tuning.gd")
const Text = preload("res://scripts/games/turned2/turned2_text.gd")
const TSfx = preload("res://scripts/games/turned2/turned2_sfx.gd")
const Folk = preload("res://scripts/games/turned2/turned2_folk.gd")
const Tunnels = preload("res://scripts/games/turned2/turned2_tunnels.gd")

## model, metres tall, dye, then either a round of ways.json with its hours, or whom he goes with.
const DOGS := [
	{"f": "Shiba", "tall": 0.44, "dye": Color(1.0, 0.86, 0.70), "round": "mk_shops", "from": 6.0, "to": 22.0},
	{"f": "Husky", "tall": 0.60, "dye": Color(0.78, 0.58, 0.40), "round": "mill_street", "from": 5.0, "to": 21.5},
	{"f": "Shiba", "tall": 0.38, "dye": Color(0.42, 0.36, 0.34), "with": "walker_out"},
	{"f": "Husky", "tall": 0.66, "dye": Color(0.42, 0.38, 0.36), "with": "watchman"},
	{"f": "Shiba", "tall": 0.42, "dye": Color(1.5, 1.45, 1.38), "with": "gent"},
]
## Cats that go somewhere: a round, metres a second, the fur.
const CATS := [["mk_quay", 0.62, Color(0.05, 0.045, 0.045)], ["widow", 0.70, Color(0.34, 0.21, 0.11)], ["garden", 0.58, Color(0.30, 0.30, 0.31)], ["mill_street", 0.66, Color(0.40, 0.37, 0.33)]]
## Where the rats run, along the walls: [from, to].
const RATS := {
	"street": [[Vector2(33.3, -6.4), Vector2(33.3, -14.7)], [Vector2(76.05, -6.4), Vector2(76.05, -12.2)], [Vector2(-35.2, 41.55), Vector2(-26.7, 41.55)], [Vector2(-35.7, 12.3), Vector2(-42.2, 12.3)], [Vector2(-8.2, 3.0), Vector2(-8.2, 10.8)], [Vector2(42.8, 5.55), Vector2(51.3, 5.55)]],
	"works": [[Vector2(16.8, 76.3), Vector2(24.8, 76.3)], [Vector2(38.3, 76.3), Vector2(46.8, 76.3)], [Vector2(62.3, 58.3), Vector2(62.3, 66.3)], [Vector2(89.3, 74.3), Vector2(89.3, 82.8)], [Vector2(53.8, 87.8), Vector2(59.3, 87.8)], [Vector2(97.8, 83.8), Vector2(97.8, 92.3)]],
	"harbor": [[Vector2(20.3, 4.6), Vector2(13.8, 4.6)], [Vector2(44.8, 4.6), Vector2(53.3, 4.6)], [Vector2(67.8, 4.6), Vector2(73.8, 4.6)]],
	"hill": [[Vector2(-43.2, -70.0), Vector2(-43.2, -60.0)], [Vector2(46.0, -88.0), Vector2(46.0, -76.0)], [Vector2(40.0, -38.9), Vector2(52.0, -38.9)], [Vector2(-84.9, -57.0), Vector2(-84.9, -48.0)]],
	"rail": [[Vector2(-83.0, 84.0), Vector2(-83.0, 92.0)], [Vector2(-60.0, 149.0), Vector2(-48.0, 149.0)], [Vector2(-119.4, 90.0), Vector2(-119.4, 102.0)], [Vector2(-40.0, 137.2), Vector2(-30.0, 137.2)]],
	"sewer": [[Vector2(-31.8, 12.0), Vector2(-31.8, 24.0)], [Vector2(-28.2, 52.0), Vector2(-28.2, 64.0)], [Vector2(-31.8, 100.0), Vector2(-31.8, 112.0)], [Vector2(-28.2, -10.0), Vector2(-28.2, -24.0)], [Vector2(-8.0, 28.2), Vector2(8.0, 28.2)],
		[Vector2(64.0, 31.8), Vector2(80.0, 31.8)], [Vector2(41.8, -10.0), Vector2(41.8, 4.0)], [Vector2(38.2, -60.0), Vector2(38.2, -72.0)], [Vector2(38.2, 50.0), Vector2(38.2, 62.0)], [Vector2(102.2, 40.0), Vector2(102.2, 54.0)], [Vector2(112.0, 67.8), Vector2(124.0, 67.8)],
		[Vector2(-10.0, 86.2), Vector2(-2.0, 86.2)], [Vector2(-60.0, 118.2), Vector2(-46.0, 118.2)], [Vector2(-60.0, -46.2), Vector2(-48.0, -46.2)], [Vector2(0.0, -49.8), Vector2(14.0, -49.8)], [Vector2(50.0, -86.2), Vector2(58.0, -86.2)]],
}

var world                             # turned2_world.gd
var city                              # turned2_city.gd
var _dogs: Array = []
var _cats: Array = []
var _rats: Array = []
var _eaten := {}                      # rat -> the day
var _told := 0

func _init(p_world, p_city) -> void:
	world = p_world
	city = p_city

func on() -> bool:
	return city.folk.on()

func _bad() -> bool:
	return world.engine.path == "embrace"

func clear() -> void:
	_dogs = []
	_cats = []
	_rats = []

func fill() -> void:
	var id: String = world.area.id
	if not on() or not id in Folk.OUTDOOR:
		return
	for i in DOGS.size():
		if world.level > 0 or i in [0, 1]:
			_dogs.append({"k": i, "node": null, "s": -1.0, "wait": 0.0, "say": 0.0, "use": {}, "yaw": 0.0, "v": 0.0, "pet": 0.0})
	if world.level > 0 and id in Tunnels.JOINED:
		for i in CATS.size():
			_cats.append({"i": i, "node": null, "s": -1.0, "wait": 0.0, "ph": 0.0, "v": 0.0, "run": 0.0})
	for i in (RATS.get(id, []) as Array).size():
		_rats.append({"i": i, "node": null, "u": 0.0, "to": 1, "wait": randf_range(0.0, 8.0), "in": true, "use": {}})

# ---------------------------------------------------------------- how they are made

func _dog(q: Dictionary) -> Dictionary:
	var x = world.extras
	var n: int = x._beasts.size()
	x._beast(q.f, q.tall, Vector3.ZERO, 0.0, PackedVector3Array())
	if x._beasts.size() == n:
		return {}
	var b: Dictionary = x._beasts.pop_back()
	for mi in x._meshes(b.node):
		for i in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(i) as StandardMaterial3D
			if m != null and m.albedo_color.v > 0.06:
				m.albedo_color *= q.dye
	return b

var _ball: SphereMesh = null

## A smooth body out of rings that lie one behind the other in the plane x = 0: [y, z, half its width, half its height, how light].
static func _loft(rings: Array, belly: float = 1.0) -> ArrayMesh:
	const N := 12
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rings.size():
		var q: Array = rings[i]
		var a: Array = rings[maxi(i - 1, 0)]
		var b: Array = rings[mini(i + 1, rings.size() - 1)]
		var along := Vector3(0, b[0] - a[0], b[1] - a[1]).normalized()
		var up := along.cross(Vector3.RIGHT)
		for j in N + 1:
			var t := TAU * j / N
			var d := Vector3.RIGHT * cos(t) * float(q[2]) + up * sin(t) * float(q[3])
			var c := float(q[4]) if q.size() > 4 else 1.0
			c = lerpf(c, belly, smoothstep(0.35, 0.95, -d.normalized().y)) if belly != 1.0 else c
			st.set_color(Color(c, c, c))
			st.set_uv(Vector2(float(j) / N, float(i)))
			st.add_vertex(Vector3(0, q[0], q[1]) + d)
	for i in rings.size() - 1:
		for j in N:
			var k := i * (N + 1) + j
			for v in [k, k + 1, k + N + 1, k + 1, k + N + 2, k + N + 1]:
				st.add_index(v)
	st.generate_normals()
	return st.commit()

static var _shapes := {}
static func _shape(id: String) -> ArrayMesh:
	if _shapes.has(id):
		return _shapes[id]
	var m: ArrayMesh = null
	match id:
		"cat":
			m = _loft([[0.216, -0.205, 0.004, 0.004], [0.217, -0.196, 0.030, 0.034], [0.215, -0.170, 0.047, 0.056, 0.72], [0.211, -0.130, 0.054, 0.064], [0.207, -0.095, 0.054, 0.063, 0.72],
				[0.204, -0.055, 0.053, 0.061], [0.202, -0.015, 0.051, 0.060, 0.72], [0.203, 0.030, 0.050, 0.062], [0.208, 0.075, 0.049, 0.063, 0.75], [0.219, 0.112, 0.044, 0.058],
				[0.240, 0.142, 0.035, 0.046, 0.8], [0.262, 0.165, 0.029, 0.036], [0.280, 0.185, 0.022, 0.026]], 1.5)
		"cat_head":
			m = _loft([[0.002, -0.044, 0.004, 0.004], [0.004, -0.036, 0.027, 0.025], [0.005, -0.018, 0.040, 0.035, 0.8], [0.003, 0.004, 0.044, 0.037], [0.000, 0.024, 0.038, 0.031], [-0.006, 0.040, 0.025, 0.021, 1.2],
				[-0.010, 0.053, 0.018, 0.015, 1.4], [-0.011, 0.061, 0.010, 0.009, 1.4], [-0.011, 0.064, 0.002, 0.002, 1.0]], 1.4)
		"cat_tail":
			m = _loft([[-0.004, 0.012, 0.012, 0.012], [0.000, -0.012, 0.0155, 0.0155], [0.010, -0.046, 0.0150, 0.0150, 0.72], [0.036, -0.078, 0.0145, 0.0145], [0.076, -0.100, 0.0140, 0.0140, 0.72], [0.118, -0.108, 0.0135, 0.0135],
				[0.158, -0.103, 0.0130, 0.0130, 0.72], [0.190, -0.086, 0.0120, 0.0120], [0.210, -0.066, 0.0095, 0.0095, 0.6], [0.217, -0.055, 0.0020, 0.0020, 0.6]])
		"cat_fore":
			m = _loft([[0.030, 0.000, 0.004, 0.006], [0.020, 0.000, 0.016, 0.026], [-0.010, 0.000, 0.021, 0.034], [-0.050, -0.002, 0.018, 0.026, 0.8], [-0.090, -0.004, 0.0140, 0.0170], [-0.130, -0.002, 0.0112, 0.0125, 0.8],
				[-0.160, 0.002, 0.0115, 0.0130, 1.2], [-0.174, 0.010, 0.0145, 0.0190, 1.5], [-0.184, 0.013, 0.0130, 0.0190, 1.5], [-0.186, 0.013, 0.0020, 0.0030, 1.5]])
		"cat_hind":
			m = _loft([[0.036, 0.004, 0.004, 0.008], [0.026, 0.004, 0.019, 0.040], [0.000, 0.004, 0.026, 0.052], [-0.040, 0.007, 0.024, 0.043, 0.75], [-0.075, 0.000, 0.0175, 0.0270], [-0.105, -0.018, 0.0122, 0.0165, 0.8],
				[-0.130, -0.026, 0.0108, 0.0125], [-0.158, -0.018, 0.0112, 0.0125, 1.2], [-0.174, -0.006, 0.0145, 0.0200, 1.5], [-0.184, 0.000, 0.0130, 0.0210, 1.5], [-0.186, 0.000, 0.0020, 0.0030, 1.5]])
		"rat":
			m = _loft([[0.026, -0.092, 0.003, 0.003], [0.029, -0.084, 0.016, 0.017], [0.034, -0.062, 0.028, 0.029], [0.037, -0.030, 0.032, 0.033], [0.036, 0.002, 0.030, 0.031], [0.035, 0.030, 0.025, 0.026], [0.037, 0.052, 0.020, 0.021],
				[0.039, 0.068, 0.016, 0.017]], 1.5)
		"rat_head":
			m = _loft([[0.000, -0.020, 0.016, 0.017], [0.001, -0.006, 0.0180, 0.0175], [0.000, 0.010, 0.0155, 0.0150], [-0.003, 0.025, 0.0110, 0.0105], [-0.006, 0.038, 0.0065, 0.0060, 1.3], [-0.007, 0.044, 0.0015, 0.0015, 1.3]], 1.4)
		"rat_tail":
			m = _loft([[0.002, 0.010, 0.0060, 0.0060], [-0.004, -0.010, 0.0052, 0.0052], [-0.014, -0.034, 0.0045, 0.0045], [-0.020, -0.066, 0.0038, 0.0038], [-0.0215, -0.100, 0.0030, 0.0030], [-0.0215, -0.134, 0.0022, 0.0022], [-0.0220, -0.160, 0.0008, 0.0008]])
	_shapes[id] = m
	return m

## Something small on four feet, facing +z. Rat: long and low; cat: on its legs.
func _small(rat: bool, fur: Color) -> Dictionary:
	var x = world.extras
	if _ball == null:
		_ball = SphereMesh.new()
		_ball.radial_segments = 12
		_ball.rings = 7
	var n := Node3D.new()
	var m: StandardMaterial3D = x._mat(fur, 0.92)
	m.vertex_color_use_as_albedo = true
	m.rim_enabled = true
	m.rim = 0.45 if fur.v < 0.35 else 0.2
	m.rim_tint = 0.5
	var bare: StandardMaterial3D = x._mat(Color(0.46, 0.30, 0.27), 0.8)
	var put := func(to: Node3D, mesh: Mesh, mat: Material, p: Vector3, s := Vector3.ONE, turn := Vector3.ZERO) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.transform = Transform3D(Basis.from_euler(turn) * Basis.from_scale(s), p)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if world.level > 1 and not rat else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		to.add_child(mi)
		return mi
	var legs: Array = []
	var tail := Node3D.new()
	var head := Node3D.new()
	n.add_child(tail)
	n.add_child(head)
	var black: StandardMaterial3D = x._mat(Color(0.01, 0.01, 0.01), 0.1)
	if rat:
		put.call(n, _shape("rat"), m, Vector3.ZERO)
		head.position = Vector3(0, 0.039, 0.080)
		put.call(head, _shape("rat_head"), m, Vector3.ZERO)
		put.call(head, _ball, bare, Vector3(0, -0.006, 0.043), Vector3(0.006, 0.005, 0.005))
		for s in [-1.0, 1.0]:
			put.call(head, _ball, bare, Vector3(s * 0.013, 0.017, -0.006), Vector3(0.016, 0.018, 0.005), Vector3(0, s * 0.5, 0))
			put.call(head, _ball, black, Vector3(s * 0.0125, 0.006, 0.014), Vector3.ONE * 0.0065)
			for z in [-0.055, 0.045]:
				legs.append(put.call(n, _ball, bare, Vector3(s * 0.022, 0.005, z + 0.006), Vector3(0.010, 0.010, 0.024)))
		tail.position = Vector3(0, 0.026, -0.088)
		put.call(tail, _shape("rat_tail"), bare, Vector3.ZERO)
	else:
		put.call(n, _shape("cat"), m, Vector3.ZERO)
		head.position = Vector3(0, 0.290, 0.192)
		put.call(head, _shape("cat_head"), m, Vector3.ZERO)
		put.call(head, _ball, bare, Vector3(0, -0.006, 0.0625), Vector3(0.009, 0.006, 0.005))
		var ear: CylinderMesh = x._tube(0.5, 0.02, 1.0)
		var glow: StandardMaterial3D = x._mat(Color(0.62, 0.66, 0.16), 0.15)
		glow.emission_enabled = true
		glow.emission = Color(0.50, 0.62, 0.12)
		glow.emission_energy_multiplier = 0.5
		for s in [-1.0, 1.0]:
			put.call(head, ear, m, Vector3(s * 0.026, 0.046, -0.010), Vector3(0.034, 0.040, 0.016), Vector3(-0.10, s * 0.35, -s * 0.26))
			put.call(head, _ball, glow, Vector3(s * 0.0205, 0.008, 0.0325), Vector3(0.015, 0.013, 0.009), Vector3(0, s * 0.45, 0))
			put.call(head, _ball, black, Vector3(s * 0.0218, 0.008, 0.0362), Vector3(0.004, 0.011, 0.004), Vector3(0, s * 0.45, 0))
			for z in [-0.135, 0.100]:
				var leg := Node3D.new()
				leg.position = Vector3(s * 0.030, 0.186, z)
				n.add_child(leg)
				put.call(leg, _shape("cat_hind" if z < 0.0 else "cat_fore"), m, Vector3.ZERO)
				legs.append(leg)
		tail.position = Vector3(0, 0.222, -0.192)
		put.call(tail, _shape("cat_tail"), m, Vector3.ZERO)
	x.put(n)
	return {"node": n, "legs": legs, "tail": tail, "head": head}

# ---------------------------------------------------------------- every frame

func tick(dt: float) -> void:
	if world.area == null or world.player == null or not on():
		return
	for d in _dogs:
		_tick_dog(d, dt)
	for c in _cats:
		_tick_cat(c, dt)
	for r in _rats:
		_tick_rat(r, dt)

func _near(p: Vector2, far: float) -> bool:
	return Vector2(world.player.position.x, world.player.position.z).distance_to(p) < far

func _shown(q: Dictionary, on_now: bool) -> bool:
	if q.node == null:
		return false
	if q.node.visible != on_now:
		q.node.visible = on_now
		q.node.process_mode = Node.PROCESS_MODE_INHERIT if on_now else Node.PROCESS_MODE_DISABLED
	return on_now

func _place(q: Dictionary, at: Vector3, dir: Vector3, dt: float, rate := 7.0) -> void:
	at.y = lerpf(q.node.position.y, world.area.ground(at), 1.0 - exp(-12.0 * dt)) if q.node.position.distance_to(at) < 3.0 else world.area.ground(at)
	q.node.position = at
	if dir.length() > 0.001:
		q["yaw"] = lerp_angle(float(q.get("yaw", 0.0)), atan2(dir.x, dir.z), 1.0 - exp(-rate * dt))
		q.node.rotation.y = q.yaw

## A thing she can do with it, which goes where it goes.
func _use(q: Dictionary, id: String, verb: String, r: float, up: float) -> void:
	if q.use.is_empty():
		city._use(id, q.node.position, verb, r, up)
		q.use = world.area.extra.back()
	q.use.pos = q.node.position
	q.use.mark = q.node.position + Vector3(0, up, 0)

func _tick_dog(d: Dictionary, dt: float) -> void:
	var q: Dictionary = DOGS[d.k]
	var h: float = world.clock.hour
	var goal := Vector3.INF
	var way := Vector3.ZERO
	if q.has("round"):
		if not world.area.id in Tunnels.JOINED or h < q.from or h > q.to:
			_shown(d, false)
			return
		var ring: Array = Folk.book().rounds.get(q.round, [])
		if ring.is_empty():
			return
		if d.s < 0.0:
			d.s = fmod(h * 37.0 + d.k * 11.0, Folk.length(ring))
		var p := Folk.along(ring, d.s)
		if Tunnels.side(p[0].x, p[0].y) != world.area.id or not _near(p[0], 40.0):
			d.s = fposmod(d.s + 0.7 * dt, Folk.length(ring))
			_shown(d, false)
			return
		goal = Vector3(p[0].x, 0, p[0].y)
		way = Vector3(p[1].x, 0, p[1].y)
		d["ring"] = Folk.length(ring)
	else:
		var w = city.folk._figures.get(q["with"])
		if w == null or not w.visible:
			_shown(d, false)
			return
		goal = w.position - w.ahead() * 1.05 + w.ahead().cross(Vector3.UP) * 0.55
		way = w.ahead()
	if d.node == null:
		var b := _dog(q)
		if b.is_empty():
			return
		d.merge(b, true)
		_place(d, goal, way, 1.0, 60.0)
	if not d.node.visible:
		_place(d, goal, way, 1.0, 60.0)
	_shown(d, true)
	var her: Vector3 = world.player.position
	var to_her: Vector3 = her - d.node.position
	to_her.y = 0.0
	var gap := to_her.length()
	d.say -= dt
	d.pet = maxf(0.0, d.pet - dt)
	var clip := "Idle"
	if _bad() and gap < 5.2:                                    # he knows
		clip = "Idle_2_HeadLow"
		if gap < 2.6 and world.area.is_free(d.node.position - to_her.normalized() * 0.7, 0.22):
			_place(d, d.node.position - to_her.normalized() * 1.5 * dt, to_her, dt)
			clip = "Walk"
		else:
			_place(d, d.node.position, to_her, dt)
		if d.say <= 0.0:
			d.say = randf_range(2.6, 5.5)
			TSfx.play(world, "growl" if randf() < 0.6 else "bark", -9.0 - gap, randf_range(0.9, 1.1))
			if _told < 1 and gap < 4.0 and city._lines.is_empty() and not world.hud.caption_busy():
				_told = 1
				world.hud.say(Text.DIALOGUE["sH_443"])
	elif d.pet > 0.0 or gap < 1.5 and not _bad():
		_place(d, d.node.position, to_her, dt)
		clip = "Idle_2" if d.pet > 0.0 else "Idle"
	else:
		var left: Vector3 = goal - d.node.position
		left.y = 0.0
		if q.has("round") and d.wait > 0.0:
			d.wait -= dt
			clip = "Eating" if d.k % 2 == 0 else "Idle_2"
		elif left.length() > (0.30 if d.v > 0.05 else 0.9) or q.has("round"):
			d.v = clampf(left.length() * 1.6, 0.0, 3.2)
			if q.has("round"):
				d.v = 0.85
				if left.length() < 0.5:
					d.s = fposmod(float(d.s) + 0.85 * dt, float(d.ring))
				if randf() < dt * 0.07:
					d.wait = randf_range(2.0, 6.0)
			_place(d, d.node.position + left.normalized() * minf(d.v * dt, left.length()), left if left.length() > 0.08 else way, dt)
			clip = "Gallop" if d.v > 2.4 else "Walk"
		else:
			d.v = 0.0
			_place(d, d.node.position, way, dt, 2.0)
			clip = "Idle_2" if q.get("with", "") == "watchman" else "Idle"
	world.extras._beast_clip(d, clip)
	if not _bad():
		_use(d, "dog:%d" % d.k, "pet", 1.35, 0.55)

func _tick_cat(c: Dictionary, dt: float) -> void:
	var q: Array = CATS[c.i]
	var ring: Array = Folk.book().rounds.get(q[0], [])
	if ring.is_empty():
		return
	var ln := Folk.length(ring)
	if c.s < 0.0:
		c.s = fmod(world.clock.hour * 53.0 + c.i * 17.0, ln)
	var p := Folk.along(ring, c.s)
	if Tunnels.side(p[0].x, p[0].y) != world.area.id or not _near(p[0], 26.0):
		c.s = fposmod(float(c.s) + q[1] * dt, ln)
		_shown(c, false)
		return
	# not in the middle of the pavement where people go, but nearer to the wall
	var at := Vector3(p[0].x, 0, p[0].y) + Vector3(-p[1].y, 0, p[1].x) * -0.42
	if c.node == null:
		c.merge(_small(false, q[2]), true)
		_place(c, at, Vector3(p[1].x, 0, p[1].y), 1.0, 60.0)
	if not c.node.visible:
		_place(c, at, Vector3(p[1].x, 0, p[1].y), 1.0, 60.0)
	_shown(c, true)
	var gap: float = c.node.position.distance_to(world.player.position)
	c.run = maxf(0.0, c.run - dt)
	if _bad() and gap < 3.6 and c.run <= 0.0:
		c.run = 2.6
		TSfx.play(world, "hiss", -8.0)
	c.wait = maxf(0.0, c.wait - dt)
	var v: float = 4.6 if c.run > 0.0 else (0.0 if c.wait > 0.0 else q[1])
	if c.run <= 0.0 and c.wait <= 0.0 and randf() < dt * 0.10:
		c.wait = randf_range(1.5, 6.0)
	c.v = lerpf(c.v, v, 1.0 - exp(-6.0 * dt))
	c.s = fposmod(float(c.s) + c.v * dt, ln)
	_place(c, c.node.position.lerp(at, 1.0 - exp(-6.0 * dt)), Vector3(p[1].x, 0, p[1].y) if c.v > 0.1 else Vector3.ZERO, dt)
	c.ph += c.v * dt * 15.0
	for i in 4:                                                 # left fore with right hind
		var side := 1.0 if i in [0, 3] else -1.0
		(c.legs[i] as Node3D).rotation.x = side * sin(c.ph) * clampf(0.10 + c.v * 0.5, 0.0, 0.75) * clampf(c.v * 4.0, 0.0, 1.0)
	(c.tail as Node3D).rotation = Vector3(-0.7 if c.run > 0.0 else 0.0, 0, 0.14 * sin(world._t * 1.7 + c.i))
	(c.head as Node3D).rotation = Vector3(0.05 * sin(c.ph * 2.0) * clampf(c.v, 0.0, 1.0), (0.7 * sin(world._t * 0.8 + c.i * 2.0) if c.wait > 0.0 else 0.0), 0)

func _tick_rat(r: Dictionary, dt: float) -> void:
	var seg: Array = RATS[world.area.id][r.i]
	var key := "%s:%d" % [world.area.id, r.i]
	var a := Vector3(seg[0].x, 0, seg[0].y)
	var b := Vector3(seg[1].x, 0, seg[1].y)
	var at := a.lerp(b, r.u)
	var gap: float = Vector2(at.x - world.player.position.x, at.z - world.player.position.z).length()
	if not city.dark() and world.area.id != "sewer" or gap > 24.0 or _eaten.get(key, -9) == world.clock.day:
		if not r.use.is_empty():
			world.area.extra.erase(r.use)
			r.use = {}
		_shown(r, false)
		return
	r.wait -= dt
	if r["in"]:                                                  # in its hole
		_shown(r, false)
		if r.wait <= 0.0 and (gap > 3.0 or _bad()):
			r["in"] = false
			r.wait = 0.0
			TSfx.play(world, "squeak", -18.0 - gap * 0.6, randf_range(0.9, 1.2))
		return
	if r.node == null:
		r.merge(_small(true, [Color(0.10, 0.085, 0.075), Color(0.17, 0.14, 0.12), Color(0.07, 0.065, 0.065)][r.i % 3]), true)
	_shown(r, true)
	var dir := (b - a).normalized() * (1.0 if r.to == 1 else -1.0)
	var ln := a.distance_to(b)
	var v := 0.0
	var calm: bool = _bad()
	if not calm and gap < (1.5 if world.engine.sneaking else 3.4):
		v = 3.4                                                 # away, to the hole she does not stand before
		var her: Vector3 = world.player.position
		r.to = 1 if her.distance_to(b) > her.distance_to(a) else 0
		dir = (b - a).normalized() * (1.0 if r.to == 1 else -1.0)
	elif calm and gap < 2.6:
		v = 0.0                                                 # it stops, and waits
	elif r.wait <= 0.0:
		v = 1.8
		if randf() < dt * 0.9:
			r.wait = randf_range(0.5, 2.2)
	r.u = clampf(float(r.u) + (1.0 if r.to == 1 else -1.0) * v * dt / ln, 0.0, 1.0)
	_place(r, a.lerp(b, r.u), dir if v > 0.0 or not calm or gap > 2.6 else world.player.position - at, dt, 12.0)
	(r.tail as Node3D).rotation.y = 0.35 * sin(world._t * (9.0 if v > 0.0 else 1.5) + r.i)
	(r.head as Node3D).rotation.x = 0.0 if v > 0.0 else 0.16 * sin(world._t * 11.0)
	r.node.position.y += absf(sin(world._t * 26.0)) * 0.008 * clampf(v, 0.0, 1.0)
	if calm and city.bite.thirsty():
		_use(r, "rat:%d" % r.i, "feed", 1.0, 0.10)
	elif not r.use.is_empty():
		world.area.extra.erase(r.use)
		r.use = {}
	if r.u <= 0.0 and r.to == 0 or r.u >= 1.0 and r.to == 1:
		r.to = 1 - int(r.to)
		r["in"] = true
		r.wait = randf_range(3.0, 12.0)
		if not r.use.is_empty():
			world.area.extra.erase(r.use)
			r.use = {}

# ---------------------------------------------------------------- what A does

func hidden(iid: String) -> int:
	if iid.begins_with("dog:"):
		for d in _dogs:
			if "dog:%d" % d.k == iid:
				return 0 if d.node != null and d.node.visible and d.pet <= 0.0 else 1
		return 1
	if iid.begins_with("rat:"):
		return 0
	return -1

func interact(iid: String) -> bool:
	if iid.begins_with("dog:"):
		for d in _dogs:
			if "dog:%d" % d.k == iid:
				d.pet = 3.2
				var n := 0
				for i in 3:
					n += int(world.engine.has_flag("dog_%d" % i))
				world.engine.set_flag("dog_%d" % mini(n, 2))
				city._say_line(["sH_442", "sH_444", "sH_445"][n % 3])
				TSfx.play(world, "bark", -16.0, 1.25)
		return true
	if iid.begins_with("rat:"):
		var i := int(iid.substr(4))
		_eaten["%s:%d" % [world.area.id, i]] = world.clock.day
		var e = world.engine
		e.blood = minf(e.max_blood, e.blood + T.f("bite.rat_blood"))
		TSfx.play(world, "squeak", -10.0, 0.85)
		city._say_line("sH_441")
		world.save_game()
		return true
	return false
