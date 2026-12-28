extends SceneTree

## Finds winding shortcuts and tunnels for Road Rage tracks that have none, and prints them for CUTS and TUNNELS in
## road_rage_tracks.gd (2026-12-28: the six round-5 tracks; the tools that found the earlier ones were not kept):
##   godot --headless --path . --script res://tools/find_road_rage_extras.gd -- <track number>[:<kind>] ...
## <kind>: what the first shortcut goes through ("cave", "ice", "tomb" ...); the others are open country. A third field
## (31:cave:2.0) = how many metres the road may climb over the 58 m at a mouth (1.1; more gives steps at the mouths, which
## test_road_rage_mouths.gd refuses over 0.3 m: it prints up to four, so that some may be dropped).
## A shortcut leaves and rejoins along the road, winds through one or two points of its own, bends no tighter than
## 17 m, keeps clear of every other stretch and of the other shortcuts, and saves a little (24-75 m on a short track,
## 60-190 m on a long one). A tunnel lies on a gentle bend, away from the start, the checkpoints, the shortcuts and
## every other stretch (room for the hill on top). Check what it prints with test_road_rage.gd -- --tracks / --cuts.

const Tracks = preload("res://scripts/games/road_rage/road_rage_tracks.gd")
const CELL := 24.0

var grid := {}

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var p := a.split(":")
		_search(int(p[0]), p[1] if p.size() > 1 else "", float(p[2]) if p.size() > 2 else 1.1)
	quit(0)

func _near(t: Dictionary, p: Vector2, need: float, skip_a: int = -1, skip_b: int = -1) -> bool:
	var c := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
	var r := int(ceil(need / CELL))
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			for i in grid.get(c + Vector2i(dx, dz), []):
				if skip_a >= 0 and i >= skip_a and i <= skip_b:
					continue
				var m: Vector3 = t.pos[i]
				if Vector2(m.x - p.x, m.z - p.y).length_squared() < need * need:
					return true
	return false

## The line a shortcut would take, as Tracks.cut() draws it, every 2 m (cheap: the full check comes after).
func _line(t: Dictionary, i0: int, i1: int, via: Array, k0: float, k1: float) -> PackedVector2Array:
	var p0: Vector3 = t.pos[i0]
	var p1: Vector3 = t.pos[i1]
	var s0 := signf((via[0] - Vector2(p0.x, p0.z)).dot(t.right[i0]))
	var s1 := signf((via[-1] - Vector2(p1.x, p1.z)).dot(t.right[i1]))
	p0 = Tracks.at(t, i0, s0 * float(t.half) * 0.55)
	p1 = Tracks.at(t, i1, s1 * float(t.half) * 0.55)
	var knots: Array[Vector2] = [Vector2(p0.x, p0.z)]
	knots.append_array(via)
	knots.append(Vector2(p1.x, p1.z))
	var out := PackedVector2Array()
	for k in knots.size() - 1:
		var ta: Vector2 = (t.dir[i0] * knots[0].distance_to(knots[1]) * k0) if k == 0 else (knots[k + 1] - knots[k - 1]) * 0.5
		var tb: Vector2 = (t.dir[i1] * knots[k + 1].distance_to(knots[k]) * k1) if k == knots.size() - 2 else (knots[k + 2] - knots[k]) * 0.5
		var per := maxi(8, int(knots[k].distance_to(knots[k + 1]) / 2.0))
		for j in range(0 if k == 0 else 1, per + 1):
			var u := j / float(per)
			var u2 := u * u
			var u3 := u2 * u
			out.append(knots[k] * (2.0 * u3 - 3.0 * u2 + 1.0) + ta * (u3 - 2.0 * u2 + u) + knots[k + 1] * (3.0 * u2 - 2.0 * u3) + tb * (u3 - u2))
	return out

func _search(ti: int, kind: String, slope: float) -> void:
	var t := Tracks.build(ti)
	var n: int = t.n
	var long: bool = t.long
	var lo := 60.0 if long else 24.0
	var hi := 190.0 if long else 75.0
	grid.clear()
	for i in n:
		var c := Vector2i(floori(t.pos[i].x / CELL), floori(t.pos[i].z / CELL))
		if not grid.has(c):
			grid[c] = []
		grid[c].append(i)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7000 + ti
	var need: float = float(t.limit) + Tracks.CUT_HALF + 3.0
	var found: Array = []
	var tries := 0
	var has: bool = not t.cuts.is_empty()      # it has its shortcuts already: only tunnels are looked for
	while not has and tries < 60000 and found.size() < 400:
		tries += 1
		var i0 := rng.randi_range(40, n - 140)
		var span := rng.randi_range(70, 420 if long else 260)
		var i1 := i0 + span
		if i1 > n - 40:
			continue
		# level road at both mouths (on a slope the side road meets the bank with a step: test_road_rage_mouths.gd),
		# and no tunnel near them
		if absf(t.pos[i0 + 25].y - t.pos[i0 - 4].y) > slope or absf(t.pos[i1 + 4].y - t.pos[i1 - 25].y) > slope:
			continue
		var in_tunnel := false
		for q in t.tunnels:
			for m in [i0, i1]:
				if m >= int(q.a) - 40 and m <= int(q.b) + 40:
					in_tunnel = true
		if in_tunnel:
			continue
		var a := Vector2(t.pos[i0].x, t.pos[i0].z)
		var b := Vector2(t.pos[i1].x, t.pos[i1].z)
		var chord := a.distance_to(b)
		var road := span * float(t.step)
		if chord < 60.0 or road - chord < lo * 1.15 or absf(t.pos[i0].y - t.pos[i1].y) > chord * 0.12:
			continue
		var via: Array = []
		var count := 1 if rng.randf() < 0.5 else 2
		var nrm := (b - a).normalized().orthogonal() * (1.0 if rng.randf() < 0.5 else -1.0)
		for k in count:
			var u := (k + 1.0) / (count + 1.0) + rng.randf_range(-0.1, 0.1)
			via.append(a.lerp(b, u) + nrm * rng.randf_range(-0.1, 0.45) * chord + (b - a).normalized() * rng.randf_range(-12.0, 12.0))
		var k0 := snappedf(rng.randf_range(0.6, 1.2), 0.01)
		var k1 := snappedf(rng.randf_range(0.6, 1.2), 0.01)
		var line := _line(t, i0, i1, via, k0, k1)
		var length := 0.0
		var worst := 0.0
		var ok := true
		var off := 0
		for j in range(1, line.size()):
			length += line[j].distance_to(line[j - 1])
		if road - length < lo or road - length > hi or length < (150.0 if long else 90.0):
			continue
		for j in range(2, line.size() - 2):
			var d0 := (line[j] - line[j - 2]).normalized()
			var d1 := (line[j + 2] - line[j]).normalized()
			worst = maxf(worst, absf(d0.angle_to(d1)) / maxf(line[j + 2].distance_to(line[j - 2]) * 0.5, 0.01))
		if worst > 1.0 / 19.0:
			continue
		# clear of every stretch but the two it joins; near its own mouths the road is its own
		for j in range(0, line.size(), 2):
			var from_end := minf(j, line.size() - 1 - j) * 2.0
			if from_end < 46.0:
				if _near(t, line[j], need, i0 - 30, i0 + 40) or _near(t, line[j], need, i1 - 40, i1 + 30):
					pass
				if _near_but(t, line[j], need, i0, i1):
					ok = false
					break
			elif _near(t, line[j], need):
				ok = false
				break
			elif _by_tunnel(t, line[j]):
				ok = false
				break
			else:
				off += 1
		if not ok or off < 20:
			continue
		var c := [snappedf(float(i0) / n, 0.0001), snappedf(float(i1) / n, 0.0001), k0, k1, [], ""]
		for v in via:
			c[4].append([snappedf(v.x / Tracks.SCALE, 0.1), snappedf(v.y / Tracks.SCALE, 0.1)])
		# the real thing, as the game builds it
		var q := Tracks.cut(t, c)
		var saved: float = float(q.span) * float(t.step) - float(q.length)
		var w2 := 0.0
		for j in int(q.n):
			w2 = maxf(w2, absf(q.curv[j]))
		if saved < lo or saved > hi or w2 > 1.0 / 17.0 or int(q.b) - int(q.a) < 30:
			continue
		var steep := 0.0
		for j in range(1, int(q.n)):
			steep = maxf(steep, absf(q.pos[j].y - q.pos[j - 1].y) / float(q.step))
		if steep > 0.22:
			continue
		found.append({"score": 100.0 - w2 * 500.0 - absf(saved - (lo + hi) * 0.5) * 0.25 + minf(length, 320.0) * 0.08 - steep * 80.0, "c": c, "q": q, "saved": saved})
	found.sort_custom(func(x, y): return x.score > y.score)
	var keep: Array = []
	for f in found:
		var ok := true
		for g in keep:
			if f.c[0] < g.c[1] + 0.05 and g.c[0] < f.c[1] + 0.05:
				ok = false
				break
			for j in range(0, int(f.q.n), 3):
				for j2 in range(0, int(g.q.n), 3):
					if Vector2(f.q.pos[j].x - g.q.pos[j2].x, f.q.pos[j].z - g.q.pos[j2].z).length() < 30.0:
						ok = false
						break
				if not ok:
					break
			if not ok:
				break
		if ok:
			keep.append(f)
		if keep.size() >= 4:      # one or two to spare: the mouth test may refuse some
			break
	var txt: Array = []
	for k in keep.size():
		var c: Array = keep[k].c
		c[5] = kind if k == 0 else ""
		txt.append("[%s, %s, %s, %s, %s, \"%s\"]" % [c[0], c[1], c[2], c[3], str(c[4]), c[5]])
	if has:
		for q in t.cuts:
			keep.append({"q": q, "c": [], "saved": 0.0})
	else:
		print("CUT \t\"%s\": [%s],   # %d found in %d tries; saves %s m" % [t.id, ", ".join(txt), found.size(), tries, str(keep.map(func(f): return int(f.saved)))])

	# ---- tunnels
	var cand: Array = _tunnels(t, keep, 85 if long else 64, 70.0)
	if cand.is_empty():      # a track of hairpins: a shorter one on a tighter bend
		cand = _tunnels(t, keep, 46, 42.0)
	cand.sort_custom(func(x, y): return x[0] < y[0])
	var tun: Array = []
	for c in cand:
		var ok := true
		for g in tun:
			if absi(int(c[1]) - int(g[1])) < n / 6:
				ok = false
		if ok:
			tun.append(c)
		if tun.size() >= (3 if long else 1):
			break
	tun.sort_custom(func(x, y): return x[1] < y[1])
	print("TUN \t\"%s\": [%s],   # of %d places" % [t.id, ", ".join(tun.map(func(c): return "[%s, %s]" % [snappedf((float(c[1]) + 0.5) / n, 0.0001), snappedf((float(c[2]) + 0.5) / n, 0.0001)])), cand.size()])

## Near a stretch other than the road between the two mouths' own neighbourhoods?
func _near_but(t: Dictionary, p: Vector2, need: float, i0: int, i1: int) -> bool:
	var c := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
	var r := int(ceil(need / CELL))
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			for i in grid.get(c + Vector2i(dx, dz), []):
				if (i >= i0 - 30 and i <= i0 + 45) or (i >= i1 - 45 and i <= i1 + 30):
					continue
				var m: Vector3 = t.pos[i]
				if Vector2(m.x - p.x, m.z - p.y).length_squared() < need * need:
					return true
	return false

## Near any sample outside a..b?
func _near_out(t: Dictionary, p: Vector2, need: float, a: int, b: int) -> bool:
	return _near(t, p, need, a, b)

func _tunnels(t: Dictionary, keep: Array, len_: int, bend: float) -> Array:
	var n: int = t.n
	var cand: Array = []
	for a in range(70, n - len_ - 30, 4):
		var b := a + len_
		var worst := 0.0
		for i in range(a - 6, b + 7):
			worst = maxf(worst, absf(t.curv[i]))
		if worst > 1.0 / bend or absf(t.pos[a].y - t.pos[b].y) > 5.0:
			continue
		var ok := true
		for c in t.checks:
			if int(c) >= a - 8 and int(c) <= b + 8:
				ok = false
		for f in keep:
			for m in [int(f.q.i0), int(f.q.i1)]:
				if m >= a - 30 and m <= b + 30:
					ok = false
			if ok:
				for j in range(0, int(f.q.n), 2):
					if _near(t, Vector2(f.q.pos[j].x, f.q.pos[j].z), 34.0, a, b) != _near(t, Vector2(f.q.pos[j].x, f.q.pos[j].z), 34.0):
						ok = false
						break
		if not ok:
			continue
		for i in range(a, b + 1, 3):
			if _near_out(t, Vector2(t.pos[i].x, t.pos[i].z), 20.0 + float(t.half) * 2.0, a - 25, b + 25):
				ok = false
				break
		if ok:
			cand.append([worst, a, b])
	return cand

## Within 40 m of a tunnel (the hill over it)?
func _by_tunnel(t: Dictionary, p: Vector2) -> bool:
	for q in t.tunnels:
		for i in range(int(q.a), int(q.b) + 1, 4):
			if Vector2(t.pos[i].x - p.x, t.pos[i].z - p.y).length() < 40.0:
				return true
	return false
