extends SceneTree
## Neon Blast audit bot: plays modes / campaign levels with a dodging bot at a
## fixed 60 fps and prints score, deaths, crowding and frame cost per run.
##   godot --headless --path . --fixed-fps 60 --script res://tools/test_neon_blast_bot.gd -- [runs] [seconds]
## runs: comma list of classic mode ids or campaign level numbers (default: every classic mode + 1,3,6,12).
## Starts games: back up user://geometry_wars_* first (shares the real saves).

const Core = preload("res://scripts/games/geometry_wars/geometry_wars_core.gd")

var g
var fails := 0

func _bot(game) -> Dictionary:
	var u: float = Core.U
	var p: Vector2 = game.player_pos
	var push := Vector2.ZERO
	var nearest = null
	var nd := INF
	for e in game.enemies:
		var d: Vector2 = p - (e.pos as Vector2)
		var l := d.length()
		if l < 6.0 * u:
			push += d.normalized() * (6.0 * u - l) / u
		if l < nd and not e.type in Core.GATES:
			nd = l
			nearest = e.pos
	for b in game.ebullets:
		var d: Vector2 = p - (b.pos as Vector2)
		if d.length() < 3.0 * u:
			push += d.normalized() * 2.0
	for b in game.bosses:
		var d: Vector2 = p - (b.pos as Vector2)
		if d.length() < 9.0 * u:
			push += d.normalized() * 3.0
		if d.length() < nd:
			nd = d.length()
			nearest = b.pos
	# Keep off the walls, drift to souls when it is calm.
	var c: Vector2 = game.arena_size / 2.0
	push += (c - p) / maxf(c.length(), 1.0) * 0.6
	if push.length() < 0.5 and not game.crystals.is_empty():
		push += ((game.crystals[0].pos as Vector2) - p).normalized()
	var aim := Vector2.ZERO if nearest == null else (nearest as Vector2) - p
	return {"move": push.limit_length(1.0), "aim": aim, "fire": nearest != null}

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var runs: Array = ["evolved", "deadline", "pacifism", "waves", "king", "claustro", "bossrush", "1", "3", "6", "12"]
	if args.size() > 0 and args[0] != "":
		runs = args[0].split(",")
	var secs := float(args[1]) if args.size() > 1 else 120.0
	await process_frame
	change_scene_to_file("res://scenes/games/geometry_wars/geometry_wars.tscn")
	for i in 10:
		await process_frame
	g = current_scene
	g.autopilot = _bot
	for r in runs:
		if str(r).is_valid_int():
			g._start_level(int(r), false, "")
		else:
			g._start_mode(str(r))
		g.home.visible = false
		paused = false
		var frames := int(secs * 60.0)
		var max_e := 0
		var t_total := 0
		var t_max := 0
		var n := 0
		for f in frames:
			var t0 := Time.get_ticks_usec()
			await process_frame
			var dt := Time.get_ticks_usec() - t0
			t_total += dt
			t_max = maxi(t_max, dt)
			n += 1
			max_e = maxi(max_e, g.enemies.size())
			if g.game_over or g.ending >= 0.0:
				break
		print("RUN %-9s t=%5.1fs score=%8d deaths=%2d lives=%2d kills=%5d peak_x=%4d max_enemies=%3d bosses_beaten=%d cleared=%s over=%s  frame avg %.2f ms max %.1f ms" % [
			r, g.elapsed_seconds, g.score, g.deaths, g.lives, g.kills, g.peak_mult, max_e, g.bosses_beaten,
			g.cleared, g.ending >= 0.0 or g.game_over, t_total / 1000.0 / maxi(n, 1), t_max / 1000.0])
		g.game_active = false
		g.ending = -1.0
		g.game_over = false
	quit(fails)
