extends RefCounted

## Archery Clash 2D menus on the carousel standard (owner 2026-12-13: "sleek, lean, easy to understand";
## menu-redesign skill, STOCK tier: see games/sky_archers/MENU_MAP.md). Built on the shared base
## menu_carousel.gd; the first sideways (landscape) game on it, so the layout is its own (layout_extra).
## Screens: Landing (owner's key art, PLAY, LEVEL, 🏆 ⚙, footer) -> LEVEL (Easy / Normal / Hard).
## Records, Options, How to Play and Pause are the kit's cards in the game's colours.
## Thread motif: a small bow that draws and looses an arrow as each slide opens.
## Footer (owner 2026-12-13): small grey Viral skull logo, age rating, version, month the game was made.

const Base = preload("res://scripts/games/sky_archers/menu_carousel.gd")
const HERO_PIC := "res://games/sky_archers/landing_bg.jpg"
const LOGO_PIC := "res://games/sky_archers/viral_logo.png"
const ACCENT := Color("ff8a1e")
const LIME := Color("22ee77")
const LEVEL_KEYS := ["easy", "normal", "hard"]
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
	var level_btn: Button
	var footer: HBoxContainer
	var footer_text: Label
	var doors: Array = []
	var heroes := {}

	func accent() -> Color:
		return ACCENT

	func thread_art() -> Control:
		return Art.new("bow")

	func build_screens() -> void:
		# Landing: the owner's key art (title painted in), PLAY, LEVEL, 🏆 ⚙, footer.
		var land := add_screen("landing", "landing", _hero("landing"))
		corner(land, "←", kit._on_hub_pressed)
		play_btn = go_button("PLAY", _on_play, 112)
		play_btn.name = "Play"
		land.add_child(play_btn)
		level_btn = pill("", accent(), 30, 96, false)
		level_btn.name = "Level"
		kit.role(level_btn, "primary")
		level_btn.pressed.connect(kit.go_screen.bind("level"))
		land.add_child(level_btn)
		var rec := icon("🏆", kit.show_records)
		rec.name = "Records"
		land.add_child(rec)
		var opt := icon("⚙", kit._show_options)
		opt.name = "Options"
		land.add_child(opt)
		# [Dec-2026 audit] the kit's floating footer (STANDARDS §19b, kit_rollout landing_footer) replaces the
		# game's own pre-§19b one: _build_footer() is no longer called, `footer` stays null.
		# LEVEL: how well the enemy archers aim (one decision, three doors; a door starts the run).
		var ls := add_screen("level", "setup", _hero("level"))
		corner(ls, "←", kit.back_screen)
		title(ls, kit.tr("Level").to_upper())
		var row := door_row(ls)
		for i in 3:
			doors.append(door(row, kit.tr(LEVEL_NAMES[i]).to_upper(), Art.new("level%d" % i), _start.bind(i)))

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
		var lv := _level()
		for i in doors.size():
			mark(doors[i], i == lv)
		if id == "landing" or id == "":
			_refresh_landing()

	func set_active(on: bool) -> void:
		if on:
			on_screen("landing")

	func _refresh_landing() -> void:
		var wave := _saved_wave()
		play_btn.text = (kit.tr("Resume").to_upper() + "  ·  " + kit.tr("Wave %d") % wave) if wave > 0 else kit.tr("PLAY")
		level_btn.text = kit.tr("Level").to_upper() + ": " + kit.tr(LEVEL_NAMES[_level()]).to_upper()
		if footer_text != null:
			footer_text.text = _footer_line()
		call_deferred("_layout")

	## Wave of the saved run, 0 = none.
	func _saved_wave() -> int:
		if not kit.cfg.has("resume") or not FileAccess.file_exists(str(kit.cfg.get("save_path", ""))):
			return 0
		return int(g.call("_saved_wave")) if g.has_method("_saved_wave") else 1

	## The level PLAY starts: the last one played, else Normal.
	func _level() -> int:
		var last: Dictionary = kit._last_mode()
		return maxi(0, LEVEL_KEYS.find(str(last.get("key", "normal"))))

	func _on_play() -> void:
		if _saved_wave() > 0:
			kit._on_resume()
		else:
			_start(_level())

	func _start(i: int) -> void:
		for m in kit._solo:
			if str(m.get("key", "")) == LEVEL_KEYS[i]:
				kit.start_mode(m)
				return

	## Sideways layout: the key art fills the screen, the title is painted in its top; the buttons sit
	## in a column under it, the footer along the bottom. LEVEL: three tall doors side by side.
	func layout_extra(s: Vector2) -> void:
		var land: Control = screens["landing"]
		var colw := clampf(s.x * 0.42, 300.0, 600.0)
		var cx := (s.x - colw) / 2.0
		var ph := clampf(s.y * 0.15, 96.0, 124.0)
		var py := s.y * 0.47
		play_btn.size = Vector2(colw, ph)
		play_btn.position = Vector2(cx, py)
		fit(play_btn, 46, colw - 60.0)
		var gap := 16.0
		var lw := colw - 96.0 * 2.0 - gap * 2.0
		level_btn.size = Vector2(lw, 96)
		level_btn.position = Vector2(cx, py + ph + 18.0)
		fit(level_btn, 30, lw - 48.0)
		var rec: Control = land.get_node("Records")
		var opt: Control = land.get_node("Options")
		rec.position = Vector2(cx + lw + gap, py + ph + 18.0)
		opt.position = Vector2(cx + lw + gap * 2.0 + 96.0, py + ph + 18.0)
		var fy := maxf(py + ph + 18.0 + 96.0 + 10.0, s.y - 52.0)
		if footer != null:
			footer.position = Vector2(24, fy)
			footer.size = Vector2(s.x - 48.0, 44)
		if footer_text != null:
			fit(footer_text, 18, s.x - 48.0 - 60.0)
		# LEVEL: wide row of tall doors, the thread under the title.
		var ls: Control = screens["level"]
		var kh := minf(s.y * 0.085, 96.0)
		var th: Control = ls.get_node("Thread")
		th.position = Vector2(s.x * 0.38, 40.0 + kh * 1.3)
		th.size = Vector2(s.x * 0.24, s.y * 0.1)
		var row: Control = ls.get_node("Doors")
		var rw := minf(s.x - 48.0, 1000.0)
		var top := 40.0 + kh * 1.3 + s.y * 0.1 + 8.0
		var dh := s.y - top - 28.0
		for b in row.get_children():
			b.custom_minimum_size.y = dh
		row.size = Vector2(rw, dh)
		row.position = Vector2((s.x - rw) / 2.0, top)


## Every menu picture, drawn in code (the Landing uses the owner's key art): heroes, doors, the thread bow.
## kind: bow, level0..2, hero_landing, hero_level.
class Art extends Control:
	var kind := ""
	var pic: Texture2D = null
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
		# The Landing breathes for ever (slow drift + embers); the rest settle after their entry.
		if kind == "hero_landing" or kind == "hero_level" or t < 2.5:
			queue_redraw()

	func _draw() -> void:
		var s := size
		if s.x <= 1.0:
			return
		match kind:
			"bow":
				_bow(s)
			"level0", "level1", "level2":
				_target(s, int(kind.substr(5)))
			"hero_landing":
				_landing(s)
			_:
				_level_hero(s)

	static func _ease(x: float) -> float:
		x = clampf(x, 0.0, 1.0)
		return 1.0 - pow(1.0 - x, 3.0)

	## The owner's art, covering the screen, drifting very slowly (a few % zoom), embers rising, a
	## soft dark floor so the footer reads.
	func _landing(s: Vector2) -> void:
		draw_rect(Rect2(Vector2.ZERO, s), Color("0b1d4d"))
		if pic != null:
			var ps := pic.get_size()
			var z := 1.0 + 0.03 * (0.5 - 0.5 * cos(t * 0.12))
			var sc := maxf(s.x / ps.x, s.y / ps.y) * z
			var w := ps * sc
			draw_texture_rect(pic, Rect2(Vector2((s.x - w.x) * 0.5, (s.y - w.y) * 0.3), w), false)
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

	## LEVEL hero: night sky over floating islands, archers far off on both sides.
	func _level_hero(s: Vector2) -> void:
		var n := 14
		for i in n:
			draw_rect(Rect2(0, s.y * i / n, s.x, s.y / n + 1.0), Color("081538").lerp(Color("1d4a8f"), float(i) / n))
		# stars
		var st := PackedVector2Array()
		for i in 40:
			var p := Vector2(fposmod(i * 311.0, s.x), fposmod(i * 157.0, s.y * 0.55))
			st.append(p)
			st.append(p + Vector2(2, 0))
		draw_multiline(st, Color(1, 1, 1, 0.35 + 0.15 * sin(t * 1.5)), 2.0)
		var bob := sin(t * 0.8) * 6.0
		_island(Vector2(s.x * 0.12, s.y * 0.84 + bob), s.x * 0.14, Color("2b4f9a"))
		_island(Vector2(s.x * 0.88, s.y * 0.8 - bob), s.x * 0.12, Color("2b4f9a"))
		_island(Vector2(s.x * 0.5, s.y * 0.96 + bob * 0.5), s.x * 0.2, Color("234383"))
		_embers(s, 10)

	func _island(c: Vector2, half: float, top: Color) -> void:
		draw_colored_polygon(PackedVector2Array([c + Vector2(-half, 0), c + Vector2(half, 0),
			c + Vector2(half * 0.5, half * 0.45), c + Vector2(0, half * 0.8), c + Vector2(-half * 0.55, half * 0.4)]), Color("14274f"))
		draw_rect(Rect2(c.x - half, c.y - 6, half * 2.0, 12), top)
		draw_rect(Rect2(c.x - half, c.y - 6, half * 2.0, 3), top.lightened(0.35))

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

	## A LEVEL door: how well the enemy archers aim, as arrows in a target (Easy: all over, Hard: the gold).
	func _target(s: Vector2, lv: int) -> void:
		var c := Vector2(s.x * 0.5, s.y * 0.48)
		var r := minf(s.x, s.y) * 0.4
		var rings := [Color("f4f1e8"), Color("2a2a2a"), Color("3d8bff"), Color("e8333f"), Color("ffd23a")]
		for i in rings.size():
			draw_circle(c, r * (1.0 - i * 0.18), rings[i])
		var spread: float = [0.85, 0.5, 0.18][lv]
		var n := 3 + lv
		var rng := RandomNumberGenerator.new()
		rng.seed = 40 + lv
		for i in n:
			var k := _ease(t / 0.35 - i * 0.18)
			if k <= 0.0:
				continue
			var a := rng.randf() * TAU
			var p := c + Vector2(cos(a), sin(a)) * r * spread * rng.randf_range(0.3, 1.0)
			var d := Vector2(1, -0.35).normalized()
			var tail := p - d * r * 0.55 * k
			draw_line(p, tail, Color("6b4a2a"), 4.0)
			draw_line(tail, tail - d * 10.0 + d.orthogonal() * 7.0, ACCENT, 3.0)
			draw_line(tail, tail - d * 10.0 - d.orthogonal() * 7.0, ACCENT, 3.0)
		# skull pips: one per level, the enemy's sharpness
		for i in lv + 1:
			var px := c.x + (i - lv * 0.5) * 26.0
			draw_circle(Vector2(px, s.y * 0.95), 8.0, LIME if lv == 0 else (Color("ffd23a") if lv == 1 else Color("ff4a6a")))
