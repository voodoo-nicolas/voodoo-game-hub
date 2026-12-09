extends SceneTree

## Water Flow levels with several glasses / two liquids (owner 2026-12-04): each is
## played with the drawn solution below (lines in world units), three different random
## pours, and every glass must fill with its own liquid and none be spoiled.
##   godot --headless --path . --script res://tools/test_water_flow_multi.gd

const E = preload("res://scripts/games/water_flow/water_flow_engine.gd")

## Solutions, in order, for every level from the first one with "glasses".
const SOLUTIONS := [[[[300, 240], [160, 600]], [[300, 240], [440, 600]]], [[[300, 220], [130, 640]], [[300, 220], [470, 450]]], [[[60, 200], [200, 470]], [[275, 600], [410, 720]]], [[[281, 240], [110, 620]], [[319, 240], [490, 620]]], [[[265, 200], [120, 600]], [[335, 200], [480, 600]]], [[[125, 190], [235, 420]], [[430, 250], [510, 420]]], [[[265, 200], [120, 600]], [[335, 200], [480, 600]]], [[[240, 200], [110, 390]], [[360, 200], [490, 600]]], [[[300, 240], [160, 600]], [[300, 240], [440, 450]]], [[[300, 220], [470, 640]], [[300, 220], [130, 450]]], [[[540, 200], [400, 470]], [[325, 600], [190, 720]]], [[[265, 200], [120, 600]], [[335, 200], [480, 600]]], [[[265, 200], [120, 520]], [[335, 200], [480, 520]]], [[[475, 190], [365, 420]], [[170, 250], [90, 420]]], [[[360, 200], [490, 390]], [[240, 200], [110, 600]]], [[[281, 240], [110, 620]], [[319, 240], [490, 620]]], [[[265, 200], [120, 600]], [[335, 200], [480, 600]]]]

func _init() -> void:
	var first := -1
	for i in E.LEVELS.size():
		if E.LEVELS[i].has("glasses"):
			first = i
			break
	var fails := 0
	for k in SOLUTIONS.size():
		var i := first + k
		var worst := INF
		var bad := ""
		for sd in [1, 2, 3]:
			seed(sd)
			var e = E.new()
			e.load_level(i)
			for l in SOLUTIONS[k]:
				var pts := PackedVector2Array()
				for q in l:
					pts.append(Vector2(q[0], q[1]))
				e.add_line(pts)
			e.pour()
			var t := 0.0
			while not e.finished and t < 20.0:
				e.step(1.0 / 30.0)
				t += 1.0 / 30.0
			var fills := []
			for gi in e.glasses().size():
				fills.append("%d%%/%dx" % [int(e.glass_fill(gi) * 100.0), e.count_in_glass(gi, true)])
			worst = minf(worst, e.fill())
			if not e.won:
				bad = " FAIL seed %d %s" % [sd, fills]
		print("level %d: worst fill %d%%%s" % [i + 1, int(worst * 100.0), bad])
		if bad != "":
			fails += 1
	print("FAILS: %d" % fails)
	quit(1 if fails > 0 else 0)
