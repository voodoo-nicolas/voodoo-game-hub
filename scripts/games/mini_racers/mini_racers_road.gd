extends RefCounted

## Mini Racers: what a course is laid with. Our own toy race track (owner 2027-01-01: "like a toy car track was laid down in a
## space"): a moulded plastic bed with a lip down each side, clipped together every 24 units, on clip-on legs that stand on
## whatever is below (house.bin "stands"), with ramps, loops and stretches without lips. Where it leaves the plastic it
## runs on the floor between strips of masking tape, or outdoors on dirt, rock, paving and grass. Also the start gate, the
## finish, the boost pads and everything spilt. `w` = mini_racers_world.gd.

const Parts = preload("res://scripts/games/mini_racers/mini_racers_parts.gd")
const Looks = preload("res://scripts/games/mini_racers/mini_racers_looks.gd")
const Tracks = preload("res://scripts/games/mini_racers/mini_racers_tracks.gd")

const CHUNK := 36              # samples per piece of ribbon
const OFF := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
const LIP := 1.05              # how high the side lips stand
const EARTH := ["dirt", "rock", "stone", "grass"]
## The track's cross-section, left to right: [out from the middle, how much of it is lip (0..1), below the bed].
const PROFILE := [[-9.0, 0.0, 0.85], [-9.0, 1.0, 0.0], [-8.7, 1.0, 0.0], [-8.4, 0.55, 0.0], [-7.9, 0.12, 0.0], [-7.3, 0.0, 0.0],
	[7.3, 0.0, 0.0], [7.9, 0.12, 0.0], [8.4, 0.55, 0.0], [8.7, 1.0, 0.0], [9.0, 1.0, 0.0], [9.0, 0.0, 0.85], [-9.0, 0.0, 0.85]]
## What marks the edge of a stretch on the bare floor: [props], scale, do they lie along their own x (else z), gap.
const LINING := {"attic": [["spool"], 1.0, "x", 9.0], "bedroom": [["peg"], 1.0, "z", 5.0], "play": [["domino"], 1.0, "x", 4.0], "bath": [["swab"], 1.0, "x", 5.0],
	"living": [["domino"], 1.0, "x", 4.0], "office": [["pencil_a", "pencil_b", "pencil_c"], 0.9, "z", 3.5], "kitchen": [["cork"], 1.0, "x", 7.0],
	"garden": [["pebbles", "stone_b", "pebbles"], 0.5, "x", 9.0], "yard": [["pebbles", "stone_b", "pebbles"], 0.5, "x", 11.0]}
const WET := {"jam": Color("b3122f"), "honey": Color("e89a1a"), "soda": Color("7a3a1c"), "soap": Color("c8ecff"), "web": Color("d8dce4"), "mud": Color("4a3020"),
	"juice": Color("ff8c1a"), "milk": Color("f4f2ea"), "coffee": Color("4a2a18"), "puddle": Color("8fb4c4")}

var w
var t: Dictionary
var mats := {}                 # kind of ground -> material

func material(world) -> ShaderMaterial:
	w = world
	t = w.track
	var r: Dictionary = Looks.ROADS[str(Tracks.PLACES[int(t.place)].id)]
	return _mat({"kind": 4, "c1": r.c1, "c2": r.c2, "line": r.line, "edge": r.edge})

func _mat(what: Dictionary) -> ShaderMaterial:
	what.merge({"half_w": float(t.half), "tint": w.wash, "neon": w.neon(), "glow": 1.0 if w.skull() else (0.10 if w.is_night() else 0.0), "dark": w.white_tex})
	return Looks.material(Looks.ROAD, what)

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

## One piece of surface being put together: corners, and the strips between them.
class Strip:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()

	func put(p: Vector3, nn: Vector3, col: Color, m: Vector2) -> void:
		v.append(p)
		n.append(nn)
		c.append(col)
		uv.append(m)

	func face(a: int, b: int, d: int, e: int) -> void:
		ix.append_array([a, b, d, a, d, e])

	func mesh() -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_INDEX] = ix
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return m

## How the road stands at sample i: {"p" (its middle, on the surface), "r" (to the right), "u" (up), "f" (along)}.
func frame(i: int, y: float = INF) -> Dictionary:
	var n := int(t.n)
	i = posmod(i, n)
	var p: Vector3 = t.pos[i]
	if y == INF:
		y = p.y + float(t.rise[i])
	var r := Vector3(t.right[i].x, 0, t.right[i].y)
	var u: Vector3 = t.up[i]
	if t.rail[i] == 0:
		var a := maxi(i - 1, 0) if bool(t.open) and i == int(t.seam) + 1 else posmod(i - 1, n)
		var b := posmod(i + 1, n) if i != int(t.seam) else i
		var q: Vector3 = t.pos[b] - t.pos[a] if a != int(t.seam) else t.pos[b] - p
		var rise := 0.0
		if t.hole[a] == 0 and t.hole[b] == 0 and absf(float(t.rise[a]) - float(t.rise[b])) < 1.2:
			rise = float(t.rise[b]) - float(t.rise[a])
		var d: Vector2 = t.dir[i]
		var flat := maxf(Vector2(q.x, q.z).length(), 0.5)
		var f := Vector3(d.x, clampf((q.y + rise) / flat, -1.0, 1.0), d.y).normalized()
		u = r.cross(f)
		return {"p": Vector3(p.x, y, p.z), "r": r, "u": u, "f": f}
	return {"p": Vector3(p.x, y, p.z), "r": r, "u": u, "f": u.cross(r)}

## What sample i is paved with: "track", "tape" (the bare floor), or a kind of EARTH; and the roof's tiles.
func paving(i: int) -> String:
	var kind: String = Tracks.surf_at(t, i)
	if float(t.rise[posmod(i, int(t.n))]) > 0.0 and kind != "track":
		return "ramp"
	if kind == "tiles" and str(t.room) == "roof":
		return "rooftiles"
	return kind if kind == "track" or kind in EARTH else "tape"

func _ribbon() -> void:
	var n := int(t.n)
	var step := float(t.step)
	# the lips sink into the bed before a stretch without them, and where the plastic ends
	var lip := PackedFloat32Array()
	for i in n:
		lip.append(0.0 if t.fall[i] == 1 or int(t.surf[i]) > 0 else LIP)
	var soft := lip.duplicate()
	for i in n:
		for k in [-2, -1, 1, 2]:
			soft[i] = minf(soft[i], lip[posmod(i + k, n)] + absf(k) * 0.35)
	for c0 in range(0, n, CHUNK):
		var bags := {}
		for i in range(c0, mini(c0 + CHUNK, n)):
			if t.hole[i] == 1 or i == int(t.seam):      # (a one-way course ends at its seam)
				continue
			var j := (i + 1) % n
			var kind := paving(i)
			var ends: bool = t.hole[j] == 1 or float(t.rise[j]) < float(t.rise[i]) - 1.0 or (absf(t.pos[i].y - t.pos[j].y) > 1.9 and t.rail[i] == 0)
			var a := frame(i)
			var b := frame(j, a.p.y if ends else INF)
			if ends:
				b.u = a.u
			var key := "track" if kind == "ramp" else kind
			if not bags.has(key):
				bags[key] = Strip.new()
			var st: Strip = bags[key]
			var va := i * step
			if key == "track":
				var high: float = maxf(0.01, _lip_top(i))
				var ga := clampf(float(t.rise[i]) / high, 0.0, 1.0)
				var gb := ga if ends else clampf(float(t.rise[j]) / high, 0.0, 1.0)
				_piece(st, a, b, soft[i] if kind == "track" else 0.0, soft[j] if kind == "track" else 0.0, va, va + step, ga, gb, float(t.fall[i]), float(t.fall[j]))
				if ends or j == int(t.seam) or paving(j) != "track" and kind == "track":
					_cap(st, b, soft[j], 1.0, kind == "ramp" or float(t.rise[i]) > 0.0)
				if (bool(t.open) and i == int(t.seam) + 1) or t.hole[posmod(i - 1, n)] == 1 or paving(i - 1) != "track" and kind == "track":
					_cap(st, a, soft[i], -1.0, false)
			elif key == "tape":
				_tape(st, a, b, va, step)
			else:
				_earth(st, a, b, va, step)
		for key in bags:
			var mat: ShaderMaterial = w.road_mat
			if key != "track":
				if not mats.has(key):
					mats[key] = _mat((Looks.EARTH[key] as Dictionary).duplicate())
				mat = mats[key]
			var mi := MeshInstance3D.new()
			mi.mesh = (bags[key] as Strip).mesh()
			mi.material_override = mat
			mi.name = "Road_%s_%d" % [key, c0]
			if key != "track":
				mi.cast_shadow = OFF
			w.root.add_child(mi)

## The height of the ramp sample i belongs to (0 = none).
func _lip_top(i: int) -> float:
	if float(t.rise[i]) <= 0.0:
		return 0.0
	for q in t.jumps:
		if posmod(int(q.i) - i, int(t.n)) < 24:
			return maxf(float(q.h), 0.5)
	return 3.2

func _at(f: Dictionary, x: float, up: float) -> Vector3:
	return f.p + f.r * x + f.u * up

## A piece of track between two samples. COLOR: r shade, g ramp, b 1 on lips and sides, a 1 where you can fall off.
func _piece(st: Strip, a: Dictionary, b: Dictionary, la: float, lb: float, va: float, vb: float, ga: float, gb: float, fa: float, fb: float) -> void:
	for k in PROFILE.size() - 1:
		var q0: Array = PROFILE[k]
		var q1: Array = PROFILE[k + 1]
		var bed := k == 5
		var under := k == PROFILE.size() - 2
		var shade := 1.0 if bed else (0.5 if under else (0.72 if k in [0, 10] else 1.0))
		var at0 := st.v.size()
		for e in [[a, la, va, ga, fa], [b, lb, vb, gb, fb]]:
			var f: Dictionary = e[0]
			var y0 := float(q0[1]) * float(e[1]) - float(q0[2])
			var y1 := float(q1[1]) * float(e[1]) - float(q1[2])
			var nn: Vector3 = (f.u * (float(q1[0]) - float(q0[0])) - f.r * (y1 - y0))
			nn = f.u if nn.length() < 0.001 else nn.normalized()
			if not bed and not under and k not in [0, 10]:      # the curve up to the lip looks round
				nn = (nn + f.u * 0.35).normalized()
			var col := Color(shade, float(e[3]), 0.0 if bed else 1.0, float(e[4]))
			st.put(_at(f, float(q0[0]), y0), nn, col, Vector2(float(q0[0]), e[2]))
			st.put(_at(f, float(q1[0]), y1), nn, col, Vector2(float(q1[0]), e[2]))
		st.face(at0, at0 + 2, at0 + 3, at0 + 1)

## The cut end of a piece; under the lip of a ramp a wedge down to what is below.
func _cap(st: Strip, f: Dictionary, lip: float, way: float, ramp: bool) -> void:
	var nn: Vector3 = f.f * way
	var deep := 0.85 if not ramp else 3.4
	var at0 := st.v.size()
	var col := Color(0.66, 0, 1, 0)
	for q in [[-9.0, lip], [-8.4, lip * 0.55], [-7.3, 0.0], [7.3, 0.0], [8.4, lip * 0.55], [9.0, lip], [9.0, -deep], [-9.0, -deep]]:
		st.put(_at(f, q[0], q[1]), nn, col, Vector2(q[0], q[1] * 2.0))
	for k in [[7, 0, 1, 2], [7, 2, 3, 6], [6, 3, 4, 5]]:
		if way < 0.0:
			st.face(at0 + k[0], at0 + k[1], at0 + k[2], at0 + k[3])
		else:
			st.face(at0 + k[0], at0 + k[3], at0 + k[2], at0 + k[1])

## On the bare floor: a strip of masking tape down each side, dashes in the middle.
func _tape(st: Strip, a: Dictionary, b: Dictionary, va: float, step: float) -> void:
	var lines := [[-7.7, -6.9], [6.9, 7.7]]
	if int(va / step) % 5 < 2:
		lines.append([-0.35, 0.35])
	for q in lines:
		var at0 := st.v.size()
		for e in [[a, va], [b, va + step]]:
			for x in q:
				st.put(_at(e[0], x, 0.04), e[0].u, Color(1, 0, 0, 0), Vector2(x, e[1]))
		st.face(at0, at0 + 2, at0 + 3, at0 + 1)

## A way over the ground: the worn middle, a verge on both sides, and a bank down into the lawn.
func _earth(st: Strip, a: Dictionary, b: Dictionary, va: float, step: float) -> void:
	var xs := [-17.0, -13.0, -8.6, 8.6, 13.0, 17.0]
	for k in xs.size() - 1:
		var at0 := st.v.size()
		for e in [[a, va], [b, va + step]]:
			var f: Dictionary = e[0]
			for x: float in [xs[k], xs[k + 1]]:
				var p := _at(f, x, 0.06 if absf(x) < 9.0 else 0.0)
				var nn: Vector3 = f.u
				if absf(x) > 14.0:
					p.y = minf(p.y, Tracks.floor_at(t, p.x, p.z)) - 0.4
					nn = (f.u + f.r * signf(x) * 0.5).normalized()
				st.put(p, nn, Color(1, 0, 0, 0), Vector2(x, e[1]))
		st.face(at0, at0 + 2, at0 + 3, at0 + 1)

# ---------- what holds it up ----------

## The clip-on legs: a tube in sections on a round foot, and a clip round the track's edge.
func _supports() -> void:
	var st: SurfaceTool = w.new_st()
	var r: Dictionary = Looks.ROADS[str(Tracks.PLACES[int(t.place)].id)]
	var c: Color = r.edge
	c.a = Parts.SATIN
	var joint: Color = r.c1
	joint.a = Parts.SATIN
	var flip := float(t.flip)
	var any := false
	for q in t.stands:
		var foot := Vector3(float(q[0]), float(q[2]), float(q[1]) * flip)
		var high := float(q[3]) - float(q[2]) - 0.3
		var turn := Basis(Vector3.UP, float(q[4]) if flip > 0.0 else PI - float(q[4]))
		any = true
		if high < 1.0:
			w.rbox(st, Transform3D(turn, foot + Vector3(0, high * 0.5, 0)), Vector3(2.6, maxf(high, 0.3), 2.6), c, 0.15)
			continue
		w.cyl(st, Transform3D(Basis.IDENTITY, foot), 1.9, 1.7, 0.45, c, 16)
		w.cyl(st, Transform3D(Basis.IDENTITY, foot), 0.62, 0.62, high, c, 9)
		var y := 9.0
		while y < high - 2.0:
			w.cyl(st, Transform3D(Basis.IDENTITY, foot + Vector3(0, y, 0)), 0.9, 0.9, 0.9, joint, 9)
			y += 9.0
		w.rbox(st, Transform3D(turn, foot + Vector3(0, high - 0.35, 0)), Vector3(3.2, 0.9, 1.8), joint, 0.2)
		if float(q[2]) < 0.5:
			w.rooms.blot(Vector2(foot.x, foot.z), 3.0, 0.35)
	if any:
		var mi: MeshInstance3D = w.mesh_of(st, w.car_mat)
		mi.name = "Supports"

# ---------- what lines a stretch on the bare floor ----------

func _lining() -> void:
	var q: Array = LINING[str(Tracks.PLACES[int(t.place)].id)]
	var n := int(t.n)
	var scale := float(q[1])
	var turn := 0.0 if str(q[2]) == "z" else PI / 2.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	for s: float in [-1.0, 1.0]:
		var groups := {}
		var k := 0
		var run := 0.0
		for i in n:
			if int(t.surf[i]) == 0 or t.hole[i] == 1 or t.rise[i] > 0.0:
				continue
			run += float(t.step)
			if run < float(q[3]) + 2.0:
				continue
			var p := Tracks.at(t, i, s * (float(t.lims[i]) + 1.4))
			if _crowded(i, Vector2(p.x, p.z)):
				continue
			run = 0.0
			var name := k % (q[0] as Array).size()
			k += 1
			var y := Tracks.floor_at(t, p.x, p.z)
			if p.y - y > 20.0 and str(t.room) == "kitchen":
				y = p.y - 0.1           # on the table
			if not groups.has(name):
				groups[name] = []
			groups[name].append(Transform3D(Basis(Vector3.UP, w.rooms.yaw_at(i) + turn + rng.randf_range(-0.12, 0.12)).scaled(Vector3.ONE * scale * rng.randf_range(0.9, 1.1)), Vector3(p.x, y, p.z)))
		for name in groups:
			w.many(Parts.mesh(q[0][name]), groups[name], w.thing_mat)

## Another stretch of the road, or the way of something that rolls, is here.
func _crowded(i: int, p: Vector2) -> bool:
	for l in w.rooms.lanes:
		var d: Vector2 = p - (l[0] as Vector2)
		if absf(d.dot(l[1])) < float(l[2]) and absf((l[1] as Vector2).cross(d)) < float(l[3]):
			return true
	var n := int(t.n)
	for j in range(0, n, 3):
		var off := absi(j - i)
		if mini(off, n - off) > 9:
			var c: Vector3 = t.pos[j]
			if absf(c.x - p.x) < 14.0 and Vector2(c.x, c.z).distance_to(p) < float(t.lims[j]) + 1.5:
				return true
	return false

# ---------- the start and the finish ----------

func _start() -> void:
	var d: Vector2 = t.dir[0]
	var xf := Transform3D(Basis.looking_at(Vector3(d.x, 0, d.y), Vector3.UP), t.pos[0])
	var hw := maxf(float(t.lims[0]) + 1.0, 9.9)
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
	if bool(t.open):
		_finish()

## The end of a one-way course: two poles and a chequered banner; and where the track just ends, a wall of foam bricks.
func _finish() -> void:
	var f: int = t.finish
	var d: Vector2 = t.dir[f]
	var xf := Transform3D(Basis.looking_at(Vector3(d.x, 0, d.y), Vector3.UP), t.pos[f])
	_line(xf)
	var st: SurfaceTool = w.new_st()
	var hw := maxf(float(t.lims[f]) + 1.0, 9.9)
	var high := 11.5 if not w.engine.hunted() else 20.0
	for s: float in [-1.0, 1.0]:
		w.cyl(st, w.at(s * hw, -0.8, 0), 0.5, 0.5, high + 3.4, Color("f6f6f2"), 12)
		w.ball(st, w.at(s * hw, high + 3.0, 0), 0.95, Color("e0b84a"), 14, 8)
	for x in 20:
		for y in 3:
			var c := Color("23232b") if (x + y) % 2 == 0 else Color("f6f6f2")
			w.box(st, w.at(-hw + (x + 0.5) * hw / 10.0, high - 1.2 + y * 1.3, 0), Vector3(hw / 10.0, 1.3, 0.25), c)
	w.rbox(st, w.at(0, high + 0.1, 0.25), Vector3(10.6, 2.6, 0.3), Color("c03a22"), 0.1)
	w.mesh_of(st, w.lit_mat).transform = xf
	w.word("FINISH", xf * Transform3D(Basis.IDENTITY, Vector3(0, high + 0.15, 0.45)), 2.1, Color("fff8e6"))
	var e: int = t.seam
	var r: Dictionary = Tracks.room_of(t)
	var p: Vector3 = t.pos[e]
	if p.x > float(r.lo[0]) + 8.0 and p.x < float(r.hi[0]) - 8.0 and absf(p.z) < float(r.hi[1]) - 8.0 and not r.has("hatch"):
		var foam: SurfaceTool = w.new_st()
		for y in 3:
			for x in 4 + y % 2:
				var c: Color = [Color("ff5f6a"), Color("ffc63a"), Color("4ab8e8"), Color("7ed05a")][(x + y * 2) % 4]
				w.rbox(foam, w.at((x - (3 + y % 2) / 2.0) * 4.5, 1.25 + y * 2.5, 0), Vector3(4.35, 2.42, 2.6), c, 0.35)
		d = t.dir[e]
		w.mesh_of(foam, w.lit_mat).transform = Transform3D(Basis.looking_at(Vector3(d.x, 0, d.y), Vector3.UP), p + Vector3(d.x, 0, d.y) * 1.6)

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

# ---------- pads and what is spilt ----------

func _frame(i: int, side: float, lift: float) -> Transform3D:
	var f := frame(i)
	return Transform3D(Basis(f.r, f.u, -f.f), f.p + f.r * side + f.u * lift)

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
		# it follows the ground it lies on
		var arr := st.commit_to_arrays()
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var lift := 0.10 if paving(int(z.i)) in EARTH else 0.03
		for k in vs.size():
			var q := vs[k]
			vs[k] = Tracks.at(t, float(z.i) - q.z / float(t.step), float(z.d) + q.x) + Vector3(0, q.y + lift, 0)
			ns[k] = _frame(int(z.i), 0.0, 0.0).basis * ns[k]
		arr[Mesh.ARRAY_VERTEX] = vs
		arr[Mesh.ARRAY_NORMAL] = ns
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = w.car_mat
		w.root.add_child(mi)
		_spilt(z)
		mi.cast_shadow = OFF

## What it came out of lies beside the road, its mouth towards the pool (on a dish clipped to the track where that is high up).
const FROM := {"juice": ["glass_a", 1.0], "milk": ["milk", 1.0], "coffee": ["mug_a", 1.0], "soda": ["sodacup", 1.0], "jam": ["jam_a", 1.0], "honey": ["jam_b", 1.0], "soap": ["shampoo_a", 1.0]}

func _spilt(z: Dictionary) -> void:
	if not FROM.has(str(z.kind)):
		return
	var q: Array = FROM[str(z.kind)]
	var mesh := Parts.mesh(q[0])
	if mesh.get_surface_count() == 0:
		return
	var a := mesh.get_aabb()
	var i := int(z.i)
	var s := 1.0 if float(z.d) >= 0.0 else -1.0
	var fat := minf(a.size.x, a.size.z) * 0.5
	var p := Tracks.at(t, i, s * (float(t.half) + 3.4 + a.size.y * 0.5))
	var y := Tracks.floor_at(t, p.x, p.z)
	if str(t.surfs[t.surf[i]]) == "table":
		y = p.y - 0.1
	elif p.y - y > 1.4:
		y = p.y + 0.7
		dish(p, y, a.size.y * 0.55 + 0.6)
	var r: Vector2 = t.right[i]
	var to := Vector3(-r.x * s, 0, -r.y * s).rotated(Vector3.UP, 0.35)
	var b := Basis(to.cross(Vector3.UP), to, Vector3.UP)        # its height lies along the ground
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = w.thing_mat
	mi.transform = Transform3D(b, Vector3(p.x, y + fat, p.z) - to * (a.position.y + a.size.y / 2.0))
	w.root.add_child(mi)
	_splat_way(i, s, z)

## The trickle from there to the pool, over the lip.
func _splat_way(i: int, s: float, z: Dictionary) -> void:
	var st: SurfaceTool = w.new_st()
	var c: Color = WET[str(z.kind)]
	c.a = Parts.GLOSS
	var inner := absf(float(z.d)) + float(z.r) * 0.6
	var lip := LIP if int(t.surf[i]) == 0 and t.fall[i] == 0 else 0.0
	var f := frame(i)
	var last := Vector3.INF
	for q in [[inner, 0.0], [7.3, 0.0], [8.0, lip * 0.25], [8.5, lip * 0.75], [8.9, lip], [float(t.half) + 4.4, lip * 0.6]]:
		var p := _at(f, s * float(q[0]), float(q[1]) + 0.06)
		if last != Vector3.INF:
			var g: Vector3 = f.f * 0.75
			w.quad(st, last - g, last + g, p + g, p - g, c, f.u)
			w.quad(st, p - g, p + g, last + g, last - g, c, f.u)
		last = p
	w.mesh_of(st, w.car_mat).cast_shadow = OFF

## Is there no road within reach of a post that stands here, below this height?
func _clear_of(at: Vector3, y: float) -> bool:
	for i in range(0, int(t.n), 2):
		var p: Vector3 = t.pos[i]
		if p.y < y - 2.0 and Vector2(p.x - at.x, p.z - at.z).length_squared() < pow(float(t.half) + 3.6, 2.0):
			return false
	return true

## A dish on a post, clipped to the track: outdoors a saucer of clay on a stake.
func dish(p: Vector3, y: float, r: float) -> void:
	var low := Tracks.floor_at(t, p.x, p.z)
	var out: bool = Looks.outdoors(t)
	var road: Dictionary = Looks.ROADS[str(Tracks.PLACES[int(t.place)].id)]
	var c: Color = Color("c8683c") if out else road.edge
	var post: Color = Color("9a7248") if out else road.c1
	c.a = Parts.SATIN
	post.a = Parts.SATIN
	var st: SurfaceTool = w.new_st()
	w.cyl(st, w.at(0, -0.7, 0), r * 0.86, r, 0.7, c, 28)
	w.ring(st, w.at(0, 0.1, 0), r, 0.34, c, 30, 6)
	# its post stands beside whatever road runs below
	var foot := p
	for q in 40:
		var a := q * 2.4
		foot = p + Vector3(cos(a), 0, sin(a)) * (q * 0.7)
		if _clear_of(foot, y):
			break
	low = Tracks.floor_at(t, foot.x, foot.z)
	var bar := Vector3(foot.x - p.x, low - y, foot.z - p.z)
	var up := -bar.normalized()
	var x := up.cross(Vector3.FORWARD).normalized()
	w.cyl(st, Transform3D(Basis(x, up, x.cross(up)), bar), 0.8, 0.8, bar.length() - 0.6, post, 10)
	w.cyl(st, Transform3D(Basis.IDENTITY, bar), 2.4, 1.9, 0.6, post, 16)
	w.mesh_of(st, w.car_mat).position = Vector3(p.x, y, p.z)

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
