extends RefCounted

## Rust Pilot: bodies made of armor plates that are not plain robots: the parts of your own suit (Data.FRAMES, one mesh a
## slot, any with any), the machines of pack 4 (Tumbler, Crawler, Vulture, Static, Umbrella, Hauler) and the small things
## (drones, crates). Meshes only; techwars_robot.gd puts them on joints and moves them.

const Look = preload("res://scripts/games/techwars/techwars_look.gd")
const DARK := Color("26282b")
const JOINT := Color("17181a")
const GUN := Color("3a3c40")
const AMBER := Color("ff8a2a")

static func mk() -> Look.Maker:
	return Look.Maker.new()

# ================================================================ your own suit

## Where the hips are with these legs.
static func hip(legs: String) -> float:
	return {"strider": 1.95, "runner": 2.05, "pillar": 1.85, "quad": 1.75, "hover": 1.60}.get(legs, 1.95)

static func hero(build: Dictionary, c: Color, trim: Color, skull: bool) -> Dictionary:
	var o := {}
	var eye := Color("39ff88") if skull else Color("63e8ff")
	o.torso = _torso(str(build.torso), str(build.back), c, trim, eye)
	o.head = _head(str(build.head), c, trim, eye, skull)
	for s in [1, -1]:
		o["arm_r" if s > 0 else "arm_l"] = _shoulder(str(build.torso), s, c, trim)
	_legs(o, str(build.legs), c, trim, eye)
	return o

static func _torso(k: String, back: String, c: Color, trim: Color, eye: Color) -> Mesh:
	var m := mk()
	m.paint(trim, 1.0).plate(Vector3(0, 0.02, 0), Vector3(1.0, 0.36, 0.78), 0.08, Vector2(1.2, 1.1))
	for s in [-1, 1]:                                   # the pistons of the waist
		m.paint(Color("8d9296"), 1.0).tube(Vector3(s * 0.36, 0.06, -0.30), 0.05, 0.05, 0.5, 1, 6)
		m.paint(JOINT, 1.0).tube(Vector3(s * 0.96, 0.78, 0), 0.24, 0.24, 0.36, 0, 10)
	match k:
		"cage":                                          # bars, and the light of the pilot's seat behind them
			m.paint(DARK, 1.0).plate(Vector3(0, 0.55, 0.10), Vector3(1.10, 0.90, 0.70), 0.12, Vector2(1.1, 0.9))
			m.paint(eye, 2.0).plate(Vector3(0, 0.58, -0.30), Vector3(0.62, 0.46, 0.10), 0.05)
			for i in 5:
				m.paint(c, 0.0, 0.6).plate(Vector3((i - 2) * 0.27, 0.56, -0.52), Vector3(0.08, 0.90, 0.10), 0.02, Vector2(1.0, 1.0), Vector2(0, 0.12))
			for y in [0.18, 0.96]:
				m.paint(c.lightened(0.05), 0.0, 0.7).plate(Vector3(0, y, -0.38), Vector3(1.42, 0.14, 0.50), 0.05)
			for s in [-1, 1]:
				m.paint(c, 0.0, 0.6).plate(Vector3(s * 0.70, 0.60, 0.05), Vector3(0.18, 0.86, 0.86), 0.06, Vector2(1.0, 0.8))
		"bunker":
			m.paint(c, 0.0, 0.6).plate(Vector3(0, 0.56, 0), Vector3(1.86, 1.06, 1.34), 0.18, Vector2(1.04, 0.80))
			m.paint(c.darkened(0.14), 0.0, 0.8).plate(Vector3(0, 0.44, -0.74), Vector3(1.30, 0.66, 0.36), 0.10, Vector2(0.9, 0.5), Vector2(0, 0.10))
			m.paint(JOINT, 1.0).plate(Vector3(0, 0.88, -0.66), Vector3(1.06, 0.13, 0.12), 0.02)       # the slit
			m.paint(eye, 2.0).box(Vector3(0, 0.88, -0.73), Vector3(0.90, 0.05, 0.02))
			m.paint(trim, 3.0).box(Vector3(0, 0.12, -0.72), Vector3(1.20, 0.12, 0.10))
			for s in [-1, 1]:
				m.paint(c.lightened(0.06), 0.0, 0.9).plate(Vector3(s * 0.74, 1.10, 0.0), Vector3(0.62, 0.22, 1.10), 0.07, Vector2(0.9, 0.85))
				for i in 3:
					m.paint(Color("6e6a64"), 1.0).tube(Vector3(s * 0.55, 0.32 + i * 0.16, -0.93), 0.035, 0.035, 0.03, 2, 6)
		"twin":
			m.paint(c, 0.0, 0.55).plate(Vector3(0, 0.52, -0.02), Vector3(1.66, 0.90, 1.10), 0.14, Vector2(1.06, 0.84))
			for s in [-1, 1]:                             # two hearts
				m.paint(JOINT, 1.0).tube(Vector3(s * 0.40, 0.54, -0.60), 0.31, 0.31, 0.20, 2, 14)
				m.paint(AMBER if eye.b > 0.6 else eye, 2.0).tube(Vector3(s * 0.40, 0.54, -0.69), 0.21, 0.21, 0.05, 2, 14)
				for i in 4:
					var a := i * PI * 0.5 + PI * 0.25
					m.paint(trim, 1.0).box(Vector3(s * 0.40 + cos(a) * 0.24, 0.54 + sin(a) * 0.24, -0.72), Vector3(0.10, 0.10, 0.06))
				m.paint(c.lightened(0.06), 0.0, 0.6).plate(Vector3(s * 0.62, 1.00, 0.02), Vector3(0.54, 0.22, 0.90), 0.07, Vector2(0.9, 0.85))
				m.paint(GUN, 1.0).tube(Vector3(s * 0.82, 0.24, -0.42), 0.07, 0.07, 0.7, 2, 7)
			m.paint(DARK, 1.0).plate(Vector3(0, 0.50, -0.62), Vector3(0.16, 0.70, 0.22), 0.04)
		_:
			m.paint(c, 0.0, 0.55).plate(Vector3(0, 0.52, -0.05), Vector3(1.62, 0.86, 1.12), 0.13, Vector2(1.08, 0.86))
			m.paint(c.darkened(0.12), 0.0, 0.7).plate(Vector3(0, 0.60, -0.60), Vector3(0.98, 0.62, 0.34), 0.10, Vector2(0.86, 0.6), Vector2(0, 0.08))
			m.paint(eye, 2.0).plate(Vector3(0, 0.70, -0.80), Vector3(0.30, 0.10, 0.04), 0.01)
			for s in [-1, 1]:
				m.paint(c.lightened(0.06), 0.0, 0.6).plate(Vector3(s * 0.62, 0.98, 0.02), Vector3(0.56, 0.24, 0.96), 0.07, Vector2(0.9, 0.85))
				m.paint(DARK, 1.0).plate(Vector3(s * 0.62, 0.44, -0.56), Vector3(0.30, 0.34, 0.10), 0.03)       # air intakes
				for i in 3:
					m.paint(JOINT, 1.0).box(Vector3(s * 0.62, 0.34 + i * 0.10, -0.62), Vector3(0.24, 0.03, 0.03))
			for i in 3:
				m.paint(DARK, 1.0).box(Vector3(0, 0.40 + i * 0.09, -0.79 + i * 0.02), Vector3(0.52, 0.04, 0.05))
	# the collar round the neck
	m.paint(DARK, 1.0).tube(Vector3(0, 1.06, -0.08), 0.40, 0.32, 0.22, 1, 10)
	match back:
		"wings":
			m.paint(DARK, 1.0).plate(Vector3(0, 0.66, 0.70), Vector3(0.90, 0.80, 0.36), 0.08)
			for s in [-1, 1]:
				m.at = Transform3D(Basis.from_euler(Vector3(-0.35, 0, -s * 0.62)), Vector3(s * 0.42, 1.0, 0.78))
				m.paint(c, 0.0, 0.5).plate(Vector3(s * 0.62, 0.10, 0), Vector3(1.25, 0.46, 0.12), 0.04, Vector2(0.72, 0.8))
				m.paint(trim, 1.0).plate(Vector3(s * 1.12, 0.16, 0.0), Vector3(0.34, 0.60, 0.10), 0.03, Vector2(0.4, 0.8))
				m.paint(eye, 2.0).box(Vector3(s * 0.62, 0.36, 0.0), Vector3(0.95, 0.035, 0.06))
				m.at = Transform3D.IDENTITY
				_jet(m, Vector3(s * 0.46, 0.30, 0.86), 0.24, eye)
		"radiator":
			m.paint(DARK, 1.0).plate(Vector3(0, 0.70, 0.72), Vector3(1.10, 0.90, 0.26), 0.06)
			for i in 7:
				m.paint(Color("9a9488"), 1.0).plate(Vector3((i - 3) * 0.17, 0.82, 0.96), Vector3(0.05, 1.10, 0.36), 0.015)
			m.paint(AMBER, 2.0).box(Vector3(0, 0.36, 0.90), Vector3(1.0, 0.05, 0.10))
			for s in [-1, 1]:
				_jet(m, Vector3(s * 0.36, 0.10, 0.80), 0.15, eye)
		"drum":
			m.paint(trim, 0.0, 0.8).tube(Vector3(0, 0.74, 0.86), 0.50, 0.50, 1.30, 0, 14)
			for s in [-1, 1]:
				m.paint(DARK, 1.0).tube(Vector3(s * 0.56, 0.74, 0.86), 0.54, 0.54, 0.10, 0, 14)
				m.paint(Color("a8842e"), 1.0)                # belts to the arms
				for i in 5:
					m.box(Vector3(s * (0.74 + i * 0.07), 0.86 - i * 0.02 + 0.10 * sin(i * 0.8), 0.72 - i * 0.14), Vector3(0.10, 0.20, 0.10))
			m.paint(Color("ffffff"), 3.0).box(Vector3(0, 0.74, 1.35), Vector3(0.9, 0.18, 0.04))
		"hive":
			m.paint(DARK, 1.0).plate(Vector3(0, 0.80, 0.82), Vector3(1.30, 1.10, 0.52), 0.08)
			for i in 6:                                    # six little doors
				var p := Vector3((i % 3 - 1) * 0.40, 0.54 + (i / 3) * 0.48, 1.09)
				m.paint(c, 0.0, 0.7).plate(p, Vector3(0.34, 0.40, 0.06), 0.03)
				m.paint(eye if i % 2 == 0 else AMBER, 2.0).box(p + Vector3(0, 0.13, 0.04), Vector3(0.16, 0.03, 0.02))
			m.paint(GUN, 1.0).tube(Vector3(0.52, 1.64, 0.82), 0.025, 0.012, 0.7, 1, 5)
		_:
			m.paint(c.darkened(0.2), 0.0, 0.7).plate(Vector3(0, 0.66, 0.68), Vector3(0.84, 0.74, 0.36), 0.08, Vector2(0.9, 0.8))
			for s in [-1, 1]:
				m.paint(trim, 1.0).tube(Vector3(s * 0.42, 0.74, 0.74), 0.18, 0.16, 0.66, 1, 10)
				_jet(m, Vector3(s * 0.42, 0.34, 0.74), 0.15, eye)
	return m.mesh()

static func _jet(m: Look.Maker, p: Vector3, r: float, glow: Color) -> void:
	m.paint(GUN, 1.0).tube(p, r * 1.15, r * 0.8, r * 1.6, 1, 10)
	m.paint(glow, 2.0).tube(p - Vector3(0, r * 0.78, 0), r * 0.9, r * 0.9, 0.03, 1, 10)

static func _head(k: String, c: Color, trim: Color, eye: Color, skull: bool) -> Mesh:
	var m := mk()
	if skull and k == "visor":
		return null                                       # techwars_robot.gd has the skull
	m.paint(JOINT, 1.0).tube(Vector3(0, -0.24, 0.02), 0.16, 0.16, 0.2, 1, 8)
	match k:
		"owl":
			m.paint(c.lightened(0.04), 0.0, 0.5).plate(Vector3(0, 0.08, 0.06), Vector3(0.80, 0.52, 0.56), 0.12, Vector2(0.8, 0.8))
			for s in [-1, 1]:
				m.paint(JOINT, 1.0).tube(Vector3(s * 0.21, 0.08, -0.26), 0.20, 0.20, 0.20, 2, 14)
				m.paint(trim, 1.0).tube(Vector3(s * 0.21, 0.08, -0.36), 0.21, 0.19, 0.04, 2, 14, false)
				m.paint(eye, 2.0).tube(Vector3(s * 0.21, 0.08, -0.35), 0.15, 0.15, 0.03, 2, 14)
				m.paint(c.darkened(0.15), 0.0, 0.7).plate(Vector3(s * 0.34, 0.44, 0.06), Vector3(0.12, 0.34, 0.20), 0.03, Vector2(0.3, 0.6), Vector2(s * 0.08, 0.04))
		"horn":
			m.paint(c.darkened(0.08), 0.0, 0.7).plate(Vector3(0, 0.02, -0.02), Vector3(0.66, 0.50, 0.80), 0.10, Vector2(0.74, 0.74))
			for s in [-1, 1]:
				m.paint(eye, 2.0).box(Vector3(s * 0.15, 0.04, -0.41), Vector3(0.18, 0.07, 0.04))
				var p := Vector3(s * 0.36, 0.18, 0.02)
				for i in 5:                                  # a ram's horns, plate by plate
					var a := 0.2 + i * 0.52
					m.at = Transform3D(Basis.from_euler(Vector3(-a, 0, -s * 0.35)), p)
					m.paint(Color("c8b48c"), 0.0, 1.0).plate(Vector3(0, 0.10, 0), Vector3(0.22 - i * 0.034, 0.24, 0.22 - i * 0.034), 0.03, Vector2(0.86, 0.86))
					p = m.at * Vector3(s * 0.03, 0.20, 0)
				m.at = Transform3D.IDENTITY
			m.paint(DARK, 1.0).plate(Vector3(0, -0.20, -0.36), Vector3(0.40, 0.16, 0.22), 0.04)
		"hawk":
			m.paint(c.lightened(0.04), 0.0, 0.5).plate(Vector3(0, 0.02, -0.08), Vector3(0.44, 0.42, 0.92), 0.09, Vector2(0.62, 0.66), Vector2(0, 0.10))
			m.paint(trim, 1.0).plate(Vector3(0, 0.36, 0.16), Vector3(0.06, 0.42, 0.60), 0.02, Vector2(1.0, 0.4), Vector2(0, 0.2))
			m.paint(JOINT, 1.0).tube(Vector3(0.17, 0.10, -0.52), 0.15, 0.13, 0.36, 2, 12)
			m.paint(AMBER if eye.b > 0.6 else eye, 2.0).tube(Vector3(0.17, 0.10, -0.71), 0.10, 0.10, 0.03, 2, 12)
			m.paint(eye, 2.0).box(Vector3(-0.11, 0.05, -0.55), Vector3(0.14, 0.05, 0.04))
		_:
			m.paint(c.lightened(0.08), 0.0, 0.4).plate(Vector3(0, 0.05, 0.04), Vector3(0.60, 0.50, 0.66), 0.10, Vector2(0.76, 0.76))
			m.paint(eye, 2.0).plate(Vector3(0, 0.06, -0.28), Vector3(0.50, 0.15, 0.10), 0.03)
			m.paint(trim, 1.0).plate(Vector3(0, -0.14, -0.26), Vector3(0.36, 0.18, 0.18), 0.04)
			m.paint(c.darkened(0.2), 0.0, 0.8).plate(Vector3(0, 0.21, -0.22), Vector3(0.54, 0.09, 0.26), 0.03)      # a brow
			for s in [-1, 1]:
				m.paint(trim, 1.0).plate(Vector3(s * 0.34, 0.12, 0.10), Vector3(0.10, 0.30, 0.34), 0.03)
			m.paint(DARK, 1.0).tube(Vector3(0.34, 0.52, 0.16), 0.025, 0.012, 0.62, 1, 5)
			m.paint(Color("ff4030"), 2.0).box(Vector3(0.34, 0.84, 0.16), Vector3(0.04, 0.04, 0.04))
	return m.mesh()

## Shoulder and upper arm; the weapon itself (Robot.arm_mesh) hangs below it on its own joint.
static func _shoulder(torso: String, s: int, c: Color, trim: Color) -> Mesh:
	var m := mk()
	var big := 1.2 if torso == "bunker" else (0.82 if torso == "cage" else 1.0)
	m.paint(c, 0.0, 0.7).plate(Vector3(s * 0.12, 0.08, 0), Vector3(0.70, 0.62, 0.86) * big, 0.12, Vector2(0.82, 0.82))
	m.paint(c.darkened(0.2), 0.0, 0.8).plate(Vector3(s * 0.14, 0.42 * big, 0), Vector3(0.52, 0.14, 0.62) * big, 0.05)
	m.paint(trim, 0.0, 0.8).plate(Vector3(s * (0.12 + 0.37 * big), 0.06, 0), Vector3(0.07, 0.40, 0.56) * big, 0.02)
	m.paint(trim, 3.0).box(Vector3(s * 0.12, -0.24 * big, -0.02), Vector3(0.60, 0.07, 0.80) * big)
	m.paint(JOINT, 1.0).tube(Vector3(s * 0.08, -0.44, 0.0), 0.17, 0.15, 0.6, 1, 10)
	m.paint(Color("8d9296"), 1.0).tube(Vector3(s * 0.08, -0.46, 0.22), 0.05, 0.05, 0.62, 1, 6)
	m.paint(trim, 1.0).tube(Vector3(s * 0.08, -0.74, 0.0), 0.23, 0.23, 0.36, 0, 10)
	return m.mesh()

static func _legs(o: Dictionary, k: String, c: Color, trim: Color, eye: Color) -> void:
	var m := mk()
	var w := {"pillar": 1.36, "runner": 0.80}.get(k, 1.0) as float
	m.paint(c.darkened(0.25), 0.0, 0.7).plate(Vector3.ZERO, Vector3(1.0 * w, 0.46, 0.72), 0.09, Vector2(1.12, 1.0))
	m.paint(JOINT, 1.0).tube(Vector3(0, 0.32, 0), 0.30, 0.26, 0.5, 1, 10)
	m.paint(trim, 1.0).plate(Vector3(0, -0.22, -0.32), Vector3(0.42, 0.42, 0.20), 0.05, Vector2(1.3, 1.0))
	if k == "hover":
		m.paint(c, 0.0, 0.6).plate(Vector3(0, -0.40, 0), Vector3(2.30, 0.46, 2.50), 0.18, Vector2(0.60, 0.56))
		m.paint(DARK, 1.0).plate(Vector3(0, -0.74, 0), Vector3(2.50, 0.26, 2.70), 0.10, Vector2(0.94, 0.94))
		m.paint(trim, 3.0).box(Vector3(0, -0.56, -1.06), Vector3(1.50, 0.10, 0.36))
		for s in 4:
			var p := Vector3((s % 2) * 2 - 1, 0, (s / 2) * 2 - 1) * 0.84
			m.paint(GUN, 1.0).tube(p + Vector3(0, -0.76, 0), 0.40, 0.36, 0.42, 1, 14)
			m.paint(eye, 2.0).tube(p + Vector3(0, -0.98, 0), 0.33, 0.33, 0.03, 1, 14)
		o.hips = m.mesh()
		return
	if k == "quad":
		m.paint(c.darkened(0.1), 0.0, 0.7).plate(Vector3(0, -0.08, 0), Vector3(1.40, 0.44, 1.60), 0.14, Vector2(0.72, 0.72))
		m.paint(AMBER, 2.0).box(Vector3(0, -0.04, -0.80), Vector3(0.36, 0.06, 0.04))
		o.hips = m.mesh()
		m = mk()
		m.paint(JOINT, 1.0).tube(Vector3.ZERO, 0.23, 0.23, 0.40, 2, 10)
		m.paint(c, 0.0, 0.8).plate(Vector3(0.48, 0.04, 0), Vector3(1.0, 0.34, 0.42), 0.08)
		m.paint(Color("8d9296"), 1.0).tube(Vector3(0.50, -0.20, 0), 0.05, 0.05, 0.8, 0, 6)
		o.thigh = m.mesh()
		m = mk()
		m.paint(JOINT, 1.0).tube(Vector3.ZERO, 0.20, 0.20, 0.44, 2, 10)
		m.paint(c.darkened(0.1), 0.0, 0.9).plate(Vector3(0.02, -0.66, 0), Vector3(0.24, 1.40, 0.32), 0.05, Vector2(1.7, 1.5))
		m.paint(trim, 1.0).plate(Vector3(0.0, -1.42, 0), Vector3(0.50, 0.16, 0.56), 0.05, Vector2(0.6, 0.6))
		o.shin = m.mesh()
		return
	o.hips = m.mesh()
	m = mk()
	m.paint(JOINT, 1.0).tube(Vector3.ZERO, 0.22 * w, 0.22 * w, 0.46, 0, 10)
	m.paint(c, 0.0, 0.7).plate(Vector3(0, -0.42, -0.02), Vector3(0.46 * w, 0.76, 0.56 * w), 0.09, Vector2(1.15, 1.1))
	m.paint(Color("8d9296"), 1.0).tube(Vector3(0, -0.46, 0.32 * w), 0.045, 0.045, 0.6, 1, 6)
	m.paint(trim, 1.0).tube(Vector3(0, -0.90, 0), 0.20 * w, 0.20 * w, 0.50 * w, 0, 10)
	o.thigh = m.mesh()
	m = mk()
	m.paint(c.darkened(0.06), 0.0, 0.85).plate(Vector3(0, -0.40, 0.03), Vector3(0.58 * w, 0.80, 0.62 * w), 0.10, Vector2(0.80, 0.80))
	m.paint(c.lightened(0.05), 0.0, 0.9).plate(Vector3(0, -0.02, -0.28 * w), Vector3(0.42 * w, 0.40, 0.16), 0.05, Vector2(0.8, 0.8))
	m.paint(JOINT, 1.0).tube(Vector3(0, -0.36, 0.38 * w), 0.07, 0.07, 0.66, 1, 6)
	if k == "runner":
		m.paint(eye, 2.0).box(Vector3(0, -0.42, -0.27), Vector3(0.05, 0.40, 0.03))
	elif k == "pillar":
		m.paint(trim, 3.0).box(Vector3(0, -0.66, 0.02), Vector3(0.84, 0.12, 0.90))
	o.shin = m.mesh()
	m = mk()
	if k == "runner":                                    # a long foot on two toes
		m.paint(trim, 1.0).plate(Vector3(0, -0.10, -0.10), Vector3(0.22, 0.56, 0.26), 0.05, Vector2(1.0, 1.0), Vector2(0, 0.16))
		for s in [-1, 1]:
			m.paint(c.darkened(0.2), 0.0, 1.0).plate(Vector3(s * 0.13, -0.34, -0.34), Vector3(0.16, 0.14, 0.62), 0.04, Vector2(0.8, 0.5))
		m.paint(DARK, 1.0).plate(Vector3(0, -0.34, 0.12), Vector3(0.14, 0.12, 0.34), 0.03)
	else:
		m.paint(trim, 1.0).plate(Vector3(0, -0.02, -0.12), Vector3(0.62 * w, 0.24, 1.02), 0.07, Vector2(0.75, 0.62), Vector2(0, 0.12))
		m.paint(c.darkened(0.2), 0.0, 1.0).plate(Vector3(0, 0.06, -0.48), Vector3(0.50 * w, 0.18, 0.30), 0.05, Vector2(0.8, 0.5))
	o.foot = m.mesh()

# ================================================================ the machines of pack 4

## A ball of plates with one eye; it rolls, the eye does not.
static func ball(c: Color, eye: Color) -> Dictionary:
	var o := {}
	var m := mk()
	m.paint(DARK, 1.0).tube(Vector3.ZERO, 0.86, 0.86, 0.56, 0, 16)
	for i in 8:                                          # treads all round
		var a := i * TAU / 8.0
		m.at = Transform3D(Basis(Vector3.RIGHT, a), Vector3.ZERO)
		m.paint(c, 0.0, 0.9).plate(Vector3(0, 0.86, 0), Vector3(1.10, 0.22, 0.50), 0.06, Vector2(0.9, 0.7))
		m.paint(c.darkened(0.25), 0.0, 1.0).plate(Vector3(0, 1.00, 0), Vector3(0.26, 0.20, 0.20), 0.04, Vector2(0.4, 0.4))
		for s in [-1, 1]:
			m.paint(c.lightened(0.05), 0.0, 0.8).plate(Vector3(s * 0.66, 0.52, 0), Vector3(0.30, 0.60, 0.42), 0.05, Vector2(0.8, 0.7))
	m.at = Transform3D.IDENTITY
	for s in [-1, 1]:
		m.paint(AMBER, 2.0).tube(Vector3(s * 0.84, 0, 0), 0.20, 0.20, 0.04, 0, 10)
	o.torso = m.mesh()
	m = mk()
	m.paint(JOINT, 1.0).tube(Vector3(0, 0, 0.06), 0.34, 0.30, 0.34, 2, 12)
	m.paint(eye, 2.0).tube(Vector3(0, 0, -0.13), 0.20, 0.16, 0.06, 2, 12)
	for i in 3:
		m.at = Transform3D(Basis(Vector3.BACK, i * TAU / 3.0), Vector3.ZERO)
		m.paint(Color("e0a020"), 3.0).box(Vector3(0, 0.34, 0.02), Vector3(0.20, 0.10, 0.20))
	m.at = Transform3D.IDENTITY
	o.head = m.mesh()
	return o

static func tank(c: Color, eye: Color) -> Dictionary:
	var o := {}
	var m := mk()
	m.paint(c, 0.0, 0.8).plate(Vector3(0, 1.10, 0.10), Vector3(2.50, 0.70, 3.70), 0.16, Vector2(0.86, 0.84))
	m.paint(c.lightened(0.06), 0.0, 0.9).plate(Vector3(0, 0.94, -1.80), Vector3(2.60, 0.95, 0.34), 0.12, Vector2(0.90, 0.6), Vector2(0, 0.22))      # the shield in front
	m.paint(Color("d99a12"), 3.0).box(Vector3(0, 0.60, -2.00), Vector3(2.10, 0.20, 0.08))
	for s in [-1, 1]:
		for i in 3:
			m.paint(DARK, 1.0).plate(Vector3(s * 0.75, 0.98, -2.06), Vector3(0.24, 0.24, 0.24), 0.04, Vector2(0.4, 0.4))
		m.paint(eye, 2.0).box(Vector3(s * 0.98, 1.22, -1.86), Vector3(0.24, 0.10, 0.06))
		m.paint(GUN, 1.0).tube(Vector3(s * 0.95, 1.62, 1.35), 0.15, 0.12, 0.5, 1, 8)
	o.torso = m.mesh()
	m = mk()
	m.paint(c, 0.0, 0.7).plate(Vector3(0, 0.12, 0.05), Vector3(1.66, 0.62, 1.80), 0.16, Vector2(0.74, 0.70))
	m.paint(JOINT, 1.0).tube(Vector3(0, -0.24, 0.05), 0.72, 0.72, 0.2, 1, 14)
	m.paint(eye, 2.0).box(Vector3(0.36, 0.22, -0.72), Vector3(0.36, 0.10, 0.06))
	m.paint(DARK, 1.0).tube(Vector3(-0.30, 0.54, 0.30), 0.26, 0.24, 0.16, 1, 10)
	m.paint(GUN, 1.0).tube(Vector3(0.55, 0.9, 0.6), 0.02, 0.01, 1.1, 1, 5)
	o.head = m.mesh()
	m = mk()                                             # the gun
	m.paint(DARK, 1.0).plate(Vector3(0, 0, 0.60), Vector3(0.52, 0.42, 0.40), 0.08)
	m.paint(GUN, 1.0).tube(Vector3(0, 0, -0.30), 0.16, 0.13, 1.8, 2, 10)
	m.paint(DARK, 1.0).tube(Vector3(0, 0, -1.22), 0.21, 0.21, 0.30, 2, 10)
	o.arm = m.mesh()
	m = mk()                                             # a track
	m.paint(JOINT, 1.0).plate(Vector3(0, 0.0, 0), Vector3(0.56, 0.86, 3.70), 0.26)
	for i in 11:
		m.paint(DARK, 1.0).box(Vector3(0, 0.44, (i - 5) * 0.32), Vector3(0.62, 0.07, 0.18))
		m.box(Vector3(0, -0.44, (i - 5) * 0.32), Vector3(0.62, 0.07, 0.18))
	for i in 5:
		m.paint(c.darkened(0.25), 0.0, 1.0).tube(Vector3(0, -0.08, (i - 2) * 0.66), 0.30, 0.30, 0.66, 0, 10)
	m.paint(c.darkened(0.08), 0.0, 0.9).plate(Vector3(0, 0.52, 0), Vector3(0.74, 0.10, 3.50), 0.03)
	o.track = m.mesh()
	return o

## A broad-winged bomber with two fans in its wings.
static func flyer(c: Color, eye: Color) -> Dictionary:
	var o := {}
	var m := mk()
	m.paint(c, 0.0, 0.6).plate(Vector3(0, 0.02, 0.15), Vector3(1.00, 0.62, 2.70), 0.18, Vector2(0.70, 0.78))
	m.paint(DARK, 1.0).plate(Vector3(0, -0.40, 0.20), Vector3(0.62, 0.30, 1.50), 0.06)
	for i in 3:                                          # what it lets fall
		m.paint(Color("b03a1c"), 1.0).tube(Vector3(0, -0.60, -0.25 + i * 0.45), 0.13, 0.05, 0.34, 2, 8)
	for s in [-1, 1]:
		m.at = Transform3D(Basis.from_euler(Vector3(0, s * 0.22, s * 0.05)), Vector3(s * 0.4, 0.06, 0.25))
		m.paint(c.darkened(0.08), 0.0, 0.7).plate(Vector3(s * 0.55, 0, 0), Vector3(1.0, 0.16, 1.20), 0.05, Vector2(0.96, 0.9))
		m.at = Transform3D.IDENTITY
		m.paint(c.darkened(0.2), 0.0, 0.8).plate(Vector3(s * 0.42, 0.46, 1.36), Vector3(0.08, 0.74, 0.56), 0.02, Vector2(1.0, 0.6), Vector2(s * 0.16, 0.16))
		m.paint(AMBER, 2.0).tube(Vector3(s * 0.26, 0.0, 1.52), 0.15, 0.15, 0.06, 2, 10)
	o.torso = m.mesh()
	for s in [1, -1]:
		m = mk()
		m.paint(c.darkened(0.12), 0.0, 0.8).tube(Vector3.ZERO, 0.74, 0.66, 0.30, 1, 16, false)
		m.paint(DARK, 1.0).tube(Vector3.ZERO, 0.14, 0.14, 0.34, 1, 8)
		m.paint(c.darkened(0.12), 0.0, 0.8).plate(Vector3(s * 0.98, 0.0, 0.16), Vector3(0.70, 0.12, 0.90), 0.04, Vector2(0.9, 0.6), Vector2(0, 0.2))
		m.paint(Color("ff4030") if s > 0 else Color("50ff90"), 2.0).box(Vector3(s * 1.32, 0.0, 0.2), Vector3(0.06, 0.06, 0.24))
		o["wing_r" if s > 0 else "wing_l"] = m.mesh()
	m = mk()
	for a in 3:
		m.at = Transform3D(Basis(Vector3.UP, a * TAU / 6.0), Vector3.ZERO)
		m.paint(Color("55585c"), 1.0).box(Vector3.ZERO, Vector3(1.26, 0.02, 0.13))
	m.at = Transform3D.IDENTITY
	o.rotor = m.mesh()
	m = mk()                                             # a beak
	m.paint(c.lightened(0.05), 0.0, 0.6).plate(Vector3(0, 0.0, 0.0), Vector3(0.58, 0.42, 0.62), 0.10, Vector2(0.7, 0.8))
	m.paint(Color("c8b48c"), 0.0, 0.9).plate(Vector3(0, -0.10, -0.44), Vector3(0.26, 0.20, 0.46), 0.05, Vector2(0.6, 0.5), Vector2(0, 0.08))
	for s in [-1, 1]:
		m.paint(eye, 2.0).box(Vector3(s * 0.20, 0.06, -0.30), Vector3(0.12, 0.09, 0.06))
	o.head = m.mesh()
	return o

## A walker with two short legs that carries a device: a jammer's dish or an umbrella.
static func mast(k: String, c: Color, eye: Color) -> Dictionary:
	var o := {}
	var m := mk()
	m.paint(c, 0.0, 0.7).plate(Vector3(0, 0.0, 0.05), Vector3(1.40, 0.90, 1.50), 0.18, Vector2(0.74, 0.76))
	m.paint(DARK, 1.0).tube(Vector3(0, 0.95, 0), 0.20, 0.14, 1.40, 1, 10)
	m.paint(eye, 2.0).box(Vector3(0, 0.12, -0.70), Vector3(0.50, 0.10, 0.06))
	for s in [-1, 1]:
		m.paint(GUN, 1.0).tube(Vector3(s * 0.46, -0.10, -0.86), 0.07, 0.06, 0.6, 2, 8)
		for i in 3:
			m.paint(c.lightened(0.1), 1.0).tube(Vector3(0, 0.60 + i * 0.34, 0), 0.30 - i * 0.04, 0.30 - i * 0.04, 0.07, 1, 12)
	o.torso = m.mesh()
	m = mk()
	if k == "umbrella":
		for i in 8:
			m.at = Transform3D(Basis(Vector3.UP, i * TAU / 8.0), Vector3.ZERO)
			m.paint(c.lightened(0.08 if i % 2 else 0.0), 0.0, 0.7).quad(Vector3(0, 0.55, 0), Vector3(-0.60, 0.10, -1.45), Vector3(0.60, 0.10, -1.45), Vector3(0, 0.55, 0), m.col)
			m.quad(Vector3(0, 0.52, 0), Vector3(0.60, 0.07, -1.45), Vector3(-0.60, 0.07, -1.45), Vector3(0, 0.52, 0), m.col)
			m.paint(DARK, 1.0).box(Vector3(0, 0.28, -0.74), Vector3(0.06, 0.06, 1.40))
		m.at = Transform3D.IDENTITY
		m.paint(Color("63e8ff") if eye.g < 0.9 else eye, 2.0).tube(Vector3(0, 0.62, 0), 0.24, 0.10, 0.34, 1, 12)
	elif k == "coil":                                    # rings of copper under a ball that hums
		for i in 5:
			m.paint(Color("c87a3a"), 1.0).tube(Vector3(0, -0.62 + i * 0.25, 0), 0.50 - i * 0.055, 0.50 - i * 0.055, 0.13, 1, 16)
		m.paint(JOINT, 1.0).tube(Vector3(0, -0.05, 0), 0.20, 0.16, 1.5, 1, 10)
		var hot := Color("58b8ff") if eye.g < 0.9 else eye
		for i in 4:                                      # a round cap
			m.paint(hot, 2.0).tube(Vector3(0, 0.72 + i * 0.13, 0), [0.30, 0.46, 0.46, 0.30][i], [0.46, 0.50, 0.30, 0.06][i], 0.13, 1, 14)
		for i in 3:
			m.at = Transform3D(Basis(Vector3.UP, i * TAU / 3.0), Vector3(0, 0.30, 0))
			m.paint(GUN, 1.0).plate(Vector3(0, 0.10, -0.66), Vector3(0.07, 0.80, 0.07), 0.02, Vector2(0.6, 0.6), Vector2(0, 0.10))
			m.paint(hot, 2.0).box(Vector3(0, 0.54, -0.56), Vector3(0.10, 0.10, 0.10))
		m.at = Transform3D.IDENTITY
	else:
		m.paint(DARK, 1.0).tube(Vector3(0, 0.0, 0), 0.24, 0.24, 0.34, 1, 10)
		for s in [-1, 1]:                                # two dishes, back to back
			m.at = Transform3D(Basis.from_euler(Vector3(-0.25, 0 if s < 0 else PI, 0)), Vector3(0, 0.30, 0))
			m.paint(c.lightened(0.12), 0.0, 0.5).tube(Vector3(0, 0, -0.42), 0.30, 0.95, 0.34, 2, 16, false)
			m.paint(c.darkened(0.2), 1.0).tube(Vector3(0, 0, -0.30), 0.32, 0.32, 0.06, 2, 12)
			m.paint(GUN, 1.0).tube(Vector3(0, 0, -0.80), 0.03, 0.03, 0.8, 2, 6)
			m.paint(Color("c88aff") if eye.g < 0.9 else eye, 2.0).tube(Vector3(0, 0, -1.18), 0.10, 0.07, 0.12, 2, 8)
		m.at = Transform3D.IDENTITY
	o.head = m.mesh()
	m = mk()                                             # a leg like a frog's, all in one
	m.paint(JOINT, 1.0).tube(Vector3.ZERO, 0.24, 0.24, 0.40, 0, 10)
	m.at = Transform3D(Basis(Vector3.RIGHT, 0.7), Vector3.ZERO)
	m.paint(c.darkened(0.08), 0.0, 0.8).plate(Vector3(0, -0.38, 0), Vector3(0.36, 0.90, 0.40), 0.07)
	m.at = Transform3D(Basis(Vector3.RIGHT, -0.62), Vector3(0, -0.62, -0.52))
	m.paint(c.darkened(0.15), 0.0, 0.9).plate(Vector3(0, -0.28, 0), Vector3(0.28, 0.80, 0.32), 0.06, Vector2(1.2, 1.2))
	m.at = Transform3D.IDENTITY
	m.paint(DARK, 1.0).plate(Vector3(0, -1.10, -0.30), Vector3(0.62, 0.18, 1.0), 0.06, Vector2(0.7, 0.7))
	o.leg = m.mesh()
	return o

# ---------------------------------------------------------------- pack 6

## A tick the size of a dog: a round shell, six legs in two sets that swing against each other.
static func mite(c: Color, eye: Color) -> Dictionary:
	var o := {}
	var m := mk()
	m.paint(c, 0.0, 0.7).plate(Vector3(0, 0.16, 0.14), Vector3(0.94, 0.46, 1.10), 0.18, Vector2(0.60, 0.62))
	m.paint(c.darkened(0.35), 0.0, 0.9).plate(Vector3(0, -0.12, 0.10), Vector3(0.74, 0.20, 0.96), 0.06)
	m.paint(DARK, 1.0).box(Vector3(0, 0.40, 0.16), Vector3(0.05, 0.03, 0.70))
	m.paint(c.darkened(0.15), 0.0, 0.6).plate(Vector3(0, 0.02, -0.56), Vector3(0.46, 0.30, 0.34), 0.08, Vector2(0.7, 0.8))
	for s in [-1, 1]:
		m.paint(eye, 2.0).box(Vector3(s * 0.13, 0.06, -0.74), Vector3(0.10, 0.08, 0.04))
		m.paint(Color("a8b0b4"), 1.0).plate(Vector3(s * 0.15, -0.12, -0.84), Vector3(0.06, 0.07, 0.36), 0.015, Vector2(0.7, 1.0))
	o.torso = m.mesh()
	for q in 2:
		m = mk()
		for i in 3:
			var s := 1.0 if (i + q) % 2 == 0 else -1.0
			m.at = Transform3D(Basis(Vector3.UP, (0.0 if s > 0 else PI) - (i - 1) * 0.62 * s), Vector3(0, 0, (i - 1) * 0.30 + 0.08))
			m.paint(c.darkened(0.25), 0.0, 0.9).plate(Vector3(0.62, 0.16, 0), Vector3(0.52, 0.10, 0.12), 0.03)
			m.at = m.at * Transform3D(Basis(Vector3.BACK, 0.30), Vector3(0.90, 0.14, 0))
			m.paint(DARK, 1.0).plate(Vector3(0, -0.36, 0), Vector3(0.07, 0.80, 0.08), 0.02, Vector2(2.0, 1.6))
		m.at = Transform3D.IDENTITY
		o["feet" if q == 0 else "feet2"] = m.mesh()
	return o

## A grasshopper: a long body, two great legs folded over its back.
static func hopper(c: Color, eye: Color) -> Dictionary:
	var o := {}
	var m := mk()
	m.paint(c, 0.0, 0.6).plate(Vector3(0, 0.05, -0.30), Vector3(1.00, 0.76, 1.30), 0.18, Vector2(0.72, 0.76))
	m.paint(c.darkened(0.14), 0.0, 0.7).plate(Vector3(0, 0.0, 0.70), Vector3(0.78, 0.58, 1.20), 0.14, Vector2(0.72, 0.8))
	m.paint(c.darkened(0.25), 0.0, 0.8).plate(Vector3(0, 0.02, 1.48), Vector3(0.48, 0.38, 0.66), 0.10, Vector2(0.6, 0.6))
	for s in [-1, 1]:                                    # wing cases, front legs
		m.at = Transform3D(Basis.from_euler(Vector3(0.10, s * 0.07, s * 0.35)), Vector3(s * 0.28, 0.44, 0.52))
		m.paint(c.lightened(0.10), 0.0, 0.5).plate(Vector3.ZERO, Vector3(0.44, 0.07, 1.70), 0.03, Vector2(0.9, 1.0))
		m.at = Transform3D(Basis.from_euler(Vector3(0.35, 0, s * 0.38)), Vector3(s * 0.46, -0.20, -0.72))
		m.paint(DARK, 1.0).plate(Vector3(0, -0.36, 0), Vector3(0.16, 0.80, 0.20), 0.04)
		m.at = Transform3D(Basis.from_euler(Vector3(-0.25, 0, -s * 0.10)), Vector3(s * 0.72, -0.84, -0.92))
		m.paint(c.darkened(0.3), 0.0, 0.9).plate(Vector3(0, -0.32, 0), Vector3(0.09, 0.74, 0.12), 0.02, Vector2(1.8, 1.6))
		m.at = Transform3D.IDENTITY
		m.paint(AMBER, 2.0).box(Vector3(s * 0.36, 0.02, 1.02), Vector3(0.08, 0.10, 0.40))
		m.paint(JOINT, 1.0).tube(Vector3(s * 0.56, 0.0, 0.50), 0.24, 0.24, 0.26, 0, 12)
	o.torso = m.mesh()
	m = mk()
	m.paint(c.darkened(0.10), 0.0, 0.5).plate(Vector3(0, -0.02, 0.0), Vector3(0.60, 0.66, 0.50), 0.12, Vector2(0.86, 0.7), Vector2(0, -0.08))
	for s in [-1, 1]:
		m.paint(eye, 2.0).plate(Vector3(s * 0.27, 0.16, -0.16), Vector3(0.16, 0.26, 0.24), 0.06)
		m.paint(DARK, 1.0).plate(Vector3(s * 0.12, -0.38, -0.14), Vector3(0.09, 0.26, 0.12), 0.02, Vector2(1.5, 1.2))
		m.at = Transform3D(Basis.from_euler(Vector3(-0.9, 0, -s * 0.30)), Vector3(s * 0.15, 0.30, -0.12))
		m.paint(DARK, 1.0).tube(Vector3(0, 0.50, 0), 0.02, 0.008, 1.0, 1, 5)
		m.at = Transform3D.IDENTITY
	o.head = m.mesh()
	m = mk()                                             # thigh: from the hip up and back
	m.paint(JOINT, 1.0).tube(Vector3.ZERO, 0.20, 0.20, 0.30, 0, 10)
	m.at = Transform3D(Basis(Vector3.RIGHT, 0.58), Vector3.ZERO)
	m.paint(c.lightened(0.04), 0.0, 0.6).plate(Vector3(0, 0.68, 0), Vector3(0.30, 1.36, 0.50), 0.09, Vector2(0.8, 0.45))
	m.paint(Color("d99a12"), 3.0).box(Vector3(0, 0.36, 0), Vector3(0.32, 0.16, 0.46))
	m.paint(Color("8d9296"), 1.0).tube(Vector3(0, 0.62, 0.30), 0.045, 0.045, 0.9, 1, 6)
	m.at = Transform3D.IDENTITY
	o.thigh = m.mesh()
	m = mk()                                             # shin: from the knee down to the ground, a little forward
	m.paint(JOINT, 1.0).tube(Vector3.ZERO, 0.17, 0.17, 0.32, 0, 10)
	m.at = Transform3D(Basis(Vector3.RIGHT, 0.16), Vector3.ZERO)
	m.paint(c.darkened(0.15), 0.0, 0.8).plate(Vector3(0, -1.32, 0), Vector3(0.15, 2.60, 0.20), 0.04, Vector2(1.5, 1.6))
	for i in 5:
		m.paint(DARK, 1.0).plate(Vector3(0, -0.60 - i * 0.34, 0.14), Vector3(0.06, 0.08, 0.20), 0.02, Vector2(1.0, 0.4))
	m.at = Transform3D.IDENTITY
	m.paint(DARK, 1.0).plate(Vector3(0, -2.66, -0.58), Vector3(0.34, 0.16, 0.74), 0.05, Vector2(0.7, 0.7))
	o.shin = m.mesh()
	return o

## A worm of steel rings with four jaws and a drill in its throat. mound = the street it lifts on its way.
static func worm(c: Color, eye: Color) -> Dictionary:
	var o := {}
	var m := mk()
	m.paint(JOINT, 1.0).tube(Vector3(0, 0.42, 0), 0.66, 0.62, 0.90, 1, 14)
	m.paint(c, 0.0, 0.8).tube(Vector3(0, 0.36, 0), 0.94, 0.80, 0.50, 1, 14)
	m.paint(c.lightened(0.08), 0.0, 0.6).tube(Vector3(0, 0.66, 0), 0.80, 0.72, 0.10, 1, 14)
	for i in 7:
		m.at = Transform3D(Basis(Vector3.UP, i * TAU / 7.0), Vector3(0, 0.40, 0))
		m.paint(DARK, 1.0).plate(Vector3(0, 0, -0.95), Vector3(0.24, 0.34, 0.24), 0.05, Vector2(0.5, 0.3), Vector2(0, 0.06))
	m.at = Transform3D.IDENTITY
	o.ring = m.mesh()
	m = mk()                                             # it looks along +y, the head joint turns that forward
	m.paint(c.darkened(0.1), 0.0, 0.7).tube(Vector3(0, 0.20, 0), 0.78, 0.84, 0.60, 1, 14)
	m.paint(JOINT, 1.0).tube(Vector3(0, 0.52, 0), 0.70, 0.70, 0.06, 1, 14)
	m.paint(Color("ff7a1c") if eye.g < 0.9 else eye, 2.0).tube(Vector3(0, 0.56, 0), 0.50, 0.40, 0.06, 1, 14)
	m.paint(Color("8d9296"), 1.0).tube(Vector3(0, 0.74, 0), 0.26, 0.03, 0.46, 1, 8)
	for i in 6:
		m.at = Transform3D(Basis(Vector3.UP, i * TAU / 6.0), Vector3.ZERO)
		m.paint(eye, 2.0).box(Vector3(0, 0.28, -0.83), Vector3(0.20, 0.09, 0.06))
	m.at = Transform3D.IDENTITY
	o.head = m.mesh()
	m = mk()                                             # a jaw, hinged at the rim
	m.at = Transform3D(Basis.IDENTITY, Vector3(0, 0.46, -0.66))
	m.paint(c.lightened(0.05), 0.0, 0.7).plate(Vector3(0, 0.40, 0), Vector3(0.74, 0.86, 0.22), 0.07, Vector2(0.36, 0.8), Vector2(0, 0.20))
	for s in [-1, 0, 1]:
		m.paint(Color("c8ccc8"), 1.0).plate(Vector3(s * 0.16, 0.56 - absf(s) * 0.22, 0.24), Vector3(0.08, 0.10, 0.24), 0.02, Vector2(0.6, 0.6))
	m.at = Transform3D.IDENTITY
	o.jaw = m.mesh()
	m = mk()
	var dice := RandomNumberGenerator.new()
	dice.seed = 9
	for i in 9:
		var a := i * TAU / 9.0
		var far := 0.0 if i == 0 else dice.randf_range(0.7, 1.35)
		m.paint(Color("4e4034").lightened(dice.randf() * 0.12), 4.0, 1.0).rock(Vector3(cos(a) * far, 0.0, sin(a) * far), Vector3(0.75, 0.62 - far * 0.22, 0.75), dice)
	o.mound = m.mesh()
	return o

## A burnt-out car that is none: four legs under the floor, eyes under the hood.
static func wreck(c: Color, eye: Color) -> Dictionary:
	var o := {}
	var m := mk()
	var glass := Color("12181c")
	m.paint(c, 0.0, 1.0).plate(Vector3(0, 0.72, 0.45), Vector3(1.92, 0.60, 3.40), 0.14, Vector2(0.94, 0.985))
	m.paint(c.darkened(0.25), 0.0, 0.8).plate(Vector3(0, 0.42, 0), Vector3(1.96, 0.24, 4.30), 0.05)
	m.paint(JOINT, 1.0).box(Vector3(0, 0.66, -1.50), Vector3(1.60, 0.34, 1.10))
	m.paint(glass, 1.0).plate(Vector3(0, 1.27, 0.35), Vector3(1.64, 0.56, 2.1), 0.08, Vector2(0.80, 0.72))
	m.paint(c, 0.0, 1.0).plate(Vector3(0, 1.57, 0.35), Vector3(1.32, 0.09, 1.50), 0.03)
	for s in [-1, 1]:
		m.paint(c.darkened(0.1), 0.0, 1.0).plate(Vector3(s * 0.86, 0.74, -1.52), Vector3(0.24, 0.52, 1.20), 0.06)
		m.paint(Color("7a1c14"), 1.0).box(Vector3(s * 0.70, 0.80, 2.17), Vector3(0.30, 0.15, 0.05))
		for z in [-1.34, 1.34]:
			m.paint(Color("0a0a0a"), 1.0).box(Vector3(s * 0.86, 0.58, z), Vector3(0.40, 0.34, 0.92))
			m.paint(Color("15130f"), 1.0).tube(Vector3(s * 0.88, 0.36, z), 0.36, 0.36, 0.26, 0, 10)
	for i in 4:                                          # teeth where the grille was
		m.paint(Color("a8a498"), 1.0).plate(Vector3((i - 1.5) * 0.36, 0.72, -2.08), Vector3(0.16, 0.34, 0.12), 0.02, Vector2(0.2, 0.6))
	o.torso = m.mesh()
	m = mk()                                             # the hood, hinged at the back
	m.paint(c.lightened(0.03), 0.0, 1.0).plate(Vector3(0, 0.02, -0.62), Vector3(1.74, 0.14, 1.32), 0.05, Vector2(0.95, 0.95))
	for i in 4:
		m.paint(Color("a8a498"), 1.0).plate(Vector3((i - 1.5) * 0.36 + 0.1, -0.13, -1.20), Vector3(0.14, 0.24, 0.10), 0.02, Vector2(1.0, 1.0))
	o.hood = m.mesh()
	m = mk()
	m.paint(DARK, 1.0).plate(Vector3(0, 0, 0.10), Vector3(0.80, 0.34, 0.50), 0.08)
	for i in 3:
		m.paint(eye, 2.0).tube(Vector3((i - 1) * 0.26, 0.03, -0.18), 0.11, 0.09, 0.08, 2, 10)
	o.head = m.mesh()
	m = mk()
	m.paint(JOINT, 1.0).tube(Vector3.ZERO, 0.19, 0.19, 0.30, 2, 8)
	m.paint(DARK.lightened(0.08), 1.0).plate(Vector3(0.46, 0, 0), Vector3(0.94, 0.26, 0.30), 0.06)
	o.thigh = m.mesh()
	m = mk()
	m.paint(DARK, 1.0).tube(Vector3.ZERO, 0.15, 0.15, 0.32, 2, 8)
	m.paint(c.darkened(0.35), 0.0, 1.0).plate(Vector3(0, -0.66, 0), Vector3(0.12, 1.44, 0.16), 0.03, Vector2(2.4, 2.0))
	o.shin = m.mesh()
	return o

## The truck you walk beside: six wheels, a load of seed crates, blue lights so that nobody takes it for a target.
static func hauler(c: Color) -> Dictionary:
	var o := {}
	var blue := Color("4ec8ff")
	var m := mk()
	m.paint(DARK, 1.0).plate(Vector3(0, 0.95, 0.2), Vector3(2.10, 0.36, 6.20), 0.08)
	m.paint(c, 0.0, 0.6).plate(Vector3(0, 2.05, -2.35), Vector3(2.40, 2.00, 1.80), 0.22, Vector2(0.90, 0.74), Vector2(0, 0.16))
	m.paint(Color("12181c"), 1.0).plate(Vector3(0, 2.45, -3.16), Vector3(1.90, 0.70, 0.20), 0.05, Vector2(0.94, 0.6), Vector2(0, 0.20))
	m.paint(Color("e8e4d8"), 3.0).box(Vector3(0, 1.20, -3.30), Vector3(2.30, 0.30, 0.16))
	m.paint(c.darkened(0.15), 0.0, 0.7).plate(Vector3(0, 1.30, 1.40), Vector3(2.50, 0.36, 4.40), 0.06)
	for i in 3:                                          # what it carries: glass boxes with green in them
		var z := 0.05 + i * 1.42
		m.paint(Color("e8ece8"), 0.0, 0.3).plate(Vector3(0, 1.72, z), Vector3(2.20, 0.40, 1.26), 0.06)
		m.paint(Color("3f8f4c"), 0.0, 0.0).plate(Vector3(0, 2.25, z), Vector3(1.80, 0.80, 0.96), 0.22, Vector2(0.8, 0.8))
		for s in [-1, 1]:
			m.paint(Color("e8ece8"), 1.0).box(Vector3(s * 1.04, 2.30, z - 0.58), Vector3(0.08, 0.90, 0.08))
			m.box(Vector3(s * 1.04, 2.30, z + 0.58), Vector3(0.08, 0.90, 0.08))
			m.box(Vector3(s * 1.04, 2.76, z), Vector3(0.08, 0.08, 1.20))
	for s in [-1, 1]:
		m.paint(blue, 2.0).box(Vector3(s * 1.26, 1.50, 1.4), Vector3(0.04, 0.10, 4.0))
		m.paint(Color("fff2d0"), 2.0).tube(Vector3(s * 0.82, 1.55, -3.30), 0.18, 0.18, 0.06, 2, 12)
		m.paint(blue, 2.0).tube(Vector3(s * 0.7, 3.16, -2.2), 0.14, 0.10, 0.20, 1, 10)
		m.paint(GUN, 1.0).tube(Vector3(s * 1.24, 2.6, -1.35), 0.10, 0.10, 2.2, 1, 8)
	o.torso = m.mesh()
	m = mk()
	m.paint(Color("141414"), 1.0).tube(Vector3.ZERO, 0.66, 0.66, 0.50, 0, 16)
	m.paint(c.darkened(0.1), 0.0, 0.8).tube(Vector3.ZERO, 0.34, 0.34, 0.54, 0, 8)
	o.wheel = m.mesh()
	return o

# ================================================================ small things

## The yellow crate you look for.
static func crate() -> Mesh:
	var m := mk()
	m.paint(Color("e8b020"), 0.0, 0.5).plate(Vector3(0, 0.55, 0), Vector3(1.50, 1.00, 1.10), 0.10)
	m.paint(DARK, 1.0).box(Vector3(0, 0.62, 0), Vector3(1.54, 0.08, 1.14))
	for s in [-1, 1]:
		m.paint(Color("e8b020"), 3.0).box(Vector3(s * 0.52, 0.55, 0), Vector3(0.22, 1.02, 1.14))
		m.paint(DARK, 1.0).box(Vector3(s * 0.78, 0.62, 0), Vector3(0.08, 0.16, 0.40))
	m.paint(Color("fff0a0"), 2.0).box(Vector3(0, 0.62, -0.57), Vector3(0.24, 0.24, 0.04))
	return m.mesh()

static func ammo() -> Mesh:
	var m := mk()
	m.paint(Color("55603a"), 0.0, 0.6).plate(Vector3.ZERO, Vector3(0.90, 0.60, 0.66), 0.07)
	m.paint(Color("ffc83a"), 2.0).box(Vector3(0, 0.02, 0), Vector3(0.94, 0.10, 0.70))
	for i in 4:
		m.paint(Color("c89a3a"), 1.0).tube(Vector3((i - 1.5) * 0.19, 0.42, 0), 0.07, 0.03, 0.30, 1, 7)
	return m.mesh()

## Your drones: k = scout, wasp, gunner, medic.
static func drone(k: String, c: Color) -> Mesh:
	var m := mk()
	var glow := {"scout": Color("63e8ff"), "wasp": Color("ff5a30"), "gunner": Color("ffc040"), "medic": Color("50ff90")}.get(k, Color("63e8ff")) as Color
	m.paint(c, 0.0, 0.4).plate(Vector3.ZERO, Vector3(0.40, 0.20, 0.62), 0.07, Vector2(0.7, 0.7))
	m.paint(glow, 2.0).tube(Vector3(0, 0, -0.33), 0.08, 0.06, 0.05, 2, 10)
	for i in 4:
		var p := Vector3((i % 2) * 2 - 1, 0.04, (i / 2) * 2 - 1) * Vector3(0.40, 1, 0.34)
		m.paint(DARK, 1.0).box(p * 0.6, Vector3(0.34, 0.03, 0.05))
		m.paint(DARK, 1.0).tube(p, 0.22, 0.20, 0.08, 1, 12, false)
		m.paint(Color("55585c"), 1.0).box(p, Vector3(0.38, 0.01, 0.05))
	if k == "wasp":
		for i in 3:
			m.paint(Color("f0b020") if i % 2 == 0 else DARK, 0.0, 0.4).tube(Vector3(0, -0.14, -0.12 + i * 0.15), 0.12, 0.12, 0.15, 2, 10)
		m.paint(Color("c03018"), 1.0).tube(Vector3(0, -0.14, -0.30), 0.10, 0.02, 0.22, 2, 8)
	elif k == "gunner":
		m.paint(GUN, 1.0).tube(Vector3(0, -0.16, -0.24), 0.04, 0.035, 0.7, 2, 8)
	elif k == "medic":
		m.paint(glow, 2.0).box(Vector3(0, 0.12, 0), Vector3(0.24, 0.03, 0.08))
		m.box(Vector3(0, 0.12, 0), Vector3(0.08, 0.03, 0.24))
	return m.mesh()
