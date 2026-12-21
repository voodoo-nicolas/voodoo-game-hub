extends SceneTree
var t := 0
func lap(n): 
	var now=Time.get_ticks_msec(); print("%6d ms  %s"%[now-t,n]); t=Time.get_ticks_msec()
func _initialize(): _run.call_deferred()
func _run():
	for i in 10: await process_frame
	t=Time.get_ticks_msec()
	var ps=load("res://scenes/games/air_hockey/air_hockey.tscn"); lap("load scene+scripts")
	var W=load("res://scripts/games/air_hockey/air_hockey_world.gd")
	var w=W.new(); w._build_env(); lap("world env"); w._build_room(); lap("world room"); w._build_table(); lap("table"); w._build_pieces(); lap("pieces"); w._build_fx(); lap("fx"); w.set_skin(false); lap("skin"); w.free()
	var inf=load("res://scripts/common/game_info.gd"); lap("load game_info"); inf=inf.new(load("res://scripts/games/air_hockey/air_hockey_help.gd")); lap("new game_info")
	var th=load("res://scripts/games/air_hockey/home_kit.gd").neon_theme(); lap("neon_theme")
	var g=ps.instantiate(); lap("instantiate")
	root.add_child(g); lap("game _ready total")
	await process_frame; lap("frame 0")
	var b=load("res://scripts/hub/boot_cover.gd").new(); root.add_child(b); lap("boot cover")
	await process_frame; lap("frame 1")
	var iv=load("res://scripts/common/intro_video.gd").new(); root.add_child(iv); lap("intro add")
	for i in 4: 
		await process_frame; lap("frame")
	quit()
