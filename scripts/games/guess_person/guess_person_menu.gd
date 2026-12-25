extends RefCounted

## Guess the Person menus, carousel standard, STOCK tier (owner 2026-12-09: "do a stock carousel";
## .claude/skills/menu-redesign/SKILL.md, map + plan in games/guess_person/MENU_MAP.md).
## Built on the shared base menu_carousel.gd. Screens: landing + level ("HOW HARD?"); Records,
## Options, Pause and How to Play are the kit's own (cfg "records", "pause": "carousel").
## Thread: the game's face cards (a small fanned hand of them on every sub-slide).

const Base = preload("res://scripts/games/guess_person/menu_carousel.gd")
const GOLD := Color("ffd23d")

static func build(kit, home: Control) -> Control:
	var m := Menu.new(kit)
	home.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return m

static func options(_kit, _body: VBoxContainer) -> void:
	pass

static func card_look(overlay: Control, title_lbl: Label, nav: Button, color: Color = GOLD) -> void:
	Base.card_look(overlay, title_lbl, nav, color)
	# Keyword >= 4.5% of the height (MENU010), shrunk to the width the bar gives it (text scale 1.4).
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	title_lbl.clip_text = true
	title_lbl.add_theme_font_size_override("font_size", 64)  # 96 pushed Records to scroll at 1.4
	title_lbl.resized.connect(_fit_title.bind(title_lbl))
	nav.custom_minimum_size = Vector2(104, 104)

static func _fit_title(t: Label) -> void:
	var font := t.get_theme_font("font")
	var fs := 64
	while fs > 40 and font.get_string_size(t.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > t.size.x:
		fs -= 4
	if t.get_theme_font_size("font_size") != fs:
		t.add_theme_font_size_override("font_size", fs)

## cfg "card_restyle": every button the kit adds to a card later gets a 48 dp tap target (MENU008).
static func card_restyle(n: Node) -> void:
	if n is Button:
		var b: Button = n
		if b.custom_minimum_size.y > 0.0 and b.custom_minimum_size.y < 96.0:  # only the small ones (On / Off)
			b.custom_minimum_size.y = 96.0

static func pause_look(title_lbl: Label, color: Color = GOLD) -> void:
	Base.pause_look(title_lbl, color)

## The Landing hero: the crowd of faces from the cover for the current skin (the cover's own title
## is cropped off: the Landing title is a real label, MENU010). Falls back to the drawn cards.
class Cover extends Control:
	const CROP := 0.41   # the cover's title band (top 41%)
	var g
	var pic: TextureRect
	var shown := ""
	func _ready() -> void:
		clip_contents = true
		pic = TextureRect.new()
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_SCALE
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(pic)
		resized.connect(_fit)
	## The picture for the current skin, shifted up so its title band falls outside the box.
	func _fit() -> void:
		if g == null or pic == null:
			return
		var path: String = g.COVER_KILLER if g._crook() else g.COVER_PERSON
		if path != shown and ResourceLoader.exists(path):
			pic.texture = load(path)
			shown = path
		var full_h := size.y / (1.0 - CROP)
		pic.position = Vector2(0, -full_h * CROP)
		pic.size = Vector2(size.x, full_h)
		queue_redraw()
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(GOLD, 0.9), false, 3.0)

## The thread: a few face cards, fanned (the game's own drawing).
class Hand extends Control:
	var g
	var n := 3
	var t := 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(d: float) -> void:
		t += d
		queue_redraw()
	func _draw() -> void:
		if g == null or not g.has_method("_draw_card"):
			return
		var ppl: Array = Hand.sample()
		var h := minf(size.y, size.x / (0.5 + 0.45 * n))
		var w := h * 0.78
		var total := w + (n - 1) * w * 0.55
		var x0 := (size.x - total) / 2.0
		for i in n:
			var lift := sin(t * 2.0 + i * 0.9) * h * 0.03
			var r := Rect2(Vector2(x0 + i * w * 0.55, (size.y - h) / 2.0 + lift), Vector2(w, h))
			var rot := (i - (n - 1) / 2.0) * 0.12
			var c := r.get_center()
			draw_set_transform(c, rot, Vector2.ONE)
			g._draw_card(self, Rect2(-r.size / 2.0, r.size), ppl[i % ppl.size()], true)
			draw_rect(Rect2(-r.size / 2.0, r.size), Color(GOLD, 0.8), false, 2.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	static func sample() -> Array:
		var base := {"glasses": false, "hat": false, "beard": false, "long": false, "eyes": "brown", "earrings": false,
			"weapon": "knife", "scar": false, "tattoo": false, "disguise": "none", "tone": "light", "style": 0,
			"hat_c": "c83a3a", "gshape": "round", "neck_tat": false}
		var a := base.duplicate(); a.merge({"name": "Ana", "hair": "red", "long": true, "gender": "woman", "skin": "f2c9a0", "shirt": "e86aa8", "glasses": true}, true)
		var b := base.duplicate(); b.merge({"name": "Ben", "hair": "black", "beard": true, "gender": "man", "skin": "9a6440", "shirt": "3d6fd8", "hat": true, "weapon": "bat"}, true)
		var c := base.duplicate(); c.merge({"name": "Hana", "hair": "blond", "gender": "woman", "skin": "e8b48e", "shirt": "3da85a", "earrings": true, "style": 2, "disguise": "mask"}, true)
		return [a, b, c]

class Menu extends Base:
	var play_btn: Button
	var play_sub: Label
	var cover: Cover
	var doors: Array = []

	func accent() -> Color:
		return GOLD

	func thread_art() -> Control:
		var h := Hand.new()
		h.g = g
		return h

	func build_screens() -> void:
		# ----- Landing: cover (title) · PLAY · HOW HARD? · 🏆 ⚙ · ← -----
		cover = Cover.new()
		cover.name = "Cover"
		cover.g = g
		cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var land := add_screen("landing", "landing", cover)
		land.add_child(cover)
		_bare(corner(land, "←", Callable(kit, "_on_hub_pressed")))  # STANDARDS §19f: only PLAY keeps a box
		var tl: Label = kit.label("", 80, GOLD, false, true)
		tl.name = "Title"
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		tl.add_theme_constant_override("outline_size", 18)
		tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		land.add_child(tl)
		play_btn = go_button("PLAY", _on_play, 140)
		play_btn.name = "Play"
		for st in ["normal", "hover", "pressed", "focus"]:
			var psb: StyleBoxFlat = play_btn.get_theme_stylebox(st).duplicate()
			psb.content_margin_bottom = 30
			play_btn.add_theme_stylebox_override(st, psb)
		play_sub = kit.label("", 24, INK, false, true)
		play_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		play_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		play_btn.add_child(play_sub)
		play_sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		play_sub.offset_top = -40
		play_sub.offset_bottom = -8
		land.add_child(play_btn)
		var hb := pill(kit.tr("HOW HARD?"), accent(), 34, 100, false)
		hb.name = "Level"
		kit.role(hb, "primary")
		hb.pressed.connect(kit.go_screen.bind("level"))
		_bare(hb)
		land.add_child(hb)
		var icons := HBoxContainer.new()
		icons.name = "Icons"
		icons.alignment = BoxContainer.ALIGNMENT_CENTER
		icons.add_theme_constant_override("separation", 28)
		land.add_child(icons)
		icons.add_child(_bare(icon("🏆", kit.go_screen.bind("records"))))
		icons.add_child(_bare(icon("⚙", kit.go_screen.bind("options"))))
		# ----- HOW HARD?: three doors, the CPU's level (more cards = sharper CPU) -----
		var lv := add_screen("level", "setup")
		_bare(corner(lv, "←", kit.back_screen))
		title(lv, kit.tr("HOW HARD?"))
		var row := door_row(lv)
		var words := ["EASY", "NORMAL", "HARD"]
		for i in 3:
			var art := Hand.new()
			art.g = g
			art.n = i + 1
			doors.append(_bare(door(row, kit.tr(words[i]), art, _start.bind(i))))  # §19f: the cards and a word, no frame

	func _mark_bare(b: Button, on: bool) -> void:
		for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0, 0, 0, 0)
			sb.border_color = GO
			sb.border_width_bottom = 6 if on else 0
			b.add_theme_stylebox_override(st, sb)

	## STANDARDS §19f box budget: this button is drawn with no frame and no fill (the text or picture alone).
	func _bare(b: Button) -> Button:
		for st in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.add_theme_color_override("font_hover_color", Color.WHITE)
		return b

	func _start(i: int) -> void:
		var ms: Array = kit.cfg.get("modes", [])
		if i < ms.size():
			kit.start_mode(ms[i])

	func _on_play() -> void:
		if kit.cfg.has("save_path") and FileAccess.file_exists(str(kit.cfg.save_path)):
			kit._on_resume()
			return
		var m: Dictionary = kit._last_mode()
		if m.is_empty():
			_start(1)
		else:
			kit.start_mode(m)

	func on_screen(id: String) -> void:
		super(id)
		if cover:
			cover._fit()
		var tl: Label = screens.landing.get_node_or_null("Title")
		if tl:
			# Dec-2026 audit: the line break is written \n. It was a real line break in this file: on a
			# Windows checkout that is CR+LF, so the title showed an empty line between its two lines
			# (PERSON sat on the picture) and the Spanish title was never found.
			# (old code: the same two calls with a real line break inside the quotes)
			tl.text = kit.tr("GUESS THE\nKILLER") if g._crook() else kit.tr("GUESS THE\nPERSON")
			_layout()
		var saved: bool = kit.cfg.has("save_path") and FileAccess.file_exists(str(kit.cfg.save_path))
		var last := _last_index()
		if play_sub:
			play_sub.text = kit.tr("Resume") if saved else kit.tr(["Easy", "Normal", "Hard"][last])
		for i in doors.size():
			#mark(doors[i], i == last)
			_mark_bare(doors[i], i == last)  # STANDARDS §19f: the picked level gets a green line, not a ring

	func _last_index() -> int:
		var m: Dictionary = kit._last_mode()
		var ms: Array = kit.cfg.get("modes", [])
		for i in ms.size():
			if str(ms[i].get("key", "")) == str(m.get("key", "")) and not m.is_empty():
				return i
		return 1

	func layout_extra(s: Vector2) -> void:
		var pad := 24.0
		var colw := minf(s.x - pad * 2.0, 620.0)
		var cx := (s.x - colw) / 2.0
		for id in screens:  # 48 dp corners (MENU008)
			var cn: Control = screens[id].get_node_or_null("Corner")
			if cn:
				cn.custom_minimum_size = Vector2(104, 104)
				cn.size = Vector2(104, 104)
			var kw: Control = screens[id].get_node_or_null("Keyword")
			if kw:  # clear of the bigger corner
				kw.position.x = pad + 128
				kw.size.x = s.x - (pad + 128) * 2.0 + 40.0
				Base.fit(kw, int(minf(s.y * 0.085, 96.0)), kw.size.x)
		# Landing, top to bottom in fractions of the height (portrait phone and the wide PC window alike).
		var land: Control = screens.landing
		var tl: Label = land.get_node("Title")
		tl.position = Vector2(pad + 110, s.y * 0.03)
		tl.size = Vector2(s.x - (pad + 110) * 2.0 - 20.0, s.y * 0.22)
		var fs := int(clampf(minf(s.y * 0.07, s.x * 0.1), 40, 110))
		var font: Font = tl.get_theme_font("font")
		for line in tl.text.split("\n"):  # longest line fits the row
			while fs > 40 and font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > tl.size.x:
				fs -= 4
		tl.add_theme_font_size_override("font_size", fs)
		var ch := s.y * 0.26
		var cw := minf(s.x - pad * 2.0, ch * 2.09)
		ch = cw / 2.09
		cover.position = Vector2((s.x - cw) / 2.0, s.y * 0.27)
		cover.size = Vector2(cw, ch)
		var y := cover.position.y + ch + s.y * 0.03
		var ph := clampf(s.y * 0.11, 100, 150)
		play_btn.custom_minimum_size = Vector2(0, ph)
		play_btn.position = Vector2(cx, y)
		play_btn.size = Vector2(colw, ph)
		var hb: Control = land.get_node("Level")
		var hh := clampf(s.y * 0.075, 100, 110)
		hb.custom_minimum_size = Vector2(0, hh)
		hb.position = Vector2(cx + colw * 0.12, y + ph + s.y * 0.02)
		hb.size = Vector2(colw * 0.76, hh)
		var ic: Control = land.get_node("Icons")
		#ic.size = Vector2(colw, 104)
		#ic.position = Vector2(cx, minf(hb.position.y + hh + s.y * 0.02, s.y - 120))
		# Dec-2026 audit: the row takes the height its buttons need (on a PC window they are taller than
		# 104 and stuck out over HOW HARD?).
		var ih: float = maxf(104.0, ic.get_combined_minimum_size().y)
		ic.size = Vector2(colw, ih)
		ic.position = Vector2(cx, minf(hb.position.y + hh + s.y * 0.02, s.y - ih - 16.0))
		if s.x > s.y * 1.15:   # a low PC window: HOW HARD? and the icons share one row (they sat on each other)
			hb.position.x = cx
			hb.size.x = colw * 0.6
			ic.position = Vector2(cx + colw * 0.6, hb.position.y + (hh - ih) / 2.0)
			ic.size.x = colw * 0.4
		cover._fit()
		# HOW HARD?: bigger doors, clear of the fanned cards (the base leaves the lower 40% of the
		# screen empty; on a PC window the doors were 100 px wide and the cards sat on the heading).
		var lvs: Control = screens.get("level")
		if lvs:
			var wide: bool = s.x > s.y * 1.15
			var th: Control = lvs.get_node_or_null("Thread")
			if th:
				th.position = Vector2(s.x * 0.3, s.y * (0.17 if wide else 0.13))
				th.size = Vector2(s.x * 0.4, s.y * (0.16 if wide else 0.13))
			var dr: Control = lvs.get_node_or_null("Doors")
			if dr:
				var dw: float = minf(s.x - pad * 2.0, 1100.0 if wide else 660.0)
				var dh: float = s.y * (0.5 if wide else 0.44)
				for b in dr.get_children():
					b.custom_minimum_size.y = dh
				dr.size = Vector2(dw, dh)
				dr.position = Vector2((s.x - dw) / 2.0, s.y * (0.38 if wide else 0.32))
