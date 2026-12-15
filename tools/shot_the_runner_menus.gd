extends SceneTree

## Screenshots of The Runner's menus and shops (needs a window, not --headless):
##   godot --path . --audio-driver Dummy --resolution 1280x720 --script res://tools/shot_the_runner_menus.gd -- <out_dir>
## The Landing (no save / with a save), creation, the dock list, Market, Shipyard (three tabs), the job
## board, the pause card. It writes the game's autosave and puts the owner's real one back afterwards.

const SAVE := "user://the_runner_save.json"

var out_dir := ""
var game: Control

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://the_runner_shots"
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

func _run() -> void:
	var backup := FileAccess.get_file_as_string(SAVE) if FileAccess.file_exists(SAVE) else ""
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	await _wait(3)
	change_scene_to_file("res://scenes/games/the_runner/the_runner.tscn")
	await _wait(40)
	game = current_scene
	await _shot("01_landing")
	game.home.start_mode(game.home.cfg["modes"][0])
	await _wait(10)
	if game.info and "overlay" in game.info and game.info.overlay and game.info.overlay.visible:
		game.info.close()
	var c = game.creator
	c.cap.name = "Mira Vale"
	c.cap.gender = "Female"
	c._go("race")
	await _shot("02_create_race")
	c._go("perks")
	c._toggle("G07")
	c._toggle("G12")
	c._go("summary")
	c._finish()
	await _wait(8)
	game._skip_story()
	await _wait(40)
	var e = game.engine
	e.clean = 9000
	e.dirty = 1200
	e.hull = e.max_hull() - 10
	game.refresh()
	await _wait(10)
	await _shot("03_dock")
	game.dock.open("market")
	await _wait(20)
	await _shot("04_market")
	game.dock._buy("water")
	game.dock._set_qty(5)
	game.dock._buy("food")
	await _wait(20)
	await _shot("05_market_bought")
	game.dock.open("shipyard")
	await _wait(30)
	await _shot("06_shipyard_hull")
	for slot in ["engine", "weapons"]:
		game.dock.set_meta("slot", slot)
		game.dock.rebuild()
		await _wait(12)
		await _shot("07_shipyard_" + slot)
	game.dock.open("jobs")
	await _wait(12)
	await _shot("08_jobs")
	game.dock.open("")
	await _wait(5)
	game.home.pause()
	await _wait(20)
	await _shot("09_pause")
	game.home.go_home()
	await _wait(40)
	await _shot("10_landing_resume")
	await _wait(3)
	if backup != "":
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_string(backup)
		f.close()
	elif FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	quit()
