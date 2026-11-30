extends SceneTree
## Bug Chain look pass screenshots: landing, level intro, play, a pop burst, a chain, a bomb,
## danger, the cleared card.
## godot --path . --resolution 540x1170 --script res://tools/shot_bug_chain.gd -- <out_dir> [skin]
## Starts games: back up user://bug_chain_*.json first (shares the real saves).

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
	var args := OS.get_cmdline_user_args()
	out = args[0]
	var skin: String = args[1] if args.size() > 1 else "classic"
	DirAccess.make_dir_recursive_absolute(out)
	await _wait(3)
	change_scene_to_file("res://scenes/games/bug_chain/bug_chain.tscn")
	await _wait(25)
	g = current_scene
	g._set_skin(skin)
	await _shot("00_landing")
	g.mode = "campaign"
	g._start_level(7)
	g.home.visible = false
	paused = false
	await _shot("01_intro", 6)
	await _shot("02_play", 150)
	g._on_event(["pop", Vector2(40, 60), 5, 0, 0])
	await _shot("03_pop", 3)
	g._on_event(["pop", Vector2(60, 50), 4, 2, 2])
	await _shot("04_chain", 4)
	g._on_event(["power", g.E.P_BOMB, Vector2(50, 70)])
	await _shot("05_bomb", 2)
	g._level_cleared()
	await _shot("06_cleared", 40)
	quit()
