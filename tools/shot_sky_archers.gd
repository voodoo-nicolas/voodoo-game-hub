extends SceneTree

## Every Archery Clash 2D screen at the three window sizes of STANDARDS §8.3, in ONE Godot run (clock stepped by hand).
## godot --path . --position 3000,3000 --script res://tools/shot_sky_archers.gd -- <out dir> [sizes: phone,side,pc] [shots] [text scale]
## Run it on a throwaway APPDATA: it plays the real scene (stats, saves). The §19f count is
## `hub.py boxes sky_archers`; this one is for looking.

const SIZES := {"phone": Vector2i(405, 720), "side": Vector2i(1280, 720), "pc": Vector2i(1540, 720)}
var out := ""
var only: Array = []
var tag := ""
var g: Control

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	var sizes: Array = (a[1] as String).split(",") if a.size() > 1 and a[1] != "" else SIZES.keys()
	if a.size() > 2 and a[2] != "":
		only = Array((a[2] as String).split(","))
	_run(sizes, int(a[3]) if a.size() > 3 else -1)

func _want(n: String) -> bool:
	return only.is_empty() or only.any(func(o): return n.contains(str(o)))

func _snap(n: String) -> void:
	if not _want(n):
		return
	g.queue_redraw()
	for i in 3:
		await process_frame
	root.get_texture().get_image().save_png(out.path_join("%s_%s.png" % [tag, n]))
	print("SHOT ", tag, " ", n)

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _step(sec: float) -> void:
	for i in int(ceil(sec / 0.04)):
		g._process(0.04)

func _progress(d: Dictionary) -> void:
	g.progress.data = g.progress.clean(d)

func _run(sizes: Array, text_size: int) -> void:
	await _frames(3)
	var st := root.get_node_or_null("Settings")
	if text_size >= 0 and st:
		st.set_text_size(text_size)
	for sz in sizes:
		tag = sz
		DisplayServer.window_set_size(SIZES[sz])
		await _frames(6)
		change_scene_to_file("res://scenes/games/sky_archers/sky_archers.tscn")
		await _frames(12)
		g = current_scene
		if g == null or g.get("home") == null or g.home._style == null:
			print("FAILED: the scene did not build")
			quit(1)
			return
		if g.cloud:
			g.cloud.queue_free()
			g.cloud = null
		if g.info and g.info.get("overlay") and g.info.overlay.visible:
			g.info.close()
		g.set_process(false)
		g.home._style.on_screen("landing")
		await _snap("a_landing_new")
		_progress({"earned": 21000, "stars": {"1": 3, "2": 2, "3": 3, "4": 1, "5": 2, "6": 3}, "gear": {"armor": 3, "bow": 2, "arm": 1, "heart": 1}})
		g.home._style.on_screen("landing")
		await _snap("b_landing_gear")
		g.home.go_screen("map")
		await _frames(40)
		await _snap("c_map")
		g.home._style._turn(-1)
		await _frames(4)
		await _snap("d_map1")
		g.home._style._turn(3)
		await _frames(4)
		await _snap("e_map4")
		g.home.back_screen()
		g.home.go_screen("armory")
		await _frames(40)
		await _snap("f_armory")
		g.home.back_screen()
		# play
		_progress({})
		g.play_stage(1)
		_step(1.2)
		await _snap("g_intro")
		_step(3.6)
		g.dragging = true
		g.drag_from = g.size * 0.4
		g.drag_to = g.drag_from + Vector2(-110, 45) * g._s()
		await _snap("h_aim")
		g.dragging = false
		_progress({"earned": 9000, "stars": {"1": 3, "2": 2, "3": 3, "4": 1, "5": 2, "6": 3, "7": 1, "8": 1, "9": 1, "10": 1, "11": 1}, "gear": {"armor": 2, "bow": 3}})
		for q in [[7, "i"], [12, "j"], [15, "k"], [20, "l"]]:
			if not _want(q[1] + "_fight"):
				continue
			g.play_stage(q[0])
			if q[1] == "k":
				g.engine.wave_n = 2
				g.engine._fill_wave()
			g.engine.hp = 9999.0
			_step(8.0)
			g.engine.hp = 70.0
			g.shown_hp = 82.0
			g.engine._hit_player({"stuck": 0.0}, "head")
			g.engine.armor.chest = 1
			g.engine._hit_player({"stuck": 0.0}, "body")
			g.engine.fire_player(Vector2(-150, 60), 1)
			_step(0.3)
			await _snap(q[1] + "_fight")
		g.play_stage(7)
		g.engine.coins = 320
		g.engine.armor.helmet = 0
		_step(4.0)
		g.review_supply()
		_step(0.3)
		await _snap("m_supply")
		g._next_wave()
		_step(2.0)
		if g.voodoo_on == false and _want("n_skull"):
			g._set_voodoo(true)
			_step(3.0)
			await _snap("n_skull")
			g._set_voodoo(false)
		g._on_pause()
		await _frames(10)
		await _snap("o_pause")
		paused = false
		g.home.pause_overlay.visible = false
		g.engine.headshots = 1
		g.engine.coins = 640
		g.engine.won = true
		g._won()
		await _wait_card()
		await _snap("p_win")
		g.play_stage(2)
		_step(5.0)
		g.engine.coins = 210
		g.engine.hp = 0.0
		g.engine.over = true
		g._game_over()
		await _wait_card()
		await _snap("q_lose")
		g._close_result()
		g._start_mode("survival")
		_step(1.0)
		await _snap("r_survival")
	print("DONE")
	quit()

func _wait_card() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 2300:
		await process_frame
