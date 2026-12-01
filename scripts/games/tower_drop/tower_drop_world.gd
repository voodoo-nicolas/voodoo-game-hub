extends Node3D

## Ball Drop Reloaded: the 3D pillar, its screw rings, the ball and the camera.
## Reads a tower_drop_helix.gd engine each frame; builds meshes once per level
## (one ArrayMesh per ring per slab kind, so ~3 draw calls a ring).

const Helix = preload("res://scripts/games/tower_drop/tower_drop_helix.gd")
const R_IN := 1.0          # pillar radius
const R_OUT := 2.7         # slab outer radius
const THICK := 0.32
const BALL_PATH := 1.85    # ball distance from the axis

var engine
var pillar: Node3D         # turns with engine.angle
var ring_nodes: Array = []
var ball: MeshInstance3D
var ball_band: MeshInstance3D
var cam: Camera3D
var env: Environment
var light: DirectionalLight3D
var cam_y := 0.0
var voodoo := false
var squash := 0.0
var mats := {}

func setup(e) -> void:
	engine = e
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = 0.55
	env.fog_enabled = true
	env.fog_density = 0.02
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	light = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-55, 35, 0)
	light.light_energy = 1.15
	add_child(light)
	cam = Camera3D.new()
	cam.fov = 58
	add_child(cam)
	cam.current = true
	pillar = Node3D.new()
	add_child(pillar)
	ball = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = Helix.BALL_R
	sm.height = Helix.BALL_R * 2.0
	ball.mesh = sm
	add_child(ball)
	ball_band = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = Helix.BALL_R * 0.93
	tm.outer_radius = Helix.BALL_R * 1.04
	ball_band.mesh = tm
	ball.add_child(ball_band)
	_make_mats()
	set_ball_colors(Color.WHITE, Color("ff5c3d"))

func _make_mats() -> void:
	mats.clear()
	var stone := Color("7f9a8e") if not voodoo else Color("2a1640")
	var slab := Color("a9c2b4") if not voodoo else Color("6b2bd6")
	var trap := Color("e8333f") if not voodoo else Color("39ff88")
	mats["pillar"] = _mat(stone, 0.9)
	mats["groove"] = _mat(stone.darkened(0.35), 0.9)
	mats[Helix.SOLID] = _mat(slab, 0.7)
	mats[Helix.TRAP] = _mat(trap, 0.5, trap if voodoo else Color.BLACK)
	mats[Helix.GOAL] = _mat(Color("ffd23d"), 0.35, Color("ffb43c") * 0.25)
	env.background_color = Color("9fd3f0") if not voodoo else Color("0c0614")
	env.fog_light_color = env.background_color
	env.ambient_light_color = Color("dfeef5") if not voodoo else Color("8a5cff")

static func _mat(c: Color, rough: float, glow: Color = Color.BLACK) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if glow != Color.BLACK:
		m.emission_enabled = true
		m.emission = glow
		m.emission_energy_multiplier = 0.6
	return m

func set_voodoo(on: bool) -> void:
	voodoo = on
	if env == null:
		return
	_make_mats()
	rebuild()

func set_ball_colors(a: Color, b: Color) -> void:
	var m := _mat(a, 0.35, a * 0.15 if voodoo else Color.BLACK)
	ball.material_override = m
	ball_band.material_override = _mat(b, 0.4)

## Builds the pillar and every ring of the engine's level.
func rebuild() -> void:
	for c in pillar.get_children():
		c.queue_free()
	ring_nodes.clear()
	var n: int = engine.rings.size()
	var h := float(n) * Helix.RING_H + 6.0
	var col := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = R_IN
	cm.bottom_radius = R_IN
	cm.height = h
	cm.radial_segments = 32
	col.mesh = cm
	col.material_override = mats.pillar
	col.position.y = 3.0 - h / 2.0
	pillar.add_child(col)
	# The screw thread: a raised helical rib round the pillar, following the rings' twist.
	var rib := MeshInstance3D.new()
	rib.mesh = _helix_rib(n)
	rib.material_override = mats.groove
	pillar.add_child(rib)
	for i in n:
		var r: Dictionary = engine.rings[i]
		var rn := Node3D.new()
		rn.position.y = engine.ring_top(i) - THICK
		pillar.add_child(rn)
		for kind in [Helix.SOLID, Helix.TRAP, Helix.GOAL]:
			var mesh := _ring_mesh(r.segs, kind)
			if mesh:
				var mi := MeshInstance3D.new()
				mi.mesh = mesh
				mi.material_override = mats[kind]
				rn.add_child(mi)
		ring_nodes.append(rn)
	cam_y = engine.y
	_sync(0.0)

## A thin helix ribbon on the pillar surface (the "screw").
func _helix_rib(n: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := n * 24
	var prev_a := Vector3.ZERO
	var prev_b := Vector3.ZERO
	for s in steps + 1:
		var t := float(s) / 24.0
		var ang := -t * Helix.TWIST * 4.0
		var yy := 2.0 - t * Helix.RING_H
		var dir := Vector3(sin(ang), 0, cos(ang))
		var a := dir * (R_IN + 0.06) + Vector3(0, yy, 0)
		var b := dir * (R_IN + 0.06) + Vector3(0, yy - 0.16, 0)
		if s > 0:
			_quad(st, prev_a, a, b, prev_b, dir)
		prev_a = a
		prev_b = b
	st.generate_normals()
	return st.commit()

## All slabs of one kind in a ring as one mesh (annular sectors, flat top + sides).
func _ring_mesh(segs: PackedInt32Array, kind: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	var sub := 4
	for k in Helix.SEGS:
		if segs[k] != kind:
			continue
		any = true
		var a0 := float(k) * Helix.SEG_W
		for j in sub:
			var t0 := a0 + Helix.SEG_W * float(j) / sub
			var t1 := a0 + Helix.SEG_W * float(j + 1) / sub
			var d0 := Vector3(sin(t0), 0, cos(t0))
			var d1 := Vector3(sin(t1), 0, cos(t1))
			var up := Vector3(0, THICK, 0)
			# top, bottom, outer rim
			_quad(st, d0 * R_IN + up, d1 * R_IN + up, d1 * R_OUT + up, d0 * R_OUT + up, Vector3.UP)
			_quad(st, d0 * R_OUT, d1 * R_OUT, d1 * R_IN, d0 * R_IN, Vector3.DOWN)
			_quad(st, d0 * R_OUT + up, d1 * R_OUT + up, d1 * R_OUT, d0 * R_OUT, (d0 + d1).normalized())
		# side walls at the slab ends (the edges of gaps)
		var e0 := Vector3(sin(a0), 0, cos(a0))
		var e1 := Vector3(sin(a0 + Helix.SEG_W), 0, cos(a0 + Helix.SEG_W))
		var up2 := Vector3(0, THICK, 0)
		_quad(st, e0 * R_IN, e0 * R_IN + up2, e0 * R_OUT + up2, e0 * R_OUT, Vector3.ZERO)
		_quad(st, e1 * R_OUT, e1 * R_OUT + up2, e1 * R_IN + up2, e1 * R_IN, Vector3.ZERO)
		if kind == Helix.TRAP:
			# Spikes: three little pyramids along the slab.
			for q in 3:
				var am := a0 + Helix.SEG_W * (q + 0.5) / 3.0
				var dm := Vector3(sin(am), 0, cos(am))
				var c := dm * BALL_PATH + up2
				var tip := c + Vector3(0, 0.38, 0)
				var side := Vector3(cos(am), 0, -sin(am)) * 0.14
				var fwd := dm * 0.14
				var ps := [c + side + fwd, c - side + fwd, c - side - fwd, c + side - fwd]
				for p in 4:
					_tri(st, ps[p], ps[(p + 1) % 4], tip)
	if not any:
		return null
	st.generate_normals()
	return st.commit()

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, _n: Vector3) -> void:
	_tri(st, a, b, c)
	_tri(st, a, c, d)

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	# Both windings, so faces show from either side whatever order the caller used.
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(b)

func bump() -> void:
	squash = 0.22

func _process(delta: float) -> void:
	_sync(delta)

func _sync(delta: float) -> void:
	if engine == null or ring_nodes.is_empty():
		return
	squash = maxf(0.0, squash - delta)
	pillar.rotation.y = engine.angle
	for i in ring_nodes.size():
		var rn: Node3D = ring_nodes[i]
		var r: Dictionary = engine.rings[i]
		rn.rotation.y = float(r.twist) + float(r.rot)
		rn.visible = i >= engine.next_ring - 1 and i <= engine.next_ring + 9
	var sq := squash * 1.4
	ball.position = Vector3(0, engine.y, BALL_PATH)
	ball.scale = Vector3(1.0 + sq, 1.0 - sq, 1.0 + sq)
	ball.rotation.x = -engine.y * 1.6
	# The camera only follows the ball down, never back up on a bounce.
	var target: float = minf(cam_y, engine.y)
	cam_y = target if delta == 0.0 else lerpf(cam_y, target, minf(1.0, delta * 8.0))
	cam.position = Vector3(0, cam_y + 4.6, 8.6)
	cam.look_at(Vector3(0, cam_y - 0.8, 0.6))
