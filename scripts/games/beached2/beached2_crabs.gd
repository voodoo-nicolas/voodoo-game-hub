extends Node

## Beached 2: crabs scuttling on the sand by day (owner, 2026-12-02: "crabs ... for food!"). Tap one: the
## castaway runs over and grabs it (pastime `grab_crab`, loot = a raw crab). Decoration for the engine:
## nothing here is saved; at night they sleep (none). No kit has a free crab, so each one is built in code
## from a few round shapes (body, claws, eyes, legs). Positions are island spots (60 units = 1 metre).

const MAX_DAY := 3

var engine
var world                  # beached2_world.gd
var _crabs: Array = []     # {"n": Node3D, "p": Vector2, "v": Vector2, "wait": float, "t": float, "held": bool}
var _respawn := 4.0
var _done_before := 0

func _process(dt: float) -> void:
	if engine == null or world == null:
		return
	if not engine.is_day():
		for c in _crabs:
			c.n.queue_free()
		_crabs.clear()
		return
	if held() and engine.queue.filter(func(q): return q.kind == "pastime" and q.target == "grab_crab").is_empty():
		release(int(engine.stats.get("pastime:grab_crab", 0)) > _done_before)
	_respawn -= dt
	if _respawn <= 0.0 and _crabs.size() < MAX_DAY:
		_spawn()
		_respawn = randf_range(20.0, 50.0)
	for c in _crabs:
		var n: Node3D = c.n
		if c.held:
			continue
		c.wait -= dt
		if c.wait <= 0.0:
			var np: Vector2 = c.p + c.v * dt
			if not world.walkable(np) or world.n_of(np) < 0.72:
				c.v = -c.v.rotated(randf_range(-0.6, 0.6))
			else:
				c.p = np
			c.t += dt
			if randf() < dt * 0.4:
				c.wait = randf_range(0.6, 2.5)
				if randf() < 0.5:
					c.v = c.v.rotated(randf_range(-1.5, 1.5))
		n.position = world.to3(c.p, 0.02 + (0.02 * absf(sin(c.t * 18.0)) if c.wait <= 0.0 else 0.0))
		n.rotation.y = atan2(c.v.x, c.v.y) + PI / 2.0      # crabs walk sideways

func _spawn() -> void:
	var p := Vector2.ZERO
	for i in 20:      # a spot on the lower beach
		p = Vector2(randf_range(-1300.0, 1300.0), randf_range(120.0, 560.0))
		if world.walkable(p) and world.n_of(p) > 0.78:
			break
	var n := _make()
	world.root.add_child(n)
	n.position = world.to3(p, 0.02)
	_crabs.append({"n": n, "p": p, "v": Vector2(randf_range(45.0, 80.0), 0).rotated(randf() * TAU), "wait": 0.0, "t": 0.0, "held": false})

static func _ball(r: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.5
	s.height = 1.0
	s.radial_segments = 10
	s.rings = 5
	mi.mesh = s
	mi.scale = r
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.5
	mi.material_override = m
	return mi

func _make() -> Node3D:
	var n := Node3D.new()
	var red := Color(0.86, 0.3, 0.18)
	var body := _ball(Vector3(0.34, 0.16, 0.26), red)
	body.position.y = 0.12
	n.add_child(body)
	for sx in [-1.0, 1.0]:
		var claw := _ball(Vector3(0.14, 0.1, 0.12), red.lightened(0.1))
		claw.position = Vector3(sx * 0.2, 0.13, 0.19)
		n.add_child(claw)
		var eye := _ball(Vector3(0.05, 0.08, 0.05), Color(0.1, 0.08, 0.08))
		eye.position = Vector3(sx * 0.07, 0.24, 0.1)
		n.add_child(eye)
		for k in 3:
			var leg := _ball(Vector3(0.16, 0.035, 0.035), red.darkened(0.15))
			leg.position = Vector3(sx * 0.22, 0.07, -0.08 + k * 0.07)
			leg.rotation.z = -sx * 0.5
			n.add_child(leg)
	return n

## The crab under a tap (island spot), or -1.
func hit(p: Vector2) -> int:
	for i in _crabs.size():
		if p.distance_to(_crabs[i].p) < 45.0:
			return i
	return -1

## Freezes the crab the castaway is going for; returns where to stand.
func hold(i: int) -> Vector2:
	_crabs[i].held = true
	_done_before = int(engine.stats.get("pastime:grab_crab", 0))
	return _crabs[i].p + Vector2(-40.0, 0)

## The grab finished (or was cancelled): the held crab is gone (caught) or runs again.
func release(caught: bool) -> void:
	for c in _crabs.duplicate():
		if c.held:
			if caught:
				c.n.queue_free()
				_crabs.erase(c)
			else:
				c.held = false

func held() -> bool:
	for c in _crabs:
		if c.held:
			return true
	return false
