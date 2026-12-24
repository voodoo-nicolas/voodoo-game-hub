extends SceneTree
## Sniper Shot: opens any screen or moment and saves pictures.
##   godot --path . --audio-driver Dummy --resolution 420x746 --script res://tools/shot_sniper_shot.gd -- <out dir> steps...
## Steps: <n> = wait n frames; :name = save name.png; anything else = an expression on the game ("home.go_screen('shop')").
## SS_ES=1 Spanish, SS_SCALE=2 biggest text, SS_SKIN=voodoo, SS_COINS=9999 play money (throwaway saves only!).

func _initialize() -> void:
	_run(OS.get_cmdline_user_args())

func _run(a: Array) -> void:
	for i in 5:
		await process_frame
	if OS.get_environment("SS_ES") == "1":
		TranslationServer.set_locale("es")
	var st = root.get_node_or_null("/root/Settings")
	if OS.get_environment("SS_SCALE") != "" and st:
		st.set_text_size(int(OS.get_environment("SS_SCALE")))
	change_scene_to_file("res://scenes/games/sniper_shot/sniper_shot.tscn")
	for i in 30:
		await process_frame
	var g = current_scene
	if OS.get_environment("SS_COINS") != "":
		g.progress.earn(int(OS.get_environment("SS_COINS")))
	if OS.get_environment("SS_SKIN") != "":
		g._set_skin(OS.get_environment("SS_SKIN"))
	for s in a.slice(1):
		if str(s).is_valid_int():
			for i in int(s):
				await process_frame
		elif str(s) == "fps":
			print("FPS ", Engine.get_frames_per_second(), " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		elif str(s).begins_with(":"):
			await process_frame
			root.get_texture().get_image().save_png(str(a[0]).path_join(str(s).substr(1) + ".png"))
		else:
			var e := Expression.new()
			if e.parse(str(s), ["info"]) != OK:
				print("STEP FAILED parse ", s)
				continue
			var v = e.execute([g.info], g)
			if e.has_execute_failed():
				print("STEP FAILED ", s)
			elif v != null:
				print(s, " = ", v)
	print("DONE")
	quit()
