extends SceneTree

## DEATH M3 screenshots (needs a window, not --headless):
##   godot --path . --resolution 1280x720 -s res://tools/shot_death_m3.gd -- <out_dir>
## PC controls (Tab aim mode with the power slider, move mode), the fossils in the ground
## (zoomed out on Ossuary Steps), the BATTLE doors with ONLINE and the ONLINE screen.
## Removes the DEATH save it may leave.

var g
var out := "user://"
var steps := []
var si := 0
var wait := 0

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	root.size = Vector2i(1280, 720)
	g = load("res://scenes/games/death/death.tscn").instantiate()
	root.add_child(g)
	steps = [
		[30, "start"], [60, "aim"], [10, "snap:m3_01_aim"], [5, "move"], [10, "snap:m3_02_move"], [5, "crates"], [45, "snap:m4_crates"],
		[5, "fossils"], [40, "snap:m3_03_fossils"], [5, "home"], [30, "battle"], [40, "snap:m3_04_battle"],
		[5, "online"], [40, "snap:m3_05_online"], [5, "end"],
	]

func _snap(name_: String) -> void:
	root.get_texture().get_image().save_png(out.path_join(name_ + ".png"))
	print("shot ", name_)

func _do(what: String) -> void:
	if what.begins_with("snap:"):
		_snap(what.substr(5))
		return
	match what:
		"start":
			if g.info and g.info.has_method("close"):
				g.info.close()
			g.map_choice = 3
			g.home.start_mode({"key": "2p", "action": g._start_local})
		"aim":
			g.engine.phase = "aim"
			g.aim_mode = true
			g.pc_power = 0.85
			g.power_slider.set_value_no_signal(0.85)
		"move":
			g.aim_mode = false
		"crates":   # M4: one crate under its parachute, two on the ground beside the active skeleton
			var u: Dictionary = g.engine.unit()
			var p: Vector2 = u["pos"]
			g.engine.crates = [
				{"pos": p + Vector2(70, -150), "kind": "hp", "w": "", "air": true},
				{"pos": p + Vector2(-90, 0), "kind": "ammo", "w": "keg", "air": true},
				{"pos": p + Vector2(130, 0), "kind": "hp", "w": "", "air": true}]
			g.engine.crates[1]["pos"].y -= 30
			g.engine.crates[2]["pos"].y -= 30
		"fossils":
			g.zoom = 0.62
			g.focus = Vector2(1024, 640)
			g.manual_t = 60.0
		"home":
			g.home.show_home()
		"battle":
			g.home.go_screen("cpu")
		"online":
			g.home.go_screen("online")
		"end":
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://death_save.json"))
			quit()

func _process(_dt: float) -> bool:
	if si >= steps.size():
		return true
	wait += 1
	if wait >= int(steps[si][0]):
		wait = 0
		_do(str(steps[si][1]))
		si += 1
	return false
