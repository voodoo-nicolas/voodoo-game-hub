extends SceneTree

## Thrust tier perks (2026-12-24): no help in a duel, paints free and gear 25% off for subscribers, the hangar travels with the account, leaving after the last hit counts.
##   python tools/solo_run.py "" res://tools/test_hover_duel_perks.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/hover_duel/home_kit.gd")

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

func _inside(c: Control, what: String) -> void:
	ok(g.get_global_rect().grow(2.0).encloses(c.get_global_rect()), "on screen: " + what)

func _buttons(n: Node, what: String) -> void:
	for b in n.find_children("*", "Button", true, false):
		if (b as Button).is_visible_in_tree() and (b as Button).text != "":
			_inside(b, what + " " + (b as Button).text)

func _win() -> void:
	g.engine.crafts[1].alive = false
	g.engine.crafts[1].hp = 0.0
	g.engine.winner = 0

func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	await _wait(3)
	TranslationServer.set_locale("es" if "es" in args else "en")
	if "big" in args:
		root.get_node("Settings").set_text_size(99)
	Kit.access_test = 0
	await create_timer(5.0).timeout
	root.get_node("Catalog").store_config = {"enabled": true, "trial_days": 3, "promos": true}
	change_scene_to_file("res://scenes/games/hover_duel/hover_duel.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("1_landing")
	_buttons(g.home, "Landing")
	g._open_campaign()
	await _shot("1b_campaign")
	g.home.show_home()
	g.home.play_now(g._start_campaign.bind(0))
	await _wait(5)
	await _shot("2_brief")
	_buttons(g.brief_dialog, "briefing")
	g._end_briefing()
	await _shot("3_play", 3.0)
	g.tally["gun"] = 7
	g._save_game()
	g._load_saved_game()
	ok(int(g.tally.get("gun", 0)) == 7, "resume keeps the hits for the objectives")
	g.engine.time = 5.0
	_win()
	g._save_game()   # what leaving in the slow motion does
	ok(g.result_recorded and _stat("Wins") == 1 and not FileAccess.file_exists(g.SAVE_PATH), "leaving after the last hit still counts")
	await _shot("4_won", 1.2)
	_buttons(g.end_dialog, "result")
	var c: int = g.hangar.credits
	ok(c > 0 and g.camp.reached == 1, "credits and the next battle")
	var saved: Dictionary = load("res://scripts/common/save_util.gd").read(g.CAMPAIGN_PATH)
	ok(saved.get("hangar", {}).get("credits", 0) == c, "the hangar is in the file the account keeps")
	g._adopt({"credits": 5000, "owned": ["skimmer", "gnat"], "ups": {}, "ship": "gnat"}, {"medals": 3})
	ok(g.hangar.owned.has("gnat") and int(g.goals.data.medals) == 3, "a richer account copy brings ships and medals")
	g._adopt({"credits": 1}, null)
	ok(int(g.hangar.credits) == 5000, "a poorer one changes nothing")
	g.home.show_home()
	g._open_hangar()
	await _shot("5_hangar")
	g._open_goals()
	await _shot("6_goals")
	ok(not g.goals.paint_unlocked(4) and not g.goals.paint_unlocked(6), "free: paints need medals")
	var full: int = g._cost(1000)
	Kit.access_test = 1
	ok(full == 1000 and g._cost(1000) == 750, "gear: 25% off for subscribers")
	ok(g.goals.paint_unlocked(4) and g.goals.paint_unlocked(6), "subscriber: every paint")
	g.goals.data.paint = 6
	g.home.show_home()
	g._open_hangar()
	await _shot("7_hangar_sub")
	g.home.play_now(g._new_vs.bind(1))
	await _shot("7b_ruby", 3.0)
	Kit.access_test = 0
	ok(g.goals.paint_color() == g.Goals.PAINTS[0][1], "after the subscription: the usual paint")
	Kit.access_test = 0
	g.home.pause()
	await _shot("8_pause")
	g.home._show_options()
	await _shot("9_options")
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)
