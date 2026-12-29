extends RefCounted

## Evolution: what you see far off in the water (graphics pass 2026-12-29; owner: "make the graphics better",
## and earlier "deep water is kinda boring"). Three layers behind the creatures, none of them part of the rules:
##   1. far silhouettes that drift past slower than the world (schools and turtles near the surface, sharks, mantas
##      and jellyfish further down, whales, giant squid and glowing jellyfish in the deep);
##   2. columns of rising bubbles;
##   3. small living lights in the dark water below ~70 m.
## Cheap on purpose (CLAUDE.md "Gotchas": a polygon costs 60-110 µs in Godot 4.7, a texture rect 0.5 µs): every
## silhouette is a small texture baked once from polygons, and a frame is only texture rects (about 40-90 of them).
## Where things are comes from a hash of the grid cell, so nothing is stored and the water is the same every time
## you swim back. The grid doubles each time the camera has pulled back to half (`_octave`), so the far water is as
## full at size 10 as at size 1.

const Art = preload("res://scripts/games/evolution/evolution_art.gd")

const FAR_PAR := 0.35            # the silhouettes move at this share of the world's speed
const BUBBLE_PAR := 0.8
const MOTE_PAR := 0.7
const FAR_CELL := Vector2(760.0, 480.0)
const BUBBLE_CELL := Vector2(520.0, 700.0)
const MOTE_CELL := 170.0
const FAR_FILL := 0.68           # share of the far grid's cells that hold something
const MOTE_COLS := [Color("5ff0ff"), Color("8cff9a"), Color("b890ff"), Color("ff8ccf"), Color("ffe08a")]

#static var layers := 7            # which layers are drawn: 1 far shapes + 2 lights + 4 bubbles (the picture tool times each)
#static var layers := 15           # (rounds 1-2)
# round 3: + 16 plants adrift + 32 what passes in front of the creatures (`draw_front`)
static var layers := 63           # which layers are drawn: 1 far shapes + 2 lights + 4 bubbles + 8 seaweed (the picture tool times each)
const WEED_CELL := 300.0          # one strand of seaweed at most per this many world units along the surface
static var _sil := {}            # kind -> Texture2D (white shape, soft edge), facing right
static var _ring: Texture2D

## 0..1, fixed for a grid cell (x, y) and a purpose k.
static func _hash(x: int, y: int, k: int) -> float:
	var h: int = (x * 374761393 + y * 668265263 + k * 1442695041) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float((h ^ (h >> 16)) & 0xffff) / 65535.0

## 1, 2, 4 ...: doubles each time the camera has pulled back to half.
static func _octave(zoom: float) -> float:
	return pow(2.0, maxf(floorf(log(0.9 / maxf(zoom, 0.01)) / log(2.0)), 0.0))

# ---------- the baked shapes ----------

## A fish-like body from nose (x1) to tail root (x0), `h` = half its height; `blunt` rounds the head (whale).
static func _body(x1: float, x0: float, h: float, blunt: float) -> PackedVector2Array:
	var top := PackedVector2Array()
	var bot := PackedVector2Array()
	for i in 13:
		var u := float(i) / 12.0
		var hh := h * pow(sin(PI * pow(clampf(u, 0.001, 0.999), 0.62)), blunt) * (1.0 - 0.45 * u)
		top.append(Vector2(lerpf(x1, x0, u), -hh))
		bot.append(Vector2(lerpf(x1, x0, u), hh))
	bot.reverse()
	top.append_array(bot)
	return top

static func _oval(c: Vector2, a: float, b: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 16:
		var ang := TAU * float(i) / 16.0
		pts.append(c + Vector2(cos(ang) * a, sin(ang) * b))
	return pts

static func _mirror(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(Vector2(p.x, -p.y))
	return out

## The polygons of one silhouette, in a box x -1..1 (facing +x), y -0.5..0.5.
static func _polys(kind: String) -> Array:
	var P := func(a: Array) -> PackedVector2Array: return PackedVector2Array(a)
	match kind:
		"shark":
			return [_body(0.95, -0.66, 0.2, 1.0),
				P.call([Vector2(-0.6, 0.0), Vector2(-1.0, -0.44), Vector2(-0.8, -0.02), Vector2(-0.93, 0.24)]),
				P.call([Vector2(0.2, -0.16), Vector2(-0.02, -0.47), Vector2(-0.2, -0.15)]),
				P.call([Vector2(0.3, 0.12), Vector2(0.0, 0.44), Vector2(-0.05, 0.14)])]
		"whale":
			return [_body(0.97, -0.62, 0.33, 0.55),
				P.call([Vector2(-0.56, 0.0), Vector2(-1.0, -0.24), Vector2(-0.88, 0.0), Vector2(-1.0, 0.24)]),
				P.call([Vector2(-0.2, -0.2), Vector2(-0.34, -0.3), Vector2(-0.42, -0.16)]),
				P.call([Vector2(0.4, 0.2), Vector2(0.12, 0.48), Vector2(0.16, 0.2)])]
		"turtle":
			return [_oval(Vector2(-0.05, 0.0), 0.55, 0.3), _oval(Vector2(0.68, -0.03), 0.17, 0.11),
				P.call([Vector2(0.32, 0.1), Vector2(0.05, 0.49), Vector2(-0.08, 0.16)]),
				P.call([Vector2(-0.42, 0.12), Vector2(-0.8, 0.32), Vector2(-0.55, 0.0)])]
		"manta":
			var wing: PackedVector2Array = P.call([Vector2(0.72, 0.0), Vector2(0.56, -0.13), Vector2(0.38, -0.27), Vector2(0.18, -0.4), Vector2(-0.06, -0.5), Vector2(-0.14, -0.4), Vector2(-0.2, -0.24), Vector2(-0.34, -0.09), Vector2(-0.4, 0.0)])
			var low := _mirror(wing)
			low.reverse()
			wing.append_array(low)
			return [wing,
				P.call([Vector2(-0.3, -0.035), Vector2(-1.0, 0.0), Vector2(-0.3, 0.035)]),
				P.call([Vector2(0.7, -0.08), Vector2(0.95, -0.16), Vector2(0.72, -0.2)]),
				P.call([Vector2(0.7, 0.08), Vector2(0.95, 0.16), Vector2(0.72, 0.2)])]
		"squid":
			var out: Array = [P.call([Vector2(-0.97, 0.0), Vector2(-0.3, -0.2), Vector2(0.1, -0.17), Vector2(0.1, 0.17), Vector2(-0.3, 0.2)])]
			var fin: PackedVector2Array = P.call([Vector2(-0.95, 0.0), Vector2(-0.62, -0.38), Vector2(-0.48, -0.17)])
			out.append(fin)
			out.append(_mirror(fin))
			for k in 5:
				var y := (float(k) - 2.0) * 0.07
				out.append(P.call([Vector2(0.08, y - 0.035), Vector2(0.97, y * 3.4 + sin(float(k) * 2.0) * 0.05), Vector2(0.08, y + 0.035)]))
			return out
		"jelly":
			var bell := PackedVector2Array()
			for i in 13:
				var ang := -PI * 0.5 + PI * float(i) / 12.0
				bell.append(Vector2(0.35 + cos(ang) * 0.6, sin(ang) * 0.42))
			bell.append(Vector2(0.28, 0.3))
			bell.append(Vector2(0.28, -0.3))
			var out2: Array = [bell]
			for k in 6:
				var y0 := (float(k) - 2.5) * 0.12
				var arm := PackedVector2Array()
				var back := PackedVector2Array()
				for j in 8:
					var f := float(j) / 7.0
					var p := Vector2(0.3 - 1.28 * f, y0 * (1.0 + 0.5 * f) + sin(f * 6.0 + float(k) * 1.9) * 0.05 * f)
					arm.append(p + Vector2(0.0, -0.022 * (1.2 - f)))
					back.append(p + Vector2(0.0, 0.022 * (1.2 - f)))
				back.reverse()
				arm.append_array(back)
				out2.append(arm)
			return out2
		_:      # "fish"
			return [_body(0.82, -0.6, 0.3, 1.0),
				P.call([Vector2(-0.55, 0.0), Vector2(-0.98, -0.32), Vector2(-0.84, 0.0), Vector2(-0.98, 0.32)]),
				P.call([Vector2(0.2, -0.24), Vector2(-0.2, -0.46), Vector2(-0.32, -0.19)])]

## Bakes a silhouette once: 192 x 96 from the polygons, halved twice to 48 x 24. Drawn many times bigger with the
## canvas's smooth filter it comes out soft, like something seen through a lot of water. (Blowing the picture up
## again with Image.resize gave 2 x 2 blocks, 2026-12-29.) About 10 ms each.
static func _tex(kind: String) -> Texture2D:
	if _sil.has(kind):
		return _sil[kind]
	var w := 192
	var h := 96
	var data := PackedByteArray()
	data.resize(w * h * 2)
	for i in w * h:
		data[i * 2] = 255
	for poly in _polys(kind):
		var lo := Vector2(9.0, 9.0)
		var hi := Vector2(-9.0, -9.0)
		for p in poly:
			lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
			hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
		var x0 := clampi(int((lo.x + 1.0) * 0.5 * w) - 1, 0, w - 1)
		var x1 := clampi(int((hi.x + 1.0) * 0.5 * w) + 1, 0, w - 1)
		var y0 := clampi(int((lo.y + 0.5) * h) - 1, 0, h - 1)
		var y1 := clampi(int((hi.y + 0.5) * h) + 1, 0, h - 1)
		for py in range(y0, y1 + 1):
			for px in range(x0, x1 + 1):
				if Geometry2D.is_point_in_polygon(Vector2((float(px) + 0.5) / w * 2.0 - 1.0, (float(py) + 0.5) / h - 0.5), poly):
					data[(py * w + px) * 2 + 1] = 255
	var img := Image.create_from_data(w, h, false, Image.FORMAT_LA8, data)
	img.resize(w / 2, h / 2, Image.INTERPOLATE_BILINEAR)      # halved twice = each texel the average of 4 x 4
	img.resize(w / 4, h / 4, Image.INTERPOLATE_BILINEAR)
	var tex := ImageTexture.create_from_image(img)
	_sil[kind] = tex
	return tex

## A bubble: a thin bright rim around a nearly clear middle.
static func _ring_tex() -> Texture2D:
	if _ring == null:
		var g := Gradient.new()
		g.set_offset(0, 0.0)
		g.set_color(0, Color(1, 1, 1, 0.05))
		g.set_offset(1, 1.0)
		g.set_color(1, Color(1, 1, 1, 0.0))
		g.add_point(0.62, Color(1, 1, 1, 0.12))
		g.add_point(0.86, Color(1, 1, 1, 0.95))
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 32
		tex.height = 32
		_ring = tex
	return _ring

# ---------- drawing ----------

## One silhouette of `kind`, `len_px` long, centred at `p`; `dir` -1 = facing left.
static func _stamp(ci: CanvasItem, kind: String, p: Vector2, len_px: float, dir: float, col: Color) -> void:
	var half := Vector2(len_px * 0.5, len_px * 0.25)
	ci.draw_texture_rect(_tex(kind), Rect2(p.x - half.x * dir, p.y - half.y, len_px * dir, half.y * 2.0), false, col)

## Everything, behind the creatures. `s` = the field's size, `cam` = the player's world position, `upm` = world
## units per metre, `water` = the colour of the water where the player is.
static func draw(ci: CanvasItem, s: Vector2, cam: Vector2, zoom: float, clock: float, upm: float, water: Color, voodoo: bool) -> void:
	var z := maxf(zoom, 0.02)
	var o := _octave(z)
	var c := s * 0.5
	if layers & 1:
		_draw_far(ci, s, c, cam, z, o, clock, upm, water, voodoo)
	if layers & 2:
		_draw_motes(ci, s, c, cam, z, o, clock, upm)
	if layers & 4:
		_draw_bubbles(ci, s, c, cam, z, o, clock)
	if layers & 16:
		_draw_drift(ci, s, c, cam, z, o, clock, upm, voodoo)
	if layers & 8:
		_draw_weed(ci, s, c, cam, z, o, clock, voodoo)
		_draw_pads(ci, c, cam, z, o, clock, voodoo)

## Round 2 (2026-12-29): seaweed hanging from the surface, swaying: a stem (one multiline) with leaves and
## little air bladders (texture rects). Fixed in the world (it does not drift past like the far shapes), behind
## the creatures; as long on the screen at size 10 as at size 1 (`o`).
static func _draw_weed(ci: CanvasItem, s: Vector2, c: Vector2, cam: Vector2, z: float, o: float, clock: float, voodoo: bool) -> void:
	var cell := WEED_CELL * o
	var top := c.y - cam.y * z                 # the surface on the screen
	if top < -cell * 3.4 * z:
		return
	var ko := int(o)
	var stem := Color(0.26, 0.36, 0.14, 1.0) if not voodoo else Color(0.3, 0.14, 0.42, 0.9)
	var leaf_a := Color(0.36, 0.5, 0.16, 0.9) if not voodoo else Color(0.5, 0.22, 0.7, 0.9)
	var leaf_b := Color(0.56, 0.52, 0.18, 0.9) if not voodoo else Color(0.72, 0.3, 0.75, 0.9)
	var tex := Art._disc_texture(32.0)
	var halfw := c.x / z
	for ix in range(int(floorf((cam.x - halfw) / cell)) - 1, int(floorf((cam.x + halfw) / cell)) + 2):
		#if _hash(ix, ko, 51) > 0.55:
		if _hash(ix, ko, 51) > 0.78:          # round 3: more strands (0.55 before), and every third one is ribbon grass
			continue
		var wx := (float(ix) + 0.15 + 0.7 * _hash(ix, ko, 52)) * cell
		var ln := cell * (0.9 + 2.3 * _hash(ix, ko, 53)) * z
		var sx := c.x + (wx - cam.x) * z
		var u := cell * z                       # the strand's own unit on the screen
		var pts := PackedVector2Array()
		var n := 13
		for j in n:
			var f := float(j) / float(n - 1)
			pts.append(Vector2(sx + (sin(clock * 0.8 + f * 3.0 + float(ix)) * 0.1 + sin(clock * 0.37 + float(ix) * 1.7) * 0.07) * u * f, top + ln * f))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)      # (the last strand's leaves turned the canvas)
		if _hash(ix, ko, 57) < 0.34:
			# ribbon grass: four long flat blades from one point, each swaying on its own, no leaves
			for b in 4:
				var blade := PackedVector2Array()
				var bl := ln * (0.45 + 0.55 * _hash(ix * 5 + b, ko, 58))
				for j in 9:
					var f := float(j) / 8.0
					blade.append(Vector2(sx + (float(b) - 1.5) * u * 0.035 * (1.0 + 2.0 * f) + sin(clock * 0.7 + f * 2.6 + float(ix) + float(b) * 1.9) * 0.09 * u * f, top + bl * f))
				var bc := leaf_a.lerp(leaf_b, _hash(ix + b, ko, 59)).lightened(0.08)
				Art.strip(ci, blade, Color(bc.darkened(0.25), 0.95), maxf(u * 0.03, 3.0))
				Art.strip(ci, blade, Color(bc.lightened(0.25), 0.55), maxf(u * 0.009, 1.0))
			continue
		Art.strip(ci, pts, stem, maxf(u * 0.035, 2.5))
		var lc := leaf_a.lerp(leaf_b, _hash(ix, ko, 54))
		for j in range(1, n):
			var side := -1.0 if j % 2 == 0 else 1.0
			var dirv := (pts[j] - pts[j - 1]).normalized()
			var ang := dirv.angle() + side * (0.9 + 0.25 * sin(clock * 1.1 + float(j) + float(ix)))
			var la := u * (0.075 + 0.035 * _hash(ix * 13 + j, ko, 55))
			ci.draw_set_transform(pts[j], ang, Vector2.ONE)
			ci.draw_texture_rect(tex, Rect2(0.0, -la * 0.24, la * 2.0, la * 0.48), false, lc)
			ci.draw_texture_rect(tex, Rect2(la * 0.2, -la * 0.1, la * 1.3, la * 0.14), false, Color(lc.lightened(0.35), 0.5))
			if j % 3 == 0:
				ci.draw_texture_rect(tex, Rect2(-la * 0.2, -la * 0.2, la * 0.4, la * 0.4), false, lc.lightened(0.3))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## Round 3 (owner 2026-12-29: "add in more plantlife, those look great"): what floats on the surface between the
## strands: lily pads seen from below (dark ovals on the waterline, some with a flower and all with short roots).
static func _draw_pads(ci: CanvasItem, c: Vector2, cam: Vector2, z: float, o: float, clock: float, voodoo: bool) -> void:
	var cell := WEED_CELL * 1.3 * o
	var top := c.y - cam.y * z
	if top < -40.0 or top > c.y * 2.0 + 40.0:
		return
	var ko := int(o)
	var tex := Art._disc_texture(32.0)
	var pad := Color(0.16, 0.34, 0.14, 0.95) if not voodoo else Color(0.28, 0.1, 0.4, 0.95)
	var root := Color(0.5, 0.6, 0.35, 0.55) if not voodoo else Color(0.7, 0.4, 0.9, 0.5)
	var halfw := c.x / z
	var u := maxf(cell * z, 60.0)
	for ix in range(int(floorf((cam.x - halfw) / cell)) - 1, int(floorf((cam.x + halfw) / cell)) + 2):
		if _hash(ix, ko, 61) > 0.5:
			continue
		for k in 1 + int(_hash(ix, ko, 62) * 2.99):
			var wx := (float(ix) + 0.1 + 0.25 * float(k) + 0.2 * _hash(ix + k * 31, ko, 63)) * cell
			var sx := c.x + (wx - cam.x) * z
			var w := u * (0.09 + 0.06 * _hash(ix + k * 17, ko, 64))
			var bob := sin(clock * 1.3 + float(ix) + float(k)) * 2.0
			for j in 3:
				var rx := sx + (float(j) - 1.0) * w * 0.5
				var rl := w * (0.5 + 0.5 * _hash(ix * 7 + j + k * 5, ko, 65))
				ci.draw_line(Vector2(rx, top + bob), Vector2(rx + sin(clock + float(j) + float(ix)) * rl * 0.2, top + bob + rl), root, 1.5, true)
			ci.draw_texture_rect(tex, Rect2(sx - w, top + bob - w * 0.16, w * 2.0, w * 0.34), false, pad)
			ci.draw_texture_rect(tex, Rect2(sx - w * 0.8, top + bob - w * 0.13, w * 1.6, w * 0.1), false, Color(pad.lightened(0.3), 0.6))
			if _hash(ix + k * 3, ko, 66) < 0.4:          # a flower on top, seen through the water
				var fc := Color(1.0, 0.7, 0.85, 0.9) if not voodoo else Color(1.0, 0.5, 1.0, 0.9)
				Art.soft(ci, Vector2(sx, top + bob - w * 0.2), Vector2(w * 0.5, w * 0.4), Color(fc, 0.35))
				ci.draw_texture_rect(tex, Rect2(sx - w * 0.22, top + bob - w * 0.36, w * 0.44, w * 0.3), false, fc)

const DRIFT_CELL := Vector2(640.0, 540.0)

## Round 3: plants adrift in open water, fixed in the world like the seaweed: clumps of floating weed with berries,
## moss balls and single torn fronds in the top ~200 m (thinning out on the way down), and in the dark below that
## a few pale glow-weeds with a light at every tip. Stems are multilines, leaves texture rects.
static func _draw_drift(ci: CanvasItem, s: Vector2, c: Vector2, cam: Vector2, z: float, o: float, clock: float, upm: float, voodoo: bool) -> void:
	var cell := DRIFT_CELL * o
	var halfw := s / (2.0 * z)
	var ko := int(o)
	var tex := Art._disc_texture(32.0)
	var u := cell.x * z
	var green_a := Color(0.3, 0.46, 0.16, 0.95) if not voodoo else Color(0.42, 0.18, 0.62, 0.95)
	var green_b := Color(0.5, 0.5, 0.18, 0.95) if not voodoo else Color(0.66, 0.28, 0.7, 0.95)
	for cy in range(int(floorf((cam.y - halfw.y) / cell.y)) - 1, int(floorf((cam.y + halfw.y) / cell.y)) + 2):
		for cx in range(int(floorf((cam.x - halfw.x) / cell.x)) - 1, int(floorf((cam.x + halfw.x) / cell.x)) + 2):
			var h := _hash(cx + ko * 977, cy, 71)
			var wp := Vector2((float(cx) + 0.15 + 0.7 * _hash(cx + ko * 977, cy, 72)) * cell.x, (float(cy) + 0.15 + 0.7 * _hash(cx + ko * 977, cy, 73)) * cell.y)
			var dm := wp.y / upm
			if wp.y < cell.y * 0.25:          # nothing adrift right under the surface: the hanging weed lives there
				continue
			var deep := dm > 200.0
			if h > (0.14 if deep else lerpf(0.62, 0.2, clampf((dm - 60.0) / 140.0, 0.0, 1.0))):
				continue
			wp += Vector2(sin(clock * 0.21 + h * 40.0), cos(clock * 0.17 + h * 60.0)) * 14.0 * o      # it drifts a little
			var p := (wp - cam) * z + c
			var size := u * (0.06 + 0.05 * _hash(cx, cy + ko * 31, 74))
			var col := green_a.lerp(green_b, _hash(cx, cy + ko * 31, 75))
			var kind := int(_hash(cx, cy + ko * 31, 76) * 2.99)
			var sd := h * 90.0
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			if deep:
				# glow-weed: thin pale stems fanning up, a light at each tip
				var gc := Color(0.45, 0.95, 0.9) if not voodoo else Color(0.85, 0.5, 1.0)
				for k in 5:
					var a0 := -PI * 0.5 + (float(k) - 2.0) * 0.34
					var line := PackedVector2Array()
					for j in 7:
						var f := float(j) / 6.0
						line.append(p + Vector2.from_angle(a0 + sin(clock * 0.7 + sd + float(k)) * 0.25 * f) * size * 2.2 * f * (0.7 + 0.3 * _hash(cx + k, cy, 77)))
					Art.strip(ci, line, Color(gc.darkened(0.45), 0.55), maxf(size * 0.05, 1.3))
					var tw := 0.6 + 0.4 * sin(clock * 2.0 + sd + float(k) * 1.7)
					Art.soft(ci, line[6], Vector2.ONE * size * 0.45, Color(gc, 0.3 * tw))
					Art.disc(ci, line[6], maxf(size * 0.07, 1.4), Color(gc.lightened(0.5), 0.6 + 0.4 * tw))
				continue
			match kind:
				0:      # a clump of floating weed: stems every way, small leaves, golden air berries
					for k in 6:
						var a0 := TAU * float(k) / 6.0 + sd
						var line := PackedVector2Array()
						for j in 6:
							var f := float(j) / 5.0
							line.append(p + Vector2.from_angle(a0 + sin(clock * 0.9 + sd + float(k) * 1.3 + f * 2.0) * 0.3 * f) * size * 1.5 * f)
						Art.strip(ci, line, col.darkened(0.25), maxf(size * 0.07, 1.6))
						for j in range(2, 6):
							var side := 1.0 if (j + k) % 2 == 0 else -1.0
							ci.draw_set_transform(line[j], (line[j] - line[j - 1]).angle() + side * 0.9, Vector2.ONE)
							ci.draw_texture_rect(tex, Rect2(0.0, -size * 0.09, size * 0.55, size * 0.18), false, col)
						ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
						if k % 2 == 0:
							Art.disc(ci, line[3], maxf(size * 0.09, 1.6), Color(0.95, 0.8, 0.35, 0.95) if not voodoo else Color(1.0, 0.6, 0.9, 0.95))
				1:      # a floating rosette: leaves in a ring round a pale heart, turning slowly
					# (a fuzzy moss ball was tried first: it looked like a poisonous spiky spore)
					for k in 8:
						ci.draw_set_transform(p, TAU * float(k) / 8.0 + sd + clock * 0.05, Vector2.ONE)
						ci.draw_texture_rect(tex, Rect2(size * 0.12, -size * 0.2, size * 0.95, size * 0.4), false, col if k % 2 == 0 else col.darkened(0.18))
						ci.draw_texture_rect(tex, Rect2(size * 0.25, -size * 0.03, size * 0.6, size * 0.06), false, Color(col.lightened(0.35), 0.5))
					ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
					Art.disc(ci, p, size * 0.16, Color(0.9, 0.85, 0.5, 0.9) if not voodoo else Color(1.0, 0.7, 1.0, 0.9))
				_:      # a torn frond adrift: one curved stem with leaves down both sides
					var tilt := (h * 40.0 - floorf(h * 40.0)) * TAU
					var line := PackedVector2Array()
					for j in 10:
						var f := float(j) / 9.0
						line.append(p + Vector2((f - 0.5) * size * 3.6, sin(f * 3.0 + clock * 0.8 + sd) * size * 0.35).rotated(tilt))
					Art.strip(ci, line, col.darkened(0.3), maxf(size * 0.09, 1.8))
					for j in range(1, 10):
						var side := 1.0 if j % 2 == 0 else -1.0
						ci.draw_set_transform(line[j], (line[j] - line[j - 1]).angle() + side * (1.0 + 0.2 * sin(clock + float(j))), Vector2.ONE)
						ci.draw_texture_rect(tex, Rect2(0.0, -size * 0.14, size * 0.85, size * 0.28), false, col)
						ci.draw_texture_rect(tex, Rect2(size * 0.1, -size * 0.04, size * 0.55, size * 0.07), false, Color(col.lightened(0.35), 0.5))
					ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

const FRONT_PAR := 1.6
const FRONT_CELL := Vector2(760.0, 620.0)
const GLINT_CELL := 190.0

## Round 3: what passes in FRONT of the creatures (drawn last by the game): a few big out-of-focus bubbles nearer
## to the eye than the world (they slide past faster: depth), and in the sunlit top 45 m tiny specks that catch
## the light and wink. All faint: nothing here may hide a creature.
static func draw_front(ci: CanvasItem, s: Vector2, cam: Vector2, zoom: float, clock: float, upm: float, voodoo: bool) -> void:
	if not (layers & 32):
		return
	var z := maxf(zoom, 0.02)
	var o := _octave(z)
	var c := s * 0.5
	var k := clampf(z * o, 0.7, 1.4)
	var cell := FRONT_CELL * o
	var pc := cam * FRONT_PAR
	var halfw := s / (2.0 * z)
	var ring := _ring_tex()
	var tint := Color(0.8, 0.95, 1.0) if not voodoo else Color(0.9, 0.75, 1.0)
	for cy in range(int(floorf((pc.y - halfw.y) / cell.y)) - 1, int(floorf((pc.y + halfw.y) / cell.y)) + 2):
		for cx in range(int(floorf((pc.x - halfw.x) / cell.x)) - 1, int(floorf((pc.x + halfw.x) / cell.x)) + 2):
			var h := _hash(cx, cy, 81)
			if h > 0.3:
				continue
			var rise := fposmod(_hash(cx, cy, 82) + clock * (0.012 + 0.02 * h), 1.0)
			var wp := Vector2((float(cx) + 0.5 + 0.4 * sin(rise * 9.0 + h * 30.0) * 0.3 + 0.4 * (_hash(cx, cy, 83) - 0.5)) * cell.x, (float(cy) + 1.0 - rise) * cell.y)
			if wp.y / FRONT_PAR < 30.0 * o:          # never above the surface
				continue
			var sp := (wp - pc) * z + c
			var r := (26.0 + 46.0 * _hash(cx, cy, 84)) * k
			var a := sin(rise * PI) * (0.05 + 0.05 * _hash(cx, cy, 85))
			Art.soft(ci, sp, Vector2.ONE * r * 1.25, Color(tint, a))
			ci.draw_texture_rect(ring, Rect2(sp.x - r, sp.y - r, r * 2.0, r * 2.0), false, Color(tint, a * 1.3))
			Art.soft(ci, sp + Vector2(-r, -r) * 0.4, Vector2.ONE * r * 0.3, Color(1, 1, 1, a * 1.6))
	# specks that catch the sun
	if voodoo or (cam.y - halfw.y) / upm > 45.0:
		return
	var gcell := GLINT_CELL * o
	for cy in range(int(floorf((cam.y - halfw.y) / gcell)) - 1, int(floorf((cam.y + halfw.y) / gcell)) + 2):
		for cx in range(int(floorf((cam.x - halfw.x) / gcell)) - 1, int(floorf((cam.x + halfw.x) / gcell)) + 2):
			var h := _hash(cx, cy + int(o) * 613, 91)
			if h > 0.4:
				continue
			var wp := Vector2((float(cx) + _hash(cx, cy, 92)) * gcell + sin(clock * 0.3 + h * 50.0) * 10.0 * o, (float(cy) + _hash(cx, cy, 93)) * gcell + cos(clock * 0.26 + h * 70.0) * 10.0 * o)
			var dm := wp.y / upm
			if dm < 0.6 or dm > 45.0:
				continue
			var tw := pow(maxf(sin(clock * (1.5 + 3.0 * h) + h * 90.0), 0.0), 6.0) * (1.0 - dm / 45.0)
			if tw < 0.05:
				continue
			var sp := (wp - cam) * z + c
			Art.soft(ci, sp, Vector2(7.0, 7.0) * k, Color(1.0, 0.97, 0.8, 0.5 * tw))
			Art.disc(ci, sp, 1.4 * k, Color(1, 1, 1, tw))

static func _draw_far(ci: CanvasItem, s: Vector2, c: Vector2, cam: Vector2, z: float, o: float, clock: float, upm: float, water: Color, voodoo: bool) -> void:
	var cell := FAR_CELL * o
	var pc := cam * FAR_PAR
	var halfw := s / (2.0 * z)
	var cy0 := int(floorf((pc.y - halfw.y) / cell.y)) - 1
	var cy1 := int(floorf((pc.y + halfw.y) / cell.y)) + 1
	for cy in range(cy0, cy1 + 1):
		# each row drifts its own way at its own pace
		var dir := 1.0 if _hash(cy, 7, 3) > 0.5 else -1.0
		var drift := clock * (10.0 + 22.0 * _hash(cy, 11, 4)) * o * dir
		var cx0 := int(floorf((pc.x - halfw.x - drift) / cell.x)) - 1
		var cx1 := int(floorf((pc.x + halfw.x - drift) / cell.x)) + 1
		for cx in range(cx0, cx1 + 1):
			var h := _hash(cx, cy, 1)
			if h > FAR_FILL:
				continue
			var h2 := _hash(cx, cy, 2)
			var h3 := _hash(cx, cy, 5)
			var wp := Vector2((float(cx) + 0.2 + 0.6 * h2) * cell.x + drift, (float(cy) + 0.25 + 0.5 * h3) * cell.y + sin(clock * 0.4 + h * 40.0) * 14.0 * o)
			var sp := (wp - pc) * z + c
			# how deep the water is where this one shows on screen (the far layer has no depth of its own)
			var dm := (cam.y + (sp.y - c.y) / z) / upm
			if dm < 1.5:
				continue
			var f := clampf(dm / 150.0, 0.0, 1.0)
			var kind := "fish"
			var k := h / FAR_FILL
			var size := 150.0 + 190.0 * h3
			if dm < 40.0:
				kind = "school" if k < 0.6 else ("turtle" if k < 0.8 else "fish")
			elif dm < 140.0:
				kind = "shark" if k < 0.3 else ("manta" if k < 0.5 else ("school" if k < 0.75 else "jelly"))
			else:
				kind = "whale" if k < 0.3 else ("squid" if k < 0.55 else "jelly")
			if kind == "whale":
				size *= 2.1
			elif kind == "squid" or kind == "shark" or kind == "manta":
				size *= 1.35
			var len_px := size * o * z
			if sp.x < -len_px or sp.x > s.x + len_px or sp.y < -len_px or sp.y > s.y + len_px:
				continue
			# near the surface: a darker shape against bright water; in the deep: a paler ghost against the dark
			var pale := water.lerp(Color(0.4, 0.62, 0.9) if not voodoo else Color(0.7, 0.5, 0.95), 0.2 + 0.12 * f)
			var col := Color(water.darkened(0.55).lerp(pale, smoothstep(0.1, 0.33, f)), lerpf(0.5, 0.6, f))
			if kind == "school":
				var n := 6 + int(h2 * 5.0)
				for i in n:
					var a := _hash(cx * 31 + i, cy, 6)
					var b := _hash(cx * 31 + i, cy, 8)
					var off := Vector2((a - 0.5) * len_px * 1.5 + sin(clock * 0.9 + float(i) * 1.7) * len_px * 0.03, (b - 0.5) * len_px * 0.7 + sin(clock * 1.3 + float(i) * 2.3) * len_px * 0.02)
					_stamp(ci, "fish", sp + off, len_px * (0.16 + 0.08 * b), dir, col)
				continue
			if kind == "jelly":
				# jellyfish hang head-up in small groups; in the deep each carries its own light
				var glow_col: Color = MOTE_COLS[int(h2 * 4.99)] if not voodoo else Color("d58bff")
				for i in 1 + int(h3 * 3.0):
					var jp := sp + Vector2(float(i) * len_px * 0.45 * (1.0 if i % 2 == 0 else -1.0), sin(clock * 0.7 + float(i) * 2.0 + h * 20.0) * len_px * 0.06 + float(i) * len_px * 0.18)
					var jl := len_px * (0.5 - 0.08 * float(i))
					ci.draw_set_transform(jp, -PI * 0.5 + sin(clock * 0.5 + float(i) + h * 9.0) * 0.15, Vector2.ONE)
					if f > 0.35:
						var pulse := 0.6 + 0.4 * sin(clock * 1.6 + float(i) * 1.3 + h * 30.0)
						Art.soft(ci, Vector2(jl * 0.15, 0.0), Vector2(jl * 0.55, jl * 0.5), Color(glow_col, 0.2 * pulse * smoothstep(0.35, 0.8, f)))
						_stamp(ci, "jelly", Vector2.ZERO, jl, 1.0, Color(col.lerp(glow_col, 0.45 * smoothstep(0.35, 0.8, f)), col.a))
					else:
						_stamp(ci, "jelly", Vector2.ZERO, jl, 1.0, col)
				ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				continue
			_stamp(ci, kind, sp, len_px, dir, col)
			if kind == "squid" and f > 0.5:         # the deep squid shows two faint eye-lights
				Art.soft(ci, sp + Vector2(len_px * 0.06 * dir, 0.0), Vector2.ONE * len_px * 0.05, Color(0.6, 1.0, 0.9, 0.35))

## Living lights in the dark: sparse from ~70 m, thick below ~200 m. Each drifts a little and twinkles.
static func _draw_motes(ci: CanvasItem, s: Vector2, c: Vector2, cam: Vector2, z: float, o: float, clock: float, upm: float) -> void:
	var deepest := (cam.y + c.y / z) / upm
	if deepest < 70.0:
		return
	var cell := MOTE_CELL * o
	var pc := cam * MOTE_PAR
	var halfw := s / (2.0 * z)
	var cx0 := int(floorf((pc.x - halfw.x) / cell)) - 1
	var cx1 := int(floorf((pc.x + halfw.x) / cell)) + 1
	var cy0 := int(floorf((pc.y - halfw.y) / cell)) - 1
	var cy1 := int(floorf((pc.y + halfw.y) / cell)) + 1
	for cy in range(cy0, cy1 + 1):
		for cx in range(cx0, cx1 + 1):
			var h := _hash(cx, cy, 21)
			var wp := Vector2((float(cx) + _hash(cx, cy, 22)) * cell + sin(clock * 0.3 + h * 50.0) * 18.0 * o, (float(cy) + _hash(cx, cy, 23)) * cell + cos(clock * 0.24 + h * 70.0) * 18.0 * o)
			var sp := (wp - pc) * z + c
			var dm := (cam.y + (sp.y - c.y) / z) / upm
			if h > clampf((dm - 70.0) / 260.0, 0.0, 0.5):
				continue
			var tw := 0.5 + 0.5 * sin(clock * (1.2 + 2.0 * h) + h * 90.0)
			var col: Color = MOTE_COLS[int(_hash(cx, cy, 24) * 4.99)]
			var r := (1.6 + 2.4 * _hash(cx, cy, 25)) * clampf(z * o, 0.7, 1.4)
			Art.soft(ci, sp, Vector2.ONE * r * 5.0, Color(col, 0.16 + 0.2 * tw))
			Art.disc(ci, sp, r * (0.7 + 0.3 * tw), Color(col.lightened(0.4), 0.45 + 0.5 * tw))

## Strings of bubbles rising and wobbling; each bubble fades in at the bottom of its climb and out at the top.
static func _draw_bubbles(ci: CanvasItem, s: Vector2, c: Vector2, cam: Vector2, z: float, o: float, clock: float) -> void:
	var cell := BUBBLE_CELL * o
	var pc := cam * BUBBLE_PAR
	var halfw := s / (2.0 * z)
	var cx0 := int(floorf((pc.x - halfw.x) / cell.x)) - 1
	var cx1 := int(floorf((pc.x + halfw.x) / cell.x)) + 1
	var cy0 := int(floorf((pc.y - halfw.y) / cell.y)) - 1
	var cy1 := int(floorf((pc.y + halfw.y) / cell.y)) + 1
	var tex := _ring_tex()
	var k := clampf(z * o, 0.7, 1.4)
	for cy in range(cy0, cy1 + 1):
		for cx in range(cx0, cx1 + 1):
			var h := _hash(cx, cy, 31)
			if h > 0.4:
				continue
			var x := (float(cx) + 0.15 + 0.7 * _hash(cx, cy, 32)) * cell.x
			for i in 6:
				var hb := _hash(cx * 7 + i, cy, 33)
				var f := fposmod(float(i) / 6.0 + hb * 0.1 + clock * (0.05 + 0.05 * h / 0.4), 1.0)
				var wp := Vector2(x + sin(f * 19.0 + float(i) * 2.1) * 12.0 * o, (float(cy) + 1.0 - f) * cell.y)
				if wp.y - cam.y * BUBBLE_PAR + cam.y < 12.0:      # never above the surface
					continue
				var sp := (wp - pc) * z + c
				var r := (3.5 + 5.5 * hb) * k * (0.6 + 0.4 * f)
				var a := sin(f * PI) * 0.55
				ci.draw_texture_rect(tex, Rect2(sp.x - r, sp.y - r, r * 2.0, r * 2.0), false, Color(0.82, 0.95, 1.0, a))
				Art.disc(ci, sp + Vector2(-r, -r) * 0.36, maxf(r * 0.2, 0.8), Color(1, 1, 1, a * 0.9))
