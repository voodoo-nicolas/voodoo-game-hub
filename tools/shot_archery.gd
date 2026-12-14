extends SceneTree

## Screenshots of Archery Master's modes (owner 2026-12-05 additions) for a look check.
## godot --path . --resolution 720x1560 --script res://tools/shot_archery.gd -- <out dir>
## Plays the real scene: adds to this PC's Archery stats.

var out := "user://"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	_run()

func _snap(name: String) -> void:
	await process_frame
	await process_frame
	var img := root.get_texture().get_image()
	img.save_png(out.path_join(name + ".png"))
	print("shot ", name)

func _run() -> void:
	var scene: Control = load("res://scenes/games/archery/archery.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	# Duel at 18 m, aiming.
	scene._new_game(1, "duel")
	scene.title_a = 0.0
	scene.home.visible = false
	scene._process(0.05)
	await _snap("duel_18m")
	# Gold pop in the zoom.
	scene._fire(Vector2(-scene.engine.drift().x, 0))
	for i in 24:
		scene._process(0.05)
	await _snap("duel_gold")
	# Bingo, a few shots in.
	scene._new_game(1, "bingo")
	scene.title_a = 0.0
	scene.home.visible = false
	for k in 3000:
		if scene.state == "idle":
			if scene.engine.shots[0].size() >= 2:
				break
			scene._fire(scene.engine.ring_point(scene.engine.bingo_want(0)) - scene.engine.drift())
		scene._process(0.05)
	await _snap("bingo")
	# Rush at 25 s with the bonus target out.
	scene._new_game(0, "rush")
	scene.title_a = 0.0
	scene.home.visible = false
	scene.engine.rush_tick(25.0)
	scene._process(0.05)
	await _snap("rush")
	# Visual pass (2026-12-14): an arrow mid-flight, the hit, the pass cover, the end, Skull mode.
	scene._new_game(1, "duel")
	scene.title_a = 0.0
	scene.home.visible = false
	scene._fire(Vector2(0.2, -0.1))
	for i in 9:
		scene._process(0.05)
	await _snap("duel_flight")
	for i in 11:
		scene._process(0.02)
	await _snap("duel_hit")
	scene._new_game(-1, "duel")
	scene.title_a = 0.0
	scene._fire(Vector2(0.1, 0.1))
	for i in 60:
		scene._process(0.05)
	await _snap("two_pass")
	scene._on_ready()
	scene._set_voodoo(true)
	scene._process(0.05)
	await _snap("skull_aim")
	scene._set_voodoo(false)
	scene._new_game(0, "duel")
	scene.title_a = 0.0
	for k in 6000:
		if scene.state == "end":
			break
		if scene.state == "idle":
			scene._fire(Vector2(-scene.engine.drift().x, 0))
		scene._process(0.05)
	for i in 30:
		scene._process(0.05)
	await _snap("end_win")
	quit()
