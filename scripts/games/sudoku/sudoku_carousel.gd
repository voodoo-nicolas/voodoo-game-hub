extends RefCounted

## Sudoku's menus, stock tier (menu-redesign skill §6 step 0; games/sudoku/MENU_MAP.md): built on the
## shared base menu_carousel.gd. Landing (PLAY / RESUME, NEW PUZZLE, 🏆 ⚙) and one setup slide
## (HOW HARD?: four doors). Records, Options, How to Play and Pause are the kit's own cards.
## Thread: a small Sudoku grid.

const Base = preload("res://scripts/games/sudoku/menu_carousel.gd")
const HELP = preload("res://scripts/games/sudoku/sudoku_help.gd")
const ACCENT := Color("6fb6ff")
const LEVELS := ["easy", "medium", "hard", "expert"]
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
		corner(land, "←", kit._on_hub_pressed)
		title(land, kit.tr("SUDOKU"))
		play_btn = go_button("PLAY", _on_play, 150)
		play_btn.name = "Play"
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
		land.add_child(new_btn)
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
				var sb: StyleBoxFlat = b.get_theme_stylebox(st).duplicate()
				sb.set_corner_radius_all(36)  # a rounded card, not a circle when the door is narrow
				b.add_theme_stylebox_override(st, sb)

	func _mode(d: String) -> Dictionary:
		for m in kit.cfg.get("modes", []):
			if str(m.get("key", "")) == d:
				return m
		return {}

	func _start(d: String) -> void:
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
		return l if l in LEVELS else "medium"

	func refresh() -> void:
		var resume := _can_resume()
		play_btn.text = kit.tr("RESUME") if resume else kit.tr("PLAY")
		var sub := ""
		if resume and kit.cfg.has("resume_text"):
			sub = str(kit.cfg.resume_text.call())
		else:
			sub = kit.tr(_last().capitalize())
		play_sub.text = sub
		for d in subs:
			var best = g._best_time(d) if g != null and g.has_method("_best_time") else null
			subs[d].text = (kit.tr("Best") + " " + str(best)) if best != null else kit.tr("Not solved yet")

	func on_screen(id: String) -> void:
		super(id)
		if id in ["landing", "level"]:
			refresh()

	func layout_extra(s: Vector2) -> void:
		var pad := 24.0
		var colw := minf(s.x - pad * 2.0, 620.0)
		var cx := (s.x - colw) / 2.0
		var side := minf(colw * 0.62, s.y * 0.3)
		hero.position = Vector2((s.x - side) / 2.0, s.y * 0.15)
		hero.size = Vector2(side, side)
		hero.queue_redraw()
		play_btn.position = Vector2(cx, s.y * 0.15 + side + 30.0)
		play_btn.size = Vector2(colw, 150)
		new_btn.position = Vector2(cx + colw * 0.1, play_btn.position.y + 170.0)
		new_btn.size = Vector2(colw * 0.8, 100)
		icons.position = Vector2(cx, new_btn.position.y + 120.0)
		icons.size = Vector2(colw, 96)
		var _fy := icons.position.y + 112.0
		# fact.position = Vector2(cx, fy)  # (not in the tree: the fact moved to the win screen)  # the fact moved to the win screen
		# fact.size = Vector2(colw, maxf(40.0, s.y - fy - 20.0))  # the fact moved to the win screen
		# HOW HARD?: two rows of two doors
		var lvl: Control = screens.level
		var h := s.y * 0.25
		for k in [["Doors", s.y * 0.25], ["Doors2", s.y * 0.25 + h + 36.0]]:
			var r: Control = lvl.get_node(k[0])
			for b in r.get_children():
				b.custom_minimum_size.y = h  # first: the row can't shrink below its doors' old minimum
			r.size = Vector2(colw, h)
			r.position = Vector2(cx, k[1])
