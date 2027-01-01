extends SceneTree
## Chess 3D without a window. Parts can run side by side: -- world <seed>   |   -- rules   |   -- game
##   world: whole random games through the 3D view: after every move the figures stand exactly where the engine's
##          pieces stand, nothing is left over, also when the move is cut short; plus castling, en passant, promotion
##   rules: the engine is Chess's engine, word for word (needs the real project)
##   game:  the real scene: a game against the computer, undo, save and resume, checkmate (throwaway APPDATA!)
const E = preload("res://scripts/games/chess_3d/chess_3d_engine.gd")
const World = preload("res://scripts/games/chess_3d/chess_3d_world.gd")
var bad := 0
var done := 0

func _initialize() -> void:
	_run()

func check(ok: bool, what: String) -> void:
	done += 1
	if not ok:
		bad += 1
		print("FAIL ", what)

func _run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	match a[0] if a.size() > 0 else "world":
		"world": await _world(int(a[1]) if a.size() > 1 else 1)
		"rules": _rules()
		"game": await _game()
	print("TEST %s: %d checks, %d failed" % [a, done, bad])
	quit(1 if bad > 0 else 0)

func _rules() -> void:
	var one := FileAccess.get_file_as_string("res://scripts/games/chess/chess_engine.gd").replace("\r", "")
	var two := FileAccess.get_file_as_string("res://scripts/games/chess_3d/chess_3d_engine.gd").replace("\r", "")
	check(two.ends_with(one.substr(one.find("\n") + 1)), "chess_3d_engine.gd is chess_engine.gd")

func same(w: Node3D, e: E, what: String) -> void:
	var n := 0
	for r in 8:
		for c in 8:
			var v := int(e.board[r][c])
			var f = w.figures.get(Vector2i(r, c))
			if v == 0:
				check(f == null, what + ": empty square")
				continue
			n += 1
			check(f != null and f.type == absi(v) and f.side == signi(v), what + ": right figure")
			if f != null:
				check(f.position.distance_to(World.spot(Vector2i(r, c))) < 0.02, what + ": stands on its square %s %s" % [f.type, f.position])
				check(f.at_rest() or e.game_over, what + ": at rest, plays " + f.clip)
	check(w.figures.size() == n and w._loose.is_empty() and not w.busy(), what + ": nothing left over")

func rec_of(e: E) -> Dictionary:
	var rec: Dictionary = e.move_history[-1].duplicate()
	rec["check"] = e.find_king(e.current_player) if e.is_in_check(e.current_player) else Vector2i(-1, -1)
	rec["over"] = e.winner if e.game_over else 0
	return rec

func _world(seed_value: int) -> void:
	seed(seed_value)
	var w := World.new()
	root.add_child(w)
	w.set_process(false)
	var longest := 0.0
	for spec in [["r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1", "e1g1"], ["r3k2r/8/8/8/8/8/8/R3K2R b KQkq - 0 1", "e8c8"],
			["4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1", "e5d6"], ["3rk3/4P3/8/8/8/8/8/4K3 w - - 0 1", "e7d8n"], ["4k3/P7/8/8/8/8/8/4K3 w - - 0 1", "a7a8q"]]:
		var e := E.new()
		e.reset()
		e.load_fen(spec[0])
		w.show_board(e.board)
		var m := E.parse_uci(spec[1])
		check(e.move(m.from, m.to, m.promo if m.promo > 0 else 5).valid, "legal " + spec[1])
		w.play_move(rec_of(e))
		w.finish()
		same(w, e, spec[1])
	var kills := {}
	var until := Time.get_ticks_msec() + 35000
	for g in 6:
		var e := E.new()
		e.reset()
		w.show_board(e.board)
		w.full_fights = g % 3 != 2
		var n := 0
		while not e.game_over and n < 160 and Time.get_ticks_msec() < until:
			var all: Array = e.get_all_legal_moves(e.current_player)
			var caps := all.filter(func(x): return x.move.is_capture)
			var m: Dictionary = (caps if not caps.is_empty() and randf() < 0.6 else all).pick_random()
			e.move(m.from, m.move.to, [5, 4, 3, 2].pick_random())
			var rec := rec_of(e)
			w.play_move(rec)
			if int(rec.captured_piece) != 0:
				kills["%d>%d" % [absi(rec.piece), absi(rec.captured_piece)]] = true
			n += 1
			longest = maxf(longest, w._end)
			if n % 7 == 0:
				for k in 9:
					w._run_plan(0.05)      # the next move cuts this one short
				continue
			w.finish()
			same(w, e, "game %d move %d" % [g, n])
		await process_frame
	print("fights seen: %d kinds of 30, longest move %.1f s" % [kills.size(), longest])
	check(longest < 12.0, "no move takes longer than 12 s")

func _wait(what: Callable, secs: float) -> bool:
	var until := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < until:
		if what.call():
			return true
		await process_frame
	return what.call()

func _game() -> void:
	change_scene_to_file("res://scenes/games/chess_3d/chess_3d.tscn")
	await _wait(func(): return current_scene != null and current_scene.get("home") != null, 20.0)
	var g = current_scene
	if g.info and g.info.has_method("close"):
		g.info.close()
	await _wait(func(): return g._show_at > g.SHOW_FROM, 6.0)
	check(g._show and g._show_at > g.SHOW_FROM, "the Landing's battle plays")
	var e := E.new()
	e.reset()
	for u in g.SHOW:
		var m := E.parse_uci(u)
		check(e.move(m.from, m.to).valid, "the Landing's move " + u)
	g.home.play_now(g.start_with.bind(0, 1))
	await _wait(func(): return g.playing, 3.0)
	check(not paused and not g._show and g.playing, "a game runs")
	for n in 3:
		await _wait(func(): return g._my_turn(), 12.0)
		check(g._my_turn(), "my turn %d" % n)
		var m: Dictionary = g.engine.get_all_legal_moves(1)[n * 3]
		g._on_square(m.from)
		check(g.picked == m.from and m.move.to in g.world.legal, "picked")
		g._on_square(m.move.to)
		check(g.moves.size() == n * 2 + 1, "my move is made")
		g.world.finish()
	await _wait(func(): return g._my_turn(), 12.0)
	check(g.moves.size() == 6, "three moves each, got %d" % g.moves.size())
	var before: String = g.engine.to_fen()
	var saved: Array = g.moves.duplicate()
	g._new_game.call_deferred()
	await process_frame
	await process_frame
	check(g.moves.is_empty(), "new game")
	g._load_saved_game()
	check(g.engine.to_fen() == before and g.moves == saved, "resume gives the same position")
	g._on_undo()
	check(g.moves.size() == 4 and g._my_turn() and g.helped, "undo takes back two moves")
	check(g._hint_now() and g.hint.size() == 2, "a hint glows")
	var fig = g.World.Figure
	for a in [1, -1]:
		g.side = a
		for i in fig.COLORS.size():
			g.pick_color(i)
			check(fig.LOOK[a].cloth == fig.COLORS[i][1] and fig.LOOK[-a].cloth != fig.LOOK[a].cloth, "colour %d for army %d" % [i, a])
			check(fig.shared(a).get_shader_parameter("cloth") == fig.LOOK[a].cloth, "the figures wear it")
	g.color = 0
	g._load_prefs()
	check(g.color == fig.COLORS.size() - 1, "the colour is kept")
	g._new_game()
	g.side = -1
	g._new_game()
	await _wait(func(): return g._my_turn(), 12.0)
	check(g.moves.size() == 1 and g.world.flipped, "the dark army: the computer opens")
	g.review_win()
	await _wait(func(): return g.end_dialog.visible, 5.0)
	check(g.end_dialog.visible and g.engine.winner == 1 and not FileAccess.file_exists(g.SAVE_PATH), "checkmate ends the game")
	g.home.go_home()       # loads the scene again
	await _wait(func(): return current_scene != null and is_instance_valid(current_scene) and current_scene.get("_show") == true, 15.0)
	check(current_scene != null and current_scene.get("_show") == true, "the Landing's battle again")
