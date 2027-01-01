extends SceneTree
## Chess 3D's sculpting kit (tools/chess_3d_bake.gd and chess_3d_parts.gd stand on it): a mesh being put together out of
## library models and of shapes made here (balls, tubes, turned shapes), skinned to a skeleton, painted in the corners.
## The colour's alpha says what an army recolours; chess_3d_figure.gd's shader reads it:
##   KEEP as painted / ROBE the army's plain cloth (beige or black) / CLOTH the army's colour / GLOW its light / METAL its armour

const KAY := "kaykit/adventurers/KayKit_Adventurers_2.0_FREE/"
const KEEP := 0.0
const ROBE := 0.2
const CLOTH := 0.5
const GLOW := 0.75
const METAL := 1.0

var lib := "D:/dev/3d/"
var out := "res://games/chess_3d/sets/basic/"


## A mesh being put together.
var v := PackedVector3Array()
var n := PackedVector3Array()
var col := PackedColorArray()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()
var idx := PackedInt32Array()

func _clear() -> void:
	sp = Transform3D()
	worn = 0.0
	shade = 0.0
	v = PackedVector3Array(); n = PackedVector3Array(); col = PackedColorArray()
	bones = PackedInt32Array(); weights = PackedFloat32Array(); idx = PackedInt32Array()

func _load(p: String) -> Node:
	var d := GLTFDocument.new()
	var s := GLTFState.new()
	if d.append_from_file(lib + p, s) != OK:
		push_error("cannot read " + lib + p)
		return null
	return d.generate_scene(s)

func _global(node: Node3D) -> Transform3D:
	var t := node.transform
	var p := node.get_parent()
	while p is Node3D:
		t = p.transform * t
		p = p.get_parent()
	return t

## What a team may recolour, by the colour itself: skin and leather stay, greys are metal, the rest is cloth.
func _mask(c: Color) -> float:
	if c.s < 0.24:
		return METAL if c.v > 0.22 else KEEP
	var h := c.h * 360.0
	if h > 8.0 and h < 52.0:
		return KEEP
	return CLOTH

func _image(mat: Material) -> Image:
	if mat is BaseMaterial3D and mat.albedo_texture != null:
		var im: Image = mat.albedo_texture.get_image()
		if im.is_compressed():
			im.decompress()
		return im
	return null

## Adds a mesh. `rigid` >= 0: the whole of it hangs on that bind; else its own bones, renumbered with `remap`.
func _add(mesh: Mesh, xf: Transform3D, rigid: int, remap: Dictionary = {}, tint: Callable = Callable(), warp: Callable = Callable(), keep: Callable = Callable()) -> void:
	for si in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(si)
		var mat := mesh.surface_get_material(si)
		var im := _image(mat)
		var base := v.size()
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var uv = a[Mesh.ARRAY_TEX_UV]
		var bs = a[Mesh.ARRAY_BONES]
		var ws = a[Mesh.ARRAY_WEIGHTS]
		var per: int = 0 if bs == null else bs.size() / vs.size()
		var gone := {}                               # corners `keep` refuses: their triangles are left out
		for i in vs.size():
			v.append(warp.call(xf * vs[i]) if warp.is_valid() else xf * vs[i])
			n.append((xf.basis * ns[i]).normalized())
			var c := Color.WHITE
			if im != null and uv != null:
				var p := Vector2(fposmod(uv[i].x, 1.0), fposmod(uv[i].y, 1.0))
				c = im.get_pixel(mini(int(p.x * im.get_width()), im.get_width() - 1), mini(int(p.y * im.get_height()), im.get_height() - 1))
			elif mat is BaseMaterial3D:
				c = mat.albedo_color
			var raw := c
			if tint.is_valid():
				c = tint.call(c, mat)
			else:
				c.a = _mask(c)
			col.append(c)
			if c.a < 0.0 or (keep.is_valid() and not keep.call(i, bs, ws, per, raw, vs[i])):
				gone[i] = true
			for k in 4:
				if rigid >= 0 or per == 0:
					bones.append(maxi(rigid, 0))
					weights.append(1.0 if k == 0 else 0.0)
				else:
					var b: int = bs[i * per + k]
					bones.append(remap.get(b, b))
					weights.append(ws[i * per + k])
		var ids = a[Mesh.ARRAY_INDEX]
		if ids == null or ids.is_empty():
			ids = PackedInt32Array(range(vs.size()))
		for i in range(0, ids.size(), 3):
			if not (gone.has(ids[i]) or gone.has(ids[i + 1]) or gone.has(ids[i + 2])):
				for k in 3:
					idx.append(base + ids[i + k])

## A block with chamfered long edges between two profiles, flat faces. `sides` 4 = box, 8 = tower.
func _prism(xf: Transform3D, r0: Vector2, r1: Vector2, h: float, sides: int, c: Color, bind: int) -> void:
	var ring0: Array = []
	var ring1: Array = []
	for i in sides:
		var a := TAU * (i + 0.5) / sides
		var d := Vector2(cos(a), sin(a)) / cos(PI / sides)
		ring0.append(Vector3(d.x * r0.x, 0, d.y * r0.y))
		ring1.append(Vector3(d.x * r1.x, h, d.y * r1.y))
	for i in sides:
		var j := (i + 1) % sides
		_quad(xf, ring0[j], ring0[i], ring1[i], ring1[j], c, bind)
	for i in range(1, sides - 1):
		_tri(xf, ring1[0], ring1[i + 1], ring1[i], c.lightened(0.08), bind)
		_tri(xf, ring0[0], ring0[i], ring0[i + 1], c.darkened(0.2), bind)

func _quad(xf: Transform3D, a: Vector3, b: Vector3, c2: Vector3, d: Vector3, c: Color, bind: int) -> void:
	_tri(xf, a, b, c2, c, bind)
	_tri(xf, a, c2, d, c, bind)

func _tri(xf: Transform3D, a: Vector3, b: Vector3, c2: Vector3, c: Color, bind: int) -> void:
	a = xf * a; b = xf * b; c2 = xf * c2
	var nn := (b - a).cross(c2 - a).normalized()   # corners given counter-clockwise seen from outside
	for p in [a, c2, b]:                            # Godot's front faces are clockwise
		v.append(p); n.append(nn); col.append(c); idx.append(v.size() - 1)
		for k in 4:
			bones.append(bind)
			weights.append(1.0 if k == 0 else 0.0)

func _box(centre: Vector3, size: Vector3, c: Color, bind: int) -> void:
	var xf := Transform3D(Basis(), centre - Vector3(0, size.y * 0.5, 0))
	_prism(xf, Vector2(size.x, size.z) * 0.5, Vector2(size.x, size.z) * 0.5, size.y, 4, c, bind)


# ---------- shapes ----------
# Places are in the figure's own space at rest (`sp` moves and scales what comes next: a crown made for one head fits another).
# A `bind` is the number of a bone in the skin; where a list is taken, one for each point, and the skin bends between them.

var sp := Transform3D()
## Wear and tear of the whole figure, 0..1 (rust, scratches, dirt: the shader's), and a shade warmer (+) or colder (-).
var worn := 0.0
var shade := 0.0

func _corner(p: Vector3, nrm: Vector3, c: Color, b0: int, b1: int = 0, w1: float = 0.0) -> void:
	v.append(sp * p)
	n.append((sp.basis * nrm).normalized())
	col.append(c)
	bones.append(b0); bones.append(b1); bones.append(0); bones.append(0)
	weights.append(1.0 - w1); weights.append(w1); weights.append(0.0); weights.append(0.0)

## A sheet of corners `g[row][k]`; rows go up, k goes to the right seen from outside. `closed`: the last of a row is the first.
## `c`: a Color, or func(row share, k share) -> Color. `bd`: func(row) -> [bone, bone, weight of the second].
func _sheet(g: Array, c, bd: Callable, closed: bool, both: bool = false) -> void:
	var rows := g.size()
	var per: int = g[0].size()
	var nn: Array = []
	for r in rows:
		var line := PackedVector3Array()
		line.resize(per)
		nn.append(line)
	for r in rows - 1:
		for k in per - 1:
			var f: Vector3 = (g[r][k + 1] - g[r][k]).cross(g[r + 1][k + 1] - g[r][k]) + (g[r + 1][k + 1] - g[r][k]).cross(g[r + 1][k] - g[r][k])
			for at in [[r, k], [r, k + 1], [r + 1, k], [r + 1, k + 1]]:
				nn[at[0]][at[1]] += f
	for r in rows:
		if closed:
			nn[r][0] += nn[r][per - 1]
			nn[r][per - 1] = nn[r][0]
		if g[r][0].distance_to(g[r][per / 2]) < 0.00001:          # a pole: one normal
			var sum := Vector3.ZERO
			for k in per:
				sum += nn[r][k]
			for k in per:
				nn[r][k] = sum
	for pass_no in (2 if both else 1):
		var base := v.size()
		var s := 1.0 if pass_no == 0 else -1.0
		for r in rows:
			var b: Array = bd.call(r)
			for k in per:
				var q: Color = c if c is Color else c.call(float(r) / (rows - 1), float(k) / (per - 1))
				_corner(g[r][k], nn[r][k] * s if nn[r][k].length() > 0.0 else Vector3.UP * s, q if pass_no == 0 else Color(q.darkened(0.25), q.a), b[0], b[1], b[2])
		for r in rows - 1:
			for k in per - 1:
				var p00 := base + r * per + k
				var quad := [p00, p00 + per + 1, p00 + 1, p00, p00 + per, p00 + per + 1]      # clockwise from outside
				if pass_no == 1:
					quad.reverse()
				for i in quad:
					idx.append(i)

func _one(b: int) -> Callable:
	return func(_r): return [b, 0, 0.0]

func _ball(centre: Vector3, r: Vector3, c, bind: int, turn: Basis = Basis(), around: int = 12, up: int = 7) -> void:
	var g: Array = []
	for i in up + 1:
		var a := lerpf(-PI * 0.5, PI * 0.5, float(i) / up)
		var line := PackedVector3Array()
		for k in around + 1:
			var t := TAU * k / around
			line.append(centre + turn * (Vector3(sin(t) * cos(a), sin(a), cos(t) * cos(a)) * r))
		g.append(line)
	_sheet(g, c, _one(bind), true)

## A turned shape round the y axis: `prof` = [Vector2(radius, height), ...] from below to above; the same point twice = a sharp edge.
## o: at (Transform3D), deep (z against x), seg, arc [from, to] in degrees (0 = the front, 90 = its left), both (a thin sheet seen
## from inside too), folds [how many, how deep, fading upwards], binds (one for each point of `prof`)
func _lathe(prof: Array, c, bind, o: Dictionary = {}) -> void:
	var at: Transform3D = o.get("at", Transform3D())
	var deep: float = o.get("deep", 1.0)
	var seg: int = o.get("seg", 16)
	var arc: Array = o.get("arc", [-180.0, 180.0])
	var folds: Array = o.get("folds", [0, 0.0])
	var g: Array = []
	for i in prof.size():
		var line := PackedVector3Array()
		var low := 1.0 - float(i) / maxf(prof.size() - 1, 1.0)
		for k in seg + 1:
			var a := deg_to_rad(lerpf(arc[0], arc[1], float(k) / seg))
			var r: float = prof[i].x * (1.0 + float(folds[1]) * low * cos(a * float(folds[0])))
			line.append(at * Vector3(sin(a) * r, prof[i].y, cos(a) * r * deep))
		g.append(line)
	var bd: Callable = _one(bind) if bind is int else func(r): return [bind[r], 0, 0.0]
	_sheet(g, c, bd, absf(arc[1] - arc[0]) > 359.0, o.get("both", false))

static func _spline(pts: Array, t: float) -> Vector3:
	var last := pts.size() - 1
	var i := clampi(int(t), 0, last - 1)
	var u := t - i
	var a: Vector3 = pts[maxi(i - 1, 0)]
	var d: Vector3 = pts[mini(i + 2, last)]
	return (pts[i] as Vector3).cubic_interpolate(pts[i + 1], a, d, u)

## A tube along points, each with its radius (0 = a tip). o: sides, steps (rings between two points, 0 = straight pieces),
## flat (thickness against width) with up (the direction it is thin in), open (no caps)
## `bind`: a bone or one for each point. `c`: a Color, one for each point, or func(along, round) -> Color (round 0.5 = up side).
func _tube(pts: Array, radii: Array, c, bind, o: Dictionary = {}) -> void:
	var sides: int = o.get("sides", 8)
	var steps: int = maxi(o.get("steps", 3), 1)
	var flat: float = o.get("flat", 1.0)
	var rows := (pts.size() - 1) * steps + 1
	var mids: Array = []
	for r in rows:
		mids.append(_spline(pts, float(r) / steps) if steps > 1 else pts[r])
	var g: Array = []
	var tan0: Vector3 = ((mids[1] as Vector3) - mids[0]).normalized()
	var upv: Vector3 = o.get("up", Vector3.UP if absf(tan0.y) < 0.9 else Vector3.BACK)
	var fixed: bool = o.has("up")
	for r in rows:
		var tn: Vector3 = ((mids[mini(r + 1, rows - 1)] as Vector3) - mids[maxi(r - 1, 0)]).normalized()
		var side := tn.cross(upv).normalized()
		var top := side.cross(tn).normalized()
		if not fixed:
			upv = top
		var t := float(r) / steps
		var i := mini(int(t), pts.size() - 2)
		var rad: float = lerpf(radii[i], radii[i + 1], t - i)
		var line := PackedVector3Array()
		for k in sides + 1:
			var a := -TAU * k / sides - PI * 0.5
			line.append((mids[r] as Vector3) + side * cos(a) * rad + top * sin(a) * rad * flat)
		g.append(line)
	if not o.get("open", false):                 # round off blunt ends with one more point
		for end in [0, rows - 1]:
			var line := PackedVector3Array()
			for k in sides + 1:
				line.append(mids[end])
			if end == 0:
				g.push_front(g[0].duplicate())
				g.push_front(line)
			else:
				g.append(g[-1].duplicate())
				g.append(line)
	var lead := 0 if o.get("open", false) else 2
	var spot := func(r: int) -> Array:            # the point before it, and how far to the next
		var t := clampf(float(r - lead) / steps, 0.0, pts.size() - 1.0)
		var i := mini(int(t), pts.size() - 2)
		return [i, t - i]
	var bd: Callable = _one(bind) if bind is int else func(r):
		var s: Array = spot.call(r)
		return [bind[s[0]], bind[s[0] + 1], s[1]]
	var total := g.size() - 1
	var paint = c
	if c is Array:
		paint = func(a, _b):
			var s: Array = spot.call(int(round(a * total)))
			var q: Color = c[s[0]]
			var w: Color = c[s[0] + 1]
			return Color(q.lerp(w, s[1]), q.a if s[1] < 0.5 else w.a)
	_sheet(g, paint, bd, true)

## A spike: base, tip, radius at the base.
func _spike(a: Vector3, b: Vector3, r: float, c, bind: int, sides: int = 7) -> void:
	_tube([a, b], [r, 0.0], c, bind, {"sides": sides, "steps": 1})

## A ring lying round the y axis (a belt, a band, a roll of fur): radius, height, thickness, flat = its height against its thickness.
func _hoop(r: float, y: float, thick: float, c, bind: int, o: Dictionary = {}) -> void:
	var prof: Array = []
	var tall: float = o.get("tall", 1.0)
	for i in 9:
		var a := -PI * 0.5 + TAU * i / 8.0
		prof.append(Vector2(r + cos(a) * thick, y + sin(a) * thick * tall))
	_lathe(prof, c, bind, o)

## A flat panel with thickness, standing on its lower edge: xf = its foot, size (wide, tall, thick).
func _panel(xf: Transform3D, size: Vector3, c: Color, bind: int, taper: float = 1.0) -> void:
	_prism_in(xf, Vector2(size.x, size.z) * 0.5, Vector2(size.x * taper, size.z) * 0.5, size.y, c, bind)

func _prism_in(xf: Transform3D, r0: Vector2, r1: Vector2, h: float, c: Color, bind: int) -> void:
	_prism(sp * xf, r0, r1, h, 4, c, bind)

func _block(centre: Vector3, size: Vector3, c: Color, bind: int, turn: Basis = Basis()) -> void:
	_panel(Transform3D(turn, centre) * Transform3D(Basis(), Vector3(0, -size.y * 0.5, 0)), size, c, bind)

## Digits on a shirt (3 x 5 little blocks each), facing away from the middle: xf = the middle of the number, +z out.
const ROWS := {"0": [7, 5, 5, 5, 7], "1": [2, 6, 2, 2, 7], "2": [7, 1, 7, 4, 7], "3": [7, 1, 7, 1, 7], "4": [5, 5, 7, 1, 1], "5": [7, 4, 7, 1, 7],
	"6": [7, 4, 7, 5, 7], "7": [7, 1, 1, 1, 1], "8": [7, 5, 7, 5, 7], "9": [7, 5, 7, 1, 7]}
func _number(text: String, xf: Transform3D, px: float, c: Color, bind: int) -> void:
	var x0 := -(text.length() * 4 - 1) * 0.5 * px
	for i in text.length():
		for r in 5:
			for k in 3:
				if int(ROWS[text[i]][r]) & (4 >> k):
					_panel(xf * Transform3D(Basis(), Vector3(x0 + (i * 4 + k + 0.5) * px, (1.5 - r) * px, 0)), Vector3(px * 1.02, px * 1.02, 0.03), c, bind)

# ---------- pieces of library models ----------

var _files := {}
func _open(path: String) -> Node:
	if not _files.has(path):
		_files[path] = _load(path)
	return _files[path]

## One mesh of an adventurer (KayKit) on the bones `b`.
func _part(model: String, part: String, b: Dictionary, tint: Callable = Callable(), warp: Callable = Callable()) -> void:
	var sc := _open(KAY + "Characters/gltf/" + model + ".glb")
	var skel: Skeleton3D = sc.find_children("*", "Skeleton3D", true, false)[0]
	for mi: MeshInstance3D in sc.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name).get_slice("_", 1) != part:
			continue
		var remap := {}
		var mine := _binds(mi.skin, skel)
		for k in mine:
			remap[mine[k]] = b[k]
		_add(mi.mesh, Transform3D(), -1, remap, tint, warp)

func _parts(model: String, names: Array, b: Dictionary, tint: Callable = Callable()) -> void:
	for p in names:
		_part(model, p, b, tint)

## A weapon or shield of the adventurers, hung on a bone. `grip` = moved in the hand first.
func _gear(file: String, bone: String, b: Dictionary, grip: Transform3D = Transform3D(), tint: Callable = Callable()) -> void:
	var sc := _open(KAY + "Assets/gltf/" + file + ".gltf")
	for mi: MeshInstance3D in sc.find_children("*", "MeshInstance3D", true, false):
		_add(mi.mesh, hold[bone] * grip * _global(mi), b[bone], {}, tint)

## bone -> where it is at rest (the skeleton being dressed)
var hold := {}

## The corners of a model's skin that hang on one bone (a skull, without its neck), moved by `xf` and hung on `bind`.
## `keep`: func(centre of the triangle, its colour) -> bool, to take a part only.
func _graft(path: String, bone: String, xf: Transform3D, bind: int, tint: Callable) -> void:
	var sc := _open(path)
	var skel: Skeleton3D = sc.find_children("*", "Skeleton3D", true, false)[0]
	for mi: MeshInstance3D in sc.find_children("*", "MeshInstance3D", true, false):
		if mi.skin == null:
			continue
		var want: int = _binds(mi.skin, skel).get(bone, -1)
		_add(mi.mesh, xf, bind, {}, tint, Callable(), func(i, bs, ws, per, _c, _p):
			var w := 0.0
			for k in per:
				if bs[i * per + k] == want:
					w += ws[i * per + k]
			return w > 0.5)


## Corners no triangle uses (left out by `keep`) go.
func _tidy() -> void:
	var new := PackedInt32Array()
	new.resize(v.size())
	new.fill(-1)
	var count := 0
	for i in idx:
		if new[i] < 0:
			new[i] = count
			count += 1
	if count == v.size():
		return
	var v1 := PackedVector3Array(); var n1 := PackedVector3Array(); var c1 := PackedColorArray()
	var b1 := PackedInt32Array(); var w1 := PackedFloat32Array()
	v1.resize(count); n1.resize(count); c1.resize(count); b1.resize(count * 4); w1.resize(count * 4)
	for i in v.size():
		var j := new[i]
		if j >= 0:
			v1[j] = v[i]; n1[j] = n[i]; c1[j] = col[i]
			for k in 4:
				b1[j * 4 + k] = bones[i * 4 + k]
				w1[j * 4 + k] = weights[i * 4 + k]
	for i in idx.size():
		idx[i] = new[idx[i]]
	v = v1; n = n1; col = c1; bones = b1; weights = w1

func _finish(skel: Skeleton3D, skin: Skin, name: String, root_xf: Transform3D) -> void:
	_tidy()
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_BONES] = bones
	a[Mesh.ARRAY_WEIGHTS] = weights
	a[Mesh.ARRAY_INDEX] = idx
	# every figure has the same kinds of corner data (one shader build for all): uv = where the corner is, uv2 = wear, shade
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	uv.resize(v.size())
	uv2.resize(v.size())
	if worn > 0.0 or shade != 0.0:
		for i in v.size():
			uv[i] = Vector2(v[i].x + v[i].z * 0.73, v[i].y + v[i].z * 0.21)
			uv2[i] = Vector2(worn, shade)
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var root := Node3D.new()
	root.name = name
	var sk: Skeleton3D = skel.duplicate()
	for c in sk.get_children():
		sk.remove_child(c)
		c.free()
	sk.name = "Skeleton3D"
	sk.transform = root_xf
	root.add_child(sk)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = m
	mi.skin = skin
	sk.add_child(mi)
	mi.skeleton = NodePath("..")
	sk.owner = root
	mi.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	var err := ResourceSaver.save(ps, out + name + ".scn", ResourceSaver.FLAG_COMPRESS)
	print("%s.scn err=%d  %d corners, %d triangles, bounds %s" % [name, err, v.size(), idx.size() / 3, m.get_aabb()])

## bind number -> name, and name -> bind number
func _binds(skin: Skin, skel: Skeleton3D) -> Dictionary:
	var d := {}
	for i in skin.get_bind_count():
		var nm := String(skin.get_bind_name(i))
		if nm == "":
			nm = skel.get_bone_name(skin.get_bind_bone(i))
		d[nm] = i
	return d

func _put(lib_out: AnimationLibrary, key: String, ap: AnimationPlayer, name: String, loops: bool) -> void:
	var a: Animation = null
	for nm in ap.get_animation_list():
		if String(nm) == name or String(nm).ends_with("|" + name):
			a = ap.get_animation(nm).duplicate(true)
			break
	if a == null:
		push_error("no animation " + name)
		return
	for i in range(a.get_track_count() - 1, -1, -1):
		var bone := String(a.track_get_path(i).get_concatenated_subnames())
		if a.track_get_type(i) == Animation.TYPE_SCALE_3D or bone == "":
			a.remove_track(i)
		else:
			a.track_set_path(i, NodePath("Skeleton3D:" + bone))
	a.loop_mode = Animation.LOOP_LINEAR if loops else Animation.LOOP_NONE
	lib_out.add_animation(key, a)

## The second at which the right hand moves fastest: that is when the blow lands.
## `middle`: another maker's skeleton (its axes are not ours): look only at the middle of the clip, wherever the hand is.
func _blow(skel: Skeleton3D, a: Animation, bone: String, middle: bool = false) -> float:
	var best := 0.0
	var at := a.length * 0.5
	var last := Vector3.INF
	var t := 0.0
	while t < a.length:
		var xf := Transform3D()
		var b := skel.find_bone(bone)
		while b >= 0:
			var rest := skel.get_bone_rest(b)
			var p := rest.origin
			var q := rest.basis.get_rotation_quaternion()
			var path := NodePath("Skeleton3D:" + skel.get_bone_name(b))
			var tp := a.find_track(path, Animation.TYPE_POSITION_3D)
			var tr := a.find_track(path, Animation.TYPE_ROTATION_3D)
			if tp >= 0:
				p = a.position_track_interpolate(tp, t)
			if tr >= 0:
				q = a.rotation_track_interpolate(tr, t)
			xf = Transform3D(Basis(q), p) * xf
			b = skel.get_bone_parent(b)
		if last != Vector3.INF:
			var speed := (xf.origin - last).length()
			if speed > best and ((middle and t > a.length * 0.2 and t < a.length * 0.8) or (not middle and xf.origin.z > -0.2)):
				best = speed
				at = t
		last = xf.origin
		t += 1.0 / 60.0
	return snappedf(at, 0.01)
