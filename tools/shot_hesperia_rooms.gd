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
## Close looks at the 3D hero and villagers (extra argument "people"): an eye-level camera in front of them.
func _eye(g, at: Vector2, dist: float = 3.4) -> void:
	var w = g.game.world3d
	var cam: Camera3D = w.get_node_or_null("Eye")
	if cam == null:
		cam = Camera3D.new()
		cam.name = "Eye"
		cam.fov = 40.0
		w.add_child(cam)
	cam.position = w.to3(at, 1.25) + Vector3(0.6, 0.5, dist)
	cam.look_at(w.to3(at, 1.1))
	cam.make_current()

func _people(g) -> void:
	var WS = load("res://scripts/games/hesperia/world_state.gd")
	WS.add_item("wicker")
	g.game._load_area("b7", Vector2(300, 200))
	await _shot("p_village")
	_eye(g, g.game.player.position)
	await _shot("p_hero")
	g.game.player.sword_t = 0.2
	for i in 5:
		await process_frame
	await _shot("p_swing")
	for area_id in ["b7", "b7_inn", "c7"]:
		g.game._load_area(area_id, Vector2(300, 200))
		var k := 0
		for n in g.game.area.def.get("npcs", []):
			if g.game.area._npc_visible(n) and k < 3:
				var c := Vector2((float(n["x"]) + 0.5) * 16.0, (float(n["y"]) + 0.5) * 16.0)
				g.game.player.position = c + Vector2(20, 6)
				g.game.player.facing = Vector2i(-1, 0)
				_eye(g, c + Vector2(8, 0), 3.0)
				await _shot("p_%s_%s" % [area_id, n["id"]])
				k += 1
	WS.male = true
	WS.hair = "blonde"
	g.game._load_area("d0_r1", Vector2(200, 150))
	await _shot("p_dungeon")
	if OS.get_cmdline_user_args().size() > 2:      # "people bosses": only the two bosses
		g.game._load_area("d0_boss", Vector2(200, 170))
		for i in 40:
			await process_frame
		await _shot("b_crab")
		g.game.world3d.cam.fov = 16.0
		await _shot("b_crab_close")
		g.game._load_area("d1_boss", Vector2(200, 190))
		for i in 60:
			await process_frame
		await _shot("b_hydra")
		var hy = g.game.area.boss_node
		hy.eng.sword_hit(1)
		hy.atk[3] = {"state": "wind", "t": 0.7}
		for i in 20:
			await process_frame
		g.game.world3d.cam.fov = 22.0
		await _shot("b_hydra_close")
		_eye(g, Vector2(float(hy.head_x[2]), hy.base_y + 70.0), 4.5)
		await _shot("b_hydra_eye")
		return
	var seen := {}
	for area_id in ["d0_r1", "d0_r2", "c7", "b6"]:
		g.game._load_area(area_id, Vector2(200, 150))
		for c in g.game.area.get_children():
			if c.get("style") != null and not seen.has(String(c.get("id"))):
				seen[String(c.get("id"))] = true
				g.game.player.position = c.position + Vector2(22, 4)
				g.game.player.invuln = 9.0
				g.game.area.drops.append({"kind": "heart", "pos": c.position + Vector2(-14, 18), "ttl": 9.0})
				g.game.area.drops.append({"kind": "obol", "pos": c.position + Vector2(8, 18), "ttl": 9.0})
				c.set_process(false)
				g.game.world3d.snap()
				g.game.world3d.cam.fov = 13.0
				await _shot("p_mon_" + String(c.get("id")))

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
	if OS.get_cmdline_user_args().size() > 1 and OS.get_cmdline_user_args()[1] == "people":
		await _people(g)
		quit()
		return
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
