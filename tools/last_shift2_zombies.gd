extends SceneTree

## Last Shift 3D: puts Mixamo's zombies on the bones our clips use (Quaternius' base characters).
##   godot --headless --path . --script res://tools/last_shift2_zombies.gd [-- <name> ...]
## D:/dev/3d/mixamo/<file>.fbx -> games/last_shift2/people/z_<name>.scn (mesh, skin, shrunk pictures in one file).
## NOT committed: Adobe lets Mixamo characters ship inside a game, not be handed out as files (.gitignore,
## PRIVATE_FILES in tools/hub.py). Without them last_shift2_view.gd uses the game's own people.
## Surfaces: "rot" (skin and clothes), "cut" (hair, rags: cut out by alpha), "eyes" (two small lit eyes).

const Anims := preload("res://tools/last_shift2_anims.gd")
const LIB := "D:/dev/3d/"
const OUT := "res://games/last_shift2/people/z_"
## name -> [file, most triangles, eye (x, y) in the file's metres; none: the file has eye bones]
## (Warzombie F Pedroso was tried and left out: a World War uniform with an eagle on the cap.)
const WHO := {"yaku": ["Yaku J Ignite", 9000, Vector2(0.0431, 1.9054)], "girl": ["Zombiegirl W Kurniawan", 9000, null], "cop": ["copzombie_l_actisdato", 11000, null],
	"parasite": ["Parasite L Starkie", 11000, null], "romero": ["Ch10_nonPBR", 12000, Vector2(0.0315, 1.6638)]}

var ue: Skeleton3D

func _init() -> void:
	var st := GLTFState.new()
	var doc := GLTFDocument.new()
	doc.append_from_file(LIB + Anims.LIBS[0], st)
	ue = _all(doc.generate_scene(st), "Skeleton3D")[0]
	var want := OS.get_cmdline_user_args()
	for k in WHO:
		if want.is_empty() or k in want:
			_bake(k, WHO[k])
	quit()

func _all(n: Node, cls: String) -> Array:
	return ([n] if n.is_class(cls) else []) + n.find_children("*", cls, true, false)

static func plain(b: String) -> String:
	var r := RegEx.create_from_string("^mixamorig\\d*[_:]?")
	return r.sub(b, "")

func _bake(id: String, spec: Array) -> void:
	var st := FBXState.new()
	var doc := FBXDocument.new()
	if doc.append_from_file(LIB + "mixamo/" + spec[0] + ".fbx", st) != OK:
		print("no ", spec[0])
		return
	var scene := doc.generate_scene(st)
	var ms: Skeleton3D = _all(scene, "Skeleton3D")[0]
	var by := {}
	for i in ms.get_bone_count():
		by[plain(ms.get_bone_name(i))] = i
	# our bone -> theirs
	var pairs := {}
	for m in Anims.MAP:
		if by.has(Anims.MAP[m]):
			pairs[ue.find_bone(m)] = by[Anims.MAP[m]]
	for f in Anims.FINGERS:
		for j in 3:
			for s in [["_l", "Left"], ["_r", "Right"]]:
				var a := ue.find_bone("%s_%02d%s" % [f, j + 1, s[0]])
				var t := "%sHand%s%d" % [s[1], Anims.FINGERS[f], j + 1]
				if a >= 0 and by.has(t):
					pairs[a] = by[t]
	var back := {}
	for u in pairs:
		back[pairs[u]] = u
	# the hips joints decide the size: then the feet stand where the clips put them
	var uth := ue.get_bone_global_rest(ue.find_bone("thigh_l")).origin
	var k: float = uth.y / ms.get_bone_global_rest(by.LeftUpLeg).origin.y
	var mid: Vector3 = (ms.get_bone_global_rest(by.LeftUpLeg).origin + ms.get_bone_global_rest(by.RightUpLeg).origin) * 0.5 * k
	var shift := Vector3(-mid.x, 0, uth.z - mid.z)
	# our bones, turned as ours are, standing where theirs stand
	var sk := Skeleton3D.new()
	sk.name = "Skeleton3D"
	var gl := {}
	for u in ue.get_bone_count():
		sk.add_bone(ue.get_bone_name(u))
		var par := ue.get_bone_parent(u)
		var ur := ue.get_bone_global_rest(u)
		var g := Transform3D(ur.basis.orthonormalized(), ur.origin)
		if pairs.has(u) and ue.get_bone_name(u) != "pelvis":
			g.origin = ms.get_bone_global_rest(pairs[u]).origin * k + shift
		elif par >= 0 and ue.get_bone_name(u) != "pelvis":
			g.origin = gl[par].origin + ur.origin - ue.get_bone_global_rest(par).origin
		gl[u] = g
		sk.set_bone_parent(u, par)
	var skin := Skin.new()
	for u in ue.get_bone_count():
		var par := ue.get_bone_parent(u)
		sk.set_bone_rest(u, (gl[par] as Transform3D).affine_inverse() * gl[u] if par >= 0 else gl[u])
		skin.add_named_bind(ue.get_bone_name(u), (gl[u] as Transform3D).affine_inverse())
	sk.reset_bone_poses()
	# every surface of the file, sorted by picture
	var groups := {}
	var total := 0
	for mi: MeshInstance3D in _all(scene, "MeshInstance3D"):
		var sn := mi.skin
		var to: Array[Transform3D] = []
		var bone_of: Array[int] = []
		for b in sn.get_bind_count():
			var i := sn.get_bind_bone(b)
			if i < 0:
				i = ms.find_bone(sn.get_bind_name(b))
			to.append(ms.get_bone_global_rest(i) * sn.get_bind_pose(b))
			while i >= 0 and not back.has(i):
				i = ms.get_bone_parent(i)
			bone_of.append(back[i] if i >= 0 else ue.find_bone("pelvis"))
		for s in mi.mesh.get_surface_count():
			var mt: BaseMaterial3D = mi.mesh.surface_get_material(s)
			var cut := mt.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
			var key := "%s %s" % [mt.albedo_texture.get_rid().get_id() if mt.albedo_texture else 0, cut]
			if not groups.has(key):
				groups[key] = {"cut": cut, "tex": mt.albedo_texture, "nrm": mt.normal_texture, "p": PackedVector3Array(), "n": PackedVector3Array(), "t": PackedFloat32Array(),
					"uv": PackedVector2Array(), "b": PackedInt32Array(), "w": PackedFloat32Array(), "i": PackedInt32Array()}
			var o: Dictionary = groups[key]
			var a: Array = mi.mesh.surface_get_arrays(s)
			var n0: int = o.p.size()
			var c: int = a[Mesh.ARRAY_VERTEX].size()
			var bw: int = a[Mesh.ARRAY_WEIGHTS].size() / c
			var has_t: bool = a[Mesh.ARRAY_TANGENT] != null and a[Mesh.ARRAY_TANGENT].size() == c * 4
			for v in c:
				var top := []
				for j in bw:
					var w: float = a[Mesh.ARRAY_WEIGHTS][v * bw + j]
					if w > 0.0:
						top.append([w, a[Mesh.ARRAY_BONES][v * bw + j]])
				top.sort_custom(func(x, y): return x[0] > y[0])
				top = top.slice(0, 4)
				var sum := 0.0
				for q in top:
					sum += q[0]
				var at := Vector3.ZERO
				var nn := Vector3.ZERO
				var ours := {}
				for q in top:
					var w: float = q[0] / sum
					at += to[q[1]] * (a[Mesh.ARRAY_VERTEX][v] as Vector3) * w
					nn += to[q[1]].basis * (a[Mesh.ARRAY_NORMAL][v] as Vector3) * w
					ours[bone_of[q[1]]] = float(ours.get(bone_of[q[1]], 0.0)) + w
				o.p.append(at * k + shift)
				o.n.append(nn.normalized())
				if has_t:
					for j in 4:
						o.t.append(a[Mesh.ARRAY_TANGENT][v * 4 + j])
				else:
					o.t.append_array(PackedFloat32Array([1, 0, 0, 1]))
				o.uv.append(a[Mesh.ARRAY_TEX_UV][v])
				var ks := ours.keys()
				for j in 4:
					o.b.append(ks[j] if j < ks.size() else 0)
					o.w.append(ours[ks[j]] if j < ks.size() else 0.0)
			for i in a[Mesh.ARRAY_INDEX]:
				o.i.append(n0 + i)
			total += a[Mesh.ARRAY_INDEX].size() / 3
	var im := ImporterMesh.new()
	var spots := _eyes(ms, by, spec, k, shift, groups)
	for key in groups:
		var o: Dictionary = groups[key]
		if total > spec[1]:
			_thin(o, float(spec[1]) / total)
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, _arrays(o), [], {}, _paint(o), "cut" if o.cut else "rot")
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, _arrays(_balls(spots)), [], {}, null, "eyes")
	im.generate_lods(25.0, 60.0, [])
	var out := Node3D.new()
	out.name = "Z" + id.capitalize()
	out.add_child(sk)
	sk.owner = out
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = im.get_mesh()
	body.skin = skin
	sk.add_child(body)
	body.owner = out
	body.skeleton = NodePath("..")
	var pk := PackedScene.new()
	pk.pack(out)
	var path := OUT + id + ".scn"
	var err := ResourceSaver.save(pk, path, ResourceSaver.FLAG_COMPRESS)
	var tris := []
	for s in body.mesh.get_surface_count():
		tris.append("%s %d" % [body.mesh.surface_get_name(s), body.mesh.surface_get_array_index_len(s) / 3])
	print(id, "  scale ", snappedf(k, 0.001), "  height ", snappedf(body.mesh.get_aabb().end.y, 0.01), "  ", tris, " of ", total, "  eyes ", spots, "  ", FileAccess.get_file_as_bytes(path).size() / 1024, " KB  error ", err)
	scene.free()

func _arrays(o: Dictionary) -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = o.p
	a[Mesh.ARRAY_NORMAL] = o.n
	a[Mesh.ARRAY_TANGENT] = o.t
	a[Mesh.ARRAY_TEX_UV] = o.uv
	a[Mesh.ARRAY_BONES] = o.b
	a[Mesh.ARRAY_WEIGHTS] = o.w
	a[Mesh.ARRAY_INDEX] = o.i
	return a

## Fewer triangles: the engine's own level-of-detail maker, and the level nearest to the share we want.
func _thin(o: Dictionary, share: float) -> void:
	var m := ImporterMesh.new()
	m.add_surface(Mesh.PRIMITIVE_TRIANGLES, _arrays(o))
	m.generate_lods(25.0, 60.0, [])
	var goal: float = o.i.size() * share
	var best: PackedInt32Array = o.i
	for l in m.get_surface_lod_count(0):
		var ix := m.get_surface_lod_indices(0, l)
		if absf(ix.size() - goal) < absf(best.size() - goal):
			best = ix
	# only the corners still used
	var a := m.get_surface_arrays(0)
	var new := {}
	var q := {"p": PackedVector3Array(), "n": PackedVector3Array(), "t": PackedFloat32Array(), "uv": PackedVector2Array(), "b": PackedInt32Array(), "w": PackedFloat32Array(), "i": PackedInt32Array()}
	for i in best:
		if not new.has(i):
			new[i] = q.p.size()
			q.p.append(a[Mesh.ARRAY_VERTEX][i])
			q.n.append(a[Mesh.ARRAY_NORMAL][i])
			q.uv.append(a[Mesh.ARRAY_TEX_UV][i])
			for j in 4:
				q.t.append(a[Mesh.ARRAY_TANGENT][i * 4 + j])
				q.b.append(a[Mesh.ARRAY_BONES][i * 4 + j])
				q.w.append(a[Mesh.ARRAY_WEIGHTS][i * 4 + j])
		q.i.append(new[i])
	o.merge(q, true)

func _shrunk(t: Texture2D, px: int, normal: bool) -> Texture2D:
	var img := t.get_image()
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	img.resize(px, px, Image.INTERPOLATE_LANCZOS)
	if normal:
		img.convert(Image.FORMAT_RGB8)
	img.generate_mipmaps()
	var c := PortableCompressedTexture2D.new()
	c.keep_compressed_buffer = true          # else the picture is not saved
	c.create_from_image(img, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY, normal, 0.86)
	return c

## Only carries the two pictures; last_shift2_person.gd puts its own shader on.
func _paint(o: Dictionary) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _shrunk(o.tex, 1024, false)
	if o.nrm:
		m.normal_texture = _shrunk(o.nrm, 512, true)
	return m

## Where the eyes are: the eye bones (or the spot given), on the front of the face.
func _eyes(ms: Skeleton3D, by: Dictionary, spec: Array, k: float, shift: Vector3, groups: Dictionary) -> Array:
	var out := []
	for s in [["LeftEye", 1.0], ["RightEye", -1.0]]:
		var c: Vector3
		if spec[2] != null:
			c = Vector3(spec[2].x * s[1], spec[2].y, 0)
		elif by.has(s[0]):
			c = ms.get_bone_global_rest(by[s[0]]).origin
		else:
			continue
		c = c * k + shift
		var z := -INF
		var rim := -INF              # the socket may be an open hole: then its rim says how deep
		for o in groups.values():
			if o.cut:
				continue
			for t in range(0, o.i.size(), 3):
				var a: Vector3 = o.p[o.i[t]]
				if absf(a.y - c.y) > 0.08 or absf(a.x - c.x) > 0.08:
					continue
				var h = Geometry3D.ray_intersects_triangle(Vector3(c.x, c.y, 2), Vector3(0, 0, -1), a, o.p[o.i[t + 1]], o.p[o.i[t + 2]])
				if h != null:
					z = maxf(z, h.z)
				if Vector2(a.x - c.x, a.y - c.y).length() < 0.02:
					rim = maxf(rim, a.z)
		if z < rim - 0.03:
			z = rim - 0.008
		if z > -INF:
			out.append(Vector3(c.x, c.y, z))
	return out

func _balls(spots: Array) -> Dictionary:
	var q := {"p": PackedVector3Array(), "n": PackedVector3Array(), "t": PackedFloat32Array(), "uv": PackedVector2Array(), "b": PackedInt32Array(), "w": PackedFloat32Array(), "i": PackedInt32Array()}
	var head := ue.find_bone("Head")
	for c in spots:
		var n0: int = q.p.size()
		for y in 5:
			for x in 9:
				var th := PI * y / 4.0
				var d := Vector3(sin(th) * cos(TAU * x / 8.0), cos(th), sin(th) * sin(TAU * x / 8.0))
				q.p.append((c as Vector3) + Vector3(0, 0, -0.004) + d * Vector3(0.0125, 0.0085, 0.0075))
				q.n.append(d)
				q.uv.append(Vector2(0.5, 0.5))
				q.t.append_array(PackedFloat32Array([1, 0, 0, 1]))
				q.b.append_array(PackedInt32Array([head, 0, 0, 0]))
				q.w.append_array(PackedFloat32Array([1, 0, 0, 0]))
		for y in 4:
			for x in 8:
				var a := n0 + y * 9 + x
				q.i.append_array(PackedInt32Array([a, a + 9, a + 1, a + 1, a + 9, a + 10]))
	return q
