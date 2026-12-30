extends SceneTree
## How long each part of Beached's new scenery takes to build (headless): python tools/look_beached2.py - --build
func _initialize() -> void:
	var Land = load("res://scripts/games/beached2/beached2_land.gd")
	var Flora = load("res://scripts/games/beached2/beached2_flora.gd")
	var Shade = load("res://scripts/games/beached2/beached2_shade.gd")
	var World = load("res://scripts/games/beached2/beached2_world.gd")
	var land = Land.new()
	var fl = Flora.new(land.noise_tex())
	var t := [Time.get_ticks_usec()]
	var lap := func(what: String) -> void:
		print("LOOK build %s: %d ms" % [what, (Time.get_ticks_usec() - t[0]) / 1000])
		t[0] = Time.get_ticks_usec()
	for k in 5:
		fl._palm_mesh(k)
	lap.call("5 palms")
	for k in 7:
		fl._plant(k)
	lap.call("7 plants")
	fl.bamboo()
	lap.call("bamboo")
	for k in ["#frond", "#dry_frond", "#kelp", "#shell", "#barrel", "#barrel_open", "#driftwood0", "#driftwood1", "#driftwood2"]:
		fl.piece(k)
	lap.call("pieces")
	for k in 5:
		land.rock_mesh(40 + k, 2)
	lap.call("5 cliffs")
	for k in 30:
		land.rock_mesh(k, 1)
	lap.call("30 rocks")
	land.terrain_mesh(World.ground_h, World.n_of, 60.0)
	lap.call("terrain")
	var sh = Shade.new()
	var things: Array = []
	for i in 30:
		things.append({"p": Vector2(i * 2 - 30, -10), "r": 0.28, "h": 6.0, "kind": i % 5, "top": Vector2(1, 0), "turn": i * 0.7})
	for i in 200:
		things.append({"p": Vector2(i * 0.3 - 30, -14), "r": 0.4, "h": 0.6})
	sh.paint(things, Vector2(0.8, -0.5), 1.0)
	lap.call("shade, first time")
	sh.paint(things, Vector2(0.9, -0.5), 1.0)
	lap.call("shade, again")
	quit()
