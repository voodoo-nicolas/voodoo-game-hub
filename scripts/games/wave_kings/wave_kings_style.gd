extends RefCounted

## Wave Kings: the look of the race screen, the result card and every menu: race day on the water. Squared letters that
## lean a little, slabs of dark water whose end breaks like a wave, a line of wave crests under whatever matters, and the
## light blue of a lagoon. The menus stand on the open sea at sunset: five rows of waves rolling by, the sun on them.

const NIGHT := Color("051c2b")
const GLASS := Color(0.01, 0.08, 0.13, 0.78)
const AQUA := Color("23d3f5")             # the light colour of edges and signs
const GOLD := Color("ffd23f")
const RED := Color("f0432e")
const GO := Color("55d13a")
const PLAY := Color("23d3f5")             # the big button: lagoon blue (owner 2026-12-31: no green PLAY)
const PLAY_INK := Color("03222f")
const SKY := Color("63d3ff")             # the nitro
const LEAN := 0.16
const FACE := "res://games/wave_kings/fonts/race.ttf"
const TITLE := "res://games/wave_kings/fonts/title.ttf"
const MEDALS := [Color("ffcb2e"), Color("dfe6ee"), Color("e08a4a")]

static var _fonts := {}

## The game's letters: squared, leaning a little; a sign they lack comes from the app's own font.
static func font(c: Control, heavy: bool = true) -> Font:
	var base: Font = c.get_theme_default_font()
	var key := "%d|%s" % [base.get_instance_id(), heavy]
	if not _fonts.has(key):
		var f := FontVariation.new()
		if ResourceLoader.exists(FACE):
			f.base_font = load(FACE)
			f.fallbacks = [base]
		else:
			f.base_font = base
		f.variation_embolden = 0.1 if heavy else 0.0
		f.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(0.0, 1.0), Vector2.ZERO)
		_fonts[key] = f
	return _fonts[key]

static func title_font(c: Control) -> Font:
	if not _fonts.has("title"):
		_fonts["title"] = load(TITLE) if ResourceLoader.exists(TITLE) else font(c)
	return _fonts["title"]

## One line, made smaller until it fits `w` (w < 0: any width). Returns the size used. `at` = the baseline.
static func text(c: Control, at: Vector2, txt: String, fs: int, col: Color, w: float = -1.0, al := HORIZONTAL_ALIGNMENT_LEFT, edge: float = -1.0, heavy: bool = true) -> int:
	var f := font(c, heavy)
	while w > 0.0 and fs > 11 and f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w - fs * 0.2:
		fs -= 1
	var o := int(maxf(3.0, fs * 0.16)) if edge < 0.0 else int(edge)
	if o > 0:
		c.draw_string_outline(f, at, txt, al, w, fs, o, Color(0.01, 0.05, 0.08, col.a * 0.9))
	c.draw_string(f, at, txt, al, w, fs, col)
	return fs

static func wide(c: Control, txt: String, fs: int) -> float:
	return font(c).get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x

## A slab's corners. `left` / `right`: does that end lean (one that starts at the screen's edge does not).
static func strip(r: Rect2, left: bool = true, right: bool = true, lean: float = LEAN) -> PackedVector2Array:
	var k := r.size.y * lean
	return PackedVector2Array([r.position + Vector2(k if left else 0.0, 0), Vector2(r.end.x + (k if right else 0.0), r.position.y),
		Vector2(r.end.x, r.end.y), Vector2(r.position.x, r.end.y)])

## A slab whose right end is a breaking wave (`flip`: the left one): the crest leans out over the hollow, the foot runs on.
static func curl(r: Rect2, deep: float, flip: bool = false) -> PackedVector2Array:
	var p := PackedVector2Array([r.position])
	for i in 15:
		var v := i / 14.0
		var bite := 0.95 * pow(sin(PI * pow(v, 0.6)), 0.85) * (1.0 - 0.12 * v) + 0.3 * smoothstep(0.7, 1.0, v)
		p.append(Vector2(r.end.x - deep * bite, r.position.y + r.size.y * v))
	p.append(Vector2(r.position.x, r.end.y))
	if flip:
		for i in p.size():
			p[i].x = r.position.x + r.end.x - p[i].x
	return p

static func fill(c: CanvasItem, p: PackedVector2Array, col: Color, col2 = null) -> void:
	if col2 == null or p.size() != 4:
		c.draw_colored_polygon(p, col)
	else:      # from the left colour to the right one
		c.draw_polygon(p, PackedColorArray([col, col2, col2, col]))

static func outline(c: CanvasItem, p: PackedVector2Array, col: Color, w: float) -> void:
	var q := p.duplicate()
	q.append(p[0])
	q.append(p[1])
	c.draw_polyline(q, col, w, true)

## A line of wave crests, one row behind the other. `along` = moves it (0..1 is one crest).
static func wash(c: CanvasItem, r: Rect2, col: Color, along: float = 0.0) -> void:
	var h := r.size.y
	var step := h * 1.9
	for row in 2:
		var pts := PackedVector2Array()
		var x := 0.0
		while x < r.size.x:
			var u := fposmod((x / step) - along + row * 0.5, 1.0)
			var y := pow(absf(sin(PI * u)), 0.55)         # rounded troughs, sharp crests
			pts.append(r.position + Vector2(x, h * (0.12 + 0.46 * y + row * 0.4)))
			x += step / 9.0
		if pts.size() > 1:
			c.draw_polyline(pts, Color(col, col.a * (1.0 if row == 0 else 0.45)), maxf(2.0, h * 0.17))

## A row of chequers (the finish).
static func chequers(c: CanvasItem, r: Rect2, cols: int, rows: int, a: Color, b: Color) -> void:
	var cw := r.size.x / cols
	var ch := r.size.y / rows
	for y in rows:
		for x in cols:
			var col := a if (x + y) % 2 == 0 else b
			if col.a > 0.0:
				c.draw_rect(Rect2(r.position + Vector2(x * cw, y * ch), Vector2(cw + 0.4, ch + 0.4)), col)

static func accent(skull: bool) -> Color:
	return Color("7cff4a") if skull else AQUA

# ---------- buttons ----------

## kind: "go" (the one big action: a lit green wave, crests running through its end), "side" (dark water with a light
## edge) or "bare" (just letters).
class RaceButton extends Button:
	const S = preload("res://scripts/games/wave_kings/wave_kings_style.gd")
	var kind := "side"
	var tint := PLAY
	var word := ""          # what it says (Button.text stays empty: the letters are drawn here)
	var sub := ""           # a second, small line
	var glyph := ""         # "coin" or a sign in front of the word
	var skull := false
	var t := 0.0
	var on := false         # picked
	var fs_max := 200      # words that stand in a row share one size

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
		var r := Rect2(0, 0, s.x, s.y)
		var fs := mini(fs_max, int(s.y * (0.5 if sub == "" else 0.39)))
		if kind == "go":
			var base := tint if not disabled else Color("4a4039")
			if down:
				base = base.darkened(0.2)
			var deep := minf(s.y * 0.5, s.x * 0.1)
			if not disabled:
				for k in 2:
					S.fill(self, S.curl(r.grow(4.0 + k * 5.0), deep), Color(base, 0.14 - k * 0.05 + 0.03 * sin(t * 2.6)))
			S.fill(self, S.curl(Rect2(r.position + Vector2(0, 6), r.size), deep), base.darkened(0.62))
			S.fill(self, S.curl(r, deep), base)
			draw_rect(Rect2(0, 0, s.x - deep * 1.02, s.y * 0.46), Color(1, 1, 1, 0.13))
			# the crests, rolling
			var tw := minf(s.y * 1.35, s.x * 0.24)
			S.wash(self, Rect2(s.x - deep - tw, s.y * 0.30, tw, s.y * 0.40), Color(0.0, 0.14, 0.24, 0.55 if not disabled else 0.25), t * (0.7 if not hot else 1.9))
			_words(Rect2(16.0, 0, s.x - deep - tw - 22.0, s.y), fs, S.PLAY_INK if not disabled else Color(1, 1, 1, 0.55), 0.0)
		elif kind == "side":
			var edge: Color = S.accent(skull)
			var deep := minf(s.y * 0.32, s.x * 0.08)
			S.fill(self, S.curl(r, deep), Color(0.02, 0.11, 0.17, 0.92) if not hot else Color(0.04, 0.2, 0.29, 0.96))
			draw_rect(Rect2(0, 0, 8.0, s.y), edge if not on else S.GOLD)
			if hot or on:
				draw_rect(Rect2(8.0, s.y - 5.0, s.x - deep - 8.0, 5.0), edge if not on else S.GOLD)
			_words(Rect2(16.0, 0, s.x - deep - 24.0, s.y), fs, Color.WHITE if not disabled else Color(1, 1, 1, 0.45), 3.0)
		else:
			_words(Rect2(0, 0, s.x, s.y), fs, (S.GOLD if on else (S.accent(skull) if hot or down else Color.WHITE)) if not disabled else Color(1, 1, 1, 0.4), -1.0)
			if on:
				S.wash(self, Rect2(s.x * 0.14, s.y - 16.0, s.x * 0.72, 14.0), S.accent(skull), t * 0.0)

	## The size of letter its word gets (kind "side").
	func fits() -> int:
		var fs := mini(fs_max, int(size.y * (0.5 if sub == "" else 0.39)))
		var room := size.x - minf(size.y * 0.32, size.x * 0.08) - 32.0
		while fs > 12 and S.wide(self, word, fs) + (0.0 if glyph == "" else 1.15) * fs > room:
			fs -= 1
		return fs

	## A speedometer (how fast) or a chequered flag (what kind of race) in front of the word.
	func _sign(at: Vector2, r: float, col: Color) -> void:
		if glyph == "speed":
			draw_arc(at + Vector2(0, r * 0.25), r * 0.8, PI * 0.95, PI * 2.05, 20, col, r * 0.2, true)
			draw_line(at + Vector2(0, r * 0.25), at + Vector2(r * 0.42, -r * 0.24), S.GOLD, r * 0.2, true)
			draw_circle(at + Vector2(0, r * 0.25), r * 0.17, S.GOLD)
		else:
			draw_line(at + Vector2(-r * 0.75, -r * 0.8), at + Vector2(-r * 0.75, r * 0.85), col, r * 0.16)
			for row in 3:
				for c in 4:
					if (row + c) % 2 == 0:
						draw_rect(Rect2(at + Vector2(-r * 0.67 + c * r * 0.38, -r * 0.8 + row * r * 0.36), Vector2(r * 0.38, r * 0.36)), col)

	func _words(r: Rect2, fs: int, col: Color, edge: float) -> void:
		var gk := 1.05 if glyph == "coin" else (1.15 if glyph != "" else 0.0)
		while fs > 12 and S.wide(self, word, fs) + gk * fs > r.size.x - 8.0:
			fs -= 1
		var gw := gk * fs
		var w := S.wide(self, word, fs) + gw
		var x := r.position.x + (r.size.x - w) / 2.0
		var y := r.position.y + r.size.y / 2.0 + fs * 0.35
		if sub != "":
			y -= r.size.y * 0.13
			S.text(self, Vector2(r.position.x, r.position.y + r.size.y * 0.85), sub, int(r.size.y * 0.21), Color(col, 0.85), r.size.x, HORIZONTAL_ALIGNMENT_CENTER, edge)
		if glyph == "coin":
			S.coin(self, Vector2(x + fs * 0.42, y - fs * 0.34), fs * 0.42)
		elif glyph in ["speed", "flag"]:
			_sign(Vector2(x + fs * 0.45, y - fs * 0.34), fs * 0.5, col)
		elif glyph != "":
			draw_string(get_theme_default_font(), Vector2(x, y), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		S.text(self, Vector2(x + gw, y), word, fs, col, -1.0, HORIZONTAL_ALIGNMENT_LEFT, edge)

## The game's money: a gold piece with a crown on it.
static func coin(c: CanvasItem, at: Vector2, r: float) -> void:
	c.draw_circle(at, r * 1.05, GOLD.darkened(0.35))
	c.draw_circle(at, r * 0.92, GOLD.lightened(0.12))
	c.draw_circle(at, r * 0.74, GOLD.darkened(0.12))
	var p := PackedVector2Array()
	for q in [[-0.5, 0.36], [-0.56, -0.28], [-0.24, 0.02], [0.0, -0.46], [0.24, 0.02], [0.56, -0.28], [0.5, 0.36]]:
		p.append(at + Vector2(q[0], q[1]) * r)
	c.draw_colored_polygon(p, Color("6a4a00"))

static func lock(c: CanvasItem, at: Vector2, r: float, col: Color) -> void:
	c.draw_arc(at - Vector2(0, r * 0.2), r * 0.5, PI, TAU, 14, col, r * 0.22, true)
	c.draw_rect(Rect2(at + Vector2(-r * 0.72, -r * 0.22), Vector2(r * 1.44, r * 1.1)), col)
	c.draw_circle(at + Vector2(0, r * 0.22), r * 0.2, NIGHT)

# ---------- what is behind a menu ----------

## The open sea at sunset: a low sun with its road of light, five rows of waves rolling by, each nearer and darker, a
## thin line of foam on their crests, spray in the light.
const STAGE := """
shader_type canvas_item;
uniform vec3 high : source_color = vec3(0.03, 0.12, 0.24);
uniform vec3 low : source_color = vec3(0.95, 0.52, 0.34);
uniform vec3 near : source_color = vec3(0.01, 0.10, 0.16);
uniform vec3 far_ : source_color = vec3(0.10, 0.45, 0.58);
uniform vec3 sun : source_color = vec3(1.0, 0.82, 0.5);
uniform vec2 size = vec2(1280.0, 720.0);
uniform float still = 0.0;
float h(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
float n1(float x) { float i = floor(x); float f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(h(i), h(i + 1.0), f); }
void fragment() {
	vec2 p = UV;
	float asp = size.x / size.y;
	float t = TIME * (1.0 - still);
	vec2 at_sun = vec2(0.74, 0.36);
	vec3 c = mix(high, low, smoothstep(0.02, 0.46, p.y));
	float d = length(vec2((p.x - at_sun.x) * asp, p.y - at_sun.y));
	c += sun * (0.45 * exp(-d * 3.6) + 0.6 * smoothstep(0.074, 0.068, d));
	float cl = n1(p.x * asp * 3.0 + p.y * 9.0 + t * 0.01) * n1(p.x * asp * 7.0 - p.y * 26.0);      // streaks of cloud
	c = mix(c, low * 1.12, 0.35 * smoothstep(0.35, 0.7, cl) * smoothstep(0.40, 0.12, p.y));
	for (int i = 0; i < 6; i++) {
		float k = float(i);
		float way = mod(k, 2.0) < 0.5 ? 1.0 : -0.6;
		float x = p.x * asp * (6.5 / (1.0 + k * 0.85)) + k * 3.7 + t * 0.10 * way * (1.0 + k * 0.25);
		float w = pow(abs(sin(x * 1.57)), 0.7);                                   // long troughs, sharp crests
		w = 1.0 - w;
		w = w * 0.75 + 0.25 * n1(x * 3.0 + k);
		float amp = 0.008 + 0.018 * k;
		float top = 0.43 + 0.012 * k + 0.078 * k * (0.6 + 0.1 * k) - amp * w * 1.6 + 0.004 * k * sin(t * 0.7 + k * 2.0);
		float in_ = smoothstep(top, top + 0.0025, p.y);
		float u = (k + 0.3) / 5.6;
		vec3 sea = mix(far_, near, pow(u, 0.75));
		float down = p.y - top;
		sea = mix(sea, sea * 1.7 + 0.03, exp(-down * (46.0 - 5.0 * k)) * 0.8);        // light through the crest
		float road = exp(-pow((p.x - at_sun.x) * asp * (5.0 - k * 0.55), 2.0));          // the sun's road
		float glint = smoothstep(0.62, 0.9, n1(p.x * asp * (90.0 - 11.0 * k) + k * 9.0 + t * way) * n1(p.y * (260.0 - 30.0 * k) + t * 1.4 + k * 4.0) * 1.9);
		sea += sun * road * (0.10 + 0.75 * glint) * (1.0 - u * 0.55);
		sea = mix(sea, vec3(0.86, 0.96, 1.0), smoothstep(0.0022 + 0.0009 * k, 0.0, abs(down - 0.002)) * (0.35 + 0.4 * w) * (1.0 - still * 0.0));
		c = mix(c, sea, in_);
	}
	for (int i = 0; i < 14; i++) {      // spray
		float n = float(i);
		vec2 a = vec2(fract(h(n) + t * 0.02 * (0.4 + h(n + 3.0))), 0.42 + 0.5 * h(n + 7.0) + 0.02 * sin(t * 0.8 + n));
		float r = 0.0018 + 0.004 * h(n + 11.0);
		c += vec3(0.5, 0.65, 0.7) * smoothstep(r, r * 0.3, length(vec2((p.x - a.x) * asp, p.y - a.y))) * h(n + 2.0);
	}
	c *= 1.0 - 0.42 * smoothstep(0.35, 0.95, length((p - 0.5) * vec2(1.0, 1.1)));
	COLOR = vec4(c, 1.0);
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

static func tint_stage(r: ColorRect, skull: bool, still: bool) -> void:
	var m: ShaderMaterial = r.material
	m.set_shader_parameter("high", Color("0b2748") if not skull else Color("08050f"))
	m.set_shader_parameter("low", Color("ef8d62") if not skull else Color("3a1a5c"))
	m.set_shader_parameter("near", Color("04283c") if not skull else Color("0a0616"))
	m.set_shader_parameter("far_", Color("2a93a8") if not skull else Color("2c1a52"))
	m.set_shader_parameter("sun", Color("ffd48a") if not skull else Color("7cff4a"))
	m.set_shader_parameter("still", 1.0 if still else 0.0)
