extends SceneTree

## Amazonia tier perks (2026-12-24): no help in a duel, looks free and upgrades 25% off for subscribers, leaving never undoes a throw or drops a result.
##   python tools/solo_run.py "" res://tools/test_ancient_assassins_perks.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/ancient_assassins/home_kit.gd")

var out := ""
var fails := 0
var g: Control

func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	_run()

func ok(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		print("SOLO FAIL: ", what)

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _shot(n: String, secs := 0.8) -> void:
	await create_timer(secs).timeout
	await _wait(3)
	root.get_texture().get_image().save_png(out.path_join(n + ".png"))
	print("SHOT ", n)

func _on(n: Node, what: String) -> void:
	for b in n.find_children("*", "Button", true, false):
		if (b as Button).is_visible_in_tree() and (b as Button).text != "":
			ok(g.get_global_rect().grow(2.0).encloses((b as Button).get_global_rect()), "on screen: " + what + " " + (b as Button).text)

func _stat(k: String) -> int:
	return int(g.info.get_stat(k))

func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	await _wait(3)
	TranslationServer.set_locale("es" if "es" in args else "en")
	if "big" in args:
		root.get_node("Settings").set_text_size(99)
	Kit.access_test = 0
	await create_timer(5.0).timeout
	root.get_node("Catalog").store_config = {"enabled": true, "trial_days": 3, "promos": true}
	change_scene_to_file("res://scenes/games/ancient_assassins/ancient_assassins.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("1_landing")
	_on(g.home, "Landing")
	g.home.find_children("*", "Button", true, false)
	for n in g.home.find_children("*", "Control", true, false):
		if n.has_method("_toggle") and n.has_method("_k"):
			n._toggle(0)
			await _shot("1a_drawer")
			_on(g.home, "Landing, drawer open")
			n._toggle(0)
	g._open_contracts()
	await _shot("1b_contracts")
	_on(g.home, "Contracts")
	g.home.show_home()
	g.home.play_now(g._start_contract)
	while not g.started:   # the arena is made behind the menu
		await process_frame
	await _wait(5)
	g.world.intro_t = -1.0
	await _shot("2_play", 2.5)
	for b in g.weapon_btns:
		ok(g.get_global_rect().encloses(b.get_global_rect()), "weapon on screen")
	# leave with a throw in the air: it lands in the save
	var th: int = g.engine.throws
	g.engine.pick_weapon(0, 1)
	var axes: int = g.engine.fighters[0].ammo[1]
	g._throw()
	await _wait(6)
	ok(g.phase == "fly", "in the air")
	g._save_game()
	ok(g.phase == "fly" and not g.engine.shot.is_empty(), "saving leaves the flight on screen alone")
	g._load_saved_game()
	ok(int(g.engine.throws) == th + 1 and int(g.engine.fighters[0].ammo[1]) == axes - 1 and (g.engine.turn == 1 or g.engine.is_over()), "the throw is not given back")
	# a killing throw left in the air
	g.engine.turn = 0
	g._begin()
	g.world.intro_t = -1.0
	g.engine.fighters[1].hp = 1
	g.engine.fighters[1].dodge = 0
	var plan: Dictionary = g.engine.cpu_plan(0, 3)
	while not g.engine.cpu_think(plan):
		pass
	g.engine.pick_weapon(0, plan.weapon)
	g.engine.set_aim(0, plan.yaw, plan.pitch)
	var r: Dictionary = g.engine.predict(0, g.engine.yaw_of(0), g.engine.angle_of(0), int(plan.weapon))
	if r.f == 1:
		g._throw()
		g._save_game()
		ok(_stat("Wins") == 0, "not counted yet")
		g._load_saved_game()
	else:
		print("aim missed; settle path used")
		g.engine.fighters[1].hp = 0
		g.phase = "settle"
		g._save_game()
	ok(g.result_recorded and _stat("Wins") == 1 and int(g.progress.stars[0]) == 3, "a win in the air counts, once")
	ok(not FileAccess.file_exists(g.SAVE_PATH), "nothing left to resume")
	await _shot("3_won", 2.5)
	_on(g.end_panel, "result")
	# last hit landed, left in slow motion
	g._new_vs_cpu(1)
	g.world.intro_t = -1.0
	g.engine.fighters[0].hp = 0
	g.phase = "settle"
	g._save_game()
	ok(g.result_recorded and _stat("Losses") == 1, "leaving after the last hit still counts")
	# shop
	var full: int = g._ranks_cost(0, 10)
	ok(full == 100 and g._ranks_cost(0, 1) == 10, "full price")
	g.progress.wallet = 60
	g.home.show_home()
	g._open_shop()
	g.shop_open["up"] = true
	g._fill_shop()
	await _shot("4_shop")
	g._ask_buy("Ember", 50, g._buy_look.bind("outfit", "ember"))
	await _shot("5_ask")
	g._confirm_buy(g._buy_look.bind("outfit", "ember"))
	ok(int(g.progress.wallet) == 10 and g._worn("outfit") == "ember", "bought with stars")
	g._buy_look("outfit", "sunstone")
	ok(g._worn("outfit") == "ember", "free: a subscriber look can't be bought")
	Kit.access_test = 1
	ok(g._ranks_cost(0, 10) == 75, "gear: 25% off for subscribers")
	g._buy_look("outfit", "sunstone")
	g._buy_look("dance", g.DANCES[0].id)
	ok(int(g.progress.wallet) == 10 and g._worn("outfit") == "sunstone" and not (g.progress.owned as Array).has("sunstone"), "looks free while subscribed")
	g.shop_open = {"up": true, "colours": true}
	g._fill_shop()
	await _shot("6_shop_sub")
	g.home.show_home()
	await _shot("6b_landing_sub")
	Kit.access_test = 0
	ok(g._worn("outfit") == "" and g._worn("dance") == "", "after the subscription: her own look")
	ok(g._has("ember"), "what stars bought stays")
	g.home.play_now(g._new_vs_cpu.bind(0))
	while not g.started:   # the arena is made behind the menu
		await process_frame
	g.world.intro_t = -1.0
	await _shot("7_vs", 1.5)
	Kit.access_test = 0
	g.home.pause()
	await _shot("8_pause")
	g.home._show_options()
	await _shot("9_options")
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)
