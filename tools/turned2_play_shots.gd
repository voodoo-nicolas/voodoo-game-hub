extends SceneTree

## Turned (3D): photographs of the real game as a player sees it (her, the people, the screen shader, the small picture blown up).
##   ... --script res://tools/turned2_play_shots.gd -- <out dir> <level 0-3> <picture scale, 0 = the level's own> [chapter[:turns] ...]
## turns: that many pictures, the camera a quarter further each time.  After it, if wanted, "@place/spawn or x,z,yaw/hour[/map]": there, at that hour, with the map open.   Needs a window and an EMPTY user folder (APPDATA).

const Prefs = preload("res://scripts/games/turned2/turned2_prefs.gd")

func _initialize() -> void:
	_run()

func _run() -> void:
	if FileAccess.file_exists("user://auth_session.json"):
		print("REFUSED: this is a real user folder. Run with APPDATA set to an empty folder (as hub.py boxes does).")
		quit(2)
		return
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(a[0])
	Prefs.test_level = int(a[1])
	await process_frame
	var game: Control = load("res://scenes/games/turned2/turned2.tscn").instantiate()
	root.add_child(game)
	for i in 10:
		await process_frame
	game.home.play_now(game._new_game)
	while game.world == null:
		await process_frame
	for spec in a.slice(3):
		var c: String = str(spec).get_slice("@", 0)
		var id := str(c).get_slice(":", 0)
		game.world.jump_to(id)
		var t := 0
		while not (game.world.mode in ["play", "dialogue"] and game.world.area.id == game.world.CHAPTERS[id][0]) and t < 1500:
			t += 1
			await process_frame
		if "@" in str(spec):
			var to := str(spec).get_slice("@", 1).split("/")
			game.world.clock.hour = float(to[2])
			game.world._go_area(to[0], to[1], false)
			t = 0
			while game.world.mode == "transition" and t < 1500:
				t += 1
				await process_frame
			if to[1].contains(","):                            # (not a door but a point: x,z,yaw in degrees)
				var q := to[1].split_floats(",")
				game.world.player.put(Vector3(q[0], game.world.area.ground(Vector3(q[0], 0, q[1])), q[1]), deg_to_rad(q[2]))
				game.world.rig.snap(deg_to_rad(q[2]))
				game.world.act2.city.folk.arrive()
			for i in 90:                                       # (the people come one by one)
				await process_frame
			if to.size() > 3:
				game.world.hud.set_revealed("menu", true)
				game.world.hud.toggle_map()
		if float(a[2]) > 0.0:
			game._view.scaling_3d_scale = float(a[2])
			game._lens_step()
		for n in maxi(1, str(c).get_slice(":", 1).to_int() if ":" in str(c) else 1):
			for i in 22:
				await process_frame
			root.get_texture().get_image().save_jpg(a[0].path_join("%s_%d%s.jpg" % [id, n, str(spec).get_slice("@", 1).replace("/", "_") if "@" in str(spec) else ""]), 0.92)
			print("SHOT ", id, " ", n)
			game.world.rig.yaw += PI * 0.5
		if str(spec).ends_with("/map"):
			game.world.hud.toggle_map()                         # (while it is open the game stands still)
	game.world.discard = true
	quit()
