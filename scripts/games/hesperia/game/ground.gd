extends Node2D
## Outdoor ground painter (2026-12-12 world pass). Turns a map's tile letters into two mask textures (one texel
## per tile) for shaders/ground.gdshader, which paints grass, dirt, sand, sea, marsh and rock per screen pixel
## with natural, wandering borders. The tile grid stays the truth for collision and footsteps (area.gd).
## Man-made tiles (boardwalk, houses, doors) and every sprite are still drawn by area.gd on top.

const SHADER_PATH := "res://games/hesperia/shaders/ground.gdshader"
const T := 16

var map_size := Vector2.ZERO
var mat: ShaderMaterial

static func available() -> bool:
	return ResourceLoader.exists(SHADER_PATH)

func setup(rows: Array, w: int, h: int, marsh: bool) -> void:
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
	material = mat
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	show_behind_parent = true
	queue_redraw()

func _draw() -> void:
	# a margin past the map so a shaking camera never shows the clear colour
	draw_rect(Rect2(Vector2(-T, -T), map_size + Vector2(T, T) * 2.0), Color.WHITE)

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
	return d
