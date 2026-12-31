extends RefCounted

## Rust Pilot: the metal of the cockpit and the small figures on its screens, as ready-made flat meshes: each is ONE draw
## call however rich it is (dozens of draw_polygon calls a frame would cost more than the fight; docs/claude/games-notes.md).
## Edges carry a thin see-through hem, so they are smooth without antialiasing. Used by techwars_hud.gd only.

const STEEL := Color("2b3136")
const DEEP := Color("0b0d0f")
const SHINE := Color("56616a")
const RUST := Color("6b3a1e")
const COPPER := Color("a4582c")

# where things sit on the dashboard: from the middle of the lower edge of the screen, in units (720 = the screen's height)
const SUIT := Vector2(-162, -72)      # round monitor: your own suit, armor and shield
const HEAT := Vector2(0, -56)         # the dial
const GUNS := Vector2(190, -70)       # flat screen: the weapon table
const GUNS_HALF := Vector2(121, 50)

var _v := PackedVector2Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()

func done() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_COLOR] = _c
	a[Mesh.ARRAY_INDEX] = _i
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

## A filled shape, lighter above than below, with a soft hem.
func poly(p: PackedVector2Array, top: Color, low: Color, hem := 1.2) -> void:
	var tri := Geometry2D.triangulate_polygon(p)
	if tri.is_empty():
		return
	var y0 := INF
	var y1 := -INF
	var area := 0.0
	for i in p.size():
		y0 = minf(y0, p[i].y)
		y1 = maxf(y1, p[i].y)
		area += p[i].cross(p[(i + 1) % p.size()])
	var b := _v.size()
	for q in p:
		_v.append(q)
		_c.append(top.lerp(low, (q.y - y0) / maxf(0.001, y1 - y0)))
	for t in tri:
		_i.append(b + t)
	if hem <= 0.0:
		return
	var way := signf(area)
	for i in p.size():
		var n := (i + 1) % p.size()
		var d := (p[n] - p[i]).normalized()
		var out := Vector2(d.y, -d.x) * way * hem
		_quad(p[i], p[n], p[n] + out, p[i] + out, _c[b + i], _c[b + n], Color(_c[b + n], 0.0), Color(_c[b + i], 0.0))

func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	var s := _v.size()
	_v.append_array(PackedVector2Array([a, b, c, d]))
	_c.append_array(PackedColorArray([ca, cb, cc, cd]))
	_i.append_array(PackedInt32Array([s, s + 1, s + 2, s, s + 2, s + 3]))

## A line with soft sides; `round_` = lit along its middle like a pipe.
func line(a: Vector2, b: Vector2, w: float, col: Color, round_ := false) -> void:
	var n := (b - a).normalized().orthogonal() * w * 0.5
	var e := n.normalized() * 1.0
	if round_:
		var hi := col.lightened(0.35)
		var lo := col.darkened(0.55)
		_quad(a - n, b - n, b, a, lo, lo, hi, hi)
		_quad(a, b, b + n, a + n, hi, hi, lo, lo)
		col = lo
	else:
		_quad(a - n, b - n, b + n, a + n, col, col, col, col)
	var z := Color(col, 0.0)
	_quad(a - n, b - n, b - n - e, a - n - e, col, col, z, z)
	_quad(a + n, b + n, b + n + e, a + n + e, col, col, z, z)

func path(p: Array, w: float, col: Color, round_ := false) -> void:
	for i in p.size() - 1:
		line(p[i], p[i + 1], w, col, round_)

## A piece of a ring from r0 to r1; whole when a1 - a0 = TAU.
func ring(o: Vector2, r0: float, r1: float, c0: Color, c1: Color, a0 := 0.0, a1 := TAU, hem := 1.0) -> void:
	var n := maxi(3, int(ceil(absf(a1 - a0) * maxf(6.0, sqrt(r1) * 1.7))))
	for i in n:
		var p := Vector2.from_angle(lerpf(a0, a1, float(i) / n))
		var q := Vector2.from_angle(lerpf(a0, a1, float(i + 1) / n))
		_quad(o + p * r0, o + q * r0, o + q * r1, o + p * r1, c0, c0, c1, c1)
		if hem > 0.0:
			var z := Color(c1, 0.0)
			_quad(o + p * r1, o + q * r1, o + q * (r1 + hem), o + p * (r1 + hem), c1, c1, z, z)
			if r0 > 0.5:
				var y := Color(c0, 0.0)
				_quad(o + p * r0, o + q * r0, o + q * (r0 - hem), o + p * (r0 - hem), c0, c0, y, y)

func bolt(o: Vector2, r: float) -> void:
	ring(o, 0.0, r, SHINE, DEEP)
	line(o - Vector2(r, r) * 0.45, o + Vector2(r, r) * 0.45, r * 0.3, DEEP)

func lamp(o: Vector2, r: float, col: Color) -> void:
	ring(o, 0.0, r * 3.2, Color(col, 0.35), Color(col, 0.0), 0.0, TAU, 0.0)
	ring(o, 0.0, r, col.lightened(0.5), col)

static func _cut(o: Vector2, half: Vector2, cut: float) -> PackedVector2Array:
	return PackedVector2Array([o + Vector2(-half.x + cut, -half.y), o + Vector2(half.x - cut, -half.y), o + Vector2(half.x, -half.y + cut), o + Vector2(half.x, half.y - cut),
		o + Vector2(half.x - cut, half.y), o + Vector2(-half.x + cut, half.y), o + Vector2(-half.x, half.y - cut), o + Vector2(-half.x, -half.y + cut)])

# ------------------------------------------------ the dashboard

## The console under the glass, round the middle of the lower edge.
static func dash() -> ArrayMesh:
	var k: RefCounted = new()
	# the shelf
	k.poly(PackedVector2Array([Vector2(-440, 70), Vector2(-412, -18), Vector2(-290, -58), Vector2(-226, -84), Vector2(-90, -84), Vector2(-62, -92), Vector2(62, -92), Vector2(90, -84), Vector2(330, -58), Vector2(436, -18), Vector2(460, 70)]), STEEL, DEEP)
	k.path([Vector2(-412, -18), Vector2(-290, -58), Vector2(-226, -84), Vector2(-90, -84), Vector2(-62, -92), Vector2(62, -92), Vector2(90, -84), Vector2(330, -58), Vector2(436, -18)], 2.4, SHINE)
	k.path([Vector2(-398, 0), Vector2(-284, -38)], 1.6, DEEP)
	k.path([Vector2(424, 0), Vector2(336, -36)], 1.6, DEEP)
	# pipes that run behind the monitors
	k.path([Vector2(-420, 0), Vector2(-330, -40), Vector2(-262, -92), Vector2(-212, -118)], 8.0, COPPER, true)
	k.path([Vector2(-84, -84), Vector2(-68, -104), Vector2(-42, -112), Vector2(30, -112), Vector2(52, -104), Vector2(62, -88)], 6.0, COPPER, true)
	k.path([Vector2(440, 6), Vector2(372, -26), Vector2(330, -72)], 7.0, STEEL.lightened(0.1), true)
	# a round monitor on the left
	k.poly(PackedVector2Array([SUIT + Vector2(-46, 50), SUIT + Vector2(46, 50), SUIT + Vector2(66, 120), SUIT + Vector2(-66, 120)]), STEEL.darkened(0.2), DEEP)
	k.ring(SUIT, 60.0, 76.0, STEEL.darkened(0.55), STEEL.lightened(0.12))
	k.ring(SUIT, 72.0, 74.5, SHINE, SHINE, -2.6, -0.6)
	k.ring(SUIT, 0.0, 61.0, Color("0d2229"), Color("050c0f"))
	for i in 4:
		k.bolt(SUIT + Vector2.from_angle(PI * 0.25 + i * PI * 0.5) * 69.0, 3.4)
	# the dial in the middle
	k.poly(_cut(HEAT + Vector2(0, 8), Vector2(62, 58), 20), STEEL.lightened(0.05), DEEP)
	k.ring(HEAT, 43.0, 51.0, DEEP, SHINE.darkened(0.25))
	k.ring(HEAT, 0.0, 44.0, Color("20150c"), Color("0c0805"))
	k.ring(HEAT, 40.5, 43.0, Color("a02a1c"), Color("a02a1c"), deg_to_rad(135.0 + 270.0 * 0.75), deg_to_rad(405.0))
	for s in [-1.0, 1.0]:
		k.bolt(HEAT + Vector2(54 * s, -40), 3.0)
	# the flat screen on the right, in a hood
	k.poly(PackedVector2Array([GUNS + Vector2(-GUNS_HALF.x - 16, -GUNS_HALF.y - 8), GUNS + Vector2(-GUNS_HALF.x + 6, -GUNS_HALF.y - 18), GUNS + Vector2(GUNS_HALF.x - 4, -GUNS_HALF.y - 18), GUNS + Vector2(GUNS_HALF.x + 18, -GUNS_HALF.y - 6),
		GUNS + Vector2(GUNS_HALF.x + 14, GUNS_HALF.y + 12), GUNS + Vector2(GUNS_HALF.x + 26, 130), GUNS + Vector2(-GUNS_HALF.x - 24, 130), GUNS + Vector2(-GUNS_HALF.x - 14, GUNS_HALF.y + 12)]), STEEL.lightened(0.08), DEEP)
	k.path([GUNS + Vector2(-GUNS_HALF.x - 16, -GUNS_HALF.y - 8), GUNS + Vector2(-GUNS_HALF.x + 6, -GUNS_HALF.y - 18), GUNS + Vector2(GUNS_HALF.x - 4, -GUNS_HALF.y - 18), GUNS + Vector2(GUNS_HALF.x + 18, -GUNS_HALF.y - 6)], 2.2, SHINE)
	k.poly(_cut(GUNS, GUNS_HALF + Vector2(5, 5), 12), DEEP, STEEL.darkened(0.2))
	k.poly(_cut(GUNS, GUNS_HALF, 9), Color("0d2229"), Color("050c0f"))
	for s in [-1.0, 1.0]:
		k.bolt(GUNS + Vector2((GUNS_HALF.x + 9) * s, -GUNS_HALF.y + 6), 2.8)
	# switches, seams, rust, small lamps
	for i in 5:
		var x := -86.0
		k.line(Vector2(x + 2, -62 + i * 12), Vector2(x + 16, -62 + i * 12), 6.0, SHINE.darkened(0.3) if i % 2 == 0 else RUST)
	k.lamp(Vector2(-300, -36), 3.4, Color("ff7a3c"))
	k.lamp(Vector2(-318, -30), 3.4, Color("55f09a"))
	k.lamp(Vector2(352, -34), 3.4, Color("55f09a"))
	k.poly(PackedVector2Array([Vector2(-352, -30), Vector2(-318, -39), Vector2(-324, -18), Vector2(-346, -14)]), Color(RUST, 0.55), Color(RUST, 0.0))
	k.poly(PackedVector2Array([Vector2(318, -42), Vector2(356, -32), Vector2(344, -10), Vector2(326, -16)]), Color(RUST, 0.5), Color(RUST, 0.0))
	return k.done()

## The frame round the glass for a screen of w x h: brow, struts, sill. k = units to dots.
static func frame(w: float, h: float, k: float) -> ArrayMesh:
	var m: RefCounted = new()
	var b := 90.0 * k                                  # reaches past the edge: the frame swings
	var c := w * 0.5
	# the brow: a beam that dips to a middle block
	var top := PackedVector2Array([Vector2(-b, -b), Vector2(w + b, -b), Vector2(w + b, 78 * k), Vector2(w - 24 * k, 62 * k), Vector2(w - 112 * k, 17 * k), Vector2(c + 330 * k, 9 * k), Vector2(c + 296 * k, 3 * k),
		Vector2(c - 296 * k, 3 * k), Vector2(c - 330 * k, 9 * k), Vector2(112 * k, 17 * k), Vector2(24 * k, 62 * k), Vector2(-b, 78 * k)])
	m.poly(top, DEEP, STEEL)
	var rim: Array = Array(top.slice(2, 12))
	m.path(rim, 3.0 * k, SHINE)
	for s in [-1.0, 1.0]:
		var x := 0.0 if s < 0.0 else w
		var side := PackedVector2Array([Vector2(x + s * b, -b), Vector2(x - s * 28 * k, 56 * k), Vector2(x - s * 13 * k, h * 0.24), Vector2(x - s * 9 * k, h * 0.42), Vector2(x - s * 9 * k, h * 0.66), Vector2(x - s * 26 * k, h - 74 * k), Vector2(x + s * b, h + b)])
		m.poly(side, STEEL, DEEP)
		m.path(Array(side.slice(1, 6)), 3.0 * k, SHINE.darkened(0.2))
		# a pipe down the strut, clamps, bolts in the corner
		m.path([Vector2(x - s * 70 * k, -4 * k), Vector2(x - s * 20 * k, 40 * k), Vector2(x - s * 3 * k, h * 0.25), Vector2(x - s * 1 * k, h * 0.70)], 7.0 * k, COPPER, true)
		for y in [0.30, 0.50, 0.64]:
			m.line(Vector2(x - s * 12 * k, h * y), Vector2(x + s * 6 * k, h * y), 7.0 * k, STEEL.lightened(0.12))
		for i in 3:
			m.bolt(Vector2(x - s * (40 + i * 25) * k, (38 - i * 12.0) * k), 3.6 * k)
		m.lamp(Vector2(x - s * 128 * k, 5 * k), 2.6 * k, Color("ff7a3c"))
		# the sill rises to the corner
		var low := PackedVector2Array([Vector2(x + s * b, h + b), Vector2(x + s * b, h - 90 * k), Vector2(x - s * 22 * k, h - 76 * k), Vector2(x - s * 110 * k, h - 20 * k), Vector2(c + s * 380 * k, h - 9 * k), Vector2(c + s * 340 * k, h + b)])
		m.poly(low, STEEL, DEEP)
		m.path(Array(low.slice(1, 5)), 3.0 * k, SHINE.darkened(0.15))
		m.bolt(Vector2(x - s * 40 * k, h - 48 * k), 4.0 * k)
		m.bolt(Vector2(x - s * 92 * k, h - 16 * k), 3.6 * k)
	return m.done()

# ------------------------------------------------ signs on the glass (white: coloured when drawn)

## The ring of the cross: four pieces, and four short lines pointing in.
static func reticle() -> ArrayMesh:
	var k: RefCounted = new()
	var w := Color.WHITE
	for i in 4:
		var a := i * PI * 0.5
		k.ring(Vector2.ZERO, 60.0, 64.6, Color(0, 0, 0, 0.35), Color(0, 0, 0, 0.35), a + 0.17, a + PI * 0.5 - 0.17)
		k.ring(Vector2.ZERO, 61.0, 63.4, w, w, a + 0.17, a + PI * 0.5 - 0.17)
		var d := Vector2.from_angle(a + PI * 0.25)
		k.line(d * 48.0, d * 58.0, 2.0, w)
	return k.done()

## One piece of armor in a box of -1..1: [the filled plate, its rim].
static func plate() -> Array:
	var p := _cut(Vector2.ZERO, Vector2.ONE, 0.42)
	var fill: RefCounted = new()
	fill.poly(p, Color.WHITE, Color(0.72, 0.72, 0.72), 0.0)
	var rim: RefCounted = new()
	for i in p.size():
		var a := p[i]
		var b := p[(i + 1) % p.size()]
		rim._quad(a, b, b * 0.80, a * 0.80, Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE)
	return [fill.done(), rim.done()]
