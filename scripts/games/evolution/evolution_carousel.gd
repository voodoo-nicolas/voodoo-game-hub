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
		play_sub.position = Vector2(20.0, ph - 40.0)
		play_sub.size = Vector2(cw - 40.0, 30.0)
		# the context line sits under the word, so the word moves up a little when there is one
		for st in ["normal", "hover", "pressed", "focus"]:
			var sb: StyleBoxFlat = play_btn.get_theme_stylebox(st)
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
				var sh := clampf((s.y - top - 12.0 - 3.0 * 38.0) / 3.0 - 8.0, 64.0, 104.0)
				for sw_row in swatches.get_children():
					if sw_row is HBoxContainer:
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

	func _ready() -> void:
		look = g.menu_look() if g != null and g.has_method("menu_look") else {}
		visibility_changed.connect(_reset)

	func _reset() -> void:
		t = 0.0

	func _process(delta: float) -> void:
		if is_visible_in_tree():
			t += delta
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

	func reload() -> void:
		look = g.menu_look() if g != null and g.has_method("menu_look") else {}

	func _process(delta: float) -> void:
		if is_visible_in_tree():
			t += delta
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
