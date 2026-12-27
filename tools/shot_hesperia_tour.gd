extends SceneTree
## Hesperia picture tour: the Landing, the hero slides, one screenshot per area of the slice (overworld,
## interiors, dungeons, bosses), a talk, the in-game menu tabs and the shop.
## Run it on a hidden desktop with a throwaway APPDATA (never the owner's signed-in folder):
##   godot --path . --audio-driver Dummy --rendering-method forward_plus --resolution 1280x720 --script res://tools/shot_hesperia_tour.gd -- <out_dir> [female] [es] [big]
## "big" = text size 1.4.

var out := "user://shots_hesperia_tour"
const SPOTS := [
	["b7", Vector2(256, 300), "cove_village"], ["b7", Vector2(120, 380), "cove_shore"], ["b7", Vector2(400, 120), "cove_north"],
	["b7", Vector2(90, 220), "cove_west"],
	["b6", Vector2(256, 200), "cliffs"], ["b6", Vector2(256, 380), "cliffs_south"], ["b6", Vector2(110, 100), "cliffs_nw"],
	["c7", Vector2(200, 200), "marsh"], ["c7", Vector2(150, 330), "marsh_south"], ["c7", Vector2(400, 110), "marsh_sanctum"],
	["b7_inn", Vector2(120, 110), "inn"], ["b7_shop", Vector2(120, 110), "shop"],
	["d0_r1", Vector2(200, 180), "gull_cave"], ["d0_r2", Vector2(200, 120), "gull_cave_2"], ["d0_boss", Vector2(200, 160), "crab_lair"],
	["d1_r1", Vector2(200, 180), "sanctum"], ["d1_r2", Vector2(200, 120), "sanctum_2"], ["d1_boss", Vector2(200, 170), "hydra"],
	["b6", Vector2(392, 90), "cliffs_trial_door"], ["t0", Vector2(200, 150), "trial"], ["b7", Vector2(90, 60), "cove_secret"],
]

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()

func _shot(name: String, frames: int = 14) -> void:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("shot ", name)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if FileAccess.file_exists("user://auth_session.json"):
		print("ERROR: signed-in user folder; run with a throwaway APPDATA")
		quit(1)
		return
	if args.has("es"):
		TranslationServer.set_locale("es")
	var WS = load("res://scripts/games/hesperia/world_state.gd")
	var Prefs = load("res://scripts/games/hesperia/game/prefs.gd")
	var g = load("res://scenes/games/hesperia/hesperia.tscn").instantiate()
	root.add_child(g)
	await _shot("0_landing", 60)
	g.new_journey()
	await _shot("1_hero_slide", 30)
	var c = g.get_node("HesperiaCreate")
	c._next()
	await _shot("1b_name_slide", 40)
	g._on_hero_done("Ione", not args.has("female"), "brown", c)
	if args.has("big"):
		Prefs.text_scale = 1.4
		g.game._on_prefs_changed()
	await _shot("2_prologue", 60)
	g.game.ui.close()
	g.game.prologue_running = false
	g.game.area.fire_overlay = false
	g.game.player.cant_die = false
	WS.set_flag("prologue_done")
	WS.add_item("gaff")
	WS.add_item("torch")
	WS.add_item("wicker")
	WS.add_item("honey", 2)
	WS.start_quest("s02")
	for s in SPOTS:
		g.game._load_area(s[0], s[1])
		g.game.ui.close()
		await _shot("a_" + s[2], 24)
	g.game._load_area("b7", Vector2(270, 330))
	g.game.ui.start_dialogue("iolaus")
	await _shot("t_talk", 70)
	g.game.ui.close()
	for tab in ["items", "quests", "map", "options"]:
		g.game.ui.tab = tab
		g.game.ui.open_menu()
		await _shot("m_" + tab, 20)
		g.game.ui.close()
	g.game.ui.open_shop()
	await _shot("m_shop", 20)
	g.game.ui.close()
	g.home.pause()
	await _shot("p_pause", 30)
	quit()
