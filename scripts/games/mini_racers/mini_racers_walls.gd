extends RefCounted

## Mini Racers: what closes a place in. Four papered or tiled walls with skirting, windows on the sunny sides, a door and
## pictures; the attic's sloping roof and rafters; the garden's fence, house wall and trees; the greenhouse's glass; and what
## lies below the edge of the breakfast table. Also sets the furniture along the walls. Called by mini_racers_rooms.gd (`r`).

const Parts = preload("res://scripts/games/mini_racers/mini_racers_parts.gd")
const Looks = preload("res://scripts/games/mini_racers/mini_racers_looks.gd")

const HIGH := 132.0
const FLOOR_Y := -0.14
const OFF := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

var r            # mini_racers_rooms.gd
var w            # the world
var root: Node3D
var room := ""

func build(rooms, furniture: Array) -> void:
	r = rooms
	w = r.w
	root = r.root
	room = r.room
	match room:
		"garden", "anthill":
			_fence()
			_climbers()
			_trees()
		"greenhouse":
			_trees()
			_glasshouse()
			_along(furniture)
		"table":
			pass
		_:
			_shell(r.lo, r.hi, FLOOR_Y)
			_along(furniture)

static func _corners(a: Vector2, b: Vector2) -> Array:
	return [Vector2(a.x, a.y), Vector2(b.x, a.y), Vector2(b.x, b.y), Vector2(a.x, b.y)]

## Where along a wall: a transform whose +z looks into the room, x runs along the wall.
static func on_wall(p: Vector2, q: Vector2, u: float, y: float) -> Transform3D:
	var d := (q - p).normalized()
	var m := p.lerp(q, u)
	return Transform3D(Basis(Vector3(d.x, 0, d.y), Vector3.UP, Vector3(-d.y, 0, d.x)), Vector3(m.x, y, m.y))

func _wall(st: SurfaceTool, p: Vector2, q: Vector2, y: float, up: float, tone: float) -> void:
	var a := Vector3(p.x, y, p.y)
	var b := Vector3(q.x, y, q.y)
	var long := a.distance_to(b)
	var nn: Vector3 = on_wall(p, q, 0.5, 0.0).basis.z
	var c := [[a, Vector2(0, 0)], [b, Vector2(long, 0)], [b + Vector3(0, up, 0), Vector2(long, up)], [a + Vector3(0, up, 0), Vector2(0, up)]]
	for k in [0, 1, 2, 0, 2, 3]:
		st.set_color(Color(tone, tone, tone))
		st.set_normal(nn)
		st.set_uv(c[k][1])
		st.add_vertex(c[k][0])

func _shell(a: Vector2, b: Vector2, y0: float) -> void:
	var s: Dictionary = Looks.ROOMS[room]
	var attic := room == "attic"
	var corners := _corners(a, b)
	var st: SurfaceTool = w.new_st()
	var tr: SurfaceTool = w.new_st()
	var trim: Color = s.trim
	var mid := (a + b) / 2.0
	for i in 4:
		var p: Vector2 = corners[i]
		var q: Vector2 = corners[(i + 1) % 4]
		var up := HIGH if not attic else (62.0 if i % 2 == 0 else 150.0)
		_wall(st, p, q, y0, up, [0.82, 0.93, 1.0, 0.9][i])
		var xf := on_wall(p, q, 0.5, y0)
		var long := p.distance_to(q)
		w.box(tr, xf * w.at(0, 4.0, 0.8), Vector3(long, 8.0, 1.6), trim)
		w.box(tr, xf * w.at(0, 8.4, 0.5), Vector3(long, 1.0, 1.0), trim.darkened(0.08))
		if not attic:
			w.box(tr, xf * w.at(0, HIGH - 2.0, 1.0), Vector3(long, 5.0, 4.0), trim)
	if attic:       # the roof slopes from two sides up to the ridge
		var deep := (b.y - a.y) / 2.0
		var slope := Vector2(deep, 88.0).length()
		var long := b.x - a.x
		for sd: float in [-1.0, 1.0]:
			var z0 := mid.y + sd * deep
			var c: Array = [[Vector3(a.x, y0 + 62.0, z0), Vector2(0, 62)], [Vector3(b.x, y0 + 62.0, z0), Vector2(long, 62)], [Vector3(b.x, y0 + 150.0, mid.y), Vector2(long, 62 + slope)], [Vector3(a.x, y0 + 150.0, mid.y), Vector2(0, 62 + slope)]]
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_color(Color(0.78, 1, 1))
				st.set_normal(Vector3(0, -deep, -sd * 88.0).normalized())
				st.set_uv(c[k][1])
				st.add_vertex(c[k][0])
			for k in 9:
				var x := lerpf(a.x, b.x, (k + 0.5) / 9.0)
				w.rod(tr, Vector3(x, y0 + 60.0, z0), Vector3(x, y0 + 147.0, mid.y), 2.4, Color("6a4a2e"), 5)
		for k in 9:
			w.box(tr, w.at(lerpf(a.x, b.x, (k + 0.5) / 9.0), y0 + 92.0, mid.y), Vector3(4.0, 5.0, deep * 1.36), Color("775436"))
	else:
		w.quad(tr, Vector3(a.x, y0 + HIGH, a.y), Vector3(b.x, y0 + HIGH, a.y), Vector3(b.x, y0 + HIGH, b.y), Vector3(a.x, y0 + HIGH, b.y), Color("f2ede2"), Vector3.DOWN)
	w.mesh_of(st, Looks.material(Looks.WALL, {"kind": s.wall, "w1": s.w1, "w2": s.w2, "tint": w.wash}), root).cast_shadow = OFF
	w.mesh_of(tr, w.lit_mat, root).cast_shadow = OFF
	# windows on the two sides the sun comes from, a door and pictures on the others
	for i in 4:
		var p: Vector2 = corners[i]
		var q: Vector2 = corners[(i + 1) % 4]
		var many := 2 if p.distance_to(q) > 300.0 else 1
		if attic:
			if i % 2 == 1:
				_window(p, q, 0.5, y0, true)
		elif i in [0, 3]:
			for k in many:
				_window(p, q, (k + 0.5) / many, y0, false)
		else:
			_door(p, q, 0.22 if i == 1 else 0.78, y0)

func _window(p: Vector2, q: Vector2, u: float, y0: float, round_: bool, rays: bool = true) -> void:
	var xf := on_wall(p, q, u, y0 + (84.0 if not round_ else 96.0))
	var l: Dictionary = w.light
	var night := bool(l.get("night", false)) and str(w.track.light) != "dark"
	var gl: SurfaceTool = w.new_st()
	var fr: SurfaceTool = w.new_st()
	var trim := Color("ffffff")
	var hw := 34.0 if not round_ else 22.0
	var hh := 32.0 if not round_ else 22.0
	for k in 6:       # the sky, from the horizon up (the glow material shines it up)
		var c := (l.hz as Color).lerp(l.sky, k / 5.0).darkened(0.34)
		w.box(gl, w.at(0, -hh + (k + 0.5) * hh / 3.0, 0.5), Vector3(hw * 2.0, hh / 3.0 + 0.05, 0.3), c)
	if night:
		w.ball(gl, Transform3D(Basis.from_scale(Vector3(1, 1, 0.05)), Vector3(12, 10, 0.8)), 6.0, Color("d8d2b8"), 18, 10)
	elif not round_:
		for k in 5:
			w.ball(gl, Transform3D(Basis.from_scale(Vector3(1.5, 0.8, 0.02)), Vector3(-26.0 + k * 13.0, -hh + 3.0, 0.8)), 9.0 + 3.0 * (k % 2), Color("33602e") if not w.skull() else Color("2a0f3a"), 10, 6)
	var glass: MeshInstance3D = w.mesh_of(gl, w.glow_mat, root)
	glass.transform = xf
	glass.cast_shadow = OFF
	for x: float in ([-hw, 0.0, hw] if not round_ else [0.0]):
		w.box(fr, w.at(x, 0, 1.4), Vector3(3.0 if x != 0.0 else 1.6, hh * 2.0 + 3.0, 2.6), trim)
	for y: float in ([-hh, 0.0, hh] if not round_ else [0.0]):
		w.box(fr, w.at(0, y, 1.4), Vector3(hw * 2.0 + 3.0, 3.0 if y != 0.0 else 1.6, 2.6), trim)
	if round_:
		w.ring(fr, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0, 1.2)), 25.0, 7.0, Color("6a4a2e"), 28, 6)
	else:
		w.rbox(fr, w.at(0, -hh - 2.6, 4.0), Vector3(hw * 2.0 + 12.0, 2.4, 9.0), trim, 0.5)
		var cloth: Color = {"living": Color("c9953c"), "play": Color("5fa8e8"), "bath": Color("ffd0c0")}.get(room, Color("e8553c"))
		var foot := -hh - 18.0 if room in ["living", "play"] else -hh + 20.0
		for sd: float in [-1.0, 1.0]:
			for k in 5:
				w.rod(fr, Vector3(sd * (hw + 1.0 + k * 3.6), hh + 6.0, 3.0), Vector3(sd * (hw + 3.0 + k * 3.3), foot, 3.6), 2.3, cloth.darkened(0.09 * (k % 2)), 7)
		w.rod(fr, Vector3(-hw - 22.0, hh + 7.0, 4.0), Vector3(hw + 22.0, hh + 7.0, 4.0), 1.0, Color("8a6a44"), 8)
	var fm: MeshInstance3D = w.mesh_of(fr, w.lit_mat, root)
	fm.transform = xf
	fm.cast_shadow = OFF
	if not rays or w.quality == 0 or str(w.track.light) == "tv":
		return
	# light falling in, dusty
	var st: SurfaceTool = w.new_st()
	for k in 3:
		var x0 := lerpf(-hw, hw, (k + 0.12) / 3.0)
		var x1 := lerpf(-hw, hw, (k + 0.88) / 3.0)
		var c := [[Vector3(x0, hh * 0.9, 3), Vector2(0, 0)], [Vector3(x1, hh * 0.9, 3), Vector2(1, 0)], [Vector3(x1 + 34, -84, 118), Vector2(1, 1)], [Vector3(x0 + 34, -84, 118), Vector2(0, 1)]]
		for j in [0, 1, 2, 0, 2, 3]:
			st.set_uv(c[j][1])
			st.add_vertex(c[j][0])
	var sm: MeshInstance3D = w.mesh_of(st, Looks.material(Looks.SHAFT, {"tint": l.sun, "strength": 0.05 if night else 0.085}), root)
	sm.transform = xf
	sm.name = "Shaft"
	sm.cast_shadow = OFF

func _door(p: Vector2, q: Vector2, u: float, y0: float) -> void:
	var st: SurfaceTool = w.new_st()
	var c: Color = {"kitchen": Color("5f9a94"), "table": Color("5f9a94"), "play": Color("f6f2e8"), "bath": Color("e8f0f0"), "garden": Color("3f7f8a"), "anthill": Color("3f7f8a")}.get(room, Color("8a5a36"))
	w.box(st, w.at(0, 56, 0.8), Vector3(66, 112, 2.0), Color("fbf8ef"))
	w.rbox(st, w.at(0, 54, 2.0), Vector3(56, 108, 2.0), c, 0.4)
	for y in [30.0, 78.0]:
		for x in [-13.0, 13.0]:
			w.rbox(st, w.at(x, y, 3.0), Vector3(19, 38, 1.0), c.lightened(0.10), 0.4)
	w.ball(st, w.at(22, 52, 5.0), 2.4, Color("e0b84a"), 12, 7)
	var dm: MeshInstance3D = w.mesh_of(st, w.lit_mat, root)
	dm.transform = on_wall(p, q, u, y0)
	dm.cast_shadow = OFF
	if room in ["garden", "anthill"]:
		return
	var long := p.distance_to(q)       # a picture or two along the wall
	for k in 2:
		var v := u + (0.34 + 0.24 * k) * (1.0 if u < 0.5 else -1.0)
		if v * long < 30.0 or v * long > long - 30.0:
			continue
		var pic := MeshInstance3D.new()
		pic.mesh = Parts.mesh("frame")
		pic.material_override = w.thing_mat
		pic.cast_shadow = OFF
		var px := on_wall(p, q, v, y0 + 74.0)
		pic.transform = Transform3D(px.basis * Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -0.2) * Basis.from_scale(Vector3.ONE * (1.2 - 0.25 * k)), px.origin + px.basis.z * 1.6)
		root.add_child(pic)

## Furniture side by side along the walls, looking into the room.
func _along(list: Array) -> void:
	var corners := _corners(r.lo, r.hi)
	var next: int = r.rng.randi_range(0, list.size() - 1)
	var tv_done := false
	for s in 4:
		var p: Vector2 = corners[s]
		var q: Vector2 = corners[(s + 1) % 4]
		var long := p.distance_to(q)
		var x := 34.0
		var skip := 0
		while x < long - 34.0 and skip < 5:
			var name := str(list[next % list.size()])
			next += 1
			if name == "tv" and tv_done:
				continue
			var a: AABB = r.shape(name).get_aabb()
			var wide := a.size.x
			if x + wide > long - 30.0:
				skip += 1
				continue
			var xf := on_wall(p, q, (x + wide / 2.0) / long, 0.0)
			var into := Vector2(xf.basis.z.x, xf.basis.z.z)
			var c := Vector2(xf.origin.x, xf.origin.z) + into * (a.end.z + 1.8)
			# a row of circles along the piece must be clear
			var half := a.size.z / 2.0
			var m := maxi(1, int(ceil(wide / maxf(half * 1.6, 6.0))))
			var spots: Array = []
			var ok := true
			for j in m:
				var sp := c + Vector2(xf.basis.x.x, xf.basis.x.z) * ((j + 0.5) / m * wide - wide / 2.0)
				spots.append(sp)
				ok = ok and r.free_at(sp) > half * 0.9 + 1.0 and not r.in_lane(sp, half) and not r.is_taken(sp, half)
			if not ok:
				x += 9.0
				next -= 1
				continue
			r.put(name, c, 1.0, atan2(-into.x, -into.y), FLOOR_Y, false)
			for sp in spots:
				r.blot(sp, half * 1.7, 0.4)
			for sp in spots:
				r.taken.append([sp, half + 0.6])
			r.counts.wall += 1
			if name == "tv":
				tv_done = true
				w.tv_at = Vector3(c.x, 40.0, c.y) + xf.basis.z * 14.0
			x += wide + r.rng.randf_range(3.0, 16.0)
			skip = 0

# ---------- outdoors ----------

## The garden's rim: a fence on three sides, the house on the fourth.
func _fence() -> void:
	var corners := _corners(r.lo, r.hi)
	for s in 4:
		var p: Vector2 = corners[s]
		var q: Vector2 = corners[(s + 1) % 4]
		if s == 2:
			_house(p, q)
			continue
		var many := int(ceil(p.distance_to(q) / 66.0))
		for k in many:
			var xf := on_wall(p, q, (k + 0.5) / many, 0.0)
			var node: Node3D = r.put("fence", Vector2(xf.origin.x, xf.origin.z), 1.0, 0.0, FLOOR_Y, false)
			node.basis = Basis(Vector3.UP, atan2(-xf.basis.z.x, -xf.basis.z.z)) * Basis.from_scale(Vector3(p.distance_to(q) / many / 66.0, 1, 1))

## Along the fence: ivy up the boards, and a hedge in front of them wherever the road leaves room.
func _climbers() -> void:
	var corners := _corners(r.lo, r.hi)
	var ivy: Array = []
	var hedge: Array = []
	for s in 4:
		var p: Vector2 = corners[s]
		var q: Vector2 = corners[(s + 1) % 4]
		var long := p.distance_to(q)
		if s != 2:
			var many := int(ceil(long / 66.0))
			for k in many:
				if room == "garden" or k % 2 == 0:
					var xf := on_wall(p, q, (k + 0.5) / many, FLOOR_Y)
					ivy.append(Transform3D(xf.basis * Basis(Vector3.UP, PI), xf.origin + xf.basis.z * 1.4))
		else:          # and up the house, left and right of its door
			var x := 34.0
			while x < long - 30.0:
				if absf(x - long / 2.0) > 66.0:
					var xf := on_wall(p, q, x / long, FLOOR_Y)
					ivy.append(Transform3D(xf.basis * Basis(Vector3.UP, PI) * Basis.from_scale(Vector3(1.0, r.rng.randf_range(0.9, 1.35), 1.0)), xf.origin + xf.basis.z * 0.9))
				x += 66.0
		var x := 14.0
		while x < long - 12.0:
			var xf := on_wall(p, q, x / long, FLOOR_Y)
			var c := Vector2(xf.origin.x, xf.origin.z) + Vector2(xf.basis.z.x, xf.basis.z.z) * 11.0
			x += r.rng.randf_range(19.0, 24.0)
			if (room != "garden" and r.rng.randf() < 0.6) or (s == 2 and absf(x / long - 0.5) < 60.0 / long) or r.free_at(c) < 17.0 or r.in_lane(c, 8.0) or r.is_taken(c, 9.0):
				continue
			var k: float = r.rng.randf_range(0.8, 1.15)
			hedge.append(Transform3D(xf.basis * Basis.from_scale(Vector3(1, r.rng.randf_range(0.75, 1.2), 1) * k), Vector3(c.x, FLOOR_Y, c.y)))
			r.taken.append([c, 11.0 * k])
			r.blot(c, 17.0, 0.4)
	for q in [["ivy", ivy], ["boxwood", hedge]]:
		var by := {}      # (in pieces, so that what is behind you is not drawn)
		for xf in q[1]:
			var key := Vector2i(int((xf.origin.x - r.lo.x) / 150.0), int((xf.origin.z - r.lo.y) / 150.0))
			if not by.has(key):
				by[key] = []
			by[key].append(xf)
		for key in by:
			var node: MultiMeshInstance3D = w.many(Parts.mesh(q[0]), by[key], w.plant_mat, root)
			if w.quality < 2:
				node.visibility_range_end = 260.0

# ---------- the finish of a one-way course ----------

const HOLE_UP := 9.0

## A wall right across the way, and in it a mouse hole as wide as the road: whoever is through it is safe. Indoors it is papered
## like the room, with its skirting board; in the garden it is a board fence, gnawed through.
func mouse_hole(i: int) -> void:
	var t: Dictionary = w.track
	var out: bool = room in ["garden", "anthill"]
	var d: Vector2 = t.dir[i]
	var c := Vector2(t.pos[i].x, t.pos[i].z) + d * 1.4
	var side: Vector2 = t.right[i]
	var hw := float(t.lims[i]) + 1.0
	var reach := [0.0, 0.0]            # how far it can run to the left and to the right
	for s in 2:
		var x := hw + 6.0
		while x < 170.0:
			var p := c + side * (x + 4.0) * (1.0 if s == 1 else -1.0)
			var ok: bool = p.x > r.lo.x and p.y > r.lo.y and p.x < r.hi.x and p.y < r.hi.y
			for j in range(0, int(t.n), 3):
				if ok and absi(j - i) > 24 and Vector2(t.pos[j].x, t.pos[j].z).distance_to(p) < float(t.lims[j]) + 5.0:
					ok = false
			if not ok:
				break
			x += 4.0
		reach[s] = x
	var up := 78.0 if out else HIGH
	var xf := Transform3D(Basis(Vector3(side.x, 0, side.y), Vector3.UP, Vector3(-d.x, 0, -d.y)), Vector3(c.x, float(t.pos[i].y) + FLOOR_Y, c.y))      # +z looks at who comes
	var st: SurfaceTool = w.new_st()
	var tr: SurfaceTool = w.new_st()
	var s: Dictionary = Looks.ROOMS[room]
	var trim: Color = s.trim if not out else Color("e4dcc8")
	var arch: Array = []               # the edge of the hole, from its left foot over the top to its right foot
	for k in 25:
		var a := PI - PI * k / 24.0
		arch.append(Vector2(cos(a) * hw * (1.0 + 0.012 * sin(k * 2.1)), 3.0 + sin(a) * HOLE_UP * (1.0 + 0.03 * sin(k * 1.7))))
	arch.push_front(Vector2(-hw, 0.0))
	arch.push_back(Vector2(hw, 0.0))
	if out:          # boards, gnawed off where the hole is
		var x := -float(reach[0])
		var n := 0
		while x < float(reach[1]) - 2.0:
			var wide := 9.0
			var mid := x + wide / 2.0
			var from := 0.0
			for q in arch:
				if absf(q.x - mid) < wide / 2.0 + 0.6:
					from = maxf(from, q.y)
			if absf(mid) < hw:
				from = maxf(from, 3.0 + HOLE_UP * sqrt(maxf(0.0, 1.0 - pow(maxf(0.0, absf(mid) - wide / 2.0) / hw, 2.0))))
			var c0 := Color("e8e2d2").darkened(0.05 * (n % 3))
			w.rbox(tr, w.at(mid, (from + up) / 2.0, 0), Vector3(wide - 0.7, up - from, 2.0), c0, 0.3)
			w.quad(tr, Vector3(mid - wide / 2.0 + 0.35, up, 1.0), Vector3(mid + wide / 2.0 - 0.35, up, 1.0), Vector3(mid, up + 6.0, 1.0), Vector3(mid, up + 6.0, 1.0), c0, Vector3(0, 0, 1))
			if from > 0.0:          # tooth marks: pale wood, an uneven edge
				for k in 5:
					w.ball(tr, Transform3D(Basis.from_scale(Vector3(1.1, 0.9, 1.15)), Vector3(mid - 3.6 + k * 1.8, from + 0.2 + 0.35 * sin(n * 3.0 + k * 2.2), 0)), 1.15, Color("d9a468").darkened(0.08 * (k % 2)), 7, 5)
			x += wide
			n += 1
		for y in [30.0, 60.0]:
			w.box(tr, w.at((float(reach[1]) - float(reach[0])) / 2.0, y, -1.8), Vector3(float(reach[0]) + float(reach[1]), 5.0, 1.8), Color("d4ccb8"))
	else:
		for face in [1.6, -1.6]:
			var nn := Vector3(0, 0, signf(face))
			var parts: Array = [[Vector2(-float(reach[0]), 0), Vector2(-hw, up)], [Vector2(hw, 0), Vector2(float(reach[1]), up)]]
			for k in arch.size() - 1:
				parts.append([arch[k], arch[k + 1]])
			for q in parts.size():
				var a: Vector2 = parts[q][0]
				var b: Vector2 = parts[q][1]
				var pts: Array = [Vector2(a.x, a.y), Vector2(b.x, a.y), Vector2(b.x, b.y), Vector2(a.x, b.y)] if q < 2 else [a, b, Vector2(b.x, up), Vector2(a.x, up)]
				if q >= 2 and absf(a.x - b.x) < 0.01:
					continue
				for k in ([0, 1, 2, 0, 2, 3] if face > 0.0 else [0, 2, 1, 0, 3, 2]):
					st.set_color(Color(0.97, 0.97, 0.97))
					st.set_normal(nn)
					st.set_uv(pts[k] + Vector2(200, 0))
					st.add_vertex(Vector3(pts[k].x, pts[k].y, face))
			for sd in [-1.0, 1.0]:          # skirting board and its moulding, up to the hole
				var long: float = float(reach[0 if sd < 0.0 else 1]) - hw - 1.4
				w.box(tr, w.at(sd * (hw + 1.4 + long / 2.0), 6.0, face * 1.45), Vector3(long, 12.0, 1.6), trim)
				w.rbox(tr, w.at(sd * (hw + 1.4 + long / 2.0), 12.6, face * 1.5), Vector3(long, 1.5, 2.2), trim.darkened(0.08), 0.5)
		for sd in [-1.0, 1.0]:              # its two ends
			w.box(tr, w.at(sd * float(reach[0 if sd < 0.0 else 1]), up / 2.0, 0), Vector3(2.4, up, 4.4), trim)
	# the hole's rim, chewed; and its inside
	for k in arch.size() - 1:
		var a: Vector2 = arch[k]
		var b: Vector2 = arch[k + 1]
		var inner := (Vector3(0, 3.0, 0) - Vector3((a.x + b.x) / 2.0, (a.y + b.y) / 2.0, 0)).normalized()
		w.quad(tr, Vector3(a.x, a.y, 1.6), Vector3(b.x, b.y, 1.6), Vector3(b.x, b.y, -1.6), Vector3(a.x, a.y, -1.6), Color("b98a5c") if out else Color("d8c8a8"), inner)
		if not out:
			for face in [1.75, -1.75]:          # what was gnawed off: pale, thin, uneven
				w.rod(tr, Vector3(a.x, a.y, face), Vector3(b.x, b.y, face), 0.28 + 0.22 * absf(sin(k * 2.7)), Color("f0dfba").darkened(0.10 * absf(sin(k * 1.9))), 5)
		for q in 5:          # and the dark way through the wall
			var z0 := -1.6 - q * 4.4
			var dark := Color("3a2a1e").darkened(0.12 * q)
			w.quad(tr, Vector3(a.x, a.y, z0) * Vector3(1.0 + 0.03 * sin(k * 1.3 + q), 1.0, 1.0), Vector3(b.x, b.y, z0) * Vector3(1.0 + 0.03 * sin((k + 1) * 1.3 + q), 1.0, 1.0), Vector3(b.x, b.y, z0 - 4.4), Vector3(a.x, a.y, z0 - 4.4), dark, inner)
			w.quad(tr, Vector3(a.x, a.y, z0) * 1.02, Vector3(a.x, a.y, z0 - 4.4) * 1.02, Vector3(b.x, b.y, z0 - 4.4) * 1.02, Vector3(b.x, b.y, z0) * 1.02, dark, -inner)
	# FINISH on a plank nailed over it
	w.rbox(tr, w.at(0, 3.0 + HOLE_UP + 4.6, 2.6), Vector3(hw * 1.5, 4.4, 0.7), Color("f4d27a"), 0.2)
	for sd in [-1.0, 1.0]:
		w.ball(tr, w.at(sd * hw * 0.66, 3.0 + HOLE_UP + 4.6, 3.0), 0.42, Color("8a8f98"), 8, 5)
	if not out:
		w.mesh_of(st, Looks.material(Looks.WALL, {"kind": s.wall, "w1": s.w1, "w2": s.w2, "tint": w.wash}), root).transform = xf
	w.mesh_of(tr, w.lit_mat, root).transform = xf
	w.word("FINISH", xf * Transform3D(Basis.IDENTITY, Vector3(0, 3.0 + HOLE_UP + 4.7, 3.1)), 3.0, Color("c03a22"))
	for sd in 2:
		var x := hw + 4.0
		while x < float(reach[sd]):
			var p := c + side * x * (1.0 if sd == 1 else -1.0)
			r.taken.append([p, 5.0])
			r.blot(p, 7.0, 0.35)
			x += 5.0

func _house(p: Vector2, q: Vector2) -> void:
	var st: SurfaceTool = w.new_st()
	_wall(st, p, q, FLOOR_Y, 190.0, 0.95)
	w.mesh_of(st, Looks.material(Looks.WALL, {"kind": 4, "w1": Color("f3e2b8"), "w2": Color("ecd8a8"), "tint": w.wash}), root).cast_shadow = OFF
	_door(p, q, 0.5, FLOOR_Y)
	for u in [0.2, 0.8]:
		if p.distance_to(q) * absf(u - 0.5) > 78.0:
			_window(p, q, u, FLOOR_Y, false, false)
	var step: SurfaceTool = w.new_st()
	w.rbox(step, w.at(0, 3.0, 13.0), Vector3(84, 6.0, 26), Color("b8b2a6"), 0.8)
	var xf := on_wall(p, q, 0.5, FLOOR_Y)
	w.mesh_of(step, w.lit_mat, root).transform = xf
	r.taken.append([Vector2(xf.origin.x, xf.origin.z) + Vector2(xf.basis.z.x, xf.basis.z.z) * 8.0, 34.0])

func _trees() -> void:
	var st: SurfaceTool = w.new_st()
	var mid: Vector2 = (r.lo + r.hi) / 2.0
	var size: Vector2 = (r.hi - r.lo) / 2.0
	for k in 34:
		var a: float = TAU * (k + r.rng.randf_range(-0.3, 0.3)) / 34.0
		var c: Vector2 = mid + Vector2(cos(a), sin(a)) * (size.length() * 1.1 + r.rng.randf_range(20.0, 150.0))
		var big: float = r.rng.randf_range(34.0, 74.0)
		var g: Color = Color("4f9440").lerp(Color("3a7a4a"), r.rng.randf()).darkened(0.05 * (k % 3))
		if k % 3 == 0:
			w.cyl(st, w.at(c.x, 0, c.y), 13.0, 9.0, 120.0, Color("7a5a3e"), 9)
			_crown(st, Vector3(c.x, 165, c.y), big * 1.5, g, 9)
		else:
			_crown(st, Vector3(c.x, 10, c.y), big * 1.1, g, 6)
	w.mesh_of(st, w.lit_mat, root).cast_shadow = OFF

## Leaves in heaps: small heaps round a big one, lighter where the sun is.
func _crown(st: SurfaceTool, c: Vector3, big: float, g: Color, many: int) -> void:
	w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.85, 1.0)), c), big * 0.86, g.darkened(0.22), 9, 6)
	for k in many * 2:
		var u := 1.0 - 1.5 * (k + 0.5) / (many * 2.0)          # from the top down to below the middle
		var a: float = k * 2.39996 + r.rng.randf() * 0.4
		var o := Vector3(cos(a) * sqrt(1.0 - u * u), u * 0.85, sin(a) * sqrt(1.0 - u * u)) * big * 0.72
		w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 0.82, 1.0)), c + o), big * r.rng.randf_range(0.34, 0.50), g.lightened(0.10 * u + r.rng.randf_range(-0.02, 0.06)) if u > 0.0 else g.darkened(-0.18 * u), 8, 5)

## The greenhouse: a low brick wall, white frames, glass, a gabled roof.
func _glasshouse() -> void:
	var lo: Vector2 = r.lo
	var hi: Vector2 = r.hi
	var fr: SurfaceTool = w.new_st()
	var gl: SurfaceTool = w.new_st()
	var corners := _corners(lo, hi)
	var white := Color("f6f8f4")
	var ridge := 158.0
	var mid := (lo + hi) / 2.0
	for s in 4:
		var p: Vector2 = corners[s]
		var q: Vector2 = corners[(s + 1) % 4]
		var long := p.distance_to(q)
		var xf := on_wall(p, q, 0.5, FLOOR_Y)
		w.box(fr, xf * w.at(0, 10, 0), Vector3(long, 20, 4), Color("b5654a"))
		w.box(fr, xf * w.at(0, 21, 0), Vector3(long, 2, 6), white)
		w.box(fr, xf * w.at(0, 98, 0), Vector3(long, 3, 4), white)
		w.box(fr, xf * w.at(0, 60, 0), Vector3(long, 1.4, 2), white)
		var many := int(long / 30.0)
		for k in many + 1:
			w.box(fr, xf * w.at(-long / 2.0 + long * k / many, 60, 0), Vector3(2.2, 78, 3), white)
		w.quad(gl, xf * Vector3(-long / 2.0, 22, 0), xf * Vector3(long / 2.0, 22, 0), xf * Vector3(long / 2.0, 97, 0), xf * Vector3(-long / 2.0, 97, 0), Color(0.85, 0.97, 1.0, 0.16), xf.basis.z)
	for z in [lo.y, hi.y]:
		for k in 10:
			var x := lerpf(lo.x, hi.x, k / 9.0)
			w.rod(fr, Vector3(x, 98, z), Vector3(x, ridge, mid.y), 1.2, white, 6)
		w.quad(gl, Vector3(lo.x, 98, z), Vector3(hi.x, 98, z), Vector3(hi.x, ridge, mid.y), Vector3(lo.x, ridge, mid.y), Color(0.9, 0.98, 1.0, 0.10), Vector3.DOWN)
	w.box(fr, w.at(mid.x, ridge, mid.y), Vector3(hi.x - lo.x, 3, 4), white)
	w.mesh_of(fr, w.lit_mat, root).cast_shadow = OFF
	var gm := StandardMaterial3D.new()
	gm.vertex_color_use_as_albedo = true
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	w.mesh_of(gl, gm, root).cast_shadow = OFF

# ---------- the breakfast table ----------

## The edge of the table top with the cloth hanging over it, the kitchen far below and all round.
func below(rooms) -> void:
	var lo: Vector2 = rooms.lo
	var hi: Vector2 = rooms.hi
	var mid := (lo + hi) / 2.0
	var size := hi - lo
	var st: SurfaceTool = w.new_st()
	w.box(st, w.at(mid.x, FLOOR_Y - 3.4, mid.y), Vector3(size.x + 1.0, 6.0, size.y + 1.0), Color("a9713f"))
	for s in 4:
		var long := size.x if s < 2 else size.y
		var off := (size.y if s < 2 else size.x) / 2.0 + 0.7
		var b := Basis(Vector3.UP, [0.0, PI, PI / 2.0, -PI / 2.0][s])
		var o := Vector3(mid.x, FLOOR_Y, mid.y)
		var many := int(long / 9.0)
		for k in many:
			var u0 := -long / 2.0 + long * k / many
			var u1 := -long / 2.0 + long * (k + 1) / many
			w.quad(st, o + b * Vector3(u0, 0, off), o + b * Vector3(u1, 0, off), o + b * Vector3(u1, -17, off + 1.6 * ((k + 1) % 2)), o + b * Vector3(u0, -17, off + 1.6 * (k % 2)), Color("4a86c4") if k % 2 == 0 else Color("f7f3ea"), b * Vector3(0, 0, 1))
	w.mesh_of(st, w.lit_mat, root).cast_shadow = OFF
	var down := -76.0
	var a := lo - Vector2(150, 150)
	var c := hi + Vector2(150, 150)
	_shell(a, c, down)
	rooms.plane("kitchen", a, c, down)
	for s: float in [-1.0, 1.0]:       # chairs pushed up to the table
		for x: float in [-0.28, 0.28]:
			rooms.put("chair", Vector2(mid.x + x * size.x, mid.y + s * (size.y / 2.0 + 14.0)), 2.3, 0.0 if s > 0.0 else PI, down, false)
	var x := a.x + 40.0
	for name in ["fridge", "cupboard", "stove", "cupboard", "cupboard", "cupboard", "fridge", "cupboard"]:
		if x > c.x - 60.0:
			break
		rooms.put(name, Vector2(x + 26.0, a.y + 26.0), 1.35, PI, down, false)
		rooms.put(name, Vector2(c.x - (x - a.x) - 26.0, c.y - 26.0), 1.35, 0.0, down, false)
		x += 58.0
