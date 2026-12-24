extends SceneTree

## Five Letters tier perks (2026-12-24): word of the day (free) and its archive (subscribers), Expert (subscribers),
## 💡 1 / 5, words with a hint keep no records.
##   python tools/solo_run.py "" res://tools/test_wordle_perks.gd <out_dir> [es big skull] --timeout 200
## Pictures of every screen go to <out_dir>. Prints "SOLO OK" or "SOLO FAIL: ...".

const Kit = preload("res://scripts/games/wordle/home_kit.gd")
const Daily = preload("res://scripts/games/wordle/wordle_daily.gd")
const Engine2 = preload("res://scripts/games/wordle/wordle_engine.gd")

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

func _shot(n: String) -> void:
	await create_timer(0.8).timeout
	await _wait(3)
	root.get_texture().get_image().save_png(out.path_join(n + ".png"))
	print("SHOT ", n)

func _guess(w: String) -> void:
	g.current = w
	g._submit()

func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	await _wait(3)
	var es: bool = "es" in args
	TranslationServer.set_locale("es" if es else "en")
	if "big" in args:
		root.get_node("Settings").set_text_size(99)
	Kit.access_test = 0
	await create_timer(5.0).timeout
	root.get_node("Catalog").store_config = {"enabled": true, "trial_days": 3, "promos": true}
	# the words themselves: no repeats in a whole round, the same every time
	for list: Array in [Engine2.ANSWERS, Engine2.ANSWERS_ES]:
		var start: int = (20446 / list.size() + 1) * list.size()   # the first day of a new round
		var seen := {}
		for i in list.size():
			seen[Daily.word(Time.get_date_string_from_unix_time((start + i) * 86400), list)] = true
		ok(seen.size() == list.size(), "a round of days uses every word once (%d of %d)" % [seen.size(), list.size()])
	ok(Daily.word("2026-12-24", Engine2.ANSWERS) == Daily.word("2026-12-24", Engine2.ANSWERS), "same date, same word")
	for es2 in [false, true]:   # the lists were one long "word" on a Windows checkout: every guess refused
		var e = Engine2.new()
		e.spanish = es2
		for w: String in (Engine2.ANSWERS_ES if es2 else Engine2.ANSWERS):
			ok(e.is_valid_guess(w), "the answer %s is accepted as a guess" % w)
		ok(not e.is_valid_guess("QQQQQ"), "no word: refused")
	change_scene_to_file("res://scenes/games/wordle/wordle.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	var words: Array = Engine2.ANSWERS_ES if es else Engine2.ANSWERS
	var a: String = "PLATO" if es else "PLANT"
	var b: String = "PLAYA" if es else "PLANE"
	var c: String = "GRUPO" if es else "GROUP"
	await _shot("1_landing")
	ok(Kit.helps_left("wordle") == 1, "free: one hint")
	# normal word, a win
	g.home.play_now(g._new_word.bind(false))
	g.engine.reset(a)
	_guess(c)
	_guess(b)
	await _shot("2_play")
	_guess(a)
	ok(g.stats.wins == 1 and g.stats.played == 1, "a normal win counts")
	await _shot("3_won")
	# with a hint
	g._new_word(false)
	g.engine.reset(a)
	ok(g._help_letter() and g.helped, "hint given")
	_guess(a)
	ok(g.stats.wins == 1 and g.stats.played == 1, "a win with a hint keeps no records")
	await _shot("4_won_hint")
	# today's word: free
	g.home.go_home()   # loads the scene anew
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	g._open_days()
	await _shot("5_days_free")
	g._play_day(Daily.date())
	await _wait(5)
	var w: String = Daily.word(Daily.date(), words)
	ok(g.engine.answer == w and g.daily_day != "", "today's word is dealt to a free player")
	_guess(c if c != w else b)
	g._save_game()
	g._new_word(false)
	g._start_day(Daily.date())
	ok(g.engine.guesses.size() == 1, "today's half-done word is kept while another word is played")
	_guess(w)
	ok(Daily.result(Daily.date(), es) == 2 and g.stats.wins == 2, "today's word solved counts once")
	await _shot("6_today_won")
	g._play_day(Daily.date(3))
	await _wait(3)
	ok(g.daily_day != Daily.date(3), "free: past days are closed")
	await _shot("7_offer")
	# Expert
	g._new_expert()
	await _wait(3)
	ok(not g.expert, "free: Expert is closed")
	Kit.access_test = 1
	paused = false   # the offer card is still up and holds the pause
	change_scene_to_file("res://scenes/games/wordle/wordle.tscn")
	await _wait(25)
	g = current_scene
	if "skull" in args:
		g._set_skin("voodoo")
	ok(Kit.helps_left("wordle") == 5, "subscriber: five hints a day")
	g._open_days()
	await _shot("8_days_sub")
	g._play_day(Daily.date(3))
	await _wait(3)
	var w3: String = Daily.word(Daily.date(3), words)
	ok(g.engine.answer == w3, "subscriber: a past day is dealt")
	var wins: int = g.stats.wins
	_guess(w3)
	ok(Daily.result(Daily.date(3), es) == 1 and g.stats.wins == wins, "a past day is ticked off, no shared record")
	g._new_expert()
	await _wait(3)
	ok(g.expert and g.engine.tries == 5, "subscriber: Expert, five tries")
	g.engine.reset(a)
	_guess(b)
	_guess(c)
	ok(g.engine.guesses.size() == 1 and g.message_label.text != "", "Expert: a word that drops a clue is refused")
	await _shot("9_expert")
	g._save_game()
	g._new_word(false)
	g.expert = false
	g._new_expert()
	g.engine.reset(a)
	_guess(b)
	g._save_game()
	g.expert = false
	g._load_saved_game()
	ok(g.expert and g.engine.tries == 5 and g.engine.guesses.size() == 1, "Expert is kept by Resume")
	_guess(a)
	ok(g.stats.wins == wins and int(g.info.get_stat("Expert wins")) == 1, "Expert has its own counter")
	for k in 6:
		await create_timer(0.3).timeout
	ok(g.result_dialog.visible, "the result card shows")
	await _shot("a_expert_won")
	g._new_word(false)
	g.home.pause()
	await _shot("b_pause")
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)
