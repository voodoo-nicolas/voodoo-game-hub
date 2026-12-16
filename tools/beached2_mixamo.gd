extends SceneTree
## Beached 2: bakes the owner's Mixamo clips (D:/Dev/3d/mixamo, copied to games/beached2/_mixsrc/ and imported)
## into ONE animation library for the "Woman Model" castaway (games/beached2/models/mix/woman.glb).
##   godot --headless --path . --script res://tools/beached2_mixamo.gd -- inspect
##   godot --headless --path . --script res://tools/beached2_mixamo.gd -- bake
## The library (games/beached2/models/mix/mixamo.res) is NOT committed: Adobe lets Mixamo clips ship inside a
## game, not be handed out as files (docs/claude/beached2.md). Only rotations are kept, plus the hips' height.

const SRC := "res://games/beached2/_mixsrc/"
const WOMAN := "res://games/beached2/models/mix/woman.glb"
const OUT := "res://games/beached2/models/mix/mixamo.res"
## Clips that travel: the hips stay over one spot (the game moves her).
const IN_PLACE := ["Walking", "Running", "Injured_Run", "Drunk_Walk", "Drunk_Run_Backward", "Crawling", "Swimming",
	"Swimming_To_Edge", "Drunk_Walking_Turn", "Jumping"]

func _find_skel(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var s := _find_skel(c)
		if s:
			return s
	return null

func _find_ap(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var s := _find_ap(c)
		if s:
			return s
	return null

## "mixamorig:LeftArm_09" / "mixamorig_LeftArm" -> "LeftArm"
static func plain(bone: String) -> String:
	var b := bone
	for pre in ["mixamorig:", "mixamorig_", "mixamorig"]:
		if b.begins_with(pre):
			b = b.substr(pre.length())
			break
	var i := b.rfind("_")
	if i > 0 and b.substr(i + 1).is_valid_int():
		b = b.substr(0, i)
	return b

func _initialize() -> void:
	var mode: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "inspect"
	var woman: Node = load(WOMAN).instantiate()
	var ws := _find_skel(woman)
	var of_plain := {}
	for i in ws.get_bone_count():
		of_plain[plain(ws.get_bone_name(i))] = i
	var whips: int = of_plain.get("Hips", -1)
	var wh: float = ws.get_bone_rest(whips).origin.length()
	if mode == "inspect":
		print("WOMAN skel path: ", woman.get_path_to(ws), " bones ", ws.get_bone_count(), " hips rest ", ws.get_bone_rest(whips))
		print("WOMAN skel global: ", ws.transform, " parent chain:")
		var p: Node = ws
		while p != null and p != woman:
			print("   ", p.name, " ", (p as Node3D).transform if p is Node3D else "")
			p = p.get_parent()
		for mi in woman.find_children("*", "MeshInstance3D", true, false):
			print("WOMAN mesh ", mi.name, " aabb ", mi.get_aabb(), " surf ", mi.mesh.get_surface_count())
		for b in ["Hips", "Spine", "LeftArm", "LeftUpLeg", "Head"]:
			print("WOMAN rest ", b, " ", ws.get_bone_rest(of_plain[b]).basis.get_rotation_quaternion(), " ", ws.get_bone_rest(of_plain[b]).origin)
		var wap := _find_ap(woman)
		if wap:
			print("WOMAN anims ", wap.get_animation_list())
	var lib := AnimationLibrary.new()
	var dir := DirAccess.open(SRC)
	var names: Array = []
	for f in dir.get_files():
		if f.ends_with(".fbx"):
			names.append(f.get_basename())
	names.sort()
	var first := true
	for nm in names:
		var res = load(SRC + nm + ".fbx")
		if res == null:
			print("MIX skip (not imported): ", nm)
			continue
		var sc: Node = res.instantiate()
		var ap := _find_ap(sc)
		var sk := _find_skel(sc)
		if ap == null or sk == null:
			print("MIX skip (no animation): ", nm)
			sc.free()
			continue
		var best: Animation = null
		for an in ap.get_animation_list():
			var a: Animation = ap.get_animation(an)
			if best == null or a.length > best.length:
				best = a
		var ships := -1
		for i in sk.get_bone_count():
			if plain(sk.get_bone_name(i)) == "Hips":
				ships = i
		var sh: float = sk.get_bone_rest(ships).origin.length()
		if mode == "inspect" and first:
			first = false
			print("FBX ", nm, " skel bones ", sk.get_bone_count(), " hips rest ", sk.get_bone_rest(ships), " anims ", ap.get_animation_list())
			for b in ["Hips", "Spine", "LeftArm", "LeftUpLeg", "Head"]:
				for i in sk.get_bone_count():
					if plain(sk.get_bone_name(i)) == b:
						print("FBX rest ", b, " ", sk.get_bone_rest(i).basis.get_rotation_quaternion(), " ", sk.get_bone_rest(i).origin)
			for t in mini(best.get_track_count(), 6):
				print("FBX track ", best.track_get_path(t), " type ", best.track_get_type(t), " keys ", best.track_get_key_count(t))
		var out := Animation.new()
		out.length = best.length
		var k := 1.0 if sh < 0.0001 else wh / sh
		for t in best.get_track_count():
			var path := str(best.track_get_path(t))
			var bone := plain(path.get_slice(":", path.get_slice_count(":") - 1))
			if not of_plain.has(bone):
				continue
			var ty := best.track_get_type(t)
			var is_hips := bone == "Hips"
			if ty == Animation.TYPE_ROTATION_3D:
				var nt := out.add_track(Animation.TYPE_ROTATION_3D)
				out.track_set_path(nt, "Skeleton3D:" + ws.get_bone_name(of_plain[bone]))
				for i in best.track_get_key_count(t):
					out.rotation_track_insert_key(nt, best.track_get_key_time(t, i), best.track_get_key_value(t, i))
			elif ty == Animation.TYPE_POSITION_3D and is_hips:
				var nt2 := out.add_track(Animation.TYPE_POSITION_3D)
				out.track_set_path(nt2, "Skeleton3D:" + ws.get_bone_name(of_plain[bone]))
				var p0: Vector3 = best.track_get_key_value(t, 0)
				for i in best.track_get_key_count(t):
					var v: Vector3 = best.track_get_key_value(t, i)
					if nm in IN_PLACE:
						v = Vector3(p0.x, v.y, p0.z)
					out.position_track_insert_key(nt2, best.track_get_key_time(t, i), v * k)
		# precision is a number of decimals (an int): 0.002 became 0 and froze every clip flat (2026-12-15)
		out.optimize(0.01, 0.01, 3)
		lib.add_animation(nm, out)
		if mode == "inspect":
			print("MIX ", nm, "  ", snappedf(out.length, 0.01), " s  tracks ", out.get_track_count())
		sc.free()
	if mode == "bake":
		var err := ResourceSaver.save(lib, OUT, ResourceSaver.FLAG_COMPRESS)
		print("MIX saved ", OUT, " err ", err, " clips ", lib.get_animation_list().size(), " hips scale ", wh, "/")
	woman.free()
	quit()
