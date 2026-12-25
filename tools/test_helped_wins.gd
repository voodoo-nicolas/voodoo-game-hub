extends SceneTree
## Pay-to-win guard (STANDARDS §17.2c): a win made with a help does not reach the game's board.
## For each game with `helped` and `review_win()`: one win without a help counts, one after the game's real
## help does not, and the saved game remembers the help. Run it on a throwaway user:// (APPDATA).
##   godot --headless --path . --script res://tools/test_helped_wins.gd -- solitaire hearts ...

func _init() -> void:
	_run(Array(OS.get_cmdline_user_args()))

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _open(gid: String) -> Node:
	var game: Node = load("res://scenes/games/%s/%s.tscn" % [gid, gid]).instantiate()
	root.add_child(game)
	await _frames(4)
	if game.info:
		game.info.close()
	for m in game.home.cfg.get("modes", []):
		if not m.get("multi", false):
			game.home.start_mode(m)
			break
	paused = false
	await _frames(20)
	return game

func _close(game: Node) -> void:
	paused = false
	game.queue_free()
	await _frames(4)

func _run(ids: Array) -> void:
	var bad := 0
	for gid in ids:
		var said: Array = []
		var game: Node = await _open(gid)
		var key: String = game.home.cfg.board
		var n0 := int(game.info.get_stat(key))
		game.review_win()
		await _frames(10)
		if int(game.info.get_stat(key)) != n0 + 1:
			said.append("a plain win did not count (%s %d -> %d)" % [key, n0, int(game.info.get_stat(key))])
		await _close(game)
		game = await _open(gid)
		n0 = int(game.info.get_stat(key))
		if game.helped:
			said.append("a new game starts as helped")
		var used := false
		if game.has_method("review_help"):
			game.review_help()
		for deal in 4:   # a deal can have no help to give (Go Fish: no rank in common), so try a few
			for i in 240:   # the help may have to wait for the player's turn
				used = bool(game.home.cfg.helps[0].action.call())
				if used:
					break
				await _frames(2)
			if used or deal == 3:
				break
			await _close(game)
			game = await _open(gid)
			n0 = int(game.info.get_stat(key))
		if not used:
			said.append("the help never worked")
		elif not game.helped:
			said.append("the help did not mark the game")
		if used and game.has_method("_save_game"):
			await _frames(5)
			game._save_game()
			var f := str(game.home.cfg.save_path)
			if FileAccess.file_exists(f) and not "\"helped\":true" in FileAccess.get_file_as_string(f).replace(" ", ""):
				said.append("the save forgets the help")
		game.helped = true
		game.review_win()
		await _frames(10)
		if int(game.info.get_stat(key)) != n0:
			said.append("A HELPED WIN COUNTED on " + key)
		await _close(game)
		print("  %s %s%s" % ["ok  " if said.is_empty() else "FAIL", gid, "" if said.is_empty() else ": " + "; ".join(said)])
		bad += int(not said.is_empty())
	print("helped wins: %d games, %d problem(s)" % [ids.size(), bad])
	quit(1 if bad else 0)
