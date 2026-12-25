extends RefCounted

## Mini Golf 3D's menus, stock tier (menu-redesign skill §6 step 0; games/mini_golf_3d/MENU_MAP.md): built
## on the shared base menu_carousel.gd. Landing only: PLAY / RESUME (reads "Hole 4/9"), 🏆 ⚙.
## Records, Options, How to Play and Pause are the kit's own cards. Thread: a golf ball by a flag.
## Hero: a candy island floating over the clouds, a putt arcing into the cup (drawn in code).
## 2026-12-23 (owner: "put my artwork back as the landing screen"): the Landing shows the owner's
## painted garden course (games/mini_golf_3d/landing_bg.jpg, the picture the hub tile is cut from),
## whole and uncropped; its painted "Minigolf 3D" is the title. Petals fall over it and a ball
## rolls to a flag below it (STANDARDS §9.1: animate on top of the art, never change it). The
## drawn island stays as the fallback when the picture is not in the pack.
## (The old S11 "stickers" Landing in menu_styles.gd stays in the code, unused.)

const Base = preload("res://scripts/games/mini_golf_3d/menu_carousel.gd")
const ACCENT := Color("ff6fa8")
const TITLE_FONT := "res://games/mini_golf_3d/title.ttf"
const INK := Color("2a1e3a")
const CANDY := [Color("ff6fa8"), Color("ffb347"), Color("9b7bff"), Color("4fc3f7")]
const LANDING_ART := "res://games/mini_golf_3d/landing_bg.jpg"
const TURF := Color("3f9a12")       # the picture's own grass, continued below / beside it
const TURF_DEEP := Color("0e3306")

static func build(kit, home: Control) -> Control:
	var m := Menu.new(kit)
	home.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return m

## Kit cfg "options": the style's own Options lines (none).
static func options(_kit, _body: VBoxContainer) -> void:
	pass

## Kit cfg "thread": the small ball + flag top-right on the kit cards.
static func thread() -> Control:
	var m := FlagArt.new()
	m.custom_minimum_size = Vector2(90, 90)
	return m

static func card_look(overlay: Control, title_lbl: Label, nav: Button) -> void:
	Base.card_look(overlay, title_lbl, nav, ACCENT)

static func pause_look(title_lbl: Label) -> void:
	Base.pause_look(title_lbl, ACCENT)

## The thread: a flag in its cup with a ball rolling up to it (it rolls in when shown).
class FlagArt extends Control:
	var t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		var tw := create_tween()
		tw.tween_property(self, "t", 1.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	func _process(_d: float) -> void:
		if t < 1.0:
			queue_redraw()

	func _draw() -> void:
		var side := minf(size.x, size.y)
		if side <= 4.0:
			return
		var o := Vector2((size.x - side) / 2.0, (size.y - side) / 2.0)
		var cup := o + Vector2(side * 0.62, side * 0.82)
		# green
		draw_rect(Rect2(o + Vector2(side * 0.05, side * 0.78), Vector2(side * 0.9, side * 0.1)), Color("4cbf55"))
		draw_rect(Rect2(cup - Vector2(side * 0.08, side * 0.02), Vector2(side * 0.16, side * 0.05)), Color("141018"))
		# pole + flag
		var top := cup + Vector2(0, -side * 0.72)
		draw_line(cup, top, Color.WHITE, maxf(2.0, side * 0.03))
		var wave := sin(Time.get_ticks_msec() / 300.0) * side * 0.02
		draw_colored_polygon(PackedVector2Array([top, top + Vector2(side * 0.3, side * 0.1 + wave), top + Vector2(0, side * 0.2)]), ACCENT)
		# the ball rolls in from the left
		var bx := lerpf(o.x + side * 0.1, cup.x - side * 0.2, t)
		var br := side * 0.08
		draw_circle(Vector2(bx, cup.y - br - side * 0.02), br, Color("fffaf0"))
		draw_circle(Vector2(bx - br * 0.3, cup.y - br * 1.3 - side * 0.02), br * 0.25, Color(1, 1, 1))

## The Landing picture: a candy island over the clouds, a dotted putt arcing over a loop into the cup.
class IslandArt extends Control:
	var t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(d: float) -> void:
		if is_visible_in_tree():
			t += d
			queue_redraw()

	func _cloud(c: Vector2, r: float, col: Color) -> void:
		for k in 3:
			draw_circle(c + Vector2((k - 1) * r * 0.9, absf(k - 1) * r * 0.2), r * (0.75 if k != 1 else 1.0), col)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 8.0 or h < 8.0:
			return
		var s := minf(w, h * 1.1)
		var o := Vector2(w / 2.0, h * 0.55)
		var bob := sin(t * 1.4) * s * 0.012
		# back clouds drift
		for i in 2:
			var cx := fmod(t * 12.0 * (i + 1) + i * w * 0.5, w + s * 0.6) - s * 0.3
			_cloud(Vector2(cx, h * (0.2 + i * 0.12)), s * 0.07, Color(1, 1, 1, 0.18 + i * 0.06))
		# island: rock underside, grass top with stripes, a candy rim
		var iw := s * 0.86
		var ih := s * 0.26
		var top := o + Vector2(0, bob)
		var under := PackedVector2Array()
		for i in 13:
			var a := PI * i / 12.0
			under.append(top + Vector2(cos(a) * iw * 0.5, sin(a) * ih * (1.4 if i % 2 == 0 else 1.15)))
		draw_colored_polygon(under, Color("8a5a9e"))
		var rim := PackedVector2Array()
		var grass := PackedVector2Array()
		for i in 33:
			var a := TAU * i / 32.0
			rim.append(top + Vector2(cos(a) * iw * 0.5, sin(a) * ih * 0.5 + ih * 0.08))
			grass.append(top + Vector2(cos(a) * iw * 0.47, sin(a) * ih * 0.45))
		draw_colored_polygon(rim, CANDY[0])
		draw_colored_polygon(grass, Color("5fd35f"))
		for k in range(-3, 4):  # mowing stripes
			var x := top.x + k * iw * 0.12
			var half := sqrt(maxf(0.0, 1.0 - pow((x - top.x) / (iw * 0.47), 2.0))) * ih * 0.45
			draw_line(Vector2(x, top.y - half + 3), Vector2(x, top.y + half - 3), Color("4cbf55"), iw * 0.05)
		# a candy loop on the left
		var lc := top + Vector2(-iw * 0.22, -ih * 0.55)
		var lr := s * 0.16
		draw_arc(lc, lr, PI * 0.62, PI * 2.38, 40, INK, s * 0.05)
		draw_arc(lc, lr, PI * 0.62, PI * 2.38, 40, CANDY[0], s * 0.035)
		draw_arc(lc, lr, PI * 0.62, PI * 2.38, 40, Color(1, 1, 1, 0.5), s * 0.008)
		# cup + flag on the right
		var cup := top + Vector2(iw * 0.26, ih * 0.05)
		draw_set_transform(cup, 0.0, Vector2(1.0, 0.4))
		draw_circle(Vector2.ZERO, s * 0.05, Color.WHITE)
		draw_circle(Vector2.ZERO, s * 0.036, Color("141018"))
		draw_set_transform(Vector2.ZERO)
		var pole := cup + Vector2(0, -s * 0.36)
		draw_line(cup, pole, INK, s * 0.016)
		draw_line(cup, pole, Color.WHITE, s * 0.009)
		var wv := sin(t * 3.0) * s * 0.015
		var flag := PackedVector2Array([pole, pole + Vector2(s * 0.17, s * 0.05 + wv), pole + Vector2(0, s * 0.1)])
		draw_colored_polygon(flag, Color("ff4f6d"))
		draw_polyline(PackedVector2Array([flag[0], flag[1], flag[2]]), INK, 2.0)
		# a dotted putt: from the tee (front left) arcing to the cup, a ball riding it on a loop of 3 s
		var a0 := top + Vector2(-iw * 0.36, ih * 0.15)
		var dots: Array[Vector2] = []
		for i in 15:
			var u := i / 14.0
			dots.append(a0.lerp(cup, u) + Vector2(0, -sin(u * PI) * s * 0.06))
		var dr := maxf(2.0, s * 0.008)
		for d in dots:  # draw_rect: cheap (draw_circle costs a draw call each)
			draw_rect(Rect2(d - Vector2(dr, dr), Vector2(dr, dr) * 2.0), Color(1, 1, 1, 0.75))
		var u2 := fmod(t / 3.0, 1.0)
		var bp := a0.lerp(cup, u2) + Vector2(0, -sin(u2 * PI) * s * 0.06)
		var br := s * 0.03
		draw_circle(bp + Vector2(0, br * 0.4), br, Color(0, 0, 0, 0.25))
		draw_circle(bp, br, INK)
		draw_circle(bp, br * 0.82, Color("fffaf0"))
		draw_circle(bp + Vector2(-br * 0.3, -br * 0.3), br * 0.25, Color.WHITE)
		# lollipop trees
		for p in [Vector2(-0.42, -0.05), Vector2(0.4, -0.12)]:
			var b := top + Vector2(p.x * iw, p.y * ih)
			draw_line(b, b + Vector2(0, -s * 0.12), Color.WHITE, s * 0.012)
			draw_circle(b + Vector2(0, -s * 0.15), s * 0.05, INK)
			draw_circle(b + Vector2(0, -s * 0.15), s * 0.042, CANDY[2] if p.x < 0 else CANDY[1])
		# front clouds
		_cloud(Vector2(w * 0.2, h * 0.9 + bob), s * 0.08, Color(1, 1, 1, 0.85))
		_cloud(Vector2(w * 0.8, h * 0.94 - bob), s * 0.09, Color(1, 1, 1, 0.9))

## The Landing with the owner's picture: the painting whole (across the top of an upright window,
## as tall as a wide one), its free edges melting into turf, cherry petals drifting down over
## everything, and under an upright picture a putt rolling to a flag.
class GardenArt extends Control:
	var pic: Texture2D
	var t := 0.0
	var petals: Array = []   # [x 0..1, y phase 0..1, speed, sway phase, size]

	func _init(tex: Texture2D) -> void:
		pic = tex
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rng := RandomNumberGenerator.new()
		rng.seed = 23
		for i in 16:
			petals.append([rng.randf(), rng.randf(), rng.randf_range(0.035, 0.075), rng.randf() * TAU, rng.randf_range(0.7, 1.3)])

	func _process(d: float) -> void:
		if is_visible_in_tree():
			t += d
			queue_redraw()

	## Where the picture sits: whole, never cropped.
	static func pic_rect(s: Vector2, ts: Vector2) -> Rect2:
		var k := minf(s.x / ts.x, s.y / ts.y)
		var sz := ts * k
		return Rect2(Vector2((s.x - sz.x) / 2.0, 0.0), sz)

	func _draw() -> void:
		var s := size
		if s.x < 8.0 or s.y < 8.0 or pic == null:
			return
		var wide := s.x > s.y * 1.2
		var r := pic_rect(s, pic.get_size())
		# turf behind: the picture's grass running on, darker towards the far edge
		var n := 16
		for i in n:
			draw_rect(Rect2(0, s.y * i / n, s.x, s.y / n + 1.0), TURF.lerp(TURF_DEEP, float(i) / (n - 1)))
		draw_texture_rect(pic, r, false)
		if not wide:
			# the lower edge of the picture melts into the turf under it
			var fh := r.size.y * 0.1
			var col := TURF.lerp(TURF_DEEP, r.end.y / s.y)
			for i in 10:
				draw_rect(Rect2(0, r.end.y - fh + fh * i / 10.0, s.x, fh / 10.0 + 1.0), Color(col, float(i + 1) / 10.0))
			_putt(Rect2(0, r.end.y + 10.0, s.x, maxf(40.0, s.y * 0.62 - r.end.y - 30.0)))
		elif r.size.x < s.x - 4.0:
			var fw := r.size.x * 0.06
			for i in 10:
				var a := float(i + 1) / 10.0
				for y in n:
					var c := TURF.lerp(TURF_DEEP, float(y) / (n - 1))
					draw_rect(Rect2(r.position.x + fw - fw * (i + 1) / 10.0, s.y * y / n, fw / 10.0 + 1.0, s.y / n + 1.0), Color(c, a))
					draw_rect(Rect2(r.end.x - fw + fw * i / 10.0, s.y * y / n, fw / 10.0 + 1.0, s.y / n + 1.0), Color(c, a))
		# petals: small pink flecks falling slowly, swaying (draw_rect: cheap)
		var u := minf(s.x, s.y) / 720.0
		for p in petals:
			var y := fmod(float(p[1]) + t * float(p[2]), 1.0)
			var x := float(p[0]) + sin(t * 0.9 + float(p[3])) * 0.03
			var c := Vector2(x * s.x, y * s.y * 0.75)
			var sz := Vector2(11.0, 7.0) * u * float(p[4])
			draw_set_transform(c, t * 1.3 + float(p[3]), Vector2.ONE)
			draw_rect(Rect2(-sz / 2.0, sz), Color(1.0, 0.72, 0.86, 0.85 * (1.0 - y * 0.6)))
			draw_set_transform(Vector2.ZERO)

	## A dotted putt across the turf: a ball rolls along it into a cup with a flag, every 3 s.
	func _putt(a: Rect2) -> void:
		var k := minf(a.size.x, a.size.y * 3.0)
		var cup := Vector2(a.position.x + a.size.x * 0.76, a.position.y + a.size.y * 0.66)
		var a0 := Vector2(a.position.x + a.size.x * 0.16, a.position.y + a.size.y * 0.78)
		draw_set_transform(cup, 0.0, Vector2(1.0, 0.4))
		draw_circle(Vector2.ZERO, k * 0.045, Color(1, 1, 1, 0.9))
		draw_circle(Vector2.ZERO, k * 0.034, Color("141018"))
		draw_set_transform(Vector2.ZERO)
		var pole := cup + Vector2(0, -minf(k * 0.26, a.size.y * 0.6))
		draw_line(cup, pole, INK, k * 0.014)
		draw_line(cup, pole, Color.WHITE, k * 0.008)
		var wv := sin(t * 3.0) * k * 0.012
		draw_colored_polygon(PackedVector2Array([pole, pole + Vector2(k * 0.13, k * 0.04 + wv), pole + Vector2(0, k * 0.08)]), Color("ff4f6d"))
		var dr := maxf(2.0, k * 0.006)
		for i in 13:
			var d := a0.lerp(cup, i / 12.0) + Vector2(0, -sin(i / 12.0 * PI) * k * 0.03)
			draw_rect(Rect2(d - Vector2(dr, dr), Vector2(dr, dr) * 2.0), Color(1, 1, 1, 0.7))
		var u2 := minf(fmod(t / 3.0, 1.0) * 1.25, 1.0)
		if u2 < 1.0:
			var bp := a0.lerp(cup, u2) + Vector2(0, -sin(u2 * PI) * k * 0.03)
			var br := k * 0.026
			draw_circle(bp + Vector2(0, br * 0.5), br, Color(0, 0, 0, 0.25))
			draw_circle(bp, br, INK)
			draw_circle(bp, br * 0.82, Color("fffaf0"))

class Menu extends Base:
	var play_btn: Button
	var play_sub: Label
	var icons: HBoxContainer
	var course_btn: Button   # "‹  Candy Clouds  ›": a tap = the next course (hidden with one course)
	#var hero: IslandArt
	var hero: Control        # GardenArt (the owner's picture) or, without it, IslandArt
	var painted := false     # the owner's picture is showing: its painted title is the title
	var title_lbl: Label

	func accent() -> Color:
		return ACCENT

	func thread_art() -> Control:
		return FlagArt.new()

	func build_screens() -> void:
		#hero = IslandArt.new()
		var tex: Texture2D = load(LANDING_ART) as Texture2D if ResourceLoader.exists(LANDING_ART) else null
		painted = tex != null
		hero = GardenArt.new(tex) if painted else IslandArt.new()
		hero.name = "Hero"
		var land := add_screen("landing", "landing", hero, false)
		land.add_child(hero)
		_bare(corner(land, "←", kit._on_hub_pressed))
		var t := title(land, kit.tr("MINI GOLF 3D"))
		title_lbl = t
		if ResourceLoader.exists(TITLE_FONT):
			t.add_theme_font_override("font", load(TITLE_FONT))
		t.add_theme_color_override("font_color", Color("ffe14f"))
		t.visible = not painted   # the picture has "Minigolf 3D" painted in: no second title over it
		play_btn = go_button("PLAY", _on_play, 150)
		play_btn.name = "Play"
		land.add_child(play_btn)
		play_sub = kit.label("", 24, INK, false, true)
		play_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		play_btn.add_child(play_sub)
		play_sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		play_sub.offset_top = -44
		play_sub.offset_bottom = -10
		# the course row: bare words (STANDARDS §19f: no box), a tap moves on to the next course
		course_btn = Button.new()
		course_btn.name = "Course"
		_bare(course_btn)
		course_btn.add_theme_font_size_override("font_size", 34)
		course_btn.pressed.connect(_on_course)
		land.add_child(course_btn)
		icons = HBoxContainer.new()
		icons.name = "Icons"
		icons.alignment = BoxContainer.ALIGNMENT_CENTER
		icons.add_theme_constant_override("separation", 28)
		#icons.add_child(_bare(icon("🏆", kit.go_screen.bind("records"))))
		#icons.add_child(_bare(icon("⚙", kit.go_screen.bind("options"))))
		var rec := _bare(icon("🏆", kit.go_screen.bind("records")))
		rec.name = "Records"   # named: the review steps press them (tools/box_steps.json)
		icons.add_child(rec)
		var opt := _bare(icon("⚙", kit.go_screen.bind("options")))
		opt.name = "Options"
		icons.add_child(opt)
		land.add_child(icons)

	## STANDARDS §19f (2026-12-21): ← 🏆 ⚙ lose their rings; PLAY is the Landing's only box.
	## Same size and tap area, a bare glyph with an ink outline that lights up under the finger.
	func _bare(b: Button) -> Button:
		var none := StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(st, none)
		b.add_theme_font_size_override("font_size", 50)
		b.add_theme_color_override("font_hover_color", Color("ffe14f"))
		b.add_theme_color_override("font_pressed_color", ACCENT)
		b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		b.add_theme_constant_override("outline_size", 10)
		return b

	func _can_resume() -> bool:
		#return kit.cfg.has("save_path") and FileAccess.file_exists(str(kit.cfg.save_path))
		if not (kit.cfg.has("save_path") and FileAccess.file_exists(str(kit.cfg.save_path))):
			return false
		return not kit.cfg.has("resume_ok") or bool(kit.cfg.resume_ok.call())   # only on the saved round's own course

	func _on_course() -> void:
		if kit.cfg.has("course_next"):
			kit.cfg.course_next.call()
		refresh()

	## PLAY: the saved round if there is one, else a new round.
	func _on_play() -> void:
		if _can_resume():
			kit._on_resume()
		else:
			var modes: Array = kit.cfg.get("modes", [])
			if not modes.is_empty():
				kit.start_mode(modes[0])

	func refresh() -> void:
		var resume := _can_resume()
		play_btn.text = kit.tr("RESUME") if resume else kit.tr("PLAY")
		var key := "resume_text" if resume else "play_sub"
		play_sub.text = str(kit.cfg[key].call()) if kit.cfg.has(key) else ""
		course_btn.text = str(kit.cfg.course_text.call()) if kit.cfg.has("course_text") else ""
		course_btn.visible = course_btn.text != ""
		layout_extra(size)

	func on_screen(id: String) -> void:
		super(id)
		if id == "landing":
			refresh()

	func layout_extra(s: Vector2) -> void:
		var pad := 24.0
		if painted:
			# the owner's picture fills the screen's top (upright) or its height (wide); PLAY and the
			# icons stand on the turf: below the picture, or on its plain grass at the lower right
			hero.position = Vector2.ZERO
			hero.size = s
			var r: Rect2 = GardenArt.pic_rect(s, (hero as GardenArt).pic.get_size())
			if s.x > s.y * 1.2:
				var cw2 := minf(s.x * 0.3, 420.0)
				var px := minf(r.end.x, s.x) - cw2 - 48.0
				if s.y < 620.0:
					# a low window (large text): stacked up from the bottom edge, or the icons were cut off
					course_btn.position = Vector2(px, s.y - 290.0)
					course_btn.size = Vector2(cw2, 52)
					play_btn.position = Vector2(px, s.y - 236.0)
					play_btn.size = Vector2(cw2, 146)   # large text needs it all
					icons.position = Vector2(px, s.y - 88.0)
					icons.size = Vector2(cw2, 76)
					return
				play_btn.position = Vector2(px, s.y * 0.6)
				play_btn.size = Vector2(cw2, 132)
				icons.position = Vector2(px, s.y * 0.6 + 146.0)
				icons.size = Vector2(cw2, 96)
				course_btn.position = Vector2(px, s.y * 0.6 - 72.0)   # over the picture's grass, above PLAY
				course_btn.size = Vector2(cw2, 64)
				return
			var colw2 := minf(s.x - pad * 2.0, 620.0)
			var y0 := maxf(s.y * 0.62, r.end.y + 40.0)
			play_btn.position = Vector2((s.x - colw2) / 2.0, y0)
			play_btn.size = Vector2(colw2, 150)
			#icons.position = Vector2((s.x - colw2) / 2.0, y0 + 180.0)
			var row := 70.0 if course_btn.visible else 0.0   # the course row sits between PLAY and the icons
			course_btn.position = Vector2((s.x - colw2) / 2.0, y0 + 160.0)
			course_btn.size = Vector2(colw2, 64)
			icons.position = Vector2((s.x - colw2) / 2.0, y0 + 180.0 + row)
			icons.size = Vector2(colw2, 96)
			return
		if s.x > s.y * 1.2:
			# a wide window (the PC hub): the island on the left, PLAY and the icons on the right
			# (stacked as on a phone, the icons ran off the bottom of a 720-high window)
			var th := s.y * 0.17
			title_lbl.position = Vector2(140.0, 18.0)
			title_lbl.size = Vector2(s.x - 280.0, th)
			fit(title_lbl, int(th * 0.8), title_lbl.size.x)
			hero.position = Vector2(s.x * 0.04, th + 26.0)
			hero.size = Vector2(s.x * 0.5, s.y - th - 96.0)
			var cw := minf(s.x * 0.36, 560.0)
			play_btn.position = Vector2(s.x * 0.58, s.y * 0.4)
			play_btn.size = Vector2(cw, 150)
			icons.position = Vector2(s.x * 0.58, s.y * 0.4 + 176.0)
			icons.size = Vector2(cw, 96)
			course_btn.position = Vector2(s.x * 0.58, s.y * 0.4 - 72.0)
			course_btn.size = Vector2(cw, 64)
			return
		var colw := minf(s.x - pad * 2.0, 620.0)
		var cx := (s.x - colw) / 2.0
		# the title gets its own full-width row under the ← corner (>= 8% of the height, skill §2;
		# squeezed between ← and the Skull badge it was ~4%)
		title_lbl.position = Vector2(pad, 150.0)
		title_lbl.size = Vector2(s.x - pad * 2.0, s.y * 0.11)
		fit(title_lbl, int(s.y * 0.095), title_lbl.size.x)
		hero.position = Vector2(0, 150.0 + s.y * 0.11)
		hero.size = Vector2(s.x, s.y * 0.62 - 170.0 - s.y * 0.11)
		play_btn.position = Vector2(cx, s.y * 0.62)
		play_btn.size = Vector2(colw, 150)
		#icons.position = Vector2(cx, play_btn.position.y + 180.0)
		course_btn.position = Vector2(cx, play_btn.position.y + 160.0)
		course_btn.size = Vector2(colw, 64)
		icons.position = Vector2(cx, play_btn.position.y + 180.0 + (70.0 if course_btn.visible else 0.0))
		icons.size = Vector2(colw, 96)
