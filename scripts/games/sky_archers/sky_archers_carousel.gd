extends RefCounted

## Archery Clash 2D menus on the carousel standard (owner 2026-12-13: "sleek, lean, easy to understand";
## menu-redesign skill, STOCK tier: see games/sky_archers/MENU_MAP.md). Built on the shared base
## menu_carousel.gd; the first sideways (landscape) game on it, so the layout is its own (layout_extra).
## Screens (2026-12-22): Landing (owner's key art, PLAY, then LEVELS / ARMORY / RECORDS / OPTIONS as pictures) ->
## MAP (islands of a region, stars, difficulty, Survival) and ARMORY (lasting upgrades). The bought armour and
## bow are drawn ON TOP of the painted archer on the Landing; the picture itself is never touched (§9.1).
## Until 2026-12-22 the only sub-screen was LEVEL (Easy / Normal / Hard, three target doors).
## Records, Options, How to Play and Pause are the kit's cards in the game's colours.
## Thread motif: a small bow that draws and looses an arrow as each slide opens.
## Footer (owner 2026-12-13): small grey Viral skull logo, age rating, version, month the game was made.

const Base = preload("res://scripts/games/sky_archers/menu_carousel.gd")
const Figure = preload("res://scripts/games/sky_archers/sky_archers_figure.gd")
const Pic = preload("res://scripts/games/sky_archers/sky_archers_pic.gd")
const Eng = preload("res://scripts/games/sky_archers/sky_archers_engine.gd")
const GEAR_NAME := {"armor": "Armor", "bow": "Longbow", "arm": "Quiver", "heart": "Heart"}
const GEAR_PIC := {"armor": "armory", "bow": "bow", "arm": "arm", "heart": "heart"}
const HERO_PIC := "res://games/sky_archers/landing_bg.jpg"
const LOGO_PIC := "res://games/sky_archers/viral_logo.png"
const ACCENT := Color("ff8a1e")
const LIME := Color("22ee77")
const LEVEL_NAMES := ["Easy", "Normal", "Hard"]
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
## When the game was first added (manifest "added"), used when the app's catalogue has no date.
const CREATED := "2026-11"

static func build(kit, home: Control) -> Control:
	var m := Menu.new(kit)
	home.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return m

static func options(_kit, _body: VBoxContainer) -> void:
	pass

static func card_look(overlay: Control, title_lbl: Label, nav: Button, color: Color = ACCENT) -> void:
	Base.card_look(overlay, title_lbl, nav, color)

static func pause_look(title_lbl: Label, color: Color = ACCENT) -> void:
	Base.pause_look(title_lbl, color)

## The thread motif for the kit's cards (cfg "thread").
static func thread() -> Control:
	return Art.new("bow")


class Menu extends Base:
	var play_btn: Button
	var footer: HBoxContainer
	var footer_text: Label
	var pics := {}            # Landing row: id -> Pic
	var heroes := {}
	var isles: Array = []     # five level islands of the region shown
	var region := 0
	var prev_btn: Button
	var next_btn: Button
	var region_lbl: Label
	var diff_btns: Array = []
	var surv: Button
	var rows := {}            # Armory: gear id -> GearRow
	var purse: Control

	func accent() -> Color:
		return ACCENT

	func thread_art() -> Control:
		return null   # the islands and the archer carry the screens

	func build_screens() -> void:
		# Landing: the owner's key art (title painted in), PLAY, four pictures, the kit's footer.
		var land := add_screen("landing", "landing", _hero("landing"))
		bare(corner(land, "←", kit._on_hub_pressed))
		play_btn = go_button("PLAY", _on_play, 104)
		play_btn.name = "Play"
		land.add_child(play_btn)
		for it in [["levels", "Levels", kit.go_screen.bind("map"), "primary"], ["armory", "Armory", kit.go_screen.bind("armory"), "primary"],
				["records", "Records", kit.show_records, "icon"], ["options", "Options", kit._show_options, "icon"]]:
			var b := Pic.new(it[0], kit.tr(it[1]), ACCENT)
			b.name = it[1]
			b.pressed.connect(it[2])
			kit.role(b, it[3])
			land.add_child(b)
			pics[it[0]] = b
		# [Dec-2026 audit] the kit's floating footer (STANDARDS §19b, kit_rollout landing_footer) replaces the
		# game's own pre-§19b one: _build_footer() is no longer called, `footer` stays null.
		# MAP: the five islands of a region; tap one to play it. Difficulty and Survival along the bottom.
		var ms := add_screen("map", "level_select", _hero("map"), false)
		bare(corner(ms, "←", kit.back_screen))
		region_lbl = title(ms, "")
		for i in 5:
			var isl := Isle.new()
			isl.name = "Isle%d" % (i + 1)
			isl.pressed.connect(_on_isle.bind(i))
			kit.role(isl, "level")
			ms.add_child(isl)
			isles.append(isl)
		prev_btn = _arrow(ms, "‹", -1)
		next_btn = _arrow(ms, "›", 1)
		for i in 3:
			var d := Button.new()
			d.name = LEVEL_NAMES[i]
			d.text = kit.tr(LEVEL_NAMES[i])
			d.focus_mode = Control.FOCUS_NONE
			d.pressed.connect(_on_diff.bind(i))
			kit.role(d, "nav")
			ms.add_child(d)
			diff_btns.append(d)
		surv = Pic.new("triple", kit.tr("Survival"), ACCENT)
		surv.name = "Survival"
		surv.pressed.connect(_on_survival)
		kit.role(surv, "primary")
		ms.add_child(surv)
		# ARMORY: the archer in the gear you own, four upgrades that last, the purse.
		var ar := add_screen("armory", "modes", _hero("armory"), false)
		bare(corner(ar, "←", kit.back_screen))
		title(ar, kit.tr("Armory").to_upper())
		for id in Eng.GEAR:
			var gr := GearRow.new(id, self)
			gr.name = "Gear_" + id
			gr.pressed.connect(_on_gear.bind(id))
			kit.role(gr, "choice")
			ar.add_child(gr)
			rows[id] = gr
		purse = Purse.new(self)
		ar.add_child(purse)

	func progress():
		return g.progress

	## No frame in any state (§19f): same tap area, the glyph lights up under the finger.
	func bare(b: Button, fs: int = 50) -> Button:
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.add_theme_font_size_override("font_size", fs)
		b.add_theme_color_override("font_color", Color.WHITE)
		b.add_theme_color_override("font_hover_color", ACCENT)
		b.add_theme_color_override("font_pressed_color", ACCENT)
		b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		b.add_theme_constant_override("outline_size", 12)
		return b

	func _arrow(parent: Control, glyph: String, step: int) -> Button:
		var b := Button.new()
		b.name = "Prev" if step < 0 else "Next"
		b.text = glyph
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_turn.bind(step))
		kit.role(b, "nav")
		parent.add_child(b)
		return bare(b, 90)

	func _turn(step: int) -> void:
		region = clampi(region + step, 0, 3)
		_refresh_map()

	func _on_isle(i: int) -> void:
		var n := region * Eng.REGION_SIZE + i + 1
		if progress().is_open(n):
			g.play_stage(n)
		else:
			(isles[i] as Isle).shake = 1.0

	func _on_diff(i: int) -> void:
		g.set_difficulty(i)
		_refresh_map()

	func _on_survival() -> void:
		g._start_mode("survival")

	func _on_gear(id: String) -> void:
		if g.buy_gear(id):
			(rows[id] as GearRow).flash = 1.0
			(heroes["armory"] as Art).cheer = 1.0
		else:
			(rows[id] as GearRow).no = 1.0
		_refresh_armory()

	func _refresh_map() -> void:
		var p = progress()
		var far: int = p.furthest()
		region_lbl.text = kit.tr(g.REGION_NAME[region]).to_upper()
		for i in isles.size():
			var n := region * Eng.REGION_SIZE + i + 1
			(isles[i] as Isle).setup(n, p.stars(n), p.is_open(n), n == far and p.stars(n) == 0, region, g)
		prev_btn.visible = region > 0
		next_btn.visible = region < 3
		for i in 3:
			var on: bool = i == int(p.data.diff)
			bare(diff_btns[i], 28)
			# the word sits low in its tall touch area, right on the line under the picked one
			for st in ["normal", "hover", "pressed"]:
				var sb: StyleBox = (kit.underline_box(GO) as StyleBox).duplicate() if on else StyleBoxEmpty.new()
				sb.content_margin_top = 38.0
				sb.content_margin_bottom = 4.0
				diff_btns[i].add_theme_stylebox_override(st, sb)
			diff_btns[i].add_theme_color_override("font_color", Color.WHITE if on else Color(1, 1, 1, 0.7))
		(heroes["map"] as Art).region = region
		(heroes["map"] as Art).queue_redraw()
		call_deferred("_layout")

	func _refresh_armory() -> void:
		for id in rows:
			(rows[id] as GearRow).queue_redraw()
		purse.queue_redraw()

	## Small grey Viral logo + "Ages 7+ · Cartoon violence · App v0.49.0 · game v5 · Nov 2026".
	func _build_footer(land: Control) -> void:
		footer = HBoxContainer.new()
		footer.name = "Footer"
		footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		footer.alignment = BoxContainer.ALIGNMENT_CENTER
		footer.add_theme_constant_override("separation", 10)
		land.add_child(footer)
		if ResourceLoader.exists(LOGO_PIC):
			var logo := TextureRect.new()
			logo.texture = load(LOGO_PIC)
			logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			logo.custom_minimum_size = Vector2(40, 40)
			logo.modulate = Color(1, 1, 1, 0.85)
			logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
			footer.add_child(logo)
		footer_text = kit.label("", 18, Color(1, 1, 1, 0.78), false, true)
		footer_text.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		footer_text.add_theme_constant_override("outline_size", 6)
		footer_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		footer.add_child(footer_text)

	func _footer_line() -> String:
		var parts: Array = []
		var catalog: Node = get_node_or_null("/root/Catalog")
		var game: Dictionary = {}
		if catalog != null and catalog.has_method("get_game"):
			game = catalog.get_game("sky_archers")
		if catalog != null and catalog.has_method("rating_text"):
			var r := str(catalog.rating_text(game))
			if r != "":
				parts.append(r)
		else:
			parts.append(kit.tr("Ages %d+") % 7)
		var ver: Control = kit._version_row() if kit.has_method("_version_row") else null
		if ver is Label:
			parts.append((ver as Label).text)
			ver.free()
		elif ver == null:
			# kits from 2026-12-14 return no version row (the Landing footer, STANDARDS §19b, shows it):
			# the installed pack version, else the published one
			var cat_v: Node = get_node_or_null("/root/Catalog")
			var pv := int(cat_v.local_version("sky_archers")) if cat_v != null and cat_v.has_method("local_version") else 0
			if pv <= 0:
				pv = int(game.get("version", 0))
			if pv > 0:
				parts.append("v%d" % pv)
		var made := str(game.get("added", CREATED))
		var ym := made.split("-")
		if ym.size() >= 2:
			parts.append("%s %s" % [kit.tr(MONTHS[clampi(int(ym[1]) - 1, 0, 11)]), ym[0]])
		return "  ·  ".join(parts)

	func _hero(id: String) -> Control:
		var h := Art.new("hero_" + id)
		heroes[id] = h
		add_child(h)
		move_child(h, 0)
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if id == "landing" and ResourceLoader.exists(HERO_PIC):
			h.pic = load(HERO_PIC)
		return h

	func on_screen(id: String) -> void:
		super(id)
		for k in heroes:
			(heroes[k] as Control).visible = k == id or (id == "" and k == "landing")
		if id == "landing" or id == "":
			_refresh_landing()
		elif id == "map":
			region = (progress().furthest() - 1) / Eng.REGION_SIZE
			_refresh_map()
		elif id == "armory":
			_refresh_armory()

	func set_active(on: bool) -> void:
		if on:
			on_screen("landing")

	func _refresh_landing() -> void:
		var saved := _saved_text()
		if saved != "":
			play_btn.text = kit.tr("Resume").to_upper() + "  ·  " + saved
		elif _survival_last():
			play_btn.text = kit.tr("PLAY") + "  ·  " + kit.tr("Survival").to_upper()
		else:
			play_btn.text = kit.tr("PLAY") + "  ·  " + kit.tr("Level %d") % progress().furthest()
		(pics["armory"] as Pic).show_state(kit.tr("Armory"), "", -1, false, false, progress().any_affordable())
		if footer_text != null:
			footer_text.text = _footer_line()
		call_deferred("_layout")

	func _saved_text() -> String:
		if not kit.cfg.has("resume") or not FileAccess.file_exists(str(kit.cfg.get("save_path", ""))):
			return ""
		return str(g.call("_resume_text"))

	func _survival_last() -> bool:
		return str(kit._last_mode().get("key", "")) == "survival"

	func _on_play() -> void:
		if _saved_text() != "":
			kit._on_resume()
		elif _survival_last():
			g._start_mode("survival")
		else:
			g.play_stage(progress().furthest())

	## Sideways layout. Landing: the art fills the screen; PLAY and the four pictures sit under the painted
	## title, between the archers. MAP: five islands climbing to the right. ARMORY: archer left, upgrades right.
	func layout_extra(s: Vector2) -> void:
		var u := clampf(minf(s.y / 720.0, s.x / 720.0), 0.5, 1.15)
		var colw := clampf(s.x * 0.40, 300.0, 560.0)
		var cx := (s.x - colw) / 2.0
		var ph := clampf(s.y * 0.145, 72.0, 112.0)
		var ih := clampf(s.y * 0.2, 96.0, 140.0)
		var py := minf(s.y * 0.35, s.y - 52.0 - ih - 14.0 - ph)
		play_btn.size = Vector2(colw, ph)
		play_btn.position = Vector2(cx, py)
		fit(play_btn, 40, colw - 60.0)
		var up := s.y > s.x
		if up:   # upright: under the painting
			colw = s.x * 0.82
			cx = (s.x - colw) * 0.5
			py = Art.art_top(s) + s.x * 0.563 + 40.0
			play_btn.size.x = colw
			play_btn.position = Vector2(cx, py)
			fit(play_btn, 40, colw - 60.0)
		var i := 0
		for id in ["levels", "armory", "records", "options"]:
			var b: Control = pics[id]
			var bw := (colw + 40.0) / 4.0
			b.size = Vector2(bw, ih)
			b.position = Vector2(cx - 20.0 + i * bw, py + maxf(ph, play_btn.get_combined_minimum_size().y) + 14.0)
			i += 1
		if footer != null:
			footer.position = Vector2(24, s.y - 52.0)
			footer.size = Vector2(s.x - 48.0, 44)
		if footer_text != null:
			fit(footer_text, 18, s.x - 48.0 - 60.0)
		# MAP
		var head := 40.0 + minf(s.y * 0.085, 96.0) * 1.3
		var foot := 104.0 * maxf(u, 0.75)
		var side := 106.0   # room for the region arrows
		var aw := (s.x - side * 2.0) / 5.0
		var iw := minf(aw * 1.02, 250.0)
		var space := s.y - head - foot
		var hh := minf(space * 0.8, iw * 1.25)
		for k in isles.size():
			var isl: Control = isles[k]
			var rise: float = (space - hh) * float([0.85, 0.35, 0.75, 0.2, 0.5][k])
			isl.size = Vector2(aw, hh)
			isl.position = Vector2(side + k * aw, head + rise)
			if up:   # upright: climb in a zigzag, 1 at the bottom
				var row := space / 5.6
				isl.size = Vector2(s.x * 0.36, row * 1.5)
				isl.position = Vector2(s.x * (0.13 if k % 2 == 0 else 0.51), head + (4 - k) * row)
		prev_btn.size = Vector2(100, 130)
		next_btn.size = Vector2(100, 130)
		prev_btn.position = Vector2(2, head + space * 0.5 - 65.0)
		next_btn.position = Vector2(s.x - 102.0, head + space * 0.5 - 65.0)
		var dw := minf(150.0 * u + 20.0, (s.x - 190.0) / 3.0)
		for k in 3:
			diff_btns[k].size = Vector2(dw, 98)
			diff_btns[k].position = Vector2(24.0 + k * dw, s.y - 100.0)
			fit(diff_btns[k], 28, dw - 12.0)
		surv.size = Vector2(150, foot)
		surv.position = Vector2(s.x - 168.0, s.y - foot - 6.0)
		# ARMORY
		var left := s.x * 0.36 if s.x > s.y else 0.0
		var top := head + 6.0 if s.x > s.y else s.y * 0.52
		var rh := (s.y - top - 14.0) / 4.0
		i = 0
		for id in rows:
			rows[id].size = Vector2(s.x - left - 24.0, minf(rh, 150.0))
			rows[id].position = Vector2(left, top + i * minf(rh, 150.0))
			i += 1
		purse.size = Vector2(220, 60)
		purse.position = Vector2(s.x - 240.0, 40.0 if not up else head - 6.0)


## One level on the map: its floating island, number, stars; the archer stands on the next one to beat.
class Isle extends Button:
	var n := 1
	var stars := 0
	var open := false
	var here := false
	var region := 0
	var game
	var t := 0.0
	var shake := 0.0

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())

	func setup(p_n: int, p_stars: int, p_open: bool, p_here: bool, p_region: int, p_game) -> void:
		n = p_n
		stars = p_stars
		open = p_open
		here = p_here
		region = p_region
		game = p_game
		queue_redraw()

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		t += delta
		shake = maxf(0.0, shake - delta * 2.5)
		if not game.reduced or shake > 0.0:
			queue_redraw()

	func _draw() -> void:
		if game == null or size.x < 10.0:
			return
		var w := minf(size.x * 0.98, size.y * 0.8)
		var tex: Texture2D = Figure.isle("skull" if game.voodoo_on else game.REGIONS[region], false)
		var bob := 0.0 if game.reduced else sin(t * 0.9 + n * 1.7) * 4.0
		var k := w / tex.get_width()
		var feet := Vector2(size.x * 0.5 + sin(shake * 22.0) * 7.0 * shake, size.y * 0.5 + bob)
		var hot := is_hovered() and open
		if here or hot:
			var gw := w * 1.5
			draw_texture_rect(Figure.glow_tex(), Rect2(feet - Vector2(gw, gw) * 0.5, Vector2(gw, gw)), false, Color(ACCENT, 0.35 + 0.12 * sin(t * 3.0)))
		var tint := Color.WHITE if open else Color(0.42, 0.45, 0.6, 0.85)
		draw_texture_rect(tex, Rect2(feet - Vector2(w * 0.5, 120.0 * k), Vector2(w, tex.get_height() * k)), false, tint)
		var fs := int(clampf(w * 0.23, 20.0, 50.0))
		if here:
			var p = game.progress
			var ar: int = p.gear("armor")
			var fk := w / 270.0
			Figure.draw(self, Transform2D.IDENTITY, feet, {"t": t, "k": fk, "bow": p.gear("bow"), "scarf": ar, "armor": {"helmet": 1, "chest": 1, "greaves": 1},
				"tiers": {"helmet": ar, "chest": ar, "greaves": ar}})
			draw_set_transform(Vector2.ZERO)
		if open:
			Pic.write(self, Vector2(0, feet.y + w * 0.29), str(n), size.x, fs, Color.WHITE)
		else:
			Pic.put(self, "lock", Rect2(feet + Vector2(-fs * 0.55, w * 0.09), Vector2(fs, fs) * 1.1))
		if stars > 0:
			var r := w * 0.075
			for i in 3:
				game.StarRow.star(self, feet + Vector2((i - 1) * r * 2.3, -r * 1.7 - (r * 0.5 if i == 1 else 0.0)), r, Color("ffd23a") if i < stars else Color(0.05, 0.08, 0.2, 0.75))
		elif n % 5 == 0 and not here:   # a captain waits here
			draw_texture_rect_region(Figure.ARMOR_TEX, Rect2(feet + Vector2(-w * 0.12, -w * 0.25), Vector2(w, w) * 0.24), Figure.region("helmet", 5), tint)


## One lasting upgrade: picture, name, what the next step gives, five pips, price. The whole row is the button.
class GearRow extends Button:
	var id := ""
	var menu
	var t := 0.0
	var flash := 0.0
	var no := 0.0

	func _init(p_id: String, p_menu) -> void:
		id = p_id
		menu = p_menu
		focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		t += delta
		if flash > 0.0 or no > 0.0 or menu.progress().can_buy(id):
			flash = maxf(0.0, flash - delta * 1.4)
			no = maxf(0.0, no - delta * 2.5)
			queue_redraw()

	func _effect(lv: int) -> String:
		match id:
			"armor":
				return menu.kit.tr("Each piece takes %d hits") % (lv + 1) if lv > 0 else menu.kit.tr("Each piece takes 1 hit")
			"bow":
				return menu.kit.tr("Arrows hit %d%% harder") % (lv * 20)
			"arm":
				return menu.kit.tr("Arm power refills %d%% faster") % (lv * 10)
		return menu.kit.tr("+%d health") % (lv * 12)

	func _draw() -> void:
		var p = menu.progress()
		var lv: int = p.gear(id)
		var can: bool = p.can_buy(id)
		var h := size.y
		var x := sin(no * 24.0) * 8.0 * no
		var isz := minf(h * 0.84, 110.0)
		var ic := Rect2(x + 6.0, (h - isz) * 0.5, isz, isz)
		if flash > 0.0 or can:
			draw_texture_rect(Figure.glow_tex(), ic.grow(isz * 0.35), false, Color(Color("8dff9a") if flash > 0.0 else ACCENT, maxf(flash, 0.35 + 0.15 * sin(t * 4.0))))
		if id == "armor":
			draw_texture_rect_region(Figure.ARMOR_TEX, ic, Figure.region("helmet", lv))
		else:
			Pic.put(self, GEAR_PIC[id], ic)
		var tx := x + isz + 22.0
		var pw := minf(150.0, size.x * 0.26)
		var tw := size.x - tx - pw - 10.0
		var fs := int(clampf(h * 0.26, 18.0, 32.0))
		var nm: String = menu.kit.tr(GEAR_NAME[id])
		if id == "armor":
			nm += " · " + menu.kit.tr(menu.g.Progress.ARMOR_NAMES[lv])
		Pic.write(self, Vector2(tx, h * 0.34), nm, tw, fs, ACCENT.lerp(Color.WHITE, 0.75 if not is_hovered() else 0.2), HORIZONTAL_ALIGNMENT_LEFT)
		var top: bool = lv >= Eng.GEAR_MAX
		var line: String = _effect(lv) if top else _effect(lv + 1)
		Pic.write(self, Vector2(tx, h * 0.34 + fs * 0.98), line, tw, int(fs * 0.68), Color(1, 1, 1, 0.88), HORIZONTAL_ALIGNMENT_LEFT)
		for i in Eng.GEAR_MAX:
			draw_rect(Rect2(tx + i * 34.0, h * 0.34 + fs * 1.35, 28.0, 7.0), Color("ffd23a") if i < lv else Color(1, 1, 1, 0.22))
		if top:
			Pic.write(self, Vector2(size.x - pw, h * 0.5 + 9.0), menu.kit.tr("MAX"), pw, 24, Color("8dff9a"))
		else:
			Pic.price_text(self, size.x - pw * 0.5 + x, h * 0.5 + 10.0, p.price(id), int(clampf(h * 0.25, 20.0, 30.0)), Color("ffd23a") if can else Color(1, 1, 1, 0.65), 1.0 if can else 0.6)
			if p.is_sub():   # the subscriber's gear price (25% off in coins): say so, small, under the price
				Pic.write(self, Vector2(size.x - pw, h * 0.5 + 10.0 + clampf(h * 0.25, 20.0, 30.0)), "★ -25%", pw, int(clampf(h * 0.15, 13.0, 18.0)), Color("8dff9a", 0.9))


## Coins in hand, top right of the Armory.
class Purse extends Control:
	var menu

	func _init(p_menu) -> void:
		menu = p_menu
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		Pic.price_text(self, size.x * 0.5, 40.0, menu.progress().coins(), 34, Color("ffd23a"))


## Every menu picture, drawn in code (the Landing uses the owner's key art): heroes, doors, the thread bow.
## kind: bow (the kit cards' thread), hero_landing, hero_map, hero_armory.
class Art extends Control:
	var kind := ""
	var pic: Texture2D = null
	var region := 0
	var cheer := 0.0
	var t := 0.0

	func _init(k: String) -> void:
		kind = k
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		visibility_changed.connect(_restart)

	func _restart() -> void:
		t = 0.0

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		t += delta
		cheer = maxf(0.0, cheer - delta * 1.2)
		# The Landing breathes for ever (slow drift + embers); the rest settle after their entry.
		if kind == "hero_landing" or kind == "hero_armory" or t < 2.5:
			queue_redraw()

	func _draw() -> void:
		var s := size
		if s.x <= 1.0:
			return
		match kind:
			"bow":
				_bow(s)
			"hero_landing":
				_landing(s)
			"hero_armory":
				_armory(s)
			_:
				_map(s)

	static func _ease(x: float) -> float:
		x = clampf(x, 0.0, 1.0)
		return 1.0 - pow(1.0 - x, 3.0)

	static func art_top(s: Vector2) -> float:
		return s.y * 0.1

	## The owner's art, covering the screen, drifting very slowly (a few % zoom), embers rising, a
	## soft dark floor so the footer reads.
	func _landing(s: Vector2) -> void:
		draw_rect(Rect2(Vector2.ZERO, s), Color("0b1d4d"))
		if pic != null:
			var ps := pic.get_size()
			var z := 1.0 + 0.03 * (0.5 - 0.5 * cos(t * 0.12))
			var sc := maxf(s.x / ps.x, s.y / ps.y) * z
			var w := ps * sc
			# across: centred; down: 0.3 (the painted title, high in the picture, stays whole on a wide window)
			var at := Vector2((s.x - w.x) * 0.5, (s.y - w.y) * 0.3)
			if s.y <= s.x:
				draw_texture_rect(pic, Rect2(at, w), false)
			if s.y > s.x:
				# upright window: the WHOLE painting across the top (its title is never cut, STANDARDS §9.2),
				# its edges melting into night; the menu stands under it
				var up_col := Color("00234a")
				var dn := Color("050d22")
				sc = s.x / ps.x
				at = Vector2(0, art_top(s))
				var hh := ps.y * sc
				draw_rect(Rect2(Vector2.ZERO, s), dn)
				draw_rect(Rect2(0, 0, s.x, at.y + 2.0), up_col)
				draw_texture_rect(pic, Rect2(at, ps * sc), false)
				for e in [[at.y, up_col, Color(up_col, 0.0)], [at.y + hh - 50.0, Color(dn, 0.0), dn]]:
					var y0: float = e[0]
					draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(s.x, y0), Vector2(s.x, y0 + 51.0), Vector2(0, y0 + 51.0)]), PackedColorArray([e[1], e[1], e[2], e[2]]))
			_wear(at, sc)
		_embers(s, 18)
		var n := 6
		for i in n:
			var k := float(i) / n
			draw_rect(Rect2(0, s.y * (0.8 + 0.2 * k), s.x, s.y * 0.2 / n + 1.0), Color(0.02, 0.03, 0.08, 0.12 + 0.5 * k))

	## Sparks drifting up (fire arrows' embers): one batched multiline.
	func _embers(s: Vector2, count: int) -> void:
		var lines := PackedVector2Array()
		for i in count:
			var sp := 18.0 + float(i * 37 % 23)
			var x := fposmod(float(i) * 197.0 + sin(t * 0.7 + i) * 30.0, s.x)
			var y := s.y - fposmod(t * sp + float(i) * 83.0, s.y * 0.9)
			lines.append(Vector2(x, y))
			lines.append(Vector2(x + 1.5, y + 5.0))
		draw_multiline(lines, Color(1.0, 0.62, 0.25, 0.55), 2.5)

	## The player's armour, drawn over the painted archer (owner 2026-12-22: "same little yellow dude" whether he
	## does well or badly). Nothing until the first armour is bought; the painting stays as it is.
	func _wear(at: Vector2, k: float) -> void:
		var g = _game()
		if g == null or g.progress.gear("armor") <= 0:
			return
		var lv: int = g.progress.gear("armor")
		var gl := 0.5 + 0.5 * sin(t * 1.6)
		var c: Vector2 = at + Vector2(168, 480) * k
		draw_texture_rect(Figure.glow_tex(), Rect2(c - Vector2(110, 130) * k, Vector2(220, 260) * k), false, Color(Figure.SCARF[lv], 0.12 + 0.10 * gl))
		# [piece, where in the painting (px), turn, size (px)]
		for w in [["greaves", Vector2(128, 545), 1.15, 52.0], ["greaves", Vector2(217, 535), -0.35, 52.0],
				["chest", Vector2(166, 487), -0.12, 80.0], ["helmet", Vector2(149, 439), -0.12, 72.0]]:
			draw_set_transform(at + w[1] * k, w[2], Vector2(k, k))
			Figure.draw_piece(self, w[0], lv, w[3], 1.0, 0)
		draw_set_transform(Vector2.ZERO)

	func _game():
		var n: Node = self
		while n != null and not ("progress" in n and "region_now" in n):
			n = n.get_parent()
		return n

	func _sky(s: Vector2, cols: Array) -> void:
		var pts := PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)])
		draw_polygon(pts, PackedColorArray([cols[0], cols[0], cols[1], cols[1]]))
		draw_texture_rect(Figure.glow_tex(), Rect2(-s.x * 0.2, s.y * 0.45, s.x * 1.4, s.y), false, cols[2])
		var st := PackedVector2Array()
		for i in 46:
			var p := Vector2(fposmod(i * 311.0, s.x), fposmod(i * 157.0, s.y * 0.6))
			st.append(p)
			st.append(p + Vector2(2, 0))
		draw_multiline(st, Color(1, 1, 1, 0.4), 2.0)

	func _skies() -> Array:
		var g = _game()
		if g.voodoo_on:
			return [Color("12051a"), Color("4a0e26"), Color(0.9, 0.2, 0.35, 0.3)]
		return g.SKIES[region]

	## MAP hero: the region's sky and its far islands.
	func _map(s: Vector2) -> void:
		_sky(s, _skies())
		var g = _game()
		var tex: Texture2D = Figure.isle("skull" if g.voodoo_on else g.REGIONS[region], false)
		for i in 7:
			var w := s.y * (0.10 + 0.03 * (i % 3))
			draw_texture_rect(tex, Rect2(fposmod(i * 0.173 * s.x + 40.0, s.x) - w * 0.5, s.y * (0.18 + 0.09 * (i * 3 % 7)), w, w * 0.86), false, Color(0.55, 0.6, 0.8, 0.35))

	## ARMORY hero: your archer, big, in everything you own.
	func _armory(s: Vector2) -> void:
		_sky(s, _skies())
		var g = _game()
		var wide := s.x > s.y
		var k := s.y / 300.0 if wide else s.y / 560.0
		k = minf(k, s.x * 0.36 / 120.0) if wide else k
		var feet := Vector2(s.x * 0.18, s.y * 0.74) if wide else Vector2(s.x * 0.4, s.y * 0.37)
		var tex: Texture2D = Figure.isle("skull" if g.voodoo_on else "meadow", true)
		var iw := 170.0 * k
		draw_texture_rect(tex, Rect2(feet.x - iw * 0.5, feet.y - 120.0 * iw / tex.get_width(), iw, iw * tex.get_height() / tex.get_width()), false)
		if cheer > 0.0:
			var r := (1.2 - cheer) * 150.0 * k
			draw_texture_rect(Figure.glow_tex(), Rect2(feet - Vector2(r, r + 60.0 * k), Vector2(r, r) * 2.0), false, Color(1.0, 0.85, 0.3, cheer))
		var ar: int = g.progress.gear("armor")
		Figure.draw(self, Transform2D.IDENTITY, feet, {"t": t, "k": k * 0.92, "pull": 0.5 + 0.5 * sin(t * 0.9), "dir": Vector2(1, -0.3).normalized(),
			"bow": g.progress.gear("bow"), "scarf": ar, "armor": {"helmet": 1, "chest": 1, "greaves": 1}, "tiers": {"helmet": ar, "chest": ar, "greaves": ar}})
		draw_set_transform(Vector2.ZERO)

	## Thread: a bow drawn back, then the arrow leaves (0.9 s), then rest.
	func _bow(s: Vector2) -> void:
		var c := Vector2(s.x * 0.42, s.y * 0.5)
		var r := minf(s.y * 0.42, s.x * 0.2)
		var pull := _ease(t / 0.6) if t < 0.6 else maxf(0.0, 1.0 - (t - 0.6) / 0.08)
		var pts := PackedVector2Array()
		for i in 13:
			var a := lerpf(-1.1, 1.1, float(i) / 12.0)
			pts.append(c + Vector2(cos(a) * r * 0.55, sin(a) * r))
		draw_polyline(pts, Color("d9a05a"), 4.0)
		var nock := c + Vector2(-r * 0.05 - pull * r * 0.55, 0)
		draw_line(pts[0], nock, Color(1, 1, 1, 0.8), 2.0)
		draw_line(pts[12], nock, Color(1, 1, 1, 0.8), 2.0)
		var fly := 0.0 if t < 0.6 else _ease((t - 0.6) / 0.5) * s.x * 0.5
		var tail := nock + Vector2(fly, 0)
		var tip := tail + Vector2(r * 1.1, 0)
		if tip.x < s.x + 20.0:
			draw_line(tail, tip, Color("f2d08a"), 3.0)
			draw_colored_polygon(PackedVector2Array([tip + Vector2(8, 0), tip + Vector2(-4, -6), tip + Vector2(-4, 6)]), ACCENT)
			draw_line(tail, tail + Vector2(-8, -6), ACCENT, 2.0)
			draw_line(tail, tail + Vector2(-8, 6), ACCENT, 2.0)
