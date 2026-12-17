extends RefCounted

## The Runner's menus on the carousel standard (owner 2026-12-14: "sleek, lean, and easy to understand";
## menu-redesign skill, plan in games/the_runner/MENU_MAP.md), built on the shared base menu_carousel.gd.
## Landscape. The one canvas is the owner's Landing painting, drifting slowly.
## Landing: title, PLAY (= Resume "Day 12 · Luna Port", or a new captain), NEW RUN (only when a run is
## saved), 🏆 ⚙, ← Hub, the Skull badge (kit, top-right) and a small footer (developer, age, version).
## Thread: the ship; on the kit's cards she flies across the top-right corner.

const Base = preload("res://scripts/games/the_runner/menu_carousel.gd")
const ACCENT := Color("4fc3ff")
const GOLD := Color("ffb547")
const BRAND := "res://scripts/common/brand.gd"
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

static func build(kit, home: Control) -> Control:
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

static func thread() -> Control:
	return ShipMark.new()

class Menu extends Base:
	var play_btn: Button
	var play_sub: Label
	var new_btn: Button
	var footer: Label
	var hero: Control

	func accent() -> Color:
		return ACCENT

	func thread_art() -> Control:
		return ShipMark.new()

	func build_screens() -> void:
		hero = Hero.new()
		add_child(hero)
		move_child(hero, 0)
		hero.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var land := add_screen("landing", "landing", hero, false)
		corner(land, "←", kit._on_hub_pressed)
		var tl := title(land, kit.tr("The Runner").to_upper())
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		tl.self_modulate.a = 0.0   # the painting carries the title lettering; the label stays for screen readers and the lints
		tl.add_theme_color_override("font_color", Color("eaf6ff"))
		tl.add_theme_color_override("font_outline_color", Color("04101c"))
		tl.add_theme_constant_override("outline_size", 14)
		play_btn = go_button("PLAY", _on_play, 132)
		play_btn.name = "Play"
		land.add_child(play_btn)
		play_sub = kit.label("", 22, INK, false, true)
		play_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		play_btn.add_child(play_sub)
		play_sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		play_sub.offset_top = -40
		play_sub.offset_bottom = -8
		new_btn = pill(kit.tr("NEW RUN"), ACCENT, 26, 76, false)
		new_btn.name = "NewRun"
		kit.role(new_btn, "primary")
		new_btn.pressed.connect(_new_run)
		land.add_child(new_btn)
		var rec := icon("🏆", kit.show_records)
		rec.name = "Records"
		land.add_child(rec)
		var opt := icon("⚙", kit._show_options)
		opt.name = "Options"
		land.add_child(opt)
		footer = kit.label("", 17, Color(0.8, 0.88, 0.96, 0.8), false, false)
		footer.name = "Footer"
		footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		footer.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		footer.add_theme_constant_override("outline_size", 6)
		land.add_child(footer)

	func _footer_text() -> String:
		var parts: Array = []
		if ResourceLoader.exists(BRAND):
			parts.append(str(load(BRAND).DEVELOPER))
		var cat: Node = kit.get_node_or_null("/root/Catalog")
		var game: Dictionary = cat.get_game("the_runner") if cat != null and cat.has_method("get_game") else {}
		if cat != null and cat.has_method("rating_text"):
			var r := str(cat.rating_text(game))
			if r != "":
				parts.append(r)
		var v := 0
		if cat != null and cat.has_method("local_version"):
			v = int(cat.local_version("the_runner"))
		if v <= 0:
			v = int(game.get("version", 0))
		if v > 0:
			parts.append("v%d" % v)
		var bits := str(game.get("added", "2026-11-02")).split("-")
		if bits.size() >= 2 and bits[1].is_valid_int():
			parts.append("%s %s" % [kit.tr(MONTHS[clampi(bits[1].to_int(), 1, 12) - 1]), bits[0]])
		return " · ".join(parts)

	func on_screen(id: String) -> void:
		super(id)
		hero.visible = id in ["", "landing"]
		if id == "" or id == "landing":
			refresh()

	func set_active(on: bool) -> void:
		if hero != null:
			hero.set_process(on)
		if on:
			on_screen("landing")

	func _has_save() -> bool:
		return kit.cfg.has("resume") and FileAccess.file_exists(str(kit.cfg.get("save_path", "")))

	func _on_play() -> void:
		if _has_save():
			kit._on_resume()
		else:
			_new_run()

	func _new_run() -> void:
		var modes: Array = kit.cfg.get("modes", [])
		if not modes.is_empty():
			kit.start_mode(modes[0])

	func refresh() -> void:
		if play_btn == null:
			return
		var resume := _has_save()
		play_btn.text = kit.tr("RESUME") if resume else kit.tr("PLAY")
		play_sub.text = str(kit.cfg.resume_text.call()) if resume and kit.cfg.has("resume_text") else kit.tr("New captain")
		new_btn.visible = resume
		footer.text = _footer_text()
		_layout()

	## Landscape: the words sit on the left third, the ship owns the rest.
	func layout_extra(s: Vector2) -> void:
		var land: Control = screens.get("landing")
		if land == null or play_btn == null:
			return
		# [Dec-2026 audit] a phone (portrait) crops the painting's sides, so its painted title read "RUNNE";
		# there the Hero pushes the painted title off the top and this text title shows instead.
		var kw0: Control = land.get_node_or_null("Keyword")
		if kw0 != null:
			kw0.self_modulate.a = 1.0 if Hero.narrow(s) else 0.0
		var left := 40.0
		var colw := clampf(s.x * 0.34, 320.0, 470.0)
		var kw: Control = land.get_node("Keyword")
		var kh := clampf(s.y * 0.13, 56.0, 110.0)
		kw.position = Vector2(left, 40.0 + 104.0)
		kw.size = Vector2(minf(s.x * 0.62, 760.0), kh * 1.25)
		Base.fit(kw, int(kh), kw.size.x)
		var rec: Control = land.get_node("Records")
		var opt: Control = land.get_node("Options")
		var hp := maxf(132.0, play_btn.get_combined_minimum_size().y)
		var hn := maxf(76.0, new_btn.get_combined_minimum_size().y) if new_btn.visible else 0.0
		var y := s.y - 56.0 - hp - (hn + 14.0 if new_btn.visible else 0.0)
		y = maxf(y, kw.position.y + kw.size.y + 10.0)
		play_btn.size = Vector2(colw, 0)
		play_btn.position = Vector2(left, y)
		new_btn.size = Vector2(colw, 0)
		new_btn.position = Vector2(left, y + hp + 14.0)
		opt.position = Vector2(s.x - opt.size.x - 32.0, s.y - opt.size.y - 44.0)
		rec.position = Vector2(opt.position.x - rec.size.x - 18.0, opt.position.y)
		footer.size = Vector2(s.x * 0.5, 30)
		footer.position = Vector2(left + colw + 30.0, s.y - 40.0)
		if Hero.narrow(s):   # [Dec-2026 audit] phone: beside the column it ran off the right edge
			footer.size = Vector2(s.x - 40.0, 30)
			footer.position = Vector2(20.0, s.y - 38.0)
		Base.fit(footer, 17, footer.size.x)

## The Landing's picture: the owner's painting of the Runner (games/the_runner/art/landing.webp), filling
## the screen and drifting very slowly. A dark band on the left keeps the title and PLAY readable.
class Hero extends Control:
	const ART := "res://games/the_runner/art/landing.webp"
	var _pic: TextureRect
	var _t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
		_pic = TextureRect.new()
		_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		if ResourceLoader.exists(ART):
			_pic.texture = load(ART)
		add_child(_pic)
		var shade := _Shade.new()
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(shade)
		_process(0.0)

	## A screen too narrow to show the painted title whole (a phone held upright).
	static func narrow(s: Vector2) -> bool:
		return s.x < s.y * 0.8

	func _process(dt: float) -> void:
		if not is_visible_in_tree():
			return
		_t += dt
		# 6% bigger than the screen, sliding inside that margin
		var m := size * 0.06
		var tex := _pic.texture
		if tex != null and narrow(size):
			# [Dec-2026 audit] phone: 40% taller than the screen and anchored to the bottom, so the painted
			# title (top ~38% of the painting) is off screen; the Landing shows its text title instead
			_pic.stretch_mode = TextureRect.STRETCH_SCALE
			var ph := size.y * 1.4
			var pw := ph * float(tex.get_width()) / float(tex.get_height())
			_pic.size = Vector2(pw, ph)
			_pic.position = Vector2((size.x - pw) * 0.5 + m.x * 0.5 * sin(_t * 0.07), size.y - ph)
			return
		if tex != null and size.y > 0.0 and size.x / size.y > float(tex.get_width()) / float(tex.get_height()):
			# [Dec-2026 audit] a window wider than the painting (PC hub, ~1540 x 720): COVERED centred it and
			# cut off the painted title ("THE"); fit the width and keep the top (title) in view instead
			_pic.stretch_mode = TextureRect.STRETCH_SCALE
			var w := size.x + m.x
			var h := w * float(tex.get_height()) / float(tex.get_width())
			_pic.size = Vector2(w, h)
			_pic.position = Vector2(-m.x * 0.5 + m.x * 0.5 * sin(_t * 0.07), -m.y * 0.5 * (1.0 + sin(_t * 0.05)))
			return
		_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_pic.size = size + m
		_pic.position = -m * 0.5 + Vector2(m.x * 0.5 * sin(_t * 0.07), m.y * 0.5 * sin(_t * 0.05))

class _Shade extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		# left band (text side) and a soft floor, as a few stacked strips (cheap draw_rect)
		var n := 24
		for i in n:
			var f := float(i) / float(n)
			draw_rect(Rect2(Vector2(size.x * 0.55 * f, 0), Vector2(size.x * 0.55 / n + 1.0, size.y)), Color(0.01, 0.03, 0.07, 0.62 * (1.0 - f) * (1.0 - f)))
		for i in 10:
			var f := float(i) / 10.0
			draw_rect(Rect2(Vector2(0, size.y * (0.82 + 0.18 * f)), Vector2(size.x, size.y * 0.018 + 1.0)), Color(0, 0, 0, 0.5 * f))

## The thread: the ship's outline, crossing its slot once each time it shows.
class ShipMark extends Control:
	var t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		visibility_changed.connect(_restart)

	func _restart() -> void:
		t = 0.0
		queue_redraw()

	func _process(dt: float) -> void:
		if is_visible_in_tree() and t < 1.2:
			t += dt
			queue_redraw()

	func _draw() -> void:
		var s := size
		if s.x <= 1.0:
			return
		var k := 1.0 - pow(1.0 - clampf(t / 1.2, 0.0, 1.0), 3.0)
		var u := minf(s.y, s.x * 0.3) / 44.0
		var at := Vector2(lerpf(-40.0 * u, s.x * 0.5, k), s.y * 0.5)
		draw_line(at + Vector2(-70, 0) * u, at + Vector2(-(70 + 120 * (1.0 - k * 0.5)), 0) * u, Color(ACCENT, 0.5), 4.0 * u)
		var pts := PackedVector2Array([at + Vector2(-34, 14) * u, at + Vector2(34, 0) * u, at + Vector2(-34, -14) * u, at + Vector2(-22, 0) * u, at + Vector2(-34, 14) * u])
		draw_polyline(pts, ACCENT, 3.0 * u)
