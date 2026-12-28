extends RefCounted

## Road Rage: the drawn parts of the menu screens (2026-12-26, after the owner's reference pictures): the bar across
## the top, the slanted picture panels, the race cards with the track over a photo, the shelf of trophies, the shop's
## plates and the garage's rows. Each is one Control that finds out itself what was tapped.
## Pictures: games/road_rage/pics/ (tools/bake_road_rage.gd makes them with the game).

const S = preload("res://scripts/games/road_rage/road_rage_style.gd")
const Tracks = preload("res://scripts/games/road_rage/road_rage_tracks.gd")
const Unlocks = preload("res://scripts/games/road_rage/road_rage_unlocks.gd")
const PICS := "res://games/road_rage/pics/%s.webp"

static var _pics := {}
static var _maps := {}      # track index -> its outline in 0..1

static func pic(name: String) -> Texture2D:
	if not _pics.has(name):
		_pics[name] = load(PICS % name) if ResourceLoader.exists(PICS % name) else null
	return _pics[name]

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
	for i in range(0, t.n, 3 if t.n < 900 else 8):
		pts.append((Vector2(t.pos[i].x, t.pos[i].z) - lo + off) / span)
	pts.append(pts[0])
	_maps[ti] = pts
	return pts

## A picture filling any four-cornered shape: cut, never stretched. `zoom` > 1 looks closer, `cy` = which height of
## the picture stays in the middle.
static func photo(c: CanvasItem, tex: Texture2D, p: PackedVector2Array, tint: Color = Color.WHITE, zoom: float = 1.0, cy: float = 0.5, cx: float = 0.5) -> void:
	if tex == null:
		c.draw_colored_polygon(p, Color(0.1, 0.16, 0.28, tint.a))
		return
	var lo := p[0]
	var hi := p[0]
	for q in p:
		lo = lo.min(q)
		hi = hi.max(q)
	var ts := tex.get_size()
	var sz := hi - lo
	var k := maxf(sz.x / ts.x, sz.y / ts.y) * zoom
	var part := sz / (ts * k)
	var o := Vector2(clampf(cx - part.x / 2.0, 0.0, 1.0 - part.x), clampf(cy - part.y / 2.0, 0.0, 1.0 - part.y))
	var uv := PackedVector2Array()
	for q in p:
		uv.append(o + (q - lo) / sz * part)
	c.draw_colored_polygon(p, tint, uv, tex)

static func whole(c: CanvasItem, tex: Texture2D, r: Rect2, tint: Color = Color.WHITE) -> void:
	if tex == null:
		return
	var ts := tex.get_size()
	var k := minf(r.size.x / ts.x, r.size.y / ts.y)
	c.draw_texture_rect(tex, Rect2(r.get_center() - ts * k / 2.0, ts * k), false, tint)

static func outline_of(c: CanvasItem, ti: int, r: Rect2, w: float, mirror: bool = false, col: Color = Color.WHITE) -> void:
	var side := minf(r.size.x, r.size.y)
	var o := r.position + (r.size - Vector2(side, side)) / 2.0
	var pts := PackedVector2Array()
	for p in map_points(ti):
		pts.append(o + Vector2(1.0 - p.x if mirror else p.x, p.y) * side)
	c.draw_polyline(pts, Color(0.01, 0.02, 0.06, 0.8 * col.a), w * 2.3, true)
	c.draw_polyline(pts, col, w, true)
	var d := (pts[1] - pts[0]).normalized()
	var n := Vector2(-d.y, d.x)
	c.draw_line(pts[0] - n * w * 1.9, pts[0] + n * w * 1.9, S.RED, w * 1.1)

## The four bold corners round what is picked (gold).
static func corners(c: CanvasItem, r: Rect2, arm: float, w: float, col: Color) -> void:
	for sx in [0.0, 1.0]:
		for sy in [0.0, 1.0]:
			var p := r.position + r.size * Vector2(sx, sy)
			var dx := Vector2(arm if sx == 0.0 else -arm, 0)
			var dy := Vector2(0, arm if sy == 0.0 else -arm)
			var pts := PackedVector2Array([p + dx, p, p + dy])
			c.draw_polyline(pts, Color(0, 0, 0, 0.7), w + 4.0)
			c.draw_polyline(pts, col, w)

static func medal(c: Control, at: Vector2, r: float, place: int) -> void:
	var col: Color = [S.GOLD, Color("dfe6ee"), Color("e08a4a")][clampi(place - 1, 0, 2)]
	c.draw_circle(at, r * 1.16, Color(0.02, 0.03, 0.07, 0.9))
	c.draw_circle(at, r, col)
	c.draw_arc(at, r * 0.78, 0.0, TAU, 24, col.darkened(0.3), r * 0.1, true)
	S.text(c, at + Vector2(-r, r * 0.42), str(place), int(r * 1.15), Color("2a1c08"), r * 2.0, HORIZONTAL_ALIGNMENT_CENTER, 0)

# ---------- the top bar ----------

class TopBar extends Control:
	var head := ""
	var coins := -1
	var skull := false
	var back_w := 190.0
	var lbl := Label.new()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_color_override("font_color", Color.WHITE)
		lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.07, 0.9))
		add_child(lbl)

	## Lays the title out; called when the size, the title or the way back changes.
	func place() -> void:
		var h := size.y
		var x := back_w + h * 0.42
		var f: Font = S.font(self)
		var fs := int(h * 0.62)
		while fs > 16 and f.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > _room() - 6.0:
			fs -= 1
		lbl.text = head
		lbl.add_theme_font_override("font", f)
		lbl.add_theme_font_size_override("font_size", fs)
		lbl.add_theme_constant_override("outline_size", int(fs * 0.16))
		lbl.position = Vector2(x, 0)
		lbl.size = Vector2(_room(), h * 0.92)
		queue_redraw()

	func _room() -> float:
		return size.x - back_w - size.y * 0.42 - (24.0 if coins < 0 else 210.0)

	## Would the title have to shrink a lot beside a way back this wide?
	func tight(width: float, p_back: float) -> bool:
		var room := width - p_back - size.y * 0.42 - (24.0 if coins < 0 else 210.0)
		return S.wide(self, head, int(size.y * 0.62)) * 0.8 > room

	func _draw() -> void:
		var h := size.y
		var tone: Color = S.accent(skull)
		draw_rect(Rect2(0, 0, size.x, h), Color(0.035, 0.045, 0.11, 0.94))
		draw_rect(Rect2(0, h - 3.0, size.x, 3.0), Color(tone, 0.5))
		var x := back_w + h * 0.42
		S.fill(self, S.strip(Rect2(x + 4.0, h * 0.82, minf(S.wide(self, head, lbl.get_theme_font_size("font_size")), _room()), 5.0)), S.RED)
		if coins >= 0:
			var w := 186.0
			S.fill(self, S.strip(Rect2(size.x - w, 0, w, h - 3.0), true, false), Color("0b4a55") if not skull else Color("23401a"))
			S.fill(self, S.strip(Rect2(size.x - w, 0, 7.0, h - 3.0)), tone)
			S.coin(self, Vector2(size.x - w + h * 0.52, h * 0.49), h * 0.2)
			S.text(self, Vector2(size.x - w + h * 0.8, h * 0.63), str(coins), int(h * 0.38), Color.WHITE, w - h * 0.8 - 14.0)

## The bar's way back: the light blue end piece.
class BackButton extends Button:
	var word := ""
	var skull := false

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())

	func _draw() -> void:
		var h := size.y - 3.0
		var col: Color = S.accent(skull)
		if is_pressed():
			col = col.darkened(0.25)
		elif is_hovered():
			col = col.lightened(0.25)
		var r := Rect2(0, 0, size.x - h * S.LEAN, h)
		S.fill(self, S.strip(r, false, true), col.darkened(0.12), col)
		S.fill(self, S.strip(Rect2(r.end.x + 5.0, 0, 6.0, h)), Color(col, 0.55))
		var c := Vector2(h * 0.4, h * 0.5)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-h * 0.14, 0), c + Vector2(h * 0.1, -h * 0.2), c + Vector2(h * 0.1, h * 0.2)]), Color("04202a"))
		S.text(self, Vector2(h * 0.62, h * 0.63), word, int(h * 0.36), Color("04202a"), r.end.x - h * 0.62, HORIZONTAL_ALIGNMENT_LEFT, 0)

# ---------- picture panels (Races, Multiplayer) ----------

class PicPanel extends Button:
	var word := ""
	var pics: Array = []          # one picture, or several side by side
	var sign_ := ""               # what is drawn in the upper corner: cup / flag / clock / duo / host / join
	var skull := false
	var lean := 0.16
	var t := 0.0
	var hot := 0.0

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())

	func _process(d: float) -> void:
		if is_visible_in_tree():
			t += d
			hot = move_toward(hot, 1.0 if is_hovered() or is_pressed() else 0.0, d * 5.0)
			queue_redraw()

	func _draw() -> void:
		var k := size.y * lean
		var r := Rect2(0, 0, size.x, size.y)
		if r.size.x < 20.0:
			return
		draw_set_transform(Vector2(-k / 2.0, 0))      # it leans out of its box on both sides: neighbours' tap areas never overlap
		var tone: Color = S.accent(skull)
		S.fill(self, S.strip(Rect2(r.position + Vector2(-3, 7), r.size), true, true, lean), Color(0, 0, 0, 0.5))
		var n := pics.size()
		for i in n:
			var part := Rect2(r.size.x / n * i, 0, r.size.x / n + (0.0 if i == n - 1 else 0.5), size.y)
			S_photo(pics[i], S.strip(part, true, true, lean), 1.08 + 0.05 * sin(t * 0.35 + i) + hot * 0.06)
		# the lower part goes dark for the word
		var y := size.y * 0.42
		var k0 := (size.y - y) * lean
		draw_polygon(PackedVector2Array([Vector2(k0, y), Vector2(r.size.x + k0, y), Vector2(r.size.x, size.y), Vector2(0, size.y)]), PackedColorArray([Color(0.02, 0.03, 0.09, 0), Color(0.02, 0.03, 0.09, 0), Color(0.02, 0.03, 0.09, 0.95), Color(0.02, 0.03, 0.09, 0.95)]))
		S.outline(self, S.strip(r, true, true, lean), Color(1, 1, 1, 0.35).lerp(S.GOLD, hot), 2.0 + hot * 3.0)
		var fs := int(clampf(size.y * 0.13, 26.0, 60.0))
		var x := size.y * 0.13 * lean + 20.0
		fs = S.text(self, Vector2(x, size.y - fs * 0.7), word, fs, Color.WHITE, r.size.x - x - 8.0)
		S.fill(self, S.strip(Rect2(x, size.y - fs * 0.5, minf(S.wide(self, word, fs), r.size.x - 40.0) * (0.35 + 0.65 * hot), 5.0)), S.RED if hot < 0.5 else S.GOLD)
		_mark(Vector2(x + fs * 0.95, size.y - fs * 2.9), fs * 0.8, tone)

	func S_photo(tex, p: PackedVector2Array, zoom: float) -> void:
		preload("res://scripts/games/road_rage/road_rage_tiles.gd").photo(self, tex, p, Color.WHITE.darkened(0.0 if not is_pressed() else 0.25), zoom, 0.5, 0.7)

	func _mark(c: Vector2, r: float, tone: Color) -> void:
		match sign_:
			"cup":
				var tex: Texture2D = preload("res://scripts/games/road_rage/road_rage_tiles.gd").pic("cup_crown_gold")
				if tex != null:
					var h := minf(size.y * 0.4, 230.0)
					var w := h * tex.get_width() / tex.get_height()
					draw_texture_rect(tex, Rect2(c.x - r * 0.9, c.y + r * 0.9 - h, w, h), false)
			"flag":
				draw_line(c + Vector2(-r * 0.8, -r), c + Vector2(-r * 0.8, r), Color.WHITE, r * 0.16)
				for row in 3:
					for col in 4:
						var wave := sin(t * 5.0 + col * 0.9) * r * 0.08
						draw_rect(Rect2(c + Vector2(-r * 0.7 + col * r * 0.45, -r * 0.95 + row * r * 0.4 + wave), Vector2(r * 0.46, r * 0.41)), Color.WHITE if (row + col) % 2 == 0 else Color("14121c"))
			"clock":
				draw_circle(c, r, Color(0.02, 0.03, 0.07, 0.85))
				draw_arc(c, r * 0.88, 0.0, TAU, 32, Color.WHITE, r * 0.16, true)
				draw_rect(Rect2(c + Vector2(-r * 0.14, -r * 1.3), Vector2(r * 0.28, r * 0.26)), Color.WHITE)
				var a := t * 2.0 - PI / 2.0
				draw_arc(c, r * 0.6, -PI / 2.0, -PI / 2.0 + fmod(t * 2.0, TAU), 24, Color(S.RED, 0.8), r * 0.18, true)
				draw_line(c, c + Vector2.from_angle(a) * r * 0.66, Color.WHITE, r * 0.12, true)
			"duo":
				for i in 2:
					var o := c + Vector2((i * 1.5 - 0.55) * r, 0)
					draw_circle(o + Vector2(0, -r * 0.42), r * 0.38, [S.RED, S.GOLD][i])
					S.fill(self, PackedVector2Array([o + Vector2(-r * 0.42, 0), o + Vector2(r * 0.42, 0), o + Vector2(r * 0.6, r * 0.8), o + Vector2(-r * 0.6, r * 0.8)]), [S.RED, S.GOLD][i])
			"host", "join":
				draw_circle(c, r, Color(0.02, 0.12, 0.24, 0.9))
				draw_arc(c, r * 0.95, 0.0, TAU, 32, tone, r * 0.1, true)
				for k in [-0.5, 0.0, 0.5]:
					draw_line(c + Vector2(-r * sqrt(1.0 - k * k), r * k), c + Vector2(r * sqrt(1.0 - k * k), r * k), Color(tone, 0.6), r * 0.06)
				draw_line(c + Vector2(0, -r), c + Vector2(0, r), Color(tone, 0.6), r * 0.06)
				var o := c + Vector2(r * 0.85, r * 0.65)
				draw_circle(o, r * 0.52, S.GO if sign_ == "host" else S.GOLD)
				if sign_ == "host":
					draw_line(o - Vector2(r * 0.28, 0), o + Vector2(r * 0.28, 0), Color("06180e"), r * 0.15)
					draw_line(o - Vector2(0, r * 0.28), o + Vector2(0, r * 0.28), Color("06180e"), r * 0.15)
				else:
					draw_colored_polygon(PackedVector2Array([o + Vector2(-r * 0.2, -r * 0.3), o + Vector2(r * 0.32, 0), o + Vector2(-r * 0.2, r * 0.3)]), Color("2a1c08"))

# ---------- tap areas shared by the drawn grids ----------

class Tiles extends Control:
	var cells: Array = []         # Rect2 of each tile
	var over := -1
	var t := 0.0
	var on_pick: Callable
	var skull := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _ready() -> void:
		mouse_exited.connect(_left)
		resized.connect(place)

	func _left() -> void:
		over = -1

	func place() -> void:
		pass

	func hit(p: Vector2) -> int:
		for i in cells.size():
			if (cells[i] as Rect2).has_point(p):
				return i
		return -1

	func _process(d: float) -> void:
		if is_visible_in_tree():
			t += d
			queue_redraw()

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseMotion:
			over = hit(ev.position)
		elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
			var i := hit(ev.position)
			if i >= 0:
				picked(i, ev.position)
			accept_event()

	func picked(i: int, _at: Vector2) -> void:
		if on_pick.is_valid():
			on_pick.call(i)

# ---------- race cards (a cup's races, a region's tracks) ----------

## races: [{"track", "laps", "mirror", "ko", "tag", "name", "best", "lock"}]
class RaceCards extends Tiles:
	const T = preload("res://scripts/games/road_rage/road_rage_tiles.gd")
	var races: Array = []
	var pick := -1
	var cols := 0             # 0: as fits

	func show_races(p: Array, p_pick: int) -> void:
		races = p
		pick = p_pick
		place()

	func place() -> void:
		cells.clear()
		var n := races.size()
		if n == 0 or size.x < 20.0:
			return
		var wide := size.x > size.y * 1.25
		var c := cols
		if c == 0:
			if n > 4:
				c = 5 if size.x > size.y * 2.4 else 3
			else:
				c = n if wide else (1 if n < 4 or size.y > size.x else 2)
		var rows := ceili(n / float(c))
		var gap := 16.0
		var w := (size.x - gap * (c - 1)) / c
		var h := (size.y - gap * (rows - 1)) / rows
		w = minf(w, h * 1.9) if rows == 1 else w
		for i in n:
			var in_row := mini(c, n - (i / c) * c)
			var x0 := (size.x - in_row * w - (in_row - 1) * gap) / 2.0
			cells.append(Rect2(x0 + (i % c) * (w + gap), (i / c) * (h + gap), w, h))

	func _draw() -> void:
		var tone: Color = S.accent(skull)
		for i in mini(races.size(), cells.size()):
			var r: Rect2 = cells[i]
			var it: Dictionary = races[i]
			var ti := int(it.track)
			var small := r.size.y < 150.0 and r.size.x < 260.0
			var on := i == pick
			var hot := over == i
			var lock: bool = it.get("lock", false)
			var box := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
			draw_rect(Rect2(r.position + Vector2(0, 5), r.size).grow(1.0), Color(0, 0, 0, 0.5))
			T.photo(self, T.pic("track_" + str(Tracks.TRACKS[ti].id)), box, Color(0.42, 0.42, 0.5) if lock else (Color.WHITE if hot or on or pick < 0 else Color(0.8, 0.8, 0.86)), 1.12 if hot else 1.04, 0.48)
			var foot := clampf(r.size.y * 0.32, 40.0, 84.0)
			draw_polygon(PackedVector2Array([Vector2(r.position.x, r.end.y - foot * 2.0), Vector2(r.end.x, r.end.y - foot * 2.0), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([Color(0.02, 0.03, 0.09, 0), Color(0.02, 0.03, 0.09, 0), Color(0.02, 0.03, 0.09, 0.96), Color(0.02, 0.03, 0.09, 0.96)]))
			# the way it runs, in white over the picture
			var mw := minf((r.size.y - foot) * 0.86, r.size.x * 0.84)
			var at := Rect2(r.position.x + r.size.x * 0.5 - mw / 2.0, r.position.y + (r.size.y - foot - mw) * 0.62, mw, mw)
			if r.size.x > r.size.y * 2.1:
				at.position.x = r.end.x - mw - 20.0
			T.outline_of(self, ti, at, clampf(mw * 0.03, 2.5, 6.0), it.get("mirror", false), Color(1, 1, 1, 0.96 if not lock else 0.5))
			# the yellow tag
			var tag := str(it.get("tag", ""))
			if tag != "":
				var tf := int(clampf(r.size.y * 0.1, 13.0, 22.0))
				var tw := S.wide(self, tag, tf) + 22.0
				S.fill(self, S.strip(Rect2(r.position.x, r.position.y, tw, tf * 1.5), false, true), S.GOLD)
				S.text(self, r.position + Vector2(8, tf * 1.14), tag, tf, Color("1c1405"), -1.0, HORIZONTAL_ALIGNMENT_LEFT, 0)
			var fs := int(clampf(foot * 0.42, 15.0, 30.0))
			var name_w := r.size.x - 24.0
			if small:
				S.text(self, Vector2(r.position.x + 10.0, r.end.y - fs * 0.5), str(it.name), fs, Color.WHITE, name_w)
				var bits: Array = it.get("bits", [])
				if bits.size() > 1:      # no room for the laps: only what is special about it
					S.text(self, Vector2(r.position.x + 10.0, r.end.y - fs * 1.75), str(bits[1][0]), 14, bits[1][1], r.size.x - 20.0)
			else:
				S.text(self, Vector2(r.position.x + 14.0, r.end.y - fs * 1.32), str(it.name), fs, Color.WHITE, name_w)
				# laps, what kind of race, the best time
				var y := r.end.y - fs * 0.38
				var f2 := int(fs * 0.68)
				var x := r.position.x + 14.0
				for bit in it.get("bits", []):
					S.text(self, Vector2(x, y), str(bit[0]), f2, bit[1])
					x += S.wide(self, str(bit[0]), f2) + f2
				if str(it.get("best", "")) != "":
					S.text(self, Vector2(r.position.x + r.size.x * 0.5, y), str(it.best), f2, S.GOLD, r.size.x * 0.5 - 14.0, HORIZONTAL_ALIGNMENT_RIGHT)
			if lock and not small:
				S.lock(self, r.get_center() - Vector2(0, foot * 0.4), minf(r.size.y * 0.13, 34.0), Color.WHITE)
			draw_rect(r, Color(1, 1, 1, 0.28) if not on else Color.WHITE, false, 2.0 if not on else 5.0)
			if on:
				draw_rect(r.grow(5.0), Color(tone, 0.5 + 0.3 * sin(t * 4.0)), false, 3.0)
			elif hot:
				draw_rect(r, S.GOLD, false, 4.0)

# ---------- the trophies ----------

## cups: [{"id", "open", "place"}]; the picked one stands taller in a cone of light.
class Shelf extends Tiles:
	const T = preload("res://scripts/games/road_rage/road_rage_tiles.gd")
	var cups: Array = []
	var pick := 0
	var pop := 0.0

	func show_cups(p: Array, p_pick: int) -> void:
		if p_pick != pick:
			pop = 1.0
		cups = p
		pick = p_pick
		place()

	func place() -> void:
		cells.clear()
		var n := cups.size()
		if n == 0 or size.x < 20.0:
			return
		var rows := 1 if size.x > size.y * 2.6 else 2
		var c := ceili(n / float(rows))
		for i in n:
			cells.append(Rect2((i % c) * size.x / c, (i / c) * size.y / rows, size.x / c, size.y / rows))

	func _process(d: float) -> void:
		pop = maxf(0.0, pop - d * 3.0)
		super(d)

	func _draw() -> void:
		var tone: Color = S.accent(skull)
		var rows := {}
		for r in cells:
			rows[r.end.y] = r
		for y in rows:      # the shelves: a lit edge of glass
			var yy: float = float(y) - 10.0
			draw_rect(Rect2(0, yy, size.x, 9.0), Color(0.1, 0.17, 0.3, 0.9))
			draw_rect(Rect2(0, yy, size.x, 2.0), Color(tone, 0.8))
		for i in mini(cups.size(), cells.size()):
			var r: Rect2 = cells[i]
			var it: Dictionary = cups[i]
			var on := i == pick
			var foot := Vector2(r.get_center().x, r.end.y - 9.0)
			if on:
				draw_polygon(PackedVector2Array([Vector2(foot.x - r.size.x * 0.13, r.position.y - 14.0), Vector2(foot.x + r.size.x * 0.13, r.position.y - 14.0), Vector2(foot.x + r.size.x * 0.5, foot.y), Vector2(foot.x - r.size.x * 0.5, foot.y)]), PackedColorArray([Color(1, 0.95, 0.75, 0.34), Color(1, 0.95, 0.75, 0.34), Color(1, 0.9, 0.6, 0.02), Color(1, 0.9, 0.6, 0.02)]))
				S.fill(self, S.strip(Rect2(r.position.x + r.size.x * 0.14, foot.y, r.size.x * 0.72, 7.0)), S.GOLD)
			var won: bool = int(it.place) <= 3
			var metal: String = ["gold", "silver", "bronze"][int(it.place) - 1] if won else ("gold" if it.open else "silver")
			var tex := T.pic("cup_%s_%s" % [it.id, metal])
			var h := (r.size.y - 18.0) * ((0.98 + 0.06 * pop) if on else (0.8 if over != i else 0.86))
			if tex != null:
				var ts := tex.get_size()
				h = minf(h, (r.size.x * (1.3 if on else 1.08)) * ts.y / ts.x)
				var w := h * ts.x / ts.y
				var tint := Color.WHITE
				if not it.open:
					tint = Color(0.26, 0.31, 0.42)          # still to come: a shape in the dark
				elif not won:
					tint = Color(0.72, 0.72, 0.78) if not on else Color(0.92, 0.92, 0.95)
				draw_texture_rect(tex, Rect2(foot.x - w / 2.0, foot.y - h + h * 0.015, w, h), false, tint)
				if won and it.open:      # a glint walks over what you won
					var g := fmod(t * 0.45 + i * 0.37, 2.4)
					if g < 1.0:
						var p := Vector2(foot.x - w * 0.3 + w * 0.6 * g, foot.y - h * 0.82)
						var s := h * 0.07 * sin(g * PI)
						for d in [Vector2(1, 0), Vector2(0, 1)]:
							draw_line(p - d * s, p + d * s, Color.WHITE, 2.5)
			if not it.open:
				S.lock(self, foot - Vector2(0, h * 0.5), minf(r.size.x * 0.11, 20.0), Color(1, 1, 1, 0.9))
			elif won:
				T.medal(self, Vector2(r.end.x - r.size.x * 0.2, foot.y - 16.0), minf(r.size.x * 0.12, 17.0), int(it.place))

# ---------- the shop's plates ----------

## One page of things to wear, as rounded plates in rows. items: Unlocks.wares(kind); state(i) -> "own" / "buy" / "free" (to a subscriber) / "earn".
class Plates extends Tiles:
	const T = preload("res://scripts/games/road_rage/road_rage_tiles.gd")
	var kind := "car"
	var pick := 0
	var page := 0
	var cols := 4
	var rows := 3
	var state: Callable
	var paint := Color.RED
	var on_page: Callable
	var _plate: StyleBoxFlat
	var _inner: StyleBoxFlat

	func _init() -> void:
		super()
		_plate = StyleBoxFlat.new()
		_plate.set_corner_radius_all(16)
		_plate.set_border_width_all(2)
		_inner = StyleBoxFlat.new()
		_inner.draw_center = false
		_inner.set_corner_radius_all(12)
		_inner.set_border_width_all(1)

	func per() -> int:
		return cols * rows

	func pages() -> int:
		return ceili(Unlocks.wares(kind).size() / float(per()))

	func open_at(i: int) -> void:
		pick = i
		page = i / per()

	func place() -> void:
		cells.clear()
		var gap := 14.0
		var w := (size.x - gap * (cols - 1)) / cols
		var h := (size.y - 30.0 - gap * (rows - 1)) / rows
		for i in per():
			cells.append(Rect2((i % cols) * (w + gap), (i / cols) * (h + gap), w, h))

	func hit(p: Vector2) -> int:
		if p.y > size.y - 28.0:
			return -1
		var i := super(p)
		return i if i >= 0 and page * per() + i < Unlocks.wares(kind).size() else -1

	func picked(i: int, _at: Vector2) -> void:
		on_pick.call(page * per() + i)

	func _draw() -> void:
		var tone: Color = S.accent(skull)
		var all: Array = Unlocks.wares(kind)
		for c in cells.size():
			var i := page * per() + c
			var r: Rect2 = cells[c]
			var there := i < all.size()
			var on := there and i == pick
			var st := str(state.call(i)) if there else ""
			_plate.bg_color = Color(0.09, 0.15, 0.24, 0.72 if there else 0.25) if not on else Color(0.14, 0.26, 0.4, 0.88)
			if over == c and not on:
				_plate.bg_color = _plate.bg_color.lightened(0.1)
			_plate.border_color = Color(tone, 0.6 if there else 0.18) if not on else Color(1, 1, 1, 0.9)
			draw_style_box(_plate, r)
			_inner.border_color = Color(1, 1, 1, 0.16 if there else 0.05)
			draw_style_box(_inner, r.grow(-5.0))
			if not there:
				continue
			for sx in [0.0, 1.0]:      # the plate's two screws
				draw_circle(Vector2(lerpf(r.position.x + 14.0, r.end.x - 14.0, sx), r.position.y + 13.0), 2.6, Color(1, 1, 1, 0.4))
			var foot := clampf(r.size.y * 0.24, 22.0, 34.0)
			_thing(all[i], Rect2(r.position + Vector2(8, 8), r.size - Vector2(16, 10 + foot)), st)
			var fs := int(foot * 0.62)
			var y := r.end.y - foot * 0.36
			match st:
				"own":
					var c0 := Vector2(r.get_center().x, y - fs * 0.35)
					draw_polyline(PackedVector2Array([c0 + Vector2(-9, 0), c0 + Vector2(-2, 7), c0 + Vector2(11, -8)]), S.GO, 4.0, true)
				"buy", "free":      # a subscriber sees the price too
					var price := str(int(all[i].price))
					var w := S.wide(self, price, fs) + fs * 1.1
					S.coin(self, Vector2(r.get_center().x - w / 2.0 + fs * 0.4, y - fs * 0.35), fs * 0.42)
					S.text(self, Vector2(r.get_center().x - w / 2.0 + fs * 1.0, y), price, fs, S.GOLD, -1.0, HORIZONTAL_ALIGNMENT_LEFT, 3)
				"earn":
					_starlet(Vector2(r.get_center().x, y - fs * 0.35), fs * 0.62, S.GOLD)
			if on:
				var b := 1.5 + 1.5 * sin(t * 5.0)
				T.corners(self, r.grow(3.0 + b), minf(r.size.x, r.size.y) * 0.24, 6.0, S.GOLD)
		# which page this is
		var n := pages()
		if n > 1:
			for p in n:
				S.fill(self, S.strip(Rect2(size.x / 2.0 + (p - n / 2.0) * 34.0, size.y - 14.0, 26.0, 8.0)), S.GOLD if p == page else Color(1, 1, 1, 0.3))

	func _starlet(c: Vector2, r: float, col: Color) -> void:
		var p := PackedVector2Array()
		for i in 10:
			p.append(c + Vector2.from_angle(-PI / 2.0 + TAU * i / 10.0) * r * (1.0 if i % 2 == 0 else 0.45))
		draw_colored_polygon(p, col)

	func _thing(it: Dictionary, r: Rect2, st: String) -> void:
		var tint := Color.WHITE if st != "earn" else Color(0.5, 0.55, 0.66)
		match kind:
			"car", "racer":
				T.whole(self, T.pic(("car_" if kind == "car" else "racer_") + str(it.id)), r, tint)
			"color":
				var c := r.get_center()
				var q := minf(r.size.x, r.size.y) * 0.4
				var col: Color = it.col
				# a splash of paint in a round pot
				draw_circle(c + Vector2(0, 3), q * 1.12, Color(0, 0, 0, 0.45))
				draw_circle(c, q * 1.1, Color("cfd8e6") if st != "earn" else Color("6a7486"))
				draw_circle(c, q * 0.95, col.darkened(0.25))
				draw_circle(c + Vector2(0, q * 0.06), q * 0.86, col)
				draw_arc(c, q * 0.62, PI * 1.05, PI * 1.5, 12, Color(1, 1, 1, 0.75 if it.get("shine", false) else 0.35), q * 0.18, true)
				if st == "earn":
					draw_circle(c, q * 1.1, Color(0.04, 0.06, 0.12, 0.45))
			"trail":
				T.trail(self, str(it.id), r, t, st == "earn")

## A trail as a streak behind a wheel, moving.
static func trail(c: CanvasItem, id: String, r: Rect2, t: float, dim: bool) -> void:
	var a := 1.0 if not dim else 0.45
	var o := Vector2(r.end.x - r.size.x * 0.14, r.get_center().y + r.size.y * 0.16)
	var wr := minf(r.size.x, r.size.y) * 0.2
	if id != "none":
		for i in 12:
			var u := fmod(i / 12.0 + t * 0.55, 1.0)
			var p := o + Vector2(-u * r.size.x * 0.74 - wr * 0.6, sin(i * 2.3 + t * 2.0) * r.size.y * 0.13 * (0.4 + u) - u * r.size.y * 0.14)
			var s := wr * (0.36 + 0.3 * absf(sin(i * 1.7))) * (1.0 - u * 0.55)
			var q := a * (1.0 - u * u)
			match id:
				"bubbles":
					c.draw_arc(p, s, 0.0, TAU, 14, Color(0.6, 0.9, 1.0, q), 2.5, true)
				"petals":
					c.draw_colored_polygon(PackedVector2Array([p + Vector2(-s, 0), p + Vector2(0, -s * 0.6), p + Vector2(s, 0), p + Vector2(0, s * 0.6)]), Color(1.0, 0.62, 0.78, q))
				"sparks":
					c.draw_line(p, p + Vector2(-s * 2.0, s * 0.6), Color(1.0, 0.85, 0.3, q), 3.0)
				"coins":
					c.draw_circle(p, s * 0.95, Color(0.85, 0.55, 0.05, q))
					c.draw_circle(p, s * 0.7, Color(1.0, 0.82, 0.2, q))
				"fire":
					c.draw_circle(p, s * 1.25, Color(1.0, 0.35 + 0.4 * (1.0 - u), 0.1, q * 0.75))
				"ice":
					for k in 3:
						var d := Vector2.from_angle(PI * k / 3.0 + i) * s
						c.draw_line(p - d, p + d, Color(0.75, 0.95, 1.0, q), 2.0)
				"stars":
					var st := PackedVector2Array()
					for k in 10:
						st.append(p + Vector2.from_angle(TAU * k / 10.0 + t) * s * (1.2 if k % 2 == 0 else 0.5))
					c.draw_colored_polygon(st, Color(1.0, 0.95, 0.5, q))
				"hearts":
					c.draw_circle(p + Vector2(-s * 0.45, -s * 0.2), s * 0.55, Color(1.0, 0.35, 0.52, q))
					c.draw_circle(p + Vector2(s * 0.45, -s * 0.2), s * 0.55, Color(1.0, 0.35, 0.52, q))
					c.draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 0.95, 0), p + Vector2(s * 0.95, 0), p + Vector2(0, s * 1.1)]), Color(1.0, 0.35, 0.52, q))
				"snow":
					for k in 3:
						var d := Vector2.from_angle(PI * k / 3.0 + t * 0.6 + i) * s
						c.draw_line(p - d, p + d, Color(1.0, 1.0, 1.0, q), 2.5)
				"bolts":
					c.draw_polyline(PackedVector2Array([p + Vector2(-s * 0.2, -s * 1.3), p + Vector2(s * 0.5, -s * 0.2), p + Vector2(-s * 0.3, -s * 0.1), p + Vector2(s * 0.3, s * 1.3)]), Color(0.65, 0.82, 1.0, q), 3.0)
				"notes":
					var nc := Color.from_hsv(fmod(0.14 + i * 0.21, 1.0), 0.7, 1.0, q)
					c.draw_circle(p + Vector2(-s * 0.3, s * 0.5), s * 0.5, nc)
					c.draw_line(p + Vector2(s * 0.15, s * 0.5), p + Vector2(s * 0.15, -s * 1.1), nc, 2.5)
					c.draw_line(p + Vector2(s * 0.15, -s * 1.1), p + Vector2(s * 0.9, -s * 0.6), nc, 3.5)
				"leaves":
					var lc: Color = [Color(0.89, 0.23, 0.12, q), Color(1.0, 0.6, 0.12, q), Color(0.95, 0.78, 0.12, q)][i % 3]
					var ld := Vector2.from_angle(i * 1.3 + t) * s
					c.draw_colored_polygon(PackedVector2Array([p - ld, p + ld.orthogonal() * 0.45, p + ld, p - ld.orthogonal() * 0.45]), lc)
				"golddust":
					c.draw_circle(p, s * 0.4, Color(1.0, 0.84, 0.25, q))
					c.draw_circle(p + Vector2(s * 0.9, -s * 0.7), s * 0.22, Color(1.0, 0.95, 0.7, q))
					c.draw_circle(p + Vector2(-s * 0.6, s * 0.8), s * 0.26, Color(0.85, 0.6, 0.08, q))
				"aurora":
					c.draw_line(p + Vector2(0, -s * 2.0), p + Vector2(0, s * 1.2), Color.from_hsv(0.42 + 0.3 * u, 0.7, 1.0, q * 0.7), wr * 0.32)
				"rainbow":
					for k in 5:
						c.draw_line(p + Vector2(-s * 2.2, (k - 2) * wr * 0.22), p + Vector2(s, (k - 2) * wr * 0.22), Color.from_hsv(k / 6.0, 0.8, 1.0, q * 0.8), wr * 0.2)
	c.draw_circle(o, wr, Color(0.03, 0.03, 0.05, a))
	c.draw_circle(o, wr * 0.55, Color(0.85, 0.88, 0.93, a))
	c.draw_circle(o, wr * 0.18, Color(1.0, 0.23, 0.19, a))
	if id == "none":
		c.draw_line(r.get_center() + Vector2(-r.size.x * 0.34, r.size.y * 0.16), o + Vector2(-wr * 1.6, 0), Color(1, 1, 1, 0.25), 4.0)

# ---------- the garage's rows ----------

## What you wear, one row a kind: a lit six-sided sign, its name, ‹ › through what you own.
class WearRows extends Tiles:
	const T = preload("res://scripts/games/road_rage/road_rage_tiles.gd")
	var names := {}            # kind -> [word for the kind, what is worn, how many are owned, its place among them]
	var paint := 0
	var ids := {}              # kind -> id worn
	var on_step: Callable      # (kind, direction)
	var kick := {}             # kind -> direction, runs down to 0

	func place() -> void:
		cells.clear()
		var n := Unlocks.KINDS.size()
		for i in n:
			cells.append(Rect2(0, i * size.y / n, size.x, size.y / n))

	func picked(i: int, at: Vector2) -> void:
		var r: Rect2 = cells[i]
		var kind := str(Unlocks.KINDS[i])
		var d := -1 if at.x < r.position.x + r.size.y * 1.0 + (r.size.x - r.size.y) * 0.4 else 1
		kick[kind] = d * 1.0
		on_step.call(kind, d)

	func _process(d: float) -> void:
		for k in kick:
			kick[k] = move_toward(float(kick[k]), 0.0, d * 5.0)
		super(d)

	func _draw() -> void:
		var tone: Color = S.accent(skull)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.06, 0.13, 0.78))
		draw_rect(Rect2(Vector2.ZERO, size), Color(tone, 0.75), false, 2.0)
		for i in cells.size():
			var r: Rect2 = cells[i]
			var kind := str(Unlocks.KINDS[i])
			if not names.has(kind):
				continue
			var row: Array = names[kind]
			if over == i:
				draw_rect(r.grow(-3.0), Color(tone, 0.12))
			if i > 0:
				draw_line(r.position + Vector2(18, 0), Vector2(r.end.x - 18, r.position.y), Color(1, 1, 1, 0.14), 1.5)
			var h := r.size.y
			var c := Vector2(r.position.x + h * 0.56, r.get_center().y)
			var hex := PackedVector2Array()
			for k in 7:
				hex.append(c + Vector2.from_angle(TAU * k / 6.0 + PI / 6.0) * h * 0.4)
			draw_colored_polygon(hex.slice(0, 6), Color(0.08, 0.17, 0.3))
			draw_polyline(hex, tone, 3.0, true)
			_sign(kind, c, h * 0.24)
			var x := r.position.x + h * 1.12
			var w := r.end.x - x - 14.0
			S.text(self, Vector2(x, r.position.y + h * 0.36), str(row[0]).to_upper(), int(clampf(h * 0.17, 13.0, 22.0)), Color(1, 1, 1, 0.62), w * 0.7, HORIZONTAL_ALIGNMENT_LEFT, 0)
			if int(row[2]) > 1:
				S.text(self, Vector2(x + w * 0.6, r.position.y + h * 0.36), "%d / %d" % [int(row[3]) + 1, int(row[2])], int(clampf(h * 0.17, 13.0, 22.0)), Color(1, 1, 1, 0.62), w * 0.4 - 6.0, HORIZONTAL_ALIGNMENT_RIGHT, 0)
			var kk := float(kick.get(kind, 0.0))
			var ar := clampf(h * 0.17, 12.0, 24.0)
			S.text(self, Vector2(x + ar * 2.0 + kk * 10.0, r.position.y + h * 0.74), str(row[1]), int(clampf(h * 0.27, 18.0, 36.0)), Color.WHITE, w - ar * 4.0, HORIZONTAL_ALIGNMENT_CENTER)
			for d in [-1.0, 1.0]:      # the arrows
				var p := Vector2(x + ar * 0.8 if d < 0.0 else x + w - ar * 0.8, r.position.y + h * 0.64) + Vector2(d * maxf(0.0, d * kk) * 7.0, 0)
				draw_colored_polygon(PackedVector2Array([p + Vector2(-d * ar * 0.55, -ar), p + Vector2(d * ar * 0.65, 0), p + Vector2(-d * ar * 0.55, ar)]), S.GOLD if int(row[2]) > 1 else Color(1, 1, 1, 0.16))

	func _sign(kind: String, c: Vector2, r: float) -> void:
		match kind:
			"car":
				T.whole(self, T.pic("car_" + str(ids.get("car", "classic"))), Rect2(c - Vector2(r, r) * 1.35, Vector2(r, r) * 2.7))
			"racer":
				var tex := T.pic("racer_" + str(ids.get("racer", "racer")))
				if tex != null:      # just the head
					var ts := tex.get_size()
					draw_texture_rect_region(tex, Rect2(c - Vector2(r, r) * 1.05, Vector2(r, r) * 2.1), Rect2(ts.x * 0.3, 0, ts.y * 0.62, ts.y * 0.62))
			"color":
				draw_circle(c, r, Color.WHITE)
				draw_circle(c, r * 0.86, Unlocks.color(paint))
				draw_arc(c, r * 0.56, PI * 1.05, PI * 1.5, 10, Color(1, 1, 1, 0.6), r * 0.18, true)
			"trail":
				T.trail(self, str(ids.get("trail", "none")), Rect2(c - Vector2(r, r) * 1.15, Vector2(r, r) * 2.3), t, false)
