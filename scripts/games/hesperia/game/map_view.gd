extends Control
const Data = preload("res://scripts/games/hesperia/data.gd")
const WorldState = preload("res://scripts/games/hesperia/world_state.gd")
const Guide = preload("res://scripts/games/hesperia/game/guide.gd")
const Prefs = preload("res://scripts/games/hesperia/game/prefs.gd")
const UiTheme = preload("res://scripts/games/hesperia/game/ui_theme.gd")
## The Map tab of the in-game menu (2026-12-27): every outdoor place of the slice as a small picture made from
## its own tile letters, laid out by the roads between them. Places you have not walked into yet are dark.
## A blinking white mark = you (inside a house or cave: at its door), gold diamonds = the steps of your open
## quests, small arches = caves and houses. No text to read except the place names.

const TILE_COL := {
	".": Color(0.36, 0.56, 0.3), ",": Color(0.84, 0.76, 0.52), "~": Color(0.16, 0.33, 0.6), "m": Color(0.22, 0.42, 0.5),
	"M": Color(0.3, 0.36, 0.22), "T": Color(0.2, 0.42, 0.22), "#": Color(0.36, 0.33, 0.33), "H": Color(0.72, 0.42, 0.3),
	"D": Color(0.3, 0.18, 0.1), "=": Color(0.6, 0.45, 0.28), "F": Color(0.45, 0.43, 0.46),
}
static var _tex := {}          # map id -> ImageTexture (one pixel a tile)

var here_map: String = ""
var here_pos: Vector2 = Vector2.ZERO
var t: float = 0.0
var cells := {}                # map id -> Vector2i grid cell

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_layout()

func _process(dt: float) -> void:
	t += dt
	queue_redraw()

## Grid cells from the roads: the start map at (0, 0), its north neighbour at (0, -1) and so on.
func _layout() -> void:
	var start := "b7" if Data.maps.has("b7") else ""
	for mid in Data.maps.keys():
		if start == "" and String(Data.maps[mid].get("kind", "outdoor")) == "outdoor":
			start = String(mid)
	if start == "":
		return
	cells[start] = Vector2i.ZERO
	var queue: Array = [start]
	var step := {"n": Vector2i(0, -1), "s": Vector2i(0, 1), "w": Vector2i(-1, 0), "e": Vector2i(1, 0)}
	while not queue.is_empty():
		var cur: String = queue.pop_front()
		var edges = Data.maps[cur].get("edges", {})
		if not (edges is Dictionary):
			continue
		for dir in edges.keys():
			var to := String(edges[dir])
			if not cells.has(to) and Data.maps.has(to):
				cells[to] = cells[cur] + step.get(String(dir), Vector2i.ZERO)
				queue.append(to)

static func _picture(mid: String) -> Texture2D:
	if _tex.has(mid):
		return _tex[mid]
	var m: Dictionary = Data.maps[mid]
	var img := Image.create(int(m["w"]), int(m["h"]), false, Image.FORMAT_RGB8)
	for y in int(m["h"]):
		var row := String(m["rows"][y])
		for x in int(m["w"]):
			var col: Color = TILE_COL.get(row[x], Color(0.3, 0.3, 0.3))
			var j := float((x * 7 + y * 13) % 3) * 0.02
			img.set_pixel(x, y, Color(col.r + j, col.g + j, col.b + j))
	_tex[mid] = ImageTexture.create_from_image(img)
	return _tex[mid]

func _draw() -> void:
	if cells.is_empty():
		return
	var lo := Vector2i(99, 99)
	var hi := Vector2i(-99, -99)
	for mid in cells.keys():
		lo = Vector2i(mini(lo.x, cells[mid].x), mini(lo.y, cells[mid].y))
		hi = Vector2i(maxi(hi.x, cells[mid].x), maxi(hi.y, cells[mid].y))
	var cols := hi.x - lo.x + 1
	var rws := hi.y - lo.y + 1
	var label_h := 9.0
	var side: float = floorf(minf(size.x / float(cols), size.y / float(rws)) - 3.0)
	var origin := Vector2((size.x - side * cols - 3.0 * (cols - 1)) * 0.5, (size.y - side * rws - 3.0 * (rws - 1)) * 0.5)
	var f := UiTheme.title_font()
	var rects := {}
	for mid in cells.keys():
		var c: Vector2i = cells[mid] - lo
		var r := Rect2(origin + Vector2(c) * (side + 3.0), Vector2(side, side))
		rects[mid] = r
		var seen: bool = WorldState.has_flag("seen_" + String(mid)) or String(mid) == here_map
		draw_texture_rect(_picture(String(mid)), r, false, Color.WHITE if seen else Color(0.16, 0.16, 0.2))
		draw_rect(r, Color(0, 0, 0, 0.0 if seen else 0.45))
		var nm: String = Data.loc(Data.maps[mid].get("name", "")) if seen else "?"
		var fs := Prefs.fs(7)
		var tw := f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var tp := Vector2(r.position.x + (side - tw) * 0.5, r.position.y + label_h)
		draw_string_outline(f, tp, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color(0.04, 0.03, 0.06, 0.9))
		draw_string(f, tp, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiTheme.GOLD if seen else UiTheme.DIM)
		if not seen:
			continue
		# ways into caves and houses: a small dark arch
		for d in Data.maps[mid].get("doors", []):
			var dp := _at(r, String(mid), Vector2((float(d["x"]) + 0.5) * 16.0, (float(d["y"]) + 0.5) * 16.0))
			draw_rect(Rect2(dp + Vector2(-1.5, -2.5), Vector2(3, 4)), Color(0.08, 0.05, 0.05))
			draw_rect(Rect2(dp + Vector2(-2.5, -3.5), Vector2(5, 1)), Color(0.95, 0.85, 0.6))
	# open quests: gold diamonds
	for qid in WorldState.quests.state.keys():
		var tg: Dictionary = Guide.quest_target(String(qid), WorldState, here_map)
		if tg.is_empty():
			continue
		var spot = tg.get("pos")
		var at: Array = Guide.locate(String(tg["map"]), spot if spot != null else Vector2(float(Data.maps[tg["map"]]["w"]) * 8.0, float(Data.maps[tg["map"]]["h"]) * 8.0))
		if at.is_empty() or not rects.has(at[0]) or at[1] == null:
			continue
		var qp := _at(rects[at[0]], String(at[0]), at[1])
		var s := 3.0 + 0.6 * sin(t * 4.0 + float(String(qid).hash() % 7))
		draw_colored_polygon(PackedVector2Array([qp + Vector2(0, -s - 1), qp + Vector2(s + 1, 0), qp + Vector2(0, s + 1), qp + Vector2(-s - 1, 0)]), Color(0.1, 0.06, 0.03))
		draw_colored_polygon(PackedVector2Array([qp + Vector2(0, -s), qp + Vector2(s, 0), qp + Vector2(0, s), qp + Vector2(-s, 0)]), UiTheme.GOLD)
	# you
	var me: Array = Guide.locate(here_map, here_pos)
	if not me.is_empty() and rects.has(me[0]) and me[1] != null:
		var mp := _at(rects[me[0]], String(me[0]), me[1])
		var pulse := 0.5 + 0.5 * sin(t * 6.0)
		draw_rect(Rect2(mp - Vector2(3, 3), Vector2(6, 6)), Color(0.05, 0.03, 0.06))
		draw_rect(Rect2(mp - Vector2(2, 2), Vector2(4, 4)), Color(1, 1, 1).lerp(Color(0.5, 0.9, 1.0), pulse))

## A world-px spot of map `mid` inside its picture `r`.
func _at(r: Rect2, mid: String, p: Vector2) -> Vector2:
	var m: Dictionary = Data.maps[mid]
	return r.position + Vector2(clampf(p.x / (float(m["w"]) * 16.0), 0.02, 0.98), clampf(p.y / (float(m["h"]) * 16.0), 0.02, 0.98)) * r.size
