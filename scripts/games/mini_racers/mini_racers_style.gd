extends RefCounted

## Mini Racers: the look of everything that is not 3D: things you find round a house. Paper stickers with a white rim,
## strips of masking tape, instant photos, fat toy buttons, wallpaper behind the menus. Used by the race screen
## (mini_racers_hud.gd), the result card and every menu screen, so they are all one thing.
## Letters: Titan One (the title), Concert One (the rest): games/mini_racers/fonts/, OFL.

const INK := Color("2a2440")
const PAPER := Color("fff6df")
const SKY := Color("3fb2ff")
const GOLD := Color("ffc81e")
const TANG := Color("ff7a3c")
const RED := Color("e8404f")
const GO := Color("46c25a")
const PLAY := Color("3a9bf0")   # START / NEXT (STANDARDS §9.8a: never the big green button); a toy blue beside the yellow ruler
const TAPE := Color("f3e2b0")
const NIGHT := Color("191129")
const LIME := Color("7cff4a")

static var _fonts := {}
static var _boxes := {}

static func font(c: Control, big: bool = false) -> Font:
	var path := "res://games/mini_racers/fonts/%s.ttf" % ("title" if big else "menu")
	if not _fonts.has(path):
		if not ResourceLoader.exists(path):
			return c.get_theme_default_font()
		var f := FontVariation.new()
		f.base_font = load(path)
		f.fallbacks = [c.get_theme_default_font()]
		_fonts[path] = f
	return _fonts[path]

## One line, made smaller until it fits `w` (w < 0: any width). Returns the size used. `at` = the baseline.
static func text(c: Control, at: Vector2, txt: String, fs: int, col: Color, w: float = -1.0, al := HORIZONTAL_ALIGNMENT_LEFT, edge: float = -1.0, big: bool = false) -> int:
	var f := font(c, big)
	while w > 0.0 and fs > 11 and f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		fs -= 1
	var o := int(maxf(4.0, fs * 0.2)) if edge < 0.0 else int(edge)
	if o > 0:
		c.draw_string_outline(f, at, txt, al, w, fs, o, Color(INK, col.a * 0.95))
	c.draw_string(f, at, txt, al, w, fs, col)
	return fs

static func wide(c: Control, txt: String, fs: int, big: bool = false) -> float:
	return font(c, big).get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x

static func accent(skull: bool) -> Color:
	return LIME if skull else TANG

static func paper(skull: bool) -> Color:
	return PAPER if not skull else Color("2a1c44")

static func ink(skull: bool) -> Color:
	return INK if not skull else Color("e6ffd8")

## A rounded box as a style (drawn in one call, unlike polygons).
static func box(col: Color, rad: float, rim: Color = Color.TRANSPARENT, rim_w: float = 0.0, shade: float = 0.0) -> StyleBoxFlat:
	var key := "%s|%d|%s|%d|%d" % [col.to_html(), int(rad), rim.to_html(), int(rim_w), int(shade)]
	if not _boxes.has(key):
		if _boxes.size() > 600:
			_boxes.clear()
		var b := StyleBoxFlat.new()
		b.bg_color = col
		b.set_corner_radius_all(int(rad))
		b.set_border_width_all(int(rim_w))
		b.border_color = rim
		b.shadow_color = Color(0.05, 0.02, 0.1, 0.32)
		b.shadow_size = int(shade)
		b.shadow_offset = Vector2(0, shade * 0.6)
		_boxes[key] = b
	return _boxes[key]

## A sticker: coloured, with a white rim and a soft shadow.
static func sticker(c: CanvasItem, r: Rect2, col: Color, rad: float = -1.0, rim: float = 4.0, rim_col: Color = Color.WHITE) -> void:
	c.draw_style_box(box(col, minf(r.size.x, r.size.y) * 0.32 if rad < 0.0 else rad, rim_col, rim, 7.0), r)

static func plain(c: CanvasItem, r: Rect2, col: Color, rad: float) -> void:
	c.draw_style_box(box(col, rad), r)

## A strip of masking tape: torn at both ends. `tilt` in radians round its middle.
static func tape(c: CanvasItem, r: Rect2, col: Color = TAPE, tilt: float = 0.0) -> void:
	var pts := PackedVector2Array()
	var o := r.get_center()
	var n := 4
	var tooth := minf(5.0, r.size.y * 0.12)
	for i in n + 1:
		pts.append(Vector2(r.position.x + (tooth if i % 2 == 0 else 0.0), r.end.y - r.size.y * i / n))
	for i in n + 1:
		pts.append(Vector2(r.end.x - (tooth if i % 2 == 0 else 0.0), r.position.y + r.size.y * i / n))
	if tilt != 0.0:
		for i in pts.size():
			pts[i] = o + (pts[i] - o).rotated(tilt)
	var low := pts.duplicate()
	for i in low.size():
		low[i] += Vector2(1.5, 3.0)
	c.draw_colored_polygon(low, Color(0.05, 0.02, 0.1, 0.25 * col.a))
	c.draw_colored_polygon(pts, col)

## Chequers in straight rows.
static func chequers(c: CanvasItem, r: Rect2, cols: int, rows: int, a: Color, b: Color) -> void:
	var s := Vector2(r.size.x / cols, r.size.y / rows)
	for y in rows:
		for x in cols:
			c.draw_rect(Rect2(r.position + Vector2(x * s.x, y * s.y), s + Vector2(0.5, 0.5)), a if (x + y) % 2 == 0 else b)

## The shop's money: a shirt button of brass, four holes in it.
static func coin(c: CanvasItem, at: Vector2, r: float) -> void:
	c.draw_circle(at, r, GOLD.darkened(0.5))
	c.draw_circle(at, r * 0.86, GOLD)
	c.draw_circle(at, r * 0.62, GOLD.darkened(0.16))
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			c.draw_circle(at + Vector2(x, y) * r * 0.22, r * 0.13, GOLD.darkened(0.62))

static func lock(c: CanvasItem, at: Vector2, r: float, col: Color) -> void:
	c.draw_arc(at - Vector2(0, r * 0.2), r * 0.5, PI, TAU, 14, col, r * 0.24, true)
	plain(c, Rect2(at + Vector2(-r * 0.76, -r * 0.24), Vector2(r * 1.52, r * 1.16)), col, r * 0.25)
	c.draw_circle(at + Vector2(0, r * 0.26), r * 0.2, INK)

# ---------- buttons ----------

## PLAY, START, RESUME and the card's next step: a school ruler, like the one over the start line (STANDARDS §9.8a: every
## game its own, never the green button). Returns where the words go.
static func ruler(c: CanvasItem, s: Vector2, skull: bool, state: String, t: float) -> Rect2:
	var off := state == "off"
	var wood: Color = Color("ffc64a") if not skull else Color("cfe6b0")
	if off:
		wood = Color("a9a08e") if not skull else Color("6f6a86")
	elif state == "hot":
		wood = wood.lightened(0.18)
	var push := 5.0 if state == "down" else 0.0
	var r := Rect2(0, push, s.x, s.y - 8.0)
	var rad := minf(s.y * 0.1, 12.0)
	if not off:      # it breathes a little, so the eye goes there first
		var gl := 5.0 + 3.0 * sin(t * 2.6)
		plain(c, r.grow(gl), Color(1.0, 0.95, 0.7, 0.28) if not skull else Color(LIME, 0.25), rad + gl)
	plain(c, Rect2(0, 0, s.x, s.y), INK, rad + 3.0)                                     # its edge and its shadow
	var f := r.grow(-4.0)
	plain(c, Rect2(f.position, f.size), wood.darkened(0.28), rad)                       # the thick lower side
	plain(c, Rect2(f.position, Vector2(f.size.x, f.size.y * 0.9)), wood, rad)
	plain(c, Rect2(f.position, Vector2(f.size.x, f.size.y * 0.2)), wood.lightened(0.42), rad)      # the bevel the marks stand on
	for i in 4:                                                                         # grain
		var y := f.position.y + f.size.y * (0.36 + 0.14 * i)
		var x0 := f.position.x + f.size.x * fposmod(0.13 + 0.37 * i, 0.55)
		c.draw_line(Vector2(x0, y), Vector2(x0 + f.size.x * 0.34, y + 1.0), Color(wood.darkened(0.3), 0.35), 2.0)
	var step := maxf(s.y * 0.105, 7.0)
	var n := int((f.size.x - rad * 2.0) / step)
	var left := f.position.x + (f.size.x - n * step) / 2.0
	var marks := PackedVector2Array()
	for i in n + 1:
		var h := f.size.y * (0.25 if i % 10 == 0 else (0.19 if i % 5 == 0 else 0.12))
		marks.append(Vector2(left + i * step, f.position.y))
		marks.append(Vector2(left + i * step, f.position.y + h))
	c.draw_multiline(marks, INK if not skull else Color("2c5a12"), maxf(2.0, s.y * 0.022))
	var hole := f.size.y * 0.11
	for x in [f.position.x + hole * 2.0, f.end.x - hole * 2.0]:
		c.draw_circle(Vector2(x, f.position.y + f.size.y * 0.58), hole, INK)
		c.draw_circle(Vector2(x, f.position.y + f.size.y * 0.58), hole * 0.72, wood.darkened(0.5))
	return Rect2(f.position + Vector2(hole * 3.6, f.size.y * 0.2), Vector2(f.size.x - hole * 7.2, f.size.y * 0.7))

## The same ruler under a button of the kit (RESUME in the pause menu).
static func dress(b: Button, skull: bool) -> void:
	var plate = b.get_node_or_null("PlayPlate")
	if plate == null:
		plate = RulerPlate.new()
		plate.name = "PlayPlate"
		b.add_child(plate)
		plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	plate.skull = skull
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		var e := StyleBoxEmpty.new()
		e.content_margin_left = 56
		e.content_margin_right = 56
		e.content_margin_top = 16
		b.add_theme_stylebox_override(st, e)
	b.add_theme_font_override("font", font(b))
	b.add_theme_constant_override("outline_size", 0)
	for col in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(col, INK)

class RulerPlate extends Control:
	const S = preload("res://scripts/games/mini_racers/mini_racers_style.gd")
	var skull := false
	var t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		show_behind_parent = true

	func _process(d: float) -> void:
		if is_visible_in_tree():
			t += d
			queue_redraw()

	func _draw() -> void:
		var b := get_parent() as Button
		S.ruler(self, size, skull, "off" if b.disabled else ("down" if b.is_pressed() else ("hot" if b.is_hovered() else "")), t)

## kind: "ruler" (PLAY / START), "go" (a fat toy button: the Shop), "side" (a paper sticker) or "bare" (just letters).
class ToyButton extends Button:
	const S = preload("res://scripts/games/mini_racers/mini_racers_style.gd")
	var kind := "side"
	var tint := Color("46c25a")
	var word := ""          # what it says (Button.text stays empty: the letters are drawn here)
	var sub := ""           # a second, small line
	var glyph := ""         # "coin" in front of the word
	var skull := false
	var t := 0.0
	var on := false         # picked
	var most := 999         # its letters are never larger than this

	static func make(p_kind: String, p_word: String, cb: Callable) -> ToyButton:
		var b := ToyButton.new()
		b.kind = p_kind
		b.word = p_word
		b.pressed.connect(cb)
		return b

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		text = ""
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())

	func say(p_word: String, p_sub: String = "", p_glyph: String = "") -> void:
		if word != p_word or sub != p_sub or glyph != p_glyph:
			word = p_word
			sub = p_sub
			glyph = p_glyph
			queue_redraw()

	func _process(d: float) -> void:
		if not is_visible_in_tree():
			return
		t += d
		if kind in ["go", "ruler"] and not disabled:
			queue_redraw()

	func _draw() -> void:
		var s := size
		var down := button_pressed or is_pressed()
		var hot := is_hovered() and not disabled
		var fs := mini(int(s.y * (0.5 if sub == "" else 0.4)), most)
		if kind == "ruler":
			var room := S.ruler(self, s, skull, "off" if disabled else ("down" if down else ("hot" if hot else "")), t)
			_words(room, mini(int(room.size.y * (0.78 if sub == "" else 0.62)), most), S.INK if not disabled else Color(S.INK, 0.55), 0.0)
		elif kind == "go":
			var base := tint if not disabled else Color("8a86a0")
			var rad := s.y * 0.34
			var lip := s.y * 0.1
			var push := lip * 0.8 if down else 0.0
			if not disabled:      # it breathes a little, so the eye goes there first
				var g := 5.0 + 3.0 * sin(t * 2.6)
				S.plain(self, Rect2(Vector2.ZERO, s).grow(g), Color(base.lightened(0.3), 0.3), rad + g)
			draw_style_box(S.box(base.darkened(0.45), rad, Color.WHITE, 4.0, 9.0), Rect2(Vector2.ZERO, s))
			var face := Rect2(5.0, 5.0 + push, s.x - 10.0, s.y - 10.0 - lip)
			S.plain(self, face, base if not hot else base.lightened(0.1), rad - 5.0)
			S.plain(self, Rect2(face.position + Vector2(rad * 0.5, face.size.y * 0.09), Vector2(face.size.x - rad, face.size.y * 0.26)), Color(1, 1, 1, 0.28 if not disabled else 0.1), face.size.y * 0.13)
			_words(face, fs, Color.WHITE if not disabled else Color(1, 1, 1, 0.6), maxf(5.0, fs * 0.2))
		elif kind == "side":
			var edge: Color = S.accent(skull)
			var push := 3.0 if down else 0.0
			var r := Rect2(0, push, s.x, s.y - 4.0)
			S.sticker(self, r, S.paper(skull).lerp(edge, 0.22 if hot else 0.0), s.y * 0.3, 4.0, Color.WHITE if not on else S.GOLD)
			_words(r, fs, S.ink(skull) if not disabled else Color(S.ink(skull), 0.45), 0.0)
		else:
			_words(Rect2(0, 0, s.x, s.y), fs, (S.accent(skull) if hot or down else Color.WHITE) if not disabled else Color(1, 1, 1, 0.4), -1.0)
			if on:
				S.plain(self, Rect2(s.x * 0.18, s.y - 10.0, s.x * 0.64, 7.0), S.accent(skull), 3.5)

	func _words(r: Rect2, fs: int, col: Color, edge: float) -> void:
		var gw := fs * 1.05 if glyph == "coin" else 0.0
		while fs > 12 and S.wide(self, word, fs) + gw > r.size.x - 22.0:
			fs -= 1
			gw = fs * 1.05 if glyph == "coin" else 0.0
		var w := S.wide(self, word, fs) + gw
		var x := r.position.x + (r.size.x - w) / 2.0
		var y := r.position.y + r.size.y / 2.0 + fs * 0.35
		if sub != "":
			y -= r.size.y * 0.13
			S.text(self, Vector2(r.position.x + 10.0, r.position.y + r.size.y * 0.86), sub, int(r.size.y * 0.24), Color(col, 0.92), r.size.x - 20.0, HORIZONTAL_ALIGNMENT_CENTER, edge * 0.6 if edge > 0.0 else edge)
		if glyph == "coin":
			S.coin(self, Vector2(x + fs * 0.42, y - fs * 0.34), fs * 0.42)
		S.text(self, Vector2(x + gw, y), word, fs, col, -1.0, HORIZONTAL_ALIGNMENT_LEFT, edge)

# ---------- what is behind a menu ----------

## A corner of the house: wallpaper with stripes and sprigs, a skirting board, floorboards, light through a window.
const WALL := """
shader_type canvas_item;
uniform vec3 wall : source_color = vec3(0.95, 0.72, 0.42);
uniform vec3 sprig : source_color = vec3(1.0, 0.86, 0.62);
uniform vec3 wood : source_color = vec3(0.62, 0.36, 0.2);
uniform vec3 sun : source_color = vec3(1.0, 0.92, 0.72);
uniform vec2 size = vec2(1280.0, 720.0);
uniform float line = 0.8;
uniform float still = 0.0;
float h(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
void fragment() {
	vec2 p = UV * size / 100.0;
	float t = TIME * (1.0 - still);
	vec3 c = wall;
	float s = abs(fract(p.x * 0.7) - 0.5);
	c = mix(c, c * 0.93, smoothstep(0.24, 0.25, s));
	c = mix(c, sprig, (1.0 - smoothstep(0.012, 0.02, abs(s - 0.25))) * 0.5);
	vec2 g = vec2(p.x * 0.7, p.y * 0.7 + 0.5 * step(1.0, mod(p.x * 0.7, 2.0)));
	vec2 q = fract(g) - 0.5;
	float a = atan(q.y, q.x);
	float leaf = 0.1 + 0.05 * cos(a * 5.0 + 1.57);
	c = mix(c, sprig, (1.0 - smoothstep(leaf - 0.012, leaf + 0.012, length(q))) * 0.75);
	c = mix(c, wall * 0.8, 1.0 - smoothstep(0.03, 0.045, length(q)));
	// the window's light on the wall, leaning
	vec2 w = vec2(UV.x + UV.y * 0.22 - 0.42, UV.y - 0.1);
	vec2 pane = vec2(w.x / 0.36, w.y / 0.6);
	float in_ = smoothstep(0.0, 0.03, pane.x) * smoothstep(1.0, 0.97, pane.x) * smoothstep(0.0, 0.03, pane.y) * smoothstep(1.0, 0.97, pane.y);
	in_ *= 1.0 - 0.85 * (1.0 - smoothstep(0.02, 0.035, abs(pane.x - 0.5))) ;
	in_ *= 1.0 - 0.85 * (1.0 - smoothstep(0.015, 0.03, abs(pane.y - 0.5)));
	c = mix(c, c * sun * 1.28, in_ * 0.8);
	// skirting board, floor
	float y = UV.y - line;
	float board = smoothstep(-0.075, -0.073, y);
	vec3 skirt = mix(vec3(0.98, 0.95, 0.88), wall, 0.16) * (0.9 + 0.12 * smoothstep(-0.075, -0.06, y) - 0.18 * smoothstep(-0.016, 0.0, y));
	c = mix(c * (1.0 - 0.2 * smoothstep(-0.12, -0.075, y)), skirt, board);
	float depth = 0.12 / (max(y, 0.0) + 0.12);
	float fx = (UV.x - 0.5) * depth * size.x / 100.0 * 1.6;
	float plank = floor(fx);
	vec3 fl = wood * (0.84 + 0.26 * h(vec2(plank, floor(depth * 7.0 + h(vec2(plank)) * 7.0))));
	fl *= 1.0 - 0.45 * smoothstep(0.46, 0.5, abs(fract(fx) - 0.5));
	fl *= 0.72 + 0.5 * smoothstep(0.0, 0.2, y);
	c = mix(c, fl, step(0.0, y));
	// motes in the light
	for (int i = 0; i < 9; i++) {
		float n = float(i);
		vec2 at = vec2(fract(h(vec2(n, 1.0)) + 0.012 * t * (0.5 + h(vec2(n, 2.0)))), fract(h(vec2(n, 3.0)) - 0.009 * t));
		float d = distance(vec2(UV.x * size.x / size.y, UV.y), vec2(at.x * size.x / size.y, at.y));
		c += sun * 0.35 * (1.0 - smoothstep(0.001, 0.005, d));
	}
	COLOR = vec4(c * (1.0 - 0.22 * smoothstep(0.55, 0.95, distance(UV, vec2(0.5, 0.45)))), 1.0);
}
"""
static var _wall: Shader

static func wallpaper() -> ColorRect:
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _wall == null:
		_wall = Shader.new()
		_wall.code = WALL
	var m := ShaderMaterial.new()
	m.shader = _wall
	r.material = m
	r.resized.connect(_wall_size.bind(r))
	return r

static func _wall_size(r: ColorRect) -> void:
	(r.material as ShaderMaterial).set_shader_parameter("size", r.size)

static func tint_wall(r: ColorRect, base: Color, skull: bool, still: bool) -> void:
	var m: ShaderMaterial = r.material
	var c := base.lerp(Color("e9c9a0"), 0.3).darkened(0.12) if not skull else Color("33214f")
	m.set_shader_parameter("wall", c)
	m.set_shader_parameter("sprig", c.lightened(0.28) if not skull else Color("5f3f8c"))
	m.set_shader_parameter("wood", Color("9c5f36") if not skull else Color("2c2036"))
	m.set_shader_parameter("sun", Color("ffecc0") if not skull else Color("9cff8a"))
	m.set_shader_parameter("still", 1.0 if still else 0.0)

## Outdoors, behind the house: a morning sky with clouds going by, far hills with round trees, a lawn with mown stripes.
const SKY_CODE := """
shader_type canvas_item;
uniform vec3 high : source_color = vec3(0.24, 0.62, 0.95);
uniform vec3 low : source_color = vec3(0.85, 0.95, 1.0);
uniform vec3 cloud : source_color = vec3(1.0);
uniform vec3 hill : source_color = vec3(0.45, 0.75, 0.42);
uniform vec3 grass : source_color = vec3(0.44, 0.78, 0.33);
uniform float asp = 1.78;
uniform float line = 0.8;
uniform float still = 0.0;
uniform float night = 0.0;
float h(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float no(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y); }
void fragment() {
	vec2 p = vec2(UV.x * asp, UV.y);
	float t = TIME * (1.0 - still);
	vec3 c = mix(high, low, smoothstep(0.0, line, UV.y));
	vec2 s = vec2(asp * 0.86, 0.13);
	float d = distance(p, s);
	vec3 sun = mix(vec3(1.0, 0.95, 0.7), vec3(0.7, 1.0, 0.6), night);
	c += sun * 0.45 * exp(-d * 5.5);
	float a = atan(p.y - s.y, p.x - s.x);
	c += sun * 0.07 * smoothstep(0.2, 0.9, sin(a * 14.0 + t * 0.12)) * exp(-d * 1.4) * (1.0 - night);
	c = mix(c, sun, 1.0 - smoothstep(0.052, 0.056, d));
	for (int k = 0; k < 2; k++) {
		float z = float(k);
		vec2 q = vec2(p.x * (2.0 + z) + t * (0.02 + 0.015 * z) + z * 7.0, p.y * (5.0 + z * 2.0));
		float m = no(q) * 0.6 + no(q * 2.3) * 0.28 + no(q * 5.0) * 0.12;
		float puff = smoothstep(0.56, 0.68, m) * (1.0 - smoothstep(0.3, 0.62, UV.y));
		c = mix(c, mix(cloud * 0.86, cloud, smoothstep(0.58, 0.8, m)), puff * (0.85 - 0.3 * z));
	}
	if (night > 0.5) c += vec3(0.7, 1.0, 0.8) * step(0.9975, h(floor(p * 220.0))) * (1.0 - smoothstep(0.2, 0.6, UV.y));
	float h1 = line - 0.13 - 0.05 * sin(p.x * 2.3 + 0.6) - 0.012 * sin(p.x * 17.0);
	c = mix(c, mix(hill, low, 0.42), smoothstep(h1, h1 + 0.003, UV.y));
	float cell = floor(p.x * 9.0);
	float tx = fract(p.x * 9.0) - 0.5;
	float r = 0.028 + 0.03 * h(vec2(cell, 4.0));
	float h2 = line - 0.045 - 0.02 * sin(p.x * 3.7 + 2.0);
	float tree = distance(vec2(tx / 9.0, UV.y), vec2(0.0, h2 - r * 0.4));
	c = mix(c, hill * (0.82 + 0.25 * smoothstep(h2, h2 - r * 1.3, UV.y)), 1.0 - smoothstep(r, r + 0.003, tree));
	c = mix(c, hill * 0.86, smoothstep(h2, h2 + 0.003, UV.y));
	float y = UV.y - line;
	float depth = 0.1 / (max(y, 0.0) + 0.1);
	float str = step(0.5, fract((UV.x - 0.5) * depth * asp * 2.6));
	vec3 g = grass * (0.92 + 0.12 * str) * (0.86 + 0.3 * smoothstep(0.0, 0.2, y)) * (0.93 + 0.14 * no(p * vec2(160.0, 60.0)));
	c = mix(c, g, smoothstep(0.0, 0.003, y));
	COLOR = vec4(c, 1.0);
}
"""
static var _sky: Shader

static func outdoors() -> ColorRect:
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _sky == null:
		_sky = Shader.new()
		_sky.code = SKY_CODE
	var m := ShaderMaterial.new()
	m.shader = _sky
	r.material = m
	r.resized.connect(_sky_size.bind(r))
	return r

static func _sky_size(r: ColorRect) -> void:
	(r.material as ShaderMaterial).set_shader_parameter("asp", r.size.x / maxf(r.size.y, 1.0))
	(r.material as ShaderMaterial).set_shader_parameter("line", 0.82 if r.size.x > r.size.y else 0.56)

static func tint_outdoors(r: ColorRect, skull: bool, still: bool) -> void:
	var m: ShaderMaterial = r.material
	m.set_shader_parameter("high", Color("3d9df0") if not skull else Color("140c2a"))
	m.set_shader_parameter("low", Color("d9f2ff") if not skull else Color("4a2f7a"))
	m.set_shader_parameter("cloud", Color.WHITE if not skull else Color("5a3f8c"))
	m.set_shader_parameter("hill", Color("72bf6a") if not skull else Color("2c2350"))
	m.set_shader_parameter("grass", Color("70c754") if not skull else Color("234a2c"))
	m.set_shader_parameter("night", 1.0 if skull else 0.0)
	m.set_shader_parameter("still", 1.0 if still else 0.0)
