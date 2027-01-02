extends SceneTree

## Turned (3D): photographs of the bathroom mirror as a player meets it: in passing (over her shoulder and through her eyes, from
## several places and sides), then the whole close-up, picture by picture.
##   ... --script res://tools/turned2_glass.gd -- <out dir> <level 0-3> [close = only the close-up]      Needs a window and an EMPTY user folder (APPDATA).
## (owner 2027-01-01: "OMG WHATS THAT IN THE MIRROR?!")

const Prefs = preload("res://scripts/games/turned2/turned2_prefs.gd")
var _out := ""

func _initialize() -> void:
	_run()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(_out.path_join(name + ".jpg"), 0.92)
	print("SHOT ", name)

func _run() -> void:
	if FileAccess.file_exists("user://auth_session.json"):
		print("REFUSED: this is a real user folder. Run with APPDATA set to an empty folder (as hub.py boxes does).")
		quit(2)
		return
	var a := OS.get_cmdline_user_args()
	_out = a[0]
	DirAccess.make_dir_recursive_absolute(_out)
	Prefs.test_level = int(a[1])
	await process_frame
	var game: Control = load("res://scenes/games/turned2/turned2.tscn").instantiate()
	root.add_child(game)
	await _frames(10)
	game.home.play_now(game._new_game)
	while game.world == null:
		await process_frame
	var w = game.world
	w.jump_to("bedroom")
	var t := 0
	while not (w.mode == "play" and w.area.id == "house") and t < 2500:
		t += 1
		await process_frame
	await _frames(40)
	var m: Vector3 = w.area.mirror.at
	for eyes in [] if a.size() > 2 and a[2] == "close" else [true, false]:
		w.rig.eyes = eyes
		# x beside the glass, z before it, which way she faces
		for q in [[0.0, 0.78, PI], [0.0, 1.6, PI], [0.45, 1.2, PI + 0.35], [-0.5, 1.9, PI - 0.25], [0.3, 3.0, PI + 0.1], [-0.9, 3.6, PI - 0.25]]:
			w.player.put(Vector3(m.x + q[0], w.area.ground(Vector3(m.x + q[0], 0, m.z + q[1])), m.z + q[1]), q[2])
			w.rig.snap(q[2])
			await _frames(1)
			await _shot("%s_%d_first" % ["eyes" if eyes else "over", int(q[1] * 100)])
			await _frames(45)
			await _shot("%s_%d" % ["eyes" if eyes else "over", int(q[1] * 100)])
	for eyes in [true, false]:
		w.rig.eyes = eyes
		w.engine.flags.erase("mirror")
		w._open_mirror()
		var t0 := Time.get_ticks_msec()
		for at in [0.3, 1.2, 2.2, 2.6, 3.4, 5.0, 7.0]:
			while (Time.get_ticks_msec() - t0) / 1000.0 < at:
				await process_frame
			await _shot("close_%s_%03d" % ["eyes" if eyes else "over", int(at * 100)])
		w._cu = "out"
		w._cu_t = 0.0
		t0 = Time.get_ticks_msec()
		while w.mode == "closeup" and Time.get_ticks_msec() - t0 < 5000:
			await process_frame
		await _frames(20)
	w.discard = true
	quit()
