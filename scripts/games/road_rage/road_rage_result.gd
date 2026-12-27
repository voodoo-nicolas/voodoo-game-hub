extends Control

## Road Rage: the card after a race, a cup or a bonus round (out of road_rage_game.gd 2026-12-26, redrawn like a race
## broadcast): the finishing order as slanted strips, yours in gold; after a cup the trophy you won stands beside it.

const S = preload("res://scripts/games/road_rage/road_rage_style.gd")
const T = preload("res://scripts/games/road_rage/road_rage_tiles.gd")

var game
var head := ""
var note := ""
var lines: Array = []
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

## The card once more from the start (it waited for the podium). The stage shows through behind it.
func show_again() -> void:
	visible = true
	t = 0.0
	queue_redraw()

func _process(d: float) -> void:
	if visible:
		t += d
		if t < 1.2 or trophy != "":
			queue_redraw()

func _place() -> void:
	if next_btn == null:
		return
	# upright: the list takes the full width, the buttons go under it; else list left, buttons right
	_up = size.y > size.x
	var w := minf(size.x * (0.8 if _up else 0.36), 480.0)
	var x := size.x * (0.5 if _up else 0.75) - w / 2.0
	var y := size.y * (0.82 if _up else 0.7)
	next_btn.position = Vector2(x, y)
	next_btn.size = Vector2(w, 96)
	home_btn.position = Vector2(x, y + 104.0)
	home_btn.size = Vector2(w - 24.0, 72)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.08, 0.78 if game.podium == null else 0.5))
	var tone: Color = S.accent(game.world._voodoo())
	var u := clampf(size.y / 720.0, 0.6, 1.4) if not _up else clampf(size.x / 620.0, 0.6, 1.4)
	# the head: a strip across the top with a chequered end
	var hh := 84.0 * u
	var hy := size.y * 0.06
	var hw := size.x * (0.94 if _up else 0.62)
	S.fill(self, S.strip(Rect2(0, hy, hw - hh * 0.5, hh), false, true), Color(0.035, 0.05, 0.13, 0.96))
	S.chequers(self, Rect2(hw - hh * 0.46, hy, hh * 0.6, hh), 3, 5, Color.WHITE, Color("14121c"))
	S.fill(self, S.strip(Rect2(0, hy + hh, hw * 0.5, 6.0 * u), false, true), S.RED)
	S.text(self, Vector2(size.x * 0.05, hy + hh * 0.7), head.to_upper(), int(50 * u), Color.WHITE, hw - hh * 0.9 - size.x * 0.05)
	# the places
	var x0 := size.x * 0.05
	var lw := size.x * (0.9 if _up else 0.47)
	var list_h := size.y * (0.5 if _up else 0.7)
	var top := hy + hh + 26.0 * u
	if _up and (trophy != "" or note != ""):      # the trophy (or the word) stands over the list
		var th := size.y * (0.22 if trophy != "" else 0.06)
		_prize(Rect2(size.x * 0.1, top, size.x * 0.8, th), u, tone)
		top += th + 10.0
		list_h = size.y * 0.8 - top
	var row := minf(74.0 * u, list_h / maxf(lines.size(), 1.0))
	var y := top
	for i in lines.size():
		var l: Dictionary = lines[i]
		var slide := (1.0 - smoothstep(0.0, 1.0, clampf(t * 4.0 - i * 0.35, 0.0, 1.0))) * -size.x * 0.4      # one after the other they shoot in
		var fs := int(row * 0.46)
		if int(l.id) >= 0:
			var mine: bool = game.is_mine(int(l.id))
			var col: Color = game.kart_color(int(l.id))
			var r := Rect2(x0 + slide, y, lw - row * 0.3, row * 0.86)
			S.fill(self, S.strip(r), Color(0.07, 0.12, 0.23, 0.95) if not mine else Color("8a5d00"), Color(0.05, 0.08, 0.16, 0.7) if not mine else Color("3a2600"))
			S.fill(self, S.strip(Rect2(r.position.x, y, row * 0.86, r.size.y)), S.GOLD if int(l.place) == 1 else (Color("dfe6ee") if int(l.place) == 2 else (Color("e08a4a") if int(l.place) == 3 else Color("2b3a58"))))
			S.text(self, Vector2(r.position.x + row * 0.06, y + row * 0.62), str(int(l.place)), int(fs * 1.15), Color("14121c") if int(l.place) <= 3 else Color.WHITE, row * 0.86, HORIZONTAL_ALIGNMENT_CENTER, 0)
			S.fill(self, S.strip(Rect2(r.position.x + row * 0.98, y + row * 0.16, row * 0.2, row * 0.54)), col)
			S.text(self, Vector2(r.position.x + row * 1.45, y + row * 0.6), game.kart_name(int(l.id)), fs, S.GOLD if mine else Color.WHITE, lw * 0.62 - row * 1.45)
			S.text(self, Vector2(r.position.x + lw * 0.62, y + row * 0.6), str(l.text), fs, S.GOLD if mine else Color.WHITE, lw * 0.36 - row * 0.3, HORIZONTAL_ALIGNMENT_RIGHT)
		else:
			S.text(self, Vector2(x0 + 10.0 + slide, y + row * 0.62), str(l.text), int(fs * 0.86), S.GOLD if l.has("gold") else Color(1, 1, 1, 0.85), lw)
		y += row
	if not _up:
		_prize(Rect2(size.x * 0.56, size.y * 0.08, size.x * 0.38, size.y * 0.58), u, tone)

## The trophy in its cone of light, and the word over it ("GOLD TROPHY!").
func _prize(r: Rect2, u: float, _tone: Color) -> void:
	var c := r.get_center()
	if trophy != "":
		var foot := Vector2(c.x, r.end.y - 46.0 * u)
		draw_polygon(PackedVector2Array([Vector2(c.x - r.size.x * 0.08, 0), Vector2(c.x + r.size.x * 0.08, 0), foot + Vector2(r.size.x * 0.42, 0), foot - Vector2(r.size.x * 0.42, 0)]), PackedColorArray([Color(1, 0.95, 0.75, 0.32), Color(1, 0.95, 0.75, 0.32), Color(1, 0.9, 0.6, 0.0), Color(1, 0.9, 0.6, 0.0)]))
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
					for d in [Vector2(1, 0), Vector2(0, 1)]:
						draw_line(p - d * s, p + d * s, Color.WHITE, 3.0)
	if note != "":
		S.text(self, Vector2(r.position.x, r.end.y - 6.0 * u if trophy != "" else c.y + 14.0 * u), note, int(40 * u), S.GOLD, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
