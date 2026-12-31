extends RefCounted

## The Hunt's menus, on the shared base menu_carousel.gd (games/sniper_hold/MENU_MAP.md):
## LANDING (PLAY, SHOP, GUIDE, 🏆 ⚙) -> REGION (a map of the world, one region at a time) -> START.
## SHOP: rifles and gear, one thing at a time; buying takes two taps (BUY n, then CONFIRM n).
## GUIDE: every animal, turned in the hand; SEE INSIDE makes it glass and names its organs.
## Behind the Landing: the owner's painted picture (its title is lettered on it). Shop and Guide: a live 3D picture (Show).
## Thread: hoof prints that walk across. Records, Options, Pause are the kit's cards.

const Base = preload("res://scripts/games/sniper_hold/menu_carousel.gd")
const Data = preload("res://scripts/games/sniper_hold/sniper_hold_data.gd")
const Map = preload("res://scripts/games/sniper_hold/sniper_hold_map.gd")
const Hud = preload("res://scripts/games/sniper_hold/sniper_hold_hud.gd")
const Rig = preload("res://scripts/games/sniper_hold/sniper_hold_rig.gd")
const Beast = preload("res://scripts/games/sniper_hold/sniper_hold_beast.gd")
const Rifle = preload("res://scripts/games/sniper_hold/sniper_hold_rifle.gd")
const World = preload("res://scripts/games/sniper_hold/sniper_hold_world.gd")
const Result = preload("res://scripts/games/sniper_hold/sniper_hold_result.gd")
const GOLD := Color("ffc857")
const BONE := Color("f6ecd6")
const RED := Color("ff5a48")
const TABS := ["Rifles", "Gear"]

static func build(kit, home: Control) -> Control:
	var m := Menu.new(kit)
	home.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return m

static func options(_kit, _body: VBoxContainer) -> void:
	pass

static func thread() -> Control:
	var m := Prints.new()
	m.custom_minimum_size = Vector2(90, 90)
	return m

static func card_look(overlay: Control, title_lbl: Label, nav: Button) -> void:
	Base.card_look(overlay, title_lbl, nav, GOLD)

static func pause_look(title_lbl: Label) -> void:
	Base.pause_look(title_lbl, GOLD)

static func draw_print(c: CanvasItem, o: Vector2, r: float, col: Color, d: Vector2 = Vector2(0, -1)) -> void:
	Map._hoof(c, o, d, r, col)

## The thread: hoof prints walking up the corner, one after the other.
class Prints extends Control:
	var t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(d: float) -> void:
		if is_visible_in_tree():
			t += d
			queue_redraw()

	func _draw() -> void:
		var s := minf(size.x, size.y)
		if s < 4.0:
			return
		var dir := Vector2(0.45, -0.9).normalized()
		for i in 4:
			var k := (i + fmod(t * 0.5, 1.0)) / 4.0
			var p := size * 0.5 + dir * (k - 0.5) * s * 0.95 + dir.orthogonal() * (s * 0.11 if (i + int(t * 0.5)) % 2 == 0 else -s * 0.11)
			Map._hoof(self, p, dir, s * 0.12, Color(GOLD, sin(k * PI)))

## The 3D picture of the Shop and the Guide: one rifle or one animal in a dark green room.
class Show extends SubViewportContainer:
	var view: SubViewport
	var stage := Node3D.new()
	var cam := Camera3D.new()
	var gun: MeshInstance3D
	var beast: Node3D
	var rig
	var key := ""
	var wide := false
	var side_x := -0.4           # where it stands on a wide picture
	var glass := 0.0
	var want_glass := 0.0
	var turn := 0.0
	var t := 0.0
	var top := 0.0

	func _init() -> void:
		stretch = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func setup() -> void:
		view = SubViewport.new()
		view.own_world_3d = true
		view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		var q := World.best_quality()
		view.scaling_3d_scale = 0.75 if q == 0 else 1.0
		view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		add_child(view)
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color("10180f")
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("9fb0a0")
		env.ambient_light_energy = 0.55
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		cam.environment = env
		cam.fov = 30.0
		cam.near = 0.05
		view.add_child(cam)
		view.add_child(stage)
		for l in [[Vector3(-35, 35, 0), 1.35, "ffe9c4"], [Vector3(-20, -130, 0), 0.6, "8fb8ff"]]:
			var d := DirectionalLight3D.new()
			d.rotation_degrees = l[0]
			d.light_energy = l[1]
			d.light_color = Color(l[2])
			view.add_child(d)

	func clear() -> void:
		if beast != null:
			beast.queue_free()
			beast = null
		if gun != null:
			gun.visible = false

	func rifle(r: Dictionary) -> void:
		if key == "r" + str(r.id):
			return
		key = "r" + str(r.id)
		clear()
		if gun == null:
			gun = MeshInstance3D.new()
			gun.material_override = Rifle.material()
			stage.add_child(gun)
		gun.visible = true
		gun.mesh = Rifle.mesh(r)

	func animal(id: String) -> void:
		if key == "a" + id:
			return
		key = "a" + id
		clear()
		rig = Rig.new()
		rig.setup(id, 0.2)
		beast = Beast.new()
		beast.setup(id, rig)
		stage.add_child(beast)
		top = Beast.meshes(id)[0].get_aabb().end.y
		glass = 0.0
		turn = -0.5

	func _process(dt: float) -> void:
		if view == null or not is_visible_in_tree():
			return
		t += dt
		var d := 1.0
		var mid := Vector3.ZERO
		var asp := size.x / maxf(size.y, 1.0)
		if key.begins_with("r") and gun != null:
			gun.rotation = Vector3(0, PI * 0.5 + 0.35 * sin(t * 0.5), 0.05 * sin(t * 0.7))
			var bb := gun.mesh.get_aabb()
			mid = gun.transform.basis * bb.get_center()
			d = bb.size.z * 1.12 / (tan(deg_to_rad(15.0)) * 2.0 * (asp * 0.52 if wide else asp * 0.95))
		elif beast != null:
			glass = move_toward(glass, want_glass, dt * 1.8)
			turn += dt * (0.45 if want_glass < 0.5 else 0.0)
			if want_glass > 0.5:
				turn = lerp_angle(turn, 0.0, 1.0 - exp(-dt * 5.0))
			rig.speed = 0.0
			rig.want_alert = 0.6
			rig.want_look = 0.0 if want_glass > 0.5 else 0.4 * sin(t * 0.6)
			rig.step(dt)
			beast.rotation.y = turn + (0.10 * sin(t * 0.5) if want_glass > 0.5 else 0.0)
			beast.set_xray(smoothstep(0.0, 1.0, glass))
			beast.sync()
			var i: Dictionary = rig.info
			var hi: float = maxf(maxf(i.hi[1], rig.h * 1.2), top)
			mid = Vector3((i.lo[0] + i.hi[0]) * 0.5 * cos(beast.rotation.y), hi * 0.50, 0)
			var need_w: float = (i.hi[0] - i.lo[0]) * 1.18
			d = maxf(need_w / (asp * 0.56 if wide else asp * 0.92), hi * (1.62 if wide else 2.5)) / (tan(deg_to_rad(15.0)) * 2.0)
		cam.position = mid + Vector3(0, d * 0.10, d)
		cam.look_at(mid)
		var hh := tan(deg_to_rad(15.0)) * d
		cam.h_offset = -side_x * hh * asp if wide else 0.0
		cam.v_offset = hh * 0.14 if wide else -hh * 0.36

	func spots() -> Dictionary:
		var out := {}
		if beast == null or rig == null:
			return out
		var s := Vector2(view.size)
		var at := beast.transform
		for o in ["heart", "lung_r", "liver", "stomach", "guts", "kidney_r", "brain"]:
			out[Rig._organ(o)] = cam.unproject_position(at * rig.organ_at(o)) / s
		var sp: Array = rig.info.spine
		out["spine"] = cam.unproject_position(at * (rig.moved(0) * Rig.v3(sp[5]))) / s
		return out

## The organs' names over the glass animal.
class Names extends Hud:
	var show: Show

	func _process(_dt: float) -> void:
		if is_visible_in_tree():
			queue_redraw()

	func _draw() -> void:
		if show == null or show.glass < 0.4:
			return
		f = get_theme_default_font()
		u = clampf(minf(size.y, size.x) / 720.0, 0.66, 1.2)
		var room := Rect2(size.x * 0.03, size.y * 0.24, size.x * 0.52, size.y * 0.70) if show.wide else Rect2(size.x * 0.04, size.y * 0.17, size.x * 0.92, size.y * 0.35)
		labels(show.spots(), "", (show.glass - 0.4) / 0.6, room)

## A piece of gear, drawn.
class GearArt extends Control:
	var id := "camo"
	var t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(d: float) -> void:
		if is_visible_in_tree():
			t += d
			queue_redraw()

	func _draw() -> void:
		var s := minf(size.x, size.y)
		if s < 10.0:
			return
		var o := size * 0.5
		var r := s * 0.40
		draw_circle(o, r * 1.12, Color("1b2618"))
		draw_arc(o, r * 1.12, 0, TAU, 56, Color(GOLD, 0.35), 2.0)
		match id:
			"camo":
				var rn := RandomNumberGenerator.new()
				rn.seed = 4
				for i in 46:
					var a := rn.randf() * TAU
					var d := sqrt(rn.randf()) * r * 0.78
					var p := o + Vector2(cos(a), sin(a)) * d
					var w := a + 0.5 * sin(t * 1.2 + i)
					var q := Vector2(cos(w), sin(w)) * r * 0.24
					var n := q.orthogonal() * 0.36
					draw_colored_polygon(PackedVector2Array([p - q, p + n, p + q, p - n]), [Color("5d7a3a"), Color("8a7440"), Color("3f5a2c"), Color("a08a4e")][i % 4])
				for x in [-0.22, 0.22]:                 # somebody looks out of it
					draw_circle(o + Vector2(x * r, 0), r * 0.10, Color("0d120c"))
					draw_circle(o + Vector2(x * r + sin(t) * r * 0.03, 0), r * 0.045, BONE)
			"boots":
				for k in [-1.0, 1.0]:
					var p := o + Vector2(k * r * 0.42, r * 0.05 - maxf(0.0, sin(t * 3.0 + k)) * r * 0.10)
					draw_colored_polygon(PackedVector2Array([p + Vector2(-0.22, -0.62) * r, p + Vector2(0.14, -0.62) * r, p + Vector2(0.14, 0.12) * r, p + Vector2(0.34, 0.24) * r, p + Vector2(0.36, 0.42) * r, p + Vector2(-0.24, 0.42) * r]), Color("7a5230"))
					draw_line(p + Vector2(-0.26, 0.47) * r, p + Vector2(0.38, 0.47) * r, Color("2c2018"), r * 0.10)
					for i in 3:
						draw_line(p + Vector2(-0.10, -0.42 + i * 0.18) * r, p + Vector2(0.14, -0.36 + i * 0.18) * r, Color("d9c79a"), r * 0.04)
			"scent":
				draw_rect(Rect2(o + Vector2(-0.26, -0.20) * r, Vector2(0.52, 0.86) * r), Color("6c8f5a"))
				draw_rect(Rect2(o + Vector2(-0.26, 0.04) * r, Vector2(0.52, 0.34) * r), Color("e8dcb4"))
				draw_rect(Rect2(o + Vector2(-0.12, -0.44) * r, Vector2(0.24, 0.24) * r), Color("2c3428"))
				for i in 9:
					var k := fmod(t * 0.7 + i / 9.0, 1.0)
					draw_circle(o + Vector2(0.14 + k * 0.62, -0.36 + sin(i * 2.4) * 0.30 * k) * r, r * (0.03 + 0.07 * k), Color(0.85, 0.95, 0.85, 0.7 * (1.0 - k)))
				Map._hoof(self, o + Vector2(0, 0.21) * r, Vector2(0, -1), r * 0.12, Color("4b5b3a"))
			"tracker":
				for i in 5:
					var p := o + Vector2(-0.62 + i * 0.30, 0.42 - i * 0.22 + (0.10 if i % 2 == 0 else -0.10)) * r
					Map._hoof(self, p, Vector2(0.8, -0.6), r * 0.13, GOLD if fmod(t * 1.5, 5.0) > i else Color(GOLD, 0.35))
				var g := o + Vector2(0.18 + 0.12 * sin(t), -0.10) * r
				draw_arc(g, r * 0.32, 0, TAU, 40, BONE, r * 0.06)
				draw_line(g + Vector2(0.24, 0.24) * r, g + Vector2(0.52, 0.52) * r, Color("8a5a32"), r * 0.13)
			"rest":
				for k in [-1.0, 1.0]:
					draw_line(o + Vector2(k * 0.46, 0.74) * r, o + Vector2(-k * 0.14, -0.22) * r, Color("9a6b3c"), r * 0.10)
				draw_line(o + Vector2(0, 0.80) * r, o + Vector2(0, -0.10) * r, Color("7a5230"), r * 0.08)
				var y := sin(t * 1.5) * r * 0.015
				draw_line(o + Vector2(-0.78, -0.16) * r + Vector2(0, y), o + Vector2(0.84, -0.30) * r + Vector2(0, y), Color("2b2d30"), r * 0.08)
				draw_line(o + Vector2(-0.84, -0.10) * r + Vector2(0, y), o + Vector2(-0.30, -0.18) * r + Vector2(0, y), Color("6e4426"), r * 0.18)
			"calls":
				draw_colored_polygon(PackedVector2Array([o + Vector2(-0.66, 0.30) * r, o + Vector2(-0.56, 0.44) * r, o + Vector2(0.14, 0.24) * r, o + Vector2(0.26, -0.40) * r, o + Vector2(0.02, -0.24) * r]), Color("d9b679"))
				draw_line(o + Vector2(0.03, -0.28) * r, o + Vector2(0.27, -0.42) * r, Color("8a5a32"), r * 0.05)
				for i in 3:
					var k := fmod(t * 0.8 + i / 3.0, 1.0)
					draw_arc(o + Vector2(0.10, -0.28) * r, r * (0.25 + 0.6 * k), -1.15, 0.05, 16, Color(GOLD, 1.0 - k), r * 0.05)

## Little marks: how far something goes (levels, sizes). Text on the left, marks on the right.
class Marks extends Control:
	var rows: Array = []         # [word, n, of, colour] or [word, 0..1, 0, colour, old 0..1]

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func put(p_rows: Array) -> void:
		rows = p_rows
		queue_redraw()

	func _draw() -> void:
		if rows.is_empty():
			return
		var f := get_theme_default_font()
		var h := minf(size.y / rows.size(), 40.0)
		for i in rows.size():
			var r: Array = rows[i]
			var y := h * i
			var fs := int(h * 0.62)
			while fs > 12 and f.get_string_size(r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > size.x * 0.44:
				fs -= 1
			draw_string_outline(f, Vector2(0, y + h * 0.74), r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 7, Color(0, 0, 0, 0.85))
			draw_string(f, Vector2(0, y + h * 0.74), r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, BONE)
			var x := size.x * 0.48
			var w := size.x - x
			if int(r[2]) > 0:
				var one := minf(w / int(r[2]), h * 0.95)
				for k in int(r[2]):
					draw_circle(Vector2(x + one * (k + 0.5), y + h * 0.52), one * 0.33, r[3] if k < int(r[1]) else Color(1, 1, 1, 0.2))
			else:
				draw_line(Vector2(x, y + h * 0.52), Vector2(x + w, y + h * 0.52), Color(1, 1, 1, 0.16), h * 0.22)
				draw_line(Vector2(x, y + h * 0.52), Vector2(x + w * clampf(r[1], 0.04, 1.0), y + h * 0.52), r[3], h * 0.22)
				if r.size() > 4:
					draw_line(Vector2(x + w * r[4], y + h * 0.28), Vector2(x + w * r[4], y + h * 0.76), Color.WHITE, 3.0)

class Menu extends Base:
	var show: Show
	var names: Names
	var poster: Poster
	var shade: Shade
	var play_btn: Button
	var play_sub: Label
	var shop_btn: Button
	var guide_btn: Button
	var icons: HBoxContainer
	var name_lbl := {}
	var sub_lbl := {}
	var steps := {}
	var starts := {}
	var purse: Label
	var purse2: Label
	var world_map: Map
	var goal_marks: Marks
	var tab_btns: Array = []
	var tab := 0
	var shop_i := [0, 0]
	var shop_marks: Marks
	var gear_art: GearArt
	var cancel_btn: Button
	var confirm := ""
	var region_i := 0
	var beast_r := 0
	var beast_i := 0
	var beast_marks: Marks
	var part_btn: Button
	var inside := false

	func accent() -> Color:
		return GOLD

	func thread_art() -> Control:
		return Prints.new()

	func build_screens() -> void:
		show = Show.new()
		show.name = "Hero"
		add_child(show)
		show.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		show.setup()
		poster = Poster.new()
		add_child(poster)
		poster.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		shade = Shade.new()
		add_child(shade)
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		names = Names.new()
		names.show = show
		add_child(names)
		names.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

		var land := add_screen("landing", "landing", poster, false)
		corner(land, "←", kit._on_hub_pressed)
		play_btn = go_button("PLAY", _on_play, 112)
		play_btn.name = "Play"
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:      # room for the region's name under the word
			play_btn.get_theme_stylebox(st).content_margin_bottom = 30
		land.add_child(play_btn)
		play_sub = kit.label("", 22, INK, false, true)
		play_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		play_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		play_sub.clip_text = true
		play_btn.add_child(play_sub)
		play_sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		play_sub.offset_top = -38
		play_sub.offset_bottom = -8
		shop_btn = _word(kit.tr("Shop").to_upper(), kit.go_screen.bind("shop"), "primary")
		shop_btn.draw.connect(_draw_dot)
		land.add_child(shop_btn)
		guide_btn = _word(kit.tr("Guide").to_upper(), kit.go_screen.bind("guide"), "primary")
		land.add_child(guide_btn)
		icons = HBoxContainer.new()
		icons.name = "Icons"
		icons.alignment = BoxContainer.ALIGNMENT_CENTER
		icons.add_theme_constant_override("separation", 6)
		icons.add_child(icon("🏆", kit.go_screen.bind("records")))
		icons.add_child(icon("⚙", kit.go_screen.bind("options")))
		land.add_child(icons)

		var reg := _stepper("region", kit.tr("Region").to_upper(), _step_region, "START", _start)
		world_map = Map.new()
		world_map.progress = g.progress
		world_map.picked.connect(_pick_region)
		reg.add_child(world_map)
		reg.move_child(world_map, 0)
		goal_marks = Marks.new()
		reg.add_child(goal_marks)
		purse2 = _purse(reg)

		var shop := _stepper("shop", kit.tr("Shop").to_upper(), _step_shop, "BUY", _shop_action)
		for i in TABS.size():
			var b := _word(kit.tr(TABS[i]), _pick_tab.bind(i), "choice")
			shop.add_child(b)
			tab_btns.append(b)
		gear_art = GearArt.new()
		shop.add_child(gear_art)
		shop.move_child(gear_art, 0)
		shop_marks = Marks.new()
		shop.add_child(shop_marks)
		cancel_btn = _word(kit.tr("Cancel"), _cancel, "choice")
		cancel_btn.name = "Cancel"
		cancel_btn.visible = false
		shop.add_child(cancel_btn)
		purse = _purse(shop)

		var guide := _stepper("guide", kit.tr("Guide").to_upper(), _step_beast, "SEE INSIDE", _see)
		part_btn = _word("", _step_part, "choice")
		guide.add_child(part_btn)
		beast_marks = Marks.new()
		guide.add_child(beast_marks)

	func _purse(s: Control) -> Label:
		var c: Label = kit.label("", 32, GOLD, false, true)
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		c.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		c.add_theme_constant_override("outline_size", 10)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		s.add_child(c)
		return c

	func _word(word: String, cb: Callable, what: String) -> Button:
		var b := Button.new()
		b.text = word
		b.focus_mode = Control.FOCUS_NONE
		unbox(b)
		b.add_theme_font_size_override("font_size", 34)
		kit.role(b, what)
		b.pressed.connect(cb)
		return b

	## A screen that shows one thing at a time: title, ◀ ▶, a big name, a line, one green button.
	func _stepper(id: String, word: String, step: Callable, go: String, act: Callable) -> Control:
		var s := add_screen(id, "setup")
		corner(s, "←", kit.back_screen)
		title(s, word)
		steps[id] = []
		for d in [-1, 1]:
			var a := _word("◀" if d < 0 else "▶", step.bind(d), "nav")
			a.add_theme_font_size_override("font_size", 60)
			s.add_child(a)
			steps[id].append(a)
		for big in [true, false]:
			var l: Label = kit.label("", 46 if big else 25, Color.WHITE if big else BONE, false, true)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.clip_text = big
			if not big:
				l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
			l.add_theme_constant_override("outline_size", 12 if big else 8)
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			s.add_child(l)
			(name_lbl if big else sub_lbl)[id] = l
		starts[id] = go_button(go, act, 84)
		starts[id].get_theme_stylebox("disabled").shadow_size = 0      # no glow on what cannot be pressed
		starts[id].clip_text = true                    # never wider than its column: the words shrink instead
		s.add_child(starts[id])
		return s

	func _on_play() -> void:
		if g.saved_hunt() != null:
			kit._on_resume()
		else:
			kit.go_screen("region")

	# ---------- the map ----------

	func _pick_region(i: int) -> void:
		region_i = i
		confirm = ""
		g._sfx("tap")
		_refresh()

	func _step_region(d: int) -> void:
		region_i = posmod(region_i + d, Data.REGIONS.size())
		confirm = ""
		_refresh()

	func _start() -> void:
		var r: Dictionary = Data.REGIONS[region_i]
		if g.progress.has_region(r.id):
			kit.play_now(Callable(g, "start_hunt").bind(region_i))
			return
		_buy("rg", r.id)

	## Buying takes two taps: BUY n, then CONFIRM n.
	func _buy(kind: String, id: String) -> void:
		var p = g.progress
		if confirm != kind + ":" + id:
			if p.points() >= p.cost(kind, id) and p.cost(kind, id) > 0:
				confirm = kind + ":" + id
				g._sfx("tap")
		else:
			confirm = ""
			if p.buy(kind, id):
				g.SoundLib.play(g, "rpg/handle_coins")
				g.save_progress()
				if g.info:
					g.info.add("Things bought")
		_refresh()

	# ---------- the Shop ----------

	func _pick_tab(i: int) -> void:
		tab = i
		confirm = ""
		_refresh()

	func _cancel() -> void:
		confirm = ""
		g._sfx("tap")
		_refresh()

	func _step_shop(d: int) -> void:
		shop_i[tab] = posmod(shop_i[tab] + d, (Data.RIFLES if tab == 0 else Data.GEAR).size())
		confirm = ""
		_refresh()

	func _shop_action() -> void:
		var p = g.progress
		if tab == 0:
			var r: Dictionary = Data.RIFLES[shop_i[0]]
			if p.has_rifle(r.id):
				p.choose_rifle(r.id)
				g._sfx("tap")
				g.save_progress()
				_refresh()
			else:
				_buy("rf", r.id)
		else:
			_buy("g", Data.GEAR[shop_i[1]].id)

	# ---------- the Guide ----------

	func _list() -> Array:
		return Data.REGIONS[beast_r].animals + Data.REGIONS[beast_r].safe

	func _step_beast(d: int) -> void:
		beast_i += d
		if beast_i < 0:
			beast_r = posmod(beast_r - 1, Data.REGIONS.size())
			beast_i = _list().size() - 1
		elif beast_i >= _list().size():
			beast_r = posmod(beast_r + 1, Data.REGIONS.size())
			beast_i = 0
		_refresh()

	func _step_part() -> void:
		beast_r = posmod(beast_r + 1, Data.REGIONS.size())
		beast_i = 0
		_refresh()

	func _see() -> void:
		inside = not inside
		_refresh()

	# ---------- what each screen shows ----------

	func _refresh() -> void:
		if g == null or g.progress == null:
			return
		var id := str(kit.current_screen())
		if id == "":
			id = "landing"
		show.wide = size.x > size.y * 1.1
		show.visible = (id == "shop" and tab == 0) or id == "guide"
		names.visible = id == "guide"
		poster.visible = id in ["landing", "records", "options"]
		shade.mode = id
		shade.wide = show.wide
		shade.queue_redraw()
		match id:
			"region":
				_show_region()
			"shop":
				_show_shop()
			"guide":
				_show_beast()
		for k in name_lbl:
			fit(name_lbl[k], 48, name_lbl[k].size.x)
		for k in starts:
			fit(starts[k], 44, starts[k].size.x - 60.0)
			fit_box(sub_lbl[k], 25)

	## The biggest letters, up to fs, whose lines stay inside the label's place.
	func fit_box(l: Label, fs: int) -> void:
		var font := l.get_theme_font("font")
		while fs > 14 and font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_CENTER, l.size.x, fs).y + 4.0 * l.text.count("\n") > float(l.get_meta("high", 70.0)):
			fs -= 1
		l.add_theme_font_size_override("font_size", fs)

	func _show_region() -> void:
		var p = g.progress
		var r: Dictionary = Data.REGIONS[region_i]
		var open: bool = p.has_region(r.id)
		world_map.choose(region_i)
		purse2.text = kit.tr("%d pts") % p.points()
		name_lbl.region.text = kit.tr(r.name)
		var go: Button = starts.region
		goal_marks.visible = open
		if open:
			var next := ""
			for i in 5:
				if not p.goal_done(r.id, i):
					next = Result.goal_text(self, r.id, i)
					if p.goal_need(r.id, i) > 1:
						next += "  (%d / %d)" % [p.goal_now(r.id, i), p.goal_need(r.id, i)]
					break
			sub_lbl.region.text = next if next != "" else kit.tr("Every goal reached")
			goal_marks.put([[kit.tr("Goals"), p.goals_done(r.id), 5, GOLD], [kit.tr("Animals"), p.kinds(r.id), r.animals.size(), Color("8fcf6a")]])
			go.text = kit.tr("START")
			go.disabled = false
		else:
			var c: int = p.cost("rg", r.id)
			sub_lbl.region.text = kit.tr(r.place)
			go.text = kit.tr("%d points short") % (c - p.points()) if p.points() < c else (kit.tr("CONFIRM  %d") if confirm == "rg:" + r.id else kit.tr("OPEN  %d")) % c
			go.disabled = p.points() < c

	func _show_shop() -> void:
		var p = g.progress
		purse.text = kit.tr("%d pts") % p.points()
		for i in TABS.size():
			tab_btns[i].add_theme_color_override("font_color", GOLD if i == tab else Color(1, 1, 1, 0.75))
			tab_btns[i].add_theme_stylebox_override("normal", kit.underline_box(GOLD) if i == tab and kit.has_method("underline_box") else StyleBoxEmpty.new())
		gear_art.visible = tab == 1
		cancel_btn.visible = confirm != ""
		var go: Button = starts.shop
		var c := 0
		var d: Dictionary
		if tab == 0:
			d = Data.RIFLES[shop_i[0]]
			var now: Dictionary = Data.find(Data.RIFLES, str(p.data.rifle))
			show.rifle(d)
			c = p.cost("rf", d.id)
			name_lbl.shop.text = kit.tr(d.name)
			var big: Array = []
			for r in Data.REGIONS:
				for a in r.animals:
					if int(Data.animal(a).size) == int(d.power) and big.size() < 3 and p.has_region(r.id):
						big.append(kit.tr(Data.animal(a).name))
			sub_lbl.shop.text = kit.tr("Up to: %s") % ", ".join(big)
			shop_marks.put([[kit.tr("Power"), d.power, 5, GOLD], [kit.tr("Zoom"), d.zoom / 14.0, 0, GOLD, now.zoom / 14.0], [kit.tr("Steady"), (1.35 - d.sway) / 0.65, 0, GOLD, (1.35 - now.sway) / 0.65],
				[kit.tr("Flat shot"), (d.speed - 300.0) / 660.0, 0, GOLD, (now.speed - 300.0) / 660.0]])
			var mine: bool = p.has_rifle(d.id)
			var on: bool = mine and now.id == d.id
			go.text = (kit.tr("In use") if on else kit.tr("Select")).to_upper() if mine else kit.tr("BUY  %d") % c
			go.disabled = on or (not mine and p.points() < c)
			if mine:
				c = 0
		else:
			d = Data.GEAR[shop_i[1]]
			gear_art.id = d.id
			c = p.cost("g", d.id)
			name_lbl.shop.text = kit.tr(d.name)
			sub_lbl.shop.text = kit.tr(d.what)
			shop_marks.put([[kit.tr("Level"), p.gear(d.id), 3, GOLD]])
			go.text = kit.tr("Full").to_upper() if c == 0 else kit.tr("BUY  %d") % c
			go.disabled = c == 0 or p.points() < c
		if confirm != "":
			go.text = kit.tr("CONFIRM  %d") % c
		elif c > p.points():
			go.text = kit.tr("%d points short") % (c - p.points())

	func _show_beast() -> void:
		var p = g.progress
		beast_i = clampi(beast_i, 0, _list().size() - 1)
		var id: String = _list()[beast_i]
		var d: Dictionary = Data.animal(id)
		show.animal(id)
		show.want_glass = 1.0 if inside else 0.0
		name_lbl.guide.text = kit.tr(d.name)
		name_lbl.guide.add_theme_color_override("font_color", Color.WHITE if Data.legal(id) else RED.lightened(0.25))
		sub_lbl.guide.text = kit.tr(d.fact)
		part_btn.text = "‹  " + kit.tr(Data.REGIONS[beast_r].name).to_upper() + "  ›"
		if Data.legal(id):
			beast_marks.put([[kit.tr("Rifle power"), d.size, 5, GOLD]])
		else:
			beast_marks.put([[kit.tr("Protected"), 0, 5, RED]])
		starts.guide.text = kit.tr("CLOSE") if inside else kit.tr("SEE INSIDE")
		var n: int = p.taken(id)
		if n > 0:
			sub_lbl.guide.text += "\n" + kit.tr("Taken: %d  ·  longest shot %d m") % [n, int(p.data.book[id].far)]

	func refresh() -> void:
		var resume: bool = g != null and g.saved_hunt() != null
		play_btn.text = kit.tr("RESUME") if resume else kit.tr("PLAY")
		play_sub.text = str(kit.cfg["resume_text" if resume else "play_sub"].call())
		if g != null and g.progress != null:
			shop_btn.text = kit.tr("Shop").to_upper()
			guide_btn.text = kit.tr("Guide").to_upper()
			shop_btn.queue_redraw()

	## A gold dot at the corner of the word SHOP: something there is within your points.
	func _draw_dot() -> void:
		if g == null or g.progress == null or not g.progress.can_afford_any():
			return
		var fs := shop_btn.get_theme_font_size("font_size")
		var w: float = shop_btn.get_theme_font("font").get_string_size(shop_btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var at := Vector2(shop_btn.size.x * 0.5 + w * 0.5 + 11.0, shop_btn.size.y * 0.5 - fs * 0.38)
		shop_btn.draw_circle(at, 9.0, Color(0, 0, 0, 0.7))
		shop_btn.draw_circle(at, 6.5, GOLD)

	func on_screen(id: String) -> void:
		super(id)
		confirm = ""
		if id == "landing":
			refresh()
		elif id == "region":
			region_i = Data.region_index(str(g.progress.data.region))
			world_map.at = region_i
			world_map.from = region_i
		elif id == "shop":
			for i in Data.RIFLES.size():
				if Data.RIFLES[i].id == str(g.progress.data.rifle):
					shop_i[0] = i
			# the next rifle you could want, if there is one
			for i in Data.RIFLES.size():
				if not g.progress.has_rifle(Data.RIFLES[i].id):
					shop_i[0] = i
					break
		elif id == "guide":
			inside = false
			beast_r = Data.region_index(str(g.progress.data.region))
			beast_i = 0
		_refresh()

	func reskin() -> void:
		_refresh()

	func layout_extra(s: Vector2) -> void:
		var wide := s.x > s.y * 1.1
		var cw := minf(s.x * 0.38, 540.0) if wide else minf(s.x - 72.0, 620.0)
		var x := s.x * 0.965 - cw if wide else (s.x - cw) / 2.0
		# the Landing: on the grass under the deer
		var lw := minf(s.x * 0.44, 600.0) if wide else minf(s.x - 60.0, 620.0)
		var lx := s.x * 0.965 - lw if wide else (s.x - lw) / 2.0
		var row := s.y - 92.0 if wide else s.y - 236.0
		play_btn.custom_minimum_size.y = 100.0
		play_btn.size = Vector2(lw, 100)
		play_btn.position = Vector2(lx, row - 104.0)
		var iw := 200.0
		var ww := (lw - iw) / 2.0 if wide else lw / 2.0
		var k := 0
		for b in [shop_btn, guide_btn]:
			b.size = Vector2(ww, 88)
			b.position = Vector2(lx + ww * k, row)
			fit(b, 38, ww - 30.0)
			k += 1
		var same := mini(shop_btn.get_theme_font_size("font_size"), guide_btn.get_theme_font_size("font_size"))
		for b in [shop_btn, guide_btn]:
			b.add_theme_font_size_override("font_size", same)
		icons.size = Vector2(iw, 88)
		icons.position = Vector2(lx + lw - iw, row) if wide else Vector2((s.x - iw) / 2.0, row + 100.0)
		for id in screens:
			var th: Control = screens[id].get_node_or_null("Thread")
			if th != null:
				th.size = Vector2(64, 64)
				th.position = Vector2(s.x - 88.0, 50.0) if not (id in ["shop", "region"]) else (Vector2(s.x * 0.5 - 220.0, 50.0) if wide else Vector2(s.x - 80.0, 112.0))
				th.visible = id == "guide" or wide
			var kw: Control = screens[id].get_node_or_null("Keyword")
			if kw != null and id != "landing":
				kw.position.x = 128.0
				kw.size.x = s.x - 128.0 - (250.0 if id in ["shop", "region"] else 128.0)
				if wide:
					kw.size.x = minf(kw.size.x, s.x * 0.5 - 128.0 + (s.x * 0.5 - 250.0))
				fit(kw, 64, kw.size.x)
				if wide and th != null and id in ["shop", "region"]:        # the prints stop short of the word
					var word: float = kw.get_theme_font("font").get_string_size(kw.text, HORIZONTAL_ALIGNMENT_LEFT, -1, kw.get_theme_font_size("font_size")).x
					th.position.x = kw.position.x + (kw.size.x - word) * 0.5 - 96.0
		var bottom := s.y - 34.0
		var low := wide and s.y < 640.0              # a short screen (text size 1.4): everything a little tighter
		var gh := 84.0 if low else 104.0
		for id in starts:
			var st: Control = starts[id]
			st.size = Vector2(cw, gh)
			st.position = Vector2(x, bottom - gh)
			var top := s.y * 0.24 if wide else bottom - 104.0 - 236.0
			if id == "shop" and wide:
				top = 166.0 if low else 194.0
			if id == "guide":
				top = (s.y * 0.17 + 84.0) if wide else bottom - 104.0 - 260.0
			name_lbl[id].position = Vector2(x, top)
			name_lbl[id].size = Vector2(cw, 60)
			sub_lbl[id].position = Vector2(x, top + 60.0)
			sub_lbl[id].size = Vector2(cw, 70)
			sub_lbl[id].set_meta("high", (38.0 if low else 58.0) if id == "shop" and wide else 70.0)
			for i in 2:
				var a: Control = steps[id][i]
				a.size = Vector2(110, 110)
				var y := s.y * 0.46 if wide else s.y * 0.30
				if id == "region":
					y = s.y * 0.80 if wide else name_lbl[id].position.y - 118.0
				elif id == "shop":
					y = s.y * (0.76 if wide else 0.42)                       # beside the rifle's shadow, never on the rifle
				a.position = Vector2(s.x * 0.02 if i == 0 else (x - 122.0 if wide else s.x - 122.0), y)
				if not wide and i == 0:
					a.position.x = 12.0
		# the map
		world_map.position = Vector2(s.x * 0.02, s.y * 0.17) if wide else Vector2(8.0, s.y * 0.13)
		world_map.size = Vector2(x - s.x * 0.05, s.y * 0.66) if wide else Vector2(s.x - 16.0, s.y * 0.34)
		goal_marks.size = Vector2(cw, 76)
		goal_marks.position = Vector2(x, sub_lbl.region.position.y + 74.0)
		for c in [purse, purse2]:
			c.size = Vector2(230, 44)
			c.position = Vector2(s.x - 230.0 - 26.0, 58.0)
		# the Shop
		for i in tab_btns.size():
			var b: Button = tab_btns[i]
			b.custom_minimum_size = Vector2.ZERO
			b.size = Vector2(cw / 2.0, 60 if low else 72)
			b.position = Vector2(x + cw / 2.0 * i, name_lbl.shop.position.y - (64.0 if low else 78.0) if wide else 128.0)
			fit(b, 34, cw / 2.0 - 20.0)
		gear_art.position = Vector2(s.x * 0.11, s.y * 0.20) if wide else Vector2(s.x * 0.15, s.y * 0.19)
		gear_art.size = Vector2(x - s.x * 0.24, s.y * 0.66) if wide else Vector2(s.x * 0.70, s.y * 0.32)
		shop_marks.position = Vector2(x, sub_lbl.shop.position.y + ((40.0 if low else 62.0) if wide else 58.0))
		shop_marks.size = Vector2(cw, minf(160.0, starts.shop.position.y - shop_marks.position.y - 18.0))
		cancel_btn.size = Vector2(150, 72)
		cancel_btn.position = Vector2(x + cw - 150.0, starts.shop.position.y - 70.0) if not wide else Vector2(x - 170.0, starts.shop.position.y + 16.0)
		fit(cancel_btn, 30, 140.0)
		# the Guide
		part_btn.size = Vector2(cw, 72)
		part_btn.position = Vector2(x, name_lbl.guide.position.y - 74.0)
		fit(part_btn, 28, cw - 20.0)
		sub_lbl.guide.size = Vector2(cw, 120)
		sub_lbl.guide.set_meta("high", clampf(starts.guide.position.y - 54.0 - sub_lbl.guide.position.y, 60.0, 150.0))
		beast_marks.size = Vector2(cw, 38)
		beast_marks.position = Vector2(x, starts.guide.position.y - 50.0)
		if g != null:
			_refresh()

## The owner's picture (Minigame Art, 2026-12), uncut on the side its name and the deer are: wide = the whole width from the
## top; upright = the right half, the name over the deer.
class Poster extends Control:
	var pic: Texture2D = load("res://games/sniper_hold/landing_bg.jpg")

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var low := Color("1a1c10")
		draw_rect(Rect2(Vector2.ZERO, size), low)
		if pic == null:
			return
		var p := pic.get_size()
		if size.x > size.y * 1.1:
			var k := maxf(size.x / p.x, size.y / p.y)
			draw_texture_rect(pic, Rect2(Vector2((size.x - p.x * k) * 0.5, 0), p * k), false)
		else:
			var k := size.x / (p.x * 0.56)
			draw_texture_rect(pic, Rect2(Vector2(size.x - p.x * k, 0), p * k), false)
			var h := p.y * k
			draw_polygon(PackedVector2Array([Vector2(0, h * 0.80), Vector2(size.x, h * 0.80), Vector2(size.x, h + 1.0), Vector2(0, h + 1.0)]), PackedColorArray([Color(low, 0), Color(low, 0), low, low]))

## Darkens the picture where words stand, and is the ground of the map and the Shop.
class Shade extends Control:
	var mode := "landing"
	var wide := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := Color("0c130d")
		match mode:
			"records", "options":
				draw_rect(Rect2(Vector2.ZERO, size), Color(c, 0.78))
			"landing":
				_fade(Rect2(0, size.y * 0.62, size.x, size.y * 0.38), Color(c, 0.0), Color(c, 0.72), false)
			"region":
				draw_rect(Rect2(Vector2.ZERO, size), Color("16241f"))
				_fade(Rect2(0, 0, size.x, size.y), Color("22362f"), Color("0e1712"), false)
			"shop", "guide":
				if mode == "shop" and get_parent().tab == 1:
					draw_rect(Rect2(Vector2.ZERO, size), Color("10180f"))
				if wide:
					_fade(Rect2(size.x * 0.50, 0, size.x * 0.12, size.y), Color(c, 0.0), Color(c, 0.62), true)
					draw_rect(Rect2(size.x * 0.62, 0, size.x, size.y), Color(c, 0.62))
				else:
					_fade(Rect2(0, size.y * 0.50, size.x, size.y * 0.12), Color(c, 0.0), Color(c, 0.75), false)
					draw_rect(Rect2(0, size.y * 0.62, size.x, size.y), Color(c, 0.75))

	func _fade(r: Rect2, a: Color, b: Color, across: bool) -> void:
		draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
			PackedColorArray([a, b, b, a] if across else [a, a, b, b]))
