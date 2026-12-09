extends SceneTree

## City Defense RELOADED fortified rooftops (owner 2026-12-09): bakes every
## mission's skyline and checks each rooftop pad sits on a real roof, above the
## ground pads, apart from the others, inside the screen.
##   godot --headless --path . --script res://tools/test_city_defense_roofs.gd

const E = preload("res://scripts/games/city_defense/city_defense_reloaded_engine.gd")
const B = preload("res://scripts/games/city_defense/city_defense_backdrop.gd")

func _init() -> void:
	var fails := 0
	for sz in [Vector2(720, 1100), Vector2(1280, 620)]:
		for m in E.MISSIONS.size():
			var e = E.new()
			e.reset(m, sz, 3)
			B.bake(m, sz, e.ground)
			e.place_roofs(B.roofs)
			var xs: Array = []
			for i in range(e.n_ground, e.slots.size()):
				var s: Dictionary = e.slots[i]
				var on_roof := false
				for t in B.roofs:
					if (t as Vector2).is_equal_approx(Vector2(s.x, s.y)):
						on_roof = true
				var ok: bool = on_roof and s.y < e.ground - 60.0 and s.x > 20.0 and s.x < sz.x - 20.0
				for x in xs:
					if absf(x - float(s.x)) < 60.0:
						ok = false
				xs.append(float(s.x))
				if not ok:
					fails += 1
					print("BAD m%d %s pad %d at %s (roof %s)" % [m + 1, sz, i, Vector2(s.x, s.y), on_roof])
			print("mission %d %s: %d rooftop pads %s" % [m + 1, sz, e.slots.size() - e.n_ground, xs])
	print("FAILS: %d" % fails)
	quit(1 if fails > 0 else 0)
