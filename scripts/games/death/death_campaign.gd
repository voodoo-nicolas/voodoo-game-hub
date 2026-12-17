extends RefCounted

## DEATH campaign (M2, 2026-12-14; docs/claude/death.md): 12 missions on the six
## pre-made maps (15 with M4, 17 after pack v6: Ghost Ship + Catacombs; 23 after pack v10: the six new maps). Each mission hands out the weapons of its `unlock` level (the
## engine's WEAPONS "unlock"), announces the new ones on its opening card, and
## pays 1-3 stars for the skeletons you bring home. Pure data + progress
## helpers: no Nodes, headless-testable (tools/test_death.gd plays every mission).
##
## A mission: name, brief, map (engine MAPS index), crew (your skeletons),
## foes (crews: crew, cpu level 1-3, hp), unlock (weapons up to this level),
## new (weapon ids shown as NEW), seed (spawn spots + wind: the same layout on
## every try), sudden (the turn the sea starts rising; else the engine's 30),
## goal (M4: the engine's goal, e.g. protect a skeleton / win in N turns / hold N turns).
## Progress: user://death_campaign.json {"stars": {"1": 3, ...}}, mirrored to the
## account by CloudSave (score = stars in all).

const SaveUtil = preload("res://scripts/common/save_util.gd")
const PATH := "user://death_campaign.json"

const MISSIONS := [
	{"name": "First Night", "brief": "Two skeletons a side. Aim, mind the wind, fire.",
		"map": 0, "crew": 2, "foes": [{"crew": 2, "cpu": 1}], "unlock": 0, "new": ["launcher", "grenade"], "seed": 101},
	{"name": "Powder and Ribs", "brief": "A keg at your feet, a rifle in your hands, a hook to climb.",
		"map": 1, "crew": 3, "foes": [{"crew": 3, "cpu": 1}], "unlock": 1, "new": ["keg", "rifle", "hook"], "seed": 202},
	{"name": "Lantern Cliffs", "brief": "They hold the cliff top. Scatter them, or swap up beside them.",
		"map": 2, "crew": 3, "foes": [{"crew": 3, "cpu": 2}], "unlock": 2, "new": ["scatter", "swap"], "seed": 303},
	{"name": "Ossuary Steps", "brief": "Climb the steps. Leave a trap behind you.",
		# owner 2026-12-16 "mission 4 is HARD": their bones 75 health (was 100)
		"map": 3, "crew": 3, "foes": [{"crew": 3, "cpu": 2, "hp": 75}], "unlock": 3, "new": ["trap", "wings"], "seed": 404},
	{"name": "Drowned Chapel", "brief": "Low islands, rotten bridges. The sea rises early here.",
		"map": 4, "crew": 3, "foes": [{"crew": 4, "cpu": 2}], "unlock": 4, "new": ["shovel", "plank"], "seed": 505, "sudden": 20},
	{"name": "The Bell Tower", "brief": "Their bones are tougher tonight. Make every shot count.",
		"map": 5, "crew": 3, "foes": [{"crew": 3, "cpu": 2, "hp": 120}], "unlock": 5, "new": ["seeker"], "seed": 606},
	{"name": "Raven Moon", "brief": "Four against four on the old hill. Call the ravens.",
		"map": 0, "crew": 4, "foes": [{"crew": 4, "cpu": 2}], "unlock": 6, "new": ["ravens"], "seed": 707},
	{"name": "Stone Rain", "brief": "One crew too many. Drop a headstone on them.",
		"map": 1, "crew": 3, "foes": [{"crew": 4, "cpu": 2}], "unlock": 7, "new": ["tomb"], "seed": 808},
	{"name": "Two Crews", "brief": "Two rival crews and you between them. They hate each other too.",
		"map": 2, "crew": 3, "foes": [{"crew": 2, "cpu": 2}, {"crew": 2, "cpu": 2}], "unlock": 7, "new": [], "seed": 909},
	{"name": "The Deep Steps", "brief": "Their best gunners. Every weapon you have.",
		"map": 3, "crew": 3, "foes": [{"crew": 4, "cpu": 3}], "unlock": 7, "new": [], "seed": 1010},
	{"name": "High Water", "brief": "The sea starts rising at turn 10. Be quick, or be high.",
		"map": 4, "crew": 3, "foes": [{"crew": 3, "cpu": 3}], "unlock": 7, "new": [], "seed": 1111, "sudden": 10},
	{"name": "The Last Bell", "brief": "Two crews, the tower, the last bell. End the night.",
		"map": 5, "crew": 4, "foes": [{"crew": 3, "cpu": 3, "hp": 120}, {"crew": 3, "cpu": 3}], "unlock": 7, "new": [], "seed": 1212},
	# M4 (2026-12-15): missions with a goal besides "wipe them out" (engine `goal`)
	{"name": "The Bellkeeper", "brief": "Keep the Bellkeeper standing. If the Bellkeeper falls, the night is lost.",
		"map": 2, "crew": 3, "foes": [{"crew": 3, "cpu": 2}], "unlock": 7, "new": [], "seed": 1313,
		"goal": {"k": "protect", "vip": "Bellkeeper"}},
	{"name": "Before the Tide", "brief": "Win before your 8th turn is over. After that the tide takes the island.",
		"map": 4, "crew": 3, "foes": [{"crew": 3, "cpu": 2}], "unlock": 7, "new": [], "seed": 1414,
		"goal": {"k": "limit", "n": 8}},
	{"name": "Hold the Hill", "brief": "Two tough crews. You don't have to beat them: stay standing for 6 turns.",
		"map": 0, "crew": 3, "foes": [{"crew": 3, "cpu": 3, "hp": 150}, {"crew": 3, "cpu": 3, "hp": 150}], "unlock": 7, "new": [],
		"seed": 1515, "goal": {"k": "survive", "n": 6}},
	# after pack v6: the two newer maps (Ghost Ship, Catacombs) and a fossil-skull goal
	{"name": "Grave Robbers", "brief": "Two fossil skulls lie in the wreck. Break both before their crew breaks one.",
		"map": 6, "crew": 3, "foes": [{"crew": 3, "cpu": 2}], "unlock": 7, "new": [], "seed": 1616,
		"goal": {"k": "relics", "n": 2}},
	{"name": "The Catacombs", "brief": "Two crews on the hill over the catacombs. The galleries below are cover, or a grave.",
		# (was "Two crews hide in the galleries under the hill. Dig them out."; since 2026-12-16 crews start under the open sky)
		"map": 7, "crew": 4, "foes": [{"crew": 3, "cpu": 3}, {"crew": 3, "cpu": 3}], "unlock": 7, "new": [],
		"seed": 1717, "sudden": 18},
	# after pack v10 (2026-12-16): the six new maps (Heather's ideas), each mission under its own sky ("sky",
	# "fog": engine opts). Missions 18-23; no new badge (975 of the 1000-point cap).
	{"name": "The Old Cemetery", "brief": "They hide among the graves. The vault under the hill has room for one more crew.",
		"map": 8, "crew": 3, "foes": [{"crew": 4, "cpu": 2}], "unlock": 7, "new": [], "seed": 1818, "sky": "night"},
	{"name": "Witch's Brew", "brief": "Thick fog on the bog. The black water takes anyone who slips.",
		"map": 9, "crew": 3, "foes": [{"crew": 3, "cpu": 3}], "unlock": 7, "new": [], "seed": 1919, "sudden": 16,
		"sky": "gloom", "fog": 2},
	{"name": "The Witch Doctor", "brief": "Two crews want the hill. Break both fossil skulls before they do.",
		"map": 10, "crew": 3, "foes": [{"crew": 3, "cpu": 2}, {"crew": 2, "cpu": 2}], "unlock": 7, "new": [], "seed": 2020,
		"goal": {"k": "relics", "n": 2}, "sky": "dusk"},
	{"name": "Cathedral Ruins", "brief": "Keep the Abbot standing among the broken pillars. If the Abbot falls, the night is lost.",
		"map": 11, "crew": 3, "foes": [{"crew": 4, "cpu": 3}], "unlock": 7, "new": [], "seed": 2121,
		"goal": {"k": "protect", "vip": "Abbot"}, "sky": "dusk"},
	{"name": "Castle Ruins", "brief": "Their crew holds the keep. Beat them before your 10th turn is over.",
		"map": 12, "crew": 4, "foes": [{"crew": 4, "cpu": 3, "hp": 120}], "unlock": 7, "new": [], "seed": 2222,
		"goal": {"k": "limit", "n": 10}, "sky": "gloom"},
	{"name": "The Sunken Temple", "brief": "The last night. Two crews, and the temple sinks a little more every turn.",
		"map": 13, "crew": 4, "foes": [{"crew": 4, "cpu": 3, "hp": 130}, {"crew": 3, "cpu": 3}], "unlock": 7, "new": [],
		"seed": 2323, "sudden": 14, "sky": "night", "fog": 2},
]
const FOE_NAMES := ["Rattlebones", "Crypt Kickers"]

static func count() -> int:
	return MISSIONS.size()

static func mission(i: int) -> Dictionary:
	return MISSIONS[clampi(i, 0, MISSIONS.size() - 1)]

# -- progress --------------------------------------------------------------------
static func load_progress() -> Dictionary:
	var d = SaveUtil.read(PATH)
	if not (d is Dictionary):
		d = {}
	var st := {}
	var raw = d.get("stars", {})
	if raw is Dictionary:
		for k in raw:
			st[str(k)] = clampi(int(raw[k]), 0, 3)   # JSON numbers come back as floats
	var out := {"stars": st}
	if d.has("run"):
		out["run"] = clampi(int(d["run"]), 0, MISSIONS.size() - 1)
	return out

static func save_progress(p: Dictionary) -> void:
	SaveUtil.write(PATH, p)

static func stars(p: Dictionary, i: int) -> int:
	return int(p.get("stars", {}).get(str(i + 1), 0))

static func total_stars(p: Dictionary) -> int:
	var n := 0
	for k in p.get("stars", {}):
		n += int(p["stars"][k])
	return n

static func won(p: Dictionary) -> int:
	var n := 0
	for i in MISSIONS.size():
		if stars(p, i) > 0:
			n += 1
	return n

## The first mission not won yet (all won: the last one).
static func next_mission(p: Dictionary) -> int:
	for i in MISSIONS.size():
		if stars(p, i) == 0:
			return i
	return MISSIONS.size() - 1

## CONTINUE on the Landing (owner 2026-12-15: "click campaign can make 2 options pop out, continue or new"):
## the mission the current run is on ("run", set by NEW and moved on by each win), else the first not won.
static func continue_mission(p: Dictionary) -> int:
	if p.has("run"):
		return clampi(int(p["run"]), 0, MISSIONS.size() - 1)
	return next_mission(p)

## NEW: a fresh run from Mission 1. The stars stay (they are your best; the account copy keeps the
## higher score anyway, so wiping them would not hold).
static func new_run(p: Dictionary) -> void:
	p["run"] = 0

## A win moves the run on (never back: replaying an earlier grave from the cemetery keeps the run).
static func advance_run(p: Dictionary, i: int) -> void:
	p["run"] = maxi(int(p.get("run", next_mission(p))), mini(i + 1, MISSIONS.size() - 1))

## Open: every mission won (in any order: cloud copies may differ), and the next one.
static func is_open(p: Dictionary, i: int) -> bool:
	return stars(p, i) > 0 or i <= next_mission(p)

## Records a result; returns true when it beat the old best.
static func record(p: Dictionary, i: int, st: int) -> bool:
	if st <= stars(p, i):
		return false
	p["stars"][str(i + 1)] = st
	return true

## Stars for a win: 3 = nobody lost, 2 = at least half your crew home, 1 = a win.
static func stars_for(alive: int, crew: int) -> int:
	if alive >= crew:
		return 3
	if alive * 2 >= crew:
		return 2
	return 1

# -- a match ----------------------------------------------------------------------
## The engine's team list for mission i: you are team 0 (side 0, red), foes on side 1.
static func team_cfg(i: int, you_name: String, foe_names: Array) -> Array:
	var m := mission(i)
	var cfg := [{"name": you_name, "cpu": 0, "side": 0, "color": 0, "crew": int(m["crew"])}]
	var foes: Array = m["foes"]
	for k in foes.size():
		var f: Dictionary = foes[k]
		# each foe crew is its own side (owner 2026-12-15: two crews must fight each other too)
		cfg.append({"name": foe_names[k % foe_names.size()], "cpu": int(f["cpu"]), "side": 1 + k, "color": 1 + k,
				"crew": int(f["crew"]), "hp": int(f.get("hp", 100))})
	return cfg

static func opts(i: int) -> Dictionary:
	var m := mission(i)
	var o := {}
	if m.has("sudden"):
		o["sudden"] = int(m["sudden"])
	if m.has("goal"):
		o["goal"] = (m["goal"] as Dictionary).duplicate()
	if m.has("sky"):
		o["sky"] = str(m["sky"])
	if m.has("fog"):
		o["fog"] = int(m["fog"])
	if (m["foes"] as Array).size() > 1:
		o["solo"] = true   # you out = the match is over (the rival crews don't play on)
	return o

## The weapons this mission hands out, in grid order.
static func arsenal(i: int, order: Array, weapons: Dictionary) -> Array:
	var out := []
	for w in order:
		if int(weapons[w]["unlock"]) <= int(mission(i)["unlock"]):
			out.append(w)
	return out
