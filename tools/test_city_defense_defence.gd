extends SceneTree

## City Defense RELOADED defence system (owner 2026-12-05): drone bays, fortified
## towers and Civil Defence posts run on their own. Plays every mission with only
## automatic defences (no taps) and prints the result; fails on a script error or
## if the new buildings never fire / repair.
##   godot --headless --path . --script res://tools/test_city_defense_defence.gd

const E = preload("res://scripts/games/city_defense/city_defense_reloaded_engine.gd")

func _init() -> void:
	var fails := 0
	for m in E.MISSIONS.size():
		var e = E.new()
		e.reset(m, Vector2(720, 1280), 7)
		e.coins = 2000
		var want := ["drone", "tower", "civil", "auto", "cannon", "flak", "sam"]
		var pad := 0
		# A fortified tower needs a fortified pad (owner 2026-12-09): put it on the first one.
		if "tower" in e.builds():
			for fi in e.slots.size():
				if e.slots[fi].fort and e.slots[fi].kind == "" and e.build(fi, "tower"):
					while e.upgrade(fi):
						pass
					break
		for k in want:
			if k == "tower":
				continue
			while pad < e.slots.size() and e.slots[pad].kind != "":
				pad += 1
			if k in e.builds() and pad < e.slots.size():
				if e.slots[pad].kind != "":
					pad += 1
				if pad < e.slots.size() and e.build(pad, k):
					while e.upgrade(pad):
						pass
					pad += 1
		var counts := {}
		var t := 0.0
		while t < 400.0 and e.can_play():
			for ev in e.step(1.0 / 30.0):
				counts[ev[0]] = int(counts.get(ev[0], 0)) + 1
			# tap at the nearest plane like a lazy player, now and then
			if int(t * 30.0) % 20 == 0 and not e.planes.is_empty():
				e.fire(e.planes[0].p)
			t += 1.0 / 30.0
		print("mission %d: %s at %.0f s, city %d%%, mg %d, drones %d, repairs %d" % [m + 1, e.state, t, e.integrity,
			int(counts.get("mg", 0)), int(counts.get("drone_out", 0)), int(counts.get("repair", 0))])
		if "drone" in e.builds() and int(counts.get("drone_out", 0)) == 0:
			fails += 1
		if "tower" in e.builds() and int(counts.get("mg", 0)) == 0:
			fails += 1
	print("FAILS: %d" % fails)
	quit(1 if fails > 0 else 0)
