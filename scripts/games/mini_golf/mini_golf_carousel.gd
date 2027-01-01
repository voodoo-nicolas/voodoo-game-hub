extends RefCounted

## Mini Golf's menus on the carousel standard, stock tier (owner 2026-12-14: "sleek, lean, and easy
## to understand"; menu-redesign skill; games/mini_golf/MENU_MAP.md). Built on the shared base
## menu_carousel.gd. Screens:
##   Landing: title, a little hole drawn with the course's own art (windmill turning, a putt rolling
##            into the cup), PLAY (RESUME when a round is saved), COURSE, PLAYERS, 🏆 ⚙, footer.
##   COURSE:  FRONT 9 / BACK 9 / GARDEN 9 / FULL ROUND (a door starts the round).
##   ROUND:   18 HOLES / 27 HOLES (from FULL ROUND).
##   PLAYERS: 1-4 players taking turns on one phone (a door picks and goes back).
## Records, Options, How to Play and Pause are the kit's cards in the game's colours.
## Thread: a ball rolling up to a flag. Footer (owner 2026-12-14): small grey Viral logo, age rating,
## version, month the game was made. (The old S10 "bento" Landing stays in menu_styles.gd, unused.)

const Base = preload("res://scripts/games/mini_golf/menu_carousel.gd")
const Art = preload("res://scripts/games/mini_golf/mini_golf_art.gd")
const TITLE_FONT := "res://games/mini_golf/title.ttf"
const LOGO_PIC := "res://games/mini_golf/viral_logo.png"
const ACCENT := Color("7dff3a")
const INK := Color("0b1f10")
const BALLS := [Color("29e6ff"), Color("ff2bd6"), Color("7dff3a"), Color("ffae2b")]
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
## When the game was first added (manifest "added"), used when the app's catalogue has no date.
const CREATED := "2026-10"
## Course indices (MgEngine.COURSES, saved: never reorder): 0 Front 9, 1 Back 9, 2 18 holes, 3 Garden 9, 4 27 holes.
const NINE_DOORS := [0, 1, 3]

static func build(kit, home: Control) -> Control:
	var m := Menu.new(kit)
	home.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return m

## Kit cfg "options": the style's own Options lines (none).
static func options(_kit, _body: VBoxContainer) -> void:
	pass

## Kit cfg "thread": the small ball + flag top-right on the kit cards.
static func thread() -> Control:
	var m := FlagArt.new()
	m.custom_minimum_size = Vector2(90, 90)
	return m

static func card_look(overlay: Control, title_lbl: Label, nav: Button) -> void:
	Base.card_look(overlay, title_lbl, nav, ACCENT)

static func pause_look(title_lbl: Label) -> void:
	Base.pause_look(title_lbl, ACCENT)


class Menu extends Base:
	var play_btn: Button
	var play_sub: Label
	var course_btn: Button
	var players_btn: Button
	var icons: HBoxContainer
	var hero: HoleArt
	var title_lbl: Label
	var footer: HBoxContainer
	var footer_text: Label
	var course_doors: Array = []   # [course index, door]
	var player_doors: Array = []
	var backdrops := {}

	func accent() -> Color:
		return ACCENT

	func thread_art() -> Control:
		return FlagArt.new()

	func build_screens() -> void:
		# Landing
		hero = HoleArt.new()
		hero.name = "Hero"
		var land := add_screen("landing", "landing", hero, false)
		land.add_child(hero)
		corner(land, "←", kit._on_hub_pressed)
		title_lbl = title(land, kit.tr("MINI GOLF"))
		if ResourceLoader.exists(TITLE_FONT):
			title_lbl.add_theme_font_override("font", load(TITLE_FONT))
		title_lbl.add_theme_color_override("font_color", Color("c8ff8a"))
		play_btn = go_button("PLAY", _on_play, 150)
		play_btn.name = "Play"
		land.add_child(play_btn)
		play_sub = kit.label("", 24, INK, false, true)
		play_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		play_btn.add_child(play_sub)
		play_sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		play_sub.offset_top = -44
		play_sub.offset_bottom = -10
		course_btn = pill("", accent(), 30, 96, false)
		course_btn.name = "Course"
		kit.role(course_btn, "primary")
		course_btn.pressed.connect(kit.go_screen.bind("course"))
		land.add_child(course_btn)
		players_btn = pill("", accent(), 30, 96, false)
		players_btn.name = "Players"
		kit.role(players_btn, "primary")
		players_btn.pressed.connect(kit.go_screen.bind("players"))
		land.add_child(players_btn)
		icons = HBoxContainer.new()
		icons.name = "Icons"
		icons.alignment = BoxContainer.ALIGNMENT_CENTER
		icons.add_theme_constant_override("separation", 28)
		var rec := icon("🏆", kit.show_records)
		rec.name = "Records"
		icons.add_child(rec)
		var opt := icon("⚙", kit._show_options)
		opt.name = "Options"
		icons.add_child(opt)
		land.add_child(icons)
		# [Dec-2026 audit] the kit's floating footer (STANDARDS §19b, kit_rollout landing_footer) replaces the
		# game's own pre-§19b one: _build_footer() is no longer called, `footer` stays null.
		#_build_footer(land)
		# COURSE: three nines and the long rounds; a door starts the round.
		var cs := add_screen("course", "setup", _bd("course"))
		corner(cs, "←", kit.back_screen)
		title(cs, kit.tr("Course").to_upper())
		var row1 := door_row(cs)
		row1.name = "DoorsA"  # two rows: placed by layout_extra, not the base's one-row "Doors"
		var row2 := door_row(cs)
		row2.name = "Doors2"
		course_doors.append([0, door(row1, kit.tr("Front 9").to_upper(), DoorArt.new("nine0"), _start.bind(0))])
		course_doors.append([1, door(row1, kit.tr("Back 9").to_upper(), DoorArt.new("nine1"), _start.bind(1))])
		course_doors.append([3, door(row2, kit.tr("Garden 9").to_upper(), DoorArt.new("nine2"), _start.bind(3))])
		course_doors.append([-1, door(row2, kit.tr("Full round").to_upper(), DoorArt.new("full"), kit.go_screen.bind("round"))])
		# ROUND: 18 or 27 holes.
		var rs := add_screen("round", "setup", _bd("round"))
		corner(rs, "←", kit.back_screen)
		title(rs, kit.tr("Round").to_upper())
		var rrow := door_row(rs)
		course_doors.append([2, door(rrow, kit.tr("18 holes").to_upper(), DoorArt.new("flags2"), _start.bind(2))])
		course_doors.append([4, door(rrow, kit.tr("27 holes").to_upper(), DoorArt.new("flags3"), _start.bind(4))])
		# PLAYERS: one phone passed round.
		var ps := add_screen("players", "setup", _bd("players"))
		corner(ps, "←", kit.back_screen)
		title(ps, kit.tr("Players").to_upper())
		var prow1 := door_row(ps)
		prow1.name = "DoorsA"
		var prow2 := door_row(ps)
		prow2.name = "Doors2"
		for n in 4:
			player_doors.append(door(prow1 if n < 2 else prow2, str(n + 1), DoorArt.new("balls%d" % (n + 1)), _pick_players.bind(n + 1)))

	## A sub-slide's own picture: behind the whole menu, shown only while its screen is open.
	func _bd(id: String) -> Control:
		var bd := Backdrop.new(id)
		bd.name = "Backdrop_" + id
		add_child(bd)
		move_child(bd, 0)
		bd.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bd.visible = false
		backdrops[id] = bd
		return bd

	## Small grey Viral logo + "Ages 3+ · App v0.49.0 · game v17 · Oct 2026".
	func _build_footer(land: Control) -> void:
		footer = HBoxContainer.new()
		footer.name = "Footer"
		footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		footer.alignment = BoxContainer.ALIGNMENT_CENTER
		footer.add_theme_constant_override("separation", 10)
		land.add_child(footer)
		if ResourceLoader.exists(LOGO_PIC):
			var logo := TextureRect.new()
			logo.texture = load(LOGO_PIC)
			logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			logo.custom_minimum_size = Vector2(40, 40)
			logo.modulate = Color(1, 1, 1, 0.85)
			logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
			footer.add_child(logo)
		footer_text = kit.label("", 18, Color(1, 1, 1, 0.78), false, true)
		footer_text.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		footer_text.add_theme_constant_override("outline_size", 6)
		footer_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		footer.add_child(footer_text)

	func _footer_line() -> String:
		var parts: Array = []
		var catalog: Node = get_node_or_null("/root/Catalog")
		var game: Dictionary = {}
		if catalog != null and catalog.has_method("get_game"):
			game = catalog.get_game("mini_golf")
		if catalog != null and catalog.has_method("rating_text"):
			var r := str(catalog.rating_text(game))
			if r != "":
				parts.append(r)
		else:
			parts.append(kit.tr("Ages %d+") % 3)
		var ver: Control = kit._version_row() if kit.has_method("_version_row") else null
		if ver is Label:
			parts.append((ver as Label).text)
			ver.free()
		elif ver == null:
			# kits from 2026-12-14 return no version row (the Landing footer, STANDARDS §19b, shows it):
			# the installed pack version, else the published one
			var cat_v: Node = get_node_or_null("/root/Catalog")
			var pv := int(cat_v.local_version("mini_golf")) if cat_v != null and cat_v.has_method("local_version") else 0
			if pv <= 0:
				pv = int(game.get("version", 0))
			if pv > 0:
				parts.append("v%d" % pv)
		var made := str(game.get("added", CREATED))
		var ym := made.split("-")
		if ym.size() >= 2:
			parts.append("%s %s" % [kit.tr(MONTHS[clampi(int(ym[1]) - 1, 0, 11)]), ym[0]])
		return "  ·  ".join(parts)

	func _can_resume() -> bool:
		return kit.cfg.has("save_path") and FileAccess.file_exists(str(kit.cfg.save_path))

	## PLAY: the saved round if there is one, else a new round of the last course and players.
	func _on_play() -> void:
		if _can_resume():
			kit._on_resume()
		else:
			_start(int(g.course))

	func _start(course_i: int) -> void:
		g.set_choice(course_i, int(g.players))
		var modes: Array = kit.cfg.get("modes", [])
		var n := clampi(int(g.players), 1, modes.size())
		if not modes.is_empty():
			kit.start_mode(modes[n - 1])

	func _pick_players(n: int) -> void:
		g.set_choice(int(g.course), n)
		kit.back_screen()

	func refresh() -> void:
		var resume := _can_resume()
		play_btn.text = kit.tr("RESUME") if resume else kit.tr("PLAY")
		play_sub.text = str(g.call("_resume_text")) if resume else str(g.call("_play_text"))
		course_btn.text = kit.tr(g.COURSE_NAMES[clampi(int(g.course), 0, 4)]).to_upper()
		var n := int(g.players)
		players_btn.text = (kit.tr("1 player") if n == 1 else kit.tr("%d players") % n).to_upper()
		if footer_text != null:
			footer_text.text = _footer_line()
		call_deferred("_layout")

	func on_screen(id: String) -> void:
		super(id)
		for k in backdrops:
			(backdrops[k] as Control).visible = k == id
		for cd in course_doors:
			var ci: int = cd[0]
			mark(cd[1], ci == int(g.course) or (ci == -1 and int(g.course) in [2, 4]))
		for i in player_doors.size():
			mark(player_doors[i], i + 1 == int(g.players))
		if id == "landing" or id == "":
			refresh()

	func set_active(on: bool) -> void:
		if on:
			on_screen("landing")

	func layout_extra(s: Vector2) -> void:
		var pad := 24.0
		var colw := minf(s.x - pad * 2.0, 620.0)
		var cx := (s.x - colw) / 2.0
		# Landing: the title on its own full-width row under the ← corner (>= 8% of the height).
		title_lbl.position = Vector2(pad, 150.0)
		title_lbl.size = Vector2(s.x - pad * 2.0, s.y * 0.11)
		fit(title_lbl, int(s.y * 0.095), title_lbl.size.x)
		var foot_h := 52.0
		var icons_y := s.y - foot_h - 24.0 - 96.0
		var pills_y := icons_y - 24.0 - 96.0
		var play_y := pills_y - 24.0 - 150.0
		hero.position = Vector2(0, 150.0 + s.y * 0.11)
		hero.size = Vector2(s.x, maxf(120.0, play_y - 16.0 - hero.position.y))
		play_btn.position = Vector2(cx, play_y)
		play_btn.size = Vector2(colw, 150)
		fit(play_btn, 46, colw - 60.0)
		_clear_ball.call_deferred()   # after the kit has dressed PLAY
		var half := (colw - 16.0) / 2.0
		course_btn.position = Vector2(cx, pills_y)
		course_btn.size = Vector2(half, 96)
		players_btn.position = Vector2(cx + half + 16.0, pills_y)
		players_btn.size = Vector2(half, 96)
		fit(course_btn, 30, half - 48.0)
		fit(players_btn, 30, half - 48.0)
		icons.position = Vector2(cx, icons_y)
		icons.size = Vector2(colw, 96)
		if footer != null:
			footer.position = Vector2(pad, s.y - foot_h - 8.0)
			footer.size = Vector2(s.x - pad * 2.0, 44)
		if footer_text != null:
			fit(footer_text, 18, s.x - pad * 2.0 - 60.0)
		if s.x > s.y * 1.1:
			_layout_wide(s)
		# Two rows of two doors (COURSE, PLAYERS); one row of two (ROUND).
		var dh := clampf(s.y * 0.25, 200.0, 360.0)
		for id in ["course", "players"]:
			var scr: Control = screens[id]
			var r1: Control = scr.get_node("DoorsA")
			var r2: Control = scr.get_node("Doors2")
			var top := s.y * 0.26
			for row in [r1, r2]:
				row.size = Vector2(colw, dh)
				for b in row.get_children():
					b.custom_minimum_size.y = dh
			r1.position = Vector2(cx, top)
			r2.position = Vector2(cx, top + dh + 18.0)
		var rr: Control = screens["round"].get_node("Doors")
		rr.size = Vector2(colw, dh * 1.25)
		rr.position = Vector2(cx, s.y * 0.3)
		for b in rr.get_children():
			b.custom_minimum_size.y = dh * 1.25

	## Wide window (2026-12-24): the course fills the left side under the title, the buttons stand in a
	## column on the right. Before, the title was squeezed out and the buttons lay over the course.
	func _layout_wide(s: Vector2) -> void:
		var colw := clampf(s.x * 0.36, 360.0, 520.0)
		var cx := s.x - colw - 40.0
		var left := cx - 40.0
		title_lbl.position = Vector2(90, 24)
		title_lbl.size = Vector2(left - 110.0, 110)
		fit(title_lbl, 80, title_lbl.size.x)
		hero.position = Vector2(0, 150)
		hero.size = Vector2(left, s.y - 150.0 - 80.0)
		# Everything under the Skull Mode badge, shrunk together when large text leaves little height.
		var k := minf(1.0, (s.y - 100.0 - 96.0 - 2.0) / 396.0)   # the 🏆 ⚙ row keeps its 96
		var y := maxf(100.0, (s.y - 396.0 * k - 96.0) / 2.0)
		play_btn.custom_minimum_size.y = 0.0
		play_btn.position = Vector2(cx, y)
		play_btn.size = Vector2(colw, 150.0 * k)
		fit(play_btn, int(46 * k), colw - 60.0)
		for b in [course_btn, players_btn]:
			(b as Control).custom_minimum_size.y = 0.0
			(b as Control).size = Vector2(colw, 96.0 * k)
			fit(b, int(30 * k), colw - 48.0)
		course_btn.position = Vector2(cx, y + 168.0 * k)
		players_btn.position = Vector2(cx, y + 280.0 * k)
		icons.position = Vector2(cx, y + 396.0 * k)
		icons.size = Vector2(colw, 96)
		play_sub.offset_top = -44.0 if k > 0.95 else -36.0
		play_sub.offset_bottom = -10.0 if k > 0.95 else -4.0
		_clear_ball.call_deferred()   # after the kit has dressed PLAY

	## PLAY's word and its small line stay between the golf ball and the flag (a short button has no flag).
	func _clear_ball() -> void:
		var h := play_btn.size.y
		var right := h * (0.85 if play_btn.size.x > h * 2.9 else 0.22)
		play_sub.offset_left = h * 0.86
		play_sub.offset_right = -right
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			var sb := play_btn.get_theme_stylebox(st)
			sb.content_margin_left = h * 0.86
			sb.content_margin_right = right


## A sub-slide's backdrop: the rough with soft sun patches and the edge of a course path (each slide
## framed differently: the "camera" moving round the same park).
class Backdrop extends Control:
	var kind := ""
	var t := 0.0

	func _init(k: String) -> void:
		kind = k
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED

	func _process(d: float) -> void:
		if is_visible_in_tree():
			t += d
			queue_redraw()

	func _draw() -> void:
		var s := size
		if s.x < 4.0:
			return
		draw_texture_rect(Art.tex("rough"), Rect2(Vector2.ZERO, s), true, Color(0.75, 0.8, 0.75))
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(kind)
		for i in 10:
			var p := Vector2(rng.randf() * s.x, rng.randf() * s.y)
			Art.disc(self, p, rng.randf_range(120, 260), Color(1, 1, 0.7, 0.06) if i % 2 == 0 else Color(0, 0.05, 0, 0.14), true)
		# a bend of path with flowers, drifting very slowly
		var drift := sin(t * 0.2) * 12.0
		var path := PackedVector2Array()
		var off := {"course": 0.0, "round": 0.35, "players": 0.7}.get(kind, 0.0) as float
		for i in 13:
			var u := i / 12.0
			path.append(Vector2(u * s.x, s.y * (0.9 - 0.12 * sin(u * PI + off * TAU)) + drift))
		draw_polyline(path, Color("cdbf9e"), 44.0)
		draw_polyline(path, Color(0, 0, 0, 0.12), 2.0)
		var cols := [Color("ffd93a"), Color("ff7ab0"), Color.WHITE, Color("b48cff")]
		for i in path.size():
			Art.disc(self, path[i] + Vector2(0, -30), 6.0, Color("2f7330"))
			Art.disc(self, path[i] + Vector2(0, -31), 3.6, cols[i % 4])
		# a dark veil on the top half so the title and doors read
		for i in 8:
			draw_rect(Rect2(0, s.y * 0.1 * i, s.x, s.y * 0.1 + 1.0), Color(0.01, 0.05, 0.02, 0.55 - 0.06 * i))


## The thread: a flag in its cup with a ball rolling up to it (it rolls in when shown).
class FlagArt extends Control:
	var t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		var tw := create_tween()
		tw.tween_property(self, "t", 1.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	func _process(_d: float) -> void:
		if is_visible_in_tree():
			queue_redraw()

	func _draw() -> void:
		var side := minf(size.x, size.y)
		if side <= 4.0:
			return
		var o := Vector2((size.x - side) / 2.0, (size.y - side) / 2.0)
		var cup := o + Vector2(side * 0.62, side * 0.82)
		draw_rect(Rect2(o + Vector2(side * 0.05, side * 0.78), Vector2(side * 0.9, side * 0.1)), Color("4cbf55"))
		draw_rect(Rect2(cup - Vector2(side * 0.08, side * 0.02), Vector2(side * 0.16, side * 0.05)), Color("141018"))
		var top := cup + Vector2(0, -side * 0.72)
		draw_line(cup, top, Color.WHITE, maxf(2.0, side * 0.03))
		var wave := sin(Time.get_ticks_msec() / 300.0) * side * 0.02
		draw_colored_polygon(PackedVector2Array([top, top + Vector2(side * 0.3, side * 0.1 + wave), top + Vector2(0, side * 0.2)]), Color("e8333f"))
		var bx := lerpf(o.x + side * 0.1, cup.x - side * 0.2, t)
		var br := side * 0.08
		Art.disc(self, Vector2(bx, cup.y - br - side * 0.02), br, Color("fffaf0"))


## Door pictures: a nine's own look (meadow + windmill, late afternoon + lanterns, garden hedge +
## roses), the full round (three flags), the long rounds (2 or 3 flags), players (1-4 coloured balls).
class DoorArt extends Control:
	var kind := ""
	var t := 0.0

	func _init(k: String) -> void:
		kind = k
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED

	func _ready() -> void:
		visibility_changed.connect(func(): t = 0.0)

	func _process(d: float) -> void:
		if is_visible_in_tree():
			t += d
			queue_redraw()

	func _draw() -> void:
		var s := size
		if s.x < 8.0 or s.y < 8.0:
			return
		var c := s / 2.0
		var m := minf(s.x, s.y)
		if kind.begins_with("balls"):
			var n := int(kind.substr(5))
			_green(Rect2(c - Vector2(m, m) * 0.45, Vector2(m, m) * 0.9), Color.WHITE)
			for i in n:
				var a := TAU * i / n - PI / 2.0 + t * 0.4
				var q := c + (Vector2(cos(a), sin(a)) * m * 0.22 if n > 1 else Vector2.ZERO)
				_ball(q, m * 0.11, BALLS[i])
			return
		if kind.begins_with("flags") or kind == "full":
			var n := 3 if kind == "full" else int(kind.substr(5))
			_green(Rect2(c - Vector2(m, m) * 0.45, Vector2(m, m) * 0.9), Color.WHITE)
			for i in n:
				var x := c.x + (i - (n - 1) / 2.0) * m * 0.26
				_flag(Vector2(x, c.y + m * 0.25), m * 0.5, [Color("e8333f"), Color("ffd93a"), Color("4fc3f7")][i])
			return
		var nine := int(kind.substr(4))
		var tint: Color = [Color.WHITE, Color(1.08, 0.92, 0.78), Color(0.92, 1.06, 0.94)][nine]
		var r := Rect2(c - Vector2(m, m) * 0.45, Vector2(m, m) * 0.9)
		_green(r, tint)
		_flag(c + Vector2(m * 0.15, -m * 0.12), m * 0.42, Color("e8333f"))
		match nine:
			0:  # windmill sails turning
				var hub := c + Vector2(-m * 0.16, m * 0.14)
				for b in 4:
					var a := t * 1.5 + TAU * b / 4.0
					draw_line(hub, hub + Vector2(cos(a), sin(a)) * m * 0.2, Color("f4ecd8"), m * 0.05)
				Art.disc(self, hub, m * 0.04, Color("7a4a26"))
			1:  # lanterns glowing at the corners
				for q in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
					Art.disc(self, q, m * 0.12 * (0.9 + 0.1 * sin(t * 4.0)), Color(1, 0.8, 0.4, 0.4), true)
					Art.disc(self, q, m * 0.035, Color("ffd98a"))
			2:  # roses on the hedge
				for i in 8:
					var a := TAU * i / 8.0
					var q := c + Vector2(cos(a), sin(a)) * m * 0.47
					Art.disc(self, q, m * 0.06, Color("1e5a26"))
					Art.disc(self, q, m * 0.03, Color("ff4f6d") if i % 2 == 0 else Color.WHITE)

	func _green(r: Rect2, tint: Color) -> void:
		var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		var uv := PackedVector2Array()
		for p in pts:
			uv.append(p / 60.0)
		draw_rect(r.grow(5.0), Color("8b8f86"))
		draw_colored_polygon(pts, Color(0.9, 0.95, 0.9) * tint, uv, Art.tex("grass"))

	func _flag(cup: Vector2, h: float, col: Color) -> void:
		Art.disc(self, cup, h * 0.1, Color("141414"))
		var top := cup + Vector2(0, -h)
		draw_line(cup, top, Color.WHITE, maxf(2.0, h * 0.04))
		var wave := sin(t * 4.0 + cup.x) * h * 0.04
		draw_colored_polygon(PackedVector2Array([top, top + Vector2(h * 0.45, h * 0.14 + wave), top + Vector2(0, h * 0.28)]), col)

	func _ball(p: Vector2, r: float, ring: Color) -> void:
		Art.disc(self, p + Vector2(r * 0.3, r * 0.4), r * 1.3, Color(0, 0, 0, 0.35), true)
		Art.disc(self, p, r * 1.25, ring)
		Art.disc(self, p, r, Color("f4f4f4"))
		Art.disc(self, p - Vector2(r, r) * 0.3, r * 0.3, Color.WHITE)


## The Landing picture: one hole of the real course, drawn with the game's own art: rough with a
## path, the striped green in stone walls, a windmill turning, trees, balloons, a flag, and a ball
## putted into the cup every few seconds.
class HoleArt extends Control:
	var t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED

	func _process(d: float) -> void:
		if is_visible_in_tree():
			t += d
			queue_redraw()

	func _draw() -> void:
		var s := size
		if s.x < 20.0 or s.y < 20.0:
			return
		draw_texture_rect(Art.tex("rough"), Rect2(Vector2.ZERO, s), true)
		var k := minf(s.x / 640.0, s.y / 520.0)
		var o := Vector2(s.x / 2.0, s.y * 0.5)
		# the green, an L-ish dogleg in a stone wall, inside a gravel path
		var pts := PackedVector2Array([Vector2(-230, 170), Vector2(-230, -40), Vector2(-60, -170), Vector2(230, -170), Vector2(230, -40), Vector2(-80, -40), Vector2(-80, 170)])
		for i in pts.size():
			pts[i] = o + pts[i] * k
		var path := Geometry2D.offset_polygon(pts, 40.0 * k, Geometry2D.JOIN_MITER)
		if not path.is_empty():
			var pp: PackedVector2Array = path[0]
			var uv := PackedVector2Array()
			for p in pp:
				uv.append(p / 64.0)
			draw_colored_polygon(pp, Color(0.95, 0.93, 0.88), uv, Art.tex("sand"))
		var wall := Geometry2D.offset_polygon(pts, 12.0 * k, Geometry2D.JOIN_MITER)
		if not wall.is_empty():
			var wp: PackedVector2Array = wall[0]
			var uv2 := PackedVector2Array()
			for p in wp:
				uv2.append(p / 96.0)
			draw_colored_polygon(wp, Color.WHITE, uv2, Art.tex("stone"))
		var guv := PackedVector2Array()
		for p in pts:
			guv.append(p / 100.0)
		draw_colored_polygon(pts, Color.WHITE, guv, Art.tex("grass"))
		# trees, a bench and balloons round it
		for tp in [Vector2(-270, -150), Vector2(270, 110), Vector2(130, 120), Vector2(-280, 60)]:
			var q: Vector2 = o + tp * k
			Art.disc(self, q + Vector2(10, 14) * k, 40.0 * k, Color(0, 0, 0, 0.3), true)
			Art.disc(self, q, 38.0 * k, Color("246b2a"))
			Art.disc(self, q + Vector2(-12, -14) * k, 24.0 * k, Color("33872f"))
			Art.disc(self, q + Vector2(-14, -20) * k, 8.0 * k, Color("7fd060"))
		var bq := o + Vector2(10, 110) * k
		for i in 4:
			var col: Color = [Color("ff4f6d"), Color("ffb347"), Color("4fc3f7"), Color("9b7bff")][i]
			var q := bq + Vector2((i - 1.5) * 16.0, -30.0 + sin(t * 1.5 + i) * 4.0) * k
			draw_line(bq, q, Color(1, 1, 1, 0.6), 1.5)
			Art.disc(self, q, 12.0 * k, col)
			Art.disc(self, q + Vector2(-4, -4) * k, 3.5 * k, Color(1, 1, 1, 0.7))
		# windmill on the dogleg, sails turning
		var hub := o + Vector2(70, -105) * k
		var body := PackedVector2Array([hub + Vector2(-22, 26) * k, hub + Vector2(-14, -36) * k, hub + Vector2(14, -36) * k, hub + Vector2(22, 26) * k])
		draw_colored_polygon(body, Color("f4ecd8"))
		draw_colored_polygon(PackedVector2Array([hub + Vector2(-20, -34) * k, hub + Vector2(0, -62) * k, hub + Vector2(20, -34) * k]), Color("c0453a"))
		var sails := PackedVector2Array()
		for b in 4:
			var a := t * 1.2 + TAU * b / 4.0
			sails.append_array([hub, hub + Vector2(cos(a), sin(a)) * 70.0 * k])
		draw_multiline(sails, Color(0, 0, 0, 0.25), 12.0 * k)
		draw_multiline(sails, Color("e9dcc0"), 9.0 * k)
		Art.disc(self, hub, 8.0 * k, Color("7a4a26"))
		# cup + flag at the far end
		var cup := o + Vector2(180, -105) * k
		Art.disc(self, cup, 13.0 * k, Color.WHITE)
		Art.disc(self, cup, 10.0 * k, Color("141414"))
		var top := cup + Vector2(0, -70) * k
		draw_line(cup, top, Color("e8e8e8"), 3.0)
		var wv := sin(t * 4.0) * 4.0 * k
		draw_colored_polygon(PackedVector2Array([top, top + Vector2(36, 10) * k + Vector2(0, wv), top + Vector2(0, 22) * k]), Color("e8333f"))
		# a putt every 4 s: from the tee up the leg, round the corner into the cup
		var u := fmod(t / 4.0, 1.0)
		var tee := o + Vector2(-155, 140) * k
		var bend := o + Vector2(-155, -100) * k
		var ball: Vector2
		var go := clampf(u / 0.7, 0.0, 1.0)
		go = 1.0 - pow(1.0 - go, 2.2)
		if go < 0.55:
			ball = tee.lerp(bend, go / 0.55)
		else:
			ball = bend.lerp(cup, (go - 0.55) / 0.45)
		var r := 9.0 * k
		if u < 0.72:
			Art.disc(self, ball + Vector2(3, 4) * k, r * 1.4, Color(0, 0, 0, 0.4), true)
			Art.disc(self, ball, r, Color("f4f4f4"))
			Art.disc(self, ball - Vector2(r, r) * 0.3, r * 0.3, Color.WHITE)
		elif u < 0.9:
			var pop := (u - 0.72) / 0.18
			draw_arc(cup, (14.0 + pop * 40.0) * k, 0.0, TAU, 24, Color(1, 1, 0.8, 1.0 - pop), 3.0)
		# a soft vignette so the edges sink back
		for i in 6:
			var f := i / 6.0
			draw_rect(Rect2(0, s.y * (0.88 + 0.12 * f), s.x, s.y * 0.12 / 6.0 + 1.0), Color(0.01, 0.05, 0.02, 0.1 + 0.6 * f))
