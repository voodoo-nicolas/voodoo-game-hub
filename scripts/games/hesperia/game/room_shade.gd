extends Node2D
## Depth for rooms and dungeons (2026-12-12): one multiply quad over the tile floor, shaders/room_shade.gdshader.
## Added as the area's first child, so it lies over the floor, furniture and townsfolk (they stand in the
## same shade) and under enemies, the hero and effects.

const SHADER_PATH := "res://games/hesperia/shaders/room_shade.gdshader"
const T := 16

var map_size := Vector2.ZERO

static func available() -> bool:
	return ResourceLoader.exists(SHADER_PATH)

func setup(rows: Array, w: int, h: int, dungeon: bool, lights: Array = []) -> void:
	map_size = Vector2(w * T, h * T)
	var img := Image.create(w, h, false, Image.FORMAT_R8)
	for y in h:
		for x in w:
			var c: String = rows[y][x]
			img.set_pixel(x, y, Color(1.0 if (c == "#" or c == "H") else 0.0, 0, 0))
	var mat := ShaderMaterial.new()
	mat.shader = load(SHADER_PATH)
	mat.set_shader_parameter("walls", ImageTexture.create_from_image(img))
	mat.set_shader_parameter("map_px", map_size)
	mat.set_shader_parameter("damp", 1.0 if dungeon else 0.0)
	# firelight pools (braziers, a lit hearth): only rooms that have a fire go dim around it
	var pts := PackedVector2Array()
	for p in lights:
		if pts.size() < 8:
			pts.append(p)
	var n := pts.size()
	pts.resize(8)
	mat.set_shader_parameter("lights", pts)
	mat.set_shader_parameter("light_n", n)
	mat.set_shader_parameter("gloom", (0.26 if dungeon else 0.14) if n > 0 else 0.0)
	material = mat
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, map_size), Color.WHITE)
