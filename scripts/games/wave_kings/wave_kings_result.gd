extends Control

## Wave Kings: the card after a race, a cup or a run: the finishing order as waves that slide in one after the other,
## yours in light blue; after a cup the trophy you won stands beside it.

const S = preload("res://scripts/games/wave_kings/wave_kings_style.gd")
const T = preload("res://scripts/games/wave_kings/wave_kings_tiles.gd")

var game
var head := ""
var note := ""
var lines: Array = []     # {"place", "id" (-1: only words), "text", "gold"}
var trophy := ""          # a picture's name, "" = none
var next_btn: Button
var home_btn: Button
var t := 0.0
var _up := false

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

func _ready() -> void:
	next_btn = S.RaceButton.make("go", "", game.on_next)
	add_child(next_btn)
	home_btn = Button.new()
	home_btn.text = "🏠 " + tr("Home")
	home_btn.focus_mode = Control.FOCUS_NONE
	home_btn.add_theme_font_size_override("font_size", 30)
	var none := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus"]:
		home_btn.add_theme_stylebox_override(st, none)
	home_btn.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	home_btn.add_theme_constant_override("outline_size", 8)
	home_btn.pressed.connect(game.on_result_home)
	add_child(home_btn)
	resized.connect(_place)

func show_lines(p_head: String, p_note: String, p_lines: Array, next_text: String, p_trophy: String = "") -> void:
	head = p_head
	note = p_note
	lines = p_lines
	trophy = p_trophy
	next_btn.say(next_text)
	next_btn.visible = next_text != ""
	visible = true
	t = 0.0
	_place()
	queue_redraw()

func _process(d: float) -> void:
	if visible:
		t += d
		if t < 1.6 or trophy != "":
			queue_redraw()

func _place() -> void:
	if next_btn == null:
		return
	# upright: the list takes the full width, the buttons go under it; else list left, buttons right
	_up = size.y > size.x
	var w := minf(size.x * (0.8 if _up else 0.36), 480.0)
	var x := size.x * (0.5 if _up else 0.77) - w / 2.0
	var y := size.y * (0.82 if _up else 0.7)
	next_btn.position = Vector2(x, y)
	next_btn.size = Vector2(w, 100)
	home_btn.position = Vector2(x, y + 108.0)
	home_btn.size = Vector2(w - 24.0, 72)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.05, 0.08, 0.8))
	var tone: Color = S.accent(game.world._voodoo())
	var u := clampf(size.y / 720.0, 0.6, 1.4) if not _up else clampf(size.x / 620.0, 0.6, 1.4)
	var hh := 84.0 * u
	var hy := size.y * 0.06
	var hw := size.x * (0.96 if _up else 0.62)
	S.fill(self, S.curl(Rect2(0, hy, hw, hh), hh * 0.6), Color(0.02, 0.12, 0.18, 0.97))
	S.wash(self, Rect2(size.x * 0.05, hy + hh + 6.0 * u, hw * 0.6, 18.0 * u), Color(tone, 0.75), t * 0.2 if t < 1.6 else 0.32)
	S.text(self, Vector2(size.x * 0.05, hy + hh * 0.7), head.to_upper(), int(50 * u), Color.WHITE, hw - hh * 0.9 - size.x * 0.05)
	var x0 := size.x * 0.05
	var lw := size.x * (0.9 if _up else 0.49)
	var top := hy + hh + 38.0 * u
	var list_h := size.y * 0.95 - top
	if _up:
		if trophy != "" or note != "":      # the trophy (or the word) stands over the list
			var th := size.y * (0.22 if trophy != "" else 0.06)
			_prize(Rect2(size.x * 0.1, top, size.x * 0.8, th), u)
			top += th + 10.0
		list_h = size.y * 0.8 - top
	var row := minf(74.0 * u, list_h / maxf(lines.size(), 1.0))
	var y := top
	for i in lines.size():
		var l: Dictionary = lines[i]
		var slide := (1.0 - smoothstep(0.0, 1.0, clampf(t * 4.0 - i * 0.35, 0.0, 1.0))) * -size.x * 0.5
		var fs := int(row * 0.46)
		if int(l.id) >= 0:
			var mine: bool = game.is_mine(int(l.id))
			var r := Rect2(x0 + slide, y, lw, row * 0.86)
			S.fill(self, S.curl(r, row * 0.4), Color(0.03, 0.15, 0.22, 0.95) if not mine else Color("0e8fb5"))
			var place := int(l.place)
			draw_rect(Rect2(r.position, Vector2(row * 0.9, r.size.y)), S.MEDALS[place - 1] if place <= 3 else Color("17506b"))
			S.text(self, Vector2(r.position.x, y + row * 0.62), str(place), int(fs * 1.15), Color("062030") if place <= 3 else Color.WHITE, row * 0.9, HORIZONTAL_ALIGNMENT_CENTER, 0)
			draw_rect(Rect2(r.position.x + row * 1.02, y + row * 0.16, row * 0.18, row * 0.54), game.boat_color(int(l.id)))
			S.text(self, Vector2(r.position.x + row * 1.42, y + row * 0.6), game.boat_name(int(l.id)), fs, Color.WHITE, lw * 0.62 - row * 1.45)
			S.text(self, Vector2(r.position.x + lw * 0.6, y + row * 0.6), str(l.text), fs, S.GOLD if mine else Color.WHITE, lw * 0.36 - row * 0.35, HORIZONTAL_ALIGNMENT_RIGHT)
		else:
			S.text(self, Vector2(x0 + 10.0 + slide, y + row * 0.62), str(l.text), int(fs * 0.86), S.GOLD if l.has("gold") else Color(1, 1, 1, 0.88), lw)
		y += row
	if not _up:
		_prize(Rect2(size.x * 0.58, size.y * 0.08, size.x * 0.38, size.y * 0.58), u)

## The trophy in the light, and the word over it ("GOLD TROPHY!").
func _prize(r: Rect2, u: float) -> void:
	var c := r.get_center()
	if trophy != "":
		var foot := Vector2(c.x, r.end.y - 46.0 * u)
		draw_polygon(PackedVector2Array([Vector2(c.x - r.size.x * 0.08, 0), Vector2(c.x + r.size.x * 0.08, 0), foot + Vector2(r.size.x * 0.42, 0), foot - Vector2(r.size.x * 0.42, 0)]), PackedColorArray([Color(1, 0.9, 0.65, 0.32), Color(1, 0.9, 0.65, 0.32), Color(1, 0.8, 0.5, 0.0), Color(1, 0.8, 0.5, 0.0)]))
		var tex := T.pic(trophy)
		if tex != null:
			var pop := 1.0 + 0.25 * maxf(0.0, 1.0 - t * 2.5)
			var h := (foot.y - r.position.y) * pop
			var w := h * tex.get_width() / tex.get_height()
			draw_texture_rect(tex, Rect2(foot.x - w / 2.0, foot.y - h, w, h), false)
			for i in 4:      # glints
				var g := fmod(t * 0.6 + i * 0.6, 2.4)
				if g < 1.0:
					var p := foot + Vector2(sin(i * 2.4) * w * 0.3, -h * (0.35 + 0.15 * i))
					var s := h * 0.05 * sin(g * PI)
					var star := PackedVector2Array()
					for k in 8:
						star.append(p + Vector2.from_angle(k * PI / 4.0) * s * (1.3 if k % 2 == 0 else 0.32))
					if s > 1.0:
						draw_colored_polygon(star, Color(1.0, 0.98, 0.86))
	if note != "":
		S.text(self, Vector2(r.position.x, r.end.y - 6.0 * u if trophy != "" else c.y + 14.0 * u), note, int(40 * u), S.GOLD, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
