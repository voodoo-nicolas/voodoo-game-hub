extends SceneTree

## IQ Test's demo INSIDE the hub: one scored all-sections test and Practice free, the rest behind the
## hub's subscription card.
##   python tools/solo_run.py "" res://tools/test_iq_hub_demo.gd <out_dir> [live] --timeout 200
## "live" also starts a guest's free test on the real server, ends it and deletes that guest again.
## (a throwaway player; prints "SOLO OK" or "SOLO FAIL: ...").

const Tier = preload("res://scripts/games/voodoo_iq/voodoo_iq_tier.gd")

var out := ""
var fails := 0
var store: Node
var game: Control
var reply := {}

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

func _member(on: bool) -> void:
	var now := int(Time.get_unix_time_from_system())
	store.status = {"now": now, "fetched": now, "trials": {}, "entitlements":
		[{"kind": "hub", "product_id": "comp", "state": "active", "expires": null}] if on else []}

func _card() -> Node:
	for c in current_scene.get_children():
		if c.get_script() != null and str(c.get_script().resource_path) == "res://scripts/common/paywall.gd" and not c.is_queued_for_deletion():
			return c
	return null

func _close_card() -> void:
	var c := _card()
	if c != null:
		c._later.pressed.emit()
	await _wait(5)

func _shot(n: String) -> void:
	await _wait(20)
	if DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png(out.path_join(n + ".png"))
		print("SHOT ", n)

func _start(mode: String, ranked: bool, scope: String) -> void:
	game.setup.mode = mode
	game.setup.ranked = ranked
	game.setup.scope = scope
	game._start_from_setup()
	await _wait(5)

func _result() -> Dictionary:
	var secs := {}
	for s in ["LOG", "SPA", "LIN", "MUS", "NAT", "KIN", "INT", "EXI", "SELF"]:
		secs[s] = {"theta": 0.5, "se": 0.45, "n": 6, "acc": 0.7}
	return {"mode": "iq", "scope": "ALL", "ranked": false, "exam": true, "reason": "time", "lang": "en",
		"composite": {"theta": 0.62, "se": 0.2, "n": 54}, "secs": secs, "flags": {}}

func _on_reply(good: bool, code: int, data: Dictionary) -> void:
	reply = {"ok": good, "code": code, "data": data}

func _until(what: Callable, secs: float) -> bool:
	var end := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < end:
		if what.call():
			return true
		await process_frame
	return false

func _run() -> void:
	await _wait(3)
	store = root.get_node("Store")
	var cat = root.get_node("Catalog")
	set_meta("intro_left_voodoo_iq", Time.get_ticks_msec())
	change_scene_to_file("res://scenes/games/voodoo_iq/voodoo_iq.tscn")
	await _wait(25)
	game = current_scene
	ok(Tier.solo() == null, "this must run as the hub, not the game's own app")
	await create_timer(6.0).timeout   # the live game list arrives after launch and replaces the entries
	cat.store_config = {"enabled": true, "trial_days": 3, "promos": true}
	var entry: Dictionary = cat.get_game("voodoo_iq")
	ok(not entry.is_empty(), "the hub lists IQ Test")
	print("SOLO live tier ", entry.get("tier", ""))
	entry["tier"] = "standalone"
	_member(false)
	print("SOLO state ", store.access(entry))
	ok(bool(store.access(entry).allowed), "a free player gets in")
	if str(game.screen_name) != "home":
		game._show_home()
	await _shot("home")
	ok(not Tier.full(game), "a free player has only the demo")
	ok(Tier.lock_reason(game, true, true, "ALL") == "", "the free scored test is open")
	ok(Tier.lock_reason(game, true, false, "LOG") == "", "Practice is open")
	for c in [["blitz", false, "ALL", "Speed Round"], ["iq", true, "LOG", "a scored one-section test"]]:
		await _start(c[0], c[1], c[2])
		ok(_card() != null and not game.running, "%s opens the hub's card" % c[3])
		if c[0] == "blitz":
			await _shot("card")
			var p := _card()
			ok(p != null and root.get_visible_rect().encloses(p._panel.get_global_rect()), "the card fits the screen")
		await _close_card()
		ok(_card() == null, "Not now closes the card (%s)" % c[3])

	if OS.get_cmdline_user_args().has("live"):
		ok(not game.api.is_signed_in(), "nobody is signed in")
		await _start("iq", true, "ALL")
		var began: bool = await _until(func(): return not game.session.is_empty(), 40.0)
		ok(began, "LIVE: a guest's free test starts")
		print("SOLO live guest ", game.api.is_guest(), " exam ", game.session.get("exam"), " ranked ", game.session.get("ranked"))
		if began:
			ok(game.api.is_guest() and bool(game.session.get("exam", false)) and not bool(game.session.get("ranked", false)), "LIVE: it is a scored, unranked guest test")
			await _shot("live_question")
			game.api.call_fn("session-finish", {"session_id": game.session.get("session_id", ""), "reason": "quit"}, _on_reply)
			await _until(func(): return not reply.is_empty(), 30.0)
			ok(bool(reply.get("ok", false)), "LIVE: the server closes the test (%s)" % reply.get("code"))
			ok(not Tier.free_used(), "leaving with nothing scored keeps the free test")
			reply = {}
			game.api.call_fn("delete-account", {"confirm": true}, _on_reply)
			await _until(func(): return not reply.is_empty(), 30.0)
			print("SOLO live guest deleted ", reply)
			game.running = false
			game._close_overlays()

	game._show_results(_result())
	await _wait(5)
	ok(Tier.free_used(), "a scored result uses the free test")
	await _start("iq", true, "ALL")
	ok(_card() != null, "a second scored test opens the card")
	await _close_card()
	ok(Tier.lock_reason(game, true, false, "ALL") == "", "Practice stays open")
	_member(true)
	ok(Tier.full(game), "a subscriber has the full version")
	for c in [[false, false, "ALL"], [true, true, "LOG"], [true, true, "ALL"]]:
		ok(Tier.lock_reason(game, c[0], c[1], c[2]) == "", "a subscriber can start %s" % [c])
	_member(false)
	ok(Tier.lock_reason(game, true, true, "ALL") == "again", "it locks again when the subscription ends")
	cat.store_config = {"enabled": false}
	ok(Tier.full(game), "with the store off nothing is locked")
	print("SOLO OK" if fails == 0 else "SOLO FAIL: %d" % fails)
	quit(1 if fails else 0)
