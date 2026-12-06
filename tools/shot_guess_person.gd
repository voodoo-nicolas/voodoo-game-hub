extends SceneTree

## Screenshots of Guess the Person (board, mid-flip, Skull mode, answer pictures):
##   godot --path . --resolution 450x960 --script res://tools/shot_guess_person.gd
## Writes user://shot_gp_*.png. Touches no saves (never calls _new_game / pause).

var game
var t := 0

func _init() -> void:
	game = load("res://scenes/games/guess_person/guess_person.tscn").instantiate()
	root.add_child(game)

func _shot(n: String) -> void:
	root.get_texture().get_image().save_png(OS.get_user_data_dir() + "/shot_gp_%s.png" % n)

func _process(_delta: float) -> bool:
	t += 1
	match t:
		5:
			if game.info and game.info.has_method("close"):
				game.info.close()
			game.home.hide_home()
			game.engine.new_game(5, 1)
			game._begin()
		40:
			_shot("board")
			for i in 24:
				if i % 3 == 0:
					game.engine.my_up[i] = false
			game._update()
		52:
			_shot("flip")
		120:
			_shot("down")
			game._set_skin("voodoo")
			game.engine.my_up = []
			for i in 24:
				game.engine.my_up.append(true)
			game._snap_flips = true
			game._update()
		160:
			_shot("skull")
			game._open_cat(game.CATS[9])
		190:
			_shot("weapons")
			game._close_questions()
			game._set_skin("classic")
			game._open_cat(game.CATS[3])
		220:
			_shot("gender")
			game._close_questions()
			game._open_cat(game.CATS[0])
		250:
			_shot("hairlen")
			print("SHOTS ", OS.get_user_data_dir())
			return true
	return false
