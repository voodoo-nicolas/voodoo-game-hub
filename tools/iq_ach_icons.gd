extends SceneTree

## Google Play achievement icons of the IQ Test (512x512 PNG), drawn with the game's own section
## icons and brain map on its own dark background. One picture per "art" + "ring" of
## docs/standalone/voodoo_iq/play_games/achievements.json -> play_games/icons/<art>_<ring>.png,
## which `python tools/play_achievements.py zip voodoo_iq` puts in the import file.
##   python tools/solo_run.py voodoo_iq res://tools/iq_ach_icons.gd <out_dir>

const Art = preload("res://scripts/games/voodoo_iq/voodoo_iq_art.gd")
const T = preload("res://scripts/games/voodoo_iq/voodoo_iq_text.gd")
const N := 512
const RING := {"plain": Color("#8A8AA6"), "bronze": Color("#D08A4E"), "silver": Color("#D5DBE8"), "gold": Color("#FFC93D")}

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://docs/standalone/voodoo_iq/play_games/achievements.json"))
	var done := {}
	for r in rows:
		var name := "%s_%s" % [r.art, r.ring]
		if done.has(name):
			continue
		done[name] = true
		var vp := SubViewport.new()
		vp.size = Vector2i(N, N)
		vp.msaa_2d = Viewport.MSAA_4X
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var c := Control.new()
		c.size = Vector2(N, N)
		c.draw.connect(_paint.bind(c, str(r.art), str(r.ring)))
		vp.add_child(c)
		root.add_child(vp)
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.save_png(out.path_join(name + ".png"))
		print("SHOT ", name)
		vp.queue_free()
	print("SOLO OK")
	quit()

func _paint(ci: CanvasItem, art: String, ring: String) -> void:
	var col: Color = T.sec_color(art) if ring == "section" else RING[ring]
	var mid := Vector2(N, N) / 2.0
	ci.draw_rect(Rect2(0, 0, N, N), Color("#0B0B14"))
	for i in 24:   # a soft light behind the picture
		ci.draw_circle(mid, 230.0 - i * 9.0, Color(col, 0.012), true, -1.0, true)
	for i in 6:
		ci.draw_arc(mid, 222.0, 0, TAU, 160, Color(col, 0.05), 34.0 - i * 5.0, true)
	ci.draw_arc(mid, 222.0, 0, TAU, 160, col, 9.0, true)
	match art:
		"tests":
			Art.brain(ci, Rect2(96, 106, 320, 300), "ALL")
		"speed":
			_solid(ci, [[290, 92], [156, 280], [246, 280], [218, 420], [360, 220], [266, 220]], Color("#FFC93D"))
		"records":
			for i in 3:
				var h := 90.0 + i * 75.0
				ci.draw_rect(Rect2(142 + i * 82, 382 - h, 58, h), Color("#29E6FF").lerp(Color("#FF3D8B"), i / 2.0))
		"prepper":
			for s in [-1.0, 1.0]:   # an open book
				_solid(ci, [[256, 180], [256 + s * 130, 150], [256 + s * 130, 340], [256, 376]], Color("#F2F2F7") if s < 0 else Color("#C9D2E6"))
				for k in 4:
					ci.draw_line(Vector2(256 + s * 24, 216 + k * 36), Vector2(256 + s * 106, 197 + k * 36), Color("#5B6280"), 7.0, true)
		"fixer":
			# a flag that got its tick
			ci.draw_line(Vector2(176, 122), Vector2(176, 396), Color("#F2F2F7"), 14.0, true)
			_solid(ci, [[182, 128], [360, 128], [326, 192], [360, 256], [182, 256]], Color("#FF3D8B"))
			ci.draw_polyline(PackedVector2Array([Vector2(238, 330), Vector2(286, 380), Vector2(378, 284)]), Color("#3DFFA2"), 24.0, true)
		_:
			Art.icon(ci, art, Rect2(136, 136, 240, 240), col)

func _solid(ci: CanvasItem, pts: Array, col: Color) -> void:
	var p := PackedVector2Array()
	for q in pts:
		p.append(Vector2(q[0], q[1]))
	ci.draw_colored_polygon(p, col)
