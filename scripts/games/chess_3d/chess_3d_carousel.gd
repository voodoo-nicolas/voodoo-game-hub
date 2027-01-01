extends RefCounted

## Chess 3D's menus on the shared base menu_carousel.gd, stock tier (games/chess_3d/MENU_MAP.md).
## Landing: the game's own board with a battle going on; PLAY / RESUME, NEW GAME, 🏆 ⚙.
## NEW GAME: LEVEL (three doors) -> YOUR ARMY (two doors) -> play. Thread: a chess piece.

const Base = preload("res://scripts/games/chess_3d/menu_carousel.gd")
const Signs = preload("res://scripts/games/chess_3d/chess_3d_signs.gd")
const ACCENT := Color("e6b04a")
const CREAM := Color("fff3dc")
const LIGHT_LOOK := {"light": Color("ffffff"), "dark": Color("b9c6e6"), "line": Color("16305e")}
const DARK_LOOK := {"light": Color("8c1f2a"), "dark": Color("3b0a10"), "line": Color("ffb0a0")}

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
			Signs.draw(self, kinds[i], light, Rect2(x + i * u * 0.45 - u * 0.0, (size.y - u) * 0.5, u, u), look if not look.is_empty() else (LIGHT_LOOK if light else DARK_LOOK))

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

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		var t := TextureRect.new()
		t.texture = game.view.get_texture()
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_SCALE
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(t)
		t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		game.paint_sky(self)

class BattleSky extends Control:
	var game

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		game.paint_sky(self)

class Menu extends Base:
	var play_btn: Button
	var play_sub: Label
	var new_btn: Button
	var icons: HBoxContainer
	var hero: Hero
	var level_doors: Array = []
	var side_doors: Array = []
	var kings: Array = []
	var stepper: Stepper
	var pick := 1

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
		new_btn = unbox(pill(kit.tr("NEW GAME"), accent(), 40, 100, false))
		new_btn.name = "NewGame"
		kit.role(new_btn, "primary")
		new_btn.pressed.connect(kit.go_screen.bind("level"))
		land.add_child(new_btn)
		icons = HBoxContainer.new()
		icons.name = "Icons"
		icons.alignment = BoxContainer.ALIGNMENT_CENTER
		icons.add_theme_constant_override("separation", 40)
		icons.add_child(icon("🏆", kit.go_screen.bind("records")))
		icons.add_child(icon("⚙", kit.go_screen.bind("options")))
		land.add_child(icons)

		var lv := _slide("level", kit.tr("LEVEL"))
		var row := door_row(lv)
		var art := [[1], [2, 3], [4, 5, 6]]
		for i in 3:
			level_doors.append(door(row, kit.tr(g.LEVELS[i]).to_upper(), Piece.new(art[i]), _on_level.bind(i)))
			level_doors[i].name = "Level%d" % i
		var ar := _slide("army", kit.tr("YOUR ARMY"), false)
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

	func _on_level(i: int) -> void:
		pick = i
		_marks()
		kit.go_screen("army")

	func _on_army(army: int) -> void:
		kit.play_now(g.start_with.bind(pick, army))

	func _marks() -> void:
		for i in 3:
			mark(level_doors[i], i == pick)
		for i in 2:
			mark(side_doors[i], g.side == (1 if i == 0 else -1))

	func _can_resume() -> bool:
		return FileAccess.file_exists(str(kit.cfg.save_path))

	## PLAY: the saved game if there is one, else a new one at the last level and side.
	func _on_play() -> void:
		kit.play_now(g._load_saved_game if _can_resume() else g._new_game)

	func on_screen(id: String) -> void:
		super(id)
		if id == "army":
			_dye()
		if id == "landing":
			var resume := _can_resume()
			play_btn.text = kit.tr("RESUME") if resume else kit.tr("PLAY")
			play_sub.text = g._resume_text() if resume else g.tr(g.LEVELS[g.level])
			pick = g.level
			_marks()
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
		for id in ["level"]:     # the knight stands under the title, also on a low window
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
			new_btn.size = Vector2(colw * 0.7, 92)
			new_btn.position = Vector2(cx + colw * 0.15, icons.position.y - 98.0)
			play_btn.size = Vector2(colw, 150)
			play_btn.position = Vector2(cx, new_btn.position.y - 162.0)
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
			new_btn.size = Vector2(w * 0.7, 92)
			new_btn.position = Vector2(x + w * 0.15, y + 160.0)
			icons.size = Vector2(w, 96)
			icons.position = Vector2(x, y + 258.0)
			if g._show or not g.playing:
				g.world.area = Rect2(0.02, 0.08, 0.54, 0.86)
