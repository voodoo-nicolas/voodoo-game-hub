extends SceneTree
## DEATH campaign rivals (owner 2026-12-15: "the other 2 teams only attacked me ... NEVER attacked each
## other"): missions with two foe crews put each crew on its own side, the computer aims at the other
## crew too, and the match ends as soon as your crew is out ("solo"). Run:
##   godot --headless --path . --script res://tools/test_death_rivals.gd

const Engine_ = preload("res://scripts/games/death/death_engine.gd")
const Campaign = preload("res://scripts/games/death/death_campaign.gd")
const AI_ = preload("res://scripts/games/death/death_ai.gd")

var fails := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL ", what)

func _initialize() -> void:
	# every mission with two foe crews: three sides, solo on
	for i in Campaign.count():
		var m: Dictionary = Campaign.mission(i)
		if (m["foes"] as Array).size() < 2:
			continue
		var cfg: Array = Campaign.team_cfg(i, "You", ["A", "B"])
		var sides := {}
		for c in cfg:
			sides[int(c["side"])] = true
		check(sides.size() == cfg.size(), "mission %d: every crew its own side" % (i + 1))
		check(Campaign.opts(i).get("solo", false), "mission %d: solo" % (i + 1))

	# you wiped out with two rival crews standing: over at once, the healthier rival wins
	var e = Engine_.new()
	e.new_match(0, Campaign.team_cfg(8, "You", ["A", "B"]), 2, 909, 7, Campaign.opts(8))
	for u in e.units:
		if int(e.teams[u["team"]]["side"]) == 0:
			u["hp"] = 0
		elif int(e.teams[u["team"]]["side"]) == 2:
			u["hp"] = 10
	e.phase = "aim"
	e.timer = 0.01
	for k in 400:
		e.step(1.0 / 30.0)
		if e.phase in ["intro", "over"]:
			break
	check(e.phase == "over" and e.winner == 1, "you out: over, the healthier rival (side 1) wins (phase %s winner %d)" % [e.phase, e.winner])

	# the computer of one rival crew counts the other rival crew as an enemy (a burst on it scores)
	var e2 = Engine_.new()
	e2.new_match(2, Campaign.team_cfg(8, "You", ["A", "B"]), 2, 909, 7, Campaign.opts(8))
	var me := -1
	var other := -1
	for i in e2.units.size():
		var sd := int(e2.teams[e2.units[i]["team"]]["side"])
		if sd == 1 and me < 0:
			me = i
		elif sd == 2 and other < 0:
			other = i
	e2.active = me
	e2.turn_team = int(e2.units[me]["team"])
	var ai = AI_.new()
	ai.e = e2
	ai.level = 2
	var s_other: float = ai._score(e2.centre(e2.units[other]), 30.0, 40.0)
	check(s_other > 20.0, "a burst on the other rival crew scores as a hit on a foe (%.1f)" % s_other)
	var s_mate: float = ai._score(e2.centre(e2.units[me]) + Vector2(0, -2), 30.0, 40.0)
	check(s_mate < 0.0, "a burst on its own crew scores below zero (%.1f)" % s_mate)

	print("DEATH RIVALS TEST: %s (%d failures)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails else 0)
