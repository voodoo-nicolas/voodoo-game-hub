extends "res://tools/test_turned2.gd"

## Headless test for Turned (3D) on a gamepad (owner 2026-12-28: "make sure turned is going to work with the gamepad"): the real game
## scene in real frames, and nothing touches it but an Xbox controller (faked with Input.parse_input_event, as tools/test_gamepad.gd does).
## From PLAY on the Landing through the opening, walking, the camera, things, people, choices, cards, the notebook, the map, the pause
## menu and every scene with its own way of playing, and back to the keyboard and the mouse.
##   APPDATA=<empty folder> godot --headless --path . --audio-driver Dummy --script res://tools/test_turned2_pad.gd

const STICKS := [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]

var hud
var cursor: Node

func _part(p: String) -> bool:
	return p != "base"

# ---------------------------------------------------------------- the controller

func _btn(b: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _axis(a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = a
	e.axis_value = v
	Input.parse_input_event(e)
	Input.flush_buffered_events()

## Pressed and let go, as a thumb does it.
func _tap(b: JoyButton, hold := 0.10) -> void:
	_btn(b, true)
	await _sec(hold)
	_btn(b, false)
	await _sec(0.08)

func _stick(x: JoyAxis, y: JoyAxis, v: Vector2, seconds: float) -> void:
	_axis(x, v.x)
	_axis(y, v.y)
	await _sec(seconds)
	_axis(x, 0.0)
	_axis(y, 0.0)
	await _sec(0.05)

func _left(v: Vector2, seconds: float) -> void:
	await _stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, v, seconds)

func _right(v: Vector2, seconds: float) -> void:
	await _stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, v, seconds)

## Seconds of the game, in real frames (at least three of them).
func _sec(seconds: float) -> void:
	var t := 0.0
	var n := 0
	while t < seconds or n < 3:
		await process_frame
		t += root.get_process_delta_time()
		n += 1

func _when(cond: Callable, seconds := 25.0) -> bool:
	var t := 0.0
	while t < seconds:
		if cond.call():
			return true
		await process_frame
		t += root.get_process_delta_time()
	return cond.call()

func _chapter(c: String) -> void:
	world.jump_to(c)
	await _when(func(): return world.area != null and world.area.id == world.CHAPTERS[c][0] and world.mode in ["play", "dialogue"])
	if world.mode == "dialogue":
		world.dlg.stop()
		hud.hide_dialogue()
		world.mode = "play"
		world.rig.free_look()
	await _sec(0.4)

func _paused() -> bool:
	return game.home.pause_overlay.visible

# ---------------------------------------------------------------- the story of a player with a controller

func _test_chapters() -> void:
	for c in root.get_node("Settings").get_children():
		if c.has_method("_gamepad_owned_elsewhere"):
			cursor = c
	check(cursor != null, "the app has its gamepad pointer")
	game = load("res://scenes/games/turned2/turned2.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await _sec(0.6)
	for a in STICKS:
		_axis(a, 0.0)
	await _landing()
	await _opening()
	Engine.time_scale = 2.0
	await _walking()
	await _things()
	await _notebook()
	await _pause()
	await _talk()
	await _scenes()
	await _hands()
	Engine.time_scale = 1.0
	world.discard = true
	game.queue_free()
	await process_frame
	Save.clear()

## The pointer finds PLAY and presses it.
func _landing() -> void:
	await _left(Vector2(0.6, 0.0), 0.15)
	check(cursor.active(), "Landing: a stick brings the pointer")
	var play: Control = null
	for b in game.home.home.find_children("*", "BaseButton", true, false):
		if b.is_visible_in_tree() and (play == null or b.get_global_rect().get_area() > play.get_global_rect().get_area()):
			play = b
	var names: Array = game.home.home.find_children("*", "BaseButton", true, false).filter(func(b): return b.is_visible_in_tree()).map(func(b): return "%s %s" % [b.get("text"), b.get_global_rect()])
	for b in game.home.home.find_children("*", "BaseButton", true, false):
		if b.is_visible_in_tree() and str(b.get("text")).to_upper().begins_with("PLAY"):
			play = b
	check(play != null, "Landing: PLAY is there (%s)" % str(names))
	if play != null:
		cursor._pos = play.get_global_rect().get_center()
		await _sec(0.1)
		await _tap(JOY_BUTTON_A)
	if not await _when(func(): return game.world != null, 40.0):
		check(false, "Landing: A on PLAY starts the story (%s)" % str(names))
		game.home.play_now(game._new_game)
		await _when(func(): return game.world != null, 60.0)
	world = game.world
	hud = game.hud
	world.sync_load = true

func _opening() -> void:
	await _sec(0.1)
	check(hud.hands() == "gamepad", "the game knows from the first moment that a gamepad is in her hands (%s)" % hud.hands())
	Engine.time_scale = 4.0
	check(await _when(func(): return world._pro == "wait_sit", 40.0), "she wakes")
	await _sec(0.6)
	await _tap(JOY_BUTTON_A)
	check(world._pro == "sit", "A: she sits up (%s)" % world._pro)
	check(await _when(func(): return world._pro == "wait_wipe", 30.0), "she sits")
	await _tap(JOY_BUTTON_A)
	check(world._pro == "wipe", "A: she rubs her eyes (%s)" % world._pro)
	check(await _when(func(): return world.mode == "play", 30.0), "she stands up")
	await _sec(0.1)
	check(not "Drag" in hud.caption_text() and not "WASD" in hud.caption_text() and hud.caption_text() != "", "the first hint is one for a gamepad: %s" % hud.caption_text())

func _walking() -> void:
	await _chapter("street")
	var p: Vector3 = world.player.position
	await _left(Vector2(0, -1), 0.8)
	var walked: float = p.distance_to(world.player.position)
	check(walked > 0.5, "the left stick walks (%.2f m)" % walked)
	p = world.player.position
	_btn(JOY_BUTTON_DPAD_DOWN, true)
	await _sec(0.8)
	_btn(JOY_BUTTON_DPAD_DOWN, false)
	check(p.distance_to(world.player.position) > 0.5, "the D-pad walks")
	for b in [[JOY_BUTTON_X, "X"], [JOY_BUTTON_LEFT_SHOULDER, "LB"], [JOY_BUTTON_LEFT_STICK, "the left stick pressed in"]]:
		_btn(b[0], true)
		await _sec(0.1)
		check(world._run_want() == 1.0, "%s held: she runs" % b[1])
		_btn(b[0], false)
		await _sec(0.1)
		check(world._run_want() == 0.0, "%s let go: she walks" % b[1])
	var yaw: float = world.rig.yaw
	var pitch: float = world.rig.pitch
	await _right(Vector2(1, 0), 0.4)
	check(absf(wrapf(world.rig.yaw - yaw, -PI, PI)) > 0.3, "the right stick turns the view")
	await _right(Vector2(0, 1), 0.3)
	check(absf(world.rig.pitch - pitch) > 0.05, "and lifts it")
	var z: float = world.rig.zoom
	await _tap(JOY_BUTTON_RIGHT_STICK)
	check(absf(world.rig.zoom - z) > 0.2, "the right stick pressed in: nearer or further")
	world.engine.unlock_button("b")
	hud.set_revealed("b", true)
	await _tap(JOY_BUTTON_B)
	check(world.engine.sneaking, "B: she sneaks")
	await _tap(JOY_BUTTON_B)
	check(not world.engine.sneaking, "B again: she walks")
	check(not cursor._dot.visible or not cursor.active() or cursor._gamepad_owned_elsewhere(), "no pointer while she walks")

func _things() -> void:
	await _chapter("bedroom")
	world.engine.journal = ["neck"]
	var it: Dictionary = world.area.interact("towel")
	for k in 60:
		var q: Vector3 = it.mark + Vector3(sin(k * 0.55), 0, cos(k * 0.55)) * (0.55 + 0.012 * k)
		q.y = world.area.ground(q)
		if world.area.is_free(q, 0.27):
			world.player.put(q, atan2(it.mark.x - q.x, it.mark.z - q.z))
			break
	check(await _when(func(): return str(world._cand.get("id", "")) == "towel", 3.0), "the towel is offered (%s)" % str(world._cand.get("id", "")))
	await _tap(JOY_BUTTON_A)
	check(world.engine.journal.has("towel") or world.mode == "dialogue" or hud.caption_busy(), "A: she looks at the towel")
	await _sec(0.5)
	# a card
	for b in [[JOY_BUTTON_A, "A"], [JOY_BUTTON_B, "B"]]:
		world.show_card("coat_pocket")
		await _sec(0.5)
		check(world._card_open(), "a card is open")
		await _tap(b[0])
		check(not world._card_open(), "%s closes a card" % b[1])
		check(not world.engine.sneaking and not _paused(), "%s on a card does nothing else" % b[1])
	# the mirror: a close-up
	world._open_mirror()
	check(await _when(func(): return world._cu == "hold" and hud.closeup > 0.9, 10.0), "the mirror is close")
	await _sec(1.0)
	check(hud.hands() == "gamepad" and (cursor._gamepad_owned_elsewhere() or not cursor._dot.visible), "no pointer over the mirror")
	await _tap(JOY_BUTTON_B)
	check(not _paused(), "B before the mirror does not open the pause menu")
	if _paused():
		game.home.resume_play()
		await _sec(0.3)
	await _when(func(): return world._cu_t >= T.f("prologue.closeup_min_s") + 0.1, 8.0)
	await _tap(JOY_BUTTON_A)
	check(world._cu == "out" or world.mode != "closeup", "A: away from the mirror (%s %s)" % [world.mode, world._cu])
	await _when(func(): return world.mode == "play", 12.0)

func _notebook() -> void:
	await _chapter("roam")
	var e = world.engine
	e.set_flag("been_street")
	e.journal = Text.JOURNAL.keys().slice(0, 40)
	for f in ["flower:ivy", "flower:violet", "cutting:airship", "cat:1"]:
		e.add_found(f)
	e.unlock_button("b")
	hud.set_revealed("b", true)
	var j = hud._journal
	await _tap(JOY_BUTTON_Y)
	check(hud.menu_open and j.on_map(), "Y opens the map")
	if hud.menu_open:
		await _sec(0.4)
		var z: float = j._map._to
		await _tap(JOY_BUTTON_A)
		check(j._map._to > z + 0.5, "map: A brings it nearer")
		await _sec(0.5)
		var mid: Vector2 = j._map._mid_to
		await _left(Vector2(-1, -1), 0.6)
		var a: Vector2 = j._map._mid_to
		await _left(Vector2(1, 1), 1.0)
		check(mid.distance_to(a) > 20.0 or a.distance_to(j._map._mid_to) > 20.0, "map: the left stick moves it")
		z = j._map._to
		await _right(Vector2(0, 1), 0.4)
		check(j._map._to < z - 0.2, "map: the right stick pulled back shows more")
		z = j._map._to
		await _right(Vector2(0, -1), 0.4)
		check(j._map._to > z + 0.2, "map: the right stick pushed up comes nearer")
		await _tap(JOY_BUTTON_Y)
	check(not hud.menu_open, "Y closes the map")
	if hud.menu_open:
		hud.close_menu()
	await _tap(JOY_BUTTON_BACK)
	check(hud.menu_open, "View opens the notebook")
	check(hud.hands() == "gamepad", "it is still a gamepad")
	await _sec(0.5)
	var at0: String = j._at
	await _tap(JOY_BUTTON_RIGHT_SHOULDER)
	var at1: String = j._at
	check(at1 != at0, "RB: the next pages (%s -> %s)" % [at0, at1])
	await _tap(JOY_BUTTON_LEFT_SHOULDER)
	check(j._at == at0, "LB: the pages before (%s)" % j._at)
	await _sec(0.4)
	var leaves: int = (j._right.get_meta("starts") as Array).size()
	check(leaves > 1, "a long journal has more than one leaf (%d)" % leaves)
	await _tap(JOY_BUTTON_DPAD_RIGHT)
	check(int(j._right.get_meta("at")) == 1, "the D-pad turns a leaf (%d)" % int(j._right.get_meta("at")))
	await _left(Vector2(-1, 0), 0.12)
	check(int(j._right.get_meta("at")) == 0, "the left stick turns it back (%d)" % int(j._right.get_meta("at")))
	# her things: the stick picks a picture, A opens it, B closes only the picture
	for i in 4:                                            # (on a page of their own since 2027-01-02)
		if j._at != "things":
			await _tap(JOY_BUTTON_RIGHT_SHOULDER)
	check(j._at == "things", "RB reaches the inventory (%s)" % j._at)
	check(j._pics.size() > 0, "she has things with a picture (%d)" % j._pics.size())
	await _tap(JOY_BUTTON_DPAD_DOWN)
	check(j._pick == 0, "the D-pad picks the first of her things (%d)" % j._pick)
	await _tap(JOY_BUTTON_A)
	check(world._card_open(), "A opens it")
	await _sec(0.4)
	await _tap(JOY_BUTTON_B)
	check(not world._card_open() and hud.menu_open, "B closes it, and the notebook stays open")
	await _tap(JOY_BUTTON_BACK)
	check(not hud.menu_open, "View closes the notebook")
	if not hud.menu_open:
		hud.open_menu()
		await _sec(0.4)
	e.sneaking = false
	await _tap(JOY_BUTTON_B, 0.3)
	check(not hud.menu_open, "B closes the notebook")
	check(not _paused(), "B in the notebook does not open the pause menu")
	check(not e.sneaking, "and she does not start to sneak by it")
	if _paused():
		game.home.resume_play()
	hud.close_menu()
	await _sec(0.3)

func _pause() -> void:
	await _tap(JOY_BUTTON_START)
	check(_paused(), "Start: the pause menu")
	await _sec(0.3)
	check(cursor.active() and cursor._dot.visible, "with a pointer in it")
	await _tap(JOY_BUTTON_START, 0.4)
	check(not _paused(), "Start again: back in the game, and it stays")
	await _sec(0.3)
	game.home.pause()                                  # (as when the window loses the focus: no button is down)
	await _sec(0.3)
	await _tap(JOY_BUTTON_START, 0.4)
	check(not _paused(), "Start closes a pause menu it did not open, and does not open it again")
	if _paused():
		game.home.resume_play()
	await _sec(0.3)
	world.engine.sneaking = false
	game.home.pause()
	await _sec(0.3)
	await _tap(JOY_BUTTON_B, 0.4)
	check(not _paused(), "B closes the pause menu")
	check(not world.engine.sneaking, "and she does not start to sneak by it")
	world.engine.sneaking = false
	await _tap(JOY_BUTTON_B)
	check(world.engine.sneaking, "the next B sneaks")
	world.engine.sneaking = false
	# RESUME with the pointer
	game.home.pause()
	await _sec(0.4)
	for b in game.home.pause_overlay.find_children("*", "BaseButton", true, false):
		if b.is_visible_in_tree() and "RESUME" in str(b.get("text")).to_upper():
			cursor._pos = b.get_global_rect().get_center()
	await _tap(JOY_BUTTON_A)
	await _sec(0.2)
	check(not _paused(), "A on RESUME goes on")
	if _paused():
		game.home.resume_play()
	check(hud.hands() == "gamepad", "still a gamepad after the menu")

func _talk() -> void:
	await _chapter("bedroom")
	world.engine.clear_flag("coat_right")
	world.start_dialogue("coat")
	await _sec(0.3)
	for i in 12:
		if hud.choosing() and hud.dialogue_typed():
			break
		await _tap(JOY_BUTTON_A)
	check(hud.choosing(), "A leads through the words to a question")
	await _when(func(): return hud.dialogue_typed(), 6.0)
	var sel := int(world.dlg.view().get("selected", 0))
	await _left(Vector2(0, 1), 0.3)
	var s1 := int(world.dlg.view().get("selected", 0))
	check(s1 != sel, "the left stick moves to the next answer (%d -> %d)" % [sel, s1])
	await _tap(JOY_BUTTON_DPAD_UP)
	check(int(world.dlg.view().get("selected", 0)) != s1, "the D-pad moves back")
	await _tap(JOY_BUTTON_B)
	check(world.mode == "dialogue" and not _paused(), "B does not leave a talk")
	await _tap(JOY_BUTTON_START)
	check(_paused(), "Start pauses in a talk")
	await _tap(JOY_BUTTON_START)
	check(not _paused() and hud.choosing(), "and the question is still there")
	var was := str(world.dlg.view().get("text", ""))
	await _tap(JOY_BUTTON_A)
	check(world.mode != "dialogue" or str(world.dlg.view().get("text", "")) != was, "A takes the answer")
	world.dlg.stop()
	hud.hide_dialogue()
	world.mode = "play"
	world.rig.free_look()

## The scenes with a way of playing of their own.
func _scenes() -> void:
	# beside the wounded man
	await _chapter("greenhouse")
	if world.area.spots.has("eye"):
		world.act2.gaze.begin()
		await _sec(0.2)
		var g = world.act2.gaze
		var v: Vector2 = g.v
		await _right(Vector2(1, 0), 0.25)
		check(g.v.distance_to(v) > 0.02, "beside the wounded man the right stick holds her eyes")
		v = g.v
		await _left(Vector2(-1, 0), 0.25)
		check(g.v.distance_to(v) > 0.02, "and so does the left one")
		g.asking = true
		g.on_face = true
		await _tap(JOY_BUTTON_A)
		check(not g.on, "A gives him the aloe")
		world.dlg.stop()
		hud.hide_dialogue()
	else:
		check(false, "the greenhouse has the place beside the wounded man")
	# the man on the bench
	await _chapter("lesson")
	var f = world.act2.feed
	f.begin()
	await _when(func(): return f._t > T.f("feed.can_stop_s") + 0.1, 12.0)
	var off: float = f.off()
	for i in 3:
		await _tap(JOY_BUTTON_A, 0.03)
	check(f.off() > off + 0.01 or not f.on, "on the bench A tears her away (%.3f -> %.3f)" % [off, f.off()])
	f.let_go()
	f.begin()
	await _when(func(): return f._t > T.f("feed.can_stop_s") + 0.1, 12.0)
	await _right(Vector2(1, -0.6), 1.6)
	check(not f.on or f.off() > 0.15, "and the right stick does")
	if f.on:
		f.let_go()
	world.dlg.stop()
	hud.hide_dialogue()
	# under the photographer's cloth
	await _chapter("roam")
	var pl = world.act2.city.errands.plate
	pl.begin("church")
	await _sec(0.3)
	var o: Vector2 = pl.away()
	await _right(Vector2(1, 0), 0.25)
	check(pl.away().distance_to(o) > 0.02, "under the cloth the right stick moves the picture")
	pl.v = pl._want
	await _sec(0.2)
	await _tap(JOY_BUTTON_A)
	check(pl.left > 0.0, "A opens the shutter")
	pl.left = -1.0
	await _tap(JOY_BUTTON_B)
	check(not pl.on and world.mode == "play", "B comes out from under the cloth")
	check(not world.engine.sneaking, "and does nothing else")
	if pl.on:
		pl.stop()

## One player, three ways to hold the game: it follows whatever is used last.
func _hands() -> void:
	await _chapter("roam")
	check(hud.hands() == "gamepad", "gamepad")
	await _sec(0.8)
	for down in [true, false]:
		var k := InputEventKey.new()
		k.physical_keycode = KEY_W
		k.keycode = KEY_W
		k.pressed = down
		Input.parse_input_event(k)
		Input.flush_buffered_events()
		await _sec(0.1)
	check(hud.hands() == "keys", "a key: the keyboard (%s)" % hud.hands())
	await _left(Vector2(0, -1), 0.2)
	check(hud.hands() == "gamepad", "the stick: the gamepad again")
	await _sec(1.2)
	for i in 6:
		var m := InputEventMouseMotion.new()
		m.position = Vector2(600 + i * 20, 300)
		m.global_position = m.position
		m.relative = Vector2(20, 0)
		Input.parse_input_event(m)
		Input.flush_buffered_events()
		await process_frame
	check(hud.hands() == "keys", "the mouse moved: keyboard and mouse (%s)" % hud.hands())
	# the mouse reaches the game at all: the game's own Control once stopped every movement and click of it (owner 2026-12-28,
	# "how do you turn the camera?"). Without a window nothing lies under a mouse, so that fault does not show here: look for
	# whatever would stop it in a window, then walk the same road with the button held.
	var mid: Vector2 = root.get_visible_rect().size * 0.5
	var stops := ""
	for n in [game] + game.find_children("*", "Control", true, false):
		var c := n as Control
		if c.is_visible_in_tree() and c.mouse_filter == Control.MOUSE_FILTER_STOP and c.get_global_rect().has_point(mid):
			stops += " " + str(c.name)
	check(stops == "", "nothing over the picture stops the mouse while she walks (%s )" % stops)
	var yaw: float = world.rig.yaw
	for i in 8:
		var e: InputEvent
		if i == 0 or i == 7:
			var b := InputEventMouseButton.new()
			b.button_index = MOUSE_BUTTON_LEFT
			b.pressed = i == 0
			b.button_mask = MOUSE_BUTTON_MASK_LEFT if i == 0 else 0
			e = b
		else:
			var m2 := InputEventMouseMotion.new()
			m2.relative = Vector2(30, 0)
			m2.button_mask = MOUSE_BUTTON_MASK_LEFT
			e = m2
		e.position = Vector2(500 + mini(i, 6) * 30, 300)
		e.global_position = e.position
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await process_frame
	check(absf(wrapf(world.rig.yaw - yaw, -PI, PI)) > 0.1, "the mouse turns the view (%.3f)" % wrapf(world.rig.yaw - yaw, -PI, PI))
	await _tap(JOY_BUTTON_LEFT_SHOULDER)
	check(hud.hands() == "gamepad", "a button: the gamepad again")
