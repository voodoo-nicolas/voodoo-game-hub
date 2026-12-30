extends RefCounted

## Wave Kings: the boats and the people in them, our own models. The hulls are lofted here (a row of cross-sections from the
## stern to the bow, a skin over them); what is round on a person (torso, arms, helmet) is sculpted by Throttle's
## tools/throttle_models.py and kept in models/parts.bin, whose corners carry a SLOT number that is painted here.
## Three families, as in the engine (TYPES): "speed" = a deep V with outboards, "hydro" = a hydroplane on two sponsons with
## a tail wing, "jet" = a short, square jet boat with its engine out in the open. Which of a family one drives is looks only.
## Local space: forward = -z, up = +y, metres, y = 0 is the waterline at rest.

const S3 = preload("res://scripts/games/wave_kings/wave_kings_shapes.gd")
const Fx = preload("res://scripts/games/wave_kings/wave_kings_fx.gd")

const ARM := [0.31, 0.30]

const BOATS := [
	{"id": "marlin", "type": "speed", "name": "Blue Marlin", "price": 0},
	{"id": "skate", "type": "hydro", "name": "Skimmer", "price": 0},
	{"id": "wasp", "type": "jet", "name": "River Wasp", "price": 0},
	{"id": "varnish", "type": "speed", "name": "Old Varnish", "price": 500},
	{"id": "bull", "type": "jet", "name": "Mud Bull", "price": 800},
	{"id": "bolt", "type": "hydro", "name": "Thunderbolt", "price": 1000},
	{"id": "shark", "type": "speed", "name": "Hammerhead", "price": 1500},
	{"id": "duck", "type": "jet", "name": "Bath Duck", "price": 1900},
	{"id": "bones", "type": "hydro", "name": "Bone Skimmer", "price": 2400},
	{"id": "gold", "type": "speed", "name": "Golden Wave", "price": 0, "need": "golds6"},
]
const RIDERS := [
	{"id": "racer", "name": "Racer", "price": 0},
	{"id": "comet", "name": "Comet", "price": 0},
	{"id": "cowboy", "name": "Cowhand", "price": 350},
	{"id": "ninja", "name": "Ninja", "price": 500},
	{"id": "robot", "name": "Robot", "price": 800},
	{"id": "astro", "name": "Astronaut", "price": 1000},
	{"id": "dino", "name": "Dino Kid", "price": 1200},
	{"id": "bones", "name": "Skeleton", "price": 1600},
	{"id": "champ", "name": "Champion", "price": 0, "need": "masters"},
]
const PAINTS := [
	{"id": "red", "name": "Red", "col": Color("e5322a"), "price": 0},
	{"id": "blue", "name": "Blue", "col": Color("1f7bff"), "price": 0},
	{"id": "green", "name": "Green", "col": Color("35c13a"), "price": 0},
	{"id": "yellow", "name": "Yellow", "col": Color("ffcc14"), "price": 0},
	{"id": "orange", "name": "Orange", "col": Color("ff7a14"), "price": 0},
	{"id": "purple", "name": "Purple", "col": Color("9a45e6"), "price": 0},
	{"id": "teal", "name": "Teal", "col": Color("12c4b4"), "price": 150},
	{"id": "pink", "name": "Pink", "col": Color("ff5fa8"), "price": 150},
	{"id": "white", "name": "White", "col": Color("f2f4f7"), "price": 200},
	{"id": "black", "name": "Black", "col": Color("23252c"), "price": 200},
	{"id": "lime", "name": "Lime", "col": Color("b6f01e"), "price": 300},
	{"id": "copper", "name": "Copper", "col": Color("c8703a"), "price": 0, "need": "medals10", "shine": true},
	{"id": "chrome", "name": "Chrome", "col": Color("c9d3df"), "price": 0, "need": "tricks500", "shine": true},
]
const GRID := [Color("e5322a"), Color("1f7bff"), Color("35c13a"), Color("ffcc14"), Color("9a45e6"), Color("ff7a14")]

const STEEL := Color("9aa2ad")
const DARK := Color("24262c")
const RUBBER := Color("1b1c20")

static func info(list: Array, id: String) -> Dictionary:
	for x in list:
		if x.id == id:
			return x
	return list[0]

static func paint(i: int) -> Color:
	return GRID[posmod(i, GRID.size())]

# ---------- the sculpted parts (tools/wave_kings_models.py) ----------

enum {MAIN, SECOND, INK, METAL, SKIN, LENS, TRIM, LEGS, BOOT, GLOVE, ARMS, SEAT, PLATE}
const PARTS := "res://games/wave_kings/models/parts.bin"
static var _parts := {}

static func _load_parts() -> void:
	var b := FileAccess.get_file_as_bytes(PARTS)
	if b.size() < 8 or b.slice(0, 4).get_string_from_ascii() != "THRP":
		push_error("Wave Kings: models/parts.bin is missing")
		_parts = {"": []}
		return
	var len_ := b.decode_u32(4)
	var head: Dictionary = JSON.parse_string(b.slice(8, 8 + len_).get_string_from_utf8())
	var corners := 0
	for k in head:
		corners += int(head[k][1])
	var at := 8 + len_
	var idx_at := at + corners * 10
	for k in head:
		var h: Array = head[k]
		var n := int(h[1])
		var v := PackedVector3Array()
		var nn := PackedVector3Array()
		var sl := PackedByteArray()
		v.resize(n)
		nn.resize(n)
		sl.resize(n)
		var q := at + int(h[0]) * 10
		var scale_ := float(h[4])
		for i in n:
			v[i] = Vector3(b.decode_s16(q), b.decode_s16(q + 2), b.decode_s16(q + 4)) * scale_
			nn[i] = Vector3(b.decode_s8(q + 6), b.decode_s8(q + 7), b.decode_s8(q + 8)) / 127.0
			sl[i] = b.decode_u8(q + 9)
			q += 10
		var idx := PackedInt32Array()
		idx.resize(int(h[3]))
		q = idx_at + int(h[2]) * 2
		for i in idx.size():
			idx[i] = b.decode_u16(q + i * 2)
		_parts[k] = [v, nn, sl, idx]

## Adds sculpted part `name` to `mesh` as one more surface. `cols` = a colour per slot; `fine` false = the light version.
## The colour is darker on what faces down and in the folds, so it has shape in any light.
static func part(mesh: ArrayMesh, name: String, cols: Dictionary, fine: bool = true, move: Vector3 = Vector3.ZERO) -> void:
	if _parts.is_empty():
		_load_parts()
	var p: Array = _parts.get(name if fine else name + "~", [])
	if p.is_empty():
		return
	var pal := PackedColorArray()
	for k in 13:
		pal.append(cols.get(k, DARK))
	var src: PackedVector3Array = p[0]
	var nn: PackedVector3Array = p[1]
	var sl: PackedByteArray = p[2]
	var c := PackedColorArray()
	c.resize(src.size())
	for i in src.size():
		var col := pal[sl[i]]
		var up := nn[i].y
		c[i] = col.darkened(-0.3 * up) if up < 0.0 else col.lightened(0.05 * up)
	var v := src
	if move != Vector3.ZERO:
		v = src.duplicate()
		for i in v.size():
			v[i] += move
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = p[3]
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)

## A flat panel with four corners and a little thickness.
## Which strokes make each digit: top, upper left, upper right, middle, lower left, lower right, foot.
const STROKES := ["1110111", "0010010", "1011101", "1011011", "0111010", "1101011", "1101111", "1010010", "1111111", "1111011"]
const NUMBERS := [21, 7, 34, 88, 12, 5, 63, 47, 3, 99, 28, 11, 54]

## Everybody races under a number of their own (it goes with the paint).
static func number_of(col: Color) -> int:
	for i in PAINTS.size():
		if (PAINTS[i].col as Color).is_equal_approx(col):
			return NUMBERS[i]
	return 21

## A number `h` tall, read from the side `xf`'s +z looks to.
static func digits(st: SurfaceTool, xf: Transform3D, number: int, h: float, col: Color) -> void:
	var text := str(number)
	var wide := h * 0.52
	var t := h * 0.17
	for c in text.length():
		var on: String = STROKES[int(text[c])]
		var x := (c - (text.length() - 1) / 2.0) * (wide + t * 0.9)
		var spots := [[0, 0.5, 1], [-0.5, 0.25, 0], [0.5, 0.25, 0], [0, 0, 1], [-0.5, -0.25, 0], [0.5, -0.25, 0], [0, -0.5, 1]]
		if text[c] == "1":
			x -= wide * 0.3
		for k in 7:
			if on[k] == "1":
				var q: Array = spots[k]
				var size := Vector3(wide, t, 0.012) if q[2] == 1 else Vector3(t, h * 0.5 + t * 0.2, 0.012)
				S3.box(st, xf * S3.at(x + float(q[0]) * (wide - t), float(q[1]) * (h - t), 0), size, col)

static func panel(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, thick: float = 0.02) -> void:
	var nrm := (b - a).cross(d - a).normalized()
	var o := nrm * thick * 0.5
	S3.quad(st, a + o, b + o, c + o, d + o, col, nrm)
	S3.quad(st, a - o, b - o, c - o, d - o, col.darkened(0.1), -nrm)
	for e in [[a, b], [b, c], [c, d], [d, a]]:
		S3.quad(st, e[0] + o, e[1] + o, e[1] - o, e[0] - o, col.lightened(0.12), ((e[1] - e[0]) as Vector3).cross(nrm).normalized())

static func _rot(axis: Vector3, a: float, p: Vector3) -> Transform3D:
	return Transform3D(Basis(axis, a), p)

# ---------- hulls ----------

## A skin over cross-sections. secs = [[z, [half-profile points from the keel up and over to the middle of the deck]], ...]
## from the stern to the bow, all with the same number of points; col(strip, section) = the colour. `move`, `slim` place it.
static func loft(st: SurfaceTool, secs: Array, col: Callable, move: Vector3 = Vector3.ZERO, cap: Color = Color.BLACK) -> void:
	var m := secs.size()
	var k_n: int = secs[0][1].size()
	for sx in [1.0, -1.0]:
		var at_ := func(i: int, k: int) -> Vector3:
			var q: Vector2 = secs[i][1][k]
			return Vector3(q.x * sx, q.y, float(secs[i][0])) + move
		for k in k_n - 1:
			var nrm: Array = []
			for i in m:
				var i0 := maxi(i - 1, 0)
				var i1 := mini(i + 1, m - 1)
				if absf(float(secs[i][0]) - float(secs[i0][0])) < 0.001:      # a bulkhead: the surface breaks here
					i0 = i
				if absf(float(secs[i1][0]) - float(secs[i][0])) < 0.001:
					i1 = i
				var over: Vector3 = at_.call(i, k + 1) - at_.call(i, k)
				var by: Vector3 = at_.call(i1, k) - at_.call(i0, k) + at_.call(i1, k + 1) - at_.call(i0, k + 1)
				var n: Vector3 = over.cross(by) * -sx
				nrm.append(n.normalized() if n.length() > 0.00001 else Vector3.UP)
			for i in m - 1:
				var c: Color = col.call(k, i)
				var wall := absf(float(secs[i + 1][0]) - float(secs[i][0])) < 0.001
				var flat_ := Vector3(0, 0, 1 if (secs[i][1][k] as Vector2).y < (secs[i + 1][1][k] as Vector2).y else -1)
				for q in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k], [i + 1, k + 1], [i, k + 1]]:
					st.set_color(c.darkened(0.25) if wall else c)
					st.set_normal(flat_ if wall else nrm[q[0]])
					st.add_vertex(at_.call(q[0], q[1]))
		for k in range(1, k_n - 1):                            # the transom
			for q in [0, k, k + 1]:
				st.set_color(cap)
				st.set_normal(Vector3.BACK)
				st.add_vertex(at_.call(0, q))

## The cross-sections of a hull. d: z0 (stern), z1 (bow), beam, keel, chine, side (height of the gunwale), sheer (how much
## higher it is at the bow), rise (how far the keel comes up), fine (0 blunt .. 1 needle), pit [z from, z to, half width, floor].
static func sections(d: Dictionary, count: int) -> Array:
	var out: Array = []
	var pit: Array = d.get("pit", [])
	var zs: Array = []
	for i in count + 1:
		zs.append([lerpf(float(d.z0), float(d.z1), float(i) / count), false])
	if not pit.is_empty():
		var kept: Array = zs.filter(func(q): return q[0] > float(pit[1]) + 0.12)
		kept.append_array([[pit[1], false], [pit[1], true]])
		kept.append_array(zs.filter(func(q): return q[0] < float(pit[1]) - 0.12 and q[0] > float(pit[0]) + 0.12).map(func(q): return [q[0], true]))
		kept.append_array([[pit[0], true], [pit[0], false]])
		kept.append_array(zs.filter(func(q): return q[0] < float(pit[0]) - 0.12))
		zs = kept
	for q in zs:
		var u: float = (float(q[0]) - float(d.z0)) / (float(d.z1) - float(d.z0))
		var fine_: float = d.fine
		var e := maxf(u - (0.62 - 0.3 * fine_), 0.0) / (0.38 + 0.3 * fine_)
		var full := 1.0 - pow(e, lerpf(3.4, 1.9, fine_)) * lerpf(0.72, 0.97, fine_)
		var up := pow(maxf(u - 0.45, 0.0) / 0.55, 2.2)
		var b: float = float(d.beam) * full
		var gy: float = float(d.side) + float(d.sheer) * pow(u, 1.7)
		var cy: float = float(d.chine) + (float(d.rise) * 0.72 + 0.05) * up
		var ky: float = float(d.keel) + float(d.rise) * up
		var crown := gy + 0.02 + 0.10 * full
		var hole := float(pit[2]) if not pit.is_empty() else 0.5
		var rim := minf(hole, b * 0.72)
		var pts: Array = [Vector2(0, ky), Vector2(b * 0.80, cy), Vector2(b * 0.88, cy + 0.03), Vector2(b * 0.97, lerpf(cy, gy, 0.55)), Vector2(b, gy - 0.05), Vector2(b * 0.95, gy)]
		if q[1]:
			pts.append_array([Vector2(rim, crown), Vector2(rim * 0.94, float(pit[3])), Vector2(0, float(pit[3]))])
		else:
			pts.append_array([Vector2(rim, crown), Vector2(rim * 0.5, crown + 0.03 * full), Vector2(0, crown + 0.04 * full)])
		out.append([q[0], pts])
	return out

static func _outboard(st: SurfaceTool, x: float, col: Color, skull: bool) -> void:
	S3.rbox(st, S3.at(x, 0.36, 0.16), Vector3(0.30, 0.40, 0.46), col, 0.09)
	S3.rbox(st, S3.at(x, 0.56, 0.15), Vector3(0.26, 0.10, 0.40), Color("20232b") if not skull else Color("efe9d8"), 0.04)
	S3.rbox(st, S3.at(x, 0.02, 0.16), Vector3(0.13, 0.44, 0.22), Color("3a3e47"), 0.04)
	S3.box(st, S3.at(x, -0.14, 0.18), Vector3(0.24, 0.02, 0.32), Color("3a3e47"))

static func _tail(st: SurfaceTool, half: float, z: float, y0: float, y1: float, c: Color, second: Color, chord: float = 0.62) -> void:
	for sx in [-1.0, 1.0]:
		panel(st, Vector3(sx * half, y0, z - 0.75), Vector3(sx * half, y1 + 0.12, z - chord * 0.35), Vector3(sx * half, y1 + 0.12, z + chord * 0.6), Vector3(sx * half, y0, z + 0.25), c, 0.05)
		S3.box(st, S3.at(sx * half, y1 - 0.12, z + 0.06), Vector3(0.06, 0.10, chord * 0.9), second)
	S3.rbox(st, Transform3D(Basis(Vector3.RIGHT, 0.10), Vector3(0, y1, z)), Vector3(half * 2.0 + 0.16, 0.055, chord), second, 0.02)
	S3.rbox(st, Transform3D(Basis(Vector3.RIGHT, 0.42), Vector3(0, y1 + 0.075, z + chord * 0.52)), Vector3(half * 2.0, 0.03, chord * 0.34), c, 0.012)

## An engine standing in the open: block, blower, eight pipes.
static func _motor(st: SurfaceTool, at_: Vector3, col: Color, big: float = 1.0) -> void:
	var chrome := Color("d3dae2")
	S3.rbox(st, S3.at(at_.x, at_.y, at_.z), Vector3(0.52, 0.34, 0.72) * big, Color("3b3f49"), 0.04)
	S3.rbox(st, S3.at(at_.x, at_.y + 0.26 * big, at_.z), Vector3(0.28, 0.20, 0.52) * big, chrome, 0.05)
	S3.rbox(st, Transform3D(Basis(Vector3.RIGHT, 0.12), at_ + Vector3(0, 0.44, -0.04) * big), Vector3(0.36, 0.16, 0.42) * big, col, 0.05)
	S3.box(st, Transform3D(Basis(Vector3.RIGHT, 0.12), at_ + Vector3(0, 0.455, -0.255) * big), Vector3(0.29, 0.10, 0.02) * big, DARK)
	for sx in [-1.0, 1.0]:
		S3.rbox(st, Transform3D(Basis(Vector3.BACK, -sx * 0.6), at_ + Vector3(sx * 0.26, 0.14, 0) * big), Vector3(0.12, 0.14, 0.66) * big, chrome.darkened(0.12), 0.03)
		for k in 4:
			var a := at_ + Vector3(sx * 0.32, 0.10, -0.25 + k * 0.165) * big
			S3.rod(st, a, a + Vector3(sx * 0.20, 0.10, 0.03) * big, 0.042 * big, chrome, 7)
			S3.rod(st, a + Vector3(sx * 0.20, 0.10, 0.03) * big, a + Vector3(sx * 0.27, 0.42, 0.13) * big, 0.042 * big, chrome, 7, 0.05 * big)

## The seat, the dashboard with its wheel's column, the low screen in front.
static func _cockpit(st: SurfaceTool, gl: SurfaceTool, z: float, floor_: float, deck: float, wide: float, seat: Color, skull: bool, screen: bool = true) -> void:
	S3.rbox(st, S3.at(0, floor_ + 0.14, z + 0.06), Vector3(0.50, 0.16, 0.50), seat, 0.05)
	S3.rbox(st, Transform3D(Basis(Vector3.RIGHT, 0.16), Vector3(0, floor_ + 0.46, z + 0.33)), Vector3(0.50, 0.62, 0.13), seat, 0.05)
	S3.rbox(st, S3.at(0, deck - 0.03, z - 0.72), Vector3(wide * 1.7, 0.16, 0.20), DARK, 0.04)
	for k in 3:
		S3.cyl(gl, Transform3D(Basis(Vector3.RIGHT, PI * 0.42), Vector3(-0.2 + k * 0.2, deck + 0.0, z - 0.62)), 0.05, 0.05, 0.015, Color("ffcf6a") if not skull else Color("39ff14"), 10)
	S3.rod(st, Vector3(0, deck - 0.08, z - 0.66), Vector3(0, deck + 0.02, z - 0.46), 0.022, STEEL, 6)
	S3.ring(st, Transform3D(Basis(Vector3.RIGHT, 1.12), Vector3(0, deck + 0.03, z - 0.45)), 0.165, 0.018, DARK, 16, 5)
	if screen:
		var g := Color("16324a") if not skull else Color("0e3a1a")
		for k in 4:
			var a0 := -0.9 + k * 0.45
			var a1 := a0 + 0.45
			var p := func(a: float, h: float) -> Vector3: return Vector3(sin(a) * (wide + 0.04), deck + h, z - 0.62 - cos(a) * 0.42 + h * 0.5)
			panel(st, p.call(a0, 0.0), p.call(a1, 0.0), p.call(a1, 0.24), p.call(a0, 0.24), g.lightened(0.09 * (k % 2)), 0.015)
			S3.rod(st, p.call(a0, 0.24), p.call(a1, 0.24), 0.016, STEEL.lightened(0.2), 5)

## {hull, glow, drive (what turns when it steers, or null), drive_at, hip, wheel, flames, tail (z of the stern), wide}
static func build(kind: String, col: Color, skull: bool, fine: bool) -> Dictionary:
	var type := str(info(BOATS, kind).type)
	var st := S3.new_st()
	var gl := S3.new_st()
	var dr := S3.new_st()
	var second := Color("f4f5f7") if col.get_luminance() < 0.55 else Color("22242b")
	var seat := Color("23252c")
	var n := 18 if fine else 11
	var out := {"type": type, "flames": [], "drive": null, "drive_at": Vector3.ZERO}
	if skull:
		second = second.lerp(Color("2a1840"), 0.35)
	match kind:
		"gold":
			col = Color("f2b41c"); second = Color("fff1c2"); seat = Color("7a2018")
		"bones":
			second = Color("efe9d8"); col = col.darkened(0.35)
		"shark":
			second = Color("e9eef2")
	match type:
		"speed":
			var wood: bool = kind == "varnish"
			var secs := sections({"z0": 2.75, "z1": -3.55, "beam": 1.08, "keel": -0.42, "chine": -0.13, "side": 0.44, "sheer": 0.30, "rise": 0.86, "fine": 0.82, "pit": [-0.15, 1.45, 0.62, 0.02]}, n)
			var ma := Color("8a4322")
			loft(st, secs, func(k: int, i: int) -> Color:
				if k <= 0:
					return second if not wood else Color("a8322a")
				if k <= 2:
					return second.darkened(0.12) if not wood else Color("f2ead8")
				if k == 3:
					return col if not wood else ma
				if k == 4:
					return second if not wood else ma.lightened(0.08)
				if k == 5:
					return col if not wood else ma.lightened(0.10 + 0.05 * (i % 2))
				if k >= 6 and float(secs[mini(i + 1, secs.size() - 1)][0]) < -0.2:
					return (second if k == 7 else col.lightened(0.06)) if not wood else ma.lightened(0.14 - 0.05 * (i % 2))
				return Color("3a3d46") if not wood else Color("5a2a18"), Vector3.ZERO, col.darkened(0.2) if not wood else ma)
			out.hip = Vector3(0, 0.26, 0.62)
			_cockpit(st, gl, 0.62, 0.02, 0.60, 0.62, seat if not wood else Color("c9a26a"), skull)
			S3.rod(st, Vector3(0, 0.80, -3.2), Vector3(0, 0.84, -3.45), 0.05, STEEL, 7)                # the bow cleat and the rails
			for sx in [-1.0, 1.0]:
				S3.rod(st, Vector3(sx * 0.50, 0.90, -2.35), Vector3(sx * 0.70, 0.80, -1.45), 0.017, STEEL.lightened(0.2), 5)
				S3.rod(st, Vector3(sx * 0.50, 0.90, -2.35), Vector3(sx * 0.46, 0.74, -2.35), 0.015, STEEL, 4)
				S3.rod(st, Vector3(sx * 0.70, 0.80, -1.45), Vector3(sx * 0.70, 0.62, -1.45), 0.015, STEEL, 4)
				digits(st, Transform3D(Basis(Vector3.UP, sx * PI / 2.0 + sx * 0.03) * Basis(Vector3.RIGHT, -0.12), Vector3(sx * 1.085, 0.22, 0.75)), number_of(col), 0.34, second if col.get_luminance() < 0.55 else DARK)
			if wood:                                            # planks, a flag, chrome
				for k in 5:
					S3.box(st, S3.at(-0.36 + k * 0.18, 0.655 + 0.022 * (2 - absi(k - 2)), 2.1), Vector3(0.012, 0.02, 1.2), Color("f2ead8"))
				S3.rod(st, Vector3(0, 0.6, 2.62), Vector3(0, 1.45, 2.9), 0.018, Color("d8b26a"), 5)
				panel(st, Vector3(0, 1.4, 2.89), Vector3(0, 1.05, 2.78), Vector3(0, 1.1, 3.35), Vector3(0, 1.42, 3.4), col, 0.012)
				out.flames = [Vector3(-0.5, 0.05, 2.85), Vector3(0.5, 0.05, 2.85)]
				for sx in [-0.5, 0.5]:
					S3.rod(st, Vector3(sx, 0.05, 2.6), Vector3(sx, 0.05, 2.86), 0.07, STEEL.lightened(0.15), 9)
			else:
				S3.rbox(st, S3.at(0, 0.62, 1.95), Vector3(1.0, 0.16, 0.75), col.lightened(0.05), 0.06)       # the padded deck behind the seat
				for sx in [-0.34, 0.34]:
					_outboard(dr, sx, col if kind != "gold" else Color("fff1c2"), skull)
				out.drive = true
				out.drive_at = Vector3(0, 0.20, 2.78)
				out.flames = [Vector3(-0.34, 0.42, 3.2), Vector3(0.34, 0.42, 3.2)]
			if kind == "shark":
				panel(st, Vector3(0, 0.66, 1.75), Vector3(0, 1.55, 2.55), Vector3(0, 1.45, 2.75), Vector3(0, 0.66, 2.7), col, 0.07)
				for sx in [-1.0, 1.0]:
					S3.ball(st, S3.at(sx * 0.62, 0.52, -2.25), 0.14, Color("fffbe8"), 9, 6)
					S3.ball(st, S3.at(sx * 0.70, 0.53, -2.32), 0.07, DARK, 7, 5)
					for k in 6:
						var z := -3.18 + k * 0.17
						var x := 0.30 + k * 0.095
						S3.cyl(st, Transform3D(Basis(Vector3.RIGHT, PI), Vector3(sx * x, 0.34 - k * 0.028, z)), 0.05, 0.0, 0.16, Color("ffffff"), 4)
					for k in 3:
						S3.box(st, Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(sx * 1.05, 0.22, -0.55 + k * 0.16)), Vector3(0.05, 0.28, 0.035), col.darkened(0.5))
			if kind == "gold":
				_tail(st, 0.72, 2.3, 0.5, 1.35, col, second, 0.5)
			out.tail = 2.75
			out.wide = 1.0
		"hydro":
			var pod := sections({"z0": 3.0, "z1": -2.75, "beam": 0.62, "keel": -0.06, "chine": 0.02, "side": 0.50, "sheer": -0.14, "rise": 0.42, "fine": 0.95, "pit": [-0.55, 0.62, 0.42, 0.10]}, n)
			loft(st, pod, func(k: int, i: int) -> Color: return second if k <= 2 else (col if k in [3, 5] or float(pod[mini(i + 1, pod.size() - 1)][0]) < -0.6 and k < 7 else (second if k in [4, 7] else Color("2c2f38"))), Vector3.ZERO, DARK)
			var ski := sections({"z0": 0.35, "z1": -3.15, "beam": 0.36, "keel": -0.30, "chine": -0.22, "side": 0.30, "sheer": 0.05, "rise": 0.50, "fine": 0.75}, n - 3)
			for sx in [-1.0, 1.0]:
				loft(st, ski, func(k: int, _i: int) -> Color: return second if k <= 2 else (col if k != 4 else second.darkened(0.1)), Vector3(sx * 1.18, 0, 0), col.darkened(0.3))
				digits(st, Transform3D(Basis(Vector3.UP, sx * PI / 2.0), Vector3(sx * 1.555, 0.13, -0.75)), number_of(col), 0.26, second if col.get_luminance() < 0.55 else DARK)
			# the flat deck that holds the sponsons, and carries on to the tail
			var deck := [[-2.35, 0.95, 0.40], [-1.6, 1.22, 0.42], [0.35, 1.24, 0.44], [2.95, 0.98, 0.34]]
			for k in 3:
				var a: Array = deck[k]
				var b: Array = deck[k + 1]
				panel(st, Vector3(-a[1], a[2], a[0]), Vector3(a[1], a[2], a[0]), Vector3(b[1], b[2], b[0]), Vector3(-b[1], b[2], b[0]), col if k != 1 else col.lightened(0.05), 0.075)
			for sx in [-1.0, 1.0]:
				panel(st, Vector3(sx * 1.05, 0.44, 0.4), Vector3(sx * 0.98, 0.36, 2.95), Vector3(sx * 0.92, 0.02, 2.95), Vector3(sx * 1.05, -0.05, 0.6), col.darkened(0.1), 0.05)
				panel(st, Vector3(sx * 0.72, 0.485, -1.9), Vector3(sx * 0.86, 0.485, -1.9), Vector3(sx * 0.86, 0.50, 0.3), Vector3(sx * 0.72, 0.50, 0.3), second, 0.012)
			_tail(st, 0.94, 2.62, 0.36, 1.52, col, second if kind != "bones" else col.lightened(0.1))
			out.hip = Vector3(0, 0.28, 0.10)
			_cockpit(st, gl, 0.10, 0.10, 0.60, 0.42, seat, skull)
			if kind == "bolt":                                  # a turbine: a long barrel with a mouth and a burning end
				S3.rod(st, Vector3(0, 0.80, 0.75), Vector3(0, 0.76, 2.2), 0.27, STEEL.lightened(0.1), 14)
				S3.rod(st, Vector3(0, 0.80, 0.60), Vector3(0, 0.80, 0.80), 0.30, col, 14, 0.27)
				S3.rod(st, Vector3(0, 0.76, 2.2), Vector3(0, 0.74, 2.75), 0.27, DARK, 14, 0.19)
				S3.rod(gl, Vector3(0, 0.742, 2.70), Vector3(0, 0.74, 2.77), 0.15, Color("ff8a1a") if not skull else Color("39ff14"), 12)
				for k in 5:
					S3.ring(st, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0.79 - k * 0.008, 0.95 + k * 0.28)), 0.272, 0.014, DARK, 14, 4)
				S3.rbox(st, S3.at(0, 0.96, 2.62), Vector3(1.9, 0.035, 0.3), second, 0.012)
				out.flames = [Vector3(0, 0.74, 2.85)]
			else:
				_motor(st, Vector3(0, 0.66, 1.35), col if kind != "bones" else Color("efe9d8"), 0.92)
				out.flames = [Vector3(-0.52, 0.98, 1.62), Vector3(0.52, 0.98, 1.62)]
			if kind == "bones":
				var bone := Color("efe9d8")
				for k in 5:
					for sx in [-1.0, 1.0]:
						var z := -1.75 + k * 0.42
						S3.rod(st, Vector3(sx * 0.30, 0.56, z), Vector3(sx * 0.80, 0.60, z + 0.08), 0.04, bone, 6)
						S3.rod(st, Vector3(sx * 0.80, 0.60, z + 0.08), Vector3(sx * 1.32, 0.40, z + 0.22), 0.038, bone, 6, 0.016)
				S3.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.92, 1.15)), Vector3(0, 0.52, -2.45)), 0.36, bone, 13, 9)
				S3.rbox(st, S3.at(0, 0.24, -2.66), Vector3(0.34, 0.18, 0.28), bone, 0.06)
				for sx in [-0.14, 0.14]:
					S3.ball(st, S3.at(sx, 0.54, -2.79), 0.10, Color("0c0c10"), 9, 6)
					S3.ball(gl, S3.at(sx, 0.54, -2.875), 0.034, Color("ff3a20") if not skull else Color("39ff14"), 6, 4)
				for k in 5:
					S3.box(st, S3.at(-0.12 + k * 0.06, 0.24, -2.81), Vector3(0.012, 0.13, 0.012), DARK)
			out.tail = 2.95
			out.wide = 1.5
		_:
			var jl := sections({"z0": 2.05, "z1": -2.35, "beam": 1.0, "keel": -0.30, "chine": -0.14, "side": 0.56, "sheer": 0.16, "rise": 0.72, "fine": 0.36, "pit": [-0.75, 0.72, 0.70, 0.02]}, n - 3)
			loft(st, jl, func(k: int, i: int) -> Color:
				if k <= 0:
					return second
				if k <= 2:
					return DARK
				if k == 3:
					return (col if i % 4 < 2 else DARK) if kind == "wasp" else col
				if k == 4:
					return second if kind != "duck" else col
				if k == 5:
					return col
				if k >= 6 and float(jl[mini(i + 1, jl.size() - 1)][0]) < -0.8:
					return col.lightened(0.05) if k != 7 or kind == "duck" else (DARK if kind == "wasp" else second)
				return Color("3a3d46"), Vector3.ZERO, col.darkened(0.25))
			out.hip = Vector3(0, 0.26, 0.02)
			_cockpit(st, gl, 0.02, 0.02, 0.72, 0.68, seat, skull, kind != "bull")
			_motor(st, Vector3(0, 0.66, 1.32), col if kind != "duck" else Color("ff8a1a"), 1.05 if kind == "bull" else 0.92)
			S3.rod(st, Vector3(0, 0.02, 1.95), Vector3(0, 0.02, 2.12), 0.21, STEEL, 12)
			S3.rod(dr, Vector3(0, 0, 0), Vector3(0, 0, 0.30), 0.19, DARK, 12, 0.14)
			out.drive = true
			out.drive_at = Vector3(0, 0.02, 2.10)
			out.flames = [Vector3(-0.56, 1.12, 1.56), Vector3(0.56, 1.12, 1.56)]
			for sx in [-1.0, 1.0]:
				digits(st, Transform3D(Basis(Vector3.UP, sx * PI / 2.0) * Basis(Vector3.RIGHT, -0.08), Vector3(sx * 1.01, 0.24, 1.25)), number_of(col), 0.30, second if col.get_luminance() < 0.55 else DARK)
				S3.rbox(st, S3.at(sx * 1.0, 0.60, -0.1), Vector3(0.10, 0.10, 3.5), Color("1d1f26"), 0.04)              # rubber along the sides
			if kind == "bull":                                  # a cage, lamps, a rack of horns
				var pipe := Color("1f2229")
				for sx in [-0.70, 0.70]:
					S3.rod(st, Vector3(sx, 0.65, -0.72), Vector3(sx * 0.86, 1.52, -0.35), 0.035, pipe, 7)
					S3.rod(st, Vector3(sx * 0.86, 1.52, -0.35), Vector3(sx * 0.86, 1.52, 0.52), 0.035, pipe, 7)
					S3.rod(st, Vector3(sx * 0.86, 1.52, 0.52), Vector3(sx, 0.65, 0.85), 0.035, pipe, 7)
					S3.rod(st, Vector3(sx * 0.62, 0.80, -1.85), Vector3(sx * 1.35, 0.96, -1.95), 0.07, Color("efe6cf"), 7, 0.05)
					S3.rod(st, Vector3(sx * 1.35, 0.96, -1.95), Vector3(sx * 1.55, 1.30, -2.05), 0.05, Color("efe6cf"), 7, 0.008)
				for z in [-0.35, 0.52]:
					S3.rod(st, Vector3(-0.60, 1.52, z), Vector3(0.60, 1.52, z), 0.035, pipe, 7)
				for k in 4:
					S3.cyl(gl, Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(-0.39 + k * 0.26, 1.62, -0.38)), 0.085, 0.085, 0.03, Color("fff2c0") * 0.8, 10)
					S3.cyl(st, Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(-0.39 + k * 0.26, 1.62, -0.25)), 0.09, 0.10, 0.12, pipe, 10)
			elif kind == "duck":
				var y := Color("ffd21e") if not skull else Color("8fd21e")
				S3.ball(st, S3.at(0, 1.02, -1.62), 0.46, y, 16, 11)
				S3.ball(st, Transform3D(Basis.from_scale(Vector3(1.1, 0.7, 1.0)), Vector3(0, 0.74, -1.45)), 0.42, y, 14, 9)
				S3.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.34, 1.0)), Vector3(0, 0.93, -2.08)), 0.23, Color("ff7a14"), 12, 7)
				for sx in [-0.21, 0.21]:
					S3.ball(st, S3.at(sx, 1.16, -1.98), 0.085, Color("ffffff"), 9, 6)
					S3.ball(st, S3.at(sx * 1.04, 1.165, -2.04), 0.045, DARK, 7, 5)
				for k in 3:
					S3.ball(st, Transform3D(Basis(Vector3.RIGHT, -0.5 - 0.25 * k) * Basis.from_scale(Vector3(0.35, 1.0, 0.4)), Vector3(-0.06 + k * 0.06, 1.48, -1.52 + 0.05 * k)), 0.14, y, 7, 5)
			out.tail = 2.05
			out.wide = 0.95
	out.hull = Fx.sunny(st.commit())
	out.glow = gl.commit()
	if out.drive != null:
		out.drive = Fx.sunny(dr.commit())
	out.wheel = (out.hip as Vector3) + Vector3(0, float({"speed": 0.63, "hydro": 0.63}.get(type, 0.75)) - (out.hip as Vector3).y, -0.45)
	return out

# ---------- riders ----------

## Colours and shape of a rider: jersey, sleeves, trousers, boots, gloves, and which head.
static func outfit(kind: String, col: Color) -> Dictionary:
	var second := Color("f4f5f7") if col.get_luminance() < 0.55 else Color("22242b")
	match kind:
		"comet":
			return {"top": Color("f4f5f7"), "arm": col, "legs": Color("2a2d3a"), "stripe": col, "boot": Color("f0f0f0"), "glove": col, "head": "pony", "helmet": col.lightened(0.05), "trim": Color("ffffff")}
		"cowboy":
			return {"top": Color("b5472e"), "arm": Color("b5472e"), "legs": Color("38598c"), "stripe": Color("5a3418"), "boot": Color("6b3e1f"), "glove": Color("c99a5a"), "head": "hat", "helmet": Color("a87440"), "trim": Color("5a3418"), "skin": Color("e0ab80")}
		"ninja":
			return {"top": Color("1e2028"), "arm": Color("1e2028"), "legs": Color("1e2028"), "stripe": col, "boot": Color("15161b"), "glove": col.darkened(0.2), "head": "ninja", "helmet": Color("1e2028"), "trim": col, "skin": Color("d9a377")}
		"robot":
			return {"top": Color("aab4c0"), "arm": Color("7f8a98"), "legs": Color("8f9aa8"), "stripe": col, "boot": Color("4a515c"), "glove": Color("4a515c"), "head": "robot", "helmet": Color("b9c3cf"), "trim": col}
		"astro":
			return {"top": Color("eef1f5"), "arm": Color("eef1f5"), "legs": Color("e2e7ee"), "stripe": col, "boot": Color("c4ccd6"), "glove": Color("aab3bf"), "head": "astro", "helmet": Color("f5f7fa"), "trim": Color("ffb52e")}
		"dino":
			return {"top": Color("57b84a"), "arm": Color("57b84a"), "legs": Color("4aa03e"), "stripe": Color("f3e2a0"), "boot": Color("3a7f30"), "glove": Color("4aa03e"), "head": "dino", "helmet": Color("57b84a"), "trim": Color("ff9a2e"), "skin": Color("f0c8a0")}
		"bones":
			return {"top": Color("1b1c22"), "arm": Color("efe9d8"), "legs": Color("efe9d8"), "stripe": Color("efe9d8"), "boot": Color("2a2c34"), "glove": Color("efe9d8"), "head": "skull", "helmet": Color("efe9d8"), "trim": col, "thin": 0.55}
		"champ":
			return {"top": Color("f2b41c"), "arm": Color("ffffff"), "legs": Color("ffffff"), "stripe": Color("f2b41c"), "boot": Color("f2b41c"), "glove": Color("f2b41c"), "head": "helmet", "helmet": Color("ffcf3a"), "trim": Color("ffffff")}
	return {"top": col, "arm": second, "legs": Color("2a2d3a") if second.get_luminance() > 0.5 else Color("e8e9ee"), "stripe": col, "boot": Color("f0f0f0"), "glove": Color("22242b"), "head": "helmet", "helmet": col, "trim": second}

## A bone of the skeleton along +y from its joint.
static func _bone(len_: float, r0: float, r1: float, col: Color, extra: Callable = Callable()) -> ArrayMesh:
	var st := S3.new_st()
	S3.cyl(st, S3.at(0, 0, 0), r0 * 0.6, r1 * 0.6, len_, col, 9)
	S3.ball(st, S3.at(0, 0, 0), r0, col, 8, 5)
	S3.ball(st, S3.at(0, len_, 0), r1, col, 8, 5)
	if extra.is_valid():
		extra.call(st)
	return Fx.sunny(st.commit())

## {torso, head, arm0, arm1}: he sits in the boat, his legs are never seen. Torso from the hips (origin) up to the shoulders (+y), its front is -z.
static func rider(kind: String, col: Color, fine: bool = true) -> Dictionary:
	var o := outfit(kind, col)
	if kind == "bones":
		return _skeleton(o, col, fine)
	var c := {MAIN: o.top, ARMS: o.arm, LEGS: o.legs, TRIM: o.stripe, SECOND: o.get("vest", o.trim), INK: Color("23252c"), GLOVE: o.glove, BOOT: o.boot, METAL: STEEL, SKIN: o.get("skin", Color("e6b48c"))}
	var t := S3.new_st()
	var back: Color = c[SECOND]
	digits(t, Transform3D(Basis(Vector3.RIGHT, -0.05), Vector3(0, 0.375, 0.143)), number_of(col), 0.15, Color("ffffff") if back.get_luminance() < 0.6 else Color("22242b"))
	if kind == "astro":
		S3.rbox(t, S3.at(0, 0.34, 0.23), Vector3(0.3, 0.36, 0.17), Color("d4dbe4"), 0.05)
		S3.box(t, S3.at(0, 0.32, 0.32), Vector3(0.16, 0.12, 0.012), o.stripe)
	if kind == "dino":
		for q in 4:
			panel(t, Vector3(0, 0.1 + q * 0.12, 0.12), Vector3(0, 0.16 + q * 0.12, 0.25), Vector3(0, 0.22 + q * 0.12, 0.12), Vector3(0, 0.1 + q * 0.12, 0.12), o.trim, 0.03)
	var out := {"torso": t.commit(), "head": _head(str(o.head), o, fine)}
	part(out.torso, "torso", c, fine)
	for k in ["arm0", "arm1"]:
		out[k] = ArrayMesh.new()
		part(out[k], k, c, fine)
	return out

static func _skeleton(o: Dictionary, _col: Color, fine: bool) -> Dictionary:
	var t := S3.new_st()
	S3.rbox(t, S3.at(0, 0.02, 0), Vector3(0.24, 0.13, 0.15), o.arm, 0.05)
	S3.rod(t, Vector3(0, 0.05, 0.02), Vector3(0, 0.6, 0.03), 0.03, o.arm, 6)
	for r in 5:
		S3.ring(t, Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.72)), Vector3(0, 0.2 + r * 0.065, 0)), 0.125 + 0.02 * sin(r * 0.8), 0.014, o.arm, 14, 5)
	S3.rod(t, Vector3(-0.19, 0.48, 0.01), Vector3(0.19, 0.48, 0.01), 0.028, o.arm, 6)
	S3.box(t, S3.at(0, 0.34, -0.1), Vector3(0.05, 0.26, 0.02), o.arm)
	return {"torso": t.commit(), "head": _head(str(o.head), o, fine),
		"arm0": _bone(ARM[0], 0.040, 0.034, o.arm),
		"arm1": _bone(ARM[1], 0.034, 0.026, o.arm, func(st: SurfaceTool): S3.rbox(st, S3.at(0, ARM[1] + 0.0, 0), Vector3(0.08, 0.09, 0.07), o.glove, 0.03))}

static func _head(kind: String, o: Dictionary, fine: bool = true) -> ArrayMesh:
	var st := S3.new_st()
	var c: Color = o.helmet
	var trim: Color = o.trim
	var skin: Color = o.get("skin", Color("e6b48c"))
	match kind:
		"hat":
			S3.ball(st, S3.at(0, 0.0, 0), 0.125, skin, 12, 8)
			S3.ball(st, S3.at(0, -0.018, -0.128), 0.021, skin.darkened(0.06), 7, 5)               # nose, moustache, a red scarf
			for sx in [-0.03, 0.03]:
				S3.ball(st, Transform3D(Basis(Vector3.BACK, signf(sx) * -0.35).scaled(Vector3(1.0, 0.42, 0.5)), Vector3(sx, -0.046, -0.117)), 0.036, Color("5a3a22"), 8, 5)
			S3.cyl(st, S3.at(0, -0.175, -0.01), 0.125, 0.085, 0.085, Color("d8382a"), 14)
			S3.rbox(st, S3.at(0, 0.02, -0.105), Vector3(0.21, 0.065, 0.05), Color("2a2d36"), 0.02)  # goggles
			S3.box(st, S3.at(0, 0.022, -0.133), Vector3(0.17, 0.04, 0.01), Color("ffb23a"))
			S3.cyl(st, S3.at(0, 0.075, 0), 0.225, 0.235, 0.022, c, 18)
			S3.cyl(st, S3.at(0, 0.09, 0), 0.125, 0.095, 0.13, c, 14)
			S3.cyl(st, S3.at(0, 0.09, 0), 0.128, 0.126, 0.03, trim, 14)
		"ninja":
			S3.ball(st, S3.at(0, 0, 0), 0.135, c, 13, 9)
			S3.rbox(st, S3.at(0, 0.02, -0.09), Vector3(0.2, 0.06, 0.1), skin, 0.025)
			for sx in [-0.045, 0.045]:
				S3.ball(st, S3.at(sx, 0.02, -0.14), 0.017, Color("15161b"), 6, 4)
			S3.ring(st, S3.at(0, 0.075, 0), 0.122, 0.022, trim, 16, 5)
			for k in 2:                                       # the knot's ends fly behind
				panel(st, Vector3(-0.02 + k * 0.04, 0.09, 0.13), Vector3(0.01 + k * 0.04, 0.07, 0.13), Vector3(0.04 + k * 0.07, 0.03 - k * 0.05, 0.38), Vector3(-0.0 + k * 0.07, 0.07 - k * 0.05, 0.38), trim, 0.01)
		"robot":
			S3.rbox(st, S3.at(0, 0.0, 0), Vector3(0.25, 0.23, 0.24), c, 0.045)
			S3.rbox(st, S3.at(0, 0.025, -0.115), Vector3(0.2, 0.08, 0.03), Color("14161c"), 0.012)
			for sx in [-0.05, 0.05]:
				S3.box(st, S3.at(sx, 0.025, -0.134), Vector3(0.045, 0.045, 0.008), Color("6af0ff"))
			for k in 4:
				S3.box(st, S3.at(-0.045 + k * 0.03, -0.07, -0.122), Vector3(0.014, 0.045, 0.008), DARK)
			S3.rod(st, Vector3(0, 0.11, 0), Vector3(0, 0.22, 0), 0.01, STEEL, 5)
			S3.ball(st, S3.at(0, 0.23, 0), 0.028, trim, 8, 5)
			for sx in [-0.135, 0.135]:
				S3.cyl(st, _rot(Vector3.BACK, PI / 2.0, Vector3(sx + 0.02, 0, 0)), 0.045, 0.045, 0.04, STEEL, 9)
		"astro":
			S3.ball(st, S3.at(0, 0.0, 0), 0.185, c, 16, 11)
			S3.ball(st, Transform3D(Basis.from_scale(Vector3(0.95, 0.78, 0.62)), Vector3(0, 0.01, -0.085)), 0.165, Color("f0a020"), 14, 9)
			S3.ball(st, Transform3D(Basis.from_scale(Vector3(0.5, 0.2, 0.3)), Vector3(-0.05, 0.07, -0.165)), 0.08, Color("fff0c0"), 8, 5)
			S3.ring(st, S3.at(0, -0.15, 0), 0.115, 0.03, Color("aab3bf"), 16, 5)
		"dino":
			S3.ball(st, S3.at(0, 0.02, 0.01), 0.165, c, 14, 9)
			S3.rbox(st, S3.at(0, 0.07, -0.13), Vector3(0.21, 0.09, 0.2), c, 0.04)
			S3.ball(st, S3.at(0, -0.03, -0.075), 0.105, skin, 10, 7)
			for sx in [-0.04, 0.04]:
				S3.ball(st, S3.at(sx, -0.015, -0.17), 0.014, Color("15161b"), 6, 4)
			for sx in [-0.08, 0.08]:
				S3.ball(st, S3.at(sx, 0.135, -0.08), 0.042, Color("fffbe8"), 8, 6)
				S3.ball(st, S3.at(sx * 1.1, 0.14, -0.112), 0.019, DARK, 6, 4)
			for k in 5:
				S3.cyl(st, Transform3D(Basis(Vector3.RIGHT, PI), Vector3(-0.08 + k * 0.04, 0.03, -0.215)), 0.013, 0.0, 0.035, Color("fffbe8"), 4)
			for k in 3:
				panel(st, Vector3(0, 0.17 - k * 0.07, 0.03 + k * 0.05), Vector3(0, 0.26 - k * 0.07, 0.1 + k * 0.06), Vector3(0, 0.12 - k * 0.07, 0.12 + k * 0.045), Vector3(0, 0.17 - k * 0.07, 0.03 + k * 0.05), trim, 0.03)
		"skull":
			S3.ball(st, Transform3D(Basis.from_scale(Vector3(0.95, 1.0, 1.08)), Vector3(0, 0.03, 0)), 0.145, c, 14, 10)
			S3.rbox(st, S3.at(0, -0.085, -0.055), Vector3(0.14, 0.09, 0.12), c, 0.03)
			for sx in [-0.052, 0.052]:
				S3.ball(st, S3.at(sx, 0.015, -0.128), 0.04, Color("0c0c10"), 9, 6)
				S3.ball(st, S3.at(sx, 0.015, -0.162), 0.012, trim, 6, 4)
			S3.cyl(st, _rot(Vector3.RIGHT, -PI / 2.0, Vector3(0, -0.035, -0.135)), 0.017, 0.0, 0.02, Color("0c0c10"), 3)
			for k in 5:
				S3.box(st, S3.at(-0.05 + k * 0.025, -0.088, -0.116), Vector3(0.006, 0.06, 0.008), DARK)
			for k in 7:                                       # a mohawk
				S3.box(st, Transform3D(Basis(Vector3.RIGHT, -0.5 + k * 0.27), Vector3(0, 0.17 - absf(k - 2) * 0.022, -0.09 + k * 0.045)), Vector3(0.03, 0.11, 0.05), trim)
		_:
			# an helmet with goggles, sculpted (tools/wave_kings_models.py helmet())
			if kind == "pony":
				for k in 7:
					S3.ball(st, S3.at(0.012 * sin(k * 1.3), -0.055 - k * 0.04, 0.165 + k * 0.022), 0.045 - absf(k - 2.0) * 0.005, Color("b8632a").lightened(0.05 * (k % 2)), 8, 5)
			var m: ArrayMesh = st.commit()
			part(m, "helmet", {MAIN: c, SECOND: trim if trim.get_luminance() > 0.12 else Color("f4f5f7"), INK: Color("1a1c22"), LENS: Color("ffa62e") if c.b > c.r else Color("4fc3ff"), TRIM: trim.darkened(0.1)}, fine)
			return m
	return Fx.sunny(st.commit())

# ---------- posing ----------

## Two bones from `a` towards `b`; the joint bends towards `pole`. Returns [joint, end].
static func joint(a: Vector3, b: Vector3, l0: float, l1: float, pole: Vector3) -> Array:
	var v := b - a
	var d := clampf(v.length(), absf(l0 - l1) + 0.02, l0 + l1 - 0.004)
	var u := v.normalized() if v.length() > 0.001 else Vector3.DOWN
	var x := (l0 * l0 - l1 * l1 + d * d) / (2.0 * d)
	var h := sqrt(maxf(l0 * l0 - x * x, 0.0))
	var p := (pole - u * pole.dot(u))
	p = p.normalized() if p.length() > 0.001 else u.cross(Vector3.RIGHT).normalized()
	return [a + u * x + p * h, a + u * d]

## A piece whose +y runs from `a` to `b`, its front (-z) towards `front`.
static func along(a: Vector3, b: Vector3, front: Vector3) -> Transform3D:
	var y := (b - a).normalized()
	var z := -(front - y * front.dot(y))
	z = z.normalized() if z.length() > 0.001 else y.cross(Vector3.RIGHT).normalized()
	return Transform3D(Basis(y.cross(z), y, z), a)
