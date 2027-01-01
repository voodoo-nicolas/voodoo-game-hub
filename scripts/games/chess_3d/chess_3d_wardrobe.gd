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
var _note := ""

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

func _fill() -> void:
	for c in body.get_children():
		c.queue_free()
	var f := facts()
	if g.view_2d:
		body.add_child(HomeKit.label(t("Sets show on the 3D board (Options > Board view)."), 21, HomeKit.GOLD, true))
	if _note != "":
		body.add_child(HomeKit.label(_note, 22, HomeKit.GOLD, true))
	for m in Sets.all():
		body.add_child(_set_block(m, f))
	# Bought one of our games in its own app, on another account: its code marks the game as owned here.
	var s := _store()
	if s != null and s.has_method("redeem_code") and Sets.all().any(func(m): return Sets.entries(m).any(func(e): return str(e.type) == "ownsGame")):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var box := LineEdit.new()
		box.name = "code"
		box.placeholder_text = t("I have a code")
		box.max_length = 14
		box.custom_minimum_size = Vector2(0, 64)
		box.add_theme_font_size_override("font_size", 24)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(box)
		var ok := Shelf.word_button(t("Use code"), HomeKit.BUTTON, 24, 64)
		ok.pressed.connect(_redeem.bind(box))
		row.add_child(ok)
		body.add_child(row)

func _set_block(m: Dictionary, f: Dictionary) -> Control:
	var id := str(m.id)
	var open_set := usable(id)
	var in_use: bool = g.progress.set_id() == id or (id == Sets.BASIC and not Sets.has(g.progress.set_id()))
	var box := VBoxContainer.new()
	box.name = "set_" + id
	box.add_theme_constant_override("separation", 4)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	var pic := Control.new()
	pic.custom_minimum_size = Vector2(104, 104)
	pic.draw.connect(_draw_swatch.bind(pic, id))
	head.add_child(pic)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_child(HomeKit.label(Sets.text(m) + ("  ✓" if in_use else ""), 28, HomeKit.GOLD if in_use else HomeKit.WHITE, true))
	var about := Sets.text(m, "about")
	if about != "":
		words.add_child(HomeKit.label(about, 20, HomeKit.DIM, true))
	head.add_child(words)
	box.add_child(head)
	if not Sets.is_free(m):
		for e in Sets.entries(m):
			var w: Array = way_text(e, m, f, open_set)
			if str(w[0]) == "":
				continue
			var line := RichTextLabel.new()
			line.bbcode_enabled = true
			line.fit_content = true
			line.scroll_active = false
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			line.add_theme_font_size_override("normal_font_size", 21)
			line.add_theme_color_override("default_color", HomeKit.GO.lerp(Color.WHITE, 0.35) if w[1] else Color(0.86, 0.86, 0.92))
			line.text = ("✓ " if w[1] else "· ") + str(w[0])
			box.add_child(line)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	if open_set:
		var use := Shelf.word_button(t("✓ In use") if in_use else t("Use"), HomeKit.BUTTON, 24, 64)
		use.name = "use_" + id
		use.disabled = in_use
		use.pressed.connect(_use.bind(id))
		row.add_child(use)
	else:
		if Sets.entries(m).any(func(e): return str(e.type) == "purchase"):
			var p := _price(m)
			var buy := Shelf.word_button((t("Buy") + " " + p).strip_edges(), HomeKit.GO, 24, 64)
			buy.name = "buy_" + id
			buy.pressed.connect(_buy.bind(id))
			row.add_child(buy)
		var try := Shelf.word_button(t("Try it for one game"), HomeKit.BUTTON, 24, 64)
		try.name = "try_" + id
		try.pressed.connect(_try.bind(id))
		row.add_child(try)
	for b in row.get_children():
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(row)
	var rule := HSeparator.new()
	rule.modulate = Color(1, 0.85, 0.55, 0.35)
	box.add_child(rule)
	return box

## A corner of the set's board with its light king and its dark knight.
func _draw_swatch(pic: Control, id: String) -> void:
	var k: Dictionary = Sets.kit(id)
	var s: float = pic.size.x / 2.0
	var light: Color = k.board.get("light", Color("d8c39a"))
	var dark: Color = k.board.get("dark", Color("2c3350"))
	pic.draw_rect(Rect2(Vector2.ZERO, pic.size).grow(2), Color("3a2418"))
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
