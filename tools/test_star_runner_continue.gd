extends SceneTree

## Star Runner Reloaded in the real scene: the Continue help, the record rule, the save. Use a throwaway APPDATA.
## godot --headless --path . --script res://tools/test_star_runner_continue.gd

const Kit = preload("res://scripts/games/star_runner/home_kit.gd")
var bad := 0

func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("FAIL ", what)

func _initialize() -> void:
	_run()

## Loses every ship the way the game does: hits, then the pause after each.
func fall(g) -> void:
	for i in 4000:
		if not g.started:
			return
		if g.engine.state == "play":
			g.engine.ships = 1
			g.engine.shield = 1
			g.engine.invuln = 0.0
			g.engine._hurt(50, [])
		g._process(0.05)

func _run() -> void:
	await process_frame
	Kit.access_test = 0
	var g = load("res://scenes/games/star_runner/star_runner.tscn").instantiate()
	root.add_child(g)
	for i in 5:
		await process_frame
	var id: String = g.home._game_id()
	ok(Kit.daily_helps and Kit.helps_left(id) == 1 and g.home._pause_helps().is_empty(), "one help, not in the pause menu")
	g._new_game(1)
	g.engine.score = 5000
	fall(g)
	ok(not g.started and g.engine.state == "over" and g.end_dialog.visible, "run ends: " + str(g.engine.state))
	var s0: int = g.engine.score
	ok(int(g.info.stats.get("Best score", -1)) == s0, "record set at the end of the run")
	ok(g.over_main.text.begins_with(g.tr("CONTINUE")) and g.over_second.text == g.tr("Play Again"), "Continue leads")
	g._on_over_main()
	ok(g.started and g.helped and g.engine.state == "play" and g.engine.ships == 1 and g.engine.shield == 100, "flying again")
	ok(g.engine.score == s0 and g.engine.invuln > 0.0 and Kit.helps_left(id) == 0, "score kept, safe seconds, help spent")
	for i in 40:
		g._process(0.05)
	ok(g.engine.state == "play", "the run goes on")
	g._save_game()
	g._load_saved_game()
	ok(g.helped and g.started, "a saved run remembers its Continue")
	g.engine.score = 99999
	g.engine.stage = 9
	fall(g)
	ok(int(g.info.stats.get("Best score", -1)) == s0 and int(g.info.stats.get("Highest stage", -1)) < 9, "records stay as they were")
	ok(int(g.info.stats.get("Games played", -1)) == 1, "one game played, not two")
	ok(not g.over_second.visible and g.over_main.text == g.tr("Play Again"), "no second Continue")
	g._on_over_main()
	ok(g.started and not g.helped and g.engine.score == 0, "Play Again is a clean run")
	fall(g)
	ok(g.over_main.text == g.tr("Play Again") and g.over_second.visible, "out of helps: Play Again leads")
	g._on_over_second()
	ok(not g.started and g.help_out.visible and g.help_out.text == Kit.help_out_text(id) and Kit.help_wait(id) > 43000, "the wait is shown")
	print("OUT ", g.help_out.text.replace("\n", " / "))
	# leaving in the second after the last ship is lost: no free ship
	g._new_game(1)
	g.engine.ships = 1
	g.engine.shield = 1
	g.engine.invuln = 0.0
	g.engine._hurt(50, [])
	if g.engine.state == "play":
		g._process(0.05)
	ok(g.engine.state == "dead" and g.engine.ships == 0, "last ship lost: %s %d" % [g.engine.state, g.engine.ships])
	g._save_game()
	ok(not FileAccess.file_exists(g.SAVE_PATH) and not g.started, "nothing left to resume")
	Kit.access_test = 1
	ok(Kit.helps_left(id) == 4, "subscriber: 5 a day, one used")
	print("continue: ", "OK" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad else 0)
