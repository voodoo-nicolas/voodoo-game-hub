extends RefCounted

## Air Hockey menus on the carousel standard (menu-redesign skill, STOCK tier: games/air_hockey/MENU_MAP.md),
## built on the shared base menu_carousel.gd. The live 3D arcade (air_hockey_world.gd) is the one canvas:
## the Landing is a slow wide shot of the table, VS CPU glides the camera to your end of the table.
## Landing: PLAY (= Resume / last match), VS CPU, 2 PLAYERS, 🏆 ⚙, ← Hub, and a small footer
## (developer skull, age rating, version, month made: owner 2026-12-13).
## Thread: a mallet that taps a puck across the slide as it opens.
## (The old S8 "split" Landing in menu_styles.gd stays in the code, unused.)

const Base = preload("res://scripts/games/air_hockey/menu_carousel.gd")
const ACCENT := Color("29e6ff")
const RED := Color("ff3048")
const BLUE := Color("2f7dff")
const PUCK := Color("ffae2b")
const DIFF := [Color("7dff3a"), Color("29e6ff"), Color("ff4f9a")]
const TITLE_FONT := "res://games/air_hockey/title.ttf"
const SKULL := "res://games/air_hockey/viral_skull.png"
const BRAND := "res://scripts/common/brand.gd"
const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August",
	"September", "October", "November", "December"]

static func build(kit, home: Control) -> Control:
	# the 3D arcade shows through: hide the kit's flat Landing backdrop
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
		_font(title(land, kit.tr("Air Hockey").to_upper()))
		play_btn = go_button("PLAY", _on_play, 150)
		play_btn.name = "Play"
		land.add_child(play_btn)
		play_sub = kit.label("", 24, INK, false, true)
		play_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		play_btn.add_child(play_sub)
		play_sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		play_sub.offset_top = -44
		play_sub.offset_bottom = -10
		var cpu := pill(kit.tr("VS CPU"), ACCENT, 32, 100, false)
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
		# VS CPU: how hard (one decision, three doors); the camera glides to your end of the table.
		var sc := add_screen("cpu", "setup", _hero("cpu"))
		corner(sc, "←", kit.back_screen)
		_font(title(sc, kit.tr("HOW HARD?")))
		var row := door_row(sc)
		for i in 3:
			doors.append(door(row, kit.tr(["EASY", "NORMAL", "HARD"][i]), Art.new("d%d" % i), _start.bind(["easy", "normal", "hard"][i])))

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

	## Developer skull + "Viral · Ages 3+ · v15 · October 2026": small, at the bottom of the Landing.
	func _footer() -> Control:
		var row := HBoxContainer.new()
		row.name = "Footer"
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 10)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if ResourceLoader.exists(SKULL):
			var tex := TextureRect.new()
			tex.texture = load(SKULL)
			tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tex.custom_minimum_size = Vector2(40, 40)
			tex.modulate = Color(1, 1, 1, 0.8)
			tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(tex)
		var l: Label = kit.label(_footer_text(), 18, Color(0.78, 0.82, 0.92, 0.85), false, false)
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
		var game: Dictionary = cat.get_game("air_hockey") if cat != null and cat.has_method("get_game") else {}
		if cat != null and cat.has_method("rating_text"):
			var r := str(cat.rating_text(game))
			if r != "":
				parts.append(r)
		var v := 0
		if cat != null and cat.has_method("local_version"):
			v = int(cat.local_version("air_hockey"))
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
		var w = g.get("world") if g != null else null
		if w != null and (id == "" or id == "landing" or id == "cpu"):
			w.set_view("player" if id == "cpu" else "attract")
		if id == "" or id == "landing":
			refresh()
		if id == "cpu":
			var last := str(kit._last_mode().get("key", "normal"))
			for i in doors.size():
				mark(doors[i], ["easy", "normal", "hard"][i] == last)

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

	## PLAY: the saved match, else the last kind of match, else Normal.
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
		# each title gets its own full-width row under the ← corner (big at text 1.4, clear of the Skull badge)
		var kh := minf(s.y * 0.08, 100.0)
		for id in ["landing", "cpu"]:
			var kw: Control = screens[id].get_node("Keyword")
			kw.position = Vector2(24.0, 40.0 + 104.0)
			kw.size = Vector2(s.x - 48.0, kh * 1.3)
			Base.fit(kw, int(kh), kw.size.x)
		# the HOW HARD? thread (mallet taps the puck) sits under its title
		var th: Control = screens["cpu"].get_node_or_null("Thread")
		if th != null:
			th.position = Vector2(s.x * 0.25, 144.0 + kh * 1.3 + 6.0)
			th.size = Vector2(s.x * 0.5, s.y * 0.07)
		# PLAY, the two secondary buttons, the icons: stacked by their real heights (they grow at text 1.4),
		# moved up as a block when they would push the footer off the screen
		var hp := maxf(150.0, play_btn.get_combined_minimum_size().y)
		var c: Control = land.get_node("Cpu")
		var t: Control = land.get_node("Two")
		var hs := maxf(100.0, maxf(c.get_combined_minimum_size().y, t.get_combined_minimum_size().y))
		var rec: Control = land.get_node("Records")
		var opt: Control = land.get_node("Options")
		var block := hp + 18.0 + hs + 22.0 + rec.size.y
		var y := minf(maxf(s.y * 0.56, 330.0), s.y - 66.0 - block)
		play_btn.size = Vector2(colw, 0)
		play_btn.position = Vector2(cx, y)
		y += hp + 18.0
		var half := (colw - 16.0) / 2.0
		c.size = Vector2(half, 0)
		t.size = Vector2(half, 0)
		c.position = Vector2(cx, y)
		t.position = Vector2(cx + half + 16.0, y)
		y += hs + 22.0
		rec.position = Vector2(s.x / 2.0 - rec.size.x - 14, y)
		opt.position = Vector2(s.x / 2.0 + 14, y)
		footer.size = Vector2(s.x - 32.0, 44)
		footer.position = Vector2(16, s.y - 58.0)
		# HOW HARD?: the doors sit low, so the first-person table shows between title and doors
		var row: Control = screens["cpu"].get_node("Doors")
		row.size.y = s.y * 0.26
		row.position.y = s.y * 0.62
		for b in row.get_children():
			b.custom_minimum_size.y = s.y * 0.26

## Menu pictures, drawn in code: "thread" (mallet taps the puck across), "shade_*" (the vignette that keeps
## text readable over the 3D arcade), "d0".."d2" (difficulty doors: the CPU mallet with 1-3 speed streaks).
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
		var animated := kind == "thread" or kind.begins_with("d")
		if animated and (t < 1.6 or kind.begins_with("d")):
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

	## Dark at the top (title) and the bottom (buttons); the 3D table stays clear in between.
	func _shade(s: Vector2, low: bool) -> void:
		var n := 12
		var top := s.y * 0.26
		for i in n:
			var a := 0.8 * (1.0 - float(i) / n)
			draw_rect(Rect2(0, top * i / n, s.x, top / n + 1.0), Color(0.01, 0.0, 0.04, a))
		var b0 := s.y * (0.5 if low else 0.48)
		var bh := s.y - b0
		for i in n:
			var a := 0.88 * float(i + 1) / n
			draw_rect(Rect2(0, b0 + bh * i / n, s.x, bh / n + 1.0), Color(0.01, 0.0, 0.04, a))

	## A red mallet slides in and taps the orange puck, which glides off with a short streak.
	func _thread(s: Vector2) -> void:
		var r := minf(s.y * 0.3, s.x * 0.12)
		var cy := s.y * 0.55
		var k := _ease(t / 0.5)
		var mx := lerpf(-r, s.x * 0.32, k)
		var pk := _ease((t - 0.45) / 0.9)
		var px := lerpf(s.x * 0.32 + r * 1.6, s.x * 0.86, pk)
		if pk > 0.0 and pk < 1.0:
			draw_line(Vector2(px - r * 2.4 * (1.0 - pk), cy), Vector2(px, cy), Color(PUCK, 0.45), r * 0.7)
		_puck(Vector2(px, cy), r * 0.6)
		_mallet(Vector2(mx, cy), r, RED)

	## Difficulty door: the blue CPU mallet chasing a puck, 1-3 speed streaks, colour from green to pink.
	func _door(s: Vector2, d: int) -> void:
		var col: Color = DIFF[d]
		var r := minf(s.x, s.y) * 0.2
		var wob := sin(t * (2.0 + d * 1.6)) * s.x * 0.05 * (d + 1)
		var c := Vector2(s.x * 0.5 + wob, s.y * 0.56)
		for i in d + 1:
			var y := c.y - r * 0.5 + i * r * 0.5
			var x0 := c.x - r * 1.3 - i * r * 0.25
			draw_line(Vector2(x0 - r * (1.2 + d * 0.35), y), Vector2(x0, y), Color(col, 0.75), 5.0)
		_mallet(c, r, BLUE)
		_puck(Vector2(s.x * 0.5 - wob * 0.4, s.y * 0.16), r * 0.45)
		draw_arc(c, r * 1.25, 0, TAU, 32, Color(col, 0.6), 3.0)

	func _mallet(c: Vector2, r: float, col: Color) -> void:
		draw_circle(c + Vector2(0, r * 0.18), r, col.darkened(0.45))
		draw_circle(c, r, col)
		draw_arc(c, r * 0.86, 0, TAU, 28, col.lightened(0.4), maxf(2.0, r * 0.1))
		draw_circle(c, r * 0.42, col.darkened(0.2))
		draw_circle(c + Vector2(-r * 0.12, -r * 0.14), r * 0.14, Color(1, 1, 1, 0.6))

	func _puck(c: Vector2, r: float) -> void:
		draw_circle(c + Vector2(0, r * 0.18), r, Color("050507"))
		draw_circle(c, r, Color("16181f"))
		draw_arc(c, r * 0.68, 0, TAU, 24, PUCK, maxf(2.0, r * 0.22))
