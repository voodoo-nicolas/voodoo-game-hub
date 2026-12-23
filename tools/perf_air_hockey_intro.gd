extends SceneTree

## How smoothly the hub's intro video starts over Air Hockey (needs a window):
##   godot --path . --resolution 405x720 --rendering-method forward_plus --script res://tools/perf_air_hockey_intro.gd
## Copies hub.gd _launch as it was until 2026-12-21 (for the real one: tools/perf_game_open.py): cover, change scene, video. Prints when the clip starts, every frame over
## 100 ms, and how many 3D pieces are still waiting. Clear the shader cache first for a first-run number.
## Extra args: `start` stops once the clip moves; a scene path times another game.

var t0 := 0
var last := 0
var intro: Node
var seen := false
var done := false

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var scene := "res://scenes/games/air_hockey/air_hockey.tscn"
	for a in args:
		if a.ends_with(".tscn"):
			scene = a
	for i in 10:
		await process_frame
	t0 = Time.get_ticks_msec()
	last = t0
	load("res://scripts/hub/boot_cover.gd").cover(self)
	change_scene_to_file(scene)
	print("scene file loaded %d ms" % (Time.get_ticks_msec() - t0))
	var had: Array = root.get_children()
	load("res://scripts/common/intro_video.gd").play(self)
	for c in root.get_children():
		if not had.has(c):
			intro = c
	print("video started %d ms, playing: %s" % [Time.get_ticks_msec() - t0, intro != null])
	var until := t0 + 10000
	while Time.get_ticks_msec() < until:
		await process_frame
		var now := Time.get_ticks_msec()
		var on := intro != null and is_instance_valid(intro)
		if on and not seen and intro._player.stream_position > 0.02:
			seen = true
			print("first moving picture %d ms" % (now - t0))
			if args.has("start"):
				break
		if not on and not done:
			done = true
			print("video over %d ms" % (now - t0))
		if now - last > 100:
			var w = current_scene.get("world") if current_scene != null else null
			print("  slow frame %d ms at %d ms (%s, %d waiting)" % [now - last, now - t0, "video" if on else "after", w._warm.size() if w != null else 0])
		last = now
	quit()
