extends RefCounted

## Turned (3D): the old greenhouse in the park on her street, iron and glass, given up years ago. The same frame
## stands in the park ("street", turned2_town.gd) and round her when she goes in ("greenhouse", turned2_act2_rooms.gd).
## Its own space: x 0 .. W across, z 0 .. L along, the door in the middle of z = 0 (it looks towards -z, the street).

const W := 7.0
const L := 14.0
const EAVES := 2.5
const RISE := 2.3
const BAY := 1.4
const SEGS := 8
const PAINT := Color(0.60, 0.62, 0.57)       # white once; it flakes
const RUST := Color(0.30, 0.20, 0.15)
const DOOR := 1.5                            # width of the doorway

static func arch(t: float) -> Vector2:
	return Vector2(W * t, EAVES + RISE * pow(sin(PI * clampf(t, 0.0, 1.0)), 0.72))

## A pane between four corners. how: 0 whole, 1 gone, 2 a piece of it left in the frame.
static func _pane(b, a: Vector3, c: Vector3, d: Vector3, e: Vector3, how: int, r: float) -> void:
	if how == 1:
		return
	var m: String = b.mat
	b.mat = "pane"
	b.tint(Color(r, 1.0, 1.0))
	var w := a.distance_to(c)
	var h := a.distance_to(e)
	if how == 0:
		b.quad(a, c, d, e, [Vector2(0, h), Vector2(w, h), Vector2(w, 0), Vector2.ZERO])
	else:
		var p := a.lerp(c, 0.55 + 0.3 * r).lerp(e, 0.25)
		b.quad(a, p, a.lerp(e, 0.5).lerp(p, 0.4), e, [Vector2(0, h), Vector2(w * 0.6, h), Vector2(w * 0.4, h * 0.5), Vector2.ZERO])
	b.mat = m

static func _how(rng: RandomNumberGenerator, bad: float) -> int:
	var r := rng.randf()
	return 1 if r < bad * 0.65 else (2 if r < bad else 0)

## rough: fewer bars (seen from the street on a phone).
static func frame(b, k, door_open: float = 1.15, rough: bool = false) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1874
	var bays := roundi(L / BAY)
	var half := DOOR * 0.5
	# the brick foot all round, with a stone on it
	for q in [[Vector3(0, 0.3, L * 0.5), Vector3(0.26, 0.6, L + 0.26)], [Vector3(W, 0.3, L * 0.5), Vector3(0.26, 0.6, L + 0.26)], [Vector3(W * 0.5, 0.3, L), Vector3(W, 0.6, 0.26)],
			[Vector3((W * 0.5 - half) * 0.5, 0.3, 0), Vector3(W * 0.5 - half, 0.6, 0.26)], [Vector3(W - (W * 0.5 - half) * 0.5, 0.3, 0), Vector3(W * 0.5 - half, 0.6, 0.26)]]:
		b.use("brick_brown", Color(0.80, 0.74, 0.68))
		b.box(q[0], q[1])
		b.use("ashlar", Color(0.62, 0.64, 0.60))
		b.box((q[0] as Vector3) + Vector3(0, 0.33, 0), (q[1] as Vector3) * Vector3(1, 0, 1) + Vector3(0.05, 0.07, 0.05), 0.012)
	for q in [[Vector3(0, 1.6, L * 0.5), Vector3(0.3, 3.2, L)], [Vector3(W, 1.6, L * 0.5), Vector3(0.3, 3.2, L)], [Vector3(W * 0.5, 1.6, L), Vector3(W, 3.2, 0.3)],
			[Vector3((W * 0.5 - half) * 0.5, 1.6, 0), Vector3(W * 0.5 - half, 3.2, 0.3)], [Vector3(W - (W * 0.5 - half) * 0.5, 1.6, 0), Vector3(W * 0.5 - half, 3.2, 0.3)]]:
		b.solid(q[0], q[1])
	# the ribs and what lies between them
	for i in bays + 1:
		var z := L * i / bays
		b.use("paintwood", PAINT.darkened(rng.randf() * 0.25))
		for x in [0.0, W]:
			b.box(Vector3(x, (0.66 + EAVES) * 0.5, z), Vector3(0.09, EAVES - 0.66, 0.09), 0.01)
			b.box(Vector3(x, EAVES - 0.10, z), Vector3(0.15, 0.08, 0.15), 0.012)
		var way: Array = []
		for s in SEGS + 1:
			var q := arch(float(s) / SEGS)
			way.append(Vector3(q.x, q.y, z))
		b.tube(way, 0.042, 0.042, 5)
		if i == bays:
			break
		var z1 := L * (i + 1) / bays
		for s in SEGS:                                                  # the glass overhead, two panes to a bay
			var p := arch(float(s) / SEGS)
			var q := arch(float(s + 1) / SEGS)
			for h in 2:
				var za := lerpf(z, z1, h * 0.5)
				var zb := lerpf(z, z1, h * 0.5 + 0.5)
				_pane(b, Vector3(p.x, p.y, zb), Vector3(p.x, p.y, za), Vector3(q.x, q.y, za), Vector3(q.x, q.y, zb), _how(rng, 0.24), rng.randf())
		for side in [0.0, W]:                                           # and at the sides, two high, two wide
			for h in 2:
				for v in 2:
					var za := lerpf(z, z1, h * 0.5)
					var zb := lerpf(z, z1, h * 0.5 + 0.5)
					var y0 := lerpf(0.66, EAVES, v * 0.5)
					var y1 := lerpf(0.66, EAVES, v * 0.5 + 0.5)
					if side == 0.0:
						_pane(b, Vector3(side, y0, za), Vector3(side, y0, zb), Vector3(side, y1, zb), Vector3(side, y1, za), _how(rng, 0.16), rng.randf())
					else:
						_pane(b, Vector3(side, y0, zb), Vector3(side, y0, za), Vector3(side, y1, za), Vector3(side, y1, zb), _how(rng, 0.16), rng.randf())
		if not rough:
			b.use("paintwood", PAINT.darkened(0.12))
			var thin: Array = []
			for s in SEGS + 1:
				var q := arch(float(s) / SEGS)
				thin.append(Vector3(q.x, q.y, (z + z1) * 0.5))
			b.tube(thin, 0.014, 0.014, 4)
			for side in [0.0, W]:
				b.box(Vector3(side, (0.66 + EAVES) * 0.5, (z + z1) * 0.5), Vector3(0.026, EAVES - 0.66, 0.026))
	# the long bars
	b.use("paintwood", PAINT)
	for s in SEGS + 1:
		var q := arch(float(s) / SEGS)
		b.tube([Vector3(q.x, q.y, 0), Vector3(q.x, q.y, L)], 0.032 if s in [0, SEGS, SEGS / 2] else 0.018, -1.0, 5)
	for side in [0.0, W]:
		b.box(Vector3(side, lerpf(0.66, EAVES, 0.5), L * 0.5), Vector3(0.04, 0.035, L))
		b.box(Vector3(side + (0.09 if side > 0.0 else -0.09), EAVES + 0.02, L * 0.5), Vector3(0.14, 0.09, L + 0.2), 0.012)      # the gutter
	# the two ends
	for e in 2:
		var z := 0.0 if e == 0 else L
		var cols := 10
		for c in cols:
			var t0 := float(c) / cols
			var t1 := float(c + 1) / cols
			var p := arch(t0)
			var q := arch(t1)
			if e == 0:
				# the doorway takes the middle
				if q.x > W * 0.5 - half + 0.01 and p.x < W * 0.5 + half - 0.01:
					_pane(b, Vector3(p.x, 2.62, z), Vector3(q.x, 2.62, z), Vector3(q.x, q.y, z), Vector3(p.x, p.y, z), _how(rng, 0.2), rng.randf())
					continue
			_pane(b, Vector3(p.x, 0.66, z), Vector3(q.x, 0.66, z), Vector3(q.x, 2.1, z), Vector3(p.x, 2.1, z), _how(rng, 0.14), rng.randf())
			_pane(b, Vector3(p.x, 2.1, z), Vector3(q.x, 2.1, z), Vector3(q.x, q.y, z), Vector3(p.x, p.y, z), _how(rng, 0.14), rng.randf())
		b.use("paintwood", PAINT.darkened(0.08))
		for c in range(1, cols):
			var q := arch(float(c) / cols)
			if e == 0 and absf(q.x - W * 0.5) < half - 0.05:
				b.box(Vector3(q.x, (2.62 + q.y) * 0.5, z), Vector3(0.03, q.y - 2.62, 0.03))
			else:
				b.box(Vector3(q.x, (0.66 + q.y) * 0.5, z), Vector3(0.03, q.y - 0.66, 0.03))
		b.box(Vector3(W * 0.5, 2.1, z) if e == 1 else Vector3((W * 0.5 - half) * 0.5, 2.1, z), Vector3(W if e == 1 else W * 0.5 - half, 0.04, 0.04))
		if e == 0:
			b.box(Vector3(W - (W * 0.5 - half) * 0.5, 2.1, z), Vector3(W * 0.5 - half, 0.04, 0.04))
	# the ridge: a comb of iron and a spike at both ends
	var top := EAVES + RISE
	b.use("iron", RUST)
	for i in int(L / 0.35) + 1:
		var z := i * 0.35
		b.tube([Vector3(W * 0.5, top, z), Vector3(W * 0.5, top + (0.20 if i % 2 == 0 else 0.13), z)], 0.010, 0.004, 4)
	for z in [0.0, L]:
		b.lathe(Vector3(W * 0.5, top, z), [Vector2(0.03, 0), Vector2(0.05, 0.10), Vector2(0.02, 0.16), Vector2(0.07, 0.30), Vector2(0.02, 0.42), Vector2(0, 0.85)], 7)
	# the doorway: a frame, one leaf shut, one standing open
	b.use("paintwood", PAINT.darkened(0.05))
	for s in [-1.0, 1.0]:
		b.box(Vector3(W * 0.5 + s * half, 1.31, 0), Vector3(0.11, 2.62, 0.14), 0.012)
	b.box(Vector3(W * 0.5, 2.62, 0), Vector3(DOOR + 0.2, 0.12, 0.16), 0.012)
	b.lathe(Vector3(W * 0.5, 2.68, 0.0), [Vector2(0.55, 0), Vector2(0.52, 0.10), Vector2(0.10, 0.16), Vector2(0.05, 0.30), Vector2(0, 0.42)], 9, Basis.from_scale(Vector3(1, 1, 0.12)))
	var keep: Transform3D = b.xf
	for s in [-1.0, 1.0]:
		var turn: float = (door_open if s > 0.0 else 0.0) * s
		b.xf = keep * Transform3D(Basis(Vector3.UP, turn), Vector3(W * 0.5 + s * (half - 0.05), 0, 0))
		var w := half - 0.06
		b.use("paintwood", PAINT.darkened(0.10))
		for x in [0.03, w - 0.03]:
			b.box(Vector3(-s * x, 1.28, 0), Vector3(0.06, 2.52, 0.045), 0.006)
		for y in [0.05, 0.75, 1.65, 2.51]:
			b.box(Vector3(-s * w * 0.5, y, 0), Vector3(w, 0.07 if y != 0.05 else 0.12, 0.04), 0.006)
		b.box(Vector3(-s * w * 0.5, 0.40, 0), Vector3(w - 0.08, 0.62, 0.025), 0.006)
		for y in [[0.79, 1.61], [1.69, 2.47]]:
			var broken: bool = s > 0.0 and y[0] < 1.0
			var x0 := minf(-s * 0.06, -s * (w - 0.06))
			var x1 := maxf(-s * 0.06, -s * (w - 0.06))
			_pane(b, Vector3(x0, y[0], 0), Vector3(x1, y[0], 0), Vector3(x1, y[1], 0), Vector3(x0, y[1], 0), 2 if broken else 0, 0.4)
		b.use("iron", RUST)
		b.box(Vector3(-s * (w - 0.05), 1.05, -0.03), Vector3(0.03, 0.14, 0.04), 0.008)
	b.xf = keep
	b.solid(Vector3(W * 0.5 - half * 0.5, 1.3, 0), Vector3(half, 2.6, 0.2))
