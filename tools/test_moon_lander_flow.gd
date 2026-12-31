extends SceneTree

## Moon Lander's whole game scene, played by calls: menus, every RELOADED mode to its card, Continue, save and
## Resume, hangar, Classic. Headless, on an empty APPDATA folder.
##   godot --headless --path . --script res://tools/test_moon_lander_flow.gd [-- es]

const SCENE := "res://scenes/games/moon_lander/moon_lander.tscn"
const Kit := preload("res://scripts/games/moon_lander/home_kit.gd")
var bad := 0
var g

func _initialize() -> void:
	_run()

func ok(c: bool, what: String) -> void:
	print("ok   " if c else "FAIL ", what)
	bad += 0 if c else 1

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _open() -> void:
	paused = false
	change_scene_to_file(SCENE)
	await _wait(6)
	g = current_scene

func _run() -> void:
	for f in ["moon_lander_save.json", "moon_lander_progress.json", "moon_lander_look.json"]:
		if FileAccess.file_exists("user://" + f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + f))
	await _wait(2)
	Kit.access_test = 0
	await _open()
	var m = g.home._style
	ok(m != null and m.screens.has("campaign"), "the carousel menus are there")
	for id in ["modes", "campaign", "race", "hangar", "landing"]:
		g.home.go_screen(id)
		await _wait(2)
		ok(m.screens[id].visible, "screen " + id)
	g.home.go_screen("modes")
	await _wait(2)
	m._step_deck("modes", 1)
	ok(m.decks.modes[1].text == g.tr("Expedition").to_upper(), "the next mode slide")
	# campaign: win, stars, credits, next
	m._on_play()
	await _wait(3)
	ok(g.rl.started and g.rl.mode == "campaign" and g.rl.level == 1 and not paused, "PLAY starts mission 1")
	ok(g.touch_pad == null or (g.touch_pad._hidden.has("b") and g.touch_pad._hidden.has("y") and not g.touch_pad._hidden.has("x")), "only the shield at first")
	ok(int(g.rl.e.charges.shield) == 3, "mission 1 has three shields")
	g.review_end("won")
	await _wait(3)
	ok(g.rl.card.visible and g.rl.card.stars == 2, "the card shows 2 stars (40 s is over the time)")
	ok(g.rl.prog.credits() == 60 and g.rl.prog.stars(1) == 2, "60 credits for 2 new stars")
	g.rl.card._on_main()
	await _wait(3)
	ok(g.rl.level == 2 and g.rl.started and not g.rl.card.visible, "NEXT goes to mission 2")
	for lv in range(2, 8):
		g.review_end("won")
		g.rl.card._on_main()
		await _wait(1)
	ok(g.rl.prog.abilities().size() == 3, "three abilities after six missions")
	g.rl.e.fly(0.1, 0.0, true)
	g.rl.use("shield")
	ok(g.rl.e.active.shield > 0.0, "the shield goes on")
	# save and resume in the air
	g.rl.e.pos = Vector2(700, 500)
	g.rl.e.vel = Vector2(11, 3)
	g.rl.e.hull = 55.0
	g._save_game()
	ok(FileAccess.file_exists("user://moon_lander_save.json"), "saved in the air")
	var gates: int = g.rl.e.items.size()
	await _open()
	ok(g.home._style._can_resume(), "PLAY offers Resume")
	g.home._style._on_play()
	await _wait(1)
	ok(g.rl.mode == "campaign" and g.rl.level == 8 and absf(g.rl.e.hull - 55.0) < 0.1 and g.rl.e.pos.distance_to(Vector2(700, 500)) < 20.0 and g.rl.e.items.size() == gates, "Resume goes on at the same spot")
	# crash: card, Continue once
	g.review_end("lost")
	await _wait(2)
	ok(g.rl.card.visible and not g.rl.started, "a crash ends the mission")
	ok(Kit.helps_left("moon_lander") == 1, "one help")
	g.rl._on_card("continue")
	await _wait(2)
	ok(g.rl.started and g.rl.helped and Kit.helps_left("moon_lander") == 0, "Continue goes on")
	g.review_end("lost")
	ok(not g.rl._may_continue(), "only one Continue a flight")
	g.rl._on_card("again")
	await _wait(1)
	g.review_end("lost")
	g.rl._on_card("continue")
	ok(g.rl.card.help_out.visible and not g.rl.started, "out of helps: the wait shows, no Continue")
	# the other modes
	for md in ["expedition", "rescue", "race", "daily"]:
		g.rl.play_mode(md, 1)
		await _wait(2)
		ok(g.rl.started and g.rl.mode == md, md + " starts")
		var had: int = g.rl.prog.credits()
		match md:
			"expedition":
				g.rl.e.state = "landed"
				g.rl.e.last_pad = g.rl.e.pads[0]
				g.rl._landed()
				g.rl.next_t = 0.0
				g.rl._go_on()
				ok(g.rl.e.level == 2 and g.rl.prog.credits() > had, "expedition: the next map, credits")
				g.rl.e.landers = 0
				g.review_end("lost")
			"rescue":
				g.rl.e.saved = 5
				g.review_end("lost")
				ok(int(g.rl.prog.d.best_rescue) == 5 and g.rl.prog.credits() == had + 40, "rescue: best 5, 40 credits")
			"race":
				g.review_end("won")
				ok(g.rl.card.medal == 3 and g.rl.prog.race_best(1) == 40.0, "race: gold and the time kept")
			"daily":
				g.review_end("won")
				ok(g.rl.prog.daily_done() and g.rl.prog.credits() == had + 60, "daily: 60 credits once")
				g.rl.restart()
				g.review_end("won")
				ok(g.rl.prog.credits() == had + 60, "daily: nothing the second time")
		ok(g.rl.card.visible, md + " card")
	# hangar
	g.rl.prog.d.earned = 5000
	g.rl.prog.d.spent = 0
	g.rl.prog.save()
	await _open()
	m = g.home._style
	g.home.go_screen("hangar")
	await _wait(2)
	m.item = 1
	m._show_item()
	m._act()
	ok(g.rl.prog.ship() == "wasp" and g.rl.prog.credits() == 4600, "the Wasp costs 400")
	m._pick_tab("up")
	m._act()
	ok(g.rl.prog.rank("tank") == 1 and g.rl.prog.credits() == 4540, "a fuel tank step costs 60")
	Kit.access_test = 1
	m._show_item()
	m._act()
	ok(g.rl.prog.rank("tank") == 2 and g.rl.prog.credits() == 4450, "subscriber: 120 less 25% = 90")
	m._pick_tab("paint")
	m.item = 1
	m._act()
	ok(g.paint == 1, "subscriber: Ruby is free")
	Kit.access_test = 0
	ok(g._paint()[0] == "Classic", "no subscription: back to the first paint")
	m.item = 3
	m._show_item()
	m._act()
	ok(g.paint == 3 and g.rl.prog.credits() == 4300, "Mint costs 150")
	# two devices
	var A = g.rl.Prog.fresh()
	var B = g.rl.Prog.fresh()
	A.earned = 100; A.spent = 60; A.stars = {"1": 3}; A.ships = ["pioneer", "wasp"]
	B.earned = 300; B.spent = 0; B.stars = {"1": 1, "2": 2}; B.race = {"0": 99.0}
	var c: Dictionary = g.rl.Prog.merge(A, B)
	ok(c.earned == 300 and c.stars["1"] == 3 and c.stars["2"] == 2 and c.ships.has("wasp") and c.race["0"] == 99.0, "two devices merge")
	# Classic, and the old save
	m._step_deck("modes", 0)
	g.home.play_now(g.rl.play_classic)
	await _wait(3)
	ok(g.started and not g.reloaded and g.classic.visible and not g.rl.visible, "Classic starts")
	ok(g.engine.get_script() == g.MlEngine, "Classic runs its own rules")
	g.engine.landers = 0
	g.engine.state = "crashed"
	g._save_game()
	ok(g.end_dialog.visible, "Classic's own card")
	FileAccess.open("user://moon_lander_save.json", FileAccess.WRITE).store_string(JSON.stringify({"reloaded": true, "score": 900, "level": 6, "landers": 2, "helped": false}))
	await _open()
	g.home._style._on_play()
	await _wait(2)
	ok(g.rl.mode == "expedition" and g.rl.e.level == 6 and g.rl.e.score == 900 and g.rl.e.landers == 2, "a save from the old version goes on as an Expedition")
	# the testing panel: nothing it touches counts
	await _open()
	g.home.play_now(g.rl.start.bind("campaign", 3))
	await _wait(2)
	var kept = JSON.parse_string(JSON.stringify(g.rl.prog.d))
	g.rl.toggle_dev()
	await _wait(1)
	ok(g.rl.dev_box.visible and not g.rl.dev, "F9 opens the panel, nothing marked yet")
	var press := func(n: String): g.rl._dev_marks[n].pressed.emit()
	g.rl.e.fuel = 5.0
	press.call("Fuel full")
	ok(g.rl.dev and is_equal_approx(g.rl.e.fuel, g.rl.e.max_fuel()), "Fuel full")
	press.call("Freeze")
	var stood: Vector2 = g.rl.e.pos
	await _wait(5)
	ok(g.rl.e.pos == stood, "Freeze holds the flight")
	press.call("Freeze")
	await _wait(3)
	ok(g.rl.e.pos != stood, "and lets it go on")
	press.call("God")
	g.rl.e._hurt(500.0, "test")
	ok(g.rl.e.state == "flying", "God: nothing hurts")
	press.call("Abilities +3")
	ok(g.rl.e.open_abilities.size() == 3 and int(g.rl.e.charges.boost) == 4, "abilities")
	press.call("Skip mission ›")
	await _wait(2)
	ok(g.rl.level == 4 and g.rl.started and g.rl.dev and g.rl.e.god, "Skip goes to mission 4, God stays on")
	press.call("World ›")
	await _wait(2)
	ok(g.rl.level == 12, "World goes eight on")
	press.call("To the goal")
	ok(g.rl.e.pos.distance_to(g.rl.e.goal().pos) < 130.0, "to the goal")
	press.call("Win")
	g.rl._show_card()
	ok(g.rl.card.visible and g.rl.card._main == "next", "Win shows a card with NEXT")
	g.rl.start("expedition", 1)
	await _wait(1)
	press.call("Win")
	g.rl.next_t = 0.0
	g.rl._go_on()
	press.call("Crash")
	g.rl.next_t = 0.0
	g.rl._go_on()
	ok(g.rl.e.level == 2 and g.rl.e.landers == 2, "Win and Crash in the Expedition")
	g._save_game()
	ok(JSON.parse_string(JSON.stringify(g.rl.prog.d)) == kept, "stars, credits and records are as before")
	await _open()
	g.home._style._on_play()
	await _wait(2)
	ok(g.rl.dev, "a saved DEV flight stays one")
	Kit.access_test = -1
	print("RESULT ", "all good" if bad == 0 else "%d problem(s)" % bad)
	quit(1 if bad else 0)
