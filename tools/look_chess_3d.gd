extends SceneTree
## Pictures of Chess 3D's board and fights, without the game around them (tools/look_chess_3d.py runs it).
##   -- <out> <shots: start,fen:<fen>@<uci>@<t1/t2/...>[@yaw]...>
const World = preload("res://scripts/games/chess_3d/chess_3d_world.gd")
const E = preload("res://scripts/games/chess_3d/chess_3d_engine.gd")
var world: Node3D
var out := ""

func _initialize() -> void:
	_run()

func _shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out.path_join(name + ".jpg"), 0.9)
	print("LOOK ", name, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	RenderingServer.set_default_clear_color(Color("171428"))
	var t0 := Time.get_ticks_msec()
	world = World.new()
	root.add_child(world)
	world.vp = null
	world.area = Rect2(0.02, 0.12, 0.96, 0.76)
	var n := 0
	for job in a[1].split(","):
		var p: PackedStringArray = job.split("@")
		var e := E.new()
		e.reset()
		if p[0].begins_with("fen:"):
			e.load_fen(p[0].substr(4).replace("_", " "))
		world.show_board(e.board)
		world.home_view()
		world.set_signs(n == 0 and job.ends_with("signs"))
		world.set_process(false)
		if n == 0:
			print("LOOK built in ", Time.get_ticks_msec() - t0, " ms")
		n += 1
		if p.size() > 3:
			world.set_view(float(p[3]), 0.45, 2.2)
		if p.size() > 1 and p[1] != "":
			var m := E.parse_uci(p[1])
			var r: Dictionary = e.move(m.from, m.to, m.promo if m.promo > 0 else 5)
			if not r.valid:
				print("REFUSED ", p[1])
				continue
			var rec: Dictionary = e.move_history[-1].duplicate()
			rec["check"] = e.find_king(e.current_player) if e.is_in_check(e.current_player) else Vector2i(-1, -1)
			rec["over"] = e.winner if e.game_over else 0
			world.play_move(rec)
			var t := 0.0
			for want in p[2].split("/"):
				while t < float(want):
					world._process(1.0 / 30.0)
					t += 1.0 / 30.0
				await _shot("%d_%s" % [n, want])
			world.finish()
		else:
			world.set_marks({Vector2i(6, 4): 1, Vector2i(5, 4): 2, Vector2i(4, 4): 2, Vector2i(1, 3): 3, Vector2i(0, 4): 5, Vector2i(4, 0): 4, Vector2i(4, 1): 6})
			for i in 8:
				world._process(0.05)
			await _shot("%d_still" % n)
			world.set_marks({})
	quit()
