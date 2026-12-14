extends RefCounted

## DEATH computer player. Tries many shots in its head (engine.predict runs
## the real projectile physics, wind included), scores where each would
## burst (damage to foes, kills, minus harm to its own side), then hands the
## game a plan to act out: face, aim, charge, fire. Work is spread over
## frames (think(budget_ms)), so a phone never stalls.
##
## Levels: 1 Easy (coarse search, big aim error), 2 Normal, 3 Hard (fine
## search, no error).

var e                      # DeathEngine
var level := 2
var cands := []
var best := {}
var best_score := -1.0e9
var done := false
var walked := false        # walks at most once per turn, then must shoot
var rng := RandomNumberGenerator.new()
var think_ms := 0.0         # time spent this turn (for tests)

func start(engine, lvl: int, after_walk: bool = false) -> void:
	e = engine
	level = clampi(lvl, 1, 3)
	walked = after_walk
	done = false
	think_ms = 0.0
	best = {}
	best_score = -1.0e9
	cands = []
	rng.randomize()
	# Search size per level (phone cost: Normal ~270 shots, Hard ~520, spread over frames).
	var step_a := 12 if level == 1 else (8 if level == 2 else 5)
	var powers := [0.45, 0.7, 0.95] if level == 1 else ([0.38, 0.55, 0.7, 0.85, 1.0] if level == 2 else [0.34, 0.46, 0.58, 0.7, 0.8, 0.9, 1.0])
	var gpowers := [0.5, 0.75, 1.0]
	for f in [-1, 1]:
		for a in range(-50, 86, step_a):
			for pw in powers:
				cands.append(["launcher", f, float(a), pw])
			if level >= 2:
				for pw in gpowers:
					cands.append(["grenade", f, float(a), pw])
	cands.shuffle()
	_consider_shove()

## Works for up to `budget_ms`; true once a plan is ready (see plan()).
func think(budget_ms: float) -> bool:
	if done:
		return true
	var t0 := Time.get_ticks_usec()
	while not cands.is_empty():
		_try(cands.pop_back())
		if (Time.get_ticks_usec() - t0) / 1000.0 > budget_ms:
			think_ms += (Time.get_ticks_usec() - t0) / 1000.0
			return false
	think_ms += (Time.get_ticks_usec() - t0) / 1000.0
	done = true
	return true

## {"weapon", "facing", "angle", "power", "fuse"} or {"walk": dir} when no
## shot is worth taking and it has not walked yet.
func plan() -> Dictionary:
	if best.is_empty() or (best_score < 6.0 and not walked):
		return {"walk": _toward_enemy()}
	if best.is_empty():
		return {"weapon": "skip", "facing": 1, "angle": 0.0, "power": 0.0, "fuse": 3}
	var p := best.duplicate()
	var err_a: float = [0.0, 9.0, 3.5, 0.0][level]
	var err_p: float = [0.0, 0.14, 0.05, 0.0][level]
	if p["weapon"] in ["launcher", "grenade"]:
		p["angle"] = clampf(p["angle"] + rng.randf_range(-err_a, err_a), -85.0, 89.0)
		p["power"] = clampf(p["power"] * (1.0 + rng.randf_range(-err_p, err_p)), 0.1, 1.0)
	return p

func _try(c: Array) -> void:
	var u: Dictionary = e.unit()
	var a := deg_to_rad(c[2])
	var dir := Vector2(cos(a) * c[1], -sin(a))
	var w: Dictionary = e.WEAPONS[c[0]]
	var from: Vector2 = e.centre(u) + dir * 16.0
	var hit = e.predict(c[0], from, dir * w["speed"] * c[3], 3.0, e.active)
	var s := -40.0
	if hit != null:
		s = _score(hit, w["r"], w["dmg"])
	if s > best_score:
		best_score = s
		best = {"weapon": c[0], "facing": c[1], "angle": c[2], "power": c[3], "fuse": 3}

func _score(at: Vector2, r: float, dmg: float) -> float:
	var reach := r * 1.35
	var my_side: int = e.teams[e.turn_team]["side"]
	var s := 0.0
	var nearest := 1.0e9
	for i in e.units.size():
		var o: Dictionary = e.units[i]
		if not o["alive"]:
			continue
		var d: float = e.centre(o).distance_to(at)
		var mine: bool = e.teams[o["team"]]["side"] == my_side
		if not mine:
			nearest = minf(nearest, d)
		if d >= reach:
			continue
		var hurt := dmg * (1.0 - d / reach)
		if mine:
			s -= hurt * (2.2 if i == e.active else 1.6)
		else:
			s += hurt
			if o["hp"] - hurt <= 0:
				s += 30.0
			if o["pos"].y > e.water_y - 90.0:
				s += 10.0
	if s == 0.0:
		s = maxf(0.0, 5.0 - nearest / 60.0)   # near misses beat wild ones
	return s

func _consider_shove() -> void:
	var u: Dictionary = e.unit()
	var my_side: int = e.teams[e.turn_team]["side"]
	for o in e.units:
		if not o["alive"] or e.teams[o["team"]]["side"] == my_side:
			continue
		var d: Vector2 = e.centre(o) - e.centre(u)
		if d.length() < 24.0:
			var s := 20.0 + (30.0 if o["hp"] <= 20 else 0.0) + (25.0 if o["pos"].y > e.water_y - 120.0 else 0.0)
			if s > best_score:
				best_score = s
				best = {"weapon": "shove", "facing": 1 if d.x >= 0 else -1, "angle": 0.0, "power": 1.0, "fuse": 3}

func _toward_enemy() -> int:
	var u: Dictionary = e.unit()
	var my_side: int = e.teams[e.turn_team]["side"]
	var best_d := 1.0e9
	var dir := 1
	for o in e.units:
		if not o["alive"] or e.teams[o["team"]]["side"] == my_side:
			continue
		var d: float = o["pos"].distance_to(u["pos"])
		if d < best_d:
			best_d = d
			dir = 1 if o["pos"].x >= u["pos"].x else -1
	return dir
