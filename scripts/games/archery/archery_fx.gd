extends RefCounted

## Archery Master's atmosphere (visual pass 2026-12-14), shared by the menus (archery_carousel.gd)
## and the range (archery_game.gd): soft clouds that drift with the wind, a sun (Skull mode: a
## cold moon haze), birds crossing, pollen (Skull: fireflies) and a vignette. Everything is a few
## draw_texture_rect / draw_multiline calls on top of the owner's painted range: cheap on phones
## (no draw_circle loops: docs CLAUDE.md draw-cost gotcha). Pass t = seconds, wind = signed px/s.

static var _glow: Texture2D
static var _vig: Texture2D
static var _reduce := -1

## Soft white disc, bright core fading to clear (glows, cloud puffs, sparks).
static func glow() -> Texture2D:
	if _glow == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(0.5, 0.0)
		t.width = 64
		t.height = 64
		_glow = t
	return _glow

## Clear middle, dark corners: one stretched draw over the screen.
static func vignette() -> Texture2D:
	if _vig == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
		g.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0.1), Color(0, 0, 0, 0.7)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(0.5, -0.22)
		t.width = 128
		t.height = 128
		_vig = t
	return _vig

## Player's "Reduce effects" (user://fx.json, set in Options; web: always on): motion stays still.
static func reduced() -> bool:
	if _reduce < 0:
		_reduce = 0
		if OS.has_feature("web"):
			_reduce = 1
		else:
			var f := FileAccess.open("user://fx.json", FileAccess.READ)
			if f != null:
				var d: Variant = JSON.parse_string(f.get_as_text())
				_reduce = 1 if d is Dictionary and bool(d.get("reduce", false)) else 0
	return _reduce == 1

## Puffs of one cloud: x, y (cloud widths), radius.
const PUFFS := [[-0.32, 0.1, 0.34], [-0.1, -0.08, 0.42], [0.16, -0.02, 0.38], [0.36, 0.1, 0.28], [0.02, 0.14, 0.4]]

## Drifting clouds in the band sky.y .. sky.end.y, travelling with the wind (two depths).
static func clouds(ci: CanvasItem, sky: Rect2, t: float, wind: float, night: bool) -> void:
	var tex := glow()
	var top := Color(0.36, 0.38, 0.55, 0.5) if night else Color(1, 1, 1, 0.78)
	var low := Color(0.18, 0.18, 0.32, 0.45) if night else Color(0.72, 0.84, 0.96, 0.6)
	for i in 6:
		var depth := 0.55 + 0.45 * float(i % 3) / 2.0
		var cw := sky.size.x * (0.22 + 0.12 * depth)
		var span := sky.size.x + cw * 2.0
		var x := sky.position.x - cw + fposmod(i * 0.37 * span + t * (6.0 + wind) * depth, span)
		var y := sky.position.y + sky.size.y * fposmod(0.12 + i * 0.29, 0.9)
		for layer in 2:
			var col: Color = low if layer == 0 else top
			col.a *= depth
			var dy := cw * 0.06 if layer == 0 else 0.0
			for p in PUFFS:
				var r: float = cw * float(p[2])
				var c := Vector2(x + cw * float(p[0]), y + cw * float(p[1]) * 0.6 + dy)
				ci.draw_texture_rect(tex, Rect2(c - Vector2(r, r * 0.62), Vector2(r * 2.0, r * 1.24)), false, col)

## Warm sun glow in the top corner (Skull mode: a cold blue haze round the moon side).
static func sun(ci: CanvasItem, s: Vector2, t: float, night: bool) -> void:
	var tex := glow()
	var c := Vector2(s.x * 0.86, s.y * 0.06)
	var r := maxf(s.x, s.y) * 0.42
	var pulse := 1.0 + 0.04 * sin(t * 0.7)
	var col := Color(0.55, 0.62, 1.0, 0.16) if night else Color(1.0, 0.92, 0.65, 0.42)
	ci.draw_texture_rect(tex, Rect2(c - Vector2(r, r) * pulse, Vector2(r, r) * 2.0 * pulse), false, col)
	if not night:
		var r2 := r * 0.28
		ci.draw_texture_rect(tex, Rect2(c - Vector2(r2, r2), Vector2(r2, r2) * 2.0), false, Color(1, 1, 0.92, 0.8))
		# Three soft shafts of light falling across the range.
		for i in 3:
			var a := 2.05 + i * 0.22 + sin(t * 0.25 + i) * 0.02
			var d := Vector2(cos(a), sin(a))
			var side := d.orthogonal() * r * (0.05 + 0.03 * i)
			var far := c + d * s.y * 0.9
			ci.draw_polygon(PackedVector2Array([c - side * 0.2, c + side * 0.2, far + side, far - side]),
				PackedColorArray([Color(1, 0.95, 0.75, 0.13), Color(1, 0.95, 0.75, 0.13), Color(1, 0.95, 0.75, 0), Color(1, 0.95, 0.75, 0)]))

## A few birds (Skull mode: bats) crossing the sky now and then, wings flapping (one call).
static func birds(ci: CanvasItem, sky: Rect2, t: float, night: bool) -> void:
	var lines := PackedVector2Array()
	for i in 3:
		var period := 17.0 + i * 5.0
		var k := fposmod(t + i * 6.3, period) / 10.0  # crosses in 10 s, then gone till next time
		if k > 1.0:
			continue
		var dir := 1.0 if i % 2 == 0 else -1.0
		var x := lerpf(sky.position.x - 40.0, sky.end.x + 40.0, k if dir > 0 else 1.0 - k)
		var y := sky.position.y + sky.size.y * (0.25 + 0.2 * i) + sin(t * 0.9 + i) * 10.0
		for j in (2 if i == 1 else 1):
			var p := Vector2(x - dir * j * 26.0, y + j * 12.0)
			var sz := 9.0 - i
			var f := sin(t * (9.0 if night else 6.0) + i * 2.0 + j) * sz * 0.7
			lines.append_array([p, p + Vector2(-sz, -f), p, p + Vector2(sz, -f)])
	if not lines.is_empty():
		ci.draw_multiline(lines, Color(0.05, 0.03, 0.08, 0.85) if night else Color(0.12, 0.16, 0.22, 0.7), 2.5)

## Pollen drifting downwind in the light (Skull mode: green-gold fireflies). One call.
static func motes(ci: CanvasItem, s: Vector2, t: float, wind: float, night: bool, n: int = 22) -> void:
	var lines := PackedVector2Array()
	for i in n:
		var sp := 0.5 + float(i * 37 % 11) / 11.0
		var x := fposmod(i * 211.7 + t * (wind * 0.8 + 8.0) * sp + sin(t * 0.6 + i) * 18.0, s.x)
		var y := fposmod(i * 97.3 - t * 9.0 * sp, s.y * 0.75) + s.y * 0.25
		var tw := 0.5 + 0.5 * sin(t * (1.5 + sp) + i)
		var d := 2.0 + 2.0 * tw
		lines.append(Vector2(x, y))
		lines.append(Vector2(x + d, y))
	ci.draw_multiline(lines, Color(0.75, 1.0, 0.55, 0.75) if night else Color(1.0, 0.96, 0.75, 0.55), 3.0)

## Dark corners over the whole screen; k = 0..1 strength (aiming tightens it a little).
static func vignette_over(ci: CanvasItem, s: Vector2, k: float) -> void:
	ci.draw_texture_rect(vignette(), Rect2(Vector2(-s.x * 0.1, -s.y * 0.1), s * 1.2), false, Color(1, 1, 1, clampf(k, 0.0, 1.0)))
