extends Control

## The Hunt: the end of a hunt. What you took and where you hit it, the points, the goals reached; one green button.

const Data = preload("res://scripts/games/sniper_hold/sniper_hold_data.gd")
const GOLD := Color("ffc857")
const BONE := Color("f6ecd6")
const RED := Color("ff5a48")
const GO := Color("2bd46a")
const INK := Color("07090c")

var game
var head := ""
var head_col := GOLD
var lines: Array = []            # [left, right, colour]
var total := 0
var note := ""
var shown := 0.0
var again: Button
var shop: Button
var home_btn: Button

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

func _ready() -> void:
	again = Button.new()
	again.name = "Next"
	again.focus_mode = Control.FOCUS_NONE
	again.add_theme_font_size_override("font_size", 38)
	for st in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = GO if st != "pressed" else GO.darkened(0.2)
		sb.set_corner_radius_all(52)
		again.add_theme_stylebox_override(st, sb)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		again.add_theme_color_override(k, INK)
	again.pressed.connect(game.on_again)
	add_child(again)
	shop = _word(game.on_shop)
	home_btn = _word(game.on_home)
	resized.connect(_place)

func _word(cb: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 30)
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.add_theme_color_override("font_hover_color", GOLD)
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	b.add_theme_constant_override("outline_size", 8)
	b.pressed.connect(cb)
	add_child(b)
	return b

static func goal_text(node: Node, region: String, i: int) -> String:
	var g: Dictionary = Data.GOALS[region][i]
	match g.k:
		"take":
			return node.tr("%s: take %d") % [node.tr(Data.animal(g.a).name), int(g.n)]
		"organ":
			return node.tr("%s shots: %d") % [node.tr(Data.ORGANS[g.o].name), int(g.n)]
		"far":
			return node.tr("A vital hit from %d m") % int(g.m)
		"calm":
			return node.tr("Animals that never noticed you: %d") % int(g.n)
	return node.tr("One of every kind")

func open(e, done: Dictionary, was_best: int) -> void:
	lines.clear()
	for c in e.bag:
		lines.append(["%s  ·  %s  ·  %d m" % [tr(Data.animal(c.id).name), tr(Data.ORGANS[c.organ].name), int(c.d)], "+%d" % int(c.pts), BONE])
	if e.fined > 0:
		lines.append([tr("Protected animal"), "-%d" % e.fined, RED])
	elif e.why == "charged" and e.bag.size() > 0:
		lines.append([tr("Run down: you keep 70%"), "", RED])
	for i in done.goals:
		lines.append([goal_text(self, Data.REGIONS[e.region].id, i), "+%d" % Data.GOAL_POINTS[i], GOLD])
	total = maxi(e.points, 0) + int(done.goal_pts)
	head = tr("NICE HUNT") if e.bag.size() > 0 and e.fined == 0 else (tr("PROTECTED") if e.fined > 0 else tr("NOTHING TODAY"))
	head_col = GOLD if e.bag.size() > 0 and e.fined == 0 else (RED if e.fined > 0 else BONE)
	note = tr("New best!") if done.best and was_best > 0 else tr("%d points in your purse") % game.progress.points()
	if e.fined > 0:
		note = tr("Look at the name in the scope before you shoot.")
	elif e.bag.is_empty():
		note = tr("Follow the tracks, against the wind.")
	again.text = tr("HUNT AGAIN")
	shop.text = tr("Shop").to_upper() + (" •" if game.progress.can_afford_any() else "")
	home_btn.text = "🏠 " + tr("Home")
	shown = 0.0
	visible = true
	_place()

func _process(dt: float) -> void:
	if visible:
		shown += dt
		if shown < 3.0:
			queue_redraw()

func _col() -> Rect2:
	if size.x > size.y * 1.1:
		var w := minf(size.x * 0.50, 660.0)
		return Rect2(size.x * 0.965 - w, size.y * 0.06, w, size.y * 0.89)
	var w2 := minf(size.x - 60.0, 640.0)
	return Rect2((size.x - w2) / 2.0, size.y * 0.30, w2, size.y * 0.66)

func _place() -> void:
	if again == null:
		return
	var c := _col()
	again.size = Vector2(c.size.x, 92)
	again.position = Vector2(c.position.x, c.end.y - 92 - 66)
	again.set_meta("go", true)
	again.custom_minimum_size = again.size
	if is_instance_valid(game.home):
		game.home.dress_play(again)                              # the same look as PLAY, START and RESUME
	shop.size = Vector2(c.size.x * 0.5, 66)
	shop.position = Vector2(c.position.x, c.end.y - 62)
	home_btn.size = Vector2(c.size.x * 0.5, 66)
	home_btn.position = Vector2(c.position.x + c.size.x * 0.5, c.end.y - 62)
	queue_redraw()

func _draw() -> void:
	var c := _col()
	var f := get_theme_default_font()
	var wide := size.x > size.y * 1.1
	var ink := Color(0.03, 0.05, 0.04)
	var c0 := Color(ink, 0.0)
	var c1 := Color(ink, 0.86)
	var a := Rect2(c.position.x - size.x * 0.20, 0, size.x * 0.18, size.y) if wide else Rect2(0, size.y * 0.16, size.x, size.y * 0.14)
	draw_polygon(PackedVector2Array([a.position, Vector2(a.end.x, a.position.y), a.end, Vector2(a.position.x, a.end.y)]), PackedColorArray([c0, c1, c1, c0] if wide else [c0, c0, c1, c1]))
	draw_rect(Rect2(a.end.x, 0, size.x, size.y) if wide else Rect2(0, a.end.y, size.x, size.y), c1)
	var fs := 72
	while fs > 20 and f.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > c.size.x:
		fs -= 2
	var y := c.position.y + 50.0
	draw_string_outline(f, Vector2(c.position.x, y), head, HORIZONTAL_ALIGNMENT_CENTER, c.size.x, fs, 14, Color(0, 0, 0, 0.85))
	draw_string(f, Vector2(c.position.x, y), head, HORIZONTAL_ALIGNMENT_CENTER, c.size.x, fs, head_col)
	y += 56.0
	var k := smoothstep(0.2, 1.4, shown)
	draw_string(f, Vector2(c.position.x, y), "%d" % int(total * k), HORIZONTAL_ALIGNMENT_CENTER, c.size.x, 56, BONE)
	y += 28.0
	var ns := 23
	while ns > 13 and f.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, ns).x > c.size.x:
		ns -= 1
	draw_string(f, Vector2(c.position.x, y), note, HORIZONTAL_ALIGNMENT_CENTER, c.size.x, ns, Color(BONE, 0.8))
	var room := again.position.y - y - 16.0
	var row := clampf(room / maxf(1.0, lines.size()), 18.0, 44.0)
	y += row + 2.0
	var ls := int(row * 0.68)
	for i in lines.size():
		var l: Array = lines[i]
		var on := clampf(shown * 4.0 - i * 0.6, 0.0, 1.0)
		var s := ls
		while s > 11 and f.get_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > c.size.x * 0.80:
			s -= 1
		draw_string(f, Vector2(c.position.x, y), l[0], HORIZONTAL_ALIGNMENT_LEFT, c.size.x * 0.82, s, Color(l[2], on))
		draw_string(f, Vector2(c.position.x + c.size.x * 0.80, y), l[1], HORIZONTAL_ALIGNMENT_RIGHT, c.size.x * 0.20, ls, Color(GOLD if l[2] != RED else RED, on))
		y += row
