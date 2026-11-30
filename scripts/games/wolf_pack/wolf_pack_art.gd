extends RefCounted

## Stonewater's painted scenery, made once in code (no asset files, no licence):
## pines seen from above (layered, jagged, lit from the top-left like the terrain),
## round leafy trees (green or autumn), bushes, boulders, and one soft shadow disc.
## The pixel-art forest sprites looked out of place on the lit terrain (2026-11-25).

static var _cache := {}

static func tex(kind: String, v: int) -> Texture2D:
	var key := "%s%d" % [kind, v]
	if not _cache.has(key):
		var img: Image
		match kind:
			"pine": img = _pine(v)
			"leafy": img = _leafy(v)
			"bush": img = _bush(v)
			"rock": img = _rock(v)
			"soft": img = _soft()
			_: img = _shadow()
		_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key]

static func _n(x: float, y: float, s: int) -> float:
	return fposmod(sin(x * 12.9898 + y * 78.233 + s * 37.719) * 43758.5453, 1.0)

## A pine from above: 4 jagged tiers stacked toward the tip, each shaded as a cone.
static func _pine(v: int) -> Image:
	var S := 120
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var c := Vector2(S / 2.0, S / 2.0)
	var dark := Color(0.08, 0.2, 0.12).lerp(Color(0.1, 0.18, 0.1), float(v % 2))
	var light := Color(0.3, 0.52, 0.24).lerp(Color(0.38, 0.55, 0.26), float(v % 3) / 2.0)
	var spikes := 9 + v
	for y in S:
		for x in S:
			var p := Vector2(x, y) + Vector2(0.5, 0.5)
			var col := Color(0, 0, 0, 0)
			for t in 4:
				var k := 1.0 - t * 0.22
				var cc := c + Vector2(-3, -4) * t   # tiers lean to the sun: a tall tree, seen a bit from the side
				var d := p - cc
				var ang := d.angle() + t * 0.5 + v
				var saw := absf(fposmod(ang * spikes / TAU, 1.0) - 0.5) * 2.0
				var r := 54.0 * k * (0.8 + 0.2 * saw)
				var dl := d.length()
				if dl < r:
					var hgt := 1.0 - dl / r
					var nrm := Vector3(d.x / r, d.y / r, 0.6 + hgt).normalized()
					var lam := clampf(nrm.dot(Vector3(-0.55, -0.65, 0.55).normalized()), 0.0, 1.0)
					var rim := smoothstep(0.0, 0.12, hgt)
					var cl := dark.lerp(light, lam) * (0.55 + 0.45 * rim)
					cl = cl * (0.9 + 0.2 * _n(x, y, v))
					col = Color(cl.r, cl.g, cl.b, 1.0)
			img.set_pixel(x, y, col)
	return img

## A round leafy crown: a cluster of lit balls. v 2 = autumn orange.
static func _leafy(v: int) -> Image:
	var S := 120
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var r := RandomNumberGenerator.new()
	r.seed = 77 + v
	var balls: Array = []
	for i in 7:
		balls.append([Vector2(60, 60) + Vector2(r.randf_range(-26, 26), r.randf_range(-24, 24)), r.randf_range(20, 30)])
	balls.append([Vector2(56, 56), 32.0])
	var dark := Color(0.12, 0.25, 0.1) if v != 2 else Color(0.45, 0.2, 0.06)
	var light := Color(0.45, 0.62, 0.22) if v != 2 else Color(0.98, 0.66, 0.2)
	_balls(img, balls, dark, light, v)
	return img

static func _bush(v: int) -> Image:
	var S := 56
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var r := RandomNumberGenerator.new()
	r.seed = 300 + v
	var balls: Array = []
	for i in 5:
		balls.append([Vector2(28, 28) + Vector2(r.randf_range(-12, 12), r.randf_range(-10, 10)), r.randf_range(9, 14)])
	_balls(img, balls, Color(0.1, 0.24, 0.1), Color(0.4, 0.58, 0.22), v)
	return img

static func _balls(img: Image, balls: Array, dark: Color, light: Color, v: int) -> void:
	var sun := Vector3(-0.55, -0.65, 0.55).normalized()
	for y in img.get_height():
		for x in img.get_width():
			var p := Vector2(x, y) + Vector2(0.5, 0.5)
			var best := -1.0
			var cl := Color(0, 0, 0, 0)
			for b in balls:
				var d: Vector2 = p - b[0]
				var rr: float = b[1]
				if d.length() < rr:
					var z := sqrt(rr * rr - d.length_squared()) / rr
					var top: float = z * rr + (b[0] as Vector2).y * -0.1
					if top > best:
						best = top
						var lam := clampf(Vector3(d.x / rr, d.y / rr, z).dot(sun), 0.0, 1.0)
						var c := dark.lerp(light, lam * 0.9 + 0.1) * (0.85 + 0.3 * _n(floor(x / 3.0), floor(y / 3.0), v))
						cl = Color(c.r, c.g, c.b, 1.0)
			img.set_pixel(x, y, cl)

static func _rock(v: int) -> Image:
	var S := 64
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var sun := Vector3(-0.55, -0.65, 0.55).normalized()
	var ph := float(v) * 1.7
	for y in S:
		for x in S:
			var d := Vector2(x - 32.0, (y - 34.0) * 1.25)
			var a := d.angle()
			var rr := 26.0 * (0.85 + 0.1 * sin(a * 3.0 + ph) + 0.06 * sin(a * 7.0 + ph * 2.0))
			if d.length() < rr:
				var z := sqrt(maxf(0.0, rr * rr - d.length_squared())) / rr
				# Facets: quantised normals give a chipped stone look.
				var nx := snappedf(d.x / rr, 0.33)
				var ny := snappedf(d.y / rr, 0.33)
				var lam := clampf(Vector3(nx, ny, z + 0.2).normalized().dot(sun), 0.0, 1.0)
				var c := Color(0.28, 0.29, 0.3).lerp(Color(0.72, 0.72, 0.68), lam) * (0.9 + 0.15 * _n(x, y, v))
				img.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))
	return img

static func _shadow() -> Image:
	var S := 64
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var d := Vector2(x - 31.5, y - 31.5).length() / 32.0
			img.set_pixel(x, y, Color(0.02, 0.05, 0.03, 0.55 * smoothstep(1.0, 0.3, d)))
	return img

# ---------- animals (2026-11-25: painted, seen from above, facing right) ----------
# Each is a stack of shapes painted back to front; every shape is shaded as a soft
# dome (bright along the spine, darker at the flanks) with fur grain, so it reads
# the same whichever way the animal turns. Three run frames: stride -1, 0, +1.

const WOLF_FUR := {"leader": Color("6b6e75"), "chaser": Color("9a7a55"), "attacker": Color("3e4047"), "scout": Color("b3b5bb")}

## A wolf, 96 x 48, facing +x, frame 0..2.
static func wolf(role: String, frame: int) -> Texture2D:
	var key := "wolf_%s_%d" % [role, frame]
	if not _cache.has(key):
		var fur: Color = WOLF_FUR.get(role, WOLF_FUR.leader)
		var dark := fur.darkened(0.45)
		var cream := fur.lerp(Color("e8dcc4"), 0.55)
		var st := float(frame - 1)
		var sh: Array = []
		# Legs first (they peek out at the sides), then tail, body, head.
		for side in [-1.0, 1.0]:
			sh.append(["cap", Vector2(58, 24 + side * 6), Vector2(58 + st * side * 7, 24 + side * 15), 3.2, dark])
			sh.append(["cap", Vector2(32, 24 + side * 6), Vector2(32 - st * side * 7, 24 + side * 14), 3.4, dark])
		sh.append(["cap", Vector2(24, 24), Vector2(6, 24 + st * 4.0), 4.6, fur])
		sh.append(["ell", Vector2(8, 24 + st * 4.0), Vector2(4, 3.2), dark])
		sh.append(["ell", Vector2(34, 24), Vector2(12, 9.5), fur])
		sh.append(["ell", Vector2(46, 24), Vector2(18, 9.5), fur])
		sh.append(["ell", Vector2(57, 24), Vector2(11, 11), fur])
		sh.append(["ell", Vector2(46, 24), Vector2(17, 3.2), dark])       # dark saddle down the spine
		sh.append(["ell", Vector2(70, 24), Vector2(9, 8), fur])
		sh.append(["ell", Vector2(66, 18), Vector2(3.2, 2.6), dark])      # ears
		sh.append(["ell", Vector2(66, 30), Vector2(3.2, 2.6), dark])
		sh.append(["ell", Vector2(80, 24), Vector2(7, 4.2), cream])       # muzzle
		sh.append(["ell", Vector2(87, 24), Vector2(1.8, 1.8), Color("15120f")])
		sh.append(["ell", Vector2(73, 20.5), Vector2(1.4, 1.2), Color("e8c050")])  # eyes
		sh.append(["ell", Vector2(73, 27.5), Vector2(1.4, 1.2), Color("e8c050")])
		_cache[key] = ImageTexture.create_from_image(_paint(96, 48, sh, 11))
	return _cache[key]

## An elk, 128 x 64, facing +x. Bulls carry antlers; the weak (old, young, hurt)
## are cows and calves: paler, no antlers.
static func elk(weak: bool, frame: int) -> Texture2D:
	var key := "elk_%s_%d" % [weak, frame]
	if not _cache.has(key):
		var coat := Color("8d6b48") if weak else Color("7a5231")
		var mane := coat.darkened(0.4)
		var rump := Color("dcc89c")
		var leg := Color("3a2616")
		var st := float(frame - 1)
		var sh: Array = []
		for side in [-1.0, 1.0]:
			sh.append(["cap", Vector2(80, 32 + side * 8), Vector2(80 + st * side * 10, 32 + side * 18), 3.0, leg])
			sh.append(["cap", Vector2(42, 32 + side * 8), Vector2(42 - st * side * 10, 32 + side * 17), 3.2, leg])
		sh.append(["ell", Vector2(30, 32), Vector2(6, 3), mane])          # short tail
		sh.append(["ell", Vector2(60, 32), Vector2(30, 13), coat])
		sh.append(["ell", Vector2(38, 32), Vector2(10, 11), rump])        # pale rump patch
		sh.append(["ell", Vector2(88, 32), Vector2(13, 9), mane])         # dark neck mane
		sh.append(["ell", Vector2(104, 32), Vector2(10, 6.5), coat.lightened(0.05)])
		sh.append(["ell", Vector2(114, 32), Vector2(5, 4.2), mane])
		sh.append(["ell", Vector2(99, 25), Vector2(3.5, 2.2), coat])
		sh.append(["ell", Vector2(99, 39), Vector2(3.5, 2.2), coat])
		if not weak:
			var ant := Color("e4d6b4")
			for side in [-1.0, 1.0]:
				var b := Vector2(100, 32 + side * 3)
				var m := Vector2(90, 32 + side * 18)
				var tip := Vector2(74, 32 + side * 24)
				sh.append(["cap", b, m, 1.7, ant])
				sh.append(["cap", m, tip, 1.5, ant])
				sh.append(["cap", m, m + Vector2(8, side * 6), 1.2, ant])
				sh.append(["cap", m.lerp(tip, 0.5), m.lerp(tip, 0.5) + Vector2(4, side * 7), 1.2, ant])
		_cache[key] = ImageTexture.create_from_image(_paint(128, 64, sh, 23))
	return _cache[key]

## Paints shapes back to front. ell: [centre, radii, colour]; cap: [a, b, radius, colour].
static func _paint(w: int, h: int, shapes: Array, sd: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var p := Vector2(x, y) + Vector2(0.5, 0.5)
			var out := Color(0, 0, 0, 0)
			for s in shapes:
				var z := -1.0
				var col: Color
				if s[0] == "ell":
					var q: Vector2 = (p - s[1]) / s[2]
					var d2 := q.length_squared()
					if d2 < 1.0:
						z = sqrt(1.0 - d2)
					col = s[3]
				else:
					var a: Vector2 = s[1]
					var b: Vector2 = s[2]
					var t := clampf((p - a).dot(b - a) / maxf(0.001, (b - a).length_squared()), 0.0, 1.0)
					var dd := p.distance_to(a.lerp(b, t)) / float(s[3])
					if dd < 1.0:
						z = sqrt(1.0 - dd * dd)
					col = s[4]
				if z >= 0.0:
					# Dome light, fur grain running nose to tail, a soft dark rim.
					var grain := 0.9 + 0.2 * _n(floor(x / 2.0), floor(y * 1.0), sd)
					var c := col * (0.55 + 0.55 * z) * grain
					var a2 := clampf(z * 4.0, 0.0, 1.0)
					out = Color(c.r, c.g, c.b, 1.0).lerp(out, (1.0 - a2) * out.a)
					out.a = maxf(out.a, a2)
			img.set_pixel(x, y, out)
	return img

# ---------- places and atmosphere (2026-11-25 visual overhaul) ----------

## The den: a mound of lit boulders round a dark cave mouth, with a trodden apron. 256 x 200.
static func den() -> Texture2D:
	if not _cache.has("den"):
		var sh: Array = []
		var r := RandomNumberGenerator.new()
		r.seed = 9
		var stone := Color("8a857a")
		sh.append(["ell", Vector2(128, 130), Vector2(112, 58), Color("6d5a3e")])   # trodden earth
		for i in 9:
			var a := PI + PI * float(i) / 8.0
			var c := Vector2(128, 112) + Vector2(cos(a) * 78, sin(a) * 56)
			sh.append(["ell", c, Vector2(r.randf_range(26, 38), r.randf_range(22, 30)), stone.darkened(r.randf_range(0.0, 0.25))])
		sh.append(["ell", Vector2(128, 88), Vector2(62, 44), stone.lightened(0.05)])
		sh.append(["ell", Vector2(100, 70), Vector2(30, 22), stone.lightened(0.12)])
		sh.append(["ell", Vector2(160, 74), Vector2(26, 20), stone])
		sh.append(["ell", Vector2(128, 116), Vector2(34, 22), Color("120d0a")])     # cave mouth
		sh.append(["ell", Vector2(70, 132), Vector2(16, 12), stone.darkened(0.15)])
		sh.append(["ell", Vector2(188, 136), Vector2(18, 12), stone.darkened(0.1)])
		_cache["den"] = ImageTexture.create_from_image(_paint(256, 200, sh, 5))
	return _cache["den"]

## Howl Point: a tall rock spire with ledges, lit from the top-left. 220 x 260.
static func spire() -> Texture2D:
	if not _cache.has("spire"):
		var sh: Array = []
		var stone := Color("9a958a")
		sh.append(["ell", Vector2(110, 226), Vector2(100, 30), stone.darkened(0.35)])
		sh.append(["ell", Vector2(46, 214), Vector2(30, 22), stone.darkened(0.2)])
		sh.append(["ell", Vector2(176, 218), Vector2(34, 22), stone.darkened(0.25)])
		# A crag of piled boulders, rows narrowing upward, the top one slanted and pale.
		var r := RandomNumberGenerator.new()
		r.seed = 31
		var rows := [[200.0, 4, 34.0], [162.0, 3, 32.0], [124.0, 2, 30.0]]
		for row in rows:
			var n: int = row[1]
			for k in n:
				var cx := 110.0 + (float(k) - (n - 1) / 2.0) * 50.0 + r.randf_range(-6, 6)
				var rad: float = float(row[2]) * r.randf_range(0.85, 1.1)
				sh.append(["ell", Vector2(cx, row[0]), Vector2(rad, rad * 0.8), stone.darkened(r.randf_range(0.0, 0.22))])
		sh.append(["cap", Vector2(88, 100), Vector2(132, 76), 22.0, stone.lightened(0.1)])
		sh.append(["ell", Vector2(150, 180), Vector2(20, 12), Color("56653a")])     # moss tufts
		sh.append(["ell", Vector2(62, 168), Vector2(14, 9), Color("56653a")])
		sh.append(["ell", Vector2(84, 128), Vector2(12, 7), Color("56653a")])
		_cache["spire"] = ImageTexture.create_from_image(_paint(220, 260, sh, 8))
	return _cache["spire"]

## Screen-edge darkening (alpha only), stretched over the view.
static func vignette() -> Texture2D:
	if not _cache.has("vig"):
		var S := 128
		var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
		for y in S:
			for x in S:
				var d := Vector2((x - 63.5) / 63.5, (y - 63.5) / 63.5).length()
				img.set_pixel(x, y, Color(0.01, 0.03, 0.04, 0.7 * smoothstep(0.55, 1.35, d)))
		_cache["vig"] = ImageTexture.create_from_image(img)
	return _cache["vig"]

## A falling leaf / seed fluff for the air. v 0 leaf, 1 fluff.
static func mote(v: int) -> Texture2D:
	var key := "mote%d" % v
	if not _cache.has(key):
		var sh: Array = []
		if v == 0:
			sh.append(["ell", Vector2(8, 8), Vector2(6.5, 3.2), Color("c98a2e")])
		else:
			sh.append(["ell", Vector2(8, 8), Vector2(3, 3), Color("f4f0dc")])
		_cache[key] = ImageTexture.create_from_image(_paint(16, 16, sh, v))
	return _cache[key]

## A white soft disc, tinted when drawn: dust, splashes, glows, mist.
static func _soft() -> Image:
	var S := 64
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var d := Vector2(x - 31.5, y - 31.5).length() / 32.0
			img.set_pixel(x, y, Color(1, 1, 1, smoothstep(1.0, 0.0, d)))
	return img
