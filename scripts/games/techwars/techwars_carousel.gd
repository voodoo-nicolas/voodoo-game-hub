extends RefCounted

## TechWars' menus, on the shared base menu_carousel.gd (games/techwars/MENU_MAP.md):
## LANDING (PLAY, ONLINE, SHOP, 🏆 ⚙) -> CAMPAIGN (one mission at a time on the picture of its place, five to a page, the
## fifth a boss) -> START; from there SURVIVAL: a place you have won, and START.
## ONLINE: a place, equal mechs or everyone's own, HOST; or join with a code (the hub's table lobby takes over).
## HANGAR: your own mech in 3D with its nine places round it (head, body, back, legs, both arms, drone, paint, trim). Tap a
## place, go through what fits there: it is on the mech at once, bought or not. Buying takes two taps (BUY n, CONFIRM n).
## UPGRADES, from there: steps, modules, the chips found on missions, feats.
## What only a feat or a boss brings shows that instead of a price.
## Thread: a cog that turns. Records, Options, Pause are the kit's cards.

const Base = preload("res://scripts/games/techwars/menu_carousel.gd")
const Data = preload("res://scripts/games/techwars/techwars_data.gd")
const Look = preload("res://scripts/games/techwars/techwars_look.gd")
const Robot = preload("res://scripts/games/techwars/techwars_robot.gd")
const Parts = preload("res://scripts/games/techwars/techwars_parts.gd")
const World = preload("res://scripts/games/techwars/techwars_world.gd")
const AMBER := Color("ffb347")
const GREEN := Color("55f09a")
const BONE := Color("eef3f2")
const RED := Color("ff4a36")
const YELLOW := Color("ffd84a")
const DARK := Color("0b0d0f")
const TABS := ["Upgrades", "Modules", "Chips", "Feats"]
const KINDS := ["u", "m", "c", "x"]
## The places of the mech: [id, word, left or right of it, how high its word stands (share of the screen), where the line
## goes on the mech (metres, before it turns)].
const PLACES := [
	["head", "Helmet", 0, 0.32, Vector3(0, 3.75, -0.2)], ["arm_r", "Right arm", 0, 0.46, Vector3(1.55, 2.5, -0.5)], ["torso", "Torso", 0, 0.60, Vector3(0.3, 3.0, -0.6)], ["legs", "Legs", 0, 0.74, Vector3(0.6, 1.0, 0)],
	["back", "Rear", 1, 0.26, Vector3(-0.3, 3.2, 0.9)], ["arm_l", "Left arm", 1, 0.40, Vector3(-1.55, 2.5, -0.5)], ["drone", "Drone", 1, 0.54, Vector3(-2.1, 4.3, 0.2)], ["paint", "Paint", 1, 0.68, Vector3(-0.7, 1.4, 0)], ["trim", "Trim", 1, 0.82, Vector3(-0.6, 0.4, 0)]]
const PAGE := 5                  # missions on one page of the way

static func build(kit, home: Control) -> Control:
	var m := Menu.new(kit)
	home.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return m

static func options(_kit, _body: VBoxContainer) -> void:
	pass

static func thread() -> Control:
	var m := Cog.new()
	m.custom_minimum_size = Vector2(90, 90)
	return m

static func card_look(overlay: Control, title_lbl: Label, nav: Button) -> void:
	Base.card_look(overlay, title_lbl, nav, AMBER)

static func pause_look(title_lbl: Label) -> void:
	Base.pause_look(title_lbl, AMBER)

## Shapes the screens and the result card share.
class Art:
	static func cog(c: CanvasItem, o: Vector2, r: float, col: Color, turn: float) -> void:
		var pts := PackedVector2Array()
		for i in 8:
			var a := turn + i * TAU / 8.0
			for q in [[-0.26, 0.76], [-0.17, 1.0], [0.17, 1.0], [0.26, 0.76]]:
				pts.append(o + Vector2(cos(a + q[0]), sin(a + q[0])) * r * q[1])
		c.draw_colored_polygon(pts, col)
		c.draw_circle(o, r * 0.34, DARK)

	static func star(c: CanvasItem, o: Vector2, r: float, col: Color) -> void:
		if r < 1.0:
			return
		var pts := PackedVector2Array()
		for i in 10:
			var a := -PI * 0.5 + i * TAU / 10.0
			pts.append(o + Vector2(cos(a), sin(a)) * r * (1.0 if i % 2 == 0 else 0.46))
		c.draw_colored_polygon(pts, col)

class Cog extends Control:
	var t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(d: float) -> void:
		if is_visible_in_tree():
			t += d
			queue_redraw()

	func _draw() -> void:
		var s := minf(size.x, size.y)
		if s > 4.0:
			Art.cog(self, size * 0.5 + Vector2(-0.10, 0.08) * s, s * 0.32, AMBER, t * 0.5)
			Art.cog(self, size * 0.5 + Vector2(0.27, -0.25) * s, s * 0.17, Color(AMBER, 0.65), -t * 0.94 + 0.2)

## Your own suit on a platform, or one of its arms.
class Show extends SubViewportContainer:
	var view: SubViewport
	var stage: Node3D                # made with the view, when the Shop first opens: nodes without a parent are never freed
	var cam: Camera3D
	var suit: Node3D
	var mat: ShaderMaterial
	var look: Dictionary
	var wide := false
	var key := ""
	var turn := 0.45
	var want := 0.45              # which side it shows: the back for a back part
	var t := 0.0
	var skin := "classic"

	func _init() -> void:
		stretch = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func setup(p_skin: String) -> void:
		skin = p_skin
		if view == null:
			view = SubViewport.new()
			stage = Node3D.new()
			cam = Camera3D.new()
			view.own_world_3d = true
			view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
			view.scaling_3d_scale = 0.75 if World.best_quality() == 0 else 1.0
			view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			add_child(view)
			view.add_child(cam)
			view.add_child(stage)
		for c in stage.get_children():
			c.queue_free()
		look = Look.of(4, skin)
		look.sun = ["ffd9a8" if skin != "voodoo" else "c8a0ff", 1.5, 38.0, 0.55]
		look.amb = ["5a6e88" if skin != "voodoo" else "5a3c8c", "3a2c22"]
		look.fog = ["0e1216", 0.004]
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color("0e1216")
		env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.tonemap_white = 1.9
		cam.environment = env
		cam.fov = 32.0
		cam.near = 0.05
		mat = Look.surface(Look.HULL, look, false)
		var city := Look.surface(Look.CITY, look, false, {"lamp": Color("ffb347") if skin != "voodoo" else Color("39ff88"), "dust": Color("30343a"), "snow": 0.0, "neon": 0.0})
		var m := Look.Maker.new()                  # a hall: platform, ring of light, pillars, back wall
		m.paint(Color("3a3f46"), 1.0).tube(Vector3(0, -0.20, 0), 2.6, 2.5, 0.40, 1, 24)
		m.paint(Color("ffb347") if skin != "voodoo" else Color("39ff88"), 2.0).tube(Vector3(0, -0.02, 0), 2.54, 2.54, 0.05, 1, 24, false)
		m.paint(Color("22262b"), 7.0).box(Vector3(0, -0.6, 0), Vector3(60, 0.4, 40))
		m.paint(Color("2b3038"), 7.0).box(Vector3(0, 6, -13), Vector3(60, 14, 1))
		for i in 7:
			m.paint(Color("343a42"), 1.0).box(Vector3((i - 3) * 6.5, 5, -11), Vector3(0.9, 12, 0.9))
			m.paint(Color("ffb347") if skin != "voodoo" else Color("39ff88"), 2.0).box(Vector3((i - 3) * 6.5, 7.4, -10.4), Vector3(0.14, 2.2, 0.1))
		var hall := MeshInstance3D.new()
		hall.mesh = m.mesh()
		hall.material_override = city
		stage.add_child(hall)
		drone = MeshInstance3D.new()
		drone.material_override = mat
		stage.add_child(drone)
		suit = null
		key = ""

	var drone: MeshInstance3D
	var drone_id := ""

	## build = the four parts, arms = two weapon ids, paint and trim: colours.
	func show_suit(build: Dictionary, arms: Array, col: Color, trim: Color, p_drone: String) -> void:
		var k := "%s%s%s%s%s" % [build.values(), arms, col.to_html(false), trim.to_html(false), p_drone]
		if key == k:
			return
		var turned: float = suit.rotation.y if suit != null else PI + 0.35
		key = k
		if suit != null:
			suit.queue_free()
		suit = Robot.new()
		stage.add_child(suit)
		suit.setup_suit(build, arms, look, false, col, trim)
		suit.rotation.y = turned
		suit.j.arm_r.rotation.x = 0.10
		suit.j.arm_l.rotation.x = -0.12
		if build.legs == "hover":
			suit.position.y = 0.25
		drone_id = p_drone
		drone.mesh = Parts.drone(p_drone if p_drone != "decoy" else "scout", col)

	## Where a point of the mech is on the screen.
	func at(p: Vector3) -> Vector2:
		if suit == null or cam == null or cam.position.length() < 1.0:
			return size * 0.3
		var q: Vector3 = p.rotated(Vector3.UP, suit.rotation.y)
		return cam.unproject_position(q) * size / Vector2(view.size)

	func _process(dt: float) -> void:
		if view == null or not is_visible_in_tree():
			return
		t += dt
		var asp := size.x / maxf(size.y, 1.0)
		var tall := 6.6
		var mid := Vector3(0, 2.75, 0)
		if suit != null:
			turn = lerp_angle(turn, want, minf(1.0, dt * 3.0))
			suit.rotation.y = PI + turn + sin(t * 0.35) * 0.22
			suit.j.hips.position.y = suit.hip + 0.02 * sin(t * 1.6)
			suit.j.head.rotation.y = 0.25 * sin(t * 0.8)
			var o := Vector3(-2.1, 4.3 + 0.12 * sin(t * 1.7), 0.2).rotated(Vector3.UP, suit.rotation.y)
			drone.position = o
			drone.rotation.y = suit.rotation.y + PI * 0.0
		if not wide:
			tall *= 2.1
		elif asp * 0.55 < 0.8:
			tall *= 0.8 / (asp * 0.55)
		var d := tall * 0.5 / tan(deg_to_rad(cam.fov * 0.5))
		cam.position = mid + Vector3(0, 0.30, d)
		cam.look_at(mid)
		var hh := tan(deg_to_rad(cam.fov * 0.5)) * d
		cam.h_offset = hh * asp * 0.42 if wide else 0.0
		cam.v_offset = 0.0 if wide else -hh * 0.40

## Thin lines from the words to the places on the mech.
class Lines extends Control:
	var menu

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_dt: float) -> void:
		if is_visible_in_tree():
			queue_redraw()

	func _draw() -> void:
		for i in PLACES.size():
			var b: Button = menu.place_btns[i]
			var on: bool = i == menu.slot
			var a := Vector2(b.position.x + (b.size.x + 4.0 if PLACES[i][2] == 0 else -4.0), b.position.y + b.size.y * 0.5)
			var to: Vector2 = menu.show.at(PLACES[i][4])
			var c := Color(AMBER, 0.95) if on else Color(BONE, 0.28)
			var bend := Vector2(lerpf(a.x, to.x, 0.35), a.y)
			draw_line(a, bend, c, 2.6 if on else 1.4)
			draw_line(bend, to, c, 2.6 if on else 1.4)
			draw_rect(Rect2(to - Vector2.ONE * (5.0 if on else 2.6), Vector2.ONE * (10.0 if on else 5.2)), c)

## Words on the left, bars or marks on the right.
class Marks extends Control:
	var rows: Array = []         # [word, n, of, colour] or [word, 0..1, 0, colour, now 0..1]

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func put(p_rows: Array) -> void:
		rows = p_rows
		queue_redraw()

	func _draw() -> void:
		if rows.is_empty():
			return
		var f := get_theme_default_font()
		var h := minf(size.y / rows.size(), 38.0)
		var fs := int(h * 0.62)
		for r in rows:
			while fs > 12 and f.get_string_size(r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > size.x * 0.42:
				fs -= 1
		for i in rows.size():
			var r: Array = rows[i]
			var y := h * i
			draw_string_outline(f, Vector2(0, y + h * 0.74), r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 7, Color(0, 0, 0, 0.85))
			draw_string(f, Vector2(0, y + h * 0.74), r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, BONE)
			if r[1] is String:                     # words on both sides
				var q := fs
				while q > 12 and f.get_string_size(r[1], HORIZONTAL_ALIGNMENT_LEFT, -1, q).x > size.x * 0.54:
					q -= 1
				draw_string_outline(f, Vector2(size.x * 0.46, y + h * 0.74), r[1], HORIZONTAL_ALIGNMENT_LEFT, -1, q, 7, Color(0, 0, 0, 0.85))
				draw_string(f, Vector2(size.x * 0.46, y + h * 0.74), r[1], HORIZONTAL_ALIGNMENT_LEFT, -1, q, r[2] if r.size() > 2 else AMBER)
				continue
			var x := size.x * 0.46
			var w := size.x - x
			var n := int(r[2]) if int(r[2]) > 0 else 12
			var gap := 4.0
			var one := (w - gap * (n - 1)) / n
			for k in n:
				var on: float = (1.0 if k < int(r[1]) else 0.0) if int(r[2]) > 0 else clampf(float(r[1]) * n - k, 0.0, 1.0)
				var a := Vector2(x + k * (one + gap), y + h * 0.52)
				draw_line(a, a + Vector2(one, 0), Color(1, 1, 1, 0.16), h * 0.30)
				if on > 0.0:
					draw_line(a, a + Vector2(one * on, 0), r[3], h * 0.30)
			if r.size() > 4:                       # what you carry now
				var q := x + w * clampf(r[4], 0.0, 1.0)
				draw_line(Vector2(q, y + h * 0.24), Vector2(q, y + h * 0.80), Color.WHITE, 3.0)

## The way through the missions: five big nodes, the fifth a boss; the pages as dots below, three to a place.
class Path extends Control:
	signal picked(i: int)
	var at := 0
	var g
	var t := 0.0

	func _process(d: float) -> void:
		if is_visible_in_tree():
			t += d
			queue_redraw()

	func _node(i: int) -> Vector2:
		var k := i % PAGE
		return Vector2(size.x * (0.10 + 0.20 * k), size.y * [0.62, 0.34, 0.60, 0.30, 0.50][k])

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and e.device != InputEvent.DEVICE_ID_EMULATION or e is InputEventScreenTouch and e.pressed:
			for k in PAGE:
				var i := at / PAGE * PAGE + k
				if _node(i).distance_to(e.position) < size.y * 0.17 and i < Data.MISSIONS.size():
					picked.emit(i)
					accept_event()

	func _draw() -> void:
		if g == null or size.x < 50.0:
			return
		var f := get_theme_default_font()
		var z := at / PAGE
		var open: int = g.progress.open_missions()
		var r := size.y * 0.082
		for k in PAGE - 1:
			var a := _node(z * PAGE + k)
			var b := _node(z * PAGE + k + 1)
			var on := z * PAGE + k + 1 < open
			var d := (b - a).normalized()
			var l := a.distance_to(b) - r * 2.6
			var n := int(l / (r * 0.42))
			for q in n:
				var p := a + d * (r * 1.3 + l * (q + 0.5) / n)
				draw_line(p - d * r * 0.10, p + d * r * 0.10, Color(AMBER, 0.95) if on else Color(BONE, 0.30), r * 0.13)
		for k in PAGE:
			var i := z * PAGE + k
			var o := _node(i)
			var boss: bool = Data.is_boss(i)
			var rr := r * (1.28 if boss else 1.0)
			var shut := i >= open
			if i == at:
				Art.cog(self, o, rr * 1.42, AMBER, t * 0.4)
			draw_circle(o, rr * 1.08, Color(DARK, 0.9))
			draw_circle(o, rr * 0.94, Color("39322a") if not shut else Color("1c2024"))
			if shut:                                    # a padlock
				var c := Color(BONE, 0.55)
				draw_rect(Rect2(o + Vector2(-0.30, -0.06) * rr, Vector2(0.60, 0.44) * rr), c)
				draw_arc(o + Vector2(0, -0.08) * rr, rr * 0.20, PI, TAU, 12, c, rr * 0.10)
			elif boss:                                  # a robot's face
				draw_colored_polygon(PackedVector2Array([o + Vector2(-0.44, -0.40) * rr, o + Vector2(0.44, -0.40) * rr, o + Vector2(0.52, 0.10) * rr, o + Vector2(0.26, 0.52) * rr, o + Vector2(-0.26, 0.52) * rr, o + Vector2(-0.52, 0.10) * rr]), Color(BONE, 0.9))
				for s in [-1, 1]:
					draw_line(o + Vector2(s * 0.34, -0.10) * rr, o + Vector2(s * 0.12, 0.04) * rr, RED, rr * 0.16)
				for q in 3:
					draw_line(o + Vector2(-0.12 + q * 0.12, 0.24) * rr, o + Vector2(-0.12 + q * 0.12, 0.42) * rr, DARK, rr * 0.05)
			else:
				var s := str(i + 1)
				var fs := int(rr * 0.98)
				draw_string(f, o + Vector2(-rr, fs * 0.36), s, HORIZONTAL_ALIGNMENT_CENTER, rr * 2.0, fs, BONE)
			if not shut:
				var n: int = g.progress.stars(i)
				for q in 3:
					Art.star(self, o + Vector2((q - 1) * r * 0.66, rr * 1.42 + (r * 0.42 if i == at else 0.0) - absf(q - 1) * r * 0.10), r * 0.32, AMBER if q < n else Color(BONE, 0.28))
		for q in Data.MISSIONS.size() / PAGE:
			var per := Data.PER_PLACE / PAGE
			var p := Vector2(size.x * 0.5 + (q - (Data.MISSIONS.size() / PAGE - 1) * 0.5) * 20.0 + (q / per - 2) * 12.0, size.y * 0.93)
			draw_circle(p, 7.5 if q == z else 4.5, AMBER if q == z else Color(BONE, 0.55 if q * PAGE < open else 0.22))

class Menu extends Base:
	var show: Show
	var back: Back
	var lettering: Word
	var play_btn: Button
	var play_sub: Label
	var shop_btn: Button
	var survival_btn: Button
	var story_btn: Button
	var online_btn: Button
	var join_btn: Button
	var even_btns: Array = []
	var icons: HBoxContainer
	var name_lbl := {}
	var sub_lbl := {}
	var steps := {}
	var starts := {}
	var path: Path
	var levels := {}             # screen -> three words
	var stars_lbl: Label
	var purse: Label
	var marks: Marks
	var tab_btns: Array = []
	var tab := 0
	var at := [0, 0, 0, 0]
	var place_btns: Array = []
	var slot := 0                 # which place of the mech
	var pick := {}                # place -> which one you are looking at
	var hang_btn: Button          # from the Campaign screen
	var more_btn: Button          # to the Upgrades
	var lines: Lines
	var hang_marks: Marks
	var hang_purse: Label
	var hang_cancel: Button
	var cancel_btn: Button
	var confirm := ""
	var mission := 0
	var place := 0
	var net_place := 0

	func accent() -> Color:
		return AMBER

	func thread_art() -> Control:
		return Cog.new()

	func build_screens() -> void:
		back = Back.new()
		back.name = "Hero"
		add_child(back)
		back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		show = Show.new()
		add_child(show)
		show.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		show.visible = false
		var shade := Shade.new()
		shade.menu = self
		shade.name = "Shade"
		add_child(shade)
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		lettering = Word.new()
		lettering.name = "Title"
		add_child(lettering)
		lettering.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

		var land := add_screen("landing", "landing", back, false)
		corner(land, "←", kit._on_hub_pressed)
		play_btn = go_button("PLAY", _on_play, 112)
		play_btn.name = "Play"
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:      # room for the mission's name under the word
			play_btn.get_theme_stylebox(st).content_margin_bottom = 30
		play_btn.draw.connect(_dressed.bind(play_btn), CONNECT_DEFERRED)
		land.add_child(play_btn)
		play_sub = kit.label("", 22, INK, false, true)
		play_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		play_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		play_sub.clip_text = true
		play_btn.add_child(play_sub)
		play_sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		play_sub.offset_top = -38
		play_sub.offset_bottom = -8
		online_btn = _word(kit.tr("Online").to_upper(), kit.go_screen.bind("online"), "primary")
		online_btn.visible = g.has_online()
		land.add_child(online_btn)
		shop_btn = _word(kit.tr("Hangar").to_upper(), kit.go_screen.bind("hangar"), "primary")
		shop_btn.draw.connect(_draw_dot)
		land.add_child(shop_btn)
		icons = HBoxContainer.new()
		icons.name = "Icons"
		icons.alignment = BoxContainer.ALIGNMENT_CENTER
		icons.add_theme_constant_override("separation", 6)
		icons.add_child(icon("🏆", kit.go_screen.bind("records")))
		icons.add_child(icon("⚙", kit.go_screen.bind("options")))
		land.add_child(icons)

		var camp := _stepper("campaign", kit.tr("Campaign").to_upper(), _step_mission, "START", _start)
		path = Path.new()
		path.g = g
		path.picked.connect(_pick_mission)
		camp.add_child(path)
		camp.move_child(path, 0)
		_levels(camp, "campaign")
		survival_btn = _word(kit.tr("Survival"), kit.go_screen.bind("survival"), "primary")
		survival_btn.name = "Survival"
		camp.add_child(survival_btn)
		story_btn = _word(kit.tr("Story"), Callable(g, "read_story"), "primary")
		story_btn.name = "Story"
		camp.add_child(story_btn)
		hang_btn = _word(kit.tr("Hangar"), kit.go_screen.bind("hangar"), "primary")
		hang_btn.name = "Hangar"
		camp.add_child(hang_btn)
		stars_lbl = _corner_words(camp)

		var han := _stepper("hangar", kit.tr("Hangar").to_upper(), _step_part, "BUY", _part_action)
		lines = Lines.new()
		lines.menu = self
		var round_ := Control.new()                      # the words round the mech come in together, not one by one
		round_.mouse_filter = Control.MOUSE_FILTER_IGNORE
		han.add_child(round_)
		han.move_child(round_, 0)
		round_.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		round_.add_child(lines)
		lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for i in PLACES.size():
			var b := _word(kit.tr(PLACES[i][1]), _pick_place.bind(i), "choice")
			b.alignment = HORIZONTAL_ALIGNMENT_RIGHT if PLACES[i][2] == 0 else HORIZONTAL_ALIGNMENT_LEFT
			b.add_theme_constant_override("outline_size", 8)
			b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
			round_.add_child(b)
			place_btns.append(b)
		hang_marks = Marks.new()
		han.add_child(hang_marks)
		hang_cancel = _word(kit.tr("Cancel"), _cancel, "choice")
		hang_cancel.name = "Cancel"
		hang_cancel.visible = false
		han.add_child(hang_cancel)
		hang_purse = _corner_words(han)
		more_btn = _word(kit.tr("Upgrades"), kit.go_screen.bind("shop"), "primary")
		more_btn.name = "Upgrades"
		more_btn.draw.connect(_draw_more)
		han.add_child(more_btn)

		var gar := _stepper("shop", kit.tr("Upgrades").to_upper(), _step_shop, "BUY", _shop_action)
		for i in TABS.size():
			var b := _word(kit.tr(TABS[i]), _pick_tab.bind(i), "choice")
			gar.add_child(b)
			tab_btns.append(b)
		marks = Marks.new()
		gar.add_child(marks)
		cancel_btn = _word(kit.tr("Cancel"), _cancel, "choice")
		cancel_btn.name = "Cancel"
		cancel_btn.visible = false
		gar.add_child(cancel_btn)
		purse = _corner_words(gar)

		var sur := _stepper("survival", kit.tr("Survival").to_upper(), _step_place, "START", _start_survival)
		_levels(sur, "survival")

		var on := _stepper("online", kit.tr("Online battle").to_upper(), _step_net, "HOST", _host)
		for i in 2:
			var b := _word(kit.tr(["Equal mechs", "Own upgrades"][i]), _pick_even.bind(i == 0), "choice")
			on.add_child(b)
			even_btns.append(b)
		join_btn = _word(kit.tr("JOIN WITH A CODE"), Callable(g, "online_join"), "primary")
		join_btn.name = "Join"
		on.add_child(join_btn)
		net_place = int(g.prefs.net_zone)

	func _corner_words(s: Control) -> Label:
		var c: Label = kit.label("", 32, AMBER, false, true)
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		c.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		c.add_theme_constant_override("outline_size", 10)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		s.add_child(c)
		return c

	func _levels(s: Control, id: String) -> void:
		levels[id] = []
		for i in 3:
			var b := _word(kit.tr(Data.LEVELS[i]), _pick_level.bind(i), "choice")
			s.add_child(b)
			levels[id].append(b)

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
		starts[id].draw.connect(_dressed.bind(starts[id]), CONNECT_DEFERRED)
		starts[id].get_theme_stylebox("disabled").shadow_size = 0      # no glow on what cannot be pressed
		starts[id].clip_text = true                    # never wider than its column: the words shrink instead
		s.add_child(starts[id])
		return s

	func _on_play() -> void:
		if g.saved_fight() != null:
			kit._on_resume()
		else:
			kit.go_screen("campaign")

	# ---------- campaign, survival ----------

	func _pick_mission(i: int) -> void:
		mission = i
		g._sfx("tap")
		_refresh()

	func _step_mission(d: int) -> void:
		mission = posmod(mission + d, Data.MISSIONS.size())
		_refresh()

	func _start() -> void:
		if mission < g.progress.open_missions():
			kit.play_now(Callable(g, "start_mission").bind(mission))

	func _step_place(d: int) -> void:
		place = posmod(place + d, Data.ZONES.size())
		_refresh()

	func _start_survival() -> void:
		if place < g.progress.open_zones():
			kit.play_now(Callable(g, "start_survival").bind(place))

	func _pick_level(i: int) -> void:
		g.progress.data.level = i
		g.save_progress()
		_refresh()

	# ---------- online ----------

	func _step_net(d: int) -> void:
		net_place = posmod(net_place + d, Data.ZONES.size())
		_refresh()

	func _pick_even(on: bool) -> void:
		g.prefs.equal = on
		g.save_prefs()
		_refresh()

	func _host() -> void:
		g.online_host(net_place, bool(g.prefs.equal))

	# ---------- the Hangar ----------

	## What fits at a place, what you have first where it matters.
	func _fits(i: int) -> Array:
		match str(PLACES[i][0]):
			"arm_r":
				return Data.arm("r")
			"arm_l":
				return Data.arm("l")
			"drone":
				return Data.DRONES
			"paint", "trim":
				return Data.PAINTS
		return Data.frames(PLACES[i][0])

	## What the mech wears there now.
	func _worn(i: int) -> String:
		var d: Dictionary = g.progress.data
		var id: String = PLACES[i][0]
		if id == "trim" and str(d.trim) == "":
			return str(d.paint)
		return str(d[id]) if d.has(id) else str(d.build[id])

	func _kind(i: int) -> String:
		return {"arm_r": "w", "arm_l": "w", "drone": "d", "paint": "p", "trim": "p"}.get(PLACES[i][0], "f")

	## Everything as it is worn; the place you are at shows what you are looking at.
	func _open_hangar() -> void:
		for i in PLACES.size():
			var l := _fits(i)
			pick[i] = 0
			for k in l.size():
				if l[k].id == _worn(i):
					pick[i] = k

	func _pick_place(i: int) -> void:
		_open_hangar()
		slot = i
		confirm = ""
		show.want = {"back": 2.6, "arm_l": -0.75, "arm_r": 0.75}.get(PLACES[i][0], 0.45)
		_refresh()

	func _step_part(d: int) -> void:
		pick[slot] = posmod(int(pick.get(slot, 0)) + d, _fits(slot).size())
		confirm = ""
		g._sfx("tap")
		_refresh()

	func _part_action() -> void:
		var p = g.progress
		var d: Dictionary = _fits(slot)[pick[slot]]
		var kind := _kind(slot)
		if p.has(kind, d.id):
			_wear(d.id)
			g.SoundLib.play(g, "rpg/metal_latch", -4.0)
		elif confirm != kind + ":" + d.id:
			if p.cost(kind, d.id) > 0 and p.xp() >= p.cost(kind, d.id):
				confirm = kind + ":" + d.id
				g._sfx("tap")
		else:
			confirm = ""
			var was: Dictionary = p.data.duplicate(true)
			if p.buy(kind, d.id):
				for k in ["arm_r", "arm_l", "paint"]:       # buying puts it where you are looking, nowhere else
					p.data[k] = was[k]
				_wear(d.id)
				g.SoundLib.play(g, "rpg/handle_coins")
		_refresh()

	func _wear(id: String) -> void:
		var place_: String = PLACES[slot][0]
		var p = g.progress
		match place_:
			"arm_r", "arm_l":
				p.wear("w", id, place_.right(1))
			"trim":
				p.wear("t", id)
			_:
				p.wear(_kind(slot), id)
		g.save_progress()

	func _show_hangar() -> void:
		var p = g.progress
		if show.view == null or show.skin != g._current_skin():
			show.setup(g._current_skin())
		if pick.is_empty():
			_open_hangar()
		hang_purse.text = kit.tr("%d XP") % p.xp()
		fit(hang_purse, 32, 290.0)
		for i in PLACES.size():
			place_btns[i].add_theme_color_override("font_color", AMBER if i == slot else Color(BONE, 0.85))
		hang_cancel.visible = confirm != ""
		var d: Dictionary = _fits(slot)[pick[slot]]
		var kind := _kind(slot)
		# the mech with this on it
		var build: Dictionary = p.data.build.duplicate()
		var arms := [str(p.data.arm_r), str(p.data.arm_l)]
		var col: Dictionary = Data.paint(str(p.data.paint))
		var edge := Color(Data.paint(str(p.data.trim)).col) if str(p.data.trim) != "" else Color(col.trim)
		var fly := str(p.data.drone)
		match str(PLACES[slot][0]):
			"arm_r":
				arms[0] = d.id
			"arm_l":
				arms[1] = d.id
			"drone":
				fly = d.id
			"paint":
				col = d
				if str(p.data.trim) == "":
					edge = Color(d.trim)
			"trim":
				edge = Color(d.col)
			_:
				build[PLACES[slot][0]] = d.id
		show.show_suit(build, arms, Color(col.col), edge, fly)
		name_lbl.hangar.text = kit.tr(d.name)
		var shut: bool = d.has("feat") and not g.Progress.feat_done(p.data, d.feat) or d.has("won") and not p.has(kind, d.id)
		sub_lbl.hangar.text = kit.tr(d.what) if d.has("what") else ""
		if shut:
			sub_lbl.hangar.text = "🔒 " + (_feat_line(d.feat) if d.has("feat") else kit.tr("Win mission %d: %s") % [int(d.won) + 1, kit.tr(Data.MISSIONS[int(d.won)].name)])
		# numbers: of the arm, or of the whole mech
		var now_build: Dictionary = p.data.build
		var now_arms := [str(p.data.arm_r), str(p.data.arm_l)]
		var load_ := float(Data.frame(build.legs).load)
		var own: Dictionary = p.kit()
		load_ = Data.carries(build, own)
		var kg := Data.weight(build, arms, own)
		var heavy := [kit.tr("Weight"), kg / load_, 0, AMBER if kg <= load_ else RED, Data.weight(now_build, now_arms, own) / Data.carries(now_build, own)]
		match kind:
			"w":
				var now := Data.weapon(now_arms[0 if PLACES[slot][0] == "arm_r" else 1])
				hang_marks.put([_mark(kit.tr("Damage"), _dps(d), _dps(now), 130.0), _mark(kit.tr("Reach"), d.reach, now.reach, 260.0), _mark(kit.tr("Heat"), _hps(d), _hps(now), 30.0, RED), [kit.tr("Ammo"), str(int(d.ammo))], heavy])
			"f":
				own.build = build
				var a := Data.suit(own)
				own.build = now_build
				var b := Data.suit(own)
				hang_marks.put([_mark(kit.tr("Armor"), 100.0 + a.armor, 100.0 + b.armor, 330.0), _mark(kit.tr("Walking speed"), Data.pace(build, arms, own) * (1.0 + a.speed), Data.pace(now_build, now_arms, own) * (1.0 + b.speed), 1.5), _mark(kit.tr("Jets"), 100.0 + a.jet, 100.0 + b.jet, 240.0), heavy])
			"d":
				hang_marks.put([[kit.tr("Ready again"), kit.tr("%d s") % int(d.wait)]])
			_:
				hang_marks.put([])
		_go_button(starts.hangar, kind, d, shut, p.has(kind, d.id), _worn(slot) == d.id)

	## The kit dresses these buttons again and again, and fits their words only when the size changes: a longer word
	## ("200 XP short") gets its smaller letters here, PLAY the room for the mission's name under it.
	func _dressed(b: Button) -> void:
		var box := b.get_theme_stylebox("normal")
		if b == play_btn and box.content_margin_bottom != 34.0:
			for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
				b.get_theme_stylebox(st).content_margin_bottom = 34.0
			b.queue_redraw()
		if b.clip_text:
			kit._fit_dressed(b, box.content_margin_left + box.content_margin_right)

	## The green button: BUY n, CONFIRM n, FIT, FITTED, how far a feat is.
	func _go_button(go: Button, kind: String, d: Dictionary, shut: bool, mine: bool, on: bool) -> void:
		var c: int = g.progress.cost(kind, d.id)
		if shut:
			go.text = _feat_far(d.feat) if d.has("feat") else kit.tr("LOCKED")
			go.disabled = true
		elif mine:
			go.text = (kit.tr("Fitted") if on else kit.tr("Fit it")).to_upper()
			go.disabled = on
		elif c == 0:
			go.text = kit.tr("Full").to_upper()
			go.disabled = true
		elif g.progress.xp() < c:
			go.text = kit.tr("%d XP short") % (c - g.progress.xp())
			go.disabled = true
		else:
			go.text = kit.tr("CONFIRM  %d" if confirm != "" else "BUY  %d") % c
			go.disabled = false

	# ---------- the Upgrades ----------

	func _list() -> Array:
		return [Data.UPGRADES, Data.MODULES, Data.CHIPS, Data.FEATS][tab]

	func _pick_tab(i: int) -> void:
		tab = i
		confirm = ""
		_refresh()

	func _cancel() -> void:
		confirm = ""
		g._sfx("tap")
		_refresh()

	func _step_shop(d: int) -> void:
		at[tab] = posmod(at[tab] + d, _list().size())
		confirm = ""
		_refresh()

	func _shop_action() -> void:
		var p = g.progress
		var kind: String = KINDS[tab]
		var id: String = _list()[at[tab]].id
		if kind == "x":
			return
		if kind == "c":
			if p.toggle_chip(id):
				g.SoundLib.play(g, "rpg/metal_latch", -4.0)
				g.save_progress()
			_refresh()
			return
		if p.has(kind, id):
			p.wear(kind, id)
			g.SoundLib.play(g, "rpg/metal_latch", -4.0)
			g.save_progress()
		elif confirm != kind + ":" + id:
			if p.cost(kind, id) > 0 and p.xp() >= p.cost(kind, id):
				confirm = kind + ":" + id
				g._sfx("tap")
		else:
			confirm = ""
			if p.buy(kind, id):
				g.SoundLib.play(g, "rpg/handle_coins")
				g.save_progress()
		_refresh()

	# ---------- what each screen shows ----------

	func _refresh() -> void:
		if g == null or g.progress == null:
			return
		var id := str(kit.current_screen())
		if id == "":
			id = "landing"
		show.wide = size.x > size.y * 1.1
		show.visible = id in ["shop", "hangar"]
		back.visible = not show.visible
		back.g = g
		lettering.g = g
		lettering.visible = id == "landing" and back.owner_pic == null      # the owner's picture carries its own name
		lettering.queue_redraw()
		match id:
			"campaign":
				_show_mission()
				back.show_zone(int(Data.MISSIONS[mission].z))
			"survival":
				_show_place()
				back.show_zone(place)
			"online":
				_show_net()
				back.show_zone(net_place)
			"shop":
				_show_shop()
			"hangar":
				_show_hangar()
			_:
				back.show_zone(-1)
		get_node("Shade").queue_redraw()
		for k in levels:
			for i in 3:
				_pick_mark(levels[k][i], i == int(g.progress.data.level))
		for k in name_lbl:
			fit(name_lbl[k], 48, name_lbl[k].size.x)
			fit(starts[k], 44, starts[k].size.x - 60.0)
			fit_box(sub_lbl[k], 25)

	func _pick_mark(b: Button, on: bool) -> void:
		b.add_theme_color_override("font_color", AMBER if on else Color(1, 1, 1, 0.75))
		var box: StyleBox = kit.underline_box(AMBER).duplicate() if on and kit.has_method("underline_box") else StyleBoxEmpty.new()
		box.content_margin_left = 2
		box.content_margin_right = 2
		b.add_theme_stylebox_override("normal", box)

	## Words side by side in one size, each as wide as it needs, together w wide.
	func _row(words: Array, x: float, y: float, w: float, h: float, fs: int) -> void:
		var font: Font = words[0].get_theme_font("font")
		var need := 1e9
		var wide: Array = []
		while need > w and fs > 12:
			fs -= 1
			need = 0.0
			wide.clear()
			for b in words:
				wide.append(font.get_string_size(b.atr(b.text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 18.0)
				need += wide[-1]
		for i in words.size():
			var b: Button = words[i]
			b.clip_text = true                           # or the word at its old size keeps the button wide
			b.add_theme_font_size_override("font_size", fs)
			var ww: float = wide[i] + (w - need) / words.size()
			b.size = Vector2(ww, h)
			b.position = Vector2(x, y)
			x += ww

	## The biggest letters, up to fs, whose lines stay inside the label's place.
	func fit_box(l: Label, fs: int) -> void:
		var font := l.get_theme_font("font")
		while fs > 14 and font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_CENTER, l.size.x, fs).y + 4.0 > float(l.get_meta("high", 70.0)):
			fs -= 1
		l.add_theme_font_size_override("font_size", fs)

	func _show_mission() -> void:
		var m: Dictionary = Data.MISSIONS[mission]
		path.at = mission
		var shut: bool = mission >= g.progress.open_missions()
		name_lbl.campaign.text = kit.tr(m.name)
		sub_lbl.campaign.text = kit.tr(m.brief) if not shut else kit.tr("Win the mission before it first.")
		stars_lbl.text = "%d / %d" % [g.progress.star_total(), Data.MISSIONS.size() * 3]
		starts.campaign.text = kit.tr("START") if not shut else kit.tr("LOCKED")
		starts.campaign.disabled = shut

	func _show_place() -> void:
		var z: Dictionary = Data.ZONES[place]
		var shut: bool = place >= g.progress.open_zones()
		name_lbl.survival.text = kit.tr(z.name)
		var best := int(g.progress.data.wave)
		sub_lbl.survival.text = (kit.tr("Best wave: %d") % best if best > 0 else kit.tr("How many waves can you stand?")) if not shut else kit.tr("Win the campaign up to here first.")
		starts.survival.text = kit.tr("START") if not shut else kit.tr("LOCKED")
		starts.survival.disabled = shut

	func _show_net() -> void:
		name_lbl.online.text = kit.tr(Data.ZONES[net_place].name)
		sub_lbl.online.text = kit.tr("2 to 4 pilots, everyone against everyone. The first to take down 10 wins.")
		starts.online.text = kit.tr("HOST")
		for i in 2:
			_pick_mark(even_btns[i], (i == 0) == bool(g.prefs.equal))

	## "Shoot off 150 robot parts", and how far that is.
	func _feat_line(id: String) -> String:
		return kit.tr(Data.feat(id).what)

	func _feat_far(id: String) -> String:
		var f: Dictionary = Data.feat(id)
		return "%d / %d" % [mini(g.Progress.feat_count(g.progress.data, id), int(f.goal)), int(f.goal)]

	## Your mech as it is, or with what a feat brings.
	func _show_mine(gives: PackedStringArray = PackedStringArray(["", ""])) -> void:
		var d: Dictionary = g.progress.data
		var col := Data.paint(gives[1] if gives[0] == "p" else str(d.paint))
		var edge := Color(Data.paint(str(d.trim)).col) if str(d.trim) != "" else Color(col.trim)
		var arms := [str(d.arm_r), str(d.arm_l)]
		if gives[0] == "w":
			arms[0 if Data.weapon(gives[1]).side == "r" else 1] = gives[1]
		show.show_suit(d.build, arms, Color(col.col), edge, str(d.drone))

	func _show_feat(d: Dictionary) -> void:
		var gives: PackedStringArray = str(d.gives).split(":")
		var what := ""
		for l in [Data.WEAPONS, Data.UPGRADES, Data.MODULES, Data.PAINTS]:
			for x in l:
				if x.id == gives[1]:
					what = kit.tr(x.name)
		if gives[0] == "u":
			what += " +1"
		_show_mine(gives)
		sub_lbl.shop.text = kit.tr(d.what)
		marks.put([[kit.tr("Brings"), what], _mark(kit.tr("Progress"), g.Progress.feat_count(g.progress.data, d.id), 0.0, float(d.goal)).slice(0, 4)])
		var done: bool = g.Progress.feat_done(g.progress.data, d.id)
		starts.shop.text = kit.tr("DONE") if done else _feat_far(d.id)
		starts.shop.disabled = true

	## A chip: found in the yellow crates of the missions, the same one again makes it stronger.
	func _show_chip(d: Dictionary) -> void:
		var p = g.progress
		var n: int = p.mark(d.id)
		var on: bool = d.id in p.data.chips
		var left := []
		for i in Data.MISSIONS.size():
			if Data.chip_of(i).id == d.id and not p.has_crate(i):
				left.append(i + 1)
		sub_lbl.shop.text = kit.tr(d.what) + ("\n" + kit.tr("Next crate: mission %d") % left[0] if not left.is_empty() else "")
		marks.put([[kit.tr("Mark"), n, 5, YELLOW], [kit.tr("Chips fitted"), p.data.chips.size(), Data.CHIP_SLOTS, AMBER]])
		var go: Button = starts.shop
		if n == 0:
			go.text = kit.tr("NOT FOUND YET")
			go.disabled = true
		elif on:
			go.text = kit.tr("TAKE OUT")
			go.disabled = false
		else:
			var room: bool = p.data.chips.size() < Data.CHIP_SLOTS
			go.text = kit.tr("Fit it").to_upper() if room else kit.tr("ALL PLACES TAKEN")
			go.disabled = not room

	func _show_shop() -> void:
		var p = g.progress
		if show.view == null or show.skin != g._current_skin():
			show.setup(g._current_skin())
		purse.text = kit.tr("%d XP") % p.xp()
		fit(purse, 32, 290.0)
		for i in TABS.size():
			_pick_mark(tab_btns[i], i == tab)
		cancel_btn.visible = confirm != ""
		var d: Dictionary = _list()[at[tab]]
		var kind: String = KINDS[tab]
		name_lbl.shop.text = kit.tr(d.name)
		if tab == 3:
			_show_feat(d)
			return
		_show_mine()
		if tab == 2:
			_show_chip(d)
			return
		var shut: bool = d.has("feat") and not g.Progress.feat_done(p.data, d.feat)       # only its feat brings it
		if kind == "u":
			shut = shut and p.step_of(d.id) >= Data.STEP_PRICES.size()
		sub_lbl.shop.text = ("🔒 " + _feat_line(d.feat)) if shut else (kit.tr(d.what) if d.has("what") else "")
		marks.put(_step_rows(d) if tab == 0 else [])
		_go_button(starts.shop, kind, d, shut, tab == 1 and p.has_module(d.id), tab == 1 and str(p.data.mod) == d.id)

	## What the next step does to the suit you have: 120 → 140, green where it gets better.
	func _step_rows(d: Dictionary) -> Array:
		var p = g.progress
		var most := Data.STEP_PRICES.size() + (1 if d.has("feat") else 0)
		var rows := [[kit.tr("Level"), p.steps(d.id), most, AMBER]]
		var arms := [str(p.data.arm_r), str(p.data.arm_l)]
		var a: Dictionary = p.kit()
		var b: Dictionary = a.duplicate(true)
		var more: bool = p.cost("u", d.id) > 0
		b[d.id] = int(a[d.id]) + (1 if more else 0)
		var x := Data.suit(a)
		var y := Data.suit(b)
		var words := {"armor": ["Armor", 100.0, 1.0, ""], "shield": ["Shield", 50.0, 1.0, ""], "jet": ["Jet fuel", 100.0, 1.0, ""], "force": ["Damage", 1.0, 100.0, "%"], "ammo": ["Ammo", 1.0, 100.0, "%"], "cool": ["Cooling", 1.0, 100.0, "%"], "limb": ["Damage to parts", 1.0, 100.0, "%"]}
		for k in d.gives:
			if words.has(k):
				var w: Array = words[k]
				rows.append(_from_to(kit.tr(w[0]), (w[1] + x[k]) * w[2], (w[1] + y[k]) * w[2], w[3], GREEN))
		var fast := [Data.pace(a.build, arms, a) * (1.0 + x.speed) * 100.0, Data.pace(b.build, arms, b) * (1.0 + y.speed) * 100.0]
		rows.append(_from_to(kit.tr("Walking speed"), fast[0], fast[1], "%", GREEN))
		if d.gives.has("load"):
			rows.append(_from_to(kit.tr("Carries"), Data.carries(a.build, a), Data.carries(b.build, b), "", GREEN))
		else:
			rows.append(_from_to(kit.tr("Weight"), Data.weight(a.build, arms, a), Data.weight(b.build, arms, b), " / %d" % int(Data.carries(b.build, b)), BONE))
		return rows

	func _from_to(word: String, a: float, b: float, unit: String, up: Color) -> Array:
		var x := int(round(a))
		var y := int(round(b))
		return [word, "%d%s" % [x, unit], BONE] if x == y else [word, "%d → %d%s" % [x, y, unit], up if y > x else BONE]

	static func _dps(w: Dictionary) -> float:
		return w.dmg if w.gap == 0.0 else w.dmg * w.n / w.gap

	static func _hps(w: Dictionary) -> float:
		return w.heat if w.gap == 0.0 else w.heat / w.gap

	static func _mark(word: String, v: float, now: float, full: float, col: Color = AMBER) -> Array:
		return [word, v / full, 0, col, now / full]

	func refresh() -> void:
		if g == null or g.progress == null:
			return
		var resume: bool = g.saved_fight() != null
		play_btn.text = kit.tr("RESUME") if resume else kit.tr("PLAY")
		play_sub.text = str(kit.cfg["resume_text" if resume else "play_sub"].call())
		shop_btn.queue_redraw()
		_refresh()

	## The same dot on UPGRADES, when a step or a module is within reach.
	func _draw_more() -> void:
		if g == null or g.progress == null:
			return
		var p = g.progress
		var can := false
		for u in Data.UPGRADES:
			can = can or p.cost("u", u.id) > 0 and p.xp() >= p.cost("u", u.id)
		if can:
			more_btn.draw_circle(Vector2(more_btn.size.x - 8.0, 20.0), 6.5, AMBER)

	## A dot at the corner of the word SHOP: something there is within your XP.
	func _draw_dot() -> void:
		if g == null or g.progress == null or not g.progress.can_afford_any():
			return
		var fs := shop_btn.get_theme_font_size("font_size")
		var w: float = shop_btn.get_theme_font("font").get_string_size(shop_btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var p := Vector2(shop_btn.size.x * 0.5 + w * 0.5 + 11.0, shop_btn.size.y * 0.5 - fs * 0.38)
		shop_btn.draw_circle(p, 9.0, Color(0, 0, 0, 0.7))
		shop_btn.draw_circle(p, 6.5, AMBER)

	func on_screen(id: String) -> void:
		super(id)
		confirm = ""
		if id == "landing":
			refresh()
		elif id == "campaign":
			mission = g.progress.next_mission()
		elif id == "survival":
			place = g.progress.open_zones() - 1
		elif id == "hangar":
			_open_hangar()
			_pick_place(slot)
		elif id == "shop":
			show.want = 0.45
			for i in Data.MODULES.size():
				if Data.MODULES[i].id == str(g.progress.data.mod):
					at[1] = i
			for i in range(Data.FEATS.size() - 1, -1, -1):      # the first feat still to do
				if not g.Progress.feat_done(g.progress.data, Data.FEATS[i].id):
					at[3] = i
		_refresh()

	func reskin() -> void:
		_refresh()

	func layout_extra(s: Vector2) -> void:
		var wide := s.x > s.y * 1.1
		var cw := minf(s.x * 0.38, 540.0) if wide else minf(s.x - 72.0, 620.0)
		var x := s.x * 0.965 - cw if wide else (s.x - cw) / 2.0
		var lw := minf(s.x * 0.42, 580.0) if wide else minf(s.x - 60.0, 620.0)
		var lx := s.x * 0.965 - lw if wide else (s.x - lw) / 2.0
		var row := s.y - 100.0 if wide else s.y - 236.0
		var tap := maxf(70.0, s.y * 0.1367) if wide else 72.0      # 48 dp high on a phone held sideways, whatever the text size
		play_btn.custom_minimum_size.y = 100.0
		play_btn.size = Vector2(lw, 100)
		play_btn.position = Vector2(lx, row - 108.0)
		var iw := 180.0
		var rw := minf(s.x * 0.60, 760.0) if wide else lw    # the row under PLAY may reach further left than PLAY
		var wa := online_btn.get_theme_font("font").get_string_size(online_btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x + 44.0
		var wb := shop_btn.get_theme_font("font").get_string_size(shop_btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x + 54.0
		var k := minf(1.0, (rw - (iw if wide else 0.0)) / (wa + wb))
		var right := lx + lw - (iw if wide else (lw - (wa + wb) * k) * 0.5)
		for b in [[online_btn, wa * k, right - (wa + wb) * k], [shop_btn, wb * k, right - wb * k]]:
			b[0].size = Vector2(b[1], maxf(88.0, tap))
			b[0].position = Vector2(b[2], row)
			b[0].add_theme_font_size_override("font_size", int(38.0 * k))
		icons.size = Vector2(iw, 88)
		icons.position = Vector2(lx + lw - iw, row) if wide else Vector2((s.x - iw) / 2.0, row + 100.0)
		for id in screens:
			var th: Control = screens[id].get_node_or_null("Thread")
			var kw: Control = screens[id].get_node_or_null("Keyword")
			if kw != null and id != "landing":
				kw.position.x = 128.0
				kw.size.x = s.x - 128.0 - (250.0 if id == "campaign" else (x * -1.0 + s.x if id in ["shop", "hangar"] and wide else 128.0))
				fit(kw, 64, kw.size.x - (190.0 if wide else 0.0))      # the cogs stand on its left, clear of the back arrow
				if th != null:
					th.size = Vector2(72, 72)
					var word: float = kw.get_theme_font("font").get_string_size(kw.text, HORIZONTAL_ALIGNMENT_LEFT, -1, kw.get_theme_font_size("font_size")).x
					th.position = Vector2(kw.position.x + (kw.size.x - word) * 0.5 - 92.0, 44.0)
					th.visible = wide
		var bottom := s.y - 34.0
		var low := wide and s.y < 640.0              # a short screen (text size 1.4): everything a little tighter
		var gh := 84.0 if low else 100.0
		for id in starts:
			var st: Control = starts[id]
			st.size = Vector2(cw, gh)
			st.position = Vector2(x, bottom - gh - (tap - 6.0 if id == "online" else 0.0))      # the word JOIN stands under HOST
			var top := s.y * 0.30 if wide else bottom - gh - 260.0
			if id in ["shop", "hangar"]:
				top = (s.y * (0.24 if low else 0.27) if wide else bottom - gh - 280.0)
			if id == "online" and (low or not wide):      # one row more than the others
				top = 120.0 if wide else top - 84.0
			name_lbl[id].position = Vector2(x, top)
			name_lbl[id].size = Vector2(cw, 60)
			sub_lbl[id].position = Vector2(x, top + 62.0)
			sub_lbl[id].size = Vector2(cw, 100)
			sub_lbl[id].set_meta("high", 62.0 if id in ["shop", "hangar"] else (st.position.y - tap - 12.0 - top - 62.0))
			for i in 2:
				var a: Control = steps[id][i]
				a.size = Vector2(110, 110)
				a.position = Vector2(s.x * 0.02 if i == 0 else (x - 122.0 if wide else s.x - 122.0), s.y * 0.44 if wide else s.y * 0.30)
				if id in ["shop", "hangar"] and wide:   # on both sides of the name
					a.size = Vector2(tap, tap)
					a.position = Vector2(x - 16.0 if i == 0 else x + cw + 16.0 - tap, top + 30.0 - tap * 0.5)
					name_lbl[id].position.x = x + tap - 14.0
					name_lbl[id].size.x = cw - (tap - 14.0) * 2.0
				if id == "campaign":                    # below the path, so they never lie on a node
					a.position.y = s.y - 126.0 if wide else s.y * 0.47
		for id in levels:
			for i in 3:
				var b: Button = levels[id][i]
				b.size = Vector2(cw / 3.0, tap)
				b.position = Vector2(x + cw / 3.0 * i, starts[id].position.y - tap - 6.0)
				fit(b, 30, cw / 3.0 - 16.0)
		_row(even_btns, x, starts.online.position.y - tap - 6.0, cw, tap, 31)
		join_btn.size = Vector2(cw, tap)
		join_btn.position = Vector2(x, starts.online.position.y + gh + 2.0)
		fit(join_btn, 34, cw - 20.0)
		var arrow: Control = steps.campaign[0]
		var gap_w: float = steps.campaign[1].position.x - arrow.position.x - 110.0
		_row([story_btn, survival_btn, hang_btn], arrow.position.x + 110.0, arrow.position.y + 55.0 - tap * 0.5, gap_w, tap, 34)
		path.position = Vector2(s.x * 0.01, s.y * 0.17) if wide else Vector2(8.0, s.y * 0.13)
		path.size = Vector2(x - s.x * 0.03, s.y * 0.68) if wide else Vector2(s.x - 16.0, s.y * 0.34)
		stars_lbl.size = Vector2(290, 44)
		stars_lbl.position = Vector2(s.x - 290.0 - 30.0, 58.0)
		purse.size = Vector2(290, 44)                 # your XP: low on the left, away from the six words
		purse.position = Vector2(36.0, s.y - 72.0) if wide else Vector2((s.x - 290.0) / 2.0, name_lbl.shop.position.y - 62.0)
		purse.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if wide else HORIZONTAL_ALIGNMENT_CENTER
		_row(tab_btns, x, name_lbl.shop.position.y + 28.0 - tap * 1.5 if wide else 124.0, cw, tap, 29)
		for q in [[marks, sub_lbl.shop, starts.shop, cancel_btn], [hang_marks, sub_lbl.hangar, starts.hangar, hang_cancel]]:
			q[0].position = Vector2(x, q[1].position.y + (62.0 if low else 74.0))
			q[0].size = Vector2(cw, maxf(30.0, q[2].position.y - q[0].position.y - 14.0))
			q[3].size = Vector2(150, 72)
			q[3].position = Vector2(x + cw - 150.0, q[2].position.y - 70.0) if not wide else Vector2(x - 170.0, q[2].position.y + 14.0)
			fit(q[3], 30, 140.0)
		hang_purse.size = purse.size
		hang_purse.position = Vector2(s.x - 290.0 - 36.0, 56.0) if wide else purse.position
		more_btn.size = Vector2(230, tap)
		more_btn.position = Vector2(30.0, s.y - tap - 10.0) if wide else Vector2((s.x - 230.0) * 0.5, 120.0)
		fit(more_btn, 34, 220.0)
		var pw := s.x * 0.125 if wide else s.x * 0.24        # the words round the mech
		var back: Control = screens.hangar.get_node_or_null("Corner")
		var from := maxf(s.y * 0.32, (back.position.y + back.size.y if back != null else 0.0) + tap * 0.5 + 1.0)      # the left words start under the back arrow
		var till := minf(maxf(s.y * 0.74, from + tap * 3.0 + 3.0), more_btn.position.y - tap * 0.5 - 1.0)                                           # and end above Upgrades
		var nth := 0
		for i in PLACES.size():
			var b: Button = place_btns[i]
			b.size = Vector2(pw, tap)
			b.clip_text = true
			fit(b, 28, pw - 6.0)
			b.position = Vector2((s.x * 0.016 if PLACES[i][2] == 0 else (x - 14.0 - pw if wide else s.x * 0.984 - pw)), s.y * float(PLACES[i][3]) * (1.0 if wide else 0.62) - tap * 0.5)
			if wide and PLACES[i][2] == 0:
				b.position.y = lerpf(from, till, nth / 3.0) - tap * 0.5
				nth += 1
		if g != null:
			_refresh()

const LANDING_ART := "res://games/techwars/landing_bg.jpg"   # the owner's picture (2026-12-30), its name painted in

## Behind everything: the picture of the game with its name on it, or the place you are looking at.
class Back extends Control:
	var owner_pic: Texture2D = load(LANDING_ART) if ResourceLoader.exists(LANDING_ART) else null
	var g
	var zone := -2
	var pic: Texture2D
	var old: Texture2D
	var k := 1.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	var skull := false

	func show_zone(z: int) -> void:
		var night: bool = g != null and g._current_skin() == "voodoo"
		if z == zone and night == skull:
			return
		skull = night
		old = pic
		k = 0.0
		zone = z
		var p := "res://games/techwars/zone%d.webp" % z if z >= 0 else "res://games/techwars/landing%s.webp" % ("_skull" if skull else "")
		pic = load(p) if ResourceLoader.exists(p) else null
		if z < 0 and owner_pic != null:      # the same in both looks
			pic = owner_pic
		queue_redraw()

	func _process(dt: float) -> void:
		if k < 1.0 and is_visible_in_tree():
			k = minf(1.0, k + dt * 3.5)
			queue_redraw()

	## The owner's picture: whole, never cropped (STANDARDS §9.1); on a longer screen its own edges, mirrored and going dark,
	## carry it to the sides.
	func _whole(a: float) -> void:
		var ts := owner_pic.get_size()
		var q := minf(size.x / ts.x, size.y / ts.y)
		var r := Rect2(Vector2((size.x - ts.x * q) / 2.0, 0.0 if size.x > size.y * 1.1 else 112.0), ts * q)
		var side := r.position.x
		var c := Color(1, 1, 1, a)
		if side > 1.0:
			var sw := side / q
			draw_texture_rect_region(owner_pic, Rect2(0, 0, side, r.size.y), Rect2(0, 0, -sw, ts.y), c)
			draw_texture_rect_region(owner_pic, Rect2(r.end.x, 0, side, r.size.y), Rect2(ts.x - sw, 0, -sw, ts.y), c)
			for i in 2:      # clear where it meets the picture, nearly dark a little further out
				var u0: float = [0.0, 0.45][i] * side
				var u1: float = [0.45, 1.0][i] * side
				var c0 := Color(DARK, [0.0, 0.82][i] * a)
				var c1 := Color(DARK, [0.82, 1.0][i] * a)
				for x in [[side - u0, side - u1], [r.end.x + u0, r.end.x + u1]]:
					draw_polygon(PackedVector2Array([Vector2(x[0], 0), Vector2(x[1], 0), Vector2(x[1], r.end.y), Vector2(x[0], r.end.y)]), PackedColorArray([c0, c1, c1, c0]))
		draw_texture_rect(owner_pic, r, false, c)

	func _cover(t: Texture2D, a: float) -> void:
		if t == owner_pic:
			_whole(a)
			return
		var p := t.get_size()
		var q := maxf(size.x / p.x, size.y / p.y)
		draw_texture_rect(t, Rect2(Vector2((size.x - p.x * q) * (0.5 if size.x > size.y else 0.28), (size.y - p.y * q) * 0.5), p * q), false, Color(1, 1, 1, a))

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), DARK)
		if old != null and k < 1.0:
			_cover(old, 1.0)
		if pic != null:
			_cover(pic, k)

## The game's name, over the shade.
class Word extends Control:
	var g
	var font: Font               # kept: a font let go right after drawing shows blocks instead of letters

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		_title()

	## RUST PILOT: plates cut on the slant, the second word hot.
	func _title() -> void:
		if font == null and ResourceLoader.exists("res://games/techwars/title.ttf"):
			font = load("res://games/techwars/title.ttf")
		var f: Font = font if font != null else get_theme_default_font()
		var wide := size.x > size.y * 1.1
		var w := size.x * (0.46 if wide else 0.86)
		var a := "RUST "
		var b := "PILOT"
		var fs := 200
		while fs > 30 and f.get_string_size(a + b, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
			fs -= 4
		var wa := f.get_string_size(a, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var all := f.get_string_size(a + b, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var x := size.x * 0.955 - all if wide else (size.x - all) * 0.5
		var y := size.y * (0.30 if wide else 0.17) + fs * 0.36
		draw_string_outline(f, Vector2(x + 5, y + 8), a + b, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(fs * 0.12), Color(0, 0, 0, 0.55))
		draw_string_outline(f, Vector2(x, y), a + b, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(fs * 0.09), Color("14100c"))
		draw_string(f, Vector2(x, y), a, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, BONE)
		draw_string(f, Vector2(x + wa, y), b, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("ff8a2a") if g == null or g._current_skin() != "voodoo" else Color("39ff88"))

## Darkens the picture where words stand.
class Shade extends Control:
	var menu

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := Color("0b0d0f")
		var mode := str(menu.kit.current_screen())
		var wide := size.x > size.y * 1.1
		match mode:
			"records", "options":
				draw_rect(Rect2(Vector2.ZERO, size), Color(c, 0.80))
			"", "landing":
				if wide and menu.back.owner_pic != null:      # only behind the words at the lower right
					var y := size.y * 0.58
					_fade(Rect2(size.x * 0.36, size.y * 0.78, size.x * 0.24, size.y * 0.22), Color(c, 0.0), Color(c, 0.62), true)
					draw_rect(Rect2(size.x * 0.60, size.y * 0.78, size.x * 0.40, size.y * 0.22), Color(c, 0.62))
					_fade(Rect2(size.x * 0.60, y, size.x * 0.40, size.y * 0.78 - y), Color(c, 0.0), Color(c, 0.62), false)
				elif wide:
					_fade(Rect2(size.x * 0.36, 0, size.x * 0.34, size.y), Color(c, 0.0), Color(c, 0.50), true)
					draw_rect(Rect2(size.x * 0.70, 0, size.x, size.y), Color(c, 0.50))
				else:
					_fade(Rect2(0, size.y * 0.55, size.x, size.y * 0.45), Color(c, 0.0), Color(c, 0.85), false)
			_:
				_fade(Rect2(0, 0, size.x, size.y * 0.26), Color(c, 0.78), Color(c, 0.0), false)
				if mode == "campaign":
					draw_rect(Rect2(Vector2.ZERO, size), Color(c, 0.42))
				if wide:
					_fade(Rect2(size.x * 0.44, 0, size.x * 0.16, size.y), Color(c, 0.0), Color(c, 0.74), true)
					draw_rect(Rect2(size.x * 0.60, 0, size.x, size.y), Color(c, 0.74))
				else:
					_fade(Rect2(0, size.y * 0.46, size.x, size.y * 0.10), Color(c, 0.0), Color(c, 0.82), false)
					draw_rect(Rect2(0, size.y * 0.56, size.x, size.y), Color(c, 0.82))

	func _fade(r: Rect2, a: Color, b: Color, across: bool) -> void:
		draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
			PackedColorArray([a, b, b, a] if across else [a, a, b, b]))
