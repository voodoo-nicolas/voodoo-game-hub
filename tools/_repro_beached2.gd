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
	print("REPRO ok pressed, ms: ", Time.get_ticks_msec() - t0, " world: ", game.world, " started: ", game.started)
	var w = game.world
	for k in 14:
		await _avg("playing, quality " + str(w.quality))
	game.engine.hemisphere = "south"
	await _wait(5)
	root.get_texture().get_image().save_png(out + "/repro.png")
	if bak.size() > 0:
		var f := FileAccess.open(sp, FileAccess.WRITE)
		f.store_buffer(bak)
		f.close()
	print("REPRO done")
	quit()
