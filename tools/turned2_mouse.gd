extends SceneTree

## Turned (3D): does the mouse turn the view in the REAL app: the hub starts, opens the game as a player does, and the mouse moves.
##   ... --script res://tools/turned2_mouse.gd -- [chapter]        (needs a window; on an empty user folder)
## The pad test starts the game alone and asks for the button to be held; this one has the hub's layers over it and the mouse caught.
## (owner 2026-12-28 "how do you turn the camera?", 2027-01-01 "i still cant turn the camera")

var _game: Node
var _line: PackedStringArray = []

func _initialize() -> void:
	_run()

func _run() -> void:
	if FileAccess.file_exists("user://auth_session.json"):
		print("REFUSED: this is a real user folder. Run with APPDATA set to an empty folder (as hub.py boxes does).")
		quit(2)
		return
	var chapter: String = (OS.get_cmdline_user_args() + PackedStringArray(["home"]))[0]
	await process_frame
	change_scene_to_file("res://scenes/hub/hub.tscn")
	await _sec(3.0)
	print("hub up: ", current_scene.name)
	var Prefs = load("res://scripts/games/turned2/turned2_prefs.gd")
	Prefs.put("eyes", "eyes" in OS.get_cmdline_user_args())
	var cat := root.get_node("Catalog")
	var g: Dictionary = cat.get_game("turned2").duplicate(true)
	g["min_age"] = 0                                # (an empty profile has no age, and the hub rightly refuses it: this is only about the mouse)
	g.erase("unrated")
	if cat.is_age_locked(g):
		cat._ratings_active = false
	print("still locked: ", cat.is_age_locked(g), " ", cat.safety_reason(g))
	current_scene._launch(g)
	var t := Time.get_ticks_msec()
	while (current_scene == null or not "world" in current_scene) and Time.get_ticks_msec() - t < 120000:
		await process_frame
	if current_scene == null or not "world" in current_scene:
		print("the hub did not open the game: busy ", current_scene.get("busy"), ", opening ", current_scene.get("_opening"))
		quit(1)
		return
	_game = current_scene
	print("game up after ", (Time.get_ticks_msec() - t) / 1000, " s; window has the focus: ", root.has_focus())
	await _sec(3.0)
	_game.home.play_now(_game._new_game)
	while _game.world == null:
		await process_frame
	await _sec(1.0)
	await _try("lying in bed")
	_game.world.jump_to(chapter)
	t = Time.get_ticks_msec()
	while _game.world.mode != "play" and Time.get_ticks_msec() - t < 60000:
		await process_frame
	await _sec(1.0)
	await _try("on her feet (" + chapter + ")")
	for key in [KEY_Q, KEY_R]:
		var y: float = _game.world.rig.yaw
		for down in [true, false]:
			var e := InputEventKey.new()
			e.physical_keycode = key
			e.keycode = key
			e.pressed = down
			Input.parse_input_event(e)
			await _sec(0.5)
		print("   key ", OS.get_keycode_string(key), " held: turned by ", snappedf(wrapf(_game.world.rig.yaw - y, -PI, PI), 0.001))
	_game.world._look_known = false                     # as if nobody had turned it yet: the line that says how
	_game.world.rig.turned = 0.0
	_game.hud.clear_caption()
	_game.world._look_t = 3.9
	await _sec(2.0)
	print("   what the picture says: ", _game.hud.caption_text())
	root.get_texture().get_image().save_jpg("D:/code/worktrees/_turned2/mouse_%s.jpg" % chapter)
	var y0: float = _game.world.rig.yaw                # last: after this the game takes the player for somebody with a phone
	var at: Vector2 = root.get_visible_rect().size * Vector2(0.7, 0.4)
	for i in 12:
		var ev: InputEvent
		if i == 0 or i == 11:
			ev = InputEventScreenTouch.new()
			ev.pressed = i == 0
		else:
			ev = InputEventScreenDrag.new()
			ev.relative = Vector2(20, 0)
		ev.index = 0
		ev.position = at + Vector2(20 * i, 0)
		Input.parse_input_event(ev)
		await process_frame
		_line.append("%.2f(%s %s)" % [_game.world.rig.yaw, _game.world.mode, _game.world.rig._mode])
	print("      picture by picture: ", " ".join(_line))
	print("   a finger drawn over the right side: turned by ", snappedf(wrapf(_game.world.rig.yaw - y0, -PI, PI), 0.001), ", hands ", _game.hud.hands())
	_game.world.discard = true
	quit()

func _sec(s: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < s * 1000.0:
		await process_frame

func _try(where: String) -> void:
	var w = _game.world
	var hud = _game.hud
	print("== ", where, ": mode ", w.mode, ", kit up ", w.kit_up, ", hands ", hud.hands(), ", may capture ", hud.capture_ok, ", wants the mouse ", w.wants_mouse(), ", mouse mode ", Input.mouse_mode, " (2 = caught), focus ", root.has_focus(), ", paused ", paused, ", look speed ", w.rig.speed)
	var mid: Vector2 = root.get_visible_rect().size * 0.5
	for n in root.find_children("*", "Control", true, false):
		var c := n as Control
		if c.is_visible_in_tree() and c.mouse_filter != Control.MOUSE_FILTER_IGNORE and c.get_viewport() == root and c.get_global_rect().has_point(mid):
			print("   over the middle: ", "STOP " if c.mouse_filter == Control.MOUSE_FILTER_STOP else "pass ", root.get_path_to(c), " ", c.get_class(), " ", c.get_script().resource_path.get_file() if c.get_script() else "")
	for held in [false, true]:
		var a := Vector2(w.rig.yaw, w.rig._peek.x)
		if held:
			_press(mid, true)
			await process_frame
		for i in 10:
			var m := InputEventMouseMotion.new()
			m.relative = Vector2(40, 0)
			m.position = mid + Vector2(40 * i if held else 0, 0)
			m.global_position = m.position
			m.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
			Input.parse_input_event(m)
			await process_frame
			if held or w.area.id == "street":
				_line.append("%.2f%s" % [w.rig.yaw, "" if w.mode == "play" and w.rig._mode == "follow" else "(" + w.mode + " " + w.rig._mode + ")"])
		if not _line.is_empty():
			print("      picture by picture: ", " ".join(_line), "   she faces ", snappedf(w.player.yaw, 0.01))
			_line.clear()
		if held:
			_press(mid + Vector2(400, 0), false)
		await process_frame
		print("   ", "button held" if held else "only moved ", ": turned by ", snappedf(wrapf(w.rig.yaw - a.x, -PI, PI), 0.001), " round her, ", snappedf(w.rig._peek.x - a.y, 0.001), " looking about;  under the mouse: ", root.gui_get_hovered_control())

func _press(at: Vector2, down: bool) -> void:
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_LEFT
	b.pressed = down
	b.position = at
	b.global_position = at
	b.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	Input.parse_input_event(b)
