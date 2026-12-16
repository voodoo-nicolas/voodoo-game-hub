extends SceneTree
## DEATH CREATE GAME rules (owner 2026-12-15 "other factors of the game"): wind off / strong, no fossil
## skulls, double ammo, starting health, the sea never rising, basic weapons, and that a save (the online
## state is the same dictionary) keeps every one. Run:
##   godot --headless --path . --script res://tools/test_death_rules.gd

const Engine_ = preload("res://scripts/games/death/death_engine.gd")

var fails := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL ", what)

func _cfg(hp: int) -> Array:
	return [{"cpu": 0, "side": 0, "hp": hp, "crew": 2}, {"cpu": 2, "side": 1, "hp": hp, "crew": 2}]

func _initialize() -> void:
	# defaults: wind blows, skulls on the map, normal ammo, 100 health
	var e = Engine_.new()
	check(e.new_match(0, _cfg(100), 2, 5), "a default match starts")
	check(e.relics.size() > 0, "fossil skulls on by default")
	var base: Dictionary = e.teams[0]["ammo"].duplicate()
	# CREATE GAME rules
	var r = Engine_.new()
	check(r.new_match(0, _cfg(150), 2, 5, 1, {"wind": 0, "relics": false, "ammo": 2, "sudden": 9999}), "a rules match starts")
	check(r.relics.is_empty(), "fossil skulls off")
	check(r.wind == 0.0 and r.wind_k == 0.0, "no wind")
	for w in base:
		check(int(r.teams[0]["ammo"][w]) == int(base[w]) * 2, "double ammo: %s" % w)
	var hp_ok := true
	for u in r.units:
		hp_ok = hp_ok and int(u["hp"]) == 150
	check(hp_ok and int(r.teams[0]["hp0"]) == 150, "starting health 150")
	check(r.max_unlock == 1 and not r.unlocked("seeker") and r.unlocked("grenade") and r.unlocked("rifle"), "basic weapons")
	for i in 400:   # a few turns pass: still calm, the sea never starts rising
		r.step(1.0 / 30.0)
		if r.phase == "aim" and i % 120 == 119:
			r.fire(0.5)
	check(r.wind == 0.0, "still calm after turns")
	check(r.sudden_turn == 9999 and not r.sudden_death(), "sea never rises")
	var d: Dictionary = JSON.parse_string(JSON.stringify(r.to_dict()))
	var r2 = Engine_.new()
	check(r2.from_dict(d), "rules match restores")
	check(r2.wind_k == 0.0 and r2.relics.is_empty() and int(r2.teams[0]["hp0"]) == 150 and r2.sudden_turn == 9999 and r2.max_unlock == 1, "save keeps the rules")
	# strong wind blows harder on average
	var calm := 0.0
	var strong := 0.0
	for k in 200:
		var a = Engine_.new()
		a.rng.seed = k
		a.wind_k = 1.0
		a._new_wind()
		calm += absf(a.wind)
		a.wind_k = 1.8
		a._new_wind()
		strong += absf(a.wind)
	check(strong > calm * 1.3, "strong wind blows harder (%.2f vs %.2f)" % [strong / 200.0, calm / 200.0])
	# 2026-12-16: the sky and the fog. Asked for: kept; not asked: picked from the seed, the same every time,
	# without changing the battle (spawn spots as before); every sky turns up; saved with the match
	var sk = Engine_.new()
	check(sk.new_match(0, _cfg(100), 2, 5, 99, {"sky": "dusk", "fog": 2}), "a dusk match starts")
	check(sk.sky == "dusk" and sk.fog == 2, "sky and fog as asked")
	var d2: Dictionary = JSON.parse_string(JSON.stringify(sk.to_dict()))
	var sk2 = Engine_.new()
	check(sk2.from_dict(d2) and sk2.sky == "dusk" and sk2.fog == 2, "save keeps the sky and fog")
	d2.erase("sky")
	d2.erase("fog")
	var old = Engine_.new()
	check(old.from_dict(d2) and old.sky == "night" and old.fog == 1, "a save from before: night, light fog")
	var x1 = Engine_.new()
	var x2 = Engine_.new()
	x1.new_match(0, _cfg(100), 2, 77)
	x2.new_match(0, _cfg(100), 2, 77)
	check(x1.sky == x2.sky, "same seed, same sky")
	var p1 = Engine_.new()
	p1.new_match(0, _cfg(100), 2, 5, 99, {"sky": "gloom"})
	check(p1.units[0]["pos"] == e.units[0]["pos"] and p1.units[3]["pos"] == e.units[3]["pos"], "the sky does not move the spawns")
	var seen := {}
	for k in 40:
		var q = Engine_.new()
		q.new_match(k % Engine_.MAPS.size(), _cfg(100), 2, 1000 + k)
		seen[q.sky] = true
	check(seen.size() == 3, "every sky turns up (%s)" % str(seen.keys()))
	# the six new maps: they load, have room for 4 crews of 4, two fossil skulls each, and their lights
	for mi in range(8, Engine_.MAPS.size()):
		var nm = Engine_.new()
		var cfg := []
		for t in 4:
			cfg.append({"cpu": 2, "side": t, "crew": 4})
		check(nm.new_match(mi, cfg, 4, 3), "map %s loads" % Engine_.MAPS[mi]["id"])
		check(nm.units.size() == 16, "map %s: 16 skeletons placed (%d)" % [Engine_.MAPS[mi]["id"], nm.units.size()])
		var under := 0
		for u in nm.units:
			if u["pos"].y >= nm.water_y - 4.0:
				under += 1
		check(under == 0, "map %s: nobody starts in the sea" % Engine_.MAPS[mi]["id"])
		check(nm.relics.size() == 2, "map %s: two fossil skulls" % Engine_.MAPS[mi]["id"])
		var js = JSON.parse_string(FileAccess.get_file_as_string(str(Engine_.MAPS[mi]["path"]).get_basename() + ".json"))
		var lit := 0
		for l in js.get("lights", []):
			if nm.terrain.is_solid(float(l[4]), float(l[5])):
				lit += 1
		check(lit >= 3 and lit == js.get("lights", []).size(), "map %s: every light sits on solid ground (%d)" % [Engine_.MAPS[mi]["id"], lit])
	print("DEATH RULES TEST: %s (%d failures)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails else 0)
