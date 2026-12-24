extends RefCounted

## Chess menus on the carousel standard (menu-redesign skill; FLAGSHIP tier: games/chess/MENU_MAP.md).
## Built on the shared base menu_carousel.gd. One canvas, many camera positions: every slide is a
## different crop of the Landing's candle-lit board photo, which glides in as the slide opens.
## Slides: LANDING (PLAY / RESUME, MODES, LEARN, 🏆 ⚙) -> MODES (Computer / Friends / Ongoing) ->
## LEVEL (Easy / Medium / Hard, + a clock chip) -> CLOCK ; FRIENDS (Same phone / Online /
## Daily games) ; LEARN (Lessons / Puzzles / Daily lesson / Shop). Records, Options, How to Play and
## Pause are the kit's cards in the game's colours. Thread: a knight that hops in on every slide.
## Every door picture is drawn in code from the game's own pieces (ChessPieces).

const Base = preload("res://scripts/games/chess/menu_carousel.gd")
const Pieces = preload("res://scripts/games/chess/chess_pieces.gd")
const PHOTO := "res://games/chess/landing_bg.jpg"
const ACCENT := Color("e8c15a")
const CLOCK_DOORS := {"nolimit": 0, "blitz": 4, "rapid": 7, "classic": 10}  # key -> CLOCK_PRESETS index
const WHITE_SET := {"light": Color("fbf3dc"), "dark": Color("d2bf8c"), "line": Color("1a140c"), "detail": Color(0.25, 0.18, 0.08, 0.6)}
const BLACK_SET := {"light": Color("5b5b68"), "dark": Color("15151d"), "line": Color("050506"), "detail": Color(1, 0.85, 0.5, 0.45)}
const GOLD_SET := {"light": Color("fff0b8"), "dark": Color("c9962e"), "line": Color("2a1c05"), "detail": Color(0.3, 0.2, 0.05, 0.6)}

static func build(kit, home: Control) -> Control:
	var m := Menu.new(kit)
	home.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return m

## Kit cfg "options": the style's own Options lines. The clock presets (all 12) live here, not on a slide.
static func options(kit, body: VBoxContainer) -> void:
	if kit.cfg.has("extra"):
		kit.cfg.extra.call(body)

static func card_look(overlay: Control, title_lbl: Label, nav: Button, color: Color = ACCENT) -> void:
	Base.card_look(overlay, title_lbl, nav, color)

static func pause_look(title_lbl: Label, color: Color = ACCENT) -> void:
	Base.pause_look(title_lbl, color)

## The thread for the kit's cards (cfg "thread").
static func thread() -> Control:
	return Art.new("thread")


class Menu extends Base:
	var play_btn: Button
	var play_sub: Label
	var modes_btn: Button
	var learn_btn: Button
	var icons: HBoxContainer
	var heroes := {}
	var clock_chip: Button
	var clock_doors := {}
	var online_door: Button

	func accent() -> Color:
		return ACCENT

	func thread_art() -> Control:
		return Art.new("thread")

	func build_screens() -> void:
		# LANDING
		var land := add_screen("landing", "landing", _hero("landing"))
		corner(land, "←", kit._on_hub_pressed)
		title(land, kit.tr("Chess").to_upper())
		play_btn = go_button("PLAY", _on_play, 140)
		land.add_child(play_btn)
		play_sub = kit.label("", 24, INK, false, true)
		play_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		play_btn.add_child(play_sub)
		play_sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		play_sub.offset_top = -44
		play_sub.offset_bottom = -10
		modes_btn = _pill_to(land, "Modes", "modes")
		learn_btn = _pill_to(land, "Learn", "learn")
		icons = HBoxContainer.new()
		icons.name = "Icons"
		icons.alignment = BoxContainer.ALIGNMENT_CENTER
		icons.add_theme_constant_override("separation", 28)
		icons.add_child(icon("🏆", kit.show_records))
		icons.add_child(icon("⚙", kit._show_options))
		land.add_child(icons)
		# MODES: Computer / Friends / Ongoing
		var ms := _slide("modes", "modes", "Modes")
		var row := door_row(ms)
		door(row, kit.tr("Computer").to_upper(), Art.new("cpu"), kit.go_screen.bind("level"))
		door(row, kit.tr("Friends").to_upper(), Art.new("friends"), kit.go_screen.bind("friends"))
		door(row, kit.tr("Ongoing").to_upper(), Art.new("ongoing"), _call.bind("_open_ongoing"))
		# HOW STRONG?: three doors + the clock chip
		var ls := _slide("level", "setup", "Level")
		var lrow := door_row(ls)
		for k in ["easy", "medium", "hard"]:
			door(lrow, kit.tr(k.capitalize()).to_upper(), Art.new(k), _start.bind(k))
		clock_chip = pill("", accent(), 32, 96, false)
		clock_chip.name = "Chip"
		kit.role(clock_chip, "primary")
		clock_chip.pressed.connect(kit.go_screen.bind("clock"))
		ls.add_child(clock_chip)
		# HOW LONG?: four doors in two rows (picking one returns to the level slide)
		var cs := _slide("clock", "setup", "Clock")
		var rows := [door_row(cs), door_row(cs)]
		rows[1].name = "Doors2"
		var keys := ["nolimit", "blitz", "rapid", "classic"]
		var names := ["No limit", "Blitz", "Rapid", "Classic"]
		for i in 4:
			clock_doors[keys[i]] = door(rows[i / 2], kit.tr(names[i]).to_upper(), Art.new("clock_" + keys[i]), _pick_clock.bind(keys[i]))
		# FRIENDS: same phone / online / daily games
		var fs := _slide("friends", "modes", "Friends")
		var frow := door_row(fs)
		door(frow, kit.tr("Same phone").to_upper(), Art.new("phone"), _start.bind("local"))
		online_door = door(frow, kit.tr("Online").to_upper(), Art.new("globe"), _start.bind("online"))
		door(frow, kit.tr("Daily").to_upper(), Art.new("mail"), _call.bind("_open_daily"))
		# LEARN: lessons / puzzles / daily lesson / shop (2 x 2)
		var ln := _slide("learn", "modes", "Learn")
		var lr := [door_row(ln), door_row(ln)]
		lr[1].name = "Doors2"
		door(lr[0], kit.tr("Lessons").to_upper(), Art.new("book"), _call.bind("_open_lessons"))
		door(lr[0], kit.tr("Puzzles").to_upper(), Art.new("puzzle"), _call.bind("_open_puzzles"))
		door(lr[1], kit.tr("Daily lesson").to_upper(), Art.new("today"), _daily_lesson)
		door(lr[1], kit.tr("Shop").to_upper(), Art.new("shop"), _call.bind("_open_shop"))

	func _pill_to(land: Control, word: String, target: String) -> Button:
		var b := pill(kit.tr(word).to_upper(), accent(), 34, 96, false)
		b.name = word
		kit.role(b, "primary")
		b.pressed.connect(kit.go_screen.bind(target))
		land.add_child(b)
		return b

	## A sub-slide: its own camera on the photo, ← corner, keyword.
	func _slide(id: String, type: String, word: String) -> Control:
		var s := add_screen(id, type, _hero(id, id))
		corner(s, "←", kit.back_screen)
		title(s, kit.tr(word).to_upper())
		return s

	func _hero(cam: String, id: String = "landing") -> Control:
		var h := Art.new("hero_" + cam)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		heroes[id] = h
		add_child(h)
		move_child(h, 0)
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		return h

	func on_screen(id: String) -> void:
		super(id)
		for k in heroes:
			(heroes[k] as Control).visible = k == id
		if id in ["landing", ""]:
			_refresh_play()
		if id == "level" or id == "clock" or id == "landing":
			_refresh_clock()
		if online_door:
			online_door.visible = not _mode("online").is_empty()
			fit_row(online_door.get_parent())

	func set_active(on: bool) -> void:
		if on:
			on_screen("landing")

	# ---------- actions ----------

	func _mode(key: String) -> Dictionary:
		for m in kit._solo + kit._multi:
			if str(m.get("key", "")) == key:
				return m
		return {}

	func _start(key: String) -> void:
		var m := _mode(key)
		if not m.is_empty():
			kit.start_mode(m)

	func _call(method: String) -> void:
		if g.has_method(method):
			g.call(method)

	func _daily_lesson() -> void:
		kit.play_now(Callable(g, "_start_daily"))

	func _has_save() -> bool:
		return kit.cfg.has("save_path") and FileAccess.file_exists(str(kit.cfg.save_path))

	## PLAY: the saved game if there is one, else the last way you played (Medium vs the computer at first).
	func _on_play() -> void:
		if _has_save():
			kit._on_resume()
		elif not kit._last_mode().is_empty():
			kit._on_quick()
		else:
			_start("medium")

	func _pick_clock(key: String) -> void:
		var i: int = CLOCK_DOORS[key]
		g.progress.set_clock_preset(i)
		_refresh_clock()
		kit.back_screen()

	func _clock_text() -> String:
		return str(g._clock_name(g._clock_choice())) if g != null and g.has_method("_clock_name") else ""

	func _refresh_clock() -> void:
		if g == null or not g.has_method("_clock_choice"):
			return
		clock_chip.text = "⏱ " + _clock_text()
		var cur: int = g._clock_choice()
		for k in clock_doors:
			mark(clock_doors[k], CLOCK_DOORS[k] == cur)

	func _refresh_play() -> void:
		var resume := _has_save()
		play_btn.text = kit.tr("RESUME") if resume else kit.tr("PLAY")
		var sub := ""
		if resume and kit.cfg.has("resume_text"):
			sub = str(kit.cfg.resume_text.call())
		else:
			var last: Dictionary = kit._last_mode()
			var key := str(last.get("key", "medium")) if not last.is_empty() else "medium"
			sub = kit.tr(str({"easy": "Easy", "medium": "Medium", "hard": "Hard", "local": "2 Players", "online": "Online"}.get(key, "Medium")))
			var ct := _clock_text()
			if ct != "":
				sub += " · " + ct
		play_sub.text = sub

	# ---------- layout ----------

	func layout_extra(s: Vector2) -> void:
		for id in screens:   # a wide window is too low for the knight: it sat on the title
			var th: Control = (screens[id] as Control).get_node_or_null("Thread")
			if th != null:
				th.visible = s.y > s.x * 0.9
		var pad := 24.0
		var colw := minf(s.x - pad * 2.0, 620.0)
		var cx := (s.x - colw) / 2.0
		var y0 := s.y * 0.58
		play_btn.size = Vector2(colw, 140)
		play_btn.position = Vector2(cx, y0)
		var half := (colw - 16.0) / 2.0
		modes_btn.size = Vector2(half, 96)
		modes_btn.position = Vector2(cx, y0 + 160.0)
		learn_btn.size = Vector2(half, 96)
		learn_btn.position = Vector2(cx + half + 16.0, y0 + 160.0)
		icons.size = Vector2(colw, 96)
		icons.position = Vector2(cx, maxf(y0 + 160.0 + 96.0 + 24.0, s.y - 150.0))
		if s.x > s.y * 1.2:   # a wide window: 🏆 and ⚙ fell off the bottom
			y0 = s.y - 350.0
			play_btn.position.y = y0
			for b in [modes_btn, learn_btn]:
				b.position.y = y0 + 154.0
			icons.size.y = 76.0
			icons.position.y = y0 + 260.0
		# two-row slides
		for id in ["clock", "learn"]:
			var scr: Control = screens[id]
			var h := s.y * 0.23
			var y := s.y * 0.27
			for nm in ["Doors", "Doors2"]:
				var r: Control = scr.get_node(nm)
				for b in r.get_children():
					b.custom_minimum_size.y = h
				var rh := maxf(h, r.get_combined_minimum_size().y)
				r.size = Vector2(colw, rh)
				r.position = Vector2(cx, y)
				y += rh + 24.0
		# level: the clock chip under the doors
		var lv: Control = screens["level"]
		var dr: Control = lv.get_node("Doors")
		clock_chip.size = Vector2(colw * 0.7, 96)
		clock_chip.position = Vector2((s.x - clock_chip.size.x) / 2.0, dr.position.y + maxf(dr.size.y, dr.get_combined_minimum_size().y) + 40.0)


## Every picture: the photo cameras (heroes), the thread knight and the door illustrations.
class Art extends Control:
	const PICK := {
		# kind -> [centre x, centre y, zoom] on the photo (zoom 1 = the full height)
		"landing": [0.5, 0.5, 1.0], "modes": [0.74, 0.42, 0.62], "level": [0.5, 0.8, 0.62],
		"clock": [0.78, 0.3, 0.45], "friends": [0.5, 0.7, 0.75], "learn": [0.3, 0.38, 0.6]}
	var kind := ""
	var t := 0.0
	static var photo: Texture2D = null

	func _init(k: String) -> void:
		kind = k
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if k.begins_with("hero_") and photo == null and ResourceLoader.exists(PHOTO):
			photo = load(PHOTO)

	func _ready() -> void:
		visibility_changed.connect(func(): t = 0.0)
		resized.connect(queue_redraw)

	func _process(delta: float) -> void:
		if is_visible_in_tree() and t < 1.6 and (kind.begins_with("hero_") or kind == "thread"):
			t += delta
			queue_redraw()

	static func _ease(x: float) -> float:
		x = clampf(x, 0.0, 1.0)
		return 1.0 - pow(1.0 - x, 3.0)

	func _draw() -> void:
		var s := size
		if s.x <= 2.0 or s.y <= 2.0:
			return
		if kind.begins_with("hero_"):
			_hero(s)
			return
		match kind:
			"thread":
				var e := _ease(t / 0.5)
				var r := Rect2(Vector2((s.x - s.y) / 2.0 - (1.0 - e) * 70.0, s.y * 0.04 - sin(e * PI) * 14.0), Vector2(s.y, s.y) * 0.96)
				Pieces.draw(self, Pieces.KNIGHT, true, r, GOLD_SET)
			"cpu":
				var c := Vector2(s.x / 2.0, s.y * 0.52)
				draw_circle(c, minf(s.x, s.y) * 0.42, Color(ACCENT, 0.18))
				draw_arc(c, minf(s.x, s.y) * 0.42, 0, TAU, 40, Color(ACCENT, 0.7), 3.0)
				_piece(Pieces.KNIGHT, false, c, s.y * 0.72, BLACK_SET)
			"friends":
				_piece(Pieces.KING, true, Vector2(s.x * 0.32, s.y * 0.56), s.y * 0.7, WHITE_SET)
				_piece(Pieces.QUEEN, false, Vector2(s.x * 0.7, s.y * 0.56), s.y * 0.62, BLACK_SET)
			"ongoing":
				_boards(s)
			"easy":
				_piece(Pieces.PAWN, true, Vector2(s.x / 2.0, s.y * 0.56), s.y * 0.62, WHITE_SET)
			"medium":
				_piece(Pieces.KNIGHT, true, Vector2(s.x / 2.0, s.y * 0.54), s.y * 0.66, WHITE_SET)
			"hard":
				_piece(Pieces.QUEEN, true, Vector2(s.x / 2.0, s.y * 0.52), s.y * 0.74, GOLD_SET)
			"phone":
				_phone(s)
			"globe":
				_globe(s)
			"mail":
				_mail(s)
			"book":
				_book(s)
			"puzzle":
				_puzzle(s)
			"today":
				_today(s)
			"shop":
				_coin(s)
			_:
				if kind.begins_with("clock_"):
					_clock(s, kind.substr(6))

	func _piece(type: int, white: bool, c: Vector2, h: float, style: Dictionary) -> void:
		Pieces.draw(self, type, white, Rect2(c - Vector2(h, h) / 2.0, Vector2(h, h)), style)

	## The photo camera for this slide: a crop that glides from a bit wider to its target.
	func _hero(s: Vector2) -> void:
		var cam: Array = PICK.get(kind.substr(5), PICK.landing)
		if photo != null:
			var ps := photo.get_size()
			var z: float = cam[2] * (1.0 + 0.14 * (1.0 - _ease(t / 1.2)))
			var ch := minf(ps.y * z, ps.y)
			var cw := ch * s.x / s.y
			if cw > ps.x:
				cw = ps.x
				ch = cw * s.y / s.x
			var ox := clampf(cam[0] * ps.x - cw / 2.0, 0.0, ps.x - cw)
			var oy := clampf(cam[1] * ps.y - ch / 2.0, 0.0, ps.y - ch)
			draw_texture_rect_region(photo, Rect2(Vector2.ZERO, s), Rect2(ox, oy, cw, ch))
		else:
			draw_rect(Rect2(Vector2.ZERO, s), Color("14121c"))
		var land := kind == "hero_landing"
		var n := 10
		for i in n:  # the title reads over a dark top band; the buttons over a dark foot
			var f := float(i) / n
			draw_rect(Rect2(0, s.y * 0.24 * i / n, s.x, s.y * 0.24 / n + 1), Color(0.02, 0.02, 0.04, 0.8 * (1.0 - f)))
			draw_rect(Rect2(0, s.y * (0.46 + 0.54 * f), s.x, s.y * 0.54 / n + 1), Color(0.02, 0.02, 0.04, (0.62 if land else 0.3) * f))
		if not land:
			draw_rect(Rect2(Vector2.ZERO, s), Color(0.02, 0.02, 0.04, 0.22))

	func _round(r: Rect2, rad: float, col: Color) -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = col
		sb.set_corner_radius_all(int(rad))
		draw_style_box(sb, r)

	func _boards(s: Vector2) -> void:
		var side := minf(s.x * 0.62, s.y * 0.72)
		for k in 3:
			var o := Vector2(s.x / 2.0 - side / 2.0 + (k - 1) * side * 0.16, s.y * 0.14 + (2 - k) * side * 0.1)
			var cell := side / 4.0
			draw_rect(Rect2(o - Vector2(2, 2), Vector2(side + 4, side + 4)), Color("1a140c"))
			for i in 16:
				var light := (i % 4 + i / 4) % 2 == 0
				draw_rect(Rect2(o + Vector2(i % 4, i / 4) * cell, Vector2(cell, cell)), Color("e9d7a8") if light else Color("8a5a32"))
		_piece(Pieces.PAWN, true, Vector2(s.x / 2.0 - side * 0.16, s.y * 0.16 + side * 0.7), side * 0.52, WHITE_SET)

	func _phone(s: Vector2) -> void:
		var h := s.y * 0.86
		var r := Rect2(s.x / 2.0 - h * 0.27, s.y * 0.07, h * 0.54, h)
		_round(r, 14.0, Color(0.06, 0.06, 0.08))
		_round(r.grow(-6), 10.0, Color("2f2438"))
		_piece(Pieces.PAWN, false, r.position + r.size * Vector2(0.5, 0.3), r.size.y * 0.34, BLACK_SET)
		_piece(Pieces.PAWN, true, r.position + r.size * Vector2(0.5, 0.7), r.size.y * 0.34, WHITE_SET)

	func _globe(s: Vector2) -> void:
		var c := Vector2(s.x / 2.0, s.y * 0.5)
		var r := minf(s.x, s.y) * 0.38
		draw_circle(c, r, Color("23406e"))
		draw_arc(c, r, 0, TAU, 40, Color(1, 1, 1, 0.8), 3.0)
		for k in [-0.5, 0.0, 0.5]:
			draw_line(c + Vector2(-r * sqrt(1.0 - k * k), r * k), c + Vector2(r * sqrt(1.0 - k * k), r * k), Color(1, 1, 1, 0.35), 2.0)
		draw_arc(c, r, -PI / 2.0, PI / 2.0, 20, Color(ACCENT, 0.9), 3.0)
		draw_arc(c, r * 0.5, -PI / 2.0, PI / 2.0, 20, Color(ACCENT, 0.9), 3.0)
		_piece(Pieces.KNIGHT, true, c + Vector2(0, -r * 0.1), r * 1.1, WHITE_SET)

	func _mail(s: Vector2) -> void:
		var mw := minf(s.x * 0.76, s.y * 0.9)   # a letter keeps its shape in a wide window
		var mh := minf(s.y * 0.5, mw * 0.7)
		var r := Rect2((s.x - mw) / 2.0, s.y * 0.49 - mh / 2.0, mw, mh)
		_round(r, 8.0, Color("efe2bd"))
		draw_polyline(PackedVector2Array([r.position, r.position + Vector2(r.size.x / 2.0, r.size.y * 0.58), r.position + Vector2(r.size.x, 0)]), Color("8a5a32"), 3.0)
		draw_circle(r.position + Vector2(r.size.x / 2.0, r.size.y * 0.58), minf(r.size.x, r.size.y) * 0.13, Color("c43a3a"))

	func _book(s: Vector2) -> void:
		var c := Vector2(s.x / 2.0, s.y * 0.62)
		var w := minf(s.x * 0.8, s.y * 1.1)
		var h := w * 0.5
		draw_colored_polygon(PackedVector2Array([c + Vector2(-w / 2.0, -h * 0.4), c + Vector2(0, -h * 0.2), c + Vector2(0, h * 0.55), c + Vector2(-w / 2.0, h * 0.35)]), Color("efe2bd"))
		draw_colored_polygon(PackedVector2Array([c + Vector2(w / 2.0, -h * 0.4), c + Vector2(0, -h * 0.2), c + Vector2(0, h * 0.55), c + Vector2(w / 2.0, h * 0.35)]), Color("d8c795"))
		draw_line(c + Vector2(0, -h * 0.2), c + Vector2(0, h * 0.55), Color("8a5a32"), 3.0)
		_piece(Pieces.PAWN, true, c + Vector2(0, -h * 0.6), h * 1.1, WHITE_SET)

	func _puzzle(s: Vector2) -> void:
		var side := minf(s.x * 0.7, s.y * 0.86)
		var o := Vector2((s.x - side) / 2.0, s.y * 0.08)
		var cell := side / 4.0
		for i in 16:
			var light := (i % 4 + i / 4) % 2 == 0
			draw_rect(Rect2(o + Vector2(i % 4, i / 4) * cell, Vector2(cell, cell)), Color("e9d7a8") if light else Color("8a5a32"))
		draw_rect(Rect2(o, Vector2(side, side)), Color("1a140c"), false, 3.0)
		_piece(Pieces.KNIGHT, true, o + Vector2(cell * 1.5, cell * 2.5), cell * 1.7, WHITE_SET)
		_star(o + Vector2(cell * 3.5, cell * 0.5), cell * 0.42, Color("ffd23a"))

	func _today(s: Vector2) -> void:
		var w := minf(s.x * 0.6, s.y * 0.95)   # and so does a calendar page
		var r := Rect2((s.x - w) / 2.0, s.y * 0.14, w, s.y * 0.72)
		_round(r, 10.0, Color("f4ecd8"))
		_round(Rect2(r.position, Vector2(r.size.x, r.size.y * 0.24)), 10.0, Color("c43a3a"))
		_star(r.position + r.size * Vector2(0.5, 0.62), minf(r.size.x, r.size.y) * 0.26, Color("e0a82e"))

	func _coin(s: Vector2) -> void:
		var c := Vector2(s.x / 2.0, s.y * 0.52)
		var r := minf(s.x, s.y) * 0.4
		draw_circle(c, r, Color("a87a1c"))
		draw_circle(c, r * 0.9, Color("f1c24a"))
		_star(c, r * 0.6, Color("fff0b8"))

	func _star(c: Vector2, r: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in 10:
			var a := -PI / 2.0 + i * PI / 5.0
			pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
		draw_colored_polygon(pts, col)

	func _clock(s: Vector2, key: String) -> void:
		var c := Vector2(s.x / 2.0, s.y * 0.5)
		var r := minf(s.x, s.y) * 0.4
		draw_circle(c, r, Color("f4ecd8"))
		draw_arc(c, r, 0, TAU, 40, Color("1a140c"), 4.0)
		var font := get_theme_default_font()
		if key == "nolimit":
			var t := "∞"
			var fs := int(r * 1.6)
			var sz := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
			draw_string(font, c + Vector2(-sz.x / 2.0, fs * 0.3), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("1a140c"))
			return
		for i in 12:
			var a := i * TAU / 12.0
			draw_line(c + Vector2(sin(a), -cos(a)) * r * 0.82, c + Vector2(sin(a), -cos(a)) * r * 0.94, Color("1a140c"), 3.0 if i % 3 == 0 else 1.5)
		var mins: float = {"blitz": 3.0, "rapid": 10.0, "classic": 30.0}[key]
		var a_m := mins / 60.0 * TAU
		draw_line(c, c + Vector2(sin(a_m), -cos(a_m)) * r * 0.7, Color("c43a3a"), 5.0)
		draw_line(c, c + Vector2(0, -r * 0.45), Color("1a140c"), 5.0)
		draw_circle(c, r * 0.07, Color("1a140c"))
		var lab: String = {"blitz": "3+2", "rapid": "10", "classic": "30"}[key]
		var fs2 := int(r * 0.5)
		var sz2 := font.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2)
		draw_string(font, c + Vector2(-sz2.x / 2.0, r * 0.62), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color("1a140c"))
