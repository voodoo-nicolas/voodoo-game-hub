extends SceneTree
## DEATH fossil skulls (owner 2026-12-15): every map has exactly two, in solid ground above the sea;
## a blast on one breaks it once and pays the crew whose turn it is +RELIC_AMMO of an unlocked limited
## weapon (health when none is unlocked); a blast far away does nothing; saves keep broken skulls
## broken; a save from before the skulls takes them from the map minus the blown-away ones. Run:
##   godot --headless --path . --script res://tools/test_death_relics.gd

const Engine_ = preload("res://scripts/games/death/death_engine.gd")
const AI_ = preload("res://scripts/games/death/death_ai.gd")

var fails := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL ", what)

func _initialize() -> void:
	# 1. every map: two skulls, in the ground, above the sea, one in each half
	for mi in Engine_.MAPS.size():
		var e = Engine_.new()
		check(e.new_match(mi, [{"cpu": 0}, {"cpu": 0}], 2, 7), "map %d new match" % mi)
		var id: String = Engine_.MAPS[mi]["id"]
		check(e.relics.size() == 2, "%s has 2 fossil skulls (got %d)" % [id, e.relics.size()])
		for rl in e.relics:
			var p: Vector2 = rl["pos"]
			check(e.terrain.is_solid(p.x, p.y), "%s skull at %s is in solid ground" % [id, str(p)])
			check(p.y < e.water_y - 20.0, "%s skull at %s is above the sea" % [id, str(p)])
		if e.relics.size() == 2:
			var xs: Array = [e.relics[0]["pos"].x, e.relics[1]["pos"].x]
			xs.sort()
			check(xs[0] < 1024.0 and xs[1] > 1024.0, "%s: one skull in each half (%s)" % [id, str(xs)])

	# 2. a blast far away: nothing; a blast on a skull: broken once, the crew on the move gets the weapons
	var e2 = Engine_.new()
	e2.new_match(0, [{"cpu": 0}, {"cpu": 0}], 2, 7)
	var team: int = e2.units[e2.active]["team"]
	var before: Dictionary = (e2.teams[team]["ammo"] as Dictionary).duplicate()
	e2.events = []
	e2.explode(Vector2(1024, 50), 30.0, 0.0)
	check(e2.relics_left().size() == 2, "a blast in the sky breaks nothing")
	var sk: Vector2 = e2.relics[0]["pos"]
	e2.explode(sk, 30.0, 0.0)
	var rel := []
	for v in e2.events:
		if v["t"] == "relic":
			rel.append(v)
	check(rel.size() == 1, "one relic event (got %d)" % rel.size())
	check(e2.relics[0]["gone"] and e2.relics_left().size() == 1, "that skull is gone, the other stays")
	if rel.size() == 1:
		var w: String = rel[0]["w"]
		check(w != "" and int(Engine_.WEAPONS[w]["ammo"]) > 0, "the reward is a limited weapon (%s)" % w)
		check(int(rel[0]["team"]) == team, "paid to the crew on the move")
		if w != "":
			check(int(e2.teams[team]["ammo"][w]) == int(before.get(w, 0)) + Engine_.RELIC_AMMO,
					"+%d %s (was %d, now %d)" % [Engine_.RELIC_AMMO, w, int(before.get(w, 0)), int(e2.teams[team]["ammo"][w])])
	e2.events = []
	e2.explode(sk, 30.0, 0.0)
	var again := 0
	for v in e2.events:
		if v["t"] == "relic":
			again += 1
	check(again == 0, "a broken skull pays only once")

	# 3. nothing unlocked (campaign start): health instead
	var e3 = Engine_.new()
	e3.new_match(0, [{"cpu": 0}, {"cpu": 0}], 2, 7, 0)
	var pool := 0
	for id in Engine_.WEAPON_ORDER:
		if e3.unlocked(id) and int(Engine_.WEAPONS[id]["ammo"]) > 0:
			pool += 1
	if pool == 0:
		var u: Dictionary = e3.units[e3.active]
		u["pos"] = Vector2(-500, -500)   # out of the blast
		var hp0: int = u["hp"]
		e3.explode(e3.relics[1]["pos"], 30.0, 0.0)
		check(int(u["hp"]) == hp0 + Engine_.RELIC_HP, "no limited weapon unlocked: +%d health (hp %d -> %d)" % [Engine_.RELIC_HP, hp0, int(u["hp"])])

	# 4. save round trip keeps broken skulls broken; an old save (no "relics") reads them from the map
	var d: Dictionary = e2.to_dict()
	var e4 = Engine_.new()
	check(e4.from_dict(JSON.parse_string(JSON.stringify(d))), "load the save")
	check(e4.relics.size() == 2 and e4.relics[0]["gone"] and not e4.relics[1]["gone"], "save keeps which skull is broken")
	d.erase("relics")
	var e5 = Engine_.new()
	check(e5.from_dict(JSON.parse_string(JSON.stringify(d))), "load an old save")
	check(e5.relics.size() == 2 and e5.relics[0]["gone"] and not e5.relics[1]["gone"],
			"old save: the blown-away skull counts as broken, the other is still there")

	# 5. the computer (after pack v6): a burst on a skull outscores a near miss; with every foe far
	# away and a skull dug free, it shoots at the skull
	var e6 = Engine_.new()
	e6.new_match(0, [{"cpu": 2}, {"cpu": 2}], 2, 7)
	var ai = AI_.new()
	ai.e = e6
	ai.level = 2
	var sk6: Vector2 = e6.relics[0]["pos"]
	var on_skull: float = ai._score(sk6, 30.0, 40.0)
	var beside: float = ai._score(sk6 + Vector2(0, -200), 30.0, 40.0)
	check(on_skull >= beside + 10.0, "a burst on a skull scores more (%.1f vs %.1f)" % [on_skull, beside])
	# dig a wide pit down to the skull, stand the computer on the pit's rim, send the foes far off
	var top := 0.0
	while top < sk6.y and not e6.terrain.is_solid(sk6.x, top):
		top += 2.0
	var y := top
	while y < sk6.y - 80.0:   # the pit floor ends ~20 px above the skull
		e6.terrain.carve(Vector2(sk6.x, y), 60.0)
		y += 20.0
	var me: Dictionary = e6.units[e6.active]
	var x := sk6.x - 150.0
	var ground := 0.0
	while ground < 1000.0 and not e6.terrain.is_solid(x, ground):
		ground += 1.0
	me["pos"] = Vector2(x, ground)
	for o in e6.units:
		if e6.teams[o["team"]]["side"] != e6.teams[me["team"]]["side"]:
			var gy := 0.0
			while gy < 1000.0 and not e6.terrain.is_solid(1900.0, gy):
				gy += 1.0
			o["pos"] = Vector2(1900.0, gy)
	var am6: Dictionary = e6.teams[me["team"]]["ammo"]
	for k in am6:
		if int(Engine_.WEAPONS[k]["ammo"]) > 0:
			am6[k] = 0   # only the unlimited guns: the strikes and the seeker reach anywhere
	check(e6.relics_left().size() == 2, "digging the pit broke no skull")
	ai.start(e6, 3)
	var guard := 0
	while not ai.think(50.0) and guard < 400:
		guard += 1
	var plan: Dictionary = ai.plan()
	var hit = null
	if plan.get("weapon", "") in ["launcher", "grenade", "scatter"]:
		var a := deg_to_rad(float(plan["angle"]))
		var dir := Vector2(cos(a) * int(plan["facing"]), -sin(a))
		hit = e6.predict(plan["weapon"], e6.centre(me) + dir * 16.0, dir * e6.launch_speed(plan["weapon"], float(plan["power"])), 3.0, e6.active)
	check(hit != null and ai._relic_bonus(hit, Engine_.WEAPONS[plan["weapon"]]["r"]) > 0.0,
			"no foe in reach: the computer aims at the skull (plan %s, lands %s, skull %s)" % [str(plan), str(hit), str(sk6)])

	print("DEATH RELICS TEST: %s (%d failures)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails else 0)
