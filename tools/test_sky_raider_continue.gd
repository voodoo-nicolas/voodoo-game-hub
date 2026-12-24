extends SceneTree

## Sky Strike in the real scene: the Continue help, the record rule, the save. Use a throwaway APPDATA.
## godot --headless --path . --script res://tools/test_sky_raider_continue.gd

const Kit = preload("res://scripts/games/sky_raider/home_kit.gd")
var bad := 0

func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("FAIL ", what)

func _initialize() -> void:
	_run()

## Loses the run the way the game does: the last life, then the pause after it.
func fall(g) -> void:
	for i in 400:
		if not g.started:
			return
		if g.engine.state == "play":
			g.engine.lives = 1
			g.engine.invuln = 0.0
			g.engine.bullets.append({"p": g.engine.pos, "v": Vector2.ZERO})   # a real bullet on the fighter
		g._process(0.05)

func _run() -> void:
	await process_frame
	Kit.access_test = 0
	var g = load("res://scenes/games/sky_raider/sky_raider.tscn").instantiate()
	root.add_child(g)
	for i in 5:
		await process_frame
	var id: String = g.home._game_id()
	ok(Kit.daily_helps and Kit.helps_left(id) == 1 and g.home._pause_helps().is_empty(), "one help, not in the pause menu")
	g._new_game(1, true)
	g.engine.score = 5000
	fall(g)
	ok(not g.started and g.engine.state == "over" and g.end_dialog.visible, "run ends: " + str(g.engine.state))
	var s0: int = g.engine.score
	ok(int(g.info.stats.get("Best score", -1)) == s0 and int(g.info.stats.get("Best score (RELOADED)", -1)) == s0, "records set at the end of the run")
	ok(g.over_main.text.begins_with(g.tr("CONTINUE")) and g.over_second.text == g.tr("Play Again"), "Continue leads")
	g._on_over_main()
	ok(g.started and g.helped and g.reloaded and g.engine.state == "play" and g.engine.lives == 1, "flying again, still RELOADED")
	ok(g.engine.score == s0 and g.engine.invuln > 0.0 and g.engine.bullets.is_empty() and Kit.helps_left(id) == 0, "score kept, safe seconds, help spent")
	for i in 40:
		g._process(0.05)
	ok(g.engine.state == "play", "the run goes on")
	g._save_game()
	g._load_saved_game()
	ok(g.helped and g.started and g.reloaded, "a saved run remembers its Continue")
	g.engine.score = 99999
	g.engine.stage = 9
	fall(g)
	ok(int(g.info.stats.get("Best score", -1)) == s0 and int(g.info.stats.get("Best score (RELOADED)", -1)) == s0 and int(g.info.stats.get("Highest stage", -1)) < 9, "records stay as they were")
	ok(int(g.info.stats.get("Games played", -1)) == 1, "one game played, not two")
	ok(not g.over_second.visible and g.over_main.text == g.tr("Play Again"), "no second Continue")
	g._on_over_main()
	ok(g.started and not g.helped and g.engine.score < 1000, "Play Again is a clean run")
	fall(g)
	ok(g.over_main.text == g.tr("Play Again") and g.over_second.visible, "out of helps: Play Again leads")
	g._on_over_second()
	ok(not g.started and g.help_out.visible and g.help_out.text == Kit.help_out_text(id) and Kit.help_wait(id) > 43000, "the wait is shown")
	# leaving in the second after the last life is lost: an older save must not bring the run back
	g._new_game(1)
	g._save_game()
	ok(FileAccess.file_exists(g.SAVE_PATH), "a running game is saved")
	g.engine.lives = 1
	g.engine.invuln = 0.0
	g.engine._player_hit()
	ok(g.engine.state == "dead", "last life lost: " + str(g.engine.state))
	g._save_game()
	ok(not FileAccess.file_exists(g.SAVE_PATH) and not g.started, "nothing left to resume")
	Kit.access_test = 1
	ok(Kit.helps_left(id) == 4, "subscriber: 5 a day, one used")
	print("continue: ", "OK" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad else 0)
