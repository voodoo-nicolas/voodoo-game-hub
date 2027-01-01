extends RefCounted

## Road Rage: the look of a race broadcast (owner 2026-12-26, after the owner's four reference pictures): leaning bold
## letters, slanted strips of dark glass, light blue lines, gold for what is yours. Used by the race screen
## (road_rage_hud.gd), the result card and every menu screen, so they are all one thing.

const NIGHT := Color("0b1120")
const GLASS := Color(0.035, 0.06, 0.12, 0.72)
const BLUE := Color("22d3ff")
const GOLD := Color("ffc81e")
const RED := Color("ff3b30")
const GO := Color("2bd46a")
const PLAY := Color("ff4632")             # the big button: racing red (owner 2026-12-31: no green PLAY)
const PLAY_INK := Color("fff6ea")
const LEAN := 0.24          # how far things lean, as a share of their height

static var _fonts := {}

## The game's letters: bold, leaning forward.
static func font(c: Control, heavy: bool = true) -> Font:
	var base: Font = c.get_theme_default_font()
	var key := "%d|%s" % [base.get_instance_id(), heavy]
	if not _fonts.has(key):
		var f := FontVariation.new()
		f.base_font = base
		f.variation_embolden = 0.75 if heavy else 0.3
		f.variation_transform = Transform2D(Vector2(1.0, 0.2), Vector2(0.0, 1.0), Vector2.ZERO)
		_fonts[key] = f
	return _fonts[key]

## One line, made smaller until it fits `w` (w < 0: any width). Returns the size used. `at` = the baseline.
static func text(c: Control, at: Vector2, txt: String, fs: int, col: Color, w: float = -1.0, al := HORIZONTAL_ALIGNMENT_LEFT, edge: float = -1.0, heavy: bool = true) -> int:
	var f := font(c, heavy)
	while w > 0.0 and fs > 11 and f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w - fs * 0.2:
		fs -= 1
	var o := int(maxf(3.0, fs * 0.16)) if edge < 0.0 else int(edge)
	if o > 0:
		c.draw_string_outline(f, at, txt, al, w, fs, o, Color(0.02, 0.03, 0.07, col.a * 0.9))
	c.draw_string(f, at, txt, al, w, fs, col)
	return fs

static func wide(c: Control, txt: String, fs: int) -> float:
	return font(c).get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x

## A leaning strip's four corners. `left` / `right`: does that end lean (a strip that starts at the screen's edge does not).
static func strip(r: Rect2, left: bool = true, right: bool = true, lean: float = LEAN) -> PackedVector2Array:
	var k := r.size.y * lean
	return PackedVector2Array([r.position + Vector2(k if left else 0.0, 0), Vector2(r.end.x + (k if right else 0.0), r.position.y),
		Vector2(r.end.x, r.end.y), Vector2(r.position.x, r.end.y)])

static func fill(c: CanvasItem, p: PackedVector2Array, col: Color, col2 = null) -> void:
	if col2 == null:
		c.draw_colored_polygon(p, col)
	else:      # from the left colour to the right one
		c.draw_polygon(p, PackedColorArray([col, col2, col2, col]))

static func outline(c: CanvasItem, p: PackedVector2Array, col: Color, w: float) -> void:
	var q := p.duplicate()
	q.append(p[0])
	q.append(p[1])
	c.draw_polyline(q, col, w, true)

## A row of chequers along a strip.
static func chequers(c: CanvasItem, r: Rect2, cols: int, rows: int, a: Color, b: Color, lean: float = LEAN) -> void:
	var cw := r.size.x / cols
	var ch := r.size.y / rows
	for y in rows:
		for x in cols:
			var col := a if (x + y) % 2 == 0 else b
			if col.a <= 0.0:
				continue
			var k0 := (r.size.y - y * ch) * lean
			var k1 := (r.size.y - (y + 1) * ch) * lean
			var x0 := r.position.x + x * cw
			var y0 := r.position.y + y * ch
			c.draw_colored_polygon(PackedVector2Array([Vector2(x0 + k0, y0), Vector2(x0 + cw + k0, y0), Vector2(x0 + cw + k1, y0 + ch), Vector2(x0 + k1, y0 + ch)]), col)

static func accent(skull: bool) -> Color:
	return Color("7cff4a") if skull else BLUE

# ---------- buttons ----------

## A leaning button. kind: "go" (the one big action: a lit racing-red slab with a chequered tail), "side" (dark glass with
## a light edge) or "bare" (just letters).
class RaceButton extends Button:
	const S = preload("res://scripts/games/road_rage/road_rage_style.gd")
	var kind := "side"
	var tint := PLAY
	var word := ""          # what it says (Button.text stays empty: the letters are drawn here)
	var sub := ""           # a second, small line
	var glyph := ""         # "coin", "lock" or a sign in front of the word
	var skull := false
	var t := 0.0
	var on := false         # picked

	static func make(p_kind: String, p_word: String, cb: Callable) -> RaceButton:
		var b := RaceButton.new()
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
			tooltip_text = ""
			queue_redraw()

	func _process(d: float) -> void:
		if not is_visible_in_tree():
			return
		t += d
		if kind == "go" and not disabled:
			queue_redraw()

	func _draw() -> void:
		var s := size
		var down := button_pressed or is_pressed()
		var hot := is_hovered() and not disabled
		var lean := s.y * S.LEAN
		var r := Rect2(0, 0, s.x - lean, s.y)
		var fs := int(s.y * (0.46 if sub == "" else 0.36))
		if kind == "go":
			var base := tint if not disabled else Color("3a4252")
			if down:
				base = base.darkened(0.2)
			# a soft glow, a dark foot, the slab with light on its upper half, a chequered tail, a sweep of light
			if not disabled:
				for k in 3:
					S.fill(self, S.strip(r.grow(3.0 + k * 4.0)), Color(base, 0.13 - k * 0.035 + 0.03 * sin(t * 2.6)))
			S.fill(self, S.strip(Rect2(r.position + Vector2(-2, 5), r.size + Vector2(2, 2))), base.darkened(0.62))
			S.fill(self, S.strip(r), base.lightened(0.06), base.darkened(0.16))
			S.fill(self, S.strip(Rect2(Vector2(s.y * 0.5 * S.LEAN, 0), Vector2(r.size.x, s.y * 0.5))), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0.05))
			var tail := minf(s.y * 0.62, s.x * 0.18)
			S.chequers(self, Rect2(r.end.x - tail, 0, tail, s.y), 3, 5, Color(1, 1, 1, 0.92 if not disabled else 0.2), Color(0.04, 0.05, 0.09, 0.92 if not disabled else 0.4))
			S.fill(self, S.strip(Rect2(r.end.x - tail - 7.0, 0, 5.0, s.y)), Color(1, 1, 1, 0.95 if not disabled else 0.2))
			if not disabled:
				var u := fmod(t * 0.42, 1.9)
				if u < 1.0:
					S.fill(self, S.strip(Rect2(u * (r.size.x - tail - 44.0), 0, 26.0, s.y)), Color(1, 1, 1, 0.24 * sin(u * PI)))
			_words(Rect2(lean * 0.7, 0, r.size.x - tail - lean * 0.7 - 10.0, s.y), fs, (S.PLAY_INK if tint == S.PLAY else Color("06180e")) if not disabled else Color(1, 1, 1, 0.55), 0.0)
		elif kind == "side":
			var edge: Color = S.accent(skull)
			S.fill(self, S.strip(r), Color(0.05, 0.09, 0.17, 0.9) if not hot else Color(0.08, 0.16, 0.28, 0.95), Color(0.05, 0.09, 0.17, 0.62))
			S.fill(self, S.strip(Rect2(0, 0, 6.0, s.y)), edge if not on else S.GOLD)
			S.outline(self, S.strip(r), Color(edge, 0.55 if not (hot or on) else 1.0) if not on else S.GOLD, 2.0)
			_words(Rect2(lean * 0.6 + 8.0, 0, r.size.x - lean * 0.6 - 12.0, s.y), fs, Color.WHITE if not disabled else Color(1, 1, 1, 0.45), 3.0)
		else:
			_words(Rect2(0, 0, s.x, s.y), fs, (S.accent(skull) if hot or down else Color.WHITE) if not disabled else Color(1, 1, 1, 0.4), -1.0)
			if on:
				S.fill(self, S.strip(Rect2(s.x * 0.2, s.y - 7.0, s.x * 0.6, 5.0)), S.RED)

	func _words(r: Rect2, fs: int, col: Color, edge: float) -> void:
		var gw := 0.0
		if glyph == "coin":
			gw = fs * 1.05
		elif glyph != "":
			gw = fs * 1.15
		while fs > 12 and S.wide(self, word, fs) + gw > r.size.x - 8.0:
			fs -= 1
			gw = fs * (1.05 if glyph == "coin" else (1.15 if glyph != "" else 0.0))
		var w := S.wide(self, word, fs) + gw
		var x := r.position.x + (r.size.x - w) / 2.0
		var y := r.position.y + r.size.y / 2.0 + fs * 0.35
		if sub != "":
			y -= r.size.y * 0.13
			S.text(self, Vector2(r.position.x, r.position.y + r.size.y * 0.84), sub, int(r.size.y * 0.2), Color(col, 0.8), r.size.x, HORIZONTAL_ALIGNMENT_CENTER, edge)
		if glyph == "coin":
			S.coin(self, Vector2(x + fs * 0.42, y - fs * 0.34), fs * 0.42)
		elif glyph != "":
			draw_string(get_theme_default_font(), Vector2(x, y), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		S.text(self, Vector2(x + gw, y), word, fs, col, -1.0, HORIZONTAL_ALIGNMENT_LEFT, edge)

static func coin(c: CanvasItem, at: Vector2, r: float) -> void:
	c.draw_circle(at, r, GOLD.darkened(0.45))
	c.draw_circle(at, r * 0.84, GOLD)
	c.draw_circle(at, r * 0.58, GOLD.darkened(0.18))
	c.draw_rect(Rect2(at - Vector2(r * 0.12, r * 0.34), Vector2(r * 0.24, r * 0.68)), GOLD.lightened(0.45))

static func lock(c: CanvasItem, at: Vector2, r: float, col: Color) -> void:
	c.draw_arc(at - Vector2(0, r * 0.2), r * 0.5, PI, TAU, 14, col, r * 0.22, true)
	c.draw_rect(Rect2(at + Vector2(-r * 0.72, -r * 0.22), Vector2(r * 1.44, r * 1.1)), col)
	c.draw_circle(at + Vector2(0, r * 0.22), r * 0.2, NIGHT)

# ---------- what is behind a menu ----------

## A dark stage with soft light: far lamps out of focus, a floor that catches them, streaks of light racing by.
const STAGE := """
shader_type canvas_item;
uniform vec3 deep : source_color = vec3(0.03, 0.05, 0.11);
uniform vec3 mid : source_color = vec3(0.07, 0.14, 0.27);
uniform vec3 lamp : source_color = vec3(0.13, 0.83, 1.0);
uniform vec3 warm : source_color = vec3(1.0, 0.62, 0.2);
uniform vec2 size = vec2(1280.0, 720.0);
uniform float still = 0.0;
uniform float horizon = 0.62;
float h(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
void fragment() {
	vec2 p = UV;
	float asp = size.x / size.y;
	float t = TIME * (1.0 - still);
	vec3 c = mix(mid, deep, smoothstep(0.0, 0.95, distance(p, vec2(0.55, 0.38)) * 1.35));
	float floor_ = smoothstep(horizon, horizon + 0.01, p.y);
	vec2 q = vec2(p.x, mix(p.y, 2.0 * horizon - p.y, floor_));
	vec3 light = vec3(0.0);
	for (int i = 0; i < 14; i++) {
		float n = float(i);
		vec2 at = vec2(fract(h(n) + t * 0.004 * (0.4 + h(n + 3.0))), 0.08 + 0.5 * h(n + 7.0));
		float r = 0.02 + 0.05 * h(n + 11.0);
		float d = distance(vec2(q.x * asp, q.y), vec2(at.x * asp, at.y));
		float disc = (1.0 - smoothstep(r * 0.82, r, d)) * (0.35 + 0.65 * smoothstep(0.0, r, d));
		light += mix(lamp, warm, step(0.62, h(n + 5.0))) * disc * (0.05 + 0.09 * h(n + 2.0));
	}
	c += light * mix(1.0, 0.22, floor_);
	// streaks along the horizon, like cars that went by
	for (int i = 0; i < 5; i++) {
		float n = float(i) + 40.0;
		float y = horizon - 0.02 + 0.028 * (h(n) - 0.3) * 4.0;
		float x = fract(h(n + 1.0) + t * (0.05 + 0.09 * h(n + 2.0)));
		float dx = x - p.x;
		float len = 0.25 + 0.3 * h(n + 4.0);
		float s = step(0.0, dx) * exp(-dx / len * 3.0) * exp(-abs(p.y - y) * 420.0);
		c += mix(lamp, warm, step(0.5, h(n + 6.0))) * s * 0.5;
	}
	c = mix(c, c * 0.62 + mid * 0.1, floor_);
	c += lamp * 0.05 * exp(-abs(p.y - horizon) * 60.0);
	COLOR = vec4(c * (1.0 - 0.25 * smoothstep(0.75, 1.0, p.y)), 1.0);
}
"""
static var _stage: Shader

static func stage() -> ColorRect:
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _stage == null:
		_stage = Shader.new()
		_stage.code = STAGE
	var m := ShaderMaterial.new()
	m.shader = _stage
	r.material = m
	r.resized.connect(_stage_size.bind(r))
	return r

static func _stage_size(r: ColorRect) -> void:
	(r.material as ShaderMaterial).set_shader_parameter("size", r.size)

static func tint_stage(r: ColorRect, base: Color, skull: bool, still: bool) -> void:
	var m: ShaderMaterial = r.material
	m.set_shader_parameter("mid", base.darkened(0.62) if not skull else Color("1b0f2c"))
	m.set_shader_parameter("deep", Color("070c18") if not skull else Color("08050f"))
	m.set_shader_parameter("lamp", BLUE if not skull else Color("7cff4a"))
	m.set_shader_parameter("warm", Color("ff9d33") if not skull else Color("a35bff"))
	m.set_shader_parameter("still", 1.0 if still else 0.0)
