extends RefCounted

## Turned (3D): the light of a place, worked out in advance by tools/turned2_light.py (games/turned2/light/<place>.bin): for a grid of
## points, how much light comes from the lamps and lit windows and how much from the sky, from which side, with all shadows
## and what walls and floors throw back. The shaders read it as 3D pictures (turned2_mats.gd AIR), so every lamp of a street
## lights the street on every picture level, and people stand in the same light as the walls.
##   whole   levels 0 and 1: lamps and bounce from the grid, no real lamps on walls and people (they cost the most of all)
##   else    levels 2 and 3: real lamps with sharp shadows; the grid adds the bounce, the sky and the windows' daylight

const DIR := "res://games/turned2/light/"
const LAYER := 1 << 9            # what is lit this way is drawn on this layer: the real lamps of levels 0 and 1 leave it out

static func whole(level: int) -> bool:
	return level < 2

## {} = no such file (then the place is lit the plain way). May run on a thread.
static func read(id: String, level: int) -> Dictionary:
	var f := FileAccess.open(DIR + id + ".bin", FileAccess.READ)
	if f == null or f.get_buffer(4).get_string_from_ascii() != "T2L1":
		return {}
	var n := Vector3i(f.get_16(), f.get_16(), f.get_16())
	var h := Vector3i(f.get_16(), f.get_16(), f.get_16())
	var lo := Vector3(f.get_float(), f.get_float(), f.get_float())
	var cell := f.get_float()
	var top := [f.get_float(), f.get_float(), f.get_float()]
	var out := {"lo": lo, "size": Vector3(n) * cell, "cell": cell, "whole": whole(level), "sky": top[1], "mark": f.get_32()}
	out["lamp"] = top[0] if out.whole else top[2]
	for i in 5:
		var data := f.get_buffer(f.get_32())
		if i == 0 and not out.whole or i > 2 and out.whole:
			continue
		var t := _solid(data, n if i < 3 else h)
		if t == null:
			return {}
		out[["l", "s", "d", "l", "e"][i]] = t
	return out

static func _solid(data: PackedByteArray, n: Vector3i) -> ImageTexture3D:
	var im := Image.new()
	if im.load_webp_from_buffer(data) != OK or im.get_size() != Vector2i(n.x, n.y * n.z):
		return null
	if im.get_format() != Image.FORMAT_RGBA8:
		im.convert(Image.FORMAT_RGBA8)
	var raw := im.get_data()
	var one := n.x * n.z * 4
	var slices: Array[Image] = []
	for y in n.y:
		slices.append(Image.create_from_data(n.x, n.z, false, Image.FORMAT_RGBA8, raw.slice(y * one, (y + 1) * one)))
	var t := ImageTexture3D.new()
	t.create(Image.FORMAT_RGBA8, n.x, n.z, n.y, false, slices)
	return t
