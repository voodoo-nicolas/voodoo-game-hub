extends RefCounted

## Mini Golf 3D's menus, stock tier (menu-redesign skill §6 step 0; games/mini_golf_3d/MENU_MAP.md): built
## on the shared base menu_carousel.gd. Landing only: PLAY / RESUME (reads "Hole 4/9"), 🏆 ⚙.
## Records, Options, How to Play and Pause are the kit's own cards. Thread: a golf ball by a flag.
## Hero: a candy island floating over the clouds, a putt arcing into the cup (drawn in code).
## (The old S11 "stickers" Landing in menu_styles.gd stays in the code, unused.)

const Base = preload("res://scripts/games/mini_golf_3d/menu_carousel.gd")
const ACCENT := Color("ff6fa8")
const TITLE_FONT := "res://games/mini_golf_3d/title.ttf"
const INK := Color("2a1e3a")
const CANDY := [Color("ff6fa8"), Color("ffb347"), Color("9b7bff"), Color("4fc3f7")]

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

class Menu extends Base:
	var play_btn: Button
	var play_sub: Label
	var icons: HBoxContainer
	var hero: IslandArt
	var title_lbl: Label

	func accent() -> Color:
		return ACCENT

	func thread_art() -> Control:
		return FlagArt.new()

	func build_screens() -> void:
		hero = IslandArt.new()
		hero.name = "Hero"
		var land := add_screen("landing", "landing", hero, false)
		land.add_child(hero)
		_bare(corner(land, "←", kit._on_hub_pressed))
		var t := title(land, kit.tr("MINI GOLF 3D"))
		title_lbl = t
		if ResourceLoader.exists(TITLE_FONT):
			t.add_theme_font_override("font", load(TITLE_FONT))
		t.add_theme_color_override("font_color", Color("ffe14f"))
		play_btn = go_button("PLAY", _on_play, 150)
		play_btn.name = "Play"
		land.add_child(play_btn)
		play_sub = kit.label("", 24, INK, false, true)
		play_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		play_btn.add_child(play_sub)
		play_sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		play_sub.offset_top = -44
		play_sub.offset_bottom = -10
		icons = HBoxContainer.new()
		icons.name = "Icons"
		icons.alignment = BoxContainer.ALIGNMENT_CENTER
		icons.add_theme_constant_override("separation", 28)
		icons.add_child(_bare(icon("🏆", kit.go_screen.bind("records"))))
		icons.add_child(_bare(icon("⚙", kit.go_screen.bind("options"))))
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
		return kit.cfg.has("save_path") and FileAccess.file_exists(str(kit.cfg.save_path))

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

	func on_screen(id: String) -> void:
		super(id)
		if id == "landing":
			refresh()

	func layout_extra(s: Vector2) -> void:
		var pad := 24.0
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
		icons.position = Vector2(cx, play_btn.position.y + 180.0)
		icons.size = Vector2(colw, 96)
