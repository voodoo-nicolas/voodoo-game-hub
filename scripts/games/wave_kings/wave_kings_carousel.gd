extends RefCounted

## Wave Kings's menus, on the shared base menu_carousel.gd (games/wave_kings/MENU_MAP.md). Bespoke look: race day on
## the water, at sunset.
## LANDING (the name across the top, the boat in the middle, RACE - PLAY - MULTIPLAYER along the foot, 🏆 ⚙ Garage Shop
## in the corner) -> RACE (three photos standing in the water like sails) -> CHAMPIONSHIP (six trophies on pontoons in a
## sea that gets rougher, the cup's races as cards) or COURSE (four waters; each card's foot is that course's own swell)
## -> START.  GARAGE: the boat in its boathouse, what is yours on a strip below. SHOP (its own door on the Landing).
## Records, Options, How to Play and Pause are the kit's own cards. Thread: a little race boat that runs along.
## Look: wave_kings_style.gd · drawn parts: wave_kings_tiles.gd · pictures: tools/bake_wave_kings.gd.

const Base = preload("res://scripts/games/wave_kings/menu_carousel.gd")
const Warm = preload("res://scripts/games/wave_kings/warm_start.gd")
const Tracks = preload("res://scripts/games/wave_kings/wave_kings_tracks.gd")
const Unlocks = preload("res://scripts/games/wave_kings/wave_kings_unlocks.gd")
const HomeKit = preload("res://scripts/games/wave_kings/home_kit.gd")
const World = preload("res://scripts/games/wave_kings/wave_kings_world.gd")   # the Garage's stand
const S = preload("res://scripts/games/wave_kings/wave_kings_style.gd")
const T = preload("res://scripts/games/wave_kings/wave_kings_tiles.gd")
const ACCENT := Color("23d3f5")
const GOLD := Color("ffd23f")
const LANDING_ART := "res://games/wave_kings/landing_bg.jpg"   # the owner's picture (2026-12-30), its name painted in

static func build(kit, home: Control) -> Control:
	var m := Menu.new(kit)
	home.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return m

static func options(_kit, _body: VBoxContainer) -> void:
	pass

static func thread() -> Control:
	var m := BoatArt.new()
	m.custom_minimum_size = Vector2(90, 90)
	return m

static func card_look(overlay: Control, title_lbl: Label, nav: Button) -> void:
	Base.card_look(overlay, title_lbl, nav, ACCENT)

static func pause_look(title_lbl: Label) -> void:
	Base.pause_look(title_lbl, ACCENT)

static func draw_boat(c: CanvasItem, at: Vector2, r: float, a: float) -> void:
	T.skiff(c, at + Vector2(0, r * 0.25), r * 0.8, a)

class BoatArt extends Control:
	var t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(d: float) -> void:
		if is_visible_in_tree():
			t += d
			queue_redraw()

	func _draw() -> void:
		if size.x > 4.0:
			T.skiff(self, size / 2.0 + Vector2(0, size.y * 0.1), minf(size.x, size.y) * 0.4, t * 5.0)

## The Landing picture: a photo taken in the game (tools/bake_wave_kings.gd hero), breathing slowly, spray blowing by; or
## the owner's picture, whole.
class Hero extends Control:
	var t := 0.0
	var skull := false
	var night := 0.0              # Skull mode: the lagoon at night (only this picture, never the owner's)
	var owner_pic: Texture2D = null
	var pic: Texture2D = null

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		if ResourceLoader.exists(LANDING_ART):
			owner_pic = load(LANDING_ART) as Texture2D
		pic = T.pic("hero")

	## Where the owner's picture stands: whole, centred, against the top (on a tall screen under the back arrow).
	func pic_rect() -> Rect2:
		var ts := owner_pic.get_size()
		var k := minf(size.x / ts.x, size.y / ts.y)
		return Rect2(Vector2((size.x - ts.x * k) / 2.0, 0.0 if size.x > size.y * 1.1 else 112.0), ts * k)

	func _owner() -> void:
		var r := pic_rect()
		var side := r.position.x
		if side > 1.0:      # a longer screen: the picture's own edges, mirrored and going dark, carry it to the sides
			var ts := owner_pic.get_size()
			var sw := side * ts.x / r.size.x
			draw_texture_rect_region(owner_pic, Rect2(0, 0, side, r.size.y), Rect2(0, 0, -sw, ts.y))
			draw_texture_rect_region(owner_pic, Rect2(r.end.x, 0, side, r.size.y), Rect2(ts.x - sw, 0, -sw, ts.y))
			for i in 2:      # clear where it meets the picture, nearly dark a little further out
				var u0: float = [0.0, 0.45][i] * side
				var u1: float = [0.45, 1.0][i] * side
				var c0 := Color(S.NIGHT, [0.0, 0.82][i])
				var c1 := Color(S.NIGHT, [0.82, 1.0][i])
				for x in [[side - u0, side - u1], [r.end.x + u0, r.end.x + u1]]:
					draw_polygon(PackedVector2Array([Vector2(x[0], 0), Vector2(x[1], 0), Vector2(x[1], r.end.y), Vector2(x[0], r.end.y)]), PackedColorArray([c0, c1, c1, c0]))
		draw_texture_rect(owner_pic, r, false)
		# a soft shade at the very foot: the small line under the buttons is read there
		var foot := Color(S.NIGHT, 0.0)
		draw_polygon(PackedVector2Array([Vector2(0, r.end.y * 0.86), Vector2(size.x, r.end.y * 0.86), Vector2(size.x, r.end.y), Vector2(0, r.end.y)]), PackedColorArray([foot, foot, Color(foot, 0.7), Color(foot, 0.7)]))
		# a slow gleam across it (life on top of the picture, the picture itself stays: STANDARDS §9.2)
		var x := r.position.x + r.size.x * (fmod(t * 0.12, 1.7) - 0.2)
		var lean := r.size.y * 0.35
		for i in 5:
			var a := maxf(x + i * 12.0, r.position.x)
			var b := minf(x + i * 12.0 + 12.0, r.end.x - lean)
			if a - lean >= r.position.x and b > a:
				draw_polygon(PackedVector2Array([Vector2(a, r.position.y), Vector2(b, r.position.y), Vector2(b - lean, r.end.y), Vector2(a - lean, r.end.y)]), PackedColorArray([Color(1, 1, 1, 0.05)]))

	func _process(d: float) -> void:
		if is_visible_in_tree():
			t += d
			night = move_toward(night, 1.0 if skull else 0.0, d * 2.5)
			queue_redraw()

	func _draw() -> void:
		if size.x < 8.0:
			return
		draw_rect(Rect2(Vector2.ZERO, size), S.NIGHT)
		if owner_pic != null:      # whole, never cropped (STANDARDS §9.1)
			_owner()
			return
		var wide := size.x > size.y * 1.1
		var full := Rect2(Vector2.ZERO, size)
		if not wide:
			full.size.y = size.y * 0.62
		T.photo(self, pic, PackedVector2Array([full.position, Vector2(full.end.x, 0), full.end, Vector2(0, full.end.y)]), Color.WHITE.lerp(Color(0.36, 0.5, 0.56), night), 1.045 + 0.02 * sin(t * 0.25), 0.5 + 0.01 * sin(t * 0.31), 0.5 if wide else 0.68)
		var dark := Color(0.01, 0.07, 0.12, 0.9)
		if wide:      # under the name, and the foot the buttons stand on
			draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, size.y * 0.34), Vector2(0, size.y * 0.34)]), PackedColorArray([Color(dark, 0.6), Color(dark, 0.6), Color(dark, 0.0), Color(dark, 0.0)]))
			draw_polygon(PackedVector2Array([Vector2(0, size.y * 0.62), Vector2(size.x, size.y * 0.62), size, Vector2(0, size.y)]), PackedColorArray([Color(dark, 0.0), Color(dark, 0.0), dark, dark]))
		else:
			draw_polygon(PackedVector2Array([Vector2(0, size.y * 0.42), Vector2(size.x, size.y * 0.42), Vector2(size.x, size.y * 0.63), Vector2(0, size.y * 0.63)]), PackedColorArray([Color(S.NIGHT, 0), Color(S.NIGHT, 0), S.NIGHT, S.NIGHT]))
		# spray, near and quick, far and slow
		for i in 26:
			var h := fmod(sin(i * 12.9898) * 43758.5453, 1.0)
			h = absf(h)
			var near := 0.4 + 0.6 * fmod(h * 7.0, 1.0)
			var x := fmod(h * 13.0 + t * 0.05 * near, 1.0)
			var y := fmod(h * 29.0, 1.0) * 0.8 + 0.1 + 0.02 * sin(t * near + i)
			var s := 2.0 + 5.0 * near
			draw_rect(Rect2(Vector2(x, y) * size, Vector2(s, s) * 0.6), Color(0.85, 0.96, 1.0, 0.4 * near * sin(PI * x)))

## WAVE KING, painted: wide letters, a line of crests run through under them by a race boat.
class Name extends Label:
	var t := 0.0
	var skull := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_theme_color_override("font_color", Color.WHITE)
		add_theme_color_override("font_outline_color", Color(0.01, 0.06, 0.1))

	func _process(d: float) -> void:
		if is_visible_in_tree():
			t += d
			queue_redraw()

	func _draw() -> void:
		var fs := get_theme_font_size("font_size")
		var w := get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var y := size.y / 2.0 + fs * 0.42
		var u := 1.0 - pow(1.0 - clampf(t / 1.1, 0.0, 1.0), 3.0)
		S.wash(self, Rect2(0, y, w * u, fs * 0.16), Color(S.accent(skull), 0.95), t * 0.5)
		T.skiff(self, Vector2(maxf(w * u - fs * 0.3, fs * 0.3), y + fs * 0.05), fs * 0.24, t * 5.0, Color("ff5a3c") if not skull else S.accent(skull))

## The Garage's door on the Landing: the boat you drive.
class BoatIcon extends Control:
	var id := "marlin"
	var label := ""
	var t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(d: float) -> void:
		if is_visible_in_tree():
			t += d
			queue_redraw()

	func _draw() -> void:
		var fs := int(clampf(size.y * 0.23, 15.0, 24.0))
		T.whole(self, T.pic("boat_" + id), Rect2(0, sin(t * 24.0) * 0.5, size.x, size.y - fs * 1.05))
		S.text(self, Vector2(0, size.y - fs * 0.18), label, fs, Color.WHITE, size.x, HORIZONTAL_ALIGNMENT_CENTER)

## The Shop's door on the Landing: a stall of planks under a striped sheet, a coin on it.
class ShopIcon extends Control:
	var label := ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var fs := int(clampf(size.y * 0.23, 15.0, 24.0))
		var h := size.y - fs * 1.05
		var w := minf(size.x * 0.8, h * 1.25)
		var o := Vector2(size.x / 2.0 - w / 2.0, 0)
		draw_rect(Rect2(o + Vector2(w * 0.07, h * 0.3), Vector2(w * 0.86, h * 0.68)), Color("0a2c40"))
		for i in 3:
			draw_rect(Rect2(o + Vector2(w * 0.1, h * (0.62 + i * 0.12)), Vector2(w * 0.8, h * 0.1)), Color("9a6a3e").darkened(0.12 * i))
		for i in 6:      # the sheet
			var c := Color("12a9d6") if i % 2 == 0 else Color("fff3df")
			var x := o.x + w * i / 6.0
			draw_colored_polygon(PackedVector2Array([Vector2(lerpf(x, size.x / 2.0, 0.12), h * 0.06), Vector2(lerpf(x + w / 6.0, size.x / 2.0, 0.12), h * 0.06), Vector2(x + w / 6.0, h * 0.36), Vector2(x + w / 12.0, h * 0.44), Vector2(x, h * 0.36)]), c)
		S.coin(self, Vector2(size.x / 2.0, h * 0.56), h * 0.17)
		S.text(self, Vector2(0, size.y - fs * 0.18), label, fs, Color.WHITE, size.x, HORIZONTAL_ALIGNMENT_CENTER)

## ◀ ▶: a bold arrow that nudges the way it points.
class Chevron extends Control:
	var dir := 1
	var t := 0.0
	var btn: Button

	func _init(p_dir: int, p_btn: Button) -> void:
		dir = p_dir
		btn = p_btn
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(d: float) -> void:
		if is_visible_in_tree():
			t += d
			queue_redraw()

	func _draw() -> void:
		var s := minf(size.x, size.y)
		var o := size / 2.0 + Vector2(dir * sin(t * 4.0) * s * 0.04, 0)
		var k := s * (0.3 if not btn.is_hovered() else 0.35)
		var pts := PackedVector2Array([o + Vector2(-dir * k * 0.7, -k), o + Vector2(dir * k * 0.9, 0), o + Vector2(-dir * k * 0.7, k), o + Vector2(-dir * k * 0.25, 0)])
		var edge := PackedVector2Array()
		for p in pts:
			edge.append(o + (p - o) * 1.28)
		draw_colored_polygon(edge, Color(0.01, 0.05, 0.08, 0.85))
		draw_colored_polygon(pts, GOLD if not btn.is_pressed() else ACCENT)

## The parts of the Garage's and the Shop's strip.
class Rack:
	var kinds: Array = []         # Boat / Rider / Color / Trail
	var plates                    # T.Plates
	var arrows: Array = []
	var title: Label
	var need: Label
	var act: Button = null        # the Shop's BUY

class Menu extends Base:
	const HEAD := 100.0           # height of a screen's head
	var stage: ColorRect          # what is behind the screens without a picture of their own
	var heads := {}               # screen id -> [Head, BackButton]
	var bands := {}               # screen id -> [Band]
	var hero: Hero
	var title_lbl: Name
	var play_btn: Button
	var ride_btn: Button
	var duo_btn: Button
	var icons: HBoxContainer
	var boat_icon: BoatIcon
	# championship
	var regatta                  # T.Regatta
	var cup_cards                 # T.CourseCards
	var cup_name: Label
	var cup_info: Label
	var cup_pick := 0
	var starts := {}
	# course
	var pick_mode := "race"
	var course_cards              # T.CourseCards
	var region: Label
	var arrows: Array = []
	var rule_btn: Button
	var medal_info: Control
	# garage
	var box: SubViewportContainer
	var stand = null              # the World with one boat in it (made when the Garage first opens)
	var kind := "boat"
	var item_i := 0
	var racks := {}               # "garage" / "shop" -> Rack

	func accent() -> Color:
		return S.accent(_skull())

	var _dressed := false
	func _skull() -> bool:
		return g != null and str(g.skin) == "voodoo"

	func thread_art() -> Control:
		return BoatArt.new()

	func _framed(id: String, type: String, head: String, coins: bool = false) -> Control:
		var scr := add_screen(id, type, null, false)
		var h = T.Head.new()
		h.head = head
		h.coins = 0 if coins else -1
		scr.add_child(h)
		var back = T.BackButton.new()
		back.tooltip_text = kit.tr("Back")
		back.pressed.connect(kit.back_screen)
		kit.role(back, "nav")
		scr.add_child(back)
		heads[id] = [h, back]
		return scr

	func _go(word: String, cb: Callable) -> Button:
		var b = S.RaceButton.make("go", kit.tr(word), cb)
		b.name = "Go"
		b.tint = S.PLAY
		kit.role(b, "dominant")
		return b

	func _side(word: String, cb: Callable, role: String = "primary") -> Button:
		var b = S.RaceButton.make("side", word, cb)
		kit.role(b, role)
		return b

	func build_screens() -> void:
		stage = S.stage()
		add_child(stage)
		stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		# ---- LANDING
		hero = Hero.new()
		hero.name = "Hero"
		var land := add_screen("landing", "landing", hero, false)
		land.add_child(hero)
		_bare(corner(land, "←", kit._on_hub_pressed))
		title_lbl = Name.new()
		title_lbl.name = "Title"
		title_lbl.text = "WAVE KING"
		title_lbl.add_theme_font_override("font", S.title_font(self))
		land.add_child(title_lbl)
		play_btn = _go("PLAY", _on_play)
		play_btn.name = "Play"
		land.add_child(play_btn)
		ride_btn = _side(kit.tr("Race").to_upper(), kit.go_screen.bind("modes"))
		land.add_child(ride_btn)
		var online: bool = g.has_online()      # an older app has no tables: then this is the split screen
		duo_btn = _side(kit.tr("Multiplayer").to_upper() if online else kit.tr("2 PLAYERS"), kit.go_screen.bind("multi") if online else _open_courses.bind("versus"))
		land.add_child(duo_btn)
		icons = HBoxContainer.new()
		icons.name = "Icons"
		icons.add_theme_constant_override("separation", 22)
		icons.add_child(_bare(icon("🏆", kit.go_screen.bind("records"))))
		icons.add_child(_bare(icon("⚙", kit.go_screen.bind("options"))))
		var gb := _bare(icon("", kit.go_screen.bind("garage")))
		gb.name = "Garage"
		gb.custom_minimum_size = Vector2(150, 100)
		boat_icon = BoatIcon.new()
		boat_icon.label = kit.tr("Garage").to_upper()
		gb.add_child(boat_icon)
		boat_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icons.add_child(gb)
		# the Shop has its own door (owner 2026-12-26: "the store is NOT the garage")
		var sb := _bare(icon("", kit.go_screen.bind("shop")))
		sb.name = "Shop"
		sb.custom_minimum_size = Vector2(120, 100)
		var stall := ShopIcon.new()
		stall.label = kit.tr("Shop").to_upper()
		sb.add_child(stall)
		stall.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icons.add_child(sb)
		land.add_child(icons)

		# the boat in its boathouse stands behind the Garage
		box = SubViewportContainer.new()
		box.stretch = true
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.visible = false
		add_child(box)
		move_child(box, stage.get_index() + 1)

		# ---- RACE, MULTIPLAYER
		_framed("modes", "modes", kit.tr("Race").to_upper())
		_band("modes", kit.tr("Championship").to_upper(), "redgorge", "cup", kit.go_screen.bind("cup"))
		_band("modes", kit.tr("Single Race").to_upper(), "oldharbor", "flag", _open_courses.bind("race"))
		_band("modes", kit.tr("Practice").to_upper(), "pinewater", "clock", _open_courses.bind("practice"))
		if online:
			_framed("multi", "modes", kit.tr("Multiplayer").to_upper())
			_band("multi", kit.tr("Same Screen").to_upper(), "oldharbor", "duo", _open_courses.bind("versus"))
			_band("multi", kit.tr("Host Online").to_upper(), "neondocks", "host", _open_courses.bind("online"))
			_band("multi", kit.tr("Join Online").to_upper(), "glaciergate", "join", Callable(g, "online_join"))

		# ---- CHAMPIONSHIP
		var cup := _framed("cup", "setup", kit.tr("Championship").to_upper())
		regatta = T.Regatta.new()
		regatta.on_pick = _pick_cup
		cup.add_child(regatta)
		cup_name = _line(cup, 40, GOLD)
		cup_info = _line(cup, 24, Color.WHITE)
		cup_cards = T.CourseCards.new()
		cup.add_child(cup_cards)
		starts["cup"] = _go("START", _start_cup)
		cup.add_child(starts["cup"])

		# ---- COURSE
		var trk := _framed("track", "setup", kit.tr("Course").to_upper())
		arrows = _arrow_pair(trk, _step_region)
		region = _line(trk, 40, Color.WHITE)
		region.name = "Region"
		course_cards = T.CourseCards.new()
		course_cards.on_pick = _pick_card
		trk.add_child(course_cards)
		rule_btn = _side("", _step_rule, "choice")
		rule_btn.name = "Rule"
		trk.add_child(rule_btn)
		medal_info = Medals.new()
		trk.add_child(medal_info)
		starts["track"] = _go("START", _start_track)
		trk.add_child(starts["track"])

		# ---- GARAGE (what is yours) and SHOP (what there is to get): the same rack under the same boat
		for id in ["garage", "shop"]:
			var scr := _framed(id, "setup", kit.tr("Garage" if id == "garage" else "Shop").to_upper(), true)
			var r := Rack.new()
			for k in Unlocks.KINDS:
				var kb = S.RaceButton.make("bare", kit.tr(str(Unlocks.KIND_NAMES[k])).to_upper(), _pick_kind.bind(k))
				kit.role(kb, "choice")
				scr.add_child(kb)
				r.kinds.append(kb)
			r.plates = T.Plates.new()
			r.plates.shop = id == "shop"
			r.plates.on_pick = _pick_item
			r.plates.state = _item_state
			scr.add_child(r.plates)
			r.arrows = _arrow_pair(scr, _step_page)
			r.title = _line(scr, 44, GOLD)
			r.need = _line(scr, 24, Color.WHITE)
			if id == "shop":
				r.act = _go("BUY", _act)
				scr.add_child(r.act)
			racks[id] = r

	func _band(id: String, word: String, track: String, sign_: String, cb: Callable) -> void:
		var b = T.Band.new()
		b.word = word
		b.tooltip_text = word
		b.tex = T.pic("track_" + track)
		b.sign_ = sign_
		b.pressed.connect(cb)
		kit.role(b, "choice")
		screens[id].add_child(b)
		if not bands.has(id):
			bands[id] = []
		b.nr = bands[id].size()
		bands[id].append(b)

	func _arrow_pair(on: Control, step: Callable) -> Array:
		var out: Array = []
		for d in [-1, 1]:
			var a := Button.new()
			a.tooltip_text = kit.tr("Previous") if d < 0 else kit.tr("Next")
			a.focus_mode = Control.FOCUS_NONE
			a.custom_minimum_size = Vector2(98, 98)
			_bare(a)
			var chev := Chevron.new(d, a)
			a.add_child(chev)
			chev.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			kit.role(a, "nav")
			a.pressed.connect(step.bind(d))
			on.add_child(a)
			out.append(a)
		return out

	func _line(on: Control, fs: int, col: Color) -> Label:
		var l: Label = kit.label("", fs, col, false, true)
		l.add_theme_font_override("font", S.font(l))
		l.add_theme_color_override("font_outline_color", Color(0.01, 0.05, 0.08, 0.9))
		l.add_theme_constant_override("outline_size", 8)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.clip_text = true
		var air := StyleBoxEmpty.new()      # the letters lean: the last one needs room beyond its own width
		air.content_margin_right = 14.0
		l.add_theme_stylebox_override("normal", air)
		on.add_child(l)
		return l

	func _bare(b: Button) -> Button:
		var none := StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(st, none)
		b.add_theme_font_size_override("font_size", 50)
		b.add_theme_color_override("font_hover_color", GOLD)
		b.add_theme_color_override("font_pressed_color", ACCENT)
		b.add_theme_color_override("font_outline_color", Color(0.01, 0.05, 0.08, 0.85))
		b.add_theme_constant_override("outline_size", 10)
		return b

	func _can_resume() -> bool:
		return kit.cfg.has("save_path") and FileAccess.file_exists(str(kit.cfg.save_path))

	func _on_play() -> void:
		if _can_resume():
			kit._on_resume()
		else:
			kit.play_now(Callable(g, "start_last"))

	# ---------- cups and courses ----------

	func _open_courses(mode: String) -> void:
		pick_mode = mode
		if mode == "practice" and (g.prefs.best as Dictionary).is_empty():
			g.prefs.track = Tracks.SCHOOL      # the first time: where it is taught
		elif mode != "practice" and int(g.prefs.track) >= Tracks.races():
			g.prefs.track = 0
		kit.go_screen("track")

	func _pick_cup(i: int) -> void:
		cup_pick = i
		if g.cup_open(i):
			g.prefs.cup = i
			g.save_prefs()
		_refresh_picks()

	## The four waters the Course screen shows. The Training Bay is for practice only.
	func groups() -> Array:
		return [{"name": "Calm Water", "tracks": [Tracks.SCHOOL, 0, 1, 2, 3] if pick_mode == "practice" else [0, 1, 2, 3]}, {"name": "Narrow Water", "tracks": [4, 5, 8, 9]},
			{"name": "Wild Water", "tracks": [6, 7, 10, 11]}, {"name": "Deep Water", "tracks": [12, 13, 14, 15]}]

	func _group_of(ti: int) -> int:
		var all := groups()
		for i in all.size():
			if ti in all[i].tracks:
				return i
		return 0

	func _set_track(ti: int) -> void:
		g.prefs.track = ti
		g.save_prefs()
		_refresh_picks()

	func _step_region(d: int) -> void:
		var all := groups()
		_set_track(int(all[posmod(_group_of(int(g.prefs.track)) + d, all.size())].tracks[0]))

	func _pick_card(i: int) -> void:
		_set_track(int(groups()[_group_of(int(g.prefs.track))].tracks[i]))

	func _step_rule() -> void:
		g.prefs.rule = "ko" if str(g.prefs.rule) != "ko" else "race"
		g.save_prefs()
		_refresh_picks()

	func _start_cup() -> void:
		kit.play_now(Callable(g, "start_cup").bind(cup_pick))

	func _start_track() -> void:
		if pick_mode == "online":
			g.online_host(int(g.prefs.track))   # the table's lobby opens (the kit hides Home under it)
			return
		kit.play_now(Callable(g, "start").bind(pick_mode, int(g.prefs.track)))

	func _refresh_picks() -> void:
		var c: Dictionary = Tracks.CUPS[cup_pick]
		var demo: bool = HomeKit.demo("wave_kings")
		var demo_lock: bool = cup_pick > 0 and demo
		var is_open: bool = g.cup_open(cup_pick) and not demo_lock
		var cups: Array = []
		for i in Tracks.CUPS.size():
			cups.append({"id": Tracks.CUPS[i].id, "open": g.cup_open(i) and not (i > 0 and demo), "place": g.cup_place(i)})
		regatta.show_cups(cups, cup_pick)
		cup_name.text = kit.tr(str(c.name)).to_upper()
		fit(cup_name, 44, cup_name.size.x - 26.0)
		var place: int = g.cup_place(cup_pick)
		if not is_open:
			cup_info.text = "" if demo_lock else kit.tr("Finish in the top 3 of the %s") % kit.tr(str(Tracks.CUPS[Tracks.key_cup(cup_pick)].name))
		else:
			cup_info.text = kit.tr("Best: %s") % g.ordinal(place) if place < 9 else ""
		fit(cup_info, 26, cup_info.size.x - 26.0)
		var races: Array = []
		for r in (c.tracks as Array).size():
			var one: Dictionary = Tracks.race_of(cup_pick, r)
			var bits: Array = []
			if one.mirror:
				bits.append([kit.tr("Mirrored"), S.SKY])
			elif Tracks.one_way(int(one.track)):
				bits.append([kit.tr("A to B"), S.SKY])
			races.append({"track": int(one.track), "name": kit.tr(str(Tracks.TRACKS[int(one.track)].name)), "tag": str(r + 1), "mirror": one.mirror, "bits": bits, "lock": not is_open})
		cup_cards.show_races(races, -1)
		(starts["cup"] as Button).disabled = not is_open and not demo_lock
		starts["cup"].say(kit.tr("Full game").to_upper() if demo_lock else kit.tr("START"))
		# ---- the Course screen
		var practice := pick_mode == "practice"
		var ti := clampi(int(g.prefs.track), 0, Tracks.count() - 1)
		var group: Dictionary = groups()[_group_of(ti)]
		region.text = kit.tr(str(group.name)).to_upper()
		if region.size.x > 40.0:
			fit(region, 46, region.size.x - 24.0)
		var cards: Array = []
		for x in group.tracks:
			var tr_: Dictionary = Tracks.TRACKS[int(x)]
			var best: float = g.best_time(int(x))
			cards.append({"track": int(x), "name": kit.tr(str(tr_.name)), "bits": ([[g.time_text(best), GOLD]] if best > 0.0 else []) if practice else ([[kit.tr("A to B"), S.SKY]] if Tracks.one_way(int(x)) else []),
				"medal": int(g.prefs.medals.get(str(tr_.id), 0)) if practice else 0, "lock": g._demo_locked(int(x))})
		course_cards.show_races(cards, group.tracks.find(ti))
		rule_btn.visible = not practice
		medal_info.visible = practice
		if practice:
			medal_info.times = [g.time_text(Tracks.medal_time(ti, 1)), g.time_text(Tracks.medal_time(ti, 2)), g.time_text(Tracks.medal_time(ti, 3))]
			medal_info.have = int(g.prefs.medals.get(str(Tracks.TRACKS[ti].id), 0))
			medal_info.queue_redraw()
		# the race speed lives in Options: this slide asks for the course; the button beside START only turns laps into a knockout
		rule_btn.say((kit.tr("Knockout") if str(g.prefs.rule) == "ko" else (kit.tr("A to B") if Tracks.one_way(ti) else kit.tr("%d laps") % int(Tracks.TRACKS[ti].laps))).to_upper(), "", "flag")

	# ---------- the Garage ----------

	func _open_garage() -> void:
		if stand == null:
			var v := SubViewport.new()
			v.own_world_3d = true
			Warm.smooth(v)      # (until 2026-12-31: MSAA 2X everywhere)
			v.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
			# menus are drawn larger than their own units on big windows: draw the 3D view at the screen's real size, or
			# it shows as blocks (weak built-in chips: at its own size)
			var gpu := RenderingServer.get_video_adapter_name()
			var weak: bool = "Intel" in gpu and ("UHD" in gpu or "HD Graphics" in gpu)
			v.scaling_3d_scale = clampf(box.get_global_transform_with_canvas().get_scale().x * box.get_viewport().get_screen_transform().get_scale().x, 1.0, 1.0 if weak else 1.5)
			box.add_child(v)
			stand = World.new()
			v.add_child(stand)
			stand.skin = str(g.skin)
		layout_extra(size)

	func _show_look(more: Dictionary) -> void:
		if stand != null:
			var look: Dictionary = g.my_look(more)
			stand.preview(look.boat, look.col, look)
			_aim()

	## Where the boat stands in the picture: left of the words on a wide screen, over the strip.
	func _aim() -> void:
		var cam: Camera3D = box.get_child(0).get_camera_3d() if box.get_child_count() > 0 else null
		if cam == null:
			return
		var wide := size.x > size.y * 1.1
		cam.keep_aspect = Camera3D.KEEP_HEIGHT if wide else Camera3D.KEEP_WIDTH
		var low := wide and size.y < 600.0      # large text: the strip takes more of the height
		cam.fov = (40.0 if low else 33.0) if wide else (48.0 if str(kit.current_screen()) == "shop" else 42.0)
		var half := 10.5 * tan(deg_to_rad(cam.fov / 2.0))
		cam.h_offset = half * size.x / maxf(size.y, 1.0) * (0.2 if str(kit.current_screen()) == "shop" else 0.06) if wide else 0.0      # the Shop has its words at the right
		cam.v_offset = half * (-0.2 if low else -0.26) if wide else half * -0.45

	## The rack on the screen now (null: neither the Garage nor the Shop is).
	func _rack():
		return racks.get(str(kit.current_screen()))

	func _owned(k: String) -> Array:
		return Unlocks.list(k).filter(func(it): return g.owns(k, str(it.id)))

	func _pick_kind(k: String) -> void:
		kind = k
		var r = _rack()
		if r == null:
			return
		_aim()
		r.plates.kind = k
		r.plates.mine = _owned(k)
		var all: Array = r.plates.items()
		item_i = 0
		for i in all.size():      # the Garage opens at what is worn, the Shop at the first thing not theirs yet
			var id := str(all[i].id)
			if (r.plates.shop and all[i].get("price", 0) > 0 and not g.owns(k, id)) or (not r.plates.shop and id == g.worn(k)):
				item_i = i
				break
		r.plates.open_at(item_i)
		_refresh_garage()

	func _step_page(d: int) -> void:
		var r = _rack()
		r.plates.page = posmod(r.plates.page + d, r.plates.pages())
		r.plates.queue_redraw()

	func _pick_item(i: int) -> void:
		var r = _rack()
		item_i = i
		r.plates.pick = i
		if not r.plates.shop:      # yours: a tap puts it on
			g.choose(kind, str(r.plates.items()[i].id))
		_refresh_garage()

	## Next / previous thing in the strip (a gamepad's shoulder, reviews).
	func _step_item(d: int) -> void:
		var r = _rack()
		_pick_item(posmod(item_i + d, r.plates.items().size()))
		r.plates.open_at(item_i)

	func _item_state(i: int) -> String:
		var r = _rack()
		if r == null or i >= r.plates.items().size():
			return "own"
		var it: Dictionary = r.plates.items()[i]
		var id := str(it.id)
		if g.owns(kind, id):
			return "worn" if g.worn(kind) == id and not r.plates.shop else "own"
		return "earn" if it.has("need") else ("free" if HomeKit.full_access() else "buy")

	## The Shop's one button: BUY (when it can be afforded), GET IT (a subscriber), or nothing to do. Something with a
	## price that is out of reach opens the hub's offer. What is theirs already is changed in the Garage, not here.
	func _act() -> void:
		var id := str(racks.shop.plates.items()[item_i].id)
		if not g.owns(kind, id) and not g.buy(kind, id):
			kit.open_help_offer()
		_refresh_garage()

	func _refresh_garage() -> void:
		var r = _rack()
		if r == null:
			return
		var all: Array = r.plates.items()
		var it: Dictionary = all[clampi(item_i, 0, all.size() - 1)]
		var id := str(it.id)
		for i in r.kinds.size():
			r.kinds[i].on = Unlocks.KINDS[i] == kind
			r.kinds[i].queue_redraw()
		_show_look({kind: id})
		var hd = heads[str(kit.current_screen())][0]
		hd.coins = g.coins()
		hd.queue_redraw()
		for a in r.arrows:
			a.visible = r.plates.pages() > 1
		r.title.text = kit.tr(str(it.name)).to_upper()
		fit(r.title, 48, r.title.size.x - 26.0)
		var st := _item_state(item_i)
		if not r.plates.shop:
			r.need.text = kit.tr("%d of %d") % [all.size(), Unlocks.list(kind).size()] if kind != "boat" else kit.tr(str(Unlocks.HULLS[str(it.type)]))
		else:
			var word: String = {"own": kit.tr("Already yours"), "free": kit.tr("Get it"), "earn": kit.tr("Earn it")}.get(st, kit.tr("Buy"))
			r.act.say(word.to_upper() if st != "buy" else "%s  %d" % [word.to_upper(), int(it.price)], "", "coin" if st == "buy" else "")
			r.act.disabled = st in ["own", "earn"] or (st == "buy" and g.coins() < int(it.price) and not HomeKit.can_offer())
			r.act.tint = S.PLAY if st != "buy" else GOLD
			r.act.queue_redraw()
			match st:
				"earn": r.need.text = "★ " + g.need_text(it.need)
				"own": r.need.text = kit.tr("In your garage")
				"free": r.need.text = kit.tr("Free with your subscription")
				_: r.need.text = kit.tr("%d coins to go") % (int(it.price) - g.coins()) if g.coins() < int(it.price) else ""
			if kind == "boat":      # what kind of hull it is, first
				r.need.text = kit.tr(str(Unlocks.HULL_NAMES[str(it.type)])) + ("   " + r.need.text if r.need.text != "" else "")
		fit(r.need, 26, r.need.size.x - 26.0)

	## F9 in the Garage or the Shop: a subscriber sees both as a free player does, and pays with coins (F9 again: back).
	## It can only take something away, so it needs no lock.
	func _unhandled_key_input(e: InputEvent) -> void:
		if not (e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_F9) or _rack() == null:
			return
		HomeKit.access_test = -1 if HomeKit.access_test == 0 else 0
		for id in racks:
			heads[id][0].head = kit.tr("Garage" if id == "garage" else "Shop").to_upper() + (" · " + kit.tr("Free player").to_upper() if HomeKit.access_test == 0 else "")
			heads[id][0].place()
		_pick_kind(kind)

	func _process(dt: float) -> void:
		var id := str(kit.current_screen()) if kit != null else ""
		var show: bool = racks.has(id) and is_visible_in_tree()
		box.visible = show
		stage.visible = not show and id not in ["", "landing"]
		if stand != null and show:
			stand.turn(dt)
		if _dressed != _skull():      # the badge on the Landing: at once, not at the next screen
			_dress()

	func refresh() -> void:
		if boat_icon != null and g != null:
			boat_icon.id = g.worn("boat")
		var resume := _can_resume()
		var key := "resume_text" if resume else "play_sub"
		play_btn.say(kit.tr("RESUME") if resume else kit.tr("PLAY"), str(kit.cfg[key].call()) if kit.cfg.has(key) else "")

	func on_screen(id: String) -> void:
		super(id)
		_dress()
		if heads.has(id):
			heads[id][0].t = 0.0
		for i in (bands.get(id, []) as Array).size():
			bands[id][i].enter(0.07 * i)
		match id:
			"landing":
				title_lbl.t = 0.0
				refresh()
			"garage", "shop":
				_open_garage()
				_pick_kind(kind)
			"cup":
				cup_pick = clampi(int(g.prefs.cup), 0, Tracks.CUPS.size() - 1)
				_refresh_picks()
			"track":
				_refresh_picks()

	## The skin's colours on every drawn part.
	func _dress() -> void:
		var sk := _skull()
		_dressed = sk
		var set_ = get_node_or_null("/root/Settings")
		var still: bool = set_ != null and "reduce_motion" in set_ and set_.reduce_motion
		S.tint_stage(stage, sk, still)
		for part in [hero, regatta, cup_cards, course_cards, ride_btn, duo_btn, rule_btn, title_lbl, racks.garage.plates, racks.shop.plates] + racks.garage.kinds + racks.shop.kinds:
			part.skull = sk
			part.queue_redraw()
		for id in heads:
			for x in heads[id]:
				x.skull = sk
				x.queue_redraw()
		for id in bands:
			for b in bands[id]:
				b.skull = sk

	func layout_extra(s: Vector2) -> void:
		var wide := s.x > s.y * 1.1
		box.position = Vector2.ZERO
		box.size = s
		hero.position = Vector2.ZERO
		hero.size = s
		_place_landing(s, wide)
		for id in heads:
			var h = heads[id][0]
			var back = heads[id][1]
			back.position = Vector2(0, 8)
			back.size = Vector2(128.0 if wide else 104.0, HEAD)
			h.back_w = back.size.x
			h.big = 0.8
			h.position = Vector2(0, 8)
			h.size = Vector2(s.x, HEAD)
			h.place()
			while id == "track" and wide and h.big > (0.6 if s.y < 600.0 else 0.72) and h.end_x() > s.x - 36.0 - 196.0 - 330.0:      # the region stands beside it
				h.big -= 0.03
				h.place()
		var m := 36.0 if wide else 20.0
		var goh := clampf(s.y * 0.14, 98.0, 108.0)      # 48 dp at the least
		var gow := minf(s.x - m * 2.0, 460.0 if wide else 680.0)
		var foot := s.y - goh - (24.0 if wide else 34.0)
		var top := HEAD + 30.0
		# ---- the photos: side by side on a wide screen, over each other on a tall one
		for id in bands:
			var n: int = bands[id].size()
			var gap := 22.0 if wide else 16.0
			var w := (s.x - m * 2.0 - gap * (n - 1)) / n if wide else s.x - m * 2.0
			var h := s.y - top - 18.0 if wide else (s.y - top - 26.0 - gap * (n - 1)) / n
			for i in n:
				bands[id][i].position = Vector2(m + i * (w + gap), top) if wide else Vector2(m, top + i * (h + gap))
				bands[id][i].size = Vector2(w, h)
		# ---- Championship: the regatta, the races, the cup's name beside START
		var st: Control = starts["cup"]
		st.size = Vector2(gow, goh)
		st.position = Vector2(s.x - gow - m if wide else (s.x - gow) / 2.0, foot)
		regatta.position = Vector2(0, HEAD - (34.0 if wide else -10.0))
		regatta.size = Vector2(s.x, s.y * (0.43 if s.y > 600.0 else 0.36) if wide else s.y * 0.28)      # large text: the races need the room
		var y: float = regatta.position.y + regatta.size.y + (18.0 if s.y > 600.0 else 8.0)
		if wide:
			cup_cards.position = Vector2(m, y)
			cup_cards.size = Vector2(s.x - m * 2.0, foot - y - 20.0)
			cup_name.position = Vector2(m, foot + 2.0)
			cup_name.size = Vector2(s.x - gow - m * 3.0, goh * 0.56)
			cup_info.position = Vector2(m, foot + goh * 0.6)
			cup_info.size = Vector2(s.x - gow - m * 3.0, goh * 0.38)
		else:
			cup_name.position = Vector2(m, y)
			cup_name.size = Vector2(s.x - m * 2.0, 60.0)
			cup_info.position = Vector2(m, y + 60.0)
			cup_info.size = Vector2(s.x - m * 2.0, 38.0)
			cup_cards.position = Vector2(m, y + 112.0)
			cup_cards.size = Vector2(s.x - m * 2.0, foot - y - 112.0 - 22.0)
		cup_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		cup_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		# ---- Course: ‹ region › at the right of the head on a wide screen
		var rw := minf(minf(s.x * 0.5, 560.0), s.x - m - heads["track"][0].end_x() - 6.0) if wide else s.x - m * 2.0
		var rx := s.x - rw - m if wide else m
		var ry := 12.0 if wide else top
		region.position = Vector2(rx + 98.0, ry)
		region.size = Vector2(rw - 196.0, 98.0)
		fit(region, 46, region.size.x - 24.0)
		for i in 2:
			arrows[i].size = Vector2(98, 98)
			arrows[i].position = Vector2(rx if i == 0 else rx + rw - 98.0, ry)
		var opts: float = foot if wide else foot - 118.0
		st = starts["track"]
		st.size = Vector2(gow, goh)
		st.position = Vector2(s.x - gow - m if wide else (s.x - gow) / 2.0, foot)
		var ow := minf(s.x - gow - m * 3.0, 400.0) if wide else s.x - m * 2.0
		var oh := goh if wide else 100.0
		rule_btn.position = Vector2(m, opts)
		rule_btn.size = Vector2(ow, oh)
		medal_info.position = Vector2(m, opts)
		medal_info.size = Vector2(s.x - gow - m * 3.0 if wide else ow, oh)
		var cy := top + 6.0 if wide else ry + 112.0
		course_cards.position = Vector2(m, cy)
		course_cards.size = Vector2(s.x - m * 2.0, opts - cy - 24.0)
		# ---- Garage and Shop: the boat in the light, what is picked at the right, the strip of plates at the foot
		for id in racks:
			var r = racks[id]
			var shop: bool = id == "shop"
			r.plates.cols = 6 if wide else 4
			r.plates.rows = 1 if wide else 2
			var ph := clampf(s.y * 0.25, 150.0, 210.0) if wide else s.y * 0.27
			var px := m + 98.0 if wide else m
			r.plates.size = Vector2(s.x - px * 2.0, ph)
			r.plates.position = Vector2(px, s.y - ph - 16.0 if wide else (foot if shop else s.y - 24.0) - ph - 20.0)
			var ky: float = r.plates.position.y - 104.0
			var aw := minf(s.x * 0.36, 400.0)
			var kw := minf((s.x - m * 2.0 - aw - 18.0) / 4.0, 180.0) if wide else (s.x - m * 2.0) / 4.0
			for i in r.kinds.size():
				r.kinds[i].size = Vector2(kw, 98.0)
				r.kinds[i].fs_max = int(kw * 0.215)
				r.kinds[i].position = Vector2(m + i * kw, ky)
			for i in 2:
				r.arrows[i].size = Vector2(98, 98)
				if wide:
					r.arrows[i].position = Vector2(m - 10.0 if i == 0 else s.x - m - 88.0, r.plates.position.y + ph / 2.0 - 60.0)
				else:
					r.arrows[i].position = Vector2(m - 14.0 if i == 0 else s.x - m - 84.0, ky - 92.0)
			if wide:
				var nw := s.x * 0.36
				var nx := s.x - nw - m
				var ny := ky - 14.0 if shop else ky + 88.0
				if shop:
					r.act.size = Vector2(aw, goh)
					r.act.position = Vector2(s.x - m - r.act.size.x, ny)
				r.need.position = Vector2(nx, ny - 48.0)
				r.need.size = Vector2(nw, 40.0)
				r.title.position = Vector2(nx, ny - 114.0)
				r.title.size = Vector2(nw, 64.0)
			else:
				if shop:
					r.act.size = Vector2(gow, goh)
					r.act.position = Vector2((s.x - gow) / 2.0, foot)
				r.title.position = Vector2(m + 90.0, ky - 92.0)
				r.title.size = Vector2(s.x - (m + 90.0) * 2.0, 52.0)
				r.need.position = Vector2(m + 90.0, ky - 40.0)
				r.need.size = Vector2(s.x - (m + 90.0) * 2.0, 36.0)
			for l in [r.title, r.need]:
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if wide else HORIZONTAL_ALIGNMENT_CENTER
			r.plates.place()
			r.plates.open_at(item_i)
		_aim()

	func _place_landing(s: Vector2, wide: bool) -> void:
		title_lbl.visible = hero.owner_pic == null      # the picture carries its own name
		if hero.owner_pic != null:
			_place_on_picture(s, wide)
			return
		var low := wide and s.y < 600.0      # large text
		var f: Font = S.title_font(self)
		var fs := int(s.y * (0.21 if not low else 0.19)) if wide else int(s.x * 0.17)
		var room := s.x * 0.86
		while fs > 20 and f.get_string_size("WAVE KING", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
			fs -= 2
		fs = maxi(fs, 8)      # laid out once before it has a size
		title_lbl.add_theme_font_size_override("font_size", fs)
		title_lbl.add_theme_constant_override("outline_size", int(fs * 0.16))
		var tw := f.get_string_size("WAVE KING", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		title_lbl.size = Vector2(tw + 8.0, fs * 1.25)
		icons.reset_size()
		var ih := 100.0
		if wide:
			title_lbl.position = Vector2((s.x - tw) / 2.0, 104.0 if not low else 92.0)
			icons.size.y = ih
			icons.position = Vector2(s.x - icons.get_combined_minimum_size().x - 128.0, 8.0)      # the corner is the Skull Mode badge's
			var m := 28.0
			var ph := clampf(s.y * 0.18, 100.0, 132.0)
			var sh := 98.0
			var pw := s.x * 0.34
			var sw := minf((s.x - pw - m * 2.0 - 36.0) / 2.0, 380.0)
			var y := s.y - ph - 50.0      # the small footer line lies under the buttons
			play_btn.position = Vector2((s.x - pw) / 2.0, y)
			play_btn.size = Vector2(pw, ph)
			ride_btn.position = Vector2(play_btn.position.x - 18.0 - sw, y + (ph - sh) / 2.0)
			duo_btn.position = Vector2(play_btn.position.x + pw + 18.0, y + (ph - sh) / 2.0)
			for b in [ride_btn, duo_btn]:
				b.size = Vector2(sw, sh)
			return
		var cw := minf(s.x - 48.0, 640.0)
		var x := (s.x - cw) / 2.0
		title_lbl.position = Vector2((s.x - tw) / 2.0, s.y * 0.1)
		var ph := 120.0
		var y := s.y * 0.6
		play_btn.position = Vector2(x, y)
		play_btn.size = Vector2(cw, ph)
		var rw := (cw - 14.0) * 0.4      # MULTIPLAYER is the longer word: it gets the wider share
		ride_btn.position = Vector2(x, y + ph + 16.0)
		ride_btn.size = Vector2(rw, 98.0)
		duo_btn.position = Vector2(x + rw + 14.0, y + ph + 16.0)
		duo_btn.size = Vector2(cw - 14.0 - rw, 98.0)
		icons.position = Vector2(x, y + ph + 98.0 + 28.0)
		icons.size = Vector2(cw, ih)

	## The four small doors in a row; `tap` = their height. Returns the row's width.
	func _doors(tap: float) -> float:
		var k := tap / 100.0
		icons.add_theme_constant_override("separation", int(16.0 * k))
		for i in icons.get_child_count():
			var b: Control = icons.get_child(i)
			b.custom_minimum_size = Vector2([96.0, 96.0, 150.0, 120.0][i] * k, tap)
			if i < 2:
				b.add_theme_font_size_override("font_size", int(50.0 * maxf(k, 0.8)))
		icons.reset_size()
		return icons.get_combined_minimum_size().x

	## Over the owner's picture: one row along the water at its foot, the name and the boats stay clear.
	func _place_on_picture(s: Vector2, wide: bool) -> void:
		if not wide:      # upright: everything under the picture
			var cw := minf(s.x - 48.0, 640.0)
			var x := (s.x - cw) / 2.0
			var y: float = maxf(hero.pic_rect().end.y + 48.0, s.y * 0.5)
			play_btn.position = Vector2(x, y)
			play_btn.size = Vector2(cw, 120)
			var rw := (cw - 14.0) * 0.4      # MULTIPLAYER is the longer word: it gets the wider share
			ride_btn.position = Vector2(x, y + 136.0)
			ride_btn.size = Vector2(rw, 98)
			duo_btn.position = Vector2(x + rw + 14.0, y + 136.0)
			duo_btn.size = Vector2(cw - 14.0 - rw, 98)
			icons.position = Vector2((s.x - _doors(100.0)) / 2.0, y + 262.0)
			return
		var low := s.y < 600.0      # large text: the same finger size is fewer units
		var tap := 100.0 if not low else 74.0
		var m := 28.0
		var foot := s.y - 44.0      # the small footer line lies under the buttons
		var iw := _doors(tap)
		var y := foot - tap
		var room := s.x - m * 2.0 - iw - 20.0 - 24.0
		var pw := room * 0.36
		var rw := room * 0.27
		ride_btn.position = Vector2(m, y)
		ride_btn.size = Vector2(rw, tap)
		play_btn.position = Vector2(m + rw + 12.0, y)
		play_btn.size = Vector2(pw, tap)
		duo_btn.position = Vector2(m + rw + pw + 24.0, y)
		duo_btn.size = Vector2(room - pw - rw, tap)
		icons.position = Vector2(s.x - m - iw, y)

## Practice: the three lap times to beat, the won ones ticked.
class Medals extends Control:
	var times: Array = []
	var have := 0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x / 3.0
		for i in times.size():
			var x := i * w
			var fs := int(minf(size.y * 0.34, w * 0.2))
			var won: bool = have > 0 and have <= i + 1
			draw_circle(Vector2(x + fs * 0.8, size.y / 2.0), fs * 0.62, S.MEDALS[i] if not won else S.GO)
			draw_circle(Vector2(x + fs * 0.8, size.y / 2.0), fs * 0.44, (S.MEDALS[i] as Color).darkened(0.25))
			if won:
				var c := Vector2(x + fs * 0.8, size.y / 2.0)
				draw_polyline(PackedVector2Array([c + Vector2(-0.26, 0) * fs, c + Vector2(-0.06, 0.2) * fs, c + Vector2(0.3, -0.22) * fs]), Color.WHITE, fs * 0.14, true)
			S.text(self, Vector2(x + fs * 1.7, size.y / 2.0 + fs * 0.36), str(times[i]), fs, S.MEDALS[i], w - fs * 1.8)
