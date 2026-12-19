extends SceneTree
## Neon Blast §19f box re-audit (STANDARDS §19f, 2026-12-19): every menu screen, every pop-up and the
## pause menu, so the boxes can be counted on the pictures. Run on a throwaway user:// folder
## (APPDATA pointed at a temp dir): it fakes campaign progress (all familiars, ship open).
##   godot --path . --fixed-fps 60 --resolution 1170x540 --script res://tools/shot_neon_blast_boxes.gd -- <out_dir> [text_size 0|2]

var g
var out := ""

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _shot(name: String, frames: int = 30) -> void:
	await _wait(frames)
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("SHOT ", name)

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	await _wait(3)
	if args.size() > 1:
		var st := root.get_node_or_null("Settings")
		if st != null and st.has_method("set_text_size"):
			st.set_text_size(int(args[1]))
	set_meta("intro_left_geometry_wars", Time.get_ticks_msec() + 1000000000)  # skip the intro film
	change_scene_to_file("res://scenes/games/geometry_wars/geometry_wars.tscn")
	await _wait(40)
	g = current_scene
	await _shot("00_landing", 60)
	for s in ["modes", "challenges", "records", "options", "howto"]:
		g.home.go_screen(s)
		await _shot("01_" + s, 50)
		g.home.go_screen("landing")
		await _wait(20)
	# campaign with every familiar and the ship open
	var c = g.campaign
	var Levels = c.Levels
	c.data = c.load_progress() if c.has_method("load_progress") else c.data
	g._open_campaign(false)
	await _wait(20)
	var d: Dictionary = c.data
	d.beaten[str(Levels.first_boss())] = true
	for i in range(1, 73):
		d.stars[str(i)] = 3
	c.refresh()
	await _shot("10_campaign_map", 40)
	c._show_card(5)
	await _shot("11_level_card", 30)
	c._close_card()
	c._show_upgrades()
	await _shot("12_familiar_popup", 30)
	c._close_card()
	c._show_ship()
	await _shot("13_ship_popup", 30)
	c._close_card()
	g._open_campaign(true)
	c._show_card(1)
	await _shot("14_cursed_card", 30)
	c._close_card()
	g._start_mode("evolved")
	g.home.hide_home()
	paused = false
	await _wait(120)
	g._on_pause_pressed()
	await _shot("20_pause", 30)
	quit()
