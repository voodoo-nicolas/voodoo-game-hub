extends SceneTree

## Air Hockey look check (with a window: headless can't render 3D):
##   godot --path . --resolution 405x880 --script res://tools/shot_air_hockey.gd -- <out_dir>
## Shoots the Landing, the VS CPU slide, play in first person (Classic + Skull), two players
## (top-down), a goal and the end card. Also checks a touch lands where the mallet goes.

var out := ""

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "user://shots"
	DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file("res://scenes/games/air_hockey/air_hockey.tscn")
	_run.call_deferred()

func _wait(secs: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(secs * 1000.0):
		await process_frame

func _find(n: Node, nm: String) -> Node:
	if n.name == nm:
		return n
	for c in n.get_children():
		var k := _find(c, nm)
		if k:
			return k
	return null

func _shot(name_: String) -> void:
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(out.path_join(name_ + ".png"))

func _run() -> void:
	var game := current_scene
	while game == null:
		await process_frame
		game = current_scene
	# the 3D arcade comes in piece by piece after the hub's intro video (Opener)
	var t0_ := Time.get_ticks_msec()
	while game.opener != null and Time.get_ticks_msec() - t0_ < 25000:
		await process_frame
	await _wait(1.0)
	var kit := _find(game, "HomeKit")
	var fails := 0
	if game.opener != null or not game.world.built:
		fails += 1
		print("FAIL the 3D arcade never came in")
	await _shot("00_landing")
	kit.go_screen("cpu")
	await _wait(1.2)
	await _shot("01_cpu")
	game._set_skin("classic")
	kit.start_mode(kit.cfg.modes[1])
	await _wait(1.5)
	# a touch at the bottom middle of the screen must send your mallet there
	var s: Vector2 = game.size
	var tgt: Vector2 = game.world.screen_to_table(Vector2(s.x * 0.5, s.y * 0.85))
	print("touch at 50%%/85%% -> table %s" % tgt)
	print("far rail on screen: %s" % game.world.cam.unproject_position(Vector3(0, 0.05, -1.01)))
	if tgt.y < 95.0 or tgt.y > 260.0 or absf(tgt.x - 50.0) > 2.0:
		fails += 1
		print("FAIL a touch low in the middle should land in your half")
	game.engine.puck_v = Vector2(40, -220)
	game.engine.pause_t = 0.0
	await _wait(0.35)
	await _shot("02_play")
	# save + resume: leave mid-match at 3 : 2, come back to the same score and level
	game.engine.score = [3, 2]
	game._save_game()
	print("resume text: %s" % game._resume_text())
	game.engine.reset()
	game.cpu_level = 0
	game._load_saved_game()
	if game.engine.score != [3, 2] or game.cpu_level != 1:
		fails += 1
		print("FAIL resume gave %s at level %d" % [game.engine.score, game.cpu_level])
	game.engine.puck = Vector2(50, 6)
	game.engine.puck_v = Vector2(0, -200)
	await _wait(0.3)
	await _shot("03_goal")
	game._set_skin("voodoo")
	game.engine.puck = Vector2(30, 120)
	game.engine.puck_v = Vector2(160, -120)
	game.engine.pause_t = 0.0
	await _wait(0.4)
	await _shot("04_skull")
	game._set_skin("classic")
	kit.start_mode(kit.cfg.modes[3])
	await _wait(1.2)
	game.engine.puck_v = Vector2(-90, 150)
	game.engine.pause_t = 0.0
	await _wait(0.3)
	await _shot("05_two_players")
	# two fingers at once: one near the bottom, one near the top; each moves its own mallet
	var fy := [s.y * 0.85, s.y * 0.3]
	for i in 2:
		var e := InputEventScreenTouch.new()
		e.index = i
		e.pressed = true
		e.position = Vector2(s.x * (0.3 + 0.4 * i), fy[i])
		game._on_field_input(e)
	var t0: Vector2 = game.engine.targets[0]
	var t1: Vector2 = game.engine.targets[1]
	print("two fingers -> bottom target %s, top target %s" % [t0, t1])
	if t0.y <= 95.0 or t1.y >= 95.0 or t0.x >= 50.0 or t1.x <= 50.0:
		fails += 1
		print("FAIL two-player touches did not reach both mallets")
	for i in 2:
		var e := InputEventScreenTouch.new()
		e.index = i
		e.pressed = false
		game._on_field_input(e)
	game.engine.score = [6, 3]
	game.engine.puck = Vector2(50, 6)
	game.engine.puck_v = Vector2(0, -200)
	game.engine.pause_t = 0.0
	await _wait(1.6)
	await _shot("06_end")
	if not game.end_card.visible:
		fails += 1
		print("FAIL no end card after the 7th goal")
	kit.start_mode(kit.cfg.modes[2])
	await _wait(0.8)
	kit.pause()
	await _wait(0.6)
	await _shot("07_pause")
	print("shots in %s, %d fails" % [out, fails])
	quit(1 if fails else 0)
