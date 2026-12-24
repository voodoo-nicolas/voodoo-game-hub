extends SceneTree

## Dice games, tier perks (2026-12-24): the help counter, the ranked rule (a helped game never improves a
## record or the Wins board), no helps when people pass one phone, the subscriber's dice colours.
## Use a throwaway APPDATA (it plays games to their end).
##   godot --headless --path . --script res://tools/test_dice_perks.gd -- yacht farkle ...

var bad := 0
var gid := ""

func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("FAIL %s: %s" % [gid, what])

func _initialize() -> void:
	_run()

func _run() -> void:
	await process_frame
	for id in OS.get_cmdline_user_args():
		gid = id
		var before := bad
		var kit = load("res://scripts/games/%s/home_kit.gd" % id)
		var dice = load("res://scripts/games/%s/dice_kit.gd" % id)
		kit.access_test = 0
		for f in ["helps.json", "dice_colour.json", "stats_%s.json" % id, "%s_best.json" % id, "%s_save.json" % id]:
			DirAccess.remove_absolute("user://" + f)
		var g = load("res://scenes/games/%s/%s.tscn" % [id, id]).instantiate()
		root.add_child(g)
		for i in 5:
			await process_frame
		if g.info and g.info.has_method("close"):
			g.info.close()
		g.home.hide_home()
		if not g.home.cfg.get("helps", []).is_empty():
			ok(kit.daily_helps and kit.helps_left(id) == 1, "a free player has one help")
		_colours(kit, dice)
		await call("_" + id, g, kit)
		paused = false
		g.queue_free()
		await process_frame
		print("%s: %s" % [id, "OK" if bad == before else "FAILED"])
	print("dice perks: ", "OK" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad else 0)

func stat(g, key: String) -> int:
	return int(g.info.stats.get(key, 0))

func helps_shown(g) -> bool:
	for e in g.home._help_btns:
		if e[0].visible:
			return true
	return false

func _colours(kit, dice) -> void:
	var own := [Color.RED, Color.WHITE]
	dice._pick = 2
	kit.access_test = 0
	ok(dice.wear(kit, own[0], own[1]) == own, "free player: the game's own dice")
	kit.access_test = 1
	ok(dice.wear(kit, own[0], own[1]) == dice.COLOURS[2], "subscriber: the picked colour")
	dice._pick = 0
	ok(dice.wear(kit, own[0], own[1]) == own, "subscriber: own dice by choice")
	if gid in ["yacht", "farkle", "liars_dice", "shut_the_box", "dominoes", "pig", "ship_captain_crew"]:
		ok(kit.helps_left(gid) == 5, "subscriber: five a day")
	kit.access_test = 0

func _yacht(g, kit) -> void:
	var fill := func(points: int) -> void:
		for c in g.YEngine.CATEGORIES:
			g.engine.scores[c] = points
		g.engine.scores.erase("chance")
		g.engine.roll()
		g._on_category("chance")
	g._fresh_game(1)
	fill.call(5)
	var first: int = g.best
	ok(first > 0 and stat(g, "Best score") == first, "a clean game sets the record")
	g._fresh_game(1)
	ok(helps_shown(g), "solo: the help is in the pause menu")
	ok(not g._help_roll(), "no extra roll before the first roll")
	g.engine.roll()
	g.engine.dice = [6, 6, 1, 2, 3]
	g.engine.toggle_hold(0)
	g.engine.toggle_hold(1)
	ok(g.home.try_help(g._help_roll) and g.engine.rolls_left == 3 and g.engine.has_rolled(), "extra roll")
	for i in 30:   # held dice stay (they were thrown again when the help came right after the first roll)
		g.engine.rolls_left = 3
		g.engine.roll()
		ok(g.engine.dice[0] == 6 and g.engine.dice[1] == 6, "held dice stay after an extra roll")
	ok(g.helped and kit.helps_left(gid) == 0, "help spent")
	ok(not g.home.try_help(g._help_roll) and g.engine.can_roll(), "out of helps: play goes on")
	g._save_game()
	g.helped = false
	g._load_saved_game()
	ok(g.engine.has_rolled(), "the saved game knows the dice were thrown")
	ok(g.helped, "the saved game remembers its help")
	fill.call(20)
	ok(g.engine.total() > first and g.best == first and stat(g, "Best score") == first, "a helped game sets no record")
	ok(g.tr("You used a help: this game sets no record.") in g.end_dialog.get_meta("message_label").text, "and says so")
	g._start()
	ok(not g.helped, "Play Again is clean")
	fill.call(20)
	ok(g.best > first, "and can set the record")
	g._fresh_game(2)
	g.engine.roll()
	ok(not helps_shown(g) and not g._help_roll(), "passing the phone: no helps")

## vs the computer: a clean win counts, a helped win does not (nor the streak), a helped loss does.
func _wins(g, win: Callable, lose: Callable) -> void:
	var w := stat(g, "Wins")
	win.call(false)
	ok(stat(g, "Wins") == w + 1, "a clean win counts")
	win.call(true)
	ok(stat(g, "Wins") == w + 1, "a helped win does not")
	var dlg = g.round_dialog if gid == "dominoes" else g.end_dialog
	ok(g.tr("You used a help: this win doesn't count on the board.") in dlg.get_meta("message_label").text, "and says so")
	var l := stat(g, "Losses")
	lose.call(true)
	ok(stat(g, "Losses") == l + 1, "a helped loss still counts")

func _farkle(g, kit) -> void:
	var end := func(who: int, h: bool) -> void:
		g._new_game(false)
		g.helped = h
		g.engine.winner = who
		g._check_winner()
	_wins(g, func(h): end.call(0, h), func(h): end.call(1, h))
	g._new_game(false)
	ok(helps_shown(g) and not g._help_keep(), "nothing to help before the roll")
	g.engine.dice = [1, 1, 5, 2, 3, 4]
	g.rolled = true
	ok(g.home.try_help(g._help_keep) and g.helped and g.selected.size() > 0 and kit.helps_left(gid) == 0, "hint")
	g._save_game()
	g.helped = false
	g._load_saved_game()
	ok(g.helped and g.engine.dice.size() == 6, "the saved game remembers its help")
	# The computer has banked: Resume must hand the turn to you, not play the computer again.
	g._new_game(false)
	g.engine.turn = 1
	g.engine.scores = [500, 900]
	g.cpu_phase = "done"
	g._save_game()
	g._load_saved_game()
	ok(g.engine.turn == 0 and g.cpu_timer.is_stopped() and g.engine.scores == [500, 900], "after the computer banks it is your turn")
	g.engine.turn = 1
	g.cpu_phase = "roll"
	g._save_game()
	g._load_saved_game()
	ok(g.engine.turn == 1, "a computer turn in progress starts over")
	g._new_game(true)
	g.engine.dice = [1, 1, 5, 2, 3, 4]
	g.rolled = true
	ok(not helps_shown(g) and not g._help_keep(), "passing the phone: no helps")

func _liars_dice(g, kit) -> void:
	var end := func(who: int, h: bool) -> void:
		g._new_game(0)
		g.helped = h
		g.engine.counts = [1, 1, 0]
		g.engine.dice = [[4], [2], []]
		g.engine.turn = 0
		g.engine.bidder = 1
		g.engine.bid = Vector2i(2, 2) if who == 0 else Vector2i(1, 2)
		g._resolve()
	_wins(g, func(h): end.call(0, h), func(h): end.call(1, h))
	g._new_game(0)
	ok(helps_shown(g) and g.home.try_help(g._help_peek) and g.helped and kit.helps_left(gid) == 0, "peek")
	g._save_game()
	g.helped = false
	g._load_saved_game()
	ok(g.helped, "the saved game remembers its help")
	g._new_game(3)
	ok(not helps_shown(g) and not g._help_peek(), "passing the phone: no helps")

func _shut_the_box(g, kit) -> void:
	var solo := func(points: int, h: bool) -> void:
		g._new_mode("solo")
		g.helped = h
		for n in range(1, 10):
			g.engine.up[n] = n == points
		g.player_score = points
		g._finish()
	solo.call(5, false)
	ok(stat(g, "Lowest score") == 5, "a clean round sets the lowest score")
	solo.call(2, true)
	ok(stat(g, "Lowest score") == 5, "a helped round does not")
	solo.call(0, true)
	ok(stat(g, "Boxes shut") == 0, "a box shut with a help is not on the board")
	solo.call(0, false)
	ok(stat(g, "Boxes shut") == 1, "a clean one is")
	g._new_mode("cpu")
	g.helped = true
	g.player_score = 0
	g._finish()
	ok(stat(g, "Wins") == 0 and stat(g, "Boxes shut") == 1, "a helped win against the computer does not count")
	ok(not FileAccess.file_exists("user://shut_the_box_save.json"), "nothing to resume after the end")
	g._new_mode("solo")
	g._save_game()
	ok(not FileAccess.file_exists("user://shut_the_box_save.json"), "an untouched round is not saved")
	g.engine.dice = [4, 5]
	g.engine.total = 9
	g.phase = "pick"
	ok(helps_shown(g) and g.home.try_help(g._help_pick) and g.helped and not g.engine.up[9], "hint")
	g.engine.dice = [3, 4]
	g.engine.total = 7
	g.phase = "pick"
	g._save_game()
	var up: Array = g.engine.up.duplicate()
	g._start_new_game()
	g._load_saved_game()
	ok(g.engine.up == up and g.engine.total == 7 and g.phase == "pick" and g.helped and not g.vs_computer, "resume: the round as it was")
	ok(g._resume_text() != "", "resume line")
	g._new_mode("cpu")   # the computer's round goes on after Resume
	g.player_score = 12
	g.phase = "cpu"
	g.engine.up[9] = false
	g._save_game()
	g._start_new_game()
	g._load_saved_game()
	ok(g.phase == "cpu" and g.player_score == 12 and not g.cpu_timer.is_stopped() and not g.engine.up[9], "resume: the computer's round")
	for i in 60:
		g._cpu_step()
	ok(g.phase == "over" and g.end_dialog.visible, "and it ends")
	g._new_mode("two")
	g.engine.dice = [3, 4]
	g.engine.total = 7
	g.phase = "pick"
	ok(not helps_shown(g) and not g._help_pick(), "passing the phone: no helps")
	g.player_score = 9
	g.p2_turn = true
	g.phase = "roll"
	g._save_game()
	g._start_new_game()
	g._load_saved_game()
	ok(g.p2_turn and g.two_player and g.player_score == 9 and g.phase == "roll", "resume: player 2's round")

func _dominoes(g, kit) -> void:
	var end := func(who: int, h: bool) -> void:
		g._new_game(2)
		g.cpu_timer.stop()
		g.helped = h
		g.engine.scores = [110, 20] if who == 0 else [20, 110]
		g.engine.round_over = true
		g.engine.round_winner = who
		g._end_round()
	_wins(g, func(h): end.call(0, h), func(h): end.call(1, h))
	g._new_game(2)
	g.cpu_timer.stop()
	g.engine.turn = 0
	ok(helps_shown(g) and g.home.try_help(g._help_play) and g.helped and kit.helps_left(gid) == 0, "hint")
	g.cpu_timer.stop()
	g._save_game()
	g.helped = false
	g._load_saved_game()
	ok(g.helped, "the saved game remembers its help")
	g._new_game(3)   # leaving between two rounds keeps the scores
	g.engine.scores = [30, 12, 41]
	g.engine.round_over = true
	g.engine.round_winner = 2
	g._end_round()
	g._load_saved_game()
	ok(g.engine.scores == [30, 12, 41] and not g.engine.round_over and g.engine.hands[0].size() == 5, "leaving between rounds: scores kept, next round dealt")

func _pig(g, kit) -> void:
	var end := func(who: int, h: bool) -> void:
		g._new_vs_cpu(1)
		g.cpu_timer.stop()
		g.helped = h
		g.engine.winner = who
		g.engine.over = true
		g._game_over()
	_wins(g, func(h): end.call(0, h), func(h): end.call(1, h))
	g._new_vs_cpu(0)   # Easy: the advice is still the good one (hold at about 20, not at 12)
	g.engine.turn_total = 14
	ok(helps_shown(g) and g.home.try_help(g._help_advice) and g.helped and kit.helps_left(gid) == 0, "hint")
	ok(g.tr("Roll again: it is worth the risk.") in g.message_label.text and g.engine.level == 0, "good advice on Easy too")
	g._do_hold()
	ok(stat(g, "Biggest turn") == 0, "no turn record with a help")
	g.cpu_timer.stop()
	g._save_game()
	g.helped = false
	g._load_saved_game()
	g.cpu_timer.stop()
	ok(g.helped, "the saved game remembers its help")
	g._new_local(3)
	ok(not helps_shown(g) and not g._help_advice(), "passing the phone: no helps")

func _bunco(g, _kit) -> void:
	ok(g.home.cfg.get("helps", []).is_empty(), "pure luck: no help")
	g._new_vs_cpu()
	g.engine.wins = [4, 2]
	g.engine.over = true
	g._game_over()
	ok(stat(g, "Wins") == 1, "a win counts")

func _ship_captain_crew(g, kit) -> void:
	var end := func(who: int, h: bool) -> void:
		g._new_vs_cpu(1)
		g.cpu_timer.stop()
		g.helped = h
		g.engine.scores = [30, 10] if who == 0 else [10, 30]
		g.engine.over = true
		g._game_over()
	_wins(g, func(h): end.call(0, h), func(h): end.call(1, h))
	g._new_vs_cpu(1)
	ok(helps_shown(g) and not g._help_roll(), "no extra roll before the first roll")
	g.engine.roll_with([6, 5, 4, 3, 6])
	ok(g.home.try_help(g._help_roll) and g.engine.rolls_left == 3 and g.helped and kit.helps_left(gid) == 0, "extra roll")
	ok(g.engine.can_stop(), "Done still works after an extra roll on the first throw")
	g._save_game()
	g.helped = false
	g._load_saved_game()
	ok(g.helped and g.engine.can_stop() and g.engine.rolls_left == 3, "the saved game remembers both")
	g._finish_turn()
	g.cpu_timer.stop()
	ok(stat(g, "Best turn") == 0, "no turn record with a help")
	g._new_local(2)
	g.engine.roll_with([6, 5, 4, 3, 6])
	ok(not helps_shown(g) and not g._help_roll(), "passing the phone: no helps")
