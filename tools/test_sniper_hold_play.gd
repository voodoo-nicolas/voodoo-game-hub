extends SceneTree

## The Hunt through its real scene, no window:  python tools/hunt_run.py res://tools/test_sniper_hold_play.gd --timeout 110 [region numbers, comma]
## Starts a hunt, walks, scopes, shoots, saves, comes back to it, ends it, spends the points. Prints SHOT lines.

const Data = preload("res://scripts/games/sniper_hold/sniper_hold_data.gd")
var bad := 0
var game

## The animal a shot fired now would meet (the same way as engine.fire), or null.
func _meets(e):
	var dir: Vector3 = e.aim()
	var z: float = e.ZERO[e.rifle.id]
	var up := dir.cross(Vector3.UP).cross(dir).normalized()
	return e.trace(e.eye(), (dir + up * (e.drop_at(z) / z)).normalized()).a

func ok(v: bool, what: String) -> void:
	if not v:
		bad += 1
		print("SHOT BAD ", what)

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	_run(Array((a[0] if a.size() > 0 else "0,1,2,3,4,5,6").split(",")))

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _until(test: Callable, secs: float) -> bool:
	var t := Time.get_ticks_msec()
	while not test.call():
		if Time.get_ticks_msec() - t > secs * 1000.0:
			return false
		await process_frame
	return true

func _open() -> void:
	change_scene_to_file("res://scenes/games/sniper_hold/sniper_hold.tscn")
	await _wait(4)
	game = current_scene

func _run(list: Array) -> void:
	await _wait(2)
	await _open()
	ok(game.home.is_home_visible(), "opens on the Landing")
	for id in ["region", "shop", "guide"]:
		game.home.go_screen(id)
		await _wait(3)
		ok(game.home.current_screen() == id, "screen " + id)
		game.home.back_screen()
		await _wait(3)
	for x in list:
		var r := int(x)
		var name_: String = Data.REGIONS[r].id
		game.progress.data.earned = 20000
		if not game.progress.has_region(name_):
			ok(game.progress.buy("rg", name_), "opens " + name_)
		if not game.progress.has_rifle("r308"):
			game.progress.buy("rf", "r308")
		game.home.play_now(game.start_hunt.bind(r))
		ok(await _until(func(): return game.phase == "hunt", 40.0), name_ + " starts")
		if game.phase != "hunt":
			break
		ok(game.region == r and not game.home.is_home_visible(), name_ + " is the region asked for")
		var from: Vector3 = game.engine.pos
		Input.action_press("pad_move_up")
		await _wait(25)
		Input.action_release("pad_move_up")
		ok(game.engine.pos.distance_to(from) > 0.05, "%s: the stick walks (%.2f m)" % [name_, game.engine.pos.distance_to(from)])
		# come back to it later
		game._save_game()
		var t: float = game.engine.time_left
		var at: Vector3 = game.engine.pos
		var many: int = game.engine.animals.size()
		await _open()
		ok(game.saved_hunt() != null and game._resume_text() != "", name_ + ": a hunt to resume")
		game.home.play_now(game._load_saved_game)
		ok(await _until(func(): return game.phase == "hunt", 40.0), name_ + " resumes")
		ok(absf(game.engine.time_left - t) < 6.0 and game.engine.pos.distance_to(at) < 1.0 and game.engine.animals.size() == many, "%s: the same hunt (%.1f s, %.2f m)" % [name_, game.engine.time_left - t, game.engine.pos.distance_to(at)])
		# a shot with the film, a shot without
		for film in [true, false]:
			game.prefs.film = film
			game.engine.tags = Data.TAGS
			# a place with a free way: about one shot in twenty meets a trunk, a rise or another animal (tools/miss_sniper_hold.gd)
			var free := false
			for d in [40.0, 30.0, 50.0, 60.0, 24.0]:
				game.review_near(true, d)
				await _wait(1)
				game.engine.kick = 0.0
				game.engine.bolt = 0.0
				game._review.erase("scare")          # still frightened by the last shot
				game._review.speed = 0.0
				game.review_aim()
				if _meets(game.engine) == game._review:
					free = true
					break
			ok(free, name_ + ": a free way to an animal")
			var shots: int = game.engine.shots
			var had: int = game.engine.hits
			game.review_aim()
			game._shoot()
			for i in 60:
				if game.engine.hits > had or game.phase == "film":
					break
				await _wait(1)
			ok(game.engine.hits == had + 1, "%s: hits what it aims at (%s, %s)" % [name_, game._review.get("id", "nobody"), game.engine.bullets.map(func(b): return b.what)])
			ok(game.phase == "film" or not film, name_ + ": the film runs")
			ok(game.engine.shots == shots + 1, name_ + ": fires")
			ok(await _until(func(): return game.phase != "film", 30.0), name_ + ": the film ends")
			await _wait(4)
		# the Swap and Sprint buttons, the scope, the pause
		var rifle: String = game.engine.rifle.id
		game._next_rifle(1)
		ok(game.engine.rifle.id != rifle, name_ + ": another rifle")
		game._scope(true)
		await _wait(2)
		ok(game.engine.scoped, name_ + ": the scope")
		game._scope(false)
		game._on_pause()
		await _wait(2)
		ok(paused or game.home.current_screen() == "pause", name_ + ": pauses")
		paused = false
		game.home.hide_home()
		if game.home.pause_overlay:
			game.home.pause_overlay.visible = false
		# the day ends
		var hunts := int(game.progress.data.hunts)
		if not game.engine.over:
			game.engine.time_left = 0.02
		ok(await _until(func(): return game.phase == "end", 20.0), name_ + ": ends")
		await _wait(3)
		ok(game.result.visible and int(game.progress.data.hunts) == hunts + 1, name_ + ": the result card, written down once")
		ok(game.saved_hunt() == null, name_ + ": nothing left to resume")
		print("SHOT %s: %d points, %d taken, %d nodes" % [name_, game.engine.points, game.engine.bag.size(), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
		await _open()
	print("SHOT failed: %d" % bad)
	quit(1 if bad > 0 else 0)
