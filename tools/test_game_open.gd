extends SceneTree

## Opening a game from the hub behind the intro clip: the odd cases (needs a window for the video):
##   python tools/perf_game_open.py all --runs 1 --script res://tools/test_game_open.gd
## Prints one TEST line per case, "ok" or "FAIL"; missing / broken scenes also print Godot's own ERRORs.

const COVER := "ViralLoadingCover"
var hub: Node

func _initialize() -> void:
	_run.call_deferred()

func _clip() -> Node:
	for n in root.get_children():
		if n is IntroVideo and not n.is_queued_for_deletion():
			return n
	return null

func _wait(ms: int, until: Callable = Callable()) -> void:
	var end := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < end and not (until.is_valid() and until.call()):
		await process_frame

func _say(what: String, ok: bool, more: String = "") -> void:
	print("TEST %s %s %s" % ["ok  " if ok else "FAIL", what, more])

func _open_hub() -> void:
	change_scene_to_file("res://scenes/hub/hub.tscn")
	await _wait(3000)
	hub = current_scene

func _in_game(id: String) -> bool:
	return current_scene != null and current_scene.scene_file_path.contains("/%s/" % id)

func _run() -> void:
	var catalog := root.get_node("Catalog")
	var settings := root.get_node("Settings")
	var game: Dictionary = catalog.get_game("tictactoe")
	await _open_hub()
	# 1-2: a scene that is missing, and one that is damaged
	var f := FileAccess.open("user://broken.tscn", FileAccess.WRITE)
	f.store_string("[gd_scene format=3]\n[ext_resource type=\"Script\" path=\"res://nope.gd\" id=\"1\"]\n[node name=\"A\" type=")
	f.close()
	for bad in ["res://scenes/games/nope/nope.tscn", "user://broken.tscn"]:
		var g := game.duplicate(true)
		g.scene = bad
		hub._launch(g)
		await _wait(4000, func(): return not hub.busy)
		await _wait(300)
		_say("failed load: " + bad, current_scene == hub and hub.visible and hub.layout_d.can_process() and not hub.busy and _clip() == null and root.get_node_or_null(COVER) == null,
			"dialogs on hub: %d" % hub.find_children("*", "Label", true, false).filter(func(l): return l.text.begins_with("Couldn't Start")).size())
	# 3: Android back and a second tap while the clip plays change nothing; the window turns mid-clip
	hub._launch(game)
	await _wait(600)
	var was: bool = _clip()._portrait
	hub.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	hub._on_tile_pressed("air_hockey")
	root.size = Vector2i(720, 405)
	await _wait(200)
	var c := _clip()
	_say("window turns mid-clip", c != null and c._portrait != was and c._player.stream_position > 0.5, "at %.2f s" % (c._player.stream_position if c != null else -1.0))
	root.size = Vector2i(405, 720)
	await _wait(9000, func(): return _in_game("tictactoe"))
	_say("back + second tap ignored", _in_game("tictactoe"))
	await _wait(5000, func(): return _clip() == null and root.get_node_or_null(COVER) == null)
	_say("clip and cover gone after opening", _clip() == null and root.get_node_or_null(COVER) == null)
	# 4: back to the hub, then another game
	await _open_hub()
	hub._launch(catalog.get_game("air_hockey"))
	await _wait(9000, func(): return _in_game("air_hockey"))
	_say("second game after the first", _in_game("air_hockey"))
	# 5: the hub goes somewhere else while a game loads: no crash, no stuck cover
	await _open_hub()
	hub._launch(game)
	await _wait(300)
	change_scene_to_file("res://scenes/hub/options.tscn")
	await _wait(7000, func(): return _clip() == null and root.get_node_or_null(COVER) == null)
	_say("hub left while loading", current_scene.scene_file_path.ends_with("options.tscn") and root.get_node_or_null(COVER) == null and _clip() == null)
	# 6: a game with its own film keeps the old way
	await _open_hub()
	hub._launch(catalog.get_game("tower_drop"))
	_say("own film: opened the plain way", hub._opening.is_empty())
	await _wait(6000, func(): return _in_game("tower_drop"))
	await _wait(300)
	_say("own film: only that film", _in_game("tower_drop") and _clip() == null)
	# 7: intro video off
	await _open_hub()
	settings.intro_video = false
	hub._launch(game)
	await _wait(5000, func(): return _in_game("tictactoe"))
	_say("intro off", _in_game("tictactoe") and _clip() == null)
	quit()
