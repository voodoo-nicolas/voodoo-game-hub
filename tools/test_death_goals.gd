extends SceneTree
## DEATH M4 mission goals (engine `goal`): protect (the Bellkeeper falls: you lose), limit (not
## won by your Nth turn: you lose), survive (standing after your Nth turn: you win), save round
## trip, and missions 13-15 set up; after pack v6 relics (break N fossil skulls: you win; the foes
## leave too few: you lose) and missions 16-17. Run:
##   godot --headless --path . --script res://tools/test_death_goals.gd

const Engine_ = preload("res://scripts/games/death/death_engine.gd")
const Campaign = preload("res://scripts/games/death/death_campaign.gd")

var fails := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL ", what)

func _match(goal: Dictionary) -> RefCounted:
	var e = Engine_.new()
	check(e.new_match(0, [{"cpu": 0, "side": 0}, {"cpu": 0, "side": 1}], 2, 5, 99, {"goal": goal, "crates": false}), "new match")
	return e

## Makes a skeleton of `side` the one on the move.
func _on_side(e, side: int) -> void:
	for i in e.units.size():
		if int(e.teams[e.units[i]["team"]]["side"]) == side:
			e.active = i
			e.turn_team = int(e.units[i]["team"])
			return

## Ends the turn in progress (nobody fires) and lets it resolve; returns the events.
func _pass(e) -> Array:
	var out := []
	e.phase = "aim"
	e.timer = 0.01
	for k in 400:
		out.append_array(e.step(1.0 / 30.0))
		if e.phase in ["intro", "over"]:
			break
	return out

func _initialize() -> void:
	# protect
	var e = _match({"k": "protect", "vip": "Bellkeeper"})
	var vips: Array = e.units.filter(func(u): return u.get("vip", false))
	check(vips.size() == 1 and vips[0]["name"] == "Bellkeeper" and e.teams[vips[0]["team"]]["side"] == 0, "one Bellkeeper on your side")
	vips[0]["hp"] = 0
	var evs := _pass(e)
	check(e.phase == "over" and e.winner == 1, "Bellkeeper down: you lose (phase %s winner %d)" % [e.phase, e.winner])
	check(evs.any(func(v): return v["t"] == "goal" and v["k"] == "vip_lost"), "vip_lost event")

	# limit: 3 of your turns, nobody wins
	e = _match({"k": "limit", "n": 3})
	var guard := 0
	while e.phase != "over" and guard < 20:
		_pass(e)
		guard += 1
	check(e.phase == "over" and e.winner == 1, "limit: out of turns, you lose (winner %d)" % e.winner)
	check(int(e.goal["used"]) == 3, "limit: ended after your 3rd turn (used %d)" % int(e.goal["used"]))

	# survive: 2 of your turns
	e = _match({"k": "survive", "n": 2})
	guard = 0
	while e.phase != "over" and guard < 20:
		_pass(e)
		guard += 1
	check(e.phase == "over" and e.winner == 0, "survive: held on, you win (winner %d)" % e.winner)
	check(int(e.goal["used"]) == 2, "survive: ended after your 2nd turn")

	# a plain win still counts under limit
	e = _match({"k": "limit", "n": 5})
	for u in e.units:
		if e.teams[u["team"]]["side"] == 1:
			u["hp"] = 0
	_pass(e)
	check(e.phase == "over" and e.winner == 0, "limit: a win in time is a win")

	# save round trip
	e = _match({"k": "protect", "vip": "Bellkeeper"})
	_pass(e)
	var d: Dictionary = JSON.parse_string(JSON.stringify(e.to_dict()))
	var e2 = Engine_.new()
	check(e2.from_dict(d), "from_dict")
	check(e2.goal.get("k", "") == "protect" and e2.units.any(func(u): return u.get("vip", false)), "goal + Bellkeeper saved")
	d.erase("goal")
	var e3 = Engine_.new()
	check(e3.from_dict(d) and e3.goal.is_empty(), "an older save has no goal")

	# owner 2026-12-15: every turn starts on the Bone Launcher, whatever the last crew used
	e = _match({})
	e.set_weapon("grenade")
	_pass(e)
	check(e.weapon == "launcher", "the next turn starts on the Bone Launcher (got %s)" % e.weapon)

	# relics (after pack v6): you break both: you win; a foe breaks one of two: you lose
	e = _match({"k": "relics", "n": 2})
	_on_side(e, 0)
	e.explode(e.relics[0]["pos"], 30.0, 0.0)
	check(e.relics_got() == 1 and e.phase != "over", "relics: one of two broken, the match goes on")
	e.explode(e.relics[1]["pos"], 30.0, 0.0)
	var revs := _pass(e)
	check(e.phase == "over" and e.winner == 0, "relics: both broken by you, you win (phase %s winner %d)" % [e.phase, e.winner])
	check(revs.any(func(v): return v["t"] == "goal" and v["k"] == "relics_won"), "relics_won event")
	e = _match({"k": "relics", "n": 2})
	_on_side(e, 1)
	e.explode(e.relics[1]["pos"], 30.0, 0.0)
	revs = _pass(e)
	check(e.phase == "over" and e.winner == 1 and e.relics_got() == 0, "relics: a foe broke one, you lose (winner %d)" % e.winner)
	check(revs.any(func(v): return v["t"] == "goal" and v["k"] == "relics_lost"), "relics_lost event")
	e = _match({"k": "relics", "n": 2})
	_on_side(e, 0)
	e.explode(e.relics[0]["pos"], 30.0, 0.0)
	var e6 = Engine_.new()
	check(e6.from_dict(JSON.parse_string(JSON.stringify(e.to_dict()))) and e6.relics_got() == 1, "relics: the count survives a save")

	# missions 13-17
	check(Campaign.count() == 23, "23 missions")   # (17 until 2026-12-16: six more on the new maps)
	for i in [12, 13, 14, 15, 16]:
		var o: Dictionary = Campaign.opts(i)
		check(o.has("goal") == (i != 16), "mission %d has a goal (17: none)" % (i + 1))
		var em = Engine_.new()
		var m: Dictionary = Campaign.mission(i)
		check(em.new_match(int(m["map"]), Campaign.team_cfg(i, "You", ["A", "B"]), int(m["crew"]), int(m["seed"]), int(m["unlock"]), o),
				"mission %d starts" % (i + 1))

	print("DEATH GOALS TEST: %s (%d failures)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails else 0)
