extends RefCounted

## DEATH menus on the carousel standard (menu-redesign skill, STOCK tier for now -- the flagship pass is M4;
## games/death/MENU_MAP.md), built on the shared base menu_carousel.gd.
## Owner 2026-12-14: the Landing is the owner's picture (games/death/landing_bg.webp: smoky black, the red
## "Death" title top-centre, a skeleton with a grenade on the right) with "the menu on the left half of the
## background image, under the title, in the empty portion". The picture carries the title: no second one
## (the painted title is a TextureRect "TitleArt" cut from the same picture, laid exactly over it).
## Landing: PLAY (= Resume / last battle), VS CPU, 2 PLAYERS, 🏆 ⚙, ← Hub, footer (Viral logo, developer,
## age rating, version, month made). VS CPU -> HOW HARD? (Easy / Normal / Hard doors).
## Thread: a little skull bounces across each slide as it opens.

const Base = preload("res://scripts/games/death/menu_carousel.gd")
const ART := "res://games/death/landing_bg.webp"
const LOGO := "res://games/death/viral_logo.png"
const BRAND := "res://scripts/common/brand.gd"
const ACCENT := Color("e8343a")
const BONE := Color("e9dcc2")
const DIFF := [Color("7dff3a"), Color("ffb020"), Color("ff3a3a")]
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
const LEVEL_KEYS := ["cpu1", "cpu2", "cpu3"]
## Where things sit in the picture (fractions of landing_bg.webp, measured from its pixels):
const TITLE_BOX := Rect2(0.32, 0.015, 0.345, 0.215)   # the painted "Death"
const MENU_X := Vector2(0.04, 0.6)                    # the empty smoke left of the skeleton

static func build(kit, home: Control) -> Control:
	# the picture fills the screen: hide the kit's flat Landing backdrop
	var bg := home.get_child(0) if home.get_child_count() > 0 else null
	if bg is ColorRect:
		bg.color = Color(0, 0, 0, 0)
	var m := Menu.new(kit)
	home.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return m

static func options(_kit, _body: VBoxContainer) -> void:
	pass

static func card_look(overlay: Control, title_lbl: Label, nav: Button, color: Color = ACCENT) -> void:
	Base.card_look(overlay, title_lbl, nav, color)

static func pause_look(title_lbl: Label, color: Color = ACCENT) -> void:
	Base.pause_look(title_lbl, color)

## The thread motif for the kit's cards (cfg "thread").
static func thread() -> Control:
	return Art.new("thread")

class Menu extends Base:
	var play_btn: Button
	var play_sub: Label
	var doors: Array = []
	var footer: Control
	var heroes := {}
	var title_art: TextureRect

	func accent() -> Color:
		return ACCENT

	func thread_art() -> Control:
		return Art.new("thread")

	func build_screens() -> void:
		var land := add_screen("landing", "landing", _hero("landing"))
		corner(land, "←", kit._on_hub_pressed)
		if ResourceLoader.exists(ART):
			var at := AtlasTexture.new()
			at.atlas = load(ART)
			var ts: Vector2 = at.atlas.get_size()
			at.region = Rect2(TITLE_BOX.position * ts, TITLE_BOX.size * ts)
			title_art = TextureRect.new()
			title_art.name = "TitleArt"
			title_art.texture = at
			title_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			title_art.stretch_mode = TextureRect.STRETCH_SCALE
			title_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
			land.add_child(title_art)
			land.move_child(title_art, 0)   # the ← corner draws over it on narrow screens
		else:
			title(land, "DEATH")
		play_btn = go_button("PLAY", _on_play, 120)
		play_btn.name = "Play"
		land.add_child(play_btn)
		play_sub = kit.label("", 22, INK, false, true)
		play_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		play_btn.add_child(play_sub)
		play_sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		play_sub.offset_top = -36
		play_sub.offset_bottom = -6
		var cpu := pill(kit.tr("VS CPU"), BONE, 30, 92, false)
		cpu.name = "Cpu"
		kit.role(cpu, "primary")
		cpu.pressed.connect(kit.go_screen.bind("cpu"))
		land.add_child(cpu)
		var two := pill(kit.tr("2 PLAYERS"), ACCENT, 30, 92, false)
		two.name = "Two"
		kit.role(two, "primary")
		two.pressed.connect(_start.bind("2p"))
		land.add_child(two)
		var rec := icon("🏆", kit.show_records)
		rec.name = "Records"
		land.add_child(rec)
		var opt := icon("⚙", kit._show_options)
		opt.name = "Options"
		land.add_child(opt)
		footer = _footer()
		land.add_child(footer)
		# VS CPU: how hard (one decision, three doors; a door starts the battle).
		var sc := add_screen("cpu", "setup", _hero("cpu"))
		corner(sc, "←", kit.back_screen)
		title(sc, kit.tr("HOW HARD?"))
		var row := door_row(sc)
		for i in 3:
			doors.append(door(row, kit.tr(["EASY", "NORMAL", "HARD"][i]), Art.new("d%d" % i), _start.bind(LEVEL_KEYS[i])))

	func _hero(id: String) -> Control:
		var h := Art.new("bg_" + id)
		heroes[id] = h
		add_child(h)
		move_child(h, 0)
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		return h

	## Viral skull logo + "Viral · Ages 7+ · v1 · Dec 2026": small, at the bottom of the menu column.
	func _footer() -> Control:
		var row := HBoxContainer.new()
		row.name = "Footer"
		row.alignment = BoxContainer.ALIGNMENT_BEGIN
		row.add_theme_constant_override("separation", 10)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if ResourceLoader.exists(LOGO):
			var tex := TextureRect.new()
			tex.texture = load(LOGO)
			tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tex.custom_minimum_size = Vector2(36, 36)
			tex.modulate = Color(1, 1, 1, 0.8)
			tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(tex)
		var l: Label = kit.label(_footer_text(), 18, Color(0.85, 0.82, 0.8, 0.85), false, false)
		l.name = "FooterText"
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		l.add_theme_constant_override("outline_size", 6)
		row.add_child(l)
		return row

	func _footer_text() -> String:
		var parts: Array = []
		if ResourceLoader.exists(BRAND):
			parts.append(str(load(BRAND).DEVELOPER))
		var cat: Node = kit.get_node_or_null("/root/Catalog")
		var game: Dictionary = cat.get_game("death") if cat != null and cat.has_method("get_game") else {}
		if cat != null and cat.has_method("rating_text"):
			var r := str(cat.rating_text(game))
			if r != "":
				parts.append(r)
		else:
			parts.append(kit.tr("Ages %d+") % 7)
		var v := 0
		if cat != null and cat.has_method("local_version"):
			v = int(cat.local_version("death"))
		if v <= 0:
			v = int(game.get("version", 0))
		if v > 0:
			parts.append("v%d" % v)
		var added := str(game.get("added", "2026-12-14"))  # the game's first release (manifest "added")
		var bits := added.split("-")
		if bits.size() >= 2 and bits[1].is_valid_int():
			parts.append("%s %s" % [kit.tr(MONTHS[clampi(bits[1].to_int(), 1, 12) - 1]), bits[0]])
		return " · ".join(parts)

	func on_screen(id: String) -> void:
		super(id)
		for k in heroes:
			(heroes[k] as Control).visible = k == id or (id == "" and k == "landing")
		if id == "" or id == "landing":
			refresh()
		if id == "cpu":
			var last := str(kit._last_mode().get("key", "cpu2"))
			for i in doors.size():
				mark(doors[i], LEVEL_KEYS[i] == last)

	func set_active(on: bool) -> void:
		if on:
			on_screen("landing")

	func _mode(k: String) -> Dictionary:
		for m in kit.cfg.get("modes", []):
			if str(m.get("key", "")) == k:
				return m
		return {}

	func _start(k: String) -> void:
		var m := _mode(k)
		if not m.is_empty():
			kit.start_mode(m)

	func _has_save() -> bool:
		return kit.cfg.has("resume") and FileAccess.file_exists(str(kit.cfg.get("save_path", "")))

	## PLAY: the saved battle, else the last kind of battle, else Normal.
	func _on_play() -> void:
		if _has_save():
			kit._on_resume()
		elif not kit._last_mode().is_empty():
			kit._on_quick()
		else:
			_start("cpu2")

	func _mode_name(k: String) -> String:
		match k:
			"cpu1": return kit.tr("vs Computer · Easy")
			"cpu3": return kit.tr("vs Computer · Hard")
			"2p": return kit.tr("2 Players")
		return kit.tr("vs Computer · Normal")

	func refresh() -> void:
		if play_btn == null:
			return
		var resume := _has_save()
		play_btn.text = kit.tr("RESUME") if resume else kit.tr("PLAY")
		if resume and kit.cfg.has("resume_text"):
			play_sub.text = str(kit.cfg.resume_text.call())
		else:
			play_sub.text = _mode_name(str(kit._last_mode().get("key", "cpu2")))
		if footer != null:
			(footer.get_node("FooterText") as Label).text = _footer_text()

	func layout_extra(s: Vector2) -> void:
		var land: Control = screens["landing"]
		var ar := Rect2(Vector2.ZERO, s)
		if title_art != null:
			ar = Art.art_rect(s, title_art.texture.atlas)
			title_art.position = ar.position + TITLE_BOX.position * ar.size
			title_art.size = TITLE_BOX.size * ar.size
		# the menu column: the empty smoke left of the skeleton, under the painted title
		var left := maxf(ar.position.x + ar.size.x * MENU_X.x, 24.0)
		var right := minf(ar.position.x + ar.size.x * MENU_X.y, s.x * 0.62)
		var colw := minf(right - left, 560.0)
		var cx := (left + right - colw) / 2.0
		var top := (TITLE_BOX.end.y * s.y) + 12.0
		var cn: Control = land.get_node("Corner")
		if cx < cn.position.x + cn.size.x + 8.0:
			top = maxf(top, cn.position.y + cn.size.y + 12.0)   # never under the ← corner (text 1.4)
		var foot_h := 44.0
		var bottom := s.y - foot_h - 18.0
		var c: Button = land.get_node("Cpu")
		var t: Button = land.get_node("Two")
		var rec: Control = land.get_node("Records")
		var opt: Control = land.get_node("Options")
		# heights shrink to the room left (text 1.4 shrinks the canvas), never under a 48 dp tap target
		var room := bottom - top - rec.size.y - 2.0 * 14.0
		var hp := clampf(room * 0.55, 84.0, 130.0)
		var hs := clampf(room - hp, 72.0, 96.0)
		hp = maxf(hp, play_btn.get_combined_minimum_size().y)
		var y := top
		play_btn.custom_minimum_size.y = hp
		play_btn.size = Vector2(colw, hp)
		play_btn.position = Vector2(cx, y)
		Base.fit(play_btn, 46, colw - 60.0)
		y += hp + 14.0
		var half := (colw - 14.0) / 2.0
		for b in [c, t]:
			b.custom_minimum_size.y = hs
			b.size = Vector2(half, hs)
			Base.fit(b, 30, half - 52.0)
		c.position = Vector2(cx, y)
		t.position = Vector2(cx + half + 14.0, y)
		y += hs + 14.0
		rec.position = Vector2(cx, y)
		opt.position = Vector2(cx + rec.size.x + 20.0, y)
		var fw := maxf(colw, 300.0)
		footer.position = Vector2(cx, s.y - foot_h - 10.0)
		if y + rec.size.y > footer.position.y - 4.0:
			# no room under the icons (text 1.4): the footer sits beside them
			var fx := opt.position.x + opt.size.x + 20.0
			fw = maxf(cx + colw - fx, 160.0)
			footer.position = Vector2(fx, y + (rec.size.y - foot_h) / 2.0)
		footer.size = Vector2(fw, foot_h)
		var ft := footer.get_node_or_null("FooterText")
		if ft != null:
			Base.fit(ft, 18, fw - 50.0)
		# HOW HARD?: the doors sit low, the skeleton's grenade shows between the title and the doors
		var kh := minf(s.y * 0.1, 96.0)
		var kw: Control = screens["cpu"].get_node("Keyword")
		kw.position = Vector2(132.0, 40.0)
		kw.size = Vector2(s.x - 264.0, kh * 1.3)
		Base.fit(kw, int(kh), kw.size.x)
		var th: Control = screens["cpu"].get_node_or_null("Thread")
		if th != null:
			th.position = Vector2(s.x * 0.3, 40.0 + kh * 1.3 + 4.0)
			th.size = Vector2(s.x * 0.4, s.y * 0.1)
		var row: Control = screens["cpu"].get_node("Doors")
		var dw := minf(s.x - 48.0, 900.0)
		row.size = Vector2(dw, s.y * 0.42)
		row.position = Vector2((s.x - dw) / 2.0, s.y * 0.5)
		for b in row.get_children():
			b.custom_minimum_size.y = s.y * 0.42

## Menu pictures: "bg_landing" (the owner's picture, fitted), "bg_cpu" (the same picture, the camera moved
## in on the skeleton and its grenade, darkened under the doors), "thread" (a little skull bounces across),
## "d0".."d2" (difficulty doors: one, two, three skulls glaring in the level's colour).
class Art extends Control:
	var kind := ""
	var t := 0.0
	var tex: Texture2D = null

	func _init(k: String) -> void:
		kind = k
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if k.begins_with("bg_") and ResourceLoader.exists(ART):
			tex = load(ART)

	## Where the picture lands on a screen of size s: fit to the height; a screen narrower than the picture
	## keeps its right side (the skeleton), a wider one centres it and fades its edges into black.
	static func art_rect(s: Vector2, tex: Texture2D) -> Rect2:
		var ts := tex.get_size()
		var k := s.y / ts.y
		var w := ts.x * k
		var x0 := s.x - w if w >= s.x else (s.x - w) / 2.0
		return Rect2(x0, 0, w, s.y)

	func _ready() -> void:
		visibility_changed.connect(_restart)
		resized.connect(queue_redraw)

	func _restart() -> void:
		t = 0.0
		queue_redraw()

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		if kind == "thread" and t < 2.2 or kind.begins_with("d"):
			t += delta
			queue_redraw()

	func _draw() -> void:
		var s := size
		if s.x <= 1.0:
			return
		if kind == "bg_landing":
			_landing(s)
		elif kind == "bg_cpu":
			_zoomed(s)
		elif kind == "thread":
			_thread(s)
		else:
			_door(s, int(kind.substr(1)))

	func _landing(s: Vector2) -> void:
		draw_rect(Rect2(Vector2.ZERO, s), Color.BLACK)
		if tex == null:
			return
		var r: Rect2 = art_rect(s, tex)
		draw_texture_rect(tex, r, false)
		# a wider screen than the picture: its edges melt into the black (one smooth gradient each side)
		if r.position.x > 0.0:
			var fw := r.size.x * 0.08
			draw_texture_rect(_fade(0), Rect2(r.position.x, 0, fw, s.y), false)
			draw_texture_rect(_fade(1), Rect2(r.end.x - fw, 0, fw, s.y), false)

	var _fades: Array = []

	## 0: black -> clear, left to right; 1: the mirror.
	func _fade(i: int) -> GradientTexture2D:
		if _fades.is_empty():
			for k in 2:
				var gr := Gradient.new()
				gr.set_color(k, Color(0, 0, 0, 1))
				gr.set_color(1 - k, Color(0, 0, 0, 0))
				var gt := GradientTexture2D.new()
				gt.gradient = gr
				gt.width = 256
				gt.height = 4
				_fades.append(gt)
		return _fades[i]

	## Camera moved in on the skeleton and its grenade (top right of the picture), dark at the bottom.
	func _zoomed(s: Vector2) -> void:
		draw_rect(Rect2(Vector2.ZERO, s), Color.BLACK)
		if tex == null:
			return
		var ts := tex.get_size()
		var src := Rect2(ts.x * 0.655, ts.y * 0.06, ts.x * 0.345, ts.x * 0.345 * s.y / s.x)  # right of the title
		if src.end.y > ts.y:
			src.position.y = maxf(0.0, ts.y - src.size.y)
		draw_texture_rect_region(tex, Rect2(Vector2.ZERO, s), src, Color(0.55, 0.5, 0.5))
		var n := 12
		var b0 := s.y * 0.42
		for i in n:
			var a := 0.85 * float(i + 1) / n
			draw_rect(Rect2(0, b0 + (s.y - b0) * i / n, s.x, (s.y - b0) / n + 1.0), Color(0, 0, 0, a))
		for i in n:
			var a := 0.6 * (1.0 - float(i) / n)
			draw_rect(Rect2(0, s.y * 0.25 * i / n, s.x, s.y * 0.25 / n + 1.0), Color(0, 0, 0, a))

	## A cartoon skull: bone dome, jaw, dark eye holes with a glow of `eye`.
	func _skull(c: Vector2, r: float, eye: Color, glow: float) -> void:
		draw_circle(c, r, BONE)
		draw_rect(Rect2(c.x - r * 0.55, c.y + r * 0.45, r * 1.1, r * 0.55), BONE)
		for sx in [-1.0, 1.0]:
			var e := c + Vector2(sx * r * 0.38, r * 0.1)
			draw_circle(e, r * 0.27, Color("1a0d0d"))
			draw_circle(e, r * (0.1 + 0.06 * glow), eye)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, r * 0.35), c + Vector2(-r * 0.1, r * 0.55),
			c + Vector2(r * 0.1, r * 0.55)]), Color("1a0d0d"))
		for i in 4:
			var x := c.x - r * 0.42 + i * r * 0.28
			draw_line(Vector2(x, c.y + r * 0.68), Vector2(x, c.y + r * 0.98), Color("5a4a3a"), maxf(1.0, r * 0.06))

	## A little skull bounces across the slide and lands.
	func _thread(s: Vector2) -> void:
		var h := s.y
		var u := clampf(t / 1.6, 0.0, 1.0)
		var x := lerpf(s.x * 0.1, s.x * 0.9, u)
		var hop := absf(sin(u * PI * 3.0)) * (1.0 - u * 0.7)
		var y := h * 0.78 - hop * h * 0.55
		_skull(Vector2(x, y), h * 0.16, ACCENT, 1.0)

	## Difficulty door: one, two or three skulls, eyes glowing in the level's colour (pulsing).
	func _door(s: Vector2, d: int) -> void:
		var col: Color = DIFF[d]
		var r := minf(s.x / 7.5, s.y * 0.22)
		var glow := 0.5 + 0.5 * sin(t * (2.0 + d))
		var n := d + 1
		for i in n:
			var off := (i - (n - 1) / 2.0) * r * 2.3
			_skull(Vector2(s.x / 2.0 + off, s.y * 0.5 - (r * 0.15 if i == n / 2 and n == 3 else 0.0)), r, col, glow)
