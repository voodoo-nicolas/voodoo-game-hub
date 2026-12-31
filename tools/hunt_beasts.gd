extends SceneTree

## The Hunt: packs the animals tools/hunt_beasts.py sculpted into the game's files.
##   godot --headless --path . --script res://tools/hunt_beasts.gd -- <work folder> [ids...]
## games/sniper_hold/beasts/<id>.res = one ArrayMesh: surface 0 the hide (with two coarser levels), surface 1 the bones.
## games/sniper_hold/beasts/organs.res = heart, lung, liver, stomach, guts, kidney, brain, in that order.
## games/sniper_hold/beasts/beasts.json = joints, hit shapes, organs (one entry an animal).
## UV = the resting x, y in shoulder heights; UV2 = resting z and where the coat's pattern goes.

const OUT := "res://games/sniper_hold/beasts/"
const HIDE := 5600              # triangles of a hide, near
const BONE := 4200
const ORGANS := ["heart", "lung", "liver", "stomach", "guts", "kidney", "brain"]

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var dir: String = a[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var ids: Array = Array(a.slice(1))
	var all := ids.is_empty()
	if all:
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".bin") and not f.begins_with("_"):
				ids.append(f.get_basename())
	ids.sort()
	var info := {}
	if FileAccess.file_exists(OUT + "beasts.json"):
		info = JSON.parse_string(FileAccess.get_file_as_string(OUT + "beasts.json"))
	var total := 0
	for id in ids:
		var f := FileAccess.open(dir + "/" + id + ".bin", FileAccess.READ)
		var hide := _read(f)
		var extra := _read(f)
		var bones := _read(f)
		var m := ArrayMesh.new()
		var near := _shrink(hide, HIDE)
		_surface(m, _join(near, extra), "hide", true)
		_surface(m, _shrink(bones, BONE), "bone", false)
		ResourceSaver.save(m, OUT + id + ".res", ResourceSaver.FLAG_COMPRESS)
		info[id] = JSON.parse_string(FileAccess.get_file_as_string(dir + "/" + id + ".json"))
		var n := FileAccess.get_file_as_bytes(OUT + id + ".res").size()
		total += n
		print("SHOT %s hide %d tri, bones %d, %d kB" % [id, m.surface_get_array_index_len(0) / 3, m.surface_get_array_index_len(1) / 3, n / 1024])
	if FileAccess.file_exists(dir + "/_organs.bin"):
		var f := FileAccess.open(dir + "/_organs.bin", FileAccess.READ)
		var m := ArrayMesh.new()
		for o in ORGANS:
			var s := _shrink(_read(f), 1500)
			s[Mesh.ARRAY_BONES] = null
			s[Mesh.ARRAY_WEIGHTS] = null
			_surface(m, s, o, false)
		ResourceSaver.save(m, OUT + "organs.res", ResourceSaver.FLAG_COMPRESS)
	var w := FileAccess.open(OUT + "beasts.json", FileAccess.WRITE)
	w.store_string(JSON.stringify(info, "", true, false))
	w.close()
	print("SHOT total %d kB" % (total / 1024))
	quit()

func _read(f: FileAccess) -> Array:
	var nv := f.get_32()
	var nt := f.get_32()
	var s := []
	s.resize(Mesh.ARRAY_MAX)
	s[Mesh.ARRAY_VERTEX] = f.get_buffer(nv * 12).to_vector3_array()
	s[Mesh.ARRAY_NORMAL] = f.get_buffer(nv * 12).to_vector3_array()
	var cb := f.get_buffer(nv * 4)
	var col := PackedColorArray()
	col.resize(nv)
	for i in nv:
		col[i] = Color8(cb[i * 4], cb[i * 4 + 1], cb[i * 4 + 2], cb[i * 4 + 3])
	s[Mesh.ARRAY_COLOR] = col
	var uv4 := f.get_buffer(nv * 16).to_float32_array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	uv.resize(nv)
	uv2.resize(nv)
	for i in nv:
		uv[i] = Vector2(uv4[i * 4], uv4[i * 4 + 1])
		uv2[i] = Vector2(uv4[i * 4 + 2], uv4[i * 4 + 3])
	s[Mesh.ARRAY_TEX_UV] = uv
	s[Mesh.ARRAY_TEX_UV2] = uv2
	var bb := f.get_buffer(nv * 4)
	var bn := PackedInt32Array()
	bn.resize(nv * 4)
	for i in nv * 4:
		bn[i] = bb[i]
	s[Mesh.ARRAY_BONES] = bn
	s[Mesh.ARRAY_WEIGHTS] = f.get_buffer(nv * 16).to_float32_array()
	var idx := f.get_buffer(nt * 12).to_int32_array()
	for i in nt:                      # Godot's front faces run clockwise
		var t := idx[i * 3 + 1]
		idx[i * 3 + 1] = idx[i * 3 + 2]
		idx[i * 3 + 2] = t
	s[Mesh.ARRAY_INDEX] = idx
	return s

func _lod(s: Array, tris: int) -> PackedInt32Array:
	var st := SurfaceTool.new()
	var plain := []
	plain.resize(Mesh.ARRAY_MAX)
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_INDEX]:
		plain[k] = s[k]
	st.create_from_arrays(plain)
	return st.generate_lod(10.0, tris * 3)

## Fewer triangles, and only the corners they use.
func _shrink(s: Array, tris: int) -> Array:
	var idx: PackedInt32Array = s[Mesh.ARRAY_INDEX]
	if idx.size() / 3 > tris:
		var l := _lod(s, tris)
		if l.size() >= 3:
			idx = l
	return _used(s, idx)

func _used(s: Array, idx: PackedInt32Array) -> Array:
	var to := {}
	var from := PackedInt32Array()
	var ni := PackedInt32Array()
	ni.resize(idx.size())
	for i in idx.size():
		var v := idx[i]
		if not to.has(v):
			to[v] = from.size()
			from.append(v)
		ni[i] = to[v]
	var o := []
	o.resize(Mesh.ARRAY_MAX)
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		var a = s[k].duplicate()
		a.resize(from.size())
		for i in from.size():
			a[i] = s[k][from[i]]
		o[k] = a
	var bn := PackedInt32Array()
	var w := PackedFloat32Array()
	for v in from:
		for j in 4:
			bn.append(s[Mesh.ARRAY_BONES][v * 4 + j])
			w.append(s[Mesh.ARRAY_WEIGHTS][v * 4 + j])
	o[Mesh.ARRAY_BONES] = bn
	o[Mesh.ARRAY_WEIGHTS] = w
	o[Mesh.ARRAY_INDEX] = ni
	return o

func _join(a: Array, b: Array) -> Array:
	var o := []
	o.resize(Mesh.ARRAY_MAX)
	var n: int = a[Mesh.ARRAY_VERTEX].size()
	for k in Mesh.ARRAY_MAX:
		if a[k] == null:
			continue
		if k == Mesh.ARRAY_INDEX:
			var i: PackedInt32Array = a[k].duplicate()
			for v in b[k]:
				i.append(v + n)
			o[k] = i
		else:
			var j = a[k].duplicate()
			j.append_array(b[k])
			o[k] = j
	return o

func _surface(m: ArrayMesh, s: Array, name: String, levels: bool) -> void:
	var lods := {}
	if levels:
		var full: int = s[Mesh.ARRAY_INDEX].size() / 3
		var size := 0.0
		for v in s[Mesh.ARRAY_VERTEX]:
			size = maxf(size, v.y)
		for l in [[.35, .010], [.12, .030]]:
			var i := _lod(s, int(full * l[0]))
			if i.size() >= 3 and i.size() / 3 < full * .8:
				lods[size * l[1]] = i
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s, [], lods, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	m.surface_set_name(m.get_surface_count() - 1, name)
