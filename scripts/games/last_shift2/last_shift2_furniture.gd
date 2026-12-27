extends RefCounted

## Last Shift 3D: every room object of last_shift2_rooms.gd as a 3D model, built in code. What stands still goes
## into the room's own mesh (one draw call per material); what moves or changes (door leaves, valve wheels, lamps,
## readings) are small nodes with an update function in `dyn`, called a few times a second.
## A piece is built in its own frame: x to the right, y up, z towards whoever uses it, 0 = the middle of its tiles.

const Mesh3 = preload("res://scripts/games/last_shift2/last_shift2_mesh.gd")
const LsEngine = preload("res://scripts/games/last_shift2/last_shift2_engine.gd")
const LsText = preload("res://scripts/games/last_shift2/last_shift2_text.gd")

const PURPLE := Color("7a4fc9")
const CAR := {"red": Color("a02f2f"), "blue": Color("35507f"), "white": Color("dfe2e6"), "black": Color("2b2d33"), "silver": Color("a4abb5"),
	"green": Color("456b45"), "rust": Color("a8552a"), "gold": Color("cfa63a")}
const STEEL := Color("a9afb8")
const DARK := Color("33363d")
const WOOD := Color("b98d5e")
const PAPER := Color("eeeae0")

var b: Mesh3
var root: Node3D
var world: Node
var mats
var shell                       # last_shift2_build.gd
var dyn: Array = []             # [prop id, Callable]
var lights: Array = []          # [Vector3, Color, energy, range]: steady little lights
var steam: Array = []           # Vector3: where steam or cold air leaks
var people: Array = []          # [prop, yaw]: figures the view has to stand here (Dwayne, bodies)
var W := 1.0
var D := 1.0
var _data := {}
var _yaw := 0.0
var _rng := RandomNumberGenerator.new()

# ---------------------------------------------------------------- tools

func m(surface: String, c: Color, scale := 1.0) -> void:
	b.dull()
	b.use(surface, c, scale)

## A box: middle x, z; its bottom at y.
func x(cx: float, y: float, cz: float, w: float, h: float, d: float, bevel := 0.012, yaw := 0.0) -> void:
	b.box(Vector3(cx, y + h * 0.5, cz), Vector3(w, h, d), bevel, Basis(Vector3.UP, yaw))

func lit(c: Color, kind := "e") -> void:
	b.lit(kind, c)

## A flat picture standing up, facing z: middle x, bottom y.
func face(cx: float, y: float, z: float, w: float, h: float) -> void:
	b.quad(Vector3(cx - w * 0.5, y, z), Vector3(cx + w * 0.5, y, z), Vector3(cx + w * 0.5, y + h, z), Vector3(cx - w * 0.5, y + h, z))

func round_(cx: float, y: float, cz: float, prof: Array, seg := 12) -> void:
	b.lathe(Vector3(cx, y, cz), prof, seg)

func say(t: String, at: Vector3, high: float, c: Color, turn := Basis.IDENTITY, wide := 0.0, glow := false) -> Label3D:
	var l := Label3D.new()
	l.text = t
	l.font_size = 64
	l.pixel_size = high / 64.0
	l.outline_size = 0
	l.modulate = c
	l.shaded = not glow
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	l.line_spacing = -8.0
	if wide > 0.0:
		var f := l.font if l.font else ThemeDB.fallback_font
		var need := 0.0
		for row in t.split("\n"):
			need = maxf(need, f.get_string_size(row, HORIZONTAL_ALIGNMENT_CENTER, -1, 64).x * l.pixel_size)
		if need > wide:
			l.pixel_size *= wide / need
	l.transform = b.xf * Transform3D(turn, at)
	l.visibility_range_end = 26.0
	root.add_child(l)
	return l

## A little lamp of its own colour; returns its material.
func lamp(at: Vector3, r: float) -> StandardMaterial3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 8
	s.rings = 4
	mi.mesh = s
	var q := StandardMaterial3D.new()
	q.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.transform = b.xf * Transform3D(Basis.IDENTITY, at)
	root.add_child(mi)
	return q

## A moving piece: `make` builds it round its own middle; it stands at `at`.
func part(at: Vector3, make: Callable) -> Node3D:
	var was := b
	b = Mesh3.new()
	b.cell = 0.0
	make.call()
	var n := Node3D.new()
	n.transform = was.xf * Transform3D(Basis.IDENTITY, at)
	b.finish(n, mats.by_kind)
	root.add_child(n)
	b = was
	return n

func on(fn: Callable) -> void:
	dyn.append([_data.id, fn])

func pick(list: Array) -> Variant:
	return list[_rng.randi() % list.size()]

## Tall things stop the camera too.
func stop(h: float, w := 0.0, d := 0.0, z := 0.0) -> void:
	b.solid(Vector3(0, h * 0.5, z), Vector3(w if w > 0.0 else W, h, d if d > 0.0 else D))

# ---------------------------------------------------------------- where it stands

## The side its front looks to: away from the wall behind it. 0 = south (+z).
func facing(r: Rect2i, kind: String) -> float:
	if kind in ["parking", "arrow", "lawn", "rug", "sidewalk", "doormat", "dock_stripes", "car", "truck", "crac", "chiller", "pillar", "cafe_table", "bush", "tree"]:
		return 0.0
	var side := [0, 0, 0, 0]
	for cx in range(r.position.x, r.end.x):
		side[0] += int(shell.wall_at(cx, r.position.y - 1))
		side[1] += int(shell.wall_at(cx, r.end.y))
	for cy in range(r.position.y, r.end.y):
		side[2] += int(shell.wall_at(r.position.x - 1, cy))
		side[3] += int(shell.wall_at(r.end.x, cy))
	if side[0] == r.size.x:
		return 0.0
	if side[2] == r.size.y and r.size.y >= r.size.x:
		return PI * 0.5
	if side[3] == r.size.y and r.size.y >= r.size.x:
		return -PI * 0.5
	if side[1] == r.size.x:
		return PI
	return 0.0

func place(d: Dictionary) -> void:
	var kind: String = d.kind
	_data = d
	_rng.seed = hash(d.id)
	var r: Rect2i = d.rect
	var c := Vector2(r.position) + Vector2(r.size) * 0.5
	if d.has("pos"):
		c = Vector2(d.pos) / 32.0
	_yaw = facing(r, kind)
	if shell.gaps.has(r.position):
		var s: Vector2i = shell.size()
		_yaw = PI * 0.5 if r.position.x == 0 else (-PI * 0.5 if r.position.x == s.x - 1 else (0.0 if r.position.y == 0 else PI))
	var turned := absf(sin(_yaw)) > 0.5
	W = float(r.size.y if turned else r.size.x)
	D = float(r.size.x if turned else r.size.y)
	b.xf = Transform3D(Basis(Vector3.UP, _yaw), Vector3(c.x, 0, c.y))
	b.dull()
	if has_method("k_" + kind):
		call("k_" + kind)
	else:
		m("cardboard", Color.WHITE)
		x(0, 0, 0, W * 0.9, 0.8, D * 0.9)
	b.xf = Transform3D.IDENTITY
	b.dull()

# ---------------------------------------------------------------- doors

func k_door() -> void:
	var gap: bool = shell.gaps.has((_data.rect as Rect2i).position)
	var style: String = _data.get("style", "glass" if _data.get("glass", false) else "")
	var z := 0.24 if gap else -0.44          # in its hole, or on the wall behind its tile
	var front := 0.5 if gap else -0.5
	var dw := 0.92
	var dh := 2.12
	# the frame
	m("metal", DARK if style != "glass" else Color("c9ccd3"))
	for s: float in [-1.0, 1.0]:
		x(s * (dw * 0.5 + 0.045), 0, front + 0.02, 0.09, dh + 0.09, 0.10)
	x(0, dh, front + 0.02, dw + 0.18, 0.09, 0.10)
	var open_ := false
	if _data.id == "door_east":
		open_ = true
	var leaf := part(Vector3(-dw * 0.5, 0, z), _leaf.bind(style, dw, dh))
	if style == "rollup":
		# the big shutter of the loading bay, over the whole width
		m("corrugated", Color("8d939c"))
		b.box(Vector3(0, 1.55, front + 0.05), Vector3(0.001, 0.001, 0.001))
		for s: float in [-1.0, 1.0]:
			x(s * 1.25, 0, front + 0.05, 1.4, 3.0, 0.07)
			m("metal", Color("d9a21a"))
			x(s * 2.0, 0, front + 0.06, 0.14, 3.05, 0.14)
			m("corrugated", Color("8d939c"))
		x(0, dh + 0.09, front + 0.05, 1.1, 0.80, 0.07)
		m("metal", Color("565c65"))
		x(0, 3.0, front + 0.14, 4.2, 0.34, 0.32, 0.05)
	var q := lamp(Vector3(0, dh + 0.18, front + 0.07), 0.035)
	var locked_known: bool = _data.has("lock")
	on(func():
		var shut: bool = world.door_locked(_data)
		q.albedo_color = Color(2.2, 0.35, 0.2) if shut else (Color(0.35, 1.9, 0.5) if locked_known else Color(0.6, 0.6, 0.55))
		if open_:
			leaf.rotation.y = _leaf_yaw(leaf, 1.9 if world.state.door_open else 0.0))
	if style == "fire":
		lit(Color(0.25, 1.0, 0.45) * 0.7)
		x(0, dh + 0.30, front + 0.05, 0.62, 0.22, 0.06)
		say(tr(LsText.SIGNS.fire_exit), Vector3(0, dh + 0.41, front + 0.085), 0.10, Color.WHITE, Basis.IDENTITY, 0.56, true)
		if _data.get("lock", "") == "chain":
			var chain := part(Vector3(0, 1.05, z + 0.09), func():
				m("metal", Color("c9ccd3"))
				for i in 9:
					b.box(Vector3(-0.32 + i * 0.08, sin(i * 0.8) * 0.035 - 0.02, 0.0), Vector3(0.075, 0.035, 0.02), 0.008, Basis(Vector3.RIGHT, i * PI * 0.5))
				m("metal", Color("d9a21a"))
				x(0.02, -0.16, 0.015, 0.09, 0.11, 0.04))
			on(func(): chain.visible = world.door_locked(_data))

func _leaf_yaw(n: Node3D, k: float) -> float:
	if not n.has_meta("yaw"):
		n.set_meta("yaw", n.rotation.y)
	return float(n.get_meta("yaw")) + k

func _leaf(style: String, dw: float, dh: float) -> void:
	var cx := dw * 0.5
	match style:
		"glass":
			m("metal", Color("c9ccd3"))
			for s in 2:
				var ox := cx * 0.5 + s * cx
				x(ox - cx * 0.5 + 0.03, 0, 0, 0.05, dh, 0.045)
				x(ox + cx * 0.5 - 0.03, 0, 0, 0.05, dh, 0.045)
				x(ox, 0, 0, cx, 0.12, 0.045)
				x(ox, dh - 0.07, 0, cx, 0.07, 0.045)
				x(ox + (0.13 if s == 0 else -0.13), 0.95, 0.05, 0.03, 0.4, 0.03)
			lit(Color(0.55, 0.62, 0.72), "glass")
			face(cx, 0.1, 0.0, dw, dh - 0.15)
		"rollup":
			m("corrugated", Color("8d939c"))
			x(cx, 0, 0, dw, dh, 0.05)
			m("metal", Color("d9a21a"))
			x(cx, 0.02, 0.03, dw, 0.12, 0.05)
		"fire":
			m("metal", Color("b23a2e"))
			x(cx, 0, 0, dw, dh, 0.06)
			m("metal", STEEL)
			x(cx, 1.0, 0.07, dw * 0.8, 0.07, 0.06, 0.02)
		_:
			var t: Color = {"office": Color("a47c55"), "lobby": Color("8a6a4c")}.get(shell.theme, Color("8f9aa8"))
			m("wood" if shell.theme in ["office", "lobby"] else "metal", t)
			x(cx, 0, 0, dw, dh, 0.05)
			m("metal", STEEL)
			x(cx, 0.03, 0.028, dw * 0.92, 0.25, 0.008)
			x(cx, 1.28, 0.02, 0.36, 0.56, 0.03)
			lit(Color(0.10, 0.12, 0.15))
			face(cx, 1.32, 0.037, 0.28, 0.48)
			m("metal", STEEL)
			x(dw - 0.10, 0.92, 0.035, 0.05, 0.20, 0.02)
			x(dw - 0.15, 1.0, 0.07, 0.15, 0.03, 0.025)

func k_elevator() -> void:
	var gap: bool = shell.gaps.has((_data.rect as Rect2i).position)
	var z := 0.52 if gap else -0.46
	m("metal", Color("d6d9de"))
	for s: float in [-1.0, 1.0]:
		x(s * 0.72, 0, z + 0.02, 0.16, 2.35, 0.12)
	x(0, 2.2, z + 0.02, 1.6, 0.18, 0.12)
	m("metal", Color("b3b9c2"))
	x(-0.32, 0, z - 0.02, 0.632, 2.2, 0.05)
	x(0.32, 0, z - 0.02, 0.632, 2.2, 0.05)
	m("metal", DARK)
	x(0.98, 0.95, z + 0.02, 0.16, 0.34, 0.04)
	x(0, 2.46, z + 0.02, 0.5, 0.2, 0.07)
	var call_ := lamp(Vector3(0.98, 1.14, z + 0.05), 0.028)
	var sign_ := say("1", Vector3(0, 2.56, z + 0.062), 0.15, Color(1.6, 0.6, 0.2), Basis.IDENTITY, 0.0, true)
	on(func():
		var out_: bool = world.door_locked(_data)
		call_.albedo_color = Color(2.0, 0.3, 0.2) if out_ else Color(1.9, 1.7, 1.1)
		sign_.text = "--" if out_ else ("P" if world.current_room == "plant" else "L"))

func k_sealed_door() -> void:
	m("metal", Color("6f7681"))
	x(0, 0, -0.35, W * 0.95, 2.4, 0.25, 0.03)
	m("metal", Color("c9a227"))
	for i in 5:
		b.box(Vector3(-0.72 + i * 0.36, 1.05, -0.21), Vector3(0.13, 0.5, 0.012), 0.0, Basis(Vector3.BACK, 0.6))
	m("metal", DARK)
	x(0, 1.4, -0.2, W * 0.9, 0.10, 0.06)
	x(0, 0.65, -0.2, W * 0.9, 0.10, 0.06)
	var q := lamp(Vector3(0, 2.52, -0.25), 0.05)
	q.albedo_color = Color(2.4, 0.3, 0.2)
	say(tr(LsText.UI.hall_c), Vector3(0, 1.95, -0.215), 0.24, Color.WHITE, Basis.IDENTITY, 1.6)
	stop(2.4)

func k_gate() -> void:
	m("metal", Color("9aa0a8"))
	for i in 13:
		x(-W * 0.5 + i * W / 12.0, 0.05, 0, 0.035, 1.75, 0.035, 0.0)
	for y: float in [0.12, 0.95, 1.72]:
		x(0, y, 0, W, 0.06, 0.05)
	m("metal", Color("d9a21a"))
	for s: float in [-1.0, 1.0]:
		x(s * W * 0.5, 0, 0, 0.18, 2.0, 0.18, 0.03)

# ---------------------------------------------------------------- machines and puzzles

func _status(puzzle: String) -> String:
	return LsEngine.puzzle_status(puzzle, world.puzzle_flow(puzzle))

func k_valve() -> void:
	var i := int(_data.index)
	var puzzle: String = _data.puzzle
	m("metal", Color("8d939c"))
	b.tube([Vector3(0, 0, -0.30), Vector3(0, 1.7, -0.30), Vector3(0, 1.72, -0.5)], 0.10, -1.0, 10)
	m("metal", Color("565c65"))
	x(0, 0, -0.30, 0.34, 0.06, 0.34)
	b.lathe(Vector3(0, 1.05, -0.20), [Vector2(0.13, -0.06), Vector2(0.13, 0.06), Vector2(0.05, 0.08), Vector2(0.03, 0.20), Vector2(0.0, 0.20)], 10, Basis(Vector3.RIGHT, PI * 0.5))
	var wheel := part(Vector3(0, 1.05, 0.02), func():
		m("metal", Color("c2402f"))
		var pts: Array = []
		for k in 17:
			pts.append(Vector3(cos(k * TAU / 16.0), sin(k * TAU / 16.0), 0) * 0.20)
		b.tube(pts, 0.024, -1.0, 6)
		b.box(Vector3.ZERO, Vector3(0.38, 0.035, 0.025), 0.005)
		b.box(Vector3.ZERO, Vector3(0.035, 0.38, 0.025), 0.005))
	var q := lamp(Vector3(0.20, 1.45, -0.22), 0.045)
	m("plastic", Color("20232a"))
	x(0, 1.30, -0.17, 0.26, 0.20, 0.03)
	say(str(LsEngine.puzzle_flow_of(puzzle, i)), Vector3(0, 1.40, -0.15), 0.17, Color(1.5, 0.95, 0.35), Basis.IDENTITY, 0.0, true)
	var base := wheel.transform.basis
	on(func():
		var open_: bool = world.state.puzzles[puzzle][i]
		q.albedo_color = Color(0.4, 2.0, 0.55) if open_ else Color(2.2, 0.35, 0.25)
		wheel.set_meta("to", 2.4 if open_ else 0.0)
		var now: float = wheel.get_meta("now", 0.0)
		now = move_toward(now, float(wheel.get_meta("to")), 0.45)
		wheel.set_meta("now", now)
		wheel.transform.basis = base * Basis(Vector3.BACK, now))
	stop(1.6, 0.4, 0.4, -0.3)

func k_vent() -> void:
	var i := int(_data.index)
	m("metal", Color("8f959d"))
	x(0, 0.0, -0.30, 0.9, 1.5, 0.4, 0.03)
	var slats := part(Vector3(0, 0.98, -0.08), func():
		m("metal", Color("c9ccd3"))
		for k in 6:
			b.box(Vector3(0, -0.28 + k * 0.11, 0), Vector3(0.68, 0.09, 0.012), 0.0, Basis(Vector3.RIGHT, 0.25)))
	m("plastic", Color("20232a"))
	x(0, 0.34, -0.09, 0.3, 0.22, 0.03)
	say(str(LsEngine.puzzle_flow_of("vents", i)), Vector3(0, 0.45, -0.07), 0.18, Color(1.5, 0.95, 0.35), Basis.IDENTITY, 0.0, true)
	var q := lamp(Vector3(0.32, 1.38, -0.09), 0.04)
	on(func():
		var open_: bool = world.state.puzzles.vents[i]
		q.albedo_color = Color(0.4, 2.0, 0.55) if open_ else Color(2.2, 0.35, 0.25)
		slats.scale = Vector3(1, 1.0 if not open_ else 0.55, 1))

## The board with the reading: a wall of pipes, dials and one lit number line.
func k_gauge() -> void:
	var puzzle: String = _data.get("puzzle", "chiller")
	m("metal", Color("6d757f"))
	x(0, 0, -0.32, W, 0.5, 0.34, 0.02)
	x(0, 1.55, -0.40, W, 1.25, 0.2, 0.03)
	m("metal", Color("9a3b2c"))
	for y: float in [0.72, 1.02]:
		b.tube([Vector3(-W * 0.5, y, -0.36), Vector3(W * 0.5, y, -0.36)], 0.09, -1.0, 9)
	m("metal", STEEL)
	for i in int(W * 2):
		var cx := -W * 0.5 + 0.25 + i * 0.5
		if absf(cx) < 1.35:
			continue
		b.lathe(Vector3(cx, 2.35, -0.30), [Vector2(0.15, 0.0), Vector2(0.15, 0.04), Vector2(0.13, 0.045)], 14, Basis(Vector3.RIGHT, PI * 0.5))
		lit(Color(0.85, 0.82, 0.72) * 0.45)
		b.lathe(Vector3(cx, 2.35, -0.255), [Vector2(0.0001, 0.0), Vector2(0.13, 0.0)], 14, Basis(Vector3.RIGHT, -PI * 0.5))
		m("metal", Color("c2402f"))
		b.box(Vector3(cx, 2.35, -0.245), Vector3(0.012, 0.2, 0.006), 0.0, Basis(Vector3.BACK, _rng.randf_range(-1.2, 1.2)))
		m("metal", STEEL)
	m("plastic", Color("14161b"))
	x(0, 1.95, -0.29, 2.5, 0.55, 0.05)
	var l := say("", Vector3(0, 2.22, -0.262), 0.20, Color(1.8, 1.0, 0.3), Basis.IDENTITY, 0.0, true)
	on(func():
		var flow: int = world.puzzle_flow(puzzle)
		var ok := _status(puzzle) == "ok"
		var t: String
		if puzzle == "pump":
			t = tr(LsText.UI.gauge_pump) % [flow, LsEngine.puzzle_target(puzzle)]
		elif _status(puzzle) == "high":
			t = tr(LsText.UI.gauge_high) % [flow, LsEngine.puzzle_target(puzzle)]
		else:
			t = tr(LsText.UI.gauge_flow) % [flow, LsEngine.puzzle_target(puzzle), LsEngine.chiller_temp(flow)]
		if l.text != t:
			l.text = t
			var f := ThemeDB.fallback_font
			l.pixel_size = minf(0.20 / 64.0, 2.35 / maxf(1.0, f.get_string_size(t, HORIZONTAL_ALIGNMENT_CENTER, -1, 64).x))
		l.modulate = Color(0.5, 1.9, 0.6) if ok else Color(1.9, 1.0, 0.3))

func k_chiller() -> void:
	m("metal", Color("7f93a0"))
	x(0, 0.18, 0, W * 0.94, 0.25, D * 0.86, 0.02)
	m("metal", Color("9fb0bb"))
	for s: float in [-0.62, 0.62]:
		b.lathe(Vector3(-W * 0.44, 1.05, s), [Vector2(0.0001, 0.0), Vector2(0.42, 0.06), Vector2(0.52, 0.16), Vector2(0.52, W * 0.88 - 0.16), Vector2(0.42, W * 0.88 - 0.06), Vector2(0.0001, W * 0.88)], 16, Basis(Vector3.BACK, -PI * 0.5))
	m("metal", Color("565c65"))
	for i in 4:
		x(-W * 0.36 + i * W * 0.24, 0.2, 0, 0.07, 1.42, D * 0.82, 0.01)
	m("metal", Color("3f6f8c"))
	x(-0.9, 1.5, 0, 1.3, 0.55, 0.9, 0.06)
	b.tube([Vector3(0.2, 1.7, 0), Vector3(1.0, 1.95, 0), Vector3(1.9, 1.95, 0), Vector3(1.95, 0.9, 0)], 0.12, -1.0, 10)
	m("plastic", Color("20232a"))
	x(1.2, 0.95, D * 0.42, 0.7, 0.55, 0.12, 0.02)
	say("4", Vector3(-1.5, 1.05, 1.16), 0.7, Color.WHITE)
	var q := lamp(Vector3(1.2, 1.35, D * 0.42 + 0.08), 0.05)
	on(func(): q.albedo_color = Color(0.4, 2.0, 0.55) if _status("chiller") == "ok" else Color(2.4, 0.3, 0.2))
	steam.append(b.xf * Vector3(1.9, 1.9, 0))
	stop(1.6)

func k_crac() -> void:
	m("metal", Color("aeb6bf"))
	x(0, 0, 0, W * 0.96, 1.95, D * 0.92, 0.04)
	m("metal", Color("3a3f47"))
	for s: float in [-1.0, 1.0]:
		x(s * W * 0.24, 0.35, D * 0.465, W * 0.42, 1.0, 0.03)
	m("metal", STEEL)
	for s: float in [-1.0, 1.0]:
		for i in 8:
			b.box(Vector3(s * W * 0.24, 0.45 + i * 0.12, D * 0.485), Vector3(W * 0.40, 0.05, 0.02), 0.0, Basis(Vector3.RIGHT, 0.5))
	m("plastic", Color("20232a"))
	x(0, 1.52, D * 0.465, 0.7, 0.26, 0.03)
	lit(Color(1.0, 0.62, 0.25))
	face(-0.1, 1.57, D * 0.485, 0.36, 0.15)
	lit(Color(0.4, 1.0, 0.5), "led")
	x(0.24, 1.62, D * 0.485, 0.04, 0.04, 0.01, 0.0)
	m("metal", Color("8f959d"))
	x(0, 1.95, 0, W * 0.6, shell.high - 1.95, D * 0.5, 0.02)
	steam.append(b.xf * Vector3(0, 0.25, D * 0.5))
	stop(shell.high)

func k_workbench() -> void:
	m("wood", WOOD)
	x(0, 0.84, -0.12, W * 0.98, 0.07, 0.75, 0.01)
	m("metal", Color("565c65"))
	for s: float in [-1.0, 1.0]:
		x(s * W * 0.44, 0, -0.12, 0.08, 0.84, 0.65)
	x(0, 0.25, -0.12, W * 0.88, 0.04, 0.6)
	m("panels", Color("6b727b"))
	x(0, 1.05, -0.46, W * 0.95, 0.95, 0.05)
	var cols := [Color("c2402f"), Color("d9a21a"), STEEL, Color("3f6f8c")]
	for i in 9:
		m("metal", cols[i % 4])
		x(-W * 0.42 + i * W * 0.105, 1.25 + (i % 3) * 0.07, -0.42, 0.045, 0.42 - (i % 3) * 0.08, 0.025)
	m("metal", Color("c2402f"))
	x(-W * 0.36, 0.91, -0.15, 0.42, 0.20, 0.24, 0.02)
	m("metal", Color("3f6f8c"))
	x(W * 0.40, 0.91, 0.1, 0.16, 0.18, 0.2, 0.03)
	var w := part(Vector3(0.15, 0.93, 0.05), func(): held(b, "wrench"))
	w.rotate_object_local(Vector3.BACK, PI * 0.5)
	w.rotate_object_local(Vector3.UP, 0.4)
	on(func(): w.visible = not world.nash.has_wrench)
	lights.append([b.xf * Vector3(0, 1.9, 0.2), Color(1.0, 0.86, 0.6), 0.6, 3.0])

func k_terminal() -> void:
	m("metal", Color("6d757f"))
	x(0, 0, -0.18, 0.72, 0.92, 0.5, 0.03)
	m("plastic", Color("20232a"))
	b.box(Vector3(0, 0.95, 0.0), Vector3(0.62, 0.035, 0.3), 0.01, Basis(Vector3.RIGHT, 0.18))
	x(0, 0.92, -0.28, 0.10, 0.16, 0.1)
	x(0, 1.06, -0.26, 0.66, 0.46, 0.06, 0.02)
	lit(Color(0.98, 0.72, 0.36) * 0.62)
	face(0, 1.09, -0.225, 0.60, 0.40)
	lit(Color(0.16, 0.09, 0.03))
	for i in 5:
		face(-0.08 - (i % 2) * 0.05, 1.41 - i * 0.065, -0.222, 0.36 - (i % 3) * 0.07, 0.025)
	lights.append([b.xf * Vector3(0, 1.3, 0.25), Color(1.0, 0.72, 0.4), 0.5, 2.2])
	stop(1.5, 0.7, 0.6, -0.2)

func k_alarm_panel() -> void:
	m("metal", Color("b23a2e"))
	x(0, 0.95, -0.42, 0.6, 0.8, 0.14, 0.02)
	m("plastic", Color("20232a"))
	x(0, 1.4, -0.34, 0.46, 0.24, 0.02)
	m("metal", Color("d9a21a"))
	x(0, 1.05, -0.32, 0.14, 0.24, 0.10, 0.02)
	var q := lamp(Vector3(0, 1.86, -0.36), 0.07)
	on(func():
		var off: bool = world.state.flags.has("alarm_off") or not world.state.alarm
		q.albedo_color = Color(0.4, 1.8, 0.5) if off else Color(3.0, 0.3, 0.2) * (0.25 + 0.75 * float(int(world._clock * 3.0) % 2)))

func k_lockdown_panel() -> void:
	m("metal", Color("2b2e36"))
	x(0, 1.75, -0.40, W, 1.35, 0.16, 0.03)
	m("metal", Color("8f959d"))
	x(0, 0, -0.42, W, 0.3, 0.12, 0.02)
	var l := say("", Vector3(0, 2.62, -0.31), 0.24, Color(0.16, 0.9, 1.0) * 1.6, Basis.IDENTITY, 0.0, true)
	var bar := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1, 0.22)
	bar.mesh = q
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bar.material_override = mat
	bar.transform = b.xf * Transform3D(Basis.IDENTITY, Vector3(0, 2.15, -0.31))
	var bx := bar.transform.basis
	root.add_child(bar)
	on(func():
		var ok: bool = world.state.solved.vents
		var c := Color(0.35, 1.7, 0.5) if ok else Color(0.16, 0.9, 1.0) * 1.7
		l.modulate = c
		mat.albedo_color = c
		var n := LsEngine.puzzle_target("vents")
		l.text = "%d / %d" % [world.puzzle_flow("vents"), n]
		bar.transform.basis = bx.scaled_local(Vector3(maxf(0.02, W * 0.8 * clampf(float(world.puzzle_flow("vents")) / float(n), 0.0, 1.2) / 1.2), 1, 1)))
	lights.append([b.xf * Vector3(0, 2.2, 0.6), Color(0.3, 0.85, 1.0), 1.0, 5.0])

func k_server_rack() -> void:
	m("metal", Color("23262d"))
	x(0, 0, 0, W, 2.1, 0.86, 0.015)
	for i in int(W):
		var cx := -W * 0.5 + 0.5 + i
		m("metal", Color("0f1115"))
		x(cx, 0.1, 0.432, 0.86, 1.92, 0.012, 0.0)
		m("metal", Color("3d434c"))
		for k in 9:
			x(cx, 0.18 + k * 0.205, 0.445, 0.80, 0.15, 0.012, 0.0)
		for k in 9:
			lit(pick([Color(0.35, 1.0, 0.45), Color(0.35, 1.0, 0.45), Color(1.0, 0.62, 0.2), Color(0.95, 0.95, 1.0)]), "led")
			var n := _rng.randi_range(2, 6)
			for j in n:
				x(cx - 0.34 + j * 0.055, 0.235 + k * 0.205, 0.453, 0.022, 0.022, 0.006, 0.0)
			lit(Color(0.9, 0.55, 0.2), "led")
			x(cx + 0.30, 0.235 + k * 0.205, 0.453, 0.06, 0.02, 0.006, 0.0)
	if _data.get("spark", false):
		steam.append(b.xf * Vector3(0.8, 1.9, 0.4))
	lights.append([b.xf * Vector3(0, 1.1, 0.9), Color(0.75, 0.95, 0.75), 0.35, 2.6])
	stop(2.1, W, 0.9)

func k_cctv() -> void:
	m("metal", Color("4a5058"))
	x(0, 0, -0.1, W * 0.98, 0.78, 0.8, 0.02)
	m("plastic", Color("20232a"))
	x(0, 1.2, -0.42, W * 0.98, 1.3, 0.12, 0.02)
	for i in 8:
		var cx := -W * 0.375 + (i % 4) * W * 0.25
		var y := 1.27 + (i / 4) * 0.62
		var sh := _rng.randf_range(0.25, 0.6)
		lit(Color(0.62, 0.70, 0.78) * sh)
		face(cx, y, -0.355, W * 0.23, 0.54)
		lit(Color(0.62, 0.70, 0.78) * sh * 0.45)
		face(cx - 0.1, y + 0.04, -0.352, W * 0.10, 0.22)
		face(cx + 0.22, y + 0.04, -0.352, W * 0.05, 0.36)
	m("plastic", Color("20232a"))
	b.box(Vector3(0, 0.80, 0.1), Vector3(1.2, 0.03, 0.3), 0.01)
	lights.append([b.xf * Vector3(0, 1.6, 0.4), Color(0.75, 0.85, 1.0), 0.9, 4.0])

# ---------------------------------------------------------------- lockers, cabinets, shelves

func k_locker() -> void:
	var c: Color = pick([Color("6f8597"), Color("6f8597"), Color("7d8a78")]) if shell.theme != "locker" else Color("5f7f6c")
	m("metal", c)
	var h := 1.95
	x(-0.42, 0, -0.18, 0.03, h, 0.6, 0.005)
	x(0.42, 0, -0.18, 0.03, h, 0.6, 0.005)
	x(0, h - 0.03, -0.18, 0.86, 0.03, 0.6, 0.005)
	x(0, 0, -0.18, 0.86, 0.10, 0.6, 0.005)
	m("metal", c.darkened(0.55))
	x(0, 0.1, -0.46, 0.82, h - 0.12, 0.02, 0.0)
	x(0, 1.55, -0.2, 0.80, 0.02, 0.5, 0.0)
	m("fabric", pick([Color("4a5a70"), Color("7a4a3a"), Color("55584a")]))
	x(0.1, 0.75, -0.3, 0.34, 0.75, 0.16, 0.05)
	var dent: bool = _data.get("dent", false)
	var door := part(Vector3(-0.41, 0.1, 0.12), func():
		m("metal", c.lightened(0.06))
		b.box(Vector3(0.41, (h - 0.13) * 0.5, 0), Vector3(0.80, h - 0.13, 0.025), 0.006, Basis(Vector3.RIGHT, 0.012 if dent else 0.0))
		m("metal", c.darkened(0.5))
		for k in 5:
			x(0.41, 1.45 + k * 0.05, 0.014, 0.34, 0.016, 0.006, 0.0)
			x(0.41, 0.18 + k * 0.05, 0.014, 0.34, 0.016, 0.006, 0.0)
		m("metal", STEEL)
		x(0.72, 0.95, 0.03, 0.04, 0.16, 0.03)
		m("plastic", PAPER)
		x(0.41, 1.30, 0.014, 0.16, 0.06, 0.004, 0.0))
	var pid: String = _data.id
	on(func():
		var inside: bool = world.hide_prop != null and is_instance_valid(world.hide_prop) and world.hide_prop.id == pid
		var to := 0.04 if inside else (-1.15 if world._search_prop != null and is_instance_valid(world._search_prop) and world._search_prop.id == pid
			else (-0.42 if world.state.searched.has(pid) else 0.0))
		door.set_meta("now", move_toward(float(door.get_meta("now", to)), to, 0.42))
		door.rotation.y = _leaf_yaw(door, float(door.get_meta("now"))))
	stop(1.95, 0.9, 0.65, -0.18)

func k_shelf() -> void:
	m("metal", Color("4f6f8f"))
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.42, 0.12]:
			x(s * (W * 0.5 - 0.05), 0, z, 0.05, 2.0, 0.05, 0.0)
	m("metal", Color("d0702a"))
	for y: float in [0.12, 0.72, 1.32, 1.92]:
		x(0, y, -0.15, W * 0.98, 0.05, 0.60, 0.0)
	for lv in 3:
		var cx := -W * 0.5 + 0.12
		while cx < W * 0.5 - 0.35:
			var w := _rng.randf_range(0.22, 0.5)
			var h := _rng.randf_range(0.16, 0.42)
			if _rng.randf() < 0.75:
				var k := _rng.randi() % 4
				if k < 2:
					m("cardboard", Color(1, 1, 1).darkened(_rng.randf() * 0.25))
					x(cx + w * 0.5, 0.17 + lv * 0.6, -0.15, w * 0.92, h, 0.42, 0.01, _rng.randf_range(-0.08, 0.08))
				elif k == 2:
					m("plastic", pick([Color("c2402f"), Color("3f6f8c"), Color("d9a21a"), Color("d9d9d2")]))
					round_(cx + w * 0.5, 0.17 + lv * 0.6, -0.12, [Vector2(0.0001, 0), Vector2(0.11, 0.0), Vector2(0.11, 0.26), Vector2(0.05, 0.31), Vector2(0.0001, 0.31)], 10)
				else:
					m("metal", pick([STEEL, Color("6d757f")]))
					x(cx + w * 0.5, 0.17 + lv * 0.6, -0.15, w * 0.9, h * 0.6, 0.36, 0.02)
			cx += w + 0.04
	stop(2.0, W, 0.65, -0.15)

func k_filing() -> void:
	m("metal", Color("8a919b"))
	x(0, 0, -0.18, 0.62, 1.32, 0.6, 0.015)
	for i in 4:
		m("metal", Color("a4abb5"))
		x(0, 0.05 + i * 0.315, 0.125, 0.56, 0.29, 0.02, 0.006)
		m("metal", DARK)
		x(0, 0.22 + i * 0.315, 0.145, 0.16, 0.025, 0.02, 0.0)

func k_gun_cabinet() -> void:
	m("metal", Color("4c5668"))
	x(0, 0, -0.2, W * 0.95, 1.9, 0.55, 0.02)
	m("metal", Color("15171c"))
	x(0, 0.35, 0.078, W * 0.86, 1.35, 0.01, 0.0)
	var gun := part(Vector3(0, 0, 0), func():
		for i in 4:
			b.xf = Transform3D(Basis(Vector3.BACK, PI * 0.5) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(-0.6 + i * 0.4, 1.0 + (i % 2) * 0.3, 0.10))
			held(b, "pistol")
		b.xf = Transform3D.IDENTITY)
	lit(Color(0.45, 0.50, 0.58), "glass")
	face(0, 0.35, 0.12, W * 0.86, 1.35)
	on(func(): gun.visible = not world.nash.has_pistol)
	stop(1.9, W, 0.6, -0.2)

func k_riot_rack() -> void:
	m("metal", Color("4c5668"))
	x(0, 0.1, -0.44, W * 0.98, 2.0, 0.08, 0.01)
	for i in int(W):
		var cx := -W * 0.5 + 0.5 + i
		lit(Color(0.62, 0.72, 0.85), "glass")
		b.box(Vector3(cx, 0.95, -0.22), Vector3(0.56, 1.0, 0.03), 0.0)
		m("plastic", Color("20232a"))
		x(cx, 1.05, -0.2, 0.4, 0.14, 0.02)
		round_(cx, 1.72, -0.25, [Vector2(0.15, 0.0), Vector2(0.16, 0.12), Vector2(0.11, 0.22), Vector2(0.0001, 0.26)], 12)
	stop(2.0, W, 0.4, -0.35)

func k_first_aid() -> void:
	m("plastic", Color("e8e8e4"))
	x(0, 1.15, -0.41, 0.52, 0.46, 0.18, 0.02)
	m("plastic", Color("c2302a"))
	x(0, 1.24, -0.315, 0.09, 0.28, 0.01, 0.0)
	x(0, 1.335, -0.315, 0.28, 0.09, 0.01, 0.0)

func k_tool_cage() -> void:
	m("metal", Color("d9a21a"))
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.42, 0.42]:
			x(s * (W * 0.5 - 0.05), 0, z, 0.06, 2.1, 0.06)
	x(0, 2.05, 0.42, W * 0.96, 0.05, 0.05)
	x(0, 1.0, 0.42, W * 0.96, 0.04, 0.04)
	m("metal", Color("8f959d"))
	for i in int(W * 8):
		x(-W * 0.48 + i * 0.125, 0.0, 0.42, 0.012, 2.05, 0.012, 0.0)
	for i in 12:
		x(0, 0.12 + i * 0.16, 0.42, W * 0.94, 0.012, 0.012, 0.0)
	m("wood", WOOD)
	x(0, 0.8, -0.2, W * 0.9, 0.05, 0.5)
	m("metal", Color("c2402f"))
	x(-0.8, 0.85, -0.2, 0.5, 0.26, 0.26, 0.02)
	m("metal", STEEL)
	b.tube([Vector3(0.1, 0.88, -0.1), Vector3(0.75, 0.90, -0.28)], 0.02, -1.0, 6)
	stop(2.05)

func k_crate() -> void:
	m("wood", WOOD.lightened(0.05))
	x(0, 0, 0, 0.94, 0.94, 0.94, 0.012)
	m("wood", WOOD.darkened(0.22))
	for s: float in [-1.0, 1.0]:
		for y: float in [0.0, 0.82]:
			x(0, y, s * 0.475, 0.96, 0.12, 0.03, 0.006)
			x(s * 0.475, y, 0, 0.03, 0.12, 0.96, 0.006)
		x(s * 0.42, 0.1, 0.475, 0.11, 0.74, 0.03, 0.006)
		x(s * 0.42, 0.1, -0.475, 0.11, 0.74, 0.03, 0.006)

func k_boxes() -> void:
	for i in int(W * 2.4):
		var h := _rng.randf_range(0.32, 0.55)
		var w := _rng.randf_range(0.42, 0.62)
		m("cardboard", Color.WHITE.darkened(_rng.randf() * 0.2))
		var cx := -W * 0.5 + 0.35 + (i % int(W * 1.5)) * 0.62
		var up := 0.0 if i < int(W * 1.5) else 0.5
		x(cx, up, _rng.randf_range(-0.15, 0.1), w, h, 0.5, 0.012, _rng.randf_range(-0.2, 0.2))
		m("plastic", Color("c9b27a"))
		x(cx, up + h, -0.02, 0.06, 0.004, 0.45, 0.0)

func k_pallet() -> void:
	m("wood", WOOD.darkened(0.1))
	for i in 6:
		x(-W * 0.45 + i * W * 0.18, 0.10, 0, W * 0.13, 0.025, 0.95, 0.0)
	for z: float in [-0.4, 0.0, 0.4]:
		x(0, 0, z, W * 0.96, 0.10, 0.09, 0.0)
	for i in 4:
		m("cardboard", Color.WHITE.darkened(_rng.randf() * 0.2))
		x(-W * 0.24 + (i % 2) * W * 0.48, 0.125 + (i / 2) * 0.5, 0, W * 0.44, 0.49, 0.85, 0.012, _rng.randf_range(-0.04, 0.04))
	lit(Color(0.62, 0.66, 0.7), "glass")
	face(0, 0.12, 0.45, W * 0.94, 1.0)

# ---------------------------------------------------------------- office

func _screen(cx: float, z: float, on_: bool, yaw := 0.0) -> void:
	var was := b.xf
	b.xf = b.xf * Transform3D(Basis(Vector3.UP, yaw), Vector3(cx, 0, z))
	m("plastic", Color("20232a"))
	x(0, 0.75, 0, 0.22, 0.02, 0.18)
	x(0, 0.76, -0.02, 0.05, 0.14, 0.04)
	x(0, 0.86, 0, 0.56, 0.34, 0.035, 0.01)
	if on_:
		lit(pick([Color(0.62, 0.5, 0.95), Color(0.92, 0.92, 0.96), Color(0.95, 0.8, 0.6)]) * 0.5)
	else:
		lit(Color(0.03, 0.03, 0.04))
	face(0, 0.88, 0.019, 0.52, 0.30)
	b.xf = was

func _chair(cx: float, cz: float, yaw: float, c: Color) -> void:
	var was := b.xf
	b.xf = b.xf * Transform3D(Basis(Vector3.UP, yaw), Vector3(cx, 0, cz))
	m("plastic", Color("23262d"))
	for i in 5:
		var a := i * TAU / 5.0
		b.box(Vector3(sin(a) * 0.14, 0.06, cos(a) * 0.14), Vector3(0.04, 0.04, 0.28), 0.0, Basis(Vector3.UP, a))
	x(0, 0.06, 0, 0.05, 0.36, 0.05, 0.0)
	m("fabric", c)
	x(0, 0.42, 0, 0.46, 0.08, 0.46, 0.035)
	b.box(Vector3(0, 0.80, -0.23), Vector3(0.42, 0.5, 0.07), 0.03, Basis(Vector3.RIGHT, -0.12))
	b.xf = was

func k_desk() -> void:
	var wood := Color("c7a67a") if shell.theme != "lobby" else Color("8a6a4c")
	if shell.theme == "lobby":
		m("wood", wood)
		x(0, 0, 0.30, W * 0.98, 1.05, 0.10, 0.02)
		x(0, 1.05, 0.22, W, 0.05, 0.42, 0.02)
		m("panels", PURPLE)
		x(0, 0.35, 0.36, W * 0.5, 0.34, 0.02)
		say(tr(LsText.SIGNS.company), Vector3(0, 0.52, 0.375), 0.2, Color.WHITE, Basis.IDENTITY, W * 0.46)
	m("wood", wood)
	x(0, 0.70, -0.05, W * 0.96, 0.045, 0.78, 0.01)
	m("metal", Color("8f959d"))
	for s: float in [-1.0, 1.0]:
		x(s * (W * 0.46), 0, -0.05, 0.04, 0.70, 0.70)
	m("metal", Color("a4abb5"))
	x(W * 0.32, 0.08, -0.1, 0.42, 0.60, 0.55, 0.015)
	m("metal", DARK)
	for i in 3:
		x(W * 0.32, 0.22 + i * 0.2, 0.18, 0.14, 0.02, 0.02, 0.0)
	if shell.theme in ["office", "security"]:
		m("fabric", Color("7a7590"))
		x(0, 0.55, -0.45, W * 0.98, 0.75, 0.05, 0.015)
	_screen(-W * 0.18, -0.22, _rng.randf() < 0.6, _rng.randf_range(-0.25, 0.25))
	if W > 3.5:
		_screen(W * 0.12, -0.22, _rng.randf() < 0.5, _rng.randf_range(-0.25, 0.25))
	m("plastic", Color("33363d"))
	x(-W * 0.18, 0.745, 0.10, 0.44, 0.02, 0.15)
	m("plastic", PAPER)
	for i in _rng.randi_range(1, 4):
		x(_rng.randf_range(-W * 0.42, W * 0.42), 0.745 + i * 0.003, _rng.randf_range(-0.1, 0.2), 0.21, 0.004, 0.29, 0.0, _rng.randf_range(-0.6, 0.6))
	m("ceramic" if false else "plastic", pick([Color("c2402f"), Color("e8e8e4"), PURPLE]))
	round_(W * 0.06, 0.745, 0.12, [Vector2(0.0001, 0.0), Vector2(0.038, 0.0), Vector2(0.04, 0.09), Vector2(0.033, 0.09), Vector2(0.03, 0.02), Vector2(0.0001, 0.02)], 10)
	if shell.theme != "lobby":
		_chair(-W * 0.18 + _rng.randf_range(-0.1, 0.1), 0.30, PI + _rng.randf_range(-0.7, 0.7), pick([Color("4a4660"), Color("4a4660"), Color("6e2f3a")]))

func k_chair() -> void:
	_chair(0, 0, _rng.randf() * TAU, Color("4a4660"))

func k_whiteboard() -> void:
	m("plastic", Color("f1f1ee"))
	x(0, 0.95, -0.45, W * 0.92, 1.15, 0.03, 0.0)
	m("metal", STEEL)
	x(0, 0.92, -0.43, W * 0.94, 0.03, 0.08)
	x(0, 2.10, -0.45, W * 0.94, 0.03, 0.05)
	for i in 7:
		m("plastic", pick([Color("3357a8"), Color("b02a2a"), Color("2a2a2e")]))
		b.box(Vector3(_rng.randf_range(-W * 0.32, W * 0.32), _rng.randf_range(1.15, 1.95), -0.432), Vector3(_rng.randf_range(0.15, 0.7), 0.018, 0.002), 0.0, Basis(Vector3.BACK, _rng.randf_range(-0.12, 0.12)))

func k_printer() -> void:
	m("plastic", Color("d6d6d2"))
	x(0, 0, -0.1, 1.2, 0.95, 0.66, 0.04)
	m("plastic", Color("4a4d55"))
	x(0, 0.95, -0.12, 1.15, 0.14, 0.6, 0.03)
	x(0.35, 1.05, 0.16, 0.32, 0.03, 0.2)
	lit(Color(1.0, 0.65, 0.3))
	b.quad(Vector3(0.24, 1.085, 0.22), Vector3(0.46, 1.085, 0.22), Vector3(0.46, 1.085, 0.12), Vector3(0.24, 1.085, 0.12))
	m("plastic", PAPER)
	x(-0.2, 0.62, 0.28, 0.3, 0.02, 0.2, 0.0)

func k_corkboard() -> void:
	m("wood", WOOD.darkened(0.2))
	x(0, 1.05, -0.46, 0.94, 0.94, 0.04)
	m("cardboard", Color(0.95, 0.78, 0.6))
	x(0, 1.10, -0.44, 0.84, 0.84, 0.02, 0.0)
	for i in 6:
		m("plastic", pick([PAPER, PAPER, Color("f2d95c"), Color("e8a0b0")]))
		b.box(Vector3(-0.26 + (i % 3) * 0.26, 1.32 + (i / 3) * 0.36, -0.427 + i * 0.001), Vector3(0.19, 0.24, 0.003), 0.0, Basis(Vector3.BACK, _rng.randf_range(-0.15, 0.15)))

## Thirty-six framed portraits of Gary.
func k_eotm_wall() -> void:
	say(tr(LsText.SIGNS.eotm), Vector3(0, 2.62, -0.47), 0.26, Color("6a3fd6"), Basis.IDENTITY, W * 0.8)
	for i in 36:
		var cx := -W * 0.5 + 0.55 + (i % 18) * (W - 1.1) / 17.0
		var y := 1.12 + (i / 18) * 0.68
		m("metal", Color("c9a227"))
		x(cx, y, -0.47, 0.48, 0.58, 0.035, 0.008)
		m("plastic", pick([Color("5b3aa8"), Color("3d5f8a"), Color("7a7f88"), Color("8a4a3a")]))
		face(cx, y + 0.05, -0.449, 0.38, 0.48)
		m("plastic", Color("e6b48f"))
		b.box(Vector3(cx + _rng.randf_range(-0.02, 0.02), y + 0.33, -0.446), Vector3(0.13, 0.17, 0.004), 0.0)
		m("plastic", Color("8a5a24"))
		b.box(Vector3(cx, y + 0.425, -0.443), Vector3(0.145, 0.055, 0.004), 0.0)
		m("plastic", PAPER)
		b.box(Vector3(cx, y + 0.14, -0.446), Vector3(0.26, 0.15, 0.004), 0.0)
		m("plastic", Color("33241c"))
		if i % 4 == 1:
			b.box(Vector3(cx, y + 0.345, -0.441), Vector3(0.13, 0.03, 0.003), 0.0)

func k_banner() -> void:
	m("plastic", PURPLE)
	var n := 10
	for i in n:
		var u0 := -W * 0.5 + i * W / n
		var u1 := u0 + W / n
		var s0 := -0.28 * (1.0 - pow(u0 / (W * 0.5), 2.0))
		var s1 := -0.28 * (1.0 - pow(u1 / (W * 0.5), 2.0))
		b.quad(Vector3(u0, 2.2 + s0, -0.40), Vector3(u1, 2.2 + s1, -0.40), Vector3(u1, 2.85 + s1, -0.44), Vector3(u0, 2.85 + s0, -0.44))
	say(tr(_data.text), Vector3(0, 2.26, -0.38), 0.34, Color.WHITE, Basis.IDENTITY, W * 0.7)
	for i in 8:
		m("plastic", pick([Color("e84a8a"), Color("f2c53d"), PURPLE, Color("f0f0f0")]))
		var c := Vector3(-W * 0.48 + (i % 4) * 0.16 + (W * 0.80 if i > 3 else 0.0), 2.05 + (i % 3) * 0.22, -0.28)
		b.lathe(c, [Vector2(0.0001, -0.15), Vector2(0.08, -0.11), Vector2(0.13, 0.0), Vector2(0.10, 0.10), Vector2(0.0001, 0.15)], 10)

func k_cake() -> void:
	m("plastic", Color("f4f2ee"))
	x(0, 0.72, 0, W * 0.98, 0.04, 0.85, 0.01)
	m("fabric", Color("e8e4f4"))
	x(0, 0.35, 0.42, W * 0.98, 0.38, 0.02, 0.0)
	m("metal", STEEL)
	for s: float in [-1.0, 1.0]:
		x(s * W * 0.44, 0, 0, 0.05, 0.72, 0.6)
	m("plastic", Color("f0e6ea"))
	round_(0, 0.76, 0, [Vector2(0.0001, 0.0), Vector2(0.36, 0.0), Vector2(0.36, 0.18), Vector2(0.24, 0.19), Vector2(0.24, 0.34), Vector2(0.0001, 0.35)], 20)
	m("plastic", Color("e84a8a"))
	round_(0, 0.93, 0, [Vector2(0.37, 0.0), Vector2(0.38, 0.02), Vector2(0.25, 0.03)], 20)
	for i in 6:
		m("plastic", pick([Color("f2c53d"), PURPLE, Color("f0f0f0")]))
		round_(-W * 0.42 + i * 0.16 + (W * 0.36 if i > 2 else 0.0), 0.76, 0.15, [Vector2(0.03, 0.0), Vector2(0.04, 0.11), Vector2(0.036, 0.11)], 8)

func k_plaque() -> void:
	m("wood", Color("7a4f30"))
	x(0, 1.25, -0.46, 0.62, 0.5, 0.05, 0.015)
	m("metal", Color("d8b04a"))
	x(0, 1.31, -0.43, 0.5, 0.38, 0.015, 0.0)
	m("metal", Color("6a4f1c"))
	for i in 4:
		x(0, 1.38 + i * 0.07, -0.421, 0.36 - (i % 2) * 0.1, 0.018, 0.003, 0.0)

func k_poster() -> void:
	if _data.get("product", false):
		m("metal", DARK)
		x(0, 1.0, -0.47, 1.12, 1.55, 0.04)
		m("plastic", PURPLE)
		face(0, 1.05, -0.448, 1.02, 1.45)
		m("plastic", Color("f0ecff"))
		for i in 8:
			b.box(Vector3(0, 1.95, -0.445), Vector3(0.045, 0.52, 0.002), 0.0, Basis(Vector3.BACK, i * PI / 8.0))
		say(tr(LsText.SIGNS.product), Vector3(0, 1.45, -0.44), 0.17, Color.WHITE, Basis.IDENTITY, 0.9)
		say(tr(LsText.SIGNS.product_tag), Vector3(0, 1.26, -0.44), 0.085, Color(0.9, 0.86, 1.0), Basis.IDENTITY, 0.8)
		return
	var t := tr(str(LsText.SIGNS.get(_data.get("sign", ""), "")))
	m("metal", Color("e8eaee"))
	x(0, 1.95, -0.47, W * 0.94, 0.42, 0.04, 0.01)
	m("plastic", PURPLE)
	x(0, 1.95, -0.447, W * 0.94, 0.05, 0.01, 0.0)
	say(t, Vector3(0, 2.19, -0.445), 0.24, Color("23262d"), Basis.IDENTITY, W * 0.86)

func k_rug() -> void:
	m("fabric", Color("4b3a78"), 2.0)
	x(0, 0.0, 0, W * 0.96, 0.015, D * 0.96, 0.0)
	m("fabric", Color("cfc8e6"), 2.0)
	for s: float in [-1.0, 1.0]:
		x(s * W * 0.42, 0.012, 0, 0.06, 0.006, D * 0.84, 0.0)
		x(0, 0.012, s * D * 0.42, W * 0.84, 0.006, 0.06, 0.0)

func k_doormat() -> void:
	m("fabric", Color("3a3d44"), 2.0)
	x(0, 0.0, 0, W * 0.9, 0.02, 0.8, 0.0)

func k_pillar() -> void:
	m("panels", Color("d9d6e4"))
	x(0, 0, 0, W * 0.86, shell.high, D * 0.86, 0.05)
	m("metal", Color("6a3fd6"))
	x(0, 0.95, 0, W * 0.88, 0.07, D * 0.88, 0.02)
	m("plastic", DARK)
	x(0, 0, 0, W * 0.89, 0.16, D * 0.89, 0.02)
	stop(shell.high, W * 0.88, D * 0.88)

# ---------------------------------------------------------------- lobby, break room, kitchen

func k_sofa() -> void:
	m("fabric", Color("6d5a9c"), 2.0)
	x(0, 0.14, -0.02, W * 0.96, 0.28, 0.80, 0.05)
	b.box(Vector3(0, 0.66, -0.34), Vector3(W * 0.96, 0.62, 0.22), 0.07, Basis(Vector3.RIGHT, -0.1))
	for s: float in [-1.0, 1.0]:
		x(s * W * 0.455, 0.14, 0, 0.2, 0.52, 0.82, 0.06)
	m("fabric", Color("7f6bb0"), 2.0)
	for i in int(W):
		x(-W * 0.5 + 0.5 + i * (W - 1.0) / maxf(1.0, W - 1.0) * 0.86 + 0.07 * (W - 1.0), 0.40, 0.05, 0.80, 0.13, 0.62, 0.05)

func k_coffee_table() -> void:
	lit(Color(0.6, 0.66, 0.74), "glass")
	b.quad(Vector3(-W * 0.45, 0.42, 0.36), Vector3(W * 0.45, 0.42, 0.36), Vector3(W * 0.45, 0.42, -0.36), Vector3(-W * 0.45, 0.42, -0.36))
	m("wood", Color("8a6a4c"))
	x(0, 0.30, 0, W * 0.9, 0.04, 0.7, 0.01)
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			x(s * W * 0.4, 0, z * 0.28, 0.06, 0.42, 0.06, 0.0)
	m("plastic", Color("c2402f"))
	x(0.2, 0.345, 0.05, 0.22, 0.015, 0.29, 0.0, 0.3)

func k_tv() -> void:
	m("plastic", Color("15171c"))
	x(0, 1.55, -0.43, 1.75, 1.02, 0.07, 0.015)
	var l := say(tr(LsText.SIGNS.product), Vector3(0, 2.16, -0.385), 0.24, Color(1.4, 1.3, 1.7), Basis.IDENTITY, 1.4, true)
	lit(PURPLE * 0.75)
	face(0, 1.60, -0.392, 1.66, 0.92)
	on(func(): l.modulate = Color(2.2, 0.5, 0.4) if world.state.alarm and int(world._clock * 1.6) % 2 == 0 else Color(1.4, 1.3, 1.7))
	lights.append([b.xf * Vector3(0, 2.0, 0.3), Color(0.7, 0.5, 1.0), 0.7, 3.5])

func k_plant() -> void:
	m("plastic", pick([Color("d9d6ce"), Color("6a6d75"), Color("a8623a")]))
	round_(0, 0, 0, [Vector2(0.0001, 0.0), Vector2(0.17, 0.0), Vector2(0.24, 0.42), Vector2(0.21, 0.42), Vector2(0.20, 0.36), Vector2(0.0001, 0.36)], 14)
	_leaves(Vector3(0, 0.36, 0), 11, 0.75, 0.34)

## A bunch of leaf cards (atlas tex/leaves.webp, four pictures side by side).
func _leaves(at: Vector3, n: int, high: float, wide: float, c := Color(0.62, 0.86, 0.55)) -> void:
	b.dull()
	b.mat = "leaf"
	for i in n:
		var a := i * 2.4 + _rng.randf() * 0.5
		var lean := _rng.randf_range(0.1, 0.55)
		var h := high * _rng.randf_range(0.75, 1.15)
		var q := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, lean)
		var k := float(_rng.randi() % 4) * 0.25
		b.tint(c.darkened(_rng.randf() * 0.35))
		b.quad(at + q * Vector3(-wide, 0, 0), at + q * Vector3(wide, 0, 0), at + q * Vector3(wide, h, 0), at + q * Vector3(-wide, h, 0),
			[Vector2(k + 0.004, 1), Vector2(k + 0.246, 1), Vector2(k + 0.246, 0), Vector2(k + 0.004, 0)], 0.0, 1.0)
	b.dull()

func k_planter() -> void:
	m("concrete", Color("c9c4ba"))
	x(0, 0, 0, W * 0.94, 0.55, 0.8, 0.04)
	m("grass", Color(0.45, 0.36, 0.28))
	x(0, 0.50, 0, W * 0.84, 0.07, 0.66, 0.0)
	for i in 3:
		_leaves(Vector3(-W * 0.3 + i * W * 0.3, 0.52, 0), 6, 0.6, 0.32)

func k_water_cooler() -> void:
	m("plastic", Color("e4e6e8"))
	x(0, 0, -0.2, 0.36, 0.98, 0.36, 0.03)
	m("plastic", DARK)
	x(0, 0.68, -0.02, 0.24, 0.18, 0.02)
	lit(Color(0.45, 0.66, 0.95), "glass")
	round_(0, 0.98, -0.2, [Vector2(0.06, 0.0), Vector2(0.15, 0.07), Vector2(0.15, 0.34), Vector2(0.10, 0.42), Vector2(0.0001, 0.43)], 14)

func k_vending() -> void:
	m("metal", Color("8a2a3a"))
	x(0, 0, -0.12, 0.96, 1.92, 0.74, 0.03)
	m("plastic", Color("101216"))
	x(-0.10, 0.55, 0.252, 0.66, 1.22, 0.01, 0.0)
	for r in 5:
		for i in 5:
			lit(pick([Color(0.95, 0.4, 0.25), Color(0.95, 0.8, 0.3), Color(0.5, 0.8, 0.4), Color(0.9, 0.88, 0.82), Color(0.62, 0.45, 0.95)]) * 0.55)
			x(-0.35 + i * 0.125, 0.62 + r * 0.23, 0.258, 0.085, 0.15, 0.012, 0.0)
	lit(Color(0.7, 0.75, 0.8), "glass")
	face(-0.10, 0.55, 0.285, 0.66, 1.22)
	m("plastic", Color("20232a"))
	x(0.36, 0.95, 0.255, 0.17, 0.5, 0.02)
	x(-0.08, 0.22, 0.255, 0.6, 0.2, 0.02)
	lit(Color(1.0, 0.86, 0.6))
	x(0, 1.80, 0.252, 0.9, 0.09, 0.012, 0.0)
	say("$%d" % int(world.VENDING_PRICE), Vector3(0.36, 1.36, 0.27), 0.10, Color(1.7, 1.2, 0.4), Basis.IDENTITY, 0.0, true)
	lights.append([b.xf * Vector3(0, 1.3, 0.7), Color(1.0, 0.86, 0.66), 0.8, 3.2])
	stop(1.92, 0.98, 0.8, -0.1)

func k_fridge() -> void:
	m("metal", Color("d6dadf"))
	x(0, 0, -0.14, 0.86, 1.85, 0.70, 0.04)
	m("metal", DARK)
	x(0, 1.22, 0.212, 0.84, 0.012, 0.006, 0.0)
	x(-0.34, 1.30, 0.235, 0.035, 0.36, 0.04)
	x(-0.34, 0.72, 0.235, 0.035, 0.42, 0.04)
	stop(1.85, 0.9, 0.75, -0.12)

func k_counter() -> void:
	m("wood", Color("d6cfc2"))
	x(0, 0, -0.12, W, 0.86, 0.70, 0.01)
	m("stone", Color("6d6a74"))
	x(0, 0.86, -0.10, W, 0.05, 0.76, 0.01)
	m("metal", STEEL)
	for i in int(W):
		x(-W * 0.5 + 0.5 + i, 0.74, 0.245, 0.3, 0.025, 0.02, 0.0)
	x(-W * 0.2, 0.86, -0.1, 0.6, 0.055, 0.42, 0.01)
	b.tube([Vector3(-W * 0.2, 0.9, -0.38), Vector3(-W * 0.2, 1.22, -0.38), Vector3(-W * 0.2, 1.24, -0.2), Vector3(-W * 0.2, 1.14, -0.18)], 0.02, -1.0, 7)
	m("plastic", Color("20232a"))
	x(W * 0.25, 0.91, -0.2, 0.5, 0.30, 0.36, 0.02)
	lit(Color(0.5, 1.0, 0.6) * 0.6)
	face(W * 0.25 + 0.18, 1.12, -0.018, 0.09, 0.04)
	m("plastic", Color("c2402f"))
	x(W * 0.42, 0.91, -0.15, 0.2, 0.34, 0.24, 0.02)

func k_kitchen() -> void:
	m("metal", Color("c3c8ce"))
	x(0, 0, -0.10, W, 0.90, 0.76, 0.01)
	m("metal", Color("15171c"))
	for i in 4:
		x(-W * 0.34 + (i % 2) * 0.42, 0.90, -0.26 + (i / 2) * 0.34, 0.32, 0.03, 0.26, 0.01)
	x(-W * 0.31, 0.2, 0.285, 0.85, 0.5, 0.012, 0.0)
	m("metal", STEEL)
	round_(-W * 0.34, 0.93, -0.22, [Vector2(0.15, 0.0), Vector2(0.15, 0.2), Vector2(0.14, 0.2), Vector2(0.14, 0.02), Vector2(0.0001, 0.02)], 14)
	x(0, 1.75, -0.22, W * 0.55, 0.42, 0.55, 0.05)
	x(-W * 0.1, 2.17, -0.3, 0.45, shell.high - 2.17, 0.35, 0.02)
	x(W * 0.30, 0.90, -0.12, 1.2, 0.03, 0.55, 0.01)
	for i in 7:
		b.tube([Vector3(W * 0.12 + i * 0.16, 1.62, -0.4), Vector3(W * 0.12 + i * 0.16, 1.32, -0.38)], 0.012, -1.0, 5)
	m("wood", WOOD)
	x(W * 0.08, 0.90, 0.0, 0.42, 0.035, 0.3, 0.005)
	lights.append([b.xf * Vector3(0, 1.65, 0.1), Color(1.0, 0.9, 0.72), 0.9, 3.5])

func k_cafe_table() -> void:
	m("plastic", Color("ded9cc"))
	x(0, 0.72, 0, W * 0.96, 0.05, 0.72, 0.015)
	m("metal", Color("8f959d"))
	for s: float in [-1.0, 1.0]:
		x(s * W * 0.36, 0, 0, 0.08, 0.72, 0.5)
	for i in int(W):
		m("plastic", Color("c2582f"))
		round_(-W * 0.5 + 0.5 + i, 0.42, 0.52, [Vector2(0.0001, 0.0), Vector2(0.17, 0.0), Vector2(0.17, 0.04), Vector2(0.0001, 0.05)], 12)
		round_(-W * 0.5 + 0.5 + i, 0.42, -0.52, [Vector2(0.0001, 0.0), Vector2(0.17, 0.0), Vector2(0.17, 0.04), Vector2(0.0001, 0.05)], 12)
		m("metal", Color("6d757f"))
		x(-W * 0.5 + 0.5 + i, 0, 0.52, 0.05, 0.42, 0.05, 0.0)
		x(-W * 0.5 + 0.5 + i, 0, -0.52, 0.05, 0.42, 0.05, 0.0)
	for i in 3:
		m("plastic", pick([Color("b8604a"), Color("6d757f"), Color("5f7f6c")]))
		var cx := _rng.randf_range(-W * 0.4, W * 0.4)
		x(cx, 0.77, 0.12, 0.40, 0.02, 0.28, 0.008, _rng.randf_range(-0.4, 0.4))
		m("plastic", Color("f1f1ee"))
		round_(cx, 0.79, 0.12, [Vector2(0.0001, 0.0), Vector2(0.10, 0.012), Vector2(0.095, 0.012), Vector2(0.0001, 0.004)], 12)

func k_table() -> void:
	m("wood", Color("c7a67a"))
	x(0, 0.70, 0, W * 0.92, 0.045, 0.85, 0.015)
	m("metal", Color("8f959d"))
	x(0, 0, 0, 0.1, 0.70, 0.1)
	x(0, 0, 0, 0.8, 0.04, 0.6)
	m("plastic", PAPER)
	x(0.2, 0.745, 0.1, 0.21, 0.004, 0.29, 0.0, 0.5)

func k_bench() -> void:
	m("wood", WOOD.lightened(0.08))
	for z: float in [-0.13, 0.0, 0.13]:
		x(0, 0.42, z, W * 0.96, 0.035, 0.115, 0.01)
	m("metal", Color("565c65"))
	for i in int(W * 0.5) + 1:
		x(-W * 0.42 + i * W * 0.84 / maxf(1.0, int(W * 0.5)), 0, 0, 0.05, 0.42, 0.34)

func k_trash() -> void:
	m("plastic", Color("4a4d55"))
	round_(0, 0, -0.08, [Vector2(0.0001, 0.0), Vector2(0.20, 0.0), Vector2(0.26, 0.72), Vector2(0.27, 0.74), Vector2(0.24, 0.74), Vector2(0.22, 0.62), Vector2(0.0001, 0.60)], 14)
	m("plastic", PAPER)
	b.box(Vector3(0.05, 0.66, -0.05), Vector3(0.18, 0.14, 0.16), 0.03, Basis(Vector3(1, 1, 0).normalized(), 0.6))

func k_wet_sign() -> void:
	m("plastic", Color("f2c53d"))
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(0, 0.31, s * 0.11), Vector3(0.30, 0.62, 0.015), 0.004, Basis(Vector3.RIGHT, -s * 0.34))
	say("!", b.xf.basis.inverse() * Vector3.ZERO + Vector3(0, 0.33, 0.13), 0.32, Color("23262d"), Basis(Vector3.RIGHT, -0.34))

func k_window() -> void:
	m("metal", Color("c9ccd3"))
	for s: float in [-1.0, 1.0]:
		x(s * W * 0.48, 0.85, -0.45, 0.07, 1.5, 0.12)
	x(0, 0.85, -0.45, W, 0.07, 0.14)
	x(0, 2.32, -0.45, W, 0.07, 0.12)
	lit(Color(0.05, 0.06, 0.10))
	face(0, 0.9, -0.485, W * 0.94, 1.42)
	var pane := part(Vector3(0, 0, 0), func():
		lit(Color(0.5, 0.58, 0.68), "glass")
		face(0, 0.9, -0.44, W * 0.94, 1.42))
	var shards := part(Vector3(0, 0, 0), func():
		m("plastic", Color(0.75, 0.84, 0.92))
		var g := RandomNumberGenerator.new()
		g.seed = 5
		for i in 16:
			var s := -1.0 if i % 2 else 1.0
			var p := Vector3(g.randf_range(-W * 0.45, W * 0.45), 0.92 if i < 9 else 2.3, -0.44)
			var h := g.randf_range(0.1, 0.35) * (1.0 if i < 9 else -1.0)
			b.poly([p + Vector3(-0.07 * signf(h), 0, 0), p + Vector3(0.07 * signf(h), 0, 0), p + Vector3(0.03 * s, h, 0)])
		for i in 26:
			var p := Vector3(g.randf_range(-W * 0.6, W * 0.6), 0.015, g.randf_range(-0.3, 1.2))
			b.poly([p, p + Vector3(0.09, 0, 0.02), p + Vector3(0.03, 0.01, -0.07)]))
	on(func():
		var broken: bool = world.state.flags.has("window_broken")
		pane.visible = not broken
		shards.visible = broken)

# ---------------------------------------------------------------- outside

func k_parking() -> void:
	var n := int(W / float(_data.get("spot", 2)))
	b.wet = 0.5
	m("plastic", Color("e6e4d8"))
	for i in n + 1:
		b.box(Vector3(-W * 0.5 + i * W / n, 0.006, 0), Vector3(0.10, 0.006, D * 0.96), 0.0, Basis.IDENTITY, ["-y"])
	var z := -D * 0.48 if _data.get("nose", "up") == "up" else D * 0.48
	b.box(Vector3(0, 0.006, z), Vector3(W, 0.006, 0.10), 0.0, Basis.IDENTITY, ["-y"])
	b.wet = 0.0
	if _data.has("label"):
		var i := int(_data.get("label_spot", 0))
		say(tr(str(LsText.SIGNS[_data.label])), Vector3(-W * 0.5 + (i + 0.5) * W / n, 0.016, D * 0.42), 0.34, Color("e6e4d8"), Basis(Vector3.RIGHT, -PI * 0.5), W / n * 0.8)
	m("concrete", Color("c9c4ba"))
	for i in n:
		x(-W * 0.5 + (i + 0.5) * W / n, 0, z * 0.88, W / n * 0.7, 0.11, 0.14, 0.03)

func k_arrow() -> void:
	var a: float = {"up": 0.0, "left": PI * 0.5, "down": PI, "right": -PI * 0.5}[_data.dir]
	var was := b.xf
	b.xf = b.xf * Transform3D(Basis(Vector3.UP, a), Vector3(0, 0.008, 0))
	m("plastic", Color("e6e4d8"))
	b.quad(Vector3(-0.09, 0, 0.75), Vector3(0.09, 0, 0.75), Vector3(0.09, 0, -0.15), Vector3(-0.09, 0, -0.15))
	b.poly([Vector3(-0.28, 0, -0.15), Vector3(0.28, 0, -0.15), Vector3(0, 0, -0.75)])
	b.xf = was

func k_dock_stripes() -> void:
	for i in int(D * 2):
		m("plastic", Color("e0a91e") if i % 2 else Color("23262d"))
		b.box(Vector3(0, 0.006, -D * 0.5 + 0.25 + i * 0.5), Vector3(0.3, 0.006, 0.5), 0.0, Basis.IDENTITY, ["-y"])

func k_sidewalk() -> void:
	b.wet = 0.8
	m("paving", Color("c9c4bc"))
	x(0, 0.0, 0, W, 0.02, D, 0.0)
	b.wet = 0.0

func k_lawn() -> void:
	m("grass", Color(0.95, 0.95, 0.85))
	x(0, 0.0, 0, W, 0.05, D, 0.0)
	m("concrete", Color("b9b4aa"))
	for s: float in [-1.0, 1.0]:
		x(s * W * 0.5, 0, 0, 0.12, 0.12, D, 0.02)
		x(0, 0, s * D * 0.5, W, 0.12, 0.12, 0.02)

func k_bush() -> void:
	for i in 4:
		m("hedge", Color(0.8, 0.92, 0.7).darkened(_rng.randf() * 0.2))
		var c := Vector3(_rng.randf_range(-0.2, 0.2), 0, _rng.randf_range(-0.2, 0.2))
		var r := _rng.randf_range(0.28, 0.42)
		b.lathe(c, [Vector2(r * 0.7, 0.0), Vector2(r, r * 0.6), Vector2(r * 0.85, r * 1.3), Vector2(r * 0.4, r * 1.75), Vector2(0.0001, r * 1.85)], 9)

func k_tree() -> void:
	m("bark", Color(1, 0.95, 0.9))
	b.tube([Vector3(0, 0, 0), Vector3(0.05, 1.3, 0.03), Vector3(-0.03, 2.6, 0.0), Vector3(0.1, 3.6, 0.1)], 0.15, 0.05, 8)
	for i in 5:
		var a := i * 1.26
		b.tube([Vector3(0, 1.9 + i * 0.25, 0), Vector3(sin(a) * 0.6, 2.7 + i * 0.25, cos(a) * 0.6), Vector3(sin(a) * 1.0, 3.3 + i * 0.2, cos(a) * 1.0)], 0.05, 0.015, 5)
	for i in 16:
		var a := i * 2.4
		var r := 0.35 + (i % 4) * 0.27
		_leaves(Vector3(sin(a) * r, 2.35 + (i % 5) * 0.33, cos(a) * r), 3, 0.8, 0.55, Color(0.86, 0.80, 0.42) if i % 5 == 0 else Color(0.55, 0.72, 0.42))

func k_monument() -> void:
	m("stone", Color("d6d3dc"))
	x(0, 0, 0, W * 0.96, 1.25, 0.45, 0.04)
	x(0, 0, 0, W * 1.02, 0.18, 0.7, 0.03)
	m("panels", PURPLE)
	x(0, 0.35, 0.225, W * 0.86, 0.72, 0.02, 0.0)
	say(tr(LsText.SIGNS.company), Vector3(0, 0.71, 0.245), 0.42, Color.WHITE, Basis.IDENTITY, W * 0.76)
	lights.append([b.xf * Vector3(0, 0.6, 1.4), Color(1.0, 0.92, 0.85), 0.8, 3.0])

func k_facade_sign() -> void:
	m("panels", PURPLE)
	x(0, 2.52, -0.42, W * 0.96, 0.72, 0.14, 0.03)
	say(tr(LsText.SIGNS.company), Vector3(0, 2.88, -0.335), 0.5, Color(1.25, 1.2, 1.35), Basis.IDENTITY, W * 0.8, true)
	lights.append([b.xf * Vector3(0, 2.4, 0.8), Color(0.85, 0.75, 1.0), 0.9, 5.0])

func k_bollard() -> void:
	m("metal", Color("e0a91e"))
	round_(0, 0, 0, [Vector2(0.11, 0.0), Vector2(0.11, 0.85), Vector2(0.08, 0.93), Vector2(0.0001, 0.95)], 12)
	m("plastic", Color("23262d"))
	round_(0, 0.55, 0, [Vector2(0.113, 0.0), Vector2(0.113, 0.13)], 12)

func k_park_bench() -> void:
	m("wood", WOOD)
	for i in 4:
		x(0, 0.44, -0.18 + i * 0.13, W * 0.9, 0.035, 0.11, 0.01)
	for i in 3:
		b.box(Vector3(0, 0.62 + i * 0.13, -0.30 - i * 0.02), Vector3(W * 0.9, 0.11, 0.03), 0.01, Basis(Vector3.RIGHT, -0.15))
	m("metal", DARK)
	for s: float in [-1.0, 1.0]:
		x(s * W * 0.38, 0, 0.0, 0.05, 0.44, 0.5)
		x(s * W * 0.38, 0.44, -0.33, 0.05, 0.5, 0.05)

func k_sign_post() -> void:
	m("metal", Color("9aa0a8"))
	x(0, 0, -0.03, 0.055, 2.05, 0.055, 0.0)
	var c: Color = {"white": Color("ecebe4"), "blue": Color("2f5fa8"), "red": Color("b8322a")}[_data.get("color", "white")]
	m("metal", c)
	x(0, 1.45, 0.01, 0.62, 0.62, 0.025, 0.02)
	say(tr(str(LsText.SIGNS[_data.sign])), Vector3(0, 1.76, 0.03), 0.13, Color("23262d") if c.get_luminance() > 0.5 else Color.WHITE, Basis.IDENTITY, 0.55)

func k_lamp_post() -> void:
	m("metal", Color("3d434c"))
	round_(0, 0, 0, [Vector2(0.17, 0.0), Vector2(0.17, 0.10), Vector2(0.07, 0.25), Vector2(0.05, 4.3), Vector2(0.0001, 4.32)], 10)
	b.tube([Vector3(0, 4.2, 0), Vector3(0, 4.45, 0.3), Vector3(0, 4.45, 0.75)], 0.035, -1.0, 6)
	x(0, 4.40, 0.85, 0.26, 0.09, 0.5, 0.03)
	var bulb := part(Vector3(0, 4.385, 0.85), func():
		lit(Color(1.0, 0.74, 0.42) * 1.6)
		x(0, 0, 0, 0.2, 0.02, 0.4, 0.0))
	var pid: String = _data.id
	on(func(): bulb.visible = world._dusk)
	lights.append([b.xf * Vector3(0, 4.1, 0.85), Color(1.0, 0.74, 0.45), 2.6 if world.current_room == "parking_lot" and not world.state.alarm else 0.0, 8.0])

func k_hydrant() -> void:
	m("metal", Color("b8322a"))
	round_(0, 0, 0, [Vector2(0.17, 0.0), Vector2(0.17, 0.06), Vector2(0.12, 0.09), Vector2(0.12, 0.52), Vector2(0.16, 0.55), Vector2(0.14, 0.66), Vector2(0.05, 0.74), Vector2(0.0001, 0.78)], 12)
	b.tube([Vector3(-0.2, 0.42, 0), Vector3(0.2, 0.42, 0)], 0.06, -1.0, 8)

func k_dumpster() -> void:
	m("metal", Color("3f6b4a"))
	x(0, 0.12, 0, W * 0.95, 1.0, 0.86, 0.03)
	m("plastic", Color("23262d"))
	b.box(Vector3(0, 1.18, -0.02), Vector3(W * 0.97, 0.05, 0.92), 0.02, Basis(Vector3.RIGHT, 0.10))
	m("metal", Color("2f5038"))
	for i in 5:
		x(-W * 0.4 + i * W * 0.2, 0.15, 0.44, 0.06, 0.9, 0.04)

func _wheel(cx: float, cz: float, r: float) -> void:
	m("plastic", Color("1b1c20"))
	var s := signf(cx)
	b.lathe(Vector3(cx - s * 0.11, r, cz), [Vector2(r * 0.7, 0.0), Vector2(r, 0.03), Vector2(r, 0.19), Vector2(r * 0.62, 0.22)], 14, Basis(Vector3.BACK, -s * PI * 0.5))
	m("metal", STEEL)
	b.lathe(Vector3(cx - s * 0.11, r, cz), [Vector2(r * 0.62, 0.205), Vector2(r * 0.5, 0.17), Vector2(r * 0.16, 0.19), Vector2(0.0001, 0.20)], 10, Basis(Vector3.BACK, -s * PI * 0.5))

## A car: the outline from the side, given in slices from bumper to bumper and bent in at the windows.
func k_car() -> void:
	var c: Color = CAR.get(_data.get("color", "white"), Color.WHITE)
	var model: String = _data.get("model", "sedan")
	var was := b.xf
	if _data.get("nose", "up") == "down":
		b.xf = b.xf * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	# z, height of the bonnet line, height of the roof, half width there (nose at -z)
	var hw := 0.80
	var L := 1.42
	var roof: Array = {
		"sedan": [[-0.42, 0.0], [-0.12, 1.0], [0.52, 1.0], [0.88, 0.0]],
		"sport": [[-0.40, 0.0], [0.02, 1.0], [0.42, 1.0], [0.98, 0.0]],
		"hatch": [[-0.55, 0.0], [-0.25, 1.0], [0.85, 1.0], [1.18, 0.0]],
		"van": [[-1.02, 0.0], [-0.70, 1.0], [1.20, 1.0], [1.32, 0.0]],
		"pickup": [[-0.55, 0.0], [-0.28, 1.0], [0.22, 1.0], [0.34, 0.0]]}[model]
	var belt: float = {"van": 0.98, "sport": 0.72, "pickup": 0.92}.get(model, 0.82)
	var top: float = {"van": 1.72, "sport": 1.10, "pickup": 1.55, "hatch": 1.38}.get(model, 1.32)
	m("metal", c)
	x(0, 0.26, 0, hw * 2.0, belt - 0.26, L * 2.0, 0.10)
	b.box(Vector3(0, belt - 0.02, -L * 0.62), Vector3(hw * 1.8, 0.07, L * 0.68), 0.03)
	if model == "pickup":
		m("plastic", Color("23262d"))
		x(0, belt - 0.02, 0.86, hw * 1.7, 0.03, 0.95, 0.0)
		m("metal", c)
		for s: float in [-1.0, 1.0]:
			x(s * hw * 0.93, belt - 0.05, 0.88, 0.09, 0.14, 1.05, 0.02)
	else:
		b.box(Vector3(0, belt - 0.02, 1.12), Vector3(hw * 1.8, 0.07, 0.5), 0.03)
	# the cabin
	var rw := hw * 0.80
	var bw := hw * 0.95
	var q0 := Vector3(0, belt, float(roof[0][0]))
	var q1 := Vector3(0, top, float(roof[1][0]))
	var q2 := Vector3(0, top, float(roof[2][0]))
	var q3 := Vector3(0, belt, float(roof[3][0]))
	var X := func(p: Vector3, k: float) -> Vector3: return p + Vector3(k, 0, 0)
	m("metal", c)
	b.quad(X.call(q2, -rw), X.call(q2, rw), X.call(q1, rw), X.call(q1, -rw))
	b.box(Vector3(0, top - 0.005, (q1.z + q2.z) * 0.5), Vector3(rw * 2.02, 0.03, q2.z - q1.z), 0.012)
	m("plastic", Color(0.12, 0.14, 0.18))
	b.quad(X.call(q0, bw), X.call(q0, -bw), X.call(q1, -rw), X.call(q1, rw))
	b.quad(X.call(q3, -bw), X.call(q3, bw), X.call(q2, rw), X.call(q2, -rw))
	b.quad(X.call(q0, -bw), X.call(q3, -bw), X.call(q2, -rw), X.call(q1, -rw))
	b.quad(X.call(q3, bw), X.call(q0, bw), X.call(q1, rw), X.call(q2, rw))
	m("metal", c)
	for s: float in [-1.0, 1.0]:
		for e in [[q0, q1], [q3, q2]]:
			b.tube([X.call(e[0], s * bw), X.call(e[1], s * rw)], 0.035, -1.0, 5)
		var mid := (q1.z + q2.z) * 0.5
		b.tube([Vector3(s * bw, belt, mid), Vector3(s * rw, top, mid)], 0.03, -1.0, 5)
		m("plastic", Color("23262d"))
		x(s * (hw + 0.06), belt + 0.02, float(roof[0][0]) + 0.18, 0.13, 0.11, 0.07, 0.02)
		m("metal", c)
	# lights, bumpers, plates, wheels
	m("plastic", Color("2b2d33"))
	x(0, 0.24, -L, hw * 1.9, 0.18, 0.12, 0.04)
	x(0, 0.24, L, hw * 1.9, 0.18, 0.12, 0.04)
	x(0, 0.47, -L - 0.005, hw * 0.9, 0.13, 0.03, 0.01)
	for s: float in [-1.0, 1.0]:
		m("plastic", Color("f0efe6"))
		x(s * hw * 0.72, 0.52, -L + 0.015, 0.28, 0.13, 0.06, 0.03)
		m("plastic", Color("a8201a"))
		x(s * hw * 0.76, 0.56, L - 0.015, 0.24, 0.13, 0.06, 0.03)
		for z: float in [-0.90, 0.90]:
			_wheel(s * (hw - 0.02), z, 0.31 if model != "pickup" else 0.36)
	m("plastic", PAPER)
	x(0, 0.42, L + 0.01, 0.36, 0.10, 0.012, 0.0)
	b.xf = was
	stop(1.2, 1.6, 2.9)

func k_truck() -> void:
	m("metal", Color("e4e6e8"))
	x(0, 0.85, 0.55, W * 0.86, 2.3, D * 0.72, 0.04)
	m("panels", PURPLE)
	for s: float in [-1.0, 1.0]:
		x(s * W * 0.432, 1.5, 0.55, 0.01, 0.7, D * 0.5, 0.0)
	say(tr(LsText.SIGNS.company), Vector3(W * 0.44, 1.85, 0.55), 0.36, Color.WHITE, Basis(Vector3.UP, PI * 0.5), D * 0.44)
	say(tr(LsText.SIGNS.company), Vector3(-W * 0.44, 1.85, 0.55), 0.36, Color.WHITE, Basis(Vector3.UP, -PI * 0.5), D * 0.44)
	m("metal", Color("5b3aa8"))
	x(0, 0.45, -D * 0.36, W * 0.80, 1.65, 1.2, 0.10)
	m("plastic", Color(0.12, 0.14, 0.18))
	x(0, 1.3, -D * 0.36 - 0.6, W * 0.70, 0.6, 0.03, 0.0)
	m("metal", DARK)
	x(0, 0.5, 0.3, W * 0.5, 0.3, D * 0.8)
	for s: float in [-1.0, 1.0]:
		for z: float in [-D * 0.36, D * 0.16, D * 0.36]:
			_wheel(s * W * 0.38, z, 0.45)
	stop(3.1, W * 0.88, D * 0.95)

func k_birds() -> void:
	pass

# ---------------------------------------------------------------- blood, bodies

## Blood of the room: cards laid by the view (it owns the one MultiMesh of blood).
func k_blood() -> void:
	pass

func k_corpse() -> void:
	people.append([_data.duplicate(), _rng.randf() * TAU])

func k_body() -> void:
	people.append([_data.duplicate(), 1.2])

func k_npc_dwayne() -> void:
	people.append([_data.duplicate(), 0.0])

# ---------------------------------------------------------------- things to pick up

const PICKUPS := ["ammo", "medkit", "keycard", "snack", "money", "knife", "arm", "coolant", "chef_hat"]

## Each lies on the floor as a node of its own (it goes when it is taken).
func pickup(kind: String) -> Node3D:
	return part(Vector3.ZERO, func(): held(b, kind))

func k_ammo() -> void: pickup("ammo")
func k_medkit() -> void: pickup("medkit")
func k_keycard() -> void: pickup("keycard")
func k_snack() -> void: pickup("snack")
func k_money() -> void: pickup("money")
func k_knife() -> void: _flat("knife")
func k_arm() -> void: pickup("arm")
func k_coolant() -> void: pickup("coolant")
func k_chef_hat() -> void: pickup("chef_hat")

func _flat(kind: String) -> void:
	var n := pickup(kind)
	n.transform = n.transform * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.03, 0))

## A small thing round its own grip (weapons: the grip at 0, the business end up +y, the edge to +z) or standing on 0.
static func held(q: Mesh3, kind: String) -> void:
	q.dull()
	var bx := func(cx: float, y: float, cz: float, w: float, h: float, d: float, bev := 0.004, basis := Basis.IDENTITY) -> void:
		q.box(Vector3(cx, y + h * 0.5, cz), Vector3(w, h, d), bev, basis)
	match kind:
		"wrench":
			q.use("metal", Color("b9bfc8"))
			bx.call(0, -0.08, 0, 0.022, 0.40, 0.040, 0.008)
			bx.call(0, 0.30, 0.0, 0.034, 0.075, 0.085, 0.01)
			bx.call(0, 0.36, 0.040, 0.034, 0.075, 0.028, 0.006)
			bx.call(0, 0.36, -0.040, 0.034, 0.060, 0.030, 0.006)
			q.use("plastic", Color("b8322a"))
			bx.call(0, -0.10, 0, 0.030, 0.17, 0.046, 0.01)
		"knife":
			q.use("plastic", Color("23262d"))
			bx.call(0, -0.06, 0, 0.022, 0.13, 0.032, 0.008)
			q.use("metal", Color("dfe3e8"))
			bx.call(0, 0.07, 0.004, 0.005, 0.19, 0.036, 0.002)
			bx.call(0, 0.25, -0.004, 0.005, 0.05, 0.018, 0.002)
		"baton":
			q.use("plastic", Color("1b1c20"))
			q.tube([Vector3(0, -0.10, 0), Vector3(0, 0.52, 0)], 0.017, -1.0, 8)
			bx.call(0, 0.05, 0.05, 0.028, 0.028, 0.10, 0.006)
		"pistol":
			# the barrel to +z, the grip down
			q.use("metal", Color("3a3d44"))
			bx.call(0, 0.035, 0.05, 0.030, 0.042, 0.205, 0.006)
			q.use("plastic", Color("23262d"))
			bx.call(0, 0.012, 0.045, 0.026, 0.026, 0.165, 0.004)
			bx.call(0, -0.085, -0.028, 0.030, 0.11, 0.046, 0.008, Basis(Vector3.RIGHT, 0.22))
			bx.call(0, -0.018, 0.045, 0.010, 0.006, 0.05, 0.0)
		"mop":
			q.use("wood", Color("c7a67a"))
			q.tube([Vector3(0, -0.95, 0), Vector3(0, 0.45, 0)], 0.014, -1.0, 7)
			q.use("fabric", Color("e4e6e8"))
			bx.call(0, -1.04, 0, 0.30, 0.10, 0.14, 0.03)
		"phone":
			q.use("plastic", Color("15171c"))
			bx.call(0, -0.03, 0.0, 0.07, 0.15, 0.010, 0.004)
			q.lit("e", Color(0.7, 0.75, 0.9))
			bx.call(0, -0.02, 0.007, 0.06, 0.13, 0.002, 0.0)
		"shield":
			q.lit("glass", Color(0.70, 0.80, 0.92))
			q.lathe(Vector3(0, -0.5, -0.55), [Vector2(0.62, 0.0), Vector2(0.62, 1.05)], 10, Basis.IDENTITY, -0.48, 0.48)
			q.dull()
			q.use("plastic", Color("15171c"))
			q.lathe(Vector3(0, -0.5, -0.55), [Vector2(0.628, 0.0), Vector2(0.628, 0.05)], 10, Basis.IDENTITY, -0.48, 0.48)
			q.lathe(Vector3(0, 0.5, -0.55), [Vector2(0.628, 0.0), Vector2(0.628, 0.05)], 10, Basis.IDENTITY, -0.48, 0.48)
			bx.call(0, 0.12, 0.075, 0.36, 0.14, 0.008, 0.0)
		"arm":
			q.use("fabric", Color("8a4a55"))
			q.tube([Vector3(0, 0.05, -0.34), Vector3(0, 0.06, -0.08)], 0.055, 0.05, 9)
			q.use("plastic", Color("b9a68c"))
			q.tube([Vector3(0, 0.06, -0.08), Vector3(0, 0.05, 0.20)], 0.043, 0.030, 9)
			bx.call(0, 0.028, 0.26, 0.085, 0.032, 0.12, 0.012)
			for i in 4:
				bx.call(-0.032 + i * 0.021, 0.03, 0.355, 0.017, 0.018, 0.09, 0.006)
			bx.call(0.055, 0.03, 0.25, 0.022, 0.02, 0.08, 0.006, Basis(Vector3.UP, 0.5))
			q.use("plastic", Color("5a0a0e"))
			q.lathe(Vector3(0, 0.05, -0.33), [Vector2(0.052, 0.0), Vector2(0.035, 0.03), Vector2(0.0001, 0.035)], 9, Basis(Vector3.RIGHT, -PI * 0.5))
			q.use("plastic", Color("e8e2d2"))
			bx.call(0, 0.035, -0.385, 0.022, 0.022, 0.05, 0.008)
		"coolant":
			q.use("metal", Color("e8eef4"))
			q.lathe(Vector3.ZERO, [Vector2(0.0001, 0.0), Vector2(0.055, 0.0), Vector2(0.06, 0.02), Vector2(0.06, 0.20), Vector2(0.03, 0.24), Vector2(0.025, 0.27), Vector2(0.0001, 0.28)], 12)
			q.use("plastic", Color("4a7ac0"))
			q.lathe(Vector3(0, 0.07, 0), [Vector2(0.0615, 0.0), Vector2(0.0615, 0.08)], 12)
		"ammo":
			q.use("cardboard", Color("8a7a4a"))
			bx.call(0, 0, 0, 0.17, 0.08, 0.11, 0.006)
			q.use("metal", Color("d8a83a"))
			for i in 5:
				q.lathe(Vector3(-0.056 + i * 0.028, 0.075, 0), [Vector2(0.009, 0.0), Vector2(0.009, 0.022), Vector2(0.0001, 0.036)], 6)
		"medkit":
			q.use("plastic", Color("ecebe6"))
			bx.call(0, 0, 0, 0.36, 0.22, 0.14, 0.02)
			q.use("plastic", Color("c2302a"))
			bx.call(0, 0.05, 0.072, 0.045, 0.13, 0.004, 0.0)
			bx.call(0, 0.0925, 0.072, 0.13, 0.045, 0.004, 0.0)
			bx.call(0, 0.22, 0, 0.12, 0.03, 0.03, 0.006)
		"keycard":
			q.use("plastic", Color("f0eef8"))
			q.box(Vector3(0, 0.05, 0), Vector3(0.13, 0.006, 0.20), 0.0, Basis(Vector3.RIGHT, 0.3))
			q.use("plastic", Color("7a4fc9"))
			q.box(Vector3(0, 0.071, -0.055), Vector3(0.13, 0.004, 0.05), 0.0, Basis(Vector3.RIGHT, 0.3))
		"snack":
			q.use("plastic", Color("d9562a"))
			q.box(Vector3(0, 0.045, 0), Vector3(0.15, 0.05, 0.21), 0.02, Basis(Vector3.UP, 0.4))
			q.use("plastic", Color("f2d95c"))
			q.box(Vector3(0, 0.073, 0), Vector3(0.10, 0.004, 0.09), 0.0, Basis(Vector3.UP, 0.4))
		"money":
			q.use("plastic", Color("7fa36a"))
			for i in 3:
				q.box(Vector3(i * 0.02 - 0.02, 0.01 + i * 0.006, i * 0.015), Vector3(0.17, 0.004, 0.075), 0.0, Basis(Vector3.UP, i * 0.35 - 0.3))
		"chef_hat":
			q.use("fabric", Color("f4f2ee"))
			q.lathe(Vector3.ZERO, [Vector2(0.10, 0.0), Vector2(0.10, 0.09), Vector2(0.15, 0.14), Vector2(0.14, 0.21), Vector2(0.0001, 0.23)], 12)
