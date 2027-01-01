extends RefCounted

## Sudoku's menus, stock tier (menu-redesign skill §6 step 0; games/sudoku/MENU_MAP.md): built on the
## shared base menu_carousel.gd. Landing (PLAY / RESUME, NEW PUZZLE, 🏆 ⚙) and one setup slide
## (HOW HARD?: four doors). Records, Options, How to Play and Pause are the kit's own cards.
## Thread: a small Sudoku grid.

const Base = preload("res://scripts/games/sudoku/menu_carousel.gd")
const HELP = preload("res://scripts/games/sudoku/sudoku_help.gd")
const ACCENT := Color("6fb6ff")
const Daily = preload("res://scripts/games/sudoku/sudoku_daily.gd")
const LEVELS := ["easy", "medium", "hard", "expert"]
const MASTER := "master"
## The owner's hub picture (app side): whole on the Landing. An app without it shows the drawn grid.
const HERO_PIC := "res://media/hub/game_art/sudoku/hero.webp"
const GREEN := Color("7ee08a")
const COLS := 7
## Given squares drawn on each door's grid: fewer = harder.
const GIVENS := {"easy": 46, "medium": 36, "hard": 30, "expert": 24}

static func build(kit, home: Control) -> Control:
	var m := Menu.new(kit)
	home.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return m

## Kit cfg "options": the style's own Options lines (none).
static func options(_kit, _body: VBoxContainer) -> void:
	pass

## Kit cfg "thread": the small grid top-right on the kit cards.
static func thread() -> Control:
	var m := MiniGrid.new()
	m.givens = 28
	m.custom_minimum_size = Vector2(90, 90)
	return m

static func card_look(overlay: Control, title_lbl: Label, nav: Button) -> void:
	Base.card_look(overlay, title_lbl, nav, ACCENT)

static func pause_look(title_lbl: Label) -> void:
	Base.pause_look(title_lbl, ACCENT)

## A small 9x9 grid with some digits: the thread, and each difficulty door's picture.
class MiniGrid extends Control:
	var givens := 32
	var seed_n := 7

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var side := minf(size.x, size.y)
		if side <= 4.0:
			return
		var o := Vector2((size.x - side) / 2.0, (size.y - side) / 2.0)
		var cell := side / 9.0
		draw_rect(Rect2(o, Vector2(side, side)), Color("f7f3e8"))
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_n
		var font := get_theme_default_font()
		var fs := int(cell * 0.72)
		var shown := 0
		for i in 81:
			if rng.randf() > float(givens) / 81.0:  # spread over the whole grid
				continue
			shown += 1
			var p := o + Vector2(i % 9, i / 9) * cell
			draw_string(font, p + Vector2(0, cell * 0.8), str((i * 7 + i / 9 * 3) % 9 + 1),
				HORIZONTAL_ALIGNMENT_CENTER, cell, fs, Color("1d2433"))
		var lines := PackedVector2Array()
		for k in 10:
			if k % 3 == 0:
				continue
			lines.append_array([o + Vector2(k * cell, 0), o + Vector2(k * cell, side),
				o + Vector2(0, k * cell), o + Vector2(side, k * cell)])
		draw_multiline(lines, Color("1d2433", 0.35), 1.0)
		var thick := PackedVector2Array()
		for k in [0, 3, 6, 9]:
			thick.append_array([o + Vector2(k * cell, 0), o + Vector2(k * cell, side),
				o + Vector2(0, k * cell), o + Vector2(side, k * cell)])
		draw_multiline(thick, Color("1d2433"), maxf(2.0, side / 110.0))

class Menu extends Base:
	var play_btn: Button
	var play_sub: Label
	var new_btn: Button
	var icons: HBoxContainer
	var hero: MiniGrid
	var fact: Label
	var pic: TextureRect
	var daily_btn: Button
	var today_btn: Button
	var today_sub: Label
	var past_label: Label
	var days: GridContainer
	var master_btn: Button
	var subs := {}  # difficulty -> Label (best time)

	func accent() -> Color:
		return ACCENT

	func thread_art() -> Control:
		var m := MiniGrid.new()
		m.givens = 28
		return m

	func build_screens() -> void:
		hero = MiniGrid.new()
		hero.givens = 34
		hero.name = "Hero"
		var land := add_screen("landing", "landing", hero, false)
		land.add_child(hero)
		if ResourceLoader.exists(HERO_PIC):
			pic = TextureRect.new()
			pic.texture = load(HERO_PIC)
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			land.add_child(pic)
			hero.visible = false
		corner(land, "←", kit._on_hub_pressed)
		title(land, kit.tr("SUDOKU"))
		play_btn = go_button("PLAY", _on_play, 150)
		play_btn.name = "Play"
		_raise(play_btn)
		land.add_child(play_btn)
		play_sub = kit.label("", 24, INK, false, true)
		play_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		play_btn.add_child(play_sub)
		play_sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		play_sub.offset_top = -44
		play_sub.offset_bottom = -10
		new_btn = pill(kit.tr("NEW PUZZLE"), accent(), 34, 100, false)
		new_btn.name = "New"
		kit.role(new_btn, "primary")
		new_btn.pressed.connect(kit.go_screen.bind("level"))
		unbox(new_btn, Color.WHITE)   # §19f: PLAY keeps the only box
		land.add_child(new_btn)
		daily_btn = pill(kit.tr("Today's puzzle").to_upper(), accent(), 34, 100, false)
		daily_btn.name = "Daily"
		kit.role(daily_btn, "primary")
		daily_btn.pressed.connect(kit.go_screen.bind("daily"))
		unbox(daily_btn, accent().lerp(Color.WHITE, 0.4))
		land.add_child(daily_btn)
		icons = HBoxContainer.new()
		icons.name = "Icons"
		icons.alignment = BoxContainer.ALIGNMENT_CENTER
		icons.add_theme_constant_override("separation", 28)
		icons.add_child(icon("🏆", kit.go_screen.bind("records")))
		icons.add_child(icon("⚙", kit.go_screen.bind("options")))
		land.add_child(icons)
		# Learning hook (STANDARDS §15): one checked fact from the help file.
		# var facts: Array = HELP.FACTS
		# fact = kit.label("", 22, Color(1, 1, 1, 0.8), true, true)
		# fact.name = "Fact"
		# fact.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# if not facts.is_empty():
		# fact.text = kit.tr("💡 Did you know?") + " " + kit.tr(str(facts[randi() % facts.size()]))
		# land.add_child(fact)  # was: the fact on the Landing (over its word budget); now on the win screen

		var lvl := add_screen("level", "setup")
		corner(lvl, "←", kit.back_screen)
		title(lvl, kit.tr("HOW HARD?"))
		var rows := [door_row(lvl), door_row(lvl)]
		rows[1].name = "Doors2"
		for i in LEVELS.size():
			var d: String = LEVELS[i]
			var art := MiniGrid.new()
			art.givens = GIVENS[d]
			art.seed_n = 11 + i
			# best times are in 🏆 Records (no description lines on doors, skill §2)
			var b := door(rows[i / 2], kit.tr(d.capitalize()).to_upper(), art, _start.bind(d))
			for st in ["normal", "hover", "pressed", "focus"]:
				var sb := b.get_theme_stylebox(st).duplicate() as StyleBoxFlat
				if sb == null:
					continue
				sb.set_corner_radius_all(36)  # a rounded card, not a circle when the door is narrow
				b.add_theme_stylebox_override(st, sb)
		# The subscribers' extra level; a free player's tap opens the hub's card. Not shown on an app
		# that has no subscription to offer.
		master_btn = pill("★ " + kit.tr("MASTER"), accent(), 34, 100, false)
		master_btn.name = "Master"
		kit.role(master_btn, "choice")
		master_btn.pressed.connect(_start.bind(MASTER))
		unbox(master_btn, Color("ffd76a"))
		lvl.add_child(master_btn)
		_build_daily()

	## DAILY: today's puzzle, and under it the past four weeks (subscribers), solved days in green.
	func _build_daily() -> void:
		var scr := add_screen("daily", "level_select")
		corner(scr, "←", kit.back_screen)
		title(scr, kit.tr("DAILY"))
		today_btn = go_button("TODAY", _play_day.bind(0), 150)
		today_btn.name = "Today"
		_raise(today_btn)
		scr.add_child(today_btn)
		today_sub = kit.label("", 24, INK, false, true)
		today_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		today_btn.add_child(today_sub)
		today_sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		today_sub.offset_top = -44
		today_sub.offset_bottom = -10
		past_label = kit.label(kit.tr("Past days"), 28, accent().lerp(Color.WHITE, 0.4), false, true)
		past_label.name = "Past"
		past_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		scr.add_child(past_label)
		days = GridContainer.new()
		days.name = "Days"
		days.columns = COLS
		days.add_theme_constant_override("h_separation", 6)
		days.add_theme_constant_override("v_separation", 6)
		scr.add_child(days)
		for back in range(Daily.ARCHIVE_DAYS, 0, -1):
			var b := Button.new()
			b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size = Vector2(80, 80)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.add_theme_font_size_override("font_size", 34)
			b.set_meta("back", back)
			kit.role(b, "choice")
			b.pressed.connect(_play_day.bind(back))
			days.add_child(b)

	## The big word a little higher: a small line sits under it.
	func _raise(b: Button) -> void:
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			var sb := b.get_theme_stylebox(st)
			sb.content_margin_top = 0.0
			sb.content_margin_bottom = 34.0

	## Subscriber extras show when this player has them, or can be offered them.
	func _extras() -> bool:
		return kit.full_access() or kit.can_offer()

	func _play_day(back: int) -> void:
		if back > 0 and not kit.full_access():
			kit.open_offer({}, _play_day.bind(back))
			return
		kit.play_now(g._start_daily.bind(Daily.date(back)))

	func _refresh_daily() -> void:
		var day := Daily.date()
		var t := Daily.solved(day)
		var sub: String = kit.tr(Daily.level(day).capitalize())
		if Daily.saved_day() == day:
			sub += " · " + kit.tr("Resume")
		elif t >= 0:
			sub += " · ✓ " + g._format_time(t)
		today_sub.text = sub
		var show := _extras()
		past_label.visible = show
		days.visible = show
		for b in days.get_children():
			var d := Daily.date(int(b.get_meta("back")))
			b.text = str(int(d.right(2)))
			var ok := Daily.solved(d) >= 0
			kit.bare_button(b, GREEN if ok else Color.WHITE)
			if ok:
				b.add_theme_color_override("font_color", GREEN)

	func _mode(d: String) -> Dictionary:
		for m in kit.cfg.get("modes", []):
			if str(m.get("key", "")) == d:
				return m
		return {}

	func _start(d: String) -> void:
		if d == MASTER and not kit.full_access():
			kit.open_offer({}, _start.bind(d))
			return
		var m := _mode(d)
		if not m.is_empty():
			kit.start_mode(m)

	func _can_resume() -> bool:
		return kit.cfg.has("save_path") and FileAccess.file_exists(str(kit.cfg.save_path))

	## PLAY: the saved puzzle if there is one, else a new one at the last difficulty (Medium at first).
	func _on_play() -> void:
		if _can_resume():
			kit._on_resume()
		else:
			_start(_last())

	func _last() -> String:
		var l := str(kit._prefs.get("last", "medium")) if "_prefs" in kit else "medium"
		if l == MASTER:
			return MASTER if kit.full_access() else "expert"
		return l if l in LEVELS else "medium"

	func refresh() -> void:
		var resume := _can_resume()
		play_btn.text = kit.tr("RESUME") if resume else kit.tr("PLAY")
		var sub := ""
		if resume and kit.cfg.has("resume_text"):
			sub = str(kit.cfg.resume_text.call())
		else:
			sub = g._level_name(_last())
		play_sub.text = sub
		master_btn.visible = _extras()
		for d in subs:
			var best = g._best_time(d) if g != null and g.has_method("_best_time") else null
			subs[d].text = (kit.tr("Best") + " " + str(best)) if best != null else kit.tr("Not solved yet")

	func on_screen(id: String) -> void:
		super(id)
		if id in ["landing", "level"]:
			refresh()
		elif id == "daily":
			_refresh_daily()

	## A wide window (PC, sideways phone): the picture or today's button at the left, the rest beside it.
	func _layout_wide(s: Vector2) -> void:
		var half := s.x / 2.0
		var top := 40.0 + 96.0 + 12.0
		var room := s.y - top - 40.0   # the footer's line stays free
		var rw := minf(half - 72.0, 560.0)
		var rx := half + (half - rw) / 2.0
		var pw := minf(half - 48.0, room * 16.0 / 9.0)
		var ph := pw * 9.0 / 16.0
		var art: Control = pic if pic != null else hero
		art.position = Vector2(half - pw, top + (room - ph) / 2.0)
		art.size = Vector2(pw, ph)
		var k := clampf(room / 420.0, 0.7, 1.15)
		var y := top + maxf(0.0, (room - 420.0 * k) / 2.0)
		for e in [[play_btn, 130.0, 0.0], [daily_btn, 90.0, 0.0], [new_btn, 90.0, 6.0], [icons, 96.0, 0.0]]:
			var c: Control = e[0]
			c.custom_minimum_size.y = 0.0
			c.position = Vector2(rx, y)
			c.size = Vector2(rw, e[1] * k)
			y += (e[1] + e[2]) * k
		fit(daily_btn, 40, rw - 48.0)
		fit(new_btn, 40, rw - 48.0)
		# HOW HARD?: the four doors in one row, Master under them
		var lvl: Control = screens.level
		var dw := minf(s.x - 96.0, 1100.0)
		var dh := minf(room * 0.72, 320.0)
		for i in 2:
			var r: Control = lvl.get_node(["Doors", "Doors2"][i])
			for b in r.get_children():
				b.custom_minimum_size.y = dh
			r.size = Vector2(dw / 2.0 - 7.0, dh)
			r.position = Vector2((s.x - dw) / 2.0 + i * (dw / 2.0 + 7.0), top)
		master_btn.size = Vector2(rw, 84)
		master_btn.position = Vector2((s.x - rw) / 2.0, top + dh + 8.0)
		for id in ["level", "daily"]:
			var th: Control = screens[id].get_node_or_null("Thread")
			if th != null:
				th.visible = false
		today_btn.position = Vector2(half - rw - 24.0, top + (room - 150.0) / 2.0)
		today_btn.size = Vector2(rw, 150)
		past_label.position = Vector2(rx, top)
		past_label.size = Vector2(rw, 44)
		_place_days(Vector2(rx, top + 52.0), rw, minf(80.0, (room - 52.0 - 18.0) / 4.0))

	func _place_days(at: Vector2, w: float, cell_h: float) -> void:
		for b in days.get_children():
			b.custom_minimum_size = Vector2(floor((w - 6.0 * (COLS - 1)) / COLS), cell_h)
			b.add_theme_font_size_override("font_size", 34 if w > 560.0 and cell_h > 60.0 else 28)
		days.position = at
		days.size = Vector2(w, cell_h * 4.0 + 18.0)

	func layout_extra(s: Vector2) -> void:
		if s.x > s.y * 1.2:
			_layout_wide(s)
			return
		var pad := 24.0
		var colw := minf(s.x - pad * 2.0, 620.0)
		var cx := (s.x - colw) / 2.0
		var side := minf(colw * 0.62, s.y * 0.3)
		hero.position = Vector2((s.x - side) / 2.0, s.y * 0.15)
		hero.size = Vector2(side, side)
		hero.queue_redraw()
		var pic_h := side
		if pic != null:   # 16:9, never cropped
			pic_h = minf(colw * 9.0 / 16.0, s.y - 40.0 - 96.0 - 24.0 - 550.0)
			pic.position = Vector2(cx, 40.0 + 96.0 + 24.0 + maxf(0.0, (s.y - 710.0 - pic_h) * 0.25))
			pic.size = Vector2(colw, pic_h)
		var py: float = (pic.position.y + pic_h if pic != null else s.y * 0.15 + side) + 30.0
		play_btn.position = Vector2(cx, py)
		play_btn.size = Vector2(colw, 150)
		daily_btn.position = Vector2(cx, play_btn.position.y + 162.0)
		daily_btn.size = Vector2(colw, 96)
		fit(daily_btn, 46, colw - 48.0)
		new_btn.position = Vector2(cx, daily_btn.position.y + 98.0)
		new_btn.size = Vector2(colw, 96)
		fit(new_btn, 46, colw - 48.0)
		icons.position = Vector2(cx, new_btn.position.y + 104.0)
		icons.size = Vector2(colw, 96)
		var _fy := icons.position.y + 112.0
		# fact.position = Vector2(cx, fy)  # (not in the tree: the fact moved to the win screen)  # the fact moved to the win screen
		# fact.size = Vector2(colw, maxf(40.0, s.y - fy - 20.0))  # the fact moved to the win screen
		# HOW HARD?: two rows of two doors
		var lvl: Control = screens.level
		var h := s.y * 0.23   # was 0.25: room for Master underneath
		for k in [["Doors", s.y * 0.25], ["Doors2", s.y * 0.25 + h + 24.0]]:
			var r: Control = lvl.get_node(k[0])
			for b in r.get_children():
				b.custom_minimum_size.y = h  # first: the row can't shrink below its doors' old minimum
			r.size = Vector2(colw, h)
			r.position = Vector2(cx, k[1])
		master_btn.size = Vector2(colw, 96)
		master_btn.position = Vector2(cx, s.y * 0.25 + h * 2.0 + 36.0)
		# the small grid a little lower: a short title (DAILY) is tall
		for id in ["level", "daily"]:
			var th: Control = screens[id].get_node_or_null("Thread")
			if th != null:
				th.visible = s.y > 1000.0   # no room for it with large text
				th.position.y = 40.0 + 96.0 + 24.0
				th.size.y = maxf(60.0, s.y * 0.25 - th.position.y - 12.0)
		# DAILY: today, then the four weeks
		var top := s.y * 0.26
		today_btn.position = Vector2(cx, top)
		today_btn.size = Vector2(colw, 150)
		past_label.position = Vector2(cx, top + 180.0)
		past_label.size = Vector2(colw, 44)
		_place_days(Vector2(cx, top + 234.0), colw, 80.0)
