extends Node2D

## DEATH sky, drawn in screen space behind the world: a dusk gradient, a
## big moon, twinkling stars and two lines of graveyard hills (crosses,
## dead trees) that slide slower than the ground (parallax), plus low mist.
## Cheap on purpose: one gradient picture, two polygons, a handful of
## rectangles and lines (docs gotcha: few draw_colored_polygon calls).
## 2026-12-16 ("DOOM AND GLOOM", Heather's ideas): three moods (`mood` = engine.sky): night (the moon crosses
## the sky as the battle goes on, stars, bats), dusk (a red sun sinking, the first bats), gloom (grey overcast,
## a pale sun behind drifting clouds, lightning far off). `progress` 0..1 moves the moon / sun over the battle.

var size := Vector2(1280, 720)
var focus := Vector2.ZERO     # camera centre in world units
var zoom := 1.0
var time := 0.0
var _grad: GradientTexture2D
var _disc: GradientTexture2D
var _stars := []
var _far := PackedVector2Array()
var _near := PackedVector2Array()
var _far_marks := PackedVector2Array()
var _near_marks := PackedVector2Array()
const SPAN := 4096.0          # hill lines repeat every SPAN screen units
var mood := "night"
var progress := 0.0           # 0 at the first turn .. 1 late in the battle
var wind := 0.0               # the battle's wind (clouds drift with it)
var _grads := {}
var _bat_tex: ImageTexture    # 3 wing frames of a bat, side by side (made in code)
var _bats := []               # {x, y, sp, ph, s} in screen fractions
var _clouds := []
var _flash := 0.0
var _bolt := PackedVector2Array()
var _next_flash := 6.0
const MOODS := {
	"night": {"g": [Color(0.07, 0.05, 0.14), Color(0.2, 0.11, 0.26), Color(0.42, 0.22, 0.32)],
		"far": Color(0.17, 0.1, 0.22), "near": Color(0.11, 0.07, 0.15), "mist": Color(0.6, 0.45, 0.65, 0.18), "stars": 1.0, "bats": 14},
	"dusk": {"g": [Color(0.12, 0.05, 0.16), Color(0.42, 0.12, 0.2), Color(0.86, 0.36, 0.2)],
		"far": Color(0.24, 0.08, 0.14), "near": Color(0.14, 0.05, 0.1), "mist": Color(0.85, 0.45, 0.4, 0.2), "stars": 0.35, "bats": 7},
	"gloom": {"g": [Color(0.16, 0.18, 0.2), Color(0.27, 0.3, 0.3), Color(0.42, 0.45, 0.42)],
		"far": Color(0.16, 0.18, 0.18), "near": Color(0.09, 0.11, 0.11), "mist": Color(0.7, 0.75, 0.72, 0.22), "stars": 0.0, "bats": 0},
}

func _ready() -> void:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([Color(0.07, 0.05, 0.14), Color(0.2, 0.11, 0.26), Color(0.42, 0.22, 0.32)])
	_grad = GradientTexture2D.new()
	_grad.gradient = g
	_grad.fill_from = Vector2(0, 0)
	_grad.fill_to = Vector2(0, 1)
	_grad.width = 4
	_grad.height = 256
	for k in MOODS:                          # one gradient picture per mood (night's is the old one)
		var gm := Gradient.new()
		gm.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		gm.colors = PackedColorArray(MOODS[k]["g"])
		var gt := GradientTexture2D.new()
		gt.gradient = gm
		gt.fill_from = Vector2(0, 0)
		gt.fill_to = Vector2(0, 1)
		gt.width = 4
		gt.height = 256
		_grads[k] = gt
	_bat_tex = _make_bats()
	var d := Gradient.new()
	d.set_color(0, Color(1, 1, 1, 1))
	d.set_color(1, Color(1, 1, 1, 0))
	_disc = GradientTexture2D.new()
	_disc.gradient = d
	_disc.fill = GradientTexture2D.FILL_RADIAL
	_disc.fill_from = Vector2(0.5, 0.5)
	_disc.fill_to = Vector2(1.0, 0.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in 90:
		_stars.append([rng.randf(), rng.randf() * 0.6, rng.randf_range(1.0, 2.6), rng.randf() * TAU])
	_far = _hills(rng, 330.0, 90.0, _far_marks, 0.9)
	_near = _hills(rng, 250.0, 120.0, _near_marks, 1.3)
	var br := RandomNumberGenerator.new()    # (own rng: the stars and hills stay as they were)
	br.seed = 1313
	for flock in 3:
		var fx := br.randf()
		var fy := br.randf_range(0.08, 0.4)
		var dirn := -1.0 if flock == 1 else 1.0
		for i in 6:
			_bats.append({"x": fx + br.randf_range(-0.06, 0.06), "y": fy + br.randf_range(-0.05, 0.05),
					"sp": dirn * br.randf_range(0.035, 0.06), "ph": br.randf() * TAU, "s": br.randf_range(0.7, 1.3)})
	for i in 7:
		_clouds.append({"x": br.randf() * 1.6 - 0.3, "y": br.randf_range(0.02, 0.38), "w": br.randf_range(0.5, 0.9),
				"h": br.randf_range(0.12, 0.22), "sp": br.randf_range(0.6, 1.4), "d": br.randf_range(0.0, 1.0)})

## A bat in three wing positions (up, level, down), 32 x 16 each, white (tinted when drawn).
func _make_bats() -> ImageTexture:
	var img := Image.create(96, 16, false, Image.FORMAT_RGBA8)
	for f in 3:
		var lift: float = [-1.0, 0.0, 0.8][f]
		for y in 16:
			for x in 32:
				var dx := float(x) - 15.5
				var dy := float(y) - 8.0
				var on := (dx / 2.6) * (dx / 2.6) + (dy / 3.6) * (dy / 3.6) <= 1.0          # body
				on = on or (absf(dx) < 2.2 and dy > -6.5 and dy < -3.0 and absf(absf(dx) - 1.4) < 0.9)   # ears
				var ax := absf(dx)
				if ax >= 2.0 and ax <= 15.0:                                             # wings, scalloped
					var yt := lift * (ax / 15.0) * 6.0 - 1.5
					var yb := yt + 4.2 * (1.0 - ax / 16.0) + 1.2 * absf(sin(ax * 0.75)) + 0.5
					on = on or (dy >= yt and dy <= yb)
				if on:
					img.set_pixel(f * 32 + x, y, Color(1, 1, 1, 1))
	return ImageTexture.create_from_image(img)

## A hill line over SPAN (y = height above the horizon) with cross / tree marks.
func _hills(rng: RandomNumberGenerator, base: float, amp: float, marks: PackedVector2Array, mark_k: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var x := 0.0
	var ph1 := rng.randf() * TAU
	var ph2 := rng.randf() * TAU
	while x <= SPAN * 2.0:
		var y := base + sin(x / 260.0 + ph1) * amp * 0.6 + sin(x / 97.0 + ph2) * amp * 0.25
		pts.append(Vector2(x, y))
		if rng.randf() < 0.22:
			marks.append(Vector2(x, y))
			marks.append(Vector2(rng.randf_range(0.6, 1.4) * mark_k, float(rng.randi_range(0, 2))))
		x += 32.0
	return pts

func _process(dt: float) -> void:
	time += dt
	for b in _bats:
		b["x"] = fposmod(b["x"] + b["sp"] * dt + 0.2, 1.4) - 0.2
	for c in _clouds:
		c["x"] = fposmod(c["x"] + (0.004 + wind * 0.012) * c["sp"] * dt + 0.6, 2.2) - 0.6
	_flash = maxf(0.0, _flash - dt * 3.0)
	if mood == "gloom":
		_next_flash -= dt
		if _next_flash <= 0.0:                 # lightning far off: a jagged bolt, the sky lights up
			_next_flash = randf_range(9.0, 26.0)
			_flash = 1.0
			_bolt = PackedVector2Array()
			var x := randf_range(0.1, 0.9)
			var y := 0.05
			while y < 0.55:
				var nx := x + randf_range(-0.03, 0.03)
				var ny := y + randf_range(0.04, 0.08)
				_bolt.append_array([Vector2(x, y), Vector2(nx, ny)])
				x = nx
				y = ny
	queue_redraw()

func _draw() -> void:
	var md: Dictionary = MOODS.get(mood, MOODS["night"])
	draw_texture_rect(_grads.get(mood, _grad), Rect2(Vector2.ZERO, size), false)
	var sk: float = md["stars"]
	if sk > 0.0:
		for s in _stars:
			if s[1] > 0.6 * sk + 0.05:
				continue                         # dusk: only the high stars are out yet
			var a: float = (0.45 + 0.55 * absf(sin(time * 0.8 + s[3]))) * (1.0 if sk >= 1.0 else 0.55)
			var p := Vector2(fposmod(s[0] * size.x - focus.x * 0.02, size.x), s[1] * size.y)
			draw_rect(Rect2(p, Vector2(s[2], s[2])), Color(1, 0.95, 0.85, a))
	var pk := clampf(progress, 0.0, 1.0)
	if mood == "dusk":                         # a big red sun going down over the battle
		var sun := Vector2(size.x * (0.7 - 0.12 * pk) - focus.x * 0.03, size.y * (0.4 + 0.2 * pk) - focus.y * 0.02)
		var sr := size.y * 0.1
		draw_texture_rect(_disc, Rect2(sun - Vector2(sr, sr) * 5.0, Vector2(sr, sr) * 10.0), false, Color(1.0, 0.45, 0.2, 0.3))
		draw_texture_rect(_disc, Rect2(sun - Vector2(sr, sr) * 1.8, Vector2(sr, sr) * 3.6), false, Color(1.0, 0.6, 0.3, 0.5))
		draw_circle(sun, sr, Color(1.0, 0.42, 0.22))
		for k in 3:                            # thin cloud bars across it
			var cy := sun.y - sr * 0.3 + k * sr * 0.42
			draw_rect(Rect2(sun.x - sr * 1.6, cy, sr * 3.2, sr * 0.09), Color(0.42, 0.12, 0.2, 0.75))
	elif mood == "gloom":                      # a pale sun behind the overcast
		var sun := Vector2(size.x * (0.3 + 0.4 * pk) - focus.x * 0.03, size.y * (0.16 + 0.04 * sin(pk * PI)) - focus.y * 0.02)
		var sr := size.y * 0.07
		draw_texture_rect(_disc, Rect2(sun - Vector2(sr, sr) * 3.0, Vector2(sr, sr) * 6.0), false, Color(0.95, 0.95, 0.85, 0.22))
		draw_texture_rect(_disc, Rect2(sun - Vector2(sr, sr), Vector2(sr, sr) * 2.0), false, Color(0.95, 0.95, 0.88, 0.7))
	else:                                      # night: the moon crosses the sky as the battle goes on
		var moon := Vector2(size.x * (0.82 - 0.6 * pk) - focus.x * 0.03, size.y * (0.26 - 0.12 * sin(pk * PI)) - focus.y * 0.02)
		var mr := size.y * 0.09
		draw_texture_rect(_disc, Rect2(moon - Vector2(mr, mr) * 3.5, Vector2(mr, mr) * 7.0), false, Color(0.95, 0.75, 0.9, 0.22))
		draw_circle(moon, mr, Color(0.96, 0.93, 0.84))
		draw_circle(moon + Vector2(mr * 0.3, -mr * 0.2), mr * 0.22, Color(0.86, 0.82, 0.74))
		draw_circle(moon + Vector2(-mr * 0.35, mr * 0.3), mr * 0.14, Color(0.86, 0.82, 0.74))
	if mood == "gloom":
		for c in _clouds:                      # heavy cloud banks drifting with the wind
			var cw: float = c["w"] * size.x
			var ch: float = c["h"] * size.y
			var cp := Vector2(c["x"] * size.x - focus.x * 0.04, c["y"] * size.y)
			var cc := Color(0.12, 0.14, 0.15, 0.55).lerp(Color(0.3, 0.33, 0.33, 0.5), c["d"])
			draw_texture_rect(_disc, Rect2(cp - Vector2(cw, ch) / 2.0, Vector2(cw, ch)), false, cc)
		if _flash > 0.0:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.85, 0.9, 1.0, 0.22 * _flash))
			var pts := PackedVector2Array()
			for p in _bolt:
				pts.append(Vector2(p.x * size.x, p.y * size.y))
			if pts.size() >= 2:
				draw_multiline(pts, Color(0.9, 0.95, 1.0, _flash), 2.0)
	var nb: int = md["bats"]
	if nb > 0 and _bat_tex:                    # bats flitting across in loose flocks
		var bw := 32.0
		for i in mini(nb, _bats.size()):
			var b: Dictionary = _bats[i]
			var f := int(fposmod(time * 11.0 + b["ph"] * 3.0, 4.0))
			f = [0, 1, 2, 1][f]
			var sc: float = b["s"] * size.y / 720.0
			var bp := Vector2(b["x"] * size.x - focus.x * 0.05, b["y"] * size.y + sin(time * 2.6 + b["ph"]) * 10.0 * sc)
			bp.x = fposmod(bp.x + 64.0, size.x + 128.0) - 64.0
			var dst := Rect2(bp, Vector2(bw, 16) * sc)
			if b["sp"] < 0:
				dst = Rect2(bp + Vector2(bw * sc, 0), Vector2(-bw, 16) * sc)
			draw_texture_rect_region(_bat_tex, dst, Rect2(f * bw, 0, bw, 16), Color(0.05, 0.03, 0.07, 0.95))
	var horizon := size.y * 0.62 - (focus.y - 600.0) * zoom * 0.15
	var fc: Color = md["far"]
	var nc: Color = md["near"]
	if _flash > 0.0:                           # the hills stand out for a moment in the lightning
		fc = fc.lerp(Color(0.45, 0.5, 0.55), _flash * 0.5)
	_draw_line_of(_far, _far_marks, 0.18, horizon, fc)
	_draw_line_of(_near, _near_marks, 0.4, horizon + size.y * 0.12, nc)
	var mist := horizon + size.y * 0.2
	draw_texture_rect(_disc, Rect2(Vector2(-size.x * 0.3, mist - size.y * 0.12), Vector2(size.x * 1.6, size.y * 0.3)), false, md["mist"])

func _draw_line_of(pts: PackedVector2Array, marks: PackedVector2Array, par: float, horizon: float, col: Color) -> void:
	var shift := fposmod(focus.x * zoom * par, SPAN)
	var poly := PackedVector2Array()
	for p in pts:
		var x := p.x - shift
		if x < -64.0 or x > size.x + 64.0:
			continue
		poly.append(Vector2(x, horizon - p.y * 0.5 + 120.0))
	if poly.size() < 2:
		return
	poly.append(Vector2(poly[poly.size() - 1].x, size.y + 10))
	poly.append(Vector2(poly[0].x, size.y + 10))
	draw_colored_polygon(poly, col)
	var lines := PackedVector2Array()
	for k in range(0, marks.size(), 2):
		var m := marks[k]
		var x2 := m.x - shift
		if x2 < -40.0 or x2 > size.x + 40.0:
			continue
		var base := Vector2(x2, horizon - m.y * 0.5 + 122.0)
		var s: float = marks[k + 1].x * 14.0
		if int(marks[k + 1].y) == 2:      # dead tree
			lines.append_array([base, base + Vector2(0, -s * 3.0), base + Vector2(0, -s * 2.0), base + Vector2(-s, -s * 2.8),
					base + Vector2(0, -s * 2.4), base + Vector2(s * 0.9, -s * 3.2)])
		else:                              # cross
			lines.append_array([base, base + Vector2(0, -s * 1.6), base + Vector2(-s * 0.5, -s * 1.15), base + Vector2(s * 0.5, -s * 1.15)])
	if not lines.is_empty():
		draw_multiline(lines, col, 3.0)
