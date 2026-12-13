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
			seen["piece_" + e.last_piece] = true
			# Street level and Underground: the road stays at street height (ramps and loops
			# rise above it, nothing sinks under), tunnels only where there is a street.
			if steps % 120 == 0:
				for k2 in range(0, e.pts.size(), 3):
					var gy: float = e.gys[k2]
					if gy > -1.0e8:
						seen["street"] = true
						if (e.pts[k2] as Vector3).y < gy - 0.3:
							print("FAIL seed %d: road %.2f m under the street at %d" % [seed, gy - (e.pts[k2] as Vector3).y, e.s0 + k2])
							fails += 1
							break
					if e.tubes[k2] > 0:
						seen["tube_%d" % e.tubes[k2]] = true
						if gy < -1.0e8 or absf((e.ups[k2] as Vector3).y) < 0.98:
							print("FAIL seed %d: tunnel on tilted or flying road at %d" % [seed, e.s0 + k2])
							fails += 1
							break
			# Owner 2026-12-12: hazards a full jump apart, none just before a gap, none on
			# the landing after a loop / twist / jump (checked on the road already laid).
			if steps % 120 == 0:
				var prev := -1000.0
				for o in e.objects:
					if not (str(o.k) in ["block", "saw", "laser", "gate"]):
						continue
					var hz: float = float(o.s)
					var need: float = E.speed_at(hz) * E.HAZARD_GAP_S
					if hz - prev > 0.01 and hz - prev < need * 0.98:
						print("FAIL seed %d: hazards %.1f m apart at %.0f (need %.1f)" % [seed, hz - prev, hz, need])
						fails += 1
					prev = hz
					if hz + need < e.last_s() - 40.0:
						var at := hz
						while at < hz + need * 0.95:
							if e.kind_at(at) == E.GAP:
								print("FAIL seed %d: %s %.1f m before a gap at %.0f" % [seed, o.k, at - hz, hz])
								fails += 1
								break
							at += 1.0
					for m in e.piece_marks:
						var out: float = float(m.s) + float(m.len)
						if hz > float(m.s) + 1.0 and hz < out + 9.5 and not (str(o.k) == "gate"):
							print("FAIL seed %d: %s on / right after a %s at %.0f" % [seed, o.k, m.k, hz])
							fails += 1
		for m in e.piece_marks:
			seen["piece_" + str(m.k)] = true
		if e.dist < 3000.0:
			print("FAIL seed %d: stuck at %.0f m" % [seed, e.dist])
			fails += 1
		# Heading stays within the forward half-plane (the road never doubles back).
		var f: Vector3 = e.g_fwd
		# (Mid-loop or mid-helix the road points back on purpose: judge only between pieces.)
		if absf(f.y) < 0.5 and f.z > 0.2 and not (e.last_piece in E.SPECIALS and not e.steps.is_empty()):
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
	# A ramp jump clears the widest ramp gap (7 m) at the slowest speed it can come at:
	# ramps start at 150 m, a speed trap takes 30% off. (Was START_SPEED * 0.85 * 0.7 vs 6 m:
	# stale since the 2026-12-02 one-mode speeds.)
	var flight: float = 2.0 * E.RAMP_V / E.GRAVITY * E.speed_at(150.0) * 0.7
	if flight < 7.0:
		print("FAIL: slowest ramp flight %.1f m" % flight)
		fails += 1
	for k in ["street", "tube_1", "tube_2", "piece_bend", "piece_sbend", "piece_loop", "piece_twist", "piece_cork", "piece_helix", "piece_twist2", "piece_loop2", "checkpoint", "piece_jump", "piece_gap", "obj_saw", "obj_laser", "obj_boost", "obj_slow", "obj_shield", "obj_magnet", "obj_gate", "gem", "boost", "smash", "launch", "land"]:
		if not seen.has(k):
			print("FAIL: never saw %s" % k)
			fails += 1
	print("ball_run engine: %s" % ("OK" if fails == 0 else "%d FAILURES" % fails))
	quit(1 if fails else 0)

