extends SceneTree
## Renders Digit Danger's code-drawn hub picture (no owner art yet).
## godot --path . --audio-driver Dummy --resolution 1280x720 --script res://tools/shot_digit_danger_art.gd -- <out.png>
func _initialize() -> void:
	var a = load("res://scripts/games/digit_danger/digit_danger_carousel.gd").Art.new("hub")
	root.add_child(a)
	a.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in 5:
		await process_frame
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	quit()
