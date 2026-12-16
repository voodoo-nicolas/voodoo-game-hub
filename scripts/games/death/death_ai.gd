extends RefCounted

## DEATH computer player. Tries many shots in its head (engine.predict runs
## the real projectile physics, wind included), scores where each would
## burst (damage to foes, kills, minus harm to its own side), then hands the
## game a plan to act out: face, aim, charge, fire. Work is spread over
## frames (think(budget_ms)), so a phone never stalls.
##
## Levels: 1 Easy (coarse search, big aim error), 2 Normal, 3 Hard (fine
## search, no error).
##
## M1 (2026-12-14): it also weighs Bone Scatter (Normal+), the Rib Rifle
## (clear line of sight), Soul Seeker / Raven Swarm / Tombstone Drop (scarce:
## only when the blow is worth it), a Bone Trap beside a foe, Soul Swap away
## from the rising sea, and the Shovel when it is shut in. It never uses the
## Chain Hook, Bat Wings or Coffin Plank. Limited weapons only while the crew
## has them (engine.has_ammo).
##
## After pack v6: a shot that would break a fossil skull scores a bonus
## (_relic_bonus), so with no foe in reach it goes for a skull it can reach.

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
				if e.has_ammo("scatter") and a % (step_a * 2) == 0:
					for pw in gpowers:
						cands.append(["scatter", f, float(a), pw])
	cands.shuffle()
	_consider_shove()
	_consider_rifle()
	_consider_sky()
	_consider_seeker()
	_consider_trap()
	_consider_escape()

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
	var grab := _crate_near()   # M4: a crate a short walk away comes first (Easy: only when hurt)
	if grab != 0 and not walked:
		return {"walk": grab}
	if best.is_empty() or (best_score < 6.0 and not walked):
		return {"walk": _toward_enemy()}
	if best_score < 6.0 and walked and e.has_ammo("shovel") and _shut_in():
		return {"weapon": "shovel", "facing": _toward_enemy(), "angle": 0.0, "power": 1.0, "fuse": 3}
	if best.is_empty():
		return {"weapon": "skip", "facing": 1, "angle": 0.0, "power": 0.0, "fuse": 3}
	var p := best.duplicate()
	var err_a: float = [0.0, 9.0, 3.5, 0.0][level]
	var err_p: float = [0.0, 0.14, 0.05, 0.0][level]
	if p["weapon"] in ["launcher", "grenade", "scatter", "seeker"]:
		p["angle"] = clampf(p["angle"] + rng.randf_range(-err_a, err_a), -85.0, 89.0)
		p["power"] = clampf(p["power"] * (1.0 + rng.randf_range(-err_p, err_p)), 0.1, 1.0)
	return p

func _try(c: Array) -> void:
	var u: Dictionary = e.unit()
	var a := deg_to_rad(c[2])
	var dir := Vector2(cos(a) * c[1], -sin(a))
	var w: Dictionary = e.WEAPONS[c[0]]
	var from: Vector2 = e.centre(u) + dir * 16.0
	var hit = e.predict(c[0], from, dir * e.launch_speed(c[0], c[3]), 3.0, e.active)
	var s := -40.0
	if hit != null:
		s = _score(hit, w["r"], w["dmg"])
		if c[0] == "scatter":
			s = s * 0.8 + _score(hit + Vector2(0, -20), 62.0, 34.0) * 0.6 - 4.0   # the shards spread round it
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
	return s + _relic_bonus(at, r)

## Pack v7: a burst that would break a fossil skull (engine._hit_relics' reach)
## is worth more than a near miss, less than a real blow to a foe. Easy cares less.
const RELIC_BONUS := 14.0
func _relic_bonus(at: Vector2, r: float) -> float:
	if not e.has_method("relics_left"):
		return 0.0
	for rl in e.relics_left():
		if (rl["pos"] as Vector2).distance_to(at) <= r + float(rl["r"]) * 0.6:
			return RELIC_BONUS * (0.5 if level == 1 else 1.0)
	return 0.0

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

func _offer(s: float, p: Dictionary) -> void:
	if s > best_score:
		best_score = s
		best = p

func _foes() -> Array:
	var my_side: int = e.teams[e.turn_team]["side"]
	var out := []
	for o in e.units:
		if o["alive"] and e.teams[o["team"]]["side"] != my_side:
			out.append(o)
	return out

## Clear straight line from a to b (no ground).
func _clear(a: Vector2, b: Vector2) -> bool:
	var n := int(a.distance_to(b) / 4.0)
	for k in range(2, n):
		var p := a.lerp(b, float(k) / n)
		if e.terrain.is_solid(p.x, p.y):
			return false
	return true

## Rib Rifle: two straight shots at a foe it can see.
func _consider_rifle() -> void:
	var u: Dictionary = e.unit()
	for o in _foes():
		var d: Vector2 = e.centre(o) - e.centre(u)
		if d.length() > 650.0 or d.length() < 30.0:
			continue
		var f := 1 if d.x >= 0 else -1
		var ang := rad_to_deg(atan2(-d.y, absf(d.x)))
		if ang < -85.0 or ang > 89.0:
			continue
		var from: Vector2 = e.centre(u) + Vector2(cos(deg_to_rad(ang)) * f, -sin(deg_to_rad(ang))) * 16.0
		if not _clear(from, e.centre(o)):
			continue
		var s := 30.0 - d.length() / 80.0 + (35.0 if o["hp"] <= 36 else 0.0) + (14.0 if o["pos"].y > e.water_y - 90.0 else 0.0)
		_offer(s, {"weapon": "rifle", "facing": f, "angle": ang, "power": 1.0, "fuse": 3})

## Raven Swarm / Tombstone Drop on a foe: scarce, so only for a big blow.
func _consider_sky() -> void:
	for w in ["ravens", "tomb"]:
		if not e.has_ammo(w) or (w == "tomb" and level < 2):
			continue
		var wd: Dictionary = e.WEAPONS[w]
		for o in _foes():
			var tx: float = o["pos"].x
			var s := 0.0
			var n := int(wd["drops"])
			for k in n:
				var x := tx + (k - (n - 1) / 2.0) * 34.0
				var hit = e.predict(w, Vector2(x, -60.0), Vector2(0, 140.0 if w == "ravens" else 260.0), 0.0, -1)
				if hit != null:
					s += _score(hit, wd["r"], wd["dmg"])
			var need := 36.0 if w == "ravens" else 58.0
			if s >= need:
				_offer(s * 0.9, {"weapon": w, "facing": 1, "angle": 0.0, "power": 1.0, "fuse": 3, "target": Vector2(tx, o["pos"].y)})

## Soul Seeker: lobbed up, then turns onto a foe.
func _consider_seeker() -> void:
	if level < 2 or not e.has_ammo("seeker"):
		return
	var u: Dictionary = e.unit()
	var wd: Dictionary = e.WEAPONS["seeker"]
	for o in _foes():
		var f := 1 if o["pos"].x >= u["pos"].x else -1
		for ang in [70.0, 50.0]:
			var a := deg_to_rad(ang)
			var dir := Vector2(cos(a) * f, -sin(a))
			var tgt: Vector2 = e.centre(o)
			var hit = e.predict("seeker", e.centre(u) + dir * 16.0, dir * wd["speed"] * 0.8, 0.0, e.active, tgt)
			if hit == null:
				continue
			var s := _score(hit, wd["r"], wd["dmg"])
			if s >= 38.0:
				_offer(s * 0.9, {"weapon": "seeker", "facing": f, "angle": ang, "power": 0.8, "fuse": 3, "target": tgt})

## Bone Trap: set it when a foe stands close on the same level.
func _consider_trap() -> void:
	if level < 2 or not e.has_ammo("trap"):
		return
	var u: Dictionary = e.unit()
	for o in _foes():
		var d: Vector2 = o["pos"] - u["pos"]
		if absf(d.x) < 110.0 and absf(d.y) < 24.0:
			_offer(16.0, {"weapon": "trap", "facing": 1 if d.x >= 0 else -1, "angle": 0.0, "power": 1.0, "fuse": 3})

## Sudden death: the sea is close below: Soul Swap up to high ground.
func _consider_escape() -> void:
	var u: Dictionary = e.unit()
	if not e.has_ammo("swap") or e.turn_no < e.sudden_turn - 1 or u["pos"].y < e.water_y - 70.0:
		return
	var spots: Array = e.terrain.spawn_spots(6, e.water_y - 160.0, 60.0, rng)
	var top := Vector2.INF
	for sp in spots:
		if top == Vector2.INF or sp.y < top.y:
			top = sp
	if top != Vector2.INF:
		_offer(60.0, {"weapon": "swap", "facing": 1, "angle": 0.0, "power": 1.0, "fuse": 3, "target": top + Vector2(0, -2)})

## Ground all round (up and toward the foes): dig out with the Shovel.
func _shut_in() -> bool:
	var u: Dictionary = e.unit()
	var c: Vector2 = e.centre(u)
	var f := _toward_enemy()
	return e.terrain.is_solid(c.x, c.y - 30) and e.terrain.is_solid(c.x + f * 24, c.y)

## Acts a plan out at once (tests; the game animates the same steps).
static func execute(engine, p: Dictionary) -> void:
	engine.set_weapon(p["weapon"])
	engine.set_fuse(int(p.get("fuse", 3)))
	engine.unit()["facing"] = int(p["facing"])
	engine.set_aim(float(p["angle"]))
	if p.has("target"):
		engine.set_target(p["target"])
	var kind: String = engine.WEAPONS[engine.weapon]["kind"]
	if kind in ["strike", "swap", "plank"]:
		engine.fire_at(p["target"])
	elif kind == "rifle":
		engine.fire(1.0)
		engine.fire(1.0)
	else:
		engine.fire(float(p["power"]))

## -1 / 1: a landed crate lies within one walk (~70 px) on about the same level; 0 = none worth it.
func _crate_near() -> int:
	var u: Dictionary = e.unit()
	if u.is_empty() or not ("crates" in e):
		return 0
	if level <= 1 and int(u["hp"]) >= 60:
		return 0
	var best_dx := 1.0e9
	var dir := 0
	for c in e.crates:
		if c["air"]:
			continue
		var d: Vector2 = c["pos"] - u["pos"]
		if absf(d.x) < 70.0 and absf(d.y) < 24.0 and absf(d.x) < best_dx:
			best_dx = absf(d.x)
			dir = 1 if d.x >= 0.0 else -1
	return dir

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
