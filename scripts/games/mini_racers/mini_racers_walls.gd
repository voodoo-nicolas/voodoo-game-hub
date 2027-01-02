extends RefCounted

## Mini Racers: what closes a room in, as house.bin has it: walls with their openings (doors into a passage, windows, the gate
## and the gap in the fence), ceilings, the attic's sloping roof, beams, stairs, banisters, raised beds; outdoors the board
## fence, the house and the trees. Called by mini_racers_rooms.gd (`r`), in the room's own coordinates.
## A wall: [x0, z0, x1, z1, foot, height, openings]; an opening: [middle along it, half width, sill, top, kind].
## A block: [x, foot, z, width, height, depth, turn in degrees, kind].

const Parts = preload("res://scripts/games/mini_racers/mini_racers_parts.gd")
const Looks = preload("res://scripts/games/mini_racers/mini_racers_looks.gd")

const OFF := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
const CURTAINS := {"living": Color("c9953c"), "bedroom": Color("d8a0b0"), "kids": Color("5fa8e8"), "bath": Color("ffd0c0"), "kitchen": Color("e8553c"), "stairs": Color("7a9ab0")}
const PASSAGE := 100.0         # how deep the way through a door goes
const THICK := 3.0             # half a wall between two rooms

var r            # mini_racers_rooms.gd
var w            # the world
var root: Node3D
var room := ""

func build(rooms) -> void:
	r = rooms
	w = r.w
	root = r.root
	room = r.room
	var d: Dictionary = r.r
	if d.has("garden"):
		for q in d.walls:
			_fence(q)
		_trees()
	elif d.has("roof"):
		_rooftop()
	else:
		for k in d.walls.size():
			_room_wall(d.walls[k], k > 3)
		if room == "attic":
			_attic_roof()
		else:
			_ceiling(float(d.high))
	for q in d.get("blocks", []):
		_block(q)
	if d.has("hatch"):
		_hatch(d.hatch)

## Where along a wall: a transform whose +z looks into the room, x runs along the wall.
static func on_wall(p: Vector2, q: Vector2, u: float, y: float) -> Transform3D:
	var d := (q - p).normalized()
	var m := p.lerp(q, u)
	return Transform3D(Basis(Vector3(d.x, 0, d.y), Vector3.UP, Vector3(-d.y, 0, d.x)), Vector3(m.x, y, m.y))

## The wall's two ends so that its front looks at the middle of the room, and its openings counted from the first.
func _facing(q: Array, back: bool = false) -> Dictionary:
	var a := Vector2(q[0], q[1])
	var b := Vector2(q[2], q[3])
	var d := (b - a).normalized()
	var turned := Vector2(-d.y, d.x).dot((a + b) / 2.0) > 0.0
	if back:
		turned = not turned
	var list: Array = []
	for o in q[6]:
		list.append([a.distance_to(b) - float(o[0]) if turned else float(o[0]), float(o[1]), float(o[2]), float(o[3]), str(o[4])])
	list.sort_custom(func(x, y): return x[0] < y[0])
	return {"a": b if turned else a, "b": a if turned else b, "open": list, "long": a.distance_to(b)}

func _pane(st: SurfaceTool, xf: Transform3D, x0: float, y0: float, x1: float, y1: float, tone: float) -> void:
	if x1 - x0 < 0.01 or y1 - y0 < 0.01:
		return
	var c := [Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)]
	for k in [0, 2, 1, 0, 3, 2]:
		st.set_color(Color(tone, tone, tone))
		st.set_normal(xf.basis.z)
		st.set_uv(c[k])
		st.add_vertex(xf * Vector3(c[k].x, c[k].y, 0))

## A papered or tiled wall with its skirting, doors and windows. Between two rooms (`inner`) it has two faces.
func _room_wall(q: Array, inner: bool) -> void:
	var s: Dictionary = Looks.ROOMS[room]
	var trim: Color = s.trim
	var foot := float(q[4])
	var up := float(q[5])
	var st: SurfaceTool = w.new_st()
	var tr: SurfaceTool = w.new_st()
	for face in (2 if inner else 1):
		var f := _facing(q, face == 1)
		var xf := on_wall(f.a, f.b, 0.0, foot)
		if inner:
			xf.origin += xf.basis.z * THICK
		var tone: float = 0.84 + 0.16 * absf(xf.basis.z.dot(Vector3(0.45, 0, 0.9)))
		var x := 0.0
		for o in f.open + [[float(f.long) + 1.0, 1.0, 0.0, 0.0, "end"]]:
			var x0: float = minf(float(o[0]) - float(o[1]), f.long)
			_pane(st, xf, x, 0.0, x0, up, tone)
			if x0 - x > 0.5:
				w.box(tr, xf * w.at((x + x0) / 2.0, 3.4, 0.6), Vector3(x0 - x, 6.8, 1.2), trim)
				w.box(tr, xf * w.at((x + x0) / 2.0, 7.1, 0.4), Vector3(x0 - x, 0.8, 0.8), trim.darkened(0.08))
			if room in ART_ON and up > 90.0:
				_hang(tr, xf, x + 12.0, x0 - 12.0)
			if str(o[4]) == "end":
				break
			var x1 := float(o[0]) + float(o[1])
			_pane(st, xf, x0, 0.0, x1, float(o[2]), tone)
			_pane(st, xf, x0, float(o[3]), x1, up, tone)
			if float(o[2]) > 8.0:
				w.box(tr, xf * w.at(float(o[0]), 3.4, 0.6), Vector3(x1 - x0, 6.8, 1.2), trim)
			var mid: Transform3D = xf * w.at(float(o[0]), (float(o[2]) + float(o[3])) / 2.0, 0)
			if str(o[4]) == "window":
				_window(mid, float(o[1]), (float(o[3]) - float(o[2])) / 2.0)
			else:
				_doorway(tr, xf, o, inner)
			x = x1
		if room not in ["attic"]:
			w.box(tr, xf * w.at(float(f.long) / 2.0, up - 1.6, 0.9), Vector3(f.long, 3.4, 2.6), trim)
	w.mesh_of(st, _paper(s), root).cast_shadow = OFF
	w.mesh_of(tr, w.lit_mat, root).cast_shadow = OFF

## Framed pictures along a free stretch of wall, no two beside each other alike: hills, a boat, a flower, shapes, a cat.
const ART_ON := ["living", "bedroom", "kids", "stairs", "office", "kitchen"]
var _hung := 0
func _hang(st: SurfaceTool, xf: Transform3D, x0: float, x1: float) -> void:
	var n := int((x1 - x0) / 105.0 + 0.55)
	for i in n:
		_hung += 1
		var k := _hung * 7 + room.length() * 3
		var at := x0 + (x1 - x0) * (i + 0.5) / n + float(k % 5 - 2) * 4.0
		var big := 1.0 + 0.16 * (k % 4)
		var h := Vector2(20.0, 14.0) * big if k % 3 != 0 else Vector2(13.0, 18.0) * big      # half its width and height
		_picture(st, xf * w.at(at, 70.0 + 5.0 * (k % 3), 0.0), h, _hung % 5, k)

func _picture(st: SurfaceTool, xf: Transform3D, h: Vector2, what: int, k: int) -> void:
	var frame: Color = [Color("8a5a34"), Color("f4efe4"), Color("33302e"), Color("d8a53a")][k % 4]
	for sd: float in [-1.0, 1.0]:
		w.box(st, xf * w.at(sd * (h.x + 0.9), 0, 0.8), Vector3(1.8, h.y * 2.0 + 3.6, 1.8), frame)
		w.box(st, xf * w.at(0, sd * (h.y + 0.9), 0.8), Vector3(h.x * 2.0 + 3.6, 1.8, 1.8), frame.lightened(0.06))
	_flat(st, xf, [Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)], Color("f6f1e6"), 0.3)
	h *= 0.84
	var sky: Color = [Color("a8d8e8"), Color("f6c88a"), Color("c8dcc0"), Color("f0d8dc"), Color("bcc8e8")][k % 5]
	_flat(st, xf, [Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)], sky, 0.4)
	var m := minf(h.x, h.y)
	match what:
		0:          # hills under a sun
			_disc(st, xf, Vector2(h.x * 0.45, h.y * 0.4), m * 0.26, Color("fff0a8"), 0.5)
			for q in [[-0.1, 0.45, Color("7fb08a")], [-0.5, 0.05, Color("4f8a62")]]:
				var pts: Array = [Vector2(-h.x, -h.y)]
				for i in 13:
					var u := i / 12.0
					pts.append(Vector2(lerpf(-h.x, h.x, u), h.y * (float(q[0]) + 0.28 * sin(u * 5.0 + float(q[1]) * 7.0))))
				pts.append(Vector2(h.x, -h.y))
				_strip(st, xf, pts, -h.y, q[2], 0.55 if float(q[0]) > -0.3 else 0.65)
		1:          # a boat on the water
			_flat(st, xf, [Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, -h.y * 0.25), Vector2(-h.x, -h.y * 0.25)], Color("3f7fa8"), 0.5)
			_flat(st, xf, [Vector2(-m * 0.32, -m * 0.45), Vector2(m * 0.32, -m * 0.45), Vector2(m * 0.5, -m * 0.16), Vector2(-m * 0.5, -m * 0.16)], Color("c8452f"), 0.6)
			_flat(st, xf, [Vector2(0.03 * m, -m * 0.08), Vector2(m * 0.42, -m * 0.08), Vector2(0.03 * m, m * 0.7), Vector2(0.03 * m, m * 0.7)], Color.WHITE, 0.6)
			_flat(st, xf, [Vector2(-m * 0.32, -m * 0.08), Vector2(-m * 0.05, -m * 0.08), Vector2(-m * 0.05, m * 0.55), Vector2(-m * 0.05, m * 0.55)], Color("fbe6c0"), 0.6)
		2:          # a flower
			_flat(st, xf, [Vector2(-m * 0.04, -h.y), Vector2(m * 0.04, -h.y), Vector2(m * 0.04, m * 0.1), Vector2(-m * 0.04, m * 0.1)], Color("4f8a4a"), 0.5)
			for i in 7:
				_disc(st, xf, Vector2(0, m * 0.2) + Vector2.from_angle(i * TAU / 7.0) * m * 0.3, m * 0.19, [Color("e85a7a"), Color("ff9a3c"), Color("8a6ad0")][k % 3], 0.55)
			_disc(st, xf, Vector2(0, m * 0.2), m * 0.2, Color("ffd84a"), 0.65)
		3:          # shapes
			_disc(st, xf, Vector2(-h.x * 0.3, h.y * 0.2), m * 0.5, Color("e8553c"), 0.5)
			_flat(st, xf, [Vector2(-h.x * 0.1, -h.y * 0.8), Vector2(h.x * 0.75, -h.y * 0.8), Vector2(h.x * 0.75, h.y * 0.05), Vector2(-h.x * 0.1, h.y * 0.05)], Color("2f6f9a"), 0.55)
			_disc(st, xf, Vector2(h.x * 0.42, h.y * 0.42), m * 0.24, Color("ffc83a"), 0.6)
		_:          # the cat, as it sees itself
			var fur: Color = [Color("e08a3c"), Color("6d747f"), Color("30303a")][k % 3]
			_disc(st, xf, Vector2(0, -h.y * 0.15 - m * 0.1), m * 0.55, fur, 0.5)
			for sd: float in [-1.0, 1.0]:
				_flat(st, xf, [Vector2(sd * m * 0.5, 0), Vector2(sd * m * 0.1, m * 0.28), Vector2(sd * m * 0.46, m * 0.66), Vector2(sd * m * 0.46, m * 0.66)], fur, 0.55)
				_disc(st, xf, Vector2(sd * m * 0.22, -m * 0.14), m * 0.11, Color("f4ee6a"), 0.6)
				_disc(st, xf, Vector2(sd * m * 0.22, -m * 0.14), m * 0.05, Color("201c24"), 0.7)
			_disc(st, xf, Vector2(0, -m * 0.36), m * 0.07, Color("e88a98"), 0.6)

func _flat(st: SurfaceTool, xf: Transform3D, c: Array, col: Color, z: float) -> void:
	var v: Array = c.map(func(p): return xf * Vector3(p.x, p.y, z))
	var across: bool = (c[1] - c[0]).cross(c[2] - c[1]) < 0.0
	if across:
		v.reverse()
	w.quad(st, v[0], v[1], v[2], v[3], col, xf.basis.z)

func _disc(st: SurfaceTool, xf: Transform3D, o: Vector2, r0: float, col: Color, z: float) -> void:
	for i in 9:
		var a := Vector2.from_angle(TAU * i / 18.0 - PI / 2.0) * r0
		var b := Vector2.from_angle(TAU * (i + 1) / 18.0 - PI / 2.0) * r0
		_flat(st, xf, [o + a, o + b, o + Vector2(-b.x, b.y), o + Vector2(-a.x, a.y)], col, z)

func _strip(st: SurfaceTool, xf: Transform3D, top: Array, y0: float, col: Color, z: float) -> void:
	for i in range(1, top.size() - 2):
		_flat(st, xf, [Vector2(top[i].x, y0), Vector2(top[i + 1].x, y0), top[i + 1], top[i]], col, z)

func _paper(s: Dictionary) -> ShaderMaterial:
	return Looks.material(Looks.WALL, {"kind": s.wall, "w1": s.w1, "w2": s.w2, "tint": w.wash})

## An open door: its white frame, and (in an outer wall) the hallway behind it, lit from its far end.
func _doorway(tr: SurfaceTool, xf: Transform3D, o: Array, inner: bool) -> void:
	var trim := Color("fbf8ef")
	var at := float(o[0])
	var hw := float(o[1])
	var y0 := float(o[2])
	var y1 := float(o[3])
	var deep := -THICK * 2.0 if inner else -5.0
	for sd: float in [-1.0, 1.0]:
		w.box(tr, xf * w.at(at + sd * (hw + 2.4), (y0 + y1) / 2.0, 0.6), Vector3(4.8, y1 - y0, 1.8), trim)
		w.box(tr, xf * w.at(at + sd * (hw + 0.2), (y0 + y1) / 2.0, deep / 2.0), Vector3(0.5, y1 - y0, -deep), trim.darkened(0.1))
	w.box(tr, xf * w.at(at, y1 + 2.4, 0.6), Vector3(hw * 2.0 + 9.6, 4.8, 1.8), trim)
	w.box(tr, xf * w.at(at, y1 - 0.2, deep / 2.0), Vector3(hw * 2.0, 0.5, -deep), trim.darkened(0.16))
	if inner:
		return
	var h: Dictionary = Looks.ROOMS["hall"]
	var st: SurfaceTool = w.new_st()
	var wide := hw + 9.0
	for sd: float in [-1.0, 1.0]:
		var side: Transform3D = xf * Transform3D(Basis(Vector3.UP, -sd * PI / 2.0), Vector3(at + sd * wide, 0, 0))
		if sd < 0.0:
			_pane(st, side, 0.0, y0, PASSAGE, y1 + 14.0, 0.80)
		else:
			_pane(st, side, -PASSAGE, y0, 0.0, y1 + 14.0, 0.80)
		for z in [deep - 0.2]:
			_pane(st, xf * Transform3D(Basis(Vector3.UP, PI), Vector3(at + sd * (hw + 4.5), 0, z)), -4.5, y0, 4.5, y1 + 14.0, 0.7)
	w.mesh_of(st, _paper(h), root).cast_shadow = OFF
	var ends: SurfaceTool = w.new_st()
	w.quad(ends, Vector3(at - wide, y1 + 14.0, deep), Vector3(at + wide, y1 + 14.0, deep), Vector3(at + wide, y1 + 14.0, -PASSAGE), Vector3(at - wide, y1 + 14.0, -PASSAGE), Color("e8e2d4"), Vector3.DOWN)
	w.mesh_of(ends, w.lit_mat, root).transform = xf
	var gl: SurfaceTool = w.new_st()       # the next room, bright
	var far: Color = (w.light.hz as Color).lerp(Color("ffe2a8"), 0.5)
	for k in 6:
		w.quad(gl, Vector3(at - wide, y0 + (y1 + 14.0 - y0) * k / 6.0, -PASSAGE), Vector3(at + wide, y0 + (y1 + 14.0 - y0) * k / 6.0, -PASSAGE), Vector3(at + wide, y0 + (y1 + 14.0 - y0) * (k + 1) / 6.0, -PASSAGE), Vector3(at - wide, y0 + (y1 + 14.0 - y0) * (k + 1) / 6.0, -PASSAGE), far.darkened(0.42 - 0.05 * k), Vector3(0, 0, 1))
	var glow: MeshInstance3D = w.mesh_of(gl, w.glow_mat, root)
	glow.transform = xf
	glow.cast_shadow = OFF
	var c: Vector3 = xf * Vector3(at, y0, -PASSAGE / 2.0)
	var along := absf(xf.basis.z.x) > 0.5
	var half := Vector2(PASSAGE / 2.0, wide) if along else Vector2(wide, PASSAGE / 2.0)
	r.plane("parquet", Vector2(c.x, c.z) - half, Vector2(c.x, c.z) + half, c.y - 0.03)

func _ceiling(high: float) -> void:
	var st: SurfaceTool = w.new_st()
	w.quad(st, Vector3(r.lo.x, high, r.lo.y), Vector3(r.hi.x, high, r.lo.y), Vector3(r.hi.x, high, r.hi.y), Vector3(r.lo.x, high, r.hi.y), Color("f2ede2"), Vector3.DOWN)
	# a lamp in the middle: a shade on its cord
	var c: Vector2 = (r.lo + r.hi) / 2.0
	w.cyl(st, w.at(c.x, high - 20.0, c.y), 0.35, 0.35, 20.0, Color("5a5048"), 6)
	w.cyl(st, w.at(c.x, high - 30.0, c.y), 13.0, 5.0, 10.0, Looks.ROOMS[room].w2 if room != "bath" else Color("f6f2e8"), 28)
	w.mesh_of(st, w.lit_mat, root).cast_shadow = OFF
	var gl: SurfaceTool = w.new_st()
	w.ball(gl, w.at(c.x, high - 27.5, c.y), 3.4, Color("ffe9b8").darkened(0.0 if w.is_night() else 0.45), 14, 8)
	w.mesh_of(gl, w.glow_mat, root).cast_shadow = OFF

## The attic: its roof slopes from two low sides up to the ridge, on rafters; the two gables go up into it.
func _attic_roof() -> void:
	var s: Dictionary = Looks.ROOMS[room]
	var a: Vector2 = r.lo
	var b: Vector2 = r.hi
	var y := float(r.r.high)
	var top := y + 84.0
	var deep := (b.y - a.y) / 2.0
	var mid := (a.y + b.y) / 2.0
	var slope := Vector2(deep, top - y).length()
	var st: SurfaceTool = w.new_st()
	var tr: SurfaceTool = w.new_st()
	for sd: float in [-1.0, 1.0]:
		var xf := Transform3D(Basis(Vector3(-sd, 0, 0), Vector3(0, top - y, -sd * deep).normalized(), Vector3(0, -deep, -sd * (top - y)).normalized()), Vector3(0, y, mid + sd * deep))
		_pane(st, xf, a.x, 0.0, b.x, slope, 0.86)
		for k in 11:
			var x := lerpf(a.x, b.x, (k + 0.5) / 11.0)
			w.rod(tr, Vector3(x, y - 1.0, mid + sd * deep), Vector3(x, top - 1.5, mid), 2.2, Color("6a4a2e"), 5)
		var gx := b.x if sd > 0.0 else a.x
		for c in [[Vector3(gx, y, mid - deep), Vector3(gx, y, mid + deep), Vector3(gx, top, mid)]]:
			for k in [0, 1, 2]:
				st.set_color(Color(0.84, 0.84, 0.84))
				st.set_normal(Vector3(-sd, 0, 0))
				st.set_uv(Vector2(c[k].z, c[k].y))
				st.add_vertex(c[k])
	w.rod(tr, Vector3(a.x, top - 1.0, mid), Vector3(b.x, top - 1.0, mid), 3.0, Color("5a3e26"), 6)
	w.mesh_of(st, _paper(s), root).cast_shadow = OFF
	w.mesh_of(tr, w.lit_mat, root).cast_shadow = OFF

## The way down out of the attic: a hole in the boards, its frame, and a ladder into the light below.
func _hatch(q: Array) -> void:
	var c := Vector3(q[0], 0, q[1])
	var h := Vector2(q[2], q[3]) / 2.0
	var st: SurfaceTool = w.new_st()
	var wood := Color("9a6b3e")
	for sd: float in [-1.0, 1.0]:
		w.box(st, w.at(c.x, 0.3, c.z + sd * (h.y + 1.5)), Vector3(h.x * 2.0 + 6.0, 1.0, 3.0), wood)
		w.box(st, w.at(c.x + sd * (h.x + 1.5), 0.3, c.z), Vector3(3.0, 1.0, h.y * 2.0), wood)
		w.box(st, w.at(c.x, -30.0, c.z + sd * h.y), Vector3(h.x * 2.0, 60.0, 0.4), Color("d8cdb8"))
		w.box(st, w.at(c.x + sd * h.x, -30.0, c.z), Vector3(0.4, 60.0, h.y * 2.0), Color("cfc4ae"))
	for sd: float in [-1.0, 1.0]:
		w.rod(st, Vector3(c.x + h.x - 3.0, 14.0, c.z + sd * 9.0 - 8.0), Vector3(c.x + h.x - 14.0, -70.0, c.z + sd * 9.0 - 8.0), 0.9, wood.lightened(0.1), 7)
	for k in 9:
		var u := k / 9.0
		w.rod(st, Vector3(c.x + h.x - 3.0 - 11.0 * u, 10.0 - 78.0 * u, c.z - 17.0), Vector3(c.x + h.x - 3.0 - 11.0 * u, 10.0 - 78.0 * u, c.z + 1.0), 0.6, wood, 6)
	w.mesh_of(st, w.lit_mat, root).cast_shadow = OFF
	var gl: SurfaceTool = w.new_st()
	w.quad(gl, c + Vector3(-h.x, -60, -h.y), c + Vector3(h.x, -60, -h.y), c + Vector3(h.x, -60, h.y), c + Vector3(-h.x, -60, h.y), Color("ffe2a0").darkened(0.2), Vector3.UP)
	w.mesh_of(gl, w.glow_mat, root).cast_shadow = OFF

# ---------- beams, stairs, raised beds ----------

func _block(q: Array) -> void:
	var size := Vector3(q[3], q[4], q[5])
	var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(float(q[6]))), Vector3(float(q[0]), float(q[1]) + size.y / 2.0, float(q[2])))
	var st: SurfaceTool = w.new_st()
	var oak := Color("a8703f")
	match str(q[7]):
		"beam", "post":
			var c := Color("775436") if room == "attic" else Color("f4eee0")
			w.rbox(st, xf, size, c, 0.5)
			if str(q[7]) == "post" and room != "attic":
				w.rbox(st, xf * w.at(0, size.y / 2.0 - 2.0, 0), Vector3(size.x + 3.0, 4.0, size.z + 3.0), c, 0.5)
				w.rbox(st, xf * w.at(0, -size.y / 2.0 + 3.0, 0), Vector3(size.x + 3.0, 6.0, size.z + 3.0), c, 0.5)
		"landing":
			w.box(st, xf * w.at(0, -0.6, 0), size - Vector3(0, 1.2, 0), Color("f0e9da"))
			for k in int(size.z / 8.0):
				w.box(st, xf * w.at(0.6, size.y / 2.0 - 0.6, -size.z / 2.0 + 4.0 + k * 8.0), Vector3(size.x + 1.2, 1.2, 7.9), oak.darkened(0.06 * (k % 3)))
		"step":
			w.box(st, xf * w.at(0, -0.8, 0), size - Vector3(0, 1.6, 0), Color("f4eee0"))
			w.rbox(st, xf * w.at(0.8, size.y / 2.0 - 0.8, 0), Vector3(size.x + 1.6, 1.6, size.z + 2.0), oak, 0.4)
			w.box(st, xf * w.at(0.9, size.y / 2.0 + 0.05, 0), Vector3(size.x - 0.6, 0.2, size.z * 0.62), Color("8a2f34"))      # the runner
		"banister":
			w.rbox(st, xf * w.at(0, size.y / 2.0 - 1.2, 0), Vector3(size.x + 1.6, 2.4, size.z), oak, 0.9)
			for k in int(size.z / 7.0):
				w.cyl(st, xf * w.at(0, -size.y / 2.0, -size.z / 2.0 + 3.5 + k * 7.0), 0.9, 0.7, size.y - 2.0, Color("f8f4ea"), 8)
			for sd: float in [-1.0, 1.0]:
				w.rbox(st, xf * w.at(0, 2.0, sd * (size.z / 2.0 - 2.0)), Vector3(4.4, size.y + 4.0, 4.4), oak, 0.6)
				w.ball(st, xf * w.at(0, size.y / 2.0 + 5.4, sd * (size.z / 2.0 - 2.0)), 2.6, oak, 14, 8)
		"bed":
			var wood := Color("9a6f48")
			for sd: float in [-1.0, 1.0]:
				for y in 2:
					w.rbox(st, xf * w.at(0, -size.y / 2.0 + size.y * (0.25 + 0.5 * y), sd * (size.z / 2.0 - 1.0)), Vector3(size.x, size.y / 2.0 - 0.2, 2.0), wood.darkened(0.07 * y), 0.3)
					w.rbox(st, xf * w.at(sd * (size.x / 2.0 - 1.0), -size.y / 2.0 + size.y * (0.25 + 0.5 * y), 0), Vector3(2.0, size.y / 2.0 - 0.2, size.z - 4.0), wood.darkened(0.07 * y + 0.04), 0.3)
			w.box(st, xf * w.at(0, -0.6, 0), Vector3(size.x - 4.0, size.y - 1.2, size.z - 4.0), Color("4f3522"))
			for k in 60:
				var p := Vector3((r.rng.randf() - 0.5) * (size.x - 8.0), size.y / 2.0 - 1.3, (r.rng.randf() - 0.5) * (size.z - 8.0))
				w.ball(st, xf * w.at(p.x, p.y, p.z), r.rng.randf_range(0.5, 1.4), Color("5d4029").darkened(0.12 * (k % 3)), 6, 4)
		"dormer":
			w.box(st, xf, size, Color("efe6d2"))
			for k in int(size.y / 5.0):
				w.box(st, xf * w.at(0, -size.y / 2.0 + k * 5.0, 0), Vector3(size.x + 0.4, 0.5, size.z + 0.4), Color("d8cdb4"))
			for sd: float in [-1.0, 1.0]:        # its own little roof
				var b := Basis(Vector3.BACK, -sd * 0.62)
				w.box(st, xf * Transform3D(b, Vector3(sd * size.x * 0.27, size.y / 2.0 + size.x * 0.19, 1.5)), Vector3(size.x * 0.72, 2.4, size.z + 7.0), Color("a8503c"))
			_window(xf * w.at(0, 2.0, size.z / 2.0 + 0.3), size.x * 0.28, size.y * 0.30, false)
		_:
			w.rbox(st, xf, size, oak, 0.5)
	w.mesh_of(st, w.lit_mat, root)

# ---------- outdoors ----------

## One side of the garden: a board fence with its gate or its hole; where there is a door, it is the house.
func _fence(q: Array) -> void:
	var f := _facing(q)
	var up := float(q[5])
	var xf := on_wall(f.a, f.b, 0.0, 0.0)
	for o in f.open:
		if str(o[4]) == "door":
			_house(f, xf, o)
			return
	var board: SurfaceTool = w.new_st()
	w.rbox(board, w.at(0, 0.5, 0), Vector3(8.3, 1.0, 1.4), Color("e8dfca") if room == "garden" else Color("c98f5c"), 0.03)
	var mesh := board.commit()
	var point: SurfaceTool = w.new_st()
	var tone := Color("e8dfca") if room == "garden" else Color("c98f5c")
	w.quad(point, Vector3(-4.15, 0, 0.7), Vector3(4.15, 0, 0.7), Vector3(0, 5, 0.7), Vector3(0, 5, 0.7), tone, Vector3(0, 0, 1))
	w.quad(point, Vector3(-4.15, 0, -0.7), Vector3(4.15, 0, -0.7), Vector3(0, 5, -0.7), Vector3(0, 5, -0.7), tone, Vector3(0, 0, -1))
	var tips := point.commit()
	var tr: SurfaceTool = w.new_st()
	var x := 4.5
	var k := 0
	var boards := {}
	var heads := {}
	while x < float(f.long):
		var from := -3.0
		var skip := false
		for o in f.open:
			var off := absf(x - float(o[0]))
			if off < float(o[1]) + (1.0 if str(o[4]) == "gap" else 5.0):
				if str(o[4]) == "gap":       # broken off: an uneven edge
					from = float(o[3]) - 9.0 * pow(off / float(o[1]), 2.0) + 3.0 * sin(k * 2.3)
				else:
					skip = true
		if not skip:
			var key := int(x / 110.0)
			if not boards.has(key):
				boards[key] = []
				heads[key] = []
			var tall := up - 6.0 + 1.5 * sin(k * 1.7)
			boards[key].append(xf * Transform3D(Basis.from_scale(Vector3(1, tall - from, 1)), Vector3(x, from, 0)))
			heads[key].append(xf * w.at(x, tall, 0))
			if from > 0.0:
				for j in 4:                  # splinters
					w.rod(tr, xf * Vector3(x - 3.0 + j * 2.0, from + 0.5, 0), xf * Vector3(x - 3.4 + j * 2.2, from - 2.0 - 2.0 * absf(sin(k * 3.1 + j * 1.9)), 0.4), 0.7, tone.lightened(0.12), 4, 0.05)
		x += 9.0
		k += 1
	for key in boards:
		w.many(mesh, boards[key], w.lit_mat, root)
		w.many(tips, heads[key], w.lit_mat, root)
	var cuts: Array = [0.0]                  # the rails behind the boards, interrupted at the openings
	for o in f.open:
		cuts.append_array([float(o[0]) - float(o[1]) - 2.0, float(o[0]) + float(o[1]) + 2.0])
	cuts.append(float(f.long))
	for j in range(0, cuts.size(), 2):
		for y in [up * 0.24, up * 0.72]:
			w.box(tr, xf * w.at((cuts[j] + cuts[j + 1]) / 2.0, y, 1.5), Vector3(cuts[j + 1] - cuts[j], 5.0, 1.8), tone.darkened(0.12))
	for o in f.open:
		if str(o[4]) == "gate":              # two posts and a beam over the way through
			for sd: float in [-1.0, 1.0]:
				w.rbox(tr, xf * w.at(float(o[0]) + sd * (float(o[1]) + 4.0), float(o[3]) / 2.0, 0), Vector3(7.0, float(o[3]) + 4.0, 7.0), Color("8a5f3a"), 0.6)
				w.ball(tr, xf * w.at(float(o[0]) + sd * (float(o[1]) + 4.0), float(o[3]) + 5.0, 0), 4.2, Color("8a5f3a"), 14, 8)
			w.rbox(tr, xf * w.at(float(o[0]), float(o[3]) - 3.0, 0), Vector3(float(o[1]) * 2.0 + 20.0, 6.0, 4.0), Color("9a6b42"), 0.6)
	w.mesh_of(tr, w.lit_mat, root)
	# ivy up the boards here and there
	var ivy: Array = []
	x = 40.0
	while x < float(f.long) - 30.0:
		if r.rng.randf() < 0.5 and not f.open.any(func(o): return absf(x - float(o[0])) < float(o[1]) + 40.0):
			ivy.append(xf * Transform3D(Basis(Vector3.UP, PI), Vector3(x, 0, 1.0)))
		x += 66.0
	if not ivy.is_empty():
		w.many(Parts.mesh("ivy"), ivy, w.plant_mat, root)

## The back of the house with its door, two windows and a step.
func _house(f: Dictionary, xf: Transform3D, o: Array) -> void:
	var st: SurfaceTool = w.new_st()
	var high := 230.0
	var at := float(o[0])
	_pane(st, xf, 0.0, -2.0, at - float(o[1]), high, 0.95)
	_pane(st, xf, at + float(o[1]), -2.0, f.long, high, 0.95)
	_pane(st, xf, at - float(o[1]), float(o[3]), at + float(o[1]), high, 0.95)
	w.mesh_of(st, Looks.material(Looks.WALL, {"kind": 4, "w1": Color("f3e2b8"), "w2": Color("ecd8a8"), "tint": w.wash}), root).cast_shadow = OFF
	var tr: SurfaceTool = w.new_st()
	_doorway(tr, xf, o, false)
	w.box(tr, xf * w.at(float(f.long) / 2.0, high, 5.0), Vector3(f.long, 5.0, 14.0), Color("fbf8ef"))
	w.mesh_of(tr, w.lit_mat, root).cast_shadow = OFF
	for u in [0.52, 0.80]:
		if absf(u * float(f.long) - at) > 80.0:
			_window(xf * w.at(u * float(f.long), 82.0, 0), 32.0, 30.0, false)

func _trees() -> void:
	var st: SurfaceTool = w.new_st()
	var mid: Vector2 = (r.lo + r.hi) / 2.0
	var size: Vector2 = (r.hi - r.lo) / 2.0
	for k in 40:
		var a: float = TAU * (k + r.rng.randf_range(-0.3, 0.3)) / 40.0
		var c: Vector2 = mid + Vector2(cos(a), sin(a)) * (size.length() * 1.05 + r.rng.randf_range(20.0, 170.0))
		if room == "garden" and c.x < r.lo.x:       # the house stands there
			continue
		var big: float = r.rng.randf_range(44.0, 90.0)
		var g: Color = Color("4f9440").lerp(Color("3a7a4a"), r.rng.randf()).darkened(0.05 * (k % 3))
		if k % 3 == 0:
			w.cyl(st, w.at(c.x, 0, c.y), 13.0, 9.0, 150.0, Color("7a5a3e"), 9)
			_crown(st, Vector3(c.x, 200, c.y), big * 1.5, g, 9)
		else:
			_crown(st, Vector3(c.x, 10, c.y), big * 1.1, g, 6)
	w.mesh_of(st, w.lit_mat, root).cast_shadow = OFF

## Up on the roof: gutters, ridge tiles, the house below, the street with its trees and the neighbours' roofs.
func _rooftop() -> void:
	var st: SurfaceTool = w.new_st()
	var a: Vector2 = r.lo
	var b: Vector2 = r.hi
	var q: Array = r.r.roof
	var low := float(q[1]) - b.y * float(q[2])
	for k in int((b.x - a.x) / 10.0):        # the ridge
		w.cyl(st, Transform3D(Basis(Vector3.BACK, -PI / 2.0), Vector3(a.x + k * 10.0, float(q[1]) + 0.2, float(q[0]))), 2.2, 1.9, 10.4, Color("b05a40").darkened(0.07 * (k % 3)), 10)
	for sd: float in [-1.0, 1.0]:
		w.rod(st, Vector3(a.x - 2, low - 1.0, sd * (b.y + 2.0)), Vector3(b.x + 2, low - 1.0, sd * (b.y + 2.0)), 2.4, Color("dfe4e6"), 12)
		w.box(st, w.at(0, -95.0, sd * (b.y - 8.0)), Vector3(b.x - a.x - 12.0, 182.0, 4.0), Color("f0e2c0"))
		w.box(st, w.at(sd * (b.x - 6.0), -95.0, 0), Vector3(4.0, 182.0, (b.y - 8.0) * 2.0), Color("e6d6b0"))
	for k in 9:             # neighbours
		var g := TAU * k / 9.0 + 0.3
		var c := Vector3(cos(g) * 760.0, -190.0, sin(g) * 700.0)
		var tile: Color = [Color("8a4a3a"), Color("5f6a78"), Color("9a6a42")][k % 3]
		w.box(st, w.at(c.x, c.y + 70.0, c.z), Vector3(210, 140, 170), [Color("f2e6cc"), Color("d8e2e4"), Color("ecd2c0")][k % 3])
		for sd: float in [-1.0, 1.0]:
			w.quad(st, c + Vector3(-112, 138, sd * 95.0), c + Vector3(112, 138, sd * 95.0), c + Vector3(112, 200, 0), c + Vector3(-112, 200, 0), tile, Vector3(0, 1, sd))
	for k in 26:
		var g := TAU * k / 26.0
		var far: float = r.rng.randf_range(360.0, 560.0)
		_crown(st, Vector3(cos(g) * far, r.rng.randf_range(-120.0, -60.0), sin(g) * far), r.rng.randf_range(50.0, 84.0), Color("4f8a44").darkened(0.05 * (k % 4)), 6)
	w.mesh_of(st, w.lit_mat, root).cast_shadow = OFF

## A window: `xf` = its middle on the wall, looking into the room; hw, hh = half its width and height.
func _window(xf: Transform3D, hw: float, hh: float, rays: bool = true) -> void:
	var round_ := false
	var l: Dictionary = w.light
	var night := bool(l.get("night", false)) and str(w.track.light) != "dark"
	var gl: SurfaceTool = w.new_st()
	var fr: SurfaceTool = w.new_st()
	var trim := Color("ffffff")
	for k in 6:       # the sky, from the horizon up (the glow material shines it up)
		var c := (l.hz as Color).lerp(l.sky, k / 5.0).darkened(0.34)
		w.box(gl, w.at(0, -hh + (k + 0.5) * hh / 3.0, 0.5), Vector3(hw * 2.0, hh / 3.0 + 0.05, 0.3), c)
	if night:
		w.ball(gl, Transform3D(Basis.from_scale(Vector3(1, 1, 0.05)), Vector3(12, 10, 0.8)), 6.0, Color("d8d2b8"), 18, 10)
	elif room != "roof":
		for k in 5:
			w.ball(gl, Transform3D(Basis.from_scale(Vector3(1.5, 0.8, 0.02)), Vector3((-0.76 + k * 0.38) * hw, -hh + 2.0, 0.8)), (0.26 + 0.09 * (k % 2)) * hw, Color("33602e") if not w.skull() else Color("2a0f3a"), 10, 6)
	var glass: MeshInstance3D = w.mesh_of(gl, w.glow_mat, root)
	glass.transform = xf
	glass.cast_shadow = OFF
	for x: float in ([-hw, 0.0, hw] if not round_ else [0.0]):
		w.box(fr, w.at(x, 0, 1.4), Vector3(3.0 if x != 0.0 else 1.6, hh * 2.0 + 3.0, 2.6), trim)
	for y: float in ([-hh, 0.0, hh] if not round_ else [0.0]):
		w.box(fr, w.at(0, y, 1.4), Vector3(hw * 2.0 + 3.0, 3.0 if y != 0.0 else 1.6, 2.6), trim)
	w.rbox(fr, w.at(0, -hh - 1.8, 2.6), Vector3(hw * 2.0 + 7.0, 1.6, 5.4), trim, 0.4)
	if CURTAINS.has(room):
		var cloth: Color = CURTAINS[room]
		var long := minf(14.0, xf.origin.y - hh - 6.0) if room in ["living", "bedroom", "kids", "stairs"] else -hh * 1.1
		for sd: float in [-1.0, 1.0]:
			for k in 4:
				w.rod(fr, Vector3(sd * (hw + 0.6 + k * 2.9), hh + 4.0, 3.0), Vector3(sd * (hw + 2.0 + k * 2.7), -hh - long, 3.6), 1.9, cloth.darkened(0.09 * (k % 2)), 7)
		w.rod(fr, Vector3(-hw - 15.0, hh + 5.0, 4.0), Vector3(hw + 15.0, hh + 5.0, 4.0), 0.7, Color("8a6a44"), 8)
	var fm: MeshInstance3D = w.mesh_of(fr, w.lit_mat, root)
	fm.transform = xf
	fm.cast_shadow = OFF
	if not rays or hh < 20.0 or w.quality == 0 or str(w.track.light) == "tv":
		return
	# light falling in, dusty
	var st: SurfaceTool = w.new_st()
	for k in 3:
		var x0 := lerpf(-hw, hw, (k + 0.12) / 3.0)
		var x1 := lerpf(-hw, hw, (k + 0.88) / 3.0)
		var c := [[Vector3(x0, hh * 0.9, 3), Vector2(0, 0)], [Vector3(x1, hh * 0.9, 3), Vector2(1, 0)], [Vector3(x1 + 30, -xf.origin.y + 1.0, 96), Vector2(1, 1)], [Vector3(x0 + 30, -xf.origin.y + 1.0, 96), Vector2(0, 1)]]
		for j in [0, 1, 2, 0, 2, 3]:
			st.set_uv(c[j][1])
			st.add_vertex(c[j][0])
	var sm: MeshInstance3D = w.mesh_of(st, Looks.material(Looks.SHAFT, {"tint": l.sun, "strength": 0.05 if night else 0.085}), root)
	sm.transform = xf
	sm.name = "Shaft"
	sm.cast_shadow = OFF

## Leaves in heaps: small heaps round a big one, lighter where the sun is.
func _crown(st: SurfaceTool, c: Vector3, big: float, g: Color, many: int) -> void:
	w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.85, 1.0)), c), big * 0.86, g.darkened(0.22), 9, 6)
	for k in many * 2:
		var u := 1.0 - 1.5 * (k + 0.5) / (many * 2.0)          # from the top down to below the middle
		var a: float = k * 2.39996 + r.rng.randf() * 0.4
		var o := Vector3(cos(a) * sqrt(1.0 - u * u), u * 0.85, sin(a) * sqrt(1.0 - u * u)) * big * 0.72
		w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.82, 1.0)), c + o), big * r.rng.randf_range(0.34, 0.50), g.lightened(0.10 * u + r.rng.randf_range(-0.02, 0.06)) if u > 0.0 else g.darkened(-0.18 * u), 8, 5)
