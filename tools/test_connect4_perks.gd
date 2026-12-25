extends SceneTree

## Four in a Row tier perks (2026-12-24): 💡 1 / 5, a game with a hint counts for nothing, disc colours for
## subscribers, the falling disc, save and resume.
##   python tools/solo_run.py "" res://tools/test_connect4_perks.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/connect4/home_kit.gd")

var out := ""
var fails := 0
var g: Control

func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	_run()

func ok(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		print("SOLO FAIL: ", what)

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _shot(n: String, secs := 0.8) -> void:
	await create_timer(secs).timeout
	await _wait(3)
	root.get_texture().get_image().save_png(out.path_join(n + ".png"))
	print("SHOT ", n)

func _stat(k: String) -> int:
	return int(g.info.get_stat(k))

## You (red) line up four in column 0 while the computer's discs go to column 5.
func _win() -> void:
	for i in 4:
		g._on_column_pressed(0)
		g.cpu_timer.stop()
		if g.game_active:
			g.engine.drop(5)
			g._after_move()

func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	await _wait(3)
	TranslationServer.set_locale("es" if "es" in args else "en")
	if "big" in args:
		root.get_node("Settings").set_text_size(99)
	Kit.access_test = 0
	await create_timer(5.0).timeout
	root.get_node("Catalog").store_config = {"enabled": true, "trial_days": 3, "promos": true}
	change_scene_to_file("res://scenes/games/connect4/connect4.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	await _shot("1_landing")
	ok(Kit.helps_left("connect4") == 1, "free: one hint")
	g.home.play_now(g._new_vs_cpu.bind(0))
	await _wait(5)
	g._on_column_pressed(3)
	g.cpu_timer.stop()
	if not "skull" in args:
		ok(g.faller != null and g.faller.visible, "the disc falls")
	await _shot("2_fall", 0.1)
	await create_timer(1.0).timeout
	ok(g.faller == null or not g.faller.visible, "the disc has landed")
	g._reset_board()
	_win()
	ok(_stat("Wins") == 1, "a plain win counts")
	await _shot("3_won", 1.6)
	g._new_vs_cpu(1)
	ok(g._help_move() and g.helped, "hint: a move is played")
	g.cpu_timer.stop()
	g._save_game()
	g.helped = false
	g._load_saved_game()
	g.cpu_timer.stop()
	ok(g.helped, "resume keeps the mark")
	g.engine.reset()
	_win()
	ok(_stat("Wins") == 1 and not g.game_active, "a win with a hint keeps no records")
	await _shot("4_won_hint", 1.6)
	g._new_two_player()
	g.disc_set = 1
	ok(g._discs() == 0, "free: the usual discs")
	Kit.access_test = 1
	ok(Kit.helps_left("connect4") == 5, "subscriber: five hints a day")
	if not "skull" in args:
		ok(g._discs() == 1, "subscriber: candy discs")
	for c in [3, 3, 2, 4, 4, 2, 3]:
		g.engine.drop(c)
	g._render()
	await _shot("5_candy")
	g._on_disc_set(2)
	await _shot("6_sunset")
	Kit.access_test = 0
	g._render()
	g.home.pause()
	await _shot("7_pause")
	g.home._show_options()
	await _shot("8_options")
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)
