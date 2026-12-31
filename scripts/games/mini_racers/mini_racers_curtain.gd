extends CanvasLayer
## The card over the wait while a race is built (7 to 14 s on a slow PC the first time, 2026-12-31): the course's photo and
## its name. raise() paints it at once, before the heavy work: a node's own _draw() would come only after it.

const S = preload("res://scripts/games/mini_racers/mini_racers_style.gd")
const FRAMES := 4      # the first race frames build their shaders: they stay behind the card too

var face: Control
var seen := 0
var left := 1.0

static func raise(host: Node, course: Dictionary, skull: bool) -> void:
	if DisplayServer.get_name() == "headless" or host.has_node("Curtain"):
		return
	var c = new()
	c.name = "Curtain"
	c.layer = 120
	c.process_mode = Node.PROCESS_MODE_ALWAYS
	c.face = Face.new()
	var pic := "res://games/mini_racers/pics/course_%s.webp" % str(course.id)
	c.face.pic = load(pic) if ResourceLoader.exists(pic) else null
	c.face.word = host.tr(str(course.name))
	c.face.sub = host.tr("Loading...")
	c.face.skull = skull
	c.add_child(c.face)
	host.add_child(c)
	c.face.size = host.get_viewport().get_visible_rect().size
	c.face.paint()
	RenderingServer.force_draw()

func _process(d: float) -> void:
	seen += 1
	face.size = get_viewport().get_visible_rect().size
	if seen <= FRAMES:
		return
	left -= minf(d, 0.05) / 0.3
	face.modulate.a = clampf(left, 0.0, 1.0)
	if left <= 0.0:
		queue_free()

class Face extends Control:
	var pic: Texture2D
	var word := ""
	var sub := ""
	var skull := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		paint()

	## Straight to the RenderingServer, so it also works outside _draw().
	func paint() -> void:
		var ci := get_canvas_item()
		RenderingServer.canvas_item_clear(ci)
		var all := Rect2(Vector2.ZERO, size)
		RenderingServer.canvas_item_add_rect(ci, all, S.INK)
		if pic != null:
			var p := pic.get_size()
			var k := maxf(size.x / p.x, size.y / p.y)
			pic.draw_rect(ci, Rect2((size - p * k) / 2.0, p * k), false, Color(0.62, 0.55, 0.85) if skull else Color(0.8, 0.8, 0.8))
		var u := minf(size.x / 1280.0, size.y / 720.0) if size.x > size.y else size.x / 720.0
		var y := size.y * 0.86
		RenderingServer.canvas_item_add_rect(ci, Rect2(0, y - 118.0 * u, size.x, 170.0 * u), Color(S.INK, 0.72))
		_line(ci, word, y - 30.0 * u, int(76 * u), S.GOLD if not skull else S.LIME, true)
		_line(ci, sub, y + 26.0 * u, int(30 * u), Color.WHITE, false)

	func _line(ci: RID, t: String, y: float, fs: int, col: Color, big: bool) -> void:
		var f := S.font(self, big)
		while fs > 14 and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > size.x - 48.0:
			fs -= 2
		f.draw_string(ci, Vector2(0, y), t, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, col)
