extends SceneTree

## Mini Racers: is every course free? Shoots rays along the lane of every sample against all that was built (triangles,
## not collision shapes; loops left out: the track holds the car there) and lists what stands in the way of a car or of the camera behind it.
##   godot --headless --script res://tools/mini_racers_clear.gd -- 0-26

const Eng = preload("res://scripts/games/mini_racers/mini_racers_engine.gd")
const Tracks = preload("res://scripts/games/mini_racers/mini_racers_tracks.gd")
const World = preload("res://scripts/games/mini_racers/mini_racers_world.gd")

func _initialize() -> void:
	_run()

func _run() -> void:
	var a: PackedStringArray = (OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else "0-26").split("-")
	var w = World.new()
	root.add_child(w)
	await process_frame
	var bad := 0
	for ti in range(int(a[0]), int(a[a.size() - 1]) + 1):
		var e = Eng.new()
		e.setup(ti, 1, 1, false, 6, 7, {"rule": "race"})
		w.load_race(e)
		await process_frame
		var found := {}
		var shapes: Array = []
		for mi: Node in w.root.find_children("*", "", true, false):
			if mi is MeshInstance3D and mi.mesh != null and mi.is_visible_in_tree() and not _moves(mi, w):
				shapes.append([mi.global_transform, mi.mesh, _what(mi, w)])
		var tms := {}
		var t: Dictionary = e.track
		for s in shapes:
			var box: AABB = s[0] * (s[1] as Mesh).get_aabb()
			var inv: Transform3D = (s[0] as Transform3D).affine_inverse()
			for i in range(0, int(t.n), 2):
				if t.hole[i] == 1 or t.rail[i] != 0 or i == int(t.seam) or i + 2 == int(t.seam):
					continue
				var j: int = (i + 2) % int(t.n)
				var pi_: Vector3 = Tracks.at(t, i, 0.0)
				if not box.grow(9.0).has_point(pi_ + Vector3(0, 1.5, 0)):
					continue
				for d: float in [-5.0, -2.5, 0.0, 2.5, 5.0]:
					for h: float in [1.1, 2.6]:
						var p := Tracks.at(t, i, d) + Vector3(0, h, 0)
						var q := Tracks.at(t, j, d) + Vector3(0, h, 0)
						if absf(p.y - q.y) > 0.8 or not box.intersects_segment(p, q):
							continue
						if not tms.has(s[1]):
							tms[s[1]] = (s[1] as Mesh).generate_triangle_mesh()
						var tm: TriangleMesh = tms[s[1]]
						if tm != null and not tm.intersect_segment(inv * p, inv * q).is_empty():
							var at_: Vector3 = (s[0] as Transform3D) * (tm.intersect_segment(inv * p, inv * q).position as Vector3)
							var key := "%s at %d (%.0f %.1f %.0f, size %.1v)" % [s[2] if not str(s[2]).begins_with("@") else "", i, at_.x, at_.y, at_.z, box.size]
							found[key] = found.get(key, 0) + 1
		bad += found.size()
		print("%2d %-10s %s" % [ti, t.id, "free" if found.is_empty() else str(found)])
	print("BLOCKED PLACES: %d" % bad)
	quit()

func _moves(n: Node, w) -> bool:
	for kv in w.karts:
		if kv.is_ancestor_of(n):
			return true
	return w.critters.is_ancestor_of(n) or w.extras.is_ancestor_of(n) or "Shaft" in str(n.name)

func _what(n: GeometryInstance3D, w) -> String:
	for q in [["road", w.road_mat], ["lit", w.lit_mat], ["thing", w.thing_mat], ["plant", w.plant_mat], ["car", w.car_mat], ["glow", w.glow_mat], ["pad", w.pad_mat]]:
		if n.material_override == q[1]:
			return "%s:%s" % [q[0], n.name]
	return "?:" + n.name
