extends SceneTree

## Screenshots of The Runner's 3D screens (needs a window, not --headless):
##   godot --path . --resolution 1280x720 --script res://tools/shot_the_runner_3d.gd -- <out_dir>
## The sector from outside the ship and from the cockpit, a flight, the gate, every sector, a
## battle in both views, the Options section. Like tools/shot_the_runner.gd it writes the game's
## autosave and puts the owner's real one back; it does the same for the 3D choices file.

const SAVE := "user://the_runner_save.json"
const PREFS := "user://the_runner_prefs.json"

var out_dir := ""
var game: Control

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://the_runner_shots_3d"
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run()

func _shot(name: String) -> void:
	await process_frame
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("SHOT ", name)

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

func _backup(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""

func _restore(path: String, text: String) -> void:
	if text != "":
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(text)
		f.close()
	elif FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _run() -> void:
	var save_backup := _backup(SAVE)
	var prefs_backup := _backup(PREFS)
	if FileAccess.file_exists(PREFS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PREFS))
	await _wait(3)
	change_scene_to_file("res://scenes/games/the_runner/the_runner.tscn")
	await _wait(25)
	game = current_scene
	game.home.start_mode(game.home.cfg["modes"][0])
	await _wait(10)
	if game.info and "overlay" in game.info and game.info.overlay and game.info.overlay.visible:
		game.info.close()
	var c = game.creator
	c.cap.name = "Mira Vale"
	c._go("race")
	c._pick_race("ssaryn")
	c._go("perks")
	c._toggle("G07")
	c._toggle("G12")
	c._go("summary")
	c._finish()
	await _wait(8)
	game._skip_story()
	await _wait(5)
	var e = game.engine
	e.clean = 9000
	game.launch()
	await _wait(20)
	await _shot("01_docked_outside")
	game.toggle_view()
	await _wait(10)
	await _shot("02_docked_cockpit")
	game.toggle_view()
	game.map.world_tapped.emit("brass_garden")
	game.map.selected = "brass_garden"
	await _shot("03_course_card")
	game._set_course("brass_garden")
	e.rng.seed = 12345
	await _wait(240)
	await _shot("04_flying_outside")
	game.toggle_view()
	await _wait(20)
	await _shot("05_flying_cockpit")
	game.toggle_view()
	game._toggle_overview()
	await _shot("06_chart")
	game._toggle_overview()
	# the gate
	game.map.target = ""
	e.encounter = {}
	e.loc = ""
	e.ship_pos = e.gate_pos() + Vector2(-34, 6)
	game.map._heading = 0.1
	await _wait(60)
	await _shot("07_gate")
	# raiders: the dogfight in both views
	e.ship_pos = Vector2(500, 500)
	e._open_pirates("A raider ship drops out of the dark and hails you.")
	game.show_encounter()
	await _shot("10_raiders_card")
	game._choose("fight")
	await _wait(3)
	game._close_over()
	game.show_battle()
	await _wait(50)
	await _shot("11_battle_outside")
	game.toggle_view()
	await _wait(30)
	await _shot("12_battle_cockpit")
	game.toggle_view()
	var guard := 0
	game.battle.auto_fire = true
	while game.battle != null and guard < 2400:
		if game.battle.sim.outcome == "":
			var t: Dictionary = game.battle.sim.target_foe()
			if not t.is_empty():
				game.battle._head = (t.pos - game.battle.sim.p.pos).angle()
		await _wait(1)
		guard += 1
		if guard == 90:
			await _shot("13_battle_later")
	await _shot("14_battle_result")
	game._after_encounter()
	# a wing of three with shields
	e.encounter = {"kind": "battle", "enemy": "ashscale_raider", "log": []}
	game.show_battle()
	await _wait(70)
	await _shot("15_battle_wing")
	game.battle.finished.emit("fled", game.battle.sim.result_info())
	await _wait(5)
	game._after_encounter()
	# the other sectors
	e.ship = "runner"
	var tier := 1
	for s in ["veil_expanse", "ember_drift", "hollow_deep"]:
		tier += 1
		e.tier = tier
		e.sector = s
		e.loc = ""
		e.encounter = {}
		e.ship_pos = e.gate_pos() + Vector2(120, -80)
		game.show_map()
		game.map._heading = -0.5
		await _wait(40)
		await _shot("20_sector_" + s)
	# the Options section
	game.home.pause()
	await _wait(5)
	game.home._show_options()
	await _wait(8)
	await _shot("30_options")
	_restore(SAVE, save_backup)
	_restore(PREFS, prefs_backup)
	quit()
