extends SceneTree

## Every Archery Master screen at the three window sizes of STANDARDS §8.3, in ONE Godot run (one start
## instead of three; the game's clock is stepped by hand, so nothing waits for real time).
## godot --path . --resolution 405x720 --rendering-method forward_plus --script res://tools/shot_archery_sizes.gd -- <out dir> [sizes] [shots]
##   sizes: phone,side,pc    shots: part of the names below (empty = all)
## Run it on a throwaway APPDATA: it plays the real scene (stats, saved match).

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
	_run(sizes)

func _snap(n: String) -> void:
	if not only.is_empty() and not only.any(func(o): return n.contains(str(o))):
		return
	g.queue_redraw()
	for i in 3:
		await process_frame
	root.get_texture().get_image().save_png(out.path_join("%s_%s.png" % [tag, n]))
	print("SHOT ", tag, " ", n)

func _step(sec: float) -> void:
	for i in int(ceil(sec / 0.05)):
		g._process(0.05)

func _play(level: int, mode: String) -> void:
	g._new_game(level, mode)
	g.title_a = 0.0
	g.home.visible = false
	if g.info and g.info.get("overlay") and g.info.overlay.visible:
		g.info.close()
	g.engine.wind = 2.4
	_step(0.5)   # the bow comes up
	g.aim = Vector2(-0.2, 0.25)
	g._process(0.05)

func _run(sizes: Array) -> void:
	for i in 3:
		await process_frame
	for sz in sizes:
		tag = sz
		DisplayServer.window_set_size(SIZES[sz])
		for i in 6:
			await process_frame
		change_scene_to_file("res://scenes/games/archery/archery.tscn")
		for i in 12:
			await process_frame
		g = current_scene
		if g.info and g.info.get("overlay") and g.info.overlay.visible:
			g.info.close()
		g.set_process(false)
		await _snap("a_landing")
		g.home.go_screen("modes")
		for i in 20:
			await process_frame
		await _snap("b_modes")
		g.home.go_screen("level")
		for i in 20:
			await process_frame
		await _snap("c_level")
		g.home.back_screen()
		g.home.back_screen()
		_play(1, "duel")
		await _snap("d_aim")
		g.state = "draw"
		_step(1.0)
		await _snap("e_draw")
		g._fire(Vector2(-g.engine.drift().x, 0.05))
		for k in 4:
			_step(0.2)
			await _snap("f_fly%d" % (k + 1))
		_step(0.3)
		await _snap("g_hit")
		_step(1.2)
		await _snap("h_back")
		_play(1, "bingo")
		await _snap("i_bingo")
		_play(0, "rush")
		g.engine.rush_tick(25.0)
		g._process(0.05)
		await _snap("j_rush")
		_play(-1, "duel")
		g._fire(Vector2(0.1, 0.1))
		_step(3.0)
		await _snap("k_pass")
		g._on_ready()
		if g.voodoo_on == false:
			g._set_voodoo(true)
			g._process(0.05)
			await _snap("l_skull")
			g._set_voodoo(false)
		g.home.visible = true
		g.review_play()
		g._on_pause()
		for i in 10:
			await process_frame
		await _snap("m_pause")
		paused = false
		_play(1, "duel")
		g.home.pause_overlay.visible = false
		g.engine.score = [48, 41]
		g.engine.winner = 0
		g._game_over()
		_step(2.0)
		await _snap("n_end")
	print("DONE")
	quit()
