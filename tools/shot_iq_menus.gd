extends SceneTree

## Every screen of the IQ Test outside the questions (and the cards over them), without the server:
## a picture and the §19f box count of each. Only its own pictures are written; nothing is saved
## to the player's files because the run gets a throwaway user:// folder (APPDATA, as hub.py boxes).
##
##   godot --path . --resolution 405x720 --script res://tools/shot_iq_menus.gd -- <out_dir> [es] [text size 0-2]

var out := ""
var g
var over := 0

func _initialize() -> void:
	_run.call_deferred()

func _shot(name: String) -> void:
	for i in 25:
		await process_frame
	if g.info:  # the "Achievement unlocked!" banner would hide what is under it
		for c in g.info.find_children("*", "PanelContainer", true, false):
			c.modulate.a = 0.0
			c.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		await process_frame
		await process_frame
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	var n := 0
	var which := ""
	for c in g.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree() or c.is_queued_for_deletion():
			continue
		if g.overlay_layer.get_child_count() > 0 and not g.overlay_layer.is_ancestor_of(c):
			continue
		var sb: StyleBox = null
		if c is Button or c is LineEdit:
			sb = c.get_theme_stylebox("normal")
		elif c is PanelContainer or c is Panel:
			sb = c.get_theme_stylebox("panel")
		if sb is StyleBoxFlat and (sb.draw_center and sb.bg_color.a > 0.08 or sb.border_width_left > 0):
			n += 1
			which += " " + (c.text.left(14).replace("\n", " ") if c is Button else str(c.name)).strip_edges()
	over += int(n > 3)
	var wide := ""
	var vw: float = root.get_visible_rect().size.x
	for c in g.page.find_children("*", "Control", true, false):  # who asks for more than the screen has
		if c.is_visible_in_tree() and c.get_combined_minimum_size().x > vw - 40.0 and c.get_child_count() == 0 and wide.length() < 160:
			wide += "  TOO WIDE %d: %s %s" % [c.get_combined_minimum_size().x, c.get_class(), str(c.get("text")).left(20)]
		elif c is HBoxContainer and c.is_visible_in_tree() and c.get_combined_minimum_size().x > vw - 40.0 and wide.length() < 160:
			wide += "  TOO WIDE ROW %d: %s" % [c.get_combined_minimum_size().x, str(c.get_child(0).get("text")).left(20)]
	for c in g.page.find_children("*", "Label", true, false):
		if c.is_visible_in_tree() and (c.global_position.x < -1.0 or c.global_position.x + c.size.x > vw + 1.0):
			wide = "  OFF SCREEN: " + c.text.left(40)
	print("BOXES %s %d%s%s" % [name, n, "  OVER" if n > 3 else "", wide + "   [" + which.left(110) + " ]"])

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	for i in 3:
		await process_frame
	TranslationServer.set_locale("es" if a.size() > 1 and a[1] == "es" else "en")
	if a.size() > 2 and root.has_node("Settings"):
		root.get_node("Settings").set_text_size(int(a[2]))
	set_meta("intro_left_voodoo_iq", Time.get_ticks_msec())  # no intro film
	change_scene_to_file("res://scenes/games/voodoo_iq/voodoo_iq.tscn")
	for i in 40:
		await process_frame
	g = current_scene
	if g.info:
		g.info.close()
	await _shot("home_all")
	g._pick_scope("SPA")
	await _shot("home_spa")
	g._pick_scope("SPA")
	g._show_options()
	await _shot("options")
	g._show_boards()
	g._on_board(true, 200, {"rows": [{"nick": "Ana", "score": 128.0, "theta": 1.8, "se": 0.3, "verified": true, "country": "AR"}, {"nick": "Leo", "score": 117.0, "theta": 1.1, "se": 0.4, "me": true}], "provisional": [{"nick": "Sol", "theta": 0.4, "se": 0.8, "need_items": 6}]})
	await _shot("records_board")
	g._show_achievements()
	await _shot("records_badges")
	g._show_stats()
	await _shot("records_stats")
	g._show_info(g._show_home)
	await _shot("info")
	g._show_home()
	g._show_cant_start({})
	await _shot("card_sound_off")
	g._close_overlays()
	var secs := {}
	for s in ["LOG", "SPA", "LIN", "NAT", "INT", "EXI"]:
		secs[s] = {"theta": 0.7, "se": 0.5, "n": 12, "hard": 1, "maxd": 7, "acc": 0.66}
	g._show_results({"scope": "ALL", "ranked": false, "secs": secs, "skip": ["MUS", "KIN"], "flags": {}, "composite": {"theta": 0.8, "se": 0.4}})
	await _shot("result_mixed")
	g._show_results({"scope": "LOG", "ranked": true, "dropped": true, "reason": "quit", "secs": {"LOG": secs.LOG}, "flags": {}})
	await _shot("result_dropped")
	g._show_results({"scope": "ALL", "blitz": true, "pts": 21.5, "correct": 24, "wrong": 5, "skipped": 1, "acc": 0.8, "skip": ["MUS"]})
	await _shot("result_blitz")
	# a running test: the cards over the questions, then one question (its boxes are allowed)
	var item := {"gid": "setcount", "sec": "LOG", "seq": 0, "d": 5, "display": {"text": "In a group of 20 people, 9 swim and 8 ski. 3 of them do both.", "q": "How many do neither?"}}
	g._begin_session({"session_id": "x", "mode": "iq", "kind": "normal", "scope": "ALL", "dur_s": 900, "ranked": true, "first_item": item})
	await _shot("card_instructions")
	g._cant_do("LOG")
	await _shot("card_leave_out")
	g._back_from_no_sound()
	g._close_overlays()
	g.paused = false
	g._mount_item()
	g._pause_test()
	await _shot("card_pause")
	g._show_pause_options()
	await _shot("card_pause_options")
	g._resume_test()
	g._confirm_quit()
	await _shot("card_quit")
	g._close_overlays()
	await _shot("question")
	print("DONE screens over budget: %d (the question itself is excluded, owner 2026-12-22)" % over)
	quit()
