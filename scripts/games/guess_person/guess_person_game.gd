extends Control

## Guess the Person: a yes/no deduction duel against the CPU, 24 drawn faces.
## Own people, art and rules (2026-11-30).
## Landing menu style: S6 Stone Slabs ("slabs", docs/MENU_STYLES.md): sturdy cards for
## a card-table duel; the two games before used the bento grid and the rail list.

const GpEngine = preload("res://scripts/games/guess_person/guess_person_engine.gd")
const Orientation = preload("res://scripts/common/orientation.gd")
const SettingsDrawer = preload("res://scripts/common/settings_drawer.gd")
const UI = preload("res://scripts/common/ui.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const MenuStyles = preload("res://scripts/games/guess_person/menu_styles.gd")
const HomeKit = preload("res://scripts/games/guess_person/home_kit.gd")
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/guess_person/guess_person_help.gd")
const SAVE_PATH := "user://guess_person_save.json"
const HAIR := {"black": "222226", "brown": "6b3e1e", "blond": "e8c25a", "red": "c8481e", "grey": "a8a8b0", "bald": "000000"}
const EYES := {"brown": "5a3418", "blue": "3d8bff", "green": "3aa84a"}
const LEVEL_NAMES := ["Easy", "Normal", "Hard"]
## Question menu (owner 2026-12-01: a few picture buttons, each opens its answers as pictures).
## "q" = engine QUESTIONS indexes; "crook" = skull mode ("Guess the Criminal") only.
const CATS := [
	{"name": "Hair colour", "icon": ["hair", "red"], "q": [5, 6, 7, 8, 9]},
	{"name": "Hair", "icon": ["long", true], "q": [3, 10]},
	{"name": "Eyes", "icon": ["eyes", "blue"], "q": [11, 12, 13]},
	{"name": "Accessories", "icon": ["glasses", true], "q": [0, 1, 4]},
	{"name": "Facial hair", "icon": ["beard", true], "q": [2]},
	{"name": "Disguise", "icon": ["disguise", "mask"], "q": [19, 20, 21], "crook": true},
	{"name": "Marks", "icon": ["scar", true], "q": [18, 22], "crook": true},
	{"name": "Weapon", "icon": ["weapon", "knife"], "q": [14, 15, 16, 17], "crook": true},
]
## Short picture labels, one per engine question.
const OPT_LABELS := ["Glasses", "Hat", "Beard", "Long hair", "Earrings", "Black", "Brown", "Blond", "Red", "Grey",
	"Bald", "Brown eyes", "Blue eyes", "Green eyes", "Knife", "Bat", "Pistol", "Crowbar", "Scar", "Mask", "Eye patch", "Sunglasses", "Tattoo"]

var info = null
var home
var engine
var started := false
var guessing := false
var picking := false
var busy := false
var skin := "classic"
var status := ""

var board: Control
var status_label: Label
var cpu_label: Label
var ask_btn: Button
var guess_btn: Button
var question_box: Control
var cat_grid: GridContainer
var random_btn: Button
var end_dialog: Control

func _ready() -> void:
	preload("res://scripts/games/guess_person/guess_person_i18n.gd").install(self)
	Orientation.lock_portrait()
	engine = GpEngine.new()
	engine.new_game(11, 1)
	_build_ui()
	_music("calm")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = HomeKit.neon_theme()
	add_child(HomeKit.backdrop())
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 8)
	add_child(root)
	var top := MarginContainer.new()
	top.add_theme_constant_override("margin_top", 24)
	top.add_theme_constant_override("margin_left", 16)
	top.add_theme_constant_override("margin_right", 16)
	root.add_child(top)
	var bar := HBoxContainer.new()
	top.add_child(bar)
	var pause_btn := Button.new()
	pause_btn.text = "⏸"
	pause_btn.custom_minimum_size = Vector2(76, 64)
	pause_btn.pressed.connect(_on_pause)
	bar.add_child(pause_btn)
	cpu_label = Label.new()
	cpu_label.add_theme_font_size_override("font_size", 22)
	cpu_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cpu_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cpu_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bar.add_child(cpu_label)
	var me := Control.new()
	me.custom_minimum_size = Vector2(76, 90)
	me.draw.connect(_draw_my_card.bind(me))
	me.set_meta("me", true)
	bar.add_child(me)
	board = Control.new()
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.mouse_filter = Control.MOUSE_FILTER_STOP
	board.draw.connect(_draw_board)
	board.gui_input.connect(_on_board_input)
	board.resized.connect(board.queue_redraw)
	root.add_child(board)
	status_label = Label.new()
	status_label.add_theme_font_size_override("font_size", 24)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(status_label)
	var bm := MarginContainer.new()
	bm.add_theme_constant_override("margin_left", 16)
	bm.add_theme_constant_override("margin_right", 16)
	bm.add_theme_constant_override("margin_bottom", 28)
	root.add_child(bm)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 10)
	bm.add_child(bv)
	cat_grid = GridContainer.new()
	cat_grid.add_theme_constant_override("h_separation", 8)
	cat_grid.add_theme_constant_override("v_separation", 8)
	bv.add_child(cat_grid)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	bv.add_child(row)
	random_btn = Button.new()
	random_btn.text = "🎲 " + tr("Random")
	random_btn.custom_minimum_size = Vector2(0, 76)
	random_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	random_btn.pressed.connect(_pick_random)
	row.add_child(random_btn)
	ask_btn = Button.new()
	ask_btn.text = "❓ " + tr("Ask")
	ask_btn.custom_minimum_size = Vector2(0, 76)
	ask_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ask_btn.pressed.connect(_open_questions)
	ask_btn.visible = false  # replaced by the picture menu (2026-12-01); list kept as _open_questions
	row.add_child(ask_btn)
	guess_btn = Button.new()
	guess_btn.text = "🎯 " + tr("Guess")
	guess_btn.custom_minimum_size = Vector2(0, 76)
	guess_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guess_btn.toggle_mode = true
	guess_btn.toggled.connect(_on_guess_toggled)
	row.add_child(guess_btn)
	_build_questions()
	_build_cats()

	end_dialog = UI.build_dialog("", [
		{"text": tr("Play again"), "action": _new_game},
		{"text": tr("🏠 %s Home") % tr(HELP.TITLE), "action": _go_home},
	], true)
	add_child(end_dialog)
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	home = HomeKit.new({
		"landing": "slabs",
		"landing_style": MenuStyles,
		"title_colors": [Color("ffd23d"), Color("ff8a3d"), Color("ff5c8a")],
		"landing_colors": [Color("1a1030"), Color("301a50")],
		"menu_color": Color("ffd23d"),
		"help": HELP,
		"info": info,
		"accent": HomeKit.GOLD,
		"subtitle": "Ask yes or no. Knock down the faces. Name the person.",
		"logo": _draw_home_logo,
		"modes": [
			{"text": "▶  " + tr("Easy"), "sub": "Vs CPU", "action": _start.bind(0)},
			{"text": "▶  " + tr("Normal"), "sub": "Vs CPU", "action": _start.bind(1)},
			{"text": "▶  " + tr("Hard"), "sub": "Vs CPU", "action": _start.bind(2)},
		],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _new_game,
		"helps": [{"text": "💡 Best question", "how": "Asks, for you, the question that splits the faces still standing most evenly.", "action": _help_best}],
		"board": "Wins",
	})
	add_child(home)
	if info:
		add_child(info)
	var drawer := SettingsDrawer.new()
	drawer.set("default_frac", 0.05)
	add_child(drawer)

func _build_questions() -> void:
	question_box = ColorRect.new()
	(question_box as ColorRect).color = Color(0, 0, 0, 0.7)
	question_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	question_box.visible = false
	question_box.gui_input.connect(_on_dim_input)
	add_child(question_box)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	question_box.add_child(cc)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 0)
	cc.add_child(panel)
	var m := MarginContainer.new()
	for k in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		m.add_theme_constant_override(k, 20)
	panel.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	m.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var title := Label.new()
	title.add_theme_font_size_override("font_size", 36)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(title)
	question_box.set_meta("title", title)
	var x := Button.new()
	x.text = "✕"
	x.custom_minimum_size = Vector2(64, 64)
	x.pressed.connect(_close_questions)
	head.add_child(x)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	v.add_child(grid)
	question_box.set_meta("list", grid)

func _on_dim_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		_close_questions()

func _close_questions() -> void:
	question_box.visible = false

## A button with a drawn picture over a short label.
func _pic_button(label: String, draw: Callable, h: float) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, h)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_contents = true
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 0)
	b.add_child(v)
	var pic := Control.new()
	pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.draw.connect(_draw_pic.bind(pic, draw))
	v.add_child(pic)
	var l := Label.new()
	l.text = label
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 18)
	l.clip_text = true
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(l)
	return b

func _draw_pic(pic: Control, draw: Callable) -> void:
	draw.call(pic, Rect2(Vector2.ZERO, pic.size))

## The category buttons under the board (rebuilt when the skin flips).
func _build_cats() -> void:
	if not cat_grid:
		return
	for c in cat_grid.get_children():
		c.queue_free()
	var cats := _cats()
	cat_grid.columns = 4 if cats.size() > 6 else 3
	for ci in cats.size():
		var cat: Dictionary = cats[ci]
		var b := _pic_button(tr(str(cat.name)), _draw_option.bind(str(cat.icon[0]), cat.icon[1]), 84)
		b.pressed.connect(_open_cat.bind(cat))
		cat_grid.add_child(b)
		cat_grid.set_meta("c%d" % ci, b)

func _cats() -> Array:
	var out: Array = []
	for cat in CATS:
		if not cat.get("crook", false) or _crook():
			out.append(cat)
	return out

## Skull mode = "Guess the Criminal": disguises, marks and weapons join the questions.
func _crook() -> bool:
	return skin == "voodoo"

func _cat_open(cat: Dictionary) -> bool:
	for q in cat.q:
		if not engine.asked.has(q):
			return true
	return false

func _open_cat(cat: Dictionary) -> void:
	if busy or not started or picking:
		return
	(question_box.get_meta("title") as Label).text = tr(str(cat.name)).to_upper()
	var grid: GridContainer = question_box.get_meta("list")
	for c in grid.get_children():
		c.queue_free()
	for q in cat.q:
		var qq: Array = GpEngine.QUESTIONS[q]
		var b := _pic_button(tr(OPT_LABELS[q]), _draw_option.bind(str(qq[0]), qq[1]), 150)
		b.custom_minimum_size.x = 230
		b.disabled = engine.asked.has(q)
		b.pressed.connect(_ask.bind(q))
		grid.add_child(b)
	move_child(question_box, get_child_count() - 1)
	question_box.visible = true

## Picture for one answer: a face showing just that trait, an eye, or a weapon.
func _draw_option(c: Control, rect: Rect2, f: String, v) -> void:
	var ctr := rect.get_center()
	var r := minf(rect.size.x, rect.size.y) * 0.3
	if f == "eyes":
		c.draw_circle(ctr, r, Color.WHITE)
		c.draw_circle(ctr, r * 0.6, Color(str(EYES[v])))
		c.draw_circle(ctr, r * 0.28, Color("111111"))
		return
	if f == "weapon":
		_draw_weapon(c, ctr, r * 1.3, str(v), 0.0)
		return
	var p := {"name": "A", "hair": "brown", "glasses": false, "hat": false, "beard": false, "long": false, "eyes": "brown",
		"earrings": false, "skin": "f2c9a0", "weapon": "", "scar": false, "tattoo": false, "disguise": "none"}
	p[f] = v
	_draw_face(c, ctr + Vector2(0, r * 0.15), r * 0.85, p, false)

# ---------- flow ----------

var cpu_level := 1

func _start(lv: int) -> void:
	cpu_level = lv
	_new_game()

func _new_game() -> void:
	SaveUtil.delete(SAVE_PATH)
	engine.new_game(0, cpu_level)
	engine.killer = _crook()
	_begin()
	# Owner 2026-12-01: you pick who you are before the duel starts.
	picking = true
	status = tr("Pick your criminal: tap a face.") if _crook() else tr("Pick who you are: tap a face.")
	_update()

func _pick(i: int) -> void:
	engine.set_mine(i)
	picking = false
	_sfx("card_flip")
	status = tr("Your turn: ask a question.")
	_update()

func _pick_random() -> void:
	if picking:
		_pick(randi() % engine.people.size())

func _begin() -> void:
	started = true
	picking = false
	busy = false
	guessing = false
	guess_btn.button_pressed = false
	question_box.visible = false
	end_dialog.visible = false
	_update()

func _update() -> void:
	status_label.text = status
	cpu_label.text = tr("CPU: %d faces left") % engine.left(engine.cpu_up) + "\n" + tr("You: %d faces left") % engine.left(engine.my_up)
	ask_btn.disabled = busy or not started
	guess_btn.disabled = busy or not started or picking
	guess_btn.visible = not picking
	random_btn.visible = picking
	if cat_grid:
		cat_grid.visible = not picking
		var cats := _cats()
		for ci in cats.size():
			var b = cat_grid.get_meta("c%d" % ci, null)
			if b and is_instance_valid(b):
				b.disabled = busy or not started or not _cat_open(cats[ci])
	board.queue_redraw()
	var me := _find_me()
	if me:
		me.queue_redraw()

func _find_me() -> Control:
	for c in find_children("*", "Control", true, false):
		if c.has_meta("me"):
			return c
	return null

func _open_questions() -> void:
	if busy or not started:
		return
	var list: VBoxContainer = question_box.get_meta("list")
	for c in list.get_children():
		c.queue_free()
	for q in GpEngine.QUESTIONS.size():
		if engine.asked.has(q) or not engine.usable(q):
			continue
		var b := Button.new()
		b.text = tr(str(GpEngine.QUESTIONS[q][2]))
		b.custom_minimum_size = Vector2(0, 68)
		b.pressed.connect(_ask.bind(q))
		list.add_child(b)
	move_child(question_box, get_child_count() - 1)
	question_box.visible = true

func _ask(q: int) -> void:
	question_box.visible = false
	var yes: bool = engine.ask(q)
	_sfx("card_flip")
	status = tr(str(GpEngine.QUESTIONS[q][2])) + "  →  " + (tr("Yes") if yes else tr("No"))
	busy = true
	_update()
	var t := create_tween()
	t.tween_interval(1.4)
	t.tween_callback(_cpu_move)

func _help_best() -> void:
	if busy or not started or picking:
		return
	var cands: Array = []
	for i in engine.people.size():
		if engine.my_up[i]:
			cands.append(i)
	var best := -1
	var bd := 999.0
	for q in GpEngine.QUESTIONS.size():
		if engine.asked.has(q) or not engine.usable(q):
			continue
		var y := 0
		for i in cands:
			if engine.matches(i, q):
				y += 1
		if y == 0 or y == cands.size():
			continue
		var d := absf(y - cands.size() / 2.0)
		if d < bd:
			bd = d
			best = q
	if best >= 0:
		_ask(best)

func _cpu_move() -> void:
	if not started:
		return
	var r: Dictionary = engine.cpu_turn()
	if r.kind == "guess":
		status = tr("CPU guesses: %s") % str(engine.people[r.who].name)
		_end(not bool(r.right))
		return
	status = tr("CPU asks: %s") % tr(str(GpEngine.QUESTIONS[r.q][2])) + "  →  " + (tr("Yes") if r.yes else tr("No")) + "\n" + tr("Your turn.")
	busy = false
	_sfx("tap")
	_update()

func _on_guess_toggled(on: bool) -> void:
	guessing = on
	status = (tr("Tap the criminal you think the CPU has.") if _crook() else tr("Tap the person you think the CPU has.")) if on else tr("Your turn: ask a question.")
	_update()

func _on_board_input(event: InputEvent) -> void:
	if not started or busy:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var i := _card_at(event.position)
		if i < 0:
			return
		if picking:
			_pick(i)
			return
		if guessing:
			var right: bool = engine.guess(i)
			status = tr("You guess: %s") % str(engine.people[i].name)
			_end(right)
		else:
			# Tap a face to knock it down or stand it up again by hand.
			engine.my_up[i] = not engine.my_up[i]
			_sfx("card_flip")
			_update()

func _end(won: bool) -> void:
	started = false
	SaveUtil.delete(SAVE_PATH)
	var msg := (tr("You win!") if won else tr("The CPU wins.")) + "\n" + (tr("The CPU's criminal was %s.") if _crook() else tr("The CPU's person was %s.")) % str(engine.people[engine.cpu_secret].name)
	msg += "\n" + tr("Questions asked: %d") % engine.asked.size()
	if info:
		info.result("win" if won else "loss")
		info.add("Games played")
		if won:
			info.add("Wins")
			info.add("Wins (%s)" % LEVEL_NAMES[cpu_level])
			info.low("Fewest questions to win", engine.asked.size())
	_update()
	end_dialog.get_meta("message_label").text = msg
	var t := create_tween()
	t.tween_interval(1.0)
	t.tween_callback(_show_end)

func _show_end() -> void:
	end_dialog.visible = true

# ---------- drawing ----------

func _layout() -> Dictionary:
	var s := board.size
	var cols := 4
	var rows := 6
	# Owner 2026-12-01: bigger faces. Cards fill the board width.
	var cw := (s.x - 8.0) / cols
	var ch := minf(cw * 1.2, (s.y - 4.0) / rows)
	cw = minf(cw, ch * 1.05)
	var o := Vector2((s.x - cw * cols) / 2.0, (s.y - ch * rows) / 2.0)
	return {"cw": cw, "ch": ch, "o": o, "cols": cols}

func _card_at(p: Vector2) -> int:
	var L := _layout()
	var c := int(floor((p.x - L.o.x) / L.cw))
	var r := int(floor((p.y - L.o.y) / L.ch))
	if c < 0 or c >= L.cols or r < 0:
		return -1
	var i: int = r * L.cols + c
	return i if i < engine.people.size() else -1

func _draw_board() -> void:
	var L := _layout()
	for i in engine.people.size():
		var c: int = i % L.cols
		var r: int = i / L.cols
		var rect := Rect2(L.o + Vector2(c * L.cw, r * L.ch), Vector2(L.cw, L.ch)).grow(-4)
		_draw_card(board, rect, engine.people[i], engine.my_up[i] or picking)

func _draw_card(c: CanvasItem, rect: Rect2, p: Dictionary, up: bool) -> void:
	var voodoo := skin == "voodoo"
	if not up:
		c.draw_rect(rect, Color("2a3a5a") if not voodoo else Color("1a0c26"))
		c.draw_rect(rect.grow(-6), Color("34486e") if not voodoo else Color("2a1040"))
		c.draw_string(ThemeDB.fallback_font, rect.position + Vector2(0, rect.size.y * 0.6), "?", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, int(rect.size.y * 0.35), Color(1, 1, 1, 0.25))
		return
	var name_h := rect.size.y * 0.17
	var pic := Rect2(rect.position, Vector2(rect.size.x, rect.size.y - name_h))
	if voodoo:
		# Mugshot: grey wall with height lines.
		c.draw_rect(pic, Color("8a8f98"))
		var lines := PackedVector2Array()
		for k in range(1, 6):
			var y := pic.position.y + pic.size.y * k / 6.0
			lines.append(Vector2(pic.position.x, y))
			lines.append(Vector2(pic.position.x + pic.size.x * (0.25 if k % 2 else 0.12), y))
		c.draw_multiline(lines, Color("5c616a"), 2.0)
	else:
		c.draw_rect(pic, Color.WHITE)
	var face_r := minf(pic.size.x * 0.36, pic.size.y * 0.33)
	var fc := pic.position + Vector2(pic.size.x / 2.0, pic.size.y * 0.5)
	_draw_face(c, fc, face_r, p, voodoo)
	if voodoo:
		_draw_weapon(c, fc + Vector2(face_r * 1.05, face_r * 1.05), face_r * 1.1, str(p.get("weapon", "knife")), -0.5)
	c.draw_rect(Rect2(rect.position + Vector2(0, rect.size.y - name_h), Vector2(rect.size.x, name_h)), Color("2a2f45") if not voodoo else Color("1a1016"))
	c.draw_string(ThemeDB.fallback_font, rect.position + Vector2(0, rect.size.y - name_h * 0.22), str(p.name), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, int(name_h * 0.75), Color.WHITE if not voodoo else Color("ff5c5c"))

## crook = skull-mode look (jumpsuit/hoodie, stubble, mean brows, beanie); scar,
## tattoo and disguise are drawn whenever the person has them (option pictures too).
func _draw_face(c: CanvasItem, fc: Vector2, r: float, p: Dictionary, crook: bool = false) -> void:
	var skin_c := Color(str(p.skin))
	var hair_c := Color(str(HAIR[p.hair]))
	if p.long and p.hair != "bald":
		c.draw_rect(Rect2(fc + Vector2(-r * 1.15, -r * 0.4), Vector2(r * 2.3, r * 1.6)), hair_c)
	c.draw_rect(Rect2(fc + Vector2(-r * 0.35, r * 0.8), Vector2(r * 0.7, r * 0.5)), skin_c.darkened(0.1))
	var shirt := Color("5a6fa8")
	if crook:
		shirt = Color("e8742a") if str(p.name).unicode_at(0) % 2 == 1 else Color("2a2a30")
	c.draw_circle(fc + Vector2(0, r * 1.5), r * 0.9, shirt)
	c.draw_circle(fc, r, skin_c)
	if crook and p.hair != "bald":  # stubble
		c.draw_arc(fc + Vector2(0, -r * 0.1), r * 0.86, PI * 0.2, PI * 0.8, 10, Color(0, 0, 0, 0.18), r * 0.25)
	if p.hair != "bald" and not p.hat:
		c.draw_arc(fc + Vector2(0, r * 0.15), r * 1.02, PI * 1.05, PI * 1.95, 14, hair_c, r * 0.55)
	if p.beard:
		c.draw_arc(fc + Vector2(0, -r * 0.1), r * 0.92, PI * 0.15, PI * 0.85, 12, hair_c if p.hair != "bald" else Color("4a3020"), r * 0.32)
	var dis := str(p.get("disguise", "none"))
	var lw := maxf(1.5, r * 0.07)
	if dis == "mask":  # robber's eye mask
		c.draw_rect(Rect2(fc + Vector2(-r * 0.98, -r * 0.3), Vector2(r * 1.96, r * 0.42)), Color("15151a"))
	var eye := Color(str(EYES[p.eyes]))
	for sx in [-1.0, 1.0]:
		var e := fc + Vector2(sx * r * 0.38, -r * 0.08)
		c.draw_circle(e, r * 0.16, Color.WHITE)
		c.draw_circle(e, r * 0.1, eye)
		if crook:  # heavy, mean brows
			c.draw_line(e + Vector2(-sx * r * 0.2, -r * 0.3), e + Vector2(sx * r * 0.2, -r * 0.2), Color("221a14"), maxf(2.0, r * 0.1))
		if p.glasses:
			c.draw_arc(e, r * 0.27, 0, TAU, 14, Color("222222"), lw)
		if p.earrings:
			c.draw_circle(fc + Vector2(sx * r * 1.0, r * 0.3), r * 0.1, Color("ffd23d"))
		if dis == "shades":
			c.draw_rect(Rect2(e + Vector2(-r * 0.26, -r * 0.15), Vector2(r * 0.52, r * 0.3)), Color("101014"))
	if p.glasses or dis == "shades":
		c.draw_line(fc + Vector2(-r * 0.11, -r * 0.08), fc + Vector2(r * 0.11, -r * 0.08), Color("222222"), lw)
	if dis == "eyepatch":
		var pe := fc + Vector2(-r * 0.38, -r * 0.08)
		c.draw_line(fc + Vector2(-r * 0.95, -r * 0.45), fc + Vector2(r * 0.95, r * 0.05), Color("15151a"), lw)
		c.draw_circle(pe, r * 0.24, Color("15151a"))
	if crook:  # a smirk
		c.draw_line(fc + Vector2(-r * 0.25, r * 0.45), fc + Vector2(r * 0.25, r * 0.36), Color("6a2a2a"), lw * 1.1)
	else:
		c.draw_line(fc + Vector2(-r * 0.25, r * 0.42), fc + Vector2(r * 0.25, r * 0.42), Color("8a3a3a"), lw * 1.1)
	if p.get("scar", false):  # stitched cheek scar
		var sc := Color("a03030")
		var a := fc + Vector2(-r * 0.7, -r * 0.0)
		var b := fc + Vector2(-r * 0.3, r * 0.55)
		var ls := PackedVector2Array([a, b])
		for k in 3:
			var mid := a.lerp(b, 0.25 + k * 0.25)
			ls.append(mid + Vector2(-r * 0.09, r * 0.06))
			ls.append(mid + Vector2(r * 0.09, -r * 0.06))
		c.draw_multiline(ls, sc, lw)
	if p.get("tattoo", false):  # small star under the right eye
		var t := fc + Vector2(r * 0.5, r * 0.3)
		var tc := Color("2a3a8a")
		c.draw_multiline(PackedVector2Array([t + Vector2(0, -r * 0.11), t + Vector2(0, r * 0.11), t + Vector2(-r * 0.1, -r * 0.05), t + Vector2(r * 0.1, r * 0.05), t + Vector2(-r * 0.1, r * 0.05), t + Vector2(r * 0.1, -r * 0.05)]), tc, lw * 0.8)
	if p.hat:
		if crook:  # black beanie
			c.draw_arc(fc + Vector2(0, -r * 0.05), r * 0.98, PI * 1.0, PI * 2.0, 14, Color("1c1c22"), r * 0.6)
			c.draw_rect(Rect2(fc + Vector2(-r * 1.08, -r * 0.42), Vector2(r * 2.16, r * 0.22)), Color("2c2c34"))
		else:
			var hc := Color("3d5a8a")
			c.draw_rect(Rect2(fc + Vector2(-r * 1.25, -r * 0.75), Vector2(r * 2.5, r * 0.22)), hc.darkened(0.2))
			c.draw_rect(Rect2(fc + Vector2(-r * 0.8, -r * 1.35), Vector2(r * 1.6, r * 0.65)), hc)

## A cartoon weapon about 2r long, centred on at, turned by rot (radians). No blood (all-ages).
func _draw_weapon(c: CanvasItem, at: Vector2, r: float, kind: String, rot: float) -> void:
	c.draw_set_transform(at, rot, Vector2.ONE)
	match kind:
		"knife":
			c.draw_rect(Rect2(Vector2(-r * 0.9, -r * 0.12), Vector2(r * 0.6, r * 0.24)), Color("4a2c18"))
			c.draw_rect(Rect2(Vector2(-r * 0.32, -r * 0.2), Vector2(r * 0.08, r * 0.4)), Color("555a60"))
			c.draw_colored_polygon(PackedVector2Array([Vector2(-r * 0.24, -r * 0.14), Vector2(r * 0.7, -r * 0.14), Vector2(r * 0.95, 0), Vector2(-r * 0.24, r * 0.14)]), Color("d8dde4"))
		"bat":
			c.draw_line(Vector2(-r * 0.95, 0), Vector2(-r * 0.3, 0), Color("6a4022"), r * 0.16)
			c.draw_line(Vector2(-r * 0.3, 0), Vector2(r * 0.9, 0), Color("b07a44"), r * 0.3)
			c.draw_line(Vector2(-r * 0.95, 0), Vector2(-r * 0.85, 0), Color("3a2412"), r * 0.26)
		"pistol":
			c.draw_rect(Rect2(Vector2(-r * 0.6, -r * 0.3), Vector2(r * 1.4, r * 0.32)), Color("2c2f34"))
			c.draw_rect(Rect2(Vector2(-r * 0.6, -r * 0.05), Vector2(r * 0.38, r * 0.65)), Color("3c3026"))
			c.draw_rect(Rect2(Vector2(-r * 0.15, 0.0), Vector2(r * 0.25, r * 0.18)), Color("2c2f34"))
		"crowbar":
			c.draw_line(Vector2(-r * 0.9, 0), Vector2(r * 0.75, 0), Color("b8262a"), r * 0.14)
			c.draw_line(Vector2(r * 0.72, 0), Vector2(r * 0.95, -r * 0.3), Color("b8262a"), r * 0.14)
			c.draw_line(Vector2(-r * 0.9, 0), Vector2(-r * 1.0, r * 0.18), Color("b8262a"), r * 0.14)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_my_card(c: Control) -> void:
	if engine.people.is_empty():
		return
	_draw_card(c, Rect2(Vector2.ZERO, c.size), engine.people[engine.my_secret], true)
	c.draw_rect(Rect2(Vector2.ZERO, c.size), HomeKit.GOLD, false, 3.0)

func _draw_home_logo(c: Control) -> void:
	var e := GpEngine.new()
	e.new_game(77, 1)
	var w := minf(c.size.x / 3.6, c.size.y * 0.7)
	for i in 3:
		var rect := Rect2(Vector2(c.size.x / 2.0 - w * 1.6 + i * w * 1.1, c.size.y * 0.15), Vector2(w, w * 1.2))
		_draw_card(c, rect, e.people[i], i != 1)

# ---------- pause / save ----------

func _on_pause() -> void:
	_save_game()
	home.pause()

func _go_home() -> void:
	home.go_home()

func _save_game() -> void:
	if not started or busy:
		return
	SaveUtil.write(SAVE_PATH, engine.to_dict())

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	return "" if not d is Dictionary else tr("Questions asked: %d") % (d.get("asked", []) as Array).size()

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary:
		_new_game()
		return
	engine.from_dict(d)
	cpu_level = engine.level
	_begin()
	status = tr("Your turn: ask a question.")
	_update()

func _set_skin(name_: String) -> void:
	skin = name_
	if engine:
		engine.killer = _crook()
	_build_cats()
	if board:
		_update()

func _current_skin() -> String:
	return skin

func _sfx(n: String) -> void:
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(n)

func _music(style: String) -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play(style, self, 0, 1.5)
