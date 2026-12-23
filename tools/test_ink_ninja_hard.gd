extends SceneTree

## Hard mode, played by a bot with no test help (no invincibility, no instant kills): every one of
## the 24 missions, the bosses fought with the sword and stars.
##   godot --headless --path . --script res://tools/test_ink_ninja_hard.gd [-- tries]
## One line per mission: won or not, game seconds, deaths, and for a boss the lowest health reached.
## Ends with "HARD OK" when every mission was won at least once, else "HARD FAIL".

const E = preload("res://scripts/games/ink_ninja/ink_ninja_engine.gd")

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var tries := int(args[0]) if args.size() > 0 else 3
	var lost: Array = []
	var dt := 1.0 / 30.0
	for st in range(1, E.STAGES + 1):
		var wins := 0
		var notes: Array = []
		for n in tries:
			seed(1000 * st + n)
			var e = E.new()
			e.reset(2)
			e.stage = st
			e.build_stage()
			var t := 0.0
			var deaths := 0
			var hp0 := -1.0
			var low := 1.0
			var hits := 0
			while t < 900.0 and e.state == "play":
				var near_pit := false
				for p in e.pits:
					if e.px > p[0] - 90 and e.px < p[0]:
						near_pit = true
				var move := 1.0
				var slash := randf() < 0.3
				var throw := false
				var dash := randf() < 0.01
				var jump: bool = near_pit or (absf(e.vx) < 30.0 and not e.locked) or (not e.on_ground and e.vy > -50.0 and e.jumps == 1) or randf() < 0.02
				if e.locked and not e.boss.is_empty():
					if hp0 < 0.0:
						hp0 = float(e.boss.hp)
					var dx: float = float(e.boss.x) - e.px
					move = signf(dx) if absf(dx) > 70.0 else 0.0
					slash = absf(dx) < 150.0 and randf() < 0.6
					throw = absf(dx) > 200.0 and randf() < 0.1
					dash = absf(dx) < 120.0 and randf() < 0.04   # through the blow
					jump = randf() < 0.05
					low = minf(low, float(e.boss.hp) / hp0)
				for bb in e.bridges:
					if not bb.cut and e.px > bb.x0 - 500.0 and e.px < bb.x0:
						e.shots.append({"x": bb.rx - 60.0, "y": bb.ry, "vx": 900.0, "vy": 0.0, "mine": true, "life": 0.5})
				var ev: Array = e.step(dt, move, jump, slash, throw, dash)
				if "bosshit" in ev:
					hits += 1
				if e.state == "dead":
					e.lives = 3
					deaths += 1
					e.retry()
				t += dt
			var won: bool = e.state == "won"
			if won:
				wins += 1
				low = 0.0 if e.boss_stage() else low
			notes.append("%s %ds %d deaths%s" % ["WON" if won else "not won", int(t), deaths,
				(" boss low %d%% hits %d" % [int(low * 100.0), hits]) if e.boss_stage() else ""])
		print("mission %2d%s: %d/%d  [%s]" % [st, " BOSS" if st % 4 == 0 else "", wins, tries, " | ".join(notes)])
		if wins == 0:
			lost.append(st)
	print("HARD OK" if lost.is_empty() else "HARD FAIL: never won %s" % str(lost))
	quit(0 if lost.is_empty() else 1)
