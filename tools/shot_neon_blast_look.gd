extends SceneTree
## Neon Blast look check (visual overhaul 2026-12-14): carousel menus, busy play with the glow layer,
## a bomb, pause, result card, campaign map. Fixed 60 fps so waits are game seconds:
##   godot --path . --fixed-fps 60 --resolution 1170x540 --script res://tools/shot_neon_blast_look.gd -- <out_dir> [locale]
## Starts games: back up user://geometry_wars_* first (shares the real saves).

const Bot = preload("res://tools/test_neon_blast_bot.gd")

var g
var out := ""
var bot

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _shot(name: String, frames: int = 12) -> void:
	await _wait(frames)
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("SHOT ", name)

func _play_bot(game) -> Dictionary:
	return bot._bot(game)

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	var loc := args[1] if args.size() > 1 else "en"
	TranslationServer.set_locale(loc)
	bot = Bot.new()
	DirAccess.make_dir_recursive_absolute(out)
	await _wait(3)
	set_meta("intro_left_geometry_wars", Time.get_ticks_msec() + 1000000000)  # skip the intro film
	change_scene_to_file("res://scenes/games/geometry_wars/geometry_wars.tscn")
	await _wait(40)
	g = current_scene
	TranslationServer.set_locale(loc)
	g.propagate_notification(Node.NOTIFICATION_TRANSLATION_CHANGED)
	await _shot("00_landing", 60)
	g.home.go_screen("modes")
	await _shot("01_modes", 50)
	g.home.go_screen("challenges")
	await _shot("02_challenges", 50)
	g.home.go_screen("landing")
	g._set_skin("voodoo")
	g.autopilot = _play_bot
	g._start_mode("evolved")
	g.home.hide_home()
	paused = false
	await _shot("03_play_open", 8)
	await _shot("04_play_start", 110)
	await _shot("05_play_busy_voodoo", 60 * 35)
	g.bombs = maxi(g.bombs, 1)
	g._on_bomb_pressed()
	await _shot("06_bomb", 9)
	await _wait(90)
	g._set_skin("classic")
	await _shot("07_play_busy_classic", 60 * 6)
	g._on_pause_pressed()
	await _shot("08_pause", 30)
	g.home.resume_play()
	g.home.hide_home()
	paused = false
	g._end_game(false)
	await _shot("09_result", 150)
	g._set_skin("voodoo")
	g._start_level(6, false, "")
	g.home.hide_home()
	paused = false
	await _shot("10_level6_banner", 60)
	await _shot("11_level6_boss", 60 * 40)
	g._open_campaign(false)
	await _shot("12_campaign_map", 60)
	quit()
