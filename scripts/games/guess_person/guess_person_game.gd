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
const GPMenu = preload("res://scripts/games/guess_person/guess_person_menu.gd")
const HomeKit = preload("res://scripts/games/guess_person/home_kit.gd")
## Dec-2026 audit: recorded sounds from the shared sound library (others fall back to Sfx).
const SoundLib = preload("res://scripts/games/guess_person/sound_lib.gd")
const LIB_SOUNDS := {"card_flip": "casino/card_place", "win": "jingles/win_succeeded", "lose": "jingles/lose_failed"}
const GAME_INFO_PATH := "res://scripts/common/game_info.gd"
const HELP := preload("res://scripts/games/guess_person/guess_person_help.gd")
const SAVE_PATH := "user://guess_person_save.json"
## Two Landing covers (owner 2026-12-01): Guess the Person (Classic), Guess the Killer (Skull mode; was Guess the Criminal).
const COVER_PERSON := "res://games/guess_person/cover_person.jpg"
const COVER_CRIMINAL := "res://games/guess_person/cover_criminal.jpg"
## Owner 2026-12-09: Guess the Killer = the same art with a KILLER banner over the old word (tools/make_cover_killer.py).
const COVER_KILLER := "res://games/guess_person/cover_killer.jpg"
const SkullBadge = preload("res://scripts/games/guess_person/skull_badge.gd")
const HAIR := {"black": "222226", "brown": "6b3e1e", "blond": "e8c25a", "red": "c8481e", "grey": "a8a8b0", "bald": "000000"}
const EYES := {"brown": "5a3418", "blue": "3d8bff", "green": "3aa84a"}
const LEVEL_NAMES := ["Easy", "Normal", "Hard"]
## Question menu (owner 2026-12-01: a few picture buttons, each opens its answers as pictures).
## "q" = engine QUESTIONS indexes; "crook" = skull mode ("Guess the Criminal") only.
const CATS := [
	# Owner 2026-12-05: grouped as hair length / hair colour / skin colour / gender / accessories.
	# Owner 2026-12-11: Face (facial hair, eye colour) / Hair (length, colour) / Skin / Gender / Accessories (earrings, glasses, hat, necklace).
	{"name": "Face", "icon": ["eyes", "blue"], "q": [2, 11, 12, 13]},
	{"name": "Hair", "icon": ["hair", "red"], "q": [3, 10, 5, 6, 7, 8, 9]},
	{"name": "Skin colour", "icon": ["tone", "medium"], "q": [25, 26, 27]},
	{"name": "Gender", "icon": ["gender", "woman"], "q": [23, 24]},
	{"name": "Accessories", "icon": ["glasses", true], "q": [4, 0, 1, 32]},
	{"name": "Disguise", "icon": ["disguise", "mask"], "q": [19, 20, 21, 30], "crook": true},
	{"name": "Marks", "icon": ["scar", true], "q": [18, 22, 31], "crook": true},
	{"name": "Weapon", "icon": ["weapon", "knife"], "q": [14, 15, 16, 17, 28, 29], "crook": true},
]
## Short picture labels, one per engine question.
const OPT_LABELS := ["Glasses", "Hat", "Beard", "Long hair", "Earrings", "Black", "Brown", "Blond", "Red", "Grey",
	"Bald", "Brown eyes", "Blue eyes", "Green eyes", "Knife", "Bat", "Pistol", "Crowbar", "Scar", "Mask", "Eye patch", "Sunglasses", "Tattoo",
	"Man", "Woman", "Light skin", "Medium skin", "Dark skin", "Axe", "Hammer", "Hoodie", "Neck tattoo", "Necklace"]

var info = null
var home
var engine
var started := false
var guessing := false
var picking := false
var busy := false
var helped := false   # 💡 used in this game
var skin := "classic"
var status := ""
var badge: Control
var covers := {}

var board: Control
var status_label: Label
var cpu_label: Label
var ask_btn: Button
var guess_btn: Button
var question_box: Control
var cat_grid: GridContainer
var random_btn: Button
var end_dialog: Control
var mid: HBoxContainer
var controls: Control
var wide := false

func _ready() -> void:
	preload("res://scripts/games/guess_person/guess_person_i18n.gd").install(self)
	Orientation.lock_portrait()
	set_process(false)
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
	HomeKit.bare_button(pause_btn, HomeKit.BUTTON)  # STANDARDS §19f: a bare icon, no box
	for _fc in ["font_color", "font_focus_color"]:
		pause_btn.add_theme_color_override(_fc, Color(1, 1, 1, 0.92))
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
	# Wide screens (PC, owner 2026-12-05: "can't really see anything"): the board
	# and the controls sit side by side; _relayout moves the controls.
	mid = HBoxContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 12)
	root.add_child(mid)
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.size_flags_stretch_ratio = 1.6
	mid.add_child(board)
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
	controls = bm
	resized.connect(_relayout)
	# A window that opens at its final size never sends "resized" (PC, owner
	# 2026-12-06: still tiny), so lay out once now too.
	_relayout.call_deferred()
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
	end_dialog.visibility_changed.connect(func(): guess_btn.modulate.a = 0.0 if end_dialog.visible else 1.0)   # §19f: not behind the result
	for b in end_dialog.find_children("*", "Button", true, false):   # §19f: Play again keeps the box (Guess still shows under the card)
		if str((b as Button).text).begins_with("🏠"):
			HomeKit.bare_button(b, HomeKit.BUTTON)
			if get_viewport_rect().size.x < 560.0:   # the largest text on a phone: the long name was cut
				b.add_theme_font_size_override("font_size", 20)
			# GameInfo adds "See board" to this card after a game: bare as well.
			b.get_parent().child_entered_tree.connect(func(n: Node):
				if n is Button and str((n as Button).text).begins_with("👁"):   # only that one: Play again keeps its box
					HomeKit.bare_button.call_deferred(n, HomeKit.BUTTON))
	if ResourceLoader.exists(GAME_INFO_PATH):
		info = load(GAME_INFO_PATH).new(HELP)
	home = HomeKit.new({
		"pause_plain": true,  # STANDARDS §19f: pause menu as bare words, no boxes
		# Carousel standard, stock tier (owner 2026-12-09; guess_person_menu.gd, games/guess_person/MENU_MAP.md).
		# Was S6 Stone Slabs until 2026-12-09: "landing": "slabs", "landing_style": MenuStyles,
		"landing": "carousel",
		"landing_style": GPMenu,
		"records": true,
		"pause": "carousel",
		"card_look": Callable(GPMenu, "card_look"),
		"pause_look": Callable(GPMenu, "pause_look"),
		"card_restyle": Callable(GPMenu, "card_restyle"),
		"records_hero": "Wins",
		"thread": _menu_thread,
		"title_colors": [Color("ffd23d"), Color("ff8a3d"), Color("ff5c8a")],
		"landing_colors": [Color("1a1030"), Color("301a50")],
		"menu_color": Color("ffd23d"),
		"help": HELP,
		"info": info,
		"play_look": "photo", "play_color": Color("d8a52c"),  # STANDARDS §9.8a
		"accent": HomeKit.GOLD,
		"subtitle": "Ask yes or no. Knock down the faces. Name the person.",
		"logo": _draw_home_logo,
		"cover": true,
		"hide_title": true,
		"cover_badge": _make_badge,
		"modes": [
			{"text": "▶  " + tr("Easy"), "sub": "Vs CPU", "key": "easy", "action": _start.bind(0)},
			{"text": "▶  " + tr("Normal"), "sub": "Vs CPU", "key": "normal", "action": _start.bind(1)},
			{"text": "▶  " + tr("Hard"), "sub": "Vs CPU", "key": "hard", "action": _start.bind(2)},
		],
		"save_path": SAVE_PATH,
		"resume": _load_saved_game,
		"resume_text": _resume_text,
		"restart": _new_game,
		"daily_helps": true,   # money model (owner 2026-12-23): 1 free help every 12 h, subscribers 5 a day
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
	panel.custom_minimum_size = Vector2(minf(520.0, get_viewport_rect().size.x - 32.0), 0)   # 520 ran past a phone at the largest text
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
	HomeKit.bare_button(x, HomeKit.BUTTON)   # §19f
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
	HomeKit.bare_button(b, HomeKit.BUTTON)   # STANDARDS §19f: a picture and its word, no box (2026-12-24)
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
		cat_grid.remove_child(c)
		c.queue_free()
	var cats := _cats()
	if wide:
		cat_grid.columns = 3
	else:
		cat_grid.columns = 5 if cats.size() > 8 else 4
	for ci in cats.size():
		var cat: Dictionary = cats[ci]
		var b := _pic_button(tr(str(cat.name)), _draw_option.bind(str(cat.icon[0]), cat.icon[1]), 84)
		b.name = "Cat%d" % ci   # the picture test presses it by name
		b.pressed.connect(_open_cat.bind(cat))
		cat_grid.add_child(b)
		cat_grid.set_meta("c%d" % ci, b)

func _cats() -> Array:
	var out: Array = []
	for cat in CATS:
		if not cat.get("crook", false) or _crook():
			out.append(cat)
	return out

## Skull mode = "Guess the Killer" (was "Guess the Criminal" until 2026-12-09): disguises, marks and weapons join the questions.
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
	# As many answers side by side as fit (2 on a phone, 4 on a PC): two columns ran off the bottom of a
	# PC window and the last answers could not be reached (2026-12-24).
	var vp := get_viewport_rect().size
	var cols := clampi(int((vp.x - 90.0) / 214.0), 2, maxi(2, mini(5, cat.q.size())))
	var rows := ceili(cat.q.size() / float(cols))
	var bh := clampf((vp.y - 190.0) / rows - 14.0, 84.0, 150.0)
	grid.columns = cols
	for q in cat.q:
		var qq: Array = GpEngine.QUESTIONS[q]
		var b := _pic_button(tr(OPT_LABELS[q]), _draw_option.bind(str(qq[0]), qq[1]), bh)
		b.custom_minimum_size.x = minf(230.0, (vp.x - 90.0) / cols - 14.0)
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
		_draw_weapon(c, ctr + Vector2(-r * 1.0, r * 0.4), r * 1.8, str(v), -0.35)
		return
	var p := {"name": "A", "hair": "brown", "glasses": false, "hat": false, "beard": false, "long": false, "eyes": "brown",
		"earrings": false, "skin": "f2c9a0", "weapon": "", "scar": false, "tattoo": false, "disguise": "none",
		"gender": "man", "tone": "light", "shirt": "3d6fd8", "style": 0, "hat_c": "6b4a2a", "gshape": "square", "neck_tat": false, "necklace": false, "face": "oval", "hat_t": "fedora", "ear_style": "hoop", "ear_c": "ffd23d", "ear_side": 1.0}
	p[f] = v
	if f == "tone":
		p.skin = GpEngine.TONES[v][1]
	elif f == "gender" and v == "woman":
		p.long = true
		p.shirt = "e86aa8"
		p.face = "heart"
	elif f == "long" or (f in ["earrings", "hair"] and v != "bald"):
		p.gender = "woman" if f != "hair" else "man"
	var side := minf(rect.size.x, rect.size.y) * 0.98
	c.draw_texture_rect(_face_tex(p, f in ["disguise", "scar", "tattoo", "neck_tat"]), Rect2(ctr - Vector2(side, side) / 2.0, Vector2(side, side)), false)

# ---------- flow ----------

var cpu_level := 1

func _start(lv: int) -> void:
	cpu_level = lv
	_new_game()

func _new_game() -> void:
	SaveUtil.delete(SAVE_PATH)
	engine.new_game(0, cpu_level)
	engine.killer = _crook()
	helped = false
	_begin()
	# Owner 2026-12-01: you pick who you are before the duel starts.
	picking = true
	status = tr("Pick your killer: tap a face.") if _crook() else tr("Pick who you are: tap a face.")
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
	_snap_flips = true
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
	_sync_flips()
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

## Returns true when it asked something. Until 2026-12-24 it returned nothing: the kit then said "No help needed"
## while the question was asked, and never spent the help.
func _help_best() -> bool:
	if busy or not started or picking:
		return false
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
	if best < 0:
		return false
	helped = true
	_ask(best)
	return true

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
	status = (tr("Tap the killer you think the CPU has.") if _crook() else tr("Tap the person you think the CPU has.")) if on else tr("Your turn: ask a question.")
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
	_sfx("win" if won else "lose")  # Dec-2026 audit: the end of a game was silent
	var msg := (tr("You win!") if won else tr("The CPU wins.")) + "\n" + (tr("The CPU's killer was %s.") if _crook() else tr("The CPU's person was %s.")) % str(engine.people[engine.cpu_secret].name)
	msg += "\n" + tr("Questions asked: %d") % engine.asked.size()
	if won and helped:
		msg += "\n" + tr("You used a help, so this one doesn't count for the leaderboard.")
	if info:
		info.result("win" if won else "loss")
		info.add("Games played")
		if won:
			if not helped:   # tier perks (2026-12-24): a win with a help stays off the Wins board, for everyone alike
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

func _relayout() -> void:
	if not controls or not mid:
		return
	var w := size.x > size.y * 1.1
	if w == wide:
		return
	wide = w
	controls.get_parent().remove_child(controls)
	if wide:
		controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		controls.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mid.add_child(controls)
	else:
		controls.size_flags_vertical = Control.SIZE_FILL
		mid.get_parent().add_child(controls)
	_build_cats()
	_update()

func _layout() -> Dictionary:
	var s := board.size
	# Owner 2026-12-01: bigger faces. 4 x 6 on a phone; wide screens pick the grid
	# (6 x 4, 8 x 3) that gives the biggest cards.
	var cols := 4
	var best := 0.0
	for k in [4, 6, 8]:
		var rr: int = ceili(24.0 / k)
		var w: float = (s.x - 8.0) / k
		var hh := minf(w * 1.2, (s.y - 4.0) / rr)
		w = minf(w, hh * 1.05)
		if w > best + 0.5:
			best = w
			cols = k
	var rows := ceili(24.0 / cols)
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
		var v: float = flip_v[i] if i < flip_v.size() else (0.0 if engine.my_up[i] or picking else 1.0)
		if v <= 0.0 or v >= 1.0:
			_draw_card(board, rect, engine.people[i], v < 0.5)
			continue
		# Mid-flip: squash across, lift a little (owner 2026-12-05: animate the cards flipping).
		var lift := 1.0 + 0.08 * sin(v * PI)
		var sc := Vector2(maxf(0.03, absf(cos(v * PI))) * lift, lift)
		var ctr := rect.get_center()
		board.draw_set_transform(ctr - ctr * sc, 0.0, sc)
		_draw_card(board, rect, engine.people[i], v < 0.5)
		board.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## Card flips: 0 = face up, 1 = face down. Faces that fall together go one after another.
var flip_v: Array = []
var flip_t: Array = []
var flip_wait: Array = []
var _snap_flips := true

func _sync_flips() -> void:
	var n: int = engine.people.size()
	if flip_v.size() != n:
		flip_v.resize(n)
		flip_t.resize(n)
		flip_wait.resize(n)
		_snap_flips = true
	var k := 0
	for i in n:
		var t := 0.0 if (engine.my_up[i] or picking) else 1.0
		if _snap_flips:
			flip_v[i] = t
			flip_t[i] = t
			flip_wait[i] = 0.0
		elif t != flip_t[i]:
			flip_t[i] = t
			flip_wait[i] = k * 0.06
			k += 1
	_snap_flips = false
	set_process(k > 0 or is_processing())

func _process(delta: float) -> void:
	var moving := false
	for i in flip_v.size():
		if flip_v[i] == flip_t[i]:
			continue
		moving = true
		if flip_wait[i] > 0.0:
			flip_wait[i] -= delta
			continue
		flip_v[i] = move_toward(flip_v[i], flip_t[i], delta * 3.5)
	if moving:
		board.queue_redraw()
	else:
		set_process(false)

## A card, face up (cached face picture) or face down. Flips are drawn by _draw_board.
func _draw_card(c: CanvasItem, rect: Rect2, p: Dictionary, up: bool) -> void:
	var voodoo := skin == "voodoo"
	if not up:
		c.draw_rect(rect, Color("2a3a5a") if not voodoo else Color("1a0c26"))
		c.draw_rect(rect.grow(-6), Color("34486e") if not voodoo else Color("2a1040"))
		c.draw_string(ThemeDB.fallback_font, rect.position + Vector2(0, rect.size.y * 0.6), "?", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, int(rect.size.y * 0.35), Color(1, 1, 1, 0.25))
		return
	var name_h := rect.size.y * 0.14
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
		c.draw_rect(pic, Color("eef3f8"))
	var side := minf(pic.size.x, pic.size.y)
	c.draw_texture_rect(_face_tex(p, voodoo), Rect2(pic.position + Vector2((pic.size.x - side) / 2.0, pic.size.y - side), Vector2(side, side)), false)
	c.draw_rect(Rect2(rect.position + Vector2(0, rect.size.y - name_h), Vector2(rect.size.x, name_h)), Color("2a2f45") if not voodoo else Color("1a1016"))
	c.draw_string(ThemeDB.fallback_font, rect.position + Vector2(0, rect.size.y - name_h * 0.22), str(p.name), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, int(name_h * 0.75), Color.WHITE if not voodoo else Color("ff5c5c"))

# ---------- face pictures (owner 2026-12-05: better, more detailed faces) ----------
# Each face is drawn once into its own SubViewport and then shown as a texture: the
# detailed drawing (dozens of polygons) would cost far too much redrawn every frame.

const FACE_PX := 220
var _face_cache := {}

func _face_tex(p: Dictionary, crook: bool) -> Texture2D:
	var key := str(p) + ("|c" if crook else "")
	if _face_cache.has(key):
		return (_face_cache[key] as SubViewport).get_texture()
	if _face_cache.size() > 90:
		for v in _face_cache.values():
			(v as Node).queue_free()
		_face_cache.clear()
	var vp := SubViewport.new()
	vp.size = Vector2i(FACE_PX, FACE_PX)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var cv := Control.new()
	cv.size = Vector2(FACE_PX, FACE_PX)
	cv.draw.connect(_draw_face_cell.bind(cv, p.duplicate(), crook))
	vp.add_child(cv)
	add_child.call_deferred(vp)
	_face_cache[key] = vp
	return vp.get_texture()

func _draw_face_cell(cv: Control, p: Dictionary, crook: bool) -> void:
	# Owner 2026-12-09: bigger faces: the head fills more of the picture (was r 0.31, centre 0.5).
	var r := FACE_PX * 0.36
	var fc := Vector2(FACE_PX * 0.5, FACE_PX * 0.53)
	_draw_face(cv, fc, r, p, crook)
	if crook and str(p.get("weapon", "")) != "":
		# Held up in the right hand, so it reads as "carrying" (owner 2026-12-05: weapons were hard to tell apart).
		_draw_weapon(cv, fc + Vector2(r * 0.95, r * 0.85), r * 1.0, str(p.weapon), -PI / 2.0 + 0.45, Color(str(p.skin)))

## Points on an ellipse from angle a0 to a1 (radians, y down: 0..PI is the lower half).
func _ell(ctr: Vector2, rx: float, ry: float, a0: float, a1: float, n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in n + 1:
		var a := lerpf(a0, a1, float(k) / n)
		out.append(ctr + Vector2(cos(a) * rx, sin(a) * ry))
	return out

func _poly(c: CanvasItem, pts: PackedVector2Array, col: Color, line := Color(0, 0, 0, 0), w := 1.0) -> void:
	c.draw_colored_polygon(pts, col)
	if line.a > 0.0:
		var loop := pts.duplicate()
		loop.append(pts[0])
		c.draw_polyline(loop, line, w, true)

## crook = skull-mode look (darker clothes, stubble, mean brows, beanie, and the
## person's scar, tattoo and disguise).
func _draw_face(c: CanvasItem, fc: Vector2, r: float, p: Dictionary, crook: bool = false) -> void:
	var skin_c := Color(str(p.get("skin", "f2c9a0")))
	var bald: bool = p.hair == "bald"
	var hair_c := Color(str(HAIR[p.hair])) if not bald else skin_c
	var woman: bool = str(p.get("gender", "man")) == "woman"
	var lw := maxf(1.5, r * 0.06)
	var ink := skin_c.darkened(0.55)
	var shape := str(p.get("face", "oval"))  # owner 2026-12-11: very different face shapes
	var hw := _head_w(shape)
	# Long hair falls behind the head and shoulders.
	if p.long and not bald:
		var back := _ell(fc + Vector2(0, -r * 0.05), r * 1.16, r * 1.2, PI, TAU, 16)
		back.append_array(PackedVector2Array([fc + Vector2(r * 1.22, r * 0.6), fc + Vector2(r * 1.12, r * 1.4), fc + Vector2(r * 0.55, r * 1.5),
			fc + Vector2(r * 0.45, r * 0.6), fc + Vector2(-r * 0.45, r * 0.6), fc + Vector2(-r * 0.55, r * 1.5), fc + Vector2(-r * 1.12, r * 1.4), fc + Vector2(-r * 1.22, r * 0.6)]))
		_poly(c, back, hair_c.darkened(0.15))
		var st := PackedVector2Array()
		for sx in [-1.0, 1.0]:
			for k in 4:
				var x: float = sx * r * (0.62 + k * 0.15)
				st.append(fc + Vector2(x, r * 0.1))
				st.append(fc + Vector2(x * 1.02, r * 1.38))
		c.draw_multiline(st, hair_c.darkened(0.35), maxf(1.0, r * 0.035))
	# Neck and shirt (owner 2026-12-05: everyone a different coloured shirt).
	c.draw_rect(Rect2(fc + Vector2(-r * 0.3, r * 0.7), Vector2(r * 0.6, r * 0.6)), skin_c.darkened(0.15))
	var shirt := Color(str(p.get("shirt", "5a6fa8")))
	if crook:
		shirt = shirt.darkened(0.3)
	var body := PackedVector2Array([fc + Vector2(-r * 1.45, r * 2.6), fc + Vector2(-r * 1.38, r * 1.62), fc + Vector2(-r * 1.0, r * 1.22),
		fc + Vector2(-r * 0.32, r * 1.08), fc + Vector2(r * 0.32, r * 1.08), fc + Vector2(r * 1.0, r * 1.22), fc + Vector2(r * 1.38, r * 1.62), fc + Vector2(r * 1.45, r * 2.6)])
	_poly(c, body, shirt, shirt.darkened(0.4), lw)
	if woman:
		_poly(c, _ell(fc + Vector2(0, r * 1.08), r * 0.42, r * 0.32, 0.0, PI, 10), skin_c.darkened(0.15))
	else:
		_poly(c, PackedVector2Array([fc + Vector2(-r * 0.3, r * 1.08), fc + Vector2(r * 0.3, r * 1.08), fc + Vector2(0, r * 1.45)]), skin_c.darkened(0.15))
		c.draw_multiline(PackedVector2Array([fc + Vector2(-r * 0.32, r * 1.06), fc + Vector2(-r * 0.05, r * 1.5), fc + Vector2(r * 0.32, r * 1.06), fc + Vector2(r * 0.05, r * 1.5)]), shirt.lightened(0.35), lw)
	var dis := str(p.get("disguise", "none")) if crook else "none"
	var hood_c := shirt.darkened(0.25)
	if dis == "hood":  # hoodie: the hood frames the head (owner 2026-12-09: delinquent looks)
		var hd := _ell(fc + Vector2(0, -r * 0.08), r * 1.18, r * 1.3, 0.0, TAU, 28)
		hd.remove_at(hd.size() - 1)
		_poly(c, hd, hood_c.darkened(0.25), hood_c.darkened(0.55), lw)
	if crook and p.get("neck_tat", false):  # spider web on the throat
		var nt := fc + Vector2(0, r * 1.17)
		var tc := Color("2a3a8a")
		var web := PackedVector2Array()
		for k in 6:
			var a := TAU * k / 6.0
			web.append(nt)
			web.append(nt + Vector2(cos(a), sin(a) * 0.7) * r * 0.2)
		c.draw_multiline(web, tc, maxf(1.0, lw * 0.6))
		c.draw_arc(nt, r * 0.11, 0, TAU, 8, tc, maxf(1.0, lw * 0.5))
	# Ears, head.
	for sx in [-1.0, 1.0]:
		c.draw_circle(fc + Vector2(sx * r * hw, r * 0.05), r * 0.16, skin_c.darkened(0.08))
	var head := _head_pts(fc, r, shape)
	_poly(c, head, skin_c, skin_c.darkened(0.3), maxf(1.0, lw * 0.6))
	if crook and not p.beard:  # stubble
		var stub := _ell(fc + Vector2(0, r * 0.02), r * (hw - 0.02), r * 0.98, 0.1, PI - 0.1, 12)
		stub.append_array(_ell(fc + Vector2(0, r * 0.3), r * 0.55, r * 0.4, PI - 0.1, 0.1, 10))
		_poly(c, stub, Color(0, 0, 0, 0.16))
	if woman:
		for sx in [-1.0, 1.0]:
			c.draw_circle(fc + Vector2(sx * r * 0.5, r * 0.3), r * 0.15, Color(0.95, 0.4, 0.45, 0.22))
	if not bald:
		_draw_hair_top(c, fc, r, hair_c, int(p.get("style", 0)), woman, hw / 0.88)
	else:
		c.draw_arc(fc + Vector2(-r * 0.15, -r * 0.55), r * 0.3, PI * 1.15, PI * 1.6, 8, Color(1, 1, 1, 0.35), r * 0.07)
	# Brows, eyes.
	var brow := hair_c.darkened(0.35) if not bald else skin_c.darkened(0.5)
	# Disguises, scars and tattoos belong to Skull mode only (they were showing in Classic).
	if dis == "hood":  # the hood's rim over the hair
		var rim := _ell(fc + Vector2(0, -r * 0.08), r * 1.18, r * 1.3, PI * 0.9, PI * 2.1, 22)
		rim.append_array(_ell(fc + Vector2(0, -r * 0.02), r * 0.9, r * 1.04, PI * 2.1, PI * 0.9, 22))
		_poly(c, rim, hood_c, hood_c.darkened(0.5), lw)
		c.draw_line(fc + Vector2(-r * 0.3, r * 1.0), fc + Vector2(-r * 0.34, r * 1.5), Color("eeeeee"), lw)
		c.draw_line(fc + Vector2(r * 0.3, r * 1.0), fc + Vector2(r * 0.34, r * 1.5), Color("eeeeee"), lw)
	if dis == "mask":  # robber's eye mask, with ties
		var m := _ell(fc + Vector2(0, -r * 0.06), r * 0.92, r * 0.24, 0.0, TAU, 20)
		m.remove_at(m.size() - 1)
		_poly(c, m, Color("15151a"))
		c.draw_line(fc + Vector2(-r * 0.9, -r * 0.06), fc + Vector2(-r * 1.15, r * 0.2), Color("15151a"), lw)
	var eye := Color(str(EYES[p.eyes]))
	for sx in [-1.0, 1.0]:
		var e := fc + Vector2(sx * r * 0.36, -r * 0.05)
		if crook:
			c.draw_line(fc + Vector2(sx * r * 0.14, -r * 0.24), fc + Vector2(sx * r * 0.56, -r * 0.36), brow, maxf(2.0, r * 0.1))
		elif woman:
			c.draw_polyline(PackedVector2Array([fc + Vector2(sx * r * 0.18, -r * 0.27), fc + Vector2(sx * r * 0.36, -r * 0.35), fc + Vector2(sx * r * 0.55, -r * 0.29)]), brow, maxf(1.2, r * 0.05), true)
		else:
			c.draw_line(fc + Vector2(sx * r * 0.16, -r * 0.29), fc + Vector2(sx * r * 0.56, -r * 0.32), brow, maxf(2.0, r * 0.09))
		if dis == "eyepatch" and sx < 0.0:
			continue
		var white := _ell(e, r * 0.17, r * 0.12, 0.0, TAU, 16)
		white.remove_at(white.size() - 1)
		_poly(c, white, Color.WHITE)
		c.draw_circle(e, r * 0.095, eye)
		c.draw_circle(e, r * 0.045, Color("111111"))
		c.draw_circle(e + Vector2(r * 0.03, -r * 0.03), r * 0.025, Color.WHITE)
		c.draw_polyline(_ell(e, r * 0.17, r * 0.12, PI, TAU, 8), ink, maxf(1.0, lw * (0.9 if woman else 0.6)), true)
		if woman:  # lashes
			var ls := PackedVector2Array()
			for k in 3:
				var a := PI * (1.55 + 0.17 * k) if sx > 0 else PI * (1.45 - 0.17 * k)
				var base := e + Vector2(cos(a) * r * 0.17, sin(a) * r * 0.12)
				ls.append(base)
				ls.append(base + Vector2(cos(a) * r * 0.08, sin(a) * r * 0.08))
			c.draw_multiline(ls, ink, maxf(1.0, lw * 0.6))
	# Nose.
	c.draw_polyline(PackedVector2Array([fc + Vector2(r * 0.02, r * 0.02), fc + Vector2(-r * 0.07, r * 0.22), fc + Vector2(r * 0.06, r * 0.25)]), skin_c.darkened(0.35), maxf(1.0, lw * 0.7), true)
	# Beard (before the mouth, which sits on top of it).
	if p.beard:
		var bc := hair_c if not bald else Color("4a3020")
		var bd := _ell(fc + Vector2(0, r * 0.02), r * (hw + 0.02), r * 1.04, 0.05, PI - 0.05, 14)
		bd.append_array(_ell(fc + Vector2(0, r * 0.32), r * 0.48, r * 0.36, PI - 0.05, 0.05, 10))
		_poly(c, bd, bc.darkened(0.05))
		var bs := PackedVector2Array()
		for k in 7:
			var a := PI * (0.15 + 0.7 * k / 6.0)
			bs.append(fc + Vector2(cos(a) * r * 0.62, r * 0.32 + sin(a) * r * 0.5))
			bs.append(fc + Vector2(cos(a) * r * 0.82, r * 0.1 + sin(a) * r * 0.88))
		c.draw_multiline(bs, bc.darkened(0.3), maxf(1.0, r * 0.035))
		_poly(c, PackedVector2Array([fc + Vector2(-r * 0.32, r * 0.42), fc + Vector2(-r * 0.12, r * 0.3), fc + Vector2(r * 0.12, r * 0.3), fc + Vector2(r * 0.32, r * 0.42), fc + Vector2(0, r * 0.38)]), bc.darkened(0.12))
	# Mouth.
	if crook:  # a smirk
		c.draw_polyline(PackedVector2Array([fc + Vector2(-r * 0.22, r * 0.5), fc + Vector2(r * 0.05, r * 0.48), fc + Vector2(r * 0.26, r * 0.4)]), Color("6a2a2a"), lw * 1.1, true)
	elif woman:
		var lips := _ell(fc + Vector2(0, r * 0.49), r * 0.19, r * 0.075, 0.0, TAU, 16)
		lips.remove_at(lips.size() - 1)
		_poly(c, lips, Color("c8506a"))
		c.draw_line(fc + Vector2(-r * 0.18, r * 0.49), fc + Vector2(r * 0.18, r * 0.49), Color("7a2a3a"), maxf(1.0, lw * 0.6))
	else:
		c.draw_polyline(PackedVector2Array([fc + Vector2(-r * 0.22, r * 0.46), fc + Vector2(0, r * 0.52), fc + Vector2(r * 0.22, r * 0.46)]), Color("8a3a3a"), lw * 1.1, true)
	# Glasses / sunglasses.
	if p.glasses or dis == "shades":
		var frame := Color("222222")
		for sx in [-1.0, 1.0]:
			var e := fc + Vector2(sx * r * 0.36, -r * 0.05)
			var g := Rect2(e - Vector2(r * 0.22, r * 0.17), Vector2(r * 0.44, r * 0.32))
			if dis == "shades":
				c.draw_rect(g, Color("101014"))
				c.draw_line(g.position + Vector2(r * 0.06, r * 0.08), g.position + Vector2(r * 0.16, r * 0.04), Color(1, 1, 1, 0.4), maxf(1.0, lw * 0.6))
			else:
				# Four frame shapes (owner 2026-12-09: glasses in different shapes).
				var lens: PackedVector2Array
				match str(p.get("gshape", "square")):
					"round":
						lens = _ell(e, r * 0.2, r * 0.2, 0.0, TAU, 18)
					"cat":  # upswept outer corner
						lens = PackedVector2Array([e + Vector2(-sx * r * 0.2, -r * 0.1), e + Vector2(sx * r * 0.05, -r * 0.14), e + Vector2(sx * r * 0.27, -r * 0.24),
							e + Vector2(sx * r * 0.2, r * 0.06), e + Vector2(0, r * 0.14), e + Vector2(-sx * r * 0.18, r * 0.08)])
					"aviator":  # teardrop
						lens = PackedVector2Array([e + Vector2(-sx * r * 0.2, -r * 0.14), e + Vector2(sx * r * 0.22, -r * 0.14), e + Vector2(sx * r * 0.2, r * 0.06)])
						for k in 8:  # lower curve, mirrored per eye so the outline never crosses itself
							var ang := lerpf(0.3, PI, (k + 1) / 8.0)
							lens.append(e + Vector2(sx * cos(ang) * r * 0.2, r * 0.04 + sin(ang) * r * 0.15))
						frame = Color("b8902a")
					_:
						lens = PackedVector2Array([g.position, g.position + Vector2(g.size.x, 0), g.end, g.position + Vector2(0, g.size.y)])
				if lens[0].is_equal_approx(lens[lens.size() - 1]):
					lens.remove_at(lens.size() - 1)  # a repeated point breaks the fill
				_poly(c, lens, Color(0.7, 0.85, 1.0, 0.18))
				var ring := lens.duplicate()
				ring.append(lens[0])
				c.draw_polyline(ring, frame, lw, true)
			c.draw_line(fc + Vector2(sx * r * 0.58, -r * 0.1), fc + Vector2(sx * r * 0.86, -r * 0.02), frame, lw)
		c.draw_line(fc + Vector2(-r * 0.14, -r * 0.08), fc + Vector2(r * 0.14, -r * 0.08), frame, lw)
	# Eye patch: the strap runs from the patch back over the ear and up across the
	# forehead, above the other eye (owner 2026-12-05: it used to cross the other eye).
	if dis == "eyepatch":
		var pe := fc + Vector2(-r * 0.36, -r * 0.05)
		var strap := Color("15151a")
		c.draw_line(pe, fc + Vector2(-r * 0.88, -r * 0.18), strap, lw)
		c.draw_line(pe, fc + Vector2(r * 0.86, -r * 0.62), strap, lw)
		var patch := _ell(pe, r * 0.22, r * 0.18, 0.0, TAU, 16)
		patch.remove_at(patch.size() - 1)
		_poly(c, patch, strap, Color("3a3a44"), maxf(1.0, lw * 0.5))
	if p.earrings:
		# Women wear a pair, men one at most (owner 2026-12-11); style and metal vary.
		var sides: Array = [-1.0, 1.0] if woman else [float(p.get("ear_side", 1.0))]
		var ec := Color(str(p.get("ear_c", "ffd23d")))
		var es := str(p.get("ear_style", "hoop"))
		for sx in sides:
			var lobe := fc + Vector2(sx * r * hw, r * 0.24)
			match es:
				"stud":
					c.draw_circle(lobe + Vector2(0, r * 0.04), r * 0.07, ec)
				"drop":
					c.draw_line(lobe, lobe + Vector2(0, r * 0.2), ec, maxf(1.0, lw * 0.5))
					c.draw_circle(lobe + Vector2(0, r * 0.26), r * 0.075, ec)
				_:
					c.draw_arc(lobe + Vector2(0, r * 0.08), r * 0.09, 0, TAU, 12, ec, maxf(1.5, lw * 0.8), true)
	if p.get("necklace", false):
		var nc := Color("e8c84a") if int(str(p.get("shirt", "0")).hash()) % 2 == 0 else Color("e8e8f0")
		c.draw_polyline(_ell(fc + Vector2(0, r * 1.0), r * 0.36, r * 0.42, 0.15, PI - 0.15, 10), nc, maxf(1.5, lw * 0.7), true)
		c.draw_circle(fc + Vector2(0, r * 1.42), r * 0.08, nc)
	if crook and p.get("scar", false):  # stitched cheek scar
		var sc := Color("a03030")
		var a := fc + Vector2(-r * 0.7, -r * 0.0)
		var b := fc + Vector2(-r * 0.3, r * 0.55)
		var ls := PackedVector2Array([a, b])
		for k in 3:
			var mid := a.lerp(b, 0.25 + k * 0.25)
			ls.append(mid + Vector2(-r * 0.09, r * 0.06))
			ls.append(mid + Vector2(r * 0.09, -r * 0.06))
		c.draw_multiline(ls, sc, lw)
	if crook and p.get("tattoo", false):  # small star under the right eye
		var t := fc + Vector2(r * 0.5, r * 0.3)
		var tc := Color("2a3a8a")
		c.draw_multiline(PackedVector2Array([t + Vector2(0, -r * 0.11), t + Vector2(0, r * 0.11), t + Vector2(-r * 0.1, -r * 0.05), t + Vector2(r * 0.1, r * 0.05), t + Vector2(-r * 0.1, r * 0.05), t + Vector2(r * 0.1, -r * 0.05)]), tc, lw * 0.8)
	if p.hat:
		if crook:  # black beanie with a rolled cuff
			var dome := _ell(fc + Vector2(0, -r * 0.42), r * 0.95, r * 0.8, PI, TAU, 16)
			var bc := Color(str(p.get("hat_c", "222228"))).darkened(0.35)  # owner 2026-12-09: hats in different colours
			_poly(c, dome, bc)
			c.draw_rect(Rect2(fc + Vector2(-r * 0.98, -r * 0.52), Vector2(r * 1.96, r * 0.26)), bc.lightened(0.12))
			var rib := PackedVector2Array()
			for k in 9:
				var x := -r * 0.85 + k * r * 0.21
				rib.append(fc + Vector2(x, -r * 0.5))
				rib.append(fc + Vector2(x, -r * 0.28))
			c.draw_multiline(rib, Color("15151a"), maxf(1.0, r * 0.03))
		else:
			_draw_hat(c, fc, r, str(p.get("hat_t", "fedora")), Color(str(p.get("hat_c", "7a7a84"))), lw)

## Hat kinds (owner 2026-12-11): fedora, cap, beanie, cowboy, beret, sun hat.
func _draw_hat(c: CanvasItem, fc: Vector2, r: float, kind: String, hc: Color, lw: float) -> void:
	var edge := hc.darkened(0.45)
	match kind:
		"cap":
			var dome := _ell(fc + Vector2(0, -r * 0.5), r * 0.92, r * 0.72, PI, TAU, 16)
			_poly(c, dome, hc, edge, lw * 0.8)
			c.draw_circle(fc + Vector2(0, -r * 1.22), r * 0.06, edge)
			_poly(c, PackedVector2Array([fc + Vector2(r * 0.1, -r * 0.55), fc + Vector2(r * 1.25, -r * 0.48), fc + Vector2(r * 1.2, -r * 0.34), fc + Vector2(r * 0.1, -r * 0.4)]), hc.darkened(0.2), edge, lw * 0.8)
		"beanie":
			var dome2 := _ell(fc + Vector2(0, -r * 0.42), r * 0.95, r * 0.8, PI, TAU, 16)
			_poly(c, dome2, hc, edge, lw * 0.8)
			c.draw_rect(Rect2(fc + Vector2(-r * 0.98, -r * 0.52), Vector2(r * 1.96, r * 0.26)), hc.lightened(0.18))
			c.draw_circle(fc + Vector2(0, -r * 1.25), r * 0.14, hc.lightened(0.3))
		"cowboy":
			var crown := PackedVector2Array([fc + Vector2(-r * 0.62, -r * 0.66), fc + Vector2(-r * 0.58, -r * 1.25), fc + Vector2(-r * 0.25, -r * 1.32),
				fc + Vector2(0, -r * 1.14), fc + Vector2(r * 0.25, -r * 1.32), fc + Vector2(r * 0.58, -r * 1.25), fc + Vector2(r * 0.62, -r * 0.66)])
			_poly(c, crown, hc, edge, lw * 0.8)
			var brim := PackedVector2Array([fc + Vector2(-r * 1.6, -r * 0.92), fc + Vector2(-r * 1.0, -r * 0.74), fc + Vector2(0, -r * 0.7), fc + Vector2(r * 1.0, -r * 0.74),
				fc + Vector2(r * 1.6, -r * 0.92), fc + Vector2(r * 1.25, -r * 0.55), fc + Vector2(0, -r * 0.5), fc + Vector2(-r * 1.25, -r * 0.55)])
			_poly(c, brim, hc.lightened(0.08), edge, lw * 0.8)
		"beret":
			var b := _ell(fc + Vector2(r * 0.12, -r * 0.78), r * 1.05, r * 0.42, 0.0, TAU, 20)
			b.remove_at(b.size() - 1)
			_poly(c, b, hc, edge, lw * 0.8)
			c.draw_circle(fc + Vector2(r * 0.2, -r * 1.2), r * 0.06, edge)
		"sun":
			var dome3 := _ell(fc + Vector2(0, -r * 0.72), r * 0.7, r * 0.5, PI, TAU, 14)
			_poly(c, dome3, hc, edge, lw * 0.8)
			c.draw_rect(Rect2(fc + Vector2(-r * 0.7, -r * 0.9), Vector2(r * 1.4, r * 0.16)), hc.lightened(0.35).lerp(Color("e86aa8"), 0.4))
			var sb := _ell(fc + Vector2(0, -r * 0.7), r * 1.75, r * 0.24, 0.0, TAU, 24)
			sb.remove_at(sb.size() - 1)
			_poly(c, sb, hc.lightened(0.1), edge, lw * 0.8)
		_:  # fedora: a felt hat with a band
			var crown2 := PackedVector2Array([fc + Vector2(-r * 0.72, -r * 0.68), fc + Vector2(-r * 0.66, -r * 1.3), fc + Vector2(-r * 0.3, -r * 1.42),
				fc + Vector2(0, -r * 1.3), fc + Vector2(r * 0.3, -r * 1.42), fc + Vector2(r * 0.66, -r * 1.3), fc + Vector2(r * 0.72, -r * 0.68)])
			_poly(c, crown2, hc, edge, lw * 0.8)
			c.draw_rect(Rect2(fc + Vector2(-r * 0.71, -r * 0.88), Vector2(r * 1.42, r * 0.18)), hc.darkened(0.45))
			var brim2 := _ell(fc + Vector2(0, -r * 0.68), r * 1.3, r * 0.17, 0.0, TAU, 20)
			brim2.remove_at(brim2.size() - 1)
			_poly(c, brim2, hc.darkened(0.15), edge, lw * 0.8)

## Half-width of the head (in r) per face shape.
func _head_w(shape: String) -> float:
	match shape:
		"long": return 0.76
		"round": return 0.96
		"wide": return 1.0
		"square": return 0.92
		"heart": return 0.9
	return 0.88

## Head outline per face shape: oval, long, round, wide, square (flat jaw), heart (pointed chin).
func _head_pts(fc: Vector2, r: float, shape: String) -> PackedVector2Array:
	var w := _head_w(shape)
	var h := 1.02
	match shape:
		"long": h = 1.16
		"round": h = 0.96
		"wide": h = 0.92
		"square": h = 1.0
		"heart": h = 1.06
	var out := PackedVector2Array()
	var n := 36
	for k in n:
		var a := TAU * k / n
		var cs := cos(a)
		var sn := sin(a)
		var x := cs
		var y := sn
		if shape == "square":
			x = signf(cs) * pow(absf(cs), 0.62 if sn > 0.0 else 0.85)
			y = signf(sn) * pow(absf(sn), 0.62 if sn > 0.0 else 0.9)
		elif shape == "heart" and sn > 0.0:
			x *= lerpf(1.0, 0.5, sn * sn)
		out.append(fc + Vector2(x * w * r, y * h * r))
	return out

## The hair on top of the head: three cuts (side part, curls, fringe), strands and a shine.
func _draw_hair_top(c: CanvasItem, fc: Vector2, r: float, hair_c: Color, style: int, woman: bool, wx: float = 1.0) -> void:
	var pts := PackedVector2Array()
	var n := 24
	for k in n + 1:
		var a := lerpf(PI, TAU, float(k) / n)
		var rad := 1.0
		if style == 1:
			rad += 0.07 if k % 2 == 0 else 0.0
		elif style == 2 and not woman and k > 3 and k < n - 3:
			rad += 0.12 if k % 2 == 1 else 0.0
		pts.append(fc + Vector2(cos(a) * r * 0.97 * rad * wx, sin(a) * r * 1.12 * rad - r * 0.04))
	var fringe: Array
	match style:
		1:
			fringe = [[0.55, -0.5], [0.38, -0.62], [0.2, -0.5], [0.0, -0.62], [-0.2, -0.5], [-0.38, -0.62], [-0.58, -0.47]]
		2:
			fringe = [[0.62, -0.4], [0.3, -0.34], [0.0, -0.4], [-0.3, -0.34], [-0.62, -0.4]] if woman else [[0.6, -0.58], [0.3, -0.64], [0.0, -0.6], [-0.3, -0.66], [-0.6, -0.56]]
		_:
			fringe = [[0.52, -0.6], [0.12, -0.52], [-0.22, -0.7], [-0.6, -0.5]]
	var side_y := 0.25 if woman else 0.12
	pts.append(fc + Vector2(r * 0.88 * wx, r * side_y))
	pts.append(fc + Vector2(r * 0.8 * wx, -r * 0.3))
	for f in fringe:
		pts.append(fc + Vector2(f[0] * r * wx, f[1] * r))
	pts.append(fc + Vector2(-r * 0.8 * wx, -r * 0.3))
	pts.append(fc + Vector2(-r * 0.88 * wx, r * side_y))
	_poly(c, pts, hair_c, hair_c.darkened(0.4), maxf(1.0, r * 0.03))
	var st := PackedVector2Array()
	for f in fringe:
		var p0 := fc + Vector2(f[0] * r, f[1] * r)
		st.append(p0 + Vector2(0, -r * 0.04))
		st.append(fc + Vector2(f[0] * r * 0.45, -r * 1.02))
	c.draw_multiline(st, hair_c.darkened(0.3), maxf(1.0, r * 0.035))
	c.draw_arc(fc + Vector2(-r * 0.15, -r * 0.62), r * 0.42, PI * 1.2, PI * 1.65, 10, Color(hair_c.lightened(0.45), 0.55), r * 0.07)

## A weapon about 1.4u long, grip at `at`, pointing along rot (radians). Thick dark
## outlines and true shapes so the four read at card size (owner 2026-12-05: the bat
## looked like a light sabre). `hand` (skin colour) draws a fist over the grip. No blood.
func _draw_weapon(c: CanvasItem, at: Vector2, u: float, kind: String, rot: float, hand := Color(0, 0, 0, 0)) -> void:
	c.draw_set_transform(at, rot, Vector2.ONE)
	var ol := Color("111114")
	var w := maxf(1.5, u * 0.05)
	match kind:
		"knife":
			_poly(c, PackedVector2Array([Vector2(-u * 0.32, -u * 0.08), Vector2(u * 0.05, -u * 0.09), Vector2(u * 0.05, u * 0.09), Vector2(-u * 0.32, u * 0.08)]), Color("5a3418"), ol, w)
			_poly(c, PackedVector2Array([Vector2(u * 0.05, -u * 0.18), Vector2(u * 0.12, -u * 0.18), Vector2(u * 0.12, u * 0.18), Vector2(u * 0.05, u * 0.18)]), Color("8a9098"), ol, w)
			_poly(c, PackedVector2Array([Vector2(u * 0.12, -u * 0.12), Vector2(u * 0.85, -u * 0.12), Vector2(u * 1.15, u * 0.04), Vector2(u * 0.12, u * 0.1)]), Color("e4e9ef"), ol, w)
			c.draw_line(Vector2(u * 0.16, -u * 0.04), Vector2(u * 0.9, -u * 0.04), Color("9aa3ad"), maxf(1.0, w * 0.6))
		"bat":
			# Tapered wooden bat: thin taped handle, knob, fat rounded barrel.
			var bat := PackedVector2Array([Vector2(-u * 0.35, -u * 0.05), Vector2(u * 0.2, -u * 0.07), Vector2(u * 1.05, -u * 0.16)])
			bat.append_array(_ell(Vector2(u * 1.05, 0), u * 0.12, u * 0.16, -PI / 2.0, PI / 2.0, 8))
			bat.append_array(PackedVector2Array([Vector2(u * 0.2, u * 0.07), Vector2(-u * 0.35, u * 0.05)]))
			_poly(c, bat, Color("c8904e"), ol, w)
			c.draw_line(Vector2(u * 0.35, -u * 0.03), Vector2(u * 1.0, -u * 0.07), Color("a06a32"), maxf(1.0, w * 0.6))
			c.draw_line(Vector2(u * 0.4, u * 0.05), Vector2(u * 0.95, u * 0.08), Color("a06a32"), maxf(1.0, w * 0.6))
			c.draw_rect(Rect2(Vector2(-u * 0.3, -u * 0.06), Vector2(u * 0.3, u * 0.12)), Color("2a2a30"))
			c.draw_circle(Vector2(-u * 0.4, 0), u * 0.09, Color("8a5a2a"))
		"pistol":
			_poly(c, PackedVector2Array([Vector2(-u * 0.1, -u * 0.32), Vector2(u * 0.85, -u * 0.32), Vector2(u * 0.85, -u * 0.1), Vector2(-u * 0.1, -u * 0.1)]), Color("3a3e46"), ol, w)
			_poly(c, PackedVector2Array([Vector2(-u * 0.1, -u * 0.1), Vector2(u * 0.18, -u * 0.1), Vector2(u * 0.06, u * 0.36), Vector2(-u * 0.24, u * 0.36)]), Color("4a3a2c"), ol, w)
			c.draw_arc(Vector2(u * 0.28, -u * 0.06), u * 0.12, 0.0, PI, 8, ol, w)
			c.draw_line(Vector2(u * 0.05, -u * 0.27), Vector2(u * 0.75, -u * 0.27), Color("6a707a"), maxf(1.0, w * 0.6))
			c.draw_rect(Rect2(Vector2(u * 0.78, -u * 0.38), Vector2(u * 0.05, u * 0.06)), ol)
		"crowbar":
			var bar := PackedVector2Array([Vector2(-u * 0.42, u * 0.12), Vector2(-u * 0.32, 0), Vector2(u * 0.95, 0), Vector2(u * 1.08, -u * 0.06), Vector2(u * 1.14, -u * 0.22), Vector2(u * 1.06, -u * 0.36), Vector2(u * 0.94, -u * 0.38)])
			c.draw_polyline(bar, ol, u * 0.17, true)
			c.draw_polyline(bar, Color("c8262a"), u * 0.1, true)
			c.draw_line(Vector2(u * 0.94, -u * 0.38), Vector2(u * 0.86, -u * 0.34), Color("c8ccd2"), u * 0.1)
	if hand.a > 0.0:
		c.draw_circle(Vector2(-u * 0.12, 0), u * 0.17, hand)
		c.draw_arc(Vector2(-u * 0.12, 0), u * 0.17, 0, TAU, 16, hand.darkened(0.45), maxf(1.0, w * 0.7), true)
		c.draw_line(Vector2(-u * 0.12, -u * 0.17), Vector2(-u * 0.12, u * 0.17), hand.darkened(0.3), maxf(1.0, w * 0.5))
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_my_card(c: Control) -> void:
	if engine.people.is_empty():
		return
	_draw_card(c, Rect2(Vector2.ZERO, c.size), engine.people[engine.my_secret], true)
	c.draw_rect(Rect2(Vector2.ZERO, c.size), HomeKit.GOLD, false, 3.0)

## The Landing cover for the current skin (falls back to the drawn cards).
func _draw_home_logo(c: Control) -> void:
	var path := COVER_KILLER if _crook() else COVER_PERSON
	if not covers.has(path) and ResourceLoader.exists(path):
		covers[path] = load(path)
	var tex: Texture2D = covers.get(path)
	if tex:
		var ts := Vector2(tex.get_size())
		var k := minf(c.size.x / ts.x, c.size.y / ts.y)
		var ds := ts * k
		c.draw_texture_rect(tex, Rect2((c.size - ds) / 2.0, ds), false)
		return
	_draw_cards_logo(c)

## The carousel thread for the kit's cards (Records, Options, How to Play): fanned face cards.
func _menu_thread() -> Control:
	var h = GPMenu.Hand.new()
	h.g = self
	return h

func _make_badge() -> Control:
	badge = SkullBadge.new()
	badge.on = _crook()
	badge.toggled_skin.connect(_on_badge)
	return badge

func _on_badge() -> void:
	if home and home.has_method("_on_skin_pick"):
		home._on_skin_pick(0 if _crook() else 1)
		_sfx("tap")

func _draw_cards_logo(c: Control) -> void:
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
	var d: Dictionary = engine.to_dict()
	d["helped"] = helped
	SaveUtil.write(SAVE_PATH, d)

func _resume_text() -> String:
	var d = SaveUtil.read(SAVE_PATH)
	return "" if not d is Dictionary else tr("Questions asked: %d") % (d.get("asked", []) as Array).size()

func _load_saved_game() -> void:
	var d = SaveUtil.read(SAVE_PATH)
	if not d is Dictionary:
		_new_game()
		return
	engine.from_dict(d)
	helped = bool(d.get("helped", false))
	cpu_level = engine.level
	_begin()
	status = tr("Your turn: ask a question.")
	_update()

func _set_skin(name_: String) -> void:
	skin = name_
	if engine:
		engine.killer = _crook()
	_build_cats()
	if badge and is_instance_valid(badge):
		badge.on = _crook()
	for n in find_children("LogoArt", "Control", true, false):
		n.queue_redraw()
	if board:
		_update()

func _current_skin() -> String:
	return skin

func _sfx(n: String) -> void:
	if LIB_SOUNDS.has(n):
		SoundLib.play(self, LIB_SOUNDS[n], -4.0)
		return
	var s = get_node_or_null("/root/Sfx")
	if s:
		s.play(n)

func _music(style: String) -> void:
	var m = get_node_or_null("/root/Music")
	if m:
		m.play(style, self, 0, 1.5)
