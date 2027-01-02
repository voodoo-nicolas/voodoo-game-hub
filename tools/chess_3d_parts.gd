extends "res://tools/chess_3d_shapes.gd"
## Chess 3D's wardrobe: what the figures on the adventurers' skeleton wear and hold (crowns, horns, robes, armour), and the
## figures of the Royal Guard, Hollowmere Crypt and Ink Clan put together from it. One function per figure, `_fig_<name>(b, ...)`,
## named by the recipes in chess_3d_bake.gd (`SETS`). The newer sets' figures: chess_3d_folk.gd.
## The figure at rest: faces +z, its left is +x, arms straight out, feet at 0, hips 0.41, chest 0.97, shoulders 1.11;
## the head is a ball round HEAD, 0.54 wide each way. `b` = bone name -> bind.

const QUAT := "quaternius/piratekit/glb/"
const HEAD := Vector3(0, 1.75, 0)
const GOLD := Color(1.0, 0.74, 0.20, KEEP)
const DARK_GOLD := Color(0.78, 0.52, 0.12, KEEP)
const FUR := Color(0.96, 0.95, 0.92, KEEP)
const INK := Color(0.07, 0.065, 0.08, KEEP)
const BONE := Color(0.90, 0.86, 0.74, KEEP)
const IRON := Color(0.55, 0.56, 0.6, METAL)
const TEAM := Color(0.72, 0.72, 0.72, CLOTH)
const TEAM_DARK := Color(0.45, 0.45, 0.45, CLOTH)
const PLAIN := Color(0.82, 0.82, 0.82, ROBE)
const SHINE := Color(1.0, 0.8, 0.3, GLOW)
const WOOD := Color(0.42, 0.27, 0.15, KEEP)
const SKIN := Color(1.0, 0.78, 0.60, KEEP)

func _x(at: Vector3, turn: Vector3 = Vector3.ZERO, size: float = 1.0) -> Transform3D:
	return Transform3D(Basis.from_euler(turn) * Basis.from_scale(Vector3.ONE * size), at)

func _dim(c: Color, k: float) -> Color:
	return Color(c.r * k, c.g * k, c.b * k, c.a)

# ---------- what a tint does to a library model ----------

## The library's own rule with the cloth painted as the army's plain cloth and the leather in the army's colour
## (owner 2027-01-01: bishops black or soft beige, trimmed in the player's colour).
func _robe_tint(c: Color, _mat: Material) -> Color:
	var h := c.h * 360.0
	if h > 285.0 and h < 352.0 and c.s > 0.35:             # the cape: plain as well, a little darker
		return Color(0.62, 0.62, 0.62, ROBE)
	if c.s < 0.24 and c.v > 0.4:
		return Color(c.v, c.v, c.v, CLOTH)              # the white piping and buttons
	if h > 200.0 and h < 280.0 and c.s > 0.25:
		var w := clampf(c.v * 1.55, 0.0, 1.0)
		return Color(w, w, w, ROBE)
	if h < 30.0 and c.s > 0.5 and c.v < 0.95:
		return Color(c.v, c.v, c.v, CLOTH)              # belt, hat band, boots
	return Color(c, KEEP)

func _hair(tone: Color) -> Callable:                     # brown hair and beard take another colour
	return func(c: Color, _mat):
		var h := c.h * 360.0
		if (h > 5.0 and h < 45.0 and c.v < 0.8 and c.s > 0.4) or (c.s < 0.16 and c.v > 0.3 and c.v < 0.7):
			return Color(tone.r * (0.55 + c.v * 0.7), tone.g * (0.55 + c.v * 0.7), tone.b * (0.55 + c.v * 0.7), KEEP)
		return Color(c, KEEP)

func _skin_to(tone: Color, hair: Color) -> Callable:     # another skin (green, grey), another hair
	var t := _hair(hair)
	return func(c: Color, m):
		var h := c.h * 360.0
		if c.v > 0.78 and h < 40.0 and c.s > 0.2 and c.s < 0.55:
			return Color(tone.r * c.v, tone.g * c.v, tone.b * c.v, KEEP)
		return t.call(c, m)

func _all(tone: Color) -> Callable:                       # one colour, the model's own light and dark kept
	return func(c: Color, _mat):
		var k := 0.55 + 0.6 * c.v
		return Color(minf(tone.r * k, 1.0), minf(tone.g * k, 1.0), minf(tone.b * k, 1.0), tone.a)

func _steel(k: float) -> Callable:                        # the usual rule, its metal a shade darker or lighter
	return func(c: Color, _mat):
		c.a = _mask(c)
		return Color(c.r * k, c.g * k, c.b * k, c.a) if c.a == METAL else c

func _bone_paint(c: Color, _mat: Material) -> Color:       # skull and bones: the army's pale or dark bone, black sockets, lit eyes
	if c.v < 0.35:
		return Color(0.03, 0.03, 0.04, KEEP)
	if c.v > 0.88 and c.s < 0.1:
		return SHINE
	return Color(c.v * 1.1, c.v * 1.1, c.v * 1.1, METAL)

# ---------- heads ----------

## The king's crown: a broad jewelled band on ermine, velvet inside, four arches and a cross (owner 2027-01-01: "beefier, right
## now it looks like golden spikes coming out of his head"). `k` scales it round the head.
func _crown_king(bind: int, k: float = 1.0, cross: bool = true) -> void:
	var was := sp
	sp = sp * _x(Vector3(0, 2.06, -0.02), Vector3(-0.06, 0, 0), k)
	_ball(Vector3(0, 0.14, 0), Vector3(0.43, 0.42, 0.43), TEAM, bind, Basis(), 14, 7)
	_fur_roll(0.475, 0.0, 0.085, bind, {"seg": 18})
	_lathe([Vector2(0.45, 0.05), Vector2(0.50, 0.05), Vector2(0.50, 0.05), Vector2(0.53, 0.26), Vector2(0.53, 0.26), Vector2(0.46, 0.26)], GOLD, bind, {"seg": 20})
	_hoop(0.52, 0.27, 0.035, _dim(GOLD, 0.85), bind, {"seg": 20})
	for i in 8:
		var a := TAU * i / 8.0
		var d := Vector3(sin(a), 0, cos(a))
		var turn := Basis(Vector3.UP, a)
		if i % 2 == 0:                       # a broad leaf, and an arch from it to the top
			_tube([d * 0.53 + Vector3(0, 0.24, 0), d * 0.57 + Vector3(0, 0.40, 0), d * 0.60 + Vector3(0, 0.56, 0)], [0.10, 0.15, 0.02], GOLD, bind, {"up": d, "flat": 0.35})
			_ball(d * 0.60 + Vector3(0, 0.58, 0), Vector3.ONE * 0.055, FUR, bind, Basis(), 7, 5)
			_tube([d * 0.53 + Vector3(0, 0.30, 0), d * 0.50 + Vector3(0, 0.58, 0), d * 0.28 + Vector3(0, 0.74, 0), Vector3(0, 0.70, 0)], [0.05, 0.06, 0.055, 0.05], GOLD, bind, {"up": d, "flat": 0.7, "sides": 6})
			_ball(d * 0.53 + Vector3(0, 0.15, 0), Vector3(0.085, 0.085, 0.04), Color(0.9, 0.9, 0.9, CLOTH), bind, turn, 8, 5)
		else:
			_tube([d * 0.53 + Vector3(0, 0.25, 0), d * 0.55 + Vector3(0, 0.42, 0)], [0.075, 0.03], _dim(GOLD, 0.92), bind, {"up": d, "flat": 0.4, "steps": 1})
			_ball(d * 0.555 + Vector3(0, 0.45, 0), Vector3.ONE * 0.05, GOLD, bind, Basis(), 7, 5)
			_ball(d * 0.52 + Vector3(0, 0.15, 0), Vector3(0.05, 0.05, 0.04), FUR, bind, turn, 7, 5)
	_ball(Vector3(0, 0.77, 0), Vector3.ONE * 0.10, GOLD, bind, Basis(), 10, 6)
	if cross:
		_block(Vector3(0, 0.98, 0), Vector3(0.075, 0.30, 0.07), GOLD, bind)
		_block(Vector3(0, 1.01, 0), Vector3(0.24, 0.075, 0.07), GOLD, bind)
	sp = was

## The queen's: an open diadem, higher in front, pearls on every point.
func _crown_queen(bind: int, k: float = 1.0) -> void:
	var was := sp
	sp = sp * _x(Vector3(0, 2.05, 0.0), Vector3(-0.10, 0, 0), k)
	_lathe([Vector2(0.43, 0.0), Vector2(0.47, 0.0), Vector2(0.47, 0.0), Vector2(0.49, 0.17), Vector2(0.49, 0.17), Vector2(0.43, 0.17)], GOLD, bind, {"seg": 20})
	_hoop(0.475, 0.0, 0.035, _dim(GOLD, 0.85), bind, {"seg": 18})
	for i in 9:
		var a := TAU * i / 9.0
		var d := Vector3(sin(a), 0, cos(a))
		var tall := 0.24 + 0.24 * pow(maxf(cos(a * 0.5), 0.0), 2.0)
		_tube([d * 0.48 + Vector3(0, 0.13, 0), d * 0.52 + Vector3(0, 0.13 + tall * 0.5, 0), d * 0.57 + Vector3(0, 0.15 + tall, 0)], [0.13, 0.10, 0.02], GOLD, bind, {"up": d, "flat": 0.32, "steps": 2})
		_ball(d * 0.575 + Vector3(0, 0.19 + tall, 0), Vector3.ONE * (0.075 if i == 0 else 0.055), FUR, bind, Basis(), 8, 5)
		_ball(d * 0.49 + Vector3(0, 0.09, 0), Vector3(0.055, 0.055, 0.035), Color(0.95, 0.95, 0.95, CLOTH), bind, Basis(Vector3.UP, a), 7, 5)
	_ball(Vector3(0, 0.30, 0.525), Vector3(0.085, 0.11, 0.05), Color(1, 1, 1, CLOTH), bind, Basis(), 9, 6)
	sp = was

## One horn pair: [points of the left one], [radii]; ringed near the root, pale at the tip.
func _horns(pts: Array, radii: Array, bind: int, tone: Color = BONE, rings: int = 2) -> void:
	for s in [1.0, -1.0]:
		var p: Array = pts.map(func(q): return Vector3(q.x * s, q.y, q.z))
		var paint: Array = []
		for i in p.size():
			paint.append(Color(tone.lerp(Color(0.16, 0.12, 0.10), 0.75 * (1.0 - float(i) / (p.size() - 1))), tone.a))
		_tube(p, radii, paint, bind, {"sides": 9, "steps": 4})
		for i in rings:
			var u := 0.35 + 0.55 * i
			var at := _spline(p, u)
			var dir := (_spline(p, u + 0.1) - at).normalized()
			var r: float = lerpf(radii[0], radii[1], minf(u, 1.0)) * 1.12
			_tube([at - dir * 0.035, at + dir * 0.035], [r, r], GOLD, bind, {"steps": 1, "sides": 9})

## The dark king's helmet: black iron to the brow, a nose guard, two great horns and a blade of spikes between them
## (owner 2027-01-01: "more of a horned helmet, something SHAPED differently").
func _horn_helm(bind: int, k: float = 1.0) -> void:
	var was := sp
	sp = sp * _x(HEAD, Vector3.ZERO, k)
	var steel := Color(0.62, 0.62, 0.64, METAL)
	_lathe([Vector2(0.60, 0.10), Vector2(0.62, 0.14), Vector2(0.60, 0.32), Vector2(0.50, 0.50), Vector2(0.30, 0.62), Vector2(0.0, 0.67)], steel, bind, {"seg": 18})
	_hoop(0.605, 0.14, 0.05, GOLD, bind, {"seg": 18, "tall": 1.4})
	_lathe([Vector2(0.58, -0.36), Vector2(0.62, -0.10), Vector2(0.61, 0.14)], _dim(steel, 0.8), bind, {"arc": [70.0, 290.0], "seg": 12, "both": true})
	_tube([Vector3(0, 0.20, 0.61), Vector3(0, 0.0, 0.62), Vector3(0, -0.16, 0.60)], [0.11, 0.075, 0.03], GOLD, bind, {"up": Vector3.BACK, "flat": 0.5})
	_horns([Vector3(0.50, 0.28, 0.02), Vector3(0.86, 0.34, 0.06), Vector3(1.06, 0.66, 0.06), Vector3(0.98, 1.05, 0.0), Vector3(0.74, 1.30, -0.04)], [0.19, 0.175, 0.14, 0.085, 0.0], bind)
	for i in 5:
		var a := lerpf(0.55, -0.9, i / 4.0)
		var d := Vector3(0, cos(a), sin(a))
		_spike(d * 0.60, d * (0.98 - 0.07 * absf(i - 1.5)), 0.085, GOLD, bind, 5)
	_ball(Vector3(0, 0.30, 0.60), Vector3(0.10, 0.12, 0.05), Color(1.0, 0.5, 0.2, GLOW), bind, Basis(), 9, 6)
	sp = was

## The dark queen's: tall horns like a lyre on a close cap.
func _horn_diadem(bind: int, k: float = 1.0) -> void:
	var was := sp
	sp = sp * _x(HEAD, Vector3.ZERO, k)
	_lathe([Vector2(0.60, 0.20), Vector2(0.62, 0.23), Vector2(0.57, 0.36), Vector2(0.44, 0.53), Vector2(0.22, 0.63), Vector2(0.0, 0.65)], Color(0.5, 0.5, 0.5, ROBE), bind, {"seg": 16})
	_hoop(0.605, 0.22, 0.045, GOLD, bind, {"seg": 18, "tall": 1.5})
	_horns([Vector3(0.30, 0.48, 0.05), Vector3(0.62, 0.74, 0.02), Vector3(0.66, 1.08, -0.04), Vector3(0.44, 1.38, -0.08), Vector3(0.52, 1.66, -0.10)], [0.15, 0.135, 0.11, 0.07, 0.0], bind, Color(0.95, 0.9, 0.82, KEEP))
	_tube([Vector3(0, 0.22, 0.62), Vector3(0, 0.44, 0.60), Vector3(0, 0.80, 0.50)], [0.11, 0.13, 0.0], GOLD, bind, {"up": Vector3.BACK, "flat": 0.3})
	_ball(Vector3(0, 0.38, 0.635), Vector3(0.07, 0.10, 0.045), Color(1.0, 0.5, 0.2, GLOW), bind, Basis(), 8, 6)
	sp = was

## A horsehair plume over a helmet, from the brow down the neck: thick tufts, seen from every side and from above
## (owner 2027-01-01: pawn and knight must differ from above; later the same day: "make the hair on the helmet bigger").
func _plume(bind: int, k: float = 1.0) -> void:
	var mid := Vector3(0, 1.80, -0.02)
	_lathe([Vector2(0.10, 0.0), Vector2(0.10, 0.10)], GOLD, bind, {"at": _x(Vector3(0, 2.38, 0.0)), "seg": 8})
	var count := 13
	for i in count:
		var u := float(i) / (count - 1)
		var a := lerpf(deg_to_rad(52.0), deg_to_rad(-118.0), u)
		var long := (0.50 + 0.34 * sin(PI * minf(u * 1.25, 1.0))) * k
		var d := Vector3(0, cos(a), sin(a))
		var back := Vector3(0, cos(a - 0.55), sin(a - 0.55))
		for s in [-1.0, 0.0, 1.0]:
			var lean := Vector3(s * 0.13 * k, 0, 0)
			var tone := Color(0.95, 0.95, 0.95, CLOTH) if (i + int(s)) % 2 == 0 else Color(0.62, 0.62, 0.62, CLOTH)
			var r := (0.125 if s == 0.0 else 0.10) * k
			_tube([mid + d * 0.50 + lean * 0.4, mid + d * (0.56 + long * 0.55) + lean, mid + d * (0.56 + long * 0.7) + back * long * (0.38 if s == 0.0 else 0.26) + lean * 1.25],
				[r, r * 1.15, 0.01], tone, bind, {"sides": 6, "steps": 2})
	_tube([mid + Vector3(0, -0.10, -0.60), mid + Vector3(0, -0.50, -0.78), mid + Vector3(0, -0.95, -0.74)], [0.15 * k, 0.17 * k, 0.0], Color(0.8, 0.8, 0.8, CLOTH), bind, {"sides": 7})

## A roll of white fur with the little black tails of ermine.
func _fur_roll(r: float, y: float, thick: float, bind: int, o: Dictionary = {}) -> void:
	_hoop(r, y, thick, FUR, bind, o)
	var at: Transform3D = o.get("at", Transform3D())
	for i in 12:
		var a := TAU * (i + 0.5) / 12.0
		var low := -0.35 if i % 2 else 0.35
		var d := Vector3(sin(a), 0, cos(a) * float(o.get("deep", 1.0)))
		_ball(at * (d * (r + thick * 0.92) + Vector3(0, y + thick * low, 0)), Vector3(thick * 0.20, thick * 0.36, thick * 0.20), INK, bind, Basis(), 6, 4)

## Ermine and a clasp round the shoulders.
func _ermine(b: Dictionary) -> void:
	_fur_roll(0.34, 1.17, 0.13, b["chest"], {"seg": 22, "deep": 0.95, "tall": 0.9})
	_ball(Vector3(0, 1.13, 0.43), Vector3(0.09, 0.09, 0.05), GOLD, b["chest"], Basis(), 9, 6)

## A mantle from the shoulders to the ground, open in front.
func _mantle(b: Dictionary, c: Color, hem, wide: float = 1.0) -> void:
	var prof := [Vector2(0.60 * wide, 0.05), Vector2(0.56 * wide, 0.16), Vector2(0.50 * wide, 0.5), Vector2(0.45, 0.85), Vector2(0.38, 1.12), Vector2(0.27, 1.22)]
	_lathe(prof, c, [b["hips"], b["hips"], b["hips"], b["spine"], b["chest"], b["chest"]], {"arc": [62.0, 298.0], "seg": 18, "both": true, "folds": [9, 0.07]})
	if hem is Color:
		_lathe([Vector2(0.62 * wide, 0.03), Vector2(0.64 * wide, 0.08), Vector2(0.58 * wide, 0.17)], hem, b["hips"], {"arc": [62.0, 298.0], "seg": 18, "both": true, "folds": [9, 0.07]})

## A collar that stands up behind the head.
func _high_collar(b: Dictionary, c: Color, tall: float = 0.62) -> void:
	_lathe([Vector2(0.34, 1.10), Vector2(0.52, 1.10 + tall * 0.45), Vector2(0.76, 1.10 + tall)], c, b["chest"], {"arc": [75.0, 285.0], "seg": 14, "both": true, "folds": [7, -0.05]})

## A gown to the ground. `r` = how wide at the hem; `panel` = the colour of its front breadth.
func _dress(b: Dictionary, c: Color, r: float, hem, panel = null, k: float = 1.0) -> void:
	var prof := [Vector2(r, 0.02), Vector2(r * 0.94, 0.12), Vector2(r * 0.74, 0.30), Vector2(0.38, 0.50), Vector2(0.30, 0.68), Vector2(0.29, 0.74)]
	prof = prof.map(func(p): return p * k)
	_lathe(prof, c, b.get("hips", b.get("Hips", 0)), {"seg": 24, "folds": [10, 0.06]})
	if panel is Color:
		_lathe(prof.map(func(p): return Vector2(p.x * 1.03 + 0.005, p.y)), panel, b.get("hips", b.get("Hips", 0)), {"arc": [-26.0, 26.0], "seg": 6, "both": true, "folds": [10, 0.06]})
	if hem is Color:
		_hoop(r * k, 0.05 * k, 0.045 * k, hem, b.get("hips", b.get("Hips", 0)), {"seg": 24, "folds": [10, 0.06]})

## Puffed shoulders.
func _puffs(b: Dictionary, c: Color, r: float = 0.17) -> void:
	for s in [["l", 1.0], ["r", -1.0]]:
		_ball(Vector3(0.27 * s[1], 1.11, 0), Vector3(r, r, r), c, b["upperarm." + s[0]], Basis(), 10, 7)
		_hoop(0.10, 0.0, 0.03, GOLD, b["upperarm." + s[0]], {"at": Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.42 * s[1], 1.11, 0)), "seg": 10})

## Standing still the hands hold things straight ahead; a staff or a wand is held up.
const LIFTED := Transform3D(Vector3(0.643, 0.766, 0), Vector3(-0.766, 0.643, 0), Vector3(0, 0, 1), Vector3.ZERO)

## The wand with a puff ball (the owner's photo). Held as the library's weapons are: up is +y.
func _puff_wand(b: Dictionary, hand: String = "handslot.r") -> void:
	var was := sp
	sp = sp * hold[hand] * LIFTED
	var bd: int = b[hand]
	_tube([Vector3(0, -0.30, 0), Vector3(0, 0.95, 0)], [0.042, 0.032], GOLD, bd, {"steps": 1, "sides": 7})
	_ball(Vector3(0, -0.32, 0), Vector3.ONE * 0.07, Color(1, 1, 1, CLOTH), bd, Basis(), 8, 5)
	_hoop(0.06, 0.86, 0.03, GOLD, bd, {"seg": 8})
	_ball(Vector3(0, 1.14, 0), Vector3.ONE * 0.19, FUR, bd, Basis(), 10, 7)
	for i in 22:                                    # tufts all over it
		var y := 1.0 - 2.0 * (i + 0.5) / 22.0
		var a := i * 2.39996
		var d := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		_ball(Vector3(0, 1.14, 0) + d * 0.19, Vector3.ONE * 0.085, FUR if i % 3 else Color(1, 1, 1, CLOTH), bd, Basis(), 6, 4)
	sp = was

## A long curved knife.
func _knife(b: Dictionary, hand: String = "handslot.r", k: float = 1.0) -> void:
	var was := sp
	sp = sp * hold[hand] * _x(Vector3.ZERO, Vector3.ZERO, k)
	var bd: int = b[hand]
	_tube([Vector3(0, -0.20, 0), Vector3(0, 0.10, 0)], [0.055, 0.05], INK, bd, {"steps": 1, "sides": 7})
	_ball(Vector3(0, -0.23, 0), Vector3.ONE * 0.07, Color(1.0, 0.4, 0.2, GLOW), bd, Basis(), 7, 5)
	_tube([Vector3(-0.20, 0.16, 0), Vector3(0, 0.11, 0), Vector3(0.20, 0.16, 0)], [0.03, 0.055, 0.03], GOLD, bd, {"sides": 6, "steps": 2})
	_tube([Vector3(0, 0.12, 0), Vector3(0.03, 0.45, 0), Vector3(0.02, 0.75, 0), Vector3(-0.12, 1.05, 0)], [0.10, 0.12, 0.095, 0.0], Color(0.88, 0.9, 0.95, KEEP), bd, {"up": Vector3.BACK, "flat": 0.22, "sides": 6})
	sp = was

## An arrow stuck in something: where its head is, which way it came from.
func _arrow(at: Vector3, from: Vector3, bind: int) -> void:
	var d := from.normalized()
	_tube([at, at + d * 0.62], [0.022, 0.022], WOOD, bind, {"steps": 1, "sides": 5})
	for i in 3:
		var side := d.cross(Vector3.UP).normalized().rotated(d, TAU * i / 3.0)
		_tube([at + d * 0.44 + side * 0.03, at + d * 0.64 + side * 0.06], [0.05, 0.05], Color(0.9, 0.9, 0.9, CLOTH), bind, {"up": d.cross(side), "flat": 0.15, "steps": 1, "sides": 4})

# ---------- Royal Guard ----------

const SHIELDS := ["shield_square", "shield_round", "shield_spikes", "shield_badge"]

## A shield's wood in the army's colour, darker or lighter (`k`; 0 = plain wood), its iron as it is.
func _shield_tint(k: float) -> Callable:
	return func(c: Color, _mat):
		c.a = _mask(c)
		var h := c.h * 360.0
		if c.a != METAL and k > 0.0 and h > 10.0 and h < 50.0 and c.s > 0.3:
			var w := clampf(c.v * 1.25 * k, 0.0, 1.0)
			return Color(w, w, w, CLOTH)
		return c

## Four pawns: another shield each, the steel a shade warmer or colder, and light wear and tear (owner 2027-01-01).
func _fig_guard_pawn(b: Dictionary, i: int) -> void:
	worn = [0.45, 0.8, 0.6, 1.0][i]
	shade = [0.0, 0.9, -0.9, 0.4][i]
	_parts("Knight", ["ArmLeft", "ArmRight", "Body", "Head", "Helmet", "LegLeft", "LegRight"], b, _steel([1.0, 0.82, 1.1, 0.92][i]))
	_gear("sword_1handed", "handslot.r", b, Transform3D(Basis.from_scale(Vector3(1, 0.72 if i == 3 else 1.0, 1)), Vector3.ZERO))
	_gear(SHIELDS[i], "handslot.l", b, Transform3D(), _shield_tint([1.0, 0.0, 0.8, 1.05][i]))
	# a short cloak: from behind, where his own player sits, it says whose man he is
	_lathe([Vector2(0.47, 0.50), Vector2(0.43, 0.72), Vector2(0.37, 1.02), Vector2(0.26, 1.20)], TEAM if i != 1 else TEAM_DARK, [b["spine"], b["spine"], b["chest"], b["chest"]], {"arc": [110.0, 250.0], "seg": 10, "both": true, "folds": [7, 0.08]})
	if i == 1:                                      # a painted boss and rim on the round one
		var was := sp
		sp = hold["handslot.l"]
		_ball(Vector3(0, 0, 0.16), Vector3(0.17, 0.17, 0.10), TEAM, b["handslot.l"], Basis(), 10, 6)
		sp = was
	if i == 3:                                      # the veteran: an arrow in his shield, a bandage round the helmet
		var h: Transform3D = hold["handslot.l"]
		_arrow(h * Vector3(0.08, 0.12, 0.10), h.basis * Vector3(0.15, 0.45, 0.9), b["handslot.l"])
		_hoop(0.565, 2.0, 0.035, Color(0.86, 0.80, 0.68, KEEP), b["head"], {"tall": 2.4, "at": _x(Vector3(0, 0.0, 0), Vector3(0, 0, 0.10)), "seg": 16})
	if i == 2:                                      # a sash
		_tube([Vector3(0.27, 1.16, 0.24), Vector3(0.0, 0.86, 0.43), Vector3(-0.30, 0.52, 0.30)], [0.07, 0.08, 0.07], TEAM, b["chest"], {"up": Vector3.BACK, "flat": 0.3})

func _fig_guard_rider(b: Dictionary) -> void:
	_parts("Knight", ["ArmLeft", "ArmRight", "Body", "Cape", "Head", "Helmet", "HelmetVisor", "LegLeft", "LegRight"], b)
	_gear("sword_1handed", "handslot.r", b)
	_gear("shield_badge_color", "handslot.l", b)
	_plume(b["head"], 1.3)

func _fig_guard_bishop(b: Dictionary) -> void:
	_parts("Mage", ["ArmLeft", "ArmRight", "Body", "Cape", "Head", "LegLeft", "LegRight"], b, _robe_tint)
	_part("Mage", "Hat", b, _robe_tint, _slim_hat)
	_skirts(b)
	_gear("staff", "handslot.r", b, LIFTED)

## The bishop's long robe: plain cloth, its hem and the stole in the army's colour.
func _skirts(b: Dictionary) -> void:
	var prof := [Vector2(0.47, 0.03), Vector2(0.45, 0.12), Vector2(0.41, 0.35), Vector2(0.36, 0.56), Vector2(0.33, 0.66)]
	_lathe(prof, PLAIN, b["hips"], {"seg": 20, "folds": [8, 0.07], "deep": 0.95})
	_hoop(0.465, 0.07, 0.04, TEAM, b["hips"], {"seg": 20, "folds": [8, 0.07], "deep": 0.95, "tall": 1.5})
	for s in [1.0, -1.0]:
		_tube([Vector3(0.17 * s, 1.14, 0.30), Vector3(0.15 * s, 0.85, 0.425), Vector3(0.15 * s, 0.55, 0.42), Vector3(0.17 * s, 0.22, 0.45)], [0.06, 0.075, 0.08, 0.10], TEAM, b["spine"], {"up": Vector3.BACK, "flat": 0.25})
		_tube([Vector3(0.17 * s, 0.24, 0.455), Vector3(0.17 * s, 0.17, 0.465)], [0.102, 0.102], GOLD, b["spine"], {"up": Vector3.BACK, "flat": 0.27, "steps": 1})

func _fig_guard_queen(b: Dictionary) -> void:
	_parts("Rogue", ["ArmLeft", "ArmRight", "Body", "Cape", "Head", "LegLeft", "LegRight"], b)
	_dress(b, TEAM, 0.66, GOLD, FUR)
	_puffs(b, TEAM)
	_hoop(0.305, 0.72, 0.05, GOLD, b["hips"], {"seg": 16})
	_hoop(0.24, 1.17, 0.07, FUR, b["chest"], {"seg": 16})
	_crown_queen(b["head"], 1.08)
	_puff_wand(b)

func _fig_guard_queen_dark(b: Dictionary) -> void:
	_parts("Rogue", ["ArmLeft", "ArmRight", "Body", "LegLeft", "LegRight"], b, func(c: Color, _m):
		var k := _mask(c)
		if c.v > 0.78 and c.s > 0.2 and c.s < 0.55:
			return Color(c, KEEP)                     # skin
		return Color(c.v, c.v, c.v, ROBE) if k != CLOTH else Color(c.v, c.v, c.v, CLOTH))
	_part("Rogue", "Head", b, _skin_to(Color(0.98, 0.84, 0.76), Color(0.13, 0.10, 0.15)))
	_dress(b, Color(0.6, 0.6, 0.6, ROBE), 0.70, TEAM, TEAM)
	for i in 9:                                     # a torn overskirt, points down
		var a := TAU * (i + 0.5) / 9.0
		var d := Vector3(sin(a), 0, cos(a))
		_tube([d * 0.30 + Vector3(0, 0.70, 0), d * 0.47 + Vector3(0, 0.42, 0), d * 0.66 + Vector3(0, 0.20, 0)], [0.10, 0.15, 0.0], TEAM_DARK, b["hips"], {"up": d, "flat": 0.25, "steps": 2})
	_puffs(b, Color(0.6, 0.6, 0.6, ROBE), 0.15)
	_high_collar(b, TEAM, 0.40)
	_horn_diadem(b["head"])
	_knife(b, "handslot.r", 1.15)

func _fig_guard_king(b: Dictionary) -> void:
	_parts("Ranger", ["ArmLeft", "ArmRight", "Body", "LegLeft", "LegRight"], b)
	_part("Ranger", "Head", b, _hair(Color(1.15, 1.15, 1.12)))
	_mantle(b, TEAM, FUR)
	_ermine(b)
	_crown_king(b["head"], 1.12)
	_gear("sword_2handed_color", "handslot.r", b)

func _fig_guard_king_dark(b: Dictionary) -> void:
	_parts("Knight", ["ArmLeft", "ArmRight", "Body", "LegLeft", "LegRight"], b)
	_part("Barbarian", "Head", b, _skin_to(Color(0.94, 0.80, 0.72), Color(0.16, 0.13, 0.15)))
	_mantle(b, TEAM, INK)
	_high_collar(b, TEAM, 0.40)
	for s in [["l", 1.0], ["r", -1.0]]:             # spiked shoulders
		_ball(Vector3(0.30 * s[1], 1.15, 0), Vector3(0.20, 0.17, 0.20), IRON, b["upperarm." + s[0]], Basis(), 10, 6)
		for k in 3:
			_spike(Vector3((0.26 + 0.07 * k) * s[1], 1.24, 0.0), Vector3((0.28 + 0.13 * k) * s[1], 1.50 - 0.04 * k, 0.0), 0.05, GOLD, b["upperarm." + s[0]], 6)
	_horn_helm(b["head"])
	_gear("sword_2handed", "handslot.r", b)

# ---------- Hollowmere Crypt ----------

## A skull in place of an adventurer's head.
func _skull(b: Dictionary, k: float = 2.05) -> void:
	_graft(QUAT + "Characters_Skeleton.glb", "Head", Transform3D(Basis.from_scale(Vector3(k, k * 0.97, k * 0.95)), Vector3(0, 1.16 - 0.97 * k * 0.97, 0.11 * k)), b["head"], _bone_paint)

## The bishop of the dead: a long robe, a skull, the mage's hat (owner 2027-01-01).
func _fig_crypt_bishop(b: Dictionary) -> void:
	var tint := func(c: Color, m):
		if c.v > 0.85 and c.s > 0.2 and c.s < 0.55:
			return Color(0.8, 0.8, 0.8, METAL)        # his hands are bone
		return _robe_tint(c, m)
	_parts("Mage", ["ArmLeft", "ArmRight", "Body", "Cape", "LegLeft", "LegRight"], b, tint)
	_part("Mage", "Hat", b, _robe_tint, func(p): return _slim_hat(p) + Vector3(0, 0.06, 0.0))
	_skull(b)
	_skirts(b)
	_hoop(0.30, 1.16, 0.09, PLAIN, b["chest"], {"seg": 16})
	_gear("staff", "handslot.r", b, LIFTED)

## The knight who rides the white horse: a skull under an open helmet.
func _fig_crypt_rider(b: Dictionary) -> void:
	worn = 0.7
	_parts("Knight", ["ArmLeft", "ArmRight", "Body", "Cape", "LegLeft", "LegRight"], b)
	_skull(b, 1.95)
	_part("Knight", "HelmetVisor", b)
	_plume(b["head"], 1.05)
	_gear("sword_1handed", "handslot.r", b)
	_gear("shield_spikes", "handslot.l", b)

## And the one who lost his head: cold fire burns on his neck, and he carries a lantern of his own skull.
func _fig_crypt_rider_dark(b: Dictionary) -> void:
	worn = 0.8
	_parts("Knight", ["ArmLeft", "ArmRight", "Body", "Cape", "LegLeft", "LegRight"], b)
	_hoop(0.20, 1.22, 0.07, IRON, b["chest"], {"seg": 12})
	_high_collar(b, TEAM, 0.45)
	for i in 9:                                     # the fire
		var a := i * 2.4
		var r := 0.0 if i == 0 else 0.13
		var at := Vector3(sin(a) * r, 1.20, cos(a) * r)
		var tall := 0.95 if i == 0 else 0.45 + 0.28 * absf(sin(i * 1.7))
		_tube([at, at * Vector3(1.5, 1, 1.5) + Vector3(0, tall * 0.45, 0), at * Vector3(0.6, 1, 0.6) + Vector3(0.05 * sin(i * 3.0), tall, -0.06)], [0.10, 0.12 if i else 0.16, 0.0], SHINE, b["head"], {"sides": 6, "steps": 2})
	_gear("axe_1handed", "handslot.r", b)
	var h: Transform3D = hold["handslot.l"]          # his skull, in the other hand
	_graft(QUAT + "Characters_Skeleton.glb", "Head", h * Transform3D(Basis(Vector3.RIGHT, 0.2) * Basis.from_scale(Vector3.ONE * 1.25), Vector3(0, -1.5, 0.22)), b["handslot.l"], _bone_paint)

## Dress for the Pirate Kit's skeleton (its own bones, about 0.49 of the adventurers' head).
func _on_small_head() -> void:
	sp = _x(Vector3(0, 1.235, -0.10), Vector3.ZERO, 0.49) * Transform3D(Basis(), -HEAD)

func _crypt_gown(b: Dictionary) -> void:            # her bodice and skirts: no armour left on the white queen
	_dress(b, TEAM, 0.66, GOLD, FUR, 0.74)
	_lathe([Vector2(0.20, 0.52), Vector2(0.17, 0.60), Vector2(0.235, 0.78), Vector2(0.245, 0.88), Vector2(0.17, 0.965)], TEAM, [b["Hips"], b["Abdomen"], b["Torso"], b["Torso"], b["Torso"]],
		{"at": _x(Vector3(0, 0, -0.10)), "deep": 0.92, "seg": 18})
	_hoop(0.185, 0.565, 0.035, GOLD, b["Abdomen"], {"at": _x(Vector3(0, 0, -0.10)), "seg": 14})
	_hoop(0.165, 0.955, 0.035, FUR, b["Torso"], {"at": _x(Vector3(0, 0, -0.10)), "seg": 14})
	_lathe([Vector2(0.36, 0.30), Vector2(0.33, 0.70), Vector2(0.29, 1.05), Vector2(0.26, 1.36), Vector2(0.12, 1.50)], Color(0.93, 0.93, 0.95, KEEP), [b["Hips"], b["Torso"], b["Head"], b["Head"], b["Head"]],
		{"at": _x(Vector3(0, 0, -0.12)), "arc": [95.0, 265.0], "seg": 12, "both": true, "folds": [9, 0.06]})      # a veil

# ---------- Ink Clan ----------

const LACE := Color(0.72, 0.09, 0.10, KEEP)
const CORD := Color(0.85, 0.12, 0.12, KEEP)

## The samurai lord (owner's picture 2027-01-01): great gold horns on the helmet, a fanged half mask, plates laced with red
## cord, shoulder and hip plates, tassels, a long sword. `plate` = the lacquer.
func _fig_samurai(b: Dictionary, plate: Color, under: Color) -> void:
	_parts("Barbarian", ["ArmLeft", "ArmRight", "LegLeft", "LegRight"], b, func(c: Color, _m):
		if c.v > 0.8 and c.s > 0.2:
			return Color(c, KEEP)
		return Color(under.r * (0.5 + c.v), under.g * (0.5 + c.v), under.b * (0.5 + c.v), under.a))
	_part("Barbarian", "Head", b, _hair(Color(0.14, 0.12, 0.13)))
	var hd: int = b["head"]
	# trunk: five rows of lacquer plates, a red line of cord under each
	_lathe([Vector2(0.30, 0.42), Vector2(0.36, 0.60), Vector2(0.38, 0.9), Vector2(0.30, 1.16), Vector2(0.15, 1.24)], under, b["chest"], {"seg": 16, "deep": 0.88})
	for r in 5:
		var y := 0.58 + 0.115 * r
		var bd: int = b["spine"] if r < 2 else b["chest"]
		var w: float = [0.385, 0.40, 0.415, 0.415, 0.385][r]
		_lathe([Vector2(w + 0.025, y), Vector2(w + 0.03, y + 0.02), Vector2(w - 0.005, y + 0.125)], _dim(plate, 0.9 + 0.05 * (r % 2)), bd, {"seg": 18, "deep": 0.9})
		_hoop(w + 0.018, y + 0.005, 0.014, LACE, bd, {"seg": 18, "deep": 0.9})
	_block(Vector3(0, 1.10, 0.35), Vector3(0.40, 0.13, 0.05), plate, b["chest"], Basis(Vector3.RIGHT, -0.35))
	# the black belt of the picture, and hip plates hanging all round
	_hoop(0.37, 0.575, 0.06, INK, b["hips"], {"seg": 16, "deep": 0.95, "tall": 1.2})
	for i in 7:
		var a := TAU * i / 7.0
		var turn := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, -0.28)
		for r in 3:
			var at := Basis(Vector3.UP, a) * Vector3(0, 0.44 - 0.115 * r, 0.40 + 0.036 * r)
			_block(at, Vector3(0.30 + 0.02 * r, 0.125, 0.045), _dim(plate, 1.0 - 0.07 * r), b["hips"], turn)
			_block(at + Vector3(0, -0.055, 0) + turn * Vector3(0, 0, 0.018), Vector3(0.29 + 0.02 * r, 0.018, 0.03), LACE, b["hips"], turn)
		if i % 2 == 0:
			_ball(Basis(Vector3.UP, a) * Vector3(0, 0.33, 0.475), Vector3(0.035, 0.035, 0.02), GOLD, b["hips"], turn, 7, 4)
	for s in [["l", 1.0], ["r", -1.0]]:
		var k: String = s[0]
		var m: float = s[1]
		for r in 4:                                # shoulder plates, stepping down the arm
			var turn := Basis(Vector3.BACK, (-0.30 - 0.10 * r) * m)
			_block(Vector3((0.27 + 0.085 * r) * m, 1.245 - 0.035 * r, 0.0), Vector3(0.13, 0.05, 0.46 + 0.03 * r), _dim(plate, 1.05 - 0.06 * r), b["upperarm." + k], turn)
			_block(Vector3((0.325 + 0.085 * r) * m, 1.222 - 0.045 * r, 0.0), Vector3(0.022, 0.05, 0.45 + 0.03 * r), LACE, b["upperarm." + k], turn)
		_tube([Vector3(0.47 * m, 1.11, 0), Vector3(0.70 * m, 1.11, 0)], [0.145, 0.125], plate, b["lowerarm." + k], {"steps": 1, "sides": 9})
		_hoop(0.135, 0.0, 0.025, GOLD, b["lowerarm." + k], {"at": Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.69 * m, 1.11, 0)), "seg": 10})
		_block(Vector3(0.17 * m, 0.24, 0.13), Vector3(0.18, 0.24, 0.05), plate, b["lowerleg." + k])
		# cords and tassels from the helmet down the chest
		_tube([Vector3(0.40 * m, 1.62, 0.40), Vector3(0.36 * m, 1.36, 0.46), Vector3(0.30 * m, 1.10, 0.46)], [0.032, 0.032, 0.03], CORD, hd, {"sides": 6})
		_tube([Vector3(0.30 * m, 1.12, 0.46), Vector3(0.30 * m, 0.99, 0.48), Vector3(0.31 * m, 0.86, 0.48)], [0.045, 0.075, 0.085], CORD, hd, {"sides": 8, "steps": 2})
	# helmet: ribbed bowl, brow plate, a neck guard in flaring rows, turned-back wings
	var c0 := HEAD + Vector3(0, 0.02, -0.02)
	_lathe([Vector2(0.60, 0.12), Vector2(0.61, 0.20), Vector2(0.57, 0.38), Vector2(0.42, 0.55), Vector2(0.20, 0.64), Vector2(0.0, 0.66)], plate, hd, {"at": _x(c0), "seg": 24, "folds": [12, 0.02]})
	_ball(c0 + Vector3(0, 0.66, 0), Vector3(0.09, 0.06, 0.09), GOLD, hd, Basis(), 9, 5)
	_lathe([Vector2(0.72, 0.10), Vector2(0.70, 0.13), Vector2(0.59, 0.24)], _dim(plate, 0.8), hd, {"at": _x(c0), "arc": [-58.0, 58.0], "seg": 10, "both": true})      # the peak
	for r in 4:
		_lathe([Vector2(0.80 - 0.045 * r, -0.42 + 0.14 * r), Vector2(0.61 + 0.005 * r, -0.24 + 0.14 * r)], _dim(plate, 0.85 + 0.06 * (r % 2)), hd, {"at": _x(c0), "arc": [64.0, 296.0], "seg": 16, "both": true})
		_lathe([Vector2(0.81 - 0.045 * r, -0.435 + 0.14 * r), Vector2(0.80 - 0.045 * r, -0.405 + 0.14 * r)], LACE, hd, {"at": _x(c0), "arc": [64.0, 296.0], "seg": 16, "both": true})
	for m in [1.0, -1.0]:
		_block(c0 + Vector3(0.66 * m, 0.10, 0.20), Vector3(0.05, 0.27, 0.27), CORD, hd, Basis(Vector3.UP, 0.55 * m))
		# the great horns: broad, flat, turned up and out, their ends cut like a tail
		_tube([c0 + Vector3(0.05 * m, 0.24, 0.66), c0 + Vector3(0.36 * m, 0.30, 0.68), c0 + Vector3(0.66 * m, 0.58, 0.60), c0 + Vector3(0.78 * m, 0.98, 0.52), c0 + Vector3(0.95 * m, 1.24, 0.48)],
			[0.10, 0.16, 0.17, 0.13, 0.03], GOLD, hd, {"up": Vector3(0, 0.1, 1).normalized(), "flat": 0.28, "steps": 4})
		_tube([c0 + Vector3(0.77 * m, 0.92, 0.53), c0 + Vector3(0.70 * m, 1.14, 0.50)], [0.10, 0.0], GOLD, hd, {"up": Vector3.BACK, "flat": 0.28, "steps": 1})
	_ball(c0 + Vector3(0, 0.25, 0.68), Vector3(0.14, 0.13, 0.06), GOLD, hd, Basis(), 10, 6)
	for m in [1.0, -1.0]:
		_ball(c0 + Vector3(0.19 * m, 0.24, 0.72), Vector3(0.05, 0.05, 0.03), _dim(GOLD, 0.7), hd, Basis(), 7, 4)
	# half mask: cheeks, a broad nose, an open mouth with gold fangs
	var mask := Color(0.15, 0.11, 0.12, KEEP)
	_lathe([Vector2(0.30, -0.56), Vector2(0.46, -0.50), Vector2(0.565, -0.30), Vector2(0.575, -0.13)], mask, hd, {"at": _x(HEAD), "arc": [-72.0, 72.0], "seg": 14, "both": true, "deep": 0.97})
	_ball(HEAD + Vector3(0, -0.11, 0.57), Vector3(0.13, 0.10, 0.10), _dim(mask, 1.5), hd, Basis(), 9, 6)
	_tube([HEAD + Vector3(-0.24, -0.33, 0.54), HEAD + Vector3(-0.10, -0.25, 0.61), HEAD + Vector3(0.10, -0.25, 0.61), HEAD + Vector3(0.24, -0.33, 0.54)], [0.035, 0.04, 0.04, 0.035], GOLD, hd, {"sides": 6})
	_tube([HEAD + Vector3(-0.21, -0.40, 0.53), HEAD + Vector3(0, -0.43, 0.57), HEAD + Vector3(0.21, -0.40, 0.53)], [0.03, 0.035, 0.03], _dim(mask, 1.9), hd, {"sides": 6})
	for m in [1.0, -1.0]:
		_spike(HEAD + Vector3(0.13 * m, -0.28, 0.60), HEAD + Vector3(0.14 * m, -0.42, 0.64), 0.035, GOLD, hd, 6)
		_spike(HEAD + Vector3(0.22 * m, -0.42, 0.53), HEAD + Vector3(0.25 * m, -0.24, 0.60), 0.04, GOLD, hd, 6)
		_tube([HEAD + Vector3(0.10 * m, -0.05, 0.60), HEAD + Vector3(0.30 * m, 0.0, 0.53), HEAD + Vector3(0.42 * m, 0.09, 0.42)], [0.03, 0.05, 0.01], mask, hd, {"sides": 6})      # fierce brows
	_katana(b, "handslot.r", 1.25)
	# a second sword in its sheath at the hip
	_tube([Vector3(0.36, 0.66, 0.34), Vector3(0.45, 0.52, -0.05), Vector3(0.50, 0.44, -0.55)], [0.045, 0.045, 0.035], INK, b["hips"], {"sides": 7})
	_tube([Vector3(0.36, 0.66, 0.34), Vector3(0.32, 0.72, 0.56)], [0.045, 0.045], CORD, b["hips"], {"sides": 7, "steps": 1})

func _katana(b: Dictionary, hand: String, k: float = 1.0) -> void:
	var was := sp
	sp = sp * hold[hand] * _x(Vector3.ZERO, Vector3.ZERO, k)
	_katana_here(b[hand])
	sp = was

func _katana_here(bd: int) -> void:
	_tube([Vector3(0, -0.34, 0), Vector3(0, 0.10, 0)], [0.05, 0.05], func(a, _r): return CORD if int(a * 14.0) % 2 else INK, bd, {"sides": 7, "steps": 10})
	_ball(Vector3(0, -0.36, 0), Vector3(0.06, 0.04, 0.06), GOLD, bd, Basis(), 8, 4)
	_lathe([Vector2(0.0, 0.10), Vector2(0.15, 0.10), Vector2(0.15, 0.14), Vector2(0.0, 0.14)], GOLD, bd, {"seg": 10})
	_tube([Vector3(0, 0.12, 0), Vector3(0, 0.55, 0), Vector3(0, 1.0, -0.05), Vector3(0, 1.35, -0.15)], [0.06, 0.055, 0.05, 0.0], Color(0.90, 0.92, 0.96, KEEP), bd, {"up": Vector3.RIGHT, "flat": 0.25, "sides": 6})

## The clan's bishop, a ninja to the bone: hood and mask, a head band with long ends, two swords crossed on the back, a throwing star
## in the hand (owner 2027-01-01: "more ninja").
func _fig_ninja(b: Dictionary) -> void:
	var suit := func(c: Color, _m):
		if c.v > 0.8 and c.s > 0.2 and c.s < 0.6:
			return Color(c, KEEP)                     # the strip of face, the fingers
		if c.s < 0.35 and c.v < 0.25:
			return Color(c, KEEP)                     # eyes
		var w := 0.45 + 0.6 * c.v
		return Color(w, w, w, CLOTH)
	_parts("Rogue_Hooded", ["ArmLeft", "ArmRight", "Body", "Cape", "Head", "Mask", "LegLeft", "LegRight"], b, suit)
	var hd: int = b["head"]
	_hoop(0.535, 1.90, 0.035, CORD, hd, {"tall": 2.3, "seg": 18, "at": _x(Vector3(0, 0, -0.01))})
	_block(Vector3(0, 1.90, 0.555), Vector3(0.34, 0.17, 0.04), Color(0.8, 0.82, 0.86, KEEP), hd)
	_star(Vector3(0, 1.90, 0.585), 0.065, hd)
	for m in [1.0, -1.0]:
		_tube([Vector3(0.04 * m, 1.94, -0.58), Vector3(0.14 * m, 1.80, -0.82), Vector3(0.20 * m, 1.45, -0.92), Vector3(0.34 * m, 1.10, -1.02)], [0.07, 0.085, 0.09, 0.05], CORD, hd, {"up": Vector3.BACK, "flat": 0.2})
	_ball(Vector3(0, 1.94, -0.60), Vector3(0.09, 0.08, 0.06), CORD, hd, Basis(), 8, 5)
	_hoop(0.30, 1.18, 0.10, CORD, b["chest"], {"seg": 16})                     # the scarf
	_hoop(0.375, 0.60, 0.05, CORD, b["hips"], {"seg": 16, "deep": 0.92, "tall": 1.4})
	_tube([Vector3(0.12, 0.60, 0.36), Vector3(0.15, 0.40, 0.42), Vector3(0.17, 0.22, 0.42)], [0.05, 0.06, 0.05], CORD, b["hips"], {"up": Vector3.BACK, "flat": 0.25})
	for m in [1.0, -1.0]:                          # the crossed swords
		var was := sp
		sp = _x(Vector3(0.46 * m, 1.42, -0.42), Vector3(0, 0, PI - 0.72 * m), 0.95)
		_tube([Vector3(0, 0.14, 0), Vector3(0, 1.15, 0)], [0.055, 0.045], INK, b["chest"], {"steps": 1, "sides": 7})
		_tube([Vector3(0, -0.30, 0), Vector3(0, 0.10, 0)], [0.05, 0.05], func(a, _r): return CORD if int(a * 14.0) % 2 else INK, b["chest"], {"sides": 7, "steps": 10})
		_lathe([Vector2(0.0, 0.10), Vector2(0.12, 0.10), Vector2(0.12, 0.14), Vector2(0.0, 0.14)], GOLD, b["chest"], {"seg": 9})
		sp = was
	var was := sp
	sp = sp * hold["handslot.r"]
	_star(Vector3(0, 0.22, 0), 0.30, b["handslot.r"])
	sp = was

## A four-pointed throwing star, flat in the x-y plane.
func _star(at: Vector3, r: float, bind: int) -> void:
	var steel := Color(0.75, 0.78, 0.84, KEEP)
	for i in 4:
		var a := TAU * i / 4.0
		var d := Vector3(sin(a), cos(a), 0)
		var s := Vector3(cos(a), -sin(a), 0)
		var hub := 0.30 * r
		for z in [1.0, -1.0]:
			var p := [at + d * r, at + (d - s).normalized() * hub, at + Vector3(0, 0, 0.12 * r * z), at + (d + s).normalized() * hub]
			for t in [[p[0], p[1], p[2]], [p[0], p[2], p[3]]]:
				if z > 0.0:
					_tri(sp, t[0], t[1], t[2], steel, bind)
				else:
					_tri(sp, t[0], t[2], t[1], _dim(steel, 0.8), bind)

## A roof with turned-up corners: square, `r` half wide at the eaves, `top` at the ridge.
func _roof(y: float, r: float, tall: float, top: float, tile: Color, edge: Color, bind: int) -> void:
	var g: Array = []
	var under: Array = []
	for row in 5:
		var u := row / 4.0
		var w := lerpf(r, top, pow(u, 0.72))
		var line := PackedVector3Array()
		var low := PackedVector3Array()
		for i in 25:
			var side := (i / 6) % 4
			var f := (i % 6) / 6.0 * 2.0 - 1.0
			var p := Vector3(f * w, 0, w).rotated(Vector3.UP, side * PI * 0.5)
			p.y = y + tall * u + pow(absf(f), 3.0) * 0.16 * r * (1.0 - u)
			line.append(p)
			low.append(Vector3(p.x, p.y - 0.06 * (1.0 - u), p.z) if row == 0 else Vector3(p.x * 0.6, y - 0.02, p.z * 0.6))
		g.append(line)
		if row < 2:
			under.append(low)
	_sheet(g, func(a, k): return _dim(tile, 0.88 if int(k * 48.0) % 2 else 1.06) if a > 0.0 else edge, _one(bind), true)
	_sheet([under[1], under[0], g[0]], edge, _one(bind), true)

## The clan's tower: a three-storey pagoda on legs, a red torii for a gate (owner 2027-01-01).
func _fig_pagoda(b: Dictionary, at: Dictionary) -> void:
	var red := Color(0.74, 0.13, 0.10, KEEP)
	var wall := Color(0.93, 0.90, 0.80, KEEP)
	var tile := Color(0.62, 0.62, 0.62, CLOTH)
	var stone := Color(0.6, 0.6, 0.6, METAL)
	_prism(_x(Vector3(0, 0.26, 0)), Vector2(0.56, 0.52), Vector2(0.52, 0.48), 0.14, 4, stone, b["hips"])
	var floors := [[0.40, 0.40, 0.40, 0.70, "hips"], [0.98, 0.33, 0.34, 0.60, "chest"], [1.50, 0.28, 0.34, 0.52, "head"]]      # foot, half width, height, eaves
	for f in floors:
		var bd: int = b[f[4]]
		var w: float = f[1]
		_prism(_x(Vector3(0, f[0], 0)), Vector2(w, w), Vector2(w, w), f[2], 4, wall, bd)
		for x in [-1.0, 1.0]:
			for z in [-1.0, 1.0]:
				_tube([Vector3(w * x, f[0], w * z), Vector3(w * x, f[0] + f[2], w * z)], [0.05, 0.05], red, bd, {"steps": 1, "sides": 6})
		for i in 4:
			var turn := Basis(Vector3.UP, PI * 0.5 * i)
			_block(turn * Vector3(0, f[0] + f[2] - 0.03, w + 0.01), Vector3(w * 2.0, 0.07, 0.05), red, bd, turn)
			_block(turn * Vector3(0, f[0] + 0.03, w + 0.06), Vector3(w * 2.3, 0.05, 0.12), _dim(red, 0.75), bd, turn)
			if f[4] != "hips" and i != 0:
				_block(turn * Vector3(0, f[0] + 0.19, w + 0.005), Vector3(w * 0.7, 0.17, 0.03), Color(0.25, 0.16, 0.10, KEEP), bd, turn)
		_roof(f[0] + f[2], f[3], 0.20, w * 0.72, tile, red, bd)
	var hd: int = b["head"]
	for m in [1.0, -1.0]:                          # its eyes are two lit windows on the top storey
		_block(Vector3(0.12 * m, 1.69, 0.29), Vector3(0.14, 0.13, 0.03), SHINE, hd, Basis(Vector3.BACK, 0.18 * m))
		_block(Vector3(0.13 * m, 1.16, 0.34), Vector3(0.17, 0.17, 0.03), Color(0.25, 0.16, 0.10, KEEP), b["chest"])
	_tube([Vector3(0, 2.02, 0), Vector3(0, 2.72, 0)], [0.045, 0.02], GOLD, hd, {"steps": 1, "sides": 6})
	for i in 4:
		_hoop(0.085 - 0.012 * i, 2.16 + 0.12 * i, 0.025, GOLD, hd, {"seg": 9})
	_ball(Vector3(0, 2.72, 0), Vector3.ONE * 0.06, GOLD, hd, Basis(), 8, 5)
	# the gate in front of it: two posts, the lower beam, the long curved one on top
	for m in [1.0, -1.0]:
		_tube([Vector3(0.36 * m, 0.20, 0.64), Vector3(0.32 * m, 0.92, 0.62)], [0.055, 0.05], red, b["hips"], {"steps": 1, "sides": 8})
		_hoop(0.07, 0.21, 0.03, INK, b["hips"], {"at": _x(Vector3(0.36 * m, 0, 0.64)), "seg": 8})
	_block(Vector3(0, 0.74, 0.62), Vector3(0.84, 0.065, 0.06), red, b["hips"])
	_block(Vector3(0, 0.83, 0.64), Vector3(0.11, 0.13, 0.04), GOLD, b["hips"])
	_tube([Vector3(-0.60, 1.00, 0.62), Vector3(-0.28, 0.925, 0.62), Vector3(0.28, 0.925, 0.62), Vector3(0.60, 1.00, 0.62)], [0.06, 0.055, 0.055, 0.06], red, b["hips"], {"up": Vector3.UP, "flat": 0.8, "sides": 6})
	_tube([Vector3(-0.66, 1.075, 0.62), Vector3(-0.30, 0.985, 0.62), Vector3(0.30, 0.985, 0.62), Vector3(0.66, 1.075, 0.62)], [0.075, 0.07, 0.07, 0.075], tile, b["hips"], {"up": Vector3.UP, "flat": 0.45, "sides": 6})
	_limbs(b, at, red, _dim(red, 0.8), stone)

## Arms and legs of a walking building: beams, and fists and feet of `hard`.
func _limbs(b: Dictionary, at: Dictionary, beam: Color, joint: Color, hard: Color) -> void:
	for s in [["l", 1.0], ["r", -1.0]]:
		var k: String = s[0]
		var x: float = s[1]
		var sh: Vector3 = at["upperarm." + k]
		var el: Vector3 = at["lowerarm." + k]
		var ha: Vector3 = at["hand." + k]
		_ball(sh + Vector3(0.10 * x, 0, 0), Vector3.ONE * 0.15, joint, b["upperarm." + k], Basis(), 9, 6)
		_tube([sh + Vector3(0.08 * x, 0, 0), el], [0.10, 0.10], beam, b["upperarm." + k], {"steps": 1})
		_tube([el, ha], [0.13, 0.15], beam, b["lowerarm." + k], {"steps": 1})
		_ball(ha + Vector3(0.12 * x, 0, 0), Vector3(0.18, 0.19, 0.19), hard, b["hand." + k], Basis(), 10, 7)
		var hip: Vector3 = at["upperleg." + k]
		_tube([Vector3(hip.x + 0.05 * x, 0.42, 0), Vector3(hip.x + 0.05 * x, 0.20, 0)], [0.13, 0.12], beam, b["upperleg." + k], {"steps": 1})
		_ball(Vector3(hip.x + 0.05 * x, 0.10, 0.06), Vector3(0.16, 0.10, 0.23), hard, b["foot." + k], Basis(), 10, 6)

## The wizard's hat is a metre and a half wide as it comes (owner 2026-12-31: "less wide"): the brim is drawn in to
## just outside his head, the leaning tip stays.
func _slim_hat(p: Vector3) -> Vector3:
	var r := Vector2(p.x, p.z).length()
	if r < 0.55 or p.y > 2.32:
		return p
	var k := (0.55 + (r - 0.55) * 0.36) / r
	return Vector3(p.x * k, p.y, p.z * k)

## The clan's footmen: the hooded one, and one under a straw hat.
func _fig_ink_pawn(b: Dictionary, i: int) -> void:
	_parts("Rogue_Hooded", ["ArmLeft", "ArmRight", "Body", "Head", "Mask", "LegLeft", "LegRight"], b)
	_gear("dagger", "handslot.r", b)
	if i == 1:                                      # the second one: a bomb in his hand, a red cloth round the hood
		_gear("smokebomb", "handslot.l", b)
		_hoop(0.56, 1.92, 0.03, CORD, b["head"], {"tall": 2.0, "seg": 16, "at": _x(Vector3(0, 0, -0.02))})
	_hoop(0.375, 0.60, 0.04, CORD, b["hips"], {"seg": 14, "deep": 0.92, "tall": 1.3})

func _fig_ink_queen(b: Dictionary) -> void:
	_parts("Rogue", ["ArmLeft", "ArmRight", "Body", "Cape", "LegLeft", "LegRight"], b)
	_part("Rogue", "Head", b, _skin_to(Color(1.0, 0.86, 0.76), Color(0.12, 0.10, 0.13)))
	_dress(b, TEAM, 0.56, CORD, CORD)
	_hoop(0.34, 0.74, 0.09, CORD, b["spine"], {"seg": 16, "deep": 0.95, "tall": 1.2})
	_crown_queen(b["head"], 1.08)
	_gear("dagger", "handslot.r", b)
	_gear("dagger", "handslot.l", b)
