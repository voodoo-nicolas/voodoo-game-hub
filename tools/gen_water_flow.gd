extends SceneTree

## Makes extra Water Flow levels: random tap / glass / walls, kept only when the
## solver bot in test_water_flow.gd fills the glass with at most 70% of the ink.
## Prints one level per line ("LEVEL {...}") to paste into water_flow_engine.gd LEVELS.
##   godot --headless --path . --script res://tools/gen_water_flow.gd

const E = preload("res://scripts/games/water_flow/water_flow_engine.gd")
const Solver = preload("res://tools/test_water_flow.gd")

func _init() -> void:
	var want := 22
	var r := RandomNumberGenerator.new()
	r.seed = 2611
	var made := 0
	var tries := 0
	var solver = Solver.new()
	while made < want and tries < 400:
		tries += 1
		var tx: int = [80, 300, 520][r.randi() % 3]
		var gx := r.randi_range(90, 510)
		var gy := r.randi_range(520, 860) if r.randf() < 0.4 else 860
		var gw := r.randi_range(85, 115)
		var gh := 120
		var walls: Array = []
		for k in r.randi_range(2, 4):
			var y := r.randi_range(220, 760)
			if r.randf() < 0.65:
				var x0 := r.randi_range(0, 380)
				var x1 := mini(600, x0 + r.randi_range(150, 330))
				walls.append([x0, y, x1, y + r.randi_range(-60, 60)])
			else:
				var x := r.randi_range(150, 450)
				walls.append([x, y - r.randi_range(100, 260), x, y])
		var cap := snappedf(minf(0.3, (gw / 14.0) * (gh / 14.0) * 0.42 / 160.0), 0.01)
		var lv := {"tap": [tx, 90], "glass": [gx, gy, gw, gh], "walls": walls, "need": cap, "ink": 1300}
		var res: String = solver.solve_spec(lv)
		if res != "":
			made += 1
			print("LEVEL ", JSON.stringify(lv), "  # ", res)
	quit()
