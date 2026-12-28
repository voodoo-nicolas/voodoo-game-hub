extends SceneTree

## Takes the still behind "New story" (games/turned2/art/again.webp) from that screen's own 3D shot (turned2_carousel.gd
## Show), so a phone on the lowest picture level sees the same place. Needs a window, not --headless. (The Landing itself has
## the owner's painting, games/turned2/landing_bg.jpg: never replace it.)
##   ... --script res://tools/turned2_still.gd -- <out.webp or .jpg> [level 0-3] [WxH] [tower]
## again.webp: 2 1920x1080 tower

const Style = preload("res://scripts/games/turned2/turned2_carousel.gd")
const Mats = preload("res://scripts/games/turned2/turned2_mats.gd")

func _initialize() -> void:
	_run()

func _run() -> void:
	# never on a real player's folder: it is signed in, and what a bot earns would go to the live server as awards
	if FileAccess.file_exists("user://auth_session.json"):
		print("REFUSED: this is a real user folder. Run with APPDATA set to an empty folder (as hub.py boxes does).")
		quit(2)
		return
	await process_frame
	var a := OS.get_cmdline_user_args()
	var lv := int(a[1]) if a.size() > 1 else 2
	var px := (a[2] if a.size() > 2 else "1600x900").split("x")
	var arrays := Mats.load_arrays(Mats.size_for(lv))
	var box := Control.new()
	root.add_child(box)
	var s := Style.Show.new()
	s.hold = true
	s.tower = a.size() > 3 and a[3] == "tower"
	s.stretch = false
	box.add_child(s)
	s.setup(lv)
	s.view.size = Vector2i(int(px[0]), int(px[1]))
	s.view.scaling_3d_scale = 1.0
	s.view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	while not s.ready_with(arrays):
		await process_frame
	for i in 14:
		s._process(1.0 / 30.0)
		await process_frame
	await RenderingServer.frame_post_draw
	var im := s.view.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	if a[0].ends_with(".webp"):
		im.save_webp(a[0], true, 0.86)
	else:
		im.save_jpg(a[0], 0.9)
	print("still saved ", im.get_size())
	quit()
