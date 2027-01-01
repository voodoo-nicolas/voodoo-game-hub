extends RefCounted

## Color Sort menus, carousel standard (.claude/skills/menu-redesign/SKILL.md; map +
## plan in games/color_sort/MENU_MAP.md). Landing layout: MENU_STYLES S4 Monument.
## The kit calls build(kit, home) (cfg "landing" + "landing_style"); this registers
## landing / modes / campaign / how_hard with the kit's router; Records, Options,
## Pause and How to Play are the kit's own (cfg "records", "pause": "carousel").
## Thread: the game's vials. A shelf of them is the menu canvas; every screen is a
## camera position on it (MenuCanvas, app 0.49+; older apps: same screens, no motion).

const TITLE_FONT := "res://games/color_sort/title.ttf"
const ART := "res://games/color_sort/landing_bg.jpg"
const LIQ := [Color("ff5ab4"), Color("4ddcff"), Color("ffe14d"), Color("7cff6b"), Color("ff8a3d"),
	Color("a66bff"), Color("ff4d5e"), Color("3dffc8"), Color("f2f2f2"), Color("3a7bff")]
const INK := Color("0a0a20")
const GOLD := Color("ffe14d")
const CYAN := Color("4ddcff")

static func build(kit, home: Control) -> Control:
	var m := Menu.new(kit)
	home.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return m

static func options(_kit, _body: VBoxContainer) -> void:
	pass

## ---------- the canvas layers ----------

## Far layer: the game's own key art, darkened (reframed by the camera).
class ArtLayer extends Control:
	var tex: Texture2D
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), INK)
		if tex:
			var k := maxf(size.x / tex.get_width(), size.y / tex.get_height())
			var ts := Vector2(tex.get_width(), tex.get_height()) * k
			draw_texture_rect(tex, Rect2((size - ts) / 2.0, ts), false, Color(0.42, 0.42, 0.55))
		for i in 8:  # soft dark fade toward the bottom, where the vial shelf stands
			var f := i / 8.0
			draw_rect(Rect2(Vector2(0, size.y * (0.6 + 0.05 * i)), Vector2(size.x, size.y * 0.05 + 1.0)), Color(INK, 0.1 + 0.6 * f))
		draw_rect(Rect2(Vector2(0, size.y * 0.99), Vector2(size.x, size.y * 0.01)), Color(INK, 0.75))

## Near layer: three shelves of vials across the wide canvas; one pours now and then.
class ShelfLayer extends Control:
	var t := 0.0
	var vials: Array = []   # [{r: Rect2 (fractions), bands: Array}]
	var pour_i := 0
	func _init() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for row in 1:
			var y := 0.93
			var count := 22
			for i in count:
				var bands: Array = []
				for b in rng.randi_range(1, 4):
					bands.append(LIQ[rng.randi_range(0, LIQ.size() - 1)])
				var x := 0.03 + i * (0.94 / count) + rng.randf_range(-0.004, 0.004)
				vials.append({"r": Rect2(x, y - 0.075, 0.022, 0.075), "bands": bands, "ph": rng.randf() * TAU})
	func _process(delta: float) -> void:
		t += delta
		if fmod(t, 3.0) < delta:
			pour_i = (pour_i + 4) % vials.size()
		queue_redraw()
	func _draw() -> void:
		for row in 1:
			var y := 0.93 * size.y
			draw_rect(Rect2(size.x * 0.03, y + 2.0, size.x * 0.94, 8.0), Color("2a2450"))
			draw_rect(Rect2(size.x * 0.03, y + 10.0, size.x * 0.94, 3.0), Color(0, 0, 0, 0.4))
		var ph := fmod(t, 3.0) / 3.0
		for i in vials.size():
			var v: Dictionary = vials[i]
			var fr: Rect2 = v.r
			var r := Rect2(fr.position * size, fr.size * size)
			r.position.y += sin(t * 1.4 + float(v.ph)) * 2.0
			var tilt := 0.0
			var glow := 0.0
			if i == pour_i:
				tilt = sin(ph * PI) * 0.9   # tilts over, pours, rights itself (never teleports)
				glow = sin(ph * PI)
			ColorSortMenuDraw.vial(self, r, v.bands, glow, tilt)
			if i == pour_i and ph > 0.3 and ph < 0.7 and not v.bands.is_empty():
				var lip := Vector2(r.end.x + r.size.x * 0.4, r.position.y + r.size.y * 0.2)
				draw_line(lip, lip + Vector2(r.size.x * 0.4, r.size.y * 0.9), v.bands[-1], maxf(3.0, r.size.x * 0.18))

## Static draw helper reachable from inner classes.
class ColorSortMenuDraw:
	static func vial(c: CanvasItem, r: Rect2, bands: Array, glow: float = 0.0, tilt: float = 0.0) -> void:
		var cx := r.position.x + r.size.x / 2.0
		c.draw_set_transform_matrix(Transform2D(tilt, Vector2(cx, r.end.y)) * Transform2D(0.0, Vector2(-cx, -r.end.y)))
		var inner := r.grow(-r.size.x * 0.12)
		var n := bands.size()
		if n > 0:
			var top := inner.position.y + inner.size.y * 0.15
			var bh := (inner.end.y - top) / float(n)
			for i in n:
				var y0 := inner.end.y - bh * (i + 1)
				var lq := StyleBoxFlat.new()
				lq.bg_color = bands[i]
				if i == 0:
					lq.corner_radius_bottom_left = int(inner.size.x / 2.0)
					lq.corner_radius_bottom_right = int(inner.size.x / 2.0)
				c.draw_style_box(lq, Rect2(inner.position.x, y0, inner.size.x, bh + 1.0))
		var glass := StyleBoxFlat.new()
		glass.bg_color = Color(1, 1, 1, 0.06)
		glass.draw_center = true
		glass.border_color = Color(1, 1, 1, 0.55 + 0.4 * glow)
		glass.set_border_width_all(maxi(2, int(r.size.x * 0.07)))
		glass.corner_radius_bottom_left = int(r.size.x / 2.0)
		glass.corner_radius_bottom_right = int(r.size.x / 2.0)
		glass.corner_radius_top_left = 3
		glass.corner_radius_top_right = 3
		if glow > 0.0:
			glass.shadow_color = Color(CYAN, 0.4 * glow)
			glass.shadow_size = int(r.size.x * 0.5)
		c.draw_style_box(glass, r)
		c.draw_rect(Rect2(r.position.x + r.size.x * 0.24, r.position.y + r.size.y * 0.12, r.size.x * 0.1, r.size.y * 0.55), Color(1, 1, 1, 0.2))
		c.draw_set_transform_matrix(Transform2D.IDENTITY)

## A tile's own illustration (Modes): campaign path, hourglass vial, calm vial.
class TileArt extends Control:
	var kind := ""
	var t := 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(d: float) -> void:
		t += d
		queue_redraw()
	func _draw() -> void:
		var s := size
		var h := s.y * 0.8
		var w := h * 0.32
		match kind:
			"campaign":
				var pts := PackedVector2Array()
				for i in 9:
					var f := i / 8.0
					pts.append(Vector2(s.x * (0.1 + 0.8 * f), s.y * (0.8 - 0.6 * f) + sin(f * 7.0) * s.y * 0.08))
				draw_polyline(pts, Color(CYAN, 0.6), 6.0)
				for i in [0, 3, 6]:
					ColorSortMenuDraw.vial(self, Rect2(pts[i] - Vector2(w * 0.35, h * 0.55), Vector2(w * 0.7, h * 0.55)), [LIQ[i % 4], LIQ[(i + 1) % 4]], 0.0, 0.0)
				ColorSortMenuDraw.vial(self, Rect2(pts[8] - Vector2(w * 0.5, h * 0.75), Vector2(w, h * 0.75)), [GOLD, GOLD, GOLD], 0.5 + 0.5 * sin(t * 3.0), 0.0)
			"timed":
				var c := Vector2(s.x / 2.0, s.y / 2.0)
				var top := PackedVector2Array([c + Vector2(-w, -h * 0.45), c + Vector2(w, -h * 0.45), c])
				var bot := PackedVector2Array([c, c + Vector2(w, h * 0.45), c + Vector2(-w, h * 0.45)])
				var f := fmod(t * 0.25, 1.0)
				draw_colored_polygon(top, Color(1, 1, 1, 0.08))
				draw_colored_polygon(bot, Color(1, 1, 1, 0.08))
				draw_colored_polygon(PackedVector2Array([c + Vector2(-w * (1.0 - f), -h * 0.45 * (1.0 - f)), c + Vector2(w * (1.0 - f), -h * 0.45 * (1.0 - f)), c]), LIQ[0])
				draw_colored_polygon(PackedVector2Array([c + Vector2(-w * f, h * 0.45 * (1.0 - f)), c + Vector2(w * f, h * 0.45 * (1.0 - f)), c + Vector2(w, h * 0.45), c + Vector2(-w, h * 0.45)]), LIQ[0])
				draw_line(c, c + Vector2(0, h * 0.45), Color(LIQ[0], 0.8), 3.0)
				draw_polyline(PackedVector2Array([c + Vector2(-w, -h * 0.45), c + Vector2(w, -h * 0.45), c + Vector2(-w, h * 0.45), c + Vector2(w, h * 0.45), c + Vector2(-w, -h * 0.45)]), Color(1, 1, 1, 0.7), 3.0)
			"relax":
				var r := Rect2(Vector2(s.x / 2.0 - w * 0.6, s.y * 0.1), Vector2(w * 1.2, h))
				ColorSortMenuDraw.vial(self, r, [LIQ[3], LIQ[1], LIQ[5]], 0.0, sin(t * 0.8) * 0.06)
				for i in 4:
					var by := r.end.y - fmod(t * 30.0 + i * 25.0, r.size.y * 0.8)
					draw_rect(Rect2(r.position.x + r.size.x * (0.3 + 0.12 * i), by, 5, 5), Color(1, 1, 1, 0.5))

## A difficulty vial for "HOW HARD?": as many colours as the puzzle has.
class HardVial extends Control:
	var colors := 4
	var picked := false
	var lift := 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(d: float) -> void:
		lift = move_toward(lift, 1.0 if picked else 0.0, d * 5.0)
		queue_redraw()
	func _draw() -> void:
		var w := minf(size.x * 0.55, size.y * 0.28)
		var r := Rect2(Vector2(size.x / 2.0 - w / 2.0, size.y * 0.2 - lift * size.y * 0.06), Vector2(w, size.y * 0.76))
		var bands: Array = []
		for i in colors:
			bands.append(LIQ[i % LIQ.size()])
		ColorSortMenuDraw.vial(self, r, bands, lift, 0.0)


## ---------- the screens ----------

class Menu extends Control:
	var kit
	var canvas: Control = null
	var art: ArtLayer
	var shelf: ShelfLayer
	var title_font: Font
	var landing: Control
	var modes: Control
	var campaign: Control
	var how_hard: Control
	var play_btn: Button
	var play_sub: Label
	var path_scroll: ScrollContainer
	var path_box: Control
	var stars_chip: Label
	var hard_vials: Array = []
	var hard_pick := 1
	var _w := 720.0

	func _init(p_kit) -> void:
		kit = p_kit
		name = "ColorSortMenu"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		kit.resume_btn = _hidden()
		kit.quick_btn = _hidden()
		kit._split_modes()

	## The kit's Resume / Quick Play buttons, kept for its refresh() but never shown
	## (PLAY does both): they live in a hidden holder, so visible = true can't show them.
	func _hidden() -> Button:
		if not has_node("KitButtons"):
			var holder := Control.new()
			holder.name = "KitButtons"
			holder.visible = false
			add_child(holder)
		var b := Button.new()
		get_node("KitButtons").add_child(b)
		return b

	func _ready() -> void:
		if ResourceLoader.exists(TITLE_FONT):
			title_font = load(TITLE_FONT)
		art = ArtLayer.new()
		if ResourceLoader.exists(ART):
			art.tex = load(ART)
		shelf = ShelfLayer.new()
		canvas = kit.make_canvas(self)
		if canvas != null:
			canvas.add_layer(art, 0.35)
			canvas.add_layer(shelf, 1.0)
			canvas.set_camera("landing", Vector2(0.5, 0.62), 1.0)
			canvas.set_camera("modes", Vector2(0.85, 0.4), 1.7)
			canvas.set_camera("campaign", Vector2(0.15, 0.3), 1.6)
			canvas.set_camera("how_hard", Vector2(0.55, 0.45), 1.9)
		else:
			for l in [art, shelf]:
				add_child(l)
				l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# each slide its own light over the shared shelf (skill §2.1: never the same background)
		landing = _screen()
		modes = _screen(Color("ff5ab4", 0.42))
		campaign = _screen(Color("1a6bff", 0.5))
		how_hard = _screen(Color("39d353", 0.36))
		_build_landing()
		_build_modes()
		_build_campaign()
		_build_how_hard()
		kit.register_screen("landing", "landing", landing, shelf)
		kit.register_screen("modes", "modes", modes, shelf)
		kit.register_screen("campaign", "level_select", campaign, shelf)
		kit.register_screen("how_hard", "setup", how_hard, shelf)
		resized.connect(_layout)
		call_deferred("_layout")

	func set_active(on: bool) -> void:
		shelf.set_process(on)

	func refresh() -> void:
		var g = kit.get_parent()
		var can_resume: bool = kit.cfg.has("save_path") and FileAccess.file_exists(str(kit.cfg.save_path))
		var sub := ""
		if can_resume and kit.cfg.has("resume_text"):
			sub = str(kit.cfg.resume_text.call()).split(" · ")[0]  # context only ("Level 28"), not moves
			if sub.begins_with(kit.tr("Moves: %d").split(":")[0]):
				sub = kit.tr("RELAX")
		elif g and "progress" in g:
			sub = kit.tr("Level %d") % int(g.progress.level)
		# the context rides inside PLAY (skill §3: PLAY shows context), never as a line under it
		play_btn.text = kit.tr("RESUME") if can_resume else kit.tr("PLAY")
		play_sub.text = sub
		_fill_path()

	func _screen(tint: Color = Color(0, 0, 0, 0)) -> Control:
		var c := Control.new()
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if tint.a > 0.0:
			var t := Glow.new()
			t.col = tint
			c.add_child(t)
			t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		return c

	## The screen's keyword, big (≥ 8% of the height).
	func _keyword(parent: Control, text: String, y: float, size_frac: float = 0.09) -> Label:
		var l := Label.new()
		l.text = text
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if title_font:
			l.add_theme_font_override("font", title_font)
		l.add_theme_color_override("font_color", Color.WHITE)
		l.add_theme_color_override("font_outline_color", Color("ff5ab4"))
		l.add_theme_constant_override("outline_size", 10)
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
		l.add_theme_constant_override("shadow_offset_y", 6)
		l.set_meta("size_frac", size_frac)
		l.set_meta("y", y)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(l)
		return l

	func _pill(text: String, color: Color, font_size: int, h: float, filled: bool) -> Button:
		var b := Button.new()
		b.text = text
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, h)
		b.add_theme_font_size_override("font_size", font_size)
		if title_font:
			b.add_theme_font_override("font", title_font)
		for st in ["normal", "hover", "pressed", "focus"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = color if filled else Color(color, 0.12)
			if st == "pressed":
				sb.bg_color = color.darkened(0.2) if filled else Color(color, 0.3)
			sb.border_color = color.lightened(0.3)
			sb.set_border_width_all(0 if filled else 3)
			sb.set_corner_radius_all(int(h / 2.0))
			sb.shadow_color = Color(color, 0.45 if filled else 0.0)
			sb.shadow_size = 14
			sb.content_margin_left = 28
			sb.content_margin_right = 28
			b.add_theme_stylebox_override(st, sb)
		b.add_theme_color_override("font_color", INK if filled else Color.WHITE)
		b.add_theme_color_override("font_pressed_color", INK if filled else Color.WHITE)
		b.add_theme_color_override("font_hover_color", INK if filled else Color.WHITE)
		return b

	func _icon(glyph: String, cb: Callable) -> Button:
		var b := _pill(glyph, CYAN, 38, 100, false)
		b.custom_minimum_size.x = 100
		# §19f (2026-12-25): bare signs; the ring round each one made five boxes on the Landing.
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.add_theme_font_size_override("font_size", 52)
		b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
		b.add_theme_constant_override("outline_size", 8)
		b.pressed.connect(cb)
		kit.role(b, "icon")
		return b

	func _corner(parent: Control, glyph: String, cb: Callable) -> Button:
		var b := _icon(glyph, cb)
		kit.role(b, "nav")
		b.custom_minimum_size = Vector2(96, 96)
		b.set_meta("corner", true)
		parent.add_child(b)
		return b

	# ----- Landing: title · PLAY · MODES · 🏆 ⚙ · ← -----

	func _build_landing() -> void:
		_corner(landing, "←", Callable(kit, "_on_hub_pressed"))
		_keyword(landing, "COLOR\nSORT", 0.2, 0.11).name = "Title"
		var col := VBoxContainer.new()
		col.name = "Col"
		col.add_theme_constant_override("separation", 14)
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		landing.add_child(col)
		play_btn = _pill(kit.tr("PLAY"), GOLD, 54, 150, true)
		for st in ["normal", "hover", "pressed", "focus"]:
			var psb: StyleBoxFlat = play_btn.get_theme_stylebox(st).duplicate()
			psb.content_margin_bottom = 34
			play_btn.add_theme_stylebox_override(st, psb)
		kit.role(play_btn, "dominant")
		play_btn.pressed.connect(_on_play)
		col.add_child(play_btn)
		# the context ("Level 28") on a small line inside PLAY, under the big word
		play_btn.add_theme_constant_override("content_margin_bottom", 30)
		play_sub = kit.label("", 24, INK, false, true)
		play_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		play_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		play_btn.add_child(play_sub)
		play_sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		play_sub.offset_top = -40
		play_sub.offset_bottom = -8
		var mb := _pill(kit.tr("MODES"), CYAN, 34, 100, false)
		kit.role(mb, "primary")
		mb.pressed.connect(kit.go_screen.bind("modes"))
		col.add_child(mb)
		var icons := HBoxContainer.new()
		icons.alignment = BoxContainer.ALIGNMENT_CENTER
		icons.add_theme_constant_override("separation", 24)
		col.add_child(icons)
		icons.add_child(_icon("🏆", kit.go_screen.bind("records")))
		icons.add_child(_icon("⚙", kit.go_screen.bind("options")))
		landing.set_meta("stagger", [col, landing.get_node("Title")])

	func _on_play() -> void:
		if kit.cfg.has("save_path") and FileAccess.file_exists(str(kit.cfg.save_path)):
			kit._on_resume()
		else:
			kit.start_mode(_mode("campaign"))

	func _mode(key: String) -> Dictionary:
		for m in kit.cfg.get("modes", []):
			if str(m.get("key", "")) == key:
				return m
		return {}

	# ----- Modes: CAMPAIGN · TIMED · RELAX -----

	func _build_modes() -> void:
		_corner(modes, "←", kit.back_screen)
		_keyword(modes, kit.tr("MODES"), 0.13)
		var col := VBoxContainer.new()
		col.name = "Col"
		col.add_theme_constant_override("separation", 18)
		modes.add_child(col)
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 18)
		var specs := [["campaign", kit.tr("CAMPAIGN"), kit.go_screen.bind("campaign")],
			["timed", kit.tr("TIMED"), _start_key.bind("timed")],
			["relax", kit.tr("RELAX"), kit.go_screen.bind("how_hard")]]
		var tints := [CYAN, Color("ff5ab4"), Color("7cff6b")]
		# CAMPAIGN is the big tile (the main way to play); TIMED and RELAX share a row under it.
		for i in specs.size():
			var big := i == 0
			var b := _pill("", tints[i], 34, 230 if big else 210, false)
			for st in ["normal", "hover", "pressed", "focus"]:
				var sb: StyleBoxFlat = b.get_theme_stylebox(st).duplicate()
				sb.set_corner_radius_all(36)
				sb.bg_color = Color(tints[i], 0.2 if st != "pressed" else 0.35)
				b.add_theme_stylebox_override(st, sb)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			kit.role(b, "choice")
			b.pressed.connect(specs[i][2])
			var a := TileArt.new()
			a.kind = specs[i][0]
			b.add_child(a)
			a.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			a.offset_top = 14
			a.offset_bottom = -70
			var l: Label = kit.label(specs[i][1], 44 if big else 34, Color.WHITE)
			if title_font:
				l.add_theme_font_override("font", title_font)
			l.add_theme_color_override("font_outline_color", INK)
			l.add_theme_constant_override("outline_size", 10)
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(l)
			l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
			l.offset_top = -72
			l.offset_bottom = -12
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			if big:
				col.add_child(b)
			else:
				pair.add_child(b)
		col.add_child(pair)
		modes.set_meta("stagger", [col.get_child(0), pair])

	func _start_key(key: String) -> void:
		var m := _mode(key)
		if not m.is_empty():
			kit.start_mode(m)

	# ----- Campaign: a tube winding through the levels, horizontal -----

	func _build_campaign() -> void:
		_corner(campaign, "←", kit.back_screen)
		_keyword(campaign, kit.tr("CAMPAIGN"), 0.13)
		stars_chip = kit.label("", 28, GOLD, false, true)
		stars_chip.name = "Stars"
		campaign.add_child(stars_chip)
		path_scroll = ScrollContainer.new()
		path_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		path_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		campaign.add_child(path_scroll)
		path_box = PathView.new()
		path_box.menu = self
		path_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		path_scroll.add_child(path_box)
		campaign.set_meta("stagger", [path_scroll, stars_chip])

	func _fill_path() -> void:
		var g = kit.get_parent()
		if path_box == null or g == null or not ("progress" in g):
			return
		for c in path_box.get_children():
			c.queue_free()
		var reached := maxi(1, int(g.progress.level))
		var last := reached + 6
		var total := 0
		for k in g.progress.best:
			total += int(g.progress.best[k].get("stars", 0))
		stars_chip.text = "%d ★" % total
		path_box.count = last
		path_box.reached = reached
		path_box.custom_minimum_size = Vector2(last * PathView.STEP + 400, 0)
		for n in range(1, last + 1):
			var b := Button.new()
			b.focus_mode = Control.FOCUS_NONE
			b.text = str(n)
			b.add_theme_font_size_override("font_size", 30 if n != reached else 40)
			var open := n <= reached
			var sb := StyleBoxFlat.new()
			sb.set_corner_radius_all(48)
			sb.bg_color = (GOLD if n == reached else Color(CYAN, 0.85)) if open else Color(0.25, 0.3, 0.45, 0.9)
			sb.border_color = Color.WHITE if n == reached else Color(1, 1, 1, 0.3)
			sb.set_border_width_all(4 if n == reached else 2)
			for st in ["normal", "hover", "pressed", "focus", "disabled"]:
				b.add_theme_stylebox_override(st, sb)
			b.add_theme_color_override("font_color", INK)
			b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.7))
			b.disabled = not open
			kit.role(b, "choice")
			b.pressed.connect(_play_level.bind(n))
			path_box.add_child(b)
			var st_n := int(g.progress.best.get(str(n), {}).get("stars", 0))
			if st_n > 0:
				var sl: Label = kit.label("★".repeat(st_n), 22, GOLD, false, true)
				sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				sl.set_meta("stars_for", b)
				path_box.add_child(sl)
		path_box.queue_sort()
		if not path_box.sort_children.is_connected(center_path):
			path_box.sort_children.connect(center_path)  # the current level centred once the stops are placed

	func _play_level(n: int) -> void:
		var g = kit.get_parent()
		if g and g.has_method("_play_level"):
			g._play_level(n)

	func center_path() -> void:
		if path_scroll == null:
			return
		var x: float = path_box.stop(path_box.reached).x - path_scroll.size.x / 2.0
		path_scroll.scroll_horizontal = int(maxf(0.0, x))

	# ----- How hard? (Relax): 4 vials holding 4/6/8/10 colours, Start -----

	func _build_how_hard() -> void:
		_corner(how_hard, "←", kit.back_screen)
		_keyword(how_hard, kit.tr("HOW HARD?"), 0.13)
		var row := HBoxContainer.new()
		row.name = "Row"
		row.add_theme_constant_override("separation", 12)
		how_hard.add_child(row)
		var cols := [4, 6, 8, 10]
		var last := str(kit._prefs.get("last", ""))
		for i in 4:
			if last == "lvl%d" % i:
				hard_pick = i
			var b := Button.new()
			b.focus_mode = Control.FOCUS_NONE
			b.flat = true
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.custom_minimum_size = Vector2(0, 300)
			kit.role(b, "choice")
			var v := HardVial.new()
			v.colors = cols[i]
			b.add_child(v)
			v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			var n: Label = kit.label(str(cols[i]), 34, Color.WHITE, false, true)
			n.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(n)
			n.add_theme_color_override("font_outline_color", INK)
			n.add_theme_constant_override("outline_size", 10)
			n.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
			n.offset_bottom = 44
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.pressed.connect(_pick_hard.bind(i))
			row.add_child(b)
			hard_vials.append(v)
		var start := _pill(kit.tr("START"), GOLD, 44, 112, true)
		start.name = "Start"
		kit.role(start, "dominant")
		start.pressed.connect(_start_hard)
		how_hard.add_child(start)
		_pick_hard(hard_pick)
		how_hard.set_meta("stagger", [row, start])

	func _pick_hard(i: int) -> void:
		hard_pick = i
		for j in hard_vials.size():
			hard_vials[j].picked = j == i

	func _start_hard() -> void:
		var m: Dictionary = {}
		var k := 0
		for mm in kit.cfg.get("modes", []):
			if str(mm.get("row", "")) == "lvl":
				if k == hard_pick:
					m = mm
				k += 1
		if not m.is_empty():
			kit.start_mode(m)

	# ----- layout (anchor ratios, safe area, fits 1.0-1.4 text) -----

	func _layout() -> void:
		var s := size
		if s.x <= 0.0:
			return
		var land := s.x > s.y
		var pad := 24.0
		var top := 44.0
		for scr in [landing, modes, campaign, how_hard]:
			for c in scr.get_children():
				if c is Label and c.has_meta("size_frac"):
					# as big as the height allows (>= 8% H) but never wider than the space between the corners
					var side := 120.0  # clear of the ← corner button and the top-right chip
					var longest := 1
					for ln in c.text.split("\n"):
						longest = maxi(longest, ln.length())
					var fs := minf(s.y * float(c.get_meta("size_frac")) * (0.6 if "\n" in c.text else 1.0), (s.x - side * 2.0) / (longest * 0.62))
					c.add_theme_font_size_override("font_size", int(fs))
					var hh: float = s.y * float(c.get_meta("size_frac")) * (2.1 if "\n" in c.text else 1.2)
					c.position = Vector2(side, s.y * float(c.get_meta("y")) - hh / 2.0)
					c.size = Vector2(s.x - side * 2.0, hh)
				elif c is Button and c.has_meta("corner"):
					c.position = Vector2(pad, top)
		var colw := minf(s.x - pad * 4.0, 520.0)
		var lc: Control = landing.get_node("Col")
		lc.size = Vector2(colw, 0)
		lc.position = Vector2((s.x - colw) / 2.0, s.y * (0.40 if not land else 0.36))
		# A low window (PC, large text): the whole column fits above the vials.
		var low := s.y < 620.0
		var room: float = s.y - lc.position.y - 84.0
		var need: float = maxf(lc.get_combined_minimum_size().y, 1.0)
		var k := clampf(room / need, 0.45, 1.0) if low else 1.0
		lc.scale = Vector2(k, k)
		lc.position.x = (s.x - colw * k) / 2.0
		var mc: Control = modes.get_node("Col")
		mc.size = Vector2(minf(s.x - pad * 2.0, 600.0), 0)
		mc.position = Vector2((s.x - mc.size.x) / 2.0, s.y * 0.24)
		stars_chip.position = Vector2(s.x - 180.0, top + 10.0)
		stars_chip.size = Vector2(160, 50)
		path_scroll.position = Vector2(0, s.y * 0.3)
		path_scroll.size = Vector2(s.x, s.y * 0.5)
		var hr: Control = how_hard.get_node("Row")
		hr.size = Vector2(minf(s.x - pad * 2.0, 640.0), s.y * 0.32)
		hr.position = Vector2((s.x - hr.size.x) / 2.0, s.y * 0.28)
		for b in hr.get_children():
			b.custom_minimum_size.y = s.y * 0.3
		var st: Control = how_hard.get_node("Start")
		st.size = Vector2(colw, 112)
		st.position = Vector2((s.x - colw) / 2.0, s.y * 0.72)
		call_deferred("center_path")


## The campaign path: stops along a winding tube; the liquid fills up to your level.	## The kit's Skull Mode badge: top-right corner on the Landing (clear of the vial strip), hidden elsewhere.
	func _badge() -> Control:
		if get_parent() == null:
			return null
		for c in get_parent().get_children():
			if c is Control and "top_text" in c:
				return c
		return null

	func on_screen(_id: String) -> void:
		var b := _badge()
		if b == null:
			return
		b.visible = kit.current_screen() in ["", "landing"]
		b.set_anchors_preset(Control.PRESET_TOP_LEFT)
		b.scale = Vector2(0.6, 0.6)
		b.position = Vector2(size.x - 130.0 * 0.6 - 16.0, 28.0)

class PathView extends Container:
	const STEP := 150.0
	var menu
	var count := 1
	var reached := 1
	var t := 0.0

	func _process(d: float) -> void:
		t += d
		queue_redraw()

	func stop(n: int) -> Vector2:
		var x := 200.0 + (n - 1) * STEP
		return Vector2(x, size.y * 0.5 + sin(n * 0.9) * size.y * 0.22)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_SORT_CHILDREN:
			for c in get_children():
				if c is Button:
					var n := int(c.text)
					var d := 124.0 if n == reached else 100.0
					fit_child_in_rect(c, Rect2(stop(n) - Vector2(d, d) / 2.0, Vector2(d, d)))
				elif c is Label and c.has_meta("stars_for"):
					var b: Control = c.get_meta("stars_for")
					if is_instance_valid(b):
						var p := stop(int(b.text))
						fit_child_in_rect(c, Rect2(p + Vector2(-60, 52), Vector2(120, 30)))

	func _draw() -> void:
		var pts := PackedVector2Array()
		var x := 60.0
		while x < size.x - 60.0:
			var n := (x - 200.0) / STEP + 1.0
			pts.append(Vector2(x, size.y * 0.5 + sin(n * 0.9) * size.y * 0.22))
			x += 12.0
		if pts.size() < 2:
			return
		draw_polyline(pts, Color(1, 1, 1, 0.16), 38.0)
		var fill_to := stop(reached).x
		var filled := PackedVector2Array()
		for p in pts:
			if p.x <= fill_to:
				filled.append(p)
		if filled.size() > 1:
			draw_polyline(filled, Color(CYAN, 0.55 + 0.1 * sin(t * 2.0)), 22.0)
		draw_polyline(pts, Color(1, 1, 1, 0.35), 2.0)


## A screen's own coloured light: a radial glow from one corner plus a dark vignette.
class Glow extends Control:
	var col := Color.WHITE
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var n := 10
		for i in n:
			var f := float(n - i) / n
			var r := Rect2(Vector2(size.x * (1.0 - f) * 0.5, -size.y * 0.1), Vector2(size.x * f, size.y * (0.35 + 0.5 * f)))
			draw_rect(r, Color(col, col.a / n))
		draw_rect(Rect2(Vector2.ZERO, size), Color(INK, 0.25))


## ---------- the kit's cards in the game's look (cfg "card_look", "howto_steps") ----------

## Records / Options / How to Play: the lab art (blurred, dark), the vial shelf along the
## bottom (the thread), the game's title font, big.
static func card_look(overlay: Control, title: Label, _nav: Button) -> void:
	overlay.color = INK
	var bg := ArtLayer.new()
	if ResourceLoader.exists(ART):
		bg.tex = load(ART)
	bg.modulate = Color(0.55, 0.55, 0.7)
	overlay.add_child(bg)
	overlay.move_child(bg, 0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var veil := ColorRect.new()
	veil.color = Color(INK, 0.72)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(veil)
	overlay.move_child(veil, 1)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shelf := ShelfLayer.new()
	shelf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(shelf)
	overlay.move_child(shelf, 2)
	shelf.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	shelf.offset_top = -1000  # the shelf's own proportions: vials ~7% of 1000 px, on a line near the bottom
	shelf.offset_bottom = 0
	if ResourceLoader.exists(TITLE_FONT):
		title.add_theme_font_override("font", load(TITLE_FONT))
	# keyword only: drop the emoji, upper case, ≥ 8% of the height
	var words := title.text.split(" ", false)
	if words.size() > 1 and words[0].length() <= 2:
		words.remove_at(0)
	title.text = " ".join(words).to_upper()
	title.add_theme_font_size_override("font_size", 72)
	title.resized.connect(_fit_title.bind(title))  # shrink to the width the bar really gives it (text scale 1.4)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.clip_text = true
	_nav.text = "←"
	_nav.set_meta("glyph", true)
	for c in overlay.get_children():
		if c is MarginContainer:
			c.add_theme_constant_override("margin_bottom", 160)  # the list ends above the vial shelf
			# 2026-12-31: a low screen (a phone on its side) showed two of five rows: no shelf there
			overlay.resized.connect(_low_card.bind(overlay, c, shelf))
			_low_card.call_deferred(overlay, c, shelf)
	_nav.custom_minimum_size = Vector2(96, 96)
	_nav.add_theme_font_size_override("font_size", 38)
	card_restyle(_nav)
	title.add_theme_color_override("font_color", Color.WHITE)
	title.add_theme_color_override("font_outline_color", Color("ff5ab4"))
	title.add_theme_constant_override("outline_size", 12)

static func _low_card(overlay: Control, list: MarginContainer, shelf: Control) -> void:
	var low := overlay.size.x > overlay.size.y   # on its side
	shelf.visible = not low
	list.add_theme_constant_override("margin_bottom", 16 if low else 160)

## How to Play opens with three drawn steps; the full rules follow.
static func howto_steps(body: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	body.add_child(row)
	var steps := [["tap", "TAP", "Tap a vial to lift it."], ["pour", "POUR", "Tap another: same color or empty."],
		["done", "ONE COLOR", "One color in every vial wins."]]
	for st in steps:
		var box := VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pic := StepArt.new()
		pic.kind = st[0]
		pic.custom_minimum_size = Vector2(0, 220)
		box.add_child(pic)
		var l := Label.new()
		l.text = TranslationServer.translate(st[1])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 28)
		if ResourceLoader.exists(TITLE_FONT):
			l.add_theme_font_override("font", load(TITLE_FONT))
		box.add_child(l)
		var line := Label.new()
		line.text = TranslationServer.translate(st[2])
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.add_theme_font_size_override("font_size", 22)
		box.add_child(line)
		row.add_child(box)

class StepArt extends Control:
	var kind := ""
	var t := 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(d: float) -> void:
		t += d
		queue_redraw()
	func _draw() -> void:
		var w := minf(size.x * 0.22, 50.0)
		var h := size.y * 0.7
		var y := size.y * 0.2
		var a := Rect2(Vector2(size.x * 0.3 - w / 2.0, y), Vector2(w, h))
		var b := Rect2(Vector2(size.x * 0.7 - w / 2.0, y), Vector2(w, h))
		match kind:
			"tap":
				var lift := absf(sin(t * 2.0)) * 18.0
				ColorSortMenuDraw.vial(self, Rect2(a.position - Vector2(0, lift), a.size), [LIQ[1], LIQ[0]], lift / 18.0, 0.0)
				ColorSortMenuDraw.vial(self, b, [LIQ[0]], 0.0, 0.0)
				draw_circle(a.position + Vector2(w / 2.0, -lift - 16.0), 10.0, Color(1, 1, 1, 0.8))
			"pour":
				var ph := fmod(t * 0.5, 1.0)
				var tilt := sin(ph * PI) * 1.0
				ColorSortMenuDraw.vial(self, a, [LIQ[1], LIQ[0]] if ph < 0.5 else [LIQ[1]], tilt, tilt)
				ColorSortMenuDraw.vial(self, b, [LIQ[0]] if ph < 0.5 else [LIQ[0], LIQ[0]], 0.0, 0.0)
				if ph > 0.25 and ph < 0.75:
					draw_line(a.position + Vector2(w * 1.4, h * 0.1), b.position + Vector2(w / 2.0, 0), LIQ[0], 6.0)
			"done":
				ColorSortMenuDraw.vial(self, a, [LIQ[1], LIQ[1], LIQ[1]], 0.6 + 0.4 * sin(t * 3.0), 0.0)
				ColorSortMenuDraw.vial(self, b, [LIQ[0], LIQ[0], LIQ[0]], 0.6 + 0.4 * sin(t * 3.0 + 1.0), 0.0)


## Every control the kit adds to a card later: the game's palette, round pills, its font on headings.
static func card_restyle(n: Node) -> void:
	if _in_options(n):
		return   # the rows of the Options menu keep the plain letters, all of them; its headings wear the title font
	if n is Button:
		var b: Button = n
		var radius := int(maxf(b.custom_minimum_size.y, 56.0) / 2.0)
		for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			if not b.has_theme_stylebox_override(st):
				continue
			var sb = b.get_theme_stylebox(st)
			if not (sb is StyleBoxFlat):
				continue
			sb = sb.duplicate()
			var on: bool = sb.bg_color.a > 0.3
			sb.bg_color = Color(Color("ff5ab4") if on else CYAN, 0.55 if on else 0.12)
			sb.border_color = Color("ff5ab4") if on else Color(CYAN, 0.8)
			sb.set_corner_radius_all(radius)
			b.add_theme_stylebox_override(st, sb)
		if ResourceLoader.exists(TITLE_FONT) and (b.text.length() <= 14 or b.name.begins_with("Opt_")):
			b.add_theme_font_override("font", load(TITLE_FONT))
	elif n is Label:
		var l: Label = n
		if l.text == l.text.to_upper() and l.text.length() > 2 and ResourceLoader.exists(TITLE_FONT):
			l.add_theme_font_override("font", load(TITLE_FONT))   # section headings
			l.add_theme_color_override("font_color", GOLD)
	elif n is PanelContainer:
		var sb = n.get_theme_stylebox("panel")
		if sb is StyleBoxFlat:
			sb = sb.duplicate()
			sb.set_corner_radius_all(24)
			sb.border_color = Color(CYAN, 0.35)
			n.add_theme_stylebox_override("panel", sb)

## True for what sits inside a section ("OptBox_...") of the folding Options menu.
static func _in_options(n: Node) -> bool:
	var p := n.get_parent()
	while p != null:
		if p.name.begins_with("OptBox_"):
			return true
		p = p.get_parent()
	return false

static func card_restyle_later(n: Node) -> void:
	card_restyle.call_deferred(n)

## PAUSED in the game's title font, big.
static func pause_look(title: Label) -> void:
	# the thread: the vial shelf along the bottom of the pause screen too (once PAUSED is in place)
	title.tree_entered.connect(func(): _pause_shelf.call_deferred(title), CONNECT_ONE_SHOT)
	_pause_font(title)

static func _pause_shelf(title: Label) -> void:
	var shelf := ShelfLayer.new()
	shelf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ov: Node = title
	while ov != null and not (ov is ColorRect):
		ov = ov.get_parent()
	if ov is Control and (ov as Control).size.y < 620.0:   # a low window has no room for it: it covered Options and Home
		shelf.queue_free()
		title.add_theme_font_size_override("font_size", 72)
		return
	if ov != null:
		ov.add_child(shelf)
		ov.move_child(shelf, 1)
		shelf.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		shelf.offset_top = -1000
		shelf.offset_bottom = 0

static func _pause_font(title: Label) -> void:
	if ResourceLoader.exists(TITLE_FONT):
		title.add_theme_font_override("font", load(TITLE_FONT))
	title.add_theme_font_size_override("font_size", 104)
	title.add_theme_color_override("font_color", Color.WHITE)
	title.add_theme_color_override("font_outline_color", Color("ff5ab4"))
	title.add_theme_constant_override("outline_size", 14)

static func _fit_title(title: Label) -> void:
	var font := title.get_theme_font("font")
	var fs := 72
	while fs > 28 and font.get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > title.size.x:
		fs -= 4
	if title.get_theme_font_size("font_size") != fs:
		title.add_theme_font_size_override("font_size", fs)
