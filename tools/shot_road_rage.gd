extends SceneTree

## Pictures of Road Rage races, many in one start (the computer drives; no sound, no taps):
##   godot --path . --audio-driver Dummy --script res://tools/shot_road_rage.gd -- <out_dir> <track>:<seconds>[:<what>] ...
## <what>: shield / shield_end / rage / rage_end / boost_end / drift / skull / two (split screen) / finish, set on the player's kart just before the picture.
## bench:<track> instead of a picture = the average and the slowest frame over 6 seconds of racing (no frame limit).
## Run it with APPDATA on an empty folder: a race writes prefs and stats. RR_QUALITY=0..2 as in the game.

func _initialize() -> void:
	_run(OS.get_cmdline_user_args())

func _run(args: PackedStringArray) -> void:
	if FileAccess.file_exists("user://auth_session.json"):
		print("STEP FAILED: this is a signed-in user folder; point APPDATA at an empty one")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(args[0])
	for i in 4:
		await process_frame
	change_scene_to_file("res://scenes/games/road_rage/road_rage.tscn")
	var game = null
	var until := Time.get_ticks_msec() + 30000
	while Time.get_ticks_msec() < until:
		await process_frame
		if current_scene != null and current_scene.has_method("review_track"):
			game = current_scene
			if game.is_node_ready() and game.home != null:
				break
		elif current_scene != null and Engine.get_process_frames() > 30:
			change_scene_to_file("res://scenes/games/road_rage/road_rage.tscn")
	game.home.hide_home()
	for i in range(1, args.size()):
		var p := args[i].split(":")
		if p[0] == "bench":
			await _bench(game, int(p[1]))
			continue
		var what := p[2] if p.size() > 2 else ""
		game.review_track(int(p[0]), float(p[1]))
		for f in 12:
			await process_frame
		var k = game.engine.kart(0)
		match what:
			"shield":
				k.shield_t = 8.0
			"shield_end":
				k.shield_t = 0.9
			"rage":
				k.rage_t = 4.0
			"rage_end":
				k.rage_t = 0.7
			"shield2":
				k.shield_t = 2.0
			"shield1":
				k.shield_t = 1.2
			"shield0":
				k.shield_t = 0.45
			"boost_end":
				k.boost_t = 0.2
			"skull":
				game.world.set_skin("voodoo")
				game._set_skin("voodoo")
			"two":
				game.review_versus()
				for f in 60:
					await process_frame
			"finish":
				k.human = true
				game.review_finish()
				for f in 25:
					await process_frame
		if what == "drift":
			for f in 600:   # until the kart is well into a drift
				if k.drift != 0 and k.charge > 1.2:
					break
				await process_frame
		else:
			for f in 2:
				await process_frame
		await RenderingServer.frame_post_draw
		var name := "t%02d_%s%s.png" % [int(p[0]), p[1], ("_" + what) if what != "" else ""]
		root.get_texture().get_image().save_png(args[0].path_join(name))
		if what == "skull":
			game._set_skin("classic")
		print("SHOT ", name, "  fps ", Engine.get_frames_per_second(), "  draw calls ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), "  tris ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	quit(0)

func _bench(game, track: int) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	game.review_track(track, 6.0)
	for f in 20:
		await process_frame
	var t0 := Time.get_ticks_usec()
	var last := t0
	var worst := 0
	var frames := 0
	while last - t0 < 6000000:
		await process_frame
		var now := Time.get_ticks_usec()
		worst = maxi(worst, now - last)
		last = now
		frames += 1
	print("SHOT bench track %d: %.1f ms average (%.0f fps), slowest %.0f ms, %d draw calls, %d tris" % [track, (last - t0) / 1000.0 / frames, frames * 1e6 / (last - t0), worst / 1000.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
