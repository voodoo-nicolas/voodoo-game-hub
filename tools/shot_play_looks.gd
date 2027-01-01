extends SceneTree
## A sheet of PLAY looks (home_kit.gd dress_button), wide, low and pressed: tools/shot_play_looks.py out.png look:colour ...
func _initialize() -> void:
	_run()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_factor = 0.7
	root.size = Vector2i(700, maxi(200, int((args.size() - 1) * 93) + 20))   # one row per look
	# KIT_GD: another copy of the kit to try (a full path), before it goes into tools/templates
	var kit = load(OS.get_environment("KIT_GD") if OS.get_environment("KIT_GD") != "" else "res://scripts/games/connect4/home_kit.gd")
	var bg := ColorRect.new()
	bg.color = Color("1c2333")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	await process_frame
	var sheet := Control.new()
	sheet.scale = Vector2.ONE * minf(1.0, root.get_visible_rect().size.y / ((args.size() - 1) * 132.0 + 20.0))
	root.add_child(sheet)
	var y := 16.0
	for a in args.slice(1):
		var p: PackedStringArray = a.split(":")
		var x := 16.0
		for s in [Vector2(430, 110), Vector2(260, 70), Vector2(230, 56)]:
			var b := Button.new()
			b.text = "PLAY" if s.x > 400 else ("RESUME" if s.x > 240 else "Play Again")
			b.add_theme_font_size_override("font_size", int(s.y * 0.36))
			b.position = Vector2(x, y)
			b.custom_minimum_size = s
			b.size = s
			sheet.add_child(b)
			kit.dress_button(b, p[0], Color(p[1]))
			x += s.x + 24.0
		y += 132.0
	for i in 12:
		await process_frame
	root.get_texture().get_image().save_png(args[0])
	quit()
