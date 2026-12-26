extends RefCounted

## Road Rage's menus, on the shared base menu_carousel.gd (games/road_rage/MENU_MAP.md):
## LANDING (PLAY, RACE, 2 PLAYERS, 🏆 ⚙) -> RACE (Grand Prix / Single Race / Time Trial) ->
## CUP (two cups) or TRACK (one track at a time, ◀ ▶) -> Start. 2 PLAYERS goes straight to TRACK.
## Records, Options, How to Play and Pause are the kit's own cards. Thread: a chequered flag.
## All art is drawn in code: the road to the horizon, the tracks' own maps, a trophy, a stopwatch.

const Base = preload("res://scripts/games/road_rage/menu_carousel.gd")
const Tracks = preload("res://scripts/games/road_rage/road_rage_tracks.gd")
const Cars = preload("res://scripts/games/road_rage/road_rage_cars.gd")
const World = preload("res://scripts/games/road_rage/road_rage_world.gd")   # the Garage's turntable
const ACCENT := Color("ff3b30")
const GOLD := Color("ffd23f")
const INK := Color("14121c")
const KARTS := [Color("e5392f"), Color("f5c518"), Color("3ed6a0"), Color("3aa0ff"), Color("a35bd6")]
const THEME_COLORS := {"meadow": [Color("4f9b3a"), Color("ffd9a0")], "desert": [Color("d9b36a"), Color("f7e3b0")], "snow": [Color("dfeaf5"), Color("6fa8dc")],
	"city": [Color("1d2038"), Color("ff3fa4")], "lava": [Color("7a1206"), Color("ffb02e")], "sky": [Color("8fc4f2"), Color("ffffff")],
	"japan": [Color("ffb7d0"), Color("d8342a")], "rome": [Color("d8c48a"), Color("f6efe0")], "tropical": [Color("1fb5c9"), Color("f2dfa6")],
	"mountain": [Color("5f8a52"), Color("f6f9ff")], "france": [Color("8a5fd0"), Color("ffe6c9")], "newyork": [Color("5a6a8a"), Color("ffd23f")],
	"egypt": [Color("e0bf78"), Color("2a6ab5")], "viral": [Color("2a1650"), Color("39ff14")]}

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
	static var _maps := {}   # track index -> PackedVector2Array in 0..1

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

	## A track's outline, fitted into 0..1 (cached).
	static func map_points(ti: int) -> PackedVector2Array:
		if _maps.has(ti):
			return _maps[ti]
		var t := Tracks.build(ti)
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for p in t.pos:
			lo = lo.min(Vector2(p.x, p.z))
			hi = hi.max(Vector2(p.x, p.z))
		var span := maxf(hi.x - lo.x, hi.y - lo.y)
		var off := (Vector2(span, span) - (hi - lo)) / 2.0
		var pts := PackedVector2Array()
		for i in range(0, t.n, 3):
			pts.append((Vector2(t.pos[i].x, t.pos[i].z) - lo + off) / span)
		pts.append(pts[0])
		_maps[ti] = pts
		return pts

	static func track_map(c: CanvasItem, ti: int, r: Rect2, width: float) -> void:
		var side := minf(r.size.x, r.size.y) - width * 2.0
		var o := r.position + (r.size - Vector2(side, side)) / 2.0
		var src: PackedVector2Array = map_points(ti)
		var pts := PackedVector2Array()
		for p in src:
			pts.append(o + p * side)
		var cols: Array = THEME_COLORS[str(Tracks.TRACKS[ti].theme)]
		# c.draw_polyline(pts, INK, width * 1.7)
		# c.draw_polyline(pts, cols[1], width * 1.25)
		# c.draw_polyline(pts, Color("4a4d5a"), width * 0.85)
		# c.draw_rect(Rect2(pts[0] - Vector2(width, width) * 0.6, Vector2(width, width) * 1.2), Color.WHITE)
		# the road with its kerb and a dashed middle, a shadow under it, a chequered start line
		var drop := PackedVector2Array()
		for p in pts:
			drop.append(p + Vector2(0, width * 0.5))
		c.draw_polyline(drop, Color(0, 0, 0, 0.35), width * 1.9, true)
		c.draw_polyline(pts, INK, width * 1.9, true)
		c.draw_polyline(pts, cols[1], width * 1.45, true)
		c.draw_polyline(pts, Color("4a4d5a"), width * 1.0, true)
		var dashes := PackedVector2Array()
		for i in range(0, pts.size() - 2, 4):
			dashes.append(pts[i])
			dashes.append(pts[i + 1])
		c.draw_multiline(dashes, Color(1, 1, 1, 0.75), maxf(1.0, width * 0.14))
		var along := (pts[1] - pts[0]).normalized()
		var across := Vector2(-along.y, along.x)
		for k in 4:
			for row in 2:
				var q := pts[0] + across * (k - 2.0) * width * 0.25 + along * (row - 1.0) * width * 0.25
				c.draw_colored_polygon(PackedVector2Array([q, q + across * width * 0.25, q + across * width * 0.25 + along * width * 0.25, q + along * width * 0.25]), Color.WHITE if (k + row) % 2 == 0 else INK)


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

## Door pictures: "trophy", "clock", "flag", or a cup's three tracks ("cup0" / "cup1").
class DoorArt extends Control:
	var kind := "trophy"
	var t := 0.0

	func _init(p_kind: String) -> void:
		kind = p_kind
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(d: float) -> void:
		if is_visible_in_tree():
			t += d
			queue_redraw()

	func _draw() -> void:
		var s := minf(size.x, size.y)
		if s < 8.0:
			return
		var o := size / 2.0
		match kind:
			"flag":
				Art.flag(self, Rect2(o - Vector2(s, s) / 2.0, Vector2(s, s)), t)
			"trophy":
				var bob := sin(t * 2.0) * s * 0.02
				var c := o + Vector2(0, bob)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.26, -s * 0.36), c + Vector2(s * 0.26, -s * 0.36), c + Vector2(s * 0.14, s * 0.06), c + Vector2(-s * 0.14, s * 0.06)]), GOLD)
				draw_arc(c + Vector2(-s * 0.26, -s * 0.2), s * 0.1, PI * 0.5, PI * 1.5, 10, GOLD, s * 0.04)
				draw_arc(c + Vector2(s * 0.26, -s * 0.2), s * 0.1, -PI * 0.5, PI * 0.5, 10, GOLD, s * 0.04)
				draw_rect(Rect2(c.x - s * 0.04, c.y + s * 0.06, s * 0.08, s * 0.16), GOLD.darkened(0.2))
				draw_rect(Rect2(c.x - s * 0.18, c.y + s * 0.22, s * 0.36, s * 0.1), GOLD.darkened(0.35))
				draw_rect(Rect2(c.x - s * 0.2, c.y - s * 0.32, s * 0.08, s * 0.3), Color(1, 1, 1, 0.5))
			"duo":
				# two karts side by side: one screen, two players
				for i in 2:
					var c := o + Vector2((i - 0.5) * s * 0.5, sin(t * 3.0 + i * 2.0) * s * 0.03)
					var col: Color = KARTS[i]
					draw_rect(Rect2(c.x - s * 0.2, c.y + s * 0.02, s * 0.08, s * 0.2), INK)
					draw_rect(Rect2(c.x + s * 0.12, c.y + s * 0.02, s * 0.08, s * 0.2), INK)
					draw_rect(Rect2(c.x - s * 0.14, c.y - s * 0.04, s * 0.28, s * 0.2), col)
					draw_rect(Rect2(c.x - s * 0.18, c.y - s * 0.16, s * 0.36, s * 0.05), col.darkened(0.2))
					draw_circle(c + Vector2(0, -s * 0.2), s * 0.08, col.lightened(0.2))
			"host", "join":
				# the world, with a flag planted on it (host) or an arrow flying in (join)
				var c := o + Vector2(0, s * 0.06)
				var r := s * 0.28
				draw_circle(c, r, Color("1d5fae"))
				draw_arc(c, r, 0.0, TAU, 32, Color("9be8ff"), maxf(2.5, s * 0.025))
				for k in [-0.5, 0.0, 0.5]:
					draw_line(c + Vector2(-r * sqrt(1.0 - k * k), r * k), c + Vector2(r * sqrt(1.0 - k * k), r * k), Color("9be8ff", 0.6), maxf(1.5, s * 0.012))
				var sw := absf(sin(t * 0.8))
				draw_arc(c, r, -PI / 2.0, PI / 2.0, 16, Color("9be8ff", 0.6), maxf(1.5, s * 0.012))
				draw_line(c + Vector2(r * (sw - 0.5), -r * 0.86), c + Vector2(r * (sw - 0.5), r * 0.86), Color("9be8ff", 0.6), maxf(1.5, s * 0.012))
				if kind == "host":
					Art.flag(self, Rect2(c + Vector2(-s * 0.16, -r - s * 0.34), Vector2(s * 0.4, s * 0.4)), t)
				else:
					var slide := fmod(t * 0.9, 1.0)
					var tip := c + Vector2(-r * 0.3, -r * 0.5) + Vector2(-s * 0.3, -s * 0.3) * (1.0 - slide)
					draw_line(tip + Vector2(-s * 0.16, -s * 0.16), tip, GOLD, maxf(3.0, s * 0.04))
					draw_colored_polygon(PackedVector2Array([tip + Vector2(s * 0.04, s * 0.04), tip + Vector2(-s * 0.1, 0), tip + Vector2(0, -s * 0.1)]), GOLD)
			"clock":
				draw_circle(o, s * 0.34, INK)
				draw_circle(o, s * 0.3, Color("f4f4f4"))
				draw_rect(Rect2(o.x - s * 0.05, o.y - s * 0.44, s * 0.1, s * 0.1), Color("c9ced6"))
				var a := t * 2.5 - PI / 2.0
				draw_line(o, o + Vector2(cos(a), sin(a)) * s * 0.24, ACCENT, maxf(3.0, s * 0.03))
				draw_line(o, o + Vector2(0, -s * 0.16), INK, maxf(3.0, s * 0.03))
			_:
				var cup := int(kind.substr(3))
				var ids: Array = Tracks.CUPS[cup].tracks
				var w := size.x / ids.size()
				for i in ids.size():
					Art.track_map(self, int(ids[i]), Rect2(i * w, sin(t * 2.0 + i) * 3.0, w, size.y), maxf(2.5, w * 0.035))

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

## One track, big: its map, slowly breathing.
class TrackArt extends Control:
	var track := 0
	var t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(d: float) -> void:
		if is_visible_in_tree():
			t += d
			queue_redraw()

	func _draw() -> void:
		if size.x < 8.0:
			return
		var cols: Array = THEME_COLORS[str(Tracks.TRACKS[track].theme)]
		var side := minf(size.x, size.y)
		var r := Rect2((size - Vector2(side, side)) / 2.0, Vector2(side, side))
		# draw_circle(size / 2.0, side * 0.5, Color(cols[0], 0.85))
		# a round badge in the track's own colours: a dark rim, the land, a paler ring of light inside it
		draw_circle(size / 2.0, side * 0.5, INK)
		draw_circle(size / 2.0, side * 0.475, cols[0])
		draw_arc(size / 2.0, side * 0.44, 0.0, TAU, 48, Color(cols[1], 0.35), side * 0.02, true)
		draw_arc(size / 2.0, side * 0.36, PI * 1.1, PI * 1.6, 16, Color(1, 1, 1, 0.12), side * 0.12, true)
		Art.track_map(self, track, r.grow(-side * 0.1), side * 0.035)
		# a dot doing laps
		var pts: PackedVector2Array = Art.map_points(track)
		var fi := fmod(t * 0.12, 1.0) * (pts.size() - 1)
		var inner := r.grow(-side * 0.1)
		var s2 := minf(inner.size.x, inner.size.y) - side * 0.07
		var o := inner.position + (inner.size - Vector2(s2, s2)) / 2.0
		var p := pts[int(fi)].lerp(pts[mini(int(fi) + 1, pts.size() - 1)], fi - int(fi))
		# draw_rect(Rect2(o + p * s2 - Vector2(side, side) * 0.025, Vector2(side, side) * 0.05), ACCENT)
		draw_circle(o + p * s2, side * 0.036, INK)
		draw_circle(o + p * s2, side * 0.028, Color.WHITE)
		draw_circle(o + p * s2, side * 0.019, ACCENT)

## The Garage's paints: a row of bare discs, the chosen one ringed. A tap picks.
class Swatches extends Control:
	var pick := 0
	var on_pick: Callable

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _cell() -> float:
		return size.x / Cars.PAINTS.size()

	func _draw() -> void:
		var c := _cell()
		var r := minf(c * 0.36, size.y * 0.4)
		for i in Cars.PAINTS.size():
			var o := Vector2((i + 0.5) * c, size.y / 2.0)
			if i == pick:
				draw_circle(o, r + 6.0, Color.WHITE)
				draw_circle(o, r + 2.5, INK)
			draw_circle(o, r, Cars.PAINTS[i])

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			var i := clampi(int(ev.position.x / _cell()), 0, Cars.PAINTS.size() - 1)
			if on_pick.is_valid():
				on_pick.call(i)
			accept_event()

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

class Menu extends Base:
	var car_box: SubViewportContainer
	var car_icon: CarIcon
	var car_world = null          # the turntable's World (made when the Garage first opens)
	var car_i := 0                # the vehicle on the turntable
	var car_name: Label
	var car_coins: Label
	var car_btn: Button
	var car_arrows: Array = []
	var swatches: Swatches
	var play_btn: Button
	var play_sub: Label
	var race_btn: Button
	var duo_btn: Button
	var icons: HBoxContainer
	var hero: RoadArt
	var title_lbl: Label
	var cup_doors: Array = []
	var cup_pick := 0
	var pick_mode := "race"
	var track_art: TrackArt
	var track_name: Label
	var arrows: Array = []
	var speed_btns: Array = []
	var starts := {}

	func accent() -> Color:
		return ACCENT

	func thread_art() -> Control:
		return FlagArt.new()

	func build_screens() -> void:
		hero = RoadArt.new()
		hero.name = "Hero"
		var land := add_screen("landing", "landing", hero, false)
		land.add_child(hero)
		_bare(corner(land, "←", kit._on_hub_pressed))
		title_lbl = title(land, kit.tr("ROAD RAGE"))
		title_lbl.add_theme_color_override("font_color", GOLD)
		play_btn = go_button("PLAY", _on_play, 130)
		play_btn.name = "Play"
		land.add_child(play_btn)
		play_sub = kit.label("", 22, INK, false, true)
		play_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		play_btn.add_child(play_sub)
		play_sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		play_sub.offset_top = -40
		play_sub.offset_bottom = -8
		race_btn = pill(kit.tr("Races").to_upper(), GOLD, 30, 84, false)
		kit.role(race_btn, "primary")
		race_btn.pressed.connect(kit.go_screen.bind("modes"))
		land.add_child(race_btn)
		# with online play in the app the second button opens the ways to race friends; without it
		# (an older app) it stays the split screen it was
		var online: bool = g.has_online()
		duo_btn = pill(kit.tr("Multiplayer").to_upper() if online else kit.tr("2 PLAYERS"), GOLD, 30, 84, false)
		kit.role(duo_btn, "primary")
		if online:
			duo_btn.pressed.connect(kit.go_screen.bind("multi"))
		else:
			duo_btn.pressed.connect(_open_tracks.bind("versus"))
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
		land.add_child(icons)

		# GARAGE: one vehicle on a turntable, ◀ ▶ through all sixteen, the paints under it, one button
		var gar := add_screen("garage", "setup")
		_bare(corner(gar, "←", kit.back_screen))
		title(gar, kit.tr("Garage").to_upper())
		car_box = SubViewportContainer.new()
		car_box.stretch = true
		car_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gar.add_child(car_box)
		for d in [-1, 1]:
			var a := Button.new()
			# a.text = "◀" if d < 0 else "▶"   (a font glyph; now a drawn chevron)
			a.tooltip_text = kit.tr("Previous") if d < 0 else kit.tr("Next")
			a.focus_mode = Control.FOCUS_NONE
			a.custom_minimum_size = Vector2(110, 110)
			_bare(a)
			var chev := Chevron.new(d, a)
			a.add_child(chev)
			chev.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			kit.role(a, "nav")
			a.pressed.connect(_step_car.bind(d))
			gar.add_child(a)
			car_arrows.append(a)
		car_name = kit.label("", 34, Color.WHITE, false, true)
		car_name.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		car_name.add_theme_constant_override("outline_size", 10)
		car_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		gar.add_child(car_name)
		car_coins = kit.label("", 30, GOLD, false, true)
		car_coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		gar.add_child(car_coins)
		swatches = Swatches.new()
		swatches.on_pick = _pick_paint
		gar.add_child(swatches)
		car_btn = go_button("SELECT", _car_action, 104.0)
		gar.add_child(car_btn)

		var modes := add_screen("modes", "modes")
		_bare(corner(modes, "←", kit.back_screen))
		title(modes, kit.tr("Races").to_upper())
		var row := door_row(modes)
		door(row, kit.tr("GRAND PRIX"), DoorArt.new("trophy"), kit.go_screen.bind("cup"))
		door(row, kit.tr("SINGLE RACE"), DoorArt.new("flag"), _open_tracks.bind("race"))
		door(row, kit.tr("TIME TRIAL"), DoorArt.new("clock"), _open_tracks.bind("trial"))

		if online:
			var multi := add_screen("multi", "modes")
			_bare(corner(multi, "←", kit.back_screen))
			title(multi, kit.tr("Multiplayer").to_upper())
			var mrow := door_row(multi)
			door(mrow, kit.tr("SAME SCREEN"), DoorArt.new("duo"), _open_tracks.bind("versus"))
			door(mrow, kit.tr("HOST ONLINE"), DoorArt.new("host"), _open_tracks.bind("online"))
			door(mrow, kit.tr("JOIN ONLINE"), DoorArt.new("join"), Callable(g, "online_join"))

		var cup := add_screen("cup", "setup")
		_bare(corner(cup, "←", kit.back_screen))
		title(cup, kit.tr("Cup").to_upper())
		var crow := door_row(cup)
		for i in Tracks.CUPS.size():
			cup_doors.append(door(crow, kit.tr(str(Tracks.CUPS[i].name)).to_upper(), DoorArt.new("cup%d" % i), _pick_cup.bind(i)))
		cup.add_child(_speed_button())
		starts["cup"] = go_button("START", _start_cup)
		cup.add_child(starts["cup"])

		var trk := add_screen("track", "setup")
		_bare(corner(trk, "←", kit.back_screen))
		title(trk, kit.tr("Track").to_upper())
		track_art = TrackArt.new()
		trk.add_child(track_art)
		for d in [-1, 1]:
			var a := Button.new()
			# a.text = "◀" if d < 0 else "▶"   (a font glyph; now a drawn chevron)
			a.tooltip_text = kit.tr("Previous") if d < 0 else kit.tr("Next")
			a.focus_mode = Control.FOCUS_NONE
			a.custom_minimum_size = Vector2(110, 110)
			_bare(a)
			var chev := Chevron.new(d, a)
			a.add_child(chev)
			chev.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			kit.role(a, "nav")
			a.pressed.connect(_step_track.bind(d))
			trk.add_child(a)
			arrows.append(a)
		track_name = kit.label("", 34, Color.WHITE, false, true)
		track_name.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		track_name.add_theme_constant_override("outline_size", 10)
		track_name.clip_text = true
		trk.add_child(track_name)
		trk.add_child(_speed_button())
		starts["track"] = go_button("START", _start_track)
		trk.add_child(starts["track"])

	## Speed class: a bare word that steps Easy -> Normal -> Hard (remembered; also in Options).
	func _speed_button() -> Button:
		var b := Button.new()
		b.name = "Speed"
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 72)
		_bare(b)
		b.add_theme_font_size_override("font_size", 30)
		b.add_theme_color_override("font_color", GOLD)
		kit.role(b, "choice")
		b.pressed.connect(_step_speed)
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

	func _pick_cup(i: int) -> void:
		cup_pick = i
		g.prefs.cup = i
		g.save_prefs()
		_refresh_picks()

	func _step_track(d: int) -> void:
		g.prefs.track = posmod(int(g.prefs.track) + d, Tracks.count())
		g.save_prefs()
		_refresh_picks()

	func _step_speed() -> void:
		g.prefs.speed = (int(g.prefs.speed) + 1) % 3
		g.save_prefs()
		_refresh_picks()

	func _start_cup() -> void:
		kit.play_now(Callable(g, "start_gp").bind(cup_pick))

	func _start_track() -> void:
		if pick_mode == "online":
			g.online_host(int(g.prefs.track))   # the table's lobby opens (the kit hides Home under it)
			return
		kit.play_now(Callable(g, "start").bind(pick_mode, int(g.prefs.track)))

	# ---------- the Garage ----------

	func _open_garage() -> void:
		if car_world == null:
			var v := SubViewport.new()
			v.own_world_3d = true
			v.msaa_3d = Viewport.MSAA_2X
			v.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
			# menus are drawn larger than their own units on big windows: draw the 3D view at the
			# screen's real size (one kart: cheap), or it shows as blocks
			v.scaling_3d_scale = clampf(car_box.get_global_transform_with_canvas().get_scale().x * car_box.get_viewport().get_screen_transform().get_scale().x, 1.0, 2.0)
			car_box.add_child(v)
			car_world = World.new()
			v.add_child(car_world)
			car_world.skin = str(g.skin)
		car_i = Cars.index_of(str(g.prefs.car))
		_refresh_garage()

	func _step_car(d: int) -> void:
		car_i = posmod(car_i + d, Cars.CARS.size())
		_refresh_garage()

	func _pick_paint(i: int) -> void:
		g.choose_paint(i)
		_refresh_garage()

	## The one button: BUY (when it can be afforded), SELECT, or nothing to do.
	func _car_action() -> void:
		var id := str(Cars.CARS[car_i].id)
		if g.owns(id):
			g.choose_car(id)
		else:
			g.buy(id)
		_refresh_garage()

	func _refresh_garage() -> void:
		var c: Dictionary = Cars.CARS[car_i]
		var id := str(c.id)
		swatches.pick = int(g.prefs.color)
		swatches.queue_redraw()
		if car_world != null:
			car_world.preview(id, Cars.paint(int(g.prefs.color)))
		car_coins.text = kit.tr("%d coins") % g.coins()
		car_name.text = kit.tr(str(c.name)) + "   %d / %d" % [car_i + 1, Cars.CARS.size()]
		var mine: bool = g.owns(id)
		car_btn.disabled = (mine and str(g.prefs.car) == id) or (not mine and g.coins() < int(c.price))
		if mine:
			car_btn.text = kit.tr("Chosen").to_upper() if str(g.prefs.car) == id else kit.tr("Select").to_upper()
		else:
			car_btn.text = kit.tr("BUY  %d") % int(c.price)

	func _process(dt: float) -> void:
		if car_world != null and car_box.is_visible_in_tree():
			car_world.turn(dt)

	func _refresh_picks() -> void:
		cup_pick = clampi(int(g.prefs.cup), 0, cup_doors.size() - 1)
		for i in cup_doors.size():
			mark(cup_doors[i], i == cup_pick)
		var ti := clampi(int(g.prefs.track), 0, Tracks.count() - 1)
		track_art.track = ti
		var line: String = kit.tr(str(Tracks.TRACKS[ti].name))
		if pick_mode == "trial" and g.best_time(ti) > 0.0:
			line += "   " + g.time_text(g.best_time(ti))
		track_name.text = line
		for b in speed_btns:
			b.text = "‹  " + kit.tr(str(g.SPEED_NAMES[int(g.prefs.speed)])).to_upper() + "  ›"

	func refresh() -> void:
		if car_icon != null and g != null:
			car_icon.col = Cars.paint(int(g.prefs.color))
		var resume := _can_resume()
		play_btn.text = kit.tr("RESUME") if resume else kit.tr("PLAY")
		var key := "resume_text" if resume else "play_sub"
		play_sub.text = str(kit.cfg[key].call()) if kit.cfg.has(key) else ""

	func on_screen(id: String) -> void:
		super(id)
		if id == "landing":
			refresh()
		elif id == "garage":
			_open_garage()
		elif g != null:
			_refresh_picks()

	func layout_extra(s: Vector2) -> void:
		var wide := s.x > s.y * 1.1
		hero.position = Vector2.ZERO
		hero.size = s
		var cw := minf(s.x * 0.36, 480.0) if wide else minf(s.x - 48.0, 620.0)
		var x := s.x - cw - s.x * 0.06 if wide else (s.x - cw) / 2.0
		var y := s.y * 0.3 if wide else s.y * 0.5
		title_lbl.position = Vector2(130.0, 22.0)
		title_lbl.size = Vector2(s.x - 260.0, s.y * 0.17)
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
		if hero.pic != null:
			# The owner's picture: its title and karts stay clear. On a wide screen the buttons sit over the
			# empty road in its lower right corner, Records / Options in its lower left; upright, under it.
			var r: Rect2 = hero.pic_rect()
			if wide:
				cw = r.size.x * 0.29
				x = r.position.x + r.size.x * 0.685
				y = r.position.y + r.size.y * 0.63
				var ph := r.size.y * 0.17
				var sh := r.size.y * 0.115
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
		# The second word is the longer one (MULTIPLAYER): it gets the wider share. A button is never
		# narrower than its word plus 48 of padding, so the word is shrunk first, then the size set again.
		var gap := 12.0
		var rw := (cw - gap) * 0.4
		var bh := race_btn.size.y
		race_btn.position.x = x
		duo_btn.position.x = x + rw + gap
		fit(race_btn, 30, rw - 52.0)
		fit(duo_btn, 30, cw - gap - rw - 52.0)
		race_btn.size = Vector2(rw, bh)
		duo_btn.size = Vector2(cw - gap - rw, bh)
		# setup slides: doors / the track picture in the middle, the speed word, then START
		# The flag sits in the top-right corner (as on the kit's cards): under the title it covered the doors on a wide screen.
		for id in screens:
			var th: Control = screens[id].get_node_or_null("Thread")
			if th != null:
				th.size = Vector2(72, 72)
				th.position = Vector2(s.x - 72.0 - maxf(24.0, s.x * 0.03), maxf(24.0, s.y * 0.05))
		var dw := minf(s.x - 220.0, 1000.0)
		for id in ["modes", "cup", "multi"]:
			if not screens.has(id):
				continue
			var doors: Control = screens[id].get_node_or_null("Doors")
			if doors != null:
				doors.size = Vector2(dw, s.y * 0.38)
				doors.position = Vector2((s.x - dw) / 2.0, s.y * 0.2)
				for b in doors.get_children():
					b.custom_minimum_size.y = s.y * 0.38
		var sw := minf(s.x * 0.4, 520.0)
		for id in ["cup", "track"]:
			var st: Control = starts[id]
			st.size = Vector2(sw, 104)
			st.position = Vector2((s.x - sw) / 2.0, s.y - 104.0 - s.y * 0.05)
			var sp: Control = screens[id].get_node_or_null("Speed")
			sp.size = Vector2(sw, 72)
			sp.position = Vector2((s.x - sw) / 2.0, st.position.y - 76.0)
		# the Garage: turntable in the middle, arrows beside it, name, paints, the button
		var cs := Vector2(minf(s.x * 0.5, s.y * 0.72), s.y * 0.4)
		car_box.size = cs
		car_box.position = Vector2((s.x - cs.x) / 2.0, s.y * 0.15)
		for i in 2:
			car_arrows[i].size = Vector2(110, 110)
			car_arrows[i].position = Vector2(s.x / 2.0 + (i * 2 - 1) * (cs.x * 0.5 + 70.0) - 55.0, s.y * 0.15 + cs.y / 2.0 - 55.0)
		car_name.size = Vector2(minf(s.x - 80.0, 900.0), 48)
		car_name.position = Vector2((s.x - car_name.size.x) / 2.0, s.y * 0.56)
		car_coins.size = Vector2(320, 44)
		car_coins.position = Vector2(s.x - 320.0 - 110.0 - maxf(24.0, s.x * 0.03), maxf(24.0, s.y * 0.05) + 14.0)
		var sww := minf(s.x - 120.0, 760.0)
		swatches.size = Vector2(sww, minf(72.0, s.y * 0.1))
		swatches.position = Vector2((s.x - sww) / 2.0, s.y * 0.655)
		car_btn.size = Vector2(sw, 104)
		car_btn.position = Vector2((s.x - sw) / 2.0, s.y - 104.0 - s.y * 0.05)
		var side := s.y * 0.4
		track_art.size = Vector2(side, side)
		track_art.position = Vector2((s.x - side) / 2.0, s.y * 0.17)
		for i in 2:
			arrows[i].size = Vector2(110, 110)
			arrows[i].position = Vector2(s.x / 2.0 + (i * 2 - 1) * (side * 0.5 + 100.0) - 55.0, s.y * 0.17 + side / 2.0 - 55.0)
		track_name.size = Vector2(minf(s.x - 80.0, 900.0), 48)
		track_name.position = Vector2((s.x - track_name.size.x) / 2.0, s.y * 0.17 + side + 4.0)
