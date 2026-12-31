extends RefCounted

## Mini Racers: what flies about a car: paper over the winner, and the trails of the Shop
## (from Road Rage's road_rage_fx.gd, 2026-12-31).

## Paper in every colour over a kart that has just finished.
## Falls around the kart itself (it still does full speed over the line: confetti left there is never seen).
static func confetti(w, kart: Node3D) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.85
	p.amount = 90 if w.quality == 2 else 50
	p.lifetime = 2.4
	p.direction = Vector3.UP
	p.spread = 50.0
	p.initial_velocity_min = 7.0
	p.initial_velocity_max = 14.0
	p.gravity = Vector3(0, -9, 0)
	p.damping_min = 1.0
	p.damping_max = 3.0
	p.angular_velocity_min = -400.0
	p.angular_velocity_max = 400.0
	var bm := BoxMesh.new()
	bm.size = Vector3(0.22, 0.02, 0.14)
	p.mesh = bm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	p.material_override = m
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8])
	g.colors = PackedColorArray([Color("ff3b30"), Color("ffd23f"), Color("3aa0ff"), Color("3ed6a0"), Color("ff6bd0")])
	p.color_initial_ramp = g
	p.local_coords = true
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(3.0, 0.3, 3.0)
	p.position = Vector3(0, 1.0, -3.0)
	kart.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)

static func trail(w, kind: String) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = [18, 26, 48][w.quality]
	p.lifetime = 0.9
	p.local_coords = false
	p.emitting = false
	p.direction = Vector3(0, 0.4, 1)
	p.spread = 22.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.6
	p.gravity = Vector3.ZERO
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.75, 0.25, 0.1)
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.2
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0.05))
	p.scale_amount_curve = shrink
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 0.2
	p.mesh = bm
	p.material_override = w.glow_mat
	p.angular_velocity_min = -260.0
	p.angular_velocity_max = 260.0
	var ramp := Gradient.new()
	var set_ramp := func(cols: Array) -> void:
		ramp.offsets = PackedFloat32Array(range(cols.size()).map(func(i): return float(i) / maxi(cols.size() - 1, 1)))
		ramp.colors = PackedColorArray(cols)
	match kind:
		"bubbles":
			p.mesh = _dot(w, 0.17, 8)
			p.gravity = Vector3(0, 2.4, 0)
			set_ramp.call([Color("7fe0ff"), Color("d8f7ff")])
		"petals":
			bm.size = Vector3(0.24, 0.02, 0.16)
			p.gravity = Vector3(0, -1.2, 0)
			p.lifetime = 1.3
			set_ramp.call([Color("ff8fb8"), Color("ffc4d8")])
		"sparks":
			bm.size = Vector3.ONE * 0.09
			p.initial_velocity_max = 6.0
			p.spread = 50.0
			p.gravity = Vector3(0, -9, 0)
			set_ramp.call([Color("fff3b0"), Color("ff9a2e")])
		"coins":
			var st: SurfaceTool = w.new_st()
			w.cyl(st, w.at(0, -0.02, 0), 0.17, 0.17, 0.05, Color.WHITE, 10)
			p.mesh = st.commit()
			p.gravity = Vector3(0, -5, 0)
			p.initial_velocity_max = 4.0
			set_ramp.call([Color("ffcf2e"), Color("e09a10")])
		"fire":
			p.mesh = _dot(w, 0.24, 6)
			p.gravity = Vector3(0, 3.4, 0)
			p.lifetime = 0.7
			set_ramp.call([Color("fff0a0"), Color("ff8a1a"), Color("c81a0a")])
		"ice":
			var st: SurfaceTool = w.new_st()
			w.cyl(st, w.at(0, 0, 0), 0.1, 0.0, 0.26, Color.WHITE, 4)
			w.cyl(st, Transform3D(Basis(Vector3.RIGHT, PI), Vector3.ZERO), 0.1, 0.0, 0.14, Color.WHITE, 4)
			p.mesh = st.commit()
			p.gravity = Vector3(0, -2.2, 0)
			set_ramp.call([Color("eaffff"), Color("5ab8ff")])
		"stars":
			var st: SurfaceTool = w.new_st()
			for k in 5:
				var a := TAU * k / 5.0 + PI / 2.0
				var tip := Vector3(cos(a), sin(a), 0) * 0.24
				var l := Vector3(cos(a + 0.63), sin(a + 0.63), 0) * 0.1
				var r := Vector3(cos(a - 0.63), sin(a - 0.63), 0) * 0.1
				w.quad(st, Vector3.ZERO, l, tip, r, Color.WHITE, Vector3.BACK)
			p.mesh = st.commit()
			p.lifetime = 1.2
			set_ramp.call([Color("fffbe0"), Color("ffd23f"), Color("ff8ad0")])
		"hearts":
			var st: SurfaceTool = w.new_st()
			for sx in [-1.0, 1.0]:
				w.ball(st, Transform3D(Basis.from_scale(Vector3(1, 1, 0.5)), Vector3(sx * 0.085, 0.06, 0)), 0.1, Color.WHITE, 8, 4)
			w.quad(st, Vector3(-0.175, 0.03, 0), Vector3(0, -0.2, 0), Vector3(0.175, 0.03, 0), Vector3(0, 0.08, 0), Color.WHITE, Vector3.BACK)
			p.mesh = st.commit()
			p.gravity = Vector3(0, 1.6, 0)
			p.angular_velocity_min = -40.0
			p.angular_velocity_max = 40.0
			p.lifetime = 1.1
			set_ramp.call([Color("ff4f7a"), Color("ff9ac0")])
		"snow":
			var st: SurfaceTool = w.new_st()
			for k in 3:
				var d := Vector3(cos(PI * k / 3.0), sin(PI * k / 3.0), 0) * 0.17
				var n := Vector3(-d.y, d.x, 0).normalized() * 0.022
				w.quad(st, -d - n, d - n, d + n, -d + n, Color.WHITE, Vector3.BACK)
			p.mesh = st.commit()
			p.gravity = Vector3(0, -1.0, 0)
			p.lifetime = 1.4
			set_ramp.call([Color("ffffff"), Color("bfe6ff")])
		"bolts":
			var st: SurfaceTool = w.new_st()
			var zz: Array = [Vector3(-0.03, 0.22, 0), Vector3(0.07, 0.04, 0), Vector3(-0.04, 0.02, 0), Vector3(0.04, -0.22, 0)]
			for k in 3:
				var a: Vector3 = zz[k]
				var b: Vector3 = zz[k + 1]
				w.quad(st, a - Vector3(0.04, 0, 0), a + Vector3(0.04, 0, 0), b + Vector3(0.04, 0, 0), b - Vector3(0.04, 0, 0), Color.WHITE, Vector3.BACK)
			p.mesh = st.commit()
			p.initial_velocity_max = 5.0
			p.spread = 40.0
			p.lifetime = 0.5
			set_ramp.call([Color("ffffff"), Color("8fd0ff"), Color("5a6bff")])
		"notes":
			var st: SurfaceTool = w.new_st()
			w.ball(st, Transform3D(Basis(Vector3.BACK, 0.4).scaled(Vector3(1.25, 0.9, 0.5)), Vector3(-0.05, -0.12, 0)), 0.085, Color.WHITE, 8, 4)
			w.quad(st, Vector3(0.03, -0.1, 0), Vector3(0.065, -0.1, 0), Vector3(0.065, 0.2, 0), Vector3(0.03, 0.2, 0), Color.WHITE, Vector3.BACK)
			w.quad(st, Vector3(0.065, 0.2, 0), Vector3(0.18, 0.1, 0), Vector3(0.18, 0.03, 0), Vector3(0.065, 0.12, 0), Color.WHITE, Vector3.BACK)
			p.mesh = st.commit()
			p.gravity = Vector3(0, 1.8, 0)
			p.angular_velocity_min = -30.0
			p.angular_velocity_max = 30.0
			p.lifetime = 1.2
			set_ramp.call([Color("ffe14a"), Color("4ae0c8"), Color("b25bff")])
		"leaves":
			bm.size = Vector3(0.26, 0.02, 0.14)
			p.gravity = Vector3(0, -1.6, 0)
			p.lifetime = 1.4
			set_ramp.call([Color.WHITE, Color.WHITE])
			var fall := Gradient.new()
			fall.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
			fall.colors = PackedColorArray([Color("e23b1e"), Color("ff9a1e"), Color("f2c81e"), Color("9a4a14")])
			p.color_initial_ramp = fall
		"golddust":
			bm.size = Vector3.ONE * 0.07
			p.amount = p.amount * 2
			p.initial_velocity_max = 3.4
			p.spread = 35.0
			p.gravity = Vector3(0, -1.5, 0)
			p.lifetime = 1.3
			set_ramp.call([Color("fff6c8"), Color("ffcf2e"), Color("c88a0a")])
		"aurora":
			bm.size = Vector3(0.1, 0.9, 0.34)
			p.spread = 3.0
			p.angular_velocity_min = 0.0
			p.angular_velocity_max = 0.0
			p.gravity = Vector3(0, 0.8, 0)
			p.lifetime = 1.1
			set_ramp.call([Color(1, 1, 1, 1), Color(1, 1, 1, 0.6)])
			var sky := Gradient.new()
			sky.offsets = PackedFloat32Array([0.0, 0.4, 0.75, 1.0])
			sky.colors = PackedColorArray([Color("3dffa8"), Color("38e0d0"), Color("5a8bff"), Color("b25bff")])
			p.color_initial_ramp = sky
		"rainbow":
			bm.size = Vector3(0.22, 0.07, 0.5)
			p.spread = 4.0
			p.angular_velocity_min = 0.0
			p.angular_velocity_max = 0.0
			p.lifetime = 1.0
			set_ramp.call([Color.WHITE, Color.WHITE])
			var hue := Gradient.new()
			hue.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8, 1.0])
			hue.colors = PackedColorArray([Color("ff3b3b"), Color("ff9a2e"), Color("ffe14a"), Color("4ae06a"), Color("3aa0ff"), Color("b25bff")])
			p.color_initial_ramp = hue
	p.color_ramp = ramp
	return p

static func _dot(w, r: float, seg: int) -> ArrayMesh:
	var st: SurfaceTool = w.new_st()
	w.ball(st, w.at(0, 0, 0), r, Color.WHITE, seg, 4)
	return st.commit()
