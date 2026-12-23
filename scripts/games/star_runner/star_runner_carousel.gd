extends RefCounted

## Star Runner menus on the carousel standard (owner 2026-12-13: "work on the menus"; menu-redesign skill,
## STOCK tier: see games/star_runner/MENU_MAP.md). Built on the shared base menu_carousel.gd.
## Screens: Landing -> LAUNCH (Easy / Normal / Hard). The old "🕹 Retro look" Landing card is now a
## display setting in ⚙ Options ("3D worlds" On / Off). Records, Options, How to Play and Pause are the
## kit's cards in the game's colours. Thread motif: a small ship that climbs in as each slide opens.
## Every picture is drawn in code (Art below) and stops redrawing once its entry motion ends.

const Base = preload("res://scripts/games/star_runner/menu_carousel.gd")
const ACCENT := Color("3cf0ff")
const MAGENTA := Color("ff3cc8")
const GOLD := Color("ffe23c")
const FLAME := Color("ffae2b")
const LANDING_ART := "res://games/star_runner/landing_bg.jpg"
const DIFF_COLORS := [Color("7dff3a"), Color("3cf0ff"), Color("ff4f9a")]

static func build(kit, home: Control) -> Control:
	var m := Menu.new(kit)
	home.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return m

## ⚙ Options: the 3D alien worlds or the flat vector look (was a Landing card until 2026-12-13).
static func options(kit, body: VBoxContainer) -> void:
	var g = kit.get_parent()
	if g == null or not ("city_view" in g) or not g.has_method("_toggle_look"):
		return
	body.add_child(kit._section(kit.tr("3D worlds")))
	body.add_child(kit.choice_row(["On", "Off"], 0 if g.city_view else 1, func(i: int) -> void:
		if (i == 0) != bool(g.city_view):
			g._toggle_look()))

static func card_look(overlay: Control, title_lbl: Label, nav: Button, color: Color = ACCENT) -> void:
	Base.card_look(overlay, title_lbl, nav, color)

static func pause_look(title_lbl: Label, color: Color = ACCENT) -> void:
	Base.pause_look(title_lbl, color)

## The thread motif for the kit's cards (cfg "thread").
static func thread() -> Control:
	return Art.new("ship")


class Menu extends Base:
	var play_btn: Button
	var heroes := {}

	func accent() -> Color:
		return ACCENT

	func thread_art() -> Control:
		return Art.new("ship")

	func build_screens() -> void:
		# Landing: a ringed giant over red dunes, the title, one PLAY, LAUNCH, 🏆 ⚙.
		var land := add_screen("landing", "landing", _hero("landing"))
		_bare(corner(land, "←", kit._on_hub_pressed), Color.WHITE)
		title(land, kit.tr("Star Runner").to_upper())
		play_btn = go_button("PLAY", _on_play, 132)
		land.add_child(play_btn)
		var launch := pill(kit.tr("Launch").to_upper(), MAGENTA, 34, 96, false)
		launch.name = "Launch"
		kit.role(launch, "primary")
		launch.pressed.connect(kit.go_screen.bind("launch"))
		# §19f (2026-12-22): only PLAY keeps a box; LAUNCH, 🏆, ⚙ and ← are bare glowing glyphs.
		_bare(launch, MAGENTA)
		land.add_child(launch)
		var rec := icon("🏆", kit.show_records)
		rec.name = "Records"
		_bare(rec, ACCENT)
		land.add_child(rec)
		var opt := icon("⚙", kit._show_options)
		opt.name = "Options"
		_bare(opt, ACCENT)
		land.add_child(opt)
		# LAUNCH: how hard (one decision, three doors: three worlds, 1-3 chevrons).
		var ls := add_screen("launch", "setup", _hero("launch"))
		_bare(corner(ls, "←", kit.back_screen), Color.WHITE)
		title(ls, kit.tr("Launch").to_upper())
		var row := door_row(ls)
		for i in 3:
			# the doors lose their frames too: the little world and its word are the button
			_bare(door(row, kit.tr(["Easy", "Normal", "Hard"][i]).to_upper(), Art.new("p%d" % (i + 1)), _start.bind(i)), DIFF_COLORS[i])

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

	func _hero(id: String) -> Control:
		var h := Art.new("hero_" + id)
		heroes[id] = h
		add_child(h)
		move_child(h, 0)
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		return h

	func on_screen(id: String) -> void:
		super(id)
		for k in heroes:
			(heroes[k] as Control).visible = k == id or (id == "" and k == "landing")
		if id == "landing" or id == "":
			play_btn.text = kit.tr("Resume").to_upper() if _has_save() else kit.tr("PLAY")

	func set_active(on: bool) -> void:
		if on:
			on_screen("landing")

	func _has_save() -> bool:
		return kit.cfg.has("resume") and FileAccess.file_exists(str(kit.cfg.get("save_path", "")))

	func _on_play() -> void:
		if _has_save():
			kit._on_resume()
		elif not kit._last_mode().is_empty():
			kit._on_quick()
		else:
			_start(1)

	## cfg "modes": Easy, Normal, Hard.
	func _start(d: int) -> void:
		if d < kit._solo.size():
			kit.start_mode(kit._solo[d])

	func layout_extra(s: Vector2) -> void:
		var colw := minf(s.x - 48.0, 620.0)
		if s.x > s.y * 1.2:
			colw = minf(colw, 440.0)   # wide window: a smaller PLAY leaves the owner's picture in view
		var cx := (s.x - colw) / 2.0
		var land: Control = screens["landing"]
		# the game's name is two words: give it its own full-width row under the ← corner (big at text 1.4)
		var kw: Control = land.get_node("Keyword")
		var kh := minf(s.y * 0.09, 110.0)
		kw.position = Vector2(24.0, 40.0 + 104.0)
		var hero = heroes.get("landing")
		if hero != null and hero.pic != null and s.x <= s.y * 1.2:
			# the owner's picture runs across the top: the name goes right under it
			kw.position.y = maxf(kw.position.y, Art.pic_rect(s, hero.pic.get_size()).end.y + 8.0)
		kw.size = Vector2(s.x - 48.0, kh * 1.3)
		Base.fit(kw, int(kh), kw.size.x)
		# [Dec-2026 audit] a wide window (PC hub, ~1540 x 720): the 🏆 ⚙ row fell under the bottom edge;
		# there the block sits higher and 🏆 ⚙ go beside LAUNCH. Portrait unchanged.
		var wide := s.x > s.y * 1.2
		# var y0 := s.y * (0.46 if wide else 0.58)   (until 2026-12-22)
		var y0 := s.y * (0.5 if wide else 0.58)
		play_btn.size = Vector2(colw, 132)
		play_btn.position = Vector2(cx, y0)
		var l: Control = land.get_node("Launch")
		l.size = Vector2(colw * 0.7, 96)
		l.position = Vector2(cx + colw * 0.15, y0 + 150)
		if wide:
			land.get_node("Records").position = Vector2(l.position.x + l.size.x + 24.0, l.position.y)
			land.get_node("Options").position = Vector2(l.position.x + l.size.x + 24.0 + 108.0, l.position.y)
		else:
			var iy := maxf(y0 + 150 + 96 + 30.0, s.y - 150)
			land.get_node("Records").position = Vector2(s.x / 2.0 - 96 - 12, iy)
			land.get_node("Options").position = Vector2(s.x / 2.0 + 12, iy)


## Every menu picture, drawn in code. kind: ship (thread), hero_landing, hero_launch, p1..p3 (doors).
class Art extends Control:
	var kind := ""
	var t := 0.0
	var pic: Texture2D = null   # the owner's Landing picture (hero_landing)

	func _init(k: String) -> void:
		kind = k
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		visibility_changed.connect(_restart)
		if kind == "hero_landing" and ResourceLoader.exists(LANDING_ART):
			pic = load(LANDING_ART) as Texture2D

	func _restart() -> void:
		t = 0.0
		queue_redraw()

	func _process(delta: float) -> void:
		if is_visible_in_tree() and t < 2.0:
			t += delta
			queue_redraw()

	static func _ease(x: float) -> float:
		x = clampf(x, 0.0, 1.0)
		return 1.0 - pow(1.0 - x, 3.0)

	func _draw() -> void:
		var s := size
		if s.x <= 1.0:
			return
		match kind:
			"ship":
				var k := _ease(t / 0.7)
				var sz := minf(s.x, s.y * 1.4) / 120.0
				_ship(Vector2(s.x * 0.5, s.y * 0.5) + Vector2(-s.x * 0.3, s.y * 0.4) * (1.0 - k), sz, -0.5 * (1.0 - k), true)
			"hero_landing":
				# 2026-12-22 (§9.1): the owner's painted space battle is the Landing again; the drawn
				# dunes (2026-12-13) stay as the fallback when the picture is not in the pack.
				if pic != null:
					_painted(s)
				else:
					_dunes(s)
			"hero_launch":
				_orbit(s)
			_:
				_door_art(s, int(kind.substr(1)))

	## A top-down runner ship (nose up): swept body, side pods, cockpit, twin engine flames.
	func _ship(c: Vector2, k: float, rot: float, burn: bool) -> void:
		draw_set_transform(c, rot, Vector2(k, k))
		var body := PackedVector2Array([Vector2(0, -44), Vector2(9, -18), Vector2(28, 6), Vector2(30, 22), Vector2(12, 16),
			Vector2(8, 28), Vector2(-8, 28), Vector2(-12, 16), Vector2(-30, 22), Vector2(-28, 6), Vector2(-9, -18), Vector2(0, -44)])
		draw_colored_polygon(body, Color(0.03, 0.02, 0.08, 0.92))
		draw_polyline(body, Color(MAGENTA, 0.35), 6.0)
		draw_polyline(body, ACCENT, 2.0)
		draw_colored_polygon(PackedVector2Array([Vector2(0, -26), Vector2(5, -12), Vector2(0, -6), Vector2(-5, -12)]), Color(GOLD, 0.9))
		draw_line(Vector2(-22, 8), Vector2(-26, -8), MAGENTA, 2.0)   # pods
		draw_line(Vector2(22, 8), Vector2(26, -8), MAGENTA, 2.0)
		if burn:
			var f := 16.0 + 6.0 * sin(t * 28.0)
			for x in [-5.0, 5.0]:
				draw_line(Vector2(x, 28), Vector2(x, 28 + f), Color(FLAME, 0.5), 7.0)
				draw_line(Vector2(x, 28), Vector2(x, 28 + f * 0.7), Color("fff2c0"), 3.0)
		draw_set_transform(Vector2.ZERO)

	func _sky(s: Vector2, top: Color, bot: Color, h: float) -> void:
		var n := 14
		for i in n:
			draw_rect(Rect2(0, h * i / n, s.x, h / n + 1), top.lerp(bot, float(i) / n))

	func _stars(s: Vector2, h: float, n: int, sd: int) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = sd
		for i in n:
			draw_rect(Rect2(Vector2(rng.randf() * s.x, rng.randf() * h), Vector2(2, 2)), Color(1, 1, 1, rng.randf_range(0.2, 0.8)))

	## A dune line (soft sine waves), filled to the bottom, with a lit crest.
	func _dune(s: Vector2, y0: float, amp: float, ph: float, col: Color, crest: Color) -> void:
		var top := PackedVector2Array()
		for i in 41:
			var x := s.x * i / 40.0
			top.append(Vector2(x, y0 + sin(x * 0.009 + ph) * amp + sin(x * 0.023 + ph * 1.7) * amp * 0.45))
		var fill := top.duplicate()
		fill.append(Vector2(s.x, s.y))
		fill.append(Vector2(0, s.y))
		draw_colored_polygon(fill, col)
		draw_polyline(top, crest, 2.0)

	## Landing: a ringed giant rising over red dunes, two moons; the ship streaks in low.
	func _dunes(s: Vector2) -> void:
		var hz := s.y * 0.62
		_sky(s, Color("0a0420"), Color("b0482e"), hz)
		_stars(s, hz * 0.5, 80, 7)
		var rise := _ease(t / 1.6)
		var pc := Vector2(s.x * 0.42, hz - s.y * 0.06 - rise * s.y * 0.04)
		var pr := s.x * 0.36
		# the ring, back half behind the planet
		var rr := Vector2(pr * 1.7, pr * 0.32)
		_ring(pc, rr, -0.18, PI, TAU, Color(GOLD, 0.45))
		draw_circle(pc, pr, Color("6a2a5a"))
		draw_circle(pc + Vector2(-pr * 0.18, -pr * 0.15), pr * 0.86, Color("8a3a62"))
		var bands := PackedVector2Array()
		for i in 7:
			var yy := pc.y - pr * 0.8 + i * pr * 0.26
			var half := sqrt(maxf(0.0, pr * pr - pow(yy - pc.y, 2.0))) * 0.94
			bands.append(Vector2(pc.x - half, yy))
			bands.append(Vector2(pc.x + half, yy))
		draw_multiline(bands, Color("ffb08a", 0.22), pr * 0.07)
		_ring(pc, rr, -0.18, 0.0, PI, Color(GOLD, 0.8))
		# two moons
		draw_circle(Vector2(s.x * 0.86, s.y * 0.3), s.x * 0.045, Color("cfe6ff"))   # under the title row
		draw_circle(Vector2(s.x * 0.86 + s.x * 0.015, s.y * 0.3 - s.x * 0.01), s.x * 0.04, Color("0a0420").lerp(Color("cfe6ff"), 0.45))
		draw_circle(Vector2(s.x * 0.12, s.y * 0.28), s.x * 0.02, Color("ffd2a0"))
		# dunes, far to near
		_dune(s, hz, s.y * 0.015, 0.3, Color("8a3a24"), Color("ffb070", 0.6))
		_dune(s, hz + s.y * 0.08, s.y * 0.025, 2.0, Color("5e2418"), Color("ff9050", 0.5))
		_dune(s, hz + s.y * 0.2, s.y * 0.035, 4.1, Color("2e100c"), Color("ff7040", 0.4))
		# the ship streaks in low over the dunes, a trail behind it
		var k := _ease(t / 1.3)
		var a0 := Vector2(-s.x * 0.1, s.y * 0.95)
		var a1 := Vector2(s.x * 0.62, s.y * 0.5)
		var p := a0.lerp(a1, k)
		draw_line(a0, p, Color(MAGENTA, 0.25), 9.0)
		draw_line(a0.lerp(p, 0.4), p, Color(ACCENT, 0.7), 2.0)
		_ship(p, s.x / 480.0, (a1 - a0).angle() + PI / 2.0, true)

	## Where the owner's picture sits: whole, never cropped. Upright window: across the top.
	## Wide window: as tall as the window, centred.
	static func pic_rect(s: Vector2, ts: Vector2) -> Rect2:
		var k := minf(s.x / ts.x, s.y / ts.y)
		var sz := ts * k
		return Rect2(Vector2((s.x - sz.x) / 2.0, 0.0), sz)

	## Landing: the owner's picture whole, its free edges faded into deep space, stars below it,
	## and the thread ship streaking in on top.
	func _painted(s: Vector2) -> void:
		var deep := Color("05030f")
		draw_rect(Rect2(Vector2.ZERO, s), deep)
		_stars(s, s.y, 110, 7)
		var r := pic_rect(s, pic.get_size())
		draw_texture_rect(pic, r, false)
		var n := 12
		if s.x <= s.y * 1.2:   # upright: fade the lower edge
			var fh := r.size.y * 0.22
			for i in n:
				draw_rect(Rect2(0, r.end.y - fh + fh * i / n, s.x, fh / n + 1.0), Color(deep, float(i + 1) / n))
		if r.size.x < s.x - 4.0:   # wide: fade both sides
			var fw := r.size.x * 0.08
			for i in n:
				var a := float(i + 1) / n
				draw_rect(Rect2(r.position.x + fw - fw * (i + 1) / n, 0, fw / n + 1.0, s.y), Color(deep, a))
				draw_rect(Rect2(r.end.x - fw + fw * i / n, 0, fw / n + 1.0, s.y), Color(deep, a))
		if s.x <= s.y * 1.2:
			var k := _ease(t / 1.3)
			var a0 := Vector2(-s.x * 0.1, s.y * 1.02)
			var a1 := Vector2(s.x * 0.86, s.y * 0.5)   # between the name and PLAY, clear of both
			var p := a0.lerp(a1, k)
			draw_line(a0, p, Color(MAGENTA, 0.25), 9.0)
			draw_line(a0.lerp(p, 0.4), p, Color(ACCENT, 0.7), 2.0)
			_ship(p, s.x / 560.0, (a1 - a0).angle() + PI / 2.0, true)

	## Part of a tilted ellipse from angle a0 to a1 (a ring: front half a1 = PI, back half PI..TAU).
	func _ring(c: Vector2, r: Vector2, tilt: float, a0: float, a1: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in 25:
			var a := lerpf(a0, a1, i / 24.0)
			pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y).rotated(tilt))
		draw_polyline(pts, Color(col, col.a * 0.4), 10.0)
		draw_polyline(pts, col, 3.0)

	## LAUNCH: in orbit, the planet's limb below, the sun rising over it, the ship climbing away.
	func _orbit(s: Vector2) -> void:
		draw_rect(Rect2(Vector2.ZERO, s), Color("04020c"))
		_stars(s, s.y, 140, 19)
		var pc := Vector2(s.x * 0.5, s.y * 1.55)
		var pr := s.y * 0.85
		draw_circle(pc, pr + s.y * 0.03, Color(ACCENT, 0.12))
		draw_circle(pc, pr + s.y * 0.012, Color(ACCENT, 0.3))
		draw_circle(pc, pr, Color("1a3a5e"))
		draw_circle(pc + Vector2(0, s.y * 0.04), pr, Color("0c1a30"))
		# cloud streaks on the limb
		var cl := PackedVector2Array()
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for i in 18:
			var a := -PI / 2.0 + rng.randf_range(-0.5, 0.5)
			var r := pr - rng.randf_range(4.0, s.y * 0.08)
			var p := pc + Vector2(cos(a), sin(a)) * r
			cl.append(p)
			cl.append(p + Vector2(rng.randf_range(20.0, 70.0), 0))
		draw_multiline(cl, Color(1, 1, 1, 0.18), 3.0)
		# the sun coming up over the limb
		var sk := _ease(t / 1.5)
		var sun := Vector2(s.x * 0.72, pc.y - pr - s.y * 0.01 - sk * s.y * 0.03)
		draw_circle(sun, s.x * 0.12, Color(GOLD, 0.08))
		draw_circle(sun, s.x * 0.06, Color(GOLD, 0.25))
		draw_circle(sun, s.x * 0.025, Color("fffbe0"))
		draw_line(sun - Vector2(s.x * 0.4, 0), sun + Vector2(s.x * 0.4, 0), Color(GOLD, 0.35), 2.0)
		# the ship climbs away from the planet
		var k := _ease(t / 1.0)
		var p0 := Vector2(s.x * 0.5, s.y * (0.98 - 0.2 * k))
		draw_line(Vector2(s.x * 0.5, s.y), p0, Color(MAGENTA, 0.25), 9.0)
		# _ship(p0, s.x / (900.0 - 480.0 * k), 0.0, true)
		# 2026-12-22: sized by the shorter side, it filled a third of a wide window
		_ship(p0, minf(s.x, s.y * 0.75) / (900.0 - 480.0 * k), 0.0, true)

	## A door: a small world (green / ice / lava) with 1-3 chevrons stacking up over it.
	func _door_art(s: Vector2, n: int) -> void:
		var col: Color = DIFF_COLORS[clampi(n - 1, 0, 2)]
		var land: Color = [Color("2f7a46"), Color("9fc4e6"), Color("3a1610")][clampi(n - 1, 0, 2)]
		var c := Vector2(s.x / 2.0, s.y * 0.55)
		var r := minf(s.x, s.y) * 0.36
		draw_circle(c, r * 1.08, Color(col, 0.15))
		draw_circle(c, r, land)
		draw_circle(c + Vector2(r * 0.2, r * 0.2), r * 0.85, land.darkened(0.35))
		if n == 3:   # lava cracks
			draw_line(c + Vector2(-r * 0.6, -r * 0.1), c + Vector2(r * 0.1, r * 0.3), Color(FLAME, 0.9), 3.0)
			draw_line(c + Vector2(r * 0.1, r * 0.3), c + Vector2(r * 0.5, -r * 0.3), Color(FLAME, 0.9), 3.0)
		var w := minf(s.x * 0.5, 90.0)
		for i in n:
			var k := _ease(t / 0.4 - i * 0.3)
			var y := c.y + (n - 1) * 13.0 - i * 26.0 + (1.0 - k) * 30.0
			var pts := PackedVector2Array([Vector2(c.x - w / 2.0, y), Vector2(c.x, y - 18), Vector2(c.x + w / 2.0, y),
				Vector2(c.x + w / 2.0, y + 10), Vector2(c.x, y - 8), Vector2(c.x - w / 2.0, y + 10)])
			draw_colored_polygon(pts, Color(col, k))
			draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0, 0, 0, 0.6 * k), 2.0)
