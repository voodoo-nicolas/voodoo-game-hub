extends RefCounted

## Knot Untie's menus, stock tier (menu-redesign skill §6 step 0; games/knot_untie/MENU_MAP.md): built on
## the shared base menu_carousel.gd. Landing only: PLAY / RESUME (reads "Level 12"), DAILY KNOT, 🏆 ⚙.
## Records, Options, How to Play and Pause are the kit's own cards. Thread: three woven ropes.
## (The old S9 "marquee" Landing in menu_styles.gd stays in the code, unused.)

const Base = preload("res://scripts/games/knot_untie/menu_carousel.gd")
const ACCENT := Color("ffc93d")
const COLORS := [Color("ff4d4d"), Color("3d8bff"), Color("ffc93d")]

static func build(kit, home: Control) -> Control:
	var m := Menu.new(kit)
	home.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return m

## Kit cfg "options": the style's own Options lines (none).
static func options(_kit, _body: VBoxContainer) -> void:
	pass

## Kit cfg "thread": the small woven ropes top-right on the kit cards.
static func thread() -> Control:
	var m := KnotArt.new()
	m.custom_minimum_size = Vector2(90, 90)
	return m

static func card_look(overlay: Control, title_lbl: Label, nav: Button) -> void:
	Base.card_look(overlay, title_lbl, nav, ACCENT)

static func pause_look(title_lbl: Label) -> void:
	Base.pause_look(title_lbl, ACCENT)

## Three ropes that weave over and under each other: the thread and the Landing picture.
class KnotArt extends Control:
	const ENDS := [[Vector2(0.08, 0.3), Vector2(0.92, 0.72), 0.12], [Vector2(0.1, 0.78), Vector2(0.9, 0.24), -0.14], [Vector2(0.3, 0.92), Vector2(0.72, 0.06), 0.1]]

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _pts(k: int, side: float, o: Vector2) -> PackedVector2Array:
		var a: Vector2 = ENDS[k][0] * side
		var b: Vector2 = ENDS[k][1] * side
		var mid := (a + b) / 2.0 + (b - a).orthogonal().normalized() * float(ENDS[k][2]) * side
		var out := PackedVector2Array()
		for i in 21:
			var t := i / 20.0
			out.append(o + a.lerp(mid, t).lerp(mid.lerp(b, t), t))
		return out

	func _tube(pts: PackedVector2Array, col: Color, w: float, edge := 1.0) -> void:
		draw_polyline(pts, Color(col.darkened(0.55), 0.9 * edge + 0.1), w)
		draw_polyline(pts, col, w * 0.76)
		var hl := PackedVector2Array()
		for p in pts:
			hl.append(p + Vector2(-w * 0.12, -w * 0.16))
		draw_polyline(hl, col.lightened(0.5), w * 0.2)

	func _draw() -> void:
		var side := minf(size.x, size.y)
		if side <= 4.0:
			return
		var o := Vector2((size.x - side) / 2.0, (size.y - side) / 2.0)
		var w := side * 0.1
		var all := []
		for k in 3:
			var pts := _pts(k, side, o)
			all.append(pts)
			for e in [pts[0], pts[20]]:
				draw_circle(e, w * 0.95, Color(COLORS[k].darkened(0.5)))
				draw_circle(e, w * 0.75, COLORS[k])
				draw_circle(e, w * 0.32, Color(1, 1, 1, 0.9))
		for k in 3:
			_tube(all[k], COLORS[k], w)
		# weave: at each crossing the next rope in the ring lies on top
		for k in 3:
			var top: int = (k + 1) % 3
			var hit := _cross(all[top], all[k])
			if hit >= 0:
				_tube(all[top].slice(maxi(0, hit - 2), mini(21, hit + 4)), COLORS[top], w)

	func _cross(a: PackedVector2Array, b: PackedVector2Array) -> int:
		for i in a.size() - 1:
			for j in b.size() - 1:
				if Geometry2D.segment_intersects_segment(a[i], a[i + 1], b[j], b[j + 1]) != null:
					return i
		return -1

class Menu extends Base:
	var play_btn: Button
	var play_sub: Label
	var daily_btn: Button
	var icons: HBoxContainer
	var hero: KnotArt

	func accent() -> Color:
		return ACCENT

	func thread_art() -> Control:
		return KnotArt.new()

	func build_screens() -> void:
		hero = KnotArt.new()
		hero.name = "Hero"
		var land := add_screen("landing", "landing", hero, false)
		land.add_child(hero)
		corner(land, "←", kit._on_hub_pressed)
		title(land, kit.tr("KNOT UNTIE"))
		play_btn = go_button("PLAY", _on_play, 150)
		play_btn.name = "Play"
		land.add_child(play_btn)
		play_sub = kit.label("", 24, INK, false, true)
		play_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		play_btn.add_child(play_sub)
		play_sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		play_sub.offset_top = -44
		play_sub.offset_bottom = -10
		daily_btn = pill(kit.tr("DAILY KNOT"), accent(), 34, 100, false)
		daily_btn.name = "Daily"
		kit.role(daily_btn, "primary")
		daily_btn.pressed.connect(_start.bind("daily"))
		land.add_child(daily_btn)
		icons = HBoxContainer.new()
		icons.name = "Icons"
		icons.alignment = BoxContainer.ALIGNMENT_CENTER
		icons.add_theme_constant_override("separation", 28)
		icons.add_child(icon("🏆", kit.go_screen.bind("records")))
		icons.add_child(icon("⚙", kit.go_screen.bind("options")))
		land.add_child(icons)

	func _mode(k: String) -> Dictionary:
		for m in kit.cfg.get("modes", []):
			if str(m.get("key", "")) == k:
				return m
		return {}

	func _start(k: String) -> void:
		var m := _mode(k)
		if not m.is_empty():
			kit.start_mode(m)

	func _can_resume() -> bool:
		return kit.cfg.has("save_path") and FileAccess.file_exists(str(kit.cfg.save_path))

	## PLAY: the saved board if there is one, else the next campaign level.
	func _on_play() -> void:
		if _can_resume():
			kit._on_resume()
		else:
			_start("campaign")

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
		var colw := minf(s.x - pad * 2.0, 620.0)
		var cx := (s.x - colw) / 2.0
		var side := minf(colw * 0.7, s.y * 0.32)
		hero.position = Vector2((s.x - side) / 2.0, s.y * 0.15)
		hero.size = Vector2(side, side)
		hero.queue_redraw()
		play_btn.position = Vector2(cx, s.y * 0.15 + side + 30.0)
		play_btn.size = Vector2(colw, 150)
		daily_btn.position = Vector2(cx + colw * 0.1, play_btn.position.y + 170.0)
		daily_btn.size = Vector2(colw * 0.8, 100)
		icons.position = Vector2(cx, daily_btn.position.y + 120.0)
		icons.size = Vector2(colw, 96)
		if s.x > s.y * 1.2:
			_layout_wide(s)

	## A wide window: the stacked column ran off the bottom. Picture left, buttons right (2026-12-25).
	func _layout_wide(s: Vector2) -> void:
		var top := s.y * 0.2
		var avail := s.y - top - 56.0   # the kit footer sits in the last ~50 px
		var k := minf(1.0, avail / 386.0)
		var side2 := minf(avail, s.x * 0.34)
		var colw2 := minf(s.x * 0.4, 560.0)
		hero.position = Vector2(s.x * 0.5 - 40.0 - side2, top + (avail - side2) / 2.0)
		hero.size = Vector2(side2, side2)
		hero.queue_redraw()
		var y := top + maxf(0.0, (avail - 386.0 * k) / 2.0)
		play_btn.position = Vector2(s.x * 0.5 + 40.0, y)
		play_btn.size = Vector2(colw2, 150.0 * k)
		daily_btn.position = Vector2(play_btn.position.x + colw2 * 0.1, y + 170.0 * k)
		daily_btn.size = Vector2(colw2 * 0.8, 100.0 * k)
		icons.position = Vector2(play_btn.position.x, y + 290.0 * k)
		icons.size = Vector2(colw2, 96.0 * k)
