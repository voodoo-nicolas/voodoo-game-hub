extends SceneTree
## Ball Climb screenshots: godot --path . --resolution 540x1170 --script res://tools/shot_ball_climb.gd -- <out_dir>
## Landing, Reloaded (levels 1, 14, 37, part way up), balls with trails, Skull Mode, Classic, Shop.
func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _snap(out: String, name: String) -> void:
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))

## Put the ball on the path ledge closest to `frac` of the way up.
func _hop(g, frac: float) -> void:
	var c = g.climb
	var want: float = c.goal_y * frac
	var best := 0
	for i in c.ledges.size():
		var l: Dictionary = c.ledges[i]
		if int(l.kind) in [0, 3, 6] and absf(float(l.y) - want) < absf(float(c.ledges[best].y) - want):
			best = i
	var l: Dictionary = c.ledges[best]
	c.s = float(l.s)
	c.y = float(l.y) + c.BALL_R
	c.vy = 0.0
	c.ground = best
	c.safe = best
	c.best_y = float(l.y)

func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	await _wait(3)
	change_scene_to_file("res://scenes/games/bouncy_ball/bouncy_ball.tscn")
	await _wait(30)
	var g = current_scene
	_snap(out, "landing")
	for lv in [1, 14, 37]:
		g.mode = "reloaded"
		g.play_level = lv
		g._new_game()
		g.home.visible = false
		paused = false
		await _wait(20)
		_hop(g, 0.45)
		await _wait(40)
		_snap(out, "reloaded_%d" % lv)
	# A few balls with trails, rolling along a ledge.
	for pick in [[4, 5], [7, 3], [12, 7], [13, 8], [14, 2]]:
		g.progress["ball"] = pick[0]
		g.progress["trail"] = pick[1]
		g._apply_ball()
		g.mode = "reloaded"
		g.play_level = 3
		g._new_game()
		g.home.visible = false
		await _wait(5)
		g.climb.input = 1.0
		for i in 25:
			g.climb.input = 1.0
			await _wait(1)
		_snap(out, "ball_%d" % pick[0])
	g.progress["ball"] = 0
	g.progress["trail"] = 0
	g._apply_ball()
	g._set_skin("voodoo")
	await _wait(30)
	_snap(out, "skull")
	g._set_skin("classic")
	g._start(1)
	g.home.visible = false
	await _wait(120)
	_snap(out, "classic")
	g.started = false
	g.progress["wallet"] = 500
	g.home.visible = true
	g._open_shop()
	await _wait(10)
	_snap(out, "shop")
	quit()
