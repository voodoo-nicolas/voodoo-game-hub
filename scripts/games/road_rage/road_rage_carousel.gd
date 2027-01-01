extends RefCounted

## Road Rage's menus, on the shared base menu_carousel.gd (games/road_rage/MENU_MAP.md). Redrawn 2026-12-26 after the
## owner's reference pictures ("make them look like a professional race would look"):
## LANDING (PLAY, RACES, MULTIPLAYER, 🏆 ⚙, Garage) -> RACES (three photo panels) -> CHAMPIONSHIP (the shelf of ten
## trophies, the cup's races as photo cards) or TRACK (a region's tracks as photo cards) -> START.
## GARAGE: your kart on the turntable, four rows ‹ › through what you own. SHOP (its own button on the Landing): what there is to get, as plates.
## Records, Options, How to Play and Pause are the kit's own cards. Thread: the chequered flag.
## Look: road_rage_style.gd · drawn parts: road_rage_tiles.gd · pictures: tools/bake_road_rage.gd.

const Base = preload("res://scripts/games/road_rage/menu_carousel.gd")
const Warm = preload("res://scripts/games/road_rage/warm_start.gd")
const Tracks = preload("res://scripts/games/road_rage/road_rage_tracks.gd")
const Unlocks = preload("res://scripts/games/road_rage/road_rage_unlocks.gd")
const HomeKit = preload("res://scripts/games/road_rage/home_kit.gd")
const Cars = preload("res://scripts/games/road_rage/road_rage_cars.gd")
const World = preload("res://scripts/games/road_rage/road_rage_world.gd")   # the Garage's turntable
const S = preload("res://scripts/games/road_rage/road_rage_style.gd")
const T = preload("res://scripts/games/road_rage/road_rage_tiles.gd")
const ACCENT := Color("ff3b30")
const GOLD := Color("ffd23f")
const INK := Color("14121c")
const KARTS := [Color("e5392f"), Color("f5c518"), Color("3ed6a0"), Color("3aa0ff"), Color("a35bd6")]
static func build(kit, home: Control) -> Control:
	var m := Menu.new(kit)
	home.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return m

static func options(_kit, _body: VBoxContainer) -> void:
	pass

const LANDING_ART := "res://games/road_rage/landing_bg.jpg"   # the owner's picture, its title painted in

static func thread() -> Control:
	var m := FlagArt.new()
	m.custom_minimum_size = Vector2(90, 90)
	return m

static func card_look(overlay: Control, title_lbl: Label, nav: Button) -> void:
	Base.card_look(overlay, title_lbl, nav, ACCENT)

static func pause_look(title_lbl: Label) -> void:
	Base.pause_look(title_lbl, ACCENT)

## The game's logo uses the flag too.
static func draw_flag(c: CanvasItem, r: Rect2, t: float) -> void:
	Art.flag(c, r, t)

## Drawing shared by the art classes below (inner classes cannot call this script's own functions).
class Art:
	## A chequered flag on its pole, waving (t = seconds).
	static func flag(c: CanvasItem, r: Rect2, t: float) -> void:
		var side := minf(r.size.x, r.size.y)
		var o := r.position + (r.size - Vector2(side, side)) / 2.0
		var pole := o + Vector2(side * 0.18, side * 0.08)
		c.draw_line(pole, pole + Vector2(0, side * 0.86), Color.WHITE, maxf(2.0, side * 0.045))
		var cw := side * 0.16
		for row in 3:
			for col in 4:
				var wave := sin(t * 5.0 + col * 0.9) * side * 0.03
				var cell := Rect2(pole + Vector2(col * cw, row * cw + wave + side * 0.03), Vector2(cw + 0.5, cw + 0.5))
				c.draw_rect(cell, Color.WHITE if (row + col) % 2 == 0 else INK)

class FlagArt extends Control:
	var t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(d: float) -> void:
		if is_visible_in_tree():
			t += d
			queue_redraw()

	func _draw() -> void:
		if size.x > 4.0:
			Art.flag(self, Rect2(Vector2.ZERO, size), t)

## The Landing picture: a road racing to the horizon at sunset, karts jostling on it.
class RoadArt extends Control:
	var t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	var pic: Texture2D = null   # the owner's Landing picture (2026-12-23); the drawn road below is the fallback

	func _ready() -> void:
		if ResourceLoader.exists(LANDING_ART):
			pic = load(LANDING_ART) as Texture2D

	## Where the picture sits: whole, never cropped (STANDARDS §9.1), centred, against the top.
	func pic_rect() -> Rect2:
		if pic == null:
			return Rect2(Vector2.ZERO, size)
		var ts := pic.get_size()
		var k := minf(size.x / ts.x, size.y / ts.y)
		return Rect2(Vector2((size.x - ts.x * k) / 2.0, 0.0), ts * k)

	func _painted() -> void:
		var deep := Color("120a08")
		draw_rect(Rect2(Vector2.ZERO, size), deep)
		var r := pic_rect()
		draw_texture_rect(pic, r, false)
		var n := 12
		if r.size.x < size.x - 4.0:   # wider screen: the free sides fade into the dark
			var fw := r.size.x * 0.06
			for i in n:
				var a := 1.0 - float(i) / n
				draw_rect(Rect2(r.position.x + fw * i / n, 0, fw / n + 1.0, r.size.y), Color(deep, a * a))
				draw_rect(Rect2(r.end.x - fw * (i + 1) / n, 0, fw / n + 1.0, r.size.y), Color(deep, a * a))
		elif r.size.y < size.y - 4.0:   # taller screen: the lower edge fades
			var fh := r.size.y * 0.12
			for i in n:
				draw_rect(Rect2(0, r.end.y - fh + fh * i / n, size.x, fh / n + 1.0), Color(deep, float(i + 1) / n))
		# a slow light sweep across the picture (animation on top: §9.2)
		var u := fmod(t * 0.12, 1.6) - 0.3
		var x := r.position.x + r.size.x * u
		for i in 6:
			draw_line(Vector2(x + i * 9.0, r.position.y), Vector2(x + i * 9.0 - r.size.y * 0.35, r.end.y), Color(1, 0.95, 0.8, 0.025), 9.0)

	func _process(d: float) -> void:
		if is_visible_in_tree():
			t += d
			queue_redraw()

	func _kart(c: Vector2, k: float, col: Color, lean: float) -> void:
		draw_set_transform(c, lean, Vector2(k, k))
		draw_rect(Rect2(-46, 14, 92, 10), Color(0, 0, 0, 0.35))
		draw_rect(Rect2(-44, -8, 18, 28), INK)
		draw_rect(Rect2(26, -8, 18, 28), INK)
		draw_rect(Rect2(-30, -16, 60, 28), col)
		draw_rect(Rect2(-38, -34, 76, 8), col.darkened(0.2))
		draw_rect(Rect2(-26, -30, 6, 16), INK)
		draw_rect(Rect2(20, -30, 6, 16), INK)
		draw_rect(Rect2(-12, -38, 24, 24), Color("f1f1f1"))
		draw_circle(Vector2(0, -48), 15, col.lightened(0.15))
		draw_rect(Rect2(-9, 4, 6, 6), GOLD)
		draw_rect(Rect2(3, 4, 6, 6), GOLD)
		draw_set_transform(Vector2.ZERO)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 8.0 or h < 8.0:
			return
		if pic != null:
			_painted()
			return
		var hz := h * 0.46
		# sky bands and a low sun
		var bands := [Color("2a1240"), Color("6a1f4a"), Color("c23b3b"), Color("ff7a3a"), Color("ffc15a")]
		for i in bands.size():
			draw_rect(Rect2(0, hz * i / bands.size(), w, hz / bands.size() + 1.0), bands[i])
		draw_circle(Vector2(w * 0.5, hz), h * 0.16, Color("fff0b0"))
		# hills and the land
		var hills := PackedVector2Array([Vector2(0, hz)])
		for i in 13:
			hills.append(Vector2(w * i / 12.0, hz - h * (0.03 + 0.05 * absf(sin(i * 1.7)))))
		hills.append(Vector2(w, hz))
		draw_colored_polygon(hills, Color("3a1a3a"))
		draw_rect(Rect2(0, hz, w, h - hz), Color("2f5a2a"))
		# the road, with kerbs and a dashed middle rushing at you
		var vp := Vector2(w * 0.5, hz)
		draw_colored_polygon(PackedVector2Array([vp + Vector2(-w * 0.012, 0), vp + Vector2(w * 0.012, 0), Vector2(w * 0.95, h), Vector2(w * 0.05, h)]), Color("3d3f4a"))
		for i in 9:
			var u0 := pow(fmod(i / 9.0 + t * 0.35, 1.0), 2.2)
			var u1 := pow(fmod(i / 9.0 + t * 0.35, 1.0) + 0.05, 2.2)
			if u1 > 1.0:
				continue
			var y0 := lerpf(hz, h, u0)
			var y1 := lerpf(hz, h, u1)
			for sx in [-1.0, 1.0]:
				var x0: float = vp.x + sx * lerpf(w * 0.012, w * 0.45, u0)
				var x1: float = vp.x + sx * lerpf(w * 0.012, w * 0.45, u1)
				draw_colored_polygon(PackedVector2Array([Vector2(x0, y0), Vector2(x0 + sx * w * 0.03 * u0, y0), Vector2(x1 + sx * w * 0.03 * u1, y1), Vector2(x1, y1)]), ACCENT if i % 2 == 0 else Color.WHITE)
			draw_colored_polygon(PackedVector2Array([Vector2(vp.x - w * 0.006 * u0 - 1, y0), Vector2(vp.x + w * 0.006 * u0 + 1, y0), Vector2(vp.x + w * 0.006 * u1 + 1, y1), Vector2(vp.x - w * 0.006 * u1 - 1, y1)]), Color.WHITE)
		# karts: far ones small, the near one big and leaning into a drift
		var k := h / 720.0
		_kart(Vector2(w * (0.52 + 0.01 * sin(t * 1.3)), hz + h * 0.07), 0.38 * k, KARTS[3], 0.0)
		_kart(Vector2(w * (0.44 + 0.015 * sin(t * 1.7 + 1.0)), hz + h * 0.14), 0.7 * k, KARTS[2], 0.05)
		_kart(Vector2(w * (0.6 + 0.02 * sin(t * 1.1 + 2.0)), hz + h * 0.22), 1.15 * k, KARTS[1], -0.04)
		_kart(Vector2(w * (0.4 + 0.02 * sin(t * 0.9)), h * 0.84 + sin(t * 9.0) * 2.0), 2.3 * k, KARTS[0], 0.1 * sin(t * 0.9))

## The Landing's Garage button: your own kart from the side, in your paint, idling (it rocks on
## its springs, the exhaust puffs), with the word under it. Drawn, so no emoji can go missing on
## a phone. (Before the look pass: a white block car of four rectangles.)
class CarIcon extends Control:
	var col := Color("e5392f")
	var label := ""
	var t := 0.0

	func _process(d: float) -> void:
		if is_visible_in_tree():
			t += d
			queue_redraw()

	func _poly(pts: PackedVector2Array, c: Color, ink: float = 0.07) -> void:
		if ink > 0.0:
			var loop := pts.duplicate()
			loop.append(pts[0])
			draw_polyline(loop, INK, ink, true)
		draw_colored_polygon(pts, c)

	func _draw() -> void:
		var s := minf(size.x, size.y)
		if s < 8.0:
			return
		var k := s * 0.5
		var o := size / 2.0 + Vector2(0, -s * (0.1 if label != "" else 0.0))
		var rock := sin(t * 9.0) * 0.012
		# the shadow on the ground, then puffs from the exhaust
		draw_set_transform(o, 0.0, Vector2(k, k))
		var sh := PackedVector2Array()
		for i in 18:
			sh.append(Vector2(cos(TAU * i / 18.0) * 0.95, 0.58 + sin(TAU * i / 18.0) * 0.08))
		draw_colored_polygon(sh, Color(0, 0, 0, 0.4))
		for i in 3:
			var u := fmod(t * 0.9 + i / 3.0, 1.0)
			draw_circle(Vector2(-1.0 - u * 0.4, 0.22 - u * 0.25), 0.06 + u * 0.1, Color(1, 1, 1, 0.5 * (1.0 - u)))
		draw_set_transform(o + Vector2(0, rock * k), rock, Vector2(k, k))
		# the wing on its strut, the body, the seat and the driver
		draw_rect(Rect2(-0.8, -0.34, 0.07, 0.4), INK)
		_poly(PackedVector2Array([Vector2(-1.0, -0.5), Vector2(-0.56, -0.46), Vector2(-0.56, -0.32), Vector2(-1.0, -0.34)]), col.darkened(0.2))
		_poly(PackedVector2Array([Vector2(-0.5, -0.02), Vector2(-0.44, -0.42), Vector2(-0.3, -0.42), Vector2(-0.26, -0.02)]), Color("2b2b33"))
		draw_circle(Vector2(-0.16, -0.5), 0.2, INK)
		draw_circle(Vector2(-0.16, -0.5), 0.15, col.lightened(0.1))
		_poly(PackedVector2Array([Vector2(-0.12, -0.58), Vector2(0.0, -0.56), Vector2(0.0, -0.44), Vector2(-0.1, -0.44)]), Color("14203a"), 0.0)
		_poly(PackedVector2Array([Vector2(-0.3, -0.3), Vector2(-0.08, -0.36), Vector2(-0.04, -0.06), Vector2(-0.3, -0.04)]), Color("f1f1f1"), 0.05)
		draw_line(Vector2(-0.1, -0.28), Vector2(0.22, -0.2), INK, 0.12, true)
		draw_line(Vector2(-0.1, -0.28), Vector2(0.22, -0.2), Color("f1f1f1"), 0.07, true)
		draw_line(Vector2(0.24, -0.32), Vector2(0.3, -0.1), INK, 0.07, true)
		_poly(PackedVector2Array([Vector2(-0.92, 0.3), Vector2(-0.9, 0.02), Vector2(-0.5, -0.06), Vector2(0.2, -0.08), Vector2(0.62, 0.02), Vector2(0.98, 0.16), Vector2(0.98, 0.3)]), col)
		_poly(PackedVector2Array([Vector2(-0.9, 0.2), Vector2(0.98, 0.2), Vector2(0.98, 0.3), Vector2(-0.92, 0.3)]), col.darkened(0.25), 0.0)
		draw_line(Vector2(-0.8, 0.07), Vector2(0.6, 0.07), Color(1, 1, 1, 0.85), 0.05, true)
		draw_circle(Vector2(-0.1, 0.12), 0.13, Color.WHITE)
		draw_rect(Rect2(0.86, 0.17, 0.1, 0.08), GOLD)
		# wheels: tyre, rim, spokes that turn slowly
		for w in [[-0.56, 0.3], [0.58, 0.24]]:
			var c := Vector2(w[0], 0.56 - float(w[1]))
			var r: float = w[1]
			draw_circle(c, r + 0.04, INK)
			draw_circle(c, r, Color("2b2b33"))
			draw_circle(c, r * 0.52, Color("d5dae2"))
			for sp in 5:
				var a := t * 2.0 + sp * TAU / 5.0
				draw_line(c, c + Vector2(cos(a), sin(a)) * r * 0.5, Color("8a8f99"), 0.035)
			draw_circle(c, r * 0.16, ACCENT)
		draw_set_transform(Vector2.ZERO)
		if label != "":
			var font := get_theme_default_font()
			var fs := int(clampf(s * 0.2, 13.0, 22.0))
			var at := Vector2(0, size.y / 2.0 + s * 0.5 - 2.0)
			draw_string_outline(font, at, label, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, 6, Color(0, 0, 0, 0.9))
			draw_string(font, at, label, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, Color.WHITE)

## The Landing's Shop button: a little store front with a striped awning and a coin on its window.
class ShopIcon extends Control:
	var label := ""

	func _draw() -> void:
		var s := minf(size.x, size.y)
		if s < 8.0:
			return
		var k := s * 0.5
		draw_set_transform(size / 2.0 + Vector2(0, -s * (0.1 if label != "" else 0.0)), 0.0, Vector2(k, k))
		draw_rect(Rect2(-0.84, -0.34, 1.68, 0.96), INK)
		draw_rect(Rect2(-0.77, -0.3, 1.54, 0.85), Color("f3e3c3"))
		draw_rect(Rect2(-0.66, -0.06, 0.8, 0.5), INK)
		draw_rect(Rect2(-0.61, -0.01, 0.7, 0.4), Color("8fdcff"))
		draw_rect(Rect2(0.24, -0.06, 0.42, 0.61), INK)
		draw_rect(Rect2(0.29, -0.01, 0.32, 0.56), Color("3a6fd0"))
		draw_circle(Vector2(0.54, 0.29), 0.035, GOLD)
		S.coin(self, Vector2(-0.26, 0.19), 0.2)
		# the awning: five stripes, each with a round end
		draw_rect(Rect2(-0.97, -0.8, 1.94, 0.56), INK)
		for i in 5:
			draw_circle(Vector2(-0.72 + i * 0.36, -0.24), 0.23, INK)
		for i in 5:
			var c := Color("e5392f") if i % 2 == 0 else Color("fbfbfb")
			draw_circle(Vector2(-0.72 + i * 0.36, -0.24), 0.175, c)
			draw_rect(Rect2(-0.9 + i * 0.36, -0.74, 0.36, 0.5), c)
		draw_rect(Rect2(-0.9, -0.74, 1.8, 0.09), Color(1, 1, 1, 0.3))
		draw_set_transform(Vector2.ZERO)
		if label != "":
			var font := get_theme_default_font()
			var fs := int(clampf(s * 0.2, 13.0, 22.0))
			var at := Vector2(0, size.y / 2.0 + s * 0.5 - 2.0)
			draw_string_outline(font, at, label, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, 6, Color(0, 0, 0, 0.9))
			draw_string(font, at, label, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, Color.WHITE)

## The arrows beside the Garage's turntable and the track picture: a bold gold chevron with a
## dark edge that nudges the way it points (before the look pass: the text glyphs ◀ ▶).
class Chevron extends Control:
	var dir := 1
	var t := 0.0
	var btn: Button

	func _init(p_dir: int, p_btn: Button) -> void:
		dir = p_dir
		btn = p_btn
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(d: float) -> void:
		if is_visible_in_tree():
			t += d
			queue_redraw()

	func _draw() -> void:
		var s := minf(size.x, size.y)
		if s < 8.0:
			return
		var down: bool = btn != null and btn.button_pressed
		var over: bool = btn != null and btn.is_hovered()
		var o := size / 2.0 + Vector2(dir * (sin(t * 4.0) * s * 0.05 + (s * 0.06 if down else 0.0)), 0)
		var k := s * (0.34 if not over else 0.38)
		var pts := PackedVector2Array([o + Vector2(-dir * k * 0.45, -k), o + Vector2(dir * k * 0.55, 0), o + Vector2(-dir * k * 0.45, k)])
		draw_polyline(pts, Color(0, 0, 0, 0.9), s * 0.26, true)
		for p in pts:
			draw_circle(p, s * 0.13, Color(0, 0, 0, 0.9))
		var col := GOLD if not down else ACCENT
		draw_polyline(pts, col, s * 0.15, true)
		for p in pts:
			draw_circle(p, s * 0.075, col)
		draw_polyline(PackedVector2Array([pts[0] + Vector2(dir * s * 0.02, s * 0.03), pts[1] + Vector2(-dir * s * 0.05, 0)]), Color(1, 1, 1, 0.5), s * 0.035, true)

## A name on a dark, rough-ended strip: bold leaning gold letters (the shop's and the cups').
class NamePlate extends Control:
	const S = preload("res://scripts/games/road_rage/road_rage_style.gd")
	var word := ""
	var skull := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func say(p: String) -> void:
		word = p
		queue_redraw()

	func _draw() -> void:
		if word == "" or size.y < 8.0:
			return
		var h := size.y
		var fs := int(h * 0.66)
		while fs > 14 and S.wide(self, word, fs) > size.x - h * 1.1:
			fs -= 1
		var w := minf(S.wide(self, word, fs) + h * 0.9, size.x - h * 0.2)
		for k in 4:      # torn ends: four strips, none the same length
			var y := h * (0.06 + k * 0.22)
			var o := [0.0, 0.16, 0.05, 0.22][k] as float
			S.fill(self, S.strip(Rect2(h * o * 0.6, y, w - h * [0.12, 0.0, 0.2, 0.06][k], h * 0.235)), Color(0.02, 0.03, 0.07, 0.88))
		S.fill(self, S.strip(Rect2(0, h * 0.06, h * 0.09, h * 0.88)), S.RED)
		S.text(self, Vector2(h * 0.42, h * 0.5 + fs * 0.34), word, fs, S.GOLD if not skull else Color("b8ff8a"))

class Menu extends Base:
	const BAR := 96.0             # height of the bar across the top
	var stage: ColorRect          # what is behind the screens without a picture of their own
	var bars := {}                # screen id -> [TopBar, BackButton]
	var car_box: SubViewportContainer
	var car_icon: CarIcon
	var car_world = null          # the turntable's World (made when the Garage first opens)
	var car_i := 0                # what is on the turntable in the shop: this item ...
	var car_kind := "car"         # ... of this kind (Unlocks.KINDS)
	var kind_btns: Array = []
	var need_lbl: Label
	var car_name: NamePlate
	var car_btn: Button
	var car_arrows: Array = []
	var plates                    # T.Plates
	var wear                      # T.WearRows
	var play_btn: Button
	var race_btn: Button
	var duo_btn: Button
	var icons: HBoxContainer
	var hero: RoadArt
	var version_lbl: Label
	var title_lbl: Label
	var shelf                     # T.Shelf
	var cup_cards                 # T.RaceCards
	var cup_name: NamePlate
	var cup_info: Label
	var cup_pick := 0
	var rule_btn: Button
	var trial_info: RichTextLabel
	var pick_mode := "race"
	var track_cards               # T.RaceCards
	var painted: TextureRect
	var track_name: Label         # the region
	var arrows: Array = []
	var speed_btns: Array = []
	var starts := {}

	func accent() -> Color:
		return S.accent(_skull())

	func _skull() -> bool:
		return g != null and str(g.skin) == "voodoo"

	func thread_art() -> Control:
		return FlagArt.new()

	## A screen with the bar across its top: the way back, the screen's name, your coins.
	func _framed(id: String, type: String, head: String, coins: bool = true) -> Control:
		var scr := add_screen(id, type, null, false)
		var bar = T.TopBar.new()
		bar.head = head
		bar.coins = 0 if coins else -1
		scr.add_child(bar)
		var back = T.BackButton.new()
		back.word = kit.tr("Back").to_upper()
		back.tooltip_text = kit.tr("Back")
		back.pressed.connect(kit.back_screen)
		kit.role(back, "nav")
		scr.add_child(back)
		bars[id] = [bar, back]
		return scr

	func _go(word: String, cb: Callable, tint: Color = S.PLAY) -> Button:
		var b = S.RaceButton.make("go", kit.tr(word), cb)
		b.name = "Go"
		b.tint = tint
		kit.role(b, "dominant")
		return b

	func build_screens() -> void:
		stage = S.stage()
		add_child(stage)
		stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hero = RoadArt.new()
		hero.name = "Hero"
		var land := add_screen("landing", "landing", hero, false)
		land.add_child(hero)
		_bare(corner(land, "←", kit._on_hub_pressed))
		title_lbl = title(land, kit.tr("ROAD RAGE"))
		title_lbl.add_theme_color_override("font_color", GOLD)
		play_btn = _go("PLAY", _on_play)
		play_btn.name = "Play"
		land.add_child(play_btn)
		race_btn = S.RaceButton.make("side", kit.tr("Races").to_upper(), kit.go_screen.bind("modes"))
		kit.role(race_btn, "primary")
		land.add_child(race_btn)
		# with online play in the app the second button opens the ways to race friends; without it
		# (an older app) it stays the split screen it was
		var online: bool = g.has_online()
		duo_btn = S.RaceButton.make("side", kit.tr("Multiplayer").to_upper() if online else kit.tr("2 PLAYERS"), kit.go_screen.bind("multi") if online else _open_tracks.bind("versus"))
		kit.role(duo_btn, "primary")
		land.add_child(duo_btn)
		icons = HBoxContainer.new()
		icons.name = "Icons"
		icons.alignment = BoxContainer.ALIGNMENT_CENTER
		icons.add_theme_constant_override("separation", 28)
		icons.add_child(_bare(icon("🏆", kit.go_screen.bind("records"))))
		icons.add_child(_bare(icon("⚙", kit.go_screen.bind("options"))))
		var garage_btn := _bare(icon("", kit.go_screen.bind("garage")))
		garage_btn.name = "Garage"
		garage_btn.custom_minimum_size = Vector2(132, 96)
		car_icon = CarIcon.new()
		car_icon.label = kit.tr("Garage").to_upper()
		car_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		garage_btn.add_child(car_icon)
		car_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icons.add_child(garage_btn)
		# the Shop has its own door (owner 2026-12-26: "the store is NOT the garage")
		var shop_door := _bare(icon("", kit.go_screen.bind("shop")))
		shop_door.name = "Shop"
		shop_door.custom_minimum_size = Vector2(132, 96)
		var front := ShopIcon.new()
		front.label = kit.tr("Shop").to_upper()
		front.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shop_door.add_child(front)
		front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icons.add_child(shop_door)
		land.add_child(icons)
		version_lbl = Label.new()
		version_lbl.name = "Version"
		version_lbl.text = "TEST v" + str(g.BUILD)
		var cat = g.get_node_or_null("/root/Catalog")
		version_lbl.visible = cat != null and cat.has_method("get_game") and int(cat.get_game("road_rage").get("version", 0)) < int(float(g.BUILD))
		version_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		version_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		version_lbl.add_theme_font_size_override("font_size", 20)
		version_lbl.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
		version_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
		version_lbl.add_theme_constant_override("outline_size", 5)
		land.add_child(version_lbl)

		# the turntable stands behind both the Garage and the Shop
		car_box = SubViewportContainer.new()
		car_box.stretch = true
		car_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		car_box.visible = false
		add_child(car_box)
		move_child(car_box, stage.get_index() + 1)

		# GARAGE: your kart, and four rows ‹ › through what you own
		var gar := _framed("garage", "setup", kit.tr("Garage").to_upper())
		wear = T.WearRows.new()
		wear.on_step = _step_worn
		gar.add_child(wear)

		# SHOP: everything there is to get, a page of plates at a time; the picked thing on the turntable, one button
		var shop := _framed("shop", "setup", kit.tr("Shop").to_upper())
		for kind in Unlocks.KINDS:
			var kb = S.RaceButton.make("bare", kit.tr(str(Unlocks.KIND_NAMES[kind])).to_upper(), _pick_kind.bind(kind))
			kit.role(kb, "choice")
			shop.add_child(kb)
			kind_btns.append(kb)
		plates = T.Plates.new()
		plates.on_pick = _pick_item
		plates.state = _item_state
		shop.add_child(plates)
		car_arrows = _arrow_pair(shop, _step_page)
		car_name = NamePlate.new()
		shop.add_child(car_name)
		need_lbl = _line(shop, 24, Color.WHITE)
		car_btn = _go("SELECT", _car_action)
		shop.add_child(car_btn)

		# RACES
		var modes := _framed("modes", "modes", kit.tr("Races").to_upper(), false)
		_panel(modes, kit.tr("Championship").to_upper(), ["cinder"], "cup", kit.go_screen.bind("cup"))
		_panel(modes, kit.tr("Single Race").to_upper(), ["windmill"], "flag", _open_tracks.bind("race"))
		_panel(modes, kit.tr("Time Trial").to_upper(), ["avalanche"], "clock", _open_tracks.bind("trial"))
		if online:
			var multi := _framed("multi", "modes", kit.tr("Multiplayer").to_upper(), false)
			_panel(multi, kit.tr("Same Screen").to_upper(), ["bamboo", "dunes"], "duo", _open_tracks.bind("versus"))
			_panel(multi, kit.tr("Host Online").to_upper(), ["midnight"], "host", _open_tracks.bind("online"))
			_panel(multi, kit.tr("Join Online").to_upper(), ["palmbay"], "join", Callable(g, "online_join"))

		# CHAMPIONSHIP: the shelf of trophies, the picked cup's races under it
		var cup := _framed("cup", "setup", kit.tr("Championship").to_upper(), false)
		shelf = T.Shelf.new()
		shelf.on_pick = _pick_cup
		cup.add_child(shelf)
		cup_name = NamePlate.new()
		cup.add_child(cup_name)
		cup_info = _line(cup, 24, Color.WHITE)
		cup_cards = T.RaceCards.new()
		cup.add_child(cup_cards)
		starts["cup"] = _go("START", _start_cup)
		cup.add_child(starts["cup"])

		# TRACK: a region's tracks as cards, ‹ › to the next region
		var trk := _framed("track", "setup", kit.tr("Track").to_upper(), false)
		arrows = _arrow_pair(trk, _step_region)
		track_name = _line(trk, 40, Color.WHITE)
		track_name.name = "Region"
		track_cards = T.RaceCards.new()
		track_cards.on_pick = _pick_card
		trk.add_child(track_cards)
		trk.add_child(_speed_button())
		rule_btn = S.RaceButton.make("side", "", _step_rule)
		rule_btn.name = "Rule"
		kit.role(rule_btn, "choice")
		trk.add_child(rule_btn)
		trial_info = RichTextLabel.new()      # Time Trial: the times to beat, in their ghosts' colors
		trial_info.bbcode_enabled = true
		trial_info.scroll_active = false
		trial_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		trial_info.add_theme_font_size_override("normal_font_size", 24)
		trial_info.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		trial_info.add_theme_constant_override("outline_size", 8)
		trk.add_child(trial_info)
		g.ghosts.arrived.connect(_ghosts_in)
		starts["track"] = _go("START", _start_track)
		trk.add_child(starts["track"])

	func _panel(scr: Control, word: String, tracks: Array, sign_: String, cb: Callable) -> void:
		var p = T.PicPanel.new()
		p.word = word
		p.tooltip_text = word
		p.pics = tracks.map(func(id): return T.pic("track_" + id))
		p.sign_ = sign_
		p.pressed.connect(cb)
		kit.role(p, "choice")
		scr.add_child(p)

	## ◀ ▶ beside a picture: bare, drawn chevrons.
	func _arrow_pair(on: Control, step: Callable) -> Array:
		var out: Array = []
		for d in [-1, 1]:
			var a := Button.new()
			a.tooltip_text = kit.tr("Previous") if d < 0 else kit.tr("Next")
			a.focus_mode = Control.FOCUS_NONE
			a.custom_minimum_size = Vector2(96, 96)
			_bare(a)
			var chev := Chevron.new(d, a)
			a.add_child(chev)
			chev.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			kit.role(a, "nav")
			a.pressed.connect(step.bind(d))
			on.add_child(a)
			out.append(a)
		return out

	func _line(on: Control, fs: int, col: Color) -> Label:
		var l: Label = kit.label("", fs, col, false, true)
		l.add_theme_font_override("font", S.font(l))
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		l.add_theme_constant_override("outline_size", 8)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.clip_text = true
		on.add_child(l)
		return l

	## Speed class: a word that steps Easy -> Normal -> Hard (remembered; also in Options).
	func _speed_button() -> Button:
		var b = S.RaceButton.make("side", "", _step_speed)
		b.name = "Speed"
		kit.role(b, "choice")
		speed_btns.append(b)
		return b

	func _bare(b: Button) -> Button:
		var none := StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(st, none)
		b.add_theme_font_size_override("font_size", 50)
		b.add_theme_color_override("font_hover_color", GOLD)
		b.add_theme_color_override("font_pressed_color", ACCENT)
		b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		b.add_theme_constant_override("outline_size", 10)
		return b

	func _can_resume() -> bool:
		return kit.cfg.has("save_path") and FileAccess.file_exists(str(kit.cfg.save_path))

	func _on_play() -> void:
		if _can_resume():
			kit._on_resume()
		else:
			kit.play_now(Callable(g, "start_last"))

	func _open_tracks(mode: String) -> void:
		pick_mode = mode
		kit.go_screen("track")

	# ---------- cups and tracks ----------

	func _pick_cup(i: int) -> void:
		cup_pick = i
		if g.cup_open(cup_pick):
			g.prefs.cup = cup_pick
			g.save_prefs()
		_refresh_picks()

	func _step_cup(d: int) -> void:
		_pick_cup(posmod(cup_pick + d, Tracks.CUPS.size()))

	func _step_rule() -> void:
		g.prefs.rule = "ko" if str(g.prefs.rule) != "ko" else "race"
		g.save_prefs()
		_refresh_picks()

	func _ghosts_in(track: String) -> void:
		if track == str(Tracks.TRACKS[clampi(int(g.prefs.track), 0, Tracks.count() - 1)].id):
			_refresh_picks()

	## The groups the Track screen shows: each region with the tracks of its cup (same order as CUPS), then the long tours.
	const REGIONS := [{"name": "Countryside"}, {"name": "Beach"}, {"name": "Desert"}, {"name": "Sakura"}, {"name": "Rome"},
		{"name": "Snow"}, {"name": "City"}, {"name": "Lava"}, {"name": "The Sky"}]
	static func groups() -> Array:
		var out: Array = []
		for i in REGIONS.size():
			out.append({"name": REGIONS[i].name, "tracks": Tracks.CUPS[i].tracks})
		out.append({"name": "Grand Tours", "tracks": Tracks.TOURS})
		out.append({"name": "Mountains", "tracks": Tracks.CUPS[10].tracks})      # the second season (2026-12-28)
		out.append({"name": "Marathons", "tracks": Tracks.CUPS[11].tracks})
		return out

	func _group_of(ti: int) -> int:
		var all := groups()
		for i in all.size():
			if ti in all[i].tracks:
				return i
		return 0

	func _set_track(ti: int) -> void:
		g.prefs.track = ti
		g.save_prefs()
		_refresh_picks()

	func _step_track(d: int) -> void:
		_set_track(posmod(int(g.prefs.track) + d, Tracks.count()))

	func _step_region(d: int) -> void:
		var all := groups()
		_set_track(int(all[posmod(_group_of(int(g.prefs.track)) + d, all.size())].tracks[0]))

	func _pick_card(i: int) -> void:
		_set_track(int(groups()[_group_of(int(g.prefs.track))].tracks[i]))

	func _step_speed() -> void:
		g.prefs.speed = (int(g.prefs.speed) + 1) % (3 if pick_mode == "online" else g.SPEED_NAMES.size())
		g.save_prefs()
		_refresh_picks()

	func _start_cup() -> void:
		kit.play_now(Callable(g, "start_gp").bind(cup_pick))

	func _start_track() -> void:
		if pick_mode == "online":
			g.online_host(int(g.prefs.track))   # the table's lobby opens (the kit hides Home under it)
			return
		kit.play_now(Callable(g, "start").bind(pick_mode, int(g.prefs.track)))

	func _refresh_picks() -> void:
		var c: Dictionary = Tracks.CUPS[cup_pick]
		var demo_lock: bool = cup_pick > 0 and HomeKit.demo("road_rage")
		var is_open: bool = g.cup_open(cup_pick) and not demo_lock
		var cups: Array = []
		for i in Tracks.CUPS.size():
			cups.append({"id": Tracks.CUPS[i].id, "open": g.cup_open(i) and not (i > 0 and HomeKit.demo("road_rage")), "place": g.cup_place(i)})
		shelf.show_cups(cups, cup_pick)
		cup_name.say(kit.tr(str(c.name)).to_upper())
		var place: int = g.cup_place(cup_pick)
		if not is_open:
			cup_info.text = "" if demo_lock else kit.tr("Finish in the top 3 of the %s") % kit.tr(str(Tracks.CUPS[cup_pick - 1].name))
		else:
			cup_info.text = kit.tr("Best: %s") % g.ordinal(place) if place < 9 else "%s  ·  %s" % [kit.tr("%d races") % (c.tracks as Array).size(), kit.tr("Coin Rush")]
		fit(cup_info, 26, cup_info.size.x - 12.0)
		cup_info.add_theme_color_override("font_color", S.GOLD if is_open and place < 9 else Color.WHITE)
		var races: Array = []
		for r in (c.tracks as Array).size():
			var one: Dictionary = Tracks.race_of(cup_pick, r)
			var bits: Array = [[kit.tr("%d laps") % int(one.laps), Color.WHITE]]
			if one.ko:
				bits.append([kit.tr("Knockout"), Color("ff8a70")])
			var mir: bool = one.mirror
			if mir:
				bits.append([kit.tr("Mirrored"), Color("9be8ff")])
			races.append({"track": int(c.tracks[r]), "name": kit.tr(str(Tracks.TRACKS[int(c.tracks[r])].name)), "tag": (kit.tr("Race %d") % (r + 1)).to_upper(), "mirror": mir, "bits": bits, "lock": not is_open})
		cup_cards.show_races(races, -1)
		(starts["cup"] as Button).disabled = not is_open and not demo_lock
		starts["cup"].say(kit.tr("Full game").to_upper() if demo_lock else kit.tr("START"))
		# ---- the Track screen
		var ti := clampi(int(g.prefs.track), 0, Tracks.count() - 1)
		var trial := pick_mode == "trial"
		var group: Dictionary = groups()[_group_of(ti)]
		track_name.text = kit.tr(str(group.name)).to_upper()
		var cards: Array = []
		for x in group.tracks:
			var t: Dictionary = Tracks.TRACKS[int(x)]
			var best: float = g.best_time(int(x))
			cards.append({"track": int(x), "name": kit.tr(str(t.name)), "bits": [[kit.tr("%d laps") % int(t.laps), Color.WHITE]] if not trial else [], "best": g.time_text(best) if best > 0.0 else "", "lock": g._demo_locked(int(x))})
		track_cards.show_races(cards, group.tracks.find(ti))
		speed_btns[0].visible = not trial      # one speed for everybody there
		rule_btn.visible = not trial
		trial_info.visible = trial
		rule_btn.say((kit.tr("Knockout") if str(g.prefs.rule) == "ko" else kit.tr("Laps")).to_upper(), kit.tr("Race type"))
		if trial:
			var tid := str(Tracks.TRACKS[ti].id)
			g.ghosts.fetch(tid)
			var parts: Array = []
			var own: float = g.best_time(ti)
			for kind in ["mine", "world", "dev"]:
				var ms: int = g.ghosts.best_ms(tid, kind)
				var secs: float = ms / 1000.0 if ms > 0 or kind != "mine" else own
				if secs > 0.0:
					parts.append("[color=#%s]%s  %s[/color]" % [(World.GHOST_COLORS[kind] as Color).to_html(false), {"mine": kit.tr("Your best"), "world": kit.tr("World"), "dev": kit.tr("Dev team")}[kind], g.time_text(secs)])
			trial_info.text = "[center]" + ("     ".join(PackedStringArray(parts)) if not parts.is_empty() else kit.tr("No time yet: set the first one")) + "[/center]"
		for b in speed_btns:
			b.say(kit.tr(str(g.SPEED_NAMES[mini(int(g.prefs.speed), 2 if pick_mode == "online" else 3)])).to_upper(), kit.tr("Race speed"))

	# ---------- the Garage and the Shop ----------

	func _open_garage() -> void:
		if car_world == null:
			var v := SubViewport.new()
			v.own_world_3d = true
			Warm.smooth(v)      # (until 2026-12-31: MSAA 2X everywhere)
			v.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
			# menus are drawn larger than their own units on big windows: draw the 3D view at the
			# screen's real size, or it shows as blocks (weak built-in chips: at its own size)
			var gpu := RenderingServer.get_video_adapter_name()
			var weak: bool = "Intel" in gpu and ("UHD" in gpu or "HD Graphics" in gpu)
			v.scaling_3d_scale = clampf(car_box.get_global_transform_with_canvas().get_scale().x * car_box.get_viewport().get_screen_transform().get_scale().x, 1.0, 1.0 if weak else 1.5)
			car_box.add_child(v)
			car_world = World.new()
			v.add_child(car_world)
			car_world.skin = str(g.skin)
		_show_look({})
		layout_extra(size)

	## Puts a look on the turntable: what is worn, and over it what is being tried.
	func _show_look(more: Dictionary) -> void:
		if car_world != null:
			var look: Dictionary = g.my_look(more)
			car_world.preview(look.car, look.col, look)
			_aim()

	## The kart stands left in the Garage, right in the Shop; upright it stands in the upper part.
	func _aim() -> void:
		var cam: Camera3D = car_box.get_child(0).get_camera_3d() if car_box.get_child_count() > 0 else null
		if cam == null:
			return
		var wide := size.x > size.y * 1.1
		var shop := str(kit.current_screen()) == "shop"
		var asp := size.x / maxf(size.y, 1.0)
		cam.keep_aspect = Camera3D.KEEP_HEIGHT if wide else Camera3D.KEEP_WIDTH
		cam.fov = (40.0 if not shop else 47.0) if wide else 40.0
		var mid := 0.0
		if not wide:      # the kart stands in the band between the bar and what is below it, all of it in sight
			var low: float = (car_name.position.y if shop else wear.position.y) - 8.0
			var band := maxf(low - BAR, 60.0) / size.y
			mid = 1.0 - 2.0 * (BAR + (low - BAR) * 0.54) / size.y
			cam.fov = maxf(40.0, rad_to_deg(2.0 * atan(1.75 * asp / band / 7.0)))
		var half := 7.0 * tan(deg_to_rad(cam.fov / 2.0))      # half of what is seen at the kart, along the kept side
		cam.h_offset = half * asp * (0.42 if not shop else -0.5) if wide else 0.0
		cam.v_offset = half * -0.04 if wide else 0.0
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE if wide else Camera3D.PROJECTION_FRUSTUM
		if not wide:      # the lens is shifted, not the camera: moved this far it would stand under the floor
			cam.size = 2.0 * cam.near * tan(deg_to_rad(cam.fov / 2.0))
			cam.frustum_offset = Vector2(0, -cam.size / asp / 2.0 * mid)

	func _worn_refresh() -> void:
		var names := {}
		var ids := {}
		for kind in Unlocks.KINDS:
			var own := _owned(kind)
			var id: String = g.worn(kind)
			var at := maxi(0, own.find(id))
			ids[kind] = id
			names[kind] = [kit.tr(str(Unlocks.KIND_NAMES[kind])), _item_name(kind, id), own.size(), at]
		wear.names = names
		wear.ids = ids
		wear.paint = g.paint_i()

	func _item_name(kind: String, id: String) -> String:
		var nm := str(Unlocks.item(kind, id).name)
		return kit.tr(nm) if nm != "" else kit.tr("Paint %d") % (int(id.trim_prefix("p")) + 1)

	func _owned(kind: String) -> Array:
		var out: Array = []
		for it in Unlocks.list(kind):
			if g.owns(kind, str(it.id)):
				out.append(str(it.id))
		return out

	func _step_worn(kind: String, d: int) -> void:
		var own := _owned(kind)
		if own.size() < 2:
			return
		g.choose(kind, own[posmod(own.find(g.worn(kind)) + d, own.size())])
		_worn_refresh()
		_show_look({})

	func _pick_kind(kind: String) -> void:
		car_kind = kind
		var all: Array = Unlocks.wares(kind)
		car_i = 0
		for i in all.size():      # opens at the first thing that can be got and is not theirs yet
			if all[i].has("price") and not g.owns(kind, str(all[i].id)):
				car_i = i
				break
		plates.kind = kind
		plates.open_at(car_i)
		_refresh_garage()

	func _step_car(d: int) -> void:
		car_i = posmod(car_i + d, Unlocks.wares(car_kind).size())
		plates.open_at(car_i)
		_refresh_garage()

	func _step_page(d: int) -> void:
		plates.page = posmod(plates.page + d, plates.pages())
		plates.queue_redraw()

	func _pick_item(i: int) -> void:
		car_i = i
		plates.pick = i
		_refresh_garage()

	func _item_state(i: int) -> String:
		var it: Dictionary = Unlocks.wares(car_kind)[i]
		if g.owns(car_kind, str(it.id)):
			return "own"
		return "earn" if it.has("need") else ("free" if HomeKit.full_access() else "buy")

	## The one button: BUY (when it can be afforded), GET IT (a subscriber), or nothing to do. Something with a price that
	## is out of reach opens the hub's offer. What is theirs already is changed in the Garage, not here.
	func _car_action() -> void:
		var id := str(Unlocks.wares(car_kind)[car_i].id)
		if not g.owns(car_kind, id) and not g.buy(car_kind, id):
			kit.open_help_offer()
		_refresh_garage()

	func _refresh_garage() -> void:
		var all: Array = Unlocks.wares(car_kind)
		var it: Dictionary = all[car_i]
		var id := str(it.id)
		for i in kind_btns.size():
			kind_btns[i].on = Unlocks.KINDS[i] == car_kind
			kind_btns[i].queue_redraw()
		if str(kit.current_screen()) == "shop":
			_show_look({car_kind: id})
		_worn_refresh()
		for id_ in bars:
			if bars[id_][0].coins >= 0:
				bars[id_][0].coins = g.coins()
				bars[id_][0].queue_redraw()
		car_name.say(_item_name(car_kind, id).to_upper())
		var st := _item_state(car_i)
		var word: String = {"own": kit.tr("Already yours"), "free": kit.tr("Get it"), "earn": kit.tr("Earn it")}.get(st, kit.tr("Buy"))
		car_btn.say(word.to_upper() if st != "buy" else "%s  %d" % [word.to_upper(), int(it.price)], "", "coin" if st == "buy" else "")
		car_btn.disabled = st in ["own", "earn"] or (st == "buy" and g.coins() < int(it.price) and not HomeKit.can_offer())
		car_btn.tint = S.PLAY if st != "buy" else S.GOLD
		car_btn.queue_redraw()
		match st:
			"earn": need_lbl.text = "★ " + g.need_text(it.need)
			"own": need_lbl.text = kit.tr("In your garage")
			"free": need_lbl.text = kit.tr("Free with your subscription")
			_: need_lbl.text = kit.tr("%d coins to go") % (int(it.price) - g.coins()) if g.coins() < int(it.price) else ""
		fit(need_lbl, 26, need_lbl.size.x - 12.0)

	## F9 in the Garage or the Shop: a subscriber sees both as a free player does, and pays with coins (F9 again: back).
	## It can only take something away, so it needs no lock. (owner 2026-12-26: "how do i tell if the prices are ok?")
	func _unhandled_key_input(e: InputEvent) -> void:
		if not (e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_F9) or str(kit.current_screen()) not in ["garage", "shop"]:
			return
		HomeKit.access_test = -1 if HomeKit.access_test == 0 else 0
		for id in ["garage", "shop"]:
			bars[id][0].head = kit.tr("Garage" if id == "garage" else "Shop").to_upper() + (" · " + kit.tr("Free player").to_upper() if HomeKit.access_test == 0 else "")
		_pick_kind(car_kind)
		_show_look({} if str(kit.current_screen()) == "garage" else {car_kind: str(Unlocks.wares(car_kind)[car_i].id)})

	func _process(dt: float) -> void:
		var id := str(kit.current_screen()) if kit != null else ""
		var show: bool = id in ["garage", "shop"] and is_visible_in_tree()
		car_box.visible = show
		stage.visible = not show and id not in ["", "landing"]
		if car_world != null and show:
			car_world.turn(dt)

	func refresh() -> void:
		if car_icon != null and g != null:
			car_icon.col = Unlocks.color(g.paint_i())
		var resume := _can_resume()
		var key := "resume_text" if resume else "play_sub"
		play_btn.say(kit.tr("RESUME") if resume else kit.tr("PLAY"), str(kit.cfg[key].call()) if kit.cfg.has(key) else "")

	func on_screen(id: String) -> void:
		super(id)
		_dress()
		if id == "landing":
			refresh()
		elif id == "garage":
			_open_garage()
			_refresh_garage()
		elif id == "shop":
			_open_garage()
			_pick_kind(car_kind)
		elif id == "cup" and g != null:
			cup_pick = clampi(int(g.prefs.cup), 0, Tracks.CUPS.size() - 1)
			_refresh_picks()
		elif g != null:
			_refresh_picks()
		_refresh_garage()

	## The skin's colours on every drawn part.
	func _dress() -> void:
		var sk := _skull()
		var set_ = get_node_or_null("/root/Settings")
		var still: bool = set_ != null and "reduce_motion" in set_ and set_.reduce_motion
		S.tint_stage(stage, Color("2f66b8"), sk, still)
		for part in [shelf, cup_cards, track_cards, plates, wear, race_btn, duo_btn, cup_name, car_name] + kind_btns + speed_btns + [rule_btn]:
			part.skull = sk
		for id in bars:
			for x in bars[id]:
				x.skull = sk
				x.queue_redraw()
		for id in ["modes", "multi"]:
			if screens.has(id):
				for c in screens[id].get_children():
					if c is T.PicPanel:
						c.skull = sk

	func layout_extra(s: Vector2) -> void:
		var wide := s.x > s.y * 1.1
		car_box.position = Vector2.ZERO
		car_box.size = s
		hero.position = Vector2.ZERO
		hero.size = s
		_place_landing(s, wide)
		for id in bars:
			var bar = bars[id][0]
			var back = bars[id][1]
			bar.position = Vector2.ZERO
			bar.size = Vector2(s.x, BAR)
			back.position = Vector2.ZERO
			back.word = kit.tr("Back").to_upper()
			back.size = Vector2(212.0 if wide else 176.0, BAR)
			if not wide and bar.tight(s.x, back.size.x - BAR * S.LEAN):      # a long title: the arrow alone says it
				back.word = ""
				back.size.x = 96.0
			back.queue_redraw()
			bar.back_w = back.size.x - BAR * S.LEAN
			bar.place()
		var m := 36.0 if wide else 20.0
		var goh := clampf(s.y * 0.14, 98.0, 106.0)      # 48 dp at the least
		var gow := minf(s.x - m * 2.0, 460.0 if wide else 680.0)
		var foot := s.y - goh - (26.0 if wide else 34.0)       # where the big button stands
		# ---- Races / Multiplayer: three slanted photos
		for id in ["modes", "multi"]:
			if not screens.has(id):
				continue
			var ps: Array = screens[id].get_children().filter(func(c): return c is T.PicPanel)
			var top := BAR + 28.0
			var room := Vector2(s.x - m * 2.0, s.y - top - 30.0)
			for i in ps.size():
				if wide:
					var k: float = room.y * ps[i].lean
					var w := (room.x - k - 18.0 * (ps.size() - 1)) / ps.size()
					ps[i].position = Vector2(m + k / 2.0 + i * (w + 18.0), top)
					ps[i].size = Vector2(w, room.y)
				else:
					var h := (room.y - 20.0 * (ps.size() - 1)) / ps.size()
					ps[i].position = Vector2(m + h * ps[i].lean / 2.0, top + i * (h + 20.0))
					ps[i].size = Vector2(room.x - h * ps[i].lean, h)
		# ---- Championship
		var st: Control = starts["cup"]
		st.size = Vector2(gow, goh)
		st.position = Vector2(s.x - gow - m if wide else (s.x - gow) / 2.0, foot)
		shelf.position = Vector2(m, BAR + 26.0)
		shelf.size = Vector2(s.x - m * 2.0, s.y * 0.27 if wide else s.y * 0.27)
		var y: float = shelf.position.y + shelf.size.y + (16.0 if wide else 22.0)
		if wide:      # the cup's name stands beside START, the cards have the middle
			cup_cards.position = Vector2(m, y)
			cup_cards.size = Vector2(s.x - m * 2.0, foot - y - 18.0)
			cup_name.position = Vector2(m, foot)
			cup_name.size = Vector2(s.x - gow - m * 3.0, goh * 0.6)
			cup_info.position = Vector2(m + 18.0, foot + goh * 0.62)
			cup_info.size = Vector2(s.x - gow - m * 3.0 - 18.0, goh * 0.38)
		else:
			cup_name.position = Vector2(m, y)
			cup_name.size = Vector2(s.x - m * 2.0, 64.0)
			cup_info.position = Vector2(m + 14.0, y + 66.0)
			cup_info.size = Vector2(s.x - m * 2.0 - 14.0, 36.0)
			cup_cards.position = Vector2(m, y + 112.0)
			cup_cards.size = Vector2(s.x - m * 2.0, foot - y - 112.0 - 22.0)
		cup_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		fit(cup_info, 26, cup_info.size.x - 12.0)
		# ---- Track
		var ry := BAR + 16.0
		track_name.position = Vector2(m + 100.0, ry)
		track_name.size = Vector2(s.x - (m + 100.0) * 2.0, 76.0)
		fit(track_name, 46, track_name.size.x - 20.0)
		var aw := minf(s.x / 2.0 - m - 48.0, 330.0)
		for i in 2:
			arrows[i].size = Vector2(96, 96)
			arrows[i].position = Vector2(s.x / 2.0 + (i * 2 - 1) * aw - 48.0, ry - 10.0)
		var opts: float = foot if wide else foot - 92.0
		st = starts["track"]
		st.size = Vector2(gow, goh)
		st.position = Vector2(s.x - gow - m if wide else (s.x - gow) / 2.0, foot)
		var ow := (s.x - gow - m * 3.0 - 16.0) / 2.0 if wide else (s.x - m * 2.0 - 12.0) / 2.0
		var oh := goh if wide else 76.0
		speed_btns[0].position = Vector2(m, opts)
		speed_btns[0].size = Vector2(ow, oh)
		rule_btn.position = Vector2(m + ow + (16.0 if wide else 12.0), opts)
		rule_btn.size = Vector2(ow, oh)
		trial_info.position = Vector2(m, opts + (goh / 2.0 - 20.0 if wide else 14.0))
		trial_info.size = Vector2(ow * 2.0 + 12.0, oh - 14.0)
		track_cards.position = Vector2(m, ry + 88.0)
		track_cards.size = Vector2(s.x - m * 2.0, opts - ry - 88.0 - 22.0)
		# ---- Garage
		if wide:
			var pw := clampf(s.x * 0.36, 400.0, 540.0)
			wear.position = Vector2(s.x - pw - m, BAR + 34.0)
			wear.size = Vector2(pw, s.y - BAR - 34.0 * 2.0)
		else:
			wear.position = Vector2(m, s.y * 0.5)
			wear.size = Vector2(s.x - m * 2.0, s.y * 0.5 - 40.0)
		# ---- Shop
		var gw: float
		var gx := m
		var gy: float
		var gh: float
		if wide:
			gw = s.x * 0.54 - m
			gy = BAR + 104.0
			gh = s.y - gy - 24.0
			plates.cols = 4
			plates.rows = 3
			var rx := gx + gw + 40.0
			var rw := s.x - rx - m
			car_btn.size = Vector2(rw, goh)
			car_btn.position = Vector2(rx, foot)
			need_lbl.position = Vector2(rx, foot - 48.0)
			need_lbl.size = Vector2(rw, 40.0)
			car_name.position = Vector2(rx, foot - 48.0 - 72.0)
			car_name.size = Vector2(rw, 66.0)
		else:
			gw = s.x - m * 2.0
			gy = s.y * 0.45
			gh = foot - gy - 18.0
			plates.cols = 4
			plates.rows = 3
			car_btn.size = Vector2(gow, goh)
			car_btn.position = Vector2((s.x - gow) / 2.0, foot)
			car_name.position = Vector2(m, gy - 74.0 - 40.0 - 66.0)
			car_name.size = Vector2(gw, 60.0)
			need_lbl.position = Vector2(m, gy - 74.0 - 40.0)
			need_lbl.size = Vector2(gw, 38.0)
		var ox := minf(m, 30.0)          # the arrows stand a little outside the plates
		var kw := (gw - (98.0 - ox) * 2.0) / 4.0
		for i in kind_btns.size():
			kind_btns[i].size = Vector2(kw, 98.0)
			kind_btns[i].position = Vector2(gx + 98.0 - ox + i * kw, gy - 100.0)
		for i in 2:
			car_arrows[i].custom_minimum_size = Vector2(98, 98)
			car_arrows[i].size = Vector2(98, 98)
			car_arrows[i].position = Vector2(gx - ox if i == 0 else gx + gw - 98.0 + ox, gy - 100.0)
		plates.position = Vector2(gx, gy)
		plates.size = Vector2(gw, gh)
		plates.place()
		plates.open_at(car_i)
		fit(need_lbl, 26, need_lbl.size.x - 12.0)
		_aim()

	func _place_landing(s: Vector2, wide: bool) -> void:
		# wide: the four stand close together, left of the front kart in the owner's picture (each 48 dp at the least)
		icons.add_theme_constant_override("separation", 0 if wide else 20)
		for i in icons.get_child_count():
			icons.get_child(i).custom_minimum_size = Vector2(98, 96) if wide else Vector2(112.0 if i < 2 else 132.0, 96)
		var cw := minf(s.x * 0.36, 480.0) if wide else minf(s.x - 48.0, 620.0)
		var x := s.x - cw - s.x * 0.06 if wide else (s.x - cw) / 2.0
		var y := s.y * 0.3 if wide else s.y * 0.5
		title_lbl.position = Vector2(130.0, 22.0)
		title_lbl.size = Vector2(s.x - 260.0, s.y * 0.17)
		version_lbl.position = Vector2(s.x - 136.0, 16.0)
		version_lbl.size = Vector2(120.0, 28.0)
		fit(title_lbl, int(s.y * 0.14), title_lbl.size.x)
		play_btn.position = Vector2(x, y)
		play_btn.size = Vector2(cw, 130)
		race_btn.position = Vector2(x, y + 148.0)
		race_btn.size = Vector2(cw / 2.0 - 8.0, 84)
		duo_btn.position = Vector2(x + cw / 2.0 + 8.0, y + 148.0)
		duo_btn.size = Vector2(cw / 2.0 - 8.0, 84)
		icons.position = Vector2(x, y + 244.0)
		icons.size = Vector2(cw, 96)
		title_lbl.visible = hero.pic == null   # the picture carries its own title
		if hero.pic != null:      # where the painted title is, for the layout check (nothing is drawn by this)
			if painted == null:
				painted = TextureRect.new()
				painted.name = "TitleArt"
				painted.mouse_filter = Control.MOUSE_FILTER_IGNORE
				title_lbl.get_parent().add_child(painted)
			var pr: Rect2 = hero.pic_rect()
			painted.position = pr.position + pr.size * Vector2(0.18, 0.08)
			painted.size = pr.size * Vector2(0.65, 0.3)
		if hero.pic != null:
			# The owner's picture: its title and karts stay clear. On a wide screen the buttons sit over the
			# empty road in its lower right corner, Records / Options in its lower left; upright, under it.
			var r: Rect2 = hero.pic_rect()
			if wide:
				cw = r.size.x * 0.29
				x = r.position.x + r.size.x * 0.685
				y = r.position.y + r.size.y * 0.63
				var ph := r.size.y * 0.17
				var sh := maxf(r.size.y * 0.115, 98.0)      # 48 dp at the least
				play_btn.position = Vector2(x, y)
				play_btn.size = Vector2(cw, ph)
				race_btn.position = Vector2(x, y + ph + 10.0)
				race_btn.size = Vector2(cw / 2.0 - 6.0, sh)
				duo_btn.position = Vector2(x + cw / 2.0 + 6.0, y + ph + 10.0)
				duo_btn.size = Vector2(cw / 2.0 - 6.0, sh)
				# on a small window the buttons keep their least height: stack by what they really got,
				# and lift the stack if it would leave the picture
				var real_ph := play_btn.size.y
				var real_sh := race_btn.size.y
				y = minf(y, r.end.y - real_ph - 10.0 - real_sh - 14.0)
				play_btn.position.y = y
				race_btn.position.y = y + real_ph + 10.0
				duo_btn.position.y = y + real_ph + 10.0
				icons.size = Vector2(392, 96)
				icons.position = Vector2(r.position.x + r.size.x * 0.02, r.end.y - 96.0 - r.size.y * 0.03)
			else:
				y = r.end.y + 16.0
				play_btn.position = Vector2(x, y)
				race_btn.position = Vector2(x, y + 148.0)
				duo_btn.position = Vector2(x + cw / 2.0 + 8.0, y + 148.0)
				icons.position = Vector2(x, y + 244.0)
		# The second word is the longer one (MULTIPLAYER): it gets the wider share.
		var gap := 14.0
		var rw := (cw - gap) * 0.4
		var bh := race_btn.size.y
		race_btn.position.x = x
		race_btn.size = Vector2(rw, bh)
		duo_btn.position.x = x + rw + gap
		duo_btn.size = Vector2(cw - gap - rw, bh)
