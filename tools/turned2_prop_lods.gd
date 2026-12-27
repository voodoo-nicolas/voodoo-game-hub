extends SceneTree

## Turned (3D): gives every prop in games/turned2/props.bin its two simpler versions for further off (turned2_mesh.gd NEAR1, NEAR2),
## with Godot's own simplifier. Run it after tools/turned2_props.py:
##   godot --headless --path . --script res://tools/turned2_prop_lods.gd
## The header entry of a prop then has l1 and l2: [where its indices start, how many].

const Build = preload("res://scripts/games/turned2/turned2_mesh.gd")

func _initialize() -> void:
	var f := FileAccess.open(Build.PROPS, FileAccess.READ)
	var n := f.get_32()
	var raw := f.get_buffer(f.get_length() - 4).decompress(n, FileAccess.COMPRESSION_DEFLATE)
	f.close()
	var hl := raw.decode_u32(0)
	var head: Dictionary = JSON.parse_string(raw.slice(4, 4 + hl).get_string_from_utf8())
	var body := raw.slice(4 + hl)
	var end := 0
	for k in head:                                       # (a second run starts from the props alone)
		head[k].erase("l1")
		head[k].erase("l2")
		end = maxi(end, int(head[k].at) + int(head[k].v) * 56 + int(head[k].i) * 4)
	body.resize(end)
	var sum := [0, 0, 0]
	for k in head:
		var h: Dictionary = head[k]
		var nv := int(h.v)
		var a := body.slice(int(h.at), int(h.at) + nv * 56).to_float32_array()
		var ix := body.slice(int(h.at) + nv * 56, int(h.at) + nv * 56 + int(h.i) * 4).to_int32_array()
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = _v3(a, 0, nv)
		arr[Mesh.ARRAY_NORMAL] = _v3(a, nv * 3, nv)
		arr[Mesh.ARRAY_INDEX] = ix
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
		im.generate_lods(60.0, 60.0, [])
		var best := [ix, ix]
		for l in im.get_surface_lod_count(0):
			for q in 2:
				if im.get_surface_lod_size(0, l) <= [Build.NEAR1, Build.NEAR2][q] * 1.6:
					best[q] = im.get_surface_lod_indices(0, l)
		sum[0] += ix.size() / 3
		for q in 2:
			sum[q + 1] += (best[q] as PackedInt32Array).size() / 3
			if (best[q] as PackedInt32Array).size() < ix.size():
				h["l%d" % (q + 1)] = [body.size(), (best[q] as PackedInt32Array).size()]
				body.append_array((best[q] as PackedInt32Array).to_byte_array())
		print("%s: %d, %d, %d triangles" % [k, ix.size() / 3, best[0].size() / 3, best[1].size() / 3])
	var js := JSON.stringify(head).to_utf8_buffer()
	while js.size() % 4 != 0:
		js.append(32)
	var out := PackedByteArray()
	out.resize(4)
	out.encode_u32(0, js.size())
	out.append_array(js)
	out.append_array(body)
	f = FileAccess.open(Build.PROPS, FileAccess.WRITE)
	f.store_32(out.size())
	f.store_buffer(out.compress(FileAccess.COMPRESSION_DEFLATE))
	f.close()
	print("props: ", sum, " triangles in all, ", out.size() / 1024, " KB open")
	quit()

func _v3(a: PackedFloat32Array, from: int, n: int) -> PackedVector3Array:
	var o := PackedVector3Array()
	for i in n:
		o.append(Vector3(a[from + i * 3], a[from + i * 3 + 1], a[from + i * 3 + 2]))
	return o
