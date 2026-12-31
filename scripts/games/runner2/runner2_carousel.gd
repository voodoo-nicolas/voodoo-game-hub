extends RefCounted

## The Runner 2's menus on the carousel standard (owner 2026-12-14: "sleek, lean, and easy to understand";
## menu-redesign skill, plan in games/runner2/MENU_MAP.md), built on the shared base menu_carousel.gd.
## Landscape. The one canvas is live 3D: the captain's ship cruising past a ringed world (the game's own
## models and space kit), the camera drifting slowly round her.
## Landing: title, PLAY (= Resume "Day 12 · Luna Port", or a new captain), NEW RUN (only when a run is
## saved), 🏆 ⚙, ← Hub, the Skull badge (kit, top-right) and a small footer (developer, age, version).
## Thread: the ship; on the kit's cards she flies across the top-right corner.

const Base = preload("res://scripts/games/runner2/menu_carousel.gd")
const Space = preload("res://scripts/games/runner2/runner2_space.gd")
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
		# §19f: only PLAY keeps a box; ←, NEW RUN, 🏆 and ⚙ are bare glowing glyphs.
		_bare(corner(land, "←", kit._on_hub_pressed), Color.WHITE)
		var tl := title(land, kit.tr("The Runner").to_upper())
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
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
		_bare(new_btn, ACCENT)
		land.add_child(new_btn)
		var rec := icon("🏆", kit.show_records)
		rec.name = "Records"
		_bare(rec, GOLD)
		land.add_child(rec)
		var opt := icon("⚙", kit._show_options)
		opt.name = "Options"
		_bare(opt, ACCENT)
		land.add_child(opt)
		footer = kit.label("", 17, Color(0.8, 0.88, 0.96, 0.8), false, false)
		footer.name = "Footer"
		footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		footer.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		footer.add_theme_constant_override("outline_size", 6)
		land.add_child(footer)

	## A button with no box in any state (§19f): same tap area, a glowing word or glyph.
	func _bare(b: Button, col: Color) -> Button:
		for st in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		for k in ["font_color", "font_focus_color", "font_pressed_color"]:
			b.add_theme_color_override(k, col.lerp(Color.WHITE, 0.3))
		b.add_theme_color_override("font_hover_color", Color.WHITE)
		b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		b.add_theme_constant_override("outline_size", 12)
		return b

	func _footer_text() -> String:
		var parts: Array = []
		if ResourceLoader.exists(BRAND):
			parts.append(str(load(BRAND).DEVELOPER))
		var cat: Node = kit.get_node_or_null("/root/Catalog")
		var game: Dictionary = cat.get_game("runner2") if cat != null and cat.has_method("get_game") else {}
		if cat != null and cat.has_method("rating_text"):
			var r := str(cat.rating_text(game))
			if r != "":
				parts.append(r)
		var v := 0
		if cat != null and cat.has_method("local_version"):
			v = int(cat.local_version("runner2"))
		if v <= 0:
			v = int(game.get("version", 0))
		if v > 0:
			parts.append("v%d" % v)
		var bits := str(game.get("added", "2026-12-14")).split("-")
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
		if s.x < s.y:   # upright: a line of its own under PLAY (it ran off the right edge)
			footer.size.x = s.x - 2.0 * left
			footer.position.x = left
		Base.fit(footer, 17, footer.size.x)

## The Landing's live picture: the ship cruising past a world, the camera drifting round her. A dark
## band on the left keeps the title and PLAY readable.
class Hero extends Control:
	var _ship: Node3D
	var _flame: Node3D
	var _cam: Camera3D
	var _world: Node3D
	var _dust: MultiMeshInstance3D
	var _t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var vp := Space.viewport(self)
		var root := Node3D.new()
		vp.add_child(root)
		root.add_child(Space.environment("cradle_reach"))
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-24, -130, 0)
		sun.light_energy = 1.7
		sun.light_color = Color(1.0, 0.95, 0.86)
		root.add_child(sun)
		_world = Space.planet("earth", 46.0, 3.0)
		_world.position = Vector3(62, -22, -120)
		root.add_child(_world)
		var moon := Space.planet("moon", 7.0, 9.0)
		moon.position = Vector3(-58, 20, -150)
		root.add_child(moon)
		var st := Space.station(7.0, ACCENT)
		st.position = Vector3(30, 9, -52)
		root.add_child(st)
		_ship = Space.ship("Striker", 5.2)
		root.add_child(_ship)
		_flame = Space.flame(0.2)
		_flame.position = Vector3(0, 0, 2.5)
		_ship.add_child(_flame)
		var rim := OmniLight3D.new()
		rim.light_color = ACCENT
		rim.light_energy = 2.4
		rim.omni_range = 16.0
		rim.position = Vector3(-5, 3, 4)
		root.add_child(rim)
		_dust = Space.dust(90)
		root.add_child(_dust)
		_cam = Camera3D.new()
		_cam.fov = 44.0
		_cam.far = 900.0
		root.add_child(_cam)
		var shade := _Shade.new()
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(shade)
		_process(0.0)

	func _process(dt: float) -> void:
		if not is_visible_in_tree():
			return
		_t += dt
		_ship.rotation = Vector3(0.05 * sin(_t * 0.7), 0.0, 0.16 * sin(_t * 0.45))
		_ship.position = Vector3(2.6, 0.25 * sin(_t * 0.9), 0)
		_flame.scale = Vector3(1, 1, 1.5 + 0.3 * sin(_t * 23.0))
		_world.rotation.y = _t * 0.012
		var a := 0.62 + 0.22 * sin(_t * 0.11)
		_cam.position = _ship.position + Vector3(-sin(a) * 11.5, 2.4 + 0.6 * sin(_t * 0.17), cos(a) * 11.5)
		_cam.look_at(_ship.position + Vector3(2.4, 0.2, -3.0))
		Space.update_dust(_dust, _cam.position, Vector3(0, 0, 40.0))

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
