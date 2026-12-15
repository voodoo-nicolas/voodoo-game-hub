extends Control

## Hesperia: the new-journey screens (2026-12-12, owner: "the character selection screen looked bad, and
## this is the first screen"). Two carousel slides over the painted cove (menu-redesign rules: one hero
## visual, one keyword, few choices, a thread):
##   HERO  the chosen hero stands large in a pool of light; two body tiles, five hair swatches, NEXT
##   NAME  the same hero steps forward; the name box (top: the phone keyboard covers the bottom), BEGIN
## Replaces the old grid of ten stretched sprites on a black card. Hub-side (full screen resolution).

signal done(hero_name: String, male: bool, hair: String)
signal cancelled

const Art = preload("res://scripts/games/hesperia/game/art.gd")
const Data = preload("res://scripts/games/hesperia/data.gd")
const BG_PATH := "res://games/hesperia/landing_bg.jpg"
const TITLE_FONT_PATH := "res://games/hesperia/fonts/cinzel.ttf"
const HAIRS := ["brown", "black", "blonde", "orange", "white"]
const HAIR_COL := {"brown": Color(0.45, 0.26, 0.1), "black": Color(0.14, 0.13, 0.18), "blonde": Color(0.87, 0.72, 0.34),
	"orange": Color(0.87, 0.36, 0.1), "white": Color(0.9, 0.89, 0.88)}
const GOLD := Color("e8b44a")
const GREEN := Color("36b35c")

## The hero picture, drawn with hard pixels (the backdrop and text stay smooth).
class Stage extends Control:
	var host
	func _draw() -> void:
		host.draw_stage(self)

var male: bool = true
var hair: String = "brown"
var slide: int = 0            # 0 = HERO, 1 = NAME
var t: float = 0.0
var hero_fx: float = 0.25     # hero's x as a fraction of the width
var walk_t: float = 0.0       # > 0: walking (slide change)
var pop_t: float = 0.0        # > 0: just changed look
var bg: Texture2D = null
var title_font: Font = null
var light: GradientTexture2D
var stage: Stage
var ui: Control = null
var edit: LineEdit = null
var typed: String = ""

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if ResourceLoader.exists(BG_PATH):
		bg = load(BG_PATH)
	if ResourceLoader.exists(TITLE_FONT_PATH):
		var fv := FontVariation.new()
		fv.base_font = load(TITLE_FONT_PATH)
		fv.variation_opentype = {"wght": 800}
		title_font = fv
	light = GradientTexture2D.new()
	light.fill = GradientTexture2D.FILL_RADIAL
	light.fill_from = Vector2(0.5, 0.5)
	light.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	light.gradient = g
	light.width = 128
	light.height = 128
	stage = Stage.new()
	stage.host = self
	stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(stage)
	resized.connect(_build)
	_build()

func _process(dt: float) -> void:
	t += dt
	walk_t = maxf(0.0, walk_t - dt)
	pop_t = maxf(0.0, pop_t - dt)
	queue_redraw()
	stage.queue_redraw()

func _unhandled_key_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("ui_cancel"):
		accept_event()
		_back()

# ---------------------------------------------------------------------------------------------- picture

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color(0.03, 0.04, 0.08))
	if bg != null:
		# cover-fit, drifting a little; slide 2 looks further along the shore
		var ts := bg.get_size()
		var k := maxf(size.x / ts.x, size.y / ts.y) * 1.08
		var extra := ts * k - size
		var pan := 0.35 + 0.3 * float(slide) + 0.03 * sin(t * 0.15)
		draw_texture_rect(bg, Rect2(Vector2(-extra.x * clampf(pan, 0.0, 1.0), -extra.y * 0.5), ts * k), false)
	# night falls to the right, where the choices are; a soft band under the title
	var a0 := Color(0.02, 0.03, 0.07, 0.38)
	var a1 := Color(0.02, 0.03, 0.07, 0.86)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]), PackedColorArray([a0, a1, a1, a0]))
	draw_polygon(PackedVector2Array([Vector2(0, size.y * 0.62), Vector2(size.x, size.y * 0.62), size, Vector2(0, size.y)]),
		PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.55), Color(0, 0, 0, 0.55)]))
	# the pool of light the hero stands in
	var feet := _feet()
	var lw := size.y * 0.62
	draw_texture_rect(light, Rect2(feet - Vector2(lw, lw * 0.26) * 0.5, Vector2(lw, lw * 0.26)), false, Color(1.0, 0.82, 0.5, 0.42))
	draw_texture_rect(light, Rect2(feet - Vector2(lw * 0.5, size.y * 0.66), Vector2(lw, size.y * 0.74)), false, Color(1.0, 0.8, 0.5, 0.13))

func _feet() -> Vector2:
	return Vector2(size.x * hero_fx, size.y * 0.84)

func _hero_key() -> String:
	return ("hero_m" if male else "hero_f") + ("" if hair == "brown" else "_" + hair) + "_walk_down"

func draw_stage(ci: CanvasItem) -> void:
	var key := _hero_key()
	var n := Art.anim_frames(key)
	if n == 0:
		return
	var frame := (int(t * 8.0) % n) if walk_t > 0.0 else 0
	var tex := Art.anim_frame_tex(key, frame)
	var ts := tex.get_size()
	var px := floorf(size.y * 0.56 / ts.y)                     # screen units per sprite pixel
	var bob := px if (walk_t <= 0.0 and fposmod(t, 1.6) > 0.8) else 0.0   # breathing: one sprite pixel
	var grow := 1.0 + 0.06 * (pop_t / 0.18)
	var sz := ts * px * grow
	var feet := _feet()
	ci.draw_texture_rect(light, Rect2(feet - Vector2(sz.x * 0.62, px * 2.2), Vector2(sz.x * 1.24, px * 4.4)), false, Color(0, 0, 0, 0.55))
	ci.draw_texture_rect(tex, Rect2(Vector2(feet.x - sz.x * 0.5, feet.y - sz.y + bob), sz), false)

# ---------------------------------------------------------------------------------------------- slides

func _build() -> void:
	if size.x < 10.0:
		return
	if edit != null and is_instance_valid(edit):
		typed = edit.text
	if ui != null and is_instance_valid(ui):
		ui.queue_free()
	edit = null
	ui = Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ui)
	var H := size.y
	var W := size.x
	var x0 := W * 0.5
	var colw := W * 0.44
	var title := Label.new()
	title.text = (tr("Hero") if slide == 0 else tr("Name")).to_upper()
	if title_font != null:
		title.add_theme_font_override("font", title_font)
	title.add_theme_font_size_override("font_size", int(H * 0.13))
	title.add_theme_color_override("font_color", GOLD)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	title.add_theme_constant_override("shadow_offset_y", 3)
	title.position = Vector2(x0, H * 0.07)
	ui.add_child(title)
	var rule := ColorRect.new()
	rule.color = Color(GOLD.r, GOLD.g, GOLD.b, 0.55)
	rule.position = Vector2(x0, H * 0.07 + H * 0.17)
	rule.size = Vector2(colw * 0.34, maxf(2.0, H * 0.004))
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(rule)
	var back := _button("←", Color(1, 1, 1, 0.1), int(H * 0.06))
	back.position = Vector2(maxf(18.0, W * 0.02), maxf(26.0, H * 0.05))
	back.size = Vector2(H * 0.11, H * 0.11)
	back.pressed.connect(_back)
	ui.add_child(back)
	var go := _button((tr("Next") if slide == 0 else tr("Begin")).to_upper() + "  ›", GREEN, int(H * 0.055))
	go.size = Vector2(colw * 0.52, H * 0.14)
	go.position = Vector2(x0 + colw - go.size.x, H * 0.78)
	go.pressed.connect(_next)
	ui.add_child(go)
	if slide == 0:
		_build_look(x0, colw, H)
	else:
		_build_name(x0, colw, H)
	# entrance: pieces fade in one after another
	var i := 0
	for c in ui.get_children():
		if c is Control:
			c.modulate.a = 0.0
			var tw := c.create_tween()
			tw.tween_property(c, "modulate:a", 1.0, 0.22).set_delay(0.04 * float(i))
			i += 1

func _build_look(x0: float, colw: float, H: float) -> void:
	# two body tiles: the sprite itself, in the chosen hair
	var tile := Vector2(H * 0.2, H * 0.27)
	for i in 2:
		var m: bool = i == 0
		var b := _button("", Color(1, 1, 1, 0.06), 10)
		b.position = Vector2(x0 + float(i) * (tile.x + H * 0.03), H * 0.3)
		b.size = tile
		_tile_style(b, m == male)
		var pic := TextureRect.new()
		pic.texture = Art.anim_frame_tex(("hero_m" if m else "hero_f") + ("" if hair == "brown" else "_" + hair) + "_walk_down")
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, int(H * 0.025))
		pic.modulate = Color.WHITE if m == male else Color(0.72, 0.72, 0.78)
		b.add_child(pic)
		b.pressed.connect(_pick_body.bind(m))
		ui.add_child(b)
	# five hair swatches
	var d := minf(H * 0.115, (colw - 4.0 * H * 0.025) / 5.0)
	for i in HAIRS.size():
		var h: String = HAIRS[i]
		var b := Button.new()
		var on := h == hair
		var dd := d if on else d * 0.84                      # the chosen swatch is the big, ringed one
		b.position = Vector2(x0 + float(i) * (d + H * 0.025), H * 0.62) + Vector2(d - dd, d - dd) * 0.5
		b.size = Vector2(dd, dd)
		for st in ["normal", "hover", "pressed", "focus"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = HAIR_COL[h]
			sb.set_corner_radius_all(int(d))
			sb.set_border_width_all(int(maxf(2.0, d * (0.09 if on else 0.04))))
			sb.border_color = Color(1.0, 0.93, 0.7) if on else Color(0, 0, 0, 0.55)
			if on:
				sb.shadow_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.55)
				sb.shadow_size = int(d * 0.14)
			b.add_theme_stylebox_override(st, sb)
		b.pressed.connect(_pick_hair.bind(h))
		ui.add_child(b)

func _build_name(x0: float, colw: float, H: float) -> void:
	edit = LineEdit.new()
	edit.max_length = 12
	edit.text = typed
	edit.placeholder_text = Data.tr_ui("default_name_m") if male else Data.tr_ui("default_name_f")
	edit.add_theme_font_size_override("font_size", int(H * 0.075))
	edit.add_theme_color_override("font_color", Color(1, 0.97, 0.88))
	edit.add_theme_color_override("font_placeholder_color", Color(1, 0.97, 0.88, 0.38))
	edit.add_theme_color_override("caret_color", GOLD)
	for st in ["normal", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.02, 0.03, 0.06, 0.6)
		sb.border_color = GOLD if st == "focus" else Color(GOLD.r, GOLD.g, GOLD.b, 0.5)
		sb.border_width_bottom = int(maxf(2.0, H * 0.006))
		sb.set_corner_radius_all(6)
		sb.content_margin_left = H * 0.03
		sb.content_margin_right = H * 0.03
		edit.add_theme_stylebox_override(st, sb)
	edit.position = Vector2(x0, H * 0.3)
	edit.size = Vector2(colw, H * 0.15)
	edit.text_submitted.connect(_on_submitted)
	ui.add_child(edit)
	edit.grab_focus.call_deferred()

func _button(text: String, col: Color, fs: int) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_color_override("font_color", Color.WHITE)
	for st in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = col.lightened(0.12) if st == "hover" else (col.darkened(0.2) if st == "pressed" else col)
		sb.set_corner_radius_all(12)
		if col.a > 0.5:
			sb.shadow_color = Color(col.r, col.g, col.b, 0.35)
			sb.shadow_size = 10
		b.add_theme_stylebox_override(st, sb)
	return b

func _tile_style(b: Button, on: bool) -> void:
	for st in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.9, 0.7, 0.3, 0.16) if on else Color(0.02, 0.03, 0.07, 0.5)
		sb.set_corner_radius_all(12)
		sb.set_border_width_all(3 if on else 1)
		sb.border_color = GOLD if on else Color(1, 1, 1, 0.16)
		b.add_theme_stylebox_override(st, sb)

# ---------------------------------------------------------------------------------------------- actions

func _pick_body(m: bool) -> void:
	if m == male:
		return
	male = m
	pop_t = 0.18
	_build()

func _pick_hair(h: String) -> void:
	if h == hair:
		return
	hair = h
	pop_t = 0.18
	_build()

func _go(to_slide: int) -> void:
	slide = to_slide
	walk_t = 0.5
	var tw := create_tween()
	tw.tween_property(self, "hero_fx", 0.25 if slide == 0 else 0.3, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_build()

func _next() -> void:
	if slide == 0:
		_go(1)
		return
	var nm := edit.text.strip_edges() if edit != null else ""
	if nm == "":
		nm = Data.tr_ui("default_name_m") if male else Data.tr_ui("default_name_f")
	done.emit(nm, male, hair)

func _on_submitted(_text: String) -> void:
	_next()

func _back() -> void:
	if slide == 1:
		_go(0)
	else:
		cancelled.emit()
