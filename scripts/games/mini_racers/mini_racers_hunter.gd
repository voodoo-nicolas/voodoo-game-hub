extends Node3D

## Mini Racers: the cat that runs behind the field (Knockout, Cat Chase). Where it is and what it does comes from the engine
## (Eng.Hunter: s, d, mode, u); this is only how it looks: one sculpted shape (parts.bin "cat_run", standing) hung on
## joints and bent by formulas: a gallop with the back arching and stretching, a crouch before GO, the leap, the meal,
## and the long look into the mouse hole. Head and jaw are shapes of their own ("cat_hunt", "cat_jaw").
## The engine's `s` is where its front paws are; its body follows behind.

const Parts = preload("res://scripts/games/mini_racers/mini_racers_parts.gd")
const Tracks = preload("res://scripts/games/mini_racers/mini_racers_tracks.gd")

const FLOOR_Y := -0.14
const CHEST_AT := 6.5         # units from the shape's middle to its front paws
const LONG := 14.0            # from front to hind paws
const EYES := [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.38, 0.19, 0.38, 0.38, 0.38, 1.0, 1.0, 0.03, 1.0, 1.0]      # finish of the slots: eyes that shine

## name -> [parent, joint, end of the bone, how thick it is] (x > 0 = its right side; the left is the same mirrored)
const BONES := {
	"root": ["", Vector3(0, 11.6, 6.5), Vector3(0, 11.6, 9.2), 3.5], "mid": ["root", Vector3(0, 11.6, 2.6), Vector3(0, 11.4, -1.0), 3.2],
	"chest": ["mid", Vector3(0, 11.6, -2.6), Vector3(0, 11.5, -7.0), 4.3], "neck": ["chest", Vector3(0, 12.8, -8.6), Vector3(0, 15.8, -11.6), 2.7],
	"arm": ["chest", Vector3(2.6, 10.4, -6.6), Vector3(2.6, 6.6, -4.9), 1.8], "fore": ["arm", Vector3(2.6, 6.6, -4.9), Vector3(2.5, 2.6, -6.0), 1.25],
	"paw": ["fore", Vector3(2.5, 2.4, -6.0), Vector3(2.5, 0.8, -7.8), 1.0], "thigh": ["root", Vector3(2.4, 11.0, 7.4), Vector3(2.8, 7.2, 5.0), 2.6],
	"shin": ["thigh", Vector3(2.8, 7.0, 4.8), Vector3(2.7, 3.6, 8.6), 1.3], "foot": ["shin", Vector3(2.7, 3.5, 8.7), Vector3(2.7, 0.9, 6.4), 0.95],
	"tail0": ["root", Vector3(0, 12.4, 10.6), Vector3(0, 12.3, 14.2), 1.35], "tail1": ["tail0", Vector3(0, 12.3, 14.4), Vector3(0, 11.6, 18.0), 1.25],
	"tail2": ["tail1", Vector3(0, 11.6, 18.2), Vector3(0, 11.4, 21.8), 1.15], "tail3": ["tail2", Vector3(0, 11.4, 22.0), Vector3(0, 12.2, 25.8), 1.05]}
const PAIRS := ["arm", "fore", "paw", "thigh", "shin", "foot"]
const SKULL := Vector3(0, 15.4, -11.9)      # where head meets neck
const HINGE := Vector3(0, -0.1, -0.7)       # the jaw's, in the head

## Poses: how low the hips hang · turn of root, mid, chest, neck · the head's own pitch · jaw open · arm fore paw · thigh shin foot
const CROUCH := [-3.6, -0.22, -0.08, 0.04, -0.10, 0.10, 0.0, 0.05, 1.90, -1.69, 0.85, -0.70, 0.07]
const EAT := [-0.9, -0.18, -0.12, -0.10, -1.25, -0.55, 0.5, -0.05, 1.40, -0.95, 0.25, 0.0, -0.07]
const PEEK := [-4.6, 0.02, -0.12, -0.16, -0.95, 0.10, 0.12, -0.35, 1.05, -0.70, 0.95, -1.60, 0.65]
const LEAP := [1.2, 0.10, 0.05, 0.10, 0.15, 0.10, 1.0, 1.25, 0.25, 0.10, -1.05, 0.55, -0.55]

static var _shape := {}       # colours -> ArrayMesh with bones and weights
static var _order: Array = []

var w
var skel: Skeleton3D
var body: MeshInstance3D
var head: Node3D
var jaw: Node3D
var shadow: MeshInstance3D
var pose: Array = []
var hop := PackedFloat32Array()             # per sample: how high it is above the road (it jumps over what crosses its way)
var bits: Array = []                        # what flies off an eaten car: [node, speed, spin]
var side_ := 0.0
var bend := 0.0
var _was := ""
var _ids := {}

func build(world) -> void:
	w = world
	var cols: Dictionary = coat(int(w.track.index), w.skull())
	skel = Skeleton3D.new()
	add_child(skel)
	for name_ in names():
		var i := skel.add_bone(name_)
		_ids[name_] = i
		var q := _bone(name_)
		var at: Vector3 = q[1]
		if str(q[0]) != "":
			skel.set_bone_parent(i, _ids[q[0]])
			at -= _bone(q[0])[1]
		skel.set_bone_rest(i, Transform3D(Basis.IDENTITY, at))
		skel.set_bone_pose_position(i, at)
	body = MeshInstance3D.new()
	body.mesh = _skinned(cols)
	body.material_override = w.car_mat
	body.skin = skel.create_skin_from_rest_transforms()
	body.extra_cull_margin = 12.0
	skel.add_child(body)
	body.skeleton = NodePath("..")
	head = Node3D.new()
	add_child(head)
	_piece("cat_hunt", cols, head)
	jaw = Node3D.new()
	jaw.position = HINGE
	head.add_child(jaw)
	_piece("cat_jaw", cols, jaw)
	shadow = w.spot(Vector2(13.0, 30.0), Color(0, 0, 0, 0.62), false, self)
	pose = CROUCH.duplicate()
	_hops()
	update(0.0)

static func coat(i: int, skull: bool) -> Dictionary:
	if skull:
		return {0: Color("1c1624"), 1: Color("2fd61a"), 11: Color("0c0812"), 13: Color("39ff14")}
	return [{0: Color("e08a3c"), 1: Color("fbeedd"), 11: Color("a04a16"), 13: Color("f4ee3a")}, {0: Color("6d747f"), 1: Color("e9e9e4"), 11: Color("343a44"), 13: Color("ffc22e")},
		{0: Color("30303a"), 1: Color("50505c"), 11: Color("1a1a21"), 13: Color("c8ff3a")}][posmod(i, 3)]

func _piece(name_: String, cols: Dictionary, parent: Node3D) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Parts.mesh(name_, cols, EYES)
	mi.material_override = w.car_mat
	parent.add_child(mi)

# ---------- the joints ----------

static func names() -> Array:
	if _order.is_empty():
		for k in BONES:
			if k in PAIRS:
				_order.append_array([k + "R", k + "L"])
			else:
				_order.append(k)
	return _order

static func _bone(name_: String) -> Array:
	if BONES.has(name_):
		return BONES[name_]
	var base := name_.left(-1)
	var q: Array = BONES[base].duplicate()
	if str(q[0]) in PAIRS:
		q[0] = str(q[0]) + name_.right(1)
	if name_.ends_with("L"):
		q[1] = (q[1] as Vector3) * Vector3(-1, 1, 1)
		q[2] = (q[2] as Vector3) * Vector3(-1, 1, 1)
	return q

## The shape with, for every corner, the four bones that move it: the nearer a bone, the more it has to say.
static func _skinned(cols: Dictionary) -> ArrayMesh:
	var key := str(cols)
	if _shape.has(key):
		return _shape[key]
	var p := Parts.raw("cat_run")
	if p.is_empty():
		return ArrayMesh.new()
	var v: PackedVector3Array = p[0]
	var from: Array = []
	var dir: Array = []
	var fat: Array = []
	var one: Array = [[], []]        # bones that can hold a corner on the right, on the left
	for i in names().size():
		var q := _bone(names()[i])
		from.append(q[1])
		dir.append((q[2] as Vector3) - (q[1] as Vector3))
		fat.append(float(q[3]))
		if not str(names()[i]).ends_with("L"):
			one[0].append(i)
		if not str(names()[i]).ends_with("R"):
			one[1].append(i)
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	bones.resize(v.size() * 4)
	weights.resize(v.size() * 4)
	for i in v.size():
		var best := [[99.0, 0], [99.0, 0], [99.0, 0], [99.0, 0]]
		for b in one[0 if v[i].x >= 0.0 else 1]:
			var d: Vector3 = dir[b]
			var rel: Vector3 = v[i] - (from[b] as Vector3)
			var far: float = rel.distance_to(d * clampf(rel.dot(d) / d.length_squared(), 0.0, 1.0)) - float(fat[b])
			if far < float(best[3][0]):
				var at := 3
				while at > 0 and far < float(best[at - 1][0]):
					best[at] = best[at - 1]
					at -= 1
				best[at] = [far, b]
		var sum := 0.0
		for k in 4:
			var much := exp(-(float(best[k][0]) - float(best[0][0])) / 0.55)
			bones[i * 4 + k] = best[k][1]
			weights[i * 4 + k] = much
			sum += much
		for k in 4:
			weights[i * 4 + k] /= sum
	var sl: PackedByteArray = p[2]
	var pal := Parts.palette("cat_run", cols, EYES)
	var c := PackedColorArray()
	c.resize(sl.size())
	for i in sl.size():
		c[i] = pal[sl[i]]
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = p[1]
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = p[3]
	arr[Mesh.ARRAY_BONES] = bones
	arr[Mesh.ARRAY_WEIGHTS] = weights
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_shape[key] = m
	return m

# ---------- the way ----------

## Where the road is crossed by another stretch up in the air, or has a hole, it jumps.
func _hops() -> void:
	var t: Dictionary = w.track
	var n := int(t.n)
	hop.resize(n)
	hop.fill(0.0)
	var cells := {}
	for i in range(0, n, 2):
		if float(t.pos[i].y) > 3.0:
			var key := Vector2i(int(floor(t.pos[i].x / 12.0)), int(floor(t.pos[i].z / 12.0)))
			if not cells.has(key):
				cells[key] = []
			cells[key].append(i)
	for i in n:
		var need := 5.0 if t.hole[i] == 1 else 0.0
		if not cells.is_empty():
			var key := Vector2i(int(floor(t.pos[i].x / 12.0)), int(floor(t.pos[i].z / 12.0)))
			for x in [-1, 0, 1]:
				for z in [-1, 0, 1]:
					for j in cells.get(key + Vector2i(x, z), []):
						var up: float = t.pos[j].y - t.pos[i].y
						if up > 3.0 and up < 22.0 and Vector2(t.pos[j].x - t.pos[i].x, t.pos[j].z - t.pos[i].z).length() < float(t.half) + 3.0:
							need = maxf(need, up + 4.0)
		if need <= 0.0:
			continue
		var reach := 9 + int(need * 0.45)
		for q in range(-reach, reach + 1):
			var at := posmod(i + q, n)
			var u := float(q) / reach
			hop[at] = maxf(hop[at], need * (1.0 - u * u) * 1.12)

func _way(fi: float, d: float) -> Vector3:
	var n := int(w.track.n)
	var p := Tracks.at(w.track, fi, d)
	var i := posmod(int(floor(fi)), n)
	p.y += lerpf(hop[i], hop[(i + 1) % n], fi - floor(fi))
	return p

# ---------- every frame ----------

func update(dt: float) -> void:
	var h = w.engine.hunter
	visible = h.on
	if not h.on:
		return
	var t: Dictionary = w.track
	var step_ := float(t.step)
	var clock: float = w.clock
	var units: float = h.s * step_
	side_ = lerpf(side_, float(h.d), clampf(dt * 9.0, 0.0, 1.0)) if dt > 0.0 else float(h.d)
	var a := _way(h.s, side_)
	var b := _way(h.s - LONG / step_, side_ * 0.8)
	var run := clampf(float(h.f) / 14.0, 0.0, 1.0) if str(h.mode) == "run" else 0.0
	var phase: float = units / float(w.engine.CAT_STRIDE) * TAU
	# ---- the pose
	var want: Array = _gallop(phase)
	var air := 0.0
	var quick := 9.0
	var shake_ := 0.0
	match str(h.mode):
		"wait":
			want = CROUCH.duplicate()
			var eager := clampf(1.0 + w.engine.t / 3.0, 0.0, 1.0)      # nearer to GO its hindquarters begin to dance
			want[0] = float(want[0]) + 0.25 * sin(clock * 3.0)
			skel.rotation.z = 0.05 * sin(clock * 13.0) * eager
			want[6] = 0.25 * eager * maxf(0.0, sin(clock * 5.0))
		"leap":
			want = LEAP.duplicate()
			quick = 22.0
			air = 6.0 * sin(clampf(h.u / w.engine.CAT_LEAP, 0.0, 1.0) * PI)
		"eat":
			want = EAT.duplicate()
			quick = 13.0
			if h.u < 0.75:          # it has it: a shake to left and right
				shake_ = sin(h.u * 34.0) * 0.55 * (1.0 - h.u / 0.75)
				want[4] = lerpf(-1.25, -0.5, smoothstep(0.12, 0.45, h.u))
				want[5] = lerpf(-0.55, 0.15, smoothstep(0.12, 0.45, h.u))
				want[6] = 0.35 + 0.25 * sin(h.u * 40.0)
			else:                    # and swallows
				want[4] = -0.40
				want[5] = 0.42 - 0.25 * smoothstep(1.2, 1.7, h.u)
				want[6] = 0.55 * maxf(0.0, sin((h.u - 0.75) * 15.0)) * (1.0 - smoothstep(1.4, 1.9, h.u))
		"sit":
			want = PEEK.duplicate()
			want[4] = -0.95 + 0.12 * sin(clock * 1.7)
		_:
			if run < 1.0:          # setting off, and slowing down
				for i in want.size():
					want[i] = lerpf(PEEK[i], want[i], run)
	if str(h.mode) != "wait":
		skel.rotation.z = lerpf(skel.rotation.z, 0.0, clampf(dt * 10.0, 0.0, 1.0))
	var k := clampf(dt * quick, 0.0, 1.0) if dt > 0.0 else 1.0
	if str(h.mode) == "run" and run >= 1.0 and _was == "run":
		k = clampf(dt * 30.0, 0.0, 1.0) if dt > 0.0 else 1.0
	for i in want.size():
		pose[i] = lerpf(float(pose[i]), float(want[i]), k)
	_was = str(h.mode)
	# ---- where it stands
	var fwd := Vector3(a.x - b.x, 0, a.z - b.z)
	fwd = fwd.normalized() if fwd.length() > 0.5 else Vector3(t.dir[posmod(int(h.s), int(t.n))].x, 0, t.dir[posmod(int(h.s), int(t.n))].y)
	var far := _way(h.s + 5.0, side_)
	var ahead := Vector3(far.x - a.x, 0, far.z - a.z)
	var turn := clampf(fwd.signed_angle_to(ahead, Vector3.UP), -0.6, 0.6) if ahead.length() > 1.0 else 0.0
	bend = lerpf(bend, turn, clampf(dt * 8.0, 0.0, 1.0)) if dt > 0.0 else turn
	var pitch := atan2(a.y - b.y, LONG)
	var mid := a - fwd * CHEST_AT
	position = Vector3(mid.x, lerpf(a.y, b.y, CHEST_AT / LONG) + FLOOR_Y, mid.z)
	rotation = Vector3(pitch, atan2(-fwd.x, -fwd.z), 0)
	_bend_all(phase, run)
	# ---- no paw under the floor, and off it only while it flies
	var low := 99.0
	for q in [["pawR", Vector3(0, -1.6, -1.6)], ["pawL", Vector3(0, -1.6, -1.6)], ["footR", Vector3(0, -2.7, -1.9)], ["footL", Vector3(0, -2.7, -1.9)]]:
		low = minf(low, (skel.get_bone_global_pose(_ids[q[0]]) * (q[1] as Vector3)).y)
	skel.position.y = maxf(0.0, -low) + air if str(h.mode) in ["run", "leap"] else -low + air
	# ---- the head
	var nk: Transform3D = skel.transform * skel.get_bone_global_pose(_ids.neck)
	head.position = nk * (SKULL - (BONES.neck[1] as Vector3))
	head.rotation = Vector3(float(pose[5]) - pitch * 0.6, bend * 0.9 + shake_ + (0.35 * sin(clock * 0.9) if str(h.mode) == "sit" else 0.0), shake_ * 0.4)
	jaw.rotation.x = -0.85 * float(pose[6])
	shadow.position = Vector3(0, FLOOR_Y * -1.0 + 0.06 - hop[posmod(int(floor(h.s)), int(t.n))] , 0.5)
	shadow.scale = Vector3.ONE * clampf(1.0 - (air + skel.position.y) * 0.03, 0.6, 1.0)
	_mouthful(h)
	_fly(dt)

## One bound: both hind legs push, it stretches out and flies, the front paws reach the ground one after the other, the
## back arches and the hind legs swing past them.
func _gallop(p: float) -> Array:
	var s := sin(p)
	return [0.0, -0.20 * s, 0.16 * s, 0.16 * s, -0.42 - 0.10 * s, -0.10, 0.28 + 0.14 * sin(p * 2.0), 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]

func _bend_all(p: float, run: float) -> void:
	_turn("root", Vector3(pose[1], 0, 0))
	_turn("mid", Vector3(pose[2], bend * 0.4, 0))
	_turn("chest", Vector3(pose[3], bend * 0.4, 0))
	_turn("neck", Vector3(pose[4], bend * 0.4, 0))
	skel.set_bone_pose_position(_ids.root, (BONES.root[1] as Vector3) + Vector3(0, float(pose[0]) + run * (0.7 * sin(p) - 0.5), 0))
	for q in [["R", 0.0], ["L", 0.55]]:
		var a := sin(p + float(q[1]))
		var c := cos(p + float(q[1]))
		_turn("arm" + str(q[0]), Vector3(float(pose[7]) + run * (0.12 + 0.95 * a), 0, 0))
		_turn("fore" + str(q[0]), Vector3(float(pose[8]) + run * (1.35 * maxf(0.0, c) - 0.10), 0, 0))
		_turn("paw" + str(q[0]), Vector3(float(pose[9]) + run * (-1.3 * maxf(0.0, c) + 0.2 * maxf(0.0, a)), 0, 0))
		var g := sin(p + PI * 0.92 - float(q[1]) * 0.7)
		var j := cos(p + PI * 0.92 - float(q[1]) * 0.7)
		_turn("thigh" + str(q[0]), Vector3(float(pose[10]) + run * (0.10 + 0.95 * g), 0, 0))
		_turn("shin" + str(q[0]), Vector3(float(pose[11]) + run * (-1.15 * maxf(0.0, j) - 0.15 + 0.35 * maxf(0.0, -g)), 0, 0))
		_turn("foot" + str(q[0]), Vector3(float(pose[12]) + run * (0.95 * maxf(0.0, j) - 0.45 * maxf(0.0, -g)), 0, 0))
	var clock: float = w.clock
	for i in 4:
		var wave := sin(p - i * 0.8) * 0.20 * run
		var swish: float = (0.42 if i > 0 else 0.25) * sin(clock * 3.4 - i * 0.9) * (1.0 - run)
		_turn("tail%d" % i, Vector3((0.16 if i == 0 else -0.06) + wave + (0.10 * i - 0.12) * (1.0 - run), swish + 0.14 * sin(p * 0.5 - i) * run, 0))

func _turn(bone: String, r: Vector3) -> void:
	skel.set_bone_pose_rotation(_ids[bone], Quaternion.from_euler(r))

# ---------- the meal ----------

## The car between its teeth, until it is swallowed (the car's own picture: mini_racers_view.gd).
func _mouthful(h) -> void:
	if h.prey < 0 or h.prey >= w.karts.size():
		return
	var kv = w.karts[h.prey]
	if str(h.mode) != "eat" or not w.engine.kart(h.prey).out:
		return
	kv.visible = h.u < 0.78
	if kv.visible:
		var small := 1.0 - 0.55 * smoothstep(0.45, 0.78, h.u)
		kv.transform = (transform * head.transform * Transform3D(Basis(Vector3.UP, PI / 2.0).rotated(Vector3.RIGHT, 0.25 * sin(h.u * 30.0)), Vector3(0, -0.75, -3.4 + smoothstep(0.45, 0.78, h.u) * 1.8))).scaled_local(Vector3.ONE * small)

## What is left of it: wheels, a lamp, bits in its colour.
func crumbs(who: int) -> void:
	if who < 0 or who >= w.karts.size():
		return
	var col: Color = w.look_of(who).col
	var from: Vector3 = Vector3(w.engine.kart(who).pos.x, position.y + 2.5, w.engine.kart(who).pos.y)
	for i in 11:
		var mi := MeshInstance3D.new()
		if i < 3:
			mi.mesh = w.wheel_mesh
			mi.material_override = w.car_mat
		else:
			var bm := BoxMesh.new()
			bm.size = Vector3(randf_range(0.2, 0.7), randf_range(0.08, 0.2), randf_range(0.2, 0.6))
			var m := StandardMaterial3D.new()
			m.albedo_color = col if i < 8 else Color("d5dae2")
			m.roughness = 0.4
			mi.mesh = bm
			mi.material_override = m
		add_child(mi)
		mi.top_level = true
		mi.global_position = from
		var a := randf() * TAU
		bits.append([mi, Vector3(cos(a) * randf_range(4.0, 11.0), randf_range(7.0, 15.0), sin(a) * randf_range(4.0, 11.0)), Vector3(randf(), randf(), randf()) * 14.0, position.y + 0.25])

func _fly(dt: float) -> void:
	for q in bits:
		var mi: MeshInstance3D = q[0]
		q[1].y -= 30.0 * dt
		mi.global_position += q[1] * dt
		mi.rotation += q[2] * dt
		if mi.global_position.y < float(q[3]) and q[1].y < 0.0:
			mi.global_position.y = q[3]
			q[1] = (q[1] as Vector3) * Vector3(0.6, -0.42, 0.6)
			q[2] = (q[2] as Vector3) * 0.6
	while bits.size() > 24:
		(bits.pop_front()[0] as Node).queue_free()
