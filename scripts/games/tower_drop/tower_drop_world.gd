extends Node3D

## Ball Drop Reloaded: the 3D pillar, its screw rings, the ball and the camera.
## Reads a tower_drop_helix.gd engine each frame. Rebuilt 2026-12-29 (owner: "work on the graphics"):
## eight worlds (tower_drop_looks.gd: colours + shaders with their own light, no lamps), one mesh and one
## draw call a ring, built as the ball gets near it, so a level and The Abyss cost the same.

const Helix = preload("res://scripts/games/tower_drop/tower_drop_helix.gd")
const Looks = preload("res://scripts/games/tower_drop/tower_drop_looks.gd")
const R_IN := 1.0          # pillar radius
const R_OUT := 2.7         # slab outer radius
const THICK := 0.32
const BEVEL := 0.07
const BALL_PATH := 1.85    # ball distance from the axis
const AHEAD := 9           # rings kept built below the ball
const SUB := 5             # flat pieces a slab's curve is made of

## The ball's trail (Shop): shape numbers as in Looks.SPRITE.
const TRAIL_N := 18
const SPRITES := 48

var engine
var pillar: Node3D         # turns with engine.angle
var rings := {}            # ring number -> its node
var ball: MeshInstance3D
var cam: Camera3D
var env: Environment
var cam_y := 0.0
var voodoo := false
var squash := 0.0
var broken := {}           # ring number -> seconds since the ball dropped past it (it shatters away)
const BREAK_T := 0.8
## Neon look (owner's picture, 2026-12-02): dark glassy slabs, glowing rims alternating cyan /
## magenta, orange trap slabs with red spikes, a dark circuit pillar, bloom. It is world 0 now.

var world := -1            # the world on screen (Looks.WORLDS)
var slab_mat: ShaderMaterial
var pillar_mat: ShaderMaterial
var sky_mat: ShaderMaterial
var ball_mat: ShaderMaterial
var motes: MultiMeshInstance3D
var motes_mat: ShaderMaterial
var gem_mat: ShaderMaterial
var gem_mesh: ArrayMesh
var column: MeshInstance3D
var sprites: MultiMesh
var laser: MeshInstance3D
var sparks: CPUParticles3D
var shards: CPUParticles3D
var bursts: CPUParticles3D
var splats: Array = []     # [node, material, age]
var trail: Array = []      # places the ball was, turning with the pillar: [angle, y]
var trail_shape := 0
var trail_cols := [Color("ffffff"), Color("ff5c3d")]
var plain_ball := true     # the free ball / trail: Skull Mode gives them its own look, bought ones keep theirs
var plain_trail := true
var pat := 0
var ball_a := Color.WHITE
var ball_b := Color("ff5c3d")
var hit := Vector4(0, 0, 0, 9)
var kick := 0.0            # camera shake
var rush := 0.0            # 0..1: falling fast
var fire := 0.0
var flash := 0.0
var flash_in := 3.0
var spin := 0.0

## Built-in Intel chips: no glow, fewer specks, the 3D view at half a million dots at most.
static func is_weak() -> bool:
	var gpu := RenderingServer.get_video_adapter_name()
	return "Intel" in gpu and ("UHD" in gpu or "HD Graphics" in gpu)

## How finely the 3D picture is drawn in a view of `px` pixels (the texts over it stay sharp).
func fit_view(vp: SubViewport, px: Vector2) -> void:
	var most := 420000.0 if is_weak() else 2600000.0
	vp.scaling_3d_scale = clampf(sqrt(most / maxf(px.x * px.y, 1.0)), 0.45, 1.0)

func setup(e) -> void:
	engine = e
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	# Glow loses the Vulkan device on older Adreno drivers (Adreno 618 / Galaxy A52,
	# 2020 driver: the app dies ~10 s into play, 2026-12-06), so those phones go without it.
	var gpu_name := RenderingServer.get_video_adapter_name()
	env.glow_enabled = not ("Adreno" in gpu_name and gpu_name.to_int() < 700) and not is_weak()
	env.glow_intensity = 0.7
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 0.95
	# The browser's renderer shows deeper darks by itself; the others get the same punch here.
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		env.adjustment_enabled = true
		env.adjustment_brightness = 0.95
		env.adjustment_contrast = 1.16
		env.adjustment_saturation = 1.18
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	cam = Camera3D.new()
	cam.fov = 58
	cam.far = 90.0
	add_child(cam)
	cam.current = true
	var back := MeshInstance3D.new()   # the backdrop: a sheet far behind everything, painted by the screen's own coordinates
	var qm := QuadMesh.new()
	qm.size = Vector2(320, 200)
	back.mesh = qm
	back.position.z = -80.0
	back.name = "Back"
	cam.add_child(back)
	pillar = Node3D.new()
	add_child(pillar)
	column = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = R_IN
	cm.bottom_radius = R_IN
	cm.height = 40.0
	cm.radial_segments = 40
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	column.mesh = cm
	pillar.add_child(column)
	ball = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = Helix.BALL_R
	sm.height = Helix.BALL_R * 2.0
	sm.radial_segments = 40
	sm.rings = 20
	ball.mesh = sm
	add_child(ball)
	ball_mat = Looks.mat("ball")
	ball.material_override = ball_mat
	motes = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = QuadMesh.new()
	mm.instance_count = 40 if is_weak() else 90
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
	motes.multimesh = mm
	motes.custom_aabb = AABB(Vector3(-500, -5000, -500), Vector3(1000, 6000, 1000))
	motes_mat = Looks.mat("motes")
	motes.material_override = motes_mat
	add_child(motes)
	var sp := MultiMeshInstance3D.new()
	sprites = MultiMesh.new()
	sprites.transform_format = MultiMesh.TRANSFORM_3D
	sprites.use_colors = true
	sprites.use_custom_data = true
	sprites.mesh = QuadMesh.new()
	sprites.instance_count = SPRITES
	sp.multimesh = sprites
	sp.custom_aabb = AABB(Vector3(-500, -5000, -500), Vector3(1000, 6000, 1000))
	sp.material_override = Looks.mat("sprite")
	add_child(sp)
	gem_mesh = _gem()
	gem_mat = Looks.mat("gem")
	laser = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(6.8, 6.8)
	laser.mesh = pm
	laser.material_override = Looks.mat("laser")
	laser.visible = false
	add_child(laser)
	sparks = _particles(10, 0.45, Vector3(0.05, 0.05, 0.05), 2.6, -9.0)
	shards = _particles(16, 0.8, Vector3(0.20, 0.07, 0.16), 3.6, -14.0)
	bursts = _particles(60, 1.4, Vector3(0.09, 0.09, 0.02), 7.0, -7.0)
	set_ball_colors(Color.WHITE, Color("ff5c3d"))

func _particles(n: int, life: float, box: Vector3, speed: float, fall: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = n
	p.lifetime = life
	p.local_coords = false
	var bm := BoxMesh.new()
	bm.size = box
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	bm.material = m
	p.mesh = bm
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = speed * 0.45
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, fall, 0)
	p.angular_velocity_min = -400.0
	p.angular_velocity_max = 400.0
	p.particle_flag_rotate_y = true
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(0.6, 0.8))
	c.add_point(Vector2(1, 0))
	p.scale_amount_curve = c
	add_child(p)
	return p

func _puff(p: CPUParticles3D, at: Vector3, c: Color) -> void:
	p.position = at
	p.color = c if not voodoo else Color("39ff88").lerp(c, 0.25)
	p.restart()
	p.emitting = true

func set_voodoo(on: bool) -> void:
	voodoo = on
	if env == null:
		return
	_dress(world if world >= 0 else 0)
	set_ball_colors(ball_a, ball_b, pat)

## Puts on a world's look: its shaders and colours. The rings keep their meshes.
func _dress(w: int) -> void:
	world = w
	var d: Dictionary = Looks.WORLDS[w]
	slab_mat = Looks.mat("slab", w)
	pillar_mat = Looks.mat("pillar", w)
	sky_mat = Looks.mat("sky", w)
	for m in [slab_mat, pillar_mat, sky_mat]:
		Looks.paint(m, w, voodoo)
		m.set_shader_parameter("ball_col", _light())
	pillar_mat.set_shader_parameter("rim_a", Color(str(d.a)))
	pillar_mat.set_shader_parameter("rim_b", Color(str(d.b)))
	(cam.get_node("Back") as MeshInstance3D).material_override = sky_mat
	column.material_override = pillar_mat
	ball_mat.set_shader_parameter("key_col", Color(str(d.key)))
	ball_mat.set_shader_parameter("low_col", Color(str(d.low)))
	motes_mat.set_shader_parameter("tint", Color(str(d.mote)) if not voodoo else Color("39ff88"))
	motes_mat.set_shader_parameter("drift", float(d.drift))
	motes_mat.set_shader_parameter("size", float(d.size))
	for i in rings:
		if not broken.has(i):
			(rings[i].get_child(0) as MeshInstance3D).material_override = slab_mat

func set_ball_colors(a: Color, b: Color, pattern: int = 0) -> void:
	ball_a = a
	ball_b = b
	pat = pattern
	var sk := voodoo and plain_ball
	ball_mat.set_shader_parameter("col_a", a if not sk else Color("f0e8ff"))
	ball_mat.set_shader_parameter("col_b", b if not sk else Color("39ff88"))
	ball_mat.set_shader_parameter("pat", pattern if not sk else 15)
	for m in [slab_mat, pillar_mat]:
		if m:
			m.set_shader_parameter("ball_col", _light())

## The light the ball throws: its brighter colour, never so dark that it gives none.
func _light() -> Color:
	var c := ball_a if ball_a.get_luminance() > ball_b.get_luminance() else ball_b
	return c.lerp(Color.WHITE, 0.25)

func set_trail(shape: int, cols: Array) -> void:
	trail_shape = shape
	trail_cols = cols

## Puts up the engine's level (or The Abyss) from the top.
func rebuild() -> void:
	for i in rings:
		rings[i].queue_free()
	rings.clear()
	broken.clear()
	splats.clear()
	trail.clear()
	hit.w = 9.0
	fire = 0.0
	rush = 0.0
	kick = 0.0
	_dress(int(engine.world))
	set_ball_colors(ball_a, ball_b, pat)
	cam_y = engine.y
	for i in range(int(engine.next_ring), mini(engine.rings.size(), int(engine.next_ring) + AHEAD)):
		_build_ring(i)
	_sync(0.0)

func _build_ring(i: int) -> void:
	var r: Dictionary = engine.rings[i]
	var rn := Node3D.new()
	rn.position.y = engine.ring_top(i) - THICK
	pillar.add_child(rn)
	var mi := MeshInstance3D.new()
	mi.mesh = _ring_mesh(i, r.segs)
	mi.material_override = slab_mat
	mi.extra_cull_margin = 4.0
	rn.add_child(mi)
	if int(r.item) == Helix.GEM:
		var g := MeshInstance3D.new()
		g.mesh = gem_mesh
		g.material_override = gem_mat
		g.name = "Gem"
		var a := (float(r.seg) + 0.5) * Helix.SEG_W
		g.position = Vector3(sin(a) * BALL_PATH, THICK + Helix.GEM_UP, cos(a) * BALL_PATH)
		rn.add_child(g)
	rings[i] = rn

# ---------- meshes ----------

var _v: PackedVector3Array
var _n: PackedVector3Array
var _u: PackedVector2Array
var _w: PackedVector2Array
var _c: PackedColorArray

## A triangle facing `n`, whatever order its corners come in (Godot's front is clockwise).
func _tri(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, w: Vector2, col: Color) -> void:
	var flip := (b - a).cross(c - a).dot(na + nb + nc) > 0.0
	_v.append(a)
	_n.append(na)
	_u.append(ua)
	if flip:
		_v.append(c)
		_v.append(b)
		_n.append(nc)
		_n.append(nb)
		_u.append(uc)
		_u.append(ub)
	else:
		_v.append(b)
		_v.append(c)
		_n.append(nb)
		_n.append(nc)
		_u.append(ub)
		_u.append(uc)
	for k in 3:
		_w.append(w)
		_c.append(col)

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n0: Vector3, n1: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2, w: Vector2, col: Color) -> void:
	_tri(a, b, c, n0, n1, n1, ua, ub, uc, w, col)
	_tri(a, c, d, n0, n1, n0, ua, uc, ud, w, col)

static func _dir(a: float) -> Vector3:
	return Vector3(sin(a), 0, cos(a))

## One ring: every slab that is there, its spikes, and the collar round the pillar.
func _ring_mesh(i: int, segs: PackedInt32Array) -> ArrayMesh:
	_v = PackedVector3Array()
	_n = PackedVector3Array()
	_u = PackedVector2Array()
	_w = PackedVector2Array()
	_c = PackedColorArray()
	var d: Dictionary = Looks.WORLDS[int(engine.rings[i].world)]
	var rim := Color(str(d.a if i % 2 == 0 else d.b)).srgb_to_linear()
	var up := Vector3(0, THICK, 0)
	for k in Helix.SEGS:
		var kind: int = segs[k]
		if kind == Helix.GAP:
			continue
		var col := Color(rim, fposmod(sin(float(i) * 12.9 + float(k) * 78.2) * 43758.5, 1.0))
		var a0 := float(k) * Helix.SEG_W
		for j in SUB:
			var f0 := float(j) / SUB
			var f1 := float(j + 1) / SUB
			var d0 := _dir(a0 + Helix.SEG_W * f0)
			var d1 := _dir(a0 + Helix.SEG_W * f1)
			# fract() of a slab's far end must not jump to the next slab's 0.
			var u0 := float(k) + f0
			var u1 := float(k) + minf(f1, 0.9995)
			_quad(d0 * R_IN + up, d1 * R_IN + up, d1 * (R_OUT - BEVEL) + up, d0 * (R_OUT - BEVEL) + up, Vector3.UP, Vector3.UP,
				Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, 1), Vector2(u0, 1), Vector2(kind, 0), col)
			var b0 := (d0 + Vector3.UP).normalized()
			var b1 := (d1 + Vector3.UP).normalized()
			var low := Vector3(0, THICK - BEVEL, 0)
			_quad(d0 * (R_OUT - BEVEL) + up, d1 * (R_OUT - BEVEL) + up, d1 * R_OUT + low, d0 * R_OUT + low, b0, b1,
				Vector2(u0, 1), Vector2(u1, 1), Vector2(u1, 1), Vector2(u0, 1), Vector2(kind, 1), col)
			_quad(d0 * R_OUT + low, d1 * R_OUT + low, d1 * (R_OUT - 0.05), d0 * (R_OUT - 0.05), d0, d1,
				Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, 1), Vector2(u0, 1), Vector2(kind, 2), col)
		# The slab's ends, only where nothing stands against them. A shutter's neighbours show theirs too: it slides away.
		for e in [[0.0, k - 1, -1.0], [1.0, k + 1, 1.0]]:
			var nb: int = segs[posmod(int(e[1]), Helix.SEGS)]
			if nb != Helix.GAP and nb != Helix.DOOR and kind != Helix.DOOR:
				continue
			var ea := a0 + Helix.SEG_W * float(e[0])
			var ed := _dir(ea)
			var en := Vector3(cos(ea), 0, -sin(ea)) * float(e[2])
			var ub := float(k) + 0.02
			var ut := float(k) + 0.98
			_quad(ed * R_IN, ed * R_IN + up, ed * (R_OUT - 0.02) + up, ed * (R_OUT - 0.02), en, en,
				Vector2(ub, 0), Vector2(ut, 0), Vector2(ut, 1), Vector2(ub, 1), Vector2(kind, 3), col)
		if kind == Helix.TRAP:
			for s in [[0.16, 1.55, 0.30], [0.16, 2.25, 0.42], [0.5, 1.30, 0.26], [0.5, 1.88, 0.50], [0.5, 2.42, 0.30], [0.84, 1.55, 0.34], [0.84, 2.25, 0.38]]:
				_cone(_dir(a0 + Helix.SEG_W * float(s[0])) * float(s[1]) + up, 0.13, float(s[2]), Vector2(kind, 4), k, col)
		elif kind == Helix.ZAP:   # the two posts the current jumps between
			for s in [[0.10, 2.50], [0.90, 2.50]]:
				_cone(_dir(a0 + Helix.SEG_W * float(s[0])) * float(s[1]) + up, 0.07, 0.24, Vector2(kind, 4), k, col)
	# The collar.
	var cc := Color(rim, 0.5)
	for j in 24:
		var d0 := _dir(TAU * j / 24.0)
		var d1 := _dir(TAU * (j + 1) / 24.0)
		var ro := R_IN + 0.09
		var y0 := Vector3(0, -0.10, 0)
		var y1 := Vector3(0, THICK + 0.10, 0)
		_quad(d0 * ro + y0, d1 * ro + y0, d1 * ro + y1, d0 * ro + y1, d0, d1, Vector2(0.5, 0), Vector2(0.5, 0), Vector2(0.5, 1), Vector2(0.5, 1), Vector2(0, 5), cc)
		_quad(d0 * ro + y1, d1 * ro + y1, d1 * R_IN + y1, d0 * R_IN + y1, Vector3.UP, Vector3.UP, Vector2(0.5, 1), Vector2(0.5, 1), Vector2(0.5, 1), Vector2(0.5, 1), Vector2(0, 5), cc)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _v
	arr[Mesh.ARRAY_NORMAL] = _n
	arr[Mesh.ARRAY_TEX_UV] = _u
	arr[Mesh.ARRAY_TEX_UV2] = _w
	arr[Mesh.ARRAY_COLOR] = _c
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh

func _cone(foot: Vector3, r: float, h: float, w: Vector2, k: int, col: Color) -> void:
	var tip := foot + Vector3(0, h, 0)
	for q in 5:
		var a := _dir(TAU * q / 5.0) * r
		var b := _dir(TAU * (q + 1) / 5.0) * r
		var n := (a + b).normalized() * 0.92 + Vector3(0, 0.38, 0)
		_tri(foot + a, foot + b, tip, n, n, n, Vector2(k + 0.5, 0), Vector2(k + 0.5, 0), Vector2(k + 0.5, 1), w, col)

## A cut crystal: six sides, a point at each end, flat faces.
static func _gem() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in 6:
		var a := _dir(TAU * q / 6.0) * 0.20
		var b := _dir(TAU * (q + 1) / 6.0) * 0.20
		for t in [[Vector3(0, 0.36, 0), a, b, 0.5], [Vector3(0, -0.36, 0), a, b, -0.5]]:
			var n: Vector3 = ((a + b).normalized() + Vector3(0, float(t[3]), 0)).normalized()
			var vs := [t[0], t[1], t[2]] if (Vector3(t[1]) - Vector3(t[0])).cross(Vector3(t[2]) - Vector3(t[0])).dot(n) < 0.0 else [t[0], t[2], t[1]]
			for v in vs:
				st.set_normal(n)
				st.add_vertex(v)
	return st.commit()

# ---------- what happens ----------

func bump() -> void:
	squash = 0.22

## The engine's events, shown. `at` = where the ball is.
func show_event(ev: String) -> void:
	var at := ball_at()
	var foot := at - Vector3(0, Helix.BALL_R - 0.03, 0)
	match ev:
		"bounce", "crack", "boost":
			bump()
			hit = Vector4(foot.x, foot.y, foot.z, 0.0)
			_puff(sparks, foot, _light() if ev != "boost" else Color("3dff62"))
			if ev == "crack":
				_puff(shards, foot, Color(str(Looks.WORLDS[world].slab)).lightened(0.25))
				_remake(engine.broke)
			elif ev == "bounce":
				_splat()
		"trap", "zap":
			bump()
			hit = Vector4(foot.x, foot.y, foot.z, 0.0)
			kick = 0.5
			_puff(sparks, foot, Color("ff4a1e") if ev == "trap" else Color("b8d4ff"))
		"smash":
			kick = 0.35
			_puff(shards, at, Color(str(Looks.WORLDS[world].a)))
		"warp":
			_puff(bursts, at, Color("9a6aff"))
		"gem", "heart", "shield":
			_puff(sparks, at, Color({"gem": "5affee", "heart": "ff5a8a", "shield": "6ab8ff"}[ev]))
		"goal":
			bump()
			hit = Vector4(foot.x, foot.y, foot.z, 0.0)
			_puff(bursts, at, Color("ffd24a"))
		"laser":
			kick = 0.6
			_puff(bursts, at, Color("ff3a1a"))
		"world":
			_dress(int(engine.world))

func _remake(i: int) -> void:
	if rings.has(i):
		(rings[i].get_child(0) as MeshInstance3D).mesh = _ring_mesh(i, engine.rings[i].segs)

func _splat() -> void:
	var i: int = engine.next_ring
	if not rings.has(i) or int(engine.rings[i].segs[engine.seg_index(i, engine.angle)]) == Helix.DOOR:
		return
	var q := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.0, 1.0)
	q.mesh = pm
	var m := Looks.mat("splat")
	m.set_shader_parameter("tint", _light() if not voodoo else Color("39ff88"))
	m.set_shader_parameter("own", randf())
	q.material_override = m
	var a: float = -(engine.angle + float(engine.rings[i].twist) + float(engine.rings[i].rot))
	q.position = _dir(a) * BALL_PATH + Vector3(0, THICK + 0.012, 0)
	rings[i].add_child(q)
	splats.append([q, m, 0.0])
	if splats.size() > 6:
		var old: Array = splats.pop_front()
		if is_instance_valid(old[0]):
			old[0].queue_free()

func ball_at() -> Vector3:
	return Vector3(0, engine.y, BALL_PATH)

func _process(delta: float) -> void:
	_sync(delta)

func _sync(delta: float) -> void:
	if engine == null or slab_mat == null:
		return
	squash = maxf(0.0, squash - delta)
	kick = maxf(0.0, kick - delta)
	hit.w += delta
	var nr: int = engine.next_ring
	var fall: float = clampf((-engine.vy - 9.0) / 9.0, 0.0, 1.0) if not engine.over else 0.0
	rush = lerpf(rush, fall, minf(1.0, delta * 6.0))
	fire = lerpf(fire, 1.0 if engine.streak >= 3 or engine.warping > 0 else 0.0, minf(1.0, delta * 9.0))
	pillar.rotation.y = engine.angle
	# Build what comes into reach, one ring a frame; drop what is gone.
	for i in range(nr, mini(engine.rings.size(), nr + AHEAD)):
		if not rings.has(i):
			_build_ring(i)
			break
	for i in rings.keys():
		var rn: Node3D = rings[i]
		var r: Dictionary = engine.rings[i]
		# Rings the ball has dropped past shatter away (owner 2026-12-02: the floors above go):
		# they burst outward and up, then vanish. Was: kept one passed ring visible.
		if i < nr:
			var mi := rn.get_child(0) as MeshInstance3D
			if not broken.has(i):
				broken[i] = 0.0
				mi.material_override = slab_mat.duplicate()
				for c in rn.get_children():
					if c != mi:
						c.visible = false
			broken[i] += delta
			if broken[i] >= BREAK_T:
				broken.erase(i)
				rings.erase(i)
				rn.queue_free()
			else:
				(mi.material_override as ShaderMaterial).set_shader_parameter("burst", maxf(0.001, float(broken[i]) / BREAK_T))
			continue
		rn.rotation.y = float(r.twist) + float(r.rot)
		var g := rn.get_node_or_null("Gem") as Node3D
		if g:
			g.visible = int(r.item) == Helix.GEM
			g.rotation.y = engine.clock * 2.0 + i
			g.position.y = THICK + Helix.GEM_UP + sin(engine.clock * 2.4 + i) * 0.06
	for s in splats:
		s[2] += delta
		s[1].set_shader_parameter("age", s[2])
	# The ball: squashed on landing, stretched when it falls fast.
	var sq := sin(squash / 0.22 * PI) * 0.26 if squash > 0.0 else 0.0
	var st: float = clampf(-engine.vy * 0.012, 0.0, 0.22)
	ball.position = ball_at()
	ball.scale = Vector3(1.0 + sq - st * 0.4, 1.0 - sq + st, 1.0 + sq - st * 0.4)
	spin += delta * (1.6 + absf(engine.vy) * 0.25)
	var face := voodoo and plain_ball   # the skull looks at you
	ball.rotation.x = -0.45 if face else spin * 0.6
	ball.rotation.y = 0.0 if face else spin * 0.23
	ball_mat.set_shader_parameter("fire", fire)
	# The camera only follows the ball down, never back up on a bounce.
	var target: float = minf(cam_y, engine.y)
	cam_y = target if delta == 0.0 else lerpf(cam_y, target, minf(1.0, delta * 8.0))
	var sh := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * kick * 0.28
	cam.position = Vector3(0, cam_y + 4.6, 8.6) + sh
	cam.look_at(Vector3(0, cam_y - 0.8, 0.6) + sh * 0.5)
	# The whole ring fits across, on a long narrow phone too.
	var vs := get_viewport().get_visible_rect().size
	var asp := vs.x / maxf(1.0, vs.y)
	cam.fov = maxf(58.0, rad_to_deg(2.0 * atan(3.05 / (9.3 * maxf(asp, 0.2))))) + rush * 7.0
	column.position.y = cam_y - 10.0
	var bp := ball_at()
	flash = maxf(0.0, flash - delta * 2.6)
	flash_in -= delta
	if flash_in <= 0.0:
		flash_in = randf_range(2.5, 6.0)
		flash = 1.0
	for m in [slab_mat, pillar_mat]:
		m.set_shader_parameter("ball_pos", bp)
		m.set_shader_parameter("cam_y", cam_y)
	slab_mat.set_shader_parameter("hit", hit)
	slab_mat.set_shader_parameter("zap", engine.zap())
	slab_mat.set_shader_parameter("door", engine.door())
	sky_mat.set_shader_parameter("depth_m", -cam_y)
	sky_mat.set_shader_parameter("rush", rush)
	sky_mat.set_shader_parameter("flash", flash if world == Helix.WORLD_STORM else 0.0)
	motes_mat.set_shader_parameter("cam_y", cam_y)
	laser.visible = engine.endless and engine.laser < engine.y + 12.0
	laser.position.y = engine.laser if laser.visible else 0.0
	_sync_sprites(delta, bp)

var _k := 0

func _sprite(at: Vector3, size: float, c: Color, shape: float, turn := 0.0) -> void:
	if _k >= SPRITES:
		return
	sprites.set_instance_transform(_k, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), at))
	sprites.set_instance_color(_k, c)
	sprites.set_instance_custom_data(_k, Color(shape, turn, float(_k) * 0.13, 0))
	_k += 1

## Trail, glow round the ball, crystals' shine, hearts and shields: one MultiMesh.
func _sync_sprites(delta: float, bp: Vector3) -> void:
	_k = 0
	if delta > 0.0:
		trail.push_front([engine.angle, engine.y])
		if trail.size() > TRAIL_N:
			trail.pop_back()
	var hot := fire > 0.3
	var ca: Color = trail_cols[0] if not (voodoo and plain_trail) else Color("8a5cff")
	var cb: Color = trail_cols[1] if not (voodoo and plain_trail) else Color("39ff88")
	if hot:
		ca = Color("ffd24a")
		cb = Color("ff3a0a")
	for i in range(1, trail.size()):
		var t := float(i) / TRAIL_N
		var a: float = engine.angle - float(trail[i][0])
		var away: float = absf(float(trail[i][1]) - bp.y) + absf(a) * BALL_PATH
		if away < 0.10:
			continue
		var at := Vector3(sin(a) * BALL_PATH, float(trail[i][1]), cos(a) * BALL_PATH)
		var c := ca.lerp(cb, t)
		c.a = (1.0 - t) * (0.55 if not hot else 0.9)
		var sh := 5 if hot else trail_shape
		if sh != 0 and sh != 5:
			if i % 2 == 0:
				continue
			c.a = 1.0 - t
			at += Vector3(sin(i * 5.1), 0.0, cos(i * 3.7)) * 0.16
		_sprite(at, (0.62 if sh in [0, 5] else 0.36) * (1.0 - t * 0.7), c, sh, i * 0.7)
	var glow := _light() if not hot else Color("ff8a2a")
	_sprite(bp, 1.5 if not hot else 2.2, Color(glow, 0.40 if not hot else 0.75), 0)
	if engine.shield:
		_sprite(bp, 1.05 + 0.05 * sin(engine.clock * 6.0), Color("6ab8ff"), 2)
	for i in rings:
		var r: Dictionary = engine.rings[i]
		if int(r.item) == Helix.NONE or broken.has(i):
			continue
		var a: float = engine.angle + float(r.twist) + float(r.rot) + (float(r.seg) + 0.5) * Helix.SEG_W
		var at := Vector3(sin(a) * BALL_PATH, engine.ring_top(i) + Helix.GEM_UP, cos(a) * BALL_PATH)
		if cos(a) < -0.45:   # behind the pillar
			continue
		var f: float = clampf(1.0 - float(i - engine.next_ring) / 7.0, 0.0, 1.0)
		match int(r.item):
			Helix.GEM:
				_sprite(at, 1.5, Color(0.25, 0.95, 1.0, 0.6 * f), 0)
				_sprite(at + Vector3(0.05, 0.16, 0.1), 0.5 * absf(sin(engine.clock * 1.9 + i)), Color(1, 1, 1, f), 6)
			Helix.HEART:
				_sprite(at, 0.62 + 0.05 * sin(engine.clock * 5.0), Color(1.0, 0.25, 0.45, f), 3)
			Helix.SHIELD:
				_sprite(at, 0.62 + 0.05 * sin(engine.clock * 4.0), Color(0.35, 0.65, 1.0, f), 4)
	for j in range(_k, SPRITES):
		sprites.set_instance_transform(j, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.0001), Vector3(0, -99999, 0)))
