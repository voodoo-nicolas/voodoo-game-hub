extends RefCounted

## DEATH quick games (owner 2026-12-15): RANDOM QUICK GAME on the Landing opens a difficulty pick, and a
## random battle is made for it. The owner's table ("make it random, you figure out the balance;
## 1v1 is similar to 2v2, 1 v1v1v1 is not the same as 1v3"):
##   Easy    you vs 1 computer crew,        or you + a computer ally vs 1-3 computer crews
##   Normal  you vs 2-3 computer crews,     or you + ally vs 3-4
##   Hard    you vs 4-6 computer crews,     or you + ally vs 6
##   Insane  you vs 7-8 computer crews
## How the computer crews line up is random too: every crew for itself, all of them on one side against
## you, or two sides. Balance (mine): more crews = smaller crews (the map holds ~18 skeletons), a side
## made of several crews gets weaker skeletons, and the computers' aim gets better with the difficulty.
## Pure data, headless-tested (tools/test_death_quick.gd).
##
## make(level, rng) -> {"teams": [engine team_cfg], "crew": default crew size, "opts": engine opts,
##                      "map": MAPS index, "level": level, "line": "You + ally vs 3 crews · each for itself"}

const LEVELS := ["Easy", "Normal", "Hard", "Insane"]
const MAX_UNITS := 20   # (18 left Insane with 8 crews of one skeleton: easier than 7 crews of two)

static func make(level: int, rng: RandomNumberGenerator, map_count: int, names: Array) -> Dictionary:
	level = clampi(level, 0, 3)
	var ally := false
	var foes := 1
	match level:
		0:
			ally = rng.randf() < 0.5
			foes = rng.randi_range(1, 3) if ally else 1
		1:
			ally = rng.randf() < 0.4
			foes = rng.randi_range(3, 4) if ally else rng.randi_range(2, 3)
		2:
			ally = rng.randf() < 0.35
			foes = 6 if ally else rng.randi_range(4, 6)
		3:
			foes = rng.randi_range(7, 8)
	# how the computer crews line up: "ffa" each for itself, "pack" all on one side, "two" two sides
	var lineup := "ffa"
	if foes >= 2:
		var r := rng.randf()
		lineup = "ffa" if r < 0.5 else ("pack" if r < 0.75 and foes <= 4 else "two")
	var crews := 1 + (1 if ally else 0) + foes
	var foe_crew := clampi(int(floor(float(MAX_UNITS - 3 * (crews - foes)) / float(foes))), 1, 3)
	var my_crew := 3
	if lineup == "pack" and foes >= 2:
		my_crew = 4                     # the whole pack against you: a bigger crew of your own
	# the computers' skill: Easy 1, Normal 2, Hard 2-3, Insane 3; an ally plays at Normal
	var foe_cpu: int = [1, 2, 3, 3][level]
	var foe_hp := 100
	if lineup == "pack" and foes >= 2:
		foe_hp = 70 if level <= 1 else 85   # a pack shares one side: each of its skeletons is weaker
	elif lineup == "two":
		foe_hp = 90
	var teams := [{"name": names[0], "cpu": 0, "side": 0, "color": 0, "crew": my_crew}]
	if ally:
		teams.append({"name": names[1], "cpu": 2, "side": 0, "color": 2, "crew": my_crew})
	var half := int(ceil(foes / 2.0))
	for k in foes:
		var side := 1 + k
		if lineup == "pack":
			side = 1
		elif lineup == "two":
			side = 1 if k < half else 2
		var lvl: int = foe_cpu if level != 2 else (3 if k % 2 == 0 else 2)
		teams.append({"name": names[teams.size() % names.size()], "cpu": lvl, "side": side,
				"color": 1, "crew": foe_crew, "hp": foe_hp})   # (colours set below)
	# colours: you red, your ally green, the rest in order skipping those two
	var cols := [1, 3, 4, 5, 6, 7, 8]
	var ci := 0
	for t in teams:
		if t["side"] == 0:
			continue
		t["color"] = cols[ci % cols.size()]
		ci += 1
	var sides := {}
	for t in teams:
		sides[t["side"]] = true
	var opts := {"solo": sides.size() > 2 or ally}
	return {"teams": teams, "crew": my_crew, "opts": opts, "map": rng.randi_range(0, map_count - 1),
			"level": level, "ally": ally, "foes": foes, "lineup": lineup}

## The line on the battle's opening card, as English keys for tr(): [who, "vs %d crews" or "vs 1 crew", n, how].
static func line_parts(q: Dictionary) -> Array:
	var n := int(q.get("foes", 1))
	var how := ""
	match str(q.get("lineup", "ffa")):
		"ffa":
			how = "each crew for itself" if n > 1 else ""
		"pack":
			how = "all against you"
		"two":
			how = "two packs"
	return ["You + an ally" if q.get("ally", false) else "You", "vs 1 crew" if n == 1 else "vs %d crews", n, how]
