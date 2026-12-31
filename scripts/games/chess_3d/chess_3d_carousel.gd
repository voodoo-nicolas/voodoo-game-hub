extends RefCounted

## Chess 3D's menus on the shared base menu_carousel.gd, stock tier (games/chess_3d/MENU_MAP.md).
## Landing: the game's own board with a battle going on; PLAY / RESUME, NEW GAME, 🏆 ⚙.
## NEW GAME: LEVEL (three doors) -> YOUR ARMY (two doors) -> play. Thread: a chess piece.

const Base = preload("res://scripts/games/chess_3d/menu_carousel.gd")
const Signs = preload("res://scripts/games/chess_3d/chess_3d_signs.gd")
const ACCENT := Color("e6b04a")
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
			Signs.draw(self, kinds[i], light, Rect2(x + i * u * 0.45 - u * 0.0, (size.y - u) * 0.5, u, u), LIGHT_LOOK if light else DARK_LOOK)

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
		var ar := _slide("army", kit.tr("YOUR ARMY"))
		row = door_row(ar)
		side_doors.append(door(row, kit.tr("White").to_upper(), Piece.new([6], true), _on_army.bind(1)))
		side_doors.append(door(row, kit.tr("Black").to_upper(), Piece.new([6], false), _on_army.bind(-1)))
		side_doors[0].name = "ArmyWhite"
		side_doors[1].name = "ArmyBlack"

	func _slide(id: String, word: String) -> Control:
		var sky := BattleSky.new()
		sky.game = g
		var c := add_screen(id, "setup", sky)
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
		for id in ["level", "army"]:     # the knight stands under the title, also on a low window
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
