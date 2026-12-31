extends RefCounted

## Moon Lander's menus on the shared base menu_carousel.gd (games/moon_lander/MENU_MAP.md).
## LANDING (the 3D world itself behind it, the lander hovering over a base) -> MODES (one mode a slide, swiped)
## -> CAMPAIGN (one world a slide, its eight missions on a trail) or RACE (one track a slide) -> START.
## HANGAR: the lander turning on its pad, landers / upgrades / paint. Records, Options, How to Play and Pause are
## the kit's own cards. Thread: a small lander on its flame. Pictures: tools/bake_moon_lander.gd.

const Base = preload("res://scripts/games/moon_lander/menu_carousel.gd")
const Rules = preload("res://scripts/games/moon_lander/moon_lander_reloaded.gd")
const Ships = preload("res://scripts/games/moon_lander/moon_lander_ships.gd")
const Prog = preload("res://scripts/games/moon_lander/moon_lander_progress.gd")
const Result = preload("res://scripts/games/moon_lander/moon_lander_result.gd")
const HomeKit = preload("res://scripts/games/moon_lander/home_kit.gd")
const Plate = preload("res://scripts/games/moon_lander/moon_lander_plate.gd")
const ART := "res://games/moon_lander/art/%s.webp"
const TITLE_FONT := "res://games/moon_lander/title.ttf"
const ACCENT := Color("ffb02e")
const NIGHT := Color("05070f")
const SOFT := Color(0.88, 0.92, 1.0)

static func build(kit, home: Control) -> Control:
	var m := Menu.new(kit)
	home.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return m

static func options(_kit, _body: VBoxContainer) -> void:
	pass

static func thread() -> Control:
	var m := MiniLander.new()
	m.custom_minimum_size = Vector2(90, 90)
	return m

static func card_look(overlay: Control, title_lbl: Label, nav: Button) -> void:
	Base.card_look(overlay, title_lbl, nav, ACCENT)

static func pause_look(title_lbl: Label) -> void:
	Base.pause_look(title_lbl, ACCENT)

## The thread: a little lander riding its flame.
class MiniLander extends Control:
	var t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(d: float) -> void:
		if is_visible_in_tree():
			t += d
			queue_redraw()

	func _draw() -> void:
		var k := minf(size.x, size.y) / 100.0
		if k < 0.1:
			return
		var drop := maxf(0.0, 1.0 - t * 1.6)
		draw_set_transform(size / 2.0 + Vector2(0, (-60.0 * drop * drop + sin(t * 2.2) * 2.0) * k), sin(t * 1.3) * 0.06, Vector2(k, k))
		var f := 24.0 + 5.0 * sin(t * 31.0)
		draw_colored_polygon(PackedVector2Array([Vector2(-7, 14), Vector2(7, 14), Vector2(0, 14 + f)]), Color(1.0, 0.55, 0.15, 0.9))
		draw_colored_polygon(PackedVector2Array([Vector2(-3, 14), Vector2(3, 14), Vector2(0, 14 + f * 0.6)]), Color(1, 0.95, 0.8))
		for s in [-1.0, 1.0]:
			draw_line(Vector2(s * 16, 4), Vector2(s * 30, 28), Color("aeb4c0"), 3.5)
			draw_line(Vector2(s * 24, 28), Vector2(s * 36, 28), Color("e8eaf0"), 4.0)
		draw_colored_polygon(PackedVector2Array([Vector2(-22, -8), Vector2(22, -8), Vector2(19, 9), Vector2(-19, 9)]), Color("d9a441"))
		draw_rect(Rect2(-21, -1, 42, 3), Color("14161c"))
		draw_colored_polygon(PackedVector2Array([Vector2(-16, -8), Vector2(-17, -22), Vector2(-9, -31), Vector2(9, -31), Vector2(17, -22), Vector2(16, -8)]), Color("dfe3ec"))
		draw_colored_polygon(PackedVector2Array([Vector2(-10, -14), Vector2(-9, -24), Vector2(0, -25), Vector2(0, -14)]), Color("24508c"))
		draw_set_transform(Vector2.ZERO)

## Pictures side by side, swiped with a finger, the mouse or the arrows. `paint` draws on top of one slide.
class Slides extends Control:
	var pics: Array = []              # Texture2D or null
	var at := 0
	var off := 0.0                    # where the strip stands (slides), runs after `at`
	var on_change := Callable()
	var paint := Callable()           # (canvas, slide, rect)
	var tap := Callable()             # (position) -> bool
	var _from := Vector2.ZERO
	var _held := false
	var _moved := 0.0
	var t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = true

	func go(i: int, now: bool = false) -> void:
		at = clampi(i, 0, pics.size() - 1)
		if now:
			off = at
		if on_change.is_valid():
			on_change.call()
		queue_redraw()

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_held = true
				_from = ev.position
				_moved = 0.0
			elif _held:
				_held = false
				if absf(_moved) > minf(90.0, size.x * 0.12):
					go(at + (1 if _moved < 0.0 else -1))
				elif absf(_moved) < 14.0 and tap.is_valid():
					tap.call(ev.position)
				_moved = 0.0
		elif ev is InputEventMouseMotion and _held:
			_moved = ev.position.x - _from.x

	func _process(d: float) -> void:
		if is_visible_in_tree():
			t += d
			off = lerpf(off, float(at) - (_moved / maxf(1.0, size.x) if _held else 0.0), clampf(d * (18.0 if _held else 9.0), 0.0, 1.0))
			queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), NIGHT)
		for i in pics.size():
			var x := (i - off) * size.x
			if absf(x) >= size.x:
				continue
			var r := Rect2(Vector2(x, 0), size)
			var tex: Texture2D = pics[i]
			if tex != null:              # covers the slide, breathing slowly, the picture lags behind the frame
				var ts := tex.get_size()
				var k := maxf(size.x / ts.x, size.y / ts.y) * (1.06 + 0.015 * sin(t * 0.3))
				var part := size / k
				var room := ts - part
				var src := Rect2(Vector2(room.x * clampf(0.5 + (i - off) * -0.35, 0.0, 1.0), room.y * 0.42), part)
				draw_texture_rect_region(tex, r, src)
			var dark := Color(NIGHT, 0.0)
			var h := size.y
			draw_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + size.x, 0), Vector2(x + size.x, h * 0.26), Vector2(x, h * 0.26)]), PackedColorArray([Color(NIGHT, 0.8), Color(NIGHT, 0.8), dark, dark]))
			draw_polygon(PackedVector2Array([Vector2(x, h * 0.58), Vector2(x + size.x, h * 0.58), Vector2(x + size.x, h), Vector2(x, h)]), PackedColorArray([dark, dark, Color(NIGHT, 0.93), Color(NIGHT, 0.93)]))
			if paint.is_valid():
				paint.call(self, i, r)

## Where you are in a row of slides.
class Dots extends Control:
	var slides: Slides

	func _init(s: Slides) -> void:
		slides = s
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_d: float) -> void:
		if is_visible_in_tree():
			queue_redraw()

	func _draw() -> void:
		var n := slides.pics.size()
		for i in n:
			var on := clampf(1.0 - absf(slides.off - i), 0.0, 1.0)
			var c := size / 2.0 + Vector2((i - (n - 1) / 2.0) * 30.0, 0)
			draw_rect(Rect2(c - Vector2(5 + 6 * on, 4), Vector2(10 + 12 * on, 8)), Color(1, 1, 1, 0.35).lerp(ACCENT, on))

## The bars of a lander, or the steps of an upgrade.
class Specs extends Control:
	var rows: Array = []              # [word, 0..1]
	var steps := Vector2i(-1, 0)      # rank, highest

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var f := get_theme_font("font", "Label")
		if steps.x >= 0:
			for i in steps.y:
				var w := minf(74.0, size.x / steps.y - 12.0)
				var x := size.x / 2.0 + (i - steps.y / 2.0) * (w + 12.0) + 6.0
				draw_rect(Rect2(x, 14.0, w, 18), Color(0.01, 0.02, 0.06, 0.7))
				draw_rect(Rect2(x + 2, 16.0, w - 4, 14), ACCENT if i < steps.x else Color(1, 1, 1, 0.18))
			return
		var h := size.y / maxf(1.0, rows.size())
		var fs := int(clampf(h * 0.86, 16.0, 26.0))
		for i in rows.size():
			var y := h * i
			draw_string_outline(f, Vector2(0, y + h * 0.75), rows[i][0], HORIZONTAL_ALIGNMENT_RIGHT, size.x * 0.40, fs, 7, Color(0.01, 0.02, 0.06, 0.85))
			draw_string(f, Vector2(0, y + h * 0.75), rows[i][0], HORIZONTAL_ALIGNMENT_RIGHT, size.x * 0.40, fs, Color.WHITE)
			var r := Rect2(size.x * 0.44, y + h * 0.3, size.x * 0.5, h * 0.4)
			draw_rect(r.grow(2), Color(0.01, 0.02, 0.06, 0.7))
			draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(rows[i][1], 0.05, 1.0), r.size.y)), ACCENT)

class Purse extends Control:
	var n := 0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var f := get_theme_font("font", "Label")
		var w := f.get_string_size(str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
		draw_string_outline(f, Vector2(size.x - w, 44), str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, 34, 9, Color(0.01, 0.02, 0.06, 0.85))
		draw_string(f, Vector2(size.x - w, 44), str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color.WHITE)
		_coin(Vector2(size.x - w - 26.0, 33))

	func _coin(at: Vector2) -> void:
		draw_circle(at, 17.0, Color("a86f16"))
		draw_circle(at, 14.0, Color("ffc94a"))
		Result.star(self, at, 8.5, Color("a86f16"))

class Menu extends Base:
	static func pic(name_: String) -> Texture2D:
		var p := ART % name_
		return load(p) as Texture2D if ResourceLoader.exists(p) else null

	const MODES := ["campaign", "expedition", "rescue", "race", "daily", "classic"]
	const MODE_NAMES := {"campaign": "Campaign", "expedition": "Expedition", "rescue": "Rescue", "race": "Gate Race", "daily": "Daily Flight", "classic": "Classic"}
	var title_lbl: Label
	var play_btn: Button
	var play_sub: Label
	var secondary: HBoxContainer
	var icons: HBoxContainer
	# modes / map / race: [slides, big word, line under it, START, ‹, ›, dots]
	var decks := {}
	var pick := 1                     # the mission picked on the campaign screen
	var spots: Array = []             # where its eight missions stand now
	# hangar
	var tab := "ships"
	var item := 0
	var tabs := {}
	var name_lbl: Label
	var info_lbl: Label
	var specs: Specs
	var act: Button
	var purse: Purse
	var arrows: Array = []

	func accent() -> Color:
		return ACCENT

	func thread_art() -> Control:
		return MiniLander.new()

	func build_screens() -> void:
		g = g.rl                      # the flight node: world, progress, modes
		# the 3D world is the background: the kit's flat one goes
		var bg := get_parent().get_child(0)
		if bg is ColorRect and g.world != null:
			bg.visible = false
		var land := add_screen("landing", "landing", null, false)
		corner(land, "←", kit._on_hub_pressed)
		title_lbl = title(land, kit.tr("Moon Lander").to_upper())
		title_lbl.name = "Title"
		if ResourceLoader.exists(TITLE_FONT):
			title_lbl.add_theme_font_override("font", load(TITLE_FONT))
		title_lbl.add_theme_color_override("font_color", Color("f2f4ff"))
		title_lbl.add_theme_constant_override("outline_size", 22)
		play_btn = go_button("PLAY", _on_play, 150)
		play_btn.name = "Play"
		Plate.dress(play_btn, 74, 34.0)
		land.add_child(play_btn)
		play_sub = kit.label("", 28, SOFT, false, true)
		play_sub.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.06, 0.9))
		play_sub.add_theme_constant_override("outline_size", 10)
		play_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		play_btn.add_child(play_sub)
		play_sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		play_sub.offset_top = -66
		play_sub.offset_bottom = -26
		secondary = HBoxContainer.new()
		secondary.name = "Secondary"
		secondary.alignment = BoxContainer.ALIGNMENT_CENTER
		secondary.add_theme_constant_override("separation", 40)
		for q in [["Modes", "modes"], ["Hangar", "hangar"]]:
			var b := pill(kit.tr(q[0]).to_upper(), ACCENT, 40, 96, false)
			b.name = q[0]
			b.pressed.connect(kit.go_screen.bind(q[1]))
			kit.role(b, "primary")
			secondary.add_child(unbox(b))
		land.add_child(secondary)
		icons = HBoxContainer.new()
		icons.name = "Icons"
		icons.alignment = BoxContainer.ALIGNMENT_CENTER
		icons.add_theme_constant_override("separation", 40)
		for q in [["Records", "🏆", "records"], ["Options", "⚙", "options"]]:
			var b := icon(q[1], kit.go_screen.bind(q[2]))
			b.name = q[0]
			icons.add_child(b)
		land.add_child(icons)

		_deck("modes", "modes", MODES.map(func(m): return pic("mode_" + m)), _start_mode, _mode_changed)
		_deck("campaign", "level_select", range(8).map(func(w): return pic("world_%d" % w)), _start_mission, _world_changed)
		_deck("race", "setup", range(8).map(func(w): return pic("race_%d" % w)), _start_race, _track_changed)
		decks.campaign[0].paint = _paint_trail
		decks.campaign[0].tap = _tap_trail
		decks.race[0].paint = _paint_medal
		_build_hangar()

	## A screen of slides: picture, one big word, one line, START, arrows, dots.
	func _deck(id: String, type: String, pics: Array, start: Callable, change: Callable) -> void:
		var sl := Slides.new()
		sl.pics = pics
		sl.on_change = change
		var scr := add_screen(id, type, sl, false)
		scr.add_child(sl)
		sl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var th := MiniLander.new()
		scr.add_child(th)
		th.name = "Mini"
		corner(scr, "←", kit.back_screen)
		var word := title(scr, "")
		word.name = "Word"
		if ResourceLoader.exists(TITLE_FONT):
			word.add_theme_font_override("font", load(TITLE_FONT))
		var line: Label = kit.label("", 30, SOFT, false, true)
		line.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.06, 0.9))
		line.add_theme_constant_override("outline_size", 10)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		scr.add_child(line)
		var go := go_button("START", start, 120)
		go.name = "Go"
		Plate.dress(go, 58)
		scr.add_child(go)
		var pair: Array = []
		for s in [-1, 1]:
			var b := _arrow(s, _step_deck.bind(id, s))
			scr.add_child(b)
			pair.append(b)
		var dots := Dots.new(sl)
		scr.add_child(dots)
		decks[id] = [sl, word, line, go, pair[0], pair[1], dots]

	func _arrow(dir: int, cb: Callable) -> Button:
		var b := Button.new()
		b.name = "Prev" if dir < 0 else "Next"
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(100, 120)
		b.pressed.connect(cb)
		kit.role(b, "nav")
		unbox(b)
		b.draw.connect(_draw_arrow.bind(b, dir))
		return b

	func _draw_arrow(b: Button, dir: int) -> void:
		var c := b.size / 2.0
		var k := 20.0
		var p := PackedVector2Array([c + Vector2(-dir * k * 0.5, -k), c + Vector2(dir * k * 0.6, 0), c + Vector2(-dir * k * 0.5, k)])
		b.draw_polyline(p, Color(0.01, 0.02, 0.06, 0.8), 17.0)
		b.draw_polyline(p, ACCENT if b.is_hovered() else Color.WHITE, 9.0)

	func _step_deck(id: String, dir: int) -> void:
		var sl: Slides = decks[id][0]
		sl.go(posmod(sl.at + dir, sl.pics.size()))

	# ---------- LANDING ----------

	func _can_resume() -> bool:
		return kit.cfg.has("save_path") and FileAccess.file_exists(str(kit.cfg.save_path))

	func _on_play() -> void:
		if _can_resume():
			kit._on_resume()
		else:
			kit.play_now(g.play_campaign.bind(g.prog.next_mission()))

	func refresh() -> void:
		if play_btn == null:
			return
		var resume := _can_resume()
		play_btn.text = kit.tr("RESUME") if resume else kit.tr("PLAY")
		play_sub.text = str(kit.cfg.resume_text.call()) if resume else kit.tr("Mission %d") % g.prog.next_mission()

	func on_screen(id: String) -> void:
		super(id)
		g.menu_shows(id)
		match id:
			"landing": refresh()
			"modes": decks.modes[0].go(decks.modes[0].at, true)
			"campaign":
				pick = g.prog.next_mission()
				decks.campaign[0].go(int((pick - 1) / 8.0), true)
			"race": decks.race[0].go(decks.race[0].at, true)
			"hangar":
				item = Ships.ORDER.find(g.prog.ship()) if tab == "ships" else 0
				_show_item()
		layout_extra(size)

	# ---------- MODES ----------

	func _mode_changed() -> void:
		var d: Array = decks.modes
		var m: String = MODES[d[0].at]
		d[1].text = kit.tr(MODE_NAMES[m]).to_upper()
		d[2].text = g.mode_line(m)
		fit(d[1], 92, d[1].size.x)

	func _start_mode() -> void:
		var m: String = MODES[decks.modes[0].at]
		if m in ["campaign", "race"]:
			kit.go_screen(m)
		elif m == "classic":
			kit.play_now(g.play_classic)
		else:
			kit.play_now(g.play_mode.bind(m, -1))

	# ---------- CAMPAIGN ----------

	func _world_changed() -> void:
		var w: int = decks.campaign[0].at
		decks.campaign[1].text = kit.tr(Rules.WORLDS[w].name).to_upper()
		fit(decks.campaign[1], 80, decks.campaign[1].size.x)
		if int((pick - 1) / 8.0) != w:
			pick = w * 8 + 1
			for i in 8:
				if g.prog.is_open(w * 8 + i + 1) and g.prog.stars(w * 8 + i + 1) == 0:
					pick = w * 8 + i + 1
					break
		_mission_line()

	func _mission_line() -> void:
		var open: bool = g.prog.is_open(pick)
		decks.campaign[2].text = kit.tr("Mission %d") % pick + "   ·   " + (kit.tr(g.MISSION_NAMES[Rules.MISSIONS[int((pick - 1) / 8.0)][(pick - 1) % 8]]) if open else kit.tr("Not open yet"))
		decks.campaign[3].disabled = not open

	const WIDE_X := [0.08, 0.19, 0.31, 0.56, 0.655, 0.75, 0.845, 0.94]
	## Upright: the missions go round the lander in the picture, between the title and the line above START.
	const TRAIL := [Vector2(0.22, 0.93), Vector2(0.50, 1.0), Vector2(0.78, 0.90), Vector2(0.86, 0.50), Vector2(0.73, 0.10), Vector2(0.50, 0.0), Vector2(0.27, 0.08), Vector2(0.14, 0.48)]

	func _spot(i: int, r: Rect2) -> Vector2:
		var wide := r.size.x > r.size.y
		if wide:                    # a gap in the middle, where the lander is in the picture
			var hi := 184.0
			var lo := maxf(hi + 20.0, r.size.y - 292.0)
			var amp := minf((lo - hi) / 2.0, r.size.y * 0.10)
			return r.position + Vector2(WIDE_X[i] * r.size.x, (hi + lo) / 2.0 + amp * sin(i / 7.0 * TAU * 1.25 + 0.5))
		var top := title_y(r.size) + 162.0
		return r.position + Vector2(TRAIL[i].x * r.size.x, lerpf(top, r.size.y - 378.0, TRAIL[i].y))

	## Titles sit under the back arrow; with large text the screen is short, so they move up.
	func title_y(s: Vector2) -> float:
		return minf(140.0, s.y * 0.125)

	func _paint_trail(c: Slides, w: int, r: Rect2) -> void:
		var f := c.get_theme_font("font", "Label")
		var pts: Array = []
		for i in 8:
			pts.append(_spot(i, r))
		for i in 7:
			var n := 9
			for k in range(1, n):
				var q: Vector2 = (pts[i] as Vector2).lerp(pts[i + 1], float(k) / n)
				c.draw_rect(Rect2(q - Vector2(3, 3), Vector2(6, 6)), Color(1, 1, 1, 0.75 if g.prog.is_open(w * 8 + i + 2) else 0.28))
		for i in 8:
			var lv := w * 8 + i + 1
			var p: Vector2 = pts[i]
			var open: bool = g.prog.is_open(lv)
			var on := lv == pick
			var rad := 34.0 + (5.0 + 2.0 * sin(c.t * 5.0) if on else 0.0)
			c.draw_circle(p, rad + 5.0, Color(0.01, 0.02, 0.06, 0.75))
			c.draw_circle(p, rad, (ACCENT if on else Color("3d6fd0")) if open else Color("353a4a"))
			c.draw_circle(p + Vector2(-rad * 0.2, -rad * 0.25), rad * 0.66, Color(1, 1, 1, 0.14))
			if open:
				c.draw_string_outline(f, p + Vector2(-40, 12), str(lv), HORIZONTAL_ALIGNMENT_CENTER, 80, 34, 8, Color(0.01, 0.02, 0.06, 0.7))
				c.draw_string(f, p + Vector2(-40, 12), str(lv), HORIZONTAL_ALIGNMENT_CENTER, 80, 34, Color.WHITE)
				var got: int = g.prog.stars(lv)
				for k in 3:
					var at := p + Vector2((k - 1) * 25.0, rad + 17.0 + (5.0 if k == 1 else 0.0))
					Result.star(c, at, 14.0, Color(0.01, 0.02, 0.06, 0.85))
					Result.star(c, at, 11.0, Color("ffc94a") if k < got else Color(1, 1, 1, 0.3))
			else:
				_lock(c, p, 20.0)
		if w == c.at:
			spots = pts

	func _lock(c: CanvasItem, at: Vector2, r: float) -> void:
		var col := Color(1, 1, 1, 0.6)
		c.draw_arc(at + Vector2(0, -r * 0.2), r * 0.45, PI, TAU, 14, col, r * 0.2)
		c.draw_rect(Rect2(at + Vector2(-r * 0.62, -r * 0.18), Vector2(r * 1.24, r * 0.95)), col)

	func _tap_trail(at: Vector2) -> void:
		for i in spots.size():
			if at.distance_to(spots[i]) < 62.0:
				var lv: int = decks.campaign[0].at * 8 + i + 1
				if lv == pick and g.prog.is_open(lv):
					_start_mission()
					return
				pick = lv
				_mission_line()
				return

	func _start_mission() -> void:
		if g.prog.is_open(pick):
			kit.play_now(g.play_campaign.bind(pick))

	# ---------- RACE ----------

	func _track_changed() -> void:
		var w: int = decks.race[0].at
		decks.race[1].text = kit.tr(Rules.WORLDS[w].name).to_upper()
		fit(decks.race[1], 80, decks.race[1].size.x)
		var b: float = g.prog.race_best(w)
		var m: int = Prog.medal(w, b)
		var goal: float = float(Rules.RACE_PAR[w]) * [1.5, 1.2, 1.0, 1.0][m]
		var next: String = "" if m == 3 else kit.tr(["Bronze medal", "Silver medal", "Gold medal"][m]) + " " + g.clock_text(goal)
		decks.race[2].text = (kit.tr("Best: %s") % g.clock_text(b) + ("   ·   " if next != "" else "") if b > 0.0 else "") + next

	func _paint_medal(c: Slides, w: int, r: Rect2) -> void:
		var m: int = Prog.medal(w, g.prog.race_best(w))
		if m == 0:
			return
		var at := r.position + Vector2(r.size.x * 0.5, r.size.y * 0.42)
		var col: Color = [Color.WHITE, Color("c98a52"), Color("cfd6e2"), Color("ffc94a")][m]
		c.draw_circle(at, 58.0, Color(0.01, 0.02, 0.06, 0.6))
		c.draw_circle(at, 52.0, col.darkened(0.35))
		c.draw_circle(at, 44.0, col)
		Result.star(c, at, 28.0, col.lightened(0.45))

	func _start_race() -> void:
		kit.play_now(g.play_mode.bind("race", decks.race[0].at))

	# ---------- HANGAR ----------

	func _build_hangar() -> void:
		var scr := add_screen("hangar", "setup", null, false)
		corner(scr, "←", kit.back_screen)
		var th := title(scr, kit.tr("Hangar").to_upper())
		if ResourceLoader.exists(TITLE_FONT):
			th.add_theme_font_override("font", load(TITLE_FONT))
		purse = Purse.new()
		scr.add_child(purse)
		for q in [["ships", "Landers"], ["up", "Upgrades"], ["paint", "Paint"]]:
			var b := pill(kit.tr(q[1]), ACCENT, 32, 84, false)
			b.name = "Tab_" + q[0]
			b.pressed.connect(_pick_tab.bind(q[0]))
			kit.role(b, "choice")
			unbox(b)
			b.add_theme_font_size_override("font_size", 32)
			scr.add_child(b)
			tabs[q[0]] = b
		name_lbl = title(scr, "")
		name_lbl.name = "Item"
		info_lbl = kit.label("", 28, SOFT, true, true)
		info_lbl.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.06, 0.9))
		info_lbl.add_theme_constant_override("outline_size", 10)
		info_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		scr.add_child(info_lbl)
		specs = Specs.new()
		scr.add_child(specs)
		for s in [-1, 1]:
			var b := _arrow(s, _step_item.bind(s))
			scr.add_child(b)
			arrows.append(b)
		act = go_button("PICK", _act, 116)
		act.name = "Act"
		Plate.dress(act, 46)
		scr.add_child(act)

	func _items() -> int:
		return {"ships": Ships.ORDER.size(), "up": Ships.UP_ORDER.size(), "paint": Ships.PAINTS.size()}[tab]

	func _pick_tab(id: String) -> void:
		tab = id
		item = {"ships": Ships.ORDER.find(g.prog.ship()), "up": 0, "paint": g.paint}[id]
		_show_item()
		layout_extra(size)          # the line of text has its own place on every tab

	func _step_item(s: int) -> void:
		item = posmod(item + s, _items())
		_show_item()

	func _show_item() -> void:
		var p = g.prog
		purse.n = p.credits()
		purse.queue_redraw()
		for k in tabs:
			tabs[k].modulate = Color.WHITE if k == tab else Color(1, 1, 1, 0.55)
			tabs[k].add_theme_color_override("font_color", ACCENT if k == tab else Color.WHITE)
		specs.rows = []
		specs.steps = Vector2i(-1, 0)
		info_lbl.text = ""
		act.disabled = false
		match tab:
			"ships":
				var id: String = Ships.ORDER[item]
				var s: Dictionary = Ships.SHIPS[id]
				name_lbl.text = kit.tr(s.name).to_upper()
				for q in [["Engine", (float(s.thrust) - 0.7) / 0.65], ["Turning", (float(s.turn) - 0.5) / 0.95], ["Fuel", (float(s.fuel) - 0.5) / 0.85], ["Legs", (float(s.legs) - 0.6) / 0.7], ["Hull", float(s.hull) / 165.0]]:
					specs.rows.append([kit.tr(q[0]), q[1]])
				if p.owns_ship(id):
					_set_act("FLYING THIS ONE" if p.ship() == id else "PICK", p.ship() == id)
				else:
					_set_price(int(s.price))
				g.show_lander(id, g.paint)
			"up":
				var id: String = Ships.UP_ORDER[item]
				var u: Dictionary = Ships.UPGRADES[id]
				var r: int = p.rank(id)
				name_lbl.text = kit.tr(u.name).to_upper()
				specs.steps = Vector2i(r, Ships.rank_max(id))
				info_lbl.text = kit.tr({"tank": "8% more fuel each step", "engine": "5% more push each step", "legs": "8% harder landings each step", "hull": "14 more hull each step",
					"magnet": "Reaches pick-ups from further away", "battery": "One more charge of every ability"}[id])
				if r >= Ships.rank_max(id):
					_set_act("COMPLETE", true)
				else:
					_set_price(Ships.rank_price(id, r))
				g.show_lander(p.ship(), g.paint)
			"paint":
				var q: Array = Ships.PAINTS[item]
				name_lbl.text = kit.tr(q[0]).to_upper()
				if g.may_paint(item):
					_set_act("PAINTED" if g.paint == item else "PICK", g.paint == item)
				elif int(q[4]) < 0:
					info_lbl.text = kit.tr("For subscribers")
					_set_act("UNLOCK", false)
				else:
					act.text = kit.tr("BUY %d") % int(q[4])
					act.disabled = p.credits() < int(q[4])
				g.show_lander(p.ship(), item)
		fit(name_lbl, 60, name_lbl.size.x)
		specs.queue_redraw()

	func _set_act(word: String, off: bool) -> void:
		act.text = kit.tr(word)
		act.disabled = off

	func _set_price(full: int) -> void:
		var n: int = Prog.gear_price(full, HomeKit.full_access())
		act.text = kit.tr("BUY %d") % n
		act.disabled = g.prog.credits() < n
		if n < full:
			info_lbl.text = (info_lbl.text + "\n" if info_lbl.text != "" else "") + kit.tr("Subscribers pay 25% less")

	func _act() -> void:
		g.hangar_act(tab, item)
		_show_item()

	# ---------- layout ----------

	func layout_extra(s: Vector2) -> void:
		if s.x < 8.0 or play_btn == null:
			return
		var wide := s.x > s.y * 1.1
		var pad := 24.0
		if wide:
			var cw := minf(s.x * 0.42, 560.0)
			title_lbl.position = Vector2(pad + 100.0, 30.0)
			title_lbl.size = Vector2(s.x * 0.56 - 60.0, s.y * 0.2)
			title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			fit(title_lbl, int(s.y * 0.15), title_lbl.size.x)
			var x := pad + 40.0
			var top := minf(s.y * 0.40, s.y - 366.0)
			play_btn.position = Vector2(x, top)
			play_btn.size = Vector2(cw, 146)
			secondary.position = Vector2(x, top + 158.0)
			secondary.size = Vector2(cw, 96)
			icons.position = Vector2(x, top + 258.0)
			icons.size = Vector2(cw, 96)
		else:
			var colw := minf(s.x - pad * 2.0, 620.0)
			var cx := (s.x - colw) / 2.0
			title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			title_lbl.position = Vector2(pad, title_y(s))
			title_lbl.size = Vector2(s.x - pad * 2.0, s.y * 0.1)
			fit(title_lbl, int(s.y * 0.085), title_lbl.size.x)
			var y := minf(s.y * 0.66, s.y - 376.0)
			play_btn.position = Vector2(cx, y)
			play_btn.size = Vector2(colw, 150)
			secondary.position = Vector2(cx, y + 164.0)
			secondary.size = Vector2(colw, 96)
			icons.position = Vector2(cx, y + 264.0)
			icons.size = Vector2(colw, 96)
		for id in decks:
			var d: Array = decks[id]
			var scr: Control = screens[id]
			var mini: Control = scr.get_node("Mini")
			mini.size = Vector2(92, 92)
			mini.position = Vector2(s.x - 116.0, 40.0)
			d[1].position = Vector2(pad + 100.0, 36.0) if wide else Vector2(pad, title_y(s))
			d[1].size = Vector2(s.x - (pad + 100.0) * 2.0, 110.0) if wide else Vector2(s.x - pad * 2.0, 116.0)
			fit(d[1], 92, d[1].size.x)
			var bw := minf(s.x - 220.0, 480.0)
			var y := s.y - (150.0 if wide else 240.0)
			d[3].position = Vector2((s.x - bw) / 2.0, y)
			d[3].size = Vector2(bw, 116)
			d[2].size = Vector2(s.x - 40.0, 40.0)
			d[2].position = Vector2(20.0, y - 62.0)
			fit(d[2], 30, d[2].size.x - 20.0)
			for i in 2:
				d[4 + i].size = Vector2(100, 120)
				d[4 + i].position = Vector2(6.0 if i == 0 else s.x - 106.0, y - 2.0)
			d[6].size = Vector2(s.x, 20)
			d[6].position = Vector2(0, y + 122.0)
		# the hangar: the lander has the upper half (upright) or the right side (wide)
		var hw := minf(s.x * 0.46, 600.0) if wide else s.x
		var hx := 0.0
		purse.size = Vector2(220, 60)
		purse.position = Vector2(s.x - 244.0, 54.0)
		var th: Control = screens.hangar.get_node("Keyword")
		th.position = Vector2(pad + 100.0, 36.0) if wide else Vector2(pad, title_y(s))
		th.size = Vector2(hw - 130.0, 90.0) if wide else Vector2(s.x - pad * 2.0, 100.0)
		fit(th, 88, th.size.x)
		var ty := (s.y * 0.20) if wide else minf(s.y * 0.56, s.y - 434.0)
		var tw := (hw - 30.0) / 3.0
		var i := 0
		var tab_fs := 32
		for k in tabs:
			tabs[k].size = Vector2(tw, 100)
			tabs[k].position = Vector2(hx + 15.0 + tw * i, ty)
			fit(tabs[k], 32, tw - 50.0)
			tab_fs = mini(tab_fs, tabs[k].get_theme_font_size("font_size"))
			i += 1
		for k in tabs:
			tabs[k].add_theme_font_size_override("font_size", tab_fs)
		name_lbl.size = Vector2(hw - 220.0, 76.0)
		name_lbl.position = Vector2(hx + 110.0, ty + 94.0)
		fit(name_lbl, 60, name_lbl.size.x)
		for q in 2:
			arrows[q].custom_minimum_size = Vector2(100, 100)
			arrows[q].size = Vector2(100, 100)
			arrows[q].position = Vector2(hx + (6.0 if q == 0 else hw - 106.0), ty + 102.0)
		var ay := s.y - (130.0 if wide else 150.0)
		specs.size = Vector2(minf(hw - 80.0, 520.0), minf(ay - ty - 190.0, 170.0))
		specs.position = Vector2(hx + (hw - specs.size.x) / 2.0, ty + 180.0)
		info_lbl.size = Vector2(hw - 60.0, 80.0)
		info_lbl.add_theme_font_size_override("font_size", 28 if ay - ty > 300.0 or not wide else 24)
		info_lbl.position = Vector2(hx + 30.0, ty + 172.0 if tab != "up" else specs.position.y + 34.0)
		if tab == "ships":
			info_lbl.position.y = ay - 48.0
		var bw := minf(hw - 80.0, 480.0)
		act.size = Vector2(bw, 112)
		act.position = Vector2(hx + (hw - bw) / 2.0, ay)
