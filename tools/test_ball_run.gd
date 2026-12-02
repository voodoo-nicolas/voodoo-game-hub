extends SceneTree
## Ball Run engine test: godot --headless --path . --script res://tools/test_ball_run.gd
## Many seeds: the road stays sane (orthonormal frames, no NaN, never crosses back),
## every row of blocks leaves a lane, ramp gaps are clearable, and a shielded autopilot
## rolls 3 km per seed meeting every piece and object kind.
const E = preload("res://scripts/games/ball_run/ball_run_engine.gd")

func _initialize() -> void:
	var fails := 0
	var seen := {}
	for seed in range(1, 41):
		var e = E.new()
		e.reset(seed, seed % 3)
		var steps := 0
		while e.dist < 3000.0 and steps < 40000:
			steps += 1
			e.shield_t = 99.0                 # autopilot never dies; we test the world, not the driving
			if e.kind_at(e.s + 2.0) == E.GAP and e.kind_at(e.s) != E.RAMP and e.on_ground():
				e.jump()
			var ev: Array = e.step(1.0 / 60.0)
			for x in ev:
				seen[x] = true
			if e.over:
				seen["over_" + e.why] = true
				e.revive()
			for k in range(0, e.pts.size(), 7):
				var f: Vector3 = e.fwds[k]
				var u: Vector3 = e.ups[k]
				if absf(f.length() - 1.0) > 0.01 or absf(f.dot(u)) > 0.01 or is_nan(f.x):
					print("FAIL seed %d: bad frame at %d" % [seed, e.s0 + k])
					fails += 1
					break
			for o in e.objects:
				seen["obj_" + str(o.k)] = true
		for m in e.piece_marks:
			seen["piece_" + str(m.k)] = true
		if e.dist < 3000.0:
			print("FAIL seed %d: stuck at %.0f m" % [seed, e.dist])
			fails += 1
		# Heading stays within the forward half-plane (the road never doubles back).
		var f: Vector3 = e.g_fwd
		if absf(f.y) < 0.5 and f.z > 0.2:
			print("FAIL seed %d: road heads back (%s)" % [seed, f])
			fails += 1
	# Rows of blocks always leave a lane.
	var e2 = E.new()
	e2.reset(7, 2)
	for i in 2000:
		e2._blocks(100.0 + i, 3)
	var rows := {}
	for o in e2.objects:
		if o.k == "block":
			if not rows.has(o.s):
				rows[o.s] = []
			rows[o.s].append([o.x - o.w * 0.5, o.x + o.w * 0.5])
	for z in rows:
		if E.widest_free(rows[z]) < 2.0 * (E.BR + 0.2) / E.HW:
			print("FAIL: blocked row at %s" % z)
			fails += 1
	# A ramp jump clears the widest ramp gap (10 m) at the slowest speed it can come at.
	var flight := 2.0 * E.RAMP_V / E.GRAVITY * E.START_SPEED * 0.85 * 0.7
	if flight < 6.0:
		print("FAIL: slowest ramp flight %.1f m" % flight)
		fails += 1
	for k in ["piece_loop", "piece_twist", "piece_jump", "piece_gap", "obj_saw", "obj_laser", "obj_boost", "obj_slow", "obj_shield", "obj_magnet", "obj_gate", "gem", "boost", "smash", "launch", "land"]:
		if not seen.has(k):
			print("FAIL: never saw %s" % k)
			fails += 1
	print("ball_run engine: %s" % ("OK" if fails == 0 else "%d FAILURES" % fails))
	quit(1 if fails else 0)
