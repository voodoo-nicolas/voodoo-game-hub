extends "res://tools/chess_3d_parts.gd"
## Chess 3D's animals: the library's horse, bull, stag and wolf dressed or rebuilt (war elephant, winged horse, three-headed
## hound), and the Ink Clan's dragon, whose skeleton and clips are made here.
## Places are in the animal's own world: about 5 high, faces +z (`sp` turns them into its skeleton's space).

const ANIMALS := "quaternius/ultimateanimatedanimals/glb/"
const NOTHING := Color(0, 0, 0, -1)                       # a tint that answers this leaves the corner out

## name, library file, what each material becomes (func(name of the material) -> Color), what is put on it (func(b)).
func _beast(name: String, file: String, paint: Callable, dress: Callable) -> void:
	var sc := _load(ANIMALS + file + ".glb")
	var skel: Skeleton3D = sc.find_children("*", "Skeleton3D", true, false)[0]
	_clear()
	var skin: Skin = null
	var b := {}
	for mi: MeshInstance3D in sc.find_children("*", "MeshInstance3D", true, false):
		if mi.skin != null:
			skin = mi.skin
			b = _binds(skin, skel)
	var tint := func(c: Color, mat): return paint.call(String(mat.resource_name), c)
	for mi: MeshInstance3D in sc.find_children("*", "MeshInstance3D", true, false):
		if mi.skin != null:
			_add(mi.mesh, Transform3D(), -1, {}, tint)
		else:                                                  # antlers hang on the head
			var h: Array = _hung(mi, skel)
			_add(mi.mesh, h[0], b[h[1]], {}, tint)
	sp = _global(skel).affine_inverse()
	dress.call(b)
	sp = Transform3D()
	_finish(skel, skin, name, _global(skel))
	sc.free()

## Where a mesh that hangs on a bone sits, in the skeleton's own space at rest, and the bone's name.
func _hung(mi: MeshInstance3D, skel: Skeleton3D) -> Array:
	var xf := mi.transform
	var p := mi.get_parent()
	while p != null and p != skel and not (p is BoneAttachment3D):
		if p is Node3D:
			xf = (p as Node3D).transform * xf
		p = p.get_parent()
	if p is BoneAttachment3D:
		var bone := String((p as BoneAttachment3D).bone_name)
		return [skel.get_bone_global_rest(skel.find_bone(bone)) * xf, bone]
	return [xf, ""]

func _coat(body: Color, pale: Color, hair: Color, eye: Color = INK, horn: Color = BONE) -> Callable:
	return func(m: String, _c: Color):
		match m:
			"Main", "Material": return body
			"Main_Light", "Material.003": return pale
			"Main_Dark", "Material.010": return _dim(body, 0.86)
			"Hair": return hair
			"Muzzle", "Nose": return _dim(pale, 0.72)
			"Hooves": return Color(0.25, 0.22, 0.2, KEEP)
			"Horns", "Material.001": return horn
			"Eye_White": return FUR if eye.a < 0.6 else eye
		return eye

## A cloth over the back: a turned sheet round the body's axis. [z, half width, half height] from back to front, its middle at `y`.
func _blanket(b: Dictionary, cuts: Array, y: float, names: Array, c, edge: Color, arc: float = 112.0) -> void:
	var lie := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, y, 0))       # its y runs along the animal, its front is the belly
	var prof: Array = cuts.map(func(q): return Vector2(q[1], q[0]))
	var deep: float = float(cuts[0][2]) / float(cuts[0][1])
	var binds: Array = names.map(func(q): return b[q])
	_lathe(prof, c, binds, {"at": lie, "deep": deep, "arc": [180.0 - arc, 180.0 + arc], "seg": 16, "both": true})
	for s in [-1.0, 1.0]:                                     # its lower edges
		var pts: Array = cuts.map(func(q):
			var a := deg_to_rad(180.0 + s * arc)
			return lie * Vector3(sin(a) * q[1], q[0], cos(a) * q[1] * deep))
		_tube(pts, pts.map(func(_q): return 0.07), edge, binds, {"sides": 6, "steps": 1})
	for e in [0, cuts.size() - 1]:
		_lathe([Vector2(cuts[e][1] * 1.02, cuts[e][0] - 0.09), Vector2(cuts[e][1] * 1.05, cuts[e][0]), Vector2(cuts[e][1] * 1.02, cuts[e][0] + 0.09)], edge, binds[e],
			{"at": lie, "deep": deep, "arc": [180.0 - arc, 180.0 + arc], "seg": 16, "both": true})

func _horse_gear(b: Dictionary, c: Color, edge: Color) -> void:
	_blanket(b, [[-1.35, 0.80, 0.80], [-0.6, 0.78, 0.78], [0.1, 0.76, 0.76], [0.85, 0.74, 0.74]], 2.60, ["Back", "Torso", "Torso2", "Torso3"], c, edge)
	_ball(Vector3(0, 3.36, 0.05), Vector3(0.42, 0.13, 0.62), WOOD, b["Torso2"], Basis(), 10, 6)                     # saddle
	_hoop(0.60, 0.0, 0.07, c, b["Neck1"], {"at": Transform3D(Basis(Vector3.RIGHT, 0.75), Vector3(0, 3.0, 1.55)), "seg": 14, "deep": 1.25, "tall": 2.0})
	_ball(Vector3(0, 2.42, 2.05), Vector3(0.16, 0.18, 0.10), edge, b["Neck1"], Basis(), 9, 6)

## Three coats: 0 the Guard's white horse, 1 the crypt's pale horse (lit eyes, a mane of its army's colour), 2 a plastic toy
func _beast_horse(name: String, kind: int) -> void:
	var white := Color(0.97, 0.96, 0.94, KEEP)
	var coat := _coat(white, FUR, Color(0.80, 0.79, 0.80, KEEP))
	if kind == 1:
		coat = _coat(Color(0.93, 0.95, 0.96, KEEP), FUR, TEAM, SHINE)
	_beast(name, "White Horse", coat, func(b):
		_horse_gear(b, TEAM, GOLD if kind != 1 else BONE)
		if kind == 2:
			_plastic())

## The black bull of the crypt (also a mascot): great horns, a ring in the nose, lit eyes.
func _beast_bull(name: String, kind: int) -> void:
	var black := Color(0.115, 0.10, 0.12, KEEP)
	_beast(name, "Bull", func(m, c): return NOTHING if m == "Horns" else _coat(black, _dim(black, 1.7), black, SHINE if kind == 0 else INK).call(m, c), func(b):
		_horns([Vector3(0.42, 4.25, 3.85), Vector3(1.05, 4.35, 4.0), Vector3(1.55, 4.75, 4.35), Vector3(1.50, 5.35, 4.70)], [0.23, 0.20, 0.14, 0.0], b["Head"], BONE, 1)
		_blanket(b, [[-1.9, 1.10, 1.10], [-0.8, 1.16, 1.16], [0.3, 1.18, 1.18], [1.1, 1.14, 1.14]], 3.18, ["Back", "Torso", "Torso2", "Torso3"], TEAM, GOLD if kind else IRON, 100.0)
		_hoop(0.16, 0.0, 0.04, GOLD, b["Head"], {"at": Transform3D(Basis(Vector3.RIGHT, PI * 0.5 + 0.3), Vector3(-0.03, 2.72, 5.02)), "seg": 12})
		if kind == 0:
			for i in 4:                                        # a collar of spikes
				var a := lerpf(-1.1, 1.1, i / 3.0)
				_spike(Vector3(sin(a) * 0.95, 3.35 + cos(a) * 0.95, 1.75), Vector3(sin(a) * 1.55, 3.35 + cos(a) * 1.6, 1.9), 0.13, IRON, b["Neck1"], 6)
			_hoop(1.02, 0.0, 0.12, IRON, b["Neck1"], {"at": Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.15), Vector3(0, 3.3, 1.75)), "seg": 16})
		else:
			_scarf(b, Vector3(0, 3.30, 2.0), 1.02, "Neck1")
			_number("8", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(1.20, 3.45, -0.3)), 0.24, FUR, b["Torso2"])
			_number("8", Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-1.20, 3.45, -0.3)), 0.24, FUR, b["Torso2"]))

func _scarf(b: Dictionary, at: Vector3, r: float, bone: String) -> void:
	_hoop(r, 0.0, 0.17, func(_a, k): return FUR if int(k * 20.0) % 2 else TEAM, b[bone], {"at": Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.35), at), "seg": 20, "tall": 1.4})
	_tube([at + Vector3(0.3, -r * 0.9, 0.35), at + Vector3(0.38, -r * 1.35, 0.42), at + Vector3(0.36, -r * 1.9, 0.38)], [0.2, 0.22, 0.2], [TEAM, FUR, TEAM], b[bone], {"up": Vector3.BACK, "flat": 0.35})

## The light side's mascot in the soccer set: the white horse with a scarf and a number.
func _beast_mascot(name: String) -> void:
	_beast(name, "White Horse", _coat(Color(0.97, 0.96, 0.94, KEEP), FUR, TEAM), func(b):
		_blanket(b, [[-1.35, 0.80, 0.80], [-0.6, 0.78, 0.78], [0.1, 0.76, 0.76], [0.85, 0.74, 0.74]], 2.60, ["Back", "Torso", "Torso2", "Torso3"], TEAM, FUR)
		_scarf(b, Vector3(0, 3.05, 1.62), 0.62, "Neck1")
		for s in [1.0, -1.0]:
			_number("7", Transform3D(Basis(Vector3.UP, PI * 0.5 * s), Vector3(0.83 * s, 2.75, -0.3)), 0.17, FUR, b["Torso"]))

## The dark army's war elephant (owner 2027-01-01: "a rhino? an elephant of war?"), built on the bull's bones: it walks, runs,
## butts and falls as he does.
func _beast_elephant(name: String) -> void:
	_beast(name, "Bull", func(_m, _c): return NOTHING, func(b):
		var hide := Color(0.44, 0.43, 0.46, KEEP)
		var low := _dim(hide, 0.82)
		_tube([Vector3(0, 3.0, -2.75), Vector3(0, 3.15, -1.8), Vector3(0, 3.35, -0.5), Vector3(0, 3.30, 0.9), Vector3(0, 3.35, 2.0), Vector3(0, 3.6, 2.9)], [0.70, 1.24, 1.42, 1.38, 1.15, 0.85],
			func(_a, r): return low if r < 0.2 or r > 0.8 else hide, [b["Back"], b["Back"], b["Torso2"], b["Torso3"], b["Neck1"], b["Neck2"]], {"sides": 14})
		var hd: int = b["Head"]
		_ball(Vector3(0, 4.15, 3.25), Vector3(0.95, 1.05, 0.95), hide, hd, Basis(), 14, 9)
		for s in [1.0, -1.0]:
			_ball(Vector3(0.38 * s, 4.95, 3.15), Vector3(0.45, 0.36, 0.5), hide, hd, Basis(), 10, 6)
			var turn := Basis(Vector3.UP, -0.55 * s) * Basis(Vector3.BACK, -0.12 * s)
			_ball(Vector3(1.50 * s, 3.95, 2.75), Vector3(0.88, 1.12, 0.13), low, hd, turn, 12, 8)
			_ball(Vector3(1.50 * s, 3.95, 2.84), Vector3(0.66, 0.88, 0.10), Color(0.66, 0.50, 0.50, KEEP), hd, turn, 10, 6)
			_ball(Vector3(0.70 * s, 4.25, 3.92), Vector3(0.13, 0.15, 0.12), SHINE, hd, Basis(), 8, 5)
			_tube([Vector3(0.45 * s, 3.45, 3.75), Vector3(0.62 * s, 2.85, 4.35), Vector3(0.62 * s, 2.75, 4.95), Vector3(0.52 * s, 3.15, 5.40)], [0.20, 0.18, 0.13, 0.0], BONE, hd)
			_hoop(0.20, 0.0, 0.05, GOLD, hd, {"at": Transform3D(Basis(Vector3.RIGHT, PI * 0.30), Vector3(0.60 * s, 2.95, 4.25)), "seg": 10})
			for leg in [["Front", 0.74 * s, 1.55, 1.62], ["Back", 0.74 * s, -1.75, -2.0]]:
				var side := "L" if s > 0.0 else "R"
				var up: int = b["%sUpperLeg.%s" % [leg[0], side]]
				var lo: int = b["%sLowerLeg.%s" % [leg[0], side]]
				_tube([Vector3(leg[1], 2.95, leg[2]), Vector3(leg[1], 1.9, leg[2]), Vector3(leg[1], 1.1, leg[3]), Vector3(leg[1], 0.30, leg[3]), Vector3(leg[1], 0.02, leg[3])],
					[0.66, 0.56, 0.47, 0.50, 0.56], [hide, hide, hide, low, low], [up, up, lo, lo, lo], {"sides": 10, "steps": 2})
				_hoop(0.50, 0.75, 0.09, IRON, lo, {"at": Transform3D(Basis(), Vector3(leg[1], 0, leg[3])), "seg": 12, "tall": 1.6})
				for t in 3:
					_ball(Vector3(leg[1] + 0.24 * (t - 1), 0.12, leg[3] + 0.48), Vector3(0.12, 0.13, 0.08), BONE, lo, Basis(), 7, 4)
		_tube([Vector3(0, 3.95, 3.95), Vector3(0, 3.2, 4.55), Vector3(0, 2.25, 4.62), Vector3(0, 1.45, 4.55), Vector3(0, 0.95, 4.80), Vector3(0, 1.0, 5.15)], [0.50, 0.40, 0.31, 0.25, 0.20, 0.15],
			func(a, _r): return low if int(a * 30.0) % 3 == 0 else hide, hd, {"sides": 10, "steps": 4})
		# war gear: a cloth with a gold edge, an iron plate with a spike on the brow
		_blanket(b, [[-1.9, 1.50, 1.50], [-0.8, 1.56, 1.56], [0.3, 1.56, 1.56], [1.25, 1.46, 1.46]], 3.28, ["Back", "Torso", "Torso2", "Torso3"], TEAM, GOLD, 104.0)
		for s in [1.0, -1.0]:
			_ball(Vector3(1.52 * s, 3.15, -0.3), Vector3(0.08, 0.34, 0.34), GOLD, b["Torso2"], Basis(), 10, 6)
			_ball(Vector3(1.58 * s, 3.15, -0.3), Vector3(0.07, 0.16, 0.16), Color(1, 0.5, 0.2, GLOW), b["Torso2"], Basis(), 8, 5)
		_lathe([Vector2(0.30, -0.55), Vector2(0.62, -0.1), Vector2(0.80, 0.4), Vector2(0.50, 0.95), Vector2(0.0, 1.10)], IRON, hd, {"at": Transform3D(Basis(Vector3.RIGHT, 0.10), Vector3(0, 4.15, 3.52)), "arc": [-62.0, 62.0], "seg": 12, "both": true})
		_spike(Vector3(0, 4.55, 4.25), Vector3(0, 5.05, 5.0), 0.20, GOLD, hd, 8)
		_ball(Vector3(0, 4.52, 4.28), Vector3(0.24, 0.24, 0.14), TEAM, hd, Basis(), 9, 6)
		_ball(Vector3(0, 4.85, -0.25), Vector3(0.62, 0.18, 0.80), WOOD, b["Torso2"], Basis(), 10, 6)
		_tube([Vector3(0, 3.4, -2.9), Vector3(0, 2.6, -3.2), Vector3(0, 1.9, -3.15)], [0.12, 0.08, 0.06], hide, b["Tail3"], {"sides": 6})
		_ball(Vector3(0, 1.75, -3.15), Vector3(0.11, 0.25, 0.11), INK, b["Tail3"], Basis(), 7, 5))

## The winged horse of the gods.
func _beast_pegasus(name: String) -> void:
	_beast(name, "White Horse", _coat(Color(0.97, 0.96, 0.95, KEEP), FUR, GOLD), func(b):
		_hoop(0.62, 0.0, 0.08, GOLD, b["Neck1"], {"at": Transform3D(Basis(Vector3.RIGHT, 0.75), Vector3(0, 3.0, 1.55)), "seg": 14, "deep": 1.2, "tall": 1.6})
		_blanket(b, [[-0.75, 0.79, 0.79], [-0.2, 0.78, 0.78], [0.35, 0.77, 0.77]], 2.60, ["Torso", "Torso2", "Torso2"], TEAM, GOLD, 96.0)
		for s in [1.0, -1.0]:
			var bd: int = b["Torso3"]
			var root := Vector3(0.55 * s, 3.1, 0.75)
			_tube([root, Vector3(1.05 * s, 3.95, 0.65), Vector3(1.35 * s, 5.0, 0.15), Vector3(1.25 * s, 5.75, -0.55)], [0.24, 0.24, 0.17, 0.06], FUR, bd, {"sides": 8})
			for row in 2:                                         # two rows of feathers, longest at the tip
				for i in 8:
					var u := i / 7.0
					var at := _spline([root, Vector3(1.05 * s, 3.95, 0.65), Vector3(1.35 * s, 5.0, 0.15), Vector3(1.25 * s, 5.75, -0.55)], u * 2.95)
					var long := (1.0 + 1.25 * u) * (1.0 if row == 0 else 0.55)
					var d := Vector3(0.34 * s, -0.35 + 0.75 * u, -1.0).normalized()
					_tube([at, at + d * long * 0.6, at + d * long], [0.14, 0.20, 0.03], FUR if row else (TEAM if i % 2 and u > 0.5 else Color(0.88, 0.89, 0.93, KEEP)), bd, {"up": Vector3(1.0 * s, 0.25, 0.2).normalized(), "flat": 0.22, "sides": 6, "steps": 2}))

## The hound with three heads: the wolf's neck and head three times.
func _beast_cerberus(name: String) -> void:
	var coat := Color(0.24, 0.19, 0.23, KEEP)
	_beast(name, "Wolf", _coat(coat, _dim(coat, 1.9), coat, SHINE), func(b):
		var was_v := v.duplicate()
		var was_n := n.duplicate()
		var was_i := idx.duplicate()
		var root := sp.affine_inverse()
		var necks := [b["Neck2"], b["Neck3"], b["Head"]]
		for nm in b:
			if String(nm).begins_with("Ear"):
				necks.append(b[nm])
		for s in [1.0, -1.0]:
			var map := {}
			for t in range(0, was_i.size(), 3):
				var in_head := true
				for k in 3:
					in_head = in_head and bones[was_i[t + k] * 4] in necks
				if not in_head:
					continue
				for k in 3:
					var i := was_i[t + k]
					if not map.has(i):
						map[i] = v.size()
						var p := root * was_v[i]
						var turn := Basis(Vector3.UP, 0.72 * s) * Basis(Vector3.RIGHT, 0.10)
						p = turn * (p - Vector3(0, 1.86, 1.05)) + Vector3(0.10 * s, 1.80, 1.02)
						v.append(sp * p)
						n.append((sp.basis * (turn * (root.basis * was_n[i]))).normalized())
						col.append(col[i])
						for q in 4:
							bones.append(bones[i * 4 + q])
							weights.append(weights[i * 4 + q])
					idx.append(map[i])
		_hoop(0.50, 0.0, 0.09, IRON, b["Torso3"], {"at": Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.2), Vector3(0, 1.88, 0.98)), "seg": 14})
		for i in 5:
			var a := lerpf(-1.3, 1.3, i / 4.0)
			_spike(Vector3(sin(a) * 0.52, 1.90 + cos(a) * 0.52, 0.95), Vector3(sin(a) * 0.86, 1.92 + cos(a) * 0.88, 0.95), 0.08, GOLD, b["Torso3"], 6)
		_blanket(b, [[-0.75, 0.50, 0.50], [-0.1, 0.52, 0.52], [0.5, 0.55, 0.55]], 1.82, ["Back", "Torso", "Torso2"], TEAM, IRON, 92.0))

## A stag for Santa's side and a dark one for the other.
func _beast_stag(name: String, dark: bool) -> void:
	var coat := Color(0.50, 0.33, 0.20, KEEP) if not dark else Color(0.16, 0.17, 0.22, KEEP)
	_beast(name, "Stag", _coat(coat, Color(0.86, 0.78, 0.66, KEEP) if not dark else Color(0.36, 0.40, 0.48, KEEP), coat, INK if not dark else SHINE, GOLD if not dark else Color(0.70, 0.85, 0.95, KEEP)), func(b):
		_blanket(b, [[-1.05, 0.68, 0.68], [-0.4, 0.66, 0.66], [0.2, 0.66, 0.66], [0.75, 0.66, 0.66]], 2.30, ["Back", "Torso", "Torso2", "Torso3"], TEAM, FUR)
		_hoop(0.50, 0.0, 0.10, TEAM, b["Neck1"], {"at": Transform3D(Basis(Vector3.RIGHT, 0.75), Vector3(0, 2.66, 1.38)), "seg": 14, "deep": 1.2, "tall": 1.6})
		for i in 5:
			var a := lerpf(-1.3, 1.3, i / 4.0)
			_ball(Vector3(sin(a) * 0.58, 2.66 - cos(a) * 0.42, 1.40 + cos(a) * 0.48), Vector3.ONE * 0.13, GOLD, b["Neck1"], Basis(), 8, 5)
		for s in [1.0, -1.0]:
			_ball(Vector3(0.74 * s, 2.25, -0.2), Vector3(0.05, 0.26, 0.26), GOLD, b["Torso"], Basis(), 9, 6))

# ---------- the dragon ----------

const COIL := [Vector3(0.30, 0.10, -0.58), Vector3(0.36, 0.12, -0.28), Vector3(0.10, 0.16, -0.04), Vector3(-0.24, 0.24, 0.02), Vector3(-0.32, 0.44, -0.24),
	Vector3(0.0, 0.64, -0.38), Vector3(0.28, 0.88, -0.18), Vector3(0.14, 1.14, 0.10), Vector3(-0.07, 1.40, 0.06), Vector3(0.0, 1.66, 0.20)]
const COIL_R := [0.0, 0.10, 0.145, 0.18, 0.20, 0.21, 0.205, 0.19, 0.17, 0.155]
const DRAGON_CLIPS := {"idle": [4.0, true], "guard": [3.0, true], "walk": [0.9, true], "run": [0.7, true], "jump": [0.8, false], "slash": [1.0, false],
	"hit": [0.6, false], "block": [0.6, false], "death": [1.1, false], "cheer": [1.8, true]}

## Where the i-th joint is at second t of a clip.
func _coil_at(clip: String, i: int, t: float, long: float) -> Vector3:
	var p: Vector3 = COIL[i]
	var h := i / 9.0                                          # 0 tail .. 1 head
	var ph := TAU * t / long
	var u := t / long
	match clip:
		"idle", "guard":
			var lift := 0.0 if clip == "idle" else 0.06 * h
			return p + Vector3(sin(ph - i * 0.75) * 0.035, sin(ph - i * 0.5) * 0.022 * h + lift, cos(ph - i * 0.75) * 0.02)
		"walk", "run":                                          # it does not step: it swims through the air
			return p * Vector3(0.9, 0.95, 1.0) + Vector3(sin(ph - i * 0.9) * 0.085, 0.14 + sin(ph * 1.0 - i * 0.6) * 0.045, 0.20 * h * h)
		"jump":
			var k := sin(PI * u)
			return p.lerp(Vector3(p.x * 0.55, 0.45 + h * 1.05, lerpf(-0.75, 0.75, h)), k * 0.75) + Vector3(sin(ph - i * 0.9) * 0.05 * k, 0, 0)
		"slash":                                                # back, a bite, home again
			var back := smoothstep(0.0, 0.28, u) * (1.0 - smoothstep(0.30, 0.44, u))
			var bite := smoothstep(0.30, 0.44, u) * (1.0 - smoothstep(0.56, 1.0, u))
			return p + Vector3(0, 0.14, -0.24) * back * h * h + Vector3(0, -0.52, 0.66) * bite * pow(h, 2.4)
		"hit", "block":
			var k := sin(PI * minf(u * 1.4, 1.0)) * (1.0 - u * 0.4)
			return p + Vector3(0.08 * sin(i * 1.3), 0.02, -0.26) * k * h * h
		"death":
			var k := smoothstep(0.0, 0.85, u)
			var flat := Vector3(p.x * 1.35 + 0.16 * sin(i * 1.1), float(COIL_R[i]) * 0.8 + 0.02, lerpf(-0.55, 0.45, h))
			return p.lerp(flat, k) + Vector3(sin(ph * 1.5 - i) * 0.05 * (1.0 - k), 0, 0)
		"cheer":
			return p + Vector3(sin(ph - i * 0.8) * 0.09, 0.10 * h + sin(ph * 2.0) * 0.05 * h, 0)
	return p

func _fig_dragon(name: String) -> void:
	_clear()
	var skel := Skeleton3D.new()
	skel.name = "Skeleton3D"
	skel.add_bone("root")
	for i in 10:
		skel.add_bone("s%d" % i)
		skel.set_bone_parent(i + 1, 0)
		skel.set_bone_rest(i + 1, Transform3D(Basis(), COIL[i]))
	skel.add_bone("jaw")
	skel.set_bone_parent(11, 10)
	skel.set_bone_rest(11, Transform3D(Basis(), Vector3(0, -0.06, 0.12)))
	skel.reset_bone_poses()
	var skin := skel.create_skin_from_rest_transforms()
	var joints: Array = range(1, 11)
	var back := Color(0.80, 0.80, 0.80, CLOTH)
	var belly := Color(0.88, 0.70, 0.36, KEEP)
	_tube(COIL, COIL_R, func(a, r):
		if r < 0.16 or r > 0.84:
			return belly if int(a * 62.0) % 2 else _dim(belly, 0.82)
		return back if (int(a * 62.0) + int(r * 12.0)) % 2 else _dim(back, 0.78), joints, {"sides": 12, "steps": 5})
	# a red mane down the whole back; the "top" of the body is found as the tube finds it
	var upv := Vector3.UP
	for k in 34:
		var t := 0.6 + 8.1 * k / 33.0
		var at := _spline(COIL, t)
		var d := (_spline(COIL, t + 0.08) - at).normalized()
		var side := d.cross(upv).normalized()
		upv = side.cross(d).normalized()
		var i := clampi(int(round(t)), 0, 9)
		var r: float = lerpf(COIL_R[int(t)], COIL_R[mini(int(t) + 1, 9)], t - int(t))
		var tall := 0.10 + 0.09 * smoothstep(5.0, 9.0, t)
		_tube([at + upv * r * 0.8, at + upv * (r + tall * 0.6) - d * 0.03, at + upv * (r + tall) - d * 0.10], [0.05, 0.045, 0.0], CORD if k % 2 else _dim(CORD, 0.75), joints[i], {"up": side, "flat": 0.45, "sides": 6, "steps": 1})
	for j in 5:                                                # the tail's tuft
		var a := (j - 2) * 0.4
		_tube([COIL[0], COIL[0] + Vector3(sin(a) * 0.10, 0.10, -0.10), COIL[0] + Vector3(sin(a) * 0.22, 0.26, -0.16)], [0.05, 0.05, 0.0], CORD, joints[0], {"sides": 6, "steps": 1})
	# four short legs with claws
	for leg in [[3, Vector3(-0.24, 0.20, 0.04), Vector3(-0.42, 0.14, 0.22)], [3, Vector3(-0.16, 0.22, 0.06), Vector3(0.0, 0.10, 0.34)],
			[7, Vector3(0.26, 1.12, 0.12), Vector3(0.46, 1.00, 0.34)], [7, Vector3(0.02, 1.12, 0.16), Vector3(-0.24, 0.98, 0.40)]]:
		var bd: int = joints[leg[0]]
		var knee: Vector3 = (leg[1] as Vector3).lerp(leg[2], 0.55) + Vector3(0, 0.09, 0)
		_tube([leg[1], knee, leg[2]], [0.085, 0.065, 0.05], back, bd, {"sides": 7, "steps": 2})
		for c in 3:
			var away: Vector3 = ((leg[2] as Vector3) - leg[1]).normalized().rotated(Vector3.UP, (c - 1) * 0.6)
			_tube([leg[2], leg[2] + away * 0.07 + Vector3(0, 0.02, 0), leg[2] + away * 0.14 + Vector3(0, -0.04, 0)], [0.03, 0.026, 0.0], GOLD, bd, {"sides": 5, "steps": 1})
	_ball(Vector3(-0.25, 1.02, 0.50), Vector3.ONE * 0.095, SHINE, joints[7], Basis(), 10, 7)           # the pearl
	# the head
	var hd: int = joints[9]
	var o := Vector3(0, 1.72, 0.30)
	_ball(o, Vector3(0.20, 0.175, 0.23), back, hd, Basis(), 12, 8)
	_tube([o + Vector3(0, 0.0, 0.10), o + Vector3(0, -0.03, 0.28), o + Vector3(0, -0.04, 0.43)], [0.155, 0.12, 0.10], back, hd, {"flat": 0.72, "sides": 10})
	_ball(o + Vector3(0, 0.015, 0.45), Vector3(0.115, 0.075, 0.075), _dim(back, 1.15), hd, Basis(), 10, 6)
	_tube([o + Vector3(0, -0.12, 0.06), o + Vector3(0, -0.15, 0.24), o + Vector3(0, -0.13, 0.40)], [0.11, 0.095, 0.05], _dim(belly, 0.95), 11, {"flat": 0.45, "sides": 9})
	for s in [1.0, -1.0]:
		_ball(o + Vector3(0.055 * s, 0.05, 0.50), Vector3.ONE * 0.028, INK, hd, Basis(), 6, 4)
		_ball(o + Vector3(0.135 * s, 0.07, 0.14), Vector3(0.055, 0.06, 0.06), SHINE, hd, Basis(), 8, 6)
		_tube([o + Vector3(0.07 * s, 0.12, 0.24), o + Vector3(0.16 * s, 0.16, 0.14), o + Vector3(0.24 * s, 0.24, 0.0)], [0.02, 0.05, 0.0], CORD, hd, {"sides": 6, "steps": 2})
		_tube([o + Vector3(0.09 * s, 0.13, -0.02), o + Vector3(0.17 * s, 0.32, -0.16), o + Vector3(0.20 * s, 0.52, -0.22), o + Vector3(0.16 * s, 0.70, -0.20)], [0.05, 0.042, 0.032, 0.0], BONE, hd, {"sides": 7})      # antlers
		_tube([o + Vector3(0.18 * s, 0.38, -0.19), o + Vector3(0.30 * s, 0.50, -0.14)], [0.03, 0.0], BONE, hd, {"sides": 6, "steps": 1})
		_tube([o + Vector3(0.20 * s, 0.53, -0.22), o + Vector3(0.20 * s, 0.62, -0.38)], [0.026, 0.0], BONE, hd, {"sides": 6, "steps": 1})
		_tube([o + Vector3(0.09 * s, -0.01, 0.46), o + Vector3(0.27 * s, 0.05, 0.50), o + Vector3(0.38 * s, -0.10, 0.36), o + Vector3(0.50 * s, -0.06, 0.16)], [0.024, 0.02, 0.016, 0.0], GOLD, hd, {"sides": 5})      # whiskers
		_spike(o + Vector3(0.07 * s, -0.06, 0.44), o + Vector3(0.075 * s, -0.17, 0.46), 0.024, FUR, hd, 5)
		for k in 6:                                            # the mane round its jaw and neck
			var a := 0.5 + k * 0.42
			var d := Vector3(sin(a) * s, cos(a), -0.35).normalized()
			_tube([o + d * Vector3(0.15, 0.13, 0.1) + Vector3(0, 0, -0.08), o + d * 0.27 + Vector3(0, 0, -0.14), o + d * 0.38 + Vector3(0, 0.02, -0.30)], [0.06, 0.06, 0.0], CORD if k % 2 else _dim(CORD, 0.78), hd, {"sides": 6, "steps": 2})
	_tube([o + Vector3(0, -0.17, 0.36), o + Vector3(0, -0.30, 0.38), o + Vector3(0, -0.42, 0.30)], [0.045, 0.04, 0.0], CORD, 11, {"sides": 6})
	_finish(skel, skin, name, Transform3D())
	# its clips
	var lo := AnimationLibrary.new()
	for clip in DRAGON_CLIPS:
		var long: float = DRAGON_CLIPS[clip][0]
		var a := Animation.new()
		a.length = long
		a.loop_mode = Animation.LOOP_LINEAR if DRAGON_CLIPS[clip][1] else Animation.LOOP_NONE
		var keys := int(ceil(long * (8.0 if long > 2.0 else 16.0)))
		for i in 11:
			var path := NodePath("Skeleton3D:" + ("s%d" % i if i < 10 else "jaw"))
			var tp := -1
			if i < 10:
				tp = a.add_track(Animation.TYPE_POSITION_3D)
				a.track_set_path(tp, path)
				a.track_set_interpolation_type(tp, Animation.INTERPOLATION_CUBIC)
			var tr := a.add_track(Animation.TYPE_ROTATION_3D)
			a.track_set_path(tr, path)
			for k in keys + 1:
				var t := long * k / keys
				if i == 10:                                       # the jaw opens for the bite and for a cheer
					var open := 0.10
					if clip == "slash":
						open = 0.75 * smoothstep(0.10, 0.34, t) * (1.0 - smoothstep(0.43, 0.50, t))
					elif clip in ["cheer", "hit"]:
						open = 0.45
					a.rotation_track_insert_key(tr, t, Quaternion(Vector3.RIGHT, open))
					continue
				a.position_track_insert_key(tp, t, _coil_at(clip, i, t, long))
				var lo_i := maxi(i - 1, 0)
				var hi_i := mini(i + 1, 9)
				var rest_d: Vector3 = ((COIL[hi_i] as Vector3) - COIL[lo_i]).normalized()
				var d := (_coil_at(clip, hi_i, t, long) - _coil_at(clip, lo_i, t, long)).normalized()
				var q := Quaternion(rest_d, d)
				if i == 9:                                        # the head looks ahead, whatever the neck does
					q = Quaternion().slerp(q, 0.35)
				a.rotation_track_insert_key(tr, t, q)
		lo.add_animation(clip, a)
	lo.set_meta("hit", {"slash": 0.43})
	print("dragon_anims.res err=", ResourceSaver.save(lo, out + name + "_anims.res", ResourceSaver.FLAG_COMPRESS))

## Everything in one plastic: the army's colour, light and dark kept from what was there.
func _plastic() -> void:
	for i in col.size():
		var c := col[i]
		var l := 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
		l = clampf(0.50 + 0.42 * l, 0.0, 1.0)
		col[i] = Color(l, l, l, CLOTH)
