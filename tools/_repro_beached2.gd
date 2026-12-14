extends SceneTree
var out := ""
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _avg(label: String) -> void:
	await _wait(3)
	var t0 := Time.get_ticks_msec()
	await _wait(6)
	print("REPRO ", label, ": ", (Time.get_ticks_msec() - t0) / 6, " ms / frame")
func _btn(n: Node, text: String) -> Button:
	for b in n.find_children("*", "Button", true, false):
		if text in b.text:
			return b
	return null
func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	var sp := "user://beached2_save.json"
	var bak := FileAccess.get_file_as_bytes(sp) if FileAccess.file_exists(sp) else PackedByteArray()
	set_meta("intro_left_beached2", Time.get_ticks_msec())
	print("REPRO change scene: ", change_scene_to_file("res://scenes/games/beached2/beached2.tscn"))
	await _wait(30)
	var game = current_scene
	print("REPRO scene: ", game)
	for n in game.get_children():      # the intro film would cover the screenshots and take the mouse
		if n is CanvasLayer and n.layer == 99:
			n.queue_free()
	game.auto_pause = false
	await _avg("landing")
	game.home.start_mode(game.home.cfg["modes"][0])
	await _wait(20)
	var picker = game.get_node_or_null("LookPicker")
	print("REPRO picker: ", picker)
	await _avg("look picker")
	var bs = picker.find_children("*", "Button", true, false)
	print("REPRO look buttons: ", bs.size())
	bs[4].pressed.emit()
	await _wait(20)
	var np = game.get_node_or_null("NamePicker")
	print("REPRO name picker: ", np)
	await _avg("name picker")
	var t0 := Time.get_ticks_msec()
	_btn(np, "OK").pressed.emit()
	await _wait(3)
	print("REPRO cover: ", game._load_cover, " world yet: ", game.world)
	root.get_texture().get_image().save_png(out + "/cover.png")
	while game.world == null:
		await process_frame
	print("REPRO island after ms: ", Time.get_ticks_msec() - t0)
	var w = game.world
	for k in 4:
		await _avg("playing, quality " + str(w.quality))
	print("REPRO cover gone: ", game._load_cover == null)
	game.engine.tut = -1
	var c = w.castaway
	var p0: Vector2 = c.position
	# walk "up" on the stick with the camera turned a quarter: she must go east or west, not north
	w.turn_camera(PI / 2.0, 0.0)
	Input.action_press("pad_move_up", 1.0)
	await _wait(12)
	Input.action_release("pad_move_up")
	print("REPRO quarter turn, stick up moved: ", (c.position - p0).round())
	await _wait(8)
	root.get_texture().get_image().save_png(out + "/cam_quarter.png")
	w.turn_camera(PI / 2.0, 0.25, 3.0)
	await _wait(10)
	root.get_texture().get_image().save_png(out + "/cam_behind.png")
	# the jungle behind the old limit
	c.position = Vector2(200, -19.0 * 60.0)
	print("REPRO jungle spot walkable: ", w.walkable(c.position), " far sea: ", w.walkable(Vector2(0, -40.0 * 60.0)))
	w.turn_camera(-PI, -0.2, -3.0)
	await _wait(14)
	root.get_texture().get_image().save_png(out + "/jungle.png")
	# a mouse drag turns, a still press taps
	var y0: float = w.cam_yaw
	for e in [[true, Vector2(640, 300)], [false, Vector2(760, 300)]]:
		if e[0]:
			var mb := InputEventMouseButton.new(); mb.button_index = MOUSE_BUTTON_LEFT; mb.pressed = true; mb.position = e[1]
			Input.parse_input_event(mb)
			await _wait(2)
			for s in 6:
				var mm := InputEventMouseMotion.new(); mm.position = Vector2(640 + 20 * (s + 1), 300); mm.relative = Vector2(20, 0); mm.button_mask = MOUSE_BUTTON_MASK_LEFT
				Input.parse_input_event(mm)
				await _wait(1)
			print("REPRO mid drag: ", game._drags, " pad: ", game.pad._pointers, " paused: ", paused, " home vis: ", game.home.visible if game.home else null)
		else:
			var mb2 := InputEventMouseButton.new(); mb2.button_index = MOUSE_BUTTON_LEFT; mb2.pressed = false; mb2.position = e[1]
			Input.parse_input_event(mb2)
			await _wait(2)
	var y1: float = w.cam_yaw
	var mbd := InputEventMouseButton.new(); mbd.button_index = MOUSE_BUTTON_LEFT; mbd.pressed = true; mbd.position = Vector2(640, 300)
	game._unhandled_input(mbd)
	for s in 6:
		var mm2 := InputEventMouseMotion.new(); mm2.position = Vector2(640 + 20 * (s + 1), 300)
		game._unhandled_input(mm2)
	mbd = InputEventMouseButton.new(); mbd.button_index = MOUSE_BUTTON_LEFT; mbd.pressed = false; mbd.position = Vector2(760, 300)
	game._unhandled_input(mbd)
	print("REPRO direct drag turned by: ", snappedf(w.cam_yaw - y1, 0.01), " drags left: ", game._drags)
	print("REPRO drag turned by: ", snappedf(w.cam_yaw - y0, 0.01), " walking after drag: ", c.walking)
	if bak.size() > 0:
		var f := FileAccess.open(sp, FileAccess.WRITE)
		f.store_buffer(bak)
		f.close()
	print("REPRO done")
	quit()
