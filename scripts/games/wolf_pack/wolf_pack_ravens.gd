extends RefCounted

## Ravens (2026-12-17, the wolf-life audit): real wolves and ravens live off each other. Ravens follow wolf packs
## and circle over carcasses; wolves read the circling birds from far off and go to the meat. Here a small flock
## circles high over every carcass with meat near the wolf (an old kill, or an animal just killed), so the birds
## are a sign the player can follow. When the wolf comes close they drop down and hop about the meat, and they
## burst up again if it runs at them. Self-made shapes, no model or licence needed.

const FLOCKS := 5           # at most this many flocks at once (the nearest carcasses)
const BIRDS := 5            # ravens in a flock
const SEE := 260.0          # m: carcasses farther than this get no birds
const LAND := 22.0          # m: the wolf this close (walking), the birds come down to the meat
const SCARE := 7.0          # m: the wolf this close and running, they lift off

var world: Node3D
var holder: Node3D
var flocks: Array = []      # [{n: Node3D, birds: [[body, wl, wr, phase, rad, h]], at: Vector2, on: bool, low: float}]
var _t: float = 0.0
var _scan_t: float = 0.0
var seen_any := false       # a flock was in plain sight this run (the game's one-time hint)

func setup(w: Node3D) -> void:
	world = w
	holder = Node3D.new()
	holder.name = "Ravens"
	w.land.add_child(holder)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("15161b")
	mat.roughness = 0.6
	mat.metallic = 0.15
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var body := PrismMesh.new()
	body.size = Vector3(0.16, 0.5, 0.12)
	body.material = mat
	var wing := QuadMesh.new()
	wing.size = Vector2(0.55, 0.22)
	wing.material = mat
	for f in FLOCKS:
		var fn := Node3D.new()
		fn.visible = false
		holder.add_child(fn)
		var birds: Array = []
		for b in BIRDS:
			var bn := Node3D.new()
			fn.add_child(bn)
			var bm := MeshInstance3D.new()
			bm.mesh = body
			bm.rotation.x = PI / 2.0   # the prism's point forward (+Z): the beak
			bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			bn.add_child(bm)
			var wl := Node3D.new()
			var wr := Node3D.new()
			for side in [[wl, -1.0], [wr, 1.0]]:
				var piv: Node3D = side[0]
				bn.add_child(piv)
				var q := MeshInstance3D.new()
				q.mesh = wing
				q.rotation.x = -PI / 2.0   # lying flat
				q.position = Vector3(0.28 * float(side[1]), 0.0, 0.0)
				q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				piv.add_child(q)
			birds.append([bn, wl, wr, randf() * TAU, randf_range(4.5, 9.0), randf_range(13.0, 20.0)])
		flocks.append({"n": fn, "birds": birds, "at": Vector2.ZERO, "on": false, "low": 0.0, "id": ""})

## The wolf's buried meat (engine.caches): a low mound of turned earth each, kept in step twice a second.
var _mounds: Array = []
var _soil: StandardMaterial3D

func _sync_caches() -> void:
	var cs: Array = world.game.engine.caches
	if _soil == null:
		_soil = StandardMaterial3D.new()
		_soil.albedo_color = Color("5a4330")
		_soil.roughness = 1.0
	while _mounds.size() < cs.size():
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.55
		sm.height = 0.5
		sm.radial_segments = 8
		sm.rings = 4
		sm.material = _soil
		mi.mesh = sm
		mi.scale = Vector3(1.0, 0.45, 0.8)
		holder.add_child(mi)
		_mounds.append(mi)
	for i in _mounds.size():
		var m: MeshInstance3D = _mounds[i]
		m.visible = i < cs.size()
		if m.visible:
			m.position = world.to3(cs[i].p, -0.05)

## The carcasses with meat near the wolf, nearest first: [[id, p]].
func _targets() -> Array:
	var e = world.game.engine
	var hp: Vector2 = e.hero.p
	var far: float = SEE / world.S
	var out: Array = []
	for i in e.carcasses.size():
		var cc: Dictionary = e.carcasses[i]
		if float(cc.meat) > 0.5 and (cc.p as Vector2).distance_to(hp) < far:
			out.append(["k%d" % i, cc.p])
	for id in world.beasts:
		var b: Node3D = world.beasts[id]
		if b.visible and float(b.get_meta("dead_t", 0.0)) > 0.0 and not b.has_meta("rabbit") and not b.has_meta("bird"):
			var a: Dictionary = e.animal(int(id))
			if not a.is_empty() and not bool(a.alive) and (a.p as Vector2).distance_to(hp) < far:
				out.append(["h%d" % int(id), a.p])
	out.sort_custom(func(x, y): return (x[1] as Vector2).distance_squared_to(hp) < (y[1] as Vector2).distance_squared_to(hp))
	return out.slice(0, FLOCKS)

func tick(delta: float) -> void:
	if holder == null or not is_instance_valid(holder):
		return
	_t += delta
	_scan_t -= delta
	var e = world.game.engine
	if _scan_t <= 0.0:
		_scan_t = 0.5
		_sync_caches()
		var want: Array = _targets()
		var ids := {}
		for t in want:
			ids[t[0]] = t[1]
		# keep flocks on carcasses still wanted, free the rest, then give free flocks to new carcasses
		for f in flocks:
			if f.on and not ids.has(f.id):
				f.on = false
				f.n.visible = false
			elif f.on:
				ids.erase(f.id)
		for id in ids:
			for f in flocks:
				if not f.on:
					f.on = true
					f.id = id
					f.at = ids[id]
					f.low = 0.0
					f.n.visible = true
					break
	var hp: Vector2 = e.hero.p
	var run: bool = (e.hero.v as Vector2).length() > 300.0
	for f in flocks:
		if not f.on:
			continue
		var d_m: float = (f.at as Vector2).distance_to(hp) * world.S
		if d_m < 60.0:
			seen_any = true
		var want_low: float = 1.0 if (d_m < LAND and not (run and d_m < SCARE * 2.5)) else 0.0
		if run and d_m < SCARE * 2.5:
			want_low = 0.0
		f.low = move_toward(float(f.low), want_low, delta * (0.5 if want_low > f.low else 1.6))
		var c: Vector3 = world.to3(f.at)
		(f.n as Node3D).position = c
		for i in f.birds.size():
			var bd: Array = f.birds[i]
			var bn: Node3D = bd[0]
			var ph: float = float(bd[3])
			var low: float = float(f.low)
			# Up high: a slow wheel. Down: hopping about the meat, a wing-flick now and then.
			var ang: float = ph + _t * lerpf(0.45, 0.12, low) * (1.0 if i % 2 == 0 else -0.85)
			var rad: float = lerpf(float(bd[4]), 2.2 + float(i) * 0.6, low)
			var hgt: float = lerpf(float(bd[5]) + sin(_t * 0.7 + ph) * 1.5, absf(sin(_t * 3.0 + ph)) * 0.25 + 0.15, low)
			bn.position = Vector3(cos(ang) * rad, hgt, sin(ang) * rad)
			var fwd := Vector3(-sin(ang), 0.0, cos(ang)) * (1.0 if i % 2 == 0 else -1.0)
			bn.rotation = Vector3(0.0, atan2(fwd.x, fwd.z), lerpf(0.35, 0.0, low) * (1.0 if i % 2 == 0 else -1.0))
			var flap: float = lerpf(sin(_t * 5.0 + ph) * 0.35, (0.9 if sin(_t * 1.3 + ph * 3.0) > 0.92 else -0.1), low)
			(bd[1] as Node3D).rotation.z = flap
			(bd[2] as Node3D).rotation.z = -flap
