extends Node2D
## Outdoor ground painter (2026-12-12 world pass). Turns a map's tile letters into two mask textures (one texel
## per tile) for shaders/ground.gdshader, which paints grass, dirt, sand, sea, marsh and rock per screen pixel
## with natural, wandering borders. The tile grid stays the truth for collision and footsteps (area.gd).
## Man-made tiles (boardwalk, houses, doors) and every sprite are still drawn by area.gd on top.

const SHADER_PATH := "res://games/hesperia/shaders/ground.gdshader"
const TERRAIN := "res://scripts/games/hesperia/terrain_gen.gd"   # shared terrain generator (synced kit copy)
const ART := "res://games/hesperia/art/%s.png"
const T := 16
## Height the land is pinned to under each drawn tile (terrain_gen.fit); grass "." is free and gets hills.
const PIN := {"~": 0.0, "m": 0.06, ",": 0.16, "M": 0.2, "=": 0.16, "H": 0.46, "D": 0.46, "#": 0.92}

## Flowers and grass tufts cut out of the tile art, placed by the generator's scatter and drawn on the ground.
class Decor extends Node2D:
	var items: Array = []        # [Texture2D, Rect2 source, Vector2 top-left]
	func _draw() -> void:
		for it in items:
			draw_texture_rect_region(it[0], Rect2(it[2], it[1].size), it[1])

static var _cut_cache: Dictionary = {}

var map_size := Vector2.ZERO
var mat: ShaderMaterial
var land_h := PackedFloat32Array()   # generated heights 0..1, one per tile (empty without the generator); the 3D view builds its land from them

static func available() -> bool:
	return ResourceLoader.exists(SHADER_PATH)

func setup(rows: Array, w: int, h: int, marsh: bool, seed_v: int = 0) -> void:
	map_size = Vector2(w * T, h * T)
	var ia := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var ib := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var depth := _sea_depth(rows, w, h)
	for y in h:
		for x in w:
			var c: String = rows[y][x]
			if c == "=":
				c = _under_boards(rows, w, h, x, y)
			var sand := 1.0 if c == "," else 0.0
			var sea := 1.0 if c == "~" else 0.0
			var mwater := 1.0 if c == "m" else 0.0
			var mud := 1.0 if (c == "M" or (marsh and c == "T")) else 0.0
			var rock := 1.0 if c == "#" else 0.0
			var wear := 0.0
			if c == "H" or c == "D":
				wear = 0.75
			elif c == "." and _near(rows, w, h, x, y, "D", 1):
				wear = 1.0
			elif c == "." and _near(rows, w, h, x, y, "HD", 1):
				wear = 0.45
			var shade := 1.0 if c == "T" else 0.0
			ia.set_pixel(x, y, Color(sand, sea, mwater, mud))
			ib.set_pixel(x, y, Color(rock, wear, depth[y * w + x], shade))
	mat = ShaderMaterial.new()
	mat.shader = load(SHADER_PATH)
	mat.set_shader_parameter("mask_a", ImageTexture.create_from_image(ia))
	mat.set_shader_parameter("mask_b", ImageTexture.create_from_image(ib))
	mat.set_shader_parameter("map_px", map_size)
	_land(rows, w, h, marsh, seed_v)
	material = mat
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	show_behind_parent = true
	queue_redraw()

func _draw() -> void:
	# a margin past the map so a shaking camera never shows the clear colour
	draw_rect(Rect2(Vector2(-T, -T), map_size + Vector2(T, T) * 2.0), Color.WHITE)

## Generated land under the drawn map: hills on the free grass, bent through the drawn sea / sand / cliffs /
## village (PIN), then water flow for damp gullies and a relief picture; the shader tints and shades with it.
## The generator also places the flower and tuft cut-outs (meadows in clumps, tufts where it is damp).
func _land(rows: Array, w: int, h: int, marsh: bool, seed_v: int) -> void:
	if not ResourceLoader.exists(TERRAIN):
		return
	var gen = load(TERRAIN)
	if gen == null or not gen.has_method("fit"):
		return
	var hgt: PackedFloat32Array = gen.generate(w, h, seed_v, {
		"hill": 9.0, "octaves": 3, "macro": 0.6, "macro_size": 2.0, "valleys": 0.35, "valley_size": 1.6, "erosion": 0.8})
	var pins := PackedFloat32Array()
	pins.resize(w * h)
	var open := PackedFloat32Array()      # 1 = plain grass with grass all round (room for flowers)
	open.resize(w * h)
	for y in h:
		for x in w:
			var c: String = rows[y][x]
			pins[y * w + x] = float(PIN.get(c, -1.0))
			open[y * w + x] = 1.0 if (c == "." and not _near(rows, w, h, x, y, ",~mM#HD=", 1)) else 0.0
	gen.fit(hgt, w, h, pins, 5.0)
	land_h = hgt
	var wet: PackedFloat32Array = gen.flow(hgt, w, h)
	var shade: Image = gen.shade_image(hgt, w, h, 7.0)
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in h:
		for x in w:
			var i := y * w + x
			img.set_pixel(x, y, Color(hgt[i], wet[i] if pins[i] < 0.0 else 0.0, clampf(shade.get_pixel(x, y).r / 1.4, 0.0, 1.0)))
	mat.set_shader_parameter("land", ImageTexture.create_from_image(img))
	mat.set_shader_parameter("land_k", 0.6 if marsh else 1.0)
	# the game's own flowers and tufts
	var flowers := _cutouts("tile_flowers", true) + _cutouts("tile_flowers2", true)
	var tufts := _cutouts("tile_grass2", false)
	var decor := Decor.new()
	decor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var damp := PackedFloat32Array()
	damp.resize(w * h)
	for i in w * h:
		damp[i] = open[i] * (0.25 + 0.75 * wet[i])
	var k := 0
	if not tufts.is_empty():
		for p in gen.scatter(hgt, w, h, seed_v + 1, {"spacing": 0.8, "clump": 0.4, "clump_size": 4.0, "chance": 0.8, "mask": damp}):
			var t: Array = tufts[_pick(seed_v, k, tufts.size())]
			decor.items.append([t[0], t[1], ((p + Vector2(0.5, 0.5)) * T - t[1].size * 0.5).round()])
			k += 1
	if not flowers.is_empty() and not marsh:
		for p in gen.scatter(hgt, w, h, seed_v, {"spacing": 0.6, "clump": 0.9, "clump_size": 5.0, "chance": 0.38, "mask": open}):
			var f: Array = flowers[_pick(seed_v, k, flowers.size())]
			decor.items.append([f[0], f[1], ((p + Vector2(0.5, 0.5)) * T - f[1].size * 0.5).round()])
			k += 1
	add_child(decor)

static func _pick(seed_v: int, k: int, n: int) -> int:
	return absi((k * 7919 + seed_v * 31 + (k / 3) * 104729) % 1000003) % n

## The small things painted on a ground tile, cut free of their grass: flowers (everything that is not
## green) or tufts (the darker blades). Returns [[texture, source rect], ...], cached per tile picture.
static func _cutouts(id: String, flowers: bool) -> Array:
	if _cut_cache.has(id):
		return _cut_cache[id]
	var out: Array = []
	_cut_cache[id] = out
	if not ResourceLoader.exists(ART % id):
		return out
	var src: Image = (load(ART % id) as Texture2D).get_image()
	if src == null:
		return out
	if src.is_compressed():
		src.decompress()
	src.convert(Image.FORMAT_RGBA8)
	var iw := src.get_width()
	var ih := src.get_height()
	var mean := 0.0
	for y in ih:
		for x in iw:
			mean += src.get_pixel(x, y).get_luminance() / float(iw * ih)
	var cut := Image.create(iw, ih, false, Image.FORMAT_RGBA8)
	var on := PackedByteArray()
	on.resize(iw * ih)
	for y in ih:
		for x in iw:
			var c := src.get_pixel(x, y)
			var hit := c.g < maxf(c.r, c.b) * 1.08 if flowers else c.get_luminance() < mean * 0.93
			if hit:
				on[y * iw + x] = 1
				cut.set_pixel(x, y, c if flowers else Color(c.r, c.g, c.b, 0.85))
	var tex := ImageTexture.create_from_image(cut)
	for y in ih:
		for x in iw:
			if on[y * iw + x] != 1:
				continue
			var box := Rect2i(x, y, 1, 1)                 # flood one connected group of pixels
			var todo: Array[Vector2i] = [Vector2i(x, y)]
			on[y * iw + x] = 2
			var n := 0
			while not todo.is_empty():
				var q: Vector2i = todo.pop_back()
				n += 1
				box = box.expand(q).expand(q + Vector2i(1, 1))
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						var r := q + Vector2i(dx, dy)
						if r.x >= 0 and r.y >= 0 and r.x < iw and r.y < ih and on[r.y * iw + r.x] == 1:
							on[r.y * iw + r.x] = 2
							todo.append(r)
			if n >= (3 if flowers else 2) and box.size.x <= 9 and box.size.y <= 9:
				out.append([tex, Rect2(box)])
	return out

func _near(rows: Array, w: int, h: int, x: int, y: int, what: String, r: int) -> bool:
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var nx := x + dx
			var ny := y + dy
			if nx >= 0 and ny >= 0 and nx < w and ny < h and what.contains(rows[ny][nx]):
				return true
	return false

## A boardwalk tile stands over whatever most of its neighbours are (a pier over the sea, planks on sand).
func _under_boards(rows: Array, w: int, h: int, x: int, y: int) -> String:
	var n := {"~": 0, ",": 0, ".": 0, "m": 0, "M": 0}
	for d in [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [-1, -1], [1, -1], [-1, 1]]:
		var nx: int = x + d[0]
		var ny: int = y + d[1]
		if nx >= 0 and ny >= 0 and nx < w and ny < h and n.has(rows[ny][nx]):
			n[rows[ny][nx]] += 1
	var best := ","
	var most := 0
	for k in n.keys():
		if n[k] > most:
			most = n[k]
			best = k
	return best

## Tiles from the nearest land for every sea tile, 0..1 over 5 tiles (shallow to deep).
func _sea_depth(rows: Array, w: int, h: int) -> PackedFloat32Array:
	var d := PackedFloat32Array()
	d.resize(w * h)
	var queue: Array[Vector2i] = []
	for y in h:
		for x in w:
			if rows[y][x] == "~":
				d[y * w + x] = 99.0
			else:
				d[y * w + x] = 0.0
				queue.append(Vector2i(x, y))
	var i := 0
	while i < queue.size():
		var p := queue[i]
		i += 1
		var here := d[p.y * w + p.x]
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = p + o
			if q.x < 0 or q.y < 0 or q.x >= w or q.y >= h:
				continue
			if d[q.y * w + q.x] > here + 1.0:
				d[q.y * w + q.x] = here + 1.0
				queue.append(q)
	for k in d.size():
		d[k] = clampf((d[k] - 0.5) / 4.5, 0.0, 1.0)
	# graphics pass 2026-12-28: the sea is deep at the rim of the map whatever lies near, so the open water
	# the 3D view lays beyond the map (world3d.gd, the same deep colour) joins it without a line
	for y in h:
		for x in w:
			if rows[y][x] == "~":
				var rim := float(mini(mini(x, y), mini(w - 1 - x, h - 1 - y)))
				d[y * w + x] = maxf(d[y * w + x], 1.0 - rim / 3.0)
	return d
