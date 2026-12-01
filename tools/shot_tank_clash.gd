extends SceneTree

## Screenshots of Tank Clash 3D (aiming, and a shell in flight):
##   godot --path . --resolution 450x900 --script res://tools/shot_tank_clash.gd
## Writes user://shot_tank_aim.png and user://shot_tank_fly.png. Touches no saves
## (it never pauses or finishes a fight).

var game
var t := 0

func _init() -> void:
	game = load("res://scenes/games/tank_clash/tank_clash.tscn").instantiate()
	root.add_child(game)

func _process(_delta: float) -> bool:
	t += 1
	if t == 5:
		if game.info and game.info.has_method("close"):
			game.info.close()
		game.home.hide_home()
		game.mode = "cpu"
		game.cpu_level = 1
		game._new_fight({"style": 1})
		game.engine.set_aim(0, 8.0, 14.0)
	if t == 60:
		root.get_texture().get_image().save_png(OS.get_user_data_dir() + "/shot_tank_aim.png")
		print("W1 ", game.engine.wind, " shots ", game.engine.shots)
		game._fire()
	if t == 100:
		root.get_texture().get_image().save_png(OS.get_user_data_dir() + "/shot_tank_fly.png")
		print("W2 ", game.engine.wind, " shots ", game.engine.shots, " phase ", game.phase)
		print("SHOTS ", OS.get_user_data_dir())
		return true
	return false
