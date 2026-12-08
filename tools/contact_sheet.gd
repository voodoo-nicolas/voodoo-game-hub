extends SceneTree

## Renders every registered menu screen of one game (menu-redesign skill §6 step 5).
## Run by `python tools/hub.py contact-sheet <id>` (with a window: headless can't
## render), never by hand:
##   godot --path . --resolution 720x1280 --script res://tools/contact_sheet.gd -- <scene> <out_dir> <orient>
## Writes <out_dir>/<NN>_<screen>.png and <out_dir>/metrics.json (kit.screen_metrics()).
## A game may define review_play() (start a typical game for the pause shot) and
## review_screen(id) (fill a screen with sample state before its shot).

var out_dir := ""
var kit: Node = null
var game: Node = null
var metrics: Array = []

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("contact_sheet: need <scene> <out_dir>")
		quit(2)
		return
	out_dir = args[1]
	change_scene_to_file(args[0])
	_run.call_deferred()

func _wait(secs: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(secs * 1000.0):
		await process_frame

func _find_kit(n: Node) -> Node:
	if n.name == "HomeKit" and n.has_method("go_screen"):
		return n
	for c in n.get_children():
		var k := _find_kit(c)
		if k:
			return k
	return null

func _shot(i: int, id: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var name := "%02d_%s" % [i, id]
	img.save_png(out_dir.path_join(name + ".png"))
	var m: Dictionary = kit.screen_metrics(id)
	m["shot"] = name
	metrics.append(m)

func _run() -> void:
	await _wait(1.5)
	game = current_scene
	kit = _find_kit(game) if game else null
	if kit == null:
		push_error("contact_sheet: no menu-router kit (register_screen) in this game")
		_finish()
		return
	var ids: Array = kit.screen_ids()
	var i := 0
	for id in ids:
		var s: Dictionary = kit.screens[id]
		if str(s.type) == "pause":
			continue
		kit.show_home()
		await _wait(0.3)
		if game.has_method("review_screen"):
			game.review_screen(id)
		if id != "landing":
			kit.go_screen(id)
		await _wait(0.9)
		await _shot(i, id)
		i += 1
		kit._close_overlays()
	# pause over live play last
	if kit.screens.has("pause"):
		kit.show_home()
		await _wait(0.3)
		if game.has_method("review_play"):
			game.review_play()
		else:
			kit._on_quick()
		await _wait(1.2)
		kit._close_overlays()
		kit.pause()
		await _wait(0.6)
		await _shot(i, "pause")
	_finish()

func _finish() -> void:
	var f := FileAccess.open(out_dir.path_join("metrics.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(metrics, " "))
	f.close()
	quit(0)
