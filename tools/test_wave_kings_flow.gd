extends SceneTree

## Wave Kings, the game around the races (headless, a minute or two): the six cups and what opens them, a race kept in
## the middle and taken up again, practice laps with medals and a ghost, what is earned and what is bought, the demo,
## a subscriber, two devices' progress put together.
##   godot --headless --path . --script res://tools/test_wave_kings_flow.gd
## Run it with APPDATA on an EMPTY folder (it writes prefs, saves, stats and badges).

const GAME := "res://scenes/games/wave_kings/wave_kings.tscn"
var fails := 0
var g

func ok(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		print("FAIL: ", what)

func _initialize() -> void:
	_run()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _step(n: int, until_done := true) -> void:
	for b in g.engine.boats:
		b.human = false
	for i in n:
		g.engine.step(1.0 / 60.0)
		if g.mode == "practice" and g.engine.t >= 0.0:
			g.ghosts.record(g.engine.boat(0), g.engine.t - g.engine.boat(0).lap_t0)
		g._events()
		if until_done and g.engine.done:
			break

## The computer drives the race to its end, without drawing it. place = who the player shall have been.
func _drive(place: int = 0) -> void:
	_step(60 * 420)
	ok(g.engine.done, "%s: the race never ended" % g.engine.track.id)
	if place > 0:
		var ids: Array = g.engine.results()
		ids.erase(0)
		ids.insert(place - 1, 0)
		for i in ids.size():
			g.engine.boat(ids[i]).place = i + 1
			g.engine.boat(ids[i]).finish_time = 60.0 + i
			g.engine.boat(ids[i]).finished = true
	g._show_result()

func _new_game() -> void:
	if g != null:
		g.queue_free()
		await _frames(3)
	g = load(GAME).instantiate()
	root.add_child(g)
	await _frames(4)
	if g.info:
		g.info.close()

func _run() -> void:
	if FileAccess.file_exists("user://auth_session.json"):
		print("FAIL: a signed-in user folder; point APPDATA at an empty one")
		quit(2)
		return
	OS.set_environment("HUB_DEMO", "0")
	OS.set_environment("HUB_SUB", "0")
	await _frames(2)
	await _new_game()
	var Tracks = g.Tracks
	var Unlocks = g.Unlocks
	# a new player: the first cup; the others wait for the one before
	ok(g.cup_open(0) and range(1, 6).all(func(i): return not g.cup_open(i)), "a new player starts with the first cup")
	g.start_cup(5)
	ok(g.cup.is_empty() or int(g.cup.cup) == 0, "a closed cup does not start")
	g.start_cup(0)
	g.home.hide_home()
	# race one, left half way: everybody is back where they were
	_step(60 * 30, false)
	var was: Array = g.engine.boats.map(func(b): return [b.pos, b.prog, b.place, b.boost])
	var t_was: float = g.engine.t
	g._save_game()
	await _new_game()
	g._load_saved_game()
	ok(absf(g.engine.t - t_was) < 0.01 and g._hold > 0.0, "a race is taken up where it was left (%.2f, %.2f)" % [g.engine.t, t_was])
	for i in 6:
		var b = g.engine.boat(i)
		ok(b.pos.distance_to(was[i][0]) < 0.05 and absf(b.prog - was[i][1]) < 0.05 and b.place == was[i][2] and absf(b.boost - was[i][3]) < 0.01, "boat %d is back in its place" % i)
	if OS.get_cmdline_user_args().has("--quick"):      # the second half only
		await _later()
		return
	# the whole cup, won
	var races: int = Tracks.CUPS[0].tracks.size()
	for r in races:
		ok(g.track_i == int(Tracks.race_of(0, r).track), "race %d runs on its course" % (r + 1))
		var purse: int = g.coins()
		_drive(1)
		ok(g.coins() > purse, "race %d pays coins" % (r + 1))
		if r < races - 1:
			ok(FileAccess.file_exists(g.SAVE_PATH), "the cup is kept between races")
			g.on_next()
	ok(g.cup_place(0) == 1 and g.cup_open(1) and not g.cup_open(2), "winning the first cup opens the Harbor Cup")
	ok(not FileAccess.file_exists(g.SAVE_PATH), "the cup is over: nothing to resume")
	ok(g.result.visible, "the card shows")
	g.on_next()
	ok(int(g.cup.cup) == 1 and int(g.cup.race) == 0, "NEXT CUP starts the second cup")
	# every race of every cup starts, the right way round
	for c in Tracks.CUPS.size():
		for r in Tracks.CUPS[c].tracks.size():
			g.cup = {"cup": c, "race": r, "points": [0, 0, 0, 0, 0, 0]}
			g._cup_stage()
			var want: Dictionary = Tracks.race_of(c, r)
			ok(g.track_i == int(want.track) and bool(g.engine.track.mirror) == bool(want.mirror) and g.engine.laps == int(want.laps), "cup %d race %d" % [c, r])
	g.prefs.cups = {"lakeside": 1, "harbor": 5}
	ok(g.cup_open(1) and not g.cup_open(2), "fifth place does not open the next cup")
	# the hulls: the player's own, all three on the water, both people the same in a split screen
	for id in ["marlin", "skate", "wasp"]:
		g.choose("boat", id)
		g.start("race", 1)
		var types: Array = g.engine.boats.map(func(b): return b.type)
		ok(types[0] == str(Unlocks.item("boat", id).type) and ["speed", "hydro", "jet"].all(func(t): return t in types), "%s: hulls %s" % [id, types])
		g.start("versus", 1)
		ok(g.engine.boat(0).type == g.engine.boat(1).type, "two people, the same hull")
	g.choose("boat", "marlin")
	# single race and Knockout
	g.prefs.rule = "ko"
	g.start("race", 4)
	ok(g.engine.rule == "ko" and g.engine.boats.size() == 6, "a Knockout with six")
	_drive()
	g.prefs.rule = "race"
	g.on_next()
	ok(g.racing and not g.result.visible and g.engine.t < 0.0, "RACE AGAIN")
	await _later()

func _later() -> void:
	var Tracks = g.Tracks
	var Unlocks = g.Unlocks
	# practice: laps without end, a medal, a ghost
	g.prefs.medals = {}
	g.prefs.best = {}
	var p0: int = g.coins()
	g.start("practice", Tracks.SCHOOL)
	ok(g.engine.boats.size() == 1 and g.engine.track.id == "school", "alone in the Training Bay")
	_step(60 * 90, false)
	var id: String = g.engine.track.id
	ok(g.best_time(Tracks.SCHOOL) > 20.0, "the best lap is kept (%.2f)" % g.best_time(Tracks.SCHOOL))
	ok(int(g.prefs.medals.get(id, 0)) in [1, 2, 3], "a medal for a good lap (%s, best %.2f, gold %.2f)" % [g.prefs.medals, g.best_time(Tracks.SCHOOL), Tracks.medal_time(Tracks.SCHOOL, 1)])
	ok(g.coins() > p0, "a medal pays")
	ok(not g.engine.done, "practice has no end")
	ok(g.ghosts.of(id).size() == 1 and g.world.ghosts.size() == 1, "the best lap rides again")
	ok(absf(g.ghosts.best_ms(id) / 1000.0 - g.best_time(Tracks.SCHOOL)) < 0.05, "the ghost is the best lap")
	print("  practice: best %.2f s, medal %s, %d coins" % [g.best_time(Tracks.SCHOOL), g.prefs.medals.get(id, 0), g.coins() - p0])
	var kept := FileAccess.get_file_as_string(g.SAVE_PATH)
	g._save_game()
	ok(FileAccess.get_file_as_string(g.SAVE_PATH) == kept and kept != "", "practice leaves the cup under way alone")
	await _new_game()
	ok(g.ghosts.of(id).size() == 1, "the ghost is there next time")
	# shop
	g.prefs.coins = 600
	ok(g.buy("boat", "varnish") and g.worn("boat") == "varnish" and g.coins() == 100, "a boat is bought with coins")
	ok(not g.buy("boat", "varnish") and not g.buy("boat", "gold") and not g.buy("trail", "fire") and not g.buy("boat", "bull"), "not twice, nothing that must be earned, nothing too dear")
	g.HomeKit.access_test = 1
	ok(not g.owns("trail", "sparks"), "a subscriber's Garage has only what was taken from the Shop")
	ok(g.buy("trail", "sparks") and g.worn("trail") == "sparks" and g.coins() == 100, "a subscriber takes it for nothing and wears it")
	ok(not g.buy("boat", "gold"), "earned things are not given away")
	var menu = g._menu()
	ok(menu != null and menu._owned("boat").map(func(x): return x.id) == ["marlin", "skate", "wasp", "varnish"] and menu._owned("trail").map(func(x): return x.id).slice(0, 2) == ["none", "sparks"], "the Garage lists what is owned (%s, %s)" % [menu._owned("boat").map(func(x): return x.id), menu._owned("trail").map(func(x): return x.id)])
	for door in ["Garage", "Shop"]:
		ok(menu.screens["landing"].find_child(door, true, false) != null, "the Landing has a door to the %s" % door)
	for kind in Unlocks.KINDS:
		ok(not Unlocks.wares(kind).is_empty() and Unlocks.wares(kind).all(func(it): return it.has("need") or int(it.price) > 0), "the Shop shows only what there is to get (%s)" % kind)
	g.HomeKit.access_test = 0
	ok(g.worn("trail") == "none" and g.worn("boat") == "varnish", "the subscription ends: back to what is their own")
	# earned
	g.prefs.medals = {}
	for i in 6:
		g.prefs.medals[str(Tracks.TRACKS[i].id)] = 1
	ok(g.owns("boat", "gold"), "six gold laps earn the Golden Wave")
	# two devices
	var a := {"cups": {"lakeside": 2, "harbor": 1}, "best": {"mirror": 60.0}, "medals": {"mirror": 2}, "owned_boat": ["varnish"], "coins": 50}
	var b := {"cups": {"lakeside": 1}, "best": {"mirror": 55.0, "coral": 70.0}, "medals": {"mirror": 1}, "owned_boat": ["bull"], "coins": 900, "got": ["trail:sparks"]}
	var m: Dictionary = g._merge_progress(a, b)
	ok(int(m.cups.lakeside) == 1 and int(m.cups.harbor) == 1 and float(m.best.mirror) == 55.0 and int(m.medals.mirror) == 1 and m.owned_boat.size() == 2 and "trail:sparks" in m.got, "two devices' progress is put together (%s)" % str(m))
	# damaged prefs do not stop the game
	g._take_prefs({"cups": 5, "best": [], "owned_boat": "x", "boat": "nothing", "track": 99, "coins": "a"})
	g._check_prefs()
	ok(g.worn("boat") == "marlin" and int(g.prefs.track) < Tracks.count(), "damaged prefs are put right")
	# the name
	g._pick_name("someone@mail.com")
	ok(str(g.prefs.name) == "" and not str(g.my_name()).contains("@"), "an email is no name")
	g._pick_name("  nico ")
	ok(g.my_name() == "nico", "a typed name is used")
	# split screen
	g.start("versus", 0)
	ok(g.engine.people_n == 2 and g.engine.boat(1).human and g.huds[1].visible, "two people, two halves")
	_drive()
	print("WAVE KINGS FLOW TEST: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails else 0)
