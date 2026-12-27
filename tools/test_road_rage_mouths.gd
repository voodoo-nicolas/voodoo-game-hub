extends SceneTree

## Road Rage: is there ground everywhere at the mouths of the shortcuts? (owner 2026-12-27: "the very beginning, where
## they meet the actual track, sometimes there the texture is missing"). Builds the road and the shortcuts of each track
## as the game does, then looks straight down on a grid over both ends of every shortcut, at the triangles themselves:
##   godot --headless --path . --script res://tools/test_road_rage_mouths.gd [-- --tracks=0-9]

const Engine_ = preload("res://scripts/games/road_rage/road_rage_engine.gd")
const World_ = preload("res://scripts/games/road_rage/road_rage_world.gd")
const Extras_ = preload("res://scripts/games/road_rage/road_rage_extras.gd")
const Tracks = preload("res://scripts/games/road_rage/road_rage_tracks.gd")

var fails := 0

func _initialize() -> void:
	await process_frame
	var first := 0
	var last := Tracks.count() - 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tracks="):
			first = int(a.get_slice("=", 1).get_slice("-", 0))
			last = mini(last, int(a.get_slice("=", 1).get_slice("-", 1)))
	for ti in range(first, last + 1):
		_track(ti)
	print("ROAD RAGE MOUTHS: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails > 0 else 0)

func _track(ti: int) -> void:
	var e = Engine_.new()
	e.setup(ti, 0, 1, true, 1, 7, {})
	var w = World_.new()
	root.add_child(w)
	w.engine = e
	w.track = e.track
	w._root = Node3D.new()
	w.add_child(w._root)
	w.pal = w._palette(str(e.track.theme))
	w.extras = Extras_.new()
	w.extras.prepare(w)
	w._root.add_child(w.extras)
	w._build_road()
	for c in e.track.cuts:
		w.extras._cut_road(c)
	var tris: Array = []       # [a, b, c] of everything that lies more or less flat
	for mi in w._root.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var arr: Array = mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ix = arr[Mesh.ARRAY_INDEX]
			var many: int = ix.size() if ix != null and ix.size() > 0 else v.size()
			for q in range(0, many - 2, 3):
				var a := v[ix[q]] if many != v.size() or (ix != null and ix.size() > 0) else v[q]
				var b := v[ix[q + 1]] if ix != null and ix.size() > 0 else v[q + 1]
				var c := v[ix[q + 2]] if ix != null and ix.size() > 0 else v[q + 2]
				if absf((b.x - a.x) * (c.z - a.z) - (c.x - a.x) * (b.z - a.z)) > 0.06:      # (not the tops of fence posts)
					tris.append([a, b, c])
	var tr: Dictionary = e.track
	var line := ""
	for ci in tr.cuts.size():
		var c: Dictionary = tr.cuts[ci]
		for end in [0, 1]:
			var got := _mouth(tr, c, end, tris)
			var ok: bool = got.holes == 0 and got.step < 0.3
			if not ok:
				fails += 1
			line += "  cut %d %s: %d of %d spots without ground, step %.2f m%s\n" % [ci, ["in", "out"][end], got.holes, got.spots, got.step, "" if ok else "   FAIL"]
	print(tr.id, " (", tr.edge, ")\n", line)
	w.free()

func _mouth(tr: Dictionary, c: Dictionary, end: int, tris: Array) -> Dictionary:
	var over: float = (float(tr.limit) if tr.edge == "grass" else float(tr.half)) + float(c.half) + 3.0
	var wide: float = float(c.half) + (0.8 if tr.edge == "grass" else -0.1)
	var js: Array = []
	var j := 0 if end == 0 else int(c.n) - 1
	while j >= 0 and j < int(c.n) and absf(c.md[j]) < over and int(c.m[j]) >= 0:
		js.append(j)
		j += 1 if end == 0 else -1
	var mid: Vector3 = c.pos[js[js.size() / 2]]
	var near := {}       # by square of 4 m
	var reach := js.size() * 1.2 + 8.0
	for t in tris:
		if absf(t[0].x - mid.x) < reach and absf(t[0].z - mid.z) < reach:
			pass
		elif maxf(t[0].x, maxf(t[1].x, t[2].x)) < mid.x - reach or minf(t[0].x, minf(t[1].x, t[2].x)) > mid.x + reach:
			continue
		elif maxf(t[0].z, maxf(t[1].z, t[2].z)) < mid.z - reach or minf(t[0].z, minf(t[1].z, t[2].z)) > mid.z + reach:
			continue
		var lo := Vector2(minf(t[0].x, minf(t[1].x, t[2].x)), minf(t[0].z, minf(t[1].z, t[2].z)))
		var hi := Vector2(maxf(t[0].x, maxf(t[1].x, t[2].x)), maxf(t[0].z, maxf(t[1].z, t[2].z)))
		for gx in range(int(floor(maxf(lo.x, mid.x - reach) / 4.0)), int(floor(minf(hi.x, mid.x + reach) / 4.0)) + 1):
			for gz in range(int(floor(maxf(lo.y, mid.z - reach) / 4.0)), int(floor(minf(hi.y, mid.z + reach) / 4.0)) + 1):
				var key := Vector2i(gx, gz)
				if not near.has(key):
					near[key] = []
				near[key].append(t)
	var bad := ""
	var at := ""
	var out := {"holes": 0, "spots": 0, "step": 0.0}
	for jj in js:
		for half_step in [0.0, 0.5]:
			var before := INF
			var d := -wide
			while d <= wide + 0.001:
				var p := Tracks.at_cut(c, minf(jj + half_step, int(c.n) - 1), d)
				# a few start on one side of the road and leave on the other: where they start there is only the road
				if absf(c.md[jj]) < float(tr.half) and c.md[jj] * c.md[int(c.a) if end == 0 else int(c.b)] < 0.0:
					break
				var top := -INF
				for t in near.get(Vector2i(int(floor(p.x / 4.0)), int(floor(p.z / 4.0))), []):
					var y := _y_at(t, p.x, p.z)
					if y > top and y < p.y + 1.3:
						top = y
				out.spots += 1
				if top < p.y - (1.0 if absf(d) < float(c.half) else 4.0):      # (outside its fence the land may lie lower)
					out.holes += 1
					if out.holes % 25 == 1 and bad.length() < 500:
						var all := []
						for t in near.get(Vector2i(int(floor(p.x / 4.0)), int(floor(p.z / 4.0))), []):
							var y := _y_at(t, p.x, p.z)
							if y > -INF:
								all.append(snappedf(y - p.y, 0.1))
						bad += "sample %.1f of %d, %.1f across, md %.1f: %s; " % [jj + half_step, c.n, d, c.md[jj], all]
					before = INF
				else:
					if before != INF and absf(d) < float(c.half) - 0.1 and absf(top - before) > out.step:
						out.step = absf(top - before)
						at = "step at sample %.1f of %d, %.1f across, md %.1f, %.1f and %.1f over its middle" % [jj + half_step, c.n, d, c.md[jj], before - p.y, top - p.y]
					before = top
				d += 0.35
	if out.step > 0.3:
		print("    ", at)
	if out.holes > 0:
		print("    e.g. ", bad)
	return out

func _y_at(t: Array, x: float, z: float) -> float:
	var a: Vector3 = t[0]
	var b: Vector3 = t[1]
	var c: Vector3 = t[2]
	var area := (b.x - a.x) * (c.z - a.z) - (c.x - a.x) * (b.z - a.z)
	var u := ((b.x - x) * (c.z - z) - (c.x - x) * (b.z - z)) / area
	var v := ((c.x - x) * (a.z - z) - (a.x - x) * (c.z - z)) / area
	var q := 1.0 - u - v
	if u < -0.0005 or v < -0.0005 or q < -0.0005:
		return -INF
	return a.y * u + b.y * v + c.y * q
