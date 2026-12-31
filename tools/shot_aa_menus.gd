extends SceneTree

## Amazonia's menu screens in a real window: the Landing (with 🏆 Records), the
## Contracts ladder, the Records screen, and the fight HUD at text size 1.4.
##   godot --path . --resolution 540x1170 --script res://tools/shot_aa_menus.gd -- <out_dir>
## Starts a fight, so the save is removed afterwards if there was none before.

var out_dir := ""
var game: Control

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "user://aa_menu_shots"
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run()

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

func _shot(name: String) -> void:
	await _wait(4)
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("SHOT ", name)

func _run() -> void:
	var had_save := FileAccess.file_exists("user://ancient_assassins_save.json")
	await _wait(3)
	change_scene_to_file("res://scenes/games/ancient_assassins/ancient_assassins.tscn")
	await _wait(60)
	game = current_scene
	await _shot("m1_landing")
	game._open_contracts()
	await _wait(20)
	await _shot("m2_contracts")
	# Text size Extra large through the app's own setting (put back at the end).
	var settings := root.get_node_or_null("Settings")
	var old_size: int = int(settings.text_size) if settings else 1
	if settings:
		settings.set_text_size(2)
	await _wait(30)
	await _shot("m3_contracts_xl")
	if settings:
		settings.set_text_size(0)
	game.home._close_overlays()
	await _wait(5)
	game.home.show_records(-1)
	await _wait(30)
	await _shot("m4_records")
	game.home._close_overlays()
	if settings:
		settings.set_text_size(2)
	game.home.play_now(game._new_vs_cpu.bind(1))
	await _wait(10)
	if game.load_card:
		await _shot("m5_loading")
	while not game.started:   # the arena is made behind the menu (aa_world.gd "loading")
		await process_frame
	await _wait(10)
	game.world.skip_intro()
	game.banner_t = 0.0
	await _wait(40)
	await _shot("m5_hud_14")
	game._show_banner("Finishing blow!")
	await _wait(12)
	await _shot("m6_banner_14")
	if settings:
		settings.set_text_size(old_size)
	await _wait(5)
	if not had_save:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://ancient_assassins_save.json"))
	quit()
