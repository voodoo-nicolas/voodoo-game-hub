extends SceneTree

## Water Flow leak check (2026-12-01): pours levels with a V of ink under the tap and
## after every frame checks each drop against every wall, glass side and ink line:
## a drop that switched sides of a segment between frames (while over its span) went
## THROUGH it. Prints crossings and the worst ms per frame.
##   godot --headless --path . --script res://tools/test_water_flow_leak.gd [first] [last]

const E = preload("res://scripts/games/water_flow/water_flow_engine.gd")

func _side(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := (p - a).dot(ab) / ab.length_squared()
	if t < 0.05 or t > 0.95:
		return 0.0
	return signf(ab.cross(p - a))

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		args = OS.get_cmdline_args().slice(OS.get_cmdline_args().find("--script") + 2)
	var first := int(args[0]) if args.size() > 0 else 0
	var last := int(args[1]) if args.size() > 1 else E.LEVELS.size() - 1
	var total := 0
	var worst_ms := 0.0
	for i in range(first, last + 1):
		var e = E.new()
		e.load_level(i)
		var t: Array = e.spec().tap
		var c := Vector2(float(t[0]), float(t[1]) + 200)
		e.add_line(PackedVector2Array([c + Vector2(-120, -80), c, c + Vector2(120, -80)]))
		e.pour()
		var segs: Array = e._all_segs()
		var crossed := 0
		var last_side := {}
		var last_n := 0
		var last_r := 0
		for f in 600:
			var t0 := Time.get_ticks_usec()
			e.step(1.0 / 60.0)
			worst_ms = maxf(worst_ms, (Time.get_ticks_usec() - t0) / 1000.0)
			if e.drops.size() != last_n or e.released != last_r:
				last_side = {}
			last_n = e.drops.size()
			last_r = e.released
			var now := {}
			for di in e.drops.size():
				var p: Vector2 = e.drops[di][0]
				for si in segs.size():
					var s := _side(p, segs[si][0], segs[si][1])
					var key: int = di * 1000 + si
					now[key] = s
					var was: float = last_side.get(key, 0.0)
					if s != 0.0 and was != 0.0 and s != was and absf(Geometry2D.get_closest_point_to_segment(p, segs[si][0], segs[si][1]).distance_to(p)) < 40.0:
						crossed += 1
			last_side = now
			if e.finished:
				break
		total += crossed
		print("level %d: crossings %d, in glass %d" % [i + 1, crossed, e.count_in_glass()])
	print("worst step %.1f ms  TOTAL CROSSINGS: %d" % [worst_ms, total])
	quit(1 if total > 0 else 0)
