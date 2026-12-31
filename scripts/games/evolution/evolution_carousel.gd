extends RefCounted

## Evolution's menus on the carousel standard (menu-redesign skill, FLAGSHIP tier: games/evolution/MENU_MAP.md).
## Built on the shared base menu_carousel.gd; the first sideways (landscape) game on it, so every screen has its
## own layout in layout_extra().
##   LANDING     your creature in the pond (as it is in your saved run), PLAY / RESUME "Size 6 · Predator",
##               NEW RUN, CREATURE, 🏆 ⚙, ← hub
##   DIFFICULTY  four doors: Easy / Normal / Hard / Hardcore (one tap starts the run; the last one has a green word)
##   CREATURE    your three colours, with the creature drawn live
## Records, Options, How to Play and Pause are the kit's cards in the game's colours.
## Thread: your own creature, in your colours. It swims in on every slide and sits on the kit's cards.
## Every picture is drawn in code with the game's own art (evolution_art.gd).

const Base = preload("res://scripts/games/evolution/menu_carousel.gd")
const Art = preload("res://scripts/games/evolution/evolution_art.gd")
const Data = preload("res://scripts/games/evolution/evolution_data.gd")
const TreeView = preload("res://scripts/games/evolution/evolution_tree_view.gd")
const ACCENT := Color("29e6ff")
const WARN := Color("ffb37a")

static func build(kit, home: Control) -> Control:
	var m := Menu.new(kit)
	home.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return m

static func options(_kit, _body: VBoxContainer) -> void:
	pass

static func card_look(overlay: Control, title_lbl: Label, nav: Button, color: Color = ACCENT) -> void:
	Base.card_look(overlay, title_lbl, nav, color)

## Sideways there is little height: PAUSED at the base's 96 ran under the corner icons and, at text size 1.4, the
## kit's 190-tall RESUME pushed Options / Home off the screen. Smaller title, lower RESUME.
static func pause_look(title_lbl: Label, color: Color = ACCENT) -> void:
	Base.pause_look(title_lbl, color)
	title_lbl.add_theme_font_size_override("font_size", 60)
	title_lbl.custom_minimum_size.y = 104.0       # RESUME then starts under the corner icons, not beside them
	title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_lbl.tree_entered.connect(_fit_pause.bind(title_lbl), CONNECT_ONE_SHOT | CONNECT_DEFERRED)

static func _fit_pause(title_lbl: Label) -> void:
	var box := title_lbl.get_parent()
	if box == null:
		return
	for c in box.get_children():
		if c is Button and c.custom_minimum_size.y > 150.0:
			c.custom_minimum_size.y = 124.0


class Menu extends Base:
	var play_btn: Button
	var play_sub: Label
	var new_btn: Button
	var heroes := {}
	var doors := {}
	var warn: Label
	var preview: Control
	var swatches: Control
	var tank_btn: Button       # MY FISHTANK: on the Landing once a creature of yours has reached size 10
	var tank_art: Control

	static func ease_out(x: float) -> float:
		x = clampf(x, 0.0, 1.0)
		return 1.0 - pow(1.0 - x, 3.0)

	func accent() -> Color:
		return ACCENT

	func thread_art() -> Control:
		return Creature.new(g)

	func build_screens() -> void:
		# LANDING
		var land := add_screen("landing", "landing", _hero("landing"))
		_bare(corner(land, "←", kit._on_hub_pressed), accent())      # §19f: only PLAY keeps a box on the Landing
		title(land, kit.tr("Evolution").to_upper())
		play_btn = go_button("PLAY", _on_play, 132)
		land.add_child(play_btn)
		play_sub = kit.label("", 22, Color(0.02, 0.1, 0.05, 0.85), false, true)
		play_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		play_sub.clip_text = true
		play_btn.add_child(play_sub)
		new_btn = pill(kit.tr("New run").to_upper(), accent(), 30, 96, false)
		new_btn.name = "NewRun"
		kit.role(new_btn, "primary")
		new_btn.pressed.connect(kit.go_screen.bind("difficulty"))
		land.add_child(new_btn)
		var cre := pill(kit.tr("Creature").to_upper(), accent(), 30, 96, false)
		cre.name = "Creature"
		kit.role(cre, "primary")
		cre.pressed.connect(kit.go_screen.bind("creature"))
		land.add_child(cre)
		var rec := icon("🏆", kit.show_records)
		rec.name = "Records"
		land.add_child(rec)
		var opt := icon("⚙", kit._show_options)
		opt.name = "Options"
		land.add_child(opt)
		for b in [new_btn, cre, rec, opt]:
			_bare(b, accent())
		# MY FISHTANK (owner 2026-12-19): a small drawn tank with its name, bottom left in the pond. Not a third
		# button in the column (STANDARDS §3: PLAY + 2), and no box (§19f).
		tank_btn = Button.new()
		tank_btn.name = "Tank"
		tank_btn.text = kit.tr("My fishtank").to_upper()
		tank_btn.focus_mode = Control.FOCUS_NONE
		tank_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tank_btn.add_theme_font_size_override("font_size", 26)
		tank_btn.visible = false
		kit.role(tank_btn, "nav")
		tank_btn.pressed.connect(kit.go_screen.bind("tank"))
		tank_btn.draw.connect(_draw_tank_icon)
		land.add_child(tank_btn)
		_bare(tank_btn, accent())
		for st in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
			var tsb := StyleBoxEmpty.new()
			tsb.content_margin_left = 104.0
			tank_btn.add_theme_stylebox_override(st, tsb)
		# DIFFICULTY: one decision, four doors; a tap starts the run.
		var ds := add_screen("difficulty", "setup", _hero("difficulty"))
		_bare(corner(ds, "←", kit.back_screen), accent())
		title(ds, kit.tr("Difficulty").to_upper())
		var row := door_row(ds)
		for d in [["easy", "Easy"], ["normal", "Normal"], ["hard", "Hard"], ["hardcore", "Hardcore"]]:
			doors[d[0]] = door(row, kit.tr(d[1]).to_upper(), DoorArt.new(d[0], g), _start.bind(d[0]))
		warn = kit.label(kit.tr("This replaces your saved run"), 24, WARN, false, true)
		warn.name = "Warn"
		warn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		warn.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		warn.add_theme_constant_override("outline_size", 8)
		ds.add_child(warn)
		# CREATURE: your colours.
		var cs := add_screen("creature", "options", _hero("creature"), false)      # the big creature is the thread here
		_bare(corner(cs, "←", kit.back_screen), accent())
		title(cs, kit.tr("Creature").to_upper())
		if g.has_method("make_preview"):
			preview = g.make_preview()
			preview.name = "Preview"
			cs.add_child(preview)
			swatches = g.make_swatches()
			swatches.name = "Swatches"
			cs.add_child(swatches)
		# TANK: nothing but the tank; every creature of yours that reached size 10 swims in it.
		tank_art = Tank.new(g)
		heroes["tank"] = tank_art
		add_child(tank_art)
		move_child(tank_art, 0)
		tank_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tank_art.visible = false
		var ts := add_screen("tank", "options", tank_art, false)
		tank_art.screen = ts
		_bare(corner(ts, "←", kit.back_screen), accent())
		title(ts, kit.tr("My fishtank").to_upper())

	func _hero(id: String) -> Control:
		var h := Scene.new(id, g)
		heroes[id] = h
		add_child(h)
		move_child(h, 0)
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		h.visible = id == "landing"
		return h

	func on_screen(id: String) -> void:
		super(id)
		if id == "":
			id = "landing"
		for k in heroes:
			(heroes[k] as Control).visible = k == id
		if id == "landing":
			_refresh_landing()
		elif id == "difficulty":
			var last := "hardcore" if bool(g.prefs.hardcore) else str(g.prefs.diff)
			for k in doors:
				# mark(doors[k], k == last and bool(g.prefs.picked))      # was: a green ring on the last one (a box, §19f)
				_bare_door(doors[k], k == last and bool(g.prefs.picked))
			warn.visible = _has_save()
			fit_row(doors["easy"].get_parent())
		elif id == "creature":
			if g != null and g.has_method("_fill_finishes"):
				g._fill_finishes()
			_layout()
			_layout.call_deferred()      # again once the rare looks row knows how many lines it takes
		elif id == "tank":
			(tank_art as Tank).reload()

	func set_active(on: bool) -> void:
		if on:
			on_screen("landing")

	func refresh() -> void:
		if play_btn != null:
			_refresh_landing()

	func _has_save() -> bool:
		return FileAccess.file_exists(str(kit.cfg.get("save_path", "")))

	## PLAY: RESUME with your size while a run is saved; else the last difficulty; the very first time, the doors.
	func _refresh_landing() -> void:
		var saved := _has_save()
		play_btn.text = kit.tr("Resume").to_upper() if saved else kit.tr("PLAY")
		play_sub.text = str(kit.cfg.resume_text.call()) if saved else ""
		play_sub.visible = play_sub.text != ""
		new_btn.text = (kit.tr("New run") if saved else kit.tr("Difficulty")).to_upper()
		tank_btn.visible = g != null and g.has_method("tank_fish") and not g.tank_fish().is_empty()
		(heroes["landing"] as Scene).reload()
		_layout()

	func _on_play() -> void:
		if _has_save():
			kit._on_resume()
		elif bool(g.prefs.picked) and not kit._last_mode().is_empty():
			kit._on_quick()
		else:
			kit.go_screen("difficulty")

	func _start(key: String) -> void:
		for m in kit._solo + kit._multi:
			if str(m.get("key", "")) == key:
				kit.start_mode(m)
				return

	## The little tank beside MY FISHTANK: glass, water, a lit hood and two of your creatures as dots.
	func _draw_tank_icon() -> void:
		var h := tank_btn.size.y
		var r := Rect2(10.0, h / 2.0 - 26.0, 80.0, 52.0)
		tank_btn.draw_rect(Rect2(r.position + Vector2(6, -7), Vector2(r.size.x - 12.0, 7.0)), Color("121a2c"))
		tank_btn.draw_rect(r, Color(0.1, 0.45, 0.75, 0.75))
		tank_btn.draw_rect(Rect2(r.position, Vector2(r.size.x, 4.0)), Color("9fe8ff"))
		tank_btn.draw_rect(Rect2(r.position + Vector2(0, r.size.y - 9.0), Vector2(r.size.x, 9.0)), Color("8a7450"))
		var col: Color = g.color if g != null else ACCENT
		Art.disc(tank_btn, r.position + Vector2(26, 22), 8.0, col)
		Art.disc(tank_btn, r.position + Vector2(56, 32), 6.0, Color("ffd23f"))
		for x in [r.position.x, r.end.x - 2.0]:
			tank_btn.draw_rect(Rect2(x, r.position.y, 2.0, r.size.y), Color(1, 1, 1, 0.5))

	## STANDARDS §19f (box budget): a button as a bare glowing word, no box in any state.
	func _bare(b: Button, col: Color) -> void:
		for st in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		for k in ["font_color", "font_focus_color", "font_pressed_color"]:
			b.add_theme_color_override(k, col.lerp(Color.WHITE, 0.3))
		b.add_theme_color_override("font_hover_color", Color.WHITE)
		b.add_theme_color_override("font_outline_color", Color(col, 0.5))
		b.add_theme_constant_override("outline_size", 14)

	## A difficulty door with no frame: its picture and its word over the water; the last one played has a green word.
	func _bare_door(b: Button, picked: bool) -> void:
		for st in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		var w: Label = b.get_node_or_null("Word")
		if w:
			w.add_theme_color_override("font_color", GO if picked else Color.WHITE)

	# ---------- sideways layout ----------

	func layout_extra(s: Vector2) -> void:
		var pad := 24.0
		var wide: bool = s.x > s.y * 1.15
		# LANDING: the title over the pond on the left, the buttons in a column on the right.
		var land: Control = screens["landing"]
		var cw := clampf(s.x * 0.34, 300.0, 470.0) if wide else minf(s.x - pad * 2.0, 620.0)
		var cx := s.x - cw - maxf(pad, s.x * 0.05) if wide else (s.x - cw) / 2.0
		var kw: Label = land.get_node("Keyword")
		if wide:
			kw.position = Vector2(pad + 108.0, 26.0)
			kw.size = Vector2(cx - kw.position.x - 20.0, s.y * 0.2)
			kw.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			fit(kw, int(clampf(s.y * 0.15, 48.0, 120.0)), kw.size.x)
		var ph := clampf(s.y * 0.2, 104.0, 140.0)
		var y := s.y * 0.25 if wide else s.y * 0.5
		y = minf(y, s.y - (ph + 14.0 + 96.0 + 14.0 + 96.0) - 14.0)
		play_btn.custom_minimum_size.y = ph       # else its own 132 keeps it taller than the room at text size 1.4
		play_btn.size = Vector2(cw, ph)
		play_btn.position = Vector2(cx, y)
		play_sub.position = Vector2(ph, ph - 42.0)   # under the word, right of the cell's nucleus
		play_sub.size = Vector2(cw - ph * 1.45, 30.0)
		# the context line sits under the word, so the word moves up a little when there is one
		for st in ["normal", "hover", "pressed", "focus"]:
			var sb: StyleBox = play_btn.get_theme_stylebox(st)   # (the PLAY look, §9.8a, has no flat box)
			sb.content_margin_bottom = 30.0 if play_sub.visible else 0.0
		y += ph + 14.0
		var half := (cw - 14.0) / 2.0
		new_btn.size = Vector2(half, 96)
		new_btn.position = Vector2(cx, y)
		fit(new_btn, 30, half - 40.0)
		var cre: Button = land.get_node("Creature")
		cre.size = Vector2(half, 96)
		cre.position = Vector2(cx + half + 14.0, y)
		fit(cre, 30, half - 40.0)
		y += 96.0 + 14.0
		var rec: Control = land.get_node("Records")
		var opt: Control = land.get_node("Options")
		rec.position = Vector2(cx + cw / 2.0 - 96.0 - 10.0, y)
		opt.position = Vector2(cx + cw / 2.0 + 10.0, y)
		# MY FISHTANK: bottom left in the pond (a narrow window: under the icons)
		var tw := minf(380.0, (cx - pad * 2.0) if wide else cw)
		tank_btn.size = Vector2(tw, 96.0)
		tank_btn.position = Vector2(pad, s.y - 96.0 - 14.0) if wide else Vector2((s.x - tw) / 2.0, minf(y + 96.0 + 10.0, s.y - 110.0))
		fit(tank_btn, 26, tw - 116.0)
		# sideways, the thread swims in the top right corner (under the title it sat on the doors)
		if wide:
			for id in screens:
				var th: Control = screens[id].get_node_or_null("Thread")
				if th != null:
					th.position = Vector2(s.x * 0.8, 20.0)
					th.size = Vector2(s.x * 0.18, minf(s.y * 0.2, 130.0))
		# DIFFICULTY: the four doors across the screen.
		var ds: Control = screens["difficulty"]
		var row: Control = ds.get_node("Doors")
		var rw := minf(s.x - pad * 2.0, 1180.0)
		var dh := s.y * (0.42 if wide else 0.3)
		for b in row.get_children():
			b.custom_minimum_size.y = dh
		row.size = Vector2(rw, dh)
		row.position = Vector2((s.x - rw) / 2.0, s.y * (0.34 if wide else 0.3))
		warn.size = Vector2(rw, 40.0)
		warn.position = Vector2((s.x - rw) / 2.0, minf(row.position.y + maxf(dh, row.size.y) + 14.0, s.y - 52.0))
		fit(warn, 24, rw)
		# CREATURE: the creature on the left, its colours on the right.
		if preview != null:
			var top := s.y * 0.26
			if wide:
				preview.position = Vector2(0.0, top)
				preview.size = Vector2(s.x * 0.3, s.y - top)
				swatches.position = Vector2(s.x * 0.3, top)
				swatches.size = Vector2(s.x * 0.7 - maxf(pad, s.x * 0.02), s.y - top - 12.0)
				# three rows must fit under the title at every text size (a swatch stays 48 dp or more)
				var fin: Node = swatches.get_node_or_null("Finishes")      # the rare looks row, once you have one
				var fin_h := maxf(60.0, (fin as Control).size.y + 8.0) if fin != null and (fin as Control).visible else 0.0
				var sh := clampf((s.y - top - 12.0 - 3.0 * 38.0 - fin_h) / 3.0 - 8.0, 64.0 if fin_h == 0.0 else 44.0, 104.0)
				for sw_row in swatches.get_children():
					if sw_row is HBoxContainer and sw_row.name != "Finishes":
						for sw in sw_row.get_children():
							sw.custom_minimum_size.y = sh
			else:
				preview.position = Vector2(0.0, top)
				preview.size = Vector2(s.x, s.y * 0.22)
				swatches.position = Vector2(pad, top + s.y * 0.23)
				swatches.size = Vector2(s.x - pad * 2.0, s.y * 0.5)


## The player's creature, in their colours and (when a run is saved) with what it has evolved. Small: the thread on
## every slide and on the kit's cards. It swims in from the left each time it appears.
class Creature extends Control:
	var g
	var t := 0.0
	var look := {}

	func _init(game) -> void:
		g = game
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	var _stamp := -1

	func _ready() -> void:
		look = g.menu_look() if g != null and g.has_method("menu_look") else {}
		_stamp = int(g.get("look_stamp")) if g != null and g.get("look_stamp") != null else -1
		visibility_changed.connect(_reset)

	func _reset() -> void:
		t = 0.0

	func _process(delta: float) -> void:
		if is_visible_in_tree():
			t += delta
			# the run was saved since (Home / pause): show the creature as it is now (owner 2026-12-19: the Landing
			# showed the round starting blob for a size-10 creature)
			if g != null and g.get("look_stamp") != null and int(g.look_stamp) != _stamp:
				_stamp = int(g.look_stamp)
				look = g.menu_look()
			queue_redraw()

	func _draw() -> void:
		if g == null or size.x < 4.0:
			return
		var k := Menu.ease_out(t / 0.7)
		var r := minf(size.y * 0.3, size.x * 0.12)
		var c := Vector2(lerpf(-r * 3.0, size.x * 0.5, k), size.y * 0.5 + sin(t * 1.6) * r * 0.12)
		Art.draw_player(self, c, r, g.color, 0.0, t, look)


## The hero behind each slide: the pond, seen from three places. kind: landing (bright shallows, your creature and
## a shoal it is after), difficulty (deep water, something big passing), creature (a calm spot of light).
class Scene extends Control:
	var kind := ""
	var g
	var t := 0.0
	var look := {}
	var _specks: Array = []

	func _init(k: String, game) -> void:
		kind = k
		g = game
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 77 + kind.length()
		for i in 46:
			_specks.append([rng.randf(), rng.randf(), rng.randf_range(0.5, 1.6), rng.randf() * TAU])
		reload()
		visibility_changed.connect(_reset)

	func _reset() -> void:
		t = 0.0
		reload()

	var _stamp := -1

	func reload() -> void:
		look = g.menu_look() if g != null and g.has_method("menu_look") else {}
		_stamp = int(g.look_stamp) if g != null and g.get("look_stamp") != null else -1

	func _process(delta: float) -> void:
		if is_visible_in_tree():
			t += delta
			if g != null and g.get("look_stamp") != null and int(g.look_stamp) != _stamp:
				reload()      # the run was saved since: show the creature as it is now (2026-12-19)
			queue_redraw()

	func _water(s: Vector2, top: Color, bot: Color) -> void:
		var n := 14
		for i in n:
			draw_rect(Rect2(0.0, s.y * float(i) / n, s.x, s.y / n + 1.0), top.lerp(bot, float(i) / (n - 1)))

	## Slanted shafts of light from the surface, slowly swaying.
	func _shafts(s: Vector2, a: float) -> void:
		for i in 5:
			var x := s.x * (0.08 + 0.21 * i) + sin(t * 0.25 + i * 1.9) * s.x * 0.03
			var w := s.x * (0.035 + 0.02 * ((i * 7) % 3))
			var lean := s.y * 0.38
			var c0 := Color(0.6, 0.95, 1.0, a * (0.7 + 0.3 * sin(t * 0.6 + i)))
			var c1 := Color(c0, 0.0)
			draw_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + w, 0), Vector2(x + w * 2.2 - lean, s.y * 0.92), Vector2(x - w * 1.2 - lean, s.y * 0.92)]),
				PackedColorArray([c0, c0, c1, c1]))

	func _drift(s: Vector2, a: float) -> void:
		for p in _specks:
			var x := fposmod(float(p[0]) * s.x + t * 9.0 * float(p[2]), s.x)
			var y := fposmod(float(p[1]) * s.y - t * 5.0 * float(p[2]) + sin(t * 0.7 + float(p[3])) * 8.0, s.y)
			Art.disc(self, Vector2(x, y), 2.2 * float(p[2]), Color(0.75, 0.95, 1.0, a * (0.5 + 0.5 * sin(t * 1.3 + float(p[3])))))

	func _animal(id: String, c: Vector2, r: float, heading: float, dark: float, sd: float) -> void:
		var sp: Dictionary = Data.species_of(id).duplicate()
		if dark > 0.0:
			sp["col"] = (sp.col as Color).lerp(Color(0.02, 0.07, 0.12), dark)
		Art.draw_creature(self, c, r, sp, heading, t, sd, false, 6, dark < 0.5)

	func _draw() -> void:
		var s := size
		if s.x < 8.0 or g == null:
			return
		var wide: bool = s.x > s.y * 1.15
		var k := Menu.ease_out(t / 0.9)
		match kind:
			"landing":
				_water(s, Color("0f5a7c"), Color("020a14"))
				_shafts(s, 0.09)
				# far away, something big and dark
				_animal("shark", Vector2(s.x * 0.8, s.y * 0.2) if not wide else Vector2(s.x * 0.44 - sin(t * 0.2) * s.x * 0.03, s.y * 0.9), s.y * 0.15, PI, 0.88, 3.0)
				_drift(s, 0.35)
				var r := minf(s.y * 0.125, s.x * 0.09)
				var home := Vector2(s.x * 0.24, s.y * 0.6) if wide else Vector2(s.x * 0.36, s.y * 0.3)
				var c := Vector2(lerpf(-r * 4.0, home.x, k), home.y + sin(t * 1.3) * r * 0.1)
				# the shoal it is after, just ahead
				for i in 5:
					var off := Vector2(r * (3.4 + 0.9 * (i % 3)), r * (-0.9 + 0.62 * i - 0.5)) + Vector2(sin(t * 1.7 + i) * 5.0, cos(t * 1.4 + i * 2.0) * 5.0)
					_animal("guppy" if i % 2 == 0 else "fry", home + off + Vector2((1.0 - k) * r * 2.0, 0.0), r * 0.3, 0.0, 0.0, float(i) + 2.0)
				# food specks between them
				for i in 4:
					var fp := home + Vector2(r * (1.7 + 0.35 * i), r * (0.5 - 0.3 * i))
					var fc: Color = [Color("ffd23f"), Color("ff9f43"), Color("c77dff")][i % 3]
					Art.disc(self, fp, 9.0 + 2.0 * sin(t * 3.0 + i), Color(fc, 0.18))
					Art.disc(self, fp, 4.0, fc)
				Art.disc(self, c, r * 2.6, Color(g.color, 0.06))
				Art.draw_player(self, c, r, g.color, 0.0, t, look)
			"difficulty":
				_water(s, Color("072a44"), Color("01040a"))
				_shafts(s, 0.04)
				_drift(s, 0.22)
				# the thing that hunts you passes under the doors
				_animal("greatwhite", Vector2(lerpf(s.x * 1.2, s.x * 0.7, k) - sin(t * 0.2) * s.x * 0.03, s.y * 0.97), s.y * 0.17, PI, 0.88, 5.0)
			_:
				_water(s, Color("0a3a58"), Color("020812"))
				_drift(s, 0.25)
				var at := Vector2(s.x * 0.2, s.y * 0.63) if wide else Vector2(s.x * 0.5, s.y * 0.37)
				var gr := minf(s.x, s.y) * (0.34 + 0.01 * sin(t * 1.2))
				Art.disc(self, at, gr * 1.5, Color(g.color, 0.05))
				Art.disc(self, at, gr, Color(0.7, 0.95, 1.0, 0.06))


## A DIFFICULTY door's picture: you (small, in your colours) and what is after you. Easy: one small hunter far off.
## Normal: two. Hard: three, closer and bigger. Hardcore: the same three and one single heart (one life).
class DoorArt extends Control:
	var kind := ""
	var g
	var t := 0.0

	func _init(k: String, game) -> void:
		kind = k
		g = game
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true

	func _ready() -> void:
		visibility_changed.connect(_reset)

	func _reset() -> void:
		t = 0.0

	func _process(delta: float) -> void:
		if is_visible_in_tree():
			t += delta
			queue_redraw()

	func _heart(c: Vector2, r: float, col: Color) -> void:
		Art.disc(self, c + Vector2(-r * 0.5, -r * 0.3), r * 0.56, col)
		Art.disc(self, c + Vector2(r * 0.5, -r * 0.3), r * 0.56, col)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 1.02, -r * 0.08), c + Vector2(r * 1.02, -r * 0.08), c + Vector2(0.0, r * 1.05)]), col)

	func _draw() -> void:
		var s := size
		if s.x < 8.0 or g == null:
			return
		var n: int = {"easy": 1, "normal": 2, "hard": 3, "hardcore": 3}.get(kind, 1)
		var k := Menu.ease_out(t / 0.6)
		var r := minf(s.y * 0.15, s.x * 0.085)
		var me := Vector2(s.x * 0.2, s.y * 0.6 + sin(t * 1.5) * 2.0)
		Art.draw_player(self, me, r, g.color, PI, t, {"move_rank": 2, "sight_rank": 2, "owned": {}, "speed": 0.4, "col2": g.color2, "col3": g.color3, "voodoo": false})
		var hunter: Dictionary = Data.species_of("perch" if n < 3 else "barracuda")
		for i in n:
			var hr := r * (0.62 + 0.1 * n)
			var hx := lerpf(s.x * 1.4, s.x * (0.72 - 0.05 * n) + (i % 2) * hr * 0.9, k)
			var hy := s.y * (0.58 + (float(i) - float(n - 1) / 2.0) * 0.27) + sin(t * 1.2 + i * 2.0) * 3.0
			Art.draw_creature(self, Vector2(hx, hy), hr, hunter, PI, t, float(i) + 1.0, false, 6, true)
		if kind == "hardcore":
			_heart(Vector2(s.x * 0.2, s.y * 0.16), r * 0.42 * (1.0 + 0.08 * sin(t * 4.0)), Color("ff4f6a"))
		elif kind != "":
			# hearts that come back: easy / normal / hard revive you
			for i in 3:
				_heart(Vector2(s.x * 0.2 + (i - 1) * r * 0.7, s.y * 0.16), r * 0.26, Color("ff4f6a", 0.85))


## MY FISHTANK (owner 2026-12-19): a fish tank on a shelf, drawn in code; every creature of yours that reached size 10
## swims in it, as it looked then, sized so they all fit. Cheap draws only (rects, lines, the disc texture).
class Tank extends Control:
	const PEBBLES := [Color("c9b28a"), Color("8d8f96"), Color("e6d9b8"), Color("7a5a3c"), Color("6f8496"), Color("d49a5a")]
	var g
	var t := 0.0
	var fish: Array = []      # {d (its tank entry), look, col, pos (0..1 in the water), to, head}
	var empty: Label
	var screen: Control       # the carousel's "tank" screen: its ← and title hide while a DNA tree is open
	var sel := -1             # the creature you tapped
	var blip: PanelContainer  # the small card by it: its name, Stats, Evolution tree
	var name_edit: LineEdit
	var card: PanelContainer  # its stats
	var card_title: Label
	var card_text: Label
	var card_text2: Label
	var tree_layer: Control   # its DNA tree, over the whole screen

	func _init(game) -> void:
		g = game
		mouse_filter = Control.MOUSE_FILTER_STOP      # a tap on a creature opens its card

	func _ready() -> void:
		visibility_changed.connect(_close_all)
		empty = Label.new()
		empty.text = tr("Reach size 10 to put your first creature here.")
		empty.add_theme_font_size_override("font_size", 26)
		empty.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
		empty.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
		empty.add_theme_constant_override("outline_size", 6)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(empty)
		_build_ui()
		reload()

	# ---------- a tap on a creature: its name, its stats, its DNA tree ----------

	func _panel_box() -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.03, 0.08, 0.16, 0.95)
		sb.border_color = Color(ACCENT, 0.8)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(14)
		sb.set_content_margin_all(14)
		sb.anti_aliasing = true
		return sb

	## A bare word to tap (STANDARDS §19f: the card is the only box).
	func _word(text: String, cb: Callable) -> Button:
		var b := Button.new()
		b.text = text
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 64)
		b.add_theme_font_size_override("font_size", 24)
		for st in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
			var sb := StyleBoxEmpty.new()
			sb.content_margin_left = 12
			sb.content_margin_right = 12
			b.add_theme_stylebox_override(st, sb)
		for k in ["font_color", "font_focus_color", "font_pressed_color"]:
			b.add_theme_color_override(k, ACCENT.lerp(Color.WHITE, 0.4))
		b.add_theme_color_override("font_hover_color", Color.WHITE)
		b.pressed.connect(cb)
		return b

	func _build_ui() -> void:
		blip = PanelContainer.new()
		blip.add_theme_stylebox_override("panel", _panel_box())
		blip.visible = false
		add_child(blip)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		blip.add_child(v)
		name_edit = LineEdit.new()
		name_edit.placeholder_text = tr("Name")
		name_edit.max_length = 16
		name_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_edit.custom_minimum_size = Vector2(320, 64)
		name_edit.add_theme_font_size_override("font_size", 28)
		for st in ["normal", "focus", "read_only"]:      # a line to write on, not a box
			var ul := StyleBoxFlat.new()
			ul.bg_color = Color(0, 0, 0, 0)
			ul.border_color = Color("ffd479") if st == "focus" else Color(1, 1, 1, 0.5)
			ul.border_width_bottom = 2
			ul.set_content_margin_all(8)
			name_edit.add_theme_stylebox_override(st, ul)
		name_edit.text_submitted.connect(_name_done.unbind(1))
		v.add_child(name_edit)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 8)
		v.add_child(row)
		row.add_child(_word("📊 " + tr("Stats"), _open_stats))
		row.add_child(_word("🧬 " + tr("Evolution tree"), _open_tree))
		card = PanelContainer.new()
		card.add_theme_stylebox_override("panel", _panel_box())
		card.visible = false
		add_child(card)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 8)
		card.add_child(cv)
		card_title = Label.new()
		card_title.add_theme_font_size_override("font_size", 30)
		card_title.add_theme_color_override("font_color", Color("ffd479"))
		card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(card_title)
		var cols := HBoxContainer.new()      # two columns: one tall list ran off a sideways phone
		cols.add_theme_constant_override("separation", 36)
		cv.add_child(cols)
		card_text = Label.new()
		card_text2 = Label.new()
		for l in [card_text, card_text2]:
			l.add_theme_font_size_override("font_size", 22)
			l.custom_minimum_size = Vector2(250, 0)
			cols.add_child(l)
		cv.add_child(_word(tr("Close"), _close_all))

	func _fish_xy(f: Dictionary, tk: Rect2, r: float) -> Vector2:
		var room := Vector2(maxf(tk.size.x - r * 5.0, 10.0), maxf(tk.size.y - _gravel_h(tk) - r * 4.0, 10.0))
		return tk.position + Vector2(r * 2.5, r * 2.0) + (f.pos as Vector2) * room

	func _gui_input(event: InputEvent) -> void:
		# phones send every tap twice (touch + emulated mouse): the mouse one only
		if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			return
		if tree_layer != null:
			return
		if blip.visible or card.visible:
			_close_all()
			accept_event()
			return
		var tk := _tank()
		var r := _fish_r(tk)
		var best := maxf(r * 2.2, 48.0)
		var hit := -1
		for i in fish.size():
			var d: float = _fish_xy(fish[i], tk, r).distance_to(event.position)
			if d < best:
				best = d
				hit = i
		if hit >= 0:
			sel = hit
			name_edit.text = str(fish[hit].d.get("name", ""))
			blip.visible = true
			blip.reset_size()
			_place_blip.call_deferred()
			accept_event()

	## The card sits under the creature (over it when there is no room), always inside the screen.
	func _place_blip() -> void:
		if sel < 0 or sel >= fish.size():
			return
		var tk := _tank()
		var r := _fish_r(tk)
		var p := _fish_xy(fish[sel], tk, r)
		var bs := blip.size
		var y := p.y + r * 2.0 + 8.0
		if y + bs.y > size.y - 8.0:
			y = p.y - r * 2.0 - 8.0 - bs.y
		blip.position = Vector2(clampf(p.x - bs.x / 2.0, 8.0, maxf(size.x - bs.x - 8.0, 8.0)), clampf(y, 8.0, maxf(size.y - bs.y - 8.0, 8.0)))

	func _name_done() -> void:
		if sel >= 0 and sel < fish.size() and g != null and g.has_method("tank_rename"):
			g.tank_rename(sel, name_edit.text)
		name_edit.release_focus()

	func _fish_name(i: int) -> String:
		var n := str(fish[i].d.get("name", ""))
		return n if n != "" else tr("Your creature")

	func _open_stats() -> void:
		_name_done()
		blip.visible = false
		var d: Dictionary = fish[sel].d
		var st: Dictionary = d.get("stats", {}) if typeof(d.get("stats")) == TYPE_DICTIONARY else {}
		var secs := int(st.get("time", 0))
		var plan := str(d.get("plan", ""))
		var lines: Array = [
			tr("Size %d") % Data.LEVELS.size() + ("  ·  " + tr(plan.capitalize()) if plan != "" else ""),
			tr("Difficulty") + ": " + tr(str(st.get("diff", "normal")).capitalize()),
			tr("Score") + ": %d" % int(st.get("score", 0)),
			tr("Time played") + ": %dh %02dm" % [secs / 3600, (secs % 3600) / 60],
			tr("Distance swum") + ": %d m" % int(st.get("dist", 0)),
			tr("Creatures eaten") + ": %d" % int(st.get("eaten", 0)),
			tr("Food eaten") + ": %d" % int(st.get("food", 0)),
			tr("Best streak") + ": %d" % int(st.get("streak", 0)),
			tr("Missions done") + ": %d" % int(st.get("missions", 0)),
			tr("Bosses beaten") + ": %d" % int(st.get("bosses", 0)),
			tr("Times died") + ": %d" % int(st.get("deaths", 0)),
			str(d.get("day", "")),
		]
		card_title.text = _fish_name(sel)
		card_text.text = "\n".join(lines.slice(0, 6))
		card_text2.text = "\n".join(lines.slice(6))
		card.visible = true
		_show_screen_parts(false)      # the title would sit on the card
		card.reset_size()
		_place_card.call_deferred()

	func _place_card() -> void:
		card.position = ((size - card.size) / 2.0).max(Vector2(8, 8))

	func _open_tree() -> void:
		_name_done()
		blip.visible = false
		if g == null or not g.has_method("tank_engine"):
			return
		var f: Dictionary = fish[sel]
		tree_layer = Control.new()
		tree_layer.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(tree_layer)
		tree_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var bg := ColorRect.new()
		bg.color = Color("06101f")
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tree_layer.add_child(bg)
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var tv := TreeView.new()
		tv.engine = g.tank_engine(f.d)
		tv.color = f.col
		tv.col2 = f.look.col2
		tv.col3 = f.look.col3
		tv.voodoo = bool(f.look.voodoo)
		tree_layer.add_child(tv)
		tv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tv.offset_top = 100.0
		var back := _word("‹  " + tr("Back"), _close_all)
		back.add_theme_font_size_override("font_size", 30)
		tree_layer.add_child(back)
		back.position = Vector2(16, 16)
		back.size = Vector2(200, 72)
		var ttl := Label.new()
		ttl.text = _fish_name(sel)
		ttl.add_theme_font_size_override("font_size", 34)
		ttl.add_theme_color_override("font_color", Color("ffd479"))
		ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ttl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ttl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tree_layer.add_child(ttl)
		ttl.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		ttl.offset_left = 230.0
		ttl.offset_right = -230.0
		ttl.offset_top = 16.0
		ttl.offset_bottom = 88.0
		tv.call_deferred("fit")
		_show_screen_parts(false)

	func _show_screen_parts(on: bool) -> void:
		if screen != null:
			for c in screen.get_children():
				c.visible = on

	func _close_all() -> void:
		if blip == null:
			return
		if blip.visible:
			_name_done()
		blip.visible = false
		card.visible = false
		if tree_layer != null:
			tree_layer.queue_free()
			tree_layer = null
		_show_screen_parts(true)
		sel = -1

	func reload() -> void:
		_close_all()
		fish.clear()
		var list: Array = g.tank_fish() if g != null and g.has_method("tank_fish") else []
		var rng := RandomNumberGenerator.new()
		rng.seed = 20261219
		for d in list:
			fish.append({"d": d, "look": g.tank_look(d), "col": g.tank_color(d), "pos": Vector2(rng.randf(), rng.randf()),
				"to": Vector2(rng.randf(), rng.randf()), "head": rng.randf_range(-0.4, 0.4)})
		if empty:
			empty.visible = fish.is_empty()
		queue_redraw()

	## The glass box on the screen, and the water inside it the creatures may use.
	func _tank() -> Rect2:
		var s := size
		var top := maxf(s.y * 0.24, 132.0)
		return Rect2(s.x * 0.04, top, s.x * 0.92, s.y * 0.9 - top)

	func _gravel_h(tk: Rect2) -> float:
		return tk.size.y * 0.13

	func _fish_r(tk: Rect2) -> float:
		var water := tk.size.x * (tk.size.y - _gravel_h(tk))
		return clampf(sqrt(water / float(maxi(fish.size(), 1))) * 0.13, 12.0, tk.size.y * 0.12)

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		t += delta
		var tk := _tank()
		var r := _fish_r(tk)
		var room := Vector2(maxf(tk.size.x - r * 5.0, 10.0), maxf(tk.size.y - _gravel_h(tk) - r * 4.0, 10.0))
		for i in fish.size():
			var f: Dictionary = fish[i]
			if i == sel:      # the one you tapped waits for you
				continue
			var d: Vector2 = (f.to - f.pos) * room
			if d.length() < r * 1.5:
				f.to = Vector2(randf(), randf())
				continue
			f.head = lerp_angle(f.head, d.angle(), minf(delta * 2.2, 1.0))
			var p: Vector2 = f.pos + Vector2.from_angle(f.head) * r * 1.5 * delta / room
			f.pos = Vector2(clampf(p.x, 0.0, 1.0), clampf(p.y, 0.0, 1.0))
		if empty:
			empty.position = tk.position
			empty.size = tk.size
		queue_redraw()

	static func _h(i: int, k: int) -> float:
		return fposmod(sin(float(i) * 12.9898 + float(k) * 78.233) * 43758.5453, 1.0)

	func _draw() -> void:
		var s := size
		if s.x < 4.0:
			return
		var tk := _tank()
		var gh := _gravel_h(tk)
		var floor_y := tk.end.y - gh
		# the room: a dark wall and the wooden shelf the tank stands on
		draw_rect(Rect2(Vector2.ZERO, s), Color("0a0f1e"))
		draw_rect(Rect2(0.0, tk.end.y + 8.0, s.x, s.y - tk.end.y - 8.0), Color("5a3a22"))
		draw_rect(Rect2(0.0, tk.end.y + 8.0, s.x, 5.0), Color("8a5c36"))
		# the hood and its lamp
		draw_rect(Rect2(tk.position.x + tk.size.x * 0.05, tk.position.y - 22.0, tk.size.x * 0.9, 22.0), Color("121a2c"))
		# water: lighter under the lamp, deep blue at the bottom
		var bands := 16
		for i in bands:
			var k := float(i) / float(bands - 1)
			draw_rect(Rect2(tk.position.x, tk.position.y + tk.size.y * float(i) / float(bands), tk.size.x, tk.size.y / float(bands) + 1.0),
				Color("2f9fe0").lerp(Color("0b2f6b"), k))
		for i in 4:      # slanted light from the lamp
			var x0 := tk.position.x + tk.size.x * (0.14 + 0.22 * float(i)) + sin(t * 0.3 + float(i)) * 14.0
			draw_colored_polygon(PackedVector2Array([Vector2(x0, tk.position.y), Vector2(x0 + tk.size.x * 0.07, tk.position.y),
				Vector2(x0 + tk.size.x * 0.02, floor_y), Vector2(x0 - tk.size.x * 0.09, floor_y)]), Color(0.75, 0.95, 1.0, 0.07))
		_plants(tk, floor_y, 0.55, 0)       # the dim ones at the back
		# rocks
		for i in 3:
			var rx: float = tk.position.x + tk.size.x * float([0.16, 0.5, 0.84][i])
			var rr: float = tk.size.y * float([0.13, 0.09, 0.11][i])
			Art.disc(self, Vector2(rx, floor_y + rr * 0.1), rr, Color("4d5560"))
			Art.disc(self, Vector2(rx + rr * 0.9, floor_y + rr * 0.3), rr * 0.7, Color("5d6670"))
			Art.disc(self, Vector2(rx - rr * 0.7, floor_y + rr * 0.35), rr * 0.55, Color("3f4650"))
		# gravel
		draw_rect(Rect2(tk.position.x, floor_y, tk.size.x, gh), Color("6b5a3e"))
		for i in 110:
			var px := tk.position.x + 6.0 + _h(i, 1) * (tk.size.x - 12.0)
			var py := floor_y + 4.0 + _h(i, 2) * (gh - 8.0)
			Art.disc(self, Vector2(px, py), 4.0 + _h(i, 3) * 4.5, PEBBLES[i % PEBBLES.size()])
		_plants(tk, floor_y, 1.0, 1)
		# the creatures
		var r := _fish_r(tk)
		if sel >= 0 and sel < fish.size():
			Art.disc(self, _fish_xy(fish[sel], tk, r), r * 2.3, Color(1.0, 0.83, 0.47, 0.22))
		for i in fish.size():
			var f: Dictionary = fish[i]
			Art.draw_player(self, _fish_xy(f, tk, r), r, f.col, f.head, t + float(i) * 0.7, f.look)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var font := get_theme_default_font()      # the names you gave them
		for i in fish.size():
			var nm := str(fish[i].d.get("name", ""))
			if nm != "" and font != null:
				var np := _fish_xy(fish[i], tk, r) + Vector2(-110.0, r * 1.7 + 16.0)
				draw_string_outline(font, np, nm, HORIZONTAL_ALIGNMENT_CENTER, 220.0, 17, 5, Color(0, 0, 0, 0.7))
				draw_string(font, np, nm, HORIZONTAL_ALIGNMENT_CENTER, 220.0, 17, Color(1, 1, 1, 0.92))
		# bubbles
		for i in 18:
			var bx := tk.position.x + tk.size.x * (0.06 + 0.88 * _h(i, 5)) + sin(t * 1.3 + float(i)) * 5.0
			var up := fposmod(t * (0.07 + 0.08 * _h(i, 6)) + _h(i, 7), 1.0)
			var by := floor_y - up * (floor_y - tk.position.y - 10.0)
			var br := 3.0 + _h(i, 8) * 4.0
			Art.disc(self, Vector2(bx, by), br, Color(0.85, 0.97, 1.0, 0.22))
			Art.disc(self, Vector2(bx - br * 0.3, by - br * 0.3), br * 0.35, Color(1, 1, 1, 0.6))
		# glass: the lamp's line of light, the water line, the edges, a sheen, the base
		draw_rect(Rect2(tk.position.x, tk.position.y, tk.size.x, 5.0), Color("bff2ff"))
		draw_rect(Rect2(tk.position.x, tk.position.y + 16.0, tk.size.x, 2.0), Color(1, 1, 1, 0.28))
		for x in [tk.position.x - 4.0, tk.end.x]:
			draw_rect(Rect2(x, tk.position.y, 4.0, tk.size.y), Color(0.75, 0.92, 1.0, 0.45))
		draw_colored_polygon(PackedVector2Array([Vector2(tk.position.x + tk.size.x * 0.06, tk.position.y + 5.0),
			Vector2(tk.position.x + tk.size.x * 0.13, tk.position.y + 5.0), Vector2(tk.position.x + tk.size.x * 0.05, tk.end.y),
			Vector2(tk.position.x, tk.end.y), Vector2(tk.position.x, tk.position.y + tk.size.y * 0.5)]), Color(1, 1, 1, 0.05))
		draw_rect(Rect2(tk.position.x - 8.0, tk.end.y, tk.size.x + 16.0, 10.0), Color("0e1526"))

	## Water plants swaying: stalks of short lines with leaf dots. `dim` < 1 = the row at the back.
	func _plants(tk: Rect2, floor_y: float, dim: float, row: int) -> void:
		var n := 6 if row == 0 else 7
		for i in n:
			var x := tk.position.x + tk.size.x * (0.05 + 0.9 * (float(i) + (0.5 if row == 0 else 0.15)) / float(n))
			var ht := tk.size.y * (0.28 + 0.3 * _h(i + row * 20, 9)) * (0.8 if row == 1 else 1.0)
			var col := Color("2f9c3a").lerp(Color("7ed957"), _h(i + row * 20, 10))
			col = Color(col.r * dim, col.g * dim, col.b * (dim + (1.0 - dim) * 0.9), 1.0)
			var segs := 9
			var prev := Vector2(x, floor_y + 6.0)
			for k in range(1, segs + 1):
				var u := float(k) / float(segs)
				var p := Vector2(x + sin(t * 0.9 + float(i) * 1.7 + u * 3.0) * u * tk.size.x * 0.012, floor_y + 6.0 - ht * u)
				draw_line(prev, p, col, lerpf(8.0, 3.0, u))
				if k % 2 == 0:
					Art.disc(self, p + Vector2(7.0 if (k / 2) % 2 == 0 else -7.0, 2.0), lerpf(8.0, 4.0, u), col.lightened(0.08))
				prev = p
