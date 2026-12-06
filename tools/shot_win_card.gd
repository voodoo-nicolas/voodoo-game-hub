extends SceneTree
## Win presentation screenshots (STANDARDS §6b, 2026-12-02): plain win (word + docked
## card), a win after 6 fails (confetti show), a win while a badge unlocks (toast only).
## godot --path . --resolution 540x1170 --script res://tools/shot_win_card.gd -- <out_dir>
## Starts games: back up user://block_escape_*.json and stats_block_escape.json first.

var out := ""

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _shot(name: String, frames: int = 30) -> void:
	await _wait(frames)
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("SHOT ", name)

func _win(g, lvl: int, fails: int) -> void:
	g.end_dialog.visible = false
	g._start_level(lvl)
	g.home.visible = false
	for i in fails:
		g.info.fail()
	await _wait(5)
	g._on_solved()
	await _wait(66)  # the board isn't really cleared here, so show the card as _show_end would
	g.end_dialog.visible = true

func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	await _wait(3)
	change_scene_to_file("res://scenes/games/block_escape/block_escape.tscn")
	await _wait(25)
	var g = current_scene
	g.info.stats["_ach_total"] = g.info.stats.get("_ach_total", 0)
	# plain win
	await _win(g, 3, 0)
	await _shot("plain_win", 120)
	await _wait(260)
	# after 6 fails: the full show
	await _win(g, 4, 6)
	await _shot("after_fails", 60)
	await _wait(260)
	# a badge at the same moment: only the toast
	g.end_dialog.visible = false
	g._start_level(5)
	g.home.visible = false
	await _wait(5)
	g._on_solved()
	g.info._toast_achievement({"icon": "🏅", "title": "Test badge", "desc": "Shown alone"})
	await _shot("with_badge", 60)
	quit()
