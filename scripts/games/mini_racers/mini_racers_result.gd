extends Control

## Mini Racers: the card after a race, a cup or a Coin Rush: a page from a notepad with the order in handwriting-sized
## rows, yours on a gold sticker; after a cup the thimble you won stands beside it.

const S = preload("res://scripts/games/mini_racers/mini_racers_style.gd")
const T = preload("res://scripts/games/mini_racers/mini_racers_tiles.gd")

var game
var head := ""
var note := ""
var lines: Array = []
var trophy := ""          # gold / silver / bronze, "" = none
var next_btn: Button
var home_btn: Button
var t := 0.0
var _up := false

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

func _ready() -> void:
	next_btn = S.ToyButton.make("ruler", "", game.on_next)
	add_child(next_btn)
	home_btn = Button.new()
	home_btn.text = "🏠 " + tr("Home")
	home_btn.focus_mode = Control.FOCUS_NONE
	home_btn.add_theme_font_override("font", S.font(home_btn))
	home_btn.add_theme_font_size_override("font_size", 32)
	for st in ["normal", "hover", "pressed", "focus"]:
		home_btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	home_btn.add_theme_color_override("font_color", Color.WHITE)
	home_btn.add_theme_color_override("font_outline_color", S.INK)
	home_btn.add_theme_constant_override("outline_size", 9)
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
		if t < 1.4 or trophy != "":
			queue_redraw()

func _place() -> void:
	if next_btn == null:
		return
	_up = size.y > size.x      # upright: the list takes the width, the buttons go under it; else list left, buttons right
	var w := minf(size.x * (0.8 if _up else 0.34), 460.0)
	var x := size.x * (0.5 if _up else 0.78) - w / 2.0
	var y := size.y * (0.82 if _up else 0.7)
	next_btn.position = Vector2(x, y)
	next_btn.size = Vector2(w, 98)
	home_btn.position = Vector2(x, y + 106.0)
	home_btn.size = Vector2(w, 72)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.09, 0.05, 0.14, 0.62 if game.podium == null else 0.4))
	var skull: bool = game.world.skull()
	next_btn.skull = skull
	var u := clampf(size.y / 720.0, 0.6, 1.4) if not _up else clampf(size.x / 620.0, 0.6, 1.4)
	var ink: Color = S.ink(skull)
	var x0 := size.x * (0.05 if _up else 0.045)
	var pw := size.x * (0.9 if _up else 0.53)
	var top := size.y * 0.05
	var ph := size.y * (0.74 if _up else 0.9)
	var drop := (1.0 - smoothstep(0.0, 1.0, clampf(t * 3.2, 0.0, 1.0))) * -size.y * 0.5
	var page := Rect2(x0, top + drop, pw, ph)
	draw_style_box(S.box(S.paper(skull).lightened(0.3 if not skull else 0.0), 10.0, Color.TRANSPARENT, 0.0, 14.0), page)
	S.tape(self, Rect2(page.get_center().x - 80.0 * u, page.position.y - 16.0 * u, 160.0 * u, 32.0 * u), S.TAPE, -0.03)
	var hh := 80.0 * u
	S.text(self, Vector2(page.position.x + 20.0 * u, page.position.y + hh * 0.84), head, int(46 * u), S.accent(skull).darkened(0.06 if not skull else 0.0), pw - 40.0 * u, HORIZONTAL_ALIGNMENT_CENTER, 0, true)
	draw_line(page.position + Vector2(24.0 * u, hh * 1.1), Vector2(page.end.x - 24.0 * u, page.position.y + hh * 1.1), Color(ink, 0.25), 3.0)
	var y := page.position.y + hh * 1.28
	if _up and (trophy != "" or note != ""):
		var th := size.y * (0.2 if trophy != "" else 0.06)
		_prize(Rect2(page.position.x, y, pw, th), u, true)
		y += th + 8.0
	var row := minf(72.0 * u, (page.end.y - 16.0 * u - y) / maxf(lines.size(), 1.0))
	for i in lines.size():
		var l: Dictionary = lines[i]
		var a := clampf(t * 5.0 - 1.2 - i * 0.35, 0.0, 1.0)
		var slide := (1.0 - smoothstep(0.0, 1.0, a)) * -40.0
		var fs := int(row * 0.48)
		var lx := page.position.x + 22.0 * u + slide
		var lw := pw - 44.0 * u
		if a <= 0.0:
			y += row
			continue
		if int(l.id) >= 0:
			var mine: bool = game.is_mine(int(l.id))
			if mine:
				S.plain(self, Rect2(lx - 6.0, y, lw + 12.0, row * 0.9), Color(S.GOLD, a), row * 0.3)
			var place := int(l.place)
			var c := Vector2(lx + row * 0.45, y + row * 0.45)
			draw_circle(c, row * 0.36, Color(S.INK, a))
			draw_circle(c, row * 0.3, Color(T.METALS[place - 1] if place <= 3 else Color("e9e2d0"), a))
			S.text(self, c + Vector2(-row * 0.4, row * 0.16), str(place), int(fs * 0.95), Color(S.INK, a), row * 0.8, HORIZONTAL_ALIGNMENT_CENTER, 0)
			draw_circle(Vector2(lx + row * 1.12, y + row * 0.45), row * 0.17, Color(S.INK, a))
			draw_circle(Vector2(lx + row * 1.12, y + row * 0.45), row * 0.13, Color(game.kart_color(int(l.id)), a))
			var word := Color(S.INK if mine else ink, a)
			S.text(self, Vector2(lx + row * 1.5, y + row * 0.62), game.kart_name(int(l.id)), fs, word, lw * 0.64 - row * 1.5, HORIZONTAL_ALIGNMENT_LEFT, 0)
			S.text(self, Vector2(lx + lw * 0.62, y + row * 0.62), str(l.text), fs, word, lw * 0.36, HORIZONTAL_ALIGNMENT_RIGHT, 0)
		else:
			S.text(self, Vector2(lx + 8.0, y + row * 0.62), str(l.text), int(fs * 0.86), Color(S.accent(skull).darkened(0.2 if not skull else 0.0) if l.has("gold") else ink, a * (1.0 if l.has("gold") else 0.8)), lw - 16.0, HORIZONTAL_ALIGNMENT_LEFT, 0)
		y += row
	if not _up:
		_prize(Rect2(size.x * 0.6, size.y * 0.06, size.x * 0.36, size.y * 0.58), u, false)

## The thimble with a turning burst of light behind it, and the word under it ("GOLD THIMBLE!").
func _prize(r: Rect2, u: float, on_paper: bool) -> void:
	var c := r.get_center()
	if trophy != "":
		var h := r.size.y * (0.78 if not on_paper else 0.7) * (1.0 + 0.25 * maxf(0.0, 1.0 - t * 2.0))
		var mid := Vector2(c.x, r.position.y + r.size.y * 0.42)
		for q in 14:
			var a := TAU * q / 14.0 + t * 0.25
			draw_colored_polygon(PackedVector2Array([mid, mid + Vector2.from_angle(a - 0.11) * h * 0.72, mid + Vector2.from_angle(a + 0.11) * h * 0.72]), Color(1.0, 0.85, 0.3, 0.4))
		T.thimble(self, Vector2(c.x, r.position.y + r.size.y * 0.84), h, ["gold", "silver", "bronze"].find(trophy))
	if note != "":
		S.text(self, Vector2(r.position.x, r.end.y - 4.0 * u if trophy != "" else c.y + 14.0 * u), note, int(42 * u), S.GOLD if not on_paper else S.TANG, r.size.x, HORIZONTAL_ALIGNMENT_CENTER, -1.0 if not on_paper else 0.0, true)
