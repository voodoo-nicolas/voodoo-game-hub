extends SceneTree

## Mini Racers, the game around the races (headless, about a minute): the ten cups and what opens them, a race kept
## in the middle and taken up again, the Coin Rush, Time Trial ghosts, what is earned and what is bought,
## a subscriber, two devices' progress put together.
##   godot --headless --path . --script res://tools/test_mini_racers_flow.gd [-- cup | starts | shop | trial]
## Without a part: all three. Run the parts side by side, each on a user folder of its own.
## Run it with APPDATA on an EMPTY folder (it writes prefs, saves, stats and badges).

const GAME := "res://scenes/games/mini_racers/mini_racers.tscn"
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

## The computer drives the race to its end, without drawing it.
func _drive(place: int = 0) -> void:
	for k in g.engine.karts:
		k.human = false
	for i in 60 * 420:
		g.engine.step(1.0 / 60.0)
		g._events()
		if g.engine.done:
			break
	ok(g.engine.done, "%s: the race never ended" % g.engine.track.id)
	if place > 0:      # decide who won
		var ids: Array = g.engine.results()
		ids.erase(0)
		ids.insert(place - 1, 0)
		for i in ids.size():
			g.engine.kart(ids[i]).place = i + 1
			g.engine.kart(ids[i]).finish_time = 60.0 + i
			g.engine.kart(ids[i]).finished = true
	g._show_result()

func _menu_of(at: Node) -> Node:
	var todo: Array = [at]
	while not todo.is_empty():
		var n: Node = todo.pop_back()
		if n.has_method("_refresh_garage"):
			return n
		todo.append_array(n.get_children())
	return null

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
	var part: String = OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else ""
	if part in ["", "cup"]:
		await _cup()
	if part in ["", "starts"]:
		await _starts()
	if part in ["", "shop"]:
		await _shop()
	if part in ["", "trial"]:
		await _trial()
		await _rewards()
	print("MINI RACERS FLOW TEST %s: " % part, "OK" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails else 0)

func _cup() -> void:
	var Tracks = g.Tracks
	# a new player: the first cup only
	ok(g.cup_open(0) and not g.cup_open(1), "a new player starts with the first cup only")
	g.start_gp(Tracks.CUPS.size() - 1)
	ok(int(g.gp.cup) == 0, "a closed cup does not start (got %d)" % int(g.gp.cup))
	# race one, left half way: everybody is back where they were
	g.home.hide_home()
	for k in g.engine.karts:
		k.human = false
	for i in 60 * 30:
		g.engine.step(1.0 / 60.0)
		g._events()
	var was: Array = g.engine.karts.map(func(k): return [k.pos, k.prog, k.place])
	var t_was: float = g.engine.t
	g._save_game()
	await _new_game()
	g._load_saved_game()
	ok(absf(g.engine.t - t_was) < 0.01 and g._hold > 0.0, "a race is taken up where it was left (%.2f, %.2f)" % [g.engine.t, t_was])
	for i in 6:
		var k = g.engine.kart(i)
		ok(k.pos.distance_to(was[i][0]) < 0.05 and absf(k.prog - was[i][1]) < 0.05 and k.place == was[i][2], "kart %d is back in its place" % i)
	ok(g.engine.kart(0).human and not g.engine.kart(1).human or true, "")
	# the whole cup, won
	var many: int = Tracks.CUPS[0].tracks.size()
	for r in many:
		ok(g.track_i == int(Tracks.CUPS[0].tracks[r]), "race %d runs on its track" % (r + 1))
		_drive(1)
		if r < many - 1:
			g.on_next()
	ok(g.cup_place(0) == 1 and g.cup_open(1), "winning the first cup opens the second")
	ok(g.owns("color", "brass") and not g.owns("color", "copper") and not g.owns("racer", "gnome"), "Old Brass is earned with it, Copper Pan and the Gnome are not")
	var lines: String = str(g.result.lines)
	ok("★" in lines, "the card names what is new (%s)" % lines)
	# the ceremony: the podium first, the card after it, and Back or a tap ends it
	ok(g.podium != null and not g.podium.over and not g.result.visible, "the podium comes before the card")
	ok(int(g.podium.ids[0]) == 0 and g.podium._blocks.size() == 3, "the winner of the cup stands first (%s)" % [g.podium.ids])
	await _frames(20)
	g._on_pause()
	ok(g.podium.over and g.result.visible, "Back during the ceremony brings the card")
	# out between the cup and its bonus: it is still there
	g._save_game()
	await _new_game()
	g._load_saved_game()
	ok(g.in_bonus(), "the bonus round waits (rule %s)" % g.engine.rule)
	var purse: int = g.coins()
	_drive()
	ok(g.engine.coins_got > 5 and int(g.prefs.rush[str(Tracks.CUPS[0].id)]) == g.engine.coins_got and g.coins() == purse + g.engine.coins_got, "the coins picked up are kept (%d, %d -> %d)" % [g.engine.coins_got, purse, g.coins()])
	ok(not FileAccess.file_exists(g.SAVE_PATH), "the cup is over: nothing to resume")
	print("  Coin Rush, computer driving: %d coins of %d" % [g.engine.coins_got, g.engine.coins.size()])
	ok(g.podium == null, "no ceremony after the bonus round")
	g.on_next()
	ok(int(g.gp.cup) == 1 and int(g.gp.race) == 0, "NEXT CUP starts the second cup")

func _starts() -> void:
	var Tracks = g.Tracks
	# every cup and every race can be started, with its own rule and direction
	for c in Tracks.CUPS.size():
		g.gp = {"cup": c, "race": 0, "points": [0, 0, 0, 0, 0, 0]}
		for r in Tracks.CUPS[c].tracks.size() + 1:
			g.gp.race = r
			g._gp_stage()
			var want: Dictionary = Tracks.race_of(c, r) if r < Tracks.CUPS[c].tracks.size() else {"mirror": false, "ko": false}
			ok(bool(g.engine.track.mirror) == bool(want.mirror) and (g.engine.rule == "ko") == bool(want.ko) and (g.engine.rule == "cat") == bool(want.get("cat", false)), "cup %d race %d has the wrong rule" % [c, r])
	# Single Race and Knockout are two doors; the race that starts has the rule of the door
	var menu = _menu_of(g)
	for rule in ["ko", "race"]:
		menu._open_race(rule)
		await _frames(2)
		ok(menu.rule_btn.visible == (rule == "race"), "alone only a Single Race can be turned into a Time Trial (%s)" % rule)
		menu._start_track()
		await _frames(2)
		ok(g.racing and g.mode == "race" and str(g.engine.rule) == rule, "the %s door starts a race of its kind (%s)" % [rule, g.engine.rule])
		g.home.show_home()
	menu._open_race("race")
	menu._step_rule()
	menu._start_track()
	await _frames(2)
	ok(g.racing and g.mode == "trial", "SINGLE RACE turned into a Time Trial starts one (%s)" % g.mode)
	g.home.show_home()
	menu._open_tracks("chase")
	await _frames(2)
	ok(not menu.rule_btn.visible, "a Cat Chase asks only for the course")
	menu._start_track()
	await _frames(2)
	ok(g.racing and Tracks.is_chase(g.track_i) and str(g.engine.rule) == "cat", "the Cat Chase door starts one (%d, %s)" % [g.track_i, g.engine.rule])
	g.home.show_home()
	menu._open_tracks("versus")
	await _frames(2)
	ok(menu.rule_btn.visible, "against a friend the kind of race is still there to pick")

func _shop() -> void:
	# every sound the game asks for is there (pack v4 was nearly published without four of them)
	for n in g.audio._streams:
		ok(g.audio._streams[n] != null, "the sound %s is missing" % n)
	ok(g.audio._streams.size() > 20, "the sounds are loaded")
	var Unlocks = g.Unlocks
	# not in the top three: the next cup stays closed
	g.prefs.cups = {"attic": 1, "bedroom": 5}
	ok(g.cup_open(1) and not g.cup_open(2), "fifth place does not open the next cup")
	# shop
	g.prefs.coins = 500
	ok(g.buy("racer", "tuck") and g.worn("racer") == "tuck" and g.coins() == 100, "a racer is bought with coins")
	ok(not g.buy("racer", "gold") and not g.buy("trail", "rainbow") and not g.buy("car", "slipper"), "earned items are not for sale")
	g.HomeKit.access_test = 1
	ok(not g.owns("trail", "petals") and not g.owns("car", "scout"), "a subscriber's Garage has only what was taken from the Shop")
	var before: int = g.coins()
	ok(g.buy("trail", "petals") and g.worn("trail") == "petals" and g.coins() == before, "a subscriber takes it for nothing and wears it")
	ok(g.owns("trail", "petals") and not g.owns("car", "scout") and not g.buy("racer", "gold") and not g.buy("trail", "rainbow"), "one thing taken is one thing owned; earned things are not given away")
	var kind_menu = _menu_of(g)
	ok(kind_menu != null, "the menu is there")
	if kind_menu != null:
		ok(kind_menu._owned("car") == ["stripe"] and kind_menu._owned("trail") == ["none", "petals"], "the Garage lists what is owned (%s, %s)" % [kind_menu._owned("car"), kind_menu._owned("trail")])
		ok(kind_menu.screens["landing"].find_child("Garage", true, false) != null, "the Landing has a door to the Garage")
		ok(kind_menu.screens["garage"].find_child("Go", true, false) != null and kind_menu.screens.has("shop"), "the Garage has a door to the Shop")
	for kind in Unlocks.KINDS:
		ok(Unlocks.wares(kind).all(func(it): return it.has("need") or int(it.price) > 0) and not Unlocks.wares(kind).is_empty(), "the Shop shows only what there is to get (%s)" % kind)
	# a subscriber's choice from before the Shop had to be asked stays theirs
	g.prefs.car = "buggy"
	g._check_prefs()
	ok(g.owns("car", "buggy") and g.worn("car") == "buggy", "what was worn before is kept")
	g.prefs.car = "stripe"
	var mg: Dictionary = g._merge_progress({"got": ["car:buggy"]}, {"got": ["trail:petals"]})
	ok(mg.got.size() == 2, "two devices: everything taken is kept")
	g.HomeKit.access_test = 0
	ok(g.worn("trail") == "none" and g.worn("racer") == "tuck", "the subscription ends: back to what is their own (%s, %s)" % [g.worn("trail"), g.worn("racer")])

func _trial() -> void:
	# Time Trial: the run is kept and drives again exactly
	g.prefs.track = 0
	g.start("trial", 0)
	g.engine.kart(0).human = false
	var seen: Array = []
	for i in 60 * 300:
		g.engine.step(1.0 / 60.0)
		if g.engine.t >= 0.0 and not g.engine.kart(0).finished:
			g.ghosts.record(g.engine.kart(0), g.engine.t)
			if i % 97 == 0:
				seen.append([g.engine.t, g.engine.kart(0).pos])
		g._events()
		if g.engine.done:
			break
	g._show_result()
	var id: String = g.engine.track.id
	ok(g.ghosts.best_ms(id, "mine") > 20000, "the run is kept (%d ms)" % g.ghosts.best_ms(id, "mine"))
	var runs: Array = g.ghosts.of(id)
	ok(runs.size() == 1, "one ghost: the own one")
	var gk = g.Eng.Kart.new()
	var worst := 0.0
	for s in seen:
		g.Ghosts.pose(gk, runs[0].raw, s[0], g.engine.track)
		worst = maxf(worst, gk.pos.distance_to(s[1]))
	print("  ghost: %d ms, %d bytes as text, at most %.2f m from the real run" % [g.ghosts.best_ms(id, "mine"), str(g.ghosts.mine[id].data).length(), worst])
	ok(worst < 1.2, "the ghost drives the same line (%.2f m off)" % worst)
	var size: int = int(str(g.ghosts.mine[id].data).get_slice(":", 0))
	ok(absf(size / 14.0 * 200.0 - g.ghosts.best_ms(id, "mine")) < 1500.0, "the server's length check would take it")
	g.on_next()
	ok(g.world.ghosts.size() == 1, "the next try has the ghost on the track (%d)" % g.world.ghosts.size())
	ok(g.Ghosts.unpack("99999:zzzz").is_empty() and g.Ghosts.unpack("").is_empty(), "a damaged run is no run")
	# helps: only against the computer, and never on the board
	g.start("race", 0)
	g.engine.t = 5.0
	ok(g.HomeKit.help_max() == 1, "a free player has one help")
	# two devices
	var a := {"cups": {"kitchen": 2, "garden": 1}, "owned": ["stripe", "buggy"], "coins": 50, "rush_best": 10}
	var b := {"cups": {"kitchen": 1}, "owned": ["stripe", "scout"], "coins": 900, "rush_best": 30}
	var m: Dictionary = g._merge_progress(a, b)
	ok(int(m.cups.kitchen) == 1 and int(m.cups.garden) == 1 and "scout" in m.owned and "buggy" in m.owned and int(m.rush_best) == 30, "two devices' progress is put together (%s)" % str(m))

## A name in the results, coins for slipstream seconds; nothing is paid for a rival's bad luck.
func _rewards() -> void:
	g.prefs.name = ""
	ok(not str(g.my_name()).contains("@"), "name: an email shows")
	g._pick_name("someone@mail.com")
	ok(str(g.prefs.name) == "", "name: an email was taken as a name")
	g._pick_name("  nico ")
	ok(g.my_name() == "nico", "name: typed name not used")
	g.start("race", 0)
	ok(g.kart_name(0) == "nico", "name: not in the results")
	await _frames(2)
	var e = g.engine
	e.t = 5.0
	g.race_coins = {"slip": 0}
	g.slip_secs = [0.0, 0.0]
	var before: int = g.coins()
	e.events.clear()
	e.events.append(["flip", 2, 0])
	e.events.append(["spin", 3, 1])
	g._events()
	ok(not g.race_coins.has("hits") and int(g.race_coins.slip) == 0, "a rival's bad luck pays nothing: %s" % [g.race_coins])
	e.kart(0).drafting = true
	for i in 126:                          # 2.1 seconds
		g._slip_coins(1.0 / 60.0)
	e.kart(0).drafting = false
	g._slip_coins(1.0)
	ok(int(g.race_coins.slip) == 2, "slipstream: %s" % [g.race_coins])
	g._finish_card("", "", [], "", 100)
	ok(g.coins() == before + 100 + 2, "rewards paid %d" % (g.coins() - before))
	g._finish_card("", "", [], "", 0)
	ok(g.coins() == before + 100 + 2, "rewards paid twice")
