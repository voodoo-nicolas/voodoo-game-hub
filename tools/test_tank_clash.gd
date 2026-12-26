extends SceneTree

## Tank Clash tier perks (2026-12-25): no help in a duel, a shot in the air is saved as fired, earlier contracts can be fought again, looks free and upgrades 25% off for subscribers.
##   python tools/solo_run.py "" res://tools/test_tank_clash.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/tank_clash/home_kit.gd")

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

func _stat(k: String) -> int:
	return int(g.info.get_stat(k))

func _on(n: Node, what: String) -> void:
	for b in n.find_children("*", "Button", true, false):
		if (b as Button).is_visible_in_tree() and (b as Button).text != "":
			ok(g.get_global_rect().grow(2.0).encloses((b as Button).get_global_rect()), "on screen: " + what + " " + (b as Button).text)

func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	await _wait(3)
	TranslationServer.set_locale("es" if "es" in args else "en")
	if "big" in args:
		root.get_node("Settings").set_text_size(99)
	Kit.access_test = 0
	await create_timer(5.0).timeout
	root.get_node("Catalog").store_config = {"enabled": true, "trial_days": 3, "promos": true}
	change_scene_to_file("res://scenes/games/tank_clash/tank_clash.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("1_landing")
	ok(not g.home.cfg.has("helps"), "a duel has no help")
	g._open_shop()
	await _shot("1b_shop")
	g._buy_paint(3)
	ok(g._worn("paint") == 0 and g.shop_note.text != "", "no coins, no paint")
	g.shop_overlay.hide()
	g.progress.contract = 2
	g.progress.stars = {"0": 1, "1": 3}
	g._open_contracts()
	await _shot("1c_contracts")
	g.home.show_home()
	g.pick = 0
	g.home.play_now(g._start_contract)
	await _wait(5)
	ok(g.contract == 0, "an earlier contract can be fought again")
	await _shot("2_aim", 1.8)
	# a shot in the air is finished in the saved copy
	var shots: int = g.engine.shots
	g._on_fire_btn()
	ok(g.phase == "fly", "fired")
	g.home.pause()
	await _wait(5)
	await _shot("2b_pause")
	var d = g.SaveUtil.read(g.SAVE_PATH)
	ok(d is Dictionary, "saved with the shot in the air")
	var c = g.TcEngine.new()
	c.from_dict(d.engine)
	ok(int(c.turn) == 1 and int(c.shots) == shots + 1, "the shot is spent, the rival's turn")
	g.home.resume_play()
	for n in 1500:
		if g.phase == "done":
			break
		await _wait(1)
	ok(g.phase == "done", "the shot landed")
	var foe_hp: int = g.engine.tanks[1].hp
	g._save_game()
	c.from_dict(g.SaveUtil.read(g.SAVE_PATH).engine)
	ok(int(c.turn) == 1 and int(c.tanks[1].hp) == foe_hp, "no second shot after a hit")
	# the rival's last hit counts even when you leave
	g.engine.tanks[0].hp = 0
	g._save_game()
	g._load_saved_game()
	await _wait(150)
	ok(not g.started and _stat("Losses") == 1, "leaving does not undo a defeat")
	await _shot("3_lost")
	_on(g.end_dialog, "result")
	# winning an old contract keeps the newest and moves on
	g._again()
	ok(g.contract == 0, "Play again: the same contract")
	g.engine.tanks[1].hp = 0
	g.engine.settle()
	g._fight_over()
	await _wait(150)
	ok(int(g.progress.contract) == 2 and int(g.progress.stars["0"]) == 3, "stars improved, progress kept")
	await _shot("4_won")
	g._again()
	ok(g.contract == 1, "on to the next one")
	Kit.access_test = 1
	g._buy_paint(3)
	g._buy_look("flag", 2)
	ok(g._worn("paint") == 3 and g._worn("flag") == 2 and (g.progress.get("owned", []) as Array).is_empty(), "subscriber: every look")
	ok(g._cost(g.UPGRADES[0], 0) == 8, "subscriber: upgrades 25% off")
	g._open_shop()
	await _shot("5_shop_sub")
	g.shop_overlay.hide()
	Kit.access_test = 0
	ok(g._worn("paint") == 0 and g._cost(g.UPGRADES[0], 0) == 10, "free again")
	g._start_cpu(1)
	await _wait(5)
	Kit.access_test = 0
	g.home.pause()
	await _shot("8_pause")
	g.home._show_options()
	await _shot("9_options")
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)
