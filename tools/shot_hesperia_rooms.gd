extends SceneTree
## Screenshots of Hesperia houses, rooms, dungeons, the in-game menu tabs and the shop (no prologue, never saves).
##   godot --path . --resolution 1280x720 --script res://tools/shot_hesperia_rooms.gd -- <out_dir>
var out := ""
func _init() -> void:
	out = OS.get_cmdline_user_args()[0]
	_run.call_deferred()
func _shot(name: String) -> void:
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("shot ", name)
func _run() -> void:
	var g = load("res://scenes/games/hesperia/hesperia.tscn").instantiate()
	root.add_child(g)
	for i in 5:
		await process_frame
	g._spawn()
	g.game.ui.close()
	var WS = load("res://scripts/games/hesperia/world_state.gd")
	WS.new_state()
	WS.hero_name = "Ione"
	WS.male = false
	WS.hair = "orange"
	WS.set_flag("prologue_done")
	WS.add_item("gaff")
	WS.add_item("honey", 2)
	WS.add_item("torch")
	WS.start_quest("m01")
	g.game._begin_game()
	g.game._load_area("b7", Vector2(300, 200))
	await _shot("v_village")
	g.game._load_area("b7", Vector2(150, 300))
	await _shot("v_village2")
	g.game._load_area("b7_inn", Vector2(120, 100))
	await _shot("i_inn")
	g.game._load_area("b7_shop", Vector2(120, 100))
	await _shot("i_shop")
	g.game._load_area("d0_r1", Vector2(200, 150))
	await _shot("d_r1")
	g.game._load_area("d1_r1", Vector2(200, 150))
	await _shot("d_d1")
	g.game._load_area("d0_boss", Vector2(200, 170))
	await _shot("d_boss0")
	g.game._load_area("d1_boss", Vector2(200, 190))
	await _shot("d_boss1")
	g.game._load_area("d0_r2", Vector2(200, 150))
	await _shot("d_r2")
	g.game._load_area("c7", Vector2(100, 150))
	await _shot("o_marsh")
	g.game._load_area("b7", Vector2(330, 400))
	await _shot("o_pier")
	g.game.ui.open_menu()
	await _shot("m_items")
	g.game.ui._set_tab("quests")
	await _shot("m_quests")
	g.game.ui._set_tab("options")
	await _shot("m_options")
	g.game.ui.close()
	g.game.ui.open_shop()
	await _shot("m_shop")
	quit()
