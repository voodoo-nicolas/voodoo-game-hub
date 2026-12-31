extends SceneTree

## City Defense RELOADED, the harder rules (owner 2026-12-30): each new enemy does what the game says, difficulties
## and old saves. Uses user:// for the progress check: run it on a throwaway APPDATA.
##   godot --headless --path . --script res://tools/test_city_defense_harder.gd

const E = preload("res://scripts/games/city_defense/city_defense_reloaded_engine.gd")
const R = preload("res://scripts/games/city_defense/city_defense_reloaded.gd")
const SaveUtil = preload("res://scripts/common/save_util.gd")
var fails := 0

func ok(cond: bool, what: String) -> void:
	print("  ok   " if cond else "  FAIL ", what)
	fails += 0 if cond else 1

## A mission in its first wave with nothing left to fly in, and one building on pad `at`.
func _field(kind: String, lvl: int = 1, diff: int = 1, at: int = 3) -> Object:
	var e = E.new()
	e.difficulty = diff
	e.reset(6, Vector2(1532, 556), 5)
	for s in e.slots:
		s.kind = ""
	e.go()
	e.step(0.01)
	e.to_spawn = 0
	if kind != "":
		e._put(at, kind)
		e.slots[at].lvl = lvl
	return e

func _plane(e, kind: String, x: float, y: float = 150.0) -> Dictionary:
	var p: Dictionary = e._make_plane(kind, Vector2(x, y), 1, false)
	p.t = 99.0
	return p

func _count(e, secs: float, what: String) -> int:
	var n := 0
	for i in int(secs * 30.0):
		for ev in e.step(1.0 / 30.0):
			if ev[0] == what:
				n += 1
	return n

func _init() -> void:
	# Jammer
	var e = _field("auto")
	var gx: float = e.slots[3].x
	var j := _plane(e, "jammer", gx - 60.0)
	ok(_count(e, 2.0, "auto") == 0, "a jammer overhead silences an auto cannon")
	j.p.x = gx + 700.0
	ok(_count(e, 2.0, "auto") > 0, "it fires again once the jammer is past")
	e = _field("cannon")
	_plane(e, "jammer", e.slots[3].x)
	ok(e.fire(Vector2(e.slots[3].x, 200)), "your own cannon fires under a jammer")
	# Ironclad
	e = _field("")
	var c := _plane(e, "ironclad", 700.0)
	e._bullet(Vector2(700, 400), c, 1, [])
	ok(c.hp == 6, "a light automatic hit bounces off an ironclad")
	e._bullet(Vector2(700, 400), c, 2, [])
	ok(c.hp == 4, "a heavy one doesn't")
	e.blasts.append({"p": c.p, "t": 0.2, "dur": 0.7, "r": 60.0, "dmg": 1, "hit": [], "kind": "player"})
	e._step_blasts(0.0, [])
	ok(c.hp == 3, "your own Lv 1 shell hurts it")
	# Diver
	e = _field("auto")
	e.slots[3].reload = 99.0
	var hp: int = e.slots[3].hp
	var d := _plane(e, "diver", e.slots[3].x - 200.0)
	d.t = 0.0
	_count(e, 0.1, "")
	ok(d.dive != null and is_equal_approx(d.dive.x, e.slots[3].x), "a diver picks an automatic gun")
	_count(e, 4.0, "")
	ok(e.integrity < 100 and (e.slots[3].kind == "" or e.slots[3].hp < hp) and not e.planes.has(d), "it crashes into it")
	# Hive
	e = _field("")
	var h := _plane(e, "hive", 700.0)
	e._plane_down(h, [])
	ok(e.projs.filter(func(p): return p.kind == "drone").size() == 3, "a hive bursts into three drones")
	# Pay and price
	for diff in 3:
		e = _field("", 1, diff)
		var c0: int = e.coins
		e._plane_down(_plane(e, "fighter", 500.0), [], true)
		var auto_pay: int = e.coins - c0
		e._plane_down(_plane(e, "fighter", 500.0), [], false)
		var own_pay: int = e.coins - c0 - auto_pay
		ok(own_pay == 10 and (auto_pay == 10 if diff == 0 else auto_pay < 10), "%s: your kill pays 10, an automatic one %d" % [E.DIFFICULTY[diff].name, auto_pay])
		var first: int = e.build_cost("auto")
		e._put(0, "auto")
		ok(e.build_cost("auto") == first if diff == 0 else e.build_cost("auto") > first, "%s: auto cannon %d, then %d" % [E.DIFFICULTY[diff].name, first, e.build_cost("auto")])
	# Every kind a mission names exists; Easy 1-6 has none of the new ones
	var bad := 0
	for m in E.MISSIONS.size():
		for row in E.MIX[m] + (E.MIX_EXTRA[m] if m < E.MIX_EXTRA.size() else []):
			if row[0] != "swarm" and not E.PLANES.has(row[0]):
				bad += 1
		if not E.BOSSES.has(E.MISSIONS[m].boss) or not R.BOSS_NAMES.has(E.MISSIONS[m].boss):
			bad += 1
		if m < 6:
			for row in E.MIX[m]:
				if row[0] in R.KIND_NAMES:
					bad += 1
	ok(bad == 0, "mission tables name real planes and bosses")
	const V = preload("res://scripts/games/city_defense/city_defense_view.gd")
	ok([R.MUSIC, V.SKY, V.TINT, V.LIGHTS, E.MIX].all(func(a): return a.size() == E.MISSIONS.size()) and V.Data.SPOTS.size() + V.War.SPOTS.size() == E.MISSIONS.size(), "one music, sky, light, town and mix per mission")
	# Saves
	e = _field("cannon", 2, 2)
	e.state = "prep"
	var snap: Dictionary = JSON.parse_string(JSON.stringify(e.snapshot()))
	var e2 = E.new()
	ok(e2.restore(snap, Vector2(1532, 556)) and e2.difficulty == 2 and e2.mission == 6, "Resume keeps the difficulty")
	snap.erase("difficulty")
	e2.restore(snap, Vector2(1532, 556))
	ok(e2.difficulty == 0, "a mission saved before the difficulties resumes as Easy")
	SaveUtil.write(R.PROGRESS_PATH, {"unlocked": 4, "best": [932, 1507, 2042, 3597, 0, 0]})
	var p: Dictionary = R.progress()
	ok(int(p.unlocked) == 5 and p.stars == [1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0] and p.diff == 1, "an old save with mission 4 won opens mission 5")
	SaveUtil.write(R.PROGRESS_PATH, {"unlocked": 6, "best": [1, 1, 1, 1, 1, 9]})
	ok(int(R.progress().unlocked) == 7, "an old save with mission 6 won opens mission 7")
	SaveUtil.write(R.PROGRESS_PATH, {})
	ok(int(R.progress().unlocked) == 1, "a new player starts at mission 1")
	print("FAILS: %d" % fails)
	quit(1 if fails > 0 else 0)
