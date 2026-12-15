extends SceneTree

## DEATH sprite bake (PC only, needs a window: not --headless).
## Plays the Quaternius pirate-kit skeleton's 3D animations and photographs
## every frame from a fixed three-quarter view, so the game can show a real
## 3D-animated skeleton as cheap 2D pictures. Run through tools/death_bake.py,
## which adds the outline and packs the frames into one sheet:
##     python tools/death_bake.py
## Writes raw frames + frames.json into the folder given after `--`.
##
## - The shoulder armour (atlas texels ARMOUR_TEXELS) is painted a key green,
##   so the game's shader can tint it in each team's colour.
## - The dagger mesh is hidden: the game draws its own weapons in the hand.
## - "turn" spins the model from facing right to facing left (through the
##   front), so a skeleton never moonwalks.
## - "aim_0".."aim_6" are the idle pose with the weapon arm pointed from
##   AIM_ANGLES[0] (down) to AIM_ANGLES[-1] (up).
## - Every frame records where the hand is, so a weapon can sit in it.

const MODEL := "D:/dev/3d/quaternius/piratekit/glb/Characters_Skeleton.glb"
const ARMOUR_TEXELS := [Vector2i(7, 10), Vector2i(9, 7)]   # both hold the armour grey (129,122,127)
const KEY := Color(0.12, 1.0, 0.12)
const CELL := Vector2i(128, 128)
const PIVOT := Vector2(64, 118)       # feet sit here in every cell
const BODY_PX := 78.0                 # standing height in pixels
const FACE_RIGHT := 58.0              # model yaw that faces screen-right
const TILT := 10.0                    # camera looks down a little
const AIM_ANGLES := [-60.0, -40.0, -20.0, 0.0, 20.0, 40.0, 60.0, 80.0]
const ARM_UP := "UpperArm.L"
const ARM_LOW := "LowerArm.L"
const HAND := "Middle1.L"

## name, source animation, frames, fps, loop, start..end of the clip (0..1)
const CLIPS := [
	["idle", "Idle", 12, 8, true, 0.0, 1.0],
	["walk", "Walk", 12, 14, true, 0.0, 1.0],
	["jump", "Jump", 6, 14, false, 0.0, 0.6],
	["air", "Jump_Idle", 6, 8, true, 0.0, 1.0],
	["land", "Jump_Land", 5, 14, false, 0.0, 1.0],
	["hit", "HitReact", 8, 14, false, 0.0, 1.0],
	["death", "Death", 14, 14, false, 0.0, 1.0],
	["cheer", "Yes", 12, 12, false, 0.0, 1.0],
	["shrug", "No", 12, 12, false, 0.0, 1.0],
	["wave", "Wave", 12, 12, false, 0.0, 1.0],
	["punch", "Punch", 8, 16, false, 0.0, 1.0],
	["duck", "Duck", 6, 12, false, 0.0, 1.0],
]
const TURN_FRAMES := 6

var out_dir := ""
var vp: SubViewport
var cam: Camera3D
var model: Node3D
var ap: AnimationPlayer
var skel: Skeleton3D
var jobs := []          # each: {name, i, anim, t, yaw, aim}
var meta := {"cell": [CELL.x, CELL.y], "pivot": [PIVOT.x, PIVOT.y], "anims": {}, "hand": [], "shoulder": [], "aim_angles": AIM_ANGLES}
var frame_no := 0
var wait := 0

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://death_bake"
	DirAccess.make_dir_recursive_absolute(out_dir)
	vp = SubViewport.new()
	vp.size = CELL * 2                 # render at 2x, shrink for clean edges
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.82, 0.95)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, 35, 0)
	key.light_energy = 1.25
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 200, 0)
	rim.light_energy = 0.6
	rim.light_color = Color(0.8, 0.85, 1.0)
	vp.add_child(rim)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)

	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(MODEL, st) != OK:
		push_error("cannot load " + MODEL)
		quit(1)
		return
	model = doc.generate_scene(st)
	vp.add_child(model)
	ap = model.find_children("*", "AnimationPlayer", true, false)[0]
	skel = model.find_children("*", "Skeleton3D", true, false)[0]
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name).begins_with("Weapon"):
			mi.visible = false
			continue
		for si in mi.mesh.get_surface_count():
			var mat: BaseMaterial3D = mi.get_active_material(si).duplicate()
			var img: Image = mat.albedo_texture.get_image()
			img.decompress()
			img.convert(Image.FORMAT_RGBA8)
			for t in ARMOUR_TEXELS:
				img.set_pixelv(t, KEY)
			mat.albedo_texture = ImageTexture.create_from_image(img)
			mi.set_surface_override_material(si, mat)
	_frame_camera()
	_plan()

## Ortho camera, tilted down, scaled so the standing body is BODY_PX tall,
## moved so the feet land on PIVOT.
func _frame_camera() -> void:
	var h := _body_height()
	var px_per_unit := BODY_PX / h
	cam.size = float(CELL.y) / px_per_unit
	cam.rotation_degrees = Vector3(-TILT, 0, 0)
	cam.position = Vector3(0, h * 0.5, 0) + cam.basis.z * 6.0
	meta["px_per_unit"] = px_per_unit

func _body_height() -> float:
	ap.play("Idle")
	ap.seek(0.0, true)
	var top := 0.0
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		if not mi.visible:
			continue
		var b: AABB = mi.global_transform * mi.get_aabb()
		top = maxf(top, b.end.y)
	return top

func _plan() -> void:
	for c in CLIPS:
		var start := jobs.size()
		for i in c[2]:
			var k := float(i) / float(c[2] if c[4] else max(c[2] - 1, 1))
			jobs.append({"anim": c[1], "k": lerpf(c[5], c[6], k), "yaw": FACE_RIGHT, "aim": null})
		meta["anims"][c[0]] = {"start": start, "count": c[2], "fps": c[3], "loop": c[4]}
	var s := jobs.size()
	for i in TURN_FRAMES:
		var k := float(i + 1) / float(TURN_FRAMES + 1)
		jobs.append({"anim": "Idle", "k": 0.0, "yaw": lerpf(FACE_RIGHT, -FACE_RIGHT, k), "aim": null})
	meta["anims"]["turn"] = {"start": s, "count": TURN_FRAMES, "fps": 18, "loop": false}
	for a in AIM_ANGLES.size():
		meta["anims"]["aim_%d" % a] = {"start": jobs.size(), "count": 1, "fps": 1, "loop": false}
		jobs.append({"anim": "Idle", "k": 0.0, "yaw": FACE_RIGHT, "aim": AIM_ANGLES[a]})

func _pose(j: Dictionary) -> void:
	ap.play(j["anim"])
	ap.seek(ap.current_animation_length * minf(j["k"], 0.999), true)
	ap.pause()
	model.rotation_degrees.y = j["yaw"]
	if j["aim"] != null:
		_point_arm(float(j["aim"]))

## Points the weapon arm along `deg` (0 = level, + = up) in the facing direction.
func _point_arm(deg: float) -> void:
	var up := skel.find_bone(ARM_UP)
	var low := skel.find_bone(ARM_LOW)
	if up < 0 or low < 0:
		return
	var face := (model.global_transform.basis * Vector3(0, 0, 1))
	face.y = 0
	face = face.normalized()
	var want_world := (face * cos(deg_to_rad(deg)) + Vector3.UP * sin(deg_to_rad(deg))).normalized()
	var skel_basis := skel.global_transform.basis
	var want := (skel_basis.inverse() * want_world).normalized()
	for b in [up, low]:
		var g: Transform3D = skel.get_bone_global_pose(b)
		var cur := g.basis.y.normalized()
		var q := Quaternion(cur, want)
		var new_basis := Basis(q) * g.basis
		var parent := skel.get_bone_parent(b)
		var pg: Basis = skel.get_bone_global_pose(parent).basis if parent >= 0 else Basis()
		skel.set_bone_pose_rotation(b, (pg.inverse() * new_basis).get_rotation_quaternion())

func _px(world: Vector3) -> Vector2:
	return cam.unproject_position(world) / 2.0

func _process(_dt: float) -> bool:
	if frame_no >= jobs.size():
		var f := FileAccess.open(out_dir.path_join("frames.json"), FileAccess.WRITE)
		f.store_string(JSON.stringify(meta, "\t"))
		f.close()
		print("baked %d frames" % jobs.size())
		return true
	if wait == 0:
		_pose(jobs[frame_no])
		if frame_no == 0:
			# move the camera so the idle feet sit exactly on PIVOT
			var feet := _px(model.global_position)
			var d: Vector2 = (PIVOT - feet) / float(meta["px_per_unit"])
			cam.position -= cam.basis.x * d.x - cam.basis.y * d.y
	wait += 1
	if jobs[frame_no]["aim"] != null:
		_point_arm(float(jobs[frame_no]["aim"]))
	if wait < 3:
		return false
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
	img.save_png(out_dir.path_join("f_%03d.png" % frame_no))
	var hb := skel.find_bone(HAND)
	var sb := skel.find_bone(ARM_UP)
	var hand := _px(skel.global_transform * skel.get_bone_global_pose(hb).origin) if hb >= 0 else PIVOT
	var sh := _px(skel.global_transform * skel.get_bone_global_pose(sb).origin) if sb >= 0 else PIVOT
	meta["hand"].append([snappedf(hand.x, 0.1), snappedf(hand.y, 0.1)])
	meta["shoulder"].append([snappedf(sh.x, 0.1), snappedf(sh.y, 0.1)])
	frame_no += 1
	wait = 0
	return false
