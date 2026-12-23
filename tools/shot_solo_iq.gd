extends SceneTree

## IQ Test as its own app (solo flavor), without the server: the free rules, the unlock card,
## a test purchase, and pictures of the screens (also the store screenshots).
##   python tools/solo_run.py voodoo_iq res://tools/shot_solo_iq.gd <out_dir> <items.json> --size 405x720
## items.json: tools/iq_sample.ts (real questions). Prints "SOLO OK" or "SOLO FAIL: ..." lines.

const Solo = preload("res://scripts/common/solo.gd")

var out := ""
var g
var fails := 0

class FakeApi extends Node:
	var signed := true
	var calls: Array = []
	func is_signed_in() -> bool:
		return signed
	func call_fn(fn: String, body: Dictionary, _cb: Callable) -> void:
		calls.append([fn, body])
		get_parent()._busy.call_deferred(false)   # no server here: the "Loading" card must not stay

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, text: String) -> void:
	if not ok:
		fails += 1
		print("SOLO FAIL: " + text)

func _shot(name: String) -> void:
	for i in 25:
		await process_frame
	if DisplayServer.get_name() == "headless":
		return
	if g.info:
		for c in g.info.find_children("*", "PanelContainer", true, false):
			c.modulate.a = 0.0
	await process_frame
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("SHOT " + name)

func _texts() -> String:
	var all := ""
	for c in g.find_children("*", "Control", true, false):
		if c.is_visible_in_tree() and not c.is_queued_for_deletion() and (c is Button or c is Label):
			all += str(c.text) + "\n"
	return all

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	var items: Array = JSON.parse_string(FileAccess.get_file_as_string(a[1])).get("items", []) if a.size() > 1 else []
	for i in 3:
		await process_frame
	_check(Solo.active() and Solo.game_id() == "voodoo_iq", "not running as the IQ Test standalone (HUB_SOLO=voodoo_iq)")
	var node: Node = Solo.instance()
	_check(node != null, "no Solo node under Store")
	if node == null:
		quit(1)
		return
	node.owned = false
	node._token = ""
	set_meta("intro_left_voodoo_iq", Time.get_ticks_msec())  # no intro film
	change_scene_to_file("res://scenes/games/voodoo_iq/voodoo_iq.tscn")
	for i in 40:
		await process_frame
	g = current_scene
	if g.info:
		g.info.close()
	# signed out: the app's own first screen
	var t := _texts()
	_check(t.contains("More games") and not t.contains("← Hub"), "home must show the More games door and no Hub button")
	_check(t.contains("Sign in or create an account"), "signed out: no sign-in button on home")
	_check(int(g.setup.dur) == 15 and int(g.setup.bdur) == 120 and bool(g.setup.ranked), "a new player's setup must be the free test (15 min, ranked)")
	await _shot("00_home_signed_out")
	# signed in (a stand-in for the server)
	var api := FakeApi.new()
	g.api.queue_free()
	g.api = api
	g.add_child(api)
	root.get_node("Auth").user_id = "solo-test-player"
	g._show_home()
	await _shot("01_home")
	var free15 := {"mode": "iq", "scope": "ALL", "dur": 15, "ranked": true}
	var blitz2 := {"mode": "blitz", "scope": "ALL", "dur": 120, "ranked": true}
	for cfg in [free15, blitz2, {"mode": "iq", "scope": "LOG", "dur": 0, "ranked": false}, {"mode": "blitz", "scope": "ALL", "dur": 300, "ranked": false}]:
		_check(not g._solo_blocked(cfg), "must be free: %s" % str(cfg))
	for cfg in [{"mode": "iq", "scope": "ALL", "dur": 0, "ranked": true}, {"mode": "iq", "scope": "ALL", "dur": 30, "ranked": true}, {"mode": "iq", "scope": "LOG", "dur": 15, "ranked": true}, {"mode": "blitz", "scope": "ALL", "dur": 60, "ranked": true}, {"mode": "blitz", "scope": "ALL", "dur": 300, "ranked": true}]:
		_check(g._solo_blocked(cfg), "must need the full version: %s" % str(cfg))
	# the free test starts; after it, the same test is locked
	g._start_from_setup()
	_check(api.calls.size() == 1 and api.calls[0][0] == "session-start", "the free 15-minute test did not start")
	g._solo_started(free15, {"session_id": "s-once"})
	_check(g._solo_blocked(free15), "the free 15-minute test must be used up after it started")
	_check(not g._solo_blocked(blitz2), "today's free Blitz must still be there")
	g._solo_started(blitz2, {"session_id": "s-day"})
	_check(g._solo_blocked(blitz2), "today's free Blitz must be used up")
	g.session = {"session_id": "s-day"}
	g._solo_give_back()
	_check(not g._solo_blocked(blitz2) and g._solo_blocked(free15), "a dropped Blitz must give the free one back (and only that)")
	g._solo_started(blitz2, {"session_id": "s-day2"})
	g.session = {}
	# another account on the same phone has its own free tests
	root.get_node("Auth").user_id = "someone-else"
	_check(not g._solo_blocked(free15), "a second account must have its own free test")
	root.get_node("Auth").user_id = "solo-test-player"
	g._show_options()
	await _shot("02_options_free_used")
	g._show_home()
	api.calls.clear()
	g._start_from_setup()
	_check(api.calls.is_empty(), "a locked test must not reach the server")
	_check(g.overlay_layer.get_child_count() > 0, "no unlock card over a locked test")
	for i in 30:
		await process_frame
	t = _texts()
	_check(t.contains("TEST 1.99") or t.contains(str(node.price)) and str(node.price) != "", "the unlock card shows no price from billing")
	_check(t.contains("Restore purchase"), "no Restore purchase on the unlock card")
	await _shot("03_unlock_card")
	# the test purchase
	var main: Button = null
	for b in g.overlay_layer.find_children("*", "Button", true, false):
		if b.has_meta("menu_role") and str(b.get_meta("menu_role")) == "dominant":
			main = b
	_check(main != null and not main.disabled, "the unlock button is missing or off")
	if main != null:
		main.pressed.emit()
	for i in 90:
		await process_frame
	_check(node.unlocked(), "the test purchase did not unlock")
	await _shot("04_unlocked")
	if main != null and is_instance_valid(main):
		main.pressed.emit()
	for i in 10:
		await process_frame
	_check(not g._solo_blocked({"mode": "iq", "scope": "LOG", "dur": 0, "ranked": true}), "unlocked: every ranked test must open")
	api.calls.clear()
	g._start_from_setup()
	_check(api.calls.size() == 1, "unlocked: the test did not start")
	g._show_options()
	await _shot("05_options_unlocked")
	# results with the share button
	var secs := {}
	for s in ["LOG", "SPA", "LIN", "NAT", "INT", "EXI"]:
		secs[s] = {"theta": 0.7 + 0.1 * secs.size(), "se": 0.5, "n": 12, "hard": 1, "maxd": 7, "acc": 0.66}
	var res := {"scope": "ALL", "ranked": true, "secs": secs, "skip": ["MUS", "KIN"], "flags": {}, "composite": {"theta": 0.8, "se": 0.4}}
	g._show_results(res)
	_check(_texts().contains("Share my result"), "no Share button on the result")
	_check(g._share_line(res).contains("com.viral.iqtest"), "the shared line has no link to the app")
	print("SHARE ", g._share_line(res))
	await _shot("06_result")
	g._share_result(res)
	_check(DisplayServer.clipboard_get() == g._share_line(res) or DisplayServer.get_name() == "headless", "share did not copy the result")
	g.toast_label.visible = false
	g._show_boards()
	g._on_board(true, 200, {"rows": [{"nick": "Ana", "score": 128.0, "theta": 1.8, "se": 0.3, "verified": true, "country": "AR"}, {"nick": "Leo", "score": 117.0, "theta": 1.1, "se": 0.4, "me": true}, {"nick": "Mia", "score": 109.0, "theta": 0.6, "se": 0.4, "country": "ES"}], "provisional": []})
	await _shot("07_leaderboard")
	# real questions in the test's own screen
	var n := 0
	for it in items:
		g._begin_session({"session_id": "x%d" % n, "mode": "iq", "kind": "normal", "scope": "ALL", "dur_s": 900, "ranked": true, "first_item": it})
		g._close_overlays()
		g.paused = false
		g._mount_item()
		g.toast_label.visible = false
		await _shot("q_%02d_%s" % [n, str(it.get("gid", ""))])
		g.running = false
		n += 1
	# Android back on the first screen leaves the app (checked by reading the rule, not by quitting here)
	print("SOLO OK" if fails == 0 else "SOLO FAILED: %d" % fails)
	quit(0 if fails == 0 else 1)
