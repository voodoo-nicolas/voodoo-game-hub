extends RefCounted

## Cannon Duel menus on the carousel standard (owner 2026-12-14: "sleek, lean, and easy to understand";
## menu-redesign skill, STOCK tier: games/cannon_duel/MENU_MAP.md), built on the shared base menu_carousel.gd.
## The one canvas is the live battlefield (cannon_duel_game.gd): on the Landing two computer cannons trade
## shots above the buttons; on PLAY the camera glides down into the real battle.
## Landing: title, PLAY (= Resume / last battle), VS CPU, 2 PLAYERS, 🏆 ⚙, ← Hub, the Skull Mode badge
## (kit, top-right: tap = Classic <-> Skull look), and a small footer (Viral logo, developer, age rating,
## version, month made: owner 2026-12-14). VS CPU -> HOW HARD? (Easy / Normal / Hard doors).
## Thread: a small cannon that kicks and lobs a shell across each slide as it opens.
## (The old S6 "slabs" Landing in menu_styles.gd stays in the code, unused.)

const Base = preload("res://scripts/games/cannon_duel/menu_carousel.gd")
const ACCENT := Color("ff8a2a")
const RED := Color("e5483b")
const TEAL := Color("3ad4c8")
const DIFF := [Color("7dff3a"), Color("29e6ff"), Color("ff4f9a")]
const TITLE_FONT := "res://games/cannon_duel/title.ttf"
const LOGO := "res://games/cannon_duel/viral_logo.png"
const BRAND := "res://scripts/common/brand.gd"
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]  # as Sky Archers' footer
const LEVEL_KEYS := ["easy", "normal", "hard"]

static func build(kit, home: Control) -> Control:
	# the live battlefield shows through: hide the kit's flat Landing backdrop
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
	if ResourceLoader.exists(TITLE_FONT):
		title_lbl.add_theme_font_override("font", load(TITLE_FONT))

static func pause_look(title_lbl: Label, color: Color = ACCENT) -> void:
	Base.pause_look(title_lbl, color)
	if ResourceLoader.exists(TITLE_FONT):
		title_lbl.add_theme_font_override("font", load(TITLE_FONT))

## The thread motif for the kit's cards (cfg "thread").
static func thread() -> Control:
	return Art.new("thread")

class Menu extends Base:
	var play_btn: Button
	var play_sub: Label
	var doors: Array = []
	var footer: Control
	var heroes := {}

	func accent() -> Color:
		return ACCENT

	func thread_art() -> Control:
		return Art.new("thread")

	func build_screens() -> void:
		var land := add_screen("landing", "landing", _hero("landing"))
		corner(land, "←", kit._on_hub_pressed)
		var tl := title(land, kit.tr("Cannon Duel").to_upper())
		_font(tl)
		tl.add_theme_color_override("font_color", Color("ffe2c4"))
		tl.add_theme_color_override("font_outline_color", Color("3a0d06"))
		tl.add_theme_constant_override("outline_size", 18)
		play_btn = go_button("PLAY", _on_play, 150)
		play_btn.name = "Play"
		land.add_child(play_btn)
		play_sub = kit.label("", 24, INK, false, true)
		play_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		play_btn.add_child(play_sub)
		play_sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		play_sub.offset_top = -44
		play_sub.offset_bottom = -10
		var cpu := pill(kit.tr("VS CPU"), TEAL, 32, 100, false)
		cpu.name = "Cpu"
		kit.role(cpu, "primary")
		cpu.pressed.connect(kit.go_screen.bind("cpu"))
		land.add_child(cpu)
		var two := pill(kit.tr("2 PLAYERS"), RED, 32, 100, false)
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
		_font(title(sc, kit.tr("HOW HARD?")))
		var row := door_row(sc)
		for i in 3:
			doors.append(door(row, kit.tr(["EASY", "NORMAL", "HARD"][i]), Art.new("d%d" % i), _start.bind(LEVEL_KEYS[i])))

	func _font(l: Label) -> void:
		if ResourceLoader.exists(TITLE_FONT):
			l.add_theme_font_override("font", load(TITLE_FONT))

	func _hero(id: String) -> Control:
		var h := Art.new("shade_" + id)
		heroes[id] = h
		add_child(h)
		move_child(h, 0)
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		return h

	## Viral skull logo + "Viral · Ages 7+ · v14 · Oct 2026": small, at the bottom of the Landing.
	func _footer() -> Control:
		var row := HBoxContainer.new()
		row.name = "Footer"
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 10)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if ResourceLoader.exists(LOGO):
			var tex := TextureRect.new()
			tex.texture = load(LOGO)
			tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tex.custom_minimum_size = Vector2(40, 40)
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
		var game: Dictionary = cat.get_game("cannon_duel") if cat != null and cat.has_method("get_game") else {}
		if cat != null and cat.has_method("rating_text"):
			var r := str(cat.rating_text(game))
			if r != "":
				parts.append(r)
		else:
			parts.append(kit.tr("Ages %d+") % 7)
		var v := 0
		if cat != null and cat.has_method("local_version"):
			v = int(cat.local_version("cannon_duel"))
		if v <= 0:
			v = int(game.get("version", 0))
		if v > 0:
			parts.append("v%d" % v)
		var added := str(game.get("added", "2026-10-04"))  # the game's first release (manifest "added")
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
			var last := str(kit._last_mode().get("key", "normal"))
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
			_start("normal")

	func refresh() -> void:
		if play_btn == null:
			return
		var resume := _has_save()
		play_btn.text = kit.tr("RESUME") if resume else kit.tr("PLAY")
		if resume and kit.cfg.has("resume_text"):
			play_sub.text = str(kit.cfg.resume_text.call())
		else:
			var last: Dictionary = kit._last_mode()
			play_sub.text = kit.tr(str(last.get("text", "Normal"))) if not last.is_empty() else kit.tr("Normal")
		if footer != null:
			(footer.get_node("FooterText") as Label).text = _footer_text()

	func layout_extra(s: Vector2) -> void:
		var colw := minf(s.x - 48.0, 620.0)
		var cx := (s.x - colw) / 2.0
		var land: Control = screens["landing"]
		var wide := s.x > s.y * 1.2   # 2026-12-24: the battle on the left, the buttons on the right (the title used to sit under PLAY)
		# each title gets its own full-width row under the ← corner (big at text 1.4, clear of the Skull badge)
		var kh := minf(s.y * 0.08, 100.0)
		for id in ["landing", "cpu"]:
			var kw: Control = screens[id].get_node("Keyword")
			kw.position = Vector2(24.0, 40.0 + 104.0)
			kw.size = Vector2(s.x - 48.0, kh * 1.3)
			if wide:
				kw.position = Vector2(120.0, 24.0)
				kw.size = Vector2(s.x * (0.54 if id == "landing" else 1.0) - (130.0 if id == "landing" else 240.0), s.y * 0.17)
			Base.fit(kw, int(s.y * 0.13 if wide else kh), kw.size.x)
		var th: Control = screens["cpu"].get_node_or_null("Thread")
		if th != null:
			th.position = Vector2(s.x * 0.25, 144.0 + kh * 1.3 + 6.0)
			th.size = Vector2(s.x * 0.5, s.y * 0.08)
			if wide:
				th.position = Vector2(s.x * 0.35, 24.0 + s.y * 0.17)
		# PLAY, the two secondary buttons, the icons: stacked by their real heights (they grow at text 1.4),
		# moved up as a block when they would push the footer off the screen
		var hp := maxf(150.0, play_btn.get_combined_minimum_size().y)
		var c: Control = land.get_node("Cpu")
		var t: Control = land.get_node("Two")
		var hs := maxf(100.0, maxf(c.get_combined_minimum_size().y, t.get_combined_minimum_size().y))
		var rec: Control = land.get_node("Records")
		var opt: Control = land.get_node("Options")
		var block := hp + 18.0 + (hs * 2.0 + 14.0 if wide else hs) + 22.0 + rec.size.y
		var y := minf(maxf(s.y * 0.58, 330.0), s.y - 66.0 - block)
		var mid := s.x / 2.0
		if wide:
			colw = minf(s.x * 0.36, 560.0)
			cx = s.x * 0.55   # 0.58 until 2026-12-31: the corner of PLAY touched the Skull Mode badge
			mid = cx + colw / 2.0
			y = maxf(16.0, (s.y - block) * 0.55)
		play_btn.size = Vector2(colw, 0)
		play_btn.position = Vector2(cx, y)
		y += hp + 18.0
		var half := (colw - 16.0) / 2.0
		c.size = Vector2(half, 0)
		t.size = Vector2(half, 0)
		c.position = Vector2(cx, y)
		t.position = Vector2(cx + half + 16.0, y)
		if wide:   # one under the other: "2 JUGADORES" at large text did not fit half the column
			c.size.x = colw
			t.size.x = colw
			y += hs + 14.0
			t.position = Vector2(cx, y)
		y += hs + 22.0
		rec.position = Vector2(mid - rec.size.x - 14, y)
		opt.position = Vector2(mid + 14, y)
		footer.size = Vector2(s.x - 32.0, 44)
		footer.position = Vector2(16, s.y - 58.0)
		if wide:   # left of the buttons (it ran under 🏆)
			footer.size.x = s.x * 0.55
		var ft := footer.get_node_or_null("FooterText")
		if ft != null:
			Base.fit(ft, 18, (s.x * 0.55 if wide else s.x - 32.0) - 60.0)
		# HOW HARD?: the doors sit low, the battle shows between the title and the doors
		var row: Control = screens["cpu"].get_node("Doors")
		row.size.y = s.y * 0.3
		row.position.y = s.y * 0.6
		for b in row.get_children():
			b.custom_minimum_size.y = s.y * 0.3

## Menu pictures, drawn in code: "thread" (a cannon kicks and lobs a shell across), "shade_*" (keeps text
## readable over the live battlefield), "d0".."d2" (difficulty doors: the computer's shells landing round
## your cannon, scattered on Easy, right on it on Hard).
class Art extends Control:
	var kind := ""
	var t := 0.0

	func _init(k: String) -> void:
		kind = k
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		visibility_changed.connect(_restart)

	func _restart() -> void:
		t = 0.0
		queue_redraw()

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		if kind == "thread" and t < 2.0 or kind.begins_with("d"):
			t += delta
			queue_redraw()

	static func _ease(x: float) -> float:
		x = clampf(x, 0.0, 1.0)
		return 1.0 - pow(1.0 - x, 3.0)

	func _draw() -> void:
		var s := size
		if s.x <= 1.0:
			return
		if kind.begins_with("shade"):
			_shade(s, kind == "shade_cpu")
		elif kind == "thread":
			_thread(s)
		else:
			_door(s, int(kind.substr(1)))

	## Dark at the top (title) and under the buttons; the battle stays clear in between.
	func _shade(s: Vector2, cpu: bool) -> void:
		var n := 12
		var top := s.y * 0.3
		for i in n:
			var a := (0.7 if cpu else 0.55) * (1.0 - float(i) / n)
			draw_rect(Rect2(0, top * i / n, s.x, top / n + 1.0), Color(0.02, 0.01, 0.03, a))
		var b0 := s.y * (0.56 if cpu else 0.54)
		var bh := s.y - b0
		for i in n:
			var a := 0.75 * float(i + 1) / n
			draw_rect(Rect2(0, b0 + bh * i / n, s.x, bh / n + 1.0), Color(0.02, 0.01, 0.03, a))

	## A little cannon kicks back and lobs a glowing shell in an arc across the slide.
	func _thread(s: Vector2) -> void:
		var h := s.y
		var base := Vector2(s.x * 0.12, h * 0.86)
		var kick := maxf(0.0, 1.0 - absf(t - 0.35) / 0.12) if t > 0.23 else 0.0
		var dir := Vector2(cos(-0.85), sin(-0.85))
		_cannon(base - dir * kick * h * 0.08, h * 0.5, dir, RED)
		var f := _ease((t - 0.35) / 1.1)
		if t > 0.35:
			var arc := PackedVector2Array()
			var n := int(f * 20.0) + 1
			for i in n + 1:
				var u := float(i) / 20.0
				arc.append(Vector2(lerpf(base.x + h * 0.3, s.x * 0.9, u), base.y - h * 0.2 - h * 2.4 * u * (1.0 - u)))
			if arc.size() > 1:
				draw_polyline(arc, Color(ACCENT, 0.6), maxf(2.0, h * 0.05))
			var head := arc[arc.size() - 1]
			draw_circle(head, maxf(3.0, h * 0.09), Color("fff2d8"))
			if f >= 1.0:
				var bt := clampf((t - 1.45) / 0.4, 0.0, 1.0)
				draw_circle(head, h * (0.15 + bt * 0.25), Color(ACCENT, 0.7 * (1.0 - bt)))

	func _cannon(p: Vector2, sz: float, dir: Vector2, col: Color) -> void:
		draw_line(p, p + dir * sz * 0.9, Color("2c3138"), sz * 0.3)
		draw_colored_polygon(PackedVector2Array([p + Vector2(-sz * 0.5, sz * 0.25), p + Vector2(sz * 0.5, sz * 0.25),
			p + Vector2(sz * 0.35, -sz * 0.05), p + Vector2(-sz * 0.35, -sz * 0.05)]), col)
		draw_circle(p + Vector2(-sz * 0.3, sz * 0.28), sz * 0.16, Color("1a1d22"))
		draw_circle(p + Vector2(sz * 0.3, sz * 0.28), sz * 0.16, Color("1a1d22"))

	## Difficulty door: your cannon on a hill and the computer's shells landing round it -- scattered wide
	## on Easy, close on Normal, right on top on Hard. 1-3 coloured pips.
	func _door(s: Vector2, d: int) -> void:
		var col: Color = DIFF[d]
		var gy := s.y * 0.72
		draw_colored_polygon(PackedVector2Array([Vector2(0, gy + 10), Vector2(s.x * 0.3, gy - 6), Vector2(s.x * 0.7, gy - 4),
			Vector2(s.x, gy + 12), Vector2(s.x, s.y), Vector2(0, s.y)]), Color("2a1c14"))
		draw_line(Vector2(0, gy + 10), Vector2(s.x * 0.3, gy - 6), Color(col, 0.7), 3.0)
		draw_line(Vector2(s.x * 0.3, gy - 6), Vector2(s.x * 0.7, gy - 4), Color(col, 0.7), 3.0)
		draw_line(Vector2(s.x * 0.7, gy - 4), Vector2(s.x, gy + 12), Color(col, 0.7), 3.0)
		var me := Vector2(s.x * 0.5, gy - 10)
		_cannon(me, minf(s.x, s.y) * 0.22, Vector2(cos(-2.2), sin(-2.2)), Color("2f7de1"))
		var spread: float = [0.42, 0.24, 0.06][d]
		var period := 1.4 - d * 0.25
		for i in 3:
			var ph := fposmod(t / period + i / 3.0, 1.0)
			var x := s.x * (0.5 + spread * sin(i * 2.4 + floor(t / period + i / 3.0) * 1.7))
			if ph < 0.55:
				var y := lerpf(-10.0, gy - 8.0, ph / 0.55)
				draw_circle(Vector2(x, y), 5.0, Color("fff2d8"))
				draw_line(Vector2(x, y), Vector2(x, y - 18.0), Color(ACCENT, 0.5), 3.0)
			else:
				var bt := (ph - 0.55) / 0.45
				draw_circle(Vector2(x, gy - 8.0), 8.0 + bt * 26.0, Color(ACCENT, 0.55 * (1.0 - bt)))
		for i in d + 1:
			draw_circle(Vector2(s.x * 0.5 + (i - d * 0.5) * 24.0, s.y * 0.9), 7.0, col)
