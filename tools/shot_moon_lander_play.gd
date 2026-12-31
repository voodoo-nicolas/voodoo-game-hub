extends SceneTree

## Pictures of Moon Lander RELOADED as it is played: the whole game scene with its readouts, on chosen missions.
##   godot --path . --resolution 405x720 --audio-driver Dummy --script res://tools/shot_moon_lander_play.gd -- out_dir name [es] mission:height[:lake] ...
## height = metres over the ground; `lake` = down into the lava / acid; `goal` = over the goal. (hidden desktop, APPDATA on an empty folder)

func _initialize() -> void:
	_run()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	await process_frame
	change_scene_to_file("res://scenes/games/moon_lander/moon_lander.tscn")
	for i in 20:
		await process_frame
	var g = current_scene
	if a.has("es"):                  # (the settings set the language while the scene opens)
		TranslationServer.set_locale("es")
	for s in a:
		var q := s.split(":")
		if q.size() < 2 or not q[0].is_valid_int():
			continue
		g.review_fly("campaign", q[0])
		var r = g.rl
		for i in 6:
			await process_frame
		var e = r.e
		var x: float = e.pos.x
		if q.has("lake"):
			for i in 170:
				if e.wet(i * 12.0 - 30.0) and e.wet(i * 12.0) and e.wet(i * 12.0 + 30.0):
					x = i * 12.0
					break
		elif q.has("goal"):
			x = e.goal().pos.x - 70.0
		while not r.world.land._todo.is_empty():
			await process_frame
		r.hud.big_t = 0.0
		e.clock = 2.0
		var y: float = e.ground_at(x) - e.LANDER_H - float(q[1]) * 10.0
		e.pos = Vector2(x, y)
		e.vel = Vector2(24, 20)
		r.world._place_camera(1.0, true)
		var t0 := Time.get_ticks_msec()
		var n := 0
		while Time.get_ticks_msec() - t0 < 2500:
			if not q.has("lake"):
				e.pos = Vector2(x, y)      # held there for the picture
				e.vel = Vector2(24, 20)
			await process_frame
			n += 1
		root.get_texture().get_image().save_png("%s/%s_%s_%s%s.png" % [a[0], a[1], q[0], q[1], "_lake" if q.has("lake") else ""])
		print("mission %s at %s m: %.1f pictures a second, hull %.0f" % [q[0], q[1], n / 2.5, e.hull])
		r.leave()
	quit()
