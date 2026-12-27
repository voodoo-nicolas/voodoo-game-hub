extends RefCounted

## Road Rage: the shapes the vehicles of the Garage are made of (second look pass, 2026-12-26):
## smooth bodies drawn through cross-sections, flat shapes with a thickness (fins, wings, a coffin's
## lid), lamps, mudguards, open cabs, tank tracks. road_rage_cars.gd puts the vehicles together.
## Front is -z, everything is static and drawn into a SurfaceTool.

const DARK := Color("2b2b33")
const CHROME := Color("b4bbc6")
const LAMP := Color("fff2b0")
const RED := Color("ff3a2a")
const WHITE := Color("f1f1f1")

## A smooth body through cross-sections [z, half width, bottom, top], front to back. `p`: 1 = oval,
## 0.5 = a box with very round edges. The gaps are filled in with a curve (`sub` steps each).
static func loft(st: SurfaceTool, secs: Array, col: Color, p: float = 0.55, seg: int = 18, sub: int = 3, x: float = 0.0) -> void:
	var rows := curve(secs, sub)
	var pts: Array = []
	for r in rows:
		var mid: float = (r[2] + r[3]) * 0.5
		var hh: float = (r[3] - r[2]) * 0.5
		var line := PackedVector3Array()
		for s in seg:
			var a := TAU * (s + 0.5) / seg
			line.append(Vector3(x + r[1] * signf(cos(a)) * pow(absf(cos(a)), p), mid + hh * signf(sin(a)) * pow(absf(sin(a)), p), r[0]))
		pts.append(line)
	var nrm: Array = []
	for i in pts.size():
		var line := PackedVector3Array()
		var c := Vector3(x, (rows[i][2] + rows[i][3]) * 0.5, rows[i][0])
		for s in seg:
			var du: Vector3 = pts[i][(s + 1) % seg] - pts[i][posmod(s - 1, seg)]
			var dv: Vector3 = pts[mini(i + 1, pts.size() - 1)][s] - pts[maxi(i - 1, 0)][s]
			var n := du.cross(dv).normalized()
			line.append(n if n.dot(pts[i][s] - c) >= 0.0 else -n)
		nrm.append(line)
	for i in pts.size() - 1:
		for s in seg:
			var t := (s + 1) % seg
			for q in [[i, s], [i, t], [i + 1, t], [i, s], [i + 1, t], [i + 1, s]]:
				var n: Vector3 = nrm[q[0]][q[1]]
				st.set_color(_shade(col, n))
				st.set_normal(n)
				st.add_vertex(pts[q[0]][q[1]])
	for e in [0, pts.size() - 1]:      # the two ends
		var n := Vector3(0, 0, -1.0 if e == 0 else 1.0)
		var c := Vector3(x, (rows[e][2] + rows[e][3]) * 0.5, rows[e][0])
		for s in seg:
			for v in [c, pts[e][s], pts[e][(s + 1) % seg]]:
				st.set_color(col.darkened(0.08))
				st.set_normal(n)
				st.add_vertex(v)

static func _shade(col: Color, n: Vector3) -> Color:
	return col.darkened(0.28 * maxf(-n.y, 0.0) + 0.1 * (1.0 - absf(n.y)))

static func curve(secs: Array, sub: int) -> Array:
	var out: Array = []
	for i in secs.size() - 1:
		var a: Array = secs[maxi(i - 1, 0)]
		var b: Array = secs[i]
		var c: Array = secs[i + 1]
		var d: Array = secs[mini(i + 2, secs.size() - 1)]
		for k in sub:
			var t := float(k) / sub
			var r: Array = [lerpf(b[0], c[0], t)]
			for q in [1, 2, 3]:
				r.append(clampf(cubic_interpolate(b[q], c[q], a[q], d[q], t), minf(b[q], c[q]) - 0.03, maxf(b[q], c[q]) + 0.03))
			out.append(r)
	out.append(secs[-1])
	return out

## A stripe painted along the top of a loft.
static func stripe(st: SurfaceTool, secs: Array, wide: float, col: Color, x: float = 0.0, sub: int = 3) -> void:
	var rows := curve(secs, sub)
	for i in rows.size() - 1:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		var n := Vector3(0, b[0] - a[0], a[3] - b[3]).normalized()
		var wa := minf(wide, a[1] * 1.0)
		var wb := minf(wide, b[1] * 1.0)
		for v in [Vector3(x - wa * 0.5, a[3] + 0.014, a[0]), Vector3(x + wa * 0.5, a[3] + 0.014, a[0]), Vector3(x + wb * 0.5, b[3] + 0.014, b[0]),
				Vector3(x - wa * 0.5, a[3] + 0.014, a[0]), Vector3(x + wb * 0.5, b[3] + 0.014, b[0]), Vector3(x - wb * 0.5, b[3] + 0.014, b[0])]:
			st.set_color(col)
			st.set_normal(n)
			st.add_vertex(v)

## The brim of a three-cornered hat round `o`: turned up high in front and at both sides behind, its corners (left,
## right, back) reaching out and low. Two skins with a gold cord along the edge.
static func tricorn(w, st: SurfaceTool, o: Vector3, col: Color, edge: Color) -> void:
	var seg := 48
	var rows: Array = []        # [share of the way out][step round] -> point
	for q in 6:
		var u := q / 5.0
		var line := PackedVector3Array()
		for s in seg:
			var a := TAU * s / seg
			var f := pow(0.5 + 0.5 * cos(3.0 * (a - PI / 2.0)), 1.6)      # 1 at a corner, 0 in the middle of a side
			var r := lerpf(0.34, lerpf(0.47, 0.74, f), sin(u * PI / 2.0))
			var y := lerpf(0.4, 0.2, f) * u * u - 0.05 * sin(u * PI)
			line.append(o + Vector3(cos(a) * r, y, sin(a) * r))
		rows.append(line)
	for side in [1.0, -1.0]:
		for q in 5:
			for s in seg:
				var t := (s + 1) % seg
				for c in [[q, s], [q, t], [q + 1, t], [q, s], [q + 1, t], [q + 1, s]]:
					var du: Vector3 = rows[c[0]][(c[1] + 1) % seg] - rows[c[0]][posmod(c[1] - 1, seg)]
					var dv: Vector3 = rows[mini(c[0] + 1, 5)][c[1]] - rows[maxi(c[0] - 1, 0)][c[1]]
					var n := du.cross(dv).normalized()
					var p: Vector3 = rows[c[0]][c[1]]
					if n.dot(Vector3(p.x - o.x, -0.5, p.z - o.z)) < 0.0:
						n = -n
					n *= side
					st.set_color(_shade(col, n) if side > 0.0 else col.darkened(0.25))
					st.set_normal(n)
					st.add_vertex(p + n * 0.012)
	for s in seg:
		w.rod(st, rows[5][s], rows[5][(s + 1) % seg], 0.022, edge, 6, 0.022)

## A flat shape with a thickness: the outline `pts` (its corners all bulge outwards), `off` = half the thickness.
static func slab(st: SurfaceTool, pts: Array, off: Vector3, col: Color) -> void:
	var mid := Vector3.ZERO
	for v in pts:
		mid += v / pts.size()
	for sgn in [1.0, -1.0]:
		var n: Vector3 = off.normalized() * sgn
		for i in range(1, pts.size() - 1):
			for v in [pts[0], pts[i], pts[i + 1]]:
				st.set_color(_shade(col, n))
				st.set_normal(n)
				st.add_vertex(v + off * sgn)
	for i in pts.size():
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[(i + 1) % pts.size()]
		var n := (b - a).cross(off).normalized()
		if n.dot((a + b) * 0.5 - mid) < 0.0:
			n = -n
		for v in [a - off, b - off, b + off, a - off, b + off, a + off]:
			st.set_color(_shade(col, n).lightened(0.06))
			st.set_normal(n)
			st.add_vertex(v)

## A headlight in a chrome ring.
static func lamp(w, st: SurfaceTool, glow: SurfaceTool, x: float, y: float, z: float, r: float = 0.13, rim: Color = CHROME) -> void:
	w.cyl(st, Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(x, y, z + 0.1)), r * 1.15, r * 1.3, 0.12, rim, 12)
	w.ball(glow, Transform3D(Basis.from_scale(Vector3(1, 1, 0.4)), Vector3(x, y, z - 0.02)), r * 0.95, LAMP, 8, 4)

## A tail light in a dark frame.
static func tail(w, st: SurfaceTool, glow: SurfaceTool, x: float, y: float, z: float, sx: float = 0.2, sy: float = 0.12) -> void:
	w.rbox(st, w.at(x, y, z - 0.01), Vector3(sx + 0.07, sy + 0.07, 0.05), DARK, 0.02)
	w.rbox(glow, w.at(x, y, z + 0.02), Vector3(sx, sy, 0.04), RED, 0.015)

## A mudguard over a wheel: `span` = how much of the half circle it covers.
static func arch(w, st: SurfaceTool, x: float, y: float, z: float, r: float, wide: float, col: Color, from: float = 0.0, to: float = PI) -> void:
	var n := 7
	for k in n:
		var a := lerpf(from, to, (k + 0.5) / n)
		w.box(st, Transform3D(Basis(Vector3.RIGHT, PI / 2.0 - a), Vector3(x, y + sin(a) * r, z + cos(a) * r)), Vector3(wide, 0.07, (to - from) * r / n * 1.16), col)

## An open cab: a roof on four pillars, so whoever drives can be seen.
static func cab(w, st: SurfaceTool, hw: float, y0: float, y1: float, zf: float, zb: float, col: Color, lean: float = 0.3) -> void:
	for sx in [-1.0, 1.0]:
		w.rod(st, Vector3(sx * hw, y0, zf), Vector3(sx * (hw - 0.08), y1, zf + lean), 0.055, col, 6)
		w.rod(st, Vector3(sx * hw, y0, zb), Vector3(sx * (hw - 0.08), y1, zb - 0.08), 0.07, col, 6)
		w.rod(st, Vector3(sx * (hw + 0.02), y0 + 0.02, zf), Vector3(sx * (hw + 0.02), y0 + 0.02, zb), 0.05, DARK, 6)
	var long := zb - zf - lean + 0.14
	w.rbox(st, w.at(0, y1 + 0.03, (zf + lean + zb) * 0.5 - 0.03), Vector3(hw * 2.0, 0.13, long), col, 0.06)
	w.rod(st, Vector3(-hw, y0 + 0.02, zf), Vector3(hw, y0 + 0.02, zf), 0.05, DARK, 6)
	w.rbox(st, w.at(0, y0 + 0.02, zb - 0.04), Vector3(hw * 2.0, 0.1, 0.1), col, 0.04)

## The seat hole: a dark patch with a padded rim.
static func cockpit(w, st: SurfaceTool, x: float, y: float, z: float, rx: float, rz: float, rim: Color = DARK) -> void:
	w.ball(st, Transform3D(Basis.from_scale(Vector3(rx, 0.05, rz)), Vector3(x, y, z)), 1.0, Color("15151b"), 14, 3)
	w.ring(st, Transform3D(Basis.from_scale(Vector3(rx, 1.0, rz)), Vector3(x, y, z)), 1.0, 0.05, rim, 18, 5)

static func wheel_of(w, st: SurfaceTool, x: float, y: float, z: float, tilt: float = -0.4) -> void:
	w.ring(st, Transform3D(Basis(Vector3.RIGHT, PI / 2.0 + tilt), Vector3(x, y, z)), 0.19, 0.033, DARK, 14, 5)
	w.rod(st, Vector3(x, y, z), Vector3(x, y - 0.25, z - 0.25), 0.03, DARK, 5)

## A coil spring round a damper.
static func spring(w, st: SurfaceTool, a: Vector3, b: Vector3, col: Color, r: float = 0.09) -> void:
	w.rod(st, a, b, 0.035, CHROME, 5)
	var d := (b - a).normalized()
	var side := d.cross(Vector3.FORWARD if absf(d.z) < 0.9 else Vector3.RIGHT).normalized()
	for k in 5:
		w.ring(st, Transform3D(Basis(side, d, side.cross(d)), a.lerp(b, 0.12 + k * 0.19)), r, 0.022, col, 10, 4)

## Licks of flame painted along a flank (`sx` = side), from `z` backwards.
static func licks(st: SurfaceTool, sx: float, x: float, y: float, z: float, size: float) -> void:
	for layer in [[1.0, Color("ff7a1a"), 0.012], [0.62, Color("ffd23f"), 0.02]]:
		var k: float = size * layer[0]
		for q in [[0.0, 0.34, 1.0], [0.24, 0.2, 0.72], [-0.2, 0.2, 0.66]]:
			var yy: float = y + q[0] * size * 0.62
			slab(st, [Vector3(sx * x, yy, z - 0.1 * k), Vector3(sx * x, yy + q[1] * k * 0.6, z + 0.12 * k), Vector3(sx * x, yy + 0.12 * k, z + float(q[2]) * k * 1.5),
				Vector3(sx * x, yy - q[1] * k * 0.5, z + 0.2 * k)], Vector3(float(layer[2]), 0, 0), layer[1])

## A grille: dark, with bright bars. It looks towards `dir` (-1 = forwards).
static func grille(w, st: SurfaceTool, x: float, y: float, z: float, sx: float, sy: float, bars: int, upright: bool, col: Color = CHROME, dir: float = -1.0) -> void:
	w.rbox(st, w.at(x, y, z), Vector3(sx + 0.08, sy + 0.08, 0.07), col, 0.03)
	w.box(st, w.at(x, y, z + dir * 0.032), Vector3(sx, sy, 0.02), Color("15151b"))
	for k in bars:
		var f := (k + 0.5) / bars - 0.5
		w.box(st, w.at(x + (f * sx if upright else 0.0), y + (0.0 if upright else f * sy), z + dir * 0.045), Vector3(0.025 if upright else sx, sy if upright else 0.025, 0.02), col)

static func plate(w, st: SurfaceTool, y: float, z: float, col: Color) -> void:
	w.rbox(st, w.at(0, y, z), Vector3(0.44, 0.2, 0.04), Color("f4f0dc"), 0.015)
	for k in 4:
		w.box(st, w.at(-0.13 + k * 0.088, y, z + 0.024), Vector3(0.045, 0.1, 0.01), col.darkened(0.35))

## A tank's track round its wheels: `h` high, `long` from end to end.
static func track(w, st: SurfaceTool, x: float, y: float, long: float, h: float, wide: float) -> void:
	var r := h * 0.5
	var flat := long - h
	var around := flat * 2.0 + TAU * r
	var n := 30
	for k in n:
		var s := around * k / n
		var c := Vector3.ZERO
		var a := 0.0
		if s < flat:
			c = Vector3(x, y + r, -flat * 0.5 + s)
			a = PI / 2.0
		elif s < flat + PI * r:
			a = PI / 2.0 - (s - flat) / r
			c = Vector3(x, y + sin(a) * r, flat * 0.5 + cos(a) * r)
		elif s < flat * 2.0 + PI * r:
			c = Vector3(x, y - r, flat * 0.5 - (s - flat - PI * r))
			a = -PI / 2.0
		else:
			a = -PI / 2.0 - (s - flat * 2.0 - PI * r) / r
			c = Vector3(x, y + sin(a) * r, -flat * 0.5 + cos(a) * r)
		w.box(st, Transform3D(Basis(Vector3.RIGHT, PI / 2.0 - a), c), Vector3(wide, 0.09, around / n * 0.8), DARK if k % 2 == 0 else Color("3a3a44"))
