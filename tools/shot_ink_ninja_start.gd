extends SceneTree

## The mission-start card of Ink Ninja (title, story, goal, "Press any button") for the first
## mission with its prologue and the longest other mission, in English and Spanish.
##   python tools/solo_run.py ink_ninja res://tools/shot_ink_ninja_start.gd <out_dir> --size 2340x1080

const Story = preload("res://scripts/games/ink_ninja/ink_ninja_story.gd")

func _initialize() -> void:
	_run.call_deferred()

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	await _wait(3)
	change_scene_to_file("res://scenes/games/ink_ninja/ink_ninja.tscn")
	await _wait(25)
	var game = current_scene
	game.info = null
	game.cloud = null
	await _wait(5)
	root.get_texture().get_image().save_png(out.path_join("landing_%d.png" % root.size.x))
	for loc in ["en", "es"]:
		TranslationServer.set_locale(loc)
		var longest := 2
		for st in range(2, Story.CHAPTERS.size() + 1):
			if tr(Story.CHAPTERS[st - 1][1]).length() > tr(Story.CHAPTERS[longest - 1][1]).length():
				longest = st
		for st in [1, longest]:
			game.engine.reset(1)
			game.engine.stage = st
			game.engine.build_stage()
			game.prologue = st == 1
			game.home.hide_home()
			paused = false
			game._begin()
			game.fade = 0.0
			game.card_t = 5.0   # the blinking prompt is on
			game.anim_t = 0.05
			await _wait(4)
			root.get_texture().get_image().save_png(out.path_join("start_%s_%02d_%d.png" % [loc, st, root.size.x]))
			print("SHOT start ", loc, " ", st, " view ", root.get_visible_rect().size)
	print("SOLO OK")
	quit(0)
