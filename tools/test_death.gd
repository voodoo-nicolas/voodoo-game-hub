extends SceneTree

## DEATH engine test (headless): computer-vs-computer matches on every map,
## driven through the same engine calls the game makes. Checks: a match
## ends, health never goes up, dead stay dead, the active skeleton is alive,
## craters really remove ground, walking moves a skeleton, a save restores.
##   godot --headless --path . --script res://tools/test_death.gd

var Engine_: GDScript = load("res://scripts/games/death/death_engine.gd")
var AI: GDScript = load("res://scripts/games/death/death_ai.gd")

var fails := 0
var think_total := 0.0
var thinks := 0

func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", what)

func _init() -> void:
	if Engine_ == null or AI == null or not Engine_.can_instantiate() or not AI.can_instantiate():
		print("DEATH TEST: FAIL (scripts do not compile)")
		quit(1)
		return
	_test_terrain()
	_test_walk_and_save()
	var turns_total := 0
	var t0 := Time.get_ticks_msec()
	for m in Engine_.new().MAPS.size():
		for seed_ in [1, 2]:
			turns_total += _play(m, seed_)
	print("matches done, %d turns in %d ms; computer thinks %.0f ms a turn on average" % [turns_total, Time.get_ticks_msec() - t0, think_total / maxi(1, thinks)])
	print("DEATH TEST: %s (%d failures)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(0 if fails == 0 else 1)

func _test_terrain() -> void:
	var e = Engine_.new()
	_check(e.new_match(0, [{"cpu": 2}, {"cpu": 2}], 3, 5), "map loads")
	var p := Vector2(1000, 800)
	_check(e.terrain.is_solid(p.x, p.y), "deep ground is solid")
	e.terrain.carve(p, 40)
	_check(not e.terrain.is_solid(p.x, p.y), "carve removes ground")
	_check(not e.terrain.is_solid(p.x + 30, p.y), "carve radius")
	_check(e.terrain.is_solid(p.x + 60, p.y + 10), "carve leaves the rest")
	_check(e.units.size() == 6, "6 skeletons placed")
	for u in e.units:
		_check(u["pos"].y < e.water_y, "spawned above water")

func _test_walk_and_save() -> void:
	var e = Engine_.new()
	e.new_match(1, [{"cpu": 0}, {"cpu": 0}], 2, 9)
	# let everyone land
	for i in 120:
		e.step(1.0 / 60.0)
	_check(e.phase == "aim", "aim phase after intro (got %s)" % e.phase)
	var u: Dictionary = e.unit()
	_check(not u["air"], "active skeleton landed")
	var x0: float = u["pos"].x
	var dir: int = u["facing"]
	var moved := false
	for i in 60:
		moved = e.walk(dir, 1.0 / 60.0) or moved
		e.step(1.0 / 60.0)
	_check(moved and absf(u["pos"].x - x0) > 5.0, "walking moves (%.1f px)" % absf(u["pos"].x - x0))
	# turning round first: no move on the first frame
	for i in 240:
		if not u["air"]:
			break
		e.step(1.0 / 60.0)
	var x1: float = u["pos"].x
	e.walk(-dir, 1.0 / 60.0)
	_check(u["pos"].x == x1 and u["facing"] == -dir, "turns before walking back")
	var d: Dictionary = e.to_dict()
	var e2 = Engine_.new()
	_check(e2.from_dict(JSON.parse_string(JSON.stringify(d))), "save restores")
	_check(e2.units.size() == e.units.size() and e2.active == e.active, "same skeletons after restore")
	_check(e2.terrain.is_solid(u["pos"].x, u["pos"].y + 2) == e.terrain.is_solid(u["pos"].x, u["pos"].y + 2), "same ground after restore")

## One computer-vs-computer match; returns the number of turns.
func _play(map_i: int, seed_: int) -> int:
	var e = Engine_.new()
	e.new_match(map_i, [{"cpu": 3}, {"cpu": 1 + seed_ % 3}], 3, seed_)
	var ai = AI.new()
	var hp := {}
	for i in e.units.size():
		hp[i] = 100
	var dead := {}
	var state := ""
	var plan := {}
	var t := 0.0
	var frames := 0
	var dt := 1.0 / 30.0
	while e.phase != "over" and frames < 30 * 60 * 25:
		frames += 1
		if e.phase == "aim":
			match state:
				"":
					ai.start(e, e.teams[e.turn_team]["cpu"])
					state = "think"
				"think":
					if ai.think(50.0):
						think_total += ai.think_ms
						thinks += 1
						plan = ai.plan()
						state = "walk" if plan.has("walk") else "fire"
						t = 0.0
				"walk":
					t += dt
					e.walk(plan["walk"], dt)
					if t > 1.5 and not e.unit()["air"]:
						ai.start(e, e.teams[e.turn_team]["cpu"], true)
						state = "think"
				"fire":
					e.set_weapon(plan["weapon"])
					e.unit()["facing"] = plan["facing"]
					e.set_aim(plan["angle"])
					e.fire(plan["power"])
					state = "wait"
		var evs: Array = e.step(dt)
		for ev in evs:
			if ev["t"] == "turn":
				state = ""
				_check(e.unit().is_empty() or e.unit()["alive"], "active skeleton alive")
		for i in e.units.size():
			var u: Dictionary = e.units[i]
			_check(maxi(0, u["hp"]) <= hp[i], "health never rises")
			hp[i] = maxi(0, u["hp"])
			if dead.has(i):
				_check(not u["alive"], "dead stay dead")
			if not u["alive"]:
				dead[i] = true
	_check(e.phase == "over", "match on map %d seed %d ends (turn %d)" % [map_i, seed_, e.turn_no])
	print("map %d seed %d: %d turns, winner side %d, %d buried" % [map_i, seed_, e.turn_no, e.winner, dead.size()])
	return e.turn_no
