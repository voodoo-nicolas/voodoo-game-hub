extends SceneTree

## Makes extra Water Flow levels, kept only when the solver bot in test_water_flow.gd fills the glass with at
## most 70% of the ink. Prints one level per line ("LEVEL {...}") to paste into water_flow_engine.gd LEVELS.
## [2026-12-12] Composed, not scattered (owner: "the obstacles placed are sometimes weird"): every obstacle is a
## shelf fixed to a side wall, a pillar standing on the floor, a funnel or a tube, and the layout lint (no
## wall through a glass, none on a tap) must pass. The first batch (levels 23-44) was random bars in mid air.
##   godot --headless --path . --script res://tools/gen_water_flow.gd

const E = preload("res://scripts/games/water_flow/water_flow_engine.gd")
const Solver = preload("res://tools/test_water_flow.gd")

var r := RandomNumberGenerator.new()

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var want := int(args[1]) if args.size() > 1 else 22   # -- <seed> <how many>
	r.seed = int(args[0]) if args.size() > 0 else 1212
	var made := 0
	var tries := 0
	var solver = Solver.new()
	var fams := ["ledges", "funnel", "pillar", "tube", "ledges", "funnel", "pillar", "tube", "mix"]
	while made < want and tries < 2500:
		tries += 1
		var fam: String = fams[made % fams.size()]
		var lv := _make(fam, made)
		if not _layout_ok(lv):
			continue
		var res: String = solver.solve_spec(lv)
		if res != "":
			made += 1
			print("LEVEL ", JSON.stringify(lv), "  # ", fam, " ", res)
	print("tries ", tries)
	quit()

func _make(fam: String, k: int) -> Dictionary:
	var tx: int = [80, 300, 520][r.randi() % 3]
	var gw := r.randi_range(88, 112)
	var gx := r.randi_range(100, 500)
	var gy := 860
	var walls: Array = []
	var extra := {}
	match fam:
		"ledges":
			var n := 2 + (k / 9)
			var left := r.randf() < 0.5
			for i in n:
				var y := int(lerpf(250.0, 640.0, float(i) / float(n))) + r.randi_range(-20, 20)
				var l := r.randi_range(320, 410)
				var dy := r.randi_range(15, 45)
				walls.append([0, y, l, y + dy] if left else [600, y, 600 - l, y + dy])
				left = not left
		"funnel":
			var h := r.randi_range(110, 150)
			extra["funnels"] = [[r.randi_range(180, 420), r.randi_range(250, 420), r.randi_range(200, 280), r.randi_range(54, 70), h]]
			if r.randf() < 0.5:
				var y := r.randi_range(600, 700)
				var l := r.randi_range(240, 340)
				walls.append([0, y, l, y + 25] if r.randf() < 0.5 else [600, y, 600 - l, y + 25])
		"pillar":
			var px := r.randi_range(200, 400)
			extra["tubes"] = [[px, 864 - r.randi_range(240, 360), 864, r.randi_range(40, 56)]]
			if r.randf() < 0.5:
				var y := r.randi_range(280, 420)
				var l := r.randi_range(300, 400)
				walls.append([0, y, l, y + 30] if tx > 300 else [600, y, 600 - l, y + 30])
		"tube":
			var y0 := r.randi_range(250, 380)
			extra["tubes"] = [[r.randi_range(180, 420), y0, y0 + r.randi_range(180, 280), r.randi_range(60, 74)]]
			if r.randf() < 0.6:
				var y := r.randi_range(600, 720)
				var l := r.randi_range(260, 360)
				walls.append([0, y, l, y + 30] if r.randf() < 0.5 else [600, y, 600 - l, y + 30])
		"mix":
			var h := r.randi_range(110, 140)
			extra["funnels"] = [[r.randi_range(200, 400), r.randi_range(240, 330), r.randi_range(210, 270), 60, h]]
			extra["tubes"] = [[r.randi_range(120, 480), 864 - r.randi_range(180, 260), 864, 46]]
	if r.randf() < 0.3:   # the glass on a shelf fixed to the wall
		gy = r.randi_range(560, 720)
		if gx < 300:
			walls.append([0, gy, gx + gw / 2 + 30, gy])
		else:
			walls.append([600, gy, gx - gw / 2 - 30, gy])
	var need := snappedf(minf(0.3, (gw / 14.0) * 120.0 / 14.0 * 0.42 / 160.0), 0.01)
	var lv := {"tap": [tx, 90], "glass": [gx, gy, gw, 120], "walls": walls, "need": need, "ink": 1000}
	lv.merge(extra)
	return lv

## No wall, tube or funnel through the glass or on the tap, and room round the glass mouth.
func _layout_ok(lv: Dictionary) -> bool:
	var e = Solver.Custom.new()
	e.lv = lv
	e.load_level(0)
	var g: Array = lv.glass
	var rect := Rect2(float(g[0]) - float(g[2]) / 2.0 - 30.0, float(g[1]) - float(g[3]) - 30.0, float(g[2]) + 60.0, float(g[3]) + 30.0)
	for w in e.walls():
		var a := Vector2(w[0], w[1])
		var b := Vector2(w[2], w[3])
		if absf(a.y - float(g[1])) <= 3.0 and absf(b.y - float(g[1])) <= 3.0:
			if rect.has_point(Vector2(minf(a.x, b.x), a.y)) and rect.has_point(Vector2(maxf(a.x, b.x), a.y)):
				return false   # a shelf that ends inside the glass
			continue
		if _seg_in_rect(a, b, rect):
			return false
		if Geometry2D.get_closest_point_to_segment(Vector2(lv.tap[0], lv.tap[1]), a, b).distance_to(Vector2(lv.tap[0], lv.tap[1])) < 70.0:
			return false
	# the structures keep apart (the two sides of one tube or funnel start at the same height)
	var ws: Array = e.walls()
	for i in ws.size():
		for j in range(i + 1, ws.size()):
			var d := _seg_dist(Vector2(ws[i][0], ws[i][1]), Vector2(ws[i][2], ws[i][3]), Vector2(ws[j][0], ws[j][1]), Vector2(ws[j][2], ws[j][3]))
			var same_piece: bool = int(ws[i][4]) != 0 and int(ws[i][4]) == int(ws[j][4]) and absf(float(ws[i][1]) - float(ws[j][1])) < 1.0
			if d < 60.0 and not same_piece:
				return false
	return true

func _seg_in_rect(a: Vector2, b: Vector2, rc: Rect2) -> bool:
	if rc.has_point(a) or rc.has_point(b):
		return true
	var c := [rc.position, rc.position + Vector2(rc.size.x, 0), rc.end, rc.position + Vector2(0, rc.size.y)]
	for k in 4:
		if Geometry2D.segment_intersects_segment(a, b, c[k], c[(k + 1) % 4]) != null:
			return true
	return false

func _seg_dist(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> float:
	if Geometry2D.segment_intersects_segment(a, b, c, d) != null:
		return 0.0
	return minf(minf(Geometry2D.get_closest_point_to_segment(a, c, d).distance_to(a), Geometry2D.get_closest_point_to_segment(b, c, d).distance_to(b)),
		minf(Geometry2D.get_closest_point_to_segment(c, a, b).distance_to(c), Geometry2D.get_closest_point_to_segment(d, a, b).distance_to(d)))
