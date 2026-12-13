extends Node3D
## Monsters no model pack has, built here from simple shapes (spheres, capsules, cones) and moved in code:
## the crab (Rock Crab and, larger and stone-backed, the Stone-Back Crab boss) and the Lernaean Hydra
## (a body in the water and five separate necks with heads that wind up, lunge, are cut to stumps and burnt off).
## world3d.gd makes them, places them and calls animate() / hydra_pose() every frame.

static var _mats := {}
static var _meshes := {}

var kind := ""
var _t := 0.0
var _legs: Array = []          # [upper Node3D, side (-1 / 1), index]
var _claws: Array = []         # [arm Node3D, top jaw Node3D, side]
var _body: Node3D
var _necks: Array = []         # per head: {"balls": [MeshInstance3D], "head": Node3D, "jaw": Node3D, "stump": MeshInstance3D}
var _bar: MeshInstance3D
var _bar_w := 1.0

static func mat(col: Color, rough: float = 0.75, glow: float = 0.0) -> StandardMaterial3D:
	var key := "%s %.2f %.2f" % [col.to_html(), rough, glow]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = rough
		m.metallic_specular = 0.25
		if glow > 0.0:
			m.emission_enabled = true
			m.emission = col
			m.emission_energy_multiplier = glow
		_mats[key] = m
	return _mats[key]

static func _sphere() -> Mesh:
	if not _meshes.has("s"):
		var s := SphereMesh.new()
		s.radius = 0.5
		s.height = 1.0
		s.radial_segments = 14
		s.rings = 7
		_meshes["s"] = s
	return _meshes["s"]

static func _capsule() -> Mesh:
	if not _meshes.has("c"):
		var c := CapsuleMesh.new()
		c.radius = 0.5
		c.height = 2.0
		c.radial_segments = 8
		c.rings = 3
		_meshes["c"] = c
	return _meshes["c"]

static func _cone() -> Mesh:
	if not _meshes.has("k"):
		var k := CylinderMesh.new()
		k.top_radius = 0.0
		k.bottom_radius = 0.5
		k.height = 1.0
		k.radial_segments = 7
		k.rings = 1
		_meshes["k"] = k
	return _meshes["k"]

func _part(parent: Node3D, mesh: Mesh, col: Color, pos: Vector3, size: Vector3, rot := Vector3.ZERO, rough := 0.75, glow := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(col, rough, glow)
	mi.position = pos
	mi.scale = size
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _pivot(parent: Node3D, pos: Vector3, rot := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation = rot
	parent.add_child(n)
	return n

## A health bar floating over a boss (always faces the camera).
func _make_bar(width: float, height: float) -> void:
	_bar_w = width
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var back := MeshInstance3D.new()
	back.mesh = q
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color(0.05, 0.03, 0.04)
	bm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bm.billboard_keep_scale = true
	bm.no_depth_test = true
	bm.render_priority = 1
	back.material_override = bm
	back.scale = Vector3(width + 0.08, 0.2, 1.0)
	back.position = Vector3(0, height, 0)
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(back)
	_bar = MeshInstance3D.new()
	_bar.mesh = q
	var fm: StandardMaterial3D = bm.duplicate()
	fm.albedo_color = Color(0.92, 0.2, 0.2)
	fm.render_priority = 2
	_bar.material_override = fm
	_bar.position = Vector3(0, height, 0)
	_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bar)

func set_hp(part: float) -> void:
	if _bar != null:
		_bar.scale = Vector3(maxf(0.001, _bar_w * clampf(part, 0.0, 1.0)), 0.12, 1.0)

# ================================================================ crab

## size = shell width in tiles. boss = the Stone-Back Crab: grey stone slabs on the back, heavier claws.
func make_crab(size: float, boss: bool) -> void:
	kind = "crab"
	_body = _pivot(self, Vector3(0, 0.3 * size, 0))
	_body.scale = Vector3(size, size, size)
	var shell := Color(0.62, 0.36, 0.28) if boss else Color(0.78, 0.33, 0.22)
	var under := Color(0.9, 0.74, 0.6)
	var leg := shell.darkened(0.18)
	_part(_body, _sphere(), shell, Vector3(0, 0.02, 0), Vector3(1.0, 0.42, 0.72))
	_part(_body, _sphere(), under, Vector3(0, -0.07, 0.03), Vector3(0.86, 0.3, 0.62))
	if boss:
		var stone := Color(0.47, 0.46, 0.44)
		for s in [[Vector3(0, 0.17, -0.05), Vector3(0.62, 0.2, 0.46)], [Vector3(-0.27, 0.13, 0.08), Vector3(0.32, 0.16, 0.3)],
				[Vector3(0.27, 0.13, 0.08), Vector3(0.32, 0.16, 0.3)], [Vector3(0.0, 0.16, -0.24), Vector3(0.3, 0.14, 0.2)]]:
			_part(_body, _sphere(), stone, s[0], s[1], Vector3.ZERO, 1.0)
		for k in 5:
			_part(_body, _cone(), stone.lightened(0.12), Vector3(-0.3 + 0.15 * k, 0.27 - 0.03 * absf(k - 2.0), -0.08), Vector3(0.09, 0.16, 0.09), Vector3(-0.3, 0, (k - 2.0) * 0.18), 1.0)
	else:
		for b in [Vector3(-0.2, 0.19, -0.05), Vector3(0.2, 0.19, -0.05), Vector3(0, 0.21, -0.14), Vector3(0, 0.2, 0.1)]:
			_part(_body, _sphere(), shell.lightened(0.15), b, Vector3(0.16, 0.07, 0.14))
	for side in [-1.0, 1.0]:
		# eye on a stalk
		_part(_body, _capsule(), shell, Vector3(0.13 * side, 0.2, 0.3), Vector3(0.035, 0.07, 0.035), Vector3(0.35, 0, 0))
		_part(_body, _sphere(), Color(0.06, 0.05, 0.06), Vector3(0.13 * side, 0.29, 0.33), Vector3(0.085, 0.085, 0.085), Vector3.ZERO, 0.2)
		# walking legs: upper part reaches out and up, lower part comes down to the ground
		for i in 4:
			var hip := _pivot(_body, Vector3(0.38 * side, -0.02, 0.2 - 0.15 * i), Vector3(0, (0.45 - 0.3 * i) * side, 0))
			_part(hip, _capsule(), leg, Vector3(0.17 * side, 0.07, 0), Vector3(0.055, 0.2, 0.055), Vector3(0, 0, -1.15 * side))
			var knee := _pivot(hip, Vector3(0.34 * side, 0.15, 0))
			_part(knee, _capsule(), leg, Vector3(0.07 * side, -0.2, 0), Vector3(0.042, 0.22, 0.042), Vector3(0, 0, 0.32 * side))
			_part(knee, _cone(), leg.darkened(0.25), Vector3(0.145 * side, -0.41, 0), Vector3(0.05, 0.1, 0.05), Vector3(PI, 0, 0.3 * side))
			_legs.append([hip, side, i])
		# claw: arm, fat hand, fixed lower finger, top finger that snaps
		var k: float = 1.25 if boss else 1.0
		var arm := _pivot(_body, Vector3(0.36 * side, 0.0, 0.3), Vector3(0, 0.5 * side, 0))
		_part(arm, _capsule(), leg, Vector3(0.05 * side, 0.02, 0.13), Vector3(0.075, 0.15, 0.075), Vector3(PI * 0.5, 0, 0))
		var hand := _pivot(arm, Vector3(0.05 * side, 0.04, 0.3), Vector3(0, -0.75 * side, 0))
		_part(hand, _sphere(), shell, Vector3(0, 0, 0.1), Vector3(0.24, 0.2, 0.3) * k)
		_part(hand, _cone(), shell.lightened(0.2), Vector3(0, -0.05 * k, 0.33 * k), Vector3(0.11, 0.26, 0.09) * k, Vector3(PI * 0.5, 0, 0))
		var jaw := _pivot(hand, Vector3(0, 0.05 * k, 0.2 * k))
		_part(jaw, _cone(), shell.lightened(0.2), Vector3(0, 0.0, 0.13 * k), Vector3(0.12, 0.28, 0.1) * k, Vector3(PI * 0.5, 0, 0))
		_claws.append([arm, jaw, side])
	if boss:
		_make_bar(1.7, 1.25 * size)

## moving = legs scuttle; angry = claws raised and snapping (the boss winding up or charging); stunned = flat on the floor.
func animate(dt: float, moving: bool, angry: bool = false, stunned: bool = false) -> void:
	_t += dt * (2.2 if moving else 0.5) * (1.6 if angry else 1.0)
	for l in _legs:
		var hip: Node3D = l[0]
		var ph: float = _t * 6.0 + float(l[2]) * PI * 0.5 + (0.0 if l[1] > 0.0 else PI * 0.5)
		var amt := 0.32 if moving else 0.05
		hip.rotation.z = sin(ph) * amt * float(l[1]) + (0.5 * float(l[1]) if stunned else 0.0)
		hip.rotation.x = cos(ph) * amt * 0.5
	for c in _claws:
		var arm: Node3D = c[0]
		var jaw: Node3D = c[1]
		var snap := maxf(0.0, sin(_t * (9.0 if angry else 2.5) + float(c[2])))
		jaw.rotation.x = -0.15 - snap * (0.75 if angry else 0.35)
		arm.rotation.x = lerpf(arm.rotation.x, -0.55 if angry else (0.25 if stunned else -0.08), clampf(dt * 8.0, 0.0, 1.0))
	var want_y: float = (0.17 if stunned else 0.3 + (0.02 * sin(_t * 12.0) if moving else 0.012 * sin(_t * 3.0))) * _body.scale.x
	_body.position.y = lerpf(_body.position.y, want_y, clampf(dt * 10.0, 0.0, 1.0))
	_body.rotation.z = 0.05 * sin(_t * 6.0) if moving else 0.0

# ================================================================ hydra

const NECK_BALLS := 9
const SKIN := Color(0.2, 0.5, 0.33)
const BELLY := Color(0.74, 0.76, 0.5)

## The node sits at the middle of the body; heads are placed in the node's own space by hydra_pose().
func make_hydra(heads: int, width: float) -> void:
	kind = "hydra"
	_body = _pivot(self, Vector3.ZERO)
	_part(_body, _sphere(), SKIN.darkened(0.15), Vector3(0, 0.1, -0.5), Vector3(width * 1.05, 1.5, 2.3))
	_part(_body, _sphere(), BELLY.darkened(0.2), Vector3(0, -0.05, -0.2), Vector3(width * 0.8, 1.0, 2.2))
	for k in 7:                                    # ridge of spines over the back
		_part(_body, _cone(), SKIN.lightened(0.25), Vector3((k - 3.0) * width * 0.13, 0.86 - 0.06 * absf(k - 3.0), -0.75), Vector3(0.22, 0.5, 0.22), Vector3(-0.45, 0, (k - 3.0) * -0.12))
	for i in heads:
		var balls: Array = []
		for j in NECK_BALLS:
			balls.append(_part(self, _sphere(), SKIN if j % 2 == 0 else SKIN.lightened(0.08), Vector3.ZERO, Vector3.ONE * 0.4))
		var head := _pivot(self, Vector3.ZERO)
		_part(head, _sphere(), SKIN, Vector3(0, 0, 0.05), Vector3(0.5, 0.36, 0.66))                      # skull
		_part(head, _sphere(), SKIN.lightened(0.06), Vector3(0, 0.03, 0.36), Vector3(0.36, 0.22, 0.5))  # snout
		var jaw := _pivot(head, Vector3(0, -0.08, 0.1))
		_part(jaw, _sphere(), BELLY, Vector3(0, -0.02, 0.24), Vector3(0.32, 0.12, 0.5))
		for side in [-1.0, 1.0]:
			_part(head, _sphere(), Color(1.0, 0.82, 0.2), Vector3(0.17 * side, 0.12, 0.2), Vector3(0.11, 0.11, 0.11), Vector3.ZERO, 0.3, 1.4)
			_part(head, _sphere(), Color(0.05, 0.03, 0.03), Vector3(0.19 * side, 0.125, 0.235), Vector3(0.05, 0.08, 0.05), Vector3.ZERO, 0.2)
			_part(head, _cone(), Color(0.9, 0.86, 0.7), Vector3(0.14 * side, 0.2, -0.16), Vector3(0.09, 0.3, 0.09), Vector3(-0.9, 0, -0.25 * side))   # horn
			_part(head, _cone(), Color(0.97, 0.95, 0.88), Vector3(0.1 * side, -0.06, 0.52), Vector3(0.045, 0.13, 0.045), Vector3(PI, 0, 0))            # fang
		var stump := _part(self, _sphere(), Color(0.75, 0.2, 0.16), Vector3.ZERO, Vector3(0.36, 0.2, 0.36), Vector3.ZERO, 0.5, 0.5)
		_necks.append({"balls": balls, "head": head, "jaw": jaw, "stump": stump})
	_make_bar(width * 0.95, 3.1)

## One head for this frame. root / target are in the node's own space (root = where the neck leaves the body,
## target = where the head bites the floor when it lunges). state: "up" | "stump" | "gone";
## attack: "idle" | "wind" | "lunge"; regrow 0..1 for a stump growing back; hit = flashing white.
func hydra_pose(i: int, dt: float, root: Vector3, target: Vector3, state: String, attack: String, regrow: float, hit: bool) -> void:
	var n: Dictionary = _necks[i]
	var head: Node3D = n["head"]
	var stump: MeshInstance3D = n["stump"]
	var up := state == "up"
	head.visible = up
	stump.visible = not up
	var sway := Vector3(0.14 * sin(_t * 1.3 + i * 1.7), 0.07 * sin(_t * 1.9 + i), 0.0)
	var tip: Vector3
	var mid: Vector3
	if not up:
		# a cut neck: a short stub (growing as the head comes back), raw red on top; burnt off = low and black
		var h: float = 0.35 if state == "gone" else 0.55 + 0.7 * regrow
		tip = root + Vector3(0, h, 0.15)
		mid = root + Vector3(0, h * 0.5, 0.05)
		stump.position = tip + Vector3(0, 0.08, 0)
		stump.material_override = mat(Color(0.12, 0.09, 0.08), 1.0) if state == "gone" else mat(Color(0.75, 0.2, 0.16), 0.5, 0.5)
	elif attack == "lunge":
		tip = target + Vector3(0, 0.45, 0)
		mid = root.lerp(target, 0.45) + Vector3(0, 1.9, 0)
	elif attack == "wind":
		tip = root + Vector3(0.0, 2.75, 0.15) + sway * 0.4 + Vector3(0.05 * sin(_t * 40.0), 0, 0)      # reared back, shaking
		mid = root + Vector3(0, 1.7, -0.75)
	else:
		tip = root + Vector3(0, 1.95, 1.0) + sway
		mid = root + Vector3(0, 1.75, -0.15) + sway * 0.4
	var cur: Vector3 = n.get("tip", tip)
	cur = cur.lerp(tip, clampf(dt * (16.0 if attack == "lunge" else 7.0), 0.0, 1.0))
	n["tip"] = cur
	var balls: Array = n["balls"]
	var col := Color.WHITE if hit else (Color(0.9, 0.5, 0.2) if attack == "wind" and up else SKIN)
	for j in NECK_BALLS:
		var b: MeshInstance3D = balls[j]
		var f := float(j) / float(NECK_BALLS - 1)
		var live: bool = up or f < 0.999
		b.visible = live
		var p: Vector3 = root.lerp(mid, f).lerp(mid.lerp(cur, f), f)
		b.position = p
		var w: float = lerpf(0.62, 0.36, f) * (0.8 if not up else 1.0)
		b.scale = Vector3(w, w, w)
		b.material_override = mat(col if up else SKIN.darkened(0.25 if state == "stump" else 0.6))
	if up:
		head.position = cur
		var fwd: Vector3 = (cur - root.lerp(mid, 0.9).lerp(mid.lerp(cur, 0.9), 0.9))
		if attack == "lunge":
			fwd = Vector3(0, -0.5, 1.0)
		elif fwd.length() < 0.01 or attack != "wind":
			fwd = Vector3(0.0, -0.25, 1.0)
		head.rotation = Vector3(-atan2(fwd.y, Vector2(fwd.x, fwd.z).length()), atan2(fwd.x, fwd.z), 0.0)
		var open: float = 0.75 if attack != "idle" else 0.12 + 0.1 * maxf(0.0, sin(_t * 2.0 + i * 2.1))
		(n["jaw"] as Node3D).rotation.x = open
		for c in head.get_children():
			if c is MeshInstance3D and c.get_index() < 2:
				(c as MeshInstance3D).material_override = mat(col if c.get_index() == 0 else col.lightened(0.06))

func hydra_tick(dt: float) -> void:
	_t += dt
	_body.position.y = 0.05 * sin(_t * 1.1)
