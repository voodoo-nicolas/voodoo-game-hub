extends SceneTree

## Time from tapping a game in the real hub to the first moving picture of the brand clip (needs a window):
##   python tools/perf_game_open.py air_hockey tictactoe
## (that runs this on a hidden desktop with its own save folder, so the owner's saves and screen stay alone).
## Boots the hub, calls its own `_launch`, and prints one PERF line: ms from the tap to the first picture drawn,
## to the game's scene on, to the clip's end, plus the longest frozen frame while the clip was up.
## Extra args: `tap_skip` taps the clip away at once (the cover must stay until the game is on);
## `old` opens it in the old order (scene first), to compare;
## `quick` opens it early, while the hub still preloads (for many runs in a row, looking for crashes).

func _initialize() -> void:
	_run.call_deferred()

func _clip() -> Node:
	for n in root.get_children():
		if n is IntroVideo and not n.is_queued_for_deletion():
			return n
	return null

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var id: String = args[0]
	var catalog := root.get_node("Catalog")
	change_scene_to_file("res://scenes/hub/hub.tscn")
	var until := Time.get_ticks_msec() + (1500 if args.has("quick") else 6000)   # the hub's own opening (cover, animation, preloads) is over
	while Time.get_ticks_msec() < until:
		await process_frame
	var hub := current_scene
	var t0 := Time.get_ticks_msec()
	if args.has("old"):   # the order until 2026-12-21, to compare: scene first, then the clip
		catalog.mount(id)
		load("res://scripts/hub/boot_cover.gd").cover(self)
		change_scene_to_file(catalog.get_game(id).scene)
		IntroVideo.play(self)
	else:
		hub._launch(catalog.get_game(id))
	var last := t0
	var first := -1
	var scene_on := -1
	var over := -1
	var worst := 0
	var bare := 0
	while Time.get_ticks_msec() - t0 < 25000:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_msec()
		var clip := _clip()
		if first < 0 and clip != null and clip._player.stream_position > 0.02:
			first = now - t0
			if args.has("tap_skip"):
				clip._finish()
		elif first >= 0 and over < 0:
			worst = maxi(worst, now - last)
			if clip == null:
				over = now - t0
		if scene_on < 0 and current_scene != null and current_scene != hub:
			scene_on = now - t0
		if scene_on < 0 and first >= 0 and clip == null and root.get_node_or_null("ViralLoadingCover") == null:
			bare += 1   # the hub showed through while the game was still loading
		last = now
		if scene_on >= 0 and over >= 0 and now - t0 > maxi(scene_on, over) + 500:
			break
	print("PERF %s first_picture=%d scene_on=%d clip_over=%d worst_freeze=%d bare_frames=%d scene=%s" % [id, first, scene_on, over, worst, bare,
		current_scene.scene_file_path if current_scene != null else "none"])
	quit()
