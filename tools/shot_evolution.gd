extends SceneTree
## Evolution screenshots: Landing, a blob at size 1, sizes 2 / 4 / 7 (via the dev xp), the surface, a boss.
## godot --path . --resolution 1600x720 --script res://tools/shot_evolution.gd -- <out_dir> [skin]
## Starts a run: back up user://evolution_prefs.json first (shares the real saves; the run is marked DEV).

var g
var out := ""

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _shot(name: String, frames: int = 12) -> void:
	await _wait(frames)
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("SHOT ", name)

func _close_popups() -> void:
	g._popup_queue.clear()
	g.popup.visible = false
	paused = false

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	var skin: String = args[1] if args.size() > 1 else "classic"
	DirAccess.make_dir_recursive_absolute(out)
	await _wait(3)
	change_scene_to_file("res://scenes/games/evolution/evolution.tscn")
	await _wait(25)
	g = current_scene
	g._set_skin(skin)
	await _shot("00_landing", 30)
	g.prefs["picked"] = true
	g._start_run("normal")
	g.home.visible = false
	paused = false
	await _wait(5)
	_close_popups()
	await _shot("01_blob", 60)
	g.engine.dev_skip_tutorial()
	g.engine.dev_xp(1.0)
	await _wait(5)
	_close_popups()
	g.engine.player.pos.y = 260.0
	await _shot("02_size2_surface", 60)
	for i in 2:
		g.engine.dev_xp(1.0)
	await _wait(3)
	_close_popups()
	g.engine.player.pos.y = 2000.0
	await _shot("03_size4", 90)
	g.engine.god = true
	for i in 3:
		g.engine.dev_xp(1.0)
	await _wait(3)
	_close_popups()
	g.engine.player.pos.y = 5000.0
	await _shot("04_size7", 90)
	g.engine.dev_boss()
	for i in 600:
		await process_frame
		if g.popup.visible:
			_close_popups()
		if not g.engine.boss.is_empty() and i > 60:
			break
	await _shot("05_boss", 60)
	_close_popups()
	g._on_pause()
	await _shot("06_pause", 20)
	quit()
