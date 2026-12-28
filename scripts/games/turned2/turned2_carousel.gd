extends RefCounted

## Turned's menus, on the shared base menu_carousel.gd (games/turned2/MENU_MAP.md):
## LANDING (PLAY or RESUME, New story, 🏆 ⚙, ← Hub) -> play. "New story" with a save asks once (AGAIN).
## Behind the Landing: the OWNER'S PAINTING, the same as in Turned 2D (landing_bg.jpg; STANDARDS 9.1: never replaced, never
## drawn over). Its neck and the two marks are on the right, so the words stand on the left, over the dark city. "New story" has
## the church tower, live in 3D (Show), with a still of the same shot on the lowest picture level and while it is being made.
## Thread: the moon with a bat across it (on the Landing the painting has its own moon). Records, Options, Pause are the kit's cards.

const Base = preload("res://scripts/games/turned2/menu_carousel.gd")
const Prefs = preload("res://scripts/games/turned2/turned2_prefs.gd")
const Look = preload("res://scripts/games/turned2/turned2_look.gd")
const Mats = preload("res://scripts/games/turned2/turned2_mats.gd")
const Area = preload("res://scripts/games/turned2/turned2_area.gd")
const Town = preload("res://scripts/games/turned2/turned2_town.gd")
const Person = preload("res://scripts/games/turned2/turned2_person.gd")
const STILL := "res://games/turned2/landing_bg.jpg"            # the owner's painting
const STILL_AGAIN := "res://games/turned2/art/again.webp"       # "New story": the church tower over the roofs, from the same street
const TITLE_FONT := "res://games/turned2/art/title.ttf"
const GOLD := Color("d9a860")
const PAPER := Color("f1e8d6")
const INK := Color("06080c")
## The number on the Landing's bottom line. PACK = the pack this code is published as; TRY = the build the owner tries before that
## (raise TRY with every build handed over, PACK after every publish). Once the pack is out the line says its number alone.
const PACK := 4
const TRY := 3

static func build(kit, home: Control) -> Control:
	var m := Menu.new(kit)
	home.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return m

static func options(_kit, _body: VBoxContainer) -> void:
	pass

static func thread() -> Control:
	var m := MoonArt.new()
	m.custom_minimum_size = Vector2(90, 90)
	return m

static func card_look(overlay: Control, title_lbl: Label, nav: Button) -> void:
	Base.card_look(overlay, title_lbl, nav, GOLD)
	nav.text = "‹"                                # one step back; ← is only the way out to the hub
	nav.add_theme_font_size_override("font_size", 60)

static func pause_look(title_lbl: Label) -> void:
	Base.pause_look(title_lbl, GOLD)
	title_lbl.add_theme_font_size_override("font_size", 60)      # RESUME is what the eye should find first

## The Landing's 3D picture lets go of everything (a story starts) ...
static func asleep(kit, on: bool) -> void:
	if kit._style is Menu:
		kit._style.sleep(on)

## ... or is made again (the picture quality was changed on the Landing).
static func requality(kit) -> void:
	if kit._style is Menu:
		kit._style.sleep(true)
		kit._style.sleep(false)

## A pale moon and a bat that beats its wings across it.
class MoonArt extends Control:
	var t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(d: float) -> void:
		if is_visible_in_tree():
			t += d
			queue_redraw()

	func _draw() -> void:
		var r := minf(size.x, size.y) * 0.40
		if r < 3.0:
			return
		var o := size / 2.0
		draw_circle(o, r, Color("e9dfc6"))
		draw_circle(o + Vector2(-r * 0.30, -r * 0.22), r * 0.20, Color("d2c5a6"))
		draw_circle(o + Vector2(r * 0.28, r * 0.34), r * 0.14, Color("d2c5a6"))
		var f := sin(t * 5.0) * 0.5
		var c := o + Vector2(sin(t * 0.7) * r * 0.12, r * 0.08 + sin(t * 1.1) * r * 0.06)
		var pts := PackedVector2Array()
		for p in [Vector2(0, -0.16), Vector2(0.10, -0.24), Vector2(0.14, -0.10), Vector2(0.42, -0.34 - f * 0.3), Vector2(0.86, -0.20 - f), Vector2(0.60, -0.02 - f * 0.5), Vector2(0.46, 0.14 - f * 0.4), Vector2(0.26, 0.06), Vector2(0.0, 0.30)]:
			pts.append(c + p * r)
		for i in range(7, 0, -1):
			var q: Vector2 = pts[i]
			pts.append(Vector2(c.x * 2.0 - q.x, q.y))
		draw_colored_polygon(pts, Color("0a0b10"))

## The street by the Crooked Lantern, a wet night: she stands in the lamplight and looks round now and then.
class Show extends SubViewportContainer:
	const AT := Vector3(53.62, 0.0, -1.72)
	const FROM := Vector3(52.0, 1.42, 0.35)
	const TO := Vector3(55.6, 1.50, -3.0)
	const TOWER_FROM := Vector3(94.2, 1.30, 1.6)
	const TOWER_TO := Vector3(103.4, 15.0, -20.5)
	var tower := false               # the picture behind "New story"
	var view: SubViewport
	var area: Area = null
	var look: Look
	var her: Person
	var cam: Camera3D
	var t := 0.0
	var _plan: Area = null
	var _job: Thread = null
	var _lv := 1
	var hold := false                # a still is being taken: no drift

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		process_mode = Node.PROCESS_MODE_ALWAYS
		stretch = true
		modulate.a = 0.0

	func setup(lv: int) -> void:
		_lv = lv
		view = SubViewport.new()
		Look.setup_view(view, lv)
		view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		add_child(view)
		var lens := ShaderMaterial.new()
		lens.shader = Mats.shader(Look.LENS)
		lens.set_shader_parameter("vignette", 0.55)
		material = lens
		_plan = Area.new()
		if OS.has_feature("web"):                    # no threads in a browser
			_plan_it()
			return
		_job = Thread.new()
		_job.start(_plan_it)

	func _plan_it() -> void:
		Town.new().plan(_plan, "street")
		_plan.light = Mats.Air.read("street", _lv)

	func _exit_tree() -> void:
		if _job != null and _job.is_started():
			_job.wait_to_finish()
		if _plan != null and is_instance_valid(_plan) and not _plan.is_inside_tree():
			_plan.free()

	## True once it can be drawn. `arrays`: the surface pictures, read by the game.
	func ready_with(arrays: Array) -> bool:
		if area != null:
			return true
		if _plan == null or arrays.is_empty() or _job != null and _job.is_alive():
			return false
		if _job != null:
			_job.wait_to_finish()
			_job = null
		var mats := Mats.new()
		mats.setup(_lv, arrays)
		look = Look.new()
		view.add_child(look)
		look.build(_lv, mats)
		area = _plan
		_plan = null
		area.finish(mats, load(TITLE_FONT))
		view.add_child(area)
		look.set_area(area.look)
		look.set_light(area.light)
		look.set_lamps(area.lamps, [0, 1, 3, 6][_lv])
		look.set_time(0.0, 0.0, 1.0, Vector3(0.4, -0.5, 0.3).normalized(), Vector3(-0.35, 0.45, 0.8).normalized())
		her = Person.new()
		view.add_child(her)
		her.set_up("you_coat", _lv, mats)
		her.position = AT
		her.rotation.y = -0.62
		her.skin.set_shader_parameter("marks", 1.0)
		var key := OmniLight3D.new()                 # the lamp across the street, for her face
		key.position = AT + Vector3(-1.5, 2.5, 2.1)
		key.light_color = Color("ffcf94")
		key.light_energy = 1.5
		key.omni_range = 5.5
		key.light_specular = 0.4
		view.add_child(key)
		cam = Camera3D.new()
		cam.fov = 38.0
		cam.far = 260.0
		view.add_child(cam)
		cam.make_current()
		_frame()
		return true

	## Another place in the same street: the picture comes up again from the dark.
	func turn_to(p_tower: bool) -> void:
		if tower != p_tower:
			tower = p_tower
			modulate.a = 0.0

	func _frame() -> void:
		var k := 0.0 if hold else 1.0
		if tower:
			var wide := view.size.y <= view.size.x
			cam.look_at_from_position(TOWER_FROM + Vector3(sin(t * 0.11) * 0.5, 0, 0) * k, TOWER_TO + Vector3(0, 0.0 if wide else 1.5, 0))
			cam.fov = 50.0 if wide else 74.0
			return
		var from := FROM + Vector3(sin(t * 0.13) * 0.16, sin(t * 0.21) * 0.03, cos(t * 0.11) * 0.08) * k
		var up := view.size.y > view.size.x                                       # a phone held upright: she stands in the middle
		cam.look_at_from_position(from, TO if not up else AT + Vector3(0.05, 0.98, 0.0))
		cam.fov = 38.0 if not up else 62.0
		# now and then she looks at whoever is looking at her
		var beat := fmod(t, 17.0)
		her.look(from if beat > 9.0 and beat < 13.5 else her.global_position + her.global_basis.z * 4.0 + Vector3(0.6, 1.5, 0))

	func _process(dt: float) -> void:
		if area == null or not is_visible_in_tree():
			return
		t += dt
		modulate.a = move_toward(modulate.a, 1.0, dt * 1.2)
		look.eye = AT + Vector3(-0.6, 2.5, 1.4) if not tower else TOWER_FROM + Vector3(0, 1.4, -1.0)
		look.stand([AT])
		look.tick(dt)
		_frame()
		material.set_shader_parameter("clock", fmod(t, 100.0))

## Dark behind the words, so the picture can be anything.
class Shade extends Control:
	var mode := "landing"

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if mode != "landing":                        # dark at the top and at the foot, where the words are; the tower stands clear
			_fade(Rect2(0, 0, size.x, size.y * 0.42), Color(INK, 0.86), Color(INK, 0.30), false)
			_fade(Rect2(0, size.y * 0.42, size.x, size.y * 0.58), Color(INK, 0.30), Color(INK, 0.88), false)
			return
		# the Landing: a breath of dark in the painting's own dark corner, under the buttons; the moon and the neck stay as painted
		if size.y > size.x:
			_fade(Rect2(0, size.y * 0.56, size.x, size.y * 0.44), Color(INK, 0.0), Color(INK, 0.80), false)
			return
		var c := PackedColorArray([Color(INK, 0.0), Color(INK, 0.0), Color(INK, 0.0), Color(INK, 0.72)])
		draw_polygon(PackedVector2Array([Vector2(0, size.y * 0.30), Vector2(size.x * 0.46, size.y * 0.30), Vector2(size.x * 0.46, size.y), Vector2(0, size.y)]), c)

	func _fade(r: Rect2, a: Color, b: Color, across: bool) -> void:
		draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
			PackedColorArray([a, b, b, a] if across else [a, a, b, b]))

class Menu extends Base:
	var still: TextureRect
	var show: Show = null
	var shade: Shade
	var title_lbl: Label
	var play_btn: Button
	var play_sub: Label
	var new_btn: Button
	var icons: HBoxContainer
	var foot: HBoxContainer = null
	var moon: MoonArt
	var sky: Texture2D = null
	var _sub_full := ""
	var ask: Label
	var _awake := true

	func accent() -> Color:
		return GOLD

	func thread_art() -> Control:
		return MoonArt.new()

	func build_screens() -> void:
		_plain_records.call_deferred()
		process_mode = Node.PROCESS_MODE_ALWAYS
		still = TextureRect.new()
		still.name = "Hero"
		still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		still.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		still.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if ResourceLoader.exists(STILL):
			still.texture = load(STILL)
		if ResourceLoader.exists(STILL_AGAIN):
			sky = load(STILL_AGAIN)
		add_child(still)
		still.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		shade = Shade.new()
		add_child(shade)
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

		var land := add_screen("landing", "landing", still, false)
		corner(land, "←", kit._on_hub_pressed)
		moon = MoonArt.new()                        # the thread, over the name
		moon.name = "Moon"
		land.add_child(moon)
		title_lbl = title(land, kit.tr("Turned").to_upper())
		title_lbl.name = "Name"
		title_lbl.add_theme_font_override("font", load(TITLE_FONT))
		title_lbl.add_theme_color_override("font_color", PAPER)
		play_btn = go_button("PLAY", _on_play, 126)
		play_btn.name = "Play"
		land.add_child(play_btn)
		play_sub = kit.label("", 22, INK, false, true)
		play_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		play_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		play_sub.clip_text = true
		play_btn.add_child(play_sub)
		play_sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		play_sub.offset_top = -42
		play_sub.offset_bottom = -12
		play_sub.offset_left = 26
		play_sub.offset_right = -26
		new_btn = pill(kit.tr("New story"), GOLD, 32, 76, false)
		kit.role(new_btn, "primary")
		new_btn.pressed.connect(kit.go_screen.bind("again"))
		land.add_child(new_btn)
		unbox(new_btn, PAPER)
		new_btn.add_theme_font_size_override("font_size", 34)
		icons = HBoxContainer.new()
		icons.alignment = BoxContainer.ALIGNMENT_CENTER
		icons.add_theme_constant_override("separation", 48)
		land.add_child(icons)
		var rec := icon("🏆", kit.go_screen.bind("records"))
		rec.name = "Records"
		icons.add_child(rec)
		var opt := icon("⚙", kit.go_screen.bind("options"))
		opt.name = "Options"
		icons.add_child(opt)
		if kit.has_method("make_footer"):           # named as the game's own, so the kit does not lay a second one over the picture
			foot = kit.make_footer()
			foot.name = "Footer"
			land.add_child(foot)
			_number_the_build()

		var again := add_screen("again", "setup", still)
		corner(again, "‹", kit.back_screen)
		title(again, kit.tr("New story"))
		ask = kit.label(kit.tr("The story you saved will be lost."), 34, PAPER, true, true)
		ask.mouse_filter = Control.MOUSE_FILTER_IGNORE
		again.add_child(ask)
		again.add_child(go_button("Begin", _on_begin, 120))
		refresh()

	func _can_resume() -> bool:
		return FileAccess.file_exists(str(kit.cfg.save_path))

	func _on_play() -> void:
		if _can_resume():
			kit._on_resume()
		else:
			_on_begin()

	func _on_begin() -> void:
		kit.play_now(kit.cfg.modes[0].action)

	func _number_the_build() -> void:
		var line = foot.get_node_or_null("FooterText")
		var catalog = kit.get_node_or_null("/root/Catalog")
		if line == null or catalog == null:
			return
		if maxi(int(catalog.local_version("turned2")), int(catalog.get_game("turned2").get("version", 0))) >= PACK:
			return
		var parts: Array = []
		for part in str(line.text).split(" · "):
			if not (part.begins_with("v") and part.substr(1).is_valid_int()):
				parts.append(part)
		parts.insert(mini(1, parts.size()), "v%d test %d" % [PACK, TRY])
		line.text = " · ".join(parts)

	func refresh() -> void:
		if play_btn == null:
			return
		var resume := _can_resume()
		play_btn.text = kit.tr("RESUME") if resume else kit.tr("PLAY")
		play_sub.text = str(kit.cfg.resume_text.call()) if resume else ""
		play_sub.visible = play_sub.text != ""
		_sub_full = play_sub.text
		_lift(play_sub.visible)
		_fit_sub()
		new_btn.visible = resume

	## RESUME sits a little higher when a second line stands under it.
	func _lift(on: bool) -> void:
		for s in ["normal", "hover", "pressed", "focus", "disabled"]:
			if not play_btn.has_meta("sb_" + s):
				play_btn.set_meta("sb_" + s, play_btn.get_theme_stylebox(s))
			var sb: StyleBox = play_btn.get_meta("sb_" + s)
			if on:
				sb = sb.duplicate()
				sb.content_margin_top = 0.0
				sb.content_margin_bottom = 20.0
			play_btn.add_theme_stylebox_override(s, sb)

	## What waits in the saved story, on one line inside the pill's round ends; a long one ends in "...".
	func _fit_sub() -> void:
		if _sub_full == "" or play_btn.size.x < 120.0:
			return
		var w := play_btn.size.x - 56.0                 # (the pill is almost at its full width where this line stands)
		play_sub.text = _sub_full
		fit(play_sub, 24, w)
		if play_sub.get_theme_font_size("font_size") >= 18:
			return
		play_sub.add_theme_font_size_override("font_size", 18)
		var font: Font = play_sub.get_theme_font("font")
		var words := Array(_sub_full.split(" "))
		while words.size() > 2 and font.get_string_size(" ".join(words) + "...", HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x > w:
			words.pop_back()
		while words.size() > 2 and str(words[-1]).length() < 4:       # (no line that ends on a small word)
			words.pop_back()
		play_sub.text = " ".join(words) + "..."

	func on_screen(id: String) -> void:
		super(id)
		shade.mode = id
		still.texture = sky if id == "again" and sky != null else load(STILL)
		_shift_still()
		if show != null:
			show.turn_to(true)
			show.visible = id == "again"
		shade.queue_redraw()
		refresh()

	func set_active(on: bool) -> void:
		visible = on

	func sleep(on: bool) -> void:
		_awake = not on
		if on and show != null:
			show.queue_free()
			show = null

	func _process(_dt: float) -> void:
		if not _awake or not is_visible_in_tree() or g == null or not "level" in g:
			return
		if show == null:
			if g.level == 0 or shade.mode != "again":      # the lowest level keeps the still (tests and weak phones too)
				return
			show = Show.new()
			add_child(show)
			move_child(show, still.get_index() + 1)
			show.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			show.setup(g.level)
			show.tower = true
		elif show.area == null:
			show.ready_with(g._arrays if g.pictures_ready() else [])

	## Records: a thin line under each badge in place of a box round it (STANDARDS 19f).
	func _plain_records() -> void:
		if is_inside_tree() and kit.ach_box != null and not kit.ach_box.child_entered_tree.is_connected(_plain_badge):
			kit.ach_box.child_entered_tree.connect(_plain_badge)

	func _plain_badge(n: Node) -> void:
		if n is PanelContainer:
			var sb := StyleBoxFlat.new()
			sb.draw_center = false
			sb.border_color = Color(1, 1, 1, 0.14)
			sb.border_width_bottom = 1
			sb.set_content_margin_all(12)
			(n as PanelContainer).add_theme_stylebox_override("panel", sb)

	## Upright only a slice of the wide painting fits: the slice with the marks.
	func _shift_still() -> void:
		var w := size.y * 16.0 / 9.0
		var up := size.y > size.x and shade.mode != "again"
		still.offset_left = size.x * 0.5 - w * 0.62 if up else 0.0
		still.offset_right = still.offset_left + w - size.x if up else 0.0

	func layout_extra(s: Vector2) -> void:
		var cw := clampf(s.x * 0.29, 330.0, 500.0)
		var x := s.x * 0.05
		title_lbl.position = Vector2(x, s.y * 0.265)               # (under the painted moon)
		title_lbl.size = Vector2(cw, s.y * 0.24)
		title_lbl.clip_text = false                  # the T's tail hangs out over the edge of the word
		fit(title_lbl, int(s.y * 0.19), title_lbl.size.x * 0.98)
		var y := s.y * 0.48
		if s.y > s.x:                                # upright: the name above her, the buttons below
			cw = clampf(s.x * 0.58, 330.0, 520.0)
			x = (s.x - cw) / 2.0
			title_lbl.position = Vector2(s.x * 0.17, s.y * 0.075)
			title_lbl.size = Vector2(s.x * 0.66, s.y * 0.14)
			fit(title_lbl, int(s.y * 0.11), title_lbl.size.x * 0.92)
			y = s.y * 0.67
		moon.visible = s.y > s.x                     # (sideways the painting's own moon hangs there)
		var ms := s.y * (0.13 if s.y <= s.x else 0.085)
		moon.size = Vector2(ms, ms)
		moon.position = Vector2(title_lbl.position.x + (title_lbl.size.x - ms) / 2.0, title_lbl.position.y + title_lbl.size.y * 0.16 - ms)
		_shift_still()
		# PLAY, New story, the two icons: one column that always ends above the footer (large text leaves 514 units of height)
		var low := s.y < 640.0
		var h: Array = [126.0, 76.0, 96.0, 10.0] if not low else [104.0, 60.0, 78.0, 2.0]
		y = minf(y, s.y - 54.0 - (h[0] + h[1] + h[2] + h[3] * 2.0))
		play_btn.custom_minimum_size.y = h[0]
		new_btn.custom_minimum_size.y = h[1]
		for b in icons.get_children():
			(b as Control).custom_minimum_size.y = h[2]
		play_btn.position = Vector2(x, y)
		play_btn.size = Vector2(cw, h[0])
		_fit_sub()
		new_btn.size = Vector2(cw, h[1])
		new_btn.position = Vector2(x, y + h[0] + h[3])
		icons.size = Vector2(cw, h[2])
		icons.position = Vector2(x, y + h[0] + h[1] + h[3] * 2.0)
		if foot != null:
			foot.size = Vector2(cw, 30)
			foot.position = Vector2(x, s.y - 46.0)
		for id in screens:
			var th: Control = screens[id].get_node_or_null("Thread")
			if th != null:
				th.size = Vector2(110, 110)
				th.position = Vector2((s.x - 110.0) / 2.0, s.y * 0.20)
				if id == "again":                    # in the open sky beside the tower
					th.position = Vector2(s.x * 0.74 - 55.0, s.y * 0.19)
		var again: Control = screens.again
		ask.size = Vector2(minf(s.x * 0.7, 760.0), 60)
		ask.position = Vector2((s.x - ask.size.x) / 2.0, s.y * 0.46)
		ask.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var st: Control = again.get_node("Start")
		st.size = Vector2(cw, 120)
		st.position = Vector2((s.x - cw) / 2.0, s.y * 0.68)
