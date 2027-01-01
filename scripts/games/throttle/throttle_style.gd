extends RefCounted

## Throttle: the look of the race screen, the result card and every menu: a race day in the dirt. Squared letters
## that lean a little, slabs of dark earth with a torn end (as if swiped on with a muddy glove), tyre tracks, and
## orange for whatever matters. The menus stand on a sunset stage: ridges, dust, and a trail running through it.

const NIGHT := Color("17100b")
const GLASS := Color(0.075, 0.05, 0.035, 0.78)
const ORANGE := Color("ff8a1f")
const BLUE := ORANGE                     # the light colour of edges and signs
const GOLD := Color("ffcb2e")
const RED := Color("f0432e")
const GO := Color("55d13a")
const PLAY := Color("ff8a1f")             # the big button: muddy orange (owner 2026-12-31: no green PLAY)
const PLAY_INK := Color("2a1204")
const SKY := Color("63d3ff")             # the nitro
const LEAN := 0.16
const FACE := "res://games/throttle/fonts/race.ttf"
const TITLE := "res://games/throttle/fonts/title.ttf"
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
		f.variation_embolden = 0.25 if heavy else 0.0
		f.variation_transform = Transform2D(Vector2(1.0, 0.13), Vector2(0.0, 1.0), Vector2.ZERO)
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
		c.draw_string_outline(f, at, txt, al, w, fs, o, Color(0.05, 0.03, 0.02, col.a * 0.9))
	c.draw_string(f, at, txt, al, w, fs, col)
	return fs

static func wide(c: Control, txt: String, fs: int) -> float:
	return font(c).get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x

## A slab's corners. `left` / `right`: does that end lean (one that starts at the screen's edge does not).
static func strip(r: Rect2, left: bool = true, right: bool = true, lean: float = LEAN) -> PackedVector2Array:
	var k := r.size.y * lean
	return PackedVector2Array([r.position + Vector2(k if left else 0.0, 0), Vector2(r.end.x + (k if right else 0.0), r.position.y),
		Vector2(r.end.x, r.end.y), Vector2(r.position.x, r.end.y)])

## A slab with a torn end on the right (`flip`: on the left): seven fingers of mud, none the same length.
static func torn(r: Rect2, deep: float, flip: bool = false) -> PackedVector2Array:
	var p := PackedVector2Array([Vector2(r.position.x, r.position.y)])
	var bite := [0.35, 0.95, 0.5, 0.8, 0.1, 0.62, 0.3, 1.0, 0.45, 0.7, 0.0, 0.4]
	var n := bite.size()
	for i in n:
		p.append(Vector2(r.end.x - deep * float(bite[i]), r.position.y + r.size.y * i / (n - 1.0)))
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

## The print of a knobbly tyre: two rows of slanted lugs with blocks between them. `along` = moves it (0..1).
static func tread(c: CanvasItem, r: Rect2, col: Color, along: float = 0.0) -> void:
	var h := r.size.y
	var step := h * 0.42
	var n := int(ceil(r.size.x / step)) + 1
	var pts := PackedVector2Array()
	for i in range(-1, n):
		var x := r.position.x + (i + fposmod(along, 1.0)) * step
		for lane in [[0.06, 0.34, 0.16], [0.94, 0.66, 0.16], [0.42, 0.58, 0.0]]:
			var a := Vector2(x, r.position.y + h * float(lane[0]))
			var b := Vector2(x + step * float(lane[2]) * 2.0, r.position.y + h * float(lane[1]))
			if a.x >= r.position.x and b.x <= r.end.x:
				pts.append(a)
				pts.append(b)
	if pts.size() > 1:
		c.draw_multiline(pts, col, h * 0.13)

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
	return Color("7cff4a") if skull else ORANGE

# ---------- buttons ----------

## kind: "go" (the one big action: a lit green slab, a tyre track running through its torn end), "side" (dark earth
## with an orange edge) or "bare" (just letters).
class RaceButton extends Button:
	const S = preload("res://scripts/games/throttle/throttle_style.gd")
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
					S.fill(self, S.torn(r.grow(4.0 + k * 5.0), deep), Color(base, 0.14 - k * 0.05 + 0.03 * sin(t * 2.6)))
			S.fill(self, S.torn(Rect2(r.position + Vector2(0, 6), r.size), deep), base.darkened(0.62))
			S.fill(self, S.torn(r, deep), base)
			draw_rect(Rect2(0, 0, s.x - deep * 1.02, s.y * 0.46), Color(1, 1, 1, 0.13))
			# the tyre track, rolling
			var tw := minf(s.y * 1.35, s.x * 0.24)
			S.tread(self, Rect2(s.x - deep - tw, s.y * 0.16, tw, s.y * 0.68), Color(0.16, 0.06, 0.01, 0.5 if not disabled else 0.25), t * (0.9 if not hot else 2.4))
			_words(Rect2(16.0, 0, s.x - deep - tw - 22.0, s.y), fs, S.PLAY_INK if not disabled else Color(1, 1, 1, 0.55), 0.0)
		elif kind == "side":
			var edge: Color = S.accent(skull)
			var deep := minf(s.y * 0.32, s.x * 0.08)
			S.fill(self, S.torn(r, deep), Color(0.1, 0.065, 0.045, 0.92) if not hot else Color(0.2, 0.12, 0.07, 0.96))
			draw_rect(Rect2(0, 0, 8.0, s.y), edge if not on else S.GOLD)
			if hot or on:
				draw_rect(Rect2(8.0, s.y - 5.0, s.x - deep - 8.0, 5.0), edge if not on else S.GOLD)
			_words(Rect2(16.0, 0, s.x - deep - 24.0, s.y), fs, Color.WHITE if not disabled else Color(1, 1, 1, 0.45), 3.0)
		else:
			_words(Rect2(0, 0, s.x, s.y), fs, (S.GOLD if on else (S.accent(skull) if hot or down else Color.WHITE)) if not disabled else Color(1, 1, 1, 0.4), -1.0)
			if on:
				S.tread(self, Rect2(s.x * 0.14, s.y - 15.0, s.x * 0.72, 14.0), S.accent(skull))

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

## The game's money: a chain ring, not a gold piece.
static func coin(c: CanvasItem, at: Vector2, r: float) -> void:
	var p := PackedVector2Array()
	for i in 24:
		p.append(at + Vector2.from_angle(TAU * i / 24.0) * r * (1.06 if i % 4 < 2 else 0.84))
	c.draw_colored_polygon(p, GOLD.darkened(0.12))
	c.draw_circle(at, r * 0.68, GOLD.lightened(0.2))
	c.draw_circle(at, r * 0.4, NIGHT)
	c.draw_circle(at, r * 0.24, GOLD)

static func lock(c: CanvasItem, at: Vector2, r: float, col: Color) -> void:
	c.draw_arc(at - Vector2(0, r * 0.2), r * 0.5, PI, TAU, 14, col, r * 0.22, true)
	c.draw_rect(Rect2(at + Vector2(-r * 0.72, -r * 0.22), Vector2(r * 1.44, r * 1.1)), col)
	c.draw_circle(at + Vector2(0, r * 0.22), r * 0.2, NIGHT)

# ---------- what is behind a menu ----------

## Evening over the hills: a low sun, four ridges one behind the other with haze between them, dust in the light, and
## a rutted trail in front that rolls towards you.
const STAGE := """
shader_type canvas_item;
uniform vec3 high : source_color = vec3(0.10, 0.07, 0.10);
uniform vec3 low : source_color = vec3(0.85, 0.36, 0.12);
uniform vec3 near : source_color = vec3(0.09, 0.055, 0.035);
uniform vec3 sun : source_color = vec3(1.0, 0.72, 0.35);
uniform vec2 size = vec2(1280.0, 720.0);
uniform float still = 0.0;
float h(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
float h2(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float n1(float x) { float i = floor(x); float f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(h(i), h(i + 1.0), f); }
float n2(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec2 p = UV;
	float asp = size.x / size.y;
	float t = TIME * (1.0 - still);
	vec3 c = mix(high, low, smoothstep(0.0, 0.62, p.y));
	vec2 sp = vec2((p.x - 0.72) * asp, p.y - 0.42);
	c += sun * (0.55 * exp(-length(sp) * 3.2) + 0.5 * smoothstep(0.085, 0.078, length(sp)));
	for (int i = 0; i < 4; i++) {
		float k = float(i);
		float x = p.x * asp * (1.1 + k * 0.5) + k * 7.3 + t * 0.004 * (k + 1.0);
		float top = 0.44 + k * 0.07 - 0.13 * n1(x * 1.7) - 0.04 * n1(x * 5.3) - 0.008 * n1(x * 31.0) * k;
		vec3 ridge = mix(low * 0.62, near, (k + 1.0) / 4.4);
		ridge = mix(ridge, low * 0.7, 0.35 * smoothstep(top, top + 0.2, p.y) * (1.0 - k / 4.0));
		c = mix(c, ridge, smoothstep(top, top + 0.003, p.y));
	}
	// the trail in front, running to the sun
	float hz = 0.7;
	float d = max(p.y - hz, 0.0001);
	float depth = 0.09 / d;
	float mid = 0.62 + 0.1 * depth * 0.4;
	float across = (p.x - mix(0.5, 0.66, exp(-d * 9.0))) * asp / (d * 2.6 + 0.02);
	float ground = step(hz, p.y);
	float trail = smoothstep(1.0, 0.86, abs(across) + 0.1 * n2(vec2(across * 3.0, depth * 9.0 + t * 0.5)));
	float ruts = 0.0;
	for (int i = 0; i < 3; i++) {
		float o = (float(i) - 1.0) * 0.45 + 0.08 * sin(depth * 2.0 + float(i) * 2.0 + t * 0.3);
		ruts += smoothstep(0.1, 0.02, abs(across - o));
	}
	float grain = n2(vec2(across * 14.0, depth * 40.0 + t * 1.6));
	vec3 dirt = mix(near * 1.2, low * 0.42, 0.45 + 0.35 * grain);
	dirt *= 1.0 - 0.45 * clamp(ruts, 0.0, 1.0);
	vec3 side = near * (0.65 + 0.4 * n2(vec2(across * 6.0, depth * 18.0 + t * 0.7)));
	vec3 floor_c = mix(side, dirt, trail);
	floor_c = mix(low * 0.5, floor_c, smoothstep(0.0, 0.12, d));
	c = mix(c, floor_c, ground);
	// dust in the light
	for (int i = 0; i < 12; i++) {
		float n = float(i);
		vec2 at = vec2(fract(h(n) + t * 0.012 * (0.4 + h(n + 3.0))), 0.25 + 0.6 * h(n + 7.0) + 0.03 * sin(t * 0.4 + n));
		float r = 0.003 + 0.007 * h(n + 11.0);
		float q = length(vec2((p.x - at.x) * asp, p.y - at.y));
		c += sun * 0.35 * smoothstep(r, r * 0.3, q) * h(n + 2.0);
	}
	c *= 1.0 - 0.45 * smoothstep(0.35, 0.95, length((p - 0.5) * vec2(1.0, 1.1)));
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
	m.set_shader_parameter("high", Color("1c1420") if not skull else Color("08050f"))
	m.set_shader_parameter("low", Color("c4581f") if not skull else Color("3a1a5c"))
	m.set_shader_parameter("near", Color("1c120b") if not skull else Color("0a0612"))
	m.set_shader_parameter("sun", Color("ffb45a") if not skull else Color("7cff4a"))
	m.set_shader_parameter("still", 1.0 if still else 0.0)
