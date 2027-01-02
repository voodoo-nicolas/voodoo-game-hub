extends RefCounted

## Mini Racers' menus, on the shared base menu_carousel.gd (games/mini_racers/MENU_MAP.md): the house cut open like a doll's
## house. LANDING (the house on its lawn, PLAY, RACES, MULTIPLAYER, 🏆 ⚙, your car = the Garage) -> RACES (four instant
## photos) -> HOUSE CUPS (tap a room: its cup) or COURSE (a room's courses as photos) -> START.
## GARAGE: your car on a saucer, four rows ‹ › through what you own, and the door to the SHOP (what there is to get).
## Records, Options, How to Play and Pause are the kit's own cards. Thread: the little convertible, driving through.
## Look: mini_racers_style.gd · drawn parts: mini_racers_tiles.gd · pictures: tools/bake_mini_racers.gd.

const Base = preload("res://scripts/games/mini_racers/menu_carousel.gd")
const Tracks = preload("res://scripts/games/mini_racers/mini_racers_tracks.gd")
const Unlocks = preload("res://scripts/games/mini_racers/mini_racers_unlocks.gd")
const HomeKit = preload("res://scripts/games/mini_racers/home_kit.gd")
const Cars = preload("res://scripts/games/mini_racers/mini_racers_cars.gd")
const World = preload("res://scripts/games/mini_racers/mini_racers_world.gd")   # the Garage's saucer
const S = preload("res://scripts/games/mini_racers/mini_racers_style.gd")
const T = preload("res://scripts/games/mini_racers/mini_racers_tiles.gd")

static func build(kit, home: Control) -> Control:
	var m := Menu.new(kit)
	home.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return m

static func options(_kit, _body: VBoxContainer) -> void:
	pass

static func thread() -> Control:
	var m := T.CarArt.new()
	m.custom_minimum_size = Vector2(90, 90)
	return m

static func card_look(overlay: Control, title_lbl: Label, nav: Button) -> void:
	Base.card_look(overlay, title_lbl, nav, S.TANG)
	title_lbl.add_theme_font_override("font", S.font(title_lbl, true))

static func pause_look(title_lbl: Label) -> void:
	Base.pause_look(title_lbl, S.TANG)
	title_lbl.add_theme_font_override("font", S.font(title_lbl, true))

static func draw_car(c: CanvasItem, r: Rect2, col: Color, t: float) -> void:
	T.draw_car(c, r, col, t)

## ‹ › beside a photo: fat white arrows with a dark edge that nudge the way they point.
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
		if s < 8.0:
			return
		var down: bool = btn != null and btn.button_pressed
		var o := size / 2.0 + Vector2(dir * (sin(t * 4.0) * s * 0.04 + (s * 0.06 if down else 0.0)), 0)
		var k := s * (0.28 if not btn.is_hovered() else 0.32)
		var pts := PackedVector2Array([o + Vector2(-dir * k * 0.45, -k), o + Vector2(dir * k * 0.55, 0), o + Vector2(-dir * k * 0.45, k)])
		for z in [[0.27, S.INK], [0.16, Color.WHITE if not down else S.TANG]]:
			draw_polyline(pts, z[1], s * float(z[0]), true)
			for p in pts:
				draw_circle(p, s * float(z[0]) / 2.0, z[1])

## A name written on a strip of tape.
class NameTape extends Control:
	var word := ""
	var skull := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func say(p: String) -> void:
		word = p
		queue_redraw()

	func _draw() -> void:
		if word == "" or size.y < 8.0:
			return
		var fs := int(size.y * 0.68)
		while fs > 14 and S.wide(self, word, fs, true) > size.x - 40.0:
			fs -= 1
		var w := minf(S.wide(self, word, fs, true) + 44.0, size.x)
		S.tape(self, Rect2((size.x - w) / 2.0, 0, w, size.y), S.TAPE if not skull else S.LIME, -0.012)
		S.text(self, Vector2(0, size.y * 0.5 + fs * 0.35), word, fs, S.INK, size.x, HORIZONTAL_ALIGNMENT_CENTER, 0, true)

## The races of the picked cup, one line each: a small photo, the course, what is special. (Shown, not tapped.)
class RaceList extends Control:
	var races: Array = []
	var skull := false
	var dim := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_races(p: Array, p_dim: bool) -> void:
		races = p
		dim = p_dim
		queue_redraw()

	func _draw() -> void:
		var n := races.size()
		if n == 0 or size.y < 20.0:
			return
		var two := n > 3 and size.x > size.y * 1.5 and (size.x > 600.0 or size.y / n < 36.0)      # two columns when there is width for them, or no height for one
		var cols := 2 if two else 1
		var rows := int(ceil(float(n) / cols))
		var h := minf(size.y / rows, 96.0)
		var w := size.x / cols
		var photos := true                         # all of them or none
		if cols == 2:
			for d: Dictionary in races:
				photos = photos and S.wide(self, str(d.name), 14) < w - 10.0 - (h - 22.0) * 1.5 - 29.0
		for i in n:
			var d: Dictionary = races[i]
			var r := Rect2((i % cols) * w, (i / cols) * h, w - 10.0, h - (8.0 if h > 50.0 else 5.0))      # (read like a page: across, then down)
			S.sticker(self, r, Color(S.paper(skull), 1.0 if not dim else 0.75), minf(h * 0.24, 18.0), 3.0)
			var words: String = str(d.name)
			var bits: String = str(d.bits)
			var under := bits != "" and (h > 50.0 or cols == 2)      # the kind of race: under the name, or behind it on a low row
			var fs := int(clampf(r.size.y * (0.38 if h > 50.0 else 0.5), 14.0, 28.0))
			var pad := 7.0 if h > 50.0 else 4.0
			var ph := Rect2(r.position + Vector2(pad, pad), Vector2((r.size.y - pad * 2.0) * 1.5, r.size.y - pad * 2.0))
			var x := ph.end.x + 12.0
			if not photos:
				x = r.position.x + 12.0                    # no room for both: the name matters more than the photo
			else:
				T.photo(self, T.course_pic(int(d.track)), T.quad(ph), (Color.WHITE if not dim else Color(0.5, 0.5, 0.6)) * (Color.WHITE if not skull else Color(0.72, 0.95, 0.72)))
			var tint := Color("b8431a") if not skull else S.LIME
			var room := r.end.x - x - 10.0
			if bits != "" and not under:
				var small := int(maxf(fs * 0.8, 12.0))
				var bw := minf(S.wide(self, bits, small), room * 0.54)
				S.text(self, Vector2(r.end.x - 10.0 - bw, r.position.y + r.size.y * 0.66), bits, small, tint, bw + 1.0, HORIZONTAL_ALIGNMENT_LEFT, 0)
				room -= bw + 8.0
			S.text(self, Vector2(x, r.position.y + r.size.y * (0.46 if under else 0.66)), words, fs, S.ink(skull), room, HORIZONTAL_ALIGNMENT_LEFT, 0)
			if under:
				S.text(self, Vector2(x, r.position.y + r.size.y * 0.85), bits, int(maxf(fs * 0.74, 12.0)), tint, room, HORIZONTAL_ALIGNMENT_LEFT, 0)

class Menu extends Base:
	const BAR := 96.0
	var wall: ColorRect           # indoors: wallpaper, behind the screens without a picture of their own
	var lawn: ColorRect           # outdoors: behind the house
	var bars := {}                # screen id -> [TopBar, BackButton]
	var car_box: SubViewportContainer
	var car_world = null          # the saucer's World (made when the Garage first opens)
	var car_i := 0                # what is looked at in the shop: this item ...
	var car_kind := "car"         # ... of this kind (Unlocks.KINDS)
	var kind_btns: Array = []
	var need_lbl: Label
	var car_name: NameTape
	var car_btn: Button
	var car_arrows: Array = []
	var plates                    # T.Plates
	var wear                      # T.WearRows
	var shop_door: Button
	var play_btn: Button
	var race_btn: Button
	var duo_btn: Button
	var icons: HBoxContainer
	var garage_btn: Button
	var garage_car
	var house                     # T.House on the Landing
	var rooms                     # T.House as the cup screen
	var version_lbl: Label
	var title_lbl: Label
	var cup_list: RaceList
	var cup_name: NameTape
	var cup_info: Label
	var cup_pick := 0
	var rule_btn: Button
	var trial_info: RichTextLabel
	var pick_mode := "race"
	var track_cards               # T.RaceCards
	var room_name: NameTape
	var arrows: Array = []
	var starts := {}

	func accent() -> Color:
		return S.accent(_skull())

	func _skull() -> bool:
		return g != null and str(g.skin) == "voodoo"

	func thread_art() -> Control:
		return T.CarArt.new()

	## A screen with the bar across its top: the way back, the screen's name, your coins.
	func _framed(id: String, type: String, head: String, coins: bool = true) -> Control:
		var scr := add_screen(id, type, null, false)
		var bar = T.TopBar.new()
		bar.head = head
		bar.coins = 0 if coins else -1
		scr.add_child(bar)
		var back = T.BackButton.new()
		back.tooltip_text = kit.tr("Back")
		back.pressed.connect(kit.back_screen)
		kit.role(back, "nav")
		scr.add_child(back)
		bars[id] = [bar, back]
		return scr

	func _go(word: String, cb: Callable, tint: Color = S.PLAY) -> Button:
		var b = S.ToyButton.make("go", word, cb)
		b.name = "Go"
		b.tint = tint
		kit.role(b, "dominant")
		return b

	func build_screens() -> void:
		wall = S.wallpaper()
		add_child(wall)
		wall.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		lawn = S.outdoors()
		add_child(lawn)
		lawn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		# LANDING
		house = T.House.new()
		house.name = "Hero"
		house.labels = false
		house.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var land := add_screen("landing", "landing", house, false)
		land.add_child(house)
		corner(land, "←", kit._on_hub_pressed)
		title_lbl = title(land, "MINI RACERS")
		title_lbl.add_theme_font_override("font", S.font(title_lbl, true))
		title_lbl.add_theme_color_override("font_color", S.GOLD)
		title_lbl.add_theme_color_override("font_outline_color", S.INK)
		play_btn = _go(kit.tr("PLAY"), _on_play)
		play_btn.kind = "ruler"
		play_btn.name = "Play"
		land.add_child(play_btn)
		race_btn = S.ToyButton.make("side", kit.tr("Races").to_upper(), kit.go_screen.bind("modes"))
		kit.role(race_btn, "primary")
		land.add_child(race_btn)
		# without online play in the app (an older one) the second button is two players on one screen
		var online: bool = g.has_online()
		duo_btn = S.ToyButton.make("side", kit.tr("Multiplayer").to_upper() if online else kit.tr("2 PLAYERS"), kit.go_screen.bind("multi") if online else _open_tracks.bind("versus"))
		kit.role(duo_btn, "primary")
		land.add_child(duo_btn)
		icons = HBoxContainer.new()
		icons.name = "Icons"
		icons.alignment = BoxContainer.ALIGNMENT_CENTER
		icons.add_theme_constant_override("separation", 18)
		icons.add_child(icon("🏆", kit.go_screen.bind("records")))
		icons.add_child(icon("⚙", kit.go_screen.bind("options")))
		garage_btn = icon("", kit.go_screen.bind("garage"))
		garage_btn.name = "Garage"
		garage_btn.tooltip_text = kit.tr("Garage")
		garage_btn.custom_minimum_size = Vector2(176, 100)
		garage_car = T.CarArt.new()
		garage_car.word = kit.tr("Garage").to_upper()
		garage_btn.add_child(garage_car)
		garage_car.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icons.add_child(garage_btn)
		land.add_child(icons)
		version_lbl = Label.new()
		version_lbl.name = "Version"
		version_lbl.text = "TEST v" + str(g.BUILD)
		var cat = g.get_node_or_null("/root/Catalog")
		# newer than the pack that is out, or not out at all (a published game has a date in the list)
		var out: Dictionary = cat.get_game("mini_racers") if cat != null and cat.has_method("get_game") else {}
		version_lbl.visible = cat != null and (int(out.get("version", 0)) < int(float(g.BUILD)) or str(out.get("updated", "-")) == "")
		version_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		version_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		version_lbl.add_theme_font_size_override("font_size", 20)
		version_lbl.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
		version_lbl.add_theme_color_override("font_outline_color", Color(S.INK, 0.7))
		version_lbl.add_theme_constant_override("outline_size", 5)
		land.add_child(version_lbl)

		# the saucer stands behind both the Garage and the Shop
		car_box = SubViewportContainer.new()
		car_box.stretch = true
		car_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		car_box.visible = false
		add_child(car_box)
		move_child(car_box, lawn.get_index() + 1)

		var gar := _framed("garage", "setup", kit.tr("Garage").to_upper())
		wear = T.WearRows.new()
		wear.kinds = Unlocks.KINDS
		wear.on_step = _step_worn
		gar.add_child(wear)
		shop_door = _go(kit.tr("Shop").to_upper(), kit.go_screen.bind("shop"), S.TANG)      # the store is not the garage (owner)
		gar.add_child(shop_door)

		var shop := _framed("shop", "setup", kit.tr("Shop").to_upper())
		plates = T.Plates.new()
		plates.on_pick = _pick_item
		plates.state = _item_state
		shop.add_child(plates)
		for kind in Unlocks.KINDS:
			var kb = S.ToyButton.make("bare", kit.tr(str(Unlocks.KIND_NAMES[kind])).to_upper(), _pick_kind.bind(kind))
			kit.role(kb, "choice")
			shop.add_child(kb)
			kind_btns.append(kb)
		car_arrows = _arrow_pair(shop, _step_page)
		car_name = NameTape.new()
		shop.add_child(car_name)
		need_lbl = _line(shop, 24, Color.WHITE)
		car_btn = _go("", _car_action)
		shop.add_child(car_btn)

		var modes := _framed("modes", "modes", kit.tr("Races").to_upper(), false)
		_panel(modes, kit.tr("House Cups"), "mode_cat", "cup", kit.go_screen.bind("cup"))
		_panel(modes, kit.tr("Cat Chase"), "mode_chase", "cat", _open_tracks.bind("chase"))
		_panel(modes, kit.tr("Knockout"), "mode_eaten", "ko", _open_race.bind("ko"))
		_panel(modes, kit.tr("Single Race"), "course_toybox", "flag", _open_race.bind("race"))      # (its small button: against five rivals, or Time Trial)
		if online:
			var multi := _framed("multi", "modes", kit.tr("Multiplayer").to_upper(), false)
			_panel(multi, kit.tr("Same Screen"), "course_rug", "duo", _open_tracks.bind("versus"))
			_panel(multi, kit.tr("Host Online"), "mode_dog", "host", _open_tracks.bind("online"))
			_panel(multi, kit.tr("Join Online"), "course_pool", "join", Callable(g, "online_join"))

		# HOUSE CUPS: the house itself; a room is a cup
		var cup := _framed("cup", "setup", kit.tr("House Cups").to_upper(), false)
		rooms = T.House.new()
		rooms.on_pick = _pick_cup
		cup.add_child(rooms)
		cup_name = NameTape.new()
		cup.add_child(cup_name)
		cup_info = _line(cup, 24, Color.WHITE)
		cup_list = RaceList.new()
		cup.add_child(cup_list)
		starts["cup"] = _go(kit.tr("START"), _start_cup)
		starts["cup"].kind = "ruler"
		cup.add_child(starts["cup"])

		# COURSE: a room's three, ‹ › to the next room
		var trk := _framed("track", "setup", kit.tr("Course").to_upper(), false)
		arrows = _arrow_pair(trk, _step_room)
		room_name = NameTape.new()
		room_name.name = "Room"
		trk.add_child(room_name)
		track_cards = T.RaceCards.new()
		track_cards.on_pick = _pick_card
		trk.add_child(track_cards)
		rule_btn = S.ToyButton.make("side", "", _step_rule)
		rule_btn.name = "Rule"
		kit.role(rule_btn, "choice")
		trk.add_child(rule_btn)
		trial_info = RichTextLabel.new()      # Time Trial: the times to beat, in their ghosts' colours
		trial_info.bbcode_enabled = true
		trial_info.scroll_active = false
		trial_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		trial_info.add_theme_font_override("normal_font", S.font(trial_info))
		trial_info.add_theme_font_size_override("normal_font_size", 28)
		trial_info.add_theme_color_override("font_outline_color", S.INK)
		trial_info.add_theme_constant_override("outline_size", 9)
		trk.add_child(trial_info)
		if g.ghosts.has_signal("arrived"):
			g.ghosts.arrived.connect(_ghosts_in)
		starts["track"] = _go(kit.tr("START"), _start_track)
		starts["track"].kind = "ruler"
		trk.add_child(starts["track"])

	func _panel(scr: Control, word: String, pic_: String, sign_: String, cb: Callable) -> void:
		var p = T.PicPanel.new()
		p.word = word
		p.tooltip_text = word
		p.pic_ = T.pic(pic_)
		p.sign_ = sign_
		p.pressed.connect(cb)
		kit.role(p, "choice")
		scr.add_child(p)

	func _arrow_pair(on: Control, step: Callable) -> Array:
		var out: Array = []
		for d in [-1, 1]:
			var a := Button.new()
			a.tooltip_text = kit.tr("Previous") if d < 0 else kit.tr("Next")
			a.focus_mode = Control.FOCUS_NONE
			a.custom_minimum_size = Vector2(98, 98)
			unbox(a)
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
		l.add_theme_color_override("font_outline_color", S.INK)
		l.add_theme_constant_override("outline_size", 9)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.clip_text = true
		on.add_child(l)
		return l

	func _can_resume() -> bool:
		return kit.cfg.has("save_path") and FileAccess.file_exists(str(kit.cfg.save_path))

	func _on_play() -> void:
		if _can_resume():
			kit._on_resume()
		else:
			kit.play_now(Callable(g, "start_last"))

	## Single Race and Knockout are two doors: the Course screen then asks for the course and nothing else.
	func _open_race(rule: String) -> void:
		g.prefs.rule = rule
		g.save_prefs()
		_open_tracks("race")

	func _open_tracks(mode: String) -> void:
		pick_mode = mode
		layout_extra(size)
		kit.go_screen("track")

	# ---------- cups and courses ----------

	func _pick_cup(i: int) -> void:
		cup_pick = i
		if g.cup_open(cup_pick):
			g.prefs.cup = cup_pick
			g.save_prefs()
		_refresh_picks()

	## Is it the cat's own courses that are to pick from?
	func _chasing() -> bool:
		return pick_mode == "chase" or (pick_mode in ["versus", "online"] and str(g.prefs.rule) == "cat")

	## The course picked, of the kind on show.
	func _ti() -> int:
		return clampi(int(g.prefs.chase if _chasing() else g.prefs.track), 0, Tracks.count() - 1)

	## Is there a kind of race to pick on the Course screen? Alone: a race or Time Trial. Against friends: a race, Knockout, Cat Chase.
	func _has_rule() -> bool:
		return pick_mode in ["versus", "online", "trial"] or (pick_mode == "race" and str(g.prefs.rule) != "ko")

	func _step_rule() -> void:
		if pick_mode in ["race", "trial"]:
			pick_mode = "trial" if pick_mode == "race" else "race"
		else:
			g.prefs.rule = {"race": "ko", "ko": "cat"}.get(str(g.prefs.rule), "race")
			g.save_prefs()
		_refresh_picks()
		layout_extra(size)

	func _ghosts_in(track: String) -> void:
		if track == str(Tracks.TRACKS[clampi(int(g.prefs.track), 0, Tracks.count() - 1)].id):
			_refresh_picks()

	func _set_track(ti: int) -> void:
		g.prefs["chase" if _chasing() else "track"] = ti
		g.save_prefs()
		_refresh_picks()

	func _place() -> int:
		return int(Tracks.TRACKS[_ti()].place)

	func _step_room(d: int) -> void:
		_set_track(int(Tracks.courses_of(posmod(_place() + d, Tracks.PLACES.size()))[0]))

	func _pick_card(i: int) -> void:
		_set_track(int((Tracks.chases() if _chasing() else Tracks.courses_of(_place()))[i]))

	func _start_cup() -> void:
		kit.play_now(Callable(g, "start_gp").bind(cup_pick))

	func _start_track() -> void:
		if pick_mode == "online":
			g.online_host(_ti())   # the table's lobby opens (the kit hides Home under it)
			return
		kit.play_now(Callable(g, "start").bind(pick_mode, _ti()))

	func _refresh_picks() -> void:
		var c: Dictionary = Tracks.CUPS[cup_pick]
		var is_open: bool = g.cup_open(cup_pick)
		var st: Array = []
		for i in Tracks.CUPS.size():
			var pl := {}
			for q in Tracks.PLACES:
				if str(q.id) == str(Tracks.CUPS[i].id):
					pl = q
			st.append({"open": g.cup_open(i), "place": g.cup_place(i), "name": kit.tr(str(pl.get("short", "")))})
		rooms.state = st
		rooms.pick = cup_pick
		cup_name.say(kit.tr(str(c.name)))
		var place: int = g.cup_place(cup_pick)
		if not is_open:
			cup_info.text = kit.tr("Finish in the top 3 of the %s") % kit.tr(str(Tracks.CUPS[cup_pick - 1].name))
		else:
			cup_info.text = kit.tr("Best: %s") % g.ordinal(place) if place < 9 else "%s + %s" % [kit.tr("%d races") % (c.tracks as Array).size(), kit.tr("Coin Rush")]
		fit(cup_info, 28, cup_info.size.x - 12.0)
		cup_info.add_theme_color_override("font_color", S.GOLD if is_open and place < 9 else Color.WHITE)
		var races: Array = []
		for r in (c.tracks as Array).size():
			var one: Dictionary = Tracks.race_of(cup_pick, r)
			var bits: Array = []
			if one.ko:
				bits.append(kit.tr("Knockout"))
			if one.cat:
				bits.append(kit.tr("Cat Chase"))
			if one.mirror:
				bits.append(kit.tr("Mirrored"))
			races.append({"track": int(one.track), "name": kit.tr(str(Tracks.TRACKS[int(one.track)].name)), "bits": " · ".join(PackedStringArray(bits))})
		cup_list.show_races(races, not is_open)
		(starts["cup"] as Button).disabled = not is_open
		starts["cup"].queue_redraw()
		# ---- the Course screen
		var ti := _ti()
		var trial := pick_mode == "trial"
		var at := _place()
		var list: Array = Tracks.courses_of(at) if not _chasing() else Tracks.chases()
		for a in arrows:
			a.visible = not _chasing()      # three courses, three rooms: nothing to step through
		room_name.say(kit.tr(str(Tracks.PLACES[at].name)))
		var cards: Array = []
		for x in list:
			var best: float = g.best_time(int(x))
			cards.append({"track": int(x), "name": kit.tr(str(Tracks.TRACKS[int(x)].name)), "bits": [kit.tr("%d laps") % Tracks.laps_of(int(x))] if Tracks.laps_of(int(x)) > 1 else [], "best": g.time_text(best) if best > 0.0 else ""})
		track_cards.show_races(cards, list.find(ti))
		rule_btn.visible = _has_rule()
		trial_info.visible = trial
		if pick_mode in ["race", "trial"]:
			rule_btn.say(kit.tr("Time Trial").to_upper() if trial else kit.tr("SINGLE RACE"))
		else:
			rule_btn.say({"ko": kit.tr("Knockout").to_upper(), "cat": kit.tr("Cat Chase").to_upper()}.get(str(g.prefs.rule), kit.tr("SINGLE RACE")))
		if trial:
			var tid := str(Tracks.TRACKS[ti].id)
			g.ghosts.fetch(tid)
			var parts: Array = []
			var own: float = g.best_time(ti)
			for kind in ["mine", "world", "dev"]:
				var ms: int = g.ghosts.best_ms(tid, kind)
				var secs: float = ms / 1000.0 if ms > 0 or kind != "mine" else own
				if secs > 0.0:
					parts.append("[color=#%s]%s  %s[/color]" % [(World.GHOST_COLORS[kind] as Color).to_html(false), {"mine": kit.tr("Your best"), "world": kit.tr("World"), "dev": kit.tr("Dev team")}[kind], g.time_text(secs)])
			trial_info.text = "[center]" + (("\n" if size.x > size.y * 1.1 else "     ").join(PackedStringArray(parts)) if not parts.is_empty() else kit.tr("No time yet: set the first one")) + "[/center]"

	# ---------- the Garage and the Shop ----------

	func _open_garage() -> void:
		if car_world == null:
			var v := SubViewport.new()
			v.own_world_3d = true
			v.msaa_3d = Viewport.MSAA_DISABLED      # MSAA made phones stand still on a first start: a finer picture instead
			v.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
			var gpu := RenderingServer.get_video_adapter_name()
			var weak: bool = "Intel" in gpu and ("UHD" in gpu or "HD Graphics" in gpu)
			v.scaling_3d_scale = clampf(car_box.get_global_transform_with_canvas().get_scale().x * car_box.get_viewport().get_screen_transform().get_scale().x, 1.0, 1.0 if weak else 1.5)
			if weak or OS.has_feature("web"):
				v.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			car_box.add_child(v)
			car_world = World.new()
			v.add_child(car_world)
			car_world.skin = str(g.skin)
		_show_look({})
		layout_extra(size)

	## Puts a look on the saucer: what is worn, and over it what is being tried.
	func _show_look(more: Dictionary) -> void:
		if car_world != null:
			var look: Dictionary = g.my_look(more)
			car_world.preview(look.car, look.col, look)
			_aim()

	## The car stands left in the Garage, right in the Shop; upright it stands in the upper part.
	func _aim() -> void:
		var cam: Camera3D = car_box.get_child(0).get_camera_3d() if car_box.get_child_count() > 0 else null
		if cam == null:
			return
		var wide := size.x > size.y * 1.1
		var shop := str(kit.current_screen()) == "shop"
		var asp := size.x / maxf(size.y, 1.0)
		cam.keep_aspect = Camera3D.KEEP_HEIGHT if wide else Camera3D.KEEP_WIDTH
		cam.fov = (38.0 if not shop else 47.0) if wide else 40.0
		var mid := 0.0
		if not wide:      # the car stands in the band between the bar and what is below it, all of it in sight
			var low: float = (car_name.position.y if shop else wear.position.y) - 8.0
			var band := maxf(low - BAR, 60.0) / size.y
			mid = 1.0 - 2.0 * (BAR + (low - BAR) * 0.54) / size.y
			cam.fov = maxf(40.0, rad_to_deg(2.0 * atan(1.9 * asp / band / 7.6)))
		var half := 7.6 * tan(deg_to_rad(cam.fov / 2.0))      # half of what is seen at the car, along the kept side
		cam.h_offset = half * asp * (0.42 if not shop else -0.52) if wide else 0.0
		cam.v_offset = half * (-0.04 if not shop else -0.17) if wide else 0.0
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE if wide else Camera3D.PROJECTION_FRUSTUM
		if not wide:      # the lens is shifted, not the camera: moved this far it would stand under the table
			cam.size = 2.0 * cam.near * tan(deg_to_rad(cam.fov / 2.0))
			cam.frustum_offset = Vector2(0, -cam.size / asp / 2.0 * mid)

	func _worn_refresh() -> void:
		var names := {}
		var ids := {}
		for kind in Unlocks.KINDS:
			ids[kind] = g.worn(kind)
			names[kind] = [kit.tr(str(Unlocks.KIND_NAMES[kind])), _item_name(kind, ids[kind]), _owned(kind).size()]
		wear.names = names
		wear.ids = ids

	func _item_name(kind: String, id: String) -> String:
		var nm := str(Unlocks.item(kind, id).name)
		return kit.tr(nm) if nm != "" else kit.tr(Cars.PAINT_NAMES[posmod(int(id.trim_prefix("p")), Cars.PAINT_NAMES.size())])

	func _owned(kind: String) -> Array:
		var out: Array = []
		for it in Unlocks.list(kind):
			if g.owns(kind, str(it.id)):
				out.append(str(it.id))
		return out

	func _step_worn(kind: String, d: int) -> void:
		var own := _owned(kind)
		if own.size() < 2:
			return
		g.choose(kind, own[posmod(own.find(g.worn(kind)) + d, own.size())])
		_worn_refresh()
		_show_look({})

	func _pick_kind(kind: String) -> void:
		car_kind = kind
		var all: Array = Unlocks.wares(kind)
		car_i = 0
		for i in all.size():      # opens at the first thing that can be got and is not theirs yet
			if all[i].has("price") and not g.owns(kind, str(all[i].id)):
				car_i = i
				break
		plates.kind = kind
		layout_extra(size)
		_refresh_garage()

	func _step_page(d: int) -> void:
		plates.page = posmod(plates.page + d, plates.pages())
		plates.place()

	func _pick_item(i: int) -> void:
		car_i = i
		plates.pick = i
		_refresh_garage()

	func _item_state(i: int) -> String:
		var it: Dictionary = Unlocks.wares(car_kind)[i]
		if g.owns(car_kind, str(it.id)):
			return "own"
		return "earn" if it.has("need") else ("free" if HomeKit.full_access() else "buy")

	## The one button: BUY (when it can be afforded), GET IT (a subscriber), or nothing to do. Something with a price that
	## is out of reach opens the hub's offer. What is theirs already is changed in the Garage, not here.
	func _car_action() -> void:
		var id := str(Unlocks.wares(car_kind)[car_i].id)
		if not g.owns(car_kind, id) and not g.buy(car_kind, id):
			kit.open_help_offer()
		_refresh_garage()

	func _refresh_garage() -> void:
		var all: Array = Unlocks.wares(car_kind)
		var it: Dictionary = all[clampi(car_i, 0, all.size() - 1)]
		var id := str(it.id)
		for i in kind_btns.size():
			kind_btns[i].on = Unlocks.KINDS[i] == car_kind
			kind_btns[i].queue_redraw()
		if str(kit.current_screen()) == "shop":
			_show_look({car_kind: id})
		_worn_refresh()
		for id_ in bars:
			if bars[id_][0].coins >= 0:
				bars[id_][0].coins = g.coins()
				bars[id_][0].queue_redraw()
		car_name.say(_item_name(car_kind, id))
		for a in car_arrows:
			a.visible = plates.pages() > 1
		var st := _item_state(car_i)
		var word: String = {"own": kit.tr("Already yours"), "free": kit.tr("Get it"), "earn": kit.tr("Earn it")}.get(st, kit.tr("Buy"))
		car_btn.say(word.to_upper() if st != "buy" else "%s  %d" % [word.to_upper(), int(it.price)], "", "coin" if st == "buy" else "")
		car_btn.disabled = st in ["own", "earn"] or (st == "buy" and g.coins() < int(it.price) and not HomeKit.can_offer())
		car_btn.tint = S.PLAY if st != "buy" else (S.TANG if g.coins() >= int(it.price) else Color("a8927f"))      # not enough coins yet: a dull button
		car_btn.queue_redraw()
		match st:
			"earn": need_lbl.text = "★ " + g.need_text(it.need)
			"own": need_lbl.text = kit.tr("In your garage")
			"free": need_lbl.text = kit.tr("Free with your subscription")
			_: need_lbl.text = kit.tr("%d coins to go") % (int(it.price) - g.coins()) if g.coins() < int(it.price) else ""
		fit(need_lbl, 26, need_lbl.size.x - 12.0)

	func _process(dt: float) -> void:
		var id := str(kit.current_screen()) if kit != null else ""
		var show: bool = id in ["garage", "shop"] and is_visible_in_tree()
		car_box.visible = show
		lawn.visible = id in ["", "landing", "cup"]
		wall.visible = not show and not lawn.visible
		if car_world != null and show:
			car_world.turn(dt)

	func refresh() -> void:
		if g == null or garage_car == null:
			return
		garage_car.col = Unlocks.color(g.paint_i())
		garage_car.cap = Cars.driver(g.worn("racer")).cap
		house.car_col = garage_car.col
		house.car_cap = garage_car.cap
		var resume := _can_resume()
		var key := "resume_text" if resume else "play_sub"
		play_btn.say(kit.tr("RESUME") if resume else kit.tr("PLAY"), str(kit.cfg[key].call()) if kit.cfg.has(key) else "")

	func on_screen(id: String) -> void:
		super(id)
		_dress()
		if id == "landing":
			refresh()
		elif id == "garage":
			_open_garage()
		elif id == "shop":
			_open_garage()
			_pick_kind(car_kind)
		elif id == "cup" and g != null:
			cup_pick = clampi(int(g.prefs.cup), 0, Tracks.CUPS.size() - 1)
			_refresh_picks()
		elif g != null:
			_refresh_picks()
		_refresh_garage()

	## The look was switched while a menu is open (the skull on the Landing, Options).
	func skin_changed() -> void:
		if g == null or wall == null:
			return
		_dress()
		if car_world != null:
			car_world.set_skin(g.skin)
			_show_look({})

	## The skin's colours on every drawn part.
	func _dress() -> void:
		var sk := _skull()
		var set_ = get_node_or_null("/root/Settings")
		var still: bool = set_ != null and "reduce_motion" in set_ and set_.reduce_motion
		var id := str(kit.current_screen())
		var base: Color = Tracks.PLACES[_place()].color if id == "track" and g != null else {"modes": Color("ffb648"), "multi": Color("7cc8e8")}.get(id, Color("ffb648"))
		S.tint_wall(wall, base, sk, still)
		S.tint_outdoors(lawn, sk, still)
		for part in [house, rooms, cup_list, track_cards, plates, wear, race_btn, duo_btn, cup_name, car_name, room_name, rule_btn, play_btn, starts["cup"], starts["track"]] + kind_btns:
			part.skull = sk
			part.queue_redraw()
		for id_ in bars:
			for x in bars[id_]:
				x.skull = sk
				x.queue_redraw()
		for id_ in ["modes", "multi"]:
			if screens.has(id_):
				for c in screens[id_].get_children():
					if c is T.PicPanel:
						c.skull = sk

	# ---------- where everything stands ----------

	func layout_extra(s: Vector2) -> void:
		var wide := s.x > s.y * 1.1
		car_box.position = Vector2.ZERO
		car_box.size = s
		_place_landing(s, wide)
		for id in bars:
			var bar = bars[id][0]
			var back = bars[id][1]
			bar.position = Vector2(0, 8.0)
			bar.size = Vector2(s.x, BAR - 8.0)
			bar.left = 104.0
			bar.place()
			back.position = Vector2.ZERO
			back.size = Vector2(104.0, BAR)
			back.queue_redraw()
		var m := 36.0 if wide else 20.0
		var k := clampf((s.y if wide else s.x) / 720.0, 0.7, 1.0)      # large text: fewer units, each one bigger
		var goh := clampf(s.y * 0.15, 98.0 * k, 112.0 * k)      # 48 dp at the least
		var gow := minf(s.x - m * 2.0, 440.0 if wide else 680.0)
		var foot := s.y - goh - (26.0 if wide else 34.0)       # where the big button stands
		# ---- Races / Multiplayer: three photos taped to the wall, a little crooked
		for id in ["modes", "multi"]:
			if not screens.has(id):
				continue
			var ps: Array = screens[id].get_children().filter(func(c): return c is T.PicPanel)
			var top := BAR + 30.0
			var room := Vector2(s.x - m * 2.0, s.y - top - 34.0)
			var gap := 34.0
			for i in ps.size():
				ps[i].tilt = [-0.022, 0.014, -0.012, 0.018][i % 4]
				if wide:
					var w := minf((room.x - gap * (ps.size() - 1)) / ps.size(), room.y * 0.86)
					var h := minf(room.y, w * 1.24)
					var x0 := (s.x - w * ps.size() - gap * (ps.size() - 1)) / 2.0
					ps[i].position = Vector2(x0 + i * (w + gap), top + (room.y - h) / 2.0 + [6.0, -8.0, 10.0, -4.0][i % 4])
					ps[i].size = Vector2(w, h)
				else:
					var h := (room.y - gap * (ps.size() - 1)) / ps.size()
					var w := minf(room.x - 16.0, h * 1.6)
					ps[i].position = Vector2((s.x - w) / 2.0, top + i * (h + gap))
					ps[i].size = Vector2(w, h)
		# ---- House Cups: the house left (upright: above), what the picked room holds beside it
		var st: Control = starts["cup"]
		if wide:
			var hw := minf(s.x * 0.6, (s.y - BAR) * 1.5)
			rooms.position = Vector2(m * 0.5, BAR - 12.0)
			rooms.size = Vector2(hw, s.y - BAR - 6.0)
			var x := m * 0.5 + hw + 26.0
			var w := s.x - x - m
			cup_name.position = Vector2(x, BAR + 14.0)
			cup_name.size = Vector2(w, 62.0)
			cup_info.position = Vector2(x, BAR + 80.0)
			cup_info.size = Vector2(w, 40.0)
			cup_list.position = Vector2(x, BAR + 130.0)
			cup_list.size = Vector2(w + 10.0, foot - BAR - 146.0)
			st.size = Vector2(w, goh)
			st.position = Vector2(x, foot)
		else:
			var hh := minf(s.y * (0.42 if k > 0.95 else 0.36), s.x / 1.38)
			rooms.position = Vector2(m * 0.5, BAR + 6.0)
			rooms.size = Vector2(s.x - m, hh)
			var y := BAR + hh + 26.0
			cup_name.position = Vector2(m, y)
			cup_name.size = Vector2(s.x - m * 2.0, 66.0)
			cup_info.position = Vector2(m, y + 72.0)
			cup_info.size = Vector2(s.x - m * 2.0, 40.0)
			cup_list.position = Vector2(m, y + 122.0)
			cup_list.size = Vector2(s.x - m * 2.0 + 10.0, foot - y - 122.0 - 18.0)
			st.size = Vector2(gow, goh)
			st.position = Vector2((s.x - gow) / 2.0, foot)
		fit(cup_info, 28, cup_info.size.x - 12.0)
		# ---- Course
		var ry := BAR + 10.0
		var aw := minf(s.x / 2.0 - m - 48.0, 300.0)
		room_name.position = Vector2(s.x / 2.0 - aw + 54.0, ry + 8.0)
		room_name.size = Vector2(aw * 2.0 - 108.0, 64.0)
		for i in 2:
			arrows[i].size = Vector2(98, 98)
			arrows[i].position = Vector2(s.x / 2.0 + (i * 2 - 1) * aw - 49.0, ry - 9.0)
		var ruled := _has_rule()
		var opts: float = foot if wide or not ruled else foot - 118.0
		st = starts["track"]
		st.size = Vector2(gow, goh)
		st.position = Vector2(s.x - gow - m if wide and ruled else (s.x - gow) / 2.0, foot)
		var ow := s.x - gow - m * 3.0 if wide else gow
		var oh := goh if wide else 100.0
		rule_btn.size = Vector2(minf(ow, 330.0 if wide else gow), oh)
		rule_btn.position = Vector2(s.x - gow - m - 20.0 - rule_btn.size.x if wide else (s.x - gow) / 2.0, opts)
		trial_info.position = Vector2(m, foot - 8.0 if wide else opts - 60.0)
		trial_info.size = Vector2(rule_btn.position.x - m - 16.0, goh + 20.0) if wide else Vector2(s.x - m * 2.0, 56.0)
		if not wide and pick_mode == "trial":
			opts -= 64.0
		track_cards.position = Vector2(m, ry + 96.0)
		track_cards.size = Vector2(s.x - m * 2.0, opts - ry - 96.0 - 24.0)
		# ---- Garage
		if wide:
			var pw := clampf(s.x * 0.37, 400.0, 540.0)
			wear.position = Vector2(s.x - pw - m, BAR + 14.0)
			wear.size = Vector2(pw, foot - BAR - 26.0)
			shop_door.position = Vector2(s.x - pw - m, foot)
			shop_door.size = Vector2(pw, goh)
		else:
			wear.position = Vector2(m, s.y * 0.44)
			wear.size = Vector2(s.x - m * 2.0, foot - s.y * 0.44 - 18.0)
			shop_door.size = Vector2(gow, goh)
			shop_door.position = Vector2((s.x - gow) / 2.0, foot)
		wear.place()
		# ---- Shop
		var gw: float
		var gx := m
		var gy: float
		var gh: float
		plates.cols = 4 if Unlocks.wares(car_kind).size() > 6 else 3
		plates.rows = 2
		if wide:
			gw = s.x * 0.56 - m
			gy = BAR + 100.0
			gh = s.y - gy - 26.0
			var rx := gx + gw + 40.0
			var rw := s.x - rx - m
			car_btn.size = Vector2(rw, goh)
			car_btn.position = Vector2(rx, foot)
			need_lbl.position = Vector2(rx, foot - 50.0)
			need_lbl.size = Vector2(rw, 40.0)
			car_name.position = Vector2(rx, foot - 50.0 - 68.0)
			car_name.size = Vector2(rw, 60.0)
		else:
			gw = s.x - m * 2.0
			gy = s.y * 0.52
			gh = foot - gy - 18.0
			car_btn.size = Vector2(gow, goh)
			car_btn.position = Vector2((s.x - gow) / 2.0, foot)
			car_name.position = Vector2(m, gy - 100.0 - 44.0 - 66.0)
			car_name.size = Vector2(gw, 60.0)
			need_lbl.position = Vector2(m, gy - 100.0 - 42.0)
			need_lbl.size = Vector2(gw, 38.0)
		var many: bool = plates.pages() > 1
		var kx := 98.0 if many else 0.0
		var kw := (gw - kx * 2.0) / 4.0
		var kfs := 49      # the four words share one size: the longest one's
		for b in kind_btns:
			while kfs > 12 and S.wide(self, b.word, kfs) > kw - 22.0:
				kfs -= 1
		for i in kind_btns.size():
			kind_btns[i].size = Vector2(kw, 98.0)
			kind_btns[i].most = kfs
			kind_btns[i].position = Vector2(gx + kx + i * kw, gy - 100.0)
		for i in 2:
			car_arrows[i].size = Vector2(98, 98)
			car_arrows[i].position = Vector2(gx if i == 0 else gx + gw - 98.0, gy - 100.0)
		plates.position = Vector2(gx, gy)
		plates.size = Vector2(gw, gh)
		plates.open_at(car_i)
		fit(need_lbl, 26, need_lbl.size.x - 12.0)
		_aim()

	func _place_landing(s: Vector2, wide: bool) -> void:
		version_lbl.position = Vector2(s.x - 136.0, s.y - 34.0)
		version_lbl.size = Vector2(120.0, 28.0)
		var cw: float
		var x: float
		var y: float
		var k := clampf(s.y / 720.0, 0.62, 1.0) if wide else 1.0      # large text sideways: fewer units, each one bigger
		var ph := clampf(s.y * 0.17, 112.0 * k, 140.0)
		var bh := 98.0 * k
		if wide:
			var hw := minf(s.x * 0.6, s.y * 1.42)
			house.position = Vector2(s.x * 0.012, s.y * 0.05)
			house.size = Vector2(hw, s.y * 0.91)
			x = hw + s.x * 0.03
			cw = s.x - x - s.x * 0.03
			var th := s.y * 0.3
			title_lbl.text = "MINI\nRACERS"
			title_lbl.position = Vector2(x, s.y * 0.035)
			title_lbl.size = Vector2(cw, th)
			var f: Font = S.font(title_lbl, true)
			var fs := int(th * 0.47)
			while fs > 20 and f.get_string_size("RACERS", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > cw - 24.0:
				fs -= 2
			title_lbl.add_theme_font_size_override("font_size", fs)
			title_lbl.add_theme_constant_override("line_spacing", int(-fs * 0.36))
			y = s.y * 0.37
		else:
			title_lbl.text = "MINI RACERS"
			title_lbl.position = Vector2(s.x * 0.03, 104.0)
			title_lbl.size = Vector2(s.x * 0.94, s.y * 0.1)
			fit(title_lbl, int(s.y * 0.1), title_lbl.size.x - 30.0)
			cw = minf(s.x - 48.0, 640.0)
			x = (s.x - cw) / 2.0
			y = s.y - 40.0 - ph - 100.0 - 104.0 - 40.0
			var top := 104.0 + s.y * 0.1
			house.position = Vector2(8.0, top)
			house.size = Vector2(s.x - 16.0, minf(y - top - 18.0, s.x * 0.82))
			house.position.y = top + maxf(0.0, (y - top - 18.0 - house.size.y) * 0.6)
		title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		title_lbl.add_theme_constant_override("outline_size", int(title_lbl.get_theme_font_size("font_size") * 0.28))
		play_btn.position = Vector2(x, y)
		play_btn.size = Vector2(cw, ph)
		var gap := 14.0
		var rw := (cw - gap) * 0.4      # the second word is the longer one: it gets the wider share
		race_btn.position = Vector2(x, y + ph + 16.0 * k)
		race_btn.size = Vector2(rw, bh)
		duo_btn.position = Vector2(x + rw + gap, y + ph + 16.0 * k)
		duo_btn.size = Vector2(cw - gap - rw, bh)
		var small := minf(98.0 * k, (cw - 36.0) * 0.27)      # the cup and the wheel; the car takes what is left
		for i in icons.get_child_count():
			var b: Control = icons.get_child(i)
			b.custom_minimum_size = Vector2(small, 98.0 * k) if b != garage_btn else Vector2(minf(176.0, cw - 36.0 - small * 2.0), 100.0 * k)
		icons.position = Vector2(x, y + ph + 16.0 * k + bh + (16.0 if not wide else maxf(8.0, (s.y - y - ph - 114.0 * k - 100.0 * k) * 0.4)))
		icons.size = Vector2(cw, 100.0 * k)
