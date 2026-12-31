extends RefCounted

## DEATH menus on the carousel standard (menu-redesign skill, STOCK tier for now -- the flagship pass is M4;
## games/death/MENU_MAP.md), built on the shared base menu_carousel.gd.
## Owner 2026-12-14: the Landing is the owner's picture (games/death/landing_bg.webp: smoky black, the red
## "Death" title top-centre, a skeleton with a grenade on the right) with "the menu on the left half of the
## background image, under the title, in the empty portion". The picture carries the title: no second one
## (the painted title is a TextureRect "TitleArt" cut from the same picture, laid exactly over it).
## Landing: PLAY (= Resume / last battle / next mission), CAMPAIGN, BATTLE, 🏆 ⚙, ← Hub, footer (Viral logo,
## developer, age rating, version, month made). M2 (2026-12-14): CAMPAIGN -> a path of graves across a
## moonlit hill, one per mission (stars on each; tap an open grave to play it). BATTLE -> four doors:
## Easy / Normal / Hard (one, two, three skulls) and 2 Players (a red and a blue skull).
## M3 (2026-12-14): on apps with online tables the fourth BATTLE door is FRIENDS (four skulls in the crew
## colours), opening FRIENDS: SAME PHONE (2 players) / FREE FOR ALL / TEAM UP / JOIN (online_host / online_join).
## Thread: a little skull bounces across each slide as it opens.
## Owner 2026-12-15: "remove that [the bouncing skull] ... add in that smokey haze fog that moves around,
## that's enough of an animation": the thread now draws nothing; every backdrop carries a slow low haze.
## Flagship pass (M4, 2026-12-15): a BATTLE door opens MAP (the battlefield, one map at a time drawn as the
## game shows it: swipe or ◀ ▶, START; the choice is remembered and leaves ⚙ Options); the kit's Records /
## Options / How to Play cards sit on the owner's picture, dimmed.

const Base = preload("res://scripts/games/death/menu_carousel.gd")
const ART := "res://games/death/landing_bg.webp"
const LOGO := "res://games/death/viral_logo.png"
const BRAND := "res://scripts/common/brand.gd"
const ACCENT := Color("e8343a")
const BONE := Color("e9dcc2")
const DIFF := [Color("7dff3a"), Color("ffb020"), Color("ff3a3a")]
const CREWS := [Color("ff4a3a"), Color("4a8cff"), Color("7dff3a"), Color("ffb020")]   # ONLINE door skulls
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
const LEVEL_KEYS := ["cpu1", "cpu2", "cpu3", "2p"]   # (the old BATTLE doors; kept for old saves' last mode)
const QUICK_KEYS := ["quick0", "quick1", "quick2", "quick3"]   # RANDOM QUICK GAME (owner 2026-12-15)
const Campaign = preload("res://scripts/games/death/death_campaign.gd")
const Eng = preload("res://scripts/games/death/death_engine.gd")   # (the MAPS list only)
const THUMBS := "res://games/death/maps/thumbs/%s.webp"           # tools/death_map_thumbs.gd
const STEP := 240.0                                  # plot spacing on the CAMPAIGN cemetery (was 190 before the baked stones)
## Where things sit in the picture (fractions of landing_bg.webp, measured from its pixels):
const TITLE_BOX := Rect2(0.32, 0.015, 0.345, 0.215)   # the painted "Death"
const SKELETON_X := 0.79                              # the middle of the skeleton
const MENU_X := Vector2(0.04, 0.6)                    # the empty smoke left of the skeleton

static func build(kit, home: Control) -> Control:
	# the picture fills the screen: hide the kit's flat Landing backdrop
	var bg := home.get_child(0) if home.get_child_count() > 0 else null
	if bg is ColorRect:
		bg.color = Color(0, 0, 0, 0)
	var m := Menu.new(kit)
	home.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return m

static func options(_kit, _body: VBoxContainer) -> void:
	pass

static func card_look(overlay: Control, title_lbl: Label, nav: Button, color: Color = ACCENT) -> void:
	Base.card_look(overlay, title_lbl, nav, color)
	# flagship: the card sits on the owner's picture, dimmed, the skeleton on the right (not a flat black card)
	# Records gets its own camera (a corner of the picture: the skeleton's legs in the smoke; review round 1)
	var rec := str(TranslationServer.translate("🏆 Records")).to_upper()
	var is_rec: bool = rec.ends_with(title_lbl.text) or title_lbl.text == "RECORDS"
	var bd := Art.new("bg_records" if is_rec else "bg_card")
	bd.name = "Backdrop"
	overlay.add_child(bd)
	overlay.move_child(bd, 0)
	bd.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

static func pause_look(title_lbl: Label, color: Color = ACCENT) -> void:
	Base.pause_look(title_lbl, color)

## The thread motif for the kit's cards (cfg "thread").
static func thread() -> Control:
	return Art.new("thread")

class Menu extends Base:
	var play_btn: Button
	var play_sub: Label
	var doors: Array = []
	var footer: Control
	var heroes := {}
	var title_art: TextureRect
	var _red_only: ShaderMaterial
	var scroll: ScrollContainer
	var path: GravePath
	var stars_lbl: Label
	var map_pick: MapPick
	var map_kw: Label
	var map_key := ""          # the BATTLE door that opened MAP (its START starts that battle); "custom": CREATE GAME
	var create: CreateForm
	var rules_grid: RulesGrid
	var camp_pop: Control
	var pop_go: Button
	var menu_col := Rect2()    # the Landing's menu column (layout_extra); the CAMPAIGN pop-up takes its place

	func accent() -> Color:
		return ACCENT

	func thread_art() -> Control:
		return Art.new("thread")

	func build_screens() -> void:
		var land := add_screen("landing", "landing", _hero("landing"))
		corner(land, "←", kit._on_hub_pressed)
		if ResourceLoader.exists(ART):
			var at := AtlasTexture.new()
			at.atlas = load(ART)
			var ts: Vector2 = at.atlas.get_size()
			at.region = Rect2(TITLE_BOX.position * ts, TITLE_BOX.size * ts)
			title_art = TextureRect.new()
			title_art.name = "TitleArt"
			title_art.texture = at
			title_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			title_art.stretch_mode = TextureRect.STRETCH_SCALE
			title_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
			land.add_child(title_art)
			land.move_child(title_art, 0)   # the ← corner draws over it on narrow screens
		else:
			title(land, "DEATH")
		play_btn = go_button("PLAY", _on_play, 120)
		play_btn.name = "Play"
		land.add_child(play_btn)
		play_sub = kit.label("", 22, INK, false, true)
		play_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		play_btn.add_child(play_sub)
		play_sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		play_sub.offset_top = -36
		play_sub.offset_bottom = -6
		# Owner 2026-12-15: RESUME (if there is one) / CAMPAIGN / RANDOM QUICK GAME / CREATE GAME. Without a
		# saved battle the big button is CAMPAIGN and the CAMPAIGN pill hides (1 + 2 secondaries); with one,
		# three secondaries (the documented exception in MENU_MAP.md).
		var cam := pill(kit.tr("CAMPAIGN"), BONE, 30, 92, false)
		cam.name = "Cpu"   # (node names kept from M1: the layout and MENU_MAP use them)
		kit.role(cam, "primary")
		cam.pressed.connect(_campaign_pop)
		land.add_child(cam)
		var bat := pill(kit.tr("QUICK GAME"), ACCENT, 30, 92, false)
		bat.name = "Two"
		kit.role(bat, "primary")
		bat.pressed.connect(kit.go_screen.bind("cpu"))
		land.add_child(bat)
		var mk := pill(kit.tr("CREATE GAME"), ACCENT, 30, 92, false)
		mk.name = "Create"
		kit.role(mk, "primary")
		mk.pressed.connect(kit.go_screen.bind("create"))
		land.add_child(mk)
		var rec := icon("🏆", kit.show_records)
		rec.name = "Records"
		land.add_child(rec)
		var opt := icon("⚙", kit._show_options)
		opt.name = "Options"
		land.add_child(opt)
		footer = _footer()
		land.add_child(footer)
		# QUICK GAME (was BATTLE; owner 2026-12-15 "Random quick game ... a difficulty slider"): how hard,
		# then a random battle starts at once (death_quick.gd makes the line-up, any map). Four doors.
		# (Before: EASY / NORMAL / HARD / 2 PLAYERS or FRIENDS, each opening the MAP slide.)
		var sc := add_screen("cpu", "setup", _hero("cpu"))
		corner(sc, "←", kit.back_screen)
		title(sc, kit.tr("HOW HARD?"))
		var row := door_row(sc)
		var net: bool = kit.cfg.get("online_ok", false)
		for i in 4:
			doors.append(door(row, kit.tr(["EASY", "NORMAL", "HARD", "INSANE"][i]), Art.new("d%d" % (i if i < 3 else 8)), _start.bind(QUICK_KEYS[i])))
		# CREATE GAME (owner 2026-12-15): crews (people on this phone or computers), their teams and sizes,
		# turn time, crates, the map; ONLINE ("inside create game would be the option to make it multiplayer").
		var cg := add_screen("create", "setup", _hero("create"))
		corner(cg, "←", kit.back_screen)
		title(cg, kit.tr("CREATE GAME"))
		create = CreateForm.new()
		create.name = "Form"
		create.setup(self)
		cg.add_child(create)
		var rs := add_screen("rules", "setup", _hero("rules"))
		corner(rs, "←", kit.back_screen)
		title(rs, kit.tr("RULES"))
		rules_grid = RulesGrid.new()
		rules_grid.name = "Grid"
		rules_grid.setup(self)
		rs.add_child(rules_grid)
		var cgo := go_button("START", _start.bind("custom"), 96)
		cgo.name = "Go"
		cg.add_child(cgo)
		if net:
			var onb := pill(kit.tr("ONLINE"), ACCENT, 28, 96, false)
			onb.name = "Online"
			kit.role(onb, "primary")
			onb.pressed.connect(kit.go_screen.bind("online"))
			cg.add_child(onb)
			var on := add_screen("online", "setup", _hero("online"))
			corner(on, "←", kit.back_screen)
			title(on, kit.tr("ONLINE"))
			var orow := door_row(on)
			# (SAME PHONE moved into CREATE GAME's crews: "Player" crews take turns on this phone)
			# HOST GAME (2026-12-15): this CREATE GAME setup at an online table, friends take its Player crews
			door(orow, kit.tr("HOST GAME"), Art.new("d4"), _online.bind("custom"))
			door(orow, kit.tr("FREE FOR ALL"), Art.new("d5"), _online.bind("ffa"))
			door(orow, kit.tr("TEAM UP"), Art.new("d6"), _online.bind("team"))
			door(orow, kit.tr("JOIN"), Art.new("d7"), _online.bind("join"))
		# MAP: the battlefield (one decision; the map as the game draws it, swipe or ◀ ▶; START).
		map_pick = MapPick.new()
		map_pick.name = "MapPick"
		add_child(map_pick)
		move_child(map_pick, 0)
		map_pick.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		heroes["map"] = map_pick
		map_pick.changed.connect(_on_map_changed)
		var ms := add_screen("map", "setup", map_pick)
		corner(ms, "←", kit.back_screen)
		map_kw = title(ms, kit.tr("ANY MAP"))
		for k in [["Prev", "◀", -1], ["Next", "▶", 1]]:
			var ab := round_button(k[1], 96)
			ab.name = k[0]
			kit.role(ab, "choice")
			ab.pressed.connect(map_pick.go.bind(k[2]))
			ms.add_child(ab)
		ms.add_child(go_button("START", _go_map))
		# CAMPAIGN: the missions as graves along a path (level select: horizontal scroll).
		var cs := add_screen("campaign", "level_select", _hero("campaign"))
		corner(cs, "←", kit.back_screen)
		title(cs, kit.tr("CAMPAIGN"))
		scroll = ScrollContainer.new()
		scroll.name = "Path"
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		cs.add_child(scroll)
		scroll.get_h_scroll_bar().modulate.a = 0.0   # no bar: the path running off the edge shows there is more
		path = GravePath.new()
		path.setup(kit, _on_mission)
		scroll.add_child(path)
		stars_lbl = kit.label("", 28, Color(1.0, 0.82, 0.3), false, true)
		stars_lbl.name = "Stars"
		stars_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stars_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		stars_lbl.add_theme_constant_override("outline_size", 8)
		stars_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cs.add_child(stars_lbl)
		# the CAMPAIGN pop-up on the Landing (owner 2026-12-15: "continue or new"; MISSIONS = the cemetery)
		camp_pop = _build_camp_pop()
		land.add_child(camp_pop)

	func _build_camp_pop() -> Control:
		var pop := Control.new()
		pop.name = "CampPop"
		pop.visible = false
		pop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var dim := Button.new()   # a tap outside closes it
		dim.name = "Dim"
		dim.flat = true
		dim.focus_mode = Control.FOCUS_NONE
		dim.set_meta("sfx", "")
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0.35)
		for st in ["normal", "hover", "pressed", "focus"]:
			dim.add_theme_stylebox_override(st, sb)
		dim.pressed.connect(_close_pop)
		pop.add_child(dim)
		dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var box := VBoxContainer.new()
		box.name = "Box"
		box.add_theme_constant_override("separation", 16)
		pop.add_child(box)
		var head: Label = kit.label(kit.tr("CAMPAIGN"), 48, BONE, false, true)
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		head.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		head.add_theme_constant_override("outline_size", 12)
		box.add_child(head)
		pop_go = pill(kit.tr("CONTINUE"), GO, 40, 110, true)
		pop_go.name = "Continue"
		kit.role(pop_go, "dominant")
		pop_go.pressed.connect(_pop_continue)
		var sub: Label = kit.label("", 20, INK, false, true)
		sub.name = "Sub"
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pop_go.add_child(sub)
		sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		sub.offset_top = -32
		sub.offset_bottom = -6
		box.add_child(pop_go)
		var nb := pill(kit.tr("NEW"), ACCENT, 32, 92, false)
		nb.name = "New"
		kit.role(nb, "primary")
		nb.pressed.connect(_pop_new)
		box.add_child(nb)
		var mb := pill(kit.tr("MISSIONS"), BONE, 26, 80, false)
		mb.name = "Missions"
		kit.role(mb, "primary")
		mb.pressed.connect(_pop_missions)
		box.add_child(mb)
		return pop

	## CAMPAIGN: CONTINUE / NEW / MISSIONS; with nothing played yet it starts Mission 1 straight away.
	func _campaign_pop() -> void:
		var c := _campaign()
		var p: Dictionary = c["progress"]
		if (p.get("stars", {}) as Dictionary).is_empty() and not p.has("run"):
			_start("campaign")
			return
		var n := int(c.get("cont", c["next"]))
		(pop_go.get_node("Sub") as Label).text = kit.tr("Mission %d · %s") % [n + 1, kit.tr(Campaign.mission(n)["name"])]
		camp_pop.visible = true
		_menu_shown(false)
		_layout_pop(size)

	## Owner 2026-12-16 ("hit campaign, and the menu overlaps the original one"): while the CAMPAIGN pop-up
	## is open the Landing's own buttons hide and the pop-up sits in their column.
	func _menu_shown(on: bool) -> void:
		var land: Control = screens["landing"]
		for n in ["Play", "Two", "Create", "Records", "Options"]:
			var c: Control = land.get_node_or_null(n)
			if c != null:
				c.visible = on
		var cb: Control = land.get_node_or_null("Cpu")
		if cb != null:
			cb.visible = on and _has_save()

	func _close_pop() -> void:
		camp_pop.visible = false
		_menu_shown(true)

	func _pop_continue() -> void:
		_close_pop()
		_start("campaign")

	func _pop_new() -> void:
		_close_pop()
		if kit.cfg.has("campaign_new"):
			kit.cfg.campaign_new.call()   # a fresh run: Mission 1 next
		_start("campaign")

	func _pop_missions() -> void:
		_close_pop()
		kit.go_screen("campaign")

	## CREATE GAME: the title, the form in the middle, START + ONLINE at the bottom.
	func _layout_create(s: Vector2, kh: float) -> void:
		if not screens.has("create"):
			return
		var cg: Control = screens["create"]
		var kw: Control = cg.get_node("Keyword")
		kw.position = Vector2(132.0, 40.0)
		kw.size = Vector2(s.x - 264.0, kh * 1.3)
		Base.fit(kw, int(kh), kw.size.x)
		var th: Control = cg.get_node_or_null("Thread")
		if th != null:
			th.size = Vector2.ZERO   # no room for a thread over the form
		var go: Control = cg.get_node("Go")
		var on: Control = cg.get_node_or_null("Online")
		var bw := minf((s.x - 48.0 - (14.0 if on else 0.0)) / (2.0 if on else 1.0), 420.0)
		var by := s.y - 24.0 - 96.0
		var total := bw * (2.0 if on else 1.0) + (14.0 if on else 0.0)
		go.size = Vector2(bw, 96.0)
		go.position = Vector2((s.x - total) / 2.0, by)
		Base.fit(go, 46, bw - 60.0)
		if on:
			on.size = Vector2(bw, 96.0)
			on.position = Vector2(go.position.x + bw + 14.0, by)
		var cn: Control = cg.get_node("Corner")
		var top := maxf(40.0 + kh * 1.3 + 8.0, cn.position.y + cn.size.y + 12.0)   # never under the ← corner
		var fw := minf(s.x - 48.0, 1200.0)
		create.position = Vector2((s.x - fw) / 2.0, top)
		create.size = Vector2(fw, maxf(by - 16.0 - top, 120.0))
		if screens.has("rules"):   # RULES: the title, the eight buttons under it
			var rsc: Control = screens["rules"]
			var rkw: Control = rsc.get_node("Keyword")
			rkw.position = Vector2(132.0, 40.0)
			rkw.size = Vector2(s.x - 264.0, kh * 1.3)
			Base.fit(rkw, int(kh), rkw.size.x)
			var rth: Control = rsc.get_node_or_null("Thread")
			if rth != null:
				rth.size = Vector2.ZERO
			rules_grid.position = Vector2((s.x - fw) / 2.0, top + 12.0)
			rules_grid.size = Vector2(fw, maxf(s.y - 24.0 - top - 12.0, 120.0))
			var rcols := 4 if fw >= 1100.0 else 2
			if rules_grid.grid.columns != rcols:
				rules_grid.rebuild()
		var cols := 2 if fw >= 1100.0 else 1
		var g: GridContainer = create.box.get_child(0) if create.box.get_child_count() > 0 else null
		if g != null and g.columns != cols:
			create.rebuild()

	func _layout_pop(s: Vector2) -> void:
		if camp_pop == null:
			return
		var box: Control = camp_pop.get_node("Box")
		var col := menu_col if menu_col.size.x > 0.0 else Rect2(24.0, 24.0, s.x - 48.0, s.y - 48.0)
		var w := minf(col.size.x, 520.0)
		box.size = Vector2(w, 0)
		box.reset_size()
		box.size.x = w
		var bh := box.get_combined_minimum_size().y
		box.position = Vector2(col.position.x + (col.size.x - w) / 2.0,
				maxf(col.position.y, col.position.y + (col.size.y - bh) / 2.0))
		Base.fit(pop_go, 40, w - 60.0)
		if kit.has_method("dress_play"):
			kit.dress_play(pop_go)   # §9.8a: the coffin, like the Landing

	func _on_mission(i: int) -> void:
		if kit.cfg.has("pick_mission"):
			kit.cfg.pick_mission.call(i)
		_start("campaign")

	func _to_map(k: String) -> void:
		map_key = k
		kit.go_screen("map")

	func _go_map() -> void:
		if kit.cfg.has("pick_map"):
			kit.cfg.pick_map.call(map_pick.sel)   # 0 = any map, 1.. = MAPS + 1 (remembered)
		if map_key == "custom":   # CREATE GAME's map: back to the form
			kit.back_screen()
			return
		_start(map_key if map_key != "" else "cpu2")

	func _on_map_changed() -> void:
		map_kw.text = map_pick.name_of(kit)
		Base.fit(map_kw, int(minf(size.y * 0.1, 96.0)), map_kw.size.x)

	func _online(k: String) -> void:
		if k == "join":
			kit.cfg["online_join"].call()
		else:
			kit.cfg["online_host"].call(k)

	func _campaign() -> Dictionary:
		return kit.cfg.campaign.call() if kit.cfg.has("campaign") else {"progress": {"stars": {}}, "next": 0}

	func _centre_current() -> void:
		scroll.scroll_horizontal = int(maxf(0.0, path.node_pos(path.cur).x - scroll.size.x / 2.0))

	func _hero(id: String) -> Control:
		var h := Art.new("bg_" + id)
		heroes[id] = h
		add_child(h)
		move_child(h, 0)
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		return h

	## Viral skull logo + "Viral · Ages 7+ · v1 · Dec 2026": small, at the bottom of the menu column.
	func _footer() -> Control:
		var row := HBoxContainer.new()
		row.name = "Footer"
		row.alignment = BoxContainer.ALIGNMENT_BEGIN
		row.add_theme_constant_override("separation", 10)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if ResourceLoader.exists(LOGO):
			var tex := TextureRect.new()
			tex.texture = load(LOGO)
			tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tex.custom_minimum_size = Vector2(36, 36)
			tex.modulate = Color(1, 1, 1, 0.8)
			tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(tex)
		var l: Label = kit.label(_footer_text(), 18, Color(0.85, 0.82, 0.8, 0.85), false, false)
		l.name = "FooterText"
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		l.add_theme_constant_override("outline_size", 6)
		row.add_child(l)
		return row

	func _footer_text() -> String:
		var parts: Array = []
		if ResourceLoader.exists(BRAND):
			parts.append(str(load(BRAND).DEVELOPER))
		var cat: Node = kit.get_node_or_null("/root/Catalog")
		var game: Dictionary = cat.get_game("death") if cat != null and cat.has_method("get_game") else {}
		if cat != null and cat.has_method("rating_text"):
			var r := str(cat.rating_text(game))
			if r != "":
				parts.append(r)
		else:
			parts.append(kit.tr("Ages %d+") % 7)
		var v := 0
		if cat != null and cat.has_method("local_version"):
			v = int(cat.local_version("death"))
		if v <= 0:
			v = int(game.get("version", 0))
		if v > 0:
			parts.append("v%d" % v)
		var added := str(game.get("added", "2026-12-14"))  # the game's first release (manifest "added")
		var bits := added.split("-")
		if bits.size() >= 2 and bits[1].is_valid_int():
			parts.append("%s %s" % [kit.tr(MONTHS[clampi(bits[1].to_int(), 1, 12) - 1]), bits[0]])
		return " · ".join(parts)

	func on_screen(id: String) -> void:
		super(id)
		for k in heroes:
			(heroes[k] as Control).visible = k == id or (id == "" and k == "landing")
		if id == "" or id == "landing":
			refresh()
		if id == "cpu":
			var last := str(kit._last_mode().get("key", "quick1"))
			for i in doors.size():
				mark(doors[i], QUICK_KEYS[i] == last)
		if id == "create" and create != null:
			create.rebuild()
		if id == "rules" and rules_grid != null:
			rules_grid.rebuild()
		if camp_pop != null:
			camp_pop.visible = false
		if id == "map":
			# from CREATE GAME the slide only picks the map (review 2026-12-15): OK, back to the form
			(screens["map"].get_node("Start") as Button).text = kit.tr("OK") if map_key == "custom" else kit.tr("START")
			map_pick.set_sel(int(kit.cfg.map_choice.call()) + 1 if kit.cfg.has("map_choice") else 0)
			_on_map_changed()
		if id == "campaign":
			var c := _campaign()
			path.rebuild(c["progress"], int(c["next"]))
			stars_lbl.text = "★ %d / %d" % [Campaign.total_stars(c["progress"]), Campaign.count() * 3]
			call_deferred("_centre_current")

	func set_active(on: bool) -> void:
		if on:
			on_screen("landing")

	func _mode(k: String) -> Dictionary:
		for m in kit.cfg.get("modes", []):
			if str(m.get("key", "")) == k:
				return m
		return {}

	func _start(k: String) -> void:
		var m := _mode(k)
		if not m.is_empty():
			kit.start_mode(m)

	func _has_save() -> bool:
		return kit.cfg.has("resume") and FileAccess.file_exists(str(kit.cfg.get("save_path", "")))

	## The big button: RESUME the saved battle, else CAMPAIGN (its pop-up: CONTINUE / NEW / MISSIONS).
	## (Before 2026-12-15 it was PLAY: the saved battle, else the last kind of battle, else the campaign.)
	func _on_play() -> void:
		if _has_save():
			kit._on_resume()
		else:
			_campaign_pop()

	func _mode_name(k: String) -> String:
		if k.begins_with("quick"):
			return kit.tr("Quick game · %s") % kit.tr(["Easy", "Normal", "Hard", "Insane"][clampi(int(k.substr(5)), 0, 3)])
		match k:
			"custom": return kit.tr("Custom game")
			"cpu1": return kit.tr("vs Computer · Easy")
			"cpu3": return kit.tr("vs Computer · Hard")
			"2p": return kit.tr("2 Players")
			"cpu2": return kit.tr("vs Computer · Normal")
		var n := int(_campaign()["next"])
		return kit.tr("Mission %d · %s") % [n + 1, kit.tr(Campaign.mission(n)["name"])]

	func refresh() -> void:
		if play_btn == null:
			return
		var resume := _has_save()
		play_btn.text = kit.tr("RESUME") if resume else kit.tr("CAMPAIGN")
		if resume and kit.cfg.has("resume_text"):
			play_sub.text = str(kit.cfg.resume_text.call())
		else:
			play_sub.text = _mode_name("campaign")
		var cam_b: Control = screens["landing"].get_node_or_null("Cpu")
		if cam_b != null and cam_b.visible != resume:
			cam_b.visible = resume   # without a saved battle the big button is the campaign
			_layout()
		if footer != null:
			(footer.get_node("FooterText") as Label).text = _footer_text()

	func layout_extra(s: Vector2) -> void:
		var land: Control = screens["landing"]
		var ar := Rect2(Vector2.ZERO, s)
		if title_art != null:
			ar = Art.landing_rect(s, title_art.texture.atlas)
			title_art.position = ar.position + TITLE_BOX.position * ar.size
			title_art.size = TITLE_BOX.size * ar.size
			title_art.material = null
			if s.x < s.y:   # upright: the painted title across the top, over the skeleton
				if _red_only == null:   # only its red letters, not the smoke round them
					var sh := Shader.new()
					sh.code = "shader_type canvas_item;\nvoid fragment() {\n\tvec4 c = texture(TEXTURE, UV);\n\tc.a *= smoothstep(0.05, 0.3, c.r - max(c.g, c.b));\n\tCOLOR = c;\n}\n"
					_red_only = ShaderMaterial.new()
					_red_only.shader = sh
				title_art.material = _red_only
				var tw := s.x * 0.76
				title_art.size = Vector2(tw, tw * title_art.texture.get_height() / title_art.texture.get_width())
				title_art.position = Vector2((s.x - tw) / 2.0, s.y * 0.1)
		# the menu column: the empty smoke left of the skeleton, under the painted title
		var left := maxf(ar.position.x + ar.size.x * MENU_X.x, 24.0)
		var right := minf(ar.position.x + ar.size.x * MENU_X.y, s.x * 0.62)
		var colw := minf(right - left, 560.0)
		var cx := (left + right - colw) / 2.0
		var top := (TITLE_BOX.end.y * s.y) + 12.0
		var cn: Control = land.get_node("Corner")
		if cx < cn.position.x + cn.size.x + 8.0:
			top = maxf(top, cn.position.y + cn.size.y + 12.0)   # never under the ← corner (text 1.4)
		var c: Button = land.get_node("Cpu")
		var t: Button = land.get_node("Two")
		var mk: Button = land.get_node("Create")
		var rec: Control = land.get_node("Records")
		var opt: Control = land.get_node("Options")
		var foot_h := 44.0
		var bottom := s.y - foot_h - 18.0
		if s.x < s.y:   # upright (a narrow PC window): the menu across the bottom, over the skeleton's legs
			colw = minf(s.x - 48.0, 640.0)
			cx = (s.x - colw) / 2.0
			var rows: float = maxf(84.0, play_btn.get_combined_minimum_size().y) + 72.0 + rec.size.y + 28.0
			if c.visible:
				rows += rec.size.y + 14.0
			top = minf(s.y * 0.65, bottom - rows)
		menu_col = Rect2(cx, top, colw, bottom - top)
		if camp_pop != null and camp_pop.visible:
			_layout_pop(s)
		# heights shrink to the room left (text 1.4 shrinks the canvas), never under a 48 dp tap target
		# with a saved battle: CAMPAIGN shares the 🏆 ⚙ row (review 2026-12-15: a row of its own pushed the
		# icons off the bottom at text 1.4), QUICK GAME | CREATE GAME under it; else QUICK | CREATE, then 🏆 ⚙
		var room := bottom - top - rec.size.y - 2.0 * 14.0
		var hp := clampf(room * 0.55, 84.0, 130.0)
		hp = maxf(hp, play_btn.get_combined_minimum_size().y)
		var hs := clampf(room - hp, 72.0, 96.0)   # (after RESUME's own minimum: text 1.4 grows it)
		var y := top
		play_btn.custom_minimum_size.y = hp
		play_btn.size = Vector2(colw, hp)
		play_btn.position = Vector2(cx, y)
		Base.fit(play_btn, 46, colw - 60.0)
		y += hp + 14.0
		var half := (colw - 14.0) / 2.0
		if c.visible:
			var cw := colw - 2.0 * (rec.size.x + 14.0)
			c.custom_minimum_size.y = rec.size.y
			c.size = Vector2(cw, rec.size.y)
			Base.fit(c, 30, cw - 52.0)
			c.position = Vector2(cx, y)
			rec.position = Vector2(cx + cw + 14.0, y)
			opt.position = Vector2(rec.position.x + rec.size.x + 14.0, y)
			y += rec.size.y + 14.0
		for b in [t, mk]:
			b.custom_minimum_size.y = hs
			b.size = Vector2(half, hs)
			Base.fit(b, 30, half - 52.0)
		var fs := mini(t.get_theme_font_size("font_size"), mk.get_theme_font_size("font_size"))
		for b in [t, mk]:
			b.add_theme_font_size_override("font_size", fs)   # the pair in one size
		t.position = Vector2(cx, y)
		mk.position = Vector2(cx + half + 14.0, y)
		y += hs + 14.0
		var fw := maxf(colw, 300.0)
		footer.position = Vector2(cx, s.y - foot_h - 10.0)
		if not c.visible:
			rec.position = Vector2(cx, y)
			opt.position = Vector2(cx + rec.size.x + 20.0, y)
		if s.x >= s.y and not c.visible and y + rec.size.y > footer.position.y - 4.0:
			# no room under the icons (text 1.4): the footer sits beside them
			var fx := opt.position.x + opt.size.x + 20.0
			fw = maxf(cx + colw - fx, 160.0)
			footer.position = Vector2(fx, y + (rec.size.y - foot_h) / 2.0)
		footer.size = Vector2(fw, foot_h)
		var ft := footer.get_node_or_null("FooterText")
		if ft != null:
			Base.fit(ft, 18, fw - 50.0)
		# HOW HARD?: the doors sit low, the skeleton's grenade shows between the title and the doors
		var kh := minf(s.y * 0.1, 96.0)
		var kw: Control = screens["cpu"].get_node("Keyword")
		kw.position = Vector2(132.0, 40.0)
		kw.size = Vector2(s.x - 264.0, kh * 1.3)
		Base.fit(kw, int(kh), kw.size.x)
		var th: Control = screens["cpu"].get_node_or_null("Thread")
		if th != null:
			th.position = Vector2(s.x * 0.3, 40.0 + kh * 1.3 + 4.0)
			th.size = Vector2(s.x * 0.4, s.y * 0.1)
		_layout_pop(s)
		_layout_create(s, kh)
		# CAMPAIGN: the path fills the middle band, the star total under it
		var cs: Control = screens["campaign"]
		var ckw: Control = cs.get_node("Keyword")
		ckw.position = Vector2(132.0, 40.0)
		ckw.size = Vector2(s.x - 264.0, kh * 1.3)
		Base.fit(ckw, int(kh), ckw.size.x)
		var cth: Control = cs.get_node_or_null("Thread")
		if cth != null:
			cth.position = Vector2(s.x * 0.3, 40.0 + kh * 1.3 + 4.0)
			cth.size = Vector2(s.x * 0.4, s.y * 0.08)
		var ptop := 40.0 + kh * 1.3 + s.y * 0.08 + 8.0
		# with vertical scrolling off the ScrollContainer is at least as tall as the path's minimum: drop that
		# first (a taller first layout would otherwise stick), size the scroll, then give the path its height
		path.custom_minimum_size = Vector2(STEP * Campaign.count() + 260.0, 0.0)
		scroll.position = Vector2(0, ptop)
		scroll.size = Vector2(s.x, s.y - ptop - 64.0)
		path.custom_minimum_size.y = scroll.size.y
		stars_lbl.position = Vector2(0, s.y - 58.0)
		stars_lbl.size = Vector2(s.x, 44)
		for id in ["cpu", "online"]:
			if not screens.has(id):
				continue
			var row: Control = screens[id].get_node("Doors")
			var dw := minf(s.x - 48.0, 1100.0)
			row.size = Vector2(dw, s.y * 0.42)
			row.position = Vector2((s.x - dw) / 2.0, s.y * 0.5)
			for b in row.get_children():
				b.custom_minimum_size.y = s.y * 0.42
		# MAP: the picture between the title and START, the arrows beside it, the skull hops under it
		var ms: Control = screens["map"]
		var mkw: Control = ms.get_node("Keyword")
		mkw.position = Vector2(132.0, 40.0)
		mkw.size = Vector2(s.x - 264.0, kh * 1.3)
		Base.fit(mkw, int(kh), mkw.size.x)
		var go: Control = ms.get_node("Start")
		var gy := maxf(s.y * 0.7, s.y - 24.0 - 110.0)
		go.size = Vector2(minf(s.x - 48.0, 560.0), 110.0)
		go.position = Vector2((s.x - go.size.x) / 2.0, gy)
		var ctop := 40.0 + kh * 1.3 + 8.0
		var cbot := gy - 44.0
		var arrow: Control = ms.get_node("Prev")
		var cw := minf((cbot - ctop) * 2.0, s.x - 2.0 * (arrow.size.x + 56.0))
		var card := Rect2((s.x - cw) / 2.0, ctop + ((cbot - ctop) - cw / 2.0) / 2.0, cw, cw / 2.0)
		map_pick.card = card
		map_pick.queue_redraw()
		ms.get_node("Prev").position = Vector2(maxf(24.0, card.position.x - arrow.size.x - 24.0), card.get_center().y - arrow.size.y / 2.0)
		ms.get_node("Next").position = Vector2(minf(s.x - 24.0 - arrow.size.x, card.end.x + 24.0), card.get_center().y - arrow.size.y / 2.0)
		var mth: Control = ms.get_node_or_null("Thread")
		if mth != null:
			mth.position = Vector2(s.x * 0.35, card.end.y + 2.0)
			mth.size = Vector2(s.x * 0.3, maxf(gy - card.end.y - 4.0, 24.0))
		if screens.has("online"):
			var okw: Control = screens["online"].get_node("Keyword")
			okw.position = Vector2(132.0, 40.0)
			okw.size = Vector2(s.x - 264.0, kh * 1.3)
			Base.fit(okw, int(kh), okw.size.x)
			var oth: Control = screens["online"].get_node_or_null("Thread")
			if oth != null:
				oth.position = Vector2(s.x * 0.3, 40.0 + kh * 1.3 + 4.0)
				oth.size = Vector2(s.x * 0.4, s.y * 0.1)

## CREATE GAME (owner 2026-12-15): the crews in two columns (each: team, who plays it, its size, ✕),
## + ADD CREW, then turn time / crates / map in one row. The rules that left ⚙ Options live here.
## Every change goes straight to the game (cfg custom_set) and is remembered.
class CreateForm extends ScrollContainer:
	var m   # the Menu
	var box: VBoxContainer
	var row_h := 96.0   # 48 dp tap targets (MENU008)
	const WHO := ["human", "cpu1", "cpu2", "cpu3"]
	const TURNS := [30, 45, 60]

	func setup(menu) -> void:
		m = menu
		horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO   # only at big text sizes, when it can't fit
		box = VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_constant_override("separation", 14)
		add_child(box)

	func _read() -> Dictionary:
		return m.kit.cfg.custom_get.call() if m.kit.cfg.has("custom_get") else \
				{"crews": [{"who": "human", "team": 0, "size": 3}, {"who": "cpu2", "team": 1, "size": 3}], "map": -1, "turn": 45, "crates": true, "max": 6}

	func _write(k: String, v) -> void:
		if m.kit.cfg.has("custom_set"):
			m.kit.cfg.custom_set.call(k, v)
		call_deferred("rebuild")   # (not inside the pressed button's own signal: rebuild frees it)

	func _who_text(w: String) -> String:
		match w:
			"human": return "👤 " + m.kit.tr("Player")
			"cpu1": return "🤖 " + m.kit.tr("Easy")
			"cpu3": return "🤖 " + m.kit.tr("Hard")
		return "🤖 " + m.kit.tr("Normal")

	func rebuild() -> void:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
		var d := _read()
		var crews: Array = (d["crews"] as Array).duplicate(true)
		var grid := GridContainer.new()
		grid.columns = 2 if size.x >= 1100.0 else 1
		grid.add_theme_constant_override("h_separation", 24)
		grid.add_theme_constant_override("v_separation", 12)
		box.add_child(grid)
		for i in crews.size():
			grid.add_child(_crew_row(crews, i))
		if crews.size() < int(d.get("max", 6)):
			var add: Button = m.pill(m.kit.tr("+ ADD CREW"), BONE, 26, row_h, false)
			add.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			m.kit.role(add, "choice")
			add.pressed.connect(_add_crew.bind(crews))
			grid.add_child(add)
		var rules := HBoxContainer.new()
		rules.add_theme_constant_override("separation", 14)
		box.add_child(rules)
		# (Turn and Crates moved to the RULES screen with the other factors, 2026-12-15)
		var mi := int(d.get("map", -1))
		var mname: String = m.kit.tr("Any map") if mi < 0 else m.kit.tr(str(Eng.MAPS[clampi(mi, 0, Eng.MAPS.size() - 1)]["name"]))
		var mb: Button = m.pill(m.kit.tr("Map: %s") % mname, ACCENT, 26, row_h, false)
		mb.pressed.connect(_to_map)
		var rb: Button = m.pill(m.kit.tr("RULES ▸"), BONE, 26, row_h, false)
		rb.pressed.connect(m.kit.go_screen.bind("rules"))
		for b in [mb, rb]:
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.clip_text = true
			m.kit.role(b, "choice")
			rules.add_child(b)
		mb.size_flags_stretch_ratio = 1.6

	func _crew_row(crews: Array, i: int) -> Control:
		var c: Dictionary = crews[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var team := clampi(int(c.get("team", 0)), 0, 3)
		var tb: Button = m.pill("ABCD"[team], CREWS[team], 34, row_h, true)
		tb.custom_minimum_size.x = row_h
		tb.tooltip_text = m.kit.tr("Team")
		tb.pressed.connect(_change.bind(crews, i, "team", (team + 1) % 4))
		row.add_child(tb)
		var w := str(c.get("who", "cpu2"))
		var wb: Button = m.pill(_who_text(w), BONE if w == "human" else ACCENT, 24, row_h, false)
		wb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wb.clip_text = true
		wb.pressed.connect(_change.bind(crews, i, "who", WHO[(WHO.find(w) + 1) % WHO.size()]))
		row.add_child(wb)
		var n := clampi(int(c.get("size", 3)), 1, 4)
		# the crew's size: one button, each tap one more skeleton (4 -> 1); was − 💀3 + (too small at 48 dp)
		var sz: Button = m.pill("💀 %d" % n, BONE, 28, row_h, false)
		sz.custom_minimum_size.x = 132
		sz.pressed.connect(_change.bind(crews, i, "size", n % 4 + 1))
		row.add_child(sz)
		var x: Button = m.round_button("✕", row_h)
		x.disabled = crews.size() <= 2
		x.pressed.connect(_remove.bind(crews, i))
		row.add_child(x)
		for b in [tb, wb, sz, x]:
			m.kit.role(b, "choice")
		return row

	func _change(crews: Array, i: int, k: String, v) -> void:
		crews[i][k] = v
		_write("crews", crews)

	func _remove(crews: Array, i: int) -> void:
		crews.remove_at(i)
		_write("crews", crews)

	func _add_crew(crews: Array) -> void:
		var used := {}
		for c in crews:
			used[int(c.get("team", 0))] = true
		var team := 1
		for k in 4:
			if not used.has(k):
				team = k
				break
		crews.append({"who": "cpu2", "team": team, "size": 3})
		_write("crews", crews)

	func _to_map() -> void:
		m.map_key = "custom"
		m.kit.go_screen("map")

## RULES (CREATE GAME, owner 2026-12-15: "the turn times ... crates, etc. and other factors of the game"):
## eight buttons, each tap the next choice: turn time, crates, health, wind, the sea rising, fossil skulls,
## weapons, ammo; since 2026-12-16 also the sky (random / night / dusk / gloom) and fog (light / thick / off).
## Remembered with the crews (cfg custom_get / custom_set).
class RulesGrid extends ScrollContainer:
	var m
	var grid: GridContainer
	const ORDER := ["turn", "crates", "hp", "wind", "sea", "relics", "weapons", "ammo", "sky", "fog"]
	const CHOICES := {"turn": [30, 45, 60], "crates": [true, false], "hp": [50, 100, 150, 200], "wind": [0, 1, 2],
			"sea": [10, 20, 30, 0], "relics": [true, false], "weapons": ["all", "basic"], "ammo": [1, 2],
			"sky": ["random", "night", "dusk", "gloom"], "fog": [1, 2, 0]}

	func setup(menu) -> void:
		m = menu
		horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO   # only at big text sizes
		grid = GridContainer.new()
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 16)
		grid.add_theme_constant_override("v_separation", 16)
		add_child(grid)

	func _text(k: String, v) -> String:
		var t: Callable = m.kit.tr
		match k:
			"turn": return t.call("Turn: %d s") % int(v)
			"crates": return t.call("Crates: On") if v else t.call("Crates: Off")
			"hp": return t.call("Health: %d") % int(v)
			"wind": return t.call(["Wind: Off", "Wind: Normal", "Wind: Strong"][int(v)])
			"sea": return t.call("Sea rises: never") if int(v) == 0 else t.call("Sea rises: turn %d") % int(v)
			"relics": return t.call("Fossil skulls: On") if v else t.call("Fossil skulls: Off")
			"weapons": return t.call("Weapons: All") if str(v) == "all" else t.call("Weapons: Basic")
			"sky": return t.call({"random": "Sky: Random", "night": "Sky: Night", "dusk": "Sky: Dusk", "gloom": "Sky: Gloom"}.get(str(v), "Sky: Random"))
			"fog": return t.call(["Fog: Off", "Fog: Light", "Fog: Thick"][clampi(int(v), 0, 2)])
		return t.call("Ammo: Double") if int(v) == 2 else t.call("Ammo: Normal")

	func rebuild() -> void:
		for c in grid.get_children():
			grid.remove_child(c)
			c.queue_free()
		var d: Dictionary = m.kit.cfg.custom_get.call() if m.kit.cfg.has("custom_get") else {}
		grid.columns = 4 if size.x >= 1100.0 else 2
		for k in ORDER:
			var ch: Array = CHOICES[k]
			var v = d.get(k, ch[0])
			if typeof(v) == TYPE_FLOAT:
				v = int(v)
			var i := maxi(0, ch.find(v))
			var b: Button = m.pill(_text(k, ch[i]), ACCENT, 26, 96, false)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.clip_text = true
			m.kit.role(b, "choice")
			b.pressed.connect(_next.bind(k, ch[(i + 1) % ch.size()]))
			grid.add_child(b)

	func _next(k: String, v) -> void:
		if m.kit.cfg.has("custom_set"):
			m.kit.cfg.custom_set.call(k, v)
		call_deferred("rebuild")   # (not inside the pressed button's own signal)

## Menu pictures: "bg_landing" (the owner's picture, fitted), "bg_cpu" (the same picture, the camera moved
## in on the skeleton and its grenade, darkened under the doors), "thread" (a little skull bounces across),
## "d0".."d2" (difficulty doors: one, two, three skulls glaring in the level's colour).
class Art extends Control:
	var kind := ""
	var t := 0.0
	var tex: Texture2D = null

	func _init(k: String) -> void:
		kind = k
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if k == "bg_online" and ResourceLoader.exists(THUMBS % "twin_crypts"):
			tex = load(THUMBS % "twin_crypts")   # FRIENDS: a battlefield with both crews standing on it
		elif k.begins_with("bg_") and ResourceLoader.exists(ART):
			tex = load(ART)

	## Where the picture lands on a screen of size s: fit to the height; a screen narrower than the picture
	## keeps its right side (the skeleton), a wider one centres it and fades its edges into black.
	## The Landing's picture: as art_rect, but on an upright screen smaller, lower and centred on the skeleton,
	## so the whole painted title fits above it (2026-12-30; before, there was no title and no room for the menu).
	static func landing_rect(s: Vector2, tex: Texture2D) -> Rect2:
		if s.x >= s.y:
			return art_rect(s, tex)
		var ph := s.y * 0.8
		var pw := ph * tex.get_width() / tex.get_height()
		return Rect2(s.x * 0.5 - pw * SKELETON_X, s.y * 0.19, pw, ph)

	static func art_rect(s: Vector2, tex: Texture2D) -> Rect2:
		var ts := tex.get_size()
		var k := s.y / ts.y
		var w := ts.x * k
		var x0 := s.x - w if w >= s.x else (s.x - w) / 2.0
		return Rect2(x0, 0, w, s.y)

	func _ready() -> void:
		visibility_changed.connect(_restart)
		resized.connect(queue_redraw)

	func _restart() -> void:
		if not kind.begins_with("bg_"):   # the haze keeps drifting, no jump when a screen comes back
			t = 0.0
		queue_redraw()

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		if kind.begins_with("d") or kind.begins_with("bg_"):   # doors breathe, backdrops' haze drifts
			t += delta
			queue_redraw()

	func _draw() -> void:
		var s := size
		if s.x <= 1.0:
			return
		if kind == "bg_landing":
			_landing(s)
		elif kind == "bg_cpu":
			_zoomed(s)
		elif kind == "bg_online":
			_field(s)
		elif kind == "bg_campaign":
			_night(s)
		elif kind == "bg_card" or kind == "bg_create" or kind == "bg_rules":   # (CREATE GAME: the card backdrop, quiet behind a form)
			_card(s)
		elif kind == "bg_records":
			_records(s)
		elif kind == "thread":
			pass   # was _thread(s), the bouncing skull (owner 2026-12-15: removed)
		else:
			_door(s, int(kind.substr(1)))
		if kind.begins_with("bg_"):
			_haze(s, 0.55 if kind in ["bg_card", "bg_records", "bg_create", "bg_rules"] else 1.0)

	## A smoky haze drifting slowly along the lower half of every menu screen (owner 2026-12-15).
	## Soft blobs from one small texture: ~8 cheap draws a frame.
	func _haze(s: Vector2, strength: float) -> void:
		var span := s.x * 1.8
		for q in 8:
			var h := fposmod(sin(float(q) * 12.9898 + 1.7) * 43758.5453, 1.0)
			var h2 := fposmod(sin(float(q) * 78.233 + 0.3) * 12345.678, 1.0)
			var w := s.x * (0.45 + 0.4 * h2)
			var x := fposmod(h * span + t * (7.0 + 8.0 * h2), span) - s.x * 0.4
			var y := s.y * (0.62 + 0.3 * h) + sin(t * 0.21 + q * 1.9) * s.y * 0.025
			var a := (0.11 + 0.07 * h2) * strength * (0.75 + 0.25 * sin(t * 0.33 + q * 2.3))
			draw_texture_rect(_haze_tex(), Rect2(x - w / 2.0, y - s.y * 0.09, w, s.y * 0.18), false, Color(0.78, 0.76, 0.86, a))

	static var _soft: Texture2D = null
	static func _haze_tex() -> Texture2D:
		if _soft == null:
			var gr := Gradient.new()
			gr.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
			gr.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.4), Color(1, 1, 1, 0)])
			var gt := GradientTexture2D.new()
			gt.gradient = gr
			gt.fill = GradientTexture2D.FILL_RADIAL
			gt.fill_from = Vector2(0.5, 0.5)
			gt.fill_to = Vector2(1.0, 0.5)
			gt.width = 128
			gt.height = 128
			_soft = gt
		return _soft

	func _landing(s: Vector2) -> void:
		draw_rect(Rect2(Vector2.ZERO, s), Color.BLACK)
		if tex == null:
			return
		# var r: Rect2 = art_rect(s, tex)
		var r: Rect2 = landing_rect(s, tex)
		draw_texture_rect(tex, r, false)
		if s.x < s.y:
			# the title painted in the picture is drawn whole at the top instead: its cut half goes black here
			var cut := r.position + Vector2(TITLE_BOX.end.x, TITLE_BOX.end.y + 0.02) * r.size
			draw_rect(Rect2(0, 0, cut.x, cut.y), Color.BLACK)
			var off := Color(0, 0, 0, 0)
			var fx := r.size.x * 0.012   # its edges melt into the smoke: right (up to the grenade's ring), below, and the picture's top
			var fy := r.size.y * 0.12
			draw_polygon(PackedVector2Array([Vector2(cut.x, 0), Vector2(cut.x + fx, 0), Vector2(cut.x + fx, cut.y), cut]), PackedColorArray([Color.BLACK, off, off, Color.BLACK]))
			draw_polygon(PackedVector2Array([Vector2(0, cut.y), cut, Vector2(cut.x, cut.y + fy), Vector2(0, cut.y + fy)]), PackedColorArray([Color.BLACK, Color.BLACK, off, off]))
			draw_polygon(PackedVector2Array([cut, Vector2(cut.x + fx, cut.y), Vector2(cut.x, cut.y + fy)]), PackedColorArray([Color.BLACK, off, off]))
			draw_polygon(PackedVector2Array([Vector2(0, r.position.y), Vector2(s.x, r.position.y), Vector2(s.x, r.position.y + fy * 0.6), Vector2(0, r.position.y + fy * 0.6)]), PackedColorArray([Color.BLACK, Color.BLACK, off, off]))
			var y0 := s.y * 0.58   # black melts in under the menu
			var dim := Color(0, 0, 0, 0.85)
			draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(s.x, y0), Vector2(s.x, s.y * 0.8), Vector2(0, s.y * 0.8)]), PackedColorArray([Color(dim, 0.0), Color(dim, 0.0), dim, dim]))
			draw_rect(Rect2(0, s.y * 0.8, s.x, s.y * 0.2), dim)
			return
		# a wider screen than the picture: its edges melt into the black (one smooth gradient each side)
		if r.position.x > 0.0:
			var fw := r.size.x * 0.08
			draw_texture_rect(_fade(0), Rect2(r.position.x, 0, fw, s.y), false)
			draw_texture_rect(_fade(1), Rect2(r.end.x - fw, 0, fw, s.y), false)

	var _fades: Array = []

	## 0: black -> clear, left to right; 1: the mirror.
	func _fade(i: int) -> GradientTexture2D:
		if _fades.is_empty():
			for k in 2:
				var gr := Gradient.new()
				gr.set_color(k, Color(0, 0, 0, 1))
				gr.set_color(1 - k, Color(0, 0, 0, 0))
				var gt := GradientTexture2D.new()
				gt.gradient = gr
				gt.width = 256
				gt.height = 4
				_fades.append(gt)
		return _fades[i]

	## The kit's cards (Records, Options, How to Play): the picture dimmed, the skeleton on the right, black
	## melting in from the left where the card's text runs.
	func _card(s: Vector2) -> void:
		draw_rect(Rect2(Vector2.ZERO, s), Color.BLACK)
		if tex == null:
			return
		var r: Rect2 = art_rect(s, tex)
		draw_texture_rect(tex, r, false, Color(0.34, 0.3, 0.3))
		var fw := s.x * 0.7
		draw_texture_rect(_fade(0), Rect2(0, 0, fw, s.y), false)
		draw_texture_rect(_fade(0), Rect2(0, 0, fw * 0.6, s.y), false)
		if r.position.x > 0.0:
			draw_texture_rect(_fade(1), Rect2(r.end.x - r.size.x * 0.08, 0, r.size.x * 0.08, s.y), false)
		# the painted title fades out at the top: the card's own title reads there
		var n := 10
		for i in n:
			draw_rect(Rect2(0, s.y * 0.3 * i / n, s.x, s.y * 0.3 / n + 1.0), Color(0, 0, 0, 0.85 * (1.0 - float(i) / n)))

	## Records: the camera zoomed into the picture's lower right (legs, smoke, cracked ground), dim, black
	## melting in from the left and the top.
	func _records(s: Vector2) -> void:
		draw_rect(Rect2(Vector2.ZERO, s), Color.BLACK)
		if tex == null:
			return
		var ts := tex.get_size()
		var w := ts.x * 0.42
		var src := Rect2(ts.x - w, ts.y - w * s.y / s.x, w, w * s.y / s.x)
		draw_texture_rect_region(tex, Rect2(Vector2(s.x * 0.25, 0), Vector2(s.x * 0.75, s.y)), src, Color(0.52, 0.46, 0.46))
		draw_texture_rect(_fade(0), Rect2(s.x * 0.25, 0, s.x * 0.45, s.y), false)
		var n := 10
		for i in n:
			draw_rect(Rect2(0, s.y * 0.3 * i / n, s.x, s.y * 0.3 / n + 1.0), Color(0, 0, 0, 0.85 * (1.0 - float(i) / n)))

	## FRIENDS: a map as the game draws it (Twin Crypts, the crews standing small), filling the screen around
	## its middle, dark at the bottom where the doors sit.
	func _field(s: Vector2) -> void:
		draw_rect(Rect2(Vector2.ZERO, s), Color.BLACK)
		if tex == null:
			return
		var ts := tex.get_size()
		var k := maxf(s.x / ts.x, s.y / ts.y)
		var src_sz := s / k
		var src := Rect2((ts - src_sz) / 2.0, src_sz)
		draw_texture_rect_region(tex, Rect2(Vector2.ZERO, s), src, Color(0.6, 0.55, 0.6))
		var n := 12
		var b0 := s.y * 0.42
		for i in n:
			var a := 0.85 * float(i + 1) / n
			draw_rect(Rect2(0, b0 + (s.y - b0) * i / n, s.x, (s.y - b0) / n + 1.0), Color(0, 0, 0, a))
		for i in n:
			var a := 0.6 * (1.0 - float(i) / n)
			draw_rect(Rect2(0, s.y * 0.25 * i / n, s.x, s.y * 0.25 / n + 1.0), Color(0, 0, 0, a))

	## Camera moved in on the skeleton and its grenade (top right of the picture), dark at the bottom.
	func _zoomed(s: Vector2) -> void:
		draw_rect(Rect2(Vector2.ZERO, s), Color.BLACK)
		if tex == null:
			return
		var ts := tex.get_size()
		var src := Rect2(ts.x * 0.655, ts.y * 0.06, ts.x * 0.345, ts.x * 0.345 * s.y / s.x)  # right of the title
		if src.end.y > ts.y:
			src.position.y = maxf(0.0, ts.y - src.size.y)
		draw_texture_rect_region(tex, Rect2(Vector2.ZERO, s), src, Color(0.55, 0.5, 0.5))
		var n := 12
		var b0 := s.y * 0.42
		for i in n:
			var a := 0.85 * float(i + 1) / n
			draw_rect(Rect2(0, b0 + (s.y - b0) * i / n, s.x, (s.y - b0) / n + 1.0), Color(0, 0, 0, a))
		for i in n:
			var a := 0.6 * (1.0 - float(i) / n)
			draw_rect(Rect2(0, s.y * 0.25 * i / n, s.x, s.y * 0.25 / n + 1.0), Color(0, 0, 0, a))

	## Online doors: d4 ONLINE (four skulls in the crew colours), d5 FREE FOR ALL (the four facing out),
	## d6 TEAM UP (red and blue side by side against a green-eyed computer skull), d7 JOIN (a skull over
	## the five boxes of a table code).
	func _net_door(s: Vector2, d: int) -> void:
		var g := 0.5 + 0.5 * sin(t * 2.2)
		var c := Vector2(s.x / 2.0, s.y * 0.5)
		match d:
			8:   # INSANE (quick games, 2026-12-15): five skulls in an arc, eyes burning a deep red
				var r8 := minf(s.x / 11.0, s.y * 0.15)
				for i in 5:
					var a := PI * (1.15 + 0.175 * i)
					var p := c + Vector2(cos(a), sin(a) + 0.75) * r8 * 2.6
					_skull(p, r8 * (1.15 if i == 2 else 0.95), Color("ff1030"), g if i % 2 == 0 else 1.0 - g)
			4, 5:
				var r := minf(s.x / 9.0, s.y * 0.15)
				var sp := 1.15 if d == 4 else 1.45
				for i in 4:
					var off := Vector2(-1 if i % 2 == 0 else 1, -1 if i < 2 else 1) * r * sp
					_skull(c + off, r, CREWS[i], g if i % 2 == 0 else 1.0 - g)
			6:
				var r2 := minf(s.x / 8.0, s.y * 0.17)
				_skull(c + Vector2(-r2 * 1.9, -r2 * 0.6), r2, CREWS[0], g)
				_skull(c + Vector2(-r2 * 1.9, r2 * 1.5), r2, CREWS[1], 1.0 - g)
				_skull(c + Vector2(r2 * 1.5, r2 * 0.4), r2 * 1.35, DIFF[1], g)
			7:
				var r3 := minf(s.x / 7.0, s.y * 0.17)
				_skull(c + Vector2(0, -r3 * 0.55), r3, CREWS[2], g)
				var bw := r3 * 0.55
				for i in 5:
					var x := c.x + (i - 2) * bw * 1.25 - bw / 2.0
					draw_rect(Rect2(x, c.y + r3 * 0.95, bw, bw * 1.2), Color(1, 1, 1, 0.12 + 0.25 * float(int(t * 2.0) % 5 >= i)))
					draw_rect(Rect2(x, c.y + r3 * 0.95, bw, bw * 1.2), BONE, false, 2.0)

	## A cartoon skull: bone dome, jaw, dark eye holes with a glow of `eye`.
	func _skull(c: Vector2, r: float, eye: Color, glow: float) -> void:
		draw_circle(c, r, BONE)
		draw_rect(Rect2(c.x - r * 0.55, c.y + r * 0.45, r * 1.1, r * 0.55), BONE)
		for sx in [-1.0, 1.0]:
			var e := c + Vector2(sx * r * 0.38, r * 0.1)
			draw_circle(e, r * 0.27, Color("1a0d0d"))
			draw_circle(e, r * (0.1 + 0.06 * glow), eye)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, r * 0.35), c + Vector2(-r * 0.1, r * 0.55),
			c + Vector2(r * 0.1, r * 0.55)]), Color("1a0d0d"))
		for i in 4:
			var x := c.x - r * 0.42 + i * r * 0.28
			draw_line(Vector2(x, c.y + r * 0.68), Vector2(x, c.y + r * 0.98), Color("5a4a3a"), maxf(1.0, r * 0.06))

	## A little skull bounces across the slide and lands.
	func _thread(s: Vector2) -> void:
		var h := s.y
		var u := clampf(t / 1.6, 0.0, 1.0)
		var x := lerpf(s.x * 0.1, s.x * 0.9, u)
		var hop := absf(sin(u * PI * 3.0)) * (1.0 - u * 0.7)
		var y := h * 0.78 - hop * h * 0.55
		_skull(Vector2(x, y), h * 0.16, ACCENT, 1.0)

	## CAMPAIGN backdrop: a moonlit sky, two lines of graveyard hills (the path's ground in front).
	func _night(s: Vector2) -> void:
		var n := 16
		for i in n:
			var k := float(i) / n
			draw_rect(Rect2(0, s.y * k, s.x, s.y / n + 1.0), Color("0d0a16").lerp(Color("2a1630"), k))
		var mc := Vector2(s.x * 0.8, s.y * 0.2)
		draw_circle(mc, s.y * 0.13, Color(0.9, 0.85, 0.7, 0.08))
		draw_circle(mc, s.y * 0.08, Color("e9dcc2"))
		draw_circle(mc + Vector2(s.y * 0.025, -s.y * 0.015), s.y * 0.016, Color(0.8, 0.74, 0.6))
		for layer in 2:
			var pts := PackedVector2Array([Vector2(0, s.y)])
			var base := s.y * (0.62 + 0.12 * layer)
			for x in range(0, int(s.x) + 40, 40):
				pts.append(Vector2(x, base - (sin(x * 0.004 + layer * 2.0) * 0.5 + 0.5) * s.y * 0.1))
			pts.append(Vector2(s.x, s.y))
			draw_colored_polygon(pts, Color("1a1020") if layer == 0 else Color("120b17"))
		for i in 7:   # crosses on the far hill
			var x := s.x * (0.08 + i * 0.14)
			var y := s.y * 0.6 - (sin(x * 0.004) * 0.5 + 0.5) * s.y * 0.1
			draw_rect(Rect2(x - 2, y - 26, 4, 28), Color("241628"))
			draw_rect(Rect2(x - 9, y - 19, 18, 4), Color("241628"))

	## Difficulty door: one, two or three skulls, eyes glowing in the level's colour (pulsing);
	## d 3 = 2 Players: a red skull and a blue one, face to face.
	func _door(s: Vector2, d: int) -> void:
		if d >= 4:
			_net_door(s, d)
			return
		if d == 3:
			var r2 := minf(s.x / 6.0, s.y * 0.24)
			var g2 := 0.5 + 0.5 * sin(t * 2.5)
			_skull(Vector2(s.x / 2.0 - r2 * 1.2, s.y * 0.5), r2, Color("ff4a3a"), g2)
			_skull(Vector2(s.x / 2.0 + r2 * 1.2, s.y * 0.5), r2, Color("4a8cff"), 1.0 - g2)
			return
		var col: Color = DIFF[d]
		var r := minf(s.x / 7.5, s.y * 0.22)
		var glow := 0.5 + 0.5 * sin(t * (2.0 + d))
		var n := d + 1
		for i in n:
			var off := (i - (n - 1) / 2.0) * r * 2.3
			_skull(Vector2(s.x / 2.0 + off, s.y * 0.5 - (r * 0.15 if i == n / 2 and n == 3 else 0.0)), r, col, glow)

## MAP: the battlefields one at a time, as the game draws them (pictures by tools/death_map_thumbs.gd).
## The chosen one big in a frame, its neighbours peeking at the sides, the whole screen behind it a dark
## blow-up of the same map. Swipe, tap a neighbour or use ◀ ▶. Card 0 = any map (a mosaic and a "?").
class MapPick extends Control:
	signal changed
	var sel := 0
	var texs: Array = []
	var card := Rect2()
	var slide := 0.0          # -1..1: the old card's side while the new one slides in
	var press_x := -1.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		for m in Eng.MAPS:
			var p := THUMBS % str(m["id"])
			texs.append(load(p) if ResourceLoader.exists(p) else null)

	func count() -> int:
		return texs.size() + 1

	func set_sel(i: int) -> void:
		sel = clampi(i, 0, count() - 1)
		slide = 0.0
		queue_redraw()

	func go(d: int) -> void:
		sel = posmod(sel + d, count())
		slide = float(d)
		changed.emit()
		queue_redraw()

	func name_of(k) -> String:
		return k.tr("ANY MAP") if sel == 0 else k.tr(str(Eng.MAPS[sel - 1]["name"])).to_upper()

	func _process(delta: float) -> void:
		if slide != 0.0 and is_visible_in_tree():
			slide = move_toward(slide, 0.0, delta * 4.0)
			queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton   # (a phone's tap also comes as a mouse click: one path)
		if mb == null or mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			press_x = mb.position.x
		elif press_x >= 0.0:
			var dx := mb.position.x - press_x
			press_x = -1.0
			if absf(dx) > 48.0:
				go(-1 if dx > 0.0 else 1)
			elif mb.position.x < card.position.x:
				go(-1)
			elif mb.position.x > card.end.x:
				go(1)

	func _pic(i: int, r: Rect2, dim: float) -> void:
		var c := Color(dim, dim, dim)
		if i > 0:
			if texs[i - 1] != null:
				draw_texture_rect(texs[i - 1], r, false, c)
			return
		# any map: four maps in a 2 x 2 mosaic, dark, a big "?" over them
		for k in 4:
			var q := Rect2(r.position + Vector2(k % 2, k / 2) * r.size / 2.0, r.size / 2.0)
			if texs.size() > k and texs[k] != null:
				draw_texture_rect(texs[k], q, false, c * 0.8)
		var f := get_theme_default_font()
		var fs := int(r.size.y * 0.6)
		var w := f.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var at := Vector2(r.get_center().x - w / 2.0, r.get_center().y + fs * 0.35)
		draw_string_outline(f, at, "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 16, Color(0, 0, 0, 0.9))
		draw_string(f, at, "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, BONE * Color(1, 1, 1, dim))

	func _draw() -> void:
		var s := size
		draw_rect(Rect2(Vector2.ZERO, s), Color.BLACK)
		if card.size.x <= 1.0:
			return
		# the backdrop: the same map blown up to cover the screen, dark
		var bw := maxf(s.x, s.y * 2.0)
		_pic(sel, Rect2((s.x - bw) / 2.0, (s.y - bw / 2.0) / 2.0, bw, bw / 2.0), 0.3)
		# neighbours peeking at the sides
		var small := card.size * 0.62
		for d in [-1, 1]:
			var c := card.get_center() + Vector2(d * (card.size.x / 2.0 + small.x * 0.3), 0)
			_pic(posmod(sel + d, count()), Rect2(c - small / 2.0, small), 0.5)
		# the chosen one, sliding in from the side it came from
		var r := card
		r.position.x += slide * card.size.x * 0.3
		draw_rect(r.grow(10.0), Color(0, 0, 0, 0.7))
		_pic(sel, r, 1.0 - absf(slide) * 0.5)
		draw_rect(r.grow(3.0), ACCENT, false, 4.0)
		# one dot per card on the picture's foot
		var n := count()
		var dx := 22.0
		var x0 := r.get_center().x - (n - 1) * dx / 2.0
		for i in n:
			var p := Vector2(x0 + i * dx, r.end.y - 18.0)
			draw_rect(Rect2(p - Vector2(6, 6), Vector2(12, 12)), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(p - Vector2(4, 4), Vector2(8, 8)), ACCENT if i == sel else Color(BONE, 0.5))

## The CAMPAIGN path: one grave per mission along a winding path. Won graves carry their stars, the next
## one glows (green eyes on its skull), locked ones are dark and chained. A tap (not a drag) on an open
## grave plays that mission.
## CAMPAIGN as a cemetery at night (owner 2026-12-15: "like a cemetery ... you moving from one plot to the
## next"; "wrought iron fences, old lamp posts, dark and gloomy"; "a misty fog low to the ground, creeping
## along slowly"). Every mission is a plot: a dirt mound and an aged headstone baked from the Kenney
## Graveyard Kit (games/death/cemetery, tools/death_graves_bake.py) with the number carved in its face.
## Back to front: the far fence row with lamp posts, pines and crypts (slower parallax), fog, scenery
## between the plots, the gravel path, the plots, fog over their feet. The little skull hops from the
## last plot won to the next one each time the screen opens. Without the atlas (an old pack's files) it
## falls back to plain drawn stones.
class GravePath extends Control:
	const CEM_TEX := "res://games/death/cemetery/cemetery.png"
	const CEM_JSON := "res://games/death/cemetery/cemetery.json"
	const FACE_STONES := ["stone_round", "stone_bevel", "stone_roof", "stone_deco", "stone_wide",
			"stone_round_b", "stone_bevel_b", "stone_cross", "stone_roof_b", "stone_deco_b"]
	const BETWEEN := ["stone_cross_l", "stone_broken", "urn", "cross_wood", "stone_wide", "debris", "rocks",
			"stone_cross_l", "lantern", "obelisk", "shovel", "border"]
	const FAR := ["pine", "crypt", "obelisk", "pine_b", "stone_cross_l", "wall", "pine", "stone_cross"]
	var kit
	var cb: Callable
	var prog := {}
	var cur := 0
	var t := 0.0
	var hop_t := 1.0            # 0..1 while the skull hops from the plot before to the current one
	var _down := Vector2.ZERO
	var _pressed := false
	var _disc: Texture2D = null
	var _fog: Texture2D = null
	var atlas: Texture2D = null
	var spr := {}
	var _tri_pts := PackedVector2Array()   # every star of the path, drawn in one triangle batch
	var _tri_cols := PackedColorArray()

	func setup(p_kit, p_cb: Callable) -> void:
		kit = p_kit
		cb = p_cb
		mouse_filter = Control.MOUSE_FILTER_PASS
		if ResourceLoader.exists(CEM_TEX) and FileAccess.file_exists(CEM_JSON):
			var d = JSON.parse_string(FileAccess.get_file_as_string(CEM_JSON))
			if d is Dictionary and d.get("sprites") is Dictionary:
				atlas = load(CEM_TEX)
				spr = d["sprites"]

	func rebuild(p: Dictionary, next_i: int) -> void:
		prog = p
		cur = next_i
		hop_t = 1.0   # owner 2026-12-15: no bouncing; the skull just sits on the next plot
		queue_redraw()

	## Scale of the scenery: the path band's height against the 1280x720 layout it was drawn for.
	func k() -> float:
		return clampf(size.y / 460.0, 0.6, 1.6)

	func node_pos(i: int) -> Vector2:
		return Vector2(150.0 + STEP * float(i), size.y * 0.64 + sin(float(i) * 0.9) * size.y * 0.07)

	func stone_of(i: int) -> String:
		return FACE_STONES[(i * 5 + 1) % FACE_STONES.size()]

	func _process(delta: float) -> void:
		if is_visible_in_tree():
			t += delta
			if hop_t < 1.0:
				hop_t = minf(1.0, hop_t + delta / 1.6)
			queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
			return
		if event.pressed:
			_down = event.position
			_pressed = true
		elif _pressed:
			_pressed = false
			if event.position.distance_to(_down) > 14.0:
				return   # a drag scrolled the path
			for i in Campaign.count():
				var r := Rect2(node_pos(i) + Vector2(-80, -170) * k(), Vector2(160, 230) * k())
				if r.has_point(event.position) and Campaign.is_open(prog, i):
					cb.call(i)
					return

	## A soft-edged white disc, tinted per use: one cheap texture draw instead of a draw_circle
	## (each draw_circle is its own GPU buffer, 60-110 us; CLAUDE.md draw-cost gotcha).
	func disc() -> Texture2D:
		if _disc == null:
			_disc = _radial(PackedFloat32Array([0.0, 0.94, 1.0]), PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)]))
		return _disc

	## A very soft blob for the fog and the lamp glows.
	func fog() -> Texture2D:
		if _fog == null:
			_fog = _radial(PackedFloat32Array([0.0, 0.45, 1.0]), PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)]))
		return _fog

	func _radial(offs: PackedFloat32Array, cols: PackedColorArray) -> Texture2D:
		var gr := Gradient.new()
		gr.offsets = offs
		gr.colors = cols
		var gt := GradientTexture2D.new()
		gt.gradient = gr
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 128
		gt.height = 128
		return gt

	func _circle(c: Vector2, r: float, col: Color) -> void:
		draw_texture_rect(disc(), Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, col)

	func _blob(c: Vector2, w: float, h: float, col: Color) -> void:
		draw_texture_rect(fog(), Rect2(c - Vector2(w, h) / 2.0, Vector2(w, h)), false, col)

	func _star(c: Vector2, r: float, col: Color) -> void:
		var tips := []
		for j in 10:
			tips.append(c + Vector2.from_angle(-PI / 2.0 + j * PI / 5.0) * (r if j % 2 == 0 else r * 0.45))
		for j in 10:   # a fan of 10 triangles round the centre
			_tri_pts.append_array(PackedVector2Array([c, tips[j], tips[(j + 1) % 10]]))
			_tri_cols.append_array(PackedColorArray([col, col, col]))

	## One baked sprite, its foot on `foot`, scaled; returns its rect on screen (for the face / top).
	func _spr(name_: String, foot: Vector2, sc: float, mod: Color, flip := false) -> Rect2:
		var d = spr.get(name_)
		if d == null or atlas == null:
			return Rect2()
		var r: Array = d["rect"]
		var src := Rect2(r[0], r[1], r[2], r[3])
		var f := Vector2(d["foot"][0], d["foot"][1])
		draw_set_transform(foot, 0.0, Vector2(-sc if flip else sc, sc))
		draw_texture_rect_region(atlas, Rect2(-f, src.size), src, mod)
		draw_set_transform(Vector2.ZERO)
		return Rect2(foot - f * sc, src.size * sc)

	func _hash(i: int) -> float:
		return fposmod(sin(float(i) * 12.9898 + 4.1) * 43758.5453, 1.0)

	func _draw() -> void:
		var n := Campaign.count()
		var kk := k()
		var sx := 0.0
		var vw := size.x
		var sc_parent := get_parent() as ScrollContainer
		if sc_parent != null:
			sx = float(sc_parent.scroll_horizontal)
			vw = sc_parent.size.x
		var x0 := sx - 200.0 * kk
		var x1 := sx + vw + 200.0 * kk
		_tri_pts = PackedVector2Array()
		_tri_cols = PackedColorArray()
		var horizon := size.y * 0.34
		# the ground: dark earth darkening towards the viewer, a mist line on the horizon
		for j in 10:
			var f := float(j) / 10.0
			draw_rect(Rect2(x0, horizon + (size.y - horizon) * f, x1 - x0, (size.y - horizon) / 10.0 + 1.0),
					Color("1c1824").lerp(Color("0b090f"), f))
		if atlas != null:
			_far_row(horizon, sx, x0, x1, kk)
			_fog_layer(horizon + 18.0 * kk, sx, vw, kk, 0, 0.17)
			_between(n, kk, x0, x1)
		# the gravel path between the plots
		var pts := PackedVector2Array()
		for i in n:
			pts.append(node_pos(i) + Vector2(0, 26) * kk)
		var smooth := PackedVector2Array()
		for i in range(n - 1):
			for q in 8:
				var f := float(q) / 8.0
				smooth.append(Vector2(lerpf(pts[i].x, pts[i + 1].x, f), lerpf(pts[i].y, pts[i + 1].y, f * f * (3.0 - 2.0 * f))))
		smooth.append(pts[n - 1])
		draw_polyline(smooth, Color(0.03, 0.02, 0.03, 0.9), 40.0 * kk)
		draw_polyline(smooth, Color("2e2a2c"), 30.0 * kk)
		var walked := mini(smooth.size(), cur * 8 + 1)
		if walked > 1:
			draw_polyline(smooth.slice(0, walked), Color("4a4440"), 14.0 * kk)
		var font := get_theme_default_font()
		for i in n:
			if node_pos(i).x > x0 - STEP and node_pos(i).x < x1 + STEP:
				if atlas != null:
					_plot(font, i, node_pos(i), kk)
				else:
					_grave(font, i, node_pos(i))
		if atlas != null:
			_fog_layer(size.y * 0.66, sx, vw, kk, 1, 0.2)
		_hop_skull(kk)
		if not _tri_pts.is_empty():
			var idx := PackedInt32Array()
			for q in _tri_pts.size():
				idx.append(q)
			RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, _tri_pts, _tri_cols)
		for i in n:   # names last: over the fog
			if node_pos(i).x > x0 - STEP and node_pos(i).x < x1 + STEP:
				_name(font, i, node_pos(i), kk)

	## The far row: a wrought iron fence all along, lamp posts glowing, pines, crypts and tall stones
	## behind it; drawn at 45% of the scroll speed, so it slides by slower than the plots.
	func _far_row(horizon: float, sx: float, x0: float, x1: float, kk: float) -> void:
		var par := sx * 0.55            # how far the row lags behind the path
		var seg := 132.0 * kk           # one fence panel at this scale
		var j0 := int(floor((x0 - par) / seg)) - 1
		var j1 := int(ceil((x1 - par) / seg)) + 1
		var dim := Color(0.34, 0.34, 0.46)
		for j in range(j0, j1):   # behind the fence
			var h := _hash(j)
			if h < 0.45:
				var nm: String = FAR[int(h * 100.0) % FAR.size()]
				var big := 0.5 if nm.begins_with("pine") or nm == "crypt" or nm == "wall" else 0.42
				_spr(nm, Vector2(par + j * seg + seg * 0.5, horizon - 4.0 * kk), big * kk, dim.darkened(0.25), h < 0.2)
		for j in range(j0, j1):   # the fence and its lamps
			var p := Vector2(par + j * seg, horizon + 6.0 * kk)
			_spr("fence_broken" if _hash(j + 50) < 0.2 else "fence", p + Vector2(seg * 0.5, 0), 0.46 * kk, dim)
			if posmod(j, 4) == 0:
				var r := _spr("lamp", p, 0.5 * kk, dim)
				var top := r.position + Vector2(r.size.x * 0.62, r.size.y * 0.12)
				var fl := 0.85 + 0.15 * sin(t * 7.0 + j) * sin(t * 2.3 + j * 1.7)
				_blob(top, 120.0 * kk, 120.0 * kk, Color(1.0, 0.72, 0.35, 0.22 * fl))
				_blob(top, 26.0 * kk, 26.0 * kk, Color(1.0, 0.85, 0.55, 0.85 * fl))

	## Old stones, urns, crosses between the plots, behind the path.
	func _between(n: int, kk: float, x0: float, x1: float) -> void:
		for i in range(-1, n + 1):
			var a := node_pos(clampi(i, 0, n - 1)) + Vector2(STEP * (0.5 if i < n else -0.5), 0)
			if i < 0:
				a = node_pos(0) - Vector2(STEP * 0.5, 0)
			if a.x < x0 or a.x > x1:
				continue
			for q in 2:
				var h := _hash(i * 7 + q * 31 + 3)
				var nm: String = BETWEEN[int(h * 1000.0) % BETWEEN.size()]
				var p := a + Vector2((q - 0.5) * STEP * 0.38 + (h - 0.5) * 20.0, -size.y * (0.1 + 0.05 * q) - 6.0)
				var sc := (0.32 + 0.06 * q) * kk
				_spr(nm, p, sc, Color(0.5, 0.5, 0.6).darkened(0.12 * q), h < 0.5)

	## Fog drifting slowly to the right along the ground; layer 1 lies over the feet of the plots.
	func _fog_layer(y: float, sx: float, vw: float, kk: float, layer: int, alpha: float) -> void:
		var span := vw + 900.0 * kk
		var cnt := 9
		for q in cnt:
			var h := _hash(q * 13 + layer * 101)
			var speed := (9.0 + 9.0 * h) * (1.0 if layer == 0 else 1.4)
			var x := sx - 450.0 * kk + fposmod(h * span + t * speed, span)
			var yy := y + sin(t * 0.25 + q * 1.3) * 6.0 * kk + (h - 0.5) * 30.0 * kk
			var w := (380.0 + 300.0 * _hash(q + 7)) * kk
			var a := alpha * (0.7 + 0.3 * sin(t * 0.4 + q * 2.1))
			_blob(Vector2(x, yy), w, w * 0.16, Color(0.72, 0.74, 0.86, a))

	## One mission's plot: the mound, the headstone (number carved in its face, stars under it),
	## candles and a glow at the next one, chains on locked ones.
	func _plot(font: Font, i: int, p: Vector2, kk: float) -> void:
		var open := Campaign.is_open(prog, i)
		var st := Campaign.stars(prog, i)
		var now := i == cur
		if now:
			var pulse := 0.5 + 0.5 * sin(t * 3.0)
			_blob(p + Vector2(0, -70) * kk, 260.0 * kk, 260.0 * kk, Color(0.45, 1.0, 0.4, 0.10 + 0.06 * pulse))
		var nm := stone_of(i)
		var tint := Color(0.72, 0.72, 0.84) if open else Color(0.32, 0.32, 0.4)
		if now:
			tint = Color(0.86, 0.88, 0.95)
		var stone := _spr(nm, p, 0.62 * kk, tint, _hash(i + 900) < 0.5 and not nm.ends_with("_b"))
		# the mound in front: a dark earth heap with a lighter rim
		_blob(p + Vector2(0, 22) * kk, 150.0 * kk, 46.0 * kk, Color(0.0, 0.0, 0.0, 0.55))
		draw_texture_rect(disc(), Rect2(p + Vector2(-62, 4) * kk, Vector2(124, 34) * kk), false, Color("241a16"))
		draw_texture_rect(disc(), Rect2(p + Vector2(-54, 4) * kk, Vector2(108, 16) * kk), false, Color("3a2c22"))
		var d: Dictionary = spr.get(nm, {})
		if d.has("face") and stone.size != Vector2.ZERO:
			var fb: Array = d["face"]
			var sc := 0.62 * kk
			var flip := _hash(i + 900) < 0.5 and not nm.ends_with("_b")
			var fx := float(fb[0]) * sc
			if flip:   # mirrored: the face box mirrors round the foot
				var r: Array = d["rect"]
				fx = (float(r[2]) - float(fb[0]) - float(fb[2])) * sc
			var face := Rect2(stone.position + Vector2(fx, float(fb[1]) * sc), Vector2(float(fb[2]), float(fb[3])) * sc)
			var txt := str(i + 1)
			var fs := int(clampf(face.size.y * 0.42, 14.0, 64.0))
			var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var at := Vector2(face.get_center().x - w / 2.0, face.position.y + face.size.y * 0.5)
			draw_string(font, at + Vector2(0, 1.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.85, 0.85, 0.95, 0.22))
			draw_string(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.07, 0.06, 0.08, 0.9) if open else Color(0.05, 0.05, 0.06, 0.8))
			var sr := clampf(face.size.x * 0.11, 6.0, 12.0)
			for q in 3:   # stars carved under the number, gold once earned
				var c := Vector2(face.get_center().x + (q - 1) * sr * 2.3, face.position.y + face.size.y * 0.76)
				_star(c, sr, Color(1.0, 0.8, 0.25) if q < st else Color(0.12, 0.11, 0.13, 0.75))
			if not open:   # chains across a locked stone
				draw_line(face.position, face.end, Color(0.42, 0.42, 0.48, 0.85), 4.0 * kk)
				draw_line(Vector2(face.end.x, face.position.y), Vector2(face.position.x, face.end.y), Color(0.42, 0.42, 0.48, 0.85), 4.0 * kk)
		if now and atlas != null:   # candles by the next plot, flickering
			var cp := p + Vector2(64, 30) * kk
			var r2 := _spr("candles", cp, 0.36 * kk, Color(0.55, 0.5, 0.5))
			for q in 3:
				var fl := 0.8 + 0.2 * sin(t * (9.0 + q) + q * 2.0)
				var fp := r2.position + Vector2(r2.size.x * (0.22 + 0.3 * q), r2.size.y * (0.05 + 0.18 * float(q % 2)))
				_blob(fp, 70.0 * kk, 70.0 * kk, Color(1.0, 0.7, 0.3, 0.16 * fl))
				_blob(fp, 9.0 * kk * fl, 14.0 * kk * fl, Color(1.0, 0.9, 0.6, 0.95))

	func _name(font: Font, i: int, p: Vector2, kk: float) -> void:
		var open := Campaign.is_open(prog, i)
		var nm := str(kit.tr(Campaign.mission(i)["name"]))
		var nfs := int(20 * clampf(kk, 0.8, 1.2))
		while nfs > 12 and font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > STEP - 16.0:
			nfs -= 1
		var nw := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x
		var at := p + Vector2(-nw / 2.0, 64.0 * kk)
		draw_string_outline(font, at, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, 6, Color(0, 0, 0, 0.9))
		draw_string(font, at, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, BONE if open else Color(0.6, 0.58, 0.6))

	## Where the little skull sits on plot i: on top of its headstone.
	func _skull_at(i: int, kk: float) -> Vector2:
		var p := node_pos(i)
		var d: Dictionary = spr.get(stone_of(i), {})
		if d.has("top") and d.has("foot"):
			return p - Vector2(0, (float(d["foot"][1]) - float(d["top"][1])) * 0.62 * kk + 14.0 * kk)
		return p + Vector2(0, -122)

	## The skull on the next plot (it used to hop over from the plot before; owner: no bouncing).
	func _hop_skull(kk: float) -> void:
		if cur < 0 or cur >= Campaign.count():
			return
		var sc := _skull_at(cur, kk)
		if hop_t < 1.0 and cur > 0:
			var a := _skull_at(cur - 1, kk)
			var e := hop_t * hop_t * (3.0 - 2.0 * hop_t)
			var hops := 3.0
			var ph := fposmod(e * hops, 1.0)
			sc = a.lerp(sc, e) - Vector2(0, sin(ph * PI) * 36.0 * kk)
		var r := 15.0 * kk
		_circle(sc, r, BONE)
		for sxx in [-1.0, 1.0]:
			_circle(sc + Vector2(sxx * 6.0, 1.0) * kk, 4.0 * kk, Color("1a0d0d"))
			_circle(sc + Vector2(sxx * 6.0, 1.0) * kk, (2.0 + sin(t * 4.0)) * kk, Color(0.5, 1.0, 0.4))

	## Fallback without the baked art: the old drawn headstone.
	func _grave(font: Font, i: int, p: Vector2) -> void:
		var open := Campaign.is_open(prog, i)
		var st := Campaign.stars(prog, i)
		var stone := Color("8a8a98") if open else Color("3a3a44")
		_circle(p + Vector2(0, 28), 52.0, Color("2a1d18"))
		draw_rect(Rect2(p.x - 46, p.y - 70, 92, 98), stone.darkened(0.35))
		_circle(p + Vector2(0, -70), 46.0, stone.darkened(0.35))
		draw_rect(Rect2(p.x - 40, p.y - 66, 80, 92), stone)
		_circle(p + Vector2(0, -66), 40.0, stone)
		var txt := str(i + 1)
		var fs := 40
		var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, p + Vector2(-w / 2.0, -42), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
				Color("1e1418") if open else Color(0.1, 0.1, 0.12))
		if not open:
			draw_line(p + Vector2(-44, -60), p + Vector2(44, 10), Color(0.5, 0.5, 0.55, 0.8), 4.0)
			draw_line(p + Vector2(44, -60), p + Vector2(-44, 10), Color(0.5, 0.5, 0.55, 0.8), 4.0)
		for q in 3:
			_star(p + Vector2((q - 1) * 24.0, -6.0), 10.0, Color(1.0, 0.8, 0.25) if q < st else Color(0.2, 0.18, 0.2, 0.7))
