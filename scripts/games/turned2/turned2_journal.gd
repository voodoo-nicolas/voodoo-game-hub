extends Control

## Turned (3D): her notebook, open over the world. Left page: what to do now and what she carries. Right page:
## what she has found out, the newest first. No tabs, one look.

const T = preload("res://scripts/games/turned2/turned2_tuning.gd")
const Text = preload("res://scripts/games/turned2/turned2_text.gd")
const SceneText = preload("res://scripts/games/turned2/turned2_scene_text.gd")
const Cards = preload("res://scripts/games/turned2/turned2_cards.gd")

const PAGE := Color("d9c9a6")
const PAGE_EDGE := Color("a88f63")
const LEATHER := Color("2b1712")
const INK := Color("2a1c14")
const RED := Color("7c1d1a")

var hud = null                        # turned2_hud.gd
var _left: ScrollContainer
var _right: ScrollContainer
var _close: Button
var _t := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_left = _page()
	_right = _page()
	_close = Button.new()
	_close.flat = true
	_close.focus_mode = Control.FOCUS_NONE
	_close.text = "✕"
	_close.pressed.connect(_shut)
	for s in ["font_color", "font_hover_color", "font_pressed_color"]:
		_close.add_theme_color_override(s, Color("d9a860"))
	add_child(_close)
	resized.connect(_lay_out)

func _page() -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.scroll_deadzone = 8
	add_child(s)
	return s

func _shut() -> void:
	hud.close_menu()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not _book().has_point(event.position):
		_shut()

func open(_tab: String) -> void:
	visible = true
	_t = 0.0
	_fill()
	_lay_out()
	_left.scroll_vertical = 0
	_right.scroll_vertical = 0

func close() -> void:
	visible = false

func _process(dt: float) -> void:
	if visible and _t < 1.0:
		_t = minf(1.0, _t + dt * 4.0)
		modulate.a = smoothstep(0.0, 1.0, _t)

func _k() -> float:
	return hud._k()

func _book() -> Rect2:
	var w := minf(size.x * 0.88, size.y * 1.62)
	var h := size.y * 0.84
	return Rect2((size - Vector2(w, h)) * 0.5, Vector2(w, h))

func _lay_out() -> void:
	if not visible:
		return
	var b := _book()
	var k := _k()
	var pad := Vector2(40, 34) * k
	var half := Vector2(b.size.x * 0.5, b.size.y)
	_left.position = b.position + pad
	_left.size = half - pad * Vector2(1.85, 2.0)
	_right.position = b.position + Vector2(half.x, 0) + pad * Vector2(0.85, 1.0)
	_right.size = half - pad * Vector2(1.85, 2.0)
	_close.add_theme_font_size_override("font_size", hud._fs(24))
	_close.size = Vector2(56, 56) * k
	_close.position = Vector2(minf(b.end.x + 4 * k, size.x - 60 * k), maxf(b.position.y - 30 * k, 6.0))
	queue_redraw()

func _label(s: String, px: float, col: Color, font: Font) -> Label:
	var l := Label.new()
	l.text = s
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", hud._fs(px))
	l.add_theme_color_override("font_color", col)
	return l

func _list(in_: ScrollContainer) -> VBoxContainer:
	for c in in_.get_children():
		if c is VBoxContainer:
			in_.remove_child(c)
			c.queue_free()
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", int(14 * _k()))
	in_.add_child(v)
	return v

func _fill() -> void:
	var e = hud.engine
	var head: Font = hud.title_font()
	var body: Font = hud.body_font()
	var l := _list(_left)
	l.add_child(_label(tr(Text.UI["missions"]), 25, RED, head))
	l.add_child(_label(tr(Text.MISSIONS.get(e.mission, Text.UI["no_mission"])), 23, INK, body))
	var gap := Control.new()
	gap.custom_minimum_size.y = 10 * _k()
	l.add_child(gap)
	l.add_child(_label(tr(Text.UI["items"]), 25, RED, head))
	if e.items.is_empty():
		l.add_child(_label(tr(Text.UI["items_empty"]), 20, Color(INK, 0.7), body))
	for id in e.items:
		_item(l, str(id), e, body)
	var r := _list(_right)
	r.add_child(_label(tr(Text.UI["journal"]), 25, RED, head))
	if e.journal.is_empty():
		r.add_child(_label(tr(Text.UI["journal_empty"]), 20, Color(INK, 0.7), body))
	for i in range(e.journal.size() - 1, -1, -1):
		var newest: bool = i == e.journal.size() - 1
		r.add_child(_label(tr(entry(str(e.journal[i]))), 20, INK if newest else Color(INK, 0.86), body))
		if i > 0:
			var line := ColorRect.new()
			line.color = Color(INK, 0.16)
			line.custom_minimum_size.y = maxf(1.0, _k())
			r.add_child(line)

func _item(l: VBoxContainer, id: String, e, body: Font) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(12 * _k()))
	l.add_child(row)
	var card_id := Cards.for_item(id, e)
	if card_id != "":
		var tex := Cards.art(str(Cards.card(card_id).get("art", "")))
		if tex != null:
			var b := TextureButton.new()              # the picture opens the thing itself, close up
			b.texture_normal = tex
			b.ignore_texture_size = true
			b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_COVERED
			b.custom_minimum_size = Vector2(104, 104) * _k()
			b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			b.focus_mode = Control.FOCUS_NONE
			b.tooltip_text = tr(SceneText.UI["items_look"])
			b.pressed.connect(hud.card_requested.emit.bind(card_id))
			row.add_child(b)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	v.add_child(_label(tr(str(Text.ITEMS.get(id, {}).get("name", id))), 21, INK, hud.title_font()))
	v.add_child(_label(tr(item_desc(id, e)), 18, Color(INK, 0.86), body))

## An item's description (English): the first variant whose flag is set, else the plain one.
static func item_desc(id: String, e) -> String:
	var it: Dictionary = Text.ITEMS.get(id, {})
	for v in (it.get("variants", []) as Array):
		if e != null and e.has_flag(str(v[0])):
			return str(v[1])
	return str(it.get("desc", id))

static func entry(id: String) -> String:
	if Text.CLUES.has(id):
		return Text.CLUES[id]["journal"]
	return Text.JOURNAL.get(id, id)

func _draw() -> void:
	var k := _k()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.015, 0.012, 0.012, 0.80))
	var b := _book()
	for i in 5:
		draw_rect(b.grow((16 + i * 5) * k), Color(0, 0, 0, 0.12))
	draw_rect(b.grow(13 * k), LEATHER)
	draw_rect(b.grow(9 * k), Color("d9a860", 0.55), false, 1.5 * k)
	for i in 4:                                       # the leaves under the open ones
		draw_rect(b.grow_individual((6 - i * 2) * k, 0, (6 - i * 2) * k, (6 - i * 2) * k), PAGE_EDGE.lerp(PAGE, i * 0.25))
	var mid := b.get_center().x
	var g := PAGE.darkened(0.42)
	var e := PAGE.darkened(0.10)
	for s in [-1.0, 1.0]:
		var out := b.position.x if s < 0 else b.end.x
		var near: float = mid + s * b.size.x * 0.075
		draw_polygon(PackedVector2Array([Vector2(near, b.position.y), Vector2(out, b.position.y), Vector2(out, b.end.y), Vector2(near, b.end.y)]), PackedColorArray([PAGE, e, e.darkened(0.06), PAGE.darkened(0.03)]))
		draw_polygon(PackedVector2Array([Vector2(mid, b.position.y), Vector2(near, b.position.y), Vector2(near, b.end.y), Vector2(mid, b.end.y)]), PackedColorArray([g, PAGE, PAGE.darkened(0.03), g]))
	var r := RandomNumberGenerator.new()              # foxing: old brown specks
	r.seed = 7
	for i in 26:
		var p := b.position + Vector2(r.randf(), r.randf()) * b.size
		draw_rect(Rect2(p, Vector2.ONE * r.randf_range(1.0, 3.0) * k), Color(0.35, 0.22, 0.10, r.randf_range(0.10, 0.28)))
