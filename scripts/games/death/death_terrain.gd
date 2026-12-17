extends RefCounted

## DEATH terrain: destructible pixel ground (pure logic, no Nodes).
##
## `solid` is an RGBA8 Image the size of the map: alpha 255 = ground,
## 0 = air; red = material id * 64 (EARTH, STONE, WOOD, BONE; drawn by the
## terrain shader in death_view.gd). `scorch` is a same-size image whose
## alpha marks burnt ground round craters (only drawn where solid).
## Carving uses Image's native blit/blend (a few ms on a phone, no
## per-pixel GDScript loop); `dirty` tells the view to re-upload.
##
## Maps come pre-made from tools/death_maps.py (games/death/maps/*.png).

const EARTH := 0
const STONE := 1
const WOOD := 2
const BONE := 3

var w := 0
var h := 0
var solid: Image
var scorch: Image
var dirty := true
var dirty_rect := Rect2i()
var changes := 0          # bumped by every carve: a skeleton put to rest stays put until its ground changes
var _brushes := {}      # radius -> [hole Image, ring Image]
var _clears := {}      # size -> transparent Image

func load_map(path: String) -> bool:
	var img: Image = null
	if ResourceLoader.exists(path):
		var tex = load(path)
		if tex is Texture2D:
			img = tex.get_image()
	if img == null and FileAccess.file_exists(path):
		img = Image.load_from_file(path)
	if img == null:
		return false
	set_image(img)
	return true

func set_image(img: Image) -> void:
	solid = img.duplicate()
	if solid.is_compressed():
		solid.decompress()
	solid.convert(Image.FORMAT_RGBA8)
	w = solid.get_width()
	h = solid.get_height()
	scorch = Image.create(w, h, false, Image.FORMAT_RGBA8)
	_mark_all()

func _mark_all() -> void:
	dirty = true
	dirty_rect = Rect2i(0, 0, w, h)

func is_solid(x: float, y: float) -> bool:
	var ix := int(x)
	var iy := int(y)
	if ix < 0 or ix >= w or iy < 0:
		return false
	if iy >= h:
		return false
	return solid.get_pixel(ix, iy).a > 0.5

func material_at(x: float, y: float) -> int:
	var ix := int(x)
	var iy := int(y)
	if ix < 0 or ix >= w or iy < 0 or iy >= h:
		return -1
	var c := solid.get_pixel(ix, iy)
	if c.a <= 0.5:
		return -1
	return int(round(c.r * 255.0 / 64.0))

## Any solid pixel on a circle (plus its centre)?
func circle_hits(c: Vector2, r: float) -> bool:
	if is_solid(c.x, c.y):
		return true
	for i in 12:
		var a := TAU * float(i) / 12.0
		if is_solid(c.x + cos(a) * r, c.y + sin(a) * r):
			return true
	return false

## Points away from nearby ground (zero in open air or deep inside).
func normal_at(c: Vector2, r: float = 6.0) -> Vector2:
	var n := Vector2.ZERO
	for i in 16:
		var a := TAU * float(i) / 16.0
		var d := Vector2(cos(a), sin(a))
		if is_solid(c.x + d.x * r, c.y + d.y * r):
			n -= d
	return n.normalized() if n.length() > 0.01 else Vector2.UP

## Removes a circle of ground and burns a ring round it.
## Stone resists: its pixels survive in the outer part of the blast.
func carve(c: Vector2, r: float) -> void:
	changes += 1
	var ri := maxi(2, int(r))
	var br := _brush(ri)
	var hole: Image = br[0]
	var ring: Image = br[1]
	var size := hole.get_width()
	var dst := Vector2i(int(c.x) - size / 2, int(c.y) - size / 2)
	scorch.blend_rect(ring, Rect2i(0, 0, size, size), dst)
	var stone_hole: Image = _brush(maxi(2, int(r * 0.72)))[0] if _has_stone(c, r) else null
	if stone_hole == null:
		solid.blit_rect_mask(_clear_of(size), hole, Rect2i(0, 0, size, size), dst)
	else:
		# keep stone outside the inner 72%: copy the old stone back after carving
		var area := Rect2i(dst, Vector2i(size, size)).intersection(Rect2i(0, 0, w, h))
		var before := solid.get_region(area)
		solid.blit_rect_mask(_clear_of(size), hole, Rect2i(0, 0, size, size), dst)
		var keep := Image.create(area.size.x, area.size.y, false, Image.FORMAT_RGBA8)
		for y in area.size.y:
			for x in area.size.x:
				var px := before.get_pixel(x, y)
				if px.a > 0.5 and int(round(px.r * 255.0 / 64.0)) == STONE:
					var wp := Vector2(area.position.x + x, area.position.y + y)
					if wp.distance_to(c) > r * 0.72:
						keep.set_pixel(x, y, px)
		solid.blend_rect(keep, Rect2i(Vector2i.ZERO, area.size), area.position)
	_grow_dirty(Rect2i(dst, Vector2i(size, size)))

## Adds ground (a girder or a filled hole); material id as above.
func fill_circle(c: Vector2, r: float, mat: int = EARTH) -> void:
	var ri := maxi(2, int(r))
	var hole: Image = _brush(ri)[0]
	var size := hole.get_width()
	var src := Image.create(size, size, false, Image.FORMAT_RGBA8)
	src.fill(Color(mat * 64.0 / 255.0, 0, 0, 1))
	var dst := Vector2i(int(c.x) - size / 2, int(c.y) - size / 2)
	solid.blit_rect_mask(src, hole, Rect2i(0, 0, size, size), dst)
	_grow_dirty(Rect2i(dst, Vector2i(size, size)))

## Adds a solid block (a headstone).
func fill_rect(r: Rect2, mat: int = STONE) -> void:
	var ri := Rect2i(r).intersection(Rect2i(0, 0, w, h))
	if ri.size.x <= 0 or ri.size.y <= 0:
		return
	solid.fill_rect(ri, Color(mat * 64.0 / 255.0, 0, 0, 1))
	_grow_dirty(ri)

## Adds a straight beam `thick` px wide from a to b (the Coffin Plank).
func fill_segment(a: Vector2, b: Vector2, thick: float, mat: int = WOOD) -> void:
	var box := Rect2(a, Vector2.ZERO).expand(b).grow(thick)
	var ri := Rect2i(box).intersection(Rect2i(0, 0, w, h))
	var col := Color(mat * 64.0 / 255.0, 0, 0, 1)
	for y in range(ri.position.y, ri.end.y):
		for x in range(ri.position.x, ri.end.x):
			var p := Vector2(x + 0.5, y + 0.5)
			if Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) <= thick / 2.0:
				solid.set_pixel(x, y, col)
	_grow_dirty(ri)

func _has_stone(c: Vector2, r: float) -> bool:
	for i in 10:
		var a := TAU * float(i) / 10.0
		for k in [0.3, 0.7, 1.0]:
			if material_at(c.x + cos(a) * r * k, c.y + sin(a) * r * k) == STONE:
				return true
	return false

func _grow_dirty(r: Rect2i) -> void:
	r = r.intersection(Rect2i(0, 0, w, h))
	dirty_rect = r if not dirty else dirty_rect.merge(r)
	dirty = true

## A fully transparent image of exactly `size` (blit_rect_mask needs src and
## mask the same size).
func _clear_of(size: int) -> Image:
	if not _clears.has(size):
		_clears[size] = Image.create(size, size, false, Image.FORMAT_RGBA8)
	return _clears[size]

## Brush images for a radius: [hole (alpha = inside), ring (alpha = burn)].
func _brush(r: int) -> Array:
	if _brushes.has(r):
		return _brushes[r]
	var burn := r + 7
	var size := burn * 2 + 2
	var hole := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var ring := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var cc := Vector2(size / 2, size / 2)
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(cc)
			if d <= r:
				hole.set_pixel(x, y, Color(0, 0, 0, 1))
			if d <= burn:
				var k := clampf((burn - d) / 7.0, 0.0, 1.0)
				ring.set_pixel(x, y, Color(0, 0, 0, 0.85 * k))
	_brushes[r] = [hole, ring]
	return _brushes[r]

## Highest open-sky standing spots, at least `gap` apart, above `water_y`.
func spawn_spots(count: int, water_y: float, gap: float, rng: RandomNumberGenerator) -> Array:
	var cands := []
	var hidden := []   # spots with ground somewhere over their heads (caves, galleries, under overhangs)
	var x := 40
	while x < w - 40:
		var y := 4
		while y < int(water_y) - 30:
			if not is_solid(x, y) and is_solid(x, y + 1):
				# headroom for a skeleton, flat enough
				var ok := true
				for k in range(2, 26, 4):
					if is_solid(x, y - k) or is_solid(x - 6, y - k) or is_solid(x + 6, y - k):
						ok = false
						break
				if ok and is_solid(x - 6, y + 4) and is_solid(x + 6, y + 4):
					if _open_sky(x, y - 26):
						cands.append(Vector2(x, y))
					else:
						hidden.append(Vector2(x, y))
			y += 1
		x += 9
	# Owner 2026-12-16: skeletons were placed in sealed caves (mission 1's right-hand one, mission 2's
	# bottom-left one) with nothing to get out but rockets. Spots under the open sky come first; caves,
	# overhangs and galleries only when the sky spots run out (Bell Tower, Catacombs, big crews).
	var picked := []
	var tries := 0
	if cands.is_empty():
		cands = hidden
		hidden = []
	while picked.size() < count and tries < 4000 and not cands.is_empty():
		tries += 1
		if tries == 2000 and not hidden.is_empty():
			cands.append_array(hidden)   # still short of spots: let the covered ones in
			hidden = []
		var p: Vector2 = cands[rng.randi_range(0, cands.size() - 1)]
		var far := true
		for q in picked:
			if p.distance_to(q) < gap:
				far = false
				break
		if far:
			picked.append(p)
		if tries % 500 == 0:
			gap *= 0.8
	return picked

## Nothing solid straight above (x, y) up to the top of the map, nor 6 px either side.
func _open_sky(x: int, y: int) -> bool:
	for yy in range(y, -1, -3):
		if is_solid(x, yy) or is_solid(x - 6, yy) or is_solid(x + 6, yy):
			return false
	return true

func to_png() -> PackedByteArray:
	return solid.save_png_to_buffer()

func scorch_png() -> PackedByteArray:
	return scorch.save_png_to_buffer()

func from_png(solid_png: PackedByteArray, scorch_png_: PackedByteArray) -> bool:
	var img := Image.new()
	if img.load_png_from_buffer(solid_png) != OK:
		return false
	set_image(img)
	var s := Image.new()
	if s.load_png_from_buffer(scorch_png_) == OK and s.get_width() == w:
		s.convert(Image.FORMAT_RGBA8)
		scorch = s
	return true
