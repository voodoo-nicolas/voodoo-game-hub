extends SceneTree
## Barrel Climb look pass screenshots: landing, play, a jump, a smash, a hit, level clear.
## godot --path . --resolution 540x1170 --script res://tools/shot_barrel_climb.gd -- <out_dir>
## Starts games: shares the real save user://barrel_climb_save.json.

var g
var out := ""

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _shot(name: String, frames: int = 12) -> void:
	await _wait(frames)
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("SHOT ", name)

func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	await _wait(3)
	change_scene_to_file("res://scenes/games/barrel_climb/barrel_climb.tscn")
	await _wait(25)
	g = current_scene
	g._set_skin(OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else "classic")
	await _shot("00_landing")
	g.engine.reset(1, 5)
	g._begin()
	g.home.visible = false
	paused = false
	await _shot("01_play", 90)
	g.jump_queued = true
	await _shot("02_jump", 8)
	g._process_event("smash") if g.has_method("_process_event") else g._burst(Vector2(g.engine.px + 30, g.engine.py - 30), g.BARREL)
	await _shot("03_smash", 4)
	g.engine.hammer_t = 5.0
	await _shot("04_hammer", 20)
	g.engine.hammer_t = 0.0
	g.banner = tr("Ouch!")
	g.after = 1.6
	g._burst(Vector2(g.engine.px, g.engine.py - 18.0), g.HERO)
	await _shot("05_hit", 6)
	g.after = 0.0
	g.banner = ""
	quit()
