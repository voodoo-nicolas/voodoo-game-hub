extends RefCounted

## Evolution: one little vector icon per trait of the evolution tree (2026-12-13: the tree used to be plain
## circles). Everything is drawn around the origin inside about 18 units, so the caller sets the place and the
## size with `draw_set_transform`. Abilities use the same pictures as their buttons (evolution_controls.gd
## `_icon_on`), body plans are drawn as the animal itself (evolution_art.gd PLAN_LOOK).

const Art = preload("res://scripts/games/evolution/evolution_art.gd")

## Abilities: the picture on the ability button, drawn 0.8 x (the buttons are bigger than a tree node).
const ABILITY_SCALE := 0.8

static func _line(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, w: float = 3.0) -> void:
	ci.draw_line(a, b, col, w, true)

static func _wave(ci: CanvasItem, from: Vector2, to: Vector2, amp: float, waves: float, col: Color, w: float = 3.0) -> void:
	var pts := PackedVector2Array()
	var side := (to - from).orthogonal().normalized()
	for i in 13:
		var f := float(i) / 12.0
		pts.append(from.lerp(to, f) + side * sin(f * TAU * waves) * amp)
	Art.strip(ci, pts, col, w, true)

static func _eye(ci: CanvasItem, c: Vector2, r: float, col: Color, pupil: Color = Color(0.05, 0.07, 0.12)) -> void:
	Art.disc(ci, c, r, col)
	Art.disc(ci, c, r * 0.5, pupil)
	Art.disc(ci, c + Vector2(-r * 0.2, -r * 0.25), r * 0.18, Color(1, 1, 1, col.a))

static func _heart(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	Art.disc(ci, c + Vector2(-r * 0.48, -r * 0.25), r * 0.55, col)
	Art.disc(ci, c + Vector2(r * 0.48, -r * 0.25), r * 0.55, col)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.98, 0.0), c + Vector2(r * 0.98, 0.0), c + Vector2(0.0, r * 1.05)]), col)

static func _drop(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	Art.disc(ci, c + Vector2(0.0, r * 0.3), r * 0.7, col)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.62, r * 0.05), c + Vector2(r * 0.62, r * 0.05), c + Vector2(0.0, -r * 1.1)]), col)

static func _arrow(ci: CanvasItem, from: Vector2, to: Vector2, col: Color, w: float = 3.0) -> void:
	_line(ci, from, to, col, w)
	var d := (to - from).normalized()
	ci.draw_colored_polygon(PackedVector2Array([to + d * 5.0, to - d * 3.0 + d.orthogonal() * 5.0, to - d * 3.0 - d.orthogonal() * 5.0]), col)

## A pincer opening to the right (mirror = -1: to the left).
static func _claw(ci: CanvasItem, mirror: float, col: Color) -> void:
	var m := Vector2(mirror, 1.0)
	_line(ci, Vector2(-16, 13) * m, Vector2(-4, 3) * m, col, 5.0)
	Art.disc(ci, Vector2(-2, 1) * m, 7.0, col)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-6, -4) * m, Vector2(2, -15) * m, Vector2(17, -12) * m, Vector2(6, -6) * m, Vector2(2, -1) * m]), col)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(0, 5) * m, Vector2(8, 0) * m, Vector2(17, 4) * m, Vector2(7, 9) * m]), col)

## The icon of a tree node. `col`: the line colour (white on a lit node, dim on a locked one), `a`: opacity.
static func draw(ci: CanvasItem, id: String, col: Color, a: float = 1.0) -> void:
	var c := Color(col, col.a * a)
	var soft := Color(col, col.a * a * 0.55)
	match id:
		# ---- offense
		"jaws":
			Art.arc(ci, Vector2(0, -3), 15.0, PI, TAU, 14, c, 3.5, true)
			Art.arc(ci, Vector2(0, 3), 15.0, 0.0, PI, 14, c, 3.5, true)
			for i in 4:
				var x := -10.5 + 7.0 * float(i)
				ci.draw_colored_polygon(PackedVector2Array([Vector2(x - 3.0, -3), Vector2(x + 3.0, -3), Vector2(x, 3.5)]), c)
		"tentacles":
			for i in 3:
				_wave(ci, Vector2(-9.0 + 9.0 * float(i), -15), Vector2(-12.0 + 12.0 * float(i), 16), 3.5, 1.2, c, 3.5)
		"stinger":
			_wave(ci, Vector2(-14, 12), Vector2(8, -8), 4.0, 1.0, c, 3.5)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(17, -17), Vector2(4, -11), Vector2(11, -4)]), Color(1.0, 0.85, 0.3, a))
		"overcharge":
			Art.arc(ci, Vector2.ZERO, 16.0, 0.0, TAU, 20, soft, 2.5, true)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(4, -15), Vector2(-8, 2), Vector2(-1, 2), Vector2(-4, 15), Vector2(8, -3), Vector2(1, -3)]), Color(0.48, 0.88, 1.0, a))
		"claw_left":
			_claw(ci, -1.0, c)
		"claw_right":
			_claw(ci, 1.0, c)
		# ---- senses
		"second_eye":
			_eye(ci, Vector2(-8, 0), 8.0, c)
			_eye(ci, Vector2(9, 0), 8.0, c)
		"lens":
			_eye(ci, Vector2.ZERO, 9.0, c)
			Art.arc(ci, Vector2.ZERO, 15.0, 0.0, TAU, 22, soft, 2.5, true)
		"night_vision":
			_eye(ci, Vector2(-3, 3), 9.0, c)
			Art.arc(ci, Vector2(10, -9), 7.0, PI * 0.35, PI * 1.5, 10, Color(1.0, 0.92, 0.55, a), 3.0, true)
		"listening":
			Art.disc(ci, Vector2(-11, 0), 4.0, c)
			for i in 3:
				Art.arc(ci, Vector2(-11, 0), 9.0 + 7.0 * float(i), -0.85, 0.85, 8, c if i < 2 else soft, 3.0, true)
		"chemical":
			for o in [Vector2(-11, 8), Vector2(-3, 1), Vector2(6, -3), Vector2(13, -10)]:
				Art.disc(ci, o, 3.6, c)
			Art.arc(ci, Vector2(-11, 8), 8.0, 0.0, TAU, 12, soft, 2.0, true)
		"wide_eyes":
			_eye(ci, Vector2.ZERO, 8.0, c)
			_arrow(ci, Vector2(-11, 0), Vector2(-17, 0), c, 2.5)
			_arrow(ci, Vector2(11, 0), Vector2(17, 0), c, 2.5)
			_arrow(ci, Vector2(0, -11), Vector2(0, -16), c, 2.5)
			_arrow(ci, Vector2(0, 11), Vector2(0, 16), c, 2.5)
		"radar":
			Art.arc(ci, Vector2.ZERO, 16.0, 0.0, TAU, 22, c, 2.5, true)
			Art.arc(ci, Vector2.ZERO, 9.0, 0.0, TAU, 16, soft, 2.0, true)
			_line(ci, Vector2.ZERO, Vector2(11, -11), c, 2.5)
			Art.disc(ci, Vector2(7, 5), 3.5, Color(1.0, 0.35, 0.35, a))
		"real_eyes":
			_eye(ci, Vector2.ZERO, 14.0, c)
			Art.arc(ci, Vector2.ZERO, 14.0, 0.0, TAU, 22, Color(1.0, 0.85, 0.3, a), 2.5, true)
		# ---- movement
		"tail":
			Art.disc(ci, Vector2(10, 0), 7.0, c)
			_wave(ci, Vector2(4, 0), Vector2(-17, 0), 5.0, 1.0, c, 3.5)
		"flagella":
			Art.disc(ci, Vector2(11, 0), 6.0, c)
			_wave(ci, Vector2(6, -3), Vector2(-17, -8), 4.0, 1.0, c, 3.0)
			_wave(ci, Vector2(6, 3), Vector2(-17, 8), 4.0, 1.0, c, 3.0)
		"fins":
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-14, 12), Vector2(12, 12), Vector2(-8, -15)]), c)
			_line(ci, Vector2(-15, 14), Vector2(15, 14), soft, 2.5)
		"streamlined":
			ci.draw_colored_polygon(PackedVector2Array([Vector2(16, 0), Vector2(4, -8), Vector2(-8, -6), Vector2(-16, 0), Vector2(-8, 6), Vector2(4, 8)]), c)
			_line(ci, Vector2(-17, -12), Vector2(-3, -12), soft, 2.5)
			_line(ci, Vector2(-17, 12), Vector2(-3, 12), soft, 2.5)
		"cilia":
			Art.disc(ci, Vector2.ZERO, 8.0, c)
			for i in 12:
				var d := Vector2.RIGHT.rotated(TAU * float(i) / 12.0)
				_line(ci, d * 10.0, d.rotated(0.35) * 16.0, c, 2.0)
		"coil":
			_wave(ci, Vector2(-16, 6), Vector2(14, -6), 7.0, 1.5, c, 4.5)
			Art.disc(ci, Vector2(15, -7), 4.5, c)
		# ---- defense
		"meal_heal":
			_heart(ci, Vector2(-3, -1), 10.0, Color(1.0, 0.42, 0.5, a))
			Art.disc(ci, Vector2(11, 9), 4.5, Color(1.0, 0.82, 0.25, a))
		"membrane":
			Art.arc(ci, Vector2.ZERO, 14.0, 0.0, TAU, 22, c, 5.0, true)
			Art.disc(ci, Vector2.ZERO, 6.0, soft)
		"tox_res":
			_drop(ci, Vector2(0, 1), 11.0, Color(0.78, 0.95, 0.3, a))
			_line(ci, Vector2(-14, 13), Vector2(14, -13), Color(1.0, 0.4, 0.4, a), 3.5)
		"regen":
			_heart(ci, Vector2(0, 0), 12.0, Color(1.0, 0.42, 0.5, a))
			_line(ci, Vector2(-5, 0), Vector2(5, 0), Color(1, 1, 1, a), 3.0)
			_line(ci, Vector2(0, -5), Vector2(0, 5), Color(1, 1, 1, a), 3.0)
		"spikes":
			Art.disc(ci, Vector2.ZERO, 8.0, c)
			for i in 8:
				var d2 := Vector2.RIGHT.rotated(TAU * float(i) / 8.0)
				ci.draw_colored_polygon(PackedVector2Array([d2 * 8.0 + d2.orthogonal() * 3.0, d2 * 18.0, d2 * 8.0 - d2.orthogonal() * 3.0]), c)
		"warning":
			ci.draw_colored_polygon(PackedVector2Array([Vector2(0, -16), Vector2(16, 13), Vector2(-16, 13)]), Color(1.0, 0.8, 0.2, a))
			_line(ci, Vector2(0, -6), Vector2(0, 4), Color(0.1, 0.08, 0.02, a), 3.5)
			Art.disc(ci, Vector2(0, 9), 2.2, Color(0.1, 0.08, 0.02, a))
		"slime":
			_drop(ci, Vector2(-8, -2), 8.0, Color(0.55, 0.95, 0.6, a))
			_drop(ci, Vector2(7, 5), 6.0, Color(0.55, 0.95, 0.6, a))
			_drop(ci, Vector2(8, -11), 4.0, Color(0.55, 0.95, 0.6, a * 0.8))
		"shell":
			Art.arc(ci, Vector2(0, 8), 16.0, PI, TAU, 16, c, 4.0, true)
			_line(ci, Vector2(-16, 8), Vector2(16, 8), c, 4.0)
			for i in 3:
				var ang := PI + PI * (0.25 + 0.25 * float(i))
				_line(ci, Vector2(0, 8), Vector2(0, 8) + Vector2.RIGHT.rotated(ang) * 15.0, soft, 2.5)
		"poison_skin":
			Art.arc(ci, Vector2(0, -3), 12.0, 0.0, TAU, 18, c, 3.5, true)
			for x in [-8.0, 0.0, 8.0]:
				_drop(ci, Vector2(x, 13), 4.0, Color(0.78, 0.95, 0.3, a))
		"slippery":
			for i in 3:
				_wave(ci, Vector2(-15, -9.0 + 9.0 * float(i)), Vector2(15, -9.0 + 9.0 * float(i)), 3.0, 1.5, c if i == 1 else soft, 3.0)
		# ---- habitat
		"cold_tol":
			for i in 3:
				var d3 := Vector2.RIGHT.rotated(PI * float(i) / 3.0)
				_line(ci, -d3 * 16.0, d3 * 16.0, Color(0.7, 0.92, 1.0, a), 3.0)
				for s in [-1.0, 1.0]:
					_line(ci, d3 * 10.0 * s, d3 * 10.0 * s + d3.rotated(0.9) * 5.0 * s, Color(0.7, 0.92, 1.0, a), 2.0)
					_line(ci, d3 * 10.0 * s, d3 * 10.0 * s + d3.rotated(-0.9) * 5.0 * s, Color(0.7, 0.92, 1.0, a), 2.0)
		"pressure_tol":
			Art.disc(ci, Vector2.ZERO, 6.0, c)
			for i in 4:
				var d4 := Vector2.RIGHT.rotated(PI * 0.25 + PI * 0.5 * float(i))
				_arrow(ci, d4 * 18.0, d4 * 10.0, c, 2.5)
		"blubber":
			Art.arc(ci, Vector2.ZERO, 15.0, 0.0, TAU, 22, Color(1.0, 0.85, 0.6, a), 5.0, true)
			Art.arc(ci, Vector2.ZERO, 9.0, 0.0, TAU, 16, c, 2.5, true)
		"deep_body":
			ci.draw_colored_polygon(PackedVector2Array([Vector2(12, -7), Vector2(2, -13), Vector2(-8, -9), Vector2(-15, -14), Vector2(-15, 0), Vector2(-8, -5), Vector2(2, -1)]), c)
			_arrow(ci, Vector2(0, 3), Vector2(0, 13), c, 3.0)
		"abyssal":
			_wave(ci, Vector2(-16, -9), Vector2(16, -9), 3.0, 2.0, soft, 2.5)
			_arrow(ci, Vector2(0, -6), Vector2(0, 8), c, 3.0)
			_line(ci, Vector2(-9, 15), Vector2(9, 15), c, 3.0)
			Art.disc(ci, Vector2(11, 3), 2.5, Color(0.6, 1.0, 0.9, a))
			Art.disc(ci, Vector2(-11, 5), 2.0, Color(0.6, 1.0, 0.9, a))
		_:
			if id.begins_with("growth"):
				_arrow(ci, Vector2(0, 14), Vector2(0, -10), c, 4.0)
				Art.arc(ci, Vector2(0, 2), 16.0, 0.0, TAU, 22, soft, 2.5, true)
			else:
				ability(ci, id, Vector2.ZERO, a, ABILITY_SCALE)

## The pictures on the ability buttons (the controls and the shared Pad draw them at k = 1).
static func ability(ci: CanvasItem, id: String, c: Vector2, a: float, k: float = 1.0) -> void:
	var gold := Color(1, 0.9, 0.4, a)
	var white := Color(1, 1, 1, a)
	match id:
		"burst":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(6, -22) * k, c + Vector2(-10, 3) * k, c + Vector2(-1, 3) * k, c + Vector2(-6, 22) * k, c + Vector2(11, -5) * k, c + Vector2(2, -5) * k]), gold)
		"rush":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-2, -22) * k, c + Vector2(-18, 3) * k, c + Vector2(-9, 3) * k, c + Vector2(-14, 22) * k, c + Vector2(3, -5) * k, c + Vector2(-6, -5) * k]), gold)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(10, -22) * k, c + Vector2(-6, 3) * k, c + Vector2(3, 3) * k, c + Vector2(-2, 22) * k, c + Vector2(15, -5) * k, c + Vector2(6, -5) * k]), Color("ff9a3a", a))
		"spit":
			Art.disc(ci, c + Vector2(-8, 0) * k, 8.0 * k, Color("9bff5a", a))
			Art.disc(ci, c + Vector2(6, -6) * k, 4.0 * k, Color("9bff5a", a))
			Art.disc(ci, c + Vector2(12, 4) * k, 3.0 * k, Color("9bff5a", a))
			Art.disc(ci, c + Vector2(18, -2) * k, 2.0 * k, Color("9bff5a", a))
		"shock":
			Art.strip(ci, PackedVector2Array([c + Vector2(-16, -14) * k, c + Vector2(-2, -2) * k, c + Vector2(-8, 2) * k, c + Vector2(8, 14) * k, c + Vector2(2, 2) * k, c + Vector2(10, -2) * k, c + Vector2(16, -14) * k]), Color("7be0ff", a), 4.0 * k, true)
		"spine":
			for i in 8:
				var d := Vector2.RIGHT.rotated(TAU * float(i) / 8.0)
				ci.draw_line(c + d * 8.0 * k, c + d * 20.0 * k, white, 3.0 * k, true)
			Art.disc(ci, c, 7.0 * k, white)
		"lure":
			ci.draw_line(c + Vector2(-14, 16) * k, c + Vector2(4, -6) * k, white, 3.0 * k, true)
			Art.disc(ci, c + Vector2(8, -10) * k, 8.0 * k, Color(1, 0.95, 0.5, a))
			Art.arc(ci, c + Vector2(8, -10) * k, 14.0 * k, 0.0, TAU, 20, Color(1, 0.95, 0.5, a * 0.6), 2.0 * k, true)
		"ink":
			for o in [Vector2(-9, 4), Vector2(0, -6), Vector2(10, 3), Vector2(2, 10)]:
				Art.disc(ci, c + o * k, 9.0 * k, Color(0.55, 0.45, 0.9, a))
		"harpoon":
			ci.draw_line(c + Vector2(-18, 14) * k, c + Vector2(14, -14) * k, Color("d58bff", a), 4.0 * k, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(20, -20) * k, c + Vector2(6, -14) * k, c + Vector2(14, -6) * k]), Color("f0c8ff", a))
		"decoy":
			Art.arc(ci, c + Vector2(-8, 0) * k, 11.0 * k, 0.0, TAU, 20, white, 3.0 * k, true)
			Art.arc(ci, c + Vector2(9, 0) * k, 11.0 * k, 0.0, TAU, 20, Color(1, 1, 1, a * 0.5), 3.0 * k, true)
		"limb":
			Art.disc(ci, c + Vector2(-8, 4) * k, 10.0 * k, white)
			ci.draw_line(c + Vector2(2, -2) * k, c + Vector2(18, -14) * k, Color(1, 0.4, 0.4, a), 4.0 * k, true)
			ci.draw_line(c + Vector2(10, -16) * k, c + Vector2(20, -6) * k, Color(1, 0.4, 0.4, a), 3.0 * k, true)
		"suction":
			for i in 6:
				var d2 := Vector2.RIGHT.rotated(TAU * float(i) / 6.0)
				ci.draw_line(c + d2 * 20.0 * k, c + d2 * 9.0 * k, white, 3.0 * k, true)
			Art.disc(ci, c, 5.0 * k, white)
		"grab":
			Art.arc(ci, c + Vector2(-6, 6) * k, 14.0 * k, PI, TAU * 0.9, 16, white, 4.0 * k, true)
			Art.arc(ci, c + Vector2(8, -4) * k, 11.0 * k, 0.0, PI * 1.4, 16, white, 4.0 * k, true)
		"sonar":
			for i in 3:
				Art.arc(ci, c + Vector2(-12, 0) * k, (8.0 + 8.0 * float(i)) * k, -0.9, 0.9, 10, Color(0.48, 0.88, 1.0, a), 3.0 * k, true)
			Art.disc(ci, c + Vector2(-12, 0) * k, 4.0 * k, Color(0.48, 0.88, 1.0, a))
		"camo":
			Art.arc(ci, c, 16.0 * k, PI, TAU, 16, white, 3.0 * k, true)
			Art.arc(ci, c, 16.0 * k, 0.0, PI, 16, white, 3.0 * k, true)
			Art.disc(ci, c, 5.0 * k, white)
			ci.draw_line(c + Vector2(-16, 14) * k, c + Vector2(16, -14) * k, Color(1, 0.4, 0.4, a), 3.0 * k, true)

# ---------- mission signs (owner 2026-12-29: "add some silhouette or something, so the players know what they are
# looking for, for all missions") ----------
# A mission about one kind of animal shows the animal itself (evolution_game.gd `_draw_mission_pic`); the others
# get one of these, drawn around the origin inside about 18 units like the tree icons.

const MISSION_SIGNS := ["move", "mystery", "pearl", "surface", "dive", "grow", "tail", "eye", "feast"]

static func mission(ci: CanvasItem, sign_id: String, t: float, a: float = 1.0) -> void:
	var white := Color(0.92, 0.97, 1.0, a)
	var gold := Color(1.0, 0.83, 0.47, a)
	var water := Color(0.55, 0.85, 1.0, a)
	match sign_id:
		"move":         # your cell with arrows to all four sides
			Art.disc(ci, Vector2.ZERO, 5.5, Color(0.6, 0.95, 0.7, a))
			for k in 4:
				var d := Vector2.RIGHT.rotated(float(k) * PI * 0.5)
				var push := 1.5 * sin(t * 3.0)
				_arrow(ci, d * (8.0 + push), d * (13.0 + push), white, 2.5)
		"mystery":      # a dark shape with a question mark: go and look
			Art.disc(ci, Vector2.ZERO, 12.0, Color(0.02, 0.04, 0.08, a))
			Art.arc(ci, Vector2.ZERO, 12.0, 0.0, TAU, 20, Color(gold, a * (0.6 + 0.4 * sin(t * 3.0))), 2.0, true)
			Art.arc(ci, Vector2(0.0, -3.5), 4.2, -PI * 0.95, PI * 0.45, 10, gold, 2.6, true)
			_line(ci, Vector2(2.4, -0.6), Vector2(0.0, 2.4), gold, 2.6)
			Art.disc(ci, Vector2(0.0, 6.6), 1.7, gold)
		"pearl":        # a deep pearl with its glow
			Art.soft(ci, Vector2.ZERO, Vector2(17.0, 17.0), Color(0.6, 0.95, 1.0, a * (0.4 + 0.15 * sin(t * 2.5))))
			Art.disc(ci, Vector2.ZERO, 7.0, Color(0.85, 0.97, 1.0, a))
			Art.disc(ci, Vector2(-2.2, -2.4), 2.2, Color(1, 1, 1, a))
		"surface":      # the waves on top and an arrow up to them
			_wave(ci, Vector2(-14.0, -11.0), Vector2(14.0, -11.0), 2.2, 2.0, water, 2.6)
			_arrow(ci, Vector2(0.0, 12.0 - sin(t * 3.0) * 1.5), Vector2(0.0, -3.0 - sin(t * 3.0) * 1.5), white, 3.0)
		"dive":         # the waves on top and an arrow down into the dark
			_wave(ci, Vector2(-14.0, -13.0), Vector2(14.0, -13.0), 2.0, 2.0, water, 2.2)
			Art.soft(ci, Vector2(0.0, 10.0), Vector2(15.0, 8.0), Color(0.0, 0.02, 0.1, a * 0.9))
			_arrow(ci, Vector2(0.0, -7.0 + sin(t * 3.0) * 1.5), Vector2(0.0, 8.0 + sin(t * 3.0) * 1.5), white, 3.0)
		"grow":         # a small you, an arrow, a big you
			var green := Color(0.6, 0.95, 0.7, a)
			Art.disc(ci, Vector2(-11.0, 5.0), 3.0, green)
			_arrow(ci, Vector2(-6.5, 3.0), Vector2(-2.0, 0.5), white, 2.2)
			Art.disc(ci, Vector2(7.0, -1.0), 8.0 + 0.6 * sin(t * 3.0), green)
			Art.disc(ci, Vector2(10.0, -3.0), 1.6, Color(0.05, 0.07, 0.12, a))
		"tail", "eye":  # a strand of DNA, and what it brings: a tail or an eye
			var pa := PackedVector2Array()
			var pb := PackedVector2Array()
			for i in 13:
				var f := float(i) / 12.0
				var x := lerpf(-14.0, 2.0, f)
				var sw := sin(f * TAU * 1.25 + t * 2.0) * 5.0
				pa.append(Vector2(x, sw - 3.0 + x * 0.4))
				pb.append(Vector2(x, -sw - 3.0 + x * 0.4))
				if i % 3 == 1:
					_line(ci, pa[i], pb[i], Color(white, a * 0.6), 1.5)
			Art.strip(ci, pa, gold, 2.4, true)
			Art.strip(ci, pb, water, 2.4, true)
			if sign_id == "eye":
				_eye(ci, Vector2(10.0, 6.0), 5.5, white)
			else:
				Art.disc(ci, Vector2(12.0, 5.0), 3.6, Color(1.0, 0.7, 0.35, a))
				_wave(ci, Vector2(9.0, 5.0), Vector2(-1.0, 9.0), 1.8 * sin(t * 6.0) + 0.6, 1.0, Color(1.0, 0.7, 0.35, a), 2.0)
		_:              # "feast": a mouth open on a row of prey
			var open := 0.55 + 0.35 * sin(t * 5.0)
			var mouth := PackedVector2Array([Vector2(-6.0, 0.0)])
			for i in 15:
				mouth.append(Vector2(-6.0, 0.0) + Vector2.from_angle(open + (TAU - 2.0 * open) * float(i) / 14.0) * 9.0)
			ci.draw_colored_polygon(mouth, Color(0.6, 0.95, 0.7, a))
			Art.disc(ci, Vector2(-7.5, -4.5), 1.5, Color(0.05, 0.07, 0.12, a))
			for k in 3:
				Art.disc(ci, Vector2(4.0 + float(k) * 5.0 - fposmod(t * 6.0, 5.0), 0.0), 2.0, Color(gold, a * (1.0 if k < 2 else 1.0 - fposmod(t * 6.0, 5.0) / 5.0)))
