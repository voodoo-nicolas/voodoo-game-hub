extends RefCounted

## Chess 3D's menus on the shared base menu_carousel.gd (games/chess_3d/MENU_MAP.md).
## Landing: the game's own board with a battle going on; PLAY / RESUME, MODES, 🏆 ⚙.
## MODES (four doors, two rows): COMPUTER -> LEVEL (three doors, each starts; a chip opens YOUR ARMY) · 2 PLAYERS
## (starts) · ONGOING (a list card) · LEARN -> LESSONS (a list card), DAILY (starts), SHOP (a card);
## a ⏱ chip opens CLOCK (four doors). Thread: a chess piece.

const Base = preload("res://scripts/games/chess_3d/menu_carousel.gd")
const Signs = preload("res://scripts/games/chess_3d/chess_3d_signs.gd")
const ACCENT := Color("e6b04a")
const CREAM := Color("fff3dc")
const LIGHT_LOOK := {"light": Color("ffffff"), "dark": Color("b9c6e6"), "line": Color("16305e")}
const DARK_LOOK := {"light": Color("8c1f2a"), "dark": Color("3b0a10"), "line": Color("ffb0a0")}
## The CLOCK slide's four doors: key -> index in the game's CLOCK_PRESETS (all twelve are in Options).
const CLOCK_DOORS := {"nolimit": 0, "blitz": 4, "rapid": 7, "classic": 10}

static func build(kit, home: Control) -> Control:
	var m := Menu.new(kit)
	home.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return m

static func options(_kit, _body: VBoxContainer) -> void:
	pass

static func thread() -> Control:
	var d := Piece.new()
	d.custom_minimum_size = Vector2(80, 80)
	return d

static func card_look(overlay: Control, title_lbl: Label, nav: Button) -> void:
	Base.card_look(overlay, title_lbl, nav, ACCENT)

static func pause_look(title_lbl: Label) -> void:
	Base.pause_look(title_lbl, ACCENT)

## Chess pieces, drawn: one for a door or the thread, or a small group.
class Piece extends Control:
	var kinds := [2]
	var light := true
	var both := false         # the armies take turns: light, dark, light...
	var look := {}            # empty: the standard blue / red

	func _init(k: Array = [2], l: bool = true) -> void:
		kinds = k
		light = l
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var n := kinds.size()
		var u := minf(size.y, size.x / (0.55 + 0.45 * n))
		if u < 8.0:
			return
		var x := (size.x - u * (0.55 + 0.45 * n)) * 0.5
		for i in n:
			var l: bool = light if not both else i % 2 == 0
			Signs.draw(self, kinds[i], l, Rect2(x + i * u * 0.45 - u * 0.0, (size.y - u) * 0.5, u, u), look if not look.is_empty() else (LIGHT_LOOK if l else DARK_LOOK))

## The LEARN doors' pictures, drawn: a pawn under a star, a calendar leaf, a corner of a board with a coin.
class Emblem extends Control:
	var kind := "lessons"

	func _init(k: String) -> void:
		kind = k
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _star(c: Vector2, r: float, ink: Color) -> void:
		var pts := PackedVector2Array()
		for i in 10:
			var a := -PI / 2.0 + i * PI / 5.0
			pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
		draw_colored_polygon(pts, ink)

	func _draw() -> void:
		var u := minf(size.x, size.y)
		if u < 8.0:
			return
		var o := (size - Vector2(u, u)) * 0.5
		match kind:
			"lessons", "learn":
				Signs.draw(self, 1 if kind == "lessons" else 3, true, Rect2(o + Vector2(u * 0.02, u * 0.12), Vector2(u, u) * 0.88), LIGHT_LOOK)
				_star(o + Vector2(u * 0.76, u * 0.24), u * 0.2, ACCENT)
			"daily":
				var r := Rect2(o + Vector2(u * 0.14, u * 0.16), Vector2(u * 0.72, u * 0.72))
				draw_rect(r, Color("16305e"))
				draw_rect(r.grow(-u * 0.035), CREAM)
				draw_rect(Rect2(r.position, Vector2(r.size.x, u * 0.2)), Color("b3202c"))
				for x in [0.3, 0.7]:
					draw_rect(Rect2(r.position + Vector2(r.size.x * x - u * 0.03, -u * 0.06), Vector2(u * 0.06, u * 0.14)), Color("16305e"))
				_star(r.position + Vector2(r.size.x * 0.5, r.size.y * 0.62), u * 0.2, ACCENT)
			"shop":
				var s := u * 0.36
				var a := o + Vector2(u * 0.1, u * 0.14)
				draw_rect(Rect2(a, Vector2(s, s) * 2.0).grow(u * 0.03), Color("6b4423"))
				for r in 2:
					for c in 2:
						draw_rect(Rect2(a + Vector2(c, r) * s, Vector2(s, s)), Color("b58863") if (r + c) % 2 == 1 else Color("f0d9b5"))
				draw_circle(o + Vector2(u * 0.8, u * 0.78), u * 0.2, Color("8a5a0c"), true, -1.0, true)
				draw_circle(o + Vector2(u * 0.8, u * 0.78), u * 0.165, ACCENT, true, -1.0, true)
				_star(o + Vector2(u * 0.8, u * 0.78), u * 0.11, Color("8a5a0c"))

## A clock face for a CLOCK door: the dark slice is how long a player has. 0 = no limit: an empty face.
class Dial extends Control:
	var part := 0.0

	func _init(p: float) -> void:
		part = p
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := minf(size.x, size.y) * 0.42
		if r < 6.0:
			return
		var mid := size * 0.5
		draw_circle(mid, r + 5.0, Color("0d0b1c"), true, -1.0, true)
		draw_circle(mid, r, CREAM, true, -1.0, true)
		if part > 0.0:
			var pts := PackedVector2Array([mid])
			var steps := maxi(3, int(48.0 * part))
			for i in steps + 1:
				var a := -PI * 0.5 + TAU * part * i / steps
				pts.append(mid + Vector2(cos(a), sin(a)) * r * 0.9)
			draw_colored_polygon(pts, Color("b3202c"))
		draw_line(mid, mid + Vector2(0, -r * 0.8), Color("0d0b1c"), maxf(3.0, r * 0.07), true)
		var a2 := -PI * 0.5 + TAU * maxf(part, 0.125)
		draw_line(mid, mid + Vector2(cos(a2), sin(a2)) * r * 0.6, Color("0d0b1c"), maxf(3.0, r * 0.07), true)
		draw_circle(mid, r * 0.09, Color("0d0b1c"), true, -1.0, true)

## The colours to pick from: a row of round shields, the picked one ringed.
class Swatches extends HBoxContainer:
	var game

	func _init(p_game) -> void:
		game = p_game
		name = "Swatches"
		add_theme_constant_override("separation", 0)
		for i in game.World.Figure.COLORS.size():
			var b := Button.new()
			b.name = "Color" + game.World.Figure.COLORS[i][0]
			b.custom_minimum_size = Vector2(60, 84)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.size_flags_vertical = Control.SIZE_EXPAND_FILL
			for st in ["normal", "hover", "pressed", "focus", "disabled"]:
				b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
			b.draw.connect(_paint.bind(b, i))
			b.pressed.connect(_pick.bind(i))
			for sig in [b.mouse_entered, b.mouse_exited, b.focus_entered, b.focus_exited]:
				sig.connect(b.queue_redraw)
			add_child(b)

	func _pick(i: int) -> void:
		game.pick_color(i)
		for b in get_children():
			b.queue_redraw()

	func _paint(b: Button, i: int) -> void:
		var c: Color = game.World.Figure.COLORS[i][1]
		var mid := b.size * 0.5
		var on: bool = game.color == i
		var r := minf(minf(b.size.x, b.size.y) * 0.5 - 8.0, 38.0) * (1.0 if on else 0.8)
		if on:
			b.draw_circle(mid, r + 6.0, CREAM, true, -1.0, true)
			b.draw_circle(mid, r + 2.0, Color("0d0b1c"), true, -1.0, true)
		elif b.is_hovered() or b.has_focus():
			b.draw_circle(mid, r + 3.0, Color(CREAM, 0.6), true, -1.0, true)
		b.draw_circle(mid, r, c.darkened(0.35), true, -1.0, true)
		b.draw_circle(mid - Vector2(0, r * 0.08), r * 0.9, c, true, -1.0, true)
		b.draw_circle(mid - Vector2(r * 0.25, r * 0.35), r * 0.3, c.lightened(0.25), true, -1.0, true)

## One colour at a time: < shield >. For the YOUR ARMY slide, where two doors and two arrows make its four choices
## (STANDARDS 4.1); all the colours at once are in Options.
class Stepper extends HBoxContainer:
	signal changed
	var game
	var shield: Control

	func _init(p_game) -> void:
		game = p_game
		name = "ColorStepper"
		add_theme_constant_override("separation", 10)
		_arrow("ColorPrev", -1)
		shield = Control.new()
		shield.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shield.custom_minimum_size = Vector2(100, 84)
		shield.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		shield.draw.connect(func():
			var c: Color = game.World.Figure.COLORS[game.color][1]
			var mid := shield.size * 0.5
			var r := minf(shield.size.y * 0.5 - 8.0, 42.0)
			shield.draw_circle(mid, r + 6.0, CREAM, true, -1.0, true)
			shield.draw_circle(mid, r + 2.0, c.darkened(0.35), true, -1.0, true)
			shield.draw_circle(mid - Vector2(0, r * 0.06), r * 0.92, c, true, -1.0, true)
			shield.draw_circle(mid - Vector2(r * 0.25, r * 0.35), r * 0.28, c.lightened(0.25), true, -1.0, true))
		add_child(shield)
		_arrow("ColorNext", 1)

	func _arrow(id: String, way: int) -> void:
		var b := Button.new()
		b.name = id
		b.custom_minimum_size = Vector2(100, 84)
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.draw.connect(func():
			var m := b.size * 0.5
			var ink := ACCENT if b.is_hovered() or b.has_focus() else CREAM
			var pts := PackedVector2Array([m + Vector2(-9 * way, -20), m + Vector2(10 * way, 0), m + Vector2(-9 * way, 20)])
			b.draw_polyline(pts, Color(0, 0, 0, 0.8), 12.0, true)
			b.draw_polyline(pts, ink, 6.0, true))
		for sig in [b.mouse_entered, b.mouse_exited, b.focus_entered, b.focus_exited]:
			sig.connect(b.queue_redraw)
		b.pressed.connect(func():
			game.pick_color(posmod(game.color + way, game.World.Figure.COLORS.size()))
			changed.emit())
		add_child(b)

## The game's 3D picture on the Landing, over the same sky.
class Hero extends Control:
	var game
	var pic: TextureRect

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		add_to_group(game.WAIT_GROUP)      # a first start: the line and the bar stand here until the board is there
		var t := TextureRect.new()
		pic = t
		t.visible = not game._veiled       # a view that was never drawn shows old graphics memory
		t.texture = game.view.get_texture()
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_SCALE
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(t)
		t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		game.paint_sky(self)
		game.draw_wait(self)
		if pic != null and pic.visible == game._veiled:
			pic.set_deferred("visible", not game._veiled)

class BattleSky extends Control:
	var game

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		game.paint_sky(self)

class Menu extends Base:
	var play_btn: Button
	var play_sub: Label
	var modes_btn: Button
	var sets_btn: Button
	var icons: HBoxContainer
	var hero: Hero
	var level_doors: Array = []
	var side_doors: Array = []
	var clock_doors := {}
	var clock_chip: Button
	var army_chip: Button
	var army_king: Piece
	var kings: Array = []
	var stepper: Stepper

	func accent() -> Color:
		return ACCENT

	func thread_art() -> Control:
		return Piece.new([2])

	func build_screens() -> void:
		hero = Hero.new()
		hero.game = g
		hero.name = "Hero"
		var land := add_screen("landing", "landing", hero, false)
		land.add_child(hero)
		hero.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		corner(land, "←", kit._on_hub_pressed)
		title(land, kit.tr("Chess 3D").to_upper())
		play_btn = go_button("PLAY", _on_play, 150)
		play_btn.name = "Play"
		land.add_child(play_btn)
		play_sub = kit.label("", 24, INK, false, true)
		play_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		play_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		play_btn.add_child(play_sub)
		play_sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		play_sub.anchor_right = 0.78       # under the word: the rest is the flag's chequer
		play_sub.offset_top = -44
		play_sub.offset_bottom = -10
		modes_btn = unbox(pill(kit.tr("MODES"), accent(), 40, 100, false))
		modes_btn.name = "Modes"
		kit.role(modes_btn, "primary")
		modes_btn.pressed.connect(kit.go_screen.bind("modes"))
		land.add_child(modes_btn)
		sets_btn = unbox(pill(kit.tr("SETS"), accent(), 40, 100, false))
		sets_btn.name = "Sets"
		kit.role(sets_btn, "primary")
		sets_btn.pressed.connect(_on_sets)
		land.add_child(sets_btn)
		icons = HBoxContainer.new()
		icons.name = "Icons"
		icons.alignment = BoxContainer.ALIGNMENT_CENTER
		icons.add_theme_constant_override("separation", 40)
		icons.add_child(icon("🏆", kit.go_screen.bind("records")))
		icons.add_child(icon("⚙", kit.go_screen.bind("options")))
		land.add_child(icons)

		# MODES: whom to play; the clock chip is for both
		var ms := _slide("modes", kit.tr("MODES"))
		var row := door_row(ms)
		var row2 := door_row(ms)
		row2.name = "Doors2"
		door(row, kit.tr("Computer").to_upper(), Piece.new([4, 2]), kit.go_screen.bind("level")).name = "Computer"
		var pair := Piece.new([6, 6])
		pair.both = true
		door(row, kit.tr("2 Players").to_upper(), pair, _on_two).name = "TwoPlayers"
		var queue := Piece.new([1, 1, 1])
		queue.both = true
		door(row2, kit.tr("Ongoing").to_upper(), queue, _on_ongoing).name = "Ongoing"
		door(row2, kit.tr("Learn").to_upper(), Emblem.new("learn"), kit.go_screen.bind("learn")).name = "Learn"
		clock_chip = _chip(ms, "ClockChip", "clock")
		# LEARN: lessons, today's three boards, and what the points buy
		var ln := _slide("learn", kit.tr("LEARN"))
		row = door_row(ln)
		door(row, kit.tr("Lessons").to_upper(), Emblem.new("lessons"), _on_lessons).name = "Lessons"
		door(row, kit.tr("Daily").to_upper(), Emblem.new("daily"), _on_daily).name = "Daily"
		door(row, kit.tr("Shop").to_upper(), Emblem.new("shop"), _on_shop).name = "Shop"
		# LEVEL: a door starts the game; the chip picks the army first
		var lv := _slide("level", kit.tr("LEVEL"))
		row = door_row(lv)
		var art := [[1], [2, 3], [4, 5, 6]]
		for i in 3:
			level_doors.append(door(row, kit.tr(g.LEVELS[i]).to_upper(), Piece.new(art[i]), _on_level.bind(i)))
			level_doors[i].name = "Level%d" % i
		army_chip = _chip(lv, "ArmyChip", "army")
		army_king = Piece.new([6])
		army_chip.add_child(army_king)
		# CLOCK: four doors in two rows; picking one goes back
		var cs := _slide("clock", kit.tr("CLOCK"))
		var rows := [door_row(cs), door_row(cs)]
		rows[1].name = "Doors2"
		var keys := ["nolimit", "blitz", "rapid", "classic"]
		var names := ["No limit", "Blitz", "Rapid", "Classical"]
		var parts := [0.0, 0.1, 0.34, 1.0]
		for i in 4:
			clock_doors[keys[i]] = door(rows[i / 2], kit.tr(names[i]).to_upper(), Dial.new(parts[i]), _on_clock.bind(keys[i]))
			clock_doors[keys[i]].name = "Clock" + names[i].replace(" ", "")
		var ar := _slide("army", kit.tr("ARMY"), false)
		stepper = Stepper.new(g)
		ar.add_child(stepper)
		stepper.changed.connect(_dye)
		row = door_row(ar)
		kings = [Piece.new([6], true), Piece.new([6], false)]
		side_doors.append(door(row, kit.tr("White").to_upper(), kings[0], _on_army.bind(1)))
		side_doors.append(door(row, kit.tr("Black").to_upper(), kings[1], _on_army.bind(-1)))
		side_doors[0].name = "ArmyWhite"
		side_doors[1].name = "ArmyBlack"

	## Both kings wear the picked colour.
	func _dye() -> void:
		var cloth: Color = g.World.Figure.COLORS[g.color][1]
		for i in 2:
			kings[i].look = g.World.Figure.sign_look(cloth, i == 0)
			kings[i].queue_redraw()
		stepper.shield.queue_redraw()

	func _slide(id: String, word: String, thread := true) -> Control:
		var sky := BattleSky.new()
		sky.game = g
		var c := add_screen(id, "setup", sky, thread)
		c.add_child(sky)
		c.move_child(sky, 0)
		sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		corner(c, "←", kit.back_screen)
		title(c, word)
		return c

	## A chip under the doors: one more choice, a slide away (it comes back here).
	func _chip(parent: Control, id: String, target: String) -> Button:
		var b := unbox(pill("", accent(), 32, 96, false))
		b.name = id
		kit.role(b, "primary")
		b.pressed.connect(kit.go_screen.bind(target))
		parent.add_child(b)
		return b

	func _on_level(i: int) -> void:
		kit.play_now(g.start_cpu.bind(i))

	func _on_two() -> void:
		kit.play_now(g.start_two)

	func _on_ongoing() -> void:
		g.shelf.open_ongoing()

	func _on_sets() -> void:
		g.wardrobe.open()

	func _on_lessons() -> void:
		g.school.open_list()

	func _on_daily() -> void:
		kit.play_now(g.school.start_daily)

	func _on_shop() -> void:
		g.school.open_shop()

	func _on_army(army: int) -> void:
		g.pick_army(army)
		kit.back_screen()

	func _on_clock(key: String) -> void:
		g.pick_clock(CLOCK_DOORS[key])
		kit.back_screen()

	func _marks() -> void:
		for i in 3:
			mark(level_doors[i], i == g.level)
		for i in 2:
			mark(side_doors[i], g.side == (1 if i == 0 else -1))
		for k in clock_doors:
			mark(clock_doors[k], CLOCK_DOORS[k] == g.clock)
		clock_chip.text = "⏱ " + g.clock_name(g.clock)
		army_chip.text = kit.tr("White").to_upper() if g.side > 0 else kit.tr("Black").to_upper()
		army_king.light = g.side > 0
		army_king.look = g.World.Figure.sign_look(g.World.Figure.COLORS[g.color][1], g.side > 0)
		army_king.queue_redraw()

	func _can_resume() -> bool:
		return FileAccess.file_exists(str(kit.cfg.save_path))

	## PLAY: the saved game if there is one, else a new one at the last level and side.
	func _on_play() -> void:
		kit.play_now(g._load_saved_game if _can_resume() else g._new_game)

	func on_screen(id: String) -> void:
		super(id)
		if id == "army":
			stepper.visible = bool(g.World.Figure.kit.get("recolour", true))      # a set with armies of its own takes no colour
			_dye()
		_marks()
		if id == "landing":
			var resume := _can_resume()
			play_btn.text = kit.tr("RESUME") if resume else kit.tr("PLAY")
			play_sub.text = g._resume_text() if resume else g.quick_text()
			g.show_start()

	func layout_extra(s: Vector2) -> void:
		var pad := 24.0
		var wide := s.x > s.y * 1.2
		var word_a: Control = screens.army.get_node_or_null("Keyword")
		if stepper != null and word_a != null:      # between the title and the kings: seen before a door starts the game
			var y0 := word_a.position.y + word_a.size.y + 4.0
			var w := minf(s.x - 32.0, 380.0)
			var h := minf(110.0, s.y * 0.28 - 8.0 - y0)
			stepper.size = Vector2(w, maxf(84.0, h))
			stepper.position = Vector2((s.x - w) * 0.5, maxf(y0, (y0 + s.y * 0.28 - stepper.size.y) * 0.5))
			var kings_row: Control = screens.army.get_node_or_null("Doors")
			if kings_row != null:
				kings_row.position.y = maxf(s.y * 0.28, stepper.position.y + stepper.size.y + 26.0)
		var colw0 := minf(s.x - pad * 2.0, 620.0)
		var cx0 := (s.x - colw0) / 2.0
		for two in [screens.clock, screens.modes]:      # two rows of doors (MODES: lower, its chip comes under them)
			var tight: bool = two == screens.modes
			var rh := s.y * (0.20 if tight else 0.23)
			var ry := s.y * 0.27
			for nm in ["Doors", "Doors2"]:
				var r: Control = two.get_node(nm)
				for b in r.get_children():
					b.custom_minimum_size.y = rh
				var h2 := maxf(rh, r.get_combined_minimum_size().y)
				r.size = Vector2(colw0, h2)
				r.position = Vector2(cx0, ry)
				ry += h2 + (12.0 if tight else 24.0)
		for pairing in [[screens.modes, clock_chip, "Doors2", 14.0], [screens.level, army_chip, "Doors", 40.0]]:     # a chip under the doors
			var dr: Control = pairing[0].get_node(pairing[2])
			var chip: Button = pairing[1]
			chip.size = Vector2(colw0 * 0.7, 96)
			chip.position = Vector2((s.x - chip.size.x) / 2.0, minf(s.y - 104.0, dr.position.y + maxf(dr.size.y, dr.get_combined_minimum_size().y) + pairing[3]))
		army_king.size = Vector2(72, 72)
		army_king.position = Vector2(20, 12)
		for id in ["level", "modes", "clock", "learn"]:     # the knight stands under the title, also on a low window
			var th: Control = screens[id].get_node_or_null("Thread")
			var word: Control = screens[id].get_node_or_null("Keyword")
			if th != null and word != null:
				var low := s.y * 0.28 - 8.0
				var high := maxf(th.position.y, word.position.y + word.size.y + 4.0)
				th.position.y = high
				th.size.y = maxf(0.0, minf(s.y * 0.12, low - high))
		var kw: Control = screens.landing.get_node_or_null("Keyword")
		var kh := minf(s.y * 0.085, 96.0)
		var colw := minf(s.x - pad * 2.0, 560.0)
		if not wide:
			var cx := (s.x - colw) / 2.0
			if kw != null:
				kw.position = Vector2(pad, 128)
				kw.size = Vector2(s.x - pad * 2.0, kh * 1.3)
				Base.fit(kw, int(kh), kw.size.x)
			icons.size = Vector2(colw, 96)
			icons.position = Vector2(cx, s.y - 64.0 - 96.0)
			modes_btn.size = Vector2(colw * 0.48, 92)
			modes_btn.position = Vector2(cx, icons.position.y - 98.0)
			sets_btn.size = modes_btn.size
			sets_btn.position = Vector2(cx + colw * 0.52, modes_btn.position.y)
			play_btn.size = Vector2(colw, 150)
			play_btn.position = Vector2(cx, modes_btn.position.y - 162.0)
			var top := 128.0 + kh * 1.3
			if g._show or not g.playing:
				g.world.area = Rect2(0.05, top / s.y, 0.9, maxf(0.15, (play_btn.position.y - 10.0 - top) / s.y))
		else:
			# PC hub: the board on the left, title and buttons on the right
			var x := s.x * 0.58
			var w := minf(s.x * 0.37, 560.0)
			var h := kh * 1.3 + 16.0 + 150.0 + 10.0 + 92.0 + 6.0 + 96.0
			var y := maxf(96.0, (s.y - 40.0 - h) * 0.5)
			if kw != null:
				kw.position = Vector2(x, y)
				kw.size = Vector2(w, kh * 1.3)
				Base.fit(kw, int(kh), w)
			y += kh * 1.3 + 16.0
			play_btn.size = Vector2(w, 150)
			play_btn.position = Vector2(x, y)
			modes_btn.size = Vector2(w * 0.48, 92)
			modes_btn.position = Vector2(x, y + 160.0)
			sets_btn.size = modes_btn.size
			sets_btn.position = Vector2(x + w * 0.52, y + 160.0)
			icons.size = Vector2(w, 96)
			icons.position = Vector2(x, y + 258.0)
			if g._show or not g.playing:
				g.world.area = Rect2(0.02, 0.08, 0.54, 0.86)
