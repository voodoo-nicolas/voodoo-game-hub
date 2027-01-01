extends RefCounted

## Chess 3D's set picker and shop (the SETS card), and the facts behind it. The RULE of who may use a set is
## chess_3d_sets.gd (`open_by`); this file gathers the facts it asks for and keeps the answer:
##   - bought sets and owned games: the hub's Store, asked the pack-safe way (an app without those calls = nothing
##     bought; the card then says where buying works). "Installed" is never "owned": only the store's word counts;
##   - badges of our other games: the stats file the hub keeps for each game (they travel with the account);
##   - the day of the year, for season sets.
## What is open goes into Chess 3D's own cloud save with its source (chess_3d_progress.gd `unlock_set`). A badge
## stays for good. A purchase, an owned game and a season are asked again whenever the store has answered from
## the server in this run: a refund closes the set again; offline, the last answer holds.
## Never locked behind a set: rules, computer levels, take-backs (owner's work order).

const Sets = preload("res://scripts/games/chess_3d/chess_3d_sets.gd")
const Signs = preload("res://scripts/games/chess_3d/chess_3d_signs.gd")
const Figure = preload("res://scripts/games/chess_3d/chess_3d_figure.gd")
const Shelf = preload("res://scripts/games/chess_3d/chess_3d_shelf.gd")
const HomeKit = preload("res://scripts/games/chess_3d/home_kit.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
const SoundLib = preload("res://scripts/games/chess_3d/sound_lib.gd")

## A test's facts (tools/test_chess_3d.gd): used instead of the real ones when not empty.
static var facts_test: Dictionary = {}

var g                              # the game screen
var body: VBoxContainer
var page := ""                     # the set the card shows
var _note := ""
var _swipe_from := 0.0

func _init(screen) -> void:
	g = screen

func t(text: String) -> String:
	return g.tr(text)

func _store() -> Node:
	return g.get_node_or_null("/root/Store")

## Has the store answered from the server in this run? Only then may a purchase that is gone close a set.
func fresh() -> bool:
	if not facts_test.is_empty():
		return bool(facts_test.get("fresh", true))
	var s := _store()
	return s != null and s.has_method("items_fresh") and bool(s.items_fresh())

func facts() -> Dictionary:
	if not facts_test.is_empty():
		return facts_test
	var f := {"items": {}, "games": {}, "flags": {}, "live": {}, "day": ""}
	var d := Time.get_date_dict_from_system()
	f.day = "%02d-%02d" % [int(d.month), int(d.day)]
	var s := _store()
	var cat: Node = g.get_node_or_null("/root/Catalog")
	for m in Sets.all():
		if s != null and s.has_method("owns_item") and bool(s.owns_item(Sets.sku(m))):
			f.items[Sets.sku(m)] = true
		for e in Sets.entries(m):
			var game := str(e.get("game", ""))
			if game == "":
				continue
			if cat != null and cat.has_method("get_game"):
				var entry = cat.get_game(game)
				if entry is Dictionary and not entry.is_empty() and str(entry.get("category", "")) != "dev":
					f.live[game] = true
			if str(e.type) == "ownsGame" and s != null and s.has_method("owns_game") and bool(s.owns_game(game)):
				f.games[game] = true
			if str(e.type) == "achievement":
				var stats = SaveUtil.read("user://stats_%s.json" % game)
				if stats is Dictionary and stats.get("_ach") is Dictionary and (stats._ach as Dictionary).has(str(e.get("flag", ""))):
					f.flags["%s/%s" % [game, str(e.flag)]] = true
	return f

## May the player play with this set now?
func usable(id: String) -> bool:
	var m := Sets.manifest(id)
	return not m.is_empty() and (Sets.is_free(m) or not g.progress.set_record(id).is_empty())

## Brings the kept unlocks in step with the facts. Returns the ids newly opened (a toast names each).
func sync(toast: bool = true) -> Array:
	var f := facts()
	var opened: Array = []
	for m in Sets.all():
		var id := str(m.id)
		if Sets.is_free(m):
			continue
		var how := Sets.open_by(m, f)
		var kept: Dictionary = g.progress.set_record(id)
		if how != "":
			if kept.is_empty():
				g.progress.unlock_set(id, how)
				opened.append(id)
			elif str(kept.get("how", "")) != how and Sets.FOR_GOOD.has(how):
				g.progress.lock_set(id)               # now also earned: that one stays for good
				g.progress.unlock_set(id, how)
		elif not kept.is_empty() and not Sets.FOR_GOOD.has(str(kept.get("how", ""))) and (fresh() or str(kept.get("how", "")) == "season"):
			g.progress.lock_set(id)                   # refunded, or the season is over
	if not usable(g.progress.set_id()):
		g.progress.use_set(Sets.BASIC)
		g.apply_set()
	if toast:
		for id in opened:
			g.home.help_toast(t("You unlocked the %s chess set!") % Sets.text(Sets.manifest(id)), 4.0)
			g._sfx("record")
	return opened

# ---------- the card ----------

func open() -> void:
	sync()
	var parts: Array = g.home.card(t("Sets"))
	body = parts[1]
	page = g.progress.set_id() if Sets.has(g.progress.set_id()) else Sets.BASIC
	_note = ""
	var s := _store()
	if s != null and s.has_method("want_prices"):
		s.want_prices(Sets.all().map(func(m): return Sets.sku(m)))
		if not s.changed.is_connected(_on_store):
			s.changed.connect(_on_store)
	_fill()
	g.home.show_card(parts[0])

## The store has news (a price, a purchase checked, a refund).
func _on_store() -> void:
	if body != null and is_instance_valid(body) and body.is_inside_tree():
		sync()
		_fill()

func _game_title(id: String) -> String:
	var cat: Node = g.get_node_or_null("/root/Catalog")
	if cat != null and cat.has_method("get_game"):
		var entry = cat.get_game(id)
		if entry is Dictionary and not entry.is_empty():
			var es := str(entry.get("title_es", ""))
			return es if es != "" and TranslationServer.get_locale().begins_with("es") else str(entry.get("title", id))
	return id.capitalize()

func _price(m: Dictionary) -> String:
	var s := _store()
	var p := str(s.item_price(Sets.sku(m))) if s != null and s.has_method("item_price") else ""
	return p

func _can_buy() -> bool:
	var s := _store()
	return s != null and s.has_method("buy_item") and s.has_method("can_buy") and bool(s.can_buy())

## One line for one way to get the set: [text, met].
func way_text(e: Dictionary, m: Dictionary, f: Dictionary, open_set: bool) -> Array:
	var ok := Sets.met(e, m, f)
	match str(e.type):
		"free":
			return [t("Free"), true]
		"purchase":
			var p := _price(m)
			var line: String = t("Buy it: %s") % p if p != "" else t("Buy it in the Google Play version")
			if open_set and not ok and p != "":            # opened another way: the price is struck out
				line = t("Buy it: %s") % ("[s]%s[/s]" % p)
			return [line, ok]
		"ownsGame":
			if not Sets.linked_live(e, f) and not ok:
				return [t("%s, coming soon") % _game_title(str(e.game)), false]
			return [t("Free if you own %s") % _game_title(str(e.game)), ok]
		"achievement":
			if not Sets.linked_live(e, f) and not ok:
				return [t("%s, coming soon") % _game_title(str(e.game)), false]
			var how := Sets.text(e, "text")
			return [how if how != "" else t("Beat %s to unlock it") % _game_title(str(e.game)), ok]
		"season":
			return [t("Free to play from %s to %s") % [_day(str(e.get("from", ""))), _day(str(e.get("to", "")))], ok]
	return ["", false]

func _day(mmdd: String) -> String:
	if mmdd.length() != 5:
		return mmdd
	const MONTHS := ["%d January", "%d February", "%d March", "%d April", "%d May", "%d June", "%d July", "%d August", "%d September",
		"%d October", "%d November", "%d December"]
	return t(MONTHS[clampi(int(mmdd.substr(0, 2)) - 1, 0, 11)]) % int(mmdd.substr(3, 2))

## The card shows ONE set at a time (its picture, its name, how to get it, what to do with it); the arrows and a
## swipe on the picture turn to the next. A list of all of them scrolled and showed no figure.
func show_set(id: String) -> void:
	if not Sets.has(id) or body == null or not is_instance_valid(body):
		return
	page = id
	_note = ""
	_fill()

func _step(by: int) -> void:
	var ids: Array = Sets.all().map(func(m): return str(m.id))
	show_set(str(ids[posmod(ids.find(page) + by, ids.size())]))

func _fill() -> void:
	for c in body.get_children():
		c.queue_free()
	if not Sets.has(page):
		page = Sets.BASIC
	var f := facts()
	var m := Sets.manifest(page)
	var wide: bool = g.size.x > g.size.y
	var pic := _picture(m, wide)
	var words := _set_block(m, f)
	if wide:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 36)
		pic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# A sideways window is short: the buttons stand under the picture, so the words beside it (name, text, ways to
		# get it, the code box) fit without scrolling and no action is ever below the edge.
		var acts := words.get_node_or_null("actions")
		if acts != null:
			words.remove_child(acts)
			pic.add_child(acts)
		row.add_child(pic)
		row.add_child(words)
		body.add_child(row)
	else:
		body.add_child(pic)
		body.add_child(words)
	_fit_in = 4                    # once the card is laid out (wrapped lines need their width first: 2 frames measured
	                               # them too tall), the picture gives up what the page is too tall by
	var tree: SceneTree = g.get_tree()
	if tree != null and not tree.process_frame.is_connected(_fit_tick):
		tree.process_frame.connect(_fit_tick)

var _fit_in := 0

func _fit_tick() -> void:
	_fit_in -= 1
	if _fit_in > 0:
		return
	var tree: SceneTree = g.get_tree() if is_instance_valid(g) else null
	if tree != null and tree.process_frame.is_connected(_fit_tick):
		tree.process_frame.disconnect(_fit_tick)
	_fit_page()

## ONE step, never a loop (see _picture): how much taller the page is than the card shows comes off the picture,
## so a page with a long text or big letters (text size 1.4, a sideways phone) needs no scrolling where that is enough.
func _fit_page() -> void:
	if body == null or not is_instance_valid(body) or not body.is_inside_tree():
		return
	var pic := body.find_child("picture", true, false) as Control
	var sc: Node = body.get_parent()
	var inner: Control = body
	while sc != null and not (sc is ScrollContainer):
		inner = sc as Control
		sc = sc.get_parent()
	if pic == null or sc == null or inner == null or (sc as Control).size.y < 80.0:
		return
	var over: float = inner.get_combined_minimum_size().y - (sc as Control).size.y
	var col := pic.get_parent() as Control
	if col is HBoxContainer:       # the wide layout: < picture >, inside the picture's column
		col = col.get_parent() as Control
	if col != null and col.get_parent() is HBoxContainer:       # side by side: only down to the words' height
		for other in col.get_parent().get_children():
			if other != col and other is Control and not other.is_queued_for_deletion():
				over = minf(over, col.get_combined_minimum_size().y - (other as Control).get_combined_minimum_size().y)
	if over > 0.5:
		pic.custom_minimum_size.y = maxf(120.0, pic.custom_minimum_size.y - over - 2.0)

## The set's picture (its six figures, light army over dark) with the arrows under it (sideways: beside it).
func _picture(m: Dictionary, wide: bool) -> Control:
	var id := str(m.id)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	var room: float = body.size.x if body != null and body.size.x > 200.0 else g.size.x - 64.0
	var w: float = (room - 36.0) * 0.5 - 2.0 * 100.0 if wide else minf(room, 640.0)  # wide: half the row, an arrow each side
	var path := Sets.preview(m)
	var frame: Control
	if path != "":
		var tr := TextureRect.new()
		tr.texture = load(path)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		# The height is worked out ONCE from the width the picture is about to get. It must never follow the real width
		# (EXPAND_FIT_HEIGHT_PROPORTIONAL, or a `resized` handler): in this scrolling card the scrollbar coming and going
		# changes that width by 8, the height follows, the scrollbar goes again... and Godot crashed (1280 x 1280 window).
		var t: Texture2D = tr.texture
		var h := w * 0.5 if t == null or t.get_width() <= 0 else w * t.get_height() / float(t.get_width())
		tr.custom_minimum_size.y = roundf(minf(h, g.size.y * 0.5))
		frame = tr
	else:                                   # a set without a picture: a corner of its board
		frame = Control.new()
		frame.custom_minimum_size = Vector2(0, minf(w * 0.5, 220.0))
		frame.draw.connect(_draw_swatch.bind(frame, id))
	frame.name = "picture"
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	frame.gui_input.connect(_on_swipe)
	var all: Array = Sets.all()
	if all.size() <= 1:
		col.add_child(frame)
		return col
	var dots := Control.new()
	dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dots.draw.connect(_draw_dots.bind(dots, all.map(func(x): return str(x.id)).find(id), all.size()))
	if wide:                       # < picture > and the dots under it: a row of arrows under the picture costs height
		var flank := HBoxContainer.new()
		flank.add_theme_constant_override("separation", 4)
		flank.add_child(_arrow("prev", -1, 96))
		frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		flank.add_child(frame)
		flank.add_child(_arrow("next", 1, 96))
		col.add_child(flank)
		dots.custom_minimum_size = Vector2(30.0 * all.size(), 26)
		dots.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(dots)
	else:
		col.add_child(frame)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(_arrow("prev", -1))
		dots.custom_minimum_size = Vector2(30.0 * all.size(), 72)
		row.add_child(dots)
		row.add_child(_arrow("next", 1))
		col.add_child(row)
	return col

## A page arrow: a drawn gold chevron (the font's ‹ › are hairlines), on a button big enough for a thumb.
func _arrow(arrow_name: String, by: int, wide_px: float = 132.0) -> Button:
	var b := Shelf.word_button("", HomeKit.BUTTON, 28, 84)
	b.name = arrow_name
	b.custom_minimum_size.x = wide_px
	b.pressed.connect(_step.bind(by))
	b.draw.connect(_draw_arrow.bind(b, by))
	return b

func _draw_arrow(b: Button, by: int) -> void:
	var c := b.size * 0.5
	var w := 15.0 * by
	for side in [-1.0, 1.0]:       # two strokes meeting at the tip
		b.draw_line(c + Vector2(w, 0), c + Vector2(-w, 26.0 * side), HomeKit.GOLD, 7.0, true)
	b.draw_rect(Rect2(c + Vector2(w, 0) - Vector2(3.5, 3.5), Vector2(7, 7)), HomeKit.GOLD)

func _draw_dots(dots: Control, at: int, count: int) -> void:
	for i in count:
		var c := Vector2(15.0 + 30.0 * i, dots.size.y * 0.5)
		var r := 8.0 if i == at else 5.0
		dots.draw_rect(Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), HomeKit.GOLD if i == at else Color(1, 1, 1, 0.3))

## A swipe across the picture turns to the next set (phones send the mouse too: only the mouse is read).
func _on_swipe(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_swipe_from = e.position.x
		elif absf(e.position.x - _swipe_from) > 48.0:
			_step(1 if e.position.x < _swipe_from else -1)

## The set's words: its name, what it is, every way to get it, and what the player can do with it now.
func _set_block(m: Dictionary, f: Dictionary) -> Control:
	var id := str(m.id)
	var open_set := usable(id)
	var in_use: bool = g.progress.set_id() == id or (id == Sets.BASIC and not Sets.has(g.progress.set_id()))
	var box := VBoxContainer.new()
	box.name = "set_" + id
	box.add_theme_constant_override("separation", 6)
	box.add_child(HomeKit.label(Sets.text(m) + ("  ✓" if in_use else ""), 38, HomeKit.GOLD if in_use else HomeKit.WHITE, true))
	var about := Sets.text(m, "about")
	if about != "":
		box.add_child(HomeKit.label(about, 22, HomeKit.DIM, true))
	if g.view_2d:
		box.add_child(HomeKit.label(t("Sets show on the 3D board (Options > Board view)."), 21, HomeKit.GOLD, true))
	if not Sets.is_free(m):
		if not open_set:               # without this lead a line about a game that is not out yet reads as news
			box.add_child(HomeKit.label(t("Locked. Ways to get it:"), 23, HomeKit.GOLD, true))
		for e in Sets.entries(m):
			var w: Array = way_text(e, m, f, open_set)
			if str(w[0]) == "":
				continue
			var line := RichTextLabel.new()
			line.bbcode_enabled = true
			line.fit_content = true
			line.scroll_active = false
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			line.add_theme_font_size_override("normal_font_size", 23)
			line.add_theme_color_override("default_color", HomeKit.GO.lerp(Color.WHITE, 0.35) if w[1] else Color(0.86, 0.86, 0.92))
			line.text = ("✓ " if w[1] else "· ") + str(w[0])
			box.add_child(line)
	if _note != "":
		box.add_child(HomeKit.label(_note, 22, HomeKit.GOLD, true))
	var row := HBoxContainer.new()
	row.name = "actions"
	row.add_theme_constant_override("separation", 10)
	if open_set:
		var use := Shelf.word_button(t("✓ In use") if in_use else t("Use"), HomeKit.GO if not in_use else HomeKit.BUTTON, 28, 72)
		use.name = "use_" + id
		use.disabled = in_use
		use.pressed.connect(_use.bind(id))
		row.add_child(use)
	else:
		if Sets.entries(m).any(func(e): return str(e.type) == "purchase"):
			var p := _price(m)
			var buy := Shelf.word_button((t("Buy") + " " + p).strip_edges(), HomeKit.GO, 28, 72)
			buy.name = "buy_" + id
			buy.pressed.connect(_buy.bind(id))
			row.add_child(buy)
		var try := Shelf.word_button(t("Try it for one game"), HomeKit.BUTTON, 26, 72)
		try.name = "try_" + id
		try.pressed.connect(_try.bind(id))
		row.add_child(try)
	for b in row.get_children():               # the last one takes the room: "Try it for one game" stays on one line
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL if b == row.get_child(row.get_child_count() - 1) else Control.SIZE_SHRINK_BEGIN
	box.add_child(row)
	# Bought our other game in its own app, on another account: its code marks the game as owned here.
	var s := _store()
	if not open_set and s != null and s.has_method("redeem_code") and Sets.entries(m).any(func(e): return str(e.type) == "ownsGame"):
		var code_row := HBoxContainer.new()
		code_row.add_theme_constant_override("separation", 10)
		var code := LineEdit.new()
		code.name = "code"
		code.placeholder_text = t("I have a code")
		code.max_length = 14
		code.custom_minimum_size = Vector2(0, 64)
		code.add_theme_font_size_override("font_size", 24)
		code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		code_row.add_child(code)
		var ok := Shelf.word_button(t("Use code"), HomeKit.BUTTON, 24, 64)
		ok.pressed.connect(_redeem.bind(code))
		code_row.add_child(ok)
		box.add_child(code_row)
	return box

## A corner of the set's board with its light king and its dark knight.
func _draw_swatch(pic: Control, id: String) -> void:
	var k: Dictionary = Sets.kit(id)
	var s: float = pic.size.y / 2.0
	var light: Color = k.board.get("light", Color("d8c39a"))
	var dark: Color = k.board.get("dark", Color("2c3350"))
	pic.draw_set_transform(Vector2((pic.size.x - s * 2.0) * 0.5, 0))
	pic.draw_rect(Rect2(Vector2.ZERO, Vector2(s, s) * 2.0).grow(2), Color("3a2418"))
	for r in 2:
		for c in 2:
			pic.draw_rect(Rect2(Vector2(c, r) * s, Vector2(s, s)), dark if (r + c) % 2 == 1 else light)
	Signs.draw(pic, 6, true, Rect2(Vector2(0, s * 0.9), Vector2(s, s) * 1.1), Figure.sign_look(k.look[1].cloth, true))
	Signs.draw(pic, 2, false, Rect2(Vector2(s * 0.9, 0), Vector2(s, s) * 1.1), Figure.sign_look(k.look[-1].cloth, false))

func _use(id: String) -> void:
	if not usable(id):
		return
	g.progress.use_set(id)
	g.apply_set()
	SoundLib.play(g, "sword/draw_rpg", -8.0)
	_fill()

## One game against the computer with a set the player does not have; then the board is their own again.
func _try(id: String) -> void:
	g.try_set(id)

func _buy(id: String) -> void:
	var m := Sets.manifest(id)
	var s := _store()
	if not _can_buy():
		_note = t("Sets are bought in the Google Play version of the app. A set bought there is yours wherever you sign in.")
		_fill()
		return
	if not s.purchase_failed.is_connected(_on_failed):
		s.purchase_failed.connect(_on_failed)
	s.buy_item(Sets.sku(m))

func _redeem(box: LineEdit) -> void:
	var s := _store()
	if s == null or box.text.strip_edges() == "":
		return
	s.redeem_code(box.text, _on_code)

func _on_code(ok: bool, message: String) -> void:
	if body == null or not is_instance_valid(body) or not body.is_inside_tree():
		return
	_note = "" if ok else message
	sync()
	_fill()

func _on_failed(message: String) -> void:
	if message != "" and body != null and is_instance_valid(body) and body.is_inside_tree():
		_note = message
		_fill()
