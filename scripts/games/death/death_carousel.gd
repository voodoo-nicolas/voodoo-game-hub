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
const LEVEL_KEYS := ["cpu1", "cpu2", "cpu3", "2p"]
const Campaign = preload("res://scripts/games/death/death_campaign.gd")
const Eng = preload("res://scripts/games/death/death_engine.gd")   # (the MAPS list only)
const THUMBS := "res://games/death/maps/thumbs/%s.webp"           # tools/death_map_thumbs.gd
const STEP := 190.0                                  # grave spacing on the CAMPAIGN path
## Where things sit in the picture (fractions of landing_bg.webp, measured from its pixels):
const TITLE_BOX := Rect2(0.32, 0.015, 0.345, 0.215)   # the painted "Death"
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
	var scroll: ScrollContainer
	var path: GravePath
	var stars_lbl: Label
	var map_pick: MapPick
	var map_kw: Label
	var map_key := ""          # the BATTLE door that opened MAP (its START starts that battle)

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
		var cam := pill(kit.tr("CAMPAIGN"), BONE, 30, 92, false)
		cam.name = "Cpu"   # (node names kept from M1: the layout and MENU_MAP use them)
		kit.role(cam, "primary")
		cam.pressed.connect(kit.go_screen.bind("campaign"))
		land.add_child(cam)
		var bat := pill(kit.tr("BATTLE"), ACCENT, 30, 92, false)
		bat.name = "Two"
		kit.role(bat, "primary")
		bat.pressed.connect(kit.go_screen.bind("cpu"))
		land.add_child(bat)
		var rec := icon("🏆", kit.show_records)
		rec.name = "Records"
		land.add_child(rec)
		var opt := icon("⚙", kit._show_options)
		opt.name = "Options"
		land.add_child(opt)
		footer = _footer()
		land.add_child(footer)
		# BATTLE: who you fight (one decision, four doors; a door starts the battle).
		var sc := add_screen("cpu", "setup", _hero("cpu"))
		corner(sc, "←", kit.back_screen)
		title(sc, kit.tr("BATTLE"))
		var row := door_row(sc)
		var net: bool = kit.cfg.get("online_ok", false)
		for i in 3:
			doors.append(door(row, kit.tr(["EASY", "NORMAL", "HARD"][i]), Art.new("d%d" % i), _to_map.bind(LEVEL_KEYS[i])))
		if not net:
			doors.append(door(row, kit.tr("2 PLAYERS"), Art.new("d3"), _to_map.bind("2p")))
		else:
			# max 4 choices a screen (MENU003): FRIENDS opens one phone or online
			doors.append(door(row, kit.tr("FRIENDS"), Art.new("d4"), kit.go_screen.bind("online")))
			var on := add_screen("online", "setup", _hero("online"))
			corner(on, "←", kit.back_screen)
			title(on, kit.tr("FRIENDS"))
			var orow := door_row(on)
			door(orow, kit.tr("SAME PHONE"), Art.new("d3"), _start.bind("2p"))   # (straight in: Landing -> play stays 2 screens, N6; the last map)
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
			var last := str(kit._last_mode().get("key", "cpu2"))
			for i in doors.size():
				mark(doors[i], LEVEL_KEYS[i] == last)   # (the 4th, 2 PLAYERS or FRIENDS, is "2p")
		if id == "map":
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

	## PLAY: the saved battle, else the last kind of battle (campaign: the next mission), else the campaign.
	func _on_play() -> void:
		if _has_save():
			kit._on_resume()
		elif not kit._last_mode().is_empty():
			kit._on_quick()
		else:
			_start("campaign")

	func _mode_name(k: String) -> String:
		match k:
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
		play_btn.text = kit.tr("RESUME") if resume else kit.tr("PLAY")
		if resume and kit.cfg.has("resume_text"):
			play_sub.text = str(kit.cfg.resume_text.call())
		else:
			play_sub.text = _mode_name(str(kit._last_mode().get("key", "campaign")))
		if footer != null:
			(footer.get_node("FooterText") as Label).text = _footer_text()

	func layout_extra(s: Vector2) -> void:
		var land: Control = screens["landing"]
		var ar := Rect2(Vector2.ZERO, s)
		if title_art != null:
			ar = Art.art_rect(s, title_art.texture.atlas)
			title_art.position = ar.position + TITLE_BOX.position * ar.size
			title_art.size = TITLE_BOX.size * ar.size
		# the menu column: the empty smoke left of the skeleton, under the painted title
		var left := maxf(ar.position.x + ar.size.x * MENU_X.x, 24.0)
		var right := minf(ar.position.x + ar.size.x * MENU_X.y, s.x * 0.62)
		var colw := minf(right - left, 560.0)
		var cx := (left + right - colw) / 2.0
		var top := (TITLE_BOX.end.y * s.y) + 12.0
		var cn: Control = land.get_node("Corner")
		if cx < cn.position.x + cn.size.x + 8.0:
			top = maxf(top, cn.position.y + cn.size.y + 12.0)   # never under the ← corner (text 1.4)
		var foot_h := 44.0
		var bottom := s.y - foot_h - 18.0
		var c: Button = land.get_node("Cpu")
		var t: Button = land.get_node("Two")
		var rec: Control = land.get_node("Records")
		var opt: Control = land.get_node("Options")
		# heights shrink to the room left (text 1.4 shrinks the canvas), never under a 48 dp tap target
		var room := bottom - top - rec.size.y - 2.0 * 14.0
		var hp := clampf(room * 0.55, 84.0, 130.0)
		var hs := clampf(room - hp, 72.0, 96.0)
		hp = maxf(hp, play_btn.get_combined_minimum_size().y)
		var y := top
		play_btn.custom_minimum_size.y = hp
		play_btn.size = Vector2(colw, hp)
		play_btn.position = Vector2(cx, y)
		Base.fit(play_btn, 46, colw - 60.0)
		y += hp + 14.0
		var half := (colw - 14.0) / 2.0
		for b in [c, t]:
			b.custom_minimum_size.y = hs
			b.size = Vector2(half, hs)
			Base.fit(b, 30, half - 52.0)
		c.position = Vector2(cx, y)
		t.position = Vector2(cx + half + 14.0, y)
		y += hs + 14.0
		rec.position = Vector2(cx, y)
		opt.position = Vector2(cx + rec.size.x + 20.0, y)
		var fw := maxf(colw, 300.0)
		footer.position = Vector2(cx, s.y - foot_h - 10.0)
		if y + rec.size.y > footer.position.y - 4.0:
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
		t = 0.0
		queue_redraw()

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		if kind == "thread" and t < 2.2 or kind.begins_with("d"):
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
		elif kind == "bg_card":
			_card(s)
		elif kind == "bg_records":
			_records(s)
		elif kind == "thread":
			_thread(s)
		else:
			_door(s, int(kind.substr(1)))

	func _landing(s: Vector2) -> void:
		draw_rect(Rect2(Vector2.ZERO, s), Color.BLACK)
		if tex == null:
			return
		var r: Rect2 = art_rect(s, tex)
		draw_texture_rect(tex, r, false)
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
class GravePath extends Control:
	var kit
	var cb: Callable
	var prog := {}
	var cur := 0
	var t := 0.0
	var _down := Vector2.ZERO
	var _pressed := false
	var _disc: Texture2D = null
	var _tri_pts := PackedVector2Array()   # every star of the path, drawn in one triangle batch
	var _tri_cols := PackedColorArray()

	func setup(p_kit, p_cb: Callable) -> void:
		kit = p_kit
		cb = p_cb
		mouse_filter = Control.MOUSE_FILTER_PASS

	func rebuild(p: Dictionary, next_i: int) -> void:
		prog = p
		cur = next_i
		queue_redraw()

	func node_pos(i: int) -> Vector2:
		return Vector2(130.0 + STEP * float(i), size.y * 0.56 + sin(float(i) * 0.9) * size.y * 0.14)

	func _process(delta: float) -> void:
		if is_visible_in_tree():
			t += delta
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
				var r := Rect2(node_pos(i) + Vector2(-60, -110), Vector2(120, 150))
				if r.has_point(event.position) and Campaign.is_open(prog, i):
					cb.call(i)
					return

	## A soft-edged white disc, tinted per use: one cheap texture draw instead of a draw_circle
	## (each draw_circle is its own GPU buffer, 60-110 us; CLAUDE.md draw-cost gotcha).
	func disc() -> Texture2D:
		if _disc == null:
			var gr := Gradient.new()
			gr.offsets = PackedFloat32Array([0.0, 0.94, 1.0])
			gr.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
			var gt := GradientTexture2D.new()
			gt.gradient = gr
			gt.fill = GradientTexture2D.FILL_RADIAL
			gt.fill_from = Vector2(0.5, 0.5)
			gt.fill_to = Vector2(1.0, 0.5)
			gt.width = 128
			gt.height = 128
			_disc = gt
		return _disc

	func _circle(c: Vector2, r: float, col: Color) -> void:
		draw_texture_rect(disc(), Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, col)

	func _star(c: Vector2, r: float, col: Color) -> void:
		var tips := []
		for j in 10:
			tips.append(c + Vector2.from_angle(-PI / 2.0 + j * PI / 5.0) * (r if j % 2 == 0 else r * 0.45))
		for j in 10:   # a fan of 10 triangles round the centre
			_tri_pts.append_array(PackedVector2Array([c, tips[j], tips[(j + 1) % 10]]))
			_tri_cols.append_array(PackedColorArray([col, col, col]))

	func _draw() -> void:
		var n := Campaign.count()
		_tri_pts = PackedVector2Array()
		_tri_cols = PackedColorArray()
		var pts := PackedVector2Array()
		for i in n:
			pts.append(node_pos(i) + Vector2(0, 30))
		var smooth := PackedVector2Array()
		for i in range(n - 1):
			for k in 8:
				var f := float(k) / 8.0
				smooth.append(Vector2(lerpf(pts[i].x, pts[i + 1].x, f), lerpf(pts[i].y, pts[i + 1].y, f * f * (3.0 - 2.0 * f))))
		smooth.append(pts[n - 1])
		draw_polyline(smooth, Color(0.05, 0.03, 0.05, 0.9), 34.0)
		draw_polyline(smooth, Color("3a2a22"), 24.0)
		var walked := mini(smooth.size(), cur * 8 + 1)
		if walked > 1:
			draw_polyline(smooth.slice(0, walked), Color("6a5440"), 12.0)
		var font := get_theme_default_font()
		for i in n:
			_grave(font, i, node_pos(i))
		if not _tri_pts.is_empty():
			var idx := PackedInt32Array()
			for k in _tri_pts.size():
				idx.append(k)
			RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, _tri_pts, _tri_cols)

	func _grave(font: Font, i: int, p: Vector2) -> void:
		var open := Campaign.is_open(prog, i)
		var st := Campaign.stars(prog, i)
		var now := i == cur
		var stone := Color("8a8a98") if open else Color("3a3a44")
		if now:
			var pulse := 0.5 + 0.5 * sin(t * 3.0)
			_circle(p + Vector2(0, -40), 74.0, Color(0.5, 1.0, 0.4, 0.10 + 0.08 * pulse))
		# a headstone: rounded top, darker rim, a mound in front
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
		if now:   # a little skull on top of the next grave, eyes glowing
			var sc := p + Vector2(0, -122)
			_circle(sc, 15.0, BONE)
			for sx in [-1.0, 1.0]:
				_circle(sc + Vector2(sx * 6.0, 1.0), 4.0, Color("1a0d0d"))
				_circle(sc + Vector2(sx * 6.0, 1.0), 2.0 + sin(t * 4.0), Color(0.5, 1.0, 0.4))
		if not open:   # chains across a locked grave
			draw_line(p + Vector2(-44, -60), p + Vector2(44, 10), Color(0.5, 0.5, 0.55, 0.8), 4.0)
			draw_line(p + Vector2(44, -60), p + Vector2(-44, 10), Color(0.5, 0.5, 0.55, 0.8), 4.0)
		for k in 3:   # stars under the number
			var c := p + Vector2((k - 1) * 24.0, -6.0)
			_star(c, 10.0, Color(1.0, 0.8, 0.25) if k < st else Color(0.2, 0.18, 0.2, 0.7))
		var nm := str(kit.tr(Campaign.mission(i)["name"]))
		var nfs := 20
		while nfs > 12 and font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > STEP - 16.0:
			nfs -= 1
		var nw := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x
		draw_string_outline(font, p + Vector2(-nw / 2.0, 72), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, 6, Color(0, 0, 0, 0.9))
		draw_string(font, p + Vector2(-nw / 2.0, 72), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs,
				BONE if open else Color(0.6, 0.58, 0.6))
