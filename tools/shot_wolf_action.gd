extends SceneTree

## Stonewater in action: starts a campaign mission and saves frames while the hero runs about.
##   godot --path . --resolution 1280x720 --script res://tools/shot_wolf_action.gd -- <out_dir> <mission id>[@view[@zoom[@herd|horse|water|fall|fox|scent|nose|wheel|win|lose]]] ...
## Needs a window (no --headless). Removes the hunt save afterwards.

var game: Control

func _initialize() -> void:
	_run()

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "user://wolf_shots"
	var ids: Array = args.slice(1) if args.size() > 1 else ["c01", "c03"]
	DirAccess.make_dir_recursive_absolute(out_dir)
	var had_save := FileAccess.file_exists("user://wolf_pack_save.json")
	await _wait(3)
	change_scene_to_file("res://scenes/games/wolf_pack/wolf_pack.tscn")
	await _wait(25)
	game = current_scene
	# Optional view levels: ids like "c01@1@3" = mission, view index, zoom index (see VIEWS / ZOOMS in the game).
	for id_arg in ids:
		var parts: PackedStringArray = str(id_arg).split("@")
		var id: String = parts[0]
		if parts.size() > 1:
			game.view_i = int(parts[1])
			game.zoom_i = int(parts[2]) if parts.size() > 2 else 2
		var m: Dictionary = game.Data.mission(id)
		game.home.play_now(game._start_setup.bind({"kind": "campaign", "mission": id, "rank": int(m.rank)}))
		await _wait(20)
		# "c02@0@2@herd" starts beside the first herd; "@water" at the first lake; "@fall" at the first waterfall.
		var stare := Vector2.ZERO   # "@herd" / "@fox": stand still and look at it
		if parts.size() > 3:
			var at: Vector2 = game.engine.hero.p
			if parts[3] == "herd" and game.engine.herd.size() > 0:
				at = game.engine.herd[0].p + Vector2(420, 260)
			elif parts[3] == "water" and game.engine.terrain.lakes.size() > 0:
				at = game.engine.terrain.dry_spot(game.engine.terrain.lakes[0].c + Vector2(game.engine.terrain.lakes[0].r.x * 1.25, 0))
			elif parts[3] == "fall" and game.engine.terrain.falls.size() > 0:
				at = game.engine.terrain.dry_spot(game.engine.terrain.falls[0] + Vector2(500, 300))
			elif parts[3] == "fox" and game.world != null and game.world.foxes.size() > 0:
				at = game.world.foxes[0].p + Vector2(640, 300)
				stare = game.world.foxes[0].p
			if parts[3] == "herd" and game.engine.herd.size() > 0:
				stare = game.engine.herd[0].p
			if parts[3] == "horse":
				for hh in game.engine.herd:
					if str(hh.sp) == "horse":
						at = hh.p + Vector2(380, 240)
						stare = hh.p
						break
			game.engine.hero.p = at
			if stare != Vector2.ZERO and game.world != null:
				game.engine.hero.face = (stare - at).normalized()
				game.world.cam_yaw = atan2(game.engine.hero.face.x, game.engine.hero.face.y)
			if game.world != null:
				game.world.snap()
		for q in 4:
			for i in 50:
				# Run toward the current order marker (or prey), a cheap autopilot.
				var mk = game.engine.order_marker()
				var dirv := Vector2.RIGHT.rotated(q * 1.3 + game.engine.time * 0.2)
				if mk != null:
					dirv = (mk - game.engine.hero.p).normalized()
				# "@scent": run along the scent path; "@nose": the same with Sense held on.
				if parts.size() > 3 and (parts[3] == "scent" or parts[3] == "nose"):
					if parts[3] == "nose":
						game.engine.sense_t = 2.0
					game.engine.scent_t = 10.0
					var sp: PackedVector2Array = game.engine.scent.pts
					if sp.size() > 1:
						dirv = (sp[1] - game.engine.hero.p).normalized()
						game.engine.hero.face = dirv
				Input.action_release("ui_accept")
				game.engine.hero.v = dirv * 300.0 if stare == Vector2.ZERO else Vector2.ZERO
				await process_frame
			# "@wheel": the command wheel open; "@win" / "@lose": the result card (last frame).
			if parts.size() > 3 and parts[3] == "wheel":
				game.wheel_open = true
				game.wheel_idle = 0.0
				await _wait(3)
			if parts.size() > 3 and (parts[3] == "win" or parts[3] == "lose") and q == 3:
				game.engine._finish(parts[3] if parts[3] == "win" else "loss", "" if parts[3] == "win" else "den", [])
				game.over_t = 5.0
				await _wait(8)
			game.get_viewport().get_texture().get_image().save_png(out_dir.path_join("%s_v%d_%d.png" % [id, game.view_i, q]))
			print("SHOT ", id, " ", q, " pos=", game.engine.hero.p, " order=", game.engine.order_i, " fps=", Engine.get_frames_per_second())
	game.started = false
	if not had_save:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://wolf_pack_save.json"))
	quit()
