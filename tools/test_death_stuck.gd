extends SceneTree
## DEATH: a thrown skeleton that can't settle never blocks the match (owner bug 2026-12-15, pack v2:
## "he's just spinning, clockwise... it never ends. the turn doesn't end"). Builds the trap on purpose:
## a shaft narrower than a skeleton, the skeleton dropped in. The turn must end, the skeleton must be
## down (landed for the view), and stay down until the ground changes. Run:
##   godot --headless --path . --script res://tools/test_death_stuck.gd

const Engine_ = preload("res://scripts/games/death/death_engine.gd")

var fails := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL ", what)

## A solid block with a shaft 10 px wide (a skeleton is 14 across) from y0 down 120 px.
func _trap(e, at: Vector2) -> void:
	e.terrain.fill_rect(Rect2(at + Vector2(-60, -10), Vector2(120, 200)), 0)
	for k in 24:
		e.terrain.carve(at + Vector2(0, k * 5.0), 5.0)

func _initialize() -> void:
	for variant in 3:
		var e = Engine_.new()
		check(e.new_match(0, [{"cpu": 0}, {"cpu": 0}], 2, 3, 99, {"crates": false}), "new match")
		var at := Vector2(1000, 300)
		_trap(e, at)
		var i: int = e.active
		var u: Dictionary = e.units[i]
		u["pos"] = at + Vector2(0, 12 + variant * 20)
		u["air"] = true
		u["vel"] = Vector2([0.0, 180.0, -260.0][variant], [-40.0, 120.0, 300.0][variant])
		# keep the others far away and still
		for v in e.units:
			if v != u:
				v["air"] = false
		e.phase = "settle"
		e.phase_t = 0.0
		var lands := 0
		var turned := false
		var t := 0.0
		while t < 40.0:
			for ev in e.step(1.0 / 30.0):
				if ev["t"] == "land" and ev["u"] == i:
					lands += 1
				if ev["t"] == "turn":
					turned = true
			t += 1.0 / 30.0
			if turned:
				break
		check(turned, "variant %d: the turn ended (%.1f s, phase %s, air %s at %s)" % [variant, t, e.phase, u["air"], u["pos"]])
		check(t < 17.0, "variant %d: within the 15 s cap (%.1f s)" % [variant, t])
		check(not u["air"] and lands >= 1, "variant %d: the skeleton is down and landed for the view (%d lands)" % [variant, lands])
		# stays down while nothing changes ...
		var flips := 0
		for k in 90:
			var was: bool = u["air"]
			e.step(1.0 / 30.0)
			if u["air"] != was:
				flips += 1
		check(flips == 0, "variant %d: stays down (%d flips)" % [variant, flips])
		# ... and falls again once the ground round it is blown away
		e.terrain.carve(u["pos"] + Vector2(0, 20), 40.0)
		e.step(1.0 / 30.0)
		check(u["air"], "variant %d: free again after the ground changed" % variant)

	# fuzz: every map, skeletons blown about by random blasts; every settle must end within the cap
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var worst := 0.0
	var blasts := 0
	for map_i in 6:
		var e = Engine_.new()
		e.new_match(map_i, [{"cpu": 0}, {"cpu": 0}], 4, map_i + 1, 99, {"crates": false})
		for n in 40:
			var alive: Array = e.units.filter(func(v): return v["alive"])
			if alive.size() < 2:
				break
			var v: Dictionary = alive[rng.randi_range(0, alive.size() - 1)]
			v["hp"] = 1000   # keep them alive: the point is where they land
			e.explode(e.centre(v) + Vector2(rng.randf_range(-30, 30), rng.randf_range(-10, 30)), rng.randf_range(30, 70), rng.randf_range(30, 70))
			blasts += 1
			e.phase = "settle"
			e.phase_t = 0.0
			e.calm_t = 0.0
			var t := 0.0
			var ended := false
			while t < 30.0:
				for ev in e.step(1.0 / 30.0):
					if ev["t"] in ["turn", "over"]:
						ended = true
				t += 1.0 / 30.0
				if ended:
					break
			worst = maxf(worst, t)
			if not ended:
				check(false, "map %d blast %d: the turn never ended" % [map_i, n])
				for w in e.units:
					if w["alive"] and w["air"]:
						print("   in the air: ", w["name"], " at ", w["pos"], " vel ", w["vel"], " air_t ", w.get("air_t"))
				break
			if e.phase == "over":
				break
	print("fuzz: %d blasts, slowest settle %.1f s" % [blasts, worst])
	check(worst < 17.0, "every settle within the 15 s cap")

	print("DEATH STUCK TEST: %s (%d failures)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails else 0)
