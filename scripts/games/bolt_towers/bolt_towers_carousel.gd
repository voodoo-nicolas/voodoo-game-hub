extends RefCounted

## Bolt Towers' menus, on the shared base menu_carousel.gd (games/bolt_towers/MENU_MAP.md).
## Landing: the game itself is the picture (a live table that sorts its own nuts), PLAY / RESUME, LEVELS,
## 🏆 ⚙. LEVELS: pages of bare numbers with their stars, swiped sideways. Records, Options, How to Play
## and Pause are the kit's own cards. Thread: a hexagon nut.

const Base = preload("res://scripts/games/bolt_towers/menu_carousel.gd")
const E = preload("res://scripts/games/bolt_towers/bolt_towers_engine.gd")
const World = preload("res://scripts/games/bolt_towers/bolt_towers_world.gd")
const ACCENT := Color("ffb52e")

static func build(kit, home: Control) -> Control:
	var m := Menu.new(kit)
	home.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return m

## Kit cfg "options" of the style itself: none (the game's own are in bolt_towers_game.gd).
static func options(_kit, _body: VBoxContainer) -> void:
	pass

static func thread() -> Control:
	var d := Nut.new()
	d.custom_minimum_size = Vector2(80, 80)
	return d

static func card_look(overlay: Control, title_lbl: Label, nav: Button) -> void:
	Base.card_look(overlay, title_lbl, nav, ACCENT)

static func pause_look(title_lbl: Label) -> void:
	Base.pause_look(title_lbl, ACCENT)

## A hexagon nut from above, turning slowly: the thread.
class Nut extends Control:
	var _t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(dt: float) -> void:
		if is_visible_in_tree():
			_t += dt
			queue_redraw()

	func _draw() -> void:
		var r := minf(size.x, size.y) * 0.44
		if r < 4.0:
			return
		var c := size * 0.5
		var outer := PackedVector2Array()
		var hole := PackedVector2Array()
		for i in 7:
			var a := _t * 0.5 + TAU * i / 6.0
			outer.append(c + Vector2(cos(a), sin(a)) * r)
		for i in 25:
			hole.append(c + Vector2.from_angle(TAU * i / 24.0) * r * 0.46)
		draw_colored_polygon(outer.slice(0, 6), Color("d98a12"))
		draw_polyline(outer, ACCENT, maxf(2.0, r * 0.12), true)
		draw_colored_polygon(hole.slice(0, 24), Color("0d1c26"))
		draw_polyline(hole, Color("ffe0a0"), maxf(1.5, r * 0.07), true)

## The Landing's picture: a small table in 3D that plays itself, over the game's own backdrop.
class Hero extends Control:
	const LEVEL := {"cap": 4, "par": 20, "bolts": ["abcd", "ebfa", "cdfe", "fabc", "edcf", "bade", "", ""]}
	var game
	var world: World = null
	var engine: E = null
	var area := Rect2(0.05, 0.2, 0.9, 0.36)
	var _vp: SubViewport
	var _wait := 0.0
	var _way: Array = []
	var _solving := false
	var _on := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		process_mode = Node.PROCESS_MODE_ALWAYS
		set_process(false)

	func start() -> void:
		if world == null:
			var vc := SubViewportContainer.new()
			vc.stretch = true
			vc.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(vc)
			vc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			_vp = SubViewport.new()
			_vp.own_world_3d = true
			_vp.transparent_bg = true
			_vp.msaa_3d = game.msaa()
			vc.add_child(_vp)
			world = World.new()
			world.vp = _vp
			world.interactive = false
			world.auto_spin = 0.22
			world.area = area
			_vp.add_child(world)
			world.set_skin(game.skin)
			world.set_finish(game.finish_worn())
			engine = E.new()
			_deal()
			_vp.size_changed.connect(_fit)
			_fit()
		world.set_skin(game.skin)
		world.set_finish(game.finish_worn())
		world.set_process(true)
		_on = true
		set_process(true)

	func stop() -> void:
		_on = false
		set_process(false)
		if world != null:
			world.set_process(false)
			_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED

	func set_area(a: Rect2) -> void:
		area = a
		if world != null:
			world.area = a
			_fit()

	func _fit() -> void:
		world.set_view_size(Vector2(_vp.size))

	func _deal() -> void:
		engine.load_dict(LEVEL)
		world.show_level(engine)
		engine.solver_start()
		_solving = true
		_way = []
		_wait = 0.8

	func _process(dt: float) -> void:
		if not _on:
			return
		if not is_visible_in_tree():
			stop()
			return
		if _solving:
			var r := engine.solver_step(12)
			if r != 0:
				_solving = false
				_way = engine.solution.duplicate()
			return
		_wait -= dt
		if _wait > 0.0 or world.busy():
			return
		if _way.is_empty():
			_deal()
			return
		var m: Array = _way.pop_front()
		var got := engine.move(m[0], m[1])
		if not got.is_empty():
			world.play_move(m[0], m[1], got)
		_wait = 0.35 if not _way.is_empty() else 1.2

## Level numbers in pages, drawn by one control. A tap picks a level, a sideways swipe turns the page.
class Pages extends Control:
	signal turned
	var game
	var cb: Callable
	var page := 0
	var cols := 4
	var rows := 5
	var _down := Vector2.ZERO
	var _pressed := false
	var _shift := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = true

	func count() -> int:
		return cols * rows

	func last_page() -> int:
		return (E.LEVEL_COUNT - 1) / count()

	func set_grid(c: int, r: int) -> void:
		var first := page * count()
		cols = c
		rows = r
		page = clampi(first / count(), 0, last_page())
		queue_redraw()

	func show_current() -> void:
		page = clampi((int(game.progress.next) - 1) / count(), 0, last_page())
		_shift = 0.0
		queue_redraw()
		turned.emit()

	func step(d: int) -> void:
		var p := clampi(page + d, 0, last_page())
		if p == page:
			return
		page = p
		_shift = float(d)
		game._sfx("tick")
		turned.emit()

	func _process(dt: float) -> void:
		if _shift != 0.0:
			_shift = move_toward(_shift, 0.0, dt * 6.0)
			queue_redraw()

	func _gui_input(ev: InputEvent) -> void:
		if not ev is InputEventMouseButton or ev.button_index != MOUSE_BUTTON_LEFT:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				step(-1 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
			return
		if ev.pressed:
			_down = ev.position
			_pressed = true
			return
		if not _pressed:
			return
		_pressed = false
		var d: Vector2 = ev.position - _down
		if absf(d.x) > 60.0:
			step(-1 if d.x > 0.0 else 1)
		elif d.length() < 20.0:
			var c := Vector2(size.x / cols, size.y / rows)
			var n := page * count() + int(ev.position.y / c.y) * cols + int(ev.position.x / c.x) + 1
			if n >= 1 and n <= E.LEVEL_COUNT and game.level_open(n):
				cb.call(n)

	func _draw() -> void:
		var c := Vector2(size.x / cols, size.y / rows)
		var font := get_theme_default_font()
		var fs := int(clampf(minf(c.y * 0.42, c.x * 0.42), 26.0, 58.0))
		var ss := int(fs * 0.5)
		var next := int(game.progress.next)
		for k in count():
			var n := page * count() + k + 1
			if n > E.LEVEL_COUNT:
				return
			var o := Vector2((k % cols) * c.x + _shift * size.x * 0.35, (k / cols) * c.y)
			var open: bool = game.level_open(n)
			var ink := Color(1, 1, 1, 0.28)
			if n == next:
				ink = ACCENT
			elif open:
				ink = Color.WHITE
			ink.a *= 1.0 - absf(_shift)
			var base := o.y + c.y * 0.5 + fs * 0.2
			draw_string_outline(font, Vector2(o.x, base), str(n), HORIZONTAL_ALIGNMENT_CENTER, c.x, fs, 10, Color(0, 0, 0, 0.7 * ink.a))
			draw_string(font, Vector2(o.x, base), str(n), HORIZONTAL_ALIGNMENT_CENTER, c.x, fs, ink)
			var st: int = game.stars_of(n)
			if st > 0:
				draw_string(font, Vector2(o.x, base + ss * 1.35), "★".repeat(st), HORIZONTAL_ALIGNMENT_CENTER, c.x, ss, Color(1.0, 0.82, 0.25, ink.a))
			elif n == next:
				draw_rect(Rect2(o.x + c.x * 0.32, base + ss * 0.7, c.x * 0.36, 4.0), ink)

class Menu extends Base:
	var play_btn: Button
	var play_sub: Label
	var levels_btn: Button
	var icons: HBoxContainer
	var hero: Hero
	var pages: Pages
	var prev_btn: Button
	var next_btn: Button

	func accent() -> Color:
		return ACCENT

	func thread_art() -> Control:
		return Nut.new()

	func build_screens() -> void:
		hero = Hero.new()
		hero.game = g
		hero.name = "Hero"
		var land := add_screen("landing", "landing", hero, false)
		land.add_child(hero)
		hero.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		corner(land, "←", kit._on_hub_pressed)
		title(land, kit.tr("Bolt Towers").to_upper())
		play_btn = go_button("PLAY", _on_play, 150)
		play_btn.name = "Play"
		land.add_child(play_btn)
		play_sub = kit.label("", 24, INK, false, true)
		play_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		play_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		play_btn.add_child(play_sub)
		play_sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		play_sub.offset_top = -44
		play_sub.offset_bottom = -10
		levels_btn = unbox(pill(kit.tr("LEVELS"), accent(), 40, 100, false))
		levels_btn.name = "Levels"
		kit.role(levels_btn, "primary")
		levels_btn.pressed.connect(kit.go_screen.bind("levels"))
		land.add_child(levels_btn)
		icons = HBoxContainer.new()
		icons.name = "Icons"
		icons.alignment = BoxContainer.ALIGNMENT_CENTER
		icons.add_theme_constant_override("separation", 40)
		icons.add_child(icon("🏆", kit.go_screen.bind("records")))
		icons.add_child(icon("⚙", kit.go_screen.bind("options")))
		land.add_child(icons)

		var lv := add_screen("levels", "setup")
		corner(lv, "←", kit.back_screen)
		title(lv, kit.tr("LEVELS"))
		pages = Pages.new()
		pages.name = "level_pages"
		pages.game = g
		pages.cb = _on_level
		pages.turned.connect(_arrows)
		lv.add_child(pages)
		prev_btn = _arrow(lv, "◀", -1)
		next_btn = _arrow(lv, "▶", 1)

	func _arrow(parent: Control, glyph: String, d: int) -> Button:
		var b := unbox(round_button(glyph, 96), ACCENT)
		b.set_meta("sfx", "")
		b.pressed.connect(_step.bind(d))
		kit.role(b, "nav")
		parent.add_child(b)
		return b

	func _step(d: int) -> void:
		pages.step(d)

	func _arrows() -> void:
		prev_btn.visible = pages.page > 0
		next_btn.visible = pages.page < pages.last_page()

	func _on_level(n: int) -> void:
		g._pick_level(n)

	func _can_resume() -> bool:
		return FileAccess.file_exists(str(kit.cfg.save_path))

	## PLAY: the saved game if there is one, else the next level.
	func _on_play() -> void:
		hero.stop()
		kit.play_now(g._load_saved_game if _can_resume() else g._start_levels)

	func refresh() -> void:
		var resume := _can_resume()
		play_btn.text = kit.tr("RESUME") if resume else kit.tr("PLAY")
		play_sub.text = g._resume_text() if resume else g.next_text()

	func on_screen(id: String) -> void:
		super(id)
		if id == "landing":
			refresh()
			hero.start()
		else:
			hero.stop()
		if id == "levels":
			pages.show_current()

	func layout_extra(s: Vector2) -> void:
		var pad := 24.0
		var wide := s.x > s.y * 1.2
		var kw: Control = screens.landing.get_node_or_null("Keyword")
		var kh := minf(s.y * 0.085, 96.0)
		var colw := minf(s.x - pad * 2.0, 560.0)
		if not wide:
			var cx := (s.x - colw) / 2.0
			if kw != null:
				kw.position = Vector2(pad, 136)
				kw.size = Vector2(s.x - pad * 2.0, kh * 1.3)
				Base.fit(kw, int(kh), kw.size.x)
			var foot := 64.0
			icons.size = Vector2(colw, 96)
			icons.position = Vector2(cx, s.y - foot - 96.0)
			levels_btn.size = Vector2(colw * 0.7, 92)
			levels_btn.position = Vector2(cx + colw * 0.15, icons.position.y - 98.0)
			play_btn.size = Vector2(colw, 150)
			play_btn.position = Vector2(cx, levels_btn.position.y - 162.0)
			var top := 136.0 + kh * 1.3
			hero.position = Vector2.ZERO
			hero.size = s
			hero.set_area(Rect2(0.04, top / s.y, 0.92, maxf(0.15, (play_btn.position.y - 14.0 - top) / s.y)))
			pages.set_grid(4, 5)
			pages.position = Vector2(cx, s.y * 0.25)
			pages.size = Vector2(colw, s.y * 0.58)
			prev_btn.position = Vector2(cx, s.y * 0.85)
			next_btn.position = Vector2(cx + colw - 96.0, s.y * 0.85)
		else:
			# PC hub and phones on their side: the table on the left, title and buttons on the right
			var x := s.x * 0.54
			var w := minf(s.x * 0.4, 560.0)
			var h := kh * 1.3 + 16.0 + 150.0 + 10.0 + 92.0 + 6.0 + 96.0
			var y := maxf(96.0, (s.y - 40.0 - h) * 0.5)
			if kw != null:
				kw.position = Vector2(x, y)
				kw.size = Vector2(w, kh * 1.3)
				Base.fit(kw, int(kh), w)
			y += kh * 1.3 + 16.0
			play_btn.size = Vector2(w, 150)
			play_btn.position = Vector2(x, y)
			levels_btn.size = Vector2(w * 0.7, 92)
			levels_btn.position = Vector2(x + w * 0.15, y + 160.0)
			icons.size = Vector2(w, 96)
			icons.position = Vector2(x, y + 258.0)
			# the picture is centred on the table (off centre, the towers would lean), so it hangs over the left edge
			hero.size = Vector2(s.x * 1.2, s.y)
			hero.position = Vector2(s.x * 0.275 - hero.size.x * 0.5, 0)
			hero.set_area(Rect2(0.5 - 0.2, 0.06, 0.4, 0.86))
			pages.set_grid(8, 3)
			var pw := minf(s.x - 320.0, 1040.0)
			pages.position = Vector2((s.x - pw) * 0.5, s.y * 0.27)
			pages.size = Vector2(pw, s.y * 0.62)
			prev_btn.position = Vector2(pages.position.x - 112.0, s.y * 0.58 - 48.0)
			next_btn.position = Vector2(pages.position.x + pw + 16.0, s.y * 0.58 - 48.0)
		_arrows()
