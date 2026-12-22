extends RefCounted

## Archery Master menus on the carousel standard (owner 2026-12-14: "sleek, lean, and easy to understand";
## menu-redesign skill, STOCK tier: see games/archery/MENU_MAP.md). Built on the shared base menu_carousel.gd.
## One canvas, three camera positions on the owner's range: Landing = the wide range in golden light,
## MODES = the camera walks up the lane, LEVEL = the target close-up (target.jpg).
## Thread motif: an arrow flying into a target (the Landing's live one, a small one on every sub-slide).
## Footer (owner 2026-12-13 standard): small grey Viral skull logo, age rating, version, month made.
## Was: archery_menu.gd (dusk range, gold rail, 5 diamond icons), kept as the file for old packs' history.

const Base = preload("res://scripts/games/archery/menu_carousel.gd")
const Fx = preload("res://scripts/games/archery/archery_fx.gd")
const TEX_BLANK := preload("res://games/archery/blank.jpg")
const TEX_TARGET := preload("res://games/archery/target.jpg")
const TEX_TITLE := preload("res://games/archery/title.png")
const LOGO_PIC := "res://games/archery/viral_logo.png"
const BLANK_C := Vector2(876.8, 496.0)   # the painted target's centre (blank.jpg px)
const TARGET_C := Vector2(685.5, 332.4)  # and in the close-up (target.jpg px)
const ACCENT := Color("f2b84b")
const RED := Color("ff5a4e")
const BLUE := Color("12b8ff")
const RINGS := [Color("f4efe4"), Color("2c3550"), Color("1fb6ea"), Color("ee5545"), Color("fdc650")]
## Mode keys (kit "key") in door order; the LEVEL slide starts the three duel levels.
const LEVEL_KEYS := ["easy", "normal", "hard"]
const LEVEL_NAMES := ["Easy", "Normal", "Hard"]
const MODE_NAMES := {"easy": "Easy", "normal": "Normal", "hard": "Hard", "bingo": "Bingo", "rush": "Rush", "2p": "2 Players"}
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
## When the game was first added (manifest "added"), used when the app's catalogue has no date.
const CREATED := "2026-11"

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
	return Art.new("thread")


class Menu extends Base:
	var play_btn: Button
	var modes_btn: Button
	var footer: HBoxContainer
	var footer_text: Label
	var level_doors: Array = []
	var mode_doors := {}      # key -> door
	var heroes := {}

	func accent() -> Color:
		return ACCENT

	func thread_art() -> Control:
		return Art.new("thread")

	func build_screens() -> void:
		# Landing: the range in golden light, the owner's title, PLAY, MODES, 🏆 ⚙, footer.
		var land := add_screen("landing", "landing", _hero("landing"))
		bare(corner(land, "←", kit._on_hub_pressed))
		# The owner's title picture (the hero draws its glow and shine behind / over it).
		var ta := TextureRect.new()
		ta.name = "TitleArt"
		ta.texture = TEX_TITLE
		ta.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ta.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ta.mouse_filter = Control.MOUSE_FILTER_IGNORE
		land.add_child(ta)
		play_btn = go_button("PLAY", _on_play, 120)
		play_btn.name = "Play"
		land.add_child(play_btn)
		modes_btn = pill(kit.tr("Modes").to_upper(), accent(), 30, 96, false)
		modes_btn.name = "ModesBtn"
		kit.role(modes_btn, "primary")
		modes_btn.pressed.connect(kit.go_screen.bind("modes"))
		land.add_child(modes_btn)
		var rec := bare(icon("🏆", kit.show_records))
		rec.name = "Records"
		land.add_child(rec)
		var opt := bare(icon("⚙", kit._show_options))
		opt.name = "Options"
		land.add_child(opt)
		# [Dec-2026 audit] the kit's floating footer (STANDARDS §19b, kit_rollout landing_footer) replaces the
		# game's own pre-§19b one: _build_footer() is no longer called, `footer` stays null.
		# MODES: four doors (2 x 2). VS BOT opens LEVEL; the others start at once.
		var ms := add_screen("modes", "modes", _hero("modes"))
		bare(corner(ms, "←", kit.back_screen))
		title(ms, kit.tr("Modes").to_upper())
		var r1 := door_row(ms)
		var r2 := door_row(ms)
		r2.name = "Doors2"
		mode_doors["duel"] = door(r1, kit.tr("VS BOT"), Art.new("duel"), kit.go_screen.bind("level"))
		mode_doors["2p"] = door(r1, kit.tr("2 PLAYERS"), Art.new("two"), _start_key.bind("2p"))
		mode_doors["bingo"] = door(r2, kit.tr("Bingo").to_upper(), Art.new("bingo"), _start_key.bind("bingo"))
		mode_doors["rush"] = door(r2, kit.tr("Rush").to_upper(), Art.new("rush"), _start_key.bind("rush"))
		(mode_doors["duel"] as Button).name = "VsBot"   # tools/box_steps.json opens LEVEL by this name
		# LEVEL: how steady your hands are and how big your crosshair is (one decision; a door starts).
		var ls := add_screen("level", "setup", _hero("level"))
		bare(corner(ls, "←", kit.back_screen))
		title(ls, kit.tr("Level").to_upper())
		var row := door_row(ls)
		for i in 3:
			level_doors.append(door(row, kit.tr(LEVEL_NAMES[i]).to_upper(), Art.new("level%d" % i), _start_key.bind(LEVEL_KEYS[i])))

	## Small grey Viral logo + "Ages 7+ · Cartoon violence · App v0.49.0 · game v16 · Nov 2026".
	func _build_footer(land: Control) -> void:
		footer = HBoxContainer.new()
		footer.name = "Footer"
		footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		footer.alignment = BoxContainer.ALIGNMENT_CENTER
		footer.add_theme_constant_override("separation", 10)
		land.add_child(footer)
		if ResourceLoader.exists(LOGO_PIC):
			var logo := TextureRect.new()
			logo.texture = load(LOGO_PIC)
			logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			logo.custom_minimum_size = Vector2(40, 40)
			logo.modulate = Color(1, 1, 1, 0.85)
			logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
			footer.add_child(logo)
		footer_text = kit.label("", 18, Color(1, 1, 1, 0.8), false, true)
		footer_text.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		footer_text.add_theme_constant_override("outline_size", 6)
		footer_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		footer.add_child(footer_text)

	func _footer_line() -> String:
		var parts: Array = []
		var catalog: Node = get_node_or_null("/root/Catalog")
		var game: Dictionary = {}
		if catalog != null and catalog.has_method("get_game"):
			game = catalog.get_game("archery")
		if catalog != null and catalog.has_method("rating_text"):
			var r := str(catalog.rating_text(game))
			if r != "":
				parts.append(r)
		else:
			parts.append(kit.tr("Ages %d+") % 7)
		var ver: Control = kit._version_row() if kit.has_method("_version_row") else null
		if ver is Label:
			parts.append((ver as Label).text)
		else:
			# kits from 2026-12-14 return no version row (the Landing footer, STANDARDS §19b, shows it):
			# the installed pack version, else the published one
			var cat_v: Node = get_node_or_null("/root/Catalog")
			var pv := int(cat_v.local_version("archery")) if cat_v != null and cat_v.has_method("local_version") else 0
			if pv <= 0 and cat_v != null and cat_v.has_method("get_game"):
				pv = int(cat_v.get_game("archery").get("version", 0))
			if pv > 0:
				parts.append("v%d" % pv)
		if ver != null:
			ver.free()
		var made := str(game.get("added", CREATED))
		var ym := made.split("-")
		if ym.size() >= 2:
			parts.append("%s %s" % [kit.tr(MONTHS[clampi(int(ym[1]) - 1, 0, 11)]), ym[0]])
		return "  ·  ".join(parts)

	## No frame in any state (§19f): same tap area, the glyph lights up under the finger.
	func bare(b: Button) -> Button:
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.add_theme_font_size_override("font_size", 50)
		b.add_theme_color_override("font_hover_color", ACCENT)
		b.add_theme_color_override("font_pressed_color", ACCENT)
		b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		b.add_theme_constant_override("outline_size", 12)
		return b

	## A door is its picture and its name (§19f); the way played last is underlined.
	func mark(b: Button, on: bool) -> void:
		var sb: StyleBox = StyleBoxEmpty.new()
		if on:
			sb = kit.underline_box(GO)
			sb.border_width_bottom = 5
			sb.expand_margin_left = -36.0
			sb.expand_margin_right = -36.0
			sb.expand_margin_bottom = -8.0
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)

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
		var last := _last_key()
		for i in level_doors.size():
			mark(level_doors[i], LEVEL_KEYS[i] == last)
		for k in mode_doors:
			mark(mode_doors[k], k == last or (k == "duel" and last in LEVEL_KEYS))
		if id == "landing" or id == "":
			_refresh_landing()

	func set_active(on: bool) -> void:
		if on:
			on_screen("landing")

	func _refresh_landing() -> void:
		var saved := _saved_text()
		if saved != "":
			play_btn.text = kit.tr("Resume").to_upper() + "  ·  " + saved
		else:
			play_btn.text = kit.tr("PLAY") + "  ·  " + kit.tr(str(MODE_NAMES.get(_last_key(), "Normal"))).to_upper()
		if footer_text != null:
			footer_text.text = _footer_line()
		call_deferred("_layout")

	## The saved match, as "Normal · Arrow 3 / 6"; "" = none.
	func _saved_text() -> String:
		if not kit.cfg.has("resume") or not FileAccess.file_exists(str(kit.cfg.get("save_path", ""))):
			return ""
		return str(g.call("_resume_text")) if g.has_method("_resume_text") else "▶"

	## The way PLAY starts: the last one played, else Normal.
	func _last_key() -> String:
		var k := str(kit._last_mode().get("key", "normal"))
		return k if MODE_NAMES.has(k) else "normal"

	func _on_play() -> void:
		if _saved_text() != "":
			kit._on_resume()
		else:
			_start_key(_last_key())

	func _start_key(key: String) -> void:
		for m in kit._solo + kit._multi:
			if str(m.get("key", "")) == key:
				kit.start_mode(m)
				return

	## Portrait (the game is portrait-locked; PC windows may be wide): the title painted high, the
	## painted target clear in the middle, PLAY + MODES row + footer in the bottom third.
	func layout_extra(s: Vector2) -> void:
		var land: Control = screens["landing"]
		var colw := minf(s.x - 48.0, 620.0)
		var cx := (s.x - colw) / 2.0
		var ph := clampf(s.y * 0.08, 104.0, 124.0)
		var gap := 16.0
		var py := maxf(s.y * 0.66, s.y - 56.0 - 18.0 - 96.0 - 18.0 - ph)
		# a short window (PC landscape, 720 tall): lift the block so PLAY, the row and the footer all
		# fit; it pushed the footer 27 px off the bottom (audit 2026-12-14)
		py = minf(py, s.y - (ph + 18.0 + 96.0 + 10.0 + 44.0 + 8.0))
		play_btn.size = Vector2(colw, ph)
		play_btn.position = Vector2(cx, py)
		fit(play_btn, 44, colw - 60.0)
		var lw := colw - 96.0 * 2.0 - gap * 2.0
		modes_btn.size = Vector2(lw, 96)
		modes_btn.position = Vector2(cx, py + ph + 18.0)
		fit(modes_btn, 30, lw - 48.0)
		(land.get_node("Records") as Control).position = Vector2(cx + lw + gap, py + ph + 18.0)
		(land.get_node("Options") as Control).position = Vector2(cx + lw + gap * 2.0 + 96.0, py + ph + 18.0)
		# A wide window (PC, phone sideways): the buttons on the right, so the target stays in view.
		if s.x > s.y * 1.2:
			colw = minf(s.x * 0.34, 520.0)
			cx = s.x * 0.96 - colw
			py = s.y * 0.5
			lw = colw - 96.0 * 2.0 - gap * 2.0
			fit(play_btn, 40, colw - 60.0)   # first: a button is never narrower than its text
			play_btn.size = Vector2(colw, ph)
			play_btn.position = Vector2(cx, py)
			modes_btn.size = Vector2(lw, 96)
			modes_btn.position = Vector2(cx, py + ph + 18.0)
			fit(modes_btn, 30, lw - 48.0)
			(land.get_node("Records") as Control).position = Vector2(cx + lw + gap, py + ph + 18.0)
			(land.get_node("Options") as Control).position = Vector2(cx + lw + gap * 2.0 + 96.0, py + ph + 18.0)
			colw = minf(s.x - 48.0, 620.0)
			cx = (s.x - colw) / 2.0
		var fy := maxf(py + ph + 18.0 + 96.0 + 10.0, s.y - 56.0)
		if footer != null:
			footer.position = Vector2(24, fy)
			footer.size = Vector2(s.x - 48.0, 44)
		if footer_text != null:
			fit(footer_text, 18, s.x - 48.0 - 60.0)
		var tr_ := _title_rect(s)
		(heroes["landing"] as Art).title_rect = tr_
		var ta: Control = land.get_node("TitleArt")
		ta.position = tr_.position
		ta.size = tr_.size
		# MODES: two rows of two doors under the thread; LEVEL: one row of three. The thread sits
		# right under the keyword (the base's spot, 12% down, touched a big title at text 1.4).
		var kh := minf(s.y * 0.085, 96.0)
		var th_y := 40.0 + kh * 1.3 + 4.0
		var th_h := s.y * 0.08
		for id in ["modes", "level"]:
			var th: Control = screens[id].get_node("Thread")
			th.position = Vector2(s.x * 0.3, th_y)
			th.size = Vector2(s.x * 0.4, th_h)
		var top := th_y + th_h + 18.0
		var ms: Control = screens["modes"]
		var dh := clampf(s.y * 0.17, 200.0, 270.0)  # (was up to 340: the doors filled 3/4 of the screen)
		for i in 2:
			var row: Control = ms.get_node("Doors" if i == 0 else "Doors2")
			for b in row.get_children():
				b.custom_minimum_size.y = dh
			row.size = Vector2(colw, dh)
			row.position = Vector2(cx, top + i * (dh + 20.0))
		var lrow: Control = screens["level"].get_node("Doors")
		var lh := clampf(s.y * 0.36, 240.0, 460.0)
		for b in lrow.get_children():
			b.custom_minimum_size.y = lh
		lrow.size = Vector2(colw, lh)
		lrow.position = Vector2(cx, top + 10.0)

	func _title_rect(s: Vector2) -> Rect2:
		var ts := TEX_TITLE.get_size()
		var tw := minf(minf(s.x * 0.86, 660.0), s.y * 0.15 / (ts.y / ts.x))
		var th := tw * ts.y / ts.x
		return Rect2((s.x - tw) / 2.0, maxf(150.0, s.y * 0.1) if s.x <= s.y * 1.2 else s.y * 0.1, tw, th)


## Every menu picture, drawn in code over the owner's art: the three heroes (camera positions on
## the range), the doors and the thread. kind: hero_landing, hero_modes, hero_level, thread, duel,
## two, bingo, rush, level0..2.
class Art extends Control:
	var kind := ""
	var t := 0.0
	var title_rect := Rect2()
	var reduced := false

	func _init(k: String) -> void:
		kind = k
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		reduced = Fx.reduced()
		visibility_changed.connect(_restart)

	func _restart() -> void:
		t = 0.0
		queue_redraw()

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		t += delta
		# Heroes breathe for ever (clouds, light); doors and the thread settle after their entry.
		if (kind.begins_with("hero") and not reduced) or t < 2.5 or kind == "level0" or kind == "level1" or kind == "level2" or kind == "rush":
			queue_redraw()

	func _draw() -> void:
		var s := size
		if s.x <= 1.0:
			return
		match kind:
			"hero_landing":
				_range(s, 1.0, 0.0)
				_title()
				_shot(s)
				Fx.vignette_over(self, s, 0.55)
				_floor(s)
			"hero_modes":
				_range(s, 2.8, 0.1, Vector2(330, 420))   # the camera pans left onto the tree line and mountains
				draw_rect(Rect2(Vector2.ZERO, s), Color(0.02, 0.04, 0.06, 0.45))
				Fx.vignette_over(self, s, 0.85)
			"hero_level":
				_closeup(s)
				draw_rect(Rect2(Vector2.ZERO, s), Color(0.02, 0.04, 0.06, 0.45))   # the doors have no frame now
				Fx.vignette_over(self, s, 0.9)
			"thread":
				_thread(s)
			"duel":
				_door_target(s, [[Vector2(-0.12, 0.08), RED], [Vector2(0.2, -0.1), BLUE]])
			"two":
				_door_two(s)
			"bingo":
				_door_bingo(s)
			"rush":
				_door_rush(s)
			_:
				_door_level(s, int(kind.substr(5)))

	static func _ease(x: float) -> float:
		x = clampf(x, 0.0, 1.0)
		return 1.0 - pow(1.0 - x, 3.0)

	func _tt() -> float:
		return 0.0 if reduced else t

	# ----- heroes -----

	## The range covering the screen, zoomed `zoom` x about the painted target (raised by `lift` of
	## the height so it sits above the doors), in warm late-afternoon light, clouds drifting.
	func _range(s: Vector2, zoom: float, lift: float, focus: Vector2 = BLANK_C) -> void:
		var ts := TEX_BLANK.get_size()
		var xf := _range_xf(s, zoom, lift, focus)
		var o: Vector2 = xf[0]
		var k: float = xf[1]
		draw_texture_rect(TEX_BLANK, Rect2(o, ts * k), false, Color(1.0, 0.93, 0.82))
		var sky := Rect2(0, 0, s.x, maxf(40.0, o.y + 420.0 * k))
		Fx.sun(self, s, _tt(), false)
		Fx.clouds(self, sky, _tt(), 4.0, false)
		Fx.birds(self, sky, _tt(), false)
		Fx.motes(self, s, _tt(), 4.0, false, 18)

	## [top-left, scale] of the range picture: covers the screen, zoomed `zoom` x, the painted target
	## at the middle (raised by `lift` of the height), breathing a few % in and out.
	func _range_xf(s: Vector2, zoom: float, lift: float, focus: Vector2 = BLANK_C) -> Array:
		var ts := TEX_BLANK.get_size()
		var k := maxf(s.x / ts.x, s.y / ts.y) * zoom * (1.0 + 0.025 * (0.5 - 0.5 * cos(_tt() * 0.15)))
		var o := Vector2(s.x * 0.5, s.y * (0.56 - lift)) - focus * k
		o.x = clampf(o.x, s.x - ts.x * k, 0.0)
		o.y = clampf(o.y, s.y - ts.y * k, 0.0)
		return [o, k]

	## Right up at the board: its wood grain fills the screen, the top of the rings peeking in at the
	## bottom; a slow push-in. (A full close-up target sat right behind the level doors: too busy.)
	func _closeup(s: Vector2) -> void:
		var ts := TEX_TARGET.get_size()
		var k := maxf(s.x / ts.x, s.y / ts.y) * (2.6 + 0.06 * (0.5 - 0.5 * cos(_tt() * 0.2)))
		var o := Vector2(s.x * 0.5, s.y * 1.25) - TARGET_C * k
		o.y = clampf(o.y, s.y - ts.y * k, 0.0)
		o.x = clampf(o.x, s.x - ts.x * k, 0.0)
		draw_texture_rect(TEX_TARGET, Rect2(o, ts * k), false, Color(0.66, 0.62, 0.58))
		Fx.motes(self, s, _tt(), 4.0, false, 14)

	## The owner's title, with a warm glow and a slow shine sweeping across it.
	func _title() -> void:
		if title_rect.size.x <= 0.0:
			return
		var g := Fx.glow()
		var r := title_rect
		draw_texture_rect(g, r.grow_individual(60, 40, 60, 40), false, Color(0.05, 0.08, 0.2, 0.45))
		var k := fposmod(_tt() * 0.22, 1.6)
		if k < 1.0 and not reduced:
			var sx := r.position.x + r.size.x * k
			draw_texture_rect(g, Rect2(sx - 40.0, r.position.y - 6.0, 80.0, r.size.y + 12.0), false, Color(1, 0.95, 0.7, 0.35 * sin(k * PI)))

	## The thread on the Landing: every 4.5 s an arrow streaks in from behind the camera and thuds
	## into the painted target, which flashes a ring.
	func _shot(s: Vector2) -> void:
		if reduced:
			return
		var xf := _range_xf(s, 1.0, 0.0)
		var k: float = xf[1]
		var target: Vector2 = xf[0] + BLANK_C * k
		var cyc := fmod(t, 4.5)
		var fly := 0.7
		if cyc < fly:
			var e := _ease(cyc / fly)
			var start := Vector2(s.x * 0.72, s.y * 1.05)
			var pos := start.lerp(target, e) - Vector2(0, sin(e * PI) * s.y * 0.04)
			var dir := (target - start).normalized()
			var ln := lerpf(s.y * 0.16, 14.0, e)
			var wd := lerpf(10.0, 2.0, e)
			draw_texture_rect(Fx.glow(), Rect2(pos - dir * ln * 0.5 - Vector2(ln, ln) * 0.6, Vector2(ln, ln) * 1.2), false, Color(1, 0.95, 0.8, 0.25))
			draw_line(pos, pos - dir * ln, Color("4a2a1c"), wd)
			draw_line(pos, pos - dir * ln, Color("c08a58"), wd * 0.4)
			draw_line(pos - dir * ln, pos - dir * ln * 0.8 + dir.orthogonal() * wd * 1.2, RED, wd * 0.8)
			draw_line(pos - dir * ln, pos - dir * ln * 0.8 - dir.orthogonal() * wd * 1.2, Color.WHITE, wd * 0.8)
		else:
			var q := (cyc - fly) / 1.1
			var stuck := target + Vector2(3, -2) * k
			draw_line(stuck, stuck + Vector2(5, 8) * k * (1.0 + 0.15 * sin(q * 40.0) * maxf(0.0, 1.0 - q * 3.0)), Color("4a2a1c"), 2.0 * k)
			if q < 1.0:
				var rr := 38.0 * k * (0.6 + q * 1.4)
				draw_arc(target, rr, 0.0, TAU, 40, Color(1, 0.85, 0.4, 0.8 * (1.0 - q)), 3.0)

	## A soft dark floor so the buttons and the footer read over the grass.
	func _floor(s: Vector2) -> void:
		draw_polygon(PackedVector2Array([Vector2(0, s.y * 0.58), Vector2(s.x, s.y * 0.58), Vector2(s.x, s.y), Vector2(0, s.y)]),
			PackedColorArray([Color(0.02, 0.04, 0.06, 0.0), Color(0.02, 0.04, 0.06, 0.0), Color(0.02, 0.04, 0.06, 0.7), Color(0.02, 0.04, 0.06, 0.7)]))

	# ----- thread -----

	## A small target; an arrow flies in from the left and sticks, the target rocks once.
	func _thread(s: Vector2) -> void:
		var r := minf(s.y * 0.42, s.x * 0.2)
		var c := Vector2(s.x * 0.62, s.y * 0.5)
		var hit := clampf((t - 0.55) / 0.5, 0.0, 1.0)
		var rock := sin(hit * PI * 3.0) * (1.0 - hit) * 0.12
		draw_set_transform(c, rock, Vector2.ONE)
		for i in RINGS.size():
			draw_circle(Vector2.ZERO, r * (1.0 - i * 0.2), RINGS[i])
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, Color(0.1, 0.07, 0.05), 2.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var fly := _ease(t / 0.55)
		var tip := Vector2(lerpf(-r * 2.0, c.x - r * 0.05, fly), c.y - r * 0.05)
		var tail := tip - Vector2(r * 1.3, 0)
		draw_line(tail, tip, Color("f2d08a"), 3.0)
		draw_line(tail, tail + Vector2(-9, -7), RED, 3.0)
		draw_line(tail, tail + Vector2(-9, 7), RED, 3.0)
		if t < 0.55:
			draw_line(tail - Vector2(r * 0.8, 0), tail, Color(1, 1, 1, 0.35), 2.0)

	# ----- doors -----

	func _rings(c: Vector2, r: float) -> void:
		for i in RINGS.size():
			draw_circle(c, r * (1.0 - i * 0.2), RINGS[i])
		draw_arc(c, r, 0.0, TAU, 32, Color(0.08, 0.06, 0.05), 2.0)

	## Arrows (target units, colour) fly in one after another and stick.
	func _door_target(s: Vector2, arrows: Array) -> void:
		var c := Vector2(s.x * 0.5, s.y * 0.5)
		var r := minf(s.x, s.y) * 0.4
		_rings(c, r)
		for i in arrows.size():
			var k := _ease(t / 0.3 - i * 0.9)
			if k <= 0.0:
				continue
			var p: Vector2 = c + (arrows[i][0] as Vector2) * r
			_stuck(p, arrows[i][1], r, k)

	func _stuck(p: Vector2, col: Color, r: float, k: float) -> void:
		var d := Vector2(0.55, 0.85).normalized()
		var tail := p + d * r * 0.55 * k
		draw_line(p, tail, Color("4a2a1c"), 5.0)
		draw_line(p, tail, Color("a8693f"), 2.0)
		draw_line(tail, tail + d * 12.0 + d.orthogonal() * 8.0, col, 4.0)
		draw_line(tail, tail + d * 12.0 - d.orthogonal() * 8.0, col, 4.0)

	## 2 PLAYERS: two bows facing each other, red and blue, an arrow nocked on each.
	func _door_two(s: Vector2) -> void:
		var r := minf(s.y * 0.38, s.x * 0.3)
		for side in [-1.0, 1.0]:
			var c := Vector2(s.x * 0.5 + side * s.x * 0.2, s.y * 0.5)
			var col: Color = RED if side < 0 else BLUE
			var pts := PackedVector2Array()
			for i in 11:
				var a := lerpf(-1.05, 1.05, i / 10.0)
				pts.append(c + Vector2(-side * cos(a) * r * 0.45, sin(a) * r))
			draw_polyline(pts, Color("3a2012"), 12.0)
			draw_polyline(pts, col, 5.0)
			var pull := 0.22 * _ease(t / 0.6)
			var nock := c + Vector2(side * r * pull, 0)
			draw_line(pts[0], nock, Color(1, 1, 1, 0.9), 2.5)
			draw_line(pts[10], nock, Color(1, 1, 1, 0.9), 2.5)
			var tip := nock - Vector2(side * r * 0.95, 0)
			draw_line(nock, tip, Color("f2d08a"), 5.0)
			draw_colored_polygon(PackedVector2Array([tip - Vector2(side * 14.0, 0), tip + Vector2(0, -8), tip + Vector2(0, 8)]), Color("d8dde4"))
			draw_line(nock, nock - Vector2(side * 14.0, 9), col, 4.0)
			draw_line(nock, nock - Vector2(side * 14.0, -9), col, 4.0)

	## BINGO: a 3 x 3 card of scores; three marks fill a diagonal one after another.
	func _door_bingo(s: Vector2) -> void:
		var cs := minf(s.x, s.y) * 0.26
		var o := Vector2(s.x * 0.5, s.y * 0.5) - Vector2(cs, cs) * 1.5
		var nums := [7, 3, 10, 5, 9, 2, 8, 4, 6]
		var f := ThemeDB.fallback_font
		for i in 9:
			var rr := Rect2(o + Vector2(i % 3, i / 3) * cs, Vector2(cs - 4.0, cs - 4.0))
			var mark_i := [0, 4, 8].find(i)
			var on := mark_i >= 0 and t > 0.25 + mark_i * 0.3
			draw_rect(rr, ACCENT if on else Color(0.1, 0.13, 0.2, 0.9))
			draw_rect(rr, Color(1, 1, 1, 0.25), false, 1.5)
			draw_string(f, rr.position + Vector2(0, cs * 0.68), str(nums[i]), HORIZONTAL_ALIGNMENT_CENTER, rr.size.x, int(cs * 0.48), Color("1a1206") if on else Color.WHITE)

	## RUSH: a stopwatch, its hand sweeping round.
	func _door_rush(s: Vector2) -> void:
		var c := Vector2(s.x * 0.5, s.y * 0.53)
		var r := minf(s.x, s.y) * 0.38
		draw_rect(Rect2(c.x - r * 0.14, c.y - r * 1.22, r * 0.28, r * 0.2), Color(0.85, 0.85, 0.9))
		draw_circle(c, r, Color(0.92, 0.94, 0.98))
		draw_circle(c, r * 0.86, Color(0.08, 0.1, 0.16))
		var ticks := PackedVector2Array()
		for i in 12:
			var a := i * TAU / 12.0
			ticks.append(c + Vector2(cos(a), sin(a)) * r * 0.72)
			ticks.append(c + Vector2(cos(a), sin(a)) * r * 0.82)
		draw_multiline(ticks, Color(1, 1, 1, 0.6), 2.0)
		var a2 := -PI / 2.0 + (_tt() * 1.3 if not reduced else 1.2)
		draw_line(c, c + Vector2(cos(a2), sin(a2)) * r * 0.7, Color("ff6a5c"), 4.0)
		draw_circle(c, r * 0.08, ACCENT)

	## LEVEL: your crosshair on the target: big and calm on Easy, smaller and swaying on Normal, a
	## shaking dot on Hard (the game's CROSS_SIZE and SWAY_K).
	func _door_level(s: Vector2, lv: int) -> void:
		var c := Vector2(s.x * 0.5, s.y * 0.46)
		var r := minf(s.x * 0.42, s.y * 0.36)
		_rings(c, r)
		var sway: float = [0.04, 0.09, 0.16][lv] * r
		var sp: float = [0.8, 1.05, 1.3][lv]
		var p := c + (Vector2(sin(_tt() * 1.9 * sp), cos(_tt() * 2.6 * sp + 1.0)) * sway if not reduced else Vector2.ZERO)
		var col := Color("1a1a1a")
		var cs: float = [1.9, 1.0, 0.0][lv] * r / 60.0 * 1.6
		if cs <= 0.0:
			draw_circle(p, 7.0, Color(0, 0, 0, 0.6))
			draw_circle(p, 4.5, RED)
		else:
			draw_arc(p, 11.0 * cs, 0.0, TAU, 24, col, 2.5)
			var lines := PackedVector2Array()
			for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				lines.append(p + d * 6.0 * cs)
				lines.append(p + d * 20.0 * cs)
			draw_multiline(lines, col, 3.0)
		# Pips under the target: how hard (1-3).
		for i in lv + 1:
			var px := s.x * 0.5 + (i - lv * 0.5) * 24.0
			draw_circle(Vector2(px, s.y * 0.92), 7.0, [Color("22ee77"), ACCENT, Color("ff4a6a")][lv])
