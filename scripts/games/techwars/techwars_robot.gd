extends Node3D

## TechWars: one robot to look at. Its body is made of armor plates in code (Look.Maker), one mesh a joint, kept per kind;
## walking, aiming, limping, staggering and falling are worked out here from what the rules say (engine robot dictionary).
## A part that breaks off is handed to the world (loose) and flies away.

const Look = preload("res://scripts/games/techwars/techwars_look.gd")
const Data = preload("res://scripts/games/techwars/techwars_data.gd")
const DARK := Color("26282b")
const JOINT := Color("17181a")

static var _kept := {}           # "kind/skin" -> {joint: mesh}

var kind := ""
var body := ""
var size := 1.0
var mat: ShaderMaterial
var j := {}                      # joint name -> Node3D
var walk := 0.0
var kick := 0.0                  # recoil of its guns
var flash := 0.0
var fall := 0.0
var fall_side := 1.0
var spin := 0.0
var t := randf() * 10.0

# ================================================================ the plates

static func meshes(p_kind: String, skull: bool, col: Color = Color.BLACK, trim: Color = DARK) -> Dictionary:
	var key := "%s/%s/%s" % [p_kind, skull, col.to_html(false)]
	if _kept.has(key):
		return _kept[key]
	var d: Dictionary = Data.ROBOTS.get(p_kind, {"body": "biped", "col": "808080"})
	var c := col if col != Color.BLACK else Color(d.col)
	if skull and p_kind != "hero":
		c = c.lerp(Color("d8d0bc"), 0.55) if d.body != "core" else Color("1c1626")
	var eye := Color("39ff88") if skull else (Color("ff2f1c") if d.get("boss", false) or p_kind != "hero" else Color("63e8ff"))
	if p_kind in ["hero", "beacon"]:
		eye = Color("63e8ff")
	var out := {}
	match str(d.body):
		"crab":
			out = _crab(p_kind, c, eye, skull)
		"drone":
			out = _drone(c, eye, skull)
		"turret":
			out = _turret(c, eye)
		"core":
			out = _core(c, Color("ff7a1c") if not skull else Color("39ff88"))
		"beacon":
			out = _beacon(c)
		_:
			out = _biped(p_kind, c, eye, skull, trim)
	_kept[key] = out
	return out

static func _mk() -> Look.Maker:
	return Look.Maker.new()

## All measures at size 1: hips 1.95 m up, shoulders 3.15, head 3.95.
static func _biped(k: String, c: Color, eye: Color, skull: bool, trim: Color) -> Dictionary:
	var o := {}
	var heavy := k in ["brute", "king", "furnace", "foreman", "smelter", "bulwark"]
	var slim := k in ["lancer", "ace"]
	var w := 1.22 if heavy else (0.84 if slim else 1.0)
	# hips
	var m := _mk()
	m.paint(c.darkened(0.25), 0.0, 0.7).plate(Vector3(0, 0, 0), Vector3(1.0 * w, 0.46, 0.72), 0.09, Vector2(1.12, 1.0))
	m.paint(JOINT, 1.0).tube(Vector3(0, 0.32, 0), 0.30, 0.26, 0.5, 1, 8)
	m.paint(trim, 1.0).plate(Vector3(0, -0.22, -0.32), Vector3(0.42, 0.42, 0.20), 0.05, Vector2(1.3, 1.0))
	o.hips = m.mesh()
	# torso, from the waist (y 0 = 2.35 m)
	m = _mk()
	m.paint(c, 0.0, 0.55).plate(Vector3(0, 0.52, -0.05), Vector3(1.62 * w, 0.86, 1.12), 0.13, Vector2(1.08, 0.86))
	m.paint(c.darkened(0.12), 0.0, 0.7).plate(Vector3(0, 0.60, -0.60), Vector3(0.98 * w, 0.62, 0.34), 0.10, Vector2(0.86, 0.6), Vector2(0, 0.08))
	m.paint(trim, 1.0).plate(Vector3(0, 0.02, 0), Vector3(1.0 * w, 0.36, 0.78), 0.08, Vector2(1.2, 1.1))
	for s in [-1, 1]:
		m.paint(c.lightened(0.06), 0.0, 0.6).plate(Vector3(s * 0.62 * w, 0.98, 0.02), Vector3(0.56, 0.24, 0.96), 0.07, Vector2(0.9, 0.85))
		m.paint(trim, 1.0).tube(Vector3(s * 0.42 * w, 0.72, 0.72), 0.17, 0.15, 0.62, 1, 8)
		m.paint(eye if k == "hero" else Color("ff8a2a"), 2.0).tube(Vector3(s * 0.42 * w, 0.40, 0.72), 0.12, 0.10, 0.04, 1, 8)
		m.paint(JOINT, 1.0).tube(Vector3(s * 0.96 * w, 0.78, 0), 0.24, 0.24, 0.36, 0, 8)
	for i in 3:
		m.paint(DARK, 1.0).box(Vector3(0, 0.42 + i * 0.13, -0.79 + i * 0.03), Vector3(0.52 * w, 0.05, 0.05))
	if heavy:
		m.paint(c.darkened(0.2), 0.0, 0.8).plate(Vector3(0, 1.12, 0.10), Vector3(1.5, 0.40, 0.95), 0.10, Vector2(0.8, 0.8))
	if k in ["king", "foreman"]:
		for i in 5:
			m.paint(trim, 1.0).plate(Vector3((i - 2) * 0.36, 1.56 - absf(i - 2) * 0.10, 0.36), Vector3(0.14, 0.62, 0.14), 0.03, Vector2(0.3, 0.3))
	if k in ["furnace", "smelter"]:
		m.paint(Color("ff6a10"), 2.0).plate(Vector3(0, 0.52, -0.80), Vector3(0.78, 0.46, 0.06), 0.02)
		for s in [-1, 1]:
			m.paint(DARK, 1.0).tube(Vector3(s * 0.55, 1.75, 0.45), 0.20, 0.16, 1.3, 1, 8)
	o.torso = m.mesh()
	# head
	m = _mk()
	if skull:
		_skull(m, Color("e4dcc4"), eye, 1.0)
	elif k == "hero":
		m.paint(c.lightened(0.08), 0.0, 0.4).plate(Vector3(0, 0.05, 0.04), Vector3(0.60, 0.50, 0.66), 0.10, Vector2(0.76, 0.76))
		m.paint(eye, 2.0).plate(Vector3(0, 0.06, -0.28), Vector3(0.50, 0.15, 0.10), 0.03)
		m.paint(trim, 1.0).plate(Vector3(0, -0.14, -0.26), Vector3(0.36, 0.18, 0.18), 0.04)
		for s in [-1, 1]:
			m.paint(trim, 1.0).plate(Vector3(s * 0.34, 0.12, 0.10), Vector3(0.10, 0.30, 0.34), 0.03)
		m.paint(DARK, 1.0).tube(Vector3(0.34, 0.52, 0.16), 0.025, 0.012, 0.62, 1, 5)
	elif slim:
		m.paint(c, 0.0, 0.5).plate(Vector3(0, 0.02, -0.06), Vector3(0.36, 0.46, 0.78), 0.08, Vector2(0.6, 0.7), Vector2(0, 0.1))
		m.paint(eye, 2.0).tube(Vector3(0, 0.02, -0.48), 0.12, 0.10, 0.06, 2, 10)
		if k == "ace":
			m.paint(trim, 1.0).plate(Vector3(0, 0.42, 0.10), Vector3(0.05, 0.50, 0.42), 0.02, Vector2(1, 0.3), Vector2(0, 0.2))
	elif heavy:
		m.paint(c.darkened(0.1), 0.0, 0.7).plate(Vector3(0, -0.10, -0.10), Vector3(0.80, 0.42, 0.70), 0.09, Vector2(0.7, 0.7))
		m.paint(eye, 2.0).box(Vector3(0, -0.08, -0.45), Vector3(0.56, 0.08, 0.05))
		for s in [-1, 1]:
			m.paint(trim, 1.0).plate(Vector3(s * 0.30, -0.28, -0.36), Vector3(0.12, 0.26, 0.22), 0.03, Vector2(0.6, 0.6))
	else:
		m.paint(c.lightened(0.04), 0.0, 0.6).plate(Vector3(0, 0.0, 0.0), Vector3(0.56, 0.42, 0.62), 0.08, Vector2(0.8, 0.8))
		for s in [-1, 1]:
			m.paint(eye, 2.0).box(Vector3(s * 0.13, 0.02, -0.32), Vector3(0.15, 0.09, 0.05))
		m.paint(JOINT, 1.0).tube(Vector3(0, -0.28, 0), 0.15, 0.15, 0.24, 1, 8)
	o.head = m.mesh()
	# arms, from the shoulder
	for s in [1, -1]:
		m = _mk()
		m.paint(c, 0.0, 0.7).plate(Vector3(s * 0.10, 0.06, 0), Vector3(0.70, 0.62, 0.84), 0.12, Vector2(0.82, 0.82))
		m.paint(c.darkened(0.2), 0.0, 0.8).plate(Vector3(s * 0.12, 0.42, 0), Vector3(0.52, 0.14, 0.62), 0.05)
		m.paint(JOINT, 1.0).tube(Vector3(s * 0.08, -0.40, 0.0), 0.17, 0.15, 0.6, 1, 8)
		m.paint(trim, 1.0).tube(Vector3(s * 0.08, -0.72, 0.0), 0.21, 0.21, 0.34, 0, 8)
		var gun := Vector3(s * 0.08, -0.74, -0.44)
		m.paint(c.lightened(0.03), 0.0, 0.7).plate(gun + Vector3(0, 0, 0.12), Vector3(0.50, 0.46, 0.92), 0.09, Vector2(0.9, 0.95))
		_weapon(m, k, s, gun, eye)
		o["arm_r" if s > 0 else "arm_l"] = m.mesh()
	# a leg: thigh from the hip joint down 0.9, shin 0.85, foot
	m = _mk()
	m.paint(JOINT, 1.0).tube(Vector3(0, 0, 0), 0.22, 0.22, 0.42, 0, 8)
	m.paint(c, 0.0, 0.7).plate(Vector3(0, -0.42, -0.02), Vector3(0.46 * w, 0.76, 0.56), 0.09, Vector2(1.15, 1.1))
	m.paint(trim, 1.0).tube(Vector3(0, -0.90, 0), 0.20, 0.20, 0.50 * w, 0, 8)
	o.thigh = m.mesh()
	m = _mk()
	m.paint(c.darkened(0.06), 0.0, 0.85).plate(Vector3(0, -0.40, 0.03), Vector3(0.58 * w, 0.80, 0.62), 0.10, Vector2(0.80, 0.80))
	m.paint(c.lightened(0.05), 0.0, 0.9).plate(Vector3(0, -0.04, -0.26), Vector3(0.40 * w, 0.34, 0.16), 0.05, Vector2(0.8, 0.8))
	m.paint(JOINT, 1.0).tube(Vector3(0, -0.36, 0.38), 0.07, 0.07, 0.66, 1, 6)
	o.shin = m.mesh()
	m = _mk()
	m.paint(trim, 1.0).plate(Vector3(0, -0.02, -0.12), Vector3(0.62 * w, 0.24, 1.02), 0.07, Vector2(0.75, 0.62), Vector2(0, 0.12))
	m.paint(c.darkened(0.2), 0.0, 1.0).plate(Vector3(0, 0.06, -0.48), Vector3(0.50 * w, 0.18, 0.30), 0.05, Vector2(0.8, 0.5))
	o.foot = m.mesh()
	# a shield to walk behind
	if k == "bulwark":                                # a wall with a ram on it
		m = _mk()
		m.paint(c.lightened(0.08), 0.0, 0.9).plate(Vector3.ZERO, Vector3(2.5, 2.9, 0.26), 0.14, Vector2(0.90, 1.0))
		for i in 3:
			m.paint(Color("d99a12"), 0.0, 1.0).box(Vector3((i - 1) * 0.72, 0.85, -0.16), Vector3(0.40, 0.22, 0.04))
			m.paint(DARK, 1.0).plate(Vector3((i - 1) * 0.72, -0.35, -0.30), Vector3(0.34, 0.34, 0.46), 0.05, Vector2(0.4, 0.4))
		o.plate = m.mesh()
	if k == "warden":
		m = _mk()
		m.paint(c.lightened(0.10), 0.0, 0.9).plate(Vector3.ZERO, Vector3(1.9, 2.7, 0.20), 0.10, Vector2(0.86, 1.0))
		m.paint(Color("d99a12"), 0.0, 1.0).box(Vector3(0, 0.72, -0.12), Vector3(1.5, 0.16, 0.03))
		m.paint(DARK, 1.0).box(Vector3(0, 0.25, -0.12), Vector3(0.9, 0.12, 0.03))
		o.plate = m.mesh()
	if Data.ROBOTS.get(k, {}).get("reactor", false):
		m = _mk()
		m.paint(DARK, 1.0).tube(Vector3.ZERO, 0.42, 0.42, 0.66, 2, 10)
		m.paint(Color("ff7a1c"), 2.0).tube(Vector3(0, 0, 0.32), 0.30, 0.24, 0.10, 2, 10)
		for i in 4:
			m.paint(DARK, 1.0).box(Vector3(0, 0, 0.36).rotated(Vector3(0, 0, 1), 0), Vector3(0.70 if i % 2 == 0 else 0.07, 0.07 if i % 2 == 0 else 0.70, 0.06))
		o.reactor = m.mesh()
	return o

static func _weapon(m: Look.Maker, k: String, s: int, g: Vector3, eye: Color) -> void:
	match k:
		"lancer":
			if s > 0:
				m.paint(DARK, 1.0).tube(g + Vector3(0, 0, -1.10), 0.13, 0.10, 1.9, 2, 8)
				for i in 4:
					m.paint(eye, 2.0).tube(g + Vector3(0, 0, -0.60 - i * 0.36), 0.16, 0.16, 0.05, 2, 8)
			else:
				_claw(m, g)
		"warden":
			if s > 0:
				for a in 4:
					m.paint(DARK, 1.0).tube(g + Vector3((a % 2 - 0.5) * 0.22, (a / 2 - 0.5) * 0.22, -0.60), 0.09, 0.09, 0.7, 2, 6)
		"smelter":
			m.paint(Color("55382a"), 1.0).tube(g + Vector3(0, -0.02, -0.72), 0.30, 0.22, 0.8, 2, 10)
			m.paint(Color("ff6a10"), 2.0).tube(g + Vector3(0, -0.02, -1.13), 0.24, 0.24, 0.04, 2, 10)
		"bulwark":
			for a in 2:
				m.paint(DARK, 1.0).tube(g + Vector3((a - 0.5) * 0.26, 0.04, -0.80), 0.11, 0.10, 1.0, 2, 8)
		"brute":
			m.paint(DARK, 0.0, 0.9).plate(g + Vector3(s * 0.05, 0.30, -0.10), Vector3(0.62, 0.62, 0.90), 0.06)
			for a in 4:
				m.paint(Color("a83018"), 1.0).tube(g + Vector3(s * 0.05 + (a % 2 - 0.5) * 0.28, 0.30 + (a / 2 - 0.5) * 0.28, -0.58), 0.10, 0.03, 0.18, 2, 6)
		"king":
			if s > 0:
				m.paint(DARK, 1.0).tube(g + Vector3(0, 0, -0.80), 0.20, 0.18, 1.0, 2, 8)
			else:
				_claw(m, g, 1.5)
		"furnace":
			m.paint(DARK, 1.0).tube(g + Vector3(0, 0, -0.70), 0.24, 0.30, 0.9, 2, 10)
			m.paint(Color("ff6a10"), 2.0).tube(g + Vector3(0, 0, -1.16), 0.22, 0.20, 0.05, 2, 10)
		_:
			m.paint(DARK, 1.0).tube(g + Vector3(0, 0.04, -0.72), 0.11, 0.09, 0.95, 2, 8)
			m.paint(JOINT, 1.0).tube(g + Vector3(0, 0.04, -1.18), 0.13, 0.13, 0.14, 2, 8)
			m.paint(DARK, 1.0).plate(g + Vector3(0, -0.26, -0.20), Vector3(0.22, 0.26, 0.40), 0.04)

static func _claw(m: Look.Maker, g: Vector3, k: float = 1.0) -> void:
	for a in 3:
		var u := (a - 1) * 0.20 * k
		m.paint(DARK, 1.0).plate(g + Vector3(u, -0.06, -0.58), Vector3(0.12, 0.14, 0.62) * k, 0.03, Vector2(0.7, 0.4))

## Skull mode: a bone-white skull for a head.
static func _skull(m: Look.Maker, bone: Color, eye: Color, k: float) -> void:
	m.paint(bone, 0.0, 0.25).plate(Vector3(0, 0.12, 0.04) * k, Vector3(0.66, 0.52, 0.74) * k, 0.16 * k, Vector2(0.72, 0.74))
	m.paint(bone.darkened(0.08), 0.0, 0.3).plate(Vector3(0, -0.20, -0.16) * k, Vector3(0.42, 0.26, 0.40) * k, 0.06 * k, Vector2(1.25, 1.1))
	for s in [-1, 1]:
		m.paint(Color("0a0a0c"), 1.0).plate(Vector3(s * 0.16, 0.02, -0.33) * k, Vector3(0.21, 0.20, 0.08) * k, 0.05 * k)
		m.paint(eye, 2.0).plate(Vector3(s * 0.16, 0.02, -0.37) * k, Vector3(0.10, 0.09, 0.03) * k, 0.02 * k)
	m.paint(Color("0a0a0c"), 1.0).box(Vector3(0, -0.10, -0.36) * k, Vector3(0.07, 0.10, 0.05) * k)
	for i in 5:
		m.paint(Color("0a0a0c"), 1.0).box(Vector3((i - 2) * 0.075, -0.25, -0.365) * k, Vector3(0.018, 0.13, 0.03) * k)

static func _crab(k: String, c: Color, eye: Color, skull: bool) -> Dictionary:
	var o := {}
	var m := _mk()
	m.paint(c, 0.0, 0.7).plate(Vector3(0, 0.12, 0.08), Vector3(1.40, 0.56, 1.66), 0.16, Vector2(0.72, 0.70))
	m.paint(c.darkened(0.3), 0.0, 0.9).plate(Vector3(0, -0.22, 0.08), Vector3(1.10, 0.30, 1.30), 0.08, Vector2(1.2, 1.2))
	m.paint(c.lightened(0.06), 0.0, 0.8).plate(Vector3(0, 0.44, 0.30), Vector3(0.66, 0.24, 0.90), 0.08, Vector2(0.6, 0.6))
	for s in [-1, 1]:
		m.paint(Color("ff8a2a"), 2.0).box(Vector3(s * 0.34, 0.22, 0.92), Vector3(0.16, 0.10, 0.05))
	if k == "claw":
		for s in [-1, 1]:
			m.paint(DARK, 1.0).tube(Vector3(s * 0.36, 0.56, -0.30), 0.13, 0.11, 1.3, 2, 8)
	elif k == "hound":                                 # a mane of plates, two short guns
		for i in 5:
			m.paint(c.darkened(0.25), 0.0, 1.0).plate(Vector3((i - 2) * 0.26, 0.52 - absf(i - 2) * 0.08, -0.34), Vector3(0.16, 0.52, 0.20), 0.03, Vector2(0.3, 0.4), Vector2(0, 0.16))
		for s in [-1, 1]:
			m.paint(DARK, 1.0).tube(Vector3(s * 0.62, 0.20, -0.55), 0.09, 0.08, 0.7, 2, 8)
	elif k == "widow":
		m.paint(Color("7fd4ff"), 2.0).plate(Vector3(0, 0.62, 0.72), Vector3(0.62, 0.70, 0.62), 0.16, Vector2(0.5, 0.5))
	o.torso = m.mesh()
	m = _mk()
	if skull:
		_skull(m, Color("e4dcc4"), eye, 0.95)
	else:
		m.paint(c.darkened(0.15), 0.0, 0.6).plate(Vector3(0, 0, 0.06), Vector3(0.74, 0.42, 0.52), 0.09, Vector2(0.7, 0.8))
		m.paint(eye, 2.0).tube(Vector3(0, 0.02, -0.22), 0.15, 0.12, 0.08, 2, 10)
		for s in [-1, 1]:
			m.paint(eye, 2.0).box(Vector3(s * 0.26, 0.05, -0.20), Vector3(0.09, 0.06, 0.05))
	for s in [-1, 1]:
		m.paint(DARK, 1.0).plate(Vector3(s * 0.26, -0.24, -0.36), Vector3(0.12, 0.12, 0.62), 0.03, Vector2(0.5, 1.0))
	o.head = m.mesh()
	m = _mk()                                         # thigh: out and up along +x
	m.paint(JOINT, 1.0).tube(Vector3(0, 0, 0), 0.19, 0.19, 0.30, 2, 8)
	m.paint(c.darkened(0.08), 0.0, 0.8).plate(Vector3(0.46, 0, 0), Vector3(0.94, 0.28, 0.34), 0.07)
	o.thigh = m.mesh()
	m = _mk()                                         # shin: a spike down along -y
	m.paint(DARK, 1.0).tube(Vector3(0, 0, 0), 0.15, 0.15, 0.34, 2, 8)
	m.paint(c.darkened(0.18), 0.0, 0.9).plate(Vector3(0, -0.52, 0), Vector3(0.12, 1.16, 0.14), 0.03, Vector2(2.6, 2.2))
	o.shin = m.mesh()
	return o

static func _drone(c: Color, eye: Color, skull: bool) -> Dictionary:
	var o := {}
	var m := _mk()
	m.paint(c, 0.0, 0.6).plate(Vector3(0, 0, 0.10), Vector3(0.92, 0.48, 1.30), 0.14, Vector2(0.72, 0.72))
	m.paint(DARK, 1.0).plate(Vector3(0, -0.30, 0.02), Vector3(0.34, 0.26, 0.90), 0.05)
	for s in [-1, 1]:
		m.paint(DARK, 1.0).tube(Vector3(s * 0.78, 0.04, 0.08), 0.07, 0.07, 0.8, 0, 6)
		m.paint(c.darkened(0.2), 0.0, 0.8).tube(Vector3(s * 1.22, 0.04, 0.08), 0.50, 0.46, 0.20, 1, 12, false)
		m.paint(DARK, 1.0).tube(Vector3(s * 0.20, -0.34, -0.66), 0.06, 0.05, 0.6, 2, 6)
	m.paint(Color("ff8a2a"), 2.0).box(Vector3(0, 0.04, 0.77), Vector3(0.36, 0.12, 0.04))
	o.torso = m.mesh()
	m = _mk()
	m.paint(Color("55585c"), 1.0).box(Vector3.ZERO, Vector3(0.92, 0.02, 0.10))
	m.paint(Color("55585c"), 1.0).box(Vector3.ZERO, Vector3(0.10, 0.02, 0.92))
	o.rotor = m.mesh()
	m = _mk()
	if skull:
		_skull(m, Color("e4dcc4"), eye, 0.8)
	else:
		m.paint(DARK, 1.0).tube(Vector3(0, 0, 0.05), 0.28, 0.24, 0.30, 2, 10)
		m.paint(eye, 2.0).tube(Vector3(0, 0, -0.12), 0.18, 0.14, 0.08, 2, 10)
	o.head = m.mesh()
	return o

static func _turret(c: Color, eye: Color) -> Dictionary:
	var o := {}
	var m := _mk()
	m.paint(c, 0.0, 0.8).tube(Vector3(0, 0.55, 0), 1.05, 0.72, 1.1, 1, 8)
	m.paint(DARK, 1.0).tube(Vector3(0, 1.4, 0), 0.44, 0.40, 0.7, 1, 8)
	for i in 4:
		var a := i * PI * 0.5 + PI * 0.25
		m.paint(c.darkened(0.2), 0.0, 1.0).plate(Vector3(cos(a) * 1.05, 0.18, sin(a) * 1.05), Vector3(0.62, 0.36, 0.62), 0.07, Vector2(0.7, 0.7))
	o.torso = m.mesh()
	m = _mk()
	m.paint(c.lightened(0.04), 0.0, 0.7).plate(Vector3(0, 0, 0.05), Vector3(1.12, 0.74, 1.10), 0.13, Vector2(0.8, 0.8))
	m.paint(eye, 2.0).box(Vector3(0, 0.12, -0.52), Vector3(0.40, 0.10, 0.06))
	for s in [-1, 1]:
		m.paint(DARK, 1.0).tube(Vector3(s * 0.40, -0.12, -0.95), 0.11, 0.09, 1.1, 2, 8)
	o.head = m.mesh()
	return o

static func _core(c: Color, hot: Color) -> Dictionary:
	var o := {}
	var m := _mk()
	m.paint(c, 0.0, 0.9).tube(Vector3(0, 0.30, 0), 1.75, 1.55, 0.6, 1, 12)
	m.paint(hot, 2.0).tube(Vector3(0, 2.2, 0), 0.80, 0.80, 3.0, 1, 12, false)
	m.paint(DARK, 1.0).tube(Vector3(0, 2.2, 0), 0.98, 0.98, 0.34, 1, 12)
	m.paint(c, 0.0, 0.8).tube(Vector3(0, 3.95, 0), 1.25, 0.9, 0.55, 1, 12)
	for i in 4:
		var a := i * PI * 0.5
		m.paint(c.lightened(0.05), 0.0, 0.8).plate(Vector3(cos(a) * 1.30, 2.05, sin(a) * 1.30), Vector3(0.40, 3.5, 0.40), 0.08)
	o.torso = m.mesh()
	return o

static func _beacon(c: Color) -> Dictionary:
	var o := {}
	var m := _mk()
	m.paint(c, 0.0, 0.6).plate(Vector3(0, 0.45, 0), Vector3(2.7, 0.9, 2.7), 0.16, Vector2(0.72, 0.72))
	m.paint(Color("d99a12"), 0.0, 0.9).plate(Vector3(0, 1.15, 0), Vector3(1.5, 0.6, 1.5), 0.10, Vector2(0.8, 0.8))
	m.paint(DARK, 1.0).tube(Vector3(0, 4.4, 0), 0.26, 0.12, 6.4, 1, 8)
	for i in 3:
		m.paint(Color("4ec8ff"), 2.0).tube(Vector3(0, 2.4 + i * 1.5, 0), 0.36 - i * 0.05, 0.36 - i * 0.05, 0.16, 1, 10)
	m.paint(Color("4ec8ff"), 2.0).tube(Vector3(0, 7.7, 0), 0.24, 0.02, 0.5, 1, 8)
	o.torso = m.mesh()
	return o

# ================================================================ standing it up

func setup(p_kind: String, look: Dictionary, real: bool, col: Color = Color.BLACK, trim: Color = DARK) -> void:
	kind = p_kind
	var d: Dictionary = Data.ROBOTS.get(kind, {"body": "biped", "size": 1.0})
	body = d.body
	size = d.size
	scale = Vector3.ONE * size
	fall_side = -1.0 if randf() < 0.5 else 1.0
	mat = Look.surface(Look.HULL, look, real)
	var m := meshes(kind, bool(look.neon), col, trim)
	match body:
		"biped":
			_node("hips", null, Vector3(0, 1.95, 0), m.hips)
			_node("torso", j.hips, Vector3(0, 0.42, 0), m.torso)
			_node("head", j.torso, Vector3(0, 1.36, -0.12), m.head)
			_node("arm_r", j.torso, Vector3(1.22, 0.82, 0), m.arm_r)
			_node("arm_l", j.torso, Vector3(-1.22, 0.82, 0), m.arm_l)
			for s in ["r", "l"]:
				_node("leg_" + s, j.hips, Vector3(0.46 if s == "r" else -0.46, -0.08, 0), m.thigh)
				_node("shin_" + s, j["leg_" + s], Vector3(0, -0.90, 0), m.shin)
				_node("foot_" + s, j["shin_" + s], Vector3(0, -0.86, 0), m.foot)
			if m.has("plate"):
				_node("plate", j.torso, Vector3(0, -0.15, -1.45), m.plate)
			if m.has("reactor"):
				_node("reactor", j.torso, Vector3(0, 0.62, 0.86), m.reactor)
		"crab":
			_node("torso", null, Vector3(0, 1.25, 0), m.torso)
			_node("head", j.torso, Vector3(0, 0.06, -0.92), m.head)
			for i in 6:
				var s := 1.0 if i < 3 else -1.0
				var hip := _node("hip%d" % i, j.torso, Vector3(s * 0.56, -0.04, (i % 3 - 1) * 0.58 + 0.05), m.thigh)
				hip.rotation = Vector3(0, (0.0 if s > 0 else PI) - (i % 3 - 1) * 0.55 * s * -1.0, 0)
				_node("knee%d" % i, hip, Vector3(0.92, 0, 0), m.shin)
		"drone":
			_node("torso", null, Vector3.ZERO, m.torso)
			_node("head", j.torso, Vector3(0, -0.1, -0.62), m.head)
			_node("rotor_r", j.torso, Vector3(1.22, 0.06, 0.08), m.rotor)
			_node("rotor_l", j.torso, Vector3(-1.22, 0.06, 0.08), m.rotor)
		"turret":
			_node("torso", null, Vector3.ZERO, m.torso)
			_node("head", j.torso, Vector3(0, 2.3, 0), m.head)
		_:
			_node("torso", null, Vector3.ZERO, m.torso)
	for k in j:
		(j[k] as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if real else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _node(name_: String, under, at: Vector3, m: Mesh) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.name = name_
	n.mesh = m
	n.material_override = mat
	n.position = at
	(under if under != null else self).add_child(n)
	j[name_] = n
	return n

## The pieces that go when a part breaks. Returns the nodes (still in place), already out of our hands.
func loose(part: String) -> Array:
	var out := []
	var names: Array = [part]
	if body == "crab" and part.begins_with("leg"):
		names = ["hip0", "hip1", "hip2"] if part == "leg_r" else ["hip3", "hip4", "hip5"]
		names = names.slice(0, 2)
	elif body == "biped" and part.begins_with("leg"):
		names = ["shin_" + part.right(1)]          # it limps on the stump
	for n in names:
		if j.has(n):
			out.append(j[n])
			for k in j.keys():
				if j[k] == j[n] or (j[n] as Node).is_ancestor_of(j[k]):
					if k != n:
						j.erase(k)
			j.erase(n)
	return out

# ================================================================ moving it

## r = the robot in the rules; near = how close the camera is (far ones move their joints less often).
func follow(r: Dictionary, dt: float, prey: Vector3) -> void:
	t += dt
	position = r.pos
	rotation.y = r.yaw
	kick = maxf(0.0, kick - dt * 6.0)
	flash = maxf(0.0, 1.0 - r.hit_t * 9.0) if r.state != "dead" else 0.0
	mat.set_shader_parameter("hurt", flash * (0.28 if r.boss else 0.7))    # a big one is hit all the time
	if r.state == "dead":
		_fallen(dt, r)
		return
	var hurt: float = 1.0 - r.hp / r.max
	mat.set_shader_parameter("power", 1.0 if hurt < 0.6 or fmod(t * 9.0, 1.7) > 0.3 else 0.25)
	var speed: float = Vector2(r.v.x, r.v.z).length() / size
	walk += dt * speed * 1.05
	var pitch := 0.0
	if prey != Vector3.ZERO:
		var to: Vector3 = prey - (r.pos + Vector3(0, 2.8 * size, 0))
		pitch = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.7, 0.8)
	match body:
		"biped":
			_walk_biped(r, dt, speed, pitch)
		"crab":
			_walk_crab(r, speed)
		"drone":
			var tilt: Vector3 = r.v.rotated(Vector3.UP, -r.yaw) * 0.03
			j.torso.rotation = Vector3(tilt.z, 0, -tilt.x)
			j.torso.position.y = sin(t * 2.4) * 0.16
			spin += dt * 34.0
			for k in ["rotor_r", "rotor_l"]:
				j[k].rotation.y = spin
		"turret":
			if j.has("head"):
				j.head.rotation.x = pitch
				j.head.position.z = kick * 0.12
		"core":
			mat.set_shader_parameter("power", 0.75 + 0.35 * sin(t * 3.0) + hurt * 0.6)
		"beacon":
			mat.set_shader_parameter("power", 0.4 + 0.9 * pow(maxf(0.0, sin(t * 2.2)), 4.0))

func _walk_biped(r: Dictionary, dt: float, speed: float, pitch: float) -> void:
	var go := clampf(speed / 5.0, 0.0, 1.35)
	var ph := walk * 1.05
	var limp: float = 0.35 if r.slow < 1.0 else 0.0
	var crouch := 0.0
	var lean := 0.05 * go
	var sway := 0.0
	var arms := Vector3(pitch, 0, 0)
	if r.stun > 0.0:
		sway = sin(t * 9.0) * 0.12
		lean = 0.28
		crouch = 0.25
		arms.x = -0.7 + sin(t * 7.0) * 0.15
	match str(r.act):
		"stomp":
			crouch = -0.15 + 0.5 * smoothstep(0.25, 0.0, r.act_t)
			lean = -0.18 + 0.5 * smoothstep(0.25, 0.0, r.act_t)
		"charge":
			lean = 0.45
			crouch = 0.22
		"lance":
			crouch = 0.28
		"bite":
			arms.x = 1.3 - 2.6 * smoothstep(0.3, 0.0, r.act_t)
			lean = 0.2
	if r.state == "drop":
		crouch = -0.1
		arms = Vector3(0.5, 0, 0)
	var hips: Node3D = j.hips
	hips.position.y = 1.95 - crouch * 0.8 - limp * 0.25 * maxf(0.0, sin(ph)) + absf(cos(ph)) * 0.09 * go
	hips.rotation = Vector3(-lean * 0.4, 0, sway * 0.5 + sin(ph) * 0.03 * go)
	for s in ["r", "l"]:
		if not j.has("leg_" + s):
			continue
		var a := ph + (0.0 if s == "r" else PI)
		var swing := sin(a) * 0.52 * go
		var bend := maxf(0.0, cos(a)) * 0.75 * go
		var up := swing + crouch * 1.0 + bend * 0.45
		if str(r.act) == "stomp" and s == "r":
			var lift := smoothstep(0.9, 0.35, r.act_t) * smoothstep(0.0, 0.16, r.act_t)
			up += 1.1 * lift
			bend += 1.0 * lift
		j["leg_" + s].rotation.x = up
		if j.has("shin_" + s):
			j["shin_" + s].rotation.x = -(bend + crouch * 2.0 + 0.06)
			j["foot_" + s].rotation.x = -(up - bend - crouch * 2.0 - 0.06) * 0.9
	j.torso.rotation = Vector3(-lean + kick * 0.05, sin(ph) * 0.06 * go, sway)
	if j.has("head"):
		j.head.rotation = Vector3(pitch * 0.6 + lean, sin(t * 0.7) * 0.10, -sway)
	for s in ["r", "l"]:
		if j.has("arm_" + s):
			var n: Node3D = j["arm_" + s]
			var aim: float = 1.0 if r.act != "" or r.sees else 0.45
			n.rotation.x = lerpf(n.rotation.x, arms.x * aim + sin(ph + (PI if s == "r" else 0.0)) * 0.14 * go * (1.1 - aim) + lean - (1.0 - aim) * 0.35, minf(1.0, dt * 9.0))
			n.position.z = kick * 0.16

func _walk_crab(r: Dictionary, speed: float) -> void:
	var go := clampf(speed / 6.0, 0.0, 1.3)
	var ph := walk * 1.5
	var low := 0.0
	if r.stun > 0.0:
		low = 0.35
	if str(r.act) == "stomp":
		low = -0.35 + 0.8 * smoothstep(0.25, 0.0, r.act_t)
	elif str(r.act) == "bite":
		low = 0.1
	if r.slow < 1.0:
		low += 0.16
	var tr: Node3D = j.torso
	tr.position.y = 1.25 - low + absf(sin(ph)) * 0.05 * go
	tr.rotation = Vector3((0.22 if str(r.act) == "charge" else 0.0) + sin(ph * 2.0) * 0.02 * go, 0, (0.16 if r.slow < 1.0 else 0.0) * fall_side + sin(ph) * 0.03 * go)
	if j.has("head"):
		j.head.position.z = -0.92 - (0.35 * smoothstep(0.2, 0.0, r.act_t) if str(r.act) == "bite" else 0.0)
	for i in 6:
		if not j.has("hip%d" % i):
			continue
		var s := 1.0 if i < 3 else -1.0
		var a := ph + (0.0 if i % 2 == 0 else PI)
		var lift := maxf(0.0, cos(a)) * 0.34 * go
		var yaw0: float = (0.0 if s > 0 else PI) + (i % 3 - 1) * 0.55 * s
		var up := 0.42 + lift + low * 0.45
		j["hip%d" % i].rotation = Vector3(0, yaw0 + sin(a) * 0.30 * go * s, up)
		j["knee%d" % i].rotation.z = -up + 0.18 - lift * 0.5

func _fallen(dt: float, r: Dictionary) -> void:
	fall = minf(1.0, fall + dt * (1.5 if size < 2.0 else 0.8))
	var k := fall * fall
	mat.set_shader_parameter("burnt", minf(1.0, fall * 1.4))
	mat.set_shader_parameter("power", maxf(0.0, 1.0 - fall * 0.6) * clampf(1.5 - float(r.get("dead_t", 0.0)) / 6.0, 0.0, 1.0))      # the embers go out
	match body:
		"biped":
			j.hips.position.y = lerpf(1.95, 0.62, k)
			j.hips.rotation = Vector3(-1.25 * k, 0, 0.35 * k * fall_side)
			j.torso.rotation = Vector3(-0.25 * k, 0.4 * k * fall_side, 0)
			for s in ["r", "l"]:
				if j.has("leg_" + s):
					j["leg_" + s].rotation.x = lerpf(j["leg_" + s].rotation.x, 0.9 if s == "r" else 0.2, dt * 4.0)
				if j.has("shin_" + s):
					j["shin_" + s].rotation.x = lerpf(j["shin_" + s].rotation.x, -1.3 if s == "r" else -0.3, dt * 4.0)
		"crab":
			j.torso.position.y = lerpf(1.25, 0.42, k)
			j.torso.rotation.z = 0.30 * k * fall_side
			for i in 6:
				if j.has("hip%d" % i):
					j["hip%d" % i].rotation.z = lerpf(0.42, 0.95, k)
					j["knee%d" % i].rotation.z = lerpf(-0.3, -1.5, k)
		"drone":
			rotation.z = 0.7 * k * fall_side
		"turret":
			if j.has("head"):
				j.head.rotation.x = -0.5 * k
				j.head.rotation.z = 0.4 * k * fall_side
		_:
			j.torso.scale = Vector3(1, lerpf(1.0, 0.45, k), 1)
			j.torso.rotation.z = 0.14 * k * fall_side

# ================================================================ the arms you look along

## What hangs on your own arm: side r or l. The camera carries it, so it points along -z from the elbow (the origin).
static func arm_mesh(weapon: String, col: Color, trim: Color, skull: bool) -> ArrayMesh:
	var key := "arm/%s/%s/%s" % [weapon, col.to_html(false), skull]
	if _kept.has(key):
		return _kept[key].mesh
	var w := Data.weapon(weapon)
	var s := 1.0 if w.side == "r" else -1.0
	var m := _mk()
	var glow := Color("39ff88") if skull else Color("63e8ff")
	m.paint(col, 0.0, 0.8).plate(Vector3(0, 0, 0.10), Vector3(0.52, 0.46, 1.30), 0.08, Vector2(0.86, 0.96))
	m.paint(col.darkened(0.22), 0.0, 0.9).plate(Vector3(s * 0.23, 0.10, 0.02), Vector3(0.12, 0.34, 0.92), 0.04)
	m.paint(trim, 0.0, 0.7).plate(Vector3(0, 0.25, 0.22), Vector3(0.34, 0.08, 0.74), 0.03)
	m.paint(DARK, 1.0).tube(Vector3(-s * 0.24, -0.06, 0.05), 0.045, 0.045, 1.2, 2, 6)
	m.paint(glow, 2.0).box(Vector3(-s * 0.10, 0.295, 0.10), Vector3(0.03, 0.012, 0.34))
	for i in 4:
		m.paint(Color("6e6a64"), 1.0).tube(Vector3((-0.5 + i % 2) * 0.38, (-0.5 + i / 2) * 0.32, -0.55), 0.03, 0.03, 0.03, 2, 6)
	match weapon:
		"autocannon":
			m.paint(DARK, 1.0).tube(Vector3(0, 0, -0.72), 0.20, 0.20, 0.24, 2, 12)
			for i in 6:
				var a := i * TAU / 6.0
				m.paint(Color("3a3c40"), 1.0).tube(Vector3(cos(a) * 0.115, sin(a) * 0.115, -1.25), 0.042, 0.042, 1.0, 2, 7)
			m.paint(DARK, 1.0).tube(Vector3(0, 0, -1.10), 0.175, 0.175, 0.07, 2, 12)
			m.paint(DARK, 1.0).tube(Vector3(0, 0, -1.62), 0.175, 0.175, 0.07, 2, 12)
			m.paint(Color("a8842e"), 1.0).plate(Vector3(0.30, -0.22, -0.20), Vector3(0.22, 0.30, 0.46), 0.04)
		"scatter":
			for i in 2:
				m.paint(Color("33353a"), 1.0).tube(Vector3((i - 0.5) * 0.25, 0.03, -1.05), 0.125, 0.135, 1.0, 2, 10)
				m.paint(JOINT, 1.0).tube(Vector3((i - 0.5) * 0.25, 0.03, -1.56), 0.10, 0.10, 0.02, 2, 10)
			m.paint(col.darkened(0.3), 0.0, 1.0).plate(Vector3(0, -0.13, -0.90), Vector3(0.40, 0.16, 0.56), 0.05)
		"railgun":
			for i in 2:
				m.paint(Color("34383e"), 1.0).plate(Vector3((i - 0.5) * 0.24, 0.02, -1.45), Vector3(0.10, 0.20, 1.85), 0.03)
			for i in 6:
				m.paint(glow, 2.0).box(Vector3(0, 0.02, -0.72 - i * 0.27), Vector3(0.13, 0.05, 0.05))
			m.paint(DARK, 1.0).plate(Vector3(0, 0.02, -0.72), Vector3(0.44, 0.30, 0.22), 0.04)
		"ripper":
			m.paint(DARK, 1.0).plate(Vector3(0, 0.0, -0.84), Vector3(0.36, 0.34, 0.56), 0.05)
			for i in 3:
				m.paint(Color("b9c0c4"), 1.0).tube(Vector3(0, 0.05, -0.92 - i * 0.26), 0.30 - i * 0.03, 0.30 - i * 0.03, 0.045, 1, 14)
				m.paint(Color("ff5a3a") if not skull else glow, 2.0).tube(Vector3(0, 0.05, -0.92 - i * 0.26), 0.09, 0.09, 0.10, 1, 8)
			m.paint(Color("3a3c40"), 1.0).plate(Vector3(0, 0.05, -1.18), Vector3(0.10, 0.12, 1.0), 0.03)
		"plasma":
			m.paint(DARK, 1.0).tube(Vector3(0, 0.02, -0.95), 0.19, 0.24, 0.7, 2, 12)
			m.paint(Color("7a5cff") if not skull else glow, 2.0).tube(Vector3(0, 0.02, -1.31), 0.17, 0.17, 0.03, 2, 12)
			for i in 3:
				m.paint(Color("7a5cff") if not skull else glow, 2.0).tube(Vector3(0, 0.02, -0.76 - i * 0.18), 0.225 + i * 0.012, 0.23 + i * 0.012, 0.035, 2, 12)
		"missiles":
			m.paint(col.darkened(0.12), 0.0, 0.8).plate(Vector3(0, 0.02, -0.72), Vector3(0.62, 0.50, 0.80), 0.07)
			m.paint(trim, 1.0).plate(Vector3(0, 0.02, -1.08), Vector3(0.66, 0.54, 0.12), 0.05)
			for i in 4:
				m.paint(JOINT, 1.0).tube(Vector3((i % 2 - 0.5) * 0.28, 0.02 + (i / 2 - 0.5) * 0.24, -1.14), 0.105, 0.105, 0.03, 2, 10)
				m.paint(Color("c03a1c"), 1.0).tube(Vector3((i % 2 - 0.5) * 0.28, 0.02 + (i / 2 - 0.5) * 0.24, -1.18), 0.08, 0.02, 0.16, 2, 8)
		"swarm":
			m.paint(col.darkened(0.12), 0.0, 0.8).plate(Vector3(0, 0.04, -0.66), Vector3(0.84, 0.44, 0.72), 0.07)
			for i in 10:
				m.paint(JOINT, 1.0).tube(Vector3((i % 5 - 2) * 0.155, 0.04 + (i / 5 - 0.5) * 0.19, -1.03), 0.065, 0.065, 0.03, 2, 8)
				m.paint(Color("e0a020") if not skull else glow, 1.0).tube(Vector3((i % 5 - 2) * 0.155, 0.04 + (i / 5 - 0.5) * 0.19, -1.06), 0.048, 0.012, 0.11, 2, 7)
		"doomsday":
			m.paint(Color("2a2c30"), 1.0).tube(Vector3(0, 0.12, -0.94), 0.36, 0.42, 1.05, 2, 12)
			m.paint(JOINT, 1.0).tube(Vector3(0, 0.12, -1.48), 0.32, 0.32, 0.02, 2, 12)
			for i in 3:
				m.paint(Color("d99a12") if i != 1 else Color("b02018"), 0.0, 1.0).tube(Vector3(0, 0.12, -0.70 - i * 0.30), 0.435 - i * 0.012, 0.435 - i * 0.012, 0.09, 2, 12)
			m.paint(Color("ff3a20") if not skull else glow, 2.0).box(Vector3(0, 0.52, -0.62), Vector3(0.10, 0.05, 0.30))
		"flamer":
			m.paint(DARK, 1.0).tube(Vector3(0, 0, -0.95), 0.12, 0.17, 0.8, 2, 10)
			m.paint(Color("ff8a2a"), 2.0).tube(Vector3(0, 0, -1.36), 0.10, 0.10, 0.02, 2, 10)
			m.paint(Color("b03a1c"), 0.0, 0.9).tube(Vector3(s * 0.30, 0.10, -0.30), 0.11, 0.11, 0.9, 2, 10)
		"beam":
			m.paint(DARK, 1.0).plate(Vector3(0, 0, -0.80), Vector3(0.40, 0.36, 0.44), 0.06)
			m.paint(Color("3a3c40"), 1.0).tube(Vector3(0, 0, -1.22), 0.15, 0.09, 0.5, 2, 10)
			m.paint(Color("ff4a3a") if not skull else glow, 2.0).tube(Vector3(0, 0, -1.48), 0.07, 0.07, 0.03, 2, 10)
		"mortar":
			m.paint(Color("34363a"), 1.0).tube(Vector3(0, 0.10, -0.92), 0.27, 0.31, 0.95, 2, 12)
			m.paint(JOINT, 1.0).tube(Vector3(0, 0.10, -1.40), 0.24, 0.24, 0.02, 2, 12)
			m.paint(Color("d99a12"), 0.0, 1.0).tube(Vector3(0, 0.10, -1.24), 0.325, 0.325, 0.09, 2, 12)
	var mesh := m.mesh()
	_kept[key] = {"mesh": mesh}
	return mesh
