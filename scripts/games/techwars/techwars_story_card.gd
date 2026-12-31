extends Control

## Rust Pilot: one chapter of the story. Its picture fills the screen and drifts; the lines come one after the other.
## A tap (or Enter, A) shows the rest, the next one goes on. Opened from the Campaign screen: ◀ ▶ through what is open.

const Story = preload("res://scripts/games/techwars/techwars_story.gd")
const AMBER := Color("ffb347")
const PINK := Color("ff9ac6")
const BONE := Color("eef3f2")
const INK := Color("07090c")

var game
var at := 0
var many := 0                    # reading back: how many chapters can be paged through; 0 = one chapter, then on
var t := 0.0
var then := Callable()
var pics := {}                   # kept: a picture let go right after drawing shows grey
var font: Font
var _lines: Array = []           # [text, font size, first line of a paragraph: its number]

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS

func open(n: int, p_many: int, p_then: Callable) -> void:
	at = n
	many = p_many
	then = p_then
	t = 0.0
	visible = true
	queue_redraw()

func close() -> void:
	if not visible:
		return
	visible = false
	var f := then
	then = Callable()
	if f.is_valid():
		f.call()

func _pic() -> Texture2D:
	if not pics.has(at):
		var p := "res://games/techwars/story/%02d.webp" % at
		pics[at] = load(p) if ResourceLoader.exists(p) else null
	return pics[at] if pics[at] != null else game.zone_picture(clampi((at - 1) / 3, 0, 4))

func _full() -> float:
	return 1.0 + Story.CHAPTERS[at].text.size() * 1.5

func _on() -> void:
	if t < 0.35:
		return
	if t < _full():
		t = _full()
	else:
		close()

func _page(d: int) -> void:
	var to := clampi(at + d, 0, many - 1)
	if many > 0 and to != at:
		at = to
		t = 0.0

func _process(dt: float) -> void:
	if visible:
		t += dt
		queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if many > 1 and e.position.y > size.y - 110.0 and (e.position.x < 130.0 or e.position.x > size.x - 130.0):
			_page(-1 if e.position.x < 130.0 else 1)
		else:
			_on()
		accept_event()

func _input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if e is InputEventKey and e.pressed and not e.echo or e is InputEventJoypadButton and e.pressed:
		if e.is_action_pressed("ui_left") or e.is_action_pressed("ui_right"):
			_page(-1 if e.is_action_pressed("ui_left") else 1)
		elif e.is_action_pressed("ui_cancel"):
			close()
		else:
			_on()
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_visible_in_tree():
		call_deferred("close")

func _draw() -> void:
	var pic := _pic()
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	if pic != null:
		var k := maxf(size.x / pic.get_width(), size.y / pic.get_height()) * (1.06 + 0.012 * minf(t, 12.0))
		var s := pic.get_size() * k
		var side := sin(at * 2.1) * (s.x - size.x) * 0.4
		draw_texture_rect(pic, Rect2((size - s) * 0.5 + Vector2(side, 0), s), false, Color(1, 1, 1, clampf(t * 1.8, 0.0, 1.0)))
	var wide := size.x > size.y * 1.1
	var c0 := Color(INK, 0.0)
	var c1 := Color(INK, 0.90)
	var top := size.y * (0.34 if wide else 0.42)
	draw_polygon(PackedVector2Array([Vector2(0, top), Vector2(size.x, top), Vector2(size.x, size.y * 0.72), Vector2(0, size.y * 0.72)]), PackedColorArray([c0, c0, c1, c1]))
	draw_rect(Rect2(0, size.y * 0.72, size.x, size.y), c1)
	if font == null and ResourceLoader.exists("res://games/techwars/title.ttf"):
		font = load("res://games/techwars/title.ttf")
	var f := get_theme_default_font()
	var big: Font = font if font != null else f
	var ch: Dictionary = Story.CHAPTERS[at]
	var w := minf(size.x - 80.0, 980.0)
	var x := (size.x - w) * 0.5
	# the largest letters that fit
	var fs := 32
	var room := size.y * (0.97 if wide else 0.94) - size.y * (0.50 if wide else 0.52) - 40.0
	var highs := []
	while true:
		highs.clear()
		var sum := 0.0
		for line in ch.text:
			var h := f.get_multiline_string_size(tr(line), HORIZONTAL_ALIGNMENT_CENTER, w, fs).y
			highs.append(h)
			sum += h + fs * 0.42
		if sum <= room or fs <= 16:
			break
		fs -= 1
	var y := size.y * (0.50 if wide else 0.52)
	var name_: String = tr(ch.name)
	var ns := 58
	while ns > 24 and big.get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, ns).x > w:
		ns -= 2
	var a := clampf(t * 2.0 - 0.4, 0.0, 1.0)
	var small := tr("Chapter %d") % at if at > 0 else tr("Prologue")
	draw_string_outline(f, Vector2(x, y - ns * 0.92 - 16.0), small, HORIZONTAL_ALIGNMENT_CENTER, w, 26, 8, Color(0, 0, 0, 0.7 * a))
	draw_string(f, Vector2(x, y - ns * 0.92 - 16.0), small, HORIZONTAL_ALIGNMENT_CENTER, w, 26, Color(PINK, a))
	draw_string_outline(big, Vector2(x, y - 14.0), name_, HORIZONTAL_ALIGNMENT_CENTER, w, ns, 14, Color(0, 0, 0, 0.7 * a))
	draw_string(big, Vector2(x, y - 14.0), name_, HORIZONTAL_ALIGNMENT_CENTER, w, ns, Color(BONE, a))
	y += 22.0
	for i in ch.text.size():
		var on := clampf((t - 0.8 - i * 1.5) * 1.6, 0.0, 1.0)
		draw_multiline_string(f, Vector2(x, y + fs * 0.9), tr(ch.text[i]), HORIZONTAL_ALIGNMENT_CENTER, w, fs, -1, Color(BONE, on * 0.95))
		y += highs[i] + fs * 0.42
	if t > _full() and many == 0:
		_arrow(Vector2(size.x - 62.0, size.y - 54.0), 1.0, Color(AMBER, 0.65 + 0.35 * sin(t * 4.0)))
	if many > 1:
		if at > 0:
			_arrow(Vector2(62.0, size.y - 54.0), -1.0, AMBER)
		if at < many - 1:
			_arrow(Vector2(size.x - 62.0, size.y - 54.0), 1.0, AMBER)

func _arrow(o: Vector2, d: float, c: Color) -> void:
	draw_colored_polygon(PackedVector2Array([o + Vector2(20 * d, 0), o + Vector2(-14 * d, -20), o + Vector2(-14 * d, 20)]), c)
