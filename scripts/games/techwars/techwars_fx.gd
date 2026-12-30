extends Node3D

## TechWars: smoke, fire, sparks, tracers, beams, rings and flying scrap. All puffs are one draw call (a MultiMesh of
## squares, shader Look.PUFF); scrap is a second one; pieces of robots are real nodes that fall and lie still.
## Drawn anew every frame: lasting puffs (list `p`) plus whatever the world asks for this frame (streak, glow, ring, blob).

const Look = preload("res://scripts/games/techwars/techwars_look.gd")
enum {SMOKE, FIRE, STREAK, GLOW, RING, STAR, BLOB}
const FLOATS := 20

var cam: Camera3D
var room := 240                  # most lasting puffs at a time
var p: Array = []
var scrap: Array = []
var loose: Array = []            # robot pieces: {n, v, w, t, rest}
var _mm := MultiMesh.new()
var _buf := PackedFloat32Array()
var _n := 0
var _cap := 420
var _smm := MultiMesh.new()
var _rx := Vector3.RIGHT
var _ry := Vector3.UP
var _rz := Vector3.BACK

func setup(l: Dictionary, quality: int, real: bool) -> void:
	room = [170, 260, 420][quality]
	_cap = room + 190
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.use_custom_data = true
	_mm.mesh = q
	_mm.instance_count = _cap
	_buf.resize(_cap * FLOATS)
	var i := MultiMeshInstance3D.new()
	i.multimesh = _mm
	i.material_override = Look.plain(Look.PUFF, l)
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.custom_aabb = AABB(Vector3(-400, -50, -400), Vector3(800, 400, 800))
	i.material_override.render_priority = 10
	add_child(i)
	var m := Look.Maker.new()
	m.paint(Color.WHITE, 0.0, 1.0).plate(Vector3.ZERO, Vector3(1.0, 0.24, 0.7), 0.06, Vector2(0.6, 0.8))
	_smm.transform_format = MultiMesh.TRANSFORM_3D
	_smm.use_colors = true
	_smm.mesh = m.mesh()
	_smm.instance_count = 60
	_smm.visible_instance_count = 0
	var s := MultiMeshInstance3D.new()
	s.multimesh = _smm
	s.material_override = Look.surface(Look.HULL, l, real)
	s.custom_aabb = i.custom_aabb
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(s)

# ---------------------------------------------------------------- for this frame only

func begin() -> void:
	_n = 0
	var b := cam.global_transform.basis
	_rx = b.x
	_ry = b.y
	_rz = b.z

func _put(x: Vector3, y: Vector3, z: Vector3, o: Vector3, c: Color, kind: int, age: float, seed_: float, strong: float) -> void:
	if _n >= _cap:
		return
	var k := _n * FLOATS
	_n += 1
	_buf[k] = x.x; _buf[k + 1] = y.x; _buf[k + 2] = z.x; _buf[k + 3] = o.x
	_buf[k + 4] = x.y; _buf[k + 5] = y.y; _buf[k + 6] = z.y; _buf[k + 7] = o.y
	_buf[k + 8] = x.z; _buf[k + 9] = y.z; _buf[k + 10] = z.z; _buf[k + 11] = o.z
	_buf[k + 12] = c.r; _buf[k + 13] = c.g; _buf[k + 14] = c.b; _buf[k + 15] = c.a
	_buf[k + 16] = kind; _buf[k + 17] = age; _buf[k + 18] = seed_; _buf[k + 19] = strong

func streak(a: Vector3, b: Vector3, w: float, c: Color, strong: float = 1.0) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.01:
		return
	var mid := (a + b) * 0.5
	var side := d.cross(cam.global_position - mid)
	if side.length_squared() < 0.0001:
		side = _ry
	_put(d * 0.5, side.normalized() * w, _rz, mid, c, STREAK, 0.0, 0.0, strong)

func glow(o: Vector3, r: float, c: Color, strong: float = 1.0) -> void:
	_put(_rx * r, _ry * r, _rz, o, c, GLOW, 0.0, 0.0, strong)

func star(o: Vector3, r: float, c: Color, strong: float = 1.0) -> void:
	var a := randf() * TAU
	_put((_rx * cos(a) + _ry * sin(a)) * r, (_ry * cos(a) - _rx * sin(a)) * r, _rz, o, c, STAR, 0.0, randf(), strong)

func ring(o: Vector3, r: float, c: Color, strong: float = 1.0) -> void:
	_put(Vector3(r, 0, 0), Vector3(0, 0, r), Vector3.UP, o, c, RING, 0.0, 0.3, strong)

func blob(o: Vector3, r: float, strong: float) -> void:
	_put(Vector3(r, 0, 0), Vector3(0, 0, r), Vector3.UP, o, Color.BLACK, BLOB, 0.0, 0.0, strong)

# ---------------------------------------------------------------- lasting ones

## kind, place, speed, seconds, size at the start and the end, colour (a = opacity), pull (gravity), drag.
func puff(kind: int, o: Vector3, v: Vector3, life: float, r0: float, r1: float, c: Color, pull: float = 0.0, drag: float = 1.5, strong: float = 1.0) -> void:
	if p.size() >= room:
		p.pop_front()
	p.append([kind, o, v, 0.0, life, r0, r1, c, pull, drag, randf(), strong, randf() * TAU])

func sparks(o: Vector3, n: int, c: Color, v: float = 11.0, dir: Vector3 = Vector3.ZERO) -> void:
	for i in n:
		var d := Vector3(randfn(0, 1), randfn(0.3, 1), randfn(0, 1)).normalized()
		puff(STREAK, o, (d + dir) * v * randf_range(0.4, 1.2), randf_range(0.18, 0.55), 0.045, 0.02, c, 18.0, 1.0, 1.6)

func smoke(o: Vector3, n: int, r: float, c: Color, up: float = 1.6, life: float = 1.8) -> void:
	for i in n:
		var d := Vector3(randfn(0, 0.5), randf(), randfn(0, 0.5)) * r * 0.5
		puff(SMOKE, o + d, d * 0.7 + Vector3(0, up, 0), life * randf_range(0.7, 1.3), r * 0.5, r * 1.6, c, -0.3, 0.8)

func fire(o: Vector3, n: int, r: float, life: float = 0.5) -> void:
	for i in n:
		var d := Vector3(randfn(0, 0.45), randfn(0.15, 0.45), randfn(0, 0.45)) * r
		puff(FIRE, o + d * 0.4, d * 2.4, life * randf_range(0.6, 1.2), r * 0.45, r * randf_range(0.8, 1.15), Color(1, 0.5, 0.1, 0), -1.0, 3.5, 1.4)

func boom(o: Vector3, r: float, cold: Color = Color(0, 0, 0, 0)) -> void:
	var c := Color("ffb060") if cold.a == 0.0 else cold
	puff(GLOW, o, Vector3.ZERO, 0.22, r * 1.9, r * 2.6, c, 0.0, 0.0, 1.4)
	var n := clampi(int(2 + r * 0.8), 3, 8)
	if cold.a == 0.0:
		fire(o, n, r * 0.62, 0.55)
		smoke(o + Vector3(0, r * 0.2, 0), n - 1, r * 0.62, Color(0.10, 0.09, 0.085, 0.75), 2.2, 2.1)
	else:
		for i in n:
			puff(GLOW, o, Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * r, 0.35, r * 0.4, r * 0.7, c, 0.0, 3.0, 0.9)
	sparks(o, n * 2, c.lightened(0.3), 7.0 + r * 2.4)
	if o.y < r:
		puff(RING, Vector3(o.x, 0.12, o.z), Vector3.ZERO, 0.45, r * 0.4, r * 1.9, Color(c, 0.8), 0.0, 0.0, 0.7)

func dust(o: Vector3, r: float, n: int, c: Color) -> void:
	for i in n:
		var a := TAU * (i + randf()) / n
		var d := Vector3(cos(a), 0.12, sin(a))
		puff(SMOKE, o + d * r * 0.4, d * r * 1.8, randf_range(0.7, 1.4), r * 0.35, r * 0.95, Color(c, 0.6), -0.2, 2.6)

## Bits of metal that fly, bounce once or twice and lie there for a while.
func chips(o: Vector3, n: int, c: Color, r: float, v: float) -> void:
	for i in n:
		if scrap.size() >= 60:
			scrap.pop_front()
		var d := Vector3(randfn(0, 1), absf(randfn(0.8, 0.7)), randfn(0, 1)).normalized()
		scrap.append({"p": o, "v": d * v * randf_range(0.4, 1.1), "b": Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), "w": Vector3(randfn(0, 6), randfn(0, 6), randfn(0, 6)), "r": r * randf_range(0.4, 1.3), "c": Color(c.darkened(randf() * 0.5), 1.0), "t": randf_range(3.0, 7.0), "rest": false})

## A piece of a robot leaves its body.
func fling(n: Node3D, v: Vector3) -> void:
	var g := n.global_transform
	n.get_parent().remove_child(n)
	add_child(n)
	n.global_transform = g
	loose.append({"n": n, "v": v, "w": Vector3(randfn(0, 3), randfn(0, 3), randfn(0, 3)), "t": 0.0, "rest": false})
	while loose.size() > 14:
		loose.pop_front().n.queue_free()

func finish(dt: float) -> void:
	var i := 0
	while i < p.size():
		var q: Array = p[i]
		q[3] += dt
		var k: float = q[3] / q[4]
		if k >= 1.0:
			p[i] = p[p.size() - 1]
			p.pop_back()
			continue
		i += 1
		var v: Vector3 = q[2]
		v.y -= q[8] * dt
		v *= maxf(0.0, 1.0 - q[9] * dt)
		q[2] = v
		var o: Vector3 = q[1] + v * dt
		if o.y < 0.05 and q[0] == STREAK:
			o.y = 0.05
			q[2].y = -v.y * 0.4
		q[1] = o
		var kind: int = q[0]
		if kind == STREAK:
			streak(o - v * 0.03, o + v * 0.015, q[5], q[7], q[11] * (1.0 - k))
			continue
		var r: float = lerpf(q[5], q[6], 1.0 - (1.0 - k) * (1.0 - k))
		var s: float = q[11]
		if kind == GLOW or kind == RING:
			s *= 1.0 - k
		if kind == RING:
			_put(Vector3(r, 0, 0), Vector3(0, 0, r), Vector3.UP, o, q[7], RING, k, q[10], s)
		else:
			var a: float = q[12]
			var ca := cos(a) * r
			var sa := sin(a) * r
			_put(_rx * ca + _ry * sa, _ry * ca - _rx * sa, _rz, o, q[7], kind, k, q[10], s)
	_mm.visible_instance_count = _n
	if _n > 0:
		_mm.buffer = _buf
	i = 0
	while i < scrap.size():
		var c: Dictionary = scrap[i]
		c.t -= dt
		if c.t <= 0.0:
			scrap.remove_at(i)
			continue
		if not c.rest:
			c.v.y -= 20.0 * dt
			c.p += c.v * dt
			c.b = c.b.rotated(Vector3.RIGHT, c.w.x * dt).rotated(Vector3.UP, c.w.y * dt)
			if c.p.y < 0.12:
				c.p.y = 0.12
				c.v = Vector3(c.v.x * 0.5, -c.v.y * 0.35, c.v.z * 0.5)
				if absf(c.v.y) < 1.2:
					c.rest = true
		_smm.set_instance_transform(i, Transform3D(c.b.orthonormalized().scaled(Vector3.ONE * c.r * minf(1.0, c.t)), c.p))
		_smm.set_instance_color(i, c.c)
		i += 1
	_smm.visible_instance_count = scrap.size()
	for l in loose:
		if l.rest:
			continue
		l.t += dt
		l.v.y -= 20.0 * dt
		var n: Node3D = l.n
		n.global_position += l.v * dt
		n.rotation += l.w * dt
		if int(l.t * 14.0) != int((l.t - dt) * 14.0) and l.t < 1.2:
			puff(SMOKE, n.global_position, Vector3(0, 0.6, 0), 0.9, 0.3, 0.9, Color(0.08, 0.08, 0.08, 0.5))
		if n.global_position.y < 0.4:
			n.global_position.y = 0.4
			l.v = Vector3(l.v.x * 0.5, -l.v.y * 0.3, l.v.z * 0.5)
			l.w *= 0.5
			if l.v.length() < 1.6 or l.t > 5.0:
				l.rest = true

func clear() -> void:
	p.clear()
	scrap.clear()
	for l in loose:
		l.n.queue_free()
	loose.clear()
