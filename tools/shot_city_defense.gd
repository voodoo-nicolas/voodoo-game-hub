extends SceneTree

## Every City Defense screen at the three window sizes of STANDARDS §8.3, in ONE Godot run.
## godot --path . --rendering-method forward_plus --position 3000,3000 --script res://tools/shot_city_defense.gd -- <out dir> [sizes: phone,side,pc] [text size 0|2] [skin classic|voodoo] [lang en|es]
## Run it on a throwaway APPDATA: it plays the real scene (stats, saves). The §19f count is
## `hub.py boxes city_defense`; this one is for looking. Ends with a save / resume check of both modes.

const SIZES := {"phone": Vector2i(405, 720), "side": Vector2i(1280, 720), "pc": Vector2i(1540, 720)}
const SCENE := "res://scenes/games/city_defense/city_defense.tscn"
var out := ""
var tag := ""
var g: Control
var bad := 0

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	var sizes: Array = (a[1] as String).split(",") if a.size() > 1 and a[1] != "" else SIZES.keys()
	_run(sizes, int(a[2]) if a.size() > 2 else 0, a[3] if a.size() > 3 else "classic", a[4] if a.size() > 4 else "en")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _snap(n: String, wait: int = 14) -> void:
	await _frames(wait)
	root.get_texture().get_image().save_png(out.path_join("%s_%s.png" % [tag, n]))
	print("SHOT ", tag, " ", n)

func _open() -> void:
	set_meta("intro_left_city_defense", Time.get_ticks_msec() + 1000000000)   # no intro film
	paused = false
	change_scene_to_file(SCENE)
	await _frames(14)
	g = current_scene
	if g.cloud:
		g.cloud.queue_free()   # never the owner's account
		g.cloud = null
	if g.info and g.info.get("overlay") and g.info.overlay.visible:
		g.info.close()

## Runs the battle by hand: `sec` seconds of play, a shell at the lowest threat now and then.
func _play(sec: float) -> void:
	for i in int(sec / 0.05):
		if i % 12 == 0 and not g.rl.engine.planes.is_empty():
			g.rl.engine.fire(g.rl.engine.planes[0].p)
		g.rl._process(0.05)

func _check(what: String, ok: bool) -> void:
	print("  ok   " if ok else "  FAIL ", what)
	bad += 0 if ok else 1

func _run(sizes: Array, text_size: int, skin: String, lang: String) -> void:
	await _frames(3)
	var st := root.get_node_or_null("Settings")
	if st:
		st.set_text_size(text_size)
	if lang != "en":
		TranslationServer.set_locale(lang)
	for sz in sizes:
		tag = sz
		DisplayServer.window_set_size(SIZES[sz])
		await _frames(6)
		await _open()
		if skin == "voodoo":
			g.home._on_skin_pick(1)
		await _snap("a_landing", 40)
		g.review_missions()
		await _snap("b_missions")
		g.home._close_overlays()
		g.review_play()
		await _snap("c_break")
		g.review_pad()
		await _snap("d_pad")
		g.review_roof()
		await _snap("e_roof")
		g.review_upgrade()
		await _snap("f_upgrade")
		g.review_wave()
		await _frames(2)
		_play(7.0)
		await _snap("g_wave", 3)
		g.home.pause()
		await _snap("h_pause")
		g.home.resume_play()
		g.review_win()
		await _snap("i_win", 60)
		g.review_lose()
		await _snap("j_lose", 60)
		await _open()
		g.review_classic()
		await _snap("k_classic", 90)
		g.home.pause()
		await _snap("l_classic_pause")
		g.home.resume_play()
		g.review_over()
		await _snap("m_over", 60)
	await _saves()
	print("DONE bad=", bad)
	quit(1 if bad else 0)

func _saves() -> void:
	SaveCheck.wipe()
	await _open()
	g._new_classic()
	g.engine.score = 1234
	g._save_game()
	await _open()
	_check("Classic save: Resume shows its score", "1234" in g._resume_text())
	g.home.play_now(g._start_reloaded.bind(1))
	g.rl.engine.build(0, "cannon")
	g.rl.engine.go()
	g.rl._process(0.05)
	g.rl.engine.coins = 7
	_play(4.0)
	g._save_game()
	await _open()
	_check("RELOADED save: Resume names the mission (" + g._resume_text() + ")", g.tr("Mission %d") % 2 in g._resume_text())
	g.home._on_resume()
	var e = g.rl.engine
	_check("back in the build break of wave 1 with the cannon and 40 coins", g.reloaded and e.state == "prep" and e.wave == 0 and e.coins == 40 and e.slots[0].kind == "cannon")
	var t0: float = e.prep_t
	g.rl._open_panel(1)
	for i in 40:
		g.rl._process(0.05)
	_check("the clock waits while a pad is open", is_equal_approx(e.prep_t, t0))
	g.rl.panel.visible = false
	e.integrity = 0
	g.rl._process(0.05)
	await _frames(3)
	_check("lost: one result card, RELOADED save gone, Classic save kept", g.rl.end_dialog != null and "1234" in g._resume_text())
	await _open()
	g.home._on_resume()
	_check("Resume then opens Classic", not g.reloaded and g.started and g.engine.score == 1234)
	g._game_over()
	_check("game over: no save left", g._resume_text() == "")

class SaveCheck:
	static func wipe() -> void:
		DirAccess.remove_absolute("user://city_defense_save.json")
