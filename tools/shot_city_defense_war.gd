extends SceneTree

## City Defense RELOADED: the new enemies, bosses and skylines (missions 7-12, owner 2026-12-30), one picture each,
## plus the mission list. Real scene, throwaway APPDATA:
##   python tools/solo_run.py "" res://tools/shot_city_defense_war.gd <out_dir> [es] [phone] --size 1540x720 --timeout 120

const KINDS := ["jammer", "ironclad", "ace", "diver", "hive"]
var g: Control
var out := ""

func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	_run()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _snap(n: String) -> void:
	await _frames(3)
	root.get_texture().get_image().save_png(out.path_join(n + ".png"))
	print("SHOT ", n)

func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	await _frames(3)
	TranslationServer.set_locale("es" if "es" in args else "en")
	if "phone" in args:
		DisplayServer.window_set_size(Vector2i(405, 720))
		await _frames(6)
	set_meta("intro_left_city_defense", Time.get_ticks_msec() + 1000000000)   # no intro film
	change_scene_to_file("res://scenes/games/city_defense/city_defense.tscn")
	await _frames(25)
	g = current_scene
	g.review_missions()
	await _frames(20)
	await _snap("list_1")
	g._review = true
	for b in root.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text.ends_with("7-12"):
			b.button_pressed = true
			b.pressed.emit()
	await _frames(10)
	await _snap("list_2")
	g.home._close_overlays()
	for m in range(6, 12):
		g.home.play_now(g._start_reloaded.bind(m))
		await _frames(6)
		var e = g.rl.engine
		e.coins = 4000
		for i in e.slots.size():
			e.build(i, ["cannon", "auto", "flak", "sam", "drone"][i % 5] if i < e.n_ground else "tower")
		e.wave = e.waves()
		e.go()
		g.rl._process(0.02)      # the boss flies in
		var b = e.boss_ref
		b.p.x = e.size.x * 0.52
		b.wob = 0.0
		b.t = 9.0
		var at := 0.12
		for k in KINDS:
			var p = e._make_plane(k, Vector2(e.size.x * at, e.ground * (0.12 if k != "ace" else 0.5)), 1, false)
			p.t = 6.0
			at += 0.2 if at < 0.3 else 0.16
			if k == "diver":
				p.p.y = e.ground * 0.45
				p.dive = e._dive_target()
		for i in 5:
			g.rl._process(0.05)
		g.rl.banner = ""
		if m == 6:
			g.rl._show_banner("⚠ " + g.tr("Jammer") + "\n" + g.tr("It silences automatic guns. Shoot it yourself!"), 9.0)
		g.rl.set_process(false)
		g.rl.field.queue_redraw()
		await _snap("m%d" % (m + 1))
		g.rl.set_process(true)
	print("SOLO OK")
	quit()
