extends SceneTree
## Sky Strike visibility pictures (2026-12-26): the same staged moments in both ways to play, so a change
## of the drawing can be compared like for like. Run it through tools/shot_sky_raider.py (hidden desktop,
## silent, throwaway save folder).
## Also prints each moment's average frame time.
var out := ""
var g

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))

func _fly(frames: int) -> void:
	for i in frames:
		g.engine.invuln = 9.0 if i < frames - 3 else 0.0
		g.engine.lives = 3
		g.engine.move(Vector2(sin(g.anim_t * 1.3) * 3.0, 0.0))
		await process_frame

## Everything at once: each enemy, each item, bullets near and far, an island ahead.
func _staged() -> void:
	var e = g.engine
	e.enemies = []
	e.bullets = []
	e.items = []
	e._wave_t = 99.0
	e.pos = Vector2(360, 900)
	for i in 4:
		e._add_enemy("dart", Vector2(150 + i * 45, 330 + i * 70), Vector2(0, 0)).path = 0.0
	e._add_enemy("gunship", Vector2(560, 380), Vector2.ZERO).path = 0.0
	e._add_enemy("gunship", Vector2(420, 620), Vector2.ZERO).path = 0.0
	e._add_enemy("bomber", Vector2(330, 200), Vector2.ZERO)
	for i in 3:
		e.items.append({"p": Vector2(120 + i * 230, 760), "kind": ["P", "B", "1"][i], "t": 0.0})
	e._ring(Vector2(330, 260), 14, 190.0, 0.2)
	e._fan(Vector2(560, 400), 5, 0.2, 260.0)
	e._fan(Vector2(420, 640), 5, 0.3, 90.0)

func _run(rel: bool, tag: String) -> void:
	seed(7)
	g._new_game(1, rel)
	g.engine.rng.seed = 11
	g.engine.start_stage()
	g.home.visible = false
	paused = false
	# An armed island always comes: turrets show in every set.
	for isl in g.engine.islands:
		g.engine._arm_island(isl, 2)
	await _fly(130)
	_staged()
	var t0 := Time.get_ticks_msec()
	await _fly(45)
	print("%s staged %.1f ms/frame" % [tag, (Time.get_ticks_msec() - t0) / 45.0])
	await _snap(tag + "_1_staged")
	g.engine.stage = 2
	g.engine.start_stage()
	await _fly(420)
	await _snap(tag + "_2_play")
	g.engine.stage = 5
	g.engine.start_stage()
	g.engine.stage_t = 99.0
	g.engine.enemies = []
	await _fly(260)
	g.engine._boss_attack("fans", 4)
	g.engine._boss_attack("ring", 4)
	await _fly(40)
	await _snap(tag + "_3_boss")
	g.engine.boss.laser = {"x": g.engine.boss.p.x, "warn": 9.0, "on": 0.0}
	g.anim_t = 0.0
	await _fly(4)
	await _snap(tag + "_4_sight")

func _initialize() -> void:
	if FileAccess.file_exists("user://auth_session.json"):
		push_error("signed-in save folder: set APPDATA to an empty one")
		quit(1)
		return
	var args := OS.get_cmdline_user_args()
	out = args[0]
	await _wait(3)
	change_scene_to_file("res://scenes/games/sky_raider/sky_raider.tscn")
	await _wait(30)
	g = current_scene
	if args[1] == "skull":   # Classic without the Retro filter = its Skull look
		await _wait(10)
		var rf = g.get_node_or_null("RetroFilter")
		if rf:
			rf.queue_free()
	await _run(args[1] == "reloaded", args[1])
	quit()
