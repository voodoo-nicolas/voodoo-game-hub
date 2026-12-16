extends SceneTree

## DEATH M2 screenshots (needs a window, not --headless):
##   godot --path . --resolution 1280x720 -s res://tools/shot_death_m2.gd -- <out_dir>
## The campaign in play: mission 5's opening card (NEW: Shovel, Coffin Plank),
## the battle under it, the result panel with stars, and the CAMPAIGN path with
## that result on it. Touches the real saves: it removes the DEATH save and the
## campaign progress it made (user://death_campaign.json) at the end, so run it
## only where no real campaign progress exists (or back it up first). Never seed progress before the
## game opens on a signed-in PC: CloudSave's first pull would upload it (keeps the higher copy).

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
		[30, "start"], [40, "snap:m2_01_card"], [5, "fight"], [90, "snap:m2_02_battle"],
		[5, "win"], [30, "snap:m2_03_won"], [5, "home"], [40, "campaign"], [60, "snap:m2_04_path"],
		[5, "battle"], [40, "snap:m2_05_battle_doors"], [5, "end"],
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
			g._pick_mission(4)
			g.home.start_mode({"key": "campaign", "action": g._start_campaign})
		"fight":
			g._close_intro()
		"win":
			for u in g.engine.units:   # the foes fall; one of yours too (2 stars)
				if u["team"] != 0 or u["name"] == "Marrow":
					u["alive"] = false
					u["hp"] = 0
			var lost := false
			for u in g.engine.units:
				if u["team"] == 0 and not lost:
					u["alive"] = false
					u["hp"] = 0
					lost = true
			g._on_over(0)
		"home":
			g.over_panel.visible = false
			g.home.show_home()
		"campaign":
			g.home.go_screen("campaign")
		"battle":
			g.home.go_screen("cpu")
		"end":
			# never let the made-up progress reach the account: CloudSave pushes a waiting copy on exit
			# (2026-12-15: a windowed shot run on a signed-in PC uploaded fake stars)
			if g.cloud and g.cloud.get("_timer") != null:
				g.cloud._timer.stop()
			for f in ["user://death_save.json", "user://death_campaign.json"]:
				DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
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
