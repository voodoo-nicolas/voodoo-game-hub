extends SceneTree

## DEATH engine test (headless): computer-vs-computer matches on every map,
## driven through the same engine calls the game makes. Checks: a match
## ends, health never goes up, dead stay dead, the active skeleton is alive,
## craters really remove ground, walking moves a skeleton, a save restores.
## M1: each new weapon and tool in a small dug-out arena (Rib Rifle, Bone
## Scatter, Soul Seeker, Raven Swarm, Tombstone Drop, Bone Trap, Shovel,
## Chain Hook, Bat Wings, Soul Swap, Coffin Plank), ammo running out, and a
## save with set traps; the computer matches report which weapons it used.
## M2: the campaign's data (maps, unlock levels, NEW weapons), progress and
## stars, sides taking turns with two foe crews, and every mission played
## computer-vs-computer to its end.
##   godot --headless --path . --script res://tools/test_death.gd

var Engine_: GDScript = load("res://scripts/games/death/death_engine.gd")
var AI: GDScript = load("res://scripts/games/death/death_ai.gd")
var Camp: GDScript = load("res://scripts/games/death/death_campaign.gd")

var fails := 0
var think_total := 0.0
var thinks := 0
var used := {}
var m1_done := false      # a script error inside _test_m1 stops it early: that must fail too
var m2_done := false
var crates_taken := {}   # M4: crates the computer picked up, by kind

func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", what)

func _init() -> void:
	if Engine_ == null or AI == null or not Engine_.can_instantiate() or not AI.can_instantiate():
		print("DEATH TEST: FAIL (scripts do not compile)")
		quit(1)
		return
	# `-- missions=13-15`: only play those campaign missions (quick check of new ones)
	var only := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("missions="):
			var r: PackedStringArray = a.substr(9).split("-")
			for n in range(int(r[0]), int(r[-1]) + 1):
				only.append(n - 1)
	if not only.is_empty():
		_test_campaign_data()
		for i in only:
			_play_mission(i)
		print("DEATH TEST: %s (%d failures)" % ["PASS" if fails == 0 else "FAIL", fails])
		quit(0 if fails == 0 else 1)
		return
	_test_terrain()
	_test_walk_and_save()
	_test_m1()
	_check(m1_done, "M1 tests ran to the end")
	if OS.get_cmdline_user_args().has("quick"):   # `-- quick`: the engine checks only, no full matches
		print("DEATH TEST: %s (%d failures)" % ["PASS" if fails == 0 else "FAIL", fails])
		quit(0 if fails == 0 else 1)
		return
	var turns_total := 0
	var t0 := Time.get_ticks_msec()
	for m in Engine_.new().MAPS.size():
		for seed_ in ([1, 2] if m < 2 else [1]):
			turns_total += _play(m, seed_)
	_test_campaign_data()
	for i in Camp.count():
		turns_total += _play_mission(i)
	_check(m2_done, "campaign tests ran to the end")
	print("weapons the computer used: ", used)
	print("crates taken: ", crates_taken)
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
	var n := _run_match(e, "map %d seed %d" % [map_i, seed_])
	return n

## Campaign mission i, the player's crew played by the computer (Normal).
func _play_mission(i: int) -> int:
	var e = Engine_.new()
	var m: Dictionary = Camp.mission(i)
	var cfg: Array = Camp.team_cfg(i, "Bone Brigade", ["Rattlebones", "Crypt Kickers"])
	cfg[0]["cpu"] = 2
	_check(e.new_match(int(m["map"]), cfg, int(m["crew"]), int(m["seed"]), int(m["unlock"]), Camp.opts(i)), "mission %d loads" % (i + 1))
	var want := int(m["crew"])
	for f in m["foes"]:
		want += int(f["crew"])
	_check(e.units.size() == want, "mission %d: %d skeletons (got %d)" % [i + 1, want, e.units.size()])
	for u in e.units:
		_check(u["pos"].y < e.water_y, "mission %d: spawned above water" % (i + 1))
		if u["team"] > 0:
			_check(u["hp"] == int(m["foes"][u["team"] - 1].get("hp", 100)), "mission %d: foe health" % (i + 1))
	_check(e.sudden_turn == int(m.get("sudden", e.SUDDEN_TURN)), "mission %d: sudden death turn" % (i + 1))
	for w in e.WEAPON_ORDER:
		_check(e.unlocked(w) == (int(e.WEAPONS[w]["unlock"]) <= int(m["unlock"])), "mission %d: %s unlocked right" % [i + 1, w])
	return _run_match(e, "mission %d (%s)" % [i + 1, m["name"]])

func _test_campaign_data() -> void:
	var e = Engine_.new()
	_check(Camp.count() == 23, "23 missions")   # (17 until 2026-12-16: six more on the new maps)
	var last_unlock := -1
	var announced := {}
	for i in Camp.count():
		var m: Dictionary = Camp.mission(i)
		_check(int(m["map"]) >= 0 and int(m["map"]) < e.MAPS.size(), "mission %d map exists" % (i + 1))
		_check(int(m["unlock"]) >= last_unlock, "mission %d: unlocks never go back" % (i + 1))
		last_unlock = int(m["unlock"])
		for w in m["new"]:
			_check(int(e.WEAPONS[w]["unlock"]) <= int(m["unlock"]) and not announced.has(w), "mission %d: NEW %s is handed out here first" % [i + 1, w])
			announced[w] = true
		for w in e.WEAPON_ORDER:   # every weapon this mission hands out was announced by now (Shove / Skip: basic)
			if int(e.WEAPONS[w]["unlock"]) <= int(m["unlock"]) and not w in ["shove", "skip"]:
				_check(announced.has(w), "mission %d: %s announced before or at its first mission" % [i + 1, w])
	_check(last_unlock >= 7, "the campaign hands out every weapon")
	# progress
	var p := {"stars": {}}
	_check(Camp.next_mission(p) == 0 and Camp.is_open(p, 0) and not Camp.is_open(p, 1), "only mission 1 open at first")
	_check(Camp.record(p, 0, 2) and not Camp.record(p, 0, 1) and Camp.stars(p, 0) == 2, "best stars kept")
	_check(Camp.next_mission(p) == 1 and Camp.is_open(p, 1) and not Camp.is_open(p, 2), "a win opens the next mission")
	_check(Camp.record(p, 0, 3) and Camp.total_stars(p) == 3 and Camp.won(p) == 1, "star totals")
	_check(Camp.stars_for(3, 3) == 3 and Camp.stars_for(2, 3) == 2 and Camp.stars_for(1, 3) == 1 and Camp.stars_for(1, 2) == 2, "stars for crews home")
	var p2 = JSON.parse_string(JSON.stringify(p))
	_check(Camp.stars(p2, 0) == 3, "progress survives JSON")
	# two foe crews: sides take turns, the save keeps who has played
	var cfg: Array = Camp.team_cfg(8, "A", ["B", "C"])
	# (rival crews since 2026-12-15: each foe crew is its own side, they fight each other too)
	_check(cfg.size() == 3 and cfg[1]["side"] == 1 and cfg[2]["side"] == 2 and cfg[2]["color"] == 2, "two foe crews, each its own side")
	for c in cfg:
		c["cpu"] = 2
	e.new_match(2, cfg, 2, 909)
	var sides := []
	var teams_seen := {}
	for k in 6:
		sides.append(e.teams[e.turn_team]["side"])
		teams_seen[e.turn_team] = true
		e._next_team()
	var alt := true
	for k in range(1, sides.size()):
		alt = alt and sides[k] != sides[k - 1]
	_check(alt, "sides take turns with two foe crews (%s)" % str(sides))
	_check(teams_seen.size() == 3, "both foe crews get turns")
	var e2 = Engine_.new()
	e.sudden_turn = 12
	_check(e2.from_dict(JSON.parse_string(JSON.stringify(e.to_dict()))) and e2.sudden_turn == 12 and e2.teams.size() == 3, "3-crew save restores")
	m2_done = true

## Steps a computer-vs-computer match to its end with the checks; returns the turns.
func _run_match(e, label: String) -> int:
	var ai = AI.new()
	var last_side := -1
	var hp := {}
	for i in e.units.size():
		hp[i] = e.units[i]["hp"]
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
					used[plan["weapon"]] = used.get(plan["weapon"], 0) + 1
					AI.execute(e, plan)
					state = "wait"
		var evs: Array = e.step(dt)
		for ev in evs:
			if ev["t"] == "turn":
				state = ""
				_check(e.unit().is_empty() or e.unit()["alive"], "active skeleton alive")
				var sd: int = e.teams[e.turn_team]["side"]
				_check(sd != last_side, "%s: sides take turns" % label)
				last_side = sd
			elif ev["t"] == "pickup":
				crates_taken[ev["kind"]] = crates_taken.get(ev["kind"], 0) + 1
				if ev["kind"] == "hp":
					hp[ev["u"]] += int(ev["n"])   # a health crate is the one way up
			elif ev["t"] == "relic" and str(ev["w"]) == "" and int(ev["u"]) >= 0:
				hp[ev["u"]] += int(ev["n"])   # a fossil skull with no limited weapon unlocked (mission 1): +30 health
		for i in e.units.size():
			var u: Dictionary = e.units[i]
			_check(maxi(0, u["hp"]) <= hp[i], "health never rises (except by a health crate or a fossil skull)")
			hp[i] = maxi(0, u["hp"])
			if dead.has(i):
				_check(not u["alive"], "dead stay dead")
			if not u["alive"]:
				dead[i] = true
	_check(e.phase == "over", "%s ends (turn %d)" % [label, e.turn_no])
	print("%s: %d turns, winner side %d, %d buried" % [label, e.turn_no, e.winner, dead.size()])
	return e.turn_no

# -- M1 weapons and tools -----------------------------------------------------------
## A fresh 1-v-1 match with an open room dug at (1000, 700): flat floor at
## y 740, a ceiling at y 600; the mover at x 960 facing right, the foe at 1060.
func _arena(seed_: int = 3):
	var e = Engine_.new()
	e.new_match(0, [{"cpu": 0}, {"cpu": 0}], 1, seed_)
	for i in 90:
		e.step(1.0 / 60.0)
	e.terrain.carve(Vector2(1000, 670), 110)
	e.terrain.carve(Vector2(1000, 700), 110)
	e.terrain.fill_rect(Rect2(870, 740, 260, 70), 0)
	e.terrain.fill_rect(Rect2(870, 588, 260, 12), 0)
	var u: Dictionary = e.unit()
	var o: Dictionary = e.units[1 - e.active]
	u["pos"] = Vector2(960, 740)
	o["pos"] = Vector2(1060, 740)
	for x in [u, o]:
		x["air"] = false
		x["vel"] = Vector2.ZERO
	u["facing"] = 1
	u["aim"] = 0.0
	e.phase = "aim"
	e.timer = 45.0
	return e

func _run(e, secs: float) -> void:
	for i in int(secs * 60.0):
		e.step(1.0 / 60.0)

func _foe(e) -> Dictionary:
	for i in e.units.size():
		if e.units[i]["team"] != e.units[e.active]["team"] if e.active >= 0 else true:
			return e.units[i]
	return e.units[1]

func _test_m1() -> void:
	# Rib Rifle: two shots, the second keeps the turn going until fired
	var e = _arena()
	var o: Dictionary = _foe(e)
	var me: int = e.active
	e.set_weapon("rifle")
	e.unit()["aim"] = 4.0
	e.fire(1.0)
	_check(e.phase == "aim" and e.rifle_left == 1, "rifle: first shot keeps the turn")
	e.set_weapon("launcher")
	_check(e.weapon == "rifle", "rifle: can't switch before the second shot")
	e.fire(1.0)
	_check(e.phase == "retreat", "rifle: second shot ends the turn")
	_check(o["hp"] < 100, "rifle hits (foe hp %d)" % o["hp"])
	# Bone Scatter: shards after the burst
	e = _arena()
	var shards := false
	e.set_weapon("scatter")
	e.set_fuse(1)
	e.unit()["aim"] = 50.0
	e.fire(0.4)
	for i in 240:
		for ev in e.step(1.0 / 60.0):
			if ev["t"] == "shards":
				shards = true
	_check(shards, "scatter throws shards")
	_check(e.ammo_left("scatter", e.units[me]["team"]) == 2, "scatter ammo 3 -> 2")
	# Soul Seeker: lobbed up, turns onto the foe
	e = _arena()
	o = _foe(e)
	e.set_weapon("seeker")
	e.fire(0.8)
	_check(e.projectiles.is_empty(), "seeker refuses without a target")
	e.set_target(e.centre(o))
	e.unit()["aim"] = 8.0
	e.fire(0.8)
	_run(e, 4.0)
	_check(o["hp"] < 100, "seeker reaches the foe (hp %d)" % o["hp"])
	# Raven Swarm: three bombs from the sky
	e = _arena()
	o = _foe(e)
	e.terrain.carve(Vector2(1060, 560), 60)   # open the ceiling over the foe
	e.terrain.carve(Vector2(1060, 420), 160)
	e.set_weapon("ravens")
	var hp0: int = o["hp"]
	e.fire_at(Vector2(1060, 740))
	_check(e.projectiles.size() == 3, "ravens drop 3 bombs")
	_run(e, 5.0)
	_check(o["hp"] < hp0 or not o["alive"], "ravens hurt the foe")
	# Tombstone Drop: a stone stays standing
	e = _arena()
	e.terrain.carve(Vector2(1060, 560), 60)
	e.terrain.carve(Vector2(1060, 420), 160)
	e.set_weapon("tomb")
	e.fire_at(Vector2(1060, 700))
	_check(e.ammo_left("tomb", e.units[e.active]["team"]) == 0, "tomb ammo 1 -> 0")
	_run(e, 5.0)
	var stone := false
	for y in range(600, 800, 2):
		if e.terrain.material_at(1060, y) == 1:
			stone = true
	_check(stone, "tombstone left standing")
	# Bone Trap: set, armed, goes off when someone comes near
	e = _arena()
	o = _foe(e)
	o["pos"].x = 1110.0                 # clear of where the trap lands
	e.set_weapon("trap")
	e.fire(1.0)
	_run(e, 2.0)
	e.units[me]["pos"].x = 900.0       # the setter walks away
	_check(e.mines.size() == 1, "trap is set (%d)" % e.mines.size())
	var d: Dictionary = e.to_dict()
	var e2 = Engine_.new()
	_check(e2.from_dict(JSON.parse_string(JSON.stringify(d))) and e2.mines.size() == 1, "set trap survives a save")
	_check(e2.ammo_left("trap", e.units[me]["team"]) == 1, "ammo survives a save")
	_run(e, 3.0)
	o["pos"] = e.mines[0]["pos"] + Vector2(6, 0)
	o["air"] = false
	hp0 = o["hp"]
	_run(e, 3.0)
	_check(e.mines.is_empty() and o["hp"] < hp0, "trap goes off on the foe")
	# Shovel: a tunnel into the wall on the left
	e = _arena()
	var u: Dictionary = e.unit()
	u["pos"] = Vector2(912, 740)
	u["facing"] = -1
	e.terrain.fill_rect(Rect2(850, 690, 40, 50), 0)
	var x0: float = u["pos"].x
	e.set_weapon("shovel")
	e.fire(1.0)
	_check(e.phase == "act", "shovel: digging")
	_run(e, 3.0)
	_check(u["pos"].x < x0 - 50.0, "shovel tunnels (%.0f px)" % (x0 - u["pos"].x))
	_check(not e.terrain.is_solid(870, 729), "shovel removes ground")
	# Chain Hook: hangs from the ceiling, swings, lets go
	e = _arena()
	u = e.unit()
	e.set_weapon("hook")
	u["aim"] = 75.0
	e.fire(1.0)
	_check(e.on_rope(), "hook catches the ceiling")
	var r: Dictionary = u["rope"]
	var xs: float = u["pos"].x
	for i in 90:
		e.rope_swing = 1
		e.step(1.0 / 60.0)
	_check(e.on_rope() and absf(u["pos"].x - xs) > 8.0, "hook swings (%.0f px)" % absf(u["pos"].x - xs))
	_check(e.centre(u).distance_to(r["a"]) <= r["len"] + 1.5, "chain length holds")
	_check(e.phase == "aim", "hook: the turn goes on")
	e.fire(1.0)
	_check(not e.on_rope(), "fire lets go of the hook")
	# Bat Wings: lift off
	e = _arena()
	u = e.unit()
	e.set_weapon("wings")
	var y0: float = u["pos"].y
	e.fire(1.0)
	for i in 50:
		e.fly_up = true
		e.step(1.0 / 60.0)
	_check(e.flying() and u["pos"].y < y0 - 20.0, "wings lift (%.0f px)" % (y0 - u["pos"].y))
	_check(e.phase == "aim", "wings: the turn goes on")
	# Soul Swap: appears at the spot, turn ends; a spot in the ground is refused
	e = _arena()
	u = e.unit()
	e.set_weapon("swap")
	e.fire_at(Vector2(1000, 780))
	_check(e.phase == "aim" and u["pos"] != Vector2(1000, 780), "swap refuses a spot inside the ground")
	e.fire_at(Vector2(1000, 720))
	_check(u["pos"] == Vector2(1000, 720) and e.phase == "retreat", "swap moves the skeleton")
	# Coffin Plank: wood where it was put, turn ends
	e = _arena()
	e.set_weapon("plank")
	e.fire_at(Vector2(1010, 680))
	_check(e.terrain.material_at(1010, 680) == 2, "plank is wood")
	_check(e.phase == "retreat", "plank ends the turn")
	# out of ammo
	e = _arena()
	e.teams[e.turn_team]["ammo"]["keg"] = 0
	e.set_weapon("keg")
	e.fire(1.0)
	_check(e.projectiles.is_empty() and e.phase == "aim", "no ammo: refused")
	print("M1 weapons tested")
	m1_done = true
