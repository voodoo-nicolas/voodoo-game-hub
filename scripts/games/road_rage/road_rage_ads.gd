extends RefCounted

## Road Rage's billboards (2026-12-27, owner: "put viral logos, minigame thumbnails, even the voodoo leather logo" there,
## and "all levels can use some billboards with viral logo placement"). One picture sheet, art/ads.webp, painted by
## tools/road_rage_ads.py: LOGOS cells with the hub's logo, then the pictures of games, then a strip for low boards.
## Built before the scenery: every board keeps its place free, and the view on it (w.reserved).

const Tracks = preload("res://scripts/games/road_rage/road_rage_tracks.gd")
const COLS := 4
const ROWS := 6
const LOGOS := 6
const CELLS := 24
const SHEET := Vector2(1536.0, 1424.0)
const CELL := Vector2(384.0, 216.0)

static func _rect(cell: int) -> Rect2:
	var c := cell % CELLS
	return Rect2(Vector2(c % COLS, c / COLS) * CELL / SHEET, CELL / SHEET).grow(-1.5 / SHEET.x)

## A picture, `wide` metres across, its middle at the origin of `xf`, seen from +z.
static func poster(st: SurfaceTool, xf: Transform3D, wide: float, cell: int) -> void:
	var r := _rect(cell)
	var h := wide * CELL.y / CELL.x / 2.0
	var x := wide / 2.0
	_quad(st, xf, [Vector3(-x, -h, 0), Vector3(x, -h, 0), Vector3(x, h, 0), Vector3(-x, h, 0)], r)

static func _quad(st: SurfaceTool, xf: Transform3D, ps: Array, r: Rect2) -> void:
	var uv := [Vector2(r.position.x, r.end.y), r.end, Vector2(r.end.x, r.position.y), r.position]
	for k in [0, 2, 1, 0, 3, 2]:
		st.set_uv(uv[k])
		st.set_normal(xf.basis.z)
		st.add_vertex(xf * (ps[k] as Vector3))

static func material(w) -> StandardMaterial3D:
	var tex: Texture2D = w.Fx.art("ads")
	if tex == null:
		return null
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var k := 1.0 if w.is_night() else (0.72 if w._voodoo() else 0.94)
	m.albedo_color = Color(k, k, k)
	return m

## What a board hangs on, by theme: posts, frame, trim.
static func _frame(w, theme: String) -> Array:
	var dim := 0.4 if w._voodoo() else 0.0
	var c: Array = {
		"rome": [Color("e4d3ac"), Color("b58a3a")], "egypt": [Color("e0bd74"), Color("2f62b0")], "desert": [Color("b98a54"), Color("1fa39a")],
		"japan": [Color("c8322a"), Color("26262e")], "snow": [Color("8a5a3a"), Color("f4f9ff")], "mountain": [Color("8a5e3c"), Color("5a3c28")],
		"meadow": [Color("8a5e3c"), Color("f2f2ee")], "france": [Color("f2ead8"), Color("3a6ab5")], "tropical": [Color("c99a5a"), Color("ff7a5a")],
		"lava": [Color("3a3036"), Color("ff7a2a")], "sky": [Color("e9eef8"), Color("ff9ad0")],
	}.get(theme, [Color("4a4e5a"), Color("2a2c36")])
	return [(c[0] as Color).darkened(dim), (c[1] as Color).darkened(dim)]

## Which picture comes next: a logo, then games; every track begins somewhere else in the row.
static func _cell(tr: Dictionary, k: int) -> int:
	if k % 3 == 0:
		return (k / 3 + int(tr.index)) % LOGOS
	return LOGOS + (int(tr.index) * 5 + k - k / 3 - 1) % (CELLS - LOGOS)

static func build(w) -> void:
	var mat := material(w)
	if mat == null:
		return
	var tr: Dictionary = w.track
	var n: int = tr.n
	var pics: SurfaceTool = w.new_st()
	var st: SurfaceTool = w.new_st()
	var gl: SurfaceTool = w.new_st()
	var neon: Color = w._neon()
	var night: bool = w.is_night() or w._voodoo()
	var big: bool = tr.edge == "wall"
	var made := 0
	var last := -99
	var gap := maxi(26, n / 26) if not big else maxi(17, n / 34)
	for i in range(16, n - 8):
		if i - last < gap or Tracks.built_over(tr, i, 10) or Tracks.tunnel_at(tr, posmod(i - 14, n)) >= 0:
			continue
		# outside of the bend ahead, where the eyes are; on a straight now left, now right
		var turn := 0.0
		for q in range(0, 16, 4):
			turn += float(tr.curv[posmod(i - 4 + q, n)])
		var s := -signf(turn) if absf(turn) > 0.02 else (1.0 if made % 2 == 0 else -1.0)
		var wide := 13.0 if big else (10.0 if made % 4 != 0 else 12.5)
		var ok := false
		var p := Vector3.ZERO
		var off := 0.0
		for side in [s, -s]:
			for more in ([3.5, 8.0] if tr.edge != "grass" else [2.6, 5.5]):
				off = float(tr.limit) + wide * 0.36 + float(more)
				p = Tracks.at(tr, i, side * off)
				if w._clear_of_road(Vector2(p.x, p.z), float(tr.limit) + wide * 0.36 + 1.6):
					ok = true
					s = side
					break
			if ok:
				break
		if not ok:
			continue
		last = i
		var d: Vector2 = tr.dir[i]
		var b := Basis.looking_at(Vector3(d.x, 0, d.y), Vector3.UP) * Basis(Vector3.UP, -s * 0.42)
		var road_y: float = tr.pos[i].y
		var foot: float = float(w.pal.floor) if tr.edge != "grass" else lerpf(road_y, float(w.pal.floor), clampf((off - float(tr.limit)) / 34.0, 0.0, 1.0)) - 0.4
		var h := wide * CELL.y / CELL.x
		var mid := Vector3(p.x, road_y + (2.4 if not big else 3.4) + h / 2.0, p.z)
		if tr.theme == "sky":
			_balloons(w, st, Transform3D(b, mid), wide, h)
		else:
			_posts(w, st, gl, Transform3D(b, mid), wide, h, foot, w.theme_at(i), night, neon)
		poster(pics, Transform3D(b, mid + b.z * 0.24), wide, _cell(tr, made))
		# (its back, for whoever looks round: the same again)
		poster(pics, Transform3D(b * Basis(Vector3.UP, PI), mid - b.z * 0.24), wide, _cell(tr, made))
		w.reserved.append([Vector2(p.x, p.z), wide * 0.55 + 1.5])
		for q in [5, 9, 13]:            # nothing tall in the line of sight
			var v: Vector3 = Tracks.at(tr, i - q, s * lerpf(off, float(tr.limit) + 2.0, q / 13.0))
			w.reserved.append([Vector2(v.x, v.z), 4.2])
		if made == 0:
			w.set_meta("ad", i)
		made += 1
		if made % 3 == 0:      # three boards to a mesh: what lies behind you or far off is not drawn
			_flush(w, mat, pics, st, gl)
			pics = w.new_st()
			st = w.new_st()
			gl = w.new_st()
	_flush(w, mat, pics, st, gl)
	pics = w.new_st()
	st = w.new_st()
	gl = w.new_st()
	_strips(w, mat)
	# two logos beside FINISH
	if tr.theme != "sky":
		var d0: Vector2 = tr.dir[0]
		var b0 := Basis.looking_at(Vector3(d0.x, 0, d0.y), Vector3.UP)
		for s: float in [-1.0, 1.0]:
			var p: Vector3 = Tracks.at(tr, 1, s * (float(tr.limit) + 5.4))
			if not w._clear_line(tr.pos, float(tr.step), Vector2(p.x, p.z), float(tr.limit) + 3.0):
				continue
			var mid := Vector3(p.x, tr.pos[0].y + 4.7, p.z)
			var foot: float = float(w.pal.floor) if tr.edge != "grass" else tr.pos[0].y - 2.5
			_posts(w, st, gl, Transform3D(b0 * Basis(Vector3.UP, -s * 0.2), mid), 8.0, 4.5, foot, w.theme_at(0), night, neon)
			poster(pics, Transform3D(b0 * Basis(Vector3.UP, -s * 0.2), mid + b0.z * 0.24), 8.0, 1 if s < 0.0 else 0)
			w.reserved.append([Vector2(p.x, p.z), 6.0])
	for q in w.portals:       # a shield over the mouth of every tunnel
		var xf: Transform3D = q.xf
		xf.origin += Vector3(0, 1.3, 0) + xf.basis.z * 0.75
		w.box(st, xf, Vector3(6.5, 3.8, 0.3), Color("23232b"))
		poster(pics, Transform3D(xf.basis, xf.origin + xf.basis.z * 0.17), 6.1, [0, 3, 5, 1][int(q.i) % 4])
		_flush(w, mat, pics, st, gl)
		pics = w.new_st()
		st = w.new_st()
		gl = w.new_st()
	_flush(w, mat, pics, st, gl)

static func _flush(w, mat: Material, pics: SurfaceTool, st: SurfaceTool, gl: SurfaceTool) -> void:
	for q in [[pics, mat], [st, w._lit], [gl, w._glow]]:
		var mesh: ArrayMesh = (q[0] as SurfaceTool).commit()
		if mesh == null or mesh.get_surface_count() == 0:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = q[1]
		if q[1] != w._lit or w.quality < 2:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if w.quality < 2:
			mi.visibility_range_end = mesh.get_aabb().size.length() * 0.5 + (420.0 if q[1] != w._lit else 300.0)
		w._root.add_child(mi)

static func _posts(w, st: SurfaceTool, gl: SurfaceTool, xf: Transform3D, wide: float, h: float, foot: float, theme: String, night: bool, neon: Color) -> void:
	var c := _frame(w, theme)
	var b := xf.basis
	for sx: float in [-0.33, 0.33]:
		var q := xf.origin + b.x * sx * wide
		var tall := q.y - foot
		w.cyl(st, w.at(q.x, foot, q.z), 0.3, 0.24, tall, c[0], 7)
		w.rod(st, Vector3(q.x, q.y - h * 0.3, q.z) - b.z * 0.3, Vector3(q.x, foot, q.z) - b.z * 2.4, 0.14, (c[0] as Color).darkened(0.15), 5)
	w.box(st, xf, Vector3(wide + 0.5, h + 0.5, 0.36), c[1])
	for sy: float in [-1.0, 1.0]:
		w.box(st, Transform3D(b, xf.origin + Vector3(0, sy * (h / 2.0 + 0.2), 0)), Vector3(wide + 1.0, 0.4, 0.62), c[0])
		w.box(st, Transform3D(b, xf.origin + b.x * sy * (wide / 2.0 + 0.25)), Vector3(0.4, h + 0.8, 0.62), c[0])
	match theme:
		"rome":            # a little pediment
			w.cyl(st, Transform3D(b * Basis(Vector3.UP, PI / 4.0), xf.origin + Vector3(0, h / 2.0 + 0.4, 0)) * Transform3D(Basis.from_scale(Vector3(1, 1, 1))), 0.9, 0.0, 1.0, c[0], 4)
		"japan":           # the curved top beam of a gate
			w.box(st, Transform3D(b, xf.origin + Vector3(0, h / 2.0 + 0.75, 0)), Vector3(wide + 3.0, 0.45, 1.0), c[1])
			for sx: float in [-1.0, 1.0]:
				w.box(st, Transform3D(b * Basis(Vector3.BACK, sx * 0.3), xf.origin + b.x * sx * (wide / 2.0 + 1.9) + Vector3(0, h / 2.0 + 0.95, 0)), Vector3(1.4, 0.4, 1.0), c[1])
		"snow":            # snow lies on it
			w.box(st, Transform3D(b, xf.origin + Vector3(0, h / 2.0 + 0.52, 0)), Vector3(wide + 1.2, 0.3, 0.9), c[1])
		"tropical", "desert", "egypt":
			w.box(st, Transform3D(b, xf.origin + Vector3(0, h / 2.0 + 0.6, 0)), Vector3(wide + 1.6, 0.28, 1.3), c[1])
		_:                 # lamps on arms
			for k in 3:
				var o := xf.origin + b.x * (k - 1) * wide * 0.33 + Vector3(0, h / 2.0 + 0.35, 0)
				w.rod(st, o, o + b.z * 1.3 + Vector3(0, 0.35, 0), 0.07, c[0], 4)
				w.box(gl if night else st, Transform3D(b, o + b.z * 1.35 + Vector3(0, 0.3, 0)), Vector3(0.7, 0.16, 0.34), Color("fff2c0") * (0.62 if night else 1.0))
	if night:              # a line of light all round
		for sy: float in [-1.0, 1.0]:
			w.box(gl, Transform3D(b, xf.origin + Vector3(0, sy * (h / 2.0 + 0.46), 0)), Vector3(wide + 1.0, 0.13, 0.66), neon)
			w.box(gl, Transform3D(b, xf.origin + b.x * sy * (wide / 2.0 + 0.5)), Vector3(0.13, h + 1.0, 0.66), neon)

## In the sky a board hangs from balloons.
static func _balloons(w, st: SurfaceTool, xf: Transform3D, wide: float, h: float) -> void:
	var c := _frame(w, "sky")
	w.box(st, xf, Vector3(wide + 0.6, h + 0.6, 0.36), c[0])
	var cols := [Color("ff5a7a"), Color("ffd23f"), Color("4ac0ff"), Color("8be36b")]
	for k in 4:
		var x := (k - 1.5) * wide * 0.3
		var up := 4.0 + 1.3 * (k % 2)
		var o := xf.origin + xf.basis.x * x + Vector3(0, h / 2.0, 0)
		w.rod(st, o, o + Vector3(0, up, 0), 0.05, Color.WHITE, 4)
		w.ball(st, Transform3D(Basis.from_scale(Vector3(1.0, 1.2, 1.0)), o + Vector3(0, up + 1.5, 0)), 1.5, (cols[k] as Color).darkened(0.4 if w._voodoo() else 0.0), 10, 7)

## Low boards along the track: both sides of the start, and the outside of the long bends.
static func _strips(w, mat: Material) -> void:
	var tr: Dictionary = w.track
	if tr.edge == "fall":
		return
	var n: int = tr.n
	var runs: Array = [[-26, 22, -1.0], [-26, 22, 1.0]]
	var from := -1
	for i in range(30, n - 40):
		var bend: float = tr.curv[i]
		var hard := absf(bend) > 1.0 / 95.0
		if hard and from < 0:
			from = i
		elif from >= 0 and (not hard or i - from > 34):
			if i - from >= 12 and runs.size() < 9:
				runs.append([from, i, -signf(tr.curv[(from + i) / 2])])
			from = -1
	var y0 := 1296.0 / SHEET.y
	for r in runs:
		var s: float = r[2]
		var st: SurfaceTool = w.new_st()
		for i in range(r[0], r[1]):
			var j := posmod(i, n)
			if Tracks.built_over(tr, j, 3) or w.extras.gaps.has(j * 2 + (1 if s > 0.0 else 0)) or w.extras.gaps.has(posmod(j + 1, n) * 2 + (1 if s > 0.0 else 0)):
				continue
			var d0: float = tr.lims[j] + 0.1 if tr.edge == "grass" else float(tr.half) + 1.12
			var d1: float = tr.lims[posmod(j + 1, n)] + 0.1 if tr.edge == "grass" else float(tr.half) + 1.12
			var a: Vector3 = Tracks.at(tr, j, s * d0)
			var b: Vector3 = Tracks.at(tr, posmod(j + 1, n), s * d1)
			# read from the road: on the left it runs the way you drive, on the right the other way round
			var u0 := fposmod(i, 9.0) / 9.0
			var u1 := u0 + 1.0 / 9.0
			if s > 0.0:
				var t := u0
				u0 = 1.0 - u0
				u1 = 1.0 - t - 1.0 / 9.0
				t = 0.0
			var nrm := Vector3(tr.right[j].x, 0, tr.right[j].y) * -s
			var ps := [a + Vector3(0, 0.05, 0), b + Vector3(0, 0.05, 0), b + Vector3(0, 1.25, 0), a + Vector3(0, 1.25, 0)]
			var uv := [Vector2(u0, 1.0), Vector2(u1, 1.0), Vector2(u1, y0), Vector2(u0, y0)]
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_uv(uv[k])
				st.set_normal(nrm)
				st.add_vertex(ps[k])
		_flush(w, mat, st, w.new_st(), w.new_st())
