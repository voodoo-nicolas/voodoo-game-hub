extends RefCounted
## Per-game intro film (owner 2026-12-10). Copy this file into the game's folder as
## `scripts/games/<id>/intro_film.gd`, put the film at `games/<id>/intro.ogv` (Ogg Theora +
## Vorbis; `ffmpeg -vf scale=1280:720 -c:v libtheora -q:v 6 -c:a libvorbis -q:a 3`), and call at the end of `_ready`:
##   const IntroFilm = preload("res://scripts/games/<id>/intro_film.gd")
##   IntroFilm.maybe_play(self, "<id>", "res://games/<id>/intro.ogv")
## and in `_exit_tree`:  IntroFilm.note_exit(get_tree(), "<id>")
## Plays only when opened from the hub (a scene reload within 8 s, i.e. 🏠 Home, is not an open).
## Tap or Skip ends it. Replaces the hub's short brand clip. The Music bus is muted meanwhile.

static func note_exit(tree: SceneTree, id: String) -> void:
	tree.set_meta("intro_left_" + id, Time.get_ticks_msec())

static func maybe_play(host: Control, id: String, path: String, aspect: float = 16.0 / 9.0) -> void:
	var tree := host.get_tree()
	if Time.get_ticks_msec() - int(tree.get_meta("intro_left_" + id, -100000)) < 8000:   # 8 s, not 2 (2026-12-16): the big 3D scene can take longer than 2 s to reload on a phone
		return
	if not ResourceLoader.exists(path) or not ClassDB.class_exists("VideoStreamPlayer"):
		return
	var stream = load(path)
	if stream == null:
		return
	for n in tree.root.get_children():   # the hub's brand clip (IntroVideo): never two films back to back
		if n is CanvasLayer and n.get_script() != null and str(n.get_script().get_global_name()) == "IntroVideo":
			n.queue_free()
	var bus := AudioServer.get_bus_index("Music")
	var was_muted := bus != -1 and AudioServer.is_bus_mute(bus)
	if bus != -1:
		AudioServer.set_bus_mute(bus, true)
	var layer := CanvasLayer.new()
	layer.layer = 99
	layer.process_mode = Node.PROCESS_MODE_ALWAYS   # a Landing may pause the tree
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(bg)
	var ar := AspectRatioContainer.new()
	ar.ratio = aspect
	ar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(ar)
	var vp := VideoStreamPlayer.new()
	vp.stream = stream
	vp.expand = true
	vp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ar.add_child(vp)
	var skip := Button.new()
	skip.text = host.tr("Skip") + "  ›"
	skip.add_theme_font_size_override("font_size", 26)
	skip.modulate = Color(1, 1, 1, 0.75)
	skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	skip.position -= Vector2(170, 90)
	bg.add_child(skip)
	var end := func() -> void:
		if not is_instance_valid(layer) or layer.is_queued_for_deletion():
			return
		if bus != -1:
			AudioServer.set_bus_mute(bus, was_muted)
		layer.queue_free()
	vp.finished.connect(end)
	skip.pressed.connect(end)
	# Phones send a tap twice (touch + emulated mouse): only the mouse press ends the film.
	bg.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			end.call())
	layer.tree_exiting.connect(func() -> void:   # the scene left mid-film: never leave the music muted
		if bus != -1:
			AudioServer.set_bus_mute(bus, was_muted))
	host.add_child(layer)   # a child of the game: leaving the game ends the film
	vp.play()
