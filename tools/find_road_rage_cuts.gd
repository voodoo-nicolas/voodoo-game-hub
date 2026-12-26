extends SceneTree

## Finds places for Road Rage's hidden shortcuts and prints them for CUTS in road_rage_tracks.gd:
##   godot --headless --path . --script res://tools/find_road_rage_cuts.gd -- 0 1 2 ...   (track numbers)
## A cut leaves and rejoins the road along its own direction, bends no tighter than 13 m, stays clear of every
## other stretch, and saves a little (not a lot): 24-75 m on a short track, 60-190 m on a long one.

const Tracks = preload("res://scripts/games/road_rage/road_rage_tracks.gd")

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		_search(int(a))
	quit(0)

func _search(ti: int) -> void:
	var t := Tracks.build(ti)
	var n: int = t.n
	var long: bool = t.long
	var lo := 60.0 if long else 24.0
	var hi := 190.0 if long else 75.0
	var found: Array = []
	var grid := 22 if long else 4
	for i0 in range(24, n - 60, grid):
		for span in range(24, 170 if long else 95, 14 if long else 4):
			var i1: int = i0 + span
			if i1 > n - 24:
				break
			var p0: Vector3 = t.pos[i0]
			var p1: Vector3 = t.pos[i1]
			var chord := Vector2(p1.x - p0.x, p1.z - p0.z).length()
			if span * float(t.step) - chord < lo or span * float(t.step) - chord > hi * 1.6 or chord < 34.0:
				continue
			for k in ([[1.0, 1.0], [0.7, 0.7]] if long else [[0.5, 0.5], [0.8, 0.8], [1.15, 1.15], [0.5, 1.0], [1.0, 0.5]]):
				var s := _score(t, [float(i0) / n, float(i1) / n, k[0], k[1]], lo, hi)
				if s > 0.0:
					found.append([s, snappedf(float(i0) / n, 0.0001), snappedf(float(i1) / n, 0.0001), k[0], k[1]])
	found.sort_custom(func(a, b): return a[0] > b[0])
	var keep: Array = []
	for f in found:
		var ok := true
		for g in keep:
			if f[1] < g[2] + 0.04 and g[1] < f[2] + 0.04:
				ok = false
		if ok:
			keep.append(f)
		if keep.size() >= (3 if long else 1):
			break
	var txt: Array = []
	for f in keep:
		txt.append("[%s, %s, %s, %s]" % [f[1], f[2], f[3], f[4]])
	print("CUT \t\"%s\": [%s],   # best score %s of %d" % [t.id, ", ".join(txt), str(keep[0][0]) if not keep.is_empty() else "-", found.size()])

func _score(t: Dictionary, c: Array, lo: float, hi: float) -> float:
	var q := Tracks.cut(t, c)
	var saved: float = float(q.span) * float(t.step) - float(q.length)
	if saved < lo or saved > hi or int(q.b) - int(q.a) < 8:
		return -1.0
	var worst := 0.0
	for j in int(q.n):
		worst = maxf(worst, absf(q.curv[j]))
	if worst > 1.0 / 13.0:
		return -1.0
	# once it has left, it may not come near the road again until its other mouth
	var j0 := -1
	var j1 := -1
	for j in int(q.n):
		if int(q.m[j]) < 0:
			if j0 < 0:
				j0 = j
			j1 = j
	if j0 < 0 or j1 - j0 < 4:
		return -1.0
	var need: float = float(t.limit) + float(q.half) + 1.0
	for j in range(j0, j1 + 1, 2):
		var p: Vector3 = q.pos[j]
		for i in range(0, t.n, 2):
			var m: Vector3 = t.pos[i]
			if Vector2(m.x - p.x, m.z - p.z).length_squared() < need * need:
				return -1.0
	var climb := absf((q.pos[0] as Vector3).y - (q.pos[-1] as Vector3).y) / float(q.length)
	if climb > 0.2:
		return -1.0
	return 100.0 - worst * 400.0 - absf(saved - (lo + hi) * 0.5) * 0.4 - climb * 60.0
