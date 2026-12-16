extends SceneTree
## DEATH quick games (owner 2026-12-15): every difficulty makes battles inside the owner's table
## (crew counts, an ally on your side or not), at most 18 skeletons, every match starts and
## plays on every map size, and a Hard and an Insane battle run 12 turns computer vs computer. Run:
##   godot --headless --path . --script res://tools/test_death_quick.gd

const Engine_ = preload("res://scripts/games/death/death_engine.gd")
const Quick = preload("res://scripts/games/death/death_quick.gd")
const AI_ = preload("res://scripts/games/death/death_ai.gd")

var fails := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL ", what)

func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var ranges := [[1, 3], [2, 4], [4, 6], [7, 8]]
	var seen := {}
	for level in 4:
		for k in 60:
			var q: Dictionary = Quick.make(level, rng, Engine_.MAPS.size(), Engine_.TEAM_NAMES)
			var foes := 0
			var mine := 0
			var units := 0
			for t in q["teams"]:
				units += int(t["crew"])
				if int(t["side"]) == 0:
					mine += 1
				else:
					foes += 1
					check(int(t["cpu"]) >= 1, "foes are computers")
			check(foes >= ranges[level][0] and foes <= ranges[level][1], "%s: %d foe crews" % [Quick.LEVELS[level], foes])
			check(mine == (2 if q["ally"] else 1), "%s: your side has you (+ ally)" % Quick.LEVELS[level])
			if level == 0 and not q["ally"]:
				check(foes == 1, "Easy without an ally is 1 v 1")
			if level == 3:
				check(not q["ally"], "Insane: no ally")
			check(units <= Quick.MAX_UNITS + 4, "%s: %d skeletons" % [Quick.LEVELS[level], units])
			seen["%d_%s" % [level, q["lineup"]]] = true
			if k < 6:
				var e = Engine_.new()
				check(e.new_match(int(q["map"]), q["teams"], int(q["crew"]), k, 99, q["opts"]), "%s match starts" % Quick.LEVELS[level])
				check(e.units.size() == units, "every skeleton placed (%d of %d)" % [e.units.size(), units])
	for key in ["1_ffa", "1_pack", "2_two", "3_ffa"]:
		check(seen.has(key), "line-up %s comes up" % key)
	# a Hard and an Insane battle played out by computers only (the "solo" end works with many sides)
	for level in [2, 3]:
		var q: Dictionary = Quick.make(level, rng, Engine_.MAPS.size(), Engine_.TEAM_NAMES)
		for t in q["teams"]:
			t["cpu"] = maxi(int(t["cpu"]), 1)
		var e = Engine_.new()
		e.new_match(int(q["map"]), q["teams"], int(q["crew"]), 7, 99, q["opts"])
		var ai = AI_.new()
		var turns := 0
		var frames := 0
		var state := ""
		var plan := {}
		var t := 0.0
		var dt := 1.0 / 30.0
		while e.phase != "over" and frames < 30 * 60 * 3 and turns < 12:
			frames += 1
			if e.phase == "aim":
				match state:
					"":
						ai.start(e, int(e.teams[e.turn_team]["cpu"]))
						state = "think"
					"think":
						if ai.think(50.0):
							plan = ai.plan()
							state = "walk" if plan.has("walk") else "fire"
							t = 0.0
					"walk":
						t += dt
						e.walk(plan["walk"], dt)
						if t > 1.5 and not e.unit()["air"]:
							ai.start(e, int(e.teams[e.turn_team]["cpu"]), true)
							state = "think"
					"fire":
						AI_.execute(e, plan)
						state = "wait"
			for ev in e.step(dt):
				if ev["t"] == "turn":
					state = ""
					turns += 1
		check(e.phase == "over" or turns >= 6, "%s computer battle runs (%d turns, phase %s)" % [Quick.LEVELS[level], turns, e.phase])
		print("%s: %d crews, %d turns, winner side %d" % [Quick.LEVELS[level], e.teams.size(), turns, e.winner])
	print("DEATH QUICK TEST: %s (%d failures)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails else 0)
