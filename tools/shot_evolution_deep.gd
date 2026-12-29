extends SceneTree
## Evolution pictures of the deep's finds (pearl, golden pearl, lure, warm plume, whale fall) at two sizes:
##   python tools/shot_evolution.py <out_dir> [classic|voodoo] res://tools/shot_evolution_deep.gd

const Ev = preload("res://scripts/games/evolution/evolution_engine.gd")

var g
var out := ""

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _close_popups() -> void:
	g._popup_queue.clear()
	g.popup.visible = false
	paused = false

func _find(kind: String, gold: bool) -> Dictionary:
	for cy in range(2, 80):
		for cx in range(-30, 30):
			var st: Dictionary = g.engine.deep_site(cx, cy)
			if not st.is_empty() and st.kind == kind and bool(st.gold) == gold and st.pos.y / 50.0 > 200.0:
				return st
	return {}

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	var skin: String = args[1] if args.size() > 1 else "classic"
	DirAccess.make_dir_recursive_absolute(out)
	set_meta("intro_left_evolution", Time.get_ticks_msec())
	var store := root.get_node_or_null("Store")
	if store != null:
		store.set("_guest_game", "evolution")
	change_scene_to_file("res://scenes/games/evolution/evolution.tscn")
	await _wait(25)
	g = current_scene
	g._set_skin(skin)
	g.prefs["picked"] = true
	g._start_run("normal")
	g.home.visible = false
	paused = false
	await _wait(5)
	_close_popups()
	g.engine.dev_skip_tutorial()
	g.engine.god = true
	g.engine.sight_rank = 4
	for id in ["lens", "cold_tol", "blubber", "pressure_tol", "deep_body", "abyssal"]:
		g.engine.owned[id] = 3
	for size in [3, 6]:
		while g.engine.level() < size:
			g.engine.dev_xp(1.0)
		await _wait(5)
		_close_popups()
		for step in [["pearl", false], ["pearl", true], ["lure", false], ["plume", false], ["fall", false]]:
			var st := _find(str(step[0]), bool(step[1]))
			if st.is_empty():
				print("NONE ", step)
				continue
			g.engine.npcs.clear()
			g.engine.food.clear()
			g.engine.player.pos = st.pos + Vector2(-g.engine.view_r * 0.3, g.engine.view_r * 0.08)
			g.engine._deep_cd = 0.0
			await _wait(4)
			g.engine.player.pos = st.pos + Vector2(-g.engine.view_r * 0.3, g.engine.view_r * 0.08)
			g.engine._populate()
			var t0 := Time.get_ticks_usec()
			for i in 70:
				g.engine.player.pos = st.pos + Vector2(-g.engine.view_r * 0.3, g.engine.view_r * 0.08)
				await process_frame
				if g.popup.visible:
					_close_popups()
			var name := "deep_size%d_%s%s" % [size, step[0], "_gold" if step[1] else ""]
			print("FRAME %s: %.1f ms/frame, r %.1f zoom %.2f" % [name, float(Time.get_ticks_usec() - t0) / 70000.0, float(st.r), g.zoom])
			root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	quit()
