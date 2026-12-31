extends SceneTree

## Mini Racers: photos of the six cars for the Garage and the Shop (games/mini_racers/pics/car_<id>.webp), taken in the
## game's own 3D. The course and mode pictures are chosen frames of tools/mini_racers_shots.gd, shrunk to 640 x 400.
##   python tools/hidden_run.py ... --script res://tools/bake_mini_racers.gd   (windowed, forward_plus, --audio-driver Dummy)

const World = preload("res://scripts/games/mini_racers/mini_racers_world.gd")
const Cars = preload("res://scripts/games/mini_racers/mini_racers_cars.gd")

func _initialize() -> void:
	_run()

func _run() -> void:
	var v := SubViewport.new()
	v.own_world_3d = true
	v.transparent_bg = true
	v.size = Vector2i(840, 580)
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(v)
	var w = World.new()
	v.add_child(w)
	await process_frame
	w.preview("stripe", Cars.PAINTS[0][0], {})
	w._env.background_mode = Environment.BG_CLEAR_COLOR
	w._env.glow_enabled = false
	for c in w.root.get_children():
		if c != w._preview and c is MeshInstance3D:
			c.visible = false
	var cam: Camera3D = v.get_camera_3d()
	cam.fov = 36.0
	cam.look_at_from_position(Vector3(-4.4, 2.5, -5.8), Vector3(0, 0.7, 0))
	for i in Cars.CARS.size():
		var id := str(Cars.CARS[i].id)
		w.preview(id, Cars.PAINTS[[0, 1, 2, 3, 4, 5][i]][0], {})
		w._preview.rotation.y = 0.0
		for f in 5:
			await process_frame
		await RenderingServer.frame_post_draw
		var im := v.get_texture().get_image()
		im.convert(Image.FORMAT_RGBA8)
		im.fix_alpha_edges()
		im = im.get_region(im.get_used_rect().grow(2).intersection(Rect2i(Vector2i.ZERO, im.get_size())))
		var k := minf(300.0 / im.get_width(), 200.0 / im.get_height())
		im.resize(int(im.get_width() * k), int(im.get_height() * k), Image.INTERPOLATE_LANCZOS)
		im.save_webp(ProjectSettings.globalize_path("res://games/mini_racers/pics/car_%s.webp" % id), true, 0.85)
		print(id, " ", im.get_size())
	quit()
