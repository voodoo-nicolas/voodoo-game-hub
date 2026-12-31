extends SceneTree
## Ball Run fairness test: godot --headless --path . --script res://tools/test_ball_run_bot.gd
## A human-speed bot (sideways at most BOT_RATE road-halves a second, looks ahead 1.2 s,
## jumps gaps, lasers and hazards it can't steer round) rolls RUN_M metres on many seeds.
## Prints hits per 100 m in each district; fails if any district is much harder than the
## rest or a stretch packs hazards closer than MIN_GAP_S seconds apart (owner 2026-12-12:
## "the red lines near 1 km, how do you pass it?").
const E = preload("res://scripts/games/ball_run/ball_run_engine.gd")
const SEEDS := 24
const RUN_M := 8000.0   # through all 16 levels
const BOT_RATE := 3.2
const MAX_HITS_100M := 1.0
const MIN_GAP_S := 0.45      # hazards closer in time than this count as "too tight"
const MAX_TIGHT := 0.08      # share of hazard gaps allowed to be that tight
const REACT := 0.3          # seconds between seeing something and the thumb moving

func _cost(e, cand: float) -> float:
	var c := absf(cand - e.x) * 0.05
	for o in e.objects:
		if o.hit:
			continue
		var dz: float = float(o.s) - e.s
		if dz < -0.3:
			continue
		if dz > e.speed * 1.2:
			break
		var t: float = maxf(0.0, dz) / maxf(e.speed, 1.0)
		var bx: float = move_toward(e.x, cand, BOT_RATE * t)
		match str(o.k):
			"block":
				if absf(float(o.x) - bx) < float(o.w) * 0.5 + E.BR / E.HW + 0.08:
					c += 10.0 / (0.2 + t)
			"saw":
				var save: float = e.clock
				e.clock += t
				var sx: float = e.saw_x(o)
				e.clock = save
				if absf(sx - bx) * E.HW < 0.5 + E.BR + 0.15:
					c += 10.0 / (0.2 + t)
			"slow":
				if absf(float(o.x) - bx) * E.HW < 0.9:
					c += 1.0
			"gem", "boost", "shield", "magnet":
				if absf(float(o.x) - bx) * E.HW < 0.6:
					c -= 0.3
			"orb":
				if absf(float(o.x) - bx) * E.HW < 0.6:
					c -= 2.0
	return c

func _danger_now(e) -> bool:
	# Something within a short hop that steering can't avoid.
	for o in e.objects:
		if o.hit:
			continue
		var dz: float = float(o.s) - e.s
		if dz < 0.0:
			continue
		var t: float = dz / maxf(e.speed, 1.0) - REACT
		if t < 0.0:
			continue
		if t > 0.22:
			break
		match str(o.k):
			"laser":
				var save: float = e.clock
				e.clock += t
				var on: bool = e.laser_on(o)
				e.clock = save
				if on:
					return true
			"block":
				if absf(float(o.x) - e.x) < float(o.w) * 0.5 + E.BR / E.HW:
					return true
			"saw":
				var save2: float = e.clock
				e.clock += t
				var sx: float = e.saw_x(o)
				e.clock = save2
				if absf(sx - e.x) * E.HW < 0.5 + E.BR:
					return true
			"gate":
				if int(o.col) != e.color:
					return false
	return false

func _one(n: int, res: Array) -> void:
	var hits := {}
	var metres := {}
	var tight := {}
	var gaps := {}
	for seed in range(n + 1, n + 2):
		var e = E.new()
		e.reset(seed, 1)
		var steps := 0
		var last_haz := -1.0
		var seen := {}
		var plan: Array = []     # targets decided REACT seconds ago
		var jumps: Array = []    # frames until a decided jump happens
		while e.dist < RUN_M and steps < 60 * 700:
			steps += 1
			var best: float = e.x
			var bc: float = INF
			for k in 17:
				var cand := -0.8 + k * 0.1
				var c: float = _cost(e, cand)
				if c < bc:
					bc = c
					best = cand
			plan.append(best)
			var act: float = plan.pop_front() if plan.size() > int(REACT * 60.0) else e.x
			e.steer(move_toward(e.x, act, BOT_RATE / 60.0))
			var gap_ahead: bool = e.kind_at(e.s + e.speed * (0.12 + REACT)) == E.GAP and e.kind_at(e.s + e.speed * REACT) != E.RAMP
			if (gap_ahead or _danger_now(e)) and jumps.is_empty():
				jumps.append(int(REACT * 60.0))
			for i in jumps.size():
				jumps[i] -= 1
			if not jumps.is_empty() and jumps[0] <= 0:
				jumps.pop_front()
				e.jump()
			var z: int = E.zone_at(e.dist)
			for o in e.objects:
				var dzh: float = float(o.s) - e.s
				if dzh > 0.5:
					break
				if dzh < 0.0 and not seen.has(o.id) and str(o.k) in ["block", "saw", "laser"]:
					seen[o.id] = true
					if last_haz >= 0.0 and float(o.s) > last_haz + 0.01:
						var gt: float = (float(o.s) - last_haz) / maxf(e.speed, 1.0)
						gaps[z] = int(gaps.get(z, 0)) + 1
						if gt < MIN_GAP_S:
							tight[z] = int(tight.get(z, 0)) + 1
					last_haz = float(o.s)
			var before: float = e.dist
			var ev: Array = e.step(1.0 / 60.0)
			metres[z] = float(metres.get(z, 0.0)) + (e.dist - before)
			for x in ev:
				if x in ["hurt", "crash", "fall"]:
					hits[z] = int(hits.get(z, 0)) + 1
			if e.over:
				e.revive()
	res[n] = [hits, metres, tight, gaps]

func _initialize() -> void:
	var hits := {}
	var metres := {}
	var fails := 0
	var tight := {}
	var gaps := {}
	var res: Array = []
	res.resize(SEEDS)
	# (A thread for each road: they share the processor's cores.)
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_one.bind(res), SEEDS, -1, true))
	for r in res:
		if r == null:
			print("FAIL: a run did not finish")
			fails += 1
			continue
		for pair in [[hits, r[0]], [metres, r[1]], [tight, r[2]], [gaps, r[3]]]:
			for z in pair[1]:
				pair[0][z] = pair[0].get(z, 0) + pair[1][z]
		# Hazard spacing in time: no two hazards closer than MIN_GAP_S at the speed you meet them.
	var worst := 0.0
	for z in E.ZONES.size():
		if float(metres.get(z, 0.0)) < 200.0:
			continue
		var per: float = float(hits.get(z, 0)) / float(metres[z]) * 100.0
		worst = maxf(worst, per)
		var tf: float = float(tight.get(z, 0)) / maxf(1.0, float(gaps.get(z, 0)))
		print("%-16s %6.0f m  hits/100 m %.2f  hazards %d, %.0f%% under %.2f s apart" % [E.ZONES[z].name, metres[z], per, int(gaps.get(z, 0)), tf * 100.0, MIN_GAP_S])
		if tf > MAX_TIGHT:
			print("FAIL: %s packs hazards too tight" % E.ZONES[z].name)
			fails += 1
		if per > MAX_HITS_100M:
			print("FAIL: %s is too hard for a human-speed bot" % E.ZONES[z].name)
			fails += 1
	print("ball_run bot: %s (worst %.2f hits / 100 m)" % ["OK" if fails == 0 else "%d FAILURES" % fails, worst])
	quit(1 if fails else 0)
