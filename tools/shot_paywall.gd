extends SceneTree

## Pictures of the hub's subscription card (scripts/common/paywall.gd), EN + ES, signed out / in /
## member, over the hub. Run on a hidden desktop with a throwaway player:
##   python tools/solo_run.py "" res://tools/shot_paywall.gd <out_dir> --size 720x1280

var out := ""

func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	_run()

func _run() -> void:
	await process_frame
	var store = root.get_node("Store")
	var catalog = root.get_node("Catalog")
	var auth = root.get_node("Auth")
	change_scene_to_file("res://scenes/hub/hub.tscn")
	await create_timer(4.0).timeout
	catalog.store_config = {"enabled": true, "trial_days": 3, "promos": true}
	for id in ["geometry_wars", "wolf_pack", "beached2", "death", "ink_ninja", "runner2", "creation", "evolution", "voodoo_iq", "trace_it", "hue_hunt", "road_rage"]:
		catalog.get_game(id)["tier"] = "standalone"
	var game: Dictionary = catalog.get_game("ink_ninja")
	var member := [{"kind": "hub", "product_id": "comp", "state": "active", "expires": null}]
	for lang in ["en", "es"]:
		TranslationServer.set_locale(lang)
		for shot in [["out_game", false, [], game], ["in_game", true, [], game], ["in_hub", true, [], {}], ["member", true, member, {}]]:
			auth.access_token = "x" if shot[1] else ""
			auth.user_id = "x" if shot[1] else ""
			store.status = {"now": int(Time.get_unix_time_from_system()), "fetched": int(Time.get_unix_time_from_system()), "trials": {}, "entitlements": shot[2]}
			var pw = load("res://scripts/common/paywall.gd").new(shot[3], Callable())
			current_scene.add_child(pw)
			await create_timer(0.5).timeout
			await RenderingServer.frame_post_draw
			var path := "%s/%s_%s.png" % [out, lang, shot[0]]
			root.get_texture().get_image().save_png(path)
			print("SHOT ", path, " full=", store.full_count(), " games=", store.game_count())
			pw.queue_free()
			await process_frame
	auth.access_token = ""
	auth.user_id = ""
	quit()
