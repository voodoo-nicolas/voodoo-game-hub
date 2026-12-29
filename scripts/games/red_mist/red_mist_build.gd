extends RefCounted

## Red Mist: every building and machine of the six places, made in code from red_mist_mesh.gd's shapes.
## make(m, s, loc, side) puts structure `s` of the engine's LAYOUT into the Maker `m`. Own space: x right, y up, z towards
## the hide; the front stands at z = 0 and the rest goes back from there, because the rules test a shot against the
## picture's rectangle (w wide, h high) at the range of the front.
## `side` = how far the line of sight already comes from the side (radians): houses are turned a little more the same
## way, so a side wall shows, and made narrower so that what is seen is still w wide.

const M = preload("res://scripts/games/red_mist/red_mist_mesh.gd")
const STEEL := Color("8d949c")
const RUST := Color("9a5a3c")
const DARK := Color("2a2d31")
const WOOD := Color("c8b49a")
const OLD := Color("9b8b78")
const CARGO := [Color("a63a2e"), Color("2f5d8c"), Color("c98a2b"), Color("3f7a55"), Color("8a8f94"), Color("7a3f63"), Color("d0d2cc"), Color("245a63")]

## The look of a house in each place: [wall surface, tint, roof surface, tint, frame colour, shutters]
const HOUSE := {
	"alpine": [M.LOGS, Color("a98563"), M.SLATE, Color("b9bcc4"), Color("e9e0cf"), Color("5f7f4e")],
	"desert": [M.PLASTER, Color("e6cfa6"), M.PLASTER, Color("d8bf94"), Color("6b4a30"), Color("3f7f8c")],
	"harbour": [M.CORRU, Color("6d8a99"), M.CORRU, Color("8a5247"), Color("e8e8e2"), null],
	"canyon": [M.DECK, Color("c39a74"), M.CORRU, Color("a5694a"), Color("d8c8ac"), null],
	"jungle": [M.DECK, Color("a98a66"), M.THATCH, Color("c9b07a"), Color("6d5436"), null],
	"city": [M.BRICK, Color("d8c8c0"), M.SLATE, Color("ffffff"), Color("d8d8d0"), null],
}

static func make(m: M, s: Dictionary, loc: String, side: float = 0.0) -> void:
	var w := float(s.get("w", 4.0))
	var h := float(s.get("h", 4.0))
	m.rng.seed = hash("%s%s%s" % [s.t, s.x, s.d])
	match str(s.t):
		"cabin": _house(m, w, h, 7.0, loc, side, true)
		"hut": _house(m, w, h, 5.0, loc, side, false)
		"barn": _barn(m, w, h, loc, side)
		"chapel": _chapel(m, w, h, side)
		"tent": _tent(m, w, h, loc, side)
		"tower": _tower(m, w, h, loc)
		"sandbags": m.sacks(Vector3(0, 0, 0), w, h, {"alpine": Color("d8cfb8"), "jungle": Color("a9b08a"), "desert": Color("fff0cc")}.get(loc, Color("e8dcc0")))
		"wall": _wall(m, w, h, loc)
		"ruin": _ruin(m, w, h)
		"truck": _truck(m, w, h, {"alpine": Color("5d6b58"), "desert": Color("b09a6c"), "harbour": Color("3f6a94"), "city": Color("b8bcc0")}.get(loc, Color("6a7050")), loc in ["harbour", "city"])
		"jeep": _jeep(m, w, {"desert": Color("b8a272"), "canyon": Color("9c7a52")}.get(loc, Color("5c6648")))
		"mast": _mast(m, h)
		"tank": _tank(m, w, h, Color("e4e2da") if loc == "desert" else Color("b8795a"))
		"pipes": _pipes(m, w)
		"flare": _flare(m, h)
		"containers": _containers(m, w, h, side)
		"crane": _crane(m, w, h)
		"ship": _ship(m, w, h)
		"lighthouse": _lighthouse(m, w, h)
		"station": _station(m, w, h, side)
		"watertower": _watertower(m, w, h)
		"railcar": _railcar(m, w, h)
		"trestle": _trestle(m, w, h)
		"stilt": _stilt(m, w, h, side)
		"temple": _temple(m, w, h)
		"block": _block(m, w, h, loc, s)
		"billboard": _billboard(m, w, h, s)
		"watertank": _watertank(m, w, h)
		"bunker": _bunker(m, w, h)
		"pylon": _pylon(m, h)
		"fort": _fort(m, w, h)
		"pumpjack": pass               # it moves: red_mist_world.gd builds it from pump() below
		"wreck": _wreck(m, w, h)
		"warehouse": _warehouse(m, w, h, side)
		"mine": _mine(m, w, h)
		"light": _floodlight(m, h)
		"gate": _gate(m, w, h)
		"falls": _falls(m, w, h)
		"statue": _statue(m, w, h)
		"scaffold": _scaffold(m, w, h)

## Turned so that a side wall shows: returns how wide to build it; m.xf is set to the turned space of its front.
static func _turn(m: M, w: float, deep: float, side: float, by: float = 0.24) -> float:
	var a := (signf(side) if absf(side) > 0.01 else (1.0 if m.rng.randf() > 0.5 else -1.0)) * by
	var see := absf(side) + by
	var ww: float = maxf((w - deep * sin(see)) / cos(see), w * 0.45)
	# the side wall shows on the side away from the turn: move the house so that the picture's rectangle stays put
	var shift := signf(a) * (w - ww) * 0.5
	m.xf = m.xf * M.at(shift, 0, 0, a)
	return ww

static func _house(m: M, w: float, h: float, deep: float, loc: String, side: float, big: bool) -> void:
	var st: Array = HOUSE[loc]
	var was: Transform3D = m.xf
	var ww := _turn(m, w, deep, side)
	var flat_: bool = loc == "desert"
	var wall_h := h * (1.0 if flat_ else (0.60 if big else 0.68))
	m.box(Vector3(0, -1.2, -deep * 0.5), Vector3(ww + 0.3, 1.5, deep + 0.3), M.RUBBLE, Color("b5b0a8"))
	m.box(Vector3(0, 0.3, -deep * 0.5), Vector3(ww, wall_h - 0.3, deep), st[0], st[1], 0.0, 0.0, -1, null, "bd" if flat_ else "bdu")
	if loc == "alpine":                  # log ends at the corners
		for sx in [-1.0, 1.0]:
			for k in int(wall_h / 0.32):
				m.rod(Vector3(sx * ww * 0.5, 0.45 + k * 0.32, 0.0), Vector3(sx * ww * 0.5, 0.45 + k * 0.32, 0.32), 0.13, M.LOGS, st[1].darkened(0.1), 0.0, 6)
	if flat_:
		for sx in [-1.0, 1.0]:
			m.box(Vector3(sx * (ww * 0.5 - 0.15), wall_h, -deep * 0.5), Vector3(0.3, 0.45, deep), st[0], st[1])
		m.box(Vector3(0, wall_h, -0.15), Vector3(ww, 0.45, 0.3), st[0], st[1])
		for k in 6:                      # beam ends
			m.rod(Vector3(lerpf(-ww * 0.42, ww * 0.42, k / 5.0), wall_h - 0.35, 0), Vector3(lerpf(-ww * 0.42, ww * 0.42, k / 5.0), wall_h - 0.35, 0.4), 0.09, M.DECK, OLD, 0.0, 5)
		var cloth: Color = [Color("b5533c"), Color("3f7f8c"), Color("c9a44a")][m.rng.randi() % 3]
		m.quad(Vector3(-ww * 0.45, 2.1, 1.7), Vector3(ww * 0.05, 2.1, 1.7), Vector3(ww * 0.05, 2.6, 0.02), Vector3(-ww * 0.45, 2.6, 0.02), M.CLOTH, cloth, 0.0, Vector2(1, 1))
		for x in [-ww * 0.44, ww * 0.04]:
			m.rod(Vector3(x, 0, 1.65), Vector3(x, 2.1, 1.65), 0.04, M.DECK, OLD, 0.0, 4)
	else:
		m.gable(wall_h, ww, deep, h - wall_h, 0.65 if loc != "harbour" else 0.3, st[2], st[3], st[0], st[1])
	var win_h := 1.05
	var y := 1.25
	var n := 3 if big else 2
	var dx: float = -ww * 0.22 if m.rng.randf() > 0.5 else ww * 0.22
	m.door(Vector3(dx, 0.3, 0), 1.05, 2.05, st[1].darkened(0.25), st[4])
	m.box(Vector3(dx, -0.2, 0.5), Vector3(1.5, 0.45, 0.9), M.DECK, OLD)
	for k in n:
		var x := lerpf(-ww * 0.36, ww * 0.36, float(k) / maxf(n - 1, 1))
		if absf(x - dx) < 1.25:
			continue
		m.window(Vector3(x, y, 0), 0.95, win_h, st[4], m.rng.randf() < 0.7, st[5])
	if wall_h > 2.6:
		m.lamp(Vector3(dx, 2.75, 0.35), Color("ffc878"), 0.16)
	if big and not flat_:                # a chimney, a stack of firewood, a bench
		var cx := -signf(dx) * ww * 0.24
		m.box(Vector3(cx, wall_h, -deep * 0.62), Vector3(0.9, h - wall_h + 0.75, 0.9), M.RUBBLE, Color("c8c2ba"), 0.0, 0.0, -1, null, "d")
		m.box(Vector3(cx, h + 0.75, -deep * 0.62), Vector3(1.1, 0.14, 1.1), M.CONCRETE, Color("a8a49c"), 0.0, 0.0, -1, null, "")
		m.lamp(Vector3(cx, h + 0.95, -deep * 0.62), Color.WHITE, 1.0, "smoke")
		for r in 4:
			for k in 7:
				m.rod(Vector3(-signf(dx) * ww * 0.36 + (k - 3) * 0.22, 0.2 + r * 0.21, 0.08), Vector3(-signf(dx) * ww * 0.36 + (k - 3) * 0.22, 0.2 + r * 0.21, 0.55), 0.105, M.LOGS, Color("d8b48a"), 0.0, 6)
	elif not flat_:
		m.box(Vector3(-dx * 1.25, 0, 0.55), Vector3(0.85, 0.85, 0.85), M.DECK, WOOD, 0.0, 0.3)
		m.cyl(Vector3(-dx * 1.25 + 1.0, 0, 0.5), 0.3, 0.3, 0.9, M.IRON, Color("5f7f9a"), 1.0)
	m.xf = was

static func _barn(m: M, w: float, h: float, loc: String, side: float) -> void:
	var was: Transform3D = m.xf
	var deep := 12.0
	var ww := _turn(m, w, deep, side, 0.30)
	var col := Color("9a4a3a") if loc == "alpine" else Color("b89a70")
	m.box(Vector3(0, -1.0, -deep * 0.5), Vector3(ww + 0.3, 1.5, deep + 0.3), M.RUBBLE, Color("b5b0a8"))
	m.box(Vector3(0, 0.5, -deep * 0.5), Vector3(ww, h * 0.55 - 0.5, deep), M.DECK, col, 0.0, 0.0, -1, null, "bdu")
	m.gable(h * 0.55, ww, deep, h * 0.45, 0.7, M.SLATE, Color("b9bcc4"), M.DECK, col, false)
	m.door(Vector3(0, 0.2, 0), 3.2, 3.3, Color("7a5a40"), Color("e6ddcc"))
	for sx in [-1.0, 1.0]:
		m.beam(Vector3(sx * 0.1, 0.3, 0.1), Vector3(sx * 1.5, 3.4, 0.1), 0.14, M.PAINTWOOD, Color("e6ddcc"))
		m.window(Vector3(sx * ww * 0.36, 1.6, 0), 0.9, 0.9, Color("e6ddcc"), m.rng.randf() < 0.5)
	m.window(Vector3(0, h * 0.62, 0), 1.1, 1.1, Color("e6ddcc"), true)
	m.lamp(Vector3(0, 3.9, 0.4), Color("ffc878"), 0.18)
	m.xf = was

static func _chapel(m: M, w: float, h: float, side: float) -> void:
	var was: Transform3D = m.xf
	var deep := 14.0
	var ww := _turn(m, w, deep, side, 0.26)
	var white := Color("fbf6ea")
	m.box(Vector3(0, -1.2, -deep * 0.5 - 2.0), Vector3(ww + 0.4, 1.7, deep + 0.4), M.RUBBLE, Color("c0bab0"))
	m.box(Vector3(0, 0.5, -deep * 0.5 - 2.0), Vector3(ww, 4.6, deep), M.PLASTER, white, 0.0, 0.0, -1, null, "bdu")
	m.xf = m.xf * M.at(0, 0, -2.0)
	m.gable(5.1, ww, deep, 4.6, 0.4, M.SLATE, Color("a8b0bc"), M.PLASTER, white, false)
	m.xf = m.xf * M.at(0, 0, 2.0)
	var t := 3.4                         # the belfry stands before the nave: its platform is where a guard can stand
	m.box(Vector3(0, -1.2, -t * 0.5), Vector3(t, 10.4, t), M.PLASTER, white, 0.0, 0.0, -1, null, "bd")
	for x in [-1.0, 1.0]:
		for z in [-0.15, -t + 0.15]:
			m.box(Vector3(x * (t * 0.5 - 0.25), 9.2, z - 0.1), Vector3(0.5, 2.6, 0.5), M.PLASTER, white)
	m.box(Vector3(0, 9.2, -0.12), Vector3(t, 0.72, 0.24), M.PLASTER, white)
	m.box(Vector3(0, 11.8, -t * 0.5), Vector3(t + 0.5, 0.3, t + 0.5), M.PAINTWOOD, Color("8a7a66"), 0.0, 0.0, -1, null, "b")
	m.cyl(Vector3(0, 12.1, -t * 0.5), (t + 0.4) * 0.66, 0.05, h - 13.3, M.SLATE, Color("a8b0bc"), 0.0, 4, false)
	m.rod(Vector3(0, h - 1.4, -t * 0.5), Vector3(0, h, -t * 0.5), 0.06, M.IRON, Color("caa64a"), 1.0, 4)
	m.rod(Vector3(-0.4, h - 0.45, -t * 0.5), Vector3(0.4, h - 0.45, -t * 0.5), 0.06, M.IRON, Color("caa64a"), 1.0, 4)
	m.cyl(Vector3(0, 10.4, -t * 0.5 - 0.5), 0.55, 0.28, 0.8, M.METAL, Color("a8843a"), 1.0, 10)
	m.door(Vector3(0, 0.1, 0), 1.3, 2.5, Color("6b4a34"), Color("b8aa94"))
	m.window(Vector3(0, 5.4, 0), 0.7, 1.5, Color("b8aa94"), true)
	for sx in [-1.0, 1.0]:
		m.window(Vector3(sx * ww * 0.36, 1.9, -2.0), 0.7, 1.7, Color("b8aa94"), true)
	m.xf = was

static func _tent(m: M, w: float, h: float, loc: String, side: float) -> void:
	var was: Transform3D = m.xf
	var deep := 5.0
	var ww := _turn(m, w, deep, side, 0.3)
	var col: Color = {"alpine": Color("9aa58c"), "desert": Color("d9c190"), "canyon": Color("c9a878"), "jungle": Color("7d8a5c")}.get(loc, Color("a0a58c"))
	var e := 1.35
	m.box(Vector3(0, 0, -deep * 0.5), Vector3(ww, e, deep), M.CLOTH, col, 0.0, 0.0, -1, null, "bdu")
	var parts := 5                       # the roof sags between its poles
	for k in parts:
		var x0 := lerpf(-ww * 0.5, ww * 0.5, float(k) / parts)
		var x1 := lerpf(-ww * 0.5, ww * 0.5, float(k + 1) / parts)
		var s0: float = h - 0.16 * sin(PI * float(k) / parts)
		var s1: float = h - 0.16 * sin(PI * float(k + 1) / parts)
		m.quad(Vector3(x0, e - 0.1, 0.25), Vector3(x1, e - 0.1, 0.25), Vector3(x1, s1, -deep * 0.5), Vector3(x0, s0, -deep * 0.5), M.CLOTH, col.lightened(0.04), 0.0, Vector2(1, 1))
		m.quad(Vector3(x1, e - 0.1, -deep - 0.25), Vector3(x0, e - 0.1, -deep - 0.25), Vector3(x0, s0, -deep * 0.5), Vector3(x1, s1, -deep * 0.5), M.CLOTH, col, 0.0, Vector2(1, 1))
	for sx in [-1.0, 1.0]:
		var x: float = sx * ww * 0.5
		if sx > 0:
			m.tri(Vector3(x, e, 0), Vector3(x, e, -deep), Vector3(x, h, -deep * 0.5), M.CLOTH, col.darkened(0.06))
		else:
			m.tri(Vector3(x, e, -deep), Vector3(x, e, 0), Vector3(x, h, -deep * 0.5), M.CLOTH, col.darkened(0.06))
	m.quad(Vector3(-0.6, 0, 0.03), Vector3(0.6, 0, 0.03), Vector3(0.45, e, 0.03), Vector3(-0.45, e, 0.03), M.PLAIN, Color("1b1a16"), 0.0, Vector2(0.4, 0.6))
	for k in 5:
		var x := lerpf(-ww * 0.5, ww * 0.5, k / 4.0)
		m.rod(Vector3(x, e, 0.2), Vector3(x, 0, 1.6), 0.02, M.PLAIN, Color("cfc8b0"), 0.0, 3)
	m.box(Vector3(ww * 0.3, 0, 0.9), Vector3(0.9, 0.55, 0.6), M.DECK, Color("7f8a5e"), 0.0, 0.25)
	m.box(Vector3(ww * 0.3 + 0.1, 0.55, 0.9), Vector3(0.8, 0.45, 0.55), M.DECK, Color("8a9468"), 0.0, -0.1)
	m.lamp(Vector3(0.9, e + 0.1, 0.4), Color("ffc070"), 0.14)
	m.xf = was

static func _tower(m: M, w: float, h: float, loc: String) -> void:
	var steel: bool = loc == "canyon"
	var layer: int = M.METAL if steel else M.DECK
	var kind := 1.0 if steel else 0.0
	var col := RUST.lightened(0.15) if steel else Color("a88c6c")
	var a := w * 0.5
	var b := w * 0.42
	var c := [Vector3(-1, 0, 1), Vector3(1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, -1)]
	for q in c:
		m.beam(q * a + Vector3(0, -1.0, 0), q * b + Vector3(0, h, 0), 0.26, layer, col, kind)
		m.box(q * a + Vector3(0, -0.8, 0), Vector3(0.7, 1.0, 0.7), M.CONCRETE, Color("b8b4ac"))
	var steps := maxi(int(h / 2.6), 2)
	for k in 4:
		m.lattice(c[k] * a, c[(k + 1) % 4] * a, c[k] * b + Vector3(0, h, 0), c[(k + 1) % 4] * b + Vector3(0, h, 0), steps, 0.07, layer, col.darkened(0.1), kind)
	var p := w * 0.5 + 0.35
	m.box(Vector3(0, h - 0.22, 0), Vector3(p * 2, 0.22, p * 2), M.DECK, OLD, 0.0, 0.0, -1, null, "")
	for k in 4:                          # boards round the platform: 0.63 m, what hides a guard's legs
		var e: Vector3 = c[k] * p
		var f: Vector3 = c[(k + 1) % 4] * p
		var mid := (e + f) * 0.5
		m.box(Vector3(mid.x, h, mid.z), Vector3(p * 2.0 if k % 2 == 0 else 0.08, 0.62, 0.08 if k % 2 == 0 else p * 2.0), M.DECK if not steel else M.CORRU, col.lightened(0.06), 0.0, 0.0, -1, null, "d")
		m.beam(e + Vector3(0, h, 0), e + Vector3(0, h + 2.55, 0), 0.15, layer, col, kind)
		m.rod(e + Vector3(0, h + 1.02, 0), f + Vector3(0, h + 1.02, 0), 0.045, layer, col, kind, 4)
	m.cyl(Vector3(0, h + 2.5, 0), (p + 0.35) * 1.414, 0.12, 1.0, M.CORRU if steel or loc == "alpine" else M.THATCH, Color("8a8f94") if loc == "alpine" else (RUST if steel else Color("c9b48a")), 0.0, 4, false)
	for k in int(h / 0.4):               # the ladder
		m.rod(Vector3(-0.25, 0.3 + k * 0.4, a + 0.25), Vector3(0.25, 0.3 + k * 0.4, a + 0.25), 0.03, layer, col, kind, 3)
	for x in [-0.27, 0.27]:
		m.rod(Vector3(x, 0, a + 0.25), Vector3(x, h, b + 0.4), 0.045, layer, col, kind, 4)
	m.lamp(Vector3(p * 0.7, h + 2.2, p), Color("fff0c0"), 0.24, "spot")

static func _wall(m: M, w: float, h: float, loc: String) -> void:
	var layer: int = {"desert": M.PLASTER, "canyon": M.RUBBLE}.get(loc, M.CONCRETE)
	if loc == "city":
		for k in 4:                      # road barriers, end to end
			var x := (k - 1.5) * w / 4.0
			var ww := w / 4.0 - 0.08
			m.quad(Vector3(x - ww * 0.5, 0, 0.35), Vector3(x + ww * 0.5, 0, 0.35), Vector3(x + ww * 0.5, 0.35, 0.16), Vector3(x - ww * 0.5, 0.35, 0.16), M.CONCRETE, Color("d8d6d0"))
			m.quad(Vector3(x - ww * 0.5, 0.35, 0.16), Vector3(x + ww * 0.5, 0.35, 0.16), Vector3(x + ww * 0.5, h, 0.1), Vector3(x - ww * 0.5, h, 0.1), M.CONCRETE, Color("d8d6d0"))
			m.box(Vector3(x, 0.0, 0), Vector3(ww, h, 0.2), M.CONCRETE, Color("d8d6d0"), 0.0, 0.0, -1, null, "d")
			m.quad(Vector3(x - ww * 0.4, h * 0.55, 0.16), Vector3(x + ww * 0.4, h * 0.55, 0.16), Vector3(x + ww * 0.4, h * 0.72, 0.14), Vector3(x - ww * 0.4, h * 0.72, 0.14), M.PAINTWOOD, Color("d8492e") if k % 2 == 0 else Color("f0f0ec"))
		return
	var n := 7
	for k in n:                          # worn down unevenly
		m.box(Vector3((k - (n - 1) * 0.5) * w / n, -0.6, -0.2), Vector3(w / n + 0.02, h + 0.6 - m.rng.randf_range(0.0, 0.22) * (1.0 if k % 2 == 0 else 0.3), 0.5), layer, Color("e8dcc4"))

static func _ruin(m: M, w: float, h: float) -> void:
	var x := -w * 0.5
	while x < w * 0.5 - 0.3:
		var bw: float = minf(m.rng.randf_range(0.9, 1.8), w * 0.5 - x)
		var rows := 3 if m.rng.randf() > 0.25 else 2
		for r in rows:
			m.box(Vector3(x + bw * 0.5, -0.3 + r * (h + 0.3) / 3.0, -0.45 + m.rng.randf_range(-0.06, 0.06)), Vector3(bw - 0.05, (h + 0.3) / 3.0 - 0.02, 0.95), M.ASHLAR, Color("c8cdb8").darkened(m.rng.randf() * 0.15), 0.0, m.rng.randf_range(-0.05, 0.05))
		x += bw
	for k in 5:
		m.box(Vector3(m.rng.randf_range(-w, w) * 0.55, -0.15, m.rng.randf_range(0.6, 2.0)), Vector3(0.8, 0.5, 0.6), M.ASHLAR, Color("b8c0a8"), 0.0, m.rng.randf() * 3.0)
	for sx in [-1.0, 1.0]:               # a broken column at either end
		m.cyl(Vector3(sx * w * 0.44, 0, -2.2), 0.42, 0.38, m.rng.randf_range(1.6, 3.4), M.ASHLAR, Color("d0d4c4"), 0.0, 9)

static func _wheel(m: M, p: Vector3, r: float, t: float) -> void:
	var was: Transform3D = m.xf
	m.xf = m.xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), p)
	m.cyl(Vector3(0, -t * 0.5, 0), r, r, t, M.CLOTH, Color("24252a"), 0.0, 12)
	m.cyl(Vector3(0, t * 0.5, 0), r * 0.55, r * 0.5, 0.03, M.METAL, Color("6a6d70"), 1.0, 8)
	m.xf = was

## A lorry seen from its side, nose to the right; z = 0 is its near side. `fwd`: the cab over the engine, right at the front (the convoy's trucks: the rules put the driver there).
static func _truck(m: M, w: float, h: float, col: Color, civil: bool, fwd: bool = false) -> void:
	var deep := 2.5
	var z := -deep * 0.5
	m.box(Vector3(0, 0.62, z), Vector3(w * 0.98, 0.26, deep * 0.72), M.METAL, DARK, 1.0)
	var cab := w * 0.27
	var cx := w * 0.5 - cab * 0.5 - (0.0 if civil or fwd else 0.75)
	m.box(Vector3(cx, 0.85, z), Vector3(cab, h - 1.35, deep * 0.94), M.METAL, col, 1.0)
	m.box(Vector3(cx - 0.05, h - 0.62, z), Vector3(cab * 0.92, 0.32, deep * 0.9), M.METAL, col.lightened(0.05), 1.0)
	if not civil and not fwd:
		m.box(Vector3(w * 0.5 - 0.45, 0.8, z), Vector3(0.9, 0.95, deep * 0.84), M.METAL, col, 1.0)
	m.quad(Vector3(cx - cab * 0.28, 1.6, 0.02 - deep * 0.03), Vector3(cx + cab * 0.36, 1.6, 0.02 - deep * 0.03), Vector3(cx + cab * 0.28, h - 0.6, 0.02 - deep * 0.03), Vector3(cx - cab * 0.28, h - 0.6, 0.02 - deep * 0.03), M.PLAIN, Color("16202a"), 4.0, Vector2(1, 1))
	var bw := w * 0.66
	var bx := -w * 0.5 + bw * 0.5
	if civil:
		m.box(Vector3(bx, 0.9, z), Vector3(bw, h - 0.9, deep), M.CORRU, Color("e8e8e4"))
		m.quad(Vector3(bx - bw * 0.4, 1.5, 0.02), Vector3(bx + bw * 0.4, 1.5, 0.02), Vector3(bx + bw * 0.4, 1.85, 0.02), Vector3(bx - bw * 0.4, 1.85, 0.02), M.PAINTWOOD, col)
	else:
		m.box(Vector3(bx, 0.9, z), Vector3(bw, 0.62, deep), M.DECK, col.darkened(0.1))
		var seg := 6                     # a canvas cover over hoops
		for k in seg:
			var a0 := PI * k / seg
			var a1 := PI * (k + 1) / seg
			var p0 := Vector3(0, 1.5 + (h - 1.5) * pow(sin(a0), 0.55), z + cos(a0) * deep * 0.5)
			var p1 := Vector3(0, 1.5 + (h - 1.5) * pow(sin(a1), 0.55), z + cos(a1) * deep * 0.5)
			m.quad(Vector3(bx - bw * 0.5, p0.y, p0.z), Vector3(bx + bw * 0.5, p0.y, p0.z), Vector3(bx + bw * 0.5, p1.y, p1.z), Vector3(bx - bw * 0.5, p1.y, p1.z), M.CLOTH, col.lightened(0.12), 0.0, Vector2(1, 1))
		for k in 4:
			m.box(Vector3(bx - bw * 0.5 + bw * (k + 0.5) / 4.0, 1.5, -0.02), Vector3(0.07, h - 1.75, 0.08), M.CLOTH, col.darkened(0.12))
	for x in [w * 0.5 - 0.9, -w * 0.5 + 0.8, -w * 0.5 + 1.95]:
		for zz in [-0.16, -deep + 0.16]:
			_wheel(m, Vector3(x, 0.5, zz), 0.5, 0.34)
		m.box(Vector3(x, 1.02, -0.18), Vector3(1.2, 0.08, 0.45), M.METAL, col.darkened(0.2), 1.0)
	m.box(Vector3(w * 0.5 - 0.02, 0.62, z), Vector3(0.12, 0.3, deep), M.METAL, DARK, 1.0)
	m.box(Vector3(w * 0.5 + 0.02, 1.05, -0.3), Vector3(0.06, 0.22, 0.26), M.PLAIN, Color("fff2c8"), 2.0)

static func _jeep(m: M, w: float, col: Color) -> void:
	var deep := 1.9
	var z := -deep * 0.5
	m.box(Vector3(0, 0.5, z), Vector3(w * 0.96, 0.55, deep * 0.9), M.METAL, col, 1.0)
	m.box(Vector3(w * 0.30, 1.0, z), Vector3(w * 0.32, 0.2, deep * 0.8), M.METAL, col.lightened(0.05), 1.0)
	m.box(Vector3(-w * 0.18, 1.0, z), Vector3(w * 0.5, 0.42, deep * 0.88), M.METAL, col.darkened(0.05), 1.0, 0.0, M.CLOTH, DARK)
	m.quad(Vector3(w * 0.10, 1.2, 0.0), Vector3(w * 0.15, 1.2, 0.0), Vector3(w * 0.08, 1.86, -0.05), Vector3(w * 0.05, 1.86, -0.05), M.METAL, col, 1.0)
	m.quad(Vector3(w * 0.12, 1.2, -0.05), Vector3(w * 0.12, 1.2, -deep), Vector3(w * 0.06, 1.86, -deep), Vector3(w * 0.06, 1.86, -0.05), M.PLAIN, Color("22303a"), 4.0, Vector2(1, 1))
	for x in [-w * 0.42, -w * 0.12]:
		m.rod(Vector3(x, 1.35, -0.1), Vector3(x, 1.96, -0.15), 0.035, M.METAL, DARK, 1.0, 4)
		m.rod(Vector3(x, 1.96, -0.15), Vector3(x, 1.96, -deep + 0.15), 0.035, M.METAL, DARK, 1.0, 4)
	m.rod(Vector3(-w * 0.42, 1.96, -0.15), Vector3(w * 0.06, 1.88, -0.1), 0.035, M.METAL, DARK, 1.0, 4)
	for x in [w * 0.32, -w * 0.32]:
		for zz in [-0.12, -deep + 0.12]:
			_wheel(m, Vector3(x, 0.42, zz), 0.42, 0.28)
		m.box(Vector3(x, 0.86, -0.12), Vector3(1.05, 0.07, 0.36), M.METAL, col.darkened(0.15), 1.0)
	_wheel(m, Vector3(-w * 0.49, 1.05, z), 0.36, 0.25)
	m.box(Vector3(w * 0.485, 0.75, -0.35), Vector3(0.05, 0.2, 0.2), M.PLAIN, Color("fff2c8"), 2.0)
	m.box(Vector3(-w * 0.2, 1.42, z), Vector3(w * 0.3, 0.34, deep * 0.6), M.CLOTH, Color("a8a07c"))

static func _mast(m: M, h: float) -> void:
	var a := 0.75
	var c := [Vector3(0, 0, a), Vector3(-a * 0.87, 0, -a * 0.5), Vector3(a * 0.87, 0, -a * 0.5)]
	var paint := [Color("d8492e"), Color("eceae4")]
	var n := 6
	for part in n:
		var p := float(part) / n
		var q := float(part + 1) / n
		for k in 3:
			var e: Vector3 = c[k] * lerpf(1.0, 0.35, p) + Vector3(0, h * p, 0)
			var f: Vector3 = c[k] * lerpf(1.0, 0.35, q) + Vector3(0, h * q, 0)
			var e2: Vector3 = c[(k + 1) % 3] * lerpf(1.0, 0.35, p) + Vector3(0, h * p, 0)
			var f2: Vector3 = c[(k + 1) % 3] * lerpf(1.0, 0.35, q) + Vector3(0, h * q, 0)
			m.rod(e, f, 0.08, M.PAINTWOOD, paint[part % 2], 1.0, 5)
			m.lattice(e, e2, f, f2, 3, 0.035, M.PAINTWOOD, paint[part % 2])
	m.box(Vector3(0, -0.4, 0), Vector3(2.4, 0.7, 2.4), M.CONCRETE, Color("c0bcb4"))
	m.box(Vector3(2.2, 0, 0.3), Vector3(1.4, 1.9, 1.1), M.CORRU, Color("8a9488"))
	for k in 3:
		var an := TAU * k / 3.0 + 0.4
		m.rod(Vector3(0, h * 0.82, 0), Vector3(cos(an) * h * 0.4, 0, sin(an) * h * 0.4), 0.025, M.PLAIN, Color("55585c"), 1.0, 3)
	for y in [0.62, 0.72]:
		m.rod(Vector3(-0.9, h * y, 0.2), Vector3(-0.9, h * y + 1.6, 0.2), 0.09, M.PLAIN, Color("e8e8e4"), 0.0, 6)
	m.rod(Vector3(0, h, 0), Vector3(0, h + 1.8, 0), 0.03, M.PLAIN, Color("c8c8c4"), 1.0, 4)
	m.lamp(Vector3(0, h + 0.1, 0), Color("ff3020"), 0.22, "blink")

static func _tank(m: M, w: float, h: float, col: Color) -> void:
	var r := w * 0.5
	var z := -r
	m.cyl(Vector3(0, -0.6, z), r + 0.4, r + 0.4, 0.9, M.CONCRETE, Color("c8c0b0"), 0.0, 30)
	m.cyl(Vector3(0, 0.3, z), r, r, h - 0.3, M.METAL, col, 0.0, 32, true, col.darkened(0.08))
	for y in [0.25, 0.5, 0.75]:
		m.cyl(Vector3(0, h * y, z), r + 0.05, r + 0.05, 0.12, M.METAL, col.darkened(0.12), 0.0, 32, false)
	m.cyl(Vector3(0, h * 0.42, z), r + 0.03, r + 0.03, h * 0.12, M.PAINTWOOD, Color("b8432e"), 0.0, 32, false)
	var n := 16                          # a rail round the top, a stair round the side
	for k in n:
		var a0 := TAU * k / n
		var a1 := TAU * (k + 1) / n
		var p := Vector3(sin(a0) * r, h, z + cos(a0) * r)
		var q := Vector3(sin(a1) * r, h, z + cos(a1) * r)
		m.rod(p, p + Vector3(0, 1.0, 0), 0.035, M.PAINTWOOD, Color("d8b03a"), 1.0, 4)
		m.rod(p + Vector3(0, 1.0, 0), q + Vector3(0, 1.0, 0), 0.035, M.PAINTWOOD, Color("d8b03a"), 1.0, 4)
	var st := 22
	for k in st:
		var a := lerpf(-1.25, 0.95, float(k) / st)
		var p := Vector3(sin(a) * (r + 0.4), h * (k + 0.5) / st, z + cos(a) * (r + 0.4))
		m.box(p, Vector3(0.85, 0.07, 0.75), M.METAL, STEEL, 1.0, a, -1, null, "")
		m.rod(p + Vector3(sin(a), 0, cos(a)) * 0.35, p + Vector3(sin(a), 0, cos(a)) * 0.35 + Vector3(0, 1.0, 0), 0.025, M.PAINTWOOD, Color("d8b03a"), 1.0, 3)
	m.rod(Vector3(-r * 0.5, 0.7, 0.3), Vector3(-r * 0.5, 0.7, 2.2), 0.28, M.METAL, STEEL, 1.0, 9)
	m.rod(Vector3(-r * 0.5, 0.7, 2.2), Vector3(-r * 1.3, 0.7, 2.2), 0.28, M.METAL, STEEL, 1.0, 9)
	m.lamp(Vector3(r * 0.6, h + 1.5, z + r * 0.8), Color("fff0c8"), 0.2, "spot")

static func _pipes(m: M, w: float) -> void:
	var n := int(w / 13.0)
	for k in n + 1:
		var x := -w * 0.5 + w * k / n
		m.box(Vector3(x, -0.8, -0.7), Vector3(0.7, 1.3, 2.3), M.CONCRETE, Color("cfc6b4"))
		for y in [0.0]:
			m.beam(Vector3(x, 0.5, 0.3), Vector3(x, 1.5, 0.3), 0.14, M.METAL, RUST, 1.0)
	for q in [[0.75, 0.0, 0.42, Color("cfcabc")], [0.62, -0.95, 0.3, Color("a8693f")], [1.32, -0.55, 0.22, Color("8f979c")]]:
		m.rod(Vector3(-w * 0.5, q[0], q[1]), Vector3(w * 0.5, q[0], q[1]), q[2], M.METAL, q[3], 1.0, 10)
	for k in n * 2:                      # flanges, valves
		var x := -w * 0.5 + w * (k + 0.5) / (n * 2)
		m.rod(Vector3(x - 0.09, 0.75, 0.0), Vector3(x + 0.09, 0.75, 0.0), 0.55, M.METAL, STEEL, 1.0, 10)
		if k % 5 == 2:
			m.rod(Vector3(x + 0.5, 0.75, 0), Vector3(x + 0.5, 1.75, 0), 0.07, M.METAL, DARK, 1.0, 5)
			m.cyl(Vector3(x + 0.5, 1.72, 0), 0.36, 0.36, 0.06, M.PAINTWOOD, Color("c8382a"), 0.0, 10)

static func _flare(m: M, h: float) -> void:
	m.box(Vector3(0, -0.6, 0), Vector3(3.6, 1.1, 3.6), M.CONCRETE, Color("cfc6b4"))
	m.cyl(Vector3(0, 0.4, 0), 0.5, 0.34, h - 1.6, M.METAL, Color("b8b4aa"), 1.0, 10, false)
	m.cyl(Vector3(0, h - 1.4, 0), 0.34, 0.62, 1.4, M.IRON, Color("5a4a42"), 1.0, 10, false)
	var c := [Vector3(-1.4, 0, 1.4), Vector3(1.4, 0, 1.4), Vector3(1.4, 0, -1.4), Vector3(-1.4, 0, -1.4)]
	for k in 4:
		var e: Vector3 = c[k]
		var f: Vector3 = c[(k + 1) % 4]
		m.rod(e, e * 0.35 + Vector3(0, h * 0.86, 0), 0.09, M.METAL, Color("d8492e"), 1.0, 5)
		m.lattice(e, f, e * 0.35 + Vector3(0, h * 0.86, 0), f * 0.35 + Vector3(0, h * 0.86, 0), 8, 0.045, M.METAL, Color("c8c4ba"))
	m.lamp(Vector3(0, h, 0), Color("ff9a3a"), 1.7, "fire")

static func _container(m: M, p: Vector3, w: float, col: Color, yaw: float = 0.0, open: bool = false) -> void:
	var was: Transform3D = m.xf
	m.xf = m.xf * M.at(p.x, p.y, p.z, yaw)
	m.box(Vector3(0, 0.05, -1.22), Vector3(w - 0.1, 2.5, 2.38), M.CORRU, col, 0.0, 0.0, M.METAL, col.lightened(0.05))
	for x in [-1.0, 1.0]:                # the frame
		m.box(Vector3(x * (w * 0.5 - 0.07), 0, -0.05), Vector3(0.16, 2.6, 0.16), M.METAL, col.darkened(0.12), 1.0)
		m.box(Vector3(x * (w * 0.5 - 0.07), 0, -2.4), Vector3(0.16, 2.6, 0.16), M.METAL, col.darkened(0.12), 1.0)
	for y in [0.0, 2.44]:
		m.box(Vector3(0, y, -0.05), Vector3(w, 0.16, 0.14), M.METAL, col.darkened(0.12), 1.0, 0.0, -1, null, "b")
	if m.rng.randf() < 0.0:              # a shipping line's stripe (invented: no name); it read as a stray white tile
		var a: float = -w * 0.34
		m.quad(Vector3(a, 0.95, 0.03), Vector3(a + w * 0.3, 0.95, 0.03), Vector3(a + w * 0.33, 1.65, 0.03), Vector3(a + w * 0.03, 1.65, 0.03), M.PAINTWOOD, Color("f0eee8") if col.get_luminance() < 0.6 else Color("2f4a63"))
	m.xf = was

static func _containers(m: M, w: float, h: float, _side: float) -> void:
	var rows := maxi(int(round(h / 2.6)), 1)
	var cols := maxi(int(round(w / 6.1)), 1)
	for r in rows:
		var full: bool = r == rows - 1 or m.rng.randf() < 0.55
		if full:
			_container(m, Vector3(0, r * 2.6, 0), w, CARGO[m.rng.randi() % CARGO.size()])
		else:
			for c in cols:
				_container(m, Vector3((c + 0.5) * w / cols - w * 0.5, r * 2.6, 0), w / cols - 0.06, CARGO[m.rng.randi() % CARGO.size()])
	for r in maxi(rows - 1, 1):           # a second row behind, shifted
		_container(m, Vector3(w * 0.12, r * 2.6, -2.9), w * 0.96, CARGO[m.rng.randi() % CARGO.size()])

static func _crane(m: M, w: float, h: float) -> void:
	var col := Color("d8a02c")
	var a := w * 0.5
	var dz := 9.0
	var c := [Vector3(-a, 0, 0), Vector3(a, 0, 0), Vector3(a, 0, -dz), Vector3(-a, 0, -dz)]
	var ph := h * 0.42                   # the portal
	for q in c:
		m.box(q + Vector3(0, 0, 0), Vector3(1.6, 1.0, 1.1), M.METAL, DARK, 1.0)
		m.beam(q + Vector3(0, 0.9, 0), q * Vector3(0.72, 0, 1) + Vector3(0, ph, 0), 0.75, M.METAL, col, 1.0)
	for z in [0.0, -dz]:
		m.box(Vector3(0, ph, z), Vector3(w * 0.8, 1.0, 1.0), M.METAL, col, 1.0, 0.0, -1, null, "")
		m.beam(Vector3(-a * 0.9, ph * 0.35, z), Vector3(a * 0.78, ph * 0.98, z), 0.32, M.METAL, col.darkened(0.1), 1.0)
		m.beam(Vector3(a * 0.9, ph * 0.35, z), Vector3(-a * 0.78, ph * 0.98, z), 0.32, M.METAL, col.darkened(0.1), 1.0)
	for x in [-a * 0.72, a * 0.72]:
		m.box(Vector3(x, ph, -dz * 0.5), Vector3(0.9, 1.0, dz), M.METAL, col, 1.0, 0.0, -1, null, "")
	m.box(Vector3(0, ph + 1.0, -dz * 0.5), Vector3(5.0, 3.2, 6.0), M.CORRU, Color("e8e6de"))      # machine house
	m.box(Vector3(2.9, ph + 1.4, -dz * 0.5 + 2.6), Vector3(1.7, 2.3, 1.9), M.METAL, col, 1.0)
	m.quad(Vector3(2.1, ph + 2.2, -dz * 0.5 + 3.58), Vector3(3.7, ph + 2.2, -dz * 0.5 + 3.58), Vector3(3.7, ph + 3.5, -dz * 0.5 + 3.58), Vector3(2.1, ph + 3.5, -dz * 0.5 + 3.58), M.PLAIN, Color("1c2c38"), 4.0, Vector2(1, 1))
	# the jib leans out to one side, a tie runs back over the A-frame
	var s := 1.0 if m.rng.randf() > 0.5 else -1.0
	var foot := Vector3(s * 1.5, ph + 3.6, -dz * 0.5)
	var tip := Vector3(s * w * 1.35, h, -dz * 0.5 + 2.0)
	var head := Vector3(-s * 1.6, h * 0.86, -dz * 0.5)
	for z in [-0.7, 0.7]:
		m.rod(foot + Vector3(0, 0, z), tip + Vector3(0, 0, z * 0.3), 0.16, M.METAL, col, 1.0, 5)
		m.rod(foot + Vector3(0, 1.3, z * 0.8), tip + Vector3(0, 0.5, z * 0.3), 0.13, M.METAL, col, 1.0, 5)
		m.rod(Vector3(-s * 2.2, ph + 4.2, -dz * 0.5 + z * 1.6), head, 0.16, M.METAL, col, 1.0, 5)
		m.rod(head, tip + Vector3(0, 0.6, 0), 0.045, M.PLAIN, DARK, 1.0, 3)
	m.lattice(foot + Vector3(0, 0, 0.7), foot + Vector3(0, 1.3, 0.56), tip + Vector3(0, 0, 0.2), tip + Vector3(0, 0.5, 0.2), 14, 0.06, M.METAL, col.darkened(0.08))
	m.rod(foot, head, 0.14, M.METAL, col, 1.0, 5)
	m.box(Vector3(-s * 3.4, ph + 1.6, -dz * 0.5), Vector3(2.2, 2.6, 3.4), M.CONCRETE, Color("a8a49a"))
	m.rod(tip, tip + Vector3(0, -h * 0.42, 0), 0.04, M.PLAIN, DARK, 1.0, 3)
	m.box(tip + Vector3(0, -h * 0.42 - 1.0, 0), Vector3(0.7, 1.0, 0.5), M.METAL, col, 1.0)
	m.lamp(tip + Vector3(0, 0.8, 0), Color("ff3020"), 0.3, "blink")
	m.lamp(Vector3(0, ph - 0.3, 0.8), Color("ffe8b8"), 0.34, "spot")

## A coaster along the quay: hull with a flare at the bow (left), cargo, the bridge aft. The deck is 8 m up.
static func _ship(m: M, w: float, h: float) -> void:
	var n := 20
	var hull := Color("7a2f28")
	var top := Color("2d3a48")
	var prev: Array = []
	var deep := 15.0
	for k in n + 1:
		var u := float(k) / n
		var x := lerpf(-w * 0.5, w * 0.5, u)
		var half := deep * 0.5 * (pow(clampf(u / 0.22, 0.0, 1.0), 0.6) if u < 0.22 else (1.0 if u < 0.92 else 1.0 - (u - 0.92) * 2.2))
		var sheer := 8.0 + 2.0 * pow(maxf(1.0 - u / 0.25, 0.0), 1.5)
		var rake := 4.0 * maxf(1.0 - u / 0.2, 0.0)
		prev.append([x, half, sheer, rake])
	for k in n:
		var a: Array = prev[k]
		var b: Array = prev[k + 1]
		for q in [[-3.0, 1.2, hull, 0.75, 0.86], [1.2, 1.7, Color("e8e6de"), 0.86, 0.88], [1.7, 0.0, top, 0.88, 1.0]]:
			var y1a: float = q[1] if q[1] > 0.0 else a[2]
			var y1b: float = q[1] if q[1] > 0.0 else b[2]
			var pa := Vector3(a[0] + a[3] * (1.0 - (q[0] + 3.0) / 13.0), q[0], -deep * 0.5 + a[1] * q[3])
			var pb := Vector3(b[0] + b[3] * (1.0 - (q[0] + 3.0) / 13.0), q[0], -deep * 0.5 + b[1] * q[3])
			var qa := Vector3(a[0] + a[3] * (1.0 - (y1a + 3.0) / 13.0), y1a, -deep * 0.5 + a[1] * q[4])
			var qb := Vector3(b[0] + b[3] * (1.0 - (y1b + 3.0) / 13.0), y1b, -deep * 0.5 + b[1] * q[4])
			m.quad(pa, pb, qb, qa, M.METAL, q[2], 0.0, Vector2(0.9, 1.0))
		m.quad(Vector3(a[0], a[2] - 0.55, -deep * 0.5 + a[1]), Vector3(b[0], b[2] - 0.55, -deep * 0.5 + b[1]), Vector3(b[0], b[2] - 0.55, -deep * 0.5 - b[1]), Vector3(a[0], a[2] - 0.55, -deep * 0.5 - a[1]), M.METAL, Color("7a4a3a"), 0.0, Vector2(0.8, 0.8))
		m.box(Vector3((a[0] + b[0]) * 0.5, minf(a[2], b[2]) - 0.1, -deep * 0.5 + a[1] - 0.1), Vector3(w / n + 0.1, 0.12, 0.3), M.METAL, Color("c8c8c2"))
	for k in 9:                          # portholes, an anchor
		m.cyl(Vector3(w * 0.26 + k * 1.7, 4.6, -0.05), 0.22, 0.22, 0.02, M.PLAIN, Color("ffd890"), 2.0, 8)
	var bx := w * 0.36                   # the bridge
	m.box(Vector3(bx, 7.4, -deep * 0.5), Vector3(13, 3.4, deep * 0.8), M.METAL, Color("eceae2"))
	m.box(Vector3(bx + 1.0, 10.8, -deep * 0.5), Vector3(9.5, 2.8, deep * 0.72), M.METAL, Color("eceae2"))
	m.box(Vector3(bx + 1.0, 13.6, -deep * 0.5), Vector3(8.0, 0.3, deep * 0.85), M.METAL, Color("c8c8c2"))
	for k in 6:
		var x := bx - 3.0 + k * 1.55
		m.quad(Vector3(x, 11.9, -deep * 0.14 + 0.02), Vector3(x + 1.25, 11.9, -deep * 0.14 + 0.02), Vector3(x + 1.25, 13.0, -deep * 0.14 + 0.02), Vector3(x, 13.0, -deep * 0.14 + 0.02), M.PLAIN, Color("ffdfa0"), 2.0, Vector2(1, 1))
	for k in 5:
		m.window(Vector3(bx - 4.8 + k * 2.4, 8.8, -deep * 0.1), 0.9, 0.9, Color("c8c8c2"), m.rng.randf() < 0.6)
	m.cyl(Vector3(bx + 3.5, 13.8, -deep * 0.6), 1.3, 1.1, 4.2, M.METAL, Color("b8432e"), 0.0, 14)
	m.cyl(Vector3(bx + 3.5, 16.4, -deep * 0.6), 1.22, 1.18, 0.9, M.METAL, Color("1f2226"), 0.0, 14, false)
	m.lamp(Vector3(bx + 3.5, 18.2, -deep * 0.6), Color.WHITE, 1.6, "smoke")
	m.rod(Vector3(bx - 1.5, 13.8, -deep * 0.5), Vector3(bx - 1.5, 19.5, -deep * 0.5), 0.13, M.METAL, Color("e8e6de"), 1.0, 5)
	m.lamp(Vector3(bx - 1.5, 19.6, -deep * 0.5), Color("fff4d8"), 0.24, "bulb")
	# cargo: containers along the hold, a gap by the middle where the guards stand
	for q in [[-0.36, 2], [-0.21, 3], [0.17, 1]]:
		for r in q[1]:
			_container(m, Vector3(w * float(q[0]), 7.5 + r * 2.6, -4.6), 11.8, CARGO[m.rng.randi() % CARGO.size()])
			_container(m, Vector3(w * float(q[0]), 7.5 + r * 2.6, -7.4), 11.8, CARGO[m.rng.randi() % CARGO.size()])
	for x in [-w * 0.05, w * 0.06]:
		m.box(Vector3(x, 7.4, -deep * 0.5), Vector3(7.5, 1.0, deep * 0.6), M.METAL, Color("5d6a52"))
	for x in [-w * 0.285, w * 0.115]:    # deck cranes
		m.cyl(Vector3(x, 7.4, -deep * 0.7), 0.7, 0.55, 8.0, M.METAL, Color("e0b23a"), 0.0, 9)
		m.rod(Vector3(x, 15.2, -deep * 0.7), Vector3(x + 9.0, 18.0, -deep * 0.6), 0.22, M.METAL, Color("e0b23a"), 1.0, 5)
	for k in 28:                         # the rail
		var x := lerpf(-w * 0.27, w * 0.46, k / 27.0)
		m.rod(Vector3(x, 8.0, -0.12), Vector3(x, 9.0, -0.12), 0.03, M.METAL, Color("e8e6de"), 1.0, 3)
	for y in [8.55, 9.0]:
		m.rod(Vector3(-w * 0.27, y, -0.12), Vector3(w * 0.46, y, -0.12), 0.03, M.METAL, Color("e8e6de"), 1.0, 3)
	for x in [-w * 0.42, w * 0.44]:      # mooring lines
		m.rod(Vector3(x, 7.6, -0.6), Vector3(x + signf(x) * 9.0, 0.2, 82.0), 0.05, M.PLAIN, Color("c8bfa0"), 0.0, 4)
	m.box(Vector3(-w * 0.44, h * 0.0 + 4.5, -deep * 0.2), Vector3(0.8, 1.2, 0.4), M.IRON, Color("8a8a8a"), 1.0)

static func _lighthouse(m: M, w: float, h: float) -> void:
	var r := w * 0.5
	m.cyl(Vector3(0, -2.0, 0), r * 1.9, r * 1.6, 2.6, M.RUBBLE, Color("c8c4bc"), 0.0, 16)
	for k in 5:
		var u := k / 5.0
		m.cyl(Vector3(0, 0.6 + (h * 0.8 - 0.6) * u, 0), r * lerpf(1.0, 0.68, u), r * lerpf(1.0, 0.68, u + 0.2), (h * 0.8 - 0.6) * 0.2, M.PLASTER, Color("f4f0e6") if k % 2 == 0 else Color("c8382a"), 0.0, 18, false)
	m.cyl(Vector3(0, h * 0.8, 0), r * 1.05, r * 1.1, 0.4, M.METAL, DARK, 1.0, 18)
	for k in 12:
		var a := TAU * k / 12
		m.rod(Vector3(sin(a), 0, cos(a)) * r * 1.02 + Vector3(0, h * 0.8 + 0.4, 0), Vector3(sin(a), 0, cos(a)) * r * 1.02 + Vector3(0, h * 0.8 + 1.5, 0), 0.05, M.METAL, DARK, 1.0, 3)
	m.cyl(Vector3(0, h * 0.8 + 0.4, 0), r * 0.55, r * 0.55, h * 0.1, M.PLAIN, Color("ffe9b0"), 2.0, 12)
	m.cyl(Vector3(0, h * 0.91, 0), r * 0.75, 0.1, h * 0.08, M.METAL, Color("c8382a"), 0.0, 14)
	m.lamp(Vector3(0, h * 0.87, 0), Color("fff2c8"), 1.0, "beam")
	m.box(Vector3(r * 2.6, -0.8, -1.0), Vector3(5.5, 3.6, 4.5), M.PLASTER, Color("f4f0e6"))
	m.xf = m.xf * M.at(r * 2.6, 0, 1.25)
	m.gable(2.8, 5.5, 4.5, 1.7, 0.3, M.ROOFTILE, Color("b85a40"), M.PLASTER, Color("f4f0e6"))
	m.xf = m.xf * M.at(-r * 2.6, 0, -1.25)

static func _station(m: M, w: float, h: float, side: float) -> void:
	var was: Transform3D = m.xf
	var ww := _turn(m, w, 8.0, side, 0.16)
	var col := Color("c98a5a")
	m.box(Vector3(0, -0.8, -1.5), Vector3(ww + 1.5, 1.3, 12.0), M.DECK, OLD)
	m.box(Vector3(0, 0.5, -5.0), Vector3(ww, h * 0.62, 6.5), M.DECK, col, 0.0, 0.0, -1, null, "bdu")
	m.xf = m.xf * M.at(0, 0.5, -1.75)
	m.gable(h * 0.62, ww, 6.5, h * 0.32, 0.4, M.CORRU, RUST.lightened(0.1), M.DECK, col)
	for k in 4:
		var x := lerpf(-ww * 0.38, ww * 0.38, k / 3.0)
		if k == 1:
			m.door(Vector3(x, 0, 0), 1.1, 2.1, Color("4a6a5a"), Color("e8dcc0"))
		else:
			m.window(Vector3(x, 0.95, 0), 1.0, 1.1, Color("e8dcc0"), true)
	m.quad(Vector3(-ww * 0.5, 2.55, 2.6), Vector3(ww * 0.5, 2.55, 2.6), Vector3(ww * 0.5, 2.95, 0.02), Vector3(-ww * 0.5, 2.95, 0.02), M.CORRU, RUST, 0.0, Vector2(1, 1))
	for k in 5:
		m.beam(Vector3(lerpf(-ww * 0.48, ww * 0.48, k / 4.0), 0, 2.5), Vector3(lerpf(-ww * 0.48, ww * 0.48, k / 4.0), 2.6, 2.5), 0.14, M.PAINTWOOD, Color("e8dcc0"))
	m.box(Vector3(0, 3.05, 1.2), Vector3(3.6, 0.6, 0.1), M.PAINTWOOD, Color("2f4a3f"))
	m.box(Vector3(ww * 0.3, 0, 1.2), Vector3(1.8, 0.45, 0.5), M.DECK, WOOD)
	m.lamp(Vector3(-ww * 0.25, 2.35, 2.3), Color("ffc070"), 0.18)
	m.lamp(Vector3(ww * 0.25, 2.35, 2.3), Color("ffc070"), 0.18)
	m.xf = was

static func _watertower(m: M, w: float, h: float) -> void:
	var r := w * 0.5
	var y := h * 0.6
	for k in 4:
		var a := TAU * (k + 0.5) / 4
		var p := Vector3(sin(a), 0, cos(a)) * r
		var a2 := TAU * (k + 1.5) / 4
		var q := Vector3(sin(a2), 0, cos(a2)) * r
		m.beam(p * 1.1 + Vector3(0, -0.6, 0), p * 0.9 + Vector3(0, y, 0), 0.3, M.DECK, OLD)
		m.lattice(p * 1.1, q * 1.1, p * 0.9 + Vector3(0, y, 0), q * 0.9 + Vector3(0, y, 0), 3, 0.08, M.DECK, OLD, 0.0)
	m.cyl(Vector3(0, y - 0.2, 0), r * 1.32, r * 1.32, 0.22, M.DECK, OLD, 0.0, 16)
	m.cyl(Vector3(0, y, 0), r, r * 0.97, h * 0.28, M.DECK, Color("b88a62"), 0.0, 18, false)
	for k in 4:
		m.cyl(Vector3(0, y + h * 0.28 * (k + 0.4) / 4.0, 0), r * 1.015, r * 1.015, 0.07, M.IRON, DARK, 1.0, 18, false)
	m.cyl(Vector3(0, y + h * 0.28, 0), r * 1.12, 0.1, h * 0.12, M.CORRU, RUST, 0.0, 18, false)
	for k in 12:
		var a := TAU * k / 12
		var p := Vector3(sin(a), 0, cos(a)) * r * 1.3 + Vector3(0, y, 0)
		var a2 := TAU * (k + 1) / 12
		var q := Vector3(sin(a2), 0, cos(a2)) * r * 1.3 + Vector3(0, y, 0)
		m.rod(p, p + Vector3(0, 0.95, 0), 0.05, M.DECK, OLD, 0.0, 4)
		m.rod(p + Vector3(0, 0.95, 0), q + Vector3(0, 0.95, 0), 0.045, M.DECK, OLD, 0.0, 4)
	m.rod(Vector3(r * 0.4, y, r * 0.8), Vector3(r * 1.7, y * 0.62, r * 1.2), 0.16, M.METAL, RUST, 1.0, 6)

static func _railcar(m: M, w: float, h: float, kind: int = -1) -> void:
	var k0: int = kind if kind >= 0 else m.rng.randi() % 3
	var col: Color = [Color("8a4632"), Color("4f6a58"), Color("7a6a50")][k0]
	var deep := 2.8
	m.box(Vector3(0, 0.85, -deep * 0.5), Vector3(w, 0.3, deep), M.METAL, DARK, 1.0)
	if k0 == 2:                          # a tank car
		var was: Transform3D = m.xf
		m.xf = m.xf * Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(-w * 0.47, 2.55, -deep * 0.5))
		m.cyl(Vector3.ZERO, 1.4, 1.4, w * 0.94, M.METAL, Color("4a4d52"), 1.0, 18)
		m.xf = was
		m.box(Vector3(0, 3.7, -deep * 0.5), Vector3(w * 0.9, 0.12, 0.8), M.METAL, STEEL, 1.0)
		m.cyl(Vector3(0, 3.6, -deep * 0.5), 0.5, 0.5, 0.4, M.METAL, Color("4a4d52"), 1.0, 10)
	else:
		m.box(Vector3(0, 1.15, -deep * 0.5), Vector3(w * 0.98, h - 1.35, deep), M.DECK if k0 == 0 else M.CORRU, col)
		m.box(Vector3(0, h - 0.2, -deep * 0.5), Vector3(w, 0.2, deep + 0.25), M.METAL, col.darkened(0.2), 1.0)
		m.box(Vector3(0.5, 1.2, 0.06), Vector3(2.6, h - 1.6, 0.1), M.DECK, col.lightened(0.08))
		m.box(Vector3(0.3, h - 0.42, 0.08), Vector3(5.6, 0.1, 0.12), M.METAL, DARK, 1.0)
		for k in 9:
			m.box(Vector3(lerpf(-w * 0.48, w * 0.48, k / 8.0), 1.15, 0.03), Vector3(0.12, h - 1.4, 0.08), M.METAL, col.darkened(0.18), 1.0)
	for sx in [-1.0, 1.0]:
		for q in [-1.0, 1.0]:
			_wheel(m, Vector3(sx * w * 0.36 + q * 0.95, 0.46, -0.25), 0.46, 0.14)
		m.box(Vector3(sx * w * 0.36, 0.35, -0.08), Vector3(2.7, 0.4, 0.12), M.METAL, DARK, 1.0)

static func _loco(m: M) -> void:
	var red := Color("b0402e")
	m.box(Vector3(0, 0.8, -1.4), Vector3(13.0, 0.5, 2.8), M.METAL, DARK, 1.0)
	m.box(Vector3(-1.5, 1.3, -1.4), Vector3(9.0, 2.1, 1.9), M.METAL, red, 1.0)
	m.box(Vector3(4.4, 1.3, -1.4), Vector3(3.0, 2.9, 2.8), M.METAL, red, 1.0)
	m.box(Vector3(4.4, 4.2, -1.4), Vector3(3.4, 0.2, 3.1), M.METAL, Color("e8c45a"), 1.0)
	m.box(Vector3(-1.5, 1.9, -0.42), Vector3(9.0, 0.35, 0.05), M.PAINTWOOD, Color("e8c45a"))
	m.quad(Vector3(3.4, 2.7, 0.03), Vector3(5.4, 2.7, 0.03), Vector3(5.4, 3.7, 0.03), Vector3(3.4, 3.7, 0.03), M.PLAIN, Color("ffd890"), 2.0, Vector2(1, 1))
	for k in 6:
		_wheel(m, Vector3([-5.2, -4.1, -3.0, 2.6, 3.7, 4.8][k], 0.46, -0.25), 0.46, 0.14)
	m.lamp(Vector3(-6.1, 2.6, -1.4), Color("fff2d0"), 0.3, "spot")
	m.lamp(Vector3(-2.5, 3.7, -1.4), Color.WHITE, 1.2, "smoke")

## A timber viaduct across the canyon, its deck h up; people walk along it behind the near beam.
static func _trestle(m: M, w: float, h: float) -> void:
	var n := int(w / 11.0)
	var col := Color("9a7a5c")
	for k in n + 1:
		var x := -w * 0.5 + w * k / n
		m.box(Vector3(x, -1.2, -2.0), Vector3(1.4, 2.0, 10.0), M.RUBBLE, Color("d0b8a0"))
		for q in [[-4.6, -0.5], [-1.2, -1.2], [1.2, -2.8], [4.6, -3.5]]:       # spread at the foot, close at the deck
			m.beam(Vector3(x, 0.6, float(q[0]) - 2.0), Vector3(x, h - 1.1, q[1]), 0.36, M.DECK, col)
		for r in 3:
			var y := h * (0.22 + 0.26 * r)
			var s := lerpf(4.4, 1.7, y / h)
			m.beam(Vector3(x, y, -2.0 - s), Vector3(x, y, -2.0 + s), 0.28, M.DECK, col.darkened(0.08))
		if k < n:
			var x2 := x + w / n
			for r in 3:
				var y0 := h * (0.05 + 0.3 * r)
				var y1 := h * (0.33 + 0.3 * r)
				var z0 := lerpf(2.6, -0.5, y0 / h)
				var z1 := lerpf(2.6, -0.5, y1 / h)
				m.beam(Vector3(x, y0, z0), Vector3(x2, y1, z1), 0.2, M.DECK, col.darkened(0.05))
				m.beam(Vector3(x2, y0, z0), Vector3(x, y1, z1), 0.2, M.DECK, col.darkened(0.05))
				m.beam(Vector3(x, y1, z1), Vector3(x2, y1, z1), 0.24, M.DECK, col)
	for z in [-0.35, -3.6]:
		m.box(Vector3(0, h - 1.1, z), Vector3(w, 0.85, 0.5), M.DECK, col.lightened(0.05), 0.0, 0.0, -1, null, "")
	m.box(Vector3(0, h - 0.25, -2.0), Vector3(w, 0.25, 4.6), M.DECK, OLD, 0.0, 0.0, -1, null, "")
	m.box(Vector3(0, h, 0.2), Vector3(w, 0.5, 0.16), M.DECK, col.lightened(0.08))
	for z in [-2.6, -4.0]:
		m.box(Vector3(0, h, z), Vector3(w, 0.16, 0.08), M.METAL, RUST, 1.0)
	for k in n * 2:
		var x := -w * 0.5 + w * k / (n * 2)
		m.rod(Vector3(x, h, 0.2), Vector3(x, h + 1.05, 0.2), 0.05, M.DECK, col, 0.0, 4)
	m.rod(Vector3(-w * 0.5, h + 1.05, 0.2), Vector3(w * 0.5, h + 1.05, 0.2), 0.045, M.DECK, col, 0.0, 4)
	var was: Transform3D = m.xf          # a train waits at the left end
	m.xf = was * M.at(-w * 0.5 + 44.0, h + 0.1, -1.9)
	_loco(m)
	for k in 2:
		m.xf = was * M.at(-w * 0.5 + 29.5 - k * 15.0, h + 0.1, -1.9)
		_railcar(m, 14.0, 4.0, k * 2)
	m.xf = was

static func _stilt(m: M, w: float, h: float, side: float) -> void:
	var was: Transform3D = m.xf
	var deep := 6.0
	var ww := _turn(m, w, deep, side, 0.2)
	var y := h * 0.45                    # the floor; the roof's ridge is at h + 0.0 where a guard's feet are hidden
	var col := Color("a5845e")
	for x in [-0.46, 0.0, 0.46]:
		for z in [0.9, -deep * 0.5, -deep]:
			m.rod(Vector3(ww * x, -1.0, z), Vector3(ww * x, y, z), 0.15, M.LOGS, col.darkened(0.15), 0.0, 6)
	m.beam(Vector3(-ww * 0.46, 0.4, 0.9), Vector3(0, y - 0.2, 0.9), 0.14, M.DECK, col)
	m.beam(Vector3(ww * 0.46, 0.4, 0.9), Vector3(0, y - 0.2, 0.9), 0.14, M.DECK, col)
	m.box(Vector3(0, y - 0.15, -deep * 0.5 + 0.5), Vector3(ww, 0.2, deep + 1.4), M.DECK, OLD, 0.0, 0.0, -1, null, "")
	m.box(Vector3(0, y, -deep * 0.5), Vector3(ww * 0.84, h * 0.34, deep * 0.9), M.DECK, col, 0.0, 0.0, -1, null, "bdu")
	# the roof is flat-topped with a lookout on it: boards 0.55 m high round the edge
	m.xf = m.xf * M.at(0, 0, -deep * 0.05)
	var e := h * 0.79
	for q in [[1.0, 0.0], [-1.0, -deep * 0.9]]:
		var s: float = q[0]
		m.quad(Vector3(-ww * 0.55 * s, e - 0.45, q[1] + s * 1.0), Vector3(ww * 0.55 * s, e - 0.45, q[1] + s * 1.0), Vector3(ww * 0.34 * s, h, q[1] - s * 1.6), Vector3(-ww * 0.34 * s, h, q[1] - s * 1.6), M.THATCH, Color("d8bf88"), 0.0, Vector2(0.9, 1))
		m.quad(Vector3(ww * 0.55 * s, e - 0.45, q[1] + s * 1.0), Vector3(ww * 0.55 * s, e - 0.45, -deep * 0.9 - q[1] - s * 1.0), Vector3(ww * 0.34 * s, h, -deep * 0.9 - q[1] + s * 1.6), Vector3(ww * 0.34 * s, h, q[1] - s * 1.6), M.THATCH, Color("cfb680"), 0.0, Vector2(0.9, 1))
	m.box(Vector3(0, h - 0.12, -deep * 0.45), Vector3(ww * 0.72, 0.12, 3.2), M.DECK, OLD)
	m.box(Vector3(0, h, -1.35), Vector3(ww * 0.72, 0.5, 0.07), M.DECK, col.lightened(0.05))
	for x in [-1.0, 1.0]:
		m.rod(Vector3(x * ww * 0.36, h - 0.2, -1.35), Vector3(x * ww * 0.36, h + 1.0, -1.35), 0.07, M.LOGS, col, 0.0, 5)
	m.door(Vector3(-ww * 0.18, y, 0.02), 0.9, 1.9, Color("3a2c1e"), col)
	m.window(Vector3(ww * 0.2, y + 0.75, 0.0), 0.9, 0.8, col.darkened(0.2), true)
	for k in 7:                          # the ladder up
		m.rod(Vector3(-ww * 0.18 - 0.3, y * k / 7.0, 2.3 - k * 0.15), Vector3(-ww * 0.18 + 0.3, y * k / 7.0, 2.3 - k * 0.15), 0.04, M.LOGS, col, 0.0, 4)
	m.lamp(Vector3(ww * 0.05, y + 2.0, 0.6), Color("ffb860"), 0.17)
	m.xf = was

## The step pyramid: three terraces of 10 m (guards stand on each), a stair up the middle, a shrine on top.
static func _temple(m: M, w: float, h: float) -> void:
	var col := Color("d4d6c0")
	var top := w * 0.36
	var steps := 9
	for k in steps:
		var y0 := h * k / steps
		var u := float(k) / steps
		var ww := lerpf(w, top, u)
		var z := -u * 24.0
		var bh := h / steps
		m.box(Vector3(0, y0 - (1.5 if k == 0 else 0.0), z - ww * 0.35), Vector3(ww, bh + (1.5 if k == 0 else 0.0), ww * 0.7), M.ASHLAR, col.darkened(0.03 * (k % 3)))
		m.box(Vector3(0, y0 + bh - 0.35, z + 0.12), Vector3(ww + 0.5, 0.35, 0.5), M.ASHLAR, col.lightened(0.05))
		if k % 3 == 1:                   # carved faces along the terrace
			for q in 8:
				var x := lerpf(-ww * 0.46, ww * 0.46, q / 7.0)
				if absf(x) > 5.5:
					m.box(Vector3(x, y0 + 0.5, z + 0.12), Vector3(1.6, 2.0, 0.4), M.ASHLAR, col.darkened(0.18))
					for e in [-0.35, 0.35]:
						m.box(Vector3(x + e, y0 + 1.6, z + 0.34), Vector3(0.3, 0.3, 0.05), M.PLAIN, Color("16160f"))
					m.box(Vector3(x, y0 + 0.8, z + 0.34), Vector3(0.8, 0.22, 0.05), M.PLAIN, Color("16160f"))
	var flights := 44
	for k in flights:
		var u := float(k) / flights
		m.box(Vector3(0, h * u, 1.6 - u * 23.4 - 1.2), Vector3(7.0, h / flights + 0.02, 2.4), M.ASHLAR, col.lightened(0.04 if k % 2 == 0 else -0.02))
	for x in [-3.9, 3.9]:
		for k in 12:
			var u := k / 12.0
			m.box(Vector3(x, h * u, 1.9 - u * 23.4 - 1.2), Vector3(0.9, h / 12.0 + 0.9, 2.6), M.ASHLAR, col.darkened(0.06))
	var z := -26.0                       # the shrine
	m.box(Vector3(0, h, z - 4.0), Vector3(11.0, 5.0, 7.0), M.ASHLAR, col)
	m.box(Vector3(0, h + 5.0, z - 4.0), Vector3(12.0, 0.7, 8.0), M.ASHLAR, col.lightened(0.05))
	m.box(Vector3(0, h + 5.7, z - 4.6), Vector3(8.0, 3.2, 1.6), M.ASHLAR, col.darkened(0.05))
	for x in [-3.1, 0.0, 3.1]:
		m.quad(Vector3(x - 0.85, h, z - 0.46), Vector3(x + 0.85, h, z - 0.46), Vector3(x + 0.7, h + 3.0, z - 0.46), Vector3(x - 0.7, h + 3.0, z - 0.46), M.PLAIN, Color("14130e"))
	for x in [-6.2, 6.2]:
		m.lamp(Vector3(x, 2.2, 2.2), Color("ff9a3a"), 0.5, "fire")
		m.box(Vector3(x, 0, 2.2), Vector3(0.9, 2.0, 0.9), M.ASHLAR, col)

static func _block(m: M, w: float, h: float, loc: String, s: Dictionary) -> void:
	var deep := w * 0.75
	var kinds := [[M.BRICK, Color("e8d8d0")], [M.PANEL, Color("d8d4cc")], [M.PLASTER, Color("d8cbb4")], [M.PANEL, Color("b8c0c8")], [M.BRICK, Color("d8b8a0")], [M.CONCRETE, Color("cfd0cc")]]
	var q: Array = kinds[int(float(s.x) * 0.37 + float(s.d)) % kinds.size()]
	var wall: int = q[0]
	var col: Color = q[1]
	var z := -deep * 0.5
	var g := 4.2                         # the ground floor: shops, a door, a stone course above
	m.box(Vector3(0, 0, z), Vector3(w, g, deep), M.ASHLAR, Color("d8d4cc"), 0.0, 0.0, -1, null, "bdu")
	var bays := maxi(int(w / 5.0), 3)
	for k in bays:
		var x := lerpf(-w * 0.5, w * 0.5, (k + 0.5) / bays)
		var bw := w / bays * 0.74
		if k == bays / 2:
			m.door(Vector3(x, 0.05, 0.02), minf(bw, 2.0), 2.7, Color("4a3a30"), Color("8a8a86"))
			m.lamp(Vector3(x, 3.2, 0.5), Color("ffd89a"), 0.18)
			continue
		var lit := m.rng.randf() < 0.55
		var tone: Color = [Color("ffcf87"), Color("9fd8ff"), Color("ff9ac0"), Color("b8ffc0")][m.rng.randi() % 4]
		m.quad(Vector3(x - bw * 0.5, 0.6, 0.03), Vector3(x + bw * 0.5, 0.6, 0.03), Vector3(x + bw * 0.5, 2.8, 0.03), Vector3(x - bw * 0.5, 2.8, 0.03), M.PLAIN, tone.darkened(0.45) if lit else Color("18222a"), 2.0 if lit else 4.0, Vector2(1, 1))
		m.quad(Vector3(x - bw * 0.54, 2.75, 1.2), Vector3(x + bw * 0.54, 2.75, 1.2), Vector3(x + bw * 0.54, 3.3, 0.04), Vector3(x - bw * 0.54, 3.3, 0.04), M.CLOTH, [Color("a8443a"), Color("3f6a5a"), Color("3a4f78"), Color("c89a4a")][m.rng.randi() % 4], 0.0, Vector2(1, 1))
		if lit and m.rng.randf() < 0.5:
			m.box(Vector3(x, 3.4, 0.1), Vector3(bw * 0.8, 0.45, 0.14), M.PLAIN, tone, 2.0)
	m.box(Vector3(0, g - 0.3, z + 0.12), Vector3(w + 0.5, 0.45, deep + 0.3), M.CONCRETE, Color("c8c4ba"))
	var floors := maxi(int(round((h - g) / 3.1)), 1)
	var fh := (h - g) / floors
	var kind := 5.0 + 8.0 * wall
	var n := maxi(int(round(w / 2.9)), 2)
	var nd := maxi(int(round(deep / 2.9)), 2)
	_windows(m, Vector3(-w * 0.5, g, 0), Vector3(w * 0.5, g, 0), h - g, n, floors, col, kind)
	_windows(m, Vector3(w * 0.5, g, 0), Vector3(w * 0.5, g, -deep), h - g, nd, floors, col, kind)
	_windows(m, Vector3(-w * 0.5, g, -deep), Vector3(-w * 0.5, g, 0), h - g, nd, floors, col, kind)
	for x in [-w * 0.5, w * 0.5]:
		m.box(Vector3(x, g, -0.1), Vector3(0.7, h - g, 0.5), wall, col.darkened(0.08), 0.0, 0.0, -1, null, "bdu")
	for k in range(2, floors, 3):
		m.box(Vector3(0, g + fh * k - 0.12, -0.05), Vector3(w + 0.2, 0.22, 0.4), M.CONCRETE, Color("c8c4ba"), 0.0, 0.0, -1, null, "b")
	if m.rng.randf() < 0.6:              # balconies on one side of the front
		var bx: float = lerpf(-w * 0.5, w * 0.5, 1.5 / n)
		for k in range(1, floors):
			m.box(Vector3(bx, g + fh * k - 0.1, 0.55), Vector3(w / n * 1.7, 0.14, 1.1), M.CONCRETE, Color("b8b4aa"), 0.0, 0.0, -1, null, "")
			m.box(Vector3(bx, g + fh * k, 1.07), Vector3(w / n * 1.7, 0.95, 0.05), M.CORRU if k % 2 == 0 else M.PAINTWOOD, Color("6a7a80"))
	# the roof: a parapet 0.55 m high (what hides a guard's legs), a stair head, vents, a dish
	m.quad(Vector3(-w * 0.5, h, 0), Vector3(w * 0.5, h, 0), Vector3(w * 0.5, h, -deep), Vector3(-w * 0.5, h, -deep), M.ASPHALT, Color("b0b0b0"), 0.0, Vector2(1, 1))
	m.box(Vector3(0, h - 0.4, 0.06), Vector3(w + 0.4, 0.95, 0.35), M.CONCRETE, Color("cfcabf"))
	for x in [-w * 0.5, w * 0.5]:
		m.box(Vector3(x, h - 0.4, z), Vector3(0.35, 0.95, deep), M.CONCRETE, Color("cfcabf"))
	m.box(Vector3(-w * 0.28, h, -deep * 0.55), Vector3(4.2, 3.0, 4.0), wall, col.darkened(0.06))
	m.box(Vector3(w * 0.32, h, -deep * 0.4), Vector3(2.4, 1.5, 2.0), M.CORRU, Color("b8bcc0"))
	m.box(Vector3(w * 0.16, h, -deep * 0.62), Vector3(1.6, 1.2, 1.6), M.CORRU, Color("a8acb0"))
	m.cyl(Vector3(w * 0.05, h, -deep * 0.3), 0.35, 0.35, 1.5, M.METAL, STEEL, 1.0, 8)
	m.rod(Vector3(-w * 0.28, h + 3.0, -deep * 0.5), Vector3(-w * 0.28, h + 7.0, -deep * 0.5), 0.05, M.METAL, STEEL, 1.0, 4)
	for k in 3:
		m.rod(Vector3(-w * 0.28 - 0.9 + k * 0.2, h + 5.2 + k * 0.6, -deep * 0.5), Vector3(-w * 0.28 + 0.9 - k * 0.2, h + 5.2 + k * 0.6, -deep * 0.5), 0.03, M.METAL, STEEL, 1.0, 3)
	if h > 38.0:
		m.lamp(Vector3(-w * 0.28, h + 7.1, -deep * 0.5), Color("ff3020"), 0.3, "blink")
	if m.rng.randf() < 0.7:              # an upright neon sign on the corner (shapes, no words)
		var sx: float = w * 0.5 - 0.6
		var tone: Color = [Color("ff4a7a"), Color("4ad8ff"), Color("ffc24a"), Color("8aff9a")][m.rng.randi() % 4]
		var sh: float = minf(h * 0.35, 11.0)
		m.box(Vector3(sx, g + 1.2, 0.9), Vector3(0.3, sh, 1.6), M.METAL, DARK, 1.0)
		m.box(Vector3(sx, g + 1.4, 1.74), Vector3(0.42, sh - 0.4, 0.06), M.PLAIN, tone, 2.0)
		m.lamp(Vector3(sx, g + 1.2 + sh * 0.5, 2.4), tone, 1.4, "neon")

static func _windows(m: M, a: Vector3, b: Vector3, h: float, cols: int, rows: int, col: Color, kind: float) -> void:
	var i: int = m.v.size()
	m.quad(a, b, b + Vector3(0, h, 0), a + Vector3(0, h, 0), M.PLAIN, col, kind, Vector2(0.85, 1))
	var off := Vector2(int(a.x) + 50 + int(a.z), 200)
	m.uv[i] = off
	m.uv[i + 1] = off + Vector2(cols, 0)
	m.uv[i + 2] = off + Vector2(cols, -rows)
	m.uv[i + 3] = off + Vector2(0, -rows)
	for k in 4:
		m.uv2[i + k] = Vector2(M.WINDOWS, kind)

static func _billboard(m: M, w: float, h: float, s: Dictionary) -> void:
	var z := 0.7
	var y := 0.0
	var on_wall: bool = float(s.get("base", 0.0)) < 20.0 or float(s.get("w", 0.0)) > 13.0
	m.box(Vector3(0, y + 0.3, z), Vector3(w, h - 0.3, 0.3), M.METAL, DARK, 1.0)
	var a := Color("e0503a") if on_wall else Color("2a7fb0")
	m.quad(Vector3(-w * 0.485, y + 0.5, z + 0.17), Vector3(w * 0.485, y + 0.5, z + 0.17), Vector3(w * 0.485, y + h - 0.2, z + 0.17), Vector3(-w * 0.485, y + h - 0.2, z + 0.17), M.PLAIN, a.darkened(0.5), 2.0, Vector2(1, 1))
	for k in 5:                          # a sunrise: rays and a disc
		var an := lerpf(0.3, PI - 0.3, k / 4.0)
		m.quad(Vector3(-0.25, y + 0.5, z + 0.19), Vector3(0.25, y + 0.5, z + 0.19), Vector3(cos(an) * w * 0.4 + 0.5, y + 0.5 + sin(an) * (h - 0.9), z + 0.19), Vector3(cos(an) * w * 0.4 - 0.5, y + 0.5 + sin(an) * (h - 0.9), z + 0.19), M.PLAIN, Color("ffb84a").darkened(0.35), 2.0, Vector2(1, 1))
	m.cyl(Vector3(0, y + 0.52, z + 0.0), 0.01, 0.01, 0.01, M.PLAIN, a, 2.0, 3)
	for k in 4:
		m.beam(Vector3(lerpf(-w * 0.45, w * 0.45, k / 3.0), y - 0.2, 0.0), Vector3(lerpf(-w * 0.45, w * 0.45, k / 3.0), y + h, z), 0.15, M.METAL, DARK, 1.0)
	m.lamp(Vector3(0, y + h * 0.5, z + 1.5), Color("ff8a5a") if on_wall else Color("6ac8ff"), 1.8, "neon")

static func _watertank(m: M, w: float, h: float) -> void:
	var r := w * 0.5
	for k in 4:
		var a := TAU * (k + 0.5) / 4
		var p := Vector3(sin(a), 0, cos(a)) * r * 0.85
		m.beam(p + Vector3(0, 0, -r), p + Vector3(0, h * 0.36, -r), 0.2, M.METAL, DARK, 1.0)
	m.cyl(Vector3(0, h * 0.34, -r), r * 1.05, r * 1.05, 0.15, M.DECK, OLD, 0.0, 14)
	m.cyl(Vector3(0, h * 0.36, -r), r, r * 0.96, h * 0.46, M.DECK, Color("a5805c"), 0.0, 16, false)
	for k in 4:
		m.cyl(Vector3(0, h * (0.40 + 0.11 * k), -r), r * 1.02, r * 1.02, 0.06, M.IRON, DARK, 1.0, 16, false)
	m.cyl(Vector3(0, h * 0.82, -r), r * 1.12, 0.08, h * 0.18, M.CORRU, Color("8a8f94"), 0.0, 16, false)

static func _bunker(m: M, w: float, h: float) -> void:
	var c := Color("c0bfb6")
	m.box(Vector3(0, -1.0, -4.0), Vector3(w, 1.9, 8.0), M.CONCRETE, c)
	m.box(Vector3(0, 0.9, -4.2), Vector3(w * 0.92, 0.55, 7.2), M.PLAIN, Color("0c0d0e"), 0.0, 0.0, -1, null, "bud")
	for x in [-0.46, -0.16, 0.16, 0.46]:
		m.box(Vector3(x * w, 0.85, -0.35), Vector3(0.5, 0.65, 0.7), M.CONCRETE, c)
	m.box(Vector3(0, 1.45, -4.0), Vector3(w + 0.6, h - 1.45, 8.4), M.CONCRETE, c.lightened(0.04), 0.0, 0.0, -1, null, "")
	m.sacks(Vector3(w * 0.28, h, -1.0), 2.4, 0.4, Color("d8cfb8"))

static func _pylon(m: M, h: float) -> void:
	var col := Color("8a98a2")
	for x in [-1.0, 1.0]:
		m.rod(Vector3(x * 1.3, -1.0, 0), Vector3(x * 0.45, h, 0), 0.2, M.METAL, col, 1.0, 6)
	m.lattice(Vector3(-1.3, 0, 0), Vector3(1.3, 0, 0), Vector3(-0.45, h, 0), Vector3(0.45, h, 0), 6, 0.07, M.METAL, col)
	m.box(Vector3(0, h - 0.2, 0), Vector3(5.4, 0.4, 0.5), M.METAL, col.darkened(0.1), 1.0, 0.0, -1, null, "")
	for x in [-2.4, 2.4]:
		for k in 3:
			m.box(Vector3(x, h + 0.2, (k - 1) * 0.5), Vector3(0.12, 0.35, 0.35), M.METAL, DARK, 1.0)
	m.box(Vector3(0, -0.7, 0), Vector3(4.0, 1.0, 1.8), M.CONCRETE, Color("b8b8b4"))

## A mud-brick fort: walls 8 m high with a walk behind the battlements, round towers, a gate.
static func _fort(m: M, w: float, h: float) -> void:
	var c := Color("efd6a8")
	var deep := 24.0
	m.box(Vector3(0, -1.5, -1.0), Vector3(w, h + 1.5, 2.0), M.PLASTER, c)
	for x in [-w * 0.5, w * 0.5]:
		m.box(Vector3(x, -1.5, -deep * 0.5), Vector3(2.0, h + 1.5, deep), M.PLASTER, c)
		m.cyl(Vector3(x, -1.5, -1.0), 3.4, 2.9, h + 3.6, M.PLASTER, c.lightened(0.03), 0.0, 18)
		for k in 12:
			var a := TAU * k / 12
			m.box(Vector3(x + sin(a) * 2.75, h + 2.1, -1.0 + cos(a) * 2.75), Vector3(0.75, 0.9, 0.4), M.PLASTER, c, 0.0, a)
	var n := int(w / 1.5)
	for k in n:                          # battlements: 0.6 m, higher every other one
		var x := lerpf(-w * 0.44, w * 0.44, (k + 0.5) / n)
		m.box(Vector3(x, h, -0.2), Vector3(0.88 * w / n, 0.62 if k % 2 == 0 else 0.4, 0.4), M.PLASTER, c.lightened(0.04))
	for k in 9:
		m.rod(Vector3(lerpf(-w * 0.42, w * 0.42, k / 8.0), h * 0.72, -0.1), Vector3(lerpf(-w * 0.42, w * 0.42, k / 8.0), h * 0.72, 0.6), 0.12, M.DECK, OLD, 0.0, 5)
	m.box(Vector3(0, -1.0, 0.5), Vector3(8.0, h + 2.6, 1.6), M.PLASTER, c.lightened(0.05))
	var g := 10                          # an arch
	for k in g:
		var a0 := PI * k / g
		var a1 := PI * (k + 1) / g
		m.tri(Vector3(0, 3.0, 1.33), Vector3(cos(a0) * 1.8, 3.0 + sin(a0) * 1.8, 1.33), Vector3(cos(a1) * 1.8, 3.0 + sin(a1) * 1.8, 1.33), M.PLAIN, Color("2a1e14"))
	m.quad(Vector3(-1.8, 0, 1.33), Vector3(1.8, 0, 1.33), Vector3(1.8, 3.0, 1.33), Vector3(-1.8, 3.0, 1.33), M.DECK, Color("6a4a30"))
	for q in [[-0.3, 7.0, 9.0], [0.12, 9.0, 11.0], [0.33, 6.0, 8.0]]:      # houses and a dome inside
		m.box(Vector3(w * float(q[0]), 0, -deep * 0.6), Vector3(q[1], q[2], 7.0), M.PLASTER, c.darkened(0.04))
	m.blob(Vector3(w * 0.12, 11.0, -deep * 0.6), Vector3(7.0, 6.0, 7.0), M.PLASTER, Color("8fc0c0"), 0.0, 14, 8)
	m.rod(Vector3(-w * 0.3, 9.0, -deep * 0.6), Vector3(-w * 0.3, 15.0, -deep * 0.6), 0.07, M.METAL, DARK, 1.0, 4)
	for x in [-5.0, 5.0]:
		m.lamp(Vector3(x, 3.6, 1.6), Color("ffb050"), 0.28)

## The nodding pump, in parts: [the frame, the beam (turns about y = 4.6), the weight (turns about its own shaft)]
static func pump(m: M, part: int) -> void:
	var c := Color("c89a3a")
	match part:
		0:
			m.box(Vector3(0, -0.5, 0), Vector3(8.0, 0.8, 2.6), M.CONCRETE, Color("cfc6b4"))
			for z in [-0.8, 0.8]:
				m.beam(Vector3(-1.4, 0.3, z), Vector3(0, 4.6, z * 0.4), 0.26, M.METAL, c, 1.0)
				m.beam(Vector3(1.0, 0.3, z), Vector3(0, 4.6, z * 0.4), 0.26, M.METAL, c, 1.0)
			m.box(Vector3(2.7, 0.3, 0), Vector3(2.0, 1.4, 1.3), M.METAL, Color("4a5a5a"), 1.0)
			m.cyl(Vector3(-3.6, 0.2, 0), 0.22, 0.16, 1.5, M.METAL, RUST, 1.0, 8)
		1:
			m.box(Vector3(0, -0.25, 0), Vector3(6.6, 0.5, 0.42), M.METAL, c, 1.0, 0.0, -1, null, "")
			for k in 5:
				var a := lerpf(-0.75, 0.75, k / 4.0)
				m.box(Vector3(-3.3 - cos(a) * 0.55, -0.2 + sin(a) * 1.15, 0), Vector3(0.6, 0.62, 0.4), M.METAL, c.lightened(0.06), 1.0, 0.0, -1, null, "")
		2:
			m.box(Vector3(0, -0.28, 0.75), Vector3(2.6, 0.55, 0.24), M.METAL, RUST, 1.0, 0.0, -1, null, "")
			m.box(Vector3(1.1, -0.75, 0.75), Vector3(1.0, 1.5, 0.36), M.METAL, Color("a8482e"), 1.0, 0.0, -1, null, "")

## A cargo plane that came down long ago: the body broken in two, half under the sand.
static func _wreck(m: M, w: float, h: float) -> void:
	var col := Color("c2c6c2")
	var was: Transform3D = m.xf
	for part in 2:
		var ln := w * (0.5 if part == 0 else 0.36)
		var x := -w * 0.5 if part == 0 else w * 0.14
		m.xf = was * Transform3D(Basis(Vector3.BACK, -PI * 0.5 + (0.05 if part == 0 else -0.10)) * Basis(Vector3.RIGHT, 0.12), Vector3(x, h * 0.42 + (0.0 if part == 0 else -0.6), -3.0))
		if part == 0:
			m.cyl(Vector3(0, 0, 0), h * 0.12, h * 0.46, ln * 0.22, M.METAL, col, 0.0, 16, false)
			m.cyl(Vector3(0, ln * 0.22, 0), h * 0.46, h * 0.5, ln * 0.78, M.METAL, col, 0.0, 16, true, Color("15130f"))
		else:
			m.cyl(Vector3(0, 0, 0), h * 0.48, h * 0.14, ln, M.METAL, col.darkened(0.06), 0.0, 16, true)
	m.xf = was
	for k in 7:
		m.cyl(Vector3(-w * 0.36 + k * 1.5, h * 0.56, -3.0 + h * 0.46), 0.2, 0.2, 0.03, M.PLAIN, Color("16181a"), 4.0, 8)
	m.quad(Vector3(-w * 0.44, h * 0.62, -3.0 + h * 0.36), Vector3(-w * 0.36, h * 0.62, -3.0 + h * 0.47), Vector3(-w * 0.36, h * 0.8, -3.0 + h * 0.37), Vector3(-w * 0.42, h * 0.76, -3.0 + h * 0.32), M.PLAIN, Color("16202a"), 4.0)
	m.quad(Vector3(w * 0.40, h * 0.3, -3.0), Vector3(w * 0.5, h * 0.3, -3.0), Vector3(w * 0.52, h * 1.0, -3.0), Vector3(w * 0.46, h * 1.0, -3.0), M.METAL, Color("b8583a"))
	m.quad(Vector3(-w * 0.22, 0.3, 4.6), Vector3(-w * 0.08, 0.5, 4.8), Vector3(-w * 0.02, h * 0.46, -2.0), Vector3(-w * 0.24, h * 0.40, -2.0), M.METAL, col.lightened(0.05), 0.0, Vector2(1, 1), Vector3(0, 0.9, 0.42))
	for k in 6:
		m.box(Vector3(m.rng.randf_range(-w, w) * 0.5, -0.2, m.rng.randf_range(0.5, 6.0)), Vector3(m.rng.randf_range(0.4, 1.6), 0.5, m.rng.randf_range(0.3, 1.0)), M.METAL, col.darkened(m.rng.randf() * 0.3), 0.0, m.rng.randf() * 3.0)

static func _warehouse(m: M, w: float, h: float, side: float) -> void:
	var was: Transform3D = m.xf
	var deep := 28.0
	var ww := _turn(m, w, deep, side, 0.02)
	var col := Color("8fa3a8") if m.rng.randf() > 0.5 else Color("b88a62")
	m.box(Vector3(0, 0, -deep * 0.5), Vector3(ww, 1.2, deep), M.CONCRETE, Color("c0bcb4"))
	m.box(Vector3(0, 1.2, -deep * 0.5), Vector3(ww, h - 1.2, deep), M.CORRU, col, 0.0, 0.0, M.CORRU, Color("a8aeb0"))
	m.box(Vector3(0, h - 0.4, 0.1), Vector3(ww + 0.3, 0.95, 0.3), M.METAL, col.darkened(0.25), 1.0)
	var bays := maxi(int(ww / 7.5), 2)
	for k in bays:
		var x := lerpf(-ww * 0.5, ww * 0.5, (k + 0.5) / bays)
		m.box(Vector3(x, 0.0, 0.03), Vector3(4.4, 4.6, 0.1), M.CORRU, Color("d8a03a") if k % 2 == 0 else Color("5f7a88"))
		m.box(Vector3(x, 4.6, 0.6), Vector3(5.2, 0.18, 1.3), M.METAL, DARK, 1.0)
		m.quad(Vector3(x - 2.6, h - 3.2, 0.03), Vector3(x + 2.6, h - 3.2, 0.03), Vector3(x + 2.6, h - 1.8, 0.03), Vector3(x - 2.6, h - 1.8, 0.03), M.PLAIN, Color("ffdf9a") if m.rng.randf() < 0.5 else Color("3a4a52"), 2.0 if m.rng.randf() < 0.6 else 4.0, Vector2(1, 1))
		m.lamp(Vector3(x, 5.6, 0.9), Color("ffe2b0"), 0.24, "spot")
	for k in 4:
		m.box(Vector3(lerpf(-ww * 0.4, ww * 0.4, k / 3.0), h, -deep * 0.4), Vector3(1.6, 1.3, 1.6), M.CORRU, STEEL)
	m.xf = was

## The mouth of a mine in the rock: timber frame, dark inside, rails and a tub of ore.
static func _mine(m: M, w: float, h: float) -> void:
	for k in 14:                         # the rock face around it
		var a := PI * k / 13.0
		m.blob(Vector3(cos(a) * w * 0.48, sin(a) * h * 0.72, -2.2 - m.rng.randf()), Vector3(3.4, 3.0, 3.6), M.RUBBLE, Color("d8a078"), m.rng.randf() * 3.0, 8, 5)
	m.box(Vector3(0, -0.3, -5.0), Vector3(3.6, h * 0.62, 6.0), M.PLAIN, Color("0d0a08"))
	for x in [-1.7, 1.7]:
		m.beam(Vector3(x, -0.3, 0.1), Vector3(x * 0.92, h * 0.6, 0.1), 0.36, M.DECK, OLD)
	m.beam(Vector3(-2.3, h * 0.6, 0.1), Vector3(2.3, h * 0.6, 0.1), 0.42, M.DECK, OLD)
	for x in [-0.45, 0.45]:
		m.box(Vector3(x, 0.05, 3.0), Vector3(0.07, 0.12, 9.0), M.METAL, RUST, 1.0)
	for k in 9:
		m.box(Vector3(0, -0.02, -0.5 + k * 0.85), Vector3(1.5, 0.1, 0.24), M.DECK, OLD)
	m.box(Vector3(0, 0.45, 4.8), Vector3(1.2, 0.8, 1.7), M.IRON, Color("8a8580"), 1.0)
	for k in 5:
		m.blob(Vector3(m.rng.randf_range(-0.4, 0.4), 1.25, 4.8 + m.rng.randf_range(-0.6, 0.6)), Vector3(0.6, 0.45, 0.6), M.RUBBLE, Color("c89868"), k, 6, 3)
	m.lamp(Vector3(0, h * 0.52, 0.4), Color("ffb050"), 0.22)

static func _floodlight(m: M, h: float) -> void:
	m.box(Vector3(0, -0.3, 0), Vector3(1.4, 0.9, 1.4), M.CONCRETE, Color("c8c4ba"))
	m.rod(Vector3(0, 0.4, 0), Vector3(0, h, 0), 0.2, M.METAL, STEEL, 1.0, 8, 0.12)
	m.box(Vector3(0, h - 0.1, 0.1), Vector3(3.0, 0.2, 0.3), M.METAL, DARK, 1.0)
	for x in [-1.1, 0.0, 1.1]:
		m.box(Vector3(x, h + 0.05, 0.3), Vector3(0.8, 0.6, 0.35), M.METAL, DARK, 1.0)
		m.box(Vector3(x, h + 0.1, 0.49), Vector3(0.68, 0.48, 0.03), M.PLAIN, Color("fff2d0"), 2.0)
	m.lamp(Vector3(0, h + 0.3, 0.8), Color("fff0cc"), 0.8, "spot")

static func _gate(m: M, w: float, h: float) -> void:
	var c := Color("d0d4c0")
	for x in [-1.0, 1.0]:
		for k in 6:
			m.box(Vector3(x * w * 0.36 + m.rng.randf_range(-0.06, 0.06), k * h * 0.13 - 0.3, 0), Vector3(1.7 - k * 0.04, h * 0.13 + 0.02, 1.7), M.ASHLAR, c.darkened(m.rng.randf() * 0.1), 0.0, m.rng.randf_range(-0.04, 0.04))
	m.box(Vector3(0, h * 0.78, 0), Vector3(w, h * 0.12, 1.9), M.ASHLAR, c.lightened(0.03), 0.0, 0.0, -1, null, "")
	m.box(Vector3(0.4, h * 0.9, 0), Vector3(w * 0.6, h * 0.1, 1.5), M.ASHLAR, c, 0.0, 0.02, -1, null, "")
	for x in [-0.36, 0.36]:
		m.blob(Vector3(x * w, h * 0.98, 0), Vector3(1.3, 1.5, 1.3), M.ASHLAR, c, 0.0, 9, 6)

## The cliff the river falls over (the water itself is drawn by red_mist_world.gd).
static func _falls(m: M, w: float, h: float) -> void:
	for r in 5:
		var y := h * r / 5.0
		for k in 11:
			var x := lerpf(-w * 0.5, w * 0.5, k / 10.0)
			var mid := absf(x) < w * 0.17
			m.blob(Vector3(x + m.rng.randf_range(-0.8, 0.8), y + h * 0.1 + m.rng.randf_range(-0.4, 0.4) - (1.2 if mid and r == 4 else 0.0), -3.0 - m.rng.randf() * 1.6 - r * 0.7 - (1.0 if mid else 0.0)), Vector3(w / 7.5, h / 4.0, 5.0), M.RUBBLE, Color("aab094").darkened(m.rng.randf() * 0.2), m.rng.randf() * 3.0, 9, 6)

static func _statue(m: M, w: float, h: float) -> void:
	var c := Color("ccd0bc")
	m.box(Vector3(0, -0.6, -w * 0.4), Vector3(w, 1.9, w * 0.8), M.ASHLAR, c.darkened(0.06))
	m.box(Vector3(0, 1.3, -w * 0.4), Vector3(w * 0.84, 0.6, w * 0.66), M.ASHLAR, c)
	var y := 1.9                         # a great stone head
	var hh := h - y
	m.blob(Vector3(0, y + hh * 0.46, -w * 0.4), Vector3(w * 0.74, hh * 0.98, w * 0.66), M.ASHLAR, c, 0.0, 14, 10)
	m.box(Vector3(0, y + hh * 0.70, -w * 0.12), Vector3(w * 0.6, hh * 0.10, w * 0.16), M.ASHLAR, c.lightened(0.04), 0.0, 0.0, -1, null, "")
	m.box(Vector3(0, y + hh * 0.36, -w * 0.05), Vector3(w * 0.13, hh * 0.36, w * 0.16), M.ASHLAR, c.lightened(0.05), 0.0, 0.0, -1, null, "")
	for x in [-0.17, 0.17]:
		m.box(Vector3(x * w, y + hh * 0.56, -w * 0.09), Vector3(w * 0.15, hh * 0.09, w * 0.06), M.PLAIN, Color("1c1c14"), 0.0, 0.0, -1, null, "")
	m.box(Vector3(0, y + hh * 0.18, -w * 0.08), Vector3(w * 0.32, hh * 0.09, w * 0.08), M.ASHLAR, c.darkened(0.25), 0.0, 0.0, -1, null, "")
	m.cyl(Vector3(0, h - hh * 0.12, -w * 0.4), w * 0.30, w * 0.36, hh * 0.12, M.ASHLAR, c, 0.0, 10)

## A tower going up: bare floors, columns, scaffolding, a crane behind it. Guards stand on the 12 m and 18 m floors.
static func _scaffold(m: M, w: float, h: float) -> void:
	var c := Color("c4c2ba")
	var floors := int(h / 6.0)
	var deep := 9.0
	for f in floors + 1:
		var y := f * 6.0
		if f > 0:
			m.box(Vector3(0, y - 0.4, -deep * 0.5), Vector3(w, 0.4, deep), M.CONCRETE, c, 0.0, 0.0, -1, null, "")
			m.box(Vector3(0, y, 0.0), Vector3(w, 0.52, 0.1), M.DECK, Color("d8a04a"))
			for k in 7:
				m.rod(Vector3(lerpf(-w * 0.5, w * 0.5, k / 6.0), y, 0.05), Vector3(lerpf(-w * 0.5, w * 0.5, k / 6.0), y + 1.05, 0.05), 0.035, M.METAL, STEEL, 1.0, 4)
			m.rod(Vector3(-w * 0.5, y + 1.05, 0.05), Vector3(w * 0.5, y + 1.05, 0.05), 0.035, M.METAL, STEEL, 1.0, 4)
		if f < floors:
			for x in [-0.46, -0.16, 0.16, 0.46]:
				for z in [-0.6, -deep + 0.5]:
					m.box(Vector3(x * w, y, z), Vector3(0.6, 5.6, 0.6), M.CONCRETE, c.darkened(0.05))
			if f == 0 or f == 3:
				m.box(Vector3(0, y, -deep + 0.3), Vector3(w * 0.96, 5.6, 0.2), M.BRICK if f == 0 else M.CLOTH, Color("e8d8d0") if f == 0 else Color("4f8a6a"))
			m.lamp(Vector3(w * 0.2, y + 5.0, -3.0), Color("ffd89a"), 0.2)
	for k in 7:                          # reinforcing bars out of the top
		for q in 3:
			m.rod(Vector3(lerpf(-w * 0.46, w * 0.46, k / 6.0) + q * 0.18, h, -0.7), Vector3(lerpf(-w * 0.46, w * 0.46, k / 6.0) + q * 0.2, h + 1.6, -0.7), 0.025, M.IRON, RUST, 1.0, 3)
	var z := -deep - 4.0                 # the tower crane
	var ch := h * 1.9
	var t := 0.9
	var y := Color("e0a82c")
	var cs := [Vector3(-t, 0, t), Vector3(t, 0, t), Vector3(t, 0, -t), Vector3(-t, 0, -t)]
	for k in 4:
		var e: Vector3 = cs[k] + Vector3(w * 0.3, 0, z)
		var f: Vector3 = cs[(k + 1) % 4] + Vector3(w * 0.3, 0, z)
		m.rod(e, e + Vector3(0, ch, 0), 0.1, M.METAL, y, 1.0, 4)
		if k < 2:
			m.lattice(e, f, e + Vector3(0, ch, 0), f + Vector3(0, ch, 0), 20, 0.05, M.METAL, y)
	var o := Vector3(w * 0.3, ch, z)
	for q in [[-26.0, 14], [10.0, 6]]:
		for dz in [-0.6, 0.6]:
			m.rod(o + Vector3(0, 0.4, dz), o + Vector3(q[0], 0.4, dz), 0.09, M.METAL, y, 1.0, 4)
		m.rod(o + Vector3(0, 1.8, 0), o + Vector3(q[0], 1.5, 0), 0.09, M.METAL, y, 1.0, 4)
		m.lattice(o + Vector3(0, 0.4, 0.6), o + Vector3(0, 1.8, 0), o + Vector3(q[0], 0.4, 0.6), o + Vector3(q[0], 1.5, 0), q[1], 0.05, M.METAL, y)
		m.rod(o + Vector3(0, 6.0, 0), o + Vector3(float(q[0]) * 0.8, 1.6, 0), 0.045, M.PLAIN, DARK, 1.0, 3)
	m.rod(o, o + Vector3(0, 6.0, 0), 0.22, M.METAL, y, 1.0, 5)
	m.box(o + Vector3(8.5, -1.6, 0), Vector3(3.0, 2.0, 1.4), M.CONCRETE, c)
	m.box(o + Vector3(1.5, -1.2, 1.0), Vector3(1.5, 1.8, 1.5), M.METAL, Color("e8e6de"), 1.0)
	m.rod(o + Vector3(-19.0, 0.4, 0), o + Vector3(-19.0, -14.0, 0), 0.04, M.PLAIN, DARK, 1.0, 3)
	m.box(o + Vector3(-19.0, -15.4, 0), Vector3(3.4, 0.5, 1.0), M.DECK, WOOD, 0.0, 0.2)
	m.lamp(o + Vector3(0, 6.2, 0), Color("ff3020"), 0.3, "blink")
	m.lamp(o + Vector3(-26.0, 1.0, 0), Color("ff3020"), 0.25, "blink")

# ---------- things that only stand about ----------

## A parked car, nose to the right, its middle at z = 0. No real make.
static func car(m: M, col: Color, van: bool) -> void:
	var was: Transform3D = m.xf
	m.xf = m.xf * M.at(0, 0, 0.9)
	var h := 1.95 if van else 1.42
	m.box(Vector3(0, 0.32, -0.9), Vector3(4.3, 0.55, 1.75), M.METAL, col, 1.0)
	var a := -1.95 if van else -1.35              # the cabin's foot, back and front
	var b := 1.25 if van else 0.95
	var a1 := -1.90 if van else -0.95
	var b1 := 0.75 if van else 0.35
	var glass := Color("1a242c")
	for z in [[-0.04, 1.0], [-1.76, -1.0]]:
		var p := [Vector3(a, 0.87, z[0]), Vector3(b, 0.87, z[0]), Vector3(b1, h, z[0] - 0.16 * z[1]), Vector3(a1, h, z[0] - 0.16 * z[1])]
		if z[1] > 0.0:
			m.quad(p[0], p[1], p[2], p[3], M.PLAIN, col if van else glass, 1.0 if van else 4.0, Vector2(1, 1))
		else:
			m.quad(p[1], p[0], p[3], p[2], M.PLAIN, col if van else glass, 1.0 if van else 4.0, Vector2(1, 1))
	m.quad(Vector3(b, 0.87, -0.04), Vector3(b, 0.87, -1.76), Vector3(b1, h, -1.6), Vector3(b1, h, -0.2), M.PLAIN, glass, 4.0, Vector2(1, 1))
	m.quad(Vector3(a, 0.87, -1.76), Vector3(a, 0.87, -0.04), Vector3(a1, h, -0.2), Vector3(a1, h, -1.6), M.PLAIN, glass, 4.0, Vector2(1, 1))
	m.quad(Vector3(a1, h, -0.2), Vector3(b1, h, -0.2), Vector3(b1, h, -1.6), Vector3(a1, h, -1.6), M.METAL, col, 1.0, Vector2(1, 1))
	for x in [-1.35, 1.35]:
		for z in [-0.12, -1.68]:
			_wheel(m, Vector3(x, 0.33, z), 0.33, 0.2)
	m.xf = was

static func thing(m: M, what: String) -> void:
	var r: RandomNumberGenerator = m.rng
	match what:
		"carx":
			car(m, [Color("b8bcc2"), Color("2c3440"), Color("e6e6e2"), Color("3f5f86"), Color("6b7a5c"), Color("c09a4a")][r.randi() % 6], r.randf() < 0.3)
		"crates":
			var tone := Color("c8a578").darkened(r.randf() * 0.25)
			m.box(Vector3(0, 0, 0), Vector3(2.2, 0.14, 1.3), M.PAINTWOOD, tone.darkened(0.3))
			m.box(Vector3(-0.5, 0.14, 0), Vector3(1.0, 0.8, 1.0), M.PAINTWOOD, tone, 0.0, r.randf_range(-0.1, 0.1))
			if r.randf() < 0.7:
				m.box(Vector3(0.6, 0.14, 0.05), Vector3(0.9, 0.7, 0.9), M.PAINTWOOD, tone.lightened(0.08), 0.0, r.randf_range(-0.15, 0.15))
			if r.randf() < 0.6:
				m.box(Vector3(-0.35, 0.94, 0), Vector3(0.9, 0.65, 0.9), M.PAINTWOOD, tone.darkened(0.08), 0.0, r.randf_range(-0.2, 0.2))
		"box20":
			_container(m, Vector3(0, 0, 1.2), 6.1, CARGO[1 + r.randi() % (CARGO.size() - 1)])
		"drums":
			var tone: Color = [Color("3c6a94"), Color("6c7276"), Color("4c6e58")][r.randi() % 3]
			for k in 2 + r.randi() % 4:
				var a := k * 1.9
				if k == 4:
					m.rod(Vector3(-0.45, 0.3, 0.9), Vector3(0.45, 0.3, 0.8), 0.29, M.METAL, tone, 1.0, 12)
				else:
					m.cyl(Vector3(cos(a) * 0.42, 0, sin(a) * 0.42), 0.29, 0.29, 0.88, M.METAL, tone.darkened(r.randf() * 0.2), 1.0, 12)
		"tyres":
			for k in 3:
				m.cyl(Vector3(r.randf() * 0.08, k * 0.26, 0), 0.55, 0.55, 0.24, M.CLOTH, Color("25262a"), 0.0, 14)
		"bones":
			var tone := Color("e8e0cc")
			for k in 6:
				var x := -0.9 + k * 0.32
				for s in [-1.0, 1.0]:
					m.rod(Vector3(x, 0.05, 0), Vector3(x, 0.55 - k * 0.05, 0.36 * s), 0.035, M.PLASTER, tone, 0.0, 5)
					m.rod(Vector3(x, 0.55 - k * 0.05, 0.36 * s), Vector3(x + 0.05, 0.78 - k * 0.07, 0.10 * s), 0.028, M.PLASTER, tone, 0.0, 5)
			m.rod(Vector3(-1.3, 0.72, 0), Vector3(1.0, 0.45, 0), 0.05, M.PLASTER, tone, 0.0, 6)
			m.blob(Vector3(-1.55, 0.35, 0.1), Vector3(0.6, 0.34, 0.32), M.PLASTER, tone, 0.2)
		"reel":
			for z in [-0.55, 0.55]:
				var was: Transform3D = m.xf
				m.xf = m.xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.95, z))
				m.cyl(Vector3(0, -0.05, 0), 0.95, 0.95, 0.1, M.PAINTWOOD, Color("b8966c"), 0.0, 18)
				if z < 0.0:
					m.cyl(Vector3(0, 0.0, 0), 0.62, 0.62, 1.05, M.CLOTH, Color("2a2c30"), 0.0, 14, false)
				m.xf = was
		"fork":
			var col := Color("d8a02c")
			m.box(Vector3(-0.3, 0.35, 0), Vector3(1.9, 0.7, 1.1), M.METAL, col, 1.0)
			m.box(Vector3(-1.0, 1.05, 0), Vector3(0.6, 0.35, 1.0), M.METAL, DARK, 1.0)
			for x in [-0.9, 0.45]:
				for z in [-0.5, 0.5]:
					m.rod(Vector3(x, 1.0, z), Vector3(x + 0.05, 2.1, z), 0.04, M.METAL, DARK, 1.0, 4)
			m.box(Vector3(-0.2, 2.1, 0), Vector3(1.5, 0.06, 1.1), M.METAL, DARK, 1.0)
			for z in [-0.3, 0.3]:
				m.box(Vector3(0.8, 0.1, z), Vector3(0.1, 2.2, 0.1), M.METAL, DARK, 1.0)
				m.box(Vector3(1.4, 0.12, z), Vector3(1.1, 0.06, 0.14), M.METAL, STEEL, 1.0)
			for x in [-0.95, 0.4]:
				for z in [-0.55, 0.55]:
					_wheel(m, Vector3(x, 0.32, z), 0.32, 0.22)
		"pipes":
			for k in 9:
				var row := 0 if k < 4 else (1 if k < 7 else 2)
				var n := [k, k - 4 + 0.5, k - 7 + 1.0][row] as float
				m.rod(Vector3(-3.0, 0.22 + row * 0.38, n * 0.44 - 0.7), Vector3(3.0, 0.22 + row * 0.38, n * 0.44 - 0.7), 0.21, M.METAL, STEEL.darkened(r.randf() * 0.15), 1.0, 10)
		"logs":
			for k in 9:
				var row := 0 if k < 4 else (1 if k < 7 else 2)
				var n := [k, k - 4 + 0.5, k - 7 + 1.0][row] as float
				m.rod(Vector3(-2.2 + r.randf() * 0.2, 0.24 + row * 0.40, n * 0.48 - 0.7), Vector3(2.2 + r.randf() * 0.2, 0.24 + row * 0.40, n * 0.48 - 0.7), 0.24, M.LOGS, Color("f0dcc4").darkened(r.randf() * 0.2), 0.0, 8)
		"fence":
			for k in 5:
				m.box(Vector3((k - 2) * 2.4, -0.3, 0), Vector3(0.14, 1.45, 0.14), M.PAINTWOOD, Color("8c7a68"), 0.0, r.randf() * 0.4)
			for y in [0.45, 0.85]:
				m.rod(Vector3(-4.8, y + r.randf_range(-0.1, 0.05), 0.1), Vector3(4.8, y + r.randf_range(-0.05, 0.1), 0.1), 0.05, M.PAINTWOOD, Color("8c7a68"), 0.0, 5)
		"cart":
			m.box(Vector3(0, 0.55, 0), Vector3(1.9, 0.8, 1.1), M.METAL, RUST, 0.0, 0.0, M.RUBBLE, Color("5a4a40"))
			for x in [-0.6, 0.6]:
				for z in [-0.5, 0.5]:
					_wheel(m, Vector3(x, 0.32, z), 0.32, 0.1)
			m.blob(Vector3(0, 1.35, 0), Vector3(1.5, 0.45, 0.9), M.RUBBLE, Color("6a5648"))
		"column":
			var tone := Color("a8a690")
			if r.randf() < 0.5:                      # fallen
				for k in 3:
					m.rod(Vector3(-1.9 + k * 1.3, 0.35, k * 0.12), Vector3(-0.75 + k * 1.3, 0.35, k * 0.12), 0.38, M.ASHLAR, tone.darkened(r.randf() * 0.15), 0.0, 12)
			else:
				m.box(Vector3(0, -0.2, 0), Vector3(1.2, 0.5, 1.2), M.ASHLAR, tone)
				m.cyl(Vector3(0, 0.3, 0), 0.42, 0.38, r.randf_range(0.9, 2.0), M.ASHLAR, tone, 0.0, 12)
				m.box(Vector3(1.3, -0.1, 0.5), Vector3(0.7, 0.5, 0.6), M.ASHLAR, tone.darkened(0.1), 0.0, 0.6)
		"skip":
			var col: Color = [Color("4a6a4c"), Color("44607a"), Color("8a7a3a")][r.randi() % 3]
			m.box(Vector3(0, 0.12, 0), Vector3(2.4, 1.15, 1.3), M.CORRU, col)
			m.box(Vector3(0, 1.27, 0), Vector3(2.5, 0.1, 1.4), M.METAL, col.darkened(0.3), 1.0)
