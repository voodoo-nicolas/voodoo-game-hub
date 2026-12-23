extends RefCounted

## Sky Strike menus on the carousel standard (owner 2026-12-13: "work on the menus"; menu-redesign skill,
## STOCK tier: see games/sky_raider/MENU_MAP.md). Built on the shared base menu_carousel.gd.
## Screens: Landing -> RELOADED (Easy / Normal / Hard, the 3D neon-city run) or CLASSIC (the same, flat
## vector look). Records, Options, How to Play and Pause are the kit's cards in the game's colours.
## Thread motif: a small neon jet that climbs in as each slide opens. Every picture is drawn in code
## (Art below), only rects / lines / a few polygons, and it stops redrawing once its entry motion ends.

const Base = preload("res://scripts/games/sky_raider/menu_carousel.gd")
const ACCENT := Color("ff8a1e")
const CYAN := Color("29e6ff")
const PINK := Color("ff2bd6")
const LIME := Color("7dff3a")
const DIFF_COLORS := [Color("7dff3a"), Color("29e6ff"), Color("ff4f9a")]
const LANDING_ART := "res://games/sky_raider/landing_bg.jpg"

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

## The thread motif for the kit's cards (cfg "thread").
static func thread() -> Control:
	return Art.new("jet")


class Menu extends Base:
	var play_btn: Button
	var heroes := {}

	func accent() -> Color:
		return ACCENT

	func thread_art() -> Control:
		return Art.new("jet")

	func build_screens() -> void:
		# Landing: the city at night, the title, one PLAY, RELOADED + CLASSIC, 🏆 ⚙.
		var land := add_screen("landing", "landing", _hero("landing"))
		_bare(corner(land, "←", kit._on_hub_pressed), Color.WHITE)
		title(land, kit.tr("Sky Strike").to_upper())
		play_btn = go_button("PLAY", _on_play, 132)
		land.add_child(play_btn)
		var rel := pill(kit.tr("RELOADED"), PINK, 34, 96, false)
		rel.name = "Reloaded"
		kit.role(rel, "primary")
		rel.pressed.connect(kit.go_screen.bind("reloaded"))
		# §19f (2026-12-22): only PLAY keeps a box; RELOADED, CLASSIC, 🏆, ⚙ and ← are bare glowing words.
		_bare(rel, PINK)
		land.add_child(rel)
		var cla := pill(kit.tr("Classic").to_upper(), CYAN, 34, 96, false)
		cla.name = "Classic"
		kit.role(cla, "primary")
		cla.pressed.connect(kit.go_screen.bind("classic"))
		_bare(cla, CYAN)
		land.add_child(cla)
		var rec := icon("🏆", kit.show_records)
		rec.name = "Records"
		_bare(rec, ACCENT)
		land.add_child(rec)
		var opt := icon("⚙", kit._show_options)
		opt.name = "Options"
		_bare(opt, ACCENT)
		land.add_child(opt)
		# RELOADED and CLASSIC: how hard (one decision, three doors).
		for look in ["reloaded", "classic"]:
			var sc := add_screen(look, "setup", _hero(look))
			_bare(corner(sc, "←", kit.back_screen), Color.WHITE)
			title(sc, kit.tr("RELOADED") if look == "reloaded" else kit.tr("Classic").to_upper())
			var row := door_row(sc)
			for i in 3:
				# the doors lose their frames too: the picture and its word are the button
				_bare(door(row, kit.tr(["Easy", "Normal", "Hard"][i]).to_upper(), Art.new("%s%d" % [look.substr(0, 1), i + 1]), _start.bind(i, look == "reloaded")), DIFF_COLORS[i])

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
			_start(1, true)

	## cfg "modes": three Classic (row "diff") then three RELOADED (row "reloaded"), Easy..Hard.
	func _start(d: int, rel: bool) -> void:
		var i := d + (3 if rel else 0)
		if i < kit._solo.size():
			kit.start_mode(kit._solo[i])

	func layout_extra(s: Vector2) -> void:
		var colw := minf(s.x - 48.0, 620.0)
		if s.x > s.y * 1.2:
			colw = minf(colw, 440.0)   # wide window: a smaller PLAY leaves the owner's picture in view
		var cx := (s.x - colw) / 2.0
		var land: Control = screens["landing"]
		# the game's name is two words: give it its own full-width row under the ← corner (big at text 1.4)
		var kw: Control = land.get_node("Keyword")
		var kh := minf(s.y * 0.09, 110.0)
		# [Dec-2026 audit] a wide window (PC hub, ~1540 x 720): the 🏆 ⚙ row fell under the bottom edge and
		# the jet flew across the title; there the title sits higher, the block too, 🏆 ⚙ beside the modes.
		var wide := s.x > s.y * 1.2
		kw.position = Vector2(24.0, 36.0 if wide else 40.0 + 104.0)
		var hero = heroes.get("landing")
		if hero != null and hero.pic != null and not wide:
			# the owner's picture runs across the top: the name goes right under it
			kw.position.y = maxf(kw.position.y, Art.pic_rect(s, hero.pic.get_size()).end.y + 8.0)
		kw.size = Vector2(s.x - 48.0, kh * 1.3)
		Base.fit(kw, int(kh), kw.size.x)
		# var y0 := s.y * (0.46 if wide else 0.58)   (until 2026-12-22)
		var y0 := s.y * (0.5 if wide else 0.58)
		play_btn.size = Vector2(colw, 132)
		play_btn.position = Vector2(cx, y0)
		var half := (colw - 16.0) / 2.0
		var r: Control = land.get_node("Reloaded")
		r.size = Vector2(half, 96)
		r.position = Vector2(cx, y0 + 150)
		var c: Control = land.get_node("Classic")
		c.size = Vector2(half, 96)
		c.position = Vector2(cx + half + 16.0, y0 + 150)
		if wide:
			land.get_node("Records").position = Vector2(cx + colw + 24.0, y0 + 150)
			land.get_node("Options").position = Vector2(cx + colw + 24.0 + 108.0, y0 + 150)
		else:
			var iy := maxf(y0 + 150 + 96 + 30.0, s.y - 150)
			land.get_node("Records").position = Vector2(s.x / 2.0 - 96 - 12, iy)
			land.get_node("Options").position = Vector2(s.x / 2.0 + 12, iy)


## Every menu picture, drawn in code. kind: jet (thread), hero_landing, hero_reloaded, hero_classic,
## r1..r3 (RELOADED doors), c1..c3 (CLASSIC doors).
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
			"jet":
				var k := _ease(t / 0.7)
				var sz := minf(s.x, s.y * 1.4) / 130.0
				var c := Vector2(s.x * 0.5, s.y * 0.5) + Vector2(-s.x * 0.3, s.y * 0.4) * (1.0 - k)
				_jet(c, sz, -0.5 * (1.0 - k), CYAN, true)
			"hero_landing":
				# 2026-12-22 (§9.1): the owner's painted space battle is the Landing again; the drawn
				# city (2026-12-13) stays as the fallback when the picture is not in the pack.
				if pic != null:
					_painted(s)
				else:
					_city(s)
			"hero_reloaded":
				_street(s)
			"hero_classic":
				_vector(s)
			_:
				_door_art(s, kind.substr(0, 1) == "r", int(kind.substr(1)))

	## A top-down delta jet (nose up) in neon lines: wings, canards, twin fins, afterburners.
	func _jet(c: Vector2, k: float, rot: float, col: Color, burn: bool) -> void:
		draw_set_transform(c, rot, Vector2(k, k))
		var body := PackedVector2Array([Vector2(0, -42), Vector2(6, -26), Vector2(8, -6), Vector2(34, 14), Vector2(34, 20),
			Vector2(10, 18), Vector2(12, 30), Vector2(4, 32), Vector2(-4, 32), Vector2(-12, 30), Vector2(-10, 18),
			Vector2(-34, 20), Vector2(-34, 14), Vector2(-8, -6), Vector2(-6, -26), Vector2(0, -42)])
		draw_colored_polygon(body, Color(0.02, 0.05, 0.1, 0.9))
		draw_polyline(body, Color(col, 0.35), 6.0)
		draw_polyline(body, col, 2.0)
		draw_line(Vector2(0, -30), Vector2(0, -18), Color.WHITE, 3.0)   # canopy
		draw_line(Vector2(-6, -10), Vector2(-16, -14), col, 2.0)        # canards
		draw_line(Vector2(6, -10), Vector2(16, -14), col, 2.0)
		if burn:
			var f := 14.0 + 6.0 * sin(t * 30.0)
			for x in [-5.0, 5.0]:
				draw_line(Vector2(x, 32), Vector2(x, 32 + f), Color(ACCENT, 0.5), 7.0)
				draw_line(Vector2(x, 32), Vector2(x, 32 + f * 0.7), Color("ffe9b0"), 3.0)
		draw_set_transform(Vector2.ZERO)

	func _sky(s: Vector2, top: Color, bot: Color, h: float) -> void:
		var n := 14
		for i in n:
			draw_rect(Rect2(0, h * i / n, s.x, h / n + 1), top.lerp(bot, float(i) / n))

	## One row of towers standing on y = base: lit windows, neon roof lines. seed fixes the skyline.
	func _towers(s: Vector2, base: float, hmin: float, hmax: float, wmin: float, wmax: float, body: Color, sd: int, lit: float) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = sd
		var x := -rng.randf() * wmax
		var neon := [CYAN, PINK, ACCENT, Color("9b4dff")]
		var wins := PackedVector2Array()
		while x < s.x:
			var w := rng.randf_range(wmin, wmax)
			var h := rng.randf_range(hmin, hmax)
			var r := Rect2(x, base - h, w, h)
			draw_rect(r, body)
			var nc: Color = neon[rng.randi() % neon.size()]
			draw_line(r.position, r.position + Vector2(w, 0), Color(nc, 0.9), 2.0)
			if rng.randf() < 0.3:   # antenna with a red light
				draw_line(r.position + Vector2(w * 0.5, 0), r.position + Vector2(w * 0.5, -h * 0.12), Color(nc, 0.6), 1.5)
				draw_rect(Rect2(r.position + Vector2(w * 0.5 - 2, -h * 0.12 - 2), Vector2(4, 4)), Color("ff3b3b"))
			var cw := maxf(3.0, w / 9.0)
			var ch := cw * 1.3
			var yy := r.position.y + ch
			while yy < base - ch:
				var xx := r.position.x + cw * 0.8
				while xx < r.end.x - cw * 1.2:
					if rng.randf() < lit:
						wins.append(Vector2(xx, yy))
					xx += cw * 1.6
				yy += ch * 1.7
			x += w + rng.randf_range(2.0, wmax * 0.3)
		# windows: one batched multiline per colour (cheap even for hundreds)
		var warm := PackedVector2Array()
		var cool := PackedVector2Array()
		var ww := maxf(3.0, wmin / 9.0)
		for i in wins.size():
			var p := wins[i]
			if i % 3:   # packed arrays copy on assignment: append to each by name
				warm.append(p)
				warm.append(p + Vector2(ww, 0))
			else:
				cool.append(p)
				cool.append(p + Vector2(ww, 0))
		if warm.size() > 0:
			draw_multiline(warm, Color("ffd890", 0.85), ww * 1.2)
		if cool.size() > 0:
			draw_multiline(cool, Color("8fe8ff", 0.8), ww * 1.2)

	## Landing: the neon city at night over the bay; searchlights; a jet streaks across.
	func _city(s: Vector2) -> void:
		var hz := s.y * 0.6
		_sky(s, Color("02040e"), Color("2a0c3e"), hz)
		draw_rect(Rect2(0, hz, s.x, s.y - hz), Color("020611"))
		# stars and the moon
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		for i in 70:
			var p := Vector2(rng.randf() * s.x, rng.randf() * hz * 0.6)
			draw_rect(Rect2(p, Vector2(2, 2)), Color(1, 1, 1, rng.randf_range(0.2, 0.7)))
		var mc := Vector2(s.x * 0.84, s.y * 0.32)   # under the title row
		draw_circle(mc, s.x * 0.075, Color("ffd8f0", 0.12))
		draw_circle(mc, s.x * 0.055, Color("ffe8f4"))
		draw_circle(mc + Vector2(s.x * 0.02, -s.x * 0.012), s.x * 0.048, Color("2a0c3e").lerp(Color("ffe8f4"), 0.55))
		# searchlights sweeping up from the towers
		var sw := sin(t * 1.6) * 0.15
		for b in [[0.25, -0.35 + sw, PINK], [0.68, 0.3 - sw, CYAN]]:
			var o := Vector2(s.x * float(b[0]), hz * 0.86)
			var d := Vector2(sin(float(b[1])), -cos(float(b[1]))) * s.y * 0.7
			var side := Vector2(-d.y, d.x).normalized() * s.x * 0.07
			draw_colored_polygon(PackedVector2Array([o, o + d + side, o + d - side]), Color(b[2], 0.10))
		# three rows of towers, far to near
		_towers(s, hz, s.y * 0.1, s.y * 0.22, s.x * 0.05, s.x * 0.09, Color("120a2a"), 3, 0.25)
		_towers(s, hz, s.y * 0.06, s.y * 0.3, s.x * 0.07, s.x * 0.13, Color("0b0820"), 5, 0.35)
		_towers(s, hz + 4, s.y * 0.04, s.y * 0.16, s.x * 0.1, s.x * 0.18, Color("05040f"), 9, 0.4)
		# the bay: neon reflections (short horizontal strokes), one multiline per colour
		var refl := [PackedVector2Array(), PackedVector2Array(), PackedVector2Array()]
		rng.seed = 21
		for i in 160:
			var y := hz + 6.0 + pow(rng.randf(), 1.6) * (s.y - hz)
			var x := rng.randf() * s.x
			var l := rng.randf_range(6.0, 30.0) * (1.0 + (y - hz) / s.y * 2.0)
			var a: PackedVector2Array = refl[i % 3]
			a.append(Vector2(x, y))
			a.append(Vector2(x + l, y))
			refl[i % 3] = a
		draw_multiline(refl[0], Color(PINK, 0.35), 2.0)
		draw_multiline(refl[1], Color(CYAN, 0.3), 2.0)
		draw_multiline(refl[2], Color("ffd890", 0.25), 2.0)
		draw_line(Vector2(0, hz), Vector2(s.x, hz), Color(PINK, 0.6), 2.0)
		# the jet streaks across the sky, leaving a trail
		var k := _ease(t / 1.4)
		var a0 := Vector2(-s.x * 0.15, s.y * 0.42)
		var a1 := Vector2(s.x * 0.6, s.y * 0.33)   # clear of the title row at text 1.4
		var p := a0.lerp(a1, k)
		draw_line(a0, p, Color(ACCENT, 0.25), 8.0)
		draw_line(a0.lerp(p, 0.4), p, Color("ffe9b0", 0.6), 2.0)
		_jet(p, s.x / 520.0, (a1 - a0).angle() + PI / 2.0, CYAN, true)

	## Where the owner's picture sits: whole, never cropped. Upright window: across the top.
	## Wide window: as tall as the window, centred.
	static func pic_rect(s: Vector2, ts: Vector2) -> Rect2:
		var k := minf(s.x / ts.x, s.y / ts.y)
		var sz := ts * k
		return Rect2(Vector2((s.x - sz.x) / 2.0, 0.0), sz)

	## Landing: the owner's picture whole, its free edges faded into deep space, stars below it,
	## and (upright) the thread jet climbing in under it.
	func _painted(s: Vector2) -> void:
		var deep := Color("03040c")
		draw_rect(Rect2(Vector2.ZERO, s), deep)
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		for i in 110:
			draw_rect(Rect2(Vector2(rng.randf() * s.x, rng.randf() * s.y), Vector2(2, 2)), Color(1, 1, 1, rng.randf_range(0.2, 0.8)))
		var r := pic_rect(s, pic.get_size())
		draw_texture_rect(pic, r, false)
		var n := 12
		if s.x <= s.y * 1.2:   # upright: fade the lower edge
			var fh := r.size.y * 0.22
			for i in n:
				draw_rect(Rect2(0, r.end.y - fh + fh * i / n, s.x, fh / n + 1.0), Color(deep, float(i + 1) / n))
			var k := _ease(t / 1.3)
			var a0 := Vector2(s.x * 1.1, s.y * 1.02)
			var a1 := Vector2(s.x * 0.14, s.y * 0.5)   # between the name and PLAY, clear of both
			var p := a0.lerp(a1, k)
			draw_line(a0, p, Color(ACCENT, 0.25), 8.0)
			draw_line(a0.lerp(p, 0.4), p, Color("ffe9b0", 0.6), 2.0)
			_jet(p, s.x / 560.0, (a1 - a0).angle() + PI / 2.0, CYAN, true)
		elif r.size.x < s.x - 4.0:   # wide: fade both sides
			var fw := r.size.x * 0.08
			for i in n:
				var a := float(i + 1) / n
				draw_rect(Rect2(r.position.x + fw - fw * (i + 1) / n, 0, fw / n + 1.0, s.y), Color(deep, a))
				draw_rect(Rect2(r.end.x - fw + fw * i / n, 0, fw / n + 1.0, s.y), Color(deep, a))

	## RELOADED: low between the towers, the street running to the horizon, the jet climbing out.
	func _street(s: Vector2) -> void:
		var vp := Vector2(s.x * 0.5, s.y * 0.42)
		_sky(s, Color("05020e"), Color("3a0c40"), vp.y)
		draw_rect(Rect2(0, vp.y, s.x, s.y - vp.y), Color("06040c"))
		# the street: lanes converging on the vanishing point
		for i in 7:
			var u := (float(i) / 6.0 - 0.5) * 2.0
			var col := Color(ACCENT, 0.7) if absf(u) > 0.9 else Color(CYAN, 0.35)
			draw_line(vp, Vector2(s.x * 0.5 + u * s.x * 0.9, s.y), col, 2.0)
		# street lights: dots stepping toward us
		var dots := PackedVector2Array()
		for i in 14:
			var z := pow(float(i) / 13.0, 2.2)
			for sd in [-1.0, 1.0]:
				var p := vp.lerp(Vector2(s.x * 0.5 + float(sd) * s.x * 0.62, s.y), z)
				dots.append(p)
				dots.append(p + Vector2(0, -3.0 - z * 8.0))
		draw_multiline(dots, Color("ffd890"), 4.0)
		# towers on both sides, nearer = bigger and further out
		for side in [-1.0, 1.0]:
			for i in 9:
				var z := pow((9.0 - i) / 9.0, 1.8)   # far first
				var near := 1.0 - z
				var x: float = s.x * 0.5 + side * (s.x * 0.08 + near * s.x * 0.7)
				var w := s.x * (0.03 + near * 0.22)
				var h := s.y * (0.12 + near * 0.62) * (0.8 + 0.4 * absf(sin(i * 2.7)))
				var base := vp.y + near * s.y * 0.3
				var r := Rect2(x - (w if side < 0 else 0.0), base - h, w, h)
				draw_rect(r, Color("140a26").lerp(Color("040309"), near))
				var nc := PINK if i % 2 else CYAN
				draw_line(Vector2(r.position.x if side > 0 else r.end.x, r.position.y), Vector2(r.position.x if side > 0 else r.end.x, base), Color(nc, 0.5 + 0.4 * near), 1.5 + near * 2.0)
				var bands := PackedVector2Array()
				var step := maxf(6.0, h / 14.0)
				var yy := r.position.y + step
				while yy < base - step * 0.5:
					bands.append(Vector2(r.position.x + w * 0.12, yy))
					bands.append(Vector2(r.end.x - w * 0.12, yy))
					yy += step
				draw_multiline(bands, Color("ffd890", 0.22 + 0.25 * near), maxf(1.5, step * 0.35))
		# the jet climbing out of the street toward us
		var k := _ease(t / 1.0)
		var p := vp.lerp(Vector2(s.x * 0.5, s.y * 0.78), k)
		_jet(p, minf(s.x, s.y * 0.75) / (900.0 - 520.0 * k), 0.0, CYAN, true)   # 2026-12-22: by the shorter side (was s.x: huge on a wide window)

	## CLASSIC: the flat vector look: a purple grid sea, wireframe rocks, the jet in cyan lines.
	func _vector(s: Vector2) -> void:
		draw_rect(Rect2(Vector2.ZERO, s), Color("03020a"))
		var grid := PackedVector2Array()
		var hz := s.y * 0.45
		for i in 16:
			var y := hz + pow(float(i) / 15.0, 2.0) * (s.y - hz)
			grid.append(Vector2(0, y))
			grid.append(Vector2(s.x, y))
		for i in 13:
			var u := (float(i) / 12.0 - 0.5) * 2.0
			grid.append(Vector2(s.x * 0.5 + u * s.x * 0.15, hz))
			grid.append(Vector2(s.x * 0.5 + u * s.x * 1.6, s.y))
		draw_multiline(grid, Color("9b7aff", 0.35), 1.5)
		var rng := RandomNumberGenerator.new()
		rng.seed = 4
		for i in 60:
			draw_rect(Rect2(Vector2(rng.randf() * s.x, rng.randf() * hz), Vector2(2, 2)), Color(1, 1, 1, rng.randf_range(0.2, 0.6)))
		for i in 4:
			var c := Vector2(s.x * float([0.18, 0.82, 0.3, 0.74][i]), s.y * float([0.3, 0.36, 0.58, 0.7][i]))
			var r: float = s.x * float([0.05, 0.07, 0.04, 0.06][i])
			var pts := PackedVector2Array()
			for j in 9:
				var a := TAU * j / 8.0 + t * 0.3 * (1 if i % 2 else -1)
				pts.append(c + Vector2(cos(a), sin(a)) * r * (0.75 + 0.3 * absf(sin(j * 1.9 + i))))
			draw_polyline(pts, Color("9b7aff", 0.9), 2.0)
		var k := _ease(t / 0.9)
		_jet(Vector2(s.x * 0.5, s.y * (0.95 - 0.2 * k)), minf(s.x, s.y * 0.75) / 420.0, 0.0, CYAN, true)   # 2026-12-22: was s.x / 420.0
		# twin shots running up from the guns
		var shots := PackedVector2Array()
		for i in 5:
			var y := s.y * (0.66 - i * 0.07 - fmod(t, 0.2))
			for x in [-8.0, 8.0]:
				shots.append(Vector2(s.x * 0.5 + x * s.x / 420.0, y))
				shots.append(Vector2(s.x * 0.5 + x * s.x / 420.0, y - 16))
		draw_multiline(shots, Color("5ad8ff"), 3.0)

	## A door: a scene (mini skyline for RELOADED, grid for CLASSIC) and 1-3 chevrons stacking up.
	func _door_art(s: Vector2, rel: bool, n: int) -> void:
		var col: Color = DIFF_COLORS[clampi(n - 1, 0, 2)]
		if rel:
			var base := s.y * 0.92
			var xs := [0.04, 0.2, 0.36, 0.54, 0.7, 0.84]
			for i in xs.size():
				var h := s.y * (0.25 + 0.35 * absf(sin(i * 1.7 + n)))
				var r := Rect2(s.x * float(xs[i]), base - h, s.x * 0.13, h)
				draw_rect(r, Color("120a24"))
				draw_line(r.position, r.position + Vector2(r.size.x, 0), Color(PINK if i % 2 else CYAN, 0.7), 2.0)
		else:
			var g := PackedVector2Array()
			for i in 5:
				var y := s.y * (0.6 + 0.08 * i)
				g.append(Vector2(0, y))
				g.append(Vector2(s.x, y))
			draw_multiline(g, Color("9b7aff", 0.35), 1.5)
		var c := Vector2(s.x / 2.0, s.y * 0.5)
		var w := minf(s.x * 0.5, 90.0)
		for i in n:
			var k := _ease(t / 0.4 - i * 0.3)
			var y := c.y + (n - 1) * 13.0 - i * 26.0 + (1.0 - k) * 30.0
			var pts := PackedVector2Array([Vector2(c.x - w / 2.0, y), Vector2(c.x, y - 18), Vector2(c.x + w / 2.0, y),
				Vector2(c.x + w / 2.0, y + 10), Vector2(c.x, y - 8), Vector2(c.x - w / 2.0, y + 10)])
			draw_colored_polygon(pts, Color(col, k))
