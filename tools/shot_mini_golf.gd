extends SceneTree

## Mini Golf (2D) look check (with a window):
##   godot --path . --resolution 450x900 --script res://tools/shot_mini_golf.gd -- <out_dir> [holes...]
## Shoots the Landing, then each hole index given (default 0 9 18 5 22), mid-aim with a pull drawn,
## then the COURSE / ROUND / PLAYERS slides, a scripted 2-player round (prints MP lines), the score card
## and the pause menu. Saves are the real user data: a saved round is put back afterwards.

const SAVE := "user://mini_golf_save.json"
const PREFS := "user://mini_golf_prefs.json"
var kept := {}  # path -> text ("" = there was no file), put back at the end
var out := ""

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "user://shots"
	DirAccess.make_dir_recursive_absolute(out)
	var holes: Array = []
	for i in range(1, args.size()):
		holes.append(int(args[i]))
	if holes.is_empty():
		holes = [0, 9, 18, 5, 22]
	change_scene_to_file("res://scenes/games/mini_golf/mini_golf.tscn")
	_run.call_deferred(holes)

func _wait(secs: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(secs * 1000.0):
		await process_frame

func _shot(name_: String) -> void:
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(out.path_join(name_ + ".png"))
	print("SHOT ", name_)

func _run(holes: Array) -> void:
	# Keep the player's real saved round and choices (tests share the user data).
	for f in [SAVE, PREFS]:
		kept[f] = FileAccess.get_file_as_string(f) if FileAccess.file_exists(f) else ""
	await _wait(1.5)
	var g: Node = current_scene
	await _shot("00_landing")
	for skin in ["classic", "voodoo"]:
		if g.has_method("_set_skin"):
			g._set_skin(skin)
		for idx in holes:
			# Course 4 = all 27 holes, so pos_in_course == hole index.
			g.course = 4
			g.players = 1
			g._restart()
			g.pos_in_course = idx
			g._start_hole_for(0)
			if g.home and g.home.has_method("hide_home"):
				g.home.hide_home()
			elif g.home:
				g.home.visible = false
			g.banner_t = 0.0
			await _wait(0.6)
			await _shot("hole_%02d_%s" % [idx + 1, skin])
	g._set_skin("classic")
	# Menus: the sub-slides and the pause card.
	g.started = false
	g.home.show_home()
	await _wait(0.5)
	for id in ["course", "round", "players"]:
		g.home.go_screen(id)
		await _wait(0.7)
		await _shot("menu_" + id)
		var scr: Node = g.home.find_child(id, true, false)
		for rn in ["DoorsA", "Doors", "Doors2"]:
			var row: Control = scr.get_node_or_null(rn) if scr else null
			if row:
				print("ROW ", id, " ", rn, " ", row.get_rect(), " kids ", row.get_child(0).get_rect())
	g.home.back_screen()
	await _wait(0.4)
	# Pass-and-play: 2 players hole out on two holes, then the card and the next hole.
	g.course = 0
	g._new_game(2)
	g.home.hide_home()
	for hole in 2:
		for p in 2:
			g.engine.strokes = 2 + p
			g.engine.holed = true
			g._finish_hole_for_player()
			await _wait(0.2)
			print("MP hole ", hole, " after p", p, " cur=", g.cur, " card=", g.card.visible, " scores=", g.scores)
		await _shot("mp_card_%d" % hole)
		g._on_card_button()
		await _wait(0.3)
		print("MP next pos=", g.pos_in_course, " cur=", g.cur, " hole=", g.engine.index)
	g._on_pause()
	await _wait(0.6)
	await _shot("pause")
	_restore()
	print("DONE")
	quit(0)

func _restore() -> void:
	for path in kept:
		if str(kept[path]) != "":
			var f := FileAccess.open(path, FileAccess.WRITE)
			f.store_string(kept[path])
			f.close()
		elif FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
