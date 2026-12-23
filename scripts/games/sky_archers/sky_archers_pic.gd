extends Button

## Archery Clash 2D: a button without a box (STANDARDS §19f): a painted picture with its name underneath, a
## price with a coin, a count, a glowing line under the picked one. Used by the arrow row, the supplies, the
## Landing, the Armory and the result card. Pictures: art/icons.webp (tools/sky_archers_art.py).

const Figure = preload("res://scripts/games/sky_archers/sky_archers_figure.gd")
const TEX := preload("res://games/sky_archers/art/icons.webp")
const ICONS := ["arrow", "fire", "ice", "blast", "shield", "triple", "repair", "bow", "arm", "heart", "coin", "levels", "armory", "records", "options", "lock", "again"]
const CELL := 128.0
const GOLD := Color("ffd23a")

var icon_name := "arrow"
var caption := ""
var note := ""          # small count on the picture ("x3")
var price := -1         # -1 = no price line
var picked := false
var off := false        # cannot be used now: greyed, still readable
var pulse := false      # worth a tap now: breathes
var col := Color("ff8a1e")
var t := 0.0
var _press := 0.0

func _init(p_icon: String = "arrow", p_caption: String = "", p_col: Color = Color("ff8a1e")) -> void:
	icon_name = p_icon
	caption = p_caption
	col = p_col
	focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(st, StyleBoxEmpty.new())
	button_down.connect(_on_down)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)

func _on_down() -> void:
	_press = 1.0

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	t += delta
	if pulse or _press > 0.0:
		_press = maxf(0.0, _press - delta * 5.0)
		queue_redraw()

## Sets what it shows; redraws only when something changed.
func show_state(p_caption: String, p_note: String, p_price: int, p_off: bool, p_picked: bool, p_pulse: bool) -> void:
	if p_caption == caption and p_note == note and p_price == price and p_off == off and p_picked == picked and p_pulse == pulse:
		return
	caption = p_caption
	note = p_note
	price = p_price
	off = p_off
	picked = p_picked
	pulse = p_pulse
	queue_redraw()

static func icon_rect(n: String) -> Rect2:
	return Rect2(maxi(0, ICONS.find(n)) * CELL, 0, CELL, CELL)

static func put(ci: CanvasItem, n: String, r: Rect2, mod: Color = Color.WHITE) -> void:
	ci.draw_texture_rect_region(TEX, r, icon_rect(n), mod)

static func fit(f: Font, s: String, fs: int, w: float) -> int:
	while fs > 10 and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		fs -= 1
	return fs

static func write(ci: CanvasItem, at: Vector2, s: String, w: float, fs: int, c: Color, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var f := ThemeDB.fallback_font
	fs = fit(f, s, fs, w)
	ci.draw_string_outline(f, at, s, align, w, fs, maxi(4, fs / 4), Color(0.02, 0.03, 0.08, 0.85 * c.a))
	ci.draw_string(f, at, s, align, w, fs, c)

## "coin 300" centred on (cx, base line).
static func price_text(ci: CanvasItem, cx: float, base: float, n: int, fs: int, c: Color, a: float = 1.0) -> void:
	var f := ThemeDB.fallback_font
	var w := f.get_string_size(str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var ic := fs * 1.05
	var x := cx - (w + ic + 5.0) * 0.5
	put(ci, "coin", Rect2(x, base - fs * 0.88, ic, ic), Color(1, 1, 1, a))
	write(ci, Vector2(x + ic + 5.0, base), str(n), w + 4.0, fs, c, HORIZONTAL_ALIGNMENT_LEFT)

func _draw() -> void:
	var s := size
	if s.x < 8.0 or s.y < 8.0:
		return
	var a := 0.45 if off else 1.0
	var lines := 1 + int(price >= 0)
	var fs := int(clampf(s.y * 0.19, 13.0, 30.0))
	var ih := s.y - lines * fs * 1.2 - 8.0
	var side := minf(ih, s.x)
	var beat := (1.0 + 0.06 * sin(t * 5.0)) if pulse and not off else 1.0
	side *= beat * (1.0 - 0.14 * _press) * (1.05 if is_hovered() and not off else 1.0)
	var c := Vector2(s.x * 0.5, ih * 0.5 + 2.0)
	if picked or pulse:
		var g := side * 1.5
		draw_texture_rect(Figure.glow_tex(), Rect2(c - Vector2(g, g) * 0.5, Vector2(g, g)), false, Color(col, 0.5 if picked else 0.3))
	put(self, icon_name, Rect2(c - Vector2(side, side) * 0.5, Vector2(side, side)), Color(a, a, a, 0.6 if off else 1.0))
	if note != "":
		write(self, Vector2(s.x * 0.5, c.y + side * 0.5), note, s.x * 0.5, int(fs * 1.1), GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	var y := ih + 4.0 + fs
	write(self, Vector2(0, y), caption, s.x, fs, Color(1, 1, 1, 0.6 if off else 1.0))
	if price >= 0:
		price_text(self, s.x * 0.5, y + fs * 1.2, price, fs, GOLD if not off else Color(1, 1, 1, 0.6), 0.6 if off else 1.0)
	if picked:
		draw_rect(Rect2(s.x * 0.2, y + 5.0, s.x * 0.6, 4.0), col)
