extends SceneTree

## Headless test: hub music and game music never mix (STANDARDS §10, owner 2026-11-20).
##   godot --headless --path . --script res://tools/test_music_split.gd
## Hub screen -> hub track; Beached / Ink Ninja -> the hub track is gone within HUB_FADE and the
## game plays only its own files; back in the hub -> the same hub track resumes; a game asking
## the shared library never gets the hub's track; nobody can ask for the "hub" style. Also (audit
## 2026-12-14): the Options pause survives the app coming back, 🎵 off pauses the players, ducking.

const HUB_SCENE := "res://scenes/hub/options.tscn"
const HUB_DIR := "res://media/hub/music/"

var fails := 0
var M: Node

func _initialize() -> void:
	_run()

func ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	if not cond:
		fails += 1

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _go(path: String) -> void:
	change_scene_to_file(path)
	await _frames(12)

func _hub_audible() -> bool:
	for p in M._players:
		if p.playing and p.stream and p.stream.resource_path.begins_with(HUB_DIR):
			return true
	return false

## What the intro film's end does: the Landing's music.
func scene_by_id_landing() -> void:
	if current_scene and current_scene.has_method("_menu_music"):
		current_scene._menu_music()

func _run() -> void:
	await process_frame
	M = root.get_node("Music")

	await _go(HUB_SCENE)
	ok(M._style == M.HUB_STYLE and M.is_playing(), "a hub screen plays the hub's own music (style %s)" % M._style)
	ok(_hub_audible(), "the hub track is a file from res://media/hub/music/hub/")
	var hub_key: String = M._key

	await _go("res://scenes/games/wilson/wilson.tscn")
	ok(M._style != M.HUB_STYLE, "Beached: the hub style is gone (style %s)" % M._style)
	ok(M._key.begins_with("file:res://games/wilson/music/"), "Beached plays its own track (%s)" % M._key)
	ok(not M._hub_resume.is_empty(), "the hub's place is remembered")
	await create_timer(M.HUB_FADE + 0.3).timeout
	ok(not _hub_audible(), "Beached: no hub track playing after HUB_FADE")

	await _go(HUB_SCENE)
	ok(M._key == hub_key, "back in the hub: the same hub track resumes (%s)" % M._key)

	await _go("res://scenes/games/ink_ninja/ink_ninja.tscn")
	await create_timer(M.HUB_FADE + 0.3).timeout
	ok(not _hub_audible(), "Ink Ninja: no hub track playing")
	ok(M._style != M.HUB_STYLE, "Ink Ninja: not the hub style (%s)" % M._key)
	# The film plays first; then the Landing's dojo theme.
	scene_by_id_landing()
	await create_timer(0.3).timeout
	ok(M._key.begins_with("file:res://games/ink_ninja/music/"), "Ink Ninja Landing plays its own track (%s)" % M._key)

	# A game that still uses the shared library: never the hub's track.
	await _go(HUB_SCENE)
	var game := Node.new()
	current_scene.add_child(game)
	M.play("calm", game)
	await create_timer(M.HUB_FADE + 0.3).timeout
	ok(M._style == "calm" and not _hub_audible(), "a library game gets library music, not the hub's")
	M.play(M.HUB_STYLE, game)
	ok(M._style != M.HUB_STYLE, "no game can ask for the hub style")
	# Audit 2026-12-14: one pause state; ducking; 🎵 off pauses the players.
	M.set_paused(true)
	M._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	M._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	ok(M._players[0].stream_paused, "back from the background, music paused in Options stays paused")
	M.set_paused(false)
	ok(not M._players[0].stream_paused, "Options pause off: playing again")
	M._muted = true
	M._sync_paused()
	ok(M._players[0].stream_paused, "🎵 off: the playing track holds still")
	M._muted = false
	M._sync_paused()
	ok(not M._players[0].stream_paused, "🎵 on again: playing")
	var bus := AudioServer.get_bus_index(M.BUS)
	var comp: AudioEffectCompressor = null
	for i in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, i) is AudioEffectCompressor:
			comp = AudioServer.get_bus_effect(bus, i)
	ok(comp != null and str(comp.sidechain) == M.DUCK_BUS, "the Music bus ducks under the SFX bus")
	M._add_ducking()
	var n := 0
	for i in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, i) is AudioEffectCompressor:
			n += 1
	ok(n == 1, "the ducking compressor is added once")
	game.queue_free()

	# More hub music without an app update (2026-12-28): a downloaded track of genre "menu" joins the hub's own
	# tracks, each plays once and the next follows; games are never offered it.
	await _go(HUB_SCENE)
	var own: int = M._files_of(M.HUB_STYLE).size()
	var bytes := FileAccess.get_file_as_bytes(HUB_DIR + "hub/simple_loop.ogg")
	DirAccess.make_dir_recursive_absolute("user://music")
	var name := "menu-slow-test-00000000.ogg"
	var f := FileAccess.open("user://music/" + name, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()
	var tr := {"id": "menu-slow-test-00000000", "title": "Test Menu", "genre": "menu", "pace": "slow", "file": name,
		"size": bytes.size(), "duration": 10.0, "loop_start": 0.0}
	var before: Array = M.library.tracks
	M.library.tracks = before + [tr]
	var list: Array = M._hub_list()
	ok(list.size() == own + 1 and list[-1] is Dictionary, "a downloaded menu track joins the hub's list (%d tracks)" % list.size())
	ok(not M.library.candidates("calm", []).has(tr) and not M.library.candidates("calm", ["lo-fi"]).has(tr), "a game is not offered the menu track")
	ok(M.library.candidates("calm", ["menu"]).has(tr), "asked for by name, it is there")
	var keys := {}
	var titles := {}
	for i in list.size():
		M._next_track(0.05)
		await _frames(6)
		keys[M._key] = true
		titles[M.now_playing() if M.has_method("now_playing") else M._title] = true
		ok(M._style == M.HUB_STYLE and M._players[0].playing and not M._players[0].stream.get("loop"), "hub track %d plays once, then the next (%s)" % [i, M._key])
		ok(M._is_hub_stream(M._players[0].stream), "it counts as the hub's track (%s)" % M._title)
	ok(keys.size() == list.size(), "every track of the list had its turn (%d of %d)" % [keys.size(), list.size()])
	ok(not M._hub_dl.is_empty(), "the downloaded one played")
	M.library.tracks = before
	DirAccess.remove_absolute("user://music/" + name)

	print("music split: %d failure(s)" % fails)
	quit(fails)
