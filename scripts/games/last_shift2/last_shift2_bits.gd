extends Node3D

## Last Shift 3D: everything small that flies or lies: drops, sparks, dust, steam (two MultiMeshes of cards) and
## the blood on floors and walls (one MultiMesh). One draw call each, whatever happens.

const Mats = preload("res://scripts/games/last_shift2/last_shift2_mats.gd")
const N_BITS := 220
const N_SOFT := 70
const N_BLOOD := 260

var mats
var _hard: MultiMeshInstance3D
var _soft: MultiMeshInstance3D
var _blood: MultiMeshInstance3D
var _air: Array = [[], []]      # the living bits of each kind
var _free: Array = [[], []]     # unused places
var _nblood := 0
var _wrap := 0
var _fixed := 0                 # the room's own blood: never painted over

func build(m) -> void:
	mats = m
	_hard = _make(N_BITS, m.shader(Mats.BITS.replace("BLEND", "blend_mix")), true)
	_soft = _make(N_SOFT, m.shader(Mats.BITS.replace("BLEND", "blend_mix")), true)
	for q in [_hard, _soft]:
		(q.material_override as ShaderMaterial).set_shader_parameter("tex", load(Mats.TEX + "puff.webp"))
	_blood = _make(N_BLOOD, m.shader(Mats.BLOOD), false)
	(_blood.material_override as ShaderMaterial).set_shader_parameter("tex", load(Mats.TEX + "blood.webp"))
	_blood.sorting_offset = -2.0
	for i in N_BITS:
		_free[0].append(i)
	for i in N_SOFT:
		_free[1].append(i)

func _make(n: int, sh: Shader, colors: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	if not colors:
		q.orientation = PlaneMesh.FACE_Y
	mm.mesh = q
	mm.instance_count = n
	for i in n:
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = sh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-5, -5, -5), Vector3(60, 20, 40))
	add_child(mi)
	return mi

func air(c: Color) -> void:
	for q in [_hard, _soft]:
		(q.material_override as ShaderMaterial).set_shader_parameter("air", c)

func clear() -> void:
	for k in 2:
		var mm: MultiMesh = [_hard, _soft][k].multimesh
		for p in _air[k]:
			_free[k].append(p.i)
			mm.set_instance_transform(p.i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
		_air[k].clear()
	for i in _nblood:
		_blood.multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
	_nblood = 0
	_wrap = 0
	_fixed = 0

func fix_blood() -> void:
	_fixed = _nblood
	_wrap = _nblood

## One bit. o: v velocity, g gravity, life, s size, s2 size at the end, c colour, soft, glow, floor (it lands), drag.
func bit(at: Vector3, o: Dictionary) -> void:
	var k := 1 if o.get("soft", false) else 0
	if _free[k].is_empty():
		return
	var i: int = _free[k].pop_back()
	var p := {"i": i, "p": at, "v": o.get("v", Vector3.ZERO), "g": o.get("g", 0.0), "t": 0.0, "life": o.get("life", 0.5), "s": o.get("s", 0.05), "s2": o.get("s2", o.get("s", 0.05)),
		"c": o.get("c", Color.WHITE), "drag": o.get("drag", 0.0), "floor": o.get("floor", false)}
	_air[k].append(p)
	var mm: MultiMesh = [_hard, _soft][k].multimesh
	mm.set_instance_custom_data(i, Color(1.0 if k == 1 else 0.0, o.get("glow", 0.0), randf(), 0))
	mm.set_instance_color(i, p.c)

func tick(dt: float) -> void:
	for k in 2:
		var mm: MultiMesh = [_hard, _soft][k].multimesh
		var alive: Array = []
		for p in _air[k]:
			p.t += dt
			var u: float = p.t / p.life
			if u >= 1.0 or (p.floor and p.p.y < 0.012):
				mm.set_instance_transform(p.i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
				_free[k].append(p.i)
				continue
			p.v.y -= p.g * dt
			p.v *= maxf(0.0, 1.0 - p.drag * dt)
			p.p += p.v * dt
			var s: float = lerpf(p.s, p.s2, u)
			mm.set_instance_transform(p.i, Transform3D(Basis().scaled(Vector3.ONE * s), p.p))
			var c: Color = p.c
			c.a *= (1.0 - u) if k == 0 else sin(PI * pow(u, 0.6))
			mm.set_instance_color(p.i, c)
			alive.append(p)
		_air[k] = alive

## A card of blood: cell 0-2 splat, 3-4 pool, 5-6 thrown (towards local +x), 7 smear.
func blood(at: Vector3, normal: Vector3, turn: float, w: float, d: float, cell: int, dry := 0.0) -> void:
	var i := _nblood
	if _nblood < N_BLOOD:
		_nblood += 1
	else:
		i = _wrap
		_wrap = _wrap + 1 if _wrap + 1 < N_BLOOD else _fixed
	var y := normal.normalized()
	var x := (Vector3.RIGHT if absf(y.x) < 0.8 else Vector3.BACK)
	x = (x - y * x.dot(y)).normalized()
	var q := Basis(x, y, x.cross(y)).rotated(y, turn)
	q = Basis(q.x * w, q.y, q.z * d)
	_blood.multimesh.set_instance_transform(i, Transform3D(q, at + y * (0.014 + 0.00006 * i)))
	_blood.multimesh.set_instance_custom_data(i, Color(cell, dry, 0, 0))
