extends SceneTree

## Pictures of IQ Test question screens, without the server: draws every item of a JSON file
## made by tools/iq_sample.ts and says when one is wider than the page.
##
##   godot --path . --resolution 405x720 --script res://tools/shot_iq_items.gd -- <items.json> <out_dir>

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	_run.call_deferred(a[0], a[1])

func _run(path: String, out_dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	for i in 3:
		await process_frame
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	TranslationServer.set_locale(str(data.lang))
	var Items = load("res://scripts/games/voodoo_iq/voodoo_iq_items.gd")
	Items.W = minf(680.0, root.get_visible_rect().size.x - 40.0)
	var bg := ColorRect.new()
	bg.color = Color("#0B0B14")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	for it in data["items"]:
		var v = Items.build(it, false)
		v.position = Vector2(20, 40)
		v.custom_minimum_size.x = Items.W
		root.add_child(v)
		for i in 60:
			await process_frame
		root.get_texture().get_image().save_png(out_dir.path_join("%s_%s.png" % [it.gid, data.lang]))
		print("SHOT %s size %s%s" % [it.gid, v.size, "  TOO WIDE" if v.size.x > Items.W + 1.0 else ""])
		v.queue_free()
		await process_frame
	print("DONE")
	quit()
