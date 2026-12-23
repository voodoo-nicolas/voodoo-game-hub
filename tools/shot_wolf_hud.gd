extends SceneTree

## Stonewater's play screen and its overlays, for a look at the HUD (compass frame and glows, map, pack page, wheel).
##   godot --path . --resolution 1280x720 --rendering-method forward_plus --script res://tools/shot_wolf_hud.gd -- <out_dir>
## Needs a window (no --headless). Uses the game's review_* helpers: the open world at the last task, never saved.

var game: Control

func _initialize() -> void:
	_run()

func _wait(n: int) -> void:
	for _i in n:
		await process_frame

func _shot(out_dir: String, name: String) -> void:
	await _wait(6)
	game.get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "user://wolf_shots"
	DirAccess.make_dir_recursive_absolute(out_dir)
	await _wait(3)
	set_meta("intro_left_wolf_pack", Time.get_ticks_msec() + 100000000)   # no intro film over the shots
	change_scene_to_file("res://scenes/games/wolf_pack/wolf_pack.tscn")
	await _wait(25)
	game = current_scene
	await _wait(20)
	await _shot(out_dir, "landing")
	game.review_play()
	await _wait(60)
	await _shot(out_dir, "play")
	game.engine.howl_tap()
	await _wait(20)
	await _shot(out_dir, "play_howled")
	game.engine.sense()
	await _wait(90)
	await _shot(out_dir, "play_scent")
	game.review_menu()
	await _shot(out_dir, "menu")
	game.review_map()
	await _wait(20)
	await _shot(out_dir, "map")
	game.review_pack()
	await _wait(10)
	await _shot(out_dir, "pack")
	game.review_wheel()
	await _shot(out_dir, "wheel")
	# Round 2: a rival winding up (the red warning), the herd's leader (gold ring), and the night.
	game.review_close()
	await _wait(10)
	var e = game.engine
	e.hero.hp = e.hero.max_hp
	e._spawn_rival((e.hero.p as Vector2) + Vector2(150, 60), false, "roam", e.hero.p)
	e._spawn_rival((e.hero.p as Vector2) + Vector2(-140, 90), false, "roam", e.hero.p)
	for _i in 240:
		await process_frame
		var seen := false
		for r in e.rivals:
			if r.alive and float(r.get("tele", 0.0)) > 0.5:
				seen = true
		if seen:
			break
	game.get_viewport().get_texture().get_image().save_png(out_dir.path_join("tell.png"))
	e.rivals.clear()
	for a in e.herd:
		if bool(a.get("prime", false)) and a.alive:
			e.hero.p = (a.p as Vector2) + Vector2(75, 20)
			e.hero.face = Vector2(-1, 0)
			break
	if game.world != null:
		game.world.snap()
	await _wait(40)
	await _shot(out_dir, "leader")
	# Round 3: hold the leader (the bite's hit), then the herd's warned charge.
	var lead = null
	for a2 in e.herd:
		if bool(a2.get("prime", false)) and a2.alive:
			lead = a2
			break
	if lead != null:
		game.review_bite = true
		for _i in 300:
			e.hero.p = (lead.p as Vector2) + Vector2(38, 10)
			await process_frame
			if e.hold_id == lead.id:
				break
		print("HOLD ", e.hold_id == lead.id)
		await _wait(4)
		game.get_viewport().get_texture().get_image().save_png(out_dir.path_join("hold.png"))
		var warned := false
		for _i in 600:
			await process_frame
			for a3 in e.herd:
				if str(a3.get("chg", "")) == "wind" and float(a3.get("tele", 0.0)) > 0.5:
					warned = true
			if warned:
				break
		print("CHARGE WARN ", warned)
		game.get_viewport().get_texture().get_image().save_png(out_dir.path_join("charge_warn.png"))
		var hp0: float = e.hero.hp
		for _i in 240:
			await process_frame
			if e.hero.hp < hp0:
				break
		print("CHARGE HIT ", e.hero.hp < hp0)
		await _wait(3)
		game.get_viewport().get_texture().get_image().save_png(out_dir.path_join("charge_hit.png"))
		game.review_bite = false
	e.clock = 0.8
	await _wait(60)
	await _shot(out_dir, "night")
	quit()
