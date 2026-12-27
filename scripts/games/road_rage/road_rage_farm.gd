extends RefCounted

## Road Rage: the countryside's farms (2026-12-27, owner: "keep working on the graphics in the scenery"): barns with
## silos, windmills, tractors, hay, cows, sheep and fences. Before: a striped box now and then.

const GREEN := Color("58b04a")

static func scenery(w, rng: RandomNumberGenerator, dim: float, i0: int, i1: int) -> void:
	var keep := func(name: String, make: Callable) -> ArrayMesh:
		return w.Fx.keep("farm|%s|%.2f" % [name, dim], func() -> ArrayMesh:
			var st: SurfaceTool = w.new_st()
			make.call(st)
			return st.commit())
	for k in 2:
		w._scatter(keep.call("barn%d" % k, func(st): barn(w, st, dim, k)), null, 21 + k * 6, 0.85, 12.0, 34.0, 0.9, 1.25, "bank", rng, false, i0, i1)
	w._scatter(keep.call("mill", func(st): mill(w, st, dim)), null, 37, 0.8, 14.0, 46.0, 0.9, 1.3, "bank", rng, false, i0, i1)
	w._scatter(keep.call("tractor", func(st): tractor(w, st, dim)), null, 33, 0.7, 5.0, 14.0, 0.95, 1.1, "bank", rng, false, i0, i1)
	for k in 2:
		w._scatter(keep.call("hay%d" % k, func(st): hay(w, st, dim, k)), null, 9 + k * 4, 0.6, 3.0, 24.0, 0.9, 1.3, "bank", rng, false, i0, i1)
		w._scatter(keep.call("cows%d" % k, func(st): cows(w, st, dim, k)), null, 14 + k * 5, 0.75, 4.0, 18.0, 0.95, 1.15, "bank", rng, false, i0, i1)
	w._scatter(keep.call("sheep", func(st): sheep(w, st, dim)), null, 17, 0.7, 4.0, 20.0, 0.95, 1.2, "bank", rng, false, i0, i1)
	w._scatter(keep.call("field", func(st): field(w, st, dim)), null, 12, 0.7, 16.0, 50.0, 0.9, 1.4, "bank", rng, false, i0, i1)

static func _gable(w, st: SurfaceTool, x: float, y: float, sx: float, sz: float, h: float, wall: Color, roof: Color) -> void:
	# a barn's roof in two slopes a side, with its end walls; the ridge along x
	var a := Vector2(sz / 2.0 + 0.5, 0.0)
	var b := Vector2(sz * 0.3, h * 0.66)
	var c := Vector2(0.0, h)
	for s: float in [-1.0, 1.0]:
		for q in [[a, b], [b, c]]:
			var p0: Vector2 = q[0]
			var p1: Vector2 = q[1]
			var n := Vector3(0, p0.x - p1.x, s * (p1.y - p0.y)).normalized()
			w.quad(st, Vector3(x - sx / 2.0 - 0.4, y + p0.y, s * p0.x), Vector3(x + sx / 2.0 + 0.4, y + p0.y, s * p0.x), Vector3(x + sx / 2.0 + 0.4, y + p1.y, s * p1.x), Vector3(x - sx / 2.0 - 0.4, y + p1.y, s * p1.x), roof if q[0] == a else roof.lightened(0.08), n)
			w.rod(st, Vector3(x - sx / 2.0 - 0.42, y + p0.y, s * p0.x), Vector3(x - sx / 2.0 - 0.42, y + p1.y, s * p1.x), 0.14, Color("f4f1ea"), 4)
			w.rod(st, Vector3(x + sx / 2.0 + 0.42, y + p0.y, s * p0.x), Vector3(x + sx / 2.0 + 0.42, y + p1.y, s * p1.x), 0.14, Color("f4f1ea"), 4)
		for e: float in [-1.0, 1.0]:
			var ex := x + e * sx / 2.0
			w.quad(st, Vector3(ex, y, 0), Vector3(ex, y, s * sz / 2.0), Vector3(ex, y + b.y, s * b.x), Vector3(ex, y + h, 0), wall, Vector3(e, 0, 0))

static func barn(w, st: SurfaceTool, dim: float, kind: int) -> void:
	var red := (Color("b8342c") if kind == 0 else Color("d9d2c4")).darkened(dim)
	var white := Color("f4f1ea").darkened(dim)
	var roof := (Color("5a5f6a") if kind == 0 else Color("9a3f34")).darkened(dim)
	w.box(st, w.at(0, 2.4, 0), Vector3(11, 4.8, 8), red)
	for k in 12:                 # its boards
		w.box(st, w.at(-5.0 + k * 0.92, 2.4, 4.02), Vector3(0.08, 4.8, 0.06), red.darkened(0.16))
	_gable(w, st, 0.0, 4.8, 11.0, 8.0, 3.9, red, roof)
	w.box(st, w.at(0, 1.8, 4.06), Vector3(4.2, 3.6, 0.12), white)
	for s: float in [-1.0, 1.0]:
		w.box(st, w.at(s * 1.0, 1.7, 4.1), Vector3(1.8, 3.2, 0.14), red.darkened(0.12))
		for q: float in [-1.0, 1.0]:
			w.rod(st, Vector3(s * 1.0 - 0.85, 1.7 - q * 1.5, 4.2), Vector3(s * 1.0 + 0.85, 1.7 + q * 1.5, 4.2), 0.08, white, 4)
		w.box(st, w.at(s * 3.9, 2.7, 4.06), Vector3(1.2, 1.3, 0.14), white)
		w.box(st, w.at(s * 3.9, 2.7, 4.1), Vector3(0.9, 1.0, 0.14), Color("3a4a5a").darkened(dim))
	w.cyl(st, w.at(0, 9.3, 0), 0.05, 0.05, 1.2, Color("33363d"), 4)
	w.box(st, w.at(0.3, 10.2, 0), Vector3(1.0, 0.3, 0.06), Color("33363d"))
	# the silos
	for k in 2 - kind:
		var x := 7.6 + k * 3.4
		w.cyl(st, w.at(x, 0, -1), 1.6, 1.6, 9.5 - k * 1.6, Color("c4ccd6").darkened(dim), 14)
		for q in 5:
			w.ring(st, w.at(x, 1.2 + q * 1.7, -1), 1.6, 0.06, Color("98a2ae").darkened(dim), 14, 4)
		w.ball(st, w.at(x, 9.4 - k * 1.6, -1), 1.62, Color("e23b2e").darkened(dim) if k == 0 else Color("dfe5ec").darkened(dim), 14, 7)
	for k in 6:                  # a white fence in front
		w.box(st, w.at(-9.0 + k * 1.9, 0.6, 7.5), Vector3(0.16, 1.3, 0.16), white)
	for y: float in [0.5, 0.95]:
		w.box(st, w.at(-4.2, y, 7.5), Vector3(9.8, 0.14, 0.08), white)

static func mill(w, st: SurfaceTool, dim: float) -> void:
	var wall := Color("f2ead8").darkened(dim)
	w.cyl(st, w.at(0, 0, 0), 3.0, 2.0, 9.0, wall, 14)
	w.cyl(st, w.at(0, 0, 0), 3.15, 3.05, 1.0, Color("9a8f80").darkened(dim), 14)
	w.ring(st, w.at(0, 4.4, 0), 2.9, 0.16, Color("6a4a30").darkened(dim), 18, 4)
	w.ball(st, Transform3D(Basis.from_scale(Vector3(1, 0.95, 1)), Vector3(0, 9.0, 0)), 2.15, Color("8a4a34").darkened(dim), 14, 8)
	w.box(st, w.at(0, 1.3, 2.75), Vector3(1.4, 2.6, 0.5), Color("5a7a9a").darkened(dim))
	for y: float in [3.6, 6.4]:
		w.box(st, w.at(0, y, 2.5 - (y - 3.6) * 0.1), Vector3(0.9, 1.2, 0.3), Color("3a4a5a").darkened(dim))
	w.rod(st, Vector3(0, 9.2, 0), Vector3(0, 9.4, 3.2), 0.3, Color("6a4a30").darkened(dim), 6)
	for k in 4:
		var b := Basis(Vector3.BACK, k * PI / 2.0 + 0.5)
		var hub := Vector3(0, 9.4, 3.1)
		w.rod(st, hub, hub + b * Vector3(0, 6.4, 0), 0.13, Color("6a4a30").darkened(dim), 5)
		w.box(st, Transform3D(b, hub + b * Vector3(0.62, 3.9, 0)), Vector3(1.25, 4.6, 0.06), Color("fff6e4").darkened(dim))
		for q in 5:
			w.box(st, Transform3D(b, hub + b * Vector3(0.62, 1.8 + q * 1.05, 0.05)), Vector3(1.3, 0.09, 0.06), Color("8a6a4a").darkened(dim))
	for k in 5:
		var a := TAU * k / 5.0
		w.ball(st, w.at(cos(a) * 3.8, 0.4, sin(a) * 3.8), 0.8, GREEN.darkened(dim + 0.1), 7, 5)

static func tractor(w, st: SurfaceTool, dim: float) -> void:
	var c := Color("2f9a3f").darkened(dim)
	var y := Color("ffd23f").darkened(dim)
	var dark := Color("1e2026")
	w.box(st, w.at(0, 1.35, 1.0), Vector3(1.0, 0.95, 2.2), c)
	w.box(st, w.at(0, 1.3, 2.14), Vector3(0.86, 0.75, 0.08), dark)
	w.box(st, w.at(0, 1.1, -0.5), Vector3(1.3, 0.5, 1.4), c)
	w.box(st, w.at(0, 1.65, -0.8), Vector3(0.8, 0.6, 0.6), dark)
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.1, 0.0]:
			w.rod(st, Vector3(s * 0.62, 1.3, z), Vector3(s * 0.62, 2.9, z), 0.05, dark, 4)
		w.cyl(st, Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(s * 0.95 + 0.25, 1.0, -0.7)), 1.0, 1.0, 0.5, dark, 16)
		w.cyl(st, Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(s * 0.95 + 0.28, 1.0, -0.7)), 0.55, 0.55, 0.56, y, 12)
		w.cyl(st, Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(s * 0.8 + 0.15, 0.55, 1.6)), 0.55, 0.55, 0.3, dark, 12)
		w.cyl(st, Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(s * 0.8 + 0.18, 0.55, 1.6)), 0.3, 0.3, 0.36, y, 10)
		w.box(st, Transform3D(Basis(Vector3.RIGHT, -0.1), Vector3(s * 0.95, 2.05, -0.7)), Vector3(0.6, 0.08, 1.3), c)
		w.ball(st, w.at(s * 0.3, 1.5, 2.2), 0.13, Color("fff6c8"), 6, 4)
	w.box(st, w.at(0, 2.95, -0.55), Vector3(1.6, 0.1, 1.5), c)
	w.cyl(st, w.at(0.35, 1.8, 1.4), 0.07, 0.07, 1.1, dark, 6)
	# a trailer full of hay
	w.box(st, w.at(0, 1.0, -3.6), Vector3(2.0, 0.2, 3.2), Color("8a5a36").darkened(dim))
	for q in 3:
		w.box(st, w.at(0.1 * (q - 1), 1.45 + 0.62 * (q / 2), -4.4 + 0.95 * q if q < 2 else -3.9), Vector3(1.6, 0.6, 0.9), Color("e8c050").darkened(dim + 0.06 * q))
	for s: float in [-1.0, 1.0]:
		w.cyl(st, Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(s * 1.0 + 0.12, 0.5, -3.8)), 0.5, 0.5, 0.24, dark, 12)
	w.rod(st, Vector3(0, 0.95, -2.1), Vector3(0, 0.95, -1.1), 0.06, dark, 4)

static func hay(w, st: SurfaceTool, dim: float, kind: int) -> void:
	var c := Color("e6bf55").darkened(dim)
	if kind == 0:                # round bales, one on its side showing its spiral
		for q in [[0.0, 0.0, 0.0], [2.6, 0.7, 1.1], [-1.7, 2.3, 0.5]]:
			var b: Basis = Basis(Vector3.UP, q[2]) * Basis(Vector3.BACK, PI / 2.0)
			var at := Vector3(q[0], 0.9, q[1])
			w.cyl(st, Transform3D(b, at - b.y * 0.65), 0.92, 0.92, 1.3, c, 16)
			for r in 3:
				w.ring(st, Transform3D(b, at + b.y * 0.66), 0.25 + r * 0.24, 0.035, c.darkened(0.22), 14, 4)
				w.ring(st, Transform3D(b, at - b.y * 0.66), 0.25 + r * 0.24, 0.035, c.darkened(0.22), 14, 4)
	else:                        # a stack of square ones
		for q in [[-0.8, 0.0, 0.0], [0.8, 0.0, 0.1], [0.0, 0.0, 1.0], [0.0, 1.0, 0.3], [-0.7, 1.0, 0.8]]:
			w.box(st, Transform3D(Basis(Vector3.UP, 0.1 * float(q[0])), Vector3(q[0], 0.42 + 0.84 * float(q[1]), q[2])), Vector3(1.5, 0.82, 0.9), c.darkened(0.05 * float(q[2])))
			for s: float in [-0.4, 0.4]:
				w.box(st, Transform3D(Basis(Vector3.UP, 0.1 * float(q[0])), Vector3(float(q[0]) + s, 0.42 + 0.84 * float(q[1]), q[2])), Vector3(0.05, 0.85, 0.93), Color("8a5a36").darkened(dim))

static func _beast(w, st: SurfaceTool, xf: Transform3D, body: Color, spots, wool: bool, graze: bool) -> void:
	var leg := body.darkened(0.25) if not wool else Color("2a2a30")
	for x: float in [-0.34, 0.34]:
		for z: float in [-0.62, 0.62]:
			var a: Vector3 = xf * Vector3(x, 0.85, z)
			w.rod(st, a, xf * Vector3(x, 0.0, z), 0.12, leg, 5, 0.09)
	if wool:
		for q in [[0.0, 1.05, 0.0, 0.62], [0.1, 1.2, 0.45, 0.45], [-0.1, 1.2, -0.45, 0.48], [0.25, 0.95, 0.1, 0.48], [-0.25, 0.95, -0.1, 0.48]]:
			w.ball(st, xf * w.at(q[0], q[1], q[2]), q[3], body, 9, 6)
	else:
		w.ball(st, xf * Transform3D(Basis.from_scale(Vector3(0.95, 0.9, 1.75)), Vector3(0, 1.2, 0)), 0.62, body, 12, 7)
		if spots != null:
			for q in [[0.42, 1.35, 0.4, 0.3], [-0.4, 1.45, -0.25, 0.34], [0.35, 1.2, -0.55, 0.26], [-0.45, 1.15, 0.5, 0.24]]:
				w.ball(st, xf * w.at(q[0], q[1], q[2]), q[3], spots, 7, 5)
		w.rod(st, xf * Vector3(0, 1.4, -1.05), xf * Vector3(0.1, 0.6, -1.2), 0.04, leg, 4)
	var hy := 0.45 if graze else 1.55
	var hz := 1.35 if graze else 1.3
	w.rod(st, xf * Vector3(0, 1.3, 0.8), xf * Vector3(0, hy + 0.1, hz - 0.1), 0.3, body if not wool else leg, 7, 0.2)
	w.ball(st, xf * Transform3D(Basis.from_scale(Vector3(0.8, 0.85, 1.35)), Vector3(0, hy, hz + 0.12)), 0.28, body if not wool else leg, 8, 6)
	if not wool:
		w.ball(st, xf * w.at(0, hy - 0.06, hz + 0.42), 0.18, Color("e8a8a0"), 7, 5)
	for s: float in [-1.0, 1.0]:
		w.ball(st, xf * Transform3D(Basis.from_scale(Vector3(1.6, 0.6, 0.8)), Vector3(s * 0.28, hy + 0.16, hz - 0.05)), 0.12, leg, 5, 4)

static func cows(w, st: SurfaceTool, dim: float, kind: int) -> void:
	var white := Color("f6f2ea").darkened(dim)
	var brown := Color("9a5a34").darkened(dim)
	var black := Color("26242a")
	for q in [[0.0, 0.0, 0.3, true], [3.0, 1.6, -0.9, false], [-2.6, 2.4, 2.2, true]]:
		_beast(w, st, Transform3D(Basis(Vector3.UP, q[2]), Vector3(q[0], 0, q[1])), white if kind == 0 else brown, black if kind == 0 else null, false, q[3])

static func sheep(w, st: SurfaceTool, dim: float) -> void:
	for q in [[0.0, 0.0, 0.4, true], [1.9, 1.0, -0.7, false], [-1.8, 1.4, 2.6, true], [0.6, 2.8, 1.5, false]]:
		_beast(w, st, Transform3D(Basis(Vector3.UP, q[2]).scaled(Vector3.ONE * 0.8), Vector3(q[0], 0, q[1])), Color("fbf8f0").darkened(dim), null, true, q[3])

## Ripe corn in rows, with a scarecrow.
static func field(w, st: SurfaceTool, dim: float) -> void:
	for k in 7:
		w.box(st, w.at(0, 0.42, k * 1.4 - 4.2), Vector3(13, 0.85, 0.75), (Color("e8c04a") if k % 2 == 0 else Color("d9ab3c")).darkened(dim))
		w.box(st, w.at(0, 0.9, k * 1.4 - 4.2), Vector3(13, 0.16, 0.5), Color("f4d873").darkened(dim))
	w.rod(st, Vector3(0, 0, 0), Vector3(0, 2.6, 0), 0.08, Color("6a4a30"), 4)
	w.rod(st, Vector3(-0.9, 2.0, 0), Vector3(0.9, 2.0, 0), 0.16, Color("3a6ab0").darkened(dim), 5)
	w.box(st, w.at(0, 1.75, 0), Vector3(0.6, 0.9, 0.35), Color("3a6ab0").darkened(dim))
	w.ball(st, w.at(0, 2.6, 0), 0.3, Color("e8c98a").darkened(dim), 7, 5)
	w.cyl(st, w.at(0, 2.75, 0), 0.55, 0.5, 0.07, Color("b58a3a").darkened(dim), 9)
	w.cyl(st, w.at(0, 2.8, 0), 0.28, 0.2, 0.35, Color("b58a3a").darkened(dim), 8)
