extends RefCounted

## Water Flow's menus, stock tier (menu-redesign skill §6 step 0; games/water_flow/MENU_MAP.md): built on the
## shared base menu_carousel.gd. Landing (PLAY / RESUME, LEVELS, 🏆 ⚙) and one slide, the level map: a pipe
## that winds across the screen with a droplet for every level (horizontal scroll). Records, Options,
## How to Play and Pause are the kit's own cards. Thread: a water drop.

const Base = preload("res://scripts/games/water_flow/menu_carousel.gd")
const ACCENT := Color("3dc8ff")
const STEP := 130.0     # px between two level droplets on the map

static func build(kit, home: Control) -> Control:
	var m := Menu.new(kit)
	home.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return m

## Kit cfg "options": the style's own Options lines (none).
static func options(_kit, _body: VBoxContainer) -> void:
	pass

## Kit cfg "thread": the small drop top-right on the kit cards.
static func thread() -> Control:
	var d := Drop.new()
	d.custom_minimum_size = Vector2(70, 90)
	return d

static func card_look(overlay: Control, title_lbl: Label, nav: Button) -> void:
	Base.card_look(overlay, title_lbl, nav, ACCENT)

static func pause_look(title_lbl: Label) -> void:
	Base.pause_look(title_lbl, ACCENT)

## A water drop with a shine: the thread.
class Drop extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := minf(size.x, size.y * 0.6)
		if w <= 4.0:
			return
		var c := Vector2(size.x / 2.0, size.y - w / 2.0 - 2.0)
		var r := w / 2.0
		var pts := PackedVector2Array()
		pts.append(Vector2(c.x, c.y - r * 1.9))
		for i in range(-30, 211, 10):  # the round belly, from the left side round the bottom to the right
			var a := deg_to_rad(float(i))
			pts.append(c + Vector2(-cos(a), sin(a)) * r)
		draw_colored_polygon(pts, Color("1b7fe0"))
		draw_polyline(pts, Color("bdf0ff"), maxf(2.0, r * 0.12), true)
		draw_line(c + Vector2(-r * 0.45, -r * 0.1), c + Vector2(-r * 0.45, r * 0.5), Color(1, 1, 1, 0.7), maxf(2.0, r * 0.14))

## The Landing hero: the game's own animated tap, ramp and filling glass (water_flow_game._draw_home_logo).
class Hero extends Control:
	var game

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_dt: float) -> void:
		if is_visible_in_tree():
			queue_redraw()

	func _draw() -> void:
		if game != null and game.has_method("_draw_home_logo"):
			game._draw_home_logo(self)

## The level map: a pipe winding left to right, a droplet for every level. One control draws it all and
## reads taps itself (a tap = press and release without moving), so scrolling by dragging still works.
class LevelPath extends Control:
	var game
	var n := 0
	var cur := 0            # first level not yet solved (the glowing one)
	var stars := {}         # "i" -> 0..3
	var cb: Callable
	var _down := Vector2.ZERO
	var _pressed := false

	func setup(p_game, p_cb: Callable) -> void:
		game = p_game
		cb = p_cb
		n = int(p_game.level_count())
		custom_minimum_size = Vector2(STEP * float(n) + 220.0, 0.0)
		mouse_filter = Control.MOUSE_FILTER_PASS

	func node_pos(i: int) -> Vector2:
		var amp := size.y * 0.16
		return Vector2(110.0 + STEP * float(i), size.y * 0.5 + sin(float(i) * 0.85) * amp)

	func is_open(i: int) -> bool:
		return stars.has(str(i)) or i <= cur

	func rebuild() -> void:
		var prog: Dictionary = game.progress
		cur = int(prog.level)
		stars = prog.stars
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
			return
		if event.pressed:
			_down = event.position
			_pressed = true
		elif _pressed:
			_pressed = false
			if event.position.distance_to(_down) > 14.0:
				return  # a drag scrolled the map
			for i in n:
				if is_open(i) and event.position.distance_to(node_pos(i)) <= 52.0:
					cb.call(i)
					return

	func _draw() -> void:
		if n < 2:
			return
		var pts := PackedVector2Array()
		for i in n:
			pts.append(node_pos(i))
		var smooth := PackedVector2Array()
		for i in range(n - 1):  # a smooth curve through the nodes
			for k in 8:
				var f := float(k) / 8.0
				var a: Vector2 = pts[i]
				var b: Vector2 = pts[i + 1]
				smooth.append(Vector2(lerpf(a.x, b.x, f), lerpf(a.y, b.y, f * f * (3.0 - 2.0 * f))))
		smooth.append(pts[n - 1])
		draw_polyline(smooth, Color(0.02, 0.06, 0.1, 0.9), 40.0, true)
		draw_polyline(smooth, Color(1, 1, 1, 0.12), 32.0, true)
		var lit := mini(smooth.size(), cur * 8 + 1)  # water has reached the current level
		if lit > 1:
			draw_polyline(smooth.slice(0, lit), Color("1b7fe0"), 26.0, true)
			draw_polyline(smooth.slice(0, lit), Color("6cd8ff"), 12.0, true)
		var font := get_theme_default_font()
		for i in n:
			var key := str(i)
			var p := pts[i]
			var done := stars.has(key)
			var open := is_open(i)
			var r := 48.0 if i != cur else 54.0
			if i == cur:
				draw_circle(p, r + 12.0, Color(ACCENT, 0.3))
			draw_circle(p, r, ACCENT.lightened(0.2) if open else Color(1, 1, 1, 0.15))
			draw_circle(p, r - 5.0, Color("1b7fe0") if done else (Color(0.06, 0.2, 0.34) if open else Color(0.03, 0.08, 0.14)))
			var t := str(i + 1)
			var fs := 34
			var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(font, p + Vector2(-w / 2.0, 12.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE if open else Color(1, 1, 1, 0.35))
			if done:  # stars under the droplet
				var st := int(stars[key])
				for s in 3:
					draw_string(font, p + Vector2(-33.0 + 22.0 * float(s), 82.0), "★", HORIZONTAL_ALIGNMENT_LEFT, 24, 24, Color("ffd23f") if s < st else Color(1, 1, 1, 0.2))

class Menu extends Base:
	var play_btn: Button
	var play_sub: Label
	var levels_btn: Button
	var icons: HBoxContainer
	var hero: Hero
	var scroll: ScrollContainer
	var path: LevelPath

	func accent() -> Color:
		return ACCENT

	func thread_art() -> Control:
		return Drop.new()

	func build_screens() -> void:
		hero = Hero.new()
		hero.game = g
		hero.name = "Hero"
		var land := add_screen("landing", "landing", hero, false)
		land.add_child(hero)
		corner(land, "←", kit._on_hub_pressed)
		title(land, kit.tr("WATER FLOW"))
		play_btn = go_button("PLAY", _on_play, 150)
		play_btn.name = "Play"
		land.add_child(play_btn)
		play_sub = kit.label("", 24, INK, false, true)
		play_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		play_btn.add_child(play_sub)
		play_sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		play_sub.offset_top = -44
		play_sub.offset_bottom = -10
		levels_btn = pill(kit.tr("LEVELS"), accent(), 34, 100, false)
		levels_btn.name = "Levels"
		kit.role(levels_btn, "primary")
		levels_btn.pressed.connect(kit.go_screen.bind("levels"))
		land.add_child(levels_btn)
		icons = HBoxContainer.new()
		icons.name = "Icons"
		icons.alignment = BoxContainer.ALIGNMENT_CENTER
		icons.add_theme_constant_override("separation", 28)
		icons.add_child(icon("🏆", kit.go_screen.bind("records")))
		icons.add_child(icon("⚙", kit.go_screen.bind("options")))
		land.add_child(icons)

		var lv := add_screen("levels", "setup")
		corner(lv, "←", kit.back_screen)
		title(lv, kit.tr("LEVELS"))
		scroll = ScrollContainer.new()
		scroll.name = "Path"
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		lv.add_child(scroll)
		scroll.get_h_scroll_bar().modulate.a = 0.0  # no bar: the pipe itself shows there is more
		path = LevelPath.new()
		path.setup(g, _on_level)
		scroll.add_child(path)

	func _on_level(i: int) -> void:
		g._play_level(i)

	func _can_resume() -> bool:
		return kit.cfg.has("save_path") and FileAccess.file_exists(str(kit.cfg.save_path))

	## PLAY: the saved game if there is one, else the next level to solve.
	func _on_play() -> void:
		# [2026-12-12] Not through kit._on_resume(): it swallows a tap that follows any drag on the Landing, and
		# a stale or half-written save then left RESUME dead. Start the game here, whatever the save says.
		if _can_resume():
			kit.play_now(g._load_saved_game)
		else:
			kit.play_now(g._play)

	func refresh() -> void:
		var resume := _can_resume()
		play_btn.text = kit.tr("RESUME") if resume else kit.tr("PLAY")
		if resume and kit.cfg.has("resume_text"):
			play_sub.text = str(kit.cfg.resume_text.call())
		else:
			play_sub.text = kit.tr("Level %d") % (int(g.progress.level) + 1)

	func on_screen(id: String) -> void:
		super(id)
		if id == "landing":
			refresh()
		elif id == "levels":
			path.rebuild()
			call_deferred("_centre_current")

	func _centre_current() -> void:
		scroll.scroll_horizontal = int(maxf(0.0, path.node_pos(path.cur).x - scroll.size.x / 2.0))

	func layout_extra(s: Vector2) -> void:
		var pad := 24.0
		var colw := minf(s.x - pad * 2.0, 620.0)
		var cx := (s.x - colw) / 2.0
		var side := minf(colw * 0.8, s.y * 0.30)
		hero.position = Vector2((s.x - side) / 2.0, s.y * 0.24)
		hero.size = Vector2(side, side)
		play_btn.position = Vector2(cx, s.y * 0.24 + side + 24.0)
		play_btn.size = Vector2(colw, 150)
		levels_btn.position = Vector2(cx + colw * 0.1, play_btn.position.y + 170.0)
		levels_btn.size = Vector2(colw * 0.8, 100)
		icons.position = Vector2(cx, levels_btn.position.y + 120.0)
		icons.size = Vector2(colw, 96)
		# level map: the full width, the middle of the screen
		var h := s.y * 0.5
		scroll.position = Vector2(0, s.y * 0.26)
		scroll.size = Vector2(s.x, h)
		path.custom_minimum_size = Vector2(STEP * float(path.n) + 220.0, h)
		path.size = Vector2(path.custom_minimum_size.x, h)
		path.queue_redraw()
		# the Landing title on its own row under the corner, wide enough for "WATER FLOW" at text 1.4
		var kw: Control = screens.landing.get_node_or_null("Keyword")
		var wide := s.x > s.y * 1.2
		if kw != null:
			var kh := minf(s.y * 0.085, 96.0)
			kw.position = Vector2(pad, 36.0 if wide else 40.0 + 100.0)
			kw.size = Vector2(s.x - pad * 2.0, kh * 1.3)
			Base.fit(kw, int(kh), kw.size.x)
		if wide:
			_layout_wide(s, (kw.position.y + kw.size.y if kw != null else s.y * 0.2) + 16.0)

	## [2026-12-16 audit] A wide window (PC hub, ~1540 x 720): the stacked column ran off the bottom
	## (🏆 ⚙ under the screen edge) and the pipe drew through the title. Picture left, buttons right.
	func _layout_wide(s: Vector2, top: float) -> void:
		var avail := s.y - top - 56.0  # the kit footer sits in the last ~50 px
		var side := minf(avail, s.x * 0.3)
		var colw := minf(s.x * 0.4, 560.0)
		var k := minf(1.0, avail / 386.0)
		hero.position = Vector2(s.x * 0.5 - 40.0 - side, top + (avail - side) / 2.0)
		hero.size = Vector2(side, side)
		var y := top + maxf(0.0, (avail - 386.0 * k) / 2.0)  # 150 + 20 + 100 + 20 + 96
		play_btn.position = Vector2(s.x * 0.5 + 40.0, y)
		play_btn.size = Vector2(colw, 150.0 * k)
		levels_btn.position = Vector2(play_btn.position.x + colw * 0.1, y + 170.0 * k)
		levels_btn.size = Vector2(colw * 0.8, 100.0 * k)
		icons.position = Vector2(play_btn.position.x, y + 290.0 * k)
		icons.size = Vector2(colw, 96.0 * k)
