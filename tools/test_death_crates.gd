extends SceneTree
## DEATH M4 crates: drop, fall, land, pick up (health / weapon), break by a blast (a weapon
## crate goes off), off switch, save round trip, sea. Run:
##   godot --headless --path . --script res://tools/test_death_crates.gd

const Engine_ = preload("res://scripts/games/death/death_engine.gd")

var fails := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL ", what)

func _match(opts := {}) -> RefCounted:
	var e = Engine_.new()
	check(e.new_match(0, [{"cpu": 0}, {"cpu": 0}], 2, 7, 99, opts), "new match")
	return e

var lands := 0

func _settle(e, secs: float) -> void:
	var t := 0.0
	while t < secs:
		for v in e.step(1.0 / 30.0):
			if v["t"] == "crate_land":
				lands += 1
		t += 1.0 / 30.0

func _initialize() -> void:
	# 1. a forced drop falls and lands on the ground
	var e = _match()
	e.crates = []
	var drops := 0
	for k in 40:
		e.rng.seed = k
		var n: int = e.crates.size()
		e._drop_crate()
		if e.crates.size() > n:
			drops += 1
		e.crates = []
	check(drops > 6 and drops < 30, "about 4 in 10 turns drop a crate (got %d / 40)" % drops)
	for k in 200:
		e.crates = []
		e._drop_crate()
		if not e.crates.is_empty():
			break
	check(e.crates.size() == 1, "a crate dropped")
	var c: Dictionary = e.crates[0]
	# keep the skeletons well away so nobody takes it
	for u in e.units:
		u["pos"] = Vector2(-9999, -9999)
		u["alive"] = false
	_settle(e, 20.0)
	check(e.crates.size() == 1 and not e.crates[0]["air"], "the crate landed (air %s)" % str(e.crates[0]["air"] if e.crates.size() else "gone"))
	check(e._all_still(), "landed crates do not hold the turn")
	check(lands == 1, "landed once, no flicker (%d landings)" % lands)
	var landed: Vector2 = c["pos"]
	check(landed.y > 0.0 and landed.y < e.water_y, "landed above the sea at %s" % str(landed))

	# 2. pickup: health
	e = _match()
	var u: Dictionary = e.units[0]
	var hp0: int = u["hp"]
	e.crates = [{"pos": u["pos"], "kind": "hp", "w": "", "air": false}]
	var evs: Array = e.step(1.0 / 30.0)
	check(e.crates.is_empty(), "health crate taken")
	check(int(u["hp"]) == hp0 + e.CRATE_HP, "health +25 (%d -> %d)" % [hp0, u["hp"]])
	check(evs.any(func(v): return v["t"] == "pickup" and v["kind"] == "hp"), "pickup event")

	# 3. pickup: weapon
	e = _match()
	u = e.units[0]
	var t: int = u["team"]
	var a0: int = e.ammo_left("keg", t)
	e.crates = [{"pos": u["pos"], "kind": "ammo", "w": "keg", "air": false}]
	e.step(1.0 / 30.0)
	check(e.ammo_left("keg", t) == a0 + 1, "keg +1 (%d -> %d)" % [a0, e.ammo_left("keg", t)])

	# 4. a blast breaks crates; a weapon crate goes off (and can hurt)
	e = _match()
	for v in e.units:
		v["pos"] = Vector2(-9999, -9999)
		v["alive"] = false
	e.units[1]["alive"] = true
	var spot: Vector2 = Vector2(1000, 300)
	e.units[1]["pos"] = spot + Vector2(20, 0)
	var hp1: int = e.units[1]["hp"]
	e.crates = [{"pos": spot, "kind": "ammo", "w": "keg", "air": false}, {"pos": spot + Vector2(600, 0), "kind": "hp", "w": "", "air": false}]
	e.explode(spot + Vector2(-20, 0), 30.0, 10.0)
	evs = e._take_events()
	check(e.crates.size() == 1, "the near crate broke, the far one stayed")
	check(evs.filter(func(v): return v["t"] == "explode").size() == 2, "the weapon crate went off too")
	check(int(e.units[1]["hp"]) < hp1, "its blast hurt the skeleton beside it")

	# 5. crates off
	e = _match({"crates": false})
	for k in 50:
		e._drop_crate()
	check(e.crates.is_empty(), "no crates when switched off")

	# 6. save round trip
	e = _match()
	e.crates = [{"pos": Vector2(500, 200), "kind": "ammo", "w": "seeker", "air": false}]
	var d: Dictionary = JSON.parse_string(JSON.stringify(e.to_dict()))
	var e2 = Engine_.new()
	check(e2.from_dict(d), "from_dict")
	check(e2.crates.size() == 1 and e2.crates[0]["w"] == "seeker" and e2.crates[0]["pos"] == Vector2(500, 200), "crate saved")
	d.erase("crates")
	var e3 = Engine_.new()
	check(e3.from_dict(d) and e3.crates.is_empty() and e3.crates_on, "an M3 save loads with no crates")

	# 7. a crate over the sea is lost
	e = _match()
	for v in e.units:
		v["alive"] = false
	e.crates = [{"pos": Vector2(5, e.water_y - 30.0), "kind": "hp", "w": "", "air": true}]
	_settle(e, 3.0)
	check(e.crates.is_empty() or e.crates[0]["pos"].y < e.water_y, "a crate in the sea is gone (or landed on a shore)")

	print("DEATH CRATES TEST: %s (%d failures)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails else 0)
