extends Control

## Shared base for carousel-standard menus (.claude/skills/menu-redesign/SKILL.md, docs/claude/menu-carousel.md).
## `hub.py sync` copies this file into every game whose scripts name "menu_carousel.gd"; edit only
## tools/templates/menu_carousel.gd. Pack-local (not APK): safe on every app version.
##
## A game's Landing style (kit cfg "landing": "carousel", "landing_style": <its script>) does:
##   const Base = preload("res://scripts/games/<id>/menu_carousel.gd")
##   static func build(kit, home: Control) -> Control:
##       var m := MyMenu.new(kit); home.add_child(m); m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); return m
##   class MyMenu extends Base:
##       func build_screens() -> void:          # make screens with add_screen(), fill them with the helpers
##       func accent() -> Color:                # the game's colour (default gold)
##       func thread_art() -> Control:          # the game's thread motif (small); shown on every sub-slide + kit cards
## The base gives: screen roots, the ← corner, a title that fits its row, pill / icon / door / START
## (2026-12-23: corner, icons and doors are bare, only START is a box: §19f; unbox() does it)
## buttons, door rows whose labels share one size, a standard portrait layout (override layout_extra()
## for game parts), the Skull Mode badge parked top-right on the Landing only, and static card_look /
## pause_look for the kit's Records / Options / How to Play / Pause cards.
## Proven on Poker (video_poker_carousel.gd, which predates this base and is not built on it).

const INK := Color("07090c")
const GO := Color("2bd46a")

var kit
var g                     # the game node (kit's parent)
var screens := {}         # id -> Control (full rect)
var canvas: Control = null

func _init(p_kit) -> void:
	kit = p_kit
	name = "Carousel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# the kit's Resume / Quick Play buttons must exist; they stay hidden here
	var holder := Control.new()
	holder.name = "KitButtons"
	holder.visible = false
	add_child(holder)
	kit.resume_btn = Button.new()
	kit.quick_btn = Button.new()
	holder.add_child(kit.resume_btn)
	holder.add_child(kit.quick_btn)
	kit._split_modes()

func _ready() -> void:
	g = kit.get_parent()
	canvas = kit.make_canvas(self) if kit.has_method("make_canvas") else null
	build_screens()
	resized.connect(_layout)
	call_deferred("_layout")

# ---------- for the game to override ----------

func build_screens() -> void:
	pass

func accent() -> Color:
	return Color("e8c15a")

## The small thread motif (a hand of cards, a vial...): top of every sub-slide. null = none.
func thread_art() -> Control:
	return null

## Extra layout for the game's own nodes, after the standard pass. s = screen size.
func layout_extra(_s: Vector2) -> void:
	pass

func set_active(_on: bool) -> void:
	pass

func refresh() -> void:
	pass

## The kit calls this each time a registered screen opens.
func on_screen(id: String) -> void:
	_place_badge()
	var th: Control = screens[id].get_node_or_null("Thread") if screens.has(id) else null
	if th != null:
		for c in th.get_children():
			c.queue_free()
		var a := thread_art()
		if a != null:
			th.add_child(a)
			a.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

# ---------- screens ----------

## A full-rect screen root registered with the kit's router. `thread`: a Thread slot at the top.
func add_screen(id: String, type: String, hero: Control = null, thread: bool = true) -> Control:
	var c := Control.new()
	c.name = id
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screens[id] = c
	if thread and id != "landing":
		var t := Control.new()
		t.name = "Thread"
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(t)
	kit.register_screen(id, type, c, hero if hero != null else c)
	return c

# ---------- building blocks ----------

func corner(parent: Control, glyph: String, cb: Callable) -> Button:
	var b := round_button(glyph, 96)  # 48 dp tap target (MENU008)
	b.name = "Corner"
	b.pressed.connect(cb)
	kit.role(b, "nav")
	parent.add_child(b)
	unbox(b, Color.WHITE)   # 2026-12-23: a bare glyph, no ring (§19f box budget)
	return b

## The screen's title, one big word or two; fits its row (never clipped, never wraps).
func title(parent: Control, text: String) -> Label:
	var l: Label = kit.label(text, 72, accent().lerp(Color.WHITE, 0.5), false, true)
	l.name = "Keyword"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 16)
	l.clip_text = true
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func pill(text: String, color: Color, fs: int, h: float, filled: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, h)
	b.add_theme_font_size_override("font_size", fs)
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = color if filled else Color(0, 0, 0, 0.55)
		if st == "pressed":
			sb.bg_color = color.darkened(0.25) if filled else Color(color, 0.3)
		if st == "disabled":
			sb.bg_color = Color(0.2, 0.2, 0.2, 0.6)
		sb.border_color = color.lightened(0.2)
		sb.set_border_width_all(0 if filled else 3)
		sb.set_corner_radius_all(int(h / 2.0))
		sb.shadow_color = Color(color, 0.4 if filled else 0.0)
		sb.shadow_size = 14
		sb.content_margin_left = 24
		sb.content_margin_right = 24
		b.add_theme_stylebox_override(st, sb)
	var fc := INK if filled else Color.WHITE
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, fc)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.4))
	return b

func round_button(glyph: String, d: float) -> Button:
	var b := pill(glyph, accent(), 38, d, false)
	b.custom_minimum_size = Vector2(d, d)
	for st in ["normal", "hover", "pressed", "focus"]:
		var sb: StyleBoxFlat = b.get_theme_stylebox(st).duplicate()
		sb.content_margin_left = 0
		sb.content_margin_right = 0
		b.add_theme_stylebox_override(st, sb)
	return b

## No box in any state (STANDARDS §19f: max 3 boxes a screen): the text in `col` with a dark outline,
## the game's colour under the finger. The style stays a StyleBoxFlat that draws nothing, so a game
## that copies a door's style box as a StyleBoxFlat (Sudoku's corner radius) keeps working.
## (Named unbox, not bare: Archery Master and Archery Clash have their own bare() with other arguments.)
func unbox(b: Button, col: Color = Color.WHITE) -> Button:
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.draw_center = false
		sb.bg_color = Color(0, 0, 0, 0)
		sb.border_color = Color(0, 0, 0, 0)
		sb.shadow_color = Color(0, 0, 0, 0)
		sb.shadow_size = 0
		var old: StyleBox = b.get_theme_stylebox(st) if b.has_theme_stylebox_override(st) else null
		if old != null:
			for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
				sb.set_content_margin(side, old.get_content_margin(side))
		b.add_theme_stylebox_override(st, sb)
	for k in ["font_color", "font_focus_color"]:
		b.add_theme_color_override(k, col)
	for k in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, accent().lerp(Color.WHITE, 0.25))
	b.add_theme_color_override("font_disabled_color", Color(col, 0.4))
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	b.add_theme_constant_override("outline_size", 12)
	if b.text != "" and b.get_theme_font_size("font_size") < 46:
		b.add_theme_font_size_override("font_size", 46)   # a bare glyph needs the weight the ring gave it
	return b

## A Landing corner icon (🏆 ⚙): role "icon" (max 2 on the Landing).
func icon(glyph: String, cb: Callable) -> Button:
	var b := round_button(glyph, 96)
	b.pressed.connect(cb)
	kit.role(b, "icon")
	unbox(b, Color.WHITE)   # 2026-12-23: a bare glyph, no ring (§19f box budget)
	return b

## The one dominant green button (PLAY / START). Name it "Start" to get the standard place.
func go_button(text: String, cb: Callable, h: float = 120.0) -> Button:
	var b := pill(kit.tr(text), GO, 46, h, true)
	b.name = "Start"
	b.set_meta("go", true)
	kit.role(b, "dominant")
	b.pressed.connect(cb)
	return b

## A row of doors (2-4): put it in a screen; the layout places it.
func door_row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "Doors"
	row.add_theme_constant_override("separation", 14)
	parent.add_child(row)
	return row

## A big door: its picture on top, one word under it (same size across the row), optional sub line.
func door(row: HBoxContainer, word_text: String, art: Control, cb: Callable, sub: Label = null) -> Button:
	var b := pill("", accent(), 30, 230, false)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kit.role(b, "choice")
	b.pressed.connect(cb)
	unbox(b, Color.WHITE)   # 2026-12-23: a door is its picture and its word, no frame (§19f box budget)
	b.button_down.connect(_door_held.bind(b, true))
	b.button_up.connect(_door_held.bind(b, false))
	if art != null:
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(art)
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art.offset_top = 10
		art.offset_bottom = -78
		art.offset_left = 12
		art.offset_right = -12
	var l: Label = kit.label(word_text, 30, Color.WHITE, false, true)
	l.name = "Word"
	l.clip_text = true  # else its own width props it wider than the door and nothing shrinks
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 8)
	b.add_child(l)
	l.resized.connect(fit_row.bind(row))
	l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	l.offset_top = -78 if sub == null else -86
	l.offset_bottom = -34 if sub != null else -14
	if sub != null:
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_child(sub)
		sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		sub.offset_top = -36
		sub.offset_bottom = -8
	row.add_child(b)
	return b

## Marks the picked door: a green line under its word (a line, not a frame: §19f); the others are bare.
## An older app's kit without underline_box: the picked door's word turns green.
## 2026-12-23: was a green ring (a copied StyleBoxFlat, one more box a door); kept below.
func mark(b: Button, on: bool) -> void:
	var line: StyleBoxFlat = null
	if on and kit.has_method("underline_box"):
		line = kit.underline_box(GO)
		line.border_width_bottom = 5
		line.expand_margin_left = -36.0
		line.expand_margin_right = -36.0
		line.expand_margin_bottom = -8.0
	if line != null:
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			b.add_theme_stylebox_override(st, line)
	else:
		unbox(b, Color.WHITE)
	var w: Label = b.get_node_or_null("Word")
	if w != null:
		w.add_theme_color_override("font_color", GO if (on and line == null) else Color.WHITE)

## A door dims a little under the finger (it has no frame to light up).
func _door_held(b: Button, down: bool) -> void:
	if not is_instance_valid(b):
		return
	if down:
		b.set_meta("held_mod", b.modulate)
		b.modulate = Color(b.modulate.r * 0.72, b.modulate.g * 0.72, b.modulate.b * 0.72, b.modulate.a)
	elif b.has_meta("held_mod"):
		b.modulate = b.get_meta("held_mod")
		b.remove_meta("held_mod")

### Marks the picked door (green ring).
#func mark(b: Button, on: bool) -> void:
#	for st in ["normal", "hover", "focus"]:
#		var sb: StyleBoxFlat = b.get_theme_stylebox(st).duplicate()
#		sb.border_color = GO if on else accent().lightened(0.2)
#		sb.set_border_width_all(6 if on else 3)
#		sb.bg_color = Color(GO, 0.22) if on else Color(0, 0, 0, 0.55)
#		b.add_theme_stylebox_override(st, sb)

## Biggest font size up to fs whose one-line text fits width w.
static func fit(l: Control, fs: int, w: float) -> void:
	var font: Font = l.get_theme_font("font")
	while fs > 12 and font.get_string_size(str(l.text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		fs -= 2
	if l.get_theme_font_size("font_size") != fs:
		l.add_theme_font_size_override("font_size", fs)

## The doors in one row share one label size: the biggest that fits the narrowest door.
static func fit_row(row: Node) -> void:
	var fs := 30
	var words: Array = []
	for d in row.get_children():
		var w: Label = d.get_node_or_null("Word")
		if w == null or not d.visible:
			continue
		words.append(w)
		var font := w.get_theme_font("font")
		while fs > 12 and font.get_string_size(w.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w.size.x - 36.0:
			fs -= 1
	for w in words:
		if w.get_theme_font_size("font_size") != fs:
			w.add_theme_font_size_override("font_size", fs)

# ---------- layout: portrait column (landscape: same, centred, narrower) ----------

func _layout() -> void:
	var s := size
	if s.x <= 0.0:
		return
	var pad := 24.0
	var top := 40.0
	var kh := minf(s.y * 0.085, 96.0)
	var colw := minf(s.x - pad * 2.0, 620.0)
	var cx := (s.x - colw) / 2.0
	for id in screens:
		var scr: Control = screens[id]
		for c in scr.get_children():
			match str(c.name):
				"Corner":
					c.position = Vector2(pad, top)
				"Keyword":
					c.position = Vector2(pad + 108, top - 6)
					c.size = Vector2(s.x - (pad + 108) * 2.0, kh * 1.3)  # symmetric: clear of the Skull badge
					fit(c, int(kh), c.size.x)
				"Thread":
					c.position = Vector2(s.x * 0.3, s.y * 0.12)
					c.size = Vector2(s.x * 0.4, s.y * 0.12)
				"Doors":
					c.size = Vector2(colw, s.y * 0.3)
					c.position = Vector2(cx, s.y * 0.28)
					for b in c.get_children():
						b.custom_minimum_size.y = s.y * 0.3
				"Start":
					c.size = Vector2(colw, 120)
					c.position = Vector2(cx, maxf(s.y * 0.66, s.y * 0.92 - 120.0))  # below doors grown at text 1.4
	layout_extra(s)
	if kit.has_method("dress_play"):
		for id in screens:   # the Landing's PLAY and every other screen's Start (§9.8a)
			for b in (screens[id] as Control).find_children("*", "Button", true, false):
				if b.has_meta("go"):
					kit.dress_play(b)
	_place_badge()

## The kit's Skull Mode badge: small, top-right, on the Landing only (never over PLAY or a door).
func _place_badge() -> void:
	var b: Control = null
	for c in get_parent().get_children():
		if c is Control and "top_text" in c:
			b = c
	if b == null:
		return
	b.visible = str(kit.current_screen()) in ["", "landing"]
	b.set_anchors_preset(Control.PRESET_TOP_LEFT)
	b.scale = Vector2(0.6, 0.6)
	b.position = Vector2(size.x - 130.0 * 0.6 - 16.0, 28.0)

# ---------- kit cards (cfg "card_look" / "pause_look") ----------

## cfg "card_look": Callable(<style script>, "card_look") styles Records / Options / How to Play in the
## game's colour. The kit already puts the title on its own row and adds cfg "thread" top-right.
static func card_look(_overlay: Control, title_lbl: Label, nav: Button, color: Color = Color("e8c15a")) -> void:
	var words := title_lbl.text.split(" ", false)
	if words.size() > 1 and words[0].length() <= 2:
		words.remove_at(0)  # drop the emoji
	title_lbl.text = " ".join(words).to_upper()
	title_lbl.add_theme_color_override("font_color", color.lerp(Color.WHITE, 0.5))
	title_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	title_lbl.add_theme_constant_override("outline_size", 14)
	title_lbl.add_theme_font_size_override("font_size", 64)  # >= 4.5% of the height (MENU010); shrinks to fit one line
	title_lbl.resized.connect(func(): fit(title_lbl, 64, title_lbl.size.x - 8.0))
	nav.text = "←"
	nav.set_meta("glyph", true)
	nav.custom_minimum_size = Vector2(96, 96)
	nav.add_theme_font_size_override("font_size", 38)

static func pause_look(title_lbl: Label, color: Color = Color("e8c15a")) -> void:
	title_lbl.add_theme_font_size_override("font_size", 96)
	title_lbl.add_theme_color_override("font_color", color.lerp(Color.WHITE, 0.5))
	title_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	title_lbl.add_theme_constant_override("outline_size", 16)
