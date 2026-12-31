extends RefCounted

## Mini Racers: what a course is laid with. The ribbon of the road (baking paper, a table runner, wooden track, book covers,
## plastic track, towels, planks, a trodden path), the ramps of its jumps, what holds it up where it leaves the floor,
## the household things that line it, the start arch, the boost pads and the wet patches. `w` = mini_racers_world.gd.

const Parts = preload("res://scripts/games/mini_racers/mini_racers_parts.gd")
const Looks = preload("res://scripts/games/mini_racers/mini_racers_looks.gd")
const Tracks = preload("res://scripts/games/mini_racers/mini_racers_tracks.gd")

const FLOOR_Y := -0.14
const CHUNK := 36              # samples per piece of ribbon
const OFF := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
## What lines a course: [props], scale, do they lie along their own x (else z), a gap between two.
const LINING := {
	"crumbs": [["cork", "sugar"], 1.5, "x", 2.4], "table": [["sugar"], 1.7, "x", 1.6], "midnight": [["cork"], 1.6, "x", 2.2],
	"rug": [["domino"], 1.5, "x", 1.0], "sofa": [["pencil_a", "pencil_b", "pencil_c"], 1.35, "z", 0.6], "movie": [["crayon_a", "crayon_b", "crayon_c", "crayon_d"], 1.6, "z", 0.6],
	"toybox": [["brick_a", "brick_b", "brick_c", "brick_d"], 1.6, "x", 0.25], "blocks": [["brick_a", "brick_b", "brick_c", "brick_d"], 1.6, "x", 0.25],
	"underbed": [["crayon_a", "crayon_c", "crayon_b", "crayon_d"], 1.5, "z", 0.8], "bubbles": [["swab"], 1.5, "x", 0.5], "tub": [["swab"], 1.5, "x", 0.5],
	"towels": [["peg"], 1.5, "z", 0.8], "cobweb": [["spool"], 1.7, "x", 2.6], "trunks": [["pencil_a", "pencil_c"], 1.35, "z", 0.8], "rafters": [["bolt", "twig"], 1.4, "z", 0.8],
	"greenhouse": [["twig"], 1.4, "x", 0.6], "backyard": [["twig", "pebbles"], 1.3, "x", 1.0], "anthill": [["pebbles", "pebbles", "twig"], 1.4, "x", 1.0],
	"getaway": [["twig", "pebbles", "twig"], 1.35, "x", 0.9], "backdoor": [["cork", "sugar", "cork"], 1.5, "x", 2.0], "hallway": [["domino"], 1.5, "x", 1.0]}
const WET := {"jam": Color("b3122f"), "honey": Color("e89a1a"), "soda": Color("7a3a1c"), "soap": Color("c8ecff"), "web": Color("d8dce4"), "mud": Color("4a3020")}

var w
var t: Dictionary

func material(world) -> ShaderMaterial:
	w = world
	t = w.track
	var r: Dictionary = Looks.ROADS[str(t.road)]
	return Looks.material(Looks.ROAD, {"kind": r.kind, "c1": r.c1, "c2": r.c2, "line": r.line, "edge": r.edge, "half_w": float(t.half),
		"tint": w.wash, "neon": w.neon(), "glow": 1.0 if w.skull() else (0.10 if w.is_night() else 0.0), "dark": w.white_tex})

func build(world) -> void:
	w = world
	t = w.track
	_ribbon()
	_supports()
	_lining()
	_start()
	_pads()
	_wet()

# ---------- the ribbon ----------

func _row(i: int, y: float) -> Dictionary:
	var n := int(t.n)
	var j := posmod(i, n)
	var p: Vector3 = t.pos[j]
	var r: Vector2 = t.right[j]
	return {"p": Vector3(p.x, y, p.z), "r": Vector3(r.x, 0, r.y), "l": float(t.lims[j]) if y > 0.06 else float(t.half) + 0.22}

func _ribbon() -> void:
	var n := int(t.n)
	var step := float(t.step)
	var bank: bool = str(t.road) == "dirt"
	for c0 in range(0, n, CHUNK):
		var st: SurfaceTool = w.new_st()
		for i in range(c0, mini(c0 + CHUNK, n)):
			if t.hole[i] == 1 or i == int(t.seam):      # (a one-way course ends at its seam)
				continue
			var j := (i + 1) % n
			var ya: float = (t.pos[i] as Vector3).y + float(t.rise[i])
			var yb: float = (t.pos[j] as Vector3).y + float(t.rise[j])
			var ends := false
			if absf((t.pos[i] as Vector3).y - (t.pos[j] as Vector3).y) > 1.5 or float(t.rise[j]) < float(t.rise[i]) - 1.0:
				yb = ya             # a lip: flat out, then nothing
				ends = true
			var a := _row(i, ya)
			var b := _row(i + 1, yb)
			var ga: float = float(t.rise[i]) / Tracks.LIP_H
			var gb: float = float(t.rise[j]) / Tracks.LIP_H if not ends else ga
			if float(t.rise[j]) <= 0.0 and not ends:
				gb = 0.0
			var fa: float = 1.0 if t.fall[i] == 1 else 0.0
			var fb: float = 1.0 if t.fall[j] == 1 else 0.0
			var slope := (yb - ya) / step
			var d: Vector2 = t.dir[i]
			var up := Vector3(-d.x * slope, 1.0, -d.y * slope).normalized()
			var half := float(t.half)
			var va := i * step
			var vb := va + step
			# the road itself
			_quad(st, a, b, -half, half, -half, half, up, va, vb, Color(1, ga, 0, fa), Color(1, gb, 0, fb))
			# what lies beside it at the same height, and the sides
			for s: float in [-1.0, 1.0]:
				var la: float = a.l
				var lb: float = b.l
				if la > half + 0.01 or lb > half + 0.01:
					var ca := Color(0.96, ga, 0.0 if ga > 0.0 else 1.0, 0)
					var cb := Color(0.96, gb, 0.0 if gb > 0.0 else 1.0, 0)
					if s > 0.0:
						_quad(st, a, b, half, la, half, lb, up, va, vb, ca, cb)
					else:
						_quad(st, a, b, -la, -half, -lb, -half, up, va, vb, ca, cb)
				var low_a := maxf(FLOOR_Y, ya - 0.9) if ya > 3.4 and not bank else FLOOR_Y
				var low_b := maxf(FLOOR_Y, yb - 0.9) if yb > 3.4 and not bank else FLOOR_Y
				var out := (ya - FLOOR_Y) * 0.55 if bank else 0.0
				var pa: Vector3 = a.p + a.r * s * la
				var pb: Vector3 = b.p + b.r * s * lb
				var qa: Vector3 = Vector3(pa.x, low_a, pa.z) + a.r * s * out
				var qb: Vector3 = Vector3(pb.x, low_b, pb.z) + b.r * s * out
				var nn: Vector3 = (a.r * s + Vector3(0, 0.3, 0)).normalized()
				for q in [[pa, va, 0.8, 0.0], [pb, vb, 0.8, 0.0], [qb, vb, 0.55, ya], [pa, va, 0.8, 0.0], [qb, vb, 0.55, ya], [qa, va, 0.55, ya]]:
					st.set_color(Color(q[2], 0, 1, 0))
					st.set_normal(nn)
					st.set_uv(Vector2(s * (la + float(q[3])), q[1]))
					st.add_vertex(q[0])
				if low_a > FLOOR_Y and s > 0.0:      # the underside of a deck
					var under := [Vector3(a.p.x, low_a, a.p.z) - a.r * la, qa, qb, Vector3(b.p.x, low_b, b.p.z) - b.r * lb]
					for k in [0, 1, 2, 0, 2, 3]:
						st.set_color(Color(0.42, 0, 1, 0))
						st.set_normal(Vector3.DOWN)
						st.set_uv(Vector2(under[k].x, under[k].z) * 0.3)
						st.add_vertex(under[k])
			# closing faces at a lip and behind a hole
			if ends or t.hole[j] == 1 or j == int(t.seam):
				_face(st, b, yb, d, 1.0, ga)
			if (bool(t.open) and i == int(t.seam) + 1) or t.hole[posmod(i - 1, n)] == 1 or ((t.pos[posmod(i - 1, n)] as Vector3).y < ya - 1.5 - float(t.rise[i]) and t.hole[posmod(i - 1, n)] == 0):
				_face(st, a, ya, d, -1.0, 0.0)
		var mi: MeshInstance3D = w.mesh_of(st, w.road_mat)
		mi.name = "Road%d" % c0

func _quad(st: SurfaceTool, a: Dictionary, b: Dictionary, a0: float, a1: float, b0: float, b1: float, up: Vector3, va: float, vb: float, ca: Color, cb: Color) -> void:
	var c := [[a.p + a.r * a0, Vector2(a0, va), ca], [a.p + a.r * a1, Vector2(a1, va), ca], [b.p + b.r * b1, Vector2(b1, vb), cb], [b.p + b.r * b0, Vector2(b0, vb), cb]]
	for k in [0, 2, 1, 0, 3, 2]:
		st.set_color(c[k][2])
		st.set_normal(up)
		st.set_uv(c[k][1])
		st.add_vertex(c[k][0])

func _face(st: SurfaceTool, row: Dictionary, y: float, d: Vector2, way: float, _g: float) -> void:
	var low := FLOOR_Y if y < 3.4 or t.hole.has(1) == false else y - 1.2
	var l: Vector3 = row.p - row.r * row.l
	var r: Vector3 = row.p + row.r * row.l
	var c := [l, r, Vector3(r.x, low, r.z), Vector3(l.x, low, l.z)]
	for k in [0, 1, 2, 0, 2, 3]:
		st.set_color(Color(0.62, 0, 1, 0))
		st.set_normal(Vector3(d.x, 0.2, d.y).normalized() * way)
		st.set_uv(Vector2(c[k].x, c[k].y))
		st.add_vertex(c[k])

# ---------- what holds it up ----------

func _supports() -> void:
	if str(t.road) == "dirt":
		return
	var n := int(t.n)
	var st: SurfaceTool = w.new_st()
	var kind: int = {0: 0, 1: 1, 2: 2, 3: 3, 4: 1, 5: 4}[int(t.place)]
	if str(t.id) in ["cobweb", "rafters"]:
		kind = 4
	var rng := RandomNumberGenerator.new()
	rng.seed = 55
	for i in range(0, n, 6):
		var h: float = (t.pos[i] as Vector3).y
		if h < 2.0 or t.hole[i] == 1:
			continue
		for s: float in [-1.0, 1.0]:
			var p := Tracks.at(t, i, s * (float(t.half) - 1.7))
			if _road_below(i, Vector2(p.x, p.z), h):
				continue
			_column(st, kind, Vector3(p.x, FLOOR_Y, p.z), h - 0.5 - FLOOR_Y, w.rooms.yaw_at(i), rng)
			w.rooms.legs.append(Vector2(p.x, p.z))
	var mi: MeshInstance3D = w.mesh_of(st, w.lit_mat)
	mi.name = "Supports"

## Does a lower stretch of the road pass where a leg would stand?
func _road_below(i: int, p: Vector2, h: float) -> bool:
	var n := int(t.n)
	for j in range(0, n, 2):
		var off := absi(j - i)
		if mini(off, n - off) < 9:
			continue
		var q: Vector3 = t.pos[j]
		if q.y < h - 1.0 and Vector2(q.x, q.z).distance_to(p) < float(t.lims[j]) + 1.9:
			return true
	return false

func _column(st: SurfaceTool, kind: int, foot: Vector3, high: float, yaw: float, rng: RandomNumberGenerator) -> void:
	var y := 0.0
	match kind:
		0:       # tins, one on the other
			while y < high - 0.3:
				var hh := minf(5.4, high - y)
				var c: Color = [Color("c8402c"), Color("3f8f5a"), Color("e0a52a"), Color("3a78b8")][rng.randi() % 4]
				w.cyl(st, Transform3D(Basis.IDENTITY, foot + Vector3(0, y, 0)), 1.55, 1.55, hh, Color("c9ced6"), 16)
				w.cyl(st, Transform3D(Basis.IDENTITY, foot + Vector3(0, y + 0.35, 0)), 1.6, 1.6, maxf(0.2, hh - 0.7), c, 16)
				y += hh
		1:       # books
			while y < high - 0.2:
				var hh := minf(rng.randf_range(1.1, 2.1), high - y)
				var c: Color = [Color("9c2f28"), Color("2f5f94"), Color("3a7a4a"), Color("6a3f86"), Color("c98a2e"), Color("30343f")][rng.randi() % 6]
				var b := Basis(Vector3.UP, yaw + rng.randf_range(-0.22, 0.22))
				w.rbox(st, Transform3D(b, foot + Vector3(0, y + hh / 2.0, 0)), Vector3(3.9, hh - 0.06, 5.2), c, 0.12)
				w.box(st, Transform3D(b, foot + b * Vector3(0.12, 0, 0) + Vector3(0, y + hh / 2.0, 0)), Vector3(3.9, hh - 0.4, 5.0), Color("efe6d0"))
				y += hh
		2:       # toy bricks
			while y < high - 0.2:
				var hh := minf(2.4, high - y)
				var c: Color = [Color("d8281f"), Color("f5c21a"), Color("1f66c4"), Color("1f9a4a"), Color("f4f4f0")][rng.randi() % 5]
				w.rbox(st, Transform3D(Basis(Vector3.UP, yaw), foot + Vector3(0, y + hh / 2.0, 0)), Vector3(3.6, hh - 0.05, 3.6), c, 0.1)
				y += hh
		3:       # sponges and soap
			while y < high - 0.2:
				var hh := minf(2.6, high - y)
				var c: Color = [Color("ffd45a"), Color("7fd0e0"), Color("ff9fb0"), Color("a8dc8a")][rng.randi() % 4]
				w.rbox(st, Transform3D(Basis(Vector3.UP, yaw + rng.randf_range(-0.12, 0.12)), foot + Vector3(0, y + hh / 2.0, 0)), Vector3(3.8, hh - 0.1, 4.6), c, 0.5)
				y += hh
		_:       # a post with a foot
			w.rbox(st, Transform3D(Basis(Vector3.UP, yaw), foot + Vector3(0, high / 2.0, 0)), Vector3(1.5, high, 1.5), Color("9a6b3e"), 0.12)
			w.rbox(st, Transform3D(Basis(Vector3.UP, yaw), foot + Vector3(0, 0.5, 0)), Vector3(2.8, 1.0, 2.8), Color("8a5d34"), 0.15)
			w.rbox(st, Transform3D(Basis(Vector3.UP, yaw), foot + Vector3(0, high - 0.8, 0)), Vector3(3.0, 1.0, 1.7), Color("8a5d34"), 0.12)

# ---------- what lines it ----------

func _lining() -> void:
	var q: Array = LINING[str(t.id)]
	var n := int(t.n)
	var scale := float(q[1])
	var turn := 0.0 if str(q[2]) == "z" else PI / 2.0
	var size: Array = []
	for name in q[0]:
		var a: AABB = Parts.mesh(name).get_aabb()
		size.append((a.size.z if str(q[2]) == "z" else a.size.x) * scale)
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	for s: float in [-1.0, 1.0]:
		var groups := {}
		var k := 0
		var run := 0.0
		var need: float = size[0] * 0.5
		var last := Tracks.at(t, 0.0, s * (float(t.lims[0]) + 0.5))
		for f in range(1, n * 2):
			var fi := f * 0.5
			var i := int(fi)
			var p := Tracks.at(t, fi, s * (float(t.lims[i]) + 0.5))
			run += Vector2(p.x - last.x, p.z - last.z).length()
			last = p
			if run < need:
				continue
			var name := k % (q[0] as Array).size()
			run = 0.0
			k += 1
			var next := k % (q[0] as Array).size()
			need = (float(size[name]) + float(size[next])) * 0.5 + float(q[3])
			if t.pos[i].y > 0.05 or t.rise[i] > 0.0 or _crowded(i, Vector2(p.x, p.z)):
				continue
			var key := Vector2i(i / 60, name)
			if not groups.has(key):
				groups[key] = []
			var wob := rng.randf_range(-0.05, 0.05)
			groups[key].append(Transform3D(Basis(Vector3.UP, w.rooms.yaw_at(i) + turn + wob).scaled(Vector3.ONE * scale), Vector3(p.x, FLOOR_Y, p.z)))
		for key in groups:
			var node: MultiMeshInstance3D = w.many(Parts.mesh(q[0][key.y]), groups[key], w.thing_mat)
			if w.quality == 2:
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

## Another stretch of the road, or the way of something that rolls, is here.
func _crowded(i: int, p: Vector2) -> bool:
	for l in w.rooms.lanes:
		if str(l[4]) in ["train", "roller", "vacuum"]:
			var d: Vector2 = p - (l[0] as Vector2)
			if absf(d.dot(l[1])) < float(l[2]) and absf((l[1] as Vector2).cross(d)) < float(l[3]):
				return true
	var n := int(t.n)
	for j in range(0, n, 3):
		var off := absi(j - i)
		if mini(off, n - off) > 9:
			var c: Vector3 = t.pos[j]
			if absf(c.x - p.x) < 14.0 and Vector2(c.x, c.z).distance_to(p) < float(t.lims[j]) + 0.3 and c.y < 3.0:
				return true
	return false

# ---------- the start ----------

func _start() -> void:
	var d: Vector2 = t.dir[0]
	var xf := Transform3D(Basis.looking_at(Vector3(d.x, 0, d.y), Vector3.UP), t.pos[0])
	var hw := float(t.lims[0]) + 1.7
	var st: SurfaceTool = w.new_st()
	var high := 10.5 if not w.engine.hunted() else 19.0      # the cat runs under it
	var roof := INF                    # a bridge over the start: the gate stays below it (Block City, 2026-12-31)
	for j in range(12, int(t.n) - 12):
		var over: Vector3 = (t.pos[j] as Vector3) - (t.pos[0] as Vector3)
		if over.y > 6.0 and Vector2(over.x, over.z).length() < hw + float(t.lims[j]) + 4.0:
			roof = minf(roof, over.y - 0.9)
	high = minf(high, roof - 1.5)
	var tip := clampf(roof - high, 1.5, 4.4)      # how far the pencils stand up over the ruler
	for s: float in [-1.0, 1.0]:       # two pencils, point up
		var c := Color("f0b41e") if s < 0.0 else Color("d8382c")
		w.cyl(st, w.at(s * hw, 0, 0), 0.75, 0.75, 1.5, Color("ef8f9a"), 12)
		w.cyl(st, w.at(s * hw, 1.5, 0), 0.80, 0.80, 0.8, Color("c9ced6"), 12)
		w.cyl(st, w.at(s * hw, 2.3, 0), 0.76, 0.76, high + tip - 4.6, c, 6)
		w.cyl(st, w.at(s * hw, high + tip - 2.3, 0), 0.76, 0.22, 1.7, Color("ecc894"), 6)
		w.cyl(st, w.at(s * hw, high + tip - 0.6, 0), 0.22, 0.02, 0.6, Color("2a2a30"), 6)
	# the ruler across
	w.rbox(st, w.at(0, high, 0), Vector3(hw * 2.0 + 3.0, 2.7, 0.34), Color("f4d27a"), 0.08)
	var many := int(hw * 2.0 + 2.0)
	for k in many + 1:
		var tall := 0.9 if k % 5 == 0 else 0.5
		for z in [0.18, -0.18]:
			w.box(st, w.at(-many / 2.0 + k, high - 1.35 + tall / 2.0, z), Vector3(0.07, tall, 0.02), Color("5a3a1a"))
	for s: float in [-1.0, 1.0]:       # rubber bands hold it
		w.ring(st, Transform3D(Basis(Vector3(1, 0, 0.6).normalized(), PI / 2.0), Vector3(s * hw, high, 0)), 1.3, 0.12, Color("d85a3a"), 14, 5)
	w.rbox(st, w.at(0, high - 2.3, 0), Vector3(5.4, 1.9, 0.6), Color("22242e"), 0.3)
	w.mesh_of(st, w.lit_mat).transform = xf
	w.word("START", xf * Transform3D(Basis.IDENTITY, Vector3(0, high + 0.25, 0.2)), 1.7, Color("c03a22"))
	if not bool(t.open):
		w.word("FINISH", xf * Transform3D(Basis(Vector3.UP, PI), Vector3(0, high + 0.25, -0.2)), 1.7, Color("c03a22"))
	for k in 3:
		var lamp: SurfaceTool = w.new_st()
		w.ball(lamp, w.at(-1.6 + k * 1.6, high - 2.3, 0.3), 0.6, Color.WHITE, 14, 8)
		var m: StandardMaterial3D = w.glow_mat.duplicate()
		var mi: MeshInstance3D = w.mesh_of(lamp, m)
		mi.transform = xf
		mi.cast_shadow = OFF
		w.start_lamps.append(m)
	_line(xf)
	if bool(t.open):          # the finish: at the mouse hole (mini_racers_rooms.gd builds the wall)
		var f: int = t.finish
		_line(Transform3D(Basis.looking_at(Vector3(t.dir[f].x, 0, t.dir[f].y), Vector3.UP), t.pos[f]))

## The chequered line.
func _line(xf: Transform3D) -> void:
	var ln: SurfaceTool = w.new_st()
	var half := float(t.half)
	for x in 12:
		for z in 2:
			var c := Color("23232b") if (x + z) % 2 == 0 else Color("f6f6f2")
			w.quad(ln, Vector3(-half + x * half / 6.0, 0.03, z * 1.05), Vector3(-half + (x + 1) * half / 6.0, 0.03, z * 1.05), Vector3(-half + (x + 1) * half / 6.0, 0.03, z * 1.05 + 1.05), Vector3(-half + x * half / 6.0, 0.03, z * 1.05 + 1.05), c, Vector3.UP)
	var line: MeshInstance3D = w.mesh_of(ln, w.lit_mat)
	line.transform = xf
	line.cast_shadow = OFF

# ---------- pads and puddles ----------

func _frame(i: int, side: float, lift: float) -> Transform3D:
	var a := Tracks.at(t, i, side)
	var b := Tracks.at(t, i + 1, side)
	var c := Tracks.at(t, i - 1, side)
	var fwd := (b - c).normalized() if absf(b.y - c.y) < 2.0 else Vector3(t.dir[i].x, 0, t.dir[i].y)
	return Transform3D(Basis.looking_at(fwd, Vector3.UP), a + Vector3(0, lift, 0))

func _pads() -> void:
	for b in t.boosts:
		var st: SurfaceTool = w.new_st()
		for k in 3:
			var z := 1.5 - k * 1.5
			for s: float in [-1.0, 1.0]:
				w.quad(st, Vector3(0, 0, z - 0.75), Vector3(s * 1.45, 0, z + 0.45), Vector3(s * 1.45, 0, z + 1.1), Vector3(0, 0, z - 0.1), Color.WHITE, Vector3.UP)
		var mi: MeshInstance3D = w.mesh_of(st, w.pad_mat)
		mi.transform = _frame(int(b.i), float(b.d), 0.06)
		mi.cast_shadow = OFF
		var bed: SurfaceTool = w.new_st()
		w.rbox(bed, w.at(0, 0, 0.2), Vector3(3.5, 0.06, 5.4), Color("23232b"), 0.03)
		var under: MeshInstance3D = w.mesh_of(bed, w.lit_mat)
		under.transform = _frame(int(b.i), float(b.d), 0.01)
		under.cast_shadow = OFF

func _wet() -> void:
	var rng := RandomNumberGenerator.new()
	for z in t.mud:
		rng.seed = 11 + int(z.i)
		var kind := str(z.kind)
		var c: Color = WET[kind]
		c.a = Parts.GLOSS if kind not in ["web", "mud"] else Parts.SATIN
		var r := float(z.r)
		var st: SurfaceTool = w.new_st()
		if kind == "web":              # a cobweb across the boards
			for k in 9:
				var a := TAU * k / 9.0
				w.rod(st, Vector3(0, 0.03, 0), Vector3(cos(a) * r * 1.25, 0.03, sin(a) * r * 1.25), 0.05, c, 4)
				for q in 4:
					var u := r * (0.3 + 0.28 * q)
					var b := TAU * (k + 1) / 9.0
					w.rod(st, Vector3(cos(a) * u, 0.04, sin(a) * u), Vector3(cos(b) * u, 0.04, sin(b) * u), 0.05, c, 4)
		else:
			_splat(st, Vector2.ZERO, r, c, rng, 0.0)
			for k in 6:
				var a := rng.randf() * TAU
				_splat(st, Vector2(cos(a), sin(a)) * r * rng.randf_range(1.05, 1.35), r * rng.randf_range(0.08, 0.2), c, rng, 0.004 * (k + 1))
			if kind == "soap":
				for k in 16:
					var a := rng.randf() * TAU
					var u := r * sqrt(rng.randf())
					w.ball(st, w.at(cos(a) * u, 0.05, sin(a) * u), rng.randf_range(0.08, 0.34), Color(1, 1, 1, Parts.GLOSS), 9, 6)
		var mi: MeshInstance3D = w.mesh_of(st, w.car_mat)
		mi.transform = _frame(int(z.i), float(z.d), 0.02)
		mi.cast_shadow = OFF

## Something spilt: a flat pool with a lobed edge, a little proud of the road.
func _splat(st: SurfaceTool, at_: Vector2, r: float, c: Color, rng: RandomNumberGenerator, lift: float) -> void:
	var p1 := rng.randf() * TAU
	var p2 := rng.randf() * TAU
	var row := func(k: int, u: float, y: float) -> Vector3:
		var a := TAU * k / 32.0
		var q := r * u * (1.0 + 0.10 * sin(a * 3.0 + p1) + 0.07 * sin(a * 5.0 + p2) + 0.03 * sin(a * 9.0 + p1))
		return Vector3(at_.x + cos(a) * q, y + lift, at_.y + sin(a) * q)
	var rim := c.darkened(0.25)
	rim.a = c.a
	for k in 32:
		var a := TAU * (k + 0.5) / 32.0
		w.quad(st, Vector3(at_.x, 0.06 + lift, at_.y), row.call(k, 0.93, 0.06), row.call(k + 1, 0.93, 0.06), row.call(k + 1, 0.93, 0.06), c, Vector3.UP)
		w.quad(st, row.call(k, 0.93, 0.06), row.call(k, 1.0, 0.0), row.call(k + 1, 1.0, 0.0), row.call(k + 1, 0.93, 0.06), rim, Vector3(cos(a), 0.8, sin(a)).normalized())
