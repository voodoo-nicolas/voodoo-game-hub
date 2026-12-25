extends SceneTree
## The time played survives leaving and Resume, so "Best time" cannot be a few seconds (2026-12-25).
## A game saved before the time was stored sets no Best time. Run it on a throwaway user:// (APPDATA).
##   godot --headless --path . --script res://tools/test_card_clock.gd

func _init() -> void:
	_run()

func _open(gid: String) -> Node:
	var game: Node = load("res://scenes/games/%s/%s.tscn" % [gid, gid]).instantiate()
	root.add_child(game)
	for i in 4:
		await process_frame
	if game.info:
		game.info.close()
	return game

func _close(game: Node) -> void:
	paused = false
	game.queue_free()
	for i in 4:
		await process_frame

func _run() -> void:
	var bad := 0
	for pair in [["freecell", "Best time"], ["spider", "Best time (1 suit)"]]:
		var gid: String = pair[0]
		var said: Array = []
		# Old save first: no time in it, so no record.
		for old in [true, false]:
			var game: Node = await _open(gid)
			game._start_new_game()
			game.info._clock = 500.0
			game._save_game()
			var path: String = game.SAVE_PATH
			await _close(game)
			var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
			if not d.has("secs"):
				said.append("the save has no time")
			if old:
				d.erase("secs")
				var f := FileAccess.open(path, FileAccess.WRITE)
				f.store_string(JSON.stringify(d))
				f.close()
			game = await _open(gid)
			game._load_saved_game()
			if not old and game.info._clock < 499.0:
				said.append("Resume restarts the clock (%.1f)" % game.info._clock)
			if old:
				game._save_game()
				if "\"secs\"" in FileAccess.get_file_as_string(path):
					said.append("an old save gets a false time when saved again")
			game.review_win()
			for i in 5:
				await process_frame
			var best := float(game.info.get_stat(pair[1]))
			if old and best != 0.0:
				said.append("an old save set a Best time (%.1f)" % best)
			if not old and best < 499.0:
				said.append("Best time is %.1f after 500 s" % best)
			await _close(game)
		print("  %s %s %s" % ["ok  " if said.is_empty() else "FAIL", gid, "; ".join(said)])
		bad += said.size()
	print("card clock: %d problem(s)" % bad)
	quit(1 if bad else 0)
