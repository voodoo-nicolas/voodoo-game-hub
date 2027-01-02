extends Control

## Turned (3D): her notebook, open over the world. Left page: what to do now. Right page: what she has found out, the newest
## first. More double pages: the inventory (what she carries, wears, and the old man's list), the city (errands and finds), the map
## (turned2_map.gd). Nothing scrolls: what does not fit is on the next leaf (‹ › under the page, a swipe, the wheel, ← →).

const T = preload("res://scripts/games/turned2/turned2_tuning.gd")
const Text = preload("res://scripts/games/turned2/turned2_text.gd")
const SceneText = preload("res://scripts/games/turned2/turned2_scene_text.gd")
const Cards = preload("res://scripts/games/turned2/turned2_cards.gd")
const City = preload("res://scripts/games/turned2/turned2_city.gd")
const MapView = preload("res://scripts/games/turned2/turned2_map.gd")
const Clothes = preload("res://scripts/games/turned2/turned2_clothes.gd")
const Plate = preload("res://scripts/games/turned2/turned2_plate.gd")
const TSfx = preload("res://scripts/games/turned2/turned2_sfx.gd")

const PAGE := Color("d9c9a6")
const PAGE_EDGE := Color("a88f63")
const LEATHER := Color("2b1712")
const INK := Color("2a1c14")
const RED := Color("7c1d1a")
const PAGES := ["story", "things", "city", "map"]
## What can be used straight from the inventory: thing -> the word on its button.
const USES := {"garlic": "eat"}
## The plants of the old man's list, as the dialogue takes them off it (dose:<id>), in the order of the page.
const PLANTS := ["garlic", "aloe", "kalanchoe", "rosemary", "dandelion", "honeysuckle", "dragons_tongue", "morning_glory", "cactus", "lucia", "nightshade"]

var hud = null                        # turned2_hud.gd
var _left: Control
var _right: Control
var _turn := {}                       # page -> its "‹ 1 / 3 ›" row
var _held := Vector2.INF
var _close: Button
var _tabs := {}                       # "story", "things" (the inventory), "city" (errands and finds), "map" -> its button over the book
var _at := "story"                    # the double page that is open
var _map: Control
var _t := 0.0
var _pics: Array = []                 # the pictures of her things: a gamepad picks one of them
var _pick := -1
var _dir_was := Vector2.ZERO          # which way the stick was pushed, and how long until that counts again
var _dir_wait := 0.0
var _pad_was := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_left = _page()
	_right = _page()
	_close = Button.new()
	_close.flat = true
	_close.focus_mode = Control.FOCUS_NONE
	_close.text = "✕"
	_close.pressed.connect(_shut)
	for s in ["font_color", "font_hover_color", "font_pressed_color"]:
		_close.add_theme_color_override(s, Color("d9a860"))
	add_child(_close)
	_map = MapView.new()
	_map.hud = hud
	_map.visible = false
	add_child(_map)
	for id in PAGES:
		var t := Button.new()
		t.flat = true
		t.focus_mode = Control.FOCUS_NONE
		t.pressed.connect(show_page.bind(id))
		add_child(t)
		_tabs[id] = t
	resized.connect(_lay_out)

func _page() -> Control:
	var c := Control.new()
	c.clip_contents = true
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_meta("starts", [0.0])
	c.set_meta("at", 0)
	add_child(c)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.visible = false
	add_child(row)
	var parts: Array = []
	for g in ["‹", "", "›"]:
		var n: Control
		if g == "":
			n = Label.new()
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			n.add_theme_color_override("font_color", INK)
		else:
			n = Button.new()
			n.flat = true
			n.focus_mode = Control.FOCUS_NONE
			n.text = g
			for st in ["font_color", "font_hover_color", "font_pressed_color"]:
				n.add_theme_color_override(st, RED)
			n.add_theme_color_override("font_disabled_color", Color(INK, 0.25))
			n.pressed.connect(turn.bind(c, -1 if g == "‹" else 1))
		row.add_child(n)
		parts.append(n)
	_turn[c] = [row, parts]
	return c

## The next leaf (or the one before) of a page.
func turn(page: Control, by: int) -> void:
	var starts: Array = page.get_meta("starts")
	var at := clampi(int(page.get_meta("at")) + by, 0, starts.size() - 1)
	if at != int(page.get_meta("at")):
		page.set_meta("at", at)
		_show_leaf(page)

## One leaf on or back through the whole double page: the right side first, then the left one.
func leaf(by: int) -> void:
	for p in [_right, _left] if by > 0 else [_left, _right]:
		var at := int(p.get_meta("at"))
		if at + by >= 0 and at + by < (p.get_meta("starts") as Array).size():
			turn(p, by)
			return

# ---------------------------------------------------------------- a gamepad (the shared Pad hands its buttons on: turned2_hud.gd)

func button(id: String) -> void:
	match id:
		"b", "info", "pause": _shut()
		"map": hud.toggle_map()
		"lb": _next_tab(-1)
		"rb": _next_tab(1)
		"a":
			if on_map():
				_map.toggle()
			elif _pick >= 0 and _pick < _pics.size():
				(_pics[_pick] as BaseButton).pressed.emit()

func _next_tab(by: int) -> void:
	var there: Array = PAGES.filter(func(t): return t in ["story", "things"] or (has_city() if t == "city" else has_map()))
	show_page(there[posmod(there.find(_at) + by, there.size())])

## The sticks: over the map they move it and bring it nearer; in the pages left and right turn a leaf, up and down pick one of her things.
func _sticks(dt: float) -> void:
	var by_pad: bool = hud.hands() == "gamepad"
	if by_pad != _pad_was:
		_pad_was = by_pad
		queue_redraw()
	if not by_pad or hud.world == null or hud.world._card_open():
		return
	var v := Input.get_vector("tn_left", "tn_right", "tn_up", "tn_down")
	if on_map():
		_map.steer(v, hud.right_stick().y, dt)
		return
	var d := Vector2.ZERO
	if v.length() > 0.5:
		d = Vector2(signf(v.x), 0) if absf(v.x) >= absf(v.y) else Vector2(0, signf(v.y))
	_dir_wait -= dt
	if d == _dir_was and (d == Vector2.ZERO or _dir_wait > 0.0):
		return
	_dir_wait = 0.42 if d != _dir_was else 0.16
	_dir_was = d
	if d.x != 0.0:
		leaf(int(d.x))
	elif d.y != 0.0:
		if _pics.is_empty():
			turn(_left, int(d.y))
		else:
			_pick_at(clampi(_pick + int(d.y), 0, _pics.size() - 1))

## The gold frame goes round this picture, and the leaf it is on is turned up.
func _pick_at(i: int) -> void:
	_pick = i
	var row: Control = (_pics[i] as Control).get_parent()
	var starts: Array = _left.get_meta("starts")
	var on := 0
	for s in starts.size():
		if row.position.y >= starts[s] - 0.5:
			on = s
	turn(_left, on - int(_left.get_meta("at")))
	queue_redraw()

## Which entries stand on which leaf: whole ones only, none cut in the middle.
func _leaves(page: Control) -> void:
	var v: Control = page.get_child(0) if page.get_child_count() > 0 else null
	if v == null:
		return
	var tall := v.get_combined_minimum_size().y
	if v.size != Vector2(page.size.x, tall):
		v.size = Vector2(page.size.x, tall)              # (the words wrap again; the leaves follow on the next frame)
	var starts: Array = [0.0]
	for c in v.get_children():
		if c is ColorRect or c.position.y <= starts[-1]:
			continue
		if c.position.y + c.size.y > starts[-1] + page.size.y:
			starts.append(c.position.y)
	if starts == page.get_meta("starts") and page.get_meta("shown", false):
		return
	page.set_meta("shown", v.size.y > 1.0)
	page.set_meta("starts", starts)
	page.set_meta("at", clampi(int(page.get_meta("at")), 0, starts.size() - 1))
	_show_leaf(page)

func _show_leaf(page: Control) -> void:
	var starts: Array = page.get_meta("starts")
	var at := int(page.get_meta("at"))
	var v: Control = page.get_child(0)
	v.position.y = -starts[at]
	var until: float = starts[at + 1] if at + 1 < starts.size() else INF
	for c in v.get_children():
		c.modulate.a = 1.0 if c.position.y >= starts[at] and c.position.y < until else 0.0
	var parts: Array = _turn[page][1]
	_turn[page][0].visible = starts.size() > 1
	parts[0].disabled = at == 0
	parts[1].text = "%d / %d" % [at + 1, starts.size()]
	parts[2].disabled = at == starts.size() - 1
	queue_redraw()

func _shut() -> void:
	hud.close_menu()

func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton:
		return
	var page := _left if event.position.x < size.x * 0.5 else _right
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if event.pressed:
			turn(page, -1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
	elif event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_held = event.position
			if not _book().has_point(event.position):
				_shut()
		elif _held != Vector2.INF:                    # a swipe over a page turns it
			var d: float = event.position.x - _held.x
			page = _left if _held.x < size.x * 0.5 else _right
			_held = Vector2.INF
			if absf(d) > 60.0 * _k():
				turn(page, -1 if d > 0.0 else 1)

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if on_map():
		for a in [["ui_left", Vector2.LEFT], ["ui_right", Vector2.RIGHT], ["ui_up", Vector2.UP], ["ui_down", Vector2.DOWN]]:
			if event.is_action_pressed(a[0], true):
				_map.nudge(a[1])
				get_viewport().set_input_as_handled()
				return
		if event.is_action_pressed("ui_accept") or event.is_action_pressed("tn_a"):
			_map.toggle()
			get_viewport().set_input_as_handled()
		return
	for a in [["ui_left", -1], ["ui_right", 1], ["ui_page_up", -1], ["ui_page_down", 1]]:
		if event.is_action_pressed(a[0]):
			leaf(a[1])
			get_viewport().set_input_as_handled()
			return

## Turns to a double page: "story", "things", "city" or "map".
func show_page(id: String) -> void:
	if id == _at or (id == "city" and not has_city()) or (id == "map" and not has_map()):
		return
	_at = id
	_fill()
	_lay_out()
	for p in [_left, _right]:
		p.set_meta("at", 0)
		p.set_meta("shown", false)
	TSfx.play(self, "page", -6.0)

func has_city() -> bool:
	return hud.engine != null and not (hud.engine.quests.is_empty() and hud.engine.found.is_empty())

## There is a map once she has been out of doors.
func has_map() -> bool:
	return hud.engine != null and (hud.engine.has_flag("been_street") or hud.engine.path != "" or hud.engine.has_flag("bar_scene"))

func on_things() -> bool:
	return visible and _at == "things"

func on_map() -> bool:
	return visible and _at == "map"

func open(tab: String) -> void:
	visible = true
	_t = 0.0
	_at = "city" if tab == "city" and has_city() else ("map" if tab == "map" and has_map() else ("things" if tab == "things" else "story"))
	_fill()
	_lay_out()
	for p in [_left, _right]:
		p.set_meta("at", 0)
		p.set_meta("shown", false)

func close() -> void:
	visible = false

func _process(dt: float) -> void:
	if visible:
		_sticks(dt)
	if visible and not on_map():
		_leaves(_left)
		_leaves(_right)
	if visible and _t < 1.0:
		_t = minf(1.0, _t + dt * 4.0)
		modulate.a = smoothstep(0.0, 1.0, _t)

func _k() -> float:
	return hud._k()

func _book() -> Rect2:
	var w := minf(size.x * 0.88, size.y * 1.62)
	var h := size.y * 0.84
	return Rect2((size - Vector2(w, h)) * 0.5, Vector2(w, h))

func _lay_out() -> void:
	if not visible:
		return
	var b := _book()
	var k := _k()
	var pad := Vector2(40, 34) * k
	var half := Vector2(b.size.x * 0.5, b.size.y)
	_left.position = b.position + pad
	_left.size = half - pad * Vector2(1.85, 2.0)
	_right.position = b.position + Vector2(half.x, 0) + pad * Vector2(0.85, 1.0)
	_right.size = half - pad * Vector2(1.85, 2.0)
	_map.visible = on_map()
	_map.position = b.position + Vector2(10, 8) * k
	_map.size = b.size - Vector2(20, 16) * k
	if on_map():
		_map.open()
	for p in [_left, _right]:
		p.visible = not on_map()
		if on_map():
			_turn[p][0].visible = false
			continue
		if p.get_child_count() > 0:
			(p.get_child(0) as Control).custom_minimum_size.x = p.size.x
		var row: Control = _turn[p][0]
		var parts: Array = _turn[p][1]
		for n in parts:
			(n as Control).custom_minimum_size = Vector2(96.0, 48.0) * k
			(n as Control).add_theme_font_size_override("font_size", hud._fs(40 if n is Button else 18))
			(n as Control).add_theme_font_override("font", hud.body_font())
		var tall := row.get_combined_minimum_size().y
		row.size = Vector2(p.size.x, tall)
		row.position = Vector2(p.position.x, b.end.y - tall - 10.0 * k)
		p.size.y = row.position.y + 4.0 * k - p.position.y
	_close.add_theme_font_size_override("font_size", hud._fs(24))
	_close.size = Vector2(56, 56) * k
	_close.position = Vector2(minf(b.end.x + 4 * k, size.x - 60 * k), maxf(b.position.y - 30 * k, 6.0))
	# the pages of the notebook, over the book from the right: the open one bright, the others dim
	var x := b.end.x - 24 * k
	for id in ["map", "city", "things", "story"]:
		var t: Button = _tabs[id]
		t.visible = id in ["story", "things"] or has_city() and id == "city" or has_map() and id == "map"
		if not t.visible:
			continue
		t.text = tr(Text.UI["bag" if id == "things" else id])
		for s in ["font_color", "font_hover_color", "font_pressed_color"]:
			t.add_theme_color_override(s, Color("f0c478") if id == _at else Color("d9a860", 0.55))
		t.add_theme_font_override("font", hud.title_font())
		t.add_theme_font_size_override("font_size", hud._fs(20))
		t.size = Vector2.ZERO
		t.size = t.get_combined_minimum_size().max(Vector2(96, 48) * k)
		x -= t.size.x
		t.position = Vector2(x, maxf(b.position.y - 13 * k - t.size.y, 4.0))
		x -= 6 * k
	queue_redraw()

func _label(s: String, px: float, col: Color, font: Font) -> Label:
	var l := Label.new()
	l.text = s
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", hud._fs(px))
	l.add_theme_color_override("font_color", col)
	return l

func _list(in_: Control) -> VBoxContainer:
	for c in in_.get_children():
		if c is VBoxContainer:
			in_.remove_child(c)
			c.queue_free()
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", int(14 * _k()))
	in_.add_child(v)
	return v

func _fill() -> void:
	var e = hud.engine
	var head: Font = hud.title_font()
	var body: Font = hud.body_font()
	_pics.clear()
	_pick = -1
	if _at == "map":
		return
	if _at == "city":
		_fill_city(e, head, body)
		return
	if _at == "things":
		_fill_things(e, head, body)
		return
	var l := _list(_left)
	l.add_child(_label(tr(Text.UI["missions"]), 25, RED, head))
	l.add_child(_label(tr(Text.MISSIONS.get(e.mission, Text.UI["no_mission"])), 23, INK, body))
	var r := _list(_right)
	r.add_child(_label(tr(Text.UI["journal"]), 25, RED, head))
	if e.journal.is_empty():
		r.add_child(_label(tr(Text.UI["journal_empty"]), 20, Color(INK, 0.7), body))
	for i in range(e.journal.size() - 1, -1, -1):
		var newest: bool = i == e.journal.size() - 1
		r.add_child(_label(tr(entry(str(e.journal[i]))), 20, INK if newest else Color(INK, 0.86), body))
		if i > 0:
			var line := ColorRect.new()
			line.color = Color(INK, 0.16)
			line.custom_minimum_size.y = maxf(1.0, _k())
			r.add_child(line)

## The inventory: on the left what she carries, on the right what she wears and how far the old man's list has got.
func _fill_things(e, head: Font, body: Font) -> void:
	var l := _list(_left)
	l.add_child(_label(tr(Text.UI["items"]), 25, RED, head))
	if e.items.is_empty():
		l.add_child(_label(tr(Text.UI["items_empty"]), 20, Color(INK, 0.7), body))
	var order: Array = e.items.filter(func(i): return USES.has(i)) + e.items.filter(func(i): return not USES.has(i))      # what can be used stands first
	for id in order:
		_item(l, str(id), e, body)
	var r := _list(_right)
	r.add_child(_label(tr(Text.UI["wearing"]), 25, RED, head))
	r.add_child(_label(tr(Clothes.name_of(e)), 20, INK, body))
	if e.has_item("list"):
		var gap := Control.new()
		gap.custom_minimum_size.y = 6 * _k()
		r.add_child(gap)
		r.add_child(_label(tr(Text.UI["old_list"]), 25, RED, head))
		var names: PackedStringArray = tr(SceneText.CARDS["list"]["text"]).split("\n")
		var two := GridContainer.new()
		two.columns = 2
		two.add_theme_constant_override("h_separation", int(14 * _k()))
		two.add_theme_constant_override("v_separation", int(7 * _k()))
		for i in mini(names.size(), PLANTS.size()):
			var had: bool = PLANTS[i] in e.ingredients
			two.add_child(_label(("✓  " if had else "○  ") + names[i], 19, Color(INK, 0.55) if had else INK, body))
		r.add_child(two)

## The city: on the left who has asked her for what, on the right what she has found lying about.
func _fill_city(e, head: Font, body: Font) -> void:
	var l := _list(_left)
	l.add_child(_label(tr(Text.UI["errands"]), 25, RED, head))
	if e.quests.is_empty():
		l.add_child(_label(tr(Text.UI["errands_none"]), 20, Color(INK, 0.7), body))
	for over in [false, true]:                                  # what is still to be done stands first
		for id in Text.QUESTS:
			var at: String = e.quest(id)
			if at == "" or e.quest_done(id) != over:
				continue
			l.add_child(_label(("✓  " if over else "") + tr(Text.QUESTS[id]), 21, Color(INK, 0.62) if over else INK, head))
			l.add_child(_label(tr(Text.ERRANDS.get(id + ":" + at, "")), 18, Color(INK, 0.62 if over else 0.9), body))
			if not over and hud.world != null and hud.world.act2 != null:
				for q in hud.world.act2.city.hours_of(id + ":" + at):          # when they are at their place today
					l.add_child(_label("%s: %s - %s" % [tr(str(Text.SPEAKERS.get(q[0], ""))), clock(q[1]), clock(q[2])], 17, RED, body))
	var r := _list(_right)
	r.add_child(_label(tr(Text.UI["found"]), 25, RED, head))
	for q in [["flower", "flowers", Text.PRESSED], ["cutting", "cuttings", Text.CUTTINGS], ["cat", "cats", {}],
			["page", "pages", Text.PAGES], ["moth", "moths", Text.MOTHS], ["soldier", "soldiers", Text.SOLDIERS]]:
		var most: int = City.total(q[0])
		r.add_child(_label("%s  %d / %d" % [tr(Text.UI[q[1]]), e.found_of(q[0]), most], 21, INK, head))
		for i in range(e.found.size() - 1, -1, -1):
			var it: Dictionary = q[2].get(str(e.found[i]).get_slice(":", 1), {}) if str(e.found[i]).begins_with(q[0] + ":") else {}
			if not it.is_empty():
				r.add_child(_label("%s. %s" % [tr(str(it.name)), tr(str(it.text))], 18, Color(INK, 0.86), body))
	var taken: Array = ["tower", "barge", "church"].filter(func(p): return e.has_flag("plate_" + p)) if e.quest_done("plates") else []
	if e.has_flag("portrait") and e.quest_done("plates"):
		taken.append("portrait")
	if not taken.is_empty():                                    # what the photographer gave her
		r.add_child(_label(tr(Text.UI["plates"]), 21, INK, head))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", int(10 * _k()))
		for p in taken:
			var t := TextureRect.new()
			t.texture = Plate.picture(p)
			t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			t.custom_minimum_size = Vector2(72 if p == "portrait" else 122, 92) * _k()
			t.modulate = Plate.SEPIA
			row.add_child(t)
		r.add_child(row)

static func clock(h: float) -> String:
	var m := roundi(h * 60.0) % 1440
	return "%d:%02d" % [m / 60, m % 60]

func _item(l: VBoxContainer, id: String, e, body: Font) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(12 * _k()))
	l.add_child(row)
	var card_id := Cards.for_item(id, e)
	if card_id != "":
		var tex := Cards.art(str(Cards.card(card_id).get("art", "")))
		if tex != null:
			var b := TextureButton.new()              # the picture opens the thing itself, close up
			b.texture_normal = tex
			b.ignore_texture_size = true
			b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_COVERED
			b.custom_minimum_size = Vector2(104, 104) * _k()
			b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			b.focus_mode = Control.FOCUS_NONE
			b.tooltip_text = tr(SceneText.UI["items_look"])
			b.pressed.connect(hud.card_requested.emit.bind(card_id))
			row.add_child(b)
			_pics.append(b)
	else:
		row.add_child(_drawn(id))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	v.add_child(_label(tr(str(Text.ITEMS.get(id, {}).get("name", id))), 21, INK, hud.title_font()))
	v.add_child(_label(tr(item_desc(id, e)), 18, Color(INK, 0.86), body))
	if USES.has(id):
		var u := Button.new()
		u.text = tr(Text.UI[USES[id]])
		u.focus_mode = Control.FOCUS_NONE
		u.custom_minimum_size = Vector2(104, 54) * _k()
		u.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		u.add_theme_font_override("font", hud.title_font())
		u.add_theme_font_size_override("font_size", hud._fs(20))
		for s in ["font_color", "font_hover_color", "font_pressed_color"]:
			u.add_theme_color_override(s, PAGE)
		for s in ["normal", "hover", "pressed"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = RED if s == "normal" else RED.lightened(0.15)
			sb.set_corner_radius_all(int(4 * _k()))
			sb.set_content_margin_all(8 * _k())
			u.add_theme_stylebox_override(s, sb)
		u.pressed.connect(hud.item_used.emit.bind(id))
		row.add_child(u)
		_pics.append(u)

## A thing nobody has painted: a few strokes of ink on a square of paper.
func _drawn(id: String) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(104, 104) * _k()
	c.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(_ink.bind(c, id))
	return c

func _ink(c: Control, id: String) -> void:
	var s: float = c.custom_minimum_size.x
	c.draw_rect(Rect2(0, 0, s, s), PAGE.darkened(0.12))
	c.draw_rect(Rect2(0, 0, s, s), Color(INK, 0.5), false, 1.5 * _k())
	var at := func(x: float, y: float) -> Vector2: return Vector2(x, y) * s
	var w := 2.2 * _k()
	match id:
		"garlic":
			for q in [[0.30, 0.60], [0.50, 0.46], [0.69, 0.62]]:
				var bulb := PackedVector2Array()
				for i in 25:
					var t := TAU * i / 24.0
					var r: float = 0.15 * (1.0 + 0.55 * pow(maxf(0.0, -sin(t)), 5.0))
					bulb.append(at.call(q[0] + cos(t) * r * 0.82, q[1] + sin(t) * r))
				c.draw_colored_polygon(bulb, Color("efe6d2"))
				c.draw_polyline(bulb, INK, w)
				for x in [-0.05, 0.05]:
					c.draw_polyline(PackedVector2Array([at.call(q[0], q[1] - 0.19), at.call(q[0] + x, q[1] - 0.02), at.call(q[0] + x * 0.7, q[1] + 0.13)]), Color(INK, 0.5), w * 0.6)
		"aloe":
			c.draw_colored_polygon(PackedVector2Array([at.call(0.24, 0.84), at.call(0.40, 0.42), at.call(0.74, 0.14), at.call(0.60, 0.56), at.call(0.38, 0.88)]), Color("6f8a6a"))
			c.draw_polyline(PackedVector2Array([at.call(0.24, 0.84), at.call(0.40, 0.42), at.call(0.74, 0.14), at.call(0.60, 0.56), at.call(0.38, 0.88), at.call(0.24, 0.84)]), INK, w)
		"watch_new", "watch_cloth":
			if id == "watch_cloth":
				c.draw_colored_polygon(PackedVector2Array([at.call(0.10, 0.52), at.call(0.34, 0.14), at.call(0.88, 0.30), at.call(0.80, 0.84), at.call(0.24, 0.88)]), Color("e7dcc4"))
			c.draw_circle(at.call(0.5, 0.56), 0.24 * s, Color("c9ccd0"))
			c.draw_arc(at.call(0.5, 0.56), 0.24 * s, 0.0, TAU, 32, INK, w)
			c.draw_arc(at.call(0.5, 0.26), 0.055 * s, 0.0, TAU, 16, INK, w)
			c.draw_line(at.call(0.5, 0.56), at.call(0.5, 0.40), INK, w)
			c.draw_line(at.call(0.5, 0.56), at.call(0.60, 0.62), INK, w)
			if id == "watch_cloth":
				c.draw_polyline(PackedVector2Array([at.call(0.38, 0.40), at.call(0.50, 0.53), at.call(0.46, 0.62), at.call(0.60, 0.74)]), Color(INK, 0.6), w * 0.6)
		_:
			var q := str(Text.ITEMS.get(id, {}).get("name", id)).left(1)
			c.draw_string(hud.title_font(), Vector2(0, s * 0.68), q, HORIZONTAL_ALIGNMENT_CENTER, s, int(s * 0.5), Color(INK, 0.7))

## An item's description (English): the first variant whose flag is set, else the plain one.
static func item_desc(id: String, e) -> String:
	var it: Dictionary = Text.ITEMS.get(id, {})
	for v in (it.get("variants", []) as Array):
		if e != null and e.has_flag(str(v[0])):
			return str(v[1])
	return str(it.get("desc", id))

static func entry(id: String) -> String:
	if Text.CLUES.has(id):
		return Text.CLUES[id]["journal"]
	return Text.JOURNAL.get(id, id)

func _draw() -> void:
	var k := _k()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.015, 0.012, 0.012, 0.80))
	var b := _book()
	for i in 5:
		draw_rect(b.grow((16 + i * 5) * k), Color(0, 0, 0, 0.12))
	draw_rect(b.grow(13 * k), LEATHER)
	draw_rect(b.grow(9 * k), Color("d9a860", 0.55), false, 1.5 * k)
	for i in 4:                                       # the leaves under the open ones
		draw_rect(b.grow_individual((6 - i * 2) * k, 0, (6 - i * 2) * k, (6 - i * 2) * k), PAGE_EDGE.lerp(PAGE, i * 0.25))
	var mid := b.get_center().x
	var g := PAGE.darkened(0.42 if _at != "map" else 0.16)        # (a map is drawn over the fold: it must stay readable)
	var e := PAGE.darkened(0.10)
	for s in [-1.0, 1.0]:
		var out := b.position.x if s < 0 else b.end.x
		var near: float = mid + s * b.size.x * 0.075
		draw_polygon(PackedVector2Array([Vector2(near, b.position.y), Vector2(out, b.position.y), Vector2(out, b.end.y), Vector2(near, b.end.y)]), PackedColorArray([PAGE, e, e.darkened(0.06), PAGE.darkened(0.03)]))
		draw_polygon(PackedVector2Array([Vector2(mid, b.position.y), Vector2(near, b.position.y), Vector2(near, b.end.y), Vector2(mid, b.end.y)]), PackedColorArray([g, PAGE, PAGE.darkened(0.03), g]))
	var r := RandomNumberGenerator.new()              # foxing: old brown specks
	r.seed = 7
	for i in 26:
		var p := b.position + Vector2(r.randf(), r.randf()) * b.size
		draw_rect(Rect2(p, Vector2.ONE * r.randf_range(1.0, 3.0) * k), Color(0.35, 0.22, 0.10, r.randf_range(0.10, 0.28)))
	if hud.hands() != "gamepad":
		return
	if _pick >= 0 and _pick < _pics.size() and is_instance_valid(_pics[_pick]) and (_pics[_pick] as Control).get_parent().modulate.a > 0.5:
		var f: Rect2 = get_global_transform().affine_inverse() * (_pics[_pick] as Control).get_global_rect()
		draw_rect(f.grow(5 * k), RED, false, 2.5 * k)
	var s := tr(Text.UI["pad_map" if on_map() else ("pad_book_item" if _pick >= 0 else "pad_book")])       # what the buttons do, under the book
	var fs: int = hud._fs(17)
	draw_string(hud.body_font(), Vector2(0, minf(b.end.y + 40 * k, size.y - 8 * k)), s, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, Color("d9a860", 0.9))
