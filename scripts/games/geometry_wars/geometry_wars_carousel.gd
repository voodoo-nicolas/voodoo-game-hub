extends RefCounted

## Neon Blast menus on the carousel standard (owner 2026-12-14: "sleek, lean, and easy to understand";
## menu-redesign skill, STOCK tier with the game's own drawn art: games/geometry_wars/MENU_MAP.md).
## Built on the shared base menu_carousel.gd; landscape, so the layout is this file's (layout_extra).
## Screens:
##   Landing:    the owner's nebula, a neon floor, the demon skull flying and firing at spirits;
##               title, PLAY (RESUME / the last mode / the next campaign level), CAMPAIGN, MODES,
##               🏆 ⚙, footer (grey Viral logo, age rating, version, month made).
##   MODES:      ENDLESS, TIME ATTACK, STAMPEDE, CHALLENGES (a door starts the mode).
##   CHALLENGES: UNARMED, SANCTUARY, COFFIN, BOSS RUSH.
##   Modes a campaign boss has not opened yet show locked, with the level that opens them
##   (before: they were hidden, so nobody knew they existed).
## CAMPAIGN opens the game's own star map (level select = a map, the standard's exception).
## Records, Options, How to Play and Pause are the kit's cards in the game's colours.
## Thread: the demon skull, flying in with its flame, top of every slide and card.

const Base = preload("res://scripts/games/geometry_wars/menu_carousel.gd")
const Ship = preload("res://scripts/games/geometry_wars/geometry_wars_ship.gd")
const Levels = preload("res://scripts/games/geometry_wars/geometry_wars_levels.gd")
const Campaign = preload("res://scripts/games/geometry_wars/geometry_wars_campaign.gd")
const HERO_PIC := "res://games/geometry_wars/landing_bg.jpg"
const LOGO_PIC := "res://games/geometry_wars/viral_logo.png"
const TITLE_FONT := "res://games/geometry_wars/title.ttf"
const ACCENT := Color("30e0ff")
const RED := Color("ff3355")
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
## When the game was first added (manifest "added"), used when the app's catalogue has no date.
const CREATED := "2026-09"
const SLIDE1 := ["evolved", "deadline", "waves"]
const SLIDE2 := ["pacifism", "king", "claustro", "bossrush"]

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
	return Art.new("skull")


class Menu extends Base:
	var play_btn: Button
	var play_sub: Label
	var camp_btn: Button
	var modes_btn: Button
	var title_lbl: Label
	var footer: HBoxContainer
	var footer_text: Label
	var doors := {}       # mode key -> door
	var heroes := {}

	func accent() -> Color:
		return ACCENT

	func thread_art() -> Control:
		return Art.new("skull")

	func build_screens() -> void:
		var land := add_screen("landing", "landing", _hero("landing"))
		corner(land, "←", kit._on_hub_pressed)
		title_lbl = title(land, "NEON BLAST")
		title_lbl.name = "Title"  # placed by layout_extra, not the base's Keyword row
		if ResourceLoader.exists(TITLE_FONT):
			title_lbl.add_theme_font_override("font", load(TITLE_FONT))
		title_lbl.add_theme_color_override("font_color", Color("c8f8ff"))
		title_lbl.add_theme_color_override("font_outline_color", Color(RED, 0.85))
		title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		play_btn = go_button("PLAY", _on_play, 130)
		play_btn.name = "Play"
		land.add_child(play_btn)
		play_sub = kit.label("", 22, Color(0.03, 0.08, 0.05), false, true)
		play_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		play_sub.clip_text = true
		play_btn.add_child(play_sub)
		play_sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		play_sub.offset_top = -40
		play_sub.offset_bottom = -8
		camp_btn = pill("", Color("ffc93a"), 30, 96, false)
		camp_btn.name = "Campaign"
		kit.role(camp_btn, "primary")
		camp_btn.pressed.connect(_open_campaign)
		land.add_child(camp_btn)
		modes_btn = pill(kit.tr("Modes").to_upper(), accent(), 30, 96, false)
		modes_btn.name = "Modes"
		kit.role(modes_btn, "primary")
		modes_btn.pressed.connect(kit.go_screen.bind("modes"))
		land.add_child(modes_btn)
		var rec := icon("🏆", kit.show_records)
		rec.name = "Records"
		land.add_child(rec)
		var opt := icon("⚙", kit._show_options)
		opt.name = "Options"
		land.add_child(opt)
		# [Dec-2026 audit] the kit's floating footer (STANDARDS §19b, kit_rollout landing_footer) replaces the
		# game's own pre-§19b one: _build_footer() is no longer called, `footer` stays null.
		for b in [play_btn, camp_btn, modes_btn, rec, opt]:
			_squash(b)
		# No boxes (owner 2026-12-18): CAMPAIGN, MODES, 🏆 ⚙ are bare glowing words; PLAY keeps its
		# green pill, the one thing to tap.
		_bare(camp_btn, Color("ffc93a"))
		_bare(modes_btn, accent())
		_bare(rec, accent())
		_bare(opt, accent())
		# MODES: three ways to play + the door to the challenges.
		var ms := add_screen("modes", "modes", _hero("modes"))
		corner(ms, "←", kit.back_screen)
		title(ms, kit.tr("Modes").to_upper())
		var row := door_row(ms)
		for k in SLIDE1:
			doors[k] = door(row, _mode_word(k), Art.new("mode_" + k), _start_mode.bind(k), _sub())
		doors["more"] = door(row, kit.tr("Challenges").to_upper(), Art.new("mode_more"), kit.go_screen.bind("challenges"), _sub())
		# CHALLENGES: the four strict modes.
		var cs := add_screen("challenges", "modes", _hero("challenges"))
		corner(cs, "←", kit.back_screen)
		title(cs, kit.tr("Challenges").to_upper())
		var row2 := door_row(cs)
		for k in SLIDE2:
			doors[k] = door(row2, _mode_word(k), Art.new("mode_" + k), _start_mode.bind(k), _sub())
		for k in doors:
			_squash(doors[k])

	func _mode_word(k: String) -> String:
		return kit.tr(str(Levels.CLASSIC[k].title)).to_upper()

	func _sub() -> Label:
		var l: Label = kit.label("", 20, Color(1, 1, 1, 0.75), false, true)
		l.name = "Sub"
		l.clip_text = true
		return l

	## Buttons squash a little on press and spring back (the in-game buttons do the same).
	func _squash(b: BaseButton) -> void:
		b.button_down.connect(_press.bind(b, true))
		b.button_up.connect(_press.bind(b, false))

	func _press(b: Control, down: bool) -> void:
		b.pivot_offset = b.size / 2.0
		var tw := b.create_tween()
		if down:
			tw.tween_property(b, "scale", Vector2(0.95, 0.95), 0.06)
		else:
			tw.tween_property(b, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _hero(id: String) -> Control:
		var h := Art.new("hero_" + id)
		heroes[id] = h
		add_child(h)
		move_child(h, 0)
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if ResourceLoader.exists(HERO_PIC):
			h.pic = load(HERO_PIC)
		return h

	## Small grey Viral logo + "Ages 7+ · Cartoon violence · App v0.49.0 · game v35 · Sep 2026".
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
			game = catalog.get_game("geometry_wars")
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
			var pv := int(cat_v.local_version("geometry_wars")) if cat_v != null and cat_v.has_method("local_version") else 0
			if pv <= 0:
				pv = int(game.get("version", 0))
			if pv > 0:
				parts.append("v%d" % pv)
		var made := str(game.get("added", CREATED))
		var ym := made.split("-")
		if ym.size() >= 2:
			parts.append("%s %s" % [kit.tr(MONTHS[clampi(int(ym[1]) - 1, 0, 11)]), ym[0]])
		return "  ·  ".join(parts)

	# ---------- what the buttons do ----------

	func _can_resume() -> bool:
		return kit.cfg.has("save_path") and FileAccess.file_exists(str(kit.cfg.save_path)) and str(g.call("_resume_text")) != ""

	func _mode_of(key: String) -> Dictionary:
		for m in kit._solo:
			if str(m.get("key", "")) == key:
				return m
		return {}

	## PLAY: the saved run, else the last mode played (the campaign = its next level), else Endless.
	func _on_play() -> void:
		if _can_resume():
			kit._on_resume()
			return
		var last := _last_key()
		if last == "campaign":
			var d := Campaign.load_progress()
			var id := _next_level(d)
			kit.play_now(g._start_level.bind(id, false, Campaign.chosen_drone(d)))
		else:
			_start_mode(last)

	func _last_key() -> String:
		var k := str(kit._last_mode().get("key", "evolved"))
		if k != "campaign" and not Campaign.mode_open(Campaign.load_progress(), k):
			k = "evolved"
		return k

	## The first open campaign level with no star yet (else the last).
	func _next_level(d: Dictionary) -> int:
		for id in range(1, Levels.count() + 1):
			if Campaign.is_open(d, id, false) and Campaign.stars_of(d, id, false) == 0:
				return id
		return Levels.count()

	func _open_campaign() -> void:
		var m := _mode_of("campaign")
		if not m.is_empty():
			kit.start_mode(m)

	func _start_mode(key: String) -> void:
		var lv := int(Levels.MODE_UNLOCK.get(key, 0))
		if lv > 0 and not Campaign.mode_open(Campaign.load_progress(), key):
			kit.help_toast(kit.tr("🔒 Beat the boss of Campaign level %d to open it") % lv, 2.4)
			return
		var m := _mode_of(key)
		if not m.is_empty():
			kit.start_mode(m)

	# ---------- refresh ----------

	func on_screen(id: String) -> void:
		super(id)
		for k in heroes:
			(heroes[k] as Control).visible = k == id or (id == "" and k == "landing")
		if id == "landing" or id == "":
			_refresh_landing()
		else:
			_refresh_doors()

	func set_active(on: bool) -> void:
		if on:
			on_screen("landing")

	func refresh() -> void:
		_refresh_landing()

	func _refresh_landing() -> void:
		var d := Campaign.load_progress()
		if _can_resume():
			play_btn.text = kit.tr("Resume").to_upper()
			play_sub.text = str(g.call("_resume_text"))
		else:
			play_btn.text = kit.tr("PLAY")
			var last := _last_key()
			if last == "campaign":
				play_sub.text = kit.tr("Campaign") + "  ·  " + kit.tr("Level %d") % _next_level(d)
			else:
				play_sub.text = kit.tr(str(Levels.CLASSIC[last].title))
		camp_btn.text = kit.tr("Campaign").to_upper() + "   ★ %d" % Campaign.total_stars(d, false)
		if footer_text != null:
			footer_text.text = _footer_line()
		call_deferred("_layout")

	func _refresh_doors() -> void:
		var d := Campaign.load_progress()
		var last := _last_key()
		var any_locked := false
		for k in doors:
			var b: Button = doors[k]
			var sub: Label = b.get_node("Sub")
			var art: Art = null
			for c in b.get_children():
				if c is Art:
					art = c
			if k == "more":
				var open_n := 0
				for m in SLIDE2:
					open_n += 1 if Campaign.mode_open(d, m) else 0
				sub.text = "%d / %d" % [open_n, SLIDE2.size()]
				continue
			var open := Campaign.mode_open(d, k)
			any_locked = any_locked or not open
			if art != null:
				art.locked = not open
			sub.text = "" if open else "🔒 " + kit.tr("Level %d") % int(Levels.MODE_UNLOCK[k])
			b.modulate = Color(1, 1, 1, 1) if open else Color(0.75, 0.75, 0.8, 0.9)
			_bare_door(b, k == last)
		_bare_door(doors["more"], false)
		# Was mark() (a green ring on the last mode played) + _solid() (glass panels): boxes,
		# dropped 2026-12-18 (owner: "lose these boxes"). The last one played has a green word.

	## A button as a bare glowing word: no box in any state.
	func _bare(b: Button, col: Color) -> void:
		for st in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		for k in ["font_color", "font_focus_color", "font_pressed_color"]:
			b.add_theme_color_override(k, col.lerp(Color.WHITE, 0.3))
		b.add_theme_color_override("font_hover_color", Color.WHITE)
		b.add_theme_color_override("font_outline_color", Color(col, 0.5))
		b.add_theme_constant_override("outline_size", 14)

	## A mode door with no frame: its picture and word over the nebula; the last mode played
	## has its word in green.
	func _bare_door(b: Button, picked: bool) -> void:
		for st in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		var w: Label = b.get_node_or_null("Word")
		if w:
			w.add_theme_color_override("font_color", GO if picked else Color.WHITE)

	## Doors read as solid glass panels over the nebula (mark() leaves them 55% see-through).
	func _solid(b: Button) -> void:
		for st in ["normal", "hover", "focus"]:
			var sb: StyleBoxFlat = b.get_theme_stylebox(st).duplicate()
			sb.bg_color = Color(sb.bg_color.r * 0.5, sb.bg_color.g * 0.5 + 0.01, sb.bg_color.b * 0.5 + 0.04, 0.82)
			b.add_theme_stylebox_override(st, sb)

	# ---------- layout (landscape) ----------

	## Landing: the left 45% is the menu column (title, PLAY, CAMPAIGN + MODES, icons), the right is
	## the hero's skull in flight; footer along the bottom. Mode slides: one wide row of four tall doors.
	func layout_extra(s: Vector2) -> void:
		var land: Control = screens["landing"]
		var pad := 24.0
		var colw := clampf(s.x * 0.4, 420.0, 760.0)
		var cx := maxf(pad + 8.0, s.x * 0.06)
		var top := 40.0 + 96.0 + 12.0
		var th := clampf(s.y * 0.14, 64.0, 150.0)
		title_lbl.position = Vector2(cx, top)
		title_lbl.size = Vector2(colw, th)
		fit(title_lbl, int(th * 0.82), colw)
		var ph := clampf(s.y * 0.17, 110.0, 150.0)
		var py := top + th + clampf(s.y * 0.05, 16.0, 48.0)
		play_btn.size = Vector2(colw, ph)
		play_btn.position = Vector2(cx, py)
		fit(play_btn, 46, colw - 60.0)
		play_sub.offset_top = -ph * 0.32
		fit(play_sub, 22, colw - 60.0)
		var py2 := py + ph + 18.0
		var half := (colw - 16.0) / 2.0
		camp_btn.size = Vector2(half, 96)
		camp_btn.position = Vector2(cx, py2)
		modes_btn.size = Vector2(half, 96)
		modes_btn.position = Vector2(cx + half + 16.0, py2)
		fit(camp_btn, 30, half - 48.0)
		fit(modes_btn, 30, half - 48.0)
		var rec: Control = land.get_node("Records")
		var opt: Control = land.get_node("Options")
		rec.position = Vector2(cx, py2 + 96.0 + 18.0)
		opt.position = Vector2(cx + 96.0 + 18.0, py2 + 96.0 + 18.0)
		var fy := maxf(py2 + 96.0 * 2.0 + 30.0, s.y - 56.0)
		if footer != null:
			footer.position = Vector2(pad, fy)
			footer.size = Vector2(s.x - pad * 2.0, 44)
		if footer_text != null:
			fit(footer_text, 18, s.x - pad * 2.0 - 60.0)
		(heroes["landing"] as Art).focus = Vector2(cx + colw + (s.x - cx - colw) * 0.5, s.y * 0.48)
		# Mode slides: title row, thread under it, a wide row of tall doors.
		for id in ["modes", "challenges"]:
			var scr: Control = screens[id]
			var kh := minf(s.y * 0.085, 96.0)
			var t: Control = scr.get_node("Thread")
			t.position = Vector2(s.x * 0.38, 40.0 + kh * 1.2)
			t.size = Vector2(s.x * 0.24, s.y * 0.13)
			var row: Control = scr.get_node("Doors")
			var rw := minf(s.x - 48.0, 1500.0)
			var dtop := 40.0 + kh * 1.2 + s.y * 0.13 + 8.0
			var dh := minf(s.y - dtop - 40.0, rw / 4.0 * 1.5)
			for b in row.get_children():
				b.custom_minimum_size.y = dh
			row.size = Vector2(rw, dh)
			row.position = Vector2((s.x - rw) / 2.0, dtop + maxf(0.0, (s.y - dtop - 40.0 - dh) * 0.4))


## Every menu picture, drawn in code over the owner's nebula: the heroes, the mode doors, the thread skull.
## kind: skull, mode_<key>, mode_more, hero_landing, hero_modes, hero_challenges.
## Lines are batched (one draw_multiline_colors per width, docs gotcha on draw_polyline cost).
class Art extends Control:
	var kind := ""
	var pic: Texture2D = null
	var t := 0.0
	var locked := false
	var focus := Vector2.ZERO   # hero_landing: where the skull flies (the half the menu leaves free)
	var _pts := PackedVector2Array()
	var _cols := PackedColorArray()
	var _wide := PackedVector2Array()
	var _wcols := PackedColorArray()
	var _sparks: Array = []    # hero: [pos, vel, age, col]
	var _burst_cycle := {}     # hero_landing: spirit index -> the orbit it last burst on

	func _init(k: String) -> void:
		kind = k
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		visibility_changed.connect(_restart)

	func _restart() -> void:
		t = 0.0
		_sparks.clear()

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		t += delta
		if kind.begins_with("hero"):
			for i in range(_sparks.size() - 1, -1, -1):
				var sp: Array = _sparks[i]
				sp[2] = float(sp[2]) + delta
				sp[0] = Vector2(sp[0]) + Vector2(sp[1]) * delta
				sp[1] = Vector2(sp[1]) * (1.0 - 2.2 * delta)
				if float(sp[2]) > 0.7:
					_sparks.remove_at(i)
		queue_redraw()

	# -- batched neon lines --
	func _seg(a: Vector2, b: Vector2, c: Color) -> void:
		_pts.append(a)
		_pts.append(b)
		_cols.append(c)
		_wide.append(a)
		_wide.append(b)
		_wcols.append(Color(c, c.a * 0.22))

	func _loop(pts: PackedVector2Array, c: Color) -> void:
		for i in pts.size():
			_seg(pts[i], pts[(i + 1) % pts.size()], c)

	func _flush(w: float) -> void:
		if not _wide.is_empty():
			draw_multiline_colors(_wide, _wcols, w * 3.5)
			draw_multiline_colors(_pts, _cols, w)
		_pts.clear()
		_cols.clear()
		_wide.clear()
		_wcols.clear()

	static func _poly(c: Vector2, r: float, n: int, rot: float) -> PackedVector2Array:
		var p := PackedVector2Array()
		for i in n:
			var a := rot + TAU * i / n
			p.append(c + Vector2(cos(a), sin(a)) * r)
		return p

	static func _ease(x: float) -> float:
		x = clampf(x, 0.0, 1.0)
		return 1.0 - pow(1.0 - x, 3.0)

	func _draw() -> void:
		var s := size
		if s.x <= 4.0 or s.y <= 4.0:
			return
		if kind == "skull":
			_thread(s)
		elif kind.begins_with("mode_"):
			_door(s, kind.substr(5))
		else:
			_hero(s)

	# -- the demon skull (the owner's ship), mouth along `d`, `k` px per square --
	func _skull(c: Vector2, d: Vector2, k: float, flame: float, a: float = 1.0) -> void:
		var xf := Transform2D(d.angle(), Vector2(k, k), 0.0, c)
		var p := Vector2(-d.y, d.x)
		var root: Vector2 = xf * Ship.FLAME_ROOT
		for layer in 3:
			var f: float = [1.0, 0.7, 0.4][layer] * (0.8 + 0.25 * sin(t * 17.0 + layer)) * flame
			var col: Color = [Color(1.0, 0.12, 0.22, 0.35 * a), Color(1.0, 0.35, 0.35, 0.75 * a), Color(1.0, 0.92, 0.9, 0.95 * a)][layer]
			var fl := PackedVector2Array()
			for i in 7:
				var u := i / 6.0
				fl.append(root - d * k * 1.6 * f * u + p * k * 0.28 * f * sin(PI * (0.15 + 0.85 * u)))
			for i in range(5, 0, -1):
				var u := i / 6.0
				fl.append(root - d * k * 1.6 * f * u - p * k * 0.28 * f * sin(PI * (0.15 + 0.85 * u)))
			draw_colored_polygon(fl, col)
		var body := PackedVector2Array()
		for v in Ship.OUTLINE:
			body.append(xf * Vector2(v))
		if Geometry2D.triangulate_polygon(body).size() > 0:
			draw_colored_polygon(body, Color(0.03, 0.05, 0.09, 0.95 * a))
		for slit in Ship.SLITS:
			var sp := PackedVector2Array()
			for v in slit:
				sp.append(xf * Vector2(v))
			if Geometry2D.triangulate_polygon(sp).size() > 0:
				draw_colored_polygon(sp, Color(1.0, 0.2, 0.3, 0.95 * a))
		_loop(body, Color(0.7, 0.95, 1.0, a))
		_flush(maxf(1.5, k * 0.06))

	# -- an enemy from the game, drawn as it looks in play (owner 2026-12-18: the menus showed
	#    shapes that never appear; was a spinning square / diamond / cross / triangle) --
	## kind_i picks: 0 grunt eye, 1 wanderer crossbones, 2 weaver tiki mask, 3 spinner,
	## 4 proton sprite, 5 neutron rune orb (colours as Core.COLORS).
	const ENEMY_COLS := [Color("ff4f9a"), Color("f2e6b8"), Color("3aff9a"), Color("ff8c2b"), Color("6ad8ff"), Color("2be0c0")]
	func _spirit(c: Vector2, r: float, kind_i: int, a: float = 1.0) -> void:
		var col: Color = ENEMY_COLS[kind_i % ENEMY_COLS.size()]
		col.a = a
		var spin := t * 3.0 + kind_i
		match kind_i % 6:
			0:  # grunt: a stalking eye, its pupil wandering
				var lid := PackedVector2Array()
				for i in 13:
					var x := -1.0 + i / 6.0
					lid.append(c + Vector2(x * r * 1.35, -(1.0 - x * x) * r * 0.8))
				for i in range(11, 0, -1):
					var x := -1.0 + i / 6.0
					lid.append(c + Vector2(x * r * 1.35, (1.0 - x * x) * r * 0.8))
				_loop(lid, col)
				var look := Vector2(cos(t * 1.3 + kind_i), sin(t * 0.9)) * r * 0.3
				_loop(_poly(c + look, r * 0.42, 14, 0.0), col)
				_loop(_poly(c + look, r * 0.15, 8, 0.0), Color(1, 0.9, 0.95, a))
			1:  # wanderer: crossbones, tumbling
				for i in 2:
					var ang := spin * 1.2 + i * PI / 2.0 + PI / 4.0
					var d := Vector2(cos(ang), sin(ang)) * r * 1.15
					_seg(c - d, c + d, col)
					for e in [c - d, c + d]:
						var p := Vector2(-d.y, d.x).normalized() * r * 0.22
						_loop(_poly(e + p, r * 0.2, 8, 0.0), col)
						_loop(_poly(e - p, r * 0.2, 8, 0.0), col)
			2:  # weaver: a swaying tiki mask
				var sway := sin(spin * 0.6) * 0.18
				var m := [Vector2(-0.85, -0.9), Vector2(0.85, -0.9), Vector2(0.95, 0.1), Vector2(0.55, 1.05), Vector2(-0.55, 1.05), Vector2(-0.95, 0.1)]
				var pts := PackedVector2Array()
				for v in m:
					pts.append(c + ((v as Vector2) * r * 1.2).rotated(sway))
				_loop(pts, col)
				for sd in [-1.0, 1.0]:
					_seg(c + (Vector2(sd * 0.62, -0.42) * r).rotated(sway), c + (Vector2(sd * 0.18, -0.25) * r).rotated(sway), col)
				for i in 6:
					_seg(c + (Vector2(-0.5 + i / 6.0, 0.45 + (0.18 if i % 2 == 1 else 0.0)) * r).rotated(sway),
						c + (Vector2(-0.5 + (i + 1) / 6.0, 0.45 + (0.18 if i % 2 == 0 else 0.0)) * r).rotated(sway), col)
			3:  # spinner: three lobes spinning together
				for i in 3:
					var ang := spin * 1.3 + i * TAU / 3.0
					_loop(_poly(c + Vector2(cos(ang), sin(ang)) * r * 0.55, r * 0.55, 14, 0.0), col)
			4:  # proton: a little sprite with two eyes, skittering
				var jit := Vector2(sin(t * 31.0 + kind_i), cos(t * 27.0)) * r * 0.12
				_loop(_poly(c + jit, r * 0.9, 14, 0.0), col)
				for sd in [-1.0, 1.0]:
					_loop(_poly(c + jit + Vector2(sd * r * 0.32, -r * 0.1), r * 0.14, 6, 0.0), Color(1, 1, 1, a))
			_:  # neutron: a rune orb, a turning triangle inside
				_loop(_poly(c, r * 1.05, 20, 0.0), col)
				_loop(_poly(c, r * 0.62, 3, spin * 1.5), col)

	# -- the heroes: the owner's nebula + a neon floor; the Landing adds the skull's fight --
	func _hero(s: Vector2) -> void:
		draw_rect(Rect2(Vector2.ZERO, s), Color("050a1a"))
		var cam := {"hero_landing": [1.0, Vector2(0.5, 0.45)], "hero_modes": [1.18, Vector2(0.3, 0.4)], "hero_challenges": [1.3, Vector2(0.75, 0.6)]}.get(kind, [1.0, Vector2(0.5, 0.5)]) as Array
		if pic != null:
			var ps := pic.get_size()
			var z := float(cam[0]) * (1.0 + 0.04 * (0.5 - 0.5 * cos(t * 0.1)))
			var sc := maxf(s.x / ps.x, s.y / ps.y) * z
			var w := ps * sc
			var f: Vector2 = cam[1]
			var tint := Color(1, 0.82, 0.86) if kind == "hero_challenges" else Color(1, 1, 1)
			draw_texture_rect(pic, Rect2((s - w) * f + Vector2(sin(t * 0.07), cos(t * 0.05)) * 10.0, w), false, tint)
		# darken towards the menu column / doors so text reads
		var n := 10
		for i in n:
			var k := float(i) / n
			if kind == "hero_landing":
				draw_rect(Rect2(s.x * 0.55 * k, 0, s.x * 0.55 / n + 1.0, s.y), Color(0.01, 0.02, 0.06, 0.55 * (1.0 - k)))
			else:
				draw_rect(Rect2(0, s.y * k, s.x, s.y / n + 1.0), Color(0.01, 0.02, 0.06, 0.15 + 0.35 * k))
		_floor(s)
		if kind == "hero_landing":
			_fight(s)
		else:
			# a few spirits drifting far off (the swarm waiting), no ship
			for i in 6:
				var c := Vector2(fposmod(i * 331.0 + t * (14.0 + i * 3.0), s.x + 80.0) - 40.0, s.y * (0.2 + 0.11 * i) + sin(t + i) * 12.0)
				_spirit(c, 12.0 + 3.0 * (i % 3), i, 0.35)
			_flush(2.0)
		_draw_sparks()
		# dust motes rising slowly (depth)
		var dust := PackedVector2Array()
		for i in 26:
			var x := fposmod(i * 197.0 + sin(t * 0.4 + i) * 20.0, s.x)
			var y := s.y - fposmod(t * (10.0 + i % 7 * 3.0) + i * 83.0, s.y)
			dust.append(Vector2(x, y))
			dust.append(Vector2(x, y + 2.5))
		draw_multiline(dust, Color(0.7, 0.9, 1.0, 0.35), 2.5)

	## A neon grid floor in perspective under the horizon, rippling towards you.
	func _floor(s: Vector2) -> void:
		var hz := s.y * 0.7
		var col := RED if kind == "hero_challenges" else ACCENT
		for i in 8:
			var k := float(i) / 8.0
			draw_rect(Rect2(0, hz + (s.y - hz) * k, s.x, (s.y - hz) / 8.0 + 1.0), Color(0.0, 0.01, 0.04, 0.35 + 0.4 * k))
		var lines := PackedVector2Array()
		var cols := PackedColorArray()
		var vx := s.x * 0.5
		for i in range(-14, 15):
			var xb := vx + i * s.x * 0.12
			lines.append(Vector2(vx + i * s.x * 0.012, hz))
			lines.append(Vector2(xb, s.y))
			cols.append(Color(col, 0.28))
		var sp := fposmod(t * 0.35, 1.0)
		for j in 9:
			var u := (j + sp) / 9.0
			var y := hz + (s.y - hz) * u * u
			lines.append(Vector2(0, y))
			lines.append(Vector2(s.x, y))
			cols.append(Color(col, 0.08 + 0.35 * u))
		draw_multiline_colors(lines, cols, 1.6)
		# the horizon glows
		draw_rect(Rect2(0, hz - 1.0, s.x, 2.0), Color(col, 0.7))
		for i in 6:
			draw_rect(Rect2(0, hz - 3.0 * (i + 1), s.x, 3.0), Color(col, 0.07 * (6 - i) / 6.0))

	## The Landing's little fight: the skull loops round `focus`, pins stream out, spirits drift in and
	## burst into sparks when the stream reaches them. Pure decoration: nothing to tap.
	func _fight(s: Vector2) -> void:
		var f := focus if focus != Vector2.ZERO else Vector2(s.x * 0.72, s.y * 0.48)
		var R := minf(s.x * 0.18, s.y * 0.28)
		var a := t * 0.55
		var pos := f + Vector2(cos(a) * R, sin(a * 2.0) * R * 0.45)
		var vel := Vector2(-sin(a) * R, cos(a * 2.0) * R * 0.9)
		var dir := vel.normalized()
		var k := clampf(s.y * 0.075, 30.0, 96.0)
		# spirits: six on slow orbits further out
		var spirits: Array = []
		for i in 6:
			var cyc := t * 0.23 + i / 6.0
			var life := fposmod(cyc, 1.0)
			var ang := TAU * i / 6.0 + t * 0.15
			var c := f + Vector2(cos(ang), sin(ang) * 0.6) * R * (2.2 - 1.1 * life)
			spirits.append([c, i, life, int(cyc)])
		# aim at the nearest spirit in front
		var target: Vector2 = spirits[0][0]
		var best := INF
		for sp in spirits:
			var dd: float = (Vector2(sp[0]) - pos).length()
			if dd < best:
				best = dd
				target = sp[0]
		var aim := (target - pos).normalized()
		# the pin stream: dashes along the aim line, moving outwards
		var pins := PackedVector2Array()
		var reach := best
		for i in 8:
			var u := fposmod(t * 3.2 + i / 8.0, 1.0)
			var p := pos + aim * (k * 1.2 + reach * u)
			pins.append(p)
			pins.append(p + aim * k * 0.45)
		draw_multiline(pins, Color(1.0, 0.75, 0.3, 0.25), 7.0)
		draw_multiline(pins, Color(1, 0.95, 0.85), 2.2)
		# spirits burst as their life ends, new ones fade in
		for sp in spirits:
			var life: float = sp[2]
			if life > 0.93 and int(_burst_cycle.get(int(sp[1]), -1)) != int(sp[3]):
				_burst_cycle[int(sp[1])] = int(sp[3])
				_burst(Vector2(sp[0]), int(sp[1]))
			_spirit(Vector2(sp[0]), k * (0.45 + 0.1 * sin(t * 3.0 + int(sp[1]))), int(sp[1]), clampf(life * 6.0, 0.0, 1.0) * (1.0 - smoothstep(0.88, 0.95, life)))
		_flush(2.4)
		# soft light under the ship, then the ship
		_skull(pos, dir, k, 0.7 + 0.3 * sin(t * 2.0))

	func _burst(p: Vector2, i: int) -> void:
		if _sparks.size() > 120:
			return
		var cols := ENEMY_COLS
		for j in 10:
			var ang := randf() * TAU
			_sparks.append([p, Vector2(cos(ang), sin(ang)) * randf_range(120.0, 360.0), 0.0, cols[i % cols.size()]])

	func _draw_sparks() -> void:
		if _sparks.is_empty():
			return
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		for sp in _sparks:
			var p: Vector2 = sp[0]
			var v: Vector2 = sp[1]
			pts.append(p)
			pts.append(p - v * 0.04)
			cols.append(Color(sp[3], 1.0 - float(sp[2]) / 0.7))
		draw_multiline_colors(pts, cols, 2.5)

	## Thread: the skull flies in from the left with a long flame, settles, hovers.
	func _thread(s: Vector2) -> void:
		var e := _ease(t / 0.7)
		var c := Vector2(lerpf(-s.x * 0.2, s.x * 0.55, e), s.y * 0.5 + sin(t * 2.2) * s.y * 0.06)
		var k := minf(s.y * 0.4, s.x * 0.14)
		_skull(c, Vector2.RIGHT, k, 1.4 - 0.7 * e)

	## Door pictures, one per mode, drawn from the game's own things.
	func _door(s: Vector2, key: String) -> void:
		var c := s / 2.0
		var m := minf(s.x, s.y)
		var k := m * 0.11
		var a := 0.45 if locked else 1.0
		match key:
			"evolved":  # the swarm circling the skull, for ever
				for i in 8:
					var ang := t * 0.8 + TAU * i / 8.0
					_spirit(c + Vector2(cos(ang), sin(ang)) * m * 0.36, m * 0.06, i, a)
				_flush(2.0)
				_skull(c, Vector2(cos(t * 0.8 + PI / 2.0), sin(t * 0.8 + PI / 2.0)), k, 0.8, a)
			"deadline":  # a clock face sweeping
				var ring := _poly(c, m * 0.38, 40, 0.0)
				_loop(ring, Color(1.0, 0.85, 0.35, a))
				for i in 12:
					var ang := TAU * i / 12.0
					_seg(c + Vector2(cos(ang), sin(ang)) * m * 0.32, c + Vector2(cos(ang), sin(ang)) * m * 0.37, Color(1, 1, 1, 0.7 * a))
				var hand := -PI / 2.0 + fposmod(t * 0.9, TAU)
				_seg(c, c + Vector2(cos(hand), sin(hand)) * m * 0.33, Color(1.0, 0.35, 0.4, a))
				_flush(2.5)
				_skull(c + Vector2(0, m * 0.02), Vector2.RIGHT, k * 0.7, 0.5, a)
			"waves":  # a wall of darts marching in
				var x := fposmod(t * m * 0.25, m * 0.6) - m * 0.3
				for j in 6:
					var p := c + Vector2(x + m * 0.1, (j - 2.5) * m * 0.13)
					_loop(PackedVector2Array([p + Vector2(-m * 0.05, -m * 0.03), p + Vector2(m * 0.05, 0), p + Vector2(-m * 0.05, m * 0.03)]), Color(1.0, 0.45, 0.25, a))
				_flush(2.0)
				_skull(c - Vector2(m * 0.3, 0), Vector2.RIGHT, k * 0.8, 0.6, a)
			"more":  # four small glyphs of the challenges
				var q := m * 0.22
				_loop(_poly(c + Vector2(-q, -q), m * 0.1, 4, PI / 4.0), Color(1.0, 0.85, 0.35))   # coffin box
				_loop(_poly(c + Vector2(q, -q), m * 0.1, 24, 0.0), Color(1.0, 0.8, 0.3))          # candle circle
				_seg(c + Vector2(-q - m * 0.08, q - m * 0.08), c + Vector2(-q + m * 0.08, q + m * 0.08), Color(1.0, 0.35, 0.4))
				_seg(c + Vector2(-q - m * 0.08, q + m * 0.08), c + Vector2(-q + m * 0.08, q - m * 0.08), Color(1.0, 0.35, 0.4))
				_loop(_poly(c + Vector2(q, q), m * 0.11, 8, t), Color(1.0, 0.3, 0.6))              # a boss
				_flush(2.5)
			"pacifism":  # no pins (a pin inside a red no-sign); the skull flies through a seal instead
				var nc := c + Vector2(0, -m * 0.1)
				_seg(nc + Vector2(-m * 0.17, 0), nc + Vector2(m * 0.15, 0), Color(0.9, 0.95, 1.0, a))
				_loop(_poly(nc + Vector2(-m * 0.17, 0), m * 0.03, 8, 0.0), Color(1.0, 0.7, 0.2, a))
				_loop(_poly(nc, m * 0.22, 32, 0.0), Color(1.0, 0.3, 0.35, a))
				_seg(nc + Vector2(-m * 0.155, -m * 0.155), nc + Vector2(m * 0.155, m * 0.155), Color(1.0, 0.3, 0.35, a))
				var gc := c + Vector2(0, m * 0.3)
				var ga := sin(t * 1.2) * 0.5
				var gd := Vector2(cos(ga), sin(ga)) * m * 0.22
				_seg(gc - gd, gc + gd, Color(1.0, 0.9, 0.4, a))
				_loop(_poly(gc - gd, m * 0.025, 6, 0.0), Color(1.0, 0.9, 0.4, a))
				_loop(_poly(gc + gd, m * 0.025, 6, 0.0), Color(1.0, 0.9, 0.4, a))
				_flush(3.0)
			"king":  # three candle circles, one lit
				for i in 3:
					var p := c + Vector2((i - 1) * m * 0.28, (i % 2) * m * 0.12)
					var lit := i == int(t / 1.5) % 3
					_loop(_poly(p, m * 0.12, 28, 0.0), Color(1.0, 0.8, 0.3, a * (1.0 if lit else 0.35)))
				_flush(2.5)
				var lp := c + Vector2((int(t / 1.5) % 3 - 1) * m * 0.28, (int(t / 1.5) % 3 % 2) * m * 0.12)
				_skull(lp, Vector2.UP, k * 0.55, 0.5, a)
			"claustro":  # a tiny box with the skull pressed inside
				var r := Rect2(c - Vector2(m * 0.24, m * 0.17), Vector2(m * 0.48, m * 0.34))
				_loop(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), Color(0.75, 0.8, 1.0, a))
				for i in 4:
					var p := r.get_center() + Vector2(cos(t + i * 1.6), sin(t * 1.3 + i)) * Vector2(m * 0.17, m * 0.1)
					_spirit(p, m * 0.035, i, a)
				_flush(2.5)
				_skull(r.get_center(), Vector2(cos(t * 0.5), sin(t * 0.5)), k * 0.6, 0.4, a)
			"bossrush":  # a horned boss crown pulsing
				var p := c + Vector2(0, -m * 0.02)
				var sc := 1.0 + 0.05 * sin(t * 3.0)
				_loop(_poly(p, m * 0.3 * sc, 8, t * 0.3), Color(1.0, 0.3, 0.45, a))
				_loop(_poly(p, m * 0.18 * sc, 5, -t * 0.6), Color(1.0, 0.6, 0.3, a))
				_loop(PackedVector2Array([p + Vector2(-m * 0.2, -m * 0.2), p + Vector2(-m * 0.3, -m * 0.4), p + Vector2(-m * 0.1, -m * 0.26)]), Color(1.0, 0.3, 0.45, a))
				_loop(PackedVector2Array([p + Vector2(m * 0.2, -m * 0.2), p + Vector2(m * 0.3, -m * 0.4), p + Vector2(m * 0.1, -m * 0.26)]), Color(1.0, 0.3, 0.45, a))
				_flush(2.5)
		if locked:
			# a padlock in the corner
			var lc := Vector2(s.x - m * 0.14, m * 0.14)
			draw_rect(Rect2(lc - Vector2(m * 0.06, m * 0.02), Vector2(m * 0.12, m * 0.09)), Color(0.85, 0.88, 0.95))
			_loop(_poly(lc + Vector2(0, -m * 0.02), m * 0.045, 12, PI), Color(0.85, 0.88, 0.95))
			_flush(2.5)
