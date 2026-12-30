extends SceneTree

## The Hunt: does the picture stop when a bullet hits? Times every frame from just before a shot until the film is over.
##   python tools/solo_run.py "" res://tools/lag_sniper_hold.gd <folder> <regions, comma> [older build .pck] --size 1280x720 --timeout 75 --renderer forward_plus
## solo_run.py starts on an empty user folder, so nothing is kept from an earlier run: this is a player's first hunt.
## Per shot it prints the usual frame, the worst frames and in which part of the film they came. The first shot of a run is
## the one that counts; the later ones show what is left once everything has been drawn before.

var game

func _initialize() -> void:
	_run()

func _until(test: Callable, secs: float) -> bool:
	var t := Time.get_ticks_msec()
	while not test.call():
		if Time.get_ticks_msec() - t > secs * 1000.0:
			return false
		await process_frame
	return true

func _run() -> void:
	for i in 3:
		await process_frame
	var a := OS.get_cmdline_user_args()
	if a.size() > 2 and a[2].ends_with(".pck"):
		print("SHOT LAG laid over: ", ProjectSettings.load_resource_pack(a[2], true))
	if FileAccess.file_exists("user://auth_session.json"):
		print("SHOT LAG refused: this is a real player's folder")
		quit(1)
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	change_scene_to_file("res://scenes/games/sniper_hold/sniper_hold.tscn")
	for i in 12:
		await process_frame
	game = current_scene
	game.progress.mem_only = true
	var no := 0
	for r in a[1].split(","):
		var t0 := Time.get_ticks_msec()
		game.review_hunt(int(r))
		var slow: Array = []                   # which part of the loading takes long
		var at := Time.get_ticks_usec()
		while game.phase != "hunt" and Time.get_ticks_msec() - t0 < 60000:
			var was: String = "old" if a.size() > 2 else "voices %d" % game.Sound._todo.size() if not game.Sound._todo.is_empty() and game.world._jobs.is_empty() else ("warm %d" % game.world._warm if game.world._jobs.is_empty() else "build %d" % game.world._jobs.size())
			await process_frame
			slow.append([was, (Time.get_ticks_usec() - at) / 1000])
			at = Time.get_ticks_usec()
		var sums := {}
		for x in slow:
			var k: String = x[0].split(" ")[0]
			sums[k] = sums.get(k, 0) + x[1]
		slow.sort_custom(func(x, y): return x[1] > y[1])
		print("SHOT LAG loading, ms: %s; longest: %s" % [sums, slow.slice(0, 14)])
		if game.phase != "hunt":
			print("SHOT LAG region %s never loaded" % r)
			continue
		print("SHOT LAG region %s loaded in %d ms" % [r, Time.get_ticks_msec() - t0])
		for i in 25:
			await process_frame
		for turn in 2:
			no += 1
			await _one(no)
	quit()

func _one(no: int) -> void:
	game.review_near(true, 60.0)
	for i in 14:                       # the scope settles, the grass over there is laid
		await process_frame
	var rows: Array = []
	var calm: Array = []
	var t := Time.get_ticks_usec()
	for i in 12:
		await process_frame
		var n := Time.get_ticks_usec()
		calm.append((n - t) / 1000.0)
		t = n
	calm.sort()
	for tries in 6:
		game.review_near(true, 60.0)
		game.engine.set_hold(true)
		game.review_aim()
		t = Time.get_ticks_usec()
		game.engine.trace(game.engine.eye(), game.engine.aim())
		var t1 := Time.get_ticks_usec()
		if game.info:
			game.info.add("Shots fired", 0)
		var t2 := Time.get_ticks_usec()
		game.Sound.shot(game, int(game.engine.rifle.power))
		print("SHOT LAG pieces of a shot, ms: way of the bullet %.1f, statistics %.1f, sound %.1f" % [(t1 - t) / 1000.0, (t2 - t1) / 1000.0, (Time.get_ticks_usec() - t2) / 1000.0])
		t = Time.get_ticks_usec()
		game._shoot()
		rows.append(["the shot itself", (Time.get_ticks_usec() - t) / 1000.0])
		if game.phase == "film":
			break
		await process_frame
	if game.phase != "film":
		print("SHOT LAG shot %d missed" % no)
		return
	var last := "shot"
	var t_film := Time.get_ticks_msec()
	while game.phase == "film" and Time.get_ticks_msec() - t_film < 15000:
		await process_frame
		var n := Time.get_ticks_usec()
		var part := str(game.film_now.get("part", "after"))
		rows.append([("first " if part != last else "") + part + (" at %.2f s" % game.world.film.get("t", 0.0)), (n - t) / 1000.0])
		last = part
		t = n
	for i in 8:
		await process_frame
		var n := Time.get_ticks_usec()
		rows.append(["back in the hunt", (n - t) / 1000.0])
		t = n
	var film: Array = rows.filter(func(x): return x[0].split(" ")[0] in ["fly", "glass", "show"]).map(func(x): return x[1])
	film.sort()
	var worst := rows.duplicate()
	worst.sort_custom(func(x, y): return x[1] > y[1])
	print("SHOT LAG shot %d (%s): usual frame %.0f ms before, %.0f ms in the film (%d frames); worst: %s" % [no, game._review.get("id", "?"), calm[calm.size() / 2],
		film[film.size() / 2] if not film.is_empty() else 0.0, film.size(), ", ".join(worst.slice(0, 6).map(func(x): return "%d ms %s" % [int(x[1]), x[0]]))])
	await _until(func(): return game.phase == "hunt", 5.0)
