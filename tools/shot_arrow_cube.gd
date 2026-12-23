extends SceneTree

## Arrow Cube in a real window: Landing, level 1, early levels (every kind and the shapes with
## gaps start in the first 30), a bump (the arrow turns red), a blocked linked pair, a ram, the
## Safe highlight, the Skull look and an Endless shape.
##   godot --path . --resolution 405x720 --script res://tools/shot_arrow_cube.gd -- <out_dir>
## Starts games and writes progress: run it with APPDATA pointing at a throwaway folder (as
## `hub.py boxes` does), on a hidden desktop while the PC is in use (docs/audit/LESSONS.md).

var out_dir := ""
var game: Control

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://arrow_cube_shots"
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run()

func _wait(frames: int) -> void:
	for _i in frames:
		await process_frame

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("shot ", name)

## First arrow of `kind` whose tap gives `result` ("" = any), or -1.
func _find(kind: String, result: String) -> int:
	for a in game.engine.arrows:
		if str(a.kind) == kind and (result == "" or game.engine.preview(int(a.id)).result == result):
			return int(a.id)
	return -1

func _run() -> void:
	await _wait(3)
	change_scene_to_file("res://scenes/games/arrow_cube/arrow_cube.tscn")
	await _wait(30)
	game = current_scene
	if game.cloud:  # never pull or push the account copy from a test (LESSONS 2026-12-16)
		game.cloud.queue_free()
		game.cloud = null
	if game.info and game.info.has_method("close"):
		game.info.close()
	await _shot("01_landing")
	game.home.play_now(game._start_level.bind(1))
	await _wait(20)
	await _shot("02_level1")
	for lv in [12, 22, 27, 32, 33, 34, 45, 120]:
		game._start_level(lv)
		await _wait(20)
		var kinds := {}
		for a in game.engine.arrows:
			kinds[a.kind] = int(kinds.get(a.kind, 0)) + 1
		print("level %d %s n=%d arrows=%d %s" % [lv, game.engine.params(lv).shape, game.engine.n, game.engine.arrows.size(), kinds])
		await _shot("03_level%d" % lv)
	game._start_level(32)
	await _wait(10)
	var id := _find("one", "blocked")
	if id >= 0:
		game._on_arrow_tapped(id, 0)
		await _wait(40)
		await _shot("04_bump_red")
	id = _find("pair", "blocked")
	if id >= 0:
		game._on_arrow_tapped(id, 0)
		await _wait(40)
		await _shot("05_pair_red")
	else:
		print("no blocked pair on level 32")
	game._start_level(32)
	await _wait(10)
	var ram := -1
	for a in game.engine.arrows:
		if str(a.kind) == "ram" and not game.engine.preview(int(a.id)).rammed.is_empty():
			ram = int(a.id)
	print("ram that knocks: ", ram)
	if ram >= 0:
		game._on_arrow_tapped(ram, 0)
		await _wait(8)
		await _shot("06_ram_knock")
	game._safe_now()
	await _wait(5)
	await _shot("07_safe")
	game.world.dist = game.world.base_dist * 0.5
	await _wait(5)
	await _shot("08_zoom")
	game.world.dist = game.world.base_dist
	game.world.turn(2.4, 0.5)
	await _wait(5)
	await _shot("09_back")
	game._set_skin("voodoo")
	await _wait(10)
	await _shot("10_skull")
	game._start_level(506)
	await _wait(20)
	await _shot("11_endless_skull")
	game._set_skin("classic")
	var vp := root.get_visible_rect().size
	print("pick centre -> ", game.world.pick(vp * 0.5))
	game.playing = false
	print("DONE")
	quit()
