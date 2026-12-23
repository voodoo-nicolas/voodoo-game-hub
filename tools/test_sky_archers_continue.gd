extends SceneTree

## Archery Clash 2D in the real scene: the Continue help, the record rule, the subscriber's helps. Use a throwaway APPDATA.
## godot --headless --path . --script res://tools/test_sky_archers_continue.gd

const Kit = preload("res://scripts/games/sky_archers/home_kit.gd")
var bad := 0

func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("FAIL ", what)

func _initialize() -> void:
	_run()

func fall(g) -> void:
	g.engine.hp = 0.0
	g.engine.over = true
	g._game_over()

func main_text(g) -> String:
	var b: Button = g.result_card.find_child("Main", true, false)
	return b.text

func _run() -> void:
	await process_frame
	Kit.access_test = 0
	var g = load("res://scenes/games/sky_archers/sky_archers.tscn").instantiate()
	root.add_child(g)
	for i in 5:
		await process_frame
	var id: String = g.home._game_id()
	ok(id == "sky_archers" and Kit.daily_helps and Kit.help_max() == 1, "daily helps on")
	ok(g.home._pause_helps().is_empty(), "no help in the pause menu")
	# Survival, free player
	g.stage = 0
	g._start_mode("survival")
	g.engine.kills = 30
	g.engine.coins = 100
	var purse: int = g.progress.coins()
	fall(g)
	var best: int = int(g.info.stats.get("Best kills", -1)) if "stats" in g.info else -1
	ok(g.progress.coins() == purse + 100, "coins paid at the fall")
	ok(main_text(g).begins_with(g.tr("CONTINUE")), "Continue offered: " + main_text(g))
	g._on_continue()
	ok(g.started and g.helped and not g.engine.over and Kit.helps_left(id) == 0, "back up, one help spent")
	g._load_saved_game()
	ok(g.helped and g.engine.kills == 30, "a saved run remembers its Continue")
	g.engine.kills = 50
	fall(g)
	ok(g.progress.coins() == purse + 100, "coins not paid twice")
	if best >= 0:
		ok(int(g.info.stats.get("Best kills", -1)) == best, "the record stays at the first fall")
	else:
		print("NOTE: record not readable here")
	ok(not main_text(g).begins_with(g.tr("CONTINUE")), "no second Continue in a run")
	# next run, no help left: the card still lets you play
	g._restart()
	ok(not g.helped and g.started, "new run is clean")
	fall(g)
	ok(main_text(g) == g.tr("PLAY AGAIN"), "out of helps: PLAY AGAIN leads")
	g._on_continue()
	var out_l: Label = g.result_card.find_child("HelpOut", true, false)
	ok(not g.started and out_l != null and out_l.text.contains("12"), "the wait is shown in the card")
	print("OUT ", out_l.text.replace("\n", " / ") if out_l else "-")
	g._on_continue()
	ok(g.result_card.find_children("HelpOut*", "Label", true, false).size() == 1, "shown once")
	# a helped level gives one star
	Kit.access_test = 1
	ok(Kit.helps_left(id) == 4, "subscriber: 5 a day, one used today")
	g.play_stage(1)
	fall(g)
	g._on_continue()
	g.engine.headshots = 99
	g.engine.won = true
	g._won()
	ok(g.progress.stars(1) == 1, "helped level: one star, got %d" % g.progress.stars(1))
	ok(g.progress.price("armor") == 450, "subscriber gear price")
	Kit.access_test = 0
	ok(g.progress.price("armor") == 600, "free gear price")
	print("continue: ", "OK" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad else 0)
