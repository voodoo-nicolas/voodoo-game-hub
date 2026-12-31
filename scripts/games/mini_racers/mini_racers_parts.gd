extends RefCounted

## Mini Racers: hands out the sculpted shapes as meshes. Two files, one format (tools/mini_racers_models.py):
##   games/mini_racers/models/parts.bin   cars, driver, animals, doll, teddy, duck, gnome, shoe, tomato
##   games/mini_racers/props.bin          everything that stands about in the house (tools/mini_racers_props.py)
## A shape is read the first time something asks for it, so a course only pays for what stands on it.
## Vertex colour alpha = how the surface takes light, read by the shader in mini_racers_looks.gd:
## 1 matt · 0.67 satin · 0.38 glossy · 0.19 metal · 0.03 glows.

const FILES := ["res://games/mini_racers/models/parts.bin", "res://games/mini_racers/props.bin"]
const MATT := 1.0
const SATIN := 0.67
const GLOSS := 0.38
const METAL := 0.19
const LIGHT := 0.03
## Finish of the slots of parts.bin: MAIN SECOND SEAT SHIRT CAP SKIN INK CHROME LAMP TAIL AMBER A B C D E
const CAR := [GLOSS, GLOSS, SATIN, MATT, MATT, MATT, SATIN, METAL, LIGHT, GLOSS, GLOSS, MATT, MATT, GLOSS, MATT, MATT]
const FUR := [MATT, MATT, MATT, MATT, MATT, MATT, GLOSS, METAL, LIGHT, GLOSS, GLOSS, MATT, MATT, GLOSS, MATT, MATT]
const SHELL := [GLOSS, GLOSS, MATT, MATT, MATT, MATT, GLOSS, METAL, LIGHT, GLOSS, GLOSS, GLOSS, GLOSS, GLOSS, GLOSS, SATIN]
const TOY := [SATIN, SATIN, SATIN, SATIN, SATIN, SATIN, GLOSS, METAL, LIGHT, SATIN, GLOSS, SATIN, SATIN, GLOSS, SATIN, SATIN]

static var _where := {}      # name -> [file bytes index, header entry, corners at, indices at]
static var _bytes: Array = []
static var _raw := {}        # name -> [corners, normals, slots, indices]
static var _kept := {}       # mesh key -> ArrayMesh

static func _open() -> void:
	for f in FILES.size():
		var b := FileAccess.get_file_as_bytes(FILES[f])
		_bytes.append(b)
		if b.size() < 8 or b.slice(0, 4).get_string_from_ascii() != "MRCP":
			push_error("Mini Racers: %s is missing" % FILES[f])
			continue
		var len_ := b.decode_u32(4)
		var head: Dictionary = JSON.parse_string(b.slice(8, 8 + len_).get_string_from_utf8())
		var corners := 0
		for k in head:
			corners += int(head[k][1])
		var at := 8 + len_
		for k in head:
			var h: Array = head[k]
			_where[k] = [f, h, at + int(h[0]) * 10, at + corners * 10 + int(h[2]) * 4]

static func has(name: String) -> bool:
	if _bytes.is_empty():
		_open()
	return _where.has(name)

static func raw(name: String) -> Array:
	if _raw.has(name):
		return _raw[name]
	if not has(name):
		return []
	var w: Array = _where[name]
	var b: PackedByteArray = _bytes[w[0]]
	var h: Array = w[1]
	var n := int(h[1])
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var sl := PackedByteArray()
	v.resize(n)
	nn.resize(n)
	sl.resize(n)
	var q: int = w[2]
	var k := float(h[4])
	for i in n:
		v[i] = Vector3(b.decode_s16(q), b.decode_s16(q + 2), b.decode_s16(q + 4)) * k
		nn[i] = Vector3(b.decode_s8(q + 6), b.decode_s8(q + 7), b.decode_s8(q + 8)) / 127.0
		sl[i] = b.decode_u8(q + 9)
		q += 10
	var idx: PackedInt32Array = b.slice(w[3], w[3] + int(h[3]) * 4).to_int32_array()
	_raw[name] = [v, nn, sl, idx]
	return _raw[name]

## The colours of a shape: its own, with those in `cols` (slot -> Color) painted over, finish in the alpha.
static func palette(name: String, cols: Dictionary = {}, finish: Array = []) -> PackedColorArray:
	var out := PackedColorArray()
	var own: Array = _where[name][1][5] if has(name) else []
	for i in 16:
		var c := Color(str(own[i])) if i < own.size() else Color.MAGENTA
		if cols.has(i):
			c = cols[i]
			c.a = 1.0
		if not finish.is_empty():
			c.a = finish[i]
		out.append(c)
	return out

## Adds a shape as one more surface.
static func add(mesh: ArrayMesh, name: String, pal: PackedColorArray, xf: Transform3D = Transform3D.IDENTITY) -> void:
	var p := raw(name)
	if p.is_empty():
		return
	var sl: PackedByteArray = p[2]
	var c := PackedColorArray()
	c.resize(sl.size())
	for i in sl.size():
		c[i] = pal[sl[i]]
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = p[0] if xf == Transform3D.IDENTITY else xf * (p[0] as PackedVector3Array)
	arr[Mesh.ARRAY_NORMAL] = p[1] if xf == Transform3D.IDENTITY else Transform3D(xf.basis.orthonormalized(), Vector3.ZERO) * (p[1] as PackedVector3Array)
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = p[3]
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)

## A shape as a mesh, made once per look.
static func mesh(name: String, cols: Dictionary = {}, finish: Array = []) -> ArrayMesh:
	var key := name + ("" if cols.is_empty() else str(cols)) + ("" if finish.is_empty() else str(finish[0]) + str(finish[11]))
	if _kept.has(key):
		return _kept[key]
	if _kept.size() > 260:
		_kept.clear()
	var m := ArrayMesh.new()
	add(m, name, palette(name, cols, finish))
	_kept[key] = m
	return m
