extends SceneTree

## DEATH Landing screenshots at one window size (needs a window, not --headless):
##   godot --path . --resolution 1600x720 -s res://tools/shot_death_landing.gd -- <out_dir> <name>
## Saves <name>.png of the Landing once it has laid out. Reads the real saves only.

var f := 0
var out := "user://"
var nm := "landing"

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	if a.size() > 1:
		nm = a[1]
	root.add_child(load("res://scenes/games/death/death.tscn").instantiate())

func _process(_dt: float) -> bool:
	f += 1
	if f == 40:
		root.get_texture().get_image().save_png(out.path_join(nm + ".png"))
		print("shot ", nm, " ", root.size)
		return true
	return false
