extends Node3D

## Moon Lander RELOADED: smoke, dust, sparks and pieces. Two pools of soft discs (see-through and glowing), each
## one draw call, moved here; pieces are a few tumbling boxes. Everything runs on `tick`.

const MAX := 150

var _soft: MultiMesh
var _glow: MultiMesh
var _ps: Array = [[], []]        # per pool: [pos, vel, age, life, size0, size1, colour, drag, fall]
var _bits: Array = []            # [node, vel, spin, age]
static var _disc: Texture2D

static func disc() -> Texture2D:
	if _disc == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.13), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		_disc = t
	return _disc

static var _aura: GradientTexture2D

## A shine that dies away to nothing long before its edge (a plain disc shows as a circle on a dark sky).
static func aura() -> Texture2D:
	if _aura == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.12, 0.3, 0.5, 0.75, 1.0])
		g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.62), Color(1, 1, 1, 0.25), Color(1, 1, 1, 0.09), Color(1, 1, 1, 0.02), Color(1, 1, 1, 0.0)])
		_aura = GradientTexture2D.new()
		_aura.gradient = g
		_aura.fill = GradientTexture2D.FILL_RADIAL
		_aura.fill_from = Vector2(0.5, 0.5)
		_aura.fill_to = Vector2(1.0, 0.5)
		_aura.width = 128
		_aura.height = 128
	return _aura

static func soft_mat(add: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if add else BaseMaterial3D.BLEND_MODE_MIX
	m.albedo_texture = disc()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _ready() -> void:
	for k in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		var q := QuadMesh.new()
		q.size = Vector2(1, 1)
		mm.mesh = q
		mm.instance_count = MAX
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = soft_mat(k == 1)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-200, -100, -100), Vector3(700, 500, 200))
		add_child(mi)
		if k == 0:
			_soft = mm
		else:
			_glow = mm

func clear() -> void:
	_ps = [[], []]
	for b in _bits:
		b[0].queue_free()
	_bits = []

func puff(glow: bool, at: Vector3, vel: Vector3, life: float, s0: float, s1: float, col: Color, drag := 1.5, fall := 0.0) -> void:
	var l: Array = _ps[1 if glow else 0]
	if l.size() >= MAX:
		l.pop_front()
	l.append([at, vel, 0.0, life, s0, s1, col, drag, fall])

## A ring of dust along the ground.
func ring(at: Vector3, col: Color, n: int, speed: float) -> void:
	for i in n:
		var a := randf() * TAU
		var v := Vector3(cos(a) * speed * randf_range(0.5, 1.2), randf_range(0.6, 2.4), sin(a) * speed * 0.45)
		puff(false, at + Vector3(v.x * 0.06, 0.2, 1.4 + v.z * 0.05), v, randf_range(0.7, 1.5), 0.8, randf_range(2.6, 4.6), col, 2.2)

func sparks(at: Vector3, col: Color, n: int, speed: float) -> void:
	for i in n:
		var v := Vector3(randf_range(-1, 1), randf_range(-0.4, 1.2), randf_range(-0.2, 0.6)).normalized() * speed * randf_range(0.3, 1.0)
		puff(true, at + Vector3(0, 0, 1.5), v, randf_range(0.35, 0.95), randf_range(0.3, 0.6), 0.08, col, 0.6, 9.0)

func boom(at: Vector3, col: Color) -> void:
	puff(true, at + Vector3(0, 0, 2.5), Vector3.ZERO, 0.28, 6.0, 17.0, Color(1.0, 0.92, 0.7, 1.0))
	for i in 16:
		var v := Vector3(randf_range(-1, 1), randf_range(-0.3, 1.0), randf_range(-0.2, 0.5)) * 9.0
		puff(true, at + Vector3(0, 0, 2.0), v, randf_range(0.4, 0.9), 2.2, 4.4, Color(1.0, randf_range(0.35, 0.65), 0.12, 0.8), 3.0)
		puff(false, at + Vector3(0, 0, 1.0), v * 0.8 + Vector3(0, 2.5, 0), randf_range(1.2, 2.6), 1.6, 6.5, Color(0.10, 0.09, 0.10, 0.6), 2.0, -1.6)
	sparks(at, Color(1.0, 0.75, 0.35), 34, 24.0)
	for i in 11:
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(randf_range(0.2, 0.9), randf_range(0.15, 0.6), randf_range(0.1, 0.5))
		m.mesh = b
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col if i % 3 else Color("4a4e5a")
		mat.metallic = 0.4
		mat.roughness = 0.4
		m.material_override = mat
		m.position = at
		add_child(m)
		_bits.append([m, Vector3(randf_range(-11, 11), randf_range(3, 17), randf_range(0, 5)), Vector3(randf(), randf(), randf()) * 9.0, 0.0])

func tick(dt: float, floor_at: Callable, fall: float) -> void:
	for k in 2:
		var l: Array = _ps[k]
		var mm: MultiMesh = _glow if k else _soft
		var n := 0
		var keep: Array = []
		for p in l:
			p[2] += dt
			var t: float = p[2] / p[3]
			if t >= 1.0:
				continue
			p[1] *= maxf(0.0, 1.0 - p[7] * dt)
			p[1].y -= p[8] * dt
			p[0] += p[1] * dt
			keep.append(p)
			var s := lerpf(p[4], p[5], sqrt(t))
			mm.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3(s, s, s)), p[0]))
			var c: Color = p[6]
			c.a *= (1.0 - t) * (1.0 if k else minf(1.0, t * 8.0))
			mm.set_instance_color(n, c)
			n += 1
		_ps[k] = keep
		mm.visible_instance_count = n
	var left: Array = []
	for b in _bits:
		b[3] += dt
		if b[3] > 4.0:
			b[0].queue_free()
			continue
		b[1].y -= fall * dt
		var at: Vector3 = b[0].position + b[1] * dt
		var g: float = floor_at.call(at.x) + 0.15
		if at.y < g:
			at.y = g
			b[1] = Vector3(b[1].x * 0.55, absf(b[1].y) * 0.35, b[1].z * 0.3)
			b[2] *= 0.6
		b[0].position = at
		b[0].rotation += b[2] * dt
		left.append(b)
	_bits = left
