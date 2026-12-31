extends SceneTree
## Pictures and frame times of Ball Drop's 3D view on its own (no menus). Run through tools/look_tower_drop.py.
##   args: <out_dir> <levels e.g. 1,11,21> <views e.g. top,mid,fire,end,bench> [skull]
## level 0 = The Abyss.

const Helix = preload("res://scripts/games/tower_drop/tower_drop_helix.gd")
const World = preload("res://scripts/games/tower_drop/tower_drop_world.gd")

var out := ""
var h
var w
var vp: SubViewport

func _initialize() -> void:
	if FileAccess.file_exists("user://auth_session.json"):
		print("REFUSED: real user folder")
		quit(1)
		return
	_run()

func _wait(n: int) -> void:
	for i in n:
		await process_frame

## Turns the pillar so slab kind `kind` of the ring under the ball is in front (else the nearest solid one).
func _aim(kind: int) -> void:
	for k in 12:
		var a: float = -(float(k) + 0.5) * Helix.SEG_W - float(h.rings[h.next_ring].twist) - float(h.rings[h.next_ring].rot)
		if h.rings[h.next_ring].segs[h.seg_index(h.next_ring, a)] == kind:
			h.angle = a
			return

func _down_to(r: int) -> void:
	h.next_ring = r
	h.y = h.ring_top(r) + Helix.BALL_R + 0.9
	h.vy = 1.0
	_aim(Helix.SOLID)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	print("LOOK gpu ", RenderingServer.get_video_adapter_name(), " ", RenderingServer.get_current_rendering_method())
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await _wait(2)
	var box := SubViewportContainer.new()
	box.stretch = true
	root.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vp = SubViewport.new()
	vp.own_world_3d = true
	box.add_child(vp)
	h = Helix.new()
	h.reset(1)
	w = World.new()
	vp.add_child(w)
	w.setup(h)
	if w.has_method("fit_view"):
		w.fit_view(vp, root.size)
	if "skull" in args:
		w.set_voodoo(true)
	for ls in args[1].split(","):
		var lv := int(ls)
		if lv == 0:
			h.reset_endless(5)
		else:
			h.reset(lv)
		w.rebuild()
		await _wait(6)
		for v in args[2].split(","):
			match v:
				"mid":
					_down_to(6)
				"deep":
					_down_to(h.rings.size() - 6)
				"end":
					_down_to(h.rings.size() - 3)
				"fire":
					_down_to(5)
					h.streak = 3
					h.vy = -9.0
			if v == "bench":
				_down_to(4)
				await _wait(20)
				var t := Time.get_ticks_usec()
				var n := 0
				while Time.get_ticks_usec() - t < 3000000:
					await process_frame
					n += 1
				print("LOOK level %d: %.1f ms a frame, %d draw calls" % [lv, (Time.get_ticks_usec() - t) / 1000.0 / n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
				continue
			w.cam_y = h.y
			if v == "burst":   # a ring just broken: 0.15 s later
				_down_to(5)
				w.cam_y = h.y
				await _wait(2)
				h.next_ring = 6
				await create_timer(0.16).timeout
			else:
				await create_timer(0.35).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(out.path_join("l%d_%s.jpg" % [lv, v]), 0.92)
	quit()
