extends SceneTree

## Measures how long the picture stands still when a game starts: every gap of 0.4 s or more between two frames is
## printed, with the second it began at. Needs a window (not --headless). For an honest FIRST start the graphics
## driver must not know the shaders: an empty user folder (APPDATA) and, in override.cfg, a value of
## rendering/reflections/sky_reflections/roughness_layers never used for this game before (docs/claude/games-notes.md
## "First start without a freeze"). The same folder and value again = a second start.
##
##   godot --path . --resolution 405x720 --rendering-method forward_plus --audio-driver Dummy \
##       --script res://tools/first_start.gd -- res://scenes/games/<id>/<id>.tscn <seconds> [<at second>:<step> ...]
##
## Steps, each at its second:  <method>      a method of the scene without arguments (its review_* hooks)
##                             close_info    close GameInfo's first-play card
##                             shot_<name>   save <FIRST_OUT>/shot_<name>.png (environment variable FIRST_OUT)
## The first gap, "at 0.0 s", is the scene being loaded and built, on every start alike: the stops that count come after.
## Do not add prints to the game while measuring: printing is slow while shaders compile and makes stops of its own.

const GAP_MS := 400

var scene: Node
var last := 0
var t0 := 0
var plan: Array = []
var total := 60.0
var gaps: Array = []

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() < 2:
		print("usage: -- <scene> <seconds> [<at second>:<step> ...]")
		quit(2)
		return
	total = float(a[1])
	for s in a.slice(2):
		var p: PackedStringArray = str(s).split(":")
		plan.append([float(p[0]), p[1]])
	t0 = Time.get_ticks_msec()
	last = t0
	scene = (load(a[0]) as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	print("MEASURE scene built after %d ms" % (Time.get_ticks_msec() - t0))

func _process(_delta: float) -> bool:
	var now := Time.get_ticks_msec()
	if now - last >= GAP_MS:
		gaps.append(now - last)
		print("GAP at %.1f s: %d ms" % [(last - t0) / 1000.0, now - last])
	last = now
	var t := (now - t0) / 1000.0
	while not plan.is_empty() and t >= plan[0][0]:
		var m: String = plan.pop_front()[1]
		print("CALL %s at %.1f s" % [m, t])
		if m.begins_with("shot_"):
			root.get_texture().get_image().save_png(OS.get_environment("FIRST_OUT").path_join(m + ".png"))
			last = Time.get_ticks_msec()      # saving the picture is ours, not the game's
		elif m == "close_info":
			if scene.get("info") != null and scene.info.has_method("close"):
				scene.info.close()
		elif scene.has_method(m):
			scene.call(m)
		else:
			print("NO METHOD ", m)
	if t >= total:
		var sum := 0
		var worst := 0
		for g in gaps.slice(1):
			sum += g
			worst = maxi(worst, g)
		print("RESULT after the start: %d stop(s), longest %d ms, %d ms in all (the start itself: %d ms)" % [maxi(gaps.size() - 1, 0), worst, sum, gaps[0] if not gaps.is_empty() else 0])
		return true
	return false
