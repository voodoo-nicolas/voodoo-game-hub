extends RefCounted

## Tank Clash menus on the carousel standard (owner 2026-12-09: "better secondary menus";
## menu-redesign skill, STOCK tier: see games/tank_clash/MENU_MAP.md). Built on the shared
## base menu_carousel.gd. Screens: Landing -> BATTLE (Campaign / Vs CPU / Friends) ->
## RIVAL (Easy..Expert) or FRIENDS (2 Players / Online). Shop, Records, Options, How to
## Play and Pause are the kit's cards in the game's colours.
## Thread motif: a small tank whose barrel rises as each slide opens. Every picture is
## drawn in code (Art below); the Landing reuses the hub's hero picture when the app has it.

const Base = preload("res://scripts/games/tank_clash/menu_carousel.gd")
const HERO_PIC := "res://media/hub/game_art/tank_clash/hero.webp"
const ACCENT := Color("ffb43c")

static func build(kit, home: Control) -> Control:
	var m := Menu.new(kit)
	home.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return m

static func options(_kit, _body: VBoxContainer) -> void:
	pass

static func card_look(overlay: Control, title_lbl: Label, nav: Button, color: Color = ACCENT) -> void:
	Base.card_look(overlay, title_lbl, nav, color)
	nav.autowrap_mode = TextServer.AUTOWRAP_OFF   # the Spanish word for Back broke in two
	title_lbl.add_theme_font_size_override("font_size", 64)   # card_look fits its own title (kit skips it)
	title_lbl.resized.connect(_fit_title.bind(title_lbl))

static func pause_look(title_lbl: Label, color: Color = ACCENT) -> void:
	Base.pause_look(title_lbl, color)

static func _fit_title(l: Label) -> void:
	Base.fit(l, 64, l.size.x)

## The thread motif for the kit's cards (cfg "thread").
static func thread() -> Control:
	return Art.new("tank")


class Menu extends Base:
	var play_btn: Button
	var online_door: Button
	var heroes := {}

	func accent() -> Color:
		return ACCENT

	func thread_art() -> Control:
		return Art.new("tank")

	func build_screens() -> void:
		# Landing: the valley, the title, one PLAY, BATTLE + SHOP, 🏆 ⚙.
		var land := add_screen("landing", "landing", _hero("landing"))
		corner(land, "←", kit._on_hub_pressed)
		title(land, kit.tr("Tank Clash").to_upper())
		play_btn = go_button("PLAY", _on_play, 132)
		land.add_child(play_btn)
		var battle := pill(kit.tr("Battle").to_upper(), accent(), 34, 96, false)
		battle.name = "Battle"
		kit.role(battle, "primary")
		battle.pressed.connect(kit.go_screen.bind("battle"))
		land.add_child(battle)
		var shop := pill("🛒 " + kit.tr("Shop").to_upper(), accent(), 34, 96, false)
		shop.name = "Shop"
		kit.role(shop, "primary")
		shop.pressed.connect(_on_shop)
		land.add_child(shop)
		var rec := icon("🏆", kit.show_records)
		rec.name = "Records"
		land.add_child(rec)
		var opt := icon("⚙", kit._show_options)
		opt.name = "Options"
		land.add_child(opt)
		# BATTLE: three doors.
		var bs := add_screen("battle", "modes", _hero("battle"))
		corner(bs, "←", kit.back_screen)
		title(bs, kit.tr("Battle").to_upper())
		var row := door_row(bs)
		door(row, kit.tr("Contracts").to_upper(), Art.new("map"), g._open_contracts)
		door(row, kit.tr("Vs CPU").to_upper(), Art.new("cpu"), kit.go_screen.bind("rival"))
		door(row, kit.tr("Friends").to_upper(), Art.new("friends"), kit.go_screen.bind("friends"))
		# RIVAL: how good the computer is (one decision, four doors in two rows).
		var rs := add_screen("rival", "setup", _hero("rival"))
		corner(rs, "←", kit.back_screen)
		title(rs, kit.tr("Rival").to_upper())
		var r1 := door_row(rs)
		r1.name = "RivalA"
		door(r1, kit.tr("Easy").to_upper(), Art.new("rank1"), _start.bind("easy"))
		door(r1, kit.tr("Normal").to_upper(), Art.new("rank2"), _start.bind("normal"))
		var r2 := door_row(rs)
		r2.name = "RivalB"
		door(r2, kit.tr("Hard").to_upper(), Art.new("rank3"), _start.bind("hard"))
		door(r2, kit.tr("Expert").to_upper(), Art.new("rank4"), _start.bind("expert"))
		# FRIENDS: one phone or two.
		var fs := add_screen("friends", "setup", _hero("friends"))
		corner(fs, "←", kit.back_screen)
		title(fs, kit.tr("Friends").to_upper())
		var r3 := door_row(fs)
		door(r3, kit.tr("2 Players").to_upper(), Art.new("phone"), _start.bind("2p"))
		online_door = door(r3, kit.tr("Online").to_upper(), Art.new("globe"), _start.bind("online"))
		online_door.visible = _mode("online") != {}

	func _hero(id: String) -> Control:
		var h := Art.new("hero_" + id)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		heroes[id] = h
		add_child(h)
		move_child(h, 0)
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if id == "landing" and ResourceLoader.exists(HERO_PIC):
			h.pic = load(HERO_PIC)
		return h

	func on_screen(id: String) -> void:
		super(id)
		for k in heroes:
			(heroes[k] as Control).visible = k == id
		if id == "landing" or id == "":
			play_btn.text = kit.tr("Resume").to_upper() if _has_save() else kit.tr("PLAY")
		if online_door:
			online_door.visible = _mode("online") != {}
		fit_row(online_door.get_parent())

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
			_start("contracts")

	func _on_shop() -> void:
		if g.has_method("_open_shop"):
			g._open_shop()

	func _mode(key: String) -> Dictionary:
		for m in kit._solo + kit._multi:
			if str(m.get("key", "")) == key:
				return m
		return {}

	func _start(key: String) -> void:
		var m := _mode(key)
		if not m.is_empty():
			kit.start_mode(m)

	func layout_extra(s: Vector2) -> void:
		var pad := 24.0
		var colw := minf(s.x - pad * 2.0, 620.0)
		var cx := (s.x - colw) / 2.0
		var land: Control = screens["landing"]
		var low := s.y < 620.0   # a low window (large text): lower buttons, so nothing runs off the bottom
		var ph := 104.0 if low else 132.0
		var py := s.y - ph - 78.0 - 30.0 if low else s.y * 0.56
		var rh2 := 72.0 if low else 96.0
		var by := py + ph + 18.0
		play_btn.custom_minimum_size.y = ph
		play_btn.size = Vector2(colw, ph)
		play_btn.position = Vector2(cx, py)
		var half := (colw - 16.0) / 2.0
		var bt: Control = land.get_node("Battle")
		bt.custom_minimum_size.y = rh2
		bt.size = Vector2(half, rh2)
		bt.position = Vector2(cx, by)
		var sh: Control = land.get_node("Shop")
		sh.custom_minimum_size.y = rh2
		sh.size = Vector2(half, rh2)
		sh.position = Vector2(cx + half + 16.0, by)
		var rec: Control = land.get_node("Records")
		var opt: Control = land.get_node("Options")
		var iy := maxf(by + sh.size.y + 30.0, s.y - 150)
		if s.x > s.y * 1.2 and iy + 96.0 > s.y - 8.0:
			# [Dec-2026 audit] wide, short window (PC 1540 x 720): the icon row ran off the bottom;
			# the two icons sit either side of the Battle / Shop row instead.
			var ry := by - (96.0 - rh2) / 2.0   # level with Battle / Shop
			rec.position = Vector2(cx - 96 - 24, ry)
			opt.position = Vector2(cx + colw + 24, ry)
		else:
			rec.position = Vector2(s.x / 2.0 - 96 - 12, iy)
			opt.position = Vector2(s.x / 2.0 + 12, iy)
		# Rival: two rows of two doors.
		var rs: Control = screens["rival"]
		var dh := s.y * 0.22
		var y := s.y * 0.27
		for k in 2:
			var row: Control = rs.get_node("RivalA" if k == 0 else "RivalB")
			for b in row.get_children():
				b.custom_minimum_size.y = dh
			var rh := maxf(dh, row.get_combined_minimum_size().y)
			row.size = Vector2(colw, rh)
			row.position = Vector2(cx, y)
			y += rh + 18.0


## Every menu picture, drawn in code: the heroes (a valley seen from different places),
## the doors and the thread tank. kind: tank, map, cpu, friends, rank1..4, phone, globe,
## hero_landing, hero_battle, hero_rival, hero_friends.
class Art extends Control:
	var kind := ""
	var pic: Texture2D = null
	var t := 0.0

	func _init(k: String) -> void:
		kind = k
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		visibility_changed.connect(func(): t = 0.0)

	func _process(delta: float) -> void:
		if is_visible_in_tree() and t < 3.0:
			t += delta
			queue_redraw()

	func _draw() -> void:
		var s := size
		if s.x <= 1.0:
			return
		match kind:
			"tank":
				_tank(s / 2.0 + Vector2(0, s.y * 0.15), minf(s.x, s.y * 1.6) / 140.0, Color("4a6a3a"), Color("3d8bff"), lerpf(5.0, 30.0, _ease(t / 0.6)), false)
			"map":
				_map(s)
			"cpu":
				_cpu(s)
			"friends":
				var k := minf(s.x, s.y * 1.6) / 220.0
				_tank(Vector2(s.x * 0.28, s.y * 0.62), k, Color("4a6a3a"), Color("3d8bff"), 25.0, false)
				_tank(Vector2(s.x * 0.72, s.y * 0.62), k, Color("8a4a3a"), Color("e8333f"), 25.0, true)
			"rank1", "rank2", "rank3", "rank4":
				_rank(s, int(kind.substr(4)))
			"phone":
				_phone(s)
			"globe":
				_globe(s)
			_:
				_hero(s)

	static func _ease(x: float) -> float:
		x = clampf(x, 0.0, 1.0)
		return 1.0 - pow(1.0 - x, 3.0)

	## A side-on toy tank: tracks, hull, turret, barrel at `deg` (0 = level). flip = faces left.
	func _tank(c: Vector2, k: float, body: Color, trim: Color, deg: float, flip: bool) -> void:
		draw_set_transform(c, 0.0, Vector2(-k if flip else k, k))
		var ol := Color(0.03, 0.03, 0.04)
		_round(Rect2(-56, 4, 112, 26), 13.0, ol)
		_round(Rect2(-53, 7, 106, 20), 10.0, Color(0.16, 0.16, 0.17))
		for w in 5:
			draw_circle(Vector2(-40 + w * 20, 17), 7.0, Color(0.33, 0.33, 0.35))
		var hull := PackedVector2Array([Vector2(-50, 6), Vector2(-46, -14), Vector2(38, -14), Vector2(54, 6)])
		draw_colored_polygon(hull, body)
		draw_polyline(hull + PackedVector2Array([hull[0]]), ol, 3.0)
		draw_rect(Rect2(-44, -6, 88, 5), trim)
		var a := deg_to_rad(-deg)
		var bp := Vector2(8, -26)
		var tip := bp + Vector2(cos(a), sin(a)) * 62.0
		draw_line(bp, tip, ol, 11.0)
		draw_line(bp, tip, body.darkened(0.3), 7.0)
		draw_rect(Rect2(tip - Vector2(4, 6), Vector2(10, 12)).abs(), ol)
		draw_circle(Vector2(-4, -20), 22.0, ol)
		draw_circle(Vector2(-4, -20), 19.0, body.lightened(0.08))
		draw_rect(Rect2(-23, -14, 38, 5), trim)
		draw_set_transform(Vector2.ZERO)

	func _round(r: Rect2, rad: float, col: Color) -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = col
		sb.set_corner_radius_all(int(rad))
		draw_style_box(sb, r)

	## A rolling hill line (no straight lines), filled down to the bottom.
	func _hills(s: Vector2, y0: float, amp: float, ph: float, col: Color) -> void:
		var pts := PackedVector2Array()
		var n := 32
		for i in n + 1:
			var x := s.x * i / n
			pts.append(Vector2(x, y0 + sin(x * 0.011 + ph) * amp + sin(x * 0.027 + ph * 2.3) * amp * 0.4))
		pts.append(Vector2(s.x, s.y))
		pts.append(Vector2(0, s.y))
		draw_colored_polygon(pts, col)
		_blades(pts, s, amp, col, int(ph * 100.0))

	## Grass on a hill (owner 2026-12-10: "if its grass, make it look like grass"): blades along the
	## crest and darker / lighter tufts scattered over the slope. Three batched multilines per hill.
	func _blades(edge: PackedVector2Array, s: Vector2, amp: float, col: Color, sd: int) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7000 + sd
		var tall := clampf(s.y * 0.028, 7.0, 22.0)
		var lines_hi := PackedVector2Array()
		var lines_lo := PackedVector2Array()
		var lines_top := PackedVector2Array()
		var n := edge.size() - 2
		for i in n:
			var a := edge[i]
			var b := edge[i + 1]
			var steps := int(absf(b.x - a.x) / 4.0) + 1
			for k in steps:
				var u := float(k) / steps
				var base := a.lerp(b, u) + Vector2(rng.randf_range(-1.5, 1.5), 1.0)
				var h := tall * rng.randf_range(0.5, 1.2)
				var lean := rng.randf_range(-0.35, 0.35) * h
				lines_top.append(base)
				lines_top.append(base + Vector2(lean, -h))
		var rows := int(minf(s.y - edge[0].y, s.y * 0.3) / 9.0)
		for k in rows * 40:
			var x := rng.randf() * s.x
			var ei := clampi(int(x / s.x * n), 0, n - 1)
			var ey := lerpf(edge[ei].y, edge[ei + 1].y, 0.5)
			var y := ey + 6.0 + rng.randf() * minf(s.y - ey - 6.0, s.y * 0.3)
			if y >= s.y:
				continue
			var h2 := tall * rng.randf_range(0.4, 0.9) * (0.6 + (y - ey) / s.y * 2.5)
			var ln := rng.randf_range(-0.3, 0.3) * h2
			var pa := Vector2(x, y)
			if k % 2 == 0:
				lines_hi.append(pa)
				lines_hi.append(pa + Vector2(ln, -h2))
			else:
				lines_lo.append(pa)
				lines_lo.append(pa + Vector2(ln, -h2))
		draw_multiline(lines_lo, col.darkened(0.3), 2.0)
		draw_multiline(lines_hi, col.lightened(0.28), 2.0)
		draw_multiline(lines_top, col.lightened(0.15), 2.5)

	## A dark band behind the title so it reads over the picture.
	func _sky_band(s: Vector2) -> void:
		var n := 8
		for i in n:
			draw_rect(Rect2(0, s.y * 0.2 * i / n, s.x, s.y * 0.2 / n + 1), Color(0.03, 0.04, 0.05, 1.0 - float(i) / n))

	func _sky(s: Vector2, top: Color, bot: Color) -> void:
		var n := 12
		for i in n:
			draw_rect(Rect2(0, s.y * i / n, s.x, s.y / n + 1), top.lerp(bot, float(i) / n))

	func _hero(s: Vector2) -> void:
		var id := kind.substr(5)
		var dusk := id == "rival"
		_sky(s, Color("2e4a7a") if dusk else Color("3d7fd6"), Color("f0b07a") if dusk else Color("bfe0f5"))
		if pic != null:
			var ps := pic.get_size()
			# the picture carries its own title lettering in its top 20%: draw only the rest (the Keyword is the title)
			var src := Rect2(0.0, ps.y * 0.2, ps.x, ps.y * 0.8)
			var sc := maxf(s.x / src.size.x, s.y * 0.62 / src.size.y)
			var w := src.size * sc
			draw_texture_rect_region(pic, Rect2(Vector2((s.x - w.x) / 2.0, s.y * 0.12), w), src)
			_sky_band(s)
		var sway := _ease(t / 0.8)
		_hills(s, s.y * 0.48, s.y * 0.03, 0.4 + (1.0 - sway) * 0.3, Color("6d8f58").darkened(0.15 if dusk else 0.0))
		_hills(s, s.y * 0.56, s.y * 0.035, 2.1, Color("4f7a36").darkened(0.2 if dusk else 0.0))
		_hills(s, s.y * 0.66, s.y * 0.04, 4.0, Color("3e6a2c").darkened(0.25 if dusk else 0.0))
		match id:
			"landing":
				if pic == null:
					_tank(Vector2(s.x * 0.24, s.y * 0.43), s.x / 900.0, Color("4a6a3a"), Color("3d8bff"), 28.0, false)
					_tank(Vector2(s.x * 0.8, s.y * 0.38), s.x / 1300.0, Color("8a4a3a"), Color("e8333f"), 20.0, true)
				_arc(s, Vector2(s.x * 0.3, s.y * 0.4), Vector2(s.x * 0.78, s.y * 0.36), s.y * 0.2, _ease(t / 1.4))
			"battle":
				_tank(Vector2(s.x * 0.5, s.y * 0.72 + (1.0 - sway) * 40.0), s.x / 700.0, Color("4a6a3a"), Color("3d8bff"), lerpf(0.0, 35.0, sway), false)
			"rival":
				_target(Vector2(s.x * 0.5, s.y * 0.88), s.x * 0.12 * (0.6 + 0.4 * sway))
			"friends":
				_tank(Vector2(s.x * 0.18 - (1.0 - sway) * 80.0, s.y * 0.8), s.x / 900.0, Color("4a6a3a"), Color("3d8bff"), 30.0, false)
				_tank(Vector2(s.x * 0.82 + (1.0 - sway) * 80.0, s.y * 0.8), s.x / 900.0, Color("8a4a3a"), Color("e8333f"), 30.0, true)

	## A shell's dotted arc from a to b, drawn up to `k` (0..1).
	func _arc(_s: Vector2, a: Vector2, b: Vector2, h: float, k: float) -> void:
		var n := 22
		for i in int(n * k):
			var u := float(i) / n
			var p := a.lerp(b, u) + Vector2(0, -sin(u * PI) * h)
			draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), Color(1.0, 0.85, 0.4, 0.9))

	func _target(c: Vector2, r: float) -> void:
		for i in 3:
			draw_arc(c, r * (1.0 - i * 0.3), 0, TAU, 40, Color(1, 1, 1, 0.75) if i % 2 == 0 else Color("e8333f"), 5.0)
		draw_line(c - Vector2(r * 1.2, 0), c + Vector2(r * 1.2, 0), Color(1, 1, 1, 0.6), 2.0)
		draw_line(c - Vector2(0, r * 1.2), c + Vector2(0, r * 1.2), Color(1, 1, 1, 0.6), 2.0)

	## Contracts: a folded map with a dashed route through 8 posts.
	func _map(s: Vector2) -> void:
		var r := Rect2(s.x * 0.08, s.y * 0.1, s.x * 0.84, s.y * 0.8)
		_round(r, 10.0, Color("e8d6a8"))
		for i in 3:
			draw_line(Vector2(r.position.x + r.size.x * (i + 1) / 4.0, r.position.y), Vector2(r.position.x + r.size.x * (i + 1) / 4.0, r.end.y), Color(0, 0, 0, 0.12), 2.0)
		var prev := Vector2.ZERO
		for i in 8:
			var u := float(i) / 7.0
			var p := r.position + Vector2(r.size.x * (0.1 + 0.8 * u), r.size.y * (0.75 - 0.5 * u + sin(u * 9.0) * 0.12))
			if i > 0 and float(i) / 7.0 <= _ease(t / 1.0) + 0.01:
				draw_dashed_line(prev, p, Color("8a3a2a"), 3.0, 8.0)
			draw_circle(p, 5.0 if i < 7 else 8.0, Color("8a3a2a") if i < 7 else Color("e8333f"))
			prev = p

	func _cpu(s: Vector2) -> void:
		var c := Vector2(s.x / 2.0, s.y * 0.55)
		var r := minf(s.x, s.y) * 0.36
		_target(c, r)
		var k := minf(s.x, s.y * 1.6) / 300.0
		_tank(c + Vector2(0, r * 0.25), k, Color("8a4a3a"), Color("e8333f"), 15.0, true)

	func _rank(s: Vector2, n: int) -> void:
		var c := Vector2(s.x / 2.0, s.y * 0.5)
		var w := minf(s.x * 0.5, 90.0)
		var col: Color = [Color("7aca4a"), Color("ffd23a"), Color("ff8a2a"), Color("e8333f")][n - 1]
		for i in n:
			var k := _ease(t / 0.4 - i * 0.3)
			var y := c.y + (n - 1) * 13.0 - i * 26.0
			var pts := PackedVector2Array([Vector2(c.x - w / 2.0, y), Vector2(c.x, y - 18), Vector2(c.x + w / 2.0, y), Vector2(c.x + w / 2.0, y + 10), Vector2(c.x, y - 8), Vector2(c.x - w / 2.0, y + 10)])
			var off := Vector2(0, (1.0 - k) * 30.0)
			var moved := PackedVector2Array()
			for p in pts:
				moved.append(p + off)
			draw_colored_polygon(moved, Color(col, k))

	func _phone(s: Vector2) -> void:
		var h := s.y * 0.8
		var r := Rect2(s.x / 2.0 - h * 0.28, s.y * 0.1, h * 0.56, h)
		_round(r, 14.0, Color(0.1, 0.1, 0.12))
		_round(r.grow(-6), 10.0, Color("6d8f58"))
		var k := r.size.x / 260.0
		_tank(Vector2(r.position.x + r.size.x * 0.5, r.position.y + r.size.y * 0.78), k, Color("4a6a3a"), Color("3d8bff"), 30.0, false)
		_tank(Vector2(r.position.x + r.size.x * 0.5, r.position.y + r.size.y * 0.3), k * 0.7, Color("8a4a3a"), Color("e8333f"), 20.0, true)

	func _globe(s: Vector2) -> void:
		var c := Vector2(s.x / 2.0, s.y * 0.5)
		var r := minf(s.x, s.y) * 0.36
		draw_circle(c, r, Color("2a5aa8"))
		var sp := t * 0.6
		for i in 3:
			var x := fmod(sp + i * 0.7, 2.0) - 1.0
			draw_circle(c + Vector2(x * r * 0.7, (i - 1) * r * 0.35), r * 0.28, Color("5d8f3e"))
		draw_arc(c, r, 0, TAU, 40, Color(1, 1, 1, 0.8), 4.0)
		draw_arc(c + Vector2(0, -r * 0.2), r * 1.25, PI * 1.15, PI * 1.85, 20, Color("ffd23a"), 4.0)
