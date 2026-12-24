extends SceneTree

## The hub demos of the standalone-tier games (owner 2026-12-24), one game per run:
##   python tools/solo_run.py "" res://tools/test_hub_demos.gd <out_dir> <game id> --size 1280x720 --timeout 120
## For each game: what is free opens no card, each door into the full game opens the subscription card
## and starts nothing, "Not now" gives the Landing (or the game) back, a subscriber gets no card.
## (a throwaway player; prints "SOLO OK <id>" or "SOLO FAIL <id>: ...").

var out := ""
var id := ""
var fails := 0
var store: Node
var game: Control

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	id = a[1]
	_run()

func _step(what: String) -> void:      # where a run that hangs got to
	print("SOLO .. ", what, " ", Time.get_ticks_msec(), " ms")

func ok(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		print("SOLO FAIL %s: %s" % [id, what])

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _member(on: bool) -> void:
	var now := int(Time.get_unix_time_from_system())
	store.status = {"now": now, "fetched": now, "trials": {}, "entitlements":
		[{"kind": "hub", "product_id": "comp", "state": "active", "expires": null}] if on else []}

func _card() -> Node:
	if current_scene == null:
		return null
	for c in current_scene.get_children():
		if c.get_script() != null and str(c.get_script().resource_path) == "res://scripts/common/paywall.gd" and not c.is_queued_for_deletion():
			return c
	return null

func _take() -> void:
	await _wait(25)
	game = current_scene
	for k in ["info", "cloud"]:
		if k in game:
			game.set(k, null)

func _open() -> void:
	paused = false
	change_scene_to_file("res://scenes/games/%s/%s.tscn" % [id, id])
	await _take()

## Runs a door; the scene may reload (demo_home). Then the card must be up (or not).
func _door(what: String, go: Callable, want: bool, shot := "") -> void:
	var old := game
	_step(what)
	go.call()
	for i in 90:
		await process_frame
		if _card() != null:
			break
	if current_scene != old:
		await _take()
	await _wait(6)
	ok((_card() != null) == want, "%s: card %s" % [what, "missing" if want else "shown"])
	if want and _card() != null:
		var view := root.get_visible_rect()
		ok(view.encloses(_card()._later.get_global_rect()), what + ": Not now is on the screen")
		if shot != "":
			await _wait(10)
			root.get_texture().get_image().save_png(out.path_join("%s_%s.png" % [id, shot]))
			print("SHOT ", id, " ", shot)
		_card()._later.pressed.emit()
		await _wait(8)
		ok(_card() == null, what + ": Not now closes the card")

func _landing(what: String) -> void:
	ok(game.home.is_home_visible() if game.home.has_method("is_home_visible") else game.home.home.visible, what + ": the Landing is up")

func _run() -> void:
	await _wait(3)
	store = root.get_node("Store")
	var cat = root.get_node("Catalog")
	_member(false)
	_step("open")
	await _open()
	_step("opened")
	await create_timer(6.0).timeout   # the live game list arrives after launch and replaces the entries
	cat.store_config = {"enabled": true, "trial_days": 3, "promos": true}
	var entry: Dictionary = cat.get_game(id)
	entry["tier"] = ""
	ok(not game.HomeKit.demo(id), "no tier in the list: no demo")
	entry["tier"] = "standalone"
	ok(game.HomeKit.demo(id), "standalone tier: demo")
	_member(true)
	ok(not game.HomeKit.demo(id), "a subscriber has the full game")
	_member(false)
	if has_method("_t_" + id):
		await call("_t_" + id)
	else:
		ok(false, "no test for this game")
	print("SOLO %s %s" % ["OK" if fails == 0 else "FAILED", id])
	quit(0 if fails == 0 else 1)

func _t_geometry_wars() -> void:
	var last: int = game.Levels.demo_last()
	print("SOLO demo ends after level ", last, " of ", game.Levels.count())
	game.home.hide_home()
	await _door("the boss of world 1", game._start_level.bind(last, false, ""), false)
	ok(game.game_active and game.level_id == last, "the boss level runs")
	await _door("the next level", game._start_level.bind(last + 1, false, ""), true, "next_level")
	_landing("after the next level")
	_member(true)
	game.home.hide_home()
	await _door("subscriber, next level", game._start_level.bind(last + 1, false, ""), false)
	game._save_game()
	_member(false)
	await _open()
	await _door("Resume a locked level", func(): game.home.play_now(game._resume_saved), true)
	_landing("Resume")

func _t_death() -> void:
	game.home.hide_home()
	await _door("mission 4", game._start_mission.bind(3), false)
	await _door("mission 5", game._start_mission.bind(4), true, "mission_5")
	_landing("mission 5")
	await _door("a quick game", game._start_quick.bind(0), false)
	_member(true)
	await _door("subscriber, mission 5", game._start_mission.bind(4), false)
	game._save_game()
	_member(false)
	await _open()
	await _door("Resume mission 5", func(): game.home.play_now(game._load_saved_game), true)
	_landing("Resume")

func _t_road_rage() -> void:
	game.home.hide_home()
	await _door("Rookie Cup", game.start_gp.bind(0), false)
	ok(game.racing, "the Rookie Cup races")
	await _door("Rage Cup", game.start_gp.bind(1), true, "rage_cup")
	_landing("Rage Cup")
	game.home.hide_home()
	await _door("time trial on track 2", game.start.bind("trial", 1), false)
	await _door("time trial on track 4", game.start.bind("trial", 3), true)
	await _door("online", game.online_host.bind(0), true)
	await _door("join online", game.online_join, true)
	_member(true)
	game.home.hide_home()
	await _door("subscriber, Rage Cup", game.start_gp.bind(1), false)

func _t_hue_hunt() -> void:
	game.prefs.safety_ok = true
	for i in 3:
		game.home.hide_home()
		await _door("hunt %d" % (i + 1), game._start_daily, false)
	ok(game._hunts_today() == 3, "three hunts counted (%d)" % game._hunts_today())
	await _door("hunt 4", game._start_attack, true, "hunt_4")
	_landing("hunt 4")
	await _door("host", game._open_mp_setup, true)
	await _door("join", game._open_join, true)
	game.SaveUtil.write(game.DEMO_PATH, {"day": "2020-01-01", "n": 3})
	ok(game._hunts_today() == 0, "a new day has three again")
	game.SaveUtil.write(game.DEMO_PATH, {"day": Time.get_date_string_from_system(), "n": 3})
	_member(true)
	game.home.hide_home()
	await _door("subscriber, hunt 5", game._start_daily, false)

func _t_trace_it() -> void:
	game._open_picker()
	await _door("a warm-up drawing", game._pick_drawing.bind("star", ""), false)
	await _door("another collection", game._pick_drawing.bind("nautilus", ""), true, "nautilus")
	await _door("gallery", game._pick_gallery, true)
	await _door("camera photo", game._start_snap, true)
	game.SaveUtil.write(game.SAVE_PATH, {"source": {"kind": "photo"}, "engine": {}})
	await _open()
	await _door("Resume a photo", func(): game.home.play_now(game._resume), true)
	_landing("Resume")

func _t_wolf_pack() -> void:
	game.home.hide_home()
	await _door("the new world", game._new_world, false)
	ok(game.started and game.world_n == 0, "the world starts")
	game._handle([["task_done", "w2"]])
	ok(game._demo_t < 0.0, "task 2 done: play goes on")
	game._handle([["task_done", "w3"]])
	ok(game._demo_t > 0.0 and game.world_n == 3, "task 3 done: the demo is about to end")
	var old := game
	for i in 900:
		await process_frame
		if current_scene != old and current_scene != null:
			break
	await _take()
	await _door("after task 3", func(): pass, true, "after_task_3")
	_landing("after task 3")
	await _door("Resume past the demo", func(): game.home.play_now(game._start_world), true)
	_landing("Resume")
	_member(true)
	await _door("subscriber, Resume", func(): game.home.play_now(game._start_world), false)
	ok(game.started and game.world_n == 3, "the subscriber's world carries on at task 4")

func _t_evolution() -> void:
	game.home.hide_home()
	await _door("a new run", game._start_run.bind("easy"), false)
	while game.popup.visible:   # "Survive": it holds the game still until closed
		game._close_popup()
		await _wait(20)
	print("SOLO Amoeba starts at size ", game.EvEngine.size_level(game.EvEngine.STAGES[2][0]))
	ok(not game._demo_over(1) and game._demo_over(2), "Microbe free, Amoeba locked")
	game.engine.xp = 0.0
	for i in 4000:
		if game.engine.stage() >= 2:
			break
		game.engine.xp += 0.5
		game.engine.player.mass = game.engine.mass_of_xp(game.engine.xp)
	ok(game.engine.stage() == 2, "the creature is an Amoeba")
	await _door("growing into an Amoeba", func():      # as in play: the step makes the event, the game reads it at once
		game.engine._check_level_up()
		game._handle_events(), true, "amoeba")
	_landing("Amoeba")
	await _door("Resume an Amoeba", func(): game.home.play_now(game._load_saved_game), true)
	_landing("Resume")
	_member(true)
	await _door("subscriber, Resume", func(): game.home.play_now(game._load_saved_game), false)
	ok(game.started and game.engine.stage() == 2, "the subscriber's Amoeba carries on")

func _t_runner2() -> void:
	game.home.hide_home()
	game.engine = game.Engine_.new()
	game.engine.reset(1, {})
	game.started = true
	game._save_game()
	await _open()
	await _door("Resume in Cradle Reach", func(): game.home.play_now(game._continue_game), false)
	ok(game.started, "Act I runs")
	await _door("the gate", game._jump.bind("veil_expanse"), true, "gate")
	ok(game.engine.sector == "cradle_reach", "still in Cradle Reach")
	await _door("Act I done", game._after_missions.bind(["N12"]), true)
	game.engine.sector = "veil_expanse"
	game.engine.loc = ""
	game._save_game()
	await _open()
	await _door("Resume past the gate", func(): game.home.play_now(game._continue_game), true)
	_landing("Resume")

func _t_beached2() -> void:
	await _door("a new island", game._start_island.bind("Ana", game.Castaway.PICK[0]), false)
	game.home.hide_home()
	ok(game.started and game.engine.tut >= 0, "the opening runs")
	ok(not game._demo_over(), "the opening is free")
	game.engine.tut = -1
	game._handle_events([{"type": "tut_done"}])
	var old := game
	for i in 1200:
		await process_frame
		if current_scene != old and current_scene != null:
			break
	await _take()
	await _door("the opening is over", func(): pass, true, "opening_over")
	_landing("the opening is over")
	await _door("Resume", func(): game.home.play_now(game._continue_game), true)
	_landing("Resume")

func _t_creation() -> void:
	game.engine.paywall_on = game.Gate.live() or game.HomeKit.demo("creation")
	ok(game.engine.can_collect(), "a new player can collect")
	for id in game.engine.item_order:
		if game.engine.found_count() < 50:
			game.engine._add_found(id)
	ok(game.engine.found_count() == 50 and not game.engine.can_collect(), "the demo ends at 50 items")
	for n in root.find_children("*", "CanvasLayer", true, false):   # the first-launch film
		if n.layer == 99:
			n.queue_free()
	await _door("the unlock", game._show_unlock, true, "unlock")
	_member(true)
	game._on_hub_unlocked()
	await _wait(5)
	ok(game.engine.can_collect(), "a subscriber collects on")
