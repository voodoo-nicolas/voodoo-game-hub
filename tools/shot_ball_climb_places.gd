extends SceneTree
## Ball Climb: one picture per place (or the levels given), part way up. Prints build time and draw calls.
##   python tools/solo_run.py "" res://tools/shot_ball_climb_places.gd <out_dir> [level,level:frac,...] [skull] --size 540x1170
func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	var list: Array = []
	if a.size() > 1 and a[1] != "all":
		list = Array(a[1].split(","))
	else:
		for i in 20:
			list.append(str(i * 5 + 2))
	await _wait(3)
	change_scene_to_file("res://scenes/games/bouncy_ball/bouncy_ball.tscn")
	await _wait(20)
	var g = current_scene
	g.world.auto_quality = a.has("auto")
	if a.size() > 2 and a[2] == "skull":
		g._set_skin("voodoo")
	for q in list:
		var lv := int(q.get_slice(":", 0))
		var frac := float(q.get_slice(":", 1)) if ":" in q else 0.4
		g.mode = "reloaded"
		g.play_level = lv
		g._new_game()
		g.home.visible = false
		paused = false
		await _wait(4)
		var c = g.climb
		var want: float = c.goal_y * frac
		var best := 0
		for i in c.ledges.size():
			var l: Dictionary = c.ledges[i]
			if l.path and int(l.kind) in [0, 3, 5, 6, 8, 9] and l.w < c.path.length and absf(float(l.y) - want) < absf(float(c.ledges[best].y) - want):
				best = i
		if frac > 0.0:
			var l: Dictionary = c.ledges[best]
			c.s = float(l.s)
			c.y = float(l.y) + c.BALL_R
			c.vy = 0.0
			c.ground = best
			c.safe = best
			c.best_y = float(l.y)
		c.hurt_t = 0.0
		g.world._sync(0.0, true)
		await _wait(22)
		var t0 := Time.get_ticks_usec()
		await _wait(10)
		print("L%d %s build %d ms, frame %.1f ms, draws %d, tris %d" % [lv, c.place.name, g.world.build_ms, (Time.get_ticks_usec() - t0) / 10000.0,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		root.get_texture().get_image().save_png(out.path_join("place_%03d_%d.png" % [lv, int(frac * 100)]))
	quit()
