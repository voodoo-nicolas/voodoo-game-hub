extends RefCounted

## City Defense RELOADED backdrops, painted once into one picture per mission
## (one draw call a frame instead of hundreds of shapes):
##   0 Harvest Fields: warm dusk, rolling hills, farmhouses, barn, silo, windmill
##   1 Old Town: twilight, a low row of 1-2 storey shops, steeple, water tower
##   2 Riverside City: night, mid-rise blocks, many warm windows, a few neon trims
##   3 Neon Metropolis: tall towers lit cyan / pink / gold, signs, a pink haze
##   4 Harbour Docks: moonlit sea, cranes, stacked containers, a lighthouse
##   5 Capital Siege: blood-red dusk, a domed capitol, columns, an obelisk
##   (owner 2026-12-30, "more levels":)
##   6 Dune Refinery: a low sun over dunes, storage tanks, pipes, burning flare stacks
##   7 Frozen Pass: pale mountains, snowed-in lodges, pines, a cable car
##   8 Volcano Island: an erupting cone, lava streams, black rock, bunkers
##   9 Night Airport: runway lights, a control tower, hangars, parked airliners
##   10 Rocket Coast: dawn over the sea, rockets on their gantries, a radar dish
##   11 The Last City: broken towers under a green storm, one lit block still standing
## Everything is drawn in code here (no picture files).

## Roof tops of the front buildings in the last bake, Vector2(middle x, roof y):
## the engine puts its fortified rooftop pads on some of them (owner 2026-12-09).
static var roofs: Array = []

static func bake(m: int, size: Vector2, ground: float, seed_: int = 7) -> ImageTexture:
	roofs = []
	var w := maxi(16, int(size.x))
	var h := maxi(16, int(size.y))
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var r := RandomNumberGenerator.new()
	r.seed = seed_ + m * 101
	var g := int(ground)
	match m:
		0: _farm(img, r, g)
		1: _town(img, r, g)
		2: _city(img, r, g)
		3: _metro(img, r, g)
		4: _harbour(img, r, g)
		5: _capital(img, r, g)
		6: _dunes(img, r, g)
		7: _pass(img, r, g)
		8: _volcano(img, r, g)
		9: _airport(img, r, g)
		10: _rockets(img, r, g)
		_: _last_city(img, r, g)
	return ImageTexture.create_from_image(img)

# ---------- painting helpers ----------

static func _rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	var x0 := clampi(x, 0, img.get_width())
	var y0 := clampi(y, 0, img.get_height())
	var x1 := clampi(x + w, 0, img.get_width())
	var y1 := clampi(y + h, 0, img.get_height())
	if x1 > x0 and y1 > y0:
		img.fill_rect(Rect2i(x0, y0, x1 - x0, y1 - y0), c)

## A see-through rectangle mixed over what is there.
static func _glow(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	var x0 := clampi(x, 0, img.get_width())
	var y0 := clampi(y, 0, img.get_height())
	var x1 := clampi(x + w, 0, img.get_width())
	var y1 := clampi(y + h, 0, img.get_height())
	if x1 <= x0 or y1 <= y0:
		return
	var src := Image.create(x1 - x0, y1 - y0, false, Image.FORMAT_RGBA8)
	src.fill(c)
	img.blend_rect(src, Rect2i(0, 0, x1 - x0, y1 - y0), Vector2i(x0, y0))

static func _sky(img: Image, stops: Array, to_y: int) -> void:
	for y in to_y:
		var k := float(y) / maxf(1.0, to_y - 1)
		var seg := minf(k * (stops.size() - 1), stops.size() - 1.001)
		var i := int(seg)
		_rect(img, 0, y, img.get_width(), 1, (stops[i] as Color).lerp(stops[i + 1], seg - i))

## Isosceles triangle (roofs, spires) from its tip down to base_y.
static func _tri(img: Image, cx: float, top: int, half: float, base_y: int, c: Color) -> void:
	var hh := maxi(1, base_y - top)
	for y in range(top, base_y):
		var k := float(y - top) / hh
		var hw := half * k
		_rect(img, int(cx - hw), y, maxi(1, int(hw * 2.0)), 1, c)

static func _disc(img: Image, cx: float, cy: float, rad: float, c: Color) -> void:
	for y in range(int(cy - rad), int(cy + rad) + 1):
		var dy := float(y) - cy
		if absf(dy) > rad:
			continue
		var hw := sqrt(rad * rad - dy * dy)
		_rect(img, int(cx - hw), y, maxi(1, int(hw * 2.0)), 1, c)

static func _line(img: Image, a: Vector2, b: Vector2, wd: int, c: Color) -> void:
	var n := int(a.distance_to(b))
	for i in n + 1:
		var p := a.lerp(b, float(i) / maxf(1.0, n))
		_rect(img, int(p.x) - wd / 2, int(p.y) - wd / 2, wd, wd, c)

static func _stars(img: Image, r: RandomNumberGenerator, n: int, to_y: int, a: float) -> void:
	for i in n:
		var c := Color(1, 1, 1, r.randf_range(0.3, 1.0) * a)
		_glow(img, r.randi_range(0, img.get_width() - 1), r.randi_range(0, to_y), 2, 2, c)

## Windows on a block: rows and columns, some lit.
static func _windows(img: Image, r: RandomNumberGenerator, x: int, y: int, w: int, h: int, cw: int, ch: int,
		gap_x: int, gap_y: int, lit: float, cols: Array, dark: Color) -> void:
	var yy := y + gap_y
	while yy + ch <= y + h - 2:
		var xx := x + gap_x
		while xx + cw <= x + w - gap_x + 1:
			if r.randf() < lit:
				_rect(img, xx, yy, cw, ch, cols[r.randi_range(0, cols.size() - 1)])
			else:
				_rect(img, xx, yy, cw, ch, dark)
			xx += cw + gap_x
		yy += ch + gap_y

# ---------- 0: Harvest Fields ----------

static func _farm(img: Image, r: RandomNumberGenerator, g: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	_sky(img, [Color("2b1e45"), Color("6e3d6b"), Color("d0694f"), Color("f5a65b"), Color("fbd38a")], g)
	_stars(img, r, 30, int(g * 0.25), 0.6)
	_disc(img, w * 0.68, g - 70.0, 46.0, Color("ffe3a3"))
	_disc(img, w * 0.68, g - 70.0, 40.0, Color("fff1c9"))
	# Thin clouds.
	for i in 5:
		_glow(img, r.randi_range(-60, w), r.randi_range(int(g * 0.22), int(g * 0.6)), r.randi_range(90, 220), 4, Color(1, 0.85, 0.7, 0.25))
	# Far hills, then near hills.
	var ph := r.randf() * 10.0
	for x in w:
		var hy := g - 70.0 - 26.0 * sin(x * 0.009 + ph) - 14.0 * sin(x * 0.023 + ph * 2.0)
		_rect(img, x, int(hy), 1, g - int(hy), Color("7b4a6e"))
	for x in w:
		var hy := g - 30.0 - 16.0 * sin(x * 0.014 + ph * 3.0) - 8.0 * sin(x * 0.04)
		_rect(img, x, int(hy), 1, g - int(hy), Color("4a2e4a"))
	var sil := Color("2c1a2e")
	var warm := [Color("ffe9b0"), Color("ffd98a")]
	# Farm buildings spread out with open space between.
	var x := 14.0
	while x < w - 20:
		var kind := r.randi_range(0, 5)
		match kind:
			0, 1:  # farmhouse
				var bw := r.randi_range(44, 60)
				var bh := r.randi_range(24, 30)
				_rect(img, int(x), g - bh, bw, bh, sil)
				_tri(img, x + bw / 2.0, g - bh - 18, bw / 2.0 + 5, g - bh, sil)
				_rect(img, int(x + bw * 0.7), g - bh - 22, 6, 14, sil)
				for k in 2:
					if r.randf() < 0.55:
						_glow(img, int(x + 8 + k * (bw - 24)), g - bh + 7, 12, 14, Color(1, 0.85, 0.5, 0.25))
						_rect(img, int(x + 10 + k * (bw - 24)), g - bh + 9, 8, 9, warm[r.randi_range(0, 1)])
				x += bw + r.randi_range(40, 90)
			2:  # barn with a gambrel roof
				var bw2 := 64
				var bh2 := 30
				_rect(img, int(x), g - bh2, bw2, bh2, Color("3a1f26"))
				_tri(img, x + bw2 / 2.0, g - bh2 - 26, bw2 / 2.0 + 6, g - bh2, Color("3a1f26"))
				_line(img, Vector2(x + 20, g - 2), Vector2(x + 44, g - 22), 2, Color("5a3038"))
				_line(img, Vector2(x + 44, g - 2), Vector2(x + 20, g - 22), 2, Color("5a3038"))
				_rect(img, int(x + bw2 + 4), g - 66, 18, 66, sil)  # silo
				_disc(img, x + bw2 + 13, g - 66, 9, sil)
				x += bw2 + 22 + r.randi_range(40, 80)
			3:  # windmill
				_tri(img, x + 10, g - 70, 12, g, sil)
				var hub := Vector2(x + 10, g - 70)
				var a0 := r.randf() * TAU
				for k in 4:
					var a := a0 + k * PI / 2.0
					_line(img, hub, hub + Vector2(cos(a), sin(a)) * 28.0, 3, sil)
				x += 50 + r.randi_range(30, 70)
			4:  # trees
				for k in r.randi_range(2, 4):
					var tx := x + k * 16
					_rect(img, int(tx) + 4, g - 14, 4, 14, sil)
					_disc(img, tx + 6, g - 22 - r.randi_range(0, 8), 11 + r.randi_range(0, 4), Color("23152a"))
				x += 70 + r.randi_range(20, 60)
			5:  # open field: a fence
				for k in 6:
					_rect(img, int(x + k * 12), g - 12, 3, 12, sil)
				_rect(img, int(x), g - 9, 66, 2, sil)
				x += 80 + r.randi_range(30, 70)
	# A little church on the hill.
	var cx := int(w * 0.18)
	_rect(img, cx, g - 40, 30, 40, sil)
	_rect(img, cx + 9, g - 70, 12, 30, sil)
	_tri(img, cx + 15, g - 96, 8, g - 70, sil)
	_rect(img, cx + 14, g - 104, 2, 10, sil)
	_rect(img, cx + 11, g - 101, 8, 2, sil)
	_rect(img, cx + 12, g - 60, 6, 8, Color("ffe9b0"))
	# Ground: dark field and a dirt road.
	_rect(img, 0, g, w, h - g, Color("1d1220"))
	_rect(img, 0, g, w, 3, Color("4a3030"))
	_rect(img, 0, g + 30, w, 18, Color("2b1d1a"))
	for k in range(0, w, 28):
		_rect(img, k, g + 38, 14, 2, Color("6b5040"))

# ---------- 1: Old Town ----------

static func _town(img: Image, r: RandomNumberGenerator, g: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	_sky(img, [Color("161433"), Color("3b2656"), Color("7c3f6e"), Color("d9735f"), Color("efa56a")], g)
	_stars(img, r, 60, int(g * 0.4), 0.7)
	# Low hills far away.
	for x in w:
		var hy := g - 60.0 - 14.0 * sin(x * 0.011 + 1.3)
		_rect(img, x, int(hy), 1, g - int(hy), Color("4a2f55"))
	var sil := Color("1c1426")
	var face := Color("251a30")
	var warm := [Color("ffe2a0"), Color("ffcf7a"), Color("fff0c8")]
	# Water tower and steeple behind the street.
	var tx := int(w * 0.72)
	for k in 4:
		_rect(img, tx + k * 10, g - 90, 3, 90, sil)
	_rect(img, tx - 6, g - 128, 48, 40, sil)
	_tri(img, tx + 18, g - 150, 28, g - 128, sil)
	var sx := int(w * 0.3)
	_rect(img, sx, g - 110, 22, 110, sil)
	_tri(img, sx + 11, g - 160, 13, g - 110, sil)
	_rect(img, sx + 7, g - 96, 8, 12, Color("ffe2a0"))
	# The street: one and two storey buildings.
	var x := -4
	while x < w:
		var bw := r.randi_range(40, 78)
		var floors := r.randi_range(1, 2)
		var bh := 24 + floors * 26 + r.randi_range(0, 8)
		_rect(img, x, g - bh, bw, bh, face)
		_rect(img, x, g - bh - 4, bw, 4, sil)
		match r.randi_range(0, 3):
			0: _tri(img, x + bw / 2.0, g - bh - 20, bw / 2.0, g - bh, sil)
			1: _rect(img, x + bw - 12, g - bh - 14, 7, 12, sil)
			2: _rect(img, x + 4, g - bh - 10, bw - 8, 6, sil)
		_windows(img, r, x + 2, g - bh, bw - 4, bh - 22, 9, 12, 8, 10, 0.5, warm, Color("140e1c"))
		# Shop front with an awning.
		if r.randf() < 0.6:
			_rect(img, x + 6, g - 20, bw - 12, 14, Color("ffd890") if r.randf() < 0.6 else Color("3a2a40"))
			_rect(img, x + 3, g - 25, bw - 6, 5, Color("5a2a3a"))
		x += bw + r.randi_range(0, 6)
	# Street lamps.
	for k in range(30, w, 120):
		_rect(img, k, g - 34, 2, 34, Color("120c18"))
		_glow(img, k - 6, g - 40, 14, 10, Color(1, 0.85, 0.5, 0.35))
		_rect(img, k - 2, g - 37, 6, 4, Color("fff0c8"))
	_rect(img, 0, g, w, h - g, Color("16101c"))
	_rect(img, 0, g, w, 3, Color("3d2c45"))
	for k in range(0, w, 12):
		_rect(img, k + (6 if (k / 12) % 2 == 0 else 0), g + 18, 9, 4, Color("221a28"))

# ---------- 2: Riverside City ----------

static func _city(img: Image, r: RandomNumberGenerator, g: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	_sky(img, [Color("05081a"), Color("0d1433"), Color("1c2452"), Color("3b3a78")], g)
	_stars(img, r, 120, int(g * 0.6), 0.8)
	_disc(img, w * 0.2, g * 0.18, 26.0, Color("f2eedc"))
	_disc(img, w * 0.2 + 9, g * 0.18 - 5, 22.0, Color("0d1433"))
	# Back layer: plain silhouettes with a few dim windows.
	var x := -10
	while x < w:
		var bw := r.randi_range(30, 60)
		var bh := r.randi_range(80, 170)
		_rect(img, x, g - bh, bw, bh, Color("161c3a"))
		_windows(img, r, x, g - bh, bw, bh, 3, 4, 5, 7, 0.25, [Color("6a6a8a")], Color("161c3a"))
		x += bw + r.randi_range(2, 10)
	var warm := [Color("ffd98a"), Color("ffe9b8"), Color("fff6e0"), Color("ffc86a")]
	var neon := [Color("29e6ff"), Color("ff4fb8")]
	x = -6
	var n := 0
	while x < w:
		var bw2 := r.randi_range(44, 84)
		var bh2 := r.randi_range(70, 150)
		var body := Color("0e1228") if n % 2 == 0 else Color("121733")
		_rect(img, x, g - bh2, bw2, bh2, body)
		_windows(img, r, x + 2, g - bh2, bw2 - 4, bh2, 5, 6, 5, 6, 0.6, warm, Color("0a0d1e"))
		roofs.append(Vector2(x + bw2 / 2.0, g - bh2))
		if r.randf() < 0.5:
			_rect(img, x + bw2 / 2 - 2, g - bh2 - 16, 3, 16, body)
			_rect(img, x + bw2 / 2 - 2, g - bh2 - 18, 3, 3, Color("ff4040"))
		# Just a few neon trims (owner: lots of lights, few neon).
		if r.randf() < 0.22:
			var c: Color = neon[r.randi_range(0, 1)]
			_glow(img, x - 2, g - bh2 - 3, bw2 + 4, 7, Color(c, 0.35))
			_rect(img, x, g - bh2 - 1, bw2, 2, c)
		x += bw2 + r.randi_range(0, 8)
		n += 1
	# River with light reflections.
	_rect(img, 0, g, w, h - g, Color("070a18"))
	_rect(img, 0, g, w, 3, Color("2a3266"))
	for i in 140:
		var rx := r.randi_range(0, w)
		_rect(img, rx, g + r.randi_range(8, h - g - 4), r.randi_range(4, 16), 2, Color(1, 0.85, 0.5, r.randf_range(0.15, 0.5)))

# ---------- 3: Neon Metropolis ----------

static func _metro(img: Image, r: RandomNumberGenerator, g: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	_sky(img, [Color("02030c"), Color("080a24"), Color("1a0c34"), Color("3a1040")], g)
	_stars(img, r, 50, int(g * 0.3), 0.5)
	var neon := [Color("29e6ff"), Color("ff4fd8"), Color("ffb02e")]
	var wins := [Color("ffcf6a"), Color("ff6fd0"), Color("6fe8ff"), Color("ffe9b0")]
	# Three depths of towers, the far ones dim.
	for layer in 3:
		var dim: float = [0.35, 0.6, 1.0][layer]
		var top: float = [0.25, 0.32, 0.45][layer]
		var x := -20 + layer * 13
		while x < w:
			var bw := r.randi_range(36, 74) + layer * 6
			var bh := r.randi_range(int(g * top * 0.5), int(g * (top + 0.4)))
			var body := Color(0.03, 0.035, 0.09).lerp(Color("0a0b20"), layer / 2.0)
			_rect(img, x, g - bh, bw, bh, body)
			if layer == 2:
				roofs.append(Vector2(x + bw / 2.0, g - bh))
			var cols: Array = []
			for c in wins:
				cols.append(Color(c, dim))
			_windows(img, r, x + 2, g - bh, bw - 4, bh, 3, 4, 4, 5, 0.42 + 0.1 * layer, cols, body.lightened(0.03))
			var nc: Color = neon[r.randi_range(0, 2)]
			if layer >= 1 or r.randf() < 0.5:
				# Neon roof trim and a stripe down one side.
				_glow(img, x - 3, g - bh - 4, bw + 6, 8, Color(nc, 0.3 * dim))
				_rect(img, x, g - bh - 1, bw, 2, Color(nc, dim))
				if r.randf() < 0.6:
					var side := x if r.randf() < 0.5 else x + bw - 2
					_glow(img, side - 3, g - bh, 8, bh, Color(nc, 0.18 * dim))
					_rect(img, side, g - bh, 2, bh, Color(nc, dim))
			# Stepped crown or a spire.
			if r.randf() < 0.35:
				var cw := bw / 2
				_rect(img, x + bw / 4, g - bh - 24, cw, 24, body)
				_rect(img, x + bw / 4, g - bh - 25, cw, 2, Color(nc, dim))
				_rect(img, x + bw / 2 - 1, g - bh - 60, 2, 36, Color(nc, dim * 0.8))
			# Vertical sign board.
			if layer == 2 and r.randf() < 0.3:
				var sc: Color = neon[r.randi_range(0, 2)]
				var sy := g - bh + r.randi_range(20, maxi(21, bh / 2))
				_glow(img, x + bw - 6, sy - 3, 18, 66, Color(sc, 0.25))
				_rect(img, x + bw - 3, sy, 12, 60, Color(sc, 0.85))
				for k in 5:
					_rect(img, x + bw - 1, sy + 4 + k * 11, 8, 6, Color(1, 1, 1, 0.6))
			x += bw + r.randi_range(2, 14)
	# Pink haze low over the streets.
	for y in 60:
		_glow(img, 0, g - 60 + y, w, 1, Color(1.0, 0.3, 0.8, 0.004 * y))
	# Neon highway.
	_rect(img, 0, g, w, h - g, Color("05040e"))
	_glow(img, 0, g - 2, w, 8, Color(0.16, 0.9, 1.0, 0.35))
	_rect(img, 0, g, w, 2, Color("29e6ff"))
	for k in range(0, w, 34):
		_rect(img, k, g + 30, 18, 3, Color("ff4fd8"))
	_rect(img, 0, g + 58, w, 2, Color("ffb02e"))

# ---------- 4: Harbour Docks ----------

static func _harbour(img: Image, r: RandomNumberGenerator, g: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	_sky(img, [Color("040814"), Color("0b1a33"), Color("17345a"), Color("2c5277")], g)
	_stars(img, r, 90, int(g * 0.5), 0.7)
	_disc(img, w * 0.78, g * 0.16, 30.0, Color("f4f1e0"))
	_glow(img, int(w * 0.78) - 60, int(g * 0.16) - 60, 120, 120, Color(1, 1, 0.9, 0.06))
	# Far shore: low hills with dim lights.
	var sea_y := g - 70
	for x in w:
		var hh := int(18.0 + 10.0 * sin(x * 0.013) + 6.0 * sin(x * 0.041))
		_rect(img, x, sea_y - hh, 1, hh, Color("0c1a2e"))
	for i in 40:
		_rect(img, r.randi_range(0, w), sea_y - r.randi_range(2, 14), 2, 2, Color(1, 0.85, 0.5, 0.6))
	# Sea with moon path.
	_rect(img, 0, sea_y, w, 70, Color("0a2038"))
	for i in 120:
		var yy := sea_y + r.randi_range(2, 66)
		var near := float(yy - sea_y) / 70.0
		var xx := int(w * 0.78) + r.randi_range(-30 - int(near * 60), 30 + int(near * 60))
		_rect(img, xx, yy, r.randi_range(6, 20), 2, Color(1, 1, 0.85, r.randf_range(0.2, 0.6)))
	# Lighthouse on the left.
	_rect(img, 24, sea_y - 110, 18, 110, Color("d8d4c8"))
	for k in 4:
		_rect(img, 24, sea_y - 100 + k * 26, 18, 8, Color("b03030"))
	_rect(img, 20, sea_y - 122, 26, 12, Color("202830"))
	_glow(img, 0, sea_y - 130, 70, 28, Color(1, 0.9, 0.5, 0.35))
	# Cranes.
	for k in 3:
		var cx := int(w * (0.3 + 0.25 * k))
		var top := sea_y - r.randi_range(150, 200)
		var cc := Color("c9862a") if k % 2 == 0 else Color("2f6d8f")
		_rect(img, cx, top, 8, g - top, cc)
		_rect(img, cx - 60, top, 130, 6, cc)
		roofs.append(Vector2(cx + 4, top))
		_line(img, Vector2(cx + 4, top - 30), Vector2(cx - 60, top), 2, cc)
		_line(img, Vector2(cx + 4, top - 30), Vector2(cx + 70, top), 2, cc)
		_rect(img, cx - 40, top + 6, 2, 50, Color("1a1a1a"))
		_rect(img, cx + 2, top - 34, 4, 4, Color("ff4040"))
	# Stacked containers on the quay.
	var cols := [Color("b0392e"), Color("2e6fb0"), Color("d1a23a"), Color("3b8a4a"), Color("8a4ab0")]
	var x := 0
	while x < w:
		var cw := r.randi_range(48, 70)
		var stack := r.randi_range(1, 3)
		for k in stack:
			var cc: Color = cols[r.randi_range(0, cols.size() - 1)]
			_rect(img, x, g - (k + 1) * 18, cw - 2, 17, cc.darkened(0.35))
			for j in range(4, cw - 4, 6):
				_rect(img, x + j, g - (k + 1) * 18 + 2, 1, 13, cc.darkened(0.55))
		x += cw + r.randi_range(4, 24)
	# Quay.
	_rect(img, 0, g, w, h - g, Color("1b1e24"))
	_rect(img, 0, g, w, 3, Color("d1a23a"))
	for k in range(0, w, 40):
		_rect(img, k, g + 40, 20, 3, Color(1, 0.85, 0.3, 0.5))

# ---------- 5: Capital Siege ----------

static func _capital(img: Image, r: RandomNumberGenerator, g: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	_sky(img, [Color("12040a"), Color("3a0c14"), Color("7a1e1a"), Color("c8502a")], g)
	_stars(img, r, 30, int(g * 0.25), 0.4)
	# Smoke columns from the siege.
	for k in 4:
		var sx := r.randi_range(0, w)
		for y in range(g - 260, g, 4):
			var k2 := float(g - y) / 260.0
			_glow(img, sx - int(10 + k2 * 40) + int(sin(y * 0.03) * 12.0), y, int(20 + k2 * 80), 4, Color(0.08, 0.05, 0.06, 0.08))
	# Back skyline.
	var x := -10
	while x < w:
		var bw := r.randi_range(30, 64)
		var bh := r.randi_range(60, 150)
		_rect(img, x, g - bh, bw, bh, Color("2a0e14"))
		roofs.append(Vector2(x + bw / 2.0, g - bh))
		_windows(img, r, x, g - bh, bw, bh, 3, 4, 5, 7, 0.2, [Color("ff9a5a")], Color("2a0e14"))
		x += bw + r.randi_range(2, 10)
	# Obelisk.
	var ox := int(w * 0.14)
	_rect(img, ox - 7, g - 230, 14, 230, Color("3a1a1c"))
	_tri(img, ox, g - 252, 7.0, g - 230, Color("3a1a1c"))
	_rect(img, ox - 1, g - 256, 2, 4, Color("ff4040"))
	# Capitol: wide base, columns, drum, dome, lantern.
	var cx := w * 0.6
	var bw2 := int(minf(w * 0.55, 380.0))
	var base := Color("e6d6bc")
	var shade := Color("b9a68a")
	_rect(img, int(cx) - bw2 / 2, g - 60, bw2, 60, base)
	_rect(img, int(cx) - bw2 / 2, g - 64, bw2, 4, shade)
	for k in range(0, bw2, 16):
		_rect(img, int(cx) - bw2 / 2 + k + 4, g - 56, 6, 50, shade)
	_tri(img, cx, g - 96, 70.0, g - 64, base)
	_rect(img, int(cx) - 56, g - 140, 112, 44, base)
	roofs.append(Vector2(cx - 40, g - 140))
	for k in 8:
		_rect(img, int(cx) - 50 + k * 14, g - 134, 5, 34, shade)
	for y in 70:
		var k3 := float(y) / 70.0
		var hw := int(60.0 * sqrt(1.0 - (1.0 - k3) * (1.0 - k3)))
		_rect(img, int(cx) - hw, g - 210 + y, hw * 2, 1, base.lerp(shade, 0.4 * (1.0 - k3)))
	_rect(img, int(cx) - 6, g - 232, 12, 22, base)
	_rect(img, int(cx) - 1, g - 246, 2, 14, shade)
	_glow(img, int(cx) - 90, g - 240, 180, 240, Color(1, 0.6, 0.3, 0.08))
	# Plaza.
	_rect(img, 0, g, w, h - g, Color("1c1012"))
	_rect(img, 0, g, w, 3, Color("c8502a"))
	for k in range(0, w, 28):
		_rect(img, k, g + 22, 1, h - g - 22, Color(1, 0.5, 0.3, 0.08))

# ---------- shared by 6 to 11 ----------

## Where a tall flat roof must stand so each of the four rooftop pads has one: Vector2(middle x, height).
static func _pad_spots(r: RandomNumberGenerator, w: int) -> Array:
	var out: Array = []
	for j in 4:
		out.append(Vector2(w * (j + 0.5) / 4.0 + r.randi_range(-18, 18), r.randi_range(122, 190)))
	return out

## A soft round glow (stacked bands; _glow alone leaves a square edge).
static func _halo(img: Image, cx: float, cy: float, rad: float, c: Color) -> void:
	for k in 5:
		var rr := rad * (1.0 - k * 0.18)
		var y := -rr
		while y < rr:
			var hw := sqrt(maxf(0.0, rr * rr - y * y))
			_glow(img, int(cx - hw), int(cy + y), int(hw * 2.0), 4, Color(c, c.a / 5.0))
			y += 4.0

## A wavy strip of land from its top edge down to the ground.
static func _hills(img: Image, g: int, up: float, a: float, b: float, ph: float, c: Color) -> void:
	for x in img.get_width():
		var hy := g - up - a * sin(x * 0.007 + ph) - b * sin(x * 0.019 + ph * 2.3)
		_rect(img, x, int(hy), 1, g - int(hy), c)

## A jagged mountain with a snow (or lava-lit) cap.
static func _peak(img: Image, r: RandomNumberGenerator, cx: float, top: int, half: float, g: int, rock: Color, cap: Color, cap_h: int) -> void:
	_tri(img, cx, top, half, g, rock)
	for y in range(top, mini(g, top + cap_h)):
		var hw := half * float(y - top) / maxf(1.0, g - top)
		var cut := hw * clampf(1.6 - float(y - top) / cap_h * 1.4 + r.randf_range(-0.12, 0.12), 0.0, 1.0)
		_rect(img, int(cx - hw), y, maxi(1, int(cut + hw * 0.4)), 1, cap)

# ---------- 6: Dune Refinery ----------

static func _dunes(img: Image, r: RandomNumberGenerator, g: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	_sky(img, [Color("40304f"), Color("8c4a4a"), Color("d9803f"), Color("f6bf6a"), Color("fde3a4")], g)
	_disc(img, w * 0.3, g - 110.0, 62.0, Color("ffd98c"))
	_disc(img, w * 0.3, g - 110.0, 52.0, Color("fff3cf"))
	for i in 6:
		_glow(img, r.randi_range(-60, w), r.randi_range(int(g * 0.2), int(g * 0.6)), r.randi_range(140, 300), 3, Color(1, 0.9, 0.7, 0.3))
	_hills(img, g, 84.0, 22.0, 8.0, 0.4, Color("c98048"))
	_hills(img, g, 46.0, 18.0, 7.0, 2.1, Color("a35f38"))
	var steel := Color("4a3236")
	var lit := Color("7a4d44")
	for sp in _pad_spots(r, w):
		# A round storage tank as tall as the pad needs, with a stair and a rail.
		var bh := int(sp.y)
		var x0 := int(sp.x) - 40
		_rect(img, x0, g - bh, 80, bh, steel)
		_rect(img, x0, g - bh, 14, bh, lit)
		_rect(img, x0 + 66, g - bh, 14, bh, steel.darkened(0.3))
		for k in range(24, bh, 26):
			_rect(img, x0, g - k, 80, 2, steel.darkened(0.35))
		_line(img, Vector2(x0 + 6, g - 2), Vector2(x0 + 74, g - bh + 10), 2, Color("c98a4a"))
		roofs.append(Vector2(sp.x, g - bh))
	# Pipes and flare stacks between them.
	for y in [18, 30, 42]:
		_rect(img, 0, g - y, w, 5, Color("5e4038"))
		_rect(img, 0, g - y, w, 1, Color("b87a50"))
	for k in 5:
		var sx := int(w * (0.02 + k * 0.245))
		var sh := r.randi_range(150, 215)
		_rect(img, sx, g - sh, 6, sh, Color("38262c"))
		for y in range(20, sh, 22):
			_line(img, Vector2(sx - 7, g - y), Vector2(sx + 12, g - y - 18), 1, Color("38262c"))
		_halo(img, sx + 3, g - sh - 12, 30.0, Color(1, 0.6, 0.15, 0.5))
		_tri(img, sx + 3, g - sh - 30, 7.0, g - sh, Color("ff9a2e"))
		_tri(img, sx + 3, g - sh - 18, 4.0, g - sh, Color("fff0a0"))
	_rect(img, 0, g, w, h - g, Color("4a2c22"))
	_rect(img, 0, g, w, 3, Color("d9914f"))
	for i in 60:
		_rect(img, r.randi_range(0, w), g + r.randi_range(8, maxi(9, h - g - 4)), r.randi_range(14, 50), 1, Color("7a4a34"))

# ---------- 7: Frozen Pass ----------

static func _pass(img: Image, r: RandomNumberGenerator, g: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	_sky(img, [Color("3a5478"), Color("6f93b4"), Color("a9c6d8"), Color("dce9ee")], g)
	var x := -60.0
	while x < w + 60:
		_peak(img, r, x, g - r.randi_range(int(g * 0.42), int(g * 0.6)), r.randf_range(120, 200), g, Color("7f9cb8"), Color("eef5fa"), 90)
		x += r.randf_range(110, 190)
	x = -20.0
	while x < w + 60:
		_peak(img, r, x, g - r.randi_range(int(g * 0.24), int(g * 0.36)), r.randf_range(90, 150), g, Color("56718e"), Color("dcebf4"), 60)
		x += r.randf_range(120, 210)
	# The cable car's line across the valley.
	_line(img, Vector2(0, g * 0.5), Vector2(w, g * 0.62), 2, Color("33475c"))
	for k in 3:
		var cx := w * (0.2 + 0.3 * k)
		var cy := g * lerpf(0.5, 0.62, cx / w)
		_rect(img, int(cx), int(cy), 2, 14, Color("33475c"))
		_rect(img, int(cx) - 12, int(cy) + 14, 26, 18, Color("b8433a"))
		_rect(img, int(cx) - 9, int(cy) + 17, 20, 7, Color("ffe6a8"))
	# Pines.
	x = 4.0
	while x < w:
		var th := r.randi_range(34, 74)
		for k in 3:
			_tri(img, x, g - th + k * th / 4, 9.0 + k * 4.0, g - th + (k + 2) * th / 4, Color("24404a"))
			_tri(img, x, g - th + k * th / 4, 4.0 + k * 1.5, g - th + k * th / 4 + 7, Color("e8f2f7"))
		x += r.randf_range(16, 46)
	# Stone lodges with flat, snowed-in roofs.
	for sp in _pad_spots(r, w):
		var bh := int(sp.y)
		var x0 := int(sp.x) - 38
		_rect(img, x0, g - bh, 76, bh, Color("46505f"))
		_rect(img, x0, g - bh, 8, bh, Color("5b6777"))
		_windows(img, r, x0 + 6, g - bh + 8, 64, bh - 30, 9, 12, 8, 12, 0.65, [Color("ffd98a"), Color("ffeab8")], Color("2c3440"))
		_rect(img, x0 - 4, g - bh - 3, 84, 9, Color("f4f9fc"))
		for k in 9:
			_rect(img, x0 - 2 + k * 9, g - bh + 6, 2, r.randi_range(3, 11), Color("d3e8f3"))
		roofs.append(Vector2(sp.x, g - bh))
	_rect(img, 0, g, w, h - g, Color("c3d7e3"))
	_rect(img, 0, g, w, 4, Color("ffffff"))
	for i in 70:
		_rect(img, r.randi_range(0, w), g + r.randi_range(8, maxi(9, h - g - 4)), r.randi_range(10, 40), 2, Color("a5bfd0"))

# ---------- 8: Volcano Island ----------

static func _volcano(img: Image, r: RandomNumberGenerator, g: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	_sky(img, [Color("0c0710"), Color("26101c"), Color("5a1a1c"), Color("a8381c")], g)
	_stars(img, r, 40, int(g * 0.3), 0.5)
	var vx := w * 0.55
	var top := int(g * 0.34)
	# Smoke and the glow over the crater.
	for i in 26:
		var k := i / 26.0
		_glow(img, int(vx - 30 - k * 130 + sin(i * 0.9) * 24.0), int(top - k * top), int(60 + k * 260), int(top / 20.0) + 6, Color(0.16, 0.08, 0.1, 0.32))
	_halo(img, vx, top - 10, 130.0, Color(1.0, 0.4, 0.1, 0.5))
	for y in range(top, g):   # a cone with its top blown off
		var hw := lerpf(34.0, w * 0.36, float(y - top) / maxf(1.0, g - top))
		_rect(img, int(vx - hw), y, int(hw * 2.0), 1, Color("1c1016"))
	_rect(img, int(vx) - 30, top - 2, 60, 5, Color("ffb83a"))
	# Fountain of lava and streams down the slope.
	for i in 60:
		var a := r.randf_range(-1.1, 1.1)
		var d := r.randf_range(10, 90)
		_rect(img, int(vx + sin(a) * d), int(top - cos(a) * d), 3, 3, [Color("ffd24a"), Color("ff7a1e"), Color("ff4a1a")][r.randi_range(0, 2)])
	for k in 4:
		var lx := vx + (k - 1.5) * 16.0
		for y in range(top, g, 2):
			lx += (k - 1.5) * 0.55 + sin(y * 0.05 + k * 2.0) * 1.1
			var lw := 3 + int(5.0 * float(y - top) / (g - top))
			_glow(img, int(lx) - 5, y, lw + 10, 2, Color(1, 0.35, 0.05, 0.16))
			_rect(img, int(lx), y, lw, 2, Color("ff7a1e") if (y / 6) % 3 != 0 else Color("ffc23a"))
	_hills(img, g, 34.0, 12.0, 7.0, 1.2, Color("150c12"))
	# Concrete bunkers with lit slits.
	for sp in _pad_spots(r, w):
		var bh := int(sp.y)
		var x0 := int(sp.x) - 42
		_rect(img, x0, g - bh, 84, bh, Color("2f2a33"))
		_rect(img, x0, g - bh, 84, 5, Color("5a4d55"))
		_rect(img, x0, g - bh, 6, bh, Color("453c46"))
		for y in range(20, bh - 14, 24):
			_glow(img, x0 + 10, g - bh + y - 3, 64, 12, Color(1, 0.6, 0.2, 0.14))
			for k in 3:
				_rect(img, x0 + 14 + k * 21, g - bh + y, 14, 5, Color("ffb45a") if r.randf() < 0.75 else Color("1a161d"))
		roofs.append(Vector2(sp.x, g - bh))
	_rect(img, 0, g, w, h - g, Color("0e080c"))
	_rect(img, 0, g, w, 3, Color("ff6a1e"))
	for i in 26:
		var cx := r.randi_range(0, w)
		_line(img, Vector2(cx, g + r.randi_range(10, 40)), Vector2(cx + r.randi_range(-50, 50), g + r.randi_range(30, maxi(31, h - g - 4))), 2, Color("8c2a10"))

# ---------- 9: Night Airport ----------

static func _airport(img: Image, r: RandomNumberGenerator, g: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	_sky(img, [Color("03060f"), Color("0a1328"), Color("142444"), Color("24406a")], g)
	_stars(img, r, 130, int(g * 0.65), 0.8)
	_hills(img, g, 50.0, 10.0, 6.0, 0.8, Color("0a1424"))
	for i in 60:
		_rect(img, r.randi_range(0, w), g - r.randi_range(26, 52), 2, 2, [Color("ffd98a"), Color("8ad4ff")][r.randi_range(0, 1)])
	var spots := _pad_spots(r, w)
	for j in spots.size():
		var sp: Vector2 = spots[j]
		var bh := int(sp.y)
		if j == 1:   # the control tower: a stem, a glass cab, a flat roof
			_rect(img, int(sp.x) - 13, g - bh, 26, bh, Color("7f8ca0"))
			_rect(img, int(sp.x) - 13, g - bh, 7, bh, Color("9cabbf"))
			_glow(img, int(sp.x) - 48, g - bh - 4, 96, 40, Color(0.5, 0.9, 1.0, 0.16))
			_rect(img, int(sp.x) - 38, g - bh + 6, 76, 22, Color("9be8ff"))
			for k in 6:
				_rect(img, int(sp.x) - 38 + k * 15, g - bh + 6, 2, 22, Color("2a3a50"))
			_rect(img, int(sp.x) - 42, g - bh, 84, 7, Color("5d6a7e"))
			_rect(img, int(sp.x) - 32, g - bh + 28, 64, 7, Color("5d6a7e"))
		else:   # terminal blocks
			var x0 := int(sp.x) - 46
			_rect(img, x0, g - bh, 92, bh, Color("1a2538"))
			_rect(img, x0, g - bh, 92, 4, Color("4f8fd0"))
			_windows(img, r, x0 + 2, g - bh + 4, 88, bh - 24, 12, 8, 5, 9, 0.6, [Color("cfe9ff"), Color("ffe3a8"), Color("8fc4ff")], Color("0f1726"))
		roofs.append(Vector2(sp.x, g - bh))
	# Parked airliners between them.
	for k in 3:
		var ax := int(w * (0.25 + 0.25 * k)) - 42
		_rect(img, ax, g - 26, 84, 14, Color("d5dde8"))
		_tri(img, ax + 6, g - 52, 9.0, g - 26, [Color("ff6a5a"), Color("5ac8ff"), Color("ffc24a")][k])
		_rect(img, ax + 82, g - 23, 8, 9, Color("d5dde8"))
		for q in 9:
			_rect(img, ax + 14 + q * 7, g - 22, 4, 3, Color("28405e"))
		_rect(img, ax + 30, g - 13, 24, 5, Color("8c98aa"))
		for q in [18, 60]:
			_rect(img, ax + q, g - 9, 5, 9, Color("10151f"))
	# Runway with edge lights.
	_rect(img, 0, g, w, h - g, Color("10141c"))
	_rect(img, 0, g, w, 3, Color("4f8fd0"))
	for k in range(0, w, 46):
		_rect(img, k, g + 40, 26, 4, Color("e8eef6"))
	for k in range(0, w, 32):
		for y in [14, 68]:
			_glow(img, k - 4, g + y - 4, 12, 12, Color(0.4, 0.7, 1.0, 0.3))
			_rect(img, k, g + y, 4, 4, Color("9ad0ff") if (k / 32) % 4 != 0 else Color("7dff8a"))

# ---------- 10: Rocket Coast ----------

static func _rockets(img: Image, r: RandomNumberGenerator, g: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	_sky(img, [Color("0a1030"), Color("2a2458"), Color("6b3a72"), Color("c8647a"), Color("f0a070")], g)
	_stars(img, r, 90, int(g * 0.45), 0.7)
	_disc(img, w * 0.86, g * 0.2, 17.0, Color("f3ead6"))
	# The sea and its glitter.
	_rect(img, 0, g - 62, w, 62, Color("3a3566"))
	for i in 130:
		_rect(img, r.randi_range(0, w), g - r.randi_range(4, 60), r.randi_range(6, 24), 1, Color(1.0, 0.75, 0.6, r.randf_range(0.2, 0.6)))
	var spots := _pad_spots(r, w)
	for j in spots.size():
		var sp: Vector2 = spots[j]
		var bh := int(sp.y)
		var x0 := int(sp.x) - 36
		if j % 2 == 0:   # an assembly hall
			_rect(img, x0 - 6, g - bh, 84, bh, Color("cfd3e2"))
			_rect(img, x0 - 6, g - bh, 10, bh, Color("eef0f8"))
			_rect(img, x0 + 66, g - bh, 12, bh, Color("8e93b0"))
			_rect(img, x0 + 16, g - bh + 22, 40, bh - 22, Color("4a4e70"))
			for y in range(30, bh, 14):
				_rect(img, x0 + 16, g - bh + y, 40, 2, Color("6a6f96"))
			_rect(img, x0 + 6, g - bh + 8, 60, 6, Color("e0574a"))
		else:   # a gantry with a flat service deck
			_rect(img, x0 + 6, g - bh, 60, 7, Color("b8543c"))
			for k in 3:
				_rect(img, x0 + 10 + k * 24, g - bh, 5, bh, Color("8c3f30"))
			for y in range(8, bh - 10, 26):
				_line(img, Vector2(x0 + 12, g - y), Vector2(x0 + 60, g - y - 24), 2, Color("a84c38"))
				_line(img, Vector2(x0 + 60, g - y), Vector2(x0 + 12, g - y - 24), 2, Color("a84c38"))
		roofs.append(Vector2(sp.x, g - bh))
	# Rockets on their pads, steaming.
	for k in 3:
		var rx := w * (0.25 + 0.25 * k)
		var rh := r.randi_range(170, 230)
		for i in 5:
			_glow(img, int(rx) - 34 + i * 6, g - 12 - i * 4, 50, 14, Color(1, 1, 1, 0.12))
		_rect(img, int(rx) - 12, g - rh, 24, rh - 14, Color("f2f2f6"))
		_rect(img, int(rx) + 5, g - rh, 7, rh - 14, Color("b9bccd"))
		_tri(img, rx, g - rh - 34, 12.0, g - rh, Color("e0574a"))
		_rect(img, int(rx) - 12, g - rh + 30, 24, 8, Color("20243c"))
		_rect(img, int(rx) - 12, g - 70, 24, 10, Color("20243c"))
		_tri(img, rx - 14, g - 60, 9.0, g - 14, Color("e0574a"))
		_tri(img, rx + 14, g - 60, 9.0, g - 14, Color("e0574a"))
		_rect(img, int(rx) - 26, g - 14, 52, 14, Color("3a3c52"))
	_rect(img, 0, g, w, h - g, Color("232338"))
	_rect(img, 0, g, w, 3, Color("f0a070"))
	for k in range(0, w, 36):
		_rect(img, k, g + 34, 18, 6, Color("e8b23a"))

# ---------- 11: The Last City ----------

static func _last_city(img: Image, r: RandomNumberGenerator, g: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	_sky(img, [Color("04100f"), Color("0c2623"), Color("1d4a40"), Color("4f7a52")], g)
	for i in 34:   # storm clouds
		_glow(img, r.randi_range(-120, w), r.randi_range(0, int(g * 0.34)), r.randi_range(120, 340), r.randi_range(10, 26), Color(0.02, 0.08, 0.07, 0.35))
	# Ruined towers: slanted, broken tops, dead windows.
	for layer in 2:
		var x := -20
		while x < w:
			var bw := r.randi_range(38, 70)
			var bh := r.randi_range(90, int(g * (0.52 - 0.14 * layer)))
			var body := Color("15302c") if layer == 0 else Color("0c1d1c")
			var slope := r.randf_range(-0.8, 0.8)
			for k in bw:
				var cut := int(absf(slope) * (k if slope > 0 else bw - k)) + r.randi_range(0, 5)
				_rect(img, x + k, g - bh + cut, 1, bh - cut, body)
			_windows(img, r, x + 4, g - bh + 40, bw - 8, maxi(10, bh - 44), 4, 6, 6, 8, 0.05, [Color("ff8a4a")], body.darkened(0.35))
			x += bw + r.randi_range(4, 22)
	# Fires in the ruins.
	for k in 7:
		var fx := r.randi_range(10, w - 10)
		_halo(img, fx, g - 14, 40.0, Color(1, 0.45, 0.1, 0.45))
		_tri(img, fx, g - 30, 9.0, g, Color("ff7a2a"))
		_tri(img, fx, g - 18, 5.0, g, Color("ffd25a"))
	# The blocks still standing, every window lit.
	for sp in _pad_spots(r, w):
		var bh := int(sp.y)
		var x0 := int(sp.x) - 38
		_glow(img, x0 - 16, g - bh - 14, 108, bh + 14, Color(0.45, 1.0, 0.8, 0.07))
		_rect(img, x0, g - bh, 76, bh, Color("10262c"))
		_windows(img, r, x0 + 2, g - bh + 6, 72, bh - 10, 7, 8, 6, 7, 0.88, [Color("ffe6a0"), Color("fff5d8"), Color("9dffe0")], Color("0a181c"))
		_glow(img, x0 - 3, g - bh - 4, 82, 8, Color(0.35, 1.0, 0.8, 0.4))
		_rect(img, x0, g - bh - 1, 76, 3, Color("58ffd0"))
		roofs.append(Vector2(sp.x, g - bh))
	_rect(img, 0, g, w, h - g, Color("08110f"))
	_rect(img, 0, g, w, 3, Color("58ffd0"))
	for i in 60:   # rubble
		_rect(img, r.randi_range(0, w), g + r.randi_range(6, maxi(7, h - g - 6)), r.randi_range(4, 16), r.randi_range(2, 6), Color("1b302b"))
