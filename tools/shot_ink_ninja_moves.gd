extends SceneTree

## The ninja's moves as picture strips (owner 2026-12-25): crouch-walk, first jump, double jump with the
## twirl, and the touch controls with the Jump button. Also checks what a press really does.
##   python tools/solo_run.py ink_ninja res://tools/shot_ink_ninja_moves.gd <out_dir> --size 1280x720

var fails := 0
var out := ""
var game

func _initialize() -> void:
	_run.call_deferred()

func ok(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
	print("ok    " if cond else "FAIL  ", what)

func _crop() -> Image:
	var k: float = game.field.size.y / 720.0
	var im := root.get_texture().get_image()
	var sc: Vector2 = game.field.scale
	var x: float = game.field.position.x + (game.engine.px - game.engine.cam_x()) * game.field.size.y / game.Engine_.H * sc.x
	var y: float = game.field.position.y + game.engine.py * game.field.size.y / game.Engine_.H * sc.y
	if game.engine.on_ground:   # the lower part of the window: his feet are in it wherever the camera looks
		y = im.get_height()
	return im.get_region(Rect2i(int(x - 110 * k), int(clampf(y - 200 * k, 0, im.get_height() - 300 * k)), int(220 * k), int(300 * k)))

func _strip(name: String, frames: Array) -> void:
	var w: int = frames[0].get_width()
	var s := Image.create(w * frames.size(), frames[0].get_height(), false, frames[0].get_format())
	for i in frames.size():
		s.blit_rect(frames[i], Rect2i(Vector2i.ZERO, frames[i].get_size()), Vector2i(w * i, 0))
	s.save_png(out.path_join(name + ".png"))

func _fresh() -> void:
	game.engine.reset(1)
	game.engine.stage = 1
	game.engine.build_stage()
	game.engine.foes.clear()
	game.engine.solids.clear()
	game.engine.god = true
	game.prologue = false
	game.home.hide_home()
	paused = false
	game._begin()
	game.card_text = []
	game.fade = 0.0
	game.key_r = false
	game.key_d = false

func _run() -> void:
	out = OS.get_cmdline_user_args()[0]
	for i in 3:
		await process_frame
	change_scene_to_file("res://scenes/games/ink_ninja/ink_ninja.tscn")
	for i in 25:
		await process_frame
	game = current_scene
	game.info = null
	game.cloud = null
	_fresh()
	for i in 20:
		await process_frame
	root.get_texture().get_image().save_png(out.path_join("play.png"))
	# --- crouch-walk ---
	game.touch_pad.modulate.a = 0.0
	game.key_d = true
	game.key_r = true
	var fr := []
	var from: float = game.creep_ph
	for i in 10:
		for j in 5:
			await process_frame
		fr.append(_crop())
	ok(game.engine.crouch and game.creep_ph > from + 1.0, "crouch-walk: the stride moves with the ground (%.1f)" % (game.creep_ph - from))
	_strip("creep", fr)
	game.key_d = false
	game.key_r = false
	# --- one press, then a second one in the air: the Jump button only ---
	_fresh()
	for i in 10:
		await process_frame
	game.key_r = true
	ok(game.engine.on_ground, "stands before the jump")
	game._on_pad_button("j")
	fr = []
	for i in 5:
		for j in 3:
			await process_frame
		fr.append(_crop())
	ok(game.engine.jumps == 1 and not game.engine.on_ground and game.flip_t == 0.0, "Jump once: in the air, no twirl")
	game._on_pad_button("j")
	await process_frame
	await process_frame
	ok(game.engine.jumps == 2 and game.flip_t > 0.0, "Jump again in the air: double jump with the twirl")
	for i in 9:
		fr.append(_crop())
		for j in 3:
			await process_frame
	_strip("jump", fr)
	for i in 240:
		if game.engine.on_ground:
			break
		await process_frame
	ok(game.engine.on_ground and game.flip_t == 0.0, "lands upright")
	# --- a cut ends the twirl ---
	_fresh()
	for i in 10:
		await process_frame
	game._on_pad_button("j")
	for i in 8:
		await process_frame
	game._on_pad_button("j")
	for i in 3:
		await process_frame
	game._on_pad_button("a")
	for i in 3:
		await process_frame
	ok(game.flip_t == 0.0 and game.engine.slash_t > 0.0, "a cut in the twirl ends it, the blade points where it cuts")
	game.touch_pad.modulate.a = 1.0
	# --- the controls: the button is there from stage 1, a gamepad reaches it ---
	var pad = game.touch_pad
	ok(pad != null and str(pad.joy_map) == str({"rb": "j", "lb": "s"}), "gamepad: RB = Jump, LB = Bomb")
	ok(pad != null and not pad._hidden.has("j"), "the Jump button shows on stage 1")
	for loc in ["en", "es"]:
		TranslationServer.set_locale(loc)
		_fresh()
		game.engine.stage = 20
		game.engine.build_stage()
		game.engine.foes.clear()
		game._pad_unlocks(false)
		for i in 12:
			await process_frame
		root.get_texture().get_image().save_png(out.path_join("pad_%s.png" % loc))
	print("SOLO OK" if fails == 0 else "SOLO %d FAILED" % fails)
	quit(1 if fails else 0)
