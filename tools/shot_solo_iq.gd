extends SceneTree

## IQ Test as its standalone app (com.viral.iqtest), in a real window with a brand-new player:
## the home screen with its door, what the free version locks, the unlock screen, a (test)
## purchase, a result with its share picture, Options with the account section.
##   python tools/solo_run.py voodoo_iq res://tools/shot_solo_iq.gd <out_dir> --size 420x748
## Nothing is sent to the server: the result shown is made up here. Prints "SOLO OK" at the
## end, or "SOLO FAIL: ..." lines.

const Solo = preload("res://scripts/common/solo.gd")
const Tier = preload("res://scripts/games/voodoo_iq/voodoo_iq_tier.gd")

var out_dir := ""
var game: Control
var fails: Array = []

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://solo_iq_shots"
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run()

func _check(ok: bool, text: String) -> void:
	if not ok:
		fails.append(text)
		print("SOLO FAIL: ", text)

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

func _shot(name: String) -> void:
	await _wait(25)
	if DisplayServer.get_name() == "headless":
		return
	if game != null and game.info:   # the "Achievement unlocked!" banner would hide what is under it
		for c in game.info.find_children("*", "PanelContainer", true, false):
			c.modulate.a = 0.0
		await _wait(2)
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("SHOT ", name)

func _result() -> Dictionary:
	var secs := {}
	var th := [0.9, 0.4, 1.2, 0.1, 0.7, -0.2, 0.6, 1.0, 0.3]
	var names := ["LOG", "SPA", "LIN", "MUS", "NAT", "KIN", "INT", "EXI", "SELF"]
	for i in names.size():
		secs[names[i]] = {"theta": th[i], "se": 0.45, "n": 6, "acc": 0.6 + 0.03 * i}
	return {"mode": "iq", "scope": "ALL", "ranked": false, "exam": true, "reason": "time", "lang": "en",
		"composite": {"theta": 0.62, "se": 0.2, "n": 54}, "secs": secs, "flags": {}}

func _run() -> void:
	await _wait(5)
	if OS.get_cmdline_user_args().has("big"):   # store pictures: 1080x1920, taller than most PC screens
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		DisplayServer.window_set_size(Vector2i(1080, 1920))
		await _wait(5)
		print("VIEW ", root.size)
	_check(Solo.active() and Solo.game_id() == "voodoo_iq", "not running as the IQ Test app (HUB_SOLO)")
	root.set_meta("intro_left_voodoo_iq", Time.get_ticks_msec())   # no intro film over the pictures
	set_meta("intro_left_voodoo_iq", Time.get_ticks_msec())
	game = load("res://scenes/games/voodoo_iq/voodoo_iq.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await _wait(30)
	if str(game.get("screen_name")) != "home":
		game._show_home()
		await _wait(10)
	_check(str(game.get("screen_name")) == "home", "home screen not shown")
	await _shot("01_home")
	# a brand-new player: one scored mixed test and Practice are open, the rest is locked
	_check(not Tier.full(game), "a new player has the full version")
	_check(Tier.lock_reason(game, true, true, "ALL") == "", "the free scored test is locked")
	_check(Tier.lock_reason(game, true, false, "LOG") == "", "Practice is locked")
	_check(Tier.lock_reason(game, false, false, "ALL") == "speed", "the Speed Round is open")
	_check(Tier.lock_reason(game, true, true, "LOG") == "section", "a scored one-section test is open")
	# the made-up result of the free test
	var res := _result()
	game._show_results(res)
	await _shot("02_result")
	_check(Tier.free_used(), "a scored result did not use the free test")
	_check(Tier.lock_reason(game, true, true, "ALL") == "again", "a second scored test is open")
	_check(Tier.lock_reason(game, true, false, "ALL") == "", "Practice is locked after the free test")
	var got := {"img": null}
	await Tier.render_card(game, res, "IQ Test", "Viral", func(img): got.img = img)
	_check(got.img != null, "no share picture")
	if got.img != null:
		got.img.save_png(out_dir.path_join("03_share_card.png"))
		print("SHOT 03_share_card")
	game._show_home()
	await _wait(6)
	game._show_unlock("again")
	await _shot("04_unlock")
	var node = Solo.instance()
	_check(node != null, "no Solo node")
	if node != null:
		node.buy()   # test billing: bought at once
		await _wait(30)
		_check(Tier.full(game), "the purchase did not unlock")
		await _shot("05_unlocked")
	_check(Tier.lock_reason(game, false, false, "ALL") == "", "the Speed Round is still locked after the purchase")
	game._close_overlays()
	game._show_options()
	await _wait(10)
	for sc in game.find_children("*", "ScrollContainer", true, false):   # the account section is at the bottom
		sc.scroll_vertical = 100000
	await _shot("06_options")
	# store pictures: two questions as the test shows them (made up here, nothing is sent)
	game._show_home()
	await _wait(6)
	var q1 := {"gid": "clockmirror", "sec": "SPA", "seq": 0, "d": 4, "display": {"shown": 600, "q": "This clock is seen in a mirror. What time is it really?", "options": ["4:00", "10:00", "2:00", "3:00"]}}
	game._begin_session({"session_id": "x", "mode": "iq", "kind": "normal", "scope": "ALL", "dur_s": 0, "ranked": false, "exam": true, "first_item": q1})
	await _wait(10)
	game._close_overlays()
	game.paused = false
	game.seen["clockmirror"] = true   # past the "how this question works" card
	game.seen["setcount"] = true
	game._present(q1)
	await _shot("07_question_clock")
	var q2 := {"gid": "setcount", "sec": "LOG", "seq": 1, "d": 5, "display": {"text": "In a group of 20 people, 9 swim and 8 ski. 3 of them do both.", "q": "How many do neither?"}}
	game._present(q2)
	await _wait(10)
	game._close_overlays()
	game.paused = false
	await _shot("08_question_logic")
	game.running = false
	game._show_results(_result())
	await _shot("09_result_clean")
	print("SOLO OK" if fails.is_empty() else "SOLO FAILED (%d)" % fails.size())
	quit(0 if fails.is_empty() else 1)
