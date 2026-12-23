extends SceneTree

## Mini Golf 3D play-screen check (with a window: headless can't render):
##   godot --path . --resolution 405x720 --script res://tools/shot_mini_golf_3d.gd -- <out_dir>
## Starts a round, shoots the play HUD, then presses the power bar and HIT with real
## input events (a mouse click, as a phone's emulated tap) and checks the ball was putted.
## Add `tour` after <out_dir> to also shoot every hole from the tee and from the side, the
## moonlight look, and a hole's result (score card + Next). Nothing is saved by the tour.

var out := ""

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "user://shots"
	DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file("res://scenes/games/mini_golf_3d/mini_golf_3d.tscn")
	_run.call_deferred()

func _wait(secs: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(secs * 1000.0):
		await process_frame

func _find(n: Node, cls: String) -> Node:
	if n.name == cls:
		return n
	for c in n.get_children():
		var k := _find(c, cls)
		if k:
			return k
	return null

func _shot(name_: String) -> void:
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(out.path_join(name_ + ".png"))

## A tap as a phone sends it: mouse down + up at a screen point (window pixels).
func _tap(c: Control, frac := Vector2(0.5, 0.5)) -> void:
	var r := c.get_global_rect()
	var p := r.position + r.size * frac
	var screen := root.get_final_transform() * p
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = screen
		e.global_position = screen
		Input.parse_input_event(e)
		await process_frame
		await process_frame

func _run() -> void:
	await _wait(2.0)
	var game := current_scene
	await _shot("00_landing")
	var kit := _find(game, "HomeKit")
	if kit == null or not game.has_method("_new_game"):
		print("FAIL the game did not load")
		quit(1)
		return
	kit.play_now(game._new_game)
	await _wait(1.5)
	await _shot("01_play")
	var fails := 0
	var bar: Control = game.get("power_bar") if game.get("power_bar") != null else game.get("power_slider")
	var before: float = game.world.power
	await _tap(bar, Vector2(0.9, 0.5))
	print("power after tap at 90%%: %.2f (was %.2f)" % [game.world.power, before])
	if absf(game.world.power - before) < 0.1:
		fails += 1
		print("FAIL power bar did not react to a tap")
	await _wait(0.3)
	await _shot("02_power")
	await _tap(game.hit_btn)
	await _wait(0.4)
	print("strokes after HIT: %d" % game.world.strokes)
	if game.world.strokes != 1:
		fails += 1
		print("FAIL HIT did not putt")
	await _shot("03_rolling")
	await _wait(4.0)
	await _shot("04_rest")
	if "tour" in OS.get_cmdline_user_args():
		await _tour(game)
	print("RESULT %s" % ("ok" if fails == 0 else "FAIL %d" % fails))
	quit(fails)

## Every hole from the tee and from the side, then the night look and a hole's result.
func _tour(game: Node) -> void:
	var c := 1 if "c2" in OS.get_cmdline_user_args() else 0   # `c2` after tour: course 2's holes
	var n: int = game.Engine3.hole_count(c)
	for i in n:
		game.world.load_hole(i, c)
		await _wait(0.8)
		await _shot("hole_%d_tee" % (i + 1))
		game.world.cam_pitch = 0.22
		game.world.aim_yaw = PI + (1.1 if i % 2 == 0 else -1.1)
		game.world._snap_camera()
		await _wait(0.5)
		await _shot("hole_%d_side" % (i + 1))
		game.world.cam_pitch = 0.51
	game._set_skin("voodoo")
	game.world.load_hole(1, c)
	await _wait(0.8)
	await _shot("night_tee")
	game._set_skin("classic")
	game.world.load_hole(0)
	game.engine.reset()
	await _wait(0.5)
	game.info = null   # the made-up putt below must not count in the real stats
	game.world.strokes = 1
	game.world._sink()
	await _wait(1.2)
	await _shot("result")
	game.started = false   # the pause menu saves: nothing to save, the player's own round stays
	game.home.pause()
	await _wait(0.6)
	await _shot("pause")
	game.home.resume_play()
