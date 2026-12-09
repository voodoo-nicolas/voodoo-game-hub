extends RefCounted

## Archery Master's own Landing (owner 2026-12-02: "menu sucks, needs to be more dynamic",
## reference picture D:/Dev/Minigame Art/styles/5.jpg: a dark scene, gold title ornaments, a
## vertical list of diamond-framed icons on a thin gold rail, one glowing magic effect).
## Ours: the owner's range at dusk, the title with a gold divider, rows on a gold rail, a
## glowing spirit arrow that keeps flying into the painted target, fireflies drifting.
## Same actions and order as the kit's stack (STANDARDS §3): T1 Resume / Quick Play / ways to
## play, T2 ❓ 🏆 🏅 📊 ⚙ as small diamonds, T3 ← Hub (N1: only here). Motion off when
## user://fx.json "reduce" (web: always off).
##
## Kit cfg: "landing": "archery", "landing_style": preload(this file).

const TEX_BLANK := preload("res://games/archery/blank.jpg")
const TEX_TITLE := preload("res://games/archery/title.png")
const FONT_PATH := "res://games/archery/menu.ttf"
const BLANK_C := Vector2(876.8, 496.0)   # the painted target's centre (blank.jpg px)
const GOLD := Color(0.93, 0.76, 0.42)
const GOLD_DIM := Color(0.93, 0.76, 0.42, 0.45)
const CREAM := Color(0.98, 0.94, 0.84)
const SPIRIT := Color(0.45, 0.95, 1.0)

static func build(kit, home: Control) -> Control:
	if str(kit.cfg.get("landing", "")) != "archery":
		return null
	var node := Landing.new(kit)
	home.add_child(node)
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return node

static func options(_kit, _body: VBoxContainer) -> void:
	pass

class Landing extends Control:
	var kit
	var rows: Array = []      # {btn, glyph, kind, shown}
	var icons: Array = []     # util buttons
	var hub_btn: Button
	var tagline: Label
	var font: Font
	var glow: Texture2D
	var sel := 0
	var t := 0.0
	var t_in := 9.0           # time since the Landing showed (rows slide in)
	var reduced := false
	var flies: Array = []     # [pos (0..1), phase, speed]
	var shot_t := 0.0         # spirit arrow clock
	var trail: Array = []     # [pos, age]

	func _init(p_kit) -> void:
		kit = p_kit
		name = "StyleLanding"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		kit.resume_btn = _dummy()
		kit.quick_btn = _dummy()
		kit._split_modes()

	func _dummy() -> Button:
		var b := Button.new()
		b.visible = false
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.modulate.a = 0.0   # the kit toggles .visible to say what to show; never seen here
		b.size = Vector2.ZERO
		add_child(b)
		return b

	func _ready() -> void:
		reduced = _reduced_check()
		font = load(FONT_PATH) if ResourceLoader.exists(FONT_PATH) else null
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(0.5, 0.0)
		gt.width = 64
		gt.height = 64
		glow = gt
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in 12:
			flies.append([Vector2(rng.randf(), rng.randf_range(0.3, 1.0)), rng.randf() * TAU, rng.randf_range(0.4, 1.0)])
		_build_rows()
		tagline = kit.label(str(kit.tr(str(kit.cfg.get("subtitle", "")))), 22, Color(CREAM, 0.85), true, true)
		tagline.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		tagline.add_theme_constant_override("outline_size", 6)
		add_child(tagline)
		resized.connect(_layout)
		call_deferred("_layout")

	func _reduced_check() -> bool:
		if OS.has_feature("web"):
			return true
		var f := FileAccess.open("user://fx.json", FileAccess.READ)
		if f == null:
			return false
		var d: Variant = JSON.parse_string(f.get_as_text())
		return d is Dictionary and bool(d.get("reduce", false))

	static func _split(text: String) -> Array:
		var s := text.strip_edges()
		var i := s.find(" ")
		if i > 0 and s.unicode_at(0) > 255:
			return [s.substr(0, i), s.substr(i).strip_edges()]
		return ["", s]

	func _build_rows() -> void:
		_row("resume", "▶", str(kit.tr("Resume")), Callable(kit, "_on_resume"))
		_row("quick", "⚡", str(kit.tr("Quick Play")), Callable(kit, "_on_quick"))
		for m in kit._solo:
			var mp: Array = _split(str(kit.tr(str(m.get("text", "")))))
			_row("main", mp[0], mp[1], Callable(kit, "_on_mode").bind(m))
		# One multiplayer way (pass the phone): one tap, no group screen (N6).
		if kit._multi.size() == 1:
			var mp2: Array = _split(str(kit.tr(str(kit._multi[0].get("text", "")))))
			_row("main", mp2[0], mp2[1], Callable(kit, "_on_mode").bind(kit._multi[0]))
		elif not kit._multi.is_empty():
			_row("main", "👥", str(kit.tr("Multiplayer")), Callable(kit, "_on_group").bind(true))
		var utils: Array = [[kit.tr("❓ How to Play"), Callable(kit, "_show_overlay").bind(null, "info")]]
		if kit._board_key() != "none":
			utils.append([kit.tr("🏆 Leaderboard"), Callable(kit, "_show_leaderboard")])
		if kit.info and kit.info.has_method("achievement_rows"):
			utils.append([kit.tr("🏅 Achievements"), Callable(kit, "_show_achievements")])
		utils.append([kit.tr("📊 Statistics"), Callable(kit, "_show_stats")])
		utils.append([kit.tr("⚙ Options"), Callable(kit, "_show_options")])
		for u in utils:
			var up: Array = _split(str(u[0]))
			var b := _plain_button(str(u[0]), u[1])
			b.add_theme_font_size_override("font_size", 1)
			for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
				b.add_theme_color_override(c, Color(0, 0, 0, 0))
			var gl: Label = kit.label(str(up[0]), 26, Color.WHITE, false, true)
			gl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(gl)
			gl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			gl.set_meta("glyph", true)
			icons.append(b)
		hub_btn = _plain_button("← " + str(kit.tr("Hub")).to_upper(), Callable(kit, "_on_hub_pressed"))
		_style_text(hub_btn, 22)

	func _plain_button(text: String, cb: Callable) -> Button:
		var b := Button.new()
		b.text = text
		b.tooltip_text = text
		b.focus_mode = Control.FOCUS_NONE
		b.clip_text = true
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.pressed.connect(cb)
		b.mouse_entered.connect(queue_redraw)
		b.mouse_exited.connect(queue_redraw)
		add_child(b)
		return b

	func _style_text(b: Button, fs: int) -> void:
		if font:
			b.add_theme_font_override("font", font)
		b.add_theme_font_size_override("font_size", fs)
		b.add_theme_color_override("font_color", CREAM)
		b.add_theme_color_override("font_hover_color", Color.WHITE)
		b.add_theme_color_override("font_pressed_color", GOLD)
		b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		b.add_theme_constant_override("outline_size", 8)

	func _row(kind: String, glyph: String, nm: String, cb: Callable) -> void:
		var b := _plain_button(nm.to_upper(), cb)
		_style_text(b, 30)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var gl: Label = kit.label(glyph, 28, Color.WHITE, false, true)
		gl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(gl)
		var i := rows.size()
		b.mouse_entered.connect(_select.bind(i))
		b.button_down.connect(_select.bind(i))
		rows.append({"btn": b, "glyph": gl, "kind": kind, "shown": kind != "resume" and kind != "quick"})

	func _select(i: int) -> void:
		sel = i
		queue_redraw()

	# ----- layout -----

	func _layout() -> void:
		var w := size.x
		var h := size.y
		if w <= 0.0:
			return
		hub_btn.position = Vector2(24, 34)
		hub_btn.size = Vector2(200, 56)
		# Title block.
		# Wide windows (PC, landscape): the portrait layout below reserved 400 px at the
		# bottom and squashed the rows to nothing (owner's PC screenshot 2026-12-08).
		var wide := w > h * 1.1
		var tw := minf(w * 0.9, 760.0)
		var tex_ratio := TEX_TITLE.get_size().y / TEX_TITLE.get_size().x
		if wide:
			tw = minf(tw, h * 0.2 / tex_ratio)
		var th := tw * tex_ratio
		_title_rect = Rect2((w - tw) / 2.0, h * (0.04 if wide else 0.09), tw, th)
		var div_y := _title_rect.end.y + (12.0 if wide else 20.0)
		_div_y = div_y
		tagline.position = Vector2(w * 0.1, div_y + (8.0 if wide else 18.0))
		tagline.size = Vector2(w * 0.8, 40)
		var isz := clampf(minf(w, h) * 0.12, 56.0, 84.0)
		_util_y = h - isz * 0.5 - 44.0 if wide else h - 290.0
		# Rows.
		var shown: Array = rows.filter(func(r): return r.shown)
		var row_h := clampf(h * 0.068, 64.0, 92.0)
		var x0 := w * 0.1
		var y := div_y + 64.0 if wide else maxf(div_y + 110.0, h * 0.40)
		var avail := (_util_y - isz * 0.75 - 16.0 - y) if wide else (h - 400.0 - y)  # above the utility row (which sits above the kit's Skull Mode badge)
		# Two columns when one would squeeze the rows under a comfortable tap height.
		var cols := 2 if wide and shown.size() > 1 and avail / shown.size() < 64.0 else 1
		var per_col := int(ceil(shown.size() / float(cols)))
		row_h = minf(row_h, avail / maxf(1.0, per_col))
		var col_w := w * 0.8 / cols
		_rail = [Vector2(x0, y - 14.0), Vector2(x0, y + row_h * per_col + 4.0)]
		var y0 := y
		var k := 0
		for r in rows:
			var b: Button = r.btn
			b.visible = r.shown
			if not r.shown:
				continue
			var cx := x0 + col_w * int(k / per_col)
			if k > 0 and k % per_col == 0:
				y = y0
			k += 1
			r["bx"] = cx + 22.0
			r["rx"] = cx
			b.position = Vector2(cx + 22.0, y)
			b.size = Vector2(col_w - 22.0 - (16.0 if cols > 1 else 0.0), row_h - 8.0)
			b.add_theme_constant_override("h_separation", 0)
			var dm := row_h * 0.7
			r["d"] = Vector2(cx + 22.0 + dm * 0.5 + 6.0, y + (row_h - 8.0) / 2.0)
			r["dm"] = dm
			var gl: Label = r.glyph
			gl.position = Vector2(6.0, 0)
			gl.size = Vector2(dm, row_h - 8.0)
			gl.add_theme_font_size_override("font_size", int(dm * 0.42))
			var sb := StyleBoxEmpty.new()
			sb.content_margin_left = dm + 28.0
			for st in ["normal", "hover", "pressed", "focus", "disabled"]:
				b.add_theme_stylebox_override(st, sb)
			y += row_h
		# Utility diamonds along the bottom rule.
		var n := icons.size()
		var gap := isz * 0.35
		var total := n * isz + (n - 1) * gap
		var ix := (w - total) / 2.0
		for b in icons:
			b.position = Vector2(ix, _util_y - isz / 2.0)
			b.size = Vector2(isz, isz)
			ix += isz + gap
		_icon_sz = isz
		for b in icons:
			for c in b.get_children():
				if c is Label:
					(c as Label).add_theme_font_size_override("font_size", int(isz * 0.5))
		queue_redraw()

	var _title_rect := Rect2()
	var _div_y := 0.0
	var _rail: Array = [Vector2.ZERO, Vector2.ZERO]
	var _util_y := 0.0
	var _icon_sz := 64.0

	# ----- the kit's hooks -----

	func refresh() -> void:
		for r in rows:
			if r.kind == "resume":
				r["shown"] = kit.resume_btn.visible
			elif r.kind == "quick":
				r["shown"] = kit.quick_btn.visible
		sel = 0
		for i in rows.size():
			if rows[i].shown:
				sel = i
				break
		_layout()

	func set_active(on: bool) -> void:
		set_process(on and not reduced)
		if on:
			t_in = 0.0 if not reduced else 9.0
			shot_t = 0.6
			trail.clear()
			_layout()

	func _process(delta: float) -> void:
		t += delta
		t_in += delta
		shot_t += delta
		for p in trail:
			p[1] += delta
		trail = trail.filter(func(p): return p[1] < 0.45)
		# Row slide-in.
		var k := 0
		for r in rows:
			if not r.shown:
				continue
			var e := clampf((t_in - k * 0.07) / 0.45, 0.0, 1.0)
			e = 1.0 - pow(1.0 - e, 3.0)
			(r.btn as Button).modulate.a = e
			(r.btn as Button).position.x = float(r.get("bx", size.x * 0.1 + 22.0)) - (1.0 - e) * 80.0  # its own column (wide screens: two)
			k += 1
		queue_redraw()

	# ----- drawing -----

	func _art_k() -> float:
		var ts := TEX_BLANK.get_size()
		return maxf(size.x / ts.x, size.y / ts.y)

	func _art_pt(p: Vector2) -> Vector2:
		return (size - TEX_BLANK.get_size() * _art_k()) / 2.0 + p * _art_k()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		# The range at dusk, darker at the top and bottom so gold reads.
		var ak := _art_k()
		draw_texture_rect(TEX_BLANK, Rect2((size - TEX_BLANK.get_size() * ak) / 2.0, TEX_BLANK.get_size() * ak), false, Color(0.34, 0.37, 0.5))
		draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h * 0.45), Vector2(0, h * 0.45)]),
			PackedColorArray([Color(0.02, 0.03, 0.08, 0.85), Color(0.02, 0.03, 0.08, 0.85), Color(0.02, 0.03, 0.08, 0.35), Color(0.02, 0.03, 0.08, 0.35)]))
		draw_polygon(PackedVector2Array([Vector2(0, h * 0.45), Vector2(w, h * 0.45), Vector2(w, h), Vector2(0, h)]),
			PackedColorArray([Color(0.02, 0.03, 0.08, 0.35), Color(0.02, 0.03, 0.08, 0.35), Color(0.01, 0.02, 0.05, 0.92), Color(0.01, 0.02, 0.05, 0.92)]))
		_draw_fireflies()
		_draw_spirit_arrow()
		# Title + divider.
		var bob := 0.0 if reduced else sin(t * 1.4) * 4.0
		draw_texture_rect(glow, _title_rect.grow(40), false, Color(1.0, 0.75, 0.35, 0.12 + 0.04 * sin(t * 2.0)))
		draw_texture_rect(TEX_TITLE, Rect2(_title_rect.position + Vector2(0, bob), _title_rect.size), false)
		_rule(Vector2(w * 0.5, _div_y), w * 0.32)
		# The rail with its end ornaments.
		var a: Vector2 = _rail[0]
		var b: Vector2 = _rail[1]
		draw_line(a, b, GOLD_DIM, 2.0)
		_diamond(a - Vector2(0, 10), 9.0, GOLD, Color(0.05, 0.05, 0.08))
		_diamond(b + Vector2(0, 10), 9.0, GOLD, Color(0.05, 0.05, 0.08))
		# Rows: diamond frame, gold underline, glow on the chosen one.
		for i in rows.size():
			var r: Dictionary = rows[i]
			if not r.shown or not r.has("d"):
				continue
			var btn: Button = r.btn
			var al := btn.modulate.a
			var dx := btn.position.x - float(r.get("bx", w * 0.1 + 22.0))
			var d: Vector2 = r.d + Vector2(dx, 0)
			var dm: float = r.dm
			var on := i == sel or btn.is_hovered()
			if on:
				var pulse := 0.75 + 0.25 * sin(t * 3.0)
				draw_texture_rect(glow, Rect2(d - Vector2(dm, dm) * 1.1, Vector2(dm, dm) * 2.2), false, Color(SPIRIT, 0.45 * pulse * al))
			_diamond(d, dm * 0.5, Color(GOLD, al), Color(0.06, 0.07, 0.12, 0.9 * al))
			_diamond(d, dm * 0.5 - 6.0, Color(GOLD, 0.35 * al), Color(0, 0, 0, 0))
			draw_line(Vector2(float(r.get("rx", _rail[0].x)), d.y), d - Vector2(dm * 0.5, 0), Color(GOLD, 0.45 * al), 1.5)
			var ly := btn.position.y + btn.size.y - 2.0
			var lx0 := d.x + dm * 0.5 + 10.0
			var lx1 := btn.position.x + btn.size.x
			draw_polygon(PackedVector2Array([Vector2(lx0, ly - 1), Vector2(lx1, ly - 1), Vector2(lx1, ly + 1), Vector2(lx0, ly + 1)]),
				PackedColorArray([Color(GOLD, 0.8 * al), Color(GOLD, 0), Color(GOLD, 0), Color(GOLD, 0.8 * al)]))
			if on:
				# A spark running along the chosen row's line.
				var sx := lerpf(lx0, lx1 * 0.8, fmod(t * 0.5, 1.0)) if not reduced else lx0 + (lx1 - lx0) * 0.4
				draw_texture_rect(glow, Rect2(Vector2(sx, ly) - Vector2(18, 18), Vector2(36, 36)), false, Color(1, 0.85, 0.5, 0.9 * al))
		# Bottom rule + utility diamonds.
		_rule(Vector2(w * 0.5, _util_y - _icon_sz * 0.75), w * 0.42)
		for ib in icons:
			var c: Vector2 = (ib as Button).position + (ib as Button).size / 2.0
			var hov := (ib as Button).is_hovered() or (ib as Button).is_pressed()
			if hov:
				draw_texture_rect(glow, Rect2(c - Vector2(_icon_sz, _icon_sz), Vector2(_icon_sz, _icon_sz) * 2.0), false, Color(SPIRIT, 0.4))
			_diamond(c, _icon_sz * 0.5, GOLD, Color(0.03, 0.04, 0.09, 0.95))
		# ← Hub underline.
		draw_line(hub_btn.position + Vector2(10, hub_btn.size.y - 4), hub_btn.position + Vector2(hub_btn.size.x - 30, hub_btn.size.y - 4), GOLD_DIM, 1.5)

	## A diamond, filled then outlined.
	func _diamond(c: Vector2, r: float, line: Color, fill: Color) -> void:
		var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
		if fill.a > 0.0:
			draw_colored_polygon(pts, fill)
		pts.append(pts[0])
		draw_polyline(pts, line, 2.0)

	## Gold divider: two lines fading out from a centre diamond, small dots near the ends.
	func _rule(c: Vector2, half: float) -> void:
		for s in [-1.0, 1.0]:
			draw_polygon(PackedVector2Array([c + Vector2(s * 14, -1), c + Vector2(s * half, -1), c + Vector2(s * half, 1), c + Vector2(s * 14, 1)]),
				PackedColorArray([GOLD, Color(GOLD, 0), Color(GOLD, 0), GOLD]))
			_diamond(c + Vector2(s * half * 0.55, 0), 4.0, GOLD, GOLD)
		_diamond(c, 9.0, GOLD, Color(0.05, 0.05, 0.08))
		_diamond(c, 3.5, GOLD, GOLD)

	func _draw_fireflies() -> void:
		for f in flies:
			var p: Vector2 = f[0]
			var ph: float = f[1]
			var sp: float = f[2]
			var pos := Vector2(fposmod(p.x + sin(t * 0.2 * sp + ph) * 0.05 + t * 0.006 * sp, 1.0) * size.x,
				fposmod(p.y - t * 0.012 * sp, 1.0) * size.y)
			var a := 0.18 + 0.18 * sin(t * 2.2 * sp + ph * 3.0)
			var s := 6.0 + 5.0 * sp
			draw_texture_rect(glow, Rect2(pos - Vector2(s, s), Vector2(s, s) * 2.0), false, Color(1.0, 0.85, 0.45, maxf(a, 0.05)))

	## A glowing spirit arrow flies from the bottom-right into the painted target every few
	## seconds, leaves a trail and bursts on the hit.
	func _draw_spirit_arrow() -> void:
		var target := _art_pt(BLANK_C)
		var start := Vector2(size.x * 1.05, size.y * 1.02)
		var cyc := fmod(shot_t, 4.2)
		var fly := 0.75
		if reduced:
			return
		if cyc < fly:
			var k := cyc / fly
			var e := k * k * (3.0 - 2.0 * k) * 0.3 + k * 0.7
			var pos := start.lerp(target, e) - Vector2(0, sin(e * PI) * size.y * 0.05)
			trail.append([pos, 0.0])
			for p in trail:
				var ta: float = 1.0 - p[1] / 0.45
				var ts := 30.0 * ta + 8.0
				draw_texture_rect(glow, Rect2((p[0] as Vector2) - Vector2(ts, ts), Vector2(ts, ts) * 2.0), false, Color(SPIRIT, 0.35 * ta))
			var dir := (target - start).normalized()
			var ln := lerpf(160.0, 26.0, e)
			draw_line(pos, pos - dir * ln, Color(SPIRIT, 0.5), 10.0 * (1.0 - e * 0.7))
			draw_line(pos, pos - dir * ln, Color(0.9, 1.0, 1.0), 3.0 * (1.0 - e * 0.6))
			draw_texture_rect(glow, Rect2(pos - Vector2(40, 40), Vector2(80, 80)), false, Color(0.8, 1.0, 1.0, 0.9))
		else:
			var k2 := (cyc - fly) / 1.2
			if k2 < 1.0:
				var rr := 20.0 + k2 * 90.0
				draw_texture_rect(glow, Rect2(target - Vector2(rr, rr), Vector2(rr, rr) * 2.0), false, Color(SPIRIT, 0.8 * (1.0 - k2)))
				draw_arc(target, 10.0 + k2 * 60.0, 0.0, TAU, 40, Color(0.85, 1.0, 1.0, 0.9 * (1.0 - k2)), 3.0)
			trail.clear()
