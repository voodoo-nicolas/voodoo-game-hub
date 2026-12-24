extends SceneTree

## Ink Ninja's demo INSIDE the hub: missions 1-4 free, mission 5 on behind the hub's subscription card.
##   python tools/solo_run.py "" res://tools/test_ink_hub_demo.gd <out_dir> --timeout 200
## (a throwaway player; prints "SOLO OK" or "SOLO FAIL: ...").

var out := ""
var fails := 0
var store: Node
var game: Control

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

func _take() -> void:
	await _wait(25)
	game = current_scene
	game.info = null
	game.cloud = null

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

## The whole card, "Not now" included, must be on the screen.
func _fits() -> void:
	var c := _card()
	var view := root.get_visible_rect()
	ok(c != null and view.encloses(c._panel.get_global_rect()) and view.encloses(c._later.get_global_rect()),
		"the card fits the screen: %s in %s, scale %.2f" % [c._panel.get_global_rect() if c else null, view.size, c._center.scale.x if c else 0.0])

func _shot(n: String) -> void:
	await _wait(20)
	root.get_texture().get_image().save_png(out.path_join(n + ".png"))
	print("SHOT ", n)

func _save(st: int) -> void:
	game.SaveUtil.write(game.SAVE_PATH, {"score": 100, "stage": st, "lives": 3, "stars": 3, "diff": 1, "cp": 0.0, "all_scrolls": false})

func _run() -> void:
	await _wait(3)
	store = root.get_node("Store")
	var cat = root.get_node("Catalog")
	_member(false)
	change_scene_to_file("res://scenes/games/ink_ninja/ink_ninja.tscn")
	await _take()
	ok(game._solo() == null, "this must run as the hub, not the game's own app")
	await create_timer(6.0).timeout   # the live game list arrives after launch and replaces the entries
	cat.store_config = {"enabled": true, "trial_days": 3, "promos": true}
	var entry: Dictionary = cat.get_game("ink_ninja")
	_member(false)
	# Not marked in the manifest yet (today's live list): nothing locks.
	entry["tier"] = ""
	ok(not game._solo_locked(5) and not game._solo_locked(24), "no tier: nothing locked")
	entry["tier"] = "standalone"
	print("SOLO state ", store.access(entry), " same entry ", is_same(entry, cat.get_game("ink_ninja")), " demo ", store.demo("ink_ninja"), " kit ", game.HomeKit.demo("ink_ninja"), " entitlements ", store.status.get("entitlements"))
	for st in range(1, 25):
		ok(game._solo_locked(st) == (st > 4), "mission %d lock" % st)
	_member(true)
	ok(not game._solo_locked(5), "a subscriber has every mission")
	_member(false)

	# Door 1: mission 4 won -> the Landing with the card; the progress is kept.
	game._new_game(1)
	game.engine.stage = 4
	game.engine.build_stage()
	game.engine.state = "won"
	var old := game
	game._after_pause()
	for i in 200:
		if current_scene != null and current_scene != old:
			break
		await process_frame
	ok(current_scene != old, "after mission 4 the Landing comes back")
	await _take()
	ok(_card() != null, "after mission 4 the hub's card is up")
	ok(int(game.SaveUtil.read(game.SAVE_PATH).get("stage", 0)) == 5, "the save waits at mission 5")
	await _shot("after_mission_4")
	_fits()
	print("SOLO before the card closes: paused ", paused)
	await _close_card()
	print("SOLO after: card ", _card(), " paused ", paused)
	ok(_card() == null and game.home._paused_by_me and not game.started, "Not now closes it: the Landing is back")

	# Door 2: the mission list.
	game._mark_reached(1, 6)
	var list: Control = game._show_missions()
	if list != null:
		await _shot("mission_list")
		game._start_mission(1, 5, list)
		await _wait(5)
		ok(_card() != null and not game.started, "mission 5 from the list opens the card")
		await _close_card()
	else:
		ok(false, "mission list function not found")

	# Door 3: Resume; then subscribing on the card carries on at mission 5.
	_save(5)
	game.home.play_now(game._load_saved_game)
	await _wait(5)
	ok(_card() != null and not game.started, "Resume into mission 5 opens the card")
	_member(true)
	store.changed.emit()
	await _wait(10)
	print("SOLO after subscribing: card ", _card(), " paused ", paused)
	ok(_card() == null and not paused, "subscribed: the card is gone, the game runs")
	ok(game.engine.stage == 5 and game.started, "subscribed: mission 5 starts (stage %d)" % game.engine.stage)
	await _shot("subscribed_mission_5")

	# A free mission still resumes for a non-subscriber.
	_member(false)
	change_scene_to_file("res://scenes/games/ink_ninja/ink_ninja.tscn")
	await _take()
	_save(4)
	game.home.play_now(game._load_saved_game)
	await _wait(5)
	ok(_card() == null and game.started and game.engine.stage == 4, "mission 4 resumes free")
	print("SOLO OK" if fails == 0 else "SOLO FAIL: %d" % fails)
	quit(1 if fails else 0)
