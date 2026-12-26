extends RefCounted

## Sniper Shot's menus, on the shared base menu_carousel.gd (games/sniper_shot/MENU_MAP.md):
## LANDING (PLAY, DUELS, SHOP, 🏆 ⚙) -> DUELS (The Ladder / Quick Duel / Online) -> LADDER (one rival at a
## time) or PLACE (one place at a time + how hard) -> Start. SHOP has four tabs (Women, Outfits, Rifles, Gear)
## and a gift beside the green button for the free crate: one thing at a time, shown ON your own sniper, and buying
## takes two taps (BUY n, then CONFIRM n; owner 2026-12-25).
## One live 3D picture (Show) stands behind every screen: your sniper on the Landing, the rival on the Ladder,
## you wearing or holding the thing you look at in the Shop. Thread: a scope's cross. Records, Options, Pause are the kit's cards.

const Base = preload("res://scripts/games/sniper_shot/menu_carousel.gd")
const Data = preload("res://scripts/games/sniper_shot/sniper_shot_data.gd")
const Eng = preload("res://scripts/games/sniper_shot/sniper_shot_engine.gd")
const World = preload("res://scripts/games/sniper_shot/sniper_shot_world.gd")
const Woman = preload("res://scripts/games/sniper_shot/sniper_shot_woman.gd")
const GOLD := Color("ffc93a")
const RED := Color("ff4a3d")
const INK := Color("0d1220")
const Progress = preload("res://scripts/games/sniper_shot/sniper_shot_progress.gd")
const TABS := ["Women", "Outfits", "Rifles", "Gear"]
const CRATE := 4                 # the crate's slide: the gift beside the coins, not a tab

static func build(kit, home: Control) -> Control:
	var m := Menu.new(kit)
	home.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return m

static func options(_kit, _body: VBoxContainer) -> void:
	pass

static func thread() -> Control:
	var m := ScopeArt.new()
	m.custom_minimum_size = Vector2(90, 90)
	return m

static func card_look(overlay: Control, title_lbl: Label, nav: Button) -> void:
	Base.card_look(overlay, title_lbl, nav, GOLD)

static func pause_look(title_lbl: Label) -> void:
	Base.pause_look(title_lbl, GOLD)

## A scope's glass with its cross; the red dot wanders a little (t = seconds).
static func draw_scope(c: CanvasItem, o: Vector2, r: float, t: float) -> void:
	c.draw_circle(o, r, Color(0.04, 0.06, 0.12, 0.7))
	c.draw_arc(o, r, 0.0, TAU, 40, GOLD, maxf(2.0, r * 0.1))
	for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		c.draw_line(o + d * r * 0.9, o + d * r * 0.28, Color.WHITE, maxf(1.5, r * 0.06))
	c.draw_circle(o + Vector2(sin(t * 1.3), cos(t * 1.9)) * r * 0.1, r * 0.1, RED)

class ScopeArt extends Control:
	var t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(d: float) -> void:
		if is_visible_in_tree():
			t += d
			queue_redraw()

	func _draw() -> void:
		if size.x > 4.0:
			_scope(size / 2.0, minf(size.x, size.y) * 0.44)

	func _scope(o: Vector2, r: float) -> void:
		draw_circle(o, r, Color(0.04, 0.06, 0.12, 0.7))
		draw_arc(o, r, 0.0, TAU, 40, GOLD, maxf(2.0, r * 0.1))
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			draw_line(o + d * r * 0.9, o + d * r * 0.28, Color.WHITE, maxf(1.5, r * 0.06))
		draw_circle(o + Vector2(sin(t * 1.3), cos(t * 1.9)) * r * 0.1, r * 0.1, RED)

## Door pictures: "ladder" (rungs with a flag), "quick" (two rifles' lines crossing), "online" / "host" / "join".
class DoorArt extends Control:
	var kind := ""
	var t := 0.0

	func _init(p_kind: String) -> void:
		kind = p_kind
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(d: float) -> void:
		if is_visible_in_tree():
			t += d
			queue_redraw()

	func _figure(o: Vector2, h: float, c: Color) -> void:
		draw_circle(o + Vector2(0, -h * 0.86), h * 0.13, c)
		draw_colored_polygon(PackedVector2Array([o + Vector2(-h * 0.17, -h * 0.68), o + Vector2(h * 0.17, -h * 0.68), o + Vector2(h * 0.09, -h * 0.42), o + Vector2(h * 0.16, 0), o + Vector2(-h * 0.16, 0), o + Vector2(-h * 0.09, -h * 0.42)]), c)

	func _draw() -> void:
		var s := minf(size.x, size.y)
		if s < 8.0:
			return
		var o := size / 2.0
		match kind:
			"ladder":
				for i in 4:
					var w := s * 0.2
					var p := o + Vector2((i - 1.5) * w, s * 0.36)
					var h := s * (0.16 + 0.15 * i)
					draw_rect(Rect2(p.x - w * 0.45, p.y - h, w * 0.9, h), GOLD.darkened(0.45 - i * 0.13))
				_figure(o + Vector2(1.5 * s * 0.2, s * 0.36 - s * 0.61 + sin(t * 2.5) * s * 0.012), s * 0.26, Color.WHITE)
			"quick":
				_figure(o + Vector2(-s * 0.32, s * 0.34), s * 0.6, GOLD)
				_figure(o + Vector2(s * 0.32, s * 0.34), s * 0.6, RED)
				var u := fmod(t * 0.8, 1.0)
				draw_line(o + Vector2(-s * 0.2, -s * 0.02), o + Vector2(s * 0.2, -s * 0.02), Color(1, 1, 1, 0.25), maxf(2.0, s * 0.012))
				draw_circle(o + Vector2(lerpf(-s * 0.2, s * 0.2, u if int(t * 0.8) % 2 == 0 else 1.0 - u), -s * 0.02), s * 0.035, Color.WHITE)
			_:
				var r := s * 0.3
				draw_circle(o, r, Color("1d5fae"))
				draw_arc(o, r, 0.0, TAU, 36, Color("9be8ff"), maxf(2.5, s * 0.025))
				for k in [-0.5, 0.0, 0.5]:
					draw_line(o + Vector2(-r * sqrt(1.0 - k * k), r * k), o + Vector2(r * sqrt(1.0 - k * k), r * k), Color("9be8ff", 0.6), maxf(1.5, s * 0.012))
				var sw := sin(t * 0.8) * r
				draw_line(o + Vector2(sw, -sqrt(maxf(0.0, r * r - sw * sw))), o + Vector2(sw, sqrt(maxf(0.0, r * r - sw * sw))), Color("9be8ff", 0.6), maxf(1.5, s * 0.012))
				if kind == "host":
					_figure(o + Vector2(0, r * 0.72), s * 0.42, GOLD)
				elif kind == "join":
					var slide := fmod(t * 0.9, 1.0)
					var tip := o + Vector2(-s * 0.34, 0) * (1.0 - slide)
					draw_line(tip + Vector2(-s * 0.2, 0), tip, GOLD, maxf(3.0, s * 0.045))
					draw_colored_polygon(PackedVector2Array([tip + Vector2(s * 0.09, 0), tip + Vector2(-s * 0.03, -s * 0.09), tip + Vector2(-s * 0.03, s * 0.09)]), GOLD)
				else:
					for i in 2:
						_figure(o + Vector2((i - 0.5) * s * 0.34, r * 0.8), s * 0.42, [GOLD, Color.WHITE][i])

## The Landing's shop icon is a word; this is the little coin beside every price.
class Coin extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := minf(size.x, size.y) * 0.42
		draw_circle(size / 2.0, r, GOLD.darkened(0.3))
		draw_circle(size / 2.0, r * 0.8, GOLD)
		draw_rect(Rect2(size / 2.0 - Vector2(r * 0.12, r * 0.45), Vector2(r * 0.24, r * 0.9)), GOLD.darkened(0.35))

## The 3D picture behind the menus: a World of its own with one woman (or one rifle) in front.
class Show extends SubViewportContainer:
	var world: Node3D
	var gun: Node3D              # (unused since the rifle is shown in her hands)
	var crate: Node3D
	var what := ""
	var key := ""
	var turn := 0.0
	var t := 0.0
	var wide := false
	var side_x := 0.0            # where on the screen she stands: -1 left .. 1 right (wide windows)

	func _init() -> void:
		stretch = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func setup(game) -> void:
		var v := SubViewport.new()
		game.setup_view(v)
		v.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		add_child(v)
		world = World.new()
		v.add_child(world)
		var lamp := DirectionalLight3D.new()     # from the camera's side: the sun may stand behind her
		lamp.rotation_degrees = Vector3(-28, 200, 0)
		lamp.light_energy = 0.75
		lamp.light_color = Color("fff0dc")
		lamp.shadow_enabled = false
		v.add_child(lamp)

	## p_what: "hero", "woman", "rival", "armed" (her with the rifle up, from close), "crate", "place"
	func present(p_what: String, look: Dictionary, rifle: Dictionary, arena: int, skin: String) -> void:
		var k := "%s|%s|%d|%s" % [p_what, Woman.key_of(look, rifle), arena, skin]
		if k == key:
			return
		var same_place: bool = world.skin == skin and world.engine != null and world.engine.arena == arena
		var again: bool = what == p_what
		key = k
		what = p_what
		world.skin = skin
		if not same_place:
			var e = Eng.new()
			e.setup(arena)
			world.engine = e
		world.load_duel(world.engine, [look, Data.WOMEN[(Data.index_of(Data.WOMEN, look.id) + 3) % 8]], [rifle, Data.RIFLES[0]])
		var w = world.women[0]
		if crate != null:
			crate.queue_free()
			crate = null
		w.visible = what in ["hero", "woman", "rival", "armed"]
		world.women[1].visible = what == "place"
		world.cover_root.visible = what == "place"
		world.steps[0].visible = false
		w.position = Vector3(0, 0, 1.0)
		if not again:            # trying things on: she keeps turning, no jump back to the front
			turn = 0.0
		match what:
			"hero", "armed":
				w.pose("aim", 0.0)
				w.ik.pitch = 0.05
			"woman":
				w.pose("idle", 0.0)
			"rival":
				w.pose("stand_proud", 0.0)
			"crate":
				crate = Node3D.new()
				world.add_child(crate)
				crate.position = Vector3(0, 0.95, 1.0)
				var m := StandardMaterial3D.new()
				m.albedo_texture = world.tex("crate")
				m.uv1_scale = Vector3(3, 2, 1)
				m.albedo_color = Color("ffe2a8")
				world._mesh(crate, world._box(Vector3(0.62, 0.62, 0.62)), m, Vector3.ZERO)

	func _process(dt: float) -> void:
		if world == null or not is_visible_in_tree() or world.engine == null:
			return
		t += dt
		var w = world.women[0]
		var cam: Camera3D = world.cam
		var to := Vector3(0, 1.0, 1.0)
		var from := Vector3(0, 1.35, -3.6)
		cam.fov = 46.0
		match what:
			"hero":
				w.rotation.y = PI + 0.95 + sin(t * 0.4) * 0.05
				from = Vector3(-0.25 + sin(t * 0.25) * 0.12, 1.25, -2.9)
				to = Vector3(-0.12, 0.98, 1.0)
			"woman":
				turn += dt * 0.55
				w.rotation.y = PI + sin(turn) * 0.9 + (turn * 0.0)
			"rival":
				w.rotation.y = PI + sin(t * 0.5) * 0.12
			"armed":
				turn += dt * 0.5
				w.rotation.y = PI + 1.1 + sin(turn) * 0.55
				from = Vector3(-0.3, 1.5, -1.1 if wide else -1.9)
				to = Vector3(-0.3, 1.22, 1.0)
			"crate":
				crate.rotation.y = t * 0.7
				crate.position.y = 0.95 + sin(t * 2.0) * 0.04
				from = Vector3(0, 1.75, -1.6)
				to = crate.position
			"place":
				from = Vector3(sin(t * 0.2) * 2.0, 4.4, 6.5)
				to = Vector3(0, 0.6, -26)
				cam.fov = 58.0
		# upright: she stands a little high, the words go under her; wide: she stands beside them
		cam.position = from
		cam.look_at(to)
		var d := from.distance_to(to)
		var hh := tan(deg_to_rad(cam.fov / 2.0)) * d
		if wide:
			cam.h_offset = -side_x * hh * size.x / maxf(1.0, size.y) * 0.5
			cam.v_offset = 0.0 if what != "armed" else -hh * 0.1
		else:
			cam.h_offset = 0.0
			cam.v_offset = -hh * (0.20 if what in ["woman", "rival", "armed", "crate"] else 0.12) if what != "place" else 0.0

class Menu extends Base:
	var show: Show
	var shade: Shade
	var foot: HBoxContainer
	var play_btn: Button
	var play_sub: Label
	var duels_btn: Button
	var shop_btn: Button
	var icons: HBoxContainer
	var title_lbl: Label
	var poster: Poster
	var name_lbl := {}           # screen -> the big line under the picture
	var sub_lbl := {}
	var steps := {}              # screen -> [◀, ▶]
	var starts := {}
	var coins_lbl := {}
	var hard_btn: Button
	var tab_btns: Array = []
	var tab := 0
	var shop_i := {"w": 0, "o": 0, "r": 0, "g": 0}
	var bars: Bars
	var pips: Pips
	var gift_btn: Button
	var cancel_btn: Button
	var confirm := ""            # "kind:id" once BUY was tapped: the next tap on the button buys it
	var prize := {}              # what the crate just gave
	var rival_i := 0
	var place_for := "quick"
	var online := false

	func accent() -> Color:
		return GOLD

	func thread_art() -> Control:
		return ScopeArt.new()

	func build_screens() -> void:
		online = g.has_online()
		show = Show.new()
		show.name = "Hero"
		add_child(show)
		show.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		show.setup(g)
		poster = Poster.new()
		add_child(poster)
		poster.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		shade = Shade.new()
		add_child(shade)
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

		var land := add_screen("landing", "landing", show, false)
		_bare(corner(land, "←", kit._on_hub_pressed))
		title_lbl = title(land, kit.tr("DEADLY DIVAS"))
		play_btn = go_button("PLAY", _on_play, 130)
		play_btn.name = "Play"
		land.add_child(play_btn)
		play_sub = kit.label("", 22, INK, false, true)
		play_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		play_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		play_sub.clip_text = true
		play_btn.add_child(play_sub)
		play_sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		play_sub.offset_top = -40
		play_sub.offset_bottom = -8
		duels_btn = pill(kit.tr("Duels").to_upper(), GOLD, 32, 96, false)
		kit.role(duels_btn, "primary")
		duels_btn.pressed.connect(kit.go_screen.bind("duels"))
		land.add_child(duels_btn)
		shop_btn = pill(kit.tr("Shop").to_upper(), GOLD, 32, 96, false)
		kit.role(shop_btn, "primary")
		shop_btn.pressed.connect(kit.go_screen.bind("shop"))
		land.add_child(shop_btn)
		icons = HBoxContainer.new()
		icons.name = "Icons"
		icons.alignment = BoxContainer.ALIGNMENT_CENTER
		icons.add_theme_constant_override("separation", 40)
		icons.add_child(_bare(icon("🏆", kit.go_screen.bind("records"))))
		icons.add_child(_bare(icon("⚙", kit.go_screen.bind("options"))))
		land.add_child(icons)
		# the footer (ages, version, date) is the kit's own floating one: a second one here drew it twice

		var duels := add_screen("duels", "modes")
		_bare(corner(duels, "←", kit.back_screen))
		title(duels, kit.tr("Duels").to_upper())
		var row := door_row(duels)
		door(row, kit.tr("THE LADDER"), DoorArt.new("ladder"), kit.go_screen.bind("ladder"))
		door(row, kit.tr("QUICK DUEL"), DoorArt.new("quick"), _open_place.bind("quick"))
		if online:
			door(row, kit.tr("WITH A FRIEND"), DoorArt.new("online"), kit.go_screen.bind("online"))
			var on := add_screen("online", "modes")
			_bare(corner(on, "←", kit.back_screen))
			title(on, kit.tr("Online").to_upper())
			var orow := door_row(on)
			door(orow, kit.tr("HOST"), DoorArt.new("host"), _open_place.bind("online"))
			door(orow, kit.tr("JOIN"), DoorArt.new("join"), Callable(g, "online_join"))

		var lad := _stepper("ladder", kit.tr("The Ladder").to_upper(), _step_rival, "START", _start_rival)
		_line("ladder", lad)
		var pla := _stepper("place", kit.tr("Place").to_upper(), _step_place, "START", _start_place)
		hard_btn = Button.new()
		hard_btn.name = "Hard"
		hard_btn.focus_mode = Control.FOCUS_NONE
		_bare(hard_btn)
		hard_btn.add_theme_font_size_override("font_size", 32)
		hard_btn.add_theme_color_override("font_color", GOLD)
		kit.role(hard_btn, "choice")
		hard_btn.pressed.connect(_step_hard)
		pla.add_child(hard_btn)

		var shop := _stepper("shop", kit.tr("Shop").to_upper(), _step_shop, "SELECT", _shop_action)
		_line("shop", shop)
		for i in TABS.size():
			var b := Button.new()
			b.text = kit.tr(TABS[i])
			b.focus_mode = Control.FOCUS_NONE
			unbox(b)
			b.add_theme_font_size_override("font_size", 28)
			kit.role(b, "choice")
			b.pressed.connect(_pick_tab.bind(i))
			shop.add_child(b)
			tab_btns.append(b)
		bars = Bars.new()
		bars.kit = kit
		shop.add_child(bars)
		pips = Pips.new()
		pips.kit = kit
		shop.add_child(pips)
		gift_btn = _bare(icon("🎁", _pick_tab.bind(CRATE)))
		gift_btn.name = "Gift"
		shop.add_child(gift_btn)
		cancel_btn = Button.new()
		cancel_btn.name = "Cancel"
		cancel_btn.text = kit.tr("Cancel")
		cancel_btn.focus_mode = Control.FOCUS_NONE
		unbox(cancel_btn, Color(1, 1, 1, 0.9))
		cancel_btn.add_theme_font_size_override("font_size", 32)
		kit.role(cancel_btn, "choice")
		cancel_btn.pressed.connect(_cancel)
		cancel_btn.visible = false
		shop.add_child(cancel_btn)
		var c: Label = kit.label("", 32, GOLD, false, true)
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		c.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		c.add_theme_constant_override("outline_size", 10)
		shop.add_child(c)
		coins_lbl["shop"] = c

	## A screen that shows one thing at a time: title, ◀ ▶, a big line, one green button.
	func _stepper(id: String, word: String, step: Callable, go: String, act: Callable) -> Control:
		var s := add_screen(id, "setup")
		_bare(corner(s, "←", kit.back_screen))
		title(s, word)
		steps[id] = []
		for d in [-1, 1]:
			var a := Button.new()
			a.text = "◀" if d < 0 else "▶"
			a.focus_mode = Control.FOCUS_NONE
			_bare(a)
			a.add_theme_font_size_override("font_size", 60)
			kit.role(a, "nav")
			a.pressed.connect(step.bind(d))
			s.add_child(a)
			steps[id].append(a)
		var l: Label = kit.label("", 46, Color.WHITE, false, true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.clip_text = true
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		l.add_theme_constant_override("outline_size", 12)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		s.add_child(l)
		name_lbl[id] = l
		starts[id] = go_button(go, act, 108)
		s.add_child(starts[id])
		return s

	func _line(id: String, s: Control) -> void:
		var l: Label = kit.label("", 26, Color(1, 1, 1, 0.9), false, true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		l.add_theme_constant_override("outline_size", 8)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		s.add_child(l)
		sub_lbl[id] = l

	func _bare(b: Button) -> Button:
		unbox(b, Color.WHITE)
		b.add_theme_font_size_override("font_size", 50)
		return b

	func _can_resume() -> bool:
		return FileAccess.file_exists(str(kit.cfg.save_path))

	func _on_play() -> void:
		if _can_resume():
			kit._on_resume()
		else:
			kit.play_now(Callable(g, "start_last"))

	# ---------- the Ladder and the places ----------

	func _step_rival(d: int) -> void:
		rival_i = clampi(rival_i + d, 0, Data.RIVALS.size() - 1)
		_refresh()

	func _start_rival() -> void:
		kit.play_now(Callable(g, "start_ladder").bind(rival_i))

	func _open_place(p_for: String) -> void:
		place_for = p_for
		kit.go_screen("place")

	func _step_place(d: int) -> void:
		g.prefs.arena = posmod(int(g.prefs.arena) + d, Data.ARENAS.size())
		g.save_prefs()
		_refresh()

	func _step_hard() -> void:
		g.prefs.diff = (int(g.prefs.diff) + 1) % 3
		g.save_prefs()
		_refresh()

	func _start_place() -> void:
		if place_for == "online":
			g.online_host()
			return
		kit.play_now(Callable(g, "start_quick").bind(int(g.prefs.diff)))

	# ---------- the Shop ----------

	func _pick_tab(i: int) -> void:
		tab = i
		confirm = ""
		prize = {}
		_refresh()

	func _cancel() -> void:
		confirm = ""
		g._sfx("tap")
		_refresh()

	## What the Outfits tab steps through: her own clothes first.
	func _outfits() -> Array:
		return [{"id": "", "name": "Own clothes", "line": "What she came in.", "price": 0}] + Data.OUTFITS

	## [kind, the thing] on the slide that shows.
	func _item() -> Array:
		match tab:
			0:
				return ["w", Data.WOMEN[shop_i.w]]
			1:
				return ["o", _outfits()[shop_i.o]]
			2:
				return ["r", Data.RIFLES[shop_i.r]]
			3:
				return ["g", Data.GEAR[shop_i.g]]
		return ["", {}]

	func _mine(p, kind: String, id: String) -> bool:
		match kind:
			"w":
				return p.has_woman(id)
			"o":
				return p.has_outfit(id)
			"r":
				return p.has_rifle(id)
		return false

	func _step_shop(d: int) -> void:
		var kind: String = _item()[0]
		if kind != "":
			var n: int = {"w": Data.WOMEN.size(), "o": Data.OUTFITS.size() + 1, "r": Data.RIFLES.size(), "g": Data.GEAR.size()}[kind]
			shop_i[kind] = posmod(shop_i[kind] + d, n)
		confirm = ""
		_refresh()

	func _today() -> String:
		return Time.get_date_string_from_system()

	## The one button: open the crate, select what is yours, or buy. Buying takes two taps: BUY n, then
	## CONFIRM n (stepping on, another tab or Cancel drops it).
	func _shop_action() -> void:
		var p = g.progress
		if tab == CRATE:
			prize = p.open_crate(_today(), randf(), randf())
			if not prize.is_empty():
				_paid()
		else:
			var it := _item()
			var kind: String = it[0]
			var id := str(it[1].id)
			if _mine(p, kind, id):
				p.choose(kind, id)
				g._sfx("tap")
			elif confirm != kind + ":" + id:
				if p.cost(kind, id) > 0 and p.coins() >= p.cost(kind, id):
					confirm = kind + ":" + id
					g._sfx("tap")
			else:
				confirm = ""
				if p.buy(kind, id):
					_paid()
					if g.info:
						g.info.add("Things bought")
		g.save_progress()
		_refresh()

	func _paid() -> void:
		g.SoundLib.play(g, "rpg/handle_coins")

	# ---------- what each screen shows ----------

	func _refresh() -> void:
		if g == null or g.progress == null:
			return
		var p = g.progress
		var id := str(kit.current_screen())
		var arena := int(g.prefs.arena)
		var skin := str(g.skin)
		show.wide = size.x > size.y * 1.1
		show.side_x = -0.5
		# the owner's picture stands behind the Landing and the plain screens; the 3D behind the rest
		poster.visible = not (id in ["ladder", "place", "shop"]) and poster.pic != null
		poster.lettered = id in ["landing", ""]
		poster.queue_redraw()
		show.visible = not poster.visible
		title_lbl.visible = not poster.visible       # its name is lettered on the picture
		shade.mode = id if id != "" else "landing"
		shade.poster = poster.visible
		shade.wide = show.wide
		shade.queue_redraw()
		match id:
			"ladder":
				var r: Dictionary = Data.RIVALS[rival_i]
				var open: bool = rival_i <= int(p.data.beaten)
				name_lbl.ladder.text = "%d.  %s" % [rival_i + 1, r.name]
				sub_lbl.ladder.text = kit.tr(str(Data.ARENAS[r.arena].name)) + "\n" + (kit.tr("Beaten") if rival_i < int(p.data.beaten) else (kit.tr("%d coins to win") % int(r.prize) if open else kit.tr("Beat the one before her first")))
				starts.ladder.disabled = not open
				show.present("rival", Data.find(Data.WOMEN, r.who), Data.find(Data.RIFLES, r.rifle), int(r.arena), skin)
				steps.ladder[0].disabled = rival_i == 0
				steps.ladder[1].disabled = rival_i == Data.RIVALS.size() - 1
			"place":
				name_lbl.place.text = kit.tr(str(Data.ARENAS[arena].name))
				hard_btn.visible = place_for != "online"
				hard_btn.text = "‹  " + kit.tr(str(g.DIFFS[int(g.prefs.diff)])).to_upper() + "  ›"
				show.present("place", p.woman(), p.rifle(), arena, skin)
			"shop":
				_refresh_shop(p, arena, skin)
			_:
				show.present("hero", p.woman(), p.rifle(), arena, skin)
		fit_names()

	func _refresh_shop(p, arena: int, skin: String) -> void:
		coins_lbl.shop.text = kit.tr("%d coins") % p.coins()
		for i in TABS.size():
			tab_btns[i].add_theme_color_override("font_color", GOLD if i == tab else Color(1, 1, 1, 0.75))
			if kit.has_method("underline_box") and i == tab:
				tab_btns[i].add_theme_stylebox_override("normal", kit.underline_box(GOLD))
			else:
				tab_btns[i].add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		var ready: bool = p.crate_ready(_today())
		gift_btn.modulate = Color(1, 1, 1, 1.0 if ready or tab == CRATE else 0.45)
		var go: Button = starts.shop
		for a in steps.shop:
			a.visible = tab != CRATE
		bars.visible = tab == 2
		pips.visible = tab == 3
		cancel_btn.visible = confirm != ""
		var me: Dictionary = p.look()
		if tab == CRATE:
			name_lbl.shop.text = kit.tr("Free crate")
			sub_lbl.shop.text = kit.tr("One a day: 75 to 1000 coins, or an outfit.")
			go.text = kit.tr("Open").to_upper() if ready else kit.tr("Tomorrow").to_upper()
			go.disabled = not ready
			if prize.has("coins"):
				name_lbl.shop.text = kit.tr("+%d coins") % int(prize.coins)
				sub_lbl.shop.text = kit.tr("Another crate tomorrow.")
			elif prize.has("outfit"):
				var o: Dictionary = Data.find(Data.OUTFITS, str(prize.outfit))
				name_lbl.shop.text = kit.tr(str(o.name)) + "!"
				sub_lbl.shop.text = kit.tr("A new outfit, yours to keep.")
				show.present("woman", Progress.dressed(p.woman(), str(o.id)), p.rifle(), arena, skin)
				return
			show.present("crate", me, p.rifle(), arena, skin)
			return
		var it := _item()
		var kind: String = it[0]
		var d: Dictionary = it[1]
		var id := str(d.id)
		var mine: bool = _mine(p, kind, id)
		var on: bool = mine and str({"w": p.woman().id, "o": p.outfit(), "r": p.rifle().id, "g": "-"}[kind]) == id
		var c: int = p.cost(kind, id)
		name_lbl.shop.text = kit.tr(str(d.name)) if kind in ["o", "g"] else str(d.name)
		sub_lbl.shop.text = kit.tr(str(d.line))
		if kind == "g":
			var lv: int = p.gear(id)
			pips.set_level(lv)
			go.text = kit.tr("Full").to_upper() if c == 0 else kit.tr("BUY  %d") % c
			go.disabled = c == 0 or p.coins() < c
			# her with the next level on: what the coins would buy
			var next: Dictionary = p.kit()
			next[id] = mini(lv + 1, 5)
			var l: Dictionary = Progress.dressed(p.woman(), p.outfit(), next)
			l["kit_show"] = true
			show.present("woman" if id in ["vest", "boots"] else "armed", l, p.rifle(), arena, skin)
		else:
			go.text = (kit.tr("In use") if on else kit.tr("Select")).to_upper() if mine else kit.tr("BUY  %d") % c
			go.disabled = on or (not mine and p.coins() < c)
			match kind:
				"w":
					show.present("woman", Progress.dressed(d, p.outfit() if id == str(p.woman().id) else ""), p.rifle(), arena, skin)
				"o":
					show.present("woman", Progress.dressed(p.woman(), id), p.rifle(), arena, skin)
				"r":
					bars.set_rifle(d, p.rifle())
					show.present("armed", me, d, arena, skin)
		if confirm == kind + ":" + id:
			go.text = kit.tr("CONFIRM  %d") % c
			sub_lbl.shop.text = kit.tr("Buy %s for %d coins?") % [name_lbl.shop.text, c]
		elif not mine and c > 0 and p.coins() < c:
			sub_lbl.shop.text += "\n" + kit.tr("%d coins short") % (c - p.coins())


	func refresh() -> void:
		var resume := _can_resume()
		play_btn.text = kit.tr("RESUME") if resume else kit.tr("PLAY")
		play_sub.text = str(kit.cfg["resume_text" if resume else "play_sub"].call())
		if g != null and g.progress != null:
			var hot: bool = g.progress.crate_ready(_today()) or g.progress.can_afford_any()
			shop_btn.text = kit.tr("Shop").to_upper() + (" •" if hot else "")

	func on_screen(id: String) -> void:
		super(id)
		if id == "landing":
			refresh()
		elif id == "ladder":
			rival_i = clampi(int(g.progress.data.beaten), 0, Data.RIVALS.size() - 1)
		elif id == "shop":
			shop_i.w = Data.index_of(Data.WOMEN, g.progress.woman().id)
			shop_i.r = Data.index_of(Data.RIFLES, g.progress.rifle().id)
			shop_i.o = 0
			for i in Data.OUTFITS.size():
				if Data.OUTFITS[i].id == g.progress.outfit():
					shop_i.o = i + 1
			confirm = ""
			prize = {}
			if tab == CRATE:
				tab = 0
			if g.progress.crate_ready(_today()) and not g.progress.can_afford_any():
				tab = CRATE
		_refresh()

	## Skull mode was switched while the menu shows.
	func reskin() -> void:
		_refresh()

	func fit_names() -> void:
		for id in name_lbl:
			fit(name_lbl[id], 48, name_lbl[id].size.x)

	func layout_extra(s: Vector2) -> void:
		var wide := s.x > s.y * 1.1
		# upright: everything under the picture; wide: a column on the right, the picture on the left
		var cw := minf(s.x * 0.40, 560.0) if wide else minf(s.x - 72.0, 620.0)
		var x := s.x * 0.94 - cw if wide else (s.x - cw) / 2.0
		title_lbl.position = Vector2(120.0, 26.0)
		title_lbl.size = Vector2(s.x - 240.0, 120.0)
		fit(title_lbl, 88, title_lbl.size.x)
		var y := s.y * 0.36 if wide else s.y - 446.0
		play_btn.position = Vector2(x, y)
		play_btn.size = Vector2(cw, 130)
		var hw := cw / 2.0 - 8.0
		for b in [duels_btn, shop_btn]:
			fit(b, 32, hw - 52.0)
			b.size = Vector2(hw, 96)
		duels_btn.position = Vector2(x, y + 148.0)
		shop_btn.position = Vector2(x + hw + 16.0, y + 148.0)
		icons.size = Vector2(cw, 96)
		icons.position = Vector2(x, y + 256.0)
		if foot != null:
			foot.size = Vector2(cw, 32)
			foot.position = Vector2((s.x - cw) / 2.0 if not wide else x, s.y - 52.0)
		for id in screens:
			var th: Control = screens[id].get_node_or_null("Thread")
			if th != null:
				th.size = Vector2(64, 64)
				th.position = Vector2(s.x - 92.0, 54.0)
				th.visible = id != "shop"
		for id in ["duels", "online"]:
			if not screens.has(id):
				continue
			var doors: Control = screens[id].get_node_or_null("Doors")
			if doors != null:
				var dw := minf(s.x - 48.0, 900.0)
				var dh := s.y * 0.5 if wide else minf(s.y * 0.32, 420.0)
				doors.size = Vector2(dw, dh)
				doors.position = Vector2((s.x - dw) / 2.0, s.y * 0.28 if wide else s.y * 0.36)
				for b in doors.get_children():
					b.custom_minimum_size.y = dh
		var bottom := s.y - 40.0
		for id in starts:
			var st: Control = starts[id]
			st.size = Vector2(cw, 108)
			st.position = Vector2(x, bottom - 108.0)
			var nm: Control = name_lbl[id]
			nm.size = Vector2(cw, 64)
			var top := s.y * 0.34 if wide else bottom - 336.0
			if wide and id == "shop":        # under the tabs
				top = 240.0
			nm.position = Vector2(x, top)
			if sub_lbl.has(id):
				sub_lbl[id].position = Vector2(x, top + 68.0)
				sub_lbl[id].size = Vector2(cw, 84)
			for i in 2:
				var a: Control = steps[id][i]
				a.size = Vector2(110, 110)
				var mid := s.y * 0.42
				if wide:
					a.position = Vector2(s.x * 0.04 if i == 0 else x - 130.0, mid)
				else:
					a.position = Vector2(12.0 if i == 0 else s.x - 122.0, mid - 80.0)
		hard_btn.size = Vector2(cw, 96)
		hard_btn.position = Vector2(x, name_lbl.place.position.y + 76.0)
		# the Shop: tabs under the title, coins in the corner
		var c: Control = coins_lbl.shop
		c.size = Vector2(230, 44)
		c.position = Vector2(s.x - 230.0 - 28.0, 62.0)
		gift_btn.size = Vector2(96, 96)
		# beside the green button, the same place upright and wide (the top row is full at the biggest text)
		gift_btn.position = Vector2(x, bottom - 102.0)
		starts.shop.position.x = x + 108.0
		starts.shop.size.x = cw - 108.0
		var kw: Control = screens.shop.get_node_or_null("Keyword")
		if kw != null and not wide:
			kw.position.x = 118.0
			kw.size.x = s.x - 118.0 - 268.0
			fit(kw, 64, kw.size.x)
		var tw := cw if wide else s.x - 32.0
		for i in tab_btns.size():
			tab_btns[i].clip_text = true                 # a long word never pushes into the next tab
			tab_btns[i].size = Vector2(tw / 4.0, 96)
			tab_btns[i].custom_minimum_size = Vector2.ZERO
			tab_btns[i].position = Vector2((x if wide else 16.0) + tw / 4.0 * i, 136.0)
			fit(tab_btns[i], 30, (tw / 4.0 - 16.0) / 1.4)   # the kit enlarges it afterwards, up to 1.4 times
			tab_btns[i].size = Vector2(tw / 4.0, 96)
		bars.size = Vector2(s.x * 0.36 if wide else cw, 124.0)
		bars.position = Vector2(s.x * 0.09, bottom - 124.0) if wide else Vector2(x, name_lbl.shop.position.y - 128.0)   # wide: under her
		pips.size = Vector2(cw, 48.0)
		pips.position = Vector2(x, name_lbl.shop.position.y + 172.0) if wide else Vector2(x, name_lbl.shop.position.y - 54.0)
		cancel_btn.size = Vector2(cw - 108.0, 96)
		cancel_btn.position = Vector2(x + 108.0, starts.shop.position.y - 96.0)
		if g != null:
			_refresh()

## The owner's picture (2026-12-24) with the game's name lettered on it. Wide: the whole picture, the name in
## its scope ring. Upright: as much as fits her, the name between her and the buttons.
class Poster extends Control:
	const PATH := "res://games/sniper_shot/"
	var pic: Texture2D = load(PATH + "landing_bg.jpg")
	var one: Texture2D = load(PATH + "title_one.webp")
	var two: Texture2D = load(PATH + "title_two.webp")
	var lettered := true

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("1c0f07"))
		if pic == null:
			return
		var p := pic.get_size()
		if size.x > size.y * 1.1:
			var k := maxf(size.x / p.x, size.y / p.y)
			var at := Vector2((size.x - p.x * k) / 2.0, 0.0)
			draw_texture_rect(pic, Rect2(at, p * k), false)
			if lettered:
				_letter(two, Rect2(size.x * 0.94 - minf(size.x * 0.40, 560.0), 10.0, minf(size.x * 0.40, 560.0), size.y * 0.36 - 22.0))
		else:
			# her left elbow to her right one across the screen (x 60-800 of the picture)
			var k := maxf(size.x / 740.0, (size.y - 446.0) / p.y)
			draw_texture_rect(pic, Rect2(Vector2(size.x / 2.0 - 430.0 * k, 0.0), p * k), false)
			var h := p.y * k
			draw_polygon(PackedVector2Array([Vector2(0, h * 0.72), Vector2(size.x, h * 0.72), Vector2(size.x, h + 1.0), Vector2(0, h + 1.0)]),
				PackedColorArray([Color("1c0f0700"), Color("1c0f0700"), Color("1c0f07"), Color("1c0f07")]))
			if lettered:
				var w := minf(size.x - 40.0, 760.0)
				_letter(one, Rect2((size.x - w) / 2.0, size.y - 446.0 - w * 0.23, w, w * 0.22))

	## The lettering as large as the room allows, in its middle.
	func _letter(t: Texture2D, room: Rect2) -> void:
		if t == null:
			return
		var s := t.get_size() * minf(room.size.x / t.get_width(), room.size.y / t.get_height())
		draw_texture_rect(t, Rect2(room.get_center() - s / 2.0, s), false)

## Darkens the 3D picture where the words stand.
class Shade extends Control:
	var mode := "landing"
	var wide := false
	var poster := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := Color(0.03, 0.04, 0.10)
		if mode in ["duels", "online", "records", "options"]:
			draw_rect(Rect2(Vector2.ZERO, size), Color(c, 0.72))
			return
		if poster:
			return
		_fade(Rect2(0, 0, size.x, size.y * 0.16), Color(c, 0.6), Color(c, 0.0), false)
		if wide:
			_fade(Rect2(size.x * 0.44, 0, size.x * 0.22, size.y), Color(c, 0.0), Color(c, 0.74), true)
			draw_rect(Rect2(size.x * 0.66, 0, size.x * 0.34, size.y), Color(c, 0.74))
		else:
			var y := size.y * (0.52 if mode == "landing" else 0.50)
			_fade(Rect2(0, y, size.x, size.y * 0.18), Color(c, 0.0), Color(c, 0.86), false)
			draw_rect(Rect2(0, y + size.y * 0.18, size.x, size.y), Color(c, 0.86))

	func _fade(r: Rect2, a: Color, b: Color, across: bool) -> void:
		draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
			PackedColorArray([a, b, b, a] if across else [a, a, b, b]))

## A rifle's four numbers as bars; the thin white mark is the rifle in use.
class Bars extends Control:
	const ROWS := [["Damage", "dmg", 20.0, 36.0], ["Steady", "sway", 1.5, 0.45], ["Zoom", "zoom", 3.5, 9.0], ["Wall breaking", "blast", 0.4, 1.0]]
	var kit
	var r := {}
	var now := {}

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_rifle(p_r: Dictionary, p_now: Dictionary) -> void:
		r = p_r
		now = p_now
		queue_redraw()

	func _draw() -> void:
		if r.is_empty():
			return
		var f := get_theme_default_font()
		var h := size.y / ROWS.size()
		for i in ROWS.size():
			var row: Array = ROWS[i]
			var y := h * i
			var fs := 22
			while fs > 14 and f.get_string_size(kit.tr(row[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > size.x * 0.40:
				fs -= 1
			draw_string_outline(f, Vector2(0, y + h * 0.72), kit.tr(row[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 7, Color(0, 0, 0, 0.85))
			draw_string(f, Vector2(0, y + h * 0.72), kit.tr(row[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
			var x := size.x * 0.42
			var w := size.x - x
			var k := clampf((float(r[row[1]]) - row[2]) / (row[3] - row[2]), 0.05, 1.0)
			var k2 := clampf((float(now[row[1]]) - row[2]) / (row[3] - row[2]), 0.05, 1.0)
			draw_rect(Rect2(x, y + h * 0.42, w, h * 0.26), Color(0, 0, 0, 0.55))
			draw_rect(Rect2(x, y + h * 0.42, w * k, h * 0.26), GOLD)
			draw_rect(Rect2(x + w * k2 - 2, y + h * 0.32, 4, h * 0.46), Color.WHITE)

## A piece of gear's five levels as marks, with "Level n / 5" beside them.
class Pips extends Control:
	var kit
	var level := 0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_level(n: int) -> void:
		level = n
		queue_redraw()

	func _draw() -> void:
		var f := get_theme_default_font()
		var m := size.y / 2.0
		var t: String = kit.tr("Level %d / 5") % level
		var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		var x := (size.x - (5 * 30.0 + 14.0 + tw)) / 2.0
		for k in 5:
			draw_rect(Rect2(x + k * 30.0, m - 9.0, 22.0, 18.0), GOLD if k < level else Color(1, 1, 1, 0.28))
		draw_string_outline(f, Vector2(x + 164.0, m + 9.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 7, Color(0, 0, 0, 0.85))
		draw_string(f, Vector2(x + 164.0, m + 9.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
