extends "res://tools/chess_3d_beasts.gd"
## Chess 3D: the people of the newer sets (soccer, the winter holidays, gods and monsters, toy soldiers; owner 2027-01-01).
## Most are `_doll`s: a plain body made here in the proportions of the library's adventurers (so that the basic set's clips fit),
## one of their heads, and clothes, hats and tools on top.

const PINK := Color(0.98, 0.72, 0.58, KEEP)
const TAN := Color(0.80, 0.56, 0.38, KEEP)
const BROWN := Color(0.50, 0.32, 0.21, KEEP)
const BLACK_HAIR := Color(0.12, 0.10, 0.10)
const BRONZE := Color(0.80, 0.54, 0.24, KEEP)
const MARBLE := Color(0.93, 0.91, 0.86, KEEP)
const GREEN := Color(0.16, 0.46, 0.22, KEEP)
const ICE := Color(0.74, 0.90, 1.0, KEEP)

## The space of a hand: x y z as the library's weapons have them; `up` = lifted, as a staff is held.
func _hand(side: String, up: bool) -> Transform3D:
	var h: Transform3D = hold["handslot." + side]
	if not up:
		return h
	return h * (LIFTED if side == "r" else Transform3D(Basis(Vector3.BACK, -0.873), Vector3.ZERO))

## A body. o: skin, top, arm, glove, legs, boot, sock: colours; short (bare forearms), shorts (bare knees), fat (1 = slim), belt, cuff, bind
func _doll(b: Dictionary, o: Dictionary) -> void:
	var skin: Color = o.get("skin", PINK)
	var top: Color = o.get("top", TEAM)
	var arm: Color = o.get("arm", top)
	var legs: Color = o.get("legs", top)
	var fat: float = o.get("fat", 1.0)
	var boot: Color = o.get("boot", INK)
	_lathe([Vector2(0.0, 0.40), Vector2(0.29, 0.42), Vector2(0.325 * fat, 0.56), Vector2(0.325 * fat, 0.78), Vector2(0.325 * lerpf(1.0, fat, 0.5), 0.98), Vector2(0.27, 1.13), Vector2(0.15, 1.22), Vector2(0.0, 1.24)],
		top, [b["hips"], b["hips"], b["spine"], b["spine"], b["chest"], b["chest"], b["chest"], b["chest"]], {"seg": 18, "deep": 0.84})
	if o.has("belt"):
		_hoop(0.325 * fat + 0.005, 0.54, 0.035, o.belt, b["hips"], {"seg": 18, "deep": 0.85, "tall": 1.5})
		_block(Vector3(0, 0.54, 0.31 * fat), Vector3(0.13, 0.11, 0.04), GOLD, b["hips"])
	for s in [["l", 1.0], ["r", -1.0]]:
		var k: String = s[0]
		var m: float = s[1]
		if o.get("short", false):
			_tube([Vector3(0.20 * m, 1.10, 0), Vector3(0.42 * m, 1.10, 0), Vector3(0.50 * m, 1.10, 0)], [0.125, 0.135, 0.14], arm, [b["upperarm." + k], b["upperarm." + k], b["lowerarm." + k]])
			_tube([Vector3(0.44 * m, 1.10, 0), Vector3(0.78 * m, 1.10, 0)], [0.085, 0.08], skin, b["lowerarm." + k], {"steps": 1})
		else:
			_tube([Vector3(0.20 * m, 1.10, 0), Vector3(0.45 * m, 1.10, 0), Vector3(0.72 * m, 1.10, 0)], [0.125, 0.115, 0.12], arm, [b["upperarm." + k], b["lowerarm." + k], b["lowerarm." + k]])
			if o.has("cuff"):
				_hoop(0.105, 0.0, 0.045, o.cuff, b["lowerarm." + k], {"at": Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.71 * m, 1.10, 0)), "seg": 10})
		var g: Color = o.get("glove", skin)
		var big: float = o.get("hands", 1.0)
		_ball(Vector3(0.85 * m, 1.09, 0), Vector3(0.125, 0.115, 0.125) * big, g, b["hand." + k], Basis(), 10, 7)
		_ball(Vector3(0.80 * m, 1.13, 0.11 * big), Vector3(0.05, 0.05, 0.07) * big, g, b["hand." + k], Basis(), 7, 5)
		var x := 0.168 * m
		if o.get("shorts", false):
			_tube([Vector3(x * 0.9, 0.56, 0), Vector3(x * 1.05, 0.33, 0)], [0.16, 0.175], legs, b["upperleg." + k], {"steps": 1, "sides": 10})
			_tube([Vector3(x, 0.38, 0), Vector3(x, 0.22, 0)], [0.10, 0.09], skin, [b["upperleg." + k], b["lowerleg." + k]], {"steps": 2})
			_tube([Vector3(x, 0.26, 0), Vector3(x, 0.06, 0)], [0.115, 0.10], o.get("sock", TEAM), b["lowerleg." + k], {"steps": 1})
			_hoop(0.108, 0.255, 0.02, FUR, b["lowerleg." + k], {"at": _x(Vector3(x, 0, 0)), "seg": 10})
		else:
			_tube([Vector3(x * 0.95, 0.54, 0), Vector3(x, 0.30, 0), Vector3(x, 0.10, 0)], [0.16, 0.14, 0.13], legs, [b["upperleg." + k], b["lowerleg." + k], b["lowerleg." + k]], {"sides": 10, "steps": 2})
			if o.get("high", false):                  # high boots
				_tube([Vector3(x, 0.30, 0), Vector3(x, 0.06, 0)], [0.155, 0.135], boot, b["lowerleg." + k], {"steps": 1, "sides": 10})
		_ball(Vector3(x, 0.08, 0.055), Vector3(0.13, 0.085, 0.20), boot, b["foot." + k], Basis(), 11, 6)

## A head of the library: who it is from, skin, hair.
func _face(b: Dictionary, who: String, skin: Color, hair: Color) -> void:
	_part(who, "Head", b, _skin_to(Color(skin.r / 1.0, skin.g / 0.78, skin.b / 0.66), hair) if skin != PINK else _hair(hair))

## A band with points: a crown for any head or hat. `tip` = the colour of the balls on the points.
func _crown_ring(bind: int, at: Transform3D, r: float, tall: float, points: int, c: Color, tip) -> void:
	var was := sp
	sp = sp * at
	_lathe([Vector2(r - 0.03, 0.0), Vector2(r + 0.02, 0.0), Vector2(r + 0.02, 0.0), Vector2(r + 0.04, 0.14), Vector2(r + 0.04, 0.14), Vector2(r - 0.03, 0.14)], c, bind, {"seg": 20})
	for i in points:
		var a := TAU * i / points
		var d := Vector3(sin(a), 0, cos(a))
		_tube([d * (r + 0.02) + Vector3(0, 0.10, 0), d * (r + 0.05) + Vector3(0, 0.10 + tall * 0.55, 0), d * (r + 0.08) + Vector3(0, 0.12 + tall, 0)], [0.10, 0.075, 0.01], c, bind, {"up": d, "flat": 0.35, "steps": 2, "sides": 7})
		if tip is Color:
			_ball(d * (r + 0.085) + Vector3(0, 0.14 + tall, 0), Vector3.ONE * 0.05, tip, bind, Basis(), 7, 5)
	sp = was

func _long_beard(b: Dictionary, c: Color, long: float = 0.5) -> void:
	for i in 9:
		var a := lerpf(-1.05, 1.05, i / 8.0)
		var d := Vector3(sin(a), 0, cos(a))
		var l := long * (0.55 + 0.45 * cos(a))
		_tube([d * 0.47 + Vector3(0, 1.50, 0.0), d * 0.55 + Vector3(0, 1.50 - l * 0.55, 0.02), d * 0.42 + Vector3(0, 1.48 - l, 0.10)], [0.12, 0.13, 0.01], c if i % 2 else _dim(c, 0.9), b["head"], {"sides": 7, "steps": 2})
	for s in [1.0, -1.0]:
		_tube([Vector3(0.02 * s, 1.57, 0.57), Vector3(0.16 * s, 1.54, 0.57), Vector3(0.30 * s, 1.49, 0.49)], [0.06, 0.065, 0.01], c, b["head"], {"sides": 7, "steps": 2})

# ---------- soccer ----------

## The ball: white with dark spots.
func _soccer_ball(at: Vector3, r: float, bind: int) -> void:
	_ball(at, Vector3.ONE * r, FUR, bind, Basis(), 14, 9)
	var g := (1.0 + sqrt(5.0)) / 2.0
	for p in [Vector3(0, 1, g), Vector3(0, 1, -g), Vector3(0, -1, g), Vector3(0, -1, -g), Vector3(1, g, 0), Vector3(1, -g, 0), Vector3(-1, g, 0), Vector3(-1, -g, 0),
			Vector3(g, 0, 1), Vector3(g, 0, -1), Vector3(-g, 0, 1), Vector3(-g, 0, -1)]:
		var d: Vector3 = p.normalized()
		_ball(at + d * r * 0.93, Vector3(0.36, 0.36, 0.12) * r, INK, bind, Basis.looking_at(d, Vector3(0.3, 0.9, 0.1)), 6, 4)

func _shirt_number(b: Dictionary, text: String, c: Color, z: float = 0.285) -> void:
	_number(text, Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.86, -z)), 0.062, c, b["chest"])
	_number(text, Transform3D(Basis(Vector3.RIGHT, 0.0), Vector3(0, 0.83, z)), 0.042, c, b["chest"])

## Eleven friends, four of them here: other numbers, faces and hair, the team's colour in every one.
func _fig_player(b: Dictionary, i: int) -> void:
	var skin: Color = [PINK, BROWN, TAN, PINK][i]
	_doll(b, {"skin": skin, "top": TEAM, "arm": [TEAM, FUR, TEAM, TEAM_DARK][i], "short": true, "shorts": true, "legs": [FUR, FUR, INK, FUR][i], "sock": TEAM, "boot": [INK, CORD, FUR, GOLD][i]})
	_face(b, ["Ranger", "Knight", "Rogue", "Mage"][i], skin, [Color(0.75, 0.50, 0.22), BLACK_HAIR, BLACK_HAIR, Color(0.55, 0.22, 0.10)][i])
	if i == 1:                                      # short curls
		for k in 26:
			var y := 0.15 + 0.85 * (k + 0.5) / 26.0
			var a := k * 2.39996
			var d := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
			if d.z < 0.62:
				_ball(HEAD + Vector3(0, 0.02, -0.03) + d * 0.52, Vector3.ONE * 0.125, Color(0.10, 0.08, 0.08, KEEP), b["head"], Basis(), 7, 5)
	_hoop(0.545, 1.93, 0.03, TEAM if i != 2 else FUR, b["head"], {"tall": 2.2, "seg": 18, "at": _x(Vector3(0, 0, -0.005))})
	if i == 0 or i == 3:                            # a band across the shirt
		_hoop(0.322, 0.98, 0.012, FUR, b["chest"], {"seg": 18, "deep": 0.85, "tall": 3.0})
	_shirt_number(b, ["7", "9", "4", "11"][i], FUR)

## The keeper: plain shirt trimmed in the team's colour, a cap, hands like shovels, the ball under his arm.
func _fig_keeper(b: Dictionary) -> void:
	_doll(b, {"skin": TAN, "top": PLAIN, "arm": PLAIN, "cuff": TEAM, "glove": TEAM, "hands": 1.5, "legs": Color(0.6, 0.6, 0.6, ROBE), "boot": INK})
	_face(b, "Ranger", TAN, Color(0.25, 0.16, 0.10))
	_lathe([Vector2(0.57, 1.95), Vector2(0.57, 2.05), Vector2(0.47, 2.24), Vector2(0.25, 2.35), Vector2(0.0, 2.37)], PLAIN, b["head"], {"seg": 18})
	_hoop(0.57, 1.98, 0.03, TEAM, b["head"], {"seg": 18, "tall": 1.6})
	_lathe([Vector2(0.55, 1.97), Vector2(0.92, 1.93), Vector2(0.94, 1.96), Vector2(0.55, 2.02)], TEAM, b["head"], {"arc": [-48.0, 48.0], "seg": 10, "both": true})      # the peak
	_ball(Vector3(0, 2.37, 0), Vector3.ONE * 0.06, TEAM, b["head"], Basis(), 7, 5)
	for s in [1.0, -1.0]:
		_tube([Vector3(0.27 * s, 1.14, 0.06), Vector3(0.315 * s, 0.80, 0.05), Vector3(0.30 * s, 0.50, 0.05)], [0.03, 0.035, 0.035], TEAM, b["chest"], {"sides": 6})
	_shirt_number(b, "1", TEAM)
	var h := _hand("l", false)
	_soccer_ball(h * Vector3(0.10, 0.20, -0.02), 0.23, b["handslot.l"])

## The stadium that walks: a stand with its crowd below, four lattice legs, a wall of floodlights for a face.
func _fig_floodlight(b: Dictionary, at: Dictionary) -> void:
	var steel := Color(0.72, 0.72, 0.74, METAL)
	var dark := Color(0.5, 0.5, 0.52, METAL)
	_lathe([Vector2(0.0, 0.30), Vector2(0.50, 0.30), Vector2(0.64, 0.62), Vector2(0.64, 0.62), Vector2(0.60, 0.66), Vector2(0.40, 0.46), Vector2(0.0, 0.44)], TEAM, b["hips"], {"seg": 16})
	for i in 18:                                    # the crowd on it
		var a := TAU * i / 18.0
		var tone: Color = [FUR, TEAM, PINK, TEAM_DARK, TAN, GOLD][i % 6]
		_ball(Vector3(sin(a) * 0.54, 0.69, cos(a) * 0.54), Vector3(0.075, 0.09, 0.075), tone, b["hips"], Basis(), 7, 5)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			_tube([Vector3(0.27 * x, 0.45, 0.25 * z), Vector3(0.17 * x, 1.62, 0.13 * z)], [0.045, 0.04], steel, b["chest"], {"steps": 1, "sides": 6})
	for r in 4:                                     # crossed struts
		var y := 0.62 + 0.26 * r
		var w := lerpf(0.255, 0.18, r / 4.0)
		for k in 4:
			var turn := Basis(Vector3.UP, PI * 0.5 * k)
			_tube([turn * Vector3(-w, y, w * 0.9), turn * Vector3(w * 0.93, y + 0.24, w * 0.85)], [0.024, 0.024], dark, b["chest"], {"steps": 1, "sides": 5})
			_tube([turn * Vector3(w, y, w * 0.9), turn * Vector3(-w * 0.93, y + 0.24, w * 0.85)], [0.024, 0.024], dark, b["chest"], {"steps": 1, "sides": 5})
	_block(Vector3(0, 1.10, 0.27), Vector3(0.50, 0.30, 0.06), INK, b["chest"])                               # the score
	_number("2", _x(Vector3(-0.13, 1.10, 0.30)), 0.042, SHINE, b["chest"])
	_number("1", _x(Vector3(0.13, 1.10, 0.30)), 0.042, SHINE, b["chest"])
	var hd: int = b["head"]
	_block(Vector3(0, 1.98, 0.0), Vector3(1.22, 0.74, 0.16), TEAM, hd)
	_block(Vector3(0, 1.98, -0.10), Vector3(1.0, 0.10, 0.08), steel, hd)
	for r in 3:
		for c in 4:
			var at2 := Vector3(-0.42 + 0.28 * c, 1.75 + 0.23 * r, 0.085)
			_ball(at2, Vector3(0.115, 0.10, 0.05), steel, hd, Basis(), 10, 5)
			_ball(at2 + Vector3(0, 0, 0.035), Vector3(0.085, 0.075, 0.035), FUR if r == 1 and c in [1, 2] else SHINE, hd, Basis(), 9, 5)
			if r == 1 and c in [1, 2]:                # two of the lamps look at you
				_ball(at2 + Vector3(0, 0, 0.065), Vector3(0.04, 0.045, 0.02), INK, hd, Basis(), 7, 4)
	_limbs(b, at, steel, dark, dark)

func _fig_striker(b: Dictionary) -> void:
	_doll(b, {"skin": TAN, "top": TEAM, "arm": TEAM, "short": true, "shorts": true, "legs": FUR, "sock": FUR, "boot": GOLD})
	_face(b, "Rogue", TAN, Color(0.95, 0.70, 0.28))
	_dress(b, TEAM, 0.50, FUR, null, 1.0)
	_mantle(b, FUR, TEAM, 0.95)
	_hoop(0.30, 1.17, 0.07, GOLD, b["chest"], {"seg": 16})
	_crown_queen(b["head"], 1.08)
	_number("10", Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.88, -0.47)), 0.055, TEAM, b["chest"])
	_shirt_number(b, "10", FUR)
	var h := _hand("l", false)
	_soccer_ball(h * Vector3(0.10, 0.20, 0.0), 0.22, b["handslot.l"])

## The captain: crown, mantle in the team's colour, the cup.
func _fig_captain(b: Dictionary) -> void:
	_doll(b, {"skin": PINK, "top": TEAM, "arm": TEAM, "short": true, "shorts": true, "legs": FUR, "sock": TEAM, "boot": GOLD, "fat": 1.08})
	_face(b, "Ranger", PINK, Color(0.35, 0.22, 0.13))
	_mantle(b, TEAM, FUR)
	_ermine(b)
	_crown_king(b["head"], 1.1)
	_hoop(0.13, 0.0, 0.035, GOLD, b["upperarm.l"], {"at": Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.38, 1.10, 0)), "seg": 10, "tall": 1.6})      # the captain's band
	_shirt_number(b, "5", FUR)
	var was := sp
	sp = sp * _hand("r", true)
	var bd: int = b["handslot.r"]
	_lathe([Vector2(0.0, -0.22), Vector2(0.15, -0.22), Vector2(0.15, -0.14), Vector2(0.05, -0.08), Vector2(0.05, 0.10), Vector2(0.16, 0.20), Vector2(0.25, 0.42), Vector2(0.27, 0.72), Vector2(0.24, 0.70), Vector2(0.14, 0.34), Vector2(0.0, 0.26)], GOLD, bd, {"seg": 16})
	for s in [1.0, -1.0]:
		_tube([Vector3(0.24 * s, 0.62, 0), Vector3(0.42 * s, 0.62, 0), Vector3(0.38 * s, 0.38, 0), Vector3(0.19 * s, 0.30, 0)], [0.03, 0.035, 0.035, 0.03], GOLD, bd, {"sides": 6})
	_ball(Vector3(0, 0.45, 0.24), Vector3(0.09, 0.09, 0.03), TEAM, bd, Basis(), 8, 5)
	sp = was

# ---------- the winter holidays ----------

func _pointed_hat(b: Dictionary, c: Color, trim: Color, lean: float = 0.14) -> void:
	_tube([Vector3(0, 1.93, -0.02), Vector3(0, 2.22, -0.04), Vector3(lean * 0.5, 2.46, -0.16), Vector3(lean * 1.8, 2.50, -0.42), Vector3(lean * 2.6, 2.26, -0.60)], [0.625, 0.53, 0.30, 0.15, 0.05], c, b["head"], {"sides": 14, "steps": 3, "up": Vector3.BACK})
	_hoop(0.60, 1.94, 0.085, trim, b["head"], {"seg": 20})
	_ball(Vector3(lean * 2.7, 2.18, -0.62), Vector3.ONE * 0.115, trim, b["head"], Basis(), 9, 6)

func _gift(at: Vector3, size: Vector3, c: Color, ribbon: Color, bind: int, turn: Basis = Basis()) -> void:
	_block(at, size, c, bind, turn)
	_block(at, Vector3(size.x * 1.03, size.y * 1.03, size.z * 0.18), ribbon, bind, turn)
	_block(at, Vector3(size.x * 0.18, size.y * 1.03, size.z * 1.03), ribbon, bind, turn)
	for s in [1.0, -1.0]:
		_ball(at + turn * Vector3(size.x * 0.16 * s, size.y * 0.58, 0), Vector3(size.x * 0.16, size.y * 0.10, size.z * 0.08), ribbon, bind, turn * Basis(Vector3.BACK, 0.5 * s), 7, 4)

## A striped cane with a hook, from y0 up (in the space of `sp`).
func _cane(y0: float, y1: float, r: float, bind: int, c: Color = CORD) -> void:
	var stripes := func(a, _r): return c if int(a * 15.0) % 2 else FUR
	_tube([Vector3(0, y0, 0), Vector3(0, lerpf(y0, y1, 0.5), 0), Vector3(0, y1, 0), Vector3(0, y1 + r * 3.4, r * 2.2), Vector3(0, y1 + r * 3.2, r * 6.0), Vector3(0, y1 + r * 0.5, r * 7.5)], [r, r, r, r, r, r], stripes, bind, {"sides": 8, "steps": 7})

## Santa's elves (and the other side's frost elves): pointed ears and hats; each has something else in his hands.
func _fig_elf(b: Dictionary, i: int, frost: bool) -> void:
	var skin := PINK if not frost else Color(0.62, 0.78, 0.90, KEEP)
	_doll(b, {"skin": skin, "top": TEAM, "arm": TEAM if i != 2 else FUR, "cuff": FUR, "legs": [FUR, GREEN, TEAM_DARK, FUR][i] if not frost else [ICE, INK, TEAM_DARK, ICE][i], "boot": TEAM_DARK, "belt": INK, "glove": FUR if i % 2 else skin})
	_face(b, ["Knight", "Rogue", "Ranger", "Mage"][i], skin, [Color(0.75, 0.35, 0.12), Color(0.9, 0.68, 0.3), Color(0.35, 0.2, 0.12), Color(0.2, 0.13, 0.1)][i] if not frost else Color(0.9, 0.95, 1.0))
	_pointed_hat(b, TEAM, FUR, [0.14, -0.14, 0.10, -0.08][i])
	_lathe([Vector2(0.50, 0.38), Vector2(0.42, 0.52), Vector2(0.33, 0.60)], TEAM, b["hips"], {"seg": 20, "folds": [6, 0.16], "both": true})      # a scalloped skirt
	for s in [1.0, -1.0]:
		_tube([Vector3(0.48 * s, 1.70, 0.02), Vector3(0.68 * s, 1.78, -0.02), Vector3(0.90 * s, 1.92, -0.08)], [0.10, 0.09, 0.0], skin, b["head"], {"up": Vector3.BACK, "flat": 0.4, "sides": 7})
		_tube([Vector3(0.168 * s, 0.07, 0.20), Vector3(0.168 * s, 0.10, 0.33), Vector3(0.168 * s, 0.24, 0.33)], [0.08, 0.055, 0.02], TEAM_DARK, b["foot." + ("l" if s > 0 else "r")], {"sides": 7})      # curled toes
		_ball(Vector3(0.168 * s, 0.26, 0.32), Vector3.ONE * 0.05, GOLD, b["foot." + ("l" if s > 0 else "r")], Basis(), 7, 5)
	_hoop(0.24, 1.19, 0.08, FUR, b["chest"], {"seg": 14})
	var was := sp
	var bd: int = b["handslot.r"]
	sp = was * _hand("r", true)
	match i:
		0:
			_cane(-0.25, 0.80, 0.055, bd, CORD if not frost else Color(0.3, 0.6, 0.9, KEEP))
		1:                                          # a toy maker's mallet
			_tube([Vector3(0, -0.2, 0), Vector3(0, 0.62, 0)], [0.04, 0.04], WOOD, bd, {"steps": 1})
			_tube([Vector3(0, 0.66, -0.24), Vector3(0, 0.66, 0.24)], [0.15, 0.15], _dim(WOOD, 1.5), bd, {"steps": 1, "sides": 10})
			for z in [-0.17, 0.17]:
				_tube([Vector3(0, 0.66, z - 0.03), Vector3(0, 0.66, z + 0.03)], [0.158, 0.158], TEAM, bd, {"steps": 1, "sides": 10})
		2:                                          # a lantern
			_tube([Vector3(0, -0.25, 0), Vector3(0, 0.75, 0), Vector3(0, 0.88, 0.14), Vector3(0, 0.78, 0.26)], [0.03, 0.03, 0.03, 0.02], WOOD, bd, {"sides": 6})
			_lathe([Vector2(0.0, 0.42), Vector2(0.13, 0.42), Vector2(0.13, 0.46), Vector2(0.09, 0.47)], GOLD, bd, {"at": _x(Vector3(0, 0, 0.26)), "seg": 8})
			_ball(Vector3(0, 0.56, 0.26), Vector3(0.10, 0.12, 0.10), SHINE, bd, Basis(), 9, 6)
			_lathe([Vector2(0.14, 0.66), Vector2(0.05, 0.76), Vector2(0.0, 0.78)], GOLD, bd, {"at": _x(Vector3(0, 0, 0.26)), "seg": 8})
		3:                                          # a bell
			_tube([Vector3(0, -0.1, 0), Vector3(0, 0.18, 0)], [0.035, 0.035], WOOD, bd, {"steps": 1})
			_lathe([Vector2(0.20, 0.20), Vector2(0.17, 0.26), Vector2(0.12, 0.42), Vector2(0.0, 0.48)], GOLD, bd, {"seg": 12, "both": true})
			_ball(Vector3(0, 0.20, 0), Vector3.ONE * 0.05, DARK_GOLD, bd, Basis(), 7, 5)
	sp = was
	if i == 1 or i == 3:                            # a present in the other arm
		var h := _hand("l", false)
		sp = was * h
		_gift(Vector3(0.10, 0.16, 0.02), Vector3(0.30, 0.34, 0.30), FUR if i == 1 else GREEN, CORD if i == 1 else GOLD, b["handslot.l"])
		sp = was

## The nutcracker: a tall bearskin, a jaw that bites, a drum-major's coat. Mostly plain, as every bishop (owner).
func _fig_nutcracker(b: Dictionary) -> void:
	_doll(b, {"skin": SKIN, "top": PLAIN, "arm": PLAIN, "cuff": TEAM, "glove": FUR, "legs": Color(0.55, 0.55, 0.55, ROBE), "boot": INK, "high": true, "belt": TEAM, "fat": 1.05})
	var hd: int = b["head"]
	_lathe([Vector2(0.0, 1.25), Vector2(0.36, 1.26), Vector2(0.43, 1.36), Vector2(0.45, 1.95), Vector2(0.40, 2.03)], SKIN, hd, {"seg": 18})
	for s in [1.0, -1.0]:
		_ball(Vector3(0.18 * s, 1.80, 0.40), Vector3(0.10, 0.11, 0.06), FUR, hd, Basis(), 9, 6)
		_ball(Vector3(0.17 * s, 1.79, 0.45), Vector3(0.05, 0.06, 0.03), INK, hd, Basis(), 7, 5)
		_tube([Vector3(0.06 * s, 1.93, 0.45), Vector3(0.20 * s, 1.97, 0.43), Vector3(0.32 * s, 1.92, 0.34)], [0.03, 0.035, 0.01], INK, hd, {"sides": 6})
		_ball(Vector3(0.28 * s, 1.63, 0.35), Vector3(0.08, 0.07, 0.04), Color(0.95, 0.45, 0.40, KEEP), hd, Basis(), 8, 5)
		_tube([Vector3(0.02, 1.60, 0.47), Vector3(0.17 * s, 1.58, 0.48), Vector3(0.36 * s, 1.68, 0.38)], [0.05, 0.055, 0.0], INK, hd, {"sides": 6})      # moustache
	_ball(Vector3(0, 1.68, 0.48), Vector3(0.07, 0.07, 0.08), _dim(SKIN, 0.95), hd, Basis(), 8, 5)
	_block(Vector3(0, 1.43, 0.42), Vector3(0.34, 0.20, 0.09), CORD, hd)                         # the jaw, full of teeth
	_block(Vector3(0, 1.47, 0.465), Vector3(0.29, 0.11, 0.03), FUR, hd)
	for k in 4:
		_block(Vector3(-0.09 + 0.06 * k, 1.47, 0.482), Vector3(0.008, 0.11, 0.01), INK, hd)
	for k in 5:                                     # a white beard under it
		var x := -0.16 + 0.08 * k
		_tube([Vector3(x, 1.36, 0.42), Vector3(x * 1.1, 1.22, 0.45), Vector3(x * 0.7, 1.05 + absf(x) * 0.6, 0.46)], [0.055, 0.06, 0.0], FUR, hd, {"sides": 6, "steps": 2})
	_lathe([Vector2(0.49, 1.98), Vector2(0.52, 2.02), Vector2(0.50, 2.34), Vector2(0.55, 2.62), Vector2(0.48, 2.70), Vector2(0.0, 2.73)], PLAIN, hd, {"seg": 18})
	_hoop(0.505, 2.02, 0.045, TEAM, hd, {"seg": 18, "tall": 1.6})
	_lathe([Vector2(0.50, 1.99), Vector2(0.70, 1.95), Vector2(0.70, 1.98), Vector2(0.50, 2.03)], INK, hd, {"arc": [-55.0, 55.0], "seg": 10, "both": true})
	_ball(Vector3(0, 2.32, 0.50), Vector3(0.13, 0.16, 0.04), GOLD, hd, Basis(), 9, 6)
	_tube([Vector3(0, 2.50, 0.53), Vector3(0, 2.85, 0.55), Vector3(0, 3.05, 0.46)], [0.07, 0.10, 0.02], TEAM, hd, {"sides": 8})
	_tube([Vector3(-0.28, 2.30, 0.44), Vector3(0, 2.14, 0.54), Vector3(0.28, 2.30, 0.44)], [0.02, 0.02, 0.02], GOLD, hd, {"sides": 5})
	for r in 3:                                     # frogging on the chest
		var y := 0.70 + 0.14 * r
		_tube([Vector3(-0.19, y, 0.245), Vector3(0, y - 0.02, 0.29), Vector3(0.19, y, 0.245)], [0.022, 0.026, 0.022], TEAM, b["chest"], {"sides": 5})
		_ball(Vector3(0, y - 0.02, 0.31), Vector3.ONE * 0.035, GOLD, b["chest"], Basis(), 7, 4)
	for s in [["l", 1.0], ["r", -1.0]]:             # epaulettes
		_lathe([Vector2(0.17, -0.05), Vector2(0.18, 0.0), Vector2(0.10, 0.05), Vector2(0.0, 0.06)], GOLD, b["upperarm." + s[0]], {"at": _x(Vector3(0.29 * s[1], 1.22, 0), Vector3(0, 0, -0.2 * s[1])), "seg": 10})
	var was := sp
	sp = sp * _hand("r", true)                      # a baton with a nut on it
	_tube([Vector3(0, -0.35, 0), Vector3(0, 0.95, 0)], [0.04, 0.035], GOLD, b["handslot.r"], {"steps": 1})
	_ball(Vector3(0, 1.08, 0), Vector3(0.14, 0.17, 0.14), Color(0.62, 0.40, 0.20, KEEP), b["handslot.r"], Basis(), 10, 7)
	_hoop(0.145, 0.0, 0.02, Color(0.45, 0.28, 0.13, KEEP), b["handslot.r"], {"at": Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 1.08, 0)), "seg": 12})
	sp = was

## The bag of toys that walks.
func _fig_toybag(b: Dictionary, at: Dictionary) -> void:
	var sack := TEAM
	var ch: int = b["chest"]
	var hd: int = b["head"]
	_lathe([Vector2(0.0, 0.26), Vector2(0.40, 0.27), Vector2(0.58, 0.44), Vector2(0.64, 0.75), Vector2(0.58, 1.08), Vector2(0.42, 1.34), Vector2(0.38, 1.42), Vector2(0.50, 1.58), Vector2(0.56, 1.64), Vector2(0.50, 1.60), Vector2(0.0, 1.50)], sack,
		[b["hips"], b["hips"], b["hips"], ch, ch, ch, hd, hd, hd, hd, hd], {"seg": 20, "folds": [8, 0.05]})
	_hoop(0.39, 1.40, 0.05, GOLD, hd, {"seg": 18})
	_ball(Vector3(0, 1.38, 0.44), Vector3(0.09, 0.08, 0.06), GOLD, hd, Basis(), 8, 5)
	for s in [1.0, -1.0]:
		_tube([Vector3(0.03 * s, 1.37, 0.46), Vector3(0.14 * s, 1.24, 0.56), Vector3(0.12 * s, 1.08, 0.64)], [0.03, 0.03, 0.03], GOLD, hd, {"sides": 6})
		_ball(Vector3(0.17 * s, 0.98, 0.57), Vector3(0.115, 0.14, 0.07), FUR, ch, Basis(), 10, 6)                 # its eyes
		_ball(Vector3(0.16 * s, 0.97, 0.625), Vector3(0.055, 0.07, 0.03), INK, ch, Basis(), 8, 5)
	_block(Vector3(0.10, 0.60, 0.60), Vector3(0.24, 0.24, 0.04), TEAM_DARK, ch, Basis(Vector3.BACK, 0.15))             # a patch
	# what looks out of it
	_gift(Vector3(-0.24, 1.80, 0.10), Vector3(0.36, 0.36, 0.36), GREEN, GOLD, hd, Basis(Vector3.UP, 0.4) * Basis(Vector3.BACK, 0.15))
	_gift(Vector3(0.05, 1.78, -0.24), Vector3(0.34, 0.42, 0.30), FUR, CORD, hd, Basis(Vector3.UP, -0.3))
	var fur := Color(0.62, 0.40, 0.22, KEEP)
	_ball(Vector3(0.24, 1.84, 0.14), Vector3(0.21, 0.20, 0.19), fur, hd, Basis(), 11, 7)                                # a bear
	_ball(Vector3(0.24, 1.79, 0.31), Vector3(0.09, 0.07, 0.06), _dim(fur, 1.4), hd, Basis(), 8, 5)
	_ball(Vector3(0.24, 1.82, 0.365), Vector3(0.035, 0.025, 0.02), INK, hd, Basis(), 6, 4)
	for s in [1.0, -1.0]:
		_ball(Vector3(0.24 + 0.15 * s, 2.01, 0.12), Vector3(0.08, 0.08, 0.05), fur, hd, Basis(), 8, 5)
		_ball(Vector3(0.24 + 0.075 * s, 1.88, 0.315), Vector3.ONE * 0.026, INK, hd, Basis(), 6, 4)
	var was := sp
	sp = sp * _x(Vector3(-0.08, 1.45, 0.24), Vector3(0.1, 1.2, 0.25))
	_cane(0.0, 0.72, 0.045, hd)
	sp = was
	_ball(Vector3(0.30, 1.72, -0.20), Vector3.ONE * 0.17, GOLD, hd, Basis(), 10, 7)
	_limbs(b, at, TEAM, TEAM_DARK, FUR)

func _fig_mrs_claus(b: Dictionary) -> void:
	_doll(b, {"skin": PINK, "top": TEAM, "arm": TEAM, "cuff": FUR, "glove": FUR, "legs": INK, "fat": 1.06})
	_face(b, "Rogue", PINK, Color(1.25, 1.25, 1.25))
	_dress(b, TEAM, 0.68, FUR, FUR)
	_hoop(0.27, 1.18, 0.11, FUR, b["chest"], {"seg": 16})
	_hoop(0.32, 0.72, 0.045, GOLD, b["hips"], {"seg": 16})
	_puffs(b, TEAM, 0.16)
	var hd: int = b["head"]
	_ball(Vector3(0, 2.28, -0.24), Vector3(0.24, 0.20, 0.22), FUR, hd, Basis(), 11, 7)             # her bun, holly in it
	for k in 3:
		_ball(Vector3(-0.06 + 0.06 * k, 2.44 - 0.02 * (k % 2), -0.10), Vector3.ONE * 0.05, CORD, hd, Basis(), 7, 5)
	for s in [1.0, -1.0]:
		_tube([Vector3(0.08 * s, 2.42, -0.12), Vector3(0.20 * s, 2.50, -0.12), Vector3(0.33 * s, 2.46, -0.12)], [0.03, 0.07, 0.0], GREEN, hd, {"sides": 6, "steps": 2, "flat": 0.4})
		_hoop(0.13, 0.0, 0.018, GOLD, hd, {"at": Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.20 * s, 1.72, 0.56)), "seg": 14})      # spectacles
		_tube([Vector3(0.33 * s, 1.73, 0.55), Vector3(0.53 * s, 1.75, 0.20)], [0.014, 0.014], GOLD, hd, {"steps": 1, "sides": 5})
	_tube([Vector3(-0.07, 1.74, 0.58), Vector3(0.07, 1.74, 0.58)], [0.014, 0.014], GOLD, hd, {"steps": 1, "sides": 5})
	_crown_queen(hd, 1.04)
	_puff_wand(b)

func _fig_santa(b: Dictionary) -> void:
	_doll(b, {"skin": PINK, "top": TEAM, "arm": TEAM, "cuff": FUR, "glove": INK, "legs": TEAM, "boot": INK, "high": true, "belt": INK, "fat": 1.38})
	_face(b, "Barbarian", PINK, Color(1.3, 1.3, 1.3))
	_long_beard(b, FUR, 0.62)
	_lathe([Vector2(0.50, 0.30), Vector2(0.49, 0.42), Vector2(0.44, 0.56)], TEAM, b["hips"], {"seg": 18, "both": true, "deep": 0.9})
	_hoop(0.50, 0.30, 0.07, FUR, b["hips"], {"seg": 18, "deep": 0.9})
	_tube([Vector3(0, 1.10, 0.28), Vector3(0, 0.80, 0.385), Vector3(0, 0.34, 0.44)], [0.06, 0.065, 0.065], FUR, b["spine"], {"up": Vector3.BACK, "flat": 0.45})
	_mantle(b, TEAM, FUR, 1.17)
	_hoop(0.31, 1.19, 0.13, FUR, b["chest"], {"seg": 18})
	_pointed_hat(b, TEAM, FUR, 0.17)
	_crown_ring(b["head"], _x(Vector3(0, 2.03, -0.02)), 0.52, 0.30, 8, GOLD, FUR)
	var was := sp
	sp = sp * _hand("r", true)
	_cane(-0.75, 1.15, 0.075, b["handslot.r"])
	sp = was

## The other side's king: Krampus, who comes for those who were not good.
func _fig_krampus(b: Dictionary) -> void:
	var fur := Color(0.20, 0.14, 0.13, KEEP)
	_doll(b, {"skin": Color(0.42, 0.30, 0.28, KEEP), "top": fur, "arm": fur, "glove": Color(0.42, 0.30, 0.28, KEEP), "legs": fur, "boot": INK, "belt": WOOD, "fat": 1.15})
	_face(b, "Barbarian", Color(0.52, 0.36, 0.33, KEEP), Color(0.14, 0.11, 0.12))
	var hd: int = b["head"]
	for i in 46:                                    # shaggy all over
		var a := i * 2.39996
		var y := 0.48 + 0.68 * (i % 23) / 22.0
		var r := 0.34 if y < 0.95 else 0.29
		var d := Vector3(sin(a), 0, cos(a) * 0.85)
		_tube([d * r + Vector3(0, y, 0), d * (r + 0.08) + Vector3(0, y - 0.08, 0), d * (r + 0.05) + Vector3(0, y - 0.18, 0)], [0.07, 0.06, 0.0], _dim(fur, 1.25 if i % 3 else 1.7), b["chest"] if y > 0.8 else b["hips"], {"sides": 5, "steps": 1})
	_long_beard(b, fur, 0.55)
	_mantle(b, TEAM, _dim(fur, 1.3))
	_hoop(0.33, 1.17, 0.14, _dim(fur, 1.5), b["chest"], {"seg": 18})
	_horns([Vector3(0.28, 2.15, 0.20), Vector3(0.44, 2.55, 0.26), Vector3(0.62, 2.95, 0.02), Vector3(0.64, 3.10, -0.42), Vector3(0.54, 2.86, -0.72)], [0.17, 0.16, 0.13, 0.085, 0.0], hd, Color(0.62, 0.54, 0.44, KEEP), 3)
	_crown_ring(hd, _x(Vector3(0, 1.98, -0.01)), 0.53, 0.20, 7, IRON, SHINE)
	_tube([Vector3(0, 1.45, 0.53), Vector3(0, 1.32, 0.72), Vector3(0.03, 1.05, 0.76), Vector3(0.10, 0.90, 0.86)], [0.06, 0.075, 0.07, 0.01], Color(0.85, 0.10, 0.12, KEEP), hd, {"flat": 0.4, "up": Vector3.BACK, "sides": 7})      # the tongue
	for k in 11:                                    # a chain across the chest, and bells
		var u := k / 10.0
		var p := Vector3(lerpf(0.30, -0.33, u), lerpf(1.12, 0.60, u), 0.34 + 0.06 * sin(u * PI))
		_hoop(0.045, 0.0, 0.016, IRON, b["chest"], {"at": Transform3D(Basis(Vector3.BACK, 0.7) * Basis(Vector3.RIGHT, PI * 0.5 * (k % 2)), p), "seg": 7})
	for k in 3:
		_ball(Vector3(-0.16 + 0.16 * k, 0.44, 0.40), Vector3.ONE * 0.075, GOLD, b["hips"], Basis(), 8, 5)
	var was := sp
	sp = sp * _hand("r", true)                      # a bundle of birch twigs
	_tube([Vector3(0, -0.30, 0), Vector3(0, 0.30, 0)], [0.06, 0.08], WOOD, b["handslot.r"], {"steps": 1})
	_hoop(0.085, 0.22, 0.025, TEAM, b["handslot.r"], {"seg": 8, "tall": 2.0})
	for k in 9:
		var a := k * 2.4
		var s := 0.05 + 0.02 * (k % 3)
		_tube([Vector3(sin(a) * s, 0.25, cos(a) * s), Vector3(sin(a) * s * 2.6, 0.75, cos(a) * s * 2.6), Vector3(sin(a + 0.4) * s * 4.6, 1.15 + 0.1 * (k % 3), cos(a + 0.4) * s * 4.6)], [0.03, 0.022, 0.004], _dim(WOOD, 0.9 + 0.1 * (k % 4)), b["handslot.r"], {"sides": 5, "steps": 2})
	sp = was

func _fig_ice_queen(b: Dictionary) -> void:
	_doll(b, {"skin": Color(0.72, 0.84, 0.95, KEEP), "top": ICE, "arm": ICE, "cuff": TEAM, "legs": ICE})
	_face(b, "Rogue", Color(0.72, 0.84, 0.95, KEEP), Color(1.15, 1.25, 1.35))
	_dress(b, TEAM, 0.68, ICE, ICE)
	_puffs(b, ICE, 0.14)
	_mantle(b, TEAM_DARK, ICE, 1.18)
	for i in 9:                                     # a collar of icicles
		var a := lerpf(1.35, TAU - 1.35, i / 8.0)
		var d := Vector3(sin(a), 0, cos(a))
		_spike(d * 0.30 + Vector3(0, 1.10, 0), d * 0.66 + Vector3(0, 1.48 + 0.10 * (i % 2), 0), 0.075, ICE, b["chest"], 5)
	var hd: int = b["head"]
	_hoop(0.53, 2.0, 0.035, Color(0.85, 0.95, 1.0, KEEP), hd, {"seg": 18, "tall": 1.6})
	for i in 11:                                    # her crown grows like ice
		var a := TAU * i / 11.0
		var d := Vector3(sin(a), 0, cos(a))
		var tall := 0.34 + 0.44 * pow(maxf(cos(a * 0.5), 0.0), 2.0) + 0.10 * (i % 2)
		_spike(d * 0.50 + Vector3(0, 1.98, 0), d * 0.68 + Vector3(0, 2.02 + tall, 0), 0.085, SHINE if i % 3 == 0 else ICE, hd, 5)
	var was := sp
	sp = sp * _hand("r", true)                      # a staff with a snow crystal
	_tube([Vector3(0, -0.70, 0), Vector3(0, 1.0, 0)], [0.04, 0.03], ICE, b["handslot.r"], {"steps": 1, "sides": 6})
	for k in 6:
		var a := TAU * k / 6.0
		var d := Vector3(0, cos(a), sin(a))
		var q := Vector3(0, -sin(a), cos(a))
		var c := Vector3(0, 1.28, 0)
		_tube([c, c + d * 0.30], [0.03, 0.018], SHINE, b["handslot.r"], {"steps": 1, "sides": 5})
		for s in [1.0, -1.0]:
			_tube([c + d * 0.17, c + d * 0.26 + q * 0.09 * s], [0.018, 0.012], SHINE, b["handslot.r"], {"steps": 1, "sides": 5})
	sp = was

# ---------- gods and monsters ----------

func _round_shield(b: Dictionary, field: Color, mark: int) -> void:
	var was := sp
	sp = sp * _hand("l", false) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, 0.06))      # its y looks out
	var bd: int = b["handslot.l"]
	_lathe([Vector2(0.44, -0.02), Vector2(0.46, 0.02), Vector2(0.38, 0.05), Vector2(0.20, 0.10), Vector2(0.0, 0.12)], field, bd, {"seg": 20, "both": true})
	_hoop(0.43, 0.01, 0.035, BRONZE, bd, {"seg": 20})
	match mark:
		0:
			_ball(Vector3(0, 0.11, 0), Vector3(0.12, 0.05, 0.12), BRONZE, bd, Basis(), 10, 5)
		1:                                          # a sun
			_ball(Vector3(0, 0.10, 0), Vector3(0.11, 0.04, 0.11), GOLD, bd, Basis(), 10, 5)
			for k in 8:
				var a := TAU * k / 8.0
				_spike(Vector3(sin(a) * 0.13, 0.105, cos(a) * 0.13), Vector3(sin(a) * 0.29, 0.085, cos(a) * 0.29), 0.035, GOLD, bd, 5)
		2:                                          # a lightning bolt
			for q in [[Vector3(0.07, 0.10, -0.24), Vector3(-0.07, 0.125, 0.0)], [Vector3(-0.07, 0.125, 0.0), Vector3(0.08, 0.125, -0.02)], [Vector3(0.08, 0.125, -0.02), Vector3(-0.05, 0.10, 0.25)]]:
				_tube(q, [0.035, 0.035], GOLD, bd, {"steps": 1, "sides": 5})
	sp = was

func _bronze_helm(b: Dictionary, metal: Color, crest: Color, across: bool) -> void:
	var hd: int = b["head"]
	_lathe([Vector2(0.585, 1.84), Vector2(0.60, 1.90), Vector2(0.575, 2.08), Vector2(0.45, 2.25), Vector2(0.22, 2.35), Vector2(0.0, 2.37)], metal, hd, {"seg": 20, "at": _x(Vector3(0, 0, -0.01))})
	_hoop(0.59, 1.87, 0.03, _dim(metal, 0.8), hd, {"seg": 20, "at": _x(Vector3(0, 0, -0.01))})
	_lathe([Vector2(0.62, 1.32), Vector2(0.59, 1.52), Vector2(0.59, 1.88)], metal, hd, {"arc": [82.0, 278.0], "seg": 14, "both": true})
	for s in [1.0, -1.0]:
		_lathe([Vector2(0.56, 1.34), Vector2(0.60, 1.50), Vector2(0.60, 1.88)], _dim(metal, 0.92), hd, {"arc": [44.0 * s, 84.0 * s] if s > 0 else [-84.0, -44.0], "seg": 5, "both": true})
	_tube([Vector3(0, 1.90, 0.59), Vector3(0, 1.72, 0.61), Vector3(0, 1.60, 0.58)], [0.06, 0.05, 0.02], metal, hd, {"up": Vector3.BACK, "flat": 0.5})
	for i in 13:                                    # the crest
		var a := lerpf(-1.25, 1.25, i / 12.0) if across else lerpf(1.0, -1.9, i / 12.0)
		var d := Vector3(sin(a), cos(a), 0) if across else Vector3(0, cos(a), sin(a))
		_tube([Vector3(0, 1.82, 0) + d * 0.50, Vector3(0, 1.82, 0) + d * 0.72, Vector3(0, 1.82, 0) + d * 0.86], [0.085, 0.095, 0.05], crest if i % 2 else _dim(crest, 0.8), hd, {"sides": 6, "steps": 1})

func _skirt_of_strips(b: Dictionary, c: Color, stud: Color) -> void:
	for i in 12:
		var a := TAU * i / 12.0
		var turn := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, -0.25)
		_block(Basis(Vector3.UP, a) * Vector3(0, 0.37, 0.355), Vector3(0.155, 0.27, 0.03), c if i % 2 else _dim(c, 0.8), b["hips"], turn)
		_ball(Basis(Vector3.UP, a) * Vector3(0, 0.27, 0.40), Vector3(0.03, 0.03, 0.02), stud, b["hips"], turn, 6, 4)

## Men at arms with big round shields; the other side's are long dead.
func _fig_hoplite(b: Dictionary, i: int, dead: bool) -> void:
	var bone := Color(0.85, 0.85, 0.85, METAL)
	var metal := BRONZE if not dead else Color(0.34, 0.42, 0.36, KEEP)
	worn = 0.35 if not dead else 1.0
	shade = [0.0, 0.8, -0.8][i]
	_doll(b, {"skin": [PINK, TAN, BROWN][i] if not dead else bone, "top": metal, "arm": TEAM, "short": true, "legs": TEAM, "shorts": true, "sock": metal, "boot": WOOD})
	if dead:
		_skull(b, 2.0)
	else:
		_face(b, ["Knight", "Ranger", "Barbarian"][i], [PINK, TAN, BROWN][i], [Color(0.4, 0.25, 0.15), BLACK_HAIR, BLACK_HAIR][i])
	_skirt_of_strips(b, TEAM, metal)
	for s in [1.0, -1.0]:                           # a breastplate has a shape
		_ball(Vector3(0.12 * s, 0.98, 0.20), Vector3(0.13, 0.10, 0.09), _dim(metal, 1.08), b["chest"], Basis(), 9, 6)
	if not (dead and i == 1):
		_bronze_helm(b, metal, TEAM, i == 2)
	else:                                           # this one lost it; a strip of cloth round the skull
		_hoop(0.50, 1.98, 0.04, TEAM, b["head"], {"seg": 16, "tall": 2.0, "at": _x(Vector3(0, 0, 0), Vector3(0, 0, 0.08))})
	_lathe([Vector2(0.40, 0.55), Vector2(0.40, 0.95), Vector2(0.27, 1.20)], TEAM, [b["spine"], b["chest"], b["chest"]], {"arc": [112.0, 248.0], "seg": 10, "both": true, "folds": [7, 0.08]})      # short cloak
	_round_shield(b, TEAM, i if not dead else 0)
	var was := sp
	sp = sp * _hand("r", true)
	if i == 1 and dead:
		_tube([Vector3(0, -0.5, 0), Vector3(0, 0.75, 0)], [0.035, 0.03], WOOD, b["handslot.r"], {"steps": 1, "sides": 6})      # its spear is broken
	else:
		_tube([Vector3(0, -0.75, 0), Vector3(0, 1.15, 0)], [0.035, 0.03], WOOD, b["handslot.r"], {"steps": 1, "sides": 6})
		_tube([Vector3(0, 1.10, 0), Vector3(0, 1.22, 0), Vector3(0, 1.48, 0)], [0.04, 0.085, 0.0], metal, b["handslot.r"], {"up": Vector3.BACK, "flat": 0.35, "steps": 1, "sides": 6})
	sp = was

func _hood(b: Dictionary, c: Color, edge: Color) -> void:
	_lathe([Vector2(0.44, 1.18), Vector2(0.60, 1.42), Vector2(0.645, 1.75), Vector2(0.58, 2.08), Vector2(0.34, 2.32), Vector2(0.0, 2.40)], c, b["head"], {"arc": [46.0, 314.0], "seg": 18, "both": true})
	for s in [1.0, -1.0]:
		var pts: Array = [Vector2(0.44, 1.18), Vector2(0.60, 1.42), Vector2(0.645, 1.75), Vector2(0.58, 2.08), Vector2(0.34, 2.32), Vector2(0.0, 2.41)].map(func(p): return Vector3(sin(0.803) * p.x * s, p.y, cos(0.803) * p.x))
		_tube(pts, [0.035, 0.04, 0.045, 0.045, 0.04, 0.03], edge, b["head"], {"sides": 6})

func _laurel(bind: int, c: Color, r: float = 0.545, y: float = 1.98) -> void:
	for s in [1.0, -1.0]:
		for i in 9:
			var a: float = (0.25 + i * 0.31) * s
			var d := Vector3(sin(a), 0, cos(a))
			var t := Vector3(-cos(a) * s, 0, sin(a) * s)       # the leaves point to the brow
			for up in [0.55, -0.25]:
				_tube([d * r + Vector3(0, y, 0), d * (r + 0.05) + t * 0.09 + Vector3(0, y + 0.09 * up, 0), d * (r + 0.04) + t * 0.19 + Vector3(0, y + 0.19 * up, 0)], [0.02, 0.06, 0.0], c, bind, {"up": d, "flat": 0.35, "sides": 6, "steps": 1})

## The gods' bishop: an oracle with a fire bowl. The monsters': the ferryman, a skull in a hood, with his lantern.
func _fig_oracle(b: Dictionary, dark: bool) -> void:
	_doll(b, {"skin": TAN if not dark else Color(0.85, 0.85, 0.85, METAL), "top": PLAIN, "arm": PLAIN, "cuff": TEAM, "legs": PLAIN})
	_skirts(b)
	for s in [["l", 1.0], ["r", -1.0]]:             # wide sleeves
		_tube([Vector3(0.40 * s[1], 1.10, 0), Vector3(0.74 * s[1], 1.04, 0)], [0.13, 0.20], PLAIN, b["lowerarm." + s[0]], {"steps": 1, "sides": 10})
		_hoop(0.185, 0.0, 0.025, TEAM, b["lowerarm." + s[0]], {"at": Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.74 * s[1], 1.04, 0)), "seg": 12})
	if dark:
		_skull(b, 1.95)
	else:
		_face(b, "Rogue", TAN, BLACK_HAIR)
		_laurel(b["head"], GOLD, 0.60, 2.02)
	_hood(b, Color(0.72, 0.72, 0.72, ROBE), TEAM)
	var was := sp
	sp = sp * _hand("r", true)
	var bd: int = b["handslot.r"]
	_tube([Vector3(0, -0.80, 0), Vector3(0, 0.95, 0)], [0.045, 0.04], GOLD if not dark else WOOD, bd, {"steps": 1})
	if dark:
		_tube([Vector3(0, 0.92, 0), Vector3(0, 1.12, 0.12), Vector3(0, 1.10, 0.34), Vector3(0, 0.98, 0.40)], [0.04, 0.035, 0.03, 0.02], WOOD, bd, {"sides": 6})
		_lathe([Vector2(0.0, 0.58), Vector2(0.13, 0.58), Vector2(0.13, 0.62), Vector2(0.09, 0.63)], IRON, bd, {"at": _x(Vector3(0, 0, 0.40)), "seg": 8})
		_ball(Vector3(0, 0.75, 0.40), Vector3(0.11, 0.14, 0.11), SHINE, bd, Basis(), 9, 6)
		_lathe([Vector2(0.15, 0.87), Vector2(0.05, 0.98), Vector2(0.0, 1.0)], IRON, bd, {"at": _x(Vector3(0, 0, 0.40)), "seg": 8})
	else:
		_lathe([Vector2(0.05, 0.92), Vector2(0.20, 1.02), Vector2(0.25, 1.14), Vector2(0.20, 1.12), Vector2(0.0, 1.06)], GOLD, bd, {"seg": 14})
		for k in 6:
			var a := k * 2.4
			var r := 0.0 if k == 0 else 0.10
			_tube([Vector3(sin(a) * r, 1.08, cos(a) * r), Vector3(sin(a) * r * 1.4, 1.25, cos(a) * r * 1.4), Vector3(sin(a) * r * 0.4, 1.62 if k == 0 else 1.42, cos(a) * r * 0.4)], [0.08, 0.10, 0.0], SHINE, bd, {"sides": 6, "steps": 2})
	sp = was

## A temple on legs; `ruin`: cracked columns, half a roof, ivy.
func _fig_temple(b: Dictionary, at: Dictionary, ruin: bool) -> void:
	var stone := Color(0.95, 0.95, 0.95, METAL) if not ruin else Color(0.85, 0.85, 0.85, METAL)
	var low := _dim(stone, 0.78)
	worn = 0.0 if not ruin else 0.9
	for k in 3:
		_block(Vector3(0, 0.27 + 0.075 * k, 0), Vector3(1.28 - 0.12 * k, 0.075, 1.16 - 0.12 * k), stone if k % 2 else low, b["hips"])
	_block(Vector3(0, 0.98, -0.04), Vector3(0.62, 1.02, 0.54), _dim(stone, 0.55), b["chest"])
	var spots := []
	for x in [-0.44, -0.15, 0.15, 0.44]:
		spots.append(Vector3(x, 0, 0.40))
		spots.append(Vector3(x, 0, -0.40))
	for z in [-0.13, 0.13]:
		spots.append(Vector3(0.44, 0, z))
		spots.append(Vector3(-0.44, 0, z))
	for k in spots.size():
		var p: Vector3 = spots[k]
		var top: float = 1.42 if not ruin or k not in [0, 5, 9] else [0.95, 0.80, 1.05][[0, 5, 9].find(k)]
		_lathe([Vector2(0.095, 0.47), Vector2(0.085, 0.53), Vector2(0.078, 0.60), Vector2(0.066, top - 0.06), Vector2(0.066, top)], stone, b["chest"], {"at": _x(p), "seg": 12, "folds": [6, 0.05]})
		if top > 1.4:
			_block(p + Vector3(0, 1.43, 0), Vector3(0.19, 0.06, 0.19), low, b["chest"])
	var hd: int = b["head"]
	var was := sp
	if ruin:
		sp = sp * _x(Vector3(0.05, 0.0, 0), Vector3(0.0, 0, -0.07))
	_block(Vector3(0, 1.54, 0), Vector3(1.16, 0.16, 1.04), stone, hd)
	_block(Vector3(0, 1.64, 0), Vector3(1.26, 0.05, 1.14), TEAM, hd)
	var peak := 2.10
	for z in [0.54, -0.54]:                         # pediments and the two slopes
		var l := Vector3(-0.63, 1.66, z)
		var r := Vector3(0.63 if not ruin or z < 0 else 0.20, 1.66 if not ruin or z < 0 else 1.66, z)
		var t := Vector3(0, peak, z)
		if z > 0:
			_tri(sp, l, r, t, _dim(stone, 0.9), hd)
		else:
			_tri(sp, r, l, t, _dim(stone, 0.9), hd)
	for s in [1.0, -1.0]:
		var long := 1.16 if not ruin or s < 0 else 0.62
		var turn := Basis(Vector3.BACK, -atan2(peak - 1.66, 0.63) * s)
		_block(Vector3(0.325 * s, 1.90, 0.0 if long > 1.0 else -0.27), Vector3(0.80, 0.07, long), TEAM if s < 0 or not ruin else TEAM_DARK, hd, turn)
	for s in [1.0, -1.0]:                           # two lit eyes in the gable
		if ruin and s > 0:
			continue
		_ball(Vector3(0.15 * s, 1.80, 0.55), Vector3(0.075, 0.06, 0.03), SHINE, hd, Basis(Vector3.BACK, 0.3 * s), 8, 5)
	if not ruin:
		_ball(Vector3(0, 2.18, 0.50), Vector3(0.08, 0.10, 0.06), GOLD, hd, Basis(), 8, 5)
		for s in [1.0, -1.0]:
			_spike(Vector3(0.62 * s, 1.68, 0.54), Vector3(0.70 * s, 1.92, 0.54), 0.06, GOLD, hd, 6)
	sp = was
	_block(Vector3(0, 1.02, 0.44), Vector3(0.24, 0.62, 0.025), TEAM, b["chest"])                                          # a banner between the columns
	_block(Vector3(0, 0.72, 0.445), Vector3(0.25, 0.04, 0.03), GOLD, b["chest"])
	if ruin:
		for k in 16:                                # ivy
			var a := k * 0.9
			_ball(Vector3(-0.44 + 0.035 * k * 0.3, 0.50 + 0.062 * k, 0.40) + Vector3(sin(a) * 0.09, 0, cos(a) * 0.09), Vector3(0.065, 0.045, 0.05), _dim(GREEN, 0.8 + 0.3 * (k % 3)), b["chest"], Basis(), 6, 4)
	_limbs(b, at, stone, low, low)

func _fig_juno(b: Dictionary) -> void:
	_doll(b, {"skin": PINK, "top": FUR, "arm": FUR, "short": true, "legs": FUR})
	_face(b, "Rogue", PINK, Color(0.50, 0.27, 0.12))
	_dress(b, FUR, 0.64, GOLD, TEAM)
	_mantle(b, TEAM, GOLD, 1.15)
	_hoop(0.305, 0.72, 0.05, GOLD, b["hips"], {"seg": 16})
	_tube([Vector3(0.28, 1.18, 0.14), Vector3(0.05, 0.96, 0.31), Vector3(-0.27, 0.74, 0.20)], [0.09, 0.10, 0.07], TEAM, b["chest"], {"up": Vector3.BACK, "flat": 0.3})
	_crown_queen(b["head"], 1.08)
	var was := sp
	sp = sp * _hand("r", true)                      # a sceptre with a peacock's feather
	var bd: int = b["handslot.r"]
	_tube([Vector3(0, -0.60, 0), Vector3(0, 0.95, 0)], [0.04, 0.035], GOLD, bd, {"steps": 1})
	for k in 5:
		var a := (k - 2) * 0.42
		var d := Vector3(0, cos(a), sin(a))
		_tube([Vector3(0, 0.92, 0), Vector3(0, 0.92, 0) + d * 0.28, Vector3(0, 0.92, 0) + d * 0.50], [0.02, 0.07, 0.03], GREEN, bd, {"up": Vector3.RIGHT, "flat": 0.3, "sides": 6})
		_ball(Vector3(0, 0.92, 0) + d * 0.45, Vector3(0.03, 0.085, 0.085), TEAM, bd, Basis(), 8, 5)
		_ball(Vector3(0, 0.92, 0) + d * 0.45, Vector3(0.04, 0.045, 0.045), GOLD, bd, Basis(), 7, 4)
	sp = was

## Medusa: green skin, a nest of snakes, a serpent's tail instead of feet (owner: "especially Medusa").
func _fig_medusa(b: Dictionary) -> void:
	var skin := Color(0.50, 0.72, 0.42, KEEP)
	var scale := Color(0.22, 0.46, 0.27, KEEP)
	_doll(b, {"skin": skin, "top": TEAM, "arm": skin, "short": true, "legs": scale, "boot": scale})
	_face(b, "Rogue", skin, Color(0.13, 0.32, 0.18))
	var hp: int = b["hips"]
	_lathe([Vector2(0.44, 0.10), Vector2(0.42, 0.30), Vector2(0.34, 0.52), Vector2(0.30, 0.74)], TEAM, hp, {"seg": 20, "folds": [9, 0.07], "both": true})
	_hoop(0.31, 0.73, 0.045, GOLD, hp, {"seg": 16})
	_tube([Vector3(0.05, 0.34, 0.0), Vector3(0.10, 0.20, 0.36), Vector3(-0.34, 0.15, 0.42), Vector3(-0.56, 0.14, 0.0), Vector3(-0.28, 0.13, -0.48), Vector3(0.28, 0.12, -0.50), Vector3(0.60, 0.10, -0.12), Vector3(0.62, 0.10, 0.30), Vector3(0.50, 0.22, 0.52)],
		[0.22, 0.19, 0.165, 0.15, 0.135, 0.115, 0.09, 0.06, 0.0], func(a, r): return Color(0.72, 0.76, 0.46, KEEP) if r < 0.2 or r > 0.8 else scale if int(a * 50.0) % 2 else _dim(scale, 1.45), hp, {"sides": 10, "steps": 5})
	for s in [["l", 1.0], ["r", -1.0]]:
		for x in [0.30, 0.66]:
			_hoop(0.10 if x > 0.5 else 0.14, 0.0, 0.025, GOLD, b[("lowerarm." if x > 0.5 else "upperarm.") + s[0]], {"at": Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(x * s[1], 1.10, 0)), "seg": 10})
	_hoop(0.24, 1.18, 0.05, GOLD, b["chest"], {"seg": 16})
	var hd: int = b["head"]
	for i in 17:                                    # the snakes: each another bend, its head looking out
		var y := 1.0 - 0.92 * (i + 0.5) / 17.0
		var a := i * 2.39996
		var d := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		if d.z > 0.62:
			d = Vector3(d.x * 1.3, d.y + 0.35, 0.55).normalized()
		var side := d.cross(Vector3.UP).normalized() * (0.14 if i % 2 else -0.14)
		var root := HEAD + d * 0.44
		var long := 0.50 + 0.12 * (i % 3)
		var lift := Vector3(0, 0.16, 0)
		var tone := scale if i % 2 else Color(0.36, 0.58, 0.28, KEEP)
		var tip := root + d * long + lift + Vector3(0, 0, 0.08)
		_tube([root, root + d * long * 0.35 + side, root + d * long * 0.7 - side + lift * 0.5, tip], [0.085, 0.075, 0.06, 0.05], tone, hd, {"sides": 7, "steps": 3})
		var look := (d + Vector3(0, -0.1, 0.5)).normalized()
		_ball(tip + look * 0.05, Vector3(0.065, 0.05, 0.095), _dim(tone, 1.25), hd, Basis.looking_at(-look), 8, 5)
		for s in [1.0, -1.0]:
			_ball(tip + look * 0.08 + Basis.looking_at(-look) * Vector3(0.045 * s, 0.03, 0), Vector3.ONE * 0.018, SHINE, hd, Basis(), 5, 3)
	_crown_ring(hd, _x(Vector3(0, 1.93, 0.0)), 0.54, 0.26, 9, GOLD, Color(0.9, 0.9, 0.9, CLOTH))
	_knife(b, "handslot.r", 1.1)

func _bolt(a: Vector3, z: Vector3, bd: int, w: float) -> void:      # a flash of lightning from a to z (wide in y-z)
	var d := z - a
	var q := Vector3(0, -d.z, d.y).normalized() * w
	var p := [a, a + d * 0.34 + q * 1.6, a + d * 0.30 - q * 0.9, a + d * 0.68 + q * 1.1, a + d * 0.64 - q * 1.2, z]
	for i in 5:
		_tube([p[i], p[i + 1]], [0.02 if i == 0 else 0.075, 0.0 if i == 4 else 0.075], SHINE, bd, {"steps": 1, "sides": 6, "up": Vector3.RIGHT, "flat": 0.5})

func _fig_jupiter(b: Dictionary) -> void:
	_doll(b, {"skin": PINK, "top": PINK, "arm": PINK, "short": true, "legs": FUR, "boot": GOLD, "fat": 1.08})
	_face(b, "Ranger", PINK, Color(1.25, 1.25, 1.25))
	_long_beard(b, FUR, 0.66)
	_lathe([Vector2(0.48, 0.10), Vector2(0.42, 0.36), Vector2(0.36, 0.60)], FUR, b["hips"], {"seg": 20, "folds": [9, 0.06], "both": true})
	_hoop(0.365, 0.60, 0.05, GOLD, b["hips"], {"seg": 18, "deep": 0.88})
	_tube([Vector3(0.30, 1.20, 0.12), Vector3(0.08, 0.98, 0.33), Vector3(-0.30, 0.66, 0.24)], [0.15, 0.17, 0.12], TEAM, b["chest"], {"up": Vector3.BACK, "flat": 0.3})
	_mantle(b, TEAM, GOLD, 1.08)
	_ball(Vector3(0.28, 1.19, 0.16), Vector3(0.09, 0.09, 0.05), GOLD, b["chest"], Basis(), 9, 6)
	for s in [["l", 1.0], ["r", -1.0]]:
		_tube([Vector3(0.52 * s[1], 1.10, 0), Vector3(0.73 * s[1], 1.10, 0)], [0.115, 0.105], GOLD, b["lowerarm." + s[0]], {"steps": 1, "sides": 10})
	var hd: int = b["head"]
	_laurel(hd, GOLD, 0.55, 1.92)
	_crown_ring(hd, _x(Vector3(0, 1.99, -0.01)), 0.525, 0.46, 9, GOLD, SHINE)
	var was := sp
	sp = sp * _hand("r", true)
	_bolt(Vector3(0, -0.85, 0), Vector3(0, 1.30, 0), b["handslot.r"], 0.10)
	sp = was

func _fig_pluto(b: Dictionary) -> void:
	var skin := Color(0.66, 0.74, 0.82, KEEP)
	_doll(b, {"skin": skin, "top": IRON, "arm": Color(0.4, 0.4, 0.42, METAL), "glove": IRON, "legs": Color(0.4, 0.4, 0.42, METAL), "boot": IRON, "high": true, "belt": GOLD, "fat": 1.08})
	_face(b, "Barbarian", skin, Color(0.10, 0.10, 0.14))
	_long_beard(b, Color(0.11, 0.11, 0.15, KEEP), 0.50)
	_skirt_of_strips(b, IRON, GOLD)
	_mantle(b, TEAM, INK)
	_high_collar(b, TEAM, 0.40)
	_graft(QUAT + "Characters_Skeleton.glb", "Head", Transform3D(Basis.from_scale(Vector3.ONE * 0.62), Vector3(0, 0.98 - 0.97 * 0.62, 0.35)), b["chest"], _bone_paint)      # a skull on the breast
	var hd: int = b["head"]
	_lathe([Vector2(0.55, 1.94), Vector2(0.585, 1.95), Vector2(0.60, 2.10), Vector2(0.55, 2.12)], IRON, hd, {"seg": 20, "both": true})
	for i in 9:                                     # a crown of iron thorns with fire between them
		var a := TAU * i / 9.0
		var d := Vector3(sin(a), 0, cos(a))
		_tube([d * 0.57 + Vector3(0, 2.05, 0), d * 0.70 + Vector3(0, 2.40, 0), d * 0.60 + Vector3(0, 2.80 if i % 2 == 0 else 2.62, 0)], [0.10, 0.07, 0.0], IRON, hd, {"sides": 6, "steps": 2})
		var e := Vector3(sin(a + 0.35), 0, cos(a + 0.35))
		_tube([e * 0.45 + Vector3(0, 2.02, 0), e * 0.48 + Vector3(0, 2.24, 0), e * 0.34 + Vector3(0, 2.52, 0)], [0.10, 0.11, 0.0], SHINE, hd, {"sides": 6, "steps": 2})
	_ball(Vector3(0, 2.02, 0.60), Vector3(0.10, 0.10, 0.04), TEAM, hd, Basis(), 8, 5)
	var was := sp
	sp = sp * _hand("r", true)                      # the two-pronged fork
	var bd: int = b["handslot.r"]
	_tube([Vector3(0, -0.90, 0), Vector3(0, 1.0, 0)], [0.05, 0.045], INK, bd, {"steps": 1})
	_ball(Vector3(0, 1.0, 0), Vector3.ONE * 0.09, GOLD, bd, Basis(), 8, 5)
	for s in [1.0, -1.0]:
		_tube([Vector3(0, 1.0, 0), Vector3(0, 1.10, 0.18 * s), Vector3(0, 1.35, 0.22 * s), Vector3(0, 1.72, 0.17 * s)], [0.055, 0.055, 0.05, 0.0], IRON, bd, {"sides": 7})
	sp = was

# ---------- toy soldiers ----------
# All in one plastic, on a little stand, as they come out of the bag. No army's badges: only a plain star.

func _stand(b: Dictionary) -> void:
	_lathe([Vector2(0.0, 0.0), Vector2(0.50, 0.0), Vector2(0.52, 0.03), Vector2(0.46, 0.055), Vector2(0.0, 0.06)], TEAM_DARK, b["root"], {"seg": 18, "deep": 0.85})

func _helmet(b: Dictionary, c: Color) -> void:
	_lathe([Vector2(0.67, 1.86), Vector2(0.69, 1.89), Vector2(0.60, 1.97), Vector2(0.56, 2.12), Vector2(0.43, 2.28), Vector2(0.20, 2.37), Vector2(0.0, 2.39)], c, b["head"], {"seg": 20, "both": true})
	_hoop(0.595, 1.98, 0.022, _dim(c, 0.7), b["head"], {"seg": 20, "tall": 1.6})
	for s in [1.0, -1.0]:
		_tube([Vector3(0.55 * s, 1.88, 0.05), Vector3(0.46 * s, 1.50, 0.22), Vector3(0.16 * s, 1.28, 0.40)], [0.03, 0.028, 0.028], _dim(c, 0.65), b["head"], {"sides": 5})

func _peaked_cap(b: Dictionary, c: Color) -> void:
	var hd: int = b["head"]
	_lathe([Vector2(0.54, 1.94), Vector2(0.55, 2.08), Vector2(0.72, 2.26), Vector2(0.70, 2.32), Vector2(0.0, 2.40)], c, hd, {"seg": 20, "at": _x(Vector3(0, 0, 0), Vector3(-0.06, 0, 0))})
	_hoop(0.55, 2.01, 0.035, _dim(c, 0.6), hd, {"seg": 20, "tall": 1.7})
	_lathe([Vector2(0.54, 1.96), Vector2(0.82, 1.88), Vector2(0.83, 1.91), Vector2(0.54, 2.01)], _dim(c, 0.5), hd, {"arc": [-52.0, 52.0], "seg": 10, "both": true})
	_five_star(Vector3(0, 2.17, 0.645), 0.11, hd)

func _five_star(at: Vector3, r: float, bind: int) -> void:
	for i in 5:
		var a := TAU * i / 5.0
		var d := Vector3(sin(a), cos(a), 0)
		_tube([at, at + d * r * 0.45, at + d * r], [r * 0.34, r * 0.26, 0.0], FUR, bind, {"up": Vector3.BACK, "flat": 0.35, "steps": 1, "sides": 5})

func _uniform(b: Dictionary, o: Dictionary = {}) -> void:
	_doll(b, {"skin": TEAM, "top": TEAM, "arm": TEAM, "legs": TEAM_DARK, "boot": INK, "high": true, "glove": TEAM, "fat": o.get("fat", 1.0), "cuff": TEAM_DARK})
	_hoop(0.33 * float(o.get("fat", 1.0)), 0.56, 0.035, INK, b["hips"], {"seg": 18, "deep": 0.85, "tall": 1.5})
	for k in 6:                                     # pouches
		var a := lerpf(-1.3, 1.3, k / 5.0)
		_block(Basis(Vector3.UP, a) * Vector3(0, 0.53, 0.34 * float(o.get("fat", 1.0))), Vector3(0.10, 0.12, 0.07), TEAM_DARK, b["hips"], Basis(Vector3.UP, a))

## A rifle along the hand: it points where he points.
func _rifle(b: Dictionary, blade: bool) -> void:
	var was := sp
	sp = sp * _hand("r", false)
	var bd: int = b["handslot.r"]
	_tube([Vector3(0.10, -0.52, 0), Vector3(0.04, -0.28, 0), Vector3(-0.02, -0.02, 0)], [0.085, 0.07, 0.05], INK, bd, {"up": Vector3.RIGHT, "flat": 1.0, "sides": 6})
	_tube([Vector3(-0.03, -0.05, 0), Vector3(-0.03, 0.50, 0)], [0.055, 0.045], INK, bd, {"steps": 1, "sides": 6})
	_tube([Vector3(-0.04, 0.45, 0), Vector3(-0.04, 0.98, 0)], [0.026, 0.024], INK, bd, {"steps": 1, "sides": 6})
	_block(Vector3(-0.10, 0.18, 0), Vector3(0.05, 0.16, 0.05), INK, bd)
	if blade:
		_tube([Vector3(-0.01, 0.92, 0), Vector3(-0.01, 1.32, 0)], [0.035, 0.0], FUR, bd, {"up": Vector3.BACK, "flat": 0.3, "steps": 1, "sides": 5})
	sp = was

func _fig_soldier(b: Dictionary, i: int) -> void:
	_uniform(b)
	_part(["Knight", "Ranger", "Barbarian", "Rogue"][i], "Head", b)
	_helmet(b, TEAM)
	_rifle(b, i == 3)
	match i:
		0:                                          # pack and bedroll
			_block(Vector3(0, 0.90, -0.36), Vector3(0.42, 0.40, 0.20), TEAM_DARK, b["chest"])
			_tube([Vector3(-0.28, 1.15, -0.36), Vector3(0.28, 1.15, -0.36)], [0.09, 0.09], TEAM, b["chest"], {"steps": 1, "sides": 9})
		1:                                          # the radio man
			_block(Vector3(0, 0.92, -0.38), Vector3(0.44, 0.56, 0.24), TEAM_DARK, b["chest"])
			_tube([Vector3(0.16, 1.18, -0.42), Vector3(0.18, 1.75, -0.62), Vector3(0.24, 2.60, -0.72)], [0.022, 0.018, 0.012], INK, b["chest"], {"sides": 5})
			_ball(Vector3(0.24, 2.60, -0.72), Vector3.ONE * 0.04, INK, b["chest"], Basis(), 6, 4)
			for k in 3:
				_ball(Vector3(-0.12 + 0.12 * k, 1.05, -0.51), Vector3(0.04, 0.04, 0.02), FUR, b["chest"], Basis(), 7, 4)
		2:                                          # field glasses on his chest, a spade behind
			for s in [1.0, -1.0]:
				_tube([Vector3(0.075 * s, 0.94, 0.28), Vector3(0.085 * s, 0.92, 0.44)], [0.055, 0.07], INK, b["chest"], {"steps": 1, "sides": 8})
				_tube([Vector3(0.08 * s, 0.98, 0.30), Vector3(0.20 * s, 1.16, 0.22)], [0.02, 0.02], INK, b["chest"], {"steps": 1, "sides": 5})
			_tube([Vector3(0.16, 1.25, -0.34), Vector3(-0.08, 0.66, -0.36)], [0.03, 0.03], INK, b["chest"], {"steps": 1, "sides": 6})
			_block(Vector3(-0.13, 0.55, -0.36), Vector3(0.20, 0.26, 0.05), TEAM_DARK, b["chest"], Basis(Vector3.BACK, -0.39))
		3:                                          # a cape against the rain
			_lathe([Vector2(0.50, 0.50), Vector2(0.44, 0.85), Vector2(0.28, 1.20)], TEAM_DARK, [b["spine"], b["chest"], b["chest"]], {"arc": [95.0, 265.0], "seg": 12, "both": true, "folds": [7, 0.08]})
	_stand(b)
	_plastic()

func _fig_trooper(b: Dictionary) -> void:           # the horseman: a broad hat and a sabre
	_uniform(b)
	_part("Ranger", "Head", b)
	_lathe([Vector2(0.95, 2.00), Vector2(0.97, 2.03), Vector2(0.56, 2.02), Vector2(0.52, 2.30), Vector2(0.38, 2.40), Vector2(0.0, 2.34)], TEAM, b["head"], {"seg": 20, "both": true, "deep": 0.92})
	_hoop(0.545, 2.07, 0.035, TEAM_DARK, b["head"], {"seg": 18, "tall": 1.5})
	_tube([Vector3(0.28, 1.16, 0.20), Vector3(0.0, 0.86, 0.34), Vector3(-0.30, 0.56, 0.24)], [0.05, 0.05, 0.05], FUR, b["chest"], {"up": Vector3.BACK, "flat": 0.4})
	_hoop(0.25, 1.20, 0.07, FUR, b["chest"], {"seg": 14})
	var was := sp
	sp = sp * _hand("r", false)
	var bd: int = b["handslot.r"]
	_tube([Vector3(0, -0.15, 0), Vector3(0, 0.12, 0)], [0.045, 0.045], INK, bd, {"steps": 1})
	_tube([Vector3(0, -0.14, 0), Vector3(0, 0.0, 0.14), Vector3(0, 0.14, 0)], [0.025, 0.03, 0.025], FUR, bd, {"sides": 5})
	_tube([Vector3(0, 0.10, 0), Vector3(0, 0.55, -0.05), Vector3(0, 1.0, -0.02), Vector3(0, 1.30, 0.10)], [0.06, 0.06, 0.05, 0.0], FUR, bd, {"up": Vector3.RIGHT, "flat": 0.3, "sides": 6})
	sp = was
	_plastic()

func _fig_bazooka(b: Dictionary) -> void:
	_uniform(b)
	_part("Barbarian", "Head", b)
	_helmet(b, TEAM)
	var ch: int = b["chest"]
	_tube([Vector3(-0.66, 1.36, -0.80), Vector3(-0.66, 1.36, 0.95)], [0.135, 0.135], FUR, ch, {"steps": 1, "sides": 12})
	_tube([Vector3(-0.66, 1.36, 0.90), Vector3(-0.66, 1.36, 1.12)], [0.15, 0.20], TEAM_DARK, ch, {"steps": 1, "sides": 12})
	_tube([Vector3(-0.66, 1.36, -0.76), Vector3(-0.66, 1.36, -0.98)], [0.15, 0.20], TEAM_DARK, ch, {"steps": 1, "sides": 12})
	_ball(Vector3(-0.66, 1.36, 1.12), Vector3(0.14, 0.14, 0.05), INK, ch, Basis(), 10, 5)
	_block(Vector3(-0.66, 1.55, 0.25), Vector3(0.05, 0.16, 0.10), INK, ch)
	_tube([Vector3(-0.66, 1.24, 0.30), Vector3(-0.66, 1.04, 0.24)], [0.045, 0.04], INK, ch, {"steps": 1})
	_tube([Vector3(-0.28, 1.12, 0.0), Vector3(-0.66, 1.22, 0.0)], [0.12, 0.10], TEAM, ch, {"steps": 1})
	for k in 3:                                     # three more rounds on his back
		_tube([Vector3(-0.16 + 0.16 * k, 0.62, -0.36), Vector3(-0.16 + 0.16 * k, 1.08, -0.36), Vector3(-0.16 + 0.16 * k, 1.26, -0.36)], [0.065, 0.065, 0.0], FUR if k != 1 else TEAM_DARK, ch, {"steps": 1, "sides": 8})
	_stand(b)
	_plastic()

## The lookout: a hut on crossed beams behind sandbags.
func _fig_watchtower(b: Dictionary, at: Dictionary) -> void:
	var ch: int = b["chest"]
	var hd: int = b["head"]
	for r in 2:                                     # sandbags
		for i in 12:
			var a := TAU * (i + 0.5 * r) / 12.0
			_ball(Vector3(sin(a) * 0.50, 0.38 + 0.15 * r, cos(a) * 0.50), Vector3(0.16, 0.09, 0.10), TEAM if (i + r) % 2 else FUR, b["hips"], Basis(Vector3.UP, a), 8, 5)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			_tube([Vector3(0.38 * x, 0.34, 0.36 * z), Vector3(0.30 * x, 1.36, 0.28 * z)], [0.06, 0.055], TEAM_DARK, ch, {"steps": 1, "sides": 6})
	for k in 4:
		var turn := Basis(Vector3.UP, PI * 0.5 * k)
		_tube([turn * Vector3(-0.36, 0.66, 0.33), turn * Vector3(0.31, 1.28, 0.29)], [0.035, 0.035], FUR, ch, {"steps": 1, "sides": 5})
		_tube([turn * Vector3(0.36, 0.66, 0.33), turn * Vector3(-0.31, 1.28, 0.29)], [0.035, 0.035], FUR, ch, {"steps": 1, "sides": 5})
	_block(Vector3(0, 1.38, 0), Vector3(1.06, 0.09, 1.0), FUR, hd)
	for k in 4:
		var turn := Basis(Vector3.UP, PI * 0.5 * k)
		for r in 3:                                 # boards
			_block(turn * Vector3(0, 1.48 + 0.12 * r, 0.44), Vector3(0.92, 0.105, 0.05), TEAM if r % 2 else TEAM_DARK, hd, turn)
	_block(Vector3(0, 1.84, 0), Vector3(0.80, 0.22, 0.74), INK, hd)
	for s in [1.0, -1.0]:
		_ball(Vector3(0.19 * s, 1.86, 0.39), Vector3(0.10, 0.075, 0.04), FUR, hd, Basis(), 9, 5)
		for z in [1.0, -1.0]:
			_tube([Vector3(0.42 * s, 1.42, 0.40 * z), Vector3(0.42 * s, 2.02, 0.40 * z)], [0.04, 0.04], FUR, hd, {"steps": 1, "sides": 6})
	_prism(_x(Vector3(0, 2.00, 0)), Vector2(0.66, 0.62), Vector2(0.12, 0.12), 0.34, 4, TEAM, hd)
	_tube([Vector3(0, 2.30, 0), Vector3(0, 2.78, 0)], [0.025, 0.025], INK, hd, {"steps": 1, "sides": 6})
	_block(Vector3(0.17, 2.66, 0), Vector3(0.32, 0.20, 0.03), FUR, hd)
	_limbs(b, at, TEAM_DARK, TEAM, INK)
	_plastic()

## The ace: leather helmet and goggles, a long scarf, a diadem of wings so that one knows who she is.
func _fig_pilot(b: Dictionary) -> void:
	_uniform(b)
	_part("Rogue", "Head", b)
	var hd: int = b["head"]
	_lathe([Vector2(0.60, 1.60), Vector2(0.61, 1.80), Vector2(0.57, 2.05), Vector2(0.43, 2.24), Vector2(0.20, 2.33), Vector2(0.0, 2.35)], TEAM, hd, {"arc": [58.0, 302.0], "seg": 18, "both": true})
	_lathe([Vector2(0.59, 1.92), Vector2(0.56, 2.07), Vector2(0.42, 2.25), Vector2(0.0, 2.36)], TEAM, hd, {"arc": [-62.0, 62.0], "seg": 12, "both": true})
	for s in [1.0, -1.0]:
		_ball(Vector3(0.59 * s, 1.66, 0.0), Vector3(0.09, 0.15, 0.14), TEAM_DARK, hd, Basis(), 9, 6)
		_ball(Vector3(0.20 * s, 2.02, 0.52), Vector3(0.17, 0.12, 0.08), FUR, hd, Basis(Vector3.RIGHT, -0.35), 11, 6)
		_hoop(0.155, 0.0, 0.03, INK, hd, {"at": Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.35), Vector3(0.20 * s, 2.02, 0.52)), "seg": 14, "deep": 0.75})
		for k in 4:                                 # her wings
			_tube([Vector3(0.10 * s, 2.26, 0.34), Vector3((0.34 + 0.05 * k) * s, 2.34 + 0.11 * k, 0.28), Vector3((0.66 + 0.05 * k) * s, 2.42 + 0.18 * k, 0.16)], [0.05, 0.075, 0.01], FUR, hd, {"up": Vector3.BACK, "flat": 0.35, "sides": 6, "steps": 2})
	_five_star(Vector3(0, 2.34, 0.42), 0.17, hd)
	_crown_ring(hd, _x(Vector3(0, 2.10, 0)), 0.50, 0.32, 9, FUR, FUR)
	_lathe([Vector2(0.56, 0.16), Vector2(0.48, 0.40), Vector2(0.36, 0.58), Vector2(0.33, 0.66)], TEAM, b["hips"], {"arc": [24.0, 336.0], "seg": 18, "both": true, "folds": [8, 0.05]})      # a long coat
	_hoop(0.27, 1.19, 0.10, FUR, b["chest"], {"seg": 16})
	_tube([Vector3(0.10, 1.18, -0.28), Vector3(0.22, 1.12, -0.58), Vector3(0.20, 0.94, -0.84), Vector3(0.34, 0.90, -1.08)], [0.09, 0.11, 0.12, 0.09], FUR, b["chest"], {"up": Vector3.UP, "flat": 0.25})
	var was := sp
	sp = sp * _hand("r", false)                     # a flare pistol
	_tube([Vector3(0.06, -0.06, 0), Vector3(-0.06, 0.04, 0)], [0.05, 0.05], INK, b["handslot.r"], {"steps": 1, "sides": 6})
	_tube([Vector3(-0.08, -0.02, 0), Vector3(-0.08, 0.42, 0)], [0.06, 0.075], INK, b["handslot.r"], {"steps": 1, "sides": 8})
	sp = was
	_stand(b)
	_plastic()

func _fig_general(b: Dictionary) -> void:
	_uniform(b, {"fat": 1.2})
	_part("Ranger", "Head", b)
	_peaked_cap(b, TEAM)
	_crown_ring(b["head"], _x(Vector3(0, 2.34, 0)), 0.44, 0.34, 8, FUR, FUR)
	_mantle(b, TEAM, TEAM_DARK)
	_hoop(0.32, 1.17, 0.11, FUR, b["chest"], {"seg": 18})
	for s in [["l", 1.0], ["r", -1.0]]:
		_lathe([Vector2(0.20, -0.06), Vector2(0.21, 0.0), Vector2(0.11, 0.05), Vector2(0.0, 0.06)], FUR, b["upperarm." + s[0]], {"at": _x(Vector3(0.31 * s[1], 1.23, 0), Vector3(0, 0, -0.2 * s[1])), "seg": 10})
	for r in 2:                                     # rows of medals
		for k in 3:
			var p := Vector3(0.09 + 0.085 * k, 0.98 - 0.12 * r, 0.315 - 0.035 * k)
			_block(p + Vector3(0, 0.03, 0), Vector3(0.05, 0.07, 0.03), INK if k % 2 else FUR, b["chest"])
			_ball(p + Vector3(0, -0.03, 0.01), Vector3(0.035, 0.035, 0.02), FUR, b["chest"], Basis(), 7, 4)
	_tube([Vector3(0.0, 1.56, 0.60), Vector3(0.20, 1.55, 0.58), Vector3(0.40, 1.68, 0.44)], [0.06, 0.07, 0.0], FUR, b["head"], {"sides": 6})
	_tube([Vector3(0.0, 1.56, 0.60), Vector3(-0.20, 1.55, 0.58), Vector3(-0.40, 1.68, 0.44)], [0.06, 0.07, 0.0], FUR, b["head"], {"sides": 6})
	var was := sp
	sp = sp * _hand("r", true)                      # the baton
	_tube([Vector3(0, -0.35, 0), Vector3(0, 0.70, 0)], [0.065, 0.065], TEAM_DARK, b["handslot.r"], {"steps": 1, "sides": 9})
	for y in [-0.35, 0.70]:
		_ball(Vector3(0, y, 0), Vector3.ONE * 0.10, FUR, b["handslot.r"], Basis(), 9, 6)
	sp = was
	_stand(b)
	_plastic()
