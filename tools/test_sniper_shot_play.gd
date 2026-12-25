extends SceneTree
## Sniper Shot, whole duels through the real game scene (turns, film, results, saving), played by a stand-in player.
##   godot --headless --path . --script res://tools/test_sniper_shot_play.gd -- [duels per rival] [player skill 0..1]
## Prints how often she wins against each rival of the Ladder and how long a duel takes in game seconds.
const Eng = preload("res://scripts/games/sniper_shot/sniper_shot_engine.gd")

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	_run(int(a[0]) if a.size() > 0 else 2, float(a[1]) if a.size() > 1 else 0.6)

func _run(n: int, sk: float) -> void:
	for i in 5:
		await process_frame
	change_scene_to_file("res://scenes/games/sniper_shot/sniper_shot.tscn")
	for i in 20:
		await process_frame
	var g = current_scene
	g.home.hide_home()
	paused = false
	if g.info:
		g.info.visible = false
	g.set_process(false)          # this test is the clock
	var dt := 1.0 / 20.0
	var bad := 0
	for rung in [0, 2, 4, 6, 8, 10, 11]:
		var wins := 0
		var secs := 0.0
		var rounds := 0
		var hurt := 0.0
		for d in n:
			g.start_ladder(rung)
			var goal := {}
			var t := 0.0
			var think := 0.0
			var wait := 1.5
			while not g.result.visible and t < 900.0:
				g._process(dt)
				t += dt
				think -= dt
				if g.phase == "hide":
					# runs for cover, looks again every two seconds
					if think <= 0.0:
						goal = g.engine.best_hide(0, sk, g.rng)
						think = 2.0
					var b: Dictionary = g.engine.body[0]
					var dx: float = goal.x - b.x
					g.moving[0] = absf(dx) > 0.1
					b.stance = 1 if absf(dx) > 0.1 and absf(dx) < 2.0 else (0 if absf(dx) > 0.1 else int(goal.stance))
					if absf(dx) > 0.1:
						g.engine.move(0, signf(dx), dt)
				elif g.phase == "shoot":
					wait -= dt
					if wait <= 0.0 and g.cool <= 0.0:
						var p: Vector2 = g.engine.best_aim(1, Vector2(g.engine.body[1].x, 0.8), sk, g.rng)
						var sp := Eng.cpu_spread(sk) * 0.7
						g.aim = p + Vector2(g.rng.randfn(0, sp), g.rng.randfn(0, sp))
						g.fire_mine()
						wait = 1.6
			if t >= 900.0:
				bad += 1
				print("  FAIL never ended: rung ", rung, " phase ", g.phase)
			wins += 1 if g.engine.winner() == 0 else 0
			rounds += mini(g.engine.round_no, 12)
			hurt += g.engine.hp[0]
			secs += t
		print("  rival %d: won %d of %d, %.0f s, %.1f rounds, %.0f health left" % [rung + 1, wins, n, secs / n, rounds / float(n), hurt / n])
	print("Sniper Shot play: ", "OK" if bad == 0 else "FAILED")
	quit(1 if bad else 0)
