extends SceneTree

## Air Hockey engine test (headless, a few seconds):
##   godot --headless --path . --script res://tools/test_air_hockey.gd
## The puck never stays stuck on the computer's side (owner 2026-12-21: "puck gets stuck in the
## computer's corner and the computer won't do anything"): from rest in every spot of its half
## (corners included) it must come out within MAX_WAIT seconds, at all three levels, and full
## matches against a player who only guards must not stall either.

const Engine_ = preload("res://scripts/games/air_hockey/air_hockey_engine.gd")
const MAX_WAIT := 6.0
const DT := 1.0 / 60.0

func _initialize() -> void:
	var fails := 0
	for level in 3:
		var worst := 0.0
		var worst_at := Vector2.ZERO
		var stuck := 0
		var total := 0
		for seed_ in 3:
			for ix in 11:
				for iy in 8:
					var at := Vector2(lerpf(4.5, 95.5, ix / 10.0), lerpf(4.5, 88.0, iy / 7.0))
					var e = Engine_.new()
					e.rng.seed = seed_ * 1000 + ix * 10 + iy
					e.reset()
					e.pause_t = 0.0
					e.puck = at
					var t := 0.0
					while t < 20.0 and e.puck.y < 95.0 and e.score == [0, 0]:
						e.aim(1, e.cpu_target(level))
						e.step(DT)
						t += DT
					total += 1
					if t > worst:
						worst = t
						worst_at = at
					if t > MAX_WAIT:
						stuck += 1
		print("level %d: %d of %d starts stuck over %.0f s, worst %.1f s from %s" % [level, stuck, total, MAX_WAIT, worst, worst_at])
		fails += stuck
		# whole matches: the player only guards, following the puck a little
		var longest := 0.0
		var own := 0
		var goals := [0, 0]
		for seed_ in 12:
			var e = Engine_.new()
			e.rng.seed = 77 + seed_
			e.reset()
			var here := 0.0
			for i in int(90.0 / DT):
				if e.winner != 0:
					e.reset()
				# guard in front of the goal; when the puck is on this side and slow, line up behind it and strike
				var to := Vector2(lerpf(50.0, e.puck.x, 0.3 + 0.3 * sin(i * 0.013)), 170.0)
				if e.puck.y > 98.0 and e.puck_v.length() < 150.0:
					var dir: Vector2 = (Vector2(50.0 + sin(i * 0.011) * 60.0, 0.0) - e.puck).normalized()
					var behind: Vector2 = e.puck - dir * 16.0
					to = e.puck + dir * 20.0 if (e.mallets[0] - e.puck).dot(dir) < -11.0 else behind
					if e.puck.y > 176.0:   # resting on the end wall: swipe at it and pull back
						to = e.puck if i % 48 < 6 else Vector2(50.0, 150.0)
				e.aim(0, to)
				e.aim(1, e.cpu_target(level))
				for ev in e.step(DT):
					if ev == "goal1":
						goals[0] += 1
					elif ev == "goal2":
						goals[1] += 1
				here = here + DT if e.puck.y < 95.0 and e.pause_t <= 0.0 else 0.0
				longest = maxf(longest, here)
		print("level %d: longest stay on the computer's side in 18 min of play %.1f s, goals %s" % [level, longest, goals])
		if longest > MAX_WAIT * 2.0:
			fails += 1
	# the player can free a corner puck too: swipe into it and pull back
	for x in [4.5, 95.5]:
		var e = Engine_.new()
		e.reset()
		e.pause_t = 0.0
		e.puck = Vector2(x, 185.5)
		var t := 0.0
		while t < MAX_WAIT and e.puck.distance_to(Vector2(x, 185.5)) < 30.0:
			e.aim(0, e.puck if fmod(t, 0.8) < 0.1 else Vector2(50, 150))
			e.step(DT)
			t += DT
		print("player's corner x %.1f: out after %.1f s" % [x, t])
		if t >= MAX_WAIT:
			fails += 1
	print("AIR HOCKEY ENGINE: %s" % ("OK" if fails == 0 else "%d FAILS" % fails))
	quit(1 if fails else 0)
